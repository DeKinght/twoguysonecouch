class_name GearFx
extends RefCounted
## Drobne efekty sprzętu: dźwięk w miejscu, dymek, iskry, konfetti, lina, taśma.

const SOUNDS: String = "res://assets/audio/sprzet/"
const CONFETTI: Array[Color] = [Color("ff4f5e"), Color("ffd23f"), Color("3bceac"), Color("4d9de0"), Color("ff8c42"), Color("c86bfa")]


static func stream(name: String) -> AudioStream:
	if name.begins_with("res://"):
		return load(name)
	for ext: String in [".wav", ".ogg"]:
		if ResourceLoader.exists(SOUNDS + name + ext):
			return load(SOUNDS + name + ext)
	return null


static func sound(tree: SceneTree, name: String, at: Vector3, db: float = 0.0, pitch: float = 1.0, far: float = 28.0) -> void:
	var s: AudioStream = stream(name)
	if s == null or tree.current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 5.0
	p.max_distance = far
	p.finished.connect(p.queue_free)
	tree.current_scene.add_child(p)
	p.global_position = at
	p.play()


static func loop(name: String, db: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var s: AudioStream = stream(name)
	if s is AudioStreamWAV:
		s = s.duplicate()
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(s as AudioStreamWAV).loop_end = roundi(s.get_length() * (s as AudioStreamWAV).mix_rate)
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	p.stream = s
	p.volume_db = db
	p.unit_size = 5.0
	p.max_distance = far
	return p


static func puff(tree: SceneTree, at: Vector3, color: Color, amount: int, speed: float, size: float, life: float = 0.7,
		gravity: float = 0.0, dir: Vector3 = Vector3.UP, spread: float = 180.0) -> void:
	if tree.current_scene == null:
		return
	var c := cloud(color, amount, speed, size, life, gravity, dir, spread)
	c.one_shot = true
	c.explosiveness = 0.92
	tree.current_scene.add_child(c)
	c.global_position = at
	c.emitting = true
	tree.create_timer(life + 0.4).timeout.connect(c.queue_free)


static func cloud(color: Color, amount: int, speed: float, size: float, life: float, gravity: float = 0.0,
		dir: Vector3 = Vector3.UP, spread: float = 180.0) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = amount
	c.lifetime = life
	c.direction = dir
	c.spread = spread
	c.initial_velocity_min = speed * 0.4
	c.initial_velocity_max = speed
	c.gravity = Vector3.DOWN * gravity
	c.damping_min = speed * 0.6
	c.damping_max = speed * 1.2
	c.scale_amount_min = 0.5
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 8
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	ball.material = mat
	c.mesh = ball
	return c


static func confetti(tree: SceneTree, at: Vector3, dir: Vector3) -> void:
	for color: Color in CONFETTI:
		var c := cloud(color, 26, 7.0, 0.02, 3.2, 3.5, dir, 38.0)
		var flake := QuadMesh.new()
		flake.size = Vector2(0.05, 0.035)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		flake.material = mat
		c.mesh = flake
		c.particle_flag_rotate_y = true
		c.angle_max = 360.0
		c.angular_velocity_max = 500.0
		c.one_shot = true
		c.explosiveness = 0.97
		tree.current_scene.add_child(c)
		c.global_position = at
		c.emitting = true
		tree.create_timer(3.8).timeout.connect(c.queue_free)


## Fałszywe banknoty sypiące się na ziemię.
static func bills(tree: SceneTree, at: Vector3) -> void:
	var c := cloud(Color.WHITE, 26, 2.6, 0.02, 9.0, 1.6, Vector3.UP, 75.0)
	var sample: Node = GearCatalog.scene("banknot").instantiate()
	for mi: MeshInstance3D in sample.find_children("*", "MeshInstance3D", true, false):
		c.mesh = mi.mesh
	sample.free()
	c.particle_flag_rotate_y = true
	c.angle_max = 360.0
	c.scale_amount_min = 1.0
	c.one_shot = true
	c.explosiveness = 0.85
	tree.current_scene.add_child(c)
	c.global_position = at + Vector3.UP * 0.2
	c.emitting = true
	tree.create_timer(10.0).timeout.connect(c.queue_free)


## Napis, który wyskakuje w świecie i znika (np. "+10", "BEEEK"). `on` = jedzie razem z tym węzłem (np. z busem).
static func word(tree: SceneTree, text: String, at: Vector3, color: Color = Color.WHITE, on: Node3D = null) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.hud_font(900)
	l.font_size = 90
	l.outline_size = 26
	l.pixel_size = 0.0028
	l.modulate = color
	l.outline_modulate = UITheme.INK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	(tree.current_scene if on == null else on).add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "position", l.position + Vector3.UP * 0.7, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.7)
	tw.tween_callback(l.queue_free)


static func strap(color: Color, width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, width * 0.3, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	box.material = mat
	mi.mesh = box
	mi.top_level = true
	return mi


## Rozciąga strap() między dwoma punktami.
static func stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var n: float = d.length()
	mi.visible = n > 0.02
	if not mi.visible:
		return
	var up: Vector3 = Vector3.UP if absf(d.y / n) < 0.98 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(d / n, up) * Basis.from_scale(Vector3(1.0, 1.0, n)), (a + b) * 0.5)


## Obręcz z taśmy: cztery paski dookoła pudła, w płaszczyźnie osi u i v (0 = x, 1 = y, 2 = z).
static func band(box: AABB, u: int, v: int, width: float = 0.05) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.52, 0.27)
	mat.roughness = 0.35
	var w: int = 3 - u - v
	var half: Vector3 = box.size * 0.5
	for pair: Array in [[u, v], [v, u]]:
		for side: float in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			var s := Vector3.ZERO
			s[pair[0]] = box.size[pair[0]] + 0.012
			s[pair[1]] = 0.006
			s[w] = width
			mesh.size = s
			mesh.material = mat
			mi.mesh = mesh
			var p: Vector3 = box.get_center()
			p[pair[1]] += side * (half[pair[1]] + 0.003)
			mi.position = p
			root.add_child(mi)
	return root


static func mesh_bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for mi: MeshInstance3D in ([root] if root is MeshInstance3D else []) + root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Kształty kolizji modelu sprzętu: gotowe bryły (ItemShapes), a bez nich dokładna siatka.
static func hulls(root: Node3D, scene: PackedScene) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = ItemShapes.pieces(scene, mesh_bounds(root))
	if not out.is_empty():
		return out
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		cs.transform = t
		out.append(cs)
	return out
