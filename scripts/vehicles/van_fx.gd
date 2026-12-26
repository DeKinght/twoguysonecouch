class_name VanFx
extends Node3D
## Efekty jazdy: ślady opon, iskry i odłamki przy uderzeniu, wstrząs dla kamery. Liczone u każdego z tego, co i tak przychodzi
## z hosta (net_skid, net_speed, uderzenia) - nic nie dokłada do sieci.

const MARKS: int = 700               ## tyle kawałków śladu naraz (najstarsze znikają)
const MARK_LEN: float = 0.34         ## długość kawałka [m]
const MARK_WIDTH: float = 0.2
const MARK_LIFE: float = 45.0        ## [s]
const RUBBER: Color = Color(0.045, 0.042, 0.045)
const DIRT: Color = Color(0.16, 0.11, 0.07)

## Wstrząs kamery 0..1: rośnie przy uderzeniu, szybko gaśnie (Player._place_chase_cam).
var shake: float = 0.0
## Prędkość w bok [m/s] (+ = w lewo auta), z ruchu widocznego u tego gracza - u klientów auto nie ma własnej prędkości.
var slide: float = 0.0
var _was_at := Vector3.INF

var van: Van
var _marks: MultiMesh
var _mark_mat: ShaderMaterial
var _next: int = 0
var _clock: float = 0.0
var _last: Array = [null, null]      ## ostatni punkt śladu lewego i prawego koła
var _sparks: CPUParticles3D
var _bits: CPUParticles3D
var _drag: CPUParticles3D            ## iskry spod końca otwartej klapy ciągniętej po ulicy


func setup(owner_van: Van) -> void:
	van = owner_van
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_mark_mat = ShaderMaterial.new()
	_mark_mat.shader = load("res://shaders/skid_mark.gdshader")
	_mark_mat.set_shader_parameter("life", MARK_LIFE)
	quad.material = _mark_mat
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	_marks.use_custom_data = true
	_marks.mesh = quad
	_marks.instance_count = MARKS
	_marks.visible_instance_count = 0
	var holder := MultiMeshInstance3D.new()
	holder.name = "Marks"
	holder.multimesh = _marks
	holder.top_level = true          # ślad zostaje na ulicy
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holder)
	holder.global_transform = Transform3D.IDENTITY

	_sparks = _burst(40, 0.55, Vector2(4.0, 9.0), 12.0)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.018, 0.17, 0.018)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.62, 0.22)
	hot.emission_enabled = true
	hot.emission = Color(1.0, 0.55, 0.15)
	hot.emission_energy_multiplier = 4.0
	spark.material = hot
	_sparks.mesh = spark
	_sparks.particle_flag_align_y = true
	_drag = _burst(22, 0.35, Vector2(1.5, 4.5), 9.0)
	_drag.one_shot = false
	_drag.explosiveness = 0.0
	_drag.spread = 38.0
	_drag.emission_box_extents = Vector3(0.5, 0.01, 0.02) * Van.S
	_drag.mesh = spark
	_drag.particle_flag_align_y = true
	_bits = _burst(16, 1.5, Vector2(2.0, 5.5), 14.0)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.07, 0.03, 0.05)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.6
	bit.material = paint
	_bits.mesh = bit
	_bits.angular_velocity_max = 700.0
	_bits.scale_amount_min = 0.5
	_bits.scale_amount_max = 1.3


func _burst(amount: int, life: float, speed: Vector2, gravity: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.7, 0.2, 0.1) * Van.S
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Uderzenie (Van._rpc_impact): strength = nagła zmiana prędkości [m/s].
func impact(crash: bool, strength: float) -> void:
	shake = clampf(maxf(shake, (strength - 0.6) * (0.11 if crash else 0.05)), 0.0, 1.0)
	if not crash or strength < 2.2:
		return
	var ahead: float = 1.0 if van.net_speed >= -0.3 else -1.0
	var at := Vector3(0, 0.6, van.nose * ahead)
	for p: CPUParticles3D in [_sparks, _bits]:
		p.position = at
		p.direction = Vector3(0, 0.8, -ahead)
	_sparks.restart()
	if strength > 4.0:
		_bits.color = van.paint_color()
		_bits.restart()


func _process(delta: float) -> void:
	if van == null:
		return
	shake = move_toward(shake, 0.0, delta * (0.6 + shake * 2.2))
	_clock += delta
	var drags: bool = van.net_door_open and van._door_angle > 0.95 and van.net_speed > 5.0 and van.is_company_van()
	if _drag.emitting != drags:
		_drag.emitting = drags
	if drags:
		_drag.global_position = van._door.to_global(Vector3(0.0, 0.98 * Van.S, 0.0))
		_drag.direction = Vector3(0.0, 0.5, -1.0)
	var at: Vector3 = van.global_position
	if _was_at.is_finite() and delta > 0.0001 and at.distance_to(_was_at) < 3.0:
		slide = lerpf(slide, ((at - _was_at) / delta).dot(van.global_basis.x), 1.0 - exp(-8.0 * delta))
	_was_at = at
	_mark_mat.set_shader_parameter("now", _clock)
	var strength: float = clampf(inverse_lerp(VanSmoke.START, 0.95, van.net_skid.y), 0.0, 1.0)
	for i in 2:
		_mark(i, strength)


func _mark(i: int, strength: float) -> void:
	var side: float = 1.0 if i == 0 else -1.0
	var hub: Vector3 = van.global_transform * Vector3(van.half_track * side, 0.42, van.axle_rear)
	var from: Variant = _last[i]
	if strength <= 0.02 or (from != null and hub.distance_to(from[1]) > 3.0):
		_last[i] = null
		return
	if from != null and hub.distance_to(from[1]) < MARK_LEN:
		return
	var q := PhysicsRayQueryParameters3D.create(hub, hub - van.global_basis.y * 0.9, 1)
	q.exclude = [van.get_rid()]
	var hit: Dictionary = van.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_last[i] = null
		return
	var at: Vector3 = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.008
	_last[i] = [at, hub]
	if from == null:
		return
	var along: Vector3 = at - (from[0] as Vector3)
	if along.length() < 0.02:
		return
	var up: Vector3 = hit["normal"]
	var z: Vector3 = along.normalized()
	var x: Vector3 = up.cross(z).normalized()
	# Kawałek trochę dłuższy niż krok, żeby na łuku nie było przerw.
	var basis_now := Basis(x * MARK_WIDTH, z.cross(x), z * (along.length() + 0.05))
	_marks.set_instance_transform(_next, Transform3D(basis_now, (at + (from[0] as Vector3)) * 0.5))
	var tone: Color = DIRT if van.net_skid.z > 0.5 else RUBBER
	tone.a = lerpf(0.18, 0.62, strength)
	_marks.set_instance_color(_next, tone)
	_marks.set_instance_custom_data(_next, Color(_clock, 0, 0, 0))
	_next = (_next + 1) % MARKS
	_marks.visible_instance_count = maxi(_marks.visible_instance_count, _next)
	if _next == 0:
		_marks.visible_instance_count = MARKS
