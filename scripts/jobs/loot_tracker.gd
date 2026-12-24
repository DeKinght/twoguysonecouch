class_name LootTracker
extends Node
## Lepkie ręce w trwającym zleceniu. Węzeł "Loot" pod JobSession ("World/Job/Loot" - ta sama
## ścieżka u wszystkich, RPC). Łupy leżą na meblach w domu klienta (JobHouse.spawn_loot).
##
##   KIESZEŃ: gracz (Pocketing) zgłasza początek, przerwanie i koniec chowania. Host pamięta, kto
##   teraz chowa (pocketing) - klient (JobClient) co chwilę sprawdza, czy tego nie widzi, i jeśli
##   tak - robi awanturę (catch). Na koniec host sprawdza czas i zabiera rzecz z gry.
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
			and LootCatalog.is_pocket(item.loot) and item.holder_count == 0 and item.carrier == null \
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
			if can_pocket(item):
				pocketing[peer] = {"item": item, "t": Time.get_ticks_msec()}
		1:
			pocketing.erase(peer)
		2:
			var entry: Dictionary = pocketing.get(peer, {})
			pocketing.erase(peer)
			if entry.is_empty() or entry["item"] != item or not can_pocket(item):
				return
			if Time.get_ticks_msec() - int(entry["t"]) < int((LootCatalog.POCKET_TIME - 0.6) * 1000.0):
				return
			pocketed.append({"kind": item.loot, "name": item.item_name, "value": roundi(item.value),
					"node": String(item.name), "peer": peer})
			item._server_destroy(false)  # znika po cichu u wszystkich
			var text: String = "Do kieszeni: %s (%d zł)" % [item.item_name.to_lower(), roundi(item.value)]
			_tell(peer, true, text)


## Host: klient zobaczył, jak `peer` chowa coś do kieszeni - przerywamy i zapamiętujemy.
func server_catch(peer: int) -> void:
	if not pocketing.has(peer):
		return
	pocketing.erase(peer)
	caught += 1
	_tell(peer, false, "Klient cię przyłapał!")


func _tell(peer: int, ok: bool, text: String) -> void:
	if peer == multiplayer.get_unique_id():
		_rpc_pocket_done(ok, text)
	else:
		_rpc_pocket_done.rpc_id(peer, ok, text)


@rpc("authority", "call_remote", "reliable")
func _rpc_pocket_done(ok: bool, text: String) -> void:
	pocket_done.emit(ok, text)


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
		if item._destroyed:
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
					"node": String(item.name), "peer": item.last_holder_id})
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
			hideout.append({"name": t["name"], "kind": t["kind"], "value": int(t["value"]),
					"price": LootCatalog.fence_price(t["kind"], int(t["value"]))})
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
