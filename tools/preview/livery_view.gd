extends Node3D
## Bus w okleinach. Zdjęcia do sklepu z częściami i podgląd ze wszystkich stron.
## xvfb-run godot --path . res://tools/preview/livery_view.tscn -- <katalog> [icons] [nazwa ...]
##   nazwa:kolor_kabiny:kolor_paki = z lakierem pod spodem;  zwykle: <nazwa>.png = 4 ujęcia; "icons": assets/textures/liveries/icons/<nazwa>.png (do listy w warsztacie)

const DIR: String = "res://assets/textures/liveries/livery_%s.png"
const VIEWS: Array = [[Vector3(6.2, 2.1, 5.6), 30.0], [Vector3(-7.4, 1.7, -1.4), 34.0], [Vector3(-5.2, 3.0, -6.6), 32.0], [Vector3(3.4, 6.4, 5.6), 34.0]]


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var icons: bool = "icons" in args
	args.erase("icons")
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 400) if icons else Vector2i(960, 600)
	vp.transparent_bg = icons
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0) if icons else Color(0.55, 0.62, 0.68)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 48, 0)
	sun.light_energy = 1.0
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 215, 0)
	fill.light_energy = 0.7
	vp.add_child(fill)
	var van: Van = (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate()
	van.freeze = true
	vp.add_child(van)
	van.process_mode = Node.PROCESS_MODE_DISABLED
	var style: VanStyle = van.find_children("*", "VanStyle", true, false)[0]
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	for name_: String in args:
		var p: Dictionary = UpgradeCatalog.params({})
		var c: PackedStringArray = name_.split(":")   # nazwa:kolor_kabiny:kolor_paki (lakier pod okleiną)
		name_ = c[0] + ("" if c.size() < 2 else "_" + c[1])
		p["livery"] = DIR % c[0]
		van.preview_paint(Color(c[1]) if c.size() > 1 else Color(0, 0, 0, 0), Color(c[2]) if c.size() > 2 else Color(0, 0, 0, 0))
		style.preview(p)
		var sheet := Image.create(1920, 1200, false, Image.FORMAT_RGBA8)
		for i in (1 if icons else VIEWS.size()):
			cam.fov = 23.0 if icons else VIEWS[i][1]
			cam.position = Vector3(7.6, 2.0, 5.2) if icons else VIEWS[i][0]
			cam.look_at(Vector3(0, 1.38, 0))
			for k in 3:
				await get_tree().process_frame
			var img: Image = vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			if icons:
				img = img.get_region(img.get_used_rect())
				img.resize(int(img.get_width() * 160.0 / img.get_height()), 160, Image.INTERPOLATE_LANCZOS)
				img.save_png(out.path_join(c[0] + ".png"))
			else:
				sheet.blit_rect(img, Rect2i(0, 0, 960, 600), Vector2i(i % 2 * 960, i / 2 * 600))
		if not icons:
			sheet.save_png(out.path_join(name_ + ".png"))
	get_tree().quit()
