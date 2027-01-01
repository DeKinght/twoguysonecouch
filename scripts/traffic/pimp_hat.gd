class_name PimpHat
extends HeadWear
## Kapelusz pimpa: fioletowy filc z szerokim rondem, opaska w panterkę i białe pióro po lewej stronie.
##
## Zakłada i farbuje go PedLook.dress: filc to kolor strefy HAT (do pary z koszulą), opaska - BOTTOM (z garnituru).
## Spada przewróconemu i wraca po wstaniu - patrz HeadWear. Główkę i obręcze liczy jak Fedora.

const AT := Vector3(0.0, 1.492, -0.026)
const TILT: float = 9.0
const FACE_AT := Vector3(0.0, 1.40, 0.245)
const HEAD_REST: float = 1.125
const CROWN := Vector3(0.252, 0.285, 0.272)
const BRIM: float = 0.150
const THICK: float = 0.013
const FEATHER := Color("f4efe2")

static var _meshes: Dictionary = {}


static func wear(model: Node3D, felt: Color, fur: Color) -> PimpHat:
	var h: PimpHat = of(model) as PimpHat
	if h == null:
		h = PimpHat.new()
		h.name = "PimpHat"
		h._put_on(model, HEAD_REST, AT, -TILT, 150.0)
	h._mesh.mesh = _mesh_for(felt, fur)
	return h


func nap() -> void:
	_place(FACE_AT, 78.0)


func _shapes() -> Array:
	var out: Array = []
	for part: Array in [[CROWN.x + BRIM - 0.01, 0.03, 0.0], [CROWN.x * 0.8, CROWN.y, CROWN.y * 0.5]]:
		var shape := CylinderShape3D.new()
		shape.radius = float(part[0])
		shape.height = float(part[1])
		out.append([shape, Vector3.UP * float(part[2])])
	return out


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _mesh_for(felt: Color, fur: Color) -> ArrayMesh:
	var id: String = felt.to_html() + fur.to_html()
	if _meshes.has(id):
		return _meshes[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for h: float in [0.0, 0.2, 0.4, 0.58, 0.74, 0.86]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return Fedora._crown(a, 1.0, h, CROWN)))
	for r: float in [0.97, 0.9, 0.78, 0.6, 0.4, 0.2, 0.0]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return Fedora._crown(a, r, 1.0, CROWN)))
	Fedora._skin(st, rings, felt)
	rings = []
	for k: Array in [[-0.04, 0.5], [0.25, 0.5], [0.55, 0.5], [0.85, 0.5], [0.97, 0.42], [1.0, 0.0], [0.97, -0.42], [0.85, -0.5], [0.45, -0.5], [-0.12, -0.5]]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return _brim(a, k[0]) + Vector3.UP * THICK * float(k[1])))
	Fedora._skin(st, rings, felt.darkened(0.06))
	rings = []
	for k: Array in [[0.02, 0.0], [0.03, 0.007], [0.15, 0.0075], [0.265, 0.007], [0.275, 0.0]]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return _band(a, k[0], k[1])))
	Fedora._skin(st, rings, fur)
	_spots(st, fur)
	_feather(st)
	st.index()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.metallic_specular = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED     # leżący do góry dnem ma wnętrze
	mesh.surface_set_material(0, m)
	_meshes[id] = mesh
	return mesh


## Szerokie rondo: przód i tył opadają, boki lekko wywinięte.
static func _brim(a: float, k: float) -> Vector3:
	var s: float = sin(a)
	var c: float = cos(a)
	var out: float = BRIM * k
	return Vector3(s * (CROWN.x + out), (0.042 * s * s - 0.020 * c * c) * k * k, c * (CROWN.z + out))


## Punkt opaski: `h` - wysokość jak w Fedora._crown, `off` - odstęp od filcu.
static func _band(a: float, h: float, off: float) -> Vector3:
	var p: Vector3 = Fedora._crown(a, 1.0, h, CROWN)
	return p + Vector3(p.x, 0, p.z).normalized() * off


