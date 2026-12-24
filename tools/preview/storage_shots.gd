extends Node3D
## Zdjęcia szuflad i paska z podpowiedzią oczami gracza.
## godot --path . --resolution 1200x750 res://tools/preview/storage_shots.tscn -- <katalog> <scena domu> <węzeł mebla albo @dom>:<część>:<rodzaj> ...

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	RenderTuning.apply_mood(self)
	$DynamicResolution.free()
	var house: JobHouse = (load(args.pop_front()) as PackedScene).instantiate()
	house.use_layout(0)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var items: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
		it["slot"] = house.slot_path(s)
		it["node"] = String(s.name)
		items.append(it)
	var loot: Array = []
	for a: String in args:
		var b: PackedStringArray = a.split(":")
		loot.append({"node": "loot_%d" % loot.size(), "kind": b[2], "name": LootCatalog.info(b[2])["name"], "value": 120, "mass": 0.3, "durability": 60.0,
				"on": b[0], "in": int(b[1]), "off": Vector2.ZERO, "yaw": 0.2})
	house.spawn_items({"items": items})
	house.spawn_loot({"items": items, "loot": loot})
	var tracker := LootTracker.new()
	tracker.setup(house.loot)
	add_child(tracker)
	var player: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.name = "1"
	add_child(player)
	Net.players[1] = player
	player.set_physics_process(false)
	for i in house.loot.size():
		var it: Grabbable = house.loot[i]
		var st: Storage = it.stowed
		var p: Storage.Part = st.parts[it.stow_part]
		var face: Vector3 = p.node.global_basis * p.out
		var front: Vector3 = p.node.global_transform * p.box.get_center()
		for step in 2:
			var eye: Vector3 = front + face * 1.35 + face.cross(Vector3.UP) * 0.30 + Vector3.UP * clampf(1.55 - (front.y - house.global_position.y), 0.55, 0.75)
			var look: Vector3 = front if step == 0 else it.global_position
			if step == 1:
				eye = it.global_position + face * 0.75 + face.cross(Vector3.UP) * 0.12
				eye.y = maxf(it.global_position.y + 0.75, front.y + 0.8)
			player.global_position = eye - Vector3.UP * player.camera.position.y
			await get_tree().process_frame
			player.camera.top_level = true
			player.camera.global_position = eye
			player.camera.look_at(look)
			for k in 12:
				player.camera.look_at(look)
				await get_tree().physics_frame
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out.path_join("%d_%s_%d.png" % [i, it.loot, step]))
			st.aimed = it.stow_part
			st.server_set(1 << it.stow_part if step == 0 else 0)
			await get_tree().create_timer(0.7).timeout
	get_tree().quit()
