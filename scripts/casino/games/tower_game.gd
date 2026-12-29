class_name TowerGame
extends CasinoGame
## Czwarte bez windy: domek dla lalek, na każdym piętrze kilkoro drzwi, za jednymi Teściowa. Dobre drzwi = kanapa jedzie piętro wyżej i mnożnik rośnie,
## złe = zjeżdża na parter. Im mniej drzwi na piętrze, tym większe ryzyko i wypłata (CasinoCatalog.TOWER).

const BASE: float = 0.42
const FLOOR: float = 0.235
enum { READY, PLAY, OVER }

var phase: int = READY
var hard: int = 0
var path: Array[int] = []                      ## wybrane drzwi, piętro po piętrze
var amount: int = 0
var peer_in: int = 0
var _doors: Array = []                         ## [piętro][drzwi] -> skrzydło
var _rows: Node3D
var _sofa: Node3D
var _goal := Vector3.ZERO
var _t: float = 9.0
var _fall: float = -1.0
var _witch: MeshInstance3D
var _bad := Vector2i(-1, -1)


func _init() -> void:
	super("czwarte")


func _ready() -> void:
	super()
	thing("czwarte")
	art("czwarte_tlo", Vector2(1.20, 1.88), Transform3D(Basis.IDENTITY, Vector3(0, BASE + 0.94, -0.118)))
	art("czwarte_szyld", Vector2(1.16, 0.261), Transform3D(Basis.IDENTITY, Vector3(0, 2.83, 0.0)), 0.4)
	_witch = art("tesciowa", Vector2(0.19, 0.19), Transform3D.IDENTITY, 0.35, true)
	_witch.visible = false
	_sofa = Node3D.new()
	add_child(_sofa)
	var m: Node3D = thing("zlota_kanapa", _sofa)
	m.scale = Vector3.ONE * 0.10
	solid([[Vector3(0, 1.2, -0.04), Vector3(1.40, 2.4, 0.44)]])
	MiniSeat.make(self, Vector3(0, 1.2, 0.02), Vector3(1.36, 2.4, 0.44))
	_build()


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0, 1.0))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 1.50, 2.45)).looking_at(Vector3(0, 1.26, 0), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 54.0


func shows_me() -> bool:
	return false


func floors() -> int:
	return CasinoCatalog.TOWER[hard]["floors"]


func doors() -> int:
	return CasinoCatalog.TOWER[hard]["doors"]


func _door_at(f: int, j: int) -> Vector3:
	return Vector3((j - (doors() - 1) * 0.5) * [0.27, 0.35, 0.46][hard], BASE + f * FLOOR + 0.002, -0.095)


func _build() -> void:
	if _rows != null:
		_rows.queue_free()
	_rows = Node3D.new()
	add_child(_rows)
	_doors.clear()
	for f in floors():
		var row: Array = []
		for j in doors():
			var frame_: Node3D = thing("oscieznica", _rows)
			frame_.position = _door_at(f, j) - Vector3(0.06, 0, 0)
			var leaf: Node3D = thing("drzwiczki", _rows)
			leaf.position = frame_.position + Vector3(0, 0, 0.004)
			row.append(leaf)
		_doors.append(row)
	_home()


func _home() -> void:
	_goal = Vector3(-0.42, BASE + 0.002, 0.13)
	_sofa.position = _goal
	_sofa.rotation = Vector3.ZERO


func mult(extra: int = 0) -> float:
	return CasinoCatalog.tower_pay(hard, path.size() + extra)


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	match what:
		&"hard":
			if phase == READY and args.size() == 1:
				push(&"hard", [clampi(int(args[0]), 0, 2)])
		&"start":
			if phase == READY and args.size() == 1:
				var bet: int = server_stake(seat, int(args[0]))
				if bet > 0:
					push(&"start", [bet, seats[seat]])
		&"door":
			if phase != PLAY or args.size() != 1 or int(args[0]) < 0 or int(args[0]) >= doors() or _t < 0.55:
				return
			var bad: int = rng.randi() % doors()
			push(&"door", [int(args[0]), bad])
			if bad == int(args[0]):
				bank().server_pay(peer_in, amount, 0.0, id)
				_server_reset(3.2)
			elif path.size() >= floors():
				_server_cash()
		&"cash":
			if phase == PLAY and not path.is_empty():
				_server_cash()


func _server_cash() -> void:
	push(&"cash", [bank().server_pay(peer_in, amount, mult(), id)])
	_server_reset(2.6)


func _server_reset(sec: float) -> void:
	later(sec, func() -> void: push(&"ready"))


func server_gone(peer: int, _seat: int) -> void:
	if phase == PLAY and peer == peer_in:
		if path.is_empty():
			bank().server_refund(peer, amount, id)
			push(&"ready")
		else:
			_server_cash()


func state() -> Array:
	return [hard, phase, path, amount, peer_in]


func set_state(s: Array) -> void:
	hard = s[0]
	_build()
	phase = s[1]
	path.assign(s[2])
	amount = s[3]
	peer_in = s[4]


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"hard":
			hard = args[0]
			_build()
			play("tak", Vector3(0, 1.2, 0), -10.0)
		&"start":
			amount = args[0]
			peer_in = args[1]
			path.clear()
			phase = PLAY
			_t = 1.0
			if level >= CasinoCatalog.ALL_IN:
				level = 1
			play("ding", Vector3(0, 1.2, 0), -10.0, 1.2)
		&"door":
			var f: int = path.size()
			_t = 0.0
			play("drzwi", _door_at(f, args[0]), -7.0, 1.3)
			if args[0] == args[1]:
				phase = OVER
				_bad = Vector2i(f, args[0])
				_witch.position = _door_at(f, args[0]) + Vector3(0, 0.10, 0.02)
				_fall = 0.0
				later(0.2, play.bind("tesciowa", _witch.position, 0.0))
				later(1.25, play.bind("kosz", Vector3(0, BASE, 0), 0.0))
				if me >= 0:
					hud.pop("THE MOTHER-IN-LAW!", UITheme.HUD_RED)
				return
			path.append(args[0])
			_goal = _door_at(mini(f + 1, 7), 0) * Vector3(0, 1, 0) + Vector3(_door_at(f, args[0]).x, 0, 0.13) if f + 1 < floors() else Vector3(_door_at(f, args[0]).x, BASE + f * FLOOR + 0.002, 0.13)
			later(0.35, play.bind("tup", _goal, -6.0, 1.3))
		&"cash":
			phase = OVER
			celebrate(peer_in, amount, args[0], _sofa.position + Vector3(0, 0.2, 0.1))
		&"ready":
			phase = READY
			path.clear()
			_fall = -1.0
			_bad = Vector2i(-1, -1)
			_witch.visible = false
			for row: Array in _doors:
				for leaf: Node3D in row:
					leaf.rotation.y = 0.0
			_home()


func frame(delta: float) -> void:
	_t += delta
	for f in _doors.size():
		for j in _doors[f].size():
			var open: bool = f < path.size() and path[f] == j or _bad == Vector2i(f, j)
			var leaf: Node3D = _doors[f][j]
			leaf.rotation.y = lerpf(leaf.rotation.y, -1.9 if open else 0.0, 1.0 - exp(-9.0 * delta))
	if _fall >= 0.0:
		_fall += delta
		_witch.visible = _fall > 0.15
		var k: float = smoothstep(0.15, 0.4, _fall)
		_witch.scale = Vector3.ONE * lerpf(0.3, 1.5, k)
		_witch.position.z = -0.08 + 0.26 * k
		_witch.rotation.z = 0.12 * sin(_fall * 16.0)
		if _fall > 0.45:
			var g: float = _fall - 0.45
			_sofa.position = Vector3(_sofa.position.x, maxf(_sofa.position.y - 3.4 * g * delta * 2.0, BASE + 0.002), 0.16)
			if _sofa.position.y > BASE + 0.01:
				_sofa.rotation.z += 9.0 * delta
			else:
				_sofa.rotation.z = lerp_angle(_sofa.rotation.z, PI, 1.0 - exp(-10.0 * delta))
	else:
		var hop: float = sin(clampf((_t - 0.25) / 0.45, 0.0, 1.0) * PI) * 0.07
		if _t > 0.25:
			var flat: Vector3 = _sofa.position.lerp(_goal, 1.0 - exp(-10.0 * delta))
			_sofa.position = flat
			_sofa.rotation.z = hop * 3.0


func running() -> bool:
	return super() or phase == OVER


# --- Grający ------------------------------------------------------------------------------------------------------

func targets() -> Array:
	if phase != PLAY or path.size() >= floors():
		return []
	return range(doors()).map(func(j: int) -> Array: return [j, _door_at(path.size(), j) + Vector3(0, 0.09, 0), 62.0])


func field(what: Variant) -> Dictionary:
	if not what is int or phase != PLAY or path.size() >= floors():
		return {}
	return {"at": Transform3D(Basis.IDENTITY, _door_at(path.size(), what) + Vector3(0, 0.091, 0.018)), "size": Vector2(0.138, 0.192)}


func hover_text(what: Variant) -> String:
	return "This door: %s" % CasinoCatalog.times(mult(1)) if what is int else ""


func can_stake() -> bool:
	return phase == READY


func buttons() -> Array:
	if phase == READY:
		var out: Array = []
		for i in 3:
			out.append({"id": "h%d" % i, "text": "%s: %d doors" % [CasinoCatalog.TOWER[i]["name"], CasinoCatalog.TOWER[i]["doors"]], "color": UITheme.HUD_YELLOW if i == hard else Color("fff6e2")})
		out.append({"id": "start", "text": "Carry It In", "key": "Space", "color": UITheme.HUD_GREEN})
		return out
	if phase == PLAY:
		return [{"id": "cash", "text": "Take $%s" % CasinoCatalog.money(worth(amount, mult())), "key": "Space", "color": UITheme.HUD_GREEN, "off": path.is_empty()}]
	return []


func click(what: Variant) -> void:
	if what is int:
		ask(&"door", [what])
	elif what == "start":
		if can_pay():
			ask(&"start", [level])
	elif what == "cash":
		ask(&"cash")
	else:
		ask(&"hard", [int(String(what).right(1))])


func paint(h: CasinoHud) -> void:
	if phase != PLAY or path.size() >= floors():     # strzałki przy piętrze, na którym wybierasz
		return
	var c: Camera3D = get_viewport().get_camera_3d()
	for s in 2:
		var p: Vector2 = c.unproject_position(to_global(Vector3(-0.66 if s == 0 else 0.66, _door_at(path.size(), 0).y + 0.09, 0.1)))
		var d: float = (1.0 if s == 0 else -1.0) * (26.0 + 5.0 * sin(Time.get_ticks_msec() * 0.008))
		h.box("etykieta", Rect2(p.x + d - 24, p.y - 24, 48, 46), CasinoHud.GOLD)
		h.write("›" if s == 0 else "‹", p + Vector2(d, -5), 44, UITheme.MENU_INK, 0, 900)


func rows() -> Array:
	var out: Array = []
	for f in range(floors(), 0, -1):
		out.append(["floor %d" % f, CasinoCatalog.times(CasinoCatalog.tower_pay(hard, f)), f == path.size()])
	return out


func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	var bad: float = float(phase == OVER and _fall >= 0.0)
	m.hand(1, Vector3(0.16, 1.18 + 0.02 * sin(t * 2.0), -0.44).lerp(Vector3(0.17, 1.48, 0.0), bad), 1.0, 0.0, 0.0)
	m.point(1, 1.0 - bad)
	m.hand(0, Vector3(-0.17, 1.48, 0.0), bad, 0.0, 0.0)
	m.head(Vector3(6.0 - 14.0 * bad, 8.0 * sin(t * 5.0) * bad, 0))
