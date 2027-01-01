class_name Butler
extends Node3D
## Kamerdyner z nawiedzonego dworu - to, co widać i słychać u każdego gracza: drgająca głowa, iskry z miedzianej blaszki na czole,
## drzemka na stojąco i lewa dłoń, która potrafi odpaść i leżeć na podłodze.
##
## Co i kiedy robi, decyduje host (ButlerAct), a przychodzi to gestem klienta ("sleep", "shock", "short"...) i przez
## JobClient._rpc_hand. Węzeł jest dzieckiem pieszego, więc znika razem z nim.

const PLATE := Vector3(-0.114, 0.398, 0.075)      ## blaszka w układzie kości głowy [m]
const WRIST: String = "mixamorig_LeftHand"
const TWITCH := Vector2(3.0, 9.0)                 ## co ile sekund szarpnie mu głową
const SPARK := Vector2(24.0, 60.0)                ## co ile sekund zaiskrzy sam z siebie
const SPARK_MAD := Vector2(2.5, 6.0)              ## ...wściekły
const SPARK_LIVE := Vector2(0.10, 0.30)           ## ...pod prądem
const MAD: float = 30.0
const LIVE: Array[String] = ["shock", "short"]
const NEAR: float = 20.0                          ## dalej iskier nie widać, a prądu nie słychać [m]
const FLY: float = 0.45                           ## tyle dłoń leci na podłogę i z powrotem [s]
const CUFF: float = 0.004                         ## dłoń zaczyna się tu nad kością nadgarstka, niżej jest mankiet [m]
const SMALL: float = 0.02                         ## kość dłoni ściągnięta do nadgarstka zamyka rękaw
const STRAW: Array[Color] = [Color("e3c06a"), Color("c79f4d"), Color("f0d68e")]
const STUFFING := Color("6f5427")
const ZAP: String = "domy/iskra"
const CURRENT: String = "domy/prad"
const YELL: String = "emotes/aah"
const SNORE: String = "emotes/snore"
const POP: String = "emotes/pop"

static var _hand_mesh: ArrayMesh

var ped: Pedestrian
var mood: float = 70.0             ## ustawia JobClient
var hand_off: bool = false

var _head: int = -1
var _neck: int = -1
var _wrist: int = -1
var _plate: BoneAttachment3D
var _sparks: GPUParticles3D
var _flash: OmniLight3D
var _voice: AudioStreamPlayer3D
var _zap: AudioStreamPlayer3D
var _zzz: Label3D
var _hand: MeshInstance3D          ## dłoń osobno (leży albo leci)
var _from: Vector3
var _at: Vector3
var _yaw: float = 0.0
var _fly: float = -1.0             ## 0..1 w locie, -1 = nie leci
var _nap: float = 0.0
var _dream: float = 0.0
var _snore_t: float = 1.0
var _jerk := Vector3.ZERO
var _twitch_in: float = 3.0
var _spark_in: float = 15.0
var _flash_t: float = 0.0
var _last: String = ""
var _t: float = 0.0


static func attach(to: Pedestrian) -> Butler:
	var b := Butler.new()
	b.name = "Butler"
	b.ped = to
	to.add_child(b)
	return b


func _ready() -> void:
	var sk: Skeleton3D = ped.skeleton
	_head = sk.find_bone("mixamorig_Head")
	_neck = sk.find_bone("mixamorig_Neck")
	_wrist = sk.find_bone(WRIST)
	_plate = BoneAttachment3D.new()
	_plate.bone_name = "mixamorig_Head"
	sk.add_child(_plate)
	_sparks = EmoteFx.sparks_emitter(18, 0.5, 75.0, 0.6, 2.0, 4.5)
	var dot := _sparks.draw_pass_1 as SphereMesh      # te z zapalniczki są za drobne, żeby je było widać z paru metrów
	dot.radius = 0.006
	dot.height = 0.012
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_sparks.position = PLATE
	_sparks.rotation.x = 1.2
	_plate.add_child(_sparks)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.62, 0.78, 1.0)
	_flash.omni_range = 1.9
	_flash.position = PLATE + Vector3(0, 0.02, 0.1)
	_flash.visible = false
	_plate.add_child(_flash)
	_voice = _speaker(4.0)
	_zap = _speaker(3.0)
	_zzz = Label3D.new()
	_zzz.text = "Z z z"
	_zzz.font_size = 64
	_zzz.outline_size = 18
	_zzz.pixel_size = 0.0033
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.modulate = Color(0.75, 0.85, 1.0)
	_zzz.visible = false
	add_child(_zzz)


