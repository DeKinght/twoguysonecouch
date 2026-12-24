extends Node3D
## Przymiarka rzeczy z włamań na postaciach, z przodu i z tyłu.
## godot --path . --resolution 1500x900 res://tools/preview/heist_dress.tscn -- <katalog>

var cam: Camera3D
var out: String


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.93, 1.0)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.6, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	var x: float = 0.0
	for t: Array in [[2, "szlafmyca", 0.0], [5, "szlafmyca", 0.0], [1, "szlafmyca", -0.6], [1, "czapka_policji", null]]:      # [postać, czapka, zamach kapcia]
		for back: bool in [false, true]:
			var pd := Pedestrian.new()
			pd.id = HomeOwner.ID_BASE
			while Pedestrian.variant_for(pd.id) != int(t[0]):
				pd.id += 1
			add_child(pd)
			pd.global_position = Vector3(x, 0, 0)
			pd.rotation.y = (PI + 0.35) if not back else -0.5
			HomeOwner.wear_hat(pd, t[1])
			if t[2] != null:
				_tools(pd, t[2])
			x += 1.1
	var px: float = x
	for body: Array in [["balaclava", "headlamp", "loot_bag"], ["headlamp", "loot_bag"], ["balaclava"]]:
		for back: bool in [false, true]:
			var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
			pl.name = str(10 + int(x * 10.0))
			pl.set_multiplayer_authority(int(String(pl.name)))
			add_child(pl)
			pl.set_physics_process(false)
			pl.global_position = Vector3(x, 0.0, 0)
			pl.rotation.y = (PI + 0.35) if not back else -0.5
			pl.gear.body = body
			pl.gear._refresh()
			if body.size() == 1:
				pl.set_cuffed(true)
			x += 1.1
	for i in 40:
		await get_tree().process_frame
	await _shot("ludzie_a", Vector3(1.65, 0.85, 4.6), Vector3(1.65, 0.72, 0), 34)
	await _shot("ludzie_b", Vector3(6.05, 0.85, 4.6), Vector3(6.05, 0.72, 0), 34)
	await _shot("robotnik_a", Vector3(px + 1.65, 0.85, 4.6), Vector3(px + 1.65, 0.70, 0), 34)
	await _shot("robotnik_b", Vector3(px + 4.95, 0.85, 3.6), Vector3(px + 4.95, 0.70, 0), 30)
	for i in 8:
		await _shot("glowa_%d" % i, Vector3(i * 1.1, 1.25, 1.75), Vector3(i * 1.1, 1.12, 0), 24)
	get_tree().quit()


func _tools(pd: Pedestrian, swing: float) -> void:
	pd.hold_at = [Vector3(0.20, 0.98 + 0.34 * swing, -0.10 + 0.30 * swing), Vector3(-0.17, 0.52, -0.25)]
	pd.hold_pitch = [2.5 + 1.6 * swing, 0.45]
	var sl: Node3D = HomeOwner._model("kapec")
	var la: Node3D = HomeOwner._model("latarka")
	add_child(sl)
	add_child(la)
	get_tree().process_frame.connect(func() -> void:
		sl.global_transform = pd.grip(0) * HomeOwner.SLIPPER_GRIP
		la.global_transform = Transform3D(Basis(Vector3.UP, pd.rotation.y) * Basis(Vector3.RIGHT, -0.10), pd.grip(1).origin))


func _shot(n: String, at: Vector3, to: Vector3, fov: float) -> void:
	cam.fov = fov
	cam.global_position = at
	cam.look_at(to)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
