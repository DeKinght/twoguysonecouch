class_name PedThief
extends Node
## Złodziej-przechodzień: raz na jakiś czas pieszy podchodzi do małej rzeczy ze zlecenia, która
## leży na zewnątrz (ulica, chodnik, ogródek - nie w domu i nie w busie), i gdy nikt nie patrzy,
## zabiera ją i spokojnie odchodzi. Gracze dostają powiadomienie, a złodziej ma nad głową "!"
## i znacznik na kompasie. Gdy ktoś podejdzie blisko albo na niego spojrzy (celownikiem), złodziej
## upuszcza rzecz i ucieka biegiem. Jeśli zniknie z oczu i odejdzie daleko - rzecz przepada
## (strata w Ledgerze jako "Złodziej").
##
## Z vana: gdy van stoi z opuszczoną klapą (rampą), nikt nie siedzi za kierownicą i nikogo nie ma
## w pobliżu, złodziej podchodzi do końca rampy, wchodzi po niej i bierze rzecz z tyłu paki
## (tylko to, co leży na wyciągnięcie ręki od klapy - w głąb paki nie wchodzi). Potem schodzi
## po rampie i odchodzi jak z chodnika. Van ruszy albo klapa się podniesie - rezygnuje.
##
## Logika tylko na hoście (dziecko PedestrianManager, ta sama ścieżka u wszystkich - RPC).
## Klienci dostają: kto niesie co (przedmiot u nich wisi w ręce ich kopii pieszego) i komunikaty.

## Pierwsza próba po tylu sekundach zlecenia, kolejne po przerwie (od końca poprzedniej kradzieży).
const FIRST_DELAY := Vector2(40.0, 80.0)
const COOLDOWN := Vector2(80.0, 150.0)
## Złodziej nasłany przez konkurencję (Company.hired_thief): rusza szybciej i śmielej.
const HIRED_DELAY := Vector2(25.0, 45.0)
const HIRED_CLEAR: float = 8.0
## Gdy nie ma czego / kim ukraść - kolejna próba po tylu sekundach.
const RETRY: float = 4.0
## Co można ukraść: lekkie [kg] i nieduże [m, najdłuższy bok] rzeczy...
const SMALL_MASS: float = 15.0
const SMALL_SIZE: float = 0.75
## ...leżące nieruszane od tylu sekund...
const REST_TIME: float = 5.0
## ...do których da się dojść z chodnika (najdalej tyle metrów, bez płotów po drodze).
const REACH_NODE: float = 14.0
## Złodziej przychodzi chodnikami z najdalej tylu metrów (albo pojawia się w tej odległości).
const SEARCH_DIST: float = 75.0
const SPAWN_FROM: float = 18.0
## Przy wyborze rzeczy żaden gracz nie może być bliżej niż tyle [m].
const START_CLEAR: float = 12.0
## Ile czeka przy rzeczy, aż nikt nie będzie patrzył (potem rezygnuje).
const TAKE_WAIT: float = 8.0
const TAKE_TIME: float = 0.9
const APPROACH_MAX: float = 90.0
## Kradzież z paki: jak daleko od klapy w głąb paki sięga [m] i gdzie staje na rampie
## (część długości rampy liczona od zawiasu).
const VAN_REACH: float = 1.1
const VAN_STAND: float = 0.32
const REACH_STUCK: float = 4.0
## Zauważony: gracz bliżej niż NOTICE_NEAR albo celownik na złodzieju (do NOTICE_LOOK metrów)
## przez NOTICE_LOOK_TIME sekund.
const NOTICE_NEAR: float = 5.5
const NOTICE_LOOK: float = 30.0
const NOTICE_LOOK_TIME: float = 0.3
## Jak szeroko liczy się "patrzy na niego" [m w bok od środka ekranu, na odległości złodzieja].
const LOOK_RADIUS: float = 1.1
## Ucieczka z łupem: niewidziany przez ESCAPE_UNSEEN s i dalej niż ESCAPE_FAR od wszystkich.
const ESCAPE_UNSEEN: float = 10.0
const ESCAPE_FAR: float = 45.0
## Niesie nieco szybciej niż zwykły spacer, a po upuszczeniu biegnie tyle sekund.
const CARRY_SPEED: float = 1.2
const FLEE_TIME: float = 9.0

