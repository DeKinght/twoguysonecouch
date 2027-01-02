class_name RoadWorks
extends Node3D
## Losowe roboty drogowe na mapie: najwyżej MAX miejsc naraz, każde to RoadSite (pachołki, dziura, auto, szef i młody).
##
## Dwa rodzaje: zastawiony jeden pas (auta omijają go lewym, gdy nic nie jedzie) i cała droga (auta w ogóle tam nie skręcają,
## gracz może się przebić). Miejsca wybiera host: prosta, płaska ulica z dala od Siedziby, domów ze zlecenia, skrzyżowań i parkingów;
## chętniej po drodze ekipy. Skończone roboty znikają, gdy nikt nie patrzy, i pojawiają się gdzie indziej.
## W nocy (włamania) nikt nie pracuje.

const MAX: int = 5
const FROM_HQ: float = 42.0
const FROM_HOUSE: float = 30.0
const APART: float = 70.0              ## między robotami
const NEW_FAR: float = 75.0            ## nowe nie powstaje bliżej gracza
const END_FAR: float = 55.0
const LIFE := Vector2(420.0, 720.0)
const HALF: Array[String] = ["dziura", "studzienka", "pasy"]
const FULL: Array[String] = ["rura", "mlot"]
const RUN_MAX: int = 16

var gen: WorldGenerator
var traffic: TrafficManager
var peds: PedestrianManager
var stops: TrafficStops                ## kontrole drogowe - z dala od robót
var sites: Dictionary = {}             ## numer -> RoadSite
var auto: bool = true                  ## testy wyłączają losowanie

var _half: Array[Vector2i] = []
var _full: Array[Vector2i] = []
var _way: Dictionary = {}              ## moduły na trasie ekipy -> kierunek jazdy
var _next: int = 1
var _t: float = 0.5
var _wait: float = 0.0
var _rng := RandomNumberGenerator.new()
var _last: Array[String] = []


func _ready() -> void:
	_rng.randomize()
	if multiplayer.is_server():
		_find_places()
	else:
		set_physics_process(false)


func _physics_process(dt: float) -> void:
	if not multiplayer.is_server():
		return
	for s: RoadSite in sites.values():
		s.host_tick(dt)
	_t -= dt
	if _t > 0.0 or not auto:
		return
	_t = 1.0
	if Night.active:
		return
	for s: RoadSite in sites.values():
		if s.life <= 0.0 and _may_end(s):
			close(s.n)
			_wait = _rng.randf_range(5.0, 20.0)
			return
	_wait -= 1.0
	if sites.size() < MAX and _wait <= 0.0:
		if not _open_random():
			_wait = 5.0


# --- Wybór miejsca (host) -------------------------------------------------------------------------

func _find_places() -> void:
	var fine: Dictionary = {}
	for m: Vector2i in traffic._spawnable:
		fine[m] = true
	var houses: Array = [gen.pickup_house, gen.destination_house, gen.second_house].filter(func(h: Node3D) -> bool: return h != null)
	var hq := Vector3(WorldGenerator.HQ_CENTER.x, 0, WorldGenerator.HQ_CENTER.y)
	for m: Vector2i in traffic._spawnable:
		var c: Vector3 = gen._center(m)
		if _flat(c, hq) < FROM_HQ or houses.any(func(h: Node3D) -> bool: return _flat(h.global_position, c) < FROM_HOUSE):
			continue
		var step: Vector2i = _step(m)
		var long: bool = true
		for k: int in [-2, -1, 1, 2]:
			long = long and fine.has(m + step * k) and traffic._mask[m + step * k] == traffic._mask[m]
		var parked: bool = gen.parked_spots.any(func(s: Array) -> bool: return _flat(s[0], c) < 10.0)
		if long and not parked:
			_half.append(m)
		if not parked and fine.has(m + step) and fine.has(m - step):
			_full.append(m)
	var stops: Array = [hq] + houses.map(func(h: Node3D) -> Vector3: return h.global_position)
	for k in range(1, stops.size()):
		_mark_way(traffic.nearest_road(stops[k - 1]), traffic.nearest_road(stops[k]))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _step(m: Vector2i) -> Vector2i:
	return Vector2i(0, 1) if int(traffic._mask[m]) & (WorldGenerator.N | WorldGenerator.S) else Vector2i(1, 0)


