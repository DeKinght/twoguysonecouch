extends Node3D
## Czy postacie na mapie zlecenia stoją na podłodze, a nie w niej, w ścianie albo w meblu: przechodnie, klient i sąsiedzi z klatki.
## godot --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/preview/people_check.tscn -- <dom> [ziarno] [katalog na zdjęcia, wtedy bez --headless]

const SECONDS: float = 60.0
const SINK: float = 0.12

var bad: int = 0


func _ready() -> void:
	TestCompany.open()
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var world_seed: int = int(a[1]) if a.size() > 1 else 1
	seed(world_seed)
	var job: Dictionary = JobCatalog.for_crew(JobBoard.get_offer(JobBoard.test_id(world_seed, a[0])), 1)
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
	for i in 30:
		await get_tree().physics_frame
	if a.size() > 2:
		await _photos(house, a[2])
	var mgr: PedestrianManager = gen.find_children("*", "PedestrianManager", true, false)[0]
	for at: JobHouse in [gen.pickup_house, gen.destination_house]:
		for n: NosyNeighbour in at.find_children("*", "NosyNeighbour", true, false):
			await _neighbour(n)
	var seen: Dictionary = {}
	var wrong: Dictionary = {}
	for step in int(SECONDS * 6.0):
		for i in 10:
			await get_tree().physics_frame
		for id: int in mgr.peds:
			var p: Pedestrian = mgr.peds[id]
			if not p.is_standing() or p.is_seated():
				continue
			seen[id] = true
			var why: String = _misplaced(p)
			if why == "":
				continue
			wrong[id] = int(wrong.get(id, 0)) + 1
			if wrong[id] == 3:                       # pół sekundy z rzędu albo w sumie
				print("   pieszy %d %s: %s, w układzie domu %s" % [id, "(klient)" if p.persistent else "", why, house.to_local(p.global_position)])
	var stuck: int = wrong.values().filter(func(n: int) -> bool: return n >= 3).size()
	_ok(stuck == 0, "przechodnie i klient: %d postaci, źle stoi %d" % [seen.size(), stuck])
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(mini(bad, 100))


func _misplaced(p: Pedestrian) -> String:
	var y: float = p.global_position.y
	var hit: Dictionary = _ray(p.global_position + Vector3.UP * 1.0, p.global_position + Vector3.DOWN * 1.5)
	if hit.is_empty():
		return "nie ma pod nim podłogi"
	var gap: float = y - (hit["position"] as Vector3).y
	if gap < -SINK or gap > SINK * 2.0:
		return "stopy %.2f m od podłogi (%s)" % [gap, hit["collider"].name]
	var at := PhysicsPointQueryParameters3D.new()
	at.position = p.global_position + Vector3.UP * 0.9
	at.collision_mask = 1
	var solid: Array = get_world_3d().direct_space_state.intersect_point(at, 1)
	return "" if solid.is_empty() else "tkwi w %s" % solid[0]["collider"].get_path()


func _neighbour(n: NosyNeighbour) -> void:
	n._k = 1.0
	n.open = 99.0
	n._pose()
	for i in 20:
		await get_tree().process_frame
	var sk: Skeleton3D = n._guest.find_children("*", "Skeleton3D", true, false)[0]
	var low: float = INF
	var high: float = -INF
	for b in sk.get_bone_count():
		var y: float = n.to_local(sk.to_global(sk.get_bone_global_pose(b).origin)).y
		low = minf(low, y)
		high = maxf(high, y)
	var hit: Dictionary = _ray(n.to_global(Vector3(0, 1.0, 0.7)), n.to_global(Vector3(0, -1.0, 0.7)))
	var step: float = n.to_local(hit["position"]).y if not hit.is_empty() else INF
	_ok(absf(step) < 0.05 and low > -0.03 and low < 0.12, "%s (%s): podłoga klatki %.2f, najniższa kość %.2f, czubek %.2f" % [n.name, n._guest.who, step, low, high])
	n.open = 0.0


func _photos(house: JobHouse, out: String) -> void:
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.fov = 65.0
	add_child(cam)
	cam.make_current()
	for n: NosyNeighbour in house.find_children("*", "NosyNeighbour", true, false):
		n.open = 99.0
		cam.global_position = n.to_global(Vector3(0.35, 1.45, 1.75))
		cam.look_at(n.to_global(Vector3(0.05, 0.85, -0.3)))
		for i in 60:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("%s.png" % n.name))
		n.open = 0.0
	cam.queue_free()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _ok(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("OK   " if ok else "ŹLE  ", what)
