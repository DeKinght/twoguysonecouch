class_name HouseNav
extends RefCounted
## Siatka nawigacji jednego domu ze zlecenia (dla klienta - JobClient, i ekipy konkurencji - RivalCrew). Własna mapa
## NavigationServer3D, pieczona w trakcie gry z kolizji domu (ściany, schody, meble stałe)
## i tego, co stoi na działce (płoty, ogródek, chodnik przed domem). Drzwi na czas pieczenia
## są "otwarte" - przejście przez nie jest na siatce, a klient sam je otwiera (JobClient).
##
## Siatka obejmuje tylko działkę i kawałek przed nią (FRONT) - klient nie ma jak wyjść dalej. Dla konkurencji
## (`street`) sięga dalej: chodnik i bliższy pas jezdni, po STREET_SIDE metrów w obie strony domu.
##
## Meble z ładunku (Grabbable) to ciała ruchome - nie ma ich w geometrii domu. Ciężkie (tych klient
## nie odsunie) dokładamy jako przeszkody rzutowane (obrys z góry, odsunięty o promień klienta)
## i siatkę pieczemy od nowa w tle (refresh_furniture), gdy któryś się przesunie - inaczej trasa
## prowadziła prosto przez kanapę czy łóżko i klient w nie wchodził.
## Wszystko w układzie domu (dom stoi obrócony do ulicy), mapa ma transformację domu.

const CELL: float = 0.1
const CELL_H: float = 0.05
## Ile metrów przed działkę (w stronę ulicy) wolno wyjść.
const FRONT: float = 3.0
## Margines z boków i z tyłu działki [m].
const SIDE: float = 0.5
const STREET_SIDE: float = 15.0
const AGENT_RADIUS: float = 0.3
const AGENT_HEIGHT: float = 1.5
const AGENT_CLIMB: float = 0.3
const MASK: int = 1 | (1 << 12)  ## świat + rzeczy w ogródkach (GardenProps.PROP_LAYER)

var house: JobHouse
var map: RID
var region: RID
var area: AABB          ## obszar siatki (układ domu)
var doors: Array[Door] = []
var navmesh: NavigationMesh
## Geometria domu (bez mebli) - z niej + obrysy mebli pieczemy kolejne wersje siatki.
var _src_static: NavigationMeshSourceGeometryData3D
var _baking: bool = false
var _furniture_sig: int = 0
## Wersja siatki: rośnie po każdym przepieczeniu z meblami (0 = jeszcze bez mebli). Klient po
## zmianie wersji liczy trasę od nowa - stara mogła prowadzić przez przesunięte łóżko.
var version: int = 0
## Meble od tylu kg w górę są przeszkodą na trasie (lżejsze klient odsuwa - Pedestrian.CLIENT_PUSH_MASS).
const FURNITURE_MASS: float = 25.0
## To samo dla tej siatki (dokładna siatka konkurencji omija też krzesła i kartony - fine_copy).
var min_mass: float = FURNITURE_MASS
## Niższe rzeczy (dywan, deska) nie przeszkadzają w chodzeniu [m].
const LOW: float = 0.15


## Piecze siatkę (synchronicznie - działka to kilkaset m², kilkadziesiąt ms). `street` - razem z ulicą przed domem.
func build(h: JobHouse, street: bool = false) -> void:
	house = h
	var side: float = STREET_SIDE if street else SIDE
	var half: Vector2 = JobHouse.LOT_SIZE * 0.5
	# Z przodu co najmniej FRONT, a przy domu cofniętym od ulicy (ogródek) - aż do chodnika.
	var front: float = maxf(FRONT, -float(house.get_meta("street_z", -half.y)) - half.y + 1.0)
	if street:  # do osi jezdni
		front = -float(house.get_meta("street_z", -half.y)) - half.y + WorldGenerator.M * 0.5
	var low: float = -4.0 if street else -1.0        # ulica pod wzgórzem bywa niżej niż dom
	area = AABB(Vector3(-half.x - side, low, -half.y - front),
			Vector3(JobHouse.LOT_SIZE.x + side * 2.0, maxf(12.0, house.roof_height + 2.0) - 1.0 - low, JobHouse.LOT_SIZE.y + front + SIDE))
	for d in house.find_children("*", "Door", true, false):
		doors.append(d as Door)

	var nm := NavigationMesh.new()
	nm.cell_size = CELL
	nm.cell_height = CELL_H
	nm.agent_radius = AGENT_RADIUS
	nm.agent_height = AGENT_HEIGHT
	nm.agent_max_climb = AGENT_CLIMB
	nm.agent_max_slope = 42.0
	nm.region_min_size = 1.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = MASK
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	var group: StringName = &"_house_nav_bake"
	nm.geometry_source_group_name = group
	nm.filter_baking_aabb = area

	# Do pieczenia: dom + wszystko ze świata, co stoi na działce i przed nią.
	var tagged: Array[Node] = [house]
	for c: Node in _colliders_on_lot():
		if not house.is_ancestor_of(c):
			tagged.append(c)
	for n in tagged:
		n.add_to_group(group)
	var solid: Array[bool] = []
	for d in doors:
		solid.append(d.panel != null and d.panel.collision_layer & 1 != 0)
		d._set_solid(false)

	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, house)

	for i in doors.size():
		if solid[i] or doors[i].is_open:
			doors[i]._set_solid(true)
	for n in tagged:
		n.remove_from_group(group)
	_src_static = src
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	navmesh = nm
	_make_map()


