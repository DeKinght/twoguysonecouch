class_name EmoteBeer
extends EmoteFx
## Emotka "Browar": puszka zza szelek ogrodniczek, otwarcie z sykiem (piana pryska), picie
## duszkiem z odchyloną głową (kapie po brodzie), beknięcie, otarcie wąsa przedramieniem,
## zgniecenie puszki o kask i rzut przez ramię na wyjebce. Puszka to bryła fizyczna,
## brzęczy po podłodze. Etykieta: assets/textures/emotes/beer_label.png (Loose Load).

const LENGTH: float = 9.8

# Oś czasu [s] - animacja (build_animation) i efekty muszą się zgadzać.
const T_CAN_OUT: float = 0.55      ## puszka w dłoni (wyjęta zza szelek)
const T_OPEN: float = 1.5          ## otwarcie - syk i piana
const T_DRINK: float = 2.25        ## puszka przy ustach
const T_GULPS: Array[float] = [2.55, 3.1, 3.65, 4.2]
const T_DRINK_END: float = 4.75
const T_AAH: float = 4.95
const T_BURP: float = 5.55
const T_WIPE: float = 6.25         ## otarcie wąsa przedramieniem
const T_WIPE_END: float = 6.85
const T_HELMET: float = 7.3        ## puszka przy kasku
const T_CRUSH: float = 7.5         ## zgniecenie o kask
const T_TOSS: float = 8.62         ## wyrzut przez ramię
const MAX_CANS: int = 30

const LABEL: String = "res://assets/textures/emotes/beer_label.png"
## Puszka 0,5 l - kreskówkowo powiększona jak dłonie robotnika (w realnej skali chowa się w pięści).
const CAN_RADIUS: float = 0.046
const CAN_HEIGHT: float = 0.205
## Zgnieciona: wysokość i spłaszczenie (skala).
const CRUSH_Y: float = 0.42
const CRUSH_XZ: float = 1.16
## Rzut: do tyłu, w górę, lekko w prawo [m/s].
const TOSS_BACK: float = 3.6
const TOSS_UP: float = 4.2
const TOSS_SIDE: float = 0.9
const MOUTH_OFFSET: Vector3 = Vector3(0.02, 0.05, -0.2)

var _can: Node3D
var _can_body: Node3D   ## to, co się zgniata (skala)
var _hole: MeshInstance3D
var _tab: MeshInstance3D
var _at_hand: Dictionary
var _at_head: Dictionary
var _foam: GPUParticles3D
var _drips: GPUParticles3D
var _tossed: bool = false

static var _label_mat: StandardMaterial3D


func _init() -> void:
	super()
	length = LENGTH


func begin() -> void:
	var hand: Dictionary = hand_rest("R")
	var head: String = model.bone_name("Head")
	var head_rest: Transform3D = model.bone_transform(head, true)
	# Puszka w pięści: oś wzdłuż linii kostek (wieczko od strony kciuka), środek we wnętrzu dłoni.
	var up: Vector3 = hand["index"]
	var center: Vector3 = (hand["knuckle"] as Vector3) + (hand["palm"] as Vector3) * (CAN_RADIUS * 0.75) \
			+ (hand["finger"] as Vector3) * 0.01 - up * 0.01
	var b: Basis = basis_along(up)
	_at_hand = attach(hand["bone"], Transform3D(b, center))
	_at_head = attach(head, Transform3D(Basis.IDENTITY, head_rest.origin))

	_can = build_can()
	_can_body = _can.get_node("Body")
	_hole = _can.get_node("Body/Hole")
	_tab = _can.get_node("Body/Tab")
	add_child(_can)

	_foam = _drops(26, Color(0.98, 0.97, 0.9), 0.0035, 0.5, 1.4, 40.0)
	_foam.one_shot = true
	_foam.explosiveness = 0.85
	add_child(_foam)
	_drips = _drops(10, Color(0.95, 0.75, 0.25, 0.9), 0.005, 0.7, 0.4, 25.0)
	_drips.process_material.direction = Vector3.DOWN
	add_child(_drips)
	update(-1.0, 0.0)


