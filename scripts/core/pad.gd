extends Node
## Autoload "Pad": gra padem od PS4 (i każdym innym z tym samym układem przycisków).
##
## Pad nie dokłada się do przypisanych klawiszy, tylko udaje je: przycisk -> akcja z InputSetup, zależnie od tego, co gracz akurat robi
## (pieszo, za kierownicą, jako pasażer, w minigierce, w menu). Dzięki temu zmiana klawiszy w ustawieniach i pad nie wchodzą sobie w drogę.
## Prawa gałka udaje ruch myszy, więc działa wszędzie tam, gdzie mysz: kamera, obracanie mebla, koło emotek, celowanie w rzutkach.
## W menu lewa gałka wodzi kursorem, krzyżak skacze po przyciskach, ✕ klika, ○ cofa.
##
## Napisy: Settings.event_text pyta Pad.text, a KeyCap Pad.cap, więc podpowiedzi pokazują to, czym gracz właśnie gra.
##
## Na podzielonym ekranie drugi gracz ma drugi egzemplarz (seat = 2, Couch.second). Jego wciśnięcia nie idą przez Input, bo ruszałyby pierwszego:
## zostają tutaj (Keys je stąd czyta), a zdarzenia lecą do jego widoku (Couch.play).

signal switched                          ## gracz przeszedł na pada albo z powrotem na klawiaturę

enum {FOOT, DRIVE, RIDE, GAME, MENU}

const CROSS: String = "✕"
const CIRCLE: String = "○"
const SQUARE: String = "□"
const TRIANGLE: String = "△"
const UP: String = "⇧"
const DOWN: String = "⇩"
const LEFT: String = "⇦"
const RIGHT: String = "⇨"
const STICK_L: String = "Ⓛ"
const STICK_R: String = "Ⓡ"
const OPTIONS: String = "Options"
const SHARE: String = "Share"
const TOUCH: String = "Touchpad"
const BUTTONS: Dictionary = {
	JOY_BUTTON_A: CROSS, JOY_BUTTON_B: CIRCLE, JOY_BUTTON_X: SQUARE, JOY_BUTTON_Y: TRIANGLE, JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_DPAD_UP: UP, JOY_BUTTON_DPAD_DOWN: DOWN, JOY_BUTTON_DPAD_LEFT: LEFT,
	JOY_BUTTON_DPAD_RIGHT: RIGHT, JOY_BUTTON_START: OPTIONS, JOY_BUTTON_BACK: SHARE, JOY_BUTTON_TOUCHPAD: TOUCH,
}
## Przyciski, które są na padzie (KeyCap rysuje je po swojemu).
const MARKS: Array[String] = [CROSS, CIRCLE, SQUARE, TRIANGLE, UP, DOWN, LEFT, RIGHT, UP + DOWN, STICK_L, STICK_R, "L1", "R1", "L2", "R2", "L3", "R3", OPTIONS, SHARE, TOUCH]

## Co robi przycisk: nazwa akcji albo znak z KEYS.
const ON_FOOT: Dictionary = {
	CROSS: "jump", CIRCLE: "crouch", SQUARE: "interact", TRIANGLE: "shove", "L1": "emote", "R1": "throw", "L2": "rotate", "R2": "grab", "L3": "sprint", "R3": "flop",
	UP: "torch", DOWN: "drop_gear", LEFT: "pocket_1", RIGHT: "pocket_2", SHARE: "notes", TOUCH: "voice", OPTIONS: "ui_cancel",
}
const ON_FOOT_CREATIVE: Dictionary = {TRIANGLE: "build", DOWN: "build_remove", SHARE: "shove"}
const ON_BUILD: Dictionary = {UP: "wheel+", DOWN: "wheel-", "L1": "wheel-", "R1": "wheel+", CIRCLE: "rotate", LEFT: "build_remove"}
const DRIVING: Dictionary = {
	"R2": "move_forward", "L2": "move_back", CROSS: "jump", CIRCLE: "sprint", SQUARE: "interact", TRIANGLE: "radio", "L3": "horn", "L1": "fork_down", "R1": "fork_up",
	SHARE: "notes", TOUCH: "voice", OPTIONS: "ui_cancel",
}
const RIDING: Dictionary = {
	"L2": "lean", "R2": "grab", CROSS: "jump", SQUARE: "interact", TRIANGLE: "radio", SHARE: "notes", TOUCH: "voice", OPTIONS: "ui_cancel",
}
const IN_MENU: Dictionary = {
	CROSS: "LMB", CIRCLE: "ui_cancel", OPTIONS: "ui_cancel", SQUARE: "RMB", UP: "hop", DOWN: "hop", LEFT: "hop", RIGHT: "hop",
}
const IN_GAME: Dictionary = {SQUARE: "interact", OPTIONS: "ui_cancel", TOUCH: "voice"}      ## reszta: MiniGame.pad_key
const SIDES: Dictionary = {UP: Vector2.UP, DOWN: Vector2.DOWN, LEFT: Vector2.LEFT, RIGHT: Vector2.RIGHT}

