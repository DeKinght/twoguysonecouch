class_name JobCalls
extends Node
## Telefon służbowy: w trakcie zlecenia kilka razy dzwoni ktoś z fuchą (CallCatalog). Odbiera kto chce (akcja "phone"),
## nieodebrany telefon nic nie kosztuje. Węzeł "World/Job/Calls" - ta sama ścieżka u wszystkich.
##
## Host wybiera telefon pasujący do chwili (_prepare: musi dać się zrobić teraz), liczy postęp i ogłasza
## stan. U każdego HudPhone (ui/hud_phone.gd) rysuje komórkę, a CallMarker pokazuje cel w mieście.
## Zarobek wchodzi do rozliczenia (JobCatalog.compute_result, "calls").

signal ringing
signal started
signal progressed
signal ended(result: String, text: String, pay: int)   ## result: "win", "lose", "missed"

enum State {IDLE, RINGING, ACTIVE}

const FIRST: Vector2 = Vector2(50.0, 80.0)     ## [s] od startu zlecenia do pierwszego telefonu
const BREAK: Vector2 = Vector2(75.0, 130.0)    ## przerwa między telefonami
const RETRY: float = 8.0                       ## nic nie pasuje do chwili - spróbuj znowu
const RING_TIME: float = 20.0
const MOST: int = 3                            ## najwyżej tyle telefonów na zlecenie
const LAST_MINUTES: float = 120.0              ## pod koniec czasu nikt już nie przeszkadza
const MIN_PAY: int = 40
const SPOT_RADIUS: float = 3.0                 ## paczka liczy się w takim kole
const HORN_RADIUS: float = 16.0
const CRASH: float = 2.6                       ## [m/s] nagłej zmiany prędkości busa = dzwon
const DRIVE_PACE: float = 7.0                  ## [m/s] średnie tempo jazdy do liczenia czasu dojazdu
const WORK_TIME: float = 0.25
const RIDE_RADIUS: float = 7.5                 ## tak blisko trzeba stanąć, żeby pasażerka wsiadła albo wysiadła
const PATIENCE: int = 4                        ## tyle dzwonów wytrzyma

var state: int = State.IDLE
var passenger: int = 0                         ## pasażerka z "podwozka" (numer pieszego) - ta z dwóch babć, która dzwoniła (na hoście)
## Bieżący telefon: {id, who, name, offer, task, win, lose, goal, time, reward, fine, node}.
var call_data: Dictionary = {}
var left: float = 0.0
var have: int = 0
## Dokąd prowadzi znacznik; INF = nigdzie.
var spot: Vector3 = Vector3.INF
var earned: int = 0
var fines: int = 0
var won: int = 0
var parcel: Grabbable = null

var _rng := RandomNumberGenerator.new()
var _wait: float = 0.0
var _count: int = 0
var _tick: float = 0.0
var _by: int = 0                ## kto odebrał (host)
var _sum: float = 0.0           ## metry albo sekundy tańca (host)
var _before: Dictionary = {}    ## co było na pace przy starcie zakładu (host)
var _drop := Vector3.INF        ## dokąd paczka (host)
var _horn_ms: int = 0
var _parcels: int = 0
var _aboard: bool = false       ## pani Halinka już jedzie (host)
var _bumps: int = 0
var _marker: CallMarker
static var _recent: Array[String] = []   ## ostatnie rodzaje, żeby kolejne zlecenia nie zaczynały się tak samo


static func of(tree: SceneTree) -> JobCalls:
	return tree.get_first_node_in_group("job_calls") as JobCalls


func _ready() -> void:
	add_to_group("job_calls")
	add_to_group("horn_watch")
	add_to_group("crash_watch")
	_rng.randomize()
	_wait = _rng.randf_range(FIRST.x, FIRST.y)
	_marker = CallMarker.new()
	_marker.calls = self
	add_child(_marker)
	var stunts: StuntWatch = _session().stunts()
	if stunts != null:
		stunts.stunt.connect(_on_stunt)


func _session() -> JobSession:
	return get_parent() as JobSession


func _physics_process(delta: float) -> void:
	if state != State.IDLE:
		left = maxf(left - delta, 0.0)
	if not multiplayer.is_server():
		return
	match state:
		State.IDLE:
			_wait -= delta
			if _wait <= 0.0:
				_wait = RETRY
				_ring_any()
		State.RINGING:
			if left <= 0.0:
				_send(&"_rpc_end", ["missed", "", 0])
		State.ACTIVE:
			_track(delta)


