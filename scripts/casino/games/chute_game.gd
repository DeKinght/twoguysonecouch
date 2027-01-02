class_name ChuteGame
extends CasinoGame
## Zsyp: zrzucasz mebel z góry, dwanaście razy odbija się od kołków w lewo albo w prawo i wpada do kosza. Środek trafia się często i oddaje połowę,
## brzeg płaci x24. Drogę losuje host, każdy może mieć w powietrzu MOST rzeczy naraz, a przy tablicy stoi do trzech osób.

const DX: float = 0.092                        ## odstęp kołków; te same liczby co w tools/furniture/kasyno_b.py
const DY: float = 0.098
const TOP: float = 2.00
const STEP: float = 0.165                      ## [s] od kołka do kołka
const LEAD: float = 0.30
const OUT: float = 0.115                       ## leci przed końcami kołków, więc może być większa od odstępu
const FALL: float = 0.30
const MOST: int = 3
const DROPS: Array = [["sofa_pastelowa", 0.17], ["fotel_uszak", 0.12], ["lodowka_retro", 0.085]]

var _air: Array[Dictionary] = []               ## {node, path, t, seat, row}
var _flash: Array[float] = []
var _lamps: Array[MeshInstance3D] = []
var _last_bin: int = -1
var _pull: Array[float] = [9.0, 9.0, 9.0]


func _init() -> void:
	super("zsyp")


func _ready() -> void:
	super()
	thing("zsyp")
	art("zsyp_tlo", Vector2(1.24, 1.62), Transform3D(Basis.IDENTITY, Vector3(0, 1.385, 0.0015)))
	art("zsyp_szyld", Vector2(1.20, 0.271), Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 2.52, 0.03)), 0.5)
	solid([[Vector3(0, 1.2, -0.03), Vector3(1.38, 2.4, 0.34)]])
	MiniSeat.make(self, Vector3(0, 1.2, 0.02), Vector3(1.36, 2.4, 0.3))
	for i in 13:
		_flash.append(0.0)
		var q := QuadMesh.new()
		q.size = Vector2(DX - 0.012, 0.25)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 0.95, 0.6, 0.0)
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = Vector3((i - 6) * DX, 0.71, 0.006)
		mi.visible = false
		add_child(mi)
		_lamps.append(mi)
		var pay: float = CasinoCatalog.CHUTE[i]                 # przed przegródkami, żeby nic nie zasłaniało liczb
		var tag: Label3D = label(Transform3D(Basis.IDENTITY, Vector3((i - 6) * DX, 0.672, 0.137)), 70 if pay == roundf(pay) else 54, Color("fff6d8"), 16)
		tag.text = CasinoCatalog.times(pay).trim_prefix("x").trim_prefix("0")