func update(prev: float, t: float) -> void:
	var held: bool = t >= T_CAN_OUT and not _tossed
	_can.visible = held
	if held:
		_can.global_transform = place(_at_hand)
		var opened: bool = t >= T_OPEN
		_hole.visible = opened
		_tab.rotation.x = deg_to_rad(-70.0) if opened else 0.0
		var k: float = clampf((t - T_CRUSH) / 0.1, 0.0, 1.0)
		_can_body.scale = Vector3(lerpf(1.0, CRUSH_XZ, k), lerpf(1.0, CRUSH_Y, k), lerpf(1.0, CRUSH_XZ * 0.92, k))
		_can_body.rotation.z = deg_to_rad(9.0) * k  # zgnieciona krzywo

	_drips.emitting = t >= T_DRINK + 0.3 and t < T_DRINK_END - 0.1
	if _drips.emitting:
		_drips.global_position = _mouth_pos() + model.global_basis.x * 0.03

	if crossed(prev, t, T_CAN_OUT):
		play("can_out")
	if crossed(prev, t, T_OPEN):
		play("can_open")
		_foam.global_position = _can.global_transform * Vector3(0, CAN_HEIGHT * 0.5, 0)
		_foam.restart()
	for g: float in T_GULPS:
		if crossed(prev, t, g):
			play("gulp")
	if crossed(prev, t, T_AAH):
		play("aah")
	if crossed(prev, t, T_BURP):
		play("burp")
		smoke_burst(_mouth_pos(), forward() + Vector3.UP * 0.1, 0.9, 10, 0.08, 1.3, 25.0, Color(0.86, 0.9, 0.62, 0.8))
	if crossed(prev, t, T_CRUSH):
		play("can_crush")
	if crossed(prev, t, T_TOSS) and not _tossed:
		play("toss")
		_toss()


func finish(cancelled: bool) -> void:
	# Przerwana: puszka wypada z ręki (otwarta - z pianą, ale bez efektów, po prostu spada).
	if cancelled and _can != null and _can.visible:
		_spawn_can(_can.global_transform, forward() * 0.5 + Vector3.UP * 0.6)


func _mouth_pos() -> Vector3:
	return place(_at_head) * MOUTH_OFFSET


func _toss() -> void:
	_tossed = true
	var back: Vector3 = -forward()
	var right: Vector3 = model.global_basis.x
	_spawn_can(_can.global_transform, back * TOSS_BACK + Vector3.UP * TOSS_UP + right * TOSS_SIDE)
	_can.visible = false


func _spawn_can(from: Transform3D, velocity: Vector3) -> void:
	var cans: Array[Node] = get_tree().get_nodes_in_group("beer_cans")
	if cans.size() >= MAX_CANS:
		cans[0].queue_free()
	var body := CanBody.new()
	body.crushed = _can_body.scale.y
	body.opened = _hole.visible
	_world_root().add_child(body)
	body.global_transform = from
	var character := model.get_parent() as CharacterBody3D
	body.linear_velocity = velocity + (character.velocity if character != null else Vector3.ZERO)
	body.angular_velocity = Vector3(randf_range(-14, 14), randf_range(-8, 8), randf_range(-14, 14))
	_can.visible = false
	_tossed = true


static func _drops(amount: int, color: Color, size: float, life: float, speed: float, spread: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.5
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -9.8, 0)
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var m: StandardMaterial3D = mat(color)
	m.roughness = 0.2
	mesh.material = m
	return _gpu_particles(pm, mesh, amount, life)


# --- Puszka ------------------------------------------------------------------------------

