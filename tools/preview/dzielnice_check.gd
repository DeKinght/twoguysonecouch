extends Node
## Kogo widać w której dzielnicy: losowanie numerów, prawdziwe pojawianie się przy graczu i zawracanie na granicy.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/dzielnice_check.tscn

const SEED: int = 777
const PLACES: Array[String] = ["przemysłowa", "przedmieścia", "śródmieście"]
var bad: int = 0
var m: PedestrianManager
var me: Player


func _ready() -> void:
	_run.call_deferred()


func _ok(text: String, good: bool) -> void:
	print("OK   " if good else "ŹLE  ", text)
	bad += int(not good)


func _sec(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _name(v: int) -> String:
	return Pedestrian.VARIANTS[v]["name"]


func _run() -> void:
	get_parent().remove_child.call_deferred(self)
	await tree_exited
	(Engine.get_main_loop() as SceneTree).root.add_child(self)
	Company.save_path = "user://test_dzielnice.cfg"
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
	Net.level_scene = "res://scenes/levels/hq.tscn"
	get_tree().change_scene_to_file(Net.level_scene)
	while Net.players.size() != 1 or get_tree().current_scene == null:
		await get_tree().process_frame
	await _sec(1.5)
	var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
	pc.user_id = 1
	pc.crew_size = 1
	pc._broadcast(1, JobComputer.FREE_ROAM, 1, SEED)
	while PedestrianManager.instance == null or not PedestrianManager.instance._graph_ready:
		await get_tree().process_frame
	m = PedestrianManager.instance
	me = Net.get_player(1)
	_ok("każdy rodzaj ma swoje dzielnice", PedestrianManager.DISTRICT_TASTE.size() == Pedestrian.VARIANTS.size()
			and Pedestrian.VARIANTS.all(func(v: Dictionary) -> bool: return PedestrianManager.DISTRICT_TASTE.has(v["name"])))
	var nodes: Array = [0, 0, 0]
	for n: int in m._spawn_nodes:
		nodes[m._node_busy[n]] += 1
	print("węzły chodników: ", PLACES, " ", nodes)
	_draw_ids()
	await _live()
	_walk()
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


func _table(count: Array, total: float) -> String:
	var out: Array = []
	for v in count.size():
		if count[v] > 0:
			out.append([count[v], "%s %.0f%%" % [_name(v), 100.0 * count[v] / total]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return ", ".join(out.map(func(x: Array) -> String: return x[1]))


func _draw_ids() -> void:
	const TRIES: int = 3000
	var was: int = m._next_id
	var worker: Array = []
	for place in 3:
		var count: Array = []
		count.resize(Pedestrian.VARIANTS.size())
		count.fill(0)
		var t: int = Time.get_ticks_usec()
		var from: int = m._next_id
		for i in TRIES:
			count[Pedestrian.variant_for(m._take_id(place))] += 1
		print("  %s: %s (%.2f numeru i %.0f us na osobę)" % [PLACES[place], _table(count, TRIES), float(m._next_id - from) / TRIES,
				float(Time.get_ticks_usec() - t) / TRIES])
		worker.append(count[ClientLines.ROBOTNIK] / float(TRIES))
		for v in count.size():
			if (PedestrianManager.taste(v, place) > 0.0) != (count[v] > 0):
				_ok("%s w dzielnicy: %s" % [_name(v), PLACES[place]], false)
	m._next_id = was
	_ok("robotnik: %.0f%% w przemysłowej, %.1f%% na przedmieściach, %.1f%% w śródmieściu" % [worker[0] * 100.0, worker[1] * 100.0, worker[2] * 100.0],
			worker[0] > 0.25 and worker[1] < 0.07 and worker[2] < worker[1] and worker[2] > 0.0)
	_ok("influ, turysta, babcia, nerd i dziadek nie pojawiają się w przemysłowej", [ClientLines.INFLU, ClientLines.TURYSTA, ClientLines.BABCIA,
			ClientLines.NERD, ClientLines.DZIADEK].all(func(v: int) -> bool: return PedestrianManager.taste(v, 0) == 0.0))
	# Moherowa to osobna postać: tamta babcia trafia się nie rzadziej, niż gdyby moherowej nie było (wtedy miała "share" 0.06).
	for place in [1, 2]:
		var all: float = 0.0
		for v in Pedestrian.VARIANTS.size():
			all += float(Pedestrian.VARIANTS[v]["share"]) * PedestrianManager.taste(v, place)
		var mine: float = float(Pedestrian.VARIANTS[ClientLines.BABCIA]["share"]) * PedestrianManager.taste(ClientLines.BABCIA, place)
		var other: float = float(Pedestrian.VARIANTS[ClientLines.MOHEROWA]["share"]) * PedestrianManager.taste(ClientLines.MOHEROWA, place)
		var old: float = 0.06 * PedestrianManager.taste(ClientLines.BABCIA, place)
		_ok("babcia w dzielnicy %s: %.2f%% (bez moherowej %.2f%%), moherowa %.2f%%" % [PLACES[place], mine / all * 100.0, old / (all - other - mine + old) * 100.0,
				other / all * 100.0], mine / all >= old / (all - other - mine + old))


## Gracz stoi w kilku miejscach każdej dzielnicy, a przechodnie pojawiają się tak jak w grze.
func _live() -> void:
	me.set_physics_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for place in 3:
		var here: Array = Array(m._spawn_nodes).filter(func(n: int) -> bool: return m._node_busy[n] == place)
		if here.is_empty():
			print("  %s: nie ma chodników" % PLACES[place])
			continue
		var count: Array = []
		count.resize(Pedestrian.VARIANTS.size())
		count.fill(0)
		var crowd: Array = []
		var wrong: Array = []
		for spot in 5:
			for ped: Pedestrian in m.peds.values():
				if not ped.persistent:
					m._despawn(ped.id)
			me.global_position = m.graph.pos[here[rng.randi_range(0, here.size() - 1)]] + Vector3.UP * 0.2
			await _sec(12.0)
			var near: int = 0
			for ped: Pedestrian in m.peds.values():
				var n: int = m.graph.nearest(ped.global_position, 40.0)
				if n < 0 or ped.persistent or ped.busy:
					continue
				var at: int = m._node_busy[n]
				if PedestrianManager.taste(ped.variant, at) == 0.0:
					wrong.append("%s (%s)" % [_name(ped.variant), PLACES[at]])
				if at == place:
					near += 1
					count[ped.variant] += 1
			crowd.append(near)
		var total: int = count.reduce(func(a: int, b: int) -> int: return a + b, 0)
		print("  przy graczu, %s: %s osób; %s" % [PLACES[place], crowd, _table(count, maxf(total, 1.0))])
		_ok("%s: nikt nie jest tam, gdzie nie pasuje %s" % [PLACES[place], wrong], wrong.is_empty())
	me.set_physics_process(true)


## Trasa: z każdego węzła przy granicy influ wybiera drogę z dala od dzielnicy przemysłowej.
func _walk() -> void:
	var ped: Pedestrian = m._create(900001, m.graph.pos[0], 0.0)
	var was: int = ped.variant
	ped.variant = ClientLines.INFLU
	var border: int = 0
	var crossed: int = 0
	var stuck: int = 0
	for at in m.graph.pos.size():
		if m._node_busy[at] == 0 or not (m.graph.adj[at] as Array).any(func(n: int) -> bool: return m._node_busy[n] == 0):
			continue
		border += 1
		for prev: int in m.graph.adj[at]:
			for i in 6:
				var to: int = ped.pick_next(prev, at)
				crossed += int(to >= 0 and m._node_busy[to] == 0 and m._node_busy[prev] != 0)
				stuck += int(to < 0)
	_ok("influ zawraca na granicy dzielnicy (%d miejsc, przeszła %d razy, utknęła %d)" % [border, crossed, stuck], crossed == 0 and stuck == 0)
	ped.variant = was
	m._despawn(ped.id)
