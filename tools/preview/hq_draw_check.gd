extends "res://tools/preview/perf_check.gd"
## Ile kosztuje obraz na działce Siedziby przy trwającym zleceniu: ujęcia dookoła budynku i w hali, a dla najcięższego podział na lampy
## i części poziomu. Potrzebuje okna. "sklad" = wypisz podział, "zdjecia=<katalog>" = zapisz ujęcia.
## godot --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/preview/hq_draw_check.tscn -- <port> [zdjecia=katalog]
## ... -- <port> sklad <ujęcie> [samo]
## ... -- <port> krawedzie [zdjecia=katalog]   (koszt karty dla każdego wygładzania krawędzi; w --resolution 1920x1080)
## ... -- <port> start samo   (pierwsze sekundy w Siedzibie: które lampy rysują i co się przy nich rusza)
## ... -- <port> czas [lampy] [wszystkie]    (co się dzieje przez kilka sekund po dojściu do Siedziby, domu klienta i domu docelowego)

const VIEWS: Array = [   # [nazwa, gdzie x z, na co x z]
	["podjazd", Vector2(5, -14), Vector2(6, 8)],
	["podjazd bok", Vector2(-12, -8), Vector2(6, 8)],
	["podjazd, w strone miasta", Vector2(5, -4), Vector2(5, -40)],
	["bok", Vector2(24, 8), Vector2(6, 8)],
	["tyl", Vector2(-10, 24), Vector2(6, 10)],
	["hala", Vector2(6.3, 6.5), Vector2(6, 13)],
	["hala w strone bramy", Vector2(6.3, 12.8), Vector2(5, 0)],
	["biuro", Vector2(6, 16), Vector2(5, 19)],
]


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	seed(7)
	Net.host_game(int(args[0]) if args.size() > 0 else 24999)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	while get_tree().current_scene == null or get_tree().get_first_node_in_group("job_computer") == null or Net.get_player(1) == null:
		await get_tree().process_frame
	level = get_tree().current_scene
	if not "samo" in args:          # samo = sama Siedziba bez miasta, wczytuje się w kilkanaście sekund
		get_viewport().disable_3d = true
		var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
		pc._broadcast(0, pc.offers()[0]["id"], 1, 7)
		while level.world == null or not level.world.has_node("Job") or not get_tree().get_nodes_in_group("loading_screen").is_empty():
			await get_tree().process_frame
	get_viewport().disable_3d = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = get_viewport().get_camera_3d().far
	level.add_child(cam)
	cam.make_current()
	var me: Player = Net.get_player(1)
	if "krawedzie" in args:
		await _edges(cam, me, args)
		get_tree().quit()
		return
	if "start" in args:
		await _first(cam, me)
		get_tree().quit()
		return
	if "czas" in args:
		await _timeline(cam, me)
		get_tree().quit()
		return
	var worst: Array = []
	var most: int = 0
	for v: Array in VIEWS:
		if args.size() > 1 and args[1] in ["sklad"] and args.size() > 2 and args[2] != v[0]:
			continue          # sam podział jednego ujęcia
		_look(cam, me, v)
		await get_tree().create_timer(1.2).timeout
		var d: PackedInt64Array = await _draws()
		print("%-26s %s | %s" % [v[0], _text(d), await _times()])
		if d[1] + d[3] > most:
			most = d[1] + d[3]
			worst = v
		for a: String in args:
			if a.begins_with("zdjecia="):
				get_viewport().get_texture().get_image().save_png(a.trim_prefix("zdjecia=").path_join(String(v[0]).replace(" ", "_") + ".png"))
	if "sklad" in args:
		print("--- sklad: ", worst[0])
		_look(cam, me, worst)
		await get_tree().create_timer(1.0).timeout
		(level.get_node("DynamicResolution") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		get_viewport().scaling_3d_scale = 0.25     # liczba rysowań ta sama, a karta nie hamuje
		await _split()
	get_tree().quit()


func _look(cam: Camera3D, me: Player, v: Array) -> void:
	var from: Vector2 = v[1]
	var to: Vector2 = v[2]
	cam.look_at_from_position(Vector3(from.x, 1.7, from.y), Vector3(to.x, 2.6, to.y))
	me.global_position = Vector3(from.x, 0.3, from.y) + cam.global_basis.z * 0.8


## [obiekty, rysowania, trójkąty/1000 widoku, rysowania i trójkąty/1000 cieni]
func _draws() -> PackedInt64Array:
	var vp: RID = get_viewport().get_viewport_rid()
	for k in 2:
		await RenderingServer.frame_post_draw
	var sum := PackedInt64Array([0, 0, 0, 0, 0])
	for k in 2:
		await RenderingServer.frame_post_draw
		sum[0] += RenderingServer.viewport_get_render_info(vp, 0, 0)
		sum[1] += RenderingServer.viewport_get_render_info(vp, 0, 2)
		sum[2] += RenderingServer.viewport_get_render_info(vp, 0, 1) / 1000
		sum[3] += RenderingServer.viewport_get_render_info(vp, 1, 2)
		sum[4] += RenderingServer.viewport_get_render_info(vp, 1, 1) / 1000
	for i in 5:
		sum[i] /= 2
	return sum


func _text(d: PackedInt64Array) -> String:
	return "widok %4d rys. %5dk tr. | cienie %4d rys. %5dk tr." % [d[1], d[2], d[3], d[4]]


func _times() -> String:
	var vp: RID = get_viewport().get_viewport_rid()
	var rows: Array = [[], [], [], [], []]
	for k in 90:
		var t: int = Time.get_ticks_usec()
		await get_tree().process_frame
		rows[0].append((Time.get_ticks_usec() - t) / 1000.0)
		rows[1].append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
		rows[2].append(RenderingServer.get_frame_setup_time_cpu())
		rows[3].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		rows[4].append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	for r: Array in rows:
		r.sort()
	return "klatka %.1f ms, rysowanie CPU %.1f + %.1f, GPU %.1f, fizyka %.1f" % [rows[0][45], rows[1][45], rows[2][45], rows[3][45], rows[4][45]]


## Średnia z wielu klatek: lampy odświeżają cienie tylko wtedy, gdy coś się przy nich rusza.
func _shadow(frames: int = 24) -> Array:
	var vp: RID = get_viewport().get_viewport_rid()
	var d: float = 0.0
	var t: float = 0.0
	for k in 3:
		await RenderingServer.frame_post_draw
	for k in frames:
		await RenderingServer.frame_post_draw
		d += RenderingServer.viewport_get_render_info(vp, 1, 2)
		t += RenderingServer.viewport_get_render_info(vp, 1, 1) / 1000.0
	return [d / frames, t / frames]


func _split() -> void:
	print("cienie teraz: %d rys. %dk tr." % (await _shadow(60)))
	get_tree().paused = true
	await get_tree().create_timer(0.7).timeout
	print("cienie w pauzie: %d rys. %dk tr." % (await _shadow()))
	get_tree().paused = false
	await get_tree().create_timer(0.7).timeout
	var lamps: Array = level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled and l.is_visible_in_tree())
	for l: Light3D in lamps:
		l.shadow_enabled = false
	await get_tree().process_frame
	print("bez cieni: %d rys. %dk tr." % (await _shadow(4)))
	for l: Light3D in lamps:
		l.shadow_enabled = true
		var d: Array = await _shadow()
		l.shadow_enabled = false
		if d[0] > 3.0:
			print("  LAMPA %-34s %4d rys. %5dk tr.  zasieg %.1f  maska %x cieni %x" % [level.get_path_to(l), d[0], d[1], l.get("omni_range") if l is OmniLight3D else 0.0, l.light_cull_mask, l.shadow_caster_mask])
	for l: Light3D in lamps:
		l.shadow_enabled = true
	print("--- kto budzi lampy (cienie po zatrzymaniu czesci) ---")
	for c: Node in level.get_children():
		if c is Light3D or c is Camera3D or c.name.begins_with("Cien") or c.name.begins_with("Razem") or c is StaticBody3D:
			continue
		var was: Node.ProcessMode = c.process_mode
		var full: Array = await _shadow(10)
		c.process_mode = Node.PROCESS_MODE_DISABLED
		var d: Array = await _shadow(10)
		c.process_mode = was
		if full[0] - d[0] > 40.0:
			print("  bez %-28s %4d -> %4d rys." % [c.name, full[0], d[0]])


