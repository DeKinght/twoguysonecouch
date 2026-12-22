class_name WorldGenerator
extends Node3D
## Losowe miasto wokół Siedziby, tworzone po przyjęciu zlecenia.
##
## Całe miasto leży na siatce modułów 9 x 9 m (tyle ma kafel drogi KayKit i budynek
## z podstawą). Algorytm:
##  1. Linie ulic (X i Z) w losowych odstępach 4-6 modułów, od Siedziby na zewnątrz - z każdej
##     strony inna liczba przecznic, więc Siedziba nie stoi w środku miasta, tylko gdzieś
##     z boku. Kwartał Siedziby (budynek + 10 m wokół) jest zawsze otoczony ulicami, a ulica
##     po zachodniej stronie łączy się z podjazdem przed bramą garażu.
##  2. Z pełnej siatki usuwamy losowe odcinki ulic, ale tylko gdy sieć zostaje spójna
##     i nie powstaje ślepa uliczka (każde skrzyżowanie ma >= 2 wyloty).
##  3. Na każde skrzyżowanie trafia kafel pasujący do wylotów (zakręt / T / X / prosta)
##     w odpowiednim obrocie, między skrzyżowaniami - proste odcinki.
##  4. Moduł przy ulicy = budynek frontem do ulicy, moduł w głębi = park / parking.
##     Siedziba zawsze leży w dzielnicy przemysłowej. Zakłady w tej dzielnicy dostają duże
##     działki (2-3 x 1-2 moduły): ogrodzenie z bramą, hala, parking, plac z kontenerami itp.
##     Na obrzeżu pierścień wysokich budynków + niewidzialne ściany (nie da się wyjść).
##  5. Dom docelowy (z meblami do zabrania) w losowym kwartale daleko od Siedziby.
##
## Wszystko zależy tylko od `seed`, więc każdy gracz buduje identyczny świat
## (te same nazwy węzłów = te same ścieżki synchronizacji przedmiotów).

const M: float = 9.0                    ## bok modułu [m]
const ORIGIN: Vector2 = Vector2(-14.5, -1.3)   ## środek modułu (0, 0) - ulica przy Siedzibie
## Ile przecznic łącznie po obu stronach kwartału Siedziby (osobno w X i w Z) i ile co najmniej
## z każdej strony - podział losowy, więc Siedziba bywa blisko krawędzi miasta.
const LINES_TOTAL: int = 9
const LINES_MIN_SIDE: int = 2
const REMOVE_CHANCE: float = 0.3
const CITY: String = "res://assets/models/city/%s.gltf"
const NATURE: String = "res://assets/models/nature/%s.gltf"
const S_CITY: float = 4.5               ## skala modeli KayKit City (kafel 2 j. = 9 m)
const S_CAR: float = S_CITY * 0.9       ## auta KayKit o 10% mniejsze (mieszczą się na pasach)
const CAR_BOX: Vector3 = Vector3(1.71, 1.35, 3.78)  ## kolizja zaparkowanego auta
const ROAD_FLAT: float = 0.25           ## spłaszczenie kafli (krawężnik ~3 cm zamiast 11)
const BASE_SINK: float = 0.45           ## podstawa budynku (0,1 j.) chowa się w ziemi

## Działka Siedziby = cały kwartał między ulicami (kolumny 1..3, wiersze 1..2): budynek
## (x -2,7..14,1, z 4,2..20,6) z podjazdem od zachodu; murek stoi tuż przy chodnikach.
const HQ_RECT: Rect2 = Rect2(-10.0, 3.2, 27.0, 18.0)
const DRIVEWAY_Z: Vector2 = Vector2(5.08, 10.08)

enum { EMPTY, ROAD, HQ, BUILDING, PARK, BOUNDARY, TARGET }
const N: int = 1
const E: int = 2
const S: int = 4
const W: int = 8
const DIRS: Dictionary = {N: Vector2i(0, -1), E: Vector2i(1, 0), S: Vector2i(0, 1), W: Vector2i(-1, 0)}

const SUB: String = "res://assets/models/suburban/%s.glb"
const COM: String = "res://assets/models/commercial/%s.glb"
const IND: String = "res://assets/models/industrial/%s.glb"
const FURN: String = "res://assets/models/furniture/%s.glb"

## Dzielnice. Każdy moduł dostaje ocenę dla każdej z nich (odległość od "centrum" dzielnicy
## + płynny szum) i wygrywa najlepsza - granice są nieregularne, a w pasie przejściowym
## budynki obu dzielnic mieszają się (drobny szum na poziomie modułu).
enum { SUBURBAN, COMMERCIAL, INDUSTRIAL }
const CATALOG: Dictionary = {
	SUBURBAN: {"path": SUB, "min_scale": 6.0, "max_scale": 8.5,
		"models": ["building-type-a", "building-type-b", "building-type-c", "building-type-d", "building-type-e",
			"building-type-g", "building-type-h", "building-type-i", "building-type-j", "building-type-k", "building-type-l",
			"building-type-o", "building-type-p", "building-type-q", "building-type-r", "building-type-s", "building-type-u"]},
	COMMERCIAL: {"path": COM, "min_scale": 6.0, "max_scale": 9.5,
		"models": ["building-a", "building-b", "building-c", "building-d", "building-e", "building-f", "building-g",
			"building-h", "building-i", "building-j", "building-k", "building-l", "building-m", "building-skyscraper-a",
			"building-skyscraper-b", "building-skyscraper-c", "building-skyscraper-e"],
		"tall": ["building-m", "building-skyscraper-b", "building-skyscraper-c", "building-skyscraper-d", "building-skyscraper-e"]},
	INDUSTRIAL: {"path": IND, "min_scale": 4.8, "max_scale": 7.5,
		"models": ["building-a", "building-b", "building-d", "building-e", "building-g", "building-h", "building-i",
			"building-j", "building-k", "building-m", "building-o", "building-p", "building-r", "building-s", "building-t"],
		"tall": ["building-a", "building-b", "building-e", "building-f", "building-l", "building-m"]},
}
const PAIR_CHANCE: Dictionary = {SUBURBAN: 0.55, COMMERCIAL: 0.3, INDUSTRIAL: 0.55}
## Szansa, że działka zostanie pusta (ogród / parking / plac) - przerywa monotonne pierzeje.
const VACANT_CHANCE: Dictionary = {SUBURBAN: 0.07, COMMERCIAL: 0.06, INDUSTRIAL: 0.1}
## Alternatywne palety kolorów z paczek Kenney (te same modele, inne dachy i elewacje).
const VARIATIONS: Dictionary = {
	"suburban": ["variation-a", "variation-b", "variation-c"],
	"commercial": ["variation-a", "variation-b"],
	"industrial": ["variation-a", "variation-b", "variation-c"],
}
## [cofnięcie od ulicy: min, max udziału wolnego miejsca], przesunięcie w bok, maks. obrót [°]
const PLACEMENT: Dictionary = {
	SUBURBAN: [0.25, 1.0, 0.6, 4.0],
	COMMERCIAL: [0.0, 0.25, 0.3, 1.2],
	INDUSTRIAL: [0.1, 0.8, 0.6, 2.5],
}
const PAVING: Dictionary = {COMMERCIAL: Color(0.68, 0.68, 0.7), INDUSTRIAL: Color(0.5, 0.5, 0.52)}
const HQ_CENTER: Vector2 = Vector2(3.5, 12.2)
## Śródmieście: pas chodnika przed budynkami (tyle cofamy działkę od ulicy i od bocznej ulicy
## na rogu) i linia marszu pieszych od środka modułu (jak na przedmieściach) [m].
const SHOP_WALK: float = 1.6
const WALK_LINE: float = 3.7

const BUILDINGS: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "H"]
const TALL: Array[String] = ["C", "D", "G", "H"]
const TREES: Array[String] = ["Tree_1_A_Color1", "Tree_1_B_Color1", "Tree_2_A_Color1", "Tree_2_B_Color1",
		"Tree_3_A_Color1", "Tree_4_A_Color1", "Tree_4_B_Color1"]
const BUSHES: Array[String] = ["Bush_1_A_Color1", "Bush_2_A_Color1", "Bush_2_C_Color1", "Bush_4_A_Color1"]
const CARS: Array[String] = ["car_sedan", "car_hatchback", "car_stationwagon", "car_taxi"]

signal generated

var seed_value: int = 0
## Środek domu docelowego (do znacznika / nawigacji) i kierunek jego frontu.
var target_position: Vector3 = Vector3.ZERO
var target_items: Array[Grabbable] = []
## Wolna jazda: samo miasto, bez domu klienta i domu docelowego.
var free_roam: bool = false
## Zlecenie (oferta z JobBoard) - ustawia poziom przed generate(). Puste = pierwsza oferta
## z tablicy o ziarnie miasta (do testów).
var job: Dictionary = {}
## Dom klienta (z meblami) i pusty dom docelowy (tam trzeba je zawieźć) - sceny z scenes/houses.
var pickup_house: JobHouse
var destination_house: JobHouse
var destination_position: Vector3 = Vector3.ZERO

var _rng := RandomNumberGenerator.new()
var _xl: Array[int] = []   ## indeksy modułów linii ulic wzdłuż X (kolumny)
var _zl: Array[int] = []
var _h: Dictionary = {}    ## Vector2i(i, j) -> true: odcinek wzdłuż X między liniami i, i+1 na linii j
var _v: Dictionary = {}    ## Vector2i(i, j) -> true: odcinek wzdłuż Z między liniami j, j+1 na linii i
var _type: Dictionary = {} ## Vector2i(moduł) -> typ
var _face: Dictionary = {} ## Vector2i(moduł) -> kierunek do ulicy (N/E/S/W)
var _road_mask: Dictionary = {}  ## Vector2i(moduł drogi) -> maska wylotów
var _batches: Dictionary = {}    ## ścieżka modelu -> Array[Transform3D]
var _collision: StaticBody3D
## Latarnie (osobno - da się je przewrócić autem).
var lamps: StreetLamps
## Ogrodzenia ogrodów na przedmieściach (też da się je staranować).
var fences: GardenFences
var props: GardenProps
## Działki przedmieścia: domy z ogrodami, chodniki (SuburbBuilder).
var suburb: SuburbBuilder
## Chodniki na przedmieściach: osie odcinków [a, b] (np. pod przyszły ruch pieszy).
var sidewalks: Array = []
## Moduły drogi z przejściem dla pieszych (kafel z pasami) - tu piesi przechodzą przez jezdnię.
var crossings: Dictionary = {}
## Chodniki, po których chodzą piesi (PedestrianManager): Vector3i(moduł.x, moduł.y, strona ulicy)
## -> odległość linii marszu od środka modułu [m]. Wszystkie dzielnice - w przemysłowej płoty,
## hale i place są cofnięte od ulicy o pas chodnika (piesi chodzą tam rzadziej).
var walkways: Dictionary = {}
var _front_reach: Dictionary = {}  ## moduł z kamienicą KayKit -> jak daleko od środka sięga jej front [m]
## Miejsca zaparkowanych aut: [pozycja na ziemi, kierunek] (auta stawia TrafficManager).
var parked_spots: Array = []
var _district: Dictionary = {}   ## Vector2i(moduł) -> dzielnica
var _edge: CityEdge              ## port / obwodnica / wzgórza na krawędzi miasta
var _recent: Dictionary = {}     ## pierzeja (ulica + strona) -> ostatnie modele [ścieżka|wariant]
var _downtown: Vector2
var _industry: Vector2
var _noise: Array[FastNoiseLite] = []
var _amin: int
var _amax: int
var _bmin: int
var _bmax: int
var _paved: Dictionary = {}       ## Vector2i(moduł) -> [Rect2] utwardzone (chodniki, podjazdy) - dźwięk kroków
var _to_decorate: Array = []      ## proste odcinki ulic do obsadzenia latarniami i autami (po działkach)


func generate(world_seed: int) -> void:
	seed_value = world_seed
	_rng.seed = world_seed
	_collision = StaticBody3D.new()
	_collision.name = "CityCollision"
	_collision.collision_layer = 1
	_collision.collision_mask = 0
	add_child(_collision)
	lamps = StreetLamps.new()
	lamps.name = "Lamps"
	lamps.scale_factor = S_CITY
	add_child(lamps)
	fences = GardenFences.new()
	fences.name = "Fences"
	add_child(fences)
	suburb = SuburbBuilder.new(self)
	suburb.fences = fences
	props = GardenProps.new()
	props.name = "Props"
	add_child(props)
	suburb.props = props

	_make_lines()
	_make_edges()
	_prune_edges()
	_mark_roads()
	_mark_blocks()
	_setup_districts()
	_edge = CityEdge.new(self)
	_edge.prepare()  # typy krawędzi + zamknięte wyloty ulic (przed budową dróg)
	_pick_target()
	_plan_plots()
	suburb.plan()

	_build_ground()
	_build_roads()
	suburb.define_fences()
	suburb.define_props()
	_build_blocks()
	_register_walkways()
	suburb.build_sidewalks()
	for entry: Array in _to_decorate:  # po działkach - przed wjazdami nie stawiamy latarni ani aut
		_decorate_straight(entry[0], entry[1])
	_to_decorate.clear()
	_build_hq_fence()
	_build_bounds()
	_edge.build()
	_flush_batches()
	lamps.build()
	fences.build()
	props.build()
	_apply_atmosphere()
	var traffic := TrafficManager.new()
	traffic.name = "Traffic"
	traffic.gen = self
	add_child(traffic)
	var pedestrians := PedestrianManager.new()
	pedestrians.name = "Pedestrians"
	pedestrians.gen = self
	pedestrians.traffic = traffic
	add_child(pedestrians)
	generated.emit()


# --- 1. Linie ulic -------------------------------------------------------------------

func _make_lines() -> void:
	# Kwartał Siedziby: kolumny 0..4 (ulice x = -14,5 i 21,5), wiersze 0..3 (z = -1,3 i 25,7).
	_xl = [0, 4]
	_zl = [0, 3]
	var west: int = _rng.randi_range(LINES_MIN_SIDE, LINES_TOTAL - LINES_MIN_SIDE)
	var north: int = _rng.randi_range(LINES_MIN_SIDE, LINES_TOTAL - LINES_MIN_SIDE)
	for k in west:
		_xl.push_front(_xl[0] - _rng.randi_range(4, 6))
	for k in LINES_TOTAL - west:
		_xl.append(_xl[-1] + _rng.randi_range(4, 6))
	for k in north:
		_zl.push_front(_zl[0] - _rng.randi_range(4, 6))
	for k in LINES_TOTAL - north:
		_zl.append(_zl[-1] + _rng.randi_range(4, 6))
	_amin = _xl[0] - 1
	_amax = _xl[-1] + 1
	_bmin = _zl[0] - 1
	_bmax = _zl[-1] + 1


