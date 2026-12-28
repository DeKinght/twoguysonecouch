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
##
## STAWY: silnik fizyki przy dużych siłach (ciągnięcie za rękę, uderzenie autem) potrafi
## rozjechać stawy - kawałki ciała odlatują od siebie, a siatka postaci "rozciąga się" przez
## pół ekranu. Dlatego co klatkę fizyki pilnujemy stawów (_guard_joints): kawałek, który
## odjechał od swojego rodzica, wraca na miejsce. Do tego limit prędkości kawałków i siła
## ciągnięcia rozkładana na całe ciało (nie urywa ręki).

const ANGULAR_DAMP: float = 2.5
const LINEAR_DAMP: float = 0.12
const CALM_DAMP: float = 14.0
const RAGDOLL_LAYER: int = 1 << 11  ## warstwa fizyki 12: kawałki ragdolli
const ITEMS: int = 4 | GardenProps.PROP_LAYER
const MASK: int = 1 | 4 | RAGDOLL_LAYER | GardenProps.PROP_LAYER | Door.OPEN_LAYER  ## świat (też auta), przedmioty, inne ragdolle, rzeczy w ogrodach
## Grubość brył względem promieni z PARTS (mniej = chudszy ragdoll, bliżej siatki robotnika).
const THICKNESS: float = 0.75
## Mnożnik mas z PARTS (razem ~92 kg) - cięższe ciało mniej lata, ale da się je ciągnąć.
const MASS_SCALE: float = 1.3
## Staw "rozjechany" bardziej niż tyle [m] - kawałek wraca do rodzica.
const JOINT_SLACK: float = 0.05
## Limity prędkości kawałków (więcej = to już błąd fizyki, nie upadek).
const MAX_LINEAR_SPEED: float = 13.0
const MAX_ANGULAR_SPEED: float = 15.0
## Ciągnięcie za kawałek: najwyżej takie przyspieszenie tego kawałka, resztę siły dostaje
## miednica (ciągniemy całe ciało, a nie urywamy rękę).
const HOLD_MAX_ACCEL: float = 35.0
## Skok prędkości kawałka w jednym kroku fizyki większy niż to [m/s] = "wybuch" silnika fizyki
## (kawałek wciśnięty w ścianę) - cofamy go.
const EXPLODE_DV: float = 10.0
## Świeży ragdoll, który powstał w środku innego (przewrócony przez ciało, które na niego
## wpadło): przez tyle sekund te dwa się nie zderzają - fizyka nie rozpycha ich z wielką siłą.
const OVERLAP_GRACE: float = 0.45
## Skok kawałka w jednym kroku fizyki dalszy niż to [m] (więcej niż MAX_LINEAR_SPEED pozwala) to
## wybuch silnika - nie rysujemy go (za chwilę _damp_explosions cofa bryłę).
const VISUAL_JUMP: float = 0.3
## Dolna granica limitu prędkości na starcie (patrz start()) [m/s].
const START_SPEED_MIN: float = 8.0

## [część, kość, kość końca (albo ""), część-rodzic, masa kg, promień m, wydłużenie]
const PARTS: Array = [
	["pelvis", "Hips", "Spine", "", 12.0, 0.11, 1.0],
	["torso", "Spine", "Neck", "pelvis", 20.0, 0.14, 1.0],
	["head", "Head", "", "torso", 5.0, 0.11, 1.0],
	["upper_arm_l", "UpperArm.L", "LowerArm.L", "torso", 2.5, 0.055, 1.0],
	["lower_arm_l", "LowerArm.L", "Hand.L", "upper_arm_l", 2.0, 0.05, 1.35],
	["upper_arm_r", "UpperArm.R", "LowerArm.R", "torso", 2.5, 0.055, 1.0],
	["lower_arm_r", "LowerArm.R", "Hand.R", "upper_arm_r", 2.0, 0.05, 1.35],
	["upper_leg_l", "UpperLeg.L", "LowerLeg.L", "pelvis", 8.0, 0.075, 1.0],
	["lower_leg_l", "LowerLeg.L", "Foot.L", "upper_leg_l", 4.5, 0.06, 1.0],
	["upper_leg_r", "UpperLeg.R", "LowerLeg.R", "pelvis", 8.0, 0.075, 1.0],
	["lower_leg_r", "LowerLeg.R", "Foot.R", "upper_leg_r", 4.5, 0.06, 1.0],
]
## Zakres ruchu stawów [°] od pozy spoczynkowej (człowiek stojący prosto), a nie od pozy w chwili upadku:
## zgięcie od, do | w bok od, do (+ = na zewnątrz) | skręt wzdłuż kości od, do.
## Zgięcie +: tułów i głowa w przód, udo kolanem w przód, kolano piętą do pośladka, ręka w przód, łokieć dłonią w przód.
const LIMITS: Dictionary = {
	"torso": [-22.0, 40.0, -22.0, 22.0, -22.0, 22.0],
	"head": [-32.0, 35.0, -26.0, 26.0, -45.0, 45.0],
	"upper_arm": [-45.0, 110.0, 0.0, 0.0, -40.0, 40.0],   # w bok: liczone z ułożenia rąk w modelu (ARM_UP, ARM_DOWN)
	"lower_arm": [0.0, 130.0, -4.0, 4.0, -30.0, 30.0],
	"upper_leg": [-22.0, 95.0, -8.0, 42.0, -18.0, 18.0],
	"lower_leg": [0.0, 125.0, -3.0, 3.0, -5.0, 5.0],
}
## Ręka w bok: najwyżej tyle nad poziom i najniżej tyle pod poziom [°].
const ARM_UP: float = 60.0
const ARM_DOWN: float = 80.0
## Staw poza zakresem wraca z taką prędkością: [1/s] razy kąt przekroczenia, najwyżej [rad/s].
const LIMIT_RATE: float = 14.0
const LIMIT_SPEED: float = 9.0
## Powyżej tylu [rad] poza zakresem bryła jest od razu obracana (kopnięcie, wybuch fizyki).
const LIMIT_HARD: float = 0.35
## Ile impulsu przewrócenia dostaje część (góra mocniej = postać się przewraca, a nie sunie).
const IMPULSE_WEIGHT: Dictionary = {
	"pelvis": 1.0, "torso": 1.25, "head": 1.28,
	"upper_arm_l": 1.15, "lower_arm_l": 1.15, "upper_arm_r": 1.15, "lower_arm_r": 1.15,
	"upper_leg_l": 0.6, "lower_leg_l": 0.5, "upper_leg_r": 0.6, "lower_leg_r": 0.5,
}