## Druga siatka tego samego domu (bez ponownego szukania geometrii), na której przeszkodą są rzeczy od `mass` kg.
func fine_copy(mass: float) -> HouseNav:
	var n := HouseNav.new()
	n.house = house
	n.area = area
	n.doors = doors
	n._src_static = _src_static
	n.navmesh = navmesh
	n.min_mass = mass
	n._make_map()
	return n


func _make_map() -> void:
	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, CELL)
	NavigationServer3D.map_set_cell_height(map, CELL_H)
	NavigationServer3D.map_set_up(map, Vector3.UP)
	NavigationServer3D.map_set_active(map, true)
	region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_transform(region, house.global_transform)
	NavigationServer3D.region_set_navigation_layers(region, 1)
	NavigationServer3D.region_set_navigation_mesh(region, navmesh)
	NavigationServer3D.map_force_update(map)


## Meble się poprzesuwały - piecze siatkę od nowa w tle z ich obrysami (bez zmian - nic nie robi).
## `blocks`: inne przeszkody (auta na ulicy) - pary [ustawienie w świecie, połówki pudła].
func refresh_furniture(blocks: Array = []) -> void:
	if _baking or _src_static == null or not region.is_valid():
		return
	var inv: Transform3D = house.global_transform.affine_inverse()
	var boxes: Array = blocks.duplicate()
	# Wszystko, co stoi w domu - także rzeczy klienta, które zostają (lustro, rower).
	for node: Node in house.get_tree().get_nodes_in_group("grabbables"):
		var it := node as Grabbable
		if it == null or it._destroyed or it.mass < min_mass or it.holder_count > 0 or it.carrier != null:
			continue
		if in_area(it.global_position, 0.5):
			boxes.append([it.global_transform, it.size * 0.5])
	var shapes: Array = []
	var sig: int = 17
	for box: Array in boxes:
		var t: Transform3D = inv * (box[0] as Transform3D)
		var h: Vector3 = box[1]
		var flat := PackedVector2Array()
		var y0: float = INF
		var y1: float = -INF
		for k in 8:
			var c: Vector3 = t * Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1))
			flat.append(Vector2(c.x, c.z))
			y0 = minf(y0, c.y)
			y1 = maxf(y1, c.y)
		var hull: PackedVector2Array = Geometry2D.convex_hull(flat)
		if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
			hull.remove_at(hull.size() - 1)
		if hull.size() < 3 or y1 - y0 < LOW:
			continue
		shapes.append([hull, y0, y1])
		sig = hash([sig, roundi(t.origin.x * 5.0), roundi(t.origin.z * 5.0), roundi(t.basis.get_euler().y * 10.0)])
	if sig == _furniture_sig:
		return
	_furniture_sig = sig
	var src := NavigationMeshSourceGeometryData3D.new()
	src.merge(_src_static)
	for s: Array in shapes:
		var pts := PackedVector3Array()
		for p: Vector2 in s[0]:
			pts.append(Vector3(p.x, s[1], p.y))
		src.add_projected_obstruction(pts, float(s[1]) - 0.05, float(s[2]) - float(s[1]) + 0.1, false)
	var nm: NavigationMesh = navmesh.duplicate() as NavigationMesh
	_baking = true
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _baked.bind(nm))


func _baked(nm: NavigationMesh) -> void:
	_baking = false
	if not region.is_valid():
		return
	navmesh = nm
	NavigationServer3D.region_set_navigation_mesh(region, nm)
	version += 1


