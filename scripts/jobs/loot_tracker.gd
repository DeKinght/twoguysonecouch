class_name LootTracker
extends Node
## Lepkie ręce w trwającym zleceniu. Węzeł "Loot" pod JobSession ("World/Job/Loot" - ta sama
## ścieżka u wszystkich, RPC). Łupy leżą na meblach w domu klienta (JobHouse.spawn_loot).
##
##   KIESZEŃ: gracz (Pocketing) zgłasza początek, przerwanie i koniec chowania. Host pamięta, kto
##   teraz chowa (pocketing) - klient (JobClient) co chwilę sprawdza, czy tego nie widzi, i jeśli
##   tak - robi awanturę (catch). Na koniec host sprawdza czas i zabiera rzecz z gry.
##   Zielone pole kółka (LootCatalog.quick_zone) kończy chowanie wcześniej. W kieszeniach mieści się POCKET_MAX rzeczy
##   (pocketed, stan rozsyła host): kto się przewróci, temu wszystko się wysypuje, a E na kumplu oddaje mu ostatnią.
##   REWIZJA (JobClient): przyłapanego klient goni i przeszukuje - fanty wracają do niego (server_confiscate).
##   ZAMÓWIENIE PASERA: jedna z rzeczy bywa poszukiwana (pole "wish") - płaci za nią WISH_MULT razy tyle.
##   CO KLIENT WIDZIAŁ: ktoś niósł jego rzecz (seen) albo chował coś do kieszeni (caught) -
##   przy rozliczeniu tym łatwiej się zorientuje (LootCatalog.find_chance).
##   ROZLICZENIE (host, server_settle - zanim miasto zniknie): co pojechało do Siedziby albo
##   leży w aucie, plus to z kieszeni. Klient może się doliczyć braków - wtedy kara w zapłacie
##   (outcome["fine"], JobCatalog.compute_result), a łup przepada. Reszta: gotówka do kasy firmy
##   (Company.cash), fanty do kryjówki (Company.loot) - sprzeda je paser.

## Tylko u gracza, który chował (Pocketing pokazuje komunikat).
signal pocket_done(ok: bool, text: String)

var items: Array[Grabbable] = []

# Tylko host.
## peer -> {item: Grabbable, t: ms startu}
var pocketing: Dictionary = {}
## Schowane do kieszeni: [{kind, name, value, peer}]
var pocketed: Array[Dictionary] = []
## Nazwy węzłów łupów, które klient widział w czyichś rękach.
var seen: Dictionary = {}
## Ile razy klient przyłapał kogoś na chowaniu do kieszeni.
var caught: int = 0
## Wynik rozliczenia (server_settle): {cash, hideout: [{name, kind, value, price}], found: [nazwy],
## fine, taken} - pusty, dopóki zlecenie się nie skończy.
var outcome: Dictionary = {}


## Gdzie łupy leżały na początku (nazwa węzła -> pozycja).
var _start: Dictionary = {}


func setup(loot_items: Array[Grabbable]) -> void:
	items = loot_items
	for item: Grabbable in items:
		_start[String(item.name)] = item.global_position


## Jak daleko [m] łup jest od miejsca, gdzie leżał.
func moved(item: Grabbable) -> float:
	if item.stowed != null:
		return 0.0      # jedzie w szufladzie razem z meblem
	var p0: Vector3 = _start.get(String(item.name), item.global_position)
	return p0.distance_to(item.global_position)


func _ready() -> void:
	add_to_group("loot_tracker")
	if multiplayer.is_server():
		Net.world_built.connect(_catch_up)


## Host: ktoś dopiero wczytał miasto, a coś już siedzi w kieszeniach.
func _catch_up(_peer: int) -> void:
	if not pocketed.is_empty():
		_share()


static func of(tree: SceneTree) -> LootTracker:
	return tree.get_first_node_in_group("loot_tracker") as LootTracker


func find_item(item_name: String) -> Grabbable:
	for it in items:  # bez typu - schowany/zniszczony łup to zwolniony obiekt
		if is_instance_valid(it) and String((it as Node).name) == item_name:
			return it as Grabbable
	return null


