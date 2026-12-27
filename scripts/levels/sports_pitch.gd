class_name SportsPitch
extends Node3D
## Boisko między blokami (CitySquares): nawierzchnia z liniami, bramki z siatką, kosze na słupach, trybuny, ławki
## rezerwowych, tablica wyników i dwie piłki, które można kopać i rzucać (KickBall). x = wzdłuż boiska, środek w (0, 0, 0).
## Modele (tools/decor/sport.py) rysują się razem z resztą miasta, tu są zderzenia, gole i punkty.
##
## SIEĆ: gole i kosze rozstrzyga host (on liczy piłkę), wynik i świętowanie idą do wszystkich.

const GOAL_W: float = 1.50            ## pół światła bramki
const GOAL_H: float = 2.0
const POST: float = 0.08
const NET_BACK: float = 1.06
const HOOP_Y: float = 2.75            ## tools/decor/sport.py: RIM_Y, RIM_R, REACH
const HOOP_R: float = 0.30
const HOOP_REACH: float = 2.15
const HOOP_POLE: float = 1.38         ## słup kosza tyle za linią bramkową (za siatką)
const CATCH_BACK: float = 1.78        ## piłkochwyt za linią bramkową
const CATCH := Vector2(9.6, 3.6)
const TOP: float = 0.03               ## grubość nawierzchni nad trawnikiem
const THREE: float = 6.0              ## [m] stąd rzut za trzy
const MATCH: int = 10                 ## do tylu goli
const AWAY: float = 40.0              ## piłka dalej od środka niż tyle wraca
const LOST_AFTER: float = 50.0        ## ...a poza boiskiem po tylu sekundach bez ruchu

const STAND: Array = [0.72, 0.36, 0.24, 3, 2.45]   ## tools/decor/sport.py: ROW_D, ROW_H, ROW_Y, ROWS, HALF

var gen: WorldGenerator
var field := Vector2(24, 14)
var room := Vector2(32, 23)           ## cały plac [m]
var balls: Array[KickBall] = []
var hoops: Array[HoopRim] = []
var score: Array[int] = [0, 0]        ## [gole strzelone do bramki po stronie +x, po stronie -x]
var _digits: Array[Label3D] = []
var _hard: StaticBody3D
var _soft: StaticBody3D
var _steps: StaticBody3D
var _prev: Dictionary = {}
var _basket_at: Dictionary = {}
var _reset: Dictionary = {}           ## piłka -> za ile wraca na środek
var _idle: Dictionary = {}
var _tick: float = 0.0


func setup(generator: WorldGenerator, plot: Vector2) -> void:
	gen = generator
	room = plot
	field = Vector2(minf(plot.x - 4.0, 24.0), minf(plot.y - 5.0, 14.0))


## Modele stojące na boisku: [nazwa, x, z, obrót] - stawia je CitySquares razem z resztą dekoracji.
func models() -> Array:
	var gx: float = field.x * 0.5
	var side: float = field.y * 0.5 + 1.05
	var out: Array = []
	for sx: float in [-1.0, 1.0]:
		var yaw: float = -sx * PI * 0.5            # przodem do środka
		out.append(["bramka", sx * (gx - POST * 0.5), 0.0, yaw])
		out.append(["kosz_boisko", sx * (gx + HOOP_POLE), 0.0, yaw])
		out.append(["pilkochwyt", sx * (gx + CATCH_BACK), 0.0, yaw + PI])
		out.append(["trybuna", sx * 3.1, side, PI])
		out.append(["rezerwowi", sx * 4.3, -side - 0.55, 0.0])
	out.append(["tablica_boisko", 0.0, -side - 0.6, 0.0])
	return out


func _ready() -> void:
	_surface()
	_hard = _body("Slupki", 0.3, false)
	_soft = _body("Siatki", 1.0, true)
	_steps = _body("Schodki", 0.0, false)
	_steps.add_to_group(Player.STAIRS_GROUP)
	var gx: float = field.x * 0.5
	for sx: float in [-1.0, 1.0]:
		_goal(sx, gx)
		_hoop(sx, gx)
		_box(_soft, Vector3(sx * (gx + CATCH_BACK), CATCH.y * 0.5, 0), Vector3(0.10, CATCH.y, CATCH.x))
		_stand(sx * 3.1, field.y * 0.5 + 1.05)
		_dugout(sx * 4.3, -(field.y * 0.5 + 1.6))
	_board()
	_ball("Noga", KickBall.FOOTBALL, "Piłka nożna", 0.14, 0.75, Vector3(0, 0, 0))
	_ball("Kosz", KickBall.BASKETBALL, "Piłka do kosza", 0.155, 0.9, Vector3(-gx + 2.6, 0, 1.3))
	if multiplayer.is_server():
		Net.peer_ready.connect(_send_score)