## Klawisze i mysz, które pad udaje (nazwy jak w podpowiedziach minigierek).
const KEYS: Dictionary = {
	"Space": KEY_SPACE, "Bksp": KEY_BACKSPACE, "←": KEY_LEFT, "→": KEY_RIGHT, "A": KEY_A, "S": KEY_S, "D": KEY_D, "F": KEY_F, "G": KEY_G, "H": KEY_H, "J": KEY_J, "W": KEY_W,
	"1": KEY_1, "2": KEY_2, "3": KEY_3, "4": KEY_4, "5": KEY_5,
}
const CLICKS: Dictionary = {"LMB": MOUSE_BUTTON_LEFT, "RMB": MOUSE_BUTTON_RIGHT, "wheel+": MOUSE_BUTTON_WHEEL_UP, "wheel-": MOUSE_BUTTON_WHEEL_DOWN}
## Te same klawisze w podpowiedziach po polsku i wielkimi literami.
const ALIASES: Dictionary = {"spacja": "Space", "space": "Space", "lmb": "LMB", "lpm": "LMB", "rmb": "RMB", "ppm": "RMB", "mouse": "mouse", "mysz": "mouse", "wheel": "wheel", "kółko": "wheel",
	"esc": "Esc", "e": "E"}

const DEVICE: int = 77                   ## po tym numerze poznajemy własne, udawane zdarzenia
const DEAD: float = 0.16                 ## luz gałek
const PULL: float = 0.35                 ## od ilu wciśnięty jest spust
const TURN_SPEED: float = 3.3            ## kamera przy gałce wychylonej do oporu [rad/s]
const CURSOR_SPEED: float = 1250.0       ## kursor w menu [px/s]
const REPEAT_WAIT: float = 0.36
const REPEAT: float = 0.10

var seat: int = 1                        ## który gracz przy tym ekranie
var active: bool = false                 ## ostatnio grano padem

var _dev: int = 0
var _seen: int = -99999                  ## kiedy ostatnio odezwał się ten pad [ms]
var _mode: int = MENU
var _where: int = 0                      ## w jakiej minigierce albo aucie
var _out: Dictionary = {}                ## przycisk -> co właśnie trzyma
var _latched: Dictionary = {}            ## akcje włączone jednym wciśnięciem (sprint, kucanie)
var _axes: Dictionary = {}               ## akcja -> siła z gałki albo spustu
var _pulled: Dictionary = {"L2": false, "R2": false}
var _again: Dictionary = {}              ## przycisk -> za ile powtórzyć
var _rush: float = 0.0                   ## jak długo gałka kamery jest do oporu
var _scroll: float = 0.0
var _aim: Vector2 = Vector2.ZERO         ## dokąd w kole emotek pokazuje gałka
var _cursor: Vector2 = Vector2.ZERO
var _moving: bool = false
var _warped: int = -99999
var _away: bool = false                  ## okno gry nie jest na wierzchu
var _speed: float = 0.0
var _was_down: bool = false
var _font: Font
var _force: Dictionary = {}              ## seat 2: akcja -> siła
var _when: Dictionary = {}               ## seat 2: akcja -> [klatka, klatka fizyki, wciśnięta czy puszczona]
var _keys: Dictionary = {}               ## seat 2: udawane klawisze, które są wciśnięte
var _clicks: int = 0                     ## seat 2: maska przycisków myszy


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	Input.joy_connection_changed.connect(_on_connection)
	if seat != 1:
		return
	# Przyciski pada obsługujemy sami: bez tego ✕ w menu klikałby dwa razy (kursor i zaznaczony przycisk).
	for action: StringName in InputMap.get_actions():
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(action, ev)
	for action: String in ["move_left", "move_right", "move_forward", "move_back"]:
		InputMap.action_set_deadzone(action, 0.0)          # luz gałki odejmujemy tutaj
	_font = load("res://assets/ui/fonts/pad.ttf")
	for id: String in ["hud", "label", "marker", "handwriting", "terminal"]:
		var f: Font = load("res://assets/ui/fonts/%s.ttf" % id)
		f.fallbacks = f.fallbacks + [_font]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_away = true
		_let_go()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = false