# --- 2. Sieć ulic ----------------------------------------------------------------------

func _make_edges() -> void:
	for j in _zl.size():
		for i in _xl.size() - 1:
			_h[Vector2i(i, j)] = true
	for i in _xl.size():
		for j in _zl.size() - 1:
			_v[Vector2i(i, j)] = true


func _prune_edges() -> void:
	var hq_i: int = _xl.find(0)  # linia ulicy przy bramie garażu (x = -14,5)
	var hq_j: int = _zl.find(0)
	var candidates: Array = []
	for key: Vector2i in _h:
		if key.y != 0 and key.y != _zl.size() - 1:  # zewnętrzny pierścień zostaje
			if key.x == hq_i and (key.y == hq_j or key.y == hq_j + 1):
				continue  # ulice wzdłuż murku Siedziby (północ, południe)
			candidates.append(["h", key])
	for key: Vector2i in _v:
		if key.x != 0 and key.x != _xl.size() - 1:
			if key == Vector2i(hq_i, hq_j) or key == Vector2i(hq_i + 1, hq_j):
				continue  # ulica przy wjeździe do garażu i za Siedzibą
			candidates.append(["v", key])
	candidates.sort_custom(func(a: Array, b: Array) -> bool:
		return (a[0] + str(a[1])) < (b[0] + str(b[1])))  # stała kolejność przed tasowaniem
	for k in range(candidates.size() - 1, 0, -1):
		var r: int = _rng.randi_range(0, k)
		var tmp: Array = candidates[k]
		candidates[k] = candidates[r]
		candidates[r] = tmp
	for c: Array in candidates:
		if _rng.randf() > REMOVE_CHANCE:
			continue
		var dict: Dictionary = _h if c[0] == "h" else _v
		dict.erase(c[1])
		var ends: Array = _edge_nodes(c[0], c[1])
		if _degree(ends[0]) < 2 or _degree(ends[1]) < 2 or not _connected():
			dict[c[1]] = true  # cofamy: ślepa uliczka albo rozspójnienie


func _edge_nodes(kind: String, key: Vector2i) -> Array:
	if kind == "h":
		return [key, key + Vector2i(1, 0)]
	return [key, key + Vector2i(0, 1)]


func _node_mask(n: Vector2i) -> int:
	var mask: int = 0
	if _h.has(n):
		mask |= E
	if _h.has(n - Vector2i(1, 0)):
		mask |= W
	if _v.has(n):
		mask |= S
	if _v.has(n - Vector2i(0, 1)):
		mask |= N
	return mask


func _degree(n: Vector2i) -> int:
	var m: int = _node_mask(n)
	return int(m & N > 0) + int(m & E > 0) + int(m & S > 0) + int(m & W > 0)


func _connected() -> bool:
	var start := Vector2i(0, 0)
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var n: Vector2i = queue.pop_back()
		var m: int = _node_mask(n)
		for d: int in DIRS:
			if m & d:
				var nb: Vector2i = n + DIRS[d]
				if not seen.has(nb):
					seen[nb] = true
					queue.append(nb)
	return seen.size() == _xl.size() * _zl.size()


# --- 3. Moduły ---------------------------------------------------------------------------

func _mark_roads() -> void:
	for i in _xl.size():
		for j in _zl.size():
			var node := Vector2i(_xl[i], _zl[j])
			var mask: int = _node_mask(Vector2i(i, j))
			_type[node] = ROAD
			_road_mask[node] = mask
	for key: Vector2i in _h:
		for a in range(_xl[key.x] + 1, _xl[key.x + 1]):
			var m := Vector2i(a, _zl[key.y])
			_type[m] = ROAD
			_road_mask[m] = E | W
	for key: Vector2i in _v:
		for b in range(_zl[key.y] + 1, _zl[key.y + 1]):
			var m := Vector2i(_xl[key.x], b)
			_type[m] = ROAD
			_road_mask[m] = N | S


func _mark_blocks() -> void:
	for a in range(_amin, _amax + 1):
		for b in range(_bmin, _bmax + 1):
			var m := Vector2i(a, b)
			if _type.has(m):
				continue
			if _module_rect(m).intersects(HQ_RECT):
				_type[m] = HQ
				continue
			var outer: bool = a < _xl[0] or a > _xl[-1] or b < _zl[0] or b > _zl[-1]
			var roads: Array[int] = []
			for d: int in DIRS:
				if _type.get(m + DIRS[d], EMPTY) == ROAD:
					roads.append(d)
			if outer:
				_type[m] = BOUNDARY
				_face[m] = roads[0] if not roads.is_empty() else _inward(m)
			elif not roads.is_empty():
				_type[m] = BUILDING
				_face[m] = roads[_rng.randi_range(0, roads.size() - 1)]
			else:
				_type[m] = PARK


## Dzielnica przemysłowa zawsze obejmuje Siedzibę (jej środek jest niedaleko, w losową stronę),
## śródmieście - w dalekiej części miasta, po przeciwnej stronie.
func _setup_districts() -> void:
	_industry = HQ_CENTER + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(15.0, 60.0)
	var r: Rect2 = _city_rect().grow(-M * 2.0)
	var spots: Array[Vector2] = []
	var far: float = 0.0
	for k in 32:
		var p := Vector2(_rng.randf_range(r.position.x, r.end.x), _rng.randf_range(r.position.y, r.end.y))
		spots.append(p)
		far = maxf(far, p.distance_to(_industry))
	var good: Array[Vector2] = spots.filter(func(p: Vector2) -> bool: return p.distance_to(_industry) >= far * 0.8)
	_downtown = good[_rng.randi_range(0, good.size() - 1)]
	for k in 4:
		var n := FastNoiseLite.new()
		n.seed = _rng.randi()
		n.frequency = 0.012 if k < 3 else 0.08  # 3 płynne pola + drobny szum przejść
		_noise.append(n)


func _district_of(m: Vector2i) -> int:
	if not _district.has(m):
		_district[m] = _district_at(_center2(m))
	return _district[m]


## Dzielnica w dowolnym punkcie (także w panoramie za murem - tło pasuje do miasta przed nim).
func _district_at(p: Vector2) -> int:
	if HQ_RECT.grow(HQ_DISTRICT_MARGIN).has_point(p):
		return INDUSTRIAL  # najbliższe otoczenie Siedziby - zawsze zakłady
	var scores: Array[float] = [
		0.55 + _noise[0].get_noise_2dv(p) * 0.3,
		1.25 * exp(-pow(p.distance_to(_downtown) / 150.0, 2.0)) + _noise[1].get_noise_2dv(p) * 0.3,
		1.2 * exp(-pow(p.distance_to(_industry) / 125.0, 2.0)) + _noise[2].get_noise_2dv(p) * 0.3,
	]
	# Pas przejściowy: drobny szum przemiesza budynki dwóch dzielnic na ich styku.
	var fine: float = _noise[3].get_noise_2dv(p) * 0.12
	scores[COMMERCIAL] += fine
	scores[INDUSTRIAL] -= fine
	var best: int = SUBURBAN
	for k in 3:
		if scores[k] > scores[best]:
			best = k
	return best


## Pas wokół działki Siedziby, który zawsze należy do dzielnicy przemysłowej [m].
const HQ_DISTRICT_MARGIN: float = 30.0


func _inward(m: Vector2i) -> int:
	if m.x < _xl[0]:
		return E
	if m.x > _xl[-1]:
		return W
	if m.y < _zl[0]:
		return S
	return N


## Pół szerokości jezdni w kaflu drogi [m] - dalej od osi jest chodnik (szacunek z modeli KayKit).
const ROAD_HALF_WIDTH: float = 2.8


## Nawierzchnia w punkcie (kroki; Surfaces.under) - ziemia miasta to jedna płyta kolizji,
## więc rodzaj bierzemy z planu: jezdnia / chodnik, ogródki przedmieść, parki, place.
func surface_at(p: Vector3) -> String:
	var p2 := Vector2(p.x, p.z)
	var m := Vector2i(roundi((p2.x - ORIGIN.x) / M), roundi((p2.y - ORIGIN.y) / M))
	match int(_type.get(m, EMPTY)):
		ROAD:
			var d: Vector2 = p2 - _center2(m)
			var mask: int = _road_mask.get(m, 0)
			if (mask & (N | S) and absf(d.x) < ROAD_HALF_WIDTH) 					or (mask & (E | W) and absf(d.y) < ROAD_HALF_WIDTH):
				return Surfaces.ASPHALT
			return Surfaces.CONCRETE
		HQ:
			return Surfaces.CONCRETE  # betonowe podwórko Siedziby
		PARK, TARGET, EMPTY:
			return Surfaces.CONCRETE if _is_paved(m, p2) else Surfaces.GRASS
		_:  # BUILDING, BOUNDARY: przedmieścia - ogródki (chodniki, podjazdy), reszta - bruk / płyty
			if _district_of(m) != SUBURBAN or _is_paved(m, p2):
				return Surfaces.CONCRETE
			return Surfaces.GRASS


func _is_paved(m: Vector2i, p: Vector2) -> bool:
	for r: Rect2 in _paved.get(m, []):
		if r.has_point(p):
			return true
	return false


## Utwardzony prostokąt (świat, XZ) - zapamiętany w każdym module, który przecina.
func add_paved(r: Rect2) -> void:
	var a := Vector2i(roundi((r.position.x - ORIGIN.x) / M), roundi((r.position.y - ORIGIN.y) / M))
	var b := Vector2i(roundi((r.end.x - ORIGIN.x) / M), roundi((r.end.y - ORIGIN.y) / M))
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			var key := Vector2i(x, z)
			if not _paved.has(key):
				_paved[key] = []
			(_paved[key] as Array).append(r)


func _module_rect(m: Vector2i) -> Rect2:
	var c: Vector2 = _center2(m)
	return Rect2(c - Vector2(M, M) * 0.5 + Vector2(0.01, 0.01), Vector2(M, M) - Vector2(0.02, 0.02))


func _center2(m: Vector2i) -> Vector2:
	return ORIGIN + Vector2(m) * M


func _center(m: Vector2i) -> Vector3:
	var c: Vector2 = _center2(m)
	return Vector3(c.x, 0.0, c.y)


## Dom docelowy: dwa sąsiednie moduły przy tej samej ulicy, daleko od Siedziby,
## najchętniej na przedmieściu (to dom jednorodzinny).
func _pick_target() -> void:
	if free_roam:
		return
	var suburban: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if _type[m] != BUILDING:
			continue
		var face: int = _face[m]
		var pair: Vector2i = m + (Vector2i(1, 0) if face in [N, S] else Vector2i(0, 1))  # sąsiad wzdłuż ulicy
		if _type.get(pair, EMPTY) != BUILDING or _face.get(pair, 0) != face:
			continue
		if _center2(m).distance_to(HQ_CENTER) < 110.0:
			continue
		any.append(m)
		if _district_of(m) == SUBURBAN and _district_of(pair) == SUBURBAN:
			suburban.append(m)
	var options: Array[Vector2i] = _with_garden(suburban, M)  # najchętniej z pełnym ogrodem
	if options.is_empty():
		options = _with_garden(suburban)
	if options.is_empty():
		options = suburban if not suburban.is_empty() else any
	if options.is_empty():
		push_warning("WorldGenerator: brak miejsca na dom docelowy")
		return
	var m: Vector2i = options[_rng.randi_range(0, options.size() - 1)]
	var d: int = _face[m]
	var other: Vector2i = m + (Vector2i(1, 0) if d in [N, S] else Vector2i(0, 1))
	_type[m] = TARGET
	_type[other] = TARGET
	_face[other] = d
	# Dom stoi na działce z ogrodem z tyłu - cofnięty od ulicy (chodnik + ogródek przed domem).
	var pickup_center: Vector3 = suburb.plan_target([m, other], d)
	if job.is_empty():
		var offers: Array[Dictionary] = JobBoard.generate(seed_value)
		job = offers[0] if not offers.is_empty() else {}
	if job.is_empty():
		push_warning("WorldGenerator: brak zlecenia (brak domów w scenes/houses?)")
		return
	pickup_house = _build_house(pickup_center, d, true, [m, other])
	suburb.set_target_house([m, other], pickup_house)
	target_position = pickup_house.position
	target_items = pickup_house.items

	# Dom docelowy: inna działka, daleko od domu klienta (najchętniej też przedmieście).
	var far: Array[Vector2i] = []
	var best: Vector2i = m
	var best_d: float = -1.0
	var pool: Array[Vector2i] = _with_garden(suburban, M)
	if pool.size() < 2:
		pool = _with_garden(suburban)
	if pool.size() < 2:
		pool = suburban if suburban.size() > 1 else any
	for cand: Vector2i in pool:
		var face: int = _face[cand]
		var pair: Vector2i = cand + (Vector2i(1, 0) if face in [N, S] else Vector2i(0, 1))
		if _type.get(cand, EMPTY) != BUILDING or _type.get(pair, EMPTY) != BUILDING:
			continue
		var dist: float = _center2(cand).distance_to(Vector2(pickup_center.x, pickup_center.z))
		if dist > 130.0:
			far.append(cand)
		if dist > best_d:
			best_d = dist
			best = cand
	var dm: Vector2i = far[_rng.randi_range(0, far.size() - 1)] if not far.is_empty() else best
	if dm == m:
		return
	var dd: int = _face[dm]
	var dother: Vector2i = dm + (Vector2i(1, 0) if dd in [N, S] else Vector2i(0, 1))
	_type[dm] = TARGET
	_type[dother] = TARGET
	_face[dother] = dd
	destination_position = suburb.plan_target([dm, dother], dd)
	destination_house = _build_house(destination_position, dd, false, [dm, dother])
	destination_position = destination_house.position
	suburb.set_target_house([dm, dother], destination_house)
	destination_house.build_guides(job, pickup_house.items)


