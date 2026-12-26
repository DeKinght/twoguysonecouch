extends Node3D
## Przechodnie w prawdziwym mieście: kto się przewrócił (także na wzniesieniu i pochyłości), po wstaniu idzie dalej, a nie stoi
## w miejscu do końca zlecenia. Przy okazji: chodnik pod górę nie jest dla nich ścianą.
## godot --headless --path . --fixed-fps 60 res://tools/preview/ped_walk_check.tscn

const WALKERS: int = 26
const TIME: float = 45.0             ## tyle po upadku ma już iść dalej [s] (wstawanie, rozglądanie się, światła, obejścia)
const FAR: float = 4.0

var bad: int = 0


func _ready() -> void:
	var gen := WorldGenerator.new()
	gen.name = "World"
	for offer: Dictionary in JobBoard.generate(1):
		if gen.job.is_empty() and not offer["scrap"]:
			gen.job = JobCatalog.for_crew(offer, 1)
	add_child(gen)
	gen.generate(1)
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	add_child(me)
	me.set_physics_process(false)
	await _wait(1.0)
	var m: PedestrianManager = PedestrianManager.instance
	var g: SidewalkGraph = m.graph
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Punkty na różnych wysokościach; gracz wisi nad nimi, żeby nikt nie zniknął jako "za daleko".
	var spots: Array[int] = []
	for want: float in [0.0, 2.0, 4.0, 6.0]:
		var near: Array[int] = []
		for i in g.pos.size():
			if absf(g.pos[i].y - want) < 0.9 and (g.adj[i] as Array).size() >= 2 and not g.curb.has(i):
				near.append(i)
		if not near.is_empty():
			spots.append(near[rng.randi_range(0, near.size() - 1)])
	var ups: Dictionary = {}
	var walking: int = 0
	var at_wall: int = 0
	for s: int in spots:
		me.global_position = g.pos[s] + Vector3.UP * 25.0
		await _wait(0.2)
		var level: Array = []
		var close: Array = range(g.pos.size()).filter(func(i: int) -> bool: return not (g.adj[i] as Array).is_empty() and not g.curb.has(i) and g.pos[i].distance_to(g.pos[s]) < 45.0)
		for k in WALKERS / spots.size():
			var ped: Pedestrian = m._spawn(close[rng.randi_range(0, close.size() - 1)])
			if ped != null:
				level.append(ped)
		await _wait(2.0)
		for ped: Pedestrian in level:
			if is_instance_valid(ped) and ped.is_standing():
				m.knock(ped, Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1)).normalized() * 60.0, 0.8)
		# Skąd ruszają: miejsce, w którym wstali.
		var from: Dictionary = {}
		var walked: Dictionary = {}
		for i in int(TIME * 4.0):
			await _wait(0.25)
			for ped: Variant in level:
				if not is_instance_valid(ped):
					continue
				(ped as Pedestrian).unseen = 0.0        # niech nie znika jako niewidziany
				if (ped as Pedestrian).state == Pedestrian.WALK:
					walking += 1
					var wall: Variant = (ped as Pedestrian)._blocker        # auto albo przechodzień mógł już zniknąć
					at_wall += int(is_instance_valid(wall) and (wall as Node).name == "CityCollision")
				if (ped as Pedestrian).is_standing() and not from.has(ped):
					from[ped] = (ped as Pedestrian).global_position
				elif from.has(ped) and (ped as Pedestrian).global_position.distance_to(from[ped]) > FAR:
					walked[ped] = true
		var here: int = from.keys().filter(func(q: Variant) -> bool: return is_instance_valid(q)).size()
		ups[g.pos[s].y] = [maxi(here, walked.size()), walked.size()]
		for ped: Variant in level:
			if is_instance_valid(ped) and from.has(ped) and not walked.has(ped):
				var p := ped as Pedestrian
				print("   stoi: %v, stan %d, od %d do %d, %.1f m od miejsca wstania" % [p.global_position.snappedf(0.1), p.state, p.node_a, p.node_b, p.global_position.distance_to(from[ped])])
			if is_instance_valid(ped):
				m._despawn((ped as Pedestrian).id)
	for y: float in ups:
		_check("wysokość %.1f m: wstało %d, poszło dalej %d" % [y, ups[y][0], ups[y][1]], ups[y][0] > 0 and ups[y][1] >= ups[y][0] - 1)   # jeden może czekać na pasach albo za autem
	_check("po wstaniu przed ścianą stoją %.1f%% czasu marszu" % (100.0 * at_wall / maxi(walking, 1)), at_wall < walking * 0.15)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


func _wait(s: float) -> void:
	for i in maxi(roundi(s * 60.0), 1):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	bad += int(not ok)
	print("OK  " if ok else "ŹLE ", text)
