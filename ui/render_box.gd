@tool
class_name RenderBox
extends StyleBox
## Tło z renderu (assets/ui/menu/render, tools/ui/menu_render.py) rozciągane jak łatka: narożniki zostają, środek się naciąga.
## Obrazki mają podwójną rozdzielczość i margines na cień, a neutralne (etykieta, karta, klawisz, rowek) dają się barwić.

const DIR: String = "res://assets/ui/menu/render/"
const SCALE: float = 0.5
## Obrazek -> [margines na cień, szerokość narożnika liczona od krawędzi], w pikselach interfejsu.
const SHAPES: Dictionary = {"podkladka": [30.0, 100.0], "etykieta": [16.0, 25.0], "karta": [16.0, 27.0], "klawisz": [16.0, 22.0], "rowek": [4.0, 14.0], "notatka": [30.0, 78.0]}

var picture: String = "etykieta"
var tint: Color = Color.WHITE
var press: float = 0.0                 ## tyle w dół (wciśnięty przycisk)
var _texture: Texture2D


static func make(p_picture: String, p_tint: Color = Color.WHITE, pad_x: float = 14.0, pad_y: float = 6.0, p_press: float = 0.0) -> RenderBox:
	var b := RenderBox.new()
	b.picture = p_picture
	b.tint = p_tint
	b.press = p_press
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y + p_press
	b.content_margin_bottom = maxf(pad_y + {"etykieta": 6.0, "klawisz": 9.0, "karta": 3.0}.get(p_picture, 0.0) - p_press, 0.0)
	return b


## Obrazki zostają w pamięci: rysowanie pamięta tylko numer tekstury, więc nie mogą zniknąć zaraz po _draw.
static var _kept: Dictionary = {}


static func texture(p_name: String) -> Texture2D:
	if not _kept.has(p_name):
		_kept[p_name] = load(DIR + p_name + ".webp")
	return _kept[p_name]


func _draw(item: RID, rect: Rect2) -> void:
	if _texture == null:
		_texture = texture(picture)
	var pad: float = SHAPES[picture][0]
	var corner: float = SHAPES[picture][1]
	# Małe pola: narożniki z lewej i prawej (albo góry i dołu) nie mogą na siebie wejść, więc cały obrazek maleje.
	var k: float = minf(1.0, minf(rect.size.x, rect.size.y) * 0.48 / corner)
	var r: Rect2 = rect.grow(pad * k)
	r.position.y += press
	# Dziewięć kawałków rysowanych osobno: NinePatch z mipmapami rozmywa ściśnięty środek i zostawia kreski, gdy środka prawie nie ma.
	var sheet: Vector2 = _texture.get_size()
	var cut: float = (pad + corner) / SCALE
	var edge: float = (pad + corner) * k
	var xs: Array = _cuts(r.position.x, r.size.x, sheet.x, cut, edge, k)
	var ys: Array = _cuts(r.position.y, r.size.y, sheet.y, cut, edge, k)
	for x: Array in xs:
		for y: Array in ys:
			RenderingServer.canvas_item_add_texture_rect_region(item, Rect2(x[0], y[0], x[1], y[1]), _texture.get_rid(), Rect2(x[2], y[2], x[3], y[3]), tint)


## Trzy odcinki w jednym kierunku: [skąd na ekranie, ile, skąd w obrazku, ile]. Krótki środek bierze tylko kawałek obrazka, długi się naciąga.
func _cuts(from: float, long: float, sheet: float, cut: float, edge: float, k: float) -> Array:
	var mid: float = maxf(long - edge * 2.0, 0.0)
	var source: float = sheet - cut * 2.0
	var take: float = source if picture == "podkladka" else minf(source, mid / (SCALE * k))
	var out: Array = [[from, edge, 0.0, cut], [from + long - edge, edge, sheet - cut, cut]]
	if mid > 0.5:
		out.append([from + edge, mid, cut + (source - take) * 0.5, take])
	return out


## Napis na metce rysowany w _draw kontrolki `on`: środek w `at`, turn = przechył [°], k = skala. Białe i szare kolory robią się papierowe.
static func sticker(on: CanvasItem, text: String, at: Vector2, px: int, color: Color, turn: float = 0.0, k: float = 1.0, alpha: float = 1.0) -> void:
	var paper := Color("fff6e2")
	var tint: Color = paper if color.s < 0.12 else color.lerp(paper, 0.22)
	var font: Font = UITheme.hud_font(800)
	var words: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var w: float = words + px * 0.95
	var h: float = px * 1.36
	on.draw_set_transform(at, deg_to_rad(turn), Vector2.ONE * k)
	on.draw_style_box(make("etykieta", Color(tint, alpha)), Rect2(-w * 0.5, -h * 0.5, w, h))
	on.draw_string(font, Vector2(-words * 0.5, -2.0 + (font.get_ascent(px) - font.get_descent(px)) * 0.5), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(UITheme.MENU_INK, alpha))
	on.draw_set_transform(Vector2.ZERO)


## Napis atramentem na środku, do kart i metek z węzłów.
static func words(parent: Node, px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UITheme.app_font(800, -3))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", UITheme.MENU_INK)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Metka z jednym napisem (pierwsze dziecko to Label), na początku ukryta.
static func tag(parent: Node, px: int, tint: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make("etykieta", tint, px * 0.5, px * 0.08))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	words(p, px)
	p.visible = false
	return p
