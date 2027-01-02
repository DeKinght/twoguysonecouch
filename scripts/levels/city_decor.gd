class_name CityDecor
extends RefCounted
## Dekoracje miasta (modele z tools/decor, dane w CityDecorCatalog): mała architektura przy krawężnikach,
## parki i skwery, podwórka śródmieścia, rzeczy na placach zakładów.
##
## Rzeczy "knock" trafiają do GardenProps - auta je wybijają, gracze mogą podnieść, zatrzymują pieszo.
## "hard" stoją na stałe (kolizja), "flat" są bez kolizji. Losowanie ma własne ziarno, więc
## dekoracje nie zmieniają układu miasta, a u wszystkich graczy są takie same.
##
## Przy ulicy rzeczy stoją w pasie między krawężnikiem a linią marszu pieszych (jak latarnie);
## przed bramami, drzwiami, wjazdami i tuż przy skrzyżowaniach nic nie stawiamy.

const M: float = WorldGenerator.M
const BAND: Vector2 = Vector2(3.75, 5.02)  ## [m] od osi ulicy: pas na rzeczy - zza krawężnika (3,3) do linii marszu pieszych
const TREE_LINE: float = 4.3               ## drzewko z kratą (krata mieści się na chodniku)
const CURB: float = 4.2             ## [m] od osi ulicy: środek pasa na małą architekturę
const CORNER: float = 3.98          ## [m] od osi obu ulic: słupek z nazwami na rogu
const CLEAR_CELL: float = 6.0
const ADS: int = 24                 ## ile reklam jest w atlasie (tools/textures/billboards_layout.py, ORDER)
## Płaskie dachy, na których mieści się billboard: [środek x, wysokość dachu, przód tablicy] w układzie budynku (front = -Z).
const ROOF_ADS: Dictionary = {"pawilony": Vector3(-3.67, 4.0, -2.2), "pawilony_pietrowe": Vector3(-3.67, 7.2, -2.45), "supermarket": Vector3(0.0, 5.4, -6.0),
		"warsztat": Vector3(0.14, 4.2, -2.74), "biuro_zakladowe_male": Vector3(-0.13, 6.5, -2.5)}
const ROOF_CHANCE: float = 0.6
const TREES: Array[String] = ["drzewo_dab", "drzewo_klon", "drzewo_lipa", "drzewo_brzoza", "drzewo_topola",
		"drzewo_wierzba", "drzewo_swierk", "drzewo_sosna"]
const YOUNG: Array[String] = ["drzewko_male", "drzewko_owocowe", "drzewko_wisnia", "drzewko_cyprys", "drzewko_swierk"]
const BUSHES: Array[String] = ["krzak_kula", "krzak_szeroki", "krzak_kwitnacy", "krzak_wysoki", "krzak_jalowiec"]
const GRASS: Array[String] = ["trawa_a", "trawa_b", "trawa_c"]
const ROCKS: Array[String] = ["skala_a", "skala_b", "skala_c", "skala_d"]