## Kandydaci na dom ze zlecenia, za którymi jest miejsce na ogród (moduły parku) - co najmniej `need` w głąb.
func _with_garden(cands: Array[Vector2i], need: float = M * 0.5) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in cands:
		var f: int = _face[c]
		var pair: Vector2i = c + (Vector2i(1, 0) if f in [N, S] else Vector2i(0, 1))
		if suburb.back_available([c, pair], f) >= need:
			out.append(c)
	return out


# --- 4. Budowa ---------------------------------------------------------------------------

## Ziemia tylko pod miastem - dookoła jest teren z CityEdge (wzgórza, woda, nabrzeże).
func _build_ground() -> void:
	var r: Rect2 = _city_rect()
	var size := Vector3(r.size.x, 1.0, r.size.y)
	var center := Vector3(r.get_center().x, -0.5, r.get_center().y)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(4, 0, 4)
	shape.shape = box
	shape.position = center
	_collision.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(Color(0.33, 0.5, 0.29))
	mesh.mesh = bm
	mesh.position = center - Vector3(0, 0.012, 0)  # pod trawą Siedziby (bez migotania)
	add_child(mesh)


func _build_roads() -> void:
	var y: float = -(0.073 * S_CITY * ROAD_FLAT) + 0.004  # asfalt 4 mm nad ziemią
	var keys: Array = _road_mask.keys()
	keys.sort()
	for m: Vector2i in keys:
		var mask: int = _road_mask[m]
		var tile: String
		var base: int
		match _bits(mask):
			4:
				tile = "road_junction"
				base = N | E | S | W
			3:
				tile = "road_tsplit"
				base = N | E | S
			2:
				if mask == (N | S) or mask == (E | W):
					tile = "road_straight"
					base = N | S
					if _is_crossing_spot(m) and _rng.randf() < 0.5:
						tile = "road_straight_crossing"
						crossings[m] = true
				else:
					tile = "road_corner"
					base = E | S
			_:
				tile = "road_straight"
				base = N | S
		var rot: float = _rotation_for(base, mask)
		var t := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(S_CITY, S_CITY * ROAD_FLAT, S_CITY)),
				_center(m) + Vector3(0, y, 0))
		_add(CITY % tile, t)
		if tile == "road_straight" and not _edge.stubs.has(m):
			_to_decorate.append([m, mask])


## Kafle tuż przy skrzyżowaniu dostają czasem pasy dla pieszych.
func _is_crossing_spot(m: Vector2i) -> bool:
	for d: int in DIRS:
		if _bits(_road_mask.get(m + DIRS[d], 0)) >= 3:
			return true
	return false


## Latarnie i zaparkowane auta na prostych odcinkach.
func _decorate_straight(m: Vector2i, mask: int) -> void:
	var along_x: bool = mask == (E | W)
	var perp := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var c: Vector3 = _center(m)
	if _near_hq_entrance(c) or _type.get(m + (Vector2i(0, 1) if along_x else Vector2i(1, 0)), EMPTY) == TARGET \
			or _type.get(m - (Vector2i(0, 1) if along_x else Vector2i(1, 0)), EMPTY) == TARGET:
		return
	var lamp_side: float = 0.0
	if _rng.randf() < 0.4:
		var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
		lamp_side = side
		var pos: Vector3 = c + perp * (3.8 * side)
		var to_road: Vector3 = -perp * side
		var rot: float = atan2(to_road.z, -to_road.x)  # ramię latarni = lokalne -X
		if not _near_gate(pos, GATE_W * 0.5 + 1.0):
			lamps.add(pos, rot)  # (rysowanie, kolizja i przewracanie - StreetLamps)
	var step := Vector2i(1, 0) if along_x else Vector2i(0, 1)
	var calm: bool = _road_mask.get(m + step, 0) == mask and _road_mask.get(m - step, 0) == mask
	if _rng.randf() < 0.1 and calm:
		# Zaparkowane na poboczu, dwoma kołami na chodniku (pasy zostają wolne dla ruchu),
		# nie tuż przy skrzyżowaniu ani zakręcie (tam auta skręcają szerzej).
		var side: float = -lamp_side if lamp_side != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
		var pos: Vector3 = c + perp * (3.75 * side) + Vector3(0, 0.243, 0)
		var heading: float = (PI * 0.5 if along_x else 0.0) + (PI if _rng.randf() < 0.5 else 0.0)
		if not _near_gate(pos, GATE_W * 0.5 + 2.5):
			add_parked(pos, heading)


func _near_hq_entrance(p: Vector3) -> bool:
	return absf(p.x - ORIGIN.x) < 1.0 and p.z > DRIVEWAY_Z.x - 12.0 and p.z < DRIVEWAY_Z.y + 12.0


func _build_blocks() -> void:
	var used: Dictionary = {}
	for plot: Dictionary in _plots:
		_build_plot(plot)
		for pm: Vector2i in plot["mods"]:
			used[pm] = true
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if used.has(m):
			continue
		if suburb.lot_of.has(m):  # przedmieście: działka z ogrodem (SuburbBuilder)
			var idx: int = suburb.lot_of[m]
			for lm: Vector2i in suburb.lots[idx]["mods"]:
				used[lm] = true
			suburb.build_lot(idx)
			continue
		if _type[m] == PARK and suburb.yard_claims.has(m):
			used[m] = true  # ogród za domem - buduje go działka
			continue
		match _type[m]:
			BUILDING:
				var district: int = _district_of(m)
				var d: int = _face[m]
				var along := Vector2i(1, 0) if d in [N, S] else Vector2i(0, 1)
				var other: Vector2i = m + along
				if _rng.randf() < VACANT_CHANCE[district]:
					_place_yard(m, district)  # pusta działka: ogród / parking / plac
				# Działka na dwa moduły wzdłuż ulicy (większe domy, hale, biurowce).
				elif _rng.randf() < PAIR_CHANCE[district] and not used.has(other) \
						and _type.get(other, EMPTY) == BUILDING and _face.get(other, 0) == d \
						and _district_of(other) == district:
					used[other] = true
					_place_lot((_center(m) + _center(other)) * 0.5, d, 2, district, false, _street_key(m, d))
				else:
					_place_lot(_center(m), d, 1, district, false, _street_key(m, d))
			BOUNDARY:
				_edge.build_module(m)
			PARK:
				_place_yard(m, _district_of(m))
		used[m] = true


## Czy prostokąt (połówki wzdłuż X i Z świata) w punkcie `p` modułu śródmieścia sięga pasa
## chodnika przy ulicy.
func _on_walkway(m: Vector2i, p: Vector3, half: Vector2) -> bool:
	var rel: Vector3 = p - _center(m)
	for d: int in DIRS:
		var r: float = half.x if DIRS[d].x != 0 else half.y
		if _type.get(m + DIRS[d], EMPTY) == ROAD and rel.dot(Vector3(DIRS[d].x, 0, DIRS[d].y)) + r > M * 0.5 - SHOP_WALK:
			return true
	return false


## Moduł, w którym leży punkt (świat).
func _module_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - ORIGIN.x) / M), roundi((p.z - ORIGIN.y) / M))


## Chodniki śródmieścia (przedmieścia rejestruje SuburbBuilder.build_sidewalks): pas przed
## budynkiem przy każdej ulicy obok modułu. Kamienice KayKit stoją na całym module - linia
## marszu odsuwa się od ich frontu (najwyżej do krawędzi zaparkowanych aut).
func _register_walkways() -> void:
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if _type[m] != BUILDING or _district_of(m) == SUBURBAN or suburb.lot_of.has(m):
			continue
		for d: int in DIRS:
			if _type.get(m + DIRS[d], EMPTY) != ROAD:
				continue
			var line: float = WALK_LINE
			if _front_reach.has(m):
				var reach: Vector3 = _front_reach[m]  # bok, front, tył
				var r: float = reach.y if d == _face[m] else (reach.z if d == TrafficManager.opposite(_face[m]) else reach.x)
				line = clampf(r + 0.4, WALK_LINE, 4.1)
			walkways[Vector3i(m.x, m.y, d)] = line


## Pierzeja = ulica, przy której stoi działka, i strona ulicy (żeby sąsiedzi się nie powtarzali).
func _street_key(m: Vector2i, d: int) -> String:
	var road: Vector2i = m + DIRS[d]
	return "%d:%d" % [d, road.y if d in [N, S] else road.x]


## Budynek na działce: `width` modułów wzdłuż ulicy, front w stronę `d`.
func _place_lot(center: Vector3, d: int, width: int, district: int, boundary: bool, street: String = "") -> void:
	var dir: Vector2i = DIRS[d]
	var lot := Vector2(M * width - 1.2, M - 0.6)
	# Śródmieście: przed budynkiem (i z boku, przy bocznej ulicy na rogu) zostaje pas chodnika.
	var lot_shift := Vector2.ZERO  ## przesunięcie środka działki: x wzdłuż ulicy, y do ulicy
	if (district == COMMERCIAL or district == INDUSTRIAL) and not boundary:
		lot.y -= SHOP_WALK - 0.3
		lot_shift.y = -(SHOP_WALK - 0.3) * 0.5
		var behind: Vector3 = center - Vector3(dir.x, 0, dir.y) * M
		if _type.get(_module_at(behind), EMPTY) == ROAD:  # ulica też z tyłu
			lot.y -= SHOP_WALK - 0.3
			lot_shift.y += (SHOP_WALK - 0.3) * 0.5
		var along_i := Vector2i(-dir.y, dir.x)
		for side: int in [-1, 1]:
			var end: Vector3 = center + Vector3(along_i.x, 0, along_i.y) * side * (M * width * 0.5 + M * 0.5)
			if _type.get(_module_at(end), EMPTY) == ROAD:
				lot.x -= SHOP_WALK - 0.6
				lot_shift.x -= side * (SHOP_WALK - 0.6) * 0.5
	if district == COMMERCIAL or district == INDUSTRIAL:
		_flat_box(center, Vector2(M * width, M) if d in [N, S] else Vector2(M, M * width),
				PAVING[district], 0.012)
	# Stare kamienice KayKit (z podstawą 9 x 9 m) w śródmieściu i na obrzeżu.
	var kaykit_chance: float = 0.3 if district == COMMERCIAL else 0.0
	if boundary:
		kaykit_chance = [0.45, 0.35, 0.15][district]
	if width == 1 and _rng.randf() < kaykit_chance:
		var letter: String = BUILDINGS[_rng.randi_range(0, BUILDINGS.size() - 1)]
		var recent_k: Array = _recent.get(street, [])
		if ("kaykit|" + letter) in recent_k:
			letter = BUILDINGS[(BUILDINGS.find(letter) + _rng.randi_range(1, BUILDINGS.size() - 1)) % BUILDINGS.size()]
		recent_k.append("kaykit|" + letter)
		_recent[street] = recent_k.slice(-2)
		_place_kaykit(center, d, letter)
		return
	# Na obrzeżu przedmieść: niskie kamienice i domy z paczki Commercial (zwarta, ale różna pierzeja).
	var pick_district: int = COMMERCIAL if boundary and district == SUBURBAN else district
	var choice: Array = _pick_model(pick_district, lot, boundary and district != SUBURBAN, _recent.get(street, []))
	if choice.is_empty():
		return
	var path: String = choice[0]
	var s: float = choice[1]
	var variant: int = choice[2]
	var recent: Array = _recent.get(street, [])
	recent.append("%s|%d" % [path, variant])
	_recent[street] = recent.slice(-2)

	# Nie od linijki: cofnięcie od ulicy, przesunięcie w bok i lekki obrót w granicach działki.
	var rule: Array = PLACEMENT[district] if not boundary else [0.0, 0.25, 0.4, 2.0]
	var box: AABB = _model_aabb(path)
	var size: Vector3 = box.size * s
	var to_road := Vector3(dir.x, 0, dir.y)
	var along := Vector3(-to_road.z, 0, to_road.x)
	var slack_depth: float = maxf(lot.y - size.z, 0.0)
	var slack_side: float = maxf(lot.x - size.x, 0.0)
	var setback: float = slack_depth * _rng.randf_range(rule[0], rule[1])
	var place: Vector3 = center + to_road * (slack_depth * 0.5 - setback + lot_shift.y) \
			+ along * (slack_side * 0.5 * rule[2] * _rng.randf_range(-1.0, 1.0) + lot_shift.x)
	var yaw: float = deg_to_rad(rule[3]) * _rng.randf_range(-1.0, 1.0)
	var rot: float = atan2(-float(dir.x), -float(dir.y)) + yaw  # front modeli Kenney = lokalne -Z
	var house_basis := Basis(Vector3.UP, rot)
	var c := box.get_center()
	var pos: Vector3 = place - house_basis * Vector3(c.x * s, 0.0, c.z * s) + Vector3(0, 0.012, 0)
	_add(path, Transform3D(house_basis.scaled(Vector3.ONE * s), pos), variant)
	_building_collider(path, Vector3.ONE * s, house_basis, pos, place + Vector3(0, size.y * 0.5, 0), size, rot)
	_house_rect = [place, size, rot]
	if district == INDUSTRIAL and (boundary or _rng.randf() < 0.3):
		# Komin za halą albo obok niej - tylko tam, gdzie jest wolne miejsce (nie w środku hali).
		var ch: String = IND % ["chimney-medium", "chimney-basic", "chimney-small"][_rng.randi_range(0, 2)]
		var hs: float = _rng.randf_range(5.5, 8.0)
		var side_sign: float = 1.0 if _rng.randf() < 0.5 else -1.0
		var rel: Vector3 = place - center
		var back_free: float = rel.dot(to_road) - size.z * 0.5 + lot.y * 0.5
		var left_free: float = rel.dot(along) - size.x * 0.5 + lot.x * 0.5
		var right_free: float = lot.x * 0.5 - rel.dot(along) - size.x * 0.5
		var spot := Vector3.INF
		if back_free >= 2.2:
			spot = center - to_road * (lot.y * 0.5 - back_free * 0.5) + along * lot.x * 0.3 * side_sign
		elif maxf(left_free, right_free) >= 2.2:
			var gap: float = left_free if left_free >= right_free else right_free
			var sgn: float = -1.0 if left_free >= right_free else 1.0
			spot = center + along * sgn * (lot.x * 0.5 - gap * 0.5) - to_road * lot.y * 0.25
		if spot != Vector3.INF:
			_add(ch, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * hs), spot), _rng.randi_range(0, 3))
			_box_collider(spot + Vector3(0, 4, 0), Vector3(1.5, 8, 1.5), 0.0)
	if district == SUBURBAN and not boundary:
		var gaps: Array = _house_access(path, s, house_basis, pos, center, d, lot)
		_suburban_garden(center, d, lot, setback, gaps)


