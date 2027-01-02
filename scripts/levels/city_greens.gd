class_name CityGreens
extends RefCounted
## Zieleń dosiewana na końcu tam, gdzie po zbudowaniu miasta została goła trawa (mapa zakrycia CityGrass):
## krzewy i kwiaty pod ścianami, kępy krzewów z drzewem na otwartym, łąka w ogródkach. Rośnie skupiskami, a w jednej
## okolicy powtarzają się dwa gatunki - wygląda naturalnie i rysuje się tanio.

const M: float = WorldGenerator.M
const TRIES: Dictionary = {WorldGenerator.SLOPE: 26, WorldGenerator.CORNER: 24, WorldGenerator.PASSAGE: 16, WorldGenerator.PARK: 16,
		WorldGenerator.SQUARE: 12, WorldGenerator.BUILDING: 14, WorldGenerator.BOUNDARY: 10,
		WorldGenerator.ROAD: 14}   ## ROAD: trawniki przy łukach

var gen: WorldGenerator
var rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 53 + 77
	_noise.seed = gen.seed_value + 5
	_noise.frequency = 0.045


func build() -> void:
	for d: Array in gen.decor.placed:   # to, co już stoi
		var b: AABB = CityDecorCatalog.box(d[0], "hit")
		if not CityDecorCatalog.DATA[d[0]]["kind"] in ["grass", "flat"] or b.size.x > 2.0:
			gen.decor.keep_clear((d[1] as Transform3D).origin, clampf(maxf(b.size.x, b.size.z) * 0.5, 0.2, 2.5))
	for key: Vector3i in gen.walkways:   # linie marszu pieszych
		var dir := Vector2(WorldGenerator.DIRS[key.z])
		var at: Vector2 = gen._center2(Vector2i(key.x, key.y)) + dir * float(gen.walkways[key])
		var side := Vector2(absf(dir.y), absf(dir.x)) * (M + 1.2) + Vector2(absf(dir.x), absf(dir.y)) * 1.9
		gen.grass.cover_box(Vector3(at.x, 0.02, at.y), Basis.IDENTITY, Vector3(side.x, 0.04, side.y), Color.WHITE)
	var keys: Array = gen._type.keys()
	keys.sort()
	for m: Vector2i in keys:
		var type: int = gen._type[m]
		if type == WorldGenerator.ROAD and not gen.curves.at.has(m):
			continue
		if not TRIES.has(type) or (gen.river != null and gen.river.touches_module(m)):
			continue
		var lot: bool = gen.suburb.lot_of.has(m)
		var c: Vector3 = gen._center(m)
		for k in int(TRIES[type]):
			var p: Vector3 = c + Vector3(rng.randf_range(-4.4, 4.4), 0, rng.randf_range(-4.4, 4.4))
			var lush: float = _noise.get_noise_2d(p.x, p.z) + 0.25        # > 0: gąszcz, < 0: polana
			if rng.randf() > 0.35 + lush:
				continue
			_grow(p, m, lot, lush)


func _grow(p: Vector3, m: Vector2i, lot: bool, lush: float) -> void:
	if not _open(p, 0.45) or (gen._type[m] == WorldGenerator.PASSAGE and gen.passages.on_path(Vector2(p.x, p.z), m)):
		return
	if gen.curves.distance(Vector2(p.x, p.z)) < 6.4:   # chodnik łuku
		return
	var cell := Vector2i(floori(p.x / 72.0), floori(p.z / 72.0))
	var kinds: Array[String] = CityDecor.BUSHES
	var a: int = absi(hash(cell)) % kinds.size()
	var bush: String = kinds[a] if rng.randf() < 0.65 else kinds[(a + 2) % kinds.size()]
	var wall: bool = not gen.grass.grows(Vector2(p.x, p.z) + Vector2(1.0, 0)) or not gen.grass.grows(Vector2(p.x, p.z) - Vector2(1.0, 0)) \
			or not gen.grass.grows(Vector2(p.x, p.z) + Vector2(0, 1.0)) or not gen.grass.grows(Vector2(p.x, p.z) - Vector2(0, 1.0))
	if lot:
		if gen.decor.is_clear(p, 0.4) and rng.randf() < 0.6:
			_put("laka" if rng.randf() < 0.7 else CityDecor.GRASS[rng.randi_range(0, 2)], p, rng.randf_range(0.7, 1.1), 0.4)
		return
	if wall:
		if gen.decor.is_clear(p, 0.5):
			_put(bush if rng.randf() < 0.55 else "laka", p, rng.randf_range(0.5, 0.8), 0.5)
		return
	if lush > 0.25 and rng.randf() < 0.22 and _open(p, 1.5) and _open(p, 2.6) and gen.decor.is_clear(p, 1.9):
		gen.decor.keep_clear(p, 1.4)
		gen.decor.tree(p, 0.7, 1.15)
		for k in 3:   # podszyt
			var q: Vector3 = p + Vector3(1.3, 0, 0).rotated(Vector3.UP, TAU * (k + rng.randf()) / 3.0)
			if _open(q, 0.4):
				_put("laka" if k == 0 else CityDecor.GRASS[k], q, rng.randf_range(0.9, 1.3), 0.0)
	elif gen.decor.is_clear(p, 0.8) and _open(p, 1.35):
		var roll: float = rng.randf()
		if roll < 0.45:
			_put(bush, p, rng.randf_range(0.65, 1.05), 0.75)
		elif roll < 0.53 and _open(p, 2.0) and _off_walks(p, m):
			_put(CityDecor.ROCKS[rng.randi_range(0, 3)], p, rng.randf_range(0.45, 0.8), 0.6)
		else:
			_put("laka" if roll < 0.8 else "trawa_b", p, rng.randf_range(0.9, 1.35), 0.35)


func _put(name: String, p: Vector3, s: float, r: float) -> void:
	if r > 0.0:
		gen.decor.keep_clear(p, r)
	gen.decor.put(name, p, rng.randf() * TAU, s)


## Głaz nie może stać na linii marszu pieszych (5,3 m od osi ulicy) - także na końcach pierzei.
func _off_walks(p: Vector3, m: Vector2i) -> bool:
	for d: int in WorldGenerator.DIRS:
		var r: Vector2i = m + WorldGenerator.DIRS[d]
		if gen._road_mask.has(r):
			var o := (Vector2(p.x, p.z) - gen._center2(r)) * Vector2(WorldGenerator.DIRS[d])
			if absf(o.x + o.y) < 6.9:
				return false
	return true


## Czy w promieniu `r` jest sama trawa.
func _open(p: Vector3, r: float) -> bool:
	for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, -r) * 0.7]:
		if not gen.grass.grows(Vector2(p.x, p.z) + o):
			return false
	return true
