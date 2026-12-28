class_name SeanceTable
extends Area3D
## Stolik do seansu w starym dworze. [użyj]: stół unosi się ze świecami i kulą, karty krążą, spod obrusu wychodzi na jaw kot,
## a duch Hieronim (Haunting) na chwilę mięknie i sam wynosi meble przed dom. Środek stołu na podłodze w (0, 0, 0).
## Seans zaczyna host, każdy odgrywa go u siebie.

const TIME: float = 7.0
const LIFT: float = 0.52
const REST: float = 25.0                  ## duchy też muszą odpocząć [s]
const SAY: Array = ["The spirits say, \"Fine, we'll help. But you use your own backs.\"", "One knock means yes. Two mean no. Three mean Jerome's taking the furniture.", "The medium fell asleep. A ghost took over the shift.",
	"The spirits are asking for a tip. Pretend you can't hear.", "\"Is anybody there?\" \"Depends. Is it heavy?\"", "The letters spelled out T-O T-H-E V-A-N."]

@export var cards: int = 6

var left: float = 0.0                     ## ile jeszcze trwa seans
var rest: float = 0.0
var _top: Node3D
var _ball: Node3D
var _cards: Array[Node3D] = []
var _light: OmniLight3D
var _t: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.10, 0.62, 1.10)
	cs.shape = box
	cs.position = Vector3(0, 0.82, 0)
	add_child(cs)
	_top = _part("zab_seans")
	_ball = _part("zab_kula")
	_ball.reparent(_top)
	_ball.position = Vector3(0, 0.92, 0.04)
	for i in cards:
		_cards.append(_part("zab_karta"))
	_light = OmniLight3D.new()
	_light.light_color = Color(0.72, 0.52, 1.0)
	_light.omni_range = 3.2
	_light.light_energy = 0.5
	_light.position = Vector3(0, 1.25, 0)
	add_child(_light)
	_place(0.0)


func _part(file: String) -> Node3D:
	var n: Node3D = (load("res://assets/models/zlecenia/%s.glb" % file) as PackedScene).instantiate()
	add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 30.0
	return n


func interact_text() -> String:
	return "" if left > 0.0 or rest > 0.0 else "Ask the spirits for help"


func interact() -> void:
	if left > 0.0 or rest > 0.0:
		return
	if multiplayer.is_server():
		_start()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server() and left <= 0.0 and rest <= 0.0:
		_start()


func _start() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_play(randi() & 0xFFFF)
	else:
		_rpc_play.rpc(randi() & 0xFFFF)
	get_tree().call_group("haunting", "please")
	HeistSession.noise(global_position, 0.2, "seans")


@rpc("authority", "call_local", "reliable")
func _rpc_play(roll: int) -> void:
	left = TIME
	_t = 0.0
	_sound("domy/krysztal", 2.0)
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 8.0:
		await get_tree().create_timer(2.2).timeout
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	_t += delta
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			rest = REST
			_sound("items/wieko_trzask", -2.0)
	else:
		rest = maxf(rest - delta, 0.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(global_position) < 24.0:
		_place(clampf(minf((TIME - left) / 1.4, left / 0.45), 0.0, 1.0) if left > 0.0 else 0.0)


func _place(k: float) -> void:
	var e: float = k * k * (3.0 - 2.0 * k)
	_top.position = Vector3(0, (LIFT + 0.05 * sin(_t * 2.4)) * e, 0)
	_top.rotation = Vector3(0.09 * sin(_t * 1.9), 0.5 * sin(_t * 0.8), 0.09 * cos(_t * 1.6)) * e
	_ball.rotation.y = _t * (0.3 + 5.0 * e)
	_light.light_energy = 0.45 + 0.08 * sin(_t * 3.0) + 2.4 * e * (0.7 + 0.3 * sin(_t * 12.0))
	for i in _cards.size():
		var a: float = TAU * i / _cards.size() + _t * 1.7
		var ring := Vector3(cos(a) * 0.86, 1.55 + 0.16 * sin(a * 2.0 + _t), sin(a) * 0.86)
		var flat := Vector3(-0.30 + 0.055 * i, 0.7485 + 0.0026 * i, 0.26 - 0.012 * absf(i - 2.5))
		var lying := Basis.from_euler(Vector3(-PI * 0.5, 0, 0)).rotated(Vector3.UP, (2.5 - i) * 0.22)
		_cards[i].transform = Transform3D(lying.slerp(Basis.from_euler(Vector3(0.3 * sin(_t * 3.0 + i), -a + PI * 0.5 + _t * 2.0, 0.2)), e), flat.lerp(ring, e))


func _sound(file: String, db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 24.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
