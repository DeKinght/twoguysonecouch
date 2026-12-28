extends Node
## Czy wszystkie skrypty gry się kompilują (najszybszy test po większych zmianach w tekstach).
## godot --headless --path . --audio-driver Dummy res://tools/preview/compile_check.tscn


func _ready() -> void:
	var count: Array[int] = [0, 0]
	for dir: String in ["res://scripts", "res://ui"]:
		_walk(dir, count)
	print("%s  skryptów %d, zepsutych %d" % ["OK" if count[1] == 0 else "ZLE", count[0], count[1]])
	get_tree().quit(count[1])


func _walk(dir: String, count: Array[int]) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			var s := load(dir.path_join(file)) as GDScript
			count[0] += 1
			if s == null or not (s.can_instantiate() or s.is_abstract()):
				count[1] += 1
				print("  ", dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(sub), count)
