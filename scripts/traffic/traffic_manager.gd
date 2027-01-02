class_name TrafficManager
extends Node3D
## Ruch uliczny w wygenerowanym mieście.
##
## SIEĆ: tak jak van - fizykę i SI aut liczy wyłącznie host. Klienci dostają zdarzenia
## (pojawienie / zniknięcie auta, klakson) i ~15 razy na sekundę stan wszystkich aut
## (pozycja, obrót, prędkość, skręt kół), który interpolują z opóźnieniem ~0,12 s.
##
## OSZCZĘDNOŚĆ: na mapie jest najwyżej `Settings.traffic_cars()` aut i tylko w okolicy
## graczy. Auta pojawiają się i znikają WYŁĄCZNIE tam, gdzie żaden gracz ich nie widzi:
## poza polem widzenia, za budynkiem albo dalej niż VIS_FAR (tam modele aut i tak się już nie
## rysują). Widoczność sprawdzamy kilkoma promieniami (przód, tył, środek, dach) - wystarczy,
## że widać kawałek auta. Inne auta i vany nie zasłaniają (to nie budynek). Niewidoczne auto
## daleko od graczy idzie do recyklingu i pojawia się bliżej któregoś z nich.
## SI liczy się 10 razy na sekundę (rozłożone na klatki), siły fizyki co klatkę.
##
## PIERWSZEŃSTWO: każde skrzyżowanie (moduł z 3-4 wylotami) przydziela przejazd.
## Dwa przejazdy kolidują, gdy ich tory zbliżają się na < 3 m (zapas na obrys skręcającego
## auta, które jest wtedy ustawione ukosem) albo kończą na tym samym
## wylocie. Auto czeka na linii, jeśli przejeżdża ktoś kolidujący albo czeka ktoś, kto ma
## pierwszeństwo: wcześniej przyjechał (> 1 s), a przy równoczesnym - jedzie z prawej.
## Gdy wszyscy ustępują sobie nawzajem (4 auta naraz), po 1,5 s rusza najdłużej czekający.

const SCALE: float = 1.35         ## modele NpcCars: sedan 2,8 j. -> 3,8 m (2 m szerokości)
const LANE: float = 1.45          ## oś pasa od osi jezdni (ruch prawostronny)
const CURVE_G: float = 3.4        ## przyspieszenie boczne, z jakim auta biorą łuki [m/s2]
const HALF: float = WorldGenerator.M * 0.5
const SNAP_INTERVAL: float = 1.0 / 15.0
const RENDER_DELAY: float = 0.12
## Najwięcej aut w jednej paczce stanu: 30 × 40 B mieści się w ramce sieci.
const SNAP_CARS: int = 30

const SPAWN_MIN: float = 35.0
const SPAWN_MAX: float = 85.0
## Dalej niż to auta chowa pełna mgła (Settings.fog_far hosta, CityView) - tam auto może zniknąć nawet "na widoku",
## bo i tak go nie widać. Od DESPAWN_FAR nie liczymy go wcale.
static var VIS_FAR: float:
	get:
		return CityView.far() + 4.0
static var DESPAWN_FAR: float:
	get:
		return VIS_FAR + 12.0
const KEEP_NEAR: float = 22.0     ## bliżej gracza auto nigdy nie znika
const UNSEEN_TIME: float = 3.0
const RECYCLE_DIST: float = 90.0  ## niewidoczne auto dalej niż to znika po UNSEEN_TIME
const UNSEEN_MAX: float = 15.0    ## ... a bliżej (ale > KEEP_NEAR) po tylu sekundach
const VIEW_COS: float = 0.17      ## ~80° od kierunku patrzenia gracza (kamera bywa za głową)
const CAM_MARGIN: float = deg_to_rad(12.0)  ## zapas do pola widzenia kamery hosta
## ZAPARKOWANE AUTA: na miejscach z generatora miasta (WorldGenerator.parked_spots). To zwykłe
## auta (TrafficCar z `parked`) - stoją na hamulcu ręcznym, ale da się je przepchnąć vanem.
## Pojawiają się na miejscach bliżej gracza niż PARK_NEAR (poza jego wzrokiem), znikają dalej
## niż PARK_FAR, gdy nikt ich nie widzi - potem wracają na swoje miejsce. Nie liczą się do
## limitu ruchu ulicznego (Settings.traffic_cars), mają własny (PARK_MAX).
const PARK_NEAR: float = 85.0
const PARK_FAR: float = 115.0
const PARK_MAX: int = 32
## Rzecz na jezdni od tej masy [kg] i wysokości [m] jest dla kierowców przeszkodą.
const ITEM_MASS: float = 4.0
const ITEM_TALL: float = 0.3

enum { OBS_CAR, OBS_VAN, OBS_PED, OBS_ITEM }

var gen: WorldGenerator
var cars: Dictionary = {}          ## id -> TrafficCar
## Przeszkody dla SI (host, odświeżane 10x/s): [środek, promień obrysu, prędkość, rodzaj, węzeł,
## połówki prostokąta (x w bok, y wzdłuż), kierunek "przód", ile sekund stoi (vany, piesi, meble)]
var obstacles: Array = []
var _by_node: Dictionary = {}      ## węzeł -> wpis w obstacles
var blocks: Array = []             ## stałe przeszkody na jezdni (RoadSite: zastawiony pas) - wpisy jak w obstacles
var _closed: Dictionary = {}       ## moduły zamkniętej drogi (RoadWorks): nikt tam nie skręca ani się nie pojawia
var _still: Dictionary = {}        ## van / gracz -> ile sekund stoi
var time: float = 0.0              ## zegar hosta (do stanu wysyłanego klientom)

