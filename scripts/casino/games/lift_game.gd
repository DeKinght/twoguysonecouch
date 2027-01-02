class_name LiftGame
extends CasinoGame
## Winda Zenona: wsiadacie razem, mnożnik rośnie z każdym piętrem. Kto wyskoczy, zgarnia stawkę razy mnożnik. Kto zostanie, gdy pęknie lina,
## leci z Zenonem w dół. Kiedy pęknie, wie tylko host (CasinoCatalog.lift_crash) i nikomu tego nie wysyła, dopóki się nie stanie.
##
## Kabina stoi w miejscu: jazdę robi przesuwająca się ściana szybu za kratą i stropy pięter mijające kabinę od przodu.

const WAIT: float = 10.0
const FLOOR: float = 2.6                       ## wysokość piętra [m]
const FALL_TIME: float = 1.25
const CRASH_SHOW: float = 3.6
const DEATH: Array = ["Lenny says, \"I told you four was enough.\"", "Lenny says, \"Again? 2014 was worse.\"", "Lenny says, \"Ground floor. Doors to the left, teeth to the right.\"", "Lenny says, \"Would somebody pick up my kettle.\""]
enum { BET, RIDE, DOWN, SAFE }

var phase: int = BET
var bets: Dictionary = {}                      ## peer -> [stawka, poziom]
var outs: Dictionary = {}                      ## peer -> [mnożnik, wygrana]
var left_t: float = -1.0
var t: float = 0.0                             ## czas fazy
var end_mult: float = 1.0
var history: Array = []                        ## przy ilu pękała ostatnio
var _crash: float = 1.0                        ## tylko host
var _shaft: StandardMaterial3D
var _slabs: Array[Node3D] = []
var _nums: Array[Label3D] = []
var _sign: Label3D
var _zenon: HouseGuest
var _light: OmniLight3D
var _h: float = 0.0                            ## ile kabina przejechała [m]
var _engine: AudioStreamPlayer3D
var _out_t: Array[float] = [9.0, 9.0, 9.0]


func _init() -> void:
	super("winda")


func _ready() -> void:
	super()
	thing("winda")
	art("winda_szyld", Vector2(2.06, 0.357), Transform3D(Basis.IDENTITY, Vector3(0, 3.04, 0.12)), 0.6)
	var back: MeshInstance3D = art("winda_szyb", Vector2(1.90, 2.86), Transform3D(Basis.IDENTITY, Vector3(0, 1.43, -1.72)), 0.12)
	_shaft = (back.mesh as QuadMesh).material
	_shaft.uv1_scale = Vector3(1, 2.86 / FLOOR, 1)
	for i in 2:
		var s: Node3D = thing("winda_strop")
		_slabs.append(s)
		var l: Label3D = label(Transform3D(Basis.IDENTITY, Vector3(0, 0.145, 0.0)), 110, Color("fff2d0"), 26)
		l.reparent(s, false)
		_nums.append(l)
	_sign = label(Transform3D(Basis.IDENTITY, Vector3(0, 2.49, 0.190)), 150, UITheme.HUD_YELLOW, 0)
	_zenon = HouseGuest.new()
	_zenon.name = "Zenon"
	_zenon.kinds = PackedInt32Array([9])
	_zenon.clips = PackedStringArray(["Idle_3", "Listening_Gesture", "Talk_with_Right_Hand_Open"])
	_zenon.key = 3
	_zenon.position = Vector3(-0.58, 0.10, -1.22)
	_zenon.rotation.y = PI - 0.45
	add_child(_zenon)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 2.05, -0.75)
	_light.omni_range = 2.6
	_light.light_energy = 1.6
	_light.light_color = Color("ffe6b8")
	add_child(_light)
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = load(CASINO_SOUNDS % "winda_jedzie")
	_engine.max_distance = 22.0
	_engine.position = Vector3(0, 2.3, -0.8)
	add_child(_engine)
	solid([[Vector3(0, 0.05, -0.84), Vector3(2.16, 0.10, 1.9)], [Vector3(-1.0, 1.4, -0.84), Vector3(0.2, 2.8, 2.0)], [Vector3(1.0, 1.4, -0.84), Vector3(0.2, 2.8, 2.0)],
			[Vector3(0, 1.4, -1.72), Vector3(2.1, 2.8, 0.24)], [Vector3(0, 2.58, -0.84), Vector3(2.1, 0.5, 2.0)]])
	MiniSeat.make(self, Vector3(0, 1.2, -0.2), Vector3(1.80, 2.2, 0.4))
	_draw_lift()


