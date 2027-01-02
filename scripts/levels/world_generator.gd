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
const LINES_TOTAL: int = 11
const LINES_MIN_SIDE: int = 2
const REMOVE_CHANCE: float = 0.06
const S_CITY: float = 4.5               ## skala modeli KayKit City (kafel 2 j. = 9 m)
const S_CAR: float = S_CITY * 0.9       ## auta KayKit o 10% mniejsze (mieszczą się na pasach)
const CAR_BOX: Vector3 = Vector3(1.71, 1.35, 3.78)  ## kolizja zaparkowanego auta

## Działka Siedziby = cały kwartał między ulicami (kolumny 1..3, wiersze 1..2): budynek
## (x -2,7..14,1, z 4,2..20,6) z podjazdem od zachodu; murek stoi tuż przy chodnikach.
const HQ_RECT: Rect2 = Rect2(-10.0, 3.2, 27.0, 18.0)
const DRIVEWAY_Z: Vector2 = Vector2(5.08, 10.08)

## CORNER - zieleniec odcięty przez łuk ulicy, SLOPE - skarpa (teren zmienia wysokość), oba bez budynków; PASSAGE - schody albo skrót, SQUARE - rynek, park albo boisko (CitySquares).
enum { EMPTY, ROAD, HQ, BUILDING, PARK, BOUNDARY, TARGET, CORNER, SLOPE, PASSAGE, SQUARE, RIVER }
const N: int = 1
const E: int = 2
const S: int = 4
const W: int = 8
const DIRS: Dictionary = {N: Vector2i(0, -1), E: Vector2i(1, 0), S: Vector2i(0, 1), W: Vector2i(-1, 0)}

const SUB: String = "res://assets/models/suburban/%s.glb"
const COM: String = "res://assets/models/commercial/%s.glb"
const IND: String = "res://assets/models/industrial/%s.glb"

## Dzielnice. Każdy moduł dostaje ocenę dla każdej z nich (odległość od "centrum" dzielnicy
## + płynny szum) i wygrywa najlepsza - granice są nieregularne, a w pasie przejściowym
## budynki obu dzielnic mieszają się (drobny szum na poziomie modułu).
enum { SUBURBAN, COMMERCIAL, INDUSTRIAL }
## Modele budynków każdej dzielnicy - rodzaj w BuildingCatalog (wymiary, drzwi, kolizje i kolory;
## same modele robi tools/buildings/build.py). Budynki są w metrach: na działkę dobieramy taki,
## który do niej pasuje, a nie skalujemy.
const KIND: Dictionary = {SUBURBAN: "sub", COMMERCIAL: "com", INDUSTRIAL: "ind"}
const FIT_SLACK: float = 0.15            ## tyle [m] obrys (okap) może wystawać poza działkę
const TERRACE_FILL: float = 0.8          ## śródmieście: budynek zajmuje co najmniej tyle szerokości działki
const DEEP_CHANCE: float = 0.75          ## działka 2 x 2 w śródmieściu (wieżowce, parking, supermarket)
const TOWER_RADIUS: float = 75.0         ## tyle [m] od środka śródmieścia rosną najwyższe budynki
const PAIR_CHANCE: Dictionary = {SUBURBAN: 0.3, COMMERCIAL: 0.45, INDUSTRIAL: 0.55}
## Szansa, że działka zostanie pusta (ogród / parking / plac) - przerywa monotonne pierzeje.
const VACANT_CHANCE: Dictionary = {SUBURBAN: 0.03, COMMERCIAL: 0.03, INDUSTRIAL: 0.06}
## [cofnięcie od ulicy: min, max udziału wolnego miejsca], przesunięcie w bok, maks. obrót [°]
## Śródmieście stoi równo w pierzei, ściana w ścianę.
const PLACEMENT: Dictionary = {
	SUBURBAN: [0.25, 1.0, 0.6, 3.0],
	COMMERCIAL: [0.0, 0.0, 0.0, 0.0],
	INDUSTRIAL: [0.0, 0.5, 0.6, 0.0],
}
const PAVING: Dictionary = {COMMERCIAL: Color(0.68, 0.68, 0.7), INDUSTRIAL: Color(0.5, 0.5, 0.52)}
const HQ_CENTER: Vector2 = Vector2(3.5, 12.2)
## Śródmieście: pas chodnika przed budynkami (tyle cofamy działkę od ulicy i od bocznej ulicy
## na rogu) i linia marszu pieszych od środka modułu (jak na przedmieściach) [m].
const SHOP_WALK: float = 1.6
const WALK_LINE: float = 3.7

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
## Domy ze zlecenia stojące w pierzei śródmieścia / przemysłu: moduł -> drugi moduł.
var city_targets: Dictionary = {}
var destination_house: JobHouse
## Rozwód: drugi adres dostawy (jego rzeczy), zwykle null.
var second_house: JobHouse
## Kasyno „Złota Kanapa” (null = zamknięte albo nie ma gdzie stanąć). `casino_open` ustawia hq_level przed generate(), u wszystkich tak samo.
var casino_open: bool = false
var casino: CasinoHouse = null
var cellars: Dictionary = {}      ## moduły bez własnego gruntu: pod spodem jest piwnica kasyna (CityTerrain je omija)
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
var _building_batches: Dictionary = {}  ## [ścieżka budynku, w tle?, kwadrat x, z] -> [[transform, wygląd], ...]
var _occ_points := PackedVector3Array()  ## bryły budynków zasłaniające resztę miasta (Occluders)
var _occ_index := PackedInt32Array()
var _collision: StaticBody3D
## Latarnie (osobno - da się je przewrócić autem).
var lamps: StreetLamps
## Dekoracje: mała architektura, parki, place (modele z tools/decor).
var decor: CityDecor
var streets: StreetNames          ## nazwy ulic
var marks: Dictionary = {}         ## która reklama i jakie nazwy na którym egzemplarzu (CityDecorCatalog.look)
## Ogrodzenia ogrodów na przedmieściach (też da się je staranować).
var fences: GardenFences
var props: GardenProps
## Działki przedmieścia: domy z ogrodami, chodniki (SuburbBuilder).
var suburb: SuburbBuilder
var grass: CityGrass
var river: CityRiver = null      ## rzeka (nie w każdym mieście)
var squares: CitySquares          ## rynki, parki, boiska
var courts: CityCourts            ## podwórka w środku kwartałów
var passages: CityPassages        ## schody i skróty przez kwartały
var slopes: CitySlopes            ## skarpy, schody, zieleńce przy łukach
## Chodniki na przedmieściach: osie odcinków [a, b] (np. pod przyszły ruch pieszy).
var sidewalks: Array = []
## Moduły drogi z przejściem dla pieszych (kafel z pasami) - tu piesi przechodzą przez jezdnię.
var crossings: Dictionary = {}
## Chodniki, po których chodzą piesi (PedestrianManager): Vector3i(moduł.x, moduł.y, strona ulicy)
## -> odległość linii marszu od środka modułu [m]. Wszystkie dzielnice - w przemysłowej płoty,
## hale i place są cofnięte od ulicy o pas chodnika (piesi chodzą tam rzadziej).
var walkways: Dictionary = {}
## Miejsca zaparkowanych aut: [pozycja na ziemi, kierunek] (auta stawia TrafficManager).
var parked_spots: Array = []
var _district: Dictionary = {}   ## Vector2i(moduł) -> dzielnica
var curves: RoadCurves            ## łuki i esy ulic
var paths: CityPaths              ## chodniki przy łukach, place i alejki w parkach
var terrain: CityTerrain          ## wysokości terenu, podjazdy, skarpy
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
	add_child(lamps)
	fences = GardenFences.new()
	fences.name = "Fences"
	fences.ground = ground_y
	add_child(fences)
	suburb = SuburbBuilder.new(self)
	suburb.fences = fences
	add_to_group("world_generator")
	grass = CityGrass.new()
	grass.name = "Grass"
	props = GardenProps.new()
	props.marks = marks
	streets = StreetNames.new(world_seed)
	props.name = "Props"
	props.ground = ground_y
	add_child(props)
	suburb.props = props
	decor = CityDecor.new(self)
	slopes = CitySlopes.new(self)

	_make_lines()
	grass.setup(self)
	paths = CityPaths.new(self)
	_make_edges()
	_prune_edges()
	if CityRiver.wanted(world_seed):
		river = CityRiver.new(self)
		if not river.choose():
			river = null
	CityRiver.current = river
	curves = RoadCurves.new(self)
	curves.shape_network()
	_mark_roads()
	if river != null:
		river.pick_jumps()
	curves.plan()
	if river != null:
		river.mark()
	_mark_blocks()
	passages = CityPassages.new(self)
	terrain = CityTerrain.new(self)
	terrain.plan()
	_mark_slopes()
	_setup_districts()
	if river != null:
		river.choose_mouth()
	squares = CitySquares.new(self)
	squares.plan()
	_edge = CityEdge.new(self)
	_edge.prepare()  # typy krawędzi + zamknięte wyloty ulic (przed budową dróg)
	_pick_target()
	_place_casino()
	_plan_plots()
	suburb.plan()

	terrain.build()
	_build_roads()
	curves.build()
	suburb.define_fences()
	_build_blocks()
	_register_walkways()
	suburb.build_sidewalks()
	for entry: Array in _to_decorate:  # po działkach - przed wjazdami nie stawiamy latarni ani aut
		_decorate_straight(entry[0], entry[1])
	_to_decorate.clear()
	streets.plan(_road_mask)
	for m: Vector2i in _road_mask:     # tabliczki z nazwami ulic na skrzyżowaniach
		if _bits(_road_mask[m]) >= 3 and not curves.at.has(m):
			decor.crossing(m)
	var hq: Rect2 = HQFence.axis_rect()
	_hq_weeds(hq, HQFence.GATE.x, HQFence.GATE.y)  # sam murek stawia hq_level.gd (HQFence)
	_build_bounds()
	_edge.build()
	passages.build()
	squares.build()
	if river != null:
		river.build()
		var water := RiverWater.new()
		water.name = "RiverWater"
		water.river = river
		add_child(water)
	paths.finish()
	_cover_modules()
	CityGreens.new(self).build()
	_edge.build_rim()
	_flush_batches()
	add_child(grass)
	lamps.build()
	fences.build()
	props.build()
	_apply_atmosphere()
	RenderTuning.mark_city(self)
	var traffic := TrafficManager.new()
	traffic.name = "Traffic"
	traffic.gen = self
	add_child(traffic)
	var pedestrians := PedestrianManager.new()
	pedestrians.name = "Pedestrians"
	pedestrians.gen = self
	pedestrians.traffic = traffic
	add_child(pedestrians)
	var works := RoadWorks.new()
	works.name = "RoadWorks"
	works.gen = self
	works.traffic = traffic
	works.peds = pedestrians
	add_child(works)
	var stops := TrafficStops.new()
	stops.name = "TrafficStops"
	stops.gen = self
	stops.traffic = traffic
	stops.peds = pedestrians
	stops.works = works
	works.stops = stops
	add_child(stops)
	generated.emit()
	if multiplayer.is_server():
		for part: Node in [lamps, fences, props, works, stops]:   # najpierw przedmioty z wybitych rzeczy, potem ich położenie
			Net.world_built.connect(Callable(part, &"_catch_up"))
		Net.world_built.connect(_show_items_to)
		Net.world_built.connect(_show_doors_to)
		for id: int in crew():
			_show_items_to(id)
	else:
		Net.notify_world_built(world_seed)


