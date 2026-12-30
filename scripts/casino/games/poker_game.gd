class_name PokerGame
extends CasinoGame
## Poker na kanapie: pięć kart na starym telewizorze, klikasz te, które zostają, reszta idzie na wymianę. Płaci para waletów i lepiej.
## Ekran to SubViewport rysowany tylko wtedy, gdy ktoś gra. Karty na wymianę zna tylko host.

const SCREEN := Vector2(960, 600)
const AT := Vector3(-0.12, 1.12, 0.256)
const GLASS := Vector2(0.96, 0.60)
enum { READY, HOLD, SHOW }

var phase: int = READY
var cards: Array = []
var held: Array = []                           ## numery kart, które zostają (0-4)
var amount: int = 0
var won: int = 0
var peer_in: int = 0
var _deck: Array[int] = []
var _t: float = 9.0
var _view: SubViewport
var _face: Screen


func _init() -> void:
	super("poker")


func _ready() -> void:
	super()
	thing("tv_stary")
	var sofa: Node3D = thing("kanapa_popekana")
	sofa.position = Vector3(-0.12, 0, 2.35)
	sofa.rotation.y = PI
	solid([[Vector3(0, 0.8, 0), Vector3(1.6, 1.6, 0.56)], [Vector3(-0.12, 0.2, 2.45), Vector3(2.1, 0.4, 0.75)], [Vector3(-0.12, 0.45, 2.68), Vector3(2.1, 0.9, 0.25)]])
	MiniSeat.make(self, Vector3(0, 1.0, 0), Vector3(1.6, 1.4, 0.6))
	MiniSeat.make(self, Vector3(-0.12, 0.45, 2.4), Vector3(2.1, 0.9, 0.9))
	_view = SubViewport.new()
	_view.size = Vector2i(SCREEN)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	_face = Screen.new()
	_face.game = self
	_face.size = SCREEN
	_view.add_child(_face)
	var glass := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = GLASS
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _view.get_texture()
	q.material = m
	glass.mesh = q
	glass.position = AT
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)


## Siedzi na kanapie, więc jego miejsce zachodzi na kolizję (casino_check).
func sits() -> bool:
	return true


