class_name LampGate
extends Node
## Lampa z cieniem rysuje całą swoją okolicę od nowa (sześć stron), gdy w jej zasięgu rusza się coś, co rzuca cień - a żywa
## postać rusza się zawsze, choćby tylko oddychała. Jeden gracz w Siedzibie odświeżał tak co klatkę 10 z 12 lamp, a w domu ze
## zlecenia (domownik też oddycha) wszystkie, choć widać cień najwyżej od dwóch najbliższych.
##
## Dlatego siatki postaci, aut i rzeczy w rękach same cienia nie rzucają (świecą na nie wszystkie lampy, jak na meble), a cień
## daje ich niewidoczna kopia na osobnej warstwie (split). Lampa widzi tę warstwę tylko wtedy, gdy naprawdę oświetla kogoś z
## bliska i nic jej nie zasłania. Słońce widzi kopie zawsze.

const LAYER: int = 1 << 10            ## cienie postaci i rzeczy w ich rękach
const CAR_LAYER: int = 1 << 11        ## cienie aut
const CAR_SMALL_LAYER: int = 1 << 15  ## cienie drobiazgów aut i ładunku: słońce ich nie rysuje (jak RenderTuning.INTERIOR_LAYER)
const CAR_LAYERS: int = CAR_LAYER | CAR_SMALL_LAYER
const SHADE: String = "CienRuchomy"
const TOP: int = 2                    ## tyle najjaśniejszych lamp daje cień jednej postaci albo autu (na niskiej jakości jedna)
const LEAST: float = 0.04             ## słabsze światło (energia przy postaci) nie daje widocznego cienia
const SHARE: float = 0.3              ## ani takie, które ginie w świetle najjaśniejszej lampy
const KEEP: float = 1.3               ## o tyle jaśniejsza musi być lampa, która przejmuje cień po innej
const ROOM_LAYER: int = 1 << 2        ## pokoje Siedziby (tylko bryły cieni): ta warstwa i cztery następne
const ROOM_LAYERS: int = 0b11111 << 2
const DARK_ROOMS: int = 0b11110 << 2  ## bez hali: tam słońce nie zagląda
const CARS: String = "gated_cars"
const HELD: String = "gated_held"     ## rzeczy w rękach
const BOX: StringName = &"gate_box"   ## bryła auta albo rzeczy w jej układzie
const AROUND: float = 0.4             ## o tyle od bryły lampa już ją "widzi" [m]
const LAMPS: String = "gated_lamps"
const BODIES: String = "gated_bodies"
const ROUND: int = 8                  ## tyle kroków fizyki trwa obejście wszystkich lamp
const REACH: float = 1.5              ## zapas zasięgu: postać dojdzie tu przed następnym sprawdzeniem [m]
const SIDE: float = 0.9               ## punkty po bokach postaci - lampa ma ją zobaczyć, zanim wyjdzie zza rogu [m]
const HOLD: int = 500                 ## tak długo lampa jeszcze pamięta postać [ms]
const STALE: int = 1500               ## starszych pomiarów jasności nie bierzemy pod uwagę [ms]
const SIDES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0.5), Vector2(1, 0.5)]
const HEIGHTS: Array[float] = [1.0, 1.75, 0.15]

const WALLS: int = 1 << 20            ## warstwa fizyki: ściany i stropy tylko dla tych promieni, nic innego ich nie dotyka
const WALL: float = 0.04              ## mniejsze trójkąty (listwy, śruby) nic nie zasłaniają, a wydłużały wczytywanie [podwójne m2]

const NEAR: float = 6.0               ## z tak bliska cień postaci jest zawsze: widać go też zza rogu [m]
const STOREY: float = 2.4             ## chyba że to inne piętro: przez strop nic zza rogu nie wystaje [m]
const FAR: float = 15.0               ## a z takiej odległości już go nie widać [m]
const BIG: float = 8.0                ## tyle najdalej od swojego środka sięga auto albo niesiona rzecz [m]
const STILL: float = 0.03             ## kto przesunął się o mniej, ten stoi [m]
const AGAIN: int = 1500               ## a co tyle i tak sprawdzamy go od nowa [ms]
const WATCH: int = 250                ## co tyle sprawdzamy, czy kamera widzi postać [ms]

