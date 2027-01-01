extends Node3D
## Influ: klientka Willi Influencerki (zawsze ona, w swoich kolorach, zaczyna w salonie), telefon w ręce, kwestie na transmisji,
## upadek i wstawanie. Osobno: czy każda postać ma komplet tekstów i kolorów.
## godot --headless --path . --fixed-fps 60 res://tools/preview/influ_check.tscn [-- zdjecia=<katalog>]

const NAME: String = "Claudia Glow"

var bad: int = 0
var shots: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("zdjecia="):
			shots = a.trim_prefix("zdjecia=")
	_texts()
	var job: Dictionary = {}
	var world_seed: int = 0
	var all_hers: bool = true
	var traits: Dictionary = {}
	for w in range(1, 400):
		for offer: Dictionary in JobBoard.generate(w):
			if not String(offer["pickup"]["scene"]).ends_with("/willa.tscn"):
				continue
			var c: Dictionary = offer["client"]
			all_hers = all_hers and c["name"] == NAME and int(c["variant"]) == ClientLines.INFLU and "".join(PedLook.roll(ClientLines.INFLU, int(c["look"]))) == ""
			traits[c["trait"]] = true
			if job.is_empty() and not offer["scrap"]:
				job = JobCatalog.for_crew(offer, 1)
				world_seed = w
		if traits.size() >= 3 and not job.is_empty():
			break
	_ok(not job.is_empty() and all_hers, "klientką willi jest zawsze %s, w swoich kolorach (charaktery: %s)" % [NAME, ", ".join(traits.keys())])
	job["client"]["trait"] = "sknera"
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
	var house: JobHouse = gen.pickup_house
	var me := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = house.global_position + Vector3(0, 40, 0)
	add_child(me)
	me.set_physics_process(false)
	var t: int = 0
	while client.ped() == null and t < 120:
		await _wait(0.25)
		t += 1
	var ped: Pedestrian = client.ped()
	_ok(ped != null and ped._v["name"] == "influ", "wchodzi influ")
	if ped == null:
		get_tree().quit(1)
		return
	var mark: Node3D = house.get_node("Shell/MiejsceKlienta")
	_ok(ped.global_position.distance_to(mark.global_position) < 1.2, "zaczyna w salonie, %.1f m od swojego miejsca" % ped.global_position.distance_to(mark.global_position))
	_ok(house.get_node_or_null("Shell/Karton") != null and house.get_node_or_null("Shell/Influencerka") == null, "w studiu stoi karton, a nie druga influencerka")
	# Sama z telefonem.
	client.set_physics_process(false)
	client._walk.stop(ped)
	client._set_gesture("cross")
	await _wait(2.5)
	var head: Vector3 = ped.global_position + Vector3.UP * ped.head_height() * 0.9
	var phone: SelfiePhone = ped._phone
	var out: float = (phone.global_position - ped.global_position).dot(ped.facing())
	_ok(ped._gest_last == "film" and ped._gest_w > 0.95 and out > 0.22, "nagrywa: telefon %.2f m przed sobą" % out)
	_ok(phone.global_basis.z.normalized().dot((head - phone.global_position).normalized()) > 0.95, "ekran patrzy na nią, obiektyw na ekipę")
	await _shot("1_nagrywa", ped, 0.7)
	var live := house.get_node("Shell/Transmisja") as LiveStream
	var before: float = live.viewers
	client._send("_rpc_say", ["Hejka, kochani!", "happy"])
	_ok(live.viewers > before + 20.0, "transmisja reaguje na jej słowa (%d -> %d)" % [before, live.viewers])
	ped.gesture = "talk_open"
	await _wait(1.2)
	_ok(phone.visible and phone.global_position.distance_to(ped.grip(0).origin) < 0.12, "przy rozmowie telefon zostaje w dłoni")
	await _shot("2_mowi", ped, -0.6)
	# Upadek.
	ped.gesture = ""
	ped.knock(ped.facing() * 2.0, ped.facing() * 40.0, 0.8)
	await _wait(1.0)
	_ok(ped.state == Pedestrian.DOWN and not phone.visible, "leży, telefonu nie ma w ręce")
	await _shot("3_lezy", ped, 0.4)
	t = 0
	while not ped.is_standing() and t < 80:
		await _wait(0.25)
		t += 1
	await _wait(0.3)
	_ok(ped.is_standing() and phone.visible, "wstała po %.1f s i znów ma telefon" % (t * 0.25))
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


