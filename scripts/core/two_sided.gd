extends Node
## Autoload "TwoSided": rzeczy z naszego generatora modeli rysują się z obu stron. Część ich ścianek jest wywrócona na lewą
## stronę albo jest otwartą skorupą (kask, abażur), więc od tyłu było przez nie widać na wylot. Materiał poprawiamy przy
## pierwszym pojawieniu się modelu w grze - pliki zostają bez zmian, a gra sama odwraca oświetlenie takich ścianek.
## Które modele tego potrzebują, pokazuje tools/preview/face_check.tscn.

const DIRS: Array[String] = ["res://assets/models/meble/", "res://assets/models/furniture/", "res://assets/models/sprzet/", "res://assets/models/ekipa/", "res://assets/models/sklep/"]

## Znacznik na samej siatce. Słownik z siatkami trzymał w pamięci karty meble (z teksturami) ze wszystkich odwiedzonych domów.
const DONE: StringName = &"two_sided"


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var mi := node as MeshInstance3D
	if mi == null or mi.mesh == null or mi.mesh.has_meta(DONE):
		return
	var path: String = mi.mesh.resource_path
	if not DIRS.any(func(d: String) -> bool: return path.begins_with(d)):
		return
	mi.mesh.set_meta(DONE, true)
	for i in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if mat != null:
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
