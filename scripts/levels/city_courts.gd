class_name CityCourts
extends RefCounted
## Podwórka w środku śródmiejskich kwartałów. Wszystkie stykające się moduły (9 x 9 m) to jedno założenie: alejki z krawężnikiem łączą
## środki modułów i wychodzą na przejścia do ulicy, między nimi są trawniki z drzewami, a w środku co drugiego modułu coś się dzieje:
## klomb, plac zabaw, fontanna, boisko do kosza, piknik. Pod ścianami żywopłoty, w jednym kącie śmietniki.

const M: float = WorldGenerator.M
const HALF: float = M * 0.5
const PATH: float = 1.05                 ## pół szerokości alejki [m]
const C_PATH := Color(0.70, 0.63, 0.52)
const C_CURB := Color(0.80, 0.78, 0.73)
const C_SAND := Color(0.76, 0.63, 0.42)
const C_COURT := Color(0.62, 0.33, 0.24)
const C_LINE := Color(0.93, 0.92, 0.88)
## Atrakcja -> pół boku utwardzonego środka. Kolejność = kolejność w kwartale, potem od nowa bez dużych.
const SPOTS: Dictionary = {"zabaw": 3.6, "klomb": 2.9, "fontanna": 3.1, "kosz": 3.6, "piknik": 2.6, "pomnik": 2.7}
const ONCE: Array[String] = ["zabaw", "fontanna", "kosz", "pomnik"]
const TREE_SETS: Array = [["drzewo_lipa", "drzewo_klon"], ["drzewo_klon", "drzewo_brzoza"], ["drzewo_dab", "drzewo_lipa"], ["drzewko_wisnia", "drzewo_brzoza"]]

var gen: WorldGenerator
var decor: CityDecor
var rng := RandomNumberGenerator.new()
var plan: Dictionary = {}                ## moduł -> {spot, trees, bins}


func _init(generator: WorldGenerator) -> void:
	gen = generator
	decor = gen.decor
	rng.seed = gen.seed_value * 53 + 17


## Woła się raz, gdy wiadomo, które moduły zostały puste.
func plan_all(free: Array) -> void:
	var left: Dictionary = {}
	for m: Vector2i in free:
		left[m] = true
	free.sort()
	for start: Vector2i in free:
		if not left.has(start):
			continue
		left.erase(start)
		var group: Array = [start]
		var i: int = 0
		while i < group.size():
			for d: Vector2i in WorldGenerator.DIRS.values():
				var n: Vector2i = group[i] + d
				if left.has(n):
					left.erase(n)
					group.append(n)
			i += 1
		group.sort()
		var deck: Array = SPOTS.keys()
		var shift: int = rng.randi_range(0, deck.size() - 1)
		var trees: Array = TREE_SETS[rng.randi_range(0, TREE_SETS.size() - 1)]
		var next: int = 0
		var used: Dictionary = {}
		var bins: int = rng.randi_range(0, group.size() - 1)
		for k in group.size():
			var m: Vector2i = group[k]
			var spot: String = ""
			if (m.x + m.y) % 2 == 0 or group.size() == 1:       # szachownica: atrakcje nie stoją obok siebie
				for guard in deck.size():
					spot = deck[(shift + next) % deck.size()]
					next += 1
					if not (spot in ONCE and used.has(spot)):
						break
				used[spot] = true
			plan[m] = {"spot": spot, "trees": trees, "bins": k == bins}


func build(m: Vector2i) -> void:
	var info: Dictionary = plan[m]
	var c: Vector3 = gen._center(m)
	var spot: String = info["spot"]
	var h: float = SPOTS.get(spot, PATH + 0.35)
	var arms: Array[Vector3] = []
	var walls: Array[Vector3] = []
	for d: Vector2i in WorldGenerator.DIRS.values():
		var dir := Vector3(d.x, 0, d.y)
		if plan.has(m + d) or gen._type.get(m + d, WorldGenerator.EMPTY) == WorldGenerator.PASSAGE:
			arms.append(dir)
		else:
			walls.append(dir)
	_pave(c, h, arms, {"zabaw": C_SAND, "kosz": C_COURT}.get(spot, C_PATH))
	var spots: Array = [[Vector2.ZERO, h * 1.15]]
	for a: Vector3 in arms:                                     # alejki zostają wolne
		for k in 3:
			var p: Vector3 = a * (h + 0.4 + k * 1.2)
			spots.append([Vector2(p.x, p.z), PATH + 0.1])
	_middle(c, spot, h, arms, walls)
	_edges(c, walls, spots, info["bins"])
	_lawns(c, h, info["trees"], spots, walls)


