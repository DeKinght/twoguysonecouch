class_name RivalVan
extends TrafficCar
## Bus konkurencji (RivalCrew): ten sam model co dostawczak graczy, w barwach i z nazwą firmy
## z RivalCatalog. Jeździ jak auto z ruchu (TrafficCar), ale ma cel: podjeżdża pod dom klienta, staje przy
## krawężniku, a potem ucieka najdalej, jak się da.
##
## PAKA jest pusta w środku i otwierana (klapa = rampa, jak w Van). Skradzione rzeczy stoją w niej na miejscach
## (Slot - "niosący" dla Grabbable), więc jadą razem z busem u każdego gracza i widać je po otwarciu;
## gracz może wejść i po prostu je zabrać. Klapę otwiera ekipa, mocne stuknięcie albo gracz klawiszem E.
##
## SIEĆ: pojawia się i jeździ jak każde auto z TrafficManager (numer modelu = MODEL_BASE + numer firmy).
## Klapę i miejsca w pace rozsyła RivalCrew, szarpanie za klapę zgłasza ten węzeł.

## Mocno w coś uderzył (host): zmiana prędkości [m/s].
signal bumped(dv: float)
## Ktoś szarpnął zamkniętą klapę (host).
signal yanked(peer: int)

const MODEL_BASE: int = 1000
const MODEL: PackedScene = preload("res://assets/models/van/van.glb")
const S: float = Van.S
const HORNS: Array[String] = ["horn_truck", "horn_goose", "horn_stock", "horn_melody"]
const DOOR_TIME: float = 0.8
## Od takiej zmiany prędkości [m/s] w jednej klatce to już stłuczka.
const BUMP_DV: float = 2.0

# Paka [m, układ busa]
const FLOOR: float = Van.CARGO_FLOOR_U * S
const CEIL: float = Van.CARGO_CEIL_U * S
const HALF_W: float = Van.CARGO_HALF_W_U * S
const BACK: float = Van.CARGO_BACK_U * S
const FRONT: float = Van.CARGO_FRONT_U * S
## Tylu metrów przy klapie nie zastawia rzeczami - tam stoi ekipa.
const STAND: float = 1.05
## Tyle za busem zajmują rampa i noszący [m].
const TAIL: float = 3.4
## Tyle sekund czeka uciekając, aż ktoś zejdzie z drogi - potem trąbi i jedzie.
const PATIENCE: float = 3.5

var firm: Dictionary = {}
var door_open: bool = false
## Host: stoi na hamulcu (pod domem), kierowca czeka.
var halted: bool = false
## Host: tyle sekund stoi, chociaż chciałby jechać (coś go blokuje).
var stalled: float = 0.0
var slots: Dictionary = {}          ## numer -> Slot

var _goal_dist: Dictionary = {}     ## stan (moduł, kierunek) -> ile modułów do celu
var _stop: Vector3 = Vector3.INF    ## gdzie stanąć (środek busa)
var _stop_m: Vector2i
var _stop_din: int = 0
var _fleeing: bool = false
var _door: AnimatableBody3D
var _door_shape: CollisionShape3D
var _rear_wall: CollisionShape3D
var _door_angle: float = 0.0
var _ground_seen: float = -INF
var _handle: Handle
var _mat_cab: ShaderMaterial
var _braking: bool = false
var _bump_cd: float = 1.0
var _bump_prev: Vector3 = Vector3.ZERO
var _rattle: AudioStreamPlayer3D
var _yank_t: float = 0.0
var _rude_t: float = 0.0


## Miejsce w pace na jedną rzecz (środek rzeczy = początek układu). "Niesie" ją jak pieszy (Grabbable.set_carrier).
class Slot extends Node3D:
	var goal: Vector3                 ## zjeżdża tu, gdy ktoś wyjmie rzecz spod spodu

	func _process(delta: float) -> void:
		position = position.move_toward(goal, delta * 2.0)

	func begin_carry(_size: Vector3, _mass: float) -> void:
		pass

	func end_carry() -> void:
		pass

	func carry_transform(_size: Vector3) -> Transform3D:
		return global_transform


## Uchwyt klapy: widzi go tylko promień "Użyj".
class Handle extends AnimatableBody3D:
	var van: RivalVan

	func interact_text() -> String:
		return "Yank the tailgate (%s)" % van.firm.get("name", "konkurencja") if van.can_yank() else ""

	func interact() -> void:
		van.request_yank()


