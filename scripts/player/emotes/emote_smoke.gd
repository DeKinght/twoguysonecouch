class_name EmoteSmoke
extends EmoteFx
## Emotka "Fajka": wyjęcie papierosa, odpalenie zapalniczką (pierwsze krzesanie nie wychodzi),
## zaciągnięcie, dym ustami, drugi buch, dym nosem i pstryknięcie kiepa przed siebie.
## Kiep to prawdziwa bryła fizyczna, tli się jeszcze chwilę na ziemi.

const LENGTH: float = 9.7

# Oś czasu [s] - animacja (build_animation) i efekty muszą się zgadzać.
const T_CIG_OUT: float = 0.6       ## papieros pojawia się w dłoni (kieszeń)
const T_TO_LIPS: float = 1.25      ## papieros w ustach
const T_LIGHTER_OUT: float = 1.85  ## zapalniczka w dłoni
const T_FAIL: float = 2.75         ## pierwsze krzesanie - same iskry
const T_FLAME: float = 3.05        ## drugie - płomień
const T_FLAME_OFF: float = 3.6
const T_LIT: float = 3.3           ## papieros się żarzy
const T_LIGHTER_IN: float = 3.95   ## zapalniczka do kieszeni
const T_TAKE: float = 4.6          ## dłoń przy ustach - bierze papierosa, pierwszy buch
const T_DRAG1_END: float = 5.3
const T_EXHALE: float = 5.85       ## wydech ustami (strumień + kółka)
const T_EXHALE_END: float = 6.4
const T_PUFF: float = 6.45         ## ostatni kłąb dymu
const T_DRAG2: float = 7.4
const T_DRAG2_END: float = 7.9
const T_NOSE: float = 8.05         ## wydech nosem
const T_FLICK: float = 8.66        ## pstryknięcie kiepa
const MAX_BUTTS: int = 40

## Wymiary papierosa [m] (lekko przesadzone, żeby było go widać).
const CIG_RADIUS: float = 0.0068
const FILTER_LEN: float = 0.028
const PAPER_LEN: float = 0.072
## Gdzie są usta względem kości głowy (w osiach postaci, poza spoczynkowa).
const MOUTH_OFFSET: Vector3 = Vector3(0.03, 0.05, -0.2)
const NOSE_OFFSET: Vector3 = Vector3(0.0, 0.135, -0.19)
## Siła pstryknięcia kiepa [m/s].
const FLICK_SPEED: float = 7.5
const FLICK_UP: float = 2.4

var _cig: Node3D
var _paper: MeshInstance3D
var _ember: MeshInstance3D
var _ember_mat: StandardMaterial3D
var _ember_light: OmniLight3D
var _lighter: Node3D
var _flame: MeshInstance3D
var _flame_light: OmniLight3D
var _wisp: GPUParticles3D
var _sparks: GPUParticles3D

var _at_hand: Dictionary
var _at_mouth: Dictionary
var _at_lighter: Dictionary
var _at_head: Dictionary
var _cig_gone: bool = false


func _init() -> void:
	super()
	length = LENGTH


func begin() -> void:
	var hand: String = model.bone_name("Hand.R")
	var head: String = model.bone_name("Head")
	var head_rest: Transform3D = model.bone_transform(head, true)
	var hand_rest: Transform3D = model.bone_transform(hand, true)

	# Papieros między palcem wskazującym i środkowym, w poprzek palców, żarem od wierzchu dłoni.
	var finger_point: Vector3 = hand_rest.origin + Vector3(0, -0.07, 0)
	var finger_dir: Vector3 = Vector3.DOWN
	var index_side: Vector3 = Vector3.FORWARD
	var idx2: String = "mixamorig_RightHandIndex2"
	var mid2: String = "mixamorig_RightHandMiddle2"
	var mid1: String = "mixamorig_RightHandMiddle1"
	if model.has_bone(idx2) and model.has_bone(mid2) and model.has_bone(mid1):
		var i2: Vector3 = model.bone_transform(idx2, true).origin
		var m2: Vector3 = model.bone_transform(mid2, true).origin
		var m1: Vector3 = model.bone_transform(mid1, true).origin
		finger_point = (i2 + m2) * 0.5
		finger_dir = (m2 - m1).normalized()
		index_side = (i2 - m2).normalized()
	var tip_dir: Vector3 = finger_dir.cross(index_side).normalized()
	var cig_basis: Basis = basis_along(tip_dir)
	_at_hand = attach(hand, Transform3D(cig_basis, finger_point - tip_dir * (FILTER_LEN + 0.004)))

	# W ustach: filtr w wargach, papieros do przodu, lekko w dół i w bok (klasyka).
	var mouth: Vector3 = head_rest.origin + MOUTH_OFFSET
	var lips_dir := Vector3(0.3, -0.45, -1.0).normalized()
	_at_mouth = attach(head, Transform3D(basis_along(lips_dir), mouth - lips_dir * 0.012))
	_at_head = attach(head, Transform3D(Basis.IDENTITY, head_rest.origin))

	# Zapalniczka w pięści, płomieniem do góry.
	var fist: Vector3 = hand_rest.origin + Vector3(0, -0.05, 0)
	if model.has_bone(mid1):
		fist = model.bone_transform(mid1, true).origin
	_at_lighter = attach(hand, Transform3D(Basis.IDENTITY, fist))

	_build_cigarette()
	_build_lighter()
	_wisp = smoke_emitter(18, 2.2, 0.05, 2.6, Color(0.85, 0.86, 0.9), Vector3.UP, 8.0, 0.05, 0.12, 0.25)
	add_child(_wisp)
	_sparks = _make_sparks(14)
	add_child(_sparks)
	update(-1.0, 0.0)


