class_name CitySlopes
extends RefCounted
## Skarpy między ulicami na różnych wysokościach i zieleńce odcięte przez łuki.

const M: float = WorldGenerator.M
const FRONT: float = 2.6           ## front domu na tarasie tyle od krawędzi ulicy
const FOUNDATION: Color = Color(0.6, 0.58, 0.55)

var gen: WorldGenerator
var rng := RandomNumberGenerator.new()


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 17 + 313


func build_module(m: Vector2i) -> void:
	var c: Vector3 = gen._center(m)
	if gen.terrain.terrace.has(m) and _terrace_house(m):
		return
	if gen._type[m] == WorldGenerator.CORNER and _curve_house(m):
		return
	for k in 5:
		var p: Vector3 = c + Vector3(rng.randf_range(-3.6, 3.6), 0, rng.randf_range(-3.6, 3.6))
		if _free(m, p, 1.5):
			gen.decor.keep_clear(p, 1.2)
			if rng.randf() < 0.45:
				gen.decor.tree(p, 0.7, 1.0)
			else:
				gen.decor.bush(p)


## Dom na tarasie przy podjeździe: betonowy fundament i schodki do drzwi.
func _terrace_house(m: Vector2i) -> bool:
	var d: int = gen.terrain.terrace_front[m]
	var to_road := Vector3(WorldGenerator.DIRS[d].x, 0, WorldGenerator.DIRS[d].y)
	var along := Vector3(-to_road.z, 0, to_road.x)
	var district: int = gen._district_of(m)
	var street: String = gen._street_key(m, d)
	# Na rogu dom odsuwa się też od bocznej ulicy.
	var wide: float = M - 0.5
	var shift: float = 0.0
	for side: float in [-1.0, 1.0]:
		if gen._road_mask.has(m + Vector2i(roundi(along.x * side), roundi(along.z * side))):
			wide -= FRONT - 0.5
			shift -= side * (FRONT - 0.5) * 0.5
	var pick: Array = gen._pick_model(district, Vector2(wide, M - FRONT), gen._recent.get(street, []))
	if pick.is_empty():
		return false
	gen._remember(street, pick[0], pick[1])
	var size: Vector3 = gen._model_aabb(pick[0]).size
	var place: Vector3 = gen._center(m) + to_road * (M * 0.5 - FRONT - size.z * 0.5) + along * shift
	var rot: float = atan2(-to_road.x, -to_road.z)
	var floor_y: float = gen.terrain.terrace[m]
	# Fundament sięga poniżej najniższego gruntu przy ścianach; dom stoi na nim, nie na ziemi pod swoim środkiem.
	var low: float = floor_y
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			low = minf(low, gen.ground_y(place + along * size.x * sx + to_road * size.z * sz))
	var lift: float = floor_y - gen.ground_y(place)
	var deep: float = floor_y - low + 0.35
	gen._merge_box(Transform3D(Basis(Vector3.UP, rot), place + Vector3(0, lift - deep * 0.5 + 0.004, 0)), Vector3(size.x + 0.16, deep, size.z + 0.16), FOUNDATION)
	gen._box_collider(place + Vector3(0, lift - deep * 0.5, 0), Vector3(size.x + 0.16, deep, size.z + 0.16), rot)
	var pos: Vector3 = gen._put_building(pick[0], place + Vector3(0, lift, 0), rot, pick[1])
	var house := Basis(Vector3.UP, rot)
	for o: Array in gen._openings(pick[0]):
		if not o[3] is float and not o[3] is int:
			continue
		var door: Vector3 = pos + house * Vector3(o[0], 0.0, o[3])
		door.y = 0.0
		_steps(door, to_road, minf(float(o[1]) + 0.5, 3.0), floor_y)
	return true


## Dom w zieleńcu przy łuku: tylko taki, którego rogi są za chodnikiem łuku.
func _curve_house(m: Vector2i) -> bool:
	var district: int = gen._district_of(m)
	for d: int in WorldGenerator.DIRS:
		if not gen._road_mask.has(m + WorldGenerator.DIRS[d]):
			continue
		var to_road := Vector3(WorldGenerator.DIRS[d].x, 0, WorldGenerator.DIRS[d].y)
		var along := Vector3(-to_road.z, 0, to_road.x)
		var street: String = gen._street_key(m, d)
		for lot: Vector2 in [Vector2(8.0, 7.0), Vector2(7.4, 5.6), Vector2(6.4, 5.4)]:
			for side: float in [0.0, 1.0, -1.0]:
				var c: Vector3 = gen._center(m) + along * side * (M - lot.x) * 0.5 - to_road * ((M - lot.y) * 0.5 - 0.1)
				var clear: bool = true
				for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0.0, 0.5)]:
					var p: Vector3 = c + along * lot.x * q.x + to_road * lot.y * q.y
					clear = clear and gen.curves.distance(Vector2(p.x, p.z)) > 5.6 and _off_road(m, p)
				if not clear:
					continue
				var pick: Array = gen._pick_model(district, lot, gen._recent.get(street, []))
				if pick.is_empty():
					continue
				gen._remember(street, pick[0], pick[1])
				gen._put_building(pick[0], c, atan2(-to_road.x, -to_road.z), pick[1])
				return true
	return false


## Czy punkt modułu jest dalej od zwykłej ulicy niż pas chodnika.
func _off_road(m: Vector2i, p: Vector3) -> bool:
	var rel := Vector2(p.x, p.z) - gen._center2(m)
	for d: int in WorldGenerator.DIRS:
		var r: Vector2i = m + WorldGenerator.DIRS[d]
		if gen._road_mask.has(r) and not gen.curves.at.has(r) and rel.dot(Vector2(WorldGenerator.DIRS[d])) > M * 0.5 - WorldGenerator.SHOP_WALK - 0.1:
			return false
	return true


## Schodki od progu (na wysokości `top`) w stronę ulicy, aż do poziomu gruntu.
func _steps(door: Vector3, out: Vector3, width: float, top: float) -> void:
	for k in 7:
		var at: Vector3 = door + out * (0.18 + k * 0.30)
		var y: float = top - k * 0.17
		var ground: float = gen.ground_y(at)
		if y <= ground + 0.02:
			return
		var h: float = y - ground + 0.3
		var t := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at + Vector3(0, y - ground - h * 0.5, 0))
		gen._merge_box(t, Vector3(width, h, 0.36 if k > 0 else 0.44), FOUNDATION)
		gen._box_collider(t.origin, Vector3(width, h, 0.36), t.basis.get_euler().y)


## Czy rzecz o promieniu `r` nie wchodzi na jezdnię, chodnik ani łuk.
func _free(m: Vector2i, p: Vector3, r: float) -> bool:
	var rel := Vector2(p.x, p.z) - gen._center2(m)
	for d: int in WorldGenerator.DIRS:
		if gen._road_mask.has(m + WorldGenerator.DIRS[d]) and rel.dot(Vector2(WorldGenerator.DIRS[d])) > M * 0.5 - WorldGenerator.SHOP_WALK - r:
			return false
	return gen.curves.distance(Vector2(p.x, p.z)) > 4.7 + r and gen.decor.is_clear(p, r)
