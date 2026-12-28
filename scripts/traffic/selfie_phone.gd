class_name SelfiePhone
extends Node3D
## Telefon influ (Pedestrian, "phone" w VARIANTS). Kosmetyczny, u każdego gracza liczony z jego kopii pieszego.
##
## Influ ma go zawsze w prawej dłoni; reszta przechodniów wyciąga telefon tylko na czas rozmowy (CALL): wtedy jest w tej ręce, którą animacja
## trzyma bliżej ucha, i leży przy uchu, ekranem do policzka. Gest "film": ręka wyciągnięta przed siebie,
## ekran do twarzy, obiektyw na ekipę. Bez gestu zaczyna nagrywać sama, gdy tylko na chwilę stanie (wants_to_film), i wtedy
## co jakiś czas błyska lampą (selfie). Przewróconej telefon wypada z ręki (drop), po wstaniu wraca (take_back).
##
## Początek układu = środek telefonu, góra +Y, ekran +Z.

const SIZE := Vector3(0.076, 0.152, 0.012)
const CASES: Array[Color] = [Color("f06a9b"), Color("f4efe8"), Color("1c1a1e"), Color("d0a64a"), Color("8f6fd0")]
const STILL: float = 0.9             ## po tylu sekundach stania wyciąga telefon [s]
const FADE_END: float = 45.0
const CURL: Array[float] = [0.12, 0.62, 0.5]     ## jak mocno zginają się kolejne stawy palców na pleckach telefonu
const THUMB: float = 0.4
const LIE := Vector3(0.0175, -0.009, -0.033)     ## środek telefonu względem uchwytu (Pedestrian.grip) prawej dłoni
const CALL: String = "Phone_Conversation"
const PLAIN: Array[Color] = [Color("1c1a1e"), Color("2b3442"), Color("5a1f22"), Color("3a3a3c")]
const CALL_TILT: float = 1.0                     ## przy uchu palce idą prawie wzdłuż telefonu
const TILT: float = 0.3                          ## palce idą po pleckach na ukos [rad]
const SHOT: float = 2.6              ## co ile robi zdjęcie [s]
const SHOT_TIME: float = 0.13

static var _meshes: Dictionary = {}

var ped: Pedestrian
var _arms: Array = []
var _curl: Dictionary = {}           ## kość palca -> jak mocno zgięta
var _own: bool = true                ## influ: telefon w ręce na stałe
var _call_w: float = 0.0             ## 1 = telefon przy uchu
var _still: float = 0.0
var _was := Vector3.INF
var _side: int = 0
var _shot_t: float = 0.0
var _flash: MeshInstance3D
var _dropped: RigidBody3D


static func attach(to: Pedestrian) -> SelfiePhone:
	var p := SelfiePhone.new()
	p.name = "Phone"
	p.ped = to
	p.top_level = true
	var mi := MeshInstance3D.new()
	p._own = to._v.get("phone", false)
	var cases: Array[Color] = CASES if p._own else PLAIN
	mi.mesh = _mesh_for(cases[hash(to.id * 17 + 3) % cases.size()])
	mi.scale = Vector3.ONE * to.size
	mi.visibility_range_end = FADE_END
	p.add_child(mi)
	p._flash = MeshInstance3D.new()
	p._flash.mesh = _flash_mesh()
	p._flash.visible = false
	p._flash.visibility_range_end = FADE_END
	p.add_child(p._flash)
	for side: String in ["Right", "Left"]:
		p._arms.append(Briefcase._arm(to.skeleton, side))
		p._curl.merge(curls(to.skeleton, p._arms[-1]))
	to.add_child(p)
	return p


## Jak mocno zgina się na telefonie każda kość palców ręki `arm` (Briefcase._arm).
static func curls(sk: Skeleton3D, arm: Array) -> Dictionary:
	var out: Dictionary = {}
	for f: Array in arm[3]:
		var bone: String = sk.get_bone_name(f[0])
		out[f[0]] = THUMB if "Thumb" in bone else CURL[clampi(int(bone.right(1)) - 1, 0, 2)]
	return out