## Numer firmy dla numeru modelu auta (-1 = zwykłe auto albo śmieci z sieci).
static func firm_index(model: int) -> int:
	var i: int = model - MODEL_BASE
	return i if i >= 0 and i < RivalCatalog.RIVALS.size() else -1


func _ready() -> void:
	firm = RivalCatalog.RIVALS[maxi(firm_index(model_index), 0)]
	super()
	# Zawodowy kierowca: żwawy, ale nie taranuje. Trzyma się przy krawężniku.
	aggr = 0.72
	cruise = 11.0
	accel = 2.6
	brake_comfort = 3.4
	follow_gap = 2.4
	overtake_wait = 1.6
	curve_factor = 1.05
	shift_rate = 2.2
	reaction = 0.55
	lane_bias = 0.0
	_horn.stream = load(VanStyle.SOUND_DIR + HORNS[maxi(firm_index(model_index), 0) % HORNS.size()] + ".wav")
	_horn.unit_size = 12.0
	_rattle = AudioStreamPlayer3D.new()
	_rattle.stream = load(Van.SOUND_DIR + "door_slam.ogg")
	_rattle.unit_size = 7.0
	_rattle.max_distance = 60.0
	_rattle.position = Vector3(0.0, 1.5, BACK)
	add_child(_rattle)


# --- Budowa -------------------------------------------------------------------------------------

func _build_visual() -> void:
	half_w = 1.3
	half_l = 2.75
	_center_z = 0.0
	wheel_r = Van.WHEEL_RADIUS_U * S
	wheelbase = (Van.AXLE_F_U - Van.AXLE_R_U) * S
	var visual: Node3D = MODEL.instantiate()
	visual.name = "Model"
	visual.scale = Vector3.ONE * S
	add_child(visual)
	_build_shapes()
	_build_door(visual)
	_paint(visual)
	_build_wheels(visual)
	_write_name()
	mass = 1800.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.5, 0.0)
	var w: float = half_w * 2.0
	var l: float = half_l * 2.0
	var h: float = 2.7
	inertia = Vector3(mass * (h * h + l * l) / 12.0, mass * (w * w + l * l) / 12.0, mass * (w * w + h * h) / 12.0)


## Nadwozie z pustą paką (jak Van._build_collision) i kule w miejscu kół - tylko one dotykają jezdni.
func _build_shapes() -> void:
	for b: Array in [
		[Vector3(-0.72, 0.22, -1.55), Vector3(0.72, 0.5, 1.58)],
		[Vector3(0.55, 0.5, -1.62), Vector3(0.74, 1.62, 0.45)],
		[Vector3(-0.74, 0.5, -1.62), Vector3(-0.55, 1.62, 0.45)],
		[Vector3(-0.74, 1.5, -1.62), Vector3(0.74, 1.64, 0.45)],
		[Vector3(-0.74, 0.5, 0.36), Vector3(0.74, 1.5, 0.45)],
		[Vector3(-0.72, 0.5, 0.45), Vector3(0.72, 1.42, 1.2)],
		[Vector3(-0.68, 0.22, 1.2), Vector3(0.68, 0.86, 1.62)],
	]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = ((b[1] as Vector3) - (b[0] as Vector3)) * S
		shape.shape = box
		shape.position = ((b[0] as Vector3) + (b[1] as Vector3)) * 0.5 * S
		add_child(shape)
	for front: bool in [true, false]:
		for side: float in [1.0, -1.0]:
			var ball := CollisionShape3D.new()
			var sphere := SphereShape3D.new()
			sphere.radius = wheel_r
			ball.shape = sphere
			ball.position = Vector3(Van.TRACK_U * 0.8 * side * S, wheel_r, (Van.AXLE_F_U if front else Van.AXLE_R_U) * S)
			add_child(ball)