## Rzecz z kieszeni, którą można teraz chować (cała, nikt jej nie trzyma).
static func can_pocket(item: Grabbable) -> bool:
	return item != null and is_instance_valid(item) and not item._destroyed and item.loot != "" \
			and item.pocket_of == 0 and LootCatalog.is_pocket(item.loot) and item.holder_count == 0 and item.carrier == null \
			and (item.stowed == null or item.visible)


# --- Kieszeń ---------------------------------------------------------------------------------

## Gracz (lokalnie): phase 0 - zaczyna chować, 1 - przerwał, 2 - skończył.
func request_pocket(item_name: String, phase: int) -> void:
	if multiplayer.is_server():
		_server_pocket(multiplayer.get_unique_id(), item_name, phase)
	else:
		_rpc_pocket.rpc_id(1, item_name, phase)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_pocket(item_name: String, phase: int) -> void:
	_server_pocket(multiplayer.get_remote_sender_id(), item_name, phase)


func _server_pocket(peer: int, item_name: String, phase: int) -> void:
	if not multiplayer.is_server():
		return
	var item: Grabbable = find_item(item_name)
	match phase:
		0:
			if can_pocket(item) and count_of(peer) < room_of(peer):
				pocketing[peer] = {"item": item, "t": Time.get_ticks_msec()}
		1:
			pocketing.erase(peer)
		2:
			var entry: Dictionary = pocketing.get(peer, {})
			var short: float = LootCatalog.POCKET_TIME * LootCatalog.quick_zone(item_name).x - 0.35
			if not entry.is_empty():
				short -= (Time.get_ticks_msec() - int(entry["t"])) / 1000.0
			if short > 0.0 and short < LootCatalog.POCKET_TIME * 0.5 and not entry.has("late"):
				# Początek dotarł do hosta z opóźnieniem (przycięło grę albo sieć): dolicza resztę czasu zamiast odmówić.
				entry["late"] = true
				await get_tree().create_timer(short).timeout
				if not pocketing.has(peer) or not is_same(pocketing[peer], entry):
					return                     # w tym czasie przerwał albo go przyłapano
				item = find_item(item_name)
				short = 0.0
			pocketing.erase(peer)
			if entry.is_empty() or short > 0.0 or entry["item"] != item or not can_pocket(item) or count_of(peer) >= room_of(peer):
				return
			pocketed.append({"kind": item.loot, "name": item.item_name, "value": roundi(item.value),
					"node": String(item.name), "peer": peer, "wish": item.wanted})
			_share()
			var text: String = "In your pocket: %s ($%d)" % [ClientLines.lower_name(item.item_name), roundi(item.value)]
			_tell(peer, true, text)


## Host: klient zobaczył, jak `peer` chowa coś do kieszeni - przerywamy i zapamiętujemy.
func server_catch(peer: int) -> void:
	caught += 1
	if pocketing.erase(peer):
		_tell(peer, false, "The client caught you!")


