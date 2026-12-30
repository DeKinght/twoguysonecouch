class_name Notebook
extends Control
## Notes ze zleceniem w lewym górnym rogu HUD-a. Tab go wysuwa / chowa.
##
## Wypisuje odręcznie rzeczy do przewiezienia (JobSession.item_states). Rzecz postawiona na
## swoim konturze zostaje przekreślona (kreska "rysuje się" długopisem), dowieziona do domu,
## ale jeszcze nie na miejscu - dostaje ptaszka, zniszczona - czerwoną kreskę.
## Takie same rzeczy są w jednej linijce ("Krzesło ×3", obok licznik postawionych).
## Gdy coś zostanie przekreślone przy schowanym notesie, notes sam wysuwa się na chwilę.
##
## Są dwa wyglądy (SKINS, wybór w ustawieniach): papierowy kołonotatnik (render z tools/ui/menu_render.py notes) i plastelinowy
## (assets/ui/notebook.png, wycięty z notebook_raw.jpg). Opcjonalne dźwięki w assets/audio/ui/:
## notebook_open, notebook_close, pen_strike (.ogg / .wav).

const FONT_PATH: String = "res://assets/ui/fonts/handwriting.ttf"
const SOUND_DIR: String = "res://assets/audio/ui/"

# --- Kartka (współrzędne 638 x 880) ---
const IMG_SIZE := Vector2(638, 880)
const ROWS_PER_STEP: Array[int] = [1, 2, 3]   ## tyle linijek mieści się w jednym odstępie, gdy rzeczy jest dużo
## texture, pad = ile obrazek wystaje poza kartkę (cień); header = linia bazowa nagłówka; first = pierwsza linia pod nim, step = odstęp linii,
## last = niżej już brzeg; left, right = pole tekstu; ruled = linie i margines rysuje kod (na plastelinie są na obrazku).
const SKINS: Array[Dictionary] = [
	{"texture": "res://assets/ui/menu/render/notes.webp", "pad": 30.0, "ruled": true, "header": 202.0, "first": 298.0, "step": 84.0, "last": 806.0,
		"left": 104.0, "right": 588.0, "fonts": [56, 43, 32], "header_size": 62},
	{"texture": "res://assets/ui/notebook.png", "pad": 0.0, "ruled": false, "header": 214.0, "first": 289.0, "step": 90.2, "last": 805.0,
		"left": 142.0, "right": 596.0, "fonts": [54, 42, 31], "header_size": 58},
]

# --- Ekran ---
const HEIGHT_RATIO: float = 0.368    ## wysokość notesu względem wysokości ekranu
const MARGIN := Vector2(26, 22)
const TILT_DEG: float = -2.5
const PEEK_SECONDS: float = 2.6
const STRIKE_SECONDS: float = 0.35
const REFRESH: float = 0.2

const INK := Color(0.12, 0.19, 0.46)
const INK_RED := Color(0.78, 0.16, 0.12)

var _skin: Dictionary = SKINS[0]
var _tex: Texture2D
var _font: Font
var _open: bool = false
var _peek: float = 0.0
var _slide: float = 0.0
var _tween: Tween
var _shown: bool = false
var _refresh: float = 0.0
var _scale: float = 1.0
var _viewport_size := Vector2.ZERO
## Linijki: {name, total, delivered, placed, destroyed, struck, red, progress}
var _rows: Array[Dictionary] = []
var _sound: AudioStreamPlayer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Settings.changed.connect(_dress)
	_dress()
	_font = _make_font()
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = -6.0
	add_child(_sound)
	visible = false
	_layout()


func _dress() -> void:
	_skin = SKINS[Settings.notebook_skin]
	_tex = UITheme.load_texture(_skin["texture"])
	queue_redraw()


func _make_font() -> Font:
	if not ResourceLoader.exists(FONT_PATH):
		return ThemeDB.fallback_font
	var v := FontVariation.new()
	v.base_font = load(FONT_PATH) as Font
	var ts: TextServer = TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("weight"): 600}
	return v


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("notes") and not event.is_echo() and _session() != null:
		_open = not _open
		_peek = 0.0
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var session: JobSession = _session()
	if session == null:
		_open = false
		_peek = 0.0
		_rows.clear()
	else:
		_refresh -= delta
		if _refresh <= 0.0:
			_refresh = REFRESH
			_update_rows(session.item_states())
	_peek = maxf(0.0, _peek - delta)
	_set_shown(session != null and (_open or _peek > 0.0))

	if get_viewport_rect().size != _viewport_size:
		_layout()
	position.x = lerpf(_hidden_x(), MARGIN.x, _slide)
	visible = _slide > 0.001

	var animating: bool = false
	for row in _rows:
		var target: float = 1.0 if row["struck"] else 0.0
		if row["progress"] != target:
			row["progress"] = move_toward(row["progress"], target, delta / STRIKE_SECONDS)
			animating = true
	if visible and (animating or _refresh == REFRESH):
		queue_redraw()