func _build_door(visual: Node3D) -> void:
	_door = AnimatableBody3D.new()
	_door.name = "RearDoor"
	_door.collision_layer = 1
	_door.collision_mask = 0
	_door.sync_to_physics = false
	_door.position = Van.HINGE_U * S
	add_child(_door)
	add_collision_exception_with(_door)
	(visual.get_node("door") as Node3D).reparent(_door, true)
	_door_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.0, 0.09) * S
	_door_shape.shape = box
	_door_shape.position = Vector3(0.0, 0.5 * S, -box.size.z * 0.5)
	_door_shape.disabled = true
	_door.add_child(_door_shape)
	_rear_wall = CollisionShape3D.new()
	_rear_wall.name = "RearWall"
	var wall := BoxShape3D.new()
	wall.size = Vector3(1.48, Van.CARGO_CEIL_U - Van.CARGO_FLOOR_U + 0.1, 0.14) * S
	_rear_wall.shape = wall
	_rear_wall.position = Vector3(0.0, (FLOOR + CEIL) * 0.5, (Van.HINGE_U.z - 0.02) * S)
	add_child(_rear_wall)
	_handle = Handle.new()
	_handle.name = "Handle"
	_handle.van = self
	_handle.collision_layer = Door.INTERACT_LAYER
	_handle.collision_mask = 0
	_handle.sync_to_physics = false
	var hs := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(1.15 * S, 1.05 * S, 0.12)
	hs.shape = hb
	_handle.add_child(hs)
	_handle.position = Vector3(0.0, (FLOOR + CEIL) * 0.5, (Van.HINGE_U.z - 0.1) * S - 0.06)
	add_child(_handle)


## Kabina i klapa w kolorze firmy, paka biała z nazwą (u graczy zwykle odwrotnie). Z części wymiennych
## zostają tylko fabryczne (numer 0).
func _paint(visual: Node3D) -> void:
	var color: Color = firm["color"]
	_mat_cab = ShaderMaterial.new()
	_mat_cab.shader = Van.SHADER
	_mat_cab.set_shader_parameter("paint", color)
	var mat_box := _mat_cab.duplicate() as ShaderMaterial
	mat_box.set_shader_parameter("paint", Color(0.93, 0.92, 0.89))
	var meshes: Array[Node] = visual.find_children("*", "MeshInstance3D", true, false)
	meshes.append_array(_door.find_children("*", "MeshInstance3D", true, false))
	for mi: MeshInstance3D in meshes:
		var node_name: String = mi.name
		mi.material_override = mat_box if node_name == "box" else _mat_cab
		_far_off(mi)
		var bits: PackedStringArray = node_name.rsplit("_", true, 1)
		if bits.size() == 2 and bits[1].is_valid_int() and bits[0] != "rim" and bits[0] != "tire" and int(bits[1]) != 0:
			mi.queue_free()


func _far_off(gi: GeometryInstance3D) -> void:
	gi.visibility_range_end = 230.0
	gi.visibility_range_end_margin = 20.0
	gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _build_wheels(visual: Node3D) -> void:
	var parts: Array[Mesh] = []
	for part: String in ["rim", "tire"]:
		var i: int = 0
		while visual.has_node("%s_%d" % [part, i]):
			var src := visual.get_node("%s_%d" % [part, i]) as MeshInstance3D
			if i == 0:
				parts.append(src.mesh)
			src.queue_free()
			i += 1
	for front: bool in [true, false]:
		for side: float in [1.0, -1.0]:
			var holder := Node3D.new()
			holder.position = Vector3(Van.TRACK_U * side, Van.WHEEL_RADIUS_U, Van.AXLE_F_U if front else Van.AXLE_R_U) * S
			add_child(holder)
			for mesh: Mesh in parts:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.scale = Vector3.ONE * S
				mi.rotation.y = 0.0 if side > 0.0 else PI  # model koła patrzy w lewo (+X)
				mi.material_override = _mat_cab
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_far_off(mi)
				holder.add_child(mi)
			_wheels.append([holder, front])


## Nazwa i hasło firmy na bokach paki, na klapie ich motto.
func _write_name() -> void:
	var color: Color = (firm["color"] as Color).darkened(0.12)
	var mid_z: float = (-1.62 + 0.45) * 0.5 * S
	for side: float in [1.0, -1.0]:
		var at := Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3(0.748 * S * side, 1.13 * S, mid_z))
		_label(self, at, String(firm["name"]), 2.9, 0.62, color)
		_label(self, at.translated_local(Vector3(0.0, -0.44, 0.0)), String(firm["slogan"]), 2.95, 0.25, Color(0.12, 0.12, 0.14), 40)
	var back := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.62 * S, -0.125 * S))
	_label(_door, back, String(firm["name"]), 1.35, 0.3, Color(0.96, 0.95, 0.92))


## Napis mieszczący się w szerokości `width` i wysokości `height` [m].
func _label(parent: Node3D, at: Transform3D, text: String, width: float, height: float, color: Color, font_size: int = 96) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.title_font()
	l.font_size = font_size  # drobny napis z małej czcionki (duża pomniejszona gubi kreski)
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	var px: Vector2 = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	l.pixel_size = minf(width / maxf(px.x, 1.0), height / maxf(px.y, 1.0))
	l.transform = at
	l.visibility_range_end = 90.0
	parent.add_child(l)


