class_name RoadEvents
extends Node
## Zdarzenia w drodze ("World/Job/Road", ta sama ścieżka u wszystkich). Host losuje, gdy bus naprawdę jedzie:
##  - "graty": z dachu auta przed busem spadają materace; ominięte dają punkty (DriveStyle);
##  - "rywal": konkurencja siada na ogonie, spycha z drogi, a z otwartej paki potrafi coś podwędzić na dach.
##    Trzy trafienia (ulotka, śmietnik, dzwon) albo ucieczka i odpuszczają, łup zawsze spada na ulicę.
## Babcia na podwózkę jest telefonem (JobCalls, "podwozka").

const FIRST := Vector2(18.0, 35.0)       ## [s] jazdy do pierwszego zdarzenia
const BREAK := Vector2(50.0, 90.0)
const MOST: int = 3
const DROP_EVERY: float = 0.8
const JUNK_LIFE: float = 45.0
const CHASE_TIME: float = 45.0
const LOST: float = 62.0                 ## tak daleko rywal zostaje w tyle i się poddaje
const HITS: int = 3
const STEAL_TIME: float = 2.5
const TRAIL_STEP: float = 2.0
const SIGN_H: float = 0.67               ## szyld firmy na dachu rywala (razem ze szparą pod nim)

var active: String = ""
var car: TrafficCar = null               ## auto z materacami albo rywal
var hits: int = 0
var loot: Grabbable = null               ## host: co rywal ma na dachu
var forced: String = ""                  ## do testów

var _wait: float = 0.0
var _count: int = 0
var _t: float = 0.0
var _left: int = 0
var _next: float = 0.0
var _junk: Array = []                    ## [Grabbable, wiek, najbliżej, zaliczone]
var _junk_no: int = 0
var _trail: PackedVector3Array = []
var _side: float = 1.0
var _ram: float = 0.0
var _behind: float = 0.0
var _shocked: bool = false
var _roof: float = 1.6
var _order: Array[String] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("road_events")
	_rng.randomize()
	_wait = _rng.randf_range(FIRST.x, FIRST.y)
	_order = ["graty", "rywal"]
	if _rng.randf() < 0.5:
		_order.reverse()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_junk_step(delta)
	if is_instance_valid(loot) and is_instance_valid(car):   # leży na szyldzie i jedzie równo z autem
		if loot._destroyed or loot.holder_count > 0 or loot.carrier != null:
			_drop_loot()
		else:
			loot.global_transform = car.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, _roof + SIGN_H + loot.size.y * 0.5, -0.4))
	var drive := (get_parent() as JobSession).drive()
	var van: Van = drive.driven_van() if drive != null else null
	if active != "":
		_t += delta
		if not is_instance_valid(car) or van == null and active == "graty":
			_finish()
		elif active == "graty":
			_drop_step(delta, van)
	if van == null:
		return
	if _trail.is_empty() or _trail[-1].distance_to(van.global_position) > TRAIL_STEP:
		_trail.append(van.global_position)
		if _trail.size() > 60:
			_trail.remove_at(0)
	if active == "" and van.linear_velocity.length() > 5.0 and _count < MOST:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 3.0
			server_start(_order[_count % _order.size()], van)


## Zaczyna zdarzenie, o ile w tej chwili jest z kim; -> czy się udało.
func server_start(kind: String, van: Van) -> bool:
	if active != "":
		return false
	var ok: bool = _start_junk(van) if kind == "graty" else _start_rival(van)
	if ok:
		active = kind
		_t = 0.0
		_count += 1
	return ok


func _finish() -> void:
	if is_instance_valid(loot):
		_drop_loot()
	loot = null
	if is_instance_valid(car):
		car.hunt = Callable()
		car.accel = TrafficCar.ACCEL
		var m: Vector2i = car.manager.nearest_road(car.global_position)
		car.start_route(m, TrafficManager.dir_of(car.forward()))
	car = null
	active = ""
	_wait = _rng.randf_range(BREAK.x, BREAK.y)


