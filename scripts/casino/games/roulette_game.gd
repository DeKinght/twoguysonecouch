class_name RouletteGame
extends CasinoTable
## Ruletka: cała ekipa na jednym stole, jedna kulka dla wszystkich. Kolejność pól i wypłaty w CasinoCatalog, stół rysuje tools/textures/kasyno.py.
## Kulka jedzie po brzegu pod prąd, schodzi spiralą, skacze i siada w kieszeni, którą wylosował host.

const TOP: float = 0.7985                      ## sukno
const LAYOUT := Vector3(0.40, TOP, 0.0)        ## środek pola gry 1,36 x 0,62
const SIZE := Vector2(1.36, 0.62)
const GRID := Vector2(0.10, 0.20)              ## dolny lewy róg numeru 1, licząc od rogu pola gry
const CELL := Vector2(0.092, 0.118)
const BOWL := Vector3(-0.80, 0.800, 0.0)
const RIM: float = 0.335
const POCKET: float = 0.197
const SPIN_TIME: float = 7.4
const DROP: float = 0.60                       ## od tej części czasu kulka schodzi z brzegu

var _wheel: Node3D
var _ball: MeshInstance3D
var _dealer: CasinoDealer
var _turn: float = 0.0
var _hops: int = 0
var _tab: Dictionary = {}


func _init() -> void:
	super("ruletka")


func _ready() -> void:
	super()
	_tab = _fields()
	thing("ruletka")
	art("ruletka_stol", SIZE, Transform3D(Basis(Vector3.RIGHT, -PI / 2), LAYOUT))
	_wheel = thing("ruletka_wirnik")
	_wheel.position = BOWL
	art("ruletka_kolo", Vector2(0.58, 0.58), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.003, 0)), 0.0, true, _wheel)
	_ball = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.011
	s.height = 0.022
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("fbf6ea")
	white.roughness = 0.25
	s.material = white
	_ball.mesh = s
	add_child(_ball)
	_ball.position = BOWL + Vector3(POCKET, 0.012, 0)
	MiniSeat.make(self, Vector3(0, 0.42, 0), Vector3(2.56, 0.84, 1.08), -1, true)
	_dealer = CasinoDealer.make(self, Transform3D(Basis(Vector3.UP, PI), Vector3(-0.35, 0, -0.86)), CasinoDealer.CROUPIER, _deal)


## Punkt pola gry (u w prawo, v w górę, od lewego dolnego rogu) w układzie stołu.
static func on_felt(u: float, v: float) -> Vector3:
	return LAYOUT + Vector3(u - SIZE.x * 0.5, 0.001, SIZE.y * 0.5 - v)


static func _fields() -> Dictionary:
	var out: Dictionary = {"n0": {"at": on_felt(GRID.x - 0.0375, GRID.y + CELL.y * 1.5), "size": Vector2(0.075, CELL.y * 3.0), "r": 46.0, "name": "Zero", "mult": 36.0}}
	for n in range(1, 37):
		out["n%d" % n] = {"at": on_felt(GRID.x + ((n - 1) / 3 + 0.5) * CELL.x, GRID.y + ((n - 1) % 3 + 0.5) * CELL.y), "size": CELL, "r": 46.0, "name": "Number %d" % n, "mult": 36.0}
	for k in 3:
		out["k%d" % k] = {"at": on_felt(GRID.x + 12 * CELL.x + 0.0425, GRID.y + (k + 0.5) * CELL.y), "size": Vector2(0.085, CELL.y), "r": 46.0, "name": "Row %d" % (k + 1), "mult": 3.0}
		out["t%d" % k] = {"at": on_felt(GRID.x + (4 * k + 2) * CELL.x, GRID.y - 0.0375), "size": Vector2(CELL.x * 4.0, 0.075), "r": 75.0, "name": ["1-12", "13-24", "25-36"][k], "mult": 3.0}
	var names: Array = [["low", "1-18"], ["even", "Even"], ["red", "Red"], ["black", "Black"], ["odd", "Odd"], ["high", "19-36"]]
	for i in 6:
		out[names[i][0]] = {"at": on_felt(GRID.x + (2 * i + 1) * CELL.x, GRID.y - 0.115), "size": Vector2(CELL.x * 2.0, 0.08), "r": 60.0, "name": names[i][1], "mult": 2.0}
	return out


func options() -> Dictionary:
	return _tab