## Postać (Player), do której należy ragdoll - żeby chwytak wiedział, kogo złapał.
var character: Node3D = null

## Zamiana nazwy kości (logiczna -> w szkielecie), np. CharacterModel.bone_name.
var bone_map: Callable = func(n: String) -> String: return n

## Ręce zderzają się z własnym tułowiem i głową, a nogi ze sobą (gracz; u pieszych ręce wiszą za blisko ciała).
var self_collide: bool = false
## O tyle [°] zakres stawu może się rozszerzyć, żeby objąć pozę z chwili upadku (patrz _forgive).
var forgive: float = 45.0

## Wołane po ułożeniu kości (robotnik: ręce nie wchodzą w brzuch ani w podłogę - WorkerMotion.keep_arms_out);
## dostaje płaszczyznę podłoża pod ciałem (świat) albo null.
var after_pose: Callable = Callable()

## Mnożnik mas części (piesi są ciężsi od graczy - patrz Pedestrian.RAG_MASS_SCALE).
var mass_scale: float = 1.0

## Tarcie brył (niżej = da się ciągnąć leżącego kumpla w pojedynkę: 350 N > 0,32 x 92 kg x g).
var friction: float = 0.32

## Grubsza sylwetka (pieszy-grubas): mnożniki promieni części z PARTS - klucz to nazwa części
## ("torso", "pelvis", "head") albo jej początek bez strony ("upper_leg" = obie nogi). Miednica:
## mnożnik jej głębokości i wysokości (szerokość rośnie o tyle co przy zwykłej grubości).
var girth: Dictionary = {}
## Tułów przesunięty o tyle [m] w przód (brzuch odstaje przed kręgosłup - bryła na środku
## kręgosłupa wystawałaby z pleców, a brzuch wchodziłby w podłogę).
var belly: float = 0.0
## Inne wydłużenie brył niż w PARTS (przedramię razem z dłonią) - klucz bez strony.
var reach: Dictionary = {}
## Promień buta [m]; > 0 = podudzie ma też kształt stopy, a stopa i dłoń trzymają pozę spoczynkową (nie z animacji).
var boots: float = 0.0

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
var _start_speed: float = 10.0
var _visual: Dictionary = {}  ## część -> Transform3D do rysowania (patrz _update_visual)
var _age: float = 0.0
var _through: float = 0.0    ## [s] tyle jeszcze przenika przez przedmioty (pass_items)
var _grace: Array = []  ## [[nasza bryła, cudza bryła, id cudzego ragdolla]] bez zderzeń
var _grace_rags: Dictionary = {}  ## id ragdolla -> Ragdoll, z którym się nie zderzamy
var _grace_t: float = 0.0
var _calm: float = 0.0       ## 1 = leży spokojnie (patrz _settle)
var _held_t: float = 0.0     ## ktoś trzyma (apply_hold) - jeszcze przez tyle sekund
var _ground: Variant = null   ## Plane podłoża pod leżącym (świat)
var _dizzy: DizzyStars = null  ## gwiazdki nad głową (sprzątają się razem z _root)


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
## hit_height: na jakiej wysokości (od stóp) trafiło popchnięcie - ta część ciała leci pierwsza,
## reszta za nią (< 0 = rozkład domyślny: góra mocniej, nogi słabiej).
func start(velocity: Vector3, impulse: Vector3, forward: Vector3, hit_height: float = -1.0) -> void:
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
		var g: float = float(girth.get(part, girth.get(part.trim_suffix("_l").trim_suffix("_r"), 1.0)))
		var radius: float = (p[5] as float) * THICKNESS * g
		if part == "pelvis":
			var hl: int = sk.find_bone(bone_map.call("UpperLeg.L"))
			var hr: int = sk.find_bone(bone_map.call("UpperLeg.R"))
			var width: float = 0.3
			if hl >= 0 and hr >= 0:
				width = (sk_tf * sk.get_bone_global_pose(hl)).origin.distance_to((sk_tf * sk.get_bone_global_pose(hr)).origin) + 0.12 * THICKNESS * g
			var box := BoxShape3D.new()
			box.size = Vector3(width, 0.2 * THICKNESS * g, 0.2 * THICKNESS * g)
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
			b = a + (b - a) * float(reach.get(part.trim_suffix("_l").trim_suffix("_r"), p[6]))
			var length: float = a.distance_to(b)
			var cap := CapsuleShape3D.new()
			cap.radius = radius
			cap.height = maxf(length + radius, radius * 2.0)
			shape = cap
			body_tf = Transform3D(_seg_basis(b - a, forward, right), (a + b) * 0.5)
			if part == "torso" and belly != 0.0:
				# Przód tułowia z kości (Mixamo: oś Z kręgosłupa patrzy w przód), prostopadle do niej.
				var axis: Vector3 = (b - a).normalized()
				var front: Vector3 = (sk_tf.basis * sk.get_bone_global_pose(idx).basis).z
				front = (front - axis * front.dot(axis)).normalized()
				if front.is_finite() and front.length_squared() > 0.5:
					body_tf.origin += front * belly

		var rb := RigidBody3D.new()
		rb.name = part
		rb.set_meta("ragdoll", self)
		rb.set_meta("ragdoll_part", part)
		rb.mass = (p[4] as float) * MASS_SCALE * mass_scale
		rb.collision_layer = RAGDOLL_LAYER
		rb.collision_mask = MASK
		rb.linear_damp = LINEAR_DAMP
		rb.angular_damp = ANGULAR_DAMP
		rb.continuous_cd = true  # cienkie ręce i nogi nie przelatują przez ściany z siatki (trimesh)
		var mat := PhysicsMaterial.new()
		mat.friction = friction
		mat.bounce = 0.05
		rb.physics_material_override = mat
		var cs := CollisionShape3D.new()
		cs.shape = shape
		rb.add_child(cs)
		if boots > 0.0 and part.begins_with("lower_leg"):
			_add_boot(rb, sk, sk_tf, idx, body_tf, bone_map.call(p[2]))
		_root.add_child(rb)
		rb.global_transform = body_tf
		rb.linear_velocity = velocity
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.5
		_parts[part] = {"body": rb, "bone": idx, "offset": body_tf.affine_inverse() * bone_world}
		_order.append(part)
		bodies.append(rb)

	# Impuls: każda część dostaje swoją część (patrz _impulse_weights).
	var weights: Dictionary = _impulse_weights(hit_height)
	for part: String in weights:
		(_parts[part]["body"] as RigidBody3D).linear_velocity += impulse * float(weights[part])

	# Ragdoll wbity w podłogę / ścianę (upadek w locie, przy ścianie, z auta) - fizyka wypchnęłaby
	# kawałki z ogromną prędkością i rozerwała stawy. Przesuwamy go najpierw w wolne miejsce.
	var shift: Vector3 = _depenetration(bodies)
	if shift != Vector3.ZERO:
		for rb: RigidBody3D in bodies:
			rb.global_position += shift

	# Własna kapsuła postaci nie zderza się z jej ragdollem (kapsuła idzie za miednicą, a przy
	# wstawaniu stoi w środku zamrożonych brył).
	var owner_body := character as PhysicsBody3D
	if owner_body != null:
		for rb: RigidBody3D in bodies:
			rb.add_collision_exception_with(owner_body)
			owner_body.add_collision_exception_with(rb)

	_age = 0.0
	_through = 0.0
	_ignore_overlapping(bodies)

	# Kawałki tej samej postaci nie zderzają się ze sobą (nachodzą na siebie w stawach). Wyjątek: przedramiona z tułowiem i głową
	# oraz podudzia ze sobą - chyba że już w chwili upadku na siebie nachodzą (fizyka by je rozerwała).
	for i in bodies.size():
		for j in range(i + 1, bodies.size()):
			if not (self_collide and _may_touch(bodies[i].name, bodies[j].name) and not _shapes_touch(bodies[i], bodies[j])):
				bodies[i].add_collision_exception_with(bodies[j])

	# Stawy: przegub kulowy w punkcie kości dziecka. Zakresu ruchu pilnuje _limit_joints.
	_read_anatomy(sk)
	for p: Array in PARTS:
		var part: String = p[0]
		var parent: String = p[3]
		if parent == "" or not _parts.has(part) or not _parts.has(parent):
			continue
		var child_body: RigidBody3D = _parts[part]["body"]
		var parent_body: RigidBody3D = _parts[parent]["body"]
		var pivot: Vector3 = (sk_tf * sk.get_bone_global_pose(_parts[part]["bone"])).origin + shift
		var joint := PinJoint3D.new()
		joint.name = "Joint_" + part
		_root.add_child(joint)
		joint.global_position = pivot
		joint.node_a = joint.get_path_to(parent_body)
		joint.node_b = joint.get_path_to(child_body)
		# Punkt stawu w układzie obu brył - do pilnowania, czy się nie rozjechał.
		_parts[part]["pivot_child"] = child_body.global_transform.affine_inverse() * pivot
		_parts[part]["pivot_parent"] = parent_body.global_transform.affine_inverse() * pivot
		_parts[part]["parent"] = parent
		_forgive(part)

	_simulating = true
	_calm = 0.0
	_held_t = 0.0
	# Limit na pierwsze chwile: najszybsza część na starcie + zapas (więcej = wybuch fizyki).
	# Najmniej START_SPEED_MIN: głowa przewracającego się człowieka uderza w ziemię z ~7 m/s -
	# niższy limit walczy z grawitacją, stawy się rozjeżdżają i kawałki wbijają w podłogę.
	_start_speed = 0.0
	for rb: RigidBody3D in bodies:
		_start_speed = maxf(_start_speed, rb.linear_velocity.length())
	_start_speed = maxf(_start_speed + 1.5, START_SPEED_MIN)
	_age = 0.0
	influence = 1.0
	active = true
	_dizzy = DizzyStars.new()
	_dizzy.ragdoll = self
	_root.add_child(_dizzy)


