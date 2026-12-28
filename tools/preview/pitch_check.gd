extends Node
## Boisko (SportsPitch, KickBall). Sam: gole, kosze, prowadzenie piłki, kopnięcie E, trybuna, zgubiona piłka.
## We dwóch (dwa procesy): gość kopie i prowadzi piłkę, obaj widzą ją w tym samym miejscu i mają ten sam wynik.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/pitch_check.tscn [-- host|join <port>]

const SEED: int = 2

var bad: int = 0
var who: String = "sam"
var step: int = 0
var told: Dictionary = {}
var pitch: SportsPitch


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "PitchCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	who = a[0] if a.size() > 0 else "sam"
	Company.save_path = "user://test_boisko_%s.cfg" % who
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
	var found: Array = []
	for k in 200:
		found = get_tree().root.find_children("Boisko0", "SportsPitch", true, false)
		if not found.is_empty():
			break
		await _sec(0.25)
	_ok("boisko jest w mieście", not found.is_empty())
	if found.is_empty():
		_end()
		return
	pitch = found[0]
	await _sec(2.0)
	if who == "sam":
		await _alone()
	else:
		await _pair()
	_end()


func _alone() -> void:
	var me: Player = Net.players.values()[0]
	var ball: KickBall = pitch.balls[0]
	var bb: KickBall = pitch.balls[1]
	var gx: float = pitch.field.x * 0.5
	print("pole ", pitch.field, " plac ", pitch.room, " y ", pitch.global_position.y)
	me.global_position = pitch.to_global(Vector3(-1.5, 0.1, 0))
	await _sec(1.0)
	_ok("piłka leży", absf(pitch.to_local(ball.global_position).y - 0.17) < 0.03, pitch.to_local(ball.global_position))
	_ok("gracz stoi na płycie", absf(pitch.to_local(me.global_position).y - 0.03) < 0.03, pitch.to_local(me.global_position).y)
	# strzał z 7 m
	for n in 3:
		ball.server_home(pitch.to_global(Vector3(gx - 7.0, 0.2, 0.4 * n)))
		me.global_position = pitch.to_global(Vector3(gx - 8.0, 0.05, 0.4 * n))
		await _sec(0.6)
		var was: int = pitch.score[0]
		var dir: Vector3 = (pitch.global_basis.x * cos(0.25) + Vector3.UP * sin(0.25))
		ball.request_kick(dir * [11.0, 14.0, 17.0][n])
		await _sec(1.6)
		_ok("gol %d" % n, pitch.score[0] == was + 1, "%s  piłka %s" % [pitch.score, pitch.to_local(ball.global_position)])
		await _sec(2.5)
		_ok("piłka wraca na środek", Vector2(pitch.to_local(ball.global_position).x, pitch.to_local(ball.global_position).z).length() < 1.5, pitch.to_local(ball.global_position))
	# obok bramki i nad poprzeczką
	ball.server_home(pitch.to_global(Vector3(gx - 5.0, 0.2, 2.4)))
	me.global_position = pitch.to_global(Vector3(gx - 6.0, 0.05, 2.4))
	await _sec(0.5)
	var s0: int = pitch.score[0]
	ball.request_kick(pitch.global_basis.x * 14.0 + Vector3.UP * 3.0)
	await _sec(1.5)
	_ok("obok bramki to nie gol", pitch.score[0] == s0, pitch.to_local(ball.global_position))
	ball.server_home(pitch.to_global(Vector3(gx - 5.0, 0.2, 0.0)))
	me.global_position = pitch.to_global(Vector3(gx - 6.0, 0.05, 0.0))
	await _sec(0.5)
	ball.request_kick(pitch.global_basis.x * 9.0 + Vector3.UP * 8.0)
	await _sec(2.0)
	_ok("nad poprzeczką to nie gol", pitch.score[0] == s0, pitch.to_local(ball.global_position))
	# kosz: rzut z góry
	for i in 2:
		bb.server_home(pitch.hoops[i].global_position + Vector3.UP * 0.6)
		bb.sleeping = false
		await _sec(0.3)
		var low := 9.0
		for k in 50:
			await get_tree().physics_frame
			low = minf(low, pitch.to_local(bb.global_position).y)
		_ok("kosz %d zaliczony" % i, pitch._basket_at.has(bb), low)
		pitch._basket_at.clear()
	bb.server_home(pitch.hoops[0].global_position + Vector3(0, 0.5, 0) + pitch.global_basis * Vector3(0, 0, 0.46))
	await _sec(1.0)
	_ok("obok obręczy to nie punkt", not pitch._basket_at.has(bb))
	# prowadzenie: gracz biegnie w piłkę
	ball.server_home(pitch.to_global(Vector3(-3.0, 0.2, 0)))
	me.global_position = pitch.to_global(Vector3(-5.0, 0.05, 0))
	await _sec(0.5)
	me.rotation.y = pitch.global_rotation.y - PI * 0.5
	Input.action_press("move_forward")
	var far := 0.0
	var seen := 0.0
	for k in 110:
		await get_tree().physics_frame
		far = maxf(far, pitch.to_local(ball.global_position).x)
		seen = maxf(seen, pitch.to_local(ball.global_position).x - pitch.to_local(me.global_position).x)
	Input.action_release("move_forward")
	_ok("prowadzenie piłki", far > 1.0, "piłka %.1f, gracz %.1f, najdalej przed nim %.1f, leży: %s" % [pitch.to_local(ball.global_position).x, pitch.to_local(me.global_position).x, seen, me.is_down()])
	await _sec(1.0)
	# E przy nogach
	ball.server_home(me.global_position - me.global_basis.z * 0.7 + Vector3.UP * 0.1)
	await _sec(0.4)
	_ok("E przy nogach", me.interactor.looked_at == ball, me.interactor.looked_at)
	if me.interactor.looked_at != null: me.interactor.looked_at.interact()
	await _sec(0.2)
	_ok("kopnięta", ball.linear_velocity.length() > 5.0, ball.linear_velocity.length())
	# złapanie
	ball.server_home(pitch.to_global(Vector3(0, 0.3, 0)))
	# trybuna
	me.global_position = pitch.to_global(Vector3(3.1, 0.05, pitch.field.y * 0.5 + 0.3))
	me.rotation.y = pitch.global_rotation.y + PI
	await _sec(0.3)
	Input.action_press("move_forward")
	await _sec(1.6)
	Input.action_release("move_forward")
	_ok("wejście na trybunę schodkami", pitch.to_local(me.global_position).y > 0.8, pitch.to_local(me.global_position))
	# zgubiona
	me.global_position = pitch.to_global(Vector3(-8, 0.05, 0))
	ball.global_position = pitch.to_global(Vector3(60, 1.0, 0))
	await _sec(12.0)
	_ok("zgubiona wróciła", pitch.to_local(ball.global_position).length() < 2.0, pitch.to_local(ball.global_position))