## Co stoi przy krawężniku: [nazwa, waga, przodem do: 1 chodnika / -1 jezdni / 0 wzdłuż ulicy].
const STREET: Dictionary = {
	WorldGenerator.COMMERCIAL: [["lawka_a", 2.0, 1], ["lawka_b", 1.0, 1], ["kosz_a", 2.0, 1], ["parkometr", 2.0, -1], ["hydrant", 1.0, -1],
			["skrzynka_pocztowa", 1.0, 1], ["gazetomat", 1.2, 1], ["budka_telefoniczna", 0.6, 1], ["slup_ogloszeniowy", 0.7, 1],
			["donica_a", 1.4, 1], ["donica_b", 1.2, 1], ["potykacz_a", 0.6, 0], ["potykacz_b", 0.6, 0], ["znak_zakaz", 1.0, 0],
			["znak_uwaga", 0.8, 0], ["worki_smieci", 0.8, 1], ["kosz_b", 0.7, 1], ["szafka_energetyczna", 0.5, 1],
			["automat", 0.5, 1], ["wozek_hotdog", 0.4, 1], ["pacholek", 1.0, 1], ["przystanek", 0.7, 1]],
	WorldGenerator.SUBURBAN: [["hydrant", 1.2, -1], ["skrzynka_pocztowa", 0.6, 1], ["kosz_a", 0.7, 1], ["znak_30", 0.9, 0], ["znak_uwaga", 0.8, 0],
			["szafka_energetyczna", 0.7, 1], ["lawka_a", 0.7, 1], ["donica_b", 0.5, 1], ["worki_smieci", 0.3, 1], ["przystanek", 0.35, 1]],
	WorldGenerator.INDUSTRIAL: [["szafka_energetyczna", 1.2, 1], ["barierka", 1.0, -1], ["hydrant", 1.0, -1], ["kosz_b", 1.0, 1], ["worki_smieci", 1.2, 1],
			["znak_zakaz", 1.0, 0], ["znak_30", 0.8, 0], ["znak_uwaga", 0.8, 0], ["pacholek_drogowy", 1.0, 1], ["skrzynki", 0.5, 1], ["opony", 0.4, 1], ["przystanek", 0.3, 1]],
}
## Szansa na rzecz w jednym miejscu (dwa na stronę każdego modułu ulicy) i na drzewo zamiast niej.
const FILL: Dictionary = {WorldGenerator.COMMERCIAL: 0.62, WorldGenerator.SUBURBAN: 0.28, WorldGenerator.INDUSTRIAL: 0.34}
const TREE_CHANCE: Dictionary = {WorldGenerator.COMMERCIAL: 0.45, WorldGenerator.SUBURBAN: 0.6, WorldGenerator.INDUSTRIAL: 0.12}

var gen: WorldGenerator
var rng := RandomNumberGenerator.new()
var _clear: Dictionary = {}     ## komórka -> [[x, z, promień]] - przejścia i wjazdy, których nie zastawiamy
var _last: String = ""
var toys: int = 0
var placed: Array = []          ## [nazwa, transform] wszystkich postawionych rzeczy (testy)
var _ads: Array = []            ## numery reklam w wylosowanej kolejności
var _ads_up: Dictionary = {}    ## numer reklamy -> gdzie już wisi [Vector3, ...]
var _ad_rng := RandomNumberGenerator.new()


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 31 + 991
	_ad_rng.seed = gen.seed_value * 67 + 5
	_ads = range(ADS)
	for i in range(ADS - 1, 0, -1):
		var k: int = _ad_rng.randi_range(0, i)
		var keep: int = _ads[i]
		_ads[i] = _ads[k]
		_ads[k] = keep


# --- Stawianie -------------------------------------------------------------------------------------

## Jedna dekoracja: środek podstawy w `at`, przód w stronę `yaw` (lokalne +Z).
func put(name: String, at: Vector3, yaw: float, s: float = 1.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)
	var kind: String = CityDecorCatalog.DATA[name]["kind"]
	if name.begins_with("billboard"):
		gen.marks[CityDecorCatalog.mark_key(at)] = Vector2i(_next_ad(at), 0)
	if name in PlayToy.TOYS:
		_toy(name, at, yaw)
	if ParkBench.KINDS.has(name):
		_bench(name, at, yaw)
	if kind == "knock":
		gen.props.add(prop_type(name), t)
		placed.append([name, t])
		return
	var path: String = CityDecorCatalog.path(name)
	gen._add(path, t)
	placed.append([name, t])
	if kind == "hard" or kind == "tree":
		var hit: AABB = CityDecorCatalog.box(name, "hit")
		gen._box_collider(at + t.basis * hit.get_center(), hit.size * s, yaw)


