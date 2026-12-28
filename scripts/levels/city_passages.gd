class_name CityPassages
extends RefCounted
## Skróty przez kwartały, od ulicy do ulicy: schody na skarpie, budowa ze skocznią, park i zaułek.
## Przejście to rząd modułów PASSAGE; środkiem biegnie droga szerokości PATH (mieści się nią bus), po bokach dekoracje.
## Planuje się je razem z terenem (CityTerrain.plan), zanim działki zajmą miejsce.

const M: float = WorldGenerator.M
const PATH: float = 5.0
const STAIRS_MAX: int = 6
const OTHER_MAX: int = 7
const GAP: float = 62.0              ## tyle od siebie są przejścia [m]
const RISER: float = 0.167
const SITE: Array[String] = ["palety", "paleta_worki", "paleta_kartony", "beben_kablowy", "koksownik", "toi_toi", "opony", "beczka_a", "agregat"]
const ALLEY: Array[String] = ["kontener_smieci", "smietnik_0", "smietnik_1", "smietnik_3", "worki_smieci", "skrzynki", "palety", "automat", "kosz_b", "beczka_b"]
const C_STONE: Color = Color(0.74, 0.72, 0.68)
const C_STONE_B: Color = Color(0.66, 0.64, 0.6)
const C_WALL: Color = Color(0.62, 0.6, 0.57)
const C_GRAVEL: Color = Color(0.68, 0.6, 0.46)
const C_COBBLE: Color = Color(0.45, 0.45, 0.47)
const C_DIRT: Color = Color(0.5, 0.4, 0.29)
const C_PLANK: Color = Color(0.72, 0.54, 0.33)
const C_PLANK_B: Color = Color(0.64, 0.47, 0.28)
const C_YELLOW: Color = Color(0.95, 0.74, 0.12)
const C_BLACK: Color = Color(0.13, 0.13, 0.14)

var gen: WorldGenerator
var list: Array = []                 ## [{kind, mods, d, from (Vector3), to, slope: [od, do] metrów, y0, y1}]
var at: Dictionary = {}              ## moduł -> numer przejścia
var rng := RandomNumberGenerator.new()


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 13 + 77


# --- Plan --------------------------------------------------------------------------------------------------

func plan() -> void:
	var found: Array = []
	var roads: Array = gen._road_mask.keys()
	roads.sort()
	for r: Vector2i in roads:
		for d: int in [WorldGenerator.E, WorldGenerator.S]:
			var row: Array = _row(r, d)
			if not row.is_empty():
				found.append([row, d])
	for k in range(found.size() - 1, 0, -1):
		var q: int = rng.randi_range(0, k)
		var t: Array = found[k]
		found[k] = found[q]
		found[q] = t
	for stairs: bool in [true, false]:
		var left: int = STAIRS_MAX if stairs else OTHER_MAX
		for f: Array in found:
			if left <= 0:
				break
			if _take(f[0], f[1], stairs):
				left -= 1


## Moduły od ulicy `r` do następnej ulicy w kierunku `d`, gdy da się tędy poprowadzić przejście.
func _row(r: Vector2i, d: int) -> Array:
	var step: Vector2i = WorldGenerator.DIRS[d]
	if not _straight(r, d):
		return []
	var out: Array = []
	var m: Vector2i = r + step
	while out.size() < 7:
		if gen._road_mask.has(m):
			return out if out.size() >= 3 and _straight(m, d) else []
		if not gen._type.get(m, WorldGenerator.EMPTY) in [WorldGenerator.BUILDING, WorldGenerator.PARK]:
			return []
		out.append(m)
		m += step
	return []


## Zwykła, płaska ulica w poprzek przejścia (nie łuk, nie podjazd, nie skrzyżowanie).
func _straight(m: Vector2i, d: int) -> bool:
	var across: int = (WorldGenerator.N | WorldGenerator.S) if d == WorldGenerator.E else (WorldGenerator.E | WorldGenerator.W)
	return gen._road_mask[m] == across and gen.terrain.is_flat(m) and not gen.curves.at.has(m) and not gen._near_hq_entrance(gen._center(m))


