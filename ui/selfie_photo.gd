class_name SelfiePhoto
extends TextureRect
## Selfie klienta do opinii: model przechodnia (Pedestrian.VARIANTS) z bliska, z ręką wyciągniętą
## do telefonu, lekko przekrzywiony kadr, tło (ściana z oknem + niebo) z ziarna `look`.
## Renderowane raz w osobnym świecie (SubViewport), potem zwykła tekstura - w pamięci podręcznej
## (ta sama osoba = to samo zdjęcie).
## Na karcie zlecenia: nie selfie, tylko fotka "jak stary na wakacjach" - ktoś pstryka z przodu,
## krzywo (albo selfie, wtedy gest robi wolna ręka); `room` = w mieszkaniu między kartonami (`boxes` sztuk), gest `pose` (ClientPersona.job_mood):
## head (ręce na głowie), facepalm, fist (ręce w górę), hips (ręce na biodrach), point (grozi
## palcem), wave (macha, druga ręka na biodrze). "" = selfie z telefonem (opinie).

const SIZE: int = 256
const WALLS: Array[Color] = [Color("e9c46a"), Color("8ecae6"), Color("f4a261"), Color("b5e48c"),
		Color("cdb4db"), Color("ffafcc"), Color("adb5bd"), Color("90be6d")]

static var _cache: Dictionary = {}

var variant: int = 0
var look: int = 1
var pose: String = ""
var room: bool = false
var boxes: int = 0
var render_size: Vector2i = Vector2i(SIZE, SIZE)


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key: String = "%d_%d_%s_%s_%d_%v" % [variant, look, pose, room, boxes, render_size]
	if _cache.has(key):
		texture = _cache[key]
		return
	_render(key)


func _render(key: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = look
	var vp := SubViewport.new()
	vp.size = render_size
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

	# Tło (za postacią - kamera patrzy w +Z): ściana z oknem na dworze albo pokój z kartonami.
	var wall_col: Color = WALLS[rng.randi_range(0, WALLS.size() - 1)]
	if room:
		_build_room(vp, rng, wall_col)
	else:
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
	vp.add_child(cam)
	# Ziomek ma czapkę z daszkiem - kamera niżej, żeby było widać oczy.
	var up: float = rng.randf_range(-0.12, -0.06) if variant == 0 else rng.randf_range(0.1, 0.18)
	# Z gestem: pół na pół selfie (wolna ręka robi gest) albo fotka "jak stary na wakacjach".
	var selfie: bool = pose == "" or (pose != "hips" and rng.randf() < 0.5)
	if selfie:
		# Selfie: z bliska, ręka do telefonu (poza kadrem, w dolnym rogu).
		cam.fov = 58.0 if pose == "" else 68.0
		cam.position = head + Vector3(side, up, -0.62 if pose == "" else -0.72)
		cam.look_at(head + Vector3(0.0, 0.05 if variant == 0 else -0.02, 0.0))
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(rng.randf_range(4.0, 12.0) * signf(side)))
		cam.current = true
		_arm_to_phone(sk, cam.global_position, side)
		if pose != "":
			_gesture(sk, head, rng, signf(side))
	else:
		# Ktoś pstryka z przodu, krzywo, od pasa w górę.
		cam.fov = 50.0
		var dist: float = 1.1 if variant == 0 else 1.3
		cam.position = head + Vector3(side * 1.3, up - 0.2, -dist)
		cam.look_at(head + Vector3(0.0, -0.18, 0.0))
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(rng.randf_range(3.0, 9.0) * signf(side)))
		cam.current = true
		_gesture(sk, head, rng, 0.0)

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
	var target: Vector3 = to_sk * (cam_pos + Vector3(signf(side) * 0.2, -0.36, 0.08))
	for pair: Array in [[ia, ib], [ib, ic]]:
		var a: Vector3 = sk.get_bone_global_pose(pair[0]).origin
		var b: Vector3 = sk.get_bone_global_pose(pair[1]).origin
		var q := Quaternion((b - a).normalized(), (target - a).normalized())
		Pedestrian._rotate_global(sk, pair[0], Basis(q))


