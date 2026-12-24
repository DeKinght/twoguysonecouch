@tool
class_name Pool
extends Area3D
## Basen przy Willi Influencerki. Środek węzła = środek lustra wody.
##   - lekkie rzeczy się unoszą, ciężkie leżą na dnie, wszystko w wodzie zwalnia,
##   - host: rzecz w wodzie traci wartość (od razu i z każdą sekundą), chyba że jest wodoodporna,
##   - gracz brodzi wolniej. Plusk słychać i widać u każdego (wykrywany lokalnie).

const SHADER: Shader = preload("res://shaders/pool_water.gdshader")
const SPLASH: AudioStream = preload("res://assets/audio/ambient/splash.wav")
## Wypór liczony od pudła rzeczy: tyle kg "pustej" objętości na m3 (kanapa dryfuje, lodówka tonie).
const LIFT: float = 60.0
const DRAG: float = 2.2
## Strata wartości: przy wpadnięciu i co sekundę (ułamek pełnej wartości, przy wytrzymałości 100).
const SOAK_ENTER: float = 0.10
const SOAK_SECOND: float = 0.03
const WADE_SPEED: float = 0.55

## Szerokość (X), głębokość (Y), długość (Z).
@export var size: Vector3 = Vector3(4.0, 0.5, 5.0)

var _items: Array[Grabbable] = []
var _tick: float = 0.0


func _ready() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(size.x, size.z)
	mesh.subdivide_width = 12
	mesh.subdivide_depth = 14
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("size", mesh.size)
	mesh.material = mat
	var water := MeshInstance3D.new()
	water.name = "Woda"
	water.mesh = mesh
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	collision_layer = 0
	collision_mask = 6          # gracze i rzeczy
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = -size.y * 0.5
	add_child(shape)
	body_entered.connect(_on_entered)
	body_exited.connect(_on_exited)


func _on_entered(body: Node3D) -> void:
	if body is Player:
		(body as Player).wade_factor = WADE_SPEED
		_splash(body.global_position, 0.6)
	elif body is Grabbable:
		var item := body as Grabbable
		_items.append(item)
		if item.sleeping or Time.get_ticks_msec() - int(item.get_meta("spawned", -9999)) < 1500:
			return              # stoi tu od początku
		_splash(item.global_position, clampf(item.size.length() * 0.6, 0.4, 1.6))
		if multiplayer.is_server():
			item.server_soak(SOAK_ENTER)


func _on_exited(body: Node3D) -> void:
	if body is Player:
		(body as Player).wade_factor = 1.0
	elif body is Grabbable:
		_items.erase(body)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _items.is_empty():
		return
	_tick += delta
	var soak: bool = _tick >= 1.0
	if soak:
		_tick = 0.0
	for k in range(_items.size() - 1, -1, -1):
		if not is_instance_valid(_items[k]):
			_items.remove_at(k)      # zniszczony w wodzie
			continue
		var item: Grabbable = _items[k]
		if soak and item.top_height() > global_position.y - size.y:
			item.server_soak(SOAK_SECOND)          # także to, co już leży na dnie
		if item.sleeping or item.freeze:
			continue
		var half: float = item.top_height() - item.global_position.y
		var under: float = clampf((global_position.y - item.global_position.y + half) / maxf(half * 2.0, 0.01), 0.0, 1.0)
		var volume: float = item.size.x * item.size.y * item.size.z
		item.apply_central_force(Vector3.UP * under * volume * LIFT * 9.8)
		item.apply_central_force(-item.linear_velocity * item.mass * DRAG * under)
		item.apply_torque(-item.angular_velocity * item.mass * 0.25 * under)


func _splash(at: Vector3, power: float) -> void:
	var spot := Vector3(at.x, global_position.y + 0.02, at.z)
	var p := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.94, 0.97)
	mat.roughness = 0.3
	drop.material = mat
	p.mesh = drop
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(16 + 26 * power)
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 38.0
	p.initial_velocity_min = 1.6 * power + 0.8
	p.initial_velocity_max = 3.2 * power + 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25 * power
	add_child(p)
	p.global_position = spot
	p.emitting = true
	var a := AudioStreamPlayer3D.new()
	a.stream = SPLASH
	a.volume_db = lerpf(-9.0, 1.0, clampf(power / 1.6, 0.0, 1.0))
	a.pitch_scale = randf_range(0.92, 1.1) * lerpf(1.25, 0.85, clampf(power / 1.6, 0.0, 1.0))
	a.max_distance = 35.0
	add_child(a)
	a.global_position = spot
	a.play()
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
	a.finished.connect(a.queue_free)
