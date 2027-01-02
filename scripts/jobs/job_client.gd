class_name JobClient
extends Node
## Klient zlecenia na miejscu: ta sama osoba co na karcie zlecenia i w opinii (ClientPersona -
## model, ksywka, charakter). Stoi w starym mieszkaniu, a gdy większość rzeczy pojedzie - jedzie
## "taksówką" do nowego i tam czeka na resztę.
##
## CHARAKTER (ClientPersona.TRAITS) decyduje, co robi i jak szybko się wkurza:
##   nerwus  - chodzi krok w krok za tym, kto coś niesie, czasem wchodzi pod nogi, pogania;
##   wyluz   - stoi w jednym miejscu, gada przez telefon, prawie nic go nie rusza;
##   pedant  - pilnuje niesionych rzeczy z odległości, komentuje każdą rysę;
##   gadula  - łazi za wami i gada bez przerwy;
##   sknera  - stoi przy drzwiach wejściowych i liczy;
##   pomocny - sam wynosi drobiazgi przed dom (czasem coś upuści).
##
## NASTRÓJ (0-100) liczy host z wydarzeń (szkody, zniszczenia, kradzież, przewrócenie klienta,
## popychanie, emotki przy nim, spóźnienie; w plus - rzeczy postawione na miejscu) i rozsyła.
## Od nastroju i charakteru zależy wypłata (JobCatalog.compute_result - napiwek, obcięcie,
## premie) i opinia (ReviewWriter).
##
## RUCH: pieszy (Pedestrian - ten sam model, ragdoll, synchronizacja co przechodnie), sterowany
## po siatce nawigacji domu (HouseNav): sam otwiera drzwi, nie wchodzi w ściany, nie wychodzi
## poza działkę i kawałek chodnika przed nią.
##
## Węzeł "Client" pod JobSession ("Job") - ta sama ścieżka u wszystkich (RPC). Logika na hoście;
## u każdego dymek (ClientBubble) i stan do HUD-a.

signal mood_changed

const ID_BASE: int = 1_000_000
const MOOD_START: float = 70.0
## Z czasem złość mija - nastrój wraca w stronę MOOD_REST (tempo z charakteru: calm / s).
const MOOD_REST: float = 60.0
## Idący za graczem rusza dopiero, gdy ten odejdzie o tyle ponad swoją odległość.
const FOLLOW_SLACK: float = 1.6
## Tyle miejsca [m] od łokci do ściany potrzeba na gestykulowanie.
const GESTURE_ROOM: float = 0.45
## Gesty z rękami przy ciele - można i w drzwiach.
const ROOMY_GESTURES: Array[String] = ["phone", "listen", "cross", "headache", "sleep"]
## Opowiada (z pierdla, z osiedla) tylko w takim humorze.
const STORY_MOOD: float = 45.0
const THINK: float = 0.25
## Najmniej sekund między kwestiami (ważne - wcześniej).
const SAY_GAP: float = 3.0
## Do nowego mieszkania jedzie, gdy dowiezione jest tyle rzeczy (część)...
const MOVE_SHARE: float = 0.5
## ...albo gdy w starym od tylu sekund nikogo nie ma (a coś już dowieźli).
const AWAY_TIME: float = 30.0
const AWAY_DIST: float = 35.0
## Jak blisko domu musi podjechać ekipa, żeby pomocny zaczął wynosić.
const HELP_ARRIVE_DIST := 24.0
const TAXI_TIME: float = 5.0
## Pomocny: co może wynieść (kg, najdłuższy bok m) i jak często upuszcza.
const HELP_MASS: float = 12.0
const HELP_SIZE: float = 0.75
const HELP_DROP: float = 0.1
const HELP_OOPS_HIT: float = 2.0  ## obicie, gdy wypadnie mu z rąk

const MOOD_WORDS: Array = [[85.0, "Delighted"], [65.0, "Happy"], [45.0, "Grumbling"], [25.0, "Angry"],
		[-1.0, "Furious"]]

var job: Dictionary = {}
var client: Dictionary = {}
var trait_id: String = "wyluz"
var info: Dictionary = {}
var mood: float = MOOD_START
## 0 - stare mieszkanie (pickup), 1 - nowe (destination), -1 - w drodze (taksówka).
var where: int = 0
var ped_id: int = -1
var houses: Array[JobHouse] = []

## Numery kamerdynera (tylko host i tylko u niego).
var butler: ButlerAct

## Host: liczniki do opinii (też w JobSession.events jako client_*).
var tally: Dictionary = {}

var _navs: Array = [null, null]
var _manager: PedestrianManager
var _ready_host: bool = false
var _think_t: float = 0.0
var _rng := RandomNumberGenerator.new()

# Ruch (host).
var _walk := NavWalker.new()
var _moving: bool:           ## idzie trasą (NavWalker)
	get:
		return _walk.moving

# Zachowanie (host).
var _act: String = ""
var _act_t: float = 0.0
var _idle_left: float = 0.0
var _say_t: float = 0.0
## Opowieść w toku (kolejne dymki), przerwa do następnej i już opowiedziane.
var _story: Array = []
var _story_cd: float = 20.0
var _told: Dictionary = {}
const SAID_MAX: int = 30
var _said: Array[String] = []  ## ostatnio powiedziane (żeby się nie powtarzał)
var _greeted: bool = false
var _was_down: bool = false
var _last_delivered: int = -1
var _last_placed: int = -1
var _destroyed_seen: int = 0
var _late_t: float = 0.0
var _late_said: bool = false
var _away_t: float = 0.0
var _taxi_t: float = 0.0
var _idle_nag_t: float = 0.0
var _cut_t: float = 0.0
var _push_t: float = 0.0
var _sent_mood: float = -1.0
var _sent_t: float = 0.0
var _help_item: Grabbable = null
var _help_phase: int = 0   ## 0 nic, 1 idzie po rzecz, 2 bierze, 3 niesie
## Rzeczy, do których pomocny nie umiał dojść: id -> do kiedy ich nie wybiera [ms].
var _help_skip: Dictionary = {}
var _help_out: Vector3                ## dokąd niesie
var _help_tries: int = 0
const HELP_TRIES: int = 12            ## tyle razy szuka dalej drogi z rzeczą w rękach, zanim ją odłoży
## Rzeczy, które odłożył po drodze (np. na klatce schodowej) - wróci po nie, chociaż nie leżą w mieszkaniu.
var _help_left: Dictionary = {}
## Pomocny zaczyna wynosić dopiero, gdy ekipa dojedzie pod dom (wcześniej czeka jak inni).
var _help_arrived: bool = false
var _furn_t: float = 0.0
var _gesture: String = ""
var _dressed: int = 0                ## pieszy, który u tego gracza dostał już gest i dłoń (numer węzła)
var _hand_lies: Array = []           ## [gdzie, obrót] odpadniętej dłoni kamerdynera albo nic
## Gest "w ciszy" (z zachowania) i gest na czas mówienia (animacja rozmowy, nadpisuje ten pierwszy).
var _gest_base: String = ""
var _talk_g: String = ""
var _talk_t: float = 0.0
## Lepkie ręce: jak długo [s] widzi, że ktoś (peer) chowa coś do kieszeni.
var _pocket_seen: Dictionary = {}

# U wszystkich.
var _bubble: ClientBubble
var _layer: CanvasLayer


func setup(job_data: Dictionary, pickup: JobHouse, destination: JobHouse) -> void:
	job = job_data
	client = ClientPersona.of(job)
	trait_id = ClientPersona.trait_of(job)
	info = ClientPersona.trait_info(trait_id)
	houses = [pickup, destination]
	_rng.randomize()


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	_bubble = ClientBubble.new()
	_bubble.who = String(client.get("name", "Client"))
	_bubble.tint = info.get("color", Color.WHITE)
	_layer.add_child(_bubble)
	if multiplayer.is_server():
		add_to_group("emote_watch")
		add_to_group("client_talk")
		Ledger.damage_recorded.connect(_on_damage)
		Net.world_built.connect(_catch_up)
		_host_init.call_deferred()


func _exit_tree() -> void:
	if multiplayer.is_server() and ped_id >= 0 and _manager != null and is_instance_valid(_manager):
		_manager.despawn(ped_id)
	for nav in _navs:
		if nav != null:
			(nav as HouseNav).free_rids()