var _scenes: Array[PackedScene] = []
var _mask: Dictionary = {}         ## moduł drogi -> wyloty używane przez ruch (bez zamkniętych)
var _spawnable: Array[Vector2i] = []
var _junctions: Dictionary = {}    ## moduł -> {holders, waiting, last_grant}
var _conflict: Dictionary = {}     ## (din, dout, din2, dout2) -> bool
var _rng := RandomNumberGenerator.new()
var _next_id: int = 1
var _peers: Array[int] = []        ## host: klienci z gotowym ruchem
var _snap_timer: float = 0.0
var _vis_timer: float = 0.0
var _spawn_timer: float = 0.0
var _obs_timer: float = 0.0
var _ped_prev: Dictionary = {}     ## gracz -> poprzednia pozycja (prędkość pieszego)
var patrols: int = 0               ## co najmniej tyle radiowozów w ruchu (PoliceWatch)
var peds: PedestrianManager = null ## piesi na chodnikach (ustawia PedestrianManager)
var _views: Array = []             ## [oko, kierunek, cos kąta widzenia] każdego gracza (+ kamera hosta)
var _ray_exclude: Array[RID] = []  ## auta i vany - nie zasłaniają widoku
var _spot_car: Dictionary = {}     ## miejsce parkingowe -> id auta
var _parked_count: int = 0
var _kept_count: int = 0           ## auta z `keep` (bus konkurencji) - poza limitem ruchu
var _park_timer: float = 0.0
# Klient
var _clock_offset: float = -INF
var _synced: bool = false
var _request_timer: float = 0.5
var _audio_timer: float = 0.0
var horn_stream: AudioStreamWAV
## Skradzione auta (wytrych, CarPick): id -> StolenCar. Stoją pod tym węzłem jako "Stolen<id>" - u wszystkich tak samo.
var stolen: Dictionary = {}
var _alarms: Dictionary = {}       ## id zaparkowanego auta -> ile jeszcze wyje alarm [s]
const ALARM_TIME: float = 7.0
const ALARM_BEAT: float = 0.55
const STEAL_REACH: float = 5.5
const STOLEN_FAR: float = 170.0    ## porzucone i tak daleko od wszystkich - znika


func _ready() -> void:
	add_to_group("traffic")
	_rng.randomize()
	for car_name: String in NpcCars.names():
		_scenes.append(NpcCars.load_scene(car_name))
	_build_network()
	_build_conflicts()
	horn_stream = _make_horn()
	if multiplayer.is_server():
		Net.peer_left.connect(func(id: int) -> void: _peers.erase(id))


func is_host() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()


func _physics_process(delta: float) -> void:
	time += delta
	if not _alarms.is_empty():
		_tick_alarms(delta)
	if not is_host():
		_client_tick(delta)
		return
	# Każda z tych prac ma swój krok fizyki: razem w jednym robiły przycięcie. Kto trafi na zajęty krok, czeka na następny.
	_obs_timer -= delta
	_park_timer -= delta
	_spawn_timer -= delta
	if _obs_timer <= 0.0:
		_obs_timer = 0.1
		_update_obstacles(0.1)
	elif _park_timer <= 0.0:
		_park_timer = 0.5
		_update_parked()
		_update_stolen()
	elif _spawn_timer <= 0.0:
		_spawn_timer = 0.15 if _moving_count() < _car_limit() * 0.5 else 0.4
		if _moving_count() < _car_limit():
			_try_spawn()
	_vis_timer -= delta
	if _vis_timer <= 0.0:
		_vis_timer = VIS_EVERY
		_update_visibility()
	_look_at_cars(_vis_share)
	_snap_timer -= delta
	if _snap_timer <= 0.0:
		_snap_timer = SNAP_INTERVAL
		_send_snapshot()
	_audio_timer -= delta
	if _audio_timer <= 0.0:
		_audio_timer = 0.5
		_update_audio()


# --- Sieć dróg ------------------------------------------------------------------------------

func _build_network() -> void:
	var stubs: Dictionary = gen._edge.stubs if gen._edge != null else {}
	for m: Vector2i in gen._road_mask:
		if gen._type.get(m, 0) != WorldGenerator.ROAD or stubs.has(m):
			continue
		var mask: int = 0
		for d: int in WorldGenerator.DIRS:
			var nb: Vector2i = m + WorldGenerator.DIRS[d]
			if (gen._road_mask[m] & d) and gen._type.get(nb, 0) == WorldGenerator.ROAD and not stubs.has(nb) \
					and (gen._road_mask.get(nb, 0) & opposite(d)):
				mask |= d
		if mask == 0:
			continue
		_mask[m] = mask
		if (mask == (WorldGenerator.N | WorldGenerator.S) or mask == (WorldGenerator.E | WorldGenerator.W)) \
				and not gen.curves.at.has(m) and gen.terrain.is_flat(m):
			_spawnable.append(m)


static func opposite(d: int) -> int:
	return {WorldGenerator.N: WorldGenerator.S, WorldGenerator.S: WorldGenerator.N,
			WorldGenerator.E: WorldGenerator.W, WorldGenerator.W: WorldGenerator.E}[d]


static func dir3(d: int) -> Vector3:
	var v: Vector2i = WorldGenerator.DIRS[d]
	return Vector3(v.x, 0, v.y)


func is_junction(m: Vector2i) -> bool:
	return gen._bits(_mask.get(m, 0)) >= 3


func has_road(m: Vector2i) -> bool:
	return _mask.has(m)


## Kolejny wylot z modułu przy wjeździe w kierunku `din`: prosto częściej niż w bok,
## zawracanie tylko w ślepej uliczce.
func pick_exit(m: Vector2i, din: int) -> int:
	var mask: int = _mask.get(m, 0)
	var options: Array[int] = []
	var weights: Array[float] = []
	for d: int in WorldGenerator.DIRS:
		if (mask & d) and d != opposite(din):
			options.append(d)
			weights.append(2.2 if d == din else 1.0)
	if options.is_empty():
		return opposite(din)
	var total: float = 0.0
	for w in weights:
		total += w
	var r: float = _rng.randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[-1]


## Ile modułów jazdy dzieli każdy stan (moduł, kierunek wjazdu) od celu: Vector3i(x, y, din) -> liczba.
## Auto z celem (RivalVan) wybiera na każdym skrzyżowaniu wylot z najmniejszą. Brak stanu = nie dojedzie.
func distances_to(goal: Vector2i, goal_din: int) -> Dictionary:
	var out: Dictionary = {Vector3i(goal.x, goal.y, goal_din): 0}
	var queue: Array[Vector3i] = [Vector3i(goal.x, goal.y, goal_din)]
	var head: int = 0
	while head < queue.size():
		var s: Vector3i = queue[head]
		head += 1
		var from: Vector2i = Vector2i(s.x, s.y) - WorldGenerator.DIRS[s.z]   # skąd się tu wjeżdża
		if not _mask.has(from) or not (_mask[from] & s.z):
			continue
		for din: int in WorldGenerator.DIRS:
			if not (_mask[from] & opposite(din)) or not exits(from, din).has(s.z):
				continue
			var k := Vector3i(from.x, from.y, din)
			if not out.has(k):
				out[k] = int(out[s]) + 1
				queue.append(k)
	return out


