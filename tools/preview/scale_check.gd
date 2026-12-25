extends Node3D
## Waga najazdowa w chłodni: pusto, gracz, gracz z meblem. godot --headless --path . --fixed-fps 60 res://tools/preview/scale_check.tscn

func _ready() -> void:
	var house := (load("res://scenes/houses/chlodnia.tscn") as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var w := house.find_child("Waga", true, false) as HouseScale
	var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	pl.name = "1"
	add_child(pl)
	pl.global_position = Vector3(0, 30, 0)
	pl.set_physics_process(false)
	var bad: int = 0
	for step: Array in [["pusta", 0.0], ["gracz", HouseScale.WORKER], ["gracz i kanapa", -1.0]]:
		if step[0] != "pusta":
			pl.global_position = w.global_position + Vector3.UP * 0.02
		if step[1] < 0.0:
			var rng := RandomNumberGenerator.new()
			var slots: Array = JobHouse.slots_in(house.layout)
			var data: Dictionary = ItemCatalog.roll_item(slots[0].kind, rng, slots[0].only_models)
			data["slot"] = house.slot_path(slots[0])
			data["node"] = "Proba"
			house.spawn_items({"items": [data]})
			var g: Grabbable = house.items[0]
			g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC   # tak samo jak niesiony
			g.freeze = true
			g.collision_layer = Grabbable.CARRIED_LAYER
			step[1] = HouseScale.WORKER + g.mass
		for i in 150:
			if step[1] > HouseScale.WORKER:   # niesiony mebel też jest ustawiany co klatkę
				house.items[0].global_position = w.global_position + Vector3.UP * 1.0
			await get_tree().physics_frame
		var ok: bool = absf(w._shown - float(step[1])) < 3.0
		bad += int(not ok)
		print("%s %s: %s (ma być %.0f), %s" % ["OK  " if ok else "ŹLE ", step[0], w._label.text, step[1], w._small.text])
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)
