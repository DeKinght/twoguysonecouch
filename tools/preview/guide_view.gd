extends Node
## Samouczek (HudGuide) w prawdziwej grze: pierwsze zlecenie nowej firmy od komputera do wypłaty, zdjęcie na każdym etapie.
## xvfb-run godot --path . --fixed-fps 60 --windowed --resolution 1280x720 --audio-driver Dummy res://tools/preview/guide_view.tscn -- <katalog> [pl]

var dir: String
var me: Player
var pc: JobComputer
var van: Van
var n: int = 0


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	Lang.use("pl" if "pl" in a else "en")
	reparent(get_tree().root)
	get_tree().current_scene = null
	_draw_3d(false)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	get_tree().change_scene_to_file(Net.level_scene)
	while get_tree().current_scene == null or Net.get_player(1) == null:
		await get_tree().process_frame
	Company.debt = maxi(Company.debt, 1000)
	Company.jobs_done = 0
	Company.career = true
	me = Net.get_player(1)
	pc = get_tree().get_first_node_in_group("job_computer") as JobComputer
	await _shot("start")
	me.global_position = pc.global_position + pc.global_basis.z * 3.0 + Vector3.DOWN * 0.7
	_look(pc.global_position)
	await _shot("komputer")
	var pick: Dictionary = {}
	for o: Dictionary in pc.offers():
		if pick.is_empty() and not o["scrap"] and JobCatalog.required_items(o).size() >= 4:
			pick = o
	pc._broadcast(0, pick["id"], 1, 7)
	while not get_tree().get_first_node_in_group("job") is JobSession or LoadingScreen.busy():
		await get_tree().process_frame
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and (v as Van).is_company_van():
			van = v as Van
	var session := get_tree().get_first_node_in_group("job") as JobSession
	var world := session.get_parent() as WorldGenerator
	await _shot("zlecenie_przyjete")
	var button: Node3D = pc.gate.get_parent().get_node("GateSwitchInside")
	me.global_position = button.global_position + button.global_basis.z * 3.5 + Vector3.DOWN * 1.2
	_look(button.global_position)
	await _shot("przelacznik")
	pc.gate.is_open = true
	_look(van.global_position + Vector3.UP)
	await _shot("brama_otwarta")
	_park(world.pickup_house)
	me.global_position = world.pickup_house.global_position.lerp(pc.global_position, 0.5) + Vector3.UP * 3.0
	_look(world.pickup_house.global_position)
	await _shot("w_drodze")
	_behind(van)
	await _shot("u_klienta_paka_zamknieta")
	van.net_door_open = true
	await _shot("u_klienta_paka_otwarta")
	var items: Array[Grabbable] = session.live_items()
	var first: Grabbable = items[0]
	me.global_position = first.global_position + Vector3(1.6, 0.2, 0.0)
	_look(first.global_position)
	await _shot("rzecz")
	for i in items.size():
		items[i].freeze = true
		items[i].global_position = van.to_global(Vector3(0.0, 1.5, -0.4 * Van.S + i * 0.05))
	_behind(van)
	await _shot("zaladowane_paka_otwarta")
	van.net_door_open = false
	await _shot("zaladowane")
	_park(world.destination_house, items)
	_behind(van)
	await _shot("nowy_dom")
	van.net_door_open = true
	await _shot("nowy_dom_paka_otwarta")
	session.set_physics_process(false)
	session.delivered_count = session.total_count
	await _shot("dowiezione")
	me.global_position = button.global_position + button.global_basis.z * 3.5 + Vector3.DOWN * 1.2
	_look(button.global_position)
	await _shot("w_siedzibie_brama_otwarta")
	pc.gate.is_open = false
	me.global_position = pc.global_position + pc.global_basis.z * 3.0 + Vector3.DOWN * 0.7
	_look(pc.global_position)
	await _shot("rozliczenie")
	Company.jobs_done = 1
	await _shot("po_rozliczeniu")
	get_tree().quit()


## Bus staje na ulicy przed domem, tyłem do drzwi, razem z ładunkiem.
func _park(house: JobHouse, cargo: Array[Grabbable] = []) -> void:
	var from: Transform3D = van.global_transform
	van.freeze = true
	van.global_transform = Transform3D(Basis(Vector3.UP, house.global_rotation.y + PI), house.to_global(Vector3(0, 0.6, -13.0)))
	for item: Grabbable in cargo:
		item.global_transform = van.global_transform * from.affine_inverse() * item.global_transform


func _behind(v: Van) -> void:
	me.global_position = v.to_global(Vector3(1.6, 0.4, Van.CARGO_BACK_U * Van.S - 4.0))
	_look(v.to_global(Vector3(0, 1.2, Van.CARGO_BACK_U * Van.S)))


func _look(at: Vector3) -> void:
	var to: Vector3 = at - (me.global_position + Vector3.UP * 1.4)
	me.rotation.y = atan2(-to.x, -to.z)
	me._pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.2)
	me.head.rotation.x = me._pitch
	me.velocity = Vector3.ZERO


## Klatki rysują się tylko do zdjęć: bez karty graficznej to trwa najdłużej. Działa z --fixed-fps.
func _draw_3d(on: bool) -> void:
	RenderingServer.render_loop_enabled = on


func _shot(id: String) -> void:
	_draw_3d(false)
	for i in 170:                      # ptaszek przy poprzednim kroku musi zniknąć
		await get_tree().process_frame
	_draw_3d(true)
	for i in 5:
		await RenderingServer.frame_post_draw
	n += 1
	get_viewport().get_texture().get_image().save_jpg(dir.path_join("%02d_%s.jpg" % [n, id]), 0.9)
	print("zdjęcie %d: %s" % [n, id])
	_draw_3d(false)
