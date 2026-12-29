extends Node
## Ławki (ParkBench, PedSit). Sam: siadanie, wstawanie, zabranie ławki spod gracza i spod przechodnia, siadanie na przestawionej, przechodnie
## sami z siebie. We dwóch (dwa procesy): gość siedzi, host widzi go na tym samym miejscu i zabiera mu ławkę; to samo z przechodniem.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/bench_check.tscn [-- host|join <port>]

const PEAK: float = 10.5              ## [m/s] machnięcie głową albo ręką przy upadku; wystrzelony z zaklinowania ma dużo więcej
const SEED: int = 2

var bad: int = 0
var who: String = "sam"
var step: int = 0
var told: Dictionary = {}
var gen: WorldGenerator
var m: PedestrianManager


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "BenchCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	who = a[0] if a.size() > 0 else "sam"
	Company.save_path = "user://test_lawki_%s.cfg" % who
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
	if who == "join":
		await _sec(4.0)
		Net.join_game("127.0.0.1", int(a[1]))
	else:
		if who == "host":
			Net.host_game(int(a[1]))
			await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
			await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		if who == "host":
			Net.start_game()
		else:
			get_tree().change_scene_to_file(Net.level_scene)
	await _until(func() -> bool: return Net.players.size() == (1 if who == "sam" else 2) and get_tree().current_scene != null, 40.0)
	await _sec(1.5)
	if who != "join":
		var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
		pc.user_id = 1
		pc.crew_size = Net.players.size()
		pc._broadcast(1, JobComputer.FREE_ROAM, 1, SEED)
	await _until(func() -> bool:
		m = PedestrianManager.instance
		return m != null and (who == "join" or m._graph_ready), 60.0)
	gen = m.gen
	await _sec(2.0)
	if who != "join":
		await _until(func() -> bool: return not m.peds.is_empty(), 20.0)   # przechodnie wchodzą losowo, czasem po chwili
	print(who, " ławek: ", gen.props.benches.size(), ", przechodniów: ", m.peds.size())
	_ok("w mieście są ławki", gen.props.benches.size() > 20)
	if who == "sam":
		await _alone()
	else:
		await _pair()
	_end()


## Najbliższe wolne ławki przy chodniku, z miejscem z przodu i bez ludzi w pobliżu.
func _quiet(n: int, model: String = "") -> Array[ParkBench]:
	var out: Array[ParkBench] = []
	var all: Array = gen.props.benches.values()
	all.sort_custom(func(a: ParkBench, b: ParkBench) -> bool: return a.slot < b.slot)
	var me: Player = Net.get_player(1)
	for b: ParkBench in all:
		if gen.props.is_knocked(b.slot) or model != "" and b.kind != ParkBench.KINDS[model]:
			continue
		if not me._space_free(b.to_global(b.front(0)) + Vector3.UP * 0.05) or not me._space_free(b.to_global(b.front(1)) + Vector3.UP * 0.05):
			continue
		if m.graph.nearest(b.global_position, 9.0) < 0 or out.any(func(o: ParkBench) -> bool: return o.global_position.distance_to(b.global_position) < 40.0):
			continue
		out.append(b)
		if out.size() == n:
			break
	return out


## Staje przed miejscem `seat` i patrzy na nie.
func _stand(me: Player, b: ParkBench, seat: int, far: float = 1.5) -> void:
	me.global_position = b.to_global(Vector3(b.place(seat).x, 0.1, far))
	me.velocity = Vector3.ZERO
	await _sec(0.5)
	me.camera.look_at(b.to_global(b.place(seat) + Vector3.UP * 0.1))
	await _sec(0.05)


## E, jak z klawiatury: najpierw to, na co patrzy Interactor, potem reszta.
func _press(me: Player) -> void:
	if is_instance_valid(me.interactor.looked_at):
		me.interactor.looked_at.interact()
	else:
		me._on_interact()


