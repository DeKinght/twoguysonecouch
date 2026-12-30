class_name ArcadeGame
extends MiniGame
## Automat „Couch Tower” w garażu: kanapa jeździ nad wieżą, spuszczasz ją na dół, a co wystaje, to odpada.
## Idealnie równo nic nie traci, a cztery takie z rzędu dokładają kawałek kanapy. Rekord = piętra.
##
## Grający rozsyła tylko miejsce zrzutu (_rpc_drop) i każdy liczy to samo u siebie, więc kibice widzą całą grę na ekranie.
## Ekran to SubViewport rysowany tylko wtedy, gdy ktoś gra; bez gracza wisi na nim jeden obrazek z rekordem.

const SCREEN := Vector2(240, 304)
const LOW := Vector3(0, 1.035, 0.165)          ## dół i góra szyby (tools/furniture/minigry.py EKRAN)
const HIGH := Vector3(0, 1.485, 0.035)
const BLOCK: float = 22.0
const WIDE: float = 104.0
const PERFECT: float = 3.0
## Bok szafy: (wysokość, głębokość) - jak BOK w tools/furniture/minigry.py.
const EDGE: Array[Vector2] = [Vector2(0, .30), Vector2(.10, .33), Vector2(.70, .33), Vector2(.80, .42), Vector2(.86, .43), Vector2(.90, .40), Vector2(.955, .24), Vector2(1.02, .20), Vector2(1.50, .06),
		Vector2(1.54, .10), Vector2(1.58, .30), Vector2(1.82, .33), Vector2(1.86, .28)]
enum { TITLE, RUN, OVER }

var phase: int = TITLE
var tower: Array = []                          ## [środek x, szerokość]
var wide: float = WIDE                         ## szerokość jadącej kanapy
var combo: int = 0
var falling: Array = []                        ## odpadłe kawałki [x, y, szerokość, prędkość y, kolor]
var spawn_t: float = 0.0                       ## od pojawienia się jadącej kanapy
var over_t: float = 0.0
var fresh_record: bool = false
var shake_t: float = 9.0
var press_t: float = 9.0

var _view: SubViewport
var _face: Screen


func _ready() -> void:
	super()
	model("automat")
	MiniSeat.make(self, Vector3(0, 0.93, 0.0), Vector3(0.69, 1.86, 0.68), -1, true)
	sheet("automat_szyld", Vector2(0.618, 0.193), Transform3D(Basis(Vector3.RIGHT, -0.124), Vector3(0, 1.705, 0.3125)), 0.55)
	for s: float in [-1.0, 1.0]:
		_side(s)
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
	q.size = Vector2(0.366, LOW.distance_to(HIGH) - 0.004)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _view.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	q.material = m
	glass.mesh = q
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.transform = _glass().translated_local(Vector3(0, 0, 0.003))
	add_child(glass)
	Company.changed.connect(_poster)


## Szyba: środek, +Z w stronę gracza, +Y wzdłuż ekranu.
func _glass() -> Transform3D:
	var y: Vector3 = (HIGH - LOW).normalized()
	return Transform3D(Basis(Vector3.RIGHT, y, Vector3.RIGHT.cross(y)), (LOW + HIGH) * 0.5)


## Malowany bok szafy: obrazek przycięty do jej kształtu.
func _side(s: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x: float = s * 0.3362
	for i in EDGE.size() - 1:
		var a: Vector2 = EDGE[i]
		var b: Vector2 = EDGE[i + 1]
		var quad: Array[Vector3] = [Vector3(x, a.x, -0.338), Vector3(x, a.x, a.y - 0.006), Vector3(x, b.x, b.y - 0.006), Vector3(x, b.x, -0.338)]
		for k: int in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
			var p: Vector3 = quad[k]
			st.set_normal(Vector3(s, 0, 0))
			var u: float = (p.z + 0.34) / 0.77
			st.set_uv(Vector2(u if s < 0.0 else 1.0 - u, 1.0 - p.y / 1.86))
			st.add_vertex(p)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/minigry/automat_bok.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.7
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func seat_text(_seat: int) -> String:
	return "%s is playing" % who(0) if playing() else "Play Couch Tower"


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.80))


func view(_seat: int) -> Transform3D:
	return _glass().translated_local(Vector3(0, 0.0, 0.86))


func view_fov(_seat: int) -> float:
	return 40.0


func shows_me() -> bool:
	return false   # głowa zasłoniłaby ekran


func hint() -> String:
	if phase == RUN:
		return "[Space] / [LMB]: drop the couch   [E]: quit"
	return "[Space] / [LMB]: play   [E]: quit"


func state() -> Array:
	return [phase, tower, wide, combo]


func set_state(s: Array) -> void:
	phase = s[0]
	tower = s[1]
	wide = s[2]
	combo = s[3]


func joined(_seat: int, _p: Player) -> void:
	phase = TITLE
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sound("auto_start", LOW, -8.0)