enum { NONE, APPROACH, REACH, TAKE, CARRY, FLEE }

var manager: PedestrianManager
var phase: int = NONE
var ped: Pedestrian = null
var item: Grabbable = null

var _cool: float = -1.0
var _t: float = 0.0
var _rest: Dictionary = {}         ## Grabbable -> [pozycja, ile leży nieruszany]
var _rest_timer: float = 0.0
var _interior: Dictionary = {}     ## JobHouse -> obrys wnętrza (AABB w układzie domu)
var _approach_node: int = -1
var _item_from: Vector3
var _item_name: String = ""        ## co niesie (rzecz może zniknąć mu z rąk)
var _progress_d: float = INF
var _progress_t: float = 0.0
var _look_t: float = 0.0
var _unseen: float = 0.0
var _check_t: float = 0.0
var _rng := RandomNumberGenerator.new()
## Firma konkurencji, która nasłała złodzieja na to zlecenie ("" = zwykły złodziej).
var _hired: String = ""
## Kradzież z vana: van, etap podejścia (0 do końca rampy, 1 po rampie), etap odejścia (0 zejście
## z rampy, 1 dalej chodnikiem).
var _van: Van = null
var _ramp_stage: int = 0

## U wszystkich: kto teraz niesie (do kompasu) i znaczek "!" nad nim.
var carrier_id: int = -1
var _mark: Label3D = null


func _ready() -> void:
	_rng.randomize()


## Pozycja złodzieja z łupem (kompas) albo null.
func target_position() -> Variant:
	if carrier_id < 0 or manager == null:
		return null
	var p: Pedestrian = manager.peds.get(carrier_id)
	if p == null:
		return null
	return p.global_position


# --- Host ---------------------------------------------------------------------------------------

func host_tick(dt: float) -> void:
	var session := get_tree().get_first_node_in_group("job") as JobSession
	if session == null:
		return
	if _cool < 0.0:
		_cool = _rng.randf_range(FIRST_DELAY.x, FIRST_DELAY.y)
		_hired = Company.server_take_hired_thief()
		if _hired != "":
			_cool = _rng.randf_range(HIRED_DELAY.x, HIRED_DELAY.y)
	_rest_timer -= dt
	if _rest_timer <= 0.0:
		_rest_timer = 0.5
		_track_rest(session, 0.5)
	if phase == NONE:
		_cool -= dt
		if _cool <= 0.0 and session.rivals() != null and session.rivals().active():
			_cool = RETRY  # konkurencja robi swoje - nie dwie kradzieże naraz
		if _cool <= 0.0:
			_cool = RETRY
			if try_start():
				_cool = _rng.randf_range(COOLDOWN.x, COOLDOWN.y)
		return
	_t += dt
	if ped == null or not is_instance_valid(ped) or not manager.peds.has(ped.id):
		_on_ped_gone()
		return
	match phase:
		APPROACH:
			_tick_approach(dt)
		REACH:
			_tick_reach(dt)
		TAKE:
			_tick_take(dt)
		CARRY:
			_tick_carry(dt)
		FLEE:
			if ped._hurry_t <= 0.0 and ped.is_standing():
				_release_ped()
				phase = NONE


## Gracze przebrani za kanapy: dla złodzieja to porządna, porzucona kanapa.
func _couches() -> Array:
	var out: Array = []
	for id: int in Net.players:
		var pl := Net.players[id] as Player
		if pl != null and is_instance_valid(pl) and pl.gear.couch != null and is_instance_valid(pl.gear.couch):
			out.append(pl.gear.couch)
	return out


## Rzeczy ze zlecenia: jak długo każda leży nieruszana.
func _track_rest(session: JobSession, dt: float) -> void:
	var seen: Dictionary = {}
	for entry in session._items + _couches():
		if not is_instance_valid(entry) or (entry as Node).is_queued_for_deletion():
			continue
		var it := entry as Grabbable
		seen[it] = true
		var rec: Array = _rest.get(it, [it.global_position, 0.0])
		var still: bool = it.holder_count == 0 and it.carrier == null \
				and (rec[0] as Vector3).distance_to(it.global_position) < 0.05
		_rest[it] = [it.global_position, float(rec[1]) + dt if still else 0.0]
	for it in _rest.keys():
		if not seen.has(it):
			_rest.erase(it)


