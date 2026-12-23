class_name ThrowArc
extends Node3D
## Kropkowany tor rzutu podczas zamachu (tylko u rzucającego). Zielony = środek rzeczy trafi na pakę busa.

const DOTS: int = 26
const STEP: float = 1.0 / 30.0
const EVERY: int = 2                ## co tyle kroków toru jedna kropka
const EDGE: float = 0.4             ## tyle [m] za krawędź paki (plus pół rzeczy) musi trafić, żeby się nie zsunęło
const COLOR: Color = Color(1.0, 0.85, 0.3)
const HIT: Color = Color(0.35, 1.0, 0.45)

var landing: Vector3                ## gdzie tor trafia w coś twardego (do testów)
var on_target: bool = false

var _dots: MultiMeshInstance3D
var _ring: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(COLOR, 0.85)
	_mat.no_depth_test = true        # duży mebel w rękach zasłaniałby tor
	_mat.render_priority = 10
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = DOTS
	mm.visible_instance_count = 0
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = mm
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	add_child(_dots)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.2
	torus.outer_radius = 0.26
	torus.ring_segments = 6
	torus.rings = 24
	torus.material = _mat
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	visible = false


## Rysuje tor środka rzeczy wyrzuconej z prędkością velocity.
func show_throw(item: Grabbable, velocity: Vector3, skip: Array[RID]) -> void:
	visible = true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var g: Vector3 = Vector3.DOWN * item._gravity()
	var damp: float = item.linear_damp + float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
	var p: Vector3 = item.global_position
	var v: Vector3 = velocity
	var n: int = 0
	var normal := Vector3.UP
	var found: bool = false
	for i in DOTS * EVERY:
		v = (v + g * STEP) * (1.0 - damp * STEP)
		var next: Vector3 = p + v * STEP
		var q := PhysicsRayQueryParameters3D.create(p, next, 1 | 4, skip)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			p = hit["position"]
			normal = hit["normal"]
			found = true
			break
		p = next
		if i % EVERY == EVERY - 1:
			_dots.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, p))
			n += 1
	_dots.multimesh.visible_instance_count = n
	landing = p
	_ring.visible = found
	if found:
		var side: Vector3 = normal.cross(Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.FORWARD).normalized()
		_ring.global_transform = Transform3D(Basis(side, normal, side.cross(normal)), p + normal * 0.03)
	var back: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized() * (EDGE + 0.5 * maxf(item.size.x, item.size.z))
	on_target = false
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		on_target = on_target or (found and (node as Van).is_in_cargo(p + normal * 0.1) and (node as Van).is_in_cargo(p + normal * 0.1 - back))
	_mat.albedo_color = Color(HIT if on_target else COLOR, 0.85)
