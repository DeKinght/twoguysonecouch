extends Control
## Menu główne "Two Guys One Couch": kartony z pozycjami (MenuCarton), a strony na podkładce z klipsem (Clipboard):
## wybór zapisu (3 sloty i tryb kreatywny) i hostowanie, dołączanie, lobby, ustawienia. Tło rusza się w MenuBackdrop.
##
## Gra łączy się przez Steam (lobby + SteamMultiplayerPeer w Net). „Lokalnie” gra się bez niego: samemu albo we dwóch
## na podzielonym ekranie (Couch). W buildach
## debugowych jest dodatkowo ukryty "test lokalny" po IP - do testów kilku okien
## na jednym komputerze (jedno konto Steam nie połączy się samo ze sobą).

enum Page { MAIN, SLOTS, JOIN, LOBBY, SETTINGS, LAN, LOCAL }
enum Way { STEAM, LAN, SOLO, SPLIT }            ## skąd przyszło się po firmę

const VERSION_TEXT: String = "prototype v0.1"
const LEFT: float = 96.0                             ## lewy margines wszystkiego
const LOGO := Vector2(620, 336)                      ## proporcje logo ~1.84 : 1
const LOGO_SMALL := Vector2(286, 155)
const SPLASH_LOGO := Vector2(900, 488)               ## tak stoi logo na ekranie startowym (assets/ui/start.png)

static var _greeted: bool = false                    ## wjazd logo tylko raz, przy starcie gry

var _pages: Dictionary = {}  ## Page -> Control
var _current: int = -1
var _logo: TextureRect
var _logo_tween: Tween
var _tagline: Label
var _footer: Control
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween

# Strona główna
var _cartons: Array[MenuCarton] = []
var _play: MenuCarton

# Dołączanie
var _lobby_list: ItemList
var _lobby_ids: Array[int] = []
var _lobby_empty: Label
var _code_edit: LineEdit

# Lobby
var _player_slots: HBoxContainer
var _firm_row: VBoxContainer
var _code_row: HBoxContainer
var _start_button: Button
var _change_button: Button
var _leave_button: Button
var _wait_label: Label
var _wait_time: float = 0.0

# Wybór zapisu
var _cards: VBoxContainer
var _way: int = Way.STEAM
var _local: LocalPanel

# Test lokalny (IP)
var _map_select: OptionButton
var _ip_edit: LineEdit


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.paper_theme()
	if Couch.role == Couch.GUEST:
		Net.input_locked = false
		Settings.menu_open = false
		set_process(false)
		set_process_unhandled_input(false)
		Couch.wait_screen(self)
		return
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Net.input_locked = false
	Settings.menu_open = false
	if not Net.steam_ready and Net.local_name == "Player":
		Net.local_name = "Player%d" % randi_range(1, 99)

	add_child(MenuBackdrop.new())
	_build_layout()
	_build_toast()

	ComputerScreen.set_cursor(true)
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)
	MenuMusic.enter()
	Net.player_list_changed.connect(_refresh_lobby)
	Net.connected.connect(func() -> void: _show(Page.LOBBY))
	Net.lobby_ready.connect(func() -> void: _show(Page.LOBBY))
	Net.connection_failed.connect(func() -> void: _toast(Net.status_message, true))
	Net.lobby_list_received.connect(_fill_lobby_list)
	Couch.failed.connect(func(why: String) -> void:
		_show(Page.LOCAL)
		_toast(why, true))

	# Powrót z gry: połączenie trwa, więc od razu lobby.
	if _in_lobby():
		_show(Page.LOBBY)
	else:
		_show(Page.MAIN)
		if not _greeted:
			_intro()
	_greeted = true
	if Net.status_message != "":
		_toast(Net.status_message, true)
		Net.status_message = ""


func _exit_tree() -> void:
	ComputerScreen.set_cursor(false)
	MenuMusic.leave()


func _process(delta: float) -> void:
	if _current == Page.LOBBY and _wait_label.visible:
		_wait_time += delta
		_wait_label.text = "Waiting for the crew boss to start the job" + ".".repeat(int(_wait_time * 2.0) % 4)


## Esc cofa z podstrony, a strzałki zaznaczają pierwszą pozycję, gdy nic nie jest zaznaczone.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _current in [Page.SLOTS, Page.JOIN, Page.SETTINGS, Page.LAN, Page.LOCAL]:
		_go_back()
		get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")) and get_viewport().gui_get_focus_owner() == null and _current == Page.MAIN:
		for c: MenuCarton in _cartons:
			if not c.disabled:
				c.grab_focus()
				break
		get_viewport().set_input_as_handled()