func left(_seat: int) -> void:
	phase = TITLE
	_poster()


## Obrazek na wyłączonym automacie.
func _poster() -> void:
	if not playing():
		_face.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


# --- Gra ----------------------------------------------------------------------------------------------------------

func key(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	var k := event as InputEventKey
	var hit: bool = click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed \
			or k != null and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE
	if not hit:
		return false
	if phase == RUN:
		tell(&"_rpc_drop", [slide()])
	elif phase == TITLE or over_t > 0.7:
		tell(&"_rpc_start", [])
	return true


func floors() -> int:
	return maxi(tower.size() - 1, 0)


## Gdzie jest teraz jadąca kanapa.
func slide() -> float:
	var speed: float = minf(95.0 + 6.5 * floors(), 270.0)
	var span: float = SCREEN.x - 50.0
	var way: float = fmod(spawn_t * speed + (0.0 if tower.size() % 2 == 0 else span), span * 2.0)
	return SCREEN.x * 0.5 - span * 0.5 + (way if way < span else span * 2.0 - way)


@rpc("any_peer", "call_local", "reliable")
func _rpc_start() -> void:
	if sender_seat() < 0:
		return
	tower = [[SCREEN.x * 0.5, WIDE]]
	wide = WIDE
	combo = 0
	falling.clear()
	spawn_t = 0.0
	phase = RUN
	fresh_record = false
	press_t = 0.0
	sound("auto_start", LOW, -4.0)


@rpc("any_peer", "call_local", "reliable")
func _rpc_drop(x: float) -> void:
	if sender_seat() < 0 or phase != RUN or not is_finite(x):
		return
	press_t = 0.0
	var under: Array = tower[-1]
	var off: float = x - float(under[0])
	var y: float = tower.size() * BLOCK
	if absf(off) <= PERFECT:
		combo += 1
		if combo >= 4:
			wide = minf(wide + 7.0, WIDE)
		tower.append([under[0], wide])
		sound("auto_idealnie", LOW, -4.0, minf(1.0 + 0.06 * combo, 1.6))
	elif absf(off) < float(under[1]) * 0.5 + wide * 0.5:
		combo = 0
		var a: float = maxf(x - wide * 0.5, float(under[0]) - float(under[1]) * 0.5)
		var b: float = minf(x + wide * 0.5, float(under[0]) + float(under[1]) * 0.5)
		var cut: float = wide - (b - a)
		falling.append([b + cut * 0.5 if off > 0.0 else a - cut * 0.5, y, cut, 0.0, tower.size()])
		wide = b - a
		tower.append([(a + b) * 0.5, wide])
		sound("auto_klocek", LOW, -4.0, randf_range(0.96, 1.04))
	else:
		falling.append([x, y, wide, 0.0, tower.size()])
		phase = OVER
		over_t = 0.0
		shake_t = 0.0
		sound("auto_koniec", LOW, -3.0)
		if multiplayer.is_server() and Company.server_record("automat", who(0), floors()):
			tell(&"_rpc_record", [])
		return
	spawn_t = 0.0


@rpc("authority", "call_local", "reliable")
func _rpc_record() -> void:
	fresh_record = true
	sound("auto_rekord", LOW, -3.0)
	cheer(Vector3(0, 1.95, 0.25))


func frame(delta: float) -> void:
	spawn_t += delta
	over_t += delta
	shake_t += delta
	press_t += delta
	for f: Array in falling.duplicate():
		f[3] += 700.0 * delta
		f[1] -= f[3] * delta
		if f[1] < -400.0:
			falling.erase(f)
	_face.queue_redraw()


func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	var tap: float = exp(-press_t * 14.0)
	var rage: float = exp(-shake_t * 1.6) if phase == OVER else 0.0
	m.hand(0, Vector3(-0.15 + 0.012 * sin(t * 3.1), 0.85, -0.42), 1.0, 0.0, 0.0)
	m.curl(0, 0.75)
	m.hand(1, Vector3(0.12, 0.86 - 0.02 * tap + 0.05 * rage * absf(sin(t * 16.0)), -0.40), 1.0, 0.0, 0.0)
	m.curl(1, 0.3 + 0.6 * rage)
	m.chest(Vector3(-7.0, 3.0 * sin(t * 0.9), 4.0 * sin(t * 21.0) * rage))
	m.head(Vector3(5.0 - 9.0 * rage, 0, 3.0 * sin(t * 1.1) + 8.0 * sin(t * 19.0) * rage))
	m.hips(Vector3(0.012 * sin(t * 1.7), -0.01, -0.03))


# --- Ekran --------------------------------------------------------------------------------------------------------

class Screen extends Control:
	const COLORS: Array[Color] = [Color("d64a3a"), Color("3e8e8a"), Color("f0b43c"), Color("6862aa"), Color("e8763c"), Color("5c9654"), Color("de7096")]
	var game: ArcadeGame
	var _lift: float = 0.0

	func _draw() -> void:
		var g: ArcadeGame = game
		var tall: float = g.tower.size() * BLOCK
		_lift = lerpf(_lift, maxf(tall - 130.0, 0.0), 0.1) if g.phase != ArcadeGame.TITLE else 0.0
		var night: float = clampf(_lift / 700.0, 0.0, 1.0)
		for i in 8:   # niebo, im wyżej, tym ciemniej
			var c: Color = Color("f6a468").lerp(Color("5a4a9c"), 1.0 - i / 7.0).lerp(Color("141030"), night)
			draw_rect(Rect2(0, i * 38, 240, 38), c)
		for i in 26:
			var p := Vector2(fposmod(i * 71.0, 240.0), fposmod(i * 47.0 + _lift * 0.3, 304.0))
			draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 0.95, 0.8, 0.25 + 0.65 * night))
		var ground: float = 274.0 + _lift
		if ground < 304.0:
			draw_rect(Rect2(0, ground, 240, 40), Color("3b3050"))
			draw_rect(Rect2(0, ground, 240, 4), Color("5d4c78"))
		if g.phase == ArcadeGame.TITLE:
			_title(ground)
			return
		for i in g.tower.size():
			_sofa(float(g.tower[i][0]), ground - i * BLOCK, float(g.tower[i][1]), i)
		for f: Array in g.falling:
			_sofa(f[0], ground - f[1], f[2], f[4])
		if g.phase == ArcadeGame.RUN:
			_sofa(g.slide(), ground - g.tower.size() * BLOCK - 26.0, g.wide, g.tower.size())
			if g.combo >= 2 and g.spawn_t < 0.6:
				_word("PERFECT x%d" % g.combo, Vector2(120, 80), 20, Color("ffd23f"))
		_word(str(g.floors()), Vector2(120, 40), 48, Color.WHITE)
		if g.phase == ArcadeGame.OVER:
			draw_rect(Rect2(0, 104, 240, 104), Color(0.07, 0.05, 0.14, 0.86))
			_word("GAME OVER", Vector2(120, 128), 30, Color("ff5b4d"))
			_word("NEW RECORD!" if g.fresh_record else "%d FLOORS" % g.floors(), Vector2(120, 160), 20, Color("ffd23f"))
			if fmod(g.over_t, 0.9) < 0.6:
				_word("PRESS SPACE", Vector2(120, 188), 16, Color.WHITE)

	func _title(ground: float) -> void:
		for i in 5:
			_sofa(120.0 + 14.0 * sin(i * 1.9), ground - i * BLOCK, 92.0 - i * 8.0, i)
		_word("COUCH", Vector2(120, 44), 46, Color("ffd23f"))
		_word("TOWER", Vector2(120, 86), 46, Color("ff8a4a"))
		var r: Dictionary = Company.records.get("automat", {})
		_word("BEST: %s %d" % [String(r["name"]).left(10), int(r["score"])] if not r.is_empty() else "NO RECORD YET", Vector2(120, 122), 16, Color.WHITE)
		if game.playing() and fmod(game.spawn_t, 1.0) < 0.65:
			_word("PRESS SPACE", Vector2(120, 146), 18, Color("8fe8ff"))

	func _word(text: String, at: Vector2, px: int, color: Color) -> void:
		var font: Font = MiniHud.font_of(900)
		var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var p := Vector2(at.x - w * 0.5, at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
		draw_string_outline(font, p, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color("1d1a24"))
		draw_string(font, p, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

	## Kanapa: środek podstawy, szerokość dowolna (poręcze zawsze takie same).
	func _sofa(x: float, y: float, w: float, n: int) -> void:
		if y < -40.0 or y > 350.0 or w < 1.0:
			return
		var c: Color = COLORS[n % COLORS.size()]
		var ink := Color("1d1a24")
		var arm: float = minf(9.0, w * 0.3)
		var a: float = x - w * 0.5
		var h: float = BLOCK - 1.0
		draw_rect(Rect2(a, y - h, w, h), ink)
		draw_rect(Rect2(a + 2, y - h + 2, w - 4, h - 5), c.darkened(0.25))
		var seats: int = 2 if w > 44.0 else 1
		var iw: float = (w - arm * 2.0) / seats
		for i in seats:
			draw_rect(Rect2(a + arm + i * iw + 1, y - h + 3, iw - 2, 8), c)
			draw_rect(Rect2(a + arm + i * iw + 1, y - 9, iw - 2, 5), c.lightened(0.25))
		for s in 2:
			var ax: float = a if s == 0 else x + w * 0.5 - arm
			draw_rect(Rect2(ax, y - 16, arm, 16), ink)
			draw_rect(Rect2(ax + 2, y - 14, arm - 4, 11), c.lightened(0.08))