func _place_kaykit(center: Vector3, d: int, letter: String) -> void:
	var dir: Vector2i = DIRS[d]
	var rot: float = atan2(float(dir.x), float(dir.y))  # front KayKit = lokalne +Z
	var kit_basis := Basis(Vector3.UP, rot)
	# Różna wysokość kondygnacji: ta sama podstawa 9 x 9 m, budynek od 85% do 120% wysokości.
	var tall: float = _rng.randf_range(0.85, 1.2)
	_add(CITY % ("building_" + letter), Transform3D(kit_basis.scaled(Vector3(S_CITY, S_CITY * tall, S_CITY)), center + Vector3(0, -BASE_SINK * tall + 0.006, 0)))
	var bare: String = CITY % ("building_" + letter + "_withoutBase")
	var box: AABB = _model_aabb(bare)
	var lc := box.get_center() * S_CITY
	var h: float = box.size.y * S_CITY * tall
	# Jak daleko w stronę ulicy (front = lokalne +Z) i na boki sięga budynek - pod chodnik.
	_front_reach[_module_at(center)] = Vector3(maxf(-box.position.x, box.end.x), box.end.z, -box.position.z) * S_CITY
	_building_collider(bare, Vector3(S_CITY, S_CITY * tall, S_CITY), kit_basis, center,
			center + kit_basis * Vector3(lc.x, 0, lc.z) + Vector3(0, h * 0.5, 0), Vector3(box.size.x * S_CITY, h, box.size.z * S_CITY), rot)


## Losuje model danej dzielnicy, który zmieści się na działce w rozsądnej skali.
## Zwraca [ścieżka, skala] albo [].
func _pick_model(district: int, lot: Vector2, boundary: bool, avoid: Array = []) -> Array:
	var spec: Dictionary = CATALOG[district]
	var names: Array = spec["tall"] if boundary and spec.has("tall") else spec["models"]
	var options: Array = []
	# Tylko modele, które zmieszczą się w skali z drzwiami na wzrost postaci (najpierw zwykłe
	# drzwi, na ciasnej działce trochę niższe). Gdy żaden - [] (działka zostaje ogrodem / placem).
	for door_h: float in [DOOR_MIN_H, DOOR_MIN_H_TIGHT]:
		for n: String in names:
			var path: String = spec["path"] % n
			var size: Vector3 = _model_aabb(path).size
			var smin: float = maxf(spec["min_scale"] * 0.85, _door_min_scale(path, door_h))
			var fit: float = minf(maxf(spec["max_scale"], smin), minf(lot.x / size.x, lot.y / size.z))
			if fit >= smin:
				options.append([path, fit, smin])
		if not options.is_empty():
			break
	if options.is_empty():
		return []
	var kit: String = _kit_of(options[0][0])
	var variants: int = 1 + (VARIATIONS[kit] as Array).size() if VARIATIONS.has(kit) else 1
	# Kilka prób, żeby nie powtórzyć modelu ani koloru dwóch ostatnich sąsiadów z pierzei.
	for attempt in 6:
		var pick: Array = options[_rng.randi_range(0, options.size() - 1)]
		var variant: int = _rng.randi_range(0, variants - 1)
		var same_model: bool = false
		for a: String in avoid:
			if a.begins_with(pick[0] + "|"):
				same_model = true
		if same_model and attempt < 5:
			continue
		var fit: float = pick[1]
		var pick_scale: float = _rng.randf_range(maxf(float(pick[2]), fit * 0.82), fit)
		return [pick[0], pick_scale, variant]
	return []


## Drzwi wejściowe w skali świata mają mieć co najmniej tyle [m] - postać ma ~1,7-1,8 m
## (modele Kenney mają drzwi 0,27 j., więc w skali 6 wychodziły drzwi na 1,6 m).
const DOOR_MIN_H: float = 2.05
## Ciasna działka: drzwi co najmniej tyle (nadal wyżej niż postać). Gdy i tak nic się nie
## mieści - działka zostaje ogrodem / placem zamiast domku z drzwiami "dla krasnali".
const DOOR_MIN_H_TIGHT: float = 1.9


## Najmniejsza skala modelu, przy której jego drzwi (nie bramy garażowe) mają DOOR_MIN_H; 0 = bez drzwi.
func _door_min_scale(path: String, door_h: float = DOOR_MIN_H) -> float:
	var h: float = 0.0
	for o: Array in _openings(path):
		if not bool(o[2]) and o.size() > 4:
			h = maxf(h, float(o[4]))
	return door_h / h if h > 0.05 else 0.0


func _kit_of(path: String) -> String:
	for kit: String in VARIATIONS:
		if path.contains("/" + kit + "/"):
			return kit
	return ""


## Ścieżka do drzwi i podjazd do bramy garażowej (położenie odczytane z modelu domu),
## czasem auto na podjeździe. Zwraca zajęte odcinki frontu [przesunięcie wzdłuż ulicy, pół szerokości].
func _house_access(path: String, s: float, house_basis: Basis, pos: Vector3, center: Vector3, d: int, lot: Vector2) -> Array:
	var dir: Vector2i = DIRS[d]
	var to_road := Vector3(dir.x, 0, dir.y)
	var along := Vector3(-to_road.z, 0, to_road.x)
	var road_basis := Basis(Vector3.UP, atan2(to_road.x, to_road.z))
	var front_line: float = (center + to_road * (lot.y * 0.5 + 0.3)).dot(to_road)
	var gaps: Array = []
	for o: Array in _openings(path):
		var at: Vector3 = pos + house_basis * (Vector3(o[0], 0.0, o[3]) * s)
		var length: float = front_line - at.dot(to_road)
		if length < 0.6:
			continue
		var garage: bool = o[2]
		var width: float = (o[1] * s + 0.8) if garage else 1.3
		var mid: Vector3 = at + to_road * (length * 0.5)
		_merge_box(Transform3D(road_basis, Vector3(mid.x, 0.016, mid.z)), Vector3(width, 0.03, length),
				Color(0.6, 0.59, 0.56) if garage else Color(0.74, 0.69, 0.6))
		gaps.append([(at - center).dot(along), width * 0.5 + 0.4])
		# Auto na podjeździe tylko, gdy zmieści się przed całym domem (kolizja domu to jego
		# pełny obrys, więc auto przy cofniętej bramie wchodziłoby w niewidzialną ścianę).
		var house_front: float = -INF
		if not _house_rect.is_empty():
			var hr: Vector3 = (_house_rect[0] as Vector3)
			house_front = hr.dot(to_road) + (_house_rect[1] as Vector3).z * 0.5 + 0.3
		if garage and length > 5.0 and front_line - house_front >= 4.7 and _rng.randf() < 0.4:
			var car_pos: Vector3 = at + to_road * (length - 2.4) + Vector3(0, 0.26, 0)
			var heading: float = atan2(to_road.x, to_road.z) + (PI if _rng.randf() < 0.5 else 0.0)
			add_parked(car_pos, heading)
	return gaps


var _openings_cache: Dictionary = {}
## Ostatnio postawiony dom: [środek, wymiary, obrót] - ogródek i podjazd go omijają.
var _house_rect: Array = []


## Czy punkt leży w obrysie ostatniego domu (z zapasem).
func _in_house(p: Vector3, margin: float) -> bool:
	if _house_rect.is_empty():
		return false
	var local: Vector3 = Basis(Vector3.UP, _house_rect[2]).inverse() * (p - (_house_rect[0] as Vector3))
	var size: Vector3 = _house_rect[1]
	return absf(local.x) < size.x * 0.5 + margin and absf(local.z) < size.z * 0.5 + margin


## Drzwi i bramy garażowe na froncie modelu (ciemne prostokąty przy ziemi, ściana -Z).
## [środek x, szerokość, garaż?, z frontu] w jednostkach modelu.
func _openings(path: String) -> Array:
	if _openings_cache.has(path):
		return _openings_cache[path]
	var spans: Array = []
	var model: Node3D = (load(path) as PackedScene).instantiate()
	for mi: MeshInstance3D in _meshes(model):
		var mesh := mi.mesh as ArrayMesh
		var local: Transform3D = _relative(mi, model)
		for surf in mesh.get_surface_count():
			var mat := mesh.surface_get_material(surf) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var img: Image = mat.albedo_texture.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			var arr: Array = mesh.surface_get_arrays(surf)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size(), 3):
				var a: Vector3 = local * v[idx[t]]
				var b: Vector3 = local * v[idx[t + 1]]
				var c: Vector3 = local * v[idx[t + 2]]
				if (c - a).cross(b - a).normalized().z > -0.9 or minf(a.y, minf(b.y, c.y)) > 0.02:
					continue
				var u: Vector2 = (uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0
				var col: Color = img.get_pixel(clampi(int(u.x * img.get_width()), 0, img.get_width() - 1),
						clampi(int(u.y * img.get_height()), 0, img.get_height() - 1))
				if col.get_luminance() < 0.33:
					spans.append([minf(a.x, minf(b.x, c.x)), maxf(a.x, maxf(b.x, c.x)), a.z, maxf(a.y, maxf(b.y, c.y))])
	model.free()
	spans.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var merged: Array = []
	for sp: Array in spans:
		if not merged.is_empty() and sp[0] <= merged[-1][1] + 0.005 and absf(sp[2] - merged[-1][2]) < 0.05:
			merged[-1][1] = maxf(merged[-1][1], sp[1])
			merged[-1][3] = maxf(merged[-1][3], sp[3])
		else:
			merged.append(sp.duplicate())
	var out: Array = []
	for m: Array in merged:
		var w: float = m[1] - m[0]
		if w > 0.08:
			out.append([(m[0] + m[1]) * 0.5, w, w >= 0.2, m[2], m[3]])  # środek, szer., garaż, z, wysokość
	_openings_cache[path] = out
	return out


## Ogródek przed i za domem: płotek, drzewka, donice (z przerwami na ścieżki i podjazdy).
func _suburban_garden(center: Vector3, d: int, lot: Vector2, setback: float, gaps: Array = []) -> void:
	var dir: Vector2i = DIRS[d]
	var to_road := Vector3(dir.x, 0, dir.y)
	var along := Vector3(-to_road.z, 0, to_road.x)
	var rot: float = atan2(-float(dir.x), -float(dir.y))
	var tree_side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var free := func(off: float, half: float) -> bool:
		for g: Array in gaps:
			if absf(off - g[0]) < half + g[1]:
				return false
		return true
	var tree_at: Vector3 = center + along * (lot.x * 0.5 - 0.8) * tree_side + to_road * (lot.y * 0.5 - 0.7)
	if _rng.randf() < 0.7 and free.call((lot.x * 0.5 - 0.8) * tree_side, 0.6) and not _in_house(tree_at, 0.5):
		var p: Vector3 = tree_at
		_add(SUB % ("tree-large" if _rng.randf() < 0.5 else "tree-small"), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 8.0), p))
		_box_collider(p + Vector3(0, 1.5, 0), Vector3(0.5, 3.0, 0.5), 0.0)
	var pl_side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var planter_at: Vector3 = center - along * (lot.x * 0.5 - 1.2) * pl_side + to_road * (lot.y * 0.5 - 0.5)
	if _rng.randf() < 0.5 and free.call(-(lot.x * 0.5 - 1.2) * pl_side, 0.5) and not _in_house(planter_at, 0.3):
		var p2: Vector3 = planter_at
		_add(SUB % "planter", Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * 4.0), p2))
	if setback > 1.6 and _rng.randf() < 0.35:
		# Niski żywopłot wzdłuż chodnika z przerwą na wejście (bez kolizji - to tylko krzaki).
		var n: int = int(lot.x / 0.9)
		for k in n:
			var t: float = (k + 0.5) / n - 0.5
			if not free.call(t * lot.x, 0.45) or (gaps.is_empty() and absf(t) < 0.12):
				continue
			var p3: Vector3 = center + to_road * (lot.y * 0.5 - 0.3) + along * t * lot.x
			_add(NATURE % "Bush_2_A_Color1", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.6, 2.0)), p3))