## Rozładowany albo odłączony pad: gra staje w menu, zamiast iść dalej sama.
func _on_connection(device: int, connected: bool) -> void:
	if connected or device != _dev or not active:
		return
	_let_go()
	_seen = -99999
	if _mode != MENU and not _away:
		_send("ui_cancel", true)
		_send("ui_cancel", false)


## Pad, na którym gra ten gracz.
func device() -> int:
	return _dev


## Drugi gracz gra tylko tym padem (Couch).
func take_over(id: int) -> void:
	if _dev != id:
		_let_go()
	_dev = id
	_seen = -99999
	_use(true)


## Widok, po którym jeździ kursor tego gracza.
func _view() -> Viewport:
	return Couch.view if _apart() else get_tree().root


## Drugi gracz na swojej połowie. Gdy ekran jest na całą szerokość (menu, podsumowanie), jego pad rusza tym samym co pierwszy.
func _apart() -> bool:
	return seat == 2 and Couch.own_cursor()


func center_pointer() -> void:
	if _cursor == Vector2.ZERO or not _view().get_visible_rect().has_point(_cursor):
		_cursor = _view().get_visible_rect().size * 0.5


## Kursor: prawdziwa mysz, a na podzielonym ekranie każdy ma własny.
func pointer() -> Vector2:
	return _cursor if Couch.own_cursor() else _view().get_mouse_position()


## Mysz pierwszego gracza na podzielonym ekranie przesuwa ten sam kursor (Couch).
func move_pointer(by: Vector2) -> void:
	_cursor = (_cursor + by).clamp(Vector2.ZERO, _view().get_visible_rect().size - Vector2.ONE)


# --- Wciśnięcia drugiego gracza (Keys) -------------------------------------------------------------------------------

func is_held(action: StringName) -> bool:
	return _force.has(action)


func force(action: StringName) -> float:
	return _force.get(action, 0.0)


## Wciśnięta (albo puszczona) dokładnie w tej klatce.
func just(action: StringName, down: bool) -> bool:
	var w: Array = _when.get(action, [])
	return not w.is_empty() and w[2] == down and w[1 if Engine.is_in_physics_frame() else 0] == (Engine.get_physics_frames() if Engine.is_in_physics_frame() else Engine.get_process_frames())


func clicking(button: MouseButton) -> bool:
	return _clicks & (1 << (button - 1)) != 0


func key_down(key: Key) -> bool:
	return _keys.has(key)


func _note(action: StringName, strength: float) -> void:
	var down: bool = strength > 0.0
	if down != _force.has(action):
		# Pad działa przed fizyką następnej klatki, więc dla niej liczy się numer, który dopiero nadejdzie.
		_when[action] = [Engine.get_process_frames(), Engine.get_physics_frames() + (0 if Engine.is_in_physics_frame() else 1), down]
	if down:
		_force[action] = strength
	else:
		_force.erase(action)


func _mask() -> int:
	return _clicks if _apart() else int(Input.get_mouse_button_mask())


## Udawane zdarzenie: pierwszy gracz dostaje je jak prawdziwe, drugi tylko u siebie.
func _emit(ev: InputEvent) -> void:
	if not _apart():
		Input.parse_input_event(ev)
		return
	if ev is InputEventAction:
		_note(ev.action, ev.strength if ev.pressed else 0.0)
	elif ev is InputEventKey or ev is InputEventMouseButton:
		if ev is InputEventKey:
			if ev.pressed:
				_keys[ev.physical_keycode] = true
			else:
				_keys.erase(ev.physical_keycode)
		elif ev.button_index <= MOUSE_BUTTON_MIDDLE:
			_clicks = _clicks | 1 << (ev.button_index - 1) if ev.pressed else _clicks & ~(1 << (ev.button_index - 1))
		for entry: Array in Settings.ACTIONS:
			if InputMap.event_is_action(ev, entry[0]):
				_note(entry[0], 1.0 if ev.pressed else 0.0)
	Couch.play(ev)