## Host: gracze, którzy mają już to miasto u siebie (bez hosta). Tylko im wolno pokazywać rzeczy z miasta.
func crew() -> Array[int]:
	var out: Array[int] = []
	for id: int in Net.ready_peers:
		if id != 1 and Net.world_builders.get(id, -1) == seed_value:
			out.append(id)
	return out


## Host: RPC węzła z miasta u siebie (`here`) i u gości, którzy to miasto już mają. Reszta jeszcze je buduje: pakiet przepadłby u nich
## z błędem, więc to, co ważne, dostają potem (Net.world_built).
static func tell_crew(node: Node, method: StringName, args: Array, here: bool = true) -> void:
	if Couch.split():                # obaj są u siebie: raz, w imieniu świata
		if here:
			CouchApi.at_home(node, method, args)
		return
	var world: WorldGenerator = of(node)
	if not node.multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		var peers: Array = world.crew() if world != null else Net.ready_peers.filter(func(id: int) -> bool: return id != 1)   # Siedzibę mają wszyscy
		for peer: int in peers:
			node.callv(&"rpc_id", [peer, method] + args)
	if here:
		node.callv(method, args)


## Połowa szerokości i długości pojazdu (z jego kształtów kolizji, w jego układzie) - dla latarni, płotów i krzaków.
static func half_size(v: RigidBody3D) -> Vector2:
	if v.has_meta(&"half_size"):
		return v.get_meta(&"half_size")
	var box := AABB()
	var first: bool = true
	for c: Node in v.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var b: AABB = cs.transform * shape_box(cs.shape)
		box = b if first else box.merge(b)
		first = false
	var half := Vector2(1.1, 2.2)
	if not first:
		half = Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
	v.set_meta(&"half_size", half)
	return half


## Bryła kształtu kolizji. Nie z get_debug_mesh(): ta robi siatkę na karcie, a przy zapchanej pamięci karty każde nowe auto
## w mieście zatrzymywało tak grę na 25 ms.
static func shape_box(shape: Shape3D) -> AABB:
	var half := Vector3.ZERO
	if shape is BoxShape3D:
		half = (shape as BoxShape3D).size * 0.5
	elif shape is SphereShape3D:
		half = Vector3.ONE * (shape as SphereShape3D).radius
	elif shape is CapsuleShape3D:
		var c := shape as CapsuleShape3D
		half = Vector3(c.radius, c.height * 0.5, c.radius)
	elif shape is CylinderShape3D:
		var c := shape as CylinderShape3D
		half = Vector3(c.radius, c.height * 0.5, c.radius)
	else:
		var points: PackedVector3Array = (shape as ConvexPolygonShape3D).points if shape is ConvexPolygonShape3D \
				else (shape as ConcavePolygonShape3D).get_faces() if shape is ConcavePolygonShape3D else PackedVector3Array()
		if points.is_empty():
			return AABB()
		var box := AABB(points[0], Vector3.ZERO)
		for p: Vector3 in points:
			box = box.expand(p)
		return box
	return AABB(-half, half * 2.0)


## Miasto, w którym stoi node (albo null - Siedziba).
static func of(node: Node) -> WorldGenerator:
	while node != null and not node is WorldGenerator:
		node = node.get_parent()
	return node as WorldGenerator


func _show_items_to(id: int) -> void:
	if not id in crew():
		return
	for node: Node in find_children("*", "Grabbable", true, false):
		(node as Grabbable).net_sync.set_visibility_for(id, true)
	for house: JobHouse in [pickup_house, destination_house, second_house]:
		if house != null and house.has_node("Items"):
			_rpc_items_left.rpc_id(id, get_path_to(house), PackedStringArray(house.get_node("Items").get_children().map(func(n: Node) -> String:
				return "" if n is Grabbable and (n as Grabbable)._destroyed else String(n.name))))


## Gość: czego z mebli nie ma na liście hosta, to zniszczyło się (albo zniknęło), zanim skończył wczytywać miasto.
@rpc("authority", "call_remote", "reliable")
func _rpc_items_left(house: NodePath, names: PackedStringArray) -> void:
	var items: Node = get_node_or_null(String(house) + "/Items")
	for node: Node in items.get_children() if items != null else []:
		if node is Grabbable and not String(node.name) in names:
			(node as Grabbable)._rpc_destroy(false)


## Host: drzwi i szafki, które ktoś (najczęściej klient) otworzył, zanim gość miał to miasto u siebie.
func _show_doors_to(id: int) -> void:
	if not id in crew():
		return
	for node: Node in find_children("*", "Door", true, false):
		(node as Door).catch_up(id)
	for node: Node in find_children("*", "Storage", true, false):
		(node as Storage).catch_up(id)


## Host, koniec zlecenia: gaśnięcie samo nie zatrzymuje synchronizatorów, a gość może skasować miasto wcześniej niż my.
func go_silent() -> void:
	if not multiplayer.is_server() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	for node: Node in find_children("*", "MultiplayerSynchronizer", true, false):
		for id: int in multiplayer.get_peers():
			(node as MultiplayerSynchronizer).set_visibility_for(id, false)
	for part: String in ["Pedestrians", "Traffic"]:
		if has_node(part):
			(get_node(part).get("_peers") as Array).clear()


# --- 1. Linie ulic -------------------------------------------------------------------

## Odstęp ulic w modułach (4 = trzy rzędy działek między ulicami): przeważnie ciasno, jak w mieście.
func _gap() -> int:
	return 4 if _rng.randf() < 0.55 else 5


func _make_lines() -> void:
	# Kwartał Siedziby: kolumny 0..4 (ulice x = -14,5 i 21,5), wiersze 0..3 (z = -1,3 i 25,7).
	_xl = [0, 4]
	_zl = [0, 3]
	var west: int = _rng.randi_range(LINES_MIN_SIDE, LINES_TOTAL - LINES_MIN_SIDE)
	var north: int = _rng.randi_range(LINES_MIN_SIDE, LINES_TOTAL - LINES_MIN_SIDE)
	for k in west:
		_xl.push_front(_xl[0] - _gap())
	for k in LINES_TOTAL - west:
		_xl.append(_xl[-1] + _gap())
	for k in north:
		_zl.push_front(_zl[0] - _gap())
	for k in LINES_TOTAL - north:
		_zl.append(_zl[-1] + _gap())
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
	return seen.size() == _xl.size() * _zl.size() - (river.gone.size() if river != null else 0)


# --- 3. Moduły ---------------------------------------------------------------------------

func _mark_roads() -> void:
	for i in _xl.size():
		for j in _zl.size():
			var node := Vector2i(_xl[i], _zl[j])
			var mask: int = _node_mask(Vector2i(i, j))
			if mask == 0:
				continue   # skrzyżowanie zalane rzeką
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
	for m: Vector2i in curves.corners:
		_type[m] = CORNER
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


## Działki i parki, na których teren nie jest płaski, to skarpy.
func _mark_slopes() -> void:
	for m: Vector2i in _type.keys():
		if _type[m] in [BUILDING, PARK, CORNER] and not terrain.is_flat(m):
			_type[m] = SLOPE
	for m: Vector2i in passages.at:
		_type[m] = PASSAGE


## Wysokość ziemi w punkcie. Generator planuje na płasko (y od ziemi), a wspólne funkcje stawiania dodają to na końcu.
func ground_y(p: Vector3) -> float:
	if river != null and river.on_deck(p):
		return river.deck_height(p)   # most: płyta nad korytem
	return terrain.height(Vector2(p.x, p.z)) if terrain != null else 0.0


func on_ground(p: Vector3) -> Vector3:
	return p + Vector3(0, ground_y(p), 0)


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
		0.44 + _noise[0].get_noise_2dv(p) * 0.3,
		1.25 * exp(-pow(p.distance_to(_downtown) / 185.0, 2.0)) + _noise[1].get_noise_2dv(p) * 0.3,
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
			if curves.at.has(m):
				if curves.distance(p2) < ROAD_HALF_WIDTH:
					return Surfaces.ASPHALT
				return Surfaces.CONCRETE if paths.paved(p2) else Surfaces.GRASS
			var d: Vector2 = p2 - _center2(m)
			var mask: int = _road_mask.get(m, 0)
			if (mask & (N | S) and absf(d.x) < ROAD_HALF_WIDTH) 					or (mask & (E | W) and absf(d.y) < ROAD_HALF_WIDTH):
				return Surfaces.ASPHALT
			return Surfaces.CONCRETE
		HQ:
			return Surfaces.CONCRETE  # betonowe podwórko Siedziby
		PASSAGE:
			return Surfaces.CONCRETE if passages.on_path(p2, m) else Surfaces.GRASS
		PARK, TARGET, EMPTY, CORNER, SLOPE, SQUARE, RIVER:
			return Surfaces.CONCRETE if _is_paved(m, p2) or paths.paved(p2) else Surfaces.GRASS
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