## Wnętrze kwartału zależnie od dzielnicy.
func _place_yard(m: Vector2i, district: int) -> void:
	var c: Vector3 = _center(m)
	# Plac/parking ma sens tylko z wjazdem z ulicy. Moduł w głębi kwartału (bez ulicy) obok
	# domów z ogrodami to zieleń, a nie asfalt zamknięty płotami ze wszystkich stron.
	var by_road: bool = _type.get(m, EMPTY) == BUILDING
	if district == COMMERCIAL and not by_road and _near_suburb(m):
		_place_park(m)
		return
	match district:
		INDUSTRIAL:
			_flat_box(c, Vector2(M, M), PAVING[INDUSTRIAL], 0.012)
			# Przy ulicy wszystko mieści się przed pasem chodnika (do 2,9 m od środka modułu).
			var roll: float = _rng.randf()
			if roll < 0.5:  # kontenery w rzędach
				var rot: float = PI * 0.5 * _rng.randi_range(0, 1)
				var rows: int = _rng.randi_range(1, 3)
				if by_road:
					rows = mini(rows, 2)
				for k in rows:
					var off := Vector3((-1.3 * (rows - 1) if by_road else -2.6) + k * 2.6, 0, 0).rotated(Vector3.UP, rot)
					var stack: int = _rng.randi_range(1, 2)
					for level in stack:
						var model_name: String = "shipping-container-" + ["a", "b", "c"][_rng.randi_range(0, 2)]
						_add(IND % model_name, Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * 6.0), c + off + Vector3(0, level * 2.1, 0)))
					_box_collider(c + off + Vector3(0, stack * 1.05, 0), Vector3(2.3, stack * 2.1, 5.0), rot)
			elif roll < 0.8:
				var model_name: String = ["detail-tank-large", "detail-tank", "water-tower"][_rng.randi_range(0, 2)]
				var s: float = 5.0 if model_name == "detail-tank-large" else 6.0
				var yaw: float = _rng.randf() * TAU
				if by_road and model_name == "detail-tank-large":
					s = 3.4
					yaw = snappedf(yaw, PI * 0.5)
				_add(IND % model_name, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), c))
				var b: AABB = _model_aabb(IND % model_name)
				_box_collider(c + Vector3(0, b.size.y * s * 0.5, 0), Vector3(b.size.x, b.size.y, b.size.z) * s * 0.8, 0.0)
			else:
				_add(IND % "solar-panel-landscape-group", Transform3D(Basis(Vector3.UP, PI * 0.5 * _rng.randi_range(0, 3)).scaled(Vector3.ONE * (3.6 if by_road else 5.0)), c))
		COMMERCIAL:
			_flat_box(c, Vector2(M, M), PAVING[COMMERCIAL], 0.012)
			var roll: float = _rng.randf()
			if roll < 0.3 and not by_road:
				roll = 0.7  # bez wjazdu - zamiast parkingu drzewa z ławką
			if roll < 0.3:  # parking: rząd miejsc z kilkoma autami
				var along_x: bool = _rng.randf() < 0.5
				var lane := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
				var nose := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
				for k in 4:
					var spot: Vector3 = c + lane * (-3.45 + k * 2.3)
					if by_road and _on_walkway(m, spot, Vector2(1.15, 2.3) if along_x else Vector2(2.3, 1.15)):
						continue  # skrajne miejsce wchodziłoby na chodnik
					_visual_box(spot + lane * 1.15 + Vector3(0, 0.013, 0), Vector3(0.12, 0.02, 4.6) if along_x else Vector3(4.6, 0.02, 0.12), 0.0, Color(0.92, 0.92, 0.9))
					if _rng.randf() < 0.7:
						var heading: float = atan2(nose.x, nose.z) + (PI if _rng.randf() < 0.5 else 0.0)
						var cp: Vector3 = spot + Vector3(0, 0.26, 0)
						add_parked(cp, heading)
			elif roll < 0.6:  # pusty plac (dawniej stoliki z parasolami - losowania zostają, żeby
				# reszta miasta dla danego seeda wyglądała tak samo)
				for k in _rng.randi_range(2, 3):
					for r in 4:
						_rng.randf()
			else:
				for k in 2:
					var p2: Vector3 = c + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
					p2 = c + (p2 - c).clamp(Vector3(-2.4, 0, -2.4), Vector3(2.4, 0, 2.4)) if by_road else p2  # korona nad chodnikiem
					_add(NATURE % TREES[_rng.randi_range(0, TREES.size() - 1)], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 1.4), p2))
					_box_collider(p2 + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6), 0.0)
				_city_bench(c)
		_:
			_place_park(m)


## Ławka KayKit w parku / na placu - z kolizją (wcześniej piesi i gracze przez nią przechodzili).
func _city_bench(c: Vector3) -> void:
	var yaw: float = _rng.randf() * TAU
	_add(CITY % "bench", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * S_CITY), c))
	var box: AABB = _model_aabb(CITY % "bench")
	var size: Vector3 = box.size * S_CITY
	_box_collider(c + Vector3(0, size.y * 0.5, 0), size, yaw)


## Czy obok modułu (także po skosie) są działki przedmieścia (dom z ogrodem lub ogród).
func _near_suburb(m: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var n: Vector2i = m + Vector2i(dx, dz)
			if n == m:
				continue
			if suburb.lot_of.has(n) or suburb.yard_claims.has(n) or \
					(_type.get(n, EMPTY) in [BUILDING, PARK] and _district_of(n) == SUBURBAN):
				return true
	return false


func _place_park(m: Vector2i) -> void:

	var c: Vector3 = _center(m)
	var roll: float = _rng.randf()
	if roll < 0.55:  # kępa drzew
		for k in _rng.randi_range(1, 3):
			var p: Vector3 = c + Vector3(_rng.randf_range(-3.0, 3.0), 0, _rng.randf_range(-3.0, 3.0))
			var s: float = _rng.randf_range(1.3, 1.8)
			_add(NATURE % TREES[_rng.randi_range(0, TREES.size() - 1)],
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
			_box_collider(p + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6), 0.0)
	elif roll < 0.8:  # krzaki i ławka
		for k in _rng.randi_range(2, 4):
			var p: Vector3 = c + Vector3(_rng.randf_range(-3.5, 3.5), 0, _rng.randf_range(-3.5, 3.5))
			_add(NATURE % BUSHES[_rng.randi_range(0, BUSHES.size() - 1)],
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 2.0), p))
		_city_bench(c)
	else:  # skwer: krzewy wokół ławki i niskie drzewko
		for k in _rng.randi_range(3, 5):
			var p3: Vector3 = c + Vector3(_rng.randf_range(-3.8, 3.8), 0, _rng.randf_range(-3.8, 3.8))
			_add(NATURE % BUSHES[_rng.randi_range(0, BUSHES.size() - 1)],
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 2.2), p3))
		_city_bench(c)


# --- Zakłady przemysłowe ------------------------------------------------------------------
## Działka zakładu to prostokąt modułów w dzielnicy przemysłowej: `w` modułów wzdłuż ulicy,
## `k` w głąb kwartału (zabiera też moduły z wnętrza kwartału). Na niej (od ulicy):
## ogrodzenie (siatka albo betonowe płyty) z bramą przesuwną i szlabanem przy jednym boku,
## od bramy w głąb - pas dojazdowy z placem składowym (kontenery, palety, beczki, kontener
## na śmieci, zbiornik), obok - parking przed halą, hala cofnięta do tyłu działki.
## Układ w lokalnych współrzędnych działki: u - wzdłuż ulicy, v - w głąb (0 = krawędź ulicy).
## Od każdej ulicy (front, bok na rogu, tył) zostaje pas chodnika - ogrodzenie stoi za nim.

## Rozmiary działek [w, k] od najbardziej pożądanych (2 moduły w głąb = dużo terenu).
const PLOT_SIZES: Array = [[3, 2], [2, 2], [2, 1]]
const PLOT_CHANCE: float = 0.9
const PLOT_MAX_SCALE: float = 9.0    ## hale na dużych działkach mogą być większe niż przy ulicy
const PLOT_MIN_SCALE: float = 4.5
const FENCE_H: float = 2.0
const FENCE_INSET: float = 0.3       ## ogrodzenie tyle od chodnika (granicy działki bez ulicy)
const GATE_W: float = 6.0
const GATE_SIDE: float = 1.2         ## odstęp bramy od bocznego ogrodzenia
const LANE_W: float = 7.5            ## pas od bramy w głąb działki: dojazd + plac składowy
const PARK_DEPTH: float = 5.4        ## rząd miejsc parkingowych przy ogrodzeniu od ulicy
const PARK_SPACE: float = 2.6
const C_POST := Color(0.28, 0.31, 0.3)
const C_PLINTH := Color(0.6, 0.59, 0.56)
const C_PANEL_CONCRETE := Color(0.66, 0.65, 0.62)
const C_GROOVE := Color(0.55, 0.54, 0.52)
const C_LOT_ASPHALT := Color(0.3, 0.3, 0.32)
const C_LINE := Color(0.9, 0.9, 0.86)
const NEW_ASSET: String = "res://nowe_assety/%s.glb"

var _plots: Array = []           ## [{mods, center, d, w, k, gate (+1/-1), concrete}]
var _plot_of: Dictionary = {}    ## moduł -> indeks działki
var _gates: Array[Vector3] = []  ## środki bram przy chodniku (przed nimi bez latarni i aut)
var _merged_mesh: Dictionary = {}  ## siatka ogrodzeń (osobny materiał) - kwadrat -> _MeshAcc
var _wire_mat: StandardMaterial3D


func _plan_plots() -> void:
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if _plot_of.has(m) or _type[m] != BUILDING or _district_of(m) != INDUSTRIAL:
			continue
		if _rng.randf() > PLOT_CHANCE:
			continue
		var d: int = _face[m]
		var along := Vector2i(1, 0) if d in [N, S] else Vector2i(0, 1)
		var inward: Vector2i = -DIRS[d]
		var sizes: Array = PLOT_SIZES.duplicate()
		if _rng.randf() < 0.4:
			sizes[0] = PLOT_SIZES[1]
			sizes[1] = PLOT_SIZES[0]
		for sz: Array in sizes:
			var mods: Array[Vector2i] = []
			var ok: bool = true
			for i in int(sz[0]):
				for j in int(sz[1]):
					var mm: Vector2i = m + along * i + inward * j
					var tp: int = _type.get(mm, EMPTY)
					if _plot_of.has(mm) or not (tp == BUILDING or tp == PARK) or _district_of(mm) != INDUSTRIAL:
						ok = false
					elif j == 0 and (tp != BUILDING or _face.get(mm, 0) != d):
						ok = false  # cały front działki przy tej samej ulicy
					mods.append(mm)
			if ok:
				_add_plot(mods, d, sz[0], sz[1])
				break


func _add_plot(mods: Array[Vector2i], d: int, w: int, k: int) -> void:
	var center := Vector3.ZERO
	for mm: Vector2i in mods:
		center += _center(mm)
		_plot_of[mm] = _plots.size()
		_type[mm] = BUILDING
		_face[mm] = d
	center /= mods.size()
	var plot: Dictionary = {"mods": mods, "center": center, "d": d, "w": w, "k": k,
			"gate": 1.0 if _rng.randf() < 0.5 else -1.0, "concrete": _rng.randf() < 0.4}
	var f: Array = _plot_frame(plot)
	plot["in"] = _plot_insets(plot)
	var e_s: float = w * M * 0.5 - float(plot["in"][1 if float(plot["gate"]) > 0.0 else 0])
	var gate_u: float = float(plot["gate"]) * (e_s - GATE_SIDE - GATE_W * 0.5)
	_gates.append(center + (f[0] as Vector3) * (k * M * 0.5) + (f[1] as Vector3) * gate_u)
	_plots.append(plot)


## Odsunięcie ogrodzenia od granicy działki: [bok -u, bok +u, tył] - przy ulicy o pas chodnika.
func _plot_insets(plot: Dictionary) -> Array:
	var f: Array = _plot_frame(plot)
	var to_road: Vector3 = f[0]
	var along: Vector3 = f[1]
	var c: Vector3 = plot["center"]
	var W: float = int(plot["w"]) * M
	var D: float = int(plot["k"]) * M
	var walk: float = SuburbBuilder.SIDEWALK_W
	var out: Array = []
	for sg: float in [-1.0, 1.0]:
		var road: bool = false
		for j in int(plot["k"]):
			var q: Vector3 = c + along * sg * (W * 0.5 + M * 0.5) + to_road * (D * 0.5 - M * 0.5 - j * M)
			road = road or _type.get(_module_at(q), EMPTY) == ROAD
		out.append(FENCE_INSET + (walk if road else 0.0))
	var back: bool = false
	for i in int(plot["w"]):
		var q: Vector3 = c - to_road * (D * 0.5 + M * 0.5) + along * (-W * 0.5 + M * 0.5 + i * M)
		back = back or _type.get(_module_at(q), EMPTY) == ROAD
	out.append(FENCE_INSET + (walk if back else 0.0))
	return out


## [w stronę ulicy, wzdłuż ulicy] - osie lokalne działki.
func _plot_frame(plot: Dictionary) -> Array:
	var d: int = plot["d"]
	var to_road := Vector3(DIRS[d].x, 0, DIRS[d].y)
	return [to_road, Vector3(-to_road.z, 0, to_road.x)]


func _near_gate(p: Vector3, r: float) -> bool:
	for g: Vector3 in _gates:
		if Vector2(p.x - g.x, p.z - g.z).length() < r:
			return true
	return false


func _build_plot(plot: Dictionary) -> void:
	var c: Vector3 = plot["center"]
	var W: float = int(plot["w"]) * M
	var D: float = int(plot["k"]) * M
	var f: Array = _plot_frame(plot)
	var to_road: Vector3 = f[0]
	var along: Vector3 = f[1]
	var s: float = plot["gate"]
	var deep: bool = int(plot["k"]) >= 2
	var at := func(u: float, v: float) -> Vector3:
		return c + along * u + to_road * (D * 0.5 - v)
	var face_yaw: float = atan2(to_road.x, to_road.z)  ## lokalne +Z modelu w stronę ulicy

	_plot_area(plot, -W * 0.5, W * 0.5, 0.0, D, PAVING[INDUSTRIAL], 0.012)

	# Ogrodzenie z przerwą na bramę - za pasem chodnika (od frontu zawsze, z boku i z tyłu
	# tylko przy ulicy). e_s / e_o: od osi działki do bocznego ogrodzenia po stronie bramy / drugiej.
	var ins: Array = plot["in"]
	var e_s: float = W * 0.5 - float(ins[1 if s > 0.0 else 0])
	var e_o: float = W * 0.5 - float(ins[0 if s > 0.0 else 1])
	var fb: float = D - float(ins[2])
	var fi: float = FENCE_INSET + SuburbBuilder.SIDEWALK_W
	var gate_u: float = s * (e_s - GATE_SIDE - GATE_W * 0.5)
	var g_in: float = gate_u - s * GATE_W * 0.5   ## krawędź bramy bliżej środka działki
	var g_out: float = gate_u + s * GATE_W * 0.5
	var concrete: bool = plot["concrete"]
	for seg: Array in [[-s * e_o, fb, s * e_s, fb], [-s * e_o, fi, -s * e_o, fb], [s * e_s, fi, s * e_s, fb],
			[-s * e_o, fi, g_in, fi], [g_out, fi, s * e_s, fi]]:
		_fence(at.call(seg[0], seg[1]), at.call(seg[2], seg[3]), concrete)
	_gate(at, gate_u, s, face_yaw)

	# Hala: po stronie przeciwnej do bramy, cofnięta do tyłu działki.
	var lane_in: float = s * (e_s + FENCE_INSET - LANE_W)  ## wewnętrzna krawędź pasu dojazdowego
	var side_out: float = -s * (e_o - 0.9)
	var zlo: float = minf(lane_in - s * 0.6, side_out)
	var zhi: float = maxf(lane_in - s * 0.6, side_out)
	var zv0: float = (fi + 0.6 + PARK_DEPTH + 1.6) if deep else fi + 1.2
	var zv1: float = fb - 0.7
	var bld: Array = _plot_building(at, zlo, zhi, zv0, zv1, to_road)

	# Parking przed halą (rząd miejsc przy ogrodzeniu od ulicy) i drzewko w rogu.
	if deep:
		var tree_u: float = -s * (e_o - 1.0)
		var p0: float = minf(-s * (e_o - 2.0), lane_in)
		var p1: float = maxf(-s * (e_o - 2.0), lane_in)
		var v0: float = fi + 0.6
		var count: int = int((p1 - p0) / PARK_SPACE)
		var start: float = (p0 + p1) * 0.5 - count * PARK_SPACE * 0.5
		_plot_area(plot, start, start + count * PARK_SPACE, v0, v0 + PARK_DEPTH, C_LOT_ASPHALT, 0.016)
		for k in count + 1:
			var lu: float = start + k * PARK_SPACE
			_plot_area(plot, lu - 0.05, lu + 0.05, v0 + 0.3, v0 + PARK_DEPTH - 0.3, C_LINE, 0.02)
		for k in count:
			if _rng.randf() < 0.55:
				var cp: Vector3 = at.call(start + (k + 0.5) * PARK_SPACE, v0 + PARK_DEPTH * 0.5) + Vector3(0, 0.26, 0)
				add_parked(cp, face_yaw + (PI if _rng.randf() < 0.5 else 0.0))
		var tp: Vector3 = at.call(tree_u, v0 + 1.0)
		_add(NATURE % TREES[_rng.randi_range(0, TREES.size() - 1)], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 1.3), tp))
		_box_collider(tp + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6), 0.0)
	elif not bld.is_empty():
		# Płytka działka: kilka aut przed halą, jeśli jest miejsce.
		var room: float = float(bld[2]) - fi - 0.6
		if room >= 5.0:
			for k in 2:
				var cu: float = lerpf(float(bld[0]), float(bld[1]), 0.3 + 0.4 * k)
				if _rng.randf() < 0.6:
					add_parked(at.call(cu, fi + 0.3 + room * 0.5) + Vector3(0, 0.26, 0), face_yaw + PI * 0.5)

	if deep and _rng.randf() < 0.6:
		_gatehouse(at.call(s * (e_s - 1.25), fi + 3.4), face_yaw)

	# Plac składowy wzdłuż bocznego ogrodzenia w pasie dojazdowym (przy bramie zostaje wjazd).
	_yard_row(at, s * (e_s - 0.2), -s, (fi + PARK_DEPTH + 2.3) if deep else (fi + 3.5), fb - 0.2, face_yaw)


