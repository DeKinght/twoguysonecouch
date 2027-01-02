class_name ComputerScreen
extends CanvasLayer
## Ekran komputera firmy (system Kanapa 98). Tworzy go JobComputer: raz, pod ekranem wczytywania (prepare), a potem tylko
## budzi (sit) i usypia po wylogowaniu. Budowany dopiero przy siadaniu zacinał grę: pulpit 0,1 s, a każda aplikacja 0,2-0,6 s.
##
## Najpierw kamera podjeżdża do monitora, system się uruchamia (BootScreen, 3 s), potem pokazuje się pulpit: tapeta, ikony aplikacji
## i pasek zadań (aplikacje, stan konta, zegar, "Wyloguj"). Kliknięcie ikony otwiera aplikację
## w oknie na cały pulpit; Esc zamyka najpierw aplikację, potem wylogowuje.
## Aplikacje (ComputerApp) są w APPS - nowa aplikacja = nowy wpis + skrypt w ui/computer/.
## Na czas korzystania: własny kursor i klik myszy (assets/ui/kursor, assets/audio/ui/komp_*), a sterowanie postacią jest zablokowane.
## Mała ikonka busa w prawym dolnym rogu pulpitu: "uruchom bez zlecenia" (wolna jazda po mieście).

signal closed

const ZOOM_TIME: float = 0.45
const CURSOR: String = "res://assets/ui/kursor/%s.svg"
const CLICK: String = "res://assets/audio/ui/komp_%s.wav"
const TASKBAR_H: float = 62.0
const PHOTOS_MS: int = 8000          ## najdłużej tyle ekran wczytywania czeka na zdjęcia klientów

## Rejestr aplikacji: id, podpis ikony, skrypt (ComputerApp), wygląd kafelka.
## "head" = aplikacja sama rysuje pasek z tytułem i krzyżykiem (ComputerApp.header), inaczej dostaje zwykły.
## Obrazek kafelka: assets/ui/ikony/<id>.svg albo glyph = rysunek ComputerGlyph.
const APPS: Array[Dictionary] = [
	{"id": "jobs", "title": "Jobs", "script": "res://ui/computer/jobs_app.gd", "head": true,
		"tile": Color(0.98, 0.83, 0.5), "tile_dark": Color(0.78, 0.47, 0.13)},
	{"id": "bank", "title": "Bank Account", "script": "res://ui/computer/bank_app.gd", "head": true,
		"tile": Color(0.16, 0.62, 0.58), "tile_dark": Color(0.08, 0.42, 0.4)},
	{"id": "darkweb", "title": "Dark Web", "script": "res://ui/computer/darkweb_app.gd",
		"glyph": "onion", "glyph_color": Color(0.3, 1.0, 0.45), "tile": Color(0.07, 0.08, 0.08),
		"tile_dark": Color(0.0, 0.0, 0.0)},
	{"id": "reviews", "title": "Reviews", "script": "res://ui/computer/reviews_app.gd", "head": true,
		"tile": Color(0.85, 0.3, 0.36),
		"tile_dark": Color(0.6, 0.16, 0.22)},
	{"id": "ranking", "title": "Company Rankings", "script": "res://ui/computer/ranking_app.gd", "head": true,
		"tile": Color(0.27, 0.42, 0.78),
		"tile_dark": Color(0.12, 0.18, 0.36)},
	{"id": "chronicle", "title": "Chronicle", "script": "res://ui/computer/chronicle_app.gd", "head": true,
		"tile": Color(0.62, 0.36, 0.7), "tile_dark": Color(0.36, 0.2, 0.42)},
]

var computer: JobComputer
var player: Player

