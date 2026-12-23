class_name DesktopWallpaper
extends Control
## Tapeta pulpitu: obrazek z assets/ui/tapety (tools/preview/desktop_art.gd, tools/ui/tapety.py) albo "miasto" rysowane
## w kodzie: zachód słońca, a na dachu jednego bloku kanapa z dwoma typami (z ziarna - zawsze ten sam obrazek).
## Którą pokazać, trzyma Company.wallpaper(); `fixed` = miniatura w WallpaperPicker. Lewy pas przyciemniony pod ikony.

## [id, nazwa], pierwsza = domyślna
const LIST: Array = [["wzgorze", "Zielone wzgórze"], ["miasto", "Zachód nad miastem"], ["plaza", "Urlop"], ["zima", "Zimowy kurs"],
		["neon", "Nocna trasa"], ["kosmos", "Daleka dostawa"], ["kartony", "Do wyniesienia"], ["klasyczna", "Klasyczna"]]
const ART: String = "res://assets/ui/tapety/%s.webp"

const SKY_TOP: Color = Color(0.075, 0.06, 0.16)
const SKY_MID: Color = Color(0.3, 0.15, 0.36)
const SKY_LOW: Color = Color(0.93, 0.48, 0.3)
const SUN: Color = Color(1.0, 0.8, 0.42)
const FAR: Color = Color(0.25, 0.12, 0.29)
const NEAR: Color = Color(0.09, 0.065, 0.13)
const WINDOW: Color = Color(1.0, 0.84, 0.45)


var fixed: String = ""
var _id: String = ""
var _pic: Texture2D
var _logo: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_logo = UITheme.load_texture(UITheme.LOGO_PATH)
	resized.connect(queue_redraw)
	refresh()


func refresh() -> void:
	var id: String = fixed if fixed != "" else Company.wallpaper()
	if id == _id:
		return
	_id = id
	_pic = load(ART % id) as Texture2D if ResourceLoader.exists(ART % id) else null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 8.0 or h < 8.0:
		return
	if _pic != null:
		# Wypełnij cały pulpit, nadmiar uciekaj równo z obu stron.
		var ps: Vector2 = _pic.get_size()
		var k: float = maxf(w / ps.x, h / ps.y)
		draw_texture_rect_region(_pic, Rect2(0, 0, w, h), Rect2((ps - size / k) * 0.5, size / k))
	else:
		_city(w, h)
	if fixed == "":
		# Przyciemnienie pod kolumną ikon.
		var band: float = 260.0
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(band, 0), Vector2(band, h), Vector2(0, h)]),
				PackedColorArray([Color(0, 0, 0, 0.42), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.42)]))


