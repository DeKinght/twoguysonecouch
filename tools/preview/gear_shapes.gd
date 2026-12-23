extends Node
## Kształty kolizji dla sprzętu (GearItem): to samo, co shapes_export / shapes_pack dla mebli, ale dopisywane
## do ItemShapes.PATH bez ruszania reszty.
## gear_shapes.tscn -- export <katalog>; python tools/furniture/shapes.py <katalog>; gear_shapes.tscn -- pack <katalog>

func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args()[1]
	if OS.get_cmdline_user_args()[0] == "export":
		_export(dir)
	else:
		_pack(dir)
	get_tree().quit()


func _export(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var models: Array[String] = ["przebranie_kanapy"]
	for id: String in GearCatalog.ITEMS:
		if not String(GearCatalog.info(id)["model"]) in models and id != "golf":
			models.append(GearCatalog.info(id)["model"])
	var info: Array = []
	for m: String in models:
		var item := Grabbable.new()
		item.model = GearCatalog.scene(m)
		add_child(item)
		var meshes: Array[MeshInstance3D] = []
		item._collect_meshes(item.get_node("Model"), meshes)
		var pts := PackedVector3Array()
		for mi: MeshInstance3D in meshes:
			var t: Transform3D = item._transform_to_self(mi)
			for p: Vector3 in mi.mesh.get_faces():
				pts.append(t * p)
		FileAccess.open(dir.path_join(m + ".tri"), FileAccess.WRITE).store_buffer(pts.to_byte_array())
		info.append({"m": m, "kinds": ["sprzet"], "size": [item.size.x, item.size.y, item.size.z]})
		item.free()
	FileAccess.open(dir.path_join("info.json"), FileAccess.WRITE).store_string(JSON.stringify({"items": info}))
	print("Modeli: ", info.size())


func _pack(dir: String) -> void:
	var out: ItemShapes = ItemShapes.data()
	for it: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("info.json")))["items"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(it["m"] + ".json")))
		if data["box"]:
			continue
		var size := Vector3(it["size"][0], it["size"][1], it["size"][2])
		var list: Array = []
		for hull: Array in data["hulls"]:
			var pts := PackedVector3Array()
			for p: Array in hull:
				pts.append(Vector3(p[0], p[1], p[2]) / size)
			list.append(pts)
		out.parts[it["m"]] = list
		print(it["m"], ": ", list.size())
	print("Zapis: ", ResourceSaver.save(out, ItemShapes.PATH, ResourceSaver.FLAG_COMPRESS), ", modeli: ", out.parts.size())
