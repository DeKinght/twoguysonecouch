class_name CatHunt
extends Node3D
## Siedem kotów babci w siedmiu kątach: pogłaskany mruczy i liczy się do kompletu. Po ostatnim klient (babcia) się rozpływa - nastrój w górę,
## więc i wypłata. Które koty już są policzone, pilnuje host. `spots` = miejsca na podłodze / meblach, `yaws` = dokąd patrzą [stopnie].

const PET: float = 2.2
const MOOD: float = 2.0                   ## premia do nastroju klienta za komplet
const NAMES: Array = ["Whiskers", "Mr. Fluff", "The Other Whiskers", "Chairman", "Miss Doris", "Pork Chop", "The New One"]

@export var models: Array[PackedScene]
@export var spots: PackedVector3Array
@export var yaws: PackedFloat32Array

var found: int = 0                        ## maska bitowa policzonych
var _cats: Array = []


func _ready() -> void:
	for i in spots.size():
		var c := Cat.new()
		c.hunt = self
		c.index = i
		c.model = models[i % models.size()]
		add_child(c)
		c.position = spots[i]
		c.rotation.y = deg_to_rad(yaws[i])
		_cats.append(c)
	if not multiplayer.is_server():
		_rpc_ask.rpc_id(1)


func count() -> int:
	var n: int = 0
	for i in spots.size():
		n += (found >> i) & 1
	return n


func pet(i: int) -> void:
	if multiplayer.is_server():
		_server_pet(multiplayer.get_unique_id(), i)
	else:
		_rpc_pet.rpc_id(1, i)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_pet(i: int) -> void:
	if multiplayer.is_server() and i >= 0 and i < spots.size():
		_server_pet(multiplayer.get_remote_sender_id(), i)


## Kto dołączył w trakcie, dostaje stan.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_rpc_state.rpc_id(multiplayer.get_remote_sender_id(), found)


@rpc("authority", "call_remote", "reliable")
func _rpc_state(mask: int) -> void:
	found = mask


func _server_pet(peer: int, i: int) -> void:
	var fresh: bool = (found >> i) & 1 == 0
	found |= 1 << i
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_petted(peer, i, found, fresh)
	else:
		_rpc_petted.rpc(peer, i, found, fresh)
	if fresh and count() == spots.size():
		var s := get_tree().get_first_node_in_group("job") as JobSession
		if s != null and s.client() != null:
			s.client().gear_mood(MOOD, "All seven! You counted my kitties! What a wonderful child!")


@rpc("authority", "call_local", "reliable")
func _rpc_petted(peer: int, i: int, mask: int, fresh: bool) -> void:
	found = mask
	(_cats[i] as Cat).purr()
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var near: bool = peer == multiplayer.get_unique_id() or (me != null and me.global_position.distance_to(to_global(spots[i])) < 7.0)
	if near or (fresh and count() == spots.size()):
		var line: String = "%s has been counted. Petting's still allowed." % NAMES[i % NAMES.size()]
		if fresh:
			line = "%s! Grandma's cats: %d of %d." % [NAMES[i % NAMES.size()], count(), spots.size()]
			if count() == spots.size():
				line = "The full set, seven cats! Grandma's melting with joy."
				GearFx.confetti(get_tree(), to_global(spots[i]) + Vector3.UP * 0.5, Vector3.UP)
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


## Jeden kot: oddycha, pogłaskany wygina grzbiet i mruczy serduszkami.
class Cat extends StaticBody3D:
	var hunt: CatHunt
	var index: int
	var model: PackedScene
	var _look: Node3D
	var _t: float = 0.0
	var _joy: float = 0.0

	func _ready() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.38, 0.42, 0.40)
		cs.shape = box
		cs.position.y = 0.18
		add_child(cs)
		_look = model.instantiate()
		add_child(_look)
		WalkinShell.dress(_look)
		_t = index * 1.3
		for mi: MeshInstance3D in _look.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 20.0

	func interact_text() -> String:
		return "" if _joy > 0.0 else "Pet the cat"

	func interact() -> void:
		if _joy <= 0.0:
			hunt.pet(index)

	func purr() -> void:
		_joy = PET
		GearFx.sound(get_tree(), "res://assets/audio/emotes/snore.wav", global_position, -4.0, 1.9, 10.0)
		GearFx.word(get_tree(), "MRRR", global_position + Vector3.UP * 0.45, Color(1.0, 0.62, 0.72))
		get_tree().call_group("live", "react", "toy")

	func _process(delta: float) -> void:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_to(global_position) > 14.0:
			return
		_t += delta
		_joy = maxf(_joy - delta, 0.0)
		var j: float = sin(PI * clampf(_joy / PET, 0.0, 1.0))
		_look.scale = Vector3(1.0 - 0.04 * j, 1.0 + 0.012 * sin(_t * 2.2) + 0.13 * j, 1.0 - 0.05 * j)
		_look.rotation.z = 0.10 * j * sin(_t * 9.0)
