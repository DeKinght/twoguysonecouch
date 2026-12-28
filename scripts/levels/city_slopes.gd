class_name CitySlopes
extends RefCounted
## Skarpy między ulicami na różnych wysokościach i zieleńce odcięte przez łuki.

const M: float = WorldGenerator.M
const FRONT: float = 2.7           ## front domu na tarasie tyle od krawędzi ulicy
const FRONT_MIN: float = 2.2       ## najmniej na podest i schodki
const BACK_GAP: float = 0.16       ## za domem na tarasie do granicy modułu (gzyms cokołu wystaje 0,15): z tyłu stoi drugi dom
const CURVE_CLEAR: float = 5.5     ## dom tyle od osi ulicy na łuku (jezdnia i chodnik)
const FOUNDATION: Color = Color(0.64, 0.6, 0.54, 0.9)   ## a = 0.9: układany kamień (shaders/solid.gdshader)
const CAP: Color = Color(0.74, 0.71, 0.65)
const PATH: Color = Color(0.7, 0.67, 0.6, 0.9)
const IRON: Color = Color(0.13, 0.13, 0.15, 0.25)

var gen: WorldGenerator
var rng := RandomNumberGenerator.new()


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 17 + 313


func build_module(m: Vector2i) -> void:
	var c: Vector3 = gen._center(m)
	var lot: int = _terrace_house(m) if gen.terrain.terrace.has(m) else NO_MODEL
	if lot == BUILT or (lot == NO_MODEL and gen._type[m] == WorldGenerator.CORNER and _curve_house(m)):
		return
	for k in 5:
		var p: Vector3 = c + Vector3(rng.randf_range(-3.6, 3.6), 0, rng.randf_range(-3.6, 3.6))
		if _free(m, p, 1.5):
			gen.decor.keep_clear(p, 1.2)
			if rng.randf() < 0.45:
				gen.decor.tree(p, 0.7, 1.0)
			else:
				gen.decor.bush(p)


enum { BUILT, NO_MODEL, NO_ROOM }


## Dom na tarasie przy podjeździe: betonowy fundament i schodki do drzwi. NO_ROOM = za blisko łuku albo ulicy z tyłu, zostaje zieleń (bez kolejnego
## losowania domu - reszta miasta się nie przestawia).
func _terrace_house(m: Vector2i) -> int:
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
		return NO_MODEL
	gen._remember(street, pick[0], pick[1])
	var size: Vector3 = gen._model_aabb(pick[0]).size
	# Najgłębsze domy (6,3 - 6,45 m z okapem) nie mieszczą się za FRONT: podchodzą kawałek do ulicy, zamiast wchodzić w dom za nimi.
	var behind: bool = gen._road_mask.has(m - WorldGenerator.DIRS[d])   # ulica także z tyłu
	var front: float = minf(FRONT, M - (WorldGenerator.SHOP_WALK if behind else BACK_GAP) - size.z)
	if front < FRONT_MIN:
		return NO_ROOM
	var place: Vector3 = gen._center(m) + to_road * (M * 0.5 - front - size.z * 0.5) + along * shift
	var aside: float = _off_curve(place, along, to_road, size, (wide - size.x) * 0.5)
	if is_nan(aside):
		return NO_ROOM
	place += along * aside
	var rot: float = atan2(-to_road.x, -to_road.z)
	var floor_y: float = gen.terrain.terrace[m]
	# Próg nigdy niżej niż chodnik przed drzwiami - na stromej ulicy ziemia wchodziłaby do środka.
	var doors: Array = gen._openings(pick[0]).filter(func(o: Array) -> bool: return o[3] is float or o[3] is int)
	for o: Array in doors:
		var at: Vector3 = place + Basis(Vector3.UP, rot) * Vector3(o[0], 0.0, 0.0) + to_road * (size.z * 0.5 + 1.2)
		floor_y = maxf(floor_y, gen.ground_y(at) + 0.16)
	# Fundament sięga poniżej najniższego gruntu przy ścianach; dom stoi na nim, nie na ziemi pod swoim środkiem.
	var low: float = floor_y
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			low = minf(low, gen.ground_y(place + along * size.x * sx + to_road * size.z * sz))
	var lift: float = floor_y - gen.ground_y(place)
	var deep: float = floor_y - low + 0.35
	gen._merge_box(Transform3D(Basis(Vector3.UP, rot), place + Vector3(0, lift - deep * 0.5 + 0.004, 0)), Vector3(size.x + 0.16, deep, size.z + 0.16), FOUNDATION)
	gen._merge_box(Transform3D(Basis(Vector3.UP, rot), place + Vector3(0, lift - 0.05, 0)), Vector3(size.x + 0.3, 0.12, size.z + 0.3), CAP)   # gzyms cokołu
	gen._box_collider(place + Vector3(0, lift - deep * 0.5, 0), Vector3(size.x + 0.16, deep, size.z + 0.16), rot)
	var pos: Vector3 = gen._put_building(pick[0], place + Vector3(0, lift, 0), rot, pick[1])
	var house := Basis(Vector3.UP, rot)
	for o: Array in doors:
		var door: Vector3 = pos + house * Vector3(o[0], 0.0, o[3])
		door.y = 0.0
		_steps(door, to_road, minf(float(o[1]) + 0.5, 3.0), floor_y, (place - door).dot(to_road) + size.z * 0.5 + 0.08)
	return BUILT