const TOUCH: Dictionary = {"lower_arm": ["torso", "pelvis", "head", "lower_arm"], "lower_leg": ["lower_leg"]}


func _may_touch(a: String, b: String) -> bool:
	var ka: String = a.trim_suffix("_l").trim_suffix("_r")
	var kb: String = b.trim_suffix("_l").trim_suffix("_r")
	return kb in TOUCH.get(ka, []) or ka in TOUCH.get(kb, [])


static func _shapes_touch(a: RigidBody3D, b: RigidBody3D) -> bool:
	var sa: Array = _segment(a)
	var sb: Array = _segment(b)
	var c: PackedVector3Array = Geometry3D.get_closest_points_between_segments(sa[0], sa[1], sb[0], sb[1])
	return c[0].distance_to(c[1]) < float(sa[2]) + float(sb[2]) + 0.01


## Główny kształt bryły jako odcinek z grubością: [początek, koniec, promień].
static func _segment(rb: RigidBody3D) -> Array:
	var shape: Shape3D = (rb.get_child(0) as CollisionShape3D).shape
	var t: Transform3D = rb.global_transform
	if shape is CapsuleShape3D:
		var half: Vector3 = t.basis.y * ((shape as CapsuleShape3D).height * 0.5 - (shape as CapsuleShape3D).radius)
		return [t.origin - half, t.origin + half, (shape as CapsuleShape3D).radius]
	if shape is BoxShape3D:
		var size: Vector3 = (shape as BoxShape3D).size
		var wide: Vector3 = t.basis.x * maxf((size.x - size.z) * 0.5, 0.0)
		return [t.origin - wide, t.origin + wide, size.z * 0.5]
	return [t.origin, t.origin + Vector3.UP * 0.001, (shape as SphereShape3D).radius]


