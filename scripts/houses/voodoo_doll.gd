class_name VoodooDoll
extends Area3D
## Laleczka męża na jej ołtarzyku: ukłuta podskakuje, a pod domem prawdziwy on łapie się za kolano (PlateFight.ouch) i na chwilę przestaje rzucać.

const REST: float = 4.0
const SAY: Array = ["Szpilka w kolano. Na dworze ktoś krzyknął.", "Szpilka w plecy. Zbieg okoliczności? Nie sądzę.", "Laleczka ma jego krawat. I jego minę.", "Kolekcja szpilek: pełna. Wyrzuty sumienia: brak w magazynie."]

@export var doll: PackedScene

var _doll: Node3D
var _t: float = REST


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.40, 0.26)
	cs.shape = box
	cs.position.y = 0.14
	add_child(cs)
	_doll = doll.instantiate()
	add_child(_doll)
	WalkinShell.dress(_doll)
	set_process(false)


func interact_text() -> String:
	return "" if _t < REST else "Wbij szpilkę w laleczkę"


func interact() -> void:
	if _t < REST:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_poke(randi() & 0xFFFF)
	else:
		_rpc_poke.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_poke(roll: int) -> void:
	_t = 0.0
	set_process(true)
	GearFx.sound(get_tree(), "res://assets/audio/items/pisk.wav", global_position, 0.0, 1.5, 14.0)
	get_tree().call_group("plate_fight", "ouch", roll)
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 6.0:
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	_t += delta
	var k: float = maxf(1.0 - _t / 1.2, 0.0)
	_doll.position.y = 0.09 * absf(sin(_t * 11.0)) * k
	_doll.rotation = Vector3(0.5 * sin(_t * 17.0), 0.0, 0.6 * sin(_t * 14.0)) * k
	if _t >= REST:
		set_process(false)