## Rysowania cieni co pół sekundy w każdym miejscu, potem które lampy rysują.
func _timeline(cam: Camera3D, me: Player) -> void:
	var gen: WorldGenerator = level.world
	var spots: Array = [["siedziba", Vector3(-12, 1.7, -8), Vector3(6, 2.6, 8)]]
	for h: JobHouse in level.find_children("*", "JobHouse", true, false):
		spots.append([h.scene_file_path.get_file(), h.to_global(Vector3(4, 1.7, -11)), h.to_global(Vector3(0, 2.5, 0))])
	var vp: RID = get_viewport().get_viewport_rid()
	get_viewport().scaling_3d_scale = 0.5
	for spot: Array in spots if "wszystkie" in OS.get_cmdline_user_args() else spots.slice(0, 2):
		cam.look_at_from_position(spot[1], spot[2])
		me.global_position = spot[1] + cam.global_basis.z * 0.8 - Vector3(0, 1.4, 0)
		var line: String = ""
		for half in 8:
			var end: int = Time.get_ticks_msec() + 400
			var d: float = 0.0
			var t: float = 0.0
			var n: int = 0
			while Time.get_ticks_msec() < end:
				await RenderingServer.frame_post_draw
				d += RenderingServer.viewport_get_render_info(vp, 1, 2)
				t += RenderingServer.viewport_get_render_info(vp, 1, 1) / 1e6
				n += 1
			line += " %d/%.1f(%d)" % [d / n, t / n, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))]
		print("%s widok %d rys. %.1f mln | cienie/mln(ruchome):%s | %s" % [spot[0], RenderingServer.viewport_get_render_info(vp, 0, 2), RenderingServer.viewport_get_render_info(vp, 0, 1) / 1e6, line, await _times()])
		if not "lampy" in OS.get_cmdline_user_args():
			continue
		var at: Vector3 = cam.global_position
		var lamps: Array = level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool:
				return l.shadow_enabled and l.is_visible_in_tree() and (l is DirectionalLight3D or l.global_position.distance_to(at) < 60.0))
		for l: Light3D in lamps:
			l.shadow_enabled = false
		for l: Light3D in lamps:
			l.shadow_enabled = true
			var one: Array = await _shadow(6)
			l.shadow_enabled = false
			if one[0] > 3.0:
				print("   %-60s %4d rys. %5dk tr. %.0f m" % [String(level.get_path_to(l)).right(60), one[0], one[1], l.global_position.distance_to(at)])
		for l: Light3D in lamps:
			l.shadow_enabled = true