func is_open() -> bool:
	return _open


## Dolna krawędź kartki na ekranie; schowany notes nie zajmuje nic.
func bottom() -> float:
	return (position.y + size.y) * _slide if visible else 0.0


## Prawa krawędź wysuniętej kartki.
func right() -> float:
	return MARGIN.x + size.x


func _session() -> JobSession:
	return get_tree().get_first_node_in_group("job") as JobSession


# --- Stan ----------------------------------------------------------------------------------

## Grupuje rzeczy po nazwie (kolejność pierwszego wystąpienia) i zapamiętuje postęp kresek.
func _update_rows(states: Array[Dictionary]) -> void:
	var groups: Dictionary = {}
	var order: Array[String] = []
	for s in states:
		var n: String = s["name"]
		if not groups.has(n):
			groups[n] = {"total": 0, "delivered": 0, "placed": 0, "destroyed": 0}
			order.append(n)
		var g: Dictionary = groups[n]
		g["total"] += 1
		if s["destroyed"]:
			g["destroyed"] += 1
		elif s["placed"]:
			g["placed"] += 1
		elif s["delivered"]:
			g["delivered"] += 1  # dowiezione, ale nie na miejscu

	var old: Dictionary = {}
	for row in _rows:
		old[row["name"]] = row
	var rows: Array[Dictionary] = []
	var newly_struck: bool = false
	for n in order:
		var g: Dictionary = groups[n]
		var left: int = g["total"] - g["destroyed"]
		var struck: bool = g["placed"] == left
		var row: Dictionary = {
			"name": n, "total": g["total"], "delivered": g["delivered"], "placed": g["placed"],
			"destroyed": g["destroyed"], "struck": struck, "red": left == 0,
			"progress": 0.0,
		}
		if old.has(n):
			row["progress"] = old[n]["progress"]
			if struck and not old[n]["struck"]:
				newly_struck = true
		else:
			row["progress"] = 1.0 if struck else 0.0  # pierwsze wczytanie - bez animacji
		rows.append(row)
	_rows = rows
	if newly_struck:
		_play("pen_strike")
		if not _open:
			_peek = PEEK_SECONDS