## Wyloty, którymi wolno opuścić moduł (zawracanie tylko w ślepej uliczce).
func exits(m: Vector2i, din: int) -> Array[int]:
	var out: Array[int] = []
	var mask: int = _mask.get(m, 0)
	for d: int in WorldGenerator.DIRS:
		if (mask & d) and d != opposite(din):
			out.append(d)
	if out.is_empty():
		out.append(opposite(din))
	return out


## Odcinek trasy przez moduł: tor pasa od wjazdu do wylotu (łuk na skrętach).
func make_leg(m: Vector2i, din: int, dout: int, center := Vector3.INF) -> Dictionary:
	var c: Vector3 = gen._center(m) if center == Vector3.INF else center
	var t_in: Vector3 = dir3(din)
	var t_out: Vector3 = dir3(dout)
	var r_in: Vector3 = t_in.cross(Vector3.UP)
	var r_out: Vector3 = t_out.cross(Vector3.UP)
	var a: Vector3 = c - t_in * HALF + r_in * LANE
	var b: Vector3 = c + t_out * HALF + r_out * LANE
	var pts := PackedVector3Array()
	var limit: float = INF
	if center == Vector3.INF and gen.curves.at.has(m) and dout != opposite(din):   # łuk: oś z RoadCurves
		pts = gen.curves.leg_points(m, din, LANE)
		limit = sqrt(CURVE_G * gen.curves.radius(m))
	elif din == dout:
		for k in 4:
			pts.append(a.lerp(b, k / 3.0))
	elif dout == opposite(din):
		limit = 2.2
		pts = PackedVector3Array([a, c + r_in * LANE, c + t_in * 1.6 + r_in * 0.6, c + t_in * 2.2,
				c + t_in * 1.6 - r_in * 0.6, c - r_in * LANE, b])
	else:
		var ctrl: Vector3 = a + t_in * (b - a).dot(t_in)
		for k in 9:
			var t: float = k / 8.0
			pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
		limit = 3.0 if r_in.dot(t_out) > 0.5 else 4.8  # w prawo ciaśniej
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum.append(cum[k - 1] + pts[k - 1].distance_to(pts[k]))
	return {"m": m, "din": din, "dout": dout, "pts": pts, "cum": cum, "len": cum[-1],
			"junction": is_junction(m), "limit": limit}


## Najbliższy moduł drogi do punktu (do powrotu na drogę po wypadnięciu).
func nearest_road(p: Vector3) -> Vector2i:
	var g := Vector2i(roundi((p.x - WorldGenerator.ORIGIN.x) / WorldGenerator.M), roundi((p.z - WorldGenerator.ORIGIN.y) / WorldGenerator.M))
	var best := Vector2i(-99999, 0)
	var best_d: float = INF
	for r in 4:
		for x in range(g.x - r, g.x + r + 1):
			for z in range(g.y - r, g.y + r + 1):
				var m := Vector2i(x, z)
				if _mask.has(m):
					var dd: float = gen._center(m).distance_squared_to(Vector3(p.x, 0, p.z))
					if dd < best_d:
						best_d = dd
						best = m
		if best.x != -99999:
			return best
	return best


# --- Pierwszeństwo na skrzyżowaniach ----------------------------------------------------------

func _build_conflicts() -> void:
	var moves: Array = []
	for din: int in WorldGenerator.DIRS:
		for dout: int in WorldGenerator.DIRS:
			if dout != opposite(din):
				moves.append([din, dout, _dense(make_leg(Vector2i.ZERO, din, dout, Vector3.ZERO))])
	for a: Array in moves:
		for b: Array in moves:
			var hit: bool = a[1] == b[1] and a[0] != b[0]
			if not hit and a[0] != b[0]:
				for p: Vector3 in a[2]:
					for q: Vector3 in b[2]:
						if p.distance_squared_to(q) < 3.0 * 3.0:
							hit = true
							break
					if hit:
						break
			_conflict[_key(a[0], a[1], b[0], b[1])] = hit