# --- Dzwonienie (host) --------------------------------------------------------------------------

func _ring_any() -> void:
	if Company.is_learning():
		return      # pierwsze zlecenie kariery: spokój, prowadzi przewodnik
	var s: JobSession = _session()
	if _count >= MOST or s.time_left < LAST_MINUTES or s.delivered_count >= s.total_count or s.notice() != "":
		return
	var pool: Array = CallCatalog.KINDS.keys()
	pool.shuffle()
	pool.sort_custom(func(a: String, b: String) -> bool: return _recent.find(a) < _recent.find(b))  # -1 = dawno nie było
	for id: String in pool:
		if server_ring(id):
			return


## Dzwoni telefon rodzaju `id`, o ile da się to teraz zrobić.
func server_ring(id: String) -> bool:
	if state != State.IDLE:
		return false
	var data: Dictionary = _prepare(id)
	if data.is_empty():
		return false
	_count += 1
	_recent.erase(id)
	_recent.append(id)
	if _recent.size() > 5:
		_recent.pop_front()
	_send(&"_rpc_ring", [data])
	return true


## Dane telefonu albo {} - gdy w tej chwili nie ma to sensu.
func _prepare(id: String) -> Dictionary:
	var s: JobSession = _session()
	var kind: Dictionary = CallCatalog.KINDS[id]
	var goal: int = kind["goal"]
	var time: float = kind["time"]
	var item: Grabbable = null
	var van: Van = _van()
	match id:
		"pilne":
			var waiting: Array[Grabbable] = _waiting()
			if waiting.size() < 2 or s.is_scrap():
				return {}
			item = waiting[_rng.randi_range(0, waiting.size() - 1)]
			time += _drive_time(item.global_position, _home_of(item))
			if not item.is_in_cargo():
				time += 45.0
		"paczka", "klakson", "podwozka":
			if van == null or _spot_near(_crew_middle(), 30.0, 110.0) == Vector3.INF:
				return {}
		"taniec":
			for p: Player in Net.players.values():
				if p.is_down() or p.vehicle != null:
					return {}
		"numery":
			if _waiting().size() < 2 or s.stunts() == null:
				return {}
		"zaklad":
			var near: int = 0
			for it: Grabbable in _waiting():
				if van != null and not it.is_in_cargo() and it.global_position.distance_to(van.global_position) < 45.0:
					near += 1
			if near < 2:
				return {}
			goal = mini(near, goal)
			time *= goal
		"gladko":
			if van == null or not _loaded() or _session()._house == null:
				return {}
			var way: float = van.global_position.distance_to(_session()._house.global_position)
			if way < 110.0:
				return {}   # zaraz i tak staną
			goal = roundi(clampf(way * 0.9, 120.0, 350.0) / 10.0) * 10
	var offer: Array = CallCatalog.OFFERS[id][_rng.randi_range(0, (CallCatalog.OFFERS[id] as Array).size() - 1)]
	var rival: String = String(RivalCatalog.RIVALS[_rng.randi_range(0, RivalCatalog.RIVALS.size() - 1)]["name"])
	var fill: Dictionary = {"item": item.item_name if item != null else "", "n": goal, "m": goal, "rival": rival}
	var who: String = offer[0]
	var nick: String = String(CallCatalog.PEOPLE[who]["name"]).format(fill)
	if who == "klient" and s.client() != null:
		nick = String(s.client().client.get("name", nick))
	fill["who"] = nick
	var full: int = JobCatalog.perfect_pay(s.job)
	return {
		"id": id, "who": who, "name": nick, "offer": String(offer[1]).format(fill), "win": offer[2], "lose": offer[3],
		"task": String(kind["task"]).format(fill), "goal": goal, "time": time,
		"reward": maxi(roundi(full * float(kind["part"]) / 10.0) * 10, MIN_PAY),
		"fine": roundi(full * float(kind.get("fine", 0.0)) / 10.0) * 10,
		"node": String(item.name) if item != null else "",
	}


# --- Odbieranie ---------------------------------------------------------------------------------

func request_answer() -> void:
	if state != State.RINGING:
		return
	if multiplayer.is_server():
		_server_answer(multiplayer.get_unique_id())
	else:
		_rpc_answer.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_answer() -> void:
	if multiplayer.is_server():
		_server_answer(multiplayer.get_remote_sender_id())


