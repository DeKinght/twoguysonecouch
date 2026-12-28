extends Node
## Zdjęcia tablic minigierek z Siedziby (MiniHud) na sztucznych danych, bez świata 3D.
## xvfb-run godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 res://tools/preview/minihud_view.tscn -- <katalog>

var out: String = ""


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	Company.save_path = "user://test_tablice.cfg"
	RenderingServer.set_default_clear_color(Color("5f6f66"))
	get_viewport().disable_3d = true
	Net.names = {1: "Player", 2: "Kowalski"}
	var band := BandGame.new()
	_put(band, [1, 2], 0)
	await _shot(BandGame.Stage.new(band), "zespol_wolne")
	band._keys = {KEY_A: true, KEY_3: true}
	band.last_result = "87%"
	band.me = 1
	await _shot(BandGame.Stage.new(band), "zespol_wiadra")
	band.me = 0
	band.song = 0
	band.clock = 14.0
	band._keys = {KEY_S: true}
	for i in 14:
		band._notes.append([14.0 + i * 0.16, (i * 3 + i / 4) % 4, -1 if i != 3 else BandGame.MISS])
	band.tally = [[41.0, 47.0, 12, true], [30.0, 47.0, 0, true]]
	band._judge = BandGame.TOP
	band._judge_t = 0.05
	await _shot(BandGame.Stage.new(band), "zespol_piosenka")

	var strong := StrengthGame.new()
	_put(strong, [1], 0)
	strong.phase = StrengthGame.AIM
	strong._t = 0.1
	strong._power = 0.86
	strong._record = "162 kg, Gracz"
	await _shot(StrengthGame.Meter.new(strong), "silomierz")

	var darts := DartsGame.new()
	_put(darts, [1, 2, 0], 0)
	darts.left_pts = [40, 121, 301]
	darts.marks = ["T20", "5"]
	darts._hold = 0.7
	await _shot(DartsGame.Board.new(darts), "rzutki")

	var arm := ArmGame.new()
	_put(arm, [1, 2], 0)
	arm.phase = ArmGame.FIGHT
	arm._shown = -0.3
	arm._needle = 0.62
	await _shot(ArmGame.Bar.new(arm), "reka")
	arm._bad = 0.05
	arm.phase = ArmGame.COUNT
	arm._t = 2.4
	await _shot(ArmGame.Bar.new(arm), "reka_start")

	var slide := SlideToy.new()
	_put(slide, [1], 0)
	slide.climb = 1.0
	slide.time = 3.4
	slide.stuck = 2
	await _shot(SlideToy.Board.new(slide), "zjezdzalnia")
	var duck := DuckToy.new()
	_put(duck, [1], 0)
	duck.time = 12.3
	duck.lean = Vector2(0.4, -0.3)
	await _shot(DuckToy.Board.new(duck), "kaczka")
	var swing := SwingToy.new()
	_put(swing, [1, 0], 0)
	swing.chairs[0].a = 0.6
	swing.chairs[0].w = 1.0
	await _shot(SwingToy.Board.new(swing), "hustawka")
	var spin := SpinToy.new()
	_put(spin, [1, 0, 0], 0)
	spin.speed = SpinToy.LOOSE + 0.5
	spin.grip[0] = 0.4
	await _shot(SpinToy.Board.new(spin), "karuzela")
	get_tree().quit()


func _put(g: MiniGame, seats: Array, me: int) -> void:
	add_child(g)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	g.seats.assign(seats)
	g.me = me


func _shot(hud: MiniHud, name_: String) -> void:
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hud)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name_ + ".jpg"), 0.92)
	hud.queue_free()
	await get_tree().process_frame
