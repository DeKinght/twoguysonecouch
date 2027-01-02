class_name Keys
extends RefCounted
## Zamiast `Input` w grze: to samo, tylko że dla gracza, którego kod właśnie się wykonuje. Na podzielonym ekranie drugi gracz ma własny pad i jego
## wciśnięcia nie mogą ruszać pierwszego (Pad z seat = 2 trzyma je u siebie).

static func is_action_pressed(action: StringName) -> bool:
	return Couch.second.is_held(action) if Couch.who == Couch.TWO else Input.is_action_pressed(action)


static func is_action_just_pressed(action: StringName) -> bool:
	return Couch.second.just(action, true) if Couch.who == Couch.TWO else Input.is_action_just_pressed(action)


static func is_action_just_released(action: StringName) -> bool:
	return Couch.second.just(action, false) if Couch.who == Couch.TWO else Input.is_action_just_released(action)


static func get_axis(less: StringName, more: StringName) -> float:
	return Couch.second.force(more) - Couch.second.force(less) if Couch.who == Couch.TWO else Input.get_axis(less, more)


static func get_vector(left: StringName, right: StringName, up: StringName, down: StringName) -> Vector2:
	return Vector2(get_axis(left, right), get_axis(up, down)).limit_length(1.0) if Couch.who == Couch.TWO else Input.get_vector(left, right, up, down)


static func is_mouse_button_pressed(button: MouseButton) -> bool:
	return Couch.second.clicking(button) if Couch.who == Couch.TWO else Input.is_mouse_button_pressed(button)


static func is_physical_key_pressed(key: Key) -> bool:
	return Couch.second.key_down(key) if Couch.who == Couch.TWO else Input.is_physical_key_pressed(key)
