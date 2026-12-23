extends Node3D
## Czy ładunek przeżywa jazdę: pełna paka, rozpędzanie, zakręty, krawężniki, poślizg, hamowanie i cofanie. Rzeczy mają
## zostać w środku prawie całe, auto ma się rozpędzić, a uderzenie w mur ma szkodzić. Uruchomienie:
##   godot --headless --path . --fixed-fps 60 res://tools/preview/cargo_check.tscn

const LOADS: Array = [
	["m_automat", "m_jednorozec", "pudlo", "m_drukarka", "m_wazon"],
	["m_kanapa", "m_lodowka", "pudlo", "pudlo", "telewizor_stary", "m_krzeslo"],
	["m_lampa", "m_krzeslo", "m_pralka", "m_wazon", "m_lampa", "komputer"],
]

var bad: int = 0
var van: Van
var items: Array[Grabbable] = []
var out: float = -9.0
var top: float = 0.0


func _ready() -> void:
	_block(Vector3(0, -0.5, 0), Vector3(3000, 1, 3000))
	for i in 60:
		_block(Vector3(0, 0.03, 60 + i * 41.0), Vector3(600, 0.12, 1.2))
	for i in LOADS.size():
		await _load(LOADS[i], i + 1)
		for leg: Array in [[8, 1, 0], [3, 1, 0.6], [3, 1, -0.6], [2.5, -1, 0], [6, 1, 0], [3, 1, 1, true], [3, -1, 0], [4, -1, 0.5]]:
			await _drive(leg[0], leg[1], leg[2], leg.size() > 3)
		var left: Array = items.filter(func(g: Variant) -> bool: return is_instance_valid(g))
		_check("ładunek %d: nic nie wypadło (najdalej %.2f m od ściany)" % [i + 1, -out], left.size() == items.size() and out < 0.0)
		var worst: float = 1.0
		for g: Grabbable in left:
			worst = minf(worst, g.value / g._max_value)
		_check("ładunek %d: najbardziej obita rzecz ma %d%% wartości" % [i + 1, roundi(worst * 100)], worst > 0.9)
		_check("ładunek %d: auto jedzie %d km/h" % [i + 1, roundi(top)], top > 60.0)
		_clear()
	await _load(LOADS[1], 2)
	_block(Vector3(0, 2, 200), Vector3(40, 6, 2))
	await _drive(16, 1, 0)
	await _drive(2, 0, 0)
	out = -9.0  # w samej chwili uderzenia rzecz może się na klatkę wbić w ścianę - liczy się, gdzie potem leży
	await _drive(0.5, 0, 0)
	var hurt: int = items.filter(func(g: Variant) -> bool: return not is_instance_valid(g) or g.value < g._max_value * 0.98).size()
	_check("po uderzeniu w mur ucierpiało %d z %d rzeczy" % [hurt, items.size()], hurt >= 2 and out < 0.0)
	print("WYNIK: ", "OK" if bad == 0 else "%d ŹLE" % bad)
	get_tree().quit(bad)


func _check(text: String, ok: bool) -> void:
	bad += int(not ok)
	print("OK   " if ok else "ŹLE  ", text)


func _block(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	body.position = at


func _clear() -> void:
	van.free()
	for g: Variant in items:
		if is_instance_valid(g):
			g.free()
	items.clear()


## Układa rzeczy w pace rzędami od kabiny.
func _load(kinds: Array, from_seed: int) -> void:
	van = (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate()
	add_child(van)
	van.position = Vector3(0, 0.6, 0)
	out = -9.0
	top = 0.0
	for i in 60:
		await get_tree().physics_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = from_seed
	var x: float = -0.9
	var z: float = Van.CARGO_FRONT_U * Van.S - 0.05
	var row: float = 0.0
	for kind: String in kinds:
		var it: Dictionary = ItemCatalog.roll_item(kind, rng, [])
		var g: Grabbable = (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate()
		g.model = load(ItemCatalog.model_path(it["model"]))
		g.model_scale = ItemCatalog.model_scale(it["model"])
		g.item_name = it["name"]
		g.mass = it["mass"]
		g.value = it["value"]
		g.durability = it["durability"]
		add_child(g)
		var s: Vector3 = g.size
		var turn := Basis()
		if s.x > 1.7:
			turn = Basis(Vector3.UP, PI / 2)
			s = Vector3(s.z, s.y, s.x)
		if x + s.x > 0.87:
			x = -0.9
			z -= row + 0.03
			row = 0.0
		g.global_transform = van.global_transform * Transform3D(turn, Vector3(x + s.x * 0.5, Van.CARGO_FLOOR_U * Van.S + s.y * 0.5 + 0.02, z - s.z * 0.5))
		x += s.x + 0.03
		row = maxf(row, s.z)
		items.append(g)
	await _drive(1.5, 0, 0)


func _drive(seconds: float, throttle: float, steer: float, handbrake: bool = false) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		van.net_seats[0] = 1
		van._server_set_input(1, throttle, steer, handbrake)
		await get_tree().physics_frame
		top = maxf(top, van.speed_kmh())
		for g: Variant in items:
			if is_instance_valid(g):
				var p: Vector3 = van.global_transform.affine_inverse() * (g as Grabbable).global_position
				out = maxf(out, maxf(absf(p.x) - Van.CARGO_HALF_W_U * Van.S, maxf(p.z - Van.CARGO_FRONT_U * Van.S, Van.HINGE_U.z * Van.S - p.z)))
				out = maxf(out, maxf(Van.CARGO_FLOOR_U * Van.S - p.y, p.y - Van.CARGO_CEIL_U * Van.S))