func lamp() -> float:
	return 0.2


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.0, -0.66, 0.66][seat], 0, 0.92))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 1.42, 2.55)).looking_at(Vector3(0, 1.17, 0), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 54.0


func shows_me() -> bool:
	return false


func hint() -> String:
	return "[Space]: drop furniture (up to %d at once)   [1]-[4]: bet   [E]: walk away" % MOST


func buttons() -> Array:
	return [{"id": "drop", "text": "Drop", "key": "Space", "off": _mine_in_air() >= MOST, "color": UITheme.HUD_GREEN}]


func _mine_in_air() -> int:
	return _air.filter(func(d: Dictionary) -> bool: return d["seat"] == me).size()


func click(what: Variant) -> void:
	if what == "drop" and _mine_in_air() < MOST and can_pay():
		ask(&"drop", [level])


func server_ask(seat: int, what: StringName, args: Array) -> void:
	if what != &"drop" or args.size() != 1 or _air.filter(func(d: Dictionary) -> bool: return d["seat"] == seat).size() >= MOST:
		return
	var bet: int = server_stake(seat, int(args[0]))
	if bet <= 0:
		return
	var peer: int = seats[seat]
	var path: int = CasinoCatalog.chute_path(rng)
	push(&"drop", [seat, path, int(args[0])])
	later(LEAD + CasinoCatalog.CHUTE_ROWS * STEP + FALL, func() -> void:
		var b: int = CasinoCatalog.chute_bin(path)
		push(&"land", [peer, b, bet, bank().server_pay(peer, bet, CasinoCatalog.CHUTE[b], id)]))


func on_push(what: StringName, args: Array) -> void:
	match what:
		&"drop":
			var seat: int = args[0]
			var box := Node3D.new()
			add_child(box)
			var m: Node3D = (load("res://assets/models/meble/%s.glb" % DROPS[seat][0]) as PackedScene).instantiate()
			box.add_child(m)
			var b: AABB = ItemCatalog.mesh_bounds(m, m)
			var k: float = float(DROPS[seat][1]) / b.size.x
			m.scale = Vector3.ONE * k
			m.position = -b.get_center() * k
			_air.append({"node": box, "path": args[1], "t": 0.0, "seat": seat, "row": -1})
			_pull[seat] = 0.0
			box.position = Vector3(0, 2.3, OUT)
			if local(seat) and int(args[2]) >= CasinoCatalog.ALL_IN:
				Couch.as_peer(seats[seat], func() -> void: level = 1)
			play("klapy", Vector3(0, 2.2, 0.1), -10.0, 1.2)
		&"land":
			_last_bin = args[1]
			_flash[args[1]] = 1.0
			play("kosz", Vector3((int(args[1]) - 6) * DX, 0.7, 0.1), -5.0, 1.15)
			celebrate(args[0], args[2], args[3], Vector3((int(args[1]) - 6) * DX, 1.0, 0.2))


func frame(delta: float) -> void:
	for i in 3:
		_pull[i] += delta
	for i in 13:
		if _flash[i] > 0.0:
			_flash[i] = move_toward(_flash[i], 0.0, delta * 0.7)
			_lamps[i].visible = _flash[i] > 0.0
			((_lamps[i].mesh as QuadMesh).material as StandardMaterial3D).albedo_color.a = _flash[i] * (0.45 + 0.35 * sin(_flash[i] * 40.0))
	for d: Dictionary in _air.duplicate():
		d["t"] += delta
		var node: Node3D = d["node"]
		if d["t"] > LEAD + CasinoCatalog.CHUTE_ROWS * STEP + FALL + 1.1:
			_air.erase(d)
			node.queue_free()
			continue
		node.position = _at(d["path"], d["t"])
		var row: int = clampi(floori((d["t"] - LEAD) / STEP), -1, 12)
		if row != d["row"]:
			d["row"] = row
			if row >= 0 and row < 12:
				play("kolek", node.position, -13.0, 1.5 - 0.045 * row)
		if row < 12 and row >= 0:
			node.rotation.z -= delta * (9.0 if int(d["path"]) >> row & 1 else -9.0)


## Gdzie jest rzecz po t sekundach: lej, dwanaście kołków, kosz.
func _at(path: int, t: float) -> Vector3:
	var z: float = OUT
	if t < LEAD:
		return Vector3(0, lerpf(2.34, TOP + 0.045, pow(t / LEAD, 2.0)), z)
	var u: float = (t - LEAD) / STEP
	var row: int = mini(floori(u), 12)
	var right: int = 0
	for k in mini(row, 12):
		right += path >> k & 1
	var x: float = (right - row * 0.5) * DX
	if row >= 12:
		var f: float = minf((t - LEAD - 12.0 * STEP) / FALL, 1.0)
		return Vector3(x, lerpf(TOP - 12.0 * DY + 0.045, 0.64, f * f) + 0.03 * sin(minf(maxf(t - LEAD - 12.0 * STEP - FALL, 0.0) * 9.0, PI)), z)
	var k: float = u - row
	var side: float = 0.5 if path >> row & 1 else -0.5
	return Vector3(x + side * DX * k, TOP + 0.045 - (row + k * k) * DY + 0.030 * sin(k * PI) * (1.0 - 0.4 * k), z)


func running() -> bool:
	return super() or not _air.is_empty()


func rows() -> Array:
	var out: Array = []
	var n: Array[int] = [1, 12, 66, 220, 495, 792, 924]
	for i in 7:
		out.append(["%s  (%s%%)" % [["Edge", "Second", "Third", "Fourth", "Fifth", "Sixth", "Middle"][i], String.num(n[i] * (2.0 if i < 6 else 1.0) / 40.96, 1 if i > 0 else 2)],
				CasinoCatalog.times(CasinoCatalog.CHUTE[i]), _last_bin == i or _last_bin == 12 - i])
	return out


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	var s: float = _pull[seat]
	var up: float = 1.0 - smoothstep(0.0, 0.18, s) + smoothstep(0.35, 0.8, s)
	m.hand(1, Vector3(0.20, lerpf(1.02, 1.36, clampf(up, 0.0, 1.0)), -0.40), 1.0, 0.0, 0.0)
	m.curl(1, 0.9)
	m.akimbo(0, 1.0)
	m.head(Vector3(12.0 - 26.0 * smoothstep(0.3, 2.2, s) * float(s < 3.5), 5.0 * sin(t * 0.8 + seat), 0))
	m.chest(Vector3(2.0, 0, 0))