func _speaker(loud: float) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.unit_size = loud
	s.max_distance = 24.0
	s.position.y = 1.3
	add_child(s)
	return s


func asleep() -> bool:
	return ped.gesture == "sleep" and ped.is_standing()


func live() -> bool:
	return ped.gesture in LIVE and ped.is_standing()


func _process(delta: float) -> void:
	_t += delta
	_watch_gesture()
	_fly_hand(delta)
	_nap = move_toward(_nap, 1.0 if asleep() else 0.0, delta * (0.8 if asleep() else 5.0))
	_jerk = _jerk.lerp(Vector3.ZERO, 1.0 - exp(-delta * 11.0))
	_dream += delta
	_sleep(delta)
	if _flash_t > 0.0:
		_flash_t -= delta
		_flash.visible = _flash_t > 0.0
		_flash.light_energy = randf_range(0.25, 0.9)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > NEAR * NEAR or not is_visible_in_tree():
		return
	_twitch_in -= delta
	if _twitch_in <= 0.0:
		_twitch_in = randf_range(TWITCH.x, TWITCH.y) * (0.4 if mood < MAD else 1.0)
		if _nap < 0.1 and not ped.is_down():
			_jerk += Vector3(randf_range(-0.1, 0.1), randf_range(0.25, 0.45) * (1.0 if randf() < 0.5 else -1.0), randf_range(-0.22, 0.22))
	_spark_in -= delta
	if _spark_in <= 0.0:
		spark()