## But: kapsuła od kostki do czubka stopy w pozie spoczynkowej względem podudzia.
func _add_boot(rb: RigidBody3D, sk: Skeleton3D, sk_tf: Transform3D, shin: int, body_tf: Transform3D, foot: String) -> void:
	var ankle: int = sk.find_bone(foot)
	if ankle < 0 or sk.get_bone_children(ankle).is_empty():
		return
	var toe: int = sk.get_bone_children(ankle)[0]
	var to_shin: Transform3D = sk.get_bone_global_rest(shin).affine_inverse()
	var to_body: Transform3D = body_tf.affine_inverse() * sk_tf * sk.get_bone_global_pose(shin)
	var from: Vector3 = to_body * (to_shin * sk.get_bone_global_rest(ankle).origin)
	var tip: Vector3 = to_body * (to_shin * sk.get_bone_global_rest(toe).origin)
	var dir: Vector3 = tip - from
	if dir.length() < 0.02:
		return
	var cap := CapsuleShape3D.new()
	cap.radius = boots
	cap.height = dir.length() * 1.35 + boots * 1.6
	var cs := CollisionShape3D.new()
	cs.shape = cap
	rb.add_child(cs)
	var y: Vector3 = dir.normalized()
	var x: Vector3 = y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).normalized()
	cs.transform = Transform3D(Basis(x, y, x.cross(y)), from + dir * 0.6)
	rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass = Vector3.ZERO


## Świeży ragdoll obok innego (przewrócony przez ciało, które na niego wpadło - to pchnięcie
## liczymy sami, PedestrianManager._chain_hits): te dwa ciała w ogóle się nie zderzają, dopóki
## się nie rozejdą. Inaczej spadają na siebie w stos, który silnik fizyki rozrywa.
const NEAR_MARGIN: float = 0.25
func _ignore_overlapping(bodies: Array[RigidBody3D]) -> void:
	_grace.clear()
	_grace_rags.clear()
	for rb: RigidBody3D in bodies:
		_grace_near(rb, NEAR_MARGIN)


## Cudze kawałki ciała (innych ragdolli) w zasięgu `margin` od naszej bryły.
func _overlapping_others(rb: RigidBody3D, margin: float = 0.03) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	if not rb.is_inside_tree():
		return out
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = (rb.get_child(0) as CollisionShape3D).shape
	q.transform = rb.global_transform
	q.collision_mask = RAGDOLL_LAYER
	q.margin = margin
	for hit: Dictionary in rb.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var other := hit["collider"] as RigidBody3D
		if other == null or other == rb or not other.has_meta("ragdoll"):
			continue
		var owner_rag: Variant = other.get_meta("ragdoll")
		if is_instance_valid(owner_rag) and owner_rag != self:
			out.append(other)
	return out


## Ragdolle dotykające naszej bryły przestają się z nami zderzać (całe ciała).
func _grace_near(rb: RigidBody3D, margin: float) -> void:
	for other: RigidBody3D in _overlapping_others(rb, margin):
		var rag := other.get_meta("ragdoll") as Ragdoll  # _overlapping_others: tylko żywe
		if rag != null and not _grace_rags.has(rag.get_instance_id()):
			_ignore_ragdoll(rag)


func _ignore_ragdoll(rag: Ragdoll) -> void:
	if rag == self:
		return
	_grace_rags[rag.get_instance_id()] = rag
	for part: String in _order:
		var a: RigidBody3D = _parts[part]["body"]
		for other_part: String in rag._order:
			var b: RigidBody3D = rag.body(other_part)
			if b == null or not is_instance_valid(a):
				continue
			a.add_collision_exception_with(b)
			b.add_collision_exception_with(a)
			_grace.append([a, b, rag.get_instance_id()])
	_grace_t = maxf(_grace_t, OVERLAP_GRACE)
	# Całe domino to jeden stos: ciała, których tamten nie widzi, my też nie (inaczej pierwsze
	# ciało przelatuje nad drugim i wbija trzecie w ziemię).
	for id: int in rag._grace_rags.keys():
		var other: Variant = rag._grace_rags[id]
		if not _grace_rags.has(id) and is_instance_valid(other) and other != self:
			_ignore_ragdoll(other as Ragdoll)


## Co chwilę: ciała, które już się nie dotykają, znów się zderzają; wciąż splecione czekają
## (aż ktoś wstanie - clear()).
func _update_grace() -> void:
	var touching: Dictionary = {}  ## id ragdolla -> true: któryś nasz kawałek go jeszcze dotyka
	for part: String in _order:
		var a: RigidBody3D = _parts[part]["body"]
		if not is_instance_valid(a):
			continue
		for other: RigidBody3D in _overlapping_others(a, 0.05):
			touching[(other.get_meta("ragdoll") as Object).get_instance_id()] = true
	var keep: Array = []
	for pair: Array in _grace:
		if not (is_instance_valid(pair[0]) and is_instance_valid(pair[1])):
			continue
		var a: RigidBody3D = pair[0]
		var b: RigidBody3D = pair[1]
		if not (a.is_inside_tree() and b.is_inside_tree()):
			continue
		if touching.has(pair[2]):
			keep.append(pair)
			continue
		a.remove_collision_exception_with(b)
		b.remove_collision_exception_with(a)
	_grace = keep
	for id: int in _grace_rags.keys():
		if not touching.has(id):
			_grace_rags.erase(id)
	if not _grace.is_empty():
		_grace_t = 0.2


func _end_grace() -> void:
	for pair: Array in _grace:
		if not (is_instance_valid(pair[0]) and is_instance_valid(pair[1])):
			continue
		var a: RigidBody3D = pair[0]
		var b: RigidBody3D = pair[1]
		if a.is_inside_tree() and b.is_inside_tree():
			a.remove_collision_exception_with(b)
			b.remove_collision_exception_with(a)
	_grace.clear()