func update(prev: float, t: float) -> void:
	# --- papieros: kieszeń -> dłoń -> usta -> dłoń -> pstryk
	var cig_visible: bool = t >= T_CIG_OUT and t < T_FLICK and not _cig_gone
	_cig.visible = cig_visible
	if cig_visible:
		var in_mouth: bool = t >= T_TO_LIPS and t < T_TAKE
		_cig.global_transform = place(_at_mouth if in_mouth else _at_hand)
		_set_paper(_paper_len(t))
	var lit: bool = cig_visible and t >= T_LIT
	_ember.visible = lit
	var glow: float = _glow(t)
	_ember_mat.emission_energy_multiplier = 2.0 + glow * 6.0
	_ember_light.visible = lit
	_ember_light.light_energy = 0.02 + glow * 0.08
	_wisp.emitting = lit
	if lit:
		_wisp.global_position = _ember.global_position

	# --- zapalniczka
	var lighter_visible: bool = t >= T_LIGHTER_OUT and t < T_LIGHTER_IN
	_lighter.visible = lighter_visible
	if lighter_visible:
		var p: Transform3D = place(_at_lighter)
		_lighter.global_transform = Transform3D(Basis(Vector3.UP, model.global_rotation.y), p.origin)
	var flame_on: bool = t >= T_FLAME and t < T_FLAME_OFF
	_flame.visible = flame_on
	_flame_light.visible = flame_on
	if flame_on:
		var flicker: float = 0.85 + 0.3 * sin(t * 53.0) * sin(t * 31.0)
		_flame.scale = Vector3(1.0, flicker, 1.0)
		_flame_light.light_energy = 0.5 * flicker

	# --- zdarzenia
	if crossed(prev, t, T_CIG_OUT):
		play("pack")
	if crossed(prev, t, T_FAIL):
		play("lighter_fail")
		_sparks.global_position = _flame.global_position
		_sparks.restart()
	if crossed(prev, t, T_FLAME):
		play("lighter")
		_sparks.global_position = _flame.global_position
		_sparks.restart()
	if crossed(prev, t, T_LIT + 0.15):
		smoke_burst(_mouth_pos(), forward() + Vector3.UP * 0.6, 0.35, 5, 0.07, 1.4)
	if crossed(prev, t, T_TAKE) or crossed(prev, t, T_DRAG2):
		play("inhale")
	if crossed(prev, t, T_EXHALE):
		play("exhale")
		# strumień przed siebie i lekko w górę (głowa jest odchylona)
		smoke_burst(_mouth_pos(), forward() + Vector3.UP * 0.35, 1.4, 40, 0.09, 1.7, 9.0, Color(0.95, 0.95, 0.98), 0.65)
	if crossed(prev, t, T_PUFF):
		# końcówka wydechu: luźny kłąb, który rozpływa się w powietrzu
		smoke_burst(_mouth_pos(), forward() + Vector3.UP * 0.45, 0.7, 12, 0.11, 2.2, 22.0)
	if crossed(prev, t, T_NOSE):
		play("exhale_nose")
		var side: Vector3 = model.global_basis.x * 0.018
		var down: Vector3 = forward() * 0.6 + Vector3.DOWN
		smoke_burst(_nose_pos() + side, down, 0.8, 8, 0.06, 1.5, 10.0)
		smoke_burst(_nose_pos() - side, down, 0.8, 8, 0.06, 1.5, 10.0)
	if crossed(prev, t, T_FLICK) and not _cig_gone:
		play("flick")
		_spawn_butt(_cig.global_transform, forward() * FLICK_SPEED + Vector3.UP * FLICK_UP, true)



