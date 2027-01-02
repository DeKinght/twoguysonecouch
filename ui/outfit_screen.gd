class_name OutfitScreen
extends CanvasLayer
## Garderoba: edycja postaci. Z lewej robotnik w szatni (osobna scenka 3D, przeciąganie myszą go obraca), z prawej
## podkładka: zakładki z ikonami w kolorach, które gracz ma na sobie, próbki materiału, guziki i farby. Otwiera ją Wardrobe w Siedzibie. Każda zmiana działa od razu (Net.set_look).

const INK := Color("2b1a10")
const ORANGE := Color("ffae33")
const PANEL_W: float = 770.0
## Zakładki: [render, nazwa, klucz w WorkerLook, czy ma wzór, wysokość kadru [m], środek kadru [m]].
const TABS: Array = [
	["ubior_skora", "Skin", "skin", false, 1.02, 0.98], ["ubior_was", "Mustache & Hair", "hair", false, 0.78, 1.04],
	["ubior_kask", "Hard Hat", "hat", false, 0.92, 1.12], ["ubior_koszula", "Shirt", "shirt", true, 1.2, 0.84],
	["ubior_spodnie", "Pants", "pants", true, 1.6, 0.68], ["ubior_buty", "Shoes", "boots", false, 0.95, 0.36],
]

## Gracz, który stoi przy szafie.
var player: Player

var _look: Dictionary = {}
var _tab: int = 0
var _model: CharacterModel
var _camera: Camera3D
var _turn: float = 0.35
var _dragging: bool = false
var _root: Control
var _panel: Clipboard
var _title: Label
var _body: VBoxContainer
var _tiles: Array[Tile] = []
var _sounds: Dictionary = {}


func _ready() -> void:
	layer = 30
	_look = Settings.look.duplicate()
	for id: String in ["klik", "puszczenie", "okno", "zamkniecie"]:
		var s := AudioStreamPlayer.new()
		s.stream = load("res://assets/audio/ui/komp_%s.wav" % id)
		add_child(s)
		_sounds[id] = s
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.paper_theme()
	add_child(_root)
	_build_stage()
	_build_panel()
	_open_tab(0)
	_root.resized.connect(_place)
	_place()
	Settings.menu_open = true  # blokuje ruch, E i chwytanie
	add_to_group("pad_screen")
	player.grabber.release()
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ComputerScreen.set_cursor(true)
	_play("okno")
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.16)


func _exit_tree() -> void:
	ComputerScreen.set_cursor(false)
	Couch.as_owner(self, func() -> void: Settings.menu_open = false)


func close() -> void:
	Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_play("klik" if event.pressed else "puszczenie")
		ComputerScreen.set_cursor(true, event.pressed)
		if not event.pressed:
			_dragging = false


func _play(id: String) -> void:
	_sounds[id].pitch_scale = randf_range(0.96, 1.04)
	_sounds[id].play()


func _process(delta: float) -> void:
	var t: Array = TABS[_tab]
	var k: float = 1.0 - exp(-7.0 * delta)
	_model.rotation.y = lerp_angle(_model.rotation.y, PI + _turn, 1.0 - exp(-14.0 * delta))
	_camera.size = lerpf(_camera.size, t[4], k)
	_camera.position.y = lerpf(_camera.position.y, t[5] + 0.26, k)
	# Postać stoi na środku miejsca, które zostaje obok panelu.
	_camera.h_offset = _camera.size * PANEL_W * 0.5 / maxf(_root.size.y, 1.0)


# --- Scenka z postacią -----------------------------------------------------------------------------------

