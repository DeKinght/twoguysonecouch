@tool
class_name StaticProp
extends StaticBody3D
## Nieruchomy element mapy z modelu .glb (ściany, zabudowa kuchni, dywany...).
## Kolizję buduje z siatki modelu (trimesh), więc otwory drzwi i okien działają same.
##
## EDYTOR: model i kolizja budują się też w edytorze (podgląd - węzły bez właściciela, nie
## zapisują się w scenie; w grze powstają od nowa przy starcie).

@export var model: PackedScene:
	set(v):
		model = v
		_rebuild()
## Modele Kenney Furniture Kit są w skali ~1:2, więc 2.0.
@export var model_scale: float = 2.0:
	set(v):
		model_scale = v
		_rebuild()
## Wyłącz dla dekoracji, przez które można przechodzić (np. dywan).
@export var collide: bool = true:
	set(v):
		collide = v
		_rebuild()


## Wyłącz dla rzeczy płaskich na ścianie i drobnych: każda lampa rysuje cienie sześć razy.
@export var cast: bool = true


func _ready() -> void:
	collision_layer = 1  # world
	collision_mask = 0
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.owner == null and (child.name == "Model" or child is CollisionShape3D):
			child.free()  # poprzedni podgląd / zbudowane wcześniej (nie z pliku sceny)
	if model == null:
		update_configuration_warnings()
		return
	var visual: Node3D = model.instantiate()
	visual.name = "Model"
	visual.scale = Vector3.ONE * model_scale
	add_child(visual)
	if not cast:
		for mi: MeshInstance3D in _meshes(visual):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if collide and not _use_pieces(visual):
		for mi: MeshInstance3D in _meshes(visual):
			var shape := CollisionShape3D.new()
			var trimesh: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
			# Ściany mają 10 cm: bez tego coś, co wjedzie w środek ściany, przez nią przelatuje.
			trimesh.backface_collision = true
			shape.shape = trimesh
			shape.transform = _transform_to_self(mi)
			add_child(shape)
	update_configuration_warnings()


## Gęsty model (sedes, umywalka, lodówka) z gotowymi bryłami z ItemShapes: siatka jako kolizja
## kosztowała do 110 ms na krok fizyki, gdy ktoś jej dotykał.
func _use_pieces(visual: Node3D) -> bool:
	if not _meshes(visual).any(func(mi: MeshInstance3D) -> bool: return ItemShapes.is_dense(mi.mesh)):
		return false
	var box := AABB()
	var first: bool = true
	for mi: MeshInstance3D in _meshes(visual):
		var b: AABB = _transform_to_self(mi) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var list: Array[CollisionShape3D] = ItemShapes.pieces(model, box)
	for piece: CollisionShape3D in list:
		add_child(piece)
	return not list.is_empty()


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node)
	for child in node.get_children():
		out.append_array(_meshes(child))
	return out


func _transform_to_self(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != self and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
