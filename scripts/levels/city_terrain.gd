class_name CityTerrain
extends RefCounted
## Wzniesienia miasta. Generator planuje wszystko na płasko, a wspólne funkcje stawiania (WorldGenerator._add,
## _box_collider...) podnoszą rzeczy o `height` w ich miejscu.
##
## Skrzyżowania dostają poziomy co LEVEL metrów (wzgórza z szumu); ulica między różnymi poziomami to podjazd,
## a moduły, przy których teren się zmienia, to skarpy (SLOPE) - bez budynków, z zielenią i schodami.
## Skraj miasta, Siedziba, łuki i skrzyżowania są zawsze płaskie; działki stoją tylko na płaskich modułach.
## Wysokości trzyma siatka co CELL metrów (liniowo na trójkątach - tak samo rysowana i z tą samą kolizją).

const M: float = WorldGenerator.M
const PER: int = 3                    ## oczek siatki na bok modułu
const CELL: float = M / PER
const FINE: float = CELL * 0.5         ## oczko siatki w korycie rzeki
const LEVEL: float = 4.0              ## różnica wysokości sąsiednich poziomów [m]
const TOP_LEVEL: int = 4
const EASE: float = 0.28              ## taka część podjazdu na początku i na końcu wygładza przejście
const RAMP_MODULES: int = 3           ## podjazd ma co najmniej tyle modułów
const TERRACE_UP: float = 0.35        ## taras domu tyle nad środkiem swojego odcinka podjazdu
const SINK: float = 0.012             ## ziemia tyle pod nawierzchniami (bez migotania)
const RIM: float = 0.08               ## tyle utwardzone spod łuku wchodzi pod płyty sąsiada

var gen: WorldGenerator
var levels: Dictionary = {}           ## węzeł (i, j) -> poziom
var _bed: Dictionary = {}             ## wierzchołek siatki FINE w korycie -> wysokość
var ramps: Array = []                 ## [{mods, axis (kierunek), from, to}]
var ramp_of: Dictionary = {}          ## moduł podjazdu -> numer
var terrace: Dictionary = {}          ## moduł przy podjeździe, na którym stanie dom -> wysokość tarasu
var terrace_front: Dictionary = {}    ## moduł tarasu -> kierunek frontu
var _flat: Dictionary = {}            ## moduł płaski -> wysokość
var _h := PackedFloat32Array()
var _fixed := PackedByteArray()
var _nx: int = 0
var _nz: int = 0
var _lo := Vector2.ZERO               ## narożnik siatki (XZ)


func _init(generator: WorldGenerator) -> void:
	gen = generator


# --- Wysokość ------------------------------------------------------------------------------------------

func height(p: Vector2) -> float:
	if gen.river != null and not _bed.is_empty():
		var m := Vector2i(roundi((p.x - WorldGenerator.ORIGIN.x) / M), roundi((p.y - WorldGenerator.ORIGIN.y) / M))
		if gen.river.deep.has(m):
			return _river_height(p)
	var q: Vector2 = (p - _lo) / CELL
	var x: int = floori(q.x)
	var z: int = floori(q.y)
	if x < 0 or z < 0 or x >= _nx - 1 or z >= _nz - 1:
		return 0.0
	var fx: float = q.x - x
	var fz: float = q.y - z
	var a: float = _h[z * _nx + x]
	var b: float = _h[z * _nx + x + 1]
	var c: float = _h[(z + 1) * _nx + x]
	var d: float = _h[(z + 1) * _nx + x + 1]
	if fx + fz <= 1.0:   # ten sam podział oczka na trójkąty co w siatce i kolizji
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


## Koryto ma gęstszą siatkę (oczko FINE).
func _river_height(p: Vector2) -> float:
	var q: Vector2 = (p - _lo) / FINE
	var v := Vector2i(floori(q.x), floori(q.y))
	var f: Vector2 = q - Vector2(v)
	var a: float = _bed.get(v, 0.0)
	var b: float = _bed.get(v + Vector2i(1, 0), 0.0)
	var c: float = _bed.get(v + Vector2i(0, 1), 0.0)
	var d: float = _bed.get(v + Vector2i(1, 1), 0.0)
	if f.x + f.y <= 1.0:
		return a + (b - a) * f.x + (c - a) * f.y
	return d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y)