## Goście grają bezpiecznie: częściej kolory i połowy niż numery.
func npc_pick(all: Array) -> String:
	var easy: Array = all.filter(func(o: String) -> bool: return float(options()[o]["mult"]) <= 3.0)
	return (easy if randf() < 0.75 else all).pick_random()


func rows() -> Array:
	return [["Number", "x36"], ["Dozen, row", "x3"], ["Color, even/odd, half", "x2"]]


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.40, -0.35, 1.02][seat], 0, 0.88))


func view(_seat: int) -> Transform3D:
	if phase == PLAY and phase_t > 0.5 or phase == SHOW and phase_t < 1.6:
		return Transform3D(Basis.IDENTITY, BOWL + Vector3(0.10, 0.95, 0.62)).looking_at(BOWL + Vector3(0, 0, 0.02), Vector3.UP)
	return Transform3D(Basis.IDENTITY, LAYOUT + Vector3(0, 1.22, 0.62)).looking_at(LAYOUT + Vector3(0, 0, 0.055), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 50.0


func server_roll() -> Variant:
	return rng.randi() % 37


func pays(option: String, out: Variant) -> float:
	return CasinoCatalog.roulette_pay(option, int(out))


func play_time(_out: Variant) -> float:
	return SPIN_TIME + 0.3


func on_play() -> void:
	_hops = 0
	later(0.35, play.bind("kulka", BOWL, -6.0))


func on_show() -> void:
	if me >= 0:
		var n: int = outcome
		hud.pop("%d" % n, Color("52c47a") if n == 0 else (Color("ff5b4d") if n in CasinoCatalog.REDS else Color.WHITE))


func frame(delta: float) -> void:
	super(delta)
	var speed: float = 0.35
	if phase == PLAY:
		speed = lerpf(1.6, 0.6, clampf(phase_t / SPIN_TIME, 0.0, 1.0))
	_turn = fposmod(_turn + speed * delta, TAU)
	_wheel.rotation.y = _turn
	if outcome == null:
		return
	# Kąt kieszeni w świecie stołu: pole i leży na obrazku i * 360/37 stopni za górą (-Z), zgodnie z zegarem.
	var pocket: float = _turn - CasinoCatalog.ROULETTE.find(int(outcome)) * TAU / 37.0
	if phase != PLAY:
		_put_ball(pocket, POCKET, 0.012)
		return
	var k: float = clampf((phase_t - 0.35) / (SPIN_TIME - 0.35), 0.0, 1.0)
	# Kąt względem kieszeni: 9 obrotów pod prąd, coraz wolniej, i dokładnie w niej koniec.
	var away: float = -TAU * 9.0 * pow(1.0 - k, 1.7)
	var fall: float = clampf((k - DROP) / (1.0 - DROP), 0.0, 1.0)
	var r: float = lerpf(RIM, POCKET, smoothstep(0.0, 0.75, fall))
	var hop: float = absf(sin(fall * PI * 5.0)) * 0.035 * (1.0 - fall) if fall > 0.0 else 0.0
	var n: int = floori(fall * 5.0)
	if n > _hops and n < 5:
		_hops = n
		play("kulka_skok", BOWL, -5.0 - n, 1.0 + 0.05 * n)
	_put_ball(pocket + away, r, lerpf(0.020, 0.012, fall) + hop)


## Kąt 0 = góra koła (-Z), rośnie przeciwnie do zegara, jak rotation.y.
func _put_ball(angle: float, r: float, y: float) -> void:
	_ball.position = BOWL + Vector3(-sin(angle) * r, y, -cos(angle) * r)


func _deal(m: WorkerMotion, t: float) -> void:
	var spin: float = WorkerEmotes.on(phase_t, 0.0, 0.9, 0.2) if phase == PLAY else 0.0
	# krupier stoi tyłem do -Z stołu: jego prawa ręka jest po stronie koła
	m.hand(1, Vector3(0.18, 0.86, -0.34).lerp(Vector3(0.42, 0.95, -0.62), spin), 1.0, 0.0, 0.0)
	m.hand(0, Vector3(-0.18, 0.86, -0.34), 1.0, 0.0, 0.0)
	m.chest(Vector3(-5.0 - 10.0 * spin, -14.0 * spin + 3.0 * sin(t * 0.7), 0))
	m.head(Vector3(-6.0, (-28.0 if phase == PLAY else 10.0 * sin(t * 0.5)), 0))


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	table_pose(m, t, seat, 0.88)
