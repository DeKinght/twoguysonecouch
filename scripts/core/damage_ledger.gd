extends Node
## Autoload "Ledger": rachunek strat. Host zgłasza szkodę (record), a każdy peer
## dostaje ją przez RPC i dopisuje do własnej kopii - dzięki temu ekran
## podsumowania (etap 4) może działać lokalnie u każdego.

signal damage_recorded(peer_id: int, item_name: String, loss: int)

## "Gracz" strat za rzeczy ukradzione przez złodzieja (PedThief).
const THIEF: int = -1
## ...i przez ekipę konkurencji (RivalCrew).
const RIVAL: int = -2

## Wpisy: {peer: int, item: String, loss: int}
var records: Array[Dictionary] = []
var _sum: int = 0                      ## suma strat: HUD pyta o nią co klatkę


func reset() -> void:
	records.clear()
	_sum = 0


## Tylko host. peer_id = 0 oznacza "nikt nie trzymał" (wypadek).
func record(peer_id: int, item_name: String, loss: int) -> void:
	if not multiplayer.is_server() or loss <= 0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_damage(peer_id, item_name, loss)
	else:
		_rpc_damage.rpc(peer_id, item_name, loss)


@rpc("authority", "call_local", "reliable")
func _rpc_damage(peer_id: int, item_name: String, loss: int) -> void:
	records.append({"peer": peer_id, "item": item_name, "loss": loss})
	_sum += loss
	damage_recorded.emit(peer_id, item_name, loss)


## Tylko host: klej oddał część wartości - skreśla ją z ostatnich strat tej rzeczy.
func refund(item_name: String, amount: int) -> void:
	if not multiplayer.is_server() or amount <= 0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_refund(item_name, amount)
	else:
		_rpc_refund.rpc(item_name, amount)


@rpc("authority", "call_local", "reliable")
func _rpc_refund(item_name: String, amount: int) -> void:
	for i in range(records.size() - 1, -1, -1):
		var r: Dictionary = records[i]
		if amount <= 0 or r["item"] != item_name:
			continue
		var cut: int = mini(amount, int(r["loss"]))
		amount -= cut
		r["loss"] = int(r["loss"]) - cut
		_sum -= cut
		if int(r["loss"]) <= 0:
			records.remove_at(i)


func total_lost() -> int:
	return _sum


## peer_id -> suma strat
func totals_by_peer() -> Dictionary:
	var totals: Dictionary = {}
	for r in records:
		var id: int = r["peer"]
		totals[id] = int(totals.get(id, 0)) + int(r["loss"])
	return totals


## Wpisy zgrupowane po (gracz, przedmiot): {peer, item, hits, loss}, najdroższe pierwsze.
func breakdown() -> Array[Dictionary]:
	var grouped: Dictionary = {}
	for r in records:
		var key: String = "%d|%s" % [r["peer"], r["item"]]
		if not grouped.has(key):
			grouped[key] = {"peer": r["peer"], "item": r["item"], "hits": 0, "loss": 0}
		var g: Dictionary = grouped[key]
		g["hits"] = int(g["hits"]) + 1
		g["loss"] = int(g["loss"]) + int(r["loss"])
	var out: Array[Dictionary] = []
	for g in grouped.values():
		out.append(g)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["loss"] > b["loss"])
	return out


func display_name(peer_id: int) -> String:
	if peer_id == 0:
		return "Accident"
	if peer_id == RIVAL:
		return "Competition"
	if peer_id == THIEF:
		return "Thief"
	return Net.get_player_name(peer_id)
