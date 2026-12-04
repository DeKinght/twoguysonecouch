class_name Ragdoll
extends SkeletonModifier3D
## Prawdziwy ragdoll postaci (dziecko Skeleton3D modelu).
##
## Bryły (RigidBody3D) żyją w przestrzeni świata, w osobnym węźle top_level - nie dotyczy ich
## skala ani obrót modelu (robotnik jest przeskalowany i obrócony o 180°). Ten modyfikator co
## klatkę przepisuje pozycje brył na kości szkieletu. Kości bez bryły (dłonie, stopy, szyja,
## palce) zostają z animacji, względem swoich rodziców.
##
## Ragdoll jest KOSMETYCZNY i liczy się u każdego gracza osobno. Właściciel postaci wysyła
## pozycję miednicy (Player.net_hips), a cudze kopie są do niej przyciągane sprężyną
## (pull_pelvis), żeby u wszystkich postać leżała w tym samym miejscu.
##
## Wstawanie: stop() zamraża bryły i płynnie (influence 1 -> 0) oddaje kości animacji.

const RAGDOLL_LAYER: int = 1 << 11  ## warstwa fizyki 12: kawałki ragdolli
## Grubość brył względem promieni z PARTS (mniej = chudszy ragdoll, bliżej siatki robotnika).
const THICKNESS: float = 0.75

## [część, kość, kość końca (albo ""), część-rodzic, masa kg, promień m, wydłużenie, wychylenie °, skręt °]
const PARTS: Array = [
	["pelvis", "Hips", "Spine", "", 12.0, 0.11, 1.0, 0.0, 0.0],
	["torso", "Spine", "Neck", "pelvis", 20.0, 0.14, 1.0, 35.0, 20.0],
	["head", "Head", "", "torso", 5.0, 0.11, 1.0, 50.0, 45.0],
	["upper_arm_l", "UpperArm.L", "LowerArm.L", "torso", 2.5, 0.055, 1.0, 90.0, 45.0],
	["lower_arm_l", "LowerArm.L", "Hand.L", "upper_arm_l", 2.0, 0.05, 1.35, 75.0, 10.0],
	["upper_arm_r", "UpperArm.R", "LowerArm.R", "torso", 2.5, 0.055, 1.0, 90.0, 45.0],
	["lower_arm_r", "LowerArm.R", "Hand.R", "upper_arm_r", 2.0, 0.05, 1.35, 75.0, 10.0],
	["upper_leg_l", "UpperLeg.L", "LowerLeg.L", "pelvis", 8.0, 0.075, 1.0, 70.0, 20.0],
	["lower_leg_l", "LowerLeg.L", "Foot.L", "upper_leg_l", 4.5, 0.06, 1.0, 75.0, 5.0],
	["upper_leg_r", "UpperLeg.R", "LowerLeg.R", "pelvis", 8.0, 0.075, 1.0, 70.0, 20.0],
	["lower_leg_r", "LowerLeg.R", "Foot.R", "upper_leg_r", 4.5, 0.06, 1.0, 75.0, 5.0],
]
## Ile impulsu przewrócenia dostaje część (góra mocniej = postać się przewraca, a nie sunie).
const IMPULSE_WEIGHT: Dictionary = {
	"pelvis": 1.0, "torso": 1.35, "head": 1.4,
	"upper_arm_l": 1.3, "lower_arm_l": 1.3, "upper_arm_r": 1.3, "lower_arm_r": 1.3,
	"upper_leg_l": 0.55, "lower_leg_l": 0.4, "upper_leg_r": 0.55, "lower_leg_r": 0.4,
}

## Postać (Player), do której należy ragdoll - żeby chwytak wiedział, kogo złapał.
var character: Node3D = null

## Zamiana nazwy kości (logiczna -> w szkielecie), np. CharacterModel.bone_name.
var bone_map: Callable = func(n: String) -> String: return n

## Tarcie brył (niżej = da się ciągnąć leżącego kumpla w pojedynkę: 350 N > 0,4 x 70 kg x g).
var friction: float = 0.4

## Sprężyna przyciągająca miednicę cudzej kopii do pozycji od właściciela.
var pull_stiffness: float = 1500.0
var pull_damping: float = 80.0
var pull_max_force: float = 2500.0

var _root: Node3D = null
## część -> {"body": RigidBody3D, "bone": int, "offset": Transform3D}
var _parts: Dictionary = {}
var _order: Array[String] = []
var _simulating: bool = false
var _blend_tween: Tween = null


func _ready() -> void:
	active = false


