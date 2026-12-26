class_name SelfiePhone
extends Node3D
## Telefon influencerki (Pedestrian, "phone" w VARIANTS). Kosmetyczny, u każdego gracza liczony z jego kopii pieszej -
## nic nie trzeba przesyłać (przerwy między pozami losuje id, więc u wszystkich jest podobnie).
##
## Zawsze w prawej dłoni: ręka luźno w dole, telefon przed nosem (przewija) albo wyciągnięta ręka - idąc nagrywa się, stojąc
## robi selfie z błyskiem. Rozmowa przez telefon (klip) ma go w lewej ręce, przy uchu. Niosąc coś, chowa go. Przewrócona gubi.
##
## Układ telefonu: x = prawo, y = góra, z = ekran (patrzy na właścicielkę); środek układu = środek telefonu.

const SIZE := Vector3(0.082, 0.165, 0.015)
const CASES: Array[Color] = [Color("e0568c"), Color("f3ece6"), Color("7fc8bd"), Color("a884c8"), Color("d8b45a"), Color("26242a")]
const FADE_END: float = 45.0
## Palce biegną ukosem przez plecy telefonu: tyle z kierunku "w górę", reszta w bok.
const ACROSS: Array[Vector2] = [Vector2(0.55, 0.835), Vector2(0.86, 0.51)]   ## prawa (przed twarzą), lewa (przy uchu)
## Przy uchu, w układzie modelu w pozie spoczynkowej: środek telefonu i jego oś od ust do ucha.
const EAR := Vector3(0.232, 1.225, 0.115)
const EAR_UP := Vector3(0.05, 0.13, -0.11)
const CURL: float = 0.5
enum { DOWN_, SCROLL, CAMERA }

static var _meshes: Dictionary = {}

var ped: Pedestrian
var _arms: Array = []                 ## [prawa, lewa]: jak Briefcase._arm + [osie dłoni, nasada palca, gdzie ta nasada]
var _head: int = -1
var _dropped: RigidBody3D
var _flash: MeshInstance3D
var _mode: int = SCROLL
var _left: float = 0.0                ## do następnej pozy [s]
var _raise: float = 0.0               ## ile ręki w pozie z telefonem
var _call_w: float = 0.0              ## ile ręki przy uchu
var _cam_w: float = 0.0               ## 0 = przewija, 1 = ręka wyciągnięta
var _shot_t: float = 0.0
var _out: float = 1.0                 ## 1 = na wierzchu, 0 = schowany
var _rng := RandomNumberGenerator.new()


static func attach(to: Pedestrian) -> SelfiePhone:
	var c := SelfiePhone.new()
	c.name = "Phone"
	c.ped = to
	c.top_level = true
	c._rng.seed = hash(to.id * 7919 + 13)
	c._head = to.skeleton.find_bone("mixamorig_Head")
	for side: String in ["Right", "Left"]:
		var arm: Array = Briefcase._arm(to.skeleton, side)
		var mid: int = to.skeleton.find_bone("mixamorig_%sHandMiddle1" % side)
		var hand: Transform3D = to.skeleton.get_bone_global_rest(arm[2])
		var f: Vector3 = (to.skeleton.get_bone_global_rest(mid).origin - hand.origin).normalized()
		var t: Vector3 = to.skeleton.get_bone_global_rest(to.skeleton.find_bone("mixamorig_%sHandIndex1" % side)).origin \
				- to.skeleton.get_bone_global_rest(to.skeleton.find_bone("mixamorig_%sHandPinky1" % side)).origin
		t = (t - f * t.dot(f)).normalized()
		var axes: Basis = _triad(f, t, side == "Right")
		arm.append(hand.basis.orthonormalized().inverse() * axes)
		arm.append(mid)
		arm.append(axes.inverse() * (to.skeleton.get_bone_global_rest(mid).origin - hand.origin))
		c._arms.append(arm)
	c.add_child(_visual(CASES[c._rng.randi() % CASES.size()], to.size))
	c._flash = MeshInstance3D.new()
	c._flash.mesh = _flash_mesh()
	c._flash.visible = false
	c.add_child(c._flash)
	to.add_child(c)
	return c


## Osie dłoni: palce, kciuk, wnętrze.
static func _triad(f: Vector3, t: Vector3, right: bool) -> Basis:
	return Basis(f, t, t.cross(f) if right else f.cross(t))


func _exit_tree() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()


# --- Co klatkę ----------------------------------------------------------------------------------------------------

