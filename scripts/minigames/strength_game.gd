class_name StrengthGame
extends MiniGame
## Siłomierz w garażu: klik - młot w górę i pasek siły lata, klik - siła, klik - celność. Potem łup w grzybek i krążek
## jedzie po skali. Od 185 kg dzwoni dzwon. Rekord = kilogramy.

const PAD := Vector3(0, 0.224, 0.22)           ## wierzch grzybka
const RAIL := Vector2(0.32, 2.34)              ## krążek jeździ od - do [m]
const BELL: int = 185
const MOST: int = 200
const LEVELS: Array[String] = ["NOODLE", "INTERN", "PILLOW", "ARMCHAIR", "WARDROBE", "FRIDGE", "PIANO", "THE BOSS"]
const JOKES: Array = [
	["A mosquito lands harder.", "The button wants to know if you're done.", "Was that a hammer or a hand puppet?"], ["Good enough for an unpaid internship.", "You'd make it past the trial period."], ["Soft. Very soft.", "A pillow would be insulted."],
	["You could lift an armchair.", "Solid, nothing special."], ["The wardrobe's getting nervous.", "A three-door wardrobe, easy!"], ["A fridge, with the groceries in it!", "Who carries the appliances around here? That's right."],
	["A piano to the fourth floor? Sure!", "The neighbors felt that one."],
	["An inch from the bell!", "The bell was already taking a breath…"], ["THE BELL! The boss would cry!", "Your spine just handed in its notice!"]]
enum { READY, POWER, AIM, SWING, SHOW }
const POWER_TIME: float = 0.50         ## [s] pasek siły w górę i w dół
const AIM_TIME: float = 0.42           ## [s] wskaźnik celności od brzegu do brzegu
const RHYTHM: float = 0.15             ## każdy zamach jest o tyle szybszy albo wolniejszy, żeby nie klikać na pamięć

var phase: int = READY
var _t: float = 0.0            ## czas w tej fazie
var _pace: float = 1.0         ## tempo pasków w tym zamachu
var _power: float = 0.0
var _aim: float = 0.0
var _kg: int = 0
var _best: bool = false
var _rung: bool = false
var _asking: bool = false      ## gość: młot już leci, a host jeszcze nie odpisał, ile kilo
var _puck: Node3D
var _sign: Label3D
var _record: String = ""
var _hud: MiniHud
var _hammer: Node3D            ## młot oparty o siłomierz, gdy nikt nie bije


func _ready() -> void:
	super()
	model("silomierz")
	MiniSeat.make(self, Vector3(0, 0.5, 0.05), Vector3(0.76, 1.0, 0.84))
	sheet("silomierz", Vector2(0.30, 2.1), Transform3D(Basis.IDENTITY, Vector3(0, 1.33, -0.1335)), 0.12)
	_puck = model("krazek")
	_puck.position = Vector3(0, RAIL.x, -0.115)
	_hammer = model("mlot")
	_hammer.transform = Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.UP, 1.2), Vector3(-0.33, 0.17, 0.05))
	_hammer.rotation.x = -0.16
	_sign = label(Transform3D(Basis.IDENTITY, Vector3(0, 2.675, -0.144)), 84, Color("fff2d0"), 14)
	Company.changed.connect(_write)
	_write()
	var body := StaticBody3D.new()
	body.collision_mask = 0
	for box: Array in [[Vector3(0, 0.12, 0.06), Vector3(0.72, 0.24, 0.8)], [Vector3(0, 1.3, -0.18), Vector3(0.49, 2.4, 0.16)]]:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		cs.shape = shape
		cs.position = box[0]
		body.add_child(cs)
	add_child(body)


func _write() -> void:
	if phase in [SWING, SHOW] and not _rung:
		return   # wynik zdradzi dopiero krążek
	var r: Dictionary = Company.records.get("silomierz", {})
	_sign.text = "BEST: %d KG" % int(r["score"]) if not r.is_empty() else "TRY ME!"
	_record = record_text("silomierz", " kg")


func seat_text(_seat: int) -> String:
	return "%s is up" % who(0) if playing() else "Test your strength"


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.42))