var _camera: Camera3D
var _root: Control
var _desktop: Control
var _window_host: Control
var _icons: Dictionary = {}           ## id aplikacji -> DesktopIcon
var _task_buttons: Dictionary = {}    ## id aplikacji -> Button na pasku zadań
var _apps: Dictionary = {}            ## id aplikacji -> okno (PanelContainer) z ComputerApp w środku
var _open_id: String = ""
var _clock: Label
var _balance: Label
var _closing: bool = false
var _free_roam: Button
var _boot: BootScreen
var _guide: ComputerGuide
var _logout: Button
var _wallpaper: DesktopWallpaper
var _picker: WallpaperPicker
var _sounds: Dictionary = {}
## Ktoś siedzi przy komputerze. Uśpiony ekran nic nie liczy, nie rysuje i nie słucha zmian w firmie.
var live: bool = false
var _warming: bool = false

## Kafelek ikonki wolnej jazdy (mały, w rogu - to nie jest zwykła aplikacja ani zlecenie).
const FREE_ROAM_TILE: Dictionary = {"id": "free_roam",
	"tile": Color(0.36, 0.42, 0.55), "tile_dark": Color(0.2, 0.24, 0.33)}
const WALLPAPER_TILE: Dictionary = {"id": "wallpaper", "tile": Color(0.62, 0.5, 0.85), "tile_dark": Color(0.4, 0.29, 0.62)}
const FREE_ROAM_SIZE: float = 64.0


func _ready() -> void:
	layer = 20
	_build_ui()
	computer.state_changed.connect(_refresh)
	Company.changed.connect(_refresh)
	if player != null:
		sit(player)
	else:
		_sleep()


## Pod ekranem wczytywania: buduje każdą aplikację i raz ją rysuje, żeby tekstury, litery i shadery były już na karcie.
func prepare() -> void:
	_warming = true
	visible = true
	_root.modulate.a = 1.0
	for at: float in [1.2, 2.4]:                       # BIOS i ekran ładowania
		_boot.preview(at)
		await _drawn()
		if not _warming:
			return
	_boot.visible = false
	for info: Dictionary in APPS:
		_window(info["id"]).visible = true
		_app(info["id"]).on_open()
		await _drawn()
		if not _warming:
			return
		_window(info["id"]).visible = false
	# Zdjęcia klientów robią się po jednym - też teraz, a nie w pierwszych sekundach gry.
	var give_up: int = Time.get_ticks_msec() + PHOTOS_MS
	var calm: int = 0                                  # między dwoma zdjęciami jest klatka przerwy
	while _warming and calm < 4 and Time.get_ticks_msec() < give_up:
		calm = 0 if ClientPhoto.busy() else calm + 1
		await get_tree().process_frame
	if not _warming:
		return
	_warming = false
	_sleep()


func _drawn() -> void:
	for i in 2:
		await get_tree().process_frame


## Gracz siada: kamera podjeżdża do monitora i system startuje.
func sit(who: Player) -> void:
	_warming = false
	player = who
	live = true
	_closing = false
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	for app_id: String in _apps:
		(_apps[app_id] as Control).visible = false
	_boot.reset()
	_guide.restart()
	Settings.menu_open = true  # blokuje ruch, E i chwytanie
	player.grabber.release()

	# Kamera tymczasowa: start w oczach gracza, przejazd przed monitor.
	_camera = Camera3D.new()
	_camera.fov = player.camera.fov
	_camera.cull_mask = player.camera.cull_mask
	add_child(_camera)                    # w widoku tego gracza, który siada
	_camera.global_transform = player.camera.global_transform
	_camera.make_current()
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "global_transform", computer.view_transform(), ZOOM_TIME)
	tween.tween_callback(Couch.owned(self, _show_desktop))

	_root.modulate.a = 0.0
	_refresh()
	_refresh_taskbar()
	# Trwa zlecenie: od razu aplikacja Zleceń (tam jest "Zakończ zlecenie").
	if computer.accepted_job != "":
		open_app("darkweb" if computer.is_heist() else "jobs", false)


func _exit_tree() -> void:
	if Company.changed.is_connected(_refresh):
		Company.changed.disconnect(_refresh)
	if live:
		Couch.as_owner(self, _stand_up)


