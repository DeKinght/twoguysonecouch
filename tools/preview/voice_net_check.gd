extends Node
## Rozmowa głosowa przez sieć (trzy procesy): mówi gość, a słuchają host i drugi gość (przez hosta). Mikrofon jest udawany.
## godot --headless --path . res://tools/preview/voice_net_check.tscn -- host|mowi|slucha <port>     (bez --fixed-fps: dźwięk idzie z zegarem)

const AT := Vector3(0, 120, 0)       ## w powietrzu nad Siedzibą, nic nie zasłania
const PLACES: Array[float] = [2.0, 10.0, 20.0, 45.0]

var bad: int = 0
var role: String
var talker: int = 0
var step: String = ""
var heard: int = 0                   ## paczek od mówiącego w tym kroku
var _wall: StaticBody3D


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "VoiceNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	role = a[0]
	Settings.voice_mode = Voice.OPEN                 # bez zapisu do ustawień
	Voice.mic = FakeMic.new()
	(Voice.mic as FakeMic).speaks = role == "mowi"
	if role == "host":
		Net.host_game(int(a[1]))
	else:
		await _sec(2.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return multiplayer.get_peers().size() == 2, 30.0)
	_ok(multiplayer.get_peers().size() == 2, "trzech w lobby")
	if role == "mowi":
		await _sec(1.0)
		_rpc_step.rpc("lobby", multiplayer.get_unique_id())
		await _sec(3.0)
	else:
		await _until(func() -> bool: return step == "lobby", 10.0)
		await _sec(1.5)
		var s: VoiceSpeaker = Voice._speakers.get(talker)
		_ok(s != null and s._out == s._flat and s.gain == 1.0 and s.is_talking(), "w lobby słychać bez względu na odległość")
	if role == "host":
		await _sec(1.0)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	await _until(func() -> bool: return Net.players.size() == 3 and not LoadingScreen.busy(), 90.0)
	_ok(Net.players.size() == 3, "trzech w Siedzibie")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	me.toggle_noclip()
	me.global_position = AT + (Vector3(0, 0, 1) if role == "slucha" else Vector3.ZERO)
	await _sec(3.0)
	if role == "mowi":
		await _talk(me)
	else:
		await _listen(me)
	print("KONIEC %s, błędów: %d" % [role, bad])
	await _sec(1.0)
	get_tree().quit(mini(bad, 1))


func _talk(me: Player) -> void:
	await _sec(1.0)
	for m: float in PLACES:
		me.global_position = AT + Vector3(m, 0, 0)
		await _sec(1.0)
		_rpc_step.rpc("%d" % m, multiplayer.get_unique_id())
		await _sec(3.0)
	GearWorld.of(get_tree()).request("hand", [0])       # megafon od hosta
	await _sec(1.0)
	_rpc_step.rpc("megafon", multiplayer.get_unique_id())
	await _sec(3.0)
	GearWorld.of(get_tree()).request("hand", [0])
	await _sec(0.5)
	me.global_position = AT + Vector3(8, 0, 0)
	_rpc_step.rpc("sciana", multiplayer.get_unique_id())
	await _sec(4.0)
	_rpc_step.rpc("auto", multiplayer.get_unique_id())
	await _sec(5.0)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_N
	key.pressed = true
	Input.parse_input_event(key)
	await _sec(0.5)
	_ok(Voice.muted, "klawisz N wycisza")
	_rpc_step.rpc("cisza", multiplayer.get_unique_id())
	await _sec(3.0)


