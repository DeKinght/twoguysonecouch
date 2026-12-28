class_name CriticEye
extends Node3D
## Gałka oczna ze ściany galerii ("The Critics"): wodzi wzrokiem za najbliższym graczem, a gdy nikogo nie ma, nudzi się i patrzy w bok.
## Przód = +Z. Każdy gracz liczy u siebie z tego, co i tak widzi.

const NEAR: float = 9.0
const LIMIT: float = 0.62                 ## najdalej tyle od osi [rad], dalej nie pozwalają powieki
const SPEED: float = 7.0

@export var radius: float = 0.3

var _ball: Node3D
var _target := Vector3.BACK
var _look := Vector3.BACK
var _t: float = 0.0


func _ready() -> void:
	_ball = (load("res://assets/models/zlecenia/zab_oko.glb") as PackedScene).instantiate()
	add_child(_ball)
	_ball.scale = Vector3.ONE * radius * 2.0
	WalkinShell.dress(_ball)
	for mi: MeshInstance3D in _ball.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 60.0 * maxf(radius, 0.25)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_t = randf()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = randf_range(0.15, 0.4)
		_target = _aim()
	if _look.dot(_target) < 0.99999:   # prawie ten sam kierunek: slerp gubi oś obrotu i sypie błędami silnika
		_look = _look.slerp(_target, clampf(delta * SPEED, 0.0, 1.0)).normalized()
	_ball.basis = Basis.looking_at(-_look, Vector3.UP).scaled(Vector3.ONE * radius * 2.0)


## Kierunek w układzie oka: na twarz najbliższego gracza albo (z nudów) byle gdzie.
func _aim() -> Vector3:
	var best: Node3D = null
	var far: float = NEAR
	for p: Node in get_tree().get_nodes_in_group("players"):
		var d: float = (p as Node3D).global_position.distance_to(global_position)
		if d < far:
			far = d
			best = p
	if best == null:
		_t = randf_range(1.2, 3.5)
		return Vector3(randf_range(-0.5, 0.5), randf_range(-0.35, 0.2), 1.0).normalized()
	var to: Vector3 = (global_basis.inverse() * (best.global_position + Vector3.UP * 1.1 - global_position)).normalized()
	var off: float = Vector3.BACK.angle_to(to)
	return Vector3.BACK.slerp(to, LIMIT / off).normalized() if off > LIMIT else to
