extends Node
## Waga na meble w kasynie, na prawdziwych meblach: postawienie, zdjęcie, blokada w trakcie gry, wygrana, przegrana (zapadnia, klatka, konto szkód).
## godot --headless --fixed-fps 60 --path . res://tools/preview/casino_scale_check.tscn

var bad: int = 0
var scale: CasinoScale
var bank: CasinoBank


func _ready() -> void:
	_run.call_deferred()


func _check(text: String, ok: bool) -> void:
	print(("ok   " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _sec(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame


func _put(it: Grabbable) -> void:
	it.global_transform = Transform3D(Basis(Vector3.UP, 0.4), scale.to_global(Vector3(0.05, 0.12 + it.size.y * 0.5, 0.05)))
	it.linear_velocity = Vector3.ZERO
	it.sleeping = false


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	TestCompany.open()
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	var level: Node = get_tree().current_scene
	scale = level.house.scale_
	bank = level.bank
	level.house.get_node("Wystroj").guests_play = false
	await _sec(1.5)
	var all: Array = level.get_node("Meble").get_children()
	_check("meble stoją na chodniku: %s" % ", ".join(all.map(func(g: Grabbable) -> String: return "%s %d zł" % [g.item_name, g.value])), all.size() == level.STOCK.size() and all.all(func(g: Grabbable) -> bool: return g.global_position.y > 0.0 and g.global_position.y < 1.5))
	var chair: Grabbable = all[0]
	var full: float = chair.value
	_check("bez mebla nie ma żetonu", bank.blocker(CasinoCatalog.ITEM) != "")
	_put(chair)
	await _sec(2.0)
	_check("postawiony i puszczony mebel jest żetonem za %d zł" % bank.item.get("value", 0), scale.on == chair and bank.stake(CasinoCatalog.ITEM) == roundi(chair.value) and bank.blocker(CasinoCatalog.ITEM) == "" and is_equal_approx(chair.value, full))
	_put(all[1])
	all[1].global_position.y += 1.2
	await _sec(1.5)
	_check("drugi mebel niczego nie podmienia", scale.on == chair)
	all[1].global_position = Vector3(3.0, 0.6, -8.0)
	chair._server_begin_hold(1, Vector3.ZERO, chair.global_position + Vector3.UP)
	await _sec(0.4)
	_check("podniesiony mebel przestaje być żetonem", scale.on == null and bank.item.is_empty())
	chair.server_end_hold(1)
	_put(chair)
	await _sec(2.0)
	_check("odstawiony znowu jest żetonem", scale.on == chair)
	bank.server_take(1, CasinoCatalog.ITEM, "x")
	await _sec(0.4)
	chair._server_begin_hold(1, Vector3.ZERO, chair.global_position + Vector3.UP)
	_check("w trakcie rundy nie da się go zabrać", chair.pledged and chair.holder_count == 0 and chair.freeze)
	var pool: int = bank.pool
	bank.server_pay(1, roundi(full), 2.0, "x")
	await _sec(0.5)
	_check("wygrana: mebel zostaje, do puli wpada %d zł" % (bank.pool - pool), bank.pool - pool == roundi(full) and scale.on == chair and not chair.pledged and bank.item["peer"] == 0)
	chair._server_begin_hold(1, Vector3.ZERO, chair.global_position + Vector3.UP)
	await _sec(0.4)
	_check("i można go wynieść", chair.holder_count == 1 and bank.item.is_empty())
	chair.server_end_hold(1)
	_put(chair)
	await _sec(2.0)
	bank.server_take(1, CasinoCatalog.ITEM, "x")
	await _sec(0.4)
	bank.server_pay(1, roundi(full), 0.0, "x")
	await _sec(0.3)
	_check("przegrana: klapy się otwierają, mebel spada", scale._open >= 0.0 and scale._drop != null and bank.item.is_empty() and chair._destroyed)
	await _sec(3.5)
	_check("klapy zamknięte, mebel w klatce w piwnicy, szkoda zapisana", scale._open < 0.0 and scale._drop == null and level.house.get_node("Wystroj/Fanty").has_node("Fant0") and not is_instance_valid(chair))
	_put(all[3])
	await _sec(2.0)
	_check("kanapa mieści się na wadze (%d zł)" % bank.item.get("value", 0), scale.on == all[3])
	var g: CasinoGame = level.games["zsyp"]                     # i naprawdę da się nią zagrać
	Net.get_player(1).global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
	await _sec(0.3)
	g._asked = 0.0
	g.join(0)
	await _sec(1.0)
	g.level = CasinoCatalog.ITEM
	for q: Dictionary in g.buttons():
		if q.get("key", "") == "Spacja":
			g.click(q["id"])
			break
	await _sec(0.5)
	_check("kanapa leci w zsypie, na wadze jest zastawiona", int(bank.item.get("peer", 0)) == 1 and all[3].pledged)
	await _sec(14.0)
	_check("runda skończona: kanapa %s" % ("wróciła" if not bank.item.is_empty() else "przepadła"), bank.item.is_empty() == not is_instance_valid(all[3]) or bank.item.get("peer", 1) == 0)
	print("WAGA: %d błędów" % bad)
	get_tree().quit(1 if bad > 0 else 0)