## Gest obiema rękami (pose). Postać patrzy w -Z, prawa strona = +X świata, głowa w `head`
## (kość głowy - u nasady, twarz ok. 0,1 m wyżej). Ręka "na biodrze" - jak stary do zdjęcia.
## `phone` = strona ręki z telefonem (selfie, tej nie ruszamy), 0 = obie wolne.
func _gesture(sk: Skeleton3D, head: Vector3, rng: RandomNumberGenerator, phone: float) -> void:
	var hips_b: int = sk.find_bone("mixamorig_Hips")
	var hips: Vector3 = sk.global_transform * sk.get_bone_global_pose(hips_b).origin if hips_b >= 0 \
			else head - Vector3(0.0, 0.55, 0.0)
	var main: float = -phone if phone != 0.0 else (1.0 if rng.randf() < 0.5 else -1.0)  # ręka z gestem
	for sgn: float in [1.0, -1.0]:
		if sgn == phone:
			continue
		var x := Vector3(sgn, 0.0, 0.0)
		var hip_t: Vector3 = hips + x * 0.2 + Vector3(0.0, 0.06, 0.02)
		var hip_p: Vector3 = x + Vector3(0.0, 0.0, 0.5)
		var target: Vector3 = hip_t
		var pole: Vector3 = hip_p
		match pose:
			"head":  # obie ręce na głowie - "ja pierdolę, ile tego"
				target = head + x * 0.09 + Vector3(0.0, 0.2, 0.0)
				pole = x + Vector3(0.0, 0.5, 0.3)
			"fist":  # ręce w górę - "V" zwycięstwa (za daleko = wyprostowane)
				target = head + x * 0.4 + Vector3(0.0, 0.7, 0.05)
				pole = x + Vector3(0.0, 0.0, 0.6)
			"hips":  # obie ręce na biodrach - dumny jak stary na wakacjach (domyślne)
				pass
			"facepalm":
				if sgn == main:
					target = head + x * 0.02 + Vector3(0.0, 0.1, -0.13)
					pole = x * 0.6 + Vector3(0.0, -1.0, -0.2)
			"point":  # grozi palcem w obiektyw
				if sgn == main:
					target = head + x * 0.2 + Vector3(0.0, -0.08, -0.5)
					pole = x + Vector3(0.0, -1.0, 0.0)
			_:  # wave - macha jedną ręką, druga na biodrze
				if sgn == main:
					target = head + x * 0.34 + Vector3(0.0, 0.16, -0.05)
					pole = x * 0.5 + Vector3(0.0, -1.0, 0.3)
		var arm: String = "Right" if sgn > 0.0 else "Left"
		var ia: int = sk.find_bone("mixamorig_%sArm" % arm)
		var ib: int = sk.find_bone("mixamorig_%sForeArm" % arm)
		var ic: int = sk.find_bone("mixamorig_%sHand" % arm)
		if ia < 0 or ib < 0 or ic < 0:
			continue
		var to_sk: Transform3D = sk.global_transform.affine_inverse()
		_two_bone(sk, ia, ib, ic, to_sk * target, (to_sk.basis * pole).normalized())
		sk.set_bone_pose_rotation(ic, sk.get_bone_rest(ic).basis.get_rotation_quaternion())  # prosty nadgarstek


## IK dwóch kości (ramię + przedramię) do punktu `target`, łokieć w stronę `pole` (układ szkieletu).
static func _two_bone(sk: Skeleton3D, ia: int, ib: int, ic: int, target: Vector3, pole: Vector3) -> void:
	var a: Vector3 = sk.get_bone_global_pose(ia).origin
	var b: Vector3 = sk.get_bone_global_pose(ib).origin
	var c: Vector3 = sk.get_bone_global_pose(ic).origin
	var la: float = a.distance_to(b)
	var lb: float = b.distance_to(c)
	var to: Vector3 = target - a
	var d: float = clampf(to.length(), absf(la - lb) + 0.01, (la + lb) * 0.999)
	var dir: Vector3 = to.normalized()
	var cos_a: float = clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var perp: Vector3 = pole - dir * pole.dot(dir)
	if perp.length_squared() < 0.0001:
		return
	perp = perp.normalized()
	var elbow: Vector3 = a + dir * cos_a * la + perp * sqrt(1.0 - cos_a * cos_a) * la
	Pedestrian._rotate_global(sk, ia, Basis(Quaternion((b - a).normalized(), (elbow - a).normalized())))
	b = sk.get_bone_global_pose(ib).origin
	c = sk.get_bone_global_pose(ic).origin
	Pedestrian._rotate_global(sk, ib, Basis(Quaternion((c - b).normalized(), (a + dir * d - b).normalized())))


## Pokój: podłoga, ściana z obrazkiem, lampa i stos kartonów (im więcej rzeczy, tym wyższy).
func _build_room(vp: Node, rng: RandomNumberGenerator, wall_col: Color) -> void:
	_box(vp, Vector3(0.0, 1.4, 1.5), Vector3(5.0, 2.8, 0.1), wall_col)
	_box(vp, Vector3(0.0, 0.0, 0.5), Vector3(5.0, 0.04, 3.0), Color(0.55, 0.38, 0.24))  # panele
	var frame_x: float = rng.randf_range(-0.9, 0.9)
	_box(vp, Vector3(frame_x, 1.75, 1.44), Vector3(0.5, 0.38, 0.03), Color(0.25, 0.2, 0.15))
	_box(vp, Vector3(frame_x, 1.75, 1.425), Vector3(0.42, 0.3, 0.01),
			WALLS[rng.randi_range(0, WALLS.size() - 1)].darkened(0.25))
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.3, 0.2)
	light.light_color = Color(1.0, 0.88, 0.7)
	light.light_energy = 1.2
	light.omni_range = 5.0
	vp.add_child(light)
	# Kartony po obu stronach postaci, w stosach.
	var cardboard := Color(0.78, 0.58, 0.36)
	var n: int = clampi(boxes, 1, 14)
	for i in n:
		var stack: int = i % 4
		var level: int = i / 4
		var sx: float = [-0.75, 0.75, -1.25, 1.25][stack] + rng.randf_range(-0.08, 0.08)
		var size := Vector3(rng.randf_range(0.42, 0.55), rng.randf_range(0.32, 0.42), 0.45)
		var pos := Vector3(sx, 0.02 + size.y * 0.5 + level * 0.4, 0.95 + rng.randf_range(-0.1, 0.1))
		var tint: Color = cardboard.darkened(rng.randf_range(0.0, 0.15))
		var mi := _box(vp, pos, size, tint)
		mi.rotation.y = rng.randf_range(-0.2, 0.2)
		# Taśma: przez wieko i w dół po przedniej ściance.
		for strip: Array in [[Vector3(0.0, size.y * 0.5, 0.0), Vector3(0.09, 0.012, size.z + 0.01)],
				[Vector3(0.0, size.y * 0.3, -size.z * 0.5), Vector3(0.09, size.y * 0.4, 0.012)]]:
			var tape := _box(vp, Vector3.ZERO, strip[1], tint.lightened(0.3))
			tape.reparent(mi, false)
			tape.position = strip[0]


func _box(parent: Node, pos: Vector3, box_size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi
