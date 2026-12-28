extends Node
## Kasa kasyna: żetony z konta, dzienny limit, zegar, wypłata, zamknięcie, rozbity bank, spanie, zapis w środku gry, sznury na schodach, limit wartości mebla.
## godot --headless --fixed-fps 60 --path . res://tools/preview/casino_desk_check.tscn

const LEVEL := preload("res://scripts/casino/casino_level.gd")
var bad: int = 0
var house: CasinoHouse
var desk: CasinoDesk
var bank: CasinoBank
var p: Player


func _ready() -> void:
	_run.call_deferred()


func _check(text: String, ok: bool) -> void:
	print(("ok   " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _sec(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame


func _open() -> void:
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	house = get_tree().current_scene.house
	desk = house.desk
	bank = house.bank
	p = Net.get_player(1)
	house.decor.guests_play = false
	await _sec(0.5)


func _at(local: Vector3) -> void:
	p.global_position = house.to_global(local)
	p.velocity = Vector3.ZERO


func _rank(r: int) -> void:
	Company.career = true
	Company.renoma = ProgressCatalog.need(r)


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	TestCompany.open()
	LEVEL.city = true
	_rank(2)
	Company.casino = {}
	Company.money = 8000
	Company._save()
	await _open()
	var limit: int = Company.casino_limit()
	_check("limit to pół pierwszej raty: %d zł, krok %d zł, najwięcej %d" % [limit, desk.step(), desk.most()], limit == 5000 and desk.step() == 250 and desk.most() == 5000)
	_check("na wejściu pusta pula, gra wieczoru z parteru: %s" % bank.evening, bank.pool == 0 and int(CasinoCatalog.GAMES[bank.evening]["floor"]) == 0)
	_check("schody w górę i w dół za sznurem", house.has_node("Sznur1") and house.has_node("Sznur2"))
	_at(Vector3(0.0, 0.2, 0.9))
	var before: float = desk.left
	await _sec(2.0)
	_check("samo zwiedzanie nie zjada czasu", is_equal_approx(desk.left, before))
	desk._ask_buy(500)
	_check("z daleka kasa nie sprzedaje", bank.pool == 0)
	_at(Vector3(3.3, 0.2, -1.9))
	await _sec(0.2)
	print("     kasa: „%s”, „%s”" % [desk.buy_text(), desk.out_text()])
	desk._open_screen()
	var screen: ChipsScreen = desk.find_children("*", "ChipsScreen", true, false)[0]
	var seen: Array = [screen.sum]
	screen.change(-1)
	screen.change(-1)
	seen.append(screen.sum)
	for i in 40:
		screen.change(1)
	seen.append(screen.sum)
	for i in 40:
		screen.change(-1)
	screen.change(1)
	seen.append(screen.sum)
	_check("kartka z [-] i [+]: %s, pod spodem nikt nie chodzi" % [seen], seen == [500, 250, 5000, 500] and Settings.menu_open)
	screen.buy()
	await _sec(0.2)
	_check("żetony za 500 zł z konta firmy, stawki od zakupu: %d/%d/%d" % [bank.stake(0), bank.stake(1), bank.stake(2)], bank.pool == 500 and Company.money == 7500 and bank.stake(0) == 10 and bank.stake(2) == 50 and not Settings.menu_open)
	await _sec(3.0)
	_check("z żetonami zegar idzie (%.1f s)" % (before - desk.left), absf(before - desk.left - 3.0) < 0.3)
	_at(Vector3(0.0, 0.2, -7.0))
	await _sec(0.3)
	before = desk.left
	await _sec(2.0)
	_check("na ulicy zegar stoi", is_equal_approx(desk.left, before))
	_at(Vector3(3.3, 0.2, -1.9))
	desk._ask_buy(1500)
	_check("po dokupieniu stawki rosną: %d/%d/%d" % [bank.stake(0), bank.stake(1), bank.stake(2)], bank.pool == 2000 and bank.stake(2) == 200)
	desk._ask_buy(9000)
	_check("limit trzyma: pula %d, konto %d, „%s”" % [bank.pool, Company.money, desk.buy_text()], bank.pool == 5000 and Company.money == 3000 and Company.casino_room() == 0 and not desk.buy_ok())
	bank.server_take(1, 2, "ruletka")
	bank.server_pay(1, 50, 3.0, "ruletka")
	_check("gra działa na pieniądzach firmy: pula %d" % bank.pool, bank.pool >= 4600)
	var pool: int = bank.pool
	desk._ask_out()
	_check("wypłata na konto: %d zł" % Company.money, bank.pool == 0 and Company.money == 3000 + pool)
	desk._ask_buy(500)
	_check("wypłata nie odnawia limitu", bank.pool == 0)

	# wyjście w połowie: zamknięta gra oddaje żetony, a czas i limit zostają
	bank.server_add(300)
	Company.server_casino_note(bank.pool, desk.left)
	var saved: float = desk.left
	var money: int = Company.money
	await _open()
	_check("po wczytaniu gry żetony są na koncie (%d zł), czas i limit te same" % (Company.money - money), Company.money == money + 300 and absf(desk.left - saved) < 1.0 and Company.casino_room() == 0 and bank.pool == 0)

	# koniec czasu w trakcie rundy
	_at(Vector3(3.3, 0.2, -1.9))
	bank.server_add(200)
	desk.left = 1.0
	await _sec(1.5)
	_check("koniec czasu: „%s”, „%s”" % [bank.blocker(1), desk.buy_text()], bank.closed and bank.blocker(1) != "" and bank.server_take(1, 0, "x") == 0)
	bank.server_pay(1, 10, 2.0, "x")
	money = Company.money
	await _sec(6.0)
	_check("pula sama wraca na konto, razem z ostatnią rundą (%d zł)" % (Company.money - money), bank.pool == 0 and Company.money - money == 220)
	await _open()
	_check("tego samego dnia dalej zamknięte", bank.closed and desk.over())
	Company.server_sleep()
	_check("po spaniu wszystko od nowa", Company.casino_room() == Company.casino_limit() and is_equal_approx(Company.casino_left(), Company.CASINO_TIME))

	# rozbity bank i rangi
	_rank(6)
	Company._save()
	await _open()
	_check("ranga 6: sznurów nie ma", not house.has_node("Sznur1") and not house.has_node("Sznur2"))
	_at(Vector3(3.3, 0.2, -1.9))
	desk._ask_buy(5000)
	var got: int = bank.server_take(1, 2, "kolo")
	money = Company.money
	bank.server_pay(1, got, 600.0, "kolo")
	await _sec(4.0)
	_check("rozbity bank zamyka kasyno i wypłaca %d zł" % (Company.money - money), bank.closed and bank.is_broken and bank.pool == 0 and Company.money - money == CasinoCatalog.VAULT * Company.casino_limit())
	Company.server_sleep()

	# mebel: limit wartości
	await _open()
	var cheap: Grabbable = null
	var dear: Grabbable = null
	for g: Grabbable in get_tree().current_scene.get_node("Meble").get_children():
		if g.value <= bank.item_max():
			cheap = g
		else:
			dear = g
	for g: Grabbable in [dear, cheap]:
		g.global_transform = Transform3D(Basis.IDENTITY, house.scale_.to_global(Vector3(0, 0.12 + g.size.y * 0.5, 0)))
		g.linear_velocity = Vector3.ZERO
		await _sec(2.0)
		if g == dear:
			_check("%s za %d zł nie przejdzie (najwyżej %d): „%s %s”" % [g.item_name, g.value, bank.item_max(), house.scale_._name.text, house.scale_._sum.text], bank.item.is_empty() and house.scale_._name.text == "TOO PRICEY")
			g.global_position = Vector3(8, 1, -8)
			await _sec(0.5)
		else:
			_check("%s za %d zł przechodzi" % [g.item_name, g.value], house.scale_.on == g)
	print("KASA: %d błędów" % bad)
	get_tree().quit(1 if bad > 0 else 0)
