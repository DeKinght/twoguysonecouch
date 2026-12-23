class_name ComputerScreen
extends CanvasLayer
## Ekran komputera firmy ("TGOC OS"). Tworzy go JobComputer u gracza, który usiadł.
##
## Najpierw kamera podjeżdża do monitora, potem pokazuje się pulpit: tapeta, ikony aplikacji
## i pasek zadań (aplikacje, stan konta, zegar, "Wyloguj"). Kliknięcie ikony otwiera aplikację
## w oknie na cały pulpit; Esc zamyka najpierw aplikację, potem wylogowuje.
## Aplikacje (ComputerApp) są w APPS - nowa aplikacja = nowy wpis + skrypt w ui/computer/.
## Na czas korzystania: własny (większy) kursor, a sterowanie postacią jest zablokowane.
## Mała ikonka busa w prawym dolnym rogu pulpitu: "uruchom bez zlecenia" (wolna jazda po mieście).

signal closed

const ZOOM_TIME: float = 0.45
const CURSOR_SIZE: int = 40
const TASKBAR_H: float = 62.0

## Rejestr aplikacji: id, podpis ikony, skrypt (ComputerApp), wygląd kafelka.
## icon = obrazek z assets/ui/hud albo glyph = rysunek ComputerGlyph.
const APPS: Array[Dictionary] = [
	{"id": "jobs", "title": "Zlecenia", "script": "res://ui/computer/jobs_app.gd",
		"icon": "box", "tile": Color(0.949, 0.647, 0.255), "tile_dark": Color(0.78, 0.47, 0.13)},
	{"id": "bank", "title": "Konto bankowe", "script": "res://ui/computer/bank_app.gd",
		"icon": "coins", "tile": Color(0.16, 0.62, 0.58), "tile_dark": Color(0.08, 0.42, 0.4)},
	{"id": "darkweb", "title": "Darkweb", "script": "res://ui/computer/darkweb_app.gd",
		"glyph": "onion", "glyph_color": Color(0.3, 1.0, 0.45), "tile": Color(0.07, 0.08, 0.08),
		"tile_dark": Color(0.0, 0.0, 0.0)},
	{"id": "reviews", "title": "Opinie", "script": "res://ui/computer/reviews_app.gd",
		"glyph": "star", "glyph_color": Color(1.0, 0.85, 0.3), "tile": Color(0.85, 0.3, 0.36),
		"tile_dark": Color(0.6, 0.16, 0.22)},
	{"id": "ranking", "title": "Ranking firm", "script": "res://ui/computer/ranking_app.gd",
		"glyph": "podium", "glyph_color": Color(1.0, 0.85, 0.3), "tile": Color(0.2, 0.3, 0.55),
		"tile_dark": Color(0.12, 0.18, 0.36)},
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

## Kafelek ikonki wolnej jazdy (mały, w rogu - to nie jest zwykła aplikacja ani zlecenie).
const FREE_ROAM_TILE: Dictionary = {"id": "free_roam", "icon": "compass_van",
	"tile": Color(0.36, 0.42, 0.55), "tile_dark": Color(0.2, 0.24, 0.33)}
const FREE_ROAM_SIZE: float = 56.0


func _ready() -> void:
	layer = 20
	Settings.menu_open = true  # blokuje ruch, E i chwytanie
	player.grabber.release()

	# Kamera tymczasowa: start w oczach gracza, przejazd przed monitor.
	_camera = Camera3D.new()
	_camera.fov = player.camera.fov
	_camera.cull_mask = player.camera.cull_mask
	computer.get_parent().add_child(_camera)
	_camera.global_transform = player.camera.global_transform
	_camera.make_current()
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "global_transform", computer.view_transform(), ZOOM_TIME)
	tween.tween_callback(_show_desktop)

	_build_ui()
	_root.modulate.a = 0.0
	computer.state_changed.connect(_refresh)
	Company.changed.connect(_refresh)
	_refresh()
	# Trwa zlecenie: od razu aplikacja Zleceń (tam jest "Zakończ zlecenie").
	if computer.accepted_job != "":
		open_app("jobs", false)


func _exit_tree() -> void:
	Settings.menu_open = false
	_set_cursor(false)
	if Company.changed.is_connected(_refresh):
		Company.changed.disconnect(_refresh)
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(player):
		player.camera.make_current()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _open_id != "":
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
	_set_cursor(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_root, "modulate:a", 0.0, 0.12)
	if is_instance_valid(player):
		tween.tween_property(_camera, "global_transform", player.camera.global_transform, ZOOM_TIME * 0.8)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _show_desktop() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_cursor(true)
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)


