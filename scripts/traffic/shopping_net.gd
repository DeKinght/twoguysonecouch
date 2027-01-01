class_name ShoppingNet
extends CarrierBag
## Siatka na zakupy moherowej sąsiadki ("bag": "net" w Pedestrian.VARIANTS): pleciony worek, przez który widać kapustę, chleb, mleko i pora.
## Zachowuje się jak reklamówka (buja się, stoi obok, gdy gada rękami, i można nią przyłożyć), a po przewróceniu sypią się z niej owoce.

const NET := Vector3(0.19, 0.215, 0.24)
const CORDS: float = 0.085                ## [m] od dłoni do otworu
const STRINGS: Array[Color] = [Color("8f2f46"), Color("2d4a6b"), Color("c9b88f"), Color("3c6b4a"), Color("b5602c")]
const FRUIT: Array[Color] = [Color("b3322c"), Color("d98a2b"), Color("a3813f"), Color("7f9f3c")]
const LOOPS: int = 13                     ## oczek dookoła
## Kształt worka od otworu do dna: [ile w dół 0..1, pół grubości, pół szerokości].
const SHAPE: Array = [[0.0, 0.040, 0.078], [0.13, 0.058, 0.096], [0.26, 0.073, 0.108], [0.40, 0.084, 0.116], [0.54, 0.090, 0.120], [0.68, 0.090, 0.119],
		[0.81, 0.080, 0.108], [0.92, 0.056, 0.080], [1.0, 0.018, 0.028]]


static func attach(to: Pedestrian) -> ShoppingNet:
	var c := ShoppingNet.new()
	c.box = NET
	c.grip = CORDS
	c._hang(to, _net_mesh(hash(to.id * 17 + 3) % STRINGS.size()))
	return c


func _loose() -> Array:
	var ball := SphereShape3D.new()
	ball.radius = 0.033 * ped.size
	return [_fruit_mesh(randi() % FRUIT.size()), ball]


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _net_mesh(paint: int) -> ArrayMesh:
	var id: String = "net%d" % paint
	if _meshes.has(id):
		return _meshes[id]
	var cord: Color = STRINGS[paint]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Oczka: każdy węzeł łączy się z dwoma w następnym rzędzie.
	for r in SHAPE.size() - 1:
		for k in LOOPS:
			for side in 2:
				_strand(st, _knot(r, k), _knot(r + 1, k + side - r % 2), cord if (k + side) % 2 == 0 else cord.darkened(0.12))
	# Otwór ściągnięty grubszym sznurkiem i dwa ucha zebrane w dłoni.
	var rim: Array[Vector3] = []
	for k in LOOPS * 2 + 1:
		rim.append(_at(SHAPE[0], TAU * k / (LOOPS * 2.0)))
	_rope(st, rim, 0.0042, cord.darkened(0.1))
	for s: float in [-1.0, 1.0]:
		_rope(st, [Vector3(0.036 * s, -CORDS, -0.046), Vector3(0.029 * s, -CORDS * 0.60, -0.040), Vector3(0.014 * s, -CORDS * 0.2, -0.032), Vector3(0.006 * s, 0.010, -0.022),
				Vector3(0.006 * s, 0.013, 0.0), Vector3(0.006 * s, 0.010, 0.022), Vector3(0.014 * s, -CORDS * 0.2, 0.032), Vector3(0.029 * s, -CORDS * 0.60, 0.040),
				Vector3(0.036 * s, -CORDS, 0.046)], 0.0062, cord)
	# Zakupy: kapusta, bochenek, mleko w butelce, por i coś na kompot.
	var leaf := Color("8fb06a")
	_lathe(st, Vector3(0.004, -CORDS - 0.198, -0.040), Vector3(0.12, 1, -0.1), [[0.0, 0.0, leaf.darkened(0.1)], [0.006, 0.030, leaf.darkened(0.12)], [0.028, 0.056, leaf],
			[0.058, 0.065, leaf.lightened(0.1)], [0.088, 0.056, leaf.lightened(0.2)], [0.108, 0.032, leaf.lightened(0.3)], [0.116, 0.0, leaf]])
	var crust := Color("a8652f")
	_lathe(st, Vector3(0.016, -CORDS - 0.170, 0.066), Vector3(-0.05, 1, 0.12), [[0.0, 0.0, crust], [0.008, 0.024, crust], [0.040, 0.036, crust.lightened(0.12)], [0.066, 0.037, crust],
			[0.096, 0.037, crust.lightened(0.12)], [0.122, 0.036, crust], [0.156, 0.036, crust.lightened(0.12)], [0.190, 0.022, crust], [0.198, 0.0, crust]])
	var milk := Color("eeece4")
	_lathe(st, Vector3(-0.034, -CORDS - 0.176, 0.022), Vector3(-0.06, 1, -0.02), [[0.0, 0.0, milk], [0.002, 0.026, milk], [0.088, 0.026, milk], [0.120, 0.013, milk], [0.150, 0.013, Color("4f7fb0")],
			[0.160, 0.013, Color("4f7fb0")], [0.161, 0.0, Color("4f7fb0")]])
	var stalk := Color("dfe3c4")
	var green := Color("4d7a3c")
	_lathe(st, Vector3(-0.012, -CORDS - 0.110, -0.022), Vector3(-0.1, 1, -0.62), [[0.0, 0.0, stalk], [0.004, 0.013, stalk], [0.080, 0.012, stalk.lerp(green, 0.35)], [0.125, 0.015, green.lightened(0.15)],
			[0.185, 0.022, green], [0.235, 0.014, green.darkened(0.1)], [0.262, 0.0, green]])
	for f: Array in [[Vector3(0.046, -CORDS - 0.150, 0.014), 0], [Vector3(-0.030, -CORDS - 0.185, 0.062), 1], [Vector3(0.040, -CORDS - 0.095, 0.006), 2]]:
		_lathe(st, f[0], Vector3(0.1, 1, 0.1), _fruit_rows(FRUIT[(paint + int(f[1])) % FRUIT.size()], 0.027))
	st.generate_normals()
	st.index()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _matte())
	_meshes[id] = mesh
	return mesh


