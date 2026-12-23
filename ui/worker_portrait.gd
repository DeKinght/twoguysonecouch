class_name WorkerPortrait
extends Control
## Głowa robotnika w stroju gracza (lista ekipy w lobby). Rysuje się raz, po każdej zmianie wyglądu od nowa.

const INK := Color("2b1a10")

var peer_id: int = 1
var _model: CharacterModel
var _view: SubViewport


func _init() -> void:
	custom_minimum_size = Vector2(76, 76)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(152, 152)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.86, 1.0)
	env.environment.ambient_light_energy = 0.55
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -35, 0)
	_view.add_child(sun)
	_model = CharacterModel.new()
	_view.add_child(_model)
	_model.setup(CharacterModel.MAIN_VARIANT)
	_model.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
	_model.rotation.y = PI + 0.35
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.66
	cam.position = Vector3(0, 1.17, 3)
	_view.add_child(cam)
	Net.looks_changed.connect(_wear)
	_wear()


func _wear() -> void:
	_model.set_outfit(WorkerLook.outfit(Net.look_of(peer_id)))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await get_tree().create_timer(0.3).timeout  # aż animacja i materiały będą gotowe
	if is_inside_tree():
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = UITheme.player_color(peer_id)
	box.border_color = INK
	box.set_border_width_all(4)
	box.set_corner_radius_all(18)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_texture_rect(_view.get_texture(), Rect2(Vector2(5, 5), size - Vector2(10, 10)), false)