func view(_seat: int) -> Transform3D:
	# Z boku, od strony automatu: widać zamach, grzybek i całą skalę aż po dzwon. Dalej i po drugiej stronie stoi bus.
	return Transform3D(Basis.IDENTITY, Vector3(1.72, 1.55, 2.5)).looking_at(Vector3(-0.08, 1.20, 0.45), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 66.0


func hint() -> String:
	match phase:
		READY:
			return "[LMB]: hammer up   [E]: finish"
		POWER:
			return "[LMB]: power! Click when the bar's full"
		AIM:
			return "[LMB]: smash! Click when the needle's in the middle"
	return "[E]: finish"


func make_hud() -> Control:
	_hud = Meter.new(self)
	return _hud


func joined(_seat: int, _p: Player) -> void:
	_hammer.visible = false
	prop(0, "mlot")
	_go(READY)


func left(_seat: int) -> void:
	_hammer.visible = true
	_asking = false
	_go(READY)
	_puck.position.y = RAIL.x


func _go(to: int) -> void:
	phase = to
	_t = 0.0
	if to in [POWER, AIM]:
		_pace = randf_range(1.0 - RHYTHM, 1.0 + RHYTHM)


## Pasek siły i wskaźnik celności w tej chwili.
func power_now() -> float:
	return sin(PI * fmod(_t * _pace / POWER_TIME, 1.0))


func aim_now() -> float:
	var u: float = fmod(_t * _pace / AIM_TIME + 0.25, 2.0)
	return (u if u < 1.0 else 2.0 - u) * 2.0 - 1.0


static func weigh(power: float, aim: float) -> int:
	var clean: float = 1.0 - clampf((absf(aim) - 0.09) / 0.91, 0.0, 1.0)
	return roundi(MOST * pow(clampf(power, 0.0, 1.0), 1.25) * (0.45 + 0.55 * clean))


func key(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	var k := event as InputEventKey
	if not (click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed or k != null and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE):
		return false
	match phase:
		READY:
			tell(&"_rpc_raise", [])
		POWER:
			_power = power_now()
			_go(AIM)
			sound("tyk", PAD, -6.0)
		AIM:
			_aim = aim_now()
			var kg: int = weigh(_power, _aim)
			_rung = false
			_go(SWING)
			if multiplayer.is_server():
				_server_hit(kg)
			else:
				_asking = true
				_rpc_ask_hit.rpc_id(1, kg)
			_t = -0.05
	return true


@rpc("any_peer", "call_local", "reliable")
func _rpc_raise() -> void:
	if sender_seat() == 0:
		_rung = false
		_go(POWER)
		sound("tyk_wysoki", PAD, -6.0)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_hit(kg: int) -> void:
	if multiplayer.is_server() and sender_seat() == 0:
		_server_hit(kg)


func _server_hit(kg: int) -> void:
	kg = clampi(kg, 0, MOST)
	_rung = false
	_go(SWING)
	tell(&"_rpc_hit", [kg, Company.server_record("silomierz", who(0), kg)])


@rpc("authority", "call_local", "reliable")
func _rpc_hit(kg: int, best: bool) -> void:
	_kg = kg
	_best = best
	if not _asking or phase != SWING:   # u bijącego młot już leci - bez drugiego zamachu
		_go(SWING)
	_asking = false


func height() -> float:
	return lerpf(RAIL.x, RAIL.y, clampf(float(_kg) / BELL, 0.0, 1.0))


func frame(delta: float) -> void:
	_t += delta
	if _asking and phase == SWING:
		_t = minf(_t, 0.19)
	if phase == SWING and _t >= 0.20:
		_go(SHOW)
		sound("mlot", PAD, 0.0, lerpf(1.1, 0.9, _kg / 200.0))
		sound("krazek", Vector3(0, 1.0, 0), -4.0)
		GearFx.puff(get_tree(), to_global(PAD), Color(0.8, 0.76, 0.7), 12, 0.9, 0.04, 0.6, 1.0)
	elif phase == SHOW:
		var up: float = 0.35 + 0.65 * (height() - RAIL.x) / (RAIL.y - RAIL.x)
		if _t < up:
			_puck.position.y = lerpf(RAIL.x, height(), 1.0 - pow(1.0 - _t / up, 2.4))
		elif not _rung:
			_rung = true
			_write()
			_result()
		elif _t < up + 0.9:
			_puck.position.y = height() - (0.03 * absf(sin((_t - up) * 20.0)) if _kg >= BELL else 0.0)
		else:
			_puck.position.y = maxf(RAIL.x, height() - 4.0 * pow(_t - up - 0.9, 2.0))
			if _puck.position.y <= RAIL.x and _t > up + 1.4:
				sound("krazek_spada", Vector3(0, RAIL.x, 0), -10.0)
				_go(READY)
	var fx: EmoteFx = hands[0]
	if fx != null and fx.get_child_count() > 0:
		(fx.get_child(0) as Node3D).global_transform = fx.model.global_transform * _grip()


func _result() -> void:
	var n: int = clampi(_kg * LEVELS.size() / BELL, 0, LEVELS.size() - 1)
	var joke: String = (JOKES[n + 1 if _kg >= BELL else n] as Array).pick_random()
	if _kg >= BELL:
		sound("dzwon", Vector3(0, RAIL.y, 0), 0.0)
		sound("brawa", Vector3(0, 1, 0), -5.0)
		GearFx.confetti(get_tree(), to_global(Vector3(0, 2.4, 0.1)), Vector3.UP)
	elif _kg < 50:
		sound("wtopa", Vector3(0, 1, 0), -8.0)
	if _best:
		cheer(Vector3(0, 1.4, 0.3))
	if me >= 0:
		_hud.pop("%d kg" % _kg)
		say("%s! %s%s" % [LEVELS[n], joke, " New record!" if _best else ""], "CartoonGreen" if _best or _kg >= BELL else ("CartoonYellow" if _kg >= 90 else "CartoonPanel"))


# --- Młot ---------------------------------------------------------------------------------------------------------

## Młot w układzie postaci: chwyt i kierunek trzonka zależnie od fazy.
func _grip() -> Transform3D:
	var low := [Vector3(0.03, 0.60, -0.36), Vector3(-0.30, 0.45, -0.84)]
	var high := [Vector3(0.03, 1.10, -0.40), Vector3(-0.12, 0.80, 0.55)]
	var down := [Vector3(0.0, 0.50, -0.34), Vector3(0.0, -0.18, -0.98)]
	var from: Array = low
	var to: Array = low
	var k: float = 1.0
	match phase:
		POWER, AIM:
			to = high
			k = smoothstep(0.0, 0.35, _t) if phase == POWER else 1.0
		SWING:
			from = high
			to = down
			k = pow(clampf(_t / 0.20, 0.0, 1.0), 2.0)
		SHOW:
			from = down
			k = smoothstep(0.7, 1.3, _t)
	var at: Vector3 = (from[0] as Vector3).lerp(to[0], k)
	var y: Vector3 = (from[1] as Vector3).normalized().slerp((to[1] as Vector3).normalized(), k).normalized()
	var x: Vector3 = Vector3.RIGHT
	var z: Vector3 = x.cross(y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)


func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	var g: Transform3D = _grip()
	m.hand(1, g * Vector3(0, 0.02, 0), 1.0, 0.0, 1.0)
	m.hand(0, g * Vector3(0, 0.20, 0), 1.0, 0.0, 1.0)
	m.curl(0, 0.8)
	m.curl(1, 0.8)
	var up: float = (smoothstep(0.0, 0.35, _t) if phase == POWER else 1.0) if phase in [POWER, AIM] else 0.0
	var hit: float = 0.0
	if phase == SWING:
		up = 1.0 - _t / 0.2
		hit = clampf(_t / 0.2, 0.0, 1.0)
	elif phase == SHOW:
		hit = 1.0 - smoothstep(0.6, 1.3, _t)
	var strain: float = sin(t * 34.0) * 0.8 * up
	m.chest(Vector3(9.0 * up - 24.0 * hit, strain, 0))
	m.head(Vector3(6.0 * up + 14.0 * hit, 0, strain * 1.5))
	m.hips(Vector3(0, -0.02 - 0.05 * hit, 0.03 * up - 0.02 * hit))
	m.foot(0, Vector3(-0.05, 0, -0.12), 0.0, -10.0, 1.0)
	m.foot(1, Vector3(0.05, 0, 0.12), 0.0, 14.0, 1.0)


class Meter extends MiniHud:
	func paint() -> void:
		var g := game as StrengthGame
		var c := Vector2(size.x * 0.84, size.y * 0.5)
		var r := Rect2(c.x - 44, c.y - 260, 88, 520)
		box("karta", r.grow(6.0))
		box("rowek", Rect2(r.position + Vector2(6, 4), r.size - Vector2(12, 8)), Color("dfcba2"))
		var p: float = 0.0
		if g.phase == StrengthGame.POWER:
			p = g.power_now()
		elif g.phase in [StrengthGame.AIM, StrengthGame.SWING, StrengthGame.SHOW]:
			p = g._power
		var h: float = r.size.y - 20.0
		for i in 26:
			var u: float = (i + 0.5) / 26.0
			var on: bool = u <= p
			var col: Color = Color("5fd068").lerp(Color("ffd23f"), minf(u * 1.7, 1.0)).lerp(Color("ff4d3d"), clampf(u * 2.0 - 1.0, 0.0, 1.0))
			var step := Rect2(r.position.x + 13, r.end.y - 10 - (i + 1) * h / 26.0 + 2, 62, h / 26.0 - 4)
			draw_rect(step, col if on else Color(0.35, 0.22, 0.10, 0.13))
			if on:
				draw_rect(Rect2(step.position, Vector2(step.size.x, step.size.y * 0.35)), Color(1, 1, 1, 0.25))
		sticker("POWER", Vector2(c.x, r.end.y + 38), 27)
		var a := Rect2(size.x * 0.5 - 300, size.y - 190, 600, 64)
		box("karta", a.grow(6.0))
		box("rowek", Rect2(a.position + Vector2(4, 4), a.size - Vector2(8, 8)), Color("dfcba2"))
		draw_rect(Rect2(a.get_center().x - 90, a.position.y + 9, 180, 46), Color("ffcf6b"))
		draw_rect(Rect2(a.get_center().x - 27, a.position.y + 9, 54, 46), GREEN)
		if g.phase >= StrengthGame.AIM:
			marker(Vector2(a.get_center().x + (g.aim_now() if g.phase == StrengthGame.AIM else g._aim) * 285.0, a.get_center().y), 88)
		sticker("AIM", Vector2(a.get_center().x, a.position.y - 34), 27)
		var best: String = g._record
		if best != "":
			record("Record: " + best)
