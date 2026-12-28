extends Node
## Zdjęcia menu głównego (wszystkie strony) i menu pod Esc na nieruchomym tle zamiast gry.
## godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 res://tools/preview/menu_view.tscn -- <katalog> <tlo.png> [glowne|pauza]

var dir: String


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	reparent(get_tree().root)
	get_tree().current_scene = null
	if not "pauza" in a:
		await _main()
	if not "glowne" in a:
		await _pause(a[1])
	get_tree().quit()


func _main() -> void:
	Net.steam_ready = true                         # przyciski jak z włączonym Steamem
	var menu: Control = load("res://ui/main_menu.tscn").instantiate()
	add_child(menu)
	for t: int in [3, 24, 18]:                     # logo zjeżdża z ekranu startowego
		await _frames(t)
		await _shot("start_%d" % t)
	await _frames(70)
	menu._cartons[1].grab_focus()
	await _frames(20)
	await _shot("menu_main")
	Net.steam_ready = false
	menu._refresh_play()
	for page: String in ["SLOTS", "JOIN", "SETTINGS", "LAN"]:
		menu._show(menu.Page[page])
		await _frames(40)
		await _shot("menu_" + page.to_lower())
	Net.host_game(7899)
	Net.names[2] = "Kowalski"
	menu._show(menu.Page.LOBBY)
	await _frames(60)
	await _shot("menu_lobby")
	Net.leave()
	menu.queue_free()
	await _frames(3)


func _pause(image: String) -> void:
	var back := TextureRect.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.texture = ImageTexture.create_from_image(Image.load_from_file(image))
	add_child(back)
	var menu := PauseMenu.new()
	add_child(menu)
	Net.host_game(7898)
	await _frames(5)
	menu.open()
	await _frames(40)
	await _shot("pauza")
	menu.close()
	# Trwa zlecenie, pełna ekipa, kredyt spłacony, host pyta o wyjście.
	Net.names[2] = "Kowalski"
	Net.names[3] = "Zdzisław Brzęczyszczykiewicz"
	Company.debt = 0
	Company.money = 128400
	Company.day = 27
	var job := FakeJob.new()                       # prawdziwe JobBoard.generate wczytuje wszystkie domy, a to trwa
	job.job = {"title": "Influencer Mansion"}
	add_child(job)
	job.set_physics_process(false)
	job.total_count = 9
	job.delivered_count = 4
	job.time_left = 47.0
	menu.open()
	await _frames(30)
	menu._leave.pressed.emit()
	menu._leave.grab_focus()
	await _frames(20)
	await _shot("pauza_zlecenie")
	menu._show_settings()
	var panel: SettingsPanel = menu.find_children("*", "SettingsPanel", true, false)[0]
	for i in SettingsPanel.TABS.size():
		panel.show_tab(i)
		await _frames(5)
		await _shot("ustawienia_%d" % i)


class FakeJob extends JobSession:
	func _ready() -> void:
		add_to_group("job")

	func projected_pay() -> int:
		return 1840


## Czas gry płynie bez rysowania - wymaga --fixed-fps 60.
func _frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true


func _shot(shot_name: String) -> void:
	print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, shot_name])
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
