extends Node
## Minigierki w Siedzibie. Sam: wolne miejsca przy grach, zasady, rekordy, wyjście z gry.
## We dwóch (dwa procesy): kolejki w rzutkach, zespół, automat widziany przez kibica, siłomierz, siłowanie, konkurs, dojście w trakcie, zniknięcie gracza.
## godot --headless --path . --audio-driver Dummy res://tools/preview/minigames_check.tscn [-- host|join <port>]

const NAMES: Array[String] = ["Rzutki", "Zespol", "Reka", "Automat", "Silomierz"]

var bad: int = 0
var who: String = "sam"
var games: Dictionary = {}
var contest: HoopContest
var garage: GarageRoom
var step: float = 0          ## na którym kroku jest druga strona


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "MiniCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	who = a[0] if a.size() > 0 else "sam"
	Company.save_path = "user://test_minigry_%s.cfg" % who
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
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
	await _sec(2.0)
	for n: String in NAMES:
		games[n] = get_tree().current_scene.find_child(n, true, false)
		_check("gra %s stoi" % n, games[n] is MiniGame)
	garage = get_tree().current_scene.find_children("*", "GarageRoom", true, false)[0]
	contest = garage.contest
	if who == "sam":
		await _alone()
	else:
		await _pair()
	print("KONIEC %s, błędów: %d" % [who, bad])
	get_tree().quit(mini(bad, 1))


func _me() -> Player:
	return Net.get_player(multiplayer.get_unique_id())


## Obok gry `n`, potem E.
func _go(n: String, seat: int = -1, from: Vector3 = Vector3.INF) -> void:
	var g: MiniGame = games[n]
	_me().global_position = g.to_global((g.spot(maxi(seat, 0)).origin if from == Vector3.INF else from) + Vector3(0, 0.05, 0))
	await _sec(0.5)
	g._asked = 0.0
	g.join(seat)
	await _until(func() -> bool: return g.me >= 0, 3.0)
	_check("%s: gram" % n, g.me >= 0 and _me().minigame == g)


