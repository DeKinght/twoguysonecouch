extends Node
## Zdjęcia gier kasyna razem z HUD-em, z sali testowej.
## xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 --audio-driver Dummy res://tools/preview/casino_view.tscn -- <katalog> <gra>[:chwila,chwila...] ...
## „budynek” jako pierwsza gra: to samo w prawdziwym budynku (kasyno.tscn), bez zdjęć z boku.
## Chwile to sekundy od naciśnięcia głównego przycisku; "bok" = zdjęcie z boku sali, bez HUD-u; „wygrana” = konfetti, monety i ramka na polu.

var out: String
var hall: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: Array = Array(OS.get_cmdline_user_args())
	out = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	TestCompany.open()
	var inside: bool = "budynek" in args
	args.erase("budynek")
	get_tree().change_scene_to_file("res://scenes/levels/%s.tscn" % ("kasyno" if inside else "kasyno_test"))
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	hall = get_tree().current_scene
	await _wait(0.5)
	for a: String in args:
		var id: String = a.get_slice(":", 0)
		var g: CasinoGame = hall.games[id]
		if not inside:
			await _side(g, id)
		if a.ends_with(":bok"):
			continue
		await _play(g, id, (a.get_slice(":", 1) if ":" in a else "1").split(","))
	get_tree().quit()


func _wait(sec: float) -> void:
	var t: float = 0.0
	get_viewport().disable_3d = true       # bez karty graficznej rysowanie świata trwa wieki, a między zdjęciami nikt nie patrzy
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
	get_viewport().disable_3d = false


func _shot(name: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.9)


## Gra widziana z sali.
func _side(g: CasinoGame, id: String) -> void:
	var p: Player = Net.get_player(1)
	p.global_position = g.to_global(g.spot(0).origin + Vector3(1.6, 0.1, 2.6))
	p.get_node("HUD").visible = false
	var c := Camera3D.new()
	c.fov = 50.0
	add_child(c)
	c.global_position = g.to_global(Vector3(2.3, 2.0, 3.9))
	c.look_at(g.to_global(Vector3(0, 0.95, 0.2)))
	c.make_current()
	await _wait(0.4)
	await _shot(id + "_sala")
	c.queue_free()
	p.camera.make_current()
	p.get_node("HUD").visible = true


func _play(g: CasinoGame, id: String, moments: PackedStringArray) -> void:
	hall.bank.server_open(1240, 1000, "bandyta")
	var p: Player = Net.get_player(1)
	p.global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
	await _wait(0.4)
	g._asked = 0.0
	g.join(0)
	await _wait(1.2)
	if g.has_method("demo"):
		g.call("demo")
	else:
		_demo(g)
	await _wait(0.4)
	await _shot(id + "_0")
	for q: Dictionary in g.buttons():
		if q.get("key", "") == "Space" and not q.get("off", false):
			g.click(q["id"])
			break
	var t: float = 0.0
	for m: String in moments:
		if m == "wygrana":                          # sama oprawa wygranej, bez losowania
			g.celebrate(1, 50, 600, Vector3(0, 1.1, 0.1))
			g.glow.show_wins([g.field(g.targets()[0][0])] if not g.targets().is_empty() else [])
			await _wait(0.45)
			await _shot(id + "_wygrana")
			continue
		await _wait(float(m) - t)
		t = float(m)
		await _shot("%s_%s" % [id, m.replace(".", "_")])
	g.leave()
	await _wait(0.5)


## Stół z polami: kilka żetonów na pierwszych polach.
func _demo(g: CasinoGame) -> void:
	if g is CasinoTable:
		var all: Array = (g as CasinoTable).options().keys()
		for i in mini(3, all.size()):
			g.ask(&"bet", [all[(i * 7 + 1) % all.size()], i if i < 2 else CasinoCatalog.ITEM])
		var at: Vector3 = (g as CasinoTable).options()[all[1 % all.size()]]["at"]
		g.cursor = get_viewport().get_camera_3d().unproject_position(g.to_global(at))
