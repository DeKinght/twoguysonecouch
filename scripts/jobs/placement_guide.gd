class_name PlacementGuide
extends Node3D
## Miejsce na mebel w nowym domu: przerywany kontur bryły mebla (błękitny), który robi się
## zielony, gdy stoi na nim właściwy mebel (z tolerancją - może trochę wystawać).
##
## Węzeł stoi w środku bryły mebla (tak jak środek Grabbable), obrócony jak mebel ma stać.
## Pasuje każdy przedmiot z tym samym modelem (np. dowolny z dwóch kartonów), ale jeden
## przedmiot zajmuje tylko jedno miejsce - przydział robi TargetHouse.update_guides().
## Wszystko liczy się lokalnie u każdego gracza z replikowanych pozycji przedmiotów.

const COLOR_EMPTY := Color(0.35, 0.8, 1.0, 0.95)
const COLOR_DONE := Color(0.35, 1.0, 0.45, 0.95)
const DASH: float = 0.16
const GAP: float = 0.1
const LINE: float = 0.025
## Tolerancja: przesunięcie w poziomie (+ część rozmiaru mebla), w pionie i obrót.
const TOLERANCE: float = 0.3
const TOLERANCE_SIZE: float = 0.1
const TOLERANCE_Y: float = 0.4
const TOLERANCE_YAW: float = deg_to_rad(25.0)
## Modele symetryczne - obojętne, którym bokiem stoją (co 90°).
const SYMMETRIC: Array[String] = ["cardboardBoxClosed", "tableRound", "tableCoffee"]

var model_name: String = ""
var model_path: String = ""
var size: Vector3 = Vector3.ONE
var placed_item: Grabbable = null
## Wartość mebla z katalogu (do wypłaty za postawienie na miejscu).
var value: float = 0.0

var _mat: StandardMaterial3D
var _fill_mat: StandardMaterial3D


func setup(p_model_name: String, p_model_path: String, p_size: Vector3) -> void:
	model_name = p_model_name
	model_path = p_model_path
	size = p_size
	_build()


func _build() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = COLOR_EMPTY
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for y: float in [-h.y, h.y]:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(Vector3(c.x * h.x, y, c.y * h.z))
	var edges: Array = [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4],
			[0, 4], [1, 5], [2, 6], [3, 7]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in edges:
		_dashed(st, corners[e[0]], corners[e[1]])
	var mesh: ArrayMesh = st.commit()
	var lines := MeshInstance3D.new()
	lines.name = "Outline"
	lines.mesh = mesh
	lines.material_override = _mat
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	# Delikatne wypełnienie podłogi pod meblem - widać, gdzie ma stać, nawet z daleka.
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fill_mat.albedo_color = Color(COLOR_EMPTY, 0.16)
	var fill := MeshInstance3D.new()
	fill.name = "Floor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z)
	fill.mesh = plane
	fill.material_override = _fill_mat
	fill.position.y = -h.y + 0.012
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fill)


## Krawędź z kresek: cienkie prostopadłościany co DASH + GAP.
func _dashed(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var length: float = a.distance_to(b)
	var dir: Vector3 = (b - a) / maxf(length, 0.001)
	var t: float = 0.0
	while t < length:
		var t1: float = minf(t + DASH, length)
		_bar(st, a + dir * t, a + dir * t1)
		t = t1 + GAP


func _bar(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var dir: Vector3 = (b - a).normalized()
	var u: Vector3 = Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	var s1: Vector3 = dir.cross(u).normalized() * LINE * 0.5
	var s2: Vector3 = dir.cross(s1).normalized() * LINE * 0.5
	var quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
		for p: Vector3 in [p0, p1, p2, p0, p2, p3]:
			st.add_vertex(p)
	var c: Array[Vector3] = [s1 + s2, s1 - s2, -s1 - s2, -s1 + s2]
	for i in 4:
		var j: int = (i + 1) % 4
		quad.call(a + c[i], b + c[i], b + c[j], a + c[j])
		quad.call(a + c[j], b + c[j], b + c[i], a + c[i])  # druga strona (widać z każdej)


## Czy przedmiot stoi na tym miejscu (pozycja, wysokość, obrót, w pionie, nikt nie trzyma).
func fits(item: Grabbable) -> bool:
	if item == null or not is_instance_valid(item) or item.holder_count > 0:
		return false
	if item.model == null or item.model.resource_path != model_path:
		return false
	var rel: Vector3 = item.global_position - global_position
	var tol: float = TOLERANCE + TOLERANCE_SIZE * maxf(size.x, size.z)
	if Vector2(rel.x, rel.z).length() > tol or absf(rel.y) > TOLERANCE_Y:
		return false
	if item.global_basis.y.normalized().y < 0.85:
		return false  # przewrócony
	var want: Vector3 = global_basis.z
	var have: Vector3 = item.global_basis.z
	var diff: float = absf(angle_difference(atan2(want.x, want.z), atan2(have.x, have.z)))
	if model_name in SYMMETRIC:
		diff = fmod(diff, PI * 0.5)
		diff = minf(diff, PI * 0.5 - diff)
	return diff <= TOLERANCE_YAW


func set_placed(item: Grabbable) -> void:
	placed_item = item
	var col: Color = COLOR_DONE if item != null else COLOR_EMPTY
	_mat.albedo_color = col
	_fill_mat.albedo_color = Color(col, 0.16 if item == null else 0.22)
