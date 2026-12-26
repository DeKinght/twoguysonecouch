extends Node
## Zdjęcia menu tuningu w prawdziwej hali: grupy, kategorie, części, paragon, tablica.
## godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 res://tools/preview/tuning_view.tscn -- <katalog> <port>

var dir: String
var menu: ModShopMenu


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_viewport().disable_3d = true                    # wczytywanie czeka na narysowane klatki, a hala rysuje się programowo kilka sekund
	Company.save_path = "user://tuning_view.cfg"
	Net.host_game(int(a[1]))
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	while Net.get_player(1) == null or _bench() == null:
		await get_tree().process_frame
	await _frames(60)
	print("%6.1f s  hala gotowa" % (Time.get_ticks_msec() / 1000.0))
	RenderingServer.render_loop_enabled = false
	Company.money = 5200
	Company.owned = {"engine": [0, 1], "roof": [0, 4], "rims": [0, 2]}
	Company.equipped = {"engine": 1, "roof": 4, "rims": 2, "paint_cab": 7}
	Company.changed.emit()
	var bench: Workbench = _bench()
	bench._broadcast(1)
	await _frames(5)
	menu = bench._screen_ui
	await _frames(120)
	await _shot("grupy")
	await _open([0])
	await _shot("mechanika")
	await _open([1])
	await _shot("nadwozie")
	await _open([3])
	await _shot("lakier_kategorie")
	await _open([3, _at(3, "paint_cab")])
	await _pick(11)
	await _shot("lakier")
	await _open([1, _at(1, "bumper")])
	await _pick(3)
	menu._accept()
	await _frames(20)
	await _shot("paragon")
	menu._back()
	await _open([4, _at(4, "plate")])
	await _pick(5)
	menu._accept()
	await _frames(20)
	await _shot("tablica")
	get_tree().quit()


func _bench() -> Workbench:
	var found: Array[Node] = get_tree().root.find_children("*", "Workbench", true, false)
	return found[0] as Workbench if not found.is_empty() else null


## Która z kolei jest kategoria w grupie.
func _at(group: int, cat_id: String) -> int:
	var items: Array = menu._root_items[group]["children"]
	for i in items.size():
		if items[i]["cat"] == cat_id:
			return i
	return 0


func _open(path: Array) -> void:
	while menu._stack.size() > 1:
		menu._back()
	for i: int in path:
		menu._stack.back()["index"] = i
		menu._accept()
	await _frames(70)


func _pick(i: int) -> void:
	menu._stack.back()["index"] = i
	menu._refresh()
	await _frames(70)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	get_viewport().disable_3d = false
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
	RenderingServer.render_loop_enabled = false
	print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, shot_name])