## Oddaje graczowi kamerę i sterowanie.
func _stand_up() -> void:
	live = false
	Settings.menu_open = false
	set_cursor(false)
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(player):
		player.camera.make_current()


func _sleep() -> void:
	if is_instance_valid(_picker):
		_picker.queue_free()
	if _open_id != "":
		_hide_window(_open_id, false)
		_open_id = ""
	for id: String in _sounds:
		(_sounds[id] as AudioStreamPlayer).stop()      # wstrzymany dograłby się przy następnym siadaniu
	_boot.stop()
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not _closing and Couch.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		play("klik" if event.pressed else "puszczenie", 0.05)
		set_cursor(true, event.pressed)
	if _booting() and event is InputEventKey and event.pressed and not event.is_echo() and not event.is_action("ui_cancel"):
		_boot.skip()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _booting():
			close()
		elif is_instance_valid(_picker):
			_picker.queue_free()
		elif _open_id != "":
			var app: ComputerApp = _app(_open_id)
			if app == null or not app.handle_cancel():
				close_app()
		else:
			close()


func _process(delta: float) -> void:
	if _open_id != "" and _app(_open_id) != null:
		_app(_open_id).tick(delta)
	if _clock != null:
		var t: Dictionary = Time.get_time_dict_from_system()
		_clock.text = "%02d:%02d" % [t["hour"], t["minute"]]


func close() -> void:
	if _closing:
		return
	_closing = true
	set_cursor(false)
	Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_root, "modulate:a", 0.0, 0.12)
	if is_instance_valid(player):
		tween.tween_property(_camera, "global_transform", player.camera.global_transform, ZOOM_TIME * 0.8)
	tween.tween_callback(Couch.owned(self, func() -> void:
		_stand_up()
		_sleep()
		closed.emit()))


func _show_desktop() -> void:
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_cursor(true)
	_root.modulate.a = 1.0
	_boot.start()
	_catch_up()


## Zmiany od ostatniego siadania (nowe oferty, opinie, rachunki): aplikacje nadrabiają je po kolei za ekranem startowym.
func _catch_up() -> void:
	for app_id: String in _apps:
		if not live or _closing:
			return
		if app_id == _open_id:
			continue
		await _app(app_id).catch_up()
		var window: Control = _apps[app_id]
		if _booting() and app_id != _open_id:          # ułożone i narysowane, dopóki zasłania je start systemu
			window.scale = Vector2.ONE
			window.modulate.a = 1.0
			window.visible = true
		await _drawn()
		if app_id != _open_id:
			window.visible = false


func _booting() -> bool:
	return _boot.time < BootScreen.FADE_FROM


## Dźwięk komputera (komp_<id>.wav); `vary` = losowa zmiana wysokości.
func play(id: String, vary: float = 0.0) -> void:
	if not _sounds.has(id):
		var p := AudioStreamPlayer.new()
		p.stream = load(CLICK % id)
		p.max_polyphony = 4
		add_child(p)
		_sounds[id] = p
	var player_ := _sounds[id] as AudioStreamPlayer
	player_.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	player_.play()


# --- Okna aplikacji ----------------------------------------------------------------------

static func app_info(app_id: String) -> Dictionary:
	for info: Dictionary in APPS:
		if info["id"] == app_id:
			return info
	return {}


func open_app(app_id: String, animate: bool = true) -> void:
	var info: Dictionary = app_info(app_id)
	if info.is_empty() or (Company.app_lock(app_id) != "" and not computer.is_heist()):
		_refresh_taskbar()
		return
	if _open_id != "" and _open_id != app_id:
		_hide_window(_open_id, false)
	_open_id = app_id
	var window: Control = _window(app_id)
	window.visible = true
	_window_host.move_child(window, -1)
	_app(app_id).on_open()
	if animate:
		play("okno")
		window.pivot_offset = window.size * 0.5
		window.scale = Vector2(0.96, 0.96)
		window.modulate.a = 0.0
		var tw := window.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(window, "scale", Vector2.ONE, 0.16)
		tw.tween_property(window, "modulate:a", 1.0, 0.12)
	else:
		window.scale = Vector2.ONE
		window.modulate.a = 1.0
	_refresh_taskbar()