## Dom klienta i dom docelowy: po dwa sąsiednie moduły przy tej samej ulicy, daleko od Siedziby i od siebie,
## w dzielnicy zapisanej w scenie domu (JobHouse.district).
func _pick_target() -> void:
	if free_roam:
		return
	if job.is_empty():
		var offers: Array[Dictionary] = JobBoard.generate(seed_value)
		job = offers[0] if not offers.is_empty() else {}
	if job.is_empty():
		push_warning("WorldGenerator: brak zlecenia (brak domów w scenes/houses?)")
		return
	var site: Array = _pick_site(JobBoard.house_district(job["pickup"]["scene"]))
	if site.is_empty():
		push_warning("WorldGenerator: brak miejsca na dom docelowy")
		return
	pickup_house = _build_house(site[2], site[1], true, site[0])
	suburb.set_target_house(site[0], pickup_house)
	target_position = pickup_house.position
	target_items = pickup_house.items

	var from: Vector3 = site[2]
	if job.get("heist", false):
		return      # nocna robota: łupy jadą prosto do Siedziby
	site = _pick_site(JobBoard.house_district(job["dropoff"]["scene"]), from)
	if site.is_empty():
		return
	destination_house = _build_house(site[2], site[1], false, site[0])
	destination_position = destination_house.position
	suburb.set_target_house(site[0], destination_house)
	destination_house.build_guides(job, pickup_house.items)

	if not job.has("dropoff2"):
		return
	site = _pick_site(JobBoard.house_district(job["dropoff2"]["scene"]), from)
	if site.is_empty():
		push_warning("WorldGenerator: brak miejsca na drugi adres")
		return
	second_house = _build_house(site[2], site[1], false, site[0], "2")
	suburb.set_target_house(site[0], second_house)
	second_house.build_guides(job, pickup_house.items, JobBoard.SECOND)


# --- Kasyno ------------------------------------------------------------------------------------------------------

const CASINO_BACK: float = 1.03          ## o tyle kasyno cofa się w podwórko, żeby został przed nim chodnik (SHOP_WALK)


## Śródmieście, dwa moduły przy ulicy i dwa puste za nimi, wszystkie na jednym poziomie. Osobny generator losowy, żeby kasyno nie przestawiało reszty losowań.
func _place_casino() -> void:
	if not casino_open:
		return
	var spots: Array[Vector2i] = []
	for m: Vector2i in _city_spots(COMMERCIAL):
		var o: Vector2i = _pair_of(m)
		var f: Vector2i = DIRS[_face[m]]
		if _type.get(m - f, EMPTY) == PARK and _type.get(o - f, EMPTY) == PARK \
				and terrain.same_level(m, o) and terrain.same_level(m, m - f) and terrain.same_level(o, o - f):
			spots.append(m)
	if spots.is_empty():
		push_warning("WorldGenerator: nie ma gdzie postawić kasyna")
		return
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([seed_value, "kasyno"])
	var m: Vector2i = spots[luck.randi_range(0, spots.size() - 1)]
	var o: Vector2i = _pair_of(m)
	var d: int = _face[m]
	var dir := Vector3(DIRS[d].x, 0, DIRS[d].y)
	for q: Vector2i in [m, o, m - DIRS[d], o - DIRS[d]]:
		_type[q] = TARGET
		cellars[q] = true
	casino = (load("res://scenes/casino/kasyno.tscn") as PackedScene).instantiate()
	casino.name = "Kasyno"
	casino.city = true
	casino.position = (_center(m) + _center(o)) * 0.5 - dir * CASINO_BACK
	casino.position.y = ground_y(casino.position)
	casino.rotation.y = atan2(-dir.x, -dir.z)
	add_child(casino)
	# Kasyno ma własny kawałek gruntu (18 x 9 m) z otworem na piwnicę; reszta działki to chodnik przed nim i podwórko z tyłu.
	for z: Vector2 in [Vector2(-M * 0.5 - CASINO_BACK, -M * 0.5), Vector2(M * 0.5, M * 1.5 - CASINO_BACK)]:
		_casino_yard(z.x, z.y)


