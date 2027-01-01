class_name DriveStyle
extends Node
## Seria za styl jazdy w trakcie zlecenia. Węzeł "World/Job/Drive" (ta sama ścieżka u wszystkich).
## Host wykrywa muśnięcia aut, drift, loty, skróty i trafienia pasażera (VanCrew). Każdy numer dokłada
## punkty i podbija mnożnik; po HOLD sekundach spokoju seria zamienia się w pieniądze, a dzwon kasuje ją całą.
## Przy okazji zbiera liczby na planszę na mecie (record).

signal scored(event: Dictionary)          ## {id, text, points}
signal banked(points: int, pay: int)
signal broken(points: int)

const HOLD: float = 4.5
const STEP: float = 0.25
const MULT_MAX: float = 5.0
const CRASH: float = 3.2                  ## [m/s] nagłej zmiany prędkości kasuje serię
const CAP: float = 0.2                    ## jazda daje najwyżej tyle pełnej zapłaty
const PAY_PART: float = 0.000025          ## punkt = tyle pełnej zapłaty (min. PAY_MIN zł)
const PAY_MIN: float = 0.03
const LOADED: float = 1.5                 ## z ładunkiem na pace
const NEAR_GAP: float = 0.95              ## [m] luzu między blachami
const NEAR_SPEED: float = 9.0
const VAN_HALF := Vector2(1.25, 2.75)     ## pół szerokości i pół długości busa
const DRIFT_FROM: float = 0.6
const AIR_FROM: float = 0.4

## Co się liczy do rekordów firmy (Company.extras["ride"]) i od jakiej wartości.
const RECORDS: Dictionary = {"drift": 1.0, "air": 0.5, "near": 2, "chain": 500, "top": 50.0, "mail": 2, "shortcuts": 1, "pace": 15.0}

## id -> [napis, punkty]
const MOVES: Dictionary = {
	"near": ["BY AN INCH!", 100],
	"oncoming": ["HEAD-ON MISS!", 180],
	"drift": ["DRIFT %.1f S", 130],
	"air": ["AIRTIME %.1f S", 300],
	"schody": ["STAIRS ARE FASTER!", 350],
	"budowa": ["THROUGH THE CONSTRUCTION SITE!", 300],
	"roboty": ["ROAD'S OPEN!", 250],
	"river": ["ACROSS THE RIVER!", 900],
	"park": ["SHORTCUT THROUGH THE PARK!", 200],
	"zaulek": ["BACK ALLEY!", 200],
	"mailbox": ["STRAIGHT IN THE MAILBOX!", 220],
	"ped_hit": ["FLYER TO THE FACE!", 120],
	"car_hit": ["WINDSHIELD ADVERTISING!", 140],
	"snatch": ["CAUGHT MID-RUN!", 180],
	"dodge": ["CLOSE CALL!", 150],
	"rival": ["COMPETITION ELIMINATED!", 500],
}

var points: int = 0
var hits: int = 0
var left: float = 0.0
var earned: int = 0
var last: Dictionary = {}
## Liczby na planszę: drift [s], air [s], near, shortcuts, mail, chain (najlepsza seria), top [km/h], way [m], crashes, time [s].
var record: Dictionary = {"drift": 0.0, "air": 0.0, "near": 0, "shortcuts": 0, "mail": 0, "rivals": 0, "chain": 0, "top": 0.0, "way": 0.0, "crashes": 0, "time": 0.0}

var _drift: float = 0.0
var _drift_gap: float = 0.0
var _air: float = 0.0
var _passing: Dictionary = {}             ## id auta -> [najmniejszy luz, prędkość względna, z naprzeciwka]
var _done: Dictionary = {}                ## id auta -> do kiedy się nie liczy
var _way: Dictionary = {}                 ## przejście, którym teraz jedzie: {n, from}
var _way_done: Dictionary = {}
var _shore: int = 9                        ## brzeg, z którego bus jedzie (CityRiver.side)
var _calm: float = 9.0                    ## [s] od ostatniego dzwona
var _t: float = 0.0
var _sync: float = 0.0


static func of(tree: SceneTree) -> DriveStyle:
	return tree.get_first_node_in_group("drive_style") as DriveStyle


func _ready() -> void:
	add_to_group("drive_style")
	add_to_group("crash_watch")


func mult() -> float:
	return clampf(1.0 + (hits - 1) * STEP, 1.0, MULT_MAX)


