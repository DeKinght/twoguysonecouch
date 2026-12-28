extends Node
## Sprzęt przez sieć (dwa procesy w Siedzibie, bez miasta): wszystko robi klient, sprawdzają obaj.
## godot --headless --path . --audio-driver Dummy res://tools/preview/gear_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool
var gear: GearWorld
var them: Player                 ## postać klienta


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "GearNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_gear_net_%s.cfg" % a[0]  # konto gracza zostaje w spokoju
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(1.5)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	await _sec(1.0)
	gear = GearWorld.of(get_tree())
	for id: int in Net.players:
		if id != 1:
			them = Net.players[id]
	var boss: Player = Net.get_player(1)
	_check("dwóch graczy i węzeł sprzętu", Net.players.size() == 2 and gear != null)
	if host:
		boss.global_position = Vector3(10.7, 0.1, 11.0)
	else:
		them.global_position = Vector3(10.7, 0.1, 9.0)
		them.rotation.y = PI
	if host:
		Company.money = 10000
		Company.shop_full = {"pasy": 1, "magnetofon": 1, "folia": 2, "rampa": 1, "hak": 1, "kanapa": 1}
		Company.shop = Company.shop_full.duplicate()
		Company._server_commit()
	await _sec(1.0)

	if not host:
		gear.request("buy", ["pasy"])
		gear.request("buy", ["pasy"])  # druga sztuka: już sprzedane
		gear.request("buy", ["magnetofon"])
		gear.request("hand", [1])
	await _until(func() -> bool: return them.gear.active_id() == "magnetofon", 5.0)
	_check("kieszenie klienta widzą obaj: %s, %s" % [them.gear.slots[0].get("id", "-"), them.gear.active_id()], them.gear.slots[0].get("id", "") == "pasy" and them.gear.active == 1)
	if not host:
		_use({})
	await _until(func() -> bool: return gear.playing().size() == 1, 5.0)
	_check("firma zapłaciła u obu: %d zł, pasów %d" % [Company.money, Company.shop["pasy"]], Company.money == 9150 and Company.shop["pasy"] == 0)
	_check("magnetofon gra u obu", gear.playing().size() == 1)
	if not host:
		gear.request("toss", [them.camera.global_position, Vector3(0, 1, 2)])
	await _until(func() -> bool: return _find("magnetofon") != null, 5.0)
	await _sec(1.0)
	var box: GearItem = _find("magnetofon")
	_check("rzucony leży: y %.2f, dalej gra" % (box.global_position.y if box != null else -9.0), box != null and box.global_position.y < 1.0 and gear.playing().size() == 1)
	# Folia i zdjęcie na czymś z poziomu: tu na samym magnetofonie.
	if not host:
		gear.request("buy", ["folia"])
		await _sec(0.3)
		gear.request("hand", [1])
		await _sec(0.3)
		_use({"item": box.get_path(), "pos": box.global_position})
	await _until(func() -> bool: return box.gear != null and box.gear.foil == 3, 5.0)
	_check("folia u obu", box.gear != null and box.gear.foil == 3)
	# Pasy.
	if not host:
		gear.request("hand", [0])
		await _sec(0.3)
		_use({"player": 1})
	await _until(func() -> bool: return them.gear.buddy == 1, 5.0)
	_check("spięci pasem u obu, siła x%.2f" % them.gear.force_mult(), them.gear.buddy == 1 and boss.gear.buddy == them.get_multiplayer_authority() and them.gear.force_mult() > 1.3)
	await _sec(0.5)
	if not host:
		gear.request("hand", [0])
	await _until(func() -> bool: return them.gear.buddy == 0, 5.0)
	_check("rozpięci", them.gear.buddy == 0 and boss.gear.buddy == 0)
	# Duża rzecz: klient bierze, rozkłada.
	if not host:
		gear.request("hand", [0])
		gear.request("buy", ["rampa"])
	await _until(func() -> bool: return _find("rampa") != null, 5.0)
	var ramp: GearItem = _find("rampa")
	if not host:
		await _sec(0.6)
		var t: int = Time.get_ticks_msec()
		ramp.request_begin_hold(Vector3.ZERO, ramp.global_position)
		while Time.get_ticks_msec() - t < 700:
			ramp.request_update_hold(ramp.global_position)
			await get_tree().physics_frame
		gear.request("deploy", [ramp.get_path(), Vector3(11.5, 0.02, 7.2), true, NodePath()])
	await _until(func() -> bool: return _prop("rampa") != null, 6.0)
	_check("rampa rozłożona u obu", _prop("rampa") != null)
	await _sec(0.5)
	if not host:
		gear.request("fold", [String(_prop("rampa").name)])
	await _until(func() -> bool: return _prop("rampa") == null and _find("rampa") != null, 5.0)
	_check("rampa złożona u obu", _prop("rampa") == null and _find("rampa") != null)
	# Hak na kumplu (host staje kawałek dalej, bo z bliska nie ma czego ciągnąć).
	if host:
		boss.global_position = Vector3(10.7, 0.1, 11.4)
	else:
		them.global_position = Vector3(10.7, 0.1, 8.6)
	await _sec(0.8)
	if not host:
		gear.request("buy", ["hak"])
		await _sec(0.3)
		gear.request("hand", [1])
		await _sec(0.3)
		_use({"from": them.camera.global_position, "dir": (boss.global_position + Vector3.UP * 0.8 - them.camera.global_position).normalized()})
	await _until(func() -> bool: return gear.is_hooked(them.get_multiplayer_authority()), 5.0)
	_check("hak trzyma hosta", gear.is_hooked(them.get_multiplayer_authority()))
	var far: float = boss.global_position.distance_to(them.global_position)
	if not host:
		gear.request("reel", [1.0])
	await _sec(1.5)
	_check("host przyciągnięty: %.1f -> %.1f m" % [far, boss.global_position.distance_to(them.global_position)], boss.global_position.distance_to(them.global_position) < far - 0.25)
	if not host:
		gear.request("unhook")
	await _until(func() -> bool: return not gear.is_hooked(them.get_multiplayer_authority()), 5.0)
	# Przebranie.
	if not host:
		gear.request("hand", [1])
		gear.request("toss", [them.camera.global_position, Vector3(0, 0, 1)])
		await _sec(0.3)
		gear.request("hand", [0])
		gear.request("toss", [them.camera.global_position, Vector3(0, 0, 1)])
		await _sec(0.4)
		for i in 2:
			if them.gear.slots[i].is_empty():
				continue
			if them.gear.active != i:
				gear.request("hand", [i])
				await _sec(0.3)
			gear.request("toss", [them.camera.global_position, Vector3(0, 0, 1)])
			await _sec(0.3)
		gear.request("buy", ["kanapa"])
		await _sec(0.3)
		gear.request("hand", [0])
		await _sec(0.3)
		_use({})
	await _until(func() -> bool: return them.gear.couch != null, 6.0)
	_check("klient jest kanapą u obu", them.gear.couch != null and not them.visible)
	await _sec(1.0)
	if not host:
		gear.request("hand", [0])
	await _until(func() -> bool: return them.gear.couch == null, 5.0)
	_check("i już nie jest", them.gear.couch == null and them.visible)
	# Klip z kasku.
	HelmetCam.best = {}
	await _sec(0.7)
	if not host:
		var frames: Array[PackedByteArray] = []
		for i in 40:
			var b := PackedByteArray()
			b.resize(6000)
			frames.append(b)
		gear.share_clip(200.0, multiplayer.get_unique_id(), "Wazon", frames)
	await _until(func() -> bool: return (HelmetCam.best.get("frames", []) as Array).size() == 40, 8.0)
	_check("klip z kasku u obu: %d klatek" % (HelmetCam.best.get("frames", []) as Array).size(), (HelmetCam.best.get("frames", []) as Array).size() == 40)
	# Klient wychodzi z gry przebrany za kanapę i w kominiarce: jedno i drugie zostaje ekipie, a kanapa bez człowieka znika.
	if host:
		them.gear.body = ["balaclava"]
	else:
		await _sec(6.0)   # host ma jeszcze odebrać klip
		if them.gear.active_id() != "kanapa":
			gear.request("hand", [0])
			await _until(func() -> bool: return them.gear.active_id() == "kanapa", 4.0)
		_use({})
	await _until(func() -> bool: return is_instance_valid(them) and them.gear.couch != null, 16.0)
	_check("klient znowu jest kanapą", is_instance_valid(them) and them.gear.couch != null)
	if host:
		boss.gear.buddy = them.get_multiplayer_authority()
		await _until(func() -> bool: return Net.players.size() == 1, 12.0)
		await _sec(0.5)
		var ghosts: Array = gear.get_children().filter(func(n: Node) -> bool: return n is GearItem and (n as GearItem).rider != 0 and not (n as GearItem)._destroyed)
		_check("po wyjściu klienta: kominiarka i przebranie na ziemi, bez kanapy-widma, pas rozpięty",
				_find("balaclava") != null and _find("kanapa") != null and ghosts.is_empty() and boss.gear.buddy == 0)
	else:
		await _sec(1.0)
	print("WYNIK %s: %s" % [a[0], "OK" if bad == 0 else "BŁĘDY: %d" % bad])
	get_tree().quit(bad)


## Klient używa rzeczy z ręki (to samo, co wysyła GearHands).
func _use(extra: Dictionary) -> void:
	var c: Camera3D = them.camera
	var a: Dictionary = {"item": NodePath(), "van": NodePath(), "ped": false, "player": 0, "ground": false, "pos": them.global_position, "from": c.global_position, "dir": -c.global_basis.z, "power": 1.0}
	a.merge(extra, true)
	gear.request("use", [a])


func _find(id: String) -> GearItem:
	for n: Node in gear.get_children():
		if n is GearItem and (n as GearItem).id() == id and not (n as GearItem)._destroyed:
			return n as GearItem
	return null


func _prop(kind: String) -> GearProp:
	for n: Node in gear.get_children():
		if n is GearProp and (n as GearProp).kind == kind and not n.is_queued_for_deletion():
			return n as GearProp
	return null


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + text)
	if not ok:
		bad += 1