func _press(g: MiniGame, code: Key, down: bool = true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	g.key(e)


func _click(g: MiniGame, down: bool = true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	g.key(e)


# --- Sam ----------------------------------------------------------------------------------------------------------

func _alone() -> void:
	var p: Player = _me()
	# wolne miejsca: kapsuła gracza na miejscu gry w nic nie wchodzi (przy szpuli wolno zachodzić na brzeg blatu)
	for n: String in NAMES:
		var g: MiniGame = games[n]
		for i in g.seats.size():
			var shape := CapsuleShape3D.new()
			shape.radius = 0.30
			shape.height = 1.4
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.transform = Transform3D(Basis.IDENTITY, g.to_global(g.spot(i).origin + Vector3(0, 0.85, 0)))
			q.collision_mask = p.collision_mask
			q.exclude = [p.get_rid()]
			var hits: Array = p.get_world_3d().direct_space_state.intersect_shape(q, 6).map(func(h: Dictionary) -> String: return "%s/%s" % [h["collider"].get_parent().name, h["collider"].name])
			_check("%s, miejsce %d wolne %s" % [n, i, hits], hits.is_empty() or n == "Reka")
			var floor_hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q.transform.origin, q.transform.origin + Vector3.DOWN * 1.2, p.collision_mask, [p.get_rid()]))
			_check("   podłoga na wysokości gry", not floor_hit.is_empty() and absf(floor_hit["position"].y - g.to_global(g.spot(i).origin).y) < 0.03)
	# rzutki: 301 w 9 lotkach (T20 x6 = 360 to fura, więc 180 + 60 + 57 + D2)
	var d: DartsGame = games["Rzutki"]
	await _go("Rzutki")
	d._server_throw(0, _dart("T20")); d._server_throw(0, _dart("T20")); d._server_throw(0, _dart("T20"))
	_check("180: zostaje %d" % d.left_pts[0], d.left_pts[0] == 121)
	await _until(func() -> bool: return d.phase == DartsGame.PLAY, 6.0)
	d._server_throw(0, _dart("T20")); d._server_throw(0, _dart("T20")); d._server_throw(0, _dart("20"))
	_check("fura cofa do 121 (jest %d)" % d.left_pts[0], d.left_pts[0] == 121)
	await _until(func() -> bool: return d.phase == DartsGame.PLAY, 6.0)
	d._server_throw(0, _dart("T20")); d._server_throw(0, _dart("T19")); d._server_throw(0, _dart("D2"))
	_check("koniec na zero: faza %d, zostało %d" % [d.phase, d.left_pts[0]], d.phase == DartsGame.WON and d.left_pts[0] == 0)
	_check("rekord rzutek %s" % [Company.records.get("rzutki")], int(Company.records.get("rzutki", {}).get("score", 0)) == 9)
	_check("gorszy wynik nie bije rekordu", not Company.server_record("rzutki", "X", 12, true) and Company.server_record("rzutki", "Y", 8, true))
	d.leave()
	await _sec(0.3)
	_check("koniec rzutek", p.minigame == null and d.me == -1)
	# rzut i od razu wyjście: lotka w powietrzu nie przenosi starego wyniku do następnej partii
	await _sec(0.5)
	await _go("Rzutki")
	d._server_throw(0, _dart("T20"))
	d.leave()
	await _sec(1.0)
	await _go("Rzutki")
	await _sec(0.6)
	_check("nowa partia od 301 (jest %d, faza %d, lotek w powietrzu %d)" % [d.left_pts[0], d.phase, d._flying.size()], d.left_pts[0] == DartsGame.START and d.my_turn() and d._flying.is_empty())
	d.leave()
	await _sec(0.5)
	# zespół: cała krótka piosenka zagrana idealnie
	var b: BandGame = games["Zespol"]
	await _go("Zespol", 0)
	b._ask_song(0)
	await _sec(0.3)
	_check("piosenka gra (%d nut)" % b._notes.size(), b.song == 0 and b._notes.size() > 20)
	b.use_audio_clock = false
	Engine.time_scale = 4.0
	var t0: int = Time.get_ticks_msec()
	while b.song >= 0 and Time.get_ticks_msec() - t0 < 40000:
		while b._next < b._notes.size() and b.song >= 0 and b.clock >= float(b._notes[b._next][0]) - 0.02 and int(b._notes[b._next][2]) == -1:
			var was: int = b._next
			_press(b, BandGame.CHORD_KEYS[int(b._notes[was][1])])
			if b._next == was:
				break
		await get_tree().process_frame
	Engine.time_scale = 1.0
	_check("piosenka do końca: %s, rekord %s" % [b.last_result, Company.records.get("zespol_" + String(b.songs[0]["id"]))], b.song < 0 and int(b.last_result) >= 60 and Company.records.has("zespol_" + String(b.songs[0]["id"])))
	b.leave()
	await _sec(0.5)
	# przewrócenie wyrzuca z gry
	await _go("Silomierz")
	p.knock_down(Vector3(1, 0, 0), 2.0)
	await _sec(0.3)
	_check("przewrócony nie gra", p.minigame == null and games["Silomierz"].seats[0] == 0)
	await _until(func() -> bool: return not p.is_down(), 12.0)
	await _sec(1.0)
	# siłomierz: skala
	_check("siła: max %d, słaby %d, krzywy %d" % [StrengthGame.weigh(1, 0), StrengthGame.weigh(0.3, 0), StrengthGame.weigh(1, 1)], StrengthGame.weigh(1, 0) == 200 and StrengthGame.weigh(0.3, 0) < 50 and StrengthGame.weigh(1, 1) < 100)
	await _bed_trap()
	await _strength()
	await _arcade()
	games["Automat"].leave()
	await _sec(0.5)
	# konkurs: punkty z dwóch trafień, 60 s przyspieszone
	contest.interact()
	await _sec(0.2)
	_check("konkurs trwa", contest.left > 55.0)
	await _basket()
	contest.points = 0
	contest._by.clear()
	contest.server_basket(1, 3)
	garage._rpc_basket(3)
	contest.server_basket(1, 2)
	garage._rpc_basket(2)
	contest.left = 0.5
	await _sec(1.0)
	_check("konkurs: %d pkt, rekord %s" % [contest.points, Company.records.get("kosz")], contest.left < 0.0 and int(Company.records.get("kosz", {}).get("score", 0)) == 5)
	# rekordy zostają w zapisie
	var had: Dictionary = Company.records.duplicate(true)
	Company.records = {}
	Company.load_save()
	_check("rekordy w zapisie (%d)" % Company.records.size(), Company.records.size() == had.size() and had.size() >= 5)
	# siłowanie w pojedynkę: czeka i puszcza
	await _go("Reka")
	_check("siłowanie czeka na rywala", games["Reka"].phase == ArmGame.WAIT)
	games["Reka"].leave()
	await _sec(1.0)
	_check("wstał od stołu, stoi na nogach", p.minigame == null and p.is_on_floor())