# --- Materace z dachu --------------------------------------------------------------------------------------

func _start_junk(van: Van) -> bool:
	var traffic: TrafficManager = _traffic()
	if traffic == null:
		return false
	var inv: Transform3D = van.global_transform.affine_inverse()
	for c: TrafficCar in traffic.cars.values():
		var at: Vector3 = inv * c.global_position
		if c.parked or c.heavy or c.speed() < 3.0 or absf(at.x) > 6.0 or at.z < 13.0 or at.z > 45.0 \
				or c.forward().dot(van.global_basis.z) < 0.7:
			continue
		car = c
		_left = 4
		_next = 1.8
		_send(&"_rpc_load", [c.id])
		_send(&"_rpc_alert", ["Uwaga na te materace na dachu!", "CartoonYellow"])
		return true
	return false


func _drop_step(delta: float, van: Van) -> void:
	_next -= delta
	if _next > 0.0:
		return
	if _left <= 0:
		_finish()
		return
	_next = DROP_EVERY
	_left -= 1
	var side: float = _rng.randf_range(-1.0, 1.0)
	var from: Vector3 = car.global_position + Vector3.UP * (_roof + 0.4) - car.forward() * 1.2
	var vel: Vector3 = car.linear_velocity * 0.45 + car.global_basis.x * side * 2.0 + Vector3.UP * 2.0
	_junk_no += 1
	_send(&"_rpc_drop", ["Grat%d" % _junk_no, car.id, from, van.global_rotation.y + side, vel])


## Kto leży na jezdni: liczy ominięcia i sprząta po czasie.
func _junk_step(delta: float) -> void:
	var drive := (get_parent() as JobSession).drive()
	var van: Van = drive.driven_van() if drive != null else null
	for k in range(_junk.size() - 1, -1, -1):
		var j: Array = _junk[k]
		var item: Grabbable = j[0] if is_instance_valid(j[0]) else null
		if item == null:
			_junk.remove_at(k)
			continue
		j[1] += delta
		if j[1] > JUNK_LIFE and item.holder_count == 0 and not item.is_in_cargo():
			item.queue_free()
			_send(&"_rpc_clean", [String(item.name)])
			_junk.remove_at(k)
			continue
		if van == null or j[3]:
			continue
		var at: Vector3 = van.global_transform.affine_inverse() * item.global_position
		if absf(at.z) < DriveStyle.VAN_HALF.y + 1.0:
			j[2] = minf(j[2], absf(at.x) - DriveStyle.VAN_HALF.x)
		elif at.z < 0.0 and j[2] < 50.0:
			j[3] = true
			if j[2] > 0.5 and j[2] < 3.5 and van.linear_velocity.length() > 6.0:
				drive.add("dodge")


# --- Konkurencja --------------------------------------------------------------------------------------------

func _start_rival(van: Van) -> bool:
	var traffic: TrafficManager = _traffic()
	if traffic == null or _trail.size() < 14:
		return false
	var at: Vector3 = _trail[_trail.size() - 13]
	var dir: Vector3 = _trail[_trail.size() - 12] - at
	dir.y = 0.0
	for c: TrafficCar in traffic.cars.values():
		if c.global_position.distance_to(at) < 8.0:
			return false
	at.y = traffic.gen.ground_y(at) + 0.05
	car = traffic.spawn_named("dostawczak", at, dir.normalized())
	car.hunt = _hunt
	car.accel = 7.0
	hits = 0
	_behind = 0.0
	_ram = 3.0
	_shocked = false
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	var firm: Dictionary = RivalCatalog.RIVALS[_rng.randi_range(0, RivalCatalog.RIVALS.size() - 1)]
	_send(&"_rpc_sign", [car.id, firm["id"]])
	_send(&"_rpc_alert", ["%s siedzi wam na ogonie! Zgubcie ich albo obrzućcie czymś." % firm["name"], "CartoonRed"])
	return true