func close_app() -> void:
	if _open_id == "":
		return
	play("zamkniecie")
	_hide_window(_open_id, true)
	_open_id = ""
	_refresh_taskbar()


func _hide_window(app_id: String, animate: bool) -> void:
	var window: Control = _apps.get(app_id)
	if window == null:
		return
	if not animate:
		window.visible = false
		return
	window.pivot_offset = window.size * 0.5
	var tw := window.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(window, "scale", Vector2(0.97, 0.97), 0.1)
	tw.tween_property(window, "modulate:a", 0.0, 0.1)
	tw.chain().tween_callback(func() -> void:
		if _open_id != app_id:
			window.visible = false)


func _app(app_id: String) -> ComputerApp:
	var window: Control = _apps.get(app_id)
	return window.get_meta("app") as ComputerApp if window != null else null


func _window(app_id: String) -> Control:
	if not _apps.has(app_id):
		_apps[app_id] = _build_window(app_info(app_id))
	return _apps[app_id]


func _build_window(info: Dictionary) -> Control:
	var window := PanelContainer.new()
	window.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		window.set("offset_" + side, 16 if side in ["left", "top"] else -16)
	var frame := box(Color(0.05, 0.045, 0.07), 14, 0)
	frame.shadow_color = Color(0, 0, 0, 0.45)
	frame.shadow_size = 18
	window.add_theme_stylebox_override("panel", frame)
	_window_host.add_child(window)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	window.add_child(column)

	# Pasek tytułu: kafelek aplikacji, nazwa, zamknięcie.
	if not info.get("head", false):
		column.add_child(_title_bar(info))

	var body := PanelContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body_style := box(Color(0, 0, 0, 0), 14, 0)
	body_style.corner_radius_top_left = 0
	body_style.corner_radius_top_right = 0
	body.add_theme_stylebox_override("panel", body_style)
	body.clip_contents = true
	column.add_child(body)
	var app: ComputerApp = (load(info["script"]) as GDScript).new()
	app.app_id = info["id"]
	app.screen = self
	app.computer = computer
	app.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(app)
	app.build()
	window.set_meta("app", app)
	return window


func _title_bar(info: Dictionary) -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", box(Color(info["tile_dark"]).lerp(Color(0.1, 0.09, 0.14), 0.55), 14, 0, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(padded(row, 14, 7))
	var mini_icon := DesktopIcon.make_tile(info, 34.0)
	row.add_child(mini_icon)
	var title := Label.new()
	title.text = info["title"]
	title.add_theme_font_override("font", UITheme.title_font())
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	add_close(row)
	return bar


## Krzyżyk na końcu paska (Esc też działa, ale nikt o tym nie pisze).
func add_close(row: HBoxContainer) -> void:
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.tooltip_text = "Close app"
	close_btn.custom_minimum_size = Vector2(52, 50)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.pressed.connect(close_app)
	hover_colour(close_btn, Color(1, 1, 1, 0.06), UITheme.DANGER)
	row.add_child(close_btn)