# --- Jazda do celu (host) -------------------------------------------------------------------------

## Jedź i stań w punkcie `at` (środek busa) na pasie w module `m`, w kierunku `din`.
func drive_to(m: Vector2i, din: int, at: Vector3) -> void:
	var fresh: bool = m != _stop_m or din != _stop_din or _goal_dist.is_empty() or _fleeing
	_fleeing = false
	halted = false
	stalled = 0.0
	_stop = at
	_stop_m = m
	_stop_din = din
	if fresh:
		_goal_dist = manager.distances_to(m, din)
		_replan()


## Ucieka: jedzie w najdalszy kąt miasta (a stamtąd w następny).
func flee() -> void:
	_stop = Vector3.INF
	_fleeing = true
	halted = false
	tail = 0.0
	stalled = 0.0
	if state == SHOCK:
		_shock_time = minf(_shock_time, 0.6)
	cruise = 13.0
	accel = 3.2
	aggr = 0.85
	_far_goal()
	_replan()


func stop_here() -> void:
	halted = true
	_speed_cmd = 0.0
	tail = TAIL


## Ile metrów po trasie do miejsca postoju (INF - nie jest jeszcze na zaplanowanym odcinku).
func stop_distance() -> float:
	if not _stop.is_finite():
		return INF
	var dist: float = -leg_s
	for leg: Dictionary in legs:
		if leg["m"] == _stop_m and leg["din"] == _stop_din:
			return dist + (_stop - (leg["pts"] as PackedVector3Array)[0]).dot(TrafficManager.dir3(_stop_din))
		dist += float(leg["len"])
	return INF


## Trasa od nowa od następnego modułu (ten, w którym jesteśmy, dojeżdżamy tak jak jechaliśmy).
func _replan() -> void:
	if legs.is_empty():
		return
	var keep_n: int = 1
	while keep_n < legs.size() and (_reserved.has(legs[keep_n]["m"]) or legs[keep_n]["m"] == _stop_m and _fleeing):
		keep_n += 1
	for i in range(keep_n, legs.size()):
		if legs[i]["junction"]:
			manager.release_junction(id, legs[i]["m"])
	legs = legs.slice(0, keep_n)
	_plan()


func _next_exit(m: Vector2i, din: int) -> int:
	if _goal_dist.is_empty():
		return super(m, din)
	if int(_goal_dist.get(Vector3i(m.x, m.y, din), -1)) == 0:
		if _fleeing:
			_far_goal()
		elif manager.exits(m, din).has(din):
			return din
	var best: int = -1
	var best_d: int = 1 << 30
	for d: int in manager.exits(m, din):
		var to: Vector2i = m + WorldGenerator.DIRS[d]
		var left: int = int(_goal_dist.get(Vector3i(to.x, to.y, d), 1 << 29))
		if left < best_d:
			best_d = left
			best = d
	return best if best >= 0 and best_d < 1 << 29 else super(m, din)


## Najdalszy od graczy i od siebie kawałek prostej ulicy (z kilku losowych).
func _far_goal() -> void:
	var best_m: Vector2i = manager.nearest_road(global_position)
	var best_score: float = -INF
	for i in 14:
		var m: Vector2i = manager._spawnable[randi() % manager._spawnable.size()]
		var c: Vector3 = manager.gen._center(m)
		var score: float = c.distance_to(global_position) + minf(manager._nearest_player_dist(c), 200.0)
		if score > best_score:
			best_score = score
			best_m = m
	var dirs: Array = WorldGenerator.DIRS.keys().filter(func(d: int) -> bool: return manager._mask[best_m] & d != 0)
	if not dirs.is_empty():
		_goal_dist = manager.distances_to(best_m, dirs[randi() % dirs.size()])


func _ai(dt: float) -> void:
	if halted:
		_speed_cmd = 0.0
		_curv = 0.0
		_jam_t = 0.0
		stuck_flag = true
		return
	# Ktoś stoi przed maską, żeby nie uciekli - kierowca traci cierpliwość.
	_rude_t -= dt
	if _fleeing and stalled > PATIENCE and _rude_t < -PATIENCE:
		_rude_t = 2.5
		manager.honk(self)
	_rude = _rude_t > 0.0
	super(dt)
	var v: float = absf(speed())
	stalled = stalled + dt if v < 0.3 else maxf(0.0, stalled - dt * 3.0)
	if _stop.is_finite():
		var d: float = stop_distance()
		if d < 25.0:
			tail = TAIL  # jadący za nim od razu stają dalej - tam otworzy się rampa
		if (d < 0.5 and v < 0.6) or d < 0.05:
			stop_here()


