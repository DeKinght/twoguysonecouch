class_name CarrierBag
extends Briefcase
## Reklamówka żula ("bag" w Pedestrian.VARIANTS): wisi w ręce jak teczka, ale się buja, stoi obok, gdy gada rękami, i też można nią
## przyłożyć. Przewrócony gubi ją, a puszki rozjeżdżają się po chodniku.
##
## Początek układu = dłoń na uszach, torba w dół (-Y), szerokim bokiem przód-tył (Z).

const BAG := Vector3(0.17, 0.205, 0.25)
const EARS: float = 0.09                 ## [m] od dłoni do otworu
## [torba, pasek]
const PAINTS: Array = [["e9e7e1", "2f5fa8"], ["e8c23c", "b8302a"], ["3f7a4c", "e9e7e1"], ["3a63a0", "e9e7e1"], ["e9e7e1", "b8302a"]]
const CANS: Array[Color] = [Color("c9a227"), Color("2f7a45"), Color("b3322c"), Color("dcdcd8"), Color("2d4f8c")]
const METAL := Color("b9bcc0")
const SPILL: int = 4

var _cans: Array[RigidBody3D] = []
var _sw := Vector2.ZERO                  ## wychylenie [przód-tył, na boki] i jego prędkość
var _sw_v := Vector2.ZERO
var _last := Vector3.INF
var _vel := Vector3.ZERO


static func attach(to: Pedestrian) -> CarrierBag:
	var c := CarrierBag.new()
	c.box = BAG
	c.grip = EARS
	c._hang(to, _bag_mesh(hash(to.id * 17 + 3) % PAINTS.size()))
	return c


func _exit_tree() -> void:
	super()
	_clear_cans()


## Wahadło: zostaje w tyle, gdy ręka rusza, i dobuja się po zatrzymaniu.
func _dangle(t: Transform3D, dt: float) -> Transform3D:
	if _last == Vector3.INF or _last.distance_to(t.origin) > 1.0 or dt <= 0.0:
		_last = t.origin
		_vel = Vector3.ZERO
		return t
	var v: Vector3 = (t.origin - _last) / dt
	_last = t.origin
	var acc: Vector3 = t.basis.inverse() * ((v - _vel) / dt).limit_length(14.0)
	_vel = v
	var step: float = minf(dt, 0.04)
	_sw_v += (Vector2(-acc.z, acc.x) * 1.3 - _sw * 46.0 - _sw_v * 3.2) * step
	_sw = (_sw + _sw_v * step).limit_length(0.5)
	return t * Transform3D(Basis(Vector3(1, 0, 0), -_sw.x) * Basis(Vector3(0, 0, 1), -_sw.y), Vector3.ZERO)


func _spill(body: RigidBody3D, mid: Vector3, push: Vector3) -> void:
	_clear_cans()
	for i in SPILL:
		var can := RigidBody3D.new()
		can.name = "Can%d" % i
		can.collision_layer = 0
		can.collision_mask = 1
		can.mass = 0.1
		can.angular_damp = 1.2
		can.linear_damp = 0.25
		var cs := CollisionShape3D.new()
		var what: Array = _loose()
		cs.shape = what[1]
		can.add_child(cs)
		can.add_child(Briefcase._visual(what[0], ped.size))
		ped.get_parent().add_child(can)
		can.global_transform = body.global_transform * Transform3D(Basis(Vector3(1, 0, 0), randf_range(1.0, 2.0)), mid + Vector3(0, 0.05 * i, 0.04 * (i - 1.5)))
		can.linear_velocity = push.limit_length(4.0) * randf_range(0.3, 0.7) + Vector3(randf_range(-0.8, 0.8), randf_range(1.0, 1.9), randf_range(-0.8, 0.8))
		can.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
		_cans.append(can)


## Co się z niej wysypuje: [model, kolizja]. Z reklamówki puszki, z siatki owoce (ShoppingNet).
func _loose() -> Array:
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.028 * ped.size
	cyl.height = 0.095 * ped.size
	return [_can_mesh(randi() % CANS.size()), cyl]


## Wstał i wszystko pozbierał - to jego majątek.
func take_back() -> void:
	super()
	_clear_cans()


func _clear_cans() -> void:
	for c: RigidBody3D in _cans:
		if is_instance_valid(c):
			c.queue_free()
	_cans.clear()


# --- Budowa -------------------------------------------------------------------------------------------------------

