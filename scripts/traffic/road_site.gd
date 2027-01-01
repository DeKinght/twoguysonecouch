class_name RoadSite
extends Node3D
## Jedne roboty drogowe (otwiera je RoadWorks): pachołki, zapora, znak, dziura, auto robocze i dwóch drogowców.
## Szef (gruby z wąsem) pali, pije i wydaje polecenia, młody (rudy) robi. Wszystko da się staranować: rzeczy to GardenProps
## (wybite stają się przedmiotami), a młody zbiera je potem z jezdni i ustawia od nowa.
##
## Układ robót (`at`): a - w prawo od osi jezdni, s - do przodu, tak jak jedzie ruch na zastawionym pasie.
##
## SIEĆ: wygląd buduje każdy u siebie z tego samego ziarna. Host prowadzi ludzi (zwykli piesi z PedestrianManager), rozmowy, postęp
## dziury i zbieranie; gościom mówi tylko, kto jest kim i co robi (_rpc_crew, _rpc_act, _rpc_fill).

const SEE: float = 125.0                 ## bliżej gracza pojawia się ekipa i auto
const GONE: float = 160.0
const HEAR: float = 24.0                 ## rozmawiają na głos tylko przy graczach
const LEASH: float = 75.0
const IDS: int = 700_000
const BOSS: int = 0
const KID: int = 1
const VARIANT: Array[int] = [17, 16]
const THINK: float = 0.1
const FIX_REACH: float = 28.0            ## stąd młody jeszcze przyniesie pachołek
const FIX_MASS: float = 25.0
const STAND_DEEP: float = 0.66           ## tyle młodego chowa się w studzience (razy rozmiar)
const ARRIVED: float = 0.14              ## tak blisko celu staje [m]
const STAY: float = 0.3                  ## a tak daleko można go potem odsunąć, zanim wróci
const LINE_FROM: float = -4.5
const LINE_TO: float = 3.7
const LINE_A: float = 0.74
const NOZZLE: float = 0.84               ## dysza malowarki przed stopami młodego
const TOOLS: Dictionary = {"dziura": "dig", "studzienka": "hatch", "pasy": "paint", "rura": "plug", "mlot": "hammer"}
const MESHES: Dictionary = {"dziura": "lopata", "pasy": "malowarka", "rura": "przepychaczka", "mlot": "mlot"}


class Hand:
	var who: int
	var id: int = 0
	var ped: Pedestrian
	var goal: Vector3
	var face: Vector3
	var speed: float = 1.0
	var down: bool = false
	var dodge_t: float = 0.0
	var gone_t: float = 0.0
	var there: bool = false        ## doszedł na swoje miejsce


## Kogut na dachu auta roboczego - miga też wtedy, gdy ktoś tym autem odjedzie.
class Beacon extends Node3D:
	var lamp: StandardMaterial3D
	var t: float = 0.0
	func _process(dt: float) -> void:
		t += dt
		lamp.emission_energy_multiplier = 4.5 if fposmod(t * 1.7, 1.0) < 0.45 else 0.15


var n: int
var works: RoadWorks
var module: Vector2i
var kind: String
var full: bool
var seed_: int
var frame := Transform3D.IDENTITY
var life: float = 600.0                  ## host: potem roboty mogą się skończyć
var props: GardenProps
var fill: float = 0.0                    ## dziura: 0 pusta .. 1 zalana; pas: metry od początku
var acts: Array[String] = ["", ""]
var truck_id: int = 0
var hands: Array[Hand] = []
var phase: String = "work"
var holes: Array = []                    ## [miejsce, promień]

var _root := Node3D.new()
var _spot: Dictionary = {}               ## nazwa -> Vector2(a, s)
var _hole: ShaderMaterial
var _line: ShaderMaterial
var _idle_tool: Node3D                   ## narzędzie odłożone, gdy młody ma wolne ręce
var _jet: GPUParticles3D
var _jet_sound: AudioStreamPlayer3D
var _shown_fill: float = -1.0
var _slow: float = 0.0
var _close: bool = false
var _rng := RandomNumberGenerator.new()
var _model: String = "pickup"

# Host
var _saved: Dictionary = {}              ## maski zamkniętej drogi
var _block: Array = []
var _alive: bool = false                 ## ekipa i auto są na miejscu
var _lost: bool = false                  ## auto ukradzione albo odholowane
var _t: float = 0.0
var _look: float = 0.0
var _phase_t: float = 30.0
var _post: int = 0
var _post_t: float = 0.0
var _conv: Array = []
var _conv_t: float = 0.0
var _conv_late: float = 0.0
var _chat_t: float = 4.0
var _event_t: float = 0.0
var _said: Array[String] = []
var _cool: Dictionary = {}
var _hits: int = 0
var _hit_t: float = 0.0
var _hit_by: int = 0
var _fix: Dictionary = {}
var _fix_t: float = 0.0
var _skip: Dictionary = {}               ## tych rzeczy młody już nie zbiera (za daleko, utknął)
var _stare: float = 0.0
var _plug_t: float = 12.0
var _burst_t: float = 0.0
var _line_s: float = LINE_FROM
var _redo: float = 0.0
var _fill_sent: float = 0.0
var _tidy: float = 5.0


func at(a: float, s: float, y: float = 0.0) -> Vector3:
	return frame * Vector3(a, y, -s)


func _forward() -> Vector3:
	return -frame.basis.z


