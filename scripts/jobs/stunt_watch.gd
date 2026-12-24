class_name StuntWatch
extends Node
## Numery: natychmiastowe premie za popisy w trakcie zlecenia. Węzeł "World/Job/Stunts" (ta sama ścieżka
## u wszystkich). Host wykrywa i liczy, każdy gracz dostaje gotowe zdarzenie (sygnał stunt -> HUD).
##
## Kolejne numery w ciągu COMBO_TIME podbijają mnożnik (x1 ... x3), szkoda od BREAK_LOSS zł go kasuje.
## Do tego trzy "zakłady szefa" (DareCatalog). Obie premie wchodzą do rozliczenia (JobCatalog.compute_result).

signal stunt(event: Dictionary)          ## {id, peer, text, pay, mult}
signal combo_broken(mult: float)
signal dare_done(id: String)

const COMBO_TIME: float = 25.0
const COMBO_STEP: float = 0.5
const COMBO_MAX: float = 3.0
const BREAK_LOSS: int = 25               ## taka szkoda naraz przerywa combo [zł]...
const BREAK_PART: float = 0.01           ## ...albo taka część pełnej zapłaty, jeśli to więcej (drogie zlecenia)
const STYLE_CAP: float = 0.25            ## numery dają najwyżej tyle pełnej zapłaty
const UNIT_PART: float = 0.005           ## jeden punkt = tyle pełnej zapłaty (min. UNIT_MIN zł)
const UNIT_MIN: float = 5.0
const PER_ITEM: int = 2                  ## ten sam numer z tą samą rzeczą liczy się najwyżej tyle razy
const VAN_MAX: int = 6                   ## a z busem tyle razy na zlecenie

const THROW_FROM: float = 4.0            ## rzut od tylu metrów to numer
const FAR: float = 7.0
const BASKET_FROM: float = 2.0
const DROP_FROM: float = 2.2
const PASS_FROM: float = 1.8
const DRIFT_TIME: float = 0.9
const DRIFT_SLIP: float = 0.2             ## sinus kąta między kierunkiem jazdy a przodem busa
const DRIFT_SPEED: float = 6.0
const AIR_TIME: float = 0.55

## id -> [napis, punkty]
const TRICKS: Dictionary = {
	"packed": ["SPAKOWANE!", 1.0],
	"placed": ["PASUJE!", 2.0],
	"throw": ["RZUT %.0f M!", 2.0],
	"basket": ["KOSZ!", 3.0],
	"drop": ["WINDA GRAWITACYJNA!", 4.0],
	"pass": ["PODANIE!", 3.0],
	"sniper": ["SNAJPER!", 8.0],
	"drift": ["DRIFT Z ŁADUNKIEM!", 3.0],
	"air": ["LOT CZARTEROWY!", 4.0],
}

## Replikowane zdarzeniami:
var combo: int = 0
var combo_left: float = 0.0
var total: int = 0                       ## suma premii za numery [zł], już z limitem
var stunts: int = 0
var best_mult: float = 1.0
var counts: Dictionary = {}              ## liczniki do zakładów
var dares: Array[String] = []
var done: Dictionary = {}                ## zaliczone zakłady

var _done_with: Dictionary = {}          ## "numer|rzecz" -> ile razy (host)
var _sniped: Dictionary = {}             ## rzecz -> kiedy wylądowała po rzucie (host)
var _tick: float = 0.0
var _drift_t: float = 0.0
var _air_t: float = 0.0


func setup(job: Dictionary, crew: int) -> void:
	dares = DareCatalog.pick(job, crew)


func _ready() -> void:
	add_to_group("stunts")
	Ledger.damage_recorded.connect(_on_damage)


static func of(tree: SceneTree) -> StuntWatch:
	return tree.get_first_node_in_group("stunts") as StuntWatch


func _session() -> JobSession:
	return get_parent() as JobSession


func mult() -> float:
	return mult_of(combo)


