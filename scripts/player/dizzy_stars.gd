class_name DizzyStars
extends Node3D
## Gwiazdki krążące wokół głowy powalonej postaci i ćwierkanie skowronków (jak w kreskówce).
##
## Dokłada je Ragdoll.start() - więc mają je wszyscy, którzy się przewracają: gracze, przechodnie, klient,
## konkurencja. Kosmetyka liczona u każdego gracza osobno, nic nie leci po sieci. Znikają, gdy postać wstaje.
##
## U innych pierścień wisi poziomo nad głową. Własna postać patrzy z głowy ragdolla (pierścień byłby poza
## kadrem), więc jej gwiazdki krążą przed oczami, w górnej części ekranu.

const SOUND: String = "res://assets/audio/player/dizzy_birds.wav"  ## tools/audio/dizzy_birds.py
const COUNT: int = 5
const TURN: float = 4.4           ## obrót pierścienia [rad/s]
const DELAY: float = 0.4          ## od przewrócenia do pierwszej gwiazdki [s] (ciało zdąży upaść)
const STAGGER: float = 0.07       ## kolejne gwiazdki wyskakują co tyle [s]
const POP: float = 0.28
const FADE_OUT: float = 0.3
## Pierścień: promień w bok i w głąb, wysokość nad głową, odsunięcie w przód, promień gwiazdki [m].
const RING: Array[float] = [0.36, 0.36, 0.25, 0.0, 0.075]     ## nad kaskiem, nie w kasku
const RING_OWN: Array[float] = [0.42, 0.17, 0.22, 0.62, 0.036]
const LOUD: float = -7.0          ## najgłośniej, tuż przy głowie [dB]
const HEAR: float = 24.0          ## dalej nie słychać [m]
const SEE: float = 60.0           ## dalej nie widać [m]

const FILL: Color = Color("ffb814")     ## cieplejsza niż żółty kask, żeby się na nim nie gubiła
const GLOW: Color = Color("ff8a00")
const OUTLINE: Color = Color("2b1a10")

static var _meshes: Dictionary = {}  ## własna postać? -> ArrayMesh

var ragdoll: Ragdoll

var _t: float = 0.0
var _left: float = -1.0           ## >= 0: gasną, zostało tyle [s]
var _fade: float = FADE_OUT
var _phase: float = randf() * TAU
var _stars: MultiMeshInstance3D
var _birds: AudioStreamPlayer3D
var _placed: bool = false


func _ready() -> void:
	_stars = MultiMeshInstance3D.new()
	_stars.multimesh = MultiMesh.new()
	_stars.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_stars.multimesh.mesh = _mesh(false)
	_stars.multimesh.instance_count = COUNT
	_stars.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.visibility_range_end = SEE
	_stars.visible = false
	add_child(_stars)
	_birds = GearFx.loop(SOUND, LOUD, HEAR)
	_birds.bus = &"Voices"
	_birds.unit_size = 3.0
	_birds.pitch_scale = randf_range(0.94, 1.08)
	add_child(_birds)


## Postać wstaje: gwiazdki maleją, ptaki cichną.
func finish(time: float) -> void:
	if _left < 0.0:
		_fade = clampf(time, 0.05, FADE_OUT)
		_left = _fade


func _process(delta: float) -> void:
	_t += delta
	if _left >= 0.0:
		_left -= delta
		if _left <= 0.0 or _t < DELAY:
			queue_free()
			set_process(false)
			return
	if _t < DELAY:
		return
	var keep: float = 1.0 if _left < 0.0 else _left / _fade
	var cam: Camera3D = get_viewport().get_camera_3d()
	var own: bool = cam != null and ragdoll.character != null and ragdoll.character.is_ancestor_of(cam)
	_follow(cam, own, delta)
	_draw_stars(cam, own, keep)
	_stars.visible = true
	var db: float = LOUD + linear_to_db(maxf(keep, 0.001))
	_birds.volume_db = db
	_birds.max_db = maxf(db, -24.0)
	if not _birds.playing and _birds.stream != null:
		_birds.play(_birds.stream.get_length() * 0.5 * (randi() % 2))  # pętla ma dwie zwrotki


