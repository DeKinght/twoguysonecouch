extends Node
## Autoload "Couch": granie lokalnie. Sam (bez Steama) albo we dwóch na podzielonym ekranie.
##
## Podzielony ekran to drugi egzemplarz gry. Cała gra zakłada, że na jednym komputerze siedzi jeden gracz (kamera, HUD, wejście, RPC), więc zamiast
## upychać dwóch w jednym oknie, pierwsze okno zwęża się do połowy ekranu, a na drugiej połowie staje drugie i dołącza do niego przez 127.0.0.1,
## tak jak kolega przez Steama. Dzięki temu wszystko, co działa w sieci, działa i tutaj.
##
## Klawiaturę, mysz i oba pady czyta zawsze PIERWSZE okno (ono jedno jest aktywne), a pada drugiego gracza przesyła do drugiego okna (UDP na
## 127.0.0.1, _link). Numery padów w dwóch programach potrafią się różnić, a nieaktywne okno nie zawsze dostaje pady - tak nie ma to znaczenia.
## Drugie okno nie ma prawdziwej myszy: kursor rysuje sobie samo, a tryb myszy tylko udaje (Couch.mouse_mode zamiast Input.mouse_mode).
##
## Uruchomienie drugiego okna: open() -> ta sama gra z argumentami "-- --couch-guest --couch-port=… --couch-link=… --couch-key=… --couch-rect=x,y,w,h".

signal changed                     ## ktoś wziął pada, pad się odłączył
signal failed(why: String)         ## drugie okno się nie otworzyło
signal guest_left                  ## drugi gracz wyszedł z gry

enum {NONE, SOLO, HOST, GUEST}

const PAD: int = 100               ## numer pada w drugim oknie
const START_TIME: float = 60.0     ## tyle czekamy na drugie okno [s]
const SILENCE: float = 90.0        ## po takiej ciszy drugie okno uznaje, że pierwszego już nie ma [s]
const TWICE: int = 250             ## ten sam przycisk na drugim urządzeniu w tym czasie = jeden pad widziany podwójnie (DS4Windows) [ms]
const HUD_SCALE: float = 1.25      ## HUD na połowie ekranu jest trochę większy; menu, komputer i minigierki potrzebują całej szerokości
const NEAR: float = 5.0            ## gracze blisko siebie: drugie okno milczy, bo pierwsze gra to samo [m]
const FAR: float = 16.0

var role: int = NONE
var two_pads: bool = false         ## false: pierwszy gra na klawiaturze, drugi na padzie
var swapped: bool = false          ## pierwszy gracz po prawej
var host_pad: int = -1
var guest_pad: int = -1
var picking: bool = false          ## w menu: następny wciśnięty przycisk mówi, czyj to pad

var _mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _link: PacketPeerUDP = null
var _key: int = 0
var _pid: int = -1
var _port: int = 0
var _heard: float = -1.0           ## sekundy od ostatniej wiadomości z drugiego okna (-1 = jeszcze nic)
var _heard_at: float = 0.0
var _born: float = 0.0             ## kiedy otwarto drugie okno
var _age: float = 0.0
var _wait: float = 0.0
var _buttons: int = 0
var _axes: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _dirty: bool = false
var _ghosts: Array[int] = []       ## urządzenia, które są kopią innego pada
var _last_press: Dictionary = {}   ## przycisk -> kiedy wciśnięty na zajętym padzie [ms]
var _old: Dictionary = {}          ## okno sprzed podziału
var _away: bool = false
var _been_in: bool = false         ## drugie okno: było już połączone
var _mix: float = -1.0
var _cursor: TextureRect = null


