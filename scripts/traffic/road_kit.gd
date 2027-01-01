class_name RoadKit
extends RefCounted
## Sprzęt i plansze robót drogowych (RoadSite): dziury, pryzmy, łopata, młot pneumatyczny, malowarka, przepychaczka, kogut na dach.
## Wszystko składa się z brył w jednej siatce z kolorami w wierzchołkach, więc każda rzecz to jedno rysowanie.

const WOOD := Color("9a6a3c")
const STEEL := Color("8b9095")
const IRON := Color("33363a")
const ORANGE := Color("e8641b")
const YELLOW := Color("f0b51e")
const RUBBER := Color("17171a")
const RED := Color("b3261e")
const WHITE := Color("e9e6dc")
const TAR := Color("2b2b2f")
const GRAVEL := Color("7c7872")
const SOIL := Color("5b4230")
const FADE: float = 90.0

static var _meshes: Dictionary = {}
static var _mat: StandardMaterial3D
static var _shine: StandardMaterial3D
static var _hole: Shader


## Zbiera bryły w jedną siatkę.
class Bits extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func add(mesh: PrimitiveMesh, t: Transform3D, color: Color) -> void:
		var a: Array = mesh.get_mesh_arrays()
		var base: int = v.size()
		var nb: Basis = t.basis.inverse().transposed()
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			v.append(t * p)
		for p: Vector3 in a[Mesh.ARRAY_NORMAL]:
			n.append((nb * p).normalized())
			c.append(color.srgb_to_linear())
		for k: int in a[Mesh.ARRAY_INDEX]:
			i.append(base + k)

	func box(at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
		var m := BoxMesh.new()
		m.size = size
		add(m, Transform3D(turn, at), color)

	## Walec od `a` do `b`.
	func rod(a: Vector3, b: Vector3, r: float, color: Color, r2: float = -1.0, sides: int = 10) -> void:
		var m := CylinderMesh.new()
		m.bottom_radius = r
		m.top_radius = r if r2 < 0.0 else r2
		m.height = a.distance_to(b)
		m.radial_segments = sides
		m.rings = 1
		var y: Vector3 = (b - a).normalized()
		var x: Vector3 = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
		add(m, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), color)

	func ball(at: Vector3, r: Vector3, color: Color) -> void:
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 12
		m.rings = 6
		add(m, Transform3D(Basis.from_scale(r), at), color)

	func done() -> ArrayMesh:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, RoadKit.material())
		return mesh


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.72
		_mat.metallic_specular = 0.35
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


static func mesh(what: String) -> ArrayMesh:
	if not _meshes.has(what):
		_meshes[what] = _build(what)
	return _meshes[what]


