class_name FreightHoist
extends Node3D
## Podnośnik towarowy w fabryce: platforma między halą a podestem przed biurem. Z parą (SteamWorks) jedzie sam i gładko, bez pary trzeba kręcić korbą;
## ciężar ponad heavy kg bez pary zrywa hamulec i platforma spada z hukiem. Środek platformy na dole w (0, 0, 0), otwarta na +Z (hala) i +X (podest).
## Z `motor` to kosz na linie za oknem czwartego piętra (kamienica): lekkie rzeczy omijają schody, za ciężkie spadają na chodnik.
## Położenie liczy host, reszta za nim nadąża. Pod platformą nikogo nie zgniecie: czeka.

const CRANK: float = 0.34                 ## jedno pokręcenie [m]
const CRANK_SPEED: float = 0.75
const PERSON: float = 80.0

@export var platform: PackedScene
@export var crank: PackedScene
@export var gate: PackedScene
@export var works: NodePath = ^"../Helena"
@export var top: float = 2.70
@export var size: Vector3 = Vector3(1.56, 0.06, 1.14)
@export var roof: float = 4.95            ## krążki lin
@export var heavy: float = 130.0          ## udźwig bez pary (albo silnika) [kg]
@export var drive: float = 0.62           ## z parą [m/s]
@export var fall: float = 3.2
@export var hurt: float = 5.0             ## z taką prędkością ponad miarę [m/s] uderza to, co spadło razem z platformą
@export var motor: bool = false           ## własny silnik zamiast pary i korby (kosz za oknem kamienicy): do `heavy` kg jedzie, powyżej zrywa
@export var sides: float = 0.0            ## wysokość burt z boków i klapy od +Z [m]; 0 = goła platforma
@export var flap: PackedScene
@export var gate_front: bool = false      ## szlaban od strony -Z (okno) zamiast +X (podest)
@export var ropes: PackedFloat32Array = [-0.30, 0.30]        ## liny: x
@export var rope_z: float = -0.52
@export var rope_low: float = 0.08        ## od podłogi do zaczepu liny
@export var posts: PackedVector3Array     ## osie korb: na dole, na podeście
@export var post_yaw: PackedFloat32Array = [0.0, 0.0]
@export var gate_at: Vector3 = Vector3(0.86, 3.70, -0.55)
@export var gate_yaw: float = -90.0

var y: float = 0.0
var goal: float = 0.0                     ## dokąd jedzie
var falling: bool = false
var _rise: bool = true                    ## kierunek: zmienia się dopiero na końcu drogi
var crashes: int = 0
var _body: AnimatableBody3D
var _ropes: Array[MeshInstance3D] = []
var _cranks: Array[Node3D] = []
var _gate: Node3D
var _flap: Node3D
var _front: CollisionShape3D
var _wall: CollisionShape3D
var _turn: float = 0.0
var _speed: float = 0.0
var _held: bool = false          ## ktoś stoi pod spodem: platforma czeka (gość wie to od hosta)
var _sent: float = 0.0
var _said: float = 0.0
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	_body = AnimatableBody3D.new()
	_body.name = "Platforma"
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position.y = -size.y * 0.5
	_body.add_child(cs)
	var look: Node3D = platform.instantiate()
	_body.add_child(look)
	WalkinShell.dress(look)
	if sides > 0.0:
		for s: float in [-1.0, 1.0]:
			_box(_body, Vector3(0.05, sides, size.z), Vector3(s * (size.x * 0.5 - 0.025), sides * 0.5, 0.0))
		_front = _box(_body, Vector3(size.x, sides, 0.05), Vector3(0.0, sides * 0.5, size.z * 0.5 - 0.025))
	if flap != null:
		_flap = flap.instantiate()
		_body.add_child(_flap)
		WalkinShell.dress(_flap)
		_flap.position = Vector3(0.0, 0.0, size.z * 0.5 - 0.02)
	for x: float in ropes:
		var rope := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.012
		c.bottom_radius = 0.012
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 0
		c.material = load("res://scenes/houses/materials/zlecenia/stal.tres")
		rope.mesh = c
		rope.position = Vector3(x, 0.0, rope_z)
		add_child(rope)
		_ropes.append(rope)
	for i in posts.size():
		var h := Node3D.new()
		add_child(h)
		h.position = posts[i]
		h.rotation_degrees.y = post_yaw[i]
		if crank != null:
			var k: Node3D = crank.instantiate()
			h.add_child(k)
			WalkinShell.dress(k)
			_cranks.append(k)
		var p := Post.new()
		p.hoist = self
		h.add_child(p)
	var g := Node3D.new()
	add_child(g)
	g.position = gate_at
	g.rotation_degrees.y = gate_yaw
	_gate = gate.instantiate()
	g.add_child(_gate)
	WalkinShell.dress(_gate)
	var stop := StaticBody3D.new()
	stop.collision_layer = 1
	stop.collision_mask = 0
	add_child(stop)
	_wall = CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(size.x, 1.0, 0.06) if gate_front else Vector3(0.06, 1.0, size.z)
	_wall.shape = wall
	stop.add_child(_wall)
	stop.position = Vector3(0.0, top + 0.5, gate_at.z) if gate_front else Vector3(gate_at.x, top + 0.5, 0.0)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = load("res://assets/audio/domy/kolowrotek.wav")
	_hum.volume_db = -3.0
	_hum.max_distance = 22.0
	_hum.bus = &"Effects"
	add_child(_hum)
	_pose()
	if not multiplayer.is_server():
		_rpc_hello.rpc_id(1)