## Reklama na nowy billboard: ta, której jest najmniej, a przy remisie ta, której najbliższa kopia wisi najdalej.
func _next_ad(at: Vector3) -> int:
	var best: int = 0
	var best_score: float = INF
	for n: int in _ads:
		var near: float = 400.0
		for p: Vector3 in _ads_up.get(n, []):
			near = minf(near, p.distance_to(at))
		var score: float = (_ads_up.get(n, []) as Array).size() * 100.0 - near + (10000.0 if near < 120.0 else 0.0)
		if score < best_score:
			best_score = score
			best = n
	if not _ads_up.has(best):
		_ads_up[best] = []
	(_ads_up[best] as Array).append(at)
	return best


## Tabliczka z nazwami obu ulic na jednym z rogów skrzyżowania.
func crossing(m: Vector2i) -> void:
	var c: Vector3 = gen._center(m)
	for k in 4:
		var turn: int = (absi(hash(m)) + k) % 4
		var at: Vector3 = c + Vector3(CORNER if turn < 2 else -CORNER, 0, CORNER if turn % 2 == 0 else -CORNER)
		if not _free_street(at, 0.25):
			continue
		gen.marks[CityDecorCatalog.mark_key(at)] = Vector2i(gen.streets.number(m, true), gen.streets.number(m, false))
		put("znak_ulica", at, 0.0)
		keep_clear(at, 0.3)
		return


## Billboard na płaskim dachu niskiego sklepu albo warsztatu, frontem do ulicy.
func roof_ad(building: String, b: Basis, pos: Vector3, rot: float) -> void:
	if not ROOF_ADS.has(building) or not gen.city_rect().has_point(Vector2(pos.x, pos.z)) or _ad_rng.randf() > ROOF_CHANCE:
		return
	var at: Vector3 = pos + b * (ROOF_ADS[building] as Vector3)
	at.y += gen.ground_y(pos) - gen.ground_y(at)      # dach jest równy, a put() dodaje wysokość ziemi w tym miejscu
	put("billboard_dach", at, rot + PI)


## Zabawka na placu zabaw, na której da się bawić (PlayToy). Ta sama nazwa węzła u wszystkich graczy.
func _toy(name: String, at: Vector3, yaw: float) -> void:
	var toy: PlayToy = PlayToy.make(name)
	toy.name = "Zabawka%d" % toys
	toys += 1
	if CityDecorCatalog.DATA[name]["kind"] == "knock":
		toy.props = gen.props
		toy.slot = gen.props.count()      # zaraz dojdzie jako następna
	toy.transform = Transform3D(Basis(Vector3.UP, yaw), gen.on_ground(at))
	gen.add_child(toy)


## Ławka, na której da się usiąść (ParkBench).
func _bench(name: String, at: Vector3, yaw: float) -> void:
	var b: ParkBench = ParkBench.of(name)
	b.props = gen.props
	b.slot = gen.props.count()
	b.name = "Lawka%d" % b.slot
	b.transform = Transform3D(Basis(Vector3.UP, yaw), gen.on_ground(at))
	gen.add_child(b)


## Rodzaj rzeczy w GardenProps (raz na model).
func prop_type(name: String) -> String:
	return define_prop(gen, name)


static func define_prop(gen: WorldGenerator, name: String) -> String:
	if not gen.props.has_type(name):
		var info: Dictionary = CityDecorCatalog.DATA[name]
		var mass: float = info["mass"]
		gen.props.define(name, gen.suburb._model_parts(CityDecorCatalog.path(name)), GardenProps.Kind.KNOCK, CityDecorCatalog.box(name, "hit"), mass,
				float(gen._fade_rule(CityDecorCatalog.path(name))[1]), true, 0.99 if mass < 20.0 else (0.97 if mass < 75.0 else 0.92), info["label"])
	return name


func tree(at: Vector3, lo: float = 0.85, hi: float = 1.15) -> void:
	put(TREES[rng.randi_range(0, TREES.size() - 1)], at, rng.randf() * TAU, rng.randf_range(lo, hi))