static func node(what: String, fade: float = FADE, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(what)
	mi.visibility_range_end = fade
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build(what: String) -> ArrayMesh:
	var b := Bits.new()
	match what:
		"lopata":        # trzonek wzdłuż Y: uchwyt u góry (y = 0), czubek na dole (-1,02)
			b.rod(Vector3(0, -0.72, 0), Vector3(0, -0.05, 0), 0.0155, WOOD)
			for s: float in [-1.0, 1.0]:
				b.rod(Vector3(0, -0.07, 0), Vector3(0.052 * s, -0.015, 0), 0.009, IRON, 0.009, 6)
			b.rod(Vector3(-0.06, -0.008, 0), Vector3(0.06, -0.008, 0), 0.014, ORANGE)
			b.rod(Vector3(0, -0.8, 0.0), Vector3(0, -0.69, 0), 0.021, IRON, 0.018)
			var cols: int = 6
			var rows: int = 7
			for r in rows - 1:
				for k in cols - 1:
					var quad: Array[Vector3] = []
					for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						quad.append(_blade((k + o.x) / float(cols - 1) * 2.0 - 1.0, (r + o.y) / float(rows - 1)))
					_quad(b, quad, STEEL.lerp(IRON, 0.35 if r < 1 else 0.0))
		"mlot":          # młot pneumatyczny, czubek grotu w (0, 0, 0), ręce przy y = 0,72
			b.rod(Vector3.ZERO, Vector3(0, 0.3, 0), 0.008, STEEL, 0.017, 8)
			b.rod(Vector3(0, 0.27, 0), Vector3(0, 0.36, 0), 0.034, IRON, 0.05)
			b.rod(Vector3(0, 0.36, 0), Vector3(0, 0.62, 0), 0.062, YELLOW, 0.066, 14)
			b.rod(Vector3(0, 0.44, 0), Vector3(0, 0.47, 0), 0.069, IRON, 0.069, 14)
			b.rod(Vector3(0, 0.62, 0), Vector3(0, 0.67, 0), 0.066, IRON, 0.045, 14)
			b.box(Vector3(0, 0.69, 0), Vector3(0.12, 0.07, 0.085), YELLOW)
			b.rod(Vector3(-0.235, 0.72, 0), Vector3(0.235, 0.72, 0), 0.013, IRON)
			for s: float in [-1.0, 1.0]:
				b.rod(Vector3(0.12 * s, 0.72, 0), Vector3(0.245 * s, 0.72, 0), 0.021, RUBBER)
		"malowarka":     # wózek do pasów: raczka z tyłu (+Z), dysza z przodu, koła na ziemi
			for s: float in [-1.0, 1.0]:
				b.rod(Vector3(0.17 * s, 0.1, 0.2), Vector3(0.21 * s, 0.1, 0.2), 0.1, RUBBER, 0.1, 14)
				b.rod(Vector3(0.168 * s, 0.1, 0.2), Vector3(0.213 * s, 0.1, 0.2), 0.045, YELLOW, 0.045, 10)
				b.rod(Vector3(0.14 * s, 0.17, 0.2), Vector3(0.14 * s, 0.17, -0.28), 0.014, ORANGE, -1.0, 8)
				b.rod(Vector3(0.14 * s, 0.17, 0.2), Vector3(0.14 * s, 0.68, 0.46), 0.014, ORANGE, -1.0, 8)
			b.rod(Vector3(-0.2, 0.68, 0.46), Vector3(0.2, 0.68, 0.46), 0.019, RUBBER)
			b.rod(Vector3(-0.17, 0.1, 0.2), Vector3(0.17, 0.1, 0.2), 0.012, IRON, -1.0, 8)
			b.rod(Vector3(-0.02, 0.07, -0.28), Vector3(0.02, 0.07, -0.28), 0.07, RUBBER, -1.0, 14)
			b.box(Vector3(0, 0.17, -0.04), Vector3(0.3, 0.02, 0.5), IRON)
			b.rod(Vector3(0, 0.18, 0.0), Vector3(0, 0.43, 0.0), 0.12, WHITE, 0.12, 16)
			b.rod(Vector3(0, 0.43, 0.0), Vector3(0, 0.46, 0.0), 0.125, IRON, 0.1, 16)
			b.rod(Vector3(0.16, 0.17, -0.16), Vector3(0.16, 0.045, -0.16), 0.02, STEEL, 0.03, 8)
		"przepychaczka":  # kij wzdłuż Y, guma na dole (y = 0)
			b.rod(Vector3(0, 0.1, 0), Vector3(0, 0.62, 0), 0.017, WOOD)
			b.rod(Vector3(0, 0.0, 0), Vector3(0, 0.085, 0), 0.115, RED, 0.06, 16)
			b.rod(Vector3(0, 0.085, 0), Vector3(0, 0.13, 0), 0.06, RED, 0.024, 16)
		"pokrywa":       # właz: środek na dole
			b.rod(Vector3.ZERO, Vector3(0, 0.05, 0), 0.36, IRON, 0.35, 24)
			for k in 12:
				var turn := Basis(Vector3.UP, TAU * k / 12.0)
				b.box(turn * Vector3(0, 0.054, 0.24), Vector3(0.05, 0.012, 0.13), STEEL.darkened(0.45), turn)
			for k in 6:
				var turn := Basis(Vector3.UP, TAU * k / 6.0)
				b.box(turn * Vector3(0, 0.054, 0.09), Vector3(0.05, 0.012, 0.07), STEEL.darkened(0.45), turn)
		"blacha":        # płyta na wykopie
			b.box(Vector3(0, 0.014, 0), Vector3(2.0, 0.028, 1.25), STEEL.darkened(0.35))
			for x in 12:
				for z in 7:
					b.box(Vector3(-0.9 + x * 0.163, 0.03, -0.5 + z * 0.166), Vector3(0.07, 0.006, 0.02), STEEL.darkened(0.15), Basis(Vector3.UP, 0.7 if (x + z) % 2 else -0.7))
		"rura":          # kawałek pękniętej rury
			b.rod(Vector3(-0.75, 0.11, 0), Vector3(0.75, 0.11, 0), 0.11, Color("3c6e8f"), 0.11, 16)
			for s: float in [-1.0, 1.0]:
				b.rod(Vector3(0.75 * s, 0.11, 0), Vector3(0.69 * s, 0.11, 0), 0.155, Color("2f566f"), 0.155, 16)
				b.rod(Vector3(0.752 * s, 0.11, 0), Vector3(0.745 * s, 0.11, 0), 0.09, RUBBER, 0.09, 16)
		"kogut":         # belka świetlna na dach (szkła osobno: lampa)
			b.box(Vector3(0, 0.03, 0), Vector3(0.95, 0.05, 0.2), IRON)
			b.box(Vector3(0, 0.1, 0), Vector3(0.36, 0.1, 0.17), WHITE)
		"lampa":
			for s: float in [-1.0, 1.0]:
				b.rod(Vector3(0.33 * s, 0.055, 0), Vector3(0.33 * s, 0.16, 0), 0.085, Color("ff9a1f"), 0.07, 14)
		_:
			if what.begins_with("kupa"):   # "kupa|kolor|promień|wysokość|ziarno"
				var a: PackedStringArray = what.split("|")
				return _heap(Color(a[1]), float(a[2]), float(a[3]), int(a[4]))
	return b.done()


static func _blade(u: float, v: float) -> Vector3:
	var w: float = 0.098 * (1.0 if v < 0.55 else sqrt(maxf(1.0 - pow((v - 0.55) / 0.46, 2.0), 0.0)))
	return Vector3(u * w, -0.77 - v * 0.25, -0.012 - 0.03 * (1.0 - u * u) + 0.035 * v)


static func _quad(b: Bits, q: Array[Vector3], color: Color) -> void:
	var nrm: Vector3 = (q[2] - q[0]).cross(q[1] - q[3])
	nrm = nrm.normalized() if nrm.length_squared() > 1e-10 else Vector3.BACK
	var base: int = b.v.size()
	for p: Vector3 in q:
		b.v.append(p)
		b.n.append(nrm)
		b.c.append(color.srgb_to_linear())
	b.i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))