## Pieszy-klient u tego gracza (null - jeszcze nie ma albo w drodze).
func ped() -> Pedestrian:
	var m: PedestrianManager = PedestrianManager.instance
	if m == null or ped_id < 0:
		return null
	return m.peds.get(ped_id) as Pedestrian


static func mood_word(m: float) -> String:
	for w: Array in MOOD_WORDS:
		if m >= float(w[0]):
			return w[1]
	return "Furious"


## Do rozliczenia (JobCatalog.compute_result), opinii i lepkich rąk (LootTracker).
func state() -> Dictionary:
	return {"trait": trait_id, "mood": mood, "tally": tally.duplicate(), "variant": int(client.get("variant", 0))}


func _process(_delta: float) -> void:
	_listen_t = maxf(0.0, _listen_t - _delta)
	_listen_rest = maxf(0.0, _listen_rest - _delta)
	var pd: Pedestrian = ped()
	if pd != null:
		pd.set_look(int(client.get("look", 1)))  # kolory jak na zdjęciu w zleceniu
		pd.face.base = PedFace.of_mood(mood)
		if pd.get_instance_id() != _dressed:
			_dress(pd)
		if pd.butler != null:
			pd.butler.mood = mood
	if _bubble != null:
		_bubble.ped = pd
		_bubble.mood = mood


## Gest i dłoń potrafią dojść do gościa, zanim pojawi się u niego pieszy - nakładamy je, gdy tylko jest.
func _dress(pd: Pedestrian) -> void:
	_dressed = pd.get_instance_id()
	pd.gesture = _gesture
	if pd.butler != null and not _hand_lies.is_empty() and not pd.butler.hand_off:
		pd.butler.drop_hand(_hand_lies[0], _hand_lies[1])


# --- Host: start -------------------------------------------------------------------------------

func _host_init() -> void:
	# Kolizje domów trafiają do fizyki z opóźnieniem, a menedżer pieszych startuje razem z miastem.
	for i in 3:
		await get_tree().physics_frame
	while is_inside_tree() and (PedestrianManager.instance == null or not PedestrianManager.instance._graph_ready):
		await get_tree().physics_frame
	if not is_inside_tree() or houses.is_empty() or houses[0] == null:
		return
	_manager = PedestrianManager.instance
	_nav_for(0)
	_nav_for(1)
	for i in 120:
		if (_navs[0] as HouseNav).synced() and (_navs[1] == null or (_navs[1] as HouseNav).synced()):
			break
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	var nav: HouseNav = _navs[0]
	var spot: Vector3 = _start_spot(nav)
	_spawn_at(spot, _rng.randf() * TAU)
	if int(client.get("variant", 0)) == ClientLines.KAMERDYNER:
		butler = ButlerAct.new()
		butler.name = "Butler"
		butler.client = self
		add_child(butler)
	_ready_host = true


## Siatka domu (obie pieczone na starcie - kilkadziesiąt ms każda).
func _nav_for(i: int) -> HouseNav:
	if _navs[i] == null and houses[i] != null:
		var nav := HouseNav.new()
		nav.build(houses[i])
		_navs[i] = nav
		var session := get_parent() as JobSession
		if session != null:
			nav.refresh_furniture()  # od razu z obrysami mebli (w tle)
	return _navs[i]


## Gdzie stoi na początku: w domu, na parterze (osiągalne z ulicy).
func _start_spot(nav: HouseNav) -> Vector3:
	var mark := nav.house.get_node_or_null("Shell/MiejsceKlienta") as Node3D
	if mark != null:
		return nav.closest(mark.global_position)
	var front: Vector3 = nav.closest(nav.house.global_transform * Vector3(0, 0.2, -JobHouse.LOT_SIZE.y * 0.5 - 1.5))
	for attempt in 30:
		var p: Vector3 = nav.random_point(true)
		if nav.house.to_local(p).y > 1.2 and attempt < 20:
			continue
		if nav.path_length(front, p) < INF:
			return p
	return front


func _spawn_at(p: Vector3, yaw: float) -> void:
	if ped_id < 0:
		var v: int = int(client.get("variant", 0))
		ped_id = ID_BASE
		if float(Pedestrian.VARIANTS[v]["share"]) <= 0.0:
			ped_id = Pedestrian.CAST_BASE + v
		while Pedestrian.variant_for(ped_id) != v:
			ped_id += 1
	var pd: Pedestrian = _manager.spawn_special(ped_id, p, yaw)
	pd.speed_base = Pedestrian.WALK_SPEED * (1.2 if trait_id == "nerwus" else 1.0) * pd.pace()
	pd.side = 0.0
	_walk.stop(pd)
	_act = ""
	_idle_left = 0.0
	_send("_rpc_setup", [ped_id, where])
	_set_gesture("")


## Host: gość dopiero teraz ma u siebie miasto (wolniejszy komputer) - dostaje to, co ominęło go na początku.
func _catch_up(peer: int) -> void:
	if ped_id < 0:
		return
	_rpc_setup.rpc_id(peer, ped_id, where)
	_rpc_mood.rpc_id(peer, mood)
	_rpc_gesture.rpc_id(peer, _gesture)
	if butler != null:
		butler.catch_up(peer)


func _send(method: String, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)


# --- Host: co klatkę ----------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if not multiplayer.is_server() or not _ready_host:
		return
	_say_t -= dt
	_sent_t -= dt
	if _talk_t > 0.0:
		_talk_t -= dt
		if _talk_t <= 0.0:
			_set_gesture(_gest_base)  # skończył mówić - wraca do swojej pozy
	_story_cd -= dt
	if not _story.is_empty() and _say_t <= 0.0:
		_story_next()
	var session := get_parent() as JobSession
	if where < 0:
		_taxi_t -= dt
		if _taxi_t <= 0.0:
			_arrive_destination()
		return
	var pd: Pedestrian = ped()
	if pd == null:
		return
	# Złość mija (wolno), czas po terminie wkurza.
	if mood < MOOD_REST:
		_set_mood(minf(MOOD_REST, mood + float(info["calm"]) * dt))
	if session != null and session.time_left <= 0.0:
		_late_t += dt
		if _late_t >= 15.0:
			_late_t = 0.0
			_hurt(1.0, "")
		if not _late_said:
			_late_said = true
			_say_event("late", "angry", true)
	# Meble się przesuwają - co jakiś czas siatka tras dostaje ich nowe obrysy (w tle).
	_furn_t -= dt
	if _furn_t <= 0.0 and session != null:
		_furn_t = 1.5
		var nav: HouseNav = _nav()
		if nav != null:
			nav.refresh_furniture()
	_walk.nav = _nav()
	if _walk.steer(pd, dt):
		_idle_left = 1.5
	_think_t -= dt
	if _hurry_t > 0.0:
		_hurry_t -= dt
		pd.speed_mult *= 1.6
	if _lure_t > 0.0 and pd.is_standing():
		_lure_t -= dt
		_walk.open_doors(pd)
	elif _think_t <= 0.0:
		_think_t = THINK
		_think(pd, session)
	if absf(mood - _sent_mood) >= 0.5 and _sent_t <= 0.0:
		_sent_t = 0.3
		_sent_mood = mood
		_send("_rpc_mood", [mood])


# --- Sprzęt ekipy (GearWorld) -------------------------------------------------------------------

var _lure_t: float = 0.0
var _hurry_t: float = 0.0


## Humor w górę albo w dół z powodu sprzętu (bez mnożnika charakteru) i komentarz.
func gear_mood(delta: float, line: String) -> void:
	_set_mood(mood + delta)
	if line != "":
		_say_line(line, "happy" if delta > 0.0 else "angry")


## Kwacząca kaczka: idzie sprawdzić, co to.
func lure(at: Vector3) -> void:
	var pd: Pedestrian = ped()
	if pd == null or not pd.is_standing() or _help_phase == 3:
		return
	if _lure_t <= 0.0:
		_say_line("What's quacking in here?", "normal")
	_lure_t = 2.0
	if not _moving or _walk.goal.distance_to(at) > 1.5:
		if _flat(pd.global_position, at) > 1.4:
			_go_to(pd, at, 1.15)


func hurry(seconds: float) -> void:
	_hurry_t = seconds


