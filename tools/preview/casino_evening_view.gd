extends Node
## Zdjęcia HUD-u wieczoru w kasynie: baner dużej stawki, wyzwania, kartka z podsumowaniem, spłukana ekipa, rozbity bank.
## xvfb-run godot --path . --resolution 1280x720 --windowed --fixed-fps 60 res://tools/preview/casino_evening_view.tscn -- <katalog>


func _ready() -> void:
	_run.call_deferred()


func _sec(s: float) -> void:
	get_viewport().disable_3d = true
	for i in int(s * 60.0):
		await get_tree().process_frame
	get_viewport().disable_3d = false


func _shot(path: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	TestCompany.open()
	(preload("res://scripts/casino/casino_level.gd")).city = true
	Company.casino = {}
	Company.money = 5000
	get_viewport().disable_3d = true
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	while Net.players.is_empty():
		await get_tree().process_frame
	var house: CasinoHouse = get_tree().current_scene.house
	var ev: CasinoEvening = house.evening
	house.decor.guests_play = false
	Net.get_player(1).global_position = house.to_global(Vector3(-0.8, 0.3, -1.8))
	house.bank.server_add(500)
	var cam := Camera3D.new()
	cam.fov = 78.0
	add_child(cam)
	cam.global_position = house.to_global(Vector3(-0.8, 1.9, -2.6))
	cam.look_at(house.to_global(Vector3(2.2, 1.1, 3.0)))
	cam.make_current()
	ev.today = [["trzy_gry", 1, false], ["winda", 0, false], ["gruba", 1, true]]
	ev._hud._fill_dares()
	await _sec(1.5)
	ev.holds[2] = {"amount": 500, "kind": CasinoCatalog.ALL_IN, "t": 2.1}
	await get_tree().process_frame
	await _shot(dir.path_join("stawka.jpg"))
	ev.holds.clear()
	ev._hud.summary(385, [["Card Shark", "Patty", "+$320 in one bet"], ["Flop of the Evening", "Lenny", "$100 in one bet"], ["Highest in the Elevator", "Patty", "x4.20"], ["Voice of Reason", "Zenek", "500 zł uratowane"]])
	await _sec(0.2)
	await _shot(dir.path_join("podsumowanie.jpg"))
	ev._hud._card_t = 0.0
	# wszystko przegrane, limit wykorzystany: ochroniarz odlicza
	var chips: int = house.bank.pool
	Company.casino["in"] = Company.casino_limit()
	house.bank.all_in_used = false
	house.bank.server_take(1, CasinoCatalog.ALL_IN, "kolo")
	house.bank.server_pay(1, chips, 0.0, "kolo")
	await _sec(CasinoDesk.SINK_IN + 2.0)
	await _shot(dir.path_join("splukani.jpg"))
	house.bank.server_add(500)
	await _sec(6.0)
	house.bank.server_pay(1, 50, 900.0, "kolo")
	await _sec(2.6)
	await _shot(dir.path_join("bank.jpg"))
	get_tree().quit()
