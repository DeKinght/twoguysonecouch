class_name EmoteNap
extends EmoteFx
## Emotka "Drzemka": kładzie się na plecach z rękami pod głową i nogą na nodze, chrapie (bąbel z nosa, lecące Z), budzi się nagle.

const BREATH: float = 2.4
const T_SLEEP: float = 2.3
const T_WAKE: float = 9.3

var _bubble: MeshInstance3D
var _at_nose: Dictionary


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["nap"]


func begin() -> void:
	_at_nose = attach(model.bone_name("Head"), Transform3D(Basis.IDENTITY, WorkerEmotes.NOSE + Vector3(0.03, -0.02, 0.01)))
	_bubble = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var m: StandardMaterial3D = mat(Color(0.75, 0.92, 1.0, 0.45))
	m.roughness = 0.05
	mesh.material = m
	_bubble.mesh = mesh
	_bubble.visible = false
	add_child(_bubble)


func update(prev: float, t: float) -> void:
	var asleep: bool = t > T_SLEEP and t < T_WAKE
	_bubble.visible = asleep
	if asleep:
		var size: float = 0.03 + 0.055 * (0.5 + 0.5 * sin((t - 2.0) * TAU / BREATH + 0.6))
		_bubble.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size), place(_at_nose) * Vector3(0, 0, -size * 0.45))
		var n: int = floori((t - T_SLEEP) / BREATH)
		if n != floori((prev - T_SLEEP) / BREATH) or prev <= T_SLEEP:
			play("snore")
			for i in 3:
				_letter(0.75 + i * 0.32, i)
	if crossed(prev, t, T_WAKE):
		play("pop")
		smoke_burst(place(_at_nose).origin, Vector3.UP, 0.5, 4, 0.05, 0.5, 60.0)


## Litera Z unosi się i rośnie.
func _letter(wait: float, index: int) -> void:
	var z := Label3D.new()
	z.text = "Z" if index > 0 else "z"
	z.font = UITheme.app_font(800, 0)
	z.font_size = 64
	z.outline_size = 20
	z.outline_modulate = Color("2b1a10")
	z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	z.pixel_size = 0.0016 + 0.0006 * index
	z.modulate.a = 0.0
	z.outline_modulate.a = 0.0
	add_child(z)
	var from: Vector3 = place(_at_nose).origin + Vector3.UP * 0.12
	z.global_position = from
	var tw := z.create_tween()
	tw.tween_interval(wait)
	tw.tween_property(z, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(z, "outline_modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(z, "global_position", from + Vector3(0.14 + 0.05 * index, 0.62, 0.0), 1.5)
	tw.parallel().tween_property(z, "modulate:a", 0.0, 0.4).set_delay(1.1)
	tw.parallel().tween_property(z, "outline_modulate:a", 0.0, 0.4).set_delay(1.1)
	tw.tween_callback(z.queue_free)
