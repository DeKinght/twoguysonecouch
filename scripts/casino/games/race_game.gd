class_name RaceGame
extends CasinoTable
## Gonitwa mebli: pięć gratów skacze po torze. Zwycięzcę losuje host (szanse w CasinoCatalog.RACE), a przebieg wynika z ziarna, więc u wszystkich
## jest taki sam: faworyt potrafi prowadzić do ostatniego metra i przegrać. Spacja w trakcie = drzyj się do swojego.

const TRACK := Vector3(0, 0.4605, -0.10)       ## środek darni
const SIZE := Vector2(3.40, 1.18)
const START: float = -1.36
const FINISH: float = 1.36
const LANE: float = 0.236
const DESK := Vector3(0, 0.777, 0.83)
const TIME: float = 8.4                        ## tyle biegnie zwycięzca
const FIELD: float = 0.40

var _run: Array[Node3D] = []                   ## biegacze (środek podstawy w zerze)
var _tags: Array[Label3D] = []
var _times: Array[float] = []
var _wave: Array[Vector2] = []
var _hop: Array[int] = [0, 0, 0, 0, 0]
var _shout: Array[float] = [9.0, 9.0, 9.0]


func _init() -> void:
	super("gonitwa")


func _ready() -> void:
	super()
	thing("gonitwa")
	art("gonitwa_tor", SIZE, Transform3D(Basis(Vector3.RIGHT, -PI / 2), TRACK))
	art("gonitwa_szyld", Vector2(2.88, 0.576), Transform3D(Basis.IDENTITY, Vector3(0, 1.02, -0.735)), 0.5)
	for i in 5:
		art("gonitwa_pole_%d" % i, Vector2(0.38, 0.309), Transform3D(Basis(Vector3.RIGHT, -PI / 2), DESK + Vector3((i - 2) * FIELD, 0, 0)))
		_run.append(_runner(i))
	MiniSeat.make(self, Vector3(0, 0.4, 0.83), Vector3(2.08, 0.8, 0.36), -1, true)
	MiniSeat.make(self, Vector3(0, 0.4, -0.1), Vector3(3.6, 0.9, 1.36), -1, true)
	for i in 5:
		_times.append(TIME)
		_wave.append(Vector2.ZERO)
	_place(0.0)


func _runner(i: int) -> Node3D:
	var box := Node3D.new()
	add_child(box)
	var m: Node3D = (load("res://assets/models/meble/%s.glb" % CasinoCatalog.RACE[i][3]) as PackedScene).instantiate()
	box.add_child(m)
	var b: AABB = ItemCatalog.mesh_bounds(m, m)
	var k: float = minf(minf(0.33 / b.size.y, 0.21 / b.size.z), 0.40 / b.size.x)
	m.scale = Vector3.ONE * k
	m.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * k
	var l := Label3D.new()
	l.font = UITheme.hud_font(900)
	l.font_size = 64
	l.pixel_size = 0.0011
	l.outline_size = 18
	l.outline_modulate = UITheme.INK
	l.modulate = UITheme.HUD_YELLOW
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.text = str(i + 1)
	l.position.y = b.size.y * k + 0.07
	box.add_child(l)
	_tags.append(l)
	return box


func lamp() -> float:
	return 0.6


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.0, -0.75, 0.75][seat], 0, 1.40))