## Gość gra, host patrzy (piłkę liczy host).
func _pair() -> void:
	var ball: KickBall = pitch.balls[0]
	var gx: float = pitch.field.x * 0.5
	var guest: Player = null
	for id: int in Net.players:
		if id != 1:
			guest = Net.players[id]
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	me.global_position = pitch.to_global(Vector3(gx - 7.0, 0.1, 0) if who == "join" else Vector3(-6.0, 0.1, 4.0))
	await _together(1)
	if who == "host":
		ball.server_home(pitch.to_global(Vector3(gx - 6.0, 0.25, 0)))
	await _sec(1.5)
	if who == "join":
		_ok("piłka u gościa tam, gdzie ustawił ją host", pitch.to_local(ball.global_position).distance_to(Vector3(gx - 6.0, 0.17, 0)) < 0.2, pitch.to_local(ball.global_position))
		ball.request_kick(pitch.global_basis.x * 13.0 + Vector3.UP * 2.5)
	await _until(func() -> bool: return pitch.score[0] == 1, 6.0)
	_ok("gol gościa zaliczony u obu", pitch.score[0] == 1 and pitch._digits[0].text == "1", pitch.score)
	if who == "host":
		_ok("host wie, kto strzelił", ball.kicked_by == guest.get_multiplayer_authority())
	await _together(2)
	await _sec(4.0)
	_ok("piłka wróciła na środek", Vector2(pitch.to_local(ball.global_position).x, pitch.to_local(ball.global_position).z).length() < 1.5, pitch.to_local(ball.global_position))
	await _together(3)
	if who == "host":
		ball.server_home(pitch.to_global(Vector3(-2.0, 0.25, 0)))
	else:
		me.global_position = pitch.to_global(Vector3(-4.0, 0.1, 0))
		me.rotation.y = pitch.global_rotation.y - PI * 0.5
	await _sec(1.0)
	await _together(4)
	if who == "join":
		Input.action_press("move_forward")
	var far: float = -9.0
	for k in 100:
		await get_tree().physics_frame
		far = maxf(far, pitch.to_local(ball.global_position).x)
	Input.action_release("move_forward")
	_ok("gość prowadzi piłkę", far > 0.0, "dojechała do %.1f" % far)
	await _sec(3.0)
	await _together(5)
	if who == "host":
		_say.rpc("at", ball.global_position)
	await _until(func() -> bool: return who == "host" or told.has("at"), 6.0)
	if who == "join":
		_ok("piłka w tym samym miejscu u obu", ball.global_position.distance_to(told["at"]) < 0.25, ball.global_position.distance_to(told["at"]))
	await _together(6)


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
