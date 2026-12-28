extends Node
## Kasa kasyna: żetony z konta, dzienny limit, wypłata, spłukana ekipa i ochroniarz, premia gry wieczoru, rozbity bank, spanie, zapis w środku gry, sznury na schodach, limit wartości mebla.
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


func _in() -> bool:
	return desk._inside(p)


func _sit() -> CasinoGame:
	var g: CasinoGame = house.games["bandyta4"]
	_at(house.to_local(g.to_global(g.spot(0).origin)) + Vector3(0, 0.1, 0))
	await _sec(0.4)
	g._asked = 0.0
	g.join(0)
	await _sec(0.6)
	return g


## Prawdziwa gra przy automacie, ale wynik podaje test: stawia wszystko i przegrywa po `sec` sekundach.
func _lose_all(sec: float) -> void:
	var g: CasinoGame = await _sit()
	bank.all_in_used = false
	var bet: int = bank.server_take(1, CasinoCatalog.ALL_IN, "bandyta")
	await _sec(sec)
	_check("póki %d zł jest w grze, nikt nie odlicza" % bet, bet > 0 and bank.pool == 0 and not desk.bust and house.evening.evict_t < 0.0)
	bank.server_pay(1, bet, 0.0, "bandyta")
	g.leave()


## Premia gry wieczoru: +10% tylko do EVENING_WINS wygranych dziennie, wspólnie, także po powrocie i wczytaniu gry.
func _bonus() -> void:
	house.evening.today = []
	Company.casino = {}
	Company.money = 8000
	await _open()
	house.evening.today = []
	var most: int = CasinoCatalog.EVENING_WINS
	var game: String = bank.evening
	var g: CasinoGame = house.games.values().filter(func(q: CasinoGame) -> bool: return q.id == game)[0]
	bank.server_add(5000)
	_check("na początek dnia %d premii" % bank.evening_left(), most == 20 and bank.evening_left() == most and g.worth(100, 2.0) == 220)
	bank.server_pay(1, 100, 0.0, game)
	bank.server_pay(1, 100, 0.5, game)
	bank.server_pay(1, 100, 1.0, game)
	bank.server_pay(1, 100, 3.0, "inna gra")
	_check("przegrane, zwroty i inne gry nie zużywają premii", bank.evening_left() == most)
	_check("dwa trafione żetony w jednej rundzie to jedna wygrana", bank.server_pay_many(1, [[100, 2.0], [100, 3.0], [100, 0.0]], game) == 550 and bank.evening_left() == most - 1)
	for i in 4:
		bank.server_pay(i % 2 + 1, 100, 2.0, game)      # dwóch graczy, jeden licznik
	_check("premia jest wspólna: zostało %d" % bank.evening_left(), bank.evening_left() == most - 5)
	# powrót tego samego dnia: najpierw przez zapis w środku gry, potem przez wypłatę
	await _sec(CasinoDesk.NOTE_EVERY + 1.0)
	Company.load_save()
	await _open()
	house.evening.today = []
	_check("po wczytaniu gry licznik zostaje (%d)" % bank.evening_left(), bank.evening_left() == most - 5)
	bank.server_add(1000)
	for i in most - 6:
		bank.server_pay(1, 100, 2.0, game)
	_check("ostatnia premia płaci jeszcze +10%", bank.evening_left() == 1 and bank.server_pay(1, 100, 2.0, game) == 220)
	g = house.games.values().filter(func(q: CasinoGame) -> bool: return q.id == game)[0]
	_check("następna wygrana już bez premii, przycisk też jej nie obiecuje", bank.evening_left() == 0 and bank.server_pay(1, 100, 2.0, game) == 200 and g.worth(100, 2.0) == 200)
	_check("tablica już nie obiecuje premii: %s" % [house.decor._board.get_meta("id")], house.decor._board.get_meta("id") == [game, false])
	desk.server_leave_city()
	await _open()
	_check("drugi wyjazd tego dnia: dalej bez premii", bank.evening_left() == 0)
	Company.server_sleep()
	await _open()
	_check("po spaniu znów %d" % bank.evening_left(), bank.evening_left() == most)
	Company.casino = {}


