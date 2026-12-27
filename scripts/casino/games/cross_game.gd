class_name CrossGame
extends CasinoGame
## Babcia na pasach: grający w chustce i z torebką naprawdę skacze przez dziesięć pasów pędzących aut. Każdy pas podnosi mnożnik, kasę można wziąć
## na każdym. Potrącenie = ragdoll i po stawce. Po każdej wygranej auta jadą szybciej, aż do końca dnia.
##
## Gra zręcznościowa: auta wynikają z ziarna i czasu, a o potrąceniu decyduje komputer grającego (on widzi, czy zdążył).

const LANE: float = 0.56
const CURB: float = 0.10
const HOP: float = 0.24
const HALF: float = 0.31                       ## pół długości auta
const BODY: float = 0.17                       ## pół szerokości babci
const EDGE_X: float = 1.85
const CARS: Array[String] = ["taxi", "maluch", "garbus", "policja", "lodziarnia", "karetka", "sedan", "hotrod", "szkolny", "gruz"]
enum { READY, RUN, OVER }

var phase: int = READY
var lane: int = 0                              ## 0 = krawężnik, 1-10 pasy
var t: float = 0.0                             ## czas aut
var hop_t: float = 9.0
var fast: int = 0
var amount: int = 0
var peer_in: int = 0
var _day: int = -1
var _rules: Array = []                         ## [prędkość, odstęp s, przesunięcie s, kierunek]
var _cars: Array = []
var _worn: Array = []                          ## [węzeł, przyczepienie]


func _init() -> void:
	super("babcia")


func _ready() -> void:
	super()
	thing("babcia_ulica")
	art("babcia_jezdnia", Vector2(3.24, LANE * 10.0), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.038, -LANE * 5.0)))
	art("babcia_znak", Vector2(0.52, 0.52), Transform3D(Basis.IDENTITY, Vector3(-1.55, 1.62, 0.61)), 0.2, true)
	art("babcia_szyld", Vector2(3.16, 0.38), Transform3D(Basis.IDENTITY, Vector3(0, 1.75, -LANE * 10.0 - 0.475)), 0.5)
	solid([[Vector3(0, 0.05, 0.4), Vector3(4.1, 0.1, 0.8)], [Vector3(0, 0.05, -6.0), Vector3(4.1, 0.1, 0.8)], [Vector3(0, 0.018, -2.8), Vector3(3.4, 0.036, 5.6)],
			[Vector3(-1.83, 0.48, -2.8), Vector3(0.42, 0.96, 5.6)], [Vector3(1.83, 0.48, -2.8), Vector3(0.42, 0.96, 5.6)]])
	MiniSeat.make(self, Vector3(-1.55, 1.0, 0.58), Vector3(0.6, 1.9, 0.3))
	MiniSeat.make(self, Vector3(0, 0.03, -0.25), Vector3(3.0, 0.08, 0.6))
	for i in 10:
		var pair: Array = []
		for k in 2:
			var box := Node3D.new()
			add_child(box)
			var m: Node3D = (load("res://assets/models/npc_cars/%s.glb" % CARS[(i * 3 + k * 5) % CARS.size()]) as PackedScene).instantiate()
			box.add_child(m)
			var b: AABB = ItemCatalog.mesh_bounds(m, m)
			var s: float = HALF * 2.0 / b.size.z
			m.scale = Vector3.ONE * s
			m.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * s
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				mi.visibility_range_end = 18.0
			pair.append(box)
		_cars.append(pair)
	_plan(1, 0)
	_drive()


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, CURB if lane == 0 or lane > 10 else 0.04, 0.42 if lane == 0 else -LANE * (lane - 0.5)))


