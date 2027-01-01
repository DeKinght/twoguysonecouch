class_name ButlerAct
extends Node
## Numery kamerdynera w nawiedzonym dworze (tylko host, dziecko JobClient). Kłania się na powitanie, wrzeszczy na widok ducha,
## po seansie dostaje prądu i od razu lepiej mu się pracuje, przy organach łapie się za głowę, a po obudzeniu prababci ma zwarcie.
## Czasem odpada mu dłoń i musi po nią iść. Gdy długo nikt go nie potrzebuje, zasypia na stojąco (i wtedy nie pilnuje swoich rzeczy).
##
## Duch, stolik do seansów i prababcia wołają grupę "butler" (Haunting). Widać to dzięki gestom klienta i JobClient._rpc_hand (Butler).

const SPOOK_NEAR: float = 6.5        ## z tylu metrów ducha już się boi
const ORGAN_NEAR: float = 16.0
const SPOOK_CHANCE: float = 0.75
const SHOVE_HAND: float = 0.45       ## szansa, że po popchnięciu odpadnie mu dłoń
const FALL_HAND: float = 0.6
const HAND_TIME: float = 16.0        ## po tylu sekundach szukania dłoń wraca sama
const AWAKE := Vector2(40.0, 75.0)   ## tyle wytrzyma bez drzemki [s]
const NAP := Vector2(16.0, 32.0)
const NAP_ROOM: float = 3.2          ## ktoś bliżej - nie wypada zasnąć
const WAKE_NEAR: float = 1.8
const FIRST_NAP: float = 1.0         ## ekipa zastaje go śpiącego: zasypia, zanim przyjedzie
const FIRST_NEAR: float = 3.2
const PEP: float = 45.0              ## tyle po prądzie ma dodatkową energię [s]
const REBOOT_MOOD: float = 55.0      ## po zwarciu nie pamięta, o co był zły
const PAUSE: Dictionary = {"spook": 32.0, "organ": 25.0, "seance": 30.0, "short": 110.0, "hand": 50.0, "ache": 30.0}

enum Hand { ON, LYING, PICKING }

var client: JobClient
var own_fall: bool = false           ## przewrócił się sam - to nie wina ekipy
var hand: Hand = Hand.ON
var asleep: bool = false
var done: Dictionary = {}            ## ile razy co zrobił (testy)

var _busy: float = 0.0               ## tyle jeszcze odgrywa numer
var _then: String = ""
var _wait: Dictionary = {}           ## numer -> za ile znów może
var _awake: float = 50.0
var _nap: float = 0.0
var _hand_at: Vector3
var _hand_yaw: float = 0.0
var _hand_t: float = 0.0


func _ready() -> void:
	add_to_group("butler")
	_awake = FIRST_NAP


func _ped() -> Pedestrian:
	var pd: Pedestrian = client.ped()
	return pd if pd != null and pd.is_standing() else null


func _free(pd: Pedestrian, what: String) -> bool:
	return pd != null and _busy <= 0.0 and hand == Hand.ON and not pd.is_carrying() and float(_wait.get(what, 0.0)) <= 0.0


func _start(what: String) -> void:
	_wait[what] = PAUSE.get(what, 0.0)
	done[what] = int(done.get(what, 0)) + 1
	wake(false)


## Gest na `seconds`, a potem `then`. Przy ścianie ręce weszłyby w mur, więc tylko łapie się za głowę.
func _play(pd: Pedestrian, gesture: String, seconds: float, then: String = "") -> void:
	client._stop(pd)
	client._talk_g = "headache" if gesture != "headache" and client._cramped(pd) else gesture
	client._talk_t = seconds
	client._set_gesture(client._gest_base)
	_busy = seconds
	_then = then