## Cętki na opasce: dwa rzędy na zmianę, każda to ciemny, przerwany pierścień i jaśniejszy środek.
static func _spots(st: SurfaceTool, fur: Color) -> void:
	const N: int = 15
	var dark: Color = Color(fur.r * 0.44, fur.g * 0.30, fur.b * 0.14).lerp(fur.darkened(0.72), 0.35)
	var mid: Color = fur.darkened(0.25)
	for i in N * 2:
		var a0: float = TAU * (i * 0.5 + 0.11 * sin(i * 7.0)) / N
		var h0: float = (0.085 if i % 2 == 0 else 0.205) + 0.008 * sin(i * 3.3)
		var big: float = 0.017 + 0.003 * sin(i * 5.1)
		var spin: float = i * 2.4
		var at := func(ang: float, r: float) -> Vector3: return _band(a0 + cos(ang) * r / 0.26, h0 + sin(ang) * r / CROWN.y, 0.0084)
		var out: Vector3 = Vector3(sin(a0), 0, cos(a0))
		st.set_normal(out)
		for k in 10:
			var b0: float = TAU * k / 10.0
			var b1: float = TAU * (k + 1) / 10.0
			st.set_color(mid)
			for v: Vector3 in [at.call(0.0, 0.0), at.call(b0, big * 0.55), at.call(b1, big * 0.55)]:
				st.add_vertex(v)
			if (k + i) % 5 == 4:
				continue
			st.set_color(dark)
			for q: Array in [[b0, 0.5], [b0, 1.0], [b1, 1.0], [b0, 0.5], [b1, 1.0], [b1, 0.5]]:
				st.add_vertex(at.call(float(q[0]) + spin * 0.0, big * float(q[1])))


## Pióro zza opaski po lewej: wygięte do góry i do tyłu, z cieniem wzdłuż stosiny i kilkoma rozcięciami.
static func _feather(st: SurfaceTool) -> void:
	const N: int = 14
	var root: Vector3 = _band(PI * 0.5 - 0.35, 0.10, 0.012)
	var spine: Array = []
	for i in N + 1:
		var k: float = float(i) / N
		spine.append(root + Vector3(0.006 - 0.012 * k + 0.034 * k * k, 0.31 * k - 0.05 * k * k, -0.02 * k - 0.15 * k * k))
	for i in N:
		var way: Vector3 = (spine[i + 1] - spine[i]).normalized()
		var flat: Vector3 = way.cross(Vector3(0.82, 0.0, 0.57)).normalized()
		for side: float in [-1.0, 1.0]:
			var w0: float = _vane(float(i) / N, side)
			var w1: float = _vane(float(i + 1) / N, side)
			if i in ([5, 10] if side < 0.0 else [7]):
				w1 *= 0.62
			var lift := Vector3.RIGHT * 0.010
			var a: Vector3 = spine[i]
			var b: Vector3 = spine[i + 1]
			var c: Vector3 = b + flat * side * w1 + way * w1 * 0.35 - lift * w1 / 0.04
			var d: Vector3 = a + flat * side * w0 + way * w0 * 0.35 - lift * w0 / 0.04
			st.set_normal((Vector3.RIGHT + flat * side * 0.35).normalized())
			for v: Array in [[a, 0.14], [b, 0.14], [c, 0.0], [a, 0.14], [c, 0.0], [d, 0.0]]:
				st.set_color(FEATHER.darkened(v[1]))
				st.add_vertex(v[0])


## Szerokość pióra: goła nasada, najszersze w środku, ostry koniec.
static func _vane(k: float, side: float) -> float:
	return 0.004 + 0.046 * smoothstep(0.06, 0.34, k) * sqrt(maxf(0.0, 1.0 - pow(k, 3.0))) * (1.0 if side < 0.0 else 0.72)
