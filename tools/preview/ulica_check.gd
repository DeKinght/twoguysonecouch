extends Node
## Nowa postać na ulicy (diler, żul): stoi, gada, idzie, siedzi na ławce, pada i wstaje. Żul do tego: zygzak i gleba, żebranie w obie strony,
## „Daj 5 zł", plączący się język i puszki z reklamówki.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/ulica_check.tscn -- kto=zul [zdjecia=<katalog>]
## We dwóch (bez --fixed-fps): ... -- host <port> i ... -- join <port>: gość żebrze od żula i daje mu 5 zł, obaj widzą glebę i puszki.

const SEED: int = 2

var bad: int = 0
var who: String = "zul"
var kind: int = 0
var shots: String = ""
var gen: WorldGenerator
var m: PedestrianManager
var me: Player
var side: String = ""
var port: int = 0
var told: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "UlicaCheck"
	get_tree().current_scene = null
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("kto="):
			who = a.trim_prefix("kto=")
		elif a.begins_with("zdjecia="):
			shots = a.trim_prefix("zdjecia=")
		elif a in ["host", "join"]:
			side = a
		elif a.is_valid_int():
			port = int(a)
	kind = ClientLines.STORY_KEYS.find(who)
	if shots != "":
		RenderingServer.render_loop_enabled = false
	Company.save_path = "user://test_ulica%s.cfg" % side
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
	if side == "join":
		await _sec(4.0)
		Net.join_game("127.0.0.1", port)
	else:
		if side == "host":
			Net.host_game(port)
			await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
			await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		if side == "host":
			Net.start_game()
		else:
			get_tree().change_scene_to_file(Net.level_scene)
	await _until(func() -> bool: return Net.players.size() == (1 if side == "" else 2) and get_tree().current_scene != null, 40.0)
	await _sec(1.5)
	if side != "join":
		var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
		pc.user_id = 1
		pc.crew_size = Net.players.size()
		pc._broadcast(1, JobComputer.FREE_ROAM, 1, SEED)
	await _until(func() -> bool:
		m = PedestrianManager.instance
		return m != null and (side == "join" or m._graph_ready), 60.0)
	gen = m.gen
	await _sec(1.0)
	me = Net.get_player(multiplayer.get_unique_id())
	if side != "":
		await _pair()
		await _sec(1.0)
		print("KONIEC ", side, ", błędów: ", bad)
		get_tree().quit(mini(bad, 100))
		return
	for ped: Pedestrian in m.peds.values():      # cisza na planie
		m._despawn(ped.id)
	m.set_process(false)
	var spot: int = _spot()
	var at: Vector3 = gen.graph_point(spot) if gen.has_method("graph_point") else m.graph.pos[spot]
	if kind == ClientLines.ZUL:
		await _drunk(at)
	await _poses(at)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


## Kawałek prostego chodnika z miejscem dookoła.
func _spot() -> int:
	var best: int = 0
	var room: float = -1.0
	for i in range(0, m.graph.pos.size(), 7):
		var p: Vector3 = m.graph.pos[i]
		if (m.graph.adj[i] as Array).size() != 2:
			continue
		var free: float = 9.0
		for k in 8:
			var d: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.UP * 0.8 + d * 9.0, 1)
			var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				free = minf(free, p.distance_to(hit["position"]))
		if free > room:
			room = free
			best = i
	return best


func _ped(at: Vector3) -> Pedestrian:
	while Pedestrian.variant_for(m._next_id) != kind:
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


func _near(ped: Pedestrian, far: float) -> void:
	me.global_position = ped.global_position + ped.facing() * far + Vector3.UP * 0.05
	me.velocity = Vector3.ZERO


func _last_line(ped: Pedestrian) -> String:
	var b: ClientBubble = m.social._bubbles.get(ped.id)
	return b._label.text if b != null and "_label" in b else ""


# --- Żul ----------------------------------------------------------------------------------------------------------