# --- Co gracz akurat robi --------------------------------------------------------------------------------------------

func _me() -> Player:
	if Couch.split():
		return Net.get_player(seat)
	return Net.get_player(multiplayer.get_unique_id()) if multiplayer.has_multiplayer_peer() else null


func _look_around() -> void:
	var p: Player = _me()
	var mode: int = FOOT
	var where: int = 0
	if Couch.mouse_mode != Input.MOUSE_MODE_CAPTURED or seat == 2 and not _apart():
		mode = MENU
	elif p != null and is_instance_valid(p.minigame):
		mode = GAME
		where = p.minigame.get_instance_id()
	elif p != null and is_instance_valid(p.vehicle):
		mode = DRIVE if p.seat == Van.SEAT_DRIVER else RIDE
		where = p.vehicle.get_instance_id()
	if mode != _mode or where != _where:
		_let_go()
		_mode = mode
		_where = where
		_moving = false
		if active:
			refresh()


func _holding(p: Player) -> bool:
	return p != null and p.grabber != null and (p.grabber.is_holding() or p.grabber.is_dragging())


## Co zrobi przycisk w tej chwili.
func _job(button: String, mode: int) -> String:
	var p: Player = _me()
	match mode:
		MENU:
			var screen: Node = _screen()
			var own: String = screen.pad_job(button) if screen != null and screen.has_method("pad_job") else ""
			return own if own != "" else IN_MENU.get(button, "")
		GAME:
			return IN_GAME.get(button, p.minigame.pad_key(button) if p != null and is_instance_valid(p.minigame) else "")
		DRIVE, RIDE:
			if button == UP:
				return "phone"
			return (DRIVING if mode == DRIVE else RIDING).get(button, "")
	if button in [UP, DOWN] and _holding(p):
		return "wheel+" if button == UP else "wheel-"              # bliżej, dalej; przy obracaniu: przechył
	if button == UP and get_tree().get_first_node_in_group("phone_rings") != null:
		return "phone"
	if button == DOWN and p != null and p.gear != null and p.gear.in_hand():
		return "drop_gear"
	if Company.creative:
		if p != null and p.builder != null and p.builder.active() and ON_BUILD.has(button):
			return ON_BUILD[button]
		if ON_FOOT_CREATIVE.has(button):
			return ON_FOOT_CREATIVE[button]
	return ON_FOOT.get(button, "")


## Otwarty ekran z własną obsługą pada (grupa "pad_screen"): pad_job = co robi przycisk, pad_look = prawa gałka (true: nie przewija listy).
func _screen() -> Node:
	for n: Node in get_tree().get_nodes_in_group("pad_screen"):
		if n.get_viewport() == _view() and (not n is CanvasItem or (n as CanvasItem).is_visible_in_tree()):
			return n
	return null


# --- Napisy ----------------------------------------------------------------------------------------------------------

## Znak przycisku, który robi daną akcję (w tej sytuacji, a jak tu nie działa, to tam, gdzie działa).
func text(action: String) -> String:
	if action in ["move_forward", "move_back", "move_left", "move_right"]:
		return "R2" if _mode == DRIVE and action == "move_forward" else ("L2" if _mode == DRIVE and action == "move_back" else STICK_L)
	if action == "phone":
		return UP
	for mode: int in [_mode, FOOT]:
		if mode != MENU:
			for button: String in ON_FOOT:
				if _job(button, mode) == action:
					return button
	for list: Dictionary in [ON_FOOT, ON_FOOT_CREATIVE, DRIVING, RIDING]:
		var at: Variant = list.find_key(action)
		if at != null:
			return at
	return "?"


