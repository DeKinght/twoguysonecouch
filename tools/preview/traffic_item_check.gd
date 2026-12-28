extends "res://tools/preview/traffic_jam_check.gd"
## Mebel zostawiony na jezdni: kierowca staje i omija go (albo zawraca), zamiast pchać go przed maską przez pół ulicy.
## godot --headless --path . --fixed-fps 60 res://tools/preview/traffic_item_check.tscn

const THINGS: Array = [["krzesło 6 kg", 6.0, Vector3(0.45, 0.9, 0.45)], ["szafka 40 kg", 40.0, Vector3(0.8, 0.9, 0.45)],
	["kanapa 55 kg", 55.0, Vector3(1.9, 0.8, 0.85)], ["lodówka 90 kg", 90.0, Vector3(0.7, 1.8, 0.7)], ["trampolina", 0.0, Vector3.ZERO]]
const AHEAD: float = 24.0
const PATIENCE: float = 50.0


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
	tm.set("_spawn_timer", INF)
	for m: Vector2i in tm._mask:
		if tm.is_junction(m) or gen.curves.at.has(m):
			continue
		for d: int in WorldGenerator.DIRS:
			if d in tm.exits(m, d):
				for row: Array in THINGS:
					await _drive_up(tm, me, m, d, row)
				print("KONIEC, błędów: ", bad)
				get_tree().quit(mini(bad, 1))
				return


func _drive_up(tm: TrafficManager, me: Player, m: Vector2i, d: int, row: Array) -> void:
	for id: int in tm.cars.keys():
		tm.despawn(id)
	me.global_position = tm.gen.on_ground(tm.gen._center(m)) + Vector3(6, 1.2, 0)
	var leg: Dictionary = tm.make_leg(m, d, d)
	var way: Vector3 = _dir(leg, 0.1)
	var at: Vector3 = tm.gen.on_ground(_point(leg, 0.75) + way * AHEAD)
	var thing: Node3D
	if float(row[1]) > 0.0:
		var it := Grabbable.new()
		it.size = row[2]
		it.mass = row[1]
		it.value = 300.0
		it.rotation.y = 0.4
		it.position = at + Vector3.UP * ((row[2] as Vector3).y * 0.5 + 0.03)
		thing = it
	else:
		var prop := GearProp.new()
		prop.kind = "trampolina"
		prop.position = at
		thing = prop
	add_child(thing)
	var car: TrafficCar = tm.spawn_named(NpcCars.names()[0], _at(tm, leg, 0.05), way)
	car.legs = [leg]
	car._plan()
	car._project()
	car.state = TrafficCar.DRIVE
	car.linear_velocity = way * 9.0
	var t: float = 0.0
	var near: bool = false
	var gone: bool = false
	while t < PATIENCE and not gone:
		await _wait(0.25)
		t += 0.25
		var far: float = car.global_position.distance_to(at) if is_instance_valid(car) else INF
		near = near or far < 14.0
		gone = near and far > 18.0
	_check("%s na jezdni: auto pojechało dalej po %.0f s, rzecz przesunięta o %.2f m" % [row[0], t, thing.global_position.distance_to(at + Vector3.UP * (row[2] as Vector3).y * 0.5)],
			gone and thing.global_position.distance_to(at + Vector3.UP * (row[2] as Vector3).y * 0.5) < 0.6)
	thing.queue_free()
	await _wait(0.1)
