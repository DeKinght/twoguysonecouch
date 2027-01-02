class_name HeadWear
extends BoneAttachment3D
## Coś na głowie postaci jako osobna siatka na kości głowy: Fedora mafioza, okulary dziadka (Specs), czapka i pilotki gliniarza (CopCap, Aviators).
##
## Zakłada to PedLook.dress. Przewróconemu (Pedestrian) spada z głowy (drop) i zostaje na ziemi, a po wstaniu wskakuje
## z powrotem (take_back). Tylko na pokaz, u każdego gracza liczone z jego kopii pieszego.

const HEAD: String = "mixamorig_Head"
const BACK_TIME: float = 0.45         ## tyle leci z ziemi na głowę [s]
const NEAR: float = 2.5               ## leży dalej - po prostu znów to ma [m]

var _mesh: MeshInstance3D
var _unit: float = 1.0                ## przelicznik jednostek szkieletu
var _worn := Transform3D.IDENTITY     ## miejsce siatki względem kości
var _dropped: RigidBody3D
var _from := Transform3D.IDENTITY
var _back: float = -1.0


## Godot sam włącza _process przy wejściu do sceny (set_process sprzed _ready nic nie daje) - bez tego świeżo założona
## rzecz przez pierwszą sekundę leciała na głowę ze środka mapy.
func _ready() -> void:
	set_process(_back >= 0.0)


static func of(model: Node3D) -> HeadWear:
	for n: Node in model.find_children("*", "BoneAttachment3D", true, false):
		if n is HeadWear:
			return n
	return null


## Wszystko, co ma na głowie (gliniarz: czapkę i okulary).
static func all(model: Node3D) -> Array[HeadWear]:
	var out: Array[HeadWear] = []
	for n: Node in model.find_children("*", "BoneAttachment3D", true, false):
		if n is HeadWear:
			out.append(n)
	return out


## Miejsce drzemki (śpi na plecach) - każda rzecz po swojemu.
func nap() -> void:
	pass


## Kształty do leżenia na ziemi: [[Shape3D, przesunięcie], ...] w metrach modelu.
func _shapes() -> Array:
	return []


## `rest` - wysokość kości głowy w modelu [m], `at` i `pitch` - miejsce siatki w układzie modelu.
func _put_on(model: Node3D, rest: float, at: Vector3, pitch: float, far: float) -> void:
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	bone_name = HEAD
	_mesh = MeshInstance3D.new()
	_mesh.visibility_range_end = far
	add_child(_mesh)
	sk.add_child(self)
	_unit = sk.get_bone_global_rest(sk.find_bone(HEAD)).origin.y / rest
	_place(at, pitch)
	set_process(false)


func _place(at: Vector3, pitch: float) -> void:
	var sk := get_parent() as Skeleton3D
	var rest: Transform3D = sk.get_bone_global_rest(sk.find_bone(HEAD))
	_worn = rest.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch)).scaled(Vector3.ONE * _unit), at * _unit)
	_mesh.transform = _worn


func _exit_tree() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_dropped = null


## Przewrócony (Pedestrian): rzecz leci osobno, wirując jak talerz. `to` - gdzie ją wrzucić w drzewie.
func drop(push: Vector3, to: Node) -> void:
	if not _mesh.visible:
		return
	set_process(false)
	_back = -1.0
	_mesh.transform = _worn
	var t: Transform3D = _mesh.global_transform
	var k: float = t.basis.get_scale().x
	_mesh.visible = false
	var body := RigidBody3D.new()
	body.name = "%sDrop" % name
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.3
	body.linear_damp = 0.5
	body.angular_damp = 0.9
	for part: Array in _shapes():
		var cs := CollisionShape3D.new()
		var shape: Shape3D = part[0]
		if shape is CylinderShape3D:
			shape.radius *= k
			shape.height *= k
		elif shape is BoxShape3D:
			shape.size *= k
		cs.shape = shape
		cs.position = part[1] * k
		body.add_child(cs)
	var copy := MeshInstance3D.new()
	copy.mesh = _mesh.mesh
	copy.scale = Vector3.ONE * k
	copy.visibility_range_end = 80.0
	body.add_child(copy)
	to.add_child(body)
	body.global_transform = t.orthonormalized()
	body.linear_velocity = push.limit_length(5.0) * 0.55 + Vector3.UP * 2.4
	body.angular_velocity = Vector3(randf_range(-2.5, 2.5), randf_range(5.0, 9.0) * (1.0 if randf() < 0.5 else -1.0), randf_range(-2.5, 2.5))
	_dropped = body


## Wstał: rzecz wraca łukiem z ziemi na głowę (leży daleko - po prostu znów ją ma).
func take_back() -> void:
	if is_instance_valid(_dropped):
		if not _mesh.visible and _dropped.global_position.distance_to(global_position) < NEAR:
			_from = _dropped.global_transform.orthonormalized()
			_back = 0.0
			set_process(true)
		_dropped.queue_free()
	_dropped = null
	_mesh.visible = true
	if _back >= 0.0:
		_process(0.0)
	else:
		_mesh.transform = _worn


func _process(dt: float) -> void:
	_back += dt / BACK_TIME
	if _back >= 1.0:
		_back = -1.0
		_mesh.transform = _worn
		set_process(false)
		return
	var target: Transform3D = global_transform * _worn
	var k: float = smoothstep(0.0, 1.0, _back)
	var b := Basis(_from.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(), k))
	_mesh.global_transform = Transform3D(b.scaled(Vector3.ONE * target.basis.get_scale().x),
			_from.origin.lerp(target.origin, k) + Vector3.UP * sin(PI * k) * 0.22)
