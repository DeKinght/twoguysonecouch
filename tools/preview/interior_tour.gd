extends Node3D
## Wycieczka po wnętrzach domów ze zleceń: z miejsc pod lampami widok w dwie strony, z meblami klienta.
## xvfb-run godot --path . --fixed-fps 60 --windowed --resolution 640x400 res://tools/preview/interior_tour.tscn -- <katalog> <dom> [dom...]
## Wynik: <dom>_<nr>.png, a na wyjściu wymiary, lampy i liczba miejsc na rzeczy.

func _ready() -> void:
	TestCompany.open()
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var hq: SceneState = (load("res://scenes/levels/hq.tscn") as PackedScene).get_state()
	var env := WorldEnvironment.new()
	for i in hq.get_node_count():
		if hq.get_node_name(i) == &"WorldEnvironment":
			env.environment = hq.get_node_property_value(i, 0)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.apply_mood(self)
	if has_node("DynamicResolution"):
		$DynamicResolution.free()
	var cam := Camera3D.new()
	cam.fov = 82.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	for which: String in args:
		var house := (load("res://scenes/houses/%s.tscn" % which) as PackedScene).instantiate() as JobHouse
		house.use_layout(0)
		add_child(house)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var items: Array = []
		for s: ItemSlot in JobHouse.slots_in(house.layout):
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			items.append(it)
		house.spawn_items({"items": items})
		var lights: Array = house.find_children("*", "OmniLight3D", true, false).filter(func(l: OmniLight3D) -> bool: return l.name != "Glow" and l.global_position.length() < 20.0)
		RenderingServer.render_loop_enabled = false      # rzeczy osiadają bez rysowania; wymaga --fixed-fps 60
		for i in 20:
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		var spots: Array = []
		for l: OmniLight3D in lights:
			var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(l.global_position - Vector3.UP * 0.3, l.global_position - Vector3.UP * 6.0, 1))
			if down.is_empty():
				continue
			var p: Vector3 = down["position"] + Vector3.UP * 1.45
			if spots.all(func(q: Vector3) -> bool: return q.distance_to(p) > 2.2):
				spots.append(p)
		print("%s: lamp %d, miejsc na rzeczy %d, widoków %d" % [which, lights.size(), items.size(), spots.size() * 2])
		var n: int = 0
		var draws: Array[int] = []
		for p: Vector3 in spots:
			# Najdłuższy wolny widok i widok w przeciwną stronę, cofnięty pod ścianę.
			var best := Vector3.FORWARD
			var far: float = 0.0
			for k in 16:
				var d := Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0))
				var len: float = _free(p, d)
				if len > far:
					far = len
					best = d
			for way: float in [1.0, -1.0]:
				var dir: Vector3 = best * way
				var back: float = minf(_free(p, -dir) - 0.35, 3.0)
				cam.global_position = p - dir * maxf(back, 0.0)
				cam.look_at(cam.global_position + dir + Vector3(0, -0.13, 0))
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [out, which, n])
				n += 1
		if not draws.is_empty():
			print("%s: rysowań najwięcej %d, średnio %d" % [which, draws.max(), draws.reduce(func(a: int, b: int) -> int: return a + b) / draws.size()])
		house.free()
		await get_tree().process_frame
	get_tree().quit()


func _free(p: Vector3, d: Vector3) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + d * 14.0, 1))
	return p.distance_to(hit["position"]) if not hit.is_empty() else 14.0
