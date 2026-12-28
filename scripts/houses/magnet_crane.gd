class_name MagnetCrane
extends Node3D
## Żuraw z magnesem na złomowisku. Dźwignia na pulpicie: co stoi w żółtym kole (do MAX_LOAD rzeczy, i gracz też), jedzie w powietrzu na taśmę
## zgniatarki. Gdy koło jest puste, magnes zdejmuje ze stosu wrak i karmi nim zgniatarkę. Środek obrotu w (0, 0, 0) na ziemi, układ osi jak w domu.
## Rzeczy wybiera host, ruch liczy każdy u siebie od tej samej chwili (RPC).

const MAX_LOAD: int = 3
const RIG_Y: float = 0.62                 ## wieniec obrotu
const JIB_Y: float = 4.77                 ## spód pasów wysięgnika
const ARM: Vector2 = Vector2(0.18, -0.34) ## wysięgnik jest przesunięty względem osi
const REST_Y: float = 2.75                ## wysokość magnesu w jeździe
const TURN: float = 1.7
const DOWN: float = 0.9
const GAP: float = 0.55                   ## przerwa między zrzutami
const WAY: float = 3.4                    ## wrak jedzie taśmą do paszczy [s]
const SAY_ITEM: Array = ["The magnet says, \"Yum. Couch. I can taste the springs.\"", "Why lift with your legs when you can lift with a crane?", "Your back says thanks. Your watch will be stopped for a while.", "Professional air transport. No carry-on."]
const SAY_CAR: Array = ["A car for a snack! The crusher's licking its teeth.", "No need to change that timing belt now.", "The owner said, \"Be right back.\" In 2009.", "From compact car to very compact car."]

@export var rig: PackedScene
@export var trolley: PackedScene
@export var magnet: PackedScene
@export var lever: PackedScene
@export var wrecks: Array[PackedScene]
@export var stock: PackedVector3Array     ## wraki na stosach, zdejmowane od końca (układ domu)
@export var stock_yaw: PackedFloat32Array
@export var stock_kind: PackedInt32Array
@export var zone: Vector3 = Vector3(-2.35, 0.04, -0.75)
@export var radius: float = 0.95
@export var drop: Vector3 = Vector3(2.25, 1.0, 2.15)
@export var lever_at: Vector3 = Vector3(-3.6, 1.06, -0.3)
@export var lever_yaw: float = 90.0
@export var crusher: NodePath

var busy: float = 0.0                     ## tyle jeszcze pracuje [s]
var _m: PackedFloat32Array                ## końce etapów bieżącego kursu [s]
var _t: float = -1.0
var _pick: Vector3
var _from: Vector3
var _hooks: Array[Hook] = []
var _items: Array = []                    ## ścieżki rzeczy
var _car: Node3D
var _car_kind: int = 0
var _cars: Array[Node3D] = []
var _left: int = 0
var _passenger: Player
var _done: int = 0
var _rig: Node3D
var _trolley: Node3D
var _magnet: Node3D
var _cable: MeshInstance3D
var _lever: Node3D
var _at := Vector3.ZERO                   ## magnes w układzie domu
var _pull: float = 0.0
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	_rig = _part(rig, self)
	_rig.position.y = RIG_Y
	_trolley = _part(trolley, _rig)
	_magnet = _part(magnet, self)
	_cable = MeshInstance3D.new()
	var rope := CylinderMesh.new()
	rope.top_radius = 0.014
	rope.bottom_radius = 0.014
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 0
	rope.material = load("res://scenes/houses/materials/zlecenia/stal.tres")
	_cable.mesh = rope
	add_child(_cable)
	var house: Node3D = get_parent()
	for i in stock.size():
		var c: Node3D = wrecks[stock_kind[i]].instantiate()
		add_child(c)
		WalkinShell.dress(c)
		c.position = stock[i] - position
		c.rotation_degrees.y = stock_yaw[i]
		_cars.append(c)
	_left = _cars.size()
	_lever = _part(lever, self)
	_lever.position = lever_at - position
	_lever.rotation_degrees.y = lever_yaw
	var spot := Pult.new()
	spot.crane = self
	add_child(spot)
	spot.position = lever_at - position - Vector3(0, 0.30, 0)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = load("res://assets/audio/ambient/interior_hum.wav")
	_hum.volume_db = -2.0
	_hum.max_distance = 26.0
	_hum.pitch_scale = 1.6
	_hum.bus = &"Effects"
	add_child(_hum)
	_at = Vector3(zone.x, REST_Y, zone.z)
	_pose()
	assert(house != null)


