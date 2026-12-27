class_name WeighGame
extends CasinoGame
## Cięższe czy lżejsze: na mosiężnej wadze leży grat, zgadujesz, czy następny waży więcej. Trafione typy się mnożą, kasę bierzesz, kiedy chcesz.
## Rzeczy są z CasinoCatalog.WEIGHTS, każda wypada tak samo często; taki sam grat = ważymy jeszcze raz.

const PIVOT := Vector3(0, 1.86, 0)
const ARM: float = 0.62
enum { READY, PLAY, DROP, OVER }

var phase: int = READY
var thing_no: int = 6
var next_no: int = -1
var mult: float = 1.0
var streak: int = 0
var amount: int = 0
var peer_in: int = 0
var _beam: Node3D
var _pans: Array[Node3D] = []
var _items: Array = [null, null]
var _tags: Array[Label3D] = []
var _t: float = 9.0
var _tilt: float = 0.0


func _init() -> void:
	super("ciezsze")


func _ready() -> void:
	super()
	thing("waga_stojak")
	_beam = thing("waga_belka")
	_beam.position = PIVOT
	for i in 2:
		_pans.append(thing("waga_szala"))
		_tags.append(label(Transform3D.IDENTITY, 74, Color.WHITE, 22))
	MiniSeat.make(self, Vector3(0, 1.1, 0), Vector3(1.6, 2.1, 0.7))
	solid([[Vector3(0, 0.36, 0), Vector3(1.44, 0.72, 0.68)]])
	_put(0, thing_no)
	_balance(0.0)


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.98))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.10, 1.62, 2.05)).looking_at(Vector3(0, 1.38, 0), Vector3.UP)


func shows_me() -> bool:
	return false


func chance(up: bool) -> float:
	return CasinoCatalog.weigh_chance(thing_no, up)


func pays(up: bool) -> float:
	return CasinoCatalog.weigh_next(mult, chance(up), streak == 0) if chance(up) > 0.0 else 0.0


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	match what:
		&"start":
			if phase == READY and args.size() == 1:
				var bet: int = server_stake(seat, int(args[0]))
				if bet > 0:   # pierwszy grat nigdy nie jest skrajny, żeby oba typy miały sens
					push(&"start", [1 + rng.randi() % (CasinoCatalog.WEIGHTS.size() - 2), bet, seats[seat]])
		&"guess":
			if phase == PLAY and args.size() == 1 and args[0] is bool and chance(args[0]) > 0.0:
				var up: bool = args[0]
				var n: int = rng.randi() % CasinoCatalog.WEIGHTS.size()
				var res: int = 0 if n == thing_no else (1 if (n > thing_no) == up else -1)
				push(&"drop", [n, res, pays(up) if res > 0 else mult])
				later(1.5, func() -> void:
					if phase != DROP:
						return
					if res < 0:
						push(&"lost")
						bank().server_pay(peer_in, amount, 0.0, id)
						later(1.6, func() -> void: push(&"ready"))
					else:
						push(&"next", [res])
						if seat_of(peer_in) < 0:
							_server_cash())
		&"cash":
			if phase == PLAY and streak > 0:
				_server_cash()


func _server_cash() -> void:
	push(&"cash", [bank().server_pay(peer_in, amount, mult, id)])
	later(1.8, func() -> void: push(&"ready"))


func server_gone(peer: int, _seat: int) -> void:
	if phase == PLAY and peer == peer_in:
		if streak == 0:
			bank().server_refund(peer, amount, id)
			push(&"ready")
		else:
			_server_cash()


func state() -> Array:
	return [phase if phase != DROP else PLAY, thing_no, mult, streak, amount, peer_in]


func set_state(s: Array) -> void:
	phase = s[0]
	thing_no = s[1]
	mult = s[2]
	streak = s[3]
	amount = s[4]
	peer_in = s[5]
	_put(0, thing_no)


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	_t = 0.0
	match what:
		&"start":
			thing_no = args[0]
			amount = args[1]
			peer_in = args[2]
			mult = 1.0
			streak = 0
			phase = PLAY
			if level >= CasinoCatalog.ALL_IN:
				level = 1
			_put(1, -1)
			_put(0, thing_no)
			play("waga", PIVOT, -8.0)
		&"drop":
			phase = DROP
			next_no = args[0]
			mult = args[2]
			_put(1, next_no)
			later(0.42, play.bind("waga", PIVOT, -4.0, clampf(1.3 - 0.05 * next_no, 0.6, 1.3)))
		&"next":
			phase = PLAY
			if args[0] == 0:
				say("Tyle samo! Ważymy jeszcze raz, stawka czeka.", "CartoonPanel")
			else:
				streak += 1
				play("wygrana", PIVOT, -14.0, 1.0 + 0.06 * streak)
			thing_no = next_no
			_put(1, -1)
			_put(0, thing_no)
		&"lost":
			phase = OVER
			play("przegrana", PIVOT, -6.0)
			if me >= 0:
				hud.pop("ZA %s!" % ("CIĘŻKIE" if next_no > thing_no else "LEKKIE"), UITheme.HUD_RED)
		&"cash":
			phase = OVER
			celebrate(peer_in, amount, args[0], PIVOT)
		&"ready":
			phase = READY