func is_simulating() -> bool:
	return _simulating


## Ragdoll widoczny (symulacja albo wstawanie).
func is_shown() -> bool:
	return not _parts.is_empty()


func body(part: String) -> RigidBody3D:
	return (_parts[part]["body"] as RigidBody3D) if _parts.has(part) else null


func pelvis_position() -> Vector3:
	var b: RigidBody3D = body("pelvis")
	return b.global_position if b != null else Vector3.ZERO


## Przewrócenie: bryły w aktualnej pozie, z prędkością postaci + impulsem.
## forward = kierunek patrzenia postaci (poziomy).
func start(velocity: Vector3, impulse: Vector3, forward: Vector3) -> void:
	clear()
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	_root = Node3D.new()
	_root.name = "RagdollBodies"
	_root.top_level = true
	add_child(_root)
	_root.global_transform = Transform3D.IDENTITY

	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	var sk_tf: Transform3D = sk.global_transform

	var bodies: Array[RigidBody3D] = []
	for p: Array in PARTS:
		var part: String = p[0]
		var idx: int = sk.find_bone(bone_map.call(p[1]))
		if idx < 0:
			continue
		var bone_world: Transform3D = sk_tf * sk.get_bone_global_pose(idx)
		var a: Vector3 = bone_world.origin
		var shape: Shape3D
		var body_tf: Transform3D
		var radius: float = (p[5] as float) * THICKNESS
		if part == "pelvis":
			var hl: int = sk.find_bone(bone_map.call("UpperLeg.L"))
			var hr: int = sk.find_bone(bone_map.call("UpperLeg.R"))
			var width: float = 0.3
			if hl >= 0 and hr >= 0:
				width = (sk_tf * sk.get_bone_global_pose(hl)).origin.distance_to((sk_tf * sk.get_bone_global_pose(hr)).origin) + 0.12 * THICKNESS
			var box := BoxShape3D.new()
			box.size = Vector3(width, 0.2 * THICKNESS, 0.2 * THICKNESS)
			shape = box
			body_tf = Transform3D(Basis(right, Vector3.UP, -forward), a + Vector3.UP * 0.02)
		elif p[2] == "":
			# Głowa: kula trochę nad kością (kość jest u podstawy czaszki).
			var parent_idx: int = sk.get_bone_parent(idx)
			var up: Vector3 = Vector3.UP
			if parent_idx >= 0:
				up = (a - (sk_tf * sk.get_bone_global_pose(parent_idx)).origin).normalized()
			var sphere := SphereShape3D.new()
			sphere.radius = radius
			shape = sphere
			body_tf = Transform3D(_seg_basis(up, forward, right), a + up * radius * 0.8)
		else:
			var end_idx: int = sk.find_bone(bone_map.call(p[2]))
			if end_idx < 0:
				continue
			var b: Vector3 = (sk_tf * sk.get_bone_global_pose(end_idx)).origin
			b = a + (b - a) * (p[6] as float)
			var length: float = a.distance_to(b)
			var cap := CapsuleShape3D.new()
			cap.radius = radius
			cap.height = maxf(length + radius, radius * 2.0)
			shape = cap
			body_tf = Transform3D(_seg_basis(b - a, forward, right), (a + b) * 0.5)

		var rb := RigidBody3D.new()
		rb.name = part
		rb.set_meta("ragdoll", self)
		rb.set_meta("ragdoll_part", part)
		rb.mass = p[4]
		rb.collision_layer = RAGDOLL_LAYER
		rb.collision_mask = 1 | 4 | RAGDOLL_LAYER  # świat (też auta), przedmioty, inne ragdolle
		rb.linear_damp = 0.05
		rb.angular_damp = 1.5
		rb.continuous_cd = part == "pelvis" or part == "torso" or part == "head"
		var mat := PhysicsMaterial.new()
		mat.friction = friction
		mat.bounce = 0.05
		rb.physics_material_override = mat
		var cs := CollisionShape3D.new()
		cs.shape = shape
		rb.add_child(cs)
		_root.add_child(rb)
		rb.global_transform = body_tf
		var w: float = IMPULSE_WEIGHT.get(part, 1.0)
		rb.linear_velocity = velocity + impulse * (w - 1.0)
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.5
		_parts[part] = {"body": rb, "bone": idx, "offset": body_tf.affine_inverse() * bone_world}
		_order.append(part)
		bodies.append(rb)

	# Kawałki tej samej postaci nie zderzają się ze sobą (nachodzą na siebie w stawach).
	for i in bodies.size():
		for j in range(i + 1, bodies.size()):
			bodies[i].add_collision_exception_with(bodies[j])

	# Stawy: cone-twist w punkcie kości dziecka, oś skrętu (X stawu) wzdłuż kości.
	for p: Array in PARTS:
		var part: String = p[0]
		var parent: String = p[3]
		if parent == "" or not _parts.has(part) or not _parts.has(parent):
			continue
		var child_body: RigidBody3D = _parts[part]["body"]
		var parent_body: RigidBody3D = _parts[parent]["body"]
		var pivot: Vector3 = (sk_tf * sk.get_bone_global_pose(_parts[part]["bone"])).origin
		var axis: Vector3 = child_body.global_basis.y
		var joint := ConeTwistJoint3D.new()
		joint.name = "Joint_" + part
		_root.add_child(joint)
		var jy: Vector3 = axis.cross(right if absf(axis.dot(right)) < 0.9 else forward).normalized()
		joint.global_transform = Transform3D(Basis(axis, jy, axis.cross(jy)), pivot)
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(p[7]))
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(p[8]))
		joint.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.9)
		joint.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 0.8)
		joint.node_a = joint.get_path_to(parent_body)
		joint.node_b = joint.get_path_to(child_body)

	_simulating = true
	influence = 1.0
	active = true


