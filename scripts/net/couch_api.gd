class_name CouchApi
extends MultiplayerAPIExtension
## "Sieć" podzielonego ekranu: dwóch graczy w jednej grze, bez żadnego połączenia.
##
## Gra cały czas rozmawia przez `multiplayer`: gracz 1 jest szefem (host), gracz 2 dzwoni do niego przez RPC. Tutaj te rozmowy nigdzie nie lecą,
## tylko wołają tę samą funkcję na tej samej rzeczy, za to w imieniu właściwego gracza (Couch.who):
## - do wszystkich (.rpc): świat jest jeden, więc działa się raz, a pytania "czy to ja" odpowiadają za obu (Net.mine, Net.me),
## - do szefa albo do drugiego gracza (.rpc_id): czeka do następnej klatki, tak jak w sieci.
## Gałąź drugiego widoku ma własne egzemplarze (part), żeby jego HUD i ekrany zawsze wiedziały, czyje są.

enum {WORLD, BODY, SCREEN}        ## świat i pierwszy gracz; postać drugiego gracza; HUD i ekrany drugiego gracza

const LONG: int = 4000            ## tyle wiadomości najwyżej czeka (gdy coś się zapętli)

static var _post: Array = []
static var _sender: int = 0
static var _local: Dictionary = {}     ## skrypt -> {metoda: czy też u siebie}

var part: int = WORLD
var _link := Link.new()


func _init(what: int = WORLD) -> void:
	part = what


static func clear() -> void:
	_post.clear()
	_sender = 0


func _get_unique_id() -> int:
	match part:
		SCREEN:
			return 2
		BODY:
			return 2 if Couch.who == Couch.TWO or Couch.who == Couch.ANY else 1
	return 2 if Couch.who == Couch.TWO else 1


func _get_peer_ids() -> PackedInt32Array:
	return [1] if _get_unique_id() == 2 else [2]


func _get_remote_sender_id() -> int:
	return _sender


func _get_multiplayer_peer() -> MultiplayerPeer:
	return _link


func _set_multiplayer_peer(_peer: MultiplayerPeer) -> void:
	pass


func _object_configuration_add(_object: Object, _what: Variant) -> Error:
	return OK


func _object_configuration_remove(_object: Object, _what: Variant) -> Error:
	return OK


func _rpc(peer: int, object: Object, method: StringName, args: Array) -> Error:
	var me: int = _get_unique_id()
	if peer <= 0:
		if peer != -me and _here_too(object, method):
			_run(object, method, args, me, Couch.TWO if me == 2 else Couch.WORLD)
		return OK
	if peer == me:
		if _here_too(object, method):
			_run(object, method, args, me, Couch.TWO if me == 2 else Couch.ONE)
		return OK
	if _post.size() < LONG:
		_post.append([object.get_instance_id(), method, args.duplicate(true), me, peer])
	return OK


func _poll() -> Error:
	if part != WORLD or _post.is_empty():
		return OK
	var now: Array = _post
	_post = []
	for m: Array in now:
		var object: Object = instance_from_id(m[0])
		if object == null or object is Node and not (object as Node).is_inside_tree():
			continue
		_run(object, m[1], m[2], m[3], Couch.TWO if m[4] == 2 else Couch.ONE)
	return OK


## Wiadomość od szefa do obu graczy naraz.
static func at_home(object: Object, method: StringName, args: Array) -> void:
	_run(object, method, args, 1, Couch.WORLD)


static func _run(object: Object, method: StringName, args: Array, from: int, who: int) -> void:
	var was: int = Couch.who
	var by: int = _sender
	Couch.who = who
	_sender = from
	object.callv(method, args)
	_sender = by
	Couch.who = was


## Czy RPC ma "call_local".
static func _here_too(object: Object, method: StringName) -> bool:
	var script: Script = object.get_script()
	if not _local.has(script):
		_local[script] = {}
	var known: Dictionary = _local[script]
	if not known.has(method):
		known[method] = false
		var at: Script = script
		while at != null:
			var all: Variant = at.get_rpc_config()
			if all is Dictionary and all.has(method):
				known[method] = bool(all[method].get("call_local", false))
				break
			at = at.get_base_script()
	return known[method]


## Gra pyta połączenie tylko o to, czy jest (i czy to nie OfflineMultiplayerPeer).
class Link extends MultiplayerPeerExtension:
	func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
		return MultiplayerPeer.CONNECTION_CONNECTED

	func _get_unique_id() -> int:
		return 1

	func _is_server() -> bool:
		return true

	func _get_available_packet_count() -> int:
		return 0

	func _poll() -> void:
		pass

	func _close() -> void:
		pass

	func _disconnect_peer(_peer: int, _force: bool) -> void:
		pass