func _put(side: int, n: int) -> void:
	if _items[side] != null:
		_items[side].queue_free()
		_items[side] = null
	_tags[side].text = ""
	if n < 0:
		return
	var q: Array = CasinoCatalog.WEIGHTS[n]
	var box := Node3D.new()
	add_child(box)
	var m: Node3D = (load("res://assets/models/%s.glb" % q[2]) as PackedScene).instantiate()
	box.add_child(m)
	var b: AABB = ItemCatalog.mesh_bounds(m, m)
	var k: float = minf(0.30 / maxf(b.size.x, b.size.z), 0.36 / b.size.y) * lerpf(0.72, 1.0, n / 12.0)
	m.scale = Vector3.ONE * k
	m.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * k
	_items[side] = box
	_tags[side].text = "%s\n%s kg" % [q[0], str(q[1]).replace(".", ",").trim_suffix(",0")]


func _balance(delta: float) -> void:
	var goal: float = 0.17
	if _items[1] != null:
		var on: bool = _t > 0.40
		goal = 0.17 if not on or next_no < thing_no else (-0.17 if next_no > thing_no else 0.0)
	_tilt = lerpf(_tilt, goal, 1.0 - exp(-7.0 * delta)) if delta > 0.0 else goal
	_beam.rotation.z = _tilt
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var hook: Vector3 = PIVOT + Vector3(s * ARM * cos(_tilt), s * ARM * sin(_tilt), 0)
		_pans[i].position = hook
		if _items[i] != null:
			var fall: float = pow(clampf(1.0 - _t / 0.40, 0.0, 1.0), 2.0) * 0.7 if i == 1 else 0.0
			_items[i].position = hook + Vector3(0, -0.604 + fall, 0)
			_items[i].rotation.y = 0.35 * s
		_tags[i].position = hook + Vector3(0, -0.74, 0.16)


func frame(delta: float) -> void:
	_t += delta
	_balance(delta)


# --- Grający ------------------------------------------------------------------------------------------------------

func can_stake() -> bool:
	return phase == READY


func buttons() -> Array:
	if phase == READY:
		return [{"id": "start", "text": "Ważymy", "key": "Spacja", "color": UITheme.HUD_GREEN}]
	if phase != PLAY:
		return []
	var out: Array = []
	for up: bool in [false, true]:
		out.append({"id": "up" if up else "down", "text": "%s %s" % ["Cięższe" if up else "Lżejsze", CasinoCatalog.times(pays(up)) if chance(up) > 0.0 else ""], "key": "D" if up else "A", "off": chance(up) <= 0.0, "color": UITheme.HUD_YELLOW})
	out.append({"id": "cash", "text": "Biorę %s zł" % CasinoCatalog.money(worth(amount, mult)), "key": "Spacja", "color": UITheme.HUD_GREEN, "off": streak == 0})
	return out


func click(what: Variant) -> void:
	match what:
		"start":
			if can_pay():
				ask(&"start", [level])
		"up", "down":
			ask(&"guess", [what == "up"])
		"cash":
			ask(&"cash")


func key(event: InputEvent) -> bool:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and phase == PLAY and k.physical_keycode in [KEY_A, KEY_D]:
		click("up" if k.physical_keycode == KEY_D else "down")
		return true
	return super(event)


func hint() -> String:
	return "[A]: lżejsze   [D]: cięższe   [Spacja]: start / bierz kasę   [E]: odejdź"


func rows() -> Array:
	var out: Array = []
	for i in range(12, -1, -1):
		var q: Array = CasinoCatalog.WEIGHTS[i]
		out.append([q[0], "%s kg" % str(q[1]).replace(".", ",").trim_suffix(",0"), i == thing_no and phase != READY])
	return out


func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	m.hand(0, Vector3(-0.16, 1.02, -0.22), 1.0, 0.0, 0.0)
	m.hand(1, Vector3(0.05, 1.10, -0.23), 1.0, 0.0, 0.0)
	m.curl(1, 0.7)
	m.head(Vector3(5.0, 16.0 * sin(t * 1.1), 5.0))