func _dense(leg: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var pts: PackedVector3Array = leg["pts"]
	for k in range(1, pts.size()):
		var n: int = maxi(1, int(pts[k - 1].distance_to(pts[k]) / 0.5))
		for i in n:
			var p: Vector3 = pts[k - 1].lerp(pts[k], float(i) / n)
			if absf(p.x) < HALF - 0.2 and absf(p.z) < HALF - 0.2:  # tylko wnętrze skrzyżowania
				out.append(p)
	return out


static func _key(a: int, b: int, c: int, d: int) -> int:
	return a | (b << 4) | (c << 8) | (d << 12)


## Czy auto może wjechać na skrzyżowanie (wołane co tick SI, gdy zbliża się do linii).
func request_junction(car: TrafficCar, leg: Dictionary) -> bool:
	var m: Vector2i = leg["m"]
	if not _junctions.has(m):
		_junctions[m] = {"holders": {}, "waiting": {}, "last_grant": time}
	var j: Dictionary = _junctions[m]
	var holders: Dictionary = j["holders"]
	var waiting: Dictionary = j["waiting"]
	if holders.has(car.id):
		return true
	for hid: int in holders.keys():  # porzucone (auto zniknęło / utknęło)
		if not cars.has(hid) or time - holders[hid]["t"] > 12.0:
			holders.erase(hid)
	for wid: int in waiting.keys():
		if time - waiting[wid]["seen"] > 0.6:
			waiting.erase(wid)
	if not waiting.has(car.id):
		waiting[car.id] = {"din": leg["din"], "dout": leg["dout"], "t": time, "seen": time}
	var me: Dictionary = waiting[car.id]
	me["seen"] = time
	for hid: int in holders:
		var h: Dictionary = holders[hid]
		if _conflict.get(_key(h["din"], h["dout"], me["din"], me["dout"]), true):
			return false
	var blocked: bool = false
	var oldest: bool = true
	for wid: int in waiting:
		if wid == car.id:
			continue
		var o: Dictionary = waiting[wid]
		if o["t"] < me["t"] or (o["t"] == me["t"] and wid < car.id):
			oldest = false
		if _conflict.get(_key(o["din"], o["dout"], me["din"], me["dout"]), true) and _yields(me, o):
			blocked = true
	if blocked and not (holders.is_empty() and oldest and time - j["last_grant"] > 1.5):
		return false
	holders[car.id] = {"din": me["din"], "dout": me["dout"], "t": time}
	waiting.erase(car.id)
	j["last_grant"] = time
	return true


## Czy `me` ustępuje `other`: tamten przyjechał wyraźnie wcześniej albo równo z nami i z prawej.
func _yields(me: Dictionary, other: Dictionary) -> bool:
	if other["t"] < me["t"] - 1.0:
		return true
	if other["t"] > me["t"] + 1.0:
		return false
	var right: Vector3 = dir3(me["din"]).cross(Vector3.UP)
	return dir3(other["din"]).dot(right) < -0.7  # jedzie w naszą lewą stronę = nadjeżdża z prawej


func release_junction(car_id: int, m: Vector2i) -> void:
	if _junctions.has(m):
		(_junctions[m]["holders"] as Dictionary).erase(car_id)
		(_junctions[m]["waiting"] as Dictionary).erase(car_id)


# --- Przeszkody i widoczność (host) -------------------------------------------------------------

func _update_obstacles(dt: float) -> void:
	obstacles.clear()
	_by_node.clear()
	for id: int in cars:
		var car: TrafficCar = cars[id]
		var f: Vector3 = car.forward()
		var e := Vector2(car.half_w, car.half_l + car.tail * 0.5)
		_add_obstacle([car.global_position + f * (car._center_z - car.tail * 0.5), e.length(), car.linear_velocity, OBS_CAR, car, e, f, 0.0])
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Node3D
		var vf: Vector3 = van.global_basis.z
		vf.y = 0.0
		vf = vf.normalized() if vf.length_squared() > 0.001 else Vector3.FORWARD
		var vel: Vector3 = (van as RigidBody3D).linear_velocity if multiplayer.is_server() else Vector3.ZERO
		var e: Vector2 = (van as Van).obstacle_half if van is Van else Vector2(1.3, 2.75)  # van 5,5 x 2,6 m
		_add_obstacle([van.global_position, e.length(), vel, OBS_VAN, van, e, vf, _still_time(van, vel, dt)])
	_views.clear()
	_ray_exclude.clear()
	for car: TrafficCar in cars.values():
		_ray_exclude.append(car.get_rid())
	for node in get_tree().get_nodes_in_group("vehicles"):
		if node is CollisionObject3D:
			_ray_exclude.append((node as CollisionObject3D).get_rid())
	# Kamera hosta (dokładne pole widzenia, także z vana i z kamery zza pleców).
	var cam: Camera3D = get_viewport().get_camera_3d()
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if cam != null and (me == null or me.gear.couch == null):  # kanapa niczego nie widzi
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var aspect: float = vp.x / maxf(vp.y, 1.0)
		var half_h: float = atan(tan(deg_to_rad(cam.fov * 0.5)) * maxf(aspect, 1.0))
		_views.append([cam.global_position, -cam.global_basis.z, cos(minf(half_h + CAM_MARGIN, PI * 0.5))])
	for id: int in Net.players:
		var p := Net.players[id] as Player
		if p == null or not is_instance_valid(p):
			continue
		var blind: bool = p.gear.couch != null  # przebrany za kanapę: miasto wokół niego żyje, ale jego nikt nie widzi
		_views.append([p.head.global_position, -p.head.global_basis.z, BLIND if blind else VIEW_COS])
		if blind:
			continue
		var seated: bool = not p._find_my_seat().is_empty()
		var prev: Vector3 = _ped_prev.get(p, p.global_position)
		_ped_prev[p] = p.global_position
		if seated:
			continue
		var pv: Vector3 = (p.global_position - prev) / dt
		_add_obstacle([p.global_position, 0.45, pv, OBS_PED, p, Vector2(0.45, 0.45), Vector3.FORWARD, _still_time(p, pv, dt)])
	if peds != null:
		peds.add_obstacles(dt)
	_add_furniture(dt)
	for o: Array in blocks:
		_add_obstacle(o)


## Meble i rozstawiony sprzęt na dworze: kierowcy pchali kanapę przed maską przez pół ulicy, jakby jej nie widzieli.
func _add_furniture(dt: float) -> void:
	for node in get_tree().get_nodes_in_group("grabbables"):
		var it := node as Grabbable
		if it == null or it.mass < ITEM_MASS or it.is_indoors() or it.is_in_cargo() or it.carrier != null or it.pocket_of != 0 or it.is_queued_for_deletion():
			continue
		_add_box(it, it.global_position, it.size, it.linear_velocity if it.holder_count > 0 or not it.sleeping else Vector3.ZERO, dt)
	for node in get_tree().get_nodes_in_group("gear_props"):
		var prop := node as GearProp
		if prop != null and prop.collision_layer & 1 and prop.kind != "dolek":
			var box: AABB = GearCatalog.bounds(GearProp.MODELS[prop.kind])
			_add_box(prop, prop.to_global(box.get_center()), box.size, Vector3.ZERO, dt)


## Bryła leżąca dowolnym bokiem: najbardziej pionowa oś to wysokość, dwie pozostałe dają prostokąt.
func _add_box(node: Node3D, at: Vector3, size: Vector3, vel: Vector3, dt: float) -> void:
	var b: Basis = node.global_basis.orthonormalized()
	var up: int = 1
	for k in 3:
		if absf(b[k].y) > absf(b[up].y) + 0.01:
			up = k
	if size[up] < ITEM_TALL:
		return
	var side: int = (up + 1) % 3
	var ahead: int = (up + 2) % 3
	var f := Vector3(b[ahead].x, 0.0, b[ahead].z)
	if f.length_squared() < 0.01:
		return
	var e := Vector2(size[side], size[ahead]) * 0.5
	_add_obstacle([at, e.length(), vel, OBS_ITEM, node, e, f.normalized(), _still_time(node, vel, dt)])


func _add_obstacle(o: Array) -> void:
	obstacles.append(o)
	_by_node[o[4]] = o


func _still_time(node: Node, vel: Vector3, dt: float) -> float:
	var t: float = float(_still.get(node, 0.0)) + dt if Vector2(vel.x, vel.z).length() < 0.4 else 0.0
	_still[node] = t
	return t


## Wpis przeszkody danego auta (aktualny z ostatniego odświeżenia).
func obstacle_of(car: Node3D) -> Array:
	if _by_node.has(car):
		return _by_node[car]
	var tc := car as TrafficCar
	var f: Vector3 = tc.forward()
	var e := Vector2(tc.half_w, tc.half_l)
	return [tc.global_position + f * tc._center_z, e.length(), tc.linear_velocity, OBS_CAR, tc, e, f, 0.0]


## Punkty auta do sprawdzania widoczności: środek, przód, tył (nisko) i dach.
static func car_points(pos: Vector3, fwd: Vector3, half_len: float) -> Array[Vector3]:
	return [pos + Vector3(0, 0.9, 0), pos + fwd * half_len * 0.9 + Vector3(0, 0.7, 0),
			pos - fwd * half_len * 0.9 + Vector3(0, 0.7, 0), pos + Vector3(0, 1.6, 0)]


## Czy któryś gracz widzi choć jeden z punktów (stożek patrzenia + zasłonięcie budynkiem).
func seen_by_anyone(points: Array[Vector3]) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for v: Array in _views:
		if float(v[2]) >= BLIND:
			continue
		var eye: Vector3 = v[0]
		for p: Vector3 in points:
			var to: Vector3 = p - eye
			var d: float = to.length()
			if d < KEEP_NEAR:
				return true
			if d > VIS_FAR or to.dot(v[1]) < float(v[2]) * d:
				continue
			var q := PhysicsRayQueryParameters3D.create(eye, p)
			q.collision_mask = 1
			q.exclude = _ray_exclude
			if space.intersect_ray(q).is_empty():
				return true
	return false


## Kosinus, którego żaden kierunek nie osiągnie: punkt widzenia, który nic nie widzi.
const BLIND: float = 2.0


func _nearest_player_dist(p: Vector3) -> float:
	var best: float = INF
	for v: Array in _views:
		best = minf(best, Vector2((v[0] as Vector3).x - p.x, (v[0] as Vector3).z - p.z).length())
	return best


## Wszyscy gracze są pod dachem: ulicy prawie nie widać, więc nie ma po co ciągle wymieniać na niej aut i przechodniów na nowych
## (jedno pojawienie się kosztuje kilka ms, a w budynku działo się to co sekundę). Liczone razem z widocznością aut.
const ROOF_UP: float = 14.0        ## tyle nad oczami szukamy dachu [m]
var all_inside: bool = false


func _everyone_inside() -> bool:
	if _views.is_empty():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for v: Array in _views:
		var q := PhysicsRayQueryParameters3D.create(v[0], (v[0] as Vector3) + Vector3.UP * ROOF_UP, 1, _ray_exclude)
		if not space.intersect_ray(q).get("collider") is StaticBody3D:     # kabina auta to nie dach
			return false
	return true


## Czy ktoś widzi auto, liczą promienie (do ośmiu na auto). Wszystkie auta w jednym kroku fizyki to było przycięcie cztery razy na
## sekundę, więc w każdym kroku sprawdzamy tylko jedno albo dwa; na każde i tak przychodzi kolej co VIS_EVERY.
const VIS_EVERY: float = 0.25
const VIS_STEPS: int = 14          ## o krok mniej, niż trwa VIS_EVERY: kolejka zdąży się skończyć
var _vis_queue: Array = []         ## id aut, na które w tej rundzie jeszcze nikt nie patrzył
var _vis_share: int = 0            ## tyle aut na krok


var _think_step: int = -1
var _think_left: int = 0


## Kierowca myśli co 0,1 s (sześć kroków fizyki). Gdy na jeden krok trafi ich za dużo, nadmiarowy czeka na następny i od tej pory myśli
## już w innym momencie, więc auta same rozkładają się równo.
func may_think() -> bool:
	var now: int = Engine.get_physics_frames()
	if now != _think_step:
		_think_step = now
		_think_left = ceili((cars.size() - _parked_count) / 6.0)
	_think_left -= 1
	return _think_left >= 0


func _look_at_cars(count: int) -> void:
	for k in mini(count, _vis_queue.size()):
		var id: int = _vis_queue.pop_back()
		if cars.has(id):
			_look_at_car(id, VIS_EVERY)


func _update_visibility() -> void:
	_look_at_cars(_vis_queue.size())   # reszta poprzedniej rundy
	all_inside = _everyone_inside()
	# Za dużo aut (gracz zmniejszył limit) - znikają te niewidoczne.
	if _moving_count() > _car_limit():
		for id: int in cars.keys():
			if _moving_count() <= _car_limit():
				break
			var c: TrafficCar = cars[id]
			if not c.parked and not c.keep and c.unseen > 0.0:
				_despawn(id)
	_vis_queue = cars.keys()
	_vis_share = ceili(float(_vis_queue.size()) / VIS_STEPS)


func _look_at_car(id: int, dt: float) -> void:
	var car: TrafficCar = cars[id]
	var p: Vector3 = car.global_position + Vector3.UP
	if car.hunt.is_valid():
		return   # bierze udział w pościgu (RoadEvents sprząta samo)
	var near: float = _nearest_player_dist(p)
	if car.keep:
		var seen: bool = near < VIS_FAR and seen_by_anyone(car_points(car.global_position, car.forward(), car.half_l))
		car.unseen = 0.0 if seen else car.unseen + dt
		return
	if near > DESPAWN_FAR or car.global_position.y < -10.0:
		_despawn(id)
		return
	if car.parked and near <= PARK_FAR:
		car.unseen = 0.0  # blisko graczy i tak zostaje - bez promieni widoczności
		return
	if seen_by_anyone(car_points(car.global_position, car.forward(), car.half_l)):
		car.unseen = 0.0
	else:
		car.unseen += dt
		if car.parked:
			if car.unseen > UNSEEN_TIME and near > PARK_FAR:
				_despawn(id)  # wróci na swoje miejsce, gdy ktoś będzie blisko
			return
		# Niewidoczne auto w okolicy zostaje (zaraz może wjechać w pole widzenia),
		# dalsze idzie do recyklingu i pojawia się bliżej któregoś gracza. Widoczne nie
		# znika nigdy (chyba że dalej niż VIS_FAR - wtedy już go nie widać).
		if (car.unseen > UNSEEN_TIME and near > RECYCLE_DIST) or (car.unseen > UNSEEN_MAX and not all_inside):
			_despawn(id)
		elif car._jam_t > TrafficCar.VANISH_TIME and car.unseen > 0.5:
			_despawn(id)  # zakleszczone, nikt nie patrzy - sprzątamy korek


func _car_limit() -> int:
	return roundi(Settings.traffic_cars() * (0.45 if Night.active else 1.0))


func _moving_count() -> int:
	return cars.size() - _parked_count - _kept_count


## Zaparkowane auta na wolnych miejscach w pobliżu graczy (poza ich wzrokiem; zaraz po
## wygenerowaniu miasta - od razu, gra i tak stoi na wczytywaniu).
func _update_parked() -> void:
	if gen == null or gen.parked_spots.is_empty() or _views.is_empty():
		return
	for idx in gen.parked_spots.size():
		if _parked_count >= PARK_MAX:
			return
		if _spot_car.has(idx):
			continue
		var spot: Array = gen.parked_spots[idx]
		var pos: Vector3 = spot[0]
		if _nearest_player_dist(pos) > PARK_NEAR:
			continue
		var fwd := Vector3(sin(float(spot[1])), 0.0, cos(float(spot[1])))
		if time > 2.0 and seen_by_anyone(car_points(pos, fwd, 2.2)):
			continue
		var free: bool = true
		for o: Array in obstacles:
			if (o[0] as Vector3).distance_to(pos) < float(o[1]) + 1.6:
				free = false
				break
		if free:
			_spawn_parked(idx)


func _spawn_parked(idx: int) -> void:
	var spot: Array = gen.parked_spots[idx]
	var id: int = _next_id
	_next_id += 1
	var model: int = NpcCars.pick(_rng, 1)
	var paint: int = _pick_paint()
	var t := Transform3D(Basis(Vector3.UP, float(spot[1])), (spot[0] as Vector3) + Vector3(0, 0.02, 0))
	var car: TrafficCar = _create(id, model, paint, t, idx)
	car.parked = true
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, model, paint, true, t, time)