func _build_stage() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.gui_input.connect(_on_stage_input)
	holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_root.add_child(holder)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(view)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("c98f55")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.74, 0.95)
	env.environment.ambient_light_energy = 0.3
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.tonemap_white = 1.6
	env.environment.ssao_enabled = true
	env.environment.ssao_radius = 0.35
	env.environment.ssao_intensity = 2.2
	view.add_child(env)
	view.positional_shadow_atlas_size = 4096
	# Reflektory, a nie słońce: cienie słońca nie działają przy kamerze bez perspektywy.
	_spot(view, Vector3(-2.3, 3.0, 2.7), Vector3(0.1, 0.75, 0), Color(1.0, 0.87, 0.68), 7.4, 34.0, true)   # lampa nad szatnią
	_spot(view, Vector3(2.2, 2.4, -0.9), Vector3(0, 1.0, 0), Color(0.62, 0.8, 1.0), 7.0, 30.0, false)       # chłodna krawędź z tyłu
	_spot(view, Vector3(2.6, 1.2, 3.2), Vector3(0, 0.8, 0), Color(1.0, 0.72, 0.55), 1.3, 34.0, false)       # lekkie odbicie z prawej

	_block(view, Vector3(0, -0.05, 0), Vector3(12, 0.1, 8), Color("a8703f"))
	_block(view, Vector3(0, 2.0, -1.7), Vector3(12, 4.2, 0.1), Color("7fa79a"))
	_block(view, Vector3(0, 0.55, -1.63), Vector3(12, 1.1, 0.06), Color("f0e2c4"))
	_block(view, Vector3(0, 1.12, -1.61), Vector3(12, 0.07, 0.1), Color("8a5429"))
	for x in range(-9, 10):
		_block(view, Vector3(x * 0.42, 0.004, 0.0), Vector3(0.012, 0.004, 8), Color("8a5a30"))
	# Szatnia: [model, miejsce, obrót, skala].
	for d: Array in [["ekipa/garderoba", Vector3(-1.95, 0, -1.25), 0.0, 1.0], ["meble/szafka_bhp", Vector3(0.75, 0, -1.35), 0.0, 1.0],
			["ekipa/dywan", Vector3(0, 0.006, 0.1), PI, 0.62], ["ekipa/siedzisko", Vector3(-0.98, 0, -0.55), 0.5, 1.0],
			["ekipa/polka_na_buty", Vector3(1.75, 0, -1.3), 0.0, 1.0]]:
		var node: Node3D = (load("res://assets/models/%s.glb" % d[0]) as PackedScene).instantiate()
		view.add_child(node)
		node.position = d[1]
		node.rotation.y = d[2]
		node.scale = Vector3.ONE * d[3]

	_model = CharacterModel.new()
	view.add_child(_model)
	_model.setup(CharacterModel.MAIN_VARIANT)
	_model.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
	_model.rotation.y = PI + _turn
	_model.update_state(0.0, 0.0, true, false, false, false)  # oddycha, poprawia kask, tupie nogą
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 1.9
	_camera.rotation_degrees.x = -6.0
	_camera.position = Vector3(0, 1.0, 2.6)
	view.add_child(_camera)
	_wear()


func _spot(view: Node, from: Vector3, at: Vector3, color: Color, energy: float, angle: float, shadow: bool) -> void:
	var light := SpotLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.spot_range = 9.0
	light.spot_angle = angle
	light.spot_attenuation = 1.0
	light.spot_angle_attenuation = 0.7
	light.shadow_enabled = shadow
	light.shadow_blur = 1.4
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 1.0
	light.light_size = 0.12
	view.add_child(light)
	light.look_at_from_position(from, at)