## Puszka wzdłuż +Y, środek w (0,0,0). Body = część, która się zgniata (z wieczkiem).
static func build_can() -> Node3D:
	var can := Node3D.new()
	can.name = "Can"
	var body := Node3D.new()
	body.name = "Body"
	can.add_child(body)
	var metal: StandardMaterial3D = mat(Color(0.8, 0.81, 0.84))
	metal.metallic = 0.6
	metal.roughness = 0.35
	var h: float = CAN_HEIGHT
	var r: float = CAN_RADIUS
	var label := cylinder(r, h * 0.8, _label_material())
	(label.mesh as CylinderMesh).radial_segments = 24
	label.position.y = -h * 0.03
	body.add_child(label)
	var shoulder := MeshInstance3D.new()  # zwężenie pod wieczkiem
	var sm := CylinderMesh.new()
	sm.top_radius = r * 0.84
	sm.bottom_radius = r
	sm.height = h * 0.09
	sm.radial_segments = 24
	sm.material = metal
	shoulder.mesh = sm
	shoulder.position.y = h * 0.415
	body.add_child(shoulder)
	var lid := cylinder(r * 0.84, 0.004, metal)
	(lid.mesh as CylinderMesh).radial_segments = 24
	lid.position.y = h * 0.46 + 0.002
	body.add_child(lid)
	var base := MeshInstance3D.new()  # zwężenie dna
	var bm := CylinderMesh.new()
	bm.top_radius = r
	bm.bottom_radius = r * 0.86
	bm.height = h * 0.08
	bm.radial_segments = 24
	bm.material = metal
	base.mesh = bm
	base.position.y = -h * 0.47
	body.add_child(base)
	var hole := MeshInstance3D.new()
	hole.name = "Hole"
	var hm := CylinderMesh.new()
	hm.top_radius = r * 0.28
	hm.bottom_radius = r * 0.28
	hm.height = 0.002
	hm.material = mat(Color(0.05, 0.04, 0.03))
	hole.mesh = hm
	hole.scale = Vector3(1.0, 1.0, 0.7)
	hole.position = Vector3(0, h * 0.465 + 0.002, -r * 0.42)
	hole.visible = false
	body.add_child(hole)
	var tab := MeshInstance3D.new()
	tab.name = "Tab"
	var tm := BoxMesh.new()
	tm.size = Vector3(r * 0.5, 0.0025, r * 0.95)
	tm.material = metal
	tab.mesh = tm
	tab.position = Vector3(0, h * 0.465 + 0.004, r * 0.05)
	body.add_child(tab)
	for mi: Node in body.get_children():
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return can


static func _label_material() -> StandardMaterial3D:
	if _label_mat == null:
		_label_mat = StandardMaterial3D.new()
		if ResourceLoader.exists(LABEL):
			_label_mat.albedo_texture = load(LABEL) as Texture2D
		else:
			_label_mat.albedo_color = Color(0.45, 0.08, 0.12)
		_label_mat.metallic = 0.15
		_label_mat.roughness = 0.4
	return _label_mat


# --- Animacja ---------------------------------------------------------------------------