## Prostokąt nawierzchni w lokalnych współrzędnych działki (działki leżą wzdłuż osi świata).
func _plot_area(plot: Dictionary, u0: float, u1: float, v0: float, v1: float, color: Color, top: float) -> void:
	var f: Array = _plot_frame(plot)
	var D: float = int(plot["k"]) * M
	var mid: Vector3 = (plot["center"] as Vector3) + (f[1] as Vector3) * ((u0 + u1) * 0.5) \
			+ (f[0] as Vector3) * (D * 0.5 - (v0 + v1) * 0.5)
	var su: float = absf(u1 - u0)
	var sv: float = absf(v1 - v0)
	var d: int = plot["d"]
	_flat_box(mid, Vector2(su, sv) if d in [N, S] else Vector2(sv, su), color, top)


## Hala w strefie [u0..u1] x [v0..v1] (największa pasująca, frontem do ulicy, z tyłu działki).
## Zwraca [u od, u do, v frontu] albo [].
func _plot_building(at: Callable, u0: float, u1: float, v0: float, v1: float, to_road: Vector3) -> Array:
	var zw: float = u1 - u0
	var zd: float = v1 - v0
	var options: Array = []
	for n: String in CATALOG[INDUSTRIAL]["models"]:
		var path: String = IND % n
		var size: Vector3 = _model_aabb(path).size
		var fit: float = minf(PLOT_MAX_SCALE, minf(zw / size.x, zd / size.z))
		var smin: float = maxf(PLOT_MIN_SCALE, _door_min_scale(path))  # drzwi na wzrost postaci
		if fit >= smin:
			# Waga = jaką część strefy zajmie hala (do kwadratu) - duże hale wypadają częściej.
			options.append([path, fit, pow(size.x * size.z * fit * fit / (zw * zd), 2.0), smin])
	if options.is_empty():
		return []
	var total: float = 0.0
	for o: Array in options:
		total += float(o[2])
	var roll: float = _rng.randf() * total
	var pick: Array = options[-1]
	for o: Array in options:
		roll -= float(o[2])
		if roll <= 0.0:
			pick = o
			break
	var path: String = pick[0]
	var sc: float = _rng.randf_range(maxf(float(pick[3]), float(pick[1]) * 0.88), pick[1])
	var box: AABB = _model_aabb(path)
	var size: Vector3 = box.size * sc
	var u: float = (u0 + u1) * 0.5 + (zw - size.x) * 0.5 * _rng.randf_range(-0.6, 0.6)
	var v: float = v1 - size.z * 0.5 - minf(zd - size.z, 1.0) * _rng.randf()
	var place: Vector3 = at.call(u, v)
	var rot: float = atan2(to_road.x, to_road.z) + PI  # front modeli Kenney = lokalne -Z
	var house_basis := Basis(Vector3.UP, rot)
	var bc: Vector3 = box.get_center()
	var pos: Vector3 = place - house_basis * Vector3(bc.x * sc, 0.0, bc.z * sc) + Vector3(0, 0.012, 0)
	_add(path, Transform3D(house_basis.scaled(Vector3.ONE * sc), pos), _rng.randi_range(0, 3))
	_building_collider(path, Vector3.ONE * sc, house_basis, pos, place + Vector3(0, size.y * 0.5, 0), size, rot)
	return [u - size.x * 0.5, u + size.x * 0.5, v - size.z * 0.5]


## Odcinek ogrodzenia od a do b: siatka na słupkach z cokołem albo betonowe płyty.
func _fence(a: Vector3, b: Vector3, concrete: bool) -> void:
	var length: float = a.distance_to(b)
	if length < 0.3:
		return
	var yaw: float = atan2(b.x - a.x, b.z - a.z)   ## lokalne +Z wzdłuż odcinka
	var basis := Basis(Vector3.UP, yaw)
	var mid: Vector3 = (a + b) * 0.5
	var step: float = 2.0 if concrete else 2.5
	var count: int = maxi(1, ceili(length / step))
	if concrete:
		_merge_box(Transform3D(basis, mid + Vector3(0, FENCE_H * 0.5, 0)), Vector3(0.12, FENCE_H, length), C_PANEL_CONCRETE)
		for h: float in [0.5, 1.0, 1.5]:  # styki płyt
			_merge_box(Transform3D(basis, mid + Vector3(0, h, 0)), Vector3(0.14, 0.04, length), C_GROOVE)
		for k in count + 1:
			var p: Vector3 = a.lerp(b, float(k) / count)
			_merge_box(Transform3D(basis, p + Vector3(0, (FENCE_H + 0.1) * 0.5, 0)), Vector3(0.2, FENCE_H + 0.1, 0.2), C_PANEL_CONCRETE.darkened(0.08))
	else:
		_merge_box(Transform3D(basis, mid + Vector3(0, 0.12, 0)), Vector3(0.18, 0.24, length), C_PLINTH)
		_wire_box(Transform3D(basis, mid + Vector3(0, 0.24 + (FENCE_H - 0.24) * 0.5, 0)), Vector3(0.03, FENCE_H - 0.24, length))
		_merge_box(Transform3D(basis, mid + Vector3(0, FENCE_H, 0)), Vector3(0.05, 0.05, length), C_POST)
		for k in count + 1:
			var p: Vector3 = a.lerp(b, float(k) / count)
			_merge_box(Transform3D(basis, p + Vector3(0, (FENCE_H + 0.1) * 0.5, 0)), Vector3(0.08, FENCE_H + 0.1, 0.08), C_POST)
	_box_collider(mid + Vector3(0, FENCE_H * 0.5, 0), Vector3(0.2, FENCE_H, length), yaw)


## Brama: grubsze słupki, skrzydło przesuwne odsunięte za ogrodzenie (do środka działki)
## i podniesiony szlaban w żółto-czerwone pasy.
func _gate(at: Callable, gate_u: float, s: float, face_yaw: float) -> void:
	var fi: float = FENCE_INSET + SuburbBuilder.SIDEWALK_W  ## linia ogrodzenia od frontu (za chodnikiem)
	var g_in: float = gate_u - s * GATE_W * 0.5
	var g_out: float = gate_u + s * GATE_W * 0.5
	for u: float in [g_in, g_out]:
		var p: Vector3 = at.call(u, fi)
		_merge_box(Transform3D(Basis.IDENTITY, p + Vector3(0, 1.15, 0)), Vector3(0.24, 2.3, 0.24), C_POST)
		_box_collider(p + Vector3(0, 1.15, 0), Vector3(0.24, 2.3, 0.24), 0.0)
	# Skrzydło (otwarte): wzdłuż ogrodzenia, tuż za nim, od krawędzi bramy w stronę środka.
	var a: Vector3 = at.call(g_in, fi + 0.25)
	var b: Vector3 = at.call(g_in - s * GATE_W, fi + 0.25)
	var yaw: float = atan2(b.x - a.x, b.z - a.z)
	var basis := Basis(Vector3.UP, yaw)
	var mid: Vector3 = (a + b) * 0.5
	for h: float in [0.15, 1.85]:
		_merge_box(Transform3D(basis, mid + Vector3(0, h, 0)), Vector3(0.06, 0.08, GATE_W), C_POST)
	for k in 4:
		var p2: Vector3 = a.lerp(b, k / 3.0)
		_merge_box(Transform3D(basis, p2 + Vector3(0, 1.0, 0)), Vector3(0.06, 1.8, 0.06), C_POST)
	_wire_box(Transform3D(basis, mid + Vector3(0, 1.0, 0)), Vector3(0.02, 1.62, GATE_W))
	_box_collider(mid + Vector3(0, 1.0, 0), Vector3(0.1, 1.9, GATE_W), yaw)
	# Szlaban przy wewnętrznej krawędzi wjazdu, podniesiony.
	var post: Vector3 = at.call(g_in + s * 0.5, fi + 1.4)
	_merge_box(Transform3D(Basis(Vector3.UP, face_yaw), post + Vector3(0, 0.5, 0)), Vector3(0.3, 1.0, 0.3), Color(0.85, 0.85, 0.82))
	_box_collider(post + Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3), face_yaw)
	var dir: Vector3 = (at.call(g_in + s * 1.0, fi + 1.4) - post).normalized()
	var tip: Vector3 = post + Vector3(0, 1.0, 0) + (dir * cos(deg_to_rad(75.0)) + Vector3.UP * sin(deg_to_rad(75.0))) * 5.0
	var base: Vector3 = post + Vector3(0, 1.0, 0)
	for k in 6:
		_beam(base.lerp(tip, k / 6.0), base.lerp(tip, (k + 1) / 6.0), 0.09, C_RED_STRIPE if k % 2 == 0 else C_WHITE_STRIPE)


## Portiernia: mała budka przy bramie (ściany, pas okien dookoła, płaski daszek).
func _gatehouse(p: Vector3, face_yaw: float) -> void:
	var b := Basis(Vector3.UP, face_yaw)
	var size := Vector3(2.0, 2.5, 2.4)
	_merge_box(Transform3D(b, p + Vector3(0, size.y * 0.5, 0)), size, Color(0.86, 0.84, 0.78))
	_merge_box(Transform3D(b, p + Vector3(0, 1.55, 0)), Vector3(size.x + 0.04, 0.8, size.z + 0.04), Color(0.32, 0.42, 0.5))
	_merge_box(Transform3D(b, p + Vector3(0, size.y + 0.08, 0)), Vector3(size.x + 0.4, 0.16, size.z + 0.4), Color(0.35, 0.35, 0.37))
	_box_collider(p + Vector3(0, size.y * 0.5, 0), size, face_yaw)


const C_RED_STRIPE := Color(0.85, 0.18, 0.14)
const C_WHITE_STRIPE := Color(0.95, 0.95, 0.92)


## Rząd rzeczy na placu przy bocznym ogrodzeniu: od v0 do v1, przy linii `u_edge`,
## zajmuje pas w stronę `inward` (znak u do środka działki).
func _yard_row(at: Callable, u_edge: float, inward: float, v0: float, v1: float, face_yaw: float) -> void:
	var v: float = v0
	for guard in 12:
		var kind: String = ["container", "container", "pallets", "barrels", "dumpster", "tank", "boxes", "totes"][_rng.randi_range(0, 7)]
		var length: float = {"container": 5.0, "pallets": 2.4, "barrels": 1.5, "dumpster": 2.4, "tank": 3.5,
				"boxes": 1.3, "totes": 1.4}[kind]
		if v + length > v1:
			if v + 1.5 > v1:
				break
			kind = "barrels" if _rng.randf() < 0.5 else "boxes"
			length = 1.5
			if v + length > v1:
				break
		var vm: float = v + length * 0.5
		_yard_item(at, kind, u_edge, inward, vm, face_yaw)
		v += length + _rng.randf_range(0.5, 1.5)


