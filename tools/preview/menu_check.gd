extends Node
## Menu główne i menu pod Esc: strony mieszczą się na ekranie (16:9, 16:10, ultraszeroki), napisy na kartonach nie wchodzą na nadruki,
## działają strzałki, Esc, pytanie „na pewno?”, zakładki i zmiana klawisza.
## godot --headless --path . --fixed-fps 60 res://tools/preview/menu_check.tscn -- <port>

const SCREENS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2520, 1080)]

var bad: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var port: int = int(a[0]) if a.size() > 0 else 7861
	reparent(get_tree().root)
	get_tree().current_scene = null
	for s: Vector2i in SCREENS:
		await _main(s, port)
	await _pause(port)
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _main(screen: Vector2i, port: int) -> void:
	var view := SubViewport.new()
	view.size = screen
	add_child(view)
	var menu: Control = load("res://ui/main_menu.tscn").instantiate()
	view.add_child(menu)
	Net.steam_ready = true
	menu._show(menu.Page.MAIN)
	Net.steam_ready = false
	await _frames(100)
	for c: MenuCarton in menu._cartons:
		_carton(c)
	var last: MenuCarton = menu._cartons.back()
	_ok(last.get_global_rect().end.y < menu._footer.global_position.y, "%s: kartony kończą się nad stopką" % screen)
	Net.host_game(port)
	Net.names[2] = "Kowalski"
	Net.names[3] = "Zdzisław Brzęczyszczykiewicz-Nowak"
	for page: String in ["SLOTS", "JOIN", "SETTINGS", "LAN", "LOCAL", "LOBBY"]:
		menu._show(menu.Page[page])
		if page == "LOCAL":
			menu._local._pick(true)                     # wyższa wersja: podzielony ekran
		await _frames(40)
		var sheet: Control = menu._pages[menu.Page[page]]
		if page == "SLOTS":                          # najwyższe karty: wszystkie zapisy pełne, także tryb kreatywny
			for card: Node in menu._cards.get_children():
				if card is SaveCard:
					card.info = {"plate": "WWWW-WWW", "day": 128, "money": 128400, "debt": 40000, "bankrupt": false, "rating": 4.5, "jobs": 384, "time": 0}
					card._fill()
			await _frames(5)
		_ok(sheet.get_global_rect().end.y <= menu._footer.global_position.y + 6.0 and sheet.get_global_rect().end.x < screen.x * 0.5,
				"%s: %s kończy się na %d" % [screen, page, sheet.get_global_rect().end.y])
	Net.leave()
	menu._show(menu.Page.SETTINGS)
	await _frames(2)
	_key(view, "ui_cancel")
	await _frames(2)
	_ok(menu._current == menu.Page.MAIN, "Esc wraca z ustawień")
	view.queue_free()
	await _frames(2)