func bush(at: Vector3) -> void:
	put(BUSHES[rng.randi_range(0, BUSHES.size() - 1)], at, rng.randf() * TAU, rng.randf_range(0.85, 1.2))


# --- Przejścia i wjazdy ----------------------------------------------------------------------------

func keep_clear(at: Vector3, r: float) -> void:
	var key := Vector2i(floori(at.x / CLEAR_CELL), floori(at.z / CLEAR_CELL))
	if not _clear.has(key):
		_clear[key] = []
	(_clear[key] as Array).append([at.x, at.z, r])


## Drzwi i bramy budynku: wolne przed nimi aż do jezdni.
func clear_openings(path: String, basis: Basis, pos: Vector3) -> void:
	for o: Array in gen._openings(path):
		var m: Vector2i = gen._module_at(pos)
		if not gen.suburb.lot_of.has(m):      # ogrody na przedmieściach zgłaszają furtki i podjazdy same (SuburbBuilder)
			gen.paths.entry(pos + basis * Vector3(o[0], 0.0, float(o[3])), -basis.z, clampf(float(o[1]) + 0.5, 1.3, 5.0), 6.0)
		for k in 4:
			keep_clear(pos + basis * Vector3(o[0], 0.0, float(o[3]) - 0.8 - k * 1.5), float(o[1]) * 0.5 + (0.7 if o[2] else 0.35))


func is_clear(at: Vector3, r: float) -> bool:
	var cx: int = floori(at.x / CLEAR_CELL)
	var cz: int = floori(at.z / CLEAR_CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for c: Array in _clear.get(Vector2i(cx + dx, cz + dz), []):
				if Vector2(at.x - float(c[0]), at.z - float(c[1])).length() < r + float(c[2]):
					return false
	return true


# --- Ulice -----------------------------------------------------------------------------------------

## Prosty odcinek ulicy: po obu stronach miejsca między latarniami. `busy` - strony zajęte przez
## zaparkowane auto, `calm` - odcinek nie sąsiaduje ze skrzyżowaniem.
func street(m: Vector2i, along_x: bool, busy: Array, calm: bool, lamp_side: float) -> void:
	var c: Vector3 = gen._center(m)
	var along := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var perp := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	for side: float in [-1.0, 1.0]:
		var n: Vector2i = m + (Vector2i(0, int(side)) if along_x else Vector2i(int(side), 0))
		var typ: int = gen._type.get(n, WorldGenerator.EMPTY)
		if side in busy or not typ in [WorldGenerator.BUILDING, WorldGenerator.PARK, WorldGenerator.SQUARE]:
			continue
		var district: int = gen._district_of(n)
		var out: Vector3 = perp * side
		for u: float in [-2.6, 2.6]:
			var at: Vector3 = c + out * CURB + along * (u + rng.randf_range(-0.5, 0.5))
			var roll: float = rng.randf()
			if not calm:   # przy skrzyżowaniu pusto (nic nie zasłania widoku ani zakrętu), tabliczkę z nazwami stawia crossing()
				continue
			if roll < float(FILL[district]):
				var item: Array = _pick(STREET[district])
				if item[0] == "przystanek" and (side == lamp_side or u > 0.0):
					continue   # wiata stoi na środku odcinka - tam, gdzie nie ma latarni ani nic nie stoi
				_street_item(item[0], at if item[0] != "przystanek" else c + out * (CURB + 0.12), out, along, item[2], c)
				if item[0] == "przystanek":
					break
			elif rng.randf() < float(TREE_CHANCE[district]) and _free_street(at, 0.6):
				at = c + out * TREE_LINE + along * (at - c).dot(along)
				put("krata", at + Vector3(0, 0.035, 0), 0.0 if along_x else PI * 0.5, 0.68)
				var name: String = ["drzewko_male", "drzewko_male", "drzewko_wisnia"][rng.randi_range(0, 2)]
				young(name, at, rng.randf_range(1.05, 1.3))


func _street_item(name: String, at: Vector3, out: Vector3, along: Vector3, facing: int, c: Vector3) -> void:
	var b: AABB = CityDecorCatalog.box(name, "hit")
	# Cała rzecz między krawężnikiem a linią pieszych (za szeroka wystaje raczej nad krawężnik niż na przechodniów).
	var half: float = (b.size.x if facing == 0 else b.size.z) * 0.5
	var mid: float = b.get_center().z * facing
	at += out * (minf(BAND.x + half, BAND.y - half) - mid - (at - c).dot(out))
	if not _free_street(at, maxf(b.size.x * 0.5, 0.3)):
		return
	var f: Vector3 = along * (1.0 if rng.randf() < 0.5 else -1.0) if facing == 0 else out * facing
	put(name, at, atan2(f.x, f.z) + (rng.randf_range(-0.15, 0.15) if name in ["worki_smieci", "potykacz_a", "potykacz_b", "opony"] else 0.0))
	keep_clear(at, b.size.x * 0.5)
	match name:   # rzeczy, które chodzą parami
		"pacholek":
			for k: float in [-1.2, 1.2]:
				if _free_street(at + along * k, 0.2):
					put(name, at + along * k, 0.0)
		"pacholek_drogowy":
			for k: float in [-0.9, 0.9]:
				put(name, at + along * k + out * absf(rng.randf_range(-0.2, 0.2)), rng.randf())
		"lawka_a", "lawka_b":
			var side: float = 1.35 if rng.randf() < 0.5 else -1.35
			if rng.randf() < 0.5 and _free_street(at + along * side, 0.25):
				put("kosz_a", at + along * side, atan2(out.x, out.z))


func _free_street(at: Vector3, r: float) -> bool:
	return is_clear(at, r) and not gen._near_gate(at, WorldGenerator.GATE_W * 0.5 + r + 0.4)


## Młode drzewko: ugina się pod autem.
func young(name: String, at: Vector3, s: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), at)
	gen.props.add(gen.suburb._model_type(CityDecorCatalog.path(name), GardenProps.Kind.BEND), t,
			AABB(Vector3(-0.15, 0, -0.15), Vector3(0.3, 2.2, 0.3)), 0.5)
	placed.append([name, t])