func _casino_yard(z0: float, z1: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = PAVING[COMMERCIAL]
	mat.roughness = 0.95
	_local_box(casino, Vector3(0, -0.5 + 0.006, (z0 + z1) * 0.5), Vector3(M * 2.0, 1.0, z1 - z0), mat, true)


## Losuje i zajmuje działkę na dom ze zlecenia. Zwraca [moduły, kierunek frontu, środek domu] albo [].
## `from` - dom klienta: cel ma być od niego daleko.
func _pick_site(district: int, from: Vector3 = Vector3.INF) -> Array:
	var spots: Array[Vector2i] = _city_spots(district) if district != SUBURBAN else ([] as Array[Vector2i])
	var city: bool = not spots.is_empty()
	if not city:
		spots = _suburban_spots(1 if from == Vector3.INF else 2)
	if spots.is_empty():
		return []
	var m: Vector2i = spots[0]
	if from != Vector3.INF:
		var far: Array[Vector2i] = []
		var best_d: float = -1.0
		for c: Vector2i in spots:
			var dist: float = _center2(c).distance_to(Vector2(from.x, from.z))
			if dist > 130.0:
				far.append(c)
			if dist > best_d:
				best_d = dist
				m = c
		if not far.is_empty():
			spots = far
		else:
			spots = [m]
	m = spots[_rng.randi_range(0, spots.size() - 1)]
	var d: int = _face[m]
	var other: Vector2i = _pair_of(m)
	_type[m] = TARGET
	_type[other] = TARGET
	_face[other] = d
	if city:  # śródmieście i przemysł: dom sam zostawia przed sobą chodnik (jak budynki obok)
		city_targets[m] = other
		return [[m, other], d, (_center(m) + _center(other)) * 0.5]
	# Dom stoi na działce z ogrodem z tyłu - cofnięty od ulicy (chodnik + ogródek przed domem).
	return [[m, other], d, suburb.plan_target([m, other], d)]


## Sąsiedni moduł wzdłuż ulicy.
func _pair_of(m: Vector2i) -> Vector2i:
	return m + (Vector2i(1, 0) if _face[m] in [N, S] else Vector2i(0, 1))


## Wolne pary modułów z frontem do tej samej ulicy.
func _free_pairs() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if _type[m] == BUILDING and _type.get(_pair_of(m), EMPTY) == BUILDING and _face.get(_pair_of(m), 0) == _face[m]:
			out.append(m)
	return out


func _suburban_spots(need: int) -> Array[Vector2i]:
	var suburban: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	for m: Vector2i in _free_pairs():
		if _center2(m).distance_to(HQ_CENTER) < 110.0:
			continue
		any.append(m)
		if _district_of(m) == SUBURBAN and _district_of(_pair_of(m)) == SUBURBAN:
			suburban.append(m)
	for options: Array[Vector2i] in [_with_garden(suburban, M), _with_garden(suburban), suburban]:  # najchętniej z pełnym ogrodem
		if options.size() >= need:
			return options
	return any if suburban.is_empty() else suburban


## Miejsca w pierzei `district`: nie na rogu i nie między dwiema ulicami (dom zajmuje całą szerokość działki).
func _city_spots(district: int) -> Array[Vector2i]:
	var near: Array[Vector2i] = []
	var out: Array[Vector2i] = []
	for m: Vector2i in _free_pairs():
		var other: Vector2i = _pair_of(m)
		var step: Vector2i = other - m
		var front: Vector2i = DIRS[_face[m]]
		if _district_of(m) != district or _district_of(other) != district:
			continue
		var clear: bool = true
		for q: Vector2i in [m - step, other + step, m - front, other - front]:
			clear = clear and _type.get(q, EMPTY) != ROAD
		if clear:
			(out if _center2(m).distance_to(HQ_CENTER) >= 90.0 else near).append(m)
	return out if not out.is_empty() else near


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

func _build_roads() -> void:
	var keys: Array = _road_mask.keys()
	keys.sort()
	for m: Vector2i in keys:
		var mask: int = _road_mask[m]
		if curves.at.has(m) or terrain.ramp_of.has(m):   # wygięte kafle: RoadCurves.build i podjazdy CityTerrain
			if terrain.ramp_of.has(m):
				_to_decorate.append([m, mask])
			continue
		var tile: String
		var base: int
		match _bits(mask):
			4:
				tile = "ulica_krzyz"
				base = N | E | S | W
			3:
				tile = "ulica_t"
				base = N | E | S
			2:
				if mask == (N | S) or mask == (E | W):
					tile = "road_straight"
					base = N | S
					if _is_crossing_spot(m) and _rng.randf() < 0.5:
						tile = "ulica_pasy"
						crossings[m] = true
				else:
					tile = "ulica_zakret"
					base = E | S
			_:
				tile = "road_straight"
				base = N | S
		var rot: float = _rotation_for(base, mask)
		var straight: bool = tile == "road_straight"
		if straight:   # wpusty i włazy tylko na części kafli (z położenia, bez losowania)
			tile = ["ulica_a", "ulica_a", "ulica_b", "ulica_b", "ulica_c"][absi(hash(m)) % 5]
		_add(CityDecorCatalog.path(tile), Transform3D(Basis(Vector3.UP, rot), _center(m) + Vector3(0, 0.004, 0)))  # asfalt 4 mm nad ziemią
		if straight and not _edge.stubs.has(m):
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
	var over: Vector2i = Vector2i(0, 1) if along_x else Vector2i(1, 0)
	if _near_hq_entrance(c) or _type.get(m + over, EMPTY) in [TARGET, PASSAGE] or _type.get(m - over, EMPTY) in [TARGET, PASSAGE] or (river != null and river.touches_module(m)):
		return   # przed domem ze zlecenia i wjazdem w przejście nic nie stoi
	var lamp_side: float = 0.0
	var parked_side: Array = []
	if _rng.randf() < 0.4:
		var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
		lamp_side = side
		var pos: Vector3 = c + perp * (3.95 * side)  # za krawężnikiem
		var to_road: Vector3 = -perp * side
		var rot: float = atan2(to_road.z, -to_road.x)  # ramię latarni = lokalne -X
		if not _near_gate(pos, GATE_W * 0.5 + 1.0):
			lamps.add(on_ground(pos), rot, 1 if _district_of(m + (Vector2i(0, int(side)) if along_x else Vector2i(int(side), 0))) == COMMERCIAL else 0)  # (rysowanie, kolizja i przewracanie - StreetLamps)
	var step := Vector2i(1, 0) if along_x else Vector2i(0, 1)
	var calm: bool = _road_mask.get(m + step, 0) == mask and _road_mask.get(m - step, 0) == mask \
			and not curves.at.has(m + step) and not curves.at.has(m - step)
	if _rng.randf() < 0.1 and calm and terrain.is_flat(m):
		# Zaparkowane na poboczu, dwoma kołami na chodniku, przed linią pieszych (pasy zostają wolne dla ruchu),
		# nie tuż przy skrzyżowaniu ani zakręcie (tam auta skręcają szerzej).
		var side: float = -lamp_side if lamp_side != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
		var pos: Vector3 = c + perp * (3.75 * side) + Vector3(0, 0.243, 0)
		var heading: float = (PI * 0.5 if along_x else 0.0) + (PI if _rng.randf() < 0.5 else 0.0)
		if not _near_gate(pos, GATE_W * 0.5 + 2.5):
			add_parked(pos, heading)
			parked_side = [side]
	decor.street(m, along_x, parked_side, calm, lamp_side)


func _near_hq_entrance(p: Vector3) -> bool:
	return absf(p.x - ORIGIN.x) < 1.0 and p.z > DRIVEWAY_Z.x - 12.0 and p.z < DRIVEWAY_Z.y + 12.0


func _build_blocks() -> void:
	var used: Dictionary = {}
	var deep: Dictionary = _plan_deep_lots()  ## moduł -> [środek, kierunek] (działka stawiana raz) albo [] (reszta)
	for plot: Dictionary in _plots:
		_build_plot(plot)
		for pm: Vector2i in plot["mods"]:
			used[pm] = true
	var keys: Array = _type.keys()
	keys.sort()
	courts = CityCourts.new(self)
	courts.plan_all(keys.filter(func(m: Vector2i) -> bool:
		return _type[m] == PARK and _district_of(m) == COMMERCIAL and not (used.has(m) or cellars.has(m) or city_targets.has(m) or city_targets.values().has(m) \
				or suburb.lot_of.has(m) or suburb.yard_claims.has(m) or deep.has(m) or _near_suburb(m))))
	for m: Vector2i in keys:
		if used.has(m):
			continue
		if cellars.has(m):       # kasyno: grunt i chodnik ma swój
			used[m] = true
			continue
		if city_targets.has(m):  # dom ze zlecenia w pierzei: sama nawierzchnia
			for tm: Vector2i in [m, city_targets[m]]:
				used[tm] = true
				_flat_box(_center(tm), Vector2(M, M), PAVING[_district_of(tm)], 0.012)
			continue
		if suburb.lot_of.has(m):  # przedmieście: działka z ogrodem (SuburbBuilder)
			var idx: int = suburb.lot_of[m]
			for lm: Vector2i in suburb.lots[idx]["mods"]:
				used[lm] = true
			suburb.build_lot(idx)
			continue
		if deep.has(m):
			used[m] = true
			if not (deep[m] as Array).is_empty():
				_place_lot(deep[m][0], deep[m][1], 2, COMMERCIAL, _street_key(m, deep[m][1]), 2)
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
				elif _rng.randf() < PAIR_CHANCE[district] and not used.has(other) and not deep.has(other) \
						and _type.get(other, EMPTY) == BUILDING and _face.get(other, 0) == d \
						and _district_of(other) == district and _pair_fits(m, other, d, district):
					used[other] = true
					_place_lot((_center(m) + _center(other)) * 0.5, d, 2, district, _street_key(m, d))
				else:
					_place_lot(_center(m), d, 1, district, _street_key(m, d))
			BOUNDARY:
				_edge.build_module(m)
			PARK:
				_place_yard(m, _district_of(m))
			CORNER, SLOPE:
				slopes.build_module(m)
		used[m] = true


## Głębokie działki 2 x 2 w śródmieściu: dwa moduły przy ulicy i dwa za nimi w głębi kwartału.
func _plan_deep_lots() -> Dictionary:
	var out: Dictionary = {}
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if _type[m] != BUILDING or _district_of(m) != COMMERCIAL:
			continue
		var d: int = _face[m]
		var along := Vector2i(1, 0) if d in [N, S] else Vector2i(0, 1)
		var mods: Array[Vector2i] = [m, m + along, m - DIRS[d], m + along - DIRS[d]]
		var ok: bool = true
		for i in 4:
			var q: Vector2i = mods[i]
			ok = ok and _type.get(q, EMPTY) == (BUILDING if i < 2 else PARK) and not out.has(q) \
					and _district_of(q) == COMMERCIAL and (i >= 2 or _face.get(q, 0) == d) \
					and not _plot_of.has(q) and not suburb.lot_of.has(q) and not suburb.yard_claims.has(q)
		if not ok or not _pair_fits(m, m + along, d, COMMERCIAL) or _rng.randf() > DEEP_CHANCE:
			continue
		var c := Vector3.ZERO
		for q: Vector2i in mods:
			c += _center(q) * 0.25
			out[q] = []
		out[m] = [c, d]
	return out


## Czy na działce z dwóch modułów zostanie szerokość na duży budynek (z ulicami z obu boków - nie).
func _pair_fits(m: Vector2i, other: Vector2i, d: int, district: int) -> bool:
	if district == SUBURBAN:
		return true
	var step := Vector2i(1, 0) if d in [N, S] else Vector2i(0, 1)
	return _type.get(m - step, EMPTY) != ROAD or _type.get(other + step, EMPTY) != ROAD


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
## budynkiem przy każdej ulicy obok modułu.
func _register_walkways() -> void:
	var keys: Array = _type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if _type[m] in [SLOPE, PASSAGE, SQUARE, RIVER]:   # półka przy ulicy na skarpie i wejście w przejście - chodnik w każdej dzielnicy
			for d: int in DIRS:
				if _type.get(m + DIRS[d], EMPTY) == ROAD and not curves.at.has(m + DIRS[d]):
					walkways[Vector3i(m.x, m.y, d)] = WALK_LINE
			continue
		if not _type[m] in [BUILDING, TARGET] or _district_of(m) == SUBURBAN or suburb.lot_of.has(m):
			continue
		for d: int in DIRS:
			if _type.get(m + DIRS[d], EMPTY) != ROAD:
				continue
			walkways[Vector3i(m.x, m.y, d)] = WALK_LINE


## Pierzeja = ulica, przy której stoi działka, i strona ulicy (żeby sąsiedzi się nie powtarzali).
func _street_key(m: Vector2i, d: int) -> String:
	var road: Vector2i = m + DIRS[d]
	return "%d:%d" % [d, road.y if d in [N, S] else road.x]


## Budynek na działce: `width` modułów wzdłuż ulicy, `depth` w głąb, front w stronę `d`.
## `yard` - o tyle [m] dom na skraju miasta może wejść w swój ogród za granicą mapy.
func _place_lot(center: Vector3, d: int, width: int, district: int, street: String = "", depth: int = 1, yard: float = 0.0) -> void:
	var dir: Vector2i = DIRS[d]
	# Przed budynkiem (i z boku, przy bocznej ulicy na rogu) zostaje pas chodnika. W śródmieściu
	# i przy zakładach budynek może zająć resztę działki - pierzeja jest ciągła.
	var lot := Vector2(M * width - (0.7 if district == SUBURBAN else 0.1), M * depth - SHOP_WALK - 0.05 + yard)
	var lot_shift := Vector2(0.0, -(SHOP_WALK + yard) * 0.5)  ## przesunięcie środka działki: x wzdłuż ulicy, y do ulicy
	var along_i := Vector2i(-dir.y, dir.x)
	var corner: float = SHOP_WALK - 0.2 if district == INDUSTRIAL else SHOP_WALK
	var front_row: Vector3 = center + Vector3(dir.x, 0, dir.y) * M * (depth - 1) * 0.5
	for side: int in [-1, 1]:
		var end: Vector3 = front_row + Vector3(along_i.x, 0, along_i.y) * side * M * (width + 1) * 0.5
		if _type.get(_module_at(end), EMPTY) == ROAD:
			lot.x -= corner
			lot_shift.x -= side * corner * 0.5
	if district != SUBURBAN:
		var behind: Vector3 = center - Vector3(dir.x, 0, dir.y) * M * (depth + 1) * 0.5
		if _type.get(_module_at(behind + Vector3(dir.y, 0, dir.x).abs() * M * (width - 1) * 0.5), EMPTY) == ROAD:  # ulica też z tyłu
			lot.y -= SHOP_WALK
			lot_shift.y += SHOP_WALK * 0.5
		_flat_box(center, Vector2(M * width, M * depth) if d in [N, S] else Vector2(M * depth, M * width),
				PAVING[district], 0.012)
	var choice: Array = _pick_model(district, lot, _recent.get(street, []), center)
	if choice.is_empty():
		return
	var path: String = choice[0]
	var look: Color = choice[1]
	_remember(street, path, look)

	# Nie od linijki: cofnięcie od ulicy, przesunięcie w bok i lekki obrót w granicach działki.
	var rule: Array = PLACEMENT[district]
	var box: AABB = _model_aabb(path)
	var size: Vector3 = box.size
	var to_road := Vector3(dir.x, 0, dir.y)
	var along := Vector3(-to_road.z, 0, to_road.x)
	var slack_depth: float = maxf(lot.y - size.z, 0.0)
	var slack_side: float = maxf(lot.x - size.x, 0.0)
	var setback: float = slack_depth * _rng.randf_range(rule[0], rule[1])
	var place: Vector3 = center + to_road * (slack_depth * 0.5 - setback + lot_shift.y) \
			+ along * (slack_side * 0.5 * rule[2] * _rng.randf_range(-1.0, 1.0) + lot_shift.x)
	var yaw: float = deg_to_rad(rule[3]) * _rng.randf_range(-1.0, 1.0)
	var rot: float = atan2(-float(dir.x), -float(dir.y)) + yaw  # front modeli = lokalne -Z
	var pos: Vector3 = _put_building(path, place, rot, look)
	if district == INDUSTRIAL and _rng.randf() < 0.3:
		# Komin za halą albo obok niej - tylko tam, gdzie jest wolne miejsce (nie w środku hali).
		var side_sign: float = 1.0 if _rng.randf() < 0.5 else -1.0
		var rel: Vector3 = place - center
		var back_free: float = rel.dot(to_road) - size.z * 0.5 + lot.y * 0.5 - lot_shift.y
		var left_free: float = rel.dot(along) - size.x * 0.5 + lot.x * 0.5 - lot_shift.x
		var right_free: float = lot.x * 0.5 + lot_shift.x - rel.dot(along) - size.x * 0.5
		var mid: Vector3 = center + to_road * lot_shift.y + along * lot_shift.x
		var spot := Vector3.INF
		if back_free >= 2.2:
			spot = mid - to_road * (lot.y * 0.5 - back_free * 0.5) + along * lot.x * 0.3 * side_sign
		elif maxf(left_free, right_free) >= 2.2:
			var gap: float = left_free if left_free >= right_free else right_free
			var sgn: float = -1.0 if left_free >= right_free else 1.0
			spot = mid + along * sgn * (lot.x * 0.5 - gap * 0.5) - to_road * lot.y * 0.25
		if spot != Vector3.INF:
			_put_building(building_path(["komin_a", "komin_b"][_rng.randi_range(0, 1)]), spot, rot, building_look("komin_a", _rng))
	if district == SUBURBAN:
		var garden := Vector2(lot.x, M - 0.6)
		var gaps: Array = _house_access(path, Basis(Vector3.UP, rot), pos, center, d, garden)
		_suburban_garden(center, d, garden, setback + SHOP_WALK, gaps)


static func building_path(building: String) -> String:
	return BuildingCatalog.DIR + building + ".glb"


## Dane modelu z BuildingCatalog ({} = to nie jest budynek).
static func building_info(path: String) -> Dictionary:
	if not path.begins_with(BuildingCatalog.DIR):
		return {}
	return BuildingCatalog.DATA.get(path.get_file().get_basename(), {})


## Losowy wygląd budynku (INSTANCE_CUSTOM w shaders/building.gdshader): ściany, dach, akcent, ziarno.
static func building_look(building: String, rng: RandomNumberGenerator) -> Color:
	var info: Dictionary = BuildingCatalog.DATA[building]
	var walls: Array = info["walls"]
	var roofs: Array = info["roofs"]
	var look := Color(walls[rng.randi_range(0, walls.size() - 1)], roofs[rng.randi_range(0, roofs.size() - 1)],
			rng.randi_range(0, 7), rng.randi_range(0, 255))
	if info["kind"] == "ind":
		look.a += 256.0  # zakład: w oknach żaluzje i kartony zamiast firanek
	return look


## Stawia budynek (model + kolizja) tak, żeby środek jego obrysu wypadł w `place`.
## Zwraca położenie początku układu modelu.
func _put_building(path: String, place: Vector3, rot: float, look: Color, solid: bool = true) -> Vector3:
	var b := Basis(Vector3.UP, rot)
	var box: AABB = _model_aabb(path)
	var c: Vector3 = box.get_center()
	var pos: Vector3 = place - b * Vector3(c.x, 0.0, c.z) + Vector3(0, 0.0165, 0)  # 4 mm nad nawierzchnią (0,012), inaczej podłoga wnęki drzwi mruga z chodnikiem
	pos -= b.z * (0.002 * _free_step(place))
	_add_building(path, Transform3D(b, pos), look)
	decor.clear_openings(path, b, pos)
	decor.roof_ad(path.get_file().get_basename(), b, pos, rot)
	grass.cover_box(Vector3(place.x, 1.0, place.z), b, Vector3(box.size.x + 0.3, 2.5, box.size.z + 0.3), Color.WHITE)
	if solid:
		_building_collider(path, b, pos, rot)
		if building_info(path)["kind"] in ["sub", "com", "ind"]:
			_house_rect = [place, box.size, rot]
	return pos


## Sąsiednie domy zachodzą na siebie gzymsami i pilastrami. Fasady w jednej płaszczyźnie by tam mrugały,
## więc każdy dom jest wysunięty o inną wielokrotność 2 mm niż stojące obok (najmniejszą wolną).
func _free_step(place: Vector3) -> int:
	const CELL: float = 24.0
	var at := Vector2(place.x, place.z)
	var cell := Vector2i(floori(at.x / CELL), floori(at.y / CELL))
	var used: Array = []
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			for q: Vector3 in _steps_taken.get(Vector2i(x, z), []):
				if at.distance_squared_to(Vector2(q.x, q.y)) < CELL * CELL:
					used.append(int(q.z))
	var step: int = 0
	while used.has(step):
		step += 1
	if not _steps_taken.has(cell):
		_steps_taken[cell] = []
	(_steps_taken[cell] as Array).append(Vector3(at.x, at.y, step))
	return step


## Zapamiętuje model i kolor ściany, żeby sąsiedzi z tej samej pierzei się nie powtarzali.
func _remember(street: String, path: String, look: Color) -> void:
	var recent: Array = _recent.get(street, [])
	recent.append("%s|%d" % [path, int(look.r)])
	_recent[street] = recent.slice(-4)


## Losuje budynek danej dzielnicy, który zmieści się na działce `lot` [szerokość, głębokość].
## Częściej wypadają te, które lepiej ją wypełniają; w śródmieściu im bliżej centrum (`at`),
## tym wyższe. `avoid` - ostatnie modele z tej pierzei. Zwraca [ścieżka, wygląd] albo [].
func _pick_model(district: int, lot: Vector2, avoid: Array = [], at: Vector3 = Vector3.INF) -> Array:
	var options: Array = []  # [nazwa, waga]
	var widest: float = 0.0
	for n: String in BuildingCatalog.DATA:
		var info: Dictionary = BuildingCatalog.DATA[n]
		var foot: Array = info["foot"]
		var w: float = foot[1] - foot[0]
		var dep: float = foot[3] - foot[2]
		if info["kind"] == KIND[district] and w <= lot.x + FIT_SLACK and dep <= lot.y + FIT_SLACK:
			widest = maxf(widest, w)
			options.append([n, pow(w * dep / (lot.x * lot.y), 1.5), w])
	if options.is_empty():
		return []
	if district == COMMERCIAL:
		options = options.filter(func(o: Array) -> bool: return o[2] >= widest * TERRACE_FILL)
	var center_near: float = 0.5
	if district == COMMERCIAL and at != Vector3.INF:
		center_near = clampf(1.0 - Vector2(at.x, at.z).distance_to(_downtown) / TOWER_RADIUS, 0.0, 1.0)
	var total: float = 0.0
	for o: Array in options:
		if district == COMMERCIAL:
			var tall: float = clampf((float(BuildingCatalog.DATA[o[0]]["h"]) - 6.0) / 30.0, 0.0, 1.0)
			o[1] *= lerpf(1.25 - tall, 0.25 + tall, center_near)
		for k in avoid.size():  # im świeższy sąsiad, tym mniejsza szansa na ten sam model
			if String(avoid[k]).begins_with(building_path(o[0]) + "|"):
				o[1] *= 0.02 if k >= avoid.size() - 2 else 0.2
		total += o[1]
	var roll: float = _rng.randf() * total
	var pick: String = options[-1][0]
	for o: Array in options:
		roll -= o[1]
		if roll <= 0.0:
			pick = o[0]
			break
	var look: Color = building_look(pick, _rng)
	if not avoid.is_empty() and int(look.r) == int(String(avoid[-1]).get_slice("|", 1)):
		look = building_look(pick, _rng)  # sąsiad ma ten sam kolor - jeszcze jedno losowanie
	return [building_path(pick), look]


## Ścieżka do drzwi i podjazd do bramy garażowej (położenie odczytane z modelu domu),
## czasem auto na podjeździe. Zwraca zajęte odcinki frontu [przesunięcie wzdłuż ulicy, pół szerokości].
func _house_access(path: String, house_basis: Basis, pos: Vector3, center: Vector3, d: int, lot: Vector2) -> Array:
	var dir: Vector2i = DIRS[d]
	var to_road := Vector3(dir.x, 0, dir.y)
	var along := Vector3(-to_road.z, 0, to_road.x)
	var road_basis := Basis(Vector3.UP, atan2(to_road.x, to_road.z))
	var front_line: float = (center + to_road * (lot.y * 0.5 + 0.3)).dot(to_road)
	var gaps: Array = []
	for o: Array in _openings(path):
		var at: Vector3 = pos + house_basis * Vector3(o[0], 0.0, o[3])
		var length: float = front_line - at.dot(to_road)
		if length < 0.6:
			continue
		var garage: bool = o[2]
		var width: float = (o[1] + 0.8) if garage else 1.3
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


## Ostatnio postawiony dom: [środek, wymiary, obrót] - ogródek i podjazd go omijają.
var _house_rect: Array = []


## Czy punkt leży w obrysie ostatniego domu (z zapasem).
func _in_house(p: Vector3, margin: float) -> bool:
	if _house_rect.is_empty():
		return false
	var local: Vector3 = Basis(Vector3.UP, _house_rect[2]).inverse() * (p - (_house_rect[0] as Vector3))
	var size: Vector3 = _house_rect[1]
	return absf(local.x) < size.x * 0.5 + margin and absf(local.z) < size.z * 0.5 + margin


## Drzwi i bramy garażowe na froncie budynku: [środek x, szerokość, garaż?, z frontu, wysokość] w metrach.
func _openings(path: String) -> Array:
	return building_info(path).get("open", [])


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
	var tree_at: Vector3 = center + along * (lot.x * 0.5 - 0.8) * tree_side + to_road * (lot.y * 0.5 - 1.4)  # za linią marszu pieszych
	if _rng.randf() < 0.7 and free.call((lot.x * 0.5 - 0.8) * tree_side, 0.6) and not _in_house(tree_at, 0.5):
		var p: Vector3 = tree_at
		decor.put(CityDecor.YOUNG[_rng.randi_range(0, CityDecor.YOUNG.size() - 1)], p, _rng.randf() * TAU, _rng.randf_range(1.0, 1.25))
		_box_collider(p + Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3), 0.0)
	var pl_side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var planter_at: Vector3 = center - along * (lot.x * 0.5 - 1.2) * pl_side + to_road * (lot.y * 0.5 - 1.3)
	if _rng.randf() < 0.5 and free.call(-(lot.x * 0.5 - 1.2) * pl_side, 0.5) and not _in_house(planter_at, 0.3) \
			and planter_at.distance_to(tree_at) > 1.0:
		var p2: Vector3 = planter_at
		decor.put(["donica_b", "donica_c", "donica_d"][_rng.randi_range(0, 2)], p2, rot + PI)
	if setback > 1.6 and _rng.randf() < 0.35:
		# Niski żywopłot wzdłuż chodnika z przerwą na wejście (bez kolizji - to tylko krzaki).
		var n: int = int(lot.x / 0.9)
		for k in n:
			var t: float = (k + 0.5) / n - 0.5
			if not free.call(t * lot.x, 0.45) or (gaps.is_empty() and absf(t) < 0.12):
				continue
			var p3: Vector3 = center + to_road * (lot.y * 0.5 - 1.3) + along * t * lot.x
			if _in_house(p3, 0.4):
				continue
			decor.put("krzak_kula", p3, _rng.randf() * TAU, _rng.randf_range(0.75, 0.95))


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
			paths.yard(m)
			decor.yard(c, by_road)
		COMMERCIAL:
			var roll: float = _rng.randf()
			if courts.plan.has(m):
				courts.build(m)
				return
			_flat_box(c, Vector2(M, M), PAVING[COMMERCIAL], 0.012)
			paths.yard(m)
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
			elif roll < 0.65:
				decor.plaza(c, 2.7 if by_road else 4.2)
			else:
				decor.grove(c, 2.7 if by_road else 4.0)
		_:
			_place_park(m)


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
	var by_road: bool = DIRS.values().any(func(d: Vector2i) -> bool: return _type.get(m + d, EMPTY) == ROAD)
	paths.green[m] = true
	decor.park(_center(m), 2.7 if by_road else 3.8)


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
const FENCE_H: float = 2.0
const FENCE_INSET: float = 0.3       ## ogrodzenie tyle od chodnika (granicy działki bez ulicy)
const GATE_W: float = 6.0
const GATE_SIDE: float = 1.2         ## odstęp bramy od bocznego ogrodzenia
const LANE_W: float = 7.5            ## pas od bramy w głąb działki: dojazd + plac składowy
const PARK_DEPTH: float = 5.4        ## rząd miejsc parkingowych przy ogrodzeniu od ulicy
const PARK_SPACE: float = 2.6
const C_PANEL_CONCRETE := Color(0.66, 0.65, 0.62)
const C_LOT_ASPHALT := Color(0.3, 0.3, 0.32)
const C_LINE := Color(0.9, 0.9, 0.86)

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
	paths.entry(_gates[-1], f[0], GATE_W)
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
	var side_out: float = -s * (e_o - 0.5)
	var zlo: float = minf(lane_in - s * 0.2, side_out)
	var zhi: float = maxf(lane_in - s * 0.2, side_out)
	var zv0: float = (fi + 0.6 + PARK_DEPTH + 1.6) if deep else fi + 0.7
	var zv1: float = fb - (0.7 if deep else 0.4)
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
		decor.tree(tp, 0.7, 0.85)
	elif not bld.is_empty():
		# Płytka działka: kilka aut przed halą, jeśli jest miejsce.
		var room: float = float(bld[2]) - fi - 0.6
		if room >= 5.0:
			for k in 2:
				var cu: float = lerpf(float(bld[0]), float(bld[1]), 0.3 + 0.4 * k)
				if _rng.randf() < 0.6:
					add_parked(at.call(cu, fi + 0.3 + room * 0.5) + Vector3(0, 0.26, 0), face_yaw + PI * 0.5)

	if deep and _rng.randf() < 0.6:
		_put_building(building_path("portiernia"), at.call(s * (e_s - 1.45), fi + 3.4), face_yaw + PI, building_look("portiernia", _rng))

	# Plac składowy wzdłuż bocznego ogrodzenia w pasie dojazdowym (przy bramie zostaje wjazd).
	decor.yard_row(at, s * (e_s - 0.2), -s, (fi + PARK_DEPTH + 2.3) if deep else (fi + 3.5), fb - 0.2, face_yaw)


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
	var street: String = "zaklady"  # hale na sąsiednich działkach też mają się różnić
	var choice: Array = _pick_model(INDUSTRIAL, Vector2(zw, zd), _recent.get(street, []))
	if choice.is_empty():
		return []
	_remember(street, choice[0], choice[1])
	var size: Vector3 = _model_aabb(choice[0]).size
	var u: float = (u0 + u1) * 0.5 + maxf(zw - size.x, 0.0) * 0.5 * _rng.randf_range(-0.6, 0.6)
	var v: float = v1 - size.z * 0.5 - clampf(zd - size.z, 0.0, 1.0) * _rng.randf()
	_put_building(choice[0], at.call(u, v), atan2(to_road.x, to_road.z) + PI, choice[1])  # front modeli = lokalne -Z
	return [u - size.x * 0.5, u + size.x * 0.5, v - size.z * 0.5]