## Mapa gotowa: po synchronizacji, z wielokątami regionu (wcześniej zapytania zwracają zero).
func synced() -> bool:
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var p: Vector3 = NavigationServer3D.map_get_closest_point(map, house.global_position)
	return p.distance_to(house.global_position) < 20.0


func free_rids() -> void:
	if region.is_valid():
		NavigationServer3D.free_rid(region)
	if map.is_valid():
		NavigationServer3D.free_rid(map)
	region = RID()
	map = RID()


func polygon_count() -> int:
	return navmesh.get_polygon_count() if navmesh != null else 0


## Ciała kolizyjne na działce (i przed nią) - zapytanie kształtem w świecie fizyki.
func _colliders_on_lot() -> Array[Node]:
	var out: Array[Node] = []
	var box := BoxShape3D.new()
	box.size = area.size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = house.global_transform * Transform3D(Basis.IDENTITY, area.get_center())
	q.collision_mask = MASK
	q.collide_with_areas = false
	for hit: Dictionary in house.get_world_3d().direct_space_state.intersect_shape(q, 256):
		var c := hit["collider"] as Node
		if c != null and (c is StaticBody3D or c is CSGShape3D) and not out.has(c):
			out.append(c)
	return out


# --- Zapytania (pozycje w świecie) ---------------------------------------------------------

## Najbliższy punkt na siatce.
func closest(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(map, p)


## Trasa (punkty w świecie, pierwszy = start).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(map, from, to, true)


## Długość trasy po siatce (INF, gdy się nie da dojść).
func path_length(from: Vector3, to: Vector3) -> float:
	var pts: PackedVector3Array = path(from, to)
	if pts.size() < 2:
		return INF
	if pts[pts.size() - 1].distance_to(closest(to)) > 0.6:
		return INF
	var sum: float = 0.0
	for i in pts.size() - 1:
		sum += pts[i].distance_to(pts[i + 1])
	return sum


## Odsuwa zakręty trasy od rogów (siatka prowadzi tuż przy nich): na zewnątrz zakrętu, o ile jest miejsce.
func ease_corners(pts: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = pts.duplicate()
	for i in range(1, pts.size() - 1):
		var a := Vector2(pts[i - 1].x - pts[i].x, pts[i - 1].z - pts[i].z)
		var b := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z)
		if a.length() < 0.05 or b.length() < 0.05:
			continue
		var turn: Vector2 = -(a.normalized() + b.normalized())
		if turn.length() < 0.12:
			continue  # prawie prosto
		var away: Vector2 = turn.normalized()
		for k: float in [0.26, 0.16, 0.08]:
			var p: Vector3 = pts[i] + Vector3(away.x, 0.0, away.y) * k
			var q: Vector3 = closest(p)
			if Vector2(q.x - p.x, q.z - p.z).length() < 0.04 and absf(q.y - p.y) < 0.3:
				out[i] = q
				break
	return out


## Losowy punkt na siatce (użyj `inside`, żeby wybrać punkt w domu - strefa dostawy).
func random_point(inside: bool = false) -> Vector3:
	var zone: AABB = house.zone_bounds()
	for attempt in 20:
		var p: Vector3 = NavigationServer3D.region_get_random_point(region, 1, false)
		if not inside or zone.size == Vector3.ZERO:
			return p
		if zone.grow(-0.2).has_point(house.to_local(p) + Vector3(0, 0.3, 0)):
			return p
	# Wnętrze to mały kawałek działki (mikroapartament, budka na złomowisku): losujemy w nim samym, zamiast wyjść na podwórko.
	for attempt in 30:
		var p: Vector3 = closest(house.to_global(zone.position + zone.size * Vector3(randf(), randf(), randf())))
		if zone.grow(-0.2).has_point(house.to_local(p) + Vector3(0, 0.3, 0)):
			return p
	return NavigationServer3D.region_get_random_point(region, 1, false)


## Czy punkt (świat) leży w domu (strefa dostawy).
func is_inside(p: Vector3) -> bool:
	var zone: AABB = house.zone_bounds()
	return zone.size != Vector3.ZERO and zone.grow(0.3).has_point(house.to_local(p) + Vector3(0, 0.3, 0))


## Czy punkt (świat) jest w dozwolonym obszarze (działka + kawałek przed nią).
func in_area(p: Vector3, margin: float = 0.0) -> bool:
	var l: Vector3 = house.to_local(p)
	return l.x > area.position.x - margin and l.x < area.end.x + margin \
			and l.z > area.position.z - margin and l.z < area.end.z + margin
