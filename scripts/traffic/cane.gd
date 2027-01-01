class_name WalkingCane
extends Node3D
## Laska babci albo pimpa (Pedestrian, "cane" w VARIANTS: "wood" albo "gold" - czarna, ze złotą głową lamparta). Kosmetyczna, u każdego gracza liczona z jego kopii pieszego.
##
## Prawa dłoń leży na rączce, a gumowa stopka stoi na ziemi: babcia ją mija, po czym przestawia laskę do przodu, jak z prawdziwą.
## Przy gestach i noszeniu laska stoi oparta o prawe biodro, w pogoni służy do bicia ("swat"). Przewrócona ją gubi.
##
## Początek układu = środek rączki, trzonek w dół (-Y), rączka przód-tył (Z), trzonek schodzi z jej przedniego końca.

const WOOD := Color("7a4a25")
const RUBBER := Color("17150f")
const LACQUER := Color("141216")
const GOLD := Color("e6ad3c")
const HIGH: float = 0.43             ## wysokość rączki [ułamek wzrostu]
const REACH: float = 0.17            ## tak daleko przed ręką staje stopka [ułamek wzrostu]
const LIFT: float = 0.045
const STEP_TIME: float = 0.26
const ROLL: float = 0.55             ## dłoń leży na rączce z góry, a nie zwisa z niej jak z walizki [rad]
const FADE_END: float = 60.0
const IDLE_HAND: Array[String] = ["Listening_Gesture", "Stand_and_Chat"]   ## w tych gestach prawa ręka i tak zwisa, więc trzyma laskę dalej

static var _meshes: Dictionary = {}

var ped: Pedestrian
var length: float = 0.6
var style: String = "wood"
var _arm: Array = []
var _leg: int = -1
var _w: float = 1.0                  ## 1 = w ręce, 0 = oparta o biodro
var _tip := Vector3.INF              ## gdzie stoi stopka
var _from := Vector3.ZERO
var _step: float = 1.0
var _dropped: RigidBody3D


static func attach(to: Pedestrian, what: String = "wood") -> WalkingCane:
	var c := WalkingCane.new()
	c.style = what
	c.name = "Cane"
	c.ped = to
	c.top_level = true
	c.length = _round(HIGH * to.head_height())
	c._arm = Briefcase._arm(to.skeleton, "Right")
	c._leg = to.skeleton.find_bone("mixamorig_RightUpLeg")
	c.add_child(_visual(c.length, what))
	to.add_child(c)
	return c


## Po animacji i IK gestów (Pedestrian).
func pose(dt: float) -> void:
	if not visible:
		return
	if ped.hold_at[1] != null:      # latarka zamiast laski
		global_position = Vector3(0, -50, 0)
		return
	var hold: bool = ped.hold_at[0] == null and ped.rest_on == null and not ped.is_carrying() \
			and (not Pedestrian._gesture_clips.has(ped._clip) or ped._clip in IDLE_HAND) and ped._gest_w < 0.3
	_w = move_toward(_w, 1.0 if hold else 0.0, dt * 3.0)
	var h: float = ped.head_height()
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var fwd: Vector3 = -yaw.z
	var sk: Skeleton3D = ped.skeleton
	var w: float = smoothstep(0.0, 1.0, _w)
	var t: Transform3D = _in_hand(yaw, fwd, h, w, dt)
	if w < 0.999:
		var hip: Vector3 = sk.global_transform * sk.get_bone_global_pose(_leg).origin if _leg >= 0 else ped.global_position + Vector3.UP * h * 0.5
		var tip: Vector3 = Vector3(hip.x, ped.floor_y(), hip.z) + yaw.x * 0.17 * h + fwd * (0.05 + 0.34 * h * ped.sit.w)
		var up: Vector3 = (hip + yaw.x * 0.10 * h + fwd * (0.04 + 0.27 * h * ped.sit.w) - tip).normalized()
		t = _along(tip + up * length, tip, fwd).interpolate_with(t, w)
	if ped._gest_last == "swat" and ped._gest_w > 0.05:  # przedłuża rękę: znad głowy w dół przed siebie
		var k: float = smoothstep(0.16, 0.34, ped._gest_t)
		var out: Vector3 = (Vector3.UP * lerpf(1.0, -0.25, k) + fwd * lerpf(-0.35, 1.0, k)).normalized()
		for f: Array in _arm[3]:
			sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(f[1], ped._gest_w))
		t = t.interpolate_with(Transform3D(Basis(yaw.x, -out, yaw.x.cross(-out).normalized()), ped.grip(0).origin), minf(1.0, ped._gest_w * 1.5))
	global_transform = t