## Szuka rzeczy do kradzieży i złodzieja. true = zaczęło się.
func try_start() -> bool:
	if not manager._graph_ready or manager.traffic._views.is_empty():
		return false
	var items: Array[Grabbable] = []
	for entry in _rest.keys():  # bez typu - zniszczona rzecz (np. zmielona) to zwolniony obiekt
		if is_instance_valid(entry) and can_steal(entry as Grabbable):
			items.append(entry as Grabbable)
	items.shuffle()
	for it in items:
		var node: int = _approach_for(it)
		if node < 0:
			continue
		var thief: Pedestrian = _pick_thief(node)
		if thief == null:
			continue
		_begin(thief, it, node)
		return true
	return false


## Czy rzecz nadaje się do kradzieży (mała, leży na zewnątrz, nikt jej nie trzyma i nie widzi).
func can_steal(it: Grabbable) -> bool:
	if it._destroyed or it.freeze or it.holder_count > 0 or it.carrier != null:
		return false
	if it._in_cargo and _van_of(it) == null:
		return false
	var disguise: bool = it is GearItem and (it as GearItem).rider != 0
	if not disguise and (it.mass > SMALL_MASS or maxf(it.size.x, maxf(it.size.y, it.size.z)) > SMALL_SIZE):
		return false
	if float((_rest.get(it, [Vector3.ZERO, 0.0]) as Array)[1]) < REST_TIME:
		return false
	var p: Vector3 = it.global_position
	if not disguise and manager.traffic._nearest_player_dist(p) < (HIRED_CLEAR if _hired != "" else START_CLEAR):
		return false
	var van: Van = _van_of(it) if it._in_cargo else null
	if van != null:
		var end: Vector3 = _ramp_out(van)
		return not manager.traffic.seen_by_anyone([p + Vector3.UP * 0.2, end + Vector3.UP * 0.5] as Array[Vector3])
	if not _outdoors(it):
		return false
	return not manager.traffic.seen_by_anyone([p + Vector3.UP * 0.2] as Array[Vector3])


## Van, z którego da się ukraść tę rzecz (stoi, klapa opuszczona, bez kierowcy, rzecz przy klapie).
func _van_of(it: Grabbable) -> Van:
	var van: Van = it._cargo_van
	if van == null or not is_instance_valid(van) or not _van_open(van):
		return null
	var l: Vector3 = van.to_local(it.global_position)
	if l.z > Van.CARGO_BACK_U * Van.S + VAN_REACH:
		return null  # za głęboko w pace
	return van


func _van_open(van: Van) -> bool:
	return van.net_door_open and van._door_angle > 0.98 and van.driver_id() == 0 \
			and van.linear_velocity.length() < 0.3 and van.global_basis.y.y > 0.9


## Koniec rampy na ziemi i trochę dalej od auta (tam podchodzi z chodnika).
func _ramp_out(van: Van) -> Vector3:
	var hinge: Vector3 = van._door.global_position
	var end: Vector3 = van._door.global_transform * Vector3(0.0, Van.S, 0.0)
	var out := Vector3(end.x - hinge.x, 0.0, end.z - hinge.z).normalized()
	return Vector3(end.x, end.y, end.z) + out * 0.45


## Gdzie stoi na rampie, biorąc rzecz (blisko zawiasu, przodem do paki).
func _ramp_stand(van: Van) -> Vector3:
	var hinge: Vector3 = van._door.global_position
	var end: Vector3 = van._door.global_transform * Vector3(0.0, Van.S, 0.0)
	return hinge.lerp(end, VAN_STAND)