# --- Okna aplikacji ----------------------------------------------------------------------

static func app_info(app_id: String) -> Dictionary:
	for info: Dictionary in APPS:
		if info["id"] == app_id:
			return info
	return {}


func open_app(app_id: String, animate: bool = true) -> void:
	var info: Dictionary = app_info(app_id)
	if info.is_empty():
		return
	if _open_id != "" and _open_id != app_id:
		_hide_window(_open_id, false)
	_open_id = app_id
	var window: Control = _apps.get(app_id)
	if window == null:
		window = _build_window(info)
		_apps[app_id] = window
	window.visible = true
	_window_host.move_child(window, -1)
	_app(app_id).on_open()
	if animate:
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
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", box(Color(info["tile_dark"]).lerp(Color(0.1, 0.09, 0.14), 0.55), 14, 0, true))
	column.add_child(bar)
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
	var hint := Label.new()
	hint.text = "Esc - zamknij"
	hint.theme_type_variation = "MutedLabel"
	hint.add_theme_font_size_override("font_size", 16)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hint)
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.tooltip_text = "Zamknij aplikację"
	close_btn.custom_minimum_size = Vector2(44, 34)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.pressed.connect(close_app)
	hover_colour(close_btn, Color(1, 1, 1, 0.06), UITheme.DANGER)
	row.add_child(close_btn)

	var body := PanelContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body_style := box(Color(0, 0, 0, 0), 14, 0)
	body_style.corner_radius_top_left = 0
	body_style.corner_radius_top_right = 0
	body.add_theme_stylebox_override("panel", body_style)
	body.clip_contents = true
	column.add_child(body)
	var app: ComputerApp = (load(info["script"]) as GDScript).new()
	app.screen = self
	app.computer = computer
	app.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(app)
	app.build()
	window.set_meta("app", app)
	return window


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
	_desktop.add_child(DesktopWallpaper.new())

	# Ikony w kolumnie po lewej (tapeta jest tam przyciemniona).
	var icons := VBoxContainer.new()
	icons.position = Vector2(28, 28)
	icons.add_theme_constant_override("separation", 14)
	_desktop.add_child(icons)
	for info: Dictionary in APPS:
		var icon := DesktopIcon.new()
		icon.info = info
		icon.activated.connect(open_app.bind(info["id"]))
		icons.add_child(icon)
		_icons[info["id"]] = icon

	_desktop.add_child(_build_free_roam_button())

	_window_host = Control.new()
	_window_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window_host.offset_bottom = -TASKBAR_H
	_window_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desktop.add_child(_window_host)

	_desktop.add_child(_build_taskbar())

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
	start.icon = UITheme.load_texture(UITheme.LOGO_PATH)
	start.expand_icon = true
	start.custom_minimum_size = Vector2(70, 48)
	start.tooltip_text = "Pulpit"
	start.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	start.pressed.connect(close_app)
	hover_colour(start, Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.1))
	row.add_child(start)
	var os_name := Label.new()
	os_name.text = "TGOC OS"
	os_name.add_theme_font_override("font", UITheme.title_font())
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
	_balance.tooltip_text = "Stan konta firmy"
	_balance.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_balance)
	row.add_child(_separator())
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 20)
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_clock)
	row.add_child(_separator())

	var logout := Button.new()
	logout.text = "Wyloguj  [Esc]"
	logout.theme_type_variation = "SmallButton"
	logout.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	logout.pressed.connect(close)
	hover_colour(logout, UITheme.SECONDARY, UITheme.DANGER)
	row.add_child(logout)
	return bar