func _physics_process(delta: float) -> void:
	_t += delta
	var busy: bool = _drift > 0.2 or _air > 0.15
	if hits > 0 and not busy:
		left = maxf(left - delta, 0.0)
	if not multiplayer.is_server():
		return
	_calm += delta
	if hits > 0 and left <= 0.0:
		_bank()
	var van: Van = driven_van()
	if van == null:
		_drift = 0.0
		_air = 0.0
		return
	record["time"] += delta
	record["way"] += van.linear_velocity.length() * delta
	record["top"] = maxf(record["top"], van.linear_velocity.length() * 3.6)
	_watch_body(van, delta)
	_watch_cars(van)
	_watch_way(van)
	_watch_river(van)
	_sync -= delta
	if _sync <= 0.0:
		_sync = 2.0
		_send(&"_rpc_record", [record])


## Bus z kierowcą (nie wózek widłowy) albo null.
func driven_van() -> Van:
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van != null and van.is_company_van() and van.driver_id() != 0:
			return van
	return null


func _watch_body(van: Van, delta: float) -> void:
	var flat := Vector3(van.linear_velocity.x, 0.0, van.linear_velocity.z)
	var up: bool = van.global_basis.y.y > 0.5
	var sideways: bool = up and flat.length() > StuntWatch.DRIFT_SPEED and van.wheels_down() > 0 \
			and absf(flat.dot(van.global_basis.x)) > flat.length() * StuntWatch.DRIFT_SLIP
	if sideways:
		_drift += delta
		_drift_gap = 0.0
	else:
		_drift_gap += delta
		if _drift_gap > 0.25:       # chwila prosto przy przerzucie nie kończy driftu
			if _drift >= DRIFT_FROM and _calm > 0.5:
				record["drift"] = maxf(record["drift"], _drift)
				add("drift", _drift, _drift)
			_drift = 0.0
	if up and van.wheels_down() == 0:
		_air += delta
	else:
		if _air >= AIR_FROM and up:
			record["air"] = maxf(record["air"], _air)
			add("air", _air, _air)
		_air = 0.0


## Mijane auta: liczy się najmniejszy luz między blachami, gdy obok siebie przejechały bez dotknięcia.
func _watch_cars(van: Van) -> void:
	var traffic: TrafficManager = _traffic()
	if traffic == null:
		return
	var inv: Transform3D = van.global_transform.affine_inverse()
	for id: int in traffic.cars:
		var car: TrafficCar = traffic.cars[id]
		if not is_instance_valid(car) or float(_done.get(id, 0.0)) > _t:
			continue
		var at: Vector3 = inv * car.global_position
		if absf(at.x) > 7.0 or absf(at.z) > 9.0 or absf(at.y) > 2.5:
			if _passing.has(id):
				_finish_pass(id)
			continue
		var f: Vector3 = inv.basis * car.forward()
		var reach: float = VAN_HALF.y + absf(f.z) * car.half_l + absf(f.x) * car.half_w
		if absf(at.z) > reach:
			if _passing.has(id):
				_finish_pass(id)
			continue
		var gap: float = absf(at.x) - VAN_HALF.x - absf(f.x) * car.half_l - absf(f.z) * car.half_w
		var rel: float = (van.linear_velocity - car.linear_velocity).length()
		var was: Array = _passing.get(id, [99.0, 0.0, false])
		_passing[id] = [minf(was[0], gap), maxf(was[1], rel), f.z < -0.6 and car.speed() > 3.0]


func _finish_pass(id: int) -> void:
	var p: Array = _passing[id]
	_passing.erase(id)
	if float(p[0]) > NEAR_GAP or float(p[1]) < NEAR_SPEED or _calm < 0.6:
		return
	_done[id] = _t + 8.0
	record["near"] += 1
	add("oncoming" if p[2] else "near", 1.0 + clampf((NEAR_GAP - float(p[0])) / NEAR_GAP, 0.0, 1.0) * 0.5)