static func _at(row: Array, a: float) -> Vector3:
	var c: float = cos(a)
	var s: float = sin(a)
	return Vector3(signf(c) * pow(absf(c), 0.8) * float(row[1]), -CORDS - float(row[0]) * NET.y, signf(s) * pow(absf(s), 0.8) * float(row[2]))


static func _knot(r: int, k: int) -> Vector3:
	return _at(SHAPE[r], TAU * (k + 0.5 * (r % 2)) / LOOPS)


## Płaski sznurek między węzłami, przodem na zewnątrz.
static func _strand(st: SurfaceTool, a: Vector3, b: Vector3, color: Color) -> void:
	var out := Vector3(a.x + b.x, 0.0, a.z + b.z).normalized()
	var w: Vector3 = (b - a).cross(out).normalized() * 0.0024
	_quad(st, a - w, b - w, b + w, a + w, color)


## Okrągły sznur po podanej drodze.
static func _rope(st: SurfaceTool, path: Array, r: float, color: Color) -> void:
	var rings: Array = []
	for i in path.size():
		var along: Vector3 = (Vector3(path[mini(i + 1, path.size() - 1)]) - Vector3(path[maxi(i - 1, 0)])).normalized()
		var u: Vector3 = along.cross(Vector3(1, 0, 0) if absf(along.x) < 0.8 else Vector3(0, 1, 0)).normalized()
		var v: Vector3 = along.cross(u)
		var ring: Array[Vector3] = []
		for k in 5:
			ring.append(Vector3(path[i]) + (u * cos(TAU * k / 5.0) + v * sin(TAU * k / 5.0)) * r)
		rings.append(ring)
	for i in rings.size() - 1:
		for k in 5:
			_quad(st, rings[i][k], rings[i][(k + 1) % 5], rings[i + 1][(k + 1) % 5], rings[i + 1][k], color)


static func _fruit_mesh(color: int) -> ArrayMesh:
	var id: String = "fruit%d" % color
	if not _meshes.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lathe(st, Vector3(0, -0.032, 0), Vector3.UP, _fruit_rows(FRUIT[color], 0.033))
		st.generate_normals()
		st.index()
		var mesh: ArrayMesh = st.commit()
		mesh.surface_set_material(0, _matte())
		_meshes[id] = mesh
	return _meshes[id]


static func _fruit_rows(c: Color, r: float) -> Array:
	return [[0.0, 0.0, c], [r * 0.10, r * 0.50, c.darkened(0.08)], [r * 0.50, r * 0.88, c], [r, r, c.lightened(0.06)], [r * 1.5, r * 0.90, c.lightened(0.1)], [r * 1.85, r * 0.50, c],
			[r * 1.78, r * 0.12, Color("4a3424")], [r * 2.1, r * 0.06, Color("4a3424")], [r * 2.12, 0.0, Color("4a3424")]]


static func _matte() -> StandardMaterial3D:
	if not _meshes.has("matte"):
		var m := _plastic().duplicate() as StandardMaterial3D
		m.roughness = 0.8
		_meshes["matte"] = m
	return _meshes["matte"]
