extends Node
## Zdjęcia budynku kasyna z mapy „Kasyno (budynek)”.
## xvfb-run godot --path . --resolution 1280x720 --windowed --fixed-fps 30 --audio-driver Dummy res://tools/preview/casino_tour.tscn -- <katalog> [nazwa=x,y,z,tx,ty,tz[,fov]] ...
## Bez nazw robi stały zestaw VIEWS; sama nazwa z VIEWS też wystarczy.

const VIEWS: Dictionary = {
	"front": [-7.5, 2.2, -14.5, 0.0, 4.2, -3.9, 62], "wejscie": [0, 1.75, -3.2, -0.3, 1.5, 3.0, 82], "parter_lewo": [-7.6, 2.5, -3.0, 5.0, 1.0, 2.5, 80],
	"parter_prawo": [6.2, 2.3, -3.1, -6.0, 1.1, 2.5, 80], "schody": [4.6, 1.8, -2.9, 8.2, 1.9, 1.6, 80], "zejscie": [6.0, 2.2, 3.8, 8.2, -1.0, -0.6, 80],
	"hol": [0.0, 5.6, 1.4, 0.0, 3.0, -3.6, 80], "salon": [6.4, 5.9, 3.8, -6.0, 4.9, -0.5, 80], "salon_okna": [-7.9, 5.9, 3.7, 4.0, 4.8, -2.5, 80],
	"piwnica": [6.6, -1.4, -3.2, -5.0, -2.6, 2.0, 80], "piwnica_tyl": [-4.0, -1.4, 3.8, 6.0, -2.6, -1.8, 80],
}

var out: String


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	TestCompany.open()
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	var p: Player = Net.get_player(1)
	p.get_node("HUD").visible = false
	var c := Camera3D.new()
	c.near = 0.05
	add_child(c)
	c.make_current()
	await _wait(1.0)
	var decor: CasinoDecor = get_tree().current_scene.house.get_node("Wystroj")
	for a: String in args.duplicate():             # mowi=<węzeł gościa>:<która kwestia>  czekaj=<sekundy>, mebel, przegraj=<sekundy>
		if a.begins_with("mowi="):
			var id: String = a.get_slice("=", 1).get_slice(":", 0)
			decor._rpc_say(decor.guests.find(decor._by_name(id)), CasinoLines.PEOPLE[id][2][int(a.get_slice(":", 1))], "normal", 0)
			args.erase(a)
		elif a == "mebel":                          # mebel z chodnika na wagę
			get_tree().current_scene.put_furniture()
			args.erase(a)
		elif a.begins_with("przegraj="):            # i przegrany: zapadnia po tylu sekundach
			var b: CasinoBank = get_tree().current_scene.bank
			b.server_pay(1, b.server_take(1, CasinoCatalog.ITEM, "x"), 0.0, "x")
			await _wait(float(a.get_slice("=", 1)))
			args.erase(a)
		elif a.begins_with("czekaj="):
			await _wait(float(a.get_slice("=", 1)))
			args.erase(a)
	for a: String in (args if not args.is_empty() else VIEWS.keys()):
		var v: Array = Array(a.get_slice("=", 1).split_floats(",")) if "=" in a else VIEWS[a]
		c.fov = v[6] if v.size() > 6 else 75.0
		c.position = Vector3(v[0], v[1], v[2])
		c.look_at(Vector3(v[3], v[4], v[5]))
		c.make_current()
		await _wait(0.3)
		for i in 3:
			await RenderingServer.frame_post_draw
		var vp: RID = get_viewport().get_viewport_rid()
		print("%-14s obiektów %5d, wywołań %5d, trójkątów %7d, cienie: wywołań %5d, trójkątów %7d" % [a.get_slice("=", 0), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
				RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		get_viewport().get_texture().get_image().save_jpg(out.path_join(a.get_slice("=", 0) + ".jpg"), 0.9)
	print("węzłów %d, lamp z cieniem %d" % [get_tree().get_node_count(), get_tree().get_nodes_in_group(LampGate.LAMPS).size()])
	get_tree().quit()


func _wait(sec: float) -> void:
	var t: float = 0.0
	get_viewport().disable_3d = true
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
	get_viewport().disable_3d = false
