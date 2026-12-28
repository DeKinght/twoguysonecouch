class_name FanBush
extends Area3D
## Fan przebrany za krzak (willa): gdy nikt nie patrzy, przenosi się w inne miejsce, z każdym razem śmielej - z trawnika na taras, w końcu do środka.
## Każdy gracz ma swojego (i o to się potem kłócą), dlatego nic nie jest rozsyłane. Przód = +Z, stopy w (0, 0, 0).

const UNSEEN: float = 1.6                 ## tyle trzeba nie patrzeć
const REST: Vector2 = Vector2(6.0, 14.0)
const FAR: float = 40.0
const SAY: Array = ["The bush wants an autograph.", "The bush is pretending to rustle. With its mouth.", "\"I'm a hydrangea,\" said the hydrangea.", "It's wearing sneakers. Size eleven. Botany has no comment.",
	"\"She liked my comment once.\" A rustle. A sob.", "The bush asked if there's Wi-Fi.", "\"You didn't see me.\" You did."]

@export var spots: PackedVector3Array     ## w układzie domu, od najdalszego do najśmielszego

var at: int = 0
var moves: int = 0

var _wait: float = 8.0
var _hidden: float = 0.0
var _t: float = 0.0
var _busy: float = 0.0
var _body: Node3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.75, 1.1, 0.75)
	cs.shape = box
	cs.position.y = 0.55
	add_child(cs)
	_body = (load("res://assets/models/zlecenia/zab_krzak.glb") as PackedScene).instantiate()
	add_child(_body)
	WalkinShell.dress(_body)
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 60.0
	if not spots.is_empty():
		position = spots[0]


func interact_text() -> String:
	return "" if _busy > 0.0 else "Look in the bush"


func interact() -> void:
	_busy = 2.5
	_wait = minf(_wait, 1.0)
	_sound(2.0)
	get_tree().call_group("hud", "show_alert", SAY[randi() % SAY.size()], "CartoonPanel")
	get_tree().call_group("live", "react", "toy")


func _process(delta: float) -> void:
	_t += delta
	_busy = maxf(_busy - delta, 0.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_body.rotation.z = sin(_t * 1.3) * 0.015 + (sin(_t * 31.0) * 0.05 if _busy > 1.6 else 0.0)
	var to: Vector3 = cam.global_position - global_position
	var yaw: float = atan2(to.x, to.z)
	_hidden = 0.0 if _seen(cam) else _hidden + delta
	if _hidden > 0.0:                      # obraca się za wami, ale tylko, gdy nie widać
		global_rotation.y = yaw
	_wait -= delta
	if _wait <= 0.0 and _hidden > UNSEEN and spots.size() > 1:
		_move()


func _seen(cam: Camera3D) -> bool:
	for up: float in [0.15, 0.6, 1.05]:
		var p: Vector3 = global_position + Vector3.UP * up
		if cam.is_position_in_frustum(p):
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p, 1))
			if hit.is_empty() or (hit["position"] as Vector3).distance_to(p) < 0.6:
				return true
	return false


func _move() -> void:
	moves += 1
	_wait = randf_range(REST.x, REST.y)
	_hidden = 0.0
	var reach: int = mini(3 + moves, spots.size())
	var next: int = at
	while next == at:
		next = randi() % reach if randf() < 0.45 else reach - 1 - randi() % mini(3, reach)
	at = next
	position = spots[at]
	_sound(-8.0)


func _sound(db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/items/szust.wav")
	a.volume_db = db
	a.pitch_scale = randf_range(1.1, 1.4)
	a.max_distance = 14.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
