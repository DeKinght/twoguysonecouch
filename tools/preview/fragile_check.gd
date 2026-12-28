extends Node3D
## Czy kruche rzeczy są naprawdę kruche, a wytrzymałe wytrzymałe: upadki, rzut, ostrożne noszenie, jazda w busie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/fragile_check.tscn

const KINDS: Array[String] = ["m_szklo", "m_wazon", "m_lustro", "m_wiolonczela", "m_telewizor", "m_kredens", "m_fortepian", "m_krzeslo", "m_kanapa", "m_gazety", "m_pufa", "m_hantel", "m_sejf", "pizza"]

var bad: int = 0
var me: Player


func _ready() -> void:
	# Katalog: kruche to kruche.
	for kind: String in ItemCatalog.GLASS:
		if not ItemCatalog.has_kind(kind):
			_check("GLASS: nie ma rodzaju %s" % kind, false)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 2, 600)
	cs.shape = box
	cs.position.y = -1.0
	ground.add_child(cs)
	add_child(ground)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = Vector3(0, 0, 30)
	add_child(me)
	var part: Dictionary = {}
	for h: float in [0.3, 1.0, 2.0]:
		var items: Array[Grabbable] = []
		for i in KINDS.size():
			items.append(_item(KINDS[i], Vector3(i * 4.0 - 28.0, h, -20.0), 0.35))
		await _frames(150)
		for i in KINDS.size():
			var lost: float = 1.0 - items[i].value / items[i]._max_value if is_instance_valid(items[i]) else 1.0
			part["%s|%.1f" % [KINDS[i], h]] = lost
			if is_instance_valid(items[i]):
				items[i].free()
	print("%-16s %6s %8s %7s %7s" % ["upadek z", "wytrz.", "0,3 m", "1 m", "2 m"])
	for kind: String in KINDS:
		print("%-16s %6d %7.0f%% %6.0f%% %6.0f%%" % [kind, ItemCatalog.KINDS[kind].get("durability", 100), part[kind + "|0.3"] * 100.0, part[kind + "|1.0"] * 100.0, part[kind + "|2.0"] * 100.0])
	var one := func(kind: String) -> float: return part[kind + "|1.0"]
	_check("z 1 m szkło i wazon tracą ponad połowę", one.call("m_szklo") > 0.5 and one.call("m_wazon") > 0.5)
	_check("lustro i telewizor bardziej niż krzesło, krzesło bardziej niż sejf", minf(one.call("m_lustro"), one.call("m_telewizor")) > one.call("m_krzeslo") * 2.0 and one.call("m_krzeslo") > one.call("m_sejf"))
	_check("zwykłe meble z 1 m tracą mało (krzesło %.0f%%, kanapa %.0f%%)" % [one.call("m_krzeslo") * 100.0, one.call("m_kanapa") * 100.0], one.call("m_krzeslo") < 0.12 and one.call("m_kanapa") < 0.12)
	_check("gazety, pufa, hantel, pizza prawie nic z 2 m", maxf(maxf(part["m_gazety|2.0"], part["m_pufa|2.0"]), maxf(part["m_hantel|2.0"], part["pizza|2.0"])) < 0.05)
	_check("nawet kruche znoszą odstawienie z 0,3 m (najwięcej %.0f%%)" % (part["m_szklo|0.3"] * 100.0), part["m_szklo|0.3"] < 0.35 and part["m_wazon|0.3"] < 0.3)
	await _handling()
	await _throws()
	await _ride()
	await _lost_below()
	_money()
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


## Rzecz wciśnięta pod ziemię wraca cała tam, gdzie leżała.
func _lost_below() -> void:
	var it: Grabbable = _item("m_wazon", Vector3(-10, 0.02, -20))
	await _frames(180)
	var was: Vector3 = it.global_position
	it.global_position = was + Vector3.DOWN * 5.0
	it.sleeping = false
	await _frames(300)
	var ok: bool = is_instance_valid(it)
	_check("spod ziemi wraca na miejsce (%.2f m dalej) bez szkód" % (it.global_position.distance_to(was) if ok else INF),
			ok and it.global_position.distance_to(was) < 0.2 and it.value >= it._max_value)
	if ok:
		it.free()


## at = punkt pod spodem rzeczy; tilt - lekko krzywo, jak przy zwykłym upadku.
func _item(kind: String, at: Vector3, tilt: float = 0.0) -> Grabbable:
	var k: Dictionary = ItemCatalog.KINDS[kind]
	var model: String = ItemCatalog.models_for(kind)[0]
	var it := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	it.model = load(ItemCatalog.model_path(model))
	it.model_scale = ItemCatalog.model_scale(model)
	it.item_name = k["name"]
	it.mass = float(k["mass"][0])
	it.value = float(k["value"][1])
	it.durability = float(k.get("durability", 100))
	it.glass = ItemCatalog.is_glass(kind)
	add_child(it)
	it.rotation = Vector3(tilt, 0.4, tilt * 0.5)
	it.global_position = at + Vector3.UP * (it.top_height() - it.global_position.y)   # bryła symetryczna: tyle samo w dół
	return it


