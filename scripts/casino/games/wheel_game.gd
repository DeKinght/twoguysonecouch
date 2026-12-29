class_name WheelGame
extends CasinoTable
## Koło fortuny: pięć kolorów, jedno koło z 50 polami. Kręci ten, kto ostatni nacisnął START; im dłużej trzyma się tempo, tym więcej obrotów.
## Jedno pole to Teściowa - zabiera wszystko. Pole wypada u hosta, koło tylko do niego dojeżdża, a języczek klika o kołki.

const HUB := Vector3(0, 1.36, 0)
const R: float = 0.90
const SPIN_TIME: float = 6.2
const DESK := Vector3(0, 0, 1.12)              ## lada z polami
const FIELD: float = 0.30
const COLORS: Array[Color] = [Color("569e5c"), Color("4c86ce"), Color("e87634"), Color("c43e6e"), Color("f6c43c")]

var _disc: Node3D
var _tongue: Node3D
var _from: float = 0.0
var _to: float = 0.0
var _flick: float = 0.0
var _peg: int = 0
var _spinner: int = 0


func _init() -> void:
	super("kolo")


func _ready() -> void:
	super()
	thing("kolo_stojak")
	_disc = thing("kolo_tarcza")
	_disc.position = HUB
	art("kolo", Vector2(1.76, 1.76), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0065)), 0.08, true, _disc)
	_tongue = thing("kolo_strzalka")
	_tongue.position = HUB + Vector3(0, R + 0.095, 0.022)
	thing("kolo_lada").position = DESK
	for i in 5:
		art("kolo_pole_%d" % CasinoCatalog.WHEEL_BETS[i], Vector2(0.27, 0.34), Transform3D(Basis(Vector3.RIGHT, -PI / 2), DESK + Vector3((i - 2) * FIELD, 0.7995, 0)))
	solid([[Vector3(0, 0.6, -0.1), Vector3(1.3, 1.2, 0.64)]])
	MiniSeat.make(self, DESK + Vector3(0, 0.4, 0), Vector3(1.64, 0.8, 0.4), -1, true)
	MiniSeat.make(self, HUB, Vector3(1.8, 1.8, 0.16))


func lamp() -> float:
	return 0.4


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.0, -0.72, 0.72][seat], 0, 1.86))


func view(_seat: int) -> Transform3D:
	if phase == PLAY and phase_t > 0.5:
		return Transform3D(Basis.IDENTITY, Vector3(0.12, 1.62, 2.55)).looking_at(HUB + Vector3(0, 0.12, 0), Vector3.UP)
	return Transform3D(Basis.IDENTITY, Vector3(0, 2.02, 2.95)).looking_at(Vector3(0, 1.12, 0.62), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 50.0


func options() -> Dictionary:
	var out: Dictionary = {}
	for i in 5:
		var m: int = CasinoCatalog.WHEEL_BETS[i]
		out[str(m)] = {"at": DESK + Vector3((i - 2) * FIELD, 0.802, 0.09), "mid": DESK + Vector3((i - 2) * FIELD, 0.8, 0), "size": Vector2(0.256, 0.326), "r": 95.0, "name": ["Green", "Blue", "Orange", "Pink", "Gold"][i], "mult": float(m)}
	return out


func server_roll() -> Variant:
	return [rng.randi() % CasinoCatalog.WHEEL.size(), rng.randf_range(-0.42, 0.42), go.back() if not go.is_empty() else 0]


func pays(option: String, out: Variant) -> float:
	return float(option) if CasinoCatalog.WHEEL[out[0]] == int(option) else 0.0


func play_time(_out: Variant) -> float:
	return SPIN_TIME + 0.35


func on_play() -> void:
	_from = _disc.rotation.z
	_spinner = seat_of(int(outcome[2]))
	# koło kręci się zgodnie z zegarem (rotation.z maleje); pole i ma stanąć na górze, więc tarcza ma obrót +i pól
	var goal: float = (float(outcome[0]) + float(outcome[1])) * TAU / 50.0
	_to = _from - (TAU * 4.0 + fposmod(_from - goal, TAU))
	_peg = 0


func on_show() -> void:
	if CasinoCatalog.WHEEL[outcome[0]] == 0:
		play("tesciowa", HUB, 0.0)
		if me >= 0:
			hud.pop("THE MOTHER-IN-LAW!", UITheme.HUD_RED)


func frame(delta: float) -> void:
	super(delta)
	if phase == PLAY:
		var k: float = clampf((phase_t - 0.3) / (SPIN_TIME - 0.3), 0.0, 1.0)
		_disc.rotation.z = lerpf(_from, _to, 1.0 - pow(1.0 - k, 2.6))
		var peg: int = floori(-(_disc.rotation.z) / (TAU / 50.0) + 0.5)
		if peg != _peg:
			_peg = peg
			_flick = 1.0
			play("tyk_kola", _tongue.position, -7.0 - 5.0 * (1.0 - k), 0.96 + 0.06 * randf())
	_flick = move_toward(_flick, 0.0, delta * 9.0)
	_tongue.rotation.z = 0.42 * _flick


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	if phase == PLAY and seat == _spinner and phase_t < 0.9:
		var s: float = smoothstep(0.0, 0.35, phase_t)
		m.hand(1, Vector3(0.20, lerpf(1.45, 0.80, s), -0.46), 1.0, 0.0, 0.0)
		m.chest(Vector3(-14.0 * s, -18.0 * s, 0))
		return
	table_pose(m, t, seat, 0.86)
