extends Node
## Kroki 1 i 3 z tools/furniture/static_shapes.py: siatki rozstawionego sprzętu i gęste siatki Siedziby
## na zewnątrz, gotowe bryły z powrotem do zasobów (ItemShapes.PATH i ItemShapes.HQ_PATH).

const HQ := preload("res://scripts/levels/hq_level.gd")
const GEAR: Array[String] = ["rampa", "minigolf_dolek", "winda_rama", "winda_platforma", "tarcza", "trampolina"]
## Gęste modele stojące w domach (StaticProp), których nie ma w ItemShapes z mebli do noszenia.
const FIXTURES: Array[String] = ["res://assets/models/furniture/kitchenStove.glb", "res://assets/models/furniture/kitchenSink.glb",
		"res://assets/models/furniture/bathtub.glb", "res://assets/models/furniture/bathroomSink.glb"]


func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args()[1]
	if OS.get_cmdline_user_args()[0] == "export":
		_export(dir)
	else:
		_pack(dir)
	get_tree().quit()


func _hq_meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var building: Node = (load("res://assets/models/hq/hq_building.glb") as PackedScene).instantiate()
	add_child(building)
	for mi: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		if ItemShapes.is_dense(mi.mesh) and HQ.has_collision(mi.name):
			out.append(mi)
	return out


func _export(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var info: Array = []
	var all: Dictionary = {}
	for m: String in GEAR:
		all[m] = GearCatalog.scene(m)
	for path: String in FIXTURES:
		all[path.get_file().get_basename()] = load(path)
	for m: String in all:
		var root: Node3D = (all[m] as PackedScene).instantiate()
		var pts := PackedVector3Array()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var t: Transform3D = mi.transform
			var n: Node = mi.get_parent()
			while n != root:
				t = (n as Node3D).transform * t
				n = n.get_parent()
			pts.append_array(t * mi.mesh.get_faces())
		var box: AABB = GearFx.mesh_bounds(root)
		root.free()
		FileAccess.open(dir.path_join(m + ".tri"), FileAccess.WRITE).store_buffer(pts.to_byte_array())
		info.append({"name": m, "file": m, "tol": 0.02 if m in GEAR else 0.012, "skip": 0.12 if m == "trampolina" else 0.05,
				"box": [box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z]})
	for mi: MeshInstance3D in _hq_meshes():
		FileAccess.open(dir.path_join("hq_%s.tri" % mi.name), FileAccess.WRITE).store_buffer(mi.mesh.get_faces().to_byte_array())
		info.append({"name": String(mi.name), "file": "hq_%s" % mi.name, "tol": 0.03, "skip": 0.09, "hq": ItemShapes.mesh_mark(mi.mesh)})
	FileAccess.open(dir.path_join("info.json"), FileAccess.WRITE).store_string(JSON.stringify(info))
	print("Siatek: ", info.size())


func _pack(dir: String) -> void:
	var gear: ItemShapes = ItemShapes.data()
	var hq := ItemShapes.new()
	var kept: Array[String] = []
	for it: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("info.json"))):
		var list: Array = []
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(it["file"] + ".json")))
		if data.get("mesh", false):
			kept.append(it["name"])
		for hull: Array in data["hulls"]:
			var pts := PackedVector3Array()
			for p: Array in hull:
				pts.append(Vector3(p[0], p[1], p[2]))
			list.append(pts)
		if it.has("hq"):
			hq.parts[it["name"]] = {"mark": it["hq"], "hulls": list, "mesh": it["name"] in kept}
			continue
		var b: Array = it["box"]
		var box := AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))   # jak w ItemShapes.parts: ułamki obrysu od jego środka
		gear.parts[it["name"] + ItemShapes.STANDING] = list.map(func(h: PackedVector3Array) -> PackedVector3Array:
			var out := PackedVector3Array()
			for p: Vector3 in h:
				out.append((p - box.get_center()) / box.size)
			return out)
	print("Zapis: ", ResourceSaver.save(gear, ItemShapes.PATH, ResourceSaver.FLAG_COMPRESS), " ",
			ResourceSaver.save(hq, ItemShapes.HQ_PATH, ResourceSaver.FLAG_COMPRESS), ", Siedziba: ", hq.parts.size())
