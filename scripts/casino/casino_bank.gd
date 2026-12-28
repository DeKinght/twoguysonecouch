class_name CasinoBank
extends Node
## Wspólna pula żetonów ekipy. Stan trzyma host i rozsyła go po każdym ruchu; gry pytają o nią przez CasinoBank.of(tree).
## Wejście do kasyna (kasa, dzienny limit z Company) dojdzie razem z budynkiem - tu wchodzi już gotowa kwota: server_open().
##
##   take - host bierze z puli stawkę gracza (poziom 0-2 albo ALL_IN), give - oddaje wygraną; oba zapamiętują, kto ile postawił i wygrał.
##   Gra płaci dopiero wtedy, gdy wynik widać na stole, więc pula niczego nie zdradza wcześniej.

signal changed
## Ruch na puli u wszystkich: kto, ile (minus = postawił) i w jakiej grze.
signal moved(peer: int, amount: int, game: String)
## Pula doszła do sejfu: bank rozbity.
signal broken
## Host: runda gracza rozliczona; chips = [[stawka, mnożnik, poziom?], ...], won razem ze stawką.
signal settled(peer: int, game: String, chips: Array, won: int)
## Los postawionego mebla u wszystkich: kept = wraca do ekipy, inaczej przepadł.
signal item_done(item: Dictionary, kept: bool)

const GROUP: String = "casino_bank"

var pool: int = 0
var limit: int = 0                     ## podstawa stawek: ile żetonów dziś kupiono (server_open, server_add)
var cap: int = 0                       ## dzienny limit: od niego zależy sejf i najdroższy mebel
var all_in_used: bool = false
var evening: String = ""               ## gra wieczoru (id z CasinoCatalog)
var evening_wins: int = 0              ## ile wygranych dostało dziś jej premię (najwyżej CasinoCatalog.EVENING_WINS)
var totals: Dictionary = {}            ## peer -> [postawił, wygrał]
var best: Dictionary = {}              ## największa wygrana wieczoru: {peer, amount, game}
var is_broken: bool = false
## Mebel klienta na wadze: {name, model, value, peer, game}; peer = 0, dopóki nikt nim nie gra. Wartość = ile klient potrąci za jego brak.
## Wygrana: mebel zostaje, a do puli wpada zysk. Przegrana (mnożnik poniżej 1): mebel przepada.
var item: Dictionary = {}
var quiet: bool = false                ## host: otwarcie w mieście, zanim inni zbudowali swoje kasyno
var riding: int = 0                    ## host: tyle żetonów leży w rundach, które jeszcze trwają
var closed: bool = false               ## na dziś koniec: nowych stawek nie ma
var day: int = 0                       ## które to otwarcie: gry zręcznościowe zaczynają wtedy znowu powoli


static func of(tree: SceneTree) -> CasinoBank:
	return tree.get_first_node_in_group(GROUP) as CasinoBank


## Model mebla: pełna ścieżka (prawdziwa rzecz z busa) albo nazwa w assets/models (testy). null = nie ma czego pokazać.
static func item_model(it: Dictionary) -> PackedScene:
	var m: String = it.get("model", "")
	var path: String = m if m.begins_with("res://") else "res://assets/models/%s.glb" % m
	return load(path) as PackedScene if m != "" and ResourceLoader.exists(path) else null


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	Net.peer_ready.connect(func(peer: int) -> void:
		if multiplayer.is_server() and peer != multiplayer.get_unique_id():
			_rpc_state.rpc_id(peer, _state()))


## Host: ekipa wchodzi z taką pulą; p_limit = podstawa stawek, p_cap = dzienny limit (0 = dziesięć podstaw, w sali bez miasta).
func server_open(chips: int, p_limit: int, p_evening: String = "", p_cap: int = 0) -> void:
	pool = chips
	limit = p_limit
	cap = p_cap if p_cap > 0 else p_limit * 10
	evening = p_evening
	evening_wins = 0
	all_in_used = false
	is_broken = false
	closed = false
	riding = 0
	day += 1
	totals = {}
	best = {}
	_send(0, 0, "")


## Host: dokupione żetony; p_limit = nowa podstawa stawek (0 = bez zmian).
func server_add(chips: int, p_limit: int = 0) -> void:
	pool += chips
	if p_limit > 0:
		limit = p_limit
	_send(0, 0, "")


