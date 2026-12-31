extends Node3D
## Klient sam w swoim domu przez kilka minut zlecenia: nie zapada się w podłogę, na starcie drzwi są zamknięte, a rzeczy, które nosi pomocny,
## nie zostają w połowie drogi. Przechodzi z pokoju do pokoju i na dwór (cecha pomocny), gracz stoi pod domem.
## godot --headless --path . --fixed-fps 60 res://tools/preview/client_house_check.tscn -- <dom np. winda> [ziarno] [cecha] [minuty] [zdjecia=<katalog>]

const SINK: float = 0.45             ## tyle [m] pod podłogą to już zapadnięcie (na schodach bywa trochę niżej)

var bad: int = 0


func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var place: String = a[0]
	var world_seed: int = int(a[1]) if a.size() > 1 else 1
	var minutes: float = float(a[3]) if a.size() > 3 else 4.0
	seed(world_seed)
	var job: Dictionary = JobCatalog.for_crew(JobBoard.get_offer(JobBoard.test_id(world_seed, place)), 1)
	job["client"] = {"variant": 2, "name": "Babcia", "look": 3, "trait": a[2] if a.size() > 2 else "pomocny"}
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items)
	var jc := JobClient.new()
	jc.name = "Client"
	jc.setup(job, gen.pickup_house, gen.destination_house)
	session.add_child(jc)
	gen.add_child(session)
	var house: JobHouse = gen.pickup_house
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = house.to_global(Vector3(-6.0, 0.5, -JobHouse.LOT_SIZE.y * 0.5 - 2.0))
	add_child(me)
	Net.players[1] = me
	var doors: Array = house.find_children("*", "Door", true, false)
	var first: Dictionary = {}
	print("drzwi na starcie: ", doors.map(func(d: Door) -> String: return "%s %s %.0f st." % [d.name, d.is_open, rad_to_deg(d.rotation.y - d._closed_rotation.y)]))
	for d: Door in doors:
		_ok(not d.is_open, "%s zamknięte na starcie" % d.name)
	var was: Dictionary = {}
	for it: Grabbable in items:
		was[it] = house.to_local(it.global_position)
	var t: float = 0.0
	var sunk: float = 0.0
	var worst: float = 0.0
	var phase: int = 0
	while t < minutes * 60.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		for d: Door in doors:
			if d.is_open and not first.has(d):
				first[d] = t
				print("%5.1f s  otwarte %s, klient %s" % [t, d.name, house.to_local(jc.ped().global_position) if jc.ped() != null else Vector3.INF])
		var ped: Pedestrian = jc.ped()
		if ped == null:
			continue
		if phase != jc._help_phase:
			phase = jc._help_phase
			print("%5.1f s  pomoc %d %s, klient %s" % [t, phase, jc._help_item.name if is_instance_valid(jc._help_item) else "-", house.to_local(ped.global_position)])
		if not ped.is_standing():
			continue
		var floor_y: float = jc._nav().closest(ped.global_position + Vector3.UP * 0.1).y
		var q := PhysicsRayQueryParameters3D.create(ped.global_position + Vector3.UP * 1.7, ped.global_position + Vector3.UP * 0.02, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		var deep: float = (hit["position"] as Vector3).y - ped.global_position.y if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.6 else 0.0
		if deep > SINK:
			if sunk == 0.0:
				print("%5.1f s  ZAPADA SIĘ %.2f m, klient %s, siatka %.2f, idzie %s" % [t, deep, house.to_local(ped.global_position), floor_y - house.global_position.y, jc._moving])
			sunk += 1.0 / 60.0
		elif sunk > 0.0:
			print("%5.1f s  wyszedł po %.1f s" % [t, sunk])
			worst = maxf(worst, sunk)
			sunk = 0.0
	worst = maxf(worst, sunk)
	_ok(worst < 0.3, "klient nie tkwi w podłodze (najdłużej %.1f s)" % worst)
	for it: Grabbable in items:
		if is_instance_valid(it) and (house.to_local(it.global_position) - (was[it] as Vector3)).length() > 0.3:
			print("ruszone %s: %s -> %s" % [it.name, was[it], house.to_local(it.global_position)])
	for d: Door in doors:
		if d.is_open:
			var box := BoxShape3D.new()
			box.size = Vector3(0.3, d.panel_size.y * 0.95, d.panel_size.z)
			var look := PhysicsShapeQueryParameters3D.new()
			look.shape = box
			look.transform = d._closed_pose() * Transform3D(Basis.IDENTITY, d.panel_offset)
			look.collision_mask = 4 | Player.PLAYERS_LAYER
			print("w przejściu %s: " % d.name, get_world_3d().direct_space_state.intersect_shape(look, 6).map(func(h: Dictionary) -> String: return "%s %s" % [h["collider"].name, house.to_local(h["collider"].global_position)]), " środek ", house.to_local(d.doorway()))
	print("otwarte na koniec: ", doors.filter(func(d: Door) -> bool: return d.is_open).map(func(d: Door) -> String: return d.name))
	print("KONIEC %s, błędów: %d" % [place, bad])
	get_tree().quit(mini(bad, 100))


func _ok(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("OK   " if ok else "ŹLE  ", what)