# --- Miejsca ------------------------------------------------------------------------------------------------------

func inside(seat: int) -> bool:
	return seats[seat] != 0 and bets.has(seats[seat]) and not outs.has(seats[seat])


func lamp() -> float:
	return 0.6


func spot(seat: int) -> Transform3D:
	if inside(seat):
		return Transform3D(Basis(Vector3.UP, PI), Vector3([0.10, -0.35, 0.55][seat], 0.10, [-0.62, -0.55, -0.85][seat]))
	return Transform3D(Basis(Vector3.UP, [0.75, -0.75, 0.95][seat]), Vector3([1.42, -1.42, 2.05][seat], 0, 0.62))


func view(_seat: int) -> Transform3D:
	var shake := Vector3.ZERO
	if phase == RIDE:
		shake = Vector3(sin(t * 31.0), cos(t * 27.0), 0) * 0.0012 * minf(mult(), 8.0)
	elif phase == DOWN:
		shake = Vector3(sin(t * 53.0), cos(t * 47.0), 0) * (0.02 if t < FALL_TIME else 0.10 * exp(-(t - FALL_TIME) * 5.0))
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.62, 3.05) + shake).looking_at(Vector3(0, 1.36, -0.4) + shake, Vector3.UP)


func view_fov(_seat: int) -> float:
	return 52.0


func hint() -> String:
	if phase == RIDE and me >= 0 and inside(me):
		return "[Space]: jump out!"
	return "[Space]: get in with a bet   [1]-[4]: bet   [E]: walk away"


func mult() -> float:
	return minf(CasinoCatalog.lift_at(t), CasinoCatalog.LIFT_MOST)


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	var peer: int = seats[seat]
	match what:
		&"bet":
			if phase != BET or bets.has(peer) or args.size() != 1:
				return
			var amount: int = server_stake(seat, int(args[0]))
			if amount <= 0:
				return
			bets[peer] = [amount, int(args[0])]
			var all_in: bool = seats.all(func(p: int) -> bool: return p == 0 or bets.has(p))
			left_t = 0.9 if all_in else (WAIT if left_t < 0.0 else left_t)
			_share()
		&"undo":
			if phase == BET and bets.has(peer):
				bank().server_refund(peer, bets[peer][0], id, bets[peer][1])
				bets.erase(peer)
				if bets.is_empty():
					left_t = -1.0
				_share()
		&"out":
			if phase == RIDE and bets.has(peer) and not outs.has(peer):
				_server_out(peer, mult())


func _server_out(peer: int, m: float) -> void:
	m = floorf(m * 100.0) / 100.0
	push(&"out", [peer, m, bank().server_pay(peer, bets[peer][0], m, id)])
	if bets.keys().all(func(p: int) -> bool: return outs.has(p)):
		push(&"safe", [_crash])
		later(2.6, _server_reset)


func _share() -> void:
	push(&"bets", [bets, left_t])


func _server_reset() -> void:
	bets = {}
	outs = {}
	left_t = -1.0
	_share()


func _server_ride() -> void:
	left_t = -1.0
	_crash = CasinoCatalog.lift_crash(rng)
	push(&"ride", [bets])