func _take(row: Array, d: int, stairs: bool) -> bool:
	var ter: CityTerrain = gen.terrain
	var y0: float = ter._flat[(row[0] as Vector2i) - WorldGenerator.DIRS[d]]
	var y1: float = ter._flat[(row[-1] as Vector2i) + WorldGenerator.DIRS[d]]
	if stairs != (absf(y1 - y0) > 0.1):
		return false
	var mid: Vector3 = (gen._center(row[0]) + gen._center(row[-1])) * 0.5
	var beside := Vector2i(WorldGenerator.DIRS[d].y, WorldGenerator.DIRS[d].x)
	for m: Vector2i in row:
		if gen._road_mask.has(m + beside) or gen._road_mask.has(m - beside):
			return false   # przejście tuż przy równoległej ulicy nie ma sensu
		if at.has(m) or at.has(m + Vector2i(1, 0)) or at.has(m - Vector2i(1, 0)) or at.has(m + Vector2i(0, 1)) or at.has(m - Vector2i(0, 1)):
			return false
	for p: Dictionary in list:
		if mid.distance_to((p["from"] + p["to"]) * 0.5) < GAP:
			return false
	var a: int = 0
	while a < row.size() and ter._flat.has(row[a]) and is_equal_approx(ter._flat[row[a]], y0):
		a += 1
	var b: int = row.size()
	while b > a and ter._flat.has(row[b - 1]) and is_equal_approx(ter._flat[row[b - 1]], y1):
		b -= 1
	if stairs:
		if a >= b or b - a > 3 or a == 0 or b == row.size() or not ter.slope_between(row.slice(a, b), d, y0, y1):
			return false
	elif a < row.size():
		return false
	var dir := Vector3(WorldGenerator.DIRS[d].x, 0, WorldGenerator.DIRS[d].y)
	var kind: String = "schody" if stairs else ["budowa", "budowa", "park", "zaulek"][rng.randi_range(0, 3)]
	for m: Vector2i in row:
		at[m] = list.size()
	list.append({"kind": kind, "mods": row, "d": d, "from": gen._center(row[0]) - dir * M * 0.5, "to": gen._center(row[-1]) + dir * M * 0.5,
			"slope": [a * M, b * M], "y0": y0, "y1": y1})
	return true


func on_path(p: Vector2, m: Vector2i) -> bool:
	if not at.has(m):
		return false
	var w: Dictionary = list[at[m]]
	var side: Vector3 = _side(w)
	var rel := Vector3(p.x, 0, p.y) - (w["from"] as Vector3)
	return absf(rel.dot(side)) < PATH * 0.5 and w["kind"] != "park"


static func _dir(w: Dictionary) -> Vector3:
	return ((w["to"] as Vector3) - (w["from"] as Vector3)).normalized()


static func _side(w: Dictionary) -> Vector3:
	return _dir(w).cross(Vector3.UP)


# --- Budowa ------------------------------------------------------------------------------------------------

func build() -> void:
	for w: Dictionary in list:
		var length: float = (w["to"] as Vector3).distance_to(w["from"])
		for s: float in [5.5, length - 5.5]:   # oświetlone wejścia z obu stron
			var side: float = 1.0 if s < length * 0.5 else -1.0
			_lamp(w, s, side * (PATH * 0.5 + 0.7))
		match w["kind"]:
			"schody": _stairs(w, length)
			"budowa": _site(w, length)
			"park": _park(w, length)
			_: _alley(w, length)


## Punkt przejścia: `s` metrów od wejścia, `u` w bok.
func _p(w: Dictionary, s: float, u: float = 0.0) -> Vector3:
	return (w["from"] as Vector3) + _dir(w) * s + _side(w) * u


func _yaw(w: Dictionary) -> float:
	var d: Vector3 = _dir(w)
	return atan2(d.x, d.z)


func _lamp(w: Dictionary, s: float, u: float) -> void:
	var p: Vector3 = _p(w, s, u)
	var to_path: Vector3 = -_side(w) * signf(u)
	gen.lamps.add(gen.on_ground(p), atan2(to_path.z, -to_path.x), 1)
	gen.decor.keep_clear(p, 0.6)


