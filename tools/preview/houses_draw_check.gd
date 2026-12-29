extends Node3D
## Ile kosztuje obraz przy każdym domu ze zlecenia (z meblami, bez miasta): od frontu i ze środka, w spoczynku i z ruszającą się rzeczą.
## godot --path . --windowed --resolution 640x360 --audio-driver Dummy res://tools/preview/houses_draw_check.tscn -- [katalog=<na zdjęcia>] [kto|winni] [pelne] [domy...]   (kto = które lampy i czyje cienie się odświeżają, winni = co budzi lampy)


func _ready() -> void:
	TestCompany.open()
	var hq: SceneState = (load("res://scenes/levels/hq.tscn") as PackedScene).get_state()
	var env := WorldEnvironment.new()
	for i in hq.get_node_count():
		if hq.get_node_name(i) == &"WorldEnvironment":
			env.environment = hq.get_node_property_value(i, 0)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)
	$DynamicResolution.free()
	add_child(LampGate.new())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var out: String = ""
	var who: bool = false
	var blame: bool = false
	var which: Array = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("katalog="):
			out = a.trim_prefix("katalog=")
		elif a == "winni":
			blame = true
		elif a == "kto":
			who = true
		elif a != "pelne":
			which.append(a)
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 200.0
	add_child(cam)
	cam.make_current()
	for path: String in JobBoard.house_paths() + (["res://scenes/casino/kasyno.tscn"] if "kasyno" in which else []):
		var id: String = path.get_file().get_basename()
		if not which.is_empty() and not id in which:
			continue
		var house := (load(path) as PackedScene).instantiate() as JobHouse
		if not house.layout_nodes().is_empty():
			house.use_layout(0)
		add_child(house)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var items: Array = []
		for s: ItemSlot in JobHouse.slots_in(house.layout) if house.layout != null else []:
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			items.append(it)
		house.spawn_items({"id": "pomiar", "items": items})
		var box: AABB = house.room_bounds()
		cam.look_at_from_position(Vector3(5, 1.7, -14), Vector3(0, 3, 0))
		for k in 75:
			await get_tree().physics_frame
		var lamps: int = house.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled).size()
		if out != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(id + ".png"))
		if blame:
			for k in 90:
				await get_tree().physics_frame
			cam.look_at_from_position(Vector3(5, 1.7, -11), Vector3(0, 3, 0))
			print("%-18s %s" % [id, await _blame(house, sun)])
			house.free()
			await get_tree().process_frame
			continue
		if "pelne" in OS.get_cmdline_user_args():      # do porównania: meble znów rzucają cień pełnym modelem
			for one: Node in house.get_node("Items").find_children("Cien", "MeshInstance3D", true, false):
				(one.get_parent() as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				one.free()
		var front: String = await _cost()
		cam.look_at_from_position(box.get_center() * Vector3(1, 0, 1) + Vector3(0, box.position.y + 1.7, 0), Vector3(box.end.x, box.position.y + 1.4, box.end.z))
		var inside: String = await _cost()
		if out != "":
			get_viewport().get_texture().get_image().save_png(out.path_join(id + "_srodek.png"))
		print("%-18s lamp %2d rzeczy %2d | front %s | srodek %s" % [id, lamps, items.size(), front, inside])
		if who:
			await _who(house)
		house.free()
		await get_tree().process_frame
	get_tree().quit()


## Średnio na klatkę: rysowania widoku i cieni, trójkąty, czas rysowania na procesorze, najgorsza klatka cieni.
func _cost() -> String:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for k in 5:
		await RenderingServer.frame_post_draw
	var sum: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	for k in 15:
		await RenderingServer.frame_post_draw
		var shade: int = RenderingServer.viewport_get_render_info(vp, 1, 2)
		sum[0] += RenderingServer.viewport_get_render_info(vp, 0, 2) / 15.0
		sum[1] += shade / 15.0
		sum[2] += (RenderingServer.viewport_get_render_info(vp, 0, 1) + RenderingServer.viewport_get_render_info(vp, 1, 1)) / 15000.0
		sum[3] += RenderingServer.viewport_get_measured_render_time_cpu(vp) / 15.0
		sum[4] = maxf(sum[4], shade)
	return "widok %4d cienie %4d (naj %4d) %5dk tr. CPU %4.1f ms" % [sum[0], sum[1], sum[4], sum[2], sum[3]]


## Siatki, które same jedne każą lampom rysować cienie co klatkę: cień zostaje włączony tylko jednej naraz.
func _blame(house: JobHouse, sun: Light3D) -> String:
	var vp: RID = get_viewport().get_viewport_rid()
	var on: Array = house.find_children("*", "GeometryInstance3D", true, false).filter(func(g: GeometryInstance3D) -> bool:
			return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.is_visible_in_tree())
	var modes: Array = on.map(func(g: GeometryInstance3D) -> int: return g.cast_shadow)
	sun.shadow_enabled = false
	for g: GeometryInstance3D in on:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bad: PackedStringArray = []
	# coś budzi lampy, choć żaden cień się nie rusza? Jedna nieruchoma bryła i po kolei wyłączane części domu.
	if on.size() > 0:
		on[0].cast_shadow = modes[0]
		var parts: Array = [house] + house.get_children() + get_children().filter(func(n: Node) -> bool: return n is LampGate)
		for deco: Node in house.find_children("Wystroj", "", true, false):
			parts.append_array(deco.get_children())
		if await _steady() > 0:
			for part: Node in parts:
				var was: Node.ProcessMode = part.process_mode
				part.process_mode = Node.PROCESS_MODE_DISABLED
				if await _steady() == 0:
					bad.append("\n     lampy cichna bez: %s" % part.name)
				part.process_mode = was
				if part is Node3D and part != house and part != on[0] and (part as Node3D).visible:
					(part as Node3D).visible = false
					if await _steady() == 0:
						bad.append("\n     lampy cichna po ukryciu: %s" % part.name)
					(part as Node3D).visible = true
		on[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in on.size():
		if not is_instance_valid(on[i]):
			continue
		on[i].cast_shadow = modes[i]
		for k in 3:
			await RenderingServer.frame_post_draw
		var least: int = 1 << 30
		for k in 2:
			await RenderingServer.frame_post_draw
			least = mini(least, RenderingServer.viewport_get_render_info(vp, 1, 2))
		if least > 0:
			bad.append("\n     %4d rys. %s [%x]" % [least, String(house.get_path_to(on[i])).right(90), on[i].layers])
		if is_instance_valid(on[i]):
			on[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun.shadow_enabled = true
	return "siatek z cieniem %d, budzi lampy %d%s" % [on.size(), bad.size(), "".join(bad)]


func _steady() -> int:
	var least: int = 1 << 30
	for k in 9:
		await RenderingServer.frame_post_draw
		if k > 4:
			least = mini(least, RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), 1, 2))
	return least


## Które lampy rysują cienie w każdej klatce i co się w ich zasięgu rusza (siatki rzucające cień, które zmieniły miejsce albo mają kości).
func _who(house: JobHouse) -> void:
	var vp: RID = get_viewport().get_viewport_rid()
	var lamps: Array = house.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled and l.is_visible_in_tree())
	var casters: Array = house.find_children("*", "GeometryInstance3D", true, false).filter(func(g: GeometryInstance3D) -> bool:
			return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.is_visible_in_tree())
	var before: Array = casters.map(func(g: GeometryInstance3D) -> Transform3D: return g.global_transform)
	var moved: Dictionary = {}
	for k in 30:
		await get_tree().process_frame
		for i in casters.size():
			if is_instance_valid(casters[i]) and (casters[i] as GeometryInstance3D).global_transform != before[i]:
				before[i] = casters[i].global_transform
				moved[i] = int(moved.get(i, 0)) + 1
	for i in casters.size():
		if casters[i] is MeshInstance3D and (casters[i] as MeshInstance3D).skin != null or casters[i] is GPUParticles3D or casters[i] is CPUParticles3D:
			moved[i] = int(moved.get(i, 0)) + 1000
	for l: Light3D in lamps:
		l.shadow_enabled = false
	for l: Light3D in lamps:
		l.shadow_enabled = true
		for k in 3:
			await RenderingServer.frame_post_draw
		var sum := Vector2.ZERO
		for k in 10:
			await RenderingServer.frame_post_draw
			sum += Vector2(RenderingServer.viewport_get_render_info(vp, 1, 2), RenderingServer.viewport_get_render_info(vp, 1, 1) / 1000.0) / 10.0
		l.shadow_enabled = false
		print("   %-26s %4d rys. %5dk tr. (ze sloncem)  zasieg %.1f  postacie %s auta %s" % [l.name, sum.x, sum.y, l.get("omni_range") if l is OmniLight3D else 0.0,
				l.light_cull_mask & LampGate.LAYER != 0, l.light_cull_mask & LampGate.CAR_LAYER != 0])
	var rows: Dictionary = {}
	for i: int in moved:
		if is_instance_valid(casters[i]):
			var key: String = "%s [warstwa %x]" % [String(house.get_path_to(casters[i])).left(70), casters[i].layers]
			rows[key] = moved[i]
	var n: int = 0
	for key: String in rows:
		if not "[warstwa 400]" in key and n < 14:
			n += 1
			print("     rusza sie: %s  %d" % [key, rows[key]])
	# co jest najcięższe: trójkąty siatek, które rzucają cień (każda lampa rysuje je do sześciu razy)
	var heavy: Array = []
	for g: Variant in casters:
		if is_instance_valid(g) and g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			var m: Mesh = (g as MeshInstance3D).mesh
			var tris: int = 0
			var lods: int = 0
			for k in m.get_surface_count():
				var d: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), k)
				tris += int(d.get("index_count", d["vertex_count"])) / 3
				lods += (d.get("lods", []) as Array).size()
			heavy.append([tris, lods, m.get_surface_count(), String(house.get_path_to(g)).right(75), g.layers])
	heavy.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("     siatek z cieniem %d, trojkatow %d" % [heavy.size(), heavy.reduce(func(a: int, h: Array) -> int: return a + h[0], 0)])
	for h: Array in heavy.slice(0, 16):
		print("     ciezkie: %6d tr. lod %d pow. %d  %s [%x]" % h)