# --- Nawierzchnia ----------------------------------------------------------------------------------

func _slab(c: Vector3, size: Vector2, color: Color) -> void:
	gen._flat_box(c, size, color, 0.03)
	gen.add_paved(Rect2(Vector2(c.x, c.z) - size * 0.5, size))


## Środek i ramiona nie nachodzą na siebie, więc nic tu nie mruga; krawężnik biegnie obok płyty, nie pod nią.
func _pave(c: Vector3, h: float, arms: Array[Vector3], color: Color) -> void:
	_slab(c, Vector2(h, h) * 2.0, color)
	var long: float = HALF - h
	for d: Vector2i in WorldGenerator.DIRS.values():
		var a := Vector3(d.x, 0, d.y)
		var side := Vector3(-a.z, 0, a.x)
		if a in arms:
			_slab(c + a * (h + long * 0.5), _flat(a * long + side * PATH * 2.0), C_PATH)
			for s: float in [-1.0, 1.0]:
				_curb(c + a * (h + 0.12 + (long - 0.12) * 0.5) + side * s * (PATH + 0.06), a * (long - 0.12) + side * 0.12)
				var rest: float = h - PATH
				_curb(c + a * (h + 0.06) + side * s * (PATH + rest * 0.5), a * 0.12 + side * rest)
		else:
			_curb(c + a * (h + 0.06), a * 0.12 + side * h * 2.0)


func _curb(at: Vector3, size: Vector3) -> void:
	var f: Vector2 = _flat(size)
	gen._visual_box(at + Vector3(0, 0.04, 0), Vector3(f.x, 0.08, f.y), 0.0, C_CURB)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(absf(v.x), absf(v.z))


# --- Środek modułu ---------------------------------------------------------------------------------

