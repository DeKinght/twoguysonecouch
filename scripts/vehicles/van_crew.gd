class_name VanCrew
extends Node3D
## Robota pasażera w jadącym busie (dziecko Van, ścieżka ".../Crew" u wszystkich): wychyla się z okna, rzuca
## ulotkami firmy do skrzynek na listy, łapie rzeczy z chodnika i ciska nimi, a w razie czego przechodzi na pakę.
##
## O wszystkim decyduje host (net_lean i held w busie). Lot ulotki liczy każdy u siebie tak samo, trafienia host.

const WINDOW: Vector3 = Vector3(-0.98, 1.13, 0.62)     ## oko wychylonego pasażera [j. modelu]
const HAND: Vector3 = Vector3(-1.32, 1.0, 0.95)        ## trzymana rzecz
const COOLDOWN: float = 0.32
const SPEED: float = 19.0
const G: float = 9.8
const LIFE: float = 3.0
const AIM_CONE: float = 0.22                           ## [rad] w takim kącie rzut sam bierze poprawkę na skrzynkę
const AIM_FAR: float = 30.0
const BOX_HIT: float = 0.8
const REACH: float = 2.6                               ## z takiej odległości od ręki da się coś złapać
const SNATCH_KG: float = 60.0
const DELIVERED_FOR: float = 240.0                     ## [s] tyle skrzynka jest "obsłużona"

var van: Van
var held: Grabbable = null                             ## host: co pasażer trzyma za oknem
var mail_done: Dictionary = {}                         ## skrzynka -> do kiedy obsłużona (u wszystkich)

var _flying: Array = []                                ## [węzeł, pozycja, prędkość, wiek, kto]
var _wait: Dictionary = {}                             ## gracz -> kiedy znów może rzucić (host)
var _boxes: Array = []                                 ## [numer w GardenProps, miejsce]
var _boxes_of: GardenProps = null
var _t: float = 0.0
var _paper: Mesh
var _mat: StandardMaterial3D
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	van = get_parent() as Van
	var roll := CylinderMesh.new()
	roll.top_radius = 0.055
	roll.bottom_radius = 0.055
	roll.height = 0.34
	roll.radial_segments = 8
	roll.rings = 1
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color("fff3d6")
	_mat.roughness = 1.0
	roll.material = _mat
	_paper = roll
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 5.0
	_sound.max_distance = 45.0
	add_child(_sound)


func leaning(seat: int) -> bool:
	return seat > Van.SEAT_DRIVER and (van.net_lean & (1 << seat)) != 0


## Miejsce wychylonego: ciało do pasa w oknie, oko nad WINDOW.
func window_transform() -> Transform3D:
	return van.global_transform * Transform3D(Basis(Vector3.UP, PI), WINDOW * Van.S - Vector3(0.0, 0.9, 0.0))


# --- Wejście pasażera (własny gracz, co klatkę fizyki) ----------------------------------------------

func passenger_input(player: Player) -> void:
	var free: bool = not Settings.input_blocked()
	var lean: bool = free and Input.is_action_pressed("lean")
	if lean != leaning(player.seat):
		_ask(&"_rpc_lean", [lean])
	if not free:
		return
	if Input.is_action_just_pressed("grab"):
		_ask(&"_rpc_throw", [player.view_direction()])
	if Input.is_action_just_pressed("jump"):
		player.leave_to_bed = true
		van.request_exit()


## E przy wychyleniu: łap. Zwraca false, gdy nie ma czego - wtedy E wysiada jak zwykle.
func try_snatch(seat: int) -> bool:
	if not leaning(seat):
		return false
	_ask(&"_rpc_snatch", [])
	return true


func _ask(method: StringName, args: Array) -> void:
	if multiplayer.is_server():
		callv(method, args)
	else:
		callv(&"rpc_id", [1, method] + args)


func _sender() -> int:
	var id: int = multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


# --- Host ---------------------------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_lean(on: bool) -> void:
	var seat: int = van.seat_of(_sender())
	if multiplayer.is_server() and seat > Van.SEAT_DRIVER:
		van.net_lean = (van.net_lean | (1 << seat)) if on else (van.net_lean & ~(1 << seat))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_throw(dir: Vector3) -> void:
	var by: int = _sender()
	if not multiplayer.is_server() or van.seat_of(by) <= Van.SEAT_DRIVER or not dir.is_finite() or float(_wait.get(by, 0.0)) > _t:
		return
	_wait[by] = _t + COOLDOWN
	dir = dir.normalized()
	var from: Vector3 = van.global_transform * (WINDOW * Van.S) + dir * 0.4
	if is_instance_valid(held):
		_let_go(van.linear_velocity + dir * clampf(260.0 / held.mass, 7.0, 15.0) + Vector3.UP * 1.5)
		return
	var vel: Vector3 = van.linear_velocity + dir * SPEED
	var target: Vector3 = aimed_box(from, dir)
	if target != Vector3.INF:
		var time: float = maxf(from.distance_to(target) / SPEED, 0.12)
		vel = (target - from) / time + Vector3.UP * G * time * 0.5
	_all(&"_rpc_fly", [from, vel, by])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_snatch() -> void:
	var by: int = _sender()
	if not multiplayer.is_server() or not leaning(van.seat_of(by)):
		return
	if is_instance_valid(held):
		_let_go(van.linear_velocity)
		return
	var props: GardenProps = _props()
	var i: int = snatch_target()
	if props == null or i < 0:
		return
	props.request_take(i)
	held = props.item_of(i)
	if held == null:
		return
	held.freeze_here()
	held.add_collision_exception_with(van)
	_all(&"_rpc_snatched", [])
	if van.linear_velocity.length() > 4.0:
		_score("snatch")