## Na dworze: nie we wnętrzu domu ze zlecenia (domy nie mają kolizji dachu - obrys strefy
## dostawy, czyli wnętrza) i nic nad nią nie ma (sufit, daszek, dach busa).
func _outdoors(it: Grabbable) -> bool:
	for house: JobHouse in [manager.gen.pickup_house, manager.gen.destination_house, manager.gen.second_house]:
		if house == null or not is_instance_valid(house):
			continue
		if not _interior.has(house):
			_interior[house] = house.zone_bounds().grow(0.5)
		var box: AABB = _interior[house]
		if box.size != Vector3.ZERO:
			box.size.y += 20.0  # wszystkie piętra
			box.position.y -= 1.0
			if box.has_point(house.to_local(it.global_position)):
				return false
	var from: Vector3 = it.global_position + Vector3.UP * (it.size.y * 0.5 + 0.05)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 15.0)
	q.collision_mask = 1 | 4 | GardenProps.PROP_LAYER
	q.exclude = [it.get_rid()]
	return manager.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Węzeł chodnika, z którego da się podejść prosto do rzeczy (bez płotów, ścian i aut po drodze).
func _approach_for(it: Grabbable) -> int:
	var g: SidewalkGraph = manager.graph
	var van: Van = _van_of(it) if it._in_cargo else null
	var p: Vector3 = _ramp_out(van) if van != null else it.global_position
	var cands: Array = []
	for i in g.pos.size():
		if (g.adj[i] as Array).is_empty() or g.curb.has(i):
			continue
		var d: float = Vector2(g.pos[i].x - p.x, g.pos[i].z - p.z).length()
		if d <= REACH_NODE and absf(g.pos[i].y - p.y) < 1.5:
			cands.append([d, i])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for c: Array in cands.slice(0, 6):
		if _path_clear(g.pos[c[1]], p, it, van != null):
			return c[1]
	return -1


func _path_clear(from: Vector3, to: Vector3, it: Grabbable, to_point: bool = false) -> bool:
	var space: PhysicsDirectSpaceState3D = manager.get_world_3d().direct_space_state
	var dir: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	if dir.length() < 0.1:
		return true
	var side: Vector3 = dir.normalized().cross(Vector3.UP) * 0.25
	# Do samej rzeczy nie (stoi na czymś / przy ścianie); do końca rampy - tak, cała droga wolna.
	var stop: Vector3 = Vector3.ZERO if to_point else dir.normalized() * 0.4
	for h: float in [0.35, 1.0]:
		for s: float in [-1.0, 0.0, 1.0]:
			var a := Vector3(from.x, from.y + h, from.z) + side * s
			var b := Vector3(to.x, from.y + h, to.z) + side * s - stop
			var q := PhysicsRayQueryParameters3D.create(a, b)
			q.collision_mask = Pedestrian.PROBE_MASK
			q.exclude = [it.get_rid()]
			if not space.intersect_ray(q).is_empty():
				return false
	return true


## Złodziej: idący pieszy w pobliżu (po chodnikach) albo nowy, pojawiający się poza wzrokiem.
func _pick_thief(node: int) -> Pedestrian:
	var tree: Dictionary = _paths_to(node, SEARCH_DIST)
	var dist: Dictionary = tree["dist"]
	var best: Pedestrian = null
	var best_d: float = INF
	for o: Pedestrian in manager.peds.values():
		if o.state != Pedestrian.WALK or o._hurry_t > 0.0 or o.busy or o.has_goal or o.node_a < 0:
			continue
		if not dist.has(o.node_b):
			continue
		var d: float = float(dist[o.node_b])
		if d < best_d:
			best_d = d
			best = o
	if best == null:
		var opts: Array[int] = []
		for n: int in dist.keys():
			if float(dist[n]) < SPAWN_FROM or manager.graph.curb.has(n):
				continue
			var q: Vector3 = manager.graph.pos[n]
			if manager.traffic._nearest_player_dist(q) < PedestrianManager.SPAWN_MIN * 0.8:
				continue
			if manager.traffic.seen_by_anyone(PedestrianManager._points(q)):
				continue
			opts.append(n)
		if opts.is_empty():
			return null
		var n: int = opts[_rng.randi_range(0, opts.size() - 1)]
		best = manager._spawn(n)
		if best == null:
			return null
	best.route = _route(tree["next"], best.node_b, node)
	if not best.route.is_empty() and best.route[0] == best.node_a:
		# Cel za plecami - zawraca od razu (zakręt "w tył" na końcu odcinka by go zablokował).
		best.route.pop_front()
		var a: int = best.node_a
		best.node_a = best.node_b
		best.node_b = a
	best.node_c = best.pick_next(best.node_a, best.node_b) if best.node_b != node else -1
	return best