## Spadek terenu: o ile rośnie wysokość na metr w stronę X i Z.
func gradient(p: Vector2) -> Vector2:
	const E: float = 0.4
	if gen.river != null and gen.river.on_deck(Vector3(p.x, 0, p.y)):
		return gen.river.deck_gradient(p)
	return Vector2(height(p + Vector2(E, 0)) - height(p - Vector2(E, 0)), height(p + Vector2(0, E)) - height(p - Vector2(0, E))) / (2.0 * E)


func is_flat(m: Vector2i) -> bool:
	return _flat.has(m)


## Płaski teren między dwoma modułami na tej samej wysokości?
func same_level(a: Vector2i, b: Vector2i) -> bool:
	return _flat.has(a) and _flat.has(b) and is_equal_approx(_flat[a], _flat[b])


# --- Plan ------------------------------------------------------------------------------------------------

func plan() -> void:
	_lo = gen._center2(Vector2i(gen._amin, gen._bmin)) - Vector2(M, M) * 0.5
	_nx = (gen._amax - gen._amin + 1) * PER + 1
	_nz = (gen._bmax - gen._bmin + 1) * PER + 1
	_h.resize(_nx * _nz)
	_fixed.resize(_nx * _nz)
	_make_levels()
	_level_roads()
	_level_blocks()
	_relax()


func _make_levels() -> void:
	var ni: int = gen._xl.size()
	var nj: int = gen._zl.size()
	var hq := Vector2i(gen._xl.find(0), gen._zl.find(0))
	# Dwa - cztery wzgórza daleko od Siedziby + szum, żeby zbocza nie były okrągłe.
	var hills: Array = []
	for k in gen._rng.randi_range(3, 4):
		var p := Vector2(gen._rng.randf_range(2.0, ni - 3.0), gen._rng.randf_range(2.0, nj - 3.0))
		hills.append([p, gen._rng.randf_range(2.4, 4.6), gen._rng.randf_range(1.6, 2.8)])
	var noise := FastNoiseLite.new()
	noise.seed = gen._rng.randi()
	noise.frequency = 0.21
	for i in ni:
		for j in nj:
			var n := Vector2i(i, j)
			var v: float = noise.get_noise_2d(i, j) * 1.3
			for h: Array in hills:
				v += float(h[1]) * exp(-pow(Vector2(n).distance_to(h[0]) / float(h[2]), 2.0))
			levels[n] = clampi(roundi(v), 0, TOP_LEVEL)
			if (gen.river != null and gen.river.touches(n)) or i == 0 or j == 0 or i == ni - 1 or j == nj - 1 or (n - hq).clamp(Vector2i.ZERO, Vector2i.ONE) == n - hq:
				levels[n] = 0
	# Sąsiednie skrzyżowania różnią się najwyżej o poziom, a za krótkie i wygięte ulice są płaskie.
	var changed: bool = true
	while changed:
		changed = false
		for i in ni:
			for j in nj:
				var n := Vector2i(i, j)
				for d: int in [WorldGenerator.E, WorldGenerator.S]:
					var o: Vector2i = n + WorldGenerator.DIRS[d]
					if not levels.has(o):
						continue
					var road: bool = (gen._h if d == WorldGenerator.E else gen._v).has(n)
					var step: int = 1
					if road and (gen.curves.edge_bent(n, d) or gen.curves.free_modules(n, d) < RAMP_MODULES):
						step = 0
					if absi(int(levels[n]) - int(levels[o])) > step:
						var hi: Vector2i = n if int(levels[n]) > int(levels[o]) else o
						levels[hi] = mini(int(levels[n]), int(levels[o])) + step
						changed = true
				# Przekątna kwartału też najwyżej o poziom - inaczej w głębi byłby klif.
				for o: Vector2i in [n + Vector2i(1, 1), n + Vector2i(-1, 1)]:
					if levels.has(o) and absi(int(levels[n]) - int(levels[o])) > 1:
						var hi: Vector2i = n if int(levels[n]) > int(levels[o]) else o
						levels[hi] = mini(int(levels[n]), int(levels[o])) + 1
						changed = true


