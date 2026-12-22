extends Node3D
## Zdjęcia drzew do dalekiego lasu: każde drzewo z boku, bez światła, na przezroczystym tle -> atlas 4 x 2.
## godot --path . --windowed --resolution 640x360 res://tools/preview/tree_impostors.tscn -- <plik.png>
## Potem tools/textures/far_trees.py (dosuwa kolor pod przezroczyste krawędzie).

const LIST: Array[String] = ["drzewo_swierk", "drzewo_swierk", "drzewo_sosna", "drzewo_dab", "drzewo_klon", "drzewo_lipa", "drzewo_brzoza", "drzewo_topola"]
const PX: int = 512


func _ready() -> void:
	var names: Array = []
	for n: String in LIST:
		names.append(n)
	print("drzewa: ", names)
	var vp := SubViewport.new()
	vp.size = Vector2i(PX * 4, PX * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0
	cam.position = Vector3(2.0, 1.0, 50.0)
	vp.add_child(cam)
	cam.make_current()
	for i in 8:
		var b: AABB = CityDecorCatalog.box(names[i])
		var w: float = maxf(maxf(absf(b.position.x), absf(b.end.x)), maxf(absf(b.position.z), absf(b.end.z))) * 2.0
		var s: float = 0.98 / maxf(b.end.y, w)
		var node: Node3D = (load(CityDecorCatalog.path(names[i])) as PackedScene).instantiate()
		node.scale = Vector3.ONE * s
		node.rotation.y = i * 1.3
		node.position = Vector3(i % 4 + 0.5, 1.0 - floorf(i / 4.0) + 0.005, 0)
		vp.add_child(node)
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = CityDecorCatalog.material(CityDecorCatalog.path(names[i]))
			mi.set_instance_shader_parameter("look", Vector4(i, 0, 0, i))
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
