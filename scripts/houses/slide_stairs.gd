class_name SlideStairs
extends Node3D
## Schody w starym dworze: po pociągnięciu wajchy ("NIE CIĄGNĄĆ") stopnie kładą się i robi się zjeżdżalnia. Kto na nich stoi, jedzie na dół,
## a meble zjeżdżają same, powoli i bez szkód - tak się znosi kanapę z piętra. Po chwili stopnie wracają.
## Początek = dół biegu w połowie szerokości, bieg idzie w +Z. Gładką rampę (kolizję) stawia dom; stopnie to zab_stopien.glb.

const TIME: float = 9.0
const FLIP: float = 0.5
const REST: float = 2.0
const SPEED: float = 3.0                  ## meble zjeżdżają najwyżej tak szybko [m/s]

@export var count: int = 17
@export var rise: float = 0.1876
@export var run: float = 0.247
@export var width: float = 1.1
@export var lever_at: Vector3 = Vector3(-0.60, 1.0, 1.6)     ## środek tablicy z wajchą
@export var lever_yaw: float = -90.0

var left: float = 0.0
var rest: float = 0.0
var rides: int = 0                        ## ilu graczy zjechało (testy)
var _k: float = 0.0
var _steps: Array[Node3D] = []
var _arm: Node3D
var _area: Area3D
var _calm: float = 0.0
var _angle: float = 0.0


func _ready() -> void:
	_angle = atan2(rise, run)
	var scene: PackedScene = load("res://assets/models/zlecenia/zab_stopien.glb")
	for i in count:
		var s: Node3D = scene.instantiate()
		add_child(s)
		WalkinShell.dress(s)
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 40.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_steps.append(s)
	_pose(0.0)
	var plate := Lever.new()
	plate.stairs = self
	add_child(plate)
	plate.position = lever_at
	plate.rotation_degrees.y = lever_yaw
	_arm = plate.arm
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = Player.PLAYERS_LAYER | 4
	_area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 1.5, Vector2(run, rise).length() * count + 0.2)
	cs.shape = box
	_area.add_child(cs)
	add_child(_area)
	_area.position = Vector3(0, rise * count * 0.5, run * count * 0.5) + Vector3(0, cos(_angle), -sin(_angle)) * 0.72
	_area.rotation.x = -_angle
	set_process(false)
	set_physics_process(false)


func ready_for() -> bool:
	return left <= 0.0 and rest <= 0.0


func pull() -> void:
	if not ready_for():
		return
	if multiplayer.is_server():
		_go()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server() and ready_for():
		_go()


func _go() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_slide(randi() & 0xFFFF)
	else:
		_rpc_slide.rpc(randi() & 0xFFFF)
	HeistSession.noise(global_position, 0.35, "schody")


const SAY: Array = ["The stairs lay down. We're next.", "A slide! The couch has right of way.", "The poor man's elevator.", "Kevin's already at the bottom. Kevin didn't want to be."]


@rpc("authority", "call_local", "reliable")
func _rpc_slide(roll: int) -> void:
	left = TIME
	set_process(true)
	set_physics_process(true)
	_sound("van/handbrake_on", 4.0)
	_sound("items/wieko_trzask", 3.0)
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			rest = REST
			_sound("items/wieko_trzask", 0.0)
	elif rest > 0.0:
		rest = maxf(rest - delta, 0.0)
	_k = move_toward(_k, 1.0 if left > 0.0 else 0.0, delta / FLIP)
	_pose(_k)
	if _arm != null:
		_arm.rotation.x = 1.5 * ease(_k, 0.4)
	if _k <= 0.0 and left <= 0.0 and rest <= 0.0:
		set_process(false)
		set_physics_process(false)


## k = 1: stopnie leżą równo z pochylnią (kładą się falą od góry).
func _pose(k: float) -> void:
	for i in _steps.size():
		var q: float = clampf(k * 1.6 - 0.6 * (1.0 - float(i) / maxf(count - 1, 1)), 0.0, 1.0)
		q = q * q * (3.0 - 2.0 * q)
		_steps[i].position = Vector3(0, (i + 1) * rise - rise * 0.5 * q, (i + 0.5) * run)
		_steps[i].rotation.x = -_angle * q


func _physics_process(delta: float) -> void:
	_calm = maxf(_calm - delta, 0.0)
	if left <= 0.0 or _k < 0.35:
		return
	var down: Vector3 = global_basis * Vector3(0, -sin(_angle), -cos(_angle))
	for body in _area.get_overlapping_bodies():
		if body is Player:
			var p := body as Player
			if p.is_local and not p.is_down() and _calm <= 0.0 and to_local(p.global_position).y > 0.35:
				_calm = 2.0
				rides += 1
				p.knock_down(down * 5.5 + Vector3.UP * 0.6, 1.5, 0.2)
		elif body is Grabbable and multiplayer.is_server():
			var it := body as Grabbable
			if it.holder_count > 0 or it.carrier != null or it.freeze or it.haunted:
				continue
			it.sleeping = false
			it.touched = true
			var v: float = it.linear_velocity.dot(down)
			it.linear_velocity = it.linear_velocity.lerp(down * minf(maxf(v, 0.0) + 9.0 * delta + 0.4, SPEED), 0.35)
			it.angular_velocity *= 0.86


func _sound(file: String, db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 30.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.global_position = global_position + Vector3.UP * rise * count * 0.5
	a.play()


## Tablica z gargulcem na boku schodów; za wajchę łapie się [użyj].
class Lever extends StaticBody3D:
	var stairs: SlideStairs
	var arm: Node3D

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.36, 0.62, 0.30)
		cs.shape = box
		cs.position = Vector3(0, 0.04, 0.10)
		add_child(cs)
		arm = (load("res://assets/models/zlecenia/zab_wajcha.glb") as PackedScene).instantiate()
		arm.position = Vector3(0, -0.035, 0.075)
		add_child(arm)

	func _ready() -> void:
		WalkinShell.dress(arm)

	func interact_text() -> String:
		return "Pull the lever (DO NOT PULL)" if stairs.ready_for() else ""

	func interact() -> void:
		stairs.pull()
