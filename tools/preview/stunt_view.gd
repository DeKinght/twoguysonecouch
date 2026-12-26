extends Node
## Zdjęcia HUD-u z numerami, combo i zakładami (mała mapa, bez miasta).
## godot --path . --windowed --resolution 1280x720 res://tools/preview/stunt_view.tscn -- <katalog> <port>

var dir: String


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	Net.host_game(int(a[1]))
	Net.level_scene = "res://scenes/levels/test_room.tscn"
	Net.start_game()
	await _frames(60)
	var level: Node = get_tree().current_scene
	var me: Player = Net.get_player(1)
	var item := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	item.model = load(ItemCatalog.model_path("sofa_brown"))
	item.model_scale = ItemCatalog.model_scale("sofa_brown")
	item.item_name = "Kanapa"
	item.mass = 28.0
	item.value = 900.0
	item.required = true
	item.durability = 12.0      # plakietka KRUCHE
	level.add_child(item)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(JobBoard.generate(3)[0], null, [item])
	var stunts := StuntWatch.new()
	stunts.name = "Stunts"
	stunts.setup(session.job, 1)
	session.add_child(stunts)
	level.add_child(session)
	stunts.dares.assign(["baskets", "combo", "tidy"])
	me.rotation.y += PI
	await _frames(5)
	item.freeze = false
	item.global_position = me.global_position - me.global_basis.z * 2.0 + Vector3.UP * 0.9
	me.grabber._begin_grab(item, item.global_position)
	Input.action_press("grab")
	await _frames(20)
	Input.action_press("rotate")
	for k in 14:
		me.grabber.turn_held(Vector2(28.0, 6.0), 0.0025)
		await _frames(2)
	await _shot("obrot")
	Input.action_release("rotate")
	me.head.rotation.x = 0.25
	Input.action_press("throw")
	await _frames(35)
	print("trzyma: ", me.grabber.held, " zamach ", me.grabber.charge)
	await _shot("zamach")
	Input.action_release("throw")
	Input.action_release("grab")
	for k in 3:
		stunts._trick(["basket", "throw", "basket"][k], 1, null, 6.0)
		await _frames(26)
	await _shot("combo")
	stunts._trick("basket", 1, null, 0.0, 9)
	await _frames(12)
	await _shot("zaklad")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