func view(_seat: int) -> Transform3D:
	var z: float = spot(0).origin.z
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 2.15, z + 2.05)).looking_at(Vector3(0, 0.35, z - 0.85), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 58.0


func mult() -> float:
	return CasinoCatalog.road_pay(mini(lane, 10))


# --- Auta ---------------------------------------------------------------------------------------------------------

func _plan(seed_value: int, p_fast: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var k: float = pow(1.07, p_fast)
	_rules.clear()
	for i in 10:
		_rules.append([r.randf_range(1.7, 2.5) * k, r.randf_range(1.75, 2.35) / k, r.randf() * 5.0, 1.0 if i % 2 == 0 else -1.0])


## Gdzie jest auto k na pasie i (0-9); poza bramami = schowane.
func _car_x(i: int, k: int) -> float:
	var q: Array = _rules[i]
	return float(q[3]) * (-EDGE_X + float(q[0]) * (fposmod(t + float(q[2]), float(q[1])) + k * float(q[1])))


func _drive() -> void:
	for i in 10:
		for k in 2:
			var x: float = _car_x(i, k)
			var c: Node3D = _cars[i][k]
			var show_: float = smoothstep(EDGE_X, EDGE_X - 0.22, absf(x))
			c.visible = show_ > 0.02
			c.position = Vector3(x, 0.04, -LANE * (i + 0.5))
			c.rotation.y = PI * 0.5 * float(_rules[i][3])
			c.scale = Vector3(1, 1, maxf(show_, 0.02))


func _hit() -> bool:
	if lane < 1 or lane > 10 or hop_t < HOP * 0.7:
		return false
	return absf(_car_x(lane - 1, 0)) < HALF + BODY or absf(_car_x(lane - 1, 1)) < HALF + BODY


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	match what:
		&"start":
			if phase != READY or args.size() != 1:
				return
			if bank().day != _day:
				_day = bank().day
				fast = 0
			var bet: int = server_stake(seat, int(args[0]))
			if bet > 0:
				push(&"start", [bet, seats[seat], rng.randi(), fast])
		&"hop":
			if phase == RUN and hop_t > HOP * 0.8:
				push(&"hop", [lane + 1])
				if lane >= 10:
					_server_cash()
		&"hit":
			if phase == RUN:
				_server_over(0)
		&"cash":
			if phase == RUN and lane > 0:
				_server_cash()


func _server_cash() -> void:
	fast += 1
	_server_over(bank().server_pay(peer_in, amount, mult(), id))


func _server_over(won: int) -> void:
	push(&"over", [won])
	later(2.4, func() -> void: push(&"ready"))


func server_gone(peer: int, _seat: int) -> void:
	if phase == RUN and peer == peer_in:
		if lane == 0:
			bank().server_refund(peer, amount, id)
			push(&"ready")
		else:
			_server_cash()


func state() -> Array:
	return [fast]


func set_state(s: Array) -> void:
	fast = s[0]


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"start":
			amount = args[0]
			peer_in = args[1]
			fast = args[3]
			_plan(args[2], fast)
			lane = 0
			phase = RUN
			if level == CasinoCatalog.ALL_IN:
				level = 1
			play("klakson", Vector3(0, 0.5, -1.5), -10.0)
		&"hop":
			lane = args[0]
			hop_t = 0.0
			play("tup", spot(0).origin, -10.0, 1.5)
			if randf() < 0.35:
				play("klakson", spot(0).origin + Vector3(1.2, 0.3, 0), -14.0, randf_range(0.8, 1.4))
		&"over":
			phase = OVER
			if args[0] > 0:
				celebrate(peer_in, amount, args[0], spot(0).origin + Vector3(0, 1.5, 0))
			else:
				play("stuk", spot(0).origin, 2.0)
				GearFx.word(get_tree(), "ŁUP!", to_global(spot(0).origin + Vector3(0, 1.1, 0)), UITheme.HUD_RED)
		&"ready":
			phase = READY
			lane = 0


func frame(delta: float) -> void:
	hop_t += delta
	t += delta * (0.35 if phase == OVER else 1.0)
	_drive()
	if randf() < delta * 1.2:
		play("przejazd", Vector3(randf_range(-1, 1), 0.3, -LANE * randf_range(0.5, 9.5)), -16.0, randf_range(0.9, 1.3))
	for w: Array in _worn:
		if hands[0] != null and is_instance_valid(w[0]):
			w[0].global_transform = hands[0].place(w[1])
	if me >= 0 and phase == RUN and _hit():
		var away: float = float(_rules[lane - 1][3])
		var p: Player = Net.get_player(multiplayer.get_unique_id())
		ask(&"hit")
		phase = OVER
		p.knock_down(Vector3(away * 4.5, 3.2, 1.6), 2.6)


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	var fx: EmoteFx = hands[seat]
	var head: Transform3D = fx.model.bone_transform(fx.model.bone_name("Head"), true)
	for q: Array in [["chustka", fx.model.bone_name("Head"), Vector3(0, head.origin.y + 0.15, 0)], ["torebka", fx.hand_rest("L")["bone"], fx.hand_rest("L")["knuckle"] + Vector3(0, -0.06, 0)]]:
		var n: Node3D = thing(q[0], fx)
		_worn.append([n, fx.attach(q[1], Transform3D(Basis.IDENTITY, q[2]))])


func left(_seat: int) -> void:
	_worn.clear()


# --- Grający ------------------------------------------------------------------------------------------------------

func can_stake() -> bool:
	return phase == READY


func buttons() -> Array:
	if phase == READY:
		return [{"id": "start", "text": "Na pasy!", "key": "Spacja", "color": UITheme.HUD_GREEN}]
	if phase == RUN:
		return [{"id": "hop", "text": "Skok", "key": "W"}, {"id": "cash", "text": "Biorę %s zł" % CasinoCatalog.money(worth(amount, mult())), "key": "Spacja", "color": UITheme.HUD_GREEN, "off": lane == 0}]
	return []


func click(what: Variant) -> void:
	match what:
		"start":
			if can_pay():
				ask(&"start", [level])
		"hop":
			if phase == RUN and hop_t > HOP:
				ask(&"hop")
		"cash":
			ask(&"cash")


func key(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode in [KEY_W, KEY_UP]:
		click("hop")
		return true
	return super(event)


func hint() -> String:
	return "[W]: skok na następny pas   [Spacja]: start / bierz kasę   [E]: odejdź"


func rows() -> Array:
	var out: Array = []
	for n in range(10, 0, -1):
		out.append(["%d. pas" % n, CasinoCatalog.times(CasinoCatalog.road_pay(n)), n == lane])
	return out


func pose(m: WorkerMotion, time: float, _seat: int) -> void:
	var k: float = clampf(hop_t / HOP, 0.0, 1.0)
	var up: float = sin(k * PI)
	m.hips(Vector3(0, 0.20 * up - 0.05, 0))
	for i in 2:
		m.foot(i, Vector3(0, 0.22 * up, 0.10 * up * (1.0 if i == 0 else -1.0)), 12.0 * up, 0.0, up)
	m.hand(0, Vector3(-0.34, 0.66 + 0.25 * up, -0.14), 1.0, 0.0, 0.0)
	m.curl(0, 0.9)
	m.hand(1, Vector3(0.24, 0.95 + 0.3 * up, -0.30), 1.0, 0.0, 0.0)
	m.chest(Vector3(-14.0, 0, 3.0 * sin(time * 2.0)))
	m.head(Vector3(4.0, 34.0 * sin(time * 2.6) * float(phase == RUN), 0))
