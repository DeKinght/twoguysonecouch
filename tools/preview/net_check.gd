extends Node
## Dwóch graczy przez sieć (dwa procesy): wspólny rzut, podanie, numery i drzwi od strony klienta.
## godot --headless --path . --fixed-fps 60 res://tools/preview/net_check.tscn -- host|join <port>
## (bez --fixed-fps, jeśli procesy mają iść równo z zegarem)

var bad: int = 0
var host: bool
var level: Node
var seen: Array = []


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "NetCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	if host:
		print("host: ", Net.host_game(int(a[1])))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 40.0)
		await _sec(1.0)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(3.0)
		print("join: ", Net.join_game("127.0.0.1", int(a[1])))
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.has_method("_start_session"), 60.0)
	level = get_tree().current_scene
	await _until(func() -> bool: return Net.players.size() == 2, 30.0)
	_check("dwóch graczy", Net.players.size() == 2)
	var id: int = multiplayer.get_unique_id()
	var mate: int = Net.players.keys().filter(func(p: int) -> bool: return p != id)[0]
	var hats: Array = ["2b6fd0", "f070ac"] if host else ["f070ac", "2b6fd0"]  # [mój, kumpla]
	Settings.look = WorkerLook.clean({"hat": hats[0], "shirt": WorkerOutfit.Pattern.HAWAII})  # bez zapisu do ustawień
	if host:
		Net._share_looks()
	else:
		Net._rpc_register_look.rpc_id(1, Settings.look)
	await _until(func() -> bool: return Net.look_of(mate)["hat"] == hats[1], 10.0)
	await _sec(0.2)
	var worn: Dictionary = Net.get_player(mate).get_model()._outfit._worn
	_check("widać strój kumpla", worn["hat_color"] == Color(hats[1]) and worn["shirt_pattern"] == WorkerOutfit.Pattern.HAWAII)
	if not host:
		Company.request_wallpaper("kosmos")
	await _until(func() -> bool: return Company.wallpaper() == "kosmos", 10.0)
	_check("tapeta od gościa u obu", Company.wallpaper() == "kosmos")
	if host:
		var pc: JobComputer = level.find_children("*", "JobComputer", true, false)[0]
		var pick: Dictionary = pc.offers()[0]
		for offer: Dictionary in pc.offers():      # najlepiej dom, w którym coś leży w szufladzie
			if offer.get("loot", []).any(func(lt: Dictionary) -> bool: return int(lt["in"]) >= 0):
				pick = offer
		pc._broadcast(0, pick["id"], 1, 7)
	await _until(func() -> bool: return StuntWatch.of(get_tree()) != null, 60.0)
	var stunts := StuntWatch.of(get_tree())
	_check("sesja jest", stunts != null)
	if stunts == null:
		get_tree().quit(1)
		return
	print("  zakłady: ", stunts.dares)
	stunts.stunt.connect(func(e: Dictionary) -> void:
		seen.append(e["id"])
		print("  numer %s, gracz %d, +%d zł, x%.1f" % [e["text"], e["peer"], e["pay"], e["mult"]]))
	await _sec(6.0)
	var session := stunts.get_parent() as JobSession
	var items: Array[Grabbable] = session.live_items()
	var item: Grabbable = items[0]
	var other: Grabbable = items[1]
	if host:
		var pad := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(60, 1, 60)
		cs.shape = box
		pad.add_child(cs)
		level.add_child(pad)
		pad.global_position = Vector3(0, 80, 0)
		for it: Grabbable in [item, other]:
			it.freeze = false
			it.linear_velocity = Vector3.ZERO
			it.global_transform = Transform3D(Basis.IDENTITY, Vector3(4.0 if it == other else 0.0, 81.5, 0))
			it.mass = 40.0
			it.durability = 100.0    # wylosowany wazon rozbiłby się przy rzucie
			it.gravity_scale = 0.0
			it.sleeping = false
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	await _until(func() -> bool: return item.global_position.y > 78.0, 10.0)
	# Wspólny rzut: obaj łapią i rzucają prawie razem.
	item.request_begin_hold(Vector3.ZERO, item.global_position)
	var both: Array = [false]
	await _until(func() -> bool:
		item.request_update_hold(item.global_position)
		both[0] = both[0] or item.holder_count == 2
		return both[0], 30.0)
	for k in 10:         # drugi też musi to zobaczyć
		item.request_update_hold(item.global_position)
		await get_tree().physics_frame
	_check("trzymają obaj", both[0])
	# Klient obraca wspólnie trzymaną rzecz (R + mysz), potem bierze zamach - host ma to widzieć.
	var goal := Quaternion(Vector3.UP, PI * 0.5)
	var turned: Array = [false]
	await _until(func() -> bool:
		item.request_update_hold(item.global_position, Grabbable.LOOSE if host else goal)
		turned[0] = turned[0] or item.global_basis.get_rotation_quaternion().angle_to(goal) < 0.25
		return turned[0], 12.0)
	_check("klient obrócił wspólną rzecz", turned[0])
	if not host:
		item.request_windup(true)
	var wound: Array = [false]
	var t0: int = Time.get_ticks_msec()
	await _until(func() -> bool:
		item.request_update_hold(item.global_position)
		wound[0] = wound[0] or item.winding == 1
		return wound[0] and Time.get_ticks_msec() - t0 > 1500, 6.0)
	_check("widać zamach kumpla", wound[0])
	if host:
		item.gravity_scale = 1.0
	item.request_throw(Vector3(0, 0.45, -1), 1.0)
	await _until(func() -> bool: return "throw" in seen, 12.0)
	_check("wspólny rzut widzą obaj: %s, razem: %d" % [seen, stunts.counts.get("duo", 0)], "throw" in seen and int(stunts.counts.get("duo", 0)) == 1)
	await _sec(2.0)
	# Podanie: host rzuca, klient łapie.
	if host:
		other.gravity_scale = 0.6
		other.request_begin_hold(Vector3.ZERO, other.global_position)
		await _sec(1.5)
		other.request_throw(Vector3(0, 0.6, -1), 1.0)
	else:
		await _until(func() -> bool: return other.global_position.z < -3.0, 8.0)
		other.request_begin_hold(Vector3.ZERO, other.global_position)
	await _until(func() -> bool: return "pass" in seen, 6.0)
	_check("podanie: %s" % ("pass" in seen), "pass" in seen)
	_check("premia taka sama u obu: %d zł, combo x%.1f" % [stunts.total, stunts.mult()], stunts.total > 0)
	# (Nie wejściowe - te otwiera też sam klient zlecenia.) Klient otwiera drzwi - otwierają się od niego, u obu na tę samą stronę.
	var doors: Array = level.world.pickup_house.find_children("*", "Door", true, false).filter(func(d: Node) -> bool: return (d as Door).sound == null)
	var inner: Array = doors.filter(func(d: Node) -> bool: return not String(d.name) in ["DrzwiWejsciowe", "Wejscie"])
	var door: Door = (inner if not inner.is_empty() else doors)[0]
	if not host:
		me.global_position = door.to_global(Vector3(1.0, 0.0, 0.5))
		await _sec(0.5)
		door.interact()
	await _until(func() -> bool: return door.is_open, 8.0)
	await _sec(1.0)
	_check("drzwi otwarte przez klienta, strona %d (%s, %s)" % [int(door.swing), door.name, level.world.pickup_house.name], door.is_open)
	# Rzecz do zabawy w domu: gość gasi światło, u obu gasną te same lampy.
	var toy: HouseToy = level.world.pickup_house.find_children("*", "HouseToy", true, false).filter(func(n: Node) -> bool: return (n as HouseToy).kind == "swiatlo")[0]
	if not host:
		toy.interact()
	await _until(func() -> bool: return toy.off, 8.0)
	var lamp := toy.get_parent().get_node(NodePath(toy.lamps[0])) as OmniLight3D
	_check("światło zgaszone przez gościa u obu", toy.off and not lamp.visible)
	# Szuflada: gość otwiera i wyjmuje drobiazg, host widzi to samo.
	var hidden: Array = level.world.pickup_house.loot.filter(func(it: Grabbable) -> bool: return it.stowed != null)
	if hidden.is_empty():
		print("  (w tym domu nic nie leży w szufladzie)")
	else:
		var small: Grabbable = hidden[0]
		var store: Storage = small.stowed
		var part: int = small.stow_part
		_check("drobiazg schowany", not small.visible)
		if not host:
			await _sec(0.5)
			store.aimed = part
			store.interact()
		await _until(func() -> bool: return store.is_open(part), 8.0)
		await _sec(0.8)
		_check("szuflada otwarta przez gościa u obu, widać: %s" % small.item_name, store.is_open(part) and small.visible)
		if not host:
			await _sec(0.5)
			small.request_begin_hold(Vector3.ZERO, small.global_position)
		var up: Vector3 = small.global_position + Vector3.UP * 0.6
		var out: Array = [false]
		await _until(func() -> bool:
			if not host:
				small.request_update_hold(up)
			out[0] = out[0] or (small.stowed == null and small.global_position.y > up.y - 0.35)
			return out[0], 8.0)
		_check("drobiazg w rękach gościa u obu", out[0])
		# Do kieszeni i na podłogę: gość chowa, przewraca się, a rzecz wypada u obu.
		var tracker := LootTracker.of(get_tree())
		var guest_id: int = id if not host else mate
		var owner_ := (get_tree().get_first_node_in_group("job") as JobSession).client()
		if host and owner_ != null:
			owner_.set_physics_process(false)      # klient ma nie przyłapać - tu chodzi o samą kieszeń
		if not host:
			small.request_end_hold()
			await _sec(0.6)
			tracker.request_pocket(String(small.name), 0)
			await _sec(LootCatalog.POCKET_TIME + 0.2)
			tracker.request_pocket(String(small.name), 2)
		await _until(func() -> bool: return tracker.count_of(guest_id) == 1, 10.0)
		await _sec(0.3)
		_check("w kieszeni gościa u obu", small.pocket_of == guest_id and not small.visible)
		if host and owner_ != null:
			owner_.set_physics_process(true)
		if not host:
			await _sec(0.8)
			me.request_knockdown(Vector3(0, 1, 0), 1.5)
		await _until(func() -> bool: return tracker.count_of(guest_id) == 0, 10.0)
		await _sec(0.5)
		_check("wypadło z kieszeni u obu", small.pocket_of == 0 and small.visible)
		await _until(func() -> bool: return not Net.get_player(guest_id).is_down(), 8.0)
		await _sec(1.5)       # wstaje
	# Siedziba: gość siada na kanapie i rzuca piłką - widzi to też host.
	var sofa: HqGadget = level.get_node("OfficeRoom").get_children().filter(func(n: Node) -> bool: return n is HqGadget and (n as HqGadget).kind == "kanapa")[0]
	if not host:
		me.global_position = sofa.global_position + Vector3(1.2, 0.0, 0.0)
		me.global_position.y = 0.1
		await _sec(0.6)
		sofa.interact()
	var guest: Player = me if not host else Net.get_player(mate)
	await _until(func() -> bool: return sofa.on and guest.emotes.current == "siad", 8.0)
	_check("gość siedzi na kanapie u obu", sofa.on and guest.emotes.current == "siad")
	var ball: Grabbable = level.get_tree().get_nodes_in_group("home_things").filter(func(n: Node) -> bool: return (n as Grabbable).item_name == "Basketball")[0]
	var from: Vector3 = ball.global_position
	if not host:
		await _sec(1.0)
		ball.request_begin_hold(Vector3.ZERO, ball.global_position)
	var lifted: Array = [false]
	await _until(func() -> bool:
		if not host:
			ball.request_update_hold(from + Vector3.UP * 0.8)
		lifted[0] = lifted[0] or ball.global_position.y > from.y + 0.4
		return lifted[0], 10.0)
	_check("piłka z garażu w rękach gościa u obu", lifted[0])
	await _sec(1.0)
	print("WYNIK %s: %s" % [a[0], "OK" if bad == 0 else "BŁĘDY: %d" % bad])
	await _sec(3.0 if host else 0.5)
	get_tree().quit(bad)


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
