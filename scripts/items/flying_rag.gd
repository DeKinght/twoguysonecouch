class_name FlyingRag
extends Node3D
## Ciuch, który wypadł z szafy w drodze: koszulka, spodnie albo skarpeta. Szybuje, ląduje na jezdni i po chwili znika.
## Tylko do patrzenia - każdy gracz liczy go u siebie.

const COLORS: Array[Color] = [Color("e8543f"), Color("f2b13c"), Color("4f9ed8"), Color("6fbf5f"), Color("e88bb4"), Color("f4ead6"), Color("7d62b8")]
const SHAPES: Array = [
	[[-0.17, -0.26], [0.17, -0.26], [0.17, 0.08], [0.29, 0.0], [0.36, 0.13], [0.16, 0.26], [0.06, 0.26], [0.0, 0.21], [-0.06, 0.26], [-0.16, 0.26], [-0.36, 0.13], [-0.29, 0.0], [-0.17, 0.08]],
	[[-0.17, 0.32], [-0.21, -0.34], [-0.06, -0.34], [0.0, 0.12], [0.06, -0.34], [0.21, -0.34], [0.17, 0.32]],
	[[-0.07, 0.24], [0.07, 0.24], [0.07, -0.05], [0.19, -0.13], [0.17, -0.24], [0.02, -0.24], [-0.07, -0.12]],
]
static var _meshes: Dictionary = {}

var _v: Vector3
var _spin: Vector3
var _left: float = 0.0
var _down: bool = false


func launch(at: Vector3, vel: Vector3, dice: int, life: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var shape: int = rng.randi_range(0, SHAPES.size() - 1)
	for outline: bool in [true, false]:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(shape, outline)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("1c1a20") if outline else COLORS[rng.randi_range(0, COLORS.size() - 1)]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 1.0
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if outline else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	global_position = at
	rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU
	_v = vel
	_spin = Vector3(rng.randf_range(-5, 5), rng.randf_range(-3, 3), rng.randf_range(-5, 5))
	_left = life


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	scale = Vector3.ONE * clampf(_left * 2.0, 0.01, 1.0)
	if _down:
		return
	_v += Vector3.DOWN * 9.8 * delta
	_v -= _v * minf(delta * (0.7 + 0.16 * _v.length()), 0.5)   # szmata hamuje na powietrzu
	var to: Vector3 = global_position + _v * delta
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to + Vector3.DOWN * 0.03, 1))
	if not hit.is_empty() and hit["collider"] is StaticBody3D:
		var n: Vector3 = hit["normal"]
		if n.y > 0.6:
			_down = true
			global_position = hit["position"] + n * 0.025
			var x: Vector3 = n.cross(Vector3(sin(_spin.x), 0.0, cos(_spin.x))).normalized()
			basis = Basis(x, n.cross(x), n)      # leży płasko
			return
		_v = _v.bounce(n) * 0.2
	else:
		global_position = to
	if _spin.length() > 0.01:
		rotate(_spin.normalized(), _spin.length() * delta)


static func _mesh(shape: int, outline: bool) -> ArrayMesh:
	var key: int = shape * 2 + int(outline)
	if _meshes.has(key):
		return _meshes[key]
	var poly := PackedVector2Array()
	for p: Array in SHAPES[shape]:
		poly.append(Vector2(p[0], p[1]))
	if outline:
		poly = Geometry2D.offset_polygon(poly, 0.028, Geometry2D.JOIN_ROUND)[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	# Obrys to trochę większy kształt w środku grubości, kolor leży po obu stronach.
	for z: float in ([0.0] if outline else [0.006, -0.006]):
		for i: int in Geometry2D.triangulate_polygon(poly):
			st.add_vertex(Vector3(poly[i].x, poly[i].y, z))
	_meshes[key] = st.commit()
	return _meshes[key]