## Losowy wpis [nazwa, waga, ...] - bez powtórki poprzedniej rzeczy.
func _pick(list: Array) -> Array:
	var total: float = 0.0
	for e: Array in list:
		total += float(e[1]) if e[0] != _last else 0.0
	var roll: float = rng.randf() * total
	for e: Array in list:
		roll -= float(e[1]) if e[0] != _last else 0.0
		if roll <= 0.0 and e[0] != _last:
			_last = e[0]
			return e
	return list[0]


# --- Parki -----------------------------------------------------------------------------------------

## Układy parku w jednym module 9 x 9 m: [nazwa, waga].
const PARKS: Array = [["gaj", 3.0], ["rabata", 1.6], ["zabaw", 1.5], ["piknik", 1.4], ["fontanna", 0.9], ["pomnik", 0.8], ["oczko", 1.1]]


## `half` - połowa boku miejsca na rzeczy (mniej, gdy obok idzie chodnik).
func park(c: Vector3, half: float) -> void:
	var spots: Array = []            ## zajęte koła [Vector2, promień] względem środka
	var layout: String = _pick(PARKS)[0]
	if half < 3.2 and layout in ["fontanna", "zabaw"]:
		layout = "rabata"
	var turn: float = PI * 0.5 * rng.randi_range(0, 3)
	var at := func(x: float, z: float) -> Vector3:
		return c + Vector3(x, 0, z).rotated(Vector3.UP, turn)
	match layout:
		"gaj":
			for k in rng.randi_range(2, 3):
				_scatter(c, half - 0.6, 1.5, spots, func(p: Vector3) -> void: tree(p, 0.85, 1.2))
			if rng.randf() < 0.5:
				_scatter(c, half - 0.6, 0.9, spots, func(p: Vector3) -> void: put("lawka_a", p, rng.randf() * TAU))
			if rng.randf() < 0.35:
				_scatter(c, half - 0.5, 0.6, spots, func(p: Vector3) -> void: put("pien", p, rng.randf() * TAU))
		"zabaw":
			gen.paths.playground(c, half + 0.3)
			put("hustawka", at.call(-1.2, -2.3), turn)
			put("zjezdzalnia", at.call(2.7, 0.9), turn)
			put(["karuzela", "piaskownica"][rng.randi_range(0, 1)], at.call(-2.0, 1.6), turn)
			put("bujak", at.call(0.6, 1.2), turn + 0.4)
			put("lawka_a", at.call(-0.2, 3.3), turn + PI)
			spots.append([Vector2.ZERO, 9.0])
		"piknik":
			put("stol_piknikowy", at.call(-0.9, 0.3), turn + rng.randf_range(-0.3, 0.3))
			put("kosz_a", at.call(1.3, 1.2), turn)
			if rng.randf() < 0.5:
				put("grill_a", at.call(1.5, -0.7), turn)
			spots.append([Vector2.ZERO, 2.3])
		_:
			var center: String = {"rabata": "rabata", "fontanna": "fontanna", "pomnik": "pomnik", "oczko": "oczko_wodne"}[layout]
			var r: float = {"rabata": 1.7, "fontanna": 2.0, "pomnik": 1.35, "oczko": 1.9}[layout]
			var ring: float = minf(half + 0.3, r + 1.55)
			if layout != "oczko":   # okrągły plac ze żwiru, alejki dochodzą do niego same (CityPaths)
				gen.paths.plaza(c, ring)
			put(center, c + Vector3(0, 0.015, 0), turn)
			spots.append([Vector2.ZERO, maxf(ring, r + 1.3)])
			for k in 4:   # ławki frontem do środka
				if rng.randf() < 0.55:
					var d: Vector3 = Vector3(0, 0, r + 0.75).rotated(Vector3.UP, turn + k * PI * 0.5)
					if r + 1.1 < half:
						put("lawka_a" if layout != "pomnik" else "lawka_b", c + d, turn + k * PI * 0.5 + PI)
			var kd: Vector3 = Vector3(0, 0, ring - 0.45).rotated(Vector3.UP, turn + PI * 0.25)      # między ławkami
			put("kosz_a", c + kd, turn)
			spots.append([Vector2(kd.x, kd.z), 0.35])
			for k in 2:   # drzewa tylko w wolnych rogach
				var corner := Vector2(half - 0.2, half - 0.2).rotated(-turn + PI * 0.5 * (k + 1))
				if corner.length() > r + 1.9:
					tree(c + Vector3(corner.x, 0, corner.y), 0.75, 0.95)
					spots.append([corner, 0.4])
	if layout == "zabaw":
		return
	for k in rng.randi_range(2, 4):
		_scatter(c, half, 0.6, spots, bush)
	for k in rng.randi_range(3, 6):
		_scatter(c, half + 0.3, 0.3, spots, func(p: Vector3) -> void:
			put("laka" if rng.randf() < 0.45 else GRASS[rng.randi_range(0, 2)], p, rng.randf() * TAU, rng.randf_range(0.9, 1.3)))
	if rng.randf() < 0.3:
		_scatter(c, half - 0.3, 1.2, spots, func(p: Vector3) -> void: put(ROCKS[rng.randi_range(0, 3)], p, rng.randf() * TAU))