## Czy punkt jest w mieszkaniu klienta (starym albo nowym).
func is_home(p: Vector3) -> bool:
	for nav: Variant in _navs:
		if nav != null and (nav as HouseNav).is_inside(p):
			return true
	return false


func favourite_tape() -> int:
	return absi(hash(String(client.get("name", "")))) % GearCatalog.TAPES.size()


# --- Ruch po siatce domu ------------------------------------------------------------------------

func _nav() -> HouseNav:
	return _navs[where] if where >= 0 else null


## Wyznacza trasę do punktu (false - nie da się tam dojść).
func _go_to(pd: Pedestrian, p: Vector3, speed: float = 1.0) -> bool:
	_walk.nav = _nav()
	return _walk.go_to(pd, p, speed)


func _stop(pd: Pedestrian) -> void:
	_walk.stop(pd)


func _flat(a: Vector3, b: Vector3) -> float:
	return NavWalker.flat(a, b)


# --- Myślenie (host, co THINK) -------------------------------------------------------------------

func _think(pd: Pedestrian, session: JobSession) -> void:
	_act_t += THINK
	_walk.open_doors(pd)
	_walk.close_doors(pd)
	_check_events(pd, session)
	if butler == null or not butler.asleep:
		_watch_loot(pd)
	if not pd.is_standing():
		return
	if butler != null and butler.think(pd, _players_here()):
		return
	if _do_search(pd) or _do_listen(pd):
		return
	if _leash(pd):
		return
	if _maybe_move_house(pd, session) or _step_out(pd):
		return
	var players: Array[Player] = _players_here()
	if not _greeted and not players.is_empty() and _closest(pd, players)[1] < 7.0 and (butler == null or _say_t <= 0.0):
		_greeted = true
		_say_event("greet", "normal", true)
		if butler != null:
			butler.bow(_closest(pd, players)[0] as Player)
			return
	match trait_id:
		"nerwus":
			_do_follow(pd, players, 1.5, true, 1.25)
		"gadula":
			_do_follow(pd, players, 1.9, false, 1.05)
		"pedant":
			if not _carriers(players).is_empty():
				_do_follow(pd, players, 2.6, true, 1.0)
			else:
				_do_hang(pd, players)
		"sknera":
			_do_door(pd, players)
		"pomocny":
			_do_help(pd, players, session)
		_:
			_do_hang(pd, players)
	_chatter(pd, players)


var _inside_t: float = 0.0           ## tyle stoi już w przedmiocie
var _aside_t: float = 0.0


## Idąc, przechodzi przez drobiazgi na podłodze (nie kopie ich po pokojach), ale stanąć w środku pudła albo krzesła
## nie może: robi krok na wolne miejsce obok.
func _step_out(pd: Pedestrian) -> bool:
	_aside_t -= THINK
	if _moving:
		return _aside_t > 0.0
	if pd.collision_layer & Pedestrian.CLIENT_LAYER != 0 or pd.is_carrying() or _help_phase != 0:
		_inside_t = 0.0
		return false
	_inside_t += THINK
	var nav: HouseNav = _nav()
	if _inside_t < 0.5 or nav == null:
		return false
	_inside_t = 0.0
	var here: Vector3 = pd.global_position
	var turn: float = _rng.randf() * TAU
	for r: float in [0.7, 1.1, 1.7]:
		for k in 8:
			var p: Vector3 = nav.closest(here + Vector3(r, 0.0, 0.0).rotated(Vector3.UP, turn + k * TAU / 8.0))
			if _flat(p, here) < 0.5 or absf(p.y - here.y) > 0.4 or not pd.clear_of_items(p) or nav.path_length(here, p) > r * 2.0:
				continue
			_walk.nav = nav
			if _walk.follow(pd, _walk._nav_path.bind(p), 0.8, 0.15):
				_aside_t = 4.0
				return true
	return false


## Wyszedł poza działkę (popchnięty, przewrócony) - wraca; daleko - "przenosi się" z powrotem.
func _leash(pd: Pedestrian) -> bool:
	var nav: HouseNav = _nav()
	if nav == null:
		return false
	if nav.in_area(pd.global_position, 0.6) and pd.global_position.y > nav.house.global_position.y - 3.0:
		return false
	if not nav.in_area(pd.global_position, 12.0) or pd.global_position.y < nav.house.global_position.y - 3.0:
		pd.global_position = nav.closest(pd.global_position)
		pd._ground_y = pd.global_position.y
		_stop(pd)
		return true
	if not _moving:
		var back: Vector3 = nav.closest(pd.global_position)
		pd.goal = back
		pd.has_goal = true
		pd.face_on = false
		_walk.nav = nav
		_walk.follow(pd, func(from: Vector3) -> PackedVector3Array: return PackedVector3Array([from, back]))
	return true


## Gracze przy tym domu (działka z zapasem).
func _players_here() -> Array[Player]:
	var out: Array[Player] = []
	var nav: HouseNav = _nav()
	if nav == null:
		return out
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl != null and is_instance_valid(pl) and nav.in_area(pl.global_position, 4.0):
			out.append(pl)
	return out


## [gracz, odległość] - najbliższy z listy.
func _closest(pd: Pedestrian, list: Array) -> Array:
	var best: Player = null
	var bd: float = INF
	for pl: Player in list:
		var d: float = pl.global_position.distance_to(pd.global_position)
		if d < bd:
			bd = d
			best = pl
	return [best, bd]


## Gracze, którzy coś teraz niosą (trzymają rzecz ze zlecenia).
func _carriers(players: Array[Player]) -> Array[Player]:
	var holding: Dictionary = {}
	var session := get_parent() as JobSession
	if session != null:
		for entry in session._items:
			if is_instance_valid(entry) and (entry as Grabbable).holder_count > 0:
				for peer: int in (entry as Grabbable).holders:
					holding[peer] = true
	var out: Array[Player] = []
	for pl: Player in players:
		if holding.has(pl.get_multiplayer_authority()) or holding.has(int(String(pl.name))):
			out.append(pl)
	return out


func _face(pd: Pedestrian, p: Vector3) -> void:
	pd.face_target = p
	pd.face_on = true


func _set_gesture(g: String) -> void:
	if g in ["cross", "listen"] and int(client.get("variant", 0)) == ClientLines.INFLU:
		g = "film"   # kto by zakładał ręce, skoro można nagrywać
	_gest_base = g
	var pd: Pedestrian = ped()
	if _talk_t > 0.0 and not _moving and pd != null and pd.is_standing() and not pd.is_carrying():
		g = _talk_g  # właśnie coś mówi - gada całym sobą
	if g != "" and not ROOMY_GESTURES.has(g) and pd != null and multiplayer.is_server() and _cramped(pd):
		# Przy ścianie / w drzwiach ręce weszłyby w ścianę - gada z rękami przy sobie.
		g = "listen" if _talk_t > 0.0 else ""
	if g == _gesture:
		return
	_gesture = g
	if pd != null:
		pd.gesture = g
	_send("_rpc_gesture", [g])


## Ściana albo drzwi tuż obok (na wysokości łokci) - nie ma miejsca na machanie rękami.
func _cramped(pd: Pedestrian) -> bool:
	var space := pd.get_world_3d().direct_space_state
	var from: Vector3 = pd.global_position + Vector3.UP * pd.head_height() * 0.7
	var fwd: Vector3 = pd.facing()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right: Vector3 = fwd.cross(Vector3.UP)
	for dir: Vector3 in [fwd, right, -right, (fwd + right).normalized(), (fwd - right).normalized()]:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * GESTURE_ROOM, 1)
		if not space.intersect_ray(q).is_empty():
			return true
	return false


## Widzi gracza (nic z warstwy świata - ściany, zamknięte drzwi - po drodze między głowami).
func _sees(pd: Pedestrian, pl: Player) -> bool:
	var space := pd.get_world_3d().direct_space_state
	var from: Vector3 = pd.global_position + Vector3.UP * pd.head_height() * 0.9
	var to: Vector3 = pl.global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return space.intersect_ray(q).is_empty()


func _anyone_sees() -> bool:
	var pd: Pedestrian = ped()
	return pd != null and _closest_seen(pd, _players_here(), 12.0)[0] != null