## Co pokazać na rysowanym klawiszu: przy graniu padem "[LPM]" z podpowiedzi zamienia się w przycisk pada.
func cap(shown: String) -> String:
	if not active or shown in MARKS:
		return shown
	var id: String = ALIASES.get(shown.to_lower(), shown)
	match id:
		"mouse":
			return STICK_R
		"Esc":
			return OPTIONS
	if _mode != GAME:
		return UP + DOWN if id == "wheel" else shown
	var p: Player = _me()
	if p == null or not is_instance_valid(p.minigame):
		return shown
	if id == "E":
		return text("interact")
	if id == "wheel":
		return _game_button(p.minigame, "wheel+") + _game_button(p.minigame, "wheel-")
	var button: String = _game_button(p.minigame, id)
	if button == "" and id == "Space":
		button = _game_button(p.minigame, "LMB")
	if button == "" and id in ["1", "4"]:
		button = LEFT if id == "1" else RIGHT                       # "[1]-[4]: stawka"
	return button if button != "" else shown


## Przycisk pada dla klawisza w minigierce albo "".
func game_cap(key: String) -> String:
	var p: Player = _me()
	return _game_button(p.minigame, key) if p != null and is_instance_valid(p.minigame) else ""


func _game_button(game: MiniGame, key: String) -> String:
	for button: String in ["L1", "R1", "L2", "R2", CROSS, TRIANGLE, CIRCLE, UP, DOWN, LEFT, RIGHT, "L3", "R3"]:
		if game.pad_key(button) == key:
			return button
	return ""


## Napisy z klawiszami na nowo.
func refresh() -> void:
	get_tree().call_group("keycaps", "refit")
	switched.emit()


func _use(on: bool) -> void:
	if on == active:
		return
	active = on
	if not on:
		_let_go()
	refresh()


# --- Przyciski -------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if seat != 1:
		return                                       # dostaje swoje przez feed (Couch.takes)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not Couch.takes(event):
			feed(event)
	elif active and event.device != DEVICE:
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			_use(false)
		elif event is InputEventMouseMotion and event.relative.length() > 3.0 and Time.get_ticks_msec() - _warped > 250:
			_use(false)


## Zdarzenie z pada tego gracza.
func feed(event: InputEvent) -> void:
	var was: int = Couch.who
	if _apart():
		Couch.who = Couch.TWO
	_feed(event)
	Couch.who = was


func _feed(event: InputEvent) -> void:
	if _away or event is InputEventJoypadMotion and absf(event.axis_value) < PULL:
		return
	# Jeden pad widziany dwa razy (np. DS4Windows obok prawdziwego) nie może wciskać wszystkiego podwójnie.
	var now: int = Time.get_ticks_msec()
	if event.device != _dev and now - _seen < 1500:
		return
	_dev = event.device
	_seen = now
	if event is InputEventJoypadButton:
		if event.pressed:
			_use(true)
		_look_around()
		if BUTTONS.has(event.button_index):
			_button(BUTTONS[event.button_index], event.pressed)
	else:
		_use(true)


func _button(button: String, down: bool) -> void:
	if not down:
		_again.erase(button)
		if _out.has(button):
			var old: String = _out[button]
			_out.erase(button)
			_send(old, false)
		return
	if _out.has(button) or LoadingScreen.busy():
		return
	var job: String = _job(button, _mode)
	if job == "":
		return
	if job == "hop":
		_hop(SIDES[button])
		_again[button] = REPEAT_WAIT
		return
	var p: Player = _me()
	if _mode == FOOT and p != null and not p.flying:
		if job in ["sprint", "crouch"]:
			_latch("crouch" if job == "sprint" else "sprint", false)
			_latch(job, not _latched.has(job))
			return
		if job == "jump" and _latched.has("crouch"):
			_latch("crouch", false)                             # z kucania najpierw się wstaje
			return
	_out[button] = job
	if job in ["wheel+", "wheel-", "ui_up", "ui_down"]:
		_again[button] = REPEAT_WAIT
	_send(job, true)


func _latch(action: String, on: bool) -> void:
	if on == _latched.has(action):
		return
	if on:
		_latched[action] = true
	else:
		_latched.erase(action)
	_send(action, on)


func _let_go() -> void:
	for button: String in _out.keys():
		var job: String = _out[button]
		_out.erase(button)
		_send(job, false)
	for action: String in _latched.keys():
		_latch(action, false)
	for action: String in _axes.keys():
		_axis(action, 0.0)
	_again.clear()


