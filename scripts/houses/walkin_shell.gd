@tool
class_name WalkinShell
extends Node3D
## Bryła budynku ze zlecenia z generatora (tools/buildings/missions.py): elewacja i wnętrze w jednym modelu.
## Materiały dobiera po nazwach w modelu: "budynek" = wspólny shader budynków tła (kolory z `look`),
## pozostałe = scenes/houses/materials/zlecenia/<nazwa>.tres. Skrzydłom drzwi (Door obok) też je zakłada.
## Kolizje, drzwi i lampy są zwykłymi węzłami sceny.

const MATERIALS: String = "res://scenes/houses/materials/zlecenia/%s.tres"
const BUILDING: Material = preload("res://assets/models/buildings/building_material.tres")
## Drobiazgi na elewacji znikają z tej odległości [m].
const DETAIL_RANGE: float = 90.0

@export var model: PackedScene:
	set(v):
		model = v
		_rebuild()
## Kolory: x = ściany, y = dach (numery z shaders/building.gdshaderinc), z = akcent 0-7, w = ziarno.
@export var look: Vector4 = Vector4(0, 0, 0, 0):
	set(v):
		look = v
		_rebuild()


func _ready() -> void:
	_rebuild()
	_dress_doors.call_deferred()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var old: Node = get_node_or_null("Model")
	if old != null:
		old.free()
	if model == null:
		return
	var visual: Node3D = model.instantiate()
	visual.name = "Model"
	add_child(visual)
	dress(visual, look)
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "detail":
			mi.visibility_range_end = DETAIL_RANGE
		elif mi.name == "szyby":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _dress_doors() -> void:
	if get_parent() == null:
		return
	for node in get_parent().get_children():
		if node is Door:
			dress(node, look)


## Zakłada materiały wszystkim siatkom pod `root`.
static func dress(root: Node, colors: Vector4 = Vector4.ZERO) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			var key: String = src.resource_name if src != null else ""
			if key == "budynek":
				mi.set_surface_override_material(i, BUILDING)
				mi.set_instance_shader_parameter("look", colors)
			elif key != "" and ResourceLoader.exists(MATERIALS % key):
				mi.set_surface_override_material(i, load(MATERIALS % key))
