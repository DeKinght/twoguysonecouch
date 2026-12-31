extends Node3D
## Czy ładunek przeżywa jazdę: pełna paka, rozpędzanie, zakręty, krawężniki, poślizg, hamowanie i cofanie. Rzeczy mają
## zostać w środku prawie całe, auto ma się rozpędzić, a uderzenie w mur ma szkodzić. Uruchomienie:
##   godot --headless --path . --fixed-fps 60 res://tools/preview/cargo_check.tscn [-- jazda|klapa|klej|zamek0|zamek1|zamek2]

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
	var part: String = "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]   # żeby puścić części naraz
	if part == "klapa" or part == "klej" or part.begins_with("zamek"):
		if part == "klapa":
			await _doors()
		elif part == "klej":
			await _glued()
		else:
			await _latch(int(part.substr(5)))
		print("WYNIK: ", "OK" if bad == 0 else "%d ŹLE" % bad)
		get_tree().quit(bad)
		return
	if part == "sen":
		await _asleep()
		print("WYNIK: ", "OK" if bad == 0 else "%d ŹLE" % bad)
		get_tree().quit(bad)
		return
	if part.begins_with("seria"):          # wiele ułożeń: ile rzeczy ucieka z paki i ile traci na wartości ("seria3 200" = ładunek 3, ziarna od 200)
		await _series(int(part.substr(5)) - 1)
		get_tree().quit()
		return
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
	_clear()
	if part != "jazda":
		await _doors()
		await _asleep()
	print("WYNIK: ", "OK" if bad == 0 else "%d ŹLE" % bad)
	get_tree().quit(bad)


## Uśpiona paka na parkingu: budzi się, gdy auto rusza, i gdy ktoś otworzy klapę, o którą coś się opiera.
func _asleep() -> void:
	for i in LOADS.size():
		await _load(LOADS[i], i + 1)
		var t: float = await _park()
		_check("ładunek %d zasypia po %.1f s postoju" % [i + 1, t], t < 30.0)
		var from: Vector3 = van.global_position
		await _drive(4, 1, 0)
		var with: int = items.filter(func(g: Variant) -> bool: return is_instance_valid(g) and van.is_in_cargo((g as Grabbable).global_position)).size()
		_check("   po ruszeniu %.0f m dalej jedzie z autem %d z %d" % [van.global_position.distance_to(from), with, items.size()], with == items.size() and van.global_position.distance_to(from) > 15.0)
		_clear()
	await _load(LOADS[0], 3)
	await _park()
	var gone: Grabbable = items.pop_back()
	gone._server_destroy(false)            # zniknęła z paki (do kieszeni, rozbita): reszta ma dalej zasypiać
	await _drive(1.0, 0, 0)
	van.sleeping = false
	var t3: float = await _park()
	_check("po zniknięciu rzeczy z paki reszta zasypia po %.1f s, w spisie %d z %d" % [t3, van.load_.size(), items.size()], t3 < 30.0 and van.load_.size() == items.size())
	_clear()
	# Tuż przy zderzaku, jedna rzecz przy drugiej: bus i one budziły się nawzajem bez końca, choć nic się nie ruszało.
	await _load([LOADS[0][0], LOADS[0][1], LOADS[0][2]], 4)
	var side: float = van.reach().end.z - Grabbable.DOZE_NEAR
	for it: Grabbable in items:
		side += 0.06
		it.global_transform = Transform3D(Basis(), Vector3(van.global_position.x, van.global_position.y + it.size.y * 0.5 + 0.05, side + it.size.z * 0.5))
		it.linear_velocity = Vector3.ZERO
		side += it.size.z
	await _drive(1.0, 0, 0)
	var t4: float = await _park()
	var up: int = 0
	for i in 240:
		await get_tree().physics_frame
		up += int(not van.sleeping or items.any(func(g: Variant) -> bool: return not (g as Grabbable).sleeping))
	_check("rzeczy przy zderzaku zasypiają razem z busem po %.1f s i śpią dalej (nie spało %d z 240 klatek)" % [t4, up], t4 < 30.0 and up == 0)
	_clear()
	await _load([], 1)
	van.net_door_open = true
	await _drive(1.5, 0, 0)
	await _load_into(["pudlo"], 7, 0.0)
	var box: Grabbable = items[0]
	van.net_door_open = false
	await _drive(1.0, 0, 0)
	# Pochylone na klapę: środek ciężkości za podporą, trzyma je tylko zamknięta klapa.
	box.global_transform = van.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, Van.CARGO_FLOOR_U * Van.S + box.size.y * 0.75, Van.HINGE_U.z * Van.S + box.size.z * 0.8))
	box.linear_velocity = Vector3.ZERO
	box.sleeping = false
	var t2: float = await _park()
	van._server_interact(1, "door")
	var woke: bool = false
	for i in 120:
		await get_tree().physics_frame
		woke = woke or not box.sleeping
	_check("oparte o klapę (sen po %.1f s) budzi się po jej otwarciu" % t2, t2 < 30.0 and woke)
	_clear()


