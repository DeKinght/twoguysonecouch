extends Node3D
## Ruch uliczny: dwa auta zjechały się pod kątem na skrzyżowaniu i każde czeka na drugie. Mają się rozjechać, a nie stać do końca zlecenia.
## godot --headless --path . --fixed-fps 60 res://tools/preview/traffic_jam_check.tscn

const TIME: float = 25.0       ## tyle mają na rozjechanie się [s]
const AWAY: float = 12.0       ## tak daleko od miejsca zakleszczenia = pojechało dalej [m]
const SPOTS: int = 6

var bad: int = 0


func _ready() -> void:
	var gen := WorldGenerator.new()
	gen.name = "World"
	for offer: Dictionary in JobBoard.generate(1):
		if gen.job.is_empty() and not offer["scrap"]:
			gen.job = JobCatalog.for_crew(offer, 1)
	add_child(gen)
	gen.generate(1)
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	add_child(me)
	me.set_physics_process(false)
	await _wait(1.0)
	var tm: TrafficManager = gen.find_children("*", "TrafficManager", true, false)[0]
	tm.set("_spawn_timer", INF)          # bez innych aut
	var done: int = 0
	for m: Vector2i in tm._mask:
		if done >= SPOTS:
			break
		if not tm.is_junction(m) or gen.curves.at.has(m):
			continue
		for d: int in WorldGenerator.DIRS:
			var out: Array[int] = tm.exits(m, d)
			var side: Array = WorldGenerator.DIRS.keys().filter(func(k: int) -> bool: return k != d and k != TrafficManager.opposite(d) and d in tm.exits(m, k))
			if d in out and not side.is_empty():
				await _pair(tm, me, m, d, side[done % side.size()])
				done += 1
				break
	_check("znalazło skrzyżowania (%d)" % done, done >= 3)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


## Jedno auto jedzie prosto, drugie skręca w ten sam wyjazd; oba stoją tam, gdzie ich tory się schodzą.
func _pair(tm: TrafficManager, me: Player, m: Vector2i, straight: int, turn: int) -> void:
	for car: TrafficCar in tm.cars.values().filter(func(c: TrafficCar) -> bool: return not c.parked):
		tm.despawn(car.id)
	me.global_position = tm.gen.on_ground(tm.gen._center(m)) + Vector3.UP * 25.0
	var cars: Array[TrafficCar] = []
	for k: Array in [[straight, 0.52], [turn, 0.62]]:
		var leg: Dictionary = tm.make_leg(m, k[0], straight)
		var c: TrafficCar = tm.spawn_named(NpcCars.names()[0], _at(tm, leg, k[1]), _dir(leg, k[1]))
		c.legs = [leg]
		c._plan()
		c._project()
		c.state = TrafficCar.DRIVE
		cars.append(c)
	var from: Array = cars.map(func(c: TrafficCar) -> Vector3: return c.global_position)
	var left: int = 2
	var mutual: float = 0.0
	var t: float = 0.0
	while t < TIME and left > 0:
		await _wait(0.25)
		t += 0.25
		left = 0
		for i in 2:
			left += int(is_instance_valid(cars[i]) and cars[i].global_position.distance_to(from[i]) < AWAY)
		if is_instance_valid(cars[0]) and is_instance_valid(cars[1]) and cars[0]._blocked_t > 1.0 and cars[1]._blocked_t > 1.0:
			mutual += 0.25
	_check("skrzyżowanie %s, %d i %d: rozjechały się po %.0f s (stały naprzeciw siebie %.1f s)" % [m, straight, turn, t, mutual], left == 0)


func _at(tm: TrafficManager, leg: Dictionary, part: float) -> Vector3:
	return tm.gen.on_ground(_point(leg, part)) + Vector3.UP * 0.05


func _dir(leg: Dictionary, part: float) -> Vector3:
	return (_point(leg, part + 0.05) - _point(leg, part - 0.05)).normalized()


func _point(leg: Dictionary, part: float) -> Vector3:
	var pts: PackedVector3Array = leg["pts"]
	var cum: PackedFloat32Array = leg["cum"]
	var s: float = float(leg["len"]) * part
	for k in range(1, pts.size()):
		if cum[k] >= s:
			return pts[k - 1].lerp(pts[k], (s - cum[k - 1]) / maxf(cum[k] - cum[k - 1], 0.001))
	return pts[-1]


func _wait(t: float) -> void:
	for i in int(t * 60.0):
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
