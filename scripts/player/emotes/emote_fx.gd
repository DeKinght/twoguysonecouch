class_name EmoteFx
extends Node3D
## Rekwizyty i efekty jednej emotki (fajka, puszka, dym...). Podklasa na emotkę.
##
## Działa u KAŻDEGO gracza osobno (czysto wizualne, nic nie leci po sieci poza startem
## i przerwaniem emotki - Player.rpc_emote). Stan rekwizytów wynika z czasu `t`, więc
## podgląd (tools/emote_preview.gd) może przewijać animację dowolnie.
##
## Węzeł jest top_level: rekwizyty ustawiamy w przestrzeni świata, co klatkę
## według kości postaci (attach_* + place()).

## Długość emotki [s] = długość animacji.
var length: float = 1.0
var model: CharacterModel
## Dźwięk emotki: sound.call("nazwa") - pliki w assets/audio/emotes/ (brak pliku = cisza).
var sound: Callable


func _init() -> void:
	top_level = true


## Wołane raz, po dodaniu do drzewa.
func begin() -> void:
	pass


## Co klatkę: t = czas od startu emotki, prev = czas z poprzedniej klatki.
func update(_prev: float, _t: float) -> void:
	pass


## Koniec emotki. cancelled = przerwana (ruch, przewrócenie) - rekwizyty mogą np. upaść.
func finish(_cancelled: bool) -> void:
	pass


func play(sound_name: String) -> void:
	if sound.is_valid():
		sound.call(sound_name)


static func crossed(prev: float, t: float, at: float) -> bool:
	return prev < at and t >= at


## Do przodu postaci (w świecie, poziomo).
func forward() -> Vector3:
	var f: Vector3 = -model.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD


## Przyczepienie do kości: transformacja względem kości, wyliczona z pozy spoczynkowej.
## wanted_rest = gdzie rekwizyt ma być (względem postaci), gdy kość stoi w spoczynku.
func attach(bone: String, wanted_rest: Transform3D) -> Dictionary:
	var rest: Transform3D = model.bone_transform(bone, true)
	return {"bone": bone, "local": rest.affine_inverse() * wanted_rest}


## Transformacja rekwizytu w świecie dla przyczepienia z attach().
func place(attachment: Dictionary) -> Transform3D:
	var pose: Transform3D = model.bone_transform(attachment["bone"])
	var t: Transform3D = model.global_transform * pose * (attachment["local"] as Transform3D)
	return t.orthonormalized()


## Z której strony dłoni jest wnętrze (+1 / -1) względem palce x strona_wskazującego.
const PALM_SIGN: float = -1.0


## Dłoń w pozie spoczynkowej, względem postaci: side "R" / "L".
## knuckle = środek kostek (wskazujący + środkowy), finger = kierunek palców,
## index = w stronę palca wskazującego, palm = w stronę wnętrza dłoni, bone = kość dłoni.
func hand_rest(side: String) -> Dictionary:
	var hand: String = model.bone_name("Hand." + side)
	var h: Transform3D = model.bone_transform(hand, true)
	var out: Dictionary = {"bone": hand, "knuckle": h.origin + Vector3(0, -0.06, 0),
			"finger": Vector3.DOWN, "index": Vector3.FORWARD, "palm": Vector3.LEFT if side == "R" else Vector3.RIGHT}
	var prefix: String = "mixamorig_%sHand" % ("Right" if side == "R" else "Left")
	if not (model.has_bone(prefix + "Index1") and model.has_bone(prefix + "Middle1") and model.has_bone(prefix + "Middle2")):
		return out
	var i1: Vector3 = model.bone_transform(prefix + "Index1", true).origin
	var m1: Vector3 = model.bone_transform(prefix + "Middle1", true).origin
	var m2: Vector3 = model.bone_transform(prefix + "Middle2", true).origin
	var finger: Vector3 = (m2 - m1).normalized()
	var index: Vector3 = i1 - m1
	index = (index - finger * index.dot(finger)).normalized()
	var palm: Vector3 = finger.cross(index).normalized() * (PALM_SIGN if side == "R" else -PALM_SIGN)
	out["knuckle"] = (i1 + m1) * 0.5
	out["finger"] = finger
	out["index"] = index
	out["palm"] = palm
	return out


