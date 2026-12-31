extends Node
## Pamięć karty graficznej: czy obrazki z materiałów 3D są skompresowane i mają pomniejszone wersje, i ile zajmują razem.
## Arkusz 4096 x 4096 bez kompresji to 64 MB zamiast 21, a na karcie z 4 GB obok gry siedzi jeszcze edytor.
## godot --headless --path . res://tools/preview/vram_check.tscn

const ROOTS: Array[String] = ["res://scenes", "res://assets"]
const BIG: int = 512                 ## mniejsze (atlasy kolorów, ikony) mogą zostać bez kompresji
const RAW: Array[String] = ["res://assets/models/decor/road_noise.png", "res://assets/models/buildings/labels.png"]      ## dane dla shaderów
var _bad: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var seen: Dictionary = {}
	for root: String in ROOTS:
		for path: String in _files(root):
			for used: String in ResourceLoader.get_dependencies(path):
				var file: String = used.get_slice("::", 2) if used.contains("::") else used      # "uid::typ::ścieżka"
				if file.get_extension() in ["png", "jpg", "webp"]:
					seen[file] = path
	var total: float = 0.0
	for file: String in seen:
		var cfg := ConfigFile.new()
		if file in RAW or cfg.load(file + ".import") != OK:
			continue
		var res: Resource = load(file)
		var t := res as Texture2D
		if res is TextureLayered:                # tablica obrazków (elewacje, okna)
			var many := res as TextureLayered
			total += many.get_width() * many.get_height() * many.get_layers() * 1.33 / 1048576.0
			if int(cfg.get_value("params", "compress/mode", 0)) != 2:
				_bad += 1
				print("ŹLE  %s: bez kompresji" % file)
			continue
		if t == null:
			_bad += 1
			print("ŹLE  %s nie wczytuje się (używa go %s)" % [file, seen[file]])
			continue
		var packed: bool = int(cfg.get_value("params", "compress/mode", 0)) == 2
		var small: bool = bool(cfg.get_value("params", "mipmaps/generate", false))
		total += t.get_width() * t.get_height() * (1.0 if packed else 4.0) * (1.33 if small else 1.0) / 1048576.0
		if maxi(t.get_width(), t.get_height()) > BIG and not (packed and small):
			_bad += 1
			print("ŹLE  %s: %s%s(używa go %s)" % [file, "" if packed else "bez kompresji ", "" if small else "bez pomniejszonych wersji ", seen[file]])
	var probes: int = ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count")
	if probes > 16:
		_bad += 1
		print("ŹLE  bufor sond odbić na %d sztuk: każda to 7,5 MB" % probes)
	print("obrazków w materiałach %d, razem najwyżej %.0f MB" % [seen.size(), total])
	print("KONIEC, błędów: %d" % _bad)
	get_tree().quit()


func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension() in ["tres", "tscn"]:
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d)))
	return out