func _level_roads() -> void:
	for n: Vector2i in levels:
		var y: float = int(levels[n]) * LEVEL
		var c := Vector2i(gen._xl[n.x], gen._zl[n.y])
		if gen._type.get(c, WorldGenerator.EMPTY) == WorldGenerator.ROAD:
			_set_flat(c, y)
		for d: int in [WorldGenerator.E, WorldGenerator.S]:
			var o: Vector2i = n + WorldGenerator.DIRS[d]
			if not (gen._h if d == WorldGenerator.E else gen._v).has(n):
				continue
			var y1: float = int(levels[o]) * LEVEL
			var back: int = SuburbBuilder.opposite(d)
			var end := Vector2i(gen._xl[o.x], gen._zl[o.y])
			var step: Vector2i = WorldGenerator.DIRS[d]
			var plain: Array[Vector2i] = []
			var m: Vector2i = c + step
			while m != end:
				if gen._type.get(m, WorldGenerator.EMPTY) == WorldGenerator.ROAD:
					if gen.curves.at.has(m):
						_set_flat(m, y if plain.is_empty() else y1)
					else:
						plain.append(m)
				m += step
			if y == y1 or plain.is_empty():
				for q: Vector2i in plain:
					_set_flat(q, y)
				continue
			for k in plain.size():
				ramp_of[plain[k]] = ramps.size()
			ramps.append({"mods": plain, "d": d, "from": y, "to": y1})
			_ramp_vertices(plain, d, y, y1)
			assert(back > 0)
	# Łuki (także moduły poza liniami ulic): cały łuk na jednej wysokości.
	for c: Dictionary in gen.curves.curves:
		var y: float = 0.0
		for m: Vector2i in c["mods"]:
			if _flat.has(m):
				y = _flat[m]
				break
		for m: Vector2i in c["mods"]:
			_set_flat(m, y)
	if gen.river != null:
		for span: Array in gen.river.spans:
			_open_bridge(span[0], span[1])
	for m: Vector2i in gen._road_mask:   # środek esa (przesunięty rząd)
		if not _flat.has(m) and not ramp_of.has(m):
			_set_flat(m, _near_road_height(m))


## Most: jezdnia jest wygiętą płytą, a pod nią zostaje koryto.
func _open_bridge(mods: Array[Vector2i], d: int) -> void:
	for m: Vector2i in mods:
		_flat.erase(m)
		ramp_of[m] = ramps.size()
		var o: Vector2i = _corner_vertex(m)
		for u in PER + 1:
			for v in PER + 1:
				var q: Vector2i = o + Vector2i(u, v)
				_fix(q, gen.river.bed(_lo + Vector2(q) * CELL))
	ramps.append({"mods": mods, "d": d, "from": 0.0, "to": 0.0, "bridge": true})


func _near_road_height(m: Vector2i) -> float:
	for r in range(1, 12):
		for d: int in WorldGenerator.DIRS:
			var q: Vector2i = m + WorldGenerator.DIRS[d] * r
			if gen._road_mask.has(q) and _flat.has(q):
				return _flat[q]
	return 0.0


static func ramp_profile(t: float) -> float:
	var k: float = 1.0 / (1.0 - EASE)
	if t < EASE:
		return k * t * t / (2.0 * EASE)
	if t > 1.0 - EASE:
		return 1.0 - k * (1.0 - t) * (1.0 - t) / (2.0 * EASE)
	return k * (t - EASE * 0.5)


