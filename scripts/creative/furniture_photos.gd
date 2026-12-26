class_name FurniturePhotos
extends Node
## Zdjęcia mebli na kartach listy: model wczytany w tle staje w osobnej scence 3D i po jednym na klatkę dostaje zdjęcie. Gotowe
## zostają w pamięci do końca gry, więc drugi raz lista otwiera się od razu z obrazkami.

signal ready_one(model: String)

const SIDE: int = 256

static var _made: Dictionary = {}     ## model -> Texture2D

var _queue: Array[String] = []
var _view: SubViewport
var _camera: Camera3D
var _busy: bool = false


static func of(model: String) -> Texture2D:
	return _made.get(model)


## Kolejka od nowa: najpierw to, co właśnie widać.
func want(models: Array[String]) -> void:
	_queue = models.filter(func(m: String) -> bool: return not _made.has(m))


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_view = SubViewport.new()
	_view.size = Vector2i(SIDE, SIDE)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.62
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.1
	_view.add_child(sun)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)


func _process(_delta: float) -> void:
	if _busy or _queue.is_empty():
		return
	var model: String = _queue[0]
	var path: String = ItemCatalog.model_path(model)
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if ResourceLoader.load_threaded_request(path) != OK:
				_queue.pop_front()
		ResourceLoader.THREAD_LOAD_LOADED:
			_queue.pop_front()
			_shoot(model, ResourceLoader.load_threaded_get(path) as PackedScene)
		ResourceLoader.THREAD_LOAD_FAILED:
			_queue.pop_front()


func _shoot(model: String, scene: PackedScene) -> void:
	if scene == null:
		return
	_busy = true
	var node: Node3D = scene.instantiate()
	_view.add_child(node)
	var b: AABB = ItemCatalog.mesh_bounds(node, node)
	var way := Vector3(0.5, 0.42, 1.0).normalized()
	_camera.global_transform = Transform3D(Basis.looking_at(-way), b.get_center() + way * 20.0)
	var half: float = 0.01
	for i in 8:
		var p: Vector3 = _camera.global_transform.affine_inverse() * b.get_endpoint(i)
		half = maxf(half, maxf(absf(p.x), absf(p.y)))
	_camera.size = half * 2.08
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	_made[model] = ImageTexture.create_from_image(_view.get_texture().get_image())
	node.free()
	_busy = false
	ready_one.emit(model)
