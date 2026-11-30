class_name DoorSwitch
extends StaticBody3D
## Przełącznik na ścianie (E): otwiera / zamyka podpięte drzwi lub bramę. Potrzebny tam, gdzie
## otwartego skrzydła nie da się już dosięgnąć (brama rolowana chowa się w ścianę).

var door: Door


func _init() -> void:
	collision_layer = 1 | Door.INTERACT_LAYER
	collision_mask = 0


func interact_text() -> String:
	return door.interact_text() if door != null else ""


func interact() -> void:
	if door != null:
		door.interact()