## Po animacji i IK gestów (Pedestrian): układa rękę, głowę i telefon.
func pose(dt: float) -> void:
	if not visible:
		return
	var call: bool = ped._clip == Pedestrian.GESTURE_CLIPS["phone"]
	var talks: bool = Pedestrian._gesture_clips.has(ped._clip)
	var arm_busy: bool = talks or ped._gest_w > 0.05 or ped.is_carrying()
	var speed: float = ped.vel.length()
	_out = move_toward(_out, 0.0 if ped.is_carrying() else 1.0, dt * 4.0)
	_plan(dt, speed)
	var up: bool = not arm_busy and _mode != DOWN_ and speed < 1.9
	_raise = move_toward(_raise, 1.0 if up else 0.0, dt * 3.0)
	_cam_w = move_toward(_cam_w, 1.0 if _mode == CAMERA else 0.0, dt * 2.5)
	_call_w = move_toward(_call_w, 1.0 if call else 0.0, dt * 3.0)
	if _call_w > 0.001:
		_to_ear(smoothstep(0.0, 1.0, _call_w))
	if _raise > 0.001:
		_hold(smoothstep(0.0, 1.0, _raise), smoothstep(0.0, 1.0, _cam_w))
	if not talks:
		_fingers(0, 1.0 if ped._gest_w < 0.3 else 0.6)
	elif call:
		_fingers(1, 1.0)
	else:
		_fingers(0, 0.8)
	var t: Transform3D = _in_hand(1 if call else 0)
	t.basis = t.basis.scaled_local(Vector3.ONE * maxf(_out, 0.001))
	global_transform = t


## Co teraz robi: idąc przewija, nagrywa się albo macha ręką; stojąc najczęściej selfie.
func _plan(dt: float, speed: float) -> void:
	_left -= dt
	_shot_t += dt
	if _left <= 0.0:
		var r: float = _rng.randf()
		if speed < 0.2:
			_mode = SCROLL if _mode == CAMERA else CAMERA
		else:
			_mode = SCROLL if r < 0.45 else (CAMERA if r < 0.75 else DOWN_)
		_left = _rng.randf_range(3.5, 6.0) if _mode == CAMERA else _rng.randf_range(4.0, 9.0)
		_shot_t = 0.0
	var lit: bool = _mode == CAMERA and speed < 0.2 and _raise > 0.95 and _cam_w > 0.95 and fmod(_shot_t, 1.6) > 1.48
	_flash.visible = lit
	if lit:
		_flash.scale = Vector3.ONE * ped.size * (1.0 - absf(fmod(_shot_t, 1.6) - 1.54) / 0.08)


func _hold(w: float, cam: float) -> void:
	var sk: Skeleton3D = ped.skeleton
	var arm: Array = _arms[0]
	var h: float = ped.head_height()
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var shoulder: Vector3 = sk.global_transform * sk.get_bone_global_pose(arm[0]).origin
	var eyes: Vector3 = sk.global_transform * sk.get_bone_global_pose(_head).origin + Vector3.UP * 0.12 * h
	var low: Vector3 = ped.global_position + yaw * Vector3(0.075, 0.485, -0.235) * h
	var far: Vector3 = shoulder + yaw * Vector3(0.10, 0.17, -0.40) * h
	var wrist: Vector3 = low.lerp(far, cam)
	ped._two_bone(arm[0], arm[1], arm[2], to_sk * wrist, (to_sk.basis * (Vector3.DOWN + yaw.x * lerpf(0.5, 0.9, cam))).normalized(), w)
	# Ekran w stronę oczu, a dłoń obejmuje go od tyłu.
	var n: Vector3 = (eyes - wrist).normalized()
	var u: Vector3 = (Vector3.UP - n * n.y).normalized()
	_turn_hand(0, _palm(Basis(u.cross(n), u, n), 0), w)
	# Głowa: w dół do ekranu albo przechylona do zdjęcia.
	var tilt := Basis((yaw * Vector3(-1, 0, 0)).normalized(), deg_to_rad(lerpf(13.0, -3.0, cam)) * w) \
			* Basis((yaw * Vector3(0, 0, -1)).normalized(), deg_to_rad(9.0 * cam) * w) * Basis(Vector3.UP, deg_to_rad(-10.0) * w)
	var turn: Basis = to_sk.basis.orthonormalized()
	Pedestrian._rotate_global(sk, _head, turn * tilt * turn.inverse())


## Rozmowa: klip trzyma dłoń przy samym policzku - tu odsuwa ją tak, żeby telefon leżał między nią a uchem.
func _to_ear(w: float) -> void:
	var sk: Skeleton3D = ped.skeleton
	var arm: Array = _arms[1]
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var turn: Transform3D = sk.global_transform * sk.get_bone_global_pose(_head) * sk.get_bone_global_rest(_head).affine_inverse()
	var u: Vector3 = (turn.basis * EAR_UP).normalized()
	var n: Vector3 = turn.basis * Vector3.LEFT
	n = (n - u * n.dot(u)).normalized()
	var axes: Basis = _palm(Basis(u.cross(n), u, n), 1)
	var wrist: Vector3 = turn * EAR - _lies(axes, u) - axes * (arm[6] as Vector3) * sk.global_transform.basis.get_scale().x
	var side: Vector3 = Basis(Vector3.UP, ped.global_rotation.y) * Vector3.LEFT
	ped._two_bone(arm[0], arm[1], arm[2], to_sk * wrist, (to_sk.basis * (Vector3.DOWN + side * 0.8)).normalized(), w)
	_turn_hand(1, axes, w)


