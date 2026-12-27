class_name CasinoHud
extends MiniHud
## HUD gier kasyna: pula ekipy, karta gry z wypłatami i zwrotem, żetony stawek, przyciski i kursor-łapka. Własne rzeczy dorysowuje gra w paint().

const HAND: Texture2D = preload("res://assets/ui/kursor/raczka.svg")
const HAND_DOWN: Texture2D = preload("res://assets/ui/kursor/raczka_klik.svg")
const CHIP_FACE: Array[Color] = [Color("5f9fe8"), Color("57b86a"), Color("e0503f"), Color("2f2a3a"), Color("b8762e")]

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
	var r := Rect2(size.x - 340, 36, 304, 96)
	card(r)
	coin(r.position + Vector2(50, 48), 30.0, UITheme.HUD_YELLOW)
	write("PULA EKIPY", r.position + Vector2(94, 26), 18, Color("b9b2c8"))
	write("%s zł" % CasinoCatalog.money(roundi(_shown)), r.position + Vector2(94, 60), 40, Color.WHITE)
	var y: float = r.end.y + 26
	for f: Array in _floats.duplicate():
		f[2] += delta
		if f[2] > 2.2:
			_floats.erase(f)
			continue
		write(f[0], Vector2(r.end.x - 14, y - 8.0 * f[2]), 28, Color(f[1], 1.0 - smoothstep(1.6, 2.2, f[2])), 1, 10)
		y += 32


func _rules(b: CasinoBank) -> void:
	var list: Array = _g.rows()
	var step: float = 34.0 if list.size() <= 11 else 29.0
	var r := Rect2(36, 36, 372, 104 + list.size() * step + 8)
	card(r)
	write(String(_g.info()["name"]).to_upper(), r.position + Vector2(22, 34), 28, UITheme.HUD_YELLOW)
	var back: float = _g.info()["back"]
	var tag: String = "wraca %s zł ze 100" % (str(back).replace(".", ",").trim_suffix(",0")) if back > 0.0 else "liczy się zręczność"
	write(tag, r.position + Vector2(22, 66), 20, Color("b9b2c8"))
	if b.evening == _g.id:
		card(Rect2(r.position + Vector2(0, r.size.y + 14), Vector2(r.size.x, 44)), Color("b8412f"), 12, 3)
		write("GRA WIECZORU: wygrane +10%", r.position + Vector2(r.size.x * 0.5, r.size.y + 36), 23, Color.WHITE, 0)
	var y: float = r.position.y + 104
	for row: Array in list:
		if row.size() > 2 and row[2]:
			draw_rect(Rect2(r.position.x + 4, y - step * 0.5, r.size.x - 8, step), Color(1, 0.82, 0.25, 0.24))
		write(row[0], Vector2(r.position.x + 22, y), 23, Color("e6e0f0"))
		write(row[1], Vector2(r.end.x - 22, y), 25, UITheme.HUD_YELLOW, 1)
		y += step