func _ready() -> void:
	_rng.seed = seed_
	_root.transform = frame
	add_child(_root)
	props = GardenProps.new()
	props.name = "Props"
	props.types = works.gen.props.types
	props.marks = works.gen.props.marks
	props.ground = works.gen.ground_y
	props.traffic = works.traffic
	props.auto = false
	props.area = AABB(frame.origin - Vector3(15, 6, 15), Vector3(30, 14, 30))
	add_child(props)
	if full:
		_close_road()
	else:
		_close_lane()
	call("_build_" + kind)
	props.build()
	props.set_physics_process(false)
	if MESHES.has(kind):
		_idle_tool = RoadKit.node(MESHES[kind])
		_root.add_child(_idle_tool)
		_idle_tool.transform = _idle_pose()
	if multiplayer.is_server():
		props.hit.connect(_on_hit)
		props.taken.connect(_on_taken)
		add_to_group("horn_watch")
		add_to_group("theft_watch")
		for who in 2:
			var h := Hand.new()
			h.who = who
			hands.append(h)
			h.goal = _world("boss0" if who == BOSS else "kid")
			h.face = _world("look")


# --- Wygląd (u wszystkich tak samo) ------------------------------------------------------------------

func _put(what: String, a: float, s: float, turn: float = 0.0, loose: float = 0.0) -> void:
	CityDecor.define_prop(works.gen, what)
	a += _rng.randf_range(-loose, loose)
	s += _rng.randf_range(-loose, loose)
	var p: Vector3 = at(a, s)
	props.add(what, Transform3D(frame.basis * Basis(Vector3.UP, turn), Vector3(p.x, 0.0, p.z)))


func _cone(a: float, s: float) -> void:
	_put("pacholek_drogowy", a, s, _rng.randf() * TAU, 0.05)


## Zastawiony prawy pas: skos z pachołków od krawężnika, zapora, rząd wzdłuż osi i auto na końcu.
func _close_lane() -> void:
	_put("znak_uwaga", 2.95, -9.6, 0.0, 0.03)
	for c: Array in [[2.95, -7.5], [1.75, -6.9], [0.62, -6.2], [0.26, -4.5], [0.26, -2.8], [0.26, -1.1], [0.26, 0.6], [0.26, 2.3], [0.26, 4.0], [0.5, 5.8], [1.7, 6.4], [2.9, 6.7]]:
		_cone(c[0], c[1])
	_put("barierka", 1.95, -5.5, _rng.randf_range(-0.12, 0.12))
	_put("skrzynki", 2.72, 1.3, PI + _rng.randf_range(-0.2, 0.2))
	_spot = {"truck": Vector2(2.18, 3.8), "boss0": Vector2(2.75, 0.2), "boss1": Vector2(1.0, 0.1), "rest0": Vector2(2.2, 0.6), "rest1": Vector2(1.25, 0.75),
			"kid": Vector2(1.95, -0.9), "look": Vector2(1.35, -1.85)}
	_model = "pickup"


## Cała droga: zapory i znak zakazu z obu stron, w środku auto, agregat i toi toi.
func _close_road() -> void:
	for e: float in [-1.0, 1.0]:
		_put("barierka", -1.75, 6.2 * e, _rng.randf_range(-0.16, 0.16), 0.08)
		_put("barierka", 1.75, 6.2 * e, _rng.randf_range(-0.16, 0.16), 0.08)
		_put("znak_zakaz", -2.9 * e, 7.5 * e, 0.0 if e < 0.0 else PI, 0.04)
		for c: Array in [[0.0, 6.4], [-3.05, 6.5], [3.05, 6.5], [0.9, 7.6], [-0.9, 7.6]]:
			_cone(c[0], float(c[1]) * e)
	for c: Array in [[-0.75, -2.9], [1.9, -2.9], [-1.1, -0.9], [2.3, -1.3]]:
		_cone(c[0], c[1])
	_put("toi_toi", 2.55, 4.3, PI * 0.5)
	_put("skrzynki", 1.55, 1.55, PI + _rng.randf_range(-0.3, 0.3))
	_spot = {"truck": Vector2(-1.9, 2.7), "boss0": Vector2(1.75, 0.15), "boss1": Vector2(-0.5, 0.3), "rest0": Vector2(1.15, 0.85), "rest1": Vector2(0.15, 0.9),
			"kid": Vector2(0.6, -0.9), "look": Vector2(0.6, -1.6)}
	_model = ["pickup", "pickup", "dostawczak"][_rng.randi_range(0, 2)]


func _pit_at(kind_: int, a: float, s: float, half: Vector2, depth: float) -> ShaderMaterial:
	var mi: MeshInstance3D = RoadKit.hole(kind_, half, depth, _rng.randf() * 50.0)
	mi.position = Vector3(a, 0.028, -s)
	_root.add_child(mi)
	if kind_ < 3:
		holes.append([at(a, s), maxf(half.x, half.y)])
	return mi.material_override


func _heap(color: Color, a: float, s: float, r: float, h: float) -> void:
	var mi: MeshInstance3D = RoadKit.node("kupa|%s|%.2f|%.2f|%d" % [color.to_html(false), r, h, n % 5])
	mi.position = Vector3(a, 0.0, -s)
	_root.add_child(mi)


func _build_dziura() -> void:
	_hole = _pit_at(0, 1.33, -1.85, Vector2(0.6, 0.5), 0.22)
	_heap(RoadKit.TAR, 2.6, -1.95, 0.55, 0.34)
	_put("taczka", 2.6, -3.5, 0.5)
	var steam: GPUParticles3D = EmoteFx.smoke_emitter(7, 2.6, 0.32, 2.6, Color(0.95, 0.95, 0.97, 0.5), Vector3.UP, 16.0, 0.1, 0.25, 0.3)
	steam.position = Vector3(2.6, 0.3, 1.95)
	steam.visibility_range_end = 35.0
	_root.add_child(steam)