func _ped(at: Vector3, variant: int = -1) -> Pedestrian:
	while variant >= 0 and Pedestrian.variant_for(m._next_id) != variant:
		m._next_id += 1
	var id: int = m._next_id
	m._next_id += 1
	var ped: Pedestrian = m._create(id, at, 0.0)
	ped._ground_y = ped.ground_at(at + Vector3.UP * 0.5)
	ped.node_b = m.graph.nearest(at, 60.0)
	ped.node_a = (m.graph.adj[ped.node_b] as Array)[0]
	ped.node_c = ped.pick_next(-1, ped.node_b)
	ped.speed_base = Pedestrian.WALK_SPEED * ped.pace()
	for peer in m._peers:
		m._rpc_spawn.rpc_id(peer, id, at, 0.0, m.time)
	return ped


## Sadza przechodnia, który stoi przed ławką i idzie do niej jak zwykle.
func _walk_to(b: ParkBench, seat: int, variant: int) -> Pedestrian:
	var ped: Pedestrian = _ped(b.to_global(Vector3(b.place(seat).x * 1.5, 0.05, 2.4)), variant)
	b.folk[seat] = ped
	ped.sit.bench = b
	ped.sit.seat = seat
	ped.has_goal = true
	ped.goal = b.to_global(b.front(seat))
	ped.goal_slack = 0.16
	return ped


func _legs(p: Player) -> Array[float]:
	var sk: Skeleton3D = p.get_model().skeleton
	var out: Array[float] = []
	for b: String in ["Foot.R", "Foot.L"]:
		var i: int = sk.find_bone(p.get_model().bone_name(b)) if p.get_model().has_method("bone_name") else sk.find_bone(b)
		out.append(p.to_local(sk.global_transform * sk.get_bone_global_pose(maxi(i, 0)).origin).z)
	return out


func _alone() -> void:
	var me: Player = Net.players.values()[0]
	var out: int = 0
	for b: ParkBench in gen.props.benches.values():
		var from: Vector3 = b.to_global(b.front(0))
		var n: int = m.graph.nearest(from, 16.0)
		if n >= 0:
			var to: Vector3 = (m.graph.pos[n] - from) * Vector3(1, 0, 1)
			out += int(m.peds.values()[0]._clear_dist(from, to.normalized(), to.length()) >= to.length() - 0.05)
	_ok("z wielu ławek da się wrócić na chodnik", out > gen.props.benches.size() / 5, "%d z %d" % [out, gen.props.benches.size()])
	var spots: Array[ParkBench] = _quiet(6)
	_ok("są ławki z wolnym miejscem przed nimi", spots.size() >= 5, spots.size())
	if OS.get_environment("CO") == "spadanie":
		await _falls(me)
		return
	var b: ParkBench = spots[0]
	# --- siadanie i wstawanie
	await _stand(me, b, 1)
	_ok("podpowiedź na wolnym miejscu", b.seat_text(0) == "Sit on the bench" and b.aim() == 1, "%s, miejsce %d" % [b.seat_text(0), b.aim()])
	_ok("celownik trafia w ławkę", me.interactor.looked_at is MiniSeat, me.interactor.looked_at)
	_press(me)
	await _sec(0.8)
	_ok("E = siedzi", me.minigame == b and b.me == 1, b.seats)
	var model: Vector3 = me.get_model().global_position
	_ok("postać jest na siedzisku", model.distance_to(b.to_global(b.ride(1).origin)) < 0.05, model.distance_to(b.to_global(b.ride(1).origin)))
	var eye: Vector3 = b.to_local(b.view(1).origin)
	_ok("kamera z przodu, z trzeciej osoby", eye.z > 1.2 and eye.length() > 2.0, eye)
	var lo: float = 9.0
	var hi: float = -9.0
	for k in 120:
		await get_tree().physics_frame
		var z: float = _legs(me)[0]
		lo = minf(lo, z)
		hi = maxf(hi, z)
	_ok("nogi się bujają", hi - lo > 0.08, "%.2f m" % (hi - lo))
	b.mouse(Vector2(300, -80), 0.003)
	b.leave()
	await _sec(0.4)
	_ok("wstaje przed ławką", me.minigame == null and b.to_local(me.global_position).z > 0.45 and not me.is_down(), b.to_local(me.global_position))
	# --- ktoś zabiera ławkę spod gracza
	await _stand(me, b, 0)
	_press(me)
	await _sec(0.8)
	gen.props._server_take(b.slot, 1)
	await _sec(1.5)
	_ok("ławka zabrana: gracz zlatuje", b.me < 0 and me.minigame == null, "%s, leży %s" % [spots[0].seats, me.is_down()])
	await _until(func() -> bool: return not me.is_down(), 12.0)
	_ok("wstał na nogi", not me.is_down() and me._space_free(me.global_position + Vector3.UP * 0.05), me.global_position)
	# --- przestawiona ławka
	var item: Grabbable = gen.props.item_of(b.slot)
	_ok("ławka jest przedmiotem", item != null and b.item == item, item)
	var to := Transform3D(Basis(Vector3.UP, 0.7) * item.global_basis, item.global_position + b.global_basis.z * 0.0 + Vector3.UP * 0.12)
	item.global_transform = to
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	await _sec(2.0)
	_ok("odstawiona prosto - znowu można siadać", b.usable(), "pion %.2f, spokój %.1f s" % [b.global_basis.y.y, b._still])
	await _stand(me, b, 1)
	_ok("celownik trafia w przestawioną", b.seat_text(0) != "" and me.interactor.looked_at is MiniSeat, "%s %s" % [b.seat_text(0), me.interactor.looked_at])
	_press(me)
	await _sec(1.5)
	_ok("siedzi na przestawionej, ławka stoi", me.minigame == b and b.usable() and item.linear_velocity.length() < 0.1, item.linear_velocity.length())
	item.apply_central_impulse(Vector3.UP * item.mass * 3.0 + b.global_basis.x * item.mass * 2.0)
	item.apply_torque_impulse(b.global_basis.z * item.mass * 1.2)
	await _sec(1.2)
	_ok("wywrócona zrzuca gracza", me.minigame == null, b.global_basis.y.y)
	await _until(func() -> bool: return not me.is_down(), 12.0)
	# --- przechodnie
	for i in 3 if OS.get_environment("CO") != "tlum" else 0:
		await _guest(me, spots[1 + i], [2, 9, 1][i], i % 2)
	await _crowd(me)


