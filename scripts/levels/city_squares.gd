class_name CitySquares
extends RefCounted
## Kwartały bez domów: rynek, park i boisko. Każdy zajmuje cały płaski kwartał między czterema ulicami.

const M: float = WorldGenerator.M
const COUNT: Dictionary = {"rynek": 2, "park": 4, "boisko": 2}
const EDGE: float = 2.0              ## pas chodnika dookoła
const C_SLAB: Color = Color(0.73, 0.7, 0.65, 0.9)      ## a = 0.9: układane płyty (shaders/solid.gdshader)
const C_SLAB_B: Color = Color(0.56, 0.42, 0.34, 0.9)
const C_GRAVEL: Color = Color(0.72, 0.65, 0.52)
const C_CURB: Color = Color(0.6, 0.59, 0.57)
const C_COURT: Color = Color(0.24, 0.45, 0.5)
const C_COURT_B: Color = Color(0.72, 0.36, 0.25)
const C_LINE: Color = Color(0.94, 0.94, 0.9)

var gen: WorldGenerator
var list: Array = []                 ## [{kind, c (środek), w, d (metry), mods}]
var rng := RandomNumberGenerator.new()


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 29 + 5


func plan() -> void:
	var blocks: Array = []
	for i in gen._xl.size() - 1:
		for j in gen._zl.size() - 1:
			var mods: Array[Vector2i] = _block(i, j)
			if not mods.is_empty():
				blocks.append([mods, gen._xl[i + 1] - gen._xl[i] - 1, gen._zl[j + 1] - gen._zl[j] - 1])
	for k in range(blocks.size() - 1, 0, -1):
		var r: int = rng.randi_range(0, k)
		var t: Array = blocks[k]
		blocks[k] = blocks[r]
		blocks[r] = t
	for kind: String in COUNT:
		var left: int = COUNT[kind]
		for pass_ in 2:   # najpierw we właściwej dzielnicy, potem gdziekolwiek
			for b: Array in blocks:
				if left <= 0:
					break
				var mods: Array[Vector2i] = b[0]
				var c: Vector3 = (gen._center(mods[0]) + gen._center(mods[-1])) * 0.5
				var district: int = gen._district_at(Vector2(c.x, c.z))
				if gen._type[mods[0]] == WorldGenerator.SQUARE or district == WorldGenerator.INDUSTRIAL \
						or (pass_ == 0 and (district == WorldGenerator.COMMERCIAL) != (kind == "rynek")) \
						or list.any(func(o: Dictionary) -> bool: return c.distance_to(o["c"]) < 70.0):
					continue
				for m: Vector2i in mods:
					gen._type[m] = WorldGenerator.SQUARE
				list.append({"kind": kind, "c": c, "w": int(b[1]) * M, "d": int(b[2]) * M, "mods": mods})
				left -= 1