func server_gone(peer: int, _seat: int) -> void:
	if phase == BET and bets.has(peer):
		bank().server_refund(peer, bets[peer][0], id, bets[peer][1])
		bets.erase(peer)
		if bets.is_empty():
			left_t = -1.0
		_share()
	elif phase == RIDE and bets.has(peer) and not outs.has(peer):
		_server_out(peer, mult())   # kto odchodzi w trakcie, ten po prostu wysiadł


func _server_tick() -> void:
	if phase == BET and left_t >= 0.0 and left_t <= 0.02 and not bets.is_empty():
		_server_ride()
	elif phase == RIDE:
		if mult() >= CasinoCatalog.LIFT_MOST:
			for p: int in bets.keys():
				if not outs.has(p) and phase == RIDE:
					_server_out(p, CasinoCatalog.LIFT_MOST)
		elif mult() >= _crash:
			push(&"crash", [_crash])
			for p: int in bets:
				if not outs.has(p):
					bank().server_pay(p, bets[p][0], 0.0, id)
			later(CRASH_SHOW, _server_reset)


func state() -> Array:
	return [phase, t, bets, outs, history]


func set_state(s: Array) -> void:
	phase = s[0]
	t = s[1]
	bets = s[2]
	outs = s[3]
	history = s[4]


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"bets":
			if phase != BET:
				phase = BET
				_h = 0.0
				outs = {}
			else:
				play("zeton", Vector3(0, 1.2, 0), -5.0)
			t = 0.0
			bets = (args[0] as Dictionary).duplicate(true)
			left_t = args[1]
		&"ride":
			bets = (args[0] as Dictionary).duplicate(true)
			outs = {}
			phase = RIDE
			t = 0.0
			left_t = -1.0
			if level >= CasinoCatalog.ALL_IN:
				level = 1
			play("ding", Vector3(0, 2.3, 0.1), -6.0)
			_engine.play()
		&"out":
			var peer: int = args[0]
			outs[peer] = [args[1], args[2]]
			var seat: int = seat_of(peer)
			if seat >= 0:
				_out_t[seat] = 0.0
			celebrate(peer, bets[peer][0], args[2], Vector3(0.3, 1.5, 0.8))
			GearFx.word(get_tree(), CasinoCatalog.times(args[1]), to_global(Vector3(0.4, 1.9, 0.7)), UITheme.HUD_GREEN)
		&"safe", &"crash":
			end_mult = args[0]
			history.append(end_mult)
			if history.size() > 6:
				history.pop_front()
			phase = SAFE if what == &"safe" else DOWN
			t = 0.0
			_engine.stop()
			if what == &"safe":
				play("ding", Vector3(0, 2.3, 0.1), -4.0, 0.9)
				if me >= 0:
					hud.pop("It would've snapped at %s" % CasinoCatalog.times(end_mult), Color("d8d2e2"))
				return
			play("lina", Vector3(0, 2.3, -0.5), 0.0)
			later(FALL_TIME, func() -> void:
				play("lup", Vector3(0, 0.3, -0.5), 2.0)
				for k in 3:
					GearFx.puff(get_tree(), to_global(Vector3((k - 1) * 0.7, 0.2, 0.15)), Color(0.75, 0.7, 0.66), 14, 1.4, 0.09, 1.1, 0.4, global_basis.z, 70.0)
				each_me(func() -> void:
					if bets.has(seats[me]) and not outs.has(seats[me]):
						hud.pop("GROUND FLOOR!", UITheme.HUD_RED)
						play("przegrana", Vector3(0, 1.2, 0), -8.0))
				if me >= 0 and randf() < 0.5:
					say(DEATH.pick_random(), "CartoonPanel"))


func frame(delta: float) -> void:
	t += delta
	for i in 3:
		_out_t[i] += delta
	if left_t >= 0.0:
		left_t = maxf(left_t - delta, 0.0)
	match phase:
		RIDE:
			_h += (0.9 + 0.34 * t) * delta
			_engine.pitch_scale = 0.85 + 0.06 * t
		DOWN:
			if t < FALL_TIME:
				_h -= (2.0 + 22.0 * t) * delta
	_draw_lift()
	if multiplayer.is_server():
		_server_tick()