## Co THINK, zanim JobClient zajmie się czymkolwiek innym. true - ma teraz własne sprawy.
func think(pd: Pedestrian, players: Array[Player]) -> bool:
	for key: String in _wait:
		_wait[key] = maxf(0.0, float(_wait[key]) - JobClient.THINK)
	if _busy > 0.0:
		_busy -= JobClient.THINK
		if _busy <= 0.0:
			_finish(pd)
		return true
	if hand != Hand.ON:
		return _fetch(pd)
	return _doze(pd, players)


func _finish(pd: Pedestrian) -> void:
	var then: String = _then
	_then = ""
	match then:
		"fall":
			own_fall = true
			client._manager.knock(pd, pd.facing() * 0.9 + Vector3.UP * 0.1, 1.2, false)
		"drop":
			lose_hand(pd, 1.0)
		"screw":
			_give_back()
			client._talk_t = 2.3
			_busy = 2.3
			_then = "screwed"
		"screwed":
			client._say_event("hand_back", "normal", true)


# --- Numery --------------------------------------------------------------------------------------

## Powitanie: ukłon do pasa przed najbliższym graczem (gdy jest na to miejsce).
func bow(pl: Player) -> void:
	var pd: Pedestrian = _ped()
	if not _free(pd, "bow") or pl == null:
		return
	client._face(pd, pl.global_position)
	if client._flat(pd.global_position, pl.global_position) < 1.3 or client._cramped(pd) or not _room(pd, 0.9):
		return
	_start("bow")
	_play(pd, "bow", 3.7)


func _room(pd: Pedestrian, far: float) -> bool:
	var from: Vector3 = pd.global_position + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, from + pd.facing() * far, 1 | 4)
	return pd.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Duch trzasnął drzwiami albo zjawił się obok.
func spook(at: Vector3) -> void:
	var pd: Pedestrian = _ped()
	if client.where != 0 or not _free(pd, "spook") or pd.global_position.distance_to(at) > SPOOK_NEAR:
		return
	if randf() > SPOOK_CHANCE:
		wake()
		return
	_start("spook")
	client._say_event("spooked", "normal", true)
	client._face(pd, at)
	_play(pd, "scream", 2.5, "drop" if randf() < 0.3 else "")


## Seans: prąd postawił go na nogi raz, postawi i drugi.
func seance() -> void:
	var pd: Pedestrian = _ped()
	if client.where != 0 or not _free(pd, "seance"):
		return
	_start("seance")
	client._set_mood(client.mood + 8.0)
	client.hurry(PEP)
	client._say_event("seance", "happy", true)
	_play(pd, "shock", 3.4)


func organ() -> void:
	var pd: Pedestrian = _ped()
	var ghost: Node3D = client.houses[0]
	if client.where != 0 or not _free(pd, "organ") or pd.global_position.distance_to(ghost.global_position) > ORGAN_NEAR:
		return
	_start("organ")
	client._say_event("organ", "normal", true)
	_play(pd, "headache", 3.2)


## Zwarcie: trzęsie nim, pada na twarz i wstaje bez żalu do nikogo.
func short_out() -> void:
	var pd: Pedestrian = _ped()
	if pd != null and pd.is_carrying() and float(_wait.get("short", 0.0)) <= 0.0:
		client._help_drop(pd, false)
	if client.where < 0 or not _free(pd, "short"):
		return
	_start("short")
	client._say_event("short", "normal", true)
	_play(pd, "short", 3.25, "fall")


## Coś się stłukło.
func startle(big: bool) -> void:
	wake()
	var pd: Pedestrian = _ped()
	if big and _free(pd, "ache") and randf() < 0.5:
		_start("ache")
		_play(pd, "headache", 2.6)


## Popchnięty albo przewrócony.
func jolt(pd: Pedestrian) -> void:
	wake(false)
	var down: bool = pd.state == Pedestrian.DOWN
	if down:
		_busy = 0.0
		_then = ""
	if not own_fall and randf() < (FALL_HAND if down else SHOVE_HAND):
		lose_hand(pd, 0.0 if down else 1.0)