func _build_studzienka() -> void:
	_pit_at(1, 1.6, -2.0, Vector2(0.38, 0.38), 2.4)
	if not props.has_type("wlaz"):
		props.define("wlaz", [[RoadKit.mesh("pokrywa"), Transform3D.IDENTITY, null]], GardenProps.Kind.KNOCK, AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 0.07, 0.7)), 38.0, 90.0, true, 0.97, "Manhole Cover")
	_put("wlaz", 2.6, -2.45, 0.4)
	_put("taczka", 2.55, -4.0, -0.4)
	_spot["kid"] = Vector2(1.6, -2.0)
	_spot["look"] = Vector2(1.6, -2.0)
	_spot["boss0"] = Vector2(1.95, -0.45)
	_spot["boss1"] = Vector2(0.95, -0.7)


func _build_pasy() -> void:
	_spot["kid"] = Vector2(LINE_A, LINE_FROM)
	_spot["boss0"] = Vector2(2.3, -2.7)
	_spot["boss1"] = Vector2(2.0, -0.5)
	_spot["look"] = Vector2(LINE_A, -1.0)
	# Pas od początku do końca: im dalej, tym gorzej młodemu idzie.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var long: float = LINE_TO - LINE_FROM
	var steps: int = 70
	var ph: float = _rng.randf() * TAU
	for k in steps + 1:
		var d: float = long * k / steps
		var off: float = (sin(d * 2.1 + ph) * 0.055 + sin(d * 4.7) * 0.03) * smoothstep(0.5, long, d) * 1.9
		for side: float in [-1.0, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5 + side * 0.5, d))
			st.add_vertex(Vector3(LINE_A + off + side * 0.085, 0.027, -(LINE_FROM + NOZZLE + d)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	_line = ShaderMaterial.new()
	_line.shader = load("res://shaders/road_line.gdshader")
	mi.material_override = _line
	mi.visibility_range_end = RoadKit.FADE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)


func _build_rura() -> void:
	_pit_at(3, 0.75, -1.5, Vector2(1.9, 1.7), 0.1)
	_pit_at(2, 0.6, -1.35, Vector2(0.62, 0.52), 0.2)
	_heap(RoadKit.SOIL, 1.75, -2.2, 0.5, 0.32)
	_put("agregat", -2.3, -2.6, 0.2)
	var pipe: MeshInstance3D = RoadKit.node("rura")
	pipe.position = Vector3(-0.3, 0.02, 2.6)
	pipe.rotation.y = 0.5
	_root.add_child(pipe)
	_spot["kid"] = Vector2(0.6, -0.97)
	_spot["look"] = Vector2(0.6, -1.9)
	_jet = GPUParticles3D.new()
	_jet.amount = 150
	_jet.lifetime = 1.15
	_jet.local_coords = true
	_jet.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5, 4.5, 5))
	_jet.visibility_range_end = 70.0
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 5.5
	pm.initial_velocity_min = 5.0
	pm.initial_velocity_max = 6.3
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.5))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	_jet.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.27, 0.38)
	q.material = EmoteFx.smoke_material(Color(0.82, 0.92, 1.0, 0.85))
	_jet.draw_pass_1 = q
	_jet.position = Vector3(0.6, 0.05, 1.33)
	_root.add_child(_jet)
	_jet_sound = AudioStreamPlayer3D.new()
	_jet_sound.stream = load(RoadSounds.FILES["water"][0])
	_jet_sound.unit_size = 4.0
	_jet_sound.max_distance = 32.0
	_jet_sound.bus = &"Effects"
	_jet_sound.position = _jet.position
	_root.add_child(_jet_sound)


func _build_mlot() -> void:
	_hole = _pit_at(0, 0.6, -1.3, Vector2(0.75, 0.6), 0.3)
	_heap(RoadKit.GRAVEL, 1.85, -1.95, 0.5, 0.3)
	_put("agregat", -2.3, -2.6, 0.2)
	_spot["kid"] = Vector2(0.6, -0.95)
	_spot["look"] = Vector2(0.6, -2.2)
	_root.add_child(RoadKit.hose(Vector3(-1.75, 0.5, 2.0), Vector3(0.55, 0.45, 1.2), n))
	fill = 0.93


## Odłożone narzędzie: łopata wbita w pryzmę, młot leży, przepychaczka stoi przy rurze, malowarka tam, gdzie młody skończył.
func _idle_pose() -> Transform3D:
	var b := Basis.IDENTITY
	match kind:
		"dziura":
			b = Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.BACK, 0.22)
			return Transform3D(b.scaled(Vector3.ONE * RoadTool.SHOVEL), Vector3(2.5, 0.98, 1.95))
		"mlot":
			return Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, PI * 0.5 - 0.06), Vector3(1.25, 0.1, 0.35))
		"rura":
			return Transform3D(Basis(Vector3.UP, 1.2) * Basis(Vector3.BACK, PI * 0.5 - 0.1), Vector3(1.5, 0.12, 0.75))
	return Transform3D(b, Vector3(LINE_A, 0.0, -(_line_s + 0.68)))


func _world(spot: String) -> Vector3:
	var v: Vector2 = _spot[spot]
	return at(v.x, v.y)


# --- Co klatkę u każdego -----------------------------------------------------------------------------

