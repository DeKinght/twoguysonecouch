extends Node
## Autoload "Net": połączenie (ENet po IP LUB Steam), lobby, lista graczy, start gry.
##
## Reszta gry zna tylko wbudowane `multiplayer` - transport jest wymienny.
## Steam: lobby tworzy/znajduje GodotSteam, a właściwe połączenie (RPC, spawner,
## synchronizatory) niesie SteamMultiplayerPeer. Do GodotSteam odwołujemy się
## dynamicznie (Engine.get_singleton), więc gra działa też, gdy Steam jest niedostępny.

signal player_list_changed
signal looks_changed               ## ktoś zmienił wygląd postaci
signal connected                  ## klient połączył się z hostem
signal connection_failed
signal disconnected_from_host
signal lobby_ready                ## host Steam utworzył lobby
signal lobby_list_received(lobbies: Array)  ## [{id, name, members}]
signal peer_left(peer_id: int)    ## tylko host
signal peer_ready(peer_id: int)   ## tylko host: peer wczytał poziom
signal all_ready                  ## tylko host: wszyscy wczytali poziom
signal world_built(peer_id: int)  ## tylko host: peer ma u siebie miasto (Net.world_builders)

const DEFAULT_PORT: int = 7777
## Po takiej ciszy gracz wypada (połączenie po IP). Wczytywanie Siedziby i miasta zatrzymuje grę na kilka, na słabym
## komputerze kilkanaście sekund i nic wtedy nie odpowiada, a domyślne 5 s wyrzucało kolegę do menu. Zwykłe wyjście
## z gry widać od razu. [ms]
const SILENCE_MIN: int = 30000
const SILENCE_MAX: int = 60000
const MAX_PLAYERS: int = 3
const MENU_SCENE: String = "res://ui/main_menu.tscn"
## Mapy (nazwa -> scena). Gra toczy się w pierwszej, resztę można wybrać tylko w teście lokalnym.
const LEVELS: Dictionary = {
	"HQ (base)": "res://scenes/levels/hq.tscn",
	"Neighborhood (3 houses)": "res://scenes/levels/street.tscn",
	"House (test map)": "res://scenes/levels/house.tscn",
	"Houses (test)": "res://scenes/levels/dom_test.tscn",
	"Casino (building)": "res://scenes/levels/kasyno.tscn",
	"Casino (game test)": "res://scenes/levels/kasyno_test.tscn",
}

## 480 = publiczny testowy App ID Valve ("Spacewar"). Do testów bez wydawania gry.
const STEAM_APP_ID: int = 480
## Znacznik w danych lobby - odfiltrowuje lobby innych gier na tym samym App ID.
const LOBBY_TAG: String = "przeprowadzka-z-piekla-v1"

# Stałe Steama (liczby, bo odwołujemy się do singletona dynamicznie).
const LOBBY_TYPE_PUBLIC: int = 2
const LOBBY_COMPARISON_EQUAL: int = 0
const LOBBY_DISTANCE_WORLDWIDE: int = 3
const ENTER_RESPONSE_SUCCESS: int = 1
const RESULT_OK: int = 1

## Blokuje sterowanie (np. gdy widać ekran podsumowania).
var input_locked: bool = false
## Wybrana przez hosta mapa (ścieżka sceny z LEVELS).
var level_scene: String = LEVELS.values()[0]
var local_name: String = "Player"
var local_port: int = 0           ## port gry na jednym komputerze (host_local)
var status_message: String = ""
## peer_id -> nazwa gracza
var names: Dictionary = {}
## peer_id -> wygląd postaci (WorkerLook), rozsyła host
var looks: Dictionary = {}
## peer_id -> Player (rejestrowane przez same postacie)
var players: Dictionary = {}
var game_started: bool = false
var ready_peers: Array[int] = []
## peer_id -> ziarno miasta, które ma już u siebie (WorldGenerator); tylko host
var world_builders: Dictionary = {}

## Steam
var steam: Object = null          ## singleton GodotSteam albo null
var steam_ready: bool = false
var steam_status: String = ""     ## powód niedostępności Steama (do pokazania w menu)
var lobby_id: int = 0

var _all_ready_emitted: bool = false
var _joining_lobby: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_init_steam()


func _process(_delta: float) -> void:
	if steam != null:
		steam.run_callbacks()


