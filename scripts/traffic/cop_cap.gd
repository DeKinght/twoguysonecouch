class_name CopCap
extends HeadWear
## Czapka gliniarza: szerokie denko, czarny otok z lakierowanym paskiem i daszkiem, z przodu złota tarcza.
##
## Zakłada i farbuje ją PedLook.dress: sukno ma kolor koszuli (TOP). Spada przewróconemu i wraca po wstaniu - patrz HeadWear.
## Siatka: środek układu = środek otworu na głowę, góra +Y, przód +Z (jak model).

const HEAD_REST: float = 1.2035       ## wysokość kości głowy w modelu [m]
const AT := Vector3(0.0, 1.592, -0.036)
const TILT: float = 5.0
const FACE_AT := Vector3(0.0, 1.47, 0.215)
const BAND := Vector3(0.250, 0.074, 0.272)   ## otok: pół szerokości, wysokość, pół długości
const LEATHER := Color("15161a")
const GOLD := Color("dca83c")
const PALE := Color("f3d27e")
const INK := Color("1c2440")
const VISOR: float = 1.18             ## daszek sięga tyle w bok od przodu [rad]

static var _meshes: Dictionary = {}


static func wear(model: Node3D, cloth: Color) -> CopCap:
	var c: CopCap = null
	for w: HeadWear in HeadWear.all(model):
		if w is CopCap:
			c = w
	if c == null:
		c = CopCap.new()
		c.name = "CopCap"
		c._put_on(model, HEAD_REST, AT, -TILT, 150.0)
	c._mesh.mesh = _mesh_for(cloth)
	return c


## Zsunięta na twarz (śpi na plecach).
func nap() -> void:
	_place(FACE_AT, 78.0)


func _shapes() -> Array:
	var out: Array = []
	for part: Array in [[BAND.x + 0.07, 0.06, 0.15], [BAND.x, BAND.y + 0.1, 0.06]]:
		var shape := CylinderShape3D.new()
		shape.radius = float(part[0])
		shape.height = float(part[1])
		out.append([shape, Vector3.UP * float(part[2])])
	return out


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _mesh_for(cloth: Color) -> ArrayMesh:
	var id: String = cloth.to_html()
	if _meshes.has(id):
		return _meshes[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Denko: od otoku na zewnątrz, przez miękką krawędź i wypukły wierzch do środka; w środku ciemna podszewka.
	var rings: Array = [Fedora._ring(func(a: float) -> Vector3: return _side(a, 0.9, 0.02)), Fedora._ring(func(a: float) -> Vector3: return _side(a, 0.9, BAND.y))]
	Fedora._skin(st, [rings[1], rings[0]], LEATHER)
	rings = []
	for k: float in [0.0, 0.25, 0.5, 0.75, 0.93]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return _flare(a, k)))
	Fedora._skin(st, rings, cloth)
	rings = []
	for r: float in [0.985, 0.95, 0.88, 0.76, 0.6, 0.4, 0.2, 0.0]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return _top(a, r)))
	rings.push_front(Fedora._ring(func(a: float) -> Vector3: return _flare(a, 0.93).lerp(_top(a, 0.985), 0.6)))
	Fedora._skin(st, rings, cloth.lightened(0.02))
	_loop(st, func(a: float) -> Vector3: return _flare(a, 1.0), 0.0075, cloth.darkened(0.25))
	_loop(st, func(a: float) -> Vector3: return _side(a, 1.012, BAND.y), 0.0055, cloth.darkened(0.3))
	st.index()
	var mesh: ArrayMesh = st.commit()
	# Lakier i złoto.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rings = []
	for k: Array in [[0.0, 0.985], [0.008, 1.01], [BAND.y - 0.008, 1.01], [BAND.y, 0.99]]:
		rings.append(Fedora._ring(func(a: float) -> Vector3: return _side(a, k[1], k[0])))
	Fedora._skin(st, rings, LEATHER)
	_visor(st)
	var strap := PackedVector3Array()
	for i in 29:
		var a: float = lerpf(-VISOR - 0.14, VISOR + 0.14, i / 28.0)
		strap.append(_side(a, 1.03, 0.022 + 0.006 * cos(a)))
	Specs.tube(st, strap, 0.0095, 0.0095, LEATHER.lightened(0.09))
	for s: float in [-1.0, 1.0]:
		WalkingCane._ball(st, _side(s * (VISOR + 0.16), 1.035, 0.026), Vector3(0.016, 0.016, 0.016), GOLD)
	_shield(st)
	st.index()
	st.commit(mesh)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = [0.9, 0.27][i]
		m.metallic = [0.0, 0.45][i]
		m.metallic_specular = [0.25, 0.6][i]
		m.cull_mode = BaseMaterial3D.CULL_DISABLED     # leżąca do góry dnem ma wnętrze
		mesh.surface_set_material(i, m)
	_meshes[id] = mesh
	return mesh


## Punkt na otoku: kąt (0 = przód), `k` - ile obwodu, wysokość.
static func _side(a: float, k: float, h: float) -> Vector3:
	return Vector3(sin(a) * BAND.x * k, h, cos(a) * BAND.z * k)


## Dolna strona denka: od otoku (0) do krawędzi (1). Z przodu stoi i ma miejsce na tarczę, boki i tył leżą szeroko.
static func _flare(a: float, k: float) -> Vector3:
	var front: float = smoothstep(0.2, 1.0, cos(a))
	var wide: float = lerpf(0.098, 0.052, front)
	var rise: float = lerpf(lerpf(0.050, 0.030, smoothstep(0.2, -1.0, cos(a))), 0.128, front)
	var out: float = wide * sin(k * PI * 0.5)
	return Vector3(sin(a) * (BAND.x + out), BAND.y + rise * lerpf(k * k, k, front), cos(a) * (BAND.z + out))