# --- Układ ----------------------------------------------------------------------------

func _build_layout() -> void:
	_pages[Page.MAIN] = _build_main_page()
	_pages[Page.SLOTS] = _build_slots_page()
	_pages[Page.JOIN] = _build_join_page()
	_pages[Page.LOBBY] = _build_lobby_page()
	_pages[Page.SETTINGS] = _build_settings_page()
	_pages[Page.LAN] = _build_lan_page()
	_pages[Page.LOCAL] = _build_local_page()
	for key: int in _pages:
		var page: Control = _pages[key]
		page.visible = false
		page.position = Vector2(LEFT, 470.0 if key == Page.MAIN else 226.0)
		add_child(page)

	_logo = TextureRect.new()
	_logo.texture = UITheme.load_texture(UITheme.LOGO_PATH)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	# Lekkie bujanie logo - jak kanapa niesiona po schodach.
	var sway := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(_logo, "rotation", deg_to_rad(0.8), 1.8).from(deg_to_rad(-0.8))
	sway.tween_property(_logo, "rotation", deg_to_rad(-0.8), 1.8)

	_tagline = Label.new()
	_tagline.text = "We carry it. We drop it. We pay for the damage."
	_tagline.add_theme_font_override("font", BossNote.hand_font())
	_tagline.add_theme_font_size_override("font_size", 38)
	_tagline.add_theme_color_override("font_color", Color("f3dfb8"))
	_tagline.position = Vector2(LEFT + 24.0, 392.0)
	add_child(_tagline)

	var footer := HBoxContainer.new()
	_footer = footer
	footer.add_theme_constant_override("separation", 26)
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_left = LEFT
	footer.offset_top = -46.0
	footer.offset_bottom = -20.0
	add_child(footer)
	for text: String in ["Playing as: %s" % Net.local_name, VERSION_TEXT]:
		var l := Label.new()
		l.theme_type_variation = "DarkLabel"
		l.text = text
		footer.add_child(l)
	if OS.is_debug_build():
		var lan := LinkButton.new()
		lan.text = "Local test (IP)"
		lan.tooltip_text = "Developer build only"
		lan.add_theme_font_size_override("font_size", 19)
		lan.pressed.connect(func() -> void: if not _in_lobby(): _show(Page.LAN))
		footer.add_child(lan)


## Start gry: logo zjeżdża z ekranu startowego na swoje miejsce, tło się rozjaśnia, a kartony wjeżdżają po kolei.
func _intro() -> void:
	var cover := ColorRect.new()
	cover.color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)
	move_child(cover, _logo.get_index())
	var tw := create_tween()
	tw.tween_interval(0.15)
	tw.tween_property(cover, "color:a", 0.0, 0.7)
	tw.tween_callback(cover.queue_free)
	var screen: Vector2 = get_viewport_rect().size
	var big: Vector2 = SPLASH_LOGO * minf(screen.x / 1920.0, screen.y / 1080.0)
	_move_logo(Rect2((screen - big) * 0.5, big), 0.0)
	_move_logo(_logo_place(Page.MAIN), 0.75, 0.25)
	for late: Control in [_tagline, _footer]:
		late.modulate.a = 0.0
		create_tween().tween_property(late, "modulate:a", 1.0, 0.4).set_delay(0.95)
	for i in _cartons.size():
		_cartons[i].enter(0.6 + i * 0.09, 0.5)


func _logo_place(page: int) -> Rect2:
	return Rect2(LEFT - 10.0, 46.0, LOGO.x, LOGO.y) if page == Page.MAIN else Rect2(LEFT - 6.0, 26.0, LOGO_SMALL.x, LOGO_SMALL.y)


func _move_logo(to: Rect2, time: float, delay: float = 0.0) -> void:
	if _logo_tween != null:
		_logo_tween.kill()
	if time <= 0.0:
		_logo.position = to.position
		_logo.size = to.size
		_logo.pivot_offset = to.size * 0.5
		return
	_logo_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT if delay > 0.0 else Tween.EASE_OUT)
	for part: Array in [["position", to.position], ["size", to.size], ["pivot_offset", to.size * 0.5]]:
		_logo_tween.tween_property(_logo, part[0], part[1], time).set_delay(delay)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.theme_type_variation = "PillPanel"
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_left = -48
	_toast_panel.offset_right = -48
	_toast_panel.offset_top = -48
	_toast_panel.offset_bottom = -48
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_panel.visible = false
	add_child(_toast_panel)
	_toast_label = Label.new()
	_toast_panel.add_child(_toast_label)


# --- Strony -----------------------------------------------------------------------

