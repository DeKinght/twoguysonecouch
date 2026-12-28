extends Node
## Plac zabaw (PlayToy). Sam: huśtawka (rozbujanie, obrót przez drążek, skok, telemark), karuzela, kaczka, zjeżdżalnia, rekordy.
## We dwóch (dwa procesy): gość się bawi, host widzi go na zabawce w tym samym miejscu, może go popchnąć, rekord mają wspólny.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/playground_check.tscn [-- host|join <port>]

const SEED: int = 2

var bad: int = 0
var who: String = "sam"
var step: int = 0
var told: Dictionary = {}
var toys: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "PlaygroundCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	who = a[0] if a.size() > 0 else "sam"
	Company.save_path = "user://test_plac_%s.cfg" % who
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
	for k in 200:
		for t: Node in get_tree().root.find_children("Zabawka*", "PlayToy", true, false):
			var kind: String = "hustawka" if t is SwingToy else ("karuzela" if t is SpinToy else ("kaczka" if t is DuckToy else "zjezdzalnia"))
			if not toys.has(kind):
				toys[kind] = t
		if not toys.is_empty():
			break
		await _sec(0.25)
	print(who, " zabawki: ", toys.keys(), " razem ", get_tree().root.find_children("Zabawka*", "PlayToy", true, false).size())
	_ok("są huśtawka, karuzela i kaczka", toys.has("hustawka") and toys.has("karuzela") and toys.has("kaczka"))
	if bad > 0:
		_end()
		return
	await _sec(2.0)
	if who == "sam":
		await _alone()
	else:
		await _pair()
	_end()


func _alone() -> void:
	var me: Player = Net.players.values()[0]
	var kinds: Array = OS.get_environment("CO").split(",") if OS.get_environment("CO") != "" else ["hustawka", "karuzela", "kaczka", "zjezdzalnia"]
	if "hustawka" in kinds:
		await _swing(me)
	if "karuzela" in kinds:
		await _spin(me)
	if "kaczka" in kinds:
		await _duck(me)
	if "zjezdzalnia" in kinds and toys.has("zjezdzalnia"):
		await _slide(me)


func _go(me: Player, toy: PlayToy, seat: int, from: Vector3) -> void:
	me.global_position = toy.to_global(from)
	me.velocity = Vector3.ZERO
	await _sec(0.5)
	toy.join(seat)
	await _sec(0.7)
	_ok("%s: gracz siedzi" % toy.name, me.minigame == toy and toy.me >= 0)


## Buja się w rytm jak gracz: W w przód, S w tył.
func _pump(toy: SwingToy, until: Callable, limit: float) -> float:
	var t: float = 0.0
	while t < limit and not until.call():
		var c: SwingToy.Seat = toy.chairs[toy.me]
		var go: bool = c.w > 0.05 or absf(c.w) <= 0.05 and c.a <= 0.0
		Input.action_press("move_forward" if go else "move_back")
		Input.action_release("move_back" if go else "move_forward")
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release("move_forward")
	Input.action_release("move_back")
	return t


func _landing(toy: PlayToy, save: bool) -> bool:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var tick: int = 0
	while toy.me >= 0 and tick < 300:
		var r: PlayToy.Rider = toy.riders[toy.me]
		if save and r.fly and r.v.y < 0.0 and me.global_position.y - toy.global_position.y < 0.45 and r.ready_at < 0.0:
			r.ready_at = r.t
		await get_tree().physics_frame
		tick += 1
	await _sec(0.1)
	return not me.is_down()


## Gracz przestawił "do przodu" na I, a podpowiedź dalej pisze W.
func _hinted(toy: PlayToy) -> bool:
	var before: Array[InputEvent] = InputMap.action_get_events("move_forward")
	var other := InputEventKey.new()
	other.physical_keycode = KEY_I
	InputMap.action_erase_events("move_forward")
	InputMap.action_add_event("move_forward", other)
	var got: Array[float] = []
	for key: Key in [KEY_W, KEY_I, KEY_UP]:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			e.keycode = key
			e.pressed = down
			Input.parse_input_event(e)
			await _sec(0.1)
			got.append(toy.held().y)
	InputMap.action_erase_events("move_forward")
	for e: InputEvent in before:
		InputMap.action_add_event("move_forward", e)
	return got == [1.0, 0.0, 1.0, 0.0, 1.0, 0.0]