# --- Pojawianie się i znikanie ------------------------------------------------------------------

func _try_spawn() -> void:
	if _views.is_empty() or _spawnable.is_empty():
		return
	var anchor: Vector3 = _views[_rng.randi_range(0, _views.size() - 1)][0]
	for attempt in 24:
		var m: Vector2i = _spawnable[_rng.randi_range(0, _spawnable.size() - 1)]
		if _closed.has(m):
			continue
		var c: Vector3 = gen._center(m)
		var d: float = Vector2(c.x - anchor.x, c.z - anchor.z).length()
		if d < SPAWN_MIN or d > SPAWN_MAX or _nearest_player_dist(c) < SPAWN_MIN * 0.8:
			continue
		var mask: int = _mask[m]
		var dirs: Array[int] = []
		for dd: int in WorldGenerator.DIRS:
			if mask & dd:
				dirs.append(dd)
		var din: int = dirs[_rng.randi_range(0, 1)]
		var heading: Vector3 = dir3(din)
		var pos: Vector3 = gen.on_ground(c + heading.cross(Vector3.UP) * LANE)
		var free: bool = true
		for o: Array in obstacles:
			if (o[0] as Vector3).distance_to(pos) < 11.0:
				free = false
				break
		for car: TrafficCar in cars.values():
			if car.global_position.distance_to(pos) < 11.0:
				free = false
				break
		if not free or seen_by_anyone(car_points(pos, heading, 2.4)):
			continue
		_spawn(m, din, pos, heading)
		return