func _ramp_vertices(mods: Array[Vector2i], d: int, y0: float, y1: float) -> void:
	var n: int = mods.size() * PER
	for i in mods.size():
		var o: Vector2i = _corner_vertex(mods[i])
		for u in PER + 1:
			var y: float = lerpf(y0, y1, ramp_profile(float(i * PER + u) / n))
			for v in PER + 1:
				_fix(o + (Vector2i(u, v) if d == WorldGenerator.E else Vector2i(v, u)), y)


func _corner_vertex(m: Vector2i) -> Vector2i:
	return (m - Vector2i(gen._amin, gen._bmin)) * PER


func _fix(v: Vector2i, y: float) -> void:
	var k: int = v.y * _nx + v.x
	_h[k] = y
	_fixed[k] = 1


func _set_flat(m: Vector2i, y: float) -> void:
	_flat[m] = y
	var o: Vector2i = _corner_vertex(m)
	for u in PER + 1:
		for v in PER + 1:
			_fix(o + Vector2i(u, v), y)


## Czy moduł da się wyrównać do `y` (żaden jego wierzchołek nie ma już innej wysokości).
func _fits(m: Vector2i, y: float) -> bool:
	var o: Vector2i = _corner_vertex(m)
	for u in PER + 1:
		for v in PER + 1:
			var k: int = (o.y + v) * _nx + o.x + u
			if _fixed[k] == 1 and absf(_h[k] - y) > 0.01:
				return false
	return true


## Koryto rzeki; wierzchołki przy ulicach i mostach są już ustalone na zero.
func _dig_river() -> void:
	for m: Vector2i in gen.river.deep:
		var f: Vector2i = _corner_vertex(m) * 2
		for u in PER * 2 + 1:
			for v in PER * 2 + 1:
				_bed[f + Vector2i(u, v)] = gen.river.bed(_lo + Vector2(f + Vector2i(u, v)) * FINE)
	for m: Vector2i in gen.river.mods:
		var o: Vector2i = _corner_vertex(m)
		for u in PER + 1:
			for v in PER + 1:
				var q: Vector2i = o + Vector2i(u, v)
				if _fixed[q.y * _nx + q.x] == 0:
					_fix(q, gen.river.bed(_lo + Vector2(q) * CELL))


func _level_blocks() -> void:
	if gen.river != null:
		_dig_river()
	for a in range(gen._amin, gen._amax + 1):
		for b in range(gen._bmin, gen._bmax + 1):
			var m := Vector2i(a, b)
			var t: int = gen._type.get(m, WorldGenerator.EMPTY)
			if t == WorldGenerator.HQ or t == WorldGenerator.BOUNDARY:
				_set_flat(m, 0.0)
	# Kwartały (spójne grupy modułów bez ulic) otoczone ulicami na jednej wysokości są całe płaskie.
	var seen: Dictionary = {}
	var mixed: Array[Vector2i] = []   ## moduły kwartałów, w których teren się zmienia
	var keys: Array = gen._type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if seen.has(m) or not _is_block(m):
			continue
		var group: Array[Vector2i] = [m]
		var heights: Dictionary = {}
		seen[m] = true
		var i: int = 0
		while i < group.size():
			for d: int in WorldGenerator.DIRS:
				var q: Vector2i = group[i] + WorldGenerator.DIRS[d]
				if _is_block(q):
					if not seen.has(q):
						seen[q] = true
						group.append(q)
				elif ramp_of.has(q):
					heights[-1.0] = true
				elif _flat.has(q):
					heights[_flat[q]] = true
			i += 1
		if heights.size() == 1 and not heights.has(-1.0):
			for q: Vector2i in group:
				_set_flat(q, heights.keys()[0])
			continue
		group.sort()
		for q: Vector2i in group:   # front przy płaskiej ulicy: działka na jej wysokości
			var y: float = INF
			var ok: bool = true
			for d: int in WorldGenerator.DIRS:
				var r: Vector2i = q + WorldGenerator.DIRS[d]
				if ramp_of.has(r):
					ok = false
				elif gen._road_mask.has(r) and _flat.has(r):
					ok = ok and (y == INF or y == float(_flat[r]))
					y = _flat[r]
			if ok and y != INF and _fits(q, y):
				_set_flat(q, y)
		_widen_flats(group)
		mixed.append_array(group)
	gen.passages.plan()
	mixed = mixed.filter(func(q: Vector2i) -> bool: return not _flat.has(q) and not gen.passages.at.has(q))
	for q: Vector2i in mixed:   # skarpa przy ulicy zaczyna się półką na chodnik
		_shelf(q)
	for q: Vector2i in mixed:
		_terrace(q)