## Tryb myszy. W drugim oknie tylko udawany, a w pierwszym kursor nie wychodzi na cudzą połowę.
var mouse_mode: Input.MouseMode:
	set(v):
		_mouse = v
		match role:
			GUEST:
				if v == Input.MOUSE_MODE_VISIBLE:
					Pad.center_pointer()
				if _cursor != null:
					_cursor.visible = v == Input.MOUSE_MODE_VISIBLE
			HOST:
				Input.mouse_mode = Input.MOUSE_MODE_CONFINED if v == Input.MOUSE_MODE_VISIBLE else v
			_:
				Input.mouse_mode = v
	get:
		return _mouse if split() else Input.mouse_mode


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -110                # przed Padem
	Input.joy_connection_changed.connect(_on_joy)
	if "--couch-guest" in OS.get_cmdline_user_args():
		_be_guest()


## Dwa okna naraz.
func split() -> bool:
	return role == HOST or role == GUEST


static func _seconds() -> float:
	return Time.get_ticks_msec() / 1000.0


## Gra na jednym komputerze, bez Steama.
func local() -> bool:
	return role != NONE


static func _arg(name_of: String, fallback: String = "") -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--couch-%s=" % name_of):
			return a.get_slice("=", 1)
	return fallback


# --- Wybór w menu ----------------------------------------------------------------------------------------------------

func pick(on: bool) -> void:
	picking = on
	if on:
		_ghosts.clear()
		guest_pad = -1
		host_pad = Pad.device() if two_pads and Pad.active else -1
	changed.emit()


func set_two_pads(on: bool) -> void:
	two_pads = on
	pick(true)


func ready_to_play() -> bool:
	return guest_pad >= 0 and (host_pad >= 0 or not two_pads)


## Pad woła to dla każdego zdarzenia z pada. true = to nie jest pad tego gracza.
func takes(event: InputEvent) -> bool:
	if role == GUEST:
		return event.device != PAD
	if role != HOST and not picking:
		return false
	var button := event as InputEventJoypadButton
	var now: int = Time.get_ticks_msec()
	if event.device != host_pad and event.device != guest_pad:
		if button == null or not button.pressed or event.device in _ghosts or ready_to_play():
			return true
		if now - int(_last_press.get(button.button_index, -9999)) < TWICE:
			_ghosts.append(event.device)
			return true
		if two_pads and host_pad < 0:
			host_pad = event.device
		else:
			guest_pad = event.device
		changed.emit()
		_last_press[button.button_index] = now
		return event.device == guest_pad
	if button != null and button.pressed:
		_last_press[button.button_index] = now
	if event.device == host_pad:
		return false
	_feed(event)
	return true


func _on_joy(device: int, connected: bool) -> void:
	if connected:
		_ghosts.erase(device)
	elif device == guest_pad:
		guest_pad = -1
		_buttons = 0
		_axes.fill(0.0)
		_tell(["lost"])
		changed.emit()
	elif device == host_pad:
		host_pad = -1
		changed.emit()