## Kosz: piłka przez środek się liczy, z boku odbija się od obręczy, a pachołek nie daje punktów.
func _basket() -> void:
	var ball: Grabbable
	var cone: Grabbable
	for node: Node in garage.find_children("Rzecz*", "", false, false):
		ball = node if (node as Grabbable).roller else ball
		cone = node if (node as Grabbable).item_name == "Traffic Cone" else cone
	_check("piłka ma %.2f m" % ball.size.x, ball.size.x > 0.28 and ball.size.x < GarageRoom.HOOP_R * 1.2)
	var hoop: Vector3 = garage.to_global(GarageRoom.HOOP)
	for d: Array in [[ball, Vector3(0.05, 0.8, 0), "piłka przez środek", 2], [ball, Vector3(0.05, 0.8, -0.32), "piłka w obręcz", 0], [cone, Vector3(0, 0.8, 0), "pachołek", 0], [ball, Vector3(0, -0.8, -0.1), "piłka od dołu", 0]]:
		var it: Grabbable = d[0]
		contest.points = 0
		it.sleeping = false
		it.angular_velocity = Vector3.ZERO
		it.global_position = hoop + garage.global_basis * (d[1] as Vector3)
		it.linear_velocity = Vector3(0, 3.2 if d[1].y < 0.0 else 0.0, 0)
		var top: float = 0.0
		var under: bool = false
		for i in 70:
			await get_tree().physics_frame
			under = under or it.global_position.y < hoop.y - 0.2
			if under or it.linear_velocity.y > 0.0:
				top = maxf(top, it.linear_velocity.y)
		_check("%s: %d pkt, odbicie %.1f m/s" % [d[2], contest.points, top], contest.points == d[3] and (top > 0.6 or d[2] != "piłka w obręcz"))
		await _sec(1.3)


func _dart(what: String) -> Vector2:
	var n: int = int(what.trim_prefix("T").trim_prefix("D"))
	var r: float = 0.52 if what[0] == "T" else (0.84 if what[0] == "D" else 0.3)
	return Vector2(sin(TAU / 20.0 * DartsGame.ORDER.find(n)), cos(TAU / 20.0 * DartsGame.ORDER.find(n))) * r * DartsGame.R


## Udawane łóżko tuż przed oczami: liczy, ile razy E go użyło.
class Trap extends StaticBody3D:
	var used: int = 0

	func interact_text() -> String:
		return "Go to sleep"

	func interact() -> void:
		used += 1


## E kończy grę na gitarze i nic więcej: łóżko, na które się wtedy patrzy, czeka na następne wciśnięcie.
func _bed_trap() -> void:
	var b: BandGame = games["Zespol"]
	await _go("Zespol", 0)
	await _sec(0.6)
	var trap := Trap.new()
	trap.collision_layer = Door.INTERACT_LAYER
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(1.6, 1.6, 0.1)
	trap.add_child(cs)
	add_child(trap)
	var eye: Camera3D = _me().camera
	trap.global_transform = Transform3D(eye.global_basis.orthonormalized(), eye.global_position - eye.global_basis.z * 0.6)
	await _sec(0.2)
	Input.action_press("interact")
	await _sec(0.4)
	_check("E kończy gitarę, a łóżka obok nie rusza", b.me < 0 and trap.used == 0)
	Input.action_release("interact")
	await _sec(0.2)
	trap.global_transform = Transform3D(eye.global_basis.orthonormalized(), eye.global_position - eye.global_basis.z * 0.6)
	await _sec(0.2)
	Input.action_press("interact")
	await _sec(0.2)
	_check("następne E już go używa", trap.used == 1)
	Input.action_release("interact")
	trap.queue_free()
	await _sec(0.3)


func _strength() -> void:
	var s: StrengthGame = games["Silomierz"]
	await _go("Silomierz")
	_click(s)
	await _sec(0.3)
	await _until(func() -> bool: return s.power_now() > 0.8, 3.0)
	_click(s)
	await _until(func() -> bool: return absf(s.aim_now()) < 0.3, 3.0)
	_click(s)
	await _until(func() -> bool: return s.phase == StrengthGame.SHOW, 3.0)
	await _until(func() -> bool: return s.phase == StrengthGame.READY, 6.0)
	_check("siłomierz: %d kg, rekord %s" % [s._kg, Company.records.get("silomierz")], s._kg > 60 and int(Company.records.get("silomierz", {}).get("score", 0)) >= s._kg)
	s.leave()
	await _sec(0.5)


