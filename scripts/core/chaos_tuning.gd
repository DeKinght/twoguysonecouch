extends Node
## Autoload "ChaosTuning": strojenie ruchu i chaosu na żywo (F4 w grze).
##
## Panel z suwakami dla najważniejszych parametrów z player.gd (grupy "Ruch", "Bezwładność",
## "Przewracanie", "Chaos"), grabber.gd i ragdoll.gd. Zmiana działa od razu na wszystkie
## postacie (też cudze kopie - host liczy z nich chwyt przedmiotów) i leci do pozostałych
## graczy, żeby wszyscy grali na tych samych liczbach. Nowy gracz dostaje zestaw od hosta.
##
## Własne zmiany zapisują się w user://chaos_tuning.cfg (tylko różnice od domyślnych).
## "Kopiuj" wkłada je do schowka jako `nazwa = wartość` - do wpisania jako nowe domyślne w skryptach.

const PATH: String = "user://chaos_tuning.cfg"
const SEND_INTERVAL: float = 0.15

## [cel, właściwość, opis, min, max, krok]; wiersz z jednym elementem = nagłówek sekcji.
## cel: "player" (Player), "grabber" (Player.grabber), "ragdoll" (Player.get_ragdoll()).
const PARAMS: Array = [
	["Ruch"],
	["player", "walk_speed", "Marsz [m/s]", 2.0, 8.0, 0.1],
	["player", "sprint_speed", "Sprint [m/s]", 3.0, 12.0, 0.1],
	["player", "jump_velocity", "Skok [m/s]", 2.0, 10.0, 0.1],
	["player", "ground_accel", "Rozpędzanie [m/s²]", 5.0, 60.0, 1.0],
	["player", "ground_brake", "Hamowanie [m/s²]", 5.0, 50.0, 1.0],
	["player", "sprint_grip", "Przyczepność w sprincie [m/s²]", 3.0, 40.0, 0.5],
	["player", "air_accel", "Sterowanie w powietrzu [m/s²]", 0.0, 30.0, 0.5],
	["Noszenie"],
	["grabber", "stiffness", "Sztywność chwytu [N/m]", 50.0, 800.0, 10.0],
	["grabber", "max_force", "Siła jednego gracza [N]", 100.0, 1000.0, 10.0],
	["grabber", "inertia_mass", "Ociężałość: masa 2x wolniej [kg]", 10.0, 200.0, 5.0],
	["grabber", "pull_full_mass", "Szarpanie pełną siłą od [kg]", 5.0, 150.0, 5.0],
	["player", "pull_drag", "Opór na szarpanie (więcej = słabiej)", 0.5, 10.0, 0.1],
	["Gleba"],
	["player", "down_duration", "Czas leżenia [s]", 0.5, 6.0, 0.1],
	["player", "getup_blend", "Wstawanie [s]", 0.1, 2.0, 0.05],
	["player", "fall_knockdown_speed", "Upadek przewraca od [m/s]", 4.0, 20.0, 0.5],
	["ragdoll", "friction", "Tarcie leżącego", 0.0, 1.5, 0.05],
	["Potknięcia"],
	["player", "stumble_duration", "Zachwianie [s]", 0.2, 1.5, 0.05],
	["player", "stumble_control", "Sterowanie przy zachwianiu", 0.0, 1.0, 0.05],
	["player", "stumble_kick", "Kopnięcie przy zachwianiu [m/s]", 0.0, 6.0, 0.1],
	["player", "knock_chance", "Szansa, że uderzenie przewróci", 0.0, 1.0, 0.01],
	["player", "trip_speed", "Potykanie o rzeczy od [m/s]", 3.0, 10.0, 0.1],
	["player", "trip_max_height", "Rzecz podcina nogi do [m]", 0.1, 1.2, 0.05],
	["player", "trip_light_mass", "Lżejsza = nigdy nie przewróci [kg]", 0.0, 30.0, 0.5],
	["player", "slope_stumble_rate", "Schody z ciężarem: szansa/s", 0.0, 1.0, 0.01],
	["Zderzenia"],
	["player", "wall_knock_fraction", "Ściana: uderzenie od x maks. prędkości", 0.7, 1.0, 0.01],
	["player", "bump_stumble_speed", "Gracze: uderzenie od [m/s]", 2.0, 12.0, 0.1],
	["player", "bump_knock_speed", "Gracze na siebie: gleba od [m/s]", 3.0, 16.0, 0.1],
	["player", "shove_impulse", "Popchnięcie B [m/s]", 0.0, 12.0, 0.1],
	["player", "shove_lift", "Podrzut przy B [m/s]", 0.0, 6.0, 0.1],
	["player", "shove_sprint_impulse", "Popchnięcie B w biegu [m/s]", 0.0, 15.0, 0.1],
	["player", "shove_sprint_lift", "Podrzut przy B w biegu [m/s]", 0.0, 8.0, 0.1],
	["player", "head_bounce_velocity", "Odbicie od głowy [m/s]", 0.0, 12.0, 0.1],
]