func _target_speed(v: float) -> float:
	var vt: float = super(v)
	var d: float = stop_distance()
	if d < INF:
		vt = minf(vt, maxf(_stop_speed(d - 0.1, 2.4), 0.5 if d > 0.35 else 0.0))
	return vt


## Pod domem stoi na ręcznym - auta przeciskające się obok nie spychają go razem z rampą.
func _locked_wheels() -> bool:
	return halted and absf(speed()) < 3.0


## Trzyma się swojego toru co do centymetra (parkuje przy krawężniku).
func _offset() -> float:
	return _shift


func _turn_around() -> void:
	super()
	stalled = 0.0


func _physics_process(delta: float) -> void:
	_yank_t -= delta
	_animate_door(delta)
	if manager.is_host():
		_bump_cd -= delta
		var dv: float = (linear_velocity - _bump_prev).length()
		_bump_prev = linear_velocity
		if dv > BUMP_DV and _bump_cd <= 0.0 and _age > 0.5:
			_bump_cd = 1.0
			bumped.emit(dv)
	super(delta)
	var braking: bool = halted if manager.is_host() else absf(_net_speed) < 0.2
	if braking != _braking:
		_braking = braking
		_mat_cab.set_shader_parameter("brake", 1.0 if braking else 0.0)


# --- Klapa ----------------------------------------------------------------------------------------

func set_door(open: bool) -> void:
	if door_open == open:
		return
	door_open = open
	_rattle.pitch_scale = 1.0
	_rattle.play()


func door_closed() -> bool:
	return _door_angle <= 0.02


func door_ready() -> bool:
	return _door_angle >= 0.98


func _animate_door(delta: float) -> void:
	var goal: float = 1.0 if door_open else 0.0
	if _door_angle == goal and goal == 0.0:
		return
	_door_angle = move_toward(_door_angle, goal, delta / DOOR_TIME)
	# Otwarta klapa opiera się końcem o ziemię (na krawężniku trochę płycej).
	var hinge_h: float = _door.global_position.y - _ground_under(_door.global_position)
	var down: float = asin(clampf((hinge_h - 0.04) / S, 0.0, 1.0))
	var eased: float = _door_angle * _door_angle * (3.0 - 2.0 * _door_angle)
	_door.rotation = Vector3(-(PI * 0.5 + down) * eased, 0.0, 0.0)
	var off: bool = _door_angle > 0.02
	if _rear_wall.disabled != off:
		_rear_wall.disabled = off
		_door_shape.disabled = not off