func _feed(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		if event.pressed:
			_buttons |= 1 << event.button_index
		else:
			_buttons &= ~(1 << event.button_index)
		_tell(["pad", _buttons, _axes])        # od razu: szybkie stuknięcie mieści się w jednej klatce
	elif event is InputEventJoypadMotion and event.axis < _axes.size():
		_axes[event.axis] = event.axis_value
		_dirty = true


# --- Pierwsze okno ---------------------------------------------------------------------------------------------------

## Gra sam: gospodarz słucha tylko na tym komputerze, więc zapora Windows o nic nie pyta.
func start_solo() -> Error:
	var err: Error = Net.host_local(0)
	if err == OK:
		role = SOLO
	return err


## Zwęża okno i otwiera drugie. Gdy drugi gracz dołączy, Net.names ma dwa wpisy.
func start_split() -> Error:
	if Engine.is_embedded_in_editor():
		failed.emit("The game runs inside the editor. Turn off \"Embed Game\" in the Game tab.")
		return ERR_UNAVAILABLE
	var err: Error = Net.host_local(1)
	if err != OK:
		return err
	_link = PacketPeerUDP.new()
	err = _link.bind(0, "127.0.0.1")
	if err != OK:
		Net.leave()
		return err
	_mouse = Input.mouse_mode
	picking = false
	role = HOST
	_key = randi()
	_heard = -1.0
	_born = _seconds()
	_age = 0.0
	_buttons = 0
	_axes.fill(0.0)
	var halves: Array[Rect2i] = _halves()
	_squeeze(halves[1] if swapped else halves[0])
	_pid = OS.create_process(OS.get_executable_path(), _guest_args(halves[0] if swapped else halves[1]))
	if _pid <= 0:
		stop()
		Net.leave()
		return ERR_CANT_FORK
	return OK


func _guest_args(half: Rect2i) -> PackedStringArray:
	var out: PackedStringArray = []
	if OS.has_feature("editor"):            # gra odpalona z edytora albo z folderu projektu
		out.append_array(["--path", ProjectSettings.globalize_path("res://")])
	if DisplayServer.get_name() == "headless":                # testy
		out.append("--headless")
	else:                                                     # ten sam sterownik obrazu co tutaj
		out.append_array(["--rendering-method", RenderingServer.get_current_rendering_method(), "--rendering-driver", RenderingServer.get_current_rendering_driver_name()])
	if AudioServer.get_driver_name() == "Dummy":
		out.append_array(["--audio-driver", "Dummy"])
	out.append_array(["--windowed", "--resolution", "%dx%d" % [half.size.x, half.size.y], "--position", "%d,%d" % [half.position.x, half.position.y],
			"--", "--couch-guest", "--couch-port=%d" % Net.local_port, "--couch-link=%d" % _link.get_local_port(), "--couch-key=%d" % _key,
			"--couch-rect=%d,%d,%d,%d" % [half.position.x, half.position.y, half.size.x, half.size.y]])
	return out


static func _halves() -> Array[Rect2i]:
	var screen: int = DisplayServer.window_get_current_screen()
	var all := Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen))
	if not all.has_area():
		all.size = Vector2i(1920, 1080)          # bez okna (testy)
	var left: int = all.size.x / 2
	return [Rect2i(all.position, Vector2i(left, all.size.y)), Rect2i(all.position + Vector2i(left, 0), Vector2i(all.size.x - left, all.size.y))]


func _squeeze(half: Rect2i) -> void:
	var w: Window = get_window()
	_old = {"mode": w.mode, "pos": w.position, "size": w.size, "borderless": w.borderless}
	w.mode = Window.MODE_WINDOWED
	_place(half)
	mouse_mode = _mouse


func _place(half: Rect2i) -> void:
	var w: Window = get_window()
	w.borderless = true
	w.position = half.position
	w.size = half.size
	w.always_on_top = true                 # inaczej pasek zadań zasłania dół ekranu


## Koniec podzielonego ekranu (wyjście do menu, drugi gracz sobie poszedł): okno wraca na cały ekran.
func stop() -> void:
	var was: int = role
	if was == GUEST:
		return
	role = NONE
	if was != HOST:
		return
	_tell(["bye"])
	_link.close()
	_link = null
	var pid: int = _pid
	_pid = -1
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if pid > 0 and OS.is_process_running(pid):
			OS.kill(pid))
	var w: Window = get_window()
	w.always_on_top = false
	w.content_scale_factor = 1.0
	w.borderless = _old["borderless"]
	if _old["mode"] == Window.MODE_WINDOWED:
		w.size = _old["size"]
		w.position = _old["pos"]
	else:
		w.mode = _old["mode"]
	Input.mouse_mode = _mouse


func _exit_tree() -> void:
	if role == HOST and _pid > 0:
		_tell(["bye"])
		OS.kill(_pid)


func _tell(what: Array) -> void:
	if _link != null and (role == GUEST or _heard >= 0.0):
		_link.put_packet(var_to_bytes([_key] + what))