## Komplet: nazwy, kolory, zwroty, opowieści, tematy, opinie i liczby dla każdej postaci.
func _texts() -> void:
	var n: int = Pedestrian.VARIANTS.size()
	var sizes: Array = [ClientLines.VOICES, ClientLines.STORY_KEYS.size(), PedLook.NAMES.size(), PedLook.BASE.size(), PedLook.PALETTES.size(), PedLines.TOPICS.size(), PedSocial.TEMPER_SHARE.size(),
			PedSocial.CHASE_SPEED.size(), PedSocial.STRIKE_KNOCK.size(), LootCatalog.VARIANT_NOTICE.size(), JobClient.VOICED.size(), JobClient.STORY.size()]
	_ok(sizes.all(func(k: int) -> bool: return k == n), "%d postaci, wszystkie listy tej samej długości" % n)
	var clients: Array = range(n).filter(func(i: int) -> bool: return float(Pedestrian.VARIANTS[i].get("client_share", 1.0)) > 0.0)   # żul nie ma domu
	_ok(clients.all(func(i: int) -> bool: return ReviewWriter.OPEN.has(i) and ReviewWriter.CLOSE.has(i)), "każdy klient umie napisać opinię")
	var v: int = ClientLines.INFLU
	_ok(Pedestrian.VARIANTS[v]["name"] == "influ" and ClientPersona.names_for(v).has(NAME) and ClientLines.is_female(v), "influ to postać nr %d" % v)
	var drawn: Array = []
	drawn.resize(n)
	drawn.fill(0)
	for id in 4000:
		drawn[Pedestrian.variant_for(id)] += 1
	var lost: Array = range(n).filter(func(i: int) -> bool: return (float(Pedestrian.VARIANTS[i]["share"]) > 0.0) != (drawn[i] > 0))
	_ok(lost.is_empty() and drawn[v] > 120, "każdy rodzaj wypada z losowania, influ to %.1f%% przechodniów %s" % [drawn[v] / 40.0, lost])
	var missing: Array = []
	for key: String in ClientLines.BY_VOICE[ClientLines.JANUSZ]:
		if not (ClientLines.BY_VOICE[v] as Dictionary).has(key):
			missing.append(key)
	for key: String in PedLines.LINES:
		if (PedLines.LINES[key] as Dictionary).has(ClientLines.JANUSZ) and not (PedLines.LINES[key] as Dictionary).has(v) and key != "swat":
			missing.append(key)
	for key: String in ReviewWriter.VOICE_EVENTS[ClientLines.JANUSZ]:
		if not (ReviewWriter.VOICE_EVENTS[v] as Dictionary).has(key):
			missing.append(key)
	_ok(missing.is_empty(), "ma wszystkie kwestie, które ma Janusz %s" % [missing])
	var job: Dictionary = {}
	for w in range(1, 30):
		for offer: Dictionary in JobBoard.generate(w):
			job = offer if job.is_empty() else job
	job["client"] = {"variant": v, "name": NAME, "look": 9, "trait": "gadula"}
	print("   przykład: ", ClientLines.voice((ClientLines.voice_lines(v, "idle", 80.0) as Array).pick_random(), v, RandomNumberGenerator.new(), 80.0))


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
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, what])
	cam.queue_free()


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame


func _ok(ok: bool, text: String) -> void:
	bad += int(not ok)
	print("OK  " if ok else "ŹLE ", text)