func _city(w: float, h: float) -> void:
	var u: float = h / 1028.0  # rozmiary bloków są w pikselach pulpitu 1080p, miniatura je zmniejsza
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))
	w /= u
	h = 1028.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var horizon: float = h * 0.74

	# Niebo: trzy przejścia kolorów.
	_vgradient(0.0, h * 0.45, SKY_TOP, SKY_MID)
	_vgradient(h * 0.45, horizon, SKY_MID, SKY_LOW)
	draw_rect(Rect2(0, horizon, w, h - horizon), SKY_LOW)

	# Gwiazdy w górnej części.
	for i in 90:
		var p := Vector2(rng.randf() * w, pow(rng.randf(), 1.6) * h * 0.42)
		var a: float = rng.randf_range(0.25, 0.9) * (1.0 - p.y / (h * 0.45))
		draw_circle(p, rng.randf_range(0.8, 2.0), Color(1, 1, 1, a))

	# Słońce z poświatą i paskami (retro).
	var sun_c := Vector2(w * 0.5, horizon - h * 0.27)
	var sun_r: float = h * 0.15
	for k in 6:
		draw_circle(sun_c, sun_r * (1.0 + 0.22 * (6 - k)), Color(SUN, 0.035))
	draw_circle(sun_c, sun_r, SUN)
	for k in 5:
		var y: float = sun_c.y + sun_r * (0.12 + k * 0.17)
		draw_rect(Rect2(sun_c.x - sun_r - 2, y, sun_r * 2 + 4, 3.0 + k * 1.6), SKY_LOW.lerp(SKY_MID, 0.25))

	# Dalekie bloki.
	var x: float = -10.0
	while x < w:
		var bw: float = rng.randf_range(40, 110)
		var bh: float = h * rng.randf_range(0.08, 0.27)
		draw_rect(Rect2(x, horizon - bh, bw, h), FAR)
		if rng.randf() < 0.3:  # antena
			draw_line(Vector2(x + bw * 0.5, horizon - bh), Vector2(x + bw * 0.5, horizon - bh - 18), FAR, 3)
		x += bw + rng.randf_range(-6, 0)

	# Bliskie bloki z oświetlonymi oknami; jeden szeroki z kanapą na dachu.
	var couch_x: float = w * 0.8
	var roof_y: float = 0.0
	var ground: float = h * 0.86
	x = -20.0
	while x < w:
		var bw: float = rng.randf_range(70, 150)
		var bh: float = h * rng.randf_range(0.1, 0.24)
		var is_couch_block: bool = x <= couch_x and x + bw >= couch_x - 40.0 and roof_y == 0.0
		if is_couch_block:
			bw = maxf(bw, 240.0)
			bh = h * 0.2
			x = couch_x - bw * 0.5
			roof_y = ground - bh
		var top: float = ground - bh
		draw_rect(Rect2(x, top, bw, bh), NEAR)
		var cols: int = int(bw / 22.0)
		var rows: int = int(bh / 26.0)
		for cx in cols:
			for cy in rows:
				if rng.randf() < 0.22:
					var wr := Rect2(x + 9 + cx * 22, top + 12 + cy * 26, 9, 12)
					draw_rect(wr, Color(WINDOW, rng.randf_range(0.5, 0.95)))
		x += bw + rng.randf_range(4, 22)
	draw_rect(Rect2(0, ground, w, h - ground), NEAR)
	if roof_y > 0.0:
		_couch(Vector2(couch_x, roof_y), h / 1000.0)

	# Logo w prawym górnym rogu.
	if _logo != null:
		var lw: float = minf(w * 0.17, 300.0)
		var lh: float = lw * _logo.get_height() / maxf(1.0, _logo.get_width())
		draw_texture_rect(_logo, Rect2(w - lw - 36.0, 30.0, lw, lh), false, Color(1, 1, 1, 0.85))
	draw_set_transform(Vector2.ZERO)


func _vgradient(y0: float, y1: float, c0: Color, c1: Color) -> void:
	var w: float = 4000.0
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([c0, c0, c1, c1]))


## Kanapa i dwóch typów na niej (sylwetki), stojąca na dachu w punkcie `base` (środek).
func _couch(base: Vector2, k: float) -> void:
	var c: Color = NEAR
	var s: float = maxf(k, 0.5)
	var cw: float = 190.0 * s
	var left: float = base.x - cw * 0.5
	# Dwóch typów: głowy i tułowia (za oparciem widać tylko górę).
	for i in 2:
		var gx: float = left + cw * (0.33 + 0.34 * i)
		var sit: float = base.y - 44.0 * s
		draw_rect(Rect2(gx - 15 * s, sit - 44 * s, 30 * s, 46 * s), c)
		draw_circle(Vector2(gx, sit - 58 * s), 15 * s, c)
	# Ręka jednego na ramieniu drugiego.
	draw_line(Vector2(left + cw * 0.38, base.y - 80 * s), Vector2(left + cw * 0.6, base.y - 84 * s), c, 8 * s)
	# Kanapa: oparcie, siedzisko, boki, nóżki.
	draw_rect(Rect2(left + 14 * s, base.y - 58 * s, cw - 28 * s, 34 * s), c)
	draw_rect(Rect2(left + 6 * s, base.y - 30 * s, cw - 12 * s, 22 * s), c)
	for side in [left, left + cw - 26 * s]:
		draw_rect(Rect2(side, base.y - 44 * s, 26 * s, 38 * s), c)
	for leg in [left + 10 * s, left + cw - 18 * s]:
		draw_rect(Rect2(leg, base.y - 8 * s, 8 * s, 8 * s), c)
	# Lampka nad nimi (sznur z żarówką) - ciepły akcent.
	var lamp := Vector2(base.x + cw * 0.62, base.y - 120 * s)
	draw_line(Vector2(base.x + cw * 0.62, base.y), lamp, c, 4 * s)
	draw_circle(lamp, 16 * s, Color(WINDOW, 0.18))
	draw_circle(lamp, 6 * s, WINDOW)