## właściwość -> wartość (tylko zmienione względem domyślnych)
var values: Dictionary = {}
## właściwość -> [cel, min, max, krok, domyślna]. Domyślne odczytujemy z pierwszej postaci
## (zanim nałożymy na nią zmiany) - działa też w wyeksportowanej grze.
var _meta: Dictionary = {}
var _have_defaults: bool = false
var _pending: Dictionary = {}
var _send_timer: float = 0.0

var _layer: CanvasLayer
var _sliders: Dictionary = {}   ## właściwość -> HSlider
var _value_labels: Dictionary = {}
var _status: Label
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	for p: Array in PARAMS:
		if p.size() > 1:
			_meta[p[1]] = [p[0], p[3], p[4], p[5], 0.0]
	_load()
	multiplayer.peer_connected.connect(_on_peer_connected)


func value_of(prop: String) -> float:
	return values.get(prop, _meta[prop][4])


## Nakłada wszystkie zmienione wartości na postać (wołane z Player._ready i po każdej zmianie).
func apply_to(player: Player) -> void:
	if not _have_defaults:
		_capture_defaults(player)
	for prop: String in values:
		_set_on(player, prop, values[prop])


func _capture_defaults(player: Player) -> void:
	for prop: String in _meta.keys():
		var target: Object = _target(player, _meta[prop][0])
		var v: Variant = target.get(prop) if target != null else null
		if v is float:
			_meta[prop][4] = v
		else:
			push_warning("ChaosTuning: nie ma %s.%s - pomijam" % [_meta[prop][0], prop])
			_meta.erase(prop)
			values.erase(prop)
	_have_defaults = true


func _target(player: Player, kind: String) -> Object:
	match kind:
		"player":
			return player
		"grabber":
			return player.grabber
		"ragdoll":
			return player.get_ragdoll()
	return null


func _set_on(player: Player, prop: String, value: float) -> void:
	if not is_instance_valid(player) or not _meta.has(prop):
		return
	var target: Object = _target(player, _meta[prop][0])
	if target != null:
		target.set(prop, value)


## Zmiana jednej wartości: lokalnie, na wszystkich postaciach, do zapisu i (z opóźnieniem) do innych.
func set_value(prop: String, value: float, broadcast: bool = true, save: bool = true) -> void:
	if not _meta.has(prop):
		return
	value = clampf(value, _meta[prop][1], _meta[prop][2])
	if _have_defaults and is_equal_approx(value, _meta[prop][4]):
		values.erase(prop)
	else:
		values[prop] = value
	for id: int in Net.players:
		_set_on(Net.players[id], prop, value)
	if _sliders.has(prop):
		(_sliders[prop] as HSlider).set_value_no_signal(value)
		_refresh_label(prop)
	if broadcast:
		_pending[prop] = value
	if save:
		_save()


func reset_all() -> void:
	for prop: String in _meta:
		set_value(prop, _meta[prop][4], true, false)
	_save()


func copy_text() -> String:
	var lines: PackedStringArray = []
	for p: Array in PARAMS:
		if p.size() > 1 and values.has(p[1]):
			lines.append("%s: %s = %s" % [p[0], p[1], _fmt(values[p[1]], p[5])])
	return "\n".join(lines) if not lines.is_empty() else "(wszystko domyślne)"


# --- Sieć ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _pending.is_empty():
		return
	_send_timer -= delta
	if _send_timer > 0.0:
		return
	_send_timer = SEND_INTERVAL
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
			and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		rpc_set_values.rpc(_pending)
	_pending.clear()


## Host: nowy gracz dostaje cały zestaw (łącznie z domyślnymi - jego zapis mógł być inny).
func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server() or not _have_defaults:
		return
	var all: Dictionary = {}
	for prop: String in _meta:
		all[prop] = value_of(prop)
	rpc_set_values.rpc_id(id, all)


@rpc("any_peer", "call_remote", "reliable")
func rpc_set_values(new_values: Dictionary) -> void:
	for prop: Variant in new_values:
		if prop is String and _meta.has(prop) and (new_values[prop] is float or new_values[prop] is int):
			# Cudze zmiany nakładamy, ale nie zapisujemy jako własne.
			set_value(prop, float(new_values[prop]), false, false)
	if _status != null:
		_status.text = "Zmiany od %s" % Net.get_player_name(multiplayer.get_remote_sender_id())


