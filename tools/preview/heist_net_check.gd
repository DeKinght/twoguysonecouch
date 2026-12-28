extends Node
## Nocne włamanie we dwóch przez sieć (dwa procesy): gość otwiera drzwi, domownik wstaje u obu, kajdanki, koniec nocy.
## godot --headless --path . res://tools/preview/heist_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool
var level: Node
var result: Dictionary = {}


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "HeistNetCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 40.0)
		await _sec(1.0)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(3.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.has_method("_start_session"), 60.0)
	level = get_tree().current_scene
	await _until(func() -> bool: return Net.players.size() == 2, 30.0)
	_check("dwóch graczy", Net.players.size() == 2)
	var id: int = multiplayer.get_unique_id()
	var mate: int = Net.players.keys().filter(func(p: int) -> bool: return p != id)[0]
	var guest: int = mate if host else id
	var pc: JobComputer = level.find_children("*", "JobComputer", true, false)[0]
	if host:
		Company.night_done = false
		pc.user_id = 1
		pc.request_heist(HeistCatalog.contracts(maxi(1, pc.board_seed))[0]["id"])
	await _until(func() -> bool: return HeistSession.live != null and is_instance_valid(HeistSession.live), 60.0)
	var h: HeistSession = HeistSession.live
	_check("włamanie zaczęte u obu", h != null and pc.is_heist())
	if h == null:
		get_tree().quit(1)
		return
	var o: HomeOwner = h.owners[0]
	await _until(func() -> bool: return o.sleeping() and o.ped() != null and o.ped().rest_on != null, 40.0)
	_check("domownik leży w łóżku (stan %d)" % o.state, o.sleeping() and o.ped() != null and o.ped().rest_on == o.bed)
	var locks: Array = h.target["doors"].map(func(n: String) -> HeistLock: return (h.house.find_child(n, true, false) as Door).lock)
	_check("dom: %s, zamków %d, skrytek %d, sejf %s" % [h.job["title"], locks.size(), h.spots.size(), h.safe() != null], locks.size() >= 2 and locks[0].locked)
	var lock: HeistLock = locks[0]
	var me := Net.get_player(id)
	if host:
		var gear := GearWorld.of(get_tree())
		for thing: String in ["balaclava", "gloves"]:
			gear.server_give(Net.get_player(guest), thing)
			Net.get_player(guest).gear.active = 0
			Net.get_player(guest).gear.server_dress()
	else:
		me.global_position = lock.global_position + Vector3(0, 0.1, -0.8)
		await _sec(1.5)
		h.request("unlock", lock.get_path(), ["lockpick"])
	await _until(func() -> bool: return not lock.locked, 15.0)
	_check("gość otworzył zamek, widać u obu", not lock.locked)
	await _until(func() -> bool: return "gloves" in Net.get_player(guest).gear.body, 6.0)
	_check("gość w kominiarce i rękawiczkach u obu: %s" % [Net.get_player(guest).gear.body], Net.get_player(guest).gear.wears("balaclava") and Net.get_player(guest).gear._worn.has("balaclava"))
	await _sec(2.0)
	if not host:                                          # gość krzyczy przy łóżku, czujność liczy host, a widać ją u obu
		me.toggle_noclip()
		me.global_position = o.bed.global_position + Vector3(1.2, 0.3, 0)
		await _sec(1.0)
		Voice.mic = LoudMic.new()
	await _until(func() -> bool: return h.last_noise == "wasze krzyki" and h.alert > 0.2, 8.0)
	_check("krzyk gościa słychać u obu (czujność %.2f)" % h.alert, h.last_noise == "wasze krzyki" and h.alert > 0.2)
	if not host:
		Voice.mic = VoiceMic.new()
		me.global_position = lock.global_position + Vector3(0, 0.1, -0.8)      # z powrotem na dwór, zanim domownik go zobaczy
		me.toggle_noclip()
	if host:
		HeistSession.noise(o.bed.global_position + Vector3(1.5, 0, 0), 1.6, "gong")
	await _until(func() -> bool: return o.state == HomeOwner.LOOK, 10.0)
	await _sec(0.7)
	_check("domownik wstał u obu (stan %d)" % o.state, not o.sleeping() and o.ped().rest_on == null)
	if host:
		h._send("_rpc_entered", [400.0])
		var walk: Pedestrian = PedestrianManager.instance._spawn(PedestrianManager.instance.graph.nearest(h.house.global_position))
		walk.busy = true
		walk.pause_t = 60.0
		h.street._susp[walk.id] = 0.9
		h.street._mark(walk.id, HeistStreet.STARE)
	await _until(func() -> bool: return int(h.street.worst()[0]) == HeistStreet.STARE and h.night > 0.0, 10.0)
	_check("świadek i czas do świtu u obu (%s)" % HeistSession.clock(h.left), int(h.street.worst()[0]) == HeistStreet.STARE and h.left > 300.0 and h.left <= 400.0)
	if host:
		h.left -= 90.0   # tak rozjeżdżał się zegar na wolniejszym komputerze
		await _sec(HeistSession.CLOCK_EVERY + 1.0)
	await _until(func() -> bool: return h.left < 310.0, HeistSession.CLOCK_EVERY + 1.0)
	_check("zegar gościa idzie za hostem (%s)" % HeistSession.clock(h.left), h.left < 310.0 and h.left > 280.0)
	await _sec(1.0)
	if host:
		h._send("_rpc_cuff", [guest, true])
	await _until(func() -> bool: return Net.get_player(guest).cuffed, 8.0)
	_check("gość skuty liną u obu", Net.get_player(guest).cuffed and h.cuffed.has(guest))
	await _sec(1.5)
	if host:
		h._send("_rpc_cuff", [guest, false])
	await _until(func() -> bool: return not Net.get_player(guest).cuffed, 8.0)
	_check("uwolniony u obu", not Net.get_player(guest).cuffed)
	if host:
		h.left = 1.0
		h._send("_rpc_morning", [])
	await _until(func() -> bool: return h.morning >= 0.0, 10.0)
	_check("świt u obu", h.morning >= 0.0 and h.left <= 0.0)
	pc.job_finished.connect(func(r: Dictionary) -> void: result = r) if pc.has_signal("job_finished") else null
	me.request_knockdown(Vector3(1.0, 1.5, 0.5), 5.0)      # obaj leżą, gdy policja kończy noc
	await _sec(1.5)
	if host:
		pc.server_heist_over(true)
	await _until(func() -> bool: return pc.accepted_job == "" and (HeistSession.live == null or not is_instance_valid(HeistSession.live)), 20.0)
	_check("koniec nocy u obu", pc.accepted_job == "" and (HeistSession.live == null or not is_instance_valid(HeistSession.live)))
	await _sec(3.0)
	_check("po areszcie stoi przed komputerem (%.1f m, leży: %s)" % [me.global_position.distance_to(pc.global_position), me.is_down()],
			me.global_position.distance_to(pc.global_position) < 3.0 and not me.is_down() and me.is_on_floor())
	await _until(func() -> bool: return Company.night_done, 6.0)
	_check("noc odhaczona, uwaga policji %d" % Company.heat, Company.night_done and Company.heat > 0)
	print("WYNIK %s, błędów: %d" % ["host" if host else "gość", bad])
	await _sec(2.0)
	get_tree().quit(mini(bad, 100))


## Czas prawdziwy, nie gry: na obciążonym komputerze gra jednego z graczy zwalnia i host uciekałby gościowi.
func _sec(s: float) -> void:
	var end: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _until(what: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _check(text: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", text)
	bad += int(not ok)


## Udawany mikrofon gracza, który bez przerwy krzyczy.
class LoudMic extends VoiceMic:
	func start(_device: String) -> bool:
		return true

	func stop() -> void:
		pass

	func is_open() -> bool:
		return true

	func take_effort() -> float:
		return 10.0