## Wstawanie: bryły zamarzają, kości wracają do animacji w `blend_time` sekund.
func stop(blend_time: float) -> void:
	if not _simulating:
		return
	_simulating = false
	for part: String in _parts:
		var rb: RigidBody3D = _parts[part]["body"]
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.freeze = true
	if _blend_tween != null:
		_blend_tween.kill()
	_blend_tween = create_tween()
	_blend_tween.tween_property(self, "influence", 0.0, blend_time)
	_blend_tween.tween_callback(clear)


## Natychmiast usuwa ragdoll (bez wstawania).
func clear() -> void:
	if _blend_tween != null:
		_blend_tween.kill()
		_blend_tween = null
	if _root != null:
		_root.queue_free()
		_root = null
	_parts.clear()
	_order.clear()
	_simulating = false
	active = false
	influence = 1.0


## Ktoś trzyma część ciała: sprężyna jak w chwycie przedmiotu (Grabbable._server_apply_holds),
## przyłożona w punkcie chwytu (`local_point` w układzie bryły).
func apply_hold(part: String, local_point: Vector3, target: Vector3,
		stiffness: float, damping: float, max_force: float) -> void:
	var rb: RigidBody3D = body(part)
	if rb == null or not _simulating or not target.is_finite():
		return
	var point: Vector3 = rb.to_global(local_point)
	var r: Vector3 = point - rb.global_position
	var point_vel: Vector3 = rb.linear_velocity + rb.angular_velocity.cross(r)
	var force: Vector3 = (target - point) * stiffness - point_vel * damping
	rb.apply_force(force.limit_length(max_force), r)


## Cudza kopia: miednica ciągnięta sprężyną do pozycji od właściciela postaci.
func pull_pelvis(target: Vector3) -> void:
	var rb: RigidBody3D = body("pelvis")
	if rb == null or not _simulating or not target.is_finite():
		return
	var error: Vector3 = target - rb.global_position
	if error.length() > 4.0:
		# Za daleko (np. lag) - przesuwamy cały ragdoll, zamiast go ciągnąć przez pół mapy.
		for part: String in _parts:
			var b: RigidBody3D = _parts[part]["body"]
			b.global_position += error
		return
	var force: Vector3 = error * pull_stiffness - rb.linear_velocity * pull_damping
	rb.apply_central_force(force.limit_length(pull_max_force))


func _process_modification() -> void:
	if _parts.is_empty():
		return
	var sk: Skeleton3D = get_skeleton()
	var inv: Transform3D = sk.global_transform.affine_inverse()
	for part: String in _order:
		var d: Dictionary = _parts[part]
		var rb: RigidBody3D = d["body"]
		if not is_instance_valid(rb):
			continue
		var t: Transform3D = rb.global_transform
		if not t.origin.is_finite():
			continue
		sk.set_bone_global_pose(d["bone"], inv * t * (d["offset"] as Transform3D))


## Baza z osią Y wzdłuż `dir` (kapsuła w Godot leży wzdłuż Y), reszta z kierunku postaci.
static func _seg_basis(dir: Vector3, forward: Vector3, right: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var x: Vector3 = y.cross(forward)
	if x.length() < 0.1:
		x = right
	x = x.normalized()
	if x.dot(right) < 0.0:
		x = -x
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)