## O ile przesunąć dom w bok (najwyżej o `slack`), żeby żaden róg nie stał na chodniku pobliskiego łuku; NAN = nie ma gdzie.
func _off_curve(place: Vector3, along: Vector3, to_road: Vector3, size: Vector3, slack: float) -> float:
	var step: float = 0.0
	while step <= maxf(slack, 0.0) + 0.001:
		for x: float in [step, -step]:
			var clear: bool = true
			for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(0.0, 0.5)]:
				var p: Vector3 = place + along * (x + size.x * q.x) + to_road * size.z * q.y
				clear = clear and gen.curves.distance(Vector2(p.x, p.z)) >= CURVE_CLEAR
			if clear:
				return x
		step += 0.1
	return NAN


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


## Wejście: kamienny podest, schodki z murkami i poręczą, potem ścieżka z płyt do chodnika.
## `front` = jak daleko przed drzwiami kończy się fundament domu.
func _steps(door: Vector3, out: Vector3, width: float, top: float, front: float) -> void:
	const RISE: float = 0.165
	const RUN: float = 0.29
	var land: float = 0.55
	for k in 5:   # czoło podestu ani stopnia nie może wypaść równo z czołem fundamentu, bo oba mrugają
		if absf(land + k * RUN - front) < 0.015:
			land += 0.03
			break
	var yaw: float = atan2(out.x, out.z)
	var side := Vector3(-out.z, 0, out.x)
	var basis := Basis(Vector3.UP, yaw)
	var block := func(s: float, u: float, y: float, size: Vector3, color: Color, solid: bool) -> void:
		var at: Vector3 = door + out * s + side * u
		at.y = y - gen.ground_y(at) - size.y * 0.5       # y = wierzch, bezwzględnie
		gen._merge_box(Transform3D(basis, at), size, color)
		if solid:
			gen._box_collider(at, size, yaw)
	var end: float = land
	var count: int = 0
	while count < 8 and top - count * RISE > gen.ground_y(door + out * (end + RUN * 0.5)) + 0.05:
		count += 1
		end += RUN
	var low: float = gen.ground_y(door + out * end)
	block.call(land * 0.5 - 0.05, 0.0, top + 0.004, Vector3(width + 0.3, maxf(top - minf(low, gen.ground_y(door)) + 0.4, 0.3), land + 0.1), CAP, true)
	for k in range(1, count):
		var y: float = top - k * RISE
		block.call(land + (k - 0.5) * RUN, 0.0, y, Vector3(width, y - low + 0.4, RUN + 0.02), CAP, true)
	if count >= 3:
		for sd: float in [-1.0, 1.0]:
			var u: float = sd * (width * 0.5 + 0.12)
			for k in range(1, count):   # murek schodzi razem ze stopniami
				var y: float = top - (k - 1) * RISE + 0.05
				block.call(land + (k - 0.5) * RUN, u, y, Vector3(0.2, y - low + 0.4, RUN + 0.02), FOUNDATION, false)
			var a: Vector3 = door + out * (land * 0.35) + side * u
			var b: Vector3 = door + out * (end - RUN) + side * u
			var ya: float = top + 0.92
			var yb: float = top - (count - 1) * RISE + 0.95
			for t: float in [0.0, 0.5, 1.0]:
				var p: Vector3 = a.lerp(b, t)
				var y: float = lerpf(ya, yb, t)
				p.y = y - 0.46 - gen.ground_y(p)
				gen._merge_box(Transform3D(basis, p), Vector3(0.045, 0.92, 0.045), IRON)
			var mid: Vector3 = (a + b) * 0.5
			var rail := Vector3(b.x - a.x, yb - ya, b.z - a.z)
			mid.y = (ya + yb) * 0.5 - gen.ground_y(mid)
			gen._merge_box(Transform3D(Basis.looking_at(rail.normalized(), Vector3.UP), mid), Vector3(0.06, 0.05, rail.length() + 0.1), IRON)
	# Ścieżka układa się na terenie aż do chodnika.
	var road: float = end
	while road < 6.0 and not gen._road_mask.has(gen._module_at(door + out * (road + WorldGenerator.SHOP_WALK))):
		road += 0.25
	if road - end > 0.2:
		gen._merge_box(Transform3D(basis, door + out * (end + road) * 0.5 + Vector3(0, 0.022, 0)), Vector3(minf(width, 1.5), 0.04, road - end), PATH, false)   # niżej niż obrzeże chodnika (0,05)
	for sd: float in [-1.0, 1.0]:   # krzaki po bokach wejścia
		var p: Vector3 = door + out * 0.7 + side * sd * (width * 0.5 + 0.95)
		if gen.decor.is_clear(p, 0.5):
			gen.decor.keep_clear(p, 0.5)
			gen.decor.put(CityDecor.BUSHES[rng.randi_range(0, CityDecor.BUSHES.size() - 1)], p, rng.randf() * TAU, rng.randf_range(0.5, 0.7))


## Czy rzecz o promieniu `r` nie wchodzi na jezdnię, chodnik ani łuk.
func _free(m: Vector2i, p: Vector3, r: float) -> bool:
	var rel := Vector2(p.x, p.z) - gen._center2(m)
	for d: int in WorldGenerator.DIRS:
		if gen._road_mask.has(m + WorldGenerator.DIRS[d]) and rel.dot(Vector2(WorldGenerator.DIRS[d])) > M * 0.5 - WorldGenerator.SHOP_WALK - r:
			return false
	return gen.curves.distance(Vector2(p.x, p.z)) > 4.7 + r and gen.decor.is_clear(p, r)