## Najkrótsze drogi chodnikami do węzła `goal` (Dijkstra od celu, do `limit` metrów):
## {dist: węzeł -> metry, next: węzeł -> następny węzeł w stronę celu}.
func _paths_to(goal: int, limit: float) -> Dictionary:
	var g: SidewalkGraph = manager.graph
	var dist: Dictionary = {goal: 0.0}
	var next: Dictionary = {}
	var open: Array[int] = [goal]
	var done: Dictionary = {}
	while not open.is_empty():
		var bi: int = 0
		for i in open.size():
			if float(dist[open[i]]) < float(dist[open[bi]]):
				bi = i
		var u: int = open[bi]
		open.remove_at(bi)
		if done.has(u):
			continue
		done[u] = true
		for v: int in g.adj[u]:
			var nd: float = float(dist[u]) + g.pos[u].distance_to(g.pos[v])
			if nd > limit or nd >= float(dist.get(v, INF)):
				continue
			dist[v] = nd
			next[v] = u
			open.append(v)
	return {"dist": dist, "next": next}


## Kolejne węzły od `from` (bez niego) do `goal` włącznie.
func _route(next: Dictionary, from: int, goal: int) -> Array[int]:
	var out: Array[int] = []
	var n: int = from
	while n != goal and next.has(n) and out.size() < 200:
		n = next[n]
		out.append(n)
	return out


func _begin(thief: Pedestrian, it: Grabbable, node: int) -> void:
	ped = thief
	item = it
	_approach_node = node
	_item_from = it.global_position
	_van = _van_of(it) if it._in_cargo else null
	_ramp_stage = 0
	thief.ground_every = _van != null  # po rampie: wysokość stóp co klatkę, nie co 0,4 s
	if _van != null:
		thief.goal_slack = 0.1  # dokładnie na rampę (zwykle staje ~0,5 m przed celem)
	ped.busy = true
	if ped.state == Pedestrian.IDLE:
		ped._set_state(Pedestrian.WALK)
	_set_phase(APPROACH)
	if ped.node_b == node or ped.node_a == node:
		_start_reach()


func _set_phase(p: int) -> void:
	phase = p
	_t = 0.0
	_look_t = 0.0
	_progress_d = INF
	_progress_t = 0.0


func _item_ok() -> bool:
	if _van != null and (not is_instance_valid(_van) or not _van_open(_van)):
		return false  # van ruszył / klapa w górę
	return is_instance_valid(item) and not item._destroyed and item.holder_count == 0 \
			and item.global_position.distance_to(_item_from) < 1.0


func _tick_approach(dt: float) -> void:
	if not _item_ok() or not ped.is_standing() or _t > APPROACH_MAX or _player_near(NOTICE_NEAR):
		_abort()
		return
	# Utknął (nie czeka na pasach, a stoi) - rezygnuje.
	_progress_t = _progress_t + dt if ped.state == Pedestrian.WALK and ped.vel.length() < 0.1 else 0.0
	if _progress_t > REACH_STUCK * 2.0:
		_abort()
		return
	# Węzeł podejścia za nami (albo zeszliśmy z trasy) - dalej prosto do rzeczy.
	var g: SidewalkGraph = manager.graph
	if ped.node_a == _approach_node or Vector2(ped.global_position.x - g.pos[_approach_node].x,
			ped.global_position.z - g.pos[_approach_node].z).length() < 0.9:
		_start_reach()
	elif ped.route.is_empty() and ped.node_b != _approach_node and ped.node_c != _approach_node:
		_abort()  # trasa się rozjechała (np. wstawał po przewróceniu)


func _start_reach() -> void:
	ped.route.clear()
	ped.goal = _ramp_out(_van) if _van != null else _item_stand_point()
	ped.has_goal = true
	_set_phase(REACH)