func _process(dt: float) -> void:
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.25
		_find()
	if not _close:
		return
	if _hole != null and _shown_fill != fill:
		_shown_fill = fill if _shown_fill < 0.0 else move_toward(_shown_fill, fill, dt * 0.2)
		_hole.set_shader_parameter("fill", _shown_fill)
	var kid: Pedestrian = _ped(KID)
	if _line != null:
		if kid != null and acts[KID] == "paint" and kid.is_standing():
			var s: float = -(frame.affine_inverse() * kid.global_position).z
			if absf((frame.affine_inverse() * kid.global_position).x - LINE_A) < 0.4:
				fill = maxf(fill, s - LINE_FROM)
		if _shown_fill != fill:
			_shown_fill = fill
			_line.set_shader_parameter("done", fill if fill > 0.02 else 0.0)
			_idle_tool.transform = Transform3D(Basis.IDENTITY, Vector3(LINE_A, 0.0, -(LINE_FROM + fill + 0.68)))
	if _idle_tool != null:
		_idle_tool.visible = kid == null or kid.road_tool == null or kid.road_tool._shown == ""
	if _jet != null:
		var plugged: bool = kid != null and acts[KID] == "plug" and kid.is_standing() and kid.road_tool != null and kid.road_tool._w > 0.7
		_jet.amount_ratio = move_toward(_jet.amount_ratio, 0.4 if plugged else 1.0, dt * 3.0)
		_jet.speed_scale = 1.0
		_jet.scale = Vector3(1, move_toward(_jet.scale.y, (0.2 + 0.07 * sin(Time.get_ticks_msec() * 0.02)) if plugged else 1.0, dt * 3.5), 1)
		_jet_sound.volume_db = lerpf(-16.0, -7.0, _jet.amount_ratio)
		if not _jet_sound.playing:
			_jet_sound.play()
	if kid != null and kid.road_tool != null and kind == "studzienka":
		var deep: float = (frame.origin.y - kid.global_position.y) / kid.size
		kid.road_tool.duck = clampf((deep - STAND_DEEP) / 0.4, 0.0, 1.0)
		kid.road_tool.aim = _world("kid")


func _ped(who: int) -> Pedestrian:
	if who >= hands.size():
		return null
	var p: Variant = hands[who].ped
	return p as Pedestrian if is_instance_valid(p) else null


## Czyje to są kopie (u gości pojawiają się trochę później niż wiadomość od hosta) i czy w ogóle jest na co patrzeć.
func _find() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	_close = cam != null and cam.global_position.distance_to(frame.origin) < RoadKit.FADE
	if _jet_sound != null and not _close and _jet_sound.playing:
		_jet_sound.stop()
	while hands.size() < 2:          # gość
		var h := Hand.new()
		h.who = hands.size()
		hands.append(h)
	for h: Hand in hands:
		var ped: Pedestrian = works.peds.peds.get(h.id) if h.id != 0 else null
		h.ped = ped
		if ped == null:
			continue
		if ped.road_tool == null:
			RoadTool.attach(ped)
			ped.road_tool.scoop = RoadKit.TAR
		ped.road_tool.act = acts[h.who]
	var car: Node3D = works.traffic.cars.get(truck_id, works.traffic.stolen.get(truck_id)) if truck_id != 0 else null
	if car != null and is_instance_valid(car) and not car.has_node("Kogut"):
		var b := Beacon.new()
		b.name = "Kogut"
		b.add_child(RoadKit.node("kogut", 70.0, false))
		var glass: MeshInstance3D = RoadKit.node("lampa", 110.0, false)
		b.lamp = RoadKit.lamp_material()
		glass.material_override = b.lamp
		b.add_child(glass)
		var box: AABB = GearFx.mesh_bounds(car)
		b.position = Vector3(0, box.end.y - 0.02, _roof_at(car, box))
		car.add_child(b)


## Środek dachu kabiny: najwyższe wierzchołki modelu.
func _roof_at(car: Node3D, box: AABB) -> float:
	var lo: float = INF
	var hi: float = -INF
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t: Transform3D = car.global_transform.affine_inverse() * mi.global_transform
		for k in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = t * v
				if p.y > box.end.y - 0.07 and absf(p.x) < 0.9:
					lo = minf(lo, p.z)
					hi = maxf(hi, p.z)
	return (lo + hi) * 0.5 if hi >= lo else 0.0


@rpc("authority", "call_remote", "reliable")
func _rpc_crew(boss: int, kid: int, truck: int, acts_: Array, fill_: float) -> void:
	while hands.size() < 2:
		var h := Hand.new()
		h.who = hands.size()
		hands.append(h)
	hands[BOSS].id = boss
	hands[KID].id = kid
	truck_id = truck
	acts.assign(acts_)
	fill = fill_
	_slow = 0.0


@rpc("authority", "call_remote", "reliable")
func _rpc_act(who: int, act: String) -> void:
	acts[who] = act
	_slow = 0.0


@rpc("authority", "call_remote", "reliable")
func _rpc_fill(v: float) -> void:
	fill = v


@rpc("authority", "call_remote", "reliable")
func _rpc_carry(i: int, kid: int) -> void:
	var item: Grabbable = props.item_of(i)
	var ped: Pedestrian = works.peds.peds.get(kid)
	if item != null and ped != null:
		item.set_carrier(ped)


## Odkłada niesioną rzecz: na swoje miejsce albo tam, gdzie akurat jest.
@rpc("authority", "call_remote", "reliable")
func _rpc_put(i: int, home: bool) -> void:
	var item: Grabbable = props.item_of(i)
	if item != null:
		item.set_carrier(null)
	if home:
		props._rpc_restore(i)


@rpc("authority", "call_remote", "reliable")
func _rpc_fx(what: String, p: Vector3) -> void:
	RoadSounds.play(self, what, p, -3.0)


func catch_up(peer: int) -> void:
	_rpc_crew.rpc_id(peer, hands[BOSS].id, hands[KID].id, truck_id, acts, fill)
	props._catch_up(peer)
	if int(_fix.get("stage", 0)) == 1:
		_rpc_carry.rpc_id(peer, _fix["i"], hands[KID].id)


# --- Host: otwarcie, zamknięcie, ekipa ------------------------------------------------------------------

func host_open(run: Array) -> void:
	if full:
		_saved = works.traffic.close_run(run)
	else:
		var half := Vector2(1.55, 7.05)
		_block = [at(1.67, -0.35), half.length(), Vector3.ZERO, TrafficManager.OBS_ITEM, self, half, _forward(), 999.0]
		works.traffic.blocks.append(_block)
	for h: Hand in hands:
		h.id = _pick_id(h.who)
	_phase_t = _rng.randf_range(18.0, 34.0)
	_sync_crew()


