class_name Torch
extends Node3D
## Latarka gracza ([L]): świeci tam, gdzie patrzy. Widzą ją wszyscy, domownicy też. Czołówka (sprzęt "headlamp") świeci szerzej i dalej.

var player: Player
var on: bool = false
var _light: SpotLight3D
var _strong: bool = false


func _ready() -> void:
	top_level = true
	_light = Night.make_torch(0.75)
	_light.visible = false
	add_child(_light)


func _process(_delta: float) -> void:
	if player.is_local and Input.is_action_just_pressed("torch") and not Settings.input_blocked() and player.vehicle == null:
		request(not on)
	_light.visible = on and not player.is_down() and player.gear.couch == null and player.vehicle == null   # w aucie są reflektory
	if not on:
		return
	var strong: bool = player.gear.wears("headlamp")
	if strong != _strong:
		_strong = strong
		_light.light_energy = 5.5 * (1.35 if strong else 0.75)
		_light.spot_angle = 40.0 if strong else 27.0
		_light.spot_range = 20.0 if strong else 15.0
	var cam: Camera3D = player.camera
	var b: Basis = cam.global_basis
	var at: Vector3 = cam.global_position + (Vector3.UP * 0.12 if strong else b * Vector3(0.22, -0.22, -0.15))
	global_transform = Transform3D(b, at)


func request(want: bool) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_on(want)
	else:
		_rpc_on.rpc(want)


@rpc("any_peer", "call_local", "reliable")
func _rpc_on(want: bool) -> void:
	if want != on:
		on = want
		GearFx.sound(get_tree(), "res://assets/audio/domy/pstryk.wav", player.global_position + Vector3.UP * 1.2, -10.0, 1.3, 10.0)
