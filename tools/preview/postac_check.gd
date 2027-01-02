extends Node3D
## Nowa postać (diler, żul): komplet tekstów i wierszy w tablicach, a potem jako klient zlecenia - stoi, mówi, pada, wstaje.
## Kto nigdy nie jest klientem (żul), ma tylko teksty na ulicę; jak się na niej zachowuje, sprawdza ulica_check.
## godot --headless --path . --fixed-fps 60 res://tools/preview/postac_check.tscn -- kto=diler [zdjecia=<katalog> [galeria | gra]]

var bad: int = 0
var shots: String = ""
var who: String = "diler"
var kind: int = 0
var client: bool = true


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("zdjecia="):
			shots = a.trim_prefix("zdjecia=")
		elif a.begins_with("kto="):
			who = a.trim_prefix("kto=")
	kind = ClientLines.STORY_KEYS.find(who)
	client = float(Pedestrian.VARIANTS[kind]["client_share"]) > 0.0 or kind in Pedestrian.GRANNIES or JobBoard.houses().any(func(h: Dictionary) -> bool: return who in (h["client"] as String).split(","))
	_texts()
	if shots != "":
		if not "gra" in OS.get_cmdline_user_args():
			await _gallery()
		if "galeria" in OS.get_cmdline_user_args():
			get_tree().quit(bad)
			return
		RenderingServer.render_loop_enabled = false  # rysujemy tylko zapisywane klatki
	if not client:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 2000:
			_ok(int(ClientPersona.roll(rng)["variant"]) != kind, "klientem jest %s" % who, true)
		print("KONIEC, błędów: ", bad)
		get_tree().quit(mini(bad, 100))
		return
	var world_seed: int = 0
	var job: Dictionary = {}
	while job.is_empty():
		world_seed += 1
		for offer: Dictionary in JobBoard.generate(world_seed):
			if job.is_empty() and not offer["scrap"] and not String(offer["pickup"]["scene"]).ends_with("/willa.tscn"):
				job = JobCatalog.for_crew(offer, 1)
	job["client"] = {"variant": kind, "name": ClientPersona.names_for(kind)[0], "look": 0, "trait": "wyluz"}
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items)
	var jc := JobClient.new()
	jc.name = "Client"
	jc.setup(job, gen.pickup_house, gen.destination_house)
	session.add_child(jc)
	gen.add_child(session)
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = gen.pickup_house.global_position + Vector3(0, 40, 0)
	add_child(me)
	me.set_physics_process(false)
	var t: int = 0
	while jc.ped() == null and t < 120:
		await _wait(0.25)
		t += 1
	var ped: Pedestrian = jc.ped()
	_ok(ped != null and ped._v["name"] == who, "wchodzi %s" % who)
	if ped == null:
		get_tree().quit(1)
		return
	jc.set_physics_process(false)
	jc._walk.stop(ped)
	await _wait(1.0)
	var props: Array[Node3D] = _things(ped)
	await _shot("1_stoi", ped, 0.7)
	ped.gesture = "talk_open"
	await _wait(1.2)
	await _shot("2_mowi", ped, -0.6)
	ped.gesture = ""
	for round_: int in 2:
		ped.knock(ped.facing() * 2.0, ped.facing() * 40.0, 0.8)
		await _wait(1.4)
		_ok(ped.state == Pedestrian.DOWN, "leży")
		if round_ == 0:
			await _shot("3_lezy", ped, 0.4)
		t = 0
		while not ped.is_standing() and t < 80:
			await _wait(0.25)
			t += 1
		await _wait(0.8)
		var head: Vector3 = ped.skeleton.global_transform * ped.skeleton.get_bone_global_pose(ped.skeleton.find_bone(HeadWear.HEAD)).origin
		_ok(ped.is_standing() and head.y - ped.global_position.y > 0.75, "wstał po %.1f s, głowa %.2f m nad ziemią" % [t * 0.25, head.y - ped.global_position.y])
	_ok(props == _things(ped), "to, co nosi, zostaje przy nim (%d)" % props.size())
	await _shot("4_wstal", ped, -0.4)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


## Rzeczy w ręku i na głowie (osobne siatki).
func _things(ped: Pedestrian) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in ped.find_children("*", "Node3D", true, false):
		if n is Briefcase or n is HeadWear:
			out.append(n)
	return out