var _next: int = 0
var _watch: Dictionary = {}           ## id postaci -> [czy kamera może widzieć jej cień, kiedy sprawdzone]
var _ray := PhysicsRayQueryParameters3D.new()


## Postać `body` (stopy w jej początku).
static func mark(body: Node3D) -> void:
	body.add_to_group(BODIES)
	split(body, LAYER)


## Siatki pod `root` przestają rzucać cień, a robią to za nie ich niewidoczne kopie na warstwie `layer`. Kopia jest dzieckiem
## siatki, więc rusza się i znika razem z nią.
static func split(root: Node3D, layer: int) -> void:
	if RenderTuning.no_picture():
		return
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			mi.layers = layer
		elif mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and mi.mesh != null:
			var shade := MeshInstance3D.new()
			shade.name = SHADE
			shade.mesh = mi.mesh
			shade.skin = mi.skin
			shade.material_override = mi.material_override
			for i in mi.get_surface_override_material_count():
				shade.set_surface_override_material(i, mi.get_surface_override_material(i))
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.layers = layer
			shade.visibility_range_end = mi.visibility_range_end
			mi.add_child(shade)
			var bones: Node = mi.get_node_or_null(mi.skeleton) if mi.skin != null else null
			shade.skeleton = shade.get_path_to(bones) if bones != null else NodePath()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Auto. Wołać, gdy ma już wszystkie części.
static func mark_car(car: Node3D) -> void:
	var box := AABB()
	var to_car: Transform3D = car.global_transform.affine_inverse()
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		var one: AABB = to_car * mi.global_transform * mi.get_aabb()
		box = one if box.size == Vector3.ZERO else box.merge(one)
	split(car, CAR_LAYER)
	for shade: MeshInstance3D in car.find_children(SHADE + "*", "MeshInstance3D", true, false):
		if (shade.get_parent() as MeshInstance3D).layers == RenderTuning.INTERIOR_LAYER:
			shade.layers = CAR_SMALL_LAYER
	car.set_meta(BOX, box)
	car.add_to_group(CARS)


## Pokoje Siedziby dla cieni od lamp: lampa nie rysuje rzeczy z pokoju, do którego nie zagląda (look_around). Pierwsza jest
## hala: przez bramę wpada do niej słońce, więc jej rzeczy rzucają cień także od słońca.
const ROOMS: Array[AABB] = [
	AABB(Vector3(0.4, -1.0, 4.68), Vector3(9.0, 11.0, 9.4)),
	AABB(Vector3(5.1, 4.35, 4.68), Vector3(4.3, 4.65, 9.4)),    # piętro
	AABB(Vector3(2.95, -1.0, 14.08), Vector3(5.9, 7.0, 6.0)),   # biuro
	AABB(Vector3(9.4, -1.0, 5.48), Vector3(4.2, 8.0, 6.9)),     # magazyn i sklep
	AABB(Vector3(9.25, -1.0, 12.38), Vector3(4.35, 8.0, 4.5)),  # łazienka i pokój
]
const SHADE_BIG: float = 3.0   ## [m] większe bryły (ściany, stropy, schody) należą do budynku, a nie do pokoju


## Pokój, w którym leży punkt (warstwa cieni), albo 1.
static func room_at(at: Vector3) -> int:
	for i in range(ROOMS.size() - 1, -1, -1):
		if ROOMS[i].has_point(at):
			return ROOM_LAYER << i
	return 1


static func room_layer(mi: MeshInstance3D, box: AABB) -> int:
	if box.get_longest_axis_size() > SHADE_BIG or String(mi.name).contains("_sciana_") or "strop" in mi.name or "Dach_" in mi.name:
		return 1
	return room_at(box.get_center())


## Ściany pod `root` jako zasłony: dokładnie te bryły, z których lampy liczą cień. Zwykłe kolizje są grubsze (barierki, szyby,
## meble) i zasłaniałyby postać, na którą lampa naprawdę świeci. Bez zasłon lampa zawsze widzi postać.
static func add_walls(root: Node3D, meshes: Array[MeshInstance3D]) -> void:
	if meshes.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "ZaslonyLamp"
	body.collision_layer = WALLS
	body.collision_mask = 0
	root.add_child(body)
	var walls := PackedVector3Array()
	for mi: MeshInstance3D in meshes:
		var faces: PackedVector3Array = body.global_transform.affine_inverse() * mi.global_transform * mi.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length_squared() > WALL * WALL:
				walls.append(faces[i])
				walls.append(faces[i + 1])
				walls.append(faces[i + 2])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(walls)
	var at := CollisionShape3D.new()
	at.shape = shape
	body.add_child(at)