## Moduły kwartału (i, j), gdy jest płaski i ma wokół cztery proste ulice.
func _block(i: int, j: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var none: Array[Vector2i] = []
	var a := Vector2i(gen._xl[i], gen._zl[j])
	var b := Vector2i(gen._xl[i + 1], gen._zl[j + 1])
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			var m := Vector2i(x, z)
			var rim: bool = x == a.x or x == b.x or z == a.y or z == b.y
			if rim:
				if not gen._road_mask.has(m) or gen.curves.at.has(m) or not gen.terrain.is_flat(m):
					return none
			elif not gen._type.get(m, WorldGenerator.EMPTY) in [WorldGenerator.BUILDING, WorldGenerator.PARK] or not gen.terrain.is_flat(m):
				return none
			else:
				out.append(m)
	return out


func build() -> void:
	for q: Dictionary in list:
		var turn: float = 0.0 if float(q["w"]) >= float(q["d"]) else PI * 0.5
		var w: float = maxf(q["w"], q["d"]) - EDGE * 2.0
		var d: float = minf(q["w"], q["d"]) - EDGE * 2.0
		match q["kind"]:
			"rynek": _market(q["c"], w, d, turn)
			"park": _park(q["c"], w, d, turn)
			_: _court(q["c"], w, d, turn)


# --- Klocki (współrzędne placu: x wzdłuż dłuższego boku, z w poprzek) ------------------------------------------

func _p(c: Vector3, turn: float, x: float, z: float) -> Vector3:
	return c + Vector3(x, 0, z).rotated(Vector3.UP, turn)


func _flat(c: Vector3, turn: float, x: float, z: float, w: float, d: float, color: Color, top: float) -> void:
	gen._merge_box(Transform3D(Basis(Vector3.UP, turn), _p(c, turn, x, z) + Vector3(0, top - 0.02, 0)), Vector3(w, 0.04, d), color, false)


func _solid(c: Vector3, turn: float, x: float, z: float, size: Vector3, y: float, color: Color) -> void:
	var at: Vector3 = _p(c, turn, x, z) + Vector3(0, y + size.y * 0.5, 0)
	gen._merge_box(Transform3D(Basis(Vector3.UP, turn), at), size, color)
	gen._box_collider(at, size, turn)


func _put(c: Vector3, turn: float, name: String, x: float, z: float, yaw: float, s: float = 1.0, y: float = 0.0) -> void:
	gen.decor.put(name, _p(c, turn, x, z) + Vector3(0, y, 0), turn + yaw, s)


func _lamp(c: Vector3, turn: float, x: float, z: float) -> void:
	gen.lamps.add(gen.on_ground(_p(c, turn, x, z)), turn + (0.0 if x > 0.0 else PI), 1)


func _tree(c: Vector3, turn: float, x: float, z: float, lo: float = 0.8, hi: float = 1.05) -> void:
	gen.decor.tree(_p(c, turn, x, z), lo, hi)


func _bench_ring(c: Vector3, turn: float, r: float, count: int, name: String = "lawka_a") -> void:
	for k in count:
		var a: float = TAU * (k + 0.5) / count
		_put(c, turn, name, sin(a) * r, cos(a) * r, a + PI)


# --- Rynek -------------------------------------------------------------------------------------------------------

func _market(c: Vector3, w: float, d: float, turn: float) -> void:
	_flat(c, turn, 0, 0, w, d, C_SLAB, 0.028)
	for k in int(w / 3.0):   # pasy ciemniejszej kostki
		_flat(c, turn, -w * 0.5 + 1.5 + k * 3.0, 0, 0.34, d, C_SLAB_B, 0.031)
	for z: float in [-d * 0.5 + 0.3, d * 0.5 - 0.3]:
		_flat(c, turn, 0, z, w, 0.5, C_SLAB_B, 0.032)
	_put(c, turn, "fontanna" if rng.randf() < 0.6 else "pomnik", 0, 0, 0.0, 1.35, 0.03)
	_bench_ring(c, turn, 4.6, 6, "lawka_b")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_put(c, turn, "krata", sx * (w * 0.5 - 2.2), sz * (d * 0.5 - 2.2), 0.0, 1.0, 0.03)
			_tree(c, turn, sx * (w * 0.5 - 2.2), sz * (d * 0.5 - 2.2), 0.8, 0.95)
			_put(c, turn, "donica_a", sx * 5.6, sz * (d * 0.5 - 1.3), 0.0)
			_lamp(c, turn, sx * 5.4, sz * 4.4)
	# Stragany: rząd stołów pod parasolami po obu krótszych bokach.
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (w * 0.5 - 4.9)
		for k in 3:
			var z: float = (k - 1) * 3.0
			_put(c, turn, "stol_ogrodowy", x, z, PI * 0.5)
			_put(c, turn, "parasol", x + sx * 1.0, z, 0.0, 1.05)
			_put(c, turn, ["skrzynki", "beczka_b", "donica_a"][rng.randi_range(0, 2)], x - sx * 0.1, z + 1.35, rng.randf() * TAU)
	_put(c, turn, "wozek_hotdog", 2.6, d * 0.5 - 1.7, PI)
	_put(c, turn, "slup_ogloszeniowy", -3.0, d * 0.5 - 1.5, 0.0)
	_put(c, turn, "potykacz_a", 4.2, d * 0.5 - 1.2, PI + 0.3)
	_put(c, turn, "stojak_rowery", -2.6, -d * 0.5 + 1.4, 0.0)
	_put(c, turn, "kosz_a", 2.4, -d * 0.5 + 1.4, 0.0)
	for k in 14:   # zieleń w donicach tam, gdzie zostało miejsce: wokół środka i wzdłuż boków
		var a: float = TAU * (k + 0.5) / 8.0
		var x: float = cos(a) * 7.2 if k < 8 else lerpf(-w * 0.5 + 4.0, w * 0.5 - 4.0, ((k - 8) % 3) / 2.0)
		var z: float = sin(a) * minf(6.6, d * 0.5 - 1.2) if k < 8 else (d * 0.5 - 0.9) * (1.0 if k < 11 else -1.0)
		var at: Vector3 = _p(c, turn, x, z)
		if gen.decor.placed.all(func(o: Array) -> bool: return (o[1] as Transform3D).origin.distance_to(at) > 1.75):
			_put(c, turn, ["donica_a", "donica_b", "donica_d"][k % 3], x, z, PI * 0.5 - a if k < 8 else 0.0)


# --- Park ----------------------------------------------------------------------------------------------------------

func _park(c: Vector3, w: float, d: float, turn: float) -> void:
	var pond: bool = rng.randf() < 0.45
	_flat(c, turn, 0, 0, w, 3.0, C_GRAVEL, 0.026)
	_flat(c, turn, 0, 0, 3.0, d, C_GRAVEL, 0.027)
	for z: float in [-1.55, 1.55]:
		for sx: float in [-1.0, 1.0]:
			_flat(c, turn, sx * (w * 0.25 + 1.6), z, w * 0.5 - 3.2, 0.1, C_CURB, 0.05)
	_flat(c, turn, 0, 0, 9.6, 9.6, C_GRAVEL, 0.028)
	_put(c, turn, "oczko_wodne" if pond else "fontanna", 0, 0, 0.0, 1.5 if pond else 1.15, 0.03)
	_bench_ring(c, turn, 4.0, 4)
	var qx: float = (w * 0.5 + 1.5) * 0.5
	var qz: float = (d * 0.5 + 1.5) * 0.5
	var play: int = rng.randi_range(0, 3)
	var k: int = 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x: float = sx * maxf(qx, 7.4)
			var z: float = sz * maxf(qz, 3.2)
			if k == play and w * 0.5 - 1.5 > 9.0:   # plac zabaw w jednej ćwiartce
				_flat(c, turn, x + sx * 0.6, z + sz * 0.5, 7.4, 5.4, Color(0.78, 0.66, 0.46), 0.03)
				_put(c, turn, "hustawka", x - sx * 1.4, z + sz * 1.4, 0.0)
				_put(c, turn, "karuzela", x + sx * 2.6, z + sz * 0.2, 0.0)
				_put(c, turn, "bujak", x + sx * 0.6, z - sz * 0.8, 0.5)
			else:
				for t in 3:
					var a: float = TAU * t / 3.0 + rng.randf()
					var tx: float = x + cos(a) * 2.3
					var tz: float = z + sin(a) * 1.7
					if Vector2(tx - sx * (w * 0.5 - 4.0), tz - sz * 2.1).length() > 1.9:   # nie na ławce
						_tree(c, turn, tx, tz)
				_put(c, turn, ["stol_piknikowy", "rabata", "skala_a", "pien"][rng.randi_range(0, 3)], x, z, rng.randf() * TAU, 0.9)
			_put(c, turn, "lawka_a", sx * (w * 0.5 - 4.0), sz * 2.1, PI if sz > 0.0 else 0.0)
			_lamp(c, turn, sx * 6.0, sz * 2.0)
			for b in 3:
				_put(c, turn, CityDecor.BUSHES[rng.randi_range(0, CityDecor.BUSHES.size() - 1)], sx * (w * 0.5 - 0.7), sz * (2.4 + b * 1.5), rng.randf() * TAU, 0.7)
			k += 1
	_put(c, turn, "kosz_a", 2.2, 5.3, 0.0)
	_put(c, turn, "kosz_a", -2.2, -5.3, 0.0)


# --- Boisko --------------------------------------------------------------------------------------------------------

func _court(c: Vector3, w: float, d: float, turn: float) -> void:
	var cw: float = minf(w - 4.0, 24.0)
	var cd: float = minf(d - 5.0, 14.0)
	_flat(c, turn, 0, 0, cw + 1.6, cd + 1.6, C_COURT_B, 0.026)
	_flat(c, turn, 0, 0, cw, cd, C_COURT, 0.029)
	for q: Array in [[0, cd * 0.5 - 0.05, cw, 0.1], [0, -cd * 0.5 + 0.05, cw, 0.1], [cw * 0.5 - 0.05, 0, 0.1, cd], [-cw * 0.5 + 0.05, 0, 0.1, cd], [0, 0, 0.1, cd]]:
		_flat(c, turn, q[0], q[1], q[2], q[3], C_LINE, 0.032)
	for k in 20:   # koło na środku
		var a: float = TAU * k / 20.0
		gen._merge_box(Transform3D(Basis(Vector3.UP, turn + PI * 0.5 - a), _p(c, turn, cos(a) * 1.8, sin(a) * 1.8) + Vector3(0, 0.013, 0)), Vector3(0.6, 0.04, 0.1), C_LINE, false)
	for sx: float in [-1.0, 1.0]:
		var gx: float = sx * (cw * 0.5 - 0.1)
		_flat(c, turn, gx - sx * 1.6, 0, 0.1, 5.0, C_LINE, 0.032)
		for sz: float in [-1.0, 1.0]:
			_flat(c, turn, gx - sx * 0.8, sz * 2.5, 1.6, 0.1, C_LINE, 0.032)
			_solid(c, turn, gx, sz * 1.5, Vector3(0.12, 2.0, 0.12), 0.0, Color(0.95, 0.95, 0.95))
			_solid(c, turn, gx + sx * 0.9, sz * 1.5, Vector3(0.08, 1.2, 0.08), 0.0, Color(0.85, 0.85, 0.85))
		_solid(c, turn, gx, 0, Vector3(0.12, 0.12, 3.12), 2.0, Color(0.95, 0.95, 0.95))
		# Tablica do kosza nad bramką.
		_solid(c, turn, gx + sx * 0.5, 0, Vector3(0.14, 3.6, 0.14), 0.0, Color(0.3, 0.32, 0.36))
		_solid(c, turn, gx + sx * 0.1, 0, Vector3(0.06, 1.0, 1.6), 2.75, Color(0.96, 0.96, 0.94))
		gen._merge_box(Transform3D(Basis(Vector3.UP, turn), _p(c, turn, gx + sx * 0.06, 0) + Vector3(0, 3.05, 0)), Vector3(0.07, 0.42, 0.56), Color(0.85, 0.2, 0.15))
	for sz: float in [-1.0, 1.0]:   # trybunki i zieleń
		for x: float in [-4.6, 0.0, 4.6]:
			for row in 2:
				_solid(c, turn, x, sz * (cd * 0.5 + 1.15 + row * 0.55), Vector3(4.0, 0.42 * (row + 1), 0.5), 0.0, [Color(0.8, 0.5, 0.26), Color(0.7, 0.42, 0.22)][row])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_tree(c, turn, sx * (w * 0.5 - 1.3), sz * (d * 0.5 - 1.5), 0.75, 0.95)
			_lamp(c, turn, sx * 8.4, sz * (d * 0.5 - 0.8))
			_put(c, turn, "krzak_szeroki", sx * (w * 0.5 - 1.2), sz * (d * 0.5 - 4.4), 0.0, 0.8)
	_put(c, turn, "stojak_rowery", 8.0, d * 0.5 - 2.6, 0.0)
	_put(c, turn, "kosz_a", -8.0, d * 0.5 - 2.4, 0.0)


func view(n: int) -> Array:
	if n >= list.size():
		return []
	var q: Dictionary = list[n]
	var c: Vector3 = gen.on_ground(q["c"])
	return [c + Vector3(float(q["w"]) * 0.5 + 9.0, 11.0, float(q["d"]) * 0.5 + 9.0), c + Vector3(0, 0.5, 0)]
