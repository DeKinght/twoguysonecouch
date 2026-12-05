@tool
class_name StairsFlight
extends StaticBody3D
## Bieg schodów: stopnie (wygląd) + gładka rampa (kolizja) - po rampie łatwo wejść z meblem.
##
## Węzeł stoi na dole biegu, w środku szerokości, przy pierwszym stopniu. Schody idą w stronę
## +Z i w górę o `rise` na długości `run`. Obróć węzeł, żeby szły w inną stronę.
## Wygodnie: rise = wysokość piętra, run >= 1,4 x rise (nachylenie do ~35°).
## Stopnie i kształt kolizji buduje skrypt (w edytorze też), nie zapisują się w scenie.

@export var width: float = 1.4:
	set(v):
		width = v
		_rebuild()
@export var rise: float = 3.0:
	set(v):
		rise = v
		_rebuild()
@export var run: float = 4.3:
	set(v):
		run = v
		_rebuild()
## Wysokość jednego stopnia (liczba stopni = rise / step_height, zaokrąglona).
@export var step_height: float = 0.18:
	set(v):
		step_height = v
		_rebuild()
## Pełne stopnie aż do podłogi (true) albo tylko "płyta" schodów (false - pod spodem pusto).
@export var solid: bool = true:
	set(v):
		solid = v
		_rebuild()
@export var material: Material:
	set(v):
		material = v
		_rebuild()


func _ready() -> void:
	collision_layer = 1  # świat
	collision_mask = 0
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for n: String in ["Steps", "Ramp", "RampTop"]:
		var old: Node = get_node_or_null(n)
		if old != null:
			old.free()
	var count: int = maxi(1, roundi(rise / maxf(step_height, 0.05)))
	var h: float = rise / count
	var d: float = run / count
	# Stopnie: jedna siatka z prostopadłościanów.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var top: float = (i + 1) * h
		var bottom: float = 0.0 if solid else maxf(0.0, top - h - 0.25)
		_add_box(st, Vector3(-width * 0.5, bottom, i * d), Vector3(width * 0.5, top, (i + 1) * d))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Steps"
	mi.mesh = st.commit()
	if material != null:
		mi.material_override = material
	add_child(mi)
	# Rampa: od pół stopnia przed biegiem do pół stopnia przed końcem (środek stopni), grubość 0,3.
	var a := Vector3(0, 0, -d * 0.5)
	var b := Vector3(0, rise, run - d * 0.5)
	var length: float = a.distance_to(b)
	var thick: float = 0.3
	var slope: float = atan2(rise, run)
	var shape := CollisionShape3D.new()
	shape.name = "Ramp"
	var box := BoxShape3D.new()
	box.size = Vector3(width, thick, length)
	shape.shape = box
	shape.rotation.x = -slope
	shape.position = (a + b) * 0.5 + Vector3(0, -thick * 0.5, 0).rotated(Vector3.RIGHT, -slope)
	add_child(shape)
	# Ostatnie pół stopnia: płasko na wysokości `rise`.
	var top_shape := CollisionShape3D.new()
	top_shape.name = "RampTop"
	var top_box := BoxShape3D.new()
	top_box.size = Vector3(width, 0.2, d * 0.5 + 0.02)
	top_shape.shape = top_box
	top_shape.position = Vector3(0, rise - 0.1, run - d * 0.25)
	add_child(top_shape)


func _add_box(st: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var c: Array[Vector3] = [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z),
			Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z),
			Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
	# Ściany: przód, tył, góra, dół, lewo, prawo. Wierzchołki ściany idą przeciwnie do wskazówek
	# zegara patrząc z zewnątrz, a Godot za przód trójkąta bierze kolejność zgodną z ruchem
	# wskazówek - stąd odwrócona kolejność w trójkątach (0, 2, 1), (0, 3, 2).
	for f: Array in [[0, 3, 2, 1], [5, 6, 7, 4], [3, 7, 6, 2], [0, 1, 5, 4], [4, 7, 3, 0], [1, 2, 6, 5]]:
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(c[f[k]])