func _server_answer(peer: int) -> void:
	if state != State.RINGING:
		return
	_by = peer
	_sum = 0.0
	_before.clear()
	_drop = Vector3.INF
	var at := Vector3.INF
	var time: float = call_data["time"]
	match String(call_data["id"]):
		"klakson":
			at = _spot_near(_crew_middle(), 45.0, 130.0, true)
			time += _drive_time(_van().global_position, at)
		"podwozka":
			at = _curb_near(_van().global_position, 25.0, 110.0)
			_drop = _curb_near(at, 90.0, 230.0)
			if at == Vector3.INF or _drop == Vector3.INF:
				at = _spot_near(_crew_middle(), 25.0, 110.0, true)
				_drop = _spot_near(at, 60.0, 200.0, true)
			time += _drive_time(_van().global_position, at) + _drive_time(at, _drop)
			_aboard = false
			_bumps = 0
			passenger = _granny_id(int(CallCatalog.PEOPLE[call_data["who"]]["looks"]))
			_stand(at)
		"paczka":
			at = _spot_near(_crew_middle(), 12.0, 60.0, true)
			_drop = _spot_near(at, 55.0, 150.0, true)
			time += _drive_time(_crew_middle(), at) + _drive_time(at, _drop)
			_parcels += 1
			_send(&"_rpc_parcel", ["Paczka%d" % _parcels, BoxCatalog.SHELF[_rng.randi_range(0, BoxCatalog.SHELF.size() - 1)], at])
		"zaklad":
			for it: Grabbable in _session().live_items():
				if it.is_in_cargo():
					_before[it.name] = true
	_send(&"_rpc_start", [peer, time, at])


# --- Liczenie (host) ----------------------------------------------------------------------------

func _track(delta: float) -> void:
	match String(call_data["id"]):
		"gladko":
			var van: Van = _van()
			if van != null and van.driver_id() != 0 and _loaded():
				_sum += Vector2(van.linear_velocity.x, van.linear_velocity.z).length() * delta
		"taniec":
			var all: bool = not Net.players.is_empty()
			for p: Player in Net.players.values():
				all = all and p.emotes != null and p.emotes.current == "dance"
			if all:
				_sum += delta
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = WORK_TIME
	var now: int = have
	var at: Vector3 = spot
	match String(call_data["id"]):
		"gladko", "taniec":
			now = floori(_sum)
		"pilne":
			var item: Grabbable = _item(call_data["node"])
			if item == null:
				_finish(false)
				return
			at = _home_of(item) if item.holder_count > 0 or item.is_in_cargo() else item.global_position + Vector3.UP * 0.6
			now = 1 if _session().is_delivered(item) else 0
		"paczka":
			if not is_instance_valid(parcel):
				_finish(false)
				return
			var moving: bool = parcel.holder_count > 0 or parcel.is_in_cargo()
			at = _drop if moving or parcel.global_position.distance_to(_drop) < 25.0 else parcel.global_position
			var flat := Vector2(parcel.global_position.x - _drop.x, parcel.global_position.z - _drop.z)
			now = 1 if not moving and flat.length() < SPOT_RADIUS and parcel.linear_velocity.length() < 0.5 else 0
		"podwozka":
			var bus: Van = _van()
			var there: Vector3 = _drop if _aboard else spot
			if bus != null and bus.linear_velocity.length() < 1.0 and Vector2(bus.global_position.x - there.x, bus.global_position.z - there.z).length() < RIDE_RADIUS:
				if _aboard:
					_stand(_drop)
					now = 1
				else:
					_aboard = true
					PedestrianManager.instance.despawn(passenger)
					at = _drop
					_send(&"_rpc_say", ["Follow that car! No, not that one! THAT one!" if _nosy() else "Step on it, boys! Just be careful. Or don't."])
		"zaklad":
			now = 0
			for it: Grabbable in _session().live_items():
				if it.is_in_cargo() and it.holder_count == 0 and not _before.has(it.name):
					now += 1
	if now != have or (at - spot).length() > 0.3:
		_send(&"_rpc_progress", [mini(now, int(call_data["goal"])), left, at])
	if now >= int(call_data["goal"]):
		_finish(true)
	elif left <= 0.0:
		_finish(false)


