class_name CityGrass
extends Node3D
## Trawa i kwiaty w 3D wokół kamery. Mapa zakrycia (co 0,5 m) powstaje przy budowie miasta: wszystko, co leży albo stoi
## na ziemi (WorldGenerator._merge_box, _box_collider), zasłania trawnik. Kępki sieją się po jednym module, gdy kamera
## podejdzie, po kilka na klatkę - miasto nie wczytuje się przez to dłużej, a daleka trawa nic nie kosztuje.

const CELL: float = 0.5
const SHADER: Shader = preload("res://shaders/grass_blades.gdshader")
const NOISE: Texture2D = preload("res://assets/models/decor/road_noise.png")
const PER_FRAME: int = 3
const OUTLINE: int = 225                   ## obrys domu z okapem i całe moduły (cover_module, WorldGenerator._put_building)
const RIM: int = 2                         ## tyle modułów trawy rośnie jeszcze za granicą mapy (CityEdge)
const FLOWERS: Array[Color] = [Color("fdfaf0"), Color("ffd84a"), Color("f58fb0"), Color("b79af2"), Color("ff8a5c")]

var gen: WorldGenerator
var _city := Rect2()
var _lo := Vector2.ZERO
var _w: int = 0
var _d: int = 0
var _cover := PackedByteArray()            ## 0 = trawa, inaczej wysokość tego, co zasłania [cm]
var _chunks: Dictionary = {}               ## moduł -> Node3D albo null (nic nie rośnie)
var _queue: Array[Vector2i] = []
var _at: Array[Vector2i] = []
var _mat: ShaderMaterial
var _tufts: Array[Mesh] = []
var _flower: Mesh
var _reach: int = 4
var _dense: float = 1.0


func setup(generator: WorldGenerator) -> void:
	gen = generator
	_city = gen._city_rect()
	var r: Rect2 = _city.grow(RIM * WorldGenerator.M)
	_lo = r.position
	_w = ceili(r.size.x / CELL)
	_d = ceili(r.size.y / CELL)
	_cover.resize(_w * _d)


# --- Co zasłania trawę ------------------------------------------------------------------------------------

## Bryła o środku `c` (wysokość nad ziemią) i osiach `b`: niska = nawierzchnia, zielona = trawnik, wysoka = stoi.
func cover_box(c: Vector3, b: Basis, size: Vector3, color: Color) -> void:
	var low: float = c.y - size.y * 0.5
	var top: float = c.y + size.y * 0.5
	if low > (2.6 if size.y > 1.6 and size.x > 2.0 and size.z > 2.0 else 0.35) or top < 0.0:   # dom na cokole też zasłania
		return
	var h: int = clampi(ceili(top * 100.0), 1, 255)
	var lawn: bool = is_grass(color) and size.y < 0.3
	var ax: Vector3 = b.x.normalized()
	var straight: bool = absf(ax.x) > 0.995 or absf(ax.z) > 0.995
	var edge: float = CELL * 0.5 if not lawn and top < 0.35 else 0.0      # nawierzchnia zakrywa też pola, na które wchodzi tylko brzegiem
	var hx: float = size.x * 0.5 + edge
	var hz: float = size.z * 0.5 + edge
	var ex: float = absf(ax.x) * hx + absf(ax.z) * hz
	var ez: float = absf(ax.z) * hx + absf(ax.x) * hz
	var x0: int = maxi(ceili((c.x - ex - _lo.x) / CELL - 0.5), 0)
	var x1: int = mini(floori((c.x + ex - _lo.x) / CELL - 0.5), _w - 1)
	var z0: int = maxi(ceili((c.z - ez - _lo.y) / CELL - 0.5), 0)
	var z1: int = mini(floori((c.z + ez - _lo.y) / CELL - 0.5), _d - 1)
	for z in range(z0, z1 + 1):
		var row: int = z * _w
		for x in range(x0, x1 + 1):
			if not straight:
				var o := Vector2(_lo.x + (x + 0.5) * CELL - c.x, _lo.y + (z + 0.5) * CELL - c.z)
				if absf(o.x * ax.x + o.y * ax.z) > hx or absf(o.y * ax.x - o.x * ax.z) > hz:
					continue
			if _cover[row + x] <= h:
				_cover[row + x] = 0 if lawn else h


