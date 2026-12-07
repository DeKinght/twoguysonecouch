class_name HouseNav
extends RefCounted
## Siatka nawigacji jednego domu ze zlecenia (dla klienta - JobClient). Własna mapa
## NavigationServer3D, pieczona w trakcie gry z kolizji domu (ściany, schody, meble stałe)
## i tego, co stoi na działce (płoty, ogródek, chodnik przed domem). Drzwi na czas pieczenia
## są "otwarte" - przejście przez nie jest na siatce, a klient sam je otwiera (JobClient).
##
## Siatka obejmuje tylko działkę i kawałek przed nią (FRONT) - klient nie ma jak wyjść dalej.
## Wszystko w układzie domu (dom stoi obrócony do ulicy), mapa ma transformację domu.

const CELL: float = 0.1
const CELL_H: float = 0.05
## Ile metrów przed działkę (w stronę ulicy) wolno wyjść.
const FRONT: float = 3.0
## Margines z boków i z tyłu działki [m].
const SIDE: float = 0.5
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


## Piecze siatkę (synchronicznie - działka to kilkaset m², kilkadziesiąt ms).
func build(h: JobHouse) -> void:
	house = h
	var half: Vector2 = JobHouse.LOT_SIZE * 0.5
	area = AABB(Vector3(-half.x - SIDE, -1.0, -half.y - FRONT),
			Vector3(JobHouse.LOT_SIZE.x + SIDE * 2.0, 12.0, JobHouse.LOT_SIZE.y + FRONT + SIDE))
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
		if solid[i] and not doors[i].is_open:
			doors[i]._set_solid(true)
	for n in tagged:
		n.remove_from_group(group)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)

	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, CELL)
	NavigationServer3D.map_set_cell_height(map, CELL_H)
	NavigationServer3D.map_set_up(map, Vector3.UP)
	NavigationServer3D.map_set_active(map, true)
	region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_transform(region, house.global_transform)
	NavigationServer3D.region_set_navigation_layers(region, 1)
	NavigationServer3D.region_set_navigation_mesh(region, nm)
	navmesh = nm
	NavigationServer3D.map_force_update(map)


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


## Losowy punkt na siatce (użyj `inside`, żeby wybrać punkt w domu - strefa dostawy).
func random_point(inside: bool = false) -> Vector3:
	var zone: AABB = house.zone_bounds()
	for attempt in 20:
		var p: Vector3 = NavigationServer3D.region_get_random_point(region, 1, false)
		if not inside or zone.size == Vector3.ZERO:
			return p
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
