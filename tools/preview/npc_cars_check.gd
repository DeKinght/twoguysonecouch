extends Node3D
## Każdy model z katalogu NpcCars: wczytuje się, ma nadwozie i cztery koła, sensowne wymiary (mieści się na pasie), a silnik ma taki dźwięk.
## godot --headless --path . res://tools/preview/npc_cars_check.tscn

var bad: int = 0


## Bez miasta: auta pytają go tylko o klakson i o hosta.
class NoCity extends TrafficManager:
	func _ready() -> void:
		set_physics_process(false)


func _ready() -> void:
	var manager := NoCity.new()
	add_child(manager)
	for n: String in NpcCars.names():
		var scene: PackedScene = NpcCars.load_scene(n)
		if scene == null:
			_check(n + ": brak modelu", false)
			continue
		var car := TrafficCar.new()
		car.model_scene = scene
		car.freeze = true
		car.manager = manager
		add_child(car)
		if car._wheels.is_empty():
			car._build_visual()
		var tris: int = 0
		for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue   # kopia od cienia (LampGate.split)
			tris += mi.mesh.surface_get_array_index_len(0) / 3
		var ok: bool = car._wheels.size() == 4 and car.half_w < 1.35 and car.half_l > 1.1 and car.half_l < 3.0 and car.wheelbase < 3.7 \
				and EngineSound.TYPES.has(NpcCars.CARS[n][3]) and tris < 50000
		_check("%s: %.2f x %.2f m, rozstaw %.2f, koła %d, trójkąty %d" % [n, car.half_w * 2, car.half_l * 2, car.wheelbase, car._wheels.size(), tris], ok)
		car.free()
	manager.free()
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