func host_close() -> void:
	works.traffic.blocks.erase(_block)
	if not _saved.is_empty():
		works.traffic.open_run(_saved)
	_drop_load()
	_leave()
	for i: int in props._knocked.keys():
		WorldGenerator.tell_crew(props, &"_rpc_restore", [i])


func _pick_id(who: int) -> int:
	var id: int = IDS + n * 2000 + who * 1000 + _rng.randi_range(0, 400)
	while Pedestrian.variant_for(id) != VARIANT[who] or works.peds.peds.has(id):
		id += 1
	return id


func _sync_crew() -> void:
	WorldGenerator.tell_crew(self, &"_rpc_crew", [hands[BOSS].id, hands[KID].id, truck_id, acts, fill])


func set_act(who: int, act: String) -> void:
	if acts[who] != act:
		WorldGenerator.tell_crew(self, &"_rpc_act", [who, act])


func _arrive() -> void:
	_alive = true
	props.set_physics_process(true)
	if not Night.active:
		for h: Hand in hands:
			_hire(h)
	if not _lost and truck_id == 0:
		var v: Vector2 = _spot["truck"]
		var turn: float = _rng.randf_range(-0.05, 0.05) if not full else 0.16
		var car: TrafficCar = works.traffic.spawn_work_car(_model, 6 if _rng.randf() < 0.7 else 7, at(v.x, v.y, 0.03), _forward().rotated(Vector3.UP, turn))
		truck_id = car.id
	_sync_crew()


func _hire(h: Hand) -> void:
	if works.peds.peds.has(h.id):
		return
	h.goal = _world("boss0" if h.who == BOSS else "kid")
	h.face = _world("look") if h.who == BOSS else _world("boss0")
	var d: Vector3 = h.face - h.goal
	h.ped = works.peds.spawn_worker(h.id, h.goal, atan2(-d.x, -d.z))
	h.ped.fenced = true
	h.gone_t = 0.0


func _leave() -> void:
	_alive = false
	props.set_physics_process(false)
	_conv.clear()
	for h: Hand in hands:
		var ped: Pedestrian = _ped(h.who)
		if ped != null and works.peds.peds.has(h.id):
			works.peds.despawn(h.id)
		h.ped = null
	if truck_id != 0 and works.traffic.cars.has(truck_id):
		works.traffic.despawn(truck_id)
		truck_id = 0


func nothing_taken() -> bool:
	for i: int in props._knocked:
		var item: Grabbable = props.item_of(i)
		if item != null and (item.holder_count > 0 or works.traffic._nearest_player_dist(item.global_position) < 35.0):
			return false
	return true


# --- Host: co się dzieje -----------------------------------------------------------------------------

func host_tick(dt: float) -> void:
	life -= dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.5
		var d: float = works.traffic._nearest_player_dist(frame.origin)
		if not _alive and d < SEE:
			_arrive()
		elif _alive and d > GONE:
			_leave()
	if not _alive:
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = THINK
	_think(THINK)


func _calm(ped: Pedestrian) -> bool:
	return ped != null and ped.is_standing() and works.peds.social.mind(ped).mode == PedSocial.NONE


func _think(dt: float) -> void:
	for k: String in _cool.keys():
		_cool[k] = float(_cool[k]) - dt
	_event_t -= dt
	_watch_crew(dt)
	_watch_cars(dt)
	_watch_players(dt)
	if _hits > 0:
		_hit_t -= dt
		if _hit_t <= 0.0:
			_rammed()
	_tick_phase(dt)
	_tick_kid(dt)
	_tick_boss(dt)
	for h: Hand in hands:
		_walk(h)
	_talk(dt)
	_tidy -= dt
	if _tidy <= 0.0:
		_tidy = 4.0
		_tidy_up()


## Prowadzi człowieka na jego miejsce, gdy akurat z nikim nie gada, nie leży i nikogo nie goni.
func _walk(h: Hand) -> void:
	var ped: Pedestrian = _ped(h.who)
	if ped == null:
		return
	var in_hole: bool = h.who == KID and acts[KID] == "hatch"
	var local: Vector3 = frame.affine_inverse() * ped.global_position
	ped.fenced = (absf(local.x - 1.67) < 1.6 or full) and absf(local.z) < 7.2
	if not in_hole:
		ped.pit = 0.0
	if not _calm(ped):
		if works.peds.social.mind(ped).mode == PedSocial.FLEE:
			ped.has_goal = false
		return
	ped.busy = true
	if ped.state == Pedestrian.WAIT or ped.state == Pedestrian.CROSS:
		works.peds.zebra_leave(ped)
	if ped.state != Pedestrian.WALK and not ped.is_seated():
		ped._set_state(Pedestrian.WALK)
	ped.has_goal = true
	ped.goal = h.goal
	# Kto już doszedł, nie poprawia się o parę centymetrów, gdy ktoś go trąci - dopiero gdy naprawdę zszedł z miejsca.
	h.there = _far(ped, h.goal) < (STAY if h.there else ARRIVED)
	ped.goal_slack = 0.06 if in_hole or acts[h.who] == "paint" else (STAY if h.there else ARRIVED)
	ped.speed_mult = h.speed
	ped.pause_t = 0.0
	ped.face_on = _far(ped, h.goal) < (0.8 if ped.face_on else 0.45)
	ped.face_target = h.face


static func _far(ped: Pedestrian, p: Vector3) -> float:
	return Vector2(ped.global_position.x - p.x, ped.global_position.z - p.z).length()