func _park() -> float:
	van.net_seats[0] = 0
	for i in 1800:
		await get_tree().physics_frame
		if van.sleeping and items.all(func(g: Variant) -> bool: return (g as Grabbable).sleeping):
			return i / 60.0
	return 99.0


func _series(load_no: int) -> void:
	var lost: Array = []
	var low: float = 1.0
	for k in 12:
		out = -INF
		await _load(LOADS[load_no], (int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 100) + k)
		for leg: Array in [[7, 1, 0], [3, 1, 0.6], [2.5, -1, 0], [3, 1, -0.6], [3, -1, 0]]:
			await _drive(leg[0], leg[1], leg[2])
		for g: Variant in items:
			if not is_instance_valid(g) or not van.is_in_cargo((g as Grabbable).global_position):
				lost.append("%s (ułożenie %d, %.1v)" % [(g as Grabbable).item_name, k, van.global_transform.affine_inverse() * (g as Grabbable).global_position] if is_instance_valid(g) else "zniszczona")
			if is_instance_valid(g):
				low = minf(low, (g as Grabbable).value / (g as Grabbable)._max_value)
		_clear()
	print("SERIA ładunek %d, 12 ułożeń: uciekło %d %s, najgorsza wartość %d%%" % [load_no + 1, lost.size(), lost, roundi(low * 100)])


## Klapa: lekko wystającą rzecz wpycha do środka, a duża leżąca na klapie działa jak katapulta i potrafi wywrócić busa. Tak ma być
## (śmieszne) - po wystrzale auto ma się tylko dać postawić na koła i jechać dalej, a rzeczy mają leżeć na ziemi, nie pod nią.
func _doors() -> void:
	for plan: Array in [["wystająca kanapa", ["m_kanapa"], 0.5], ["automat na klapie", ["m_automat"], 1.8]]:
		await _load([], 1)
		van.net_door_open = true
		await _drive(1.5, 0, 0)
		await _load_into(plan[1], 7, plan[2])
		await _drive(0.5, 0, 0)
		van.net_seats[0] = 0
		var start: Vector3 = van.global_position
		van._server_interact(1, "door")
		var tilt: float = 1.0
		for i in 420:
			await get_tree().physics_frame
			tilt = minf(tilt, van.global_basis.y.y)
		var g: Grabbable = items[0]
		var flew: float = van.global_position.distance_to(start)
		if plan[2] < 1.0:
			_check("klapa, %s: w pace %s, auto przesunęło się o %.2f m" % [plan[0], van.is_in_cargo(g.global_position), flew], van.is_in_cargo(g.global_position) and flew < 0.3)
		else:
			_check("klapa, %s: auto odleciało o %.1f m, największy przechył %d°" % [plan[0], flew, roundi(rad_to_deg(acos(clampf(tilt, -1.0, 1.0))))], flew > 1.0)
			_check("   rzecz leży na ziemi (%.2f m), auto nad ziemią (%.2f m)" % [g.global_position.y, van.global_position.y], g.global_position.y > 0.0 and van.global_position.y > -0.2)
			if van.global_basis.y.y < 0.7:
				van._server_begin_flip()
				for i in 300:
					await get_tree().physics_frame
			top = 0.0
			await _drive(4, 1, 0)
			_check("   po wszystkim stoi na kołach i jedzie %d km/h" % roundi(top), van.global_basis.y.y > 0.9 and top > 25.0)
		_clear()


## Rzecz sklejona na pace schnie 20 s. Bus rusza od razu: rzecz ma jechać z nim, a nie zostać w powietrzu nad drogą.
func _glued() -> void:
	await _load(["telewizor_stary", "m_kanapa"], 3)
	for g: Grabbable in items:
		GearState.of(g, true).glue()
	await _drive(5, 1, 0)
	for g: Grabbable in items:
		_check("sklejona %s jedzie w pace (%.1f m od busa), nadal schnie: %s" % [g.item_name, g.global_position.distance_to(van.global_position), g.gear.drying()],
				van.is_in_cargo(g.global_position) and g.gear.drying())
	_check("auto jedzie %d km/h" % roundi(top), top > 40.0)
	_clear()