func _page(caption: String, width: float, form: String) -> Clipboard:
	return Clipboard.new(caption, width, form)


func _button(text: String, variation: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	if variation != "":
		button.theme_type_variation = variation
	button.pressed.connect(on_pressed)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.juice(button)
	return button


func _pair(a: Button, b: Button) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for button: Button in [a, b]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	return row


func _muted(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "MutedLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _build_main_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_play = MenuCarton.make("PLAY", "graj", "kanapa", _choose_slot.bind(Way.STEAM))
	var join := MenuCarton.make("Join a Crew", "dolacz", "telefon", func() -> void: _show(Page.JOIN))
	var here := MenuCarton.make("Play Locally", "lokalnie", "pad", func() -> void: _show(Page.LOCAL))
	_cartons = [_play, join, here,
		MenuCarton.make("Settings", "ustawienia", "narzedzia", func() -> void: _show(Page.SETTINGS)),
		MenuCarton.make("Quit", "wyjdz", "drzwi", func() -> void: get_tree().quit())]
	for c: MenuCarton in _cartons:
		box.add_child(c)
	if not Net.steam_ready:
		_play.disabled = true
		join.disabled = true
	return box


## Co kryje się pod „Graj”: ostatnio prowadzona firma albo zaproszenie do założenia pierwszej.
func _refresh_play() -> void:
	if not Net.steam_ready:
		_play.note = "Start Steam and run the game again"
		_play.tooltip_text = Net.steam_status
		return
	var last: Dictionary = Company.slot_info(Settings.save_slot)
	if Settings.save_slot == Company.CREATIVE and not last.is_empty():
		_play.note = "Last played: creative mode"
		return
	_play.note = "Start a moving company" if last.is_empty() else "Last played: %s, day %d" % [last["plate"], last["day"]]


# --- Wybór zapisu ----------------------------------------------------------------------

func _build_slots_page() -> Control:
	var page := _page("Pick a Company", 690.0, "FORM 2G-1C   WE BREAK IT, YOU SIGN IT")
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 12)
	page.body.add_child(_cards)
	page.side.add_child(_back_button())
	return page


## Mały powrót w nagłówku kartki, na każdej stronie w tym samym miejscu (to samo robi Esc).
func _back_button() -> Button:
	var b := _button("‹ Back", "SmallButton", _go_back)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _go_back() -> void:
	if _current == Page.SLOTS and not _in_lobby() and _way in [Way.SOLO, Way.SPLIT]:
		_show(Page.LOCAL)
		return
	_show(Page.LOBBY if _in_lobby() else Page.MAIN)


func _choose_slot(way: int) -> void:
	_way = way
	if way != Way.LAN:
		Net.level_scene = Net.LEVELS.values()[0]
	_show(Page.SLOTS)


func _in_lobby() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func _refresh_slots() -> void:
	for c: Node in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	for i: int in range(Company.SLOTS.size()) + [Company.CREATIVE]:
		if i == Company.CREATIVE:          # osobno, bo to nie jest czwarta firma
			_cards.add_child(HSeparator.new())
		var card := SaveCard.new()
		card.index = i
		card.chosen.connect(_on_slot_chosen.bind(i, card))
		_cards.add_child(card)


func _on_slot_chosen(index: int, card: SaveCard) -> void:
	Company.use_slot(index)
	if card.info.is_empty() and index != Company.CREATIVE:
		Company.set_mode(card.career)
	if _in_lobby():  # zmiana firmy w gotowym lobby
		_show(Page.LOBBY)
	elif _way == Way.LAN:
		_on_lan_host()
	elif _way != Way.STEAM:
		_on_local_host()
	else:
		_on_host_pressed()


func _build_join_page() -> Control:
	var page := _page("Join a Crew", 640.0, "FORM 3-B   NEW GUY CARRIES THE FRIDGE")
	page.side.add_child(_button("Refresh", "SmallButton", func() -> void: Net.request_lobby_list()))
	page.side.add_child(_back_button())
	_lobby_list = ItemList.new()
	_lobby_list.custom_minimum_size = Vector2(0, 250)
	_lobby_list.item_activated.connect(func(_i: int) -> void: _on_join_selected())
	page.body.add_child(_lobby_list)
	_lobby_empty = _muted("Nobody needs a pair of hands right now.\nAsk a buddy for their crew code.")
	_lobby_empty.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lobby_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_list.add_child(_lobby_empty)
	page.body.add_child(_button("Join Selected", "PrimaryButton", _on_join_selected))

	page.body.add_child(HSeparator.new())
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 12)
	page.body.add_child(code_row)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = "Code from a buddy (digits only)"
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.text_submitted.connect(func(_t: String) -> void: _on_join_by_code())
	code_row.add_child(_code_edit)
	code_row.add_child(_button("Join With Code", "", _on_join_by_code))
	return page