## Wierzch: `r` od krawędzi (1) do środka (0).
static func _top(a: float, r: float) -> Vector3:
	var e: Vector3 = _flare(a, 1.0)
	var dome: float = 1.0 - pow(r, 3.2)
	return Vector3(e.x * r, lerpf(e.y, 0.236, smoothstep(0.0, 1.0, 1.0 - r * r)) + 0.014 * minf(dome * 3.0, 1.0), e.z * r)


static func _loop(st: SurfaceTool, f: Callable, r: float, color: Color) -> void:
	var path := PackedVector3Array()
	for i in Fedora.SIDES + 1:
		path.append(f.call(TAU * i / Fedora.SIDES))
	Specs.tube(st, path, r, r, color, 6)


## Daszek: opada do przodu, brzeg ma obszyty.
static func _visor(st: SurfaceTool) -> void:
	const N: int = 24
	const M: int = 5
	var edge := PackedVector3Array()
	var grid: Array = []
	for i in N + 1:
		var a: float = lerpf(-VISOR, VISOR, float(i) / N)
		var long: float = 0.128 * pow(cos(a / VISOR * PI * 0.5), 0.62)
		var row := PackedVector3Array()
		for k in M + 1:
			var f: float = float(k) / M
			var p: Vector3 = _side(a, 1.0, 0.012)
			row.append(p + Vector3(sin(a) * 0.55, 0, cos(a)).normalized() * long * f + Vector3.DOWN * (0.050 * f + 0.022 * f * f) * (long / 0.128))
		grid.append(row)
		edge.append(row[M])
	for side: float in [1.0, -1.0]:
		st.set_color(LEATHER if side > 0.0 else LEATHER.darkened(0.3))
		for i in N:
			for k in M:
				for v: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
					var g: Vector3 = (grid[mini(v[0] + 1, N)][v[1]] - grid[maxi(v[0] - 1, 0)][v[1]]).cross(grid[v[0]][mini(v[1] + 1, M)] - grid[v[0]][maxi(v[1] - 1, 0)])
					var n: Vector3 = g.normalized() if g.length() > 0.000001 else Vector3.UP
					n *= signf(n.y) * side if n.y != 0.0 else 1.0
					st.set_normal(n)
					st.add_vertex(grid[v[0]][v[1]] + Vector3.DOWN * (0.006 if side < 0.0 else 0.0))
	Specs.tube(st, edge, 0.0065, 0.0065, LEATHER.lightened(0.05), 6)


## Złota tarcza na froncie denka, z gwiazdą na granatowym polu.
static func _shield(st: SurfaceTool) -> void:
	var low: Vector3 = _flare(0.0, 0.12)
	var high: Vector3 = _flare(0.0, 0.95)
	var up: Vector3 = (high - low).normalized()
	var out: Vector3 = Vector3.RIGHT.cross(up).normalized()
	var at: Vector3 = _flare(0.0, 0.56) + out * 0.004
	var crest := PackedVector2Array()
	var half: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.34, 0.86), Vector2(0.62, 0.95), Vector2(0.86, 0.78), Vector2(0.80, 0.42), Vector2(0.84, -0.05), Vector2(0.70, -0.45), Vector2(0.40, -0.78), Vector2(0.0, -1.0)]
	for p: Vector2 in half:
		crest.append(p)
	for i in range(half.size() - 2, 0, -1):
		crest.append(Vector2(-half[i].x, half[i].y))
	_plate(st, crest, at, up, out, 0.066, 0.0, 0.016, GOLD)
	_plate(st, crest, at, up, out, 0.052, 0.016, 0.020, PALE)
	var disc := PackedVector2Array()
	for i in 20:
		disc.append(Vector2(sin(TAU * i / 20.0), cos(TAU * i / 20.0)))
	_plate(st, disc, at + up * 0.004, up, out, 0.030, 0.019, 0.0225, INK)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2(sin(PI * i / 5.0), cos(PI * i / 5.0)) * (1.0 if i % 2 == 0 else 0.45))
	_plate(st, star, at + up * 0.004, up, out, 0.026, 0.022, 0.026, PALE)


## Płytka o obrysie `line` (-1..1), od głębokości `z0` do `z1`, wygięta jak czapka.
static func _plate(st: SurfaceTool, line: PackedVector2Array, at: Vector3, up: Vector3, out: Vector3, size: float, z0: float, z1: float, color: Color) -> void:
	var place := func(p: Vector2, z: float) -> Vector3:
		var x: float = p.x * size
		return at + Vector3.RIGHT * x + up * p.y * size + out * (z - x * x * 1.9)
	var n: int = line.size()
	for i in n:
		var a: Vector2 = line[i]
		var b: Vector2 = line[(i + 1) % n]
		st.set_color(color)
		for v: Vector3 in [place.call(Vector2.ZERO, z1), place.call(a, z1), place.call(b, z1)]:
			st.set_normal(out)
			st.add_vertex(v)
		var side: Vector3 = (Vector3.RIGHT * (b.y - a.y) - up * (b.x - a.x)).normalized()
		if side.dot(Vector3.RIGHT * (a.x + b.x) + up * (a.y + b.y)) < 0.0:
			side = -side
		st.set_color(color.darkened(0.25))
		for v: Vector3 in [place.call(a, z0), place.call(b, z1), place.call(a, z1), place.call(a, z0), place.call(b, z0), place.call(b, z1)]:
			st.set_normal(side)
			st.add_vertex(v)
