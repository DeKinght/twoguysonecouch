extends Node3D
## Strefa dostawy obejmuje każde miejsce na mebel w każdym domu ze zlecenia.
## godot --headless --path . res://tools/preview/zone_check.tscn

func _ready() -> void:
	var bad: int = 0
	for path: String in JobBoard.house_paths():
		var n: int = (load(path) as PackedScene).instantiate().layout_nodes().size()
		for i in n:
			var house := (load(path) as PackedScene).instantiate() as JobHouse
			if not house.can_be_destination or house.scrapyard:
				house.free()
				continue
			house.use_layout(i)
			add_child(house)
			var out: PackedStringArray = []
			for slot: ItemSlot in JobHouse.slots_in(house.layout):
				var p: Vector3 = slot.global_position + Vector3.UP * 0.25
				var inside: bool = false
				for cs: CollisionShape3D in house.delivery_zone.find_children("*", "CollisionShape3D", true, false):
					var half: Vector3 = (cs.shape as BoxShape3D).size * 0.5
					inside = inside or AABB(-half, half * 2.0).has_point(cs.global_transform.affine_inverse() * p)
				if not inside:
					out.append("%s %.1v" % [slot.name, slot.global_position])
			bad += int(not out.is_empty())
			print("%s %s układ %d, strefa %s: %s" % ["OK  " if out.is_empty() else "ŹLE ", path.get_file(), i, house.zone_bounds(), ", ".join(out)])
			house.free()
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)
