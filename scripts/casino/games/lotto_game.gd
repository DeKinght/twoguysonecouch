class_name LottoGame
extends CasinoTable
## Lotto z betoniarki: każdy skreśla od 1 do 5 liczb z dwudziestu, betoniarka miesza i wypluwa pięć kul - jedno losowanie dla całego stołu.
## Skreślenia zostają na następny raz. Wypłaty zależą od liczby typów (CasinoCatalog.LOTTO).

## Pulpit z kuponem, pochylony o 28 stopni do gracza.
const DESK := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.8829, 0.4695), Vector3(0, -0.4695, 0.8829)), Vector3(0, 0.845, 1.06))
const DRUM := Vector3(-0.42, 1.02, -0.20)
const MIX: float = 2.4
const EACH: float = 0.9
const COLORS: Array[Color] = [Color("d64a3a"), Color("3e8e8a"), Color("f0b43c"), Color("6862aa"), Color("e8763c"), Color("5c9654"), Color("de7096")]

var picks: Dictionary = {}                     ## peer -> [liczby]
var _drum: Node3D
var _balls: Array[Node3D] = []
var _marks: Array[Node3D] = []
var _said: int = 0


func _init() -> void:
	super("lotto")


func _ready() -> void:
	super()
	thing("betoniarka")
	_drum = Node3D.new()
	_drum.transform = Transform3D(Basis(Vector3.RIGHT, -0.42), DRUM)
	add_child(_drum)
	thing("betoniarka_beben", _drum)
	thing("lotto_lada")
	art("lotto_kupon", Vector2(0.80, 0.56), DESK * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.0125, 0)))
	art("lotto_szyld", Vector2(1.70, 0.366), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.02, -0.55)), 0.5)
	for s in [-0.8, 0.8]:
		var post := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.018
		c.bottom_radius = 0.018
		c.height = 2.2
		c.material = EmoteFx.mat(Color("8a5a34"))
		post.mesh = c
		post.position = Vector3(s, 1.1, -0.58)
		add_child(post)
	for i in 20:
		_balls.append(_ball(i + 1))
	solid([[Vector3(-0.42, 0.6, -0.2), Vector3(0.9, 1.2, 0.7)], [Vector3(0.64, 0.33, 0.30), Vector3(0.76, 0.66, 0.32)]])
	MiniSeat.make(self, Vector3(0, 0.5, 1.06), Vector3(0.92, 1.0, 0.60), -1, true)
	MiniSeat.make(self, Vector3(0, 1.0, 0), Vector3(1.9, 1.6, 0.8))
	_rest()


func _ball(n: int) -> Node3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.052
	s.height = 0.104
	s.radial_segments = 24
	s.rings = 12
	var m := StandardMaterial3D.new()
	m.albedo_color = COLORS[((n - 1) * 3) % 7]
	m.roughness = 0.3
	s.material = m
	mi.mesh = s
	add_child(mi)
	var l := Label3D.new()
	l.font = UITheme.hud_font(900)
	l.font_size = 64
	l.pixel_size = 0.0009
	l.outline_size = 20
	l.outline_modulate = UITheme.INK
	l.text = str(n)
	l.position.z = 0.054
	mi.add_child(l)
	return mi


func _num_at(n: int) -> Vector3:
	return DESK * Vector3(((n - 1) % 5 - 2) * 0.16, 0.014, -0.28 + 0.0613 + ((n - 1) / 5 + 0.5) * 0.12467)


func lamp() -> float:
	return 0.65


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.0, -0.72, 0.72][seat], 0, 1.66))


func view(_seat: int) -> Transform3D:
	if phase == PLAY or phase == SHOW:
		return Transform3D(Basis.IDENTITY, Vector3(0.20, 1.42, 2.15)).looking_at(Vector3(0.08, 0.98, 0.1), Vector3.UP)
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 1.90, 2.20)).looking_at(Vector3(0, 0.78, 0.86), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 52.0


func options() -> Dictionary:
	var out: Dictionary = {}
	for n in range(1, 21):
		out[str(n)] = {"at": _num_at(n), "r": 52.0, "name": "Number %d" % n, "mult": 1.0}
	return out


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	if phase != BET:
		return
	var peer: int = seats[seat]
	var mine: Array = picks.get(peer, [])
	match what:
		&"pick":
			if args.size() != 1 or bets.has(peer):
				return
			var n: int = clampi(int(args[0]), 1, 20)
			if n in mine:
				mine.erase(n)
			elif mine.size() < 5:
				mine.append(n)
			picks[peer] = mine
			push(&"picks", [picks])
		&"undo":
			if bets.has(peer):
				super(seat, what, args)
			else:
				picks.erase(peer)
				push(&"picks", [picks])
		&"go":
			if mine.is_empty() or bets.has(peer) or args.size() != 1:
				return
			var amount: int = server_stake(seat, int(args[0]))
			if amount <= 0:
				return
			bets[peer] = [["los", amount, int(args[0])]]
			if seats.all(func(p: int) -> bool: return p == 0 or bets.has(p)):
				_server_start()
				return
			if left_t < 0.0:
				left_t = WAIT
			_share()


func server_roll() -> Variant:
	return CasinoCatalog.lotto_draw(rng)


func play_time(_out: Variant) -> float:
	return MIX + EACH * 5.0 + 0.5


func show_time() -> float:
	return 3.4


func _server_settle() -> void:
	var out: Dictionary = {}
	for peer: int in bets:
		out[peer] = bank().server_pay_many(peer, [[bets[peer][0][1], CasinoCatalog.lotto_pay(picks.get(peer, []), outcome), bets[peer][0][2]]], id)
	push(&"show", [out])
	later(show_time(), func() -> void:
		bets = {}
		go = []
		_share())


func state() -> Array:
	return super() + [picks]


func set_state(s: Array) -> void:
	super(s)
	picks = s[5]
	_draw_marks()


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	if what == &"picks":
		picks = (args[0] as Dictionary).duplicate(true)
		_draw_marks()
		play("zeton", DESK.origin, -8.0, 1.2)
		return
	super(what, args)
	if what == &"play":
		_said = 0
		play("betoniarka", DRUM, -3.0)
	elif what == &"bets":
		_rest()


func _lay_chips() -> void:
	pass


## Skreślenia: żeton w kolorze gracza na liczbie.
func _draw_marks() -> void:
	for n: Node3D in _marks:
		n.queue_free()
	_marks.clear()
	for peer: int in picks:
		var seat: int = seat_of(peer)
		if seat < 0:
			continue
		for n: int in picks[peer]:
			var c: Node3D = thing(CHIP_COLORS[seat])
			c.transform = DESK * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.25), DESK.affine_inverse() * _num_at(n) + Vector3([0.0, -0.045, 0.045][seat], 0, 0.034))
			_marks.append(c)