# --- Steam: start -------------------------------------------------------------------

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		steam_status = "GodotSteam addon is missing."
		return
	if not ClassDB.class_exists("SteamMultiplayerPeer"):
		steam_status = "SteamMultiplayerPeer addon is missing (restart the editor)."
		return

	OS.set_environment("SteamAppId", str(STEAM_APP_ID))
	OS.set_environment("SteamGameId", str(STEAM_APP_ID))
	var api: Object = Engine.get_singleton("Steam")
	var result: Dictionary = api.steamInitEx()
	if int(result.get("status", 1)) != 0:
		steam_status = "Steam unavailable: %s" % str(result.get("verbal", "unknown error"))
		return

	steam = api
	steam_ready = true
	local_name = str(steam.getPersonaName())
	steam.connect("lobby_created", _on_lobby_created)
	steam.connect("lobby_joined", _on_lobby_joined)
	steam.connect("lobby_match_list", _on_lobby_match_list)
	steam.connect("join_requested", _on_join_requested)
	steam.initRelayNetworkAccess()


# --- Łączenie: ENet po IP -------------------------------------------------------------

func host_game(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	names = {1: local_name}
	player_list_changed.emit()
	return OK


## Gra na jednym komputerze (Couch): słucha tylko na 127.0.0.1, na pierwszym wolnym porcie. guests = ilu może dołączyć.
func host_local(guests: int) -> Error:
	var err: Error = ERR_CANT_CREATE
	for i in 20:
		var peer := ENetMultiplayerPeer.new()
		peer.set_bind_ip("127.0.0.1")
		local_port = randi_range(20000, 45000)
		err = peer.create_server(local_port, maxi(guests, 1))
		if err != OK:
			continue
		multiplayer.multiplayer_peer = peer
		peer.refuse_new_connections = guests == 0
		names = {1: local_name}
		player_list_changed.emit()
		break
	return err


func join_game(ip: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(ip, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


# --- Łączenie: Steam ------------------------------------------------------------------

## Host: tworzy lobby Steam; dalej zajmuje się nim _on_lobby_created.
func host_game_steam() -> bool:
	if not steam_ready:
		return false
	steam.createLobby(LOBBY_TYPE_PUBLIC, MAX_PLAYERS)
	return true


## Klient: dołącza do lobby; dalej zajmuje się nim _on_lobby_joined.
func join_lobby(id: int) -> bool:
	if not steam_ready or id <= 0:
		return false
	_joining_lobby = true
	steam.joinLobby(id)
	return true


func request_lobby_list() -> void:
	if not steam_ready:
		return
	steam.addRequestLobbyListStringFilter("game", LOBBY_TAG, LOBBY_COMPARISON_EQUAL)
	steam.addRequestLobbyListDistanceFilter(LOBBY_DISTANCE_WORLDWIDE)
	steam.requestLobbyList()


## Otwiera nakładkę Steam z zaproszeniem znajomych (nie działa przy uruchomieniu z edytora).
func invite_friends() -> void:
	if steam_ready and lobby_id != 0:
		steam.activateGameOverlayInviteDialog(lobby_id)


func _on_lobby_created(result: int, new_lobby_id: int) -> void:
	if result != RESULT_OK:
		status_message = "Couldn't create a Steam lobby (code %d)." % result
		connection_failed.emit()
		return
	lobby_id = new_lobby_id
	steam.setLobbyJoinable(lobby_id, true)
	steam.setLobbyData(lobby_id, "game", LOBBY_TAG)
	steam.setLobbyData(lobby_id, "host_name", local_name)

	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: Error = peer.create_host(0)
	if err != OK:
		steam.leaveLobby(lobby_id)
		lobby_id = 0
		status_message = "Couldn't start the Steam host (code %d)." % err
		connection_failed.emit()
		return
	multiplayer.multiplayer_peer = peer
	names = {1: local_name}
	player_list_changed.emit()
	lobby_ready.emit()


func _on_lobby_joined(joined_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if not _joining_lobby:
		return  # to samo zdarzenie dostaje host po utworzeniu lobby
	_joining_lobby = false
	if response != ENTER_RESPONSE_SUCCESS:
		status_message = "Couldn't join the lobby (code %d)." % response
		connection_failed.emit()
		return
	lobby_id = joined_lobby_id
	var host_steam_id: int = int(steam.getLobbyOwner(joined_lobby_id))
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: Error = peer.create_client(host_steam_id, 0)
	if err != OK:
		steam.leaveLobby(lobby_id)
		lobby_id = 0
		status_message = "Couldn't connect to the Steam host (code %d)." % err
		connection_failed.emit()
		return
	multiplayer.multiplayer_peer = peer  # dalej: connected_to_server -> rejestracja nazwy


func _on_lobby_match_list(lobbies: Array) -> void:
	var list: Array = []
	for id in lobbies:
		list.append({
			"id": int(id),
			"name": str(steam.getLobbyData(id, "host_name")),
			"members": int(steam.getNumLobbyMembers(id)),
		})
	lobby_list_received.emit(list)


## Znajomy kliknął "Dołącz do gry" w nakładce Steam.
func _on_join_requested(requested_lobby_id: int, _friend_steam_id: int) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		join_lobby(requested_lobby_id)


func leave() -> void:
	_cancel_loading()
	# Host wychodzi w środku zlecenia: znikający ludzie i auta nie wołają już do gości, których nie ma.
	var link: MultiplayerPeer = multiplayer.multiplayer_peer
	if is_inside_tree() and link != null and link.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		get_tree().call_group("world_generator", "go_silent")
	Couch.stop()                # podzielony ekran oddaje zwykłą sieć, dopiero ją się zamyka
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if steam != null and lobby_id != 0:
		steam.leaveLobby(lobby_id)
	lobby_id = 0
	_joining_lobby = false
	names.clear()
	looks.clear()
	players.clear()
	ready_peers.clear()
	world_builders.clear()
	game_started = false
	_all_ready_emitted = false


func get_player_name(peer_id: int) -> String:
	return names.get(peer_id, "Player %d" % peer_id)


# --- Wygląd postaci -----------------------------------------------------------------

func look_of(peer_id: int) -> Dictionary:
	if Couch.split() and peer_id == 2:
		return Settings.mate["look"]
	return Settings.look if peer_id == multiplayer.get_unique_id() else looks.get(peer_id, WorkerLook.DEFAULT)


## Zmienia wygląd własnej postaci: zapisuje go i pokazuje reszcie ekipy.
func set_look(look: Dictionary) -> void:
	Settings.set_look(look)
	looks_changed.emit()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	if multiplayer.is_server():
		_share_looks()
	else:
		_rpc_register_look.rpc_id(1, Settings.look)


func _share_looks() -> void:
	looks[1] = Settings.look
	_rpc_set_looks.rpc(looks)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_register_look(look: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	looks[multiplayer.get_remote_sender_id()] = WorkerLook.clean(look)
	_share_looks()
	looks_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_set_looks(new_looks: Dictionary) -> void:
	looks = new_looks
	looks_changed.emit()


# --- Rejestr postaci ----------------------------------------------------------------

func register_player(player: Node) -> void:
	players[player.get_multiplayer_authority()] = player


func unregister_player(player: Node) -> void:
	var id: int = player.get_multiplayer_authority()
	if players.get(id) == player:
		players.erase(id)


func get_player(peer_id: int) -> Player:
	return players.get(peer_id) as Player


## Gracz przy tym ekranie. Rzeczy ze świata podają siebie: na podzielonym ekranie "mój" gracz to dla nich ten bliższy (Couch).
func me(near: Node3D = null) -> Player:
	if not multiplayer.has_multiplayer_peer():
		return null
	var mine_now: Player = get_player(multiplayer.get_unique_id())
	if near == null or not Couch.split() or Couch.who in [Couch.ONE, Couch.TWO] or not near.is_inside_tree():
		return mine_now
	var other: Player = get_player(2)
	if mine_now == null or other == null:
		return mine_now if other == null else other
	var at: Vector3 = near.global_position
	return mine_now if mine_now.global_position.distance_squared_to(at) <= other.global_position.distance_squared_to(at) else other


## Czy to gracz przy tym ekranie ("czy to ja" w wiadomościach do wszystkich). Na podzielonym ekranie obaj.
func mine(peer_id: int) -> bool:
	if Couch.split() and not Couch.who in [Couch.ONE, Couch.TWO]:
		return peer_id in [1, 2]
	return peer_id == multiplayer.get_unique_id()


# --- Start gry ----------------------------------------------------------------------

## Tylko host.
func start_game() -> void:
	if not multiplayer.is_server() or game_started:
		return
	if steam != null and lobby_id != 0:
		steam.setLobbyJoinable(lobby_id, false)  # nikt nowy nie dołączy w trakcie gry
	_rpc_load_level.rpc(level_scene)


## Tylko host: ten sam poziom od nowa u wszystkich (nowa firma po bankructwie).
func restart_level() -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		input_locked = false
		_load_level(get_tree().current_scene.scene_file_path)
	else:
		_rpc_load_level.rpc(level_scene)


## Każdy peer woła to po wczytaniu poziomu.
func notify_level_ready() -> void:
	_rpc_level_ready.rpc_id(1)


@rpc("authority", "call_local", "reliable")
func _rpc_load_level(scene_path: String) -> void:
	if not scene_path in LEVELS.values():
		scene_path = LEVELS.values()[0]
	level_scene = scene_path
	game_started = true
	ready_peers.clear()
	world_builders.clear()
	_all_ready_emitted = false
	input_locked = false
	Ledger.reset()
	AwardTracker.reset()
	_load_level(level_scene)


var _load_id: int = 0  ## zmienia się, gdy trwające wczytywanie jest już nieaktualne


## Wczytuje poziom w tle pod ekranem wczytywania. Ekran znika, gdy własna postać już stoi w poziomie.
func _load_level(path: String) -> void:
	_load_id += 1
	var id: int = _load_id
	var tree: SceneTree = get_tree()
	var screen := LoadingScreen.open("HQ" if path == LEVELS.values()[0] else "Test map")
	tree.unload_current_scene.call_deferred()  # stary poziom nie może już nic wysyłać ani zapisywać
	ResourceLoader.load_threaded_request(path)
	var part: Array = []
	while ResourceLoader.load_threaded_get_status(path, part) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		screen.set_progress(float(part[0]) * 0.7)
		await tree.process_frame
		if id != _load_id:
			return
	await tree.process_frame
	if id != _load_id:
		return
	screen.set_progress(0.75)
	screen.set_step("Arranging the furniture")
	await screen.drawn()
	if id != _load_id:
		return
	tree.change_scene_to_packed(ResourceLoader.load_threaded_get(path))
	await tree.scene_changed
	# Od tej chwili szef może ruszyć ze zleceniem, a ekran wczytywania miasta zastępuje i kasuje ten.
	if is_instance_valid(screen):
		screen.set_progress(0.9)
		screen.set_step("Waiting for the rest of the crew")
	var give_up: int = Time.get_ticks_msec() + 30000
	while id == _load_id and get_player(multiplayer.get_unique_id()) == null and Time.get_ticks_msec() < give_up:
		await tree.process_frame
	if id != _load_id:
		return
	if is_instance_valid(screen):
		screen.set_step("Preparing graphics")
	var pc := tree.get_first_node_in_group("job_computer") as JobComputer
	if pc != null:
		await pc.prepare()
		if id != _load_id:
			return
	await ShaderWarmup.settle(tree)
	if id == _load_id and is_instance_valid(screen):
		screen.close()


func _cancel_loading() -> void:
	_load_id += 1
	LoadingScreen.dismiss()


## Tylko host: wszyscy wracają do lobby (połączenie zostaje).
func return_to_lobby() -> void:
	if multiplayer.is_server():
		if steam != null and lobby_id != 0:
			steam.setLobbyJoinable(lobby_id, true)
		_rpc_back_to_lobby.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_back_to_lobby() -> void:
	_cancel_loading()
	game_started = false
	ready_peers.clear()
	_all_ready_emitted = false
	input_locked = false
	get_tree().change_scene_to_file(MENU_SCENE)


@rpc("any_peer", "call_local", "reliable")
func _rpc_level_ready() -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1  # wywołanie lokalne hosta
	if id in ready_peers:
		return
	ready_peers.append(id)
	peer_ready.emit(id)
	_check_all_ready()


## Gość woła to, gdy miasto ze zlecenia już u niego stoi. Dopiero wtedy host pokazuje mu rzeczy z tego miasta: pakiet do przedmiotu,
## którego jeszcze nie ma, przepada na dobre i mebel stałby u gościa w miejscu do końca zlecenia.
func notify_world_built(world_seed: int) -> void:
	if not multiplayer.is_server():
		_rpc_world_built.rpc_id(1, world_seed)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_world_built(world_seed: int) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	world_builders[id] = world_seed
	world_built.emit(id)


func _check_all_ready() -> void:
	if _all_ready_emitted or not (1 in ready_peers):
		return  # host musi mieć wczytany poziom, żeby ktokolwiek mógł się spawnować
	if Couch.split() or ready_peers.size() >= multiplayer.get_peers().size() + 1:
		_all_ready_emitted = true
		all_ready.emit()


# --- Lista graczy -------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register_name(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	names[multiplayer.get_remote_sender_id()] = player_name.substr(0, 20)
	_rpc_set_names.rpc(names)


@rpc("authority", "call_local", "reliable")
func _rpc_set_names(new_names: Dictionary) -> void:
	names = new_names
	player_list_changed.emit()


# --- Zdarzenia sieci ----------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server() and game_started:
		multiplayer.multiplayer_peer.disconnect_peer(id)  # brak dołączania w trakcie gry (MVP)
		return
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet != null and (multiplayer.is_server() or id == 1):   # klient ma bezpośrednie połączenie tylko z hostem
		enet.get_peer(id).set_timeout(0, SILENCE_MIN, SILENCE_MAX)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	names.erase(id)
	looks.erase(id)
	ready_peers.erase(id)
	world_builders.erase(id)
	_rpc_set_names.rpc(names)
	peer_left.emit(id)
	if game_started:
		_check_all_ready()


func _on_connected_to_server() -> void:
	_rpc_register_name.rpc_id(1, local_name)
	_rpc_register_look.rpc_id(1, Settings.look)
	connected.emit()


func _on_connection_failed() -> void:
	leave()
	status_message = "Couldn't connect to the host."
	connection_failed.emit()


func _on_server_disconnected() -> void:
	leave()
	status_message = "Lost connection to the host."
	disconnected_from_host.emit()
	get_tree().change_scene_to_file(MENU_SCENE)