static func is_grass(c: Color) -> bool:
	return c.a > 0.75 and c.g > c.r * 1.12 and c.g > c.b * 1.18 and c.g < 0.7


## Całe moduły bez trawy: jezdnie, Siedziba, domy ze zlecenia.
func cover_module(m: Vector2i) -> void:
	cover_box(gen._center(m) + Vector3(0, 1.0, 0), Basis.IDENTITY, Vector3(WorldGenerator.M, 2.5, WorldGenerator.M), Color.WHITE)


## Goła trawa w mieście (za granicą zawsze nie: tam zieleń sadzi CityEdge).
func grows(p: Vector2) -> bool:
	return _city.has_point(p) and _at_point(p) == 0


## Czy w tym miejscu stoi coś wyższego niż `h` metrów. Sam obrys domu się nie liczy: pod okapem jest wolne miejsce.
func taller(p: Vector2, h: float) -> bool:
	return _at_point(p) > int(h * 100.0) and _at_point(p) != OUTLINE


func _at_point(p: Vector2) -> int:
	var x: int = floori((p.x - _lo.x) / CELL)
	var z: int = floori((p.y - _lo.y) / CELL)
	return _cover[z * _w + x] if x >= 0 and z >= 0 and x < _w and z < _d else 255


# --- Kępki -------------------------------------------------------------------------------------------------

func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("noise_map", NOISE)
	var level: int = Settings.quality_level()
	_reach = [2, 3, 4, 4][clampi(level, 0, 3)]
	_dense = [0.45, 0.6, 0.85, 1.0][clampi(level, 0, 3)]
	_mat.set_shader_parameter("far", (_reach + 0.25) * WorldGenerator.M)
	for k in 3:
		_tufts.append(_tuft_mesh(k))
	_flower = _flower_mesh()
	if DisplayServer.get_name() == "headless":
		set_process(false)


func _process(_delta: float) -> void:
	var now: Array[Vector2i] = []               # pod każdą kamerą (na podzielonym ekranie są dwie)
	for cam: Camera3D in Couch.eyes():
		now.append(gen._module_at(cam.global_position))
	if now.is_empty():
		return
	if now != _at:
		_at = now
		for key: Vector2i in _chunks.keys():
			if now.all(func(m: Vector2i) -> bool: return maxi(absi(key.x - m.x), absi(key.y - m.y)) > _reach + 1):
				if _chunks[key] != null:
					(_chunks[key] as Node).queue_free()
				_chunks.erase(key)
		_queue.clear()
		for m: Vector2i in now:
			for dx in range(-_reach, _reach + 1):
				for dz in range(-_reach, _reach + 1):
					var q: Vector2i = m + Vector2i(dx, dz)
					if not _chunks.has(q) and not q in _queue and Vector2(dx, dz).length() < _reach + 0.8:
						_queue.append(q)
		var gap := func(q: Vector2i) -> int: return now.map(func(m: Vector2i) -> int: return (q - m).length_squared()).min()
		_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return gap.call(a) < gap.call(b))
	for k in mini(PER_FRAME, _queue.size()):
		var q: Vector2i = _queue.pop_front()
		_chunks[q] = _sow(q)


## Od razu wszystko wokół kamery (zdjęcia).
func fill_now() -> void:
	_process(0.0)
	while not _queue.is_empty():
		_process(0.0)


