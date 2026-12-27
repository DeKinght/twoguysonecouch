extends Node
## Prawdziwa wycieczka: Siedziba, wolna jazda, kasyno w mieście (żetony, automat), powrót do Siedziby i kasa na koncie.
## godot --headless --fixed-fps 60 --path . res://tools/preview/casino_trip_check.tscn -- <ziarno> [katalog na zdjęcia, wtedy bez --headless]

var bad: int = 0


func _ready() -> void:
	_run.call_deferred()


func _check(text: String, ok: bool) -> void:
	print(("ok   " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _sec(s: float) -> void:
	get_viewport().disable_3d = true
	for i in int(s * 60.0):
		await get_tree().process_frame
	get_viewport().disable_3d = false


func _shot(dir: String, name_: String, from: Vector3, to: Vector3, fov: float = 65.0) -> void:
	var c := Camera3D.new()
	c.fov = fov
	c.far = 900.0
	add_child(c)
	c.global_position = from
	c.look_at(to)
	c.make_current()
	await _sec(0.7)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir.path_join(name_ + ".jpg"), 0.9)
	c.queue_free()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	TestCompany.open()
	Company.career = true
	Company.renoma = ProgressCatalog.need(2)
	Company.casino = {}
	Company.money = 3000
	Company._save()
	get_tree().change_scene_to_file("res://scenes/levels/hq.tscn")
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	await _sec(0.5)
	var hq: Node = get_tree().current_scene
	var pc: JobComputer = get_tree().get_first_node_in_group("job_computer")
	get_viewport().disable_3d = true
	pc._broadcast(0, JobComputer.FREE_ROAM, 1, int(args[0]) * 7919)
	var t: int = Time.get_ticks_msec()
	while hq.world == null or hq.world.lamps == null or not hq.world.has_node("Traffic"):
		await get_tree().process_frame
	while hq.world == null or not get_tree().get_nodes_in_group("loading_screen").is_empty() or _loading():
		await get_tree().process_frame
	await _sec(2.5)
	var world: WorldGenerator = hq.world
	_check("ranga 2: w mieście stoi kasyno (%.1f s wczytywania)" % ((Time.get_ticks_msec() - t) / 1000.0), world.casino != null)
	if world.casino == null:
		get_tree().quit(1)
		return
	var c: CasinoHouse = world.casino
	var p: Player = Net.get_player(1)
	_check("z Siedziby jeszcze go nie widać na kompasie, radio mówi: %s" % p_radio(world), not c.desk.found and p_radio(world) != "")
	await _sec(1.0)
	_check("z daleka nikt w nim nie żyje", c.decor._asleep and c.decor.guests.all(func(g: CasinoGuest) -> bool: return not g.can_process()))
	if args.size() > 1:
		DirAccess.make_dir_recursive_absolute(args[1])
		var f: Vector3 = -c.global_basis.z
		var side: Vector3 = c.global_basis.x
		await _shot(args[1], "z_daleka", c.global_position + f * 110.0 + side * 25.0 + Vector3.UP * 40.0, c.global_position + Vector3.UP * 18.0, 60.0)
		p.global_position = c.to_global(Vector3(3.4, 0.4, -8.0))
		await _shot(args[1], "ulica", c.global_position + f * 13.5 + side * 7.0 + Vector3.UP * 2.6, c.global_position + Vector3.UP * 4.0, 84.0)
	p.global_position = c.to_global(Vector3(3.3, 0.4, -1.9))
	p.velocity = Vector3.ZERO
	await _sec(1.5)
	_check("w środku stoję na podłodze, kasyno na kompasie, goście żyją", absf(c.to_local(p.global_position).y - 0.15) < 0.15 and c.desk.found and not c.decor._asleep)
	c.desk._ask_buy()
	c.desk._ask_buy()
	_check("pula 250 zł, konto %d zł" % Company.money, c.bank.pool == 250 and Company.money == 2750)
	if args.size() > 1:
		await _shot(args[1], "srodek", c.to_global(Vector3(0.3, 1.9, -3.3)), c.to_global(Vector3(0.4, 1.4, 3.0)), 82.0)
	c.decor.guests_play = false
	var g: CasinoGame = c.games["bandyta4"]
	p.global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.1, 0))
	await _sec(0.4)
	g._asked = 0.0
	g.join(0)
	await _sec(1.0)
	g.click("pull")
	await _sec(6.0)
	_check("automat zagrał za pieniądze firmy (pula %d)" % c.bank.pool, c.bank.totals.get(1, [0, 0])[0] > 0)
	g.leave()
	await _sec(0.5)
	var pool: int = c.bank.pool
	var before: int = Company.money
	p.global_position = Vector3(4, 1, 12)
	await _sec(1.0)
	pc._broadcast(1, JobComputer.FREE_ROAM, 1, world.seed_value)
	pc._server_finish(1)
	await _sec(1.0)
	_check("powrót: żetony (%d zł) na koncie, czasu zostało %.0f s" % [pool, Company.casino_left()], Company.money - before == pool and Company.casino_left() < Company.CASINO_TIME and int(Company.casino.get("pool", 0)) == 0 and hq.world == null)
	print("WYCIECZKA: %d błędów" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func p_radio(world: WorldGenerator) -> String:
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		for r: Node in v.find_children("*", "", true, false):
			if r is VanRadio:
				return (r as VanRadio).casino_side()
	return ""


func _loading() -> bool:
	return get_tree().root.find_children("*", "LoadingScreen", true, false).size() > 0