func running() -> bool:
	return super() or phase != BET or left_t >= 0.0


func _draw_lift() -> void:
	_shaft.uv1_offset.y = -_h / FLOOR
	for i in 2:
		var n: int = floori(_h / FLOOR) + i
		var y: float = n * FLOOR - _h - 0.27
		_slabs[i].position = Vector3(0, y, 0.0)
		_slabs[i].visible = y > -0.30 and y < 2.02 and (phase == RIDE or phase == DOWN and t < FALL_TIME) and absf(_h) > 0.05
		_nums[i].text = str(n)
	var bad: bool = phase == DOWN
	_light.light_color = Color("ff5a3c") if bad else Color("ffe6b8")
	_light.light_energy = (0.5 + 1.6 * float(fmod(t, 0.16) < 0.08)) if bad and t < FALL_TIME else 1.6
	match phase:
		BET:
			_sign.text = "%d" % ceili(left_t) if left_t > 0.95 else (CasinoCatalog.times(history.back()) if not history.is_empty() else "x1")
			_sign.modulate = UITheme.HUD_YELLOW if left_t > 0.0 else Color("a89a78")
		RIDE:
			_sign.text = "x%s" % ("%.2f" % mult())
			_sign.modulate = UITheme.HUD_YELLOW.lerp(Color("ff7a3c"), clampf((mult() - 2.0) / 8.0, 0.0, 1.0))
		_:
			_sign.text = "x%s" % ("%.2f" % end_mult)
			_sign.modulate = UITheme.HUD_RED if bad else Color("a89a78")
	if _zenon != null:
		_zenon.position.y = 0.10 + (0.35 * smoothstep(0.1, 0.6, t) if bad and t < FALL_TIME else 0.0)
		if _zenon.face != null:
			_zenon.face.act = "gasp" if bad and t < FALL_TIME else ""


# --- Grający ------------------------------------------------------------------------------------------------------

func can_stake() -> bool:
	return phase == BET and me >= 0 and not bets.has(seats[me])


func buttons() -> Array:
	if me < 0:
		return []
	var peer: int = seats[me]
	match phase:
		BET:
			if bets.has(peer):
				return [{"id": "undo", "text": "I'm Getting Out", "key": "RMB"}]
			return [{"id": "in", "text": "I'm Getting In", "key": "Space", "color": UITheme.HUD_GREEN}]
		RIDE:
			if inside(me):
				return [{"id": "out", "text": "JUMP OUT!  $%s" % CasinoCatalog.money(worth(bets[peer][0], mult())), "key": "Space", "color": UITheme.HUD_YELLOW}]
	return []


func click(what: Variant) -> void:
	match what:
		"in":
			if can_pay():
				ask(&"bet", [level])
		"out":
			ask(&"out")
		"undo":
			undo()


func undo() -> void:
	if phase == BET:
		ask(&"undo")


func rows() -> Array:
	var out: Array = []
	for i in seats.size():
		var p: int = seats[i]
		if p == 0 or not bets.has(p):
			continue
		var what: String = "riding for $%s" % CasinoCatalog.money(bets[p][0])
		if outs.has(p):
			what = "%s = $%s" % [CasinoCatalog.times(outs[p][0]), CasinoCatalog.money(outs[p][1])]
		elif phase == DOWN:
			what = "ground floor"
		out.append([("You" if i == me else who(i)).left(9), what, inside(i) and phase == RIDE])
	if not history.is_empty():
		out.append(["Last rides", "  ".join(history.slice(-4).map(func(m: float) -> String: return CasinoCatalog.times(floorf(m * 100.0 + 0.5) / 100.0)))])
	return out


