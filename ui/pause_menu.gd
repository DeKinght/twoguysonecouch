class_name PauseMenu
extends CanvasLayer
## Menu pod Esc w trakcie gry, w układzie menu głównego: kartony po lewej, po prawej podkładka ze stanem roboty.
## Gra sieciowa się NIE zatrzymuje - blokujemy tylko sterowanie lokalnego gracza, a świat widać w tle (lekko rozmyty).

const LEFT: float = 96.0
const ASK_SECONDS: float = 5.0       ## po tylu sekundach pytanie „na pewno?” wraca do zwykłej pozycji

var _root: Control
var _blur: ShaderMaterial
var _main_page: Control
var _settings_page: Clipboard
var _report: JobReport
var _cartons: Array[MenuCarton] = []
var _new: MenuCarton                 ## start od zera: tylko host i tylko po spłacie kredytu
var _leave: MenuCarton
var _quit: MenuCarton
var _asked: MenuCarton = null        ## karton, który właśnie pyta „na pewno?”
var _ask_left: float = 0.0


func _ready() -> void:
	layer = 15
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.paper_theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur = ShaderMaterial.new()
	_blur.shader = load("res://shaders/menu_blur.gdshader")
	dim.material = _blur
	_root.add_child(dim)

	_main_page = _build_main_page()
	_root.add_child(_main_page)
	_settings_page = Clipboard.new("Settings", SettingsPanel.SIZE.x, "FORM 9-C   DO NOT TOUCH THAT. OR THAT.")
	_settings_page.body.add_child(SettingsPanel.new())
	var back := Button.new()
	back.text = "‹ Back"
	back.theme_type_variation = "SmallButton"
	back.focus_mode = Control.FOCUS_NONE
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.pressed.connect(_show_main)
	_settings_page.side.add_child(back)
	_root.add_child(_settings_page)
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)


func _process(delta: float) -> void:
	if not visible or _asked == null:
		return
	_ask_left -= delta
	if _ask_left <= 0.0:
		_calm()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _main_page.visible and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")) and get_viewport().gui_get_focus_owner() == null:
		_cartons[0].grab_focus()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if not visible:
		open()
	elif _settings_page.visible:
		_show_main()
	else:
		close()
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if visible:  # tylko otwarte menu zdejmuje blokadę (np. przy zmianie sceny)
		Couch.as_owner(self, func() -> void: Settings.menu_open = false)


func open() -> void:
	visible = true
	Settings.menu_open = true
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ComputerScreen.set_cursor(true)
	_show_main()
	_root.modulate.a = 0.0
	var tw := create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	tw.tween_property(_root, "modulate:a", 1.0, 0.12)
	tw.tween_method(func(v: float) -> void: _blur.set_shader_parameter("amount", v), 0.0, 1.0, 0.18)


func close() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()
	visible = false
	Settings.menu_open = false
	ComputerScreen.set_cursor(Net.input_locked)  # pod spodem może być podsumowanie
	if not Net.input_locked:
		Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Układ ----------------------------------------------------------------------------

