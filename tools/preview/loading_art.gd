extends "res://tools/preview/poster_art.gd"
## Scenki na ekran wczytywania (przezroczyste PNG); obrys naklejki dodaje tools/ui/wczytywanie.py. Uruchomienie:
##   godot --path . res://tools/preview/loading_art.tscn -- <katalog> [nazwa ...]

const SCENES: Dictionary = {
	"kanapa": [[["robotnik:carry_walk:0.1", Vector3(-1.32, 0, 0), Vector3(0, -76, 0), 0.0], ["robotnik:carry_walk:0.5:1", Vector3(1.32, 0, 0), Vector3(0, 66, 0), 0.0], ["NEW/sofa_brown", Vector3(0, 0.52, 0), Vector3(0, 0, 5), 0.78]],
			Vector3(0, 1.2, 6.0), Vector3(0, 0.74, 0), 27.0, Vector3(-40, -38, 0), Color(1, 0.94, 0.84), 0.55, Vector2i(1700, 800)],
	"przerwa": [[["robotnik:sit:0.5:1", Vector3(-0.35, 0.17, 0.3), Vector3(0, 172, 0), 0.0], ["NEW/sofa_brown", Vector3(-0.3, 0, 0), Vector3(0, 4, 0), 0.8], ["robotnik:carry:0.2", Vector3(1.3, 0, 0.35), Vector3(0, 140, 0), 0.0], ["NEW/box_taped", Vector3(0.98, 0.62, 0.72), Vector3(0, 50, 0), 0.4], ["NEW/box_taped", Vector3(-1.6, 0, 0.3), Vector3(0, 24, 0), 0.52]],
			Vector3(0, 1.25, 6.0), Vector3(0, 0.74, 0), 27.0, Vector3(-40, -38, 0), Color(1, 0.94, 0.84), 0.55, Vector2i(1700, 800)],
	"pianino": [[["meble/pianino", Vector3(-0.2, 0.17, 0), Vector3(0, 12, 9), 1.32], ["robotnik:carry:0.2", Vector3(1.08, 0, 0.25), Vector3(0, 86, 0), 0.0], ["robotnik:carry_walk:0.3:1", Vector3(-1.5, 0, 0.25), Vector3(0, -84, 0), 0.0]],
			Vector3(0, 1.2, 6.0), Vector3(0, 0.74, 0), 27.0, Vector3(-40, -38, 0), Color(1, 0.94, 0.84), 0.55, Vector2i(1700, 800)],
}


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	for name_: String in (args if not args.is_empty() else SCENES.keys()):
		await _shoot(name_, SCENES[name_], out)
	get_tree().quit()
