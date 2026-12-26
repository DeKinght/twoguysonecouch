class_name PoliceWatch
extends Node
## Zlecenie z trefnym towarem (JobHouse.contraband): radiowozy z ruchu ulicznego przyglądają się busowi,
## w którym coś takiego jedzie. Im bliżej i im szybciej jedziecie, tym prędzej nabiorą podejrzeń, a pełny
## pasek to kontrola i mandat potrącony z wypłaty. Pomaga skręcić za róg albo stanąć i udawać zaparkowany bus.
##
## Węzeł "Police" pod JobSession ("World/Job/Police" - ta sama ścieżka u wszystkich). Liczy host.

const SIGHT := 28.0            ## tak daleko widać z radiowozu [m]
const FILL := 0.24             ## przyrost podejrzeń na sekundę tuż przy radiowozie
const DRAIN := 0.10            ## ubytek na sekundę, gdy nikt nie patrzy
const FAST := 13.0             ## szybciej [m/s] = podejrzenia rosną dwa razy szybciej
const PARKED_SPEED := 0.6      ## wolniej = "ten bus tu zawsze stał"
const FINE_PART := 0.08        ## mandat: część pełnej wypłaty
const MAX_FINES := 4
const COOLDOWN := 35.0         ## po kontroli tyle spokoju [s]
const PATROLS := 3             ## tyle radiowozów krąży w okolicy
const TICK := 0.2
const SIREN: AudioStream = preload("res://assets/audio/items/kogut.wav")

const TICKETS: Array[String] = [
	"KONTROLA! Co cieknie? Nic nie cieknie. Mandat %d zł",
	"KONTROLA! Ta skrzynia szczeka. Mandat %d zł",
	"KONTROLA! Tyka, bo to zegarek. Mandat %d zł",
	"KONTROLA! Trzeci raz dziś, panowie. Mandat %d zł",
]

var suspicion: float = 0.0     ## 0..1
var watched: bool = false      ## radiowóz właśnie widzi bus
var fines: int = 0             ## ile kontroli
var fined: int = 0             ## suma mandatów [zł]

var _tick: float = 0.0
var _calm: float = 0.0
var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.stream = SIREN
	_player.volume_db = -8.0
	add_child(_player)


## Zlecenie albo włamanie - wspólne: live_items(), note().
func _session() -> Node:
	return get_parent()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_calm = maxf(_calm - delta, 0.0)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	var traffic: TrafficManager = _traffic()
	if traffic != null:
		traffic.patrols = PATROLS
	var stare: float = _stare(traffic) if _calm <= 0.0 and fines < MAX_FINES else 0.0
	watched = stare > 0.0
	suspicion = clampf(suspicion + (stare * FILL if watched else -DRAIN) * TICK, 0.0, 1.0)
	if suspicion >= 1.0:
		_ticket()
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_state.rpc(suspicion, watched)


func _traffic() -> TrafficManager:
	var world: Node = _session().get_parent()
	return world.get_node_or_null("Traffic") as TrafficManager if world != null else null


## Jak mocno policja się przygląda: 0 = nie widzi, 1 = stoi obok, 2 = a do tego pędzicie.
func _stare(traffic: TrafficManager) -> float:
	if traffic == null:
		return 0.0
	var most: float = 0.0
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van == null or not _carries_goods(van):
			continue
		var speed: float = van.linear_velocity.length()
		if speed < PARKED_SPEED:
			continue
		for car: TrafficCar in traffic.cars.values():
			if car.parked or not NpcCars.is_police(car.model_scene):
				continue
			var far: float = car.global_position.distance_to(van.global_position)
			if far > SIGHT or not sees(car, van):
				continue
			var s: float = lerpf(1.0, 0.35, far / SIGHT) * (2.0 if speed > FAST else 1.0)
			most = maxf(most, s)
	return most


func _carries_goods(van: Van) -> bool:
	for item: Grabbable in _session().call("live_items"):
		if van.is_in_cargo(item.global_position):
			return true
	return false


## Budynki zasłaniają, auta i przedmioty nie.
static func sees(car: TrafficCar, van: Van) -> bool:
	var query := PhysicsRayQueryParameters3D.create(car.global_position + Vector3.UP * 1.3, van.global_position + Vector3.UP * 1.3, 1)
	var skip: Array[RID] = [car.get_rid(), van.get_rid()]
	for i in 6:
		query.exclude = skip
		var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return true
		if not hit["collider"] is RigidBody3D and not hit["collider"] is CharacterBody3D:
			return false
		skip.append(hit["rid"])
	return true


func _ticket() -> void:
	var fine: int = int(round((_session() as HeistSession).fine_base() if _session() is HeistSession else JobCatalog.perfect_pay((_session() as JobSession).job)) * FINE_PART / 10.0) * 10
	suspicion = 0.0
	watched = false
	_calm = COOLDOWN
	var gear: GearWorld = GearWorld.of(get_tree())
	if gear != null and gear.server_consume_any("paczki") != null:
		gear.tell("alert", [0, "Policja: pączki? No dobrze, tym razem pouczenie.", "CartoonGreen"])
		return
	_session().call("note", "police_fines")
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_ticket(fines + 1, fined + fine, fine)
	else:
		_rpc_ticket.rpc(fines + 1, fined + fine, fine)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_state(level: float, seen: bool) -> void:
	suspicion = level
	watched = seen


@rpc("authority", "call_local", "reliable")
func _rpc_ticket(count: int, sum: int, fine: int) -> void:
	fines = count
	fined = sum
	suspicion = 0.0
	watched = false
	_player.play()
	get_tree().call_group("hud", "show_alert", TICKETS[(count - 1) % TICKETS.size()] % fine, "CartoonRed")


## Pasek do HUD-a ("Policja patrzy ■■□□□"), pusty napis = spokój.
func notice() -> String:
	if suspicion < 0.05:
		return ""
	var n: int = clampi(ceili(suspicion * 6.0), 1, 6)
	return "%s  %s%s" % ["Policja patrzy! Zwolnij albo stań" if watched else "Policja traci was z oczu", "■".repeat(n), "□".repeat(6 - n)]