func _fence(a: Vector3, b: Vector3, concrete: bool) -> void:
	var length: float = a.distance_to(b)
	if length < 0.3:
		return
	var yaw: float = atan2(b.x - a.x, b.z - a.z)   ## lokalne +Z wzdłuż odcinka
	var basis := Basis(Vector3.UP, yaw)
	var mid: Vector3 = (a + b) * 0.5
	var step: float = 2.0 if concrete else 2.5
	var count: int = maxi(1, ceili(length / step))
	if not concrete:
		_wire_box(Transform3D(basis, mid + Vector3(0, 0.24 + (FENCE_H - 0.24) * 0.5, 0)), Vector3(0.03, FENCE_H - 0.24, length))
	# Przęsła z tools/decor/roads.py (słupek + wypełnienie), dociągnięte do długości odcinka.
	var model: String = "plot_beton" if concrete else "plot_siatka"
	var fit := Basis(basis.x, basis.y, basis.z * (length / count / step))
	for k in count:
		_add(CityDecorCatalog.path(model), Transform3D(fit, a.lerp(b, float(k) / count)))
	_add(CityDecorCatalog.path(model + "_slup"), Transform3D(basis, b))
	_box_collider(mid + Vector3(0, FENCE_H * 0.5, 0), Vector3(0.2, FENCE_H, length), yaw)