func _drunk(at: Vector3) -> void:
	# Język.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var changed: int = 0
	var lines: Array = PedLines.LINES["hello"]["all"] + PedLines.LINES["carry"]["all"]
	for i in 60:
		var line: String = lines[i % lines.size()]
		var s: String = ClientLines.slur(line, rng)
		changed += int(Lang._unmark(s) != line)      # bez niewidocznego znaku dla tłumacza
		if i < 5:
			print("    ", s)
	_ok("język się plącze (%d z 60)" % changed, changed > 15 and changed < 60)
	# Zygzak: ten sam odcinek, odchylenie od ścieżki.
	var ped: Pedestrian = _ped(at)
	_ok("ma reklamówkę i jest pijany", ped._case is CarrierBag and ped.drunk != null and ped.is_armed())
	me.global_position = at + Vector3(0, 30, 0)
	me.set_physics_process(false)
	var lo: float = 9.0
	var hi: float = -9.0
	var slow: float = 9.0
	var fast: float = 0.0
	var tilt: float = 0.0
	for i in 60 * 25:
		m.social._process(0.0)
		await get_tree().physics_frame
		if ped.state == Pedestrian.WALK and i > 60:
			lo = minf(lo, ped._cur_lat)
			hi = maxf(hi, ped._cur_lat)
			slow = minf(slow, ped.vel.length())
			fast = maxf(fast, ped.vel.length())
			tilt = maxf(tilt, Vector2(ped.model.rotation.x, ped.model.rotation.z).length())
	_ok("idzie zygzakiem (%.2f..%.2f m), raz wolniej, raz szybciej (%.2f..%.2f m/s), chwieje się (%.0f°)" % [lo, hi, slow, fast, rad_to_deg(tilt)],
			hi - lo > 0.3 and hi - lo < 1.6 and slow < 0.4 and fast > 0.6 and tilt > 0.05 and tilt < 0.25)
	# Gleba bez niczyjej pomocy.
	me.global_position = ped.global_position + Vector3(6, 0, 0)
	ped.drunk._fall = 0.3
	await _until(func() -> bool: return ped.state == Pedestrian.DOWN, 12.0)
	_ok("sam się przewrócił", ped.state == Pedestrian.DOWN and m.social.mind(ped).cause == "gleba")
	await _sec(1.0)
	var bag := ped._case as CarrierBag
	_ok("puszki poleciały (%d)" % bag._cans.size(), bag._cans.size() == CarrierBag.SPILL and not bag.visible)
	await _until(func() -> bool: return ped.is_standing(), 15.0)
	await _sec(0.6)
	_ok("wstał i pozbierał puszki, nie jest zły (%.1f)" % m.social.mind(ped).anger, ped.is_standing() and bag._cans.is_empty() and bag.visible and m.social.mind(ped).anger < 0.3)
	# Pieniądze.
	await _until(func() -> bool: return m.social._free(ped), 15.0)
	_near(ped, 1.6)
	var before: int = Company.money
	for i in 12:
		m.social.mind(ped).anger = 0.0
		m.social._coins_t = 0.0
		m.social.request_talk(ped, "coins")
		await _sec(0.15)
	_ok("nie da się od niego nic wyżebrać (%d zł)" % (Company.money - before), Company.money == before)
	Company.server_add_money(100 - Company.money, "test")
	m.social.mind(ped).anger = 3.0
	m.social.request_talk(ped, "give")
	await _sec(0.3)
	_ok("5 zł dla niego (zostało %d), wszystko wybaczył" % Company.money, Company.money == 95 and m.social.mind(ped).anger < 0.1)
	Company.server_add_money(3 - Company.money, "test")
	m.social.request_talk(ped, "give")
	await _sec(0.3)
	_ok("bez pieniędzy nic nie schodzi (%d)" % Company.money, Company.money == 3)
	Company.server_add_money(100 - Company.money, "test")
	# Sam zaczepia: kto przechodzi obok, ten usłyszy prośbę.
	var begged: int = 0
	for i in 20:
		var mind: PedSocial.Mind = m.social.mind(ped)
		m.social._finish(ped, mind)
		mind.remark_t = 0.0
		mind.anger = 0.0
		_near(ped, 1.8)
		m.social._said.clear()
		m.social._passing(me, 1)
		begged += int(m.social._said.any(func(s: String) -> bool: return s in PedLines.LINES["beg"][kind]))
		await get_tree().physics_frame
	_ok("zaczepia o pieniądze (%d z 20)" % begged, begged >= 8)
	# Szturchnięty czasem się kładzie.
	var fell: int = 0
	for i in 40:
		var mind: PedSocial.Mind = m.social.mind(ped)
		mind.bump_t = 0.0
		mind.anger = 0.0
		ped._immune_t = 0.0
		if not ped.is_standing():
			fell += 1
			await _until(func() -> bool: return ped.is_standing(), 15.0)
			await _sec(0.3)
			if fell == 3:
				break
			continue
		m.social._finish(ped, mind)
		m.social.on_bump(ped, 1)
		await get_tree().physics_frame
	_ok("szturchnięty czasem się przewraca", fell > 0)
	me.set_physics_process(true)
	m._despawn(ped.id)


