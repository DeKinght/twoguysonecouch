@tool
class_name BuildingProp
extends StaticBody3D
## Pojedynczy budynek tła z BuildingCatalog na mapie składanej ręcznie (w mieście stawia je
## WorldGenerator). Model, kolizja i kolory budują się same, także w edytorze (podgląd bez
## właściciela - nie zapisuje się w scenie). Front budynku = lokalne -Z.

@export var building: String = "kamienica_stiuk":
	set(v):
		building = v
		_rebuild()
## Kolory i szyld: x = ściany, y = dach (numery z BuildingCatalog), z = akcent 0-7, w = ziarno.
@export var look: Vector4 = Vector4(0, 0, 0, 0):
	set(v):
		look = v
		_rebuild()


func _ready() -> void:
	collision_layer = 1  # world
	collision_mask = 0
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.owner == null and (child.name == "Model" or child is CollisionShape3D):
			child.free()
	if not BuildingCatalog.DATA.has(building):
		return
	var visual: Node3D = (load(BuildingCatalog.DIR + building + ".glb") as PackedScene).instantiate()
	visual.name = "Model"
	add_child(visual)
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = preload("res://assets/models/buildings/building_material.tres")
		mi.set_instance_shader_parameter("look", look)
	for c: Array in BuildingCatalog.DATA[building]["col"]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(c[1] - c[0], c[3] - c[2], c[5] - c[4])
		shape.shape = box
		shape.position = Vector3((c[0] + c[1]) * 0.5, (c[2] + c[3]) * 0.5, (c[4] + c[5]) * 0.5)
		add_child(shape)
	RoofShapes.add(self, building, BuildingCatalog.DATA[building]["roof"])
