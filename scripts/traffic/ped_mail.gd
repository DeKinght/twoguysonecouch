class_name PedMail
extends Node3D
## Listonosz w pracy ("mail" w Pedestrian.VARIANTS): idzie chodnikiem od furtki do furtki, przy każdej skrzynce staje, wyjmuje list z torby
## na lewym biodrze i wrzuca go do środka. Na rogach skręca tam, gdzie skrzynki jeszcze czekają (mail_way). Skrzynkę, której nie ma (ktoś ją wybił
## albo zabrał), zastaje z oburzeniem. Przewrócony rozsypuje listy po chodniku, a wstając, zbiera je z powrotem.
##
## Host decyduje (walk), reszta widzi gest "mail" (PedSocial._rpc_gesture) - z jego czasu wynika ręka, koperta i klapnięcie skrzynki.

const BOXES: Array = ["skrzynka_0", "skrzynka_1", "skrzynka_2"]
const STAND: float = 0.74            ## [m] od środka skrzynki, po stronie chodnika
const SEEK: float = 2.6              ## skrzynka stoi przy odcinku chodnika, gdy jest od niego nie dalej niż tyle [m]
const REACH: float = 3.3             ## z tylu metrów do niej skręca (idzie trochę obok środka chodnika)
const GIVE_UP: float = 9.0
const SERVED: float = 420.0          ## przez tyle sekund nikt już do tej skrzynki nie zagląda
const MUTTER: float = 0.3            ## tak często coś mruknie, gdy ktoś jest w pobliżu
## Przebieg gestu [s]: ręka w torbie, list przed sobą, list w skrzynce, koniec.
const TAKE: float = 0.55
const SLOT: float = 1.5
const DONE: float = 2.1
const TURN: float = 0.5              ## najpierw odwraca się do skrzynki
const LETTER := Vector3(0.15, 0.004, 0.1)
const LETTERS: int = 7               ## tyle wysypuje się z torby
const PAPERS: Array = [["f1ece0", "b8302a"], ["e8d9b4", "2f5fa8"], ["f3f1ec", "2f7a45"], ["efc7cf", "8c3a5a"]]   ## [papier, znaczek]

static var _mesh: Array[ArrayMesh] = []

var ped: Pedestrian
var spot := Vector3.ZERO             ## skrzynka, przy której właśnie jest
var _box: int = -1                   ## jej numer w GardenProps; -1 - po prostu idzie
var _seek_t: float = 0.0
var _way_t: float = 0.0
var _post_t: float = -1.0            ## od kiedy przy niej stoi; -1 - jeszcze idzie
var _letter: MeshInstance3D
var _loose: Array[RigidBody3D] = []
var _dropped: CPUParticles3D
var _clap: AudioStreamPlayer3D
var _rang: bool = true


static func attach(to: Pedestrian) -> PedMail:
	var m := PedMail.new()
	m.name = "Mail"
	m.ped = to
	to.add_child(m)
	return m


func _ready() -> void:
	_letter = MeshInstance3D.new()
	_letter.mesh = mesh_of(ped.id % PAPERS.size())
	_letter.top_level = true
	_letter.visible = false
	_letter.visibility_range_end = 40.0
	add_child(_letter)
	_clap = AudioStreamPlayer3D.new()
	_clap.stream = load("res://assets/audio/items/klapka.wav")
	_clap.unit_size = 4.0
	_clap.max_distance = 26.0
	_clap.volume_db = -5.0
	add_child(_clap)


func _exit_tree() -> void:
	_gather()


# --- Host ---------------------------------------------------------------------------------------------------------

func busy() -> bool:
	return _box >= 0


## Idzie chodnikiem: skręca do skrzynki, staje i wrzuca list.
func walk(dt: float) -> void:
	if _box >= 0:
		_visit(dt)
		return
	_seek_t -= dt
	if _seek_t > 0.0:
		return
	_seek_t = 0.25
	if ped.persistent or ped.crew or ped.busy or ped.awaited or ped.has_goal or not ped.route.is_empty() or ped.pause_t > 0.0 \
			or ped._hurry_t > 0.0 or ped._on_road or ped.node_a < 0 or ped.sit.bench != null:
		return
	var at: Vector3 = ped.global_position
	for b: Array in ped.manager.mailboxes_near(at):
		var to: Vector3 = ((b[1] as Vector3) - at) * Vector3(1, 0, 1)
		var d: float = to.length()
		if d > REACH or ped.manager.mail_served(b[0]):
			continue
		if d > 0.3 and ped._clear_dist(at, to / d, d) < d - 0.02:
			# Minął ją i nie ma do niej dojścia (ktoś postawił szafę): daje sobie z nią spokój, zamiast w kółko po nią wracać.
			if to.dot(ped.facing()) < -1.0:
				ped.manager.mail_done[b[0]] = ped.manager.time
			continue
		_box = b[0]
		spot = b[2]
		_way_t = 0.0
		_post_t = -1.0
		ped.has_goal = true
		ped.goal = b[1]
		ped.goal_slack = 0.1
		return