## Dłoń na rączce i stopka na ziemi.
func _in_hand(yaw: Basis, fwd: Vector3, h: float, w: float, dt: float) -> Transform3D:
	var sk: Skeleton3D = ped.skeleton
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var shoulder: Vector3 = sk.global_transform * sk.get_bone_global_pose(_arm[0]).origin
	var wrist: Vector3 = sk.global_transform * sk.get_bone_global_pose(_arm[2]).origin
	var swing: float = clampf((wrist - shoulder).dot(fwd) / h, -0.2, 0.2) * 0.35       # ręka z laską prawie nie macha
	var ground: float = ped.floor_y()
	var at: Vector3 = Vector3(shoulder.x, ground, shoulder.z) + yaw.x * 0.055 * h + fwd * (0.075 + swing + 0.17 * ped.sit.w) * h      # siedząc - przed kolanem
	at.y += HIGH * h
	if w > 0.001:
		var axes: Basis = yaw * Basis(Vector3.BACK, ROLL)
		var target: Vector3 = at - axes * Pedestrian.GRIP_AT * ped.size
		ped._two_bone(_arm[0], _arm[1], _arm[2], to_sk * target, (to_sk.basis * (yaw.z + yaw.x * 0.5)).normalized(), w)
		ped.turn_hand(0, axes, w)
		for f: Array in _arm[3]:
			sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(f[1], w))
	var g: Transform3D = ped.grip(0)
	var top: Vector3 = g.origin + (g.basis.y * 0.016 - g.basis.x * 0.004) * ped.size if w > 0.001 else at      # pod samą dłonią
	var foot := Vector3(at.x, ground, at.z)
	# Stopka stoi, aż ręka ją minie; wtedy laska idzie do przodu.
	if not _tip.is_finite() or _tip.distance_to(foot) > 0.45 * h:
		_tip = foot + fwd * 0.05 * h
		_step = 1.0
	var gap: Vector3 = _tip - foot
	if _step >= 1.0 and (gap.dot(fwd) < -0.06 * h or absf(gap.dot(yaw.x)) > 0.10 * h):
		_from = _tip
		_step = 0.0
	if _step < 1.0:
		_step = minf(1.0, _step + dt / STEP_TIME)
		var goal: Vector3 = foot + fwd * (REACH if ped.vel.length() > 0.15 else 0.04) * h
		_tip = _from.lerp(goal, smoothstep(0.0, 1.0, _step)) + Vector3.UP * sin(_step * PI) * LIFT
	return _along(top, _tip, fwd)


## Laska z rączką w `top` i stopką w `tip` (parę procent długości różnicy ginie w skali trzonka).
func _along(top: Vector3, tip: Vector3, fwd: Vector3) -> Transform3D:
	var up: Vector3 = top - tip
	var long: float = clampf(up.length() / length, 0.85, 1.15)
	up = up.normalized()
	var z: Vector3 = (-fwd - up * up.dot(-fwd)).normalized()
	return Transform3D(Basis(up.cross(z), up * long, z), top)


# --- Wypadanie z ręki ---------------------------------------------------------------------------------------------

func _exit_tree() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()


## Przewrócona babcia gubi laskę: leci osobno (na pokaz, u każdego gracza).
func drop(push: Vector3) -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.02
	cap.height = length
	cs.shape = cap
	cs.position = Vector3(0, -length * 0.5, -0.04)
	body.add_child(cs)
	body.add_child(_visual(length, style))
	ped.get_parent().add_child(body)
	body.global_transform = global_transform.orthonormalized()
	body.linear_velocity = push.limit_length(5.0) * 0.6 + Vector3.UP * 1.2
	body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-2, 2), randf_range(-6, 6))
	_dropped = body


func take_back() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_dropped = null
	visible = true
	_w = 1.0
	_tip = Vector3.INF


# --- Budowa -------------------------------------------------------------------------------------------------------

## Długości co 2 cm: kilka gotowych lasek zamiast osobnej na każdy wzrost.
static func _round(long: float) -> float:
	return roundf(long * 50.0) / 50.0


## Wszystkie laski, jakie mogą być potrzebne (przy wczytywaniu miasta). `tall` = wzrost przy wielkości 1.
static func warm(tall: float, what: String = "wood") -> void:
	for i in range(roundi(HIGH * tall * Pedestrian.SIZE_MIN * 50.0), roundi(HIGH * tall * Pedestrian.SIZE_MAX * 50.0) + 1):
		_mesh(i / 50.0, what)


