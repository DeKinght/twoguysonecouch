class_name MoodPortrait
extends Node3D
## Portret teściowej, który z każdą minutą jest bliżej: najpierw stoi w ogrodzie, potem w progu, na końcu cała rama to jedno oko i brew.
## Zmienia się tylko wtedy, gdy nikt nie patrzy. Gdy coś się zepsuje, na chwilę pokazuje najgorszą minę. Kratki `cells` z atlasu 4 x 4.

const ANGRY: float = 4.0

@export var atlas: Texture2D
@export var cells: PackedInt32Array = [1, 2, 3]
@export var size: float = 0.8

var stage: int = 0
var _quad: MeshInstance3D
var _mats: Array[StandardMaterial3D] = []
var _shown: int = -1
var _hidden: float = 0.0
var _angry: float = 0.0
var _damage: int = 0


func _ready() -> void:
	for c in cells:
		var m := StandardMaterial3D.new()
		m.albedo_texture = atlas
		m.uv1_scale = Vector3(0.25, 0.25, 1.0)
		m.uv1_offset = Vector3((c % 4) * 0.25, floorf(c / 4.0) * 0.25, 0.0)
		m.roughness = 0.7
		_mats.append(m)
	_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	_quad.mesh = q
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_quad)
	_show(0)


func _show(i: int) -> void:
	if i == _shown:
		return
	_shown = i
	_quad.material_override = _mats[i]


func _process(delta: float) -> void:
	_angry = maxf(_angry - delta, 0.0)
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if s != null:
		var d: int = s.charged_damage()
		if d > _damage + 5:
			_angry = ANGRY
		_damage = d
	var clock := get_tree().get_first_node_in_group("doom") as DoomClock
	if clock != null:
		stage = 0 if clock.left > 0.62 else (1 if clock.left > 0.28 else 2)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var seen: bool = cam != null and cam.global_position.distance_to(global_position) < 14.0 and cam.is_position_in_frustum(global_position)
	_hidden = 0.0 if seen else _hidden + delta
	if _angry > 0.0:
		_show(2)
		_quad.position.x = 0.004 * sin(_angry * 60.0)
	elif _hidden > 0.4 or _shown < 0:
		_quad.position.x = 0.0
		_show(stage)
