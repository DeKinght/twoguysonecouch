class_name EmoteBoss
extends EmoteFx
## Emotka "Kierownik": gwizdek, ręka na biodrze, palcem tam i tam, grozi, a na koniec klaszcze, żeby się ruszać.

const T_WHISTLE: float = 0.62
const T_CLAPS: Array[float] = [5.05, 5.35, 5.65]

var _whistle: Node3D
var _at_mouth: Dictionary


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["boss"]


func begin() -> void:
	_at_mouth = attach(model.bone_name("Head"), Transform3D(Basis.IDENTITY, WorkerEmotes.MOUTH + Vector3(0, -0.005, -0.02)))
	_whistle = Node3D.new()
	add_child(_whistle)
	var yellow: StandardMaterial3D = mat(Color("e2574c"))
	var drum := cylinder(0.026, 0.034, yellow)
	(drum.mesh as CylinderMesh).radial_segments = 20
	drum.rotation.z = PI * 0.5
	drum.position = Vector3(0, -0.012, -0.045)
	_whistle.add_child(drum)
	var pipe := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.018, 0.055)
	box.material = yellow
	pipe.mesh = box
	pipe.position = Vector3(0, 0.004, -0.015)
	_whistle.add_child(pipe)


func update(prev: float, t: float) -> void:
	_whistle.visible = t > 0.35 and t < 1.4
	_whistle.global_transform = place(_at_mouth)
	if crossed(prev, t, T_WHISTLE):
		play("whistle")
		smoke_burst(_whistle.global_position + forward() * 0.06, forward(), 1.2, 6, 0.05, 0.5, 14.0)
	for c: float in T_CLAPS:
		if crossed(prev, t, c):
			play("clap")
