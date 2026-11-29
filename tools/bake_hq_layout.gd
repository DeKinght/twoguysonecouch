extends SceneTree
## Jednorazowo zapisuje wystrój Siedziby zbudowany w kodzie (hq_level.gd -> build_layout)
## jako scenę scenes/levels/hq_layout.tscn, którą potem edytuje się ręcznie w edytorze.
##
## UWAGA: uruchomienie NADPISZE ręcznie ułożoną scenę! Tylko gdy chcesz zacząć od nowa:
##   godot --headless --path . -s res://tools/bake_hq_layout.gd -- --force

const OUT: String = "res://scenes/levels/hq_layout.tscn"

var _self_building: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if FileAccess.file_exists(OUT) and not "--force" in OS.get_cmdline_user_args():
		push_error("%s już istnieje (ręczne zmiany!). Dodaj -- --force, żeby nadpisać." % OUT)
		quit(1)
		return
	var builder: Node3D = load("res://scripts/levels/hq_level.gd").new()
	var layout := Node3D.new()
	layout.name = "Layout"
	root.add_child(layout)  # kartony i dekoracje (@tool) budują siatki w _ready - potrzebne do wymiarów
	builder.build_layout(layout, false)
	await process_frame
	root.remove_child(layout)
	# Przedmioty do noszenia dokładamy poza drzewem: ich _ready (model, przesunięcie) ma się
	# wykonać dopiero w grze, a w scenie zostają same ustawienia.
	layout.add_child(builder._decor_root)
	layout.add_child(builder._items_root)
	# Skrypty ładowane dopiero teraz (po autoloadach) - inaczej -s nie skompiluje zależności.
	_self_building = [load("res://scripts/interact/door.gd"), load("res://scripts/items/grabbable.gd")]
	_own(layout, layout)
	var scene := PackedScene.new()
	var err: int = scene.pack(layout)
	if err == OK:
		err = ResourceSaver.save(scene, OUT)
	print("bake_hq_layout: ", "zapisano " + OUT if err == OK else "błąd %d" % err)
	layout.free()
	builder.free()
	quit(err)


## Właściciel = korzeń sceny dla wszystkiego, co zbudował kod. Wnętrz instancji (modele,
## kartony, dekoracje) i węzłów, które same budują dzieci w _ready (drzwi, przedmioty), nie zapisujemy.
func _own(node: Node, scene_root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = scene_root
		if child.scene_file_path != "" or child.get_script() in _self_building:
			continue
		_own(child, scene_root)