func _yard_item(at: Callable, kind: String, u_edge: float, inward: float, v: float, face_yaw: float) -> void:
	var along_v: float = face_yaw            ## lokalne +Z modelu wzdłuż osi v (w stronę ulicy)
	var across: float = face_yaw + PI * 0.5  ## lokalne +Z w poprzek (wzdłuż u)
	match kind:
		"container":
			var stack: int = _rng.randi_range(1, 2)
			var p: Vector3 = at.call(u_edge + inward * 1.25, v)
			var variant: int = _rng.randi_range(0, 3)
			for level in stack:
				_prop(IND % ("shipping-container-" + ["a", "b", "c"][_rng.randi_range(0, 2)]), 6.0,
						p + Vector3(0, level * 2.1, 0), along_v + (PI if _rng.randf() < 0.5 else 0.0), true, variant)
		"pallets":
			for k in 2:
				var p: Vector3 = at.call(u_edge + inward * 0.75, v + (k - 0.5) * 1.15)
				for level in _rng.randi_range(1, 3):
					_prop(NEW_ASSET % "pallet_wooden", 1.15, p + Vector3(0, level * 0.27, 0) - Vector3(0, 0.27, 0),
							across + _rng.randf_range(-0.08, 0.08), level == 0)
				_box_collider(p + Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 1.1), across)
		"barrels":
			for k in _rng.randi_range(2, 4):
				var p: Vector3 = at.call(u_edge + inward * (0.45 + (k % 2) * 0.7), v + (k / 2 - 0.5) * 0.7)
				_prop(NEW_ASSET % "barrel_blue", 0.95, p, _rng.randf() * TAU)
		"dumpster":
			_prop(CITY % "dumpster", S_CITY * 0.9, at.call(u_edge + inward * 0.85, v), across + (PI if _rng.randf() < 0.5 else 0.0))
		"tank":
			_prop(IND % "detail-tank", 4.0, at.call(u_edge + inward * 1.2, v), along_v + PI * 0.5 * _rng.randi_range(0, 1) * 2.0)
		"boxes":
			for k in 2:
				var p: Vector3 = at.call(u_edge + inward * (0.6 + k * 1.05), v + _rng.randf_range(-0.1, 0.1))
				for level in _rng.randi_range(1, 2):
					_prop(NEW_ASSET % "box_taped", 1.0, p + Vector3(0, level * 0.86, 0), _rng.randf_range(-0.2, 0.2) + across)
		"totes":
			var p: Vector3 = at.call(u_edge + inward * 0.6, v)
			for level in _rng.randi_range(1, 2):
				_prop(NEW_ASSET % "tote_yellow", 1.3, p + Vector3(0, level * 0.71, 0), across)


## Model stojący na ziemi (`at` = środek podstawy), opcjonalnie z kolizją-pudełkiem.
## Modele z nowe_assety mają środek obrysu w środku bryły - wyrównujemy podstawę do `at`.
func _prop(path: String, scale: float, at: Vector3, yaw: float, collide: bool = true, variant: int = 0) -> void:
	var box: AABB = _model_aabb(path)
	var b := Basis(Vector3.UP, yaw)
	var bc: Vector3 = box.get_center()
	var pos: Vector3 = at - b * Vector3(bc.x, 0.0, bc.z) * scale + Vector3(0, -box.position.y * scale + 0.012, 0)
	_add(path, Transform3D(b.scaled(Vector3.ONE * scale), pos), variant)
	if collide:
		var size: Vector3 = box.size * scale
		_box_collider(at + Vector3(0, size.y * 0.5, 0), size, yaw)


## Bryła z siatki ogrodzenia (prześwitującej) - do zbiorczej siatki kwadratu.
func _wire_box(t: Transform3D, size: Vector3) -> void:
	var key := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK))
	var acc: _MeshAcc = _merged_mesh.get(key)
	if acc == null:
		acc = _MeshAcc.new()
		_merged_mesh[key] = acc
	acc.box(t, size, Color.WHITE)


## Siatka ogrodzeniowa: tekstura w romby (ucinana przezroczystość), nakładana w układzie świata.
func _wire_material() -> StandardMaterial3D:
	if _wire_mat != null:
		return _wire_mat
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var wire: bool = (x + y) % 16 < 2 or (x - y + 32) % 16 < 2
			img.set_pixel(x, y, Color(0.6, 0.63, 0.62, 1.0) if wire else Color(0.6, 0.63, 0.62, 0.0))
	img.generate_mipmaps()
	_wire_mat = StandardMaterial3D.new()
	_wire_mat.albedo_texture = ImageTexture.create_from_image(img)
	_wire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_wire_mat.alpha_scissor_threshold = 0.3
	_wire_mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	_wire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wire_mat.uv1_triplanar = true
	_wire_mat.uv1_world_triplanar = true
	_wire_mat.uv1_scale = Vector3.ONE * 4.0
	_wire_mat.metallic = 0.5
	_wire_mat.roughness = 0.55
	return _wire_mat


## Ceglany murek wokół działki Siedziby (tuż przy chodnikach) z przerwą na wjazd
## od strony ulicy przy bramie garażu: ściana z cegieł, słupki co kilka metrów, betonowa czapa.
const WALL_H: float = 1.3
const WALL_T: float = 0.28
const PILLAR: float = 0.44
const PILLAR_STEP: float = 3.6
const WALL_CAP: Color = Color(0.72, 0.71, 0.68)


func _build_hq_fence() -> void:
	var r: Rect2 = HQ_RECT.grow(-PILLAR * 0.5)  # oś murku: słupki stoją równo z krawędzią chodnika
	var x0: float = r.position.x
	var x1: float = r.end.x
	var z0: float = r.position.y
	var z1: float = r.end.y
	var gate0: float = DRIVEWAY_Z.x - 0.6
	var gate1: float = DRIVEWAY_Z.y + 0.6
	var root := Node3D.new()
	root.name = "HQWall"
	add_child(root)
	var bricks := StandardMaterial3D.new()
	var tex: Texture2D = UITheme.load_texture("res://assets/textures/hq_wall.png")
	if tex != null:
		bricks.albedo_texture = tex
		bricks.uv1_triplanar = true
		bricks.uv1_world_triplanar = true
		bricks.uv1_scale = Vector3.ONE  # obrazek = 4 cegły x 10 warstw = 1 m
	else:
		bricks.albedo_color = Color(0.72, 0.38, 0.28)
	bricks.roughness = 0.95
	for seg: Array in [[Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1)],
			[Vector3(x1, 0, z1), Vector3(x0, 0, z1)], [Vector3(x0, 0, z1), Vector3(x0, 0, gate1)],
			[Vector3(x0, 0, gate0), Vector3(x0, 0, z0)]]:
		_brick_wall(root, seg[0], seg[1], bricks)
	# Wyższe słupki przy wjeździe.
	for z: float in [gate0, gate1]:
		_brick_block(root, Vector3(x0, 0.9, z), Vector3(PILLAR + 0.12, 1.8, PILLAR + 0.12), bricks)
		_visual_box(Vector3(x0, 1.84, z), Vector3(PILLAR + 0.22, 0.08, PILLAR + 0.22), 0.0, WALL_CAP)
		_box_collider(Vector3(x0, 0.9, z), Vector3(PILLAR + 0.12, 1.8, PILLAR + 0.12), 0.0)
	# Śmietniki przy wjeździe (na działce, na północ od podjazdu).
	for z: float in [DRIVEWAY_Z.y + 2.3, DRIVEWAY_Z.y + 5.3]:
		var p := Vector3(x0 + 1.5, 0, z)
		_add(CITY % "dumpster", Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * S_CITY * 0.9), p))
		_box_collider(p + Vector3(0, 0.7, 0), Vector3(1.6, 1.4, 2.6), 0.0)
	_hq_weeds(Rect2(x0, z0, x1 - x0, z1 - z0), gate0, gate1)


## Kępy trawy przy murku Siedziby: po obu stronach, gęściej w środku i za budynkiem, z przerwą
## na wjazd. Tylko wygląd (bez kolizji). Własny generator losowy - miasto z tego samego ziarna
## zostaje bez zmian.
func _hq_weeds(r: Rect2, gate0: float, gate1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 4711
	var kinds: Array[String] = ["Grass_1_B_Color1", "Grass_1_C_Color1", "Grass_2_B_Color1"]
	# Rzeczy z hq_layout.tscn stojące tuż przy murku (ławka z koszem, klatki z butlami, palety).
	var props: Array[Rect2] = [Rect2(-10.0, 18.8, 2.2, 2.4), Rect2(-7.2, 19.7, 3.7, 1.5), Rect2(-9.6, 3.2, 4.2, 1.8)]
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var inward: Vector2 = (r.get_center() - (a + b) * 0.5).normalized()
		var length: float = a.distance_to(b)
		var d: float = rng.randf_range(0.2, 0.8)
		while d < length:
			var on_wall: Vector2 = a.lerp(b, d / length)
			d += rng.randf_range(0.25, 1.1)
			if k == 3 and on_wall.y > gate0 - 0.5 and on_wall.y < gate1 + 0.5:
				continue  # wjazd
			var inside: bool = rng.randf() < 0.65
			var p: Vector2 = on_wall + inward * (rng.randf_range(0.24, 0.5) if inside else -rng.randf_range(0.22, 0.3))
			var s: float = rng.randf_range(0.35, 0.7) if inside else rng.randf_range(0.3, 0.5)
			if props.any(func(area: Rect2) -> bool: return area.has_point(p)):
				continue
			_add(NATURE % kinds[rng.randi_range(0, kinds.size() - 1)],
					Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0.0, p.y)))


## Odcinek murku od a do b (wzdłuż osi X albo Z): ściana, słupki na końcach i co PILLAR_STEP, czapa.
func _brick_wall(root: Node3D, a: Vector3, b: Vector3, bricks: Material) -> void:
	var length: float = a.distance_to(b)
	var mid: Vector3 = (a + b) * 0.5
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var size := Vector3(length, WALL_H, WALL_T) if along_x else Vector3(WALL_T, WALL_H, length)
	_brick_block(root, mid + Vector3(0, WALL_H * 0.5, 0), size, bricks)
	_box_collider(mid + Vector3(0, WALL_H * 0.5, 0), size, 0.0)
	var cap := Vector3(size.x + (0.0 if along_x else 0.08), 0.06, size.z + (0.08 if along_x else 0.0))
	_visual_box(mid + Vector3(0, WALL_H + 0.03, 0), cap, 0.0, WALL_CAP)
	var count: int = maxi(1, roundi(length / PILLAR_STEP))
	for k in count + 1:
		var p: Vector3 = a.lerp(b, float(k) / count)
		var ph: float = WALL_H + 0.2
		_brick_block(root, p + Vector3(0, ph * 0.5, 0), Vector3(PILLAR, ph, PILLAR), bricks)
		_visual_box(p + Vector3(0, ph + 0.04, 0), Vector3(PILLAR + 0.08, 0.08, PILLAR + 0.08), 0.0, WALL_CAP)


