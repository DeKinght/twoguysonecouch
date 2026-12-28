extends Node3D
## Zdjęcia billboardów i tabliczek w wygenerowanym mieście: przy drodze, na dachach, na skrzyżowaniach, znaki z bliska.
## godot --path . --fixed-fps 60 --windowed --resolution 1280x720 res://tools/preview/billboard_view.tscn -- <katalog> <ziarno> [ujęcie ...]
## Ujęcia: droga, droga_blisko, tyl, dach, dach2-4, rog, rog_ulica, uwaga, gazety, tablica

var gen: WorldGenerator
var cam := Camera3D.new()
var out: String


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false     # rysujemy tylko klatki do zdjęć (potrzebne --fixed-fps 60)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)
	if has_node("DynamicResolution"):
		$DynamicResolution.free()
	add_child(cam)
	cam.far = 700.0
	cam.fov = 60.0
	cam.make_current()
	gen = WorldGenerator.new()
	gen.free_roam = true
	add_child(gen)
	gen.generate(int(args[1]))
	var want: Array = Array(args.slice(2)) if args.size() > 2 else ["droga", "droga_blisko", "tyl", "dach", "dach2", "rog", "rog_ulica", "uwaga", "gazety", "tablica"]
	for w: String in want:
		match w:
			"droga": _look("billboard", 0, Vector3(5.5, 1.7, 15.0), Vector3(0, 4.6, 0))
			"droga_blisko": _look("billboard", 1, Vector3(-1.2, 1.8, 9.0), Vector3(0, 5.4, 0))
			"tyl": _look("billboard", 2, Vector3(5.0, 2.0, -9.0), Vector3(0, 4.4, 0))
			"dach": _look("billboard_dach", 0, Vector3(3.0, 0.5, 12.0), Vector3(0, 1.4, 0))
			"dach2": _look("billboard_dach", 14, Vector3(3.0, -INF, 12.0), Vector3(0, 0.0, 0))
			"dach3": _look("billboard_dach", 5, Vector3(-3.5, -INF, 13.5), Vector3(0, 0.0, 0))
			"dach4": _look("billboard_dach", 20, Vector3(3.0, -INF, 13.5), Vector3(0, 0.0, 0))
			"rog": _look("znak_ulica", 14, Vector3(1.05, 1.75, 1.75), Vector3(0, 2.14, 0))
			"rog_ulica": _look("znak_ulica", 30, Vector3(-5.5, 1.7, 9.5), Vector3(0, 2.0, 0))
			"uwaga": _look("znak_uwaga", 3, Vector3(0.5, 1.7, 2.4), Vector3(0, 2.0, 0))
			"gazety": _look("gazetomat", 1, Vector3(0.4, 1.4, 1.7), Vector3(0, 0.75, 0))
			"tablica": _look("potykacz_a", 1, Vector3(0.4, 1.3, 1.6), Vector3(0, 0.6, 0))
		await _shot(w)
	get_tree().quit()


## Kamera w układzie `n`-tej rzeczy o tej nazwie; y = -INF: wysokość oczu na ulicy.
func _look(thing: String, n: int, from: Vector3, to: Vector3) -> void:
	var all: Array = gen.decor.placed.filter(func(d: Array) -> bool: return d[0] == thing)
	if all.is_empty():
		print("nie ma: ", thing)
		return
	var t: Transform3D = all[n % all.size()][1]
	var base: Vector3 = gen.on_ground(t.origin)
	var at: Vector3 = base + t.basis.orthonormalized() * Vector3(from.x, 0.0, from.z)
	at.y = gen.ground_y(at) + 1.7 if from.y == -INF else base.y + from.y
	cam.position = at
	cam.look_at(base + t.basis.orthonormalized() * to)


func _shot(shot_name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(shot_name + ".png"))
	RenderingServer.render_loop_enabled = false
	print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, shot_name])