## Pani Halinka stoi przy krawężniku i czeka (albo już wysiadła).
func _stand(at: Vector3) -> void:
	var m: PedestrianManager = PedestrianManager.instance
	if m == null:
		return
	var id: int = passenger
	var to: Vector3 = _van().global_position - at
	m.spawn_special(id, at, atan2(to.x, to.z))


## Miejsce na chodniku tuż przy prostej, płaskiej ulicy - tam da się zatrzymać bus.
func _curb_near(from: Vector3, near: float, far: float) -> Vector3:
	var gen := _session().get_parent() as WorldGenerator
	if gen == null:
		return Vector3.INF
	for attempt in 40:
		var p: Vector3 = _spot_near(from, near, far)
		if p == Vector3.INF:
			return p
		var m: Vector2i = gen._module_at(p)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
			if gen._road_mask.has(m + d) and gen.terrain.is_flat(m + d) and not gen.curves.at.has(m + d):
				return p
	return Vector3.INF


func _finish(win: bool) -> void:
	if state != State.ACTIVE:
		return
	if call_data["id"] == "podwozka" and PedestrianManager.instance != null:
		var id: int = passenger
		get_tree().create_timer(12.0 if win else 1.0).timeout.connect(func() -> void:
			if is_instance_valid(PedestrianManager.instance):
				PedestrianManager.instance.despawn(id))
	if win:
		AwardTracker.server_add(_by, "calls")
		if call_data["who"] == "klient" and _session().client() != null:
			_session().client().gear_mood(8.0, "")
	_send(&"_rpc_end", ["win" if win else "lose", call_data["win"] if win else call_data["lose"],
			int(call_data["reward"]) if win else -int(call_data["fine"])])


func _on_stunt(e: Dictionary) -> void:
	if multiplayer.is_server() and _doing("numery") and not e["id"] in ["packed", "placed"]:
		_send(&"_rpc_progress", [mini(have + 1, int(call_data["goal"])), left, spot])


## Klakson busa (VanStyle -> grupa "horn_watch").
func on_horn(van: Node3D) -> void:
	if not multiplayer.is_server() or not _doing("klakson") or spot == Vector3.INF:
		return
	var now: int = Time.get_ticks_msec()
	if van.global_position.distance_to(spot) > HORN_RADIUS or now - _horn_ms < 450:
		return
	_horn_ms = now
	_send(&"_rpc_progress", [mini(have + 1, int(call_data["goal"])), left, spot])
	_send(&"_rpc_shout", [["WHAT'S GOING ON?!", "QUIET OUT THERE!", "POLICE!!!"][clampi(have - 1, 0, 2)]])


## Bus w coś uderzył (Van -> grupa "crash_watch").
func on_van_crash(strength: float) -> void:
	if multiplayer.is_server() and _doing("podwozka") and _aboard and strength > CRASH:
		_bumps += 1
		if _bumps >= PATIENCE:
			_finish(false)
			return
		_send(&"_rpc_say", [(["I saw that! And I was sitting in it!", "My eggs! My cabbage! My EVIDENCE!", "That was a stop sign! I wrote to them to put it there!"] if _nosy()
				else ["Sweet Jesus!", "My hip! I mean my purse! Both!", "Harold was gentler, and he drove a tank!"])[_bumps % 3]])
	if multiplayer.is_server() and _doing("gladko") and strength >= CRASH and _sum > 1.0:
		_finish(false)


func _doing(id: String) -> bool:
	return state == State.ACTIVE and call_data["id"] == id


# --- Świat --------------------------------------------------------------------------------------

func _van() -> Van:
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		if node is Van and (node as Van).is_company_van():
			return node as Van
	return null


func _item(node: String) -> Grabbable:
	for it: Grabbable in _session().live_items():
		if it.name == node:
			return it
	return null


## Rzeczy, które jeszcze trzeba dowieźć.
func _waiting() -> Array[Grabbable]:
	return _session().live_items().filter(func(it: Grabbable) -> bool: return not _session().is_delivered(it))


func _loaded() -> bool:
	return _session().live_items().any(func(it: Grabbable) -> bool: return it.is_in_cargo())


func _home_of(item: Grabbable) -> Vector3:
	var zone: Area3D = _session()._zone_of(item)
	return zone.global_position if zone != null else item.global_position