func _watch_crew(dt: float) -> void:
	for h: Hand in hands:
		var ped: Pedestrian = _ped(h.who)
		h.dodge_t -= dt
		if ped == null or not works.peds.peds.has(h.id):
			h.gone_t += dt
			if h.gone_t > 20.0 and not Night.active and not works.traffic.seen_by_anyone([h.goal + Vector3.UP] as Array[Vector3]):
				h.id = _pick_id(h.who)
				_hire(h)
				_sync_crew()
			continue
		if Night.active or _far(ped, frame.origin) > LEASH:      # wywieźli go vanem: dalej żyje jako zwykły przechodzień
			ped.works = false
			ped.busy = false
			ped.pit = 0.0
			if ped.is_standing():
				ped.stop_chase()
			set_act(h.who, "")
			h.ped = null
			h.id = 0
			continue
		if ped.is_down() and not h.down:
			h.down = true
			var other: Pedestrian = _ped(1 - h.who)
			if _calm(other):
				_event("kid_down" if h.who == KID else "boss_down", 0.9)
		elif ped.is_standing():
			h.down = false


func _tick_phase(dt: float) -> void:
	_phase_t -= dt
	if phase == "fix":
		return
	if _fix_t > 0.0:
		_fix_t -= dt
		if _fix_t <= 0.0 and not _to_fix().is_empty():
			phase = "fix"
			_event("fix", 0.2)
			return
	if _phase_t > 0.0:
		return
	match phase:
		"work":
			if kind == "dziura" and _rng.randf() < 0.4:
				phase = "slack"
				_phase_t = _rng.randf_range(7.0, 12.0)
				_chat_t = minf(_chat_t, 1.5)
			else:
				phase = "break"
				_phase_t = _rng.randf_range(20.0, 32.0)
				_chat_t = minf(_chat_t, 4.0)
		_:
			phase = "work"
			_phase_t = _rng.randf_range(28.0, 46.0)
			_post_t = 0.0


func _tick_kid(dt: float) -> void:
	var h: Hand = hands[KID]
	var ped: Pedestrian = _ped(KID)
	if ped == null:
		return
	h.speed = 1.0
	match phase:
		"fix":
			_tick_fix(dt, h, ped)
		"break":
			h.goal = _world("rest1")
			h.face = _world("rest0")
			if _far(ped, h.goal) < 0.5:
				if acts[KID] not in ["smoke", "beer", "both"]:
					set_act(KID, ["smoke", "smoke", "beer", "both"][_rng.randi_range(0, 3)])
			elif acts[KID] not in ["smoke", "beer", "both"]:
				set_act(KID, "")
		"slack":
			h.goal = _world("kid")
			h.face = _world("boss0")
			set_act(KID, "lean")
		_:
			h.goal = _world("kid")
			h.face = _world("look")
			if kind == "pasy":
				_paint(dt, h, ped)
			elif _far(ped, h.goal) < 0.35:
				set_act(KID, TOOLS[kind])
				_progress(dt, h, ped)
			elif _far(ped, h.goal) > 0.8:
				set_act(KID, "")


func _progress(dt: float, h: Hand, ped: Pedestrian) -> void:
	match kind:
		"studzienka":
			h.face = _world("boss0")
			ped.pit = (1.12 if h.dodge_t > 0.0 else STAND_DEEP) * ped.size
			ped._immune_t = maxf(ped._immune_t, 0.4)       # stoi w dziurze: nie ma go jak przewrócić
		"dziura":
			if ped.is_standing():
				fill += dt * 0.0042
				if fill >= 1.0:
					fill = 0.0
					_event("hole_done", 0.3)
		"mlot":
			fill = maxf(fill - dt * 0.004, 0.12)
		"rura":
			_plug_t -= dt
			if _plug_t <= 0.0 and ped.road_tool != null and ped.road_tool._w > 0.9:
				_plug_t = _rng.randf_range(16.0, 30.0)
				var away: Vector3 = (_forward() + frame.basis.x * _rng.randf_range(-0.6, 0.6)).normalized()
				works.peds.knock(ped, Vector3.UP * 4.6 + away * 2.2, 0.5, false)
				works.peds.social.mind(ped).cause = ""
				h.down = true
				_event("kid_jet", 1.2)
	if absf(fill - _fill_sent) > 0.02:
		_fill_sent = fill
		WorldGenerator.tell_crew(self, &"_rpc_fill", [fill], false)


## Maluje zrywami, a po ostatnim kawałku szef każe zdrapać i zacząć od nowa.
func _paint(dt: float, h: Hand, ped: Pedestrian) -> void:
	h.goal = at(LINE_A, _line_s)
	h.face = at(LINE_A, _line_s + 4.0)
	if _redo > 0.0:
		_redo -= dt
		if _redo <= 0.0:
			_line_s = LINE_FROM
			fill = 0.0
			WorldGenerator.tell_crew(self, &"_rpc_fill", [0.0], false)
			set_act(KID, "")
		return
	if _far(ped, h.goal) > 0.9:
		set_act(KID, "")
		return
	set_act(KID, "paint")
	h.speed = 0.5
	_burst_t -= dt
	if _burst_t < -4.0:
		_burst_t = _rng.randf_range(3.0, 7.0)
	elif _burst_t <= 0.0 and ped.road_tool != null and ped.road_tool._w > 0.9:
		_line_s = minf(_line_s + dt * 0.32, LINE_TO)
		if _line_s >= LINE_TO:
			_redo = 9.0
			_event("line_done", 0.6)


func _tick_boss(dt: float) -> void:
	var h: Hand = hands[BOSS]
	var ped: Pedestrian = _ped(BOSS)
	if ped == null:
		return
	h.speed = 0.85
	if phase == "break":
		h.goal = _world("rest0")
		h.face = _world("rest1")
	else:
		h.goal = _world("boss%d" % _post)
		var kid: Pedestrian = _ped(KID)
		h.face = kid.global_position if kid != null else _world("look")
	_post_t -= dt
	if _post_t <= 0.0:
		_post_t = _rng.randf_range(14.0, 26.0)
		_post = _rng.randi_range(0, 1)
		set_act(BOSS, ["smoke", "both", "beer", "both"][_rng.randi_range(0, 3)])


# --- Host: zbieranie pachołków --------------------------------------------------------------------------

