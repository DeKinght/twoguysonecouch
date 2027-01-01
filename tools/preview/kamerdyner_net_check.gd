extends Node
## Kamerdyner przez sieć (dwa procesy, prawdziwe zlecenie w nawiedzonym dworze): drzemka na stojąco, ukłon, prąd, odpadająca dłoń
## i zwarcie z upadkiem wyglądają u gościa tak samo jak u hosta.
## godot --headless --path . --audio-driver Dummy res://tools/preview/kamerdyner_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool
var told: Dictionary = {}                ## co host mówi gościowi: nazwa -> wartość
var step: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "KamerdynerNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_kamerdyner_net_%s.cfg" % a[0]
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
		pc._broadcast(1, JobBoard.test_id(5, "stary_dwor"), 1, 4242)
	var client: JobClient = null
	var t: int = Time.get_ticks_msec()
	while (client == null or client.ped() == null) and Time.get_ticks_msec() - t < 60000:
		await get_tree().physics_frame
		var found: Array = get_tree().root.find_children("Client", "JobClient", true, false) if Engine.get_physics_frames() % 20 == 0 else []
		client = found[0] if not found.is_empty() else client
	_check("zlecenie i klient u obu", client != null and client.ped() != null)
	if client == null or client.ped() == null:
		_end()
		return
	var ped: Pedestrian = client.ped()
	var b: Butler = ped.butler
	_check("Mortimer: %s, nr %d" % [client.client["name"], client.ped_id], ped._v["name"] == "kamerdyner" and b != null and String(client.client["name"]).begins_with("Mortimer"))
	_check("ma pozy do wstawania", Pedestrian.refs.has(ped.variant))
	var act: ButlerAct = client.butler
	_check("numery prowadzi tylko host", (act != null) == host)
	# Śpi, zanim ktoś przyjdzie.
	await _until(func() -> bool: return ped.gesture == "sleep", 20.0)
	await _sec(2.0)
	print("     gest=%s drzemka=%.2f stan=%d klatki/s=%d" % [ped.gesture, b._nap, ped.state, Engine.get_frames_per_second()])
	_check("śpi na stojąco u obu", ped.gesture == "sleep" and b._nap > 0.9 and b.asleep())
	await _together(1)
	if host:
		client.set_physics_process(false)     # dalej rusza się tylko na polecenie testu
		act.wake(false)
		client._walk.stop(ped)
		await _sec(0.5)
		client._send("_rpc_gesture", ["bow"])
		ped.gesture = "bow"
	await _until(func() -> bool: return ped._clip == "Formal_Bow", 5.0)
	_check("kłania się (%s)" % ped._clip, ped._clip == "Formal_Bow")
	await _sec(5.0)
	_check("i staje prosto, choć gest trwa (%s)" % ped._clip, ped._clip == Pedestrian.CLIP_IDLE)
	await _together(2)
	if host:
		client._send("_rpc_gesture", ["shock"])
		ped.gesture = "shock"
	await _until(func() -> bool: return b.live(), 5.0)
	await _sec(1.0)
	_check("pod prądem u obu (%s)" % ped._clip, ped._clip == "Electrocution_Reaction")
	await _together(3)
	# Dłoń: odpada, leży w tym samym miejscu, wraca.
	if host:
		client._send("_rpc_gesture", [""])
		ped.gesture = ""
		for i in 20:
			act._wait.clear()
			act.lose_hand(ped, 0.0)
		_tell.rpc("dłoń", act._hand_at)
	await _until(func() -> bool: return told.has("dłoń") and b.hand_off, 10.0)
	await _sec(1.0)
	_check("dłoń leży na podłodze %.2f m od miejsca, które podał host" % (b._hand.global_position.distance_to(told["dłoń"]) if b._hand != null else 99.0),
			b.hand_off and b._hand.visible and b._hand.global_position.distance_to(told["dłoń"]) < 0.25 and ped.skeleton.get_bone_pose_scale(b._wrist).x < 0.1)
	await _together(4)
	if host:
		act._give_back()
	await _until(func() -> bool: return not b.hand_off, 5.0)
	await _sec(1.0)
	_check("i wraca na nadgarstek", not b._hand.visible and ped.skeleton.get_bone_pose_scale(b._wrist).x > 0.9)
	await _together(5)
	# Zwarcie: trzęsie nim i pada sam.
	if host:
		client.set_physics_process(true)
		client._set_mood(40.0)
		act._wait.clear()
		act._busy = 0.0
		act.short_out()
	await _until(func() -> bool: return ped.state == Pedestrian.DOWN, 12.0)
	_check("zwarcie: pada u obu", ped.state == Pedestrian.DOWN)
	await _until(func() -> bool: return ped.is_standing(), 25.0)
	await _sec(1.0)
	_check("wstaje w dobrym humorze (%.0f)" % client.mood, ped.is_standing() and client.mood > 50.0)
	await _together(6)
	_end()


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