func view(_seat: int) -> Transform3D:
	if phase == BET or phase == PLAY and phase_t < 0.4:
		return Transform3D(Basis.IDENTITY, Vector3(0, 1.95, 2.05)).looking_at(Vector3(0, 0.62, 0.22), Vector3.UP)
	var x: float = 0.0
	for i in 5:
		x += _run[i].position.x / 5.0
	x = clampf(x, -0.75, 0.75)
	return Transform3D(Basis.IDENTITY, Vector3(x + 0.15, 1.78, 1.25)).looking_at(Vector3(x + 0.08, 0.50, -0.12), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 56.0


func options() -> Dictionary:
	var out: Dictionary = {}
	for i in 5:
		out[str(i)] = {"at": DESK + Vector3((i - 2) * FIELD + 0.074, 0.002, 0.028), "mid": DESK + Vector3((i - 2) * FIELD, 0, 0), "size": Vector2(0.364, 0.293), "r": 110.0, "name": CasinoCatalog.RACE[i][0], "mult": CasinoCatalog.RACE[i][2]}
	return out


func server_roll() -> Variant:
	return [CasinoCatalog.race_winner(rng), rng.randi()]


func pays(option: String, out: Variant) -> float:
	return float(CasinoCatalog.RACE[int(option)][2]) if int(option) == int(out[0]) else 0.0


func play_time(_out: Variant) -> float:
	return TIME + 0.9


func show_time() -> float:
	return 3.4


func on_play() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = outcome[1]
	for i in 5:
		_times[i] = TIME if i == int(outcome[0]) else TIME + 0.22 + r.randf() * 1.5
		_wave[i] = Vector2(r.randf_range(-0.085, 0.085), r.randf_range(-0.05, 0.05))
		_hop[i] = 0
	play("fanfara", TRACK, -4.0)


func on_show() -> void:
	if me >= 0:
		hud.pop("%s!" % String(CasinoCatalog.RACE[outcome[0]][0]).to_upper())


## Jak daleko zaszedł grat i (0..1) po t sekundach biegu.
func _way(i: int, t: float) -> float:
	var u: float = clampf(t / _times[i], 0.0, 1.0)
	return u + _wave[i].x * sin(PI * u) + _wave[i].y * sin(TAU * u)


func _place(t: float) -> void:
	for i in 5:
		var u: float = _way(i, t)
		var going: bool = t > 0.0 and u < 1.0
		var beat: float = t * (3.1 + 0.25 * i)
		var hop: float = absf(sin(beat * PI)) if going else 0.0
		_run[i].position = Vector3(lerpf(START, FINISH, u) + (0.03 * i if u >= 1.0 and i != 0 else 0.0), TRACK.y + 0.075 * hop, TRACK.z + (2 - i) * LANE)
		_run[i].rotation = Vector3(0, 0, -0.10 * float(going) + 0.13 * sin(beat * PI) * float(going))
		_run[i].scale = Vector3(1.0 + 0.05 * (1.0 - hop) * float(going), 1.0 - 0.09 * (1.0 - hop) * float(going), 1.0)
		if going and floori(beat) != _hop[i]:
			_hop[i] = floori(beat)
			if randf() < 0.55:
				play("tup", _run[i].position, -13.0, 1.25 - 0.09 * i)


func frame(delta: float) -> void:
	super(delta)
	for i in 3:
		_shout[i] += delta
	if phase == BET:
		if phase_t < 0.6:
			_place(0.0)
	else:
		_place(maxf(phase_t - 0.9, 0.0) if phase == PLAY else TIME + phase_t)
		if phase == SHOW:   # zwycięzca pajacuje na mecie
			var w: Node3D = _run[outcome[0]]
			w.position.y = TRACK.y + 0.10 * absf(sin(phase_t * 9.0))
			w.rotation.y = phase_t * 7.0


func on_bets() -> void:
	if phase_t < 0.05:
		for r: Node3D in _run:
			r.rotation = Vector3.ZERO


func hint() -> String:
	return "[Space]: cheer!   [E]: walk away" if phase == PLAY else super()


func key(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if phase == PLAY and k != null and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE:
		if _shout[me] > 0.35:
			tell(&"_rpc_shout", [])
		return true
	return super(event)


@rpc("any_peer", "call_local", "unreliable")
func _rpc_shout() -> void:
	var seat: int = sender_seat()
	if seat < 0 or phase != PLAY:
		return
	_shout[seat] = 0.0
	var mine: Array = bets.get(seats[seat], [])
	var who_runs: String = CasinoCatalog.RACE[int(mine[randi() % mine.size()][0])][0] if not mine.is_empty() else "Anybody"
	GearFx.word(get_tree(), ["%s!", "Come on, %s!", "Run, %s!", "Move it, %s!"].pick_random() % who_runs, to_global(spot(seat).origin + Vector3(0, 1.75, -0.2)), [UITheme.HUD_YELLOW, Color("8fe8ff"), Color("ffb0c8")][seat])


func rows() -> Array:
	var out: Array = super()
	for i in 5:
		out[i][0] = "%d. %s" % [i + 1, out[i][0]]
	return out


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	table_pose(m, t, seat, 0.86)
	var s: float = _shout[seat]
	if phase == PLAY and s < 0.6:
		var w: float = 1.0 - smoothstep(0.3, 0.6, s)
		m.hand(1, Vector3(0.24, 1.42 + 0.10 * sin(s * 30.0), -0.24), w, 0.0, 0.0)
		m.curl(1, 0.95)
		m.head(Vector3(9.0 * w, 0, 0))
		m.hips(Vector3(0, 0.07 * absf(sin(s * 11.0)) * w, 0))