func _to_fix() -> Array:
	var out: Array = []
	for i: int in props._knocked:
		var item: Grabbable = props.item_of(i)
		if item == null or _skip.has(i) or item.mass > FIX_MASS or item.holder_count > 0 or item.carrier != null \
				or item.global_position.y - frame.origin.y > 1.1 or item.linear_velocity.length() > 1.0 \
				or item.global_position.distance_to(props._xf[i].origin) > FIX_REACH:
			continue
		out.append(i)
	return out


func _tick_fix(dt: float, h: Hand, ped: Pedestrian) -> void:
	set_act(KID, "")
	h.speed = 1.55
	if not ped.is_standing():
		_drop_load()
		return
	if _fix.is_empty():
		var list: Array = _to_fix()
		if list.is_empty():
			phase = "work"
			_phase_t = _rng.randf_range(20.0, 35.0)
			return
		var best: int = list[0]
		for i: int in list:
			if _far(ped, props.item_of(i).global_position) < _far(ped, props.item_of(best).global_position):
				best = i
		_fix = {"i": best, "stage": 0, "t": 0.0}
	var i: int = _fix["i"]
	var item: Grabbable = props.item_of(i)
	_fix["t"] = float(_fix["t"]) + dt
	if item == null or item.holder_count > 0 or float(_fix["t"]) > 15.0:
		if float(_fix["t"]) > 15.0:
			_skip[i] = true
		_drop_load()
		return
	if not _calm(ped):
		return
	if int(_fix["stage"]) == 0:
		h.goal = item.global_position
		h.face = h.goal
		if _far(ped, h.goal) < 0.75:
			_fix["stage"] = 1
			_fix["t"] = 0.0
			WorldGenerator.tell_crew(self, &"_rpc_carry", [i, h.id])
	else:
		h.goal = props._xf[i].origin
		h.face = h.goal
		if _far(ped, h.goal) < 0.7:
			_fix = {}
			WorldGenerator.tell_crew(self, &"_rpc_put", [i, true])


func _drop_load() -> void:
	if int(_fix.get("stage", 0)) == 1:
		WorldGenerator.tell_crew(self, &"_rpc_put", [_fix["i"], false])
	_fix = {}


## Czego młody nie przyniesie (ciężkie, daleko wywiezione), wraca na miejsce, gdy nikogo nie ma w pobliżu i nikt nie patrzy.
func _tidy_up() -> void:
	if works.traffic._nearest_player_dist(frame.origin) < 45.0:
		return
	for i: int in props._knocked.keys():
		var item: Grabbable = props.item_of(i)
		var where: Vector3 = item.global_position if item != null else props._xf[i].origin
		if item != null and (item.holder_count > 0 or item.carrier != null) or works.traffic._nearest_player_dist(where) < 45.0:
			continue
		if works.traffic.seen_by_anyone([where + Vector3.UP * 0.4, props._xf[i].origin + Vector3.UP * 0.6] as Array[Vector3]):
			continue
		WorldGenerator.tell_crew(props, &"_rpc_restore", [i])
		_skip.erase(i)
	if truck_id != 0 and works.traffic.cars.has(truck_id) and _truck().global_position.distance_to(_world("truck")) > 1.5:
		works.traffic.despawn(truck_id)      # staranowane auto stoi potem znowu na swoim miejscu
		truck_id = 0
		_arrive()


# --- Host: auta i gracze ---------------------------------------------------------------------------------

func _truck() -> TrafficCar:
	return works.traffic.cars.get(truck_id) if truck_id != 0 else null


func _watch_cars(_dt: float) -> void:
	var truck: TrafficCar = _truck()
	if truck != null and truck.linear_velocity.length() > 0.9:
		_event("truck_hit", 0.3, 14.0)
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		var body := v as RigidBody3D
		if body == null or body.sleeping or body.global_position.distance_to(frame.origin) > 24.0:
			continue
		var vel: Vector3 = body.linear_velocity * Vector3(1, 0, 1)
		var speed: float = vel.length()
		if speed < 2.5:
			continue
		for h: Hand in hands:
			_dodge(h, body, vel, speed)
		for hole: Array in holes:
			var key: String = "bump%d" % body.get_instance_id()
			if Vector2(body.global_position.x - (hole[0] as Vector3).x, body.global_position.z - (hole[0] as Vector3).z).length() < float(hole[1]) + 0.9 \
					and speed > 4.0 and float(_cool.get(key, 0.0)) <= 0.0:
				_cool[key] = 1.5
				body.apply_central_impulse(Vector3.UP * body.mass * clampf(speed * 0.11, 0.5, 1.5))
				WorldGenerator.tell_crew(self, &"_rpc_fx", ["splash" if kind == "rura" else "gravel", hole[0]])
				_event("bump", 1.4, 20.0)


## Van pędzi prosto na niego: czasem zdąży odskoczyć, a ze studzienki po prostu chowa głowę.
func _dodge(h: Hand, body: RigidBody3D, vel: Vector3, speed: float) -> void:
	var ped: Pedestrian = _ped(h.who)
	if ped == null or not ped.is_standing() or h.dodge_t > 0.0:
		return
	var to: Vector3 = (ped.global_position - body.global_position) * Vector3(1, 0, 1)
	var dir: Vector3 = vel / speed
	var ahead: float = to.dot(dir)
	var side: Vector3 = to - dir * ahead
	if ahead < -1.0 or ahead > speed * 0.9 + 2.5 or side.length() > 1.9:
		return
	if ped.pit > 0.0:
		h.dodge_t = 1.3
		_event("dodge", 1.5, 15.0)
		return
	h.dodge_t = 3.0
	if speed < 4.0 or _rng.randf() < (0.35 if h.who == BOSS else 0.2):
		return           # zagapił się
	var out: Vector3 = side.normalized() if side.length() > 0.1 else dir.cross(Vector3.UP)
	ped.shove_aside(out * 3.4)
	_event("dodge", 0.6, 12.0)


