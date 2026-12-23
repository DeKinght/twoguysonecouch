extends Node
## Krok 1 z tools/furniture/shapes.py: siatki wszystkich mebli w układzie Grabbable (skala, środek obrysu).

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var info: Dictionary = {}
	for kind: String in ItemCatalog.KINDS:
		for m: String in ItemCatalog.models_for(kind, PackedStringArray()):
			if info.has(m):
				info[m]["kinds"].append(kind)
				continue
			var item := Grabbable.new()
			item.model = load(ItemCatalog.model_path(m))
			item.model_scale = ItemCatalog.model_scale(m)
			add_child(item)
			var meshes: Array[MeshInstance3D] = []
			item._collect_meshes(item.get_node("Model"), meshes)
			var pts := PackedVector3Array()
			for mi: MeshInstance3D in meshes:
				var t: Transform3D = item._transform_to_self(mi)
				for p: Vector3 in mi.mesh.get_faces():
					pts.append(t * p)
			var f := FileAccess.open(out.path_join(m + ".tri"), FileAccess.WRITE)
			f.store_buffer(pts.to_byte_array())
			info[m] = {"m": m, "kinds": [kind], "size": [item.size.x, item.size.y, item.size.z]}
			item.free()
	FileAccess.open(out.path_join("info.json"), FileAccess.WRITE).store_string(JSON.stringify({"items": info.values()}))
	print("Modeli: ", info.size())
	get_tree().quit()
