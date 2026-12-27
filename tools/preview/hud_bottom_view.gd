extends Node
## Zdjęcia dołu HUD-u w Siedzibie: kieszenie w każdym stanie, pasek klawiszy, podpowiedzi i pasek w aucie.
## xvfb-run godot --path . --resolution 1280x720 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/preview/hud_bottom_view.tscn -- <katalog>


func _ready() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	get_viewport().disable_3d = true
	for i in n:
		await get_tree().process_frame
	get_viewport().disable_3d = false


func _shot(id: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0].path_join(id + ".jpg"), 0.92)


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	DirAccess.make_dir_recursive_absolute(OS.get_cmdline_user_args()[0])
	TestCompany.open()
	get_viewport().disable_3d = true
	get_tree().change_scene_to_file("res://scenes/levels/hq.tscn")
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	await _wait(40)
	var me: Player = Net.get_player(1)
	await _shot("puste")
	var full := func(id: String, more: Dictionary = {}) -> Dictionary:
		return {"id": id, "uses": int(GearCatalog.info(id)["uses"])}.merged(more, true)
	me.gear.server_put(full.call("klej", {"uses": 3}), 0)
	me.gear.server_put(full.call("megafon"), 1)
	me.gear.server_hand(0)
	await _wait(40)
	await _shot("sprzet")
	var hud: Node = me.get_node("HUD")
	me.gear.server_clear(0)
	me.gear.server_clear(1)
	me.gear.server_put(full.call("rekawice", {"on": true}), 0)
	me.gear.server_put(full.call("kaczka"), 1)
	me.gear.slots[0]["on"] = true
	await _wait(10)
	hud.set_process(false)
	hud._prompt_panel.visible = true
	hud._prompt_panel.modulate.a = 1.0
	hud._prompt_panel.scale = Vector2.ONE
	hud._prompt_key.text = "LPM"
	hud._prompt_key.visible = true
	hud._prompt_name.text = "Lodówka z magnesami"
	hud._prompt_mass_box.visible = true
	hud._prompt_mass.text = "80 kg"
	hud._prompt_price_box.visible = true
	hud._prompt_price.text = "2410 zł"
	hud._prompt_move.visible = true
	hud._prompt_care.visible = true
	hud._prompt_care.text = "KRUCHE"
	hud._prompt_care.add_theme_stylebox_override("normal", hud._care_red)
	hud._prompt_steal.visible = true
	hud._prompt_extra.text = ""
	await _wait(5)
	await _shot("podpowiedz")
	hud.set_process(true)
	hud._prompt_shown = true        # niech HUD sam ją schowa
	var vans: Array = get_tree().root.find_children("*", "Van", true, false)
	var van: Van = vans[0] if not vans.is_empty() else null
	if van != null:
		me.global_position = van.global_position + Vector3(0, 0.5, 0)
		van.request_interact("seat%d" % Van.SEAT_DRIVER)
		await _wait(60)
		await _shot("auto")
	get_tree().quit()