## Najkrótsza droga od `a` do `b` (moduł -> kierunek, w którym się nim jedzie).
func _mark_way(a: Vector2i, b: Vector2i) -> void:
	var from: Dictionary = {a: 0}
	var queue: Array[Vector2i] = [a]
	var head: int = 0
	while head < queue.size() and not from.has(b):
		var m: Vector2i = queue[head]
		head += 1
		for d: int in WorldGenerator.DIRS:
			var nb: Vector2i = m + WorldGenerator.DIRS[d]
			if int(traffic._mask.get(m, 0)) & d and not from.has(nb):
				from[nb] = d
				queue.append(nb)
	var at: Vector2i = b
	while from.has(at) and int(from[at]) != 0:
		_way[at] = from[at]
		at -= WorldGenerator.DIRS[int(from[at])]


## Cały odcinek między skrzyżowaniami, na którym leży `m` (puste = za długi albo bez objazdu).
func run_of(m: Vector2i) -> Array:
	var run: Array = [m]
	for d: int in WorldGenerator.DIRS:
		if not int(traffic._mask.get(m, 0)) & d:
			continue
		var at: Vector2i = m + WorldGenerator.DIRS[d]
		var din: int = d
		while not run.has(at):
			var mask: int = traffic._mask.get(at, 0)
			if traffic.is_junction(at) or mask == 0:
				break
			run.append(at)
			if run.size() > RUN_MAX:
				return []
			var out: int = mask & ~TrafficManager.opposite(din)
			if out == 0:
				break
			din = out
			at += WorldGenerator.DIRS[out]
	return run


## Czy po zamknięciu `run` reszta miasta nadal trzyma się razem.
func _still_whole(run: Array) -> bool:
	var left: int = traffic._mask.size() - run.size()
	var start := Vector2i(-9999, 0)
	for m: Vector2i in traffic._mask:
		if not run.has(m):
			start = m
			break
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var m: Vector2i = queue.pop_back()
		for d: int in WorldGenerator.DIRS:
			var nb: Vector2i = m + WorldGenerator.DIRS[d]
			if int(traffic._mask[m]) & d and traffic._mask.has(nb) and not run.has(nb) and not seen.has(nb):
				seen[nb] = true
				queue.append(nb)
	return seen.size() >= left


func _open_random() -> bool:
	var full: bool = _rng.randf() < 0.45 and not sites.values().any(func(s: RoadSite) -> bool: return s.full)
	var list: Array[Vector2i] = _full if full else _half
	if list.is_empty():
		return false
	for attempt in 14:
		var m: Vector2i = list[_rng.randi_range(0, list.size() - 1)]
		if not _way.has(m) and attempt < 9 and _rng.randf() < 0.7:
			continue           # chętniej tam, gdzie ekipa i tak jedzie
		if _place_ok(m, full):
			var pool: Array = (FULL if full else HALF).filter(func(k: String) -> bool: return not _last.has(k))
			var kind: String = pool[_rng.randi_range(0, pool.size() - 1)]
			var heads: Array = [TrafficManager.dir_of(Vector3(_step(m).x, 0, _step(m).y)), TrafficManager.dir_of(-Vector3(_step(m).x, 0, _step(m).y))]
			var head: int = _way[m] if _way.has(m) and _rng.randf() < 0.75 else heads[_rng.randi_range(0, 1)]
			_last.append(kind)
			while _last.size() > 2:
				_last.pop_front()
			open(m, head, kind)
			return true
	return false