## Iskra z blaszki: błysk, trzask i szarpnięcie głową.
func spark() -> void:
	var every: Vector2 = SPARK_LIVE if live() else (SPARK_MAD if mood < MAD else SPARK)
	_spark_in = randf_range(every.x, every.y)
	_sparks.restart()
	_sparks.emitting = true
	_flash_t = 0.09
	_jerk += Vector3(randf_range(-0.12, 0.12), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
	if not live():             # pod prądem brzęczy jednym ciągiem
		_play(_zap, ZAP, randf_range(0.9, 1.15), -4.0)


func _play(on: AudioStreamPlayer3D, what: String, pitch: float, db: float = 0.0) -> void:
	on.stream = load("res://assets/audio/%s.wav" % what)
	on.set_meta(&"what", what)
	on.pitch_scale = pitch
	on.volume_db = db
	on.play()


func _watch_gesture() -> void:
	if ped.gesture == _last:
		return
	_last = ped.gesture
	match _last:
		"shock", "short":
			_spark_in = 0.0
			_play(_zap, CURRENT, 1.0 if _last == "shock" else 0.82, 1.0)
		"scream":
			_play(_voice, YELL, 0.62, 5.0)
		"sleep":
			_dream = 0.0
			_snore_t = 2.5


func _sleep(delta: float) -> void:
	_zzz.visible = _nap > 0.9
	if not _zzz.visible:
		if _voice.playing and _voice.get_meta(&"what", "") == SNORE:
			_voice.stop()
		return
	var k: float = fmod(_dream * 0.4, 1.0)
	_zzz.global_position = ped.global_position + Vector3.UP * (ped.head_height() + 0.05 + 0.5 * k) + Vector3(sin(k * 9.0) * 0.08, 0, 0)
	_zzz.modulate.a = sin(k * PI)
	_zzz.outline_modulate.a = _zzz.modulate.a
	_snore_t -= delta
	if _snore_t <= 0.0:
		_snore_t = randf_range(3.4, 4.4)
		_play(_voice, SNORE, randf_range(0.78, 0.86), 0.0)


## Po animacji (Pedestrian): głowa opada we śnie i co jakiś czas podrywa się, a na jawie szarpie nią i drży pod prądem.
func pose() -> void:
	if hand_off:
		ped.skeleton.set_bone_pose_scale(_wrist, Vector3.ONE * SMALL)
	if ped.is_down() or _head < 0:
		return
	var bend := _jerk
	if live():
		bend += Vector3(sin(_t * 71.0), sin(_t * 83.0 + 1.0), sin(_t * 62.0 + 2.0)) * 0.05
	if _nap > 0.01:
		var k: float = fmod(_dream, 6.5) / 6.5
		var nod: float = smoothstep(0.0, 0.85, k) * (1.0 - smoothstep(0.93, 0.99, k))
		bend.x += _nap * (0.16 + 0.5 * nod + 0.02 * sin(_dream * 1.7))
		bend.z += _nap * 0.14 * nod
	if bend.length_squared() < 0.000004:
		return
	Pedestrian._rotate_global(ped.skeleton, _neck, Basis.from_euler(bend * 0.45))
	Pedestrian._rotate_global(ped.skeleton, _head, Basis.from_euler(bend * 0.55))


# --- Odpadająca dłoń -----------------------------------------------------------------------------

## Odpada i ląduje w `at` (punkt na podłodze).
func drop_hand(at: Vector3, yaw: float) -> void:
	if hand_off:
		return
	if _hand == null:
		_make_hand()
	hand_off = true
	_at = at
	_yaw = yaw
	_from = _wrist_at().origin
	_fly = 0.0
	_hand.visible = true
	ped.skeleton.set_bone_pose_scale(_wrist, Vector3.ONE * SMALL)
	_play(_zap, POP, 0.7, 2.0)


## Wraca na nadgarstek (`now` - od razu, bez lotu).
func take_hand(now: bool = false) -> void:
	if not hand_off or _hand == null:
		return
	_from = _hand.global_position
	_fly = 0.0
	hand_off = false
	if now:
		_screw()


func _screw() -> void:
	_fly = -1.0
	_hand.visible = false
	ped.skeleton.set_bone_pose_scale(_wrist, Vector3.ONE)
	_play(_zap, POP, 1.1, 2.0)


func _wrist_at() -> Transform3D:
	var sk: Skeleton3D = ped.skeleton
	var t: Transform3D = sk.global_transform * sk.get_bone_global_pose(_wrist)
	return Transform3D(t.basis.orthonormalized(), t.origin)


func _fly_hand(delta: float) -> void:
	if _hand == null or not _hand.visible:
		return
	var scale_by := Basis.from_scale(Vector3.ONE * Pedestrian.SCALE * ped.size)
	if _fly >= 0.0:
		_fly += delta / FLY
		var k: float = minf(_fly, 1.0)
		if hand_off:       # łukiem na podłogę, koziołkując
			_hand.global_transform = Transform3D(_lying(0.0).basis * Basis(Vector3.RIGHT, (1.0 - k) * 9.0) * scale_by,
					_from.lerp(_lying(0.0).origin, k) + Vector3.UP * sin(k * PI) * 0.35)
			if k >= 1.0:
				_fly = -1.0
		else:
			var to: Transform3D = _wrist_at()
			_hand.global_transform = Transform3D(to.basis * Basis(Vector3.UP, (1.0 - k) * 7.0) * scale_by, _from.lerp(to.origin, k))
			if k >= 1.0:
				_screw()
		return
	# Leży i bębni palcami o podłogę, czasem podskoczy.
	var beat: float = fmod(_t, 2.6)
	var drum: float = absf(sin(_t * 15.0)) * 0.20 if beat < 1.1 else 0.0
	var at: Transform3D = _lying(drum)
	if beat > 1.9 and beat < 2.2:
		at.origin.y += sin((beat - 1.9) / 0.3 * PI) * 0.07
	_hand.global_transform = Transform3D(at.basis * scale_by, at.origin)


## Dłonią w dół, oparta na nadgarstku; `up` - o ile unosi palce [rad].
func _lying(up: float) -> Transform3D:
	var flat := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -PI * 0.5 + up)
	return Transform3D(flat, _at + Vector3.UP * 0.055)