func _rest() -> void:
	for i in 20:
		_balls[i].position = _inside(i, 0.0)


## Kula w bębnie: kłębi się przy otworze.
func _inside(i: int, spin: float) -> Vector3:
	var a: float = i * 2.4 + spin * (1.0 + 0.13 * (i % 5))
	var r: float = 0.05 + 0.075 * fmod(i * 0.37, 1.0)
	return _drum.transform * Vector3(cos(a) * r, sin(a) * r - 0.07, 0.12 - 0.09 * float(i % 4))


func frame(delta: float) -> void:
	super(delta)
	if phase == BET:
		return
	var draw: Array = outcome
	var time: float = phase_t if phase == PLAY else 99.0
	var spin: float = clampf(time, 0.0, MIX + EACH * 5.0)
	_drum.get_child(0).rotation.z = -spin * 4.2
	for i in 20:
		var k: int = draw.find(i + 1)
		var u: float = (time - MIX - EACH * k) / 0.8 if k >= 0 else -1.0
		if u < 0.0:
			_balls[i].position = _inside(i, spin * 5.0)
			continue
		u = minf(u, 1.0)
		var goal := Vector3(0.36 + 0.14 * k, 0.725, 0.30)
		var lip: Vector3 = Vector3(-0.24, 0.99, 0.30)
		if u < 0.3:
			_balls[i].position = _inside(i, 0.0).lerp(lip, u / 0.3)
		elif u < 0.65:
			_balls[i].position = lip.lerp(Vector3(0.28, 0.82, 0.30), (u - 0.3) / 0.35)
		else:
			var q: float = (u - 0.65) / 0.35
			_balls[i].position = Vector3(0.28, 0.82, 0.30).lerp(goal, q) + Vector3.UP * 0.07 * sin(q * PI)
		_balls[i].rotation.z = -(1.0 - u) * 12.0
	var out_n: int = clampi(floori((time - MIX) / EACH + 0.2), 0, 5)
	if out_n > _said and phase == PLAY:
		_said = out_n
		play("kula", Vector3(0.4, 0.75, 0.3), -3.0, 1.0 + 0.05 * out_n)
		var n: int = draw[out_n - 1]
		each_me(func() -> void: hud.pop("%d" % n, UITheme.HUD_GREEN if n in picks.get(seats[me], []) else Color.WHITE))


# --- Grający ------------------------------------------------------------------------------------------------------

func mine() -> Array:
	return picks.get(seats[me], []) if me >= 0 else []


func can_stake() -> bool:
	return phase == BET and me >= 0 and not bets.has(seats[me])


func click(what: Variant) -> void:
	if what == "go":
		if can_pay():
			ask(&"go", [level])
	elif what == "undo":
		undo()
	elif what is String and options().has(what):
		ask(&"pick", [int(what)])


func undo() -> void:
	if phase == BET:
		ask(&"undo")


func buttons() -> Array:
	if phase != BET or me < 0:
		return []
	var on: bool = bets.has(seats[me])
	var out: Array = [{"id": "go", "text": "Waiting for the others" if on else "Draw", "key": "Space", "off": on or mine().is_empty(), "color": UITheme.HUD_GREEN}]
	if on or not mine().is_empty():
		out.append({"id": "undo", "text": "Undo" if on else "Clear", "key": "RMB"})
	return out


func field(what: Variant) -> Dictionary:
	if not what is String or not options().has(what):
		return {}
	return {"at": Transform3D(DESK.basis * Basis(Vector3.RIGHT, -PI / 2), _num_at(int(what)) + DESK.basis.y * 0.004), "size": Vector2(0.108, 0.108), "round": true}


func winners() -> Array:
	return []


func hover_text(what: Variant) -> String:
	if not what is String or not options().has(what):
		return ""
	return "Picked" if int(what) in mine() else ("Pick %s" % what if mine().size() < 5 else "That's five already")


func rows() -> Array:
	var n: int = mine().size()
	if n == 0:
		return [["1 hit out of 1", "x3.8"], ["3 hits out of 3", "x40"], ["5 hits out of 5", "x600"]]
	var hits: int = mine().filter(func(x: int) -> bool: return outcome != null and phase == SHOW and x in outcome).size()
	var out: Array = []
	for k: int in CasinoCatalog.LOTTO[n]:
		out.append(["%d hits out of %d" % [k, n], CasinoCatalog.times(CasinoCatalog.LOTTO[n][k]), k == hits])
	return out


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	table_pose(m, t, seat, 0.96)