func _middle(c: Vector3, spot: String, h: float, arms: Array[Vector3], walls: Array[Vector3]) -> void:
	var up := Vector3(0, 0.03, 0)
	var turn: float = PI * 0.5 * rng.randi_range(0, 3)
	var at := func(x: float, z: float) -> Vector3:
		return c + up + Vector3(x, 0, z).rotated(Vector3.UP, turn)
	match spot:
		"klomb", "fontanna", "pomnik":
			decor.put({"klomb": "rabata", "fontanna": "fontanna", "pomnik": "pomnik"}[spot], c + up, turn)
			for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:      # ławki w rogach, przodem do środka
				if rng.randf() < 0.75:
					var p := Vector3(s.x, 0, s.y) * (h - 0.62)
					decor.put("lawka_a", c + up + p, atan2(-p.x, -p.z))
		"zabaw":
			decor.put("hustawka", at.call(-1.5, -2.5), turn)
			decor.put("zjezdzalnia", at.call(2.6, 0.9), turn)
			decor.put("piaskownica", at.call(-2.3, 2.3), turn)
			decor.put("karuzela", at.call(0.2, 0.2), turn)
			decor.put("bujak", at.call(2.6, -2.6), turn + 0.4)
		"kosz":
			# Kosz stoi od ściany, z liniami do rzutów; gdy alejki idą na cztery strony, odsuwa się od nich w bok.
			var back: Vector3 = walls[0] if not walls.is_empty() else arms[0]
			var side := Vector3(-back.z, 0, back.x)
			var shift: Vector3 = side * (1.9 if walls.is_empty() else 0.0)
			decor.put("kosz_boisko", c + up + back * (h - 0.35) + shift, atan2(-back.x, -back.z))
			if walls.is_empty():
				return
			for s: float in [-1.0, 1.0]:
				_line(c + back * (h - 1.9) + side * s * 1.2, back * 3.4 + side * 0.08)
			_line(c + back * (h - 3.64), side * 2.48 + back * 0.08)
			_line(c - back * (h - 0.3), side * (h - 0.3) * 2.0 + back * 0.08)
			decor.put("lawka_b", c + up + side * (h - 0.5) - back * 1.8, atan2(-side.x, -side.z))
		"piknik":
			decor.put("stol_piknikowy", at.call(-1.2, -0.9), turn + 0.08)
			decor.put("stol_piknikowy", at.call(1.2, 0.9), turn - 0.06)
			decor.put("grill_a", at.call(1.6, -1.8), turn)
			decor.put("kosz_a", at.call(-2.0, 1.9), turn)
		_:
			if arms.is_empty():
				return
			# Zwykły odcinek alejki: lampa na trawie przy krawężniku, ławka po drugiej stronie.
			var a: Vector3 = arms[rng.randi_range(0, arms.size() - 1)]
			var s := Vector3(-a.z, 0, a.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			gen.lamps.add(gen.on_ground(c + (a + s) * (h + 0.45)), atan2(-s.x, -s.z), 1)
			decor.put("lawka_a", c + a * 2.9 - s * (PATH + 0.52), atan2(s.x, s.z))
			decor.put("kosz_a", c + a * 1.75 - s * (PATH + 0.5), atan2(s.x, s.z))


func _line(at: Vector3, size: Vector3) -> void:
	gen._visual_box(at + Vector3(0, 0.035, 0), Vector3(absf(size.x), 0.02, absf(size.z)), 0.0, C_LINE)


# --- Brzegi i trawniki -----------------------------------------------------------------------------

## Pod ścianami żywopłot; w jednym module kwartału zamiast niego śmietniki na wybrukowanym pasku.
func _edges(c: Vector3, walls: Array[Vector3], spots: Array, bins: bool) -> void:
	for w: Vector3 in walls:
		var side := Vector3(-w.z, 0, w.x)
		var row: Vector3 = w * (HALF - 0.75)
		if bins:
			bins = false
			_slab(c + w * (HALF - 0.8), _flat(w * 1.5 + side * 6.0), Color(0.6, 0.6, 0.6))
			decor.put("recykling", c + row - side * 1.0 + Vector3(0, 0.03, 0), atan2(-w.x, -w.z))
			decor.put("kontener_smieci", c + row + side * 2.0 + Vector3(0, 0.03, 0), atan2(-w.x, -w.z))
			for k in 5:
				var q: Vector3 = row + side * (k - 2) * 1.3
				spots.append([Vector2(q.x, q.z), 1.0])
			continue
		if rng.randf() < 0.3:
			continue
		var kind: String = "zywoplot_a" if rng.randf() < 0.5 else "zywoplot_b"
		for k in 3:
			var p: Vector3 = row + side * (k - 1) * 2.42
			if decor.is_clear(c + p, 1.2):
				decor.put(kind, c + p, atan2(side.x, side.z))
				spots.append([Vector2(p.x, p.z), 1.25])


func _lawns(c: Vector3, h: float, trees: Array, spots: Array, walls: Array[Vector3]) -> void:
	var lo: float = maxf(h, PATH) + 0.55
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var tall: bool = rng.randf() < (0.55 if h < 2.0 else 0.35)
		if tall:
			var r: float = rng.randf_range(maxf(lo, 2.6), maxf(lo, 2.6) + 0.5)
			var p := Vector2(s.x * minf(r, 3.7), s.y * minf(r, 3.7))
			var by_wall: bool = walls.any(func(w: Vector3) -> bool: return w.x * s.x + w.z * s.y > 0.0)      # korona dużego drzewa weszłaby w budynek
			if by_wall:
				p = Vector2(s.x, s.y) * clampf(lo, 2.2, 2.9)
			if _fits(p, 0.45, spots):
				spots.append([p, 0.7])
				decor.put(["drzewko_wisnia", "drzewko_male", "drzewko_owocowe"][rng.randi_range(0, 2)] if by_wall else trees[rng.randi_range(0, 1)], c + Vector3(p.x, 0, p.y), rng.randf() * TAU, rng.randf_range(0.8, 1.05))
		for k in rng.randi_range(2, 4):
			for attempt in 5:
				var q := Vector2(s.x * rng.randf_range(minf(PATH + 0.5, 4.0), 4.2), s.y * rng.randf_range(minf(PATH + 0.5, 4.0), 4.2))
				var low: bool = k > 0
				if maxf(absf(q.x), absf(q.y)) < h + 0.35 or not _fits(q, 0.3 if low else 0.6, spots):
					continue
				spots.append([q, 0.3 if low else 0.6])
				var name: String = ["laka", "laka", "trawa_a", "trawa_c"][rng.randi_range(0, 3)] if low else ["krzak_kwitnacy", "krzak_kula", "krzak_szeroki"][rng.randi_range(0, 2)]
				decor.put(name, c + Vector3(q.x, 0, q.y), rng.randf() * TAU, rng.randf_range(0.85, 1.15))
				break


static func _fits(p: Vector2, r: float, spots: Array) -> bool:
	return spots.all(func(s: Array) -> bool: return p.distance_to(s[0]) > r + float(s[1]))