## Woła `place(punkt)` w losowym wolnym miejscu kwadratu `half` (rzecz o promieniu `r`).
func _scatter(c: Vector3, half: float, r: float, spots: Array, place: Callable) -> void:
	for attempt in 8:
		var p := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if spots.all(func(s: Array) -> bool: return p.distance_to(s[0]) > r + float(s[1])):
			spots.append([p, r])
			place.call(c + Vector3(p.x, 0, p.y))
			return


# --- Podwórka śródmieścia --------------------------------------------------------------------------

## Pusty plac między kamienicami: śmietniki, dostawy, trochę zieleni w donicach.
func plaza(c: Vector3, half: float) -> void:
	var spots: Array = []
	var turn: float = PI * 0.5 * rng.randi_range(0, 3)
	var edge: Vector3 = Vector3(0, 0, -(half - 0.7)).rotated(Vector3.UP, turn)
	var side: Vector3 = Vector3(1, 0, 0).rotated(Vector3.UP, turn)
	match rng.randi_range(0, 2):
		0:   # śmietniki pod ścianą
			put("kontener_smieci", c + edge - side * 1.3, turn)
			put("worki_smieci", c + edge + side * 0.6, turn + 0.3)
			if half > 3.0:
				put("skrzynki", c + edge + side * 2.2, turn)
			spots.append([Vector2(edge.x, edge.z), 3.0])
		1:   # segregacja i rowery
			put("recykling", c + edge, turn)
			put("stojak_rowery", c - edge * 0.8, turn + PI * 0.5)
			spots.append([Vector2(edge.x, edge.z), 2.4])
			spots.append([Vector2(-edge.x, -edge.z) * 0.8, 1.4])
		2:   # skwerek z ławkami i donicami
			for s: float in [-1.0, 1.0]:
				put("lawka_b", c + side * s * 1.6, turn - s * PI * 0.5)
				put("donica_a", c + side * s * 1.6 + edge * 0.75, turn)
			put("slup_ogloszeniowy", c, turn)
			spots.append([Vector2.ZERO, 3.3])
	for k in rng.randi_range(1, 2):
		_scatter(c, half - 0.6, 0.9, spots, func(p: Vector3) -> void:
			put(["donica_a", "beczka_b", "palety", "koksownik", "kosz_b"][rng.randi_range(0, 4)], p, rng.randf() * TAU))


