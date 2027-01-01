class_name EmotePee
extends EmoteFx
## Emotka "Sikanie": rozgląda się, staje w rozkroku, gwiżdże w niebo, strumień i rosnąca kałuża, strząśnięcie, zamek.

const T_START: float = 1.35
const T_STOP: float = 5.2
const FROM := Vector3(0, 0.40, -0.31)
const PUDDLE_LIFE: float = 25.0

var _stream: GPUParticles3D
var _puddle: MeshInstance3D
var _at_hips: Dictionary
var _censor: EmoteCensor


func _init() -> void:
	super()
	length = WorkerEmotes.LENGTHS["pee"]


func begin() -> void:
	_stream = EmoteBeer._drops(90, Color(1.0, 0.86, 0.25, 0.92), 0.011, 0.75, 2.0, 2.5)
	add_child(_stream)
	_censor = EmoteCensor.new()
	add_child(_censor)
	_at_hips = attach(model.bone_name("Hips"), Transform3D(Basis.IDENTITY, FROM))


func update(prev: float, t: float) -> void:
	var on: bool = t >= T_START and t < T_STOP
	_censor.show_at(place(_at_hips) * Vector3(0, -0.035, 0.01), forward(), WorkerEmotes.on(t, 0.95, 6.1, 0.12))
	_stream.emitting = on
	if on:
		var push: float = lerpf(0.55, 1.0, smoothstep(T_START, T_START + 0.5, t)) * lerpf(1.0, 0.45, smoothstep(T_STOP - 0.8, T_STOP, t))
		var from: Transform3D = place(_at_hips)      # strumień idzie za biodrami, więc rysuje to, co one
		var dir: Vector3 = (-from.basis.z * Vector3(1, 0, 1)).normalized()
		_stream.global_position = from.origin
		var pm := _stream.process_material as ParticleProcessMaterial
		pm.direction = (dir + Vector3.UP * (0.35 + 0.25 * WorkerEmotes.pee_aim(t).z)).normalized()
		pm.initial_velocity_min = 1.75 * push
		pm.initial_velocity_max = 1.95 * push
		_grow(t)
	if crossed(prev, t, 0.45) or crossed(prev, t, 6.0):
		play("zip")
	if crossed(prev, t, T_START):
		play("pee")
	if crossed(prev, t, 1.7):
		play("whistle_tune")


## Kałuża tam, gdzie trafia strumień.
func _grow(t: float) -> void:
	if _puddle == null:
		var at: Vector3 = model.global_transform * FROM + forward() * 0.62
		var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return
		_puddle = cylinder(0.24, 0.004, mat(Color(0.95, 0.8, 0.2, 0.55)))
		(_puddle.mesh as CylinderMesh).radial_segments = 28
		((_puddle.mesh as CylinderMesh).material as StandardMaterial3D).roughness = 0.08
		_world_root().add_child(_puddle)
		_puddle.global_transform = Transform3D(basis_along(hit["normal"]), (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.004)
		get_tree().create_timer(PUDDLE_LIFE).timeout.connect(_puddle.queue_free)
	var k: float = lerpf(0.15, 1.0, clampf((t - T_START - 0.3) / 3.0, 0.0, 1.0))
	_puddle.scale = _puddle.scale.lerp(Vector3(k, 1.0, k * 0.8), 0.15)
