class_name CityPaths
extends RefCounted
## Nawierzchnie o płynnych kształtach, malowane wprost na ziemi miasta (shaders/ground.gdshader): chodnik równej szerokości wzdłuż łuków ulic,
## podjazdy i dojścia od niego do działek, okrągłe place w parkach i alejki, które prowadzą do nich z ulicy.
##
## Każdy rodzaj to pole odległości do brzegu (co CELL metrów, ujemna = w środku). Kształty sklejają się płynnie (_join), więc podjazd
## rozszerza się przy ulicy, a alejka miękko wchodzi w plac. Dalej trzyma je jeden obrazek na całe miasto: nie ma żadnych dodatkowych siatek,
## a trawa i krzaki omijają to samo pole (finish -> CityGrass).

const M: float = WorldGenerator.M
const CELL: float = CityGrass.CELL
const RANGE: float = 2.0              ## tyle metrów od brzegu mieści obrazek
const FAR: float = 8.0
const BAND: float = 4.62              ## chodnik łuku od osi jezdni: kafel ulicy (4,5) i jego obrzeże
const SHOP_FRONT: float = 2.4         ## przed sklepami i zakładami chodnik jest szerszy o tyle
const CORNER: float = 0.6              ## zaokrąglenie rogów płyt
const WALK: float = 0.68              ## pół szerokości alejki
const ISLAND: float = 16.0            ## skrawek trawy zamknięty między chodnikami i mniejszy niż tyle [m2] jest wybrukowany
const TRIES: int = 6                  ## do tylu najbliższych miejsc przy ulicy szukamy drogi z placu

enum {STONE, GRAVEL, SAND}

var gen: WorldGenerator
var plazas: Array = []                ## [środek, promień]
var green: Dictionary = {}            ## moduły z zielenią dla wszystkich (CityDecor.park)
var _entries: Array = []              ## [punkt, kierunek do ulicy, szerokość, najdalej do ulicy]
var _arcs: Array = []                 ## [środek, promień, kierunek połowy, cosinus połowy kąta, początek, koniec, prostokąt]
var _field: Array[PackedFloat32Array] = []
var _lo: Vector2
var _w: int
var _d: int


func _init(generator: WorldGenerator) -> void:
	gen = generator
	_lo = gen.grass._lo
	_w = gen.grass._w
	_d = gen.grass._d
	for k in 3:
		var f := PackedFloat32Array()
		f.resize(_w * _d)
		f.fill(FAR)
		_field.append(f)


# --- Zgłaszanie (w trakcie budowy miasta) -----------------------------------------------------------------------------

## Okrągły plac żwirowy w parku (fontanna, klomb, pomnik).
func plaza(c: Vector3, r: float) -> void:
	var o := Vector2(c.x, c.z)
	_stamp(GRAVEL, Rect2(o, Vector2.ZERO).grow(r), func(p: Vector2) -> float: return p.distance_to(o) - r, 0.0)
	plazas.append([o, r])


## Plac zabaw: piasek o zaokrąglonych rogach.
func playground(c: Vector3, half: float) -> void:
	var o := Vector2(c.x, c.z)
	var inner: float = half - 1.5
	_stamp(SAND, Rect2(o, Vector2.ZERO).grow(half), func(p: Vector2) -> float:
		var q: Vector2 = (p - o).abs() - Vector2(inner, inner)
		return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - 1.5, 0.0)
	plazas.append([o, half])


## Wejście albo wjazd w punkcie `at`, `to_road` - w stronę ulicy. Zostanie z niego podjazd, gdy ulica idzie tam łukiem nie dalej niż `reach`.
func entry(at: Vector3, to_road: Vector3, width: float, reach: float = 1.0) -> void:
	_entries.append([Vector2(at.x, at.z), Vector2(to_road.x, to_road.z).normalized(), width, reach])


## Utwardzony plac w głębi zieleńca: wjazd od najbliższego łuku ulicy, żeby nie leżał jak kafelek na trawie.
func yard(m: Vector2i) -> void:
	var best: int = 99
	var way := Vector2i.ZERO
	for dv: Vector2i in WorldGenerator.DIRS.values():
		for k in range(1, 4):
			var n: Vector2i = m + dv * k
			if gen.curves.at.has(n):
				if k < best:
					best = k
					way = dv
				break
			if not gen.curves.corners.has(n):
				break
	if best < 99:
		var dir := Vector3(way.x, 0, way.y)
		entry(gen._center(m) + dir * (M * 0.5 - 0.2), dir, 4.4, M * 3.0)