## Kierowca konkurencji (TrafficCar._ai woła co 0,1 s zamiast zwykłej jazdy).
func _hunt(c: TrafficCar, dt: float) -> void:
	var van: Van = (get_parent() as JobSession).drive().driven_van()
	if van == null:
		c.aim_at(c.global_position + c.forward() * 5.0, 0.0)
		if _t > 8.0:
			_give_up(false)
		return
	var far: float = c.global_position.distance_to(van.global_position)
	if hits >= HITS or far > LOST:
		_give_up(true)
		return
	if _t > CHASE_TIME:
		_give_up(false)
		return
	var vs: float = van.linear_velocity.length()
	var at: Vector3 = van.global_transform.affine_inverse() * c.global_position
	if far > 13.0 or (at.z < -5.0 and vs < 3.0):
		_ram = maxf(_ram, 1.0)
		c.aim_at(_trail_ahead(c.global_position), 0.0 if far < 6.5 else clampf(vs + (far - 8.0) * 0.55, 0.0, 23.0))
	else:   # dogonił: jedzie obok i co chwilę dobija bokiem
		_ram -= dt
		var hug: float = 0.4 if _ram < 0.0 else 3.6
		if _ram < -0.7:
			_ram = _rng.randf_range(2.2, 4.0)
			_side = signf(at.x) if absf(at.x) > 0.5 else _side
			c.manager.honk(c)
		c.aim_at(van.global_transform * Vector3(_side * hug, 0.0, 6.0), clampf(vs + 1.5 - at.z * 0.5, 0.0, 23.0))
	# Otwarta paka i rywal tuż za nią: podbiera coś na swój dach.
	_behind = _behind + dt if van.net_door_open and vs > 2.0 and at.z < -3.0 and far < 10.0 and loot == null else 0.0
	if _behind > STEAL_TIME:
		_steal(van)


## Punkt śladu busa kilka metrów przed autem - dzięki temu rywal jedzie ulicami, a nie przez domy.
func _trail_ahead(p: Vector3) -> Vector3:
	var best: int = 0
	for k in _trail.size():
		if _trail[k].distance_squared_to(p) < _trail[best].distance_squared_to(p):
			best = k
	return _trail[mini(best + 4, _trail.size() - 1)]


func _steal(van: Van) -> void:
	_behind = 0.0
	var best: Grabbable = null
	for item: Grabbable in (get_parent() as JobSession).live_items():
		if item.is_in_cargo() and item.holder_count == 0 and item.size[item.size.max_axis_index()] < 1.9 \
				and (best == null or van.to_local(item.global_position).z < van.to_local(best.global_position).z):
			best = item
	if best == null:
		return
	loot = best
	loot.freeze_here()
	loot.add_collision_exception_with(car)
	loot.add_collision_exception_with(van)
	_send(&"_rpc_alert", ["Podwędzili wam z paki: %s! Trafcie ich, to zgubią." % best.item_name, "CartoonRed"])


func _drop_loot() -> void:
	loot.freeze = false
	if is_instance_valid(car):
		loot.linear_velocity = car.linear_velocity * 0.4 + Vector3.UP * 2.0
		loot.remove_collision_exception_with(car)
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		loot.remove_collision_exception_with(node)
	loot = null


## Trafienie ulotką albo rzeczą z okna (VanCrew) i każdy dzwon rywala (TrafficCar).
func on_car_hit(c: TrafficCar) -> void:
	if multiplayer.is_server() and active == "rywal" and c == car:
		hits += 1
		if hits == 1 and is_instance_valid(loot):
			_drop_loot()
		if hits < HITS:
			_send(&"_rpc_alert", ["Trafieni! Jeszcze %d." % (HITS - hits), "CartoonGreen"])


func _give_up(won: bool) -> void:
	var drive := (get_parent() as JobSession).drive()
	if won and drive != null:
		drive.add("rival")
	_send(&"_rpc_alert", ["Konkurencja odpuściła!" if won else "Konkurencji skończyła się przerwa na kawę.", "CartoonGreen" if won else "CartoonYellow"])
	_finish()


