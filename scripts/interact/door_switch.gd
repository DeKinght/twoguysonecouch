class_name DoorSwitch
extends StaticBody3D
## Przełącznik na ścianie (E): otwiera / zamyka podpięte drzwi lub bramę. Potrzebny tam, gdzie
## otwartego skrzydła nie da się już dosięgnąć (brama rolowana chowa się w ścianę).
##
## Wygląd: kaseta z modelu MODEL (tools/blender/gate_switch.py). Węzeł stoi na ścianie, przód
## patrzy w lokalne +Z. Wciska się przycisk góra/dół, a kontrolka pokazuje stan u każdego gracza:
## zielona = gotowa, migający bursztyn = w ruchu, czerwona = zablokowana.

const MODEL: String = "res://assets/models/hq/gate_switch.glb"
const BODY_SIZE: Vector3 = Vector3(0.19, 0.33, 0.1)
const PRESS_DEPTH: float = 0.007
const BLINK_TIME: float = 0.16
const LAMP_READY: Color = Color(0.05, 0.9, 0.15)
const LAMP_MOVING: Color = Color(1.0, 0.42, 0.02)
const LAMP_LOCKED: Color = Color(1.0, 0.03, 0.02)
const LAMP_GLOW: float = 0.9

var door: Door

var _buttons: Dictionary = {}  ## true = góra, false = dół
var _rest: Dictionary = {}
var _press: Tween
var _lamp: StandardMaterial3D
var _time: float = 0.0


func _init() -> void:
	collision_layer = 1 | Door.INTERACT_LAYER
	collision_mask = 0


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = BODY_SIZE
	shape.shape = box
	shape.position.z = BODY_SIZE.z * 0.5
	add_child(shape)
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	model.name = "Model"
	add_child(model)
	_buttons = {true: model.find_child("Przycisk_gora"), false: model.find_child("Przycisk_dol")}
	for up: bool in _buttons:
		_rest[up] = (_buttons[up] as Node3D).position
	_lamp = StandardMaterial3D.new()
	_lamp.roughness = 0.25
	_lamp.emission_enabled = true
	(model.find_child("Kontrolka") as MeshInstance3D).material_override = _lamp


func _process(delta: float) -> void:
	if door == null:
		return
	_time += delta
	var color: Color = LAMP_READY
	var glow: float = LAMP_GLOW
	if door.is_moving():
		color = LAMP_MOVING
		if fmod(_time, BLINK_TIME * 2.0) > BLINK_TIME:
			glow = 0.1
	elif not door.is_open and door.locked_reason != "":
		color = LAMP_LOCKED
	_lamp.albedo_color = color * 0.6
	_lamp.emission = color
	_lamp.emission_energy_multiplier = glow


func interact_text() -> String:
	return door.interact_text() if door != null else ""


func interact() -> void:
	if door != null:
		_press_button(not door.is_open)
		door.interact()


func _press_button(up: bool) -> void:
	if _press != null:
		_press.kill()
	for key: bool in _buttons:
		(_buttons[key] as Node3D).position = _rest[key]
	_press = create_tween()
	_press.tween_property(_buttons[up], "position", _rest[up] - Vector3(0.0, 0.0, PRESS_DEPTH), 0.05)
	_press.tween_interval(0.1)
	_press.tween_property(_buttons[up], "position", _rest[up], 0.14)
