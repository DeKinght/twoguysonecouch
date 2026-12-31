class_name ClientPhoto
extends TextureRect
## Zdjęcie profilowe klienta (karta zlecenia, opinie): głowa i ramiona modelu przechodnia (Pedestrian.VARIANTS)
## na gładkim tle. Renderowane raz w osobnym świecie (SubViewport), potem zwykła tekstura w pamięci podręcznej.
## `look` (z ziarna klienta) daje kolory postaci (PedLook), obrót i kolor tła, `tint` narzuca kolor tła.

const SIZE: int = 256
const RENDER: int = 768
const BACKS: Array[Color] = [Color("e8b04a"), Color("5fb0d9"), Color("ee8f5b"), Color("86c47c"), Color("a88fd6"), Color("e889a8")]
## Kadr: ile wysokości głowy (czubek - podstawa czaszki) mieści bok zdjęcia i ile wolnego jest nad czubkiem.
const FRAME: float = 1.75
const HEADROOM: float = 0.1
const CAP_TILT: float = -7.0

## Tyle gotowych zdjęć pamiętamy (każdy klient wygląda inaczej), najstarsze wypadają.
const CACHE_MAX: int = 80

static var _cache: Dictionary = {}
static var _painter: ClientPhoto  ## kto teraz robi zdjęcie - po jednym naraz, żeby lista opinii nie przycięła gry

var variant: int = 0
var look: int = 1
var tint: Color = Color.TRANSPARENT


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var back: Color = tint if tint.a > 0.0 else BACKS[posmod(look, BACKS.size())]
	var turn: int = posmod(look / 7, 4)
	var key: String = "%s_%d_%s" % [PedLook.key(variant, look), turn, back.to_html()]
	if _cache.has(key):
		texture = _cache[key]
		return
	_render(key, back, [-20.0, -11.0, 11.0, 20.0][turn])


## Czy jakieś zdjęcie właśnie się robi (komputer czeka na nie pod ekranem wczytywania).
static func busy() -> bool:
	return is_instance_valid(_painter)


func _exit_tree() -> void:
	if _painter == self:
		_painter = null


func _render(key: String, back: Color, yaw: float) -> void:
	while is_instance_valid(_painter):
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if _cache.has(key):
			texture = _cache[key]
			return
	_painter = self
	# Model postaci, której jeszcze nie było, wczytuje się w tle (wprost zatrzymywał grę na 0,1 s).
	if not Pedestrian._scenes.has(variant):
		var path: String = Pedestrian.VARIANTS[variant]["scene"]
		if ResourceLoader.load_threaded_request(path) == OK:
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
				if not is_inside_tree():
					return
			var scene := ResourceLoader.load_threaded_get(path) as PackedScene
			if scene != null:
				Pedestrian._scenes[variant] = scene
	var vp := SubViewport.new()
	vp.size = Vector2i(RENDER, RENDER)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.86, 1.0)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# Główne światło z góry z boku, z tyłu kontra w kolorze tła. Postać patrzy w -Z.
	# Ziomek ma czapkę po nos (model nie ma oczu): niższe światło i lekko zadarta głowa, żeby daszek nie zacieniał twarzy.
	# Mafiozo w fedorze: też niżej, bo rondo robi cień na oczy.
	var cap: bool = variant == 0
	var brim: bool = PedLook.NAMES[variant] in PedLook.HATS
	_light(vp, Vector3(-14.0 if cap else (-16.0 if brim else -38.0), 180.0 - signf(yaw) * 38.0, 0.0), Color(1.0, 0.95, 0.87), 0.95, true)
	_light(vp, Vector3(-20.0, signf(yaw) * 35.0, 0.0), back.lerp(Color.WHITE, 0.5), 0.9, false)

	var model: Node3D = Pedestrian.make_visual(variant)
	vp.add_child(model)
	model.rotation.y += deg_to_rad(yaw)
	PedLook.apply(model, variant, look)
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.play(Pedestrian.CLIP_IDLE)
	ap.seek(1.0, true)
	Pedestrian.fix_pose(sk, 1.0, variant)
	ap.active = false
	if cap:
		var neck: int = sk.find_bone("mixamorig_Head")
		Pedestrian._rotate_global(sk, neck, Basis(Vector3.RIGHT, deg_to_rad(CAP_TILT)))

	var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 24.0
	cam.position = head + Vector3(0.0, -0.12 if cap else 0.12, -2.6)
	cam.look_at(head + Vector3(0.0, 0.08, 0.0))
	cam.current = true

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if _painter == self:
		_painter = null
	if not is_instance_valid(vp):
		return
	var img: Image = vp.get_texture().get_image()
	var base: Vector2 = cam.unproject_position(head)
	vp.queue_free()
	if img == null or img.is_empty() or img.get_used_rect().size.y == 0:
		return
	# Kadr liczony od czubka tego, co widać - mieszczą się i czapka, i kok.
	var top: float = img.get_used_rect().position.y
	var side: int = roundi((base.y - top) * FRAME)
	var shot: Image = img.get_region(Rect2i(roundi(base.x - side * 0.5), roundi(top - side * HEADROOM), side, side))
	shot.convert(Image.FORMAT_RGBA8)
	shot.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var g := Gradient.new()
	g.colors = PackedColorArray([back.lerp(Color.WHITE, 0.55), back])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = SIZE
	gt.height = SIZE
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.4)
	gt.fill_to = Vector2(1.1, 1.0)
	var out: Image = gt.get_image()
	out.convert(Image.FORMAT_RGBA8)
	out.blend_rect(shot, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	out.generate_mipmaps()
	while _cache.size() >= CACHE_MAX:
		_cache.erase(_cache.keys()[0])
	_cache[key] = ImageTexture.create_from_image(out)
	texture = _cache[key]


func _light(vp: Node, degrees: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = degrees
	l.light_color = color
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.directional_shadow_max_distance = 6.0
	vp.add_child(l)