static func build_animation(m: CharacterModel) -> Animation:
	var base: Dictionary = {
		"UpperArm.L": Vector3(0, 0, -6), "UpperArm.R": Vector3(0, 0, 6),
		"LowerArm.L": Vector3(12, 0, 0), "LowerArm.R": Vector3(12, 0, 0),
		"Hand.R": Vector3.ZERO, "Hand.L": Vector3.ZERO,
		"Head": Vector3.ZERO, "Neck": Vector3.ZERO, "Chest": Vector3.ZERO, "Spine": Vector3.ZERO,
	}
	var l_rest: Array = [Vector3(-0.32, -0.94, 0.05), Vector3(-0.2, -0.93, -0.3), Vector3.ZERO]
	# Prawa ręka: [łokieć, przedramię, dłoń] (patrz EmoteSmoke._pose).
	var r_bib: Array = [Vector3(0.45, -0.85, -0.25), Vector3(-0.55, 0.62, -0.56), Vector3(0, 0, 0)]
	var r_hold: Array = [Vector3(0.5, -0.82, -0.27), Vector3(-0.15, 0.3, -0.94), Vector3(0, 0, 0)]
	var r_open: Array = [Vector3(0.5, -0.8, -0.33), Vector3(-0.9, -0.08, -0.42), Vector3(0, 0, 0)]
	var l_open: Array = [Vector3(-0.35, -0.68, -0.64), Vector3(0.95, 0.06, -0.3), Vector3(0, 0, 0)]
	var r_drink: Array = [Vector3(0.62, -0.25, -0.74), Vector3(-0.86, 0.4, -0.32), Vector3(-35, 0, 0)]
	var r_drink2: Array = [Vector3(0.66, 0.0, -0.75), Vector3(-0.82, 0.55, -0.15), Vector3(-50, 0, 0)]
	var r_side: Array = [Vector3(0.5, -0.85, -0.15), Vector3(0.1, -0.5, -0.86), Vector3(0, 0, 0)]
	var l_wipe_a: Array = [Vector3(-0.45, -0.55, -0.7), Vector3(0.92, 0.15, -0.35), Vector3(0, 0, 0)]
	var l_wipe_b: Array = [Vector3(-0.75, -0.4, -0.52), Vector3(0.45, 0.18, -0.87), Vector3(0, 0, 0)]
	var r_helmet: Array = [Vector3(0.66, 0.1, -0.74), Vector3(-0.78, 0.58, -0.24), Vector3(-15, 0, 0)]
	var r_look: Array = [Vector3(0.5, -0.7, -0.5), Vector3(-0.25, 0.45, -0.86), Vector3(0, 0, 0)]
	var r_toss_a: Array = [Vector3(0.45, -0.8, -0.4), Vector3(-0.1, -0.3, -0.95), Vector3(20, 0, 0)]
	var r_toss_b: Array = [Vector3(0.55, 0.5, 0.67), Vector3(0.2, 0.85, 0.48), Vector3(-30, 0, 0)]

	var t_drink: Dictionary = {"Spine": Vector3(4, 0, 0), "Chest": Vector3(6, 12, 0), "Neck": Vector3(8, -4, 0), "Head": Vector3(18, -10, 0)}
	var t_drink2: Dictionary = {"Spine": Vector3(6, 0, 0), "Chest": Vector3(9, 12, 0), "Neck": Vector3(12, -4, 0), "Head": Vector3(26, -10, 0)}
	var t_burp_in: Dictionary = {"Chest": Vector3(-6, 0, 0), "Head": Vector3(-12, 0, 0)}
	var t_burp: Dictionary = {"Chest": Vector3(6, 0, 0), "Neck": Vector3(-6, 0, 0), "Head": Vector3(10, 0, 0)}
	var t_helmet: Dictionary = {"Chest": Vector3(-3, 8, 0), "Head": Vector3(-8, -6, 0)}
	var t_crush: Dictionary = {"Chest": Vector3(2, 8, 0), "Head": Vector3(14, -6, 4)}
	var t_look: Dictionary = {"Head": Vector3(-14, -8, 0)}
	var t_toss: Dictionary = {"Chest": Vector3(-4, -16, 0), "Head": Vector3(0, 10, 0)}

	var bib: Dictionary = EmoteSmoke._pose({}, r_bib, l_rest)
	var hold: Dictionary = EmoteSmoke._pose({}, r_hold, l_rest)
	var open_a: Dictionary = EmoteSmoke._pose({"Head": Vector3(-12, 0, 0)}, r_open, l_open)
	var open_b: Dictionary = EmoteSmoke._with(open_a, {"Hand.L": Vector3(-35, 0, 0)})
	var drink: Dictionary = EmoteSmoke._pose(t_drink, r_drink, l_rest)
	var drink2: Dictionary = EmoteSmoke._pose(t_drink2, r_drink2, l_rest)
	var burp_in: Dictionary = EmoteSmoke._pose(t_burp_in, r_hold, l_rest)
	var burp: Dictionary = EmoteSmoke._pose(t_burp, r_hold, l_rest)
	var wipe_a: Dictionary = EmoteSmoke._pose({"Head": Vector3(-4, -10, 0)}, r_side, l_wipe_a)
	var wipe_b: Dictionary = EmoteSmoke._pose({"Head": Vector3(-4, 10, 0)}, r_side, l_wipe_b)
	var helmet: Dictionary = EmoteSmoke._pose(t_helmet, r_helmet, l_rest)
	var crush: Dictionary = EmoteSmoke._pose(t_crush, r_helmet, l_rest)
	var look: Dictionary = EmoteSmoke._pose(t_look, r_look, l_rest)
	var toss_a: Dictionary = EmoteSmoke._pose({"Chest": Vector3(0, 10, 0)}, r_toss_a, l_rest)
	var toss_b: Dictionary = EmoteSmoke._pose(t_toss, r_toss_b, l_rest)

	var keys: Array = [
		[0.0, {}],
		[0.4, bib],
		[T_CAN_OUT + 0.1, bib],
		[1.05, open_a],
		[T_OPEN - 0.08, open_a],
		[T_OPEN + 0.06, open_b],
		[1.75, open_b],
		[T_DRINK - 0.1, drink],
		[T_GULPS[1], EmoteSmoke._with(drink, {"Head": Vector3(21, -6, 0)})],
		[T_DRINK_END - 0.15, drink2],
		[T_DRINK_END + 0.2, hold],
		[T_BURP - 0.15, burp_in],
		[T_BURP + 0.12, burp],
		[T_BURP + 0.45, burp],
		[T_WIPE - 0.1, wipe_a],
		[T_WIPE_END, wipe_b],
		[T_WIPE_END + 0.2, hold],
		[T_HELMET, helmet],
		[T_CRUSH - 0.04, EmoteSmoke._with(helmet, {"Head": Vector3(-14, -6, 0)})],
		[T_CRUSH + 0.06, crush],
		[T_CRUSH + 0.3, crush],
		[7.95, look],
		[8.3, look],
		[T_TOSS - 0.14, toss_a],
		[T_TOSS + 0.04, toss_b],
		[T_TOSS + 0.4, toss_b],
		[LENGTH - 0.25, {}],
		[LENGTH, {}],
	]
	var rots: Dictionary = {}
	for bone: String in base:
		var track: Array = []
		for k: Array in keys:
			track.append([k[0], (k[1] as Dictionary).get(bone, base[bone])])
		rots[bone] = track
	var hips: Array = [[0.0, Vector3.ZERO], [T_DRINK, Vector3(0, -0.006, 0.01)], [T_DRINK_END, Vector3(0, -0.006, 0.01)],
			[T_BURP, Vector3(0, -0.012, 0)], [T_BURP + 0.3, Vector3.ZERO], [LENGTH, Vector3.ZERO]]
	var a: Animation = m._make(LENGTH, rots, hips, false)
	# Palce: prawa trzyma puszkę od wyjęcia do wyrzutu, lewa zgina się przy otwieraniu i ocieraniu.
	a.set_meta("grip", {
		"R": [[0.0, 0.0], [0.4, 0.15], [T_CAN_OUT + 0.08, 0.5], [T_TOSS, 0.5], [T_TOSS + 0.08, 0.0], [LENGTH, 0.0]],
		"L": [[0.0, 0.0], [1.0, 0.2], [T_OPEN - 0.1, 0.55], [T_OPEN + 0.1, 0.85], [1.9, 0.2], [T_WIPE - 0.2, 0.7],
				[T_WIPE_END + 0.2, 0.7], [7.0, 0.0], [LENGTH, 0.0]],
	})
	return a