func _pick_paint() -> int:
	return _rng.randi_range(0, NpcCars.PALETTE.size() - 1)


func _spawn(m: Vector2i, din: int, pos: Vector3, heading: Vector3) -> void:
	var id: int = _next_id
	_next_id += 1
	var model: int = NpcCars.pick(_rng, 0)
	if patrols > 0 and _police_count() < patrols:
		model = NpcCars.names().find("policja")
	var paint: int = _pick_paint()
	var t := Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), pos + Vector3(0, 0.02, 0))
	var car: TrafficCar = _create(id, model, paint, t)
	car.start_route(m, din)
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, model, paint, false, t, time)


## Auto na zamówienie (RoadEvents): rodzaj z NpcCars, stoi w `pos` przodem do `heading`.
func spawn_named(model_name: String, pos: Vector3, heading: Vector3) -> TrafficCar:
	var id: int = _next_id
	_next_id += 1
	var model: int = NpcCars.names().find(model_name)
	var t := Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), pos)
	var car: TrafficCar = _create(id, model, 0, t)
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, model, 0, false, t, time)
	return car


## Auto drogowców: stoi zaparkowane na robotach i samo nie znika (sprząta je RoadSite).
func spawn_work_car(model_name: String, paint: int, pos: Vector3, heading: Vector3) -> TrafficCar:
	var id: int = _next_id
	_next_id += 1
	var model: int = NpcCars.names().find(model_name)
	var t := Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), pos)
	var car: TrafficCar = _create(id, model, paint, t, -1, true)
	car.keep = true
	_kept_count += 1
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, model, paint, true, t, time)
	return car


## Stojące auto na zamówienie (spawn_work_car) rusza w drogę i od tej chwili jest zwykłym autem z ruchu.
func set_off(id: int) -> void:
	var car: TrafficCar = cars.get(id)
	if car == null or not car.parked:
		return
	if car.keep:
		car.keep = false
		_kept_count -= 1
	car.drive_away(nearest_road(car.global_position), dir_of(car.forward()))
	for peer in _peers:
		_rpc_set_off.rpc_id(peer, id)


@rpc("authority", "call_remote", "reliable")
func _rpc_set_off(id: int) -> void:
	var car: TrafficCar = cars.get(id)
	if car != null:
		car.start_engine()


## Zamyka drogę dla aut: znikają wyloty modułów `run` i te, którymi się w nie wjeżdża. Zwraca stare maski (open_run).
func close_run(run: Array) -> Dictionary:
	var old: Dictionary = {}
	for m: Vector2i in run:
		_closed[m] = true
		for d: int in WorldGenerator.DIRS:
			var nb: Vector2i = m + WorldGenerator.DIRS[d]
			if _mask.get(m, 0) & d and not run.has(nb):
				old[nb] = old.get(nb, _mask[nb])
				_mask[nb] = int(_mask[nb]) & ~opposite(d)
		old[m] = _mask[m]
	for m: Vector2i in run:
		_mask.erase(m)
	return old


func open_run(old: Dictionary) -> void:
	for m: Vector2i in old:
		_mask[m] = int(_mask.get(m, 0)) | int(old[m])
		_closed.erase(m)


## Kierunek (bit wylotu, jak w masce drogi) najbliższy wektorowi.
static func dir_of(v: Vector3) -> int:
	var best: int = 1
	for d: int in [1, 2, 4, 8]:
		if dir3(d).dot(v) > dir3(best).dot(v):
			best = d
	return best


func _police_count() -> int:
	var n: int = 0
	for car: TrafficCar in cars.values():
		n += int(not car.parked and NpcCars.is_police(car.model_scene))
	return n


