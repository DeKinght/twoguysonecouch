extends Node
## Krok 3 z tools/furniture/shapes.py: bryły z plików .json do jednego zasobu (ItemShapes.PATH).

func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("info.json")))
	var out := ItemShapes.new()
	for key: String in ItemShapes.data().parts:   # rozstawiony sprzęt robi static_shapes.py
		if key.ends_with(ItemShapes.STANDING):
			out.parts[key] = ItemShapes.data().parts[key]
	var boxes: int = 0
	var hulls: int = 0
	for it: Dictionary in info["items"]:
		var path: String = dir.path_join(it["m"] + ".json")
		if not FileAccess.file_exists(path):
			print("brak kształtu: ", it["m"])
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data["box"]:
			boxes += 1
			continue
		var size := Vector3(it["size"][0], it["size"][1], it["size"][2])
		var list: Array = []
		for hull: Array in data["hulls"]:
			var pts := PackedVector3Array()
			for p: Array in hull:
				pts.append(Vector3(p[0], p[1], p[2]) / size)
			list.append(pts)
			hulls += 1
		out.parts[ItemCatalog.model_path(it["m"]).get_file().get_basename()] = list
	var extra: String = dir.path_join("doors.json")
	if FileAccess.file_exists(extra):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(extra))
		out.gaps = data["gaps"]
		out.doors = data["doors"]
	var err: int = ResourceSaver.save(out, ItemShapes.PATH, ResourceSaver.FLAG_COMPRESS)
	print("Zapisane (%d): %d modeli z brył (%d brył), %d zwykłych pudeł" % [err, out.parts.size(), hulls, boxes])
	get_tree().quit()