## Płaski pas nawierzchni od s0 do s1. Wierzch 3 mm nad chodnikiem (0,03): na równej wysokości oba by mrugały.
func _paving(w: Dictionary, s0: float, s1: float, width: float, color: Color, top: float = 0.033) -> void:
	if s1 - s0 < 0.05:
		return
	gen._merge_box(Transform3D(Basis(Vector3.UP, _yaw(w)), _p(w, (s0 + s1) * 0.5) + Vector3(0, top - 0.02, 0)), Vector3(width, 0.04, s1 - s0), color, false)


## Klocek na przejściu: `at_y` = spód nad ziemią, `solid` = z kolizją.
func _block(w: Dictionary, s: float, u: float, size: Vector3, at_y: float, color: Color, solid: bool = true) -> void:
	var c: Vector3 = _p(w, s, u) + Vector3(0, at_y + size.y * 0.5, 0)
	gen._merge_box(Transform3D(Basis(Vector3.UP, _yaw(w)), c), size, color)
	if solid:
		gen._box_collider(c, size, _yaw(w))


func _stairs(w: Dictionary, length: float) -> void:
	var a: float = w["slope"][0]
	var b: float = w["slope"][1]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	for q: Array in [[0.0, a], [b, length]]:
		_paving(w, q[0], q[1], PATH, C_STONE)
		var n: int = int((q[1] - q[0]) / 1.5)
		for k in range(1, n):
			_paving(w, q[0] + k * 1.5 - 0.02, q[0] + k * 1.5 + 0.02, PATH - 0.1, C_STONE_B, 0.035)
	# Stopnie od dołu do góry; pod nimi teren jest równią, a kolizja to gładka pochylnia w połowie wysokości stopnia.
	var up: bool = y1 > y0
	var low: float = minf(y0, y1)
	var count: int = roundi(absf(y1 - y0) / RISER)
	var tread: float = (b - a) / count
	for k in count:
		var s: float = a + (k + 0.5) * tread if up else b - (k + 0.5) * tread
		var top: float = low + (k + 1) * absf(y1 - y0) / count
		var p: Vector3 = _p(w, s)
		var ground: float = gen.ground_y(p)
		gen._merge_box(Transform3D(Basis(Vector3.UP, _yaw(w)), p + Vector3(0, top - ground - 0.3, 0)), Vector3(PATH - 0.01 * (k % 2), 0.6, tread + 0.03), C_STONE if k % 2 == 0 else C_STONE_B)
		var lip: float = s + (-0.5 if up else 0.5) * tread * 0.86
		var lp: Vector3 = _p(w, lip)
		gen._merge_box(Transform3D(Basis(Vector3.UP, _yaw(w)), lp + Vector3(0, top - gen.ground_y(lp) + 0.003, 0)), Vector3(PATH - 0.2, 0.012, 0.05), C_YELLOW, false)
	_ramp_body(_p(w, a), _p(w, b), y0 + 0.08, y1 + 0.08, PATH)
	# Murki po bokach schodzą razem ze schodami, na nich poręcze.
	for side: float in [-1.0, 1.0]:
		var u: float = side * (PATH * 0.5 + 0.2)
		var parts: int = maxi(3, roundi((b - a) / 1.5))
		for k in parts:
			var s: float = a + (k + 0.5) * (b - a) / parts
			var hi: float = maxf(gen.ground_y(_p(w, s - (b - a) / parts * 0.5, u)), gen.ground_y(_p(w, s + (b - a) / parts * 0.5, u)))
			var g: float = gen.ground_y(_p(w, s, u))
			_block(w, s, u, Vector3(0.36, hi - g + 1.1, (b - a) / parts + 0.02), -0.5, C_WALL)
			gen._merge_box(Transform3D(Basis(Vector3.UP, _yaw(w)), _p(w, s, u) + Vector3(0, hi - g + 0.64, 0)), Vector3(0.46, 0.08, (b - a) / parts + 0.02), C_STONE)
		for q: float in [a - 0.35, b + 0.35]:
			_block(w, q, u, Vector3(0.62, 1.15, 0.62), 0.0, C_WALL)
			gen._merge_box(Transform3D(Basis(Vector3.UP, _yaw(w)), _p(w, q, u) + Vector3(0, 1.2, 0)), Vector3(0.74, 0.1, 0.74), C_STONE)
			gen.decor.put("krzak_kula", _p(w, q, u) + Vector3(0, 1.22, 0), 0.0, 0.42)
	for q: Array in [[a * 0.5, 1.0], [(b + length) * 0.5, -1.0]]:
		if a > 5.0 or q[1] < 0.0:
			gen.decor.put("lawka_a", _p(w, q[0], q[1] * (PATH * 0.5 + 0.55)), _yaw(w) - q[1] * PI * 0.5)
			gen.decor.keep_clear(_p(w, q[0], q[1] * (PATH * 0.5 + 0.55)), 1.0)
	_green_sides(w, 2.8, length - 2.8, 0.75)