func finish(cancelled: bool) -> void:
	# Przerwana w trakcie palenia: papieros wypada z ręki / ust i tli się na ziemi.
	if cancelled and _cig != null and _cig.visible and _ember.visible:
		_spawn_butt(_cig.global_transform, forward() * 0.6 + Vector3.UP * 0.4, false)


func _mouth_pos() -> Vector3:
	return place(_at_head) * (MOUTH_OFFSET + Vector3(0, 0, -0.02))


func _nose_pos() -> Vector3:
	return place(_at_head) * NOSE_OFFSET


## Jak bardzo żarzy się papieros (0 = tli się, 1 = zaciąganie).
func _glow(t: float) -> float:
	for w: Array in [[T_LIT - 0.1, T_LIT + 0.4], [T_TAKE, T_DRAG1_END], [T_DRAG2, T_DRAG2_END]]:
		if t >= w[0] and t < w[1]:
			return 0.6 + 0.4 * sin((t - w[0]) * 14.0) * 0.5 + 0.2
	return 0.0


## Papieros się wypala: długość bibułki w czasie (najszybciej przy zaciąganiu).
func _paper_len(t: float) -> float:
	var pts: Array = [[T_LIT, 1.0], [T_TAKE, 0.94], [T_DRAG1_END, 0.72], [T_DRAG2, 0.66],
			[T_DRAG2_END, 0.45], [LENGTH, 0.42]]
	var k: float = 1.0
	for i in range(pts.size() - 1):
		if t >= pts[i][0]:
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			k = lerpf(a[1], b[1], clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0))
	return PAPER_LEN * k


func _set_paper(len_m: float) -> void:
	_paper.scale = Vector3(1.0, len_m / PAPER_LEN, 1.0)
	_paper.position.y = FILTER_LEN + len_m * 0.5
	_ember.position.y = FILTER_LEN + len_m


# --- Rekwizyty --------------------------------------------------------------------------

## Papieros wzdłuż +Y: filtr od y=0, bibułka, żar na końcu.
func _build_cigarette() -> void:
	_cig = Node3D.new()
	_cig.name = "Cigarette"
	add_child(_cig)
	var filter: MeshInstance3D = cylinder(CIG_RADIUS, FILTER_LEN, mat(Color(0.86, 0.55, 0.25)))
	filter.position.y = FILTER_LEN * 0.5
	_cig.add_child(filter)
	_paper = cylinder(CIG_RADIUS, PAPER_LEN, mat(Color(0.96, 0.95, 0.92)))
	_cig.add_child(_paper)
	_ember_mat = mat(Color(1.0, 0.35, 0.08), 3.0)
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = CIG_RADIUS * 1.05
	ember_mesh.height = CIG_RADIUS * 1.4
	ember_mesh.radial_segments = 8
	ember_mesh.rings = 4
	ember_mesh.material = _ember_mat
	_ember = MeshInstance3D.new()
	_ember.mesh = ember_mesh
	_ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cig.add_child(_ember)
	_ember_light = OmniLight3D.new()
	_ember_light.light_color = Color(1.0, 0.45, 0.15)
	_ember_light.omni_range = 0.25
	_ember_light.shadow_enabled = false
	_ember.add_child(_ember_light)
	_set_paper(PAPER_LEN)


## Plastikowa zapalniczka z metalową główką; płomień nad nią.
func _build_lighter() -> void:
	_lighter = Node3D.new()
	_lighter.name = "Lighter"
	add_child(_lighter)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.026, 0.06, 0.014)
	box.material = mat(Color(0.85, 0.12, 0.1, 1.0))
	body.mesh = box
	_lighter.add_child(body)
	var head := MeshInstance3D.new()
	var head_box := BoxMesh.new()
	head_box.size = Vector3(0.027, 0.014, 0.015)
	var metal: StandardMaterial3D = mat(Color(0.75, 0.76, 0.8))
	metal.metallic = 0.9
	metal.roughness = 0.3
	head_box.material = metal
	head.mesh = head_box
	head.position.y = 0.037
	_lighter.add_child(head)
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.009
	flame_mesh.height = 0.04
	var flame_mat: StandardMaterial3D = mat(Color(1.0, 0.72, 0.2, 0.9), 4.0, true)
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_mesh.material = flame_mat
	_flame = MeshInstance3D.new()
	_flame.mesh = flame_mesh
	_flame.position.y = 0.062
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lighter.add_child(_flame)
	_flame_light = OmniLight3D.new()
	_flame_light.light_color = Color(1.0, 0.6, 0.25)
	_flame_light.omni_range = 0.9
	_flame.add_child(_flame_light)


