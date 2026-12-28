extends Node3D
## Interfejs włamań bez miasta: karty robót na darkwebie, pasek hałasu, poranna gazeta.
## godot --path . --resolution 1600x900 res://tools/preview/heist_ui.tscn -- <katalog>

var out: String


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var pc := JobComputer.new()
	pc.name = "JobComputer"
	add_child(pc)
	pc.setup(Vector2(0.5, 0.3), Vector3.ZERO)
	pc.board_seed = 77
	Company.heist_rep = 6
	Company.night_done = false
	var layer := CanvasLayer.new()
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0.10, 0.12, 0.2)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var app: ComputerApp = (load("res://ui/computer/darkweb_app.gd") as GDScript).new()
	app.computer = pc
	app.set_anchors_preset(Control.PRESET_FULL_RECT)
	app.theme = UITheme.menu_theme()
	layer.add_child(app)
	app.build()
	app.on_open()
	for i in 200:            # ekran łączenia
		app.tick(0.05)
	for i in 6:
		await get_tree().process_frame
	app._select("jobs")
	await _shot("darkweb_roboty")
	app.queue_free()
	# pasek w trakcie roboty: trzy nastroje
	var h := HeistSession.new()
	h.set_physics_process(false)
	var bars := HBoxContainer.new()
	layer.add_child(bars)
	var hud := HudHeist.new()
	layer.add_child(hud)
	var o := HomeOwner.new()
	o.info = {"name": "Doris, the Mother-in-Law"}
	h.owners = [o]
	h.police = HeistPolice.new()
	h.house = JobHouse.new()
	HeistSession.live = h
	hud.set_process(false)
	hud.visible = true
	for m: Array in [["spi", HomeOwner.SLEEP, 0.12, false], ["szuka", HomeOwner.LOOK, 0.74, false], ["policja", HomeOwner.CHASE, 1.0, true]]:
		o.state = m[1]
		hud._level = m[2]
		h.alert = m[2]
		h.haul_count = 4
		h.haul_value = 2350
		h.last_noise = "creaky floor"
		h.noise_flash = 0.4 if m[1] == HomeOwner.LOOK else 0.0
		h.job = {"prize": {"name": "Sewing Machine"}}
		h.prize_in = m[3]
		h.police.called = m[3]
		h.police.left = 42.0
		hud.queue_redraw()
		await _shot("pasek_" + String(m[0]))
	hud.queue_free()
	var sum: CanvasLayer = (load("res://ui/summary_screen.gd") as GDScript).new()
	sum.data = {"heist": true, "title": "Heist of the Century", "headline": "DORIS, THE MOTHER-IN-LAW: \"THEY SAID IT WAS A MOVE. VERY NICE BOYS\"", "total_pay": 4120, "prize": true, "count": 5, "delivered": 5, "total": 5, "placed": 0,
			"lines": [["Cash", 900], ["The client: sewing machine", 1500], ["To the fence: furniture (3 items)", 1720], ["Fingerprints on everything (the police will be sniffing around)", 0]]}
	add_child(sum)
	await _shot("gazeta")
	get_tree().quit()


func _shot(n: String) -> void:
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
