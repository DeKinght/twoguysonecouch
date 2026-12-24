extends Node
## Okleiny: każda pozycja ma obrazek w dobrym rozmiarze i miniaturę, a bus naprawdę ją dostaje i oddaje.
## godot --headless --path . res://tools/preview/livery_check.tscn

func _ready() -> void:
	var bad: int = 0
	var levels: Array = UpgradeCatalog.category("livery")["levels"]
	var van: Van = (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate()
	van.freeze = true
	add_child(van)
	var style: VanStyle = van.find_children("*", "VanStyle", true, false)[0]
	var seen: Dictionary = {}
	for i in range(1, levels.size()):
		var path: String = levels[i]["mods"]["=livery"]
		var icon: String = path.get_base_dir() + "/icons/" + path.get_file().trim_prefix("livery_")
		var tex := load(path) as Texture2D
		style.preview(UpgradeCatalog.params({"livery": i}))
		var ok: bool = tex != null and tex.get_size() == Vector2(2560, 4860) and load(icon) is Texture2D and not seen.has(path) \
				and van.mat_cab.get_shader_parameter("livery") == tex and van.mat_box.get_shader_parameter("livery_on") == true
		seen[path] = true
		if not ok:
			print("ŹLE  %d %s %s" % [i, levels[i]["name"], path])
			bad += 1
	style.preview(UpgradeCatalog.params({}))
	bad += 0 if van.mat_cab.get_shader_parameter("livery_on") == false else 1
	bad += 0 if String(levels[6]["name"]) == "Free Candy" else 1   # numer z zapisów sprzed wymiany oklein
	print("oklein: %d, WYNIK: %s" % [levels.size() - 1, "OK" if bad == 0 else "BŁĘDY: %d" % bad])
	get_tree().quit(bad)