func _part(scene: PackedScene, to: Node3D) -> Node3D:
	var n: Node3D = scene.instantiate()
	to.add_child(n)
	WalkinShell.dress(n)
	return n


## Rzeczy stojące w kole (host i podpis u każdego).
func load_in_zone() -> Array[Grabbable]:
	var out: Array[Grabbable] = []
	var house: Node3D = get_parent()
	for node: Node in get_tree().get_nodes_in_group("grabbables"):
		var it := node as Grabbable
		if it == null or it._destroyed or it.holder_count > 0 or it.carrier != null or it.pocket_of != 0 or it.is_queued_for_deletion():
			continue
		var p: Vector3 = house.to_local(it.global_position) - zone
		if Vector2(p.x, p.z).length() < radius + 0.15 and p.y > -0.2 and p.y < 1.6:
			out.append(it)
			if out.size() == MAX_LOAD:
				break
	return out


func text() -> String:
	if busy > 0.0:
		return ""
	var n: int = load_in_zone().size()
	if n > 0:
		return "Magnet: onto the belt (%d in the circle)" % n
	return "Magnet: feed the crusher a car" if _left > 0 else "Magnet: take a flight (stand in the circle)"


## Pulpit i zdjęcia (tools/preview/house_shots).
func interact() -> void:
	ask()


func ask() -> void:
	if busy > 0.0:
		return
	if multiplayer.is_server():
		_server_go()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_go()


func _server_go() -> void:
	if busy > 0.0:
		return
	var paths: Array = []
	for it in load_in_zone():
		paths.append(it.get_path())
	var car: int = _left - 1 if paths.is_empty() and not _anyone_in_zone() else -1
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_go(paths, car, randi() & 0xFFFF)
	else:
		_rpc_go.rpc(paths, car, randi() & 0xFFFF)


func _anyone_in_zone() -> bool:
	for node: Node in get_tree().get_nodes_in_group("players"):
		if _in_zone(node as Node3D):
			return true
	return false


func _in_zone(n: Node3D) -> bool:
	var p: Vector3 = (get_parent() as Node3D).to_local(n.global_position) - zone
	return Vector2(p.x, p.z).length() < radius and absf(p.y) < 0.8


@rpc("authority", "call_local", "reliable")
func _rpc_go(paths: Array, car: int, roll: int) -> void:
	_items = paths
	_car = _cars[car] if car >= 0 else null
	if _car != null:
		_left = car
		_car_kind = stock_kind[car]
	_pick = stock[car] + Vector3(0, 0.62, 0) if _car != null else Vector3(zone.x, zone.y + 0.9, zone.z)
	_from = _at
	_t = 0.0
	_done = 0
	_pull = 1.0
	_m = _marks()
	busy = _m[5]
	_hum.play()
	GearFx.sound(get_tree(), "res://assets/audio/wlamanie/zapadka.wav", to_global(lever_at - position), 3.0, 0.8, 20.0)
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.global_position.distance_to(global_position) < 14.0:
		var lines: Array = SAY_CAR if _car != null else SAY_ITEM
		get_tree().call_group("hud", "show_alert", lines[roll % lines.size()], "CartoonPanel")


## Etapy: obrót do ładunku, w dół, w górę, obrót nad taśmę, zrzuty, powrót nad koło.
func _marks() -> PackedFloat32Array:
	var a: float = TURN if _car != null else 0.5
	var b: float = a + DOWN
	var c: float = b + DOWN
	var d: float = c + TURN
	return PackedFloat32Array([a, b, c, d, d + 0.35 + GAP * maxi(_items.size(), 1), d + 0.35 + GAP * maxi(_items.size(), 1) + TURN])


