class_name SleepyGhost
extends Area3D
## Prababcia-duch chrapie w łożu z baldachimem: kołdra unosi się z oddechem, pompon szlafmycy buja się przy każdym chrapnięciu.
## Obudzona siada, wrzeszczy i zasypia z powrotem, ale Hieronim (Haunting) bierze to do siebie i trzaska wszystkimi drzwiami.
## Głowa w (0, 0, 0), stopy w stronę +Z.

const BREATH: float = 3.6                 ## jeden oddech [s]
const AWAKE: float = 3.4
const FAR: float = 20.0
const SAY: Array = ["\"WHO'S MOVING MY BED?!\"", "\"Five more centuries…\"", "\"What time is it? What CENTURY?\"", "\"Jerome! You brought the living again!\"", "\"I dreamed somebody was carrying out the wardrobe. AAAH!\""]

@export var quilt_at: Vector3 = Vector3(0.36, -0.20, 0.60)   ## środek spodu kołdry względem głowy

var awake: float = 0.0
var _quilt: Node3D
var _body: Node3D
var _pom: Node3D
var _snore: AudioStreamPlayer3D
var _zzz: Label3D
var _t: float = 0.0
var _said: int = -1


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.80, 0.50, 1.10)
	cs.shape = box
	cs.position = Vector3(0.1, 0.05, 0.30)
	add_child(cs)
	_quilt = _part("zab_koldra")
	_quilt.position = quilt_at
	_body = _part("zab_spioch")
	_pom = _part("zab_pompon")
	_pom.reparent(_body)
	_snore = AudioStreamPlayer3D.new()
	_snore.stream = load("res://assets/audio/emotes/snore.wav")
	_snore.volume_db = -6.0
	_snore.pitch_scale = 0.8
	_snore.max_distance = 12.0
	_snore.bus = &"Effects"
	add_child(_snore)
	_zzz = Label3D.new()
	_zzz.text = "Z"
	_zzz.font_size = 72
	_zzz.pixel_size = 0.0022
	_zzz.outline_size = 14
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.modulate = Color(0.75, 0.88, 1.0)
	_zzz.visibility_range_end = 9.0
	add_child(_zzz)


func _part(file: String) -> Node3D:
	var n: Node3D = (load("res://assets/models/zlecenia/%s.glb" % file) as PackedScene).instantiate()
	add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 28.0
	return n


func interact_text() -> String:
	return "" if awake > 0.0 else "Wake up Great-Grandma (bad idea)"


func interact() -> void:
	if awake > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_wake(randi() & 0xFFFF)
	else:
		_rpc_wake.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_wake(roll: int) -> void:
	if awake > 0.0:
		return
	awake = AWAKE
	_snore.stop()
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/items/duch.wav")
	a.volume_db = 4.0
	a.pitch_scale = 1.35
	a.max_distance = 30.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	HeistSession.noise(global_position, 0.4, "Great-Grandma's scream")
	get_tree().call_group("live", "react", "toy")
	if multiplayer.is_server():
		get_tree().call_group("haunting", "anger")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	awake = maxf(awake - delta, 0.0)         # także z daleka: host daje znać Hieronimowi za każdą pobudkę
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_t += delta
	var up: float = smoothstep(0.0, 0.16, AWAKE - awake) * smoothstep(0.0, 0.9, awake) if awake > 0.0 else 0.0
	var phase: float = fposmod(_t, BREATH) / BREATH
	var full: float = sin(PI * minf(phase / 0.55, 1.0)) if phase < 0.55 else 0.0      # wdech, wydech, chwila ciszy
	_quilt.scale = Vector3(1.0, 1.0 + 0.16 * full * (1.0 - up) + 0.25 * up * absf(sin(_t * 16.0)), 1.0)
	_body.position = Vector3(0, 0.012 * full + 0.16 * up + 0.012 * up * sin(_t * 40.0), 0.10 * up)
	_body.rotation = Vector3(1.05 * up, 0.0, 0.06 * up * sin(_t * 33.0))
	_pom.position = Vector3(0.25, 0.0, -0.34) + Vector3(0, 0.055 * full, 0.03 * full) * (1.0 - up) + Vector3(0.03 * sin(_t * 30.0), 0.05, 0) * up
	if awake <= 0.0:
		var n: int = int(_t / BREATH)
		if n != _said:
			_said = n
			_snore.play()
	var z: float = clampf((phase - 0.30) / 0.70, 0.0, 1.0)
	_zzz.visible = awake <= 0.0 and z > 0.0 and z < 1.0
	_zzz.position = Vector3(0.10 + 0.16 * sin(z * 5.0), 0.32 + 0.60 * z, 0.05)
	_zzz.scale = Vector3.ONE * (0.6 + 0.9 * z)
	_zzz.modulate.a = 1.0 - z
	_zzz.outline_modulate.a = 1.0 - z