func _sow(m: Vector2i) -> Node3D:
	var c: Vector2 = gen._center2(m)
	var type: int = gen._type.get(m, WorldGenerator.EMPTY)
	if type == WorldGenerator.ROAD and not gen.curves.at.has(m):   # przy łukach obok chodnika jest trawnik (CityPaths)
		return null
	var outside: bool = not _city.has_point(c)
	var wild: bool = outside or type in [WorldGenerator.SLOPE, WorldGenerator.CORNER, WorldGenerator.RIVER, WorldGenerator.PASSAGE, WorldGenerator.BOUNDARY]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(m) + gen.seed_value
	var blades: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var petals := PackedFloat32Array()
	var side: int = roundi(15.0 * sqrt(_dense))
	var step: float = WorldGenerator.M / side
	for i in side:
		for j in side:
			var p := c + Vector2((i + rng.randf()) * step, (j + rng.randf()) * step) - Vector2.ONE * WorldGenerator.M * 0.5
			var roll: float = rng.randf()
			var turn: float = rng.randf() * TAU
			if _at_point(p) != 0:
				continue
			var y: float = gen.edge_y(p) if outside else gen.terrain.height(p) - CityTerrain.SINK
			if y < CityRiver.WATER + 0.34 or (outside and not gen.edge_green(p)):
				continue
			var patch: float = sin(p.x * 0.41 + 1.3) * cos(p.y * 0.37) + 0.5 * sin(p.x * 0.13 - p.y * 0.17)   # łany i łysinki
			var s: float = (rng.randf_range(0.75, 1.35) + 0.25 * patch) * (1.25 if wild else 0.72)
			_push(blades[int(roll * 2.99)], p, y, turn, s, Color.BLACK)
			if patch > 0.55 and roll < 0.42 or roll < 0.02:
				_push(petals, p + Vector2(0.12, 0.05), y, turn, rng.randf_range(0.75, 1.2) * (1.15 if wild else 0.8), FLOWERS[int(fposmod(patch * 3.0 + roll * 1.4 + m.x, FLOWERS.size()))])
	var node: Node3D = null
	for k in 4:
		var buf: PackedFloat32Array = petals if k == 3 else blades[k]
		if buf.is_empty():
			continue
		if node == null:
			node = Node3D.new()
			add_child(node)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _flower if k == 3 else _tufts[k]
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	return node


static func _push(buf: PackedFloat32Array, p: Vector2, y: float, turn: float, s: float, color: Color) -> void:
	var cs: float = cos(turn) * s
	var sn: float = sin(turn) * s
	buf.append_array([cs, 0.0, sn, p.x, 0.0, s, 0.0, y, -sn, 0.0, cs, p.y, color.r, color.g, color.b, 1.0])


## Kępka: wygięte, zwężające się źdźbła rozchylone na boki.
func _tuft_mesh(kind: int) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 13:
		var a: float = TAU * k / 13.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var root: Vector3 = out * rng.randf_range(0.02, 0.24)
		var h: float = rng.randf_range(0.13, 0.27) * [1.0, 1.25, 0.8][kind]
		var lean: float = rng.randf_range(0.03, 0.13)
		var wide: float = rng.randf_range(0.011, 0.019)
		var mid: Vector3 = root + Vector3.UP * h * 0.55 + out * lean * 0.35
		var tip: Vector3 = root + Vector3.UP * h + out * lean
		var n: Vector3 = (out + Vector3.UP * 0.8).normalized()
		for v: Array in [[root - side * wide, 0.0], [root + side * wide, 0.0], [mid + side * wide * 0.75, 0.55], [root - side * wide, 0.0], [mid + side * wide * 0.75, 0.55],
				[mid - side * wide * 0.75, 0.55], [mid - side * wide * 0.75, 0.55], [mid + side * wide * 0.75, 0.55], [tip, 1.0]]:
			st.set_color(Color(v[1], 0, 0))
			st.set_normal(n)
			st.add_vertex(v[0])
	return st.commit()


## Trzy kwiatki na łodyżkach: pięć płatków i środek.
func _flower_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[Vector3(0, 0, 0), 0.24], [Vector3(0.13, 0, 0.07), 0.17], [Vector3(-0.08, 0, 0.12), 0.20]]:
		var root: Vector3 = q[0]
		var head: Vector3 = root + Vector3(0.02, q[1], 0.01)
		st.set_normal(Vector3.UP)
		for v: Array in [[root - Vector3(0.006, 0, 0), 0.0], [root + Vector3(0.006, 0, 0), 0.0], [head, 0.8]]:
			st.set_color(Color(v[1], 0, 0))
			st.add_vertex(v[0])
		for k in 5:
			var a: float = TAU * k / 5.0
			var c: Color = Color(1.0, 1, 0)
			st.set_color(c)
			st.add_vertex(head)
			st.set_color(c)
			st.add_vertex(head + Vector3(cos(a - 0.52) * 0.042, 0.008, sin(a - 0.52) * 0.042))
			st.set_color(c)
			st.add_vertex(head + Vector3(cos(a + 0.52) * 0.042, 0.008, sin(a + 0.52) * 0.042))
	return st.commit()