## Stoi spokojnie i nikt nie każe jej robić nic innego.
func wants_to_film() -> bool:
	return _own and _still >= STILL


## Po animacji i IK gestów (Pedestrian): palce na telefonie i telefon w dłoni.
func pose(dt: float) -> void:
	visible = ped.state != Pedestrian.DOWN and ped.state != Pedestrian.UP and not ped.is_carrying() and ped.rest_on == null \
			and ped.hold_at[0] == null and ped.hold_at[1] == null          # śpi albo ma w rękach co innego (latarka, kapeć)
	var moved: float = 0.0 if not _was.is_finite() else ped.global_position.distance_to(_was) / maxf(dt, 0.001)
	_was = ped.global_position
	_still = _still + dt if visible and moved < 0.12 else 0.0
	if not visible:
		return
	var sk: Skeleton3D = ped.skeleton
	var calls: bool = ped._clip == CALL
	if calls and _call_w <= 0.0:
		var ear: Vector3 = ped.head_axes().origin
		_side = 0 if ped.grip(0).origin.distance_squared_to(ear) <= ped.grip(1).origin.distance_squared_to(ear) else 1
	_call_w = move_toward(_call_w, 1.0 if calls else 0.0, dt * 3.0)
	if _call_w <= 0.0:
		_side = 0
		if not _own:
			visible = false      # schował do kieszeni
			return
	var c: float = smoothstep(0.0, 1.0, _call_w)
	var lie: Transform3D = lie_in(_side, c, ped.size)
	for f: Array in _arms[_side][3]:
		sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(f[1], _curl[f[0]]))
	if c > 0.0:
		to_ear(sk, _arms[_side], _side, float(Pedestrian.FIGURE[ped.variant][1]), ped.size, c)
	var k: float = smoothstep(0.0, 1.0, ped._gest_w) if ped._gest_last == "film" else 0.0
	if k > 0.0:             # to dłoń ustawia się tak, żeby ekran patrzył w oczy
		var eyes: Vector3 = ped.global_position + Vector3.UP * ped.head_height() * 0.9
		var z: Vector3 = (eyes - ped.grip(_side).origin).normalized()
		var x: Vector3 = Vector3.UP.cross(z).normalized()
		ped.turn_hand(_side, Basis(x, z.cross(x), z) * lie.basis.inverse(), k)
	var held: Transform3D = ped.grip(_side) * lie
	global_transform = held
	_shot_t = _shot_t + dt if k > 0.95 and ped.gesture == "" else 0.0
	var lit: float = fmod(_shot_t, SHOT) - (SHOT - SHOT_TIME)
	_flash.visible = lit > 0.0
	if lit > 0.0:
		_flash.position = Vector3(SIZE.x * 0.24, SIZE.y * 0.45, -SIZE.z) * ped.size
		_flash.scale = Vector3.ONE * ped.size * sin(lit / SHOT_TIME * PI)


## Telefon w dłoni `i` względem uchwytu (Pedestrian.grip): ekran od wnętrza dłoni, góra od strony kciuka, plecki na palcach. `c` = 1 przy uchu.
static func lie_in(i: int, c: float, size: float) -> Transform3D:
	var sg: float = 1.0 if i == 0 else -1.0
	return Transform3D(Basis(Vector3(0, sg, 0), Vector3(0, 0, -1), Vector3(-sg, 0, 0)) * Basis(Vector3.BACK, lerpf(TILT, CALL_TILT, c) * sg),
			Vector3(LIE.x * sg, LIE.y, LIE.z) * size)


