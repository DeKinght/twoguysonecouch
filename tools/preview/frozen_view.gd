extends Node3D
## Podgląd zamrożonych z chłodni: osiem losowań obok siebie -> <plik.png>. godot res://tools/preview/frozen_view.tscn -- <plik.png>

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.70, 0.82, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.9, 1)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 150, 0)
	add_child(sun)
	var names: Array[String] = []
	for i in 16:
		var f := FrozenWorker.new()
		f.key = i
		add_child(f)
		f.position = Vector3((i % 8 - 3.5) * 1.35, -2.1 * float(i / 8), 0)
		names.append(f.who)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, -0.05, -10.2)
	cam.rotation_degrees.y = 180
	cam.fov = 26
	cam.make_current()
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("W LODZIE: ", ", ".join(names))
	get_tree().quit()