func _tell(peer: int, ok: bool, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		Couch.as_peer(peer, _rpc_pocket_done.bind(ok, text))
	elif peer in multiplayer.get_peers():
		_rpc_pocket_done.rpc_id(peer, ok, text)


@rpc("authority", "call_remote", "reliable")
func _rpc_pocket_done(ok: bool, text: String) -> void:
	pocket_done.emit(ok, text)          # na podzielonym ekranie słuchają dwie kieszenie, a mówi się do jednej (Couch.who)


# --- Kieszenie -----------------------------------------------------------------------------------

func count_of(peer: int) -> int:
	return pocketed.filter(func(e: Dictionary) -> bool: return int(e["peer"]) == peer).size()


## Ile rzeczy zmieści: trzy w kieszeniach, z torbą na łupy sześć więcej.
static func room_of(peer: int) -> int:
	var pl := Net.get_player(peer)
	return LootCatalog.POCKET_MAX + (6 if pl != null and pl.gear.wears("loot_bag") else 0)


func worth_of(peer: int) -> int:
	var sum: int = 0
	for e: Dictionary in pocketed:
		if int(e["peer"]) == peer:
			sum += int(e["value"])
	return sum


## Host: stan kieszeni do wszystkich (całość - prościej niż różnice i nic się nie rozjedzie).
func _share() -> void:
	WorldGenerator.tell_crew(self, &"_rpc_pockets", [pocketed.duplicate(true)])


@rpc("authority", "call_local", "reliable")
func _rpc_pockets(state: Array) -> void:
	var where: Dictionary = {}
	pocketed.assign(state)
	for e: Dictionary in pocketed:
		where[e["node"]] = int(e["peer"])
	for it in items:
		if is_instance_valid(it):
			(it as Grabbable).set_pocket(int(where.get(String((it as Node).name), 0)))


@rpc("authority", "call_local", "reliable")
func _rpc_alert(text: String, style: String) -> void:
	get_tree().call_group("hud", "tell", text, style)


func server_alert(text: String, style: String = "CartoonYellow") -> void:
	WorldGenerator.tell_crew(self, &"_rpc_alert", [text, style])


var _was_down: Dictionary = {}
var _wish_said: bool = false


func _physics_process(_delta: float) -> void:
	_wish_sms()
	if not multiplayer.is_server() or not outcome.is_empty():
		return
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl == null:
			continue
		var down: bool = pl.is_down()
		if down and not _was_down.get(peer, false) and count_of(peer) > 0:
			server_spill(peer)
		_was_down[peer] = down


## Host: wszystko z kieszeni leży na podłodze dookoła gracza.
func server_spill(peer: int) -> void:
	var pl := Net.get_player(peer)
	var out: Array = server_take(peer)
	for i in out.size():
		var it: Grabbable = out[i]
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / out.size() + 0.7)
		it.global_position = pl.global_position + way * 0.22 + Vector3.UP * (0.7 + 0.15 * i)
		it.linear_velocity = way * 1.3 + Vector3.UP * 1.5
		it.angular_velocity = way * 5.0
	server_alert("%s just emptied their pockets on the floor!" % Net.get_player_name(peer), "CartoonRed")
	var client := (get_parent() as JobSession).client() if get_parent() is JobSession else null
	if client != null:
		client.on_spill(pl, peer)


## Host: opróżnia kieszenie gracza; zwraca rzeczy, już widoczne i z fizyką.
func server_take(peer: int) -> Array:
	var out: Array = []
	for e: Dictionary in pocketed:
		if int(e["peer"]) == peer:
			var it: Grabbable = find_item(e["node"])
			if it != null:
				out.append(it)
	pocketed.assign(pocketed.filter(func(e: Dictionary) -> bool: return int(e["peer"]) != peer))
	_share()
	return out


## Host: rewizja - klient zabiera wszystko z kieszeni i odkłada przy sobie. Zwraca nazwy.
func server_confiscate(peer: int, at: Vector3) -> PackedStringArray:
	var names: PackedStringArray = []
	var out: Array = server_take(peer)
	for i in out.size():
		var it: Grabbable = out[i]
		names.append(ClientLines.lower_name(it.item_name))
		it.global_position = at + Vector3(0.25 * (i - 1), 0.6 + 0.2 * i, 0)
		it.linear_velocity = Vector3.ZERO
	return names


## Oddaj kumplowi ostatnią rzecz z kieszeni.
func request_pass(to: int) -> void:
	if multiplayer.is_server():
		_server_pass(multiplayer.get_unique_id(), to)
	else:
		_rpc_pass.rpc_id(1, to)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_pass(to: int) -> void:
	_server_pass(multiplayer.get_remote_sender_id(), to)


func _server_pass(from: int, to: int) -> void:
	if not multiplayer.is_server():
		return
	var a := Net.get_player(from)
	var b := Net.get_player(to)
	if from == to or a == null or b == null or a.global_position.distance_to(b.global_position) > 3.5:
		return
	if count_of(to) >= room_of(to):
		_tell(from, false, "%s's pockets are full" % Net.get_player_name(to))
		return
	for i in range(pocketed.size() - 1, -1, -1):
		if int(pocketed[i]["peer"]) == from:
			pocketed[i]["peer"] = to
			_share()
			_tell(from, true, "Passed over: %s" % ClientLines.lower_name(String(pocketed[i]["name"])))
			_tell(to, true, "%s slips something into your pocket: %s" % [Net.get_player_name(from), ClientLines.lower_name(String(pocketed[i]["name"]))])
			return