## Wstał po zwarciu. true - sam powiedział, co trzeba.
func got_up() -> bool:
	if not own_fall:
		return false
	own_fall = false
	client._set_mood(maxf(client.mood, REBOOT_MOOD))
	client._say_event("short_up", "normal", true)
	return true


# --- Drzemka -------------------------------------------------------------------------------------

func _doze(pd: Pedestrian, players: Array[Player]) -> bool:
	var near: float = client._closest(pd, players)[1] if not players.is_empty() else INF
	if asleep:
		if not players.is_empty():      # przed przyjazdem ekipy śpi do oporu
			_nap -= JobClient.THINK
		if near < (WAKE_NEAR if client._greeted else FIRST_NEAR) or _nap <= 0.0:
			wake()
			return false
		return true
	_awake -= JobClient.THINK
	if _awake > 0.0 or client._help_phase != 0 or (client._moving and client._greeted) or client._say_t > 0.0 or client.mood < 35.0 or near < NAP_ROOM:
		return false
	asleep = true
	done["nap"] = int(done.get("nap", 0)) + 1
	_nap = randf_range(NAP.x, NAP.y)
	client._stop(pd)
	pd.face_on = false
	client._set_gesture("sleep")
	return true


func wake(say: bool = true) -> void:
	_awake = maxf(_awake, randf_range(AWAKE.x, AWAKE.y))
	if not asleep:
		return
	asleep = false
	client._set_gesture("")
	client._idle_left = 1.0
	if say:
		client._say_event("woke", "normal", true)


# --- Dłoń ----------------------------------------------------------------------------------------

func lose_hand(pd: Pedestrian, talk: float) -> void:
	if hand != Hand.ON or pd.is_carrying() or client._nav() == null or float(_wait.get("hand", 0.0)) > 0.0:
		return
	var nav: HouseNav = client._nav()
	var turn: float = randf() * TAU
	for i in 8:
		var want: Vector3 = pd.global_position + Vector3.FORWARD.rotated(Vector3.UP, turn + i * TAU / 8.0) * randf_range(1.2, 1.9)
		var at: Vector3 = nav.closest(want)
		if client._flat(at, want) > 0.3 or absf(at.y - pd.global_position.y) > 0.4 or nav.path_length(nav.closest(pd.global_position), at) > 5.0:
			continue
		_wait["hand"] = PAUSE["hand"]
		done["hand"] = int(done.get("hand", 0)) + 1
		hand = Hand.LYING
		_hand_at = at
		_hand_yaw = randf() * TAU
		_hand_t = 0.0
		client._send("_rpc_hand", [true, _hand_at, _hand_yaw])
		if talk > 0.0:
			client._say_event("hand", "normal", true)
		return


func _fetch(pd: Pedestrian) -> bool:
	_hand_t += JobClient.THINK
	if _hand_t > HAND_TIME:
		_give_back()
		return false
	if _hand_t < 1.2:             # najpierw na nią patrzy
		client._stop(pd)
		client._face(pd, _hand_at)
		return true
	if client._flat(pd.global_position, _hand_at) < 0.75:
		hand = Hand.PICKING
		client._face(pd, _hand_at)
		if client._cramped(pd):
			_give_back()
			client._say_event("hand_back", "normal", true)
		else:
			_play(pd, "bow", 1.5, "screw")
	elif not client._moving and not client._go_to(pd, _hand_at, 1.0):
		_give_back()
		return false
	return true


func _give_back() -> void:
	if hand == Hand.ON:
		return
	hand = Hand.ON
	client._send("_rpc_hand", [false, Vector3.ZERO, 0.0])


## Wsiada do taksówki: wszystko na miejsce.
func reset() -> void:
	_give_back()
	asleep = false
	own_fall = false
	_busy = 0.0
	_then = ""


## Gość, który dopiero teraz ma u siebie dom.
func catch_up(peer: int) -> void:
	if hand != Hand.ON:
		client._rpc_hand.rpc_id(peer, true, _hand_at, _hand_yaw)