func _block(view: Node, at: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	box.material = mat
	mi.mesh = box
	mi.position = at
	view.add_child(mi)


func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_turn += event.relative.x * 0.011


## Pad: prawa gałka obraca postać.
func pad_look(stick: Vector2) -> bool:
	_turn += stick.x * 3.0
	return false


func _wear() -> void:
	_model.set_outfit(WorkerLook.outfit(_look))
	for i in _tiles.size():
		_tiles[i].paint(_look, TABS[i][2])


# --- Panel ------------------------------------------------------------------------------------------------

func _build_panel() -> void:
	_panel = Clipboard.new("Wardrobe", PANEL_W - 36.0 - 90.0, "FORM 4-C   COMPANY ATTIRE, WASH YEARLY")
	_root.add_child(_panel)
	var col: VBoxContainer = _panel.body
	col.add_theme_constant_override("separation", 10)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	for i in TABS.size():
		var tile := Tile.new()
		tile.icon.texture = RenderBox.texture(TABS[i][0])
		tile.paint(_look, TABS[i][2])
		tile.pressed.connect(_open_tab.bind(i))
		tabs.add_child(tile)
		_tiles.append(tile)
	_title = _label("", 28, 800)
	col.add_child(_title)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	col.add_child(foot)
	foot.add_child(_button("Randomize", "", func() -> void: _set_look(WorkerLook.random())))
	foot.add_child(_button("Default", "", func() -> void: _set_look(WorkerLook.DEFAULT.duplicate())))
	var done := _button("Done", "PrimaryButton", close)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(done)


func _label(text: String, font_size: int, weight: int) -> Label:
	return ComputerScreen.label(text, font_size, INK, UITheme.app_font(weight, -3))


func _button(text: String, variation: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = variation
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(on_press)
	return b


## Podkładka stoi po prawej na całą wysokość.
func _place() -> void:
	_panel.custom_minimum_size = Vector2(PANEL_W - 36.0, _root.size.y - 92.0)
	_panel.size = _panel.custom_minimum_size
	_panel.position = Vector2(_root.size.x - PANEL_W, 60.0)


func _open_tab(index: int) -> void:
	_tab = index
	for i in _tiles.size():
		_tiles[i].chosen = i == index
	_fill()


func _set_look(look: Dictionary) -> void:
	_look = look
	Net.set_look(look)
	_wear()
	_fill()
	_model.scale = Vector3(1.05, 0.95, 1.05)  # sprężynka: widać, że coś się zmieniło
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_model, "scale", Vector3.ONE, 0.28)


func _pick(key: String, value: Variant) -> void:
	if _look[key] == value:
		return
	var next: Dictionary = _look.duplicate()
	next[key] = value
	_set_look(next)


func _fill() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var t: Array = TABS[_tab]
	var key: String = t[2]
	_title.text = t[1]
	if not t[3]:
		_palette(key)
		return
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	for p: Array in WorkerLook.PATTERNS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		grid.add_child(cell)
		var swatch := Fabric.new()
		swatch.setup(p[0], WorkerLook.fabric(p[0], Color(_look[key + "_a"]), Color(_look[key + "_b"])), _look[key] == p[0])
		swatch.pressed.connect(_pick.bind(key, p[0]))
		cell.add_child(swatch)
		var name_label := _label(p[1], 20, 700)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name_label)
	_body.add_child(_label("Color", 22, 800))
	_palette(key + "_a")
	if _look[key] != WorkerOutfit.Pattern.PLAIN:
		_body.add_child(_label("Second color", 22, 800))
		_palette(key + "_b")


func _palette(key: String) -> void:
	var colors: Array[String] = WorkerLook.palette(key)
	var big: bool = colors.size() <= 12
	var grid := GridContainer.new()
	grid.columns = 6 if big or key in ["hat", "boots"] else 11
	var side: float = 96.0 if grid.columns == 6 else 49.0
	grid.add_theme_constant_override("h_separation", 7 if grid.columns == 6 else 6)
	grid.add_theme_constant_override("v_separation", 7 if grid.columns == 6 else 6)
	_body.add_child(grid)
	for c: String in colors:
		var dot := Dot.new()
		dot.color = Color(c)
		dot.picture = "kleks" if key in ["skin", "hair", "hat"] else "guzik"
		dot.turn = float((c.hash() % 7) - 3) * (0.35 if dot.picture == "kleks" else 0.12)
		dot.chosen = _look[key] == c
		dot.custom_minimum_size = Vector2(side, side)
		dot.pressed.connect(_pick.bind(key, c))
		grid.add_child(dot)


# --- Klocki -----------------------------------------------------------------------------------------------

## Coś do kliknięcia, co rośnie pod kursorem. Rysują podklasy.
class Pick extends Control:
	signal pressed
	var chosen: bool = false:
		set(v):
			chosen = v
			queue_redraw()

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_grow.bind(1.08))
		mouse_exited.connect(_grow.bind(1.0))

	func _grow(k: float) -> void:
		pivot_offset = size * 0.5
		z_index = 1 if k > 1.0 else 0
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector2.ONE * k, 0.14)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pressed.emit()