func _swing(me: Player) -> void:
	var toy: SwingToy = toys["hustawka"]
	await _go(me, toy, 0, Vector3(-0.75, 0.1, 1.2))
	_ok("W z podpowiedzi działa przy zmienionych klawiszach chodzenia", await _hinted(toy))
	var c: SwingToy.Seat = toy.chairs[0]
	var t: float = await _pump(toy, func() -> bool: return absf(c.a) > 1.2, 40.0)
	_ok("rozbujanie do 70 stopni", absf(c.a) > 1.2, "%.1f s" % t)
	await _pump(toy, func() -> bool: return c.a > 0.75 and c.w > 0.5, 10.0)
	toy.press(KEY_SPACE)
	var stood: bool = await _landing(toy, false)
	_ok("skok bez telemarku to gleba", not stood and me.minigame == null, toy.to_local(me.global_position))
	var first: int = int(Company.records.get("hustawka", {}).get("score", 0))
	_ok("rekord zapisany", first > 150, "%d cm" % first)
	await _sec(5.0)
	_ok("wstał poza ramą", not me.is_down() and me._space_free(me.global_position + Vector3.UP * 0.05), toy.to_local(me.global_position))
	await _go(me, toy, 1, Vector3(0.75, 0.1, 1.2))
	c = toy.chairs[1]
	t = await _pump(toy, func() -> bool: return c.turns > 0, 60.0)
	_ok("obrót przez drążek", c.turns == 1, "%.1f s" % t)
	await _sec(0.5)
	_ok("łańcuch się skrócił", c.long < SwingToy.LONG - 0.1, c.long)
	await _pump(toy, func() -> bool: return c.a > 0.5 and c.a < 1.2 and c.w > 1.0, 20.0)
	toy.press(KEY_SPACE)
	stood = await _landing(toy, true)
	_ok("telemark", stood, "%s, rekord %s" % [toy.to_local(me.global_position), Company.records.get("hustawka")])
	await _sec(1.0)


func _spin(me: Player) -> void:
	var toy: SpinToy = toys["karuzela"]
	await _go(me, toy, -1, Vector3(0, 0.1, 1.8))
	var side: bool = false
	for k in 50:
		toy.press(KEY_A if side else KEY_D)
		side = not side
		if k % 3 == 0:
			toy.press(KEY_SPACE)
		await _sec(0.14)
		if toy.me < 0 or toy.riders[toy.me].fly:
			break
	var top: float = toy._top
	_ok("karuzela się rozkręca", top > 6.0, "%.0f obr./min" % (top * 60.0 / TAU))
	var stood: bool = await _landing(toy, false)
	_ok("bez chwytu wylatuje", me.minigame == null and not stood, toy.to_local(me.global_position))
	_ok("rekord karuzeli i zawroty głowy", Company.records.has("karuzela") and me.woozy > 1.0, "%s, %.1f s" % [Company.records.get("karuzela"), me.woozy])
	await _sec(5.0)
	_ok("wstał obok karuzeli", Vector2(toy.to_local(me.global_position).x, toy.to_local(me.global_position).z).length() > 1.1, toy.to_local(me.global_position))
	me.woozy = 0.0
	await _go(me, toy, -1, me.global_position * 0.0 + Vector3(0, 0.1, 1.8))
	toy.leave()
	await _sec(0.3)
	_ok("zejście: stoi obok, nie w środku", Vector2(toy.to_local(me.global_position).x, toy.to_local(me.global_position).z).length() > 1.15, toy.to_local(me.global_position))


func _duck(me: Player) -> void:
	var toy: DuckToy = toys["kaczka"]
	await _go(me, toy, 0, Vector3(0, 0.1, 1.4))
	var stood: bool = await _landing(toy, false)
	var idle: int = int(Company.records.get("kaczka", {}).get("score", 0))
	_ok("bez balansowania kaczka zrzuca", not stood and idle > 5, "%.1f s, %s" % [idle / 10.0, toy.to_local(me.global_position)])
	await _sec(4.5)
	await _go(me, toy, 0, Vector3(0, 0.1, 1.4))
	var t: float = 0.0
	while toy.me >= 0 and not toy.riders[0].fly and t < 45.0:
		var want: Vector2 = toy.lean + toy._v * 0.35                 # gracz z opóźnieniem
		for a: Array in [["move_right", want.x], ["move_left", -want.x], ["move_forward", want.y], ["move_back", -want.y]]:
			if float(a[1]) > 0.12:
				Input.action_press(a[0])
			else:
				Input.action_release(a[0])
		await _sec(0.1)
		t += 0.1
	for a: String in ["move_right", "move_left", "move_forward", "move_back"]:
		Input.action_release(a)
	_ok("balansowanie pomaga, ale nie w nieskończoność", t > idle / 10.0 and t < 45.0, "%.1f s" % t)
	await _landing(toy, false)
	await _sec(4.0)
	toy.props._rpc_knock(toy.slot, Vector3(3, 2, 0), toy.global_position)
	await _sec(0.3)
	toy.join(0)
	await _sec(0.5)
	_ok("wybitej kaczki nie da się osiodłać", me.minigame == null and toy.seat_text(0) == "")


