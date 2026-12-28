extends Node
## Influ przez sieć (dwa procesy, prawdziwe zlecenie w Willi Influencerki): ta sama klientka, miejsce, kolory, nagrywanie telefonem,
## kwestia w dymku i na transmisji, rozmowa zaczęta przez gościa, upadek i wstanie - sprawdzają obaj.
## godot --headless --path . --audio-driver Dummy res://tools/preview/influ_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool
var told: Dictionary = {}                ## co host mówi gościowi: nazwa -> wartość
var step: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "InfluNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_influ_net_%s.cfg" % a[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(4.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	if host:
		var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
		await _sec(1.0)
		pc.user_id = 1
		pc.crew_size = 2
		pc._broadcast(1, _villa(), 1, 4242)
	var client: JobClient = null
	var t: int = Time.get_ticks_msec()
	while (client == null or client.ped() == null) and Time.get_ticks_msec() - t < 60000:
		await get_tree().physics_frame
		var found: Array = get_tree().root.find_children("Client", "JobClient", true, false) if Engine.get_physics_frames() % 20 == 0 else []
		client = found[0] if not found.is_empty() else client
	_check("zlecenie i klientka u obu", client != null and client.ped() != null)
	if client == null or client.ped() == null:
		_end()
		return
	var ped: Pedestrian = client.ped()
	var house: JobHouse = client.houses[0]
	var live := house.get_node_or_null("Shell/Transmisja") as LiveStream
	await _sec(1.0)
	_check("to Klaudia Glow w swoich kolorach, w studiu karton", client.client["name"] == "Klaudia Glow" and ped._v["name"] == "influ" and "".join(PedLook.roll(ped.variant, ped.look)) == ""
			and house.get_node_or_null("Shell/Karton") != null and live != null)
	if host:                                 # reszta bez jej własnych pomysłów: stoi i robi, co każe test
		client.set_physics_process(false)
		client._walk.stop(ped)
		client._set_gesture("film")
		await _sec(1.0)
		_tell.rpc("at", ped.global_position)
	else:
		await _until(func() -> bool: return told.has("at"), 40.0)
	await _sec(1.5)
	var gap: float = ped.global_position.distance_to(told["at"])
	_check("stoi w tym samym miejscu (różnica %.2f m)" % gap, gap < 0.15)
	var out: float = (ped._phone.global_position - ped.global_position).dot(ped.facing())
	_check("nagrywa telefonem (%.2f m przed sobą)" % out, ped._gest_last == "film" and ped._gest_w > 0.9 and out > 0.22 and ped._phone.visible)
	# Pączki: gość też poznaje klienta (kiedyś częstować mógł tylko host).
	var hands: GearHands = Net.get_player(multiplayer.get_unique_id()).gear
	hands._aimed = {"item": null, "ped": ped, "player": null, "van": null, "ground": false, "pos": ped.global_position, "from": ped.global_position, "dir": Vector3.FORWARD}
	_check("pączki pasują do klientki", ped.is_client() and hands._packed(1.0)["ped"])
	var before: float = live.viewers         # zanim host ruszy dalej, bo jego kwestia potrafi wyprzedzić gościa
	await _together(1)
	# Mówi: dymek i widzowie transmisji.
	if host:
		client._say_line("Hejka, kochani! Jesteście na lajwie!", "happy")
	await _until(func() -> bool: return client._bubble != null and "Hejka, kochani" in _bubble_text(client._bubble), 5.0)
	_check("dymek: „%s”, widzów %d -> %d" % [_bubble_text(client._bubble), before, live.viewers], "Hejka, kochani" in _bubble_text(client._bubble) and live.viewers > before + 15.0)
	await _together(2)
	# Gość ją zagaduje, host odpowiada za nią.
	var them: Player = null
	for id: int in Net.players:
		if id != 1:
			them = Net.players[id]
	if not host:
		them.global_position = ped.global_position + ped.facing() * 1.3 + Vector3.UP * 0.1
	await _until(func() -> bool: return them.global_position.distance_to(ped.global_position) < 2.2, 6.0)
	if host:
		client._say_t = 0.0
	await _together(3)
	if not host:
		PedestrianManager.instance.social.request_talk(ped, "talk")
	await _until(func() -> bool: return not "Hejka, kochani" in _bubble_text(client._bubble), 6.0)
	_check("zagadana przez gościa odpowiada: „%s”" % _bubble_text(client._bubble).left(60), not "Hejka, kochani" in _bubble_text(client._bubble) and _bubble_text(client._bubble) != "")
	await _together(4)
	# Upadek.
	if host:
		PedestrianManager.instance.knock(ped, ped.facing() * 45.0, 0.8)
	await _until(func() -> bool: return ped.state == Pedestrian.DOWN, 5.0)
	await _sec(0.3)
	_check("przewrócona u obu, telefonu nie ma w ręce", ped.state == Pedestrian.DOWN and not ped._phone.visible)
	await _until(func() -> bool: return ped.is_standing(), 25.0)
	await _sec(0.5)
	_check("wstała u obu i ma telefon", ped.is_standing() and ped._phone.visible)
	await _together(5)
	_end()


## Numer oferty z Willi Influencerki - taki, jaki daje tablica zleceń.
func _villa() -> String:
	for w in range(1, 400):
		for offer: Dictionary in JobBoard.generate(w):
			if String(offer["pickup"]["scene"]).ends_with("/willa.tscn") and not offer["scrap"]:
				return offer["id"]
	return ""


func _bubble_text(b: ClientBubble) -> String:
	return b._text.text if b != null else ""


## Obaj czekają na siebie przed następnym krokiem.
func _together(n: int) -> void:
	_tell.rpc("krok%d" % n, true)
	await _until(func() -> bool: return told.has("krok%d" % n) and step >= n, 40.0)
	await _sec(0.2)


@rpc("any_peer", "call_local", "reliable")
func _tell(what: String, value: Variant) -> void:
	told[what] = value
	if what.begins_with("krok") and not multiplayer.get_remote_sender_id() in [0, multiplayer.get_unique_id()]:
		step = int(what.substr(4))


func _end() -> void:
	print("KONIEC %s, błędów: %d" % ["host" if host else "gość", bad])
	await _sec(1.0)
	get_tree().quit(mini(bad, 1))


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