## Kawałki ciała (świeżo przewróconego), które wpadają w stojącą postać - pionowy walec
## (stopy `feet`, promień, wysokość) poruszający się z prędkością `v_other`. Wynik:
## closing (najszybszy kawałek w stronę osi walca, m/s), momentum (suma masa x zbliżanie),
## dir (kierunek pchnięcia w poziomie), height (wysokość trafienia nad stopami), parts (nazwy).
func contact(feet: Vector3, radius: float, height: float, v_other: Vector3, lookahead: float = 0.0) -> Dictionary:
	var out: Dictionary = {"closing": 0.0, "momentum": 0.0, "dir": Vector3.ZERO, "height": 0.0, "parts": []}
	if not _simulating:
		return out
	var dir_sum := Vector3.ZERO
	var h_sum: float = 0.0
	var w_sum: float = 0.0
	for part: String in _order:
		var rb: RigidBody3D = _parts[part]["body"]
		var rv: Vector3 = rb.linear_velocity - v_other
		var rel: Vector3 = rb.global_position + rv * lookahead - feet
		if rel.y < -0.1 or rel.y > height + 0.15:
			continue
		var hor := Vector3(rel.x, 0.0, rel.z)
		var dist: float = hor.length()
		if dist > radius + 0.14:
			continue
		var rvh := Vector3(rv.x, 0.0, rv.z)
		var c: float = rvh.dot(-hor / dist) if dist > 0.02 else rvh.length()
		if c <= 0.0:
			continue
		var w: float = rb.mass * c
		out["closing"] = maxf(float(out["closing"]), c)
		out["momentum"] = float(out["momentum"]) + w
		dir_sum += rvh.normalized() * w
		h_sum += rel.y * w
		w_sum += w
		(out["parts"] as Array).append(part)
	if w_sum > 0.0:
		out["dir"] = dir_sum.normalized()
		out["height"] = h_sum / w_sum
	return out


## Kawałki, które w coś wpadły, oddają część pędu (w poziomie).
func slow_parts(parts: Array, keep: float) -> void:
	for part in parts:
		var rb: RigidBody3D = body(String(part))
		if rb != null:
			var v: Vector3 = rb.linear_velocity
			rb.linear_velocity = Vector3(v.x * keep, v.y, v.z * keep)


## Ile impulsu dostaje każda część. Z wysokością trafienia: najbliższe części najwięcej
## (lecą pierwsze i ciągną resztę za sobą), dalekie mało; razem tyle pędu co równy rozkład.
func _impulse_weights(hit_height: float) -> Dictionary:
	var out: Dictionary = {}
	var feet: float = character.global_position.y if character != null else 0.0
	var total_m: float = 0.0
	var total_mw: float = 0.0
	for part: String in _order:
		var rb: RigidBody3D = _parts[part]["body"]
		var w: float = IMPULSE_WEIGHT.get(part, 1.0)
		if hit_height >= 0.0:
			var d: float = absf((rb.global_position.y - feet) - hit_height)
			w = lerpf(1.9, 0.3, clampf(d / 0.8, 0.0, 1.0))
		out[part] = w
		total_m += rb.mass
		total_mw += rb.mass * w
	if hit_height >= 0.0 and total_mw > 0.0:
		for part: String in out:
			out[part] = float(out[part]) * total_m / total_mw
	return out


## Impuls dla już leżącego / właśnie padającego ragdolla (np. dotarł przez sieć chwilę później).
func kick(impulse: Vector3, hit_height: float = -1.0) -> void:
	if not _simulating:
		return
	var weights: Dictionary = _impulse_weights(hit_height)
	for part: String in weights:
		(_parts[part]["body"] as RigidBody3D).linear_velocity += impulse * float(weights[part])


## Pchnięcie kawałka ciała (stojący gracz wchodzi w leżącego).
func push_part(part: String, impulse: Vector3) -> void:
	var rb: RigidBody3D = body(part)
	if rb != null and _simulating:
		rb.apply_central_impulse(impulse)


## Części ciała tuż przy punkcie `at` (w poziomie bliżej niż `radius`, nisko - do `height`
## nad nim), przed nim w kierunku `dir`.
func parts_near(at: Vector3, radius: float, height: float, dir: Vector3) -> Array[String]:
	var out: Array[String] = []
	if not _simulating:
		return out
	for part: String in _order:
		var rb: RigidBody3D = _parts[part]["body"]
		var rel: Vector3 = rb.global_position - at
		var h := Vector2(rel.x, rel.z)
		if rel.y < height and h.length() < radius and h.dot(Vector2(dir.x, dir.z)) > -0.15:
			out.append(part)
	return out


## Zaraz po starcie: przez `sec` nie zderza się z przedmiotami i rzeczami z ulicy (zleciał z ławki, w której właśnie siedział).
func pass_items(sec: float) -> void:
	_through = sec
	for part: String in _parts:
		body(part).collision_mask = MASK & ~ITEMS


## Koniec przenikania: każda część wraca do zderzeń, gdy już z niczego nie wystaje (najpóźniej po 2 s).
func _solid_again(delta: float) -> void:
	_through -= delta
	if _through > 0.0:
		return
	var left: bool = false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for part: String in _parts:
		var rb: RigidBody3D = body(part)
		if rb.collision_mask & ITEMS != 0:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = (rb.get_child(0) as CollisionShape3D).shape
		q.transform = rb.global_transform
		q.collision_mask = ITEMS
		if _age < 2.0 and not space.intersect_shape(q, 1).is_empty():
			left = true
		else:
			rb.collision_mask = MASK
	_through = 0.08 if left else 0.0


## Sekundy od przewrócenia (do łączenia z impulsem, który przyszedł przez sieć później).
func sim_age() -> float:
	return _age if _simulating else INF


## Wstawanie: bryły zamarzają, kości wracają do animacji w `blend_time` sekund.
func stop(blend_time: float) -> void:
	if not _simulating:
		return
	_simulating = false
	for part: String in _parts:
		var rb: RigidBody3D = _parts[part]["body"]
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.freeze = true
	if is_instance_valid(_dizzy):
		_dizzy.finish(blend_time)
	if _blend_tween != null:
		_blend_tween.kill()
	_blend_tween = create_tween()
	_blend_tween.tween_property(self, "influence", 0.0, blend_time)
	_blend_tween.tween_callback(clear)