func _slide(me: Player) -> void:
	var toy: SlideToy = toys["zjezdzalnia"]
	await _go(me, toy, 0, Vector3(0, 0.1, -2.6))
	var side: bool = false
	var jams: int = 0
	for k in 600:
		if toy.me < 0 or toy.riders[0].fly:
			break
		if toy.stuck > 0:
			jams += int(toy.stuck == SlideToy.WIGGLES)
			toy.press(KEY_A if side else KEY_D)
			side = not side
			await _sec(0.12)
		await get_tree().physics_frame
	_ok("klinuje się dwa razy i zjeżdża", jams == 2, jams)
	await _landing(toy, true)
	_ok("rekord zjeżdżalni, stoi na dole", Company.records.has("zjezdzalnia") and toy.to_local(me.global_position).z > 1.7, "%s %s" % [Company.records.get("zjezdzalnia"), toy.to_local(me.global_position)])


## Gość się bawi, host patrzy i popycha.
func _pair() -> void:
	var guest: Player = null
	for id: int in Net.players:
		if id != 1:
			guest = Net.players[id]
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var toy: SwingToy = toys["hustawka"]
	me.global_position = toy.to_global(Vector3(-0.75, 0.1, 1.2) if who == "join" else Vector3(-2.6, 0.1, 1.6))
	await _together(1)
	await _sec(0.5)
	if who == "join":
		toy.join(0)
	await _sec(1.5)
	_ok("gość siedzi na huśtawce u obu", guest.minigame == toy and toy.seats[0] == guest.get_multiplayer_authority())
	await _together(2)
	if who == "host":
		toy.join(0)               # zajęte = popchnięcie
	else:
		await _pump(toy, func() -> bool: return false, 5.0)
	await _together(3)
	var c: SwingToy.Seat = toy.chairs[0]
	if who == "join":
		for k in 5:
			await _sec(0.4)
			_say.rpc("a%d" % k, c.a)
	else:
		var off: float = 0.0
		for k in 5:
			await _until(func() -> bool: return told.has("a%d" % k), 5.0)
			off = maxf(off, absf(c.a - float(told["a%d" % k])))
		_ok("host widzi to samo wychylenie", off < 0.45, "różnica do %.2f rad, wychylenie %.2f" % [off, c.a])
		var m: Vector3 = guest.get_model().global_position
		var at: Vector3 = toy.to_global(toy.ride(0).origin)
		_ok("postać gościa siedzi na ławce, a nie obok", m.distance_to(at) < 0.12, m.distance_to(at))
	await _together(4)
	if who == "join":
		await _pump(toy, func() -> bool: return c.a > 0.5 and c.w > 0.8, 15.0)
		toy.press(KEY_SPACE)
		await _landing(toy, false)
	await _until(func() -> bool: return guest.minigame == null and Company.records.has("hustawka"), 20.0)
	await _sec(1.0)
	_ok("rekord u obu", String(Company.records.get("hustawka", {}).get("name", "")) != "", Company.records.get("hustawka"))
	_ok("model gościa wrócił na miejsce", guest.get_model().position.length() < 0.35, guest.get_model().position)
	await _together(5)
	var spin: SpinToy = toys["karuzela"]
	await _sec(4.0)
	me.global_position = spin.to_global(Vector3(0, 0.1, 1.8) if who == "join" else Vector3(1.8, 0.1, 0))
	await _sec(0.6)
	await _together(6)
	if who == "join":
		await _sec(0.4)
	spin.join(-1)
	await _sec(1.5)
	_ok("obaj na karuzeli", spin.count() == 2, spin.seats)
	await _together(7)
	for k in 12:
		spin.press(KEY_A if k % 2 == 0 else KEY_D)
		spin.press(KEY_SPACE)
		await _sec(0.2)
	await _together(8)
	if who == "join":
		_say.rpc("v", spin.speed)
	else:
		await _until(func() -> bool: return told.has("v"), 5.0)
		_ok("ta sama prędkość karuzeli", absf(spin.speed - float(told["v"])) < 1.2 and spin.speed > 5.0, "%.1f / %.1f" % [spin.speed, told["v"]])
	spin.leave()
	await _sec(1.0)
	_ok("karuzela pusta", spin.count() == 0 and me.minigame == null, spin.seats)
	await _together(9)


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
