extends Node3D
## Sklep w pokoju z bojlerem: losowanie dostawy, miejsca na towar i dojście do niego, zakup, odmowy, zapis sprzętu ekipy, kurier, sprzęt na pace.
## gear_shop_check.tscn [-- katalog] (z katalogiem i oknem także zdjęcia).

const SAVE: String = "user://test_gear_shop.cfg"

var bad: int = 0
var level: Node
var me: Player
var gear: GearWorld
var _floor: Dictionary = {}       ## pola sklepu, na które da się wejść
var _stand: Dictionary = {}       ## id -> skąd widać towar


## To, co bywa na regale w Siedzibie (bez narzędzi z darkwebu).
func _legal() -> Array:
	return GearCatalog.ITEMS.keys().filter(func(id: String) -> bool: return not GearCatalog.ITEMS[id].get("black", false))


func _ready() -> void:
	Company.save_path = SAVE
	DirAccess.remove_absolute(SAVE)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	var seen: Dictionary = {}
	var before: Dictionary = {}
	for i in 2000:
		before = GearCatalog.roll_stock(before)
		if before.size() != 21 or not before.has("wytrych"):
			_check("21 rodzajów w dostawie, wytrych zawsze", false)
			break
		for id: String in before:
			seen[id] = int(seen.get(id, 0)) + 1
	print("   ile razy na 2000 dostaw: ", seen)
	_check("każda rzecz się trafia", seen.size() == _legal().size())

	await _open()
	var rack := get_tree().get_first_node_in_group("gear_rack") as GearRack
	_check("nowa firma ma towar w sklepie", Company.shop_full.size() == 21 and rack._slots.size() == 21)
	# Wszystkie rodzaje naraz mieszczą się na półkach.
	_stock(GearCatalog.ITEMS.keys(), 1)
	for id: String in GearCatalog.ITEMS:
		if rack.spot(id) == Vector3.INF:
			_check("miejsce na regale: " + id, false)
	# Najciaśniejsza możliwa dostawa: po 3 sztuki jednorazowych.
	var lost: Dictionary = {}
	for i in 300:
		var roll: Dictionary = GearCatalog.roll_stock()
		for id: String in roll:
			roll[id] = 3 if int(GearCatalog.info(id)["uses"]) == 1 else 1
		var put: Dictionary = GearRack.plan(roll, i)
		var on_show: Array = put["hook"].values() + put["floor"].values() + put["wall"].values()
		for row: Array in put["shelf"].values():
			for e: Array in row:
				on_show.append(e[0])
		for id: String in roll:
			if on_show.count(id) != 1:
				lost[id] = int(lost.get(id, 0)) + 1
	_check("300 dostaw: wszystko ma swoje miejsce %s" % str(lost), lost.is_empty())
	await _reach(rack)

	_stock(["folia", "rampa", "hak", "klej"], 2)
	Company.money = 1000
	await _at("folia")
	_check("pod celownikiem: %s" % _seen(), _seen().begins_with("Kup: Folia"))
	await _shot("folia")
	me.interactor.looked_at.interact()
	await _sec(0.2)
	_check("folia w kieszeni za 60 zł, została 1", me.gear.slots[0].get("id", "") == "folia" and Company.money == 940 and Company.shop["folia"] == 1)
	gear.request("buy", ["hak"])
	_check("na hak nie stać", Company.money == 940 and me.gear.slots[1].is_empty())
	gear.request("buy", ["magnetofon"])
	_check("czego nie ma, nie da się kupić", Company.money == 940)
	gear.request("buy", ["klej"])
	gear.request("buy", ["klej"])
	_check("pełne kieszenie: bez płacenia", Company.money == 660 and Company.shop["klej"] == 1)
	Company.money = 5000
	gear.request("buy", ["folia"])
	me.gear.server_clear(0)
	gear.request("buy", ["folia"])
	_check("półka pusta", Company.shop["folia"] == 0 and Company.money == 4940)
	me.global_position = Vector3(0, 0.1, 5)
	await _sec(0.1)
	gear.request("buy", ["rampa"])
	_check("z daleka się nie kupi", Company.money == 4940)
	Company._server_commit()
	await _at("rampa")
	gear.request("buy", ["rampa"])
	await _sec(1.2)
	var ramp: GearItem = _find("rampa")
	_check("rampa przed graczem za 750 zł", ramp != null and Company.money == 4190)
	await _shot("rampa")

	# Duży zakup staje w wolnym miejscu pokoju, a nie za ścianą ani w regale (klient stoi do nich nosem).
	var stuck: Array[String] = []
	for s in 4:
		Company.shop_seed = s
		_stock(_legal().filter(func(id: String) -> bool: return GearCatalog.is_big(id) and id != "rampa"), 1)
		await _sec(0.1)
		for id: String in Company.shop_full:
			Company.money = 9000
			await _at(id)
			gear.request("buy", [id])
			var it: GearItem = _find(id)
			if it == null or gear._in_wall(it.global_position, it.size * 0.94, it.global_basis.orthonormalized()) or not AABB(Vector3(9.6, 0, 5.3), Vector3(4.1, 2.8, 6.9)).has_point(it.global_position):
				stuck.append("%s %s" % [id, "brak" if it == null else "%.1v" % it.global_position])
			gear.server_remove(it)
			await _sec(0.1)
	_check("duże zakupy stają w pokoju, w wolnym miejscu, poza: %s" % str(stuck), stuck.is_empty())
	_stock(["folia", "rampa", "hak", "klej"], 1)

	# Zapis i powrót do Siedziby.
	me.gear.server_clear(0)
	await _sec(2.6)
	var at: Vector3 = ramp.global_position
	_check("spis: %s" % str(Company.kit.map(func(d: Dictionary) -> String: return "%s/%d" % [d["id"], d["uses"]])), Company.kit.size() == 2)
	var stock: Dictionary = Company.shop.duplicate()
	level.queue_free()
	await _sec(0.3)
	await _open()
	await _sec(1.0)
	_check("po powrocie ten sam towar", Company.shop == stock.merged({"wytrych": 1}))
	_check("rampa leży tam, gdzie leżała", _find("rampa") != null and _find("rampa").global_position.distance_to(at) < 0.3)
	_check("klej z kieszeni czeka na ziemi, 5 użyć", _find("klej") != null and int(_find("klej").data["uses"]) == 5)
	_check("i dalej tylko dwie rzeczy", gear.kit(gear.at_home).size() == 2)

	# Koniec zlecenia: kurier, jednorazówka przepada, sprzęt na pace wraca z autem.
	var van := level.get_node("Van") as Van
	Company.money = 1000
	gear.server_spawn({"id": "wozek", "uses": 0}, Transform3D(Basis(), Vector3(200, 1, 0)))
	gear.server_spawn({"id": "folia", "uses": 1}, Transform3D(Basis(), Vector3(205, 1, 0)))
	var load_ := Grabbable.new()
	var shape := BoxMesh.new()
	var pm := PackedScene.new()
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	pm.pack(mi)
	mi.free()
	load_.model = pm
	add_child(load_)
	load_.global_position = Vector3(210, 1, 0)
	gear.tell("wheels", [load_.get_path(), "deska"])
	van.freeze = true
	van.global_position = Vector3(100, 0.5, 0)
	var on_board: GearItem = gear.server_spawn({"id": "napoj", "uses": 1}, Transform3D(Basis(), van.global_position + Vector3.UP * 1.2))
	await get_tree().physics_frame
	on_board._cargo_van = van
	level._park_vehicles()
	van.freeze = false
	gear.server_cleanup(level._at_hq)
	load_.queue_free()
	await _sec(1.0)
	_check("kurier: wózek i deska za 280 zł", _find("wozek") != null and _find("deska") != null and Company.money == 720)
	_check("folia z miasta przepadła", _find("folia") == null)
	_check("napój wrócił na pace", _find("napoj") != null and _find("napoj").global_position.distance_to(van.global_position) < 4.0)

	var old: Dictionary = Company.shop_full
	# Prawdziwe rozliczenie zlecenia przy komputerze (bez budowania miasta).
	var pc := level.get_node("Computer") as JobComputer
	pc.accepted_job = pc.offers()[0]["id"]
	pc.user_id = 1
	pc.inside_check = Callable()
	print("   zakończenie: „%s”" % pc.finish_blocker())
	pc.request_finish()
	_check("zlecenie rozliczone", pc.accepted_job == "")
	_check("po zleceniu nowa dostawa", Company.shop_full != old)
	await _at("")
	await _shot("dostawa")

	# Cały sprzęt naraz obok regału: nic nie wypada z pokoju.
	for n: Node in gear.get_children():
		if n is GearItem:
			gear.server_remove(n as GearItem)
	await _sec(0.2)
	gear.server_restore(_legal().map(func(id: String) -> Dictionary: return {"id": id, "uses": 1}))
	await _sec(2.0)
	var out: Array[String] = []
	for n: Node in gear.get_children():
		if n is GearItem:
			var p: Vector3 = (n as GearItem).global_position
			if p.x < 9.6 or p.x > 13.8 or p.z < 5.2 or p.z > 12.2 or p.y < -0.1 or p.y > 3.0:
				out.append("%s %v" % [(n as GearItem).id(), p])
	_check("%d rzeczy pod ścianą, poza pokojem: %s" % [_legal().size(), str(out)], out.is_empty() and gear.kit(gear.at_home).size() == _legal().size())
	await _shot("wszystko")
	# Piłeczki i przebrania kanapy nie ma w katalogu, a kurier szuka miejsca obok nich (kiedyś wywalało to koniec zlecenia).
	var world_: GearWorld = GearWorld.of(get_tree())
	world_.server_spawn({"id": GearItem.BALL, "by": 1}, Transform3D(Basis(), world_.home + Vector3.UP * 0.2))
	_check("kurier znajduje miejsce obok piłeczki", world_._home_spot("wozek").origin.is_finite())
	# Dostawa, gdy ktoś stoi pod regałem: rzecz nie może pojawić się w nim (wylatywała przez ścianę).
	for n: Node in gear.get_children():
		if n is GearItem:
			gear.server_remove(n as GearItem)
	await _sec(0.7)
	for id: String in ["rampa", "klej", "wozek"]:
		me.global_position = world_.home + Vector3(-0.1, 0.01, -0.1)
		me.velocity = Vector3.ZERO
		await _sec(0.1)
		world_.server_restore([{"id": id, "uses": 1}])
		await _sec(1.5)
		var lies: Vector3 = _find(id).global_position if _find(id) != null else Vector3.INF
		_check("%s nie wylatuje, gdy ktoś stoi w miejscu dostawy: %v" % [id, lies], lies.distance_to(world_.home) < 3.5 and lies.y > -0.1)
		if _find(id) != null:
			gear.server_remove(_find(id))
		await _sec(0.7)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	DirAccess.remove_absolute(SAVE)
	get_tree().quit(bad)