## Pryzma asfaltu, żwiru albo ziemi: kopiec z nierówności, szeroki na dwa promienie.
static func _heap(color: Color, r: float, h: float, seed_: int) -> ArrayMesh:
	var b := Bits.new()
	var rough := FastNoiseLite.new()
	rough.seed = seed_
	rough.frequency = 2.4
	var rings: int = 9
	var sides: int = 26
	var at := func(k: int, s: int) -> Vector3:
		var t: float = k / float(rings)
		var a: float = TAU * (s % sides) / sides
		var out: float = r * t * (1.0 + 0.22 * rough.get_noise_2d(cos(a) * 1.3, sin(a) * 1.3))
		var p := Vector3(cos(a) * out, 0, sin(a) * out)
		p.y = h * (1.0 - smoothstep(0.0, 1.0, t)) * (1.0 + 0.5 * rough.get_noise_2d(p.x * 3.0, p.z * 3.0)) + 0.035 * absf(rough.get_noise_2d(p.x * 9.0 + 40.0, p.z * 9.0)) * (1.0 - t)
		return p
	for k in rings:
		for s in sides:
			var q: Array[Vector3] = [at.call(k, s), at.call(k, s + 1), at.call(k + 1, s + 1), at.call(k + 1, s)]
			var tint: float = 0.5 + 0.5 * rough.get_noise_2d(s * 3.7 + k * 11.3, k * 5.1)
			_quad(b, q, color.darkened(0.3).lerp(color.lightened(0.12), tint))
	for k in b.n.size():
		if b.n[k].y < 0.0:
			b.n[k] = -b.n[k]
	return b.done()


## Wężyk od kompresora (`a`) do młota (`b`), leży na ziemi.
static func hose(a: Vector3, b: Vector3, seed_: int) -> MeshInstance3D:
	var c := Curve3D.new()
	var mid: Vector3 = (a + b) * 0.5
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * (0.5 if seed_ % 2 else -0.5)
	c.add_point(a, Vector3.ZERO, Vector3(0, -0.3, 0))
	c.add_point(Vector3(lerpf(a.x, b.x, 0.3), 0.03, lerpf(a.z, b.z, 0.3)) + side, (a - mid) * 0.25, (b - a) * 0.15)
	c.add_point(Vector3(lerpf(a.x, b.x, 0.75), 0.03, lerpf(a.z, b.z, 0.75)) - side * 0.5, (a - b) * 0.15, (b - a) * 0.12)
	c.add_point(b, Vector3(0, -0.4, 0), Vector3.ZERO)
	var pts: PackedVector3Array = c.tessellate_even_length(5, 0.12)
	var bits := Bits.new()
	for k in range(1, pts.size()):
		bits.rod(pts[k - 1], pts[k], 0.018, RUBBER, -1.0, 6)
	var mi := MeshInstance3D.new()
	mi.mesh = bits.done()
	mi.visibility_range_end = 45.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Dziura w jezdni: kind jak w shaderze (0 wyboje, 1 studzienka, 2 woda).
static func hole(kind: int, half: Vector2, depth: float, seed_: float) -> MeshInstance3D:
	if _hole == null:
		_hole = load("res://shaders/road_hole.gdshader")
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = half * 2.9
	mi.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = _hole
	m.set_shader_parameter("half_size", half)
	m.set_shader_parameter("depth", depth)
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("seed", seed_)
	m.set_shader_parameter("rough_edge", 0.0 if kind == 1 else 0.2)
	m.set_shader_parameter("rim", 0.14 if kind == 1 else 0.16)
	mi.material_override = m
	mi.visibility_range_end = FADE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Świecące szkła koguta (jeden materiał na auto, bo mruga).
static func lamp_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ff9a1f")
	m.emission_enabled = true
	m.emission = Color("ff8a10")
	m.roughness = 0.3
	return m


## Mokra plama albo świeża farba na jezdni.
static func flat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m