# --- Puszka po wyrzuceniu ---------------------------------------------------------------

class CanBody extends RigidBody3D:
	const LIFETIME: float = 60.0
	const CLANK: String = "res://assets/audio/emotes/can_clank.wav"

	var crushed: float = 1.0   ## skala Y (1 = cała, ~0.4 = zgnieciona)
	var opened: bool = true
	var _age: float = 0.0
	var _sfx: AudioStreamPlayer3D
	var _clank_cd: float = 0.0

	func _init() -> void:
		add_to_group("beer_cans")
		mass = 0.05
		collision_layer = 0
		collision_mask = 1 | 4  # świat i przedmioty
		continuous_cd = true
		contact_monitor = true
		max_contacts_reported = 2
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.45
		pm.friction = 0.6
		physics_material_override = pm
		angular_damp = 0.8

	func _ready() -> void:
		var can: Node3D = EmoteBeer.build_can()
		var body: Node3D = can.get_node("Body")
		body.scale = Vector3(lerpf(EmoteBeer.CRUSH_XZ, 1.0, (crushed - EmoteBeer.CRUSH_Y) / (1.0 - EmoteBeer.CRUSH_Y)),
				crushed, lerpf(EmoteBeer.CRUSH_XZ * 0.92, 1.0, (crushed - EmoteBeer.CRUSH_Y) / (1.0 - EmoteBeer.CRUSH_Y)))
		body.rotation.z = deg_to_rad(9.0) * (1.0 - crushed) / (1.0 - EmoteBeer.CRUSH_Y)
		(body.get_node("Hole") as Node3D).visible = opened
		add_child(can)
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = EmoteBeer.CAN_RADIUS * body.scale.x
		cyl.height = EmoteBeer.CAN_HEIGHT * crushed
		shape.shape = cyl
		add_child(shape)
		if ResourceLoader.exists(CLANK):
			_sfx = AudioStreamPlayer3D.new()
			_sfx.stream = load(CLANK)
			_sfx.unit_size = 3.0
			_sfx.max_distance = 25.0
			add_child(_sfx)
		body_entered.connect(_on_hit)

	func _on_hit(_other: Node) -> void:
		var speed: float = linear_velocity.length()
		if _sfx == null or _clank_cd > 0.0 or speed < 0.6:
			return
		_clank_cd = 0.12
		_sfx.volume_db = linear_to_db(clampf(speed / 5.0, 0.15, 1.0))
		_sfx.pitch_scale = randf_range(0.9, 1.15)
		_sfx.play()

	func _process(delta: float) -> void:
		_age += delta
		_clank_cd = maxf(0.0, _clank_cd - delta)
		if _age > LIFETIME:
			queue_free()