func _open() -> void:
	level = load("res://scenes/levels/hq.tscn").instantiate()
	add_child(level)
	await _sec(0.8)
	gear = level.get_node("Gear")
	me = Net.get_player(1)


func _stock(ids: Array, n: int) -> void:
	Company.shop_full = {}
	for id: String in ids:
		Company.shop_full[id] = n
	Company.shop = Company.shop_full.duplicate()
	Company._server_commit()


## Staje przy towarze i patrzy na niego ("" = na cały sklep).
func _at(id: String) -> void:
	var rack := get_tree().get_first_node_in_group("gear_rack") as GearRack
	if id != "":
		_look_for(rack, id)
	var to: Vector3 = _aim(rack, id) if id != "" else Vector3(13.4, 1.0, 8.6)
	me.global_position = _stand[id] if _stand.has(id) else Vector3(10.4, 0.1, 9.9)
	me.velocity = Vector3.ZERO
	await _sec(0.1)
	var d: Vector3 = (to - me.camera.global_position).normalized()
	me.rotation.y = atan2(-d.x, -d.z)
	me._pitch = asin(d.y)
	me.head.rotation.x = me._pitch
	await _sec(0.3)


## Czy od drzwi da się dojść wszędzie i do każdego towaru sięgnąć, przy różnych rozstawieniach.
func _reach(rack: GearRack) -> void:
	_walk()
	_check("da się chodzić: %d pól po 20 cm" % _floor.size(), _floor.size() > 100)
	var bad_: Array[String] = []
	for i in 25:
		Company.shop_full = GearCatalog.roll_stock()
		Company.shop = Company.shop_full.duplicate()
		Company.shop_seed = i
		Company.changed.emit()
		await _sec(0.04)
		for id: String in Company.shop_full:
			if not _look_for(rack, id):
				bad_.append("%s %.1v" % [id, rack.spot(id)])
	_check("do każdej rzeczy da się sięgnąć, poza: %s" % str(bad_), bad_.is_empty())