## Gość gada z żulem, host liczy pieniądze; potem gleba.
func _pair() -> void:
	var guest: Player = Net.players.values().filter(func(p: Player) -> bool: return p.get_multiplayer_authority() != 1)[0]
	var ped: Pedestrian
	if side == "host":
		ped = _ped(m.graph.pos[_spot()])
		ped.drunk._fall = 999.0
		Company.server_add_money(50 - Company.money, "test")
		_say.rpc("p", ped.id)
		_say.rpc("at", ped.global_position)
	else:
		await _until(func() -> bool: return told.has("at"), 20.0)
	me.global_position = (told["at"] if side == "join" else ped.global_position) + Vector3(1.4 if side == "join" else 4.0, 0.2, 0.5)
	if side == "join":
		await _until(func() -> bool: return m.peds.has(told["p"]), 15.0)
		ped = m.peds.get(told["p"])
		_ok("gość widzi żula z reklamówką", ped != null and ped._case is CarrierBag and ped.drunk != null)
	await _together(1)
	if side == "join":
		me.global_position = ped.global_position + ped.facing() * 1.5 + Vector3.UP * 0.1
		await _sec(0.5)
		m.social.request_talk(ped, "coins")
		await _until(func() -> bool: return m.social._bubbles.has(ped.id), 4.0)
		_ok("odmówił gościowi", m.social._bubbles.has(ped.id))
	await _together(2)
	_ok("odmowa nic nie kosztuje (%d)" % Company.money, Company.money == 50)
	await _together(3)
	if side == "join":
		await _sec(1.5)
		me.global_position = ped.global_position + ped.facing() * 1.5 + Vector3.UP * 0.1
		await _sec(0.5)
		m.social.request_talk(ped, "give")
	await _until(func() -> bool: return Company.money == 45, 6.0)
	_ok("5 zł od gościa, u obu %d" % Company.money, Company.money == 45)
	await _together(4)
	if side == "host":
		ped.drunk.topple(ped.facing(), "gleba", 0)
	await _until(func() -> bool: return ped.state == Pedestrian.DOWN, 8.0)
	await _sec(0.6)
	var bag := ped._case as CarrierBag
	_ok("leży u obu, puszki też (%d)" % bag._cans.size(), ped.state == Pedestrian.DOWN and bag._cans.size() == CarrierBag.SPILL)
	await _until(func() -> bool: return ped.is_standing(), 15.0)
	await _sec(0.8)
	_ok("wstał u obu, puszki pozbierane", ped.is_standing() and bag._cans.is_empty() and bag.visible)
	await _together(5)


