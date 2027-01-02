extends Node
## Autoload: rejestruje akcje wejścia w kodzie, żeby nie trzeba było
## ich ręcznie klikać w Project Settings > Input Map.


func _ready() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("crouch", KEY_CTRL)
	_bind_key("crouch", KEY_C)
	_bind_key("shove", KEY_F)
	_bind_key("flop", KEY_X)
	_bind_key("drop_gear", KEY_G)
	_bind_key("interact", KEY_E)
	_bind_key("camera_toggle", KEY_V)
	_bind_key("notes", KEY_TAB)
	_bind_key("emote", KEY_H)
	_bind_key("phone", KEY_T)  # telefon służbowy (HudPhone)
	_bind_key("voice", KEY_N)  # rozmowa głosowa: wycisz mikrofon albo mów (Voice)
	_bind_key("throw", KEY_R)   # przytrzymaj i puść: rzut (Grabber), sprzęt leci od razu (GearHands)
	_bind_key("radio", KEY_R)   # w aucie: następna stacja
	_bind_key("pocket_1", KEY_1)  # kieszenie na sprzęt (GearHands)
	_bind_key("pocket_2", KEY_2)
	_bind_key("torch", KEY_L)  # latarka (Torch)
	_bind_key("build", KEY_B)  # tryb kreatywny (Builder)
	_bind_key("build_remove", KEY_Z)
	_bind_key("horn", KEY_Q)  # klakson w aucie (VanStyle)
	_bind_key("fork_up", KEY_UP)  # widły wózka widłowego
	_bind_key("fork_down", KEY_DOWN)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	_bind_event("grab", click)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	_bind_event("rotate", right)  # przytrzymaj: mysz obraca trzymaną rzecz (Grabber)
	_bind_event("lean", right)    # pasażer: wychyla się z okna (VanCrew)


## F11 przełącza pełny ekran / okno (przydatne przy testach dwóch instancji na jednym PC).
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F11 and not Couch.split():
		var fullscreen: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _bind_key(action: StringName, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	_bind_event(action, ev)


func _bind_event(action: StringName, ev: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_add_event(action, ev)
