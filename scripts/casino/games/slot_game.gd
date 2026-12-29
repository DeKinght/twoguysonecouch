class_name SlotGame
extends CasinoGame
## Jednoręki bandyta: wajcha w dół, trzy bębny z naszymi gratami stają jeden po drugim. Trzy kanapy płacą x100.
## Gdy dwa pierwsze są takie same, trzeci kręci się dłużej. Bębny to wygięte paski z przesuwaną teksturą (beben.png, 20 pól).

const WINDOW := Vector3(0, 1.09, 0.212)        ## środek okna; bębny co REEL_GAP
const REEL_GAP: float = 0.145
const REEL_W: float = 0.124
const CELL: float = 0.110                      ## wysokość jednego pola [m]
const BEND: float = 0.30                       ## promień wygięcia paska
const SHOWN: float = 3.4                       ## tyle pól widać na pasku
const BLUR_FROM: float = 9.0                    ## od tylu pól na sekundę bęben jest rozmazany
const STOPS: Array[float] = [1.05, 1.65, 2.30]
const TENSION: float = 1.5                     ## o tyle później staje trzeci, gdy dwa pierwsze są takie same
const PULL: float = 0.34
const SHARP: Texture2D = preload("res://assets/textures/kasyno/beben.png")
const BLUR: Texture2D = preload("res://assets/textures/kasyno/beben_ruch.png")
enum { READY, SPIN, SHOW }

var phase: int = READY
var stops: Array[int] = [0, 10, 0]
var amount: int = 0
var won: int = 0
var _t: float = 9.0
var _from: Array[float] = [0.0, 10.0, 0.0]
var _mats: Array[StandardMaterial3D] = []
var _was: Array[float] = [0.0, 0.0, 0.0]
var _lever: Node3D
var _landed: int = 3
var _glow: float = 0.0
var _lamp: OmniLight3D


func _init() -> void:
	super("bandyta")


func _ready() -> void:
	super()
	thing("bandyta")
	_lever = thing("bandyta_wajcha")
	_lever.position = Vector3(0.36, 0.98, 0.02)
	MiniSeat.make(self, Vector3(0, 0.9, -0.01), Vector3(0.72, 1.8, 0.62), -1, true)
	art("bandyta_szyld", Vector2(0.56, 0.29), Transform3D(Basis.IDENTITY, Vector3(0, 1.53, 0.2865)), 0.3)
	art("bandyta_tabela", Vector2(0.56, 0.2516), Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.415, 0.2655)), 0.25)
	for i in 3:
		_reel((i - 1) * REEL_GAP)
	_shade()
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 1.45, 0.75)
	_lamp.light_color = Color("ffcf7a")
	_lamp.light_energy = 0.0
	_lamp.omni_range = 2.2
	add_child(_lamp)
	_roll()