## Najbliższy gracz, którego widzi (do gadania) - [gracz, odległość], [null, INF] gdy nikogo.
func _closest_seen(pd: Pedestrian, players: Array[Player], max_d: float) -> Array:
	var best: Player = null
	var bd: float = INF
	for pl: Player in players:
		var d: float = pl.global_position.distance_to(pd.global_position)
		if d < bd and d <= max_d and _sees(pd, pl):
			bd = d
			best = pl
	return [best, bd]


## Idzie za graczem (najchętniej za tym, kto coś niesie) i staje w odległości `dist`.
## Nerwus co jakiś czas wchodzi niosącemu przed nos ("uważaj na framugę!").
func _do_follow(pd: Pedestrian, players: Array[Player], dist: float, carrier_first: bool, speed: float) -> void:
	if players.is_empty():
		_do_hang(pd, players)
		return
	var pool: Array[Player] = []
	if carrier_first:
		pool = _carriers(players)
	if pool.is_empty():
		pool = players
	var c: Array = _closest(pd, pool)
	var pl: Player = c[0]
	var d: float = c[1]
	var target: Vector3 = pl.global_position
	_face(pd, target)
	_cut_t -= THINK
	if trait_id == "nerwus" and _cut_t <= 0.0 and not _carriers([pl]).is_empty() and d < 5.0:
		_cut_t = _rng.randf_range(14.0, 22.0)
		var fwd: Vector3 = -pl.global_basis.z
		fwd.y = 0.0
		if _go_to(pd, target + fwd.normalized() * 1.7, 1.6):
			_act = "cut"
			_act_t = 0.0
			_set_gesture("point")
			_say_event("cut", "normal", false)
			return
	if _act == "cut" and (_moving or _act_t < 2.5):
		return
	_act = "follow"
	var far: bool = d > 6.0
	var gest: String = "listen" if trait_id == "gadula" else ("hip" if trait_id == "nerwus" else "cross")
	# Histereza: stoi, póki gracz nie odejdzie wyraźnie dalej (inaczej co chwilę ruszał
	# i stawał - drgał w miejscu, gdy gracz przesuwał się o kilka centymetrów).
	var seen: bool = _sees(pd, pl)
	if seen and (d <= dist + 0.6 or (not _moving and d <= dist + FOLLOW_SLACK)):
		if _moving:
			_stop(pd)
		_set_gesture(gest)
		return
	_set_gesture("" if far else gest)
	var away: Vector3 = pd.global_position - target
	away.y = 0.0
	var want: Vector3 = target + (away.normalized() if away.length() > 0.1 else Vector3.FORWARD) * dist
	if not seen:
		want = target  # gracz za ścianą (w innym pokoju) - idzie do niego, aż go zobaczy
	if not _moving or _walk.goal.distance_to(_nav().closest(want)) > 1.2:
		if not _go_to(pd, want, speed * (2.2 if far else 1.0)):
			_go_to(pd, target, speed * (2.2 if far else 1.0))


## Stoi w jednym miejscu (w domu), co jakiś czas przechodzi gdzie indziej. Patrzy na graczy.
func _do_hang(pd: Pedestrian, players: Array[Player]) -> void:
	if _moving:
		return
	var c: Array = _closest(pd, players)
	if c[0] != null and float(c[1]) < 9.0:
		_face(pd, (c[0] as Player).global_position)
	_idle_left -= THINK
	if _act != "hang":
		_act = "hang"
		_idle_left = 0.0
	match trait_id:
		"wyluz":
			_set_gesture("phone" if int(_act_t / 20.0) % 2 == 0 else "cross")
		"pedant":
			_set_gesture("cross")
		"nerwus":
			_set_gesture("hip")
		"gadula":
			_set_gesture("phone" if players.is_empty() else "listen")
		_:
			_set_gesture("cross" if int(_act_t / 15.0) % 2 == 0 else "")
	if _idle_left > 0.0:
		return
	var long: Vector2 = Vector2(18.0, 40.0) if trait_id == "wyluz" else Vector2(7.0, 16.0)
	_idle_left = _rng.randf_range(long.x, long.y)
	var nav: HouseNav = _nav()
	for attempt in 8:
		var p: Vector3 = nav.random_point(true)
		if pd.global_position.distance_to(p) < 2.0:
			continue
		if _go_to(pd, p, 1.0):
			_set_gesture("")
			return


## Sknera: stoi przy drzwiach wejściowych (od strony ulicy) i patrzy, co wynoszą.
func _do_door(pd: Pedestrian, players: Array[Player]) -> void:
	var nav: HouseNav = _nav()
	var spot: Vector3 = _door_spot(nav)
	var c: Array = _closest(pd, players)
	if c[0] != null and float(c[1]) < 12.0:
		_face(pd, (c[0] as Player).global_position)
	_set_gesture("cross" if not _moving else "")
	if _moving:
		return
	if _flat(pd.global_position, spot) > 1.0:
		_go_to(pd, spot, 1.0)


## Miejsce przy drzwiach od ulicy: na zewnątrz, krok w bok od wejścia (nie w przejściu).
func _door_spot(nav: HouseNav) -> Vector3:
	var best: Door = null
	var best_z: float = INF
	for door: Door in nav.doors:
		var l: Vector3 = nav.house.to_local(door.global_position)
		if l.y < 1.5 and l.z < best_z:
			best_z = l.z
			best = door
	var local := Vector3(1.6, 0.1, -JobHouse.LOT_SIZE.y * 0.5 - 0.5)
	if best != null:
		var l: Vector3 = nav.house.to_local(best.global_position)
		local = Vector3(l.x + 1.4, l.y + 0.1, l.z - 1.4)
	return nav.closest(nav.house.global_transform * local)


## Pomocny: bierze drobiazg z domu i wynosi przed dom (w nowym mieszkaniu - stoi i patrzy).
## Czy pomocny może już wynosić: ekipa musi dojechać pod dom (raz - potem już działa, nawet gdy
## ktoś odjedzie po drugi kurs), a siatka musi znać obrysy mebli (inaczej trasa przez łóżko).
func _help_ready() -> bool:
	var nav: HouseNav = _nav()
	if nav == null or nav.version < 1:
		return false
	if _help_arrived:
		return true
	var home: Vector3 = nav.house.global_position
	for pid: int in Net.players:  # nie _players_here(): wystarczy, że van stanie pod domem
		var pl := Net.players[pid] as Player
		if pl != null and is_instance_valid(pl) and _flat(pl.global_position, home) < HELP_ARRIVE_DIST:
			_help_arrived = true
			return false  # rusza w następnym kroku
	return false


func _do_help(pd: Pedestrian, players: Array[Player], session: JobSession) -> void:
	if where != 0 or session == null:
		_help_drop(pd, false)
		_do_hang(pd, players)
		return
	match _help_phase:
		0:
			if not _help_ready():
				_do_hang(pd, players)
				return
			_help_item = _help_pick(pd, session)
			if _help_item == null:
				_do_hang(pd, players)
				return
			if _go_to(pd, _help_item.global_position, 1.1):
				_help_phase = 1
				_act = "help"
				_set_gesture("")
				if _rng.randf() < 0.5:
					_say_line(_pick_line("help_take"), "normal")
			else:
				_help_give_up()
		1:
			if not _help_ok():
				_help_reset()
				return
			if _flat(pd.global_position, _help_item.global_position) < 1.1:
				_stop(pd)
				_face(pd, _help_item.global_position)
				_help_phase = 2
				_act_t = 0.0
			elif not _moving:
				_help_give_up()  # utknął po drodze (nie doszedł) - bierze się za coś innego
		2:
			if not _help_ok():
				_help_reset()
				return
			if _act_t > 0.8:
				_help_item.set_carrier(pd)
				_send("_rpc_carry", [ped_id, _help_item.get_path()])
				var nav: HouseNav = _nav()
				# Przed dom: do ogródka za płotem (dom cofnięty od ulicy) albo tuż przed front.
				var street_z: float = float(nav.house.get_meta("street_z", -JobHouse.LOT_SIZE.y * 0.5))
				var out_z: float = -JobHouse.LOT_SIZE.y * 0.5 - _rng.randf_range(0.8, 1.8)
				if street_z < -JobHouse.LOT_SIZE.y * 0.5 - 2.5:
					out_z = street_z + SuburbBuilder.FENCE_V + _rng.randf_range(0.8, 1.5)
				var out: Vector3 = nav.house.global_transform * Vector3(_rng.randf_range(-3.5, 3.5), 0.2, out_z)
				_help_out = out
				_help_tries = 0
				if _go_to(pd, out, 0.9):
					_help_phase = 3
				else:
					_help_drop(pd, false)
		3:
			if not is_instance_valid(_help_item) or _help_item._destroyed or _help_item.carrier != pd:
				if is_instance_valid(_help_item):
					_help_left[_help_item.get_instance_id()] = true
				_help_reset()
				return
			if _help_item.holder_count > 0:
				_help_drop(pd, false)  # gracz mu wziął z rąk
				return
			if not _moving:
				if _flat(pd.global_position, _nav().closest(_help_out)) < 1.3 and absf(pd.global_position.y - _help_out.y) < 1.5:
					_help_drop(pd, _rng.randf() < HELP_DROP)
				elif _help_tries < HELP_TRIES:
					# Ktoś zastawił mu drogę (schody, drzwi): czeka z rzeczą w rękach i próbuje dalej. Dawniej odkładał ją na klatce i już po nią nie wracał.
					if _act_t > 1.5:
						_act_t = 0.0
						_help_tries += 1
						_go_to(pd, _help_out, 0.9)
				else:
					_help_skip[_help_item.get_instance_id()] = Time.get_ticks_msec() + 30000
					_help_left[_help_item.get_instance_id()] = true
					_help_drop(pd, false, false)