## Rzecz z chodnika w zasięgu ręki (numer w GardenProps) albo -1.
func snatch_target() -> int:
	var props: GardenProps = _props()
	return props.nearest_loose(van.global_transform * (HAND * Van.S), REACH, SNATCH_KG) if props != null else -1


func _let_go(vel: Vector3) -> void:
	var item: Grabbable = held
	held = null
	item.freeze = false
	item.linear_velocity = vel
	item.angular_velocity = Vector3(3.0, 1.0, 4.0)
	var ref: WeakRef = weakref(item)       # chybiony rzut może ją rozbić, zanim minie czas
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		var thrown := ref.get_ref() as Grabbable
		if thrown != null and is_instance_valid(van):
			thrown.remove_collision_exception_with(van))
	_all(&"_rpc_snatched", [])


## Skrzynka, w którą celuje rzut (z małą poprawką), albo INF.
func aimed_box(from: Vector3, dir: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	var least: float = AIM_CONE
	for b: Array in boxes():
		var to: Vector3 = (b[1] as Vector3) - from
		if to.length() < AIM_FAR and not is_done(b[0]):
			var angle: float = dir.angle_to(to)
			if angle < least:
				least = angle
				best = b[1]
	return best


func is_done(i: int) -> bool:
	return float(mail_done.get(i, 0.0)) > _t


## Skrzynki na listy w mieście: [numer, środek otworu].
func boxes() -> Array:
	var props: GardenProps = _props()
	if props == null:
		return []
	if props != _boxes_of:
		_boxes_of = props
		_boxes = props.places_of(["skrzynka_0", "skrzynka_1", "skrzynka_2", "skrzynka_pocztowa", "gazetomat"], 1.1)
	return _boxes


func _props() -> GardenProps:
	var world := get_tree().get_first_node_in_group("world_generator") as WorldGenerator
	return world.props if world != null else null


func _score(id: String) -> void:
	var drive := DriveStyle.of(get_tree())
	if drive != null:
		drive.add(id)


func _physics_process(delta: float) -> void:
	_t += delta
	if multiplayer.is_server():
		for seat in range(1, Van.SEAT_COUNT):
			if van.net_seats[seat] == 0 and (van.net_lean & (1 << seat)) != 0:
				van.net_lean &= ~(1 << seat)
		if held != null and not is_instance_valid(held):
			held = null
		if held != null:
			held.global_transform = van.global_transform * Transform3D(Basis(Vector3.UP, 0.4), HAND * Van.S)
			if van.net_lean == 0 or held.holder_count > 0:   # schował się do kabiny: rzecz zostaje na ulicy
				_let_go(van.linear_velocity)
	for k in range(_flying.size() - 1, -1, -1):
		var f: Array = _flying[k]
		var from: Vector3 = f[1]
		f[2] += Vector3.DOWN * G * delta
		f[1] = from + (f[2] as Vector3) * delta
		f[3] += delta
		var node: Node3D = f[0]
		node.global_position = f[1]
		node.rotate_object_local(Vector3.RIGHT, delta * 17.0)
		if f[3] > LIFE or _landed(from, f[1], f):
			node.queue_free()
			_flying.remove_at(k)


## Czy ulotka w coś trafiła na odcinku a-b; host liczy też punkty.
func _landed(a: Vector3, b: Vector3, f: Array) -> bool:
	var host: bool = multiplayer.is_server()
	for box: Array in boxes():
		var p: Vector3 = box[1]
		if absf(p.x - b.x) < 3.0 and absf(p.z - b.z) < 3.0 and not is_done(box[0]) \
				and Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) < BOX_HIT:
			if host:
				_all(&"_rpc_mail", [box[0]])
				_score("mailbox")
			return true
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 4 | Pedestrian.LAYER | GardenProps.PROP_LAYER, [van.get_rid(), van.door_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	if host:
		var ped := hit["collider"] as Pedestrian
		if ped != null and ped.is_standing():
			var push: Vector3 = (f[2] as Vector3).normalized() * 2.2
			PedestrianManager.instance.knock(ped, push, 1.2, true, "rzecz", f[4])
			_score("ped_hit")
		elif hit["collider"] is TrafficCar and not (hit["collider"] as TrafficCar).parked:
			var car := hit["collider"] as TrafficCar
			car.manager.honk(car)
			get_tree().call_group("road_events", "on_car_hit", car)
			_score("car_hit")
	return true


# --- U wszystkich ----------------------------------------------------------------------------------------

func _all(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


@rpc("authority", "call_local", "reliable")
func _rpc_fly(from: Vector3, vel: Vector3, by: int) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _paper
	node.top_level = true
	add_child(node)
	node.global_position = from
	node.rotation = Vector3(0, randf() * TAU, PI * 0.5)
	_flying.append([node, from, vel, 0.0, by])
	_play("res://assets/audio/items/szust.wav", randf_range(0.95, 1.15))


@rpc("authority", "call_local", "reliable")
func _rpc_mail(i: int) -> void:
	mail_done[i] = _t + DELIVERED_FOR
	_play("res://assets/audio/items/klapka.wav", randf_range(0.95, 1.05))


@rpc("authority", "call_local", "reliable")
func _rpc_snatched() -> void:
	_play("res://assets/audio/items/szust.wav", 0.8)


func _play(path: String, pitch: float) -> void:
	if ResourceLoader.exists(path):
		_sound.stream = load(path)
		_sound.pitch_scale = pitch
		_sound.play()