var _to_look: Array = []              ## [lampa, pokój, jego warstwa]


func _ready() -> void:
	_ray.collision_mask = WALLS


## Nieruchome lampy pod `lamps`: każda pomija cienie rzeczy z pokojów (ROOMS), do których nie dochodzi jej światło. Drzwi nie
## są zasłoną, więc liczą się jak otwarte.
func look_around(lamps: Node) -> void:
	for lamp: Node in lamps.get_children() if lamps != null else []:
		if lamp is Light3D and (lamp as Light3D).shadow_enabled:
			for i in ROOMS.size():
				_to_look.append([lamp, ROOMS[i], ROOM_LAYER << i])


const LOOK_STEP: float = 0.7          ## co tyle sprawdzamy pokój [m]
const LOOK_LEAST: float = 0.01        ## oświetla mniejszą część pokoju = nie zagląda
func _lights_room(lamp: Light3D, room: AABB) -> bool:
	var from: Vector3 = lamp.global_position
	var reach: float = _reach(lamp) - REACH
	var space: PhysicsDirectSpaceState3D = lamp.get_world_3d().direct_space_state
	var n := Vector3i((room.size / LOOK_STEP).ceil())
	var least: int = ceili(n.x * n.y * n.z * LOOK_LEAST)
	for x in n.x:
		for y in n.y:
			for z in n.z:
				_ray.to = room.position + room.size * (Vector3(x, y, z) + Vector3.ONE * 0.5) / Vector3(n)
				if from.distance_squared_to(_ray.to) > reach * reach:
					continue
				_ray.from = from.move_toward(_ray.to, 0.5)
				if space.intersect_ray(_ray).is_empty():
					least -= 1
					if least <= 0:
						return true
	return false


func _physics_process(_delta: float) -> void:
	if not _to_look.is_empty():
		var look: Array = _to_look.pop_back()
		if is_instance_valid(look[0]) and not _lights_room(look[0], look[1]):
			(look[0] as Light3D).shadow_caster_mask &= ~int(look[2])
			(look[0] as Light3D).light_cull_mask &= ~int(look[2])   # inaczej rzecz ruszona w tamtym pokoju i tak by ją budziła
	var lamps: Array[Node] = get_tree().get_nodes_in_group(LAMPS)
	if lamps.is_empty():
		return
	var bodies: Array[Node] = get_tree().get_nodes_in_group(BODIES)
	var cars: Array[Node] = get_tree().get_nodes_in_group(CARS)
	var held: Array[Node] = get_tree().get_nodes_in_group(HELD)
	if _lit.size() > 200 or _saw.size() > 200:
		_lit.clear()
		_saw.clear()
		_watch.clear()   # postacie z miasta pojawiają się i znikają
	for k in ceili(float(lamps.size()) / ROUND):
		_next = (_next + 1) % lamps.size()
		_check(lamps[_next] as Light3D, bodies, cars, held)


func _check(lamp: Light3D, bodies: Array[Node], cars: Array[Node], held: Array[Node]) -> void:
	if not lamp.is_visible_in_tree():
		return
	var body: bool = false
	var car: bool = false
	var at: Vector3 = lamp.global_position
	var cam: Camera3D = Couch.eye(at)
	var far: float = _reach(lamp) + BIG + 1.0
	if cam == null or cam.global_position.distance_squared_to(at) < (FAR + far) * (FAR + far):     # inaczej nikogo przy niej nie widać (_watched)
		far *= far
		for b: Node3D in bodies:
			if at.distance_squared_to(b.global_position) < far:        # najpierw to, co nic nie kosztuje: w mieście jest sto postaci i aut
				body = _watched(b) and _shades(lamp, b, false) or body
		for b: Node3D in held:
			if at.distance_squared_to(b.global_position) < far:
				body = _watched(b) and _shades(lamp, b, true) or body
		for b: Node3D in cars:
			if at.distance_squared_to(b.global_position) < far:
				car = _watched(b) and _shades(lamp, b, true) or car
	var mask: int = _gated(lamp, lamp.light_cull_mask, LAYER, &"seen", body)
	mask = _gated(lamp, mask, CAR_LAYERS, &"seen_car", car)
	if mask != lamp.light_cull_mask:
		lamp.light_cull_mask = mask


