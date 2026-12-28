class_name Briefcase
extends Node3D
## Teczka biznesmena (Pedestrian, "briefcase" w VARIANTS). Kosmetyczna, u każdego gracza liczona z jego kopii
## pieszego - nic nie trzeba przesyłać.
##
## Wisi w prawej ręce (dłoń zaciśnięta na rączce, ramię prawie nie macha). Gdy rozmawia rękami, stawia ją obok
## siebie na podłodze i podnosi, gdy skończy. Niosąc coś oburącz, kładzie ją na wierzch; coś w prawej ręce -
## teczka idzie do lewej. Bije się nią ("swat"). Przewrócony gubi ją i sypią się faktury.
##
## Początek układu = środek rączki, teczka w dół (-Y), długim bokiem przód-tył (Z).

const SIZE := Vector3(0.105, 0.25, 0.36)
## Od środka rączki do wierzchu teczki [m].
const HANDLE: float = 0.05
const COLORS: Array[Color] = [Color("4a2a17"), Color("1d1b1b"), Color("6b3f20"), Color("4a1a1e")]
const BRASS := Color("c9a24a")
const DARK := Color("191412")
## Ręka z teczką: odchylenie od tułowia [°] i ile zostaje z machania przy chodzie.
const ARM_OUT: float = 13.0
const SWING: float = 0.4
const FADE_END: float = 70.0
## Dalej niż tyle [m] od postawionej teczki - stawia ją od nowa przy sobie.
const LEFT_BEHIND: float = 0.9

static var _meshes: Dictionary = {}

var ped: Pedestrian
var box: Vector3 = SIZE             ## wymiary (reklamówka ma swoje - CarrierBag)
var grip: float = HANDLE
var _mesh: ArrayMesh
var _w: float = 1.0                   ## 1 = w ręce, 0 = odstawiona
var _left: float = 0.0                ## 1 = w lewej ręce
var _stand := Transform3D.IDENTITY    ## gdzie stoi odstawiona
var _dropped: RigidBody3D
var _arms: Array = []                 ## [prawa, lewa]: [ramię, przedramię, dłoń, palce [[kość, spoczynek, zacisk]]]


static func attach(to: Pedestrian) -> Briefcase:
	var c := Briefcase.new()
	c._hang(to, _mesh_for(COLORS[hash(to.id * 31 + 7) % COLORS.size()]))
	return c


func _hang(to: Pedestrian, mesh: ArrayMesh) -> void:
	name = "Briefcase"
	ped = to
	top_level = true
	_mesh = mesh
	add_child(_visual(mesh, to.size))
	for side: String in ["Right", "Left"]:
		_arms.append(_arm(to.skeleton, side))
	to.add_child(self)


func _exit_tree() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()


# --- Co klatkę ----------------------------------------------------------------------------------------------------

## Po animacji i IK gestów (Pedestrian): układa rękę i teczkę.
func pose(dt: float) -> void:
	if not visible:
		return
	var swat: bool = ped._gest_last == "swat" and ped._gest_w > 0.05
	var on_top: bool = ped.is_carrying() and ped.carry_two
	var hands_busy: bool = on_top or Pedestrian._gesture_clips.has(ped._clip) or (ped._gest_w >= 0.3 and not swat) or ped.sit.w > 0.0
	if hands_busy and _w >= 1.0 and not on_top:
		_stand = _place_beside()
	_w = move_toward(_w, 0.0 if hands_busy else 1.0, dt * 3.5)
	_left = move_toward(_left, 1.0 if ped.is_carrying() and not on_top else 0.0, dt * 3.5)
	if on_top:
		var item: Transform3D = ped.carry_transform(ped.carry_size)
		var flat: Basis = item.basis * Basis(Vector3.FORWARD, PI * 0.5)
		_stand = Transform3D(flat, item.origin + Vector3.UP * (ped.carry_size.y + box.x * ped.size) * 0.5
				- flat.y * -(grip + box.y * 0.5) * ped.size)
	elif _w < 1.0 and Vector2(_stand.origin.x - ped.global_position.x, _stand.origin.z - ped.global_position.z).length() > LEFT_BEHIND:
		_stand = _stand.interpolate_with(_place_beside(), minf(1.0, dt * 8.0))

	var w: float = smoothstep(0.0, 1.0, _w)
	var right: Transform3D = _hold(0, w * (1.0 - _left) * (0.0 if swat else 1.0))
	var t: Transform3D = right
	if _left > 0.0:
		t = right.interpolate_with(_hold(1, w * _left), smoothstep(0.0, 1.0, _left))
		t.origin += ped.facing() * sin(PI * _left) * 0.3  # przekłada przed brzuchem
	t = _dangle(t, dt)
	if w < 1.0:
		t = _stand.interpolate_with(t, w)
	if swat:
		t = t.interpolate_with(_swing_down(), minf(1.0, ped._gest_w * 1.5))
	global_transform = t