func _texts() -> void:
	var v: int = kind
	var street: bool = float(Pedestrian.VARIANTS[v]["share"]) > 0.0      # kamerdyner nie chodzi po ulicach i jest jeden
	_ok(ClientPersona.names_for(v).size() >= (12 if street else 1) and ClientLines.STORY_KEYS.size() == Pedestrian.VARIANTS.size() and ClientLines.VOICES == Pedestrian.VARIANTS.size(),
			"%s: postać nr %d, ma ksywki" % [who, v])
	for table: Array in [Pedestrian.FIGURE, PedSit.SEAT_OF, PedLook.NAMES, PedLook.BASE, PedLook.PALETTES, PedSocial.TEMPER_SHARE, PedSocial.CHASE_SPEED,
			PedSocial.STRIKE_KNOCK, JobClient.VOICED, JobClient.STORY, LootCatalog.VARIANT_NOTICE]:
		if table.size() != Pedestrian.VARIANTS.size():
			_ok(false, "tablica bez wiersza dla nowej postaci: %s" % [table])
	var model: int = ClientLines.MAFIOZO
	var missing: Array = []
	for key: String in (ClientLines.BY_VOICE[model] if client else {}):
		if not (ClientLines.BY_VOICE[v] as Dictionary).has(key):
			missing.append(key)
	for key: String in PedLines.LINES:
		if not street or not client and key == "coins_scared":
			continue
		if (PedLines.LINES[key] as Dictionary).has(model) and not (PedLines.LINES[key] as Dictionary).has(v):
			missing.append(key)
	for key: String in (ReviewWriter.VOICE_EVENTS[model] if client else {}):
		if not (ReviewWriter.VOICE_EVENTS[v] as Dictionary).has(key):
			missing.append(key)
	if v == ClientLines.GLINIARZ:
		missing.erase("coins_ok")          # ten nikomu nic nie daje
	_ok(missing.is_empty(), "ma wszystkie kwestie, które ma mafiozo %s" % [missing])
	var twice: Dictionary = {}
	var again: Array = []
	for pool: Array in _pools([ClientLines.BY_VOICE[v], ClientLines.STORIES[who], ReviewWriter.OPEN[v], ReviewWriter.CLOSE[v], ReviewWriter.VOICE_EVENTS[v]]
			if client else ClientLines.STORIES[who]):
		for line: String in pool:
			if twice.has(line):
				again.append(line)
			twice[line] = true
	for key: String in PedLines.LINES:
		for line: String in (PedLines.LINES[key] as Dictionary).get(v, []):
			if twice.has(line):
				again.append(line)
			twice[line] = true
	_ok(again.is_empty(), "%d różnych kwestii, powtórki: %s" % [twice.size(), again])


func _pools(from: Variant) -> Array:
	var out: Array = []
	if from is Dictionary:
		for x: Variant in (from as Dictionary).values():
			out.append_array(_pools(x))
	elif from is Array and not (from as Array).is_empty():
		if from[0] is String:
			out.append(from)
		else:
			for x: Variant in from:
				out.append_array(_pools(x))
	return out


## Zestawy kolorów, zdjęcia na kartę zlecenia i śpiący w kapsule.
func _gallery() -> void:
	var stage := Node3D.new()
	add_child(stage)
	stage.position = Vector3(0, 500, 0)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	stage.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.56, 0.68, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.5
	stage.add_child(env)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.fov = 26
	cam.make_current()
	var seen: Dictionary = {}
	var look: int = 0
	while seen.size() < 12 and look < 3000:
		var colors: Array[String] = PedLook.roll(kind, look)
		var suit: String = "".join([colors[PedLook.TOP], colors[PedLook.HAIR], colors[PedLook.BOTTOM]])
		if not seen.has(suit):
			var m: Node3D = Pedestrian.make_visual(kind)
			stage.add_child(m)
			PedLook.apply(m, kind, look)
			var i: int = seen.size()
			m.position = Vector3((i % 6) * 0.95 - 2.4, -1.75 * (i / 6), 0)
			m.rotation_degrees.y += 14
			var p: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
			p.play(Pedestrian.CLIP_IDLE)
			p.seek(1.0, true)
			p.pause()
			Pedestrian.fix_pose(m.find_children("*", "Skeleton3D", true, false)[0], 1.0, kind)
			seen[suit] = true
		look += 1
	cam.position = Vector3(0, -0.15, -7.6)
	cam.look_at(stage.position + Vector3(0, -0.15, 0))
	await _save("kolory")
	# Karta zlecenia.
	stage.visible = false
	var ui := CanvasLayer.new()
	add_child(ui)
	for i in 6:
		var photo := ClientPhoto.new()
		photo.variant = kind
		photo.look = i * 7 + i
		photo.position = Vector2(20 + (i % 3) * 330, 20 + (i / 3) * 330)
		photo.size = Vector2(310, 310)
		ui.add_child(photo)
	for i in 60:
		await get_tree().process_frame
		if ui.get_children().all(func(p: ClientPhoto) -> bool: return p.texture != null):
			break
	await _save("zdjecia_klienta")
	ui.free()
	# Śpiący.
	stage.visible = true
	for m: Node in stage.get_children():
		if m is Node3D and not (m is Camera3D or m is DirectionalLight3D):
			m.free()
	var bed := SleepingTenant.new()
	stage.add_child(bed)
	for c: Node in bed.get_children():
		c.free()
	bed._sleeper(kind, 0)
	cam.position = Vector3(1.9, 1.5, -0.7)
	cam.look_at(stage.position + Vector3(0, 0.15, 0.3))
	await _save("spi")
	stage.free()


func _save(what: String) -> void:
	var on: bool = RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = on
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, what])


func _shot(what: String, ped: Pedestrian, side: float) -> void:
	if shots == "":
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 46
	var f: Vector3 = ped.facing()
	var at: Vector3 = (ped.ragdoll.global_position if ped.state == Pedestrian.DOWN else ped.global_position) + Vector3.UP * 0.75
	cam.look_at_from_position(at + (f + f.cross(Vector3.UP) * side).normalized() * 2.1 + Vector3.UP * 0.35, at)
	cam.make_current()
	await _save(what)
	cam.queue_free()


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame


func _ok(ok: bool, text: String, quiet: bool = false) -> void:
	bad += int(not ok)
	if quiet and ok:
		return
	print("OK  " if ok else "ŹLE ", text)