func _brick_block(root: Node3D, center: Vector3, size: Vector3, bricks: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = bricks
	mi.mesh = bm
	mi.position = center
	root.add_child(mi)


func _build_bounds() -> void:
	var lo: Vector2 = _center2(Vector2i(_amin, _bmin)) - Vector2(M, M) * 0.5
	var hi: Vector2 = _center2(Vector2i(_amax, _bmax)) + Vector2(M, M) * 0.5
	var c := Vector2((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5)
	var w: float = hi.x - lo.x
	var d: float = hi.y - lo.y
	for spec: Array in [[Vector3(lo.x - 1, 15, c.y), Vector3(2, 30, d + 4)], [Vector3(hi.x + 1, 15, c.y), Vector3(2, 30, d + 4)],
			[Vector3(c.x, 15, lo.y - 1), Vector3(w + 4, 30, 2)], [Vector3(c.x, 15, hi.y + 1), Vector3(w + 4, 30, 2)]]:
		_box_collider(spec[0], spec[1], 0.0)


# --- Horyzont: patrz CityEdge (port, obwodnica, wzgórza) -------------------------------

## Mgła z perspektywą powietrzną i dopasowane niebo - kraniec mapy znika w oddali.
func _apply_atmosphere() -> void:
	var env_node: WorldEnvironment = null
	for c in get_parent().get_children():
		if c is WorldEnvironment:
			env_node = c
	if env_node == null or env_node.environment == null:
		return
	var env: Environment = env_node.environment
	var haze: Color = RenderTuning.FOG_COLOR  # ten sam ciepły nastrój co w Siedzibie (RenderTuning)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = haze
	env.fog_density = 0.0028
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.25
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		sky.sky_horizon_color = RenderTuning.SKY_HORIZON
		sky.ground_horizon_color = RenderTuning.SKY_HORIZON
		sky.ground_bottom_color = Color(0.5, 0.5, 0.48)  # neutralny: to światło odbija się na sufity


# --- 5. Dom docelowy ------------------------------------------------------------------------

## Dom ze zlecenia (scena z wylosowanym układem): z meblami klienta (TargetHouse) albo dom
## docelowy (DestinationHouse) z meblami, które już tam stoją.
func _build_house(center: Vector3, d: int, furnished: bool, mods: Array = []) -> JobHouse:
	var dir: Vector2i = DIRS[d]
	var spec: Dictionary = job["pickup"] if furnished else job["dropoff"]
	var house := (load(spec["scene"]) as PackedScene).instantiate() as JobHouse
	house.name = "TargetHouse" if furnished else "DestinationHouse"
	house.use_layout(int(spec["layout"]))
	house.position = center
	house.rotation.y = atan2(-float(dir.x), -float(dir.y))  # front domu (-Z) do ulicy
	add_child(house)
	if not mods.is_empty():  # bez ogrodu z tyłu: odsunięty od ulicy, żeby zmieścił się chodnik
		house.position = suburb.fit_house(mods, house, center, d)
	# Krawędź ulicy w układzie domu (z = ujemne, front domu to -Z) - HouseNav sięga siatką do
	# chodnika, pomocny klient odkłada rzeczy w ogródku przed domem.
	var edge: Vector3 = center + Vector3(dir.x, 0, dir.y) * M * 0.5
	house.set_meta("street_z", -(edge - house.position).dot(Vector3(dir.x, 0, dir.y)))
	# Dom klienta: cały układ (część jedzie). Dom docelowy: meble, które już tam stoją -
	# wolne zostają tylko miejsca z konturami na rzeczy klienta.
	house.spawn_items(job if furnished else {"items": job.get("dest_items", [])})
	if furnished:
		house.spawn_loot(job)  # lepkie ręce: drobne cenne rzeczy na meblach
	_limit_house_range(house)
	# Host: przedmioty dodane w trakcie gry trzeba "pokazać" graczom, którzy już są na poziomie.
	if multiplayer.is_server():
		for item in house.items:
			for id: int in Net.ready_peers:
				if id != 1:
					item.net_sync.set_visibility_for(id, true)
	return house


## Meble w domu ze zlecenia (setki siatek) z daleka i tak są niewidoczne (stoją w środku) -
## nie rysujemy ich dalej niż HOUSE_DETAIL_RANGE. Sam dom (ściany, dach) zostaje.
const HOUSE_DETAIL_RANGE: float = 90.0


func _limit_house_range(house: JobHouse) -> void:
	for item: Grabbable in house.items:
		for node in item.find_children("*", "GeometryInstance3D", true, false):
			var gi := node as GeometryInstance3D
			if gi.visibility_range_end <= 0.0:
				gi.visibility_range_end = HOUSE_DETAIL_RANGE
				gi.visibility_range_end_margin = 10.0


# --- Pomocnicze ---------------------------------------------------------------------------

func _bits(mask: int) -> int:
	return int(mask & N > 0) + int(mask & E > 0) + int(mask & S > 0) + int(mask & W > 0)


## Obrót (wielokrotność 90°), który zamienia wyloty kafla `base` na `mask`.
## Obrót o +90° wokół Y: S -> E, E -> N, N -> W, W -> S.
func _rotation_for(base: int, mask: int) -> float:
	var current: int = base
	for r in 4:
		if current == mask:
			return r * PI * 0.5
		var next: int = 0
		if current & S: next |= E
		if current & E: next |= N
		if current & N: next |= W
		if current & W: next |= S
		current = next
	return 0.0


## Modele grupujemy w kwadraty (CHUNK m), a nie w jedną paczkę na całe miasto: Godot pomija
## wtedy kwadraty poza kadrem i poza zasięgiem każdej warstwy cienia, a dla dalekich kwadratów
## sam używa uproszczonych siatek (LOD generowane przy imporcie modeli).
const CHUNK: float = 72.0            ## miasto (8 x 8 modułów)
const BACKDROP_CHUNK: float = 150.0  ## daleka panorama za murem
## Drobiazgi znikają z odległości płynnie (dithering) - w tle i tak ich nie widać, a są w mgle.
## [fragment ścieżki, koniec zasięgu, szerokość przejścia]
## [fragment ścieżki, koniec zasięgu, margines (zanikanie), cień?] - drobiazgi znikają
## wcześnie, najmniejsze nie rzucają cienia (mniej wywołań rysowania przy tej samej scenie).
const FADE_RULES: Array = [
	["bench", 75.0, 20.0, true], ["firehydrant", 55.0, 15.0, false], ["trash_", 55.0, 15.0, false],
	["planter", 75.0, 20.0, false], ["detail-parasol", 85.0, 20.0, true], ["Bush_", 95.0, 25.0, true],
	["dumpster", 100.0, 25.0, true], ["car_", 150.0, 35.0, true], ["shipping-container", 170.0, 40.0, true],
	["streetlight", 140.0, 35.0, true], ["solar-panel", 130.0, 30.0, true], ["nowe_assety", 85.0, 20.0, true],
	["/furniture/", 65.0, 15.0, true], ["tree-small", 130.0, 35.0, true], ["Rock_", 70.0, 20.0, false],
	["Tree_", 300.0, 60.0, true],
]


func _add(path: String, t: Transform3D, variant: int = 0) -> void:
	var p: Vector3 = t.origin
	var backdrop: bool = not _city_rect().grow(2.0).has_point(Vector2(p.x, p.z))
	var size: float = BACKDROP_CHUNK if backdrop else CHUNK
	var key := "%s|%d|%d|%d|%d" % [path, int(backdrop), floori(p.x / size), floori(p.z / size), variant]
	if not _batches.has(key):
		_batches[key] = []
	(_batches[key] as Array).append(t)


## Prostokąt miasta (XZ, w układzie generatora) - np. dla rozgrzewki shaderów.
func city_rect() -> Rect2:
	return _city_rect()


func _city_rect() -> Rect2:
	var lo: Vector2 = _center2(Vector2i(_amin, _bmin)) - Vector2(M, M) * 0.5
	var hi: Vector2 = _center2(Vector2i(_amax, _bmax)) + Vector2(M, M) * 0.5
	return Rect2(lo, hi - lo)


func _flush_batches() -> void:
	var keys: Array = _batches.keys()
	keys.sort()
	var models: Dictionary = {}  ## ścieżka -> [[siatka, transform lokalny, materiał], ...]
	for key: String in keys:
		var parts: PackedStringArray = key.split("|")
		var path: String = parts[0]
		var backdrop: bool = parts[1] == "1"
		var variant: int = int(parts[4])
		if not models.has(path):
			if not ResourceLoader.exists(path):
				push_warning("WorldGenerator: brak modelu %s" % path)
				models[path] = []
			else:
				var model: Node3D = (load(path) as PackedScene).instantiate()
				var list: Array = []
				for mi: MeshInstance3D in _meshes(model):
					list.append([mi.mesh, _relative(mi, model), mi.material_override])
				model.free()
				if _is_kaykit_building(path):
					for entry: Array in list:
						entry[0] = _strip_sidewalk_decor(entry[0] as Mesh, path)
				models[path] = list
		var transforms: Array = _batches[key]
		var fade: Array = _fade_rule(path)
		for entry: Array in models[path]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = entry[0]
			mm.instance_count = transforms.size()
			for k in transforms.size():
				mm.set_instance_transform(k, (transforms[k] as Transform3D) * (entry[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if entry[2] != null:
				mmi.material_override = entry[2]
			if variant > 0:
				var vm: Material = _variant_material(path, entry[0], variant)
				if vm != null:
					mmi.material_override = vm
			if path.contains("low-detail"):
				mmi.material_override = _haze_material()  # dalekie miasto: matowe, w kolorze mgły
			if backdrop:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # za mgłą cienie są zbędne
			elif not fade.is_empty():
				mmi.visibility_range_end = fade[1]
				mmi.visibility_range_end_margin = fade[2]
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				if not fade[3]:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	_batches.clear()
	_flush_merged()


## Budynek KayKit z podstawą (building_A.gltf ... - nie wersja "_withoutBase").
static func _is_kaykit_building(path: String) -> bool:
	return path.begins_with(CITY.get_base_dir()) and path.get_file().begins_with("building_") \
			and not path.contains("withoutBase")


## Podstawa budynków KayKit to kawałek chodnika z wtopionymi ławkami i hydrantami - bez kolizji,
## więc piesi i gracze przez nie przechodzili. Usuwamy je z siatki: trójkąty nad płytą podstawy,
## poza obrysem samego budynku (wersja "_withoutBase"), nisko przy ziemi.
func _strip_sidewalk_decor(mesh: Mesh, path: String) -> Mesh:
	if mesh == null:
		return mesh
	var bare: AABB = _model_aabb(path.replace(".gltf", "_withoutBase.gltf")).grow(0.01)
	const BASE_TOP: float = 0.1  ## wierzch płyty podstawy (j. modelu)
	const DECOR_TOP: float = 0.7    ## ławki, hydranty, kosze - wyżej nic nie wycinamy
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for i in verts.size():
				idx[i] = i
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var a: Vector3 = verts[idx[t]]
			var b: Vector3 = verts[idx[t + 1]]
			var c: Vector3 = verts[idx[t + 2]]
			var lo: float = minf(a.y, minf(b.y, c.y))
			var hi: float = maxf(a.y, maxf(b.y, c.y))
			var outside: bool = not (_in_footprint(a, bare) and _in_footprint(b, bare) and _in_footprint(c, bare))
			if outside and lo > -0.05 and hi > BASE_TOP + 0.002 and hi < DECOR_TOP:
				continue
			keep.append(idx[t])
			keep.append(idx[t + 1])
			keep.append(idx[t + 2])
		arrays[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(si, mesh.surface_get_material(si))
		out.surface_set_name(si, mesh.surface_get_name(si))
	return out


static func _in_footprint(p: Vector3, box: AABB) -> bool:
	return p.x >= box.position.x and p.x <= box.end.x and p.z >= box.position.z and p.z <= box.end.z


var _variant_mats: Dictionary = {}


## Materiał modelu z podmienioną paletą (variation-a/b/c z paczki Kenney).
func _variant_material(path: String, mesh: Mesh, variant: int) -> Material:
	var kit: String = _kit_of(path)
	if kit == "" or mesh == null or mesh.get_surface_count() == 0:
		return null
	var list: Array = VARIATIONS[kit]
	var tex_path: String = "res://assets/models/%s/Variations/%s.png" % [kit, list[(variant - 1) % list.size()]]
	var key: String = "%s|%d|%s" % [kit, variant, str(mesh.surface_get_material(0).get_instance_id()) if mesh.surface_get_material(0) else "-"]
	if _variant_mats.has(key):
		return _variant_mats[key]
	var base := mesh.surface_get_material(0) as BaseMaterial3D
	if base == null or not ResourceLoader.exists(tex_path):
		_variant_mats[key] = null
		return null
	var mat := base.duplicate() as BaseMaterial3D
	mat.albedo_texture = load(tex_path)
	_variant_mats[key] = mat
	return mat


func _fade_rule(path: String) -> Array:
	for rule: Array in FADE_RULES:
		if path.contains(rule[0]):
			return rule
	return []


var _haze_mat: StandardMaterial3D


func _haze_material() -> StandardMaterial3D:
	if _haze_mat == null:
		_haze_mat = StandardMaterial3D.new()
		_haze_mat.albedo_color = Color(0.5, 0.56, 0.64)
		_haze_mat.roughness = 1.0
		_haze_mat.metallic_specular = 0.0
	return _haze_mat


var _aabb_cache: Dictionary = {}


func _model_aabb(path: String) -> AABB:
	if _aabb_cache.has(path):
		return _aabb_cache[path]
	var model: Node3D = (load(path) as PackedScene).instantiate()
	var box := AABB()
	var first: bool = true
	for mi: MeshInstance3D in _meshes(model):
		var b: AABB = _relative(mi, model) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	model.free()
	_aabb_cache[path] = box
	return box


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node)
	for child in node.get_children():
		out.append_array(_meshes(child))
	return out


func _relative(node: Node3D, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != root and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Miejsce zaparkowanego auta (samo auto stawia i sprząta TrafficManager - jak ruch uliczny,
## da się je przesunąć vanem).
func add_parked(pos: Vector3, heading: float) -> void:
	parked_spots.append([Vector3(pos.x, 0.0, pos.z), heading])


## Kolizja budynku z jego kształtu (Footprint - ściany, ganki, murki, bez pustych miejsc
## w obrysie). Gdy się nie uda - stary prostopadłościan (fallback_*).
func _building_collider(path: String, model_scale: Vector3, rot_basis: Basis, origin: Vector3,
		fallback_center: Vector3, fallback_size: Vector3, rot_y: float) -> void:
	var boxes: Array = Footprint.boxes(path, model_scale)
	if boxes.is_empty():
		_box_collider(fallback_center, fallback_size, rot_y)
		return
	for b: Array in boxes:
		var c: Vector3 = b[0]
		_box_collider(Vector3(origin.x, 0.0, origin.z) + rot_basis * Vector3(c.x, 0.0, c.z) + Vector3(0, c.y, 0), b[1], rot_y)


func _box_collider(center: Vector3, size: Vector3, rot_y: float) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, rot_y), center)
	_collision.add_child(shape)


var _mat_cache: Dictionary = {}


func _mat(color: Color) -> StandardMaterial3D:
	if not _mat_cache.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		_mat_cache[color] = m
	return _mat_cache[color]


## Statyczne bryły nie są osobnymi węzłami: trafiają do zbiorczej siatki swojego kwadratu
## (72 m) - jedno wywołanie rysowania na kwadrat zamiast setek. Kolor = kolor wierzchołków.
func _visual_box(center: Vector3, size: Vector3, rot_y: float, color: Color) -> void:
	_merge_box(Transform3D(Basis(Vector3.UP, rot_y), center), size, color)


func _merge_box(t: Transform3D, size: Vector3, color: Color, shadow: bool = true) -> void:
	var key := Vector3i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK), 1 if shadow else 0)
	var acc: _MeshAcc = _merged.get(key)
	if acc == null:
		acc = _MeshAcc.new()
		_merged[key] = acc
	acc.box(t, size, color)


## Belka między dwoma punktami (słupy, odciągi, liny).
func _beam(a: Vector3, b: Vector3, thick: float, color: Color, shadow: bool = true) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.01:
		return
	var up: Vector3 = Vector3.RIGHT if absf(d.normalized().y) > 0.99 else Vector3.UP
	_merge_box(Transform3D(Basis.looking_at(d / length, up), (a + b) * 0.5), Vector3(thick, thick, length), color, shadow)


var _merged: Dictionary = {}
var _merged_mat: StandardMaterial3D


func _flush_merged() -> void:
	if _merged_mat == null:
		_merged_mat = StandardMaterial3D.new()
		_merged_mat.vertex_color_use_as_albedo = true
		_merged_mat.vertex_color_is_srgb = true
		_merged_mat.roughness = 0.85
	var keys: Array = _merged.keys()
	keys.sort()
	for key: Vector3i in keys:
		var mesh: ArrayMesh = (_merged[key] as _MeshAcc).commit(_merged_mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if key.z == 0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_merged.clear()
	# Siatka ogrodzeń: osobny materiał (prześwitująca tekstura siatki).
	var fkeys: Array = _merged_mesh.keys()
	fkeys.sort()
	for key: Vector2i in fkeys:
		var fmi := MeshInstance3D.new()
		fmi.mesh = (_merged_mesh[key] as _MeshAcc).commit(_wire_material())
		fmi.visibility_range_end = 110.0
		fmi.visibility_range_end_margin = 25.0
		fmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(fmi)
	_merged_mesh.clear()


class _MeshAcc:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	# [normalna, u, v] - u x v = normalna; wierzchołki zgodnie z ruchem wskazówek (front Godota).
	const FACES: Array = [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]

	func box(t: Transform3D, size: Vector3, color: Color) -> void:
		var h: Vector3 = size * 0.5
		for f: Array in FACES:
			var n: Vector3 = f[0]
			var u: Vector3 = (f[1] as Vector3) * h
			var v: Vector3 = (f[2] as Vector3) * h
			var c: Vector3 = n * h
			var wn: Vector3 = (t.basis * n).normalized()
			var base: int = verts.size()
			for corner: Vector3 in [c - u - v, c - u + v, c + u + v, c + u - v]:
				verts.append(t * corner)
				norms.append(wn)
				cols.append(color)
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	func commit(material: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		return mesh


func _flat_box(center: Vector3, size: Vector2, color: Color, top: float) -> void:
	_visual_box(Vector3(center.x, top - 0.01, center.z), Vector3(size.x, 0.02, size.y), 0.0, color)


func _local_box(parent: Node3D, center: Vector3, size: Vector3, material: Material, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = material
	mi.mesh = bm
	mi.position = center
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		body.position = center
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)