## Na dole: żetony stawek i przyciski, razem na środku.
func _bottom(b: CasinoBank) -> void:
	var list: Array = _g.buttons()
	var wide: Array = []
	var w: float = 0.0
	for q: Dictionary in list:
		var one: float = maxf(font_of(800).get_string_size(q["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 48.0, 120.0)
		wide.append(one)
		w += one + 16.0
	var stakes: bool = _g.can_stake()
	if stakes:
		w += _chips(b) * 104.0 + (28.0 if not list.is_empty() else 0.0)
	var x: float = (size.x - w) * 0.5
	var y: float = size.y - 156.0
	if stakes:
		for i in _chips(b):
			var c := Vector2(x + 52, y)
			var on: bool = _g.level == i
			var off: bool = i == CasinoCatalog.ALL_IN and b.all_in_used or b.blocker(i) != ""
			var hot: bool = _g.hover == "stake%d" % i
			chip(c - Vector2(0, 10 if on else 0), 42.0 + 4.0 * float(hot and not off), CHIP_FACE[i] if not off else Color("6a6470"), "WSZYSTKO" if i == 3 else str(b.stake(i)), on)
			if i == CasinoCatalog.ITEM:
				write(b.item["name"], c - Vector2(0, 66), 20, UITheme.HUD_YELLOW, 0, 9)
			write(str(i + 1), c + Vector2(0, 58), 18, Color("d8d2e2"), 0, 8)
			_rects["stake%d" % i] = Rect2(c - Vector2(48, 52), Vector2(96, 110))
			x += 104.0
		x += 28.0
	for i in list.size():
		var q: Dictionary = list[i]
		var r := Rect2(x, y - 36, wide[i], 62)
		var off: bool = q.get("off", false)
		var face: Color = q.get("color", Color("fff6e2"))
		if off:
			face = Color("8d86a0")
		elif _g.hover == q["id"]:
			face = face.lightened(0.25)
		card(r, face, 14)
		write(q["text"], r.get_center(), 27, UITheme.INK, 0)
		if q.get("key", "") != "":
			write(q["key"], Vector2(r.get_center().x, r.end.y + 21), 18, Color("d8d2e2"), 0, 8)
		if not off:
			_rects[q["id"]] = r
		x += wide[i] + 16.0


## Żeton: ząbkowany brzeg i kwota.
func chip(at: Vector2, r: float, color: Color, text: String, on: bool = false) -> void:
	if on:
		draw_circle(at, r + 8.0, UITheme.HUD_YELLOW, true, -1.0, true)
	draw_circle(at + Vector2(0, 5), r + 3.0, UITheme.INK, true, -1.0, true)
	draw_circle(at, r + 3.0, UITheme.INK, true, -1.0, true)
	draw_circle(at, r, color, true, -1.0, true)
	for k in 6:
		draw_arc(at, r - 5.0, TAU * k / 6.0 - 0.2, TAU * k / 6.0 + 0.2, 6, CREAM, 10.0, true)
	draw_circle(at, r * 0.68, color.lightened(0.12), true, -1.0, true)
	draw_arc(at, r * 0.68, 0, TAU, 32, CREAM, 2.5, true)
	write(text, at, 26 if text.length() < 5 else 15, Color.WHITE, 0, 7, 900)


func coin(at: Vector2, r: float, color: Color) -> void:
	draw_circle(at + Vector2(0, 4), r + 3.0, UITheme.INK, true, -1.0, true)
	draw_circle(at, r + 3.0, UITheme.INK, true, -1.0, true)
	draw_circle(at, r, color, true, -1.0, true)
	draw_arc(at, r * 0.74, 0, TAU, 32, color.darkened(0.25), 3.0, true)
	write("zł", at, roundi(r * 0.86), color.darkened(0.45), 0, 0, 900)


func _cursor() -> void:
	if _g.free_look() or _g.me < 0:
		return
	var text: String = _g.hover_text(_g.hover)
	if text != "":
		var w: float = font_of(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 32.0
		var p := (_g.cursor + Vector2(26, -58)).clamp(Vector2(8, 8), Vector2(size.x - w - 8, size.y))
		card(Rect2(p, Vector2(w, 44)), Color("fff6e2"), 12, 3)
		write(text, p + Vector2(w * 0.5, 22), 25, UITheme.INK, 0)
	var t: Texture2D = HAND_DOWN if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else HAND
	draw_texture_rect(t, Rect2(_g.cursor - Vector2(18, 5), Vector2(48, 48)), false)


## Pasek (0..1) z podpisem, np. odliczanie.
func bar(r: Rect2, k: float, color: Color) -> void:
	card(r, Color("211e29"), 10, 3)
	if k > 0.02:
		card(Rect2(r.position + Vector2(5, 5), Vector2((r.size.x - 10) * clampf(k, 0, 1), r.size.y - 10)), color, 7, 0)
