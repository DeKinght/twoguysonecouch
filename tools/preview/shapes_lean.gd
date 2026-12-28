extends Node
## Bryły kolizji (ItemShapes) do pliku json i z powrotem: patrz tools/furniture/shapes_lean.py.


func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var data: ItemShapes = ItemShapes.data()
	if a[0] == "zapisz":
		var out: Dictionary = {}
		for m: String in data.parts:
			out[m] = (data.parts[m] as Array).map(func(h: PackedVector3Array) -> Array: return Array(h).map(func(p: Vector3) -> Array: return [p.x, p.y, p.z]))
		FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(out))
	else:
		var lean: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
		for m: String in lean:
			data.parts[m] = (lean[m] as Array).map(func(h: Array) -> PackedVector3Array:
				return PackedVector3Array(h.map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2]))))
		print("zapis: ", ResourceSaver.save(data, ItemShapes.PATH, ResourceSaver.FLAG_COMPRESS), ", modeli ", lean.size())
	get_tree().quit()