func _help_ok() -> bool:
	return is_instance_valid(_help_item) and not _help_item._destroyed and _help_item.holder_count == 0 \
			and _help_item.carrier == null


## Nie da się dojść do tej rzeczy - przez pół minuty jej nie wybiera.
func _help_give_up() -> void:
	if is_instance_valid(_help_item):
		_help_skip[_help_item.get_instance_id()] = Time.get_ticks_msec() + 30000
	_help_reset()


func _help_reset() -> void:
	_help_item = null
	_help_phase = 0
	_idle_left = 2.0


## Rzecz do wyniesienia: lekka, mała, w starym domu, nikt jej nie trzyma, osiągalna.
func _help_pick(pd: Pedestrian, session: JobSession) -> Grabbable:
	var nav: HouseNav = _nav()
	var best: Grabbable = null
	var best_d: float = INF
	for entry in session._items:
		if not is_instance_valid(entry):
			continue
		var it := entry as Grabbable
		if it.holder_count > 0:
			_help_left.erase(it.get_instance_id())   # wzięli to gracze - już ich sprawa
		if it._destroyed or it.holder_count > 0 or it.carrier != null or it.mass > HELP_MASS \
				or maxf(it.size.x, maxf(it.size.y, it.size.z)) > HELP_SIZE:
			continue
		if not nav.is_inside(it.global_position) and not _help_left.has(it.get_instance_id()):
			continue
		if _has_load(it):
			continue  # coś na tym stoi (lampka na szafce) - by spadło
		if int(_help_skip.get(it.get_instance_id(), 0)) > Time.get_ticks_msec():
			continue
		# Musi dać się podejść na wyciągnięcie ręki (nie leży za łóżkiem, na szafie...).
		var reach: Vector3 = nav.closest(it.global_position)
		if _flat(reach, it.global_position) > 0.95 or absf(reach.y - it.global_position.y) > 1.6:
			continue
		var d: float = it.global_position.distance_to(pd.global_position)
		if d < best_d and nav.path_length(nav.closest(pd.global_position), it.global_position) < 40.0:
			best_d = d
			best = it
	return best