## Gdzie stanąć: przy rzeczy, od strony chodnika.
func _item_stand_point() -> Vector3:
	var p: Vector3 = item.global_position
	var from: Vector3 = manager.graph.pos[_approach_node]
	var d := Vector3(from.x - p.x, 0.0, from.z - p.z)
	var off: float = maxf(item.size.x, item.size.z) * 0.5 + 0.3
	return p + (d.normalized() * off if d.length() > off else d)


func _tick_reach(dt: float) -> void:
	if not _item_ok() or not ped.is_standing() or _player_near(NOTICE_NEAR):
		_abort()
		return
	var d: float = Vector2(ped.global_position.x - ped.goal.x, ped.global_position.z - ped.goal.z).length()
	if _van != null and _ramp_stage == 0 and d < 0.35:
		# Przy końcu rampy: teraz po rampie w górę, do klapy.
		_ramp_stage = 1
		ped.goal = _ramp_stand(_van)
		_progress_d = INF
		_progress_t = 0.0
		return
	if d < (0.6 if _van == null else 0.15):
		_set_phase(TAKE)
		ped.goal = ped.global_position
		_turn_to_item()
		return
	if d < _progress_d - 0.2:
		_progress_d = d
		_progress_t = 0.0
	else:
		_progress_t += dt
		if _progress_t > REACH_STUCK:
			_abort()


func _turn_to_item() -> void:
	var to: Vector3 = item.global_position - ped.global_position
	if Vector2(to.x, to.z).length() > 0.05:
		ped.rotation.y = atan2(-to.x, -to.z)


## Stoi przy rzeczy, rozgląda się - bierze, gdy nikt nie patrzy.
func _tick_take(dt: float) -> void:
	if not _item_ok() or not ped.is_standing() or _player_near(NOTICE_NEAR):
		_abort()
		return
	_check_t -= dt
	if _check_t > 0.0:
		return
	_check_t = 0.25
	if _t > TAKE_WAIT:
		_abort()
		return
	if _t < TAKE_TIME:
		return
	var pts: Array[Vector3] = PedestrianManager._points(ped.global_position)
	pts.append(item.global_position)
	if manager.traffic.seen_by_anyone(pts):
		return
	_set_phase(CARRY)
	_unseen = 0.0
	item.set_carrier(ped)
	_rest.erase(item)
	ped.speed_mult = CARRY_SPEED
	if _van != null:
		# Najpierw zejście z rampy (prosto w tył, nie przez róg auta), potem chodnikiem.
		_ramp_stage = 0
		ped.goal = _ramp_out(_van)
		ped.has_goal = true
	else:
		_walk_off()
	_item_name = item.item_name
	_send("_rpc_carry", [ped.id, item.get_path(), item.item_name, RivalCatalog.display_name(_hired) if _hired != "" else ""])
	_hired = ""  # nasłany zrobił swoje - kolejni to już zwykli złodzieje


## Odchodzi spokojnie chodnikiem - z powrotem do węzła, z którego przyszedł, dalej losowo.
func _walk_off() -> void:
	ped.has_goal = false
	ped.node_a = -1
	ped.node_b = _approach_node
	ped.node_c = ped.pick_next(-1, _approach_node)


func _tick_carry(dt: float) -> void:
	if not is_instance_valid(item) or item._destroyed:
		# Rzecz zniknęła mu z rąk (gracz wyskoczył z przebrania kanapy): "!" i znacznik na kompasie też znikają, a on w nogi.
		_send("_rpc_drop", [ped.id, NodePath(), _item_name])
		_run_off()
		return
	if _van != null and ped.has_goal and Vector2(ped.global_position.x - ped.goal.x,
			ped.global_position.z - ped.goal.z).length() < 0.4:
		_van = null  # zszedł z rampy
		_walk_off()
	if item.holder_count > 0 or ped.state == Pedestrian.DOWN:
		_drop(true)  # ktoś mu wyrwał albo go przewrócił
		return
	if _noticed(dt):
		_drop(true)
		return
	_check_t -= dt
	if _check_t > 0.0:
		return
	_check_t = 0.25
	if manager.traffic.seen_by_anyone(PedestrianManager._points(ped.global_position)):
		_unseen = 0.0
	else:
		_unseen += 0.25
	if _unseen >= ESCAPE_UNSEEN and (_has_rider() or manager.traffic._nearest_player_dist(ped.global_position) > ESCAPE_FAR):
		_escape()