func _drive_time(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() * 1.4 / DRIVE_PACE   # ulicami jest dalej niż w linii prostej


func _crew_middle() -> Vector3:
	var sum := Vector3.ZERO
	for p: Player in Net.players.values():
		sum += p.global_position
	return sum / maxf(Net.players.size(), 1.0)


## Miejsce na chodniku w takiej odległości od `from`; INF = nie ma. `any` = gdy nie ma, to najbliższe dalej niż `near`
## (telefon już odebrany, a ekipa stoi na uboczu).
func _spot_near(from: Vector3, near: float, far: float, any: bool = false) -> Vector3:
	var m: PedestrianManager = PedestrianManager.instance
	if m == null:
		return Vector3.INF
	var good: Array[Vector3] = []
	var next := Vector3.INF
	var next_d: float = INF
	for i in m.graph.pos.size():
		var p: Vector3 = m.graph.pos[i]
		var d: float = Vector2(p.x - from.x, p.z - from.z).length()
		if d <= near or d >= far and d >= next_d or m.graph.curb.has(i) or (m.graph.adj[i] as Array).is_empty():
			continue
		if d < far:
			good.append(p)
		else:
			next = p
			next_d = d
	if good.is_empty():
		return next if any else Vector3.INF
	return good[_rng.randi_range(0, good.size() - 1)]


# --- Sieć ---------------------------------------------------------------------------------------

func _send(method: StringName, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)      # tylko do tych, którzy mają już to miasto


@rpc("authority", "call_local", "reliable")
func _rpc_ring(data: Dictionary) -> void:
	call_data = data
	state = State.RINGING
	left = RING_TIME
	have = 0
	spot = Vector3.INF
	ringing.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_start(peer: int, time: float, at: Vector3) -> void:
	call_data["by"] = peer
	call_data["time"] = time
	state = State.ACTIVE
	left = time
	spot = at
	started.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_progress(now: int, time: float, at: Vector3) -> void:
	have = now
	left = time
	spot = at
	progressed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_end(result: String, text: String, pay: int) -> void:
	if pay > 0:
		earned += pay
		won += 1
	else:
		fines -= pay
	state = State.IDLE
	spot = Vector3.INF
	_wait = _rng.randf_range(BREAK.x, BREAK.y)
	if is_instance_valid(parcel):
		if result == "win":
			GearFx.puff(get_tree(), parcel.global_position, Color("ffd9ec"), 14, 2.0, 0.3)
		parcel.queue_free()
	parcel = null
	ended.emit(result, text, pay)


## Dzwoni moherowa (obie babcie wożą się tak samo, ale każda gada po swojemu).
func _nosy() -> bool:
	return call_data["who"] == "jadwiga"


## Numer pieszego, który wypada na tę babcię (rodzaj postaci zależy od numeru).
static func _granny_id(variant: int) -> int:
	var id: int = 910000
	while Pedestrian.variant_for(id) != variant:
		id += 1
	return id


@rpc("authority", "call_local", "reliable")
func _rpc_say(text: String) -> void:
	get_tree().call_group("hud", "show_alert", "%s: %s" % [Lang.t(String(call_data.get("name", "Miss Doris"))), Lang.t(text)], "CartoonYellow")


@rpc("authority", "call_local", "reliable")
func _rpc_shout(text: String) -> void:
	GearFx.word(get_tree(), text, spot + Vector3.UP * 4.2, Color("ffe066"))


## Paczka stoi na chodniku u wszystkich pod tą samą nazwą (synchronizacja przedmiotów).
@rpc("authority", "call_local", "reliable")
func _rpc_parcel(node: String, box: String, at: Vector3) -> void:
	var it := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	it.name = node
	it.model = BoxCatalog.scene(box)
	it.model_scale = 1.0
	it.item_name = "Mystery Package"
	it.mass = 9.0
	it.value = 1.0
	it.scrap = true        # obić można, ale nikt za to nie policzy
	it.required = true     # pulsuje, dopóki ktoś jej nie złapie
	add_child(it)
	it.global_position = at + Vector3.UP * 0.5
	it.net_position = it.global_position
	it.net_rotation = Quaternion.IDENTITY
	parcel = it
	if multiplayer.is_server():
		for peer: int in WorldGenerator.of(self).crew():
			it.net_sync.set_visibility_for(peer, true)


func stats() -> Dictionary:
	return {"earned": earned, "won": won, "fines": fines}
