extends Node3D
## Magnes na złomowisku z różnymi zestawami rzeczy (wysokie, długie, na boku): wszystko, co podniósł, ma trafić na taśmę i do zgniatarki.
## godot --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/preview/crane_check.tscn [-- <katalog na zdjęcia, wtedy z oknem>]

const SETS: Array = [["m_lampa", "m_krzeslo", "m_wazon"], ["m_lodowka", "m_pralka", "pudlo"], ["m_kanapa", "telewizor_stary", "m_krzeslo"], ["m_automat", "m_wazon", "pudlo"],
	["m_drukarka", "m_jednorozec", "m_lampa"], ["m_kanapa"], ["m_lodowka", "m_lodowka"]]


func _ready() -> void:
	seed(4)
	var out: String = "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var yard := (load("res://scenes/houses/zlomowisko.tscn") as PackedScene).instantiate() as JobHouse
	yard.use_layout(0)
	add_child(yard)
	var crane := yard.get_node("Shell/Zuraw") as MagnetCrane
	var cam := Camera3D.new()
	if out != "":
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 30, 0)
		add_child(sun)
		add_child(cam)
		cam.fov = 62.0
		cam.look_at_from_position(Vector3(-1.2, 3.4, -2.6), Vector3(2.4, 1.0, 2.1))
		cam.make_current()
		RenderingServer.render_loop_enabled = false       # rysujemy tylko klatki ze zdjęciem; wymaga --fixed-fps
	var part: int = int(OS.get_environment("CZESC")) if OS.has_environment("CZESC") else -1      # 0-2: tylko co trzeci zestaw, żeby puścić części naraz
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	await _wait(1.0)
	var bad: int = 0
	var all: int = 0
	for round_ in SETS.size() * 2:
		if part >= 0 and round_ % 3 != part:
			continue
		var kinds: Array = SETS[round_ % SETS.size()]
		var tipped: bool = round_ >= SETS.size()
		var its: Array = []
		for i in kinds.size():
			var it: Dictionary = ItemCatalog.roll_item(kinds[i], rng, [])
			var g: Grabbable = (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate()
			g.model = load(ItemCatalog.model_path(it["model"]))
			g.model_scale = ItemCatalog.model_scale(it["model"])
			g.item_name = it["name"]
			g.mass = it["mass"]
			g.value = it["value"]
			g.durability = it["durability"]
			add_child(g)
			var turn := Basis(Vector3.UP, rng.randf() * TAU) * (Basis(Vector3.RIGHT, PI * 0.5) if tipped else Basis())
			var tall: float = (Transform3D(turn, Vector3.ZERO) * AABB(-g.size * 0.5, g.size)).size.y
			var side: Vector3 = Vector3.ZERO if kinds.size() == 1 else Vector3(cos(TAU * i / kinds.size()), 0, sin(TAU * i / kinds.size())) * 0.62
			g.global_transform = Transform3D(turn, crane.zone + side + Vector3.UP * (tall * 0.5 + 0.03))
			its.append(g)
		await _wait(1.6)
		var mine: Array = crane.load_in_zone()
		var names: Array = mine.map(func(g: Grabbable) -> String: return g.item_name)
		all += mine.size()
		crane.ask()
		if out != "":
			for k in mine.size():
				while crane._drops.is_empty() or crane._t < crane._m[3] + crane._drops[k] - 0.1:
					await get_tree().physics_frame
				RenderingServer.render_loop_enabled = true
				for f in 3:
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				get_viewport().get_texture().get_image().save_jpg(out.path_join("%02d_%d.jpg" % [round_, k]), 0.9)
		for k in 80:                     # do 20 s, ale nie dłużej, niż trzeba
			await _wait(0.25)
			if crane.busy <= 0.0 and not mine.any(func(g: Variant) -> bool: return is_instance_valid(g) and not (g as Grabbable).is_queued_for_deletion()):
				break
		var lost: Array = []
		for g: Variant in mine:
			if is_instance_valid(g) and not (g as Grabbable).is_queued_for_deletion():
				lost.append("%s (%.1v)" % [(g as Grabbable).item_name, yard.to_local((g as Grabbable).global_position)])
		bad += lost.size()
		print("%s  %s%s%s" % ["OK" if lost.is_empty() else "ŹLE", names, ", na boku" if tipped else "", "" if lost.is_empty() else ": poza zgniatarką %s" % [lost]])
		for g: Variant in its:
			if is_instance_valid(g):
				(g as Node).queue_free()
		await _wait(0.5)
	print("KONIEC: nie dojechało %d z %d" % [bad, all])
	get_tree().quit(mini(bad, 1))


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