func _process(delta: float) -> void:
	if not split():
		return
	_age = _seconds() - _born               # prawdziwy czas: przy wczytywaniu klatka trwa i kilka sekund
	if _heard >= 0.0:
		_heard = _seconds() - _heard_at
	while _link != null and _link.get_available_packet_count() > 0:
		var got: Variant = bytes_to_var(_link.get_packet())
		if not got is Array or got.size() < 2 or got[0] != _key:
			continue
		if role == HOST and _heard < 0.0:
			_link.set_dest_address(_link.get_packet_ip(), _link.get_packet_port())
		_heard = 0.0
		_heard_at = _seconds()
		if role == HOST:
			_from_guest(got)
		else:
			_from_host(got)
	var in_game: bool = _mouse == Input.MOUSE_MODE_CAPTURED and not LoadingScreen.busy() and get_tree().get_nodes_in_group("split_wide").is_empty()
	var big: float = HUD_SCALE if in_game else 1.0
	if get_window().content_scale_factor != big:
		get_window().content_scale_factor = big
	_wait -= delta
	if role == HOST:
		_run_host()
	else:
		_run_guest()


func _run_host() -> void:
	if _dirty or _wait <= 0.0:
		_dirty = false
		_wait = 0.1
		_tell(["pad", _buttons, _axes])
		_tell(["away", _away])
		if _heard >= 0.0 and _age < 12.0 and not _away_by_choice() and not DisplayServer.window_is_focused():
			get_window().grab_focus()            # drugie okno przy starcie potrafi zabrać klawiaturę
	if _pid > 0 and not OS.is_process_running(_pid):
		_pid = -1
		if multiplayer.get_peers().is_empty() and not Net.game_started:
			_give_up("The second screen didn't open.")
		else:
			_guest_gone()
	elif Net.names.size() < 2 and not Net.game_started and _age > START_TIME and _pid > 0:
		_give_up("The second screen took too long to open.")


func _away_by_choice() -> bool:
	return _heard >= 0.0 and _age > 12.0


func _give_up(why: String) -> void:
	if _pid > 0:
		OS.kill(_pid)
	stop()
	Net.leave()
	failed.emit(why)


func _guest_gone() -> void:
	stop()
	role = SOLO
	guest_left.emit()
	get_tree().call_group("hud", "show_alert", "Player 2 is gone. The whole screen is yours.", "CartoonYellow")


func _from_guest(got: Array) -> void:
	match got[1]:
		"rumble":
			if guest_pad >= 0:
				Input.start_joy_vibration(guest_pad, got[2], got[3], got[4])


func _notification(what: int) -> void:
	if role != HOST:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_away = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		if _age > 12.0:                         # Alt+Tab: oba okna schodzą z wierzchu
			get_window().always_on_top = not _away
		_wait = 0.0
		if not _away:
			mouse_mode = _mouse


func rumble(weak: float, strong: float, time: float) -> void:
	_tell(["rumble", weak, strong, time])


# --- Drugie okno -----------------------------------------------------------------------------------------------------

func _be_guest() -> void:
	role = GUEST
	_born = _seconds()
	_key = _arg("key", "0").to_int()
	_port = _arg("port", "0").to_int()
	_link = PacketPeerUDP.new()
	_link.connect_to_host("127.0.0.1", _arg("link", "0").to_int())
	var r: PackedStringArray = _arg("rect").split(",")
	var w: Window = get_window()
	w.unfocusable = true                        # klawiatura zostaje przy pierwszym graczu
	w.mouse_passthrough = true
	if r.size() == 4:
		w.mode = Window.MODE_WINDOWED
		_place(Rect2i(r[0].to_int(), r[1].to_int(), r[2].to_int(), r[3].to_int()))
	var top := CanvasLayer.new()
	top.layer = 125
	add_child(top)
	_cursor = TextureRect.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_cursor)


