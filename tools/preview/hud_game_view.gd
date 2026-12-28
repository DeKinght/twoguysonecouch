extends Node
## Zdjęcia całego HUD-u na sztucznych danych: kieszenie, pasek klawiszy, podpowiedzi, pasek zlecenia, straty, komunikaty, kompas, numery i auto z radiem.
## xvfb-run godot --path . --resolution 1280x720 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/preview/hud_game_view.tscn -- <katalog>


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
	hud._prompt_key.text = "LMB"
	hud._prompt_key.visible = true
	hud._prompt_name.text = "Refrigerator With Magnets"
	hud._prompt_mass_box.visible = true
	hud._prompt_mass.text = "80 kg"
	hud._prompt_price_box.visible = true
	hud._prompt_price.text = "$2,410"
	hud._prompt_move.visible = true
	hud._prompt_care.visible = true
	hud._prompt_care.text = "FRAGILE"
	hud._prompt_care.add_theme_stylebox_override("normal", hud._care_red)
	hud._prompt_steal.visible = true
	hud._prompt_extra.text = ""
	await _wait(5)
	await _shot("podpowiedz")
	hud._prompt_panel.visible = false
	hud._day_bar.visible = false
	hud._job_bar.visible = true
	hud._job_time.text = "12:47"
	hud._job_delivered.text = "3/8"
	hud._job_placed.text = "1/8"
	hud._job_pay.text = "$2,450"
	hud._client_chip.visible = true
	hud._client_chip.theme_type_variation = "CartoonGreen"
	hud._client_mood.text = "Miss Monique: happy"
	hud._job_text_chip.visible = false
	hud._damage_panel.visible = true
	hud._total.text = "Losses: $340"
	hud._compass.set_process(false)
	var x: float = -0.9
	for kind: String in HudCompass.KINDS:
		hud._compass._state[kind] = {"x": x, "scale": 1.0 if absf(x) < 0.85 else 0.66, "alpha": 1.0}
		x += 0.225
	hud._compass.queue_redraw()
	hud.show_alert("The competition just pulled up to the house!", "CartoonRed")
	hud.show_alert("The hatch gave way! Grab your junk!", "CartoonGreen")
	hud._on_damage(1, "Vase", 120)
	await _wait(25)
	await _shot("zlecenie")
	hud._compass.set_process(true)
	hud._job_bar.visible = false
	hud._damage_panel.visible = false
	for c: Node in hud._alert_box.get_children():
		c.queue_free()
	var stunts: HudStunts = hud._root.find_children("*", "HudStunts", true, false)[0]
	stunts._pop("7 M THROW!  +$30", Color("ffe066"), 34)
	var ride: HudDrive = hud._root.find_children("*", "HudDrive", true, false)[0]
	ride.set_process(false)
	ride.visible = true
	ride._alpha = 1.0
	ride._shown = 420.0
	ride._lines = [["Sideways 3 s", 90, 0.1], ["By an inch", 40, 0.3]]
	ride.queue_redraw()
	await _wait(30)
	await _shot("numery")
	ride.set_process(true)
	hud.set_process(true)
	hud._prompt_shown = true        # niech HUD sam ją schowa
	var vans: Array = get_tree().root.find_children("*", "Van", true, false)
	var van: Van = vans[0] if not vans.is_empty() else null
	if van != null:
		me.global_position = van.global_position + Vector3(0, 0.5, 0)
		van.request_interact("seat%d" % Van.SEAT_DRIVER)
		van.nitro_force = 1.0
		van.net_nitro = 0.7
		van.net_radio = Vector3i(1, 1, -1)
		await _wait(60)
		await _shot("auto")
	get_tree().quit()