func _build_lobby_page() -> Control:
	var page := _page("Your Crew", 678.0, "FORM 1-A   CREW MANIFEST, MIND YOUR BACK")
	_code_row = HBoxContainer.new()
	_code_row.add_theme_constant_override("separation", 10)
	page.side.add_child(_code_row)
	_code_row.add_child(_button("Copy Code", "SmallButton", func() -> void:
		DisplayServer.clipboard_set(str(Net.lobby_id))
		_toast("Crew code copied. Send it to your buddies!")))
	_code_row.add_child(_button("Invite", "SmallButton", func() -> void: Net.invite_friends()))

	_player_slots = HBoxContainer.new()
	_player_slots.add_theme_constant_override("separation", 18)
	page.body.add_child(_player_slots)
	_firm_row = VBoxContainer.new()
	page.body.add_child(_firm_row)
	_start_button = _button("Get to Work", "PrimaryButton", func() -> void:
		Company.ensure_saved()
		Net.start_game())
	_start_button.custom_minimum_size.y = 70.0
	_start_button.add_theme_font_size_override("font_size", 34)
	page.body.add_child(_start_button)
	_wait_label = Label.new()
	_wait_label.theme_type_variation = "HeadingLabel"
	page.body.add_child(_wait_label)
	_leave_button = _button("Break Up the Crew", "", _on_leave_lobby)
	_change_button = _button("Change Company", "", func() -> void: _show(Page.SLOTS))
	page.body.add_child(_pair(_change_button, _leave_button))
	return page


func _build_settings_page() -> Control:
	var page := _page("Settings", SettingsPanel.SIZE.x, "FORM 9-C   DO NOT TOUCH THAT. OR THAT.")
	page.side.add_child(_back_button())
	page.body.add_child(SettingsPanel.new())
	return page


func _build_local_page() -> Control:
	var page := _page("Play Locally", 640.0, "FORM 2-P   ONE COUCH, TWO BACKS")
	page.side.add_child(_back_button())
	_local = LocalPanel.new()
	_local.go.connect(func() -> void: _choose_slot(Way.SPLIT if _local.split else Way.SOLO))
	page.body.add_child(_local)
	return page


func _build_lan_page() -> Control:
	var page := _page("Local Test", 560.0, "FORM 0-X   STAFF ONLY")
	page.side.add_child(_back_button())
	page.body.add_child(_muted("For testing with several game windows on one computer. Not in the released game."))
	_map_select = OptionButton.new()
	for level_name: String in Net.LEVELS:
		_map_select.add_item(level_name)
	_map_select.selected = maxi(0, Net.LEVELS.values().find(Net.level_scene))
	_map_select.item_selected.connect(func(index: int) -> void: Net.level_scene = Net.LEVELS.values()[index])
	page.body.add_child(_map_select)
	page.body.add_child(_button("Host (IP)", "PrimaryButton", _choose_slot.bind(Way.LAN)))
	page.body.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.body.add_child(row)
	_ip_edit = LineEdit.new()
	_ip_edit.text = "127.0.0.1"
	_ip_edit.placeholder_text = "Host IP"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_ip_edit)
	row.add_child(_button("Join (IP)", "", _on_lan_join))
	return page


# --- Nawigacja ------------------------------------------------------------------------

func _show(page: int) -> void:
	var from: int = _current
	_current = page
	for key: int in _pages:
		(_pages[key] as Control).visible = key == page
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()
	_move_logo(_logo_place(page), 0.0 if from < 0 else 0.3)
	_tagline.visible = page == Page.MAIN
	MenuMusic.soften(page == Page.LOBBY)
	match page:
		Page.MAIN:
			_refresh_play()
			if from >= 0:
				for i in _cartons.size():
					_cartons[i].enter(i * 0.04, 0.32)
		Page.SLOTS:
			_refresh_slots()
		Page.JOIN:
			_fill_lobby_list([])
			Net.request_lobby_list()
		Page.LOBBY:
			_wait_time = 0.0
			_refresh_lobby()
	if page != Page.MAIN:                                   # podkładka wjeżdża od dołu
		var sheet: Control = _pages[page]
		sheet.reset_size()
		sheet.modulate.a = 0.0
		sheet.position.y = 256.0
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sheet, "modulate:a", 1.0, 0.16)
		tw.tween_property(sheet, "position:y", 226.0, 0.28)


