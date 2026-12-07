class_name SelfiePhoto
extends TextureRect
## Selfie klienta do opinii: model przechodnia (Pedestrian.VARIANTS) z bliska, z ręką wyciągniętą
## do telefonu, lekko przekrzywiony kadr, tło (ściana z oknem + niebo) z ziarna `look`.
## Renderowane raz w osobnym świecie (SubViewport), potem zwykła tekstura - w pamięci podręcznej
## (ta sama osoba = to samo zdjęcie).

const SIZE: int = 256
const WALLS: Array[Color] = [Color("e9c46a"), Color("8ecae6"), Color("f4a261"), Color("b5e48c"),
		Color("cdb4db"), Color("ffafcc"), Color("adb5bd"), Color("90be6d")]

static var _cache: Dictionary = {}

var variant: int = 0
var look: int = 1


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key: String = "%d_%d" % [variant, look]
	if _cache.has(key):
		texture = _cache[key]
		return
	_render(key)


func _render(key: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = look
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.55, 0.9)
	sky_mat.sky_horizon_color = Color(0.8, 0.85, 0.95)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, rng.randf_range(150.0, 210.0), 0.0)
	sun.light_energy = 1.3
	vp.add_child(sun)

	# Tło: ściana z oknem (za postacią - kamera patrzy w +Z).
	var wall_col: Color = WALLS[rng.randi_range(0, WALLS.size() - 1)]
	var wall_x: float = rng.randf_range(-1.2, 0.6)
	_box(vp, Vector3(wall_x, 1.1, 1.6), Vector3(3.0, 2.2, 0.1), wall_col)
	_box(vp, Vector3(wall_x + rng.randf_range(-0.5, 0.5), 1.35, 1.54), Vector3(0.7, 0.8, 0.02), Color(0.75, 0.88, 1.0))

	var model: Node3D = Pedestrian.make_visual(variant)
	vp.add_child(model)
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.play(Pedestrian.CLIP_IDLE)
	ap.seek(rng.randf_range(0.0, 8.0), true)
	Pedestrian.fix_pose(sk, 1.0, variant)
	ap.active = false  # zostaje ta poza (ręka do telefonu ustawiona niżej)

	var head_b: int = sk.find_bone("mixamorig_Head")
	var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(head_b).origin if head_b >= 0 \
			else Vector3(0, 1.25, 0)
	var side: float = rng.randf_range(0.12, 0.26) * (1.0 if rng.randf() < 0.5 else -1.0)
	var cam := Camera3D.new()
	cam.fov = 58.0
	vp.add_child(cam)
	# Ziomek ma czapkę z daszkiem - kamera niżej, żeby było widać oczy.
	var up: float = rng.randf_range(-0.12, -0.06) if variant == 0 else rng.randf_range(0.1, 0.18)
	cam.position = head + Vector3(side, up, -0.62)
	cam.look_at(head + Vector3(0.0, 0.05 if variant == 0 else -0.02, 0.0))
	cam.rotate_object_local(Vector3.BACK, deg_to_rad(rng.randf_range(4.0, 12.0) * signf(side)))
	cam.current = true
	_arm_to_phone(sk, cam.global_position, side)

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img: Image = vp.get_texture().get_image()
	if img != null and not img.is_empty():
		var tex := ImageTexture.create_from_image(img)
		_cache[key] = tex
		texture = tex
	vp.queue_free()


## Ręka po stronie kamery wyciągnięta w jej stronę (trzyma telefon, poza kadrem).
func _arm_to_phone(sk: Skeleton3D, cam_pos: Vector3, side: float) -> void:
	# Model patrzy w -Z, kamera przed nim; prawa strona postaci to +X.
	var arm: String = "Right" if side > 0.0 else "Left"
	var ia: int = sk.find_bone("mixamorig_%sArm" % arm)
	var ib: int = sk.find_bone("mixamorig_%sForeArm" % arm)
	var ic: int = sk.find_bone("mixamorig_%sHand" % arm)
	if ia < 0 or ib < 0 or ic < 0:
		return
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var target: Vector3 = to_sk * (cam_pos + Vector3(signf(side) * 0.22, -0.28, 0.05))
	for pair: Array in [[ia, ib], [ib, ic]]:
		var a: Vector3 = sk.get_bone_global_pose(pair[0]).origin
		var b: Vector3 = sk.get_bone_global_pose(pair[1]).origin
		var q := Quaternion((b - a).normalized(), (target - a).normalized())
		Pedestrian._rotate_global(sk, pair[0], Basis(q))


func _box(parent: Node, pos: Vector3, box_size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
