class_name PivotCase
extends Area3D
## Obrotowy regał w bibliotece dworu: pociągnięta książka obraca go o 180 stopni i odsłania kryjówkę, z której Hieronim nadaje na żywo.
## Drugie pociągnięcie chowa ją z powrotem. Oś w (0, 0, 0), przód = +Z. Kolizję (stałą) dokłada dom.

const TIME: float = 1.5
const PULL: float = 0.52                  ## na czas obrotu regał wysuwa się do pokoju, żeby nie wejść w mur [m]
const OPEN_SAY: Array = ["A secret passage! To a desk. Live.", "Jerome says, \"Hey! You knock! I've got viewers!\"", "The chat says, \"WHO'S THAT IN THE HARD HAT??\"", "Three viewers. Two of them are breathing.", "Jerome's streaming \"Chill Haunting, Episode 341.\""]
const SHUT_SAY: Array = ["Just a bookcase, minding its own business.", "\"Stream interrupted by manual labor.\"", "Bookcase closed. The book was a dictionary. It's always a dictionary."]

@export var streamer: PackedScene         ## duch.glb: siedzi w kryjówce i kiwa się do kamerki

var open: bool = false
var _k: float = 0.0
var _case: Node3D
var _ghost: Node3D
var _t: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.40, 1.30, 0.44)
	cs.shape = box
	cs.position = Vector3(0, 1.30, 0.04)
	add_child(cs)
	_case = (load("res://assets/models/zlecenia/zab_regal.glb") as PackedScene).instantiate()
	add_child(_case)
	WalkinShell.dress(_case)
	if streamer != null:
		_ghost = streamer.instantiate()
		_case.add_child(_ghost)
		for n in _ghost.find_children("*", "CollisionObject3D", true, false):
			n.queue_free()
		_ghost.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.36), Vector3(-0.30, 0.90, -0.22))
	for mi: MeshInstance3D in _case.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 40.0


func interact_text() -> String:
	return "" if is_processing() and _k > 0.0 and _k < 1.0 else ("Push the book back in" if open else "Pull the suspicious book")


func interact() -> void:
	if interact_text() == "":
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_turn(not open, randi() & 0xFFFF)
	else:
		_rpc_turn.rpc(not open, randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_turn(on: bool, roll: int) -> void:
	open = on
	_sound("items/wieko_skrzyp", 3.0)
	HeistSession.noise(global_position, 0.2, "bookcase")
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 7.0:
		await get_tree().create_timer(TIME).timeout
		var lines: Array = OPEN_SAY if on else SHUT_SAY
		get_tree().call_group("hud", "show_alert", lines[roll % lines.size()], "CartoonPanel")


func _process(delta: float) -> void:
	_t += delta
	var before: float = _k
	_k = move_toward(_k, 1.0 if open else 0.0, delta / TIME)
	if _k != before:
		var e: float = _k * _k * (3.0 - 2.0 * _k)
		_case.rotation.y = PI * e
		_case.position.z = PULL * sin(PI * e)
		if _k == 0.0 or _k == 1.0:
			_sound("items/wieko_trzask", 2.0)
	if _ghost != null and _k > 0.4:
		_ghost.position.y = 0.90 + 0.018 * sin(_t * 2.2)
		_ghost.rotation = Vector3(0.05 * sin(_t * 3.1), PI + 0.22 * sin(_t * 1.3), 0.08 * sin(_t * 2.0))


func _sound(file: String, db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 24.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