# --- Budowa ----------------------------------------------------------------------------------------------------------

func _surface() -> void:
	var slab := Vector3(field.x + 1.6, TOP + 0.05, field.y + 1.6)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = slab
	mi.mesh = box
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/court.gdshader")
	mat.set_shader_parameter("field", field)
	mat.set_shader_parameter("goal_z", GOAL_W)
	mat.set_shader_parameter("hoop", Vector2(field.x * 0.5 + HOOP_POLE - HOOP_REACH, THREE))
	mat.set_shader_parameter("noise_map", CityGrass.NOISE)
	mi.material_override = mat
	mi.position.y = TOP - slab.y * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_box(_body("Plyta", 0.0, false), mi.position, slab)


func _body(id: String, bounce: float, absorbent: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = id
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.bounce = bounce
	b.physics_material_override.absorbent = absorbent    # siatka gasi piłkę, zamiast ją odbijać
	add_child(b)
	return b


func _box(body: StaticBody3D, at: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = Transform3D(turn, at)
	body.add_child(cs)


func _goal(sx: float, gx: float) -> void:
	var line: float = gx - POST * 0.5
	var bar: float = GOAL_H + POST * 0.5
	for sz: float in [-1.0, 1.0]:
		_box(_hard, Vector3(sx * line, GOAL_H * 0.5, sz * (GOAL_W + POST * 0.5)), Vector3(POST, GOAL_H, POST))
		_box(_soft, Vector3(sx * (line + 0.45), GOAL_H * 0.5, sz * (GOAL_W + 0.04)), Vector3(0.82, GOAL_H, 0.06))
	_box(_hard, Vector3(sx * line, bar, 0), Vector3(POST, POST, GOAL_W * 2.0 + POST * 2.0))
	_box(_soft, Vector3(sx * (line + 0.36), bar - 0.01, 0), Vector3(0.64, 0.06, GOAL_W * 2.0))
	var a := Vector2(0.80, GOAL_H - 0.12)                # skośny tył siatki: od górnego pałąka do ziemi
	var b := Vector2(NET_BACK, 0.0)
	var mid: Vector2 = (a + b) * 0.5
	_box(_soft, Vector3(sx * (line + mid.x + 0.04), mid.y, 0), Vector3(0.08, a.distance_to(b), GOAL_W * 2.0 + 0.1),
			Basis(Vector3.BACK, sx * atan2(b.x - a.x, a.y)))


func _hoop(sx: float, gx: float) -> void:
	var at := Vector3(sx * (gx + HOOP_POLE - HOOP_REACH), HOOP_Y, 0)
	var rim := HoopRim.new(HOOP_R, 0.018, Vector3(sx, 0, 0))
	rim.name = "Obrecz" + ("P" if sx > 0.0 else "L")
	rim.position = at
	add_child(rim)
	hoops.append(rim)
	_box(_hard, at + Vector3(sx * (HOOP_R + 0.15), 0.35, 0), Vector3(0.06, 1.08, 1.70))
	_box(_hard, at + Vector3(sx * (HOOP_R + 0.85), 0.24, 0), Vector3(1.4, 0.16, 0.14))     # wysięgnik


## Trybuna, po której da się wejść: schodki środkiem (pochylnia po ich noskach), podesty i rzędy krzesełek.
func _stand(x: float, z: float) -> void:
	var deep: float = STAND[0]
	var up: float = STAND[1]
	var half: float = STAND[4]
	for k: int in int(STAND[3]):
		var y: float = float(STAND[2]) + k * up
		_box(_hard, Vector3(x, y * 0.5, z + (k + 0.5) * deep), Vector3(half * 2.0, y, deep))
		for s: float in [-1.0, 1.0]:                     # krzesełka
			_box(_hard, Vector3(x + s * (0.45 + (half - 0.45) * 0.5), y + 0.18, z + k * deep + 0.47), Vector3(half - 0.47, 0.36, 0.36))
	_box(_hard, Vector3(x, float(STAND[2]) + 2.0 * up + 0.5, z + 3.0 * deep - 0.02), Vector3(half * 2.0, 1.0, 0.06))
	var foot := Vector2(-float(STAND[2]) * deep / up, 0.0)                   # (z, y): początek i koniec pochylni
	var top := Vector2(2.0 * deep, float(STAND[2]) + 2.0 * up)
	var tilt: float = (top - foot).angle()
	var mid: Vector2 = (foot + top) * 0.5 - Vector2(-sin(tilt), cos(tilt)) * 0.05
	_box(_steps, Vector3(x, mid.y, z + mid.x), Vector3(0.78, 0.10, foot.distance_to(top)), Basis(Vector3.RIGHT, -tilt))


## Ławka rezerwowych: tył, boki, daszek i siedzenia (da się pod nią wejść).
func _dugout(x: float, z: float) -> void:
	_box(_hard, Vector3(x, 0.9, z - 0.54), Vector3(3.0, 1.8, 0.08))
	_box(_hard, Vector3(x, 1.93, z - 0.05), Vector3(3.0, 0.08, 1.0))
	_box(_hard, Vector3(x, 0.18, z - 0.16), Vector3(2.66, 0.36, 0.36))
	for sx: float in [-1.0, 1.0]:
		_box(_hard, Vector3(x + sx * 1.45, 0.9, z - 0.14), Vector3(0.07, 1.7, 0.70))


func _board() -> void:
	var z: float = -(field.y * 0.5 + 1.05) - 0.6
	_box(_hard, Vector3(0, 1.55 + 0.525, z + 0.01), Vector3(2.4, 1.12, 0.12))
	for sx: float in [-1.0, 1.0]:
		_box(_hard, Vector3(sx * 0.85, 0.8, z - 0.06), Vector3(0.12, 1.6, 0.12))
	for i in 2:
		var x: float = -0.595 if i == 0 else 0.595
		_digits.append(_text("0", Vector3(x, 1.55 + 0.43, z + 0.06), 150, 0.0034, UITheme.HUD_YELLOW))
		_text(["HOME", "AWAY"][i], Vector3(x, 1.55 + 0.86, z + 0.06), 60, 0.0026, Color(0.95, 0.95, 0.92))
	_text(":", Vector3(0, 1.55 + 0.45, z + 0.06), 110, 0.0034, UITheme.HUD_YELLOW)


func _text(what: String, at: Vector3, px: int, scale_: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = what
	l.font = UITheme.hud_font(900)
	l.font_size = px
	l.pixel_size = scale_
	l.modulate = color
	l.outline_size = 0
	l.position = at
	l.visibility_range_end = 90.0
	add_child(l)
	return l


func _ball(id: String, model_path: String, title: String, r: float, kg: float, at: Vector3) -> void:
	var b := KickBall.new()
	b.name = id
	b.ball_model = model_path
	b.item_name = title
	b.radius = r
	b.mass = kg
	b.position = at + Vector3(0, TOP + r + 0.005, 0)
	add_child(b)
	balls.append(b)


# --- Gra (host) --------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_tick -= delta
	var slow: bool = _tick <= 0.0
	if slow:
		_tick = 1.0
	for b: KickBall in balls:
		var at: Vector3 = to_local(b.global_position)
		var was: Vector3 = _prev.get(b, at)
		_prev[b] = at
		if _reset.has(b):
			_reset[b] = float(_reset[b]) - delta
			if float(_reset[b]) <= 0.0:
				_reset.erase(b)
				if b.holder_count == 0:
					b.server_home(to_global(Vector3(0, 1.1, 0)) if b == balls[0] else Vector3.INF)
				_prev.erase(b)
			continue
		if slow:
			_find_lost(b, at)
		if b.holder_count > 0 or b.sleeping:
			continue
		_watch_goal(b, was, at)
		_watch_hoop(b)


## Cała piłka za linią, między słupkami i pod poprzeczką.
func _watch_goal(b: KickBall, was: Vector3, at: Vector3) -> void:
	var line: float = field.x * 0.5 + b.radius * 0.6
	if absf(at.x) < line or absf(was.x) >= line or absf(was.x) < line - 1.2:
		return
	if signf(at.x) != signf(was.x) or absf(at.z) > GOAL_W or at.y > GOAL_H:
		return
	var side: int = 0 if at.x > 0.0 else 1
	var points: Array[int] = score.duplicate()
	points[side] += 1
	_reset[b] = 3.2
	_tell(&"_rpc_goal", [side, points[0], points[1], b.kicked_by])


func _watch_hoop(b: KickBall) -> void:
	for i in hoops.size():
		if not hoops[i].through(b):
			continue
		var now: int = Time.get_ticks_msec()
		if now - int(_basket_at.get(b, -9999)) < 1200:
			return
		_basket_at[b] = now
		b.linear_velocity *= Vector3(0.3, 0.7, 0.3)          # siatka wyhamowuje
		var who: Player = Net.get_player(b.kicked_by)
		var d: Vector3 = to_local(who.global_position) - hoops[i].position if who != null else Vector3.ZERO
		_tell(&"_rpc_basket", [i, 3 if Vector2(d.x, d.z).length() > THREE else 2])


## Kopnięta w siną dal albo zostawiona poza boiskiem wraca na miejsce, gdy nikogo przy niej nie ma.
func _find_lost(b: KickBall, at: Vector3) -> void:
	var out: bool = absf(at.x) > room.x * 0.5 or absf(at.z) > room.y * 0.5
	if b.holder_count > 0 or not (out or at.y < -2.0):
		_idle.erase(b)
		return
	_idle[b] = float(_idle.get(b, 0.0)) + 1.0
	var gone: bool = at.y < -2.0 or Vector2(at.x, at.z).length() > AWAY
	if at.y > -2.0 and float(_idle[b]) < (8.0 if gone else LOST_AFTER):
		return
	for p: Player in Net.players.values():
		if at.y > -2.0 and is_instance_valid(p) and p.global_position.distance_to(b.global_position) < 14.0:
			return
	_idle.erase(b)
	_prev.erase(b)
	b.server_home()


func _tell(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


func _send_score(peer: int) -> void:
	if peer != 1:
		_rpc_score.rpc_id(peer, score[0], score[1])


@rpc("authority", "call_remote", "reliable")
func _rpc_score(home: int, away: int) -> void:
	_show(home, away)


func _show(home: int, away: int) -> void:
	score = [home, away]
	for i in 2:
		_digits[i].text = str(score[i])


@rpc("authority", "call_local", "reliable")
func _rpc_goal(side: int, home: int, away: int, who: int) -> void:
	_show(home, away)
	var sx: float = 1.0 if side == 0 else -1.0
	var at: Vector3 = to_global(Vector3(sx * field.x * 0.5, 2.5, 0))
	GearFx.sound(get_tree(), MiniGame.SOUNDS % "siatka", at, -2.0, 1.0, 40.0)
	GearFx.sound(get_tree(), MiniGame.SOUNDS % "gwizdek", to_global(Vector3.ZERO), -4.0, 1.0, 60.0)
	GearFx.sound(get_tree(), MiniGame.SOUNDS % "brawa", to_global(Vector3(0, 1, field.y * 0.5 + 2.0)), -4.0, 1.0, 45.0)
	GearFx.word(get_tree(), "GOOOL!", at, UITheme.HUD_YELLOW)
	for sz: float in [-1.0, 1.0]:
		GearFx.confetti(get_tree(), to_global(Vector3(sx * field.x * 0.5, 2.1, sz * GOAL_W)), Vector3.UP)
	var d: Label3D = _digits[side]
	d.scale = Vector3.ONE * 1.7
	create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(d, "scale", Vector3.ONE, 0.7)
	var name_: String = Net.get_player_name(who) if who != 0 else ""
	if maxi(home, away) >= MATCH:
		_say("Koniec meczu! %d : %d%s" % [home, away, "  Ostatni gol: " + name_ if name_ != "" else ""], "CartoonGreen")
		get_tree().create_timer(6.0).timeout.connect(_new_match)
	else:
		_say("GOOOL!  %d : %d%s" % [home, away, "   " + name_ if name_ != "" else ""], "CartoonYellow")


## Po meczu tablica zeruje się u każdego sama (host i tak wysyła pełny wynik przy następnym golu).
func _new_match() -> void:
	if is_inside_tree() and maxi(score[0], score[1]) >= MATCH:
		_show(0, 0)


@rpc("authority", "call_local", "reliable")
func _rpc_basket(i: int, points: int) -> void:
	var at: Vector3 = hoops[i].global_position
	GearFx.sound(get_tree(), MiniGame.SOUNDS % "siatka", at, -2.0, 1.15, 40.0)
	GearFx.word(get_tree(), "ZA TRZY!" if points == 3 else "KOSZ!", at + Vector3(0, 0.4, 0), UITheme.HUD_YELLOW)
	GearFx.confetti(get_tree(), at, Vector3(0, 0.6, 0) + global_basis * Vector3(-signf(hoops[i].position.x), 0, 0))


## Tylko tym, którzy są na boisku albo tuż obok.
func _say(text: String, style: String) -> void:
	var p: Player = Net.get_player(multiplayer.get_unique_id())
	if p != null and p.global_position.distance_to(global_position) < 24.0:
		get_tree().call_group("hud", "show_alert", text, style)