## Jak wisi w ręce: teczka sztywno, reklamówka się buja.
func _dangle(t: Transform3D, _dt: float) -> Transform3D:
	return t


## Ręka `i` (0 prawa, 1 lewa) opuszczona z zaciśniętą dłonią, z wagą `w`; zwraca miejsce teczki w tej ręce.
func _hold(i: int, w: float) -> Transform3D:
	var sk: Skeleton3D = ped.skeleton
	var arm: Array = _arms[i]
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	if w > 0.001:
		var to_sk: Transform3D = sk.global_transform.affine_inverse()
		var a: Vector3 = sk.get_bone_global_pose(arm[0]).origin
		var b: Vector3 = sk.get_bone_global_pose(arm[1]).origin
		var c: Vector3 = sk.get_bone_global_pose(arm[2]).origin
		var side: float = 1.0 if i == 0 else -1.0
		var out: float = deg_to_rad(ARM_OUT)
		var hand: Vector3 = yaw.inverse() * (sk.global_transform.basis * (c - a))
		var reach: float = (a.distance_to(b) + b.distance_to(c)) * 0.97 * sk.global_transform.basis.get_scale().x
		var dir := Vector3(sin(out) * side, -cos(out), clampf(hand.z / reach, -0.8, 0.8) * SWING - 0.03).normalized()
		var at: Vector3 = sk.global_transform * a + yaw * (dir * reach)
		var pole: Vector3 = yaw.z + yaw.x * side * 0.4  # łokieć w tył
		ped._two_bone(arm[0], arm[1], arm[2], to_sk * at, (to_sk.basis * pole).normalized(), w)
		# Dłoń w przedłużeniu ręki, grzbietem na zewnątrz - rączka biegnie przód-tył.
		var now: Basis = sk.get_bone_global_pose(arm[2]).basis.orthonormalized()
		var want: Basis = to_sk.basis.orthonormalized() * yaw * Basis(Vector3.UP, PI) * sk.get_bone_global_rest(arm[2]).basis.orthonormalized()
		Pedestrian._rotate_global(sk, arm[2], Basis(Quaternion.IDENTITY.slerp((want * now.inverse()).get_rotation_quaternion(), w)))
		for f: Array in arm[3]:
			sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(f[1], w))
	return Transform3D(yaw * Basis(Vector3.RIGHT, deg_to_rad(4.0)), ped.grip(i).origin)


## Zamach znad głowy w dół przed siebie: teczka przedłuża rękę (jak laska babci).
func _swing_down() -> Transform3D:
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var k: float = smoothstep(0.16, 0.34, ped._gest_t)
	var out: Vector3 = (Vector3.UP * lerpf(1.0, -0.25, k) - yaw.z * lerpf(-0.35, 1.0, k)).normalized()
	return Transform3D(Basis(yaw.x, -out, yaw.x.cross(-out).normalized()), ped.grip(0).origin)