## Baza z osią Y wzdłuż `dir` (rekwizyty są modelowane wzdłuż +Y).
static func basis_along(dir: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var helper: Vector3 = Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var x: Vector3 = helper.cross(y).normalized()
	return Basis(x, y, x.cross(y)).orthonormalized()


# --- Wspólne klocki efektów ---------------------------------------------------------------

static func mat(color: Color, emission: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func cylinder(radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static var _puff_texture: Texture2D


## Miękka okrągła plamka (dym).
static func puff_texture() -> Texture2D:
	# Liczona od razu (GradientTexture2D generuje się z opóźnieniem - pierwsze cząstki były czarne).
	if _puff_texture == null:
		var n: int = 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d: float = Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		_puff_texture = ImageTexture.create_from_image(img)
	return _puff_texture


static func smoke_material(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = puff_texture()
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


## Emiter dymu w przestrzeni świata. GPUParticles3D, bo CPUParticles3D (Godot 4.7) rysuje
## cząstki czekające na emisję jako czarną kropkę w punkcie emisji.
static func smoke_emitter(amount: int, lifetime: float, size: float, grow: float, tint: Color,
		dir: Vector3 = Vector3.UP, spread: float = 10.0, v_min: float = 0.05, v_max: float = 0.12,
		rise: float = 0.12) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized()
	pm.spread = spread
	pm.initial_velocity_min = v_min
	pm.initial_velocity_max = v_max
	pm.gravity = Vector3(0, rise, 0)  # dym lekko się unosi
	pm.damping_min = 1.2
	pm.damping_max = 2.0
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -40.0
	pm.angular_velocity_max = 40.0
	var curve := Curve.new()
	curve.max_value = maxf(grow, 1.0)
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(1, grow))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.12, Color(1, 1, 1, 0.75))
	ramp.add_point(0.55, Color(1, 1, 1, 0.35))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = smoke_material(tint)
	return _gpu_particles(pm, quad, amount, lifetime)


## Iskry (zapalniczka, lecący kiep): drobne, świecące, opadają.
static func sparks_emitter(amount: int, lifetime: float = 0.35, spread: float = 70.0,
		v_min: float = 0.4, v_max: float = 1.3, fall: float = 4.0) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = v_min
	pm.initial_velocity_max = v_max
	pm.gravity = Vector3(0, -fall, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.0025
	mesh.height = 0.005
	mesh.radial_segments = 4
	mesh.rings = 2
	mesh.material = mat(Color(1.0, 0.75, 0.3), 6.0, true)
	return _gpu_particles(pm, mesh, amount, lifetime)


static func _gpu_particles(pm: ParticleProcessMaterial, mesh: Mesh, amount: int, lifetime: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Jednorazowy kłąb dymu w świecie: leci w `dir` z prędkością `speed`, sam się sprząta.
## explosiveness < 1 = strumień (emisja rozłożona na lifetime * (1 - explosiveness)).
func smoke_burst(at: Vector3, dir: Vector3, speed: float, amount: int, size: float,
		lifetime: float = 1.8, spread: float = 18.0, tint: Color = Color(0.92, 0.92, 0.95),
		explosiveness: float = 0.55) -> void:
	var p: GPUParticles3D = smoke_emitter(amount, lifetime, size, 3.2, tint, dir, spread, speed * 0.6, speed)
	p.one_shot = true
	p.explosiveness = explosiveness
	_world_root().add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## Gdzie wrzucać rzeczy, które przeżywają emotkę (dym, pety): bieżąca scena.
func _world_root() -> Node:
	var scene: Node = get_tree().current_scene
	return scene if scene != null else get_tree().root