static func _make_sparks(amount: int) -> GPUParticles3D:
	var p: GPUParticles3D = sparks_emitter(amount)
	p.one_shot = true
	p.explosiveness = 0.9
	return p


## Kiep jako bryła: leci, odbija się, tli się jeszcze chwilę.
func _spawn_butt(from: Transform3D, velocity: Vector3, flicked: bool) -> void:
	_cig_gone = true
	if _cig != null:
		_cig.visible = false
	var butts: Array[Node] = get_tree().get_nodes_in_group("cig_butts")
	if butts.size() >= MAX_BUTTS:
		butts[0].queue_free()
	var butt := CigButt.new()
	butt.paper_len = maxf(_paper_len(T_FLICK) * 0.45, 0.012)
	_world_root().add_child(butt)
	butt.global_transform = from
	var body := model.get_parent() as CharacterBody3D
	var carry: Vector3 = body.velocity if body != null else Vector3.ZERO
	butt.linear_velocity = velocity + carry
	if flicked:
		butt.angular_velocity = model.global_basis.x * randf_range(25.0, 40.0) \
				+ Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		butt.trail(0.7)


# --- Animacja ---------------------------------------------------------------------------

## Kąty jak w CharacterModel (stopnie, X/Y/Z): +X na ramieniu = do przodu, +X na przedramieniu
## = zgięcie łokcia, +X na głowie = odchylenie do tyłu, -X na kręgosłupie = pochylenie.
static func build_animation(m: CharacterModel) -> Animation:
	var base: Dictionary = {
		"UpperArm.L": Vector3(0, 0, -6), "UpperArm.R": Vector3(0, 0, 6),
		"LowerArm.L": Vector3(12, 0, 0), "LowerArm.R": Vector3(12, 0, 0),
		"Hand.R": Vector3.ZERO, "Hand.L": Vector3.ZERO,
		"Head": Vector3.ZERO, "Neck": Vector3.ZERO, "Chest": Vector3.ZERO, "Spine": Vector3.ZERO,
	}
	# Ręce ustawiane kierunkami (łokieć: u, przedramię: f, w osiach postaci) - patrz _pose.
	# Robotnik ma krótkie ręce i duży brzuch: łokcie zawsze idą w bok i do przodu, a do ust
	# sięga głównie pochylenie i obrót głowy, nie ręka.
	var l_rest: Array = [Vector3(-0.32, -0.94, 0.05), Vector3(-0.2, -0.93, -0.3), Vector3.ZERO]
	var torso_drag: Dictionary = {"Spine": Vector3(-6, 0, 0), "Chest": Vector3(-3, 14, 0),
			"Neck": Vector3(-2, -8, 0), "Head": Vector3(-3, -14, -8)}
	var torso_light: Dictionary = {"Spine": Vector3(-6, 0, 0), "Chest": Vector3(-4, 0, 0),
			"Neck": Vector3(-4, 0, 0), "Head": Vector3(-6, 0, 0)}
	var torso_exhale: Dictionary = {"Head": Vector3(20, 0, 0), "Chest": Vector3(7, 0, 0), "Spine": Vector3(3, 0, 0)}
	var r_pocket: Array = [Vector3(0.42, -0.9, 0.1), Vector3(0.18, -0.95, -0.25), Vector3(10, 0, 0)]
	var r_mouth: Array = [Vector3(0.62, -0.42, -0.66), Vector3(-0.76, 0.1, -0.64), Vector3(-20, 0, 0)]
	var r_hold: Array = [Vector3(0.5, -0.82, -0.27), Vector3(-0.08, 0.35, -0.93), Vector3(-20, 0, 0)]
	var r_light: Array = [Vector3(0.58, -0.45, -0.68), Vector3(-0.72, 0.04, -0.69), Vector3(-10, 0, 0)]
	var l_light: Array = [Vector3(-0.58, -0.45, -0.68), Vector3(0.72, 0.04, -0.69), Vector3.ZERO]
	var r_windup: Array = [Vector3(0.42, -0.3, -0.86), Vector3(0.05, 0.75, -0.66), Vector3(-50, 0, 0)]
	var r_flick: Array = [Vector3(0.35, -0.15, -0.92), Vector3(0.08, 0.1, -0.99), Vector3(40, 0, 0)]

	var pocket: Dictionary = _pose({}, r_pocket, l_rest)
	var mouth: Dictionary = _pose(torso_drag, r_mouth, l_rest)
	var hold: Dictionary = _pose({}, r_hold, l_rest)
	var hold_exhale: Dictionary = _pose(torso_exhale, r_hold, l_rest)
	var hold_nose: Dictionary = _pose({"Head": Vector3(-8, 0, 0)}, r_hold, l_rest)
	var light: Dictionary = _pose(torso_light, r_light, l_light)
	var strike: Dictionary = _with(light, {"Hand.R": Vector3(5, 0, 0)})
	var windup: Dictionary = _pose({"Chest": Vector3(0, 10, 0)}, r_windup, l_rest)
	var flick: Dictionary = _pose({"Chest": Vector3(-4, -8, 0)}, r_flick, l_rest)
	var pocket_up: Dictionary = _pose({"Head": Vector3(4, 0, 0)}, r_pocket, l_rest)

	var keys: Array = [
		[0.0, {}],
		[0.45, pocket],
		[T_CIG_OUT + 0.1, pocket],
		[T_TO_LIPS, mouth],
		[T_TO_LIPS + 0.2, mouth],
		[T_LIGHTER_OUT, pocket],
		[T_LIGHTER_OUT + 0.15, pocket],
		[2.5, light],
		[T_FAIL - 0.05, light],
		[T_FAIL + 0.08, strike],
		[T_FLAME - 0.05, light],
		[T_FLAME + 0.08, strike],
		[T_FLAME_OFF, light],
		[T_LIGHTER_IN, pocket_up],
		[4.15, pocket],
		[T_TAKE, mouth],
		[T_DRAG1_END, mouth],
		[T_EXHALE - 0.1, hold],
		[T_EXHALE + 0.25, hold_exhale],
		[T_EXHALE_END + 0.6, hold_exhale],
		[7.1, hold],
		[T_DRAG2, mouth],
		[T_DRAG2_END, mouth],
		[T_NOSE + 0.1, hold_nose],
		[8.45, windup],
		[T_FLICK - 0.06, windup],
		[T_FLICK + 0.04, flick],
		[T_FLICK + 0.35, flick],
		[LENGTH - 0.15, {}],
		[LENGTH, {}],
	]
	var rots: Dictionary = {}
	for bone: String in base:
		var track: Array = []
		for k: Array in keys:
			track.append([k[0], (k[1] as Dictionary).get(bone, base[bone])])
		rots[bone] = track
	# Lekki oddech w miejscu (biodra minimalnie w dół i w górę).
	var hips: Array = [[0.0, Vector3.ZERO], [LENGTH * 0.25, Vector3(0, -0.008, 0)], [LENGTH * 0.5, Vector3.ZERO],
			[LENGTH * 0.75, Vector3(0, -0.008, 0)], [LENGTH, Vector3.ZERO]]
	return m._make(LENGTH, rots, hips, false)