## Ktoś podszedł albo patrzy prosto na niego (celownik na złodzieju, bez zasłon po drodze).
func _noticed(dt: float) -> bool:
	if _player_near(NOTICE_NEAR):
		return true
	var c: Vector3 = ped.global_position + Vector3.UP * 0.8 * ped.size
	var looking: bool = false
	var space: PhysicsDirectSpaceState3D = manager.get_world_3d().direct_space_state
	for v: Array in manager.traffic._views:
		var eye: Vector3 = v[0]
		if float(v[2]) >= TrafficManager.BLIND:
			continue
		var to: Vector3 = c - eye
		var d: float = to.length()
		if d > NOTICE_LOOK or d < 0.01:
			continue
		var off: float = (to - (v[1] as Vector3) * to.dot(v[1])).length()
		if to.dot(v[1]) <= 0.0 or off > LOOK_RADIUS:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, c)
		q.collision_mask = 1
		q.exclude = manager.traffic._ray_exclude
		if space.intersect_ray(q).is_empty():
			looking = true
			break
	_look_t = _look_t + dt if looking else 0.0
	return _look_t >= NOTICE_LOOK_TIME


func _player_near(r: float) -> bool:
	var p: Vector3 = ped.global_position
	for id: int in Net.players:
		var pl := Net.players[id] as Player
		if pl != null and is_instance_valid(pl) and pl.gear.couch == null and pl.global_position.distance_to(p) < r:
			return true
	return false


## Upuszcza łup i (flee) ucieka biegiem od najbliższego gracza.
func _drop(flee: bool) -> void:
	if is_instance_valid(item) and item.carrier == ped:
		JobSession.note_in(get_tree(), "thief_scared")
		var v: Vector3 = ped.vel
		item.set_carrier(null)
		item.linear_velocity = Vector3(v.x, 0.5, v.z)
		_send("_rpc_drop", [ped.id, item.get_path(), item.item_name])
	if not flee:
		_release_ped()
		phase = NONE
		return
	_run_off()


## Rzuca wszystko i ucieka biegiem od najbliższego gracza.
func _run_off() -> void:
	ped.speed_mult = 1.0
	ped._flee = true
	ped._hurry_t = FLEE_TIME
	if ped.is_standing() and ped.node_a >= 0 and ped.node_b >= 0:
		var g: SidewalkGraph = manager.graph
		var pl: Vector3 = _nearest_player_pos(ped.global_position)
		if g.pos[ped.node_b].distance_to(pl) < g.pos[ped.node_a].distance_to(pl):
			ped._turn_back()  # nie biegnie w stronę gracza
	_set_phase(FLEE)


func _nearest_player_pos(p: Vector3) -> Vector3:
	var best: Vector3 = p
	var best_d: float = INF
	for v: Array in manager.traffic._views:
		var d: float = (v[0] as Vector3).distance_to(p)
		if d < best_d:
			best_d = d
			best = v[0]
	return best


## Uciekł z łupem: rzecz przepada (strata dla firmy), złodziej znika (i tak nikt go nie widzi).
func _has_rider() -> bool:
	return is_instance_valid(item) and item is GearItem and (item as GearItem).rider != 0


func _escape() -> void:
	if _has_rider():  # ukradł gracza: odstawia go w spokojnym miejscu
		GearWorld.of(get_tree()).tell("alert", [0, "The thief put the couch down. The couch is looking at him", "CartoonGreen"])
		_drop(true)
		return
	var loss: int = roundi(item.value)
	var name_: String = item.item_name
	item.set_carrier(null)
	_send("_rpc_escaped", [ped.id, name_, loss])
	Ledger.record(Ledger.THIEF, name_, loss)
	JobSession.note_in(get_tree(), "stolen")
	item._server_destroy(false)
	var id: int = ped.id
	_release_ped()
	phase = NONE
	manager._despawn(id)


