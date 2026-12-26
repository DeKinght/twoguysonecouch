class_name Fedora
extends BoneAttachment3D
## Fedora mafioza (Pedestrian, "hat" w VARIANTS): filcowy kapelusz z wstążką, osobna siatka na kości głowy.
##
## Zakłada i farbuje ją PedLook.dress - razem z ubraniem, więc mają ją też zdjęcia klientów, posągi i śpiący w kapsułach.
## Kolory: strefa HAT to filc (do pary ze spodniami), EXTRA1 to wstążka (do pary z krawatem i szelkami).
## Przewróconemu spada z głowy (drop) i zostaje na ziemi, a po wstaniu wskakuje z powrotem (take_back). Tylko na pokaz,
## u każdego gracza liczona z jego kopii pieszego.
##
## Siatka: środek układu = środek otworu na głowę, góra +Y, przód +Z (jak model).

## Miejsce na głowie w układzie modelu [m]: tuż nad brwiami, z tyłu niżej (TILT).
const AT := Vector3(0.0, 1.447, -0.035)
const TILT: float = 9.0
## Śpiący ma ją na twarzy.
const FACE_AT := Vector3(0.0, 1.35, 0.15)
const HEAD: String = "mixamorig_Head"
const HEAD_REST: float = 1.102        ## wysokość kości głowy w modelu [m] (przelicznik jednostek szkieletu)
const CROWN := Vector3(0.236, 0.256, 0.246)   ## główka: pół szerokości, wysokość, pół długości
const BRIM: float = 0.105             ## szerokość ronda
const THICK: float = 0.012
const SIDES: int = 48
const BACK_TIME: float = 0.45         ## tyle leci z ziemi na głowę [s]
const NEAR: float = 2.5               ## leży dalej - po prostu znów ją ma [m]

static var _meshes: Dictionary = {}

var _mesh: MeshInstance3D
var _worn := Transform3D.IDENTITY     ## miejsce siatki względem kości
var _dropped: RigidBody3D
var _from := Transform3D.IDENTITY
var _back: float = -1.0


## Zakłada kapelusz na model (albo przefarbowuje ten, który już ma).
static func wear(model: Node3D, felt: Color, band: Color) -> Fedora:
	var f: Fedora = of(model)
	if f == null:
		var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		f = Fedora.new()
		f.name = "Fedora"
		f.bone_name = HEAD
		f._mesh = MeshInstance3D.new()
		f._mesh.visibility_range_end = 150.0
		f.add_child(f._mesh)
		sk.add_child(f)
		f._place(sk, AT, -TILT)
		f.set_process(false)
	f._mesh.mesh = _mesh_for(felt, band)
	return f


static func of(model: Node3D) -> Fedora:
	var all: Array[Node] = model.find_children("Fedora", "BoneAttachment3D", true, false)
	return all[0] as Fedora if not all.is_empty() else null


## Zsunięta na twarz (śpi na plecach).
func over_face() -> void:
	_place(get_parent() as Skeleton3D, FACE_AT, 78.0)


func _place(sk: Skeleton3D, at: Vector3, pitch: float) -> void:
	var rest: Transform3D = sk.get_bone_global_rest(sk.find_bone(HEAD))
	var unit: float = rest.origin.y / HEAD_REST
	_worn = rest.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch)).scaled(Vector3.ONE * unit), at * unit)
	_mesh.transform = _worn


func _exit_tree() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_dropped = null


# --- Spadanie z głowy ---------------------------------------------------------------------------------------------

## Przewrócony (Pedestrian): kapelusz leci osobno, wirując jak talerz. `to` - gdzie go wrzucić w drzewie.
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
	body.name = "FedoraDrop"
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.3
	body.linear_damp = 0.5
	body.angular_damp = 0.9
	# Płaskie rondo i niższa od niego główka: leży równo, na rondzie albo do góry dnem.
	for part: Array in [[CROWN.x + BRIM - 0.01, 0.03, 0.0], [CROWN.x * 0.8, CROWN.y, CROWN.y * 0.5]]:
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = float(part[0]) * k
		shape.height = float(part[1]) * k
		cs.shape = shape
		cs.position.y = float(part[2]) * k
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


## Wstał: kapelusz wraca łukiem z ziemi na głowę (leży daleko - po prostu znów go ma).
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


# --- Budowa -------------------------------------------------------------------------------------------------------