## Zamek klapy: 0 sznurek (dzwon > 40 km/h i sam w trasie), 1 siłowniki (tylko dzwon > 40 km/h), 2 hydraulika (nigdy).
func _latch(level: int) -> void:
	var name_: String = UpgradeCatalog.level("tailgate", level)["name"]
	_check("%s: poziom %d ma zamek %d" % [name_, level, UpgradeCatalog.params({"tailgate": level})["door_latch"]], int(UpgradeCatalog.params({"tailgate": level})["door_latch"]) == level)
	for kmh: float in [30.0, 50.0]:
		await _load([], 1)
		van.door_latch = level
		_block(Vector3(0, 2, 90), Vector3(40, 6, 2))
		var wall: Node = get_child(-1)
		await _until(kmh, 90.0 / (kmh / 3.6) + 3.0)
		var want: bool = level < Van.LATCH_HYDRO and kmh > Van.LATCH_KMH
		_check("%s, mur przy %d km/h: klapa %s" % [name_, kmh, "otwarta" if van.net_door_open else "trzyma"], van.net_door_open == want)
		_clear()
		wall.free()
	await _load([], 1)
	van.door_latch = level
	await _until(60.0, 8.0)
	van._rope_left = 3.0   # bez czekania dwóch minut
	await _until(60.0, 1.2)
	var early: bool = van.net_door_open
	await _until(60.0, 4.0)
	_check("%s, sama jazda 60 km/h po krawężnikach: klapa %s" % [name_, "otworzyła się sama" if van.net_door_open else "trzyma"], van.net_door_open == (level == Van.LATCH_ROPE) and not early)
	if level == Van.LATCH_ROPE:
		van.net_door_open = false
		await _until(60.0, 3.0)
		_check("po zamknięciu sznurek wiąże się na nowo (%.0f s jazdy)" % van._rope_left, van._rope_left > Van.ROPE_HOLDS.x - 10.0)
		van._rope_left = Van.ROPE_RATTLE + 0.1
		await _until(60.0, 0.4)
		var rattles: bool = van._rattle_t > 0.0
		await _until(5.0, 6.0)
		_check("grzechocze, a zwolnienie ratuje klapę (jeszcze %.0f s)" % van._rope_left, rattles and not van.net_door_open and van._rope_left > 5.0)
	_clear()


## Jazda prosto ze stałą prędkością; hamuje, gdy jest szybciej o ponad 10 km/h.
func _until(kmh: float, seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		van.net_seats[0] = 1
		var now: float = van.speed_kmh()
		van._server_set_input(1, 1.0 if now < kmh else (-1.0 if now > kmh + 10.0 else 0.0), 0.0, false)
		await get_tree().physics_frame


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
	van.door_latch = Van.LATCH_HYDRO   # te testy są o ładunku; zamki sprawdza _latch
	await _load_into(kinds, from_seed)
	await _drive(1.5, 0, 0)


## `back` > 0: rzecz stoi na środku i wystaje o tyle metrów za krawędź paki.
func _load_into(kinds: Array, from_seed: int, back: float = 0.0) -> void:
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
		elif s.y > (Van.CARGO_CEIL_U - Van.CARGO_FLOOR_U) * Van.S - 0.05:
			turn = Basis(Vector3.RIGHT, PI / 2)   # wyższe niż paka jedzie na leżąco
			s = Vector3(s.x, s.z, s.y)
		if back > 0.0:
			z = Van.HINGE_U.z * Van.S + s.z - back
			x = s.x * -0.5
		if x + s.x > 0.87:
			x = -0.9
			z -= row + 0.03
			row = 0.0
		g.global_transform = van.global_transform * Transform3D(turn, Vector3(x + s.x * 0.5, Van.CARGO_FLOOR_U * Van.S + s.y * 0.5 + 0.02, z - s.z * 0.5))
		x += s.x + 0.03
		row = maxf(row, s.z)
		items.append(g)


func _drive(seconds: float, throttle: float, steer: float, handbrake: bool = false) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		van.net_seats[0] = 1
		van._server_set_input(1, throttle, steer, handbrake)
		await get_tree().physics_frame
		top = maxf(top, van.speed_kmh())
		var most: float = -9.0
		for g: Variant in items:
			if is_instance_valid(g):
				var p: Vector3 = van.global_transform.affine_inverse() * (g as Grabbable).global_position
				most = maxf(most, maxf(absf(p.x) - Van.CARGO_HALF_W_U * Van.S, maxf(p.z - Van.CARGO_FRONT_U * Van.S, Van.HINGE_U.z * Van.S - p.z)))
				most = maxf(most, maxf(Van.CARGO_FLOOR_U * Van.S - p.y, p.y - Van.CARGO_CEIL_U * Van.S))
		_late = [_late[1], _late[2], most]          # klatka w ścianie, zanim rzecz wróci do środka, to jeszcze nie wypadnięcie
		out = maxf(out, _late.min())


var _late: Array = [-9.0, -9.0, -9.0]