## Zwykłe noszenie: podnieść, przejść 6 m z obrotem, opuścić i puścić tuż nad ziemią.
func _handling() -> void:
	for kind: String in ["m_wazon", "m_lustro", "m_telewizor", "m_szklo"]:
		me.velocity = Vector3.ZERO
		me.stamina = 1.0
		me.global_position = Vector3(0, 0.05, 30)
		me.rotation.y = 0.0
		me.head.rotation.x = -0.4
		var it := _item(kind, Vector3(0, 0.02, 28.6))
		await _frames(30)
		Input.action_press("grab")
		me.grabber._begin_grab(it, it.global_position)
		await _frames(20)
		me.grabber._add_turn(Quaternion.IDENTITY)     # R: trzymamy prosto
		me.head.rotation.x = -0.1
		await _frames(30)
		Input.action_press("move_forward")
		for i in 120:
			me.rotate_y(0.012)
			await get_tree().physics_frame
		Input.action_release("move_forward")
		var held: bool = me.grabber.held == it
		for i in 60:
			if 2.0 * it.global_position.y - it.top_height() < 0.04:
				break            # dotknęła podłogi - dalej nikt nie wciska
			me.head.rotation.x = lerpf(-0.1, -0.75, i / 59.0)
			await get_tree().physics_frame
		await _frames(20)
		Input.action_release("grab")
		await _frames(90)
		var lost: float = 1.0 - it.value / it._max_value if is_instance_valid(it) else 1.0
		var stands: bool = is_instance_valid(it) and it.global_basis.y.y > 0.95
		_check("%s: ostrożne przeniesienie kosztuje %.0f%% (doniesiony: %s, stoi: %s)" % [kind, lost * 100.0, held, stands], held and stands and lost < 0.1)
		if is_instance_valid(it):
			it.free()


func _throws() -> void:
	var lost: Dictionary = {}
	for kind: String in ["m_wazon", "m_krzeslo", "m_pufa"]:
		var it := _item(kind, Vector3(0, 1.2, 60))
		it.holders = {1: {"point": Vector3.ZERO, "target": it.global_position, "stamp": 0.0, "from": it.global_position, "max_n": 1}}
		AwardTracker.reset()
		it._server_throw(1, Vector3(0, 0.35, 1), 1.0)
		await _frames(240)
		lost[kind] = 1.0 - it.value / it._max_value if is_instance_valid(it) else 1.0
		if is_instance_valid(it):
			it.free()
	_check("pełny rzut: wazon -%.0f%%, krzesło -%.0f%%, pufa -%.0f%%" % [lost["m_wazon"] * 100.0, lost["m_krzeslo"] * 100.0, lost["m_pufa"] * 100.0],
			lost["m_wazon"] > 0.6 and lost["m_krzeslo"] < 0.12 and lost["m_pufa"] < 0.02)


## Spokojna jazda z zakrętami, a potem dzwon w ścianę.
func _ride() -> void:
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 6, 2)
	cs.shape = box
	wall.add_child(cs)
	add_child(wall)
	wall.global_position = Vector3(0, 3, 200)
	var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
	van.position = Vector3(0, 0.7, 60)
	add_child(van)
	await _frames(60)
	var load_: Array[Grabbable] = []
	var spots: Array[Vector3] = [Vector3(-0.45, 0, 0.1), Vector3(0.45, 0, 0.1), Vector3(-0.4, 0, -1.5)]
	var kinds: Array[String] = ["m_wazon", "m_krzeslo", "m_kula"]
	for i in 3:
		load_.append(_item(kinds[i], van.to_global(spots[i] + Vector3.UP * (Van.CARGO_FLOOR_U * Van.S + 0.05))))
	await _frames(90)
	for k in 60 * 9:
		van.net_seats = PackedInt32Array([1, 0, 0, 0])
		van._server_set_input(1, 0.6, sin(k / 60.0 * 1.3) * 0.5, false)
		await get_tree().physics_frame
	var calm: Array[float] = _lost(load_)
	print("   prędkość przed ścianą %.0f km/h, z %.0f m" % [van.linear_velocity.length() * 3.6, van.global_position.z])
	for k in 60 * 10:
		van.net_seats = PackedInt32Array([1, 0, 0, 0])
		van._server_set_input(1, 1.0, 0.0, false)
		await get_tree().physics_frame
	var crash: Array[float] = _lost(load_)
	_check("spokojna jazda: wazon -%.0f%%, krzesło -%.0f%%, kula z rybką -%.0f%%" % [calm[0] * 100.0, calm[1] * 100.0, calm[2] * 100.0], maxf(calm[0], calm[2]) < 0.35 and calm[1] < 0.03)
	_check("po dzwonie w ścianę: wazon -%.0f%%, krzesło -%.0f%%, kula -%.0f%%" % [crash[0] * 100.0, crash[1] * 100.0, crash[2] * 100.0], maxf(crash[0], crash[2]) > maxf(crash[1] * 2.0, 0.2))


func _lost(items: Array[Grabbable]) -> Array[float]:
	var out: Array[float] = []
	for it in items:
		out.append(1.0 - it.value / it._max_value if is_instance_valid(it) else 1.0)
	return out


func _money() -> void:
	_check("ubezpieczenie: mała szkoda bez zmian, 9000 zł przy zapłacie 8000 kosztuje %d zł" % (9000 - JobCatalog.insurance(8000, 9000)),
			JobCatalog.insurance(8000, 1000) == 0 and 9000 - JobCatalog.insurance(8000, 9000) < 4500 and 9000 - JobCatalog.insurance(8000, 9000) > 2800)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + text)
	bad += 0 if ok else 1