## Cień u góry i u dołu okna: bębny wyglądają na okrągłe.
func _shade() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.26, 0.74, 1.0])
	g.colors = PackedColorArray([Color(0.08, 0.02, 0.06, 0.78), Color(0.08, 0.02, 0.06, 0.0), Color(0.08, 0.02, 0.06, 0.0), Color(0.08, 0.02, 0.06, 0.78)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 128
	t.fill_to = Vector2(0, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = t
	var q := QuadMesh.new()
	q.size = Vector2(REEL_GAP * 3.0 - 0.012, CELL * 3.0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = WINDOW + Vector3(0, 0, 0.003)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _reel(x: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 14
	var half: float = SHOWN * CELL * 0.5 / BEND
	for i in n:
		var a: float = lerpf(-half, half, float(i) / n)
		var b: float = lerpf(-half, half, float(i + 1) / n)
		for k: Array in [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]:
			var q: float = k[0]
			st.set_normal(Vector3(0, sin(q), cos(q)))
			st.set_uv(Vector2(k[1], -q * BEND / CELL / 20.0))
			st.add_vertex(Vector3(x + (k[1] - 0.5) * REEL_W, sin(q) * BEND, (cos(q) - 1.0) * BEND))
	var m: StandardMaterial3D = paper("beben", 0.15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	_mats.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = WINDOW
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# --- Gra ----------------------------------------------------------------------------------------------------------

func lamp() -> float:
	return 0.45


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-0.02, 0, 0.78))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-0.10, 1.38, 1.62)).looking_at(Vector3(0.02, 1.08, 0.2), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 46.0


func shows_me() -> bool:
	return false


func hint() -> String:
	return "[Space]: pull the lever   [1]-[4]: bet   [E]: walk away"


func can_stake() -> bool:
	return phase != SPIN


func buttons() -> Array:
	return [{"id": "pull", "text": "Pull", "key": "Space", "off": phase == SPIN, "color": UITheme.HUD_GREEN}]


func click(what: Variant) -> void:
	if what == "pull" and phase != SPIN and can_pay():
		ask(&"pull", [level])


func server_ask(seat: int, what: StringName, args: Array) -> void:
	if what != &"pull" or phase == SPIN or args.size() != 1:
		return
	var bet: int = server_stake(seat, int(args[0]))
	if bet <= 0:
		return
	var peer: int = seats[seat]
	var result: Array[int] = CasinoCatalog.slot_spin(rng)
	push(&"spin", [result, bet])
	later(_stop_time(2) + 0.25, func() -> void:
		push(&"show", [peer, bank().server_pay(peer, bet, CasinoCatalog.slot_pay(result), id)]))


func server_npc(who: int, bet: int) -> bool:
	if playing() or running():
		return false
	var result: Array[int] = CasinoCatalog.slot_spin(rng)
	push(&"spin", [result, bet])
	later(_stop_time(2) + 0.25, func() -> void: push(&"show", [who, roundi(bet * CasinoCatalog.slot_pay(result))]))
	return true


func on_push(what: StringName, args: Array) -> void:
	match what:
		&"spin":
			for i in 3:
				_from[i] = _pos(i)
			stops.assign(args[0])
			amount = args[1]
			phase = SPIN
			won = 0
			_t = 0.0
			_landed = 0
			glow.show_wins([])
			if level >= CasinoCatalog.ALL_IN:
				level = 1
			play("wajcha", _lever.position, -3.0)
			later(0.25, play.bind("beben", WINDOW, -8.0))
		&"show":
			phase = SHOW
			won = args[1]
			_glow = 1.0 if won > amount else 0.0
			glow.show_wins(_lucky() if won > 0 else [])
			if args[0] < 0:
				npc_done.emit(args[0], amount, won)
			celebrate(args[0], amount, won, Vector3(0, 1.75, 0.4))
			if won == 0:
				play("przegrana", WINDOW, -14.0)


func state() -> Array:
	return [stops]


func set_state(s: Array) -> void:
	stops.assign(s[0])
	_roll()


func left(_seat: int) -> void:
	if phase == SHOW:
		phase = READY


## Kiedy staje bęben i.
func _stop_time(i: int) -> float:
	var same: bool = CasinoCatalog.REEL[stops[0]] == CasinoCatalog.REEL[stops[1]]
	return PULL + STOPS[i] + (TENSION if i == 2 and same else 0.0)


## Pole na środku okna w tej chwili (ułamek = między polami); bęben jedzie w dół, na koniec lekko odbija.
func _pos(i: int) -> float:
	var end: float = _stop_time(i)
	var to: float = stops[i]
	if _t >= end + 0.25:
		return to
	if _t < PULL:
		return _from[i]
	if _t >= end:
		var s: float = (_t - end) / 0.25
		return to - 0.16 * sin(s * PI) * (1.0 - s)
	var turns: float = 20.0 * roundf((end - PULL) * 0.95) + 20.0
	var k: float = (_t - PULL) / (end - PULL)
	var ease_k: float = 1.0 - pow(1.0 - k, 1.35) if i == 2 and end > PULL + STOPS[2] + 0.1 else k
	return lerpf(to + turns + fposmod(_from[i] - to, 20.0), to, ease_k)


func _roll(delta: float = 0.0) -> void:
	for i in 3:
		var at: float = _pos(i)
		var fast: bool = delta > 0.0 and absf(at - _was[i]) / delta > BLUR_FROM and phase == SPIN
		_was[i] = at
		_mats[i].uv1_offset.y = (at + 0.5) / 20.0
		var face: Texture2D = BLUR if fast else SHARP
		if _mats[i].albedo_texture != face:
			_mats[i].albedo_texture = face
			_mats[i].emission_texture = face


## Bębny, które zapłaciły: przy trójce wszystkie, przy parze dwa takie same.
func _lucky() -> Array:
	var hit: Array = stops.map(func(i: int) -> int: return CasinoCatalog.REEL[i])
	var out: Array = []
	for i in 3:
		if hit.count(hit[i]) >= 2:
			out.append({"at": Transform3D(Basis.IDENTITY, WINDOW + Vector3((i - 1) * REEL_GAP, 0, 0.006)), "size": Vector2(REEL_W, CELL)})
	return out


func frame(delta: float) -> void:
	_t += delta
	_roll(delta)
	var down: float = smoothstep(0.0, PULL * 0.8, _t) * (1.0 - smoothstep(PULL * 1.1, PULL * 2.6, _t))
	_lever.rotation.x = 1.25 * down
	if phase == SPIN and _landed < 3 and _t >= _stop_time(_landed):
		play("beben_stop", WINDOW + Vector3((_landed - 1) * REEL_GAP, 0, 0), -4.0, 1.0 + 0.06 * _landed)
		_landed += 1
		if _landed == 2 and CasinoCatalog.REEL[stops[0]] == CasinoCatalog.REEL[stops[1]]:
			play("napiecie", WINDOW, -8.0)
	_glow = move_toward(_glow, 0.0, delta * 0.4)
	_lamp.light_energy = _glow * (1.4 + 1.0 * sin(_t * 26.0))


func running() -> bool:
	return super() or _t < 8.0


func rows() -> Array:
	var hit: Array = stops.map(func(i: int) -> int: return CasinoCatalog.REEL[i]) if phase == SHOW and won > 0 else [-1, -2, -3]
	var out: Array = []
	for i in 5:
		out.append(["3x %s" % CasinoCatalog.SYMBOLS[i], CasinoCatalog.times(CasinoCatalog.SLOT_THREE[i]), hit.count(i) == 3])
	for i in 4:
		out.append(["2x %s" % CasinoCatalog.SYMBOLS[i], CasinoCatalog.times(CasinoCatalog.SLOT_TWO[i]), hit.count(i) == 2])
	return out


func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	var down: float = smoothstep(0.0, PULL * 0.8, _t) * (1.0 - smoothstep(PULL * 1.1, PULL * 2.6, _t))
	var joy: float = _glow
	m.hand(1, Vector3(0.36, lerpf(1.28, 0.98, down), lerpf(-0.60, -0.34, down)), 1.0, 0.0, 0.0)
	m.curl(1, 0.8)
	m.hand(0, Vector3(-0.17, 0.84 + 0.35 * joy + 0.05 * joy * sin(t * 14.0), -0.42), 1.0, 0.0, 0.0)
	m.curl(0, 0.3 + 0.6 * joy)
	m.chest(Vector3(-6.0 - 8.0 * down, -8.0 * down, 0))
	m.head(Vector3(2.0 + 6.0 * joy, 0, 3.0 * sin(t * 1.3)))