## Natychmiast usuwa ragdoll (bez wstawania).
func clear() -> void:
	_end_grace()
	_grace_rags.clear()
	_grace_t = 0.0
	if _blend_tween != null:
		_blend_tween.kill()
		_blend_tween = null
	if _root != null:
		_root.queue_free()
		_root = null
	_dizzy = null
	_parts.clear()
	_order.clear()
	_visual.clear()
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
	_held_t = 0.3
	var point: Vector3 = rb.to_global(local_point)
	var r: Vector3 = point - rb.global_position
	var point_vel: Vector3 = rb.linear_velocity + rb.angular_velocity.cross(r)
	var force: Vector3 = ((target - point) * stiffness - point_vel * damping).limit_length(max_force)
	# Lekki kawałek (ręka) dostaje tylko tyle, ile uniesie - resztę ciągnie miednica.
	var own: Vector3 = force.limit_length(rb.mass * HOLD_MAX_ACCEL)
	rb.apply_force(own, r)
	var pelvis: RigidBody3D = body("pelvis")
	if pelvis != null and pelvis != rb:
		pelvis.apply_central_force(force - own)


## Przenosi cały ragdoll o `offset` (bez zmiany pozy) i zeruje mu prędkości.
func shift_all(offset: Vector3) -> void:
	for part: String in _parts:
		var b: RigidBody3D = _parts[part]["body"]
		b.global_position += offset
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO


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


func _physics_process(delta: float) -> void:
	if _grace_t > 0.0:
		_grace_t -= delta
		if _grace_t <= 0.0:
			_update_grace()
	if _simulating:
		_age += delta
		if _through > 0.0:
			_solid_again(delta)
		_settle(delta)
		_damp_explosions(delta)
		_limit_joints()
		_guard_joints()
		if after_pose.is_valid():
			_find_ground()


## Wybuch fizyki: kawałek nagle dostał ogromną prędkość (wyrzucony ze ściany / podłogi) -
## wraca tam, gdzie byłby bez tego, z połową poprzedniej prędkości.
func _damp_explosions(delta: float) -> void:
	var exploded: bool = false
	for part: String in _order:
		var d: Dictionary = _parts[part]
		var rb: RigidBody3D = d["body"]
		if not is_instance_valid(rb):
			continue
		if d.has("prev_v"):
			var pv: Vector3 = d["prev_v"]
			if (rb.linear_velocity - pv).length() > EXPLODE_DV and rb.linear_velocity.length() > pv.length() + 4.0:
				rb.global_position = (d["prev_p"] as Vector3) + pv * delta
				rb.linear_velocity = pv * 0.5
				rb.angular_velocity *= 0.3
				exploded = true
		d["prev_v"] = rb.linear_velocity
		d["prev_p"] = rb.global_position
	if exploded:
		# Zwykle przygniecenie: inne ciało leży na nas i wciska nam kawałki w podłogę albo w nas
		# samych - na chwilę przestajemy się zderzać ze wszystkim, co nas dotyka (zamiast co klatkę
		# cofać kolejne wybuchy).
		for part: String in _order:
			var rb: RigidBody3D = _parts[part]["body"]
			if is_instance_valid(rb):
				_grace_near(rb, NEAR_MARGIN)


## O ile przesunąć świeży ragdoll, żeby żaden kawałek nie siedział w świecie (podłoga, ściany,
## auta): z punktów styku liczymy głębokość wbicia i wypychamy całość (najwyżej 0,6 m).
func _depenetration(bodies: Array[RigidBody3D]) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_skeleton().get_world_3d().direct_space_state
	var push := Vector3.ZERO
	for rb: RigidBody3D in bodies:
		var cs := rb.get_child(0) as CollisionShape3D
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cs.shape
		q.transform = rb.global_transform.translated(push)
		q.collision_mask = 1  # świat
		q.margin = 0.01
		var pts: Array[Vector3] = space.collide_shape(q, 16)
		for i in range(0, pts.size() - 1, 2):
			var d: Vector3 = pts[i + 1] - pts[i]  # z wnętrza kawałka na powierzchnię przeszkody
			if d.y > 0.0 and d.y >= Vector2(d.x, d.z).length():
				push.y = maxf(push.y, d.y + 0.02)  # wbity w podłogę - w górę
			elif d.length() > 0.02:
				var h := Vector3(d.x, 0.0, d.z)
				if h.dot(push) < h.length_squared():
					push += h.normalized() * (h.length() + 0.02) * 0.5  # ściana - w bok
	# W bok najwyżej trochę i nigdy przez ścianę (wypchnięcie na drugą stronę = postać za ścianą).
	var side := Vector3(push.x, 0.0, push.z).limit_length(0.25)
	if side != Vector3.ZERO and not bodies.is_empty():
		var from: Vector3 = bodies[0].global_position
		var ray := PhysicsRayQueryParameters3D.create(from, from + side * 2.0 + side.normalized() * 0.15)
		ray.collision_mask = 1
		if not space.intersect_ray(ray).is_empty():
			side = Vector3.ZERO
	return Vector3(side.x, minf(push.y, 0.6), side.z)


## Ciało, które już leży, uspokaja się (bez tego ręka oparta o brzuch drżała w nieskończoność). Trzymane i lecące - pełna swoboda.
func _settle(delta: float) -> void:
	_held_t = maxf(_held_t - delta, 0.0)
	var hip: RigidBody3D = body("pelvis")
	if hip == null:
		return
	var calm: bool = _age > 0.8 and _held_t <= 0.0 and hip.linear_velocity.length() < 0.7
	_calm = move_toward(_calm, 1.0 if calm else 0.0, delta * (1.5 if calm else 8.0))
	for part: String in _order:
		var rb: RigidBody3D = _parts[part]["body"]
		if not is_instance_valid(rb) or rb.sleeping:
			continue
		var damp: float = lerpf(ANGULAR_DAMP, CALM_DAMP, _calm)
		if absf(rb.angular_damp - damp) > 0.01:
			rb.angular_damp = damp
			rb.linear_damp = lerpf(LINEAR_DAMP, CALM_DAMP * 0.4, _calm)


func _find_ground() -> void:
	_ground = null
	var hip: RigidBody3D = body("torso")
	if hip == null or not hip.is_inside_tree():
		return
	var q := PhysicsRayQueryParameters3D.create(hip.global_position, hip.global_position + Vector3.DOWN * 0.9, 1)
	var hit: Dictionary = hip.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.5:
		_ground = Plane(hit["normal"], hit["position"])