func _create(id: int, model: int, paint: int, t: Transform3D, parked_spot: int = -1,
		parked: bool = false) -> TrafficCar:
	var rival: bool = model >= RivalVan.MODEL_BASE
	var car: TrafficCar = RivalVan.new() if rival else TrafficCar.new()
	car.name = "Car%d" % id
	car.model_index = model
	if rival:
		car.keep = true
		_kept_count += 1
	car.parked = parked or parked_spot >= 0  # zgaszony silnik i światła (także u klienta)
	if parked_spot >= 0:
		car.parked_spot = parked_spot
		_spot_car[parked_spot] = id
		_parked_count += 1
	car.heavy = false if rival else NpcCars.CARS.values()[model][2]
	car.paint = paint
	car.engine_type = "diesel4" if rival else NpcCars.CARS.values()[model][3]
	car.id = id
	car.manager = self
	car.model_scene = RivalVan.MODEL if rival else _scenes[model]
	car.transform = t
	add_child(car)
	cars[id] = car
	return car


func _known_model(model: int) -> bool:
	return (model >= 0 and model < _scenes.size()) or RivalVan.firm_index(model) >= 0


## Host: bus konkurencji (numer firmy z RivalCatalog.RIVALS) na module `m`, w kierunku `din`. Nie znika
## sam - despawn() woła ten, kto go zamówił (RivalCrew).
func spawn_rival(firm: int, m: Vector2i, din: int) -> RivalVan:
	var id: int = _next_id
	_next_id += 1
	var heading: Vector3 = dir3(din)
	var pos: Vector3 = gen.on_ground(gen._center(m) + heading.cross(Vector3.UP) * LANE)
	var t := Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), pos + Vector3(0, 0.02, 0))
	var model: int = RivalVan.MODEL_BASE + firm
	var van := _create(id, model, 0, t) as RivalVan
	for peer in _peers:
		_rpc_spawn.rpc_id(peer, id, model, 0, false, t, time)
	return van


func despawn(id: int) -> void:
	_despawn(id)


func _despawn(id: int) -> void:
	if not cars.has(id):
		return
	var car: TrafficCar = cars[id]
	car.release_all()
	cars.erase(id)
	if car.keep:
		_kept_count -= 1
	if car.parked_spot >= 0:
		_spot_car.erase(car.parked_spot)
		_parked_count -= 1
	obstacles = obstacles.filter(func(o: Array) -> bool: return o[4] != car)
	_by_node.erase(car)
	car.queue_free()
	if is_host():
		for peer in _peers:
			_rpc_despawn.rpc_id(peer, id)


func honk(car: TrafficCar) -> void:
	car.play_horn()
	for peer in _peers:
		_rpc_honk.rpc_id(peer, car.id)


# --- Kradzież zaparkowanych aut ------------------------------------------------------------------

static func of(tree: SceneTree) -> TrafficManager:
	return tree.get_first_node_in_group("traffic") as TrafficManager


## Zaparkowane auto, na które ktoś patrzy z bliska (promień z oczu), albo null.
func parked_ahead(from: Vector3, dir: Vector3, reach: float, skip: Array[RID]) -> TrafficCar:
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1, skip)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var car: TrafficCar = hit.get("collider") as TrafficCar if not hit.is_empty() else null
	return car if car != null and car.parked and not car.occupied and not car is RivalVan else null


## Zamek otwarty (CarPick): prośba do hosta o zamianę zaparkowanego auta na takie, którym da się jeździć.
func request_steal(id: int) -> void:
	if is_host():
		_server_steal(multiplayer.get_unique_id(), id)
	else:
		_rpc_ask_steal.rpc_id(1, id)