static func _with(a: Dictionary, b: Dictionary) -> Dictionary:
	return a.merged(b, true)


## Poza z tułowiem (kąty jak w CharacterModel) i rękami podanymi kierunkami:
## arm = [u, f, dłoń]: u = kierunek ramienia (bark -> łokieć), f = przedramienia (łokieć ->
## nadgarstek), oba w osiach postaci (+X w prawo, +Y w górę, -Z do przodu), dłoń = kąty.
## Kąty ramienia i zgięcie łokcia liczymy z kierunków, z poprawką na pochylenie tułowia
## (ramię jest dzieckiem klatki) - łokieć ląduje dokładnie tam, gdzie chcemy.
static func _pose(torso: Dictionary, right: Array, left: Array = []) -> Dictionary:
	var out: Dictionary = torso.duplicate()
	var parent: Basis = _euler_basis(torso.get("Spine", Vector3.ZERO)) * _euler_basis(torso.get("Chest", Vector3.ZERO))
	for side: Array in [["R", right], ["L", left]]:
		var arm: Array = side[1]
		if arm.is_empty():
			continue
		var u: Vector3 = (parent.inverse() * (arm[0] as Vector3)).normalized()
		var f: Vector3 = (parent.inverse() * (arm[1] as Vector3)).normalized()
		var w: Vector3 = f - u * f.dot(u)  # kierunek zgięcia (prostopadły do ramienia)
		if w.length() < 0.01:
			w = Vector3.FORWARD - u * Vector3.FORWARD.dot(u)
		w = w.normalized()
		# Kość w spoczynku zwisa w -Y, łokieć zgina się w stronę -Z: -Y -> u, -Z -> w.
		var b := Basis(u.cross(w), -u, -w).orthonormalized()
		var e: Vector3 = b.get_euler()
		out["UpperArm." + side[0]] = Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))
		out["LowerArm." + side[0]] = Vector3(rad_to_deg(u.angle_to(f)), 0, 0)
		out["Hand." + side[0]] = arm[2]
	return out