func _build_main_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := VBoxContainer.new()                    # pionowo na środku ekranu
	left.anchor_top = 0.5
	left.anchor_bottom = 0.5
	left.offset_left = LEFT
	left.grow_vertical = Control.GROW_DIRECTION_BOTH
	left.add_theme_constant_override("separation", 15)
	page.add_child(left)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	left.add_child(head)
	var mug := TextureRect.new()
	mug.texture = RenderBox.texture("kubek")
	mug.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mug.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mug.custom_minimum_size = Vector2(136, 136)
	mug.add_child(MugSteam.new())
	head.add_child(mug)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -6)
	head.add_child(words)
	var title := Label.new()
	title.text = "Coffee Break"
	title.add_theme_font_override("font", UITheme.app_font(800, -6))
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", Color("fff6e2"))
	title.add_theme_color_override("font_shadow_color", Color(0.06, 0.03, 0.02, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("shadow_outline_size", 10)
	words.add_child(title)
	var under := Label.new()
	under.text = "The game keeps running. The crew doesn't wait."
	under.add_theme_font_override("font", BossNote.hand_font())
	under.add_theme_font_size_override("font_size", 34)
	under.add_theme_color_override("font_color", Color("f3dfb8"))
	words.add_child(under)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10.0
	left.add_child(gap)

	_new = MenuCarton.make("New Company", "firma", "tablica_nowa", _on_new_company)
	_leave = MenuCarton.make("Quit to Menu", "do_menu", "dom", _on_leave_pressed)
	_quit = MenuCarton.make("Quit Game", "wyjdz", "drzwi", _on_quit_pressed)
	var stuck := MenuCarton.make("Unstick Me", "odstaw", "kolo", _on_unstuck_pressed)
	stuck.tooltip_text = "For when you get stuck somewhere"
	_cartons = [MenuCarton.make("Back to Game", "wroc", "rekawice", close),
		MenuCarton.make("Settings", "ustawienia", "narzedzia", _show_settings), stuck, _new, _leave, _quit]
	for c: MenuCarton in _cartons:
		left.add_child(c)

	_report = JobReport.new()
	_report.anchor_left = 1.0
	_report.anchor_right = 1.0
	_report.anchor_top = 0.5
	_report.anchor_bottom = 0.5
	_report.offset_left = -LEFT
	_report.offset_right = -LEFT
	_report.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_report.grow_vertical = Control.GROW_DIRECTION_BOTH
	page.add_child(_report)
	return page


func _show_main() -> void:
	_main_page.visible = true
	_settings_page.visible = false
	_new.visible = multiplayer.is_server() and Company.debt <= 0
	_calm()
	_cartons[0].note = "or press Esc again"
	for i in _cartons.size():
		_cartons[i].enter(i * 0.03, 0.26)
	_report.refresh()


func _show_settings() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()
	_main_page.visible = false
	_settings_page.visible = true
	_settings_page.reset_size()
	_settings_page.position = Vector2(LEFT, (_root.size.y - _settings_page.size.y) * 0.5)


# --- Akcje ----------------------------------------------------------------------------

func _is_hosting() -> bool:
	return multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


## Pierwsze kliknięcie pyta (karton robi się czerwony), drugie potwierdza.
func _sure(carton: MenuCarton, warning: String) -> bool:
	if _asked == carton:
		_calm()
		return true
	_calm()
	_asked = carton
	_ask_left = ASK_SECONDS
	carton.set_meta("caption", carton.caption)
	carton.danger = true
	carton.caption = "Are you sure?"
	carton.note = warning
	return false


func _calm() -> void:
	if _asked != null:
		_asked.danger = false
		_asked.caption = _asked.get_meta("caption")
		_asked.note = ""
	_asked = null


func _on_new_company() -> void:
	if _sure(_new, "This company will be gone"):
		close()
		Company.server_new_company()


func _on_leave_pressed() -> void:
	# Host wychodzi = gra kończy się dla wszystkich, więc pytamy drugi raz.
	if _is_hosting() and not _sure(_leave, "Ends it for everybody"):
		return
	Settings.menu_open = false
	Net.leave()
	get_tree().change_scene_to_file(Net.MENU_SCENE)


## Zaklinowana postać: teleport na punkt startowy poziomu (menu jest w HUD-zie gracza).
func _on_unstuck_pressed() -> void:
	var node: Node = get_parent()
	while node != null and not node is Player:
		node = node.get_parent()
	if node != null:
		(node as Player).unstuck()
	close()


func _on_quit_pressed() -> void:
	if _is_hosting() and not _sure(_quit, "Ends it for everybody"):
		return
	Net.leave()
	get_tree().quit()


## Para nad kubkiem: trzy miękkie smugi, które falują i rzedną ku górze.
## Nie może nazywać się Steam: tak nazywa się klasa z dodatku GodotSteam i menu przestaje się kompilować.
class MugSteam extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var t: float = Time.get_ticks_msec() * 0.001
		for i in 3:
			var pts := PackedVector2Array()
			var fade := PackedColorArray()
			for k in 22:
				var u: float = k / 21.0
				pts.append(Vector2(44.0 + i * 17.0 + sin(u * 5.0 - t * 1.5 + i * 2.1) * (2.0 + 8.0 * u), 28.0 - u * 58.0))
				fade.append(Color(1.0, 0.97, 0.92, sin(u * PI) * (0.55 + 0.25 * sin(t * 0.8 + i))))
			for pass_: Array in [[15.0, 0.10], [9.0, 0.16], [4.0, 0.22]]:
				var soft := PackedColorArray()
				for c: Color in fade:
					soft.append(Color(c, c.a * pass_[1]))
				draw_polyline_colors(pts, soft, pass_[0], true)