## Skróty przez kwartał (CityPassages): wjechał jednym końcem, wyjechał drugim.
func _watch_way(van: Van) -> void:
	var gen := _world()
	if gen == null or gen.passages == null:
		return
	var p: Vector3 = van.global_position
	if _way.is_empty():
		for n in gen.passages.list.size():
			if float(_way_done.get(n, 0.0)) > _t:
				continue
			var w: Dictionary = gen.passages.list[n]
			for end: String in ["from", "to"]:
				if _flat(p, w[end]) < 5.0:
					_way = {"n": n, "out": "to" if end == "from" else "from", "until": _t + 14.0}
					return
		return
	var w: Dictionary = gen.passages.list[_way["n"]]
	if _flat(p, w[_way["out"]]) < 5.5:
		_way_done[_way["n"]] = _t + 60.0
		_way = {}
		record["shortcuts"] += 1
		add(w["kind"])
	elif _t > float(_way["until"]) or Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), _ground(w["from"]), _ground(w["to"])).distance_to(Vector3(p.x, 0, p.z)) > 7.0:
		_way = {}


## Skok przez rzekę: z brzegu na brzeg, nie wpadając po drodze do wody.
func _watch_river(van: Van) -> void:
	var river: CityRiver = CityRiver.current
	if river == null:
		return
	var side: int = river.side(van.global_position)
	if side == 0:
		if van.wheels_down() > 0 and van.global_position.y < CityRiver.WATER + 0.25:   # w wodzie; o skarpę można zahaczyć
			_shore = 9
		return
	if side != 9 and _shore != 9 and side != _shore:
		add("river")
		record["shortcuts"] += 1
	_shore = side


static func _ground(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Punkty (host) -------------------------------------------------------------------------------

## Dolicza numer `id`; `amount` mnoży punkty, `number` wchodzi do napisu.
func add(id: String, amount: float = 1.0, number: float = 0.0) -> void:
	if not multiplayer.is_server():
		return
	var text: String = MOVES[id][0]
	if "%" in text:
		text = text % number
	var got: int = roundi(float(MOVES[id][1]) * amount * (LOADED if _loaded() else 1.0) / 10.0) * 10
	if id == "mailbox":
		record["mail"] += 1
	elif id == "rival":
		record["rivals"] += 1
	_send(&"_rpc_score", [id, text, got, points + got, hits + 1])
	_send(&"_rpc_record", [record])


func _bank() -> void:
	var sum: int = roundi(points * mult())
	record["chain"] = maxi(record["chain"], sum)
	var perfect: float = JobCatalog.perfect_pay((get_parent() as JobSession).job)
	var pay: int = roundi(sum * maxf(perfect * PAY_PART, PAY_MIN) / 5.0) * 5
	pay = mini(pay, maxi(roundi(perfect * CAP) - earned, 0))
	_send(&"_rpc_record", [record])
	_send(&"_rpc_bank", [sum, pay, earned + pay])


## Grupa "crash_watch": dzwon busa (Van._send_impact, host).
func on_van_crash(strength: float) -> void:
	if not multiplayer.is_server() or strength < CRASH or _air > 0.1:
		return
	_calm = 0.0
	_drift = 0.0
	_passing.clear()
	record["crashes"] += 1
	if hits > 0:
		_send(&"_rpc_broken", [])


func _loaded() -> bool:
	return (get_parent() as JobSession).live_items().any(func(i: Grabbable) -> bool: return i.is_in_cargo())


func _world() -> WorldGenerator:
	return get_parent().get_parent() as WorldGenerator


func _traffic() -> TrafficManager:
	var gen := _world()
	return gen.get_node_or_null("Traffic") as TrafficManager if gen != null else null


func stats() -> Dictionary:
	var out: Dictionary = record.duplicate()
	out["earned"] = earned
	return out


# --- Sieć ----------------------------------------------------------------------------------------

func _send(method: StringName, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)      # tylko do tych, którzy mają już to miasto


@rpc("authority", "call_local", "reliable")
func _rpc_score(id: String, text: String, got: int, sum: int, count: int) -> void:
	points = sum
	hits = count
	left = HOLD
	last = {"id": id, "text": text, "points": got}
	scored.emit(last)


@rpc("authority", "call_local", "reliable")
func _rpc_bank(sum: int, pay: int, total: int) -> void:
	points = 0
	hits = 0
	left = 0.0
	earned = total
	banked.emit(sum, pay)


@rpc("authority", "call_local", "reliable")
func _rpc_broken() -> void:
	var lost: int = roundi(points * mult())
	points = 0
	hits = 0
	left = 0.0
	broken.emit(lost)


@rpc("authority", "call_local", "reliable")
func _rpc_record(r: Dictionary) -> void:
	record = r