## Wolne miejsce na podłodze: po prawej, a gdy tam ściana - z tyłu, z przodu albo po lewej.
func _place_beside() -> Transform3D:
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var foot := Vector3(ped.global_position.x, ped.floor_y(), ped.global_position.z)
	var far: float = 0.42 * ped.size
	if ped.is_seated():         # przed ławką, obok nóg
		return Transform3D(yaw * Basis(Vector3.UP, 0.12), foot - yaw.z * 0.46 + yaw.x * 0.21 + Vector3.UP * (grip + box.y) * ped.size)
	var space: PhysicsDirectSpaceState3D = ped.get_world_3d().direct_space_state
	var best: Vector3 = yaw.x
	for d: Vector3 in [Vector3(1, 0, 0), Vector3(0.7, 0, 0.7), Vector3(0.7, 0, -0.7), Vector3(-1, 0, 0)]:
		var from: Vector3 = foot + Vector3.UP * 0.15
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + yaw * d * (far + box.x), 1)).is_empty():
			best = yaw * d
			break
	return Transform3D(yaw * Basis(Vector3.UP, 0.25), foot + best * far + Vector3.UP * (grip + box.y) * ped.size)


# --- Wypadanie z ręki ---------------------------------------------------------------------------------------------

## Przewrócony gubi teczkę: leci osobno, a z niej faktury.
func drop(push: Vector3) -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	var k: float = ped.size
	var body := RigidBody3D.new()
	body.name = "BriefcaseDrop"
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 1.5
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box * k
	cs.shape = shape
	cs.position.y = -(grip + box.y * 0.5) * k
	body.add_child(cs)
	body.add_child(_visual(_mesh, k))
	ped.get_parent().add_child(body)
	body.global_transform = global_transform
	body.linear_velocity = push.limit_length(5.0) * 0.6 + Vector3.UP * 1.4
	body.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-3, 3), randf_range(-5, 5))
	_dropped = body
	_spill(body, cs.position, push)


## Co się z niej sypie: z teczki faktury.
func _spill(body: RigidBody3D, mid: Vector3, _push: Vector3) -> void:
	var papers := _papers()
	body.add_child(papers)
	papers.position = mid
	papers.emitting = true


## Wstał: podnosi ją z miejsca, w którym leży (daleko - po prostu znów ją ma).
func take_back() -> void:
	_w = 1.0
	if is_instance_valid(_dropped):
		var t: Transform3D = _dropped.global_transform.orthonormalized()
		if not visible and t.origin.distance_to(ped.global_position) < 2.0:
			_stand = t
			_w = 0.0
		_dropped.queue_free()
	_dropped = null
	visible = true


static func _papers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 14
	p.lifetime = 2.6
	p.explosiveness = 0.85
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0, -2.2, 0)
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.scale_amount_min = 0.8
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _meshes.has("paper"):
		var q := QuadMesh.new()
		q.size = Vector2(0.1, 0.14)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.93, 0.92, 0.88)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		q.material = m
		_meshes["paper"] = q
	p.mesh = _meshes["paper"]
	return p


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _arm(sk: Skeleton3D, side: String) -> Array:
	var prefix: String = "mixamorig_%s" % side
	var fingers: Array = []
	var row: Array = CharacterModel.GRIP_FINGERS.map(func(f: String) -> int: return sk.find_bone("%sHand%s1" % [prefix, f])) \
			.filter(func(b: int) -> bool: return b >= 0)      # część postaci nie ma wskazującego albo małego palca
	if row.size() >= 2:
		var axis: Vector3 = (sk.get_bone_global_rest(row[0]).origin - sk.get_bone_global_rest(row[-1]).origin).normalized()
		if side == "Left":
			axis = -axis
		for finger: String in CharacterModel.GRIP_FINGERS + (["Thumb"] as Array[String]):
			for j in 3:
				var b: int = sk.find_bone("%sHand%s%d" % [prefix, finger, j + 1])
				if b < 0:
					continue
				var deg: float = CharacterModel.GRIP_THUMB[j] if finger == "Thumb" else CharacterModel.GRIP_ANGLES[j]
				var bg: Quaternion = sk.get_bone_global_rest(b).basis.get_rotation_quaternion()
				fingers.append([b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * (bg.inverse() * Quaternion(axis, deg_to_rad(deg)) * bg)])
	return [sk.find_bone(prefix + "Arm"), sk.find_bone(prefix + "ForeArm"), sk.find_bone(prefix + "Hand"), fingers]