## Gładka pochylnia (kolizja) między dwoma punktami osi.
func _ramp_body(a: Vector3, b: Vector3, ya: float, yb: float, width: float, thick: float = 0.6) -> void:
	var side: Vector3 = (b - a).normalized().cross(Vector3.UP) * width * 0.5
	var pts := PackedVector3Array()
	for q: Array in [[a, ya], [b, yb]]:
		for s: float in [-1.0, 1.0]:
			var p := Vector3((q[0] as Vector3).x, q[1], (q[0] as Vector3).z) + side * s
			pts.append(p)
			pts.append(p - Vector3(0, thick, 0))
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	shape.shape = hull
	gen._collision.add_child(shape)


## Zieleń po bokach: krzewy i drzewka na wolnym pasie między drogą a granicą działek.
func _green_sides(w: Dictionary, s0: float, s1: float, dense: float) -> void:
	for side: float in [-1.0, 1.0]:
		var s: float = s0 + rng.randf_range(0.0, 1.2)
		while s < s1:
			var p: Vector3 = _p(w, s, side * rng.randf_range(PATH * 0.5 + 1.0, M * 0.5 - 0.7))
			if rng.randf() < dense and gen.decor.is_clear(p, 0.6):
				gen.decor.keep_clear(p, 0.5)
				if rng.randf() < 0.3:
					gen.decor.put(CityDecor.YOUNG[rng.randi_range(0, CityDecor.YOUNG.size() - 1)], p, rng.randf() * TAU, rng.randf_range(0.9, 1.2))
				else:
					gen.decor.put(CityDecor.BUSHES[rng.randi_range(0, CityDecor.BUSHES.size() - 1)], p, rng.randf() * TAU, rng.randf_range(0.6, 0.85))
			s += rng.randf_range(1.5, 2.6)


## Budowa: ubita ziemia, najazd z desek, dziura i zjazd po drugiej stronie.
func _site(w: Dictionary, length: float) -> void:
	_paving(w, 0.0, length, PATH + 1.6, C_DIRT, 0.028)
	var mid: float = length * 0.5
	_kicker(w, mid - 4.6, 1.0)
	_kicker(w, mid + 4.6, -1.0)
	# Między najazdami rów z błotem i pachołki.
	_paving(w, mid - 1.9, mid + 1.9, PATH + 1.4, Color(0.36, 0.28, 0.2), 0.034)
	for side: float in [-1.0, 1.0]:
		for s: float in [2.7, length - 2.7]:
			gen.decor.put(["pacholek_drogowy", "barierka"][0 if s > 3.0 else 1], _p(w, s, side * (PATH * 0.5 + 0.4)), _yaw(w))
		var k: float = 4.4
		while k < length - 4.0:
			if absf(k - mid) > 3.0 or rng.randf() < 0.5:
				var name: String = SITE[rng.randi_range(0, SITE.size() - 1)]
				var p: Vector3 = _p(w, k, side * (M * 0.5 - 1.05))
				if gen.decor.is_clear(p, 0.95):
					gen.decor.keep_clear(p, 0.9)
					gen.decor.put(name, p, _yaw(w) + PI * 0.5 * side)
			k += rng.randf_range(2.6, 4.2)