# --- Zakres ruchu stawów ------------------------------------------------------------------------------------------

## Osie stawów z pozy spoczynkowej szkieletu: kierunek kości, oś zgięcia i oś ruchu w bok.
func _read_anatomy(sk: Skeleton3D) -> void:
	var at := func(n: String) -> Vector3:
		var i: int = sk.find_bone(bone_map.call(n))
		return sk.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO
	var left: Vector3 = ((at.call("UpperLeg.L") as Vector3) - (at.call("UpperLeg.R") as Vector3)).normalized()
	var up: Vector3 = (at.call("Neck") as Vector3) - (at.call("Hips") as Vector3)
	up = (up - left * up.dot(left)).normalized()
	var front: Vector3 = left.cross(up)
	if not front.is_normalized():
		return
	for p: Array in PARTS:
		var part: String = p[0]
		if not _parts.has(part):
			continue
		var d: Dictionary = _parts[part]
		d["rest"] = sk.get_bone_global_rest(d["bone"]).basis.get_rotation_quaternion()
		d["turn"] = (d["offset"] as Transform3D).basis.get_rotation_quaternion()   # bryła -> kość
		if p[3] == "":
			continue
		var kind: String = part.trim_suffix("_l").trim_suffix("_r")
		var out: Vector3 = left if part.ends_with("_l") else -left
		var dir: Vector3 = up
		if p[2] != "":
			dir = ((at.call(p[2]) as Vector3) - (at.call(p[1]) as Vector3)).normalized()
		var limit: Array = (LIMITS[kind] as Array).duplicate()
		var bend: Vector3
		var side: Vector3
		match kind:
			"upper_leg":
				bend = dir.cross(front)
				side = dir.cross(out)
			"lower_leg":
				bend = dir.cross(-front)
				side = dir.cross(out)
			"upper_arm", "lower_arm":
				bend = dir.cross(front)
				side = dir.cross(up)
				if kind == "upper_arm":
					var level: float = rad_to_deg(asin(clampf(dir.dot(up), -1.0, 1.0)))
					limit[2] = -ARM_DOWN - level
					limit[3] = ARM_UP - level
			_:
				bend = dir.cross(front)
				side = dir.cross(left)
		d["dir"] = dir
		d["bend"] = bend.normalized()
		d["side"] = side.normalized()
		d["limit"] = PackedFloat32Array(limit.map(func(x: float) -> float: return deg_to_rad(x)))


## Poza chodu niektórych przechodniów sama wychodzi poza zakres (skręcone uda) - zakres rozszerza się o pozę z chwili upadku.
func _forgive(part: String) -> void:
	var d: Dictionary = _parts[part]
	if forgive <= 0.0 or not d.has("limit"):
		return
	var a: Array = _angles(part, body(d["parent"]).global_basis.orthonormalized(), body(part).global_basis.orthonormalized())
	var limit: PackedFloat32Array = d["limit"]
	var most: float = deg_to_rad(forgive)
	for k in 3:
		limit[k * 2] = maxf(minf(limit[k * 2], a[k]), limit[k * 2] - most)
		limit[k * 2 + 1] = minf(maxf(limit[k * 2 + 1], a[k]), limit[k * 2 + 1] + most)
	d["limit"] = limit


## Kąty stawu: [zgięcie, w bok, skręt, obrót rodzica od spoczynku, zamiana kość -> bryła].
func _angles(part: String, parent_basis: Basis, basis: Basis) -> Array:
	var d: Dictionary = _parts[part]
	var pd: Dictionary = _parts[d["parent"]]
	var parent_turn: Quaternion = parent_basis.get_rotation_quaternion() * (pd["turn"] as Quaternion) * (pd["rest"] as Quaternion).inverse()
	var back: Quaternion = (d["turn"] as Quaternion) * (d["rest"] as Quaternion).inverse()
	var q: Quaternion = (parent_turn.inverse() * basis.get_rotation_quaternion() * back).normalized()
	if q.w < 0.0:
		q = -q
	# Rozkład: skręt wzdłuż kości + wychylenie (zgięcie i ruch w bok).
	var dir: Vector3 = d["dir"]
	var along: float = q.x * dir.x + q.y * dir.y + q.z * dir.z
	var twist := Quaternion(dir.x * along, dir.y * along, dir.z * along, q.w)
	twist = twist.normalized() if twist.length_squared() > 0.000001 else Quaternion.IDENTITY
	var swing: Quaternion = q * twist.inverse()
	if swing.w < 0.0:
		swing = -swing
	var v := Vector3(swing.x, swing.y, swing.z)
	var size: float = v.length()
	v = v / size * (2.0 * atan2(size, swing.w)) if size > 0.00001 else Vector3.ZERO
	return [v.dot(d["bend"]), v.dot(d["side"]), 2.0 * atan2(along, q.w), parent_turn, back]


## Obrót bryły `basis` przycięty do zakresu stawu przy rodzicu obróconym o `parent_basis` (świat).
func _limited(part: String, parent_basis: Basis, basis: Basis) -> Basis:
	var d: Dictionary = _parts[part]
	var a: Array = _angles(part, parent_basis, basis)
	var limit: PackedFloat32Array = d["limit"]
	var bend: float = clampf(a[0], limit[0], limit[1])
	var side: float = clampf(a[1], limit[2], limit[3])
	var roll: float = clampf(a[2], limit[4], limit[5])
	if bend == a[0] and side == a[1] and roll == a[2]:
		return basis
	var w: Vector3 = (d["bend"] as Vector3) * bend + (d["side"] as Vector3) * side
	var angle: float = w.length()
	var fixed: Quaternion = Quaternion(w / angle, angle) if angle > 0.00001 else Quaternion.IDENTITY
	return Basis(((a[3] as Quaternion) * fixed * Quaternion(d["dir"], roll) * (a[4] as Quaternion).inverse()).normalized())


