class_name LiftButton
extends StaticBody3D
## Przycisk windy (w kabinie albo na piętrze) - tylko przekazuje naciśnięcie do Lift.

var lift: Lift
var index: int = 0
var inside: bool = false


func setup(owner_lift: Lift, i: int, in_car: bool, size: Vector3) -> void:
	lift = owner_lift
	index = i
	inside = in_car
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	add_child(c)


func interact_text() -> String:
	return lift.button_text(index, inside)


func interact() -> void:
	lift.press(index)
