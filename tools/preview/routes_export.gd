extends Node3D
## Krok 1 z tools/furniture/doors.py: przez które drzwi prowadzi droga z ulicy do każdego miejsca na mebel.

func _ready() -> void:
	var out: Dictionary = {}
	for path: String in JobBoard.house_paths():
		var house := (load(path) as PackedScene).instantiate() as JobHouse
		house.use_layout(0)
		add_child(house)
		for i in 3:
			await get_tree().physics_frame
		var nav := HouseNav.new()
		nav.build(house)
		for i in 120:
			await get_tree().physics_frame
			if NavigationServer3D.map_get_path(nav.map, Vector3(0, 0, -7), Vector3(0, 0, -6), true).size() > 0:
				break
		var doors: Array = []
		for d: Node in house.find_children("*", "", true, false):
			if d is Door and (d as Door).panel_size.z > 0.0:
				var door := d as Door
				doors.append([String(door.name), door.global_transform * Vector3(0, 0, signf(door.panel_offset.z) * door.panel_size.z * 0.5), door.panel_size])
		var slots: Dictionary = {}
		for slot: ItemSlot in JobHouse.slots_in(house.layout):
			var way: PackedVector3Array = NavigationServer3D.map_get_path(nav.map, Vector3(0, 0, -7), slot.global_position, true)
			var used: Array = []
			for d: Array in doors:
				for i in way.size() - 1:
					var p: Vector3 = Geometry3D.get_closest_point_to_segment(d[1], way[i], way[i + 1])
					if Vector2(p.x - d[1].x, p.z - d[1].z).length() < 0.4 and absf(p.y - d[1].y) < 1.0:
						used.append([d[0], d[2].z, d[2].y])
						break
			slots[String(slot.name)] = {"kind": slot.kind, "only": slot.only_models, "doors": used, "models": ItemCatalog.models_for(slot.kind, slot.only_models)}
		out[path.get_file().get_basename()] = slots
		nav.free_rids()
		house.free()
	FileAccess.open(OS.get_cmdline_user_args()[0].path_join("routes.json"), FileAccess.WRITE).store_string(JSON.stringify(out))
	print("Domów: ", out.size())
	get_tree().quit()