static func _bag_mesh(paint: int) -> ArrayMesh:
	var id: String = "bag%d" % paint
	if _meshes.has(id):
		return _meshes[id]
	var main := Color(PAINTS[paint][0])
	var band := Color(PAINTS[paint][1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Worek: pierścienie od otworu do dna [ile w dół 0..1, pół grubości, pół szerokości].
	var rows: Array = [[0.0, 0.052, 0.098], [0.1, 0.064, 0.109], [0.26, 0.075, 0.118], [0.42, 0.081, 0.123], [0.58, 0.084, 0.125], [0.74, 0.085, 0.125],
			[0.89, 0.083, 0.122], [0.975, 0.074, 0.113], [1.0, 0.055, 0.094]]
	for r in rows.size() - 1:
		var color: Color = band if r == 3 or r == 4 else main
		for k in 24:
			var q: Array[Vector3] = []
			for c: Vector2i in [Vector2i(r, k), Vector2i(r + 1, k), Vector2i(r + 1, k + 1), Vector2i(r, k + 1)]:
				q.append(_wall(rows[c.x], c.y))
			_quad(st, q[0], q[1], q[2], q[3], color)
	for k in 24:
		_tri(st, Vector3(0, -EARS - BAG.y, 0), _wall(rows[-1], k + 1), _wall(rows[-1], k), main)
	# Ciemne wnętrze: widać je między puszkami.
	for k in 24:
		_tri(st, Vector3(0, -EARS - 0.03, 0), _wall([0.05, 0.057, 0.103], k), _wall([0.05, 0.057, 0.103], k + 1), main.darkened(0.6))
	# Uszy: dwie taśmy z przodu i z tyłu, zebrane w dłoni.
	for s: float in [-1.0, 1.0]:
		var path: Array[Vector3] = [Vector3(0.049 * s, -EARS - 0.006, -0.064), Vector3(0.036 * s, -EARS * 0.62, -0.056), Vector3(0.017 * s, -EARS * 0.2, -0.042),
				Vector3(0.006 * s, 0.012, -0.026), Vector3(0.006 * s, 0.015, 0.0), Vector3(0.006 * s, 0.012, 0.026), Vector3(0.017 * s, -EARS * 0.2, 0.042),
				Vector3(0.036 * s, -EARS * 0.62, 0.056), Vector3(0.049 * s, -EARS - 0.006, 0.064)]
		for i in path.size() - 1:
			var half := func(at: int) -> Vector3:
				var along: Vector3 = (path[mini(at + 1, path.size() - 1)] - path[maxi(at - 1, 0)]).normalized()
				return along.cross(Vector3(1, 0, 0)).normalized() * lerpf(0.017, 0.007, 1.0 - absf(at - 4.0) / 4.0)
			_quad(st, path[i] - half.call(i), path[i + 1] - half.call(i + 1), path[i + 1] + half.call(i + 1), path[i] + half.call(i), main.darkened(0.06))
	# Majątek: dwie puszki i butelka wystają z otworu.
	_lathe(st, Vector3(0.018, -EARS - 0.05, -0.05), Vector3(0.12, 1, -0.22), _can_rows(CANS[(paint + 1) % CANS.size()]))
	_lathe(st, Vector3(-0.02, -EARS - 0.056, 0.004), Vector3(-0.16, 1, 0.05), _can_rows(CANS[(paint + 3) % CANS.size()]))
	var glass := Color("3f6b3a")
	_lathe(st, Vector3(0.006, -EARS - 0.1, 0.058), Vector3(0.05, 1, 0.24), [[0.0, 0.026, glass], [0.075, 0.026, glass], [0.105, 0.013, glass], [0.15, 0.0105, glass],
			[0.151, 0.0125, Color("c9a24a")], [0.165, 0.0125, Color("c9a24a")], [0.166, 0.0, Color("c9a24a")]])
	st.generate_normals()
	st.index()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _plastic())
	_meshes[id] = mesh
	return mesh


## Punkt ścianki worka: owal z zagnieceniami i wypchnięty tu i tam przez puszki.
static func _wall(row: Array, k: int) -> Vector3:
	var a: float = TAU * (k % 24) / 24.0
	var v: float = row[0]
	var fold: float = 1.0 + (0.05 * sin(a * 5.0 + v * 7.0) + 0.045 * sin(a * 9.0 - v * 5.0)) * (1.0 - 0.45 * v)
	var c: float = cos(a)
	var s: float = sin(a)
	return Vector3(signf(c) * pow(absf(c), 0.62) * float(row[1]) * fold, -EARS - v * BAG.y + 0.009 * sin(a * 3.0) * (1.0 - v),
			signf(s) * pow(absf(s), 0.62) * float(row[2]) * fold)


static func _can_mesh(color: int) -> ArrayMesh:
	var id: String = "can%d" % color
	if not _meshes.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lathe(st, Vector3(0, -0.0475, 0), Vector3.UP, _can_rows(CANS[color]))
		st.generate_normals()
		st.index()
		var mesh: ArrayMesh = st.commit()
		mesh.surface_set_material(0, _plastic())
		_meshes[id] = mesh
	return _meshes[id]


static func _can_rows(body: Color) -> Array:
	return [[0.0, 0.0, METAL], [0.002, 0.021, METAL], [0.009, 0.028, body], [0.045, 0.028, body.lightened(0.25)], [0.056, 0.028, body], [0.082, 0.028, METAL],
			[0.093, 0.022, METAL], [0.095, 0.022, METAL], [0.0905, 0.018, METAL.darkened(0.25)], [0.0905, 0.0, METAL.darkened(0.25)]]


## Bryła obrotowa: rows = [wysokość, promień, kolor pasa zaczynającego się w tym miejscu].
static func _lathe(st: SurfaceTool, at: Vector3, up: Vector3, rows: Array) -> void:
	var y: Vector3 = up.normalized()
	var x: Vector3 = y.cross(Vector3(0, 0, 1)).normalized()
	var b := Basis(x, y, x.cross(y))
	for r in rows.size() - 1:
		st.set_smooth_group(r + 1)       # ostre krawędzie między pasami
		for k in 12:
			var q: Array[Vector3] = []
			for c: Vector2i in [Vector2i(r, k), Vector2i(r + 1, k), Vector2i(r + 1, k + 1), Vector2i(r, k + 1)]:
				var a: float = TAU * c.y / 12.0
				q.append(at + b * Vector3(cos(a) * float(rows[c.x][1]), float(rows[c.x][0]), sin(a) * float(rows[c.x][1])))
			_quad(st, q[1], q[0], q[3], q[2], rows[r][2])


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(st, a, b, c, color)
	_tri(st, a, c, d, color)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	for p: Vector3 in [a, b, c]:
		st.add_vertex(p)


static func _plastic() -> StandardMaterial3D:
	if not _meshes.has("plastic"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.42
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_meshes["plastic"] = m
	return _meshes["plastic"]