func _arcade() -> void:
	var g: ArcadeGame = games["Automat"]
	await _go("Automat")
	_press(g, KEY_SPACE)
	await _until(func() -> bool: return g.phase == ArcadeGame.RUN, 2.0)
	for i in 5:
		await _until(func() -> bool: return g.spawn_t > 0.2 and absf(g.slide() - float(g.tower[-1][0])) < 14.0, 5.0)
		var had: int = g.tower.size()
		_press(g, KEY_SPACE)
		await _until(func() -> bool: return g.tower.size() > had or g.phase != ArcadeGame.RUN, 2.0)
	_check("automat: %d pięter" % g.floors(), g.floors() == 5)
	await _until(func() -> bool: return absf(g.slide() - float(g.tower[-1][0])) > 92.0, 5.0)
	_press(g, KEY_SPACE)
	await _until(func() -> bool: return g.phase == ArcadeGame.OVER, 2.0)
	await _sec(0.5)
	_check("automat: koniec, rekord %s" % [Company.records.get("automat")], g.phase == ArcadeGame.OVER and int(Company.records.get("automat", {}).get("score", 0)) == 5)


# --- We dwóch -----------------------------------------------------------------------------------------------------

func _pair() -> void:
	var host: bool = who == "host"
	await _both(1)
	# rzutki: klient zaczyna, host dochodzi
	var d: DartsGame = games["Rzutki"]
	if host:
		await _until(func() -> bool: return d.count() == 1, 8.0)
		await _go("Rzutki")
	else:
		await _go("Rzutki")
		await _until(func() -> bool: return d.count() == 2, 8.0)
	_check("obaj przy tarczy: %s" % [d.seats], d.count() == 2 and d.turn == (1 if host else 0) - (1 if host else 0))
	if not host:
		_check("kolejka klienta", d.my_turn())
		for i in 3:
			d._rpc_ask_throw.rpc_id(1, _dart("T20"))
	await _until(func() -> bool: return d.turn == 1 and d.phase == DartsGame.PLAY, 8.0)
	_check("po trzech lotkach klienta rzuca host: %s" % [d.left_pts], d.left_pts[0] == 121 and d.turn == 1 and (d.me == 1) == host)
	if host:
		d._server_throw(1, _dart("20"))
	await _until(func() -> bool: return d.left_pts[1] == 281, 5.0)
	_check("rzut hosta u obu: %s" % [d.left_pts], d.left_pts[1] == 281)
	await _both(2)
	if not host:
		d.leave()
	await _until(func() -> bool: return d.count() == 1, 5.0)
	_check("klient odszedł, zostaje host: %s" % [d.seats], d.seats[0] == 0 and d.seats[1] == 1 and d.turn == 1)
	await _both(3)
	if host:
		d.leave()
	await _until(func() -> bool: return d.count() == 0, 5.0)
	# klient rzuca i od razu odchodzi: kolejka przechodzi na hosta, a lotka w locie jej nie cofa
	# (host po swojej grze stoi jeszcze na linii rzutu, klient podchodzi z boku)
	await _both(3.1)
	if not host:
		await _go("Rzutki", -1, Vector3(0.5, 0, 1.2))
	await _until(func() -> bool: return d.count() == 1, 8.0)
	await _sec(1.0)
	_check("kto stał na linii, nie obrywa (%s, %s)" % [Net.get_player(1).is_down(), p_down()], not p_down())
	if host:
		await _go("Rzutki", -1, Vector3(-0.2, 0, 1.0))
	await _until(func() -> bool: return d.count() == 2, 8.0)
	await _both(3.2)
	if not host:
		d._rpc_ask_throw.rpc_id(1, _dart("T20"))
		d.leave()
	await _until(func() -> bool: return d.count() == 1, 5.0)
	await _sec(1.0)
	_check("rzucił i odszedł: rzuca host (kolejka %d, faza %d)" % [d.turn, d.phase], d.turn == 1 and d.phase == DartsGame.PLAY)
	await _both(3.3)
	if host:
		d.leave()
	await _until(func() -> bool: return d.count() == 0, 5.0)
	await _sec(0.5)
	# zespół: gitara klient, bębny host; ta sama piosenka u obu
	var b: BandGame = games["Zespol"]
	await _go("Zespol", 1 if host else 0)
	await _both(4)
	_check("cały zespół %s" % [b.seats], b.count() == 2)
	if not host:
		b._ask_song(1)
	await _until(func() -> bool: return b.song == 1, 5.0)
	await _sec(3.5)
	_check("piosenka u obu, zegar %.2f, moje nuty %d" % [b.clock, b._notes.size()], b.song == 1 and b.clock > 0.0 and b._notes.size() > 10)
	await _both(5)
	if host:
		b._ask_song(-1)
	await _until(func() -> bool: return b.song < 0, 5.0)
	_check("stop u obu", b.song < 0)
	await _both(6)
	b.leave()
	await _until(func() -> bool: return b.count() == 0, 5.0)
	# automat: gra klient, host kibicuje
	var g: ArcadeGame = games["Automat"]
	if not host:
		await _arcade()
	await _both(7, 40.0)
	_check("wieża u obu: %d pięter, faza %d, rekord %s" % [g.floors(), g.phase, Company.records.get("automat")], g.floors() == 5 and g.phase == ArcadeGame.OVER and int(Company.records.get("automat", {}).get("score", 0)) == 5)
	await _both(8)
	if not host:
		g.leave()
		await _sec(0.5)
		await _strength()
	await _both(9, 30.0)
	_check("siłomierz: rekord klienta u obu %s" % [Company.records.get("silomierz")], Company.records.has("silomierz"))
	# siłowanie: host wygrywa
	var r: ArmGame = games["Reka"]
	await _go("Reka", 0 if host else 1)
	await _until(func() -> bool: return r.phase == ArmGame.FIGHT, 8.0)
	_check("siłowanie ruszyło u obu", r.phase == ArmGame.FIGHT)
	if not host:
		r._needle = r._green.x
		_click(r)
	await _until(func() -> bool: return r.tilt > 0.0, 3.0)
	_check("klient pcha: %.2f" % r.tilt, r.tilt > 0.0)
	await _both(10)
	if host:
		for i in 12:
			r._server_push(0, true)
	await _until(func() -> bool: return r.phase == ArmGame.DONE, 5.0)
	_check("wygrał host, mistrz %s" % [Company.records.get("reka")], r.winner == 0 and Company.records.has("reka"))
	await _both(11)
	# rewanż: host wstaje w trakcie, więc wygrywa klient
	await _sec(1.4)
	if host:
		r._server_push(0, true)
	await _until(func() -> bool: return r.phase == ArmGame.FIGHT, 8.0)
	await _both(12)
	if host:
		r.leave()
	await _until(func() -> bool: return r.phase != ArmGame.FIGHT, 5.0)
	_check("host wstał od stołu: wygrywa klient (faza %d, zwycięzca %d, mistrz %s)" % [r.phase, r.winner, Company.records.get("reka")], r.phase == ArmGame.DONE and r.winner == 1)
	await _both(13)
	r.leave()
	await _sec(0.5)
	# konkurs: guzik wciska klient, trafiają obaj
	if not host:
		contest.interact()
	await _until(func() -> bool: return contest.left > 0.0, 5.0)
	_check("konkurs u obu", contest.left > 50.0)
	await _both(14)
	if host:
		for hit: Array in [[1, 2], [Net.players.keys().filter(func(k: int) -> bool: return k != 1)[0], 3]]:
			contest.server_basket(hit[0], hit[1])
			garage.tell(&"_rpc_basket", [hit[1]])
		await _sec(0.5)
		contest.left = 0.2
	await _until(func() -> bool: return contest.left < 0.0, 5.0)
	_check("konkurs: %d pkt, najlepszy %s" % [contest.points, Company.records.get("kosz")], contest.points == 5 and int(Company.records.get("kosz", {}).get("score", 0)) == 5)
	await _both(15)
	# klient siada do automatu i znika bez pożegnania
	if not host:
		await _go("Automat")
		await _sec(1.0)
		multiplayer.multiplayer_peer.close()
		return
	await _until(func() -> bool: return g.count() == 1, 8.0)
	_check("klient przy automacie", g.count() == 1)
	await _until(func() -> bool: return g.count() == 0, 20.0)
	_check("po zniknięciu klienta automat wolny", g.count() == 0)
	await _go("Automat")
	g.leave()


func p_down() -> bool:
	return Net.players.values().any(func(q: Player) -> bool: return q.is_down())


## Obie strony dotarły do kroku n.
func _both(n: float, limit: float = 20.0) -> void:
	_rpc_step.rpc(n)
	await _until(func() -> bool: return step >= n, limit)
	if step < n:
		_check("druga strona nie dotarła do kroku %.1f" % n, false)
	await _sec(0.3)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_step(n: float) -> void:
	step = n


func _sec(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