func _visit(dt: float) -> void:
	if ped.busy:
		if _post_t >= 0.0:
			leave(true)        # ktoś go zagadał, gdy już wrzucał
		return
	if _post_t < 0.0:
		if ped.pause_t > 0.0:
			return
		_way_t += dt
		if ((ped.goal - ped.global_position) * Vector3(1, 0, 1)).length() < 0.2:
			ped.has_goal = false
			ped.goal_slack = 0.55
			_post_t = 0.0
		elif _way_t > GIVE_UP:
			leave(true)
		return
	var was: float = _post_t
	_post_t += dt
	ped.pause_t = 0.3
	ped.face_on = true
	ped.face_target = spot
	if was < TURN and _post_t >= TURN:
		if ped.manager.gen.props.is_knocked(_box):
			var social: PedSocial = ped.manager.social
			leave(true)
			social.on_mail(ped, true)
			return
		ped.manager.social._gesture(ped, "mail")
	elif _post_t >= TURN + DONE:
		leave(true)
		if randf() < MUTTER:
			ped.manager.social.on_mail(ped, false)


## Odchodzi od skrzynki. `done` - nie wraca do niej przez SERVED sekund.
func leave(done: bool) -> void:
	if _box < 0:
		return
	if done:
		ped.manager.mail_done[_box] = ped.manager.time
	_box = -1
	_post_t = -1.0
	_seek_t = 0.8
	if ped.has_goal and ped.chasing == null and not ped.persistent:
		ped.has_goal = false
		ped.goal_slack = 0.55
	if ped.gesture == "mail":
		ped.manager.social._gesture(ped, "")


# --- U wszystkich -------------------------------------------------------------------------------------------------

## Gdzie jest lewy nadgarstek w chwili `t` gestu: torba na biodrze, list przed sobą, otwór skrzynki.
func wrist(t: float, h: float, fwd: Vector3, left: Vector3) -> Vector3:
	var base: Vector3 = ped.global_position
	var sack: Vector3 = base + Vector3.UP * (0.575 - 0.03 * sin(clampf(t / TAKE, 0.0, 1.0) * PI)) * h + left * 0.2 * h - fwd * 0.005 * h
	var chest: Vector3 = base + Vector3.UP * 0.74 * h + left * 0.12 * h + fwd * 0.2 * h
	var slot: Vector3 = base + Vector3.UP * 0.8 * h + left * 0.03 * h + fwd * (0.25 + 0.06 * smoothstep(SLOT - 0.25, SLOT, t)) * h
	var k: float = smoothstep(TAKE, SLOT - 0.25, t)
	return sack.lerp(chest, k).lerp(chest.lerp(slot, k), k)


## Co klatkę po ułożeniu rąk: list w dłoni i klapnięcie skrzynki, gdy wpada do środka.
func pose() -> void:
	var t: float = ped._gest_t if ped._gest_last == "mail" and ped._gest_w > 0.3 else -1.0
	_letter.visible = t > TAKE and t < SLOT
	if _letter.visible:
		var g: Transform3D = ped.grip(1)
		var fwd: Vector3 = -ped.global_basis.z.normalized()
		var flat := Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)) * Basis(Vector3.BACK, 0.6) * Basis(Vector3.UP, PI * 0.5)   # lekko na ukos, żeby było go widać
		_letter.global_transform = Transform3D(flat.scaled(Vector3.ONE * ped.size), g.origin + fwd * 0.07 * ped.size)
		_rang = false
	elif not _rang and t >= SLOT:
		_rang = true
		_clap.pitch_scale = randf_range(0.92, 1.08)
		_clap.play()