func _first(cam: Camera3D, me: Player) -> void:
	_look(cam, me, VIEWS[1])
	var casters: Array = level.find_children("*", "GeometryInstance3D", true, false).filter(func(g: GeometryInstance3D) -> bool:
			return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.is_visible_in_tree())
	var lamps: Array = level.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled)
	var at: Array = casters.map(func(g: GeometryInstance3D) -> Transform3D: return g.global_transform)
	var set_: Array = lamps.map(func(l: Light3D) -> Array: return [l.light_cull_mask, l.shadow_caster_mask, l.visible])
	for part in 12:
		var end: int = Time.get_ticks_msec() + 500
		var d: float = 0.0
		var n: int = 0
		var moved: Dictionary = {}
		var turned: Dictionary = {}
		while Time.get_ticks_msec() < end:
			await RenderingServer.frame_post_draw
			d += RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), 1, 2)
			n += 1
			for i in casters.size():
				if is_instance_valid(casters[i]) and (casters[i] as Node3D).global_transform != at[i]:
					at[i] = casters[i].global_transform
					var key: String = String(level.get_path_to(casters[i])).left(70) + " [%x]" % casters[i].layers
					moved[key] = int(moved.get(key, 0)) + 1
			for i in lamps.size():
				var now: Array = [lamps[i].light_cull_mask, lamps[i].shadow_caster_mask, lamps[i].visible]
				if now != set_[i]:
					set_[i] = now
					turned[lamps[i].name] = int(turned.get(lamps[i].name, 0)) + 1
		var top: Array = moved.keys().filter(func(k: String) -> bool: return not ("[400]" in k or "[800]" in k or "[8000]" in k))    # bez postaci i aut
		top.sort_custom(func(a: String, b: String) -> bool: return moved[a] > moved[b])
		print("czas %.1f s: cienie %d rys., klatek %d | maski %s | rusza sie %d: %s" % [part * 0.5, d / n, n, turned, moved.size(), top.slice(0, 12).map(func(k: String) -> String: return "%s x%d" % [k, moved[k]])])


const EDGES: Array = [["bez", 0, 0], ["fxaa", 1, 0], ["smaa", 2, 0], ["smaa_msaa2", 2, 1], ["smaa_msaa4", 2, 2]]   # [nazwa, screen_space_aa, msaa_3d]


func _edges(cam: Camera3D, me: Player, args: PackedStringArray) -> void:
	(level.get_node("DynamicResolution") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var vp: Viewport = get_viewport()
	vp.scaling_3d_scale = 1.0
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	for v: Array in [VIEWS[1], VIEWS[2], VIEWS[5]]:
		_look(cam, me, v)
		await get_tree().create_timer(5.0).timeout          # aż rzeczy się ułożą i lampy ucichną
		for e: Array in EDGES:
			vp.screen_space_aa = e[1]
			vp.msaa_3d = e[2]
			await get_tree().create_timer(0.4).timeout
			print("%-24s %-11s %s, pamiec %d MB" % [v[0], e[0], await _times(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
			for a: String in args:
				if a.begins_with("zdjecia="):
					vp.get_texture().get_image().save_png(a.trim_prefix("zdjecia=").path_join("%s_%s.png" % [String(v[0]).replace(" ", "_").replace(",", ""), e[0]]))