## Maska lampy z warstwami `layers` albo bez nich; `key` pamięta, kiedy ostatnio były potrzebne.
func _gated(lamp: Light3D, mask: int, layers: int, key: StringName, seen: bool) -> int:
	var now: int = Time.get_ticks_msec()
	if seen:
		lamp.set_meta(key, now)
	return mask | layers if now - int(lamp.get_meta(key, -HOLD)) < HOLD else mask & ~layers


## Czy kamera może widzieć cień postaci, auta albo niesionej rzeczy: jest blisko albo nie dzielą ich ściany. Domownicy oddychają też wtedy, gdy gracz stoi na
## ulicy, i odświeżali tak lampy w całym domu (willa: 7 mln trójkątów na klatkę).
func _watched(body: Node3D) -> bool:
	var eyes: Array[Camera3D] = Couch.eyes()
	for i in eyes.size():
		if _watched_by(eyes[i], body, i):
			return true
	return eyes.is_empty()


func _watched_by(cam: Camera3D, body: Node3D, who: int) -> bool:
	var from: Vector3 = cam.global_position
	var at: Vector3 = body.global_position + Vector3.UP
	var d: float = from.distance_to(at)
	if d > FAR:
		return false
	if d < NEAR and absf(at.y - from.y) < STOREY:
		return true
	var id: Variant = body.get_instance_id() if who == 0 else -body.get_instance_id()
	var now: int = Time.get_ticks_msec()
	if _watch.has(id) and now - int(_watch[id][1]) < WATCH:
		return _watch[id][0]
	var seen: bool = false
	var side: Vector3 = Vector3(at.z - from.z, 0.0, from.x - at.x).normalized() * SIDE
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO, side, -side, Vector3.UP * 0.7, Vector3.DOWN * 0.8]:
		_ray.from = from
		_ray.to = at + off
		if space.intersect_ray(_ray).is_empty():
			seen = true
			break
	_watch[id] = [seen, now]
	return seen


var _lit: Dictionary = {}   ## id postaci albo auta -> {id lampy: [jasność, kiedy sprawdzona, czy daje cień]}


## Czy lampa ma rysować cień `body` (box = auto albo rzecz: liczy się cała bryła).
func _shades(lamp: Light3D, body: Node3D, box: bool) -> bool:
	var id: int = body.get_instance_id()
	var key: int = lamp.get_instance_id()
	var near: Vector3 = body.global_position + Vector3.UP
	var far: float = _reach(lamp) + (BIG if box else 1.0)
	if near.distance_squared_to(lamp.global_position) > far * far:
		if _lit.has(id):
			(_lit[id] as Dictionary).erase(key)
		return false
	if box:
		var edge: AABB = body.get_meta(BOX)
		near = body.global_transform * (body.global_transform.affine_inverse() * lamp.global_position).clamp(edge.position, edge.end)
	var glow: float = _glow(lamp, near)
	if glow < LEAST or not _sees(body, lamp, box):
		if _lit.has(id):
			(_lit[id] as Dictionary).erase(key)
		return false
	var row: Dictionary = _lit.get_or_add(id, {})
	var now: int = Time.get_ticks_msec()
	var had: bool = row.has(key) and row[key][2]
	var better: int = 0
	var best: float = glow
	for other: int in row.keys():
		if now - int(row[other][1]) > STALE:
			row.erase(other)
		elif other != key:
			best = maxf(best, row[other][0])
			if float(row[other][0]) > glow * (KEEP if had else 1.0):
				better += 1
	var on: bool = better < (TOP if Settings.quality_level() > 1 else 1) and glow > best * SHARE / (KEEP if had else 1.0)
	row[key] = [glow, now, on]
	return on


var _saw: Dictionary = {}             ## id postaci albo auta -> {id lampy: [ułożenie, czy ją widzi, do kiedy to ważne]}