## Każdy u siebie: wiadomość od pasera, gdy ekipa dojedzie pod dom.
func _wish_sms() -> void:
	if _wish_said:
		return
	var near: Array = Net.players.values().filter(func(p: Player) -> bool: return is_instance_valid(p) and p.is_local)
	for it in items:
		if is_instance_valid(it) and (it as Grabbable).wanted and near.any(func(p: Player) -> bool: return p.global_position.distance_to(_start.get(String((it as Node).name), Vector3.INF)) < 16.0):
			_wish_said = true
			get_tree().call_group("hud", "tell", "Text from the fence: I'm looking for a \"%s.\" I'll pay a lot more than usual." % (it as Grabbable).item_name, "CartoonGreen")
			return


# --- Rozliczenie (host) --------------------------------------------------------------------------

## in_base(punkt) -> czy punkt jest w Siedzibie (poziom). Rzeczy w pace firmowego auta liczą się
## zawsze. Wołać raz, przed JobSession.result() - wynik trafia do outcome.
func server_settle(client: Dictionary, in_base: Callable) -> Dictionary:
	if not outcome.is_empty():
		return outcome
	var taken: Array[Dictionary] = []
	var returned: Array = []      # oddane klientowi w nowym domu
	var reward: int = 0
	var session := get_parent() as JobSession
	for entry: Dictionary in pocketed:
		taken.append(entry)
	for it in items:
		if not is_instance_valid(it):
			continue
		var item := it as Grabbable
		if item._destroyed or item.pocket_of != 0:
			continue
		if session != null and session.holds_loot(item):
			returned.append(item.item_name)
			reward += LootCatalog.reward(item.loot, roundi(item.value))
			continue
		var p: Vector3 = item.global_position
		var in_van: bool = false
		for node in get_tree().get_nodes_in_group("vehicles"):
			if node is Van and (node as Van).is_in_cargo(p):
				in_van = true
		if in_van or bool(in_base.call(p)):
			taken.append({"kind": item.loot, "name": item.item_name, "value": roundi(item.value),
					"node": String(item.name), "peer": item.last_holder_id, "wish": item.wanted})
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var trait_id: String = String(client.get("trait", ""))
	var variant: int = int(client.get("variant", 0))
	var cash: int = 0
	var fine: int = 0
	var found: Array = []
	var hideout: Array = []
	for t: Dictionary in taken:
		var start_value: int = _start_value(String(t["node"]), int(t["value"]))
		var chance: float = LootCatalog.find_chance(t["kind"], trait_id, variant, seen.has(t["node"]), caught > 0) \
				if not client.is_empty() else 0.0
		if rng.randf() < chance:
			found.append(t["name"])
			fine += roundi(start_value * LootCatalog.FOUND_FINE / 10.0) * 10
		elif LootCatalog.is_cash(t["kind"]):
			cash += int(t["value"])
		else:
			var wish: bool = t.get("wish", false)
			hideout.append({"name": String(t["name"]) + (" (on order)" if wish else ""), "kind": t["kind"], "value": int(t["value"]),
					"price": roundi(LootCatalog.fence_price(t["kind"], int(t["value"])) * (LootCatalog.WISH_MULT if wish else 1.0))})
	outcome = {"taken": taken.size(), "cash": cash, "hideout": hideout, "found": found, "fine": fine,
			"caught": caught, "returned": returned, "reward": reward}
	return outcome


## Wartość łupu z oferty (bez szkód) - od niej liczy się kara.
func _start_value(node_name: String, fallback: int) -> int:
	var session := get_parent() as JobSession
	if session != null:
		for lt: Dictionary in session.job.get("loot", []):
			if lt["node"] == node_name:
				return int(lt["value"])
	return fallback