func _set_shown(shown: bool) -> void:
	if shown == _shown:
		return
	_shown = shown
	_play("notebook_open" if shown else "notebook_close")
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if shown:
		_tween.tween_property(self, "_slide", 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(self, "_slide", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func _play(sound: String) -> void:
	for ext: String in [".ogg", ".wav", ".mp3"]:
		var path: String = SOUND_DIR + sound + ext
		if ResourceLoader.exists(path):
			_sound.stream = load(path)
			_sound.play()
			return


# --- Układ -------------------------------------------------------------------------------

func _layout() -> void:
	_viewport_size = get_viewport_rect().size
	_scale = _viewport_size.y * HEIGHT_RATIO / IMG_SIZE.y
	size = IMG_SIZE * _scale
	pivot_offset = size * 0.5
	rotation = deg_to_rad(TILT_DEG)
	position.y = MARGIN.y
	queue_redraw()


func _hidden_x() -> float:
	return -size.x - 60.0


# --- Rysowanie ---------------------------------------------------------------------------

func _draw() -> void:
	var s: float = _scale
	var pad: float = _skin["pad"] * s
	if pad == 0.0:                                       # plastelinowy nie ma własnego cienia
		draw_texture_rect(_tex, Rect2(Vector2(7, 11) * s, size), false, Color(0, 0, 0, 0.35))
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, size).grow(pad), false)

	var k: int = 0
	while k < ROWS_PER_STEP.size() - 1 and _rows.size() > _capacity(ROWS_PER_STEP[k]):
		k += 1
	var step: float = _skin["step"] / ROWS_PER_STEP[k]
	var count: int = _capacity(ROWS_PER_STEP[k])
	var font_size: int = _skin["fonts"][k]
	if _skin["ruled"]:
		if k == ROWS_PER_STEP.size() - 1 and _rows.size() < count:  # najdłuższe listy: linijki na całą kartkę, a nie drobny druk u góry
			count = _rows.size()
			var wide: float = (_skin["last"] - _skin["first"]) / (count - 1)
			font_size = mini(roundi(font_size * wide / step), _skin["fonts"][k - 1])
			step = wide
		_draw_ruling(step, count)

	# Nagłówek, podkreślony.
	var header: String = "To move:"
	var hs: int = roundi(_skin["header_size"] * s)
	var hw: float = _font.get_string_size(Lang.t(header), HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	var hpos := Vector2(_skin["left"] * s, _skin["header"] * s)
	draw_string(_font, hpos, Lang.t(header), HORIZONTAL_ALIGNMENT_LEFT, -1, hs, INK)
	_draw_pen_line(hpos + Vector2(-4 * s, 9 * s), hw + 10 * s, 1.0, INK, 2.6 * s, 7)

	for i in mini(_rows.size(), count):
		_draw_row(_rows[i], i, _skin["first"] + step * i - 6.0, font_size)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Druk na papierze: niebieskie linie zgodne z wierszami, czerwony margines i stopka. Przy odwiniętym rogu linie są krótsze.
func _draw_ruling(step: float, count: int) -> void:
	var s: float = _scale
	for i in count:
		var y: float = _skin["first"] + step * i
		var to: float = 610.0 - maxf(0.0, y - 744.0) * 1.05
		draw_line(Vector2(26.0, y) * s, Vector2(to, y) * s, Color(0.32, 0.50, 0.74, 0.34), maxf(1.0, 1.7 * s), true)
	var x: float = _skin["left"] - 18.0
	for dx: float in [0.0, 5.0]:
		draw_line(Vector2(x - dx, 142.0) * s, Vector2(x - dx, 852.0) * s, Color(0.84, 0.30, 0.26, 0.38), maxf(1.0, 1.5 * s), true)
	draw_string(UITheme.print_font(), Vector2(_skin["left"], 842.0) * s, Lang.t("WE COUNT EVERYTHING. TWICE."), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(21.0 * s), Color(0.45, 0.35, 0.24, 0.62))


func _capacity(per_step: int) -> int:
	return floori((_skin["last"] - _skin["first"]) / (_skin["step"] / per_step)) + 1


func _draw_row(row: Dictionary, index: int, baseline: float, base_size: int) -> void:
	var s: float = _scale
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(row["name"]) + str(index))
	var jitter := Vector2(rng.randf_range(-5.0, 7.0), rng.randf_range(-2.0, 2.0))
	var tilt: float = deg_to_rad(rng.randf_range(-1.3, 1.3))

	var text: String = row["name"]
	if row["total"] > 1:
		text += " ×%d" % row["total"]
	var right_note: String = ""
	if not row["struck"] and row["total"] > 1 and row["placed"] > 0:
		right_note = "%d/%d" % [row["placed"], row["total"]]

	# Za długa nazwa - mniejsza czcionka (zostaw miejsce na ptaszka / licznik).
	var avail: float = (_skin["right"] - _skin["left"] - 60.0) * s
	var fs: int = roundi(base_size * s)
	var tw: float = _font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw > avail:
		fs = maxi(8, floori(fs * avail / tw))
		tw = _font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

	var origin := Vector2(_skin["left"] + jitter.x, baseline + jitter.y) * s
	draw_set_transform(origin, tilt)
	var color: Color = INK
	if row["red"]:
		color = Color(INK, 0.55)
	draw_string(_font, Vector2.ZERO, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	var p: float = row["progress"]
	if p > 0.0:
		_draw_pen_line(Vector2(-6.0 * s, -fs * 0.3), tw + 12.0 * s, p,
				INK_RED if row["red"] else INK, maxf(1.5, 3.2 * s), rng.randi())

	# Prawa strona: ptaszek (wszystko dowiezione, nie na miejscu) albo licznik postawionych.
	draw_set_transform(Vector2(_skin["right"] * s, origin.y), tilt * 0.5)
	if not row["struck"]:
		var left: int = row["total"] - row["destroyed"]
		if right_note != "":
			var ns: int = roundi(fs * 0.8)
			var nw: float = _font.get_string_size(Lang.t(right_note), HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
			draw_string(_font, Vector2(-nw, 0), Lang.t(right_note), HORIZONTAL_ALIGNMENT_LEFT, -1, ns, INK)
		elif left > 0 and row["delivered"] + row["placed"] == left:
			_draw_tick(Vector2(-fs * 0.75, -fs * 0.15), fs * 0.6, maxf(1.5, 3.4 * s))


## Odręczna kreska długopisem: lekko falująca, rysuje się od lewej (progress 0..1).
func _draw_pen_line(from: Vector2, length: float, progress: float, color: Color, width: float, line_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var rise: float = rng.randf_range(-0.035, 0.02) * length  # kreska trochę ukośna
	var segments: int = 10
	var pts := PackedVector2Array()
	var wobble: float = width * 0.45
	for i in segments + 1:
		var t: float = float(i) / segments
		if t > progress:
			t = progress
		pts.append(from + Vector2(length * t, rise * t + rng.randf_range(-wobble, wobble)))
		if t >= progress:
			break
	if pts.size() >= 2:
		draw_polyline(pts, color, width, true)


func _draw_tick(at: Vector2, h: float, width: float) -> void:
	var pts := PackedVector2Array([at + Vector2(0, h * 0.45), at + Vector2(h * 0.35, h * 0.8),
			at + Vector2(h * 0.95, -h * 0.1)])
	draw_polyline(pts, INK, width, true)