## Wytrych się omsknął.
func request_fumble(id: int) -> void:
	if is_host():
		_server_fumble(multiplayer.get_unique_id(), id)
	else:
		_rpc_ask_fumble.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_steal(id: int) -> void:
	if is_host():
		_server_steal(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_fumble(id: int) -> void:
	if is_host():
		_server_fumble(multiplayer.get_remote_sender_id(), id)


func _thief_at(peer: int, id: int) -> TrafficCar:
	var car: TrafficCar = cars.get(id)
	var who: Player = Net.get_player(peer)
	if car == null or who == null or not car.parked or car.occupied or car is RivalVan or who.global_position.distance_to(car.global_position) > STEAL_REACH:
		return null
	return car if CarPick.has_tool(who) else null


func _server_steal(peer: int, id: int) -> void:
	var car: TrafficCar = _thief_at(peer, id)
	if car == null:
		return
	var model: int = car.model_index
	var paint: int = car.paint
	var t: Transform3D = car.global_transform
	_despawn(id)
	var mine: StolenCar = _add_stolen(id, model, paint, t)
	mine._server_interact(peer, "seat%d" % Van.SEAT_DRIVER)
	for p in _peers:
		_rpc_stolen.rpc_id(p, id, model, paint, t)
	get_tree().call_group("theft_watch", "on_car_theft", t.origin, peer)


func _server_fumble(peer: int, id: int) -> void:
	var car: TrafficCar = _thief_at(peer, id)
	if car == null or _alarms.has(id) or _rng.randf() < 0.4:   # czasem zamek wybacza
		return
	start_alarm(id)
	for p in _peers:
		_rpc_alarm.rpc_id(p, id)
	get_tree().call_group("theft_watch", "on_car_theft", car.global_position, peer)


@rpc("authority", "call_remote", "reliable")
func _rpc_alarm(id: int) -> void:
	start_alarm(id)


func start_alarm(id: int) -> void:
	_alarms[id] = ALARM_TIME


## Alarm: klakson i światła na zmianę.
func _tick_alarms(delta: float) -> void:
	for id: int in _alarms.keys():
		var left: float = float(_alarms[id]) - delta
		var car: TrafficCar = cars.get(id)
		if car == null or left <= 0.0:
			_alarms.erase(id)
			if car != null:
				car.flash(false)
			continue
		var on: bool = fmod(left, ALARM_BEAT) > ALARM_BEAT * 0.5
		if on != (fmod(float(_alarms[id]), ALARM_BEAT) > ALARM_BEAT * 0.5):
			car.flash(on)
			if on:
				car.play_horn()
		_alarms[id] = left


func _add_stolen(id: int, model: int, paint: int, t: Transform3D) -> StolenCar:
	var car := StolenCar.new()
	car.name = "Stolen%d" % id
	car.car_id = id
	car.model_name = NpcCars.names()[model]
	car.paint = paint
	car.traffic = self
	car.transform = t
	add_child(car)
	stolen[id] = car
	return car


@rpc("authority", "call_remote", "reliable")
func _rpc_stolen(id: int, model: int, paint: int, t: Transform3D) -> void:
	if not stolen.has(id) and model >= 0 and model < _scenes.size():
		_add_stolen(id, model, paint, t)
	_rpc_stolen_ready.rpc_id(1, id)


## Klient ma już ten węzeł - dopiero teraz host zaczyna mu wysyłać jego stan.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_stolen_ready(id: int) -> void:
	if is_host() and stolen.has(id):
		(stolen[id] as StolenCar).net_sync.set_visibility_for(multiplayer.get_remote_sender_id(), true)


@rpc("authority", "call_remote", "reliable")
func _rpc_stolen_gone(id: int) -> void:
	_drop_stolen(id)


func _drop_stolen(id: int) -> void:
	if stolen.has(id):
		(stolen[id] as Node).queue_free()
		stolen.erase(id)


## Porzucone daleko od wszystkich znika; dopóki ktoś jeździ kradzionym, po mieście kręcą się radiowozy.
func _update_stolen() -> void:
	for id: int in stolen.keys():
		var car: StolenCar = stolen[id]
		if not car.is_empty():
			patrols = maxi(patrols, 2)
		elif _nearest_player_dist(car.global_position) > STOLEN_FAR:
			_drop_stolen(id)
			for peer in _peers:
				_rpc_stolen_gone.rpc_id(peer, id)


# --- Synchronizacja -----------------------------------------------------------------------------

func _send_snapshot() -> void:
	if _peers.is_empty():
		return
	var data := PackedFloat32Array()
	data.resize(cars.size() * 10)
	var k: int = 0
	for id: int in cars:
		var car: TrafficCar = cars[id]
		# Śpiące (stojące zaparkowane) auto: stan wysyłamy przy zaśnięciu (parę razy, bo paczki giną) - klient trzyma
		# ostatnią pozycję. Mniejszy pakiet (40 aut co 1/15 s nie mieściło się w jednej ramce).
		if not car.sleeping:
			car.snap_left = TrafficCar.SNAPS_ASLEEP
		elif car.snap_left > 0:
			car.snap_left -= 1
		else:
			continue
		var q: Quaternion = car.global_basis.get_rotation_quaternion()
		var p: Vector3 = car.global_position
		var vals: Array[float] = [float(id), p.x, p.y, p.z, q.x, q.y, q.z, q.w, car.speed(), car.steer]
		for v in vals:
			data[k] = v
			k += 1
	data.resize(k)
	if k == 0:
		return
	# Najwyżej tyle aut w paczce, żeby zmieściła się w jednej ramce sieci (większe giną o wiele częściej).
	for at in range(0, k, SNAP_CARS * 10):
		var part: PackedFloat32Array = data.slice(at, mini(at + SNAP_CARS * 10, k))
		for peer in _peers:
			_rpc_state.rpc_id(peer, time, part)


func _client_tick(delta: float) -> void:
	if not _synced:
		_request_timer -= delta
		if _request_timer <= 0.0:
			_request_timer = 2.0
			_rpc_request_full.rpc_id(1)
	var render_t: float = time + _clock_offset - RENDER_DELAY
	if _clock_offset == -INF:
		return
	for car: TrafficCar in cars.values():
		car.client_update(render_t, delta)
	_audio_timer -= delta
	if _audio_timer <= 0.0:
		_audio_timer = 0.5
		_update_audio()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_full() -> void:
	if not multiplayer.is_server():
		return
	var peer: int = multiplayer.get_remote_sender_id()
	if not peer in _peers:
		_peers.append(peer)
	_rpc_hello.rpc_id(peer, time)
	for id: int in cars:
		var car: TrafficCar = cars[id]
		_rpc_spawn.rpc_id(peer, id, car.model_index, car.paint, car.parked, car.global_transform, time)
	for id: int in stolen:
		var mine: StolenCar = stolen[id]
		_rpc_stolen.rpc_id(peer, id, NpcCars.names().find(mine.model_name), mine.paint, mine.global_transform)


@rpc("authority", "call_remote", "reliable")
func _rpc_hello(host_time: float) -> void:
	_synced = true
	_clock_offset = maxf(_clock_offset, host_time - time)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn(id: int, model: int, paint: int, parked: bool, t: Transform3D, host_time: float) -> void:
	_synced = true
	if cars.has(id) or not _known_model(model):
		return
	var car: TrafficCar = _create(id, model, paint, t, -1, parked)
	car.push_state(host_time, t.origin, t.basis.get_rotation_quaternion(), 0.0, 0.0)


@rpc("authority", "call_remote", "reliable")
func _rpc_despawn(id: int) -> void:
	_despawn(id)


## "unreliable", a nie "unreliable_ordered": Steam nie zna tego drugiego i wysyłał pozycje jak ważne wiadomości, więc po każdym
## zgubionym pakiecie wszystko inne czekało na jego powtórkę. Starsze paczki odrzuca push_state().
@rpc("authority", "call_remote", "unreliable")
func _rpc_state(host_time: float, data: PackedFloat32Array) -> void:
	var offset: float = host_time - time
	# Największe przesunięcie = najmniejsze opóźnienie sieci; skoki opóźnienia nie szarpią obrazu.
	_clock_offset = offset if offset > _clock_offset else lerpf(_clock_offset, offset, 0.02)
	for k in range(0, data.size(), 10):
		var car: TrafficCar = cars.get(int(data[k]))
		if car != null:
			car.push_state(host_time, Vector3(data[k + 1], data[k + 2], data[k + 3]),
					Quaternion(data[k + 4], data[k + 5], data[k + 6], data[k + 7]), data[k + 8], data[k + 9])


@rpc("authority", "call_remote", "unreliable")
func _rpc_honk(id: int) -> void:
	var car: TrafficCar = cars.get(id)
	if car != null:
		car.play_horn()


# --- Dźwięk -------------------------------------------------------------------------------------

## Silnik słychać tylko z aut blisko kamery (mało odtwarzaczy naraz).
func _update_audio() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	for car: TrafficCar in cars.values():
		car.set_engine_audible(car.global_position.distance_to(cam.global_position) < EngineSound.MAX_DISTANCE)


## Klakson: dwa tony (jak w małym aucie), generowany raz w pamięci.
func _make_horn() -> AudioStreamWAV:
	var rate: int = 22050
	var n: int = int(rate * 0.42)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var t: float = float(i) / rate
		var env: float = minf(1.0, t / 0.02) * minf(1.0, (0.42 - t) / 0.05)
		var s: float = 0.0
		for f: float in [392.0, 494.0]:
			var ph: float = fmod(t * f, 1.0)
			s += (1.0 if ph < 0.5 else -1.0) * 0.6 + sin(TAU * f * t) * 0.4
		var v: int = int(clampf(s * 0.22 * env, -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav
