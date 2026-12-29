extends Node3D
## Szuflady i drzwiczki (Storage) oraz losowanie drobiazgów (LootCatalog):
##   liczba części w modelach zgadza się ze Storage.MODELS, każdą da się wycelować od przodu, znalezisko z otwartej da się wziąć,
##   a wzięte nie grzęźnie w meblu; mebel w rękach się zamyka, przechylony wysypuje zawartość; w ilu ofertach jest co ukraść.
## godot --headless --path . --fixed-fps 60 res://tools/preview/storage_check.tscn

var bad: int = 0


func fail(text: String) -> void:
	bad += 1
	print("ŹLE: ", text)


func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(400, 0.2, 60)
	cs.shape = b
	cs.position.y = -0.1
	floor_body.add_child(cs)
	add_child(floor_body)
	var player: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()     # czyjeś ręce muszą trzymać
	player.name = "1"
	add_child(player)
	player.global_position = Vector3(150, 1, 0)
	Net.players[1] = player
	var x: float = -30.0
	for model: String in Storage.MODELS:
		await _furniture(model, x)
		x += 5.0
	await _tilt()
	await _smashed()
	await _kitchens()
	await _settle()
	_offers()
	print("KONIEC, błędów: ", bad)
	get_tree().quit(1 if bad > 0 else 0)


