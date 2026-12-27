class_name Dangle
extends BoneAttachment3D
## Coś, co zwisa z postaci i buja się przy każdym ruchu: pejsy dziadka i frędzle wystające spod marynarki.
##
## Wahadło z jednym punktem na końcu (Verlet): ciągnie je grawitacja, szarpie ruch kości. Kręcony pejs jest też sprężynką,
## więc przy kroku podskakuje. Z daleka wisi nieruchomo (FAR). Zakłada je PedLook.dress (PedLook.SPECS), tylko na pokaz.

const FAR: float = 22.0
const GRAVITY: float = 9.0
const DRAG: float = 2.6               ## tłumienie bujania [1/s]
const HEAD_REST: float = 1.0697       ## wysokość kości głowy w modelu [m] - z niej przelicznik jednostek szkieletu
const HAIR_LENGTH: float = 0.27
const FRINGE_LENGTH: float = 0.19

static var _meshes: Dictionary = {}

var length: float = 0.2               ## [m modelu]
var bounce: float = 0.0               ## o ile może się rozciągnąć (0 - sztywny)
var inward: float = 0.04              ## najdalej w stronę ciała (sinus kąta)
var side: float = 1.0
var _mesh: MeshInstance3D
var _frame := Transform3D.IDENTITY    ## zaczep w układzie kości; osie jak w modelu
var _tip := Vector3.ZERO
var _last := Vector3.ZERO
var _still: bool = true


## Pejsy: po jednym z każdej strony, przed uchem.
static func sidelocks(model: Node3D, hair: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var d: Dangle = _hang(model, "Pejs%s" % ("L" if s > 0.0 else "P"), "mixamorig_Head", Vector3(s * 0.27, 1.318, 0.036), HAIR_LENGTH, 60.0)
		d.side = s
		d.bounce = 0.22
		d._mesh.mesh = _curl(hair.lightened(0.16), s)


## Frędzle (cicit): przy biodrach, spod marynarki - z każdej strony przedni i tylny.
static func fringes(model: Node3D) -> void:
	for s: float in [-1.0, 1.0]:
		var d: Dangle = _hang(model, "Fredzle%s" % ("L" if s > 0.0 else "P"), "mixamorig_Hips", Vector3(s * 0.243, 0.455, -0.02), FRINGE_LENGTH, 35.0)
		d.side = s
		d.inward = 0.0
		d._mesh.mesh = _tassels(s)


static func _hang(model: Node3D, id: String, bone: String, at: Vector3, reach: float, far: float) -> Dangle:
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var old: Node = sk.get_node_or_null(id)
	if old != null:
		return old as Dangle
	var d := Dangle.new()
	d.name = id
	d.bone_name = bone
	d.length = reach
	d._mesh = MeshInstance3D.new()
	d._mesh.visibility_range_end = far
	d.add_child(d._mesh)
	sk.add_child(d)
	var unit: float = sk.get_bone_global_rest(sk.find_bone("mixamorig_Head")).origin.y / HEAD_REST
	d._frame = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * unit), at * unit)
	d._mesh.transform = d._frame
	return d


