class_name CasinoHud
extends MiniHud
## HUD gier kasyna: pula ekipy, kartka z wypłatami i zwrotem, żetony stawek, przyciski i kursor-łapka. Własne rzeczy dorysowuje gra w paint().
## Wygląd jak reszta gry: papier, metki, klawisze i żetony z renderów (RenderBox, tools/ui/menu_render.py).

const HAND: Texture2D = preload("res://assets/ui/kursor/raczka.svg")
const HAND_DOWN: Texture2D = preload("res://assets/ui/kursor/raczka_klik.svg")
const CHIPS: Array[String] = ["zeton_1", "zeton_2", "zeton_3", "zeton_wszystko", "zeton_mebel"]
const PAPER := Color("fff6e2")
const GOLD := Color("ffbe45")
const CHIP_STEP: float = 112.0

var _g: CasinoGame
var _rects: Dictionary = {}            ## id przycisku -> Rect2
var _shown: float = -1.0               ## licznik puli jedzie do prawdziwej wartości
var _floats: Array = []                ## [napis, kolor, czas]


func _init(p_game: CasinoGame) -> void:
	super(p_game)
	_g = p_game


func _ready() -> void:
	var b: CasinoBank = _g.bank()
	if b != null:
		b.moved.connect(_on_moved)
		b.item_done.connect(_on_item)


## Ile żetonów na dole: piąty to mebel klienta, gdy leży na wadze.
func _chips(b: CasinoBank) -> int:
	return 4 if b.item.is_empty() else 5


func _on_item(it: Dictionary, kept: bool) -> void:
	_floats.append(["%s: %s" % [it["name"], "wraca do busa" if kept else "PRZEPADŁ"], UITheme.HUD_GREEN if kept else UITheme.HUD_RED, 0.0])


func _on_moved(peer: int, amount: int, _where: String) -> void:
	var name: String = "" if peer == multiplayer.get_unique_id() else Net.get_player_name(peer).left(10) + "  "
	_floats.append(["%s%s%s" % [name, "+" if amount > 0 else "", CasinoCatalog.money(amount)], UITheme.HUD_GREEN if amount > 0 else UITheme.HUD_RED, 0.0])
	if _floats.size() > 5:
		_floats.pop_front()


func button_at(p: Vector2) -> Variant:
	for b: String in _rects:
		if (_rects[b] as Rect2).has_point(p):
			return b
	return null


func _draw() -> void:
	paint()
	if _flash_t < 1.8 and flash != "":      # duży napis: naklejka, która wskakuje i znika
		var k: float = 1.0 + 0.4 * exp(-_flash_t * 9.0) * cos(_flash_t * 22.0)
		sticker(flash, Vector2(size.x * 0.5, size.y * 0.23 - _flash_t * 12.0), 62, _flash_color, -2.5, k, 1.0 - smoothstep(1.4, 1.8, _flash_t))


## Render rozciągnięty na prostokąt (etykieta, karta, klawisz, notatka).
func box(kind: String, r: Rect2, tint: Color = PAPER, press: float = 0.0) -> void:
	draw_style_box(RenderBox.make(kind, tint, 0.0, 0.0, press), r)