func _physics_process(delta: float) -> void:
	_pull = move_toward(_pull, 0.0, delta * 0.8)
	_lever.rotation.x = 0.75 * sin(PI * clampf(_pull, 0.0, 1.0))
	if _t < 0.0:
		return
	var before: float = _t
	_t += delta
	busy = maxf(busy - delta, 0.0)
	var m: PackedFloat32Array = _m
	var high := Vector3(_pick.x, maxf(REST_Y, _pick.y + 0.9), _pick.z)
	var over := Vector3(drop.x, maxf(REST_Y, drop.y + 1.7), drop.z)
	var rest := Vector3(zone.x, REST_Y, zone.z)
	if _t < m[0]:
		_at = _swing(_from, high, _t / m[0])
	elif _t < m[1]:
		_at = high.lerp(_pick, smoothstep(0.0, 1.0, (_t - m[0]) / DOWN))
	elif _t < m[2]:
		if before < m[1]:
			_clang()
		_at = _pick.lerp(high, smoothstep(0.0, 1.0, (_t - m[1]) / DOWN))
	elif _t < m[3]:
		_at = _swing(high, over, (_t - m[2]) / TURN)
	elif _t < m[4]:
		_at = over
		while _done < maxi(_items.size(), 1) and _t > m[3] + 0.35 + GAP * _done:
			_let_go(_done)
			_done += 1
	elif _t < m[5]:
		_at = _swing(over, rest, (_t - m[4]) / TURN)
	else:
		_t = -1.0
		busy = 0.0
		_at = rest
		_hum.stop()
	_pose()
	_carry()


## Droga po łuku wokół osi, a nie na skróty przez kabinę.
func _swing(a: Vector3, b: Vector3, k: float) -> Vector3:
	k = smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0))
	var c := Vector3(position.x, 0.0, position.z)
	var p := Vector2(a.x - c.x, a.z - c.z)
	var q := Vector2(b.x - c.x, b.z - c.z)
	var ang: float = lerp_angle(p.angle(), q.angle(), k)
	var r: float = lerpf(p.length(), q.length(), k)
	return Vector3(c.x + cos(ang) * r, lerpf(a.y, b.y, k), c.z + sin(ang) * r)


func _pose() -> void:
	var p: Vector3 = _at - position
	var r: float = Vector2(p.x, p.z).length()
	# wysięgnik biegnie obok osi: obrót poprawiony o jego przesunięcie
	_rig.rotation.y = atan2(p.x, p.z) - asin(clampf(ARM.x / maxf(r, 0.3), -1.0, 1.0))
	_trolley.position = Vector3(ARM.x, JIB_Y - RIG_Y, sqrt(maxf(r * r - ARM.x * ARM.x, 0.0)))
	_magnet.position = p
	_magnet.rotation.y = _rig.rotation.y
	var top: float = JIB_Y - 0.12
	var low: float = p.y + 0.48
	_cable.position = Vector3(p.x, (top + low) * 0.5, p.z)
	_cable.scale.y = maxf(top - low, 0.01)


func _clang() -> void:
	var house: Node3D = get_parent()
	var at: Vector3 = house.to_global(_at)
	GearFx.sound(get_tree(), "res://assets/audio/items/wieko_trzask.wav", at, 6.0, 0.6, 40.0)
	GearFx.word(get_tree(), "CLANG!", at + Vector3.UP * 0.4, Color(1.0, 0.85, 0.30))
	GearFx.puff(get_tree(), at, Color(1.0, 0.86, 0.40), 14, 2.2, 0.06, 0.4, -2.0)
	_hooks.clear()
	var n: int = _items.size()
	for i in n:
		var it := get_node_or_null(_items[i]) as Grabbable
		var h := Hook.new()
		add_child(h)
		h.crane = self
		h.side = Vector3.ZERO if n == 1 else Vector3(cos(TAU * i / n), 0.0, sin(TAU * i / n)) * 0.38
		_hooks.append(h)
		if it != null and not it._destroyed and it.holder_count == 0:
			h.turn = it.global_basis.orthonormalized()
			h.item = it
			it.set_carrier(h)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if _car == null and me != null and me.is_local and me.vehicle == null and _in_zone(me):
		_passenger = me
		get_tree().call_group("hud", "show_alert", "The magnet's got your belt buckle! [%s] to unbuckle." % Settings.event_text("jump"), "CartoonPanel")