func _traffic() -> TrafficManager:
	return get_parent().get_parent().get_node_or_null("Traffic") as TrafficManager


# --- U wszystkich ----------------------------------------------------------------------------------------

func _send(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


@rpc("authority", "call_local", "reliable")
func _rpc_alert(text: String, style: String) -> void:
	get_tree().call_group("hud", "show_alert", text, style)


func _car(id: int) -> TrafficCar:
	var traffic: TrafficManager = _traffic()
	return traffic.cars.get(id) as TrafficCar if traffic != null else null


@rpc("authority", "call_local", "reliable")
func _rpc_load(id: int) -> void:
	var c: TrafficCar = _car(id)
	if c == null:
		return
	_roof = _top_of(c)
	var pile := Node3D.new()
	pile.name = "Pile"
	c.add_child(pile)
	for k in 4:
		var m: Node3D = GearCatalog.scene("materac").instantiate()
		pile.add_child(m)
		m.position = Vector3(0, _roof + 0.2 * k, -0.2)
		m.rotation.y = 0.12 * (k % 3 - 1)
		m.scale = Vector3(0.8, 0.8, 0.8)


func _top_of(c: Node3D) -> float:
	return clampf(GearFx.mesh_bounds(c).end.y, 1.2, 3.4)


@rpc("authority", "call_local", "reliable")
func _rpc_drop(node: String, id: int, from: Vector3, yaw: float, vel: Vector3) -> void:
	var c: TrafficCar = _car(id)
	if c != null and c.has_node("Pile"):
		var pile: Node = c.get_node("Pile")
		if pile.get_child_count() > 0:
			pile.get_child(pile.get_child_count() - 1).free()
		if pile.get_child_count() == 0:
			pile.queue_free()
	var it := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	it.name = node
	it.model = GearCatalog.scene("materac")
	it.model_scale = 0.8
	it.item_name = "Czyjś materac"
	it.mass = 14.0
	it.value = 0.0
	add_child(it)
	it.remove_from_group("grabbables")   # nie liczy się do zlecenia
	it.global_transform = Transform3D(Basis(Vector3.UP, yaw), from)
	it.net_position = from
	it.net_rotation = it.global_basis.get_rotation_quaternion()
	if multiplayer.is_server():
		it.linear_velocity = vel
		it.angular_velocity = Vector3(1.5, 2.0, 1.0)
		_junk.append([it, 0.0, 99.0, false])
		for peer: int in WorldGenerator.of(self).crew():
			it.net_sync.set_visibility_for(peer, true)


@rpc("authority", "call_remote", "reliable")
func _rpc_clean(node: String) -> void:
	var it: Node = get_node_or_null(node)
	if it != null:
		it.queue_free()


## Napis firmy na bokach i z tyłu auta rywala.
@rpc("authority", "call_local", "reliable")
func _rpc_sign(id: int, firm_id: String) -> void:
	var c: TrafficCar = _car(id)
	if c == null:
		return
	var firm: Dictionary = RivalCatalog.find(firm_id)
	_roof = _top_of(c)
	var box: AABB = GearFx.mesh_bounds(c)
	var board := MeshInstance3D.new()   # szyld na dachu w kolorze firmy
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.14, SIGN_H - 0.05, 2.7)
	board.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = firm["color"]
	mat.roughness = 1.0
	board.material_override = mat
	board.position = Vector3(0, box.end.y + 0.36, box.get_center().z)
	c.add_child(board)
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = String(firm["name"]).to_upper()
		l.font = UITheme.hud_font(800)
		l.font_size = 96
		l.outline_size = 26
		l.outline_modulate = UITheme.INK
		l.pixel_size = minf(0.0042, 2.5 / maxf(l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x, 1.0))
		l.position = Vector3(side * 0.08, 0, 0)
		l.rotation.y = side * PI * 0.5
		board.add_child(l)