## Mała ikonka w rogu pulpitu (pod oknami aplikacji): start / stan wolnej jazdy.
func _build_free_roam_button() -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	holder.offset_left = -FREE_ROAM_SIZE - 26.0
	holder.offset_top = -TASKBAR_H - FREE_ROAM_SIZE - 22.0
	holder.offset_right = -26.0
	holder.offset_bottom = -TASKBAR_H - 22.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_free_roam = Button.new()
	_free_roam.flat = true
	_free_roam.focus_mode = Control.FOCUS_NONE
	_free_roam.custom_minimum_size = Vector2(FREE_ROAM_SIZE, FREE_ROAM_SIZE)
	_free_roam.size = Vector2(FREE_ROAM_SIZE, FREE_ROAM_SIZE)
	_free_roam.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_free_roam.pivot_offset = Vector2(FREE_ROAM_SIZE, FREE_ROAM_SIZE) * 0.5
	var tile := DesktopIcon.make_tile(FREE_ROAM_TILE, FREE_ROAM_SIZE)
	_free_roam.add_child(tile)
	_free_roam.mouse_entered.connect(func() -> void:
		_free_roam.create_tween().tween_property(_free_roam, "scale", Vector2.ONE * 1.1, 0.1))
	_free_roam.mouse_exited.connect(func() -> void:
		_free_roam.create_tween().tween_property(_free_roam, "scale", Vector2.ONE, 0.1))
	_free_roam.pressed.connect(_on_free_roam_pressed)
	holder.add_child(_free_roam)
	return holder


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
		_free_roam.tooltip_text = "Trwa wolna jazda - kliknij, żeby ją zakończyć (w Siedzibie, z zamkniętą bramą)"
	elif computer.accepted_job == "":
		_free_roam.disabled = false
		_free_roam.modulate = Color.WHITE
		_free_roam.tooltip_text = "Uruchom bez zlecenia - miasto się wczyta i brama się otworzy (wolna jazda)"
	else:
		_free_roam.disabled = true
		_free_roam.modulate = Color(1, 1, 1, 0.35)
		_free_roam.tooltip_text = "Niedostępne w trakcie zlecenia"


func _separator() -> Control:
	var s := ColorRect.new()
	s.color = Color(1, 1, 1, 0.1)
	s.custom_minimum_size = Vector2(1, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Stan zlecenia / konta zmienił się - pasek, odznaki ikon i otwarte aplikacje.
func _refresh() -> void:
	if _balance != null:
		_balance.text = _money(Company.money)
		_balance.add_theme_color_override("font_color", UITheme.TEXT if Company.money >= 0 else UITheme.DANGER_HOVER)
	_refresh_free_roam()
	if _icons.has("jobs"):
		var icon: DesktopIcon = _icons["jobs"]
		if computer.accepted_job != "":
			icon.set_badge("!", UITheme.PRIMARY)  # trwa zlecenie
		else:
			var free: int = computer.offers().filter(func(o: Dictionary) -> bool: return computer.offer_blocker(o["id"]) == "").size()
			icon.set_badge(str(free) if free > 0 else "", UITheme.DANGER)
	for app_id: String in _apps:
		_app(app_id).refresh()


func _refresh_taskbar() -> void:
	for app_id: String in _task_buttons:
		(_task_buttons[app_id] as Button).set_pressed_no_signal(app_id == _open_id)


# --- Pomocnicze (wspólne dla aplikacji) ---------------------------------------------------

static func _money(amount: int) -> String:
	var digits: String = str(absi(amount))
	var out: String = ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += " "
		out += digits[i]
	return ("−" if amount < 0 else "") + out + " zł"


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

## Duży kursor w stylu gry: kremowa strzałka z ciemnym obrysem (na przyciskach - pomarańczowa).
func _set_cursor(enabled: bool) -> void:
	if enabled:
		Input.set_custom_mouse_cursor(_cursor_texture(UITheme.TEXT), Input.CURSOR_ARROW, Vector2(3, 3))
		Input.set_custom_mouse_cursor(_cursor_texture(UITheme.PRIMARY), Input.CURSOR_POINTING_HAND, Vector2(3, 3))
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)


static func _cursor_texture(fill: Color) -> ImageTexture:
	var n: int = CURSOR_SIZE
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	# Strzałka (wierzchołek w lewym górnym rogu) w jednostkach 0..1.
	var arrow := PackedVector2Array([
		Vector2(0.08, 0.06), Vector2(0.08, 0.84), Vector2(0.3, 0.64), Vector2(0.46, 0.96),
		Vector2(0.6, 0.9), Vector2(0.45, 0.58), Vector2(0.74, 0.58),
	])
	var scaled := PackedVector2Array()
	for p in arrow:
		scaled.append(p * n)
	var outline: Color = UITheme.TEXT_DARK
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.is_point_in_polygon(p, scaled):
				var edge: float = _distance_to_outline(p, scaled)
				img.set_pixel(x, y, outline if edge < 2.4 else fill)
			else:
				var d: float = _distance_to_outline(p, scaled)
				if d < 1.2:
					img.set_pixel(x, y, Color(outline, 1.0 - d / 1.2))     # wygładzenie krawędzi
				elif d < 4.0 and x > 2 and y > 2:
					img.set_pixel(x, y, Color(0, 0, 0, 0.25 * (1.0 - d / 4.0)))  # delikatny cień
	return ImageTexture.create_from_image(img)


static func _distance_to_outline(p: Vector2, poly: PackedVector2Array) -> float:
	var best: float = INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best