## Przechodzień dochodzi, siada, gracz siada obok, a potem ławka znika.
func _guest(me: Player, b: ParkBench, variant: int, seat: int) -> void:
	var name: String = Pedestrian.VARIANTS[variant]["name"]
	me.global_position = b.to_global(Vector3(-b.place(seat).x * 2.0, 0.1, 3.2))
	await _sec(0.3)
	var ped: Pedestrian = _walk_to(b, seat, variant)
	await _until(func() -> bool: return ped.state == Pedestrian.SIT and ped.sit.w >= 1.0, 9.0)
	if ped.state != Pedestrian.SIT:
		print("  cel ", ped.has_goal, " ", b.to_local(ped.goal), " ławka ", ped.sit.bench, " pauza ", ped.pause_t, " zajęty ", ped.busy, " odcinek ", ped.node_a, "->", ped.node_b, " nie siada już ", ped.sit._since)
	_ok("%s siada" % name, ped.state == Pedestrian.SIT and ped.sit.w >= 1.0, "%s, %s" % [ped.state, b.to_local(ped.global_position)])
	if ped.state != Pedestrian.SIT:
		return
	await _sec(0.3)
	var sk: Skeleton3D = ped.skeleton
	var hips: Vector3 = b.to_local(sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Hips")).origin)
	_ok("%s: biodra nad siedziskiem" % name, absf(hips.y - float(b.kind["top"]) - ped.sit.bottom()) < 0.04 and absf(hips.x - b.place(seat).x) < 0.05, hips)
	await _stand(me, b, seat)
	_ok("na zajęte się nie siada", b.seat_text(0) == "" and b.ped_on(seat) == ped, b.seat_text(0))
	_ok("siedzącego można zagadać", me.talk.target == ped and me.interactor.looked_at == null, "%s %s" % [me.talk.target, me.interactor.looked_at])
	var mate: Pedestrian = _walk_to(b, 1 - seat, 3)
	await _until(func() -> bool: return mate.state == Pedestrian.SIT and mate.sit.w >= 1.0, 9.0)
	_ok("drugi dosiada się", mate.state == Pedestrian.SIT, b.to_local(mate.global_position))
	mate.sit.stay = 0.0
	await _until(func() -> bool: return mate.state == Pedestrian.WALK, 4.0)
	_ok("nasiedział się i idzie dalej", mate.state == Pedestrian.WALK and mate.sit.bench == null and b.folk[1 - seat] == null, "stan %s od %.1f s, zajęty %s, odcinek %d, wstaje po %.1f, w %.2f, pośpiech %.1f, pauza %.1f, żyje %s" \
			% [mate.state, mate._state_t, mate.busy, mate.node_a, mate.sit.stay, mate.sit.w, mate._hurry_t, mate.pause_t, mate.is_inside_tree()])
	m._despawn(mate.id)
	await _stand(me, b, 1 - seat)
	_press(me)
	await _sec(1.0)
	_ok("gracz siada obok", me.minigame == b and b.me == 1 - seat, b.seats)
	await _sec(1.5)
	b.leave()
	await _sec(0.4)
	me.global_position = b.to_global(Vector3(-b.place(seat).x * 3.5, 0.1, 1.4))
	await _sec(0.2)
	var from: Vector3 = ped.global_position
	gen.props._server_take(b.slot, 1)
	await get_tree().physics_frame
	_ok("%s spada z zabranej ławki" % name, ped.state == Pedestrian.DOWN and b.folk[seat] == null)
	var fast: float = 0.0
	for k in 100:
		await get_tree().physics_frame
		for part: String in ped.ragdoll._parts:
			fast = maxf(fast, ped.ragdoll.body(part).linear_velocity.length())
	var pel: Vector3 = ped.ragdoll.pelvis_position()
	_ok("spada spokojnie, nie wystrzeliwuje", fast < PEAK and pel.distance_to(from) < 3.5, "do %.1f m/s, %.1f m" % [fast, pel.distance_to(from)])
	await _until(func() -> bool: return ped.is_standing(), 14.0)
	var said: String = ""
	for k in 240:
		await get_tree().physics_frame
		if m.social._bubbles.has(ped.id):
			said = str(m.social._minds[ped.id].line) if "line" in m.social._minds[ped.id] else "coś"
			break
	_ok("%s wstał" % name, ped.is_standing() and ped.state != Pedestrian.SIT, "%s, mówi: %s" % [ped.state, said])


## Każdy rodzaj przechodnia spada z ławki, którą ktoś właśnie zabrał: bez wystrzeliwania i bez klinowania się.
func _falls(me: Player) -> void:
	var list: Array = gen.props.benches.values().filter(func(b: ParkBench) -> bool: return me._space_free(b.to_global(b.front(0)) + Vector3.UP * 0.05))
	var home: Vector3 = Vector3.ZERO
	var most: int = -1
	for b: ParkBench in list:                              # tam, gdzie ławek jest najwięcej (dalej od gracza przechodnie znikają)
		var n: int = list.reduce(func(c: int, o: ParkBench) -> int: return c + int(o.global_position.distance_to(b.global_position) < 45.0), 0)
		if n > most:
			most = n
			home = b.to_global(b.front(1) + Vector3(0, 0.1, 1.0))
	me.global_position = home
	list = list.filter(func(b: ParkBench) -> bool: return b.global_position.distance_to(home) < 60.0)
	print("  ławek blisko siebie: ", list.size())
	await _sec(0.5)
	var at: int = 0
	for round_ in 2:
		var group: Array = []
		for variant in Pedestrian.VARIANTS.size():
			if at >= list.size():
				break
			var b: ParkBench = list[at]
			at += 1
			var ped: Pedestrian = _ped(b.to_global(b.front(0)), variant)
			ped.sit.take(b, false)
			ped.sit.start()
			ped.sit.stay = 999.0
			group.append([ped, b, 0.0, "", 0.0, ped.global_position])
		await _sec(1.0)
		for g: Array in group:
			gen.props._server_take((g[1] as ParkBench).slot, 1)
		for k in 150:
			await get_tree().physics_frame
			for g: Array in group:
				if not is_instance_valid(g[0]):
					continue
				var rag: Ragdoll = (g[0] as Pedestrian).ragdoll
				for part: String in rag._parts:
					var v: float = rag.body(part).linear_velocity.length()
					if v > float(g[2]):
						g[2] = v
						g[3] = part
						g[4] = k / 60.0
		for g: Array in group:
			if not is_instance_valid(g[0]):
				_ok("zniknął w trakcie", false)
				continue
			var pel: Vector3 = (g[1] as ParkBench).to_local((g[0] as Pedestrian).ragdoll.pelvis_position())
			_ok("%s" % Pedestrian.VARIANTS[(g[0] as Pedestrian).variant]["name"], float(g[2]) < PEAK and pel.length() < 4.0,
					"najszybciej %.1f m/s (%s po %.2f s), leży %s" % [g[2], g[3], g[4], pel])


## Miasto samo z siebie: ilu siedzi, czy wstają i idą dalej.
func _crowd(me: Player) -> void:
	var ever: Dictionary = {}
	var rose: Dictionary = {}
	var may: Dictionary = {}               # kazano mu wstać i miał dokąd pójść (z ławki za płotem nie schodzi się samemu)
	var worst: float = 0.0
	var share: float = 0.0
	var n: int = 0
	var secs: float = float(OS.get_environment("SEK")) if OS.get_environment("SEK") != "" else 150.0
	for ped: Pedestrian in m.peds.values():
		ped.sit.cool = minf(ped.sit.cool, 3.0)
	for k in int(secs * 4.0):
		await _sec(0.25)
		var now: int = 0
		for ped: Pedestrian in m.peds.values():
			if ped.state == Pedestrian.SIT:
				ever[ped.id] = ped.variant
				now += 1
				if ped.sit.w >= 1.0:
					worst = maxf(worst, ped.global_position.distance_to(ped.sit.perch()))
				if k % 40 == 39 and randf() < 0.3:
					if ped.sit._way_out():
						may[ped.id] = true
					ped.sit.stay = 0.0
			elif ever.has(ped.id) and ped.state == Pedestrian.WALK and ped.sit.bench == null:
				rose[ped.id] = true
			if ped.sit.bench != null and ped.sit.bench.folk[ped.sit.seat] != ped:
				bad += 1
				print("BŁĄD rezerwacja się rozjechała ", ped.id)
		share += float(now) / maxf(m.peds.size(), 1.0)
		n += 1
	for ped: Pedestrian in m.peds.values():
		if ped.state == Pedestrian.SIT:
			var from: Vector3 = ped.sit.bench.to_global(ped.sit.bench.front(ped.sit.seat))
			var near: int = m.graph.nearest(from, 99.0)
			var to: Vector3 = (m.graph.pos[near] - from) * Vector3(1, 0, 1)
			print("  siedzi ", ped.id, " ", ped._state_t, " z ", ped.sit.stay, " zajęty ", ped.busy, " odcinek ", ped.node_a, " do chodnika ", to.length(), " wolne ", ped._clear_dist(from, to.normalized(), to.length()), " o ", ped._last_hit)
	_ok("przechodnie sami siadają", ever.size() >= 1, "%d osób w %.0f s, średnio %.0f %% siedzi z %d" % [ever.size(), secs, share / n * 100.0, m.peds.size()])
	_ok("wstają i idą dalej", rose.size() > 0 or may.is_empty(), "%d z %d" % [rose.size(), may.size()])
	_ok("nie ześlizgują się", worst < 0.02, worst)


## Gość siedzi, host patrzy i zabiera mu ławkę. Potem przechodzień.
func _pair() -> void:
	var guest: Player = null
	for id: int in Net.players:
		if id != 1:
			guest = Net.players[id]
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var b: ParkBench
	if who == "host":
		b = _quiet(1)[0]
		_say.rpc("b", b.slot)
	else:
		await _until(func() -> bool: return told.has("b"), 20.0)
		b = gen.props.benches.get(told.get("b", -1))
		_ok("ta sama ławka u gościa", b != null, told.get("b"))
		if b == null:
			return
	me.global_position = b.to_global(Vector3(0.42, 0.1, 1.5) if who == "join" else Vector3(-2.4, 0.1, 1.8))
	await _sec(0.6)
	await _together(1)
	if who == "join":
		await _stand(me, b, 1)
		_press(me)
	await _sec(1.5)
	_ok("gość siedzi u obu", guest.minigame == b and b.seats[1] == guest.get_multiplayer_authority(), b.seats)
	var at: Vector3 = guest.get_model().global_position
	_ok("na siedzisku, a nie obok", at.distance_to(b.to_global(b.ride(1).origin)) < 0.08, at.distance_to(b.to_global(b.ride(1).origin)))
	await _together(2)
	var ped: Pedestrian
	if who == "host":
		ped = _walk_to(b, 0, 13)
		_say.rpc("p", ped.id)
		await _until(func() -> bool: return ped.state == Pedestrian.SIT and ped.sit.w >= 1.0, 10.0)
	else:
		await _until(func() -> bool: return told.has("p") and m.peds.has(told["p"]), 10.0)
		ped = m.peds.get(told.get("p", -1))
		await _until(func() -> bool: return ped != null and ped.state == Pedestrian.SIT and ped.sit.w >= 1.0, 12.0)
	await _sec(1.0)
	_ok("przechodzień siedzi u obu", ped != null and ped.state == Pedestrian.SIT and ped.sit.w >= 1.0 and b.ped_on(0) == ped, b.to_local(ped.global_position))
	await _together(3)
	if who == "host":
		gen.props.request_take(b.slot)
	await _sec(1.2)
	_ok("zabrana ławka zrzuca obu", guest.minigame == null and b.seats == [0, 0] and ped.state == Pedestrian.DOWN, "%s %s" % [b.seats, ped.state])
	await _until(func() -> bool: return not guest.is_down() and ped.is_standing(), 16.0)
	await _sec(0.5)
	_ok("obaj wstali", not guest.is_down() and ped.is_standing(), "%s %s" % [guest.is_down(), ped.state])
	_ok("model gościa na swoim miejscu", guest.get_model().position.length() < 0.35, guest.get_model().position)
	await _together(4)
	# przestawiona ławka: stoi u obu w tym samym miejscu i da się na niej siedzieć
	if who == "host":
		var item: Grabbable = gen.props.item_of(b.slot)
		item.global_transform = Transform3D(Basis(Vector3.UP, 0.5) * b._home.basis, item.global_position + Vector3.UP * 0.15) * Transform3D(Basis.IDENTITY, Vector3.ZERO)
		item.linear_velocity = Vector3.ZERO
		item.angular_velocity = Vector3.ZERO
	await _sec(3.0)
	await _together(5)
	_ok("odstawiona działa u obu", b.usable() and b.item != null, "%.2f %.1f" % [b.global_basis.y.y, b._still])
	if who == "join":
		await _stand(me, b, 1)
		_press(me)
	await _sec(1.5)
	_ok("gość siedzi na przestawionej", guest.minigame == b, b.seats)
	_say.rpc("poz_" + who, b.global_position)
	var other: String = "poz_join" if who == "host" else "poz_host"
	await _until(func() -> bool: return told.has(other), 5.0)
	_ok("ławka w tym samym miejscu", b.global_position.distance_to(told.get(other, Vector3.INF)) < 0.1, b.global_position.distance_to(told.get(other, Vector3.INF)))
	await _together(6)
	if who == "join":
		b.leave()
	await _sec(1.0)
	_ok("wstał", guest.minigame == null and b.seats == [0, 0], b.seats)
	await _together(7)


# --- Pomocnicze --------------------------------------------------------------------------------------------------------

func _ok(what: String, good: bool, extra: Variant = "") -> void:
	print("%s %s: %s  %s" % [who, "OK  " if good else "BŁĄD", what, extra])
	bad += 0 if good else 1


func _sec(t: float) -> void:
	for i in ceili(t * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _until(test: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not test.call() and Time.get_ticks_msec() - t < int(limit * 1000.0):
		await get_tree().physics_frame


@rpc("any_peer", "call_remote", "reliable")
func _say(what: String, value: Variant) -> void:
	told[what] = value


@rpc("any_peer", "call_remote", "reliable")
func _at_step(n: int) -> void:
	step = maxi(step, n)


func _together(n: int) -> void:
	_at_step.rpc(n)
	await _until(func() -> bool: return step >= n, 25.0)


func _end() -> void:
	print("KONIEC %s, błędów: %d" % [who, bad])
	await _sec(1.0)
	get_tree().quit(mini(bad, 1))