static func mult_of(n: int) -> float:
	return clampf(1.0 + (n - 1) * COMBO_STEP, 1.0, COMBO_MAX)


func _physics_process(delta: float) -> void:
	if combo > 0:
		combo_left -= delta
		if combo_left <= 0.0:
			combo = 0
	if not multiplayer.is_server():
		return
	_watch_van(delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_watch_items()


# --- Zdarzenia (host) ---------------------------------------------------------------------------

## Rzucona rzecz wylądowała. info: {by, crew, dist, drop, lost, cargo}.
func server_landed(item: Grabbable, info: Dictionary) -> void:
	if not multiplayer.is_server() or float(info["lost"]) > maxf(10.0, item.value * 0.05):
		return
	var by: int = info["by"]
	if info["crew"] >= 2:
		_count("duo")
	if info["dist"] >= FAR:
		_count("far")
	_sniped[item.name] = Time.get_ticks_msec()
	if info["cargo"] and info["dist"] >= BASKET_FROM:
		_trick("basket", by, item)
	elif info["drop"] >= DROP_FROM:
		_trick("drop", by, item)
	elif info["dist"] >= THROW_FROM:
		_trick("throw", by, item, info["dist"])


## Kumpel złapał rzecz w locie.
func server_caught(item: Grabbable, by: int, dist: float) -> void:
	if multiplayer.is_server() and dist >= PASS_FROM:
		_trick("pass", by, item)


func _watch_items() -> void:
	var session: JobSession = _session()
	var on_van: int = 0
	var items: Array[Grabbable] = session.live_items()
	for item: Grabbable in items:
		if not item.is_in_cargo():
			continue
		on_van += 1
		if item.holder_count == 0 and item.last_holder_id != 0 and not item.is_flying() and item.linear_velocity.length() < 1.0 and not _done_with.has("packed|" + item.name) \
				and not _done_with.has("basket|" + item.name):
			_trick("packed", item.last_holder_id, item, 0.0, 1)
	if session.total_count > 1 and on_van == session.total_count:
		if not counts.has("one_trip"):
			_count("one_trip")
	for guide: PlacementGuide in session._guides():
		var item: Grabbable = guide.placed_item if is_instance_valid(guide.placed_item) else null
		if item == null or item.last_holder_id == 0 or _done_with.has("placed|" + item.name):
			continue
		_done_with["placed|" + item.name] = 1
		if Time.get_ticks_msec() - int(_sniped.get(item.name, -99999)) < 3000:
			_trick("sniper", item.last_holder_id, item)
		else:
			_trick("placed", item.last_holder_id, item, 0.0, 99)


func _watch_van(delta: float) -> void:
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van == null or van is Forklift or van.driver_id() == 0:
			continue
		var flat := Vector3(van.linear_velocity.x, 0.0, van.linear_velocity.z)
		var side: float = absf(flat.dot(van.global_basis.x))
		_drift_t = _drift_t + delta if flat.length() > DRIFT_SPEED and side > flat.length() * DRIFT_SLIP and van.wheels_down() > 0 else 0.0
		var was: float = _air_t
		_air_t = _air_t + delta if van.wheels_down() == 0 and van.global_basis.y.y > 0.5 else 0.0
		if _drift_t >= DRIFT_TIME and _loaded():
			_drift_t = -2.5
			_trick("drift", van.driver_id(), null, 0.0, VAN_MAX)
		if was >= AIR_TIME and _air_t == 0.0 and van.global_basis.y.y > 0.5 and _loaded():
			_trick("air", van.driver_id(), null, 0.0, VAN_MAX)
		return


func _loaded() -> bool:
	for item: Grabbable in _session().live_items():
		if item.is_in_cargo():
			return true
	return false


func _trick(id: String, peer: int, item: Grabbable, number: float = 0.0, most: int = PER_ITEM) -> void:
	var key: String = "%s|%s" % [id, item.name if item != null else &"bus"]
	var n: int = int(_done_with.get(key, 0))
	if n >= most:
		return
	_done_with[key] = n + 1
	var next: int = combo + 1
	var perfect: float = JobCatalog.perfect_pay(_session().job)
	var unit: float = maxf(perfect * UNIT_PART, UNIT_MIN)
	var pay: int = roundi(unit * float(TRICKS[id][1]) * mult_of(next) / 5.0) * 5
	pay = mini(pay, maxi(roundi(perfect * STYLE_CAP) - total, 0))
	var text: String = TRICKS[id][0]
	if "%" in text:
		text = text % number
	AwardTracker.server_add(peer, "stunts")
	_count(id, false)
	if mult_of(next) >= COMBO_MAX:
		counts["combo_max"] = 1
	_send(&"_rpc_stunt", [id, peer, text, pay, next, total + pay])
	_check_dares()


func _count(stat: String, check: bool = true) -> void:
	counts[stat] = int(counts.get(stat, 0)) + 1
	if check:
		_check_dares()


func _check_dares() -> void:
	for id: String in dares:
		var d: Dictionary = DareCatalog.info(id)
		if d.has("stat") and not done.has(id) and int(counts.get(d["stat"], 0)) >= int(d["goal"]):
			_send(&"_rpc_dare", [id])
	_send(&"_rpc_counts", [counts])


func _on_damage(peer: int, _item: String, loss: int) -> void:
	if not peer in [Ledger.THIEF, Ledger.RIVAL] and loss >= break_loss() and combo > 0:      # Ledger rozsyła szkodę wszystkim - każdy kasuje u siebie
		var old: float = mult()
		combo = 0
		combo_left = 0.0
		combo_broken.emit(old)


## Od jakiej szkody naraz pada combo w tym zleceniu.
func break_loss() -> int:
	return maxi(BREAK_LOSS, roundi(JobCatalog.perfect_pay(_session().job) * BREAK_PART))


func _send(method: StringName, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv(&"rpc", [method] + args)


@rpc("authority", "call_local", "reliable")
func _rpc_stunt(id: String, peer: int, text: String, pay: int, new_combo: int, new_total: int) -> void:
	combo = new_combo
	combo_left = COMBO_TIME
	total = new_total
	stunts += 1
	best_mult = maxf(best_mult, mult())
	stunt.emit({"id": id, "peer": peer, "text": text, "pay": pay, "mult": mult()})


@rpc("authority", "call_local", "reliable")
func _rpc_dare(id: String) -> void:
	done[id] = true
	dare_done.emit(id)


@rpc("authority", "call_local", "reliable")
func _rpc_counts(new_counts: Dictionary) -> void:
	counts = new_counts


# --- Rozliczenie ---------------------------------------------------------------------------------

## Czy zakład jest (na teraz) zaliczony.
func is_done(id: String) -> bool:
	var d: Dictionary = DareCatalog.info(id)
	if not d.has("check"):
		return done.has(id)
	var s: JobSession = _session()
	if s.total_count == 0 or s.delivered_count < s.total_count:
		return false
	match String(d["check"]):
		"tidy":
			return s.placed_count >= s.total_count
		"gentle":
			return Ledger.total_lost() < JobCatalog.cargo_value(s.job) * 0.05
		"fast":
			return s.time_left >= JobCatalog.time_limit(s.job) * 0.5
	return false


## Postęp do pokazania na liście ("2/3") albo pusty napis.
func progress(id: String) -> String:
	var d: Dictionary = DareCatalog.info(id)
	return "%d/%d" % [mini(int(counts.get(d["stat"], 0)), int(d["goal"])), d["goal"]] if int(d.get("goal", 1)) > 1 else ""


func stats() -> Dictionary:
	var won: int = 0
	for id: String in dares:
		won += 1 if is_done(id) else 0
	return {"style": total, "stunts": stunts, "best": best_mult, "dares": won, "of": dares.size()}
