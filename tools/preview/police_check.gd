extends Node3D
## Nie Pytaj, Co W Środku: radiowozy patrzą na bus z towarem, za zasłoną i na postoju nie, pełny pasek = mandat.
## godot --headless --path . --fixed-fps 60 res://tools/preview/police_check.tscn

var bad: int = 0


func _ready() -> void:
	seed(5)
	var job: Dictionary = {}
	var world_seed: int = 0
	while job.is_empty() and world_seed < 400:
		world_seed += 1
		for offer: Dictionary in JobBoard.generate(world_seed):
			if offer["contraband"]:
				job = JobCatalog.for_crew(offer, 1)
	_check("zlecenie trafia na tablicę (ziarno %d)" % world_seed, not job.is_empty())
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = gen.pickup_house.global_position + Vector3.UP * 2
	cam.make_current()
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items)
	var watch := PoliceWatch.new()
	watch.name = "Police"
	session.add_child(watch)
	gen.add_child(session)
	var traffic: TrafficManager = gen.get_node("Traffic")
	for i in 60 * 40:
		await get_tree().physics_frame
		if traffic._police_count() >= PoliceWatch.PATROLS:
			break
	_check("radiowozów w ruchu: %d" % traffic._police_count(), traffic._police_count() >= PoliceWatch.PATROLS)

	# Dalej na pustym placu wysoko nad miastem: radiowóz, bus i ściana.
	watch.set_physics_process(false)
	traffic.set_physics_process(false)
	var cop: TrafficCar = null
	for id: int in traffic.cars.keys():
		var car: TrafficCar = traffic.cars[id]
		if cop == null and NpcCars.is_police(car.model_scene):
			cop = car
		else:
			traffic.cars.erase(id)
			car.queue_free()
	cop.process_mode = Node.PROCESS_MODE_DISABLED
	cop.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	var van: Van = load("res://scenes/vehicles/van.tscn").instantiate()
	add_child(van)
	van.set_physics_process(false)
	van.freeze = true
	var yard := Vector3(0, 200, 0)
	van.global_position = yard
	cop.global_position = yard + Vector3(0, 0, 14)
	var cargo: Grabbable = items[0]
	cargo.freeze = true
	await _frames(3)
	van.freeze = false
	van.gravity_scale = 0.0
	var speed := Vector3(0, 0, -6)
	var hold := func(v: Vector3, in_van: bool) -> float:
		van.global_position = yard
		van.global_basis = Basis.IDENTITY
		van.linear_velocity = v
		cargo.global_position = van.global_transform * Vector3(0, 1.4, -0.8) if in_van else yard + Vector3(30, 0, 0)
		return watch._stare(traffic)
	_check("pusty bus nikogo nie obchodzi", hold.call(speed, false) == 0.0)
	var slow: float = hold.call(speed, true)
	_check("bus z towarem: patrzą (%.2f)" % slow, slow > 0.0)
	var fast: float = hold.call(speed * 3.0, true)
	_check("pędzący: dwa razy mocniej (%.2f)" % fast, is_equal_approx(fast, slow * 2.0))
	_check("bus stoi: nie patrzą", hold.call(Vector3.ZERO, true) == 0.0)
	cop.global_position = yard + Vector3(0, 0, PoliceWatch.SIGHT + 3.0)
	_check("za daleko: nie widzą", hold.call(speed, true) == 0.0)
	cop.global_position = yard + Vector3(0, 0, 14)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 8, 0.4)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = yard + Vector3(0, 0, 8)
	await _frames(3)
	_check("za ścianą: nie widzą", hold.call(speed, true) == 0.0)
	wall.free()
	await _frames(3)

	var before: int = JobCatalog.compute_result(job, session.stats(), 0, 100.0)["total_pay"]
	var t: float = 0.0
	while watch.fines == 0 and t < 30.0:
		hold.call(speed, true)
		watch._physics_process(PoliceWatch.TICK)
		t += PoliceWatch.TICK
		if absf(t - 3.0) < 0.01:
			print("   pasek: ", watch.notice())
	_check("kontrola po %.1f s, mandat %d zł" % [t, watch.fined], watch.fines == 1 and watch.fined > 0)
	var after: Dictionary = JobCatalog.compute_result(job, session.stats(), 0, 100.0)
	_check("mandat schodzi z wypłaty", before - int(after["total_pay"]) == watch.fined)
	hold.call(speed, true)
	watch._physics_process(PoliceWatch.TICK)
	_check("po kontroli chwila spokoju", watch.suspicion == 0.0)
	var events: Array = ReviewWriter._events({"job": job, "result": after, "events": session.events, "time_left": 100.0})
	_check("trafia do opinii", "police_fines" in events)
	watch._calm = 0.0
	watch.suspicion = 0.6
	hold.call(Vector3.ZERO, true)
	watch._physics_process(PoliceWatch.TICK)
	_check("na postoju pasek spada", watch.suspicion < 0.6)
	print("BŁĘDY: %d" % bad if bad > 0 else "WSZYSTKO OK")
	get_tree().quit(bad)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + text)
	bad += 0 if ok else 1