func lamp() -> float:
	return 0.6


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-0.12, 0.0, 1.98))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-0.24, 1.16, 1.50)).looking_at(AT + Vector3(-0.12, -0.05, 0), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 44.0


func shows_me() -> bool:
	return false


## Które karty warto zostawić: gotowy układ, cztery do koloru albo strita, pary, a jak nic nie ma - do dwóch figur.
static func advice(hand: Array) -> Array:
	var h: int = CasinoCatalog.poker_hand(hand)
	if h >= 3:
		return hand.duplicate()
	var rank: Dictionary = {}
	var suit: Dictionary = {}
	for c: int in hand:
		rank[c / 4] = int(rank.get(c / 4, 0)) + 1
		suit[c % 4] = int(suit.get(c % 4, 0)) + 1
	if h < 0:
		for s: int in suit:
			if suit[s] == 4:
				return hand.filter(func(c: int) -> bool: return c % 4 == s)
	var pairs: Array = hand.filter(func(c: int) -> bool: return rank[c / 4] >= 2)
	if not pairs.is_empty():
		return pairs
	var r: Array = rank.keys()
	r.sort()
	for i in 2:
		if r[i + 3] - r[i] == 3:
			return hand.filter(func(c: int) -> bool: return c / 4 >= r[i] and c / 4 <= r[i + 3])
	return hand.filter(func(c: int) -> bool: return c / 4 >= 9).slice(0, 2)


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	if args.size() != 1:
		return
	if what == &"deal" and phase == READY:
		var bet: int = server_stake(seat, int(args[0]))
		if bet > 0:
			_deck = CasinoCatalog.shoe(rng, 1)
			push(&"deal", [_deck.slice(0, 5), bet, seats[seat]])
	elif what == &"draw" and phase == HOLD:
		_server_draw(args[0])


func _server_draw(keep: Array) -> void:
	var out: Array = []
	for i in 5:
		out.append(cards[i] if i in keep else _deck[5 + i])
	push(&"draw", [out, keep])
	later(1.1, func() -> void: push(&"paid", [bank().server_pay(peer_in, amount, CasinoCatalog.poker_pay(out), id)]))
	later(2.2, func() -> void: push(&"ready"))


## Odchodzi w połowie: gra kończy za niego rozsądnie.
func server_gone(peer: int, _seat: int) -> void:
	if phase == HOLD and peer == peer_in:
		var keep: Array = advice(cards)
		_server_draw(range(5).filter(func(i: int) -> bool: return cards[i] in keep))


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"deal":
			cards = args[0]
			amount = args[1]
			peer_in = args[2]
			held = []
			won = 0
			phase = HOLD
			_t = 0.0
			if level >= CasinoCatalog.ALL_IN:
				level = 1
			play("tasowanie", AT, -10.0, 1.2)
		&"draw":
			cards = args[0]
			held = args[1]
			phase = SHOW
			_t = 0.0
			play("karta", AT, -6.0)
		&"paid":
			won = args[0]
			celebrate(peer_in, amount, won, AT + Vector3(0, 0.5, 0.3))
			if won == 0:
				play("przegrana", AT, -12.0)
		&"ready":
			phase = READY


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func left(_seat: int) -> void:
	_face.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func frame(delta: float) -> void:
	_t += delta
	_face.queue_redraw()


# --- Grający ------------------------------------------------------------------------------------------------------

static func card_rect(i: int) -> Rect2:
	return Rect2(38 + i * 179, 184, 168, 236)


func targets() -> Array:
	if phase != HOLD:
		return []
	return range(5).map(func(i: int) -> Array:
		var p: Vector2 = card_rect(i).get_center() / SCREEN - Vector2(0.5, 0.5)
		return [i, AT + Vector3(p.x * GLASS.x, -p.y * GLASS.y, 0), 105.0])


func can_stake() -> bool:
	return phase == READY


func buttons() -> Array:
	match phase:
		READY:
			return [{"id": "deal", "text": "Deal", "key": "Space", "color": UITheme.HUD_GREEN}]
		HOLD:
			return [{"id": "tip", "text": "Hint"}, {"id": "draw", "text": "Swap %d" % (5 - held.size()) if held.size() < 5 else "Keep them all", "key": "Space", "color": UITheme.HUD_GREEN}]
	return []


func click(what: Variant) -> void:
	if what is int:
		if what in held:
			held.erase(what)
		else:
			held.append(what)
		play("tak", AT, -10.0)
	elif what == "deal":
		if can_pay():
			ask(&"deal", [level])
	elif what == "tip":
		var keep: Array = advice(cards)
		held = range(5).filter(func(i: int) -> bool: return cards[i] in keep)
	elif what == "draw":
		ask(&"draw", [held])


func hover_text(what: Variant) -> String:
	return ("Swapping" if what in held else "Keep") if what is int else ""


func hint() -> String:
	return "[LMB]: hold a card   [Space]: deal / swap   [E]: walk away"


func rows() -> Array:
	var h: int = CasinoCatalog.poker_hand(cards) if cards.size() == 5 and phase != READY else -1
	var out: Array = []
	for i in range(8, -1, -1):
		out.append([CasinoCatalog.HANDS[i][0], CasinoCatalog.times(CasinoCatalog.HANDS[i][1]), i == h])
	return out


## Siedzi z pilotem w łapie.
func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	m.hips(Vector3(0, -0.24, 0.16))
	m.chest(Vector3(9.0, 0, 0))
	for i in 2:
		m.foot(i, Vector3(-0.06 if i == 0 else 0.06, 0.05, -0.30), 8.0, 0.0, 1.0)
	m.hand(1, Vector3(0.20, 0.74 + 0.01 * sin(t * 2.0), -0.36), 1.0, 0.0, 0.0)
	m.curl(1, 0.7)
	m.hand(0, Vector3(-0.42, 0.62, 0.02), 1.0, 0.0, 0.0)
	m.head(Vector3(-4.0, 3.0 * sin(t * 0.7), 0))


class Screen extends Control:
	const CARDS: Texture2D = preload("res://assets/textures/kasyno/karty.png")
	const FELT: Texture2D = preload("res://assets/textures/kasyno/poker_ekran.png")
	const FACE: Texture2D = preload("res://assets/textures/kasyno/moneta_kanapa.png")
	var game: PokerGame

	func _draw() -> void:
		var g: PokerGame = game
		draw_texture_rect(FELT, Rect2(0, 0, 960, 600), false)
		_word("COUCH POKER", Vector2(480, 74), 74, Color("ffd76a"))
		if g.cards.size() == 5 and (g.phase != PokerGame.READY or g.playing()):
			var win: int = CasinoCatalog.poker_hand(g.cards)
			_word("JACKS OR BETTER" if win < 0 else String(CasinoCatalog.HANDS[win][0]).to_upper(), Vector2(480, 148), 34, Color("bfe8d2") if win < 0 else Color("fff2b0"))
			for i in 5:
				_card(i)
			if g.phase == PokerGame.SHOW and g._t > 1.0:
				_plate(Rect2(230, 468, 500, 104), Color("7a1626") if g.won > 0 else Color("2a2030"))
				_word("WIN %d" % g.won if g.won > 0 else "NOPE", Vector2(480, 520), 70, Color("ffd76a") if g.won > 0 else Color("ff7a62"))
		else:
			draw_texture_rect(FACE, Rect2(340, 150, 280, 280), false)
			_word("INSERT CHIPS", Vector2(480, 500), 54, Color.WHITE)
		for y in range(0, 600, 4):               # linie kineskopu i ciemniejsze rogi
			draw_rect(Rect2(0, y, 960, 1.5), Color(0, 0, 0, 0.16))
		for i in 6:
			var box := StyleBoxFlat.new()
			box.draw_center = false
			box.set_border_width_all(14 + i * 9)
			box.border_color = Color(0, 0, 0, 0.09)
			box.set_corner_radius_all(60)
			draw_style_box(box, Rect2(0, 0, 960, 600))

	func _card(i: int) -> void:
		var r: Rect2 = PokerGame.card_rect(i)
		var on: bool = i in game.held
		var new_: bool = game.phase == PokerGame.HOLD or not on
		var k: float = clampf((game._t - 0.12 * i) / 0.30, 0.0, 1.0) if new_ else 1.0
		if on:
			r.position.y -= 14.0
		var flip: float = absf(cos(k * PI))
		var q := Rect2(r.get_center().x - r.size.x * 0.5 * flip, r.position.y, r.size.x * flip, r.size.y)
		var win: bool = game.phase == PokerGame.SHOW and game.won > 0 and game._t > 1.0
		var shade := StyleBoxFlat.new()
		shade.bg_color = Color(0, 0, 0, 0.0)
		shade.shadow_color = Color(0, 0, 0, 0.5)
		shade.shadow_size = 12
		shade.shadow_offset = Vector2(5, 9 + (8 if on else 0))
		draw_style_box(shade, q)
		draw_rect(q.grow(6.0), Color("ffd23f").lerp(Color.WHITE, 0.5 + 0.5 * sin(game._t * 9.0 + i)) if win else (Color("ffd23f") if on else Color("10101a")))
		var uv: Rect2 = CasinoCards.uv(game.cards[i] if k > 0.5 else -1)
		draw_texture_rect_region(CARDS, q, Rect2(uv.position * CARDS.get_size(), uv.size * CARDS.get_size()))
		if on and game.phase == PokerGame.HOLD:
			_word("HOLD", Vector2(r.get_center().x, r.end.y + 30), 36, Color("ffd23f"))

	## Tabliczka ze złotą obwódką pod wynikiem.
	func _plate(r: Rect2, color: Color) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(22)
		box.set_border_width_all(6)
		box.border_color = Color("f0be56")
		box.shadow_color = Color(0, 0, 0, 0.45)
		box.shadow_size = 10
		draw_style_box(box, r)

	func _word(text: String, at: Vector2, px: int, color: Color) -> void:
		var font: Font = MiniHud.font_of(900)
		var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var p := Vector2(at.x - w * 0.5, at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
		draw_string_outline(font, p, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 14, Color("0a1418"))
		draw_string(font, p, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