# --- Pytania ------------------------------------------------------------------------------------------------------------

func paved(p: Vector2) -> bool:
	var x: int = floori((p.x - _lo.x) / CELL)
	var z: int = floori((p.y - _lo.y) / CELL)
	if x < 0 or z < 0 or x >= _w or z >= _d:
		return false
	var i: int = z * _w + x
	return minf(minf(_field[STONE][i], _field[GRAVEL][i]), _field[SAND][i]) < 0.1


# --- Budowa ---------------------------------------------------------------------------------------------------------------

func finish() -> void:
	for c: Dictionary in gen.curves.curves:
		for a: Array in c["arcs"]:
			_arcs.append(a)
			_stamp(STONE, a[6], func(p: Vector2) -> float: return _arc(a, p), 0.0)
	_fronts()
	for e: Array in _entries:
		_driveway(e)
	_connect_plazas()
	_fill_islands()
	_cover_grass()
	_paint()


## Odległość do chodnika jednego łuku.
static func _arc(a: Array, p: Vector2) -> float:
	var o: Vector2 = p - (a[0] as Vector2)
	var l: float = o.length()
	if l > 0.01 and o.dot(a[2]) / l >= float(a[3]):
		return absf(l - float(a[1])) - BAND
	return minf(p.distance_to(a[4]), p.distance_to(a[5])) - BAND


## Odległość do najbliższego chodnika łuku.
func _band(p: Vector2) -> float:
	var best: float = INF
	for a: Array in _arcs:
		if (a[6] as Rect2).grow(14.0).has_point(p):
			best = minf(best, _arc(a, p))
	return best


## Chodniki działek przy łuku: wąski klin między nimi a chodnikiem ulicy jest wybrukowany, a tam, gdzie działki się kończą, prowadzi łącznik.
func _fronts() -> void:
	for key: Vector3i in gen.walkways:
		var m := Vector2i(key.x, key.y)
		var dv: Vector2i = WorldGenerator.DIRS[key.z]
		if not gen.curves.at.has(m + dv):
			continue
		var shop: bool = gen._district_of(m) != WorldGenerator.SUBURBAN and not gen.suburb.lot_of.has(m)
		var d := Vector2(dv)
		var side := Vector2(-d.y, d.x)
		var out: float = SHOP_FRONT if shop else 0.35
		var deep: float = out + CORNER * 2.0          # zachodzi pod płyty działki, więc zaokrąglone rogi widać tylko od ulicy
		var c: Vector2 = gen._center2(m) + d * (M * 0.5 + out - deep * 0.5)
		var ends: Array[float] = [-M * 0.5, M * 0.5]
		for k in 2:
			var s: int = k * 2 - 1
			var ev := Vector2i(roundi(side.x * s), roundi(side.y * s))
			if gen.walkways.has(Vector3i(m.x + ev.x, m.y + ev.y, key.z)) or gen._type.get(m + ev, 0) == WorldGenerator.ROAD:
				ends[k] += s * CORNER * 1.2
				continue
			var from: Vector2 = gen._center2(m) + d * (M * 0.5 - 0.5) + side * s * (M * 0.5 - 0.9)
			var gap: float = _band(from)
			if gap > 1.0 and gap < 12.0:
				_line(STONE, from, from + _to_band(from) * (gap + 0.5), 0.9, 2.0)
		_box(STONE, c + side * (ends[0] + ends[1]) * 0.5, d, Vector2(deep * 0.5, (ends[1] - ends[0]) * 0.5), 2.2 if shop else 1.4)


## Kierunek do najbliższego chodnika łuku.
func _to_band(p: Vector2) -> Vector2:
	var g := Vector2(_band(p + Vector2(0.1, 0)) - _band(p - Vector2(0.1, 0)), _band(p + Vector2(0, 0.1)) - _band(p - Vector2(0, 0.1)))
	return -g.normalized()


