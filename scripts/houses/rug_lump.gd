class_name RugLump
extends Area3D
## Zamiatanie pod dywan: każde [użyj] dorzuca coś pod szmaciany dywanik i guz rośnie. Za siódmym razem dywanik odbija się kurzem i jest znów płaski.

const FULL: int = 7
const SAY: Array = ["Under the rug, crumbs, a remote, and guilt.", "A lump. Tell the mother-in-law it's in style.", "Something squeaked under there. A swept-up sock. Probably.", "The rug has its own terrain now.", "There's room for more. They don't make rugs like this anymore.", "The son-in-law's holding his head. That could go under there too."]

@export var rug: PackedScene
@export var step: float = 0.045

var level: int = 0
var _rug: Node3D
var _h: float = 0.012
var _t: float = 9.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.34, 1.0)
	cs.shape = box
	cs.position.y = 0.17
	add_child(cs)
	_rug = rug.instantiate()
	add_child(_rug)
	WalkinShell.dress(_rug)
	for mi: MeshInstance3D in _rug.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 26.0
	_rug.scale.y = _h


func interact_text() -> String:
	return "" if _t < 0.8 else "Sweep something under the rug"


func interact() -> void:
	if _t < 0.8:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_sweep(randi() & 0xFFFF, (level + 1) % (FULL + 1))
	else:
		_rpc_sweep.rpc(randi() & 0xFFFF, (level + 1) % (FULL + 1))


@rpc("any_peer", "call_local", "reliable")
func _rpc_sweep(roll: int, now: int) -> void:
	level = now
	_t = 0.0
	GearFx.sound(get_tree(), "res://assets/audio/items/szust.wav", global_position, 0.0, 1.1, 12.0)
	var line: String = SAY[roll % SAY.size()]
	if level == 0:
		line = "BOOM! The rug gave it all back. With interest."
		GearFx.puff(get_tree(), global_position + Vector3.UP * 0.3, Color(0.72, 0.66, 0.56), 34, 2.6, 0.22, 1.8, -0.3)
		GearFx.sound(get_tree(), "res://assets/audio/emotes/burp.wav", global_position, 3.0, 0.7, 22.0)
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 6.0:
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func _process(delta: float) -> void:
	if _t > 2.0:
		return
	_t += delta
	var want: float = 0.012 + step * level
	_h = lerpf(_h, want, clampf(delta * 9.0, 0.0, 1.0))
	_rug.scale.y = _h * (1.0 + 0.35 * sin(_t * 22.0) * maxf(1.0 - _t, 0.0))