## W głębi kwartału teren wyrównuje się do bliższej ulicy - skarpa zostaje tylko tam, gdzie poziomy się stykają.
func _widen_flats(group: Array[Vector2i]) -> void:
	var add: Array = []
	for q: Vector2i in group:
		if _flat.has(q):
			continue
		var near: Dictionary = {}   ## poziom (albo -1 = podjazd) -> odległość w modułach
		for dx in range(-4, 5):
			for dz in range(-4, 5):
				var r: Vector2i = q + Vector2i(dx, dz)
				var y: float = -1.0
				if _flat.has(r) and (gen._road_mask.has(r) or r in group):
					y = _flat[r]
				elif not ramp_of.has(r):
					continue
				near[y] = mini(int(near.get(y, 99)), maxi(absi(dx), absi(dz)))
		var best: float = INF
		var first: int = 99
		var second: int = 99
		for y: float in near:
			var d: int = near[y]
			if d < first:
				second = first
				first = d
				best = y
			elif d < second:
				second = d
		if best >= 0.0 and first <= second - 2:
			add.append([q, best])
	for a: Array in add:
		if _fits(a[0], a[1]):
			_set_flat(a[0], a[1])


## Taras: działka przy ulicy na zboczu. Środek wyrównany, dom stoi na fundamencie frontem do płaskiej ulicy,
## a gdy takiej nie ma - do podjazdu.
func _terrace(m: Vector2i) -> void:
	var road: int = 0
	var sides: Array[int] = []
	for d: int in WorldGenerator.DIRS:
		var r: Vector2i = m + WorldGenerator.DIRS[d]
		if gen._road_mask.has(r):
			sides.append(d)
			if road == 0 or (_flat.has(r) and not gen.curves.at.has(r)):
				road = d
	if road == 0 or gen._type.get(m) == WorldGenerator.CORNER:
		return
	var o: Vector2i = _corner_vertex(m)
	var front: Vector2 = gen._center2(m) + Vector2(WorldGenerator.DIRS[road]) * M * 0.5
	var y: float = height(front) + (0.12 if _flat.has(m + WorldGenerator.DIRS[road]) else TERRACE_UP)
	var pads: int = 0
	for u in PER + 1:
		for v in PER + 1:
			var near: bool = (WorldGenerator.N in sides and v < 2) or (WorldGenerator.S in sides and v > PER - 2) \
					or (WorldGenerator.W in sides and u < 2) or (WorldGenerator.E in sides and u > PER - 2)
			# Boczne krawędzie działki zostają wolne - sąsiedni taras ma inną wysokość.
			var edge: bool = (u == 0 or u == PER) if road in [WorldGenerator.N, WorldGenerator.S] else (v == 0 or v == PER)
			var k: int = (o.y + v) * _nx + o.x + u
			if not near and not edge and _fixed[k] == 0:
				_fix(o + Vector2i(u, v), y)
				pads += 1
	if pads >= 2 or sides.size() > 1:
		terrace[m] = y
		terrace_front[m] = road


## Równia pochyła na modułach `mods` (kolejno w kierunku `d`) od wysokości y0 do y1. Fałsz, gdy coś już tam stoi inaczej.
func slope_between(mods: Array, d: int, y0: float, y1: float) -> bool:
	var set_to: Dictionary = {}
	var n: int = mods.size() * PER
	for i in mods.size():
		var o: Vector2i = _corner_vertex(mods[i])
		for u in PER + 1:
			for v in PER + 1:
				var p: Vector2i = o + (Vector2i(u, v) if d == WorldGenerator.E else Vector2i(v, u))
				var y: float = lerpf(y0, y1, float(i * PER + u) / n)
				var k: int = p.y * _nx + p.x
				if _fixed[k] == 1 and absf(_h[k] - y) > 0.02:
					return false
				set_to[p] = y
	for p: Vector2i in set_to:
		_fix(p, set_to[p])
	return true