## Pieszy zniknął (za daleko od wszystkich) w trakcie - z łupem to ucieczka.
func _on_ped_gone() -> void:
	if _has_rider():
		item.set_carrier(null)
	elif phase == CARRY and is_instance_valid(item) and not item._destroyed:
		var loss: int = roundi(item.value)
		item.set_carrier(null)
		_send("_rpc_escaped", [-1, item.item_name, loss])
		Ledger.record(Ledger.THIEF, item.item_name, loss)
		JobSession.note_in(get_tree(), "stolen")
		item._server_destroy(false)
	ped = null
	item = null
	phase = NONE


func _abort() -> void:
	_release_ped()
	phase = NONE
	_cool = RETRY * 3.0  # zaraz spróbuje ktoś inny / gdzie indziej


## Pieszy wraca do zwykłego chodzenia.
func _release_ped() -> void:
	_van = null
	if ped != null and is_instance_valid(ped):
		ped.ground_every = false
		ped.goal_slack = 0.55
		ped.route.clear()
		ped.busy = false
		ped.speed_mult = 1.0
		if ped.has_goal:
			ped.has_goal = false
			var n: int = manager.graph.nearest(ped.global_position, 40.0)
			ped.node_a = -1
			ped.node_b = n
			ped.node_c = ped.pick_next(-1, n) if n >= 0 else -1
	ped = null
	item = null


## Pieszy przewrócony / usunięty przez kogoś innego (PedestrianManager._despawn).
func ped_removed(p: Pedestrian) -> void:
	if p.id == carrier_id:
		_set_mark(null)
		carrier_id = -1


# --- Sieć i komunikaty --------------------------------------------------------------------------

func _send(method: String, args: Array) -> void:
	for peer in manager._peers:
		callv("rpc_id", [peer, method] + args)
	callv(method, args)


@rpc("authority", "call_remote", "reliable")
func _rpc_carry(ped_id: int, item_path: NodePath, item_name: String, firm: String = "") -> void:
	var p: Pedestrian = manager.peds.get(ped_id)
	var it := get_node_or_null(item_path) as Grabbable
	if it != null and p != null and not multiplayer.is_server():
		it.set_carrier(p)
	carrier_id = ped_id
	_set_mark(p)
	if firm != "":
		_alert("A thief sent by %s swiped: %s" % [firm, item_name], "CartoonRed")
	else:
		_alert("Thief! Somebody swiped: %s" % item_name, "CartoonRed")


@rpc("authority", "call_remote", "reliable")
func _rpc_drop(_ped_id: int, item_path: NodePath, item_name: String) -> void:
	var it := get_node_or_null(item_path) as Grabbable
	if it != null and not multiplayer.is_server():
		it.set_carrier(null)
	carrier_id = -1
	_set_mark(null)
	_alert("You scared off the thief! He dropped: %s" % item_name, "CartoonGreen")


@rpc("authority", "call_remote", "reliable")
func _rpc_escaped(_ped_id: int, item_name: String, loss: int) -> void:
	carrier_id = -1
	_set_mark(null)
	_alert("The thief got away with: %s (−$%d)" % [item_name, loss], "CartoonRed")


func _alert(text: String, style: String) -> void:
	get_tree().call_group("hud", "show_alert", text, style)


## Czerwony "!" nad głową złodzieja (u każdego gracza).
func _set_mark(p: Pedestrian) -> void:
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	if p == null:
		return
	_mark = Label3D.new()
	_mark.text = "!"
	_mark.font = UITheme.hud_font(900)
	_mark.font_size = 160
	_mark.pixel_size = 0.004
	_mark.outline_size = 36
	_mark.modulate = Color("e8352b")
	_mark.outline_modulate = Color(0.1, 0.08, 0.1)
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.fixed_size = false
	_mark.position = Vector3(0.0, 1.75 * p.size, 0.0)
	p.add_child(_mark)
	var tw := _mark.create_tween().set_loops()
	tw.tween_property(_mark, "position:y", 1.9 * p.size, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_mark, "position:y", 1.75 * p.size, 0.45).set_trans(Tween.TRANS_SINE)
