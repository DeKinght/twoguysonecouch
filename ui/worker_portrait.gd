class_name WorkerPortrait
extends Control
## Głowa robotnika w stroju gracza (lista ekipy w lobby). Rysuje się raz, po każdej zmianie wyglądu od nowa.

var peer_id: int = 1
var _model: CharacterModel
var _view: SubViewport


func _init() -> void:
	custom_minimum_size = Vector2(88, 88)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i.ONE * int(maxf(custom_minimum_size.x, 88.0) * 2.0)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_8X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.75
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-18, -28, 0)  # nisko, żeby rondo kasku nie chowało twarzy w cieniu
	sun.light_energy = 0.9
	_view.add_child(sun)
	_model = CharacterModel.new()
	_view.add_child(_model)
	_model.setup(CharacterModel.MAIN_VARIANT)
	_model.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
	_model.rotation.y = PI + 0.28
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.6
	cam.position = Vector3(0, 1.09, 3)
	_view.add_child(cam)
	Net.looks_changed.connect(_wear)
	_wear()


func _wear() -> void:
	if not is_inside_tree():
		return  # kolega dołącza, a host właśnie wychodzi z menu
	_model.set_outfit(WorkerLook.outfit(Net.look_of(peer_id)))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await get_tree().create_timer(0.3).timeout  # aż animacja i materiały będą gotowe
	if is_inside_tree():
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Odbitka w białej ramce, w tle ściana w kolorze gracza z miękkim światłem za głową.
func _draw() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("fffdf8")
	frame.set_corner_radius_all(7)
	frame.shadow_color = Color(0.12, 0.07, 0.03, 0.38)
	frame.shadow_size = 5
	frame.shadow_offset = Vector2(1, 3)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	var color: Color = UITheme.player_color(peer_id).lerp(Color("6a5a78"), 0.32)
	var r := Rect2(Vector2(6, 6), size - Vector2(12, 12))
	var inside: PackedVector2Array = _rounded(r, 4.0)
	draw_colored_polygon(inside, color.darkened(0.12))
	for i in 9:
		var glow: PackedVector2Array = PackedVector2Array()
		for k in 40:
			glow.append(Vector2(size.x * 0.5, size.y * 0.46) + Vector2.from_angle(k * TAU / 40.0) * size.x * (0.62 - i * 0.06))
		for part: PackedVector2Array in Geometry2D.intersect_polygons(glow, inside):
			draw_colored_polygon(part, Color(color.lightened(0.45), 0.10))
	var uvs := PackedVector2Array()
	for p: Vector2 in inside:
		uvs.append((p - r.position) / r.size)
	draw_colored_polygon(inside, Color.WHITE, uvs, _view.get_texture())


static func _rounded(r: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners: Array = [r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius),
		r.position + Vector2(radius, radius), Vector2(r.end.x - radius, r.position.y + radius)]
	for i in 4:
		for k in 7:
			out.append(corners[i] + Vector2.from_angle((i + k / 6.0) * PI * 0.5) * radius)
	return out