func _place_ok(m: Vector2i, full: bool) -> bool:
	if not traffic._mask.has(m) or traffic._closed.has(m):
		return false
	var c: Vector3 = gen._center(m)
	if sites.values().any(func(s: RoadSite) -> bool: return _flat(s.frame.origin, c) < APART):
		return false
	if stops != null and stops.near(c, TrafficStops.APART) != null:
		return false
	if traffic._nearest_player_dist(c) < NEW_FAR or traffic.seen_by_anyone([c + Vector3.UP] as Array[Vector3]):
		return false
	for o: Array in traffic.obstacles:
		if _flat(o[0], c) < 14.0:
			return false
	if full:
		var run: Array = run_of(m)
		if run.is_empty() or not _run_ok(run) or not _still_whole(run):
			return false
	return true


## Na zamykanym odcinku nikt nie jedzie i nie ma przy nim Siedziby ani domów ze zlecenia.
func _run_ok(run: Array) -> bool:
	for h: Node3D in [gen.pickup_house, gen.destination_house, gen.second_house]:
		if h != null and run.has(traffic.nearest_road(h.global_position)):
			return false
	if run.has(traffic.nearest_road(Vector3(WorldGenerator.HQ_CENTER.x, 0, WorldGenerator.HQ_CENTER.y))):
		return false
	for car: TrafficCar in traffic.cars.values():
		if not car.parked and run.has(traffic.nearest_road(car.global_position)):
			return false
	for s: RoadSite in sites.values():
		if run.has(s.module):
			return false
	if stops != null and stops.sites.values().any(func(s: TrafficStop) -> bool: return run.has(s.module)):
		return false
	return true


## Skończone roboty znikają, gdy nikogo nie ma w pobliżu, nikt nie patrzy i nikt nie niesie ich rzeczy.
func _may_end(s: RoadSite) -> bool:
	var c: Vector3 = s.frame.origin
	if traffic._nearest_player_dist(c) < END_FAR or traffic.seen_by_anyone([c + Vector3.UP, s.at(1.7, -6.0, 0.6), s.at(1.7, 6.0, 0.6)] as Array[Vector3]):
		return false
	return s.nothing_taken()


# --- Otwieranie i zamykanie (host -> wszyscy) --------------------------------------------------------

func open(m: Vector2i, head: int, kind: String) -> RoadSite:
	var n: int = _next
	_next += 1
	var seed_: int = _rng.randi() & 0xFFFFFF
	WorldGenerator.tell_crew(self, &"_rpc_open", [n, m, head, kind, seed_])
	var s: RoadSite = sites[n]
	s.life = _rng.randf_range(LIFE.x, LIFE.y)
	s.host_open(run_of(m) if s.full else [])
	return s


func close(n: int) -> void:
	if sites.has(n):
		(sites[n] as RoadSite).host_close()
		WorldGenerator.tell_crew(self, &"_rpc_close", [n])


@rpc("authority", "call_remote", "reliable")
func _rpc_open(n: int, m: Vector2i, head: int, kind: String, seed_: int) -> void:
	if sites.has(n) or not (HALF.has(kind) or FULL.has(kind)):
		return
	var s := RoadSite.new()
	s.name = "Site%d" % n
	s.n = n
	s.works = self
	s.module = m
	s.kind = kind
	s.full = FULL.has(kind)
	s.seed_ = seed_
	var h: Vector3 = TrafficManager.dir3(head)
	s.frame = Transform3D(Basis(h.cross(Vector3.UP), Vector3.UP, -h), gen.on_ground(gen._center(m)))
	sites[n] = s
	add_child(s)


@rpc("authority", "call_remote", "reliable")
func _rpc_close(n: int) -> void:
	if sites.has(n):
		var s: RoadSite = sites[n]
		sites.erase(n)
		s.visible = false
		get_tree().create_timer(0.6).timeout.connect(s.queue_free)   # przedmioty z pachołków kończą synchronizację


## Host: gość dopiero teraz ma miasto.
func _catch_up(peer: int) -> void:
	for s: RoadSite in sites.values():
		_rpc_open.rpc_id(peer, s.n, s.module, TrafficManager.dir_of(-s.frame.basis.z), s.kind, s.seed_)
		s.catch_up(peer)


func near(p: Vector3, r: float) -> RoadSite:
	for s: RoadSite in sites.values():
		if _flat(s.frame.origin, p) < r:
			return s
	return null