func _is_block(m: Vector2i) -> bool:
	return gen._type.get(m, WorldGenerator.EMPTY) in [WorldGenerator.BUILDING, WorldGenerator.PARK, WorldGenerator.CORNER]


func _shelf(m: Vector2i) -> void:
	var o: Vector2i = _corner_vertex(m)
	for d: int in WorldGenerator.DIRS:
		if not gen._road_mask.has(m + WorldGenerator.DIRS[d]):
			continue
		for u in PER + 1:
			var road: Vector2i
			var next: Vector2i
			match d:
				WorldGenerator.N: road = Vector2i(u, 0); next = Vector2i(u, 1)
				WorldGenerator.S: road = Vector2i(u, PER); next = Vector2i(u, PER - 1)
				WorldGenerator.W: road = Vector2i(0, u); next = Vector2i(1, u)
				_: road = Vector2i(PER, u); next = Vector2i(PER - 1, u)
			var k: int = (o.y + next.y) * _nx + o.x + next.x
			if _fixed[k] == 0:
				_fix(o + next, _h[(o.y + road.y) * _nx + o.x + road.x])


## Wolne wierzchołki: naciągnięta powierzchnia między ustalonymi.
func _relax() -> void:
	var free := PackedInt32Array()
	for z in range(1, _nz - 1):
		for x in range(1, _nx - 1):
			if _fixed[z * _nx + x] == 0:
				free.append(z * _nx + x)
	for pass_ in 90:
		for k: int in free:
			_h[k] = (_h[k - 1] + _h[k + 1] + _h[k - _nx] + _h[k + _nx]) * 0.25


# --- Budowa ------------------------------------------------------------------------------------------------

func build() -> void:
	_build_mesh()
	_build_collision()
	for r: Dictionary in ramps:
		_build_ramp_road(r)


func _build_ramp_road(r: Dictionary) -> void:
	var mods: Array = r["mods"]
	var dir := Vector2(WorldGenerator.DIRS[r["d"]])
	var a: Vector2 = gen._center2(mods[0]) - dir * M * 0.5
	gen.curves.sweep(func(s: float) -> Array: return [a + dir * s, dir], mods.size() * M)


func _build_mesh() -> void:
	const CHUNK: int = 8
	for ca in range(gen._amin, gen._amax + 1, CHUNK):
		for cb in range(gen._bmin, gen._bmax + 1, CHUNK):
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var cols := PackedColorArray()
			for a in range(ca, mini(ca + CHUNK, gen._amax + 1)):
				for b in range(cb, mini(cb + CHUNK, gen._bmax + 1)):
					_module_mesh(Vector2i(a, b), verts, norms, cols)
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_COLOR] = cols
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, _material())
			var node := MeshInstance3D.new()
			node.name = "Ground_%d_%d" % [ca - gen._amin, cb - gen._bmin]
			node.mesh = mesh
			gen.add_child(node)