func _toast(message: String, is_error: bool = false) -> void:
	if message == "":
		return
	_toast_label.text = message
	_toast_label.add_theme_color_override("font_color", Color("c23b2e") if is_error else UITheme.MENU_INK)
	_toast_label.add_theme_font_size_override("font_size", 25)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(4.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


# --- Akcje ----------------------------------------------------------------------------

func _on_host_pressed() -> void:
	if Net.host_game_steam():
		_toast("Unfolding boxes… rounding up the crew.")
	else:
		_toast("Couldn't round up the crew. Check Steam.", true)


func _on_join_selected() -> void:
	var selected: PackedInt32Array = _lobby_list.get_selected_items()
	if selected.is_empty() or selected[0] >= _lobby_ids.size():
		_toast("Pick a crew from the list first.", true)
		return
	_join(_lobby_ids[selected[0]])


func _on_join_by_code() -> void:
	var text: String = _code_edit.text.strip_edges()
	if not text.is_valid_int():
		_toast("A crew code is digits only.", true)
		return
	_join(text.to_int())


func _join(lobby: int) -> void:
	if Net.join_lobby(lobby):
		_toast("Joining the crew…")
	else:
		_toast("Can't join that crew.", true)


func _on_leave_lobby() -> void:
	Net.leave()
	_show(Page.MAIN)


## Bez lobby: sam rusza od razu, we dwóch zaraz po tym, jak otworzy się drugie okno.
func _on_local_host() -> void:
	if not Net.steam_ready:
		Net.local_name = "Player 1"
	var err: Error = Couch.start_split() if _way == Way.SPLIT else Couch.start_solo()
	if err == ERR_UNAVAILABLE:
		return                                                  # powód podał już Couch.failed
	if err != OK:
		_show(Page.LOCAL)
		_toast("Can't start the game (code %d)." % err, true)
		return
	if _way == Way.SPLIT:
		for key: int in _pages:
			(_pages[key] as Control).visible = false
		_toast_label.text = ""
		_wait_for_two()
		return
	Company.ensure_saved()
	Net.start_game()


func _wait_for_two() -> void:
	# Drugi egzemplarz startuje na całym ekranie z logo gry - pokazujemy to samo logo, więc nie widać, że to on.
	var start: CanvasLayer = Couch.splash()
	add_child(start)
	while Couch.role == Couch.HOST and not Couch.mate_there():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if Couch.role == Couch.HOST:
		LoadingScreen.open("HQ").set_step("Setting up the second screen…")      # ten sam ekran zostaje aż do podziału (LoadingScreen.open)
		await get_tree().process_frame
		await get_tree().process_frame
	start.queue_free()
	while Couch.role == Couch.HOST and Net.names.size() < 2:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if Couch.role == Couch.HOST:
		Company.ensure_saved()
		Net.start_game()


func _on_lan_host() -> void:
	var err: Error = Net.host_game()
	if err != OK:
		_toast("Can't start the host (code %d)." % err, true)
		return
	_show(Page.LOBBY)


func _on_lan_join() -> void:
	var err: Error = Net.join_game(_ip_edit.text.strip_edges())
	if err != OK:
		_toast("Invalid address (code %d)." % err, true)
		return
	_toast("Connecting…")


# --- Odświeżanie ------------------------------------------------------------------------

func _fill_lobby_list(lobbies: Array) -> void:
	_lobby_list.clear()
	_lobby_ids.clear()
	for l: Dictionary in lobbies:
		_lobby_list.add_item("  %s   •   %d/%d" % [l["name"], l["members"], Net.MAX_PLAYERS])
		_lobby_ids.append(l["id"])
	_lobby_empty.visible = lobbies.is_empty()


func _refresh_lobby() -> void:
	for child: Node in _player_slots.get_children():
		_player_slots.remove_child(child)
		child.queue_free()
	var ids: Array = Net.names.keys()
	ids.sort()
	for i in Net.MAX_PLAYERS:
		var badge := CrewBadge.new()
		badge.peer_id = ids[i] if i < ids.size() else 0
		badge.can_invite = Net.lobby_id != 0
		_player_slots.add_child(badge)

	var is_host: bool = multiplayer.is_server()
	_start_button.visible = is_host
	_wait_label.visible = not is_host
	_change_button.visible = is_host
	_leave_button.text = "Break Up the Crew" if is_host else "Leave Crew"
	for child: Node in _firm_row.get_children():
		_firm_row.remove_child(child)
		child.queue_free()
	if is_host:
		var card := SaveCard.new()
		card.index = Company.slot
		card.passive = true
		_firm_row.add_child(card)
	_code_row.visible = Net.lobby_id != 0
	(_pages[Page.LOBBY] as Control).reset_size.call_deferred()