## Host: wypłata całej puli; zwraca kwotę.
func server_cash_out() -> int:
	var out: int = pool
	pool = 0
	_send(0, 0, "")
	return out


func server_close(yes: bool = true) -> void:
	closed = yes
	_send(0, 0, "")


## Najdroższy mebel, jaki kasa weźmie na wagę.
func item_max() -> int:
	return roundi(cap * CasinoCatalog.ITEM_MOST)


func vault() -> int:
	return cap * CasinoCatalog.VAULT


## Ile wart jest ten poziom stawki (ALL_IN = cała pula).
func stake(level: int) -> int:
	if level == CasinoCatalog.ITEM:
		return int(item.get("value", 0))
	return pool if level == CasinoCatalog.ALL_IN else CasinoCatalog.stake(limit, level)


## "" = można tyle postawić, inaczej powód.
func blocker(level: int) -> String:
	if closed:
		return "That's it for today. Come back tomorrow"
	if level == CasinoCatalog.ITEM:
		return "There's no furniture on the scale" if item.is_empty() else ("The furniture's already in play" if item["peer"] != 0 else "")
	if level == CasinoCatalog.ALL_IN and all_in_used:
		return "You've already gone all in today"
	if pool <= 0:
		return "Get chips from the cashier first"
	return "There's only $%s in the pool" % CasinoCatalog.money(pool) if stake(level) > pool else ""


## Host: bierze stawkę z puli. Zwraca kwotę (0 = nie wyszło).
func server_take(peer: int, level: int, game: String) -> int:
	if blocker(level) != "":
		return 0
	var amount: int = stake(level)
	if level == CasinoCatalog.ITEM:
		item["peer"] = peer
		item["game"] = game
		_send(peer, 0, game)
		return amount
	_take(peer, amount, level, game)
	return amount


## Host: ekipa kładzie mebel na wadze (jeden naraz) albo zabiera go, póki nikt nim nie gra.
func server_put_item(name_: String, model: String, value: int) -> bool:
	if not item.is_empty() or value <= 0 or value > item_max():
		return false
	item = {"name": name_, "model": model, "value": value, "peer": 0, "game": ""}
	_send(0, 0, "")
	return true


func server_take_item_back() -> Dictionary:
	if item.is_empty() or item["peer"] != 0:
		return {}
	var out: Dictionary = item
	item = {}
	_send(0, 0, "")
	return out


## Czy ta stawka to mebel. Stoły podają poziom żetonu; gry z jedną stawką poznaje się po kwocie.
func _is_item(peer: int, amount: int, game: String, level: int) -> bool:
	if item.is_empty() or item["peer"] != peer or item["game"] != game or item["value"] != amount:
		return false
	return level == CasinoCatalog.ITEM or level == -9


func _finish_item(kept: bool) -> void:
	var it: Dictionary = item.duplicate()
	if kept:
		item["peer"] = 0
		item["game"] = ""
	else:
		item = {}
	_tell(&"_rpc_item", [it, kept])


@rpc("authority", "call_local", "reliable")
func _rpc_item(it: Dictionary, kept: bool) -> void:
	item_done.emit(it, kept)


## Host: dokładna kwota z puli (podwojenie w oczku, cała pula na monetę); false = nie ma tyle.
func server_take_amount(peer: int, amount: int, game: String) -> bool:
	if amount <= 0 or amount > pool:
		return false
	_take(peer, amount, -1, game)
	return true


func _take(peer: int, amount: int, level: int, game: String) -> void:
	if level == CasinoCatalog.ALL_IN:
		all_in_used = true
	_book(peer, amount, 0)
	riding += amount
	pool -= amount
	_send(peer, -amount, game)


## Host: wycofana stawka wraca, jakby jej nie było.
func server_refund(peer: int, amount: int, game: String, level: int = -9) -> void:
	if amount <= 0:
		return
	if _is_item(peer, amount, game, level):
		item["peer"] = 0
		item["game"] = ""
		_send(peer, 0, game)
		return
	if level == CasinoCatalog.ALL_IN:
		all_in_used = false
	_book(peer, -amount, 0)
	riding = maxi(riding - amount, 0)
	pool += amount
	_send(peer, amount, game)