## Zamiast menu głównego: drugie okno tylko czeka, aż pierwsze ruszy z robotą.
func wait_screen(menu: Control) -> void:
	var back := ColorRect.new()
	back.color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(back)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 30)
	back.add_child(box)
	var logo := TextureRect.new()
	logo.texture = UITheme.load_texture(UITheme.LOGO_PATH)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(900, 488)
	box.add_child(logo)
	var words := Label.new()
	words.text = "Player 2, grab your gamepad. Player 1 picks the job."
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_font_override("font", BossNote.hand_font())
	words.add_theme_font_size_override("font_size", 52)
	words.add_theme_color_override("font_color", Color("f3dfb8"))
	box.add_child(words)
	mouse_mode = Input.MOUSE_MODE_HIDDEN
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return                                      # powrót do lobby: połączenie trwa
	if _been_in:
		get_tree().quit()
		return
	_been_in = true
	Pad.take_over(PAD)
	Net.connection_failed.connect(get_tree().quit)
	if Net.join_game("127.0.0.1", _port) != OK:
		get_tree().quit()


func _run_guest() -> void:
	if _wait <= 0.0:
		_wait = 0.2
		_tell(["hi"])
	if (_heard < 0.0 and _age > START_TIME) or _heard > SILENCE:
		get_tree().quit()
	_draw_cursor()
	_mix_sound()


func _from_host(got: Array) -> void:
	match got[1]:
		"pad":
			_play_pad(got[2], got[3])
		"away":
			if _away != got[2] and _age > 12.0:
				get_window().always_on_top = not got[2]
			_away = got[2]
		"lost":
			_play_pad(0, PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
			Input.joy_connection_changed.emit(PAD, false)
		"bye":
			get_tree().quit()


## Stan pada z pierwszego okna zamienia się w zwykłe zdarzenia, dalej zajmuje się nimi Pad.
func _play_pad(buttons: int, axes: PackedFloat32Array) -> void:
	var news: bool = false
	for i in axes.size():
		if axes[i] != _axes[i]:
			var turn := InputEventJoypadMotion.new()
			turn.device = PAD
			turn.axis = i as JoyAxis
			turn.axis_value = axes[i]
			Input.parse_input_event(turn)
			news = true
	_axes = axes
	for b in 32:
		if (buttons ^ _buttons) & (1 << b):
			var ev := InputEventJoypadButton.new()
			ev.device = PAD
			ev.button_index = b as JoyButton
			ev.pressed = buttons & (1 << b) != 0
			Input.parse_input_event(ev)
			news = true
	_buttons = buttons
	if news:
		Input.flush_buffered_events()


## Kursor drugiego gracza: te same obrazki co prawdziwy (ComputerScreen.set_cursor).
func _draw_cursor() -> void:
	if not _cursor.visible:
		return
	var under: Control = get_viewport().gui_get_hovered_control()
	var hand: bool = under != null and under.get_cursor_shape(under.get_local_mouse_position()) == Control.CURSOR_POINTING_HAND
	var down: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_cursor.texture = load(ComputerScreen.CURSOR % (("raczka" if hand else "strzalka") + ("_klik" if down else "")))
	var k: float = 1.0 / maxf(get_viewport().get_final_transform().get_scale().x, 0.1)
	_cursor.scale = Vector2(k, k)
	_cursor.position = Pad.pointer() - (Vector2(21, 5) if hand else Vector2(9, 6)) * k


## Oba okna grają na tych samych głośnikach. Gdy gracze stoją obok siebie, słychać tylko pierwsze; gdy się rozejdą, dochodzi drugie.
func _mix_sound() -> void:
	var k: float = 0.0
	var me: Player = Net.get_player(multiplayer.get_unique_id()) if Net.game_started else null
	var mate: Player = Net.get_player(1) if Net.game_started else null
	if me != null and mate != null and not LoadingScreen.busy():
		k = smoothstep(NEAR, FAR, me.camera.global_position.distance_to(mate.camera.global_position))
	if absf(k - _mix) > 0.02 or k != _mix and k in [0.0, 1.0]:
		_mix = k
		Settings.mix(k)