func _driveway(e: Array) -> void:
	var at: Vector2 = e[0]
	var dir: Vector2 = e[1]
	var t: float = 0.0
	while not gen.curves.at.has(gen._module_at(Vector3(at.x + dir.x * t, 0, at.y + dir.y * t))):
		t += 0.25
		if t > float(e[3]):
			return
	var gap: float = _band(at)
	if gap == INF or gap < 0.05:
		return
	t = 0.0
	while t < 10.0 and _band(at + dir * t) > 0.0:   # prosto do ulicy, a gdy łuk ucieka za daleko - najkrótszą drogą
		t += 0.25
	if t >= 10.0:
		dir = _to_band(at)
		t = gap
	_box(STONE, at + dir * (t + 0.2) * 0.5, dir, Vector2((t + 0.6) * 0.5, float(e[2]) * 0.5), 0.9)


# --- Alejki ------------------------------------------------------------------------------------------------------------------

## Od każdego placu najkrótszą drogą do ulicy albo do alejki, która już tam prowadzi. Omija drzewa, ławki, domy i cudze ogrody.
func _connect_plazas() -> void:
	var open: Dictionary = green.duplicate()
	open.merge(gen.curves.corners)
	open.merge(gen.curves.at)
	var things: Dictionary = {}      # moduł -> [[punkt, promień]]
	for o: Array in gen.decor.placed:
		var q: Vector3 = (o[1] as Transform3D).origin
		var m: Vector2i = gen._module_at(q)
		if open.has(m) and not CityDecorCatalog.DATA[o[0]]["kind"] in ["grass", "flat"]:
			var b: AABB = CityDecorCatalog.box(o[0], "hit")
			if not things.has(m):
				things[m] = []
			things[m].append([Vector2(q.x, q.z), clampf(maxf(b.size.x, b.size.z) * 0.5, 0.2, 2.2) + WALK])
	var by_module: Dictionary = {}
	for p: Array in plazas:
		by_module[gen._module_at(Vector3(p[0].x, 0, p[0].y))] = p
	var seen: Dictionary = {}
	for start: Vector2i in by_module:
		if seen.has(start) or not open.has(start):
			continue
		var group: Array[Vector2i] = [start]      # park = stykające się moduły zieleni
		seen[start] = true
		var k: int = 0
		while k < group.size():
			for dv: Vector2i in WorldGenerator.DIRS.values():
				var n: Vector2i = group[k] + dv
				if open.has(n) and not seen.has(n) and group.size() < 80:
					seen[n] = true
					group.append(n)
			k += 1
		_connect_group(group, by_module, things)