## Obraca dłoń `i` tak, żeby jej osie (palce, kciuk, wnętrze) były w świecie takie jak `axes`.
func _turn_hand(i: int, axes: Basis, w: float) -> void:
	var sk: Skeleton3D = ped.skeleton
	var hand: int = _arms[i][2]
	var want: Basis = sk.global_transform.basis.orthonormalized().inverse() * axes * (_arms[i][4] as Basis).inverse()
	var now: Basis = sk.get_bone_global_pose(hand).basis.orthonormalized()
	Pedestrian._rotate_global(sk, hand, Basis(Quaternion.IDENTITY.slerp((want * now.inverse()).get_rotation_quaternion(), w)))


## Osie dłoni `i` dla telefonu o osiach `p` (x prawo, y góra, z ekran).
static func _palm(p: Basis, i: int) -> Basis:
	var s: float = -1.0 if i == 0 else 1.0
	var a: Vector2 = ACROSS[i]
	return _triad(p.y * a.x + p.x * s * a.y, p.y * a.y - p.x * s * a.x, i == 0)


## Środek telefonu względem nasady palców.
func _lies(axes: Basis, up: Vector3) -> Vector3:
	return (axes.z * 0.026 + up * 0.035) * ped.size


## Telefon leżący w dłoni `i` tak, jak ona teraz jest ułożona.
func _in_hand(i: int) -> Transform3D:
	var sk: Skeleton3D = ped.skeleton
	var arm: Array = _arms[i]
	var hand: Transform3D = sk.global_transform * sk.get_bone_global_pose(arm[2])
	var h: Basis = hand.basis.orthonormalized() * (arm[4] as Basis)     # palce, kciuk, wnętrze
	var s: float = -1.0 if i == 0 else 1.0
	var a: Vector2 = ACROSS[i]
	var u: Vector3 = h.x * a.x + h.y * a.y
	var r: Vector3 = (h.x * a.y - h.y * a.x) * s
	var knuckle: Vector3 = (sk.global_transform * sk.get_bone_global_pose(arm[5])).origin
	return Transform3D(Basis(r, u, h.z), knuckle + _lies(h, u))


func _fingers(i: int, w: float) -> void:
	var sk: Skeleton3D = ped.skeleton
	for f: Array in _arms[i][3]:
		var rest: Quaternion = sk.get_bone_rest(f[0]).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(rest.slerp(f[1], CURL), w))


# --- Wypadanie z ręki ---------------------------------------------------------------------------------------------

func drop(push: Vector3) -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	var body := RigidBody3D.new()
	body.name = "PhoneDrop"
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.3
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE * ped.size
	cs.shape = box
	body.add_child(cs)
	var look: Node3D = get_child(0).duplicate()
	body.add_child(look)
	ped.get_parent().add_child(body)
	body.global_transform = global_transform.orthonormalized()
	body.linear_velocity = push.limit_length(5.0) * 0.7 + Vector3.UP * 2.2
	body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	_dropped = body


func take_back() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_dropped = null
	visible = true
	_mode = SCROLL     # najpierw sprawdza, czy cały
	_left = 4.0
	_raise = 0.0
	_cam_w = 0.0
	_call_w = 0.0
	global_transform = _in_hand(0)


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _visual(color: Color, k: float) -> MeshInstance3D:
	var id: String = color.to_html()
	if not _meshes.has(id):
		_meshes[id] = _build(color)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[id]
	mi.scale = Vector3.ONE * k
	mi.visibility_range_end = FADE_END
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Etui z kocimi uszami i trzema obiektywami; ekran świeci osobnym materiałem.
static func _build(color: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Briefcase._box(st, Vector3.ZERO, SIZE, 0.007, color)
	for s: float in [-1.0, 1.0]:    # uszy
		var base := Vector3(s * SIZE.x * 0.30, SIZE.y * 0.5 - 0.004, 0)
		for z: float in [-1.0, 1.0]:
			var tri: Array[Vector3] = [base + Vector3(-0.015, 0, z * 0.005), base + Vector3(0.015, 0, z * 0.005), base + Vector3(s * 0.006, 0.027, z * 0.002)]
			if z > 0.0:
				tri.reverse()
			for p: Vector3 in tri:
				st.set_color(color.darkened(0.12))
				st.set_normal(Vector3(0, 0, z))
				st.add_vertex(p)
	Briefcase._box(st, Vector3(-0.017, 0.052, -0.009), Vector3(0.040, 0.046, 0.006), 0.0028, color.darkened(0.25))
	for p: Vector2 in [Vector2(-0.026, 0.062), Vector2(-0.026, 0.042), Vector2(-0.008, 0.052)]:
		Briefcase._box(st, Vector3(p.x, p.y, -0.0125), Vector3(0.014, 0.014, 0.004), 0.0018, Color("15151a"))
	st.index()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.35
	mesh.surface_set_material(0, m)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Briefcase._box(st, Vector3(0, 0, SIZE.z * 0.5), Vector3(SIZE.x - 0.010, SIZE.y - 0.012, 0.0022), 0.001, Color("bfe3ff"))
	st.index()
	st.commit(mesh)
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(1, glow)
	return mesh


static func _flash_mesh() -> Mesh:
	if not _meshes.has("flash"):
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.55)
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = tex
		q.material = m
		_meshes["flash"] = q
	return _meshes["flash"]