func _pause(port: int) -> void:
	Company.save_path = "user://menu_check.cfg"
	Net.host_game(port + 1)
	var menu := PauseMenu.new()
	add_child(menu)
	await _frames(3)
	Company.debt = 0                                 # z kartonem „Nowa firma”
	menu.open()
	await _frames(40)
	_ok(Settings.menu_open and menu.visible, "menu otwarte")
	for c: MenuCarton in menu._cartons:
		_carton(c)
	var full: Rect2 = Rect2(Vector2.ZERO, menu._root.size)
	_ok(full.encloses(menu._report.get_global_rect()) and full.encloses(menu._cartons[0].get_parent().get_global_rect()), "pauza mieści się na ekranie")
	_ok(not menu._report.get_global_rect().intersects(menu._cartons[0].get_global_rect()), "stan roboty nie zasłania kartonów")
	_key(get_viewport(), "ui_down")
	await _frames(2)
	_ok(menu._cartons[0].has_focus(), "strzałka zaznacza pierwszy karton")
	_key(get_viewport(), "ui_down")
	await _frames(2)
	_ok(menu._cartons[1].has_focus(), "druga strzałka schodzi niżej")
	menu._leave.pressed.emit()
	_carton(menu._leave)
	_ok(menu._leave.danger and Net.names.size() > 0, "host: pierwsze kliknięcie tylko pyta")
	menu._quit.pressed.emit()
	_carton(menu._quit)
	_ok(menu._quit.danger and not menu._leave.danger and menu._leave.caption == "Quit to Menu", "pyta tylko jeden karton naraz")
	menu._new.pressed.emit()
	_carton(menu._new)
	await get_tree().create_timer(PauseMenu.ASK_SECONDS + 0.4).timeout
	_ok(not menu._new.danger and menu._new.caption == "New Company" and menu._new.note == "", "po chwili pytanie znika")
	menu._show_settings()
	var panel: SettingsPanel = menu.find_children("*", "SettingsPanel", true, false)[0]
	for action: Array in Settings.ACTIONS:
		if not panel._bind_buttons.has(action[0]):
			_ok(false, "brak klawisza w ustawieniach: %s" % action[0])
	_ok(panel._bind_buttons.size() == Settings.ACTIONS.size(), "wszystkie akcje w sterowaniu: %d" % panel._bind_buttons.size())
	panel.show_tab(4)
	var before: String = Settings.event_text("torch")
	(panel._bind_buttons["torch"] as Button).pressed.emit()
	_ok((panel._bind_buttons["torch"] as Button).text.begins_with("Press"), "czeka na klawisz")
	_key(get_viewport(), "ui_cancel")
	await _frames(2)
	_ok(Settings.event_text("torch") == before and menu._settings_page.visible, "Esc anuluje tylko zmianę klawisza")
	var was: float = Settings.group_volume.get("UI", 1.0)
	(panel._group_sliders["UI"][0] as HSlider).value = 0.4
	_ok((panel._group_sliders["UI"][1] as Label).text == "40%", "suwak zmienia głośność")
	(panel._group_sliders["UI"][0] as HSlider).value = was
	_key(get_viewport(), "ui_cancel")
	await _frames(2)
	_ok(menu._main_page.visible and menu.visible, "Esc z ustawień wraca do pauzy")
	_key(get_viewport(), "ui_cancel")
	await _frames(2)
	_ok(not menu.visible and not Settings.menu_open, "Esc zamyka pauzę")
	Net.leave()


## Napis i dopisek kończą się przed nadrukiem: tam, gdzie obrazek kartonu ma pieczątkę (szukamy ciemnych pikseli).
func _carton(c: MenuCarton) -> void:
	var fs: int = 47 if c.big else 31
	var x: float = 152.0 if c.big else 112.0
	var ends: float = x + maxf(UITheme.app_font(800, 0).get_string_size(c.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x,
			UITheme.app_font(700, 0).get_string_size(c.note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if c.big else 17).x)
	var img: Image = c._card.get_image()
	if img.is_compressed():
		img.decompress()
	var limit: float = c._face.x
	for px in range(int(x), int(c._face.x) - 100):
		var dark: int = 0
		for py in range(12, int(c._face.y) - 10, 2):
			if img.get_pixel(int((px + MenuCarton.PAD) * 2.0), int((py + MenuCarton.PAD) * 2.0)).get_luminance() < 0.36:
				dark += 1
		if dark >= 4:
			limit = px
			break
	if ends > limit - 4.0:
		_ok(false, "„%s / %s” kończy się na %d, a nadruk zaczyna na %d" % [c.caption, c.note, ends, limit])
	else:
		_ok(true, "„%s” do %d, nadruk od %d" % [c.caption, ends, limit])


func _key(view: Viewport, action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = {"ui_cancel": KEY_ESCAPE, "ui_down": KEY_DOWN}[action]
		e.keycode = e.physical_keycode
		e.pressed = down
		view.push_input(e)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)