## Brama: grubsze słupki, skrzydło przesuwne odsunięte za ogrodzenie (do środka działki)
## i podniesiony szlaban w żółto-czerwone pasy.
func _gate(at: Callable, gate_u: float, s: float, face_yaw: float) -> void:
	var fi: float = FENCE_INSET + SuburbBuilder.SIDEWALK_W  ## linia ogrodzenia od frontu (za chodnikiem)
	var g_in: float = gate_u - s * GATE_W * 0.5
	var g_out: float = gate_u + s * GATE_W * 0.5
	for u: float in [g_in, g_out]:
		var p: Vector3 = at.call(u, fi)
		_add(CityDecorCatalog.path("brama_slup"), Transform3D(Basis(Vector3.UP, face_yaw), p))
		_box_collider(p + Vector3(0, 1.15, 0), Vector3(0.24, 2.3, 0.24), 0.0)
	# Skrzydło (otwarte): wzdłuż ogrodzenia, tuż za nim, od krawędzi bramy w stronę środka.
	var a: Vector3 = at.call(g_in, fi + 0.25)
	var b: Vector3 = at.call(g_in - s * GATE_W, fi + 0.25)
	var yaw: float = atan2(b.x - a.x, b.z - a.z)
	var basis := Basis(Vector3.UP, yaw)
	var mid: Vector3 = (a + b) * 0.5
	_add(CityDecorCatalog.path("brama_skrzydlo"), Transform3D(basis, a))
	_wire_box(Transform3D(basis, mid + Vector3(0, 1.0, 0)), Vector3(0.02, 1.62, GATE_W - 0.02))
	_box_collider(mid + Vector3(0, 1.0, 0), Vector3(0.1, 1.9, GATE_W), yaw)
	# Szlaban przy wewnętrznej krawędzi wjazdu, podniesiony.
	var post: Vector3 = at.call(g_in + s * 0.5, fi + 1.4)
	_box_collider(post + Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3), face_yaw)
	var dir: Vector3 = (at.call(g_in + s * 1.0, fi + 1.4) - post).normalized()
	_add(CityDecorCatalog.path("szlaban"), Transform3D(Basis(Vector3.UP, atan2(-dir.z, dir.x)), post))


