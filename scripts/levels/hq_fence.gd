class_name HQFence
extends StaticBody3D
## Ceglany murek wokół działki Siedziby (tuż przy chodnikach) z przerwą na wjazd od strony ulicy
## przy bramie garażu: ściana z cegieł, słupki co kilka metrów, betonowa czapa.
## Stawia go hq_level.gd, więc stoi zawsze - także przed zleceniem, gdy miasta jeszcze nie ma.

const WALL_H: float = 1.3
const WALL_T: float = 0.28
const PILLAR: float = 0.44
const PILLAR_STEP: float = 3.6
const CAP: Color = Color(0.72, 0.71, 0.68)
## Przerwa na wjazd (z od, do) - środki wyższych słupków.
const GATE: Vector2 = Vector2(WorldGenerator.DRIVEWAY_Z.x - 0.6, WorldGenerator.DRIVEWAY_Z.y + 0.6)

var _bricks: StandardMaterial3D
var _cap: StandardMaterial3D


## Oś murku: słupki stoją równo z krawędzią chodnika.
static func axis_rect() -> Rect2:
	return WorldGenerator.HQ_RECT.grow(-PILLAR * 0.5)


func _init() -> void:
	name = "HQWall"
	collision_layer = 1
	collision_mask = 0


func _ready() -> void:
	_bricks = StandardMaterial3D.new()
	_bricks.roughness = 0.95
	var tex: Texture2D = UITheme.load_texture("res://assets/textures/hq_wall.png")
	if tex != null:
		_bricks.albedo_texture = tex
		_bricks.uv1_triplanar = true
		_bricks.uv1_world_triplanar = true
		_bricks.uv1_scale = Vector3.ONE  # obrazek = 4 cegły x 10 warstw = 1 m
	else:
		_bricks.albedo_color = Color(0.72, 0.38, 0.28)
	_cap = StandardMaterial3D.new()
	_cap.albedo_color = CAP
	_cap.roughness = 0.9
	var r: Rect2 = axis_rect()
	var a := Vector3(r.position.x, 0, r.position.y)
	var b := Vector3(r.end.x, 0, r.position.y)
	var c := Vector3(r.end.x, 0, r.end.y)
	var d := Vector3(r.position.x, 0, r.end.y)
	for seg: Array in [[a, b], [b, c], [c, d], [d, Vector3(a.x, 0, GATE.y)], [Vector3(a.x, 0, GATE.x), a]]:
		_wall(seg[0], seg[1])
	# Wyższe słupki przy wjeździe.
	for z: float in [GATE.x, GATE.y]:
		_block(Vector3(a.x, 0.9, z), Vector3(PILLAR + 0.12, 1.8, PILLAR + 0.12), _bricks, true)
		_block(Vector3(a.x, 1.84, z), Vector3(PILLAR + 0.22, 0.08, PILLAR + 0.22), _cap, false)


## Odcinek murku od a do b (wzdłuż osi X albo Z): ściana, słupki na końcach i co PILLAR_STEP, czapa.
func _wall(a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var mid: Vector3 = (a + b) * 0.5
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var size := Vector3(length, WALL_H, WALL_T) if along_x else Vector3(WALL_T, WALL_H, length)
	_block(mid + Vector3(0, WALL_H * 0.5, 0), size, _bricks, true)
	var cap := Vector3(size.x + (0.0 if along_x else 0.08), 0.06, size.z + (0.08 if along_x else 0.0))
	_block(mid + Vector3(0, WALL_H + 0.03, 0), cap, _cap, false)
	var count: int = maxi(1, roundi(length / PILLAR_STEP))
	for k in count + 1:
		var p: Vector3 = a.lerp(b, float(k) / count)
		var ph: float = WALL_H + 0.2
		_block(p + Vector3(0, ph * 0.5, 0), Vector3(PILLAR, ph, PILLAR), _bricks, false)
		_block(p + Vector3(0, ph + 0.04, 0), Vector3(PILLAR + 0.08, 0.08, PILLAR + 0.08), _cap, false)


func _block(center: Vector3, size: Vector3, material: Material, solid: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = center
	add_child(mi)
	if solid:
		var box := BoxShape3D.new()
		box.size = size
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = center
		add_child(shape)
