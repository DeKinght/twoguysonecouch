class_name AvalancheCloset
extends Area3D
## Szafa-lawina u babci: otwarta wypluwa dziesiątki klamotów i kładzie tego, kto stał z przodu. Po chwili babcia upycha wszystko z powrotem.
## Klamoty liczy każdy u siebie: odbijają się tylko od domu, meblom i graczom nie przeszkadzają. Tył szafy w z = 0, przód = +Z.

const SPILL: float = 1.1                  ## tyle sypie się z szafy [s]
const STAY: float = 11.0
const COUNT: int = 42
const SAY: Array = ["You opened the closet. The closet opened you.", "Socks from another century!", "Forty years of \"that might come in handy\" in one second.", "There was another remote at the bottom. And Grandpa says hello.", "Grandma yells from the living room, \"Did you find my pot?\""]

@export var door: PackedScene
@export var junk: Array[PackedScene]
@export var width: float = 0.445          ## skrzydło
@export var depth: float = 0.46
@export var bottom: float = 0.10

var open: float = 0.0                     ## ile jeszcze otwarta
var hits: int = 0                         ## ilu graczy przysypało (testy)
var _leaves: Array[Node3D] = []
var _bits: Array[RigidBody3D] = []
var _made: int = 0
var _k: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width * 2.0, 1.80, 0.14)
	cs.shape = box
	cs.position = Vector3(0, 1.05, depth + 0.04)
	add_child(cs)
	for i in 2:
		var d: Node3D = door.instantiate()
		add_child(d)
		WalkinShell.dress(d)
		d.position = Vector3((-width if i == 0 else width), bottom, depth - 0.02)
		_leaves.append(d)
	_pose()


func interact_text() -> String:
	return "" if open > 0.0 or _k > 0.0 else "Open the closet (at your own risk)"


func interact() -> void:
	if interact_text() == "":
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_open(randi() & 0xFFFF)
	else:
		_rpc_open.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_open(roll: int) -> void:
	if open > 0.0:
		return
	open = STAY
	_made = 0
	GearFx.sound(get_tree(), "res://assets/audio/items/wieko_trzask.wav", to_global(Vector3(0, 1.2, depth)), 5.0, 0.8)
	GearFx.sound(get_tree(), "res://assets/audio/domy/kolowrotek.wav", to_global(Vector3(0, 0.6, depth)), 4.0, 0.7)
	HeistSession.noise(global_position, 0.6, "szafa")
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.is_local:
		var at: Vector3 = to_local(me.global_position)
		if absf(at.x) < 0.8 and at.z > 0.0 and at.z < depth + 1.7 and absf(at.y) < 1.0:
			hits += 1
			me.knock_down(global_basis.z * 3.6 + Vector3.UP * 0.8, 2.0, 1.1)
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		await get_tree().create_timer(0.7).timeout
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	if open <= 0.0 and _k <= 0.0:
		return
	open = maxf(open - delta, 0.0)
	_k = move_toward(_k, 1.0 if open > 0.0 else 0.0, delta * (9.0 if open > 0.0 else 3.0))
	_pose()
	var age: float = STAY - open
	while open > 0.0 and _made < COUNT and age > SPILL * _made / COUNT:
		_spit(_made)
		_made += 1
	if open <= 0.0 and not _bits.is_empty():
		for b in _bits:
			if is_instance_valid(b):
				GearFx.puff(get_tree(), b.global_position, Color(0.95, 0.90, 0.80), 4, 0.8, 0.08, 0.5)
				b.queue_free()
		_bits.clear()
		GearFx.sound(get_tree(), "res://assets/audio/items/wieko_trzask.wav", to_global(Vector3(0, 1.2, depth)), 2.0, 1.1)


func _pose() -> void:
	_leaves[0].rotation.y = -1.9 * _k
	_leaves[1].rotation.y = PI + 1.9 * _k


func _spit(i: int) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = 0
	b.collision_mask = 1
	b.mass = 0.4
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.bounce = 0.35
	b.physics_material_override.friction = 0.7
	b.angular_damp = 1.2
	b.continuous_cd = true
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.062
	cs.shape = ball
	b.add_child(cs)
	var look: Node3D = junk[i % junk.size()].instantiate()
	b.add_child(look)
	WalkinShell.dress(look)
	for mi: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 20.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	var up: float = 1.0 - float(i) / COUNT
	b.position = Vector3(randf_range(-0.30, 0.30), 0.35 + 1.45 * up, depth + 0.05)
	b.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	b.linear_velocity = global_basis * Vector3(randf_range(-1.3, 1.3), randf_range(0.2, 1.8), randf_range(1.4, 3.6))
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	_bits.append(b)