func _connect_group(group: Array[Vector2i], by_module: Dictionary, things: Dictionary) -> void:
	var lo := group[0]
	var hi := group[0]
	for m: Vector2i in group:
		lo = lo.min(m)
		hi = hi.max(m)
	var grid := AStarGrid2D.new()
	var a: Vector2i = _cell(gen._center2(lo) - Vector2(M, M) * 0.5)
	var b: Vector2i = _cell(gen._center2(hi) + Vector2(M, M) * 0.5)
	grid.region = Rect2i(a, b - a + Vector2i.ONE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region, true)
	var mine: Array = []
	for m: Vector2i in group:
		if by_module.has(m):
			mine.append(by_module[m])
		var c0: Vector2i = _cell(gen._center2(m) - Vector2(M, M) * 0.5 + Vector2(0.1, 0.1))
		for x in range(c0.x, c0.x + roundi(M / CELL)):
			for z in range(c0.y, c0.y + roundi(M / CELL)):
				if gen.grass._cover[z * _w + x] <= 6:      # trawa i niskie płyty
					grid.set_point_solid(Vector2i(x, z), false)
	for m: Vector2i in group:
		for t: Array in things.get(m, []):
			if not mine.any(func(p: Array) -> bool: return (p[0] as Vector2).distance_to(t[0]) < float(p[1])):
				_disc(grid, t[0], t[1], true)
	for p: Array in mine:
		_disc(grid, p[0], p[1], false)
	# Dokąd: brzeg chodnika przy prostych ulicach i przy łukach.
	var goals: Array[Vector2] = []
	for m: Vector2i in group:
		var on_curve: bool = gen.curves.at.has(m)
		for d: int in WorldGenerator.DIRS:
			var dv: Vector2i = WorldGenerator.DIRS[d]
			if not on_curve and gen._type.get(m + dv, 0) == WorldGenerator.ROAD and not gen.curves.at.has(m + dv):
				goals.append(gen._center2(m) + Vector2(dv) * (M * 0.5 - 0.3))
	for c: Dictionary in gen.curves.curves:
		if not group.has(c["mods"][0]):
			continue
		var s: float = 2.0
		while s < float(c["cum"][-1]):
			var q: Array = RoadCurves.sample(c, s)
			for k: float in [-1.0, 1.0]:
				goals.append((q[0] as Vector2) + (q[1] as Vector2).orthogonal() * k * (BAND + 0.5))
			s += 3.0
	goals = goals.filter(func(p: Vector2) -> bool: return grid.is_in_boundsv(_cell(p)) and not grid.is_point_solid(_cell(p)))
	var street: Array[Vector2] = goals.duplicate()
	var nearest := func(p: Array) -> float:
		var best: float = 9999.0
		for g: Vector2 in street:
			best = minf(best, g.distance_to(p[0]))
		return best
	mine.sort_custom(func(p: Array, q: Array) -> bool: return nearest.call(p) < nearest.call(q))
	for k in mine.size():
		var from: Vector2 = mine[k][0]
		if goals.is_empty():           # podwórko zamknięte domami: alejki łączą tylko place między sobą
			goals.append(from)
			continue
		goals.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.distance_squared_to(from) < q.distance_squared_to(from))
		var best: Array[Vector2i] = []
		for g in mini(TRIES, goals.size()):
			var way: Array[Vector2i] = grid.get_id_path(_cell(from), _cell(goals[g]))
			if way.size() > 1 and (best.is_empty() or way.size() < best.size()):
				best = way
		if best.is_empty():
			goals.append(from)
			continue
		for i in best.size():          # dalej jest już chodnik
			if _field[STONE][best[i].y * _w + best[i].x] < -0.3 and i > 2:
				best.resize(i + 1)
				break
		var line: PackedVector2Array = _smooth(best, float(mine[k][1]))
		var gap: float = _band(line[-1])
		if gap > 0.0 and gap < 2.0:
			line.append(line[-1] + _to_band(line[-1]) * (gap + 0.9))
		for i in range(1, line.size()):
			_line(GRAVEL, line[i - 1], line[i], WALK, 0.9 if i == 1 or i == line.size() - 1 else 0.3)
		for i in range(0, line.size(), 4):
			goals.append(line[i])
		goals.append(from)


## Kratka po kratce -> miękka linia.
func _smooth(way: Array[Vector2i], r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var skip: int = maxi(0, int((r - 0.8) / CELL / 1.2))         # plac sam jest już wyłożony
	skip = mini(skip, way.size() - 2)
	for i in range(skip, way.size() - 1, 5):
		pts.append(_point(way[i]))
	pts.append(_point(way[-1]))
	for turn in 2:
		var out := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			out.append(pts[i].lerp(pts[i + 1], 0.25))
			out.append(pts[i].lerp(pts[i + 1], 0.75))
		out.append(pts[-1])
		pts = out
	return pts


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - _lo) / CELL).floor())


func _point(c: Vector2i) -> Vector2:
	return _lo + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _disc(grid: AStarGrid2D, at: Vector2, r: float, solid: bool) -> void:
	var c: Vector2i = _cell(at)
	var n: int = ceili(r / CELL)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			if Vector2(x, z).length() * CELL <= r and grid.is_in_boundsv(c + Vector2i(x, z)):
				grid.set_point_solid(c + Vector2i(x, z), solid)


# --- Pole -----------------------------------------------------------------------------------------------------------------------

func _line(kind: int, a: Vector2, b: Vector2, half: float, soft: float) -> void:
	_stamp(kind, Rect2(a, Vector2.ZERO).expand(b).grow(half), func(p: Vector2) -> float:
		return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - half, soft)


## Prostokąt o zaokrąglonych rogach: `along` - kierunek pierwszego boku, `half` - połowy boków.
func _box(kind: int, c: Vector2, along: Vector2, half: Vector2, soft: float) -> void:
	var round_by: float = minf(CORNER, minf(half.x, half.y))
	_stamp(kind, Rect2(c, Vector2.ZERO).grow(half.length()), func(p: Vector2) -> float:
		var o: Vector2 = p - c
		var q: Vector2 = Vector2(absf(o.dot(along)), absf(o.cross(along))) - half + Vector2(round_by, round_by)
		return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - round_by, soft)