func _module_mesh(m: Vector2i, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> void:
	var road: bool = gen._road_mask.has(m) and not (ramp_of.has(m) and ramps[ramp_of[m]].has("bridge"))
	if gen.cellars.has(m):
		return
	if gen.river != null and gen.river.deep.has(m):
		_river_mesh(m, verts, norms, cols)
		return
	var color := Color(1.0 if road and ramp_of.has(m) and not gen.curves.at.has(m) else 0.0, 0.0, 0.0)   # znaczenie: shaders/ground.gdshader
	var o: Vector2i = _corner_vertex(m)
	var step: int = PER if _flat.has(m) else 1
	for u in range(0, PER, step):
		for v in range(0, PER, step):
			var a: Vector2i = o + Vector2i(u, v)
			for t: Array in [[a, a + Vector2i(step, 0), a + Vector2i(0, step)], [a + Vector2i(step, 0), a + Vector2i(step, step), a + Vector2i(0, step)]]:
				for q: Vector2i in t:
					verts.append(_vertex(q) - Vector3(0, SINK, 0))
					norms.append(Vector3.UP if step > 1 else _normal(q))
					cols.append(color)
	if color.r > 0.5:
		_paved_rim(m, o, verts, norms, cols)


## Utwardzone pod podjazdem wchodzi kawałek na sąsiedni moduł, pod jego płyty: inaczej na styku widać kreskę trawy przez cały chodnik.
func _paved_rim(m: Vector2i, o: Vector2i, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> void:
	var lift := Vector3(0, 0.002 - SINK, 0)
	for side: Array in [[Vector2i(0, -1), Vector2i.ZERO, Vector2i(1, 0)], [Vector2i(1, 0), Vector2i(PER, 0), Vector2i(0, 1)],
			[Vector2i(0, 1), Vector2i(PER, PER), Vector2i(-1, 0)], [Vector2i(-1, 0), Vector2i(0, PER), Vector2i(0, -1)]]:
		var n: Vector2i = m + (side[0] as Vector2i)
		if gen.curves.at.has(n) or (gen.river != null and gen.river.deep.has(n)):
			continue
		var out := Vector3((side[0] as Vector2i).x, 0, (side[0] as Vector2i).y) * RIM
		for u in PER:
			var a: Vector3 = _vertex(o + (side[1] as Vector2i) + (side[2] as Vector2i) * u) + lift
			var b: Vector3 = _vertex(o + (side[1] as Vector2i) + (side[2] as Vector2i) * (u + 1)) + lift
			for q: Vector3 in [a, a + out, b, b, a + out, b + out]:
				verts.append(q)
				norms.append(Vector3.UP)
				cols.append(Color(1.0, 0.0, 0.0))


func _river_mesh(m: Vector2i, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray) -> void:
	var o: Vector2i = _corner_vertex(m) * 2
	for u in PER * 2:
		for v in PER * 2:
			var a: Vector2i = o + Vector2i(u, v)
			for q: Vector2i in [a, a + Vector2i(1, 0), a + Vector2i(0, 1), a + Vector2i(1, 0), a + Vector2i(1, 1), a + Vector2i(0, 1)]:
				verts.append(_bed_vertex(q) - Vector3(0, SINK, 0))
				var p: Vector2 = _lo + Vector2(q) * FINE
				norms.append(Vector3(gen.river.bed(p - Vector2(0.6, 0)) - gen.river.bed(p + Vector2(0.6, 0)), 1.2, gen.river.bed(p - Vector2(0, 0.6)) - gen.river.bed(p + Vector2(0, 0.6))).normalized())
				cols.append(Color(0, 1, 0))


func _bed_vertex(v: Vector2i) -> Vector3:
	return Vector3(_lo.x + v.x * FINE, _bed[v], _lo.y + v.y * FINE)


func _vertex(v: Vector2i) -> Vector3:
	return Vector3(_lo.x + v.x * CELL, _h[v.y * _nx + v.x], _lo.y + v.y * CELL)


func _normal(v: Vector2i) -> Vector3:
	var x0: int = maxi(v.x - 1, 0)
	var x1: int = mini(v.x + 1, _nx - 1)
	var z0: int = maxi(v.y - 1, 0)
	var z1: int = mini(v.y + 1, _nz - 1)
	return Vector3((_h[v.y * _nx + x0] - _h[v.y * _nx + x1]) / ((x1 - x0) * CELL), 1.0,
			(_h[z0 * _nx + v.x] - _h[z1 * _nx + v.x]) / ((z1 - z0) * CELL)).normalized()


var _mat: ShaderMaterial
var _owner: int = -1                  ## właściciel kształtów skarp w CityCollision


func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/ground.gdshader")
		_mat.set_shader_parameter("noise_map", CityGrass.NOISE)
		_mat.set_shader_parameter("surfaces", WorldGenerator.SOLID_MATERIAL.get_shader_parameter("surfaces"))
	return _mat


## Kolizja: płaskie moduły łączone w duże prostopadłościany (ładunek się przez nie nie przeciśnie),
## podjazdy i skarpy z klinów grubości metra.
func _build_collision() -> void:
	var done: Dictionary = {}
	var keys: Array = _flat.keys()
	keys.sort()
	for m: Vector2i in keys:
		if done.has(m) or gen.cellars.has(m):
			continue
		var y: float = _flat[m]
		var w: int = 1
		while _joinable(m + Vector2i(w, 0), y, done):
			w += 1
		var d: int = 1
		var ok: bool = true
		while ok:
			for i in w:
				ok = ok and _joinable(m + Vector2i(i, d), y, done)
			if ok:
				d += 1
		for i in w:
			for j in d:
				done[m + Vector2i(i, j)] = true
		var c: Vector2 = gen._center2(m) + Vector2(w - 1, d - 1) * M * 0.5
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w * M, 1.0, d * M)
		shape.shape = box
		shape.position = Vector3(c.x, y - 0.5, c.y)
		gen._collision.add_child(shape)
	for m: Vector2i in ramp_of:
		if ramps[ramp_of[m]].has("bridge"):
			continue
		var o: Vector2i = _corner_vertex(m)
		var along_x: bool = int(ramps[ramp_of[m]]["d"]) == WorldGenerator.E
		for k in PER:
			_wedge([o + Vector2i(k, 0), o + Vector2i(k + 1, 0), o + Vector2i(k + 1, PER), o + Vector2i(k, PER)] if along_x
					else [o + Vector2i(0, k), o + Vector2i(PER, k), o + Vector2i(PER, k + 1), o + Vector2i(0, k + 1)])
	var types: Array = gen._type.keys()
	types.sort()
	for m: Vector2i in types:
		if _flat.has(m) or (ramp_of.has(m) and not ramps[ramp_of[m]].has("bridge")):
			continue
		if gen.river != null and gen.river.deep.has(m):
			var f: Vector2i = _corner_vertex(m) * 2
			for u in PER * 2:
				for v in PER * 2:
					var a: Vector2i = f + Vector2i(u, v)
					_solid_wedge([a, a + Vector2i(1, 0), a + Vector2i(0, 1)].map(_bed_vertex))
					_solid_wedge([a + Vector2i(1, 0), a + Vector2i(1, 1), a + Vector2i(0, 1)].map(_bed_vertex))
			continue
		var o: Vector2i = _corner_vertex(m)
		for u in PER:
			for v in PER:
				var a: Vector2i = o + Vector2i(u, v)
				var q: Array = [a, a + Vector2i(1, 0), a + Vector2i(1, 1), a + Vector2i(0, 1)]
				var ys: Array = q.map(func(p: Vector2i) -> float: return _h[p.y * _nx + p.x])
				if absf(float(ys[0]) + float(ys[2]) - float(ys[1]) - float(ys[3])) < 0.02:
					_wedge(q)
				else:
					_wedge([q[0], q[1], q[3]])
					_wedge([q[1], q[2], q[3]])


func _joinable(m: Vector2i, y: float, done: Dictionary) -> bool:
	return _flat.has(m) and not done.has(m) and not gen.cellars.has(m) and absf(float(_flat[m]) - y) < 0.01


func _wedge(corners: Array) -> void:
	_solid_wedge(corners.map(_vertex))


func _solid_wedge(corners: Array) -> void:
	var pts := PackedVector3Array()
	for p: Vector3 in corners:
		pts.append(p)
		pts.append(p - Vector3(0, 1.0, 0))
	# Wszystkie kliny pod jednym właścicielem: tysiące węzłów kolizji spowalniały drzewo sceny.
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	if _owner < 0:
		_owner = gen._collision.create_shape_owner(gen._collision)
	gen._collision.shape_owner_add_shape(_owner, hull)