func _carry() -> void:
	if _car != null and _t >= 0.0:
		if _t >= _m[1] and _done == 0:
			_car.position = _at - position - Vector3(0, 0.60, 0)
			_car.rotation.y = _rig.rotation.y + deg_to_rad(90.0)
			_car.rotation.z = 0.05 * sin(_t * 3.1)
	if _passenger != null:
		if not is_instance_valid(_passenger) or _passenger.is_down() or Input.is_action_just_pressed("jump"):
			_passenger = null
		else:
			_passenger.global_position = (get_parent() as Node3D).to_global(_at - Vector3(0, 1.95, 0))
			_passenger.velocity = Vector3.ZERO


func _let_go(i: int) -> void:
	GearFx.sound(get_tree(), "res://assets/audio/domy/pstryk.wav", _magnet.global_position, 4.0, 0.7, 24.0)
	if i < _hooks.size():
		if is_instance_valid(_hooks[i].item) and _hooks[i].item.carrier == _hooks[i]:
			_hooks[i].item.set_carrier(null)
		_hooks[i].queue_free()
	if _car != null:
		_ride(_car)
		_car = null
	_passenger = null


## Wrak zjeżdża na taśmę i jedzie do paszczy; w szczękach zamienia się w kostkę.
func _ride(car: Node3D) -> void:
	var c := get_node_or_null(crusher) as Crusher
	var way: Vector3 = c.belt_end - c.belt_start
	var tilt: float = atan2(way.y, way.x)
	var a: Vector3 = c.position + c.belt_start + way * 0.18 - position + Vector3.UP * 0.05
	var b: Vector3 = c.position + c.chamber + Vector3(0.1, 0.0, 0.0) - position
	var tw := create_tween()
	tw.tween_property(car, "position", a, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(car, "rotation", Vector3(-tilt, PI * 0.5, 0.0), 0.3)
	tw.tween_property(car, "position", b, WAY)
	tw.parallel().tween_property(car, "scale", Vector3(0.82, 0.9, 0.62), WAY).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	tw.tween_callback(c.press_model.bind(wrecks[_car_kind]))
	tw.tween_interval(Crusher.CLOSE_TIME)
	tw.tween_callback(car.queue_free)


func _exit_tree() -> void:
	for h in _hooks:
		if is_instance_valid(h) and h.item != null and is_instance_valid(h.item) and h.item.carrier == h:
			h.item.set_carrier(null)


## Miejsce pod magnesem dla jednej rzeczy (Grabbable.set_carrier).
class Hook extends Node3D:
	var crane: MagnetCrane
	var item: Grabbable
	var side: Vector3
	var turn := Basis.IDENTITY

	func begin_carry(_size: Vector3, _mass: float) -> void:
		pass

	func end_carry() -> void:
		pass

	func carry_transform(size: Vector3) -> Transform3D:
		var half: float = (absf(turn.x.y) * size.x + absf(turn.y.y) * size.y + absf(turn.z.y) * size.z) * 0.5
		var house: Node3D = crane.get_parent()
		return Transform3D(Basis(Vector3.UP, 0.10 * sin(crane._t * 2.0)) * turn, house.to_global(crane._at + side) - Vector3.UP * (half + 0.01))


class Pult extends Area3D:
	var crane: MagnetCrane

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.56, 0.90, 0.56)
		cs.shape = box
		add_child(cs)

	func interact_text() -> String:
		return crane.text()

	func interact() -> void:
		crane.ask()