## Spłukani: kiedy ochroniarz przychodzi, co go odwołuje i jak wyrzuca.
func _broke() -> void:
	var ev: CasinoEvening = house.evening
	ev.today = []
	# pusta pula, ale kasa jeszcze sprzedaje: gramy dalej
	Company.casino = {}
	Company.money = 8000
	_at(Vector3(3.3, 0.2, -1.9))
	desk._ask_buy(250)
	await _lose_all(3.0)
	await _sec(4.0)
	_check("przegrane żetony, ale można dokupić: spokój („%s”)" % desk.buy_text(), not desk.bust and ev.evict_t < 0.0 and desk.buy_ok())
	# limit wykorzystany i wszystko przegrane
	_at(Vector3(3.3, 0.2, -1.9))
	await _sec(0.3)
	desk._ask_buy(9000)
	await _lose_all(1.0)
	await _sec(CasinoDesk.SINK_IN + 0.5)
	_check("limit wykorzystany i pusta pula: spłukani, %.1f s na ucieczkę, „%s”" % [ev.evict_t, (ev._hud._late.get_child(0) as Label).text], desk.bust and ev.evict_t > 13.0 and ev.evict_t <= 15.0 and ev._hud._late.visible and Company.money > 5 and Company.casino_room() == 0)
	await _sec(6.0)
	_check("po 6 s jeszcze siedzę", _in() and not p.is_down())
	_at(Vector3(0.0, 0.4, -7.0))
	await _sec(1.0)
	_check("kto uciekł, ma spokój", ev.evict_t < 0.0 and not p.is_down())
	_at(Vector3(0.0, 0.2, 0.9))
	await _sec(0.5)
	_check("powrót do środka: odliczanie od nowa (%.1f s)" % ev.evict_t, ev.evict_t > 14.0)
	# ratunek: coś na wadze
	bank.server_put_item("Fotel", "", 200)
	await _sec(0.5)
	_check("mebel na wadze odwołuje ochroniarza", not desk.bust and ev.evict_t < 0.0)
	bank.server_take(1, CasinoCatalog.ITEM, "kolo")
	await _sec(3.0)
	_check("mebel w grze: dalej spokój", not desk.bust)
	bank.server_pay(1, 200, 0.0, "kolo")
	await _sec(CasinoDesk.SINK_IN + 0.5)
	_check("mebel też przegrany: znowu %.1f s" % ev.evict_t, desk.bust and ev.evict_t > 13.0)
	await _sit()                       # siedzenie przy automacie nie ratuje
	await _sec(maxf(ev.evict_t - 1.0, 0.0))
	_check("sekundę przed końcem jeszcze siedzę przy automacie (%.1f s)" % ev.evict_t, _in() and ev.evict_t > 0.0 and p.minigame != null)
	await _sec(1.7)
	var at: Vector3 = house.to_local(p.global_position)
	_check("po 15 s na chodniku %s" % at, not _in() and at.z < -4.4 and p.is_down() and p.minigame == null)
	await _sec(3.0)
	# następny wyjazd tego samego dnia: ochroniarz pamięta
	await _open()
	ev = house.evening
	_at(Vector3(0.0, 0.2, 0.9))
	await _sec(CasinoDesk.SINK_IN + 1.0)
	_check("tego samego dnia dalej nie ma czego szukać (%.1f s)" % ev.evict_t, desk.bust and ev.evict_t > 12.0)
	Company.server_sleep()
	_check("po spaniu wszystko od nowa", Company.casino.is_empty() and Company.casino_room() == Company.casino_limit())
	# limit jest, ale konto puste
	await _open()
	ev = house.evening
	ev.today = []
	Company.money = 250
	_at(Vector3(3.3, 0.2, -1.9))
	desk._ask_buy(250)
	await _lose_all(1.0)
	await _sec(CasinoDesk.SINK_IN + 0.5)
	_check("puste konto też znaczy koniec („%s”)" % desk.buy_text(), desk.bust and ev.evict_t > 13.0)
	Company.money = 500
	await _sec(0.5)
	_check("wpadły pieniądze na konto: można grać dalej", not desk.bust and ev.evict_t < 0.0 and desk.buy_ok())
	# ostatnie 5 zł: żeton jest, ale za mały na jakąkolwiek stawkę
	Company.money = 5
	bank.all_in_used = true
	_at(Vector3(3.3, 0.2, -1.9))
	desk._ask_buy(5)
	_check("ostatnie 5 zł w żetonach nie starcza na stawkę %d zł" % bank.stake(0), bank.pool == 5 and not desk.can_play())
	Company.server_casino({"in": Company.casino_limit()})
	await _sec(CasinoDesk.SINK_IN + 0.5)
	_check("drobne wracają na konto (%d zł), ochroniarz liczy" % Company.money, desk.bust and bank.pool == 0 and Company.money == 5 and ev.evict_t > 13.0)
	# zapis z czasów zegara: kasyno zamknięte przez czas ma się otworzyć, przez rozbity bank nie
	for q: Array in [[0.0, false], [120.0, true]]:
		Company.casino = {"in": 100, "left": q[0], "over": true}
		Company._save()
		Company.load_save()
		_check("stary zapis, %d s na zegarze: zamknięte = %s" % [q[0], q[1]], bool(Company.casino.get("over", false)) == q[1] and not Company.casino.has("left"))
	Company.casino = {}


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
	await _sec(CasinoEvening.GRACE + 5.0)
	_check("wypłacona wygrana to nie przegrana: ochroniarz nikogo nie rusza", not desk.bust and house.evening.evict_t < 0.0 and _in())

	# wyjście w połowie: zamknięta gra oddaje żetony, a limit zostaje
	bank.server_add(300)
	Company.server_casino_note(bank.pool, bank.evening_wins)
	var money: int = Company.money
	await _open()
	_check("po wczytaniu gry żetony są na koncie (%d zł), limit ten sam" % (Company.money - money), Company.money == money + 300 and Company.casino_room() == 0 and bank.pool == 0)

	await _broke()
	await _bonus()

	# rozbity bank i rangi
	Company.money = 8000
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