## Wciska albo puszcza akcję, klawisz lub przycisk myszy.
func _send(job: String, down: bool) -> void:
	var ev: InputEvent
	if KEYS.has(job):
		var key := InputEventKey.new()
		key.physical_keycode = KEYS[job]
		key.pressed = down
		ev = key
	elif CLICKS.has(job):
		if job.begins_with("wheel") and not down:
			return
		_click(CLICKS[job], down)
		if job.begins_with("wheel"):
			_click(CLICKS[job], false)
		return
	else:
		var act := InputEventAction.new()
		act.action = job
		act.pressed = down
		act.strength = 1.0 if down else 0.0
		ev = act
	ev.device = DEVICE
	_emit(ev)


func _click(button: MouseButton, down: bool, amount: float = 1.0) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = DEVICE
	ev.button_index = button
	ev.pressed = down
	ev.factor = amount
	ev.position = _view().get_final_transform() * pointer()
	ev.global_position = ev.position
	ev.button_mask = _mask()
	if button == MOUSE_BUTTON_LEFT:
		ev.button_mask = (ev.button_mask | MOUSE_BUTTON_MASK_LEFT) if down else (ev.button_mask & ~MOUSE_BUTTON_MASK_LEFT)
	_emit(ev)


func _axis(action: String, value: float) -> void:
	if value < 0.01:
		if _axes.has(action):
			_axes.erase(action)
			if _apart():
				_note(action, 0.0)
			else:
				Input.action_release(action)
	elif absf(value - float(_axes.get(action, 0.0))) > 0.005:
		_axes[action] = value
		if _apart():
			_note(action, value)
		else:
			Input.action_press(action, value)


# --- Gałki i spusty --------------------------------------------------------------------------------------------------

func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(_dev, x), Input.get_joy_axis(_dev, y))
	var far: float = v.length()
	return v / far * minf((far - DEAD) / (0.95 - DEAD), 1.0) if far > DEAD else Vector2.ZERO


func _process(delta: float) -> void:
	var was: int = Couch.who
	if _apart():
		Couch.who = Couch.TWO
	_step(delta)
	Couch.who = was


func _step(delta: float) -> void:
	_look_around()
	if not active or _away:
		return
	var left: Vector2 = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var right: Vector2 = _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if left != Vector2.ZERO or right != Vector2.ZERO:
		_seen = Time.get_ticks_msec()
	for t: Array in [["L2", JOY_AXIS_TRIGGER_LEFT], ["R2", JOY_AXIS_TRIGGER_RIGHT]]:
		_trigger(t[0], Input.get_joy_axis(_dev, t[1]))
	for button: String in _again.keys():
		_again[button] -= delta
		if _again[button] <= 0.0:
			_again[button] = REPEAT
			if _mode == MENU and not _out.has(button):
				_hop(SIDES[button])
			else:
				_send(_out[button], true)
	match _mode:
		MENU:
			_menu_sticks(left, right, delta)
		DRIVE:
			_axis("move_left", pow(maxf(-left.x, 0.0), 1.5))
			_axis("move_right", pow(maxf(left.x, 0.0), 1.5))
			_look(right, delta)
		RIDE:
			_look(right, delta)
		_:
			var p: Player = _me()
			if _wheel_open(p):                                   # w kole wybiera się dowolną gałką, postać stoi
				right = right if right.length() > left.length() else left
				left = Vector2.ZERO
			_axis("move_left", maxf(-left.x, 0.0))
			_axis("move_right", maxf(left.x, 0.0))
			_axis("move_forward", maxf(-left.y, 0.0))
			_axis("move_back", maxf(left.y, 0.0))
			if left.length() < 0.25:
				_latch("sprint", false)
			if p != null and p.flying:
				_latch("crouch", false)                          # w locie kucanie to zniżanie
			if _mode == GAME and p != null and is_instance_valid(p.minigame) and p.minigame.pad_cursor():
				right = (right + left).limit_length(1.0)
			_look(right, delta)
	_feel()