## Leci na ziemię: listy z torby sypią się po chodniku (każdy gracz liczy je u siebie).
func drop(push: Vector3) -> void:
	_gather()
	_letter.visible = false
	_rang = true
	var hips: int = ped.skeleton.find_bone("mixamorig_Hips")
	var at: Vector3 = ped.skeleton.global_transform * ped.skeleton.get_bone_global_pose(hips).origin - ped.global_basis.x.normalized() * 0.24
	for i in LETTERS:
		var b := RigidBody3D.new()
		b.name = "Letter%d" % i
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 0.05
		b.linear_damp = 1.1
		b.angular_damp = 2.0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(LETTER.x, 0.014, LETTER.z) * ped.size
		cs.shape = box
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_of(randi() % PAPERS.size())
		mi.scale = Vector3.ONE * ped.size
		mi.visibility_range_end = 45.0
		b.add_child(mi)
		ped.get_parent().add_child(b)
		b.global_transform = Transform3D(Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))), at + Vector3.UP * 0.035 * i)
		b.linear_velocity = push.limit_length(4.0) * randf_range(0.2, 0.7) + Vector3(randf_range(-1.3, 1.3), randf_range(1.2, 2.6), randf_range(-1.3, 1.3))
		b.angular_velocity = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
		_loose.append(b)
	if _dropped == null:
		_dropped = Briefcase._papers()
		_dropped.top_level = true
		add_child(_dropped)
	_dropped.global_position = at
	_dropped.restart()


## Wstał i wszystko pozbierał.
func take_back() -> void:
	_gather()


func _gather() -> void:
	for b: RigidBody3D in _loose:
		if is_instance_valid(b):
			b.queue_free()
	_loose.clear()


# --- Koperta ------------------------------------------------------------------------------------------------------

## Koperta na płasko: z jednej strony znaczek i adres, z drugiej klapka. Kolory w wierzchołkach, jeden materiał.
static func mesh_of(kind: int) -> ArrayMesh:
	if _mesh.is_empty():
		for p: Array in PAPERS:
			_mesh.append(_envelope(Color(p[0]), Color(p[1])))
	return _mesh[kind]


static func _envelope(paper: Color, stamp: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: Vector3 = LETTER * 0.5
	for s: float in [1.0, -1.0]:
		_quad(st, [Vector3(-h.x, h.y * s, -h.z), Vector3(h.x, h.y * s, -h.z), Vector3(h.x, h.y * s, h.z), Vector3(-h.x, h.y * s, h.z)], Vector3.UP * s, paper)
		for side: Vector3 in [Vector3(0, 0, s), Vector3(s, 0, 0)]:
			var u: Vector3 = Vector3(h.x, 0, 0) if side.x == 0.0 else Vector3(0, 0, h.z)
			var c: Vector3 = side * h
			_quad(st, [c - u - Vector3.UP * h.y, c + u - Vector3.UP * h.y, c + u + Vector3.UP * h.y, c - u + Vector3.UP * h.y], side, paper.darkened(0.12))
	var ink: Color = paper.darkened(0.55)
	var top: float = h.y + 0.0006
	_patch(st, Vector3(h.x - 0.021, top, -h.z + 0.02), Vector2(0.026, 0.026), paper.lightened(0.3))
	_patch(st, Vector3(h.x - 0.021, top + 0.0004, -h.z + 0.02), Vector2(0.02, 0.02), stamp)
	for i in 3:
		_patch(st, Vector3(0.008 - 0.006 * i, top, 0.004 + 0.013 * i), Vector2(0.06 - 0.012 * i, 0.003), ink)
	for i in 2:
		_patch(st, Vector3(-h.x + 0.024, top, -h.z + 0.013 + 0.009 * i), Vector2(0.03, 0.0025), ink)
	# Klapka od spodu: trójkąt o ton ciemniejszy, po brzegach cienka linia.
	var low: float = -h.y - 0.0006
	for k: Array in [[0.0, paper.darkened(0.3)], [0.0026, paper.darkened(0.08)]]:
		var y: float = low - float(k[0]) * 0.15
		st.set_normal(Vector3.DOWN)
		st.set_color(k[1])
		for p: Vector3 in [Vector3(-h.x + float(k[0]) * 1.8, y, -h.z), Vector3(0, y, h.z * 0.25 - float(k[0]) * 1.3), Vector3(h.x - float(k[0]) * 1.8, y, -h.z)]:
			st.add_vertex(p)
	var mesh: ArrayMesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	return mesh


static func _patch(st: SurfaceTool, at: Vector3, size: Vector2, color: Color) -> void:
	var x: float = size.x * 0.5
	var z: float = size.y * 0.5
	_quad(st, [at + Vector3(-x, 0, -z), at + Vector3(x, 0, -z), at + Vector3(x, 0, z), at + Vector3(-x, 0, z)], Vector3.UP, color)


static func _quad(st: SurfaceTool, p: Array, normal: Vector3, color: Color) -> void:
	st.set_normal(normal)
	st.set_color(color)
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(p[i])