# --- Pulpit ------------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)

	# Obudowa monitora + "szkło" ekranu (zaokrąglone rogi przycinają pulpit).
	var bezel := Panel.new()
	bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bezel.add_theme_stylebox_override("panel", box(Color(0.08, 0.07, 0.1), 0, 0))
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bezel)
	var glass := Panel.new()
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		glass.set("offset_" + side, 26 if side in ["left", "top"] else -26)
	glass.add_theme_stylebox_override("panel", box(UITheme.BG_DARK, 18, 0))
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(glass)

	_desktop = Control.new()
	_desktop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_desktop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(_desktop)
	_wallpaper = DesktopWallpaper.new()
	_desktop.add_child(_wallpaper)
	_wallpaper.mouse_filter = Control.MOUSE_FILTER_STOP
	_wallpaper.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_open_picker())

	# Ikony w kolumnie po lewej (tapeta jest tam przyciemniona).
	var icons := VBoxContainer.new()
	icons.position = Vector2(28, 28)
	icons.add_theme_constant_override("separation", 14)
	_desktop.add_child(icons)
	for info: Dictionary in APPS:
		var icon := DesktopIcon.new()
		icon.info = info
		icon.activated.connect(open_app.bind(info["id"]))
		icon.refused.connect(play.bind("zamkniecie"))
		icons.add_child(icon)
		_icons[info["id"]] = icon

	_free_roam = _corner_button(FREE_ROAM_TILE, 0)
	_free_roam.pressed.connect(_on_free_roam_pressed)
	var paint := _corner_button(WALLPAPER_TILE, 1)
	paint.tooltip_text = "Change wallpaper"
	paint.pressed.connect(_open_picker)

	_window_host = Control.new()
	_window_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window_host.offset_bottom = -TASKBAR_H
	_window_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desktop.add_child(_window_host)

	_desktop.add_child(_build_taskbar())
	_guide = ComputerGuide.new()
	_guide.screen = self
	_desktop.add_child(_guide)
	_boot = BootScreen.new()
	_desktop.add_child(_boot)

	# Zaokrąglone rogi ekranu: ramka w kolorze obudowy na wierzchu (clip_children nie działa
	# zagnieżdżony, a zdjęcia w kartach zleceń już go używają).
	var corners := Panel.new()
	corners.set_anchors_preset(Control.PRESET_FULL_RECT)
	var frame := box(Color(0, 0, 0, 0), 18 + 24, 24)
	frame.draw_center = false
	frame.border_color = Color(0.08, 0.07, 0.1)
	frame.set_expand_margin_all(24)
	corners.add_theme_stylebox_override("panel", frame)
	corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(corners)


func _build_taskbar() -> Control:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -TASKBAR_H
	var style := box(Color(0.07, 0.06, 0.1, 0.92), 0, 0)
	style.border_width_top = 1
	style.border_color = Color(1, 1, 1, 0.08)
	bar.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(padded(row, 12, 6))

	# "Start": logo firmy - wraca na pulpit.
	var start := Button.new()
	start.icon = load("res://assets/ui/ranking/logo_my.svg") as Texture2D
	start.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	start.expand_icon = true
	start.custom_minimum_size = Vector2(70, 48)
	start.tooltip_text = "Dashboard"
	start.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	start.pressed.connect(close_app)
	hover_colour(start, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.1))
	row.add_child(start)
	var os_name := Label.new()
	os_name.text = BootScreen.OS_NAME
	os_name.add_theme_font_override("font", UITheme.app_font(800, -2))
	os_name.add_theme_font_size_override("font_size", 20)
	os_name.add_theme_color_override("font_color", UITheme.TAPE)
	os_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(os_name)
	row.add_child(_separator())

	for info: Dictionary in APPS:
		var b := Button.new()
		b.text = info["title"]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 18)
		var normal := box(Color(1, 1, 1, 0.0), 8, 0)
		var active := box(Color(1, 1, 1, 0.1), 8, 0)
		active.border_width_bottom = 3
		active.border_color = info["tile"] if info["id"] != "darkweb" else info["glyph_color"]
		for s: StyleBoxFlat in [normal, active]:
			s.content_margin_left = 14
			s.content_margin_right = 14
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", box(Color(1, 1, 1, 0.07), 8, 0))
		b.add_theme_stylebox_override("pressed", active)
		b.add_theme_stylebox_override("hover_pressed", active)
		b.add_theme_color_override("font_pressed_color", UITheme.TEXT)
		b.add_theme_color_override("font_hover_pressed_color", UITheme.TEXT)
		var app_id: String = info["id"]
		b.pressed.connect(func() -> void:
			if _open_id == app_id:
				close_app()
			else:
				open_app(app_id))
		for box_: StyleBox in [normal, active, b.get_theme_stylebox("hover")]:
			box_.content_margin_left = 48
			box_.content_margin_right = 14
		var pic := DesktopIcon.make_tile(info, 30.0)
		pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_KEEP_SIZE)
		pic.position.x = 11.0
		b.add_child(pic)
		row.add_child(b)
		_task_buttons[app_id] = b

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var coins := TextureRect.new()
	coins.texture = UITheme.hud_icon("coins")
	coins.custom_minimum_size = Vector2(30, 30)
	coins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(coins)
	_balance = Label.new()
	_balance.add_theme_font_size_override("font_size", 19)
	_balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_balance.tooltip_text = "Company account balance"
	_balance.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_balance)
	row.add_child(_separator())
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 20)
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_clock)
	row.add_child(_separator())

	var logout := Button.new()
	logout.text = "Log out"
	logout.theme_type_variation = "SmallButton"
	logout.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	logout.pressed.connect(close)
	hover_colour(logout, UITheme.SECONDARY, UITheme.DANGER)
	row.add_child(logout)
	_logout = logout
	return bar