func _make_hand() -> void:
	var body: MeshInstance3D = PedFace.skins(ped.model)[0]
	if _hand_mesh == null:
		_hand_mesh = _cut_hand(body)
	_hand = MeshInstance3D.new()
	_hand.mesh = _hand_mesh
	_hand.top_level = true
	_hand.visibility_range_end = 40.0
	add_child(_hand)


## Dłoń wycięta z siatki modelu (trójkąty przypięte do kości lewej dłoni), w układzie tej kości, z wystającą słomą w nadgarstku.
static func _cut_hand(body: MeshInstance3D) -> ArrayMesh:
	var a: Array = body.mesh.surface_get_arrays(0)
	var skin: Skin = body.skin
	var mine := {}
	var to_bone := Transform3D.IDENTITY
	for i in skin.get_bind_count():
		var n: String = String(skin.get_bind_name(i))
		if n.contains("LeftHand"):
			mine[i] = true
			if n == WRIST:
				to_bone = skin.get_bind_pose(i)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / pos.size()
	var held := PackedByteArray()
	held.resize(pos.size())
	for v in pos.size():
		var w: float = 0.0
		for k in per:
			if mine.has(bones[v * per + k]):
				w += weights[v * per + k]
		held[v] = 1 if w > 0.5 and (to_bone * pos[v]).y > CUFF else 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var rim: Array[Vector3] = []
	for t in range(0, idx.size(), 3):
		if held[idx[t]] + held[idx[t + 1]] + held[idx[t + 2]] < 3:
			for k in 3:
				if held[idx[t + k]] == 1:
					rim.append(to_bone * pos[idx[t + k]])
			continue
		for k in 3:
			st.set_normal((to_bone.basis * nor[idx[t + k]]).normalized())
			st.set_uv(uv[idx[t + k]])
			st.add_vertex(to_bone * pos[idx[t + k]])
	var painted := body.mesh.surface_get_material(0) as BaseMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_texture = painted.albedo_texture
	m.roughness = 0.75
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var mesh: ArrayMesh = st.commit()
	_add_straw(mesh, rim)
	return mesh


static func _add_straw(mesh: ArrayMesh, rim: Array[Vector3]) -> void:
	if rim.is_empty():
		return
	var mid := Vector3.ZERO
	for p in rim:
		mid += p / rim.size()
	var wide: float = 0.0
	for p in rim:
		wide = maxf(wide, Vector2(p.x - mid.x, p.z - mid.z).length())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Zaślepka: brzeg cięcia ułożony dookoła i zszyty ze środkiem.
	rim.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.z - mid.z, a.x - mid.x) < atan2(b.z - mid.z, b.x - mid.x))
	st.set_normal(Vector3.DOWN)
	st.set_color(STUFFING)
	for i in rim.size():
		for p: Vector3 in [mid + Vector3(0, 0.02, 0), rim[i], rim[(i + 1) % rim.size()]]:
			st.add_vertex(p)
	var r := RandomNumberGenerator.new()
	r.seed = 1834
	for i in 44:
		var out := Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * wide * 0.8
		var root := mid + Vector3(out.x, 0.02, out.y)
		var tip := root + Vector3(out.x * 0.5 + r.randf_range(-0.012, 0.012), -r.randf_range(0.035, 0.075), out.y * 0.5 + r.randf_range(-0.012, 0.012))
		var thin := Vector3(0.0045, 0, 0).rotated(Vector3.UP, r.randf() * PI)
		st.set_color(STRAW[i % STRAW.size()])
		for k in 2:
			var side: Vector3 = thin if k == 0 else thin.cross(Vector3.UP)
			st.set_normal(side.cross(Vector3.DOWN).normalized())
			for p: Vector3 in [root - side, root + side, tip + side, root - side, tip + side, tip - side]:
				st.add_vertex(p)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	st.commit(mesh)