static func _visual(mesh: ArrayMesh, k: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3.ONE * k
	mi.visibility_range_end = FADE_END
	return mi


## Jedna siatka z kolorami w wierzchołkach (jedno rysowanie), wspólna dla teczek tego koloru.
static func _mesh_for(leather: Color) -> ArrayMesh:
	var id: String = leather.to_html()
	if _meshes.has(id):
		return _meshes[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0, -HANDLE - SIZE.y * 0.5, 0)
	var top: float = -HANDLE
	# Dwie połówki i ciemniejszy szew między nimi.
	for s: float in [-1.0, 1.0]:
		_box(st, mid + Vector3(s * SIZE.x * 0.27, 0, 0), Vector3(SIZE.x * 0.46, SIZE.y, SIZE.z), 0.02, leather)
	_box(st, mid, Vector3(SIZE.x * 0.4, SIZE.y - 0.012, SIZE.z - 0.012), 0.012, leather.darkened(0.45))
	# Pas z klapą po obu stronach, zamki i okucia rogów.
	for s: float in [-1.0, 1.0]:
		_box(st, mid + Vector3(s * SIZE.x * 0.5, 0.055, 0), Vector3(0.008, 0.012, SIZE.z * 0.94), 0.004, leather.darkened(0.3))
		for z: float in [-0.1, 0.1]:
			_box(st, Vector3(s * SIZE.x * 0.49, top - 0.045, z), Vector3(0.016, 0.05, 0.034), 0.006, BRASS)
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_box(st, mid + Vector3(s * (SIZE.x * 0.5 - 0.013), y * (SIZE.y * 0.5 - 0.016), z * (SIZE.z * 0.5 - 0.016)),
						Vector3(0.032, 0.038, 0.038), 0.012, BRASS)
	# Rączka: dwa uchwyty z mosiądzu i gruby, ciemny chwyt.
	for z: float in [-0.058, 0.058]:
		_box(st, Vector3(0, top + HANDLE * 0.45, z), Vector3(0.016, HANDLE * 1.15, 0.016), 0.005, BRASS)
	_box(st, Vector3(0, 0.0, 0), Vector3(0.03, 0.026, 0.135), 0.0125, DARK)
	st.index()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.5
	mesh.surface_set_material(0, m)
	_meshes[id] = mesh
	return mesh


## Pudełko z zaokrąglonymi krawędziami.
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, r: float, color: Color) -> void:
	var h: Vector3 = size * 0.5
	st.set_color(color)
	for axis in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		var us: Array[float] = [-h[u], -h[u] + r * 0.5, -h[u] + r, h[u] - r, h[u] - r * 0.5, h[u]]
		var vs: Array[float] = [-h[v], -h[v] + r * 0.5, -h[v] + r, h[v] - r, h[v] - r * 0.5, h[v]]
		for s: float in [-1.0, 1.0]:
			for i in 5:
				for j in 5:
					var quad: Array[Vector3] = []
					for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
						var p := Vector3.ZERO
						p[axis] = h[axis] * s
						p[u] = us[c.x]
						p[v] = vs[c.y]
						quad.append(p)
					for n: int in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]):
						var p: Vector3 = quad[n]
						var core := p.clamp(-h + Vector3.ONE * r, h - Vector3.ONE * r)
						var normal: Vector3 = (p - core).normalized()
						st.set_normal(normal)
						st.add_vertex(at + core + normal * r)
