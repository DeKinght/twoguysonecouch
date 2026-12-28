extends Node
## Chodzenie po budynku kasyna: gracz idzie naprawdę (wejściem z klawiszy) z ulicy przez drzwi do każdego miejsca przy każdej grze, na wszystkich trzech poziomach.
## Trasę podaje siatka nawigacji z kolizji budynku; błąd = brak trasy, utknięcie albo wypadnięcie przez podłogę.
## godot --headless --fixed-fps 60 --path . res://tools/preview/casino_walk_check.tscn [-- parter|piwnica|salon ...]
## „-- siatka” zapisuje siatkę chodzenia gości (CasinoDecor.NAV) i sprawdza, czy dojdą do każdego miejsca ze SPOTS. Robić po każdej zmianie wystroju.

const POINTS: Dictionary = {      # gdy na piętrze nie ma jeszcze gier: jego rogi
	"parter": [Vector3(-7.8, 0.15, -2.8), Vector3(-7.8, 0.15, 3.4), Vector3(6.4, 0.15, 3.4), Vector3(4.0, 0.15, -2.6)],
	"salon": [Vector3(7.9, 3.9, 3.6), Vector3(-7.8, 3.9, 3.4), Vector3(-7.8, 3.9, -2.8), Vector3(6.4, 3.9, -2.9)],
	"piwnica": [Vector3(7.9, -3.35, -3.0), Vector3(-7.8, -3.35, -2.8), Vector3(-7.8, -3.35, 3.4), Vector3(6.4, -3.35, 3.4)],
}
var fails: int = 0
var map: RID
var mesh: NavigationMesh


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	TestCompany.open()
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	var level: Node = get_tree().current_scene
	var house: CasinoHouse = level.house
	var p: Player = Net.get_player(1)
	for d: Node in house.find_children("*", "Door", true, false):
		if String(d.name).begins_with("Wejscie"):
			d.interact()
	for i in 120:
		await get_tree().physics_frame
	var decor: CasinoDecor = house.get_node("Wystroj")
	for g: CasinoGuest in decor.guests:            # ludzie chodzą, więc nie są częścią budynku
		if g.walks:
			g.free()
	decor.guests = decor.guests.filter(func(g: Variant) -> bool: return is_instance_valid(g))
	var want: Array = Array(OS.get_cmdline_user_args())
	if want == ["siatka"]:                         # na wadze stoją meble, więc goście ją omijają
		var block := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(CasinoScale.PLATE.x + 0.1, 1.2, CasinoScale.PLATE.y + 0.1)
		cs.shape = box
		block.add_child(cs)
		house.scale_.add_child(block)
		block.position.y = 0.7
	await get_tree().physics_frame
	await _bake(level)
	if want == ["siatka"]:
		_save_nav()
		return
	for fl: String in ["parter", "salon", "piwnica"]:
		if not want.is_empty() and not fl in want:
			continue
		var list: Array = []
		for key: String in house.games:
			if CasinoHouse.PLACES[key][1] == fl:
				var g: CasinoGame = house.games[key]
				for s in g.seats.size() if "seats" in g else 1:
					list.append(["%s/%d" % [key, s], g.to_global(g.spot(s).origin)])
		if list.is_empty():
			for q: Vector3 in POINTS[fl]:
				list.append([str(q), q])
		p.global_position = Vector3(0, 0.1, -6.5)
		p.velocity = Vector3.ZERO
		for e: Array in list:
			await _go(p, e[0], e[1])
	Input.action_release("move_forward")
	print("CHODZENIE: %d błędów" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _save_nav() -> void:
	ResourceSaver.save(mesh, CasinoDecor.NAV, ResourceSaver.FLAG_COMPRESS)
	for k in CasinoDecor.SPOTS.size():
		var to: Vector3 = CasinoDecor.SPOTS[k][0]
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, CasinoDecor.SPOTS[0][0], to, true)
		var gap: float = 99.0 if path.is_empty() else path[-1].distance_to(to)
		if gap > 0.35:
			fails += 1
			print("GOŚĆ NIE DOJDZIE do %d %s: brakuje %.2f m" % [k, to, gap])
	print("SIATKA zapisana, miejsc %d, błędów %d" % [CasinoDecor.SPOTS.size(), fails])
	get_tree().quit(1 if fails > 0 else 0)


func _bake(level: Node) -> void:
	mesh = NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.cell_size = 0.1
	mesh.cell_height = 0.05
	mesh.agent_radius = 0.4   # gracz ma 0,35
	mesh.agent_height = 1.5
	mesh.agent_max_climb = 0.3
	mesh.agent_max_slope = 44.0
	mesh.filter_baking_aabb = AABB(Vector3(-12, -4, -9), Vector3(24, 12, 15))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, src, level)
	NavigationServer3D.bake_from_source_geometry_data(mesh, src)
	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, 0.1)
	NavigationServer3D.map_set_cell_height(map, 0.05)
	NavigationServer3D.map_set_active(map, true)
	var region: RID = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, map)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	for i in 4:
		await get_tree().physics_frame
	print("siatka: %d wielokątów" % mesh.get_polygon_count())


func _go(p: Player, what: String, to: Vector3) -> void:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, p.global_position, to, true)
	var gap: float = 99.0 if path.is_empty() else Vector2(path[-1].x - to.x, path[-1].z - to.z).length()
	if path.is_empty() or gap > 0.6 or absf(path[-1].y - to.y) > 0.6:
		fails += 1
		print("BRAK TRASY  %s: do celu %s zostaje %.2f m (koniec %s)" % [what, to, gap, path[-1] if not path.is_empty() else "-"])
		return
	var frames: int = 0
	var still: int = 0
	var last: Vector3 = p.global_position
	for i in range(1, path.size()):
		while true:
			var d := Vector2(path[i].x - p.global_position.x, path[i].z - p.global_position.z)
			if d.length() < 0.16:
				break
			p.rotation.y = atan2(-d.x, -d.y)
			Input.action_press("move_forward", clampf(d.length() * 2.0, 0.35, 1.0))
			await get_tree().physics_frame
			frames += 1
			still = still + 1 if p.global_position.distance_to(last) < 0.004 else 0
			last = p.global_position
			if still > 90 or frames > 3000 or p.global_position.y < -6.0:
				fails += 1
				print("UTKNĄŁ  %s: przy %s, w drodze do %s" % [what, p.global_position, path[i]])
				for k in p.get_slide_collision_count():
					var hit: KinematicCollision3D = p.get_slide_collision(k)
					print("        dotyka %s (%s) w %s, normalna %s" % [hit.get_collider(), hit.get_collider_shape().name if hit.get_collider_shape() is Node else "-", hit.get_position(), hit.get_normal()])
				p.global_position = to + Vector3(0, 0.1, 0)
				Input.action_release("move_forward")
				return
	Input.action_release("move_forward")
	print("ok  %-14s %.1f s" % [what, frames / 60.0])
