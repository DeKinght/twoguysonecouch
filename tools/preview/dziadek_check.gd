extends Node3D
## Dziadek: klient zlecenia - okulary siedzą na końcu nosa, spadają przy upadku i wracają po wstaniu, śpiący ma je na czole,
## a pejsy i frędzle wiszą przy nim i nie rozbiegają się przy upadku. Osobno: czy ma komplet tekstów.
## godot --headless --path . --fixed-fps 60 res://tools/preview/dziadek_check.tscn [-- zdjecia=<katalog> [galeria | gra]]

const NAME: String = "Nathan Hinge"

var bad: int = 0
var shots: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("zdjecia="):
			shots = a.trim_prefix("zdjecia=")
	_texts()
	if shots != "":
		if not "gra" in OS.get_cmdline_user_args():
			await _gallery()
		if "galeria" in OS.get_cmdline_user_args():
			get_tree().quit(bad)
			return
		RenderingServer.render_loop_enabled = false  # rysujemy tylko zapisywane klatki
	var world_seed: int = 0
	var job: Dictionary = {}
	while job.is_empty():
		world_seed += 1
		for offer: Dictionary in JobBoard.generate(world_seed):
			if job.is_empty() and not offer["scrap"] and not String(offer["pickup"]["scene"]).ends_with("/willa.tscn"):
				job = JobCatalog.for_crew(offer, 1)
	job["client"] = {"variant": ClientLines.DZIADEK, "name": NAME, "look": 0, "trait": "wyluz"}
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
	var client := JobClient.new()
	client.name = "Client"
	client.setup(job, gen.pickup_house, gen.destination_house)
	session.add_child(client)
	gen.add_child(session)
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = gen.pickup_house.global_position + Vector3(0, 40, 0)
	add_child(me)
	me.set_physics_process(false)
	var t: int = 0
	while client.ped() == null and t < 120:
		await _wait(0.25)
		t += 1
	var ped: Pedestrian = client.ped()
	_ok(ped != null and ped._v["name"] == "dziadek", "wchodzi dziadek")
	if ped == null:
		get_tree().quit(1)
		return
	client.set_physics_process(false)
	client._walk.stop(ped)
	await _wait(1.0)
	var hat: Specs = ped._hat as Specs
	_ok(hat != null and _off(ped) < 0.06, "okulary siedzą na nosie (%.3f m od miejsca)" % _off(ped))
	await _shot("1_stoi", ped, 0.7)
	ped.gesture = "talk_open"
	await _wait(1.2)
	await _shot("2_mowi", ped, -0.6)
	ped.gesture = ""
	for round_: int in 2:
		ped.knock(ped.facing() * 2.0, ped.facing() * 40.0, 0.8)
		await _wait(1.4)
		var fallen: Node3D = hat._dropped
		_ok(ped.state == Pedestrian.DOWN and not hat._mesh.visible and is_instance_valid(fallen), "leży bez okularów")
		if not is_instance_valid(fallen):
			break
		var head: Vector3 = ped.ragdoll.visual_transform("head").origin
		_ok(fallen.global_position.y < head.y + 0.35 and fallen.global_position.distance_to(head) < 4.0,
				"okulary na ziemi, %.2f m od głowy" % fallen.global_position.distance_to(head))
		if round_ == 0:
			await _shot("3_lezy", ped, 0.4)
		t = 0
		while not ped.is_standing() and t < 80:
			await _wait(0.25)
			t += 1
		await _wait(0.8)
		_ok(ped.is_standing() and hat._mesh.visible and not is_instance_valid(fallen) and _off(ped) < 0.06, "wstał po %.1f s i znów ma okulary" % (t * 0.25))
	await _shot("4_wstal", ped, -0.4)
	# Znika w trakcie leżenia: okulary znikają z nim.
	ped.knock(Vector3.UP, Vector3.UP * 20.0, 0.8)
	await _wait(0.5)
	var left: Node = hat._dropped
	PedestrianManager.instance._rpc_despawn(ped.id)
	await _wait(0.2)
	_ok(not is_instance_valid(left), "okulary nie zostają po zniknięciu dziadka")
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


## Odległość spodu główki od miejsca nad kością głowy, liczona w skali świata.
func _off(ped: Pedestrian) -> float:
	var sk: Skeleton3D = ped.skeleton
	var i: int = sk.find_bone(HeadWear.HEAD)
	var want: Transform3D = sk.global_transform * sk.get_bone_global_pose(i) * ped._hat._worn
	return want.origin.distance_to(ped._hat._mesh.global_position)


func _texts() -> void:
	var v: int = ClientLines.DZIADEK
	_ok(Pedestrian.VARIANTS[v]["name"] == "dziadek" and ClientPersona.names_for(v).has(NAME) and not ClientLines.is_female(v), "dziadek to postać nr %d" % v)
	var missing: Array = []
	for key: String in ClientLines.BY_VOICE[ClientLines.MAFIOZO]:
		if not (ClientLines.BY_VOICE[v] as Dictionary).has(key):
			missing.append(key)
	for key: String in PedLines.LINES:
		if (PedLines.LINES[key] as Dictionary).has(ClientLines.MAFIOZO) and not (PedLines.LINES[key] as Dictionary).has(v):
			missing.append(key)
	for key: String in ReviewWriter.VOICE_EVENTS[ClientLines.MAFIOZO]:
		if not (ReviewWriter.VOICE_EVENTS[v] as Dictionary).has(key):
			missing.append(key)
	_ok(missing.is_empty(), "ma wszystkie kwestie, które ma mafiozo %s" % [missing])
	var twice: Dictionary = {}
	var again: Array = []
	for pool: Array in _pools([ClientLines.BY_VOICE[v], ClientLines.STORIES["dziadek"], ReviewWriter.OPEN[v], ReviewWriter.CLOSE[v], ReviewWriter.VOICE_EVENTS[v]]):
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
		var colors: Array[String] = PedLook.roll(ClientLines.DZIADEK, look)
		var suit: String = "".join([colors[PedLook.TOP], colors[PedLook.EXTRA1], colors[PedLook.BOTTOM]])
		if not seen.has(suit):
			var m: Node3D = Pedestrian.make_visual(ClientLines.DZIADEK)
			stage.add_child(m)
			PedLook.apply(m, ClientLines.DZIADEK, look)
			var i: int = seen.size()
			m.position = Vector3((i % 6) * 0.95 - 2.4, -1.75 * (i / 6), 0)
			m.rotation_degrees.y += 14
			var p: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
			p.play(Pedestrian.CLIP_IDLE)
			p.seek(1.0, true)
			p.pause()
			Pedestrian.fix_pose(m.find_children("*", "Skeleton3D", true, false)[0], 1.0, ClientLines.DZIADEK)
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
		photo.variant = ClientLines.DZIADEK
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
	bed._sleeper(ClientLines.DZIADEK, 0)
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


func _ok(ok: bool, text: String) -> void:
	bad += int(not ok)
	print("OK  " if ok else "ŹLE ", text)