## Pola, na które da się wejść od drzwi (kula gracza na wysokości pasa).
func _walk() -> void:
	_floor.clear()
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.32
	q.shape = ball
	q.collision_mask = 1
	var open: Array[Vector3] = [Vector3(10.3, 0.0, 10.0)]
	while not open.is_empty():
		var at: Vector3 = open.pop_back()
		if _floor.has(at.snapped(Vector3.ONE * 0.1)) or at.x < 9.8 or at.x > 13.6 or at.z < 5.4 or at.z > 12.1:
			continue
		q.transform.origin = at + Vector3.UP * 0.6
		if not me.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			continue
		_floor[at.snapped(Vector3.ONE * 0.1)] = true
		for d: Vector3 in [Vector3(0.2, 0, 0), Vector3(-0.2, 0, 0), Vector3(0, 0, 0.2), Vector3(0, 0, -0.2)]:
			open.append(at + d)


func _aim(rack: GearRack, id: String) -> Vector3:
	return rack.spot(id) + Vector3.UP * minf(GearRack.shape(id).size.y * 0.5, 0.8)


## Szuka pola, z którego widać towar; zapamiętuje je w _stand.
func _look_for(rack: GearRack, id: String) -> bool:
	var to: Vector3 = _aim(rack, id)
	var best: float = INF
	for at: Vector3 in _floor:
		var from: Vector3 = at + Vector3.UP * 1.6
		var far: float = absf(from.distance_to(to) - 1.4)
		if far >= best or from.distance_to(to) > me.interactor.reach + 0.1:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + (to - from).normalized() * me.interactor.reach, 1 | 4 | Door.INTERACT_LAYER)
		var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.get("collider") is GearRack.Slot and (hit["collider"] as GearRack.Slot).id == id:
			best = far
			_stand[id] = at + Vector3.UP * 0.1
	return best < INF


func _seen() -> String:
	return me.interactor.looked_at.interact_text() if me.interactor.looked_at != null else "-"


func _shot(name_: String) -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	if a.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in 25:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/sklep_%s.png" % [a[0], name_])


func _find(id: String) -> GearItem:
	for n: Node in gear.get_children():
		if n is GearItem and (n as GearItem).id() == id and not (n as GearItem)._destroyed:
			return n as GearItem
	return null


func _sec(t: float) -> void:
	for i in maxi(roundi(t * Engine.physics_ticks_per_second), 1):
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", what)
	if not ok:
		bad += 1
