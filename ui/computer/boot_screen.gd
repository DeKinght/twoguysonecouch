class_name BootScreen
extends Control
## Uruchamianie systemu Kanapa 98: 3 sekundy. Włączenie kineskopu, BIOS, ekran ładowania z paskiem, potem pulpit.
## Rysowane w małej rozdzielczości i powiększane bez wygładzania, na wierzchu linie kineskopu. Klik albo klawisz pomija.

signal finished

const OS_NAME: String = "Couch 98"
const LENGTH: float = 3.0
const BIOS_FROM: float = 0.14
const SPLASH_FROM: float = 1.25
const FADE_FROM: float = 2.78
const PX: int = 20                   ## przy tym rozmiarze (i wielokrotnościach) font trafia w piksele
const FONT: String = "res://assets/ui/fonts/terminal.ttf"
const SOUND: String = "res://assets/audio/ui/komp_%s.wav"
## Kanapa z pikseli: 1 = obrys, 2 = obicie, 3 = jasne obicie.
const COUCH: Array[String] = [
	"..11111111111111..", ".1333333213333331.", ".1322222212222221.", ".1322222212222221.", "111222222122222111", "131111111111111131",
	"132133333133331231", "122122222122221221", "122111111111111221", "122222222222222221", "111111111111111111", ".11............11."]
## [czas od startu BIOS-u, tekst]; %d = licznik pamięci
const LINES: Array = [
	[0.0, "COUCH BIOS 4.2   (C) 1998 Two Guys, One Motherboard"],
	[0.1, ""],
	[0.12, "Processor   Couchium 166 MHz, two-seater"],
	[0.2, "Memory      %d KB"],
	[0.52, "Disk C:     two boxes of free space"],
	[0.62, "Mouse       found under the couch"],
	[0.72, "Printer     better not to ask"],
	[0.86, ""],
	[0.88, "Starting: " + OS_NAME],
]
## [czas od początku ładowania, postęp, co się dzieje]
const STEPS: Array = [
	[0.0, 0.0, "Carrying in the icons"], [0.3, 0.28, "Carrying in the icons"], [0.42, 0.34, "Looking for the remote"], [0.72, 0.62, "Looking for the remote"],
	[0.86, 0.66, "Straightening our backs"], [1.12, 0.92, "Straightening our backs"], [1.28, 1.0, "You may be seated"]]

var time: float = -1.0
var _screen: Control
var _holder: SubViewportContainer
var _font: FontFile
var _sounds: Dictionary = {}
var _done: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = (load(FONT) as FontFile).duplicate() as FontFile
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.hinting = TextServer.HINTING_NONE
	_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var holder := SubViewportContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.stretch = true
	_holder = holder
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var vp := SubViewport.new()
	vp.disable_3d = true
	holder.add_child(vp)
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.draw.connect(_paint)
	vp.add_child(_screen)

	var tube := ColorRect.new()  # linie kineskopu i ciemniejsze brzegi
	tube.set_anchors_preset(Control.PRESET_FULL_RECT)
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type canvas_item; void fragment(){ vec2 p = UV*2.0-1.0; float line = 0.5+0.5*sin(FRAGCOORD.y*2.0944); float roll = smoothstep(0.12,0.0,abs(fract(UV.y-TIME*0.35)-0.5)); COLOR = vec4(0.0,0.0,0.0, clamp(line*0.14 + dot(p*p,p*p)*0.28 - roll*0.05, 0.0, 1.0)); }"
	tube.material = mat
	add_child(tube)
	for id: String in ["bip", "dysk", "start"]:
		var p := AudioStreamPlayer.new()
		p.stream = load(SOUND % id)
		add_child(p)
		_sounds[id] = p


## Czarny ekran przed startem (kamera dopiero podjeżdża).
func reset() -> void:
	stop()
	preview(-1.0)


## Pokazuje jedną chwilę uruchamiania, bez dźwięku.
func preview(at: float) -> void:
	_holder.stretch_shrink = maxi(1, roundi(get_viewport_rect().size.y / 360.0))
	_done = false
	time = at
	visible = true
	modulate.a = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.queue_redraw()


func stop() -> void:
	_done = true
	for id: String in _sounds:
		(_sounds[id] as AudioStreamPlayer).stop()


func start() -> void:
	time = 0.0
	(_sounds["dysk"] as AudioStreamPlayer).play()


func skip() -> void:
	if time >= 0.0 and time < FADE_FROM:
		(_sounds["dysk"] as AudioStreamPlayer).stop()
		_advance(FADE_FROM)


func _process(delta: float) -> void:
	if time < 0.0 or _done:
		return
	_advance(minf(time + minf(delta, 0.1), LENGTH))


func _advance(to: float) -> void:
	if time < BIOS_FROM and to >= BIOS_FROM and to < SPLASH_FROM:
		(_sounds["bip"] as AudioStreamPlayer).play()
	if time < FADE_FROM and to >= FADE_FROM:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		(_sounds["start"] as AudioStreamPlayer).play()
		finished.emit()
	time = to
	modulate.a = 1.0 - smoothstep(FADE_FROM, LENGTH, time)
	_screen.queue_redraw()
	if time >= LENGTH:
		_done = true
		visible = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()