## Punkt odniesienia pierścienia: głowa (gładko - bryła potrafi drgać) albo własna kamera.
func _follow(cam: Camera3D, own: bool, delta: float) -> void:
	if own:
		global_transform = cam.global_transform.orthonormalized()
		_placed = false
		return
	var head: Vector3 = ragdoll.visual_transform("head").origin
	if not head.is_finite():
		return
	var near: bool = _placed and global_position.distance_to(head) < 1.5
	global_transform = Transform3D(Basis.IDENTITY, global_position.lerp(head, 1.0 - exp(-16.0 * delta)) if near else head)
	_placed = true


func _draw_stars(cam: Camera3D, own: bool, keep: float) -> void:
	var ring: Array[float] = RING_OWN if own else RING
	_stars.multimesh.mesh = _mesh(own)
	var inv: Basis = global_basis.inverse()
	for i in COUNT:
		var a: float = _phase - _t * TURN + TAU * i / COUNT
		# Pierścień kołysze się jak talerz na patyku.
		var at := Vector3(cos(a) * ring[0], ring[2] + sin(a + _t * 2.3) * ring[1] * 0.16, sin(a) * ring[1])
		at.z -= ring[3]
		# Przodem do kamery (zawsze widać kształt gwiazdki), z lekkim bujaniem.
		var face: Basis = Basis.IDENTITY
		if cam != null:
			var to: Vector3 = cam.global_position - to_global(at)
			var up: Vector3 = cam.global_basis.y
			if to.length_squared() > 0.0001 and absf(to.normalized().dot(up)) < 0.99:
				face = inv * Basis.looking_at(to, up, true)
		face = face * Basis(Vector3.UP, sin(_t * 3.1 + i * 1.9) * 0.55) * Basis(Vector3.BACK, sin(_t * 4.3 + i * 2.6) * 0.45)
		var grow: float = clampf((_t - DELAY - STAGGER * i) / POP, 0.0, 1.0)
		var s: float = ring[4] * (1.0 if i % 2 == 0 else 0.76) * _pop(grow) * keep
		_stars.multimesh.set_instance_transform(i, Transform3D(face.scaled(Vector3.ONE * maxf(s, 0.0001)), at))
		if i == 0:
			_birds.position = at  # ćwierkanie krąży razem z gwiazdką


## Wyskok z lekkim przestrzeleniem (0 -> ~1,1 -> 1).
static func _pop(x: float) -> float:
	var y: float = x - 1.0
	return 1.0 + 2.70158 * y * y * y + 1.70158 * y * y


## Gwiazdka o promieniu 1: wypukła, żółta, z ciemnym obrysem (druga, większa bryła rysowana od środka).
static func _mesh(own: bool) -> ArrayMesh:
	if _meshes.has(own):
		return _meshes[own]
	var fill := StandardMaterial3D.new()
	fill.albedo_color = FILL
	fill.roughness = 0.4
	fill.emission_enabled = true
	fill.emission = GLOW
	fill.emission_energy_multiplier = 0.4  # widać je też w nocy
	var outline := StandardMaterial3D.new()
	outline.albedo_color = OUTLINE
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	if own:
		for m: StandardMaterial3D in [fill, outline]:
			m.use_z_clip_scale = true  # tuż przed okiem: nie chowają się w podłodze, na której leżymy
			m.z_clip_scale = 0.2
	var mesh := ArrayMesh.new()
	_add_star(mesh, 1.0, 0.5, 0.36, fill)
	_add_star(mesh, 1.3, 0.66, 0.44, outline)
	_meshes[own] = mesh
	return mesh


static func _add_star(mesh: ArrayMesh, tip: float, dent: float, thick: float, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 10:
		var p: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var a: float = PI * 0.5 + PI * k / 5.0
			p.append(Vector3(cos(a), sin(a), 0.0) * (tip if k % 2 == 0 else dent))
		for v: Vector3 in [Vector3(0, 0, thick), p[1], p[0], Vector3(0, 0, -thick), p[0], p[1]]:
			st.add_vertex(v)
	st.generate_normals()
	st.set_material(material)
	st.commit(mesh)