## Krupier, ktoś na stołku i zaparkowane auto stoją, a ściany się nie ruszają: tych samych promieni nie trzeba liczyć w kółko.
func _sees(body: Node3D, lamp: Light3D, box: bool) -> bool:
	if not body.is_visible_in_tree():
		return false
	var row: Dictionary = _saw.get_or_add(body.get_instance_id(), {})
	var key: int = lamp.get_instance_id()
	var at: Transform3D = body.global_transform
	var now: int = Time.get_ticks_msec()
	var had: Array = row.get(key, [])
	if not had.is_empty() and now < int(had[2]) and at.origin.distance_squared_to((had[0] as Transform3D).origin) < STILL * STILL \
			and (not box or at.basis.is_equal_approx((had[0] as Transform3D).basis)):
		return had[1]
	var seen: bool = sees_box(body, lamp) if box else sees(body, lamp)
	row[key] = [at, seen, now + randi_range(AGAIN, AGAIN * 2)]
	return seen


## Ile światła lampy dochodzi do punktu, gdy nic go nie zasłania.
func _glow(lamp: Light3D, at: Vector3) -> float:
	var way: Vector3 = at - lamp.global_position
	var d: float = maxf(way.length(), 0.3)
	var spot := lamp as SpotLight3D
	if spot != null and d > 1.0 and rad_to_deg((-spot.global_basis.z).angle_to(way)) > spot.spot_angle + rad_to_deg(atan(1.2 / d)):
		return 0.0
	var fade: float = 1.0 - pow(d / (spot.spot_range if spot != null else (lamp as OmniLight3D).omni_range), 4.0)
	if fade <= 0.0:
		return 0.0
	return lamp.light_energy * fade * fade * pow(d, -(spot.spot_attenuation if spot != null else (lamp as OmniLight3D).omni_attenuation))


func _reach(lamp: Light3D) -> float:
	return ((lamp as OmniLight3D).omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range) + REACH


## Czy lampa może oświetlać auto albo rzecz w rękach: promienie do rogów bryły i środków jej boków.
func sees_box(body: Node3D, lamp: Light3D) -> bool:
	var from: Vector3 = lamp.global_position
	var reach: float = _reach(lamp)
	if from.distance_squared_to(body.global_position) > (reach + 8.0) * (reach + 8.0):
		return false
	var box: AABB = body.get_meta(BOX)
	var at: Transform3D = body.global_transform
	var near: Vector3 = at * (at.affine_inverse() * from).clamp(box.position, box.end)
	if near.distance_squared_to(from) > reach * reach or not body.is_visible_in_tree():
		return false
	var space: PhysicsDirectSpaceState3D = lamp.get_world_3d().direct_space_state
	box = box.grow(AROUND)
	for h: float in [0.9, 0.3]:
		for side: Vector2 in SIDES:
			_ray.to = at * (box.position + box.size * Vector3(side.x, h, side.y))
			_ray.from = from.move_toward(_ray.to, 0.5)
			if space.intersect_ray(_ray).is_empty():
				return true
	return false


## Czy lampa może oświetlać postać.
func sees(body: Node3D, lamp: Light3D) -> bool:
	var at: Vector3 = body.global_position
	var from: Vector3 = lamp.global_position
	var reach: float = _reach(lamp)
	if from.distance_squared_to(at.move_toward(at + Vector3.UP * 1.8, clampf(from.y - at.y, 0.0, 1.8))) > reach * reach or not body.is_visible_in_tree():
		return false
	if body.has_method(&"is_down") and body.is_down():
		return true   # leżąca postać bywa daleko od swojego środka
	var side: Vector3 = Vector3(at.z - from.z, 0.0, from.x - at.x).normalized() * SIDE
	var space: PhysicsDirectSpaceState3D = lamp.get_world_3d().direct_space_state
	for h: float in HEIGHTS:
		for off: Vector3 in [Vector3.ZERO, side, -side]:
			_ray.to = at + off + Vector3.UP * h
			_ray.from = from.move_toward(_ray.to, 0.5)   # klosz i uchwyt lampy to nie zasłona
			if space.intersect_ray(_ray).is_empty():
				return true
	return false