func _paint() -> void:
	var size_: Vector2 = _screen.size
	_screen.draw_rect(Rect2(Vector2.ZERO, size_), Color.BLACK)
	if time < BIOS_FROM:
		# Kineskop się rozgrzewa: kreska rozszerza się w poziomie, potem w pionie.
		var k: float = clampf(time / BIOS_FROM, 0.0, 1.0)
		var w: float = size_.x * minf(1.0, k * 1.8)
		var h: float = maxf(2.0, size_.y * pow(maxf(0.0, k - 0.5) * 2.0, 2.0))
		_screen.draw_rect(Rect2((size_ - Vector2(w, h)) * 0.5, Vector2(w, h)), Color(0.85, 0.95, 1.0, 1.0 - k * 0.6))
	elif time < SPLASH_FROM:
		_paint_bios(time - BIOS_FROM, size_)
	else:
		_paint_splash(time - SPLASH_FROM, size_)


func _paint_bios(at: float, area: Vector2) -> void:
	var grey := Color(0.72, 0.74, 0.7)
	var y: float = 30.0
	var last := Vector2(24, y)
	for line: Array in LINES:
		if at < float(line[0]):
			break
		var text: String = line[1]
		if text.contains("%d"):
			var part: float = clampf((at - float(line[0])) / 0.28, 0.0, 1.0)
			text = text % (int(65536 * part) / 512 * 512)
			if part >= 1.0:
				text += "  OK"
		_write(Vector2(24, y), text, PX, Color.WHITE if y < 40.0 else grey)
		last = Vector2(24 + _width(text, PX) + 4, y)
		y += 21.0
	if fmod(at, 0.3) < 0.18:
		_screen.draw_rect(Rect2(last + Vector2(0, -12), Vector2(8, 14)), grey)
	_couch(Vector2(area.x - 24 - 18 * 4, 44), 4.0)
	_write(Vector2(24, area.y - 18), "Click to skip startup", PX, Color(0.45, 0.47, 0.45))


func _paint_splash(at: float, area: Vector2) -> void:
	# Niebo pasami, jak przy 256 kolorach.
	var bands: int = 18
	for i in bands:
		var k: float = i / float(bands - 1)
		_screen.draw_rect(Rect2(0, floorf(area.y * i / bands), area.x, ceilf(area.y / bands) + 1.0), Color(0.04, 0.16, 0.36).lerp(Color(0.2, 0.6, 0.72), k * k))
	var mid: float = floorf(area.x * 0.5)
	var top: float = floorf(area.y * 0.17)
	# Kanapa spada na miejsce i raz podskakuje.
	var drop: float = clampf(at / 0.32, 0.0, 1.0)
	var off: float = -60.0 * (1.0 - drop * drop) if drop < 1.0 else -7.0 * sin(clampf((at - 0.32) / 0.16, 0.0, 1.0) * PI)
	_screen.draw_rect(Rect2(mid - 58, top + 85, 116, 4), Color(0, 0, 0, 0.3 * drop))
	_couch(Vector2(mid - 63, top + roundf(off)), 7.0)
	var name_w: float = _width(OS_NAME, PX * 3)
	_write(Vector2(mid - name_w * 0.5 + 3, top + 137), OS_NAME, PX * 3, Color(0.02, 0.08, 0.18))
	_write(Vector2(mid - name_w * 0.5, top + 134), OS_NAME, PX * 3, Color(1.0, 0.965, 0.886))

	var step: int = 0
	while step < STEPS.size() - 1 and at >= float(STEPS[step + 1][0]):
		step += 1
	var part: float = STEPS[step][1]
	if step < STEPS.size() - 1:
		part = lerpf(part, STEPS[step + 1][1], (at - float(STEPS[step][0])) / (float(STEPS[step + 1][0]) - float(STEPS[step][0])))
	var bar := Rect2(mid - 111, floorf(area.y * 0.74), 222, 18)
	_screen.draw_rect(bar, Color(0.02, 0.08, 0.18))
	_screen.draw_rect(Rect2(bar.position + Vector2(0, bar.size.y - 1), Vector2(bar.size.x, 1)), Color(1, 1, 1, 0.55))
	_screen.draw_rect(Rect2(bar.position + Vector2(bar.size.x - 1, 0), Vector2(1, bar.size.y)), Color(1, 1, 1, 0.55))
	for i in floori(part * 18.0 + 0.001):
		_screen.draw_rect(Rect2(bar.position + Vector2(4 + i * 12, 4), Vector2(10, 10)), Color(0.96, 0.64, 0.2))
		_screen.draw_rect(Rect2(bar.position + Vector2(4 + i * 12, 4), Vector2(10, 3)), Color(1.0, 0.82, 0.45))
	var text: String = STEPS[step][2]
	_write(Vector2(mid - _width(text, PX) * 0.5, bar.end.y + 20), text, PX, Color(0.9, 0.96, 1.0))


func _couch(at: Vector2, n: float) -> void:
	for y in COUCH.size():
		for x in COUCH[y].length():
			var c: String = COUCH[y][x]
			if c != ".":
				_screen.draw_rect(Rect2(at + Vector2(x, y) * n, Vector2(n, n)),
						Color("301a0c") if c == "1" else (Color("d64e34") if c == "2" else Color("f07a58")))


func _write(at: Vector2, text: String, px: int, color: Color) -> void:
	_screen.draw_string(_font, at.floor(), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _width(text: String, px: int) -> float:
	return _font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