@rpc("any_peer", "call_remote", "reliable")
func _say(key: String, value: Variant) -> void:
	told[key] = value


## Czeka, aż drugi komputer dojdzie do tego samego miejsca.
func _together(step: int) -> void:
	_say.rpc("krok%d" % step, true)
	await _until(func() -> bool: return told.has("krok%d" % step), 25.0)


# --- Pozy i zdjęcia -----------------------------------------------------------------------------------------------

func _poses(at: Vector3) -> void:
	me.set_physics_process(false)
	var ped: Pedestrian = _ped(at)
	me.global_position = at + Vector3(4, 0, 4)
	await _sec(2.0)
	await _shot("1_idzie", ped, 0.8)
	m.social._begin(ped, m.social.mind(ped), PedSocial.SPEAK, 0)
	m.social.mind(ped).at = ped.global_position + ped.facing()
	m.social.mind(ped).wait = 30.0
	await _sec(1.2)
	await _shot("2_stoi", ped, 0.5)
	m.social._gesture(ped, "talk_open")
	m.social.mind(ped).gest_t = 20.0
	await _sec(1.2)
	await _shot("3_mowi", ped, -0.5)
	_ok("stoi i mówi", ped.is_standing())
	m.social._finish(ped, m.social.mind(ped))
	m.knock(ped, ped.facing() * 1.3 + Vector3.UP * 0.3, 1.05, false, "gleba", 0)
	await _sec(1.6)
	_ok("leży", ped.state == Pedestrian.DOWN)
	await _shot("4_lezy", ped, 0.6)
	await _until(func() -> bool: return ped.is_standing(), 15.0)
	await _sec(0.7)
	var head: Vector3 = ped.skeleton.global_transform * ped.skeleton.get_bone_global_pose(ped.skeleton.find_bone(HeadWear.HEAD)).origin
	_ok("wstał, głowa %.2f m nad ziemią" % (head.y - ped.global_position.y), ped.is_standing() and head.y - ped.global_position.y > 0.7)
	await _shot("5_wstal", ped, -0.4)
	# Ławka.
	var benches: Array = gen.props.benches.values().filter(func(b: ParkBench) -> bool: return b.usable() and b.item == null and b.folk[0] == null and b.folk[1] == null)
	benches.sort_custom(func(a: ParkBench, b: ParkBench) -> bool: return a.slot < b.slot)
	var bench: ParkBench = benches[0]
	ped.sit.quit()
	ped.sit.bench = bench
	ped.sit.seat = 0
	bench.folk[0] = ped
	me.global_position = bench.to_global(Vector3(2.5, 0.1, 5.0))
	ped.sit.start()
	await _sec(3.5)
	_ok("siedzi", ped.is_seated())
	await _shot("6_siedzi", ped, 0.7)
	await _shot("7_siedzi_bok", ped, 3.0)


func _shot(what: String, ped: Pedestrian, side: float) -> void:
	if shots == "":
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 42
	var f: Vector3 = ped.facing()
	var at: Vector3 = (ped.ragdoll.pelvis_position() if ped.state == Pedestrian.DOWN else Vector3(ped.global_position.x, ped.floor_y(), ped.global_position.z) + Vector3.UP * 0.66)
	cam.look_at_from_position(at + (f + f.cross(Vector3.UP) * side).normalized() * 2.2 + Vector3.UP * (0.4 if ped.state != Pedestrian.DOWN else 1.1), at)
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, what])
	print("zdjęcie ", what)
	cam.queue_free()


func _ok(what: String, good: bool) -> void:
	bad += int(not good)
	print("OK  " if good else "ŹLE ", what)


func _sec(t: float) -> void:
	for i in ceili(t * 60.0):
		await get_tree().physics_frame


func _until(test: Callable, limit: float) -> void:
	var t: float = 0.0
	while not test.call() and t < limit:
		await get_tree().physics_frame
		t += 1.0 / 60.0