## Drzewa w kratach i ławki na utwardzonym placu.
func grove(c: Vector3, half: float) -> void:
	var spots: Array = []
	for k in 2:
		_scatter(c, half - 0.4, 1.4, spots, func(p: Vector3) -> void:
			put("krata", p + Vector3(0, 0.012, 0), 0.0)
			tree(p, 0.75, 0.95))
	_scatter(c, half - 0.5, 1.0, spots, func(p: Vector3) -> void: put("lawka_b", p, rng.randf() * TAU))
	_scatter(c, half - 0.3, 0.5, spots, func(p: Vector3) -> void: put("donica_a", p, 0.0))
	_scatter(c, half - 0.3, 0.4, spots, func(p: Vector3) -> void: put("kosz_a", p, 0.0))


# --- Zakłady ---------------------------------------------------------------------------------------

## Rzeczy na placu składowym: rodzaj -> [długość wzdłuż placu, szerokość w głąb pasa, obrót względem placu].
const YARD: Dictionary = {
	"kontener": [5.1, 2.4, 0.0], "palety": [2.7, 1.3, 0.0], "beczki": [1.6, 1.4, 0.0], "kontener_smieci": [2.3, 1.4, 0.25], "zbiornik": [4.0, 1.9, 0.0],
	"skrzynie": [2.1, 1.1, 0.25], "ibc": [2.7, 1.3, 0.0], "beben_kablowy": [1.7, 1.1, 0.0], "rury": [3.3, 2.4, 0.0], "opony": [1.6, 1.0, 0.25],
	"toi_toi": [1.4, 1.3, 0.25], "agregat": [3.1, 1.5, 0.0], "zwir": [2.6, 2.3, 0.0], "piasek": [2.6, 2.3, 0.0],
}