## Czy na przedmiocie leży coś innego (sprawdza cienką warstwę tuż nad jego wierzchem).
func _has_load(it: Grabbable) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(it.size.x * 0.9, 0.12, it.size.z * 0.9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 4
	q.exclude = [it.get_rid()]
	var b: Basis = it.global_basis.orthonormalized()
	q.transform = Transform3D(b, it.global_position + b.y * (it.size.y * 0.5 + 0.08))
	for hit: Dictionary in it.get_world_3d().direct_space_state.intersect_shape(q, 4):
		if hit["collider"] is Grabbable:
			return true
	return false


## Odkłada niesioną rzecz (oops - wypada mu z rąk: obicie jak przy upadku).
func _help_drop(pd: Pedestrian, oops: bool, done: bool = true) -> void:
	if is_instance_valid(_help_item) and _help_item.carrier == pd:
		_help_item.set_carrier(null)
		_help_item.linear_velocity = Vector3(0, -0.5, 0) if not oops else Vector3(0, -3.0, 0) + pd.facing() * 1.5
		_send("_rpc_drop", [ped_id, _help_item.get_path()])
		if oops:
			_help_left.erase(_help_item.get_instance_id())
			_help_item._apply_damage(HELP_OOPS_HIT, Time.get_ticks_msec() / 1000.0)
			_say_line(_pick_line("help_oops"), "normal", true)
			tally["help_oops"] = int(tally.get("help_oops", 0)) + 1
		elif done:
			_help_left.erase(_help_item.get_instance_id())
			tally["helped"] = int(tally.get("helped", 0)) + 1
			if _rng.randf() < 0.5:
				_say_line(_pick_line("help_done"), "happy", false, "help_done")
	_help_reset()


## Gada sam z siebie: gaduła i turysta ciągle, nerwus poganiania, reszta czasem.
func _chatter(pd: Pedestrian, players: Array[Player]) -> void:
	if players.is_empty() or _say_t > -1.0:
		return
	if _closest_seen(pd, players, 8.0)[0] == null:
		return  # nie gada przez ścianę do kogoś w innym pokoju
	var chance: float = {"gadula": 0.18, "nerwus": 0.06, "pedant": 0.04, "sknera": 0.04, "pomocny": 0.03,
			"wyluz": 0.015}.get(trait_id, 0.03)
	if int(client.get("variant", 0)) == ClientLines.TURYSTA:
		chance = maxf(chance, 0.12)  # turysta gada bez przerwy, jaki by nie był
	if _rng.randf() > chance:
		return
	if not _story.is_empty():
		return
	if mood >= STORY_MOOD and _story_cd <= 0.0 and _rng.randf() < _story_chance() and _start_story():
		return
	if mood < 30.0 and _rng.randf() < 0.5:
		_say_event("angry_idle", "angry", false)
	elif mood >= 85.0 and _rng.randf() < 0.4:
		_say_event("happy_idle", "happy", false)
	elif trait_id == "nerwus" and _carriers(players).is_empty():
		_say_event("nag", "normal", false)
		_idle_nag_t += 1.0
		if _idle_nag_t >= 2.0:
			_idle_nag_t = 0.0
			_hurt(2.0, "")
	else:
		_say_event("idle", "normal", false)


# --- Wydarzenia i nastrój (host) ------------------------------------------------------------------

func _check_events(pd: Pedestrian, session: JobSession) -> void:
	# Przewrócony (bus, pchnięcie, rzucony mebel).
	var down: bool = pd.state == Pedestrian.DOWN
	if down and not _was_down:
		if butler == null or not butler.own_fall:
			_hurt(14.0, "")
			_note("client_knocked")
		if butler != null:
			butler.jolt(pd)
		_stop(pd)
		if _help_phase == 3:
			_help_drop(pd, true)
	if not down and _was_down and pd.is_standing():
		if butler == null or not butler.got_up():
			_say_event("knocked", "angry", true)
			_set_gesture("fist")
		_act = ""
	_was_down = down or (_was_down and not pd.is_standing())      # dopóki się nie pozbiera (UP to jeszcze nie stanie)
	# Popychanie (gracz na niego napiera).
	_push_t -= THINK
	if pd._push.length() > 0.6 and _push_t <= 0.0:
		_push_t = 4.0
		_hurt(2.5, "")
		_say_event("shoved", "angry" if trait_id == "nerwus" else "normal", false)
		if butler != null:
			butler.jolt(pd)
	if session == null:
		return
	# Zniszczone rzeczy (znikają) i postawione na miejscu.
	var destroyed: int = 0
	for entry in session._items:
		if not is_instance_valid(entry) or (entry as Grabbable)._destroyed:
			destroyed += 1
	if destroyed > _destroyed_seen:
		_destroyed_seen = destroyed
		_hurt(12.0 * (1.5 if trait_id == "pedant" else 1.0), "")
	if _last_placed >= 0 and session.placed_count > _last_placed:
		var gain: float = 4.0 if trait_id == "pedant" else 2.0
		_set_mood(mood + gain)
		if where == 1 and _rng.randf() < 0.6:
			_say_event("placed", "happy", false)
	_last_placed = session.placed_count
	if _last_delivered >= 0 and session.delivered_count > _last_delivered:
		_set_mood(mood + 0.5)
	_last_delivered = session.delivered_count


# --- Lepkie ręce (host) ---------------------------------------------------------------------------

## Tyle [m] widzi, jak ktoś chowa coś do kieszeni, i tyle [s] musi na to patrzeć, żeby załapać.
const CATCH_DIST: float = 10.0
const CATCH_TIME: float = 0.7
## Kąt widzenia (cos połowy kąta) - z boku i z tyłu nie widzi; tuż obok czuje i tak.
const SIGHT_COS: float = 0.3
const SIGHT_NEAR: float = 2.0
## Jego rzecz w czyichś rękach, dalej niż tyle [m] od miejsca, gdzie leżała - "a to dokąd?".
const LOOT_MOVED: float = 1.2


## Patrzy, czy ktoś nie chowa czegoś do kieszeni (awantura) i czy nie wynosi jego drobiazgów.
func _watch_loot(pd: Pedestrian) -> void:
	var tracker := LootTracker.of(get_tree())
	if tracker == null:
		return
	if not pd.is_standing():
		_pocket_seen.clear()
		return
	for peer: int in tracker.pocketing.keys():
		var pl := Net.players.get(peer) as Player
		if pl == null or not is_instance_valid(pl) or not _notices(pd, pl, CATCH_DIST):
			_pocket_seen.erase(peer)
			continue
		_pocket_seen[peer] = float(_pocket_seen.get(peer, 0.0)) + THINK
		if float(_pocket_seen[peer]) >= CATCH_TIME:
			_catch_pocketing(pd, pl, peer, tracker)
			return
	if where != 0:
		return  # w nowym mieszkaniu myśli, że to część przeprowadzki
	for it in tracker.items:
		if not is_instance_valid(it):
			continue
		var item := it as Grabbable
		if item.holder_count == 0 or tracker.seen.has(String(item.name)) or tracker.moved(item) < LOOT_MOVED:
			continue
		for peer: int in item.holders:
			var pl := Net.players.get(peer) as Player
			if pl != null and is_instance_valid(pl) and _notices(pd, pl, 9.0):
				tracker.seen[String(item.name)] = true
				_hurt(5.0, "")
				_note("client_saw_loot")
				_face(pd, pl.global_position)
				_say_event("saw_loot", "angry" if trait_id in ["nerwus", "sknera", "pedant"] else "normal", true,
						item.item_name)
				return


## Widzi gracza: blisko, przed sobą (albo tuż obok) i nic nie zasłania.
func _notices(pd: Pedestrian, pl: Player, max_d: float) -> bool:
	var to: Vector3 = pl.global_position - pd.global_position
	to.y = 0.0
	var d: float = to.length()
	if d > max_d or (_listen_t > 0.0 and pl.get_multiplayer_authority() != _listen_to and d > 1.1):
		return false        # zagadany widzi tylko tego, z kim rozmawia
	if d > SIGHT_NEAR:
		var fwd: Vector3 = pd.facing()
		fwd.y = 0.0
		if fwd.length() > 0.01 and fwd.normalized().dot(to / d) < SIGHT_COS:
			return false
	return _sees(pd, pl)


## Przyłapał kogoś na chowaniu do kieszeni: awantura, a po zleceniu przeliczy wszystko.
func _catch_pocketing(pd: Pedestrian, pl: Player, peer: int, tracker: LootTracker) -> void:
	tracker.server_catch(peer)
	_pocket_seen.clear()
	_stop(pd)
	_face(pd, pl.global_position)
	_hurt(12.0, "")
	_note("client_caught_theft")
	_act = ""
	_start_search(peer, tracker)
	var line: String = _pick_line("caught")
	if line != "":
		_say_line(ClientLines._capital(line), "angry", true, "caught")


# --- Rewizja i odwracanie uwagi --------------------------------------------------------------------

const SEARCH_MIN: float = 3.0       ## tyle najmniej ma się na oddanie fantów kumplowi [s]
const SEARCH_MAX: float = 15.0      ## tyle wytrzymuje pościg
const SEARCH_REACH: float = 2.4     ## z zapasem na stolik, który nie daje podejść bliżej
const SEARCH_LOST: float = 16.0     ## dalej = uciekł
## Zagadany słucha tyle sekund (z charakteru); każda następna pogawędka działa krócej.
const LISTEN: Dictionary = {"gadula": 16.0, "wyluz": 13.0, "pomocny": 11.0, "nerwus": 7.0, "pedant": 7.0, "sknera": 6.0}
const LISTEN_FADE: float = 0.7
const LISTEN_REST: float = 12.0     ## przerwa, zanim znowu da się zagadać

var _search_peer: int = 0
var _search_t: float = 0.0
## U wszystkich: komu teraz poświęca uwagę i jak długo jeszcze.
var _listen_t: float = 0.0
var _listen_to: int = 0
var _listen_n: int = 0
var _listen_rest: float = 0.0


func _start_search(peer: int, tracker: LootTracker) -> void:
	_search_peer = peer
	_search_t = 0.0
	_listen_t = 0.0
	tracker.server_alert("POCKET SEARCH! %s: pass the goods to a buddy or run for it!" % Net.get_player_name(peer), "CartoonRed")


## Goni przyłapanego i go przeszukuje. true = zajęty pościgiem.
func _do_search(pd: Pedestrian) -> bool:
	if _search_peer == 0:
		return false
	var pl := Net.get_player(_search_peer)
	var tracker := LootTracker.of(get_tree())
	if pl == null or tracker == null or where != 0:
		_search_peer = 0
		return false
	_search_t += THINK
	var d: float = pl.global_position.distance_to(pd.global_position)
	if _search_t >= SEARCH_MIN and d <= SEARCH_REACH:
		_stop(pd)
		_face(pd, pl.global_position)
		var names: PackedStringArray = tracker.server_confiscate(_search_peer, pd.global_position + pd.facing() * 0.6)
		if names.is_empty():
			tracker.caught = maxi(0, tracker.caught - 1)
			_set_mood(mood + 10.0)
			_say_event("search_empty", "normal", true)
			tracker.server_alert("Search over: nothing in the pockets. The client apologizes!", "CartoonGreen")
		else:
			_hurt(14.0, "")
			_say_event("search_found", "angry", true)
			tracker.server_alert("Search over: the client took back: %s" % ", ".join(names), "CartoonRed")
		_search_peer = 0
		return true
	if _search_t >= SEARCH_MAX or d > SEARCH_LOST:
		_hurt(6.0, "")
		_say_event("search_escaped", "angry", true)
		tracker.server_alert("%s is running from the search. The client will drop it... for now." % Net.get_player_name(_search_peer), "CartoonYellow")
		_search_peer = 0
		_stop(pd)
		return false
	hurry(THINK * 2.0)
	if d > 1.4:
		_go_to(pd, pl.global_position, 1.25)
	else:
		_stop(pd)
		_face(pd, pl.global_position)
	return true


func searched() -> int:
	return _search_peer


## Komuś wysypały się kieszenie (LootTracker.server_spill) - jeśli to widzi, jest awantura.
func on_spill(pl: Player, peer: int) -> void:
	var pd: Pedestrian = ped()
	var tracker := LootTracker.of(get_tree())
	if not _ready_host or where != 0 or pd == null or pl == null or tracker == null or _search_peer != 0 or not _notices(pd, pl, CATCH_DIST):
		return
	_catch_pocketing(pd, pl, peer, tracker)


func _distract(player: Player) -> void:
	if where != 0 or _search_peer != 0 or _listen_t > 0.0 or _listen_rest > 0.0 or mood < 20.0:
		return
	var seconds: float = maxf(3.0, float(LISTEN.get(trait_id, 9.0)) * pow(LISTEN_FADE, _listen_n))
	_listen_n += 1
	_listen_rest = seconds + LISTEN_REST
	_send("_rpc_listen", [player.get_multiplayer_authority(), seconds])


@rpc("authority", "call_local", "reliable")
func _rpc_listen(peer: int, seconds: float) -> void:
	_listen_to = peer
	_listen_t = seconds


## Stoi i słucha tego, kto go zagadał.
func _do_listen(pd: Pedestrian) -> bool:
	if _listen_t <= 0.0:
		return false
	var pl := Net.get_player(_listen_to)
	if pl == null or pl.global_position.distance_to(pd.global_position) > 5.0:
		_send("_rpc_listen", [0, 0.0])
		return false
	_stop(pd)
	_face(pd, pl.global_position)
	return true


## Dla HUD-a (u każdego): 0 nie ma go tu, 1 nie widzi, 2 blisko, 3 widzi gracza, 4 zagadany.
func watch_level(pl: Player) -> int:
	var pd: Pedestrian = ped()
	if where != 0 or pd == null or not pd.is_standing():
		return 0 if where != 0 or pd == null else 1
	if _notices(pd, pl, CATCH_DIST):
		return 3
	if _listen_t > 0.0 and _listen_to != pl.get_multiplayer_authority():
		return 4
	return 2 if pl.global_position.distance_to(pd.global_position) < 6.0 else 1


func listen_left() -> float:
	return _listen_t


## Konkurencja pod domem (RivalCrew): podjechali, wynoszą pierwszą rzecz, uciekli z łupem, pogonieni.
func on_rivals(event: String, item: String = "") -> void:
	if not _ready_host or where < 0:
		return
	if event == "rivals_beaten":
		_set_mood(mood + 14.0)
	_say_event(event, "happy" if event == "rivals_beaten" else "angry", true, item)


func _on_damage(peer_id: int, item_name: String, loss: int) -> void:
	if peer_id == Ledger.RIVAL:
		_hurt(8.0, "")
		return
	if not _ready_host or where < 0:
		if peer_id == Ledger.THIEF:
			_hurt(10.0, "")
		return
	if peer_id == Ledger.THIEF:
		_hurt(10.0, "")
		_say_event("stolen", "angry", true, item_name)
		return
	var k: float = 1.5 if trait_id == "pedant" else 1.0
	# Ile to dla niego dużo, zależy od wartości całego mienia (12 zł / 120 zł przy 4400 zł).
	var session := get_parent() as JobSession
	var point: float = maxf(12.0, JobCatalog.cargo_value(session.job) * 0.0027 if session != null else 0.0)
	_hurt(clampf(float(loss) / point, 1.0, 12.0) * k, "")
	if butler != null:
		butler.startle(loss >= point * 10.0)
	# Komentuje tylko to, co widział (blisko niego albo duża strata).
	var pd: Pedestrian = ped()
	var near: bool = pd != null and _players_here().any(func(pl: Player) -> bool:
		return pl.global_position.distance_to(pd.global_position) < 12.0)
	if not near and loss < point * 12.0:
		return
	if loss >= point * 10.0:
		_say_event("damage_big", "angry", true, item_name)
	else:
		_say_event("damage_small", "angry" if trait_id in ["nerwus", "pedant", "sknera"] else "normal", false, item_name)


## Emotka gracza (Emotes.start - u wszystkich; tu tylko host i tylko blisko klienta).
func on_emote(player: Player, id: String) -> void:
	if not multiplayer.is_server() or not _ready_host:
		return
	var pd: Pedestrian = ped()
	if pd == null or player == null or player.global_position.distance_to(pd.global_position) > 9.0:
		return
	var inside: bool = _nav() != null and _nav().is_inside(player.global_position)
	var delta: float = {"pee": -14.0, "fart": -5.0, "nap": -6.0, "beer": -3.0, "smoke": -2.0 if not inside else -5.0,
			"boss": -1.0, "cash": 1.0, "nose": -2.0, "wave": 1.0, "dance": 1.0}.get(id, 0.0)
	match trait_id:
		"gadula":
			if id == "beer":
				delta = 4.0
			elif id == "fart":
				delta = 1.0
		"wyluz":
			if id in ["beer", "smoke", "nap"]:
				delta = 1.0
		"sknera":
			if id == "cash":
				delta = 8.0
		"nerwus":
			if id in ["nap", "boss"]:
				delta *= 2.0
			elif id == "dance":
				delta = -3.0
	var key: String = "emote_" + id
	if delta >= 0.0:
		_set_mood(mood + delta)
		_say_event(key + "_ok", "happy", true)
	else:
		_hurt(-delta, "")
		_say_event(key, "angry" if delta <= -5.0 else "normal", true)
	_note("client_saw_" + id)


## Gracz zagadał do klienta (E - PedTalk): opowieść, zwykła kwestia albo burknięcie, gdy jest wściekły.
func on_talk(player: Player, _what: String) -> void:
	var pd: Pedestrian = ped()
	if not _ready_host or pd == null or player == null or player.global_position.distance_to(pd.global_position) > 5.0:
		return
	_distract(player)
	if butler != null:
		butler.wake()
	if _say_t > 0.0:
		return
	_face(pd, player.global_position)
	if mood < 30.0:
		_say_event("angry_idle", "angry", true)
	elif mood < STORY_MOOD or not _story.is_empty() or _rng.randf() < 0.4 or not _start_story():
		_say_event("happy_idle" if mood >= 85.0 and _rng.randf() < 0.3 else "idle", "normal", true)


func _hurt(amount: float, line: String) -> void:
	_set_mood(mood - amount * float(info.get("anger", 1.0)))
	if line != "":
		_say_line(line, "angry")


func _set_mood(m: float) -> void:
	var old_word: String = mood_word(mood)
	mood = clampf(m, 0.0, 100.0)
	mood_changed.emit()
	if mood_word(mood) != old_word and multiplayer.is_server():
		_set_gesture("fist" if mood < 25.0 else _gest_base)
		if butler != null and mood < 25.0:
			butler.short_out()


func _note(event: String) -> void:
	tally[event] = int(tally.get(event, 0)) + 1
	var session := get_parent() as JobSession
	if session != null:
		session.note(event)


# --- Przeprowadzka klienta ----------------------------------------------------------------------

func _maybe_move_house(pd: Pedestrian, session: JobSession) -> bool:
	if where != 0 or session == null or houses.size() < 2 or houses[1] == null:
		return false
	if _help_phase == 3:
		return false
	var nav: HouseNav = _nav()
	var anyone_here: bool = false
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl != null and pl.global_position.distance_to(nav.house.global_position) < AWAY_DIST:
			anyone_here = true
	_away_t = 0.0 if anyone_here else _away_t + THINK
	var share: float = float(session.delivered_count) / maxf(float(session.total_count), 1.0)
	if share < MOVE_SHARE and not (session.delivered_count > 0 and _away_t > AWAY_TIME):
		return false
	_say_event("taxi", "normal", true)
	_help_drop(pd, false)
	if butler != null:
		butler.reset()
	_manager.despawn(ped_id)
	where = -1
	_taxi_t = TAXI_TIME
	_send("_rpc_where", [where])
	return true


func _arrive_destination() -> void:
	where = 1
	var nav: HouseNav = _nav_for(1)
	_walk.moving = false
	_act = ""
	_greeted = true  # "jestem!" zamiast drugiego powitania
	# Wysiada z taksówki na chodniku przed domem i idzie do środka.
	var curb: Vector3 = nav.closest(nav.house.global_transform * Vector3(_rng.randf_range(-2.0, 2.0), 0.2,
			-JobHouse.LOT_SIZE.y * 0.5 - HouseNav.FRONT + 0.6))
	var to: Vector3 = nav.house.global_position - curb
	_spawn_at(curb, atan2(-to.x, -to.z))
	_send("_rpc_where", [where])
	var pd: Pedestrian = ped()
	if pd != null:
		_go_to(pd, _start_spot(nav), 1.0)
	_say_event("arrive", "normal", true)


# --- Kwestie -------------------------------------------------------------------------------------

func _say_event(key: String, tone: String, important: bool, item: String = "") -> void:
	if not important and _say_t > 0.0:
		return
	if important and _say_t > SAY_GAP - 1.2:
		return  # przed chwilą coś mówił - nie przerywa sam sobie
	if not important and not _anyone_sees():
		return  # drobiazgi mówi tylko do kogoś, kogo widzi (nie przez ścianę)
	var line: String = _pick_line(key)
	if line == "":
		return
	_say_line(ClientLines._capital(ClientLines.fill(line, item)), tone, important, key)


## Kwestia: według wyglądu i nastroju (kark/ziomek), charakteru albo wspólna.
func _pick_line(key: String) -> String:
	var variant: int = int(client.get("variant", 0))
	var own: Dictionary = ClientLines.BY_TRAIT.get(trait_id, {})
	var pool: Array = own.get(key, [])
	var voiced: Array = ClientLines.voice_lines(variant, key, mood)
	var common: Array = ClientLines.COMMON.get(key, [])
	# Kto ma dużo swoich kwestii (babcia, szef, taryfiarz, turysta, Janusz, influencerka), mówi nimi częściej niż wspólnymi.
	var voiced_chance: float = VOICED[clampi(variant, 0, VOICED.size() - 1)]
	if not voiced.is_empty() and (pool.is_empty() or _rng.randf() < voiced_chance):
		pool = voiced
	elif pool.is_empty() or (not common.is_empty() and _rng.randf() < 0.35):
		if not common.is_empty():
			pool = common
	if pool.is_empty():
		return ""
	# Bez powtórek z ostatnich kwestii (z krótkiej puli - trudno, byle nie dwa razy to samo pod rząd).
	var line: String = ""
	for i in 8:
		line = pool[_rng.randi_range(0, pool.size() - 1)]
		if not _said.has(line):
			break
	_said.erase(line)
	_said.append(line)
	if _said.size() > SAID_MAX:
		_said.pop_front()
	if ClientLines.is_female(variant) and not is_same(pool, voiced):
		line = ClientLines.feminine(line)
	return _own_tongue(ClientLines.voice(line, variant, _rng, mood))


## Żulowi plącze się język, tak samo jak na ulicy (PedSocial).
func _own_tongue(line: String) -> String:
	return ClientLines.slur(line, _rng) if int(client.get("variant", 0)) == ClientLines.ZUL else line


## Wg wyglądu (Pedestrian.VARIANTS): jak często mówi po swojemu i jak chętnie opowiada (turysta - bez przerwy).
const VOICED: Array[float] = [0.4, 0.4, 0.7, 0.4, 0.4, 0.55, 0.7, 0.7, 0.75, 0.75, 0.7, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8, 0.92, 0.85, 0.85, 0.85, 0.85, 0.85]
const STORY: Array[float] = [0.12, 0.22, 0.3, 0.25, 0.2, 0.25, 0.18, 0.28, 0.45, 0.3, 0.32, 0.36, 0.34, 0.4, 0.38, 0.4, 0.4, 0.4, 0.42, 0.4, 0.4, 0.45, 0.42, 0.4]


func _story_chance() -> float:
	if trait_id == "gadula":
		return maxf(0.35, STORY[clampi(int(client.get("variant", 0)), 0, STORY.size() - 1)])
	return STORY[clampi(int(client.get("variant", 0)), 0, STORY.size() - 1)]


## Zaczyna opowieść (kark - z pierdla, ziomek - z osiedla, babcia - z PRL-u, grubas - grill i dieta,
## nerd - gry, figurki i mama, Tonya - LA i Zbyszek, szef - Brooklyn i mama, taryfiarz - kursy,
## turysta - o wszystkim, Janusz - firma, Mietek i siostrzeniec,
## influ - Kamil, współprace i mops Bogdan, gaduła - jeszcze swoje). Bez powtórek.
func _start_story() -> bool:
	var variant: int = clampi(int(client.get("variant", 0)), 0, ClientLines.STORY_KEYS.size() - 1)
	var keys: Array[String] = [ClientLines.STORY_KEYS[variant]]
	if trait_id == "gadula":
		keys.append("gadula")
	var fresh: Array = []
	for k: String in keys:
		var list: Array = ClientLines.STORIES.get(k, [])
		for i in list.size():
			if not _told.has("%s%d" % [k, i]):
				fresh.append([k, i])
	if fresh.is_empty():
		return false
	var pick: Array = fresh[_rng.randi_range(0, fresh.size() - 1)]
	_told["%s%d" % pick] = true
	_story = (ClientLines.STORIES[pick[0]][pick[1]] as Array).duplicate()
	if pick[0] == "gadula" and ClientLines.is_female(variant):  # wspólna - swoje są już po żeńsku
		_story = _story.map(ClientLines.feminine)
	_story_cd = 22.0 if trait_id == "gadula" or variant == ClientLines.TURYSTA else 40.0
	_story_next()
	return true


## Kolejny dymek opowieści - tylko komuś, kto go widzi (gracz wyszedł - urywa).
func _story_next() -> void:
	if mood < STORY_MOOD - 10.0 or not _anyone_sees():
		_story.clear()
		return
	var line: String = _story.pop_front()
	_say_line(_own_tongue(ClientLines._capital(line)), "happy" if mood >= 70.0 else "normal", false, "story")
	_say_t += 0.8  # chwila na przeczytanie przed ciągiem dalszym


func _say_line(text: String, tone: String, _important: bool = false, kind: String = "") -> void:
	_say_t = SAY_GAP + text.length() * 0.03
	_send("_rpc_say", [text, tone])
	_talk_g = _talk_clip(tone, kind)
	_talk_t = maxf(2.5, _say_t - 0.5)
	_set_gesture(_gest_base)


## Jak gada (animacja): wkurzony - kłóci się, przy grubej sprawie tupie; zadowolony - kiwa
## głową; opowieści - z pasją; nerwus - z ręką na biodrze.
func _talk_clip(tone: String, kind: String) -> String:
	if tone == "angry" and kind == "caught":
		return "stomp"
	if tone == "angry" and kind in ["damage_big", "knocked", "stolen", "late", "rivals_escaped"] and mood < 45.0:
		return "stomp"
	if tone == "angry" or mood < ClientLines.MID_FROM:
		return "angry"
	if kind == "story":
		if (trait_id == "gadula" or int(client.get("variant", 0)) >= 1) and _rng.randf() < 0.5:
			return "talk_passion"
		return ["talk_open", "talk_right", "chat"][_rng.randi_range(0, 2)]
	if tone == "happy" and (kind in ["placed", "happy_idle", "help_done"] or kind.ends_with("_ok")):
		return "agree"
	if trait_id == "nerwus" and _rng.randf() < 0.6:
		return "hip"
	return ["chat", "talk_open", "talk_right"][_rng.randi_range(0, 2)]


# --- Sieć (u wszystkich) -------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rpc_setup(id: int, w: int) -> void:
	ped_id = id
	where = w


@rpc("authority", "call_remote", "reliable")
func _rpc_where(w: int) -> void:
	where = w


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_mood(m: float) -> void:
	mood = m
	mood_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_say(text: String, tone: String) -> void:
	if int(client.get("variant", 0)) == ClientLines.INFLU and where == 0:
		get_tree().call_group("live", "react", "star")   # u siebie w willi jest na żywo
	if _bubble != null:
		_bubble.ped = ped()
		_bubble.say(text, tone)


@rpc("authority", "call_remote", "reliable")
func _rpc_gesture(g: String) -> void:
	_gesture = g
	var pd: Pedestrian = ped()
	if pd != null:
		pd.gesture = g


## Kamerdynerowi odpadła dłoń (leży w `at`) albo wróciła na nadgarstek.
@rpc("authority", "call_local", "reliable")
func _rpc_hand(off: bool, at: Vector3, yaw: float) -> void:
	_hand_lies = [at, yaw] if off else []
	var pd: Pedestrian = ped()
	if pd == null or pd.butler == null:
		return
	if off:
		pd.butler.drop_hand(at, yaw)
	else:
		pd.butler.take_hand()


@rpc("authority", "call_remote", "reliable")
func _rpc_carry(id: int, item_path: NodePath) -> void:
	var m: PedestrianManager = PedestrianManager.instance
	var pd: Pedestrian = m.peds.get(id) if m != null else null
	var it := get_node_or_null(item_path) as Grabbable
	if it != null and pd != null:
		it.set_carrier(pd)


@rpc("authority", "call_remote", "reliable")
func _rpc_drop(_id: int, item_path: NodePath) -> void:
	var it := get_node_or_null(item_path) as Grabbable
	if it != null:
		it.set_carrier(null)
