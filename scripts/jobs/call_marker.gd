class_name CallMarker
extends Node3D
## Cel telefonu w mieście (JobCalls.spot): różowe koło na ziemi ze słupem światła i ikona słuchawki, którą widać z daleka.

const PINK := Color("ff7ac8")
static var NEAR_CAM: float:
	get:
		return Settings.fog_far * 0.6

var calls: JobCalls
var _ring: MeshInstance3D
var _beam: MeshInstance3D
var _icon: Sprite3D
var _meters: Label3D
var _t: float = 0.0


func _ready() -> void:
	top_level = true
	visible = false
	var torus := TorusMesh.new()
	torus.inner_radius = JobCalls.SPOT_RADIUS - 0.22
	torus.outer_radius = JobCalls.SPOT_RADIUS
	torus.rings = 40
	torus.ring_segments = 6
	_ring = _mesh(torus, 0.85)
	_ring.scale.y = 0.25
	_ring.position.y = 0.06
	_beam = _mesh(_beam_mesh(), 0.5)
	_icon = Sprite3D.new()
	_icon.texture = RenderBox.texture("cel_call")
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.fixed_size = true
	_icon.pixel_size = 0.0012
	_icon.no_depth_test = true
	_icon.render_priority = 10
	_icon.ignore_occlusion_culling = true   # widać go też zza budynków
	add_child(_icon)
	_meters = Label3D.new()
	_meters.font = UITheme.hud_font(800)
	_meters.font_size = 64
	_meters.outline_size = 22
	_meters.outline_modulate = UITheme.INK
	_meters.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_meters.fixed_size = true
	_meters.pixel_size = 0.00075
	_meters.no_depth_test = true
	_meters.render_priority = 11
	_meters.outline_render_priority = 10
	_meters.offset = Vector2(0, -152)
	_meters.ignore_occlusion_culling = true
	add_child(_meters)


func _process(delta: float) -> void:
	visible = calls.state == JobCalls.State.ACTIVE and calls.spot != Vector3.INF
	if not visible:
		return
	_t += delta
	global_position = calls.spot
	var on_ground: bool = calls.call_data["id"] != "pilne" and not (is_instance_valid(calls.parcel) and calls.spot.distance_to(calls.parcel.global_position) < 1.0)
	_ring.visible = on_ground
	_beam.visible = on_ground
	var beat: float = 0.5 + 0.5 * sin(_t * 4.0)
	_ring.scale = Vector3(1.0 + beat * 0.05, 0.25, 1.0 + beat * 0.05)
	_icon.position = Vector3(0, (3.4 if on_ground else 1.1) + beat * 0.15, 0)
	_meters.position = _icon.position
	var cam: Camera3D = get_viewport().get_camera_3d()
	var far: float = cam.global_position.distance_to(global_position) if cam != null else 0.0
	if far > NEAR_CAM:                    # za mgłą kamera nic nie rysuje (CityView), a ikona ma stałą wielkość: przysuwamy ją wzdłuż spojrzenia
		_icon.global_position = cam.global_position + cam.global_position.direction_to(_icon.global_position) * NEAR_CAM
		_meters.global_position = _icon.global_position
	_icon.modulate.a = smoothstep(2.0, 5.0, far)
	_meters.modulate.a = _icon.modulate.a
	_meters.outline_modulate.a = _icon.modulate.a
	_meters.text = "%d m" % roundi(far)


func _mesh(mesh: Mesh, alpha: float) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = mesh is ArrayMesh
	mat.albedo_color = Color(PINK, alpha)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Ściana walca, która ku górze znika.
static func _beam_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = JobCalls.SPOT_RADIUS - 0.11
	for i in 40:
		var a := Vector3(cos(TAU * i / 40.0) * r, 0.0, sin(TAU * i / 40.0) * r)
		var b := Vector3(cos(TAU * (i + 1) / 40.0) * r, 0.0, sin(TAU * (i + 1) / 40.0) * r)
		for v: Vector3 in [a, b, b + Vector3.UP * 2.6, a, b + Vector3.UP * 2.6, a + Vector3.UP * 2.6]:
			st.set_color(Color(1, 1, 1, 0.8 if v.y < 1.0 else 0.0))
			st.add_vertex(v)
	return st.commit()