func _watch_players(dt: float) -> void:
	var gaping: bool = false
	for id: int in Net.players:
		var pl := Net.players[id] as Player
		if pl == null or not is_instance_valid(pl) or pl.vehicle != null:
			continue
		var d: float = Vector2(pl.global_position.x - frame.origin.x, pl.global_position.z - frame.origin.z).length()
		if d > 11.0:
			continue
		if pl.is_down():
			_event("player_down", 1.0, 25.0)
			continue
		if d < 7.0 and pl.global_position.distance_to(hands[BOSS].goal) < 4.5:
			gaping = true
		if kind != "studzienka" and kind != "rura" or float(_cool.get("fall%d" % id, 0.0)) > 0.0:
			continue
		var hole: Vector3 = (holes[0][0] as Vector3)
		var off := Vector2(pl.global_position.x - hole.x, pl.global_position.z - hole.z)
		if off.length() > 0.45 or absf(pl.global_position.y - hole.y) > 0.5:
			continue
		if kind == "rura":
			if acts[KID] == "plug":
				continue
			_cool["fall%d" % id] = 3.5
			if pl.request_knockdown(Vector3.UP * 6.2 + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)), 1.8, 0.2):
				WorldGenerator.tell_crew(self, &"_rpc_fx", ["splash", hole])
				_event("jet", 1.2, 8.0)
		elif acts[KID] != "hatch":
			_cool["fall%d" % id] = 5.0
			var push: Vector3 = Vector3(off.x, 0, off.y).normalized() if off.length() > 0.05 else frame.basis.x
			if pl.request_knockdown(push * 1.6 + Vector3.DOWN * 0.5, 1.7, 1.0):
				_event("fell_in", 1.0, 8.0)
	_stare = _stare + dt if gaping else 0.0
	if _stare > 8.0:
		_stare = -20.0
		_event("stare", 0.1, 45.0)


func _on_hit(i: int, v: RigidBody3D) -> void:
	_hits += 1
	_hit_t = 0.7
	_skip.erase(i)
	if v is Van and (v as Van).driver_id() != 0:
		_hit_by = (v as Van).driver_id()
	_fix_t = _rng.randf_range(6.0, 9.0)


func _rammed() -> void:
	var drive: DriveStyle = DriveStyle.of(get_tree())
	if _hits >= 4 and _hit_by != 0 and drive != null and float(_cool.get("style", 0.0)) <= 0.0:
		_cool["style"] = 25.0
		drive.add("roboty", clampf(_hits / 8.0, 0.6, 1.6))
	_event_t = 0.0
	_event("ram" if _hits >= 3 else "one", 0.4, 3.0)
	_hits = 0
	_hit_by = 0


func _on_taken(i: int, _peer: int) -> void:
	_skip.erase(i)
	_fix_t = maxf(_fix_t, 8.0)
	_event("taken", 0.5, 9.0)


## Klakson (VanStyle / StolenCar, grupa horn_watch).
func on_horn(van: Node3D) -> void:
	if _alive and van.global_position.distance_to(frame.origin) < 16.0:
		_event("honk", 0.5, 9.0)


## Ktoś odjeżdża zaparkowanym autem (TrafficManager, grupa theft_watch).
func on_car_theft(where: Vector3, _peer: int) -> void:
	if _alive and truck_id != 0 and not _lost and works.traffic.stolen.has(truck_id) and where.distance_to(frame.origin) < 25.0:
		_lost = true
		_event_t = 0.0
		_event("truck_gone", 1.2, 0.0)


# --- Host: rozmowy --------------------------------------------------------------------------------------

func _heard() -> bool:
	return works.traffic._nearest_player_dist(frame.origin) < HEAR


## Coś się stało: przerywają, co mówili, i komentują. `rest` - tyle sekund nie powtarzają tego tematu.
func _event(key: String, after: float, rest: float = 0.0) -> void:
	if _event_t > 0.0 or float(_cool.get(key, 0.0)) > 0.0 or not _heard():
		return
	_cool[key] = rest
	_event_t = 2.5
	_start(key, after)


func _start(key: String, after: float) -> void:
	var pool: Array = []
	for name: String in ([kind, kind, "any"] if key == "work" else [key]):
		pool.append_array(RoadLines.TALKS[name])
	var fresh: Array = pool.filter(func(c: Array) -> bool: return not _said.has(c[0][1]))
	if fresh.is_empty():
		fresh = pool
	_conv = (fresh[_rng.randi_range(0, fresh.size() - 1)] as Array).duplicate()
	_said.append(_conv[0][1])
	if _said.size() > 14:
		_said.pop_front()
	_conv_t = after
	_conv_late = 0.0


func _talk(dt: float) -> void:
	_conv_t -= dt
	if _conv.is_empty():
		_chat_t -= dt
		if _chat_t <= 0.0 and _conv_t <= 0.0:
			_chat_t = _rng.randf_range(5.0, 11.0)
			if _heard() and _calm(_ped(BOSS)) and _calm(_ped(KID)) and phase != "fix":
				_start(phase, 0.1)
		return
	if _conv_t > 0.0:
		return
	var line: Array = _conv[0]
	var ped: Pedestrian = _ped(line[0])
	if not _calm(ped):
		_conv_late += dt
		if _conv_late > 3.5:
			_conv.clear()
		return
	_conv.pop_front()
	_conv_late = 0.0
	var social: PedSocial = works.peds.social
	var gest: String = line[3]
	if line[0] == KID and acts[KID] in ["dig", "lean", "hammer", "paint", "plug", "hatch"] or ped.is_carrying():
		gest = "work"             # ręce zostają na narzędziu
	social._speak(ped, social.mind(ped), line[1], line[2], gest)
	_conv_t = social.mind(ped).wait + 0.15