## Kto dołączył w trakcie, pyta o położenie.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello() -> void:
	if multiplayer.is_server():
		_rpc_at.rpc_id(multiplayer.get_remote_sender_id(), y, goal, falling, _held)


func _box(to: Node3D, box: Vector3, at: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	cs.shape = shape
	cs.position = at
	to.add_child(cs)
	return cs


func powered() -> bool:
	if motor:
		return true
	var w := get_node_or_null(works) as SteamWorks
	return w != null and w.running()


## Co stoi na platformie: [masa, rzeczy].
func load_on() -> Array:
	var kg: float = 0.0
	var items: Array[Grabbable] = []
	for node: Node in get_tree().get_nodes_in_group("grabbables"):
		var it := node as Grabbable
		if it == null or it._destroyed or it.pocket_of != 0:
			continue
		var p: Vector3 = to_local(it.global_position)
		if absf(p.x) < size.x * 0.5 and absf(p.z) < size.z * 0.5 and p.y > y - 0.1 and p.y < y + 1.8:
			kg += it.mass
			items.append(it)
	for node: Node in get_tree().get_nodes_in_group("players"):
		var p: Vector3 = to_local((node as Node3D).global_position)
		if absf(p.x) < size.x * 0.5 and absf(p.z) < size.z * 0.5 and p.y > y - 0.15 and p.y < y + 1.0:
			kg += PERSON
	return [kg, items]


func _someone_below() -> bool:
	for node: Node in get_tree().get_nodes_in_group("players"):
		var p: Vector3 = to_local((node as Node3D).global_position)
		if absf(p.x) < size.x * 0.5 + 0.25 and absf(p.z) < size.z * 0.5 + 0.25 and p.y < y - 0.3 and y < 2.2 + p.y:
			return true
	return false


func text() -> String:
	if falling or (absf(goal - y) > 0.01 and powered()):
		return ""
	if motor:
		return "Basket: %s (%d of %d kg)" % ["up" if _rise else "down", roundi(load_on()[0]), roundi(heavy)]
	return ("Hoist: %s (steam)" if powered() else "Hoist: turn the crank %s") % ("up" if _rise else "down")


## Zdjęcia (tools/preview/house_shots).
func interact() -> void:
	ask()


func ask() -> void:
	if multiplayer.is_server():
		_server_ask()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_ask()


func _server_ask() -> void:
	if falling:
		return
	var kg: float = load_on()[0]
	if (motor or not powered()) and kg > heavy:
		if _rise:
			_send(&"_rpc_say", [("%d kg! The motor hummed and took offense." if motor else "%d kg! The crank won't budge. Light a fire under Helen.") % roundi(kg)])
		else:
			falling = true
			goal = 0.0
			_send(&"_rpc_say", [("THE ROPE GAVE OUT! %d kg headed for the sidewalk!" if motor else "THE BRAKE GAVE OUT! %d kg moving on its own!") % roundi(kg)])
		return
	if powered():
		goal = top if _rise else 0.0
		return
	goal = clampf(goal + (CRANK if _rise else -CRANK), 0.0, top)


func _send(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


@rpc("authority", "call_local", "reliable")
func _rpc_say(line: String) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_at(now: float, to: float, drop: bool, held: bool) -> void:
	goal = to
	_held = held
	falling = drop
	if absf(now - y) > 0.25:
		y = now


@rpc("authority", "call_local", "reliable")
func _rpc_crash() -> void:
	crashes += 1
	var at: Vector3 = to_global(Vector3.ZERO)
	GearFx.sound(get_tree(), "res://assets/audio/items/wieko_trzask.wav", at, 8.0, 0.5, 45.0)
	GearFx.word(get_tree(), "KABOOM!", at + Vector3.UP * 1.6, Color(1.0, 0.72, 0.25))
	GearFx.puff(get_tree(), at, Color(0.80, 0.76, 0.70), 34, 3.0, 0.2, 1.2, 0.2)
	HeistSession.noise(at, 1.0, "hoist")


func _physics_process(delta: float) -> void:
	_said = maxf(_said - delta, 0.0)
	var before: float = y
	if falling:
		_speed = minf(_speed + delta * 6.0, fall)
	else:
		_speed = drive if powered() else CRANK_SPEED
	if multiplayer.is_server():
		_held = goal < y - 0.001 and _someone_below()
		if _held and _said <= 0.0:
			_said = 4.0
			_send(&"_rpc_say", ["There's somebody under the platform! The hoist has more sense than they do."])
	if _held:
		_speed = 0.0
	y = move_toward(y, goal, _speed * delta)
	if y <= 0.01:
		_rise = true
	elif y >= top - 0.01:
		_rise = false
	if falling and y <= 0.001:
		falling = false
		_speed = 0.0
		if multiplayer.is_server():
			for it: Grabbable in load_on()[1]:
				it._apply_damage(hurt, Time.get_ticks_msec() / 1000.0)
			_send(&"_rpc_crash", [])
	var moving: bool = absf(y - before) > 0.0001
	_turn += (y - before) * 9.0
	if moving != _hum.playing:
		_hum.playing = moving
	if moving:
		_body.constant_linear_velocity = Vector3.ZERO
		_wake()
	_pose()
	if multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sent -= delta
		if _sent <= 0.0 and (moving or absf(goal - y) > 0.001):
			_sent = 0.1
			WorldGenerator.tell_crew(self, &"_rpc_at", [y, goal, falling, _held], false)


## Uśpione rzeczy nie pojechałyby z platformą.
func _wake() -> void:
	if not multiplayer.is_server():
		return
	for it: Grabbable in load_on()[1]:
		if it.sleeping:
			it.sleeping = false


func _pose() -> void:
	_body.position.y = y + size.y
	for rope in _ropes:
		var low: float = y + size.y + rope_low
		rope.position.y = (roof + low) * 0.5
		rope.scale.y = maxf(roof - low, 0.01)
	for c in _cranks:
		c.rotation.z = _turn
	var shut: bool = y < top - 0.12
	_wall.disabled = not shut
	_gate.rotation.z = move_toward(_gate.rotation.z, 0.0 if shut else 1.45, 0.05)
	var landed: bool = y < 0.15
	if _front != null:
		_front.disabled = landed
	if _flap != null:
		_flap.rotation.x = move_toward(_flap.rotation.x, 1.5 if landed else 0.0, 0.06)


class Post extends Area3D:
	var hoist: FreightHoist

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.44, 0.62, 0.40)
		cs.shape = box
		add_child(cs)

	func interact_text() -> String:
		return hoist.text()

	func interact() -> void:
		hoist.ask()