func _trigger(button: String, value: float) -> void:
	if _mode == DRIVE:
		_axis(_job(button, DRIVE), 0.0 if value < 0.05 else value)
	var down: bool = value > (PULL if not _pulled[button] else PULL * 0.6)
	if down == _pulled[button]:
		return
	_pulled[button] = down
	if _mode != DRIVE:
		_button(button, down)


func _wheel_open(p: Player) -> bool:
	return p != null and (p.emotes != null and p.emotes.wheel_open() or p.talk != null and p.talk.wheel_open())


## Prawa gałka = ruch myszy.
func _look(stick: Vector2, delta: float) -> void:
	var p: Player = _me()
	if p == null:
		return
	if _wheel_open(p):
		if stick.length() > 0.45:                                # koło: gałka pokazuje kierunek, puszczona zostawia wybór
			var to: Vector2 = stick.normalized() * 100.0
			if to.distance_to(_aim) > 1.0:
				_mouse(to - _aim)
				_aim = to
		return
	_aim = Vector2.ZERO
	var far: float = stick.length()
	_rush = move_toward(_rush, 1.0 if far > 0.97 and _mode != GAME else 0.0, delta * (2.0 if far > 0.97 else 8.0))
	if far < 0.001:
		return
	var turn: Vector2 = stick * pow(far, 0.9) * TURN_SPEED * Settings.pad_speed * (1.0 + 0.45 * _rush) * delta
	turn.y *= -0.7 if Settings.pad_invert else 0.7
	if _mode == FOOT and not _holding(p) and p.grabber.looked_at != null:
		turn *= 0.62                                             # wolniej, gdy na celowniku jest coś do złapania
	_mouse(turn / maxf(p.mouse_sensitivity * Settings.sensitivity_mult, 0.00001))


func _mouse(by: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.device = DEVICE
	ev.relative = by
	ev.screen_relative = by
	ev.position = pointer()
	ev.global_position = ev.position
	ev.button_mask = _mask()
	if _apart():
		Couch.play(ev, true)
	else:
		get_viewport().push_input(ev, true)


# --- Menu ------------------------------------------------------------------------------------------------------------

func _menu_sticks(left: Vector2, right: Vector2, delta: float) -> void:
	if left != Vector2.ZERO:
		if not _moving:
			_cursor = pointer()
		_moving = true
		var speed: float = CURSOR_SPEED * pow(left.length(), 0.8)
		var under: Control = _view().gui_get_hovered_control()
		if under != null and under.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND and not _out.has(CROSS):
			speed *= 0.6                                         # nad przyciskiem kursor zwalnia
		_put_cursor(_cursor + left * speed * delta)
	else:
		_moving = false
	var screen: Node = _screen()
	if screen != null and screen.has_method("pad_look"):
		if screen.pad_look(right * delta):
			return
	if absf(right.y) < 0.2:
		_scroll = 0.0
		return
	_scroll += absf(right.y) * delta * 14.0
	if _scroll >= 1.0:
		_scroll -= 1.0
		_wheel(right.y > 0.0, 0.6)


func _wheel(down: bool, amount: float) -> void:
	var button: MouseButton = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	_click(button, true, amount)
	_click(button, false, amount)


func _put_cursor(at: Vector2) -> void:
	var view: Viewport = _view()
	var old: Vector2 = _cursor
	_cursor = at.clamp(Vector2.ZERO, view.get_visible_rect().size - Vector2.ONE)
	_warped = Time.get_ticks_msec()
	if not Couch.own_cursor():
		view.warp_mouse(_cursor)
	var ev := InputEventMouseMotion.new()
	ev.device = DEVICE
	var xf: Transform2D = view.get_final_transform()
	ev.position = xf * _cursor
	ev.global_position = ev.position
	ev.relative = xf.basis_xform(_cursor - old)
	ev.screen_relative = ev.relative
	ev.button_mask = _mask()
	_emit(ev)


## Krzyżak: kursor przeskakuje na najbliższy przycisk w tę stronę. Na suwaku lewo i prawo zmieniają wartość, a na końcu listy lista się przewija.
func _hop(way: Vector2) -> void:
	_cursor = pointer()
	var all: Array = []
	_collect(_view(), 0, _view().get_visible_rect(), all)
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	var here: Control = null                                     # na czym stoi kursor
	for e: Array in all:
		if (e[3] as Rect2).has_point(_cursor):
			here = e[2]
	if here is Slider and way.x != 0.0 and (here as Slider).editable:
		var s := here as Slider
		s.value += way.x * maxf((s.max_value - s.min_value) * 0.05, s.step)
		_put_cursor(_spot(s, s.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, s.size)))
		return
	var best: Array = []
	var near: float = INF
	for e: Array in all:
		var c: Control = e[2]
		var r: Rect2 = e[3]
		if c == here or not _clickable(c) or r.size.x < 6.0 or r.size.y < 6.0 or r.has_point(_cursor) and not c is Slider:
			continue
		var to: Vector2 = _spot(c, r)
		var along: float = (r.get_center() - _cursor).dot(way)
		if along < 6.0 or not _on_top(all, c, to):
			continue
		var closest: Vector2 = _cursor.clamp(r.position, r.end)
		var gap: float = absf((closest - _cursor).dot(way.orthogonal()))
		if way.x != 0.0 and gap > r.size.y + 60.0:
			continue                                             # w bok to w bok, nie o dwa wiersze dalej
		var score: float = maxf((closest - _cursor).dot(way), 0.0) + along * 0.25 + gap * 2.5 + absf((to - _cursor).dot(way.orthogonal())) * 0.15
		if score < near:
			near = score
			best = [c, to]
	var list: ScrollContainer = _list_of(here)
	if way.y != 0.0 and list != null and (best.is_empty() or not list.is_ancestor_of(best[0])):
		var bar: VScrollBar = list.get_v_scroll_bar()
		if way.y > 0.0 and bar.value < bar.max_value - bar.page - 1.0 or way.y < 0.0 and bar.value > 1.0:
			list.scroll_vertical += int(way.y * list.size.y * 0.3)
			return
	if not best.is_empty():
		_put_cursor(best[1])


