class_name EmoteNose
extends EmoteFx
## Emotka "Dłubanie": palec w nosie, oględziny znaleziska, kulka i pstryk przed siebie.

const T_OUT: float = 2.5
const T_FLICK: float = 4.25

var _find: MeshInstance3D
var _at_finger: Dictionary
var _from: Vector3
var _speed: Vector3


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["nose"]


func begin() -> void:
	var tip: String = "mixamorig_RightHandIndex4"
	var bone: String = "mixamorig_RightHandIndex3" if model.has_bone(tip) else model.bone_name("Hand.R")
	var at: Vector3 = model.bone_transform(tip, true).origin if model.has_bone(tip) else (hand_rest("R")["knuckle"] as Vector3)
	_at_finger = attach(bone, Transform3D(Basis.IDENTITY, at))
	_find = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.017
	mesh.height = 0.034
	mesh.radial_segments = 10
	mesh.rings = 6
	var m: StandardMaterial3D = mat(Color(0.6, 0.78, 0.25))
	m.roughness = 0.25
	mesh.material = m
	_find.mesh = mesh
	add_child(_find)


func update(prev: float, t: float) -> void:
	_find.visible = t > T_OUT
	if t > T_OUT and t < T_FLICK:
		_find.global_position = place(_at_finger).origin
		var squash: float = 0.25 * sin(t * 22.0) if t > 3.4 else 0.35
		_find.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0)
	elif t >= T_FLICK:
		if crossed(prev, t, T_FLICK):
			play("flick")
			_from = _find.global_position
			_speed = forward() * 5.0 + Vector3.UP * 1.6
		var dt: float = t - T_FLICK
		_find.global_position = _from + _speed * dt + Vector3.DOWN * 4.9 * dt * dt
		_find.visible = dt < 0.75
	if crossed(prev, t, 0.5):
		play("sniff")
	if crossed(prev, t, T_OUT):
		play("pop")