## Staw poza zakresem ruchu: bryła dostaje prędkość obrotową z powrotem do zakresu (wokół punktu stawu), a gdy przekroczenie
## jest duże - także od razu część obrotu. Rodzic dostaje przeciwny moment, więc ciało nie nabiera energii znikąd.
func _limit_joints() -> void:
	for part: String in _order:
		var d: Dictionary = _parts[part]
		if not d.has("limit") or not d.has("parent"):
			continue
		var rb: RigidBody3D = d["body"]
		var parent_body: RigidBody3D = _parts[d["parent"]]["body"]
		if not is_instance_valid(rb) or not is_instance_valid(parent_body):
			continue
		var now: Basis = rb.global_basis.orthonormalized()
		var good: Basis = _limited(part, parent_body.global_basis.orthonormalized(), now)
		var turn: Quaternion = (good * now.inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		var angle: float = turn.get_angle()
		if angle < lerpf(0.01, 0.14, _calm):   # leżące ciało nie walczy o ostatnie stopnie - może zasnąć
			continue
		var axis: Vector3 = turn.get_axis()
		var pivot: Vector3 = parent_body.global_transform * (d["pivot_parent"] as Vector3)
		if angle > LIMIT_HARD:
			var jump := Quaternion(axis, angle - LIMIT_HARD)
			var local: Vector3 = d["pivot_child"]
			rb.global_basis = Basis(jump) * now
			rb.global_position = pivot - rb.global_basis * local
		var speed: float = (rb.angular_velocity - parent_body.angular_velocity).dot(axis)
		var add: float = minf(angle * LIMIT_RATE, LIMIT_SPEED) - speed
		if add <= 0.0:
			continue
		var share: float = rb.mass / (rb.mass + parent_body.mass)
		rb.angular_velocity += axis * add * (1.0 - share)
		rb.linear_velocity += (axis * add * (1.0 - share)).cross(rb.global_position - pivot)
		parent_body.angular_velocity -= axis * add * share * 0.5


## Pilnowanie stawów i prędkości (patrz opis na górze). Rodzice są w _order przed dziećmi,
## więc poprawiony kawałek ciągnie za sobą swoje dzieci.
func _guard_joints() -> void:
	for part: String in _order:
		var d: Dictionary = _parts[part]
		var rb: RigidBody3D = d["body"]
		if not is_instance_valid(rb):
			continue
		if not rb.global_transform.origin.is_finite() or not rb.linear_velocity.is_finite():
			clear()  # fizyka się wysypała - postać zaraz dostanie nowy ragdoll (Player)
			return
		# Na starcie nic nie może lecieć dużo szybciej niż postać w chwili upadku.
		var max_v: float = MAX_LINEAR_SPEED if _age > 0.6 else minf(MAX_LINEAR_SPEED, _start_speed)
		if rb.linear_velocity.length() > max_v:
			rb.linear_velocity = rb.linear_velocity.limit_length(max_v)
		if rb.angular_velocity.length() > MAX_ANGULAR_SPEED:
			rb.angular_velocity = rb.angular_velocity.limit_length(MAX_ANGULAR_SPEED)
		if not d.has("parent"):
			continue
		var parent_body: RigidBody3D = _parts[d["parent"]]["body"]
		var at_parent: Vector3 = parent_body.global_transform * (d["pivot_parent"] as Vector3)
		var at_child: Vector3 = rb.global_transform * (d["pivot_child"] as Vector3)
		var err: Vector3 = at_parent - at_child
		if err.length() <= JOINT_SLACK:
			continue
		# Staw się rozjechał: kawałek wraca do rodzica. Ruch wyrównujemy tylko przy dużym
		# rozjechaniu (wybuch fizyki) - zwykłe "szarpnięcie" (popchnięta głowa leci pierwsza,
		# reszta za nią) ma zostać.
		rb.global_position += err
		if err.length() > 0.3:
			var parent_vel: Vector3 = parent_body.linear_velocity \
					+ parent_body.angular_velocity.cross(at_parent - parent_body.global_position)
			rb.linear_velocity = rb.linear_velocity.lerp(parent_vel, 0.6)
			rb.angular_velocity = parent_body.angular_velocity


func _process_modification() -> void:
	if _parts.is_empty():
		return
	var sk: Skeleton3D = get_skeleton()
	var inv: Transform3D = sk.global_transform.affine_inverse()
	_update_visual()
	for part: String in _order:
		if _visual.has(part):
			var d: Dictionary = _parts[part]
			sk.set_bone_global_pose(d["bone"], inv * (_visual[part] as Transform3D) * (d["offset"] as Transform3D))
	if boots > 0.0:
		for n: String in ["Foot.L", "Foot.R", "Hand.L", "Hand.R"]:
			var i: int = sk.find_bone(bone_map.call(n))
			if i >= 0:
				sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion())
	if after_pose.is_valid():
		after_pose.call(_ground)


## Położenie kawałków do RYSOWANIA: od miednicy w dół łańcucha - każdy kawałek ma obrót ze
## swojej bryły, ale jest zawsze doczepiony w stawie do (rysowanego) rodzica. Nawet gdy fizyka
## na chwilę rozerwie staw, siatka postaci się nie rozciąga.
func _update_visual() -> void:
	_visual.clear()
	for part: String in _order:
		var d: Dictionary = _parts[part]
		var rb: RigidBody3D = d["body"]
		if not is_instance_valid(rb):
			continue
		var t: Transform3D = rb.global_transform
		if not t.origin.is_finite() or not t.basis.is_finite():
			continue
		if _simulating and d.has("vis") and d.has("prev_p") and t.origin.distance_to(d["prev_p"]) > VISUAL_JUMP:
			t = d["vis"]
		if d.has("parent") and _visual.has(d["parent"]):
			var pivot: Vector3 = (_visual[d["parent"]] as Transform3D) * (d["pivot_parent"] as Vector3)
			var b: Basis = t.basis.orthonormalized()
			if d.has("limit"):
				b = _limited(part, (_visual[d["parent"]] as Transform3D).basis, b)
			t = Transform3D(b, pivot - b * (d["pivot_child"] as Vector3))
		_visual[part] = t
		d["vis"] = t


## Rysowane położenie kawałka (np. głowy - do kamery), bez rozjechanych stawów.
func visual_transform(part: String) -> Transform3D:
	if _visual.has(part):
		return _visual[part]
	var rb: RigidBody3D = body(part)
	return rb.global_transform if rb != null else Transform3D.IDENTITY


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