func _ground_under(p: Vector3) -> float:
	if _door_angle >= 1.0 and _ground_seen > -INF and (Engine.get_physics_frames() + id) % 20 != 0:
		return _ground_seen
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.1, p + Vector3.DOWN * 4.0, 1)
	q.exclude = [get_rid(), _door.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	_ground_seen = (hit["position"] as Vector3).y if not hit.is_empty() else p.y - FLOOR
	return _ground_seen


## Klapę da się szarpać, gdy jest zamknięta, a bus stoi (albo ledwo się toczy).
func can_yank() -> bool:
	return not door_open and absf(speed()) < 1.5


func request_yank() -> void:
	if _yank_t > 0.0 or not can_yank():
		return
	_yank_t = 0.3
	if multiplayer.is_server():
		_server_yank(multiplayer.get_unique_id())
	else:
		_rpc_yank.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_yank() -> void:
	if multiplayer.is_server():
		_server_yank(multiplayer.get_remote_sender_id())


func _server_yank(peer: int) -> void:
	var pl: Player = Net.get_player(peer)
	if pl != null and can_yank() and pl.global_position.distance_to(door_point()) < 4.5:
		yanked.emit(peer)


## Szarpnięcie słychać u wszystkich (RivalCrew).
func rattle() -> void:
	_rattle.pitch_scale = randf_range(1.5, 1.8)
	_rattle.play()


# --- Paka -----------------------------------------------------------------------------------------

## Środek klapy.
func door_point() -> Vector3:
	return global_transform * Vector3(0.0, FLOOR, BACK)


## Czy za busem jest wolne miejsce na rampę (nie stoi tam auto).
func ramp_clear() -> bool:
	var f: Vector3 = forward()
	var c: Vector3 = global_position - f * (half_l + TAIL * 0.5)
	for o: Array in manager.obstacles:
		if o[3] != TrafficManager.OBS_PED and o[4] != self and _obb_hit(c, f, Vector2(1.1, TAIL * 0.5), o[0], o[6], o[5]):
			return false
	return true


## Ziemia tuż za końcem rampy (`out` metrów dalej).
func ramp_foot(out: float = 0.4) -> Vector3:
	var p: Vector3 = global_transform * Vector3(0.0, 0.0, Van.HINGE_U.z * S - 1.45 - out)
	p.y = manager.gen.ground_y(p) if is_instance_valid(manager) else global_position.y
	return p


## Próg paki: szczyt rampy.
func ramp_top() -> Vector3:
	return global_transform * Vector3(0.0, FLOOR, BACK + 0.35)


## Miejsce stojące w pace przy klapie (numer członka ekipy).
func stand_spot(i: int) -> Vector3:
	return global_transform * Vector3(0.42 if i % 2 == 0 else -0.42, FLOOR, BACK + 0.62)


func in_hold(p: Vector3, grow: float = 0.0) -> bool:
	var l: Vector3 = global_transform.affine_inverse() * p
	return absf(l.x) < HALF_W + 0.1 + grow and l.z > BACK - 0.1 - grow and l.z < FRONT + 0.1 and l.y > FLOOR - 0.35 and l.y < CEIL


## Wolne miejsce w pace na rzecz o wymiarach `size`: [ustawienie w układzie busa, zajęte pudło] albo [].
## `boxes` - co już zajęte. Najpierw nisko i przy ścianie kabiny; wysokie rzeczy w ostateczności na leżąco.
static func find_room(size: Vector3, boxes: Array[AABB]) -> Array:
	var best: Array = []
	var best_cost: float = INF
	for turn: Array in [
		[Basis.IDENTITY, 0.0], [Basis(Vector3.UP, PI * 0.5), 0.0],
		[Basis(Vector3.RIGHT, PI * 0.5), 0.7], [Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5), 0.7],
		[Basis(Vector3.BACK, PI * 0.5), 0.8], [Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), 0.8],
	]:
		var b: Basis = turn[0]
		var d := Vector3(absf(b.x.x) * size.x + absf(b.y.x) * size.y + absf(b.z.x) * size.z,
				absf(b.x.y) * size.x + absf(b.y.y) * size.y + absf(b.z.y) * size.z,
				absf(b.x.z) * size.x + absf(b.y.z) * size.y + absf(b.z.z) * size.z) + Vector3.ONE * 0.04
		var half_x: float = HALF_W - d.x * 0.5
		if half_x < 0.0:
			continue
		var z: float = FRONT - d.z * 0.5
		while z - d.z * 0.5 > BACK + STAND:
			for x: float in [half_x, -half_x, 0.0]:
				var y: float = top_under(x, z, d, boxes)
				if y + d.y > CEIL:
					continue
				var cost: float = (y - FLOOR) * 1.6 + (FRONT - z) + float(turn[1])
				if cost < best_cost:
					best_cost = cost
					var mid := Vector3(x, y + d.y * 0.5, z)
					best = [Transform3D(b, mid), AABB(mid - d * 0.5, d)]
			z -= 0.12
	return best


## Na jakiej wysokości stanie rzecz o obrysie `d` w tym miejscu (podłoga albo wierzch tego, co pod nią).
static func top_under(x: float, z: float, d: Vector3, boxes: Array[AABB]) -> float:
	var y: float = FLOOR
	for box: AABB in boxes:
		var c: Vector3 = box.get_center()
		if absf(c.x - x) < (box.size.x + d.x) * 0.5 - 0.02 and absf(c.z - z) < (box.size.z + d.z) * 0.5 - 0.02:
			y = maxf(y, box.end.y)
	return y


## Miejsce numer `n` ustawione jak `at` (układ busa) - nowe albo przesunięte.
func put_slot(n: int, at: Transform3D) -> Slot:
	var s: Slot = slots.get(n)
	if s == null:
		s = Slot.new()
		s.name = "Slot%d" % n
		s.transform = at
		add_child(s)
		slots[n] = s
	s.goal = at.origin
	return s


func remove_slot(n: int) -> void:
	if slots.has(n):
		(slots[n] as Slot).queue_free()
		slots.erase(n)