## Jedna siatka z kolorami w wierzchołkach (jedno rysowanie), wspólna dla kapeluszy w tych kolorach.
static func _mesh_for(felt: Color, band: Color) -> ArrayMesh:
	var id: String = felt.to_html() + band.to_html()
	if _meshes.has(id):
		return _meshes[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Główka od ronda w górę, przez zaokrągloną krawędź, po wgniecionym wierzchu do środka.
	var rings: Array = []
	for h: float in [0.0, 0.2, 0.4, 0.58, 0.74, 0.86]:
		rings.append(_ring(func(a: float) -> Vector3: return _crown(a, 1.0, h)))
	for r: float in [0.97, 0.9, 0.78, 0.6, 0.4, 0.2, 0.0]:
		rings.append(_ring(func(a: float) -> Vector3: return _crown(a, r, 1.0)))
	_skin(st, rings, felt)
	# Rondo: wierzch, miękka krawędź, spód (do wnętrza główki).
	rings = []
	for k: Array in [[-0.04, 0.5], [0.25, 0.5], [0.55, 0.5], [0.85, 0.5], [0.97, 0.42], [1.0, 0.0], [0.97, -0.42], [0.85, -0.5], [0.45, -0.5], [-0.12, -0.5]]:
		rings.append(_ring(func(a: float) -> Vector3: return _brim(a, k[0]) + Vector3.UP * THICK * float(k[1])))
	_skin(st, rings, felt.darkened(0.06))
	# Wstążka: opaska dookoła i płaska kokardka z lewej strony.
	rings = []
	for k: Array in [[0.02, 0.0], [0.03, 0.006], [0.15, 0.0065], [0.285, 0.006], [0.295, 0.0]]:
		rings.append(_ring(func(a: float) -> Vector3:
			var p: Vector3 = _crown(a, 1.0, k[0])
			return p + Vector3(p.x, 0, p.z).normalized() * float(k[1])))
	_skin(st, rings, band)
	_bow(st, band)
	st.index()
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.92
	m.metallic_specular = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED     # leżąca do góry dnem ma wnętrze
	mesh.surface_set_material(0, m)
	_meshes[id] = mesh
	return mesh


## Punkt główki: `a` - kąt (0 = przód), `r` - od środka wierzchu (0) do krawędzi (1), `h` - wysokość ścianki 0..1.
static func _crown(a: float, r: float, h: float) -> Vector3:
	var s: float = sin(a)
	var c: float = cos(a)
	var narrow: float = lerpf(1.0, 0.8, smoothstep(0.15, 1.0, h))
	# Z przodu główka jest węższa (łezka) i uszczypnięta palcami po obu stronach.
	var x: float = s * CROWN.x * narrow * (1.0 - 0.14 * maxf(c, 0.0) * h)
	var z: float = c * CROWN.z * narrow
	var pinch: float = 0.0
	for side: float in [-1.0, 1.0]:
		var d: float = wrapf(a - side * 0.66, -PI, PI) / 0.33
		pinch += exp(-d * d)
	var up: float = smoothstep(0.35, 0.9, h)
	x *= 1.0 - 0.17 * pinch * up
	z *= 1.0 - 0.07 * pinch * up
	var y: float = CROWN.y * h
	if h >= 1.0:
		x *= r
		z *= r
		var round_: float = 0.022 * (1.0 - pow(r, 6.0))          # wypukły wierzch
		var crease: float = 0.038 * exp(-pow(x / 0.062, 2.0)) * smoothstep(1.0, 0.45, absf(z + 0.01) / (CROWN.z * 0.8))
		y += round_ - crease - 0.02 * smoothstep(0.02, -0.2, z)   # przedziałek i tył trochę niżej
	return Vector3(x, y, z)


## Punkt ronda: `k` - od główki (0) do krawędzi (1). Przód opada, boki i tył lekko wywinięte.
static func _brim(a: float, k: float) -> Vector3:
	var s: float = sin(a)
	var c: float = cos(a)
	var out: float = BRIM * k
	var curl: float = lerpf(-0.022, 0.03, smoothstep(0.9, -0.1, c)) * k * k
	return Vector3(s * (CROWN.x + out), curl, c * (CROWN.z + out * 1.05))


static func _ring(f: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in SIDES:
		out.append(f.call(TAU * i / SIDES))
	return out


## Skóra między kolejnymi obręczami.
static func _skin(st: SurfaceTool, rings: Array, color: Color) -> void:
	var normals: Array = []
	for r in rings.size():
		var line := PackedVector3Array()
		for i in SIDES:
			var up: Vector3 = rings[mini(r + 1, rings.size() - 1)][i] - rings[maxi(r - 1, 0)][i]
			var along: Vector3 = rings[r][(i + 1) % SIDES] - rings[r][(i + SIDES - 1) % SIDES]
			line.append(up.cross(along).normalized() if along.length() > 0.0001 else Vector3.DOWN)
		normals.append(line)
	st.set_color(color)
	for r in rings.size() - 1:
		for i in SIDES:
			var j: int = (i + 1) % SIDES
			for v: Array in [[r, i], [r + 1, i], [r + 1, j], [r, i], [r + 1, j], [r, j]]:
				st.set_normal(-normals[v[0]][v[1]])
				st.add_vertex(rings[v[0]][v[1]])


static func _bow(st: SurfaceTool, band: Color) -> void:
	var a: float = PI * 0.5
	var at: Vector3 = _crown(a, 1.0, 0.155) + Vector3(0.008, 0, 0)
	for z: float in [-0.036, 0.036]:
		Briefcase._box(st, at + Vector3(0.0, 0.0, z), Vector3(0.016, 0.052, 0.062), 0.007, band.darkened(0.04))
	Briefcase._box(st, at + Vector3(0.003, 0, 0), Vector3(0.02, 0.058, 0.02), 0.007, band.darkened(0.1))