## Najazd z desek: podnosi się w stronę `way` (1 = w głąb przejścia).
func _kicker(w: Dictionary, s: float, way: float) -> void:
	const LEN: float = 3.6
	const TALL: float = 0.85
	var from: float = s - way * LEN * 0.5
	var n: int = 9
	for k in n:
		var t: float = (k + 0.5) / n
		var h: float = TALL * t
		_block(w, from + way * LEN * t, 0.0, Vector3(3.6, 0.07, LEN / n - 0.02), h - 0.05, C_PLANK if k % 2 == 0 else C_PLANK_B, false)
	for u: float in [-1.6, 0.0, 1.6]:
		for t: float in [0.45, 0.72, 0.97]:
			_block(w, from + way * LEN * t, u, Vector3(0.12, TALL * t - 0.04, 0.12), 0.0, C_PLANK_B, false)
	var edge: float = from + way * LEN
	for k in 8:
		_block(w, edge + way * 0.02, -1.58 + k * 0.45, Vector3(0.45, 0.16, 0.05), TALL - 0.12, C_YELLOW if k % 2 == 0 else C_BLACK, false)
	var a: Vector3 = _p(w, from)
	var b: Vector3 = _p(w, edge)
	var y: float = gen.ground_y(a)
	_ramp_body(a, b, y + 0.01, y + TALL, 3.6, 0.12)


func _park(w: Dictionary, length: float) -> void:
	_paving(w, 0.0, length, 3.8, C_GRAVEL)
	for side: float in [-1.0, 1.0]:
		for s0: float in [0.0]:
			_block(w, length * 0.5, side * 1.96, Vector3(0.1, 0.07, length - 0.6), 0.0, C_STONE_B, false)
	var k: float = 6.0
	var side: float = 1.0
	while k < length - 5.0:
		gen.decor.keep_clear(_p(w, k, side * 2.7), 1.0)
		gen.decor.put(["lawka_a", "lawka_b"][int(side > 0.0)], _p(w, k, side * 2.7), _yaw(w) - side * PI * 0.5)
		side = -side
		k += 8.0
	_green_sides(w, 2.8, length - 2.8, 0.9)   # po ławkach, żeby drzewka je omijały


func _alley(w: Dictionary, length: float) -> void:
	_paving(w, 0.0, length, M - 0.3, C_COBBLE, 0.026)
	for k in int(length / 1.2):
		_paving(w, k * 1.2 + 0.58, k * 1.2 + 0.62, M - 0.4, Color(0.38, 0.38, 0.4), 0.028)
	for side: float in [-1.0, 1.0]:
		var s: float = 3.8 + rng.randf() * 1.5
		while s < length - 3.6:
			var name: String = ALLEY[rng.randi_range(0, ALLEY.size() - 1)]
			var p: Vector3 = _p(w, s, side * (M * 0.5 - 0.95))
			if gen.decor.is_clear(p, 0.8):
				gen.decor.keep_clear(p, 0.7)
				gen.decor.put(name, p, _yaw(w) - side * PI * 0.5)
			s += rng.randf_range(2.4, 4.6)


## Do zdjęć: [kamera, cel] n-tego przejścia danego rodzaju.
func view(kind: String, n: int) -> Array:
	var some: Array = list.filter(func(w: Dictionary) -> bool: return w["kind"] == kind)
	if n >= some.size():
		return []
	var w: Dictionary = some[n]
	var length: float = (w["to"] as Vector3).distance_to(w["from"])
	var from_low: bool = float(w["y0"]) <= float(w["y1"])
	var eye: Vector3 = _p(w, -7.0 if from_low else length + 7.0, 1.2)
	return [gen.on_ground(eye) + Vector3(0, 3.4, 0), gen.on_ground(_p(w, length * 0.5)) + Vector3(0, 0.6, 0)]