## Mała ikonka w prawym dolnym rogu pulpitu, pod oknami aplikacji (`index` od prawej).
func _corner_button(info: Dictionary, index: int) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_right = -26.0 - index * (FREE_ROAM_SIZE + 16.0)
	b.offset_left = b.offset_right - FREE_ROAM_SIZE
	b.offset_bottom = -TASKBAR_H - 22.0
	b.offset_top = b.offset_bottom - FREE_ROAM_SIZE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_child(DesktopIcon.make_tile(info, FREE_ROAM_SIZE))
	UITheme.juice(b)
	_desktop.add_child(b)
	return b


func _open_picker() -> void:
	play("okno")
	_picker = WallpaperPicker.new()
	_desktop.add_child(_picker)


func _on_free_roam_pressed() -> void:
	if computer.is_free_roam():
		open_app("jobs")  # tam jest "Zakończ jazdę"
	elif computer.accepted_job == "":
		computer.request_free_roam()
		close()  # miasto się wczytuje - od razu do auta


func _refresh_free_roam() -> void:
	if _free_roam == null:
		return
	if computer.is_free_roam():
		_free_roam.disabled = false
		_free_roam.modulate = Color.WHITE
		_free_roam.tooltip_text = "You're in free roam. Click to end it (at HQ, with the gate closed)"
	elif computer.accepted_job == "":
		_free_roam.disabled = false
		_free_roam.modulate = Color.WHITE
		_free_roam.tooltip_text = "Start without a job. The city loads and the gate opens (free roam)"
	else:
		_free_roam.disabled = true
		_free_roam.modulate = Color(1, 1, 1, 0.35)
		_free_roam.tooltip_text = "Not available during a job"