func _listen(me: Player) -> void:
	for m: float in PLACES:
		await _wait_for("%d" % m)
		heard = 0
		await _sec(1.5)
		var s: VoiceSpeaker = Voice._speakers[talker]
		var far: float = VoiceSpeaker.mouth(me).distance_to(VoiceSpeaker.mouth(Net.get_player(talker)))
		var got: int = heard
		if m > VoiceSpeaker.RANGE:
			_ok(got == 0, "%.1f m: nic nie leci po sieci" % far)
		else:
			_ok(absf(s.gain - VoiceSpeaker.fade(far)) < 0.03 and got > 25 and s._out == s._space and s.wall == 0.0, "%.1f m: głośność %.2f, paczek %d w 1,5 s" % [far, s.gain, got])
			_ok(s._space.global_position.distance_to(VoiceSpeaker.mouth(Net.get_player(talker))) < 0.3, "%.1f m: gra z ust mówiącego" % far)
	if role == "host":
		Net.get_player(talker).gear.server_put({"id": "megafon", "uses": 0})
	await _wait_for("megafon")
	heard = 0
	await _sec(1.5)
	var horn: VoiceSpeaker = Voice._speakers[talker]
	_ok(horn.mega and heard > 25 and absf(horn.gain - VoiceSpeaker.fade(45.0, true)) < 0.05, "przez megafon słychać z 45 m: głośność %.2f, paczek %d" % [horn.gain, heard])
	await _wait_for("sciana")
	_ok(not horn.mega, "schowany megafon: znów zwykły głos")
	_wall = StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(0.2, 6, 6)
	_wall.add_child(box)
	get_tree().current_scene.add_child(_wall)
	_wall.global_position = AT + Vector3(4, 0, 0)
	await _sec(2.0)
	var s: VoiceSpeaker = Voice._speakers[talker]
	_ok(s.wall == 1.0 and s._cut < 900.0 and s.gain < VoiceSpeaker.fade(8.0) * 0.6, "za ścianą: %.0f Hz, głośność %.2f" % [s._cut, s.gain])
	await _wait_for("auto")
	var van: Van = get_tree().get_nodes_in_group("vehicles").filter(func(v: Node) -> bool: return v is Van and (v as Van).is_company_van())[0]
	if role == "host":
		me.toggle_noclip()
		van.net_seats = PackedInt32Array([talker, 1, 0, 0])
	await _sec(3.0)
	if role == "host":
		_ok(VoiceSpeaker.same_car(me, Net.get_player(talker)) and s.gain > 0.97 and s.wall == 0.0, "w jednym aucie pełny głos (%.2f)" % s.gain)
	else:
		_ok(VoiceSpeaker.car_of(Net.get_player(talker)) == van, "drugi gość wie, kto siedzi w busie")
	await _wait_for("cisza")
	heard = 0
	await _sec(1.5)
	_ok(heard == 0 and not s.is_talking(), "wyciszony mikrofon nic nie wysyła")


@rpc("any_peer", "call_local", "reliable")
func _rpc_step(id: String, who: int) -> void:
	step = id
	talker = who


var _last: int = -1


func _process(_delta: float) -> void:
	var s: VoiceSpeaker = Voice._speakers.get(talker)
	if s != null and s._number != _last:
		heard += 1 if _last < 0 else mini(wrapi(s._number - _last, 0, 65536), 20)
		_last = s._number


func _wait_for(id: String) -> void:
	await _until(func() -> bool: return step == id, 30.0)
	if step != id:
		_ok(false, "krok %s nie nadszedł" % id)


func _ok(good: bool, what: String) -> void:
	print("  %s %s: %s" % ["ok " if good else "ŹLE", role, what])
	if not good:
		bad += 1


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().process_frame


## Mikrofon bez urządzenia: mruczy "sylaby" w tempie zegara, z krótką przerwą na oddech (bez przerw to już szum, a nie mowa).
class FakeMic extends VoiceMic:
	var speaks: bool = false
	var _open: bool = false
	var _then: int = 0
	var _t: float = 0.0

	func start(_device: String) -> bool:
		_open = true
		_then = Time.get_ticks_usec()
		return true

	func stop() -> void:
		_open = false
		known = 0        # test nie zapisuje swojego "głosu" w ustawieniach

	func is_open() -> bool:
		return _open

	func take() -> Array[PackedByteArray]:
		var now: int = Time.get_ticks_usec()
		var frames := PackedVector2Array()
		var n: int = mini(int((now - _then) / 1.0e6 * 24000.0), 12000)
		_then = now
		for i in n:
			_t += 1.0 / 24000.0
			var says: bool = speaks and fposmod(_t, 1.5) > 0.2
			frames.append(Vector2.ONE * (0.2 * sin(TAU * 220.0 * _t) * (0.6 + 0.4 * sin(TAU * 4.0 * _t)) if says else 0.0))
		feed(frames, 24000.0)
		return super()