## Bryła z siatki ogrodzenia (prześwitującej) - do zbiorczej siatki kwadratu.
func _wire_box(t: Transform3D, size: Vector3) -> void:
	t.origin = on_ground(t.origin)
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


## Kępy trawy przy murku Siedziby: po obu stronach, gęściej w środku i za budynkiem, z przerwą
## na wjazd. Tylko wygląd (bez kolizji). Własny generator losowy - miasto z tego samego ziarna
## zostaje bez zmian.
func _hq_weeds(r: Rect2, gate0: float, gate1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 4711
	# To, co stoi na placu tuż przy murku (wiaty i kontener, klatki z butlami i rowery, palety i beczki).
	var props: Array[Rect2] = [Rect2(-10.0, 11.0, 3.6, 10.2), Rect2(-6.4, 18.8, 6.4, 2.4), Rect2(-9.6, 3.2, 8.0, 1.8)]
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
			var s: float = rng.randf_range(0.6, 1.1) if inside else rng.randf_range(0.5, 0.8)
			if props.any(func(area: Rect2) -> bool: return area.has_point(p)):
				continue
			_add(CityDecorCatalog.path(CityDecor.GRASS[rng.randi_range(0, 2)]),
					Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0.0, p.y)))


func _build_bounds() -> void:
	var lo: Vector2 = _center2(Vector2i(_amin, _bmin)) - Vector2(M, M) * 0.5
	var hi: Vector2 = _center2(Vector2i(_amax, _bmax)) + Vector2(M, M) * 0.5
	var c := Vector2((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5)
	var w: float = hi.x - lo.x
	var d: float = hi.y - lo.y
	for spec: Array in [[Vector3(lo.x - 1, 15, c.y), Vector3(2, 80, d + 4)], [Vector3(hi.x + 1, 15, c.y), Vector3(2, 80, d + 4)],
			[Vector3(c.x, 15, lo.y - 1), Vector3(w + 4, 80, 2)], [Vector3(c.x, 15, hi.y + 1), Vector3(w + 4, 80, 2)]]:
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
	env.fog_light_color = RenderTuning.FOG_COLOR  # ten sam ciepły nastrój co w Siedzibie (RenderTuning)
	RenderTuning.city_fog(env)
	if not has_node("CityView"):
		add_child(CityView.new())
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		sky.sky_horizon_color = RenderTuning.SKY_HORIZON
		sky.ground_horizon_color = RenderTuning.SKY_HORIZON
		sky.ground_bottom_color = Color(0.5, 0.5, 0.48)  # neutralny: to światło odbija się na sufity


# --- 5. Dom docelowy ------------------------------------------------------------------------

## Dom ze zlecenia (scena z wylosowanym układem): z meblami klienta (TargetHouse) albo dom
## docelowy (DestinationHouse) z meblami, które już tam stoją.
func _build_house(center: Vector3, d: int, furnished: bool, mods: Array = [], which: String = "") -> JobHouse:
	var dir: Vector2i = DIRS[d]
	var spec: Dictionary = job["pickup"] if furnished else job["dropoff" + which]
	var house := (load(spec["scene"]) as PackedScene).instantiate() as JobHouse
	house.name = "TargetHouse" if furnished else "DestinationHouse" + which
	house.use_layout(int(spec["layout"]))
	house.position = center
	house.rotation.y = atan2(-float(dir.x), -float(dir.y))  # front domu (-Z) do ulicy
	add_child(house)
	if not mods.is_empty():  # bez ogrodu z tyłu: odsunięty od ulicy, żeby zmieścił się chodnik
		house.position = suburb.fit_house(mods, house, center, d)
	house.position.y = ground_y(house.position)
	# Krawędź ulicy w układzie domu (z = ujemne, front domu to -Z) - HouseNav sięga siatką do
	# chodnika, pomocny klient odkłada rzeczy w ogródku przed domem.
	var edge: Vector3 = center + Vector3(dir.x, 0, dir.y) * M * 0.5
	house.set_meta("street_z", -(edge - house.position).dot(Vector3(dir.x, 0, dir.y)))
	# Dom klienta: cały układ (część jedzie). Dom docelowy: meble, które już tam stoją -
	# wolne zostają tylko miejsca z konturami na rzeczy klienta.
	house.spawn_items(job if furnished else {"items": job.get("dest_items" + which, [])})
	if job.get("heist", false):
		HeistSafe.place(house, job)
		house.night()
	if furnished:
		house.spawn_loot(job)  # lepkie ręce: drobne cenne rzeczy na meblach
	_limit_house_range(house)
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
const PHOTO_FROM: float = 180.0      ## stąd (od środka kwadratu) drzewa są zdjęciami: osiem gatunków w jednej paczce
const PHOTO_MARGIN: float = 15.0
const BUILDING_MATERIAL: ShaderMaterial = preload("res://assets/models/buildings/building_material.tres")
const DETAIL_RANGE: float = 110.0    ## drobne elementy budynków (od środka kwadratu CHUNK)
## Drobiazgi znikają z odległości płynnie (dithering) - w tle i tak ich nie widać, a są w mgle.
## [fragment ścieżki, koniec zasięgu, szerokość przejścia]
## [fragment ścieżki, koniec zasięgu, margines (zanikanie), cień?] - drobiazgi znikają
## wcześnie, najmniejsze nie rzucają cienia (mniej wywołań rysowania przy tej samej scenie).
const FADE_RULES: Array = [
	["car_", 150.0, 35.0, true],
]


func _add(path: String, t: Transform3D) -> void:
	t.origin = on_ground(t.origin)
	var p: Vector3 = t.origin
	var backdrop: bool = not _city_rect().grow(2.0).has_point(Vector2(p.x, p.z))
	var size: float = BACKDROP_CHUNK if backdrop else CHUNK
	var key := "%s|%d|%d|%d" % [path, int(backdrop), floori(p.x / size), floori(p.z / size)]
	if not _batches.has(key):
		_batches[key] = []
	(_batches[key] as Array).append(t)


## Budynek z tools/buildings: jeden wspólny materiał, a kolory i szyld z `look` (building_look).
func _add_building(path: String, t: Transform3D, look: Color) -> void:
	t.origin = on_ground(t.origin)
	var p: Vector3 = t.origin
	var backdrop: bool = not _city_rect().grow(2.0).has_point(Vector2(p.x, p.z))
	var size: float = BACKDROP_CHUNK if backdrop else CHUNK
	var key: Array = [path, backdrop, floori(p.x / size), floori(p.z / size)]
	if not _building_batches.has(key):
		_building_batches[key] = []
	(_building_batches[key] as Array).append([t, look])
	Occluders.box_building(path.get_file().get_basename(), t, _occ_points, _occ_index)


## Budynki: siatka "body" widoczna zawsze, a "detail" (balustrady, klamki, rynny, szprosy) tylko z bliska.
func _flush_buildings() -> void:
	var meshes: Dictionary = {}  ## ścieżka -> siatki modelu
	for key: Array in _building_batches:
		var path: String = key[0]
		if not meshes.has(path):
			var model: Node3D = (load(path) as PackedScene).instantiate()
			meshes[path] = _meshes(model).map(func(mi: MeshInstance3D) -> Array: return [mi.mesh, String(mi.name) == "detail"])
			model.free()
		var items: Array = _building_batches[key]
		for part: Array in meshes[path]:
			if part[1] and key[1]:
				continue  # daleko za miastem drobiazgów nie widać
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = part[0]
			mm.instance_count = items.size()
			for k in items.size():
				mm.set_instance_transform(k, items[k][0])
				mm.set_instance_custom_data(k, items[k][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = BUILDING_MATERIAL
			if part[1]:
				mmi.visibility_range_end = DETAIL_RANGE
				mmi.visibility_range_end_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if part[1] or key[1]:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
		if not key[1] and building_info(path).has("cars"):
			GarageCars.add(self, building_info(path)["cars"], items)
	_building_batches.clear()
	Occluders.add_city(self, _occ_points, _occ_index)
	_occ_points.clear()
	_occ_index.clear()


## Prostokąt miasta (XZ, w układzie generatora) - np. dla rozgrzewki shaderów.
func city_rect() -> Rect2:
	return _city_rect()


## Wysokość terenu za granicą miasta.
func edge_y(p: Vector2) -> float:
	return _edge._surface(p)


## Czy za granicą jest w tym miejscu trawa (a nie piasek plaży albo skała).
func edge_green(p: Vector2) -> bool:
	return CityGrass.is_grass(_edge._ground_color(p))


func _city_rect() -> Rect2:
	var lo: Vector2 = _center2(Vector2i(_amin, _bmin)) - Vector2(M, M) * 0.5
	var hi: Vector2 = _center2(Vector2i(_amax, _bmax)) + Vector2(M, M) * 0.5
	return Rect2(lo, hi - lo)


func _flush_batches() -> void:
	var keys: Array = _batches.keys()
	keys.sort()
	var models: Dictionary = {}  ## ścieżka -> [[siatka, transform lokalny, materiał], ...]
	var roads: Dictionary = {}   ## kwadrat -> [[siatka, miejsce]]
	var photos: Dictionary = {}  ## [za miastem, kwadrat] -> drzewa jak do CityEdge.tree_photo
	for key: String in keys:
		var parts: PackedStringArray = key.split("|")
		var path: String = parts[0]
		var backdrop: bool = parts[1] == "1"
		if not models.has(path):
			if not ResourceLoader.exists(path):
				push_warning("WorldGenerator: brak modelu %s" % path)
				models[path] = []
			else:
				var model: Node3D = (load(path) as PackedScene).instantiate()
				var list: Array = []
				for mi: MeshInstance3D in _meshes(model):
					list.append([mi.mesh, _relative(mi, model), CityDecorCatalog.material(path) if path.begins_with(CityDecorCatalog.DIR) else mi.material_override])
				model.free()
				models[path] = list
		var transforms: Array = _batches[key]
		var fade: Array = _fade_rule(path)
		if CityDecorCatalog.info(path).has("road"):
			for t: Transform3D in transforms:
				var tile := Vector2i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK))
				if not roads.has(tile):
					roads[tile] = []
				for entry: Array in models[path]:
					roads[tile].append([entry[0], t * (entry[1] as Transform3D)])
			continue
		if backdrop and not fade.is_empty() and CityDecorCatalog.info(path).get("kind", "") in ["grass", "bush", "rock", "young"]:
			fade[1] += BACKDROP_CHUNK * 0.7   # zasięg liczy się od środka kwadratu
		elif backdrop:
			fade = []
		if CityEdge.has_photo(path):
			var spot: Array = [backdrop, parts[2], parts[3]]
			if not photos.has(spot):
				photos[spot] = []
			for t: Transform3D in transforms:
				photos[spot].append(CityEdge.tree_photo(path, t, CityDecorCatalog.look(t.origin, marks)))
			fade = [path, PHOTO_FROM + (BACKDROP_CHUNK - CHUNK) * 0.7 * float(backdrop), PHOTO_MARGIN, true]
		for entry: Array in models[path]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = path.begins_with(CityDecorCatalog.DIR)
			mm.mesh = entry[0]
			mm.instance_count = transforms.size()
			for k in transforms.size():
				mm.set_instance_transform(k, (transforms[k] as Transform3D) * (entry[1] as Transform3D))
				if mm.use_custom_data:
					mm.set_instance_custom_data(k, CityDecorCatalog.look((transforms[k] as Transform3D).origin, marks))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if entry[2] != null:
				mmi.material_override = entry[2]
			if path.contains("low-detail"):
				mmi.material_override = _haze_material()  # dalekie miasto: matowe, w kolorze mgły
			if not fade.is_empty():
				mmi.visibility_range_end = fade[1]
				mmi.visibility_range_end_margin = fade[2]
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if backdrop or (not fade.is_empty() and not fade[3]):
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # za mgłą cienie są zbędne
			add_child(mmi)
	_batches.clear()
	_flush_roads(roads)
	for spot: Array in photos:
		var mmi: MultiMeshInstance3D = _edge.tree_photos(photos[spot])
		mmi.visibility_range_begin = PHOTO_FROM + (BACKDROP_CHUNK - CHUNK) * 0.7 * float(spot[0])
		mmi.visibility_range_begin_margin = PHOTO_MARGIN
		if not spot[0]:
			mmi.visibility_range_end = 300.0
			mmi.visibility_range_end_margin = 60.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
	_flush_buildings()
	_flush_merged()


## Jezdnia: kafle ośmiu wzorów z jednym materiałem to jedna siatka na kwadrat zamiast ośmiu paczek.
func _flush_roads(roads: Dictionary) -> void:
	for tile: Vector2i in roads:
		var mid := Vector3((tile.x + 0.5) * CHUNK, 0.0, (tile.y + 0.5) * CHUNK)
		var mi := MeshInstance3D.new()
		mi.name = "Jezdnia"
		mi.position = mid
		mi.mesh = RenderTuning.weld((roads[tile] as Array).map(func(p: Array) -> Array: return [p[0], (p[1] as Transform3D).translated(-mid)]),
				CityDecorCatalog.ROAD_MATERIAL, [0.18, 0.47])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi, true)


