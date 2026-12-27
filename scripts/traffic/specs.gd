class_name Specs
extends HeadWear
## Złote okulary-połówki dziadka, noszone na samym końcu nosa: osobna siatka z prawdziwie przezroczystymi szkłami.
##
## Zakłada je PedLook.dress (PedLook.SPECS). Spadają przewróconemu i wracają po wstaniu - patrz HeadWear.
## Siatka: układ modelu (góra +Y, przód +Z), środek = mostek nad nosem.

const HEAD_REST: float = 1.0697       ## wysokość kości głowy w modelu [m]
const AT := Vector3(0.0, 1.268, 0.262)
const TILT: float = 6.0
const LENS := Vector2(0.066, 0.074)   ## pół szerokości i głębokość połówki
const LENS_X: float = 0.127           ## środek szkła od nosa
const WIRE: float = 0.0062            ## grubość drutu
const GOLD := Color("c9982f")

static var _shape: ArrayMesh


static func wear(model: Node3D) -> Specs:
	var s: Specs = of(model) as Specs
	if s == null:
		s = Specs.new()
		s.name = "Specs"
		s._put_on(model, HEAD_REST, AT, TILT, 45.0)
		s._mesh.mesh = _build()
		s._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


## Śpi: okulary wsunięte na czoło.
func nap() -> void:
	_place(Vector3(0.0, 1.43, 0.262), -14.0)


func _shapes() -> Array:
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.08, 0.26)
	return [[box, Vector3(0.0, 0.01, -0.12)]]


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _build() -> ArrayMesh:
	if _shape != null:
		return _shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var rim := PackedVector3Array()
		for i in 25:
			rim.append(_lens(PI * i / 24.0, side))
		tube(st, rim, WIRE, WIRE, GOLD)
		# Góra połówki jest prawie bez oprawki: cienki drucik.
		tube(st, PackedVector3Array([rim[0], rim[24]]), WIRE * 0.45, WIRE * 0.45, GOLD)
		glass.set_normal(Vector3.BACK)
		for i in 24:
			for v: Vector3 in [_lens(PI * 0.5, side) * Vector3(1, 0, 1), rim[i], rim[i + 1]]:
				glass.set_normal(Vector3(v.x - side * LENS_X, v.y, 0.12).normalized())
				glass.add_vertex(v)
		# Zauszniki: zawias, prosto nad ucho i haczyk za nie.
		var hinge: Vector3 = rim[0] if side > 0.0 else rim[24]
		tube(st, PackedVector3Array([hinge + Vector3(-side * 0.004, 0, 0), hinge + Vector3(side * 0.012, 0.001, -0.004)]), 0.0095, 0.0095, GOLD)
		var arm := PackedVector3Array([hinge + Vector3(side * 0.006, 0, 0), Vector3(side * 0.226, 0.018, -0.075),
				Vector3(side * 0.25, 0.036, -0.165), Vector3(side * 0.263, 0.053, -0.235), Vector3(side * 0.272, 0.062, -0.285),
				Vector3(side * 0.278, 0.052, -0.325), Vector3(side * 0.276, 0.02, -0.352)])
		tube(st, smooth(arm, 5), WIRE * 0.95, WIRE * 0.8, GOLD)
	# Mostek: łuk oparty na nosie.
	var bridge := PackedVector3Array()
	for i in 13:
		var a: float = PI * i / 12.0
		bridge.append(Vector3(-cos(a) * (LENS_X - LENS.x + 0.002), sin(a) * 0.026, sin(a) * 0.03))
	tube(st, bridge, WIRE * 1.05, WIRE * 1.05, GOLD)
	st.index()
	var mesh: ArrayMesh = st.commit()
	var gold := StandardMaterial3D.new()
	gold.vertex_color_use_as_albedo = true
	gold.vertex_color_is_srgb = true
	gold.metallic = 0.55
	gold.roughness = 0.32
	mesh.surface_set_material(0, gold)
	glass.commit(mesh)
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(0.86, 0.94, 1.0, 0.16)
	clear.roughness = 0.05
	clear.metallic_specular = 0.9
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, clear)
	_shape = mesh
	return mesh


## Brzeg połówki: kąt 0..PI od prawej do lewej, płasko u góry.
static func _lens(a: float, side: float) -> Vector3:
	var x: float = side * LENS_X + cos(a) * LENS.x
	return Vector3(x, -pow(sin(a), 0.85) * LENS.y, -0.02 * smoothstep(0.1, 0.2, absf(x)))


## Gładka krzywa przez podane punkty.
static func smooth(points: PackedVector3Array, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in points.size() - 1:
		for k in steps:
			out.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / steps))
	out.append(points[-1])
	return out


## Drut wzdłuż punktów, od grubości `r0` do `r1`, z zaokrąglonymi końcami.
static func tube(st: SurfaceTool, path: PackedVector3Array, r0: float, r1: float, color: Color, sides: int = 8, bulge := Callable()) -> void:
	var n: int = path.size()
	st.set_color(color)
	var ahead: Vector3 = (path[1] - path[0]).normalized()
	var u: Vector3 = ahead.cross(Vector3.RIGHT if absf(ahead.x) < 0.8 else Vector3.UP).normalized()
	var rings: Array = []
	var normals: Array = []
	for i in n:
		ahead = (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		u = (u - ahead * u.dot(ahead)).normalized()
		var v: Vector3 = ahead.cross(u)
		var r: float = lerpf(r0, r1, float(i) / (n - 1))
		if bulge.is_valid():
			r *= float(bulge.call(float(i) / (n - 1)))
		var ends: Array = [[0.0, r]]
		if i == 0:
			ends = [[-r * 0.8, 0.0], [-r * 0.5, r * 0.75], [0.0, r]]
		elif i == n - 1:
			ends = [[0.0, r], [r * 0.5, r * 0.75], [r * 0.8, 0.0]]
		for e: Array in ends:
			var ring := PackedVector3Array()
			var nr := PackedVector3Array()
			for k in sides:
				var a: float = TAU * k / sides
				var out: Vector3 = u * cos(a) + v * sin(a)
				ring.append(path[i] + ahead * float(e[0]) + out * float(e[1]))
				nr.append((out * maxf(float(e[1]) / maxf(r, 0.0001), 0.02) + ahead * float(e[0]) / maxf(r, 0.0001)).normalized())
			rings.append(ring)
			normals.append(nr)
	for i in rings.size() - 1:
		for k in sides:
			var j: int = (k + 1) % sides
			for c: Array in [[i, k], [i + 1, j], [i + 1, k], [i, k], [i, j], [i + 1, j]]:
				st.set_normal(normals[c[0]][c[1]])
				st.add_vertex(rings[c[0]][c[1]])
