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
	add_roof(self, model.resource_path.get_file().get_basename())
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "detail":
			mi.visibility_range_end = DETAIL_RANGE
		elif mi.name == "szyby":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not Engine.is_editor_hint():
		var old_store: Node = get_node_or_null("Storage")
		if old_store != null:
			old_store.free()
		Storage.attach(self, visual)      # szafki i szuflady w kuchni
		_merge_shadow(visual)


## Kolizja dachu jako osobne ciało "Dach" (Sciany w scenie zostają bez zmian: z nich liczą się zasłony, Occluders).
static func add_roof(shell: Node3D, key: String) -> void:
	var old: Node = shell.get_node_or_null("Dach")
	if old != null:
		old.free()
	if Engine.is_editor_hint() or not HouseRoofs.DATA.has(key):
		return
	var body := StaticBody3D.new()
	body.name = "Dach"
	RoofShapes.add(body, "zlecenia/" + key, HouseRoofs.DATA[key])
	shell.add_child(body)


static var _shadow_meshes: Dictionary = {}   ## plik modelu -> siatki samych cieni (kawałki domu)


## Skorupa domu to kilkadziesiąt powierzchni, a lampa rysuje swoją mapę cieni na 6 stron. Do cieni wystarczy sklejona
## i uproszczona bryła bez materiałów; siatki, które widać, cieni już nie rzucają.
func _merge_shadow(visual: Node3D) -> void:
	var key: String = model.resource_path
	var parts: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			parts.append(mi)
	if parts.is_empty():
		return
	# Ściany widzi też słońce; wyposażenie ("detail") tylko lampy - na dworze dach i tak je zasłania.
	for inside: bool in [false, true]:
		_add_shadow(visual, parts.filter(func(mi: MeshInstance3D) -> bool: return (mi.name == "detail") == inside), key + str(inside), inside)
	for mi: MeshInstance3D in parts:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_shadow(visual: Node3D, parts: Array, key: String, inside: bool) -> void:
	if parts.is_empty():
		return
	if not _shadow_meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var to_visual: Transform3D = visual.global_transform.affine_inverse()
		for mi: MeshInstance3D in parts:
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i) as BaseMaterial3D
				if mat != null and mat.emission_enabled:
					continue   # abażur i żarówka: bez tego nad każdą lampą był na suficie czarny krąg
				if mat == null or mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					st.append_from(mi.mesh, i, to_visual * mi.global_transform)
		st.deindex()
		var points: Variant = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		_shadow_meshes[key] = RenderTuning.shade_cells(RenderTuning.simplify([points])[0]) if points else []
	var made: Array[MeshInstance3D] = []
	for mesh: ArrayMesh in _shadow_meshes[key]:
		var solid := MeshInstance3D.new()
		solid.name = "CienWnetrza" if inside else "Cien"
		if inside:
			solid.layers = RenderTuning.INTERIOR_LAYER
		solid.mesh = mesh
		solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		visual.add_child(solid, true)
		made.append(solid)
	if not inside and not RenderTuning.no_picture():
		LampGate.add_walls(visual, made)


func _dress_doors() -> void:
	if get_parent() == null:
		return
	for node in get_parent().get_children():
		if node is Door:
			dress(node, look)
			_plain_door_shadow(node as Door)


## Skrzydło rzuca cień jako gładka płyta: cień własnych listew i płycin był drobniejszy niż piksel mapy cieni i na drzwiach
## robiły się z niego przerywane kreski.
func _plain_door_shadow(door: Door) -> void:
	if Engine.is_editor_hint() or door.panel == null or door.panel_size == Vector3.ZERO or door.panel.has_node("CienSkrzydla"):
		return
	for mi: MeshInstance3D in door.panel.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			mi.queue_free()   # bryła cienia od domu (JobHouse._ready): bez rzucania cienia widać byłoby ją jako białą płytę na drzwiach
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = not mi.is_queued_for_deletion()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, door.panel_size.y - 0.01, door.panel_size.z)
	var plate := MeshInstance3D.new()
	plate.name = "CienSkrzydla"
	plate.mesh = box
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	door.panel.add_child(plate)


static var _still_material: ShaderMaterial = null


## Materiał budynku bez wiatru i wody (shaders/building_still.gdshader).
static func _still() -> ShaderMaterial:
	if _still_material == null:
		_still_material = (BUILDING as ShaderMaterial).duplicate() as ShaderMaterial
		_still_material.shader = load("res://shaders/building_still.gdshader")
	return _still_material


## Zakłada materiały wszystkim siatkom pod `root`.
static func dress(root: Node, colors: Vector4 = Vector4.ZERO) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			var key: String = src.resource_name if src != null else ""
			if key == "budynek":
				mi.set_surface_override_material(i, _still())
				mi.set_instance_shader_parameter("look", colors)
			elif key != "" and ResourceLoader.exists(MATERIALS % key):
				mi.set_surface_override_material(i, load(MATERIALS % key))