func _fade_rule(path: String) -> Array:
	var info: Dictionary = CityDecorCatalog.info(path)
	if not info.is_empty():   # dekoracje: im większe, tym dalej widoczne
		if info["kind"] == "tree":
			return [path, 300.0, 60.0, true]
		var b: Array = info["box"]
		var size: float = maxf(maxf(float(b[1]) - float(b[0]), float(b[5]) - float(b[4])), float(b[3]))
		var file: String = path.get_file()
		if info.has("road"):
			return []
		if file.begins_with("plot") or file.begins_with("brama") or file.begins_with("szlaban"):
			return [path, 260.0, 40.0, true]
		if size > 20.0:   # suwnice w porcie widać z całego miasta
			return []
		var end: float = 60.0 if size < 0.8 else (85.0 if size < 1.6 else (120.0 if size < 3.5 else (180.0 if size < 6.0 else 320.0)))
		return [path, end, end * 0.22, size >= 0.8]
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
	var info: Dictionary = building_info(path)
	if not info.is_empty():
		var f: Array = info["foot"]
		_aabb_cache[path] = AABB(Vector3(f[0], 0.0, f[2]), Vector3(f[1] - f[0], info["h"], f[3] - f[2]))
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
	parked_spots.append([on_ground(Vector3(pos.x, 0.0, pos.z)), heading])


## Kolizja budynku: prostopadłościany z BuildingCatalog (bryły, ganki, schody, kolumny).
func _building_collider(path: String, rot_basis: Basis, origin: Vector3, rot_y: float) -> void:
	for c: Array in building_info(path)["col"]:
		_box_collider(origin + rot_basis * Vector3((c[0] + c[1]) * 0.5, (c[2] + c[3]) * 0.5, (c[4] + c[5]) * 0.5),
				Vector3(c[1] - c[0], c[3] - c[2], c[5] - c[4]), rot_y)
	RoofShapes.add(_collision, path, building_info(path)["roof"], Transform3D(rot_basis, on_ground(origin)))


func _box_collider(center: Vector3, size: Vector3, rot_y: float) -> void:
	if size.x < 60.0 and size.z < 60.0:
		grass.cover_box(center, Basis(Vector3.UP, rot_y), size, Color.WHITE)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, rot_y), on_ground(center))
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
	grass.cover_box(t.origin, t.basis, size, color)
	var draped: bool = size.y <= 0.06 and t.basis.y.y > 0.999 and _uneven(t, size)
	if not draped:
		t.origin = on_ground(t.origin)
	var key := Vector3i(floori(t.origin.x / CHUNK), floori(t.origin.z / CHUNK), 1 if shadow else 0)
	var acc: _MeshAcc = _merged.get(key)
	if acc == null:
		acc = _MeshAcc.new()
		_merged[key] = acc
	if draped:
		acc.drape(t, size, color, ground_y)
	else:
		acc.box(t, size, color)


## Czy pod płaską płytą teren zmienia wysokość - wtedy nawierzchnia układa się na nim, zamiast wisieć poziomo.
func _uneven(t: Transform3D, size: Vector3) -> bool:
	if terrain == null or terrain.ramps.is_empty() or not _city_rect().has_point(Vector2(t.origin.x, t.origin.z)):
		return false
	var y: float = ground_y(t.origin)
	for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		if absf(ground_y(t * Vector3(size.x * q.x, 0, size.z * q.y)) - y) > 0.012:
			return true
	return false


## Belka między dwoma punktami (słupy, odciągi, liny).
func _beam(a: Vector3, b: Vector3, thick: float, color: Color, shadow: bool = true) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.01:
		return
	var up: Vector3 = Vector3.RIGHT if absf(d.normalized().y) > 0.99 else Vector3.UP
	_merge_box(Transform3D(Basis.looking_at(d / length, up), (a + b) * 0.5), Vector3(thick, thick, length), color, shadow)


var _merged: Dictionary = {}
var _steps_taken: Dictionary = {}  ## komórka 24 m -> [(x, z, wysunięcie domu)] - patrz _free_step
## Kolor z wierzchołków razy faktura betonu (COLOR.a wybiera beton / asfalt / gładkie).
const SOLID_MATERIAL: ShaderMaterial = preload("res://assets/models/decor/solid_material.tres")


func _flush_merged() -> void:
	var keys: Array = _merged.keys()
	keys.sort()
	for key: Vector3i in keys:
		var mesh: ArrayMesh = (_merged[key] as _MeshAcc).commit(SOLID_MATERIAL)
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

	## Nawierzchnia ułożona na terenie: wierzch płyty podzielony na kawałki do 0,75 m.
	func drape(t: Transform3D, size: Vector3, color: Color, ground: Callable) -> void:
		var nx: int = maxi(1, ceili(size.x / 0.75))
		var nz: int = maxi(1, ceili(size.z / 0.75))
		var base: int = verts.size()
		for i in nx + 1:
			for k in nz + 1:
				var p: Vector3 = t * Vector3(size.x * (float(i) / nx - 0.5), size.y * 0.5, size.z * (float(k) / nz - 0.5))
				var y: float = ground.call(p)
				var n := Vector3(float(ground.call(p - Vector3(0.3, 0, 0))) - float(ground.call(p + Vector3(0.3, 0, 0))), 0.6,
						float(ground.call(p - Vector3(0, 0, 0.3))) - float(ground.call(p + Vector3(0, 0, 0.3)))).normalized()
				verts.append(p + Vector3(0, y + 0.006, 0))
				norms.append(n)
				cols.append(color)
		for i in nx:
			for k in nz:
				var a: int = base + i * (nz + 1) + k
				var b: int = a + nz + 1
				idx.append_array([a, b, b + 1, a, b + 1, a + 1])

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


## Moduły, na których na pewno nie rośnie trawa z CityGrass.
func _cover_modules() -> void:
	for m: Vector2i in _type:
		if _type[m] in [ROAD, HQ, TARGET] and not curves.at.has(m):   # przy łukach obok chodnika rośnie trawa (CityPaths)
			grass.cover_module(m)
	for m: Vector2i in city_targets:
		grass.cover_module(m)
		grass.cover_module(city_targets[m])
	# Dom ze zlecenia na przedmieściu wychodzi tyłem poza swoje moduły - bez tego w środku rosły krzaki i drzewa.
	for house: JobHouse in [pickup_house, destination_house, second_house]:
		if house != null:
			var box: AABB = suburb._house_box(house)
			grass.cover_box(Vector3(box.get_center().x, 1.0, box.get_center().z), Basis.IDENTITY, Vector3(box.size.x + 0.7, 2.5, box.size.z + 0.7), Color.WHITE)


func _exit_tree() -> void:
	if CityRiver.current == river:
		CityRiver.current = null
