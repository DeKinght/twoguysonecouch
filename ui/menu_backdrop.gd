class_name MenuBackdrop
extends Control
## Tło menu głównego: ilustracja, która żyje - lampa się kołysze, w świetle lata kurz, a z kartonu sypią się chrupki.
## Współrzędne ruchomych rzeczy są w pikselach obrazka (1376 × 768).

const ART := Vector2(1376, 768)
const ZOOM: float = 0.965                   ## to samo co w menu_backdrop.gdshader
const MOUTH := Vector2(1024, 548)           ## otwarta strona spadającego kartonu
const STEPS: Array[Vector3] = [Vector3(1040, 1096, 604), Vector3(1004, 1092, 664), Vector3(968, 1088, 724)]   ## x od, x do, y stopnia
const GRAVITY: float = 620.0
const REST: float = 3.0

var _art: TextureRect
var _mat: ShaderMaterial
var _look := Vector2.ZERO
var _t: float = 0.0
var _bits: Array[Dictionary] = []
var _next: float = 0.6


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_art = TextureRect.new()
	_art.texture = UITheme.load_texture(UITheme.MENU_BG_PATH)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/menu_backdrop.gdshader")
	_art.material = _mat
	add_child(_art)


func _process(delta: float) -> void:
	_t += delta
	var m: Vector2 = (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_look = _look.lerp(m, 1.0 - exp(-delta * 3.0))
	_mat.set_shader_parameter("look", _look)
	_mat.set_shader_parameter("sway", sin(_t * 1.25) * (0.75 + 0.25 * sin(_t * 0.31)))
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(0.5, 1.6)
		_drop_bit()
	for b: Dictionary in _bits:
		b["age"] += delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return b["age"] < b["fall"] + REST)
	queue_redraw()


func _drop_bit() -> void:
	var step: Vector3 = STEPS.pick_random()
	var land := Vector2(randf_range(step.x, step.y), step.z + randf_range(-5.0, 5.0))
	var up: float = randf_range(40.0, 110.0)
	var fall: float = (up + sqrt(up * up + 2.0 * GRAVITY * (land.y - MOUTH.y))) / GRAVITY
	_bits.append({"age": 0.0, "fall": fall, "from": MOUTH, "v": Vector2((land.x - MOUTH.x) / fall, -up), "land": land,
			"spin": randf_range(-9.0, 9.0), "turn": randf_range(0.0, TAU), "side": randf_range(0.85, 1.15)})


## Punkt obrazka na ekranie, razem z przesunięciem za myszą.
func _at(p: Vector2) -> Vector2:
	var uv: Vector2 = (p / ART - Vector2(0.5, 0.5) - _look * 0.012) / ZOOM + Vector2(0.5, 0.5)
	return size * 0.5 + (uv - Vector2(0.5, 0.5)) * ART * _zoom()


func _zoom() -> float:
	return maxf(size.x / ART.x, size.y / ART.y)


func _draw() -> void:
	var k: float = _zoom()
	for i in 30:                                     # kurz w świetle lampy
		var s: float = i * 1.618
		var p := Vector2(820.0 + fposmod(s * 173.0 + _t * (5.0 + i % 5), 330.0), 200.0 + fposmod(s * 97.0 + _t * (4.0 + i % 7) + 14.0 * sin(_t * 0.5 + i), 290.0))
		var glow: float = 0.5 + 0.5 * sin(_t * (0.6 + 0.07 * i) + i * 2.0)
		draw_circle(_at(p), (0.7 + 0.25 * (i % 4)) * k, Color(1.0, 0.86, 0.6, 0.30 * glow), true, -1.0, true)
	for b: Dictionary in _bits:
		var t: float = b["age"]
		var fall: float = b["fall"]
		var p: Vector2 = b["land"]
		var turn: float = b["turn"] + b["spin"] * minf(t, fall)
		if t < fall:
			p = b["from"] + b["v"] * t + Vector2(0, 0.5 * GRAVITY * t * t)
		elif t < fall + 0.24:                        # jedno małe odbicie
			p.y -= sin((t - fall) / 0.24 * PI) * 7.0
		var a: float = clampf((fall + REST - t) / 0.8, 0.0, 1.0) * clampf(t * 8.0, 0.0, 1.0)
		var along: Vector2 = Vector2.from_angle(turn) * 2.7 * k * b["side"]
		var c: Vector2 = _at(p)
		draw_line(c - along, c + along, Color("4d4038", a), 9.2 * k)
		draw_circle(c - along, 4.6 * k, Color("4d4038", a), true, -1.0, true)
		draw_circle(c + along, 4.6 * k, Color("4d4038", a), true, -1.0, true)
		for e: Vector2 in [c - along, c, c + along]:
			draw_circle(e, 3.5 * k, Color("d9cfc0", a), true, -1.0, true)
