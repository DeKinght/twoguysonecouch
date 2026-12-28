class_name TreatJar
extends Area3D
## Słój smakołyków na ladzie sklepu zoologicznego: potrząśnięty zwołuje wszystkich uciekinierów z klatek (ItemQuirk "cage"). Biegną pod
## ladę i siedzą tam przez chwilę - wtedy da się ich spokojnie połapać. Spód słoja w (0, 0, 0).

const REST: float = 18.0
const LURE: float = 13.0
const SAY_NONE: Array = ["Everybody's in their cage. Remember that sound.", "Nobody came. Rex looked up with hope.", "You ate one. It tastes like a chicken's past."]
const SAY_COME: Array = ["They heard it! They're running for the counter, grab them!", "Treats work better than your \"here, kitty.\"", "The fugitives are coming back. For a bribe."]

@export var model: PackedScene
@export var gather: Vector3 = Vector3(0, -0.95, 0.75)    ## gdzie się zbiegają (układ słoja)

var rest: float = 0.0
var _jar: Node3D
var _t: float = 9.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.24, 0.30, 0.24)
	cs.shape = box
	cs.position.y = 0.14
	add_child(cs)
	_jar = model.instantiate()
	add_child(_jar)
	WalkinShell.dress(_jar)
	for mi: MeshInstance3D in _jar.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 22.0


func interact_text() -> String:
	return "" if rest > 0.0 else "Shake the treats (calls the fugitives)"


func interact() -> void:
	if rest > 0.0:
		return
	if multiplayer.is_server():
		_shake()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server() and rest <= 0.0:
		_shake()


func _shake() -> void:
	ItemQuirk.call_pets(to_global(gather), LURE)
	var loose: int = 0
	for node in get_tree().get_nodes_in_group("grabbables"):
		if node is Grabbable and (node as Grabbable).is_empty_cage():
			loose += 1
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_shake(loose, randi() & 0xFFFF)
	else:
		_rpc_shake.rpc(loose, randi() & 0xFFFF)


@rpc("authority", "call_local", "reliable")
func _rpc_shake(loose: int, roll: int) -> void:
	rest = REST if loose > 0 else 3.0
	_t = 0.0
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/domy/kolowrotek.wav")
	a.volume_db = 3.0
	a.pitch_scale = 1.8
	a.max_distance = 26.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		var lines: Array = SAY_COME if loose > 0 else SAY_NONE
		get_tree().call_group("hud", "show_alert", lines[roll % lines.size()], "CartoonPanel")


func _process(delta: float) -> void:
	rest = maxf(rest - delta, 0.0)
	_t += delta
	var k: float = clampf(1.0 - _t / 1.1, 0.0, 1.0)
	_jar.rotation = Vector3(0.22 * sin(_t * 31.0), 0.0, 0.30 * sin(_t * 27.0)) * k
	_jar.position = Vector3(0.0, 0.10 * minf(k * 3.0, 1.0) + 0.02 * sin(_t * 40.0) * k, 0.0)