static func _visual(long: float, what: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(long, what)
	mi.visibility_range_end = FADE_END
	return mi


## Trzonek zwężający się ku dołowi, łuk i rączka zakończona kulką - jedna siatka (kolory w wierzchołkach).
static func _mesh(long: float, what: String) -> ArrayMesh:
	var key: String = "%s%d" % [what, roundi(long * 50.0)]
	if _meshes.has(key):
		return _meshes[key]
	if what == "gold":
		_meshes[key] = _gold(long)
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: Array = [[Vector3(0, -long + 0.03, -0.062), 0.0105], [Vector3(0, -0.12, -0.062), 0.0135], [Vector3(0, -0.045, -0.062), 0.0140]]
	for i in range(1, 6):            # łuk z trzonka w rączkę
		var a: float = i / 5.0 * PI * 0.5
		line.append([Vector3(0, -0.045 + sin(a) * 0.045, -0.062 + (1.0 - cos(a)) * 0.045), 0.0145])
	line.append([Vector3(0, 0.0, 0.03), 0.0165])
	line.append([Vector3(0, -0.004, 0.062), 0.0155])
	_tube(st, line, WOOD)
	_tube(st, [[Vector3(0, -0.004, 0.060), 0.0165], [Vector3(0, -0.005, 0.070), 0.0205], [Vector3(0, -0.007, 0.082), 0.017], [Vector3(0, -0.008, 0.088), 0.006]], WOOD.darkened(0.25))
	_tube(st, [[Vector3(0, -long, -0.062), 0.0165], [Vector3(0, -long + 0.012, -0.062), 0.018], [Vector3(0, -long + 0.05, -0.062), 0.0135]], RUBBER)
	st.index()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.5
	mesh.surface_set_material(0, m)
	_meshes[key] = mesh
	return mesh


## Laska pimpa: lakierowany trzonek ze złotą skuwką, a na rączce złota głowa lamparta patrzy do przodu (wystaje spod dłoni).
static func _gold(long: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, [[Vector3(0, -long + 0.05, -0.062), 0.0115], [Vector3(0, -0.3, -0.062), 0.0135], [Vector3(0, -0.075, -0.062), 0.0145]], LACQUER)
	st.index()
	var mesh: ArrayMesh = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, [[Vector3(0, -long, -0.062), 0.012], [Vector3(0, -long + 0.006, -0.062), 0.0145], [Vector3(0, -long + 0.055, -0.062), 0.0135]], GOLD)
	_tube(st, [[Vector3(0, -0.085, -0.062), 0.0165], [Vector3(0, -0.078, -0.062), 0.019], [Vector3(0, -0.062, -0.062), 0.0175], [Vector3(0, -0.02, -0.062), 0.019]], GOLD)
	_tube(st, [[Vector3(0, -0.002, -0.070), 0.018], [Vector3(0, 0.0, 0.03), 0.0165], [Vector3(0, -0.006, 0.066), 0.0150], [Vector3(0, -0.014, 0.084), 0.009]], GOLD)
	_ball(st, Vector3(0, 0.006, -0.084), Vector3(0.031, 0.029, 0.033), GOLD)                     # głowa
	_ball(st, Vector3(0, -0.003, -0.111), Vector3(0.018, 0.013, 0.016), GOLD.lightened(0.08))     # pysk
	_ball(st, Vector3(0, 0.004, -0.124), Vector3(0.007, 0.005, 0.005), GOLD.darkened(0.55))       # nos
	for x: float in [-1.0, 1.0]:
		_ball(st, Vector3(x * 0.023, 0.032, -0.074), Vector3(0.011, 0.012, 0.007), GOLD)
		_ball(st, Vector3(x * 0.0135, 0.0145, -0.1095), Vector3(0.0055, 0.0042, 0.004), GOLD.darkened(0.75))
		_ball(st, Vector3(x * 0.022, -0.006, -0.094), Vector3(0.012, 0.014, 0.014), GOLD)
	st.index()
	st.commit(mesh)
	for i in 2:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = [0.22, 0.3][i]
		m.metallic = [0.0, 0.85][i]
		mesh.surface_set_material(i, m)
	return mesh


static func _ball(st: SurfaceTool, at: Vector3, size: Vector3, color: Color) -> void:
	const A: int = 10
	const B: int = 6
	st.set_color(color)
	for i in B:
		for k in A:
			var q: Array = []
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var v: float = PI * float(c[0]) / B
				var u: float = TAU * float(c[1]) / A
				q.append(Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u)))
			for j: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(((q[j] as Vector3) / size).normalized())
				st.add_vertex(at + (q[j] as Vector3) * size)


## Rurka po punktach [[środek, promień], ...] w płaszczyźnie YZ, z zamkniętymi końcami.
static func _tube(st: SurfaceTool, line: Array, color: Color) -> void:
	const N: int = 10
	var rings: Array = []
	for i in line.size():
		var way: Vector3 = ((line[mini(i + 1, line.size() - 1)][0] as Vector3) - (line[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var side: Vector3 = way.cross(Vector3.RIGHT).normalized()
		var ring: Array = []
		for k in N:
			var a: float = TAU * k / N
			var n: Vector3 = Vector3.RIGHT * cos(a) + side * sin(a)
			ring.append([(line[i][0] as Vector3) + n * float(line[i][1]), n])
		rings.append([ring, way])
	st.set_color(color)
	for i in rings.size() - 1:
		for k in N:
			var a: Array = rings[i][0][k]
			var b: Array = rings[i][0][(k + 1) % N]
			var c: Array = rings[i + 1][0][(k + 1) % N]
			var d: Array = rings[i + 1][0][k]
			for v: Array in [a, b, c, a, c, d]:
				st.set_normal(v[1])
				st.add_vertex(v[0])
	for end: Array in [[rings[0], -1.0], [rings[-1], 1.0]]:
		var ring: Array = end[0][0]
		for k in range(1, N - 1):
			for j: int in ([0, k, k + 1] if end[1] > 0.0 else [0, k + 1, k]):
				st.set_normal((end[0][1] as Vector3) * end[1])
				st.add_vertex(ring[j][0])
