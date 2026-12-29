class_name DiceGame
extends CasinoTable
## Kości pod ścianą: rzuca jeden (po przegranej następny), a wygrywa albo przegrywa cała ekipa. Pierwszy rzut: 7 i 11 wygrywa, 2, 3 i 12 przegrywa,
## inna suma to punkt - trzeba ją powtórzyć, zanim wypadnie 7. Oczka losuje host, kości odbijają się od muru i kładą dokładnie tak.

const FLY: float = 1.55                        ## [s] od ręki do bezruchu
const IDLE: float = 9.0                        ## po tylu sekundach kości lecą same
const FIELD := Vector3(0, 0.022, 0.42)

var shooter: int = 0
var point: int = 0
var dice: Array[int] = [3, 4]
var roll_t: float = 9.0
var _wait: float = 0.0                         ## host: ile czekamy na rzut
var _seed: int = 1
var _nodes: Array[Node3D] = []
var _from: Array[Vector3] = []
var _to: Array[Vector3] = []
var _turn: Array[Quaternion] = []
var _axis: Array[Vector3] = []
var _hits: int = 0
var _board: Label3D


func _init() -> void:
	super("kosci")


func _ready() -> void:
	super()
	thing("zaulek")
	art("kosci_mur", Vector2(2.40, 1.50), Transform3D(Basis.IDENTITY, Vector3(0, 0.80, -0.993)))
	art("kosci_mata", Vector2(1.90, 1.30), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.02, 0)))
	var card := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.90, 0.018, 1.30)
	box.material = EmoteFx.mat(Color("b98a58"))
	card.mesh = box
	card.position.y = 0.0095
	add_child(card)
	for i in 2:
		_nodes.append(thing("kostka"))
		_from.append(Vector3.ZERO)
		_to.append(Vector3(-0.1 + 0.22 * i, 0.066, -0.1))
		_turn.append(_face(dice[i], 0.4 + i))
		_axis.append(Vector3.RIGHT)
	_board = label(Transform3D(Basis.IDENTITY, Vector3(0, 0.42, -0.985)), 150, Color("ffe08a"), 34)
	solid([[Vector3(0, 0.8, -1.08), Vector3(2.5, 1.6, 0.2)], [Vector3(-1.09, 0.3, -0.72), Vector3(0.4, 0.6, 0.34)], [Vector3(1.06, 0.3, -0.72), Vector3(0.42, 0.6, 0.42)]])
	MiniSeat.make(self, Vector3(0, 0.75, -0.98), Vector3(2.4, 1.5, 0.12))
	MiniSeat.make(self, Vector3(0, 0.06, 0), Vector3(1.9, 0.12, 1.3))
	_place()


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.0, -0.80, 0.80][seat], 0, 1.05))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.74, 1.88)).looking_at(Vector3(0, 0.10, -0.10), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 54.0


func options() -> Dictionary:
	return {"win": {"at": FIELD, "size": Vector2(0.82, 0.30), "r": 170.0, "name": "Win", "mult": 2.0}}


func pays(_option: String, out: Variant) -> float:
	return 2.0 if out == 1 else 0.0


func chip_shift(seat: int) -> Vector3:
	return Vector3([0.0, -0.09, 0.09][seat], 0, 0)


# --- Host ---------------------------------------------------------------------------------------------------------

func _server_start() -> void:
	left_t = -1.0
	_wait = 0.0
	if seats[shooter] == 0:
		_next_shooter()
	push(&"play", [0, bets])
	push(&"point", [shooter, 0])


func _next_shooter() -> void:
	for k in range(1, 4):
		if seats[(shooter + k) % 3] != 0:
			shooter = (shooter + k) % 3
			return


func server_ask(seat: int, what: StringName, args: Array) -> void:
	if what == &"throw":
		if phase == PLAY and seat == shooter and roll_t > FLY + 0.3 and int(outcome) == 0:
			_server_throw()
		return
	super(seat, what, args)


func _server_throw() -> void:
	_wait = 0.0
	var a: int = rng.randi() % 6 + 1
	var b: int = rng.randi() % 6 + 1
	push(&"roll", [a, b, rng.randi()])
	later(FLY + 0.15, _server_judge.bind(a + b))


func _server_judge(sum: int) -> void:
	if phase != PLAY:
		return
	var end: int = 0
	if point == 0:
		end = 1 if sum in [7, 11] else (-1 if sum in [2, 3, 12] else 0)
	else:
		end = 1 if sum == point else (-1 if sum == 7 else 0)
	push(&"judge", [sum, end, sum if point == 0 and end == 0 else point])
	if end != 0:
		later(0.5, func() -> void:
			_server_settle()
			if end < 0:
				_next_shooter())


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"point":
			shooter = args[0]
			point = args[1]
		&"roll":
			dice = [args[0], args[1]]
			_seed = args[2]
			roll_t = 0.0
			_hits = 0
			var r := RandomNumberGenerator.new()
			r.seed = _seed
			var mid := Vector2(r.randf_range(-0.36, 0.36), r.randf_range(-0.38, 0.02))
			var side: float = r.randf() * TAU
			for i in 2:
				_from[i] = spot(shooter).origin + Vector3(0.22 + 0.06 * i, 0.72, -0.42)
				_to[i] = Vector3(mid.x + cos(side) * 0.10 * (1 - 2 * i), 0.066, mid.y + sin(side) * 0.10 * (1 - 2 * i))
				_turn[i] = _face(dice[i], r.randf() * TAU)
				_axis[i] = Vector3(r.randf_range(-1, 1), r.randf_range(-0.4, 0.4), r.randf_range(-1, 1)).normalized()
			play("kosci_trzepot", _from[0], -8.0)
		&"judge":
			outcome = args[1]
			point = args[2]
			if me >= 0:
				var sum: int = args[0]
				hud.pop(str(sum) if point == 0 or args[1] != 0 else "Point: %d" % sum, UITheme.HUD_GREEN if args[1] > 0 else (UITheme.HUD_RED if args[1] < 0 else UITheme.HUD_YELLOW))
		_:
			super(what, args)
			if what == &"bets":
				point = 0


func state() -> Array:
	return super() + [shooter, point]


func set_state(s: Array) -> void:
	super(s)
	shooter = s[5]
	point = s[6]


## Obrót, przy którym oczko `n` jest na górze (układ oczek: kostka w tools/furniture/kasyno_gry.py).
static func _face(n: int, yaw: float) -> Quaternion:
	var d: Vector3 = [Vector3.UP, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN][n - 1]
	var up: Quaternion = Quaternion(Vector3.RIGHT, PI) if n == 6 else (Quaternion.IDENTITY if n == 1 else Quaternion(d, Vector3.UP))
	return Quaternion(Vector3.UP, yaw) * up


func _place() -> void:
	for i in 2:
		var u: float = clampf(roll_t / FLY - 0.04 * i, 0.0, 1.0)
		var wall := Vector3(lerpf(_from[i].x, _to[i].x, 0.6), 0.34 + 0.06 * i, -0.90)
		var at: Vector3
		if u < 0.26:
			var k: float = u / 0.26
			at = _from[i].lerp(wall, k) + Vector3.UP * 0.10 * sin(k * PI)
		else:
			var k: float = (u - 0.26) / 0.74
			at = wall.lerp(_to[i], 1.0 - pow(1.0 - k, 1.7))
			var hop: float = absf(cos(k * PI * 2.5)) * pow(1.0 - k, 1.6)
			at.y = _to[i].y + 0.27 * hop * float(k < 0.999)
		_nodes[i].position = at if roll_t < 90.0 else _to[i]
		_nodes[i].quaternion = Quaternion(_axis[i], 17.0 * pow(1.0 - u, 1.5)) * _turn[i]


func frame(delta: float) -> void:
	super(delta)
	roll_t += delta
	if roll_t < FLY + 0.3:
		_place()
		var hits: int = int(roll_t > FLY * 0.27) + int(roll_t > FLY * 0.42)
		if hits > _hits:
			_hits = hits
			play("kosci", _nodes[0].position, -3.0 - 3.0 * hits, 1.1 - 0.05 * hits)
	_board.text = "POINT: %d" % point if point > 0 else ""
	if multiplayer.is_server() and phase == PLAY and int(outcome) == 0 and roll_t > FLY + 0.3:
		_wait += delta
		if _wait > IDLE or seats[shooter] == 0:
			_server_throw()


# --- Grający ------------------------------------------------------------------------------------------------------

func buttons() -> Array:
	if phase == PLAY and int(outcome) == 0:
		if me == shooter:
			return [{"id": "throw", "text": "Roll!", "key": "Space", "color": UITheme.HUD_YELLOW, "off": roll_t < FLY + 0.35}]
		return [{"id": "wait", "text": "%s is rolling" % who(shooter), "off": true}]
	return super()


func click(what: Variant) -> void:
	if what == "throw":
		ask(&"throw")
	else:
		super(what)


func rows() -> Array:
	if point > 0:
		return [["%d again" % point, "x2", true], ["A seven", "over"]]
	return [["7 or 11", "x2"], ["2, 3 or 12", "over"], ["Anything else", "point"]]


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	if phase == SHOW:
		table_pose(m, t, seat, 0.5)
		return
	var low: float = 0.55
	m.hips(Vector3(0, -0.24 * low, 0.04))
	m.chest(Vector3(-16.0, 3.0 * sin(t + seat), 0))
	m.head(Vector3(-6.0, 5.0 * sin(t * 0.8 + seat), 0))
	m.hand(0, Vector3(-0.22, 0.44, -0.18), 1.0, 0.0, 0.0)
	var ready_: bool = phase == PLAY and seat == shooter
	var thrown: float = smoothstep(0.0, 0.16, roll_t) * (1.0 - smoothstep(0.45, 0.9, roll_t)) if ready_ else 0.0
	var shake: float = float(ready_ and roll_t > FLY + 0.3)
	m.hand(1, Vector3(0.24 + 0.02 * sin(t * 31.0) * shake, 0.72 + 0.05 * sin(t * 27.0) * shake, -0.26).lerp(Vector3(0.18, 0.80, -0.62), thrown), 1.0, 0.0, 0.0)
	m.curl(1, lerpf(0.85, 0.05, thrown) if ready_ else 0.3)