## Napis na metce, ze środkiem w `at`. Białe i szare kolory robią się papierowe.
func sticker(text: String, at: Vector2, px: int, color: Color, turn: float = 0.0, k: float = 1.0, alpha: float = 1.0) -> void:
	var tint: Color = PAPER if color.s < 0.12 else color.lerp(PAPER, 0.22)
	var w: float = font_of(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.95
	var h: float = px * 1.36
	draw_set_transform(at, deg_to_rad(turn), Vector2.ONE * k)
	box("etykieta", Rect2(-w * 0.5, -h * 0.5, w, h), Color(tint, alpha))
	write(text, Vector2(0, -2), px, Color(UITheme.MENU_INK, alpha), 0)
	draw_set_transform(Vector2.ZERO)


## Klawisz pod żetonem albo przyciskiem.
func keycap(text: String, center: Vector2) -> void:
	var w: float = maxf(font_of(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0, 32.0)
	box("klawisz", Rect2(center.x - w * 0.5, center.y - 15, w, 30), Color("fff4dc"))
	write(text, center - Vector2(0, 3), 16, UITheme.MENU_INK, 0)


func paint() -> void:
	_rects.clear()
	var b: CasinoBank = _g.bank()
	if b == null:
		return
	_pool(b)
	_rules(b)
	_g.paint(self)
	_bottom(b)
	_cursor()


func _pool(b: CasinoBank) -> void:
	var delta: float = get_process_delta_time()
	_shown = b.pool if _shown < 0.0 else move_toward(_shown, b.pool, maxf(absf(b.pool - _shown) * 5.0, 60.0) * delta)
	var r := Rect2(size.x - 344, 40, 304, 98)
	box("karta", r)
	draw_texture_rect(RenderBox.texture("zetony"), Rect2(r.position + Vector2(-34, -20), Vector2(134, 134)), false)
	write("PULA EKIPY", r.position + Vector2(108, 27), 18, BossNote.SOFT)
	write("%s zł" % CasinoCatalog.money(roundi(_shown)), r.position + Vector2(108, 61), 40, UITheme.MENU_INK)
	var y: float = r.end.y + 32
	for f: Array in _floats.duplicate():
		f[2] += delta
		if f[2] > 2.2:
			_floats.erase(f)
			continue
		var w: float = font_of(800).get_string_size(f[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 26.0
		sticker(f[0], Vector2(r.end.x - w * 0.5, y - 8.0 * f[2]), 25, f[1], 0.0, 1.0, 1.0 - smoothstep(1.6, 2.2, f[2]))
		y += 42


## Kartka z wypłatami, przyklejona taśmą.
func _rules(b: CasinoBank) -> void:
	var list: Array = _g.rows()
	var step: float = 34.0 if list.size() <= 11 else 29.0
	var r := Rect2(38, 46, 384, 118 + list.size() * step + 34)
	box("notatka", r, Color.WHITE)
	draw_set_transform(Vector2(r.position.x + r.size.x * 0.72, r.position.y + 1), deg_to_rad(3.5))
	draw_texture_rect(RenderBox.texture("tasma"), Rect2(-60, -24, 120, 47), false)
	draw_set_transform(Vector2.ZERO)
	var hand: Font = BossNote.hand_font()
	var title: String = _g.info()["name"]
	var px: int = 40
	while hand.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 56 and px > 24:
		px -= 2
	var wide: float = hand.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(r.position + Vector2(14, 40), Vector2(wide + 24, 26)), false, Color(1, 1, 1, 0.85))
	draw_string(hand, r.position + Vector2(26, 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, BossNote.INK)
	var back: float = _g.info()["back"]
	var tag: String = "wraca %s zł ze 100" % (str(back).replace(".", ",").trim_suffix(",0")) if back > 0.0 else "liczy się zręczność"
	write(tag, r.position + Vector2(26, 86), 19, BossNote.SOFT, -1, 0, 700)
	var y: float = r.position.y + 122
	for i in list.size():
		var row: Array = list[i]
		if i > 0:
			draw_rect(Rect2(r.position.x + 24, y - step * 0.5 - 1, r.size.x - 48, 1.5), BossNote.LINE)
		if row.size() > 2 and row[2]:
			draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(r.position.x + 10, y - step * 0.86, r.size.x - 20, step * 1.72), false, Color(1, 1, 1, 0.9))
		write(row[0], Vector2(r.position.x + 26, y), 22, BossNote.INK, -1, 0, 700)
		write(row[1], Vector2(r.end.x - 26, y), 24, BossNote.INK, 1)
		y += step
	if b.evening == _g.id:
		sticker("GRA WIECZORU: wygrane +10%", Vector2(r.position.x + r.size.x * 0.5 - 8, r.end.y + 24), 23, GOLD, -1.5)


## Na dole: żetony stawek i przyciski, razem na środku.
func _bottom(b: CasinoBank) -> void:
	var list: Array = _g.buttons()
	var wide: Array = []
	var w: float = 0.0
	for q: Dictionary in list:
		var one: float = maxf(font_of(800).get_string_size(q["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 52.0, 124.0)
		wide.append(one)
		w += one + 16.0
	var stakes: bool = _g.can_stake()
	if stakes:
		w += _chips(b) * CHIP_STEP + (28.0 if not list.is_empty() else 0.0)
	var x: float = (size.x - w) * 0.5
	var y: float = size.y - 178.0
	if stakes:
		for i in _chips(b):
			var c := Vector2(x + CHIP_STEP * 0.5, y)
			var on: bool = _g.level == i
			var off: bool = i == CasinoCatalog.ALL_IN and b.all_in_used or b.blocker(i) != ""
			var hot: bool = _g.hover == "stake%d" % i
			chip(c - Vector2(0, 12 if on else 0), 1.0 + 0.07 * float(hot and not off), i, str(b.stake(i)), on, off)
			if i == CasinoCatalog.ALL_IN:
				sticker("WSZYSTKO", c - Vector2(0, 74 if on else 62), 17, GOLD if not off else Color("cfc3ac"))
			elif i == CasinoCatalog.ITEM:
				sticker(String(b.item["name"]).left(16), c - Vector2(0, 74 if on else 62), 17, PAPER)
			keycap(str(i + 1), c + Vector2(0, 72))
			_rects["stake%d" % i] = Rect2(c - Vector2(52, 56), Vector2(104, 144))
			x += CHIP_STEP
		x += 28.0
	for i in list.size():
		var q: Dictionary = list[i]
		var r := Rect2(x, y - 34, wide[i], 60)
		var off: bool = q.get("off", false)
		var hot: bool = _g.hover == q["id"] and not off
		var face: Color = (q.get("color", PAPER) as Color).lerp(PAPER, 0.15) if not off else Color("cfc3ac")
		var down: float = 4.0 if hot and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0
		box("etykieta", r.grow(2.0 if hot and down == 0.0 else 0.0), face.lightened(0.22) if hot else face, down)
		write(q["text"], r.get_center() + Vector2(0, down - 2), 27, Color(UITheme.MENU_INK, 0.45 if off else 1.0), 0)
		if q.get("key", "") != "":
			keycap(q["key"], Vector2(r.get_center().x, y + 54))
		if not off:
			_rects[q["id"]] = r
		x += wide[i] + 16.0


## Żeton z renderu, kwota na jasnym środku.
func chip(at: Vector2, k: float, kind: int, text: String, on: bool = false, off: bool = false) -> void:
	if on:
		for q: Array in [[64.0, 0.16], [59.0, 0.30], [55.0, 0.65]]:
			draw_circle(at + Vector2(0, 2), q[0] * k, Color(GOLD, q[1]), true, -1.0, true)
	var full := Vector2(132, 140) * k
	draw_texture_rect(RenderBox.texture(CHIPS[kind]), Rect2(at - full * 0.5 + Vector2(0, 4), full), false, Color.WHITE if not off else Color(0.66, 0.63, 0.60, 0.85))
	write(text, at + Vector2(0, -1), 28 if text.length() < 4 else (24 if text.length() < 5 else 19), Color(UITheme.MENU_INK, 0.5 if off else 1.0), 0, 0, 900)


func _cursor() -> void:
	if _g.free_look() or _g.me < 0:
		return
	var text: String = _g.hover_text(_g.hover)
	if text != "":
		var w: float = font_of(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 34.0
		var p := (_g.cursor + Vector2(26, -60)).clamp(Vector2(8, 8), Vector2(size.x - w - 8, size.y))
		box("etykieta", Rect2(p, Vector2(w, 42)))
		write(text, p + Vector2(w * 0.5, 19), 24, UITheme.MENU_INK, 0)
	var t: Texture2D = HAND_DOWN if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else HAND
	draw_texture_rect(t, Rect2(_g.cursor - Vector2(18, 5), Vector2(48, 48)), false)
