class_name Workbench
extends Node3D
## Stół warsztatowy (Siedziba): E = ulepszanie dostawczaka (menu ModShopMenu).
##
## Jak komputer: przy stole stoi jedna osoba naraz (`user_id` trzyma i rozsyła host),
## pozostali widzą "Warsztat zajęty". Kupno i montaż części idą przez hosta, który
## sprawdza, czy prosi osoba przy stole, i zmienia stan w Company (kasa + części).
## Węzeł musi mieć tę samą nazwę/ścieżkę u każdego gracza (tworzy go skrypt poziomu).

signal state_changed

## peer_id osoby przy stole (0 = wolny).
var user_id: int = 0
## Auto, które ulepszamy (kamera krąży wokół niego).
var van: Van
## Ustawia poziom: zwraca "" gdy warsztat działa, inaczej powód (np. trwa zlecenie).
var blocker_check: Callable

var _screen_ui: ModShopMenu


## Strefa na E: pudło (w układzie stołu) trochę większe niż sam stół, żeby promień trafiał w nią.
func setup(use_box: AABB) -> void:
	var body := StaticBody3D.new()
	body.name = "UseArea"
	body.collision_layer = Door.INTERACT_LAYER  # widzi go tylko promień E, nie blokuje ruchu
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = use_box.size
	shape.shape = box
	shape.position = use_box.get_center()
	body.add_child(shape)
	add_child(body)
	if multiplayer.is_server():
		Net.peer_left.connect(_server_leave)


## Pusty tekst = można korzystać.
func use_blocker() -> String:
	if van == null or not is_instance_valid(van):
		return "There's no van at HQ"
	return blocker_check.call() if blocker_check.is_valid() else ""


# --- Interakcja (Interactor szuka interact/interact_text w rodzicach trafionego ciała) ----

func interact_text() -> String:
	if user_id != 0 and user_id != multiplayer.get_unique_id():
		return "Mod shop in use (%s)" % Net.get_player_name(user_id)
	var blocker: String = use_blocker()
	return "Mod shop: " + blocker if blocker != "" else "Upgrade the van"


func interact() -> void:
	if user_id != 0 or use_blocker() != "":
		return
	if multiplayer.is_server():
		_server_use(multiplayer.get_unique_id())
	else:
		_rpc_use.rpc_id(1)


func request_leave() -> void:
	if multiplayer.is_server():
		_server_leave(multiplayer.get_unique_id())
	else:
		_rpc_leave.rpc_id(1)


func request_buy(cat_id: String, lvl: int) -> void:
	if multiplayer.is_server():
		_server_buy(multiplayer.get_unique_id(), cat_id, lvl)
	else:
		_rpc_buy.rpc_id(1, cat_id, lvl)


func request_plate_text(text: String) -> void:
	if multiplayer.is_server():
		_server_plate_text(multiplayer.get_unique_id(), text)
	else:
		_rpc_plate_text.rpc_id(1, text)


func request_equip(cat_id: String, lvl: int) -> void:
	if multiplayer.is_server():
		_server_equip(multiplayer.get_unique_id(), cat_id, lvl)
	else:
		_rpc_equip.rpc_id(1, cat_id, lvl)


# --- RPC (host) -------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_use() -> void:
	if multiplayer.is_server():
		_server_use(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_leave() -> void:
	if multiplayer.is_server():
		_server_leave(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_buy(cat_id: String, lvl: int) -> void:
	if multiplayer.is_server():
		_server_buy(multiplayer.get_remote_sender_id(), cat_id, lvl)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_equip(cat_id: String, lvl: int) -> void:
	if multiplayer.is_server():
		_server_equip(multiplayer.get_remote_sender_id(), cat_id, lvl)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_plate_text(text: String) -> void:
	if multiplayer.is_server():
		_server_plate_text(multiplayer.get_remote_sender_id(), text)


func _server_plate_text(peer_id: int, text: String) -> void:
	if user_id == peer_id and use_blocker() == "":
		Company.server_set_plate_text(text)


func _server_use(peer_id: int) -> void:
	if user_id == 0 and use_blocker() == "":
		_broadcast(peer_id)


func _server_leave(peer_id: int) -> void:
	if user_id == peer_id:
		_broadcast(0)


func _server_buy(peer_id: int, cat_id: String, lvl: int) -> void:
	if user_id == peer_id and use_blocker() == "":
		Company.server_buy(cat_id, lvl)


func _server_equip(peer_id: int, cat_id: String, lvl: int) -> void:
	if user_id == peer_id and use_blocker() == "":
		Company.server_equip(cat_id, lvl)


func _broadcast(user: int) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_set_user(user)
	else:
		_rpc_set_user.rpc(user)


@rpc("authority", "call_local", "reliable")
func _rpc_set_user(user: int) -> void:
	var was_me: bool = user_id == multiplayer.get_unique_id()
	user_id = user
	var is_me: bool = user_id != 0 and user_id == multiplayer.get_unique_id()
	if is_me and not was_me:
		_open_screen()
	state_changed.emit()


# --- Ekran ------------------------------------------------------------------------------

func _open_screen() -> void:
	var player: Player = Net.get_player(multiplayer.get_unique_id())
	if player == null or _screen_ui != null:
		request_leave()
		return
	_screen_ui = ModShopMenu.new()
	_screen_ui.bench = self
	_screen_ui.player = player
	_screen_ui.closed.connect(func() -> void:
		_screen_ui = null
		request_leave())
	get_parent().add_child(_screen_ui)  # do poziomu - znika razem z nim przy zmianie sceny