## Zaznaczenie: ciepła poświata pod wybraną rzeczą.
static func _halo(on: Control, at: Vector2, r: float) -> void:
	for q: Array in [[1.24, 0.18], [1.15, 0.35], [1.08, 0.9]]:
		on.draw_circle(at, r * q[0], Color(ORANGE, q[1]), true, -1.0, true)


static func _tick(on: Control, at: Vector2, side: float) -> void:
	on.draw_texture_rect(RenderBox.texture("ptaszek"), Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)


## Kolor: klecks farby (skóra, włosy, kask) albo guzik (ubranie), pomalowany w locie.
class Dot extends Pick:
	var color: Color
	var picture: String = "guzik"
	var turn: float = 0.0

	func _draw() -> void:
		var at: Vector2 = size * 0.5
		if chosen:
			OutfitScreen._halo(self, at, size.x * 0.43)
		var t: Texture2D = RenderBox.texture(picture)
		var k: float = size.x * 0.88 / 200.0                 # sama rzecz ma w obrazku 200 px
		draw_set_transform(at, turn, Vector2.ONE * k)
		draw_texture(t, -t.get_size() * 0.5 + Vector2(0, -2), color.lightened(0.07))
		draw_set_transform(Vector2.ZERO)
		if chosen:
			OutfitScreen._tick(self, at + size * Vector2(0.30, 0.30), maxf(size.x * 0.46, 30.0))


## Zakładka: render tej części stroju w barwach gracza. Wybrana leży na jasnej karcie, wyżej i większa, z zakreślaczem pod spodem.
class Tile extends Pick:
	const SIDE := Vector2(98, 104)
	var icon := TextureRect.new()

	func _init() -> void:
		super()
		custom_minimum_size = SIDE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)

	## key = klucz w WorkerLook: ubranie dostaje wzór, reszta sam kolor.
	func paint(look: Dictionary, key: String) -> void:
		if not look.has(key + "_a"):
			icon.self_modulate = Color(look[key]).lightened(0.10)
			return
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/fabric_icon.gdshader")
		mat.set_shader_parameter("kind", look[key])
		mat.set_shader_parameter("repeat", icon.texture.get_size() / 68.0)
		var colors: Array[Color] = WorkerLook.fabric(look[key], Color(look[key + "_a"]), Color(look[key + "_b"]))
		for i in 3:
			mat.set_shader_parameter("color_" + "abc"[i], Vector3(colors[i].r, colors[i].g, colors[i].b))
		icon.material = mat

	func _draw() -> void:
		var r := Rect2(Vector2(-2, -6), Vector2(102, 100)) if chosen else Rect2(Vector2(6, 8), Vector2(86, 84))
		icon.position = r.position
		icon.size = r.size
		if chosen:
			draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(-6, size.y - 16.0, size.x + 12.0, 26.0), false)
			draw_style_box(RenderBox.make("karta", Color("fffdf8")), Rect2(-3, -8, 104, 104))


## Próbka wzoru w wybranych kolorach: ścinek z ząbkowanym brzegiem.
class Fabric extends Pick:
	const SIZE := Vector2(150, 88)

	func setup(kind: int, colors: Array[Color], on: bool) -> void:
		chosen = on
		custom_minimum_size = SIZE
		var cloth := ColorRect.new()
		cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cloth.size = SIZE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/fabric_swatch.gdshader")
		mat.set_shader_parameter("kind", kind)
		mat.set_shader_parameter("size", SIZE)
		mat.set_shader_parameter("picked", 1.0 if on else 0.0)
		for i in 3:
			mat.set_shader_parameter("color_" + "abc"[i], Vector3(colors[i].r, colors[i].g, colors[i].b))
		cloth.material = mat
		add_child(cloth)
		if on:
			var tick := TextureRect.new()
			tick.texture = RenderBox.texture("ptaszek")
			tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tick.size = Vector2(44, 44)
			tick.position = SIZE - Vector2(46, 48)
			tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(tick)