## Rząd rzeczy od v0 do v1 wzdłuż ogrodzenia: at(u, v), `inward` - znak osi u w głąb placu.
func yard_row(at: Callable, u_edge: float, inward: float, v0: float, v1: float, face_yaw: float) -> void:
	var v: float = v0
	var last: String = ""
	for guard in 14:
		var fits: Array = YARD.keys().filter(func(k: String) -> bool: return k != last and v + float(YARD[k][0]) <= v1)
		if fits.is_empty():
			return
		var kind: String = "kontener" if "kontener" in fits and rng.randf() < 0.25 else fits[rng.randi_range(0, fits.size() - 1)]
		last = kind
		var y: Array = YARD[kind]
		var vm: float = v + float(y[0]) * 0.5
		var u: float = u_edge + inward * float(y[1]) * 0.5
		var yaw: float = face_yaw + float(y[2]) * TAU * inward
		match kind:
			"kontener":
				containers(at.call(u, vm), yaw + (PI if rng.randf() < 0.5 else 0.0), rng.randi_range(1, 2))
			"palety":
				for k: float in [-0.65, 0.65]:
					put(["palety", "paleta_kartony", "paleta_worki"][rng.randi_range(0, 2)], at.call(u, vm + k), yaw + PI * 0.5 + rng.randf_range(-0.05, 0.05))
			"ibc":
				for k: float in [-0.65, 0.65]:
					put("ibc", at.call(u, vm + k), yaw + PI * 0.5)
			"beczki":
				for k in rng.randi_range(2, 4):
					put("beczka_a" if rng.randf() < 0.6 else "beczka_b", at.call(u + (k % 2 - 0.5) * 0.68, vm + (k / 2 - 0.5) * 0.7), rng.randf() * TAU)
			_:
				put(kind, at.call(u, vm), yaw)
		v += float(y[0]) + rng.randf_range(0.3, 1.0)


## Stos kontenerów (długość wzdłuż lokalnej osi Z).
func containers(p: Vector3, yaw: float, levels: int) -> void:
	for lv in levels:
		put("kontener_a" if rng.randf() < 0.65 else "kontener_b", p + Vector3(0, lv * 2.09, 0), yaw + (PI if rng.randf() < 0.5 else 0.0))


## Plac przemysłowy bez działki zakładu (moduł 9 x 9 m).
func yard(c: Vector3, by_road: bool) -> void:
	var turn: float = PI * 0.5 * rng.randi_range(0, 3)
	var at := func(x: float, z: float) -> Vector3:
		return c + Vector3(x, 0, z).rotated(Vector3.UP, turn)
	var roll: float = rng.randf()
	if roll < 0.4:
		var rows: int = rng.randi_range(1, 2 if by_road else 3)
		for k in rows:
			containers(at.call((k - (rows - 1) * 0.5) * 2.6, 0.0), turn, rng.randi_range(1, 2))
	elif roll < 0.6:
		put("wieza_cisnien" if rng.randf() < 0.5 else "zbiornik_duzy", c, turn)
	elif roll < 0.72:
		put("panele_sloneczne", at.call(-0.2, 0.4), turn)
	else:
		var spots: Array = []
		for name: String in [["rury", "zbiornik", "agregat"][rng.randi_range(0, 2)], ["zwir", "piasek", "skrzynie"][rng.randi_range(0, 2)], "beben_kablowy", "toi_toi", "palety", "opony"]:
			var b: AABB = CityDecorCatalog.box(name)
			# (promień od punktu zaczepienia - nie każdy model jest wyśrodkowany)
			var r: float = Vector2(maxf(-b.position.x, b.end.x), maxf(-b.position.z, b.end.z)).length()
			_scatter(c, maxf((2.8 if by_road else 4.1) - r, 0.3), r, spots, func(p: Vector3) -> void: put(name, p, turn))
