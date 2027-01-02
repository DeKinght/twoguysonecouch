class_name TrafficStops
extends Node3D
## Losowe kontrole drogowe na mapie (każda to TrafficStop) - tak samo jak roboty drogowe (RoadWorks) i mniej więcej tak samo rzadko.
## Miejsca wybiera host: te same proste ulice, na których bywa zastawiony jeden pas, z pustym kawałkiem chodnika na pół radiowozu.
## Po odjeździe obu aut następna pojawia się gdzie indziej, poza wzrokiem graczy. W nocy (włamania) nikogo nie zatrzymują.

const MAX: int = 3
const APART: float = 60.0
const LIFE := Vector2(420.0, 720.0)
const WAIT := Vector2(45.0, 110.0)
const ROOM := Vector3(4.3, 6.4, 1.15)     ## wolne miejsce: do tej odległości od osi, na tyle w tył i w przód

var gen: WorldGenerator
var traffic: TrafficManager
var peds: PedestrianManager
var works: RoadWorks
var sites: Dictionary = {}                ## numer -> TrafficStop
var auto: bool = true                     ## testy wyłączają losowanie

var _next: int = 1
var _t: float = 1.0
var _wait: float = 2.0
var _rng := RandomNumberGenerator.new()
var _deck: Array = []


func _ready() -> void:
	_rng.randomize()
	set_physics_process(multiplayer.is_server())


func _physics_process(dt: float) -> void:
	for s: TrafficStop in sites.values():
		s.host_tick(dt)
	_t -= dt
	if _t > 0.0 or not auto:
		return
	_t = 1.0
	for s: TrafficStop in sites.values():
		if s.life <= 0.0 and _may_end(s):
			close(s.n)
			_wait = _rng.randf_range(WAIT.x, WAIT.y)
			return
	if Night.active:
		return
	_wait -= 1.0
	if sites.size() < MAX and _wait <= 0.0:
		_wait = 6.0 if _open_random() else 4.0


## Następna scenka z potasowanej talii - wracają dopiero, gdy były już wszystkie.
func pick_scene() -> String:
	if _deck.is_empty():
		_deck = StopLines.STOPS.keys()
		for i in range(_deck.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp: String = _deck[i]
			_deck[i] = _deck[j]
			_deck[j] = tmp
	return _deck.pop_back()


func _open_random() -> bool:
	var list: Array[Vector2i] = works._half
	if list.is_empty():
		return false
	for attempt in 12:
		var m: Vector2i = list[_rng.randi_range(0, list.size() - 1)]
		if not works._way.has(m) and attempt < 8 and _rng.randf() < 0.7:
			continue           # chętniej tam, gdzie ekipa i tak jedzie
		if not works._place_ok(m, false):
			continue
		var step: Vector2i = works._step(m)
		var heads: Array = [TrafficManager.dir_of(Vector3(step.x, 0, step.y)), TrafficManager.dir_of(-Vector3(step.x, 0, step.y))]
		if works._way.has(m) and _rng.randf() < 0.75:
			heads = [works._way[m]]
		elif _rng.randf() < 0.5:
			heads.reverse()
		for head: int in heads:
			if room(m, head):
				open(m, head)
				return true
	return false


func frame_of(m: Vector2i, head: int) -> Transform3D:
	var h: Vector3 = TrafficManager.dir3(head)
	return Transform3D(Basis(h.cross(Vector3.UP), Vector3.UP, -h), gen.on_ground(gen._center(m)))


## Czy na kawałku chodnika pod radiowozem nic nie stoi (rzeczy z GardenProps, latarnie, płoty, drzewa).
func room(m: Vector2i, head: int) -> bool:
	var f: Transform3D = frame_of(m, head)
	var inv: Transform3D = f.affine_inverse()
	var props: GardenProps = gen.props
	for i in props.count():
		var p: Vector3 = inv * props._xf[i].origin
		if p.x > 0.0 and p.x < ROOM.x and p.z > -ROOM.z - 4.0 and p.z < ROOM.y:
			if p.z > -ROOM.z or p.x < 3.1:
				return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.9, 5.4)
	q.shape = box
	q.transform = f * Transform3D(Basis.IDENTITY, Vector3(TrafficStop.PATROL.x + 0.1, 0.95, -TrafficStop.PATROL.y))
	q.collision_mask = 1 | 4
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Znika, gdy nikogo nie ma w pobliżu i nikt nie patrzy.
func _may_end(s: TrafficStop) -> bool:
	if s.patrol_id == 0 and s.civil_id == 0 and s.cop_id == 0:
		return true
	var c: Vector3 = s.frame.origin
	return traffic._nearest_player_dist(c) > RoadWorks.END_FAR and not traffic.seen_by_anyone([c + Vector3.UP, s.at(2.8, -3.0, 1.2), s.at(1.7, 2.4, 1.0)] as Array[Vector3])


# --- Otwieranie i zamykanie (host -> wszyscy) --------------------------------------------------------------

func open(m: Vector2i, head: int, scene: String = "") -> TrafficStop:
	var n: int = _next
	_next += 1
	WorldGenerator.tell_crew(self, &"_rpc_open", [n, m, head, _rng.randi() & 0xFFFFFF])
	var s: TrafficStop = sites[n]
	s.life = _rng.randf_range(LIFE.x, LIFE.y)
	s.scene = scene
	s.host_open()
	return s


func close(n: int) -> void:
	if sites.has(n):
		(sites[n] as TrafficStop).host_close()
		WorldGenerator.tell_crew(self, &"_rpc_close", [n])


@rpc("authority", "call_remote", "reliable")
func _rpc_open(n: int, m: Vector2i, head: int, seed_: int) -> void:
	if sites.has(n):
		return
	var s := TrafficStop.new()
	s.name = "Stop%d" % n
	s.n = n
	s.stops = self
	s.module = m
	s.seed_ = seed_
	s.frame = frame_of(m, head)
	sites[n] = s
	add_child(s)


@rpc("authority", "call_remote", "reliable")
func _rpc_close(n: int) -> void:
	if sites.has(n):
		var s: TrafficStop = sites[n]
		sites.erase(n)
		get_tree().create_timer(2.0).timeout.connect(s.queue_free)   # dogra dźwięk


## Host: gość dopiero teraz ma miasto.
func _catch_up(peer: int) -> void:
	for s: TrafficStop in sites.values():
		_rpc_open.rpc_id(peer, s.n, s.module, TrafficManager.dir_of(-s.frame.basis.z), s.seed_)
		s.catch_up(peer)


func near(p: Vector3, r: float) -> TrafficStop:
	for s: TrafficStop in sites.values():
		if TrafficStop._flat(s.frame.origin, p) < r:
			return s
	return null