# --- Zapis ---------------------------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for prop: String in cfg.get_section_keys("chaos") if cfg.has_section("chaos") else PackedStringArray():
		if _meta.has(prop):
			var v: Variant = cfg.get_value("chaos", prop)
			if v is float or v is int:
				values[prop] = clampf(float(v), _meta[prop][1], _meta[prop][2])


func _save() -> void:
	var cfg := ConfigFile.new()
	for prop: String in values:
		cfg.set_value("chaos", prop, values[prop])
	cfg.save(PATH)


# --- Panel (F4) ----------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F4 or (key.keycode == KEY_ESCAPE and is_open()):
		toggle_panel()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _layer != null and _layer.visible


func toggle_panel() -> void:
	if _layer == null:
		_build_panel()
	if not _layer.visible:
		if Settings.menu_open or not _have_defaults:
			return  # inne menu (pauza, komputer) już jest otwarte albo nie ma jeszcze postaci
		_layer.visible = true
		Settings.menu_open = true  # blokuje ruch i chwytanie, mysz do suwaków
		_prev_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_layer.visible = false
		Settings.menu_open = false
		Input.mouse_mode = _prev_mouse_mode


func _build_panel() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 90
	_layer.visible = false
	add_child(_layer)

	var panel := PanelContainer.new()
	panel.theme = UITheme.get_theme()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -560
	panel.offset_right = -16
	panel.offset_top = 16
	panel.offset_bottom = -16
	_layer.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	var title := Label.new()
	title.text = "Strojenie chaosu  (F4 zamyka)"
	title.add_theme_font_size_override("font_size", 22)
	root.add_child(title)
	var hint := Label.new()
	hint.text = "Zmiany działają od razu i lecą do wszystkich graczy."
	hint.add_theme_color_override("font_color", UITheme.MUTED)
	hint.add_theme_font_size_override("font_size", 14)
	root.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)

	for p: Array in PARAMS:
		if p.size() == 1:
			var header := Label.new()
			header.text = p[0]
			header.add_theme_color_override("font_color", UITheme.PRIMARY)
			header.add_theme_font_size_override("font_size", 18)
			list.add_child(header)
			continue
		var prop: String = p[1]
		if not _meta.has(prop):
			continue
		var row := HBoxContainer.new()
		list.add_child(row)
		var name_label := Label.new()
		name_label.text = p[2]
		name_label.tooltip_text = "%s.%s (domyślnie %s)" % [p[0], prop, _fmt(_meta[prop][4], p[5])]
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		name_label.custom_minimum_size.x = 250
		name_label.add_theme_font_size_override("font_size", 14)
		row.add_child(name_label)
		var slider := HSlider.new()
		slider.min_value = p[3]
		slider.max_value = p[4]
		slider.step = p[5]
		slider.value = value_of(prop)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(v: float) -> void: set_value(prop, v))
		row.add_child(slider)
		var value_label := Label.new()
		value_label.custom_minimum_size.x = 60
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.add_theme_font_size_override("font_size", 14)
		row.add_child(value_label)
		_sliders[prop] = slider
		_value_labels[prop] = value_label
		_refresh_label(prop)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	root.add_child(buttons)
	var reset := Button.new()
	reset.text = "Domyślne"
	reset.pressed.connect(func() -> void:
		reset_all()
		_status.text = "Przywrócono domyślne")
	buttons.add_child(reset)
	var copy := Button.new()
	copy.text = "Kopiuj zmiany"
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(copy_text())
		_status.text = "Skopiowano %d zmian" % values.size())
	buttons.add_child(copy)
	var up := Button.new()                       # tylko host: do sprawdzania progresji bez grania 40 zleceń
	up.text = "+1 ranga"
	up.pressed.connect(func() -> void:
		Company.server_next_rank()
		_status.text = "Ranga %d (nowe budynki rano)" % Company.rank() if multiplayer.is_server() else "Rangę zmienia host")
	buttons.add_child(up)
	_status = Label.new()
	_status.add_theme_color_override("font_color", UITheme.MUTED)
	_status.add_theme_font_size_override("font_size", 14)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	buttons.add_child(_status)


func _refresh_label(prop: String) -> void:
	if not _value_labels.has(prop):
		return
	var label: Label = _value_labels[prop]
	var changed: bool = values.has(prop)
	label.text = _fmt(value_of(prop), _meta[prop][3])
	label.add_theme_color_override("font_color", UITheme.PRIMARY if changed else UITheme.TEXT)


static func _fmt(v: float, step: float) -> String:
	if step >= 1.0:
		return "%d" % roundi(v)
	if step >= 0.1:
		return "%.1f" % v
	return "%.2f" % v