func _separator() -> Control:
	var s := ColorRect.new()
	s.color = Color(1, 1, 1, 0.1)
	s.custom_minimum_size = Vector2(1, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Stan zlecenia / konta zmienił się - pasek, odznaki ikon i otwarte aplikacje.
func _refresh() -> void:
	if not live:
		return
	if _balance != null:
		_balance.text = _money(Company.money)
		_balance.add_theme_color_override("font_color", UITheme.TEXT if Company.money >= 0 else UITheme.DANGER_HOVER)
	_wallpaper.refresh()
	if is_instance_valid(_picker):
		_picker.refresh()
	_refresh_free_roam()
	for app_id: String in _icons:
		(_icons[app_id] as DesktopIcon).set_lock(Company.app_lock(app_id))
		(_task_buttons[app_id] as Button).visible = Company.app_lock(app_id) == ""
	if _icons.has("jobs"):
		var icon: DesktopIcon = _icons["jobs"]
		if computer.accepted_job != "":
			icon.set_badge("!", UITheme.PRIMARY)  # trwa zlecenie
			_task_badge("jobs", "!", UITheme.PRIMARY)
		else:
			var free: int = computer.offers().filter(func(o: Dictionary) -> bool: return computer.offer_blocker(o["id"]) == "").size()
			icon.set_badge(str(free) if free > 0 else "", UITheme.DANGER)
			_task_badge("jobs", str(free) if free > 0 else "", UITheme.DANGER)
	if _open_id != "" and _app(_open_id) != null:      # pozostałe odświeżą się przy otwarciu (on_open)
		_app(_open_id).refresh()


## Kółko z liczbą na ikonie w pasku zadań, tak samo jak na pulpicie ("" = brak).
func _task_badge(app_id: String, text: String, color: Color) -> void:
	var b: Button = _task_buttons[app_id]
	var dot := b.get_node_or_null("Badge") as Label
	if dot == null:
		dot = Label.new()
		dot.name = "Badge"
		dot.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot.add_theme_font_override("font", UITheme.app_font(800, -3))
		dot.add_theme_font_size_override("font_size", 14)
		dot.add_theme_color_override("font_color", Color.WHITE)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.size = Vector2(22, 22)
		dot.position = Vector2(25, 0)
		b.add_child(dot)
	dot.visible = text != ""
	dot.text = text
	var style := box(color, 11, 2)
	style.border_color = UITheme.INK
	dot.add_theme_stylebox_override("normal", style)


func _refresh_taskbar() -> void:
	for app_id: String in _task_buttons:
		(_task_buttons[app_id] as Button).set_pressed_no_signal(app_id == _open_id)


# --- Pomocnicze (wspólne dla aplikacji) ---------------------------------------------------

static func _money(amount: int) -> String:
	var digits: String = str(absi(amount))
	var out: String = ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("−$" if amount < 0 else "$") + out


static func box(color: Color, radius: int, border: int, top_only: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	if top_only:
		s.corner_radius_top_left = radius
		s.corner_radius_top_right = radius
	else:
		s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.anti_aliasing = true
	return s


static func padded(control: Control, x: int, y: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", x)
	m.add_theme_constant_override("margin_right", x)
	m.add_theme_constant_override("margin_top", y)
	m.add_theme_constant_override("margin_bottom", y)
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(control)
	return m


static func tween_style(owner_node: Control, style: StyleBoxFlat, bg: Color, border: Color) -> void:
	var tween := owner_node.create_tween().set_parallel()
	tween.tween_property(style, "bg_color", bg, 0.15)
	tween.tween_property(style, "border_color", border, 0.15)


## Płynna zmiana koloru tła przycisku po najechaniu.
static func hover_colour(button: Button, normal: Color, hover: Color) -> void:
	var style := box(normal, 10, 0)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)
	button.mouse_entered.connect(func() -> void: button.create_tween().tween_property(style, "bg_color", hover, 0.12))
	button.mouse_exited.connect(func() -> void: button.create_tween().tween_property(style, "bg_color", normal, 0.12))


static func label(text: String, font_size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


# --- Kursor ----------------------------------------------------------------------------

## Strzałka, a nad klikalnymi rzeczami rękawica. Wciśnięty przycisk = trochę mniejszy kursor.
static func set_cursor(enabled: bool, pressed: bool = false) -> void:
	for c: Array in [["strzalka", Input.CURSOR_ARROW, Vector2(9, 6)], ["raczka", Input.CURSOR_POINTING_HAND, Vector2(21, 5)]]:
		Input.set_custom_mouse_cursor(load(CURSOR % (c[0] + ("_klik" if pressed else ""))) if enabled else null, c[1], c[2])