func _process(dt: float) -> void:
	var t: Transform3D = global_transform * _frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or dt <= 0.0 or cam.global_position.distance_squared_to(t.origin) > FAR * FAR:
		if not _still:
			_still = true
			_mesh.transform = _frame
		return
	var k: float = t.basis.x.length()
	var b: Basis = t.basis.orthonormalized()
	var reach: float = length * k
	if _still or _tip.distance_to(t.origin) > reach * 4.0:   # pierwszy raz albo przeniesiony w inne miejsce
		_still = false
		_tip = t.origin + Vector3.DOWN * reach
		_last = _tip
	var step: float = minf(dt, 1.0 / 30.0)
	var move: Vector3 = (_tip - _last) * exp(-DRAG * step)
	_last = _tip
	_tip += move.limit_length(reach * 0.6) + Vector3.DOWN * GRAVITY * k * step * step
	var arm: Vector3 = _tip - t.origin
	var far: float = maxf(arm.length(), 0.001)
	if bounce > 0.0:
		far = clampf(lerpf(far, reach, 1.0 - exp(-14.0 * step)), reach * (1.0 - bounce), reach * (1.0 + bounce))
	else:
		far = reach
	# Nie wchodzi w policzek ani w nogę, a do przodu i do tyłu buja się najwyżej na ukos.
	var d: Vector3 = b.inverse() * arm.normalized()
	d.x = side * clampf(d.x * side, -inward, 0.75)
	d.z = clampf(d.z, -0.45, 0.7)
	d.y = -sqrt(maxf(1.0 - d.x * d.x - d.z * d.z, 0.15))
	d = d.normalized()
	_tip = t.origin + b * d * far
	var turn := Basis(Quaternion(Vector3.DOWN, d))
	_mesh.global_transform = Transform3D(b * turn * Basis.from_scale(Vector3(k, k * far / reach, k)), t.origin)


# --- Budowa -------------------------------------------------------------------------------------------------------
# Siatki wiszą od (0, 0, 0) w dół, w osiach modelu.

static func _curl(hair: Color, s: float) -> ArrayMesh:
	var id: String = "%s%d" % [hair.to_html(), int(s)]
	if _meshes.has(id):
		return _meshes[id]
	var path := PackedVector3Array()
	var n: int = 44
	for i in n + 1:
		var f: float = float(i) / n
		var a: float = f * TAU * 3.1
		var wide: float = 0.018 * smoothstep(0.0, 0.16, f) * lerpf(1.0, 0.8, f)
		# Początek schowany w bokobrodzie, dalej kręci się w dół i lekko wywija na końcu.
		path.append(Vector3(s * (-0.03 * smoothstep(0.16, 0.0, f) + 0.006 * smoothstep(0.85, 1.0, f)) + cos(a) * wide * s,
				0.012 - f * (HAIR_LENGTH + 0.012), sin(a) * wide))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Specs.tube(st, path, 0.0185, 0.0185, hair, 10, func(f: float) -> float:
		return lerpf(0.2, 1.0, smoothstep(0.0, 0.13, f)) * lerpf(1.0, 0.3, pow(f, 2.2)))
	_meshes[id] = _finish(st)
	return _meshes[id]


static func _tassels(s: float) -> ArrayMesh:
	var id: String = "fredzle%d" % int(s)
	if _meshes.has(id):
		return _meshes[id]
	var white := Color("f1ede2")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [0.052, -0.052]:
		var top := Vector3(0, 0, z)
		Specs.tube(st, PackedVector3Array([top, top + Vector3.DOWN * 0.045, top + Vector3.DOWN * 0.085]), 0.0058, 0.0058, white, 6)
		for y: float in [0.03, 0.05, 0.068, 0.084]:   # supełki
			Specs.tube(st, PackedVector3Array([top + Vector3.DOWN * (y - 0.003), top + Vector3.DOWN * (y + 0.003)]), 0.0088, 0.0088, white.darkened(0.05), 6)
		for i in 4:
			var out := Vector3(cos(TAU * (i + 0.4) / 4.0), 0, sin(TAU * (i + 0.4) / 4.0))
			var strand := PackedVector3Array()
			for k in 5:
				var f: float = k / 4.0
				strand.append(top + Vector3.DOWN * lerpf(0.084, FRINGE_LENGTH + 0.012 * sin(i * 2.4 + z * 60.0), f) + out * (0.003 + 0.011 * f)
						+ Vector3(s * 0.003, 0, 0.004) * sin(f * 5.0 + i))
			Specs.tube(st, strand, 0.0036, 0.003, white, 5)
	_meshes[id] = _finish(st)
	return _meshes[id]


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.index()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	m.metallic_specular = 0.3
	mesh.surface_set_material(0, m)
	return mesh