func paint(h: CasinoHud) -> void:
	if phase == RIDE:
		var m: float = mult()
		h.sticker("x%s" % ("%.2f" % m), Vector2(h.size.x * 0.5, 120), 84, CasinoHud.GOLD.lerp(UITheme.HUD_RED, clampf((m - 2.0) / 8.0, 0.0, 1.0)), 0.0, 1.0 + 0.05 * sin(t * 9.0) * minf(m / 8.0, 1.0))
	elif phase == BET and left_t > 0.95:
		h.sticker("Doors closing in %d" % ceili(left_t), Vector2(h.size.x * 0.5, 120), 36, Color.WHITE)


# --- Postać -------------------------------------------------------------------------------------------------------

func pose(m: WorkerMotion, time: float, seat: int) -> void:
	var a: float = time + seat * 2.1
	if not inside(seat):
		if _out_t[seat] < 1.6:                 # wyskoczył z kasą
			var k: float = 1.0 - smoothstep(1.2, 1.6, _out_t[seat])
			for i in 2:
				m.hand(i, Vector3(-0.26 if i == 0 else 0.26, 1.45 + 0.06 * sin(a * 14.0 + i), -0.12), k, 0.0, 0.0)
				m.curl(i, 0.9)
			m.hips(Vector3(0, 0.22 * sin(clampf(_out_t[seat] / 0.35, 0.0, 1.0) * PI) + 0.04 * absf(sin(a * 7.0)) * k, 0))
			return
		m.akimbo(0, 1.0)
		m.head(Vector3(6.0 + 4.0 * sin(a), 0, 0))
		return
	if phase == DOWN:
		if t < FALL_TIME:                      # wszystko wisi w powietrzu
			var up: float = smoothstep(0.05, 0.45, t)
			m.hips(Vector3(0, 0.38 * up, 0))
			for i in 2:
				var s: float = -1.0 if i == 0 else 1.0
				m.hand(i, Vector3(0.34 * s, 1.45 + 0.13 * sin(a * 17.0 + i * 2.0), -0.10 + 0.1 * cos(a * 15.0)), up, 0.0, 0.0)
				m.curl(i, 0.1)
				m.foot(i, Vector3(0.08 * s, 0.40 + 0.08 * sin(a * 16.0 + i * PI), 0.05), -20.0, 0.0, up)
			m.head(Vector3(14.0 * up, 0, 9.0 * sin(a * 15.0)))
			return
		var flat: float = 1.0 - smoothstep(2.0, 2.9, t - FALL_TIME)          # klapnięcie na podłogę
		m.hips(Vector3(0, -0.42 * flat, 0.05))
		for i in 2:
			m.hand(i, Vector3(-0.42 if i == 0 else 0.42, 0.16, -0.22), flat, 0.0, 0.0)
			m.foot(i, Vector3(-0.10 if i == 0 else 0.10, 0.02, -0.30), 30.0, -20.0 if i == 0 else 20.0, flat)
		m.head(Vector3(-18.0 * flat, 14.0 * sin(a * 2.4) * flat, 8.0 * flat))
		m.chest(Vector3(-20.0 * flat, 0, 6.0 * sin(a * 2.4) * flat))
		return
	var fear: float = clampf((mult() - 1.0) / 5.0, 0.0, 1.0) if phase == RIDE else 0.0
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		m.hand(i, Vector3(0.16 * s, lerpf(0.80, 1.10, fear) + 0.012 * sin(a * 23.0) * fear, -0.24), 0.9, 0.0, 0.0)
		m.curl(i, 0.4 + 0.5 * fear)
	m.hips(Vector3(0.006 * sin(a * 29.0) * fear, -0.05 * fear, 0))
	m.head(Vector3(8.0 * fear, 10.0 * sin(a * (0.7 + 2.0 * fear)), 0))
	m.chest(Vector3(-4.0, 0, 1.5 * sin(a * 21.0) * fear))