## Ręka `i` (kości `arm` z Briefcase._arm) przykłada telefon do ucha (`ear` w bok od kości głowy): góra przy uchu, dół w stronę ust.
static func to_ear(sk: Skeleton3D, arm: Array, i: int, ear: float, size: float, w: float) -> void:
	var sg: float = 1.0 if i == 0 else -1.0
	var lie: Transform3D = lie_in(i, w, size)
	var hd: Transform3D = Pedestrian.head_of(sk)
	var at: Vector3 = hd * (Vector3((ear + SIZE.z * 0.5 + 0.002) * sg, 0.085, -0.012) * size)
	var screen: Vector3 = hd.basis * Vector3(-sg, -0.06, 0.10).normalized()
	var up: Vector3 = hd.basis * Vector3(0, cos(0.4), sin(0.4))
	up = (up - screen * up.dot(screen)).normalized()
	var axes: Basis = Basis(up.cross(screen), up, screen) * lie.basis.inverse()
	var wrist: Vector3 = at - axes * lie.origin - axes * (Pedestrian.GRIP_AT * Vector3(sg, 1, 1)) * size
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var pole: Vector3 = Vector3.DOWN + hd.basis.x * sg * 0.5 - hd.basis.z * 0.3
	Pedestrian.two_bone(sk, arm[0], arm[1], arm[2], to_sk * wrist, (to_sk.basis * pole).normalized(), w)
	Pedestrian.hand_turn(sk, i, axes, w)


# --- Wypadanie z ręki ---------------------------------------------------------------------------------------------

func _exit_tree() -> void:
	take_back()


## Przewrócona (Pedestrian): telefon leci swoją drogą. Tylko na pokaz, u każdego gracza osobno.
func drop(push: Vector3) -> void:
	if not visible:
		return
	take_back()
	visible = false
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
	body.add_child(get_child(0).duplicate())
	ped.get_parent().add_child(body)
	body.global_transform = global_transform.orthonormalized()
	body.linear_velocity = push.limit_length(5.0) * 0.7 + Vector3.UP * 2.2
	body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-9, 9))
	_dropped = body


func take_back() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_dropped = null



## Etui, obiektyw i świecący ekran w jednej siatce (kolory w wierzchołkach), wspólnej dla etui w tym kolorze.
static func _mesh_for(shell: Color) -> ArrayMesh:
	var id: String = shell.to_html()
	if _meshes.has(id):
		return _meshes[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Briefcase._box(st, Vector3.ZERO, SIZE, 0.005, shell)
	Briefcase._box(st, Vector3(SIZE.x * 0.24, SIZE.y * 0.33, -SIZE.z * 0.5), Vector3(0.028, 0.040, 0.006), 0.003, Color("26232a"))
	for y: float in [0.24, 0.42]:
		Briefcase._box(st, Vector3(SIZE.x * 0.24, SIZE.y * y, -SIZE.z * 0.5 - 0.003), Vector3(0.012, 0.012, 0.004), 0.002, Color("7f93a8"))
	var body := StandardMaterial3D.new()
	body.vertex_color_use_as_albedo = true
	body.vertex_color_is_srgb = true
	body.roughness = 0.35
	st.set_material(body)
	var mesh: ArrayMesh = st.commit()
	var lit := SurfaceTool.new()
	lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z: float = SIZE.z * 0.5 + 0.0008
	# Podgląd z kamerki: niebo, futerko, czerwona kropka LIVE i serduszka czatu.
	for q: Array in [[0.0, 0.0, 0.066, 0.140, Color("ffd9e6"), Color("bfe3ff")], [0.0, -0.030, 0.044, 0.062, Color("e8588e"), Color("f0719f")],
			[0.0, 0.020, 0.026, 0.040, Color("e0a077"), Color("f0dcb0")], [-0.020, 0.058, 0.016, 0.009, Color("f0263c"), Color("f0263c")],
			[-0.014, -0.052, 0.030, 0.006, Color.WHITE, Color.WHITE], [-0.018, -0.062, 0.022, 0.006, Color.WHITE, Color.WHITE]]:
		var a := Vector3(q[0] - q[2] * 0.5, q[1] - q[3] * 0.5, z)
		z += 0.0004
		for v: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
			lit.set_normal(Vector3(0, 0, 1))
			lit.set_color(q[4] if v[1] == 0 else q[5])
			lit.add_vertex(a + Vector3(q[2] * v[0], q[3] * v[1], 0))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	lit.set_material(glow)
	mesh = lit.commit(mesh)
	_meshes[id] = mesh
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