func _spot(c: Control, r: Rect2) -> Vector2:
	if c is HSlider:
		var s := c as HSlider
		return Vector2(lerpf(r.position.x + 10.0, r.end.x - 10.0, inverse_lerp(s.min_value, s.max_value, s.value)), r.get_center().y)
	return r.get_center()


func _clickable(c: Control) -> bool:
	if c is BaseButton:
		return not (c as BaseButton).disabled
	return c is Slider or c is LineEdit or c.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND


func _list_of(c: Control) -> ScrollContainer:
	var n: Node = c
	while n != null:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	return null


func _on_top(all: Array, c: Control, at: Vector2) -> bool:
	for i in range(all.size() - 1, -1, -1):
		if (all[i][3] as Rect2).has_point(at):
			return all[i][2] == c or c.is_ancestor_of(all[i][2])
	return false


## Wszystkie kontrolki, które łapią mysz: [warstwa, kolejność, kontrolka, widoczny prostokąt].
func _collect(n: Node, layer: int, clip: Rect2, out: Array) -> void:
	if n is CanvasLayer:
		if not (n as CanvasLayer).visible:
			return
		layer = (n as CanvasLayer).layer
	elif n is CanvasItem and not (n as CanvasItem).visible:
		return
	elif n is Viewport and n != _view():
		return
	if n is Control:
		var c := n as Control
		var r: Rect2 = (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).intersection(clip)
		if c.clip_contents:
			clip = r
		if c.mouse_filter == Control.MOUSE_FILTER_STOP and r.has_area():
			out.append([layer, out.size(), c, r])
	for kid: Node in n.get_children():
		_collect(kid, layer, clip, out)


# --- Drgania ---------------------------------------------------------------------------------------------------------

func rumble(weak: float, strong: float, time: float) -> void:
	if active and Settings.pad_rumble:
		Input.start_joy_vibration(_dev, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), time)


## Pad czuje stłuczkę (nagła utrata prędkości) i przewrócenie.
func _feel() -> void:
	var p: Player = _me()
	if p == null:
		return
	var now: float = p.vehicle.speed_kmh() if is_instance_valid(p.vehicle) else 0.0
	if is_instance_valid(p.vehicle) and _speed - now > 7.0:
		rumble(0.5, (_speed - now) / 30.0 + 0.3, 0.3)
	_speed = now
	var down: bool = p.is_down()
	if down and not _was_down:
		rumble(0.7, 0.9, 0.35)
	_was_down = down