## Dokłada kształt do pola; `soft` - promień, na którym skleja się z tym, co już jest.
func _stamp(kind: int, rect: Rect2, shape: Callable, soft: float) -> void:
	rect = rect.grow(RANGE + soft)
	var a: Vector2i = _cell(rect.position).max(Vector2i.ZERO)
	var b: Vector2i = _cell(rect.end).min(Vector2i(_w - 1, _d - 1))
	var f: PackedFloat32Array = _field[kind]
	_field[kind] = PackedFloat32Array()         # bez kopii przy zapisie
	for z in range(a.y, b.y + 1):
		var y: float = _lo.y + (z + 0.5) * CELL
		var i: int = z * _w + a.x
		for x in range(a.x, b.x + 1):
			var d: float = shape.call(Vector2(_lo.x + (x + 0.5) * CELL, y))
			var old: float = f[i]
			if soft > 0.0 and absf(d - old) < soft:
				var h: float = (soft - absf(d - old)) / soft
				d = minf(d, old) - h * h * soft * 0.25
			if d < old:
				f[i] = d
			i += 1
	_field[kind] = f


## Małe skrawki trawy między chodnikiem ulicy a chodnikiem działek znikają, zostają tylko porządne trawniki.
func _fill_islands() -> void:
	var f: PackedFloat32Array = _field[STONE]
	_field[STONE] = PackedFloat32Array()
	var most: int = int(ISLAND / (CELL * CELL))
	var seen := PackedByteArray()
	seen.resize(f.size())
	for i in f.size():
		if seen[i] != 0 or f[i] < 0.0 or f[i] >= CELL * 1.5:      # zaczynamy przy brzegu chodnika
			continue
		var spot := PackedInt32Array([i])
		seen[i] = 1
		var k: int = 0
		var big: bool = false
		while k < spot.size() and not big:
			var at: int = spot[k]
			k += 1
			for n: int in [at - 1, at + 1, at - _w, at + _w]:
				if n < 0 or n >= f.size() or f[n] < 0.0:
					continue
				if seen[n] == 2:
					big = true             # dalszy ciąg trawnika, który już znamy
				elif seen[n] == 0:
					seen[n] = 1
					spot.append(n)
			big = big or spot.size() > most
		if big:
			for at: int in spot:
				seen[at] = 2
			continue
		for at: int in spot:
			f[at] = -0.5
	# Szew, na którym dwa chodniki tylko się stykają, nie jest brzegiem - bez krawężnika na środku.
	for i in range(_w + 1, f.size() - _w - 1):
		if f[i] < 0.0 and f[i] > -0.3 and f[i - 1] < 0.0 and f[i + 1] < 0.0 and f[i - _w] < 0.0 and f[i + _w] < 0.0 \
				and f[i - _w - 1] < 0.0 and f[i - _w + 1] < 0.0 and f[i + _w - 1] < 0.0 and f[i + _w + 1] < 0.0:
			f[i] = -0.3
	_field[STONE] = f


## Na nawierzchni nic nie rośnie.
func _cover_grass() -> void:
	var cover: PackedByteArray = gen.grass._cover
	gen.grass._cover = PackedByteArray()
	var s: PackedFloat32Array = _field[STONE]
	var g: PackedFloat32Array = _field[GRAVEL]
	var q: PackedFloat32Array = _field[SAND]
	for i in s.size():
		if cover[i] == 0 and (s[i] < 0.2 or g[i] < 0.2 or q[i] < 0.2):
			cover[i] = 1
	gen.grass._cover = cover


func _paint() -> void:
	var data := PackedByteArray()
	data.resize(_w * _d * 4)
	data.fill(255)
	for k in 3:
		var f: PackedFloat32Array = _field[k]
		for i in f.size():
			if f[i] < RANGE:
				data[i * 4 + k] = clampi(roundi((f[i] / RANGE * 0.5 + 0.5) * 255.0), 0, 255)
	var mat: ShaderMaterial = gen.terrain._material()
	mat.set_shader_parameter("paths", ImageTexture.create_from_image(Image.create_from_data(_w, _d, false, Image.FORMAT_RGBA8, data)))
	mat.set_shader_parameter("paths_at", Vector4(_lo.x, _lo.y, 1.0 / (_w * CELL), 1.0 / (_d * CELL)))