func _make(path: String, item_name: String, at: Vector3, mass: float) -> Grabbable:
	var it: Grabbable = (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate()
	it.model = load(path)
	it.model_scale = 1.0
	it.mass = mass
	it.value = 100
	it.name = item_name
	add_child(it)
	it.global_position = at + Vector3.UP * (it.size.y * 0.5 + 0.02)
	return it


func _loot(store: Storage, part: int, kind: String) -> Grabbable:
	var it: Grabbable = _make(LootModels.PATH % kind, "L%d_%s" % [randi(), kind], Vector3(0, 5, 0), 0.4)
	it.loot = kind
	it.stow(store, part, 0.2)
	return it


func _furniture(model: String, x: float) -> void:
	var body: Grabbable = _make("res://assets/models/meble/%s.glb" % model, "M_" + model, Vector3(x, 0, 0), 30.0)
	var st := body.get_node_or_null("Storage") as Storage
	if st == null or st.parts.size() != int(Storage.MODELS[model]):
		fail("%s: części %d, w Storage.MODELS %d" % [model, st.parts.size() if st != null else 0, Storage.MODELS[model]])
		return
	await wait(30)
	await _try_all(st, model)
	body.queue_free()


func _try_all(st: Storage, label: String) -> void:
	for i in st.parts.size():
		var p: Storage.Part = st.parts[i]
		var out: Vector3 = p.node.global_basis * p.out
		var front: Vector3 = p.node.global_transform * p.box.get_center()
		var eye: Vector3 = front + out * 0.9 + Vector3.UP * 0.5
		if Storage.aim(get_tree(), eye, eye.direction_to(front), 2.6, eye.distance_to(front)) != st or st.aimed != i:
			fail("%s: część %d nie daje się wycelować" % [label, i])
			continue
		var kinds: Array = LootCatalog.KINDS.keys().filter(func(k: String) -> bool: return LootCatalog.KINDS[k].get("small", false))
		var it: Grabbable = _loot(st, i, kinds[i % kinds.size()])
		await wait(2)
		if it.visible:
			fail("%s: %s widać w zamkniętej części %d" % [label, it.loot, i])
		st.interact()
		await wait(40)
		var box: AABB = AABB(-it.size * 0.5, it.size)
		var inside: Vector3 = p.node.global_transform.affine_inverse() * it.global_position
		if p.drawer and not (p.node as MeshInstance3D).get_aabb().grow(0.01).has_point(inside):
			fail("%s: %s wystaje z szuflady %d" % [label, it.loot, i])
		var look: Vector3 = it.global_position + out * 0.62 + Vector3.UP * 0.85
		if Storage.item_on_ray(get_tree(), look, look.direction_to(it.global_position), 2.6) != it:
			fail("%s: %s w części %d nie daje się wziąć (%s)" % [label, it.loot, i, box])
		if p.drawer:
			var face: Vector3 = p.node.global_transform * p.box.get_center()
			for side: Vector3 in [Vector3(0.05, 0.12, 0.03), Vector3(-0.21, 0.02, 0.0), Vector3(0.16, -0.10, 0.02)]:
				var eye2: Vector3 = face + out + side
				if Storage.item_on_ray(get_tree(), eye2, eye2.direction_to(face), 2.6) != null:
					fail("%s: %s daje się wziąć przez front szuflady %d" % [label, it.loot, i])
		it._server_begin_hold(1, Vector3.ZERO, it.global_position + out * 0.5 + Vector3.UP * 0.4)
		if it.stowed != null or it.freeze:
			fail("%s: %s zostaje w szufladzie" % [label, it.loot])
		var from: Vector3 = it.global_position
		for k in 40:
			it._server_update_hold(1, from + out * 0.6 + Vector3.UP * 0.3)
			await get_tree().physics_frame
		if it.global_position.distance_to(from + out * 0.6 + Vector3.UP * 0.3) > 0.35:
			fail("%s: %s z części %d utknął (%.2f m od ręki)" % [label, it.loot, i, it.global_position.distance_to(from + out * 0.6 + Vector3.UP * 0.3)])
		it.server_end_hold(1)
		it.queue_free()
		st.aimed = i
		st.interact()
		await wait(30)
		if st.mask != 0 or p.k > 0.0:
			fail("%s: część %d się nie domyka" % [label, i])


## Mebel rozbity: zawartość wypada i da się ją wziąć. Zgnieciony albo wywieziony: zawartość przepada razem z nim. Nic nie zostaje niewidzialne.
func _smashed() -> void:
	for effect: bool in [true, false]:
		for model: String in ["komoda_szuflady", "szafa_dwudrzwiowa"]:
			var body: Grabbable = _make("res://assets/models/meble/%s.glb" % model, "Rozbity_%s_%s" % [model, effect], Vector3(-80, 0, 0), 30.0)
			var st := body.get_node("Storage") as Storage
			var it: Grabbable = _loot(st, 0, "teddy")
			await wait(20)
			body._server_destroy(effect)
			await wait(120)
			if not effect:
				if is_instance_valid(it):
					fail("%s zniknęła, a zawartość wisi w powietrzu" % model)
			elif not is_instance_valid(it) or it.freeze or not it.visible or it.collision_layer == 0 or it.global_position.y > 0.5:
				fail("%s rozbita, a zawartość przepadła albo wisi" % model)
			if is_instance_valid(it):
				it.queue_free()
	# Kto niósł rzecz, zniknął bez słowa: rzecz spada, a nie wisi.
	var box: Grabbable = _make(LootModels.PATH % "teddy", "Niesione", Vector3(-80, 1.5, 0), 3.0)
	var hook := CarrierStub.new()
	add_child(hook)
	hook.global_position = Vector3(-80, 1.6, 0)
	box.set_carrier(hook)
	await wait(30)
	hook.free()
	await wait(120)
	if box.freeze or box.global_position.y > 0.6 or box.collision_layer != 4:
		fail("rzecz po zniknięciu niosącego wisi na %.1f m" % box.global_position.y)
	box.queue_free()


class CarrierStub extends Node3D:
	func begin_carry(_s: Vector3, _m: float) -> void:
		pass
	func end_carry() -> void:
		pass
	func carry_transform(_s: Vector3) -> Transform3D:
		return global_transform


func _tilt() -> void:
	var body: Grabbable = _make("res://assets/models/meble/komoda_szuflady.glb", "Przechyl", Vector3(-60, 0, 0), 10.0)
	var st := body.get_node("Storage") as Storage
	var it: Grabbable = _loot(st, 0, "teddy")
	st.aimed = 0
	st.interact()
	await wait(30)
	body._server_begin_hold(1, Vector3.ZERO, body.global_position + Vector3.UP * 0.8)
	for i in 50:
		body._server_update_hold(1, Vector3(-60, 1.2, 0))
		await get_tree().physics_frame
	if st.mask != 0 or it.visible:
		fail("mebel w rękach się nie zamknął")
	body.freeze = true
	body.global_transform = Transform3D(Basis(Vector3.RIGHT, 1.4), Vector3(-60, 1.4, 0))
	await wait(60)
	if it.stowed != null or it.freeze or not it.visible:
		fail("przechylony mebel nie wysypał zawartości")
	await wait(90)
	if it.global_position.y > 0.6:
		fail("wysypana rzecz wisi w powietrzu (%.2f m)" % it.global_position.y)
	body.queue_free()
	it.queue_free()


func _kitchens() -> void:
	for h: Dictionary in JobBoard.houses():
		if int(h["kitchen"]) == 0:
			continue
		var house: JobHouse = (load(h["path"]) as PackedScene).instantiate()
		add_child(house)
		house.global_position = Vector3(0, 40, 0)
		var st: Storage = null
		for shell: Node in house.find_children("*", "WalkinShell", true, false):
			st = shell.get_node_or_null("Storage") as Storage if st == null else st
		if st == null or st.parts.size() != int(h["kitchen"]):
			fail("%s: kuchnia ma inną liczbę części niż w JobBoard" % h["path"])
		else:
			await wait(3)
			await _try_all(st, String(h["path"]).get_file())
		house.queue_free()
		await wait(2)


## Rozliczenie: miś odwieziony luzem i szczęka w szufladzie dowiezionej komody = premia; telefon z kieszeni = łup.
func _settle() -> void:
	var house: JobHouse = (load("res://scenes/houses/babcia.tscn") as PackedScene).instantiate()
	add_child(house)
	house.global_position = Vector3(0, 80, 0)
	await wait(3)
	var session := JobSession.new()
	session.job = {"items": [], "loot": []}
	session._zone = house.delivery_zone
	house.take_deliveries()
	add_child(session)
	session.set_physics_process(false)
	var mid: Vector3 = (house.delivery_zone.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position
	var chest: Grabbable = _make("res://assets/models/meble/szafka_nocna.glb", "Nocna", mid, 10.0)
	var teeth: Grabbable = _loot(chest.get_node("Storage") as Storage, 0, "teeth")
	var teddy: Grabbable = _make(LootModels.PATH % "teddy", "Mis", mid + Vector3(0.9, 0, 0), 0.3)
	teddy.loot = "teddy"
	var phone: Grabbable = _make(LootModels.PATH % "phone", "Tel", mid + Vector3(0, 60, 0), 0.3)
	phone.loot = "phone"
	for it: Grabbable in [chest, teddy, phone]:
		it.gravity_scale = 0.0      # zamrożonych strefa nie widzi
	var tracker := LootTracker.new()
	tracker.setup([teeth, teddy, phone] as Array[Grabbable])
	session.add_child(tracker)
	tracker.pocketed.append({"kind": "phone", "name": "Smartphone", "value": 500, "node": "Tel", "peer": 1})
	await wait(10)
	var got: Dictionary = tracker.server_settle({}, func(_p: Vector3) -> bool: return false)
	print("rozliczenie: ", got)
	if int(got["reward"]) != 180 or (got["returned"] as Array).size() != 2 or (got["hideout"] as Array).size() != 1:
		fail("złe rozliczenie drobiazgów")
	var pay: Dictionary = JobCatalog.compute_result({"items": []}, {"theft": got}, 0, 10.0)
	if not (pay["lines"] as Array).any(func(l: Array) -> bool: return String(l[0]).begins_with("Small things returned") and int(l[1]) == 180):
		fail("premii nie ma na rachunku: %s" % [pay["lines"]])
	session.queue_free()
	house.queue_free()


func _offers() -> void:
	var n: int = 0
	var steal: int = 0
	var keep: int = 0
	var hidden: int = 0
	var total: int = 0
	for s in 60:
		for offer: Dictionary in JobBoard.generate(1000 + s):
			n += 1
			var theft: bool = false
			for lt: Dictionary in offer.get("loot", []):
				total += 1
				if LootCatalog.is_keepsake(lt["kind"]):
					keep += 1
				else:
					theft = true
				if int(lt["in"]) >= 0:
					hidden += 1
			steal += int(theft)
	print("oferty: %d, z czymś cennym %.0f%%, pamiątek na zlecenie %.2f, w szufladach %.0f%% drobiazgów" % [n, 100.0 * steal / n, 1.0 * keep / n, 100.0 * hidden / maxi(total, 1)])
	if steal == n or steal == 0:
		fail("łup w każdym albo w żadnym zleceniu")