## Ile wygranych z premią gry wieczoru jeszcze dziś zostało.
func evening_left() -> int:
	return maxi(CasinoCatalog.EVENING_WINS - evening_wins, 0)


## Przez tyle mnoży się wypłata w tej grze: premia gry wieczoru, dopóki dzisiejsza się nie skończy.
func bonus(game: String, mult: float) -> float:
	return CasinoCatalog.EVENING_BONUS if game == evening and mult > 1.0 and evening_left() > 0 else 1.0


## Host: dokłada do puli wygraną ze stawki; zwraca kwotę. Gra wieczoru płaci wygrane wyżej.
func server_pay(peer: int, amount: int, mult: float, game: String) -> int:
	return server_pay_many(peer, [[amount, mult]], game)


## Host: kilka żetonów naraz [[stawka, mnożnik, poziom?]] - jedna wypłata. Zwraca wartość razem ze stawką (i z meblem, jeśli wrócił).
func server_pay_many(peer: int, chips: Array, game: String) -> int:
	var sum: float = 0.0
	var bet: int = 0
	var held: int = 0                      # wartość mebla, który wraca: liczy się do wygranej, ale nie jest żetonem
	for c: Array in chips:
		bet += int(c[0])
		sum += float(c[0]) * float(c[1]) * bonus(game, c[1])
		if _is_item(peer, c[0], game, int(c[2]) if c.size() > 2 else -9):
			if float(c[1]) >= 1.0:
				held = int(c[0])
			_finish_item(float(c[1]) >= 1.0)
		else:
			riding = maxi(riding - int(c[0]), 0)
	if chips.any(func(c: Array) -> bool: return bonus(game, c[1]) > 1.0):      # jedna runda gracza to jedna wygrana, choćby trafił kilkoma żetonami
		evening_wins += 1
	var won: int = roundi(sum)
	if won <= 0:
		_send(peer, 0, game)
		settled.emit(peer, game, chips, 0)
		return 0
	_book(peer, 0, won - held)
	pool += won - held
	if won - bet > int(best.get("amount", 0)):
		best = {"peer": peer, "amount": won - bet, "game": game}
	var burst: bool = pool >= vault() and vault() > 0 and not is_broken
	if burst:
		is_broken = true
		pool = vault()                  # więcej w sejfie nie ma
	_send(peer, won - held, game)
	settled.emit(peer, game, chips, won)
	if burst:
		_tell(&"_rpc_broken", [])
	return won


func _book(peer: int, bet: int, won: int) -> void:
	var t: Array = totals.get(peer, [0, 0])
	totals[peer] = [int(t[0]) + bet, int(t[1]) + won]


func _state() -> Dictionary:
	return {"pool": pool, "limit": limit, "cap": cap, "all_in": all_in_used, "evening": evening, "evening_wins": evening_wins, "totals": totals, "best": best, "broken": is_broken, "day": day, "item": item, "closed": closed}


func _send(peer: int, amount: int, game: String) -> void:
	_tell(&"_rpc_moved", [_state(), peer, amount, game])


func _tell(method: StringName, args: Array) -> void:
	if not is_inside_tree():               # poziom właśnie znika, a gra oddaje stawkę
		return
	if quiet or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


## Host: cały stan do gracza, u którego kasyno właśnie stanęło.
func server_state_to(peer: int) -> void:
	_rpc_state.rpc_id(peer, _state())


@rpc("authority", "call_local", "reliable")
func _rpc_moved(s: Dictionary, peer: int, amount: int, game: String) -> void:
	_rpc_state(s)
	if amount != 0:
		moved.emit(peer, amount, game)


@rpc("authority", "call_remote", "reliable")
func _rpc_state(s: Dictionary) -> void:
	pool = s["pool"]
	limit = s["limit"]
	cap = s["cap"]
	all_in_used = s["all_in"]
	evening = s["evening"]
	evening_wins = s["evening_wins"]
	totals = s["totals"]
	best = s["best"]
	is_broken = s["broken"]
	day = s["day"]
	closed = s["closed"]
	item = (s["item"] as Dictionary).duplicate()
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_broken() -> void:
	broken.emit()
