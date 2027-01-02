extends Node3D
## Poziom: host spawnuje graczy (MultiplayerSpawner rozsyła ich do klientów)
## i odblokowuje synchronizację przedmiotów dla peerów, którzy wczytali poziom.
## Uruchomiony bezpośrednio (F6) działa offline z jednym graczem.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

@onready var players_root: Node3D = $Players
@onready var spawner: MultiplayerSpawner = $PlayerSpawner
@onready var spawn_points: Array[Node] = $SpawnPoints.get_children()


func _ready() -> void:
	spawner.spawn_function = _spawn_player
	if multiplayer.is_server():
		Company.load_save()  # konto i auto hosta (klient mógł mieć w pamięci stan innego hosta)
	Night.active = false  # wyjście do menu w środku włamania nie zostawia nocy na następną grę
	RenderTuning.apply_mood(self)
	var gear := GearWorld.new()  # sprzęt ekipy; stała nazwa = ta sama ścieżka RPC u wszystkich
	gear.name = "Gear"
	add_child(gear)
	var build := BuildWorld.new()  # meble z listy w trybie kreatywnym
	build.name = "Build"
	add_child(build)

	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		Ledger.reset()
		AwardTracker.reset()
		players_root.add_child(_spawn_player({"id": 1, "pos": _spawn_pos(0)}))
		return

	if multiplayer.is_server():
		Net.peer_ready.connect(_on_peer_ready)
		Net.all_ready.connect(_spawn_all_players)
		Net.peer_left.connect(_on_peer_left)
		# Ktoś mógł wczytać poziom, zanim host skończył - nadrabiamy.
		for id in Net.ready_peers:
			_on_peer_ready(id)
	Net.notify_level_ready()


## Wykonuje się na KAŻDYM peerze (hoście i klientach) dla każdego spawnu.
func _spawn_player(data: Dictionary) -> Node:
	var player: Player = PLAYER_SCENE.instantiate()
	var id: int = data["id"]
	player.name = str(id)
	player.position = data["pos"]
	player.skin = data.get("skin", -1)
	player.set_multiplayer_authority(id)  # przed add_child, żeby _ready znało autorytet
	return player


func _spawn_all_players() -> void:
	var ids: Array[int] = [1]
	ids.append_array(multiplayer.get_peers())
	# Każdy gracz dostaje losowy wygląd postaci, bez powtórek (dopóki starczy wariantów).
	var skins: Array = range(CharacterModel.VARIANTS.size())
	skins.shuffle()
	if CharacterModel.MAIN_ONLY:
		skins = [CharacterModel.MAIN_VARIANT]
	if Couch.split():
		spawner.spawn_path = NodePath()       # postacie stawia Couch, nie ma do kogo ich wysyłać
	for i in ids.size():
		var who: Dictionary = {"id": ids[i], "pos": _spawn_pos(i), "skin": skins[i % skins.size()]}
		if Couch.split():
			Couch.seat_player(_spawn_player(who) as Player, players_root)
		else:
			spawner.spawn(who)


func _exit_tree() -> void:
	Couch.clear_view()


func _spawn_pos(index: int) -> Vector3:
	return (spawn_points[index % spawn_points.size()] as Node3D).global_position


func _on_peer_ready(id: int) -> void:
	if id == 1:
		return
	Company.server_send_to(id)
	for pc: Node in get_tree().get_nodes_in_group("job_computer"):
		pc.server_send_to(id)  # stan komputera i rynek ofert (konkurencja)
	for item: Grabbable in get_tree().get_nodes_in_group("grabbables"):
		item.net_sync.set_visibility_for(id, true)
	for vehicle: Van in get_tree().get_nodes_in_group("vehicles"):
		if not vehicle is StolenCar:   # te włącza TrafficManager, gdy klient już je ma
			vehicle.net_sync.set_visibility_for(id, true)


func _on_peer_left(id: int) -> void:
	var player: Node = players_root.get_node_or_null(str(id))
	if player != null:
		var gear := GearWorld.of(get_tree())
		if multiplayer.is_server() and gear != null:
			gear.server_leave(player as Player)
		player.queue_free()
