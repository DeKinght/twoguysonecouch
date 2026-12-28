class_name PhonePanic
extends Area3D
## Czerwony telefon w holu teściowej: co jakiś czas dzwoni ona. Odebrany w porę daje trochę czasu (zagadujecie ją), nieodebrany go zabiera,
## bo „skoro nikt nie odbiera, to wracam wcześniej”. Kiedy dzwoni, losuje host. Spód aparatu w (0, 0, 0), przód = +Z.

const RING: float = 11.0
const GAIN: float = 25.0
const LOSS: float = 15.0
const EVERY := Vector2(42.0, 70.0)
const TALK: float = 2.8
const YES: Array = ["\"Why are you so out of breath?\" \"I'm vacuuming, Mom.\" You bought 25 seconds.", "\"What's that scraping?\" \"The cat.\" \"We don't have a cat.\" +25 s.", "She told you about the hot springs. 25 whole seconds about the hot springs.", "\"I'll pick up some cream.\" Cream saves lives. +25 s.", "\"Wrong number,\" you said, in HER voice. It worked. +25 s."]
const NO: Array = ["You didn't pick up. \"They're up to something. I'm coming back!\" -15 s.", "The voicemail recorded a couch scraping. -15 s.", "\"Nobody's answering? I'm taking a cab.\" -15 s."]
const IDLE: Array = ["A dial tone. Soothing, as long as it isn't her.", "You called the time. It's six o'clock. The recording sounded scared.", "The notepad next to it says, \"Son-in-law. DO NOT LEND.\"", "Speed dial. 1, her. 2, her. 3, the police, so, her."]

@export var base: PackedScene
@export var handset: PackedScene

var ringing: float = 0.0
var calls: int = 0
var answered: int = 0
var _next: float = 25.0
var _busy: float = 0.0
var _set: Node3D
var _cup: Node3D
var _t: float = 0.0
var _bell: AudioStreamPlayer3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.40, 0.36, 0.34)
	cs.shape = box
	cs.position.y = 0.12
	add_child(cs)
	_set = Node3D.new()
	add_child(_set)
	for scene: PackedScene in [base, handset]:
		var n: Node3D = scene.instantiate()
		_set.add_child(n)
		WalkinShell.dress(n)
	_cup = _set.get_child(1)
	_cup.position = Vector3(0, 0.122, -0.026)
	_bell = AudioStreamPlayer3D.new()
	_bell.stream = load("res://assets/audio/ui/tel_dzwonek.wav")
	_bell.volume_db = 6.0
	_bell.max_distance = 40.0
	_bell.unit_size = 7.0
	_bell.bus = &"Effects"
	add_child(_bell)


func interact_text() -> String:
	if _busy > 0.0:
		return ""
	return "PICK UP! (it's the mother-in-law)" if ringing > 0.0 else "Pick up the phone"


func interact() -> void:
	if _busy > 0.0:
		return
	if multiplayer.is_server():
		_pick(multiplayer.get_unique_id())
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server() and _busy <= 0.0:
		_pick(multiplayer.get_remote_sender_id())


func _pick(peer: int) -> void:
	var good: bool = ringing > 0.0
	if good:
		answered += 1
		_add_time(GAIN)
	_send(&"_rpc_pick", [peer, good, randi() & 0xFFFF])


func _add_time(seconds: float) -> void:
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if s != null and s.time_left > 0.0:
		s.time_left = maxf(s.time_left + seconds, 5.0)


func _send(method: StringName, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)      # tylko do tych, którzy mają już to miasto


@rpc("authority", "call_local", "reliable")
func _rpc_ring() -> void:
	calls += 1
	ringing = RING


@rpc("authority", "call_local", "reliable")
func _rpc_pick(peer: int, good: bool, roll: int) -> void:
	ringing = 0.0
	_busy = TALK
	_bell.stop()
	GearFx.sound(get_tree(), "res://assets/audio/ui/tel_odbierz.wav", global_position, 2.0, 1.0, 16.0)
	if good:
		GearFx.sound(get_tree(), "res://assets/audio/ui/tel_gada_halinka.wav", global_position, 3.0, 0.92, 18.0)
	get_tree().call_group("live", "react", "toy")
	_tell((YES if good else IDLE) as Array, roll, peer == multiplayer.get_unique_id() or good)


@rpc("authority", "call_local", "reliable")
func _rpc_missed(roll: int) -> void:
	ringing = 0.0
	_bell.stop()
	_tell(NO, roll, true)


func _tell(lines: Array, roll: int, all: bool) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if all or me == null or me.global_position.distance_to(global_position) < 7.0:
		get_tree().call_group("hud", "show_alert", lines[roll % lines.size()], "CartoonPanel")


func _process(delta: float) -> void:
	_t += delta
	_busy = maxf(_busy - delta, 0.0)
	if ringing > 0.0:
		ringing -= delta
		if not _bell.playing:
			_bell.play()
		if ringing <= 0.0 and multiplayer.is_server():
			_add_time(-LOSS)
			_send(&"_rpc_missed", [randi() & 0xFFFF])
	var shake: float = 1.0 if ringing > 0.0 and fposmod(_t, 1.4) < 0.9 else 0.0
	_set.rotation = Vector3(0.05 * sin(_t * 61.0), 0.03 * sin(_t * 47.0), 0.06 * sin(_t * 53.0)) * shake
	_set.position.y = 0.012 * absf(sin(_t * 40.0)) * shake
	var up: float = smoothstep(0.0, 0.3, TALK - _busy) * smoothstep(0.0, 0.3, _busy) if _busy > 0.0 else 0.0
	_cup.position = Vector3(0.06 * up, 0.122 + 0.30 * up + 0.05 * shake * absf(sin(_t * 40.0)), -0.026 + 0.12 * up)
	_cup.rotation = Vector3(0.0, 0.5 * up, 1.1 * up)
	if not multiplayer.is_server() or ringing > 0.0 or _busy > 0.0:
		return
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if s == null or s.time_left <= 20.0:
		return                                   # nikt nie pracuje (albo już i tak wraca)
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(EVERY.x, EVERY.y)
		_send(&"_rpc_ring", [])