static func _euler_basis(deg: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))


# --- Kiep -------------------------------------------------------------------------------

class CigButt extends RigidBody3D:
	## Ile sekund żar się jeszcze tli i po ilu kiep znika.
	const EMBER_TIME: float = 6.0
	const LIFETIME: float = 60.0

	var paper_len: float = 0.02
	var _age: float = 0.0
	var _ember_mat: StandardMaterial3D
	var _ember: MeshInstance3D
	var _wisp: GPUParticles3D
	var _trail: GPUParticles3D
	var _trail_left: float = 0.0

	func _init() -> void:
		add_to_group("cig_butts")
		mass = 0.01
		collision_layer = 0
		collision_mask = 1 | 4  # świat i przedmioty
		continuous_cd = true
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.35
		pm.friction = 0.9
		physics_material_override = pm
		angular_damp = 1.5

	func _ready() -> void:
		var total: float = FILTER_LEN + paper_len
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(CIG_RADIUS * 2.0, total, CIG_RADIUS * 2.0)
		shape.shape = box
		shape.position.y = total * 0.5
		add_child(shape)
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = Vector3(0, total * 0.4, 0)
		var filter: MeshInstance3D = EmoteFx.cylinder(CIG_RADIUS, FILTER_LEN, EmoteFx.mat(Color(0.86, 0.55, 0.25)))
		filter.position.y = FILTER_LEN * 0.5
		add_child(filter)
		var paper: MeshInstance3D = EmoteFx.cylinder(CIG_RADIUS, paper_len, EmoteFx.mat(Color(0.93, 0.92, 0.88)))
		paper.position.y = FILTER_LEN + paper_len * 0.5
		add_child(paper)
		_ember_mat = EmoteFx.mat(Color(1.0, 0.35, 0.08), 3.0)
		var em := SphereMesh.new()
		em.radius = CIG_RADIUS * 1.05
		em.height = CIG_RADIUS * 1.4
		em.radial_segments = 8
		em.rings = 4
		em.material = _ember_mat
		_ember = MeshInstance3D.new()
		_ember.mesh = em
		_ember.position.y = total
		add_child(_ember)
		_wisp = EmoteFx.smoke_emitter(10, 1.8, 0.04, 2.4, Color(0.85, 0.86, 0.9), Vector3.UP, 10.0, 0.04, 0.1, 0.25)
		_ember.add_child(_wisp)
		_wisp.emitting = true

	## Smuga iskier za lecącym kiepem.
	func trail(seconds: float) -> void:
		_trail_left = seconds
		_trail = EmoteFx.sparks_emitter(30, 0.3, 180.0, 0.05, 0.3, 2.0)
		_ember.add_child(_trail)
		_trail.emitting = true

	func _process(delta: float) -> void:
		_age += delta
		if _trail != null:
			_trail_left -= delta
			_trail.emitting = _trail_left > 0.0
		var heat: float = clampf(1.0 - _age / EMBER_TIME, 0.0, 1.0)
		_ember_mat.emission_energy_multiplier = 0.2 + heat * (2.5 + 0.8 * sin(_age * 9.0))
		_ember_mat.albedo_color = Color(0.35, 0.33, 0.32).lerp(Color(1.0, 0.35, 0.08), heat)
		_ember_mat.emission = _ember_mat.albedo_color
		_wisp.emitting = heat > 0.15
		if _age > LIFETIME:
			queue_free()
