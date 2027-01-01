class_name HomeOwner
extends Node
## Domownik w okradanym domu ("World/Job/Owner<i>"). Śpi na swoim łóżku (a łóżko można wynieść razem z nim), słyszy hałas,
## przewraca się na bok, wstaje z latarką, szuka, pyta, goni kapciem i dzwoni po policję. Myśli host, reszta dostaje pieszego
## (Pedestrian), stan i odzywki.
##
##   SLEEP -> (hałas) STIR mruczy przez sen -> LOOK idzie tam, gdzie coś usłyszał -> BACK wraca do łóżka i zasypia
##   zobaczył kogoś bez kominiarki: ASK "a wy co tu robicie?!" - dobra wymówka (PedTalk) = BACK, zła = CHASE
##   zobaczył kominiarkę, zniknęło mu pół domu albo ma dość gonienia: CALL - kilka sekund na przeszkodzenie, potem jedzie policja

enum { WAIT, SLEEP, STIR, LOOK, ASK, CHASE, CALL, BACK, PATROL }

const ID_BASE: int = 3_000_000
const THINK: float = 0.2
const STIR_AT: float = 0.34
const WAKE_AT: float = 0.70
const DECAY: float = 0.022            ## na sekundę
const GAIN: float = 1.9               ## ogólna czułość słuchu
const SIGHT: float = 9.5              ## widzi oświetlonego
const SIGHT_DARK: float = 3.0         ## ...a w ciemności
const SIGHT_COS: float = 0.42
const NOTICE: float = 0.55            ## [s] patrzenia, zanim zrozumie, co widzi
const ASK_TIME: float = 9.0
const CHASE_SPEED: float = 3.5        ## [m/s]: szybciej niż w kucki, wolniej niż sprint
const CHASE_TIME: float = 14.0
const SLAP_REACH: float = 1.25
const CALL_TIME: float = 7.0
const MISSING_MAX: int = 3
const MAX_BLUFFS: int = 2

const LINES: Dictionary = {
	"morning": ["The alarm... Is it six already?", "Rise and shine! Coffee, stretches, and... why's it so empty in here?", "Harold, turn that off! Harold?"],
	"stir": ["mmm... Harold, stop it...", "...five more minutes...", "...who moved the wardrobe...", "...no, I didn't order a couch...", "...mrrr... pork chops..."],
	"wake": ["Who's there?!", "What was that?!", "Hello?! Is somebody there?", "Is it that cat again?", "Harold, is that you?!"],
	"look": ["Come out, I can hear you!", "I have a slipper, and I'm not afraid to use it!", "Not on my freshly mopped floor!", "If that's a mouse, it's a very big one..."],
	"nothing": ["I'm hearing things...", "The pipes. It's definitely the pipes.", "Getting old's no fun. Back to bed.", "It's the cat. Except I don't have a cat."],
	"missing": ["Wait a minute... where's the {item}?!", "There was a {item} right here! Yesterday!", "The {item}! Did it walk out by itself?!"],
	"ask": ["WHAT ARE YOU DOING HERE?! At this hour?!", "Gentlemen?! Who let you in?!", "Why are there people in hard hats walking around my house?!"],
	"believe": ["Ohhh... that's all right, then. Just keep it down.", "Oh, it's you. Close the door behind you.", "Of course. Take the trash out on your way.", "All right, all right... good night..."],
	"doubt": ["Suuure. And I'm the Queen of England! THIEVES!", "A likely story! HELP, THEY'RE ROBBING ME!", "You can't fool me! Where's my slipper?!"],
	"chase": ["THIEVES!", "Leave that alone, you scoundrel!", "You're getting the slipper!", "Come back here!", "I'll teach you to move furniture at night!"],
	"slap": ["Take that!", "And another one!", "That's for the couch!", "Social Security, right in the back of the head!"],
	"call": ["Hello, police?! I'm being robbed! Yes, in HARD HATS!", "Police? They're... they're carrying out my house!"],
	"called": ["They're on their way! Now you'll be sorry!", "The police will be here in a minute! Shall I make you some tea for the station?!"],
	"cut": ["Hello? HELLO?! It's dead... NEIGHBORS! HELP!", "There's no signal?! HEEELP!"],
	"stop_call": ["Give me back that phone!", "A person can't even make a call!"],
}

var session: HeistSession
var index: int = 0
var info: Dictionary = {}

## U wszystkich.
var state: int = WAIT
var ped_id: int = -1
var asked: int = 0                    ## kogo pyta (peer)
var timer: float = 0.0                ## ile zostało w ASK / CALL
var bed: Grabbable

## Host.
var alert: float = 0.0
var nerves: float = 0.0               ## każda pobudka = lżejszy sen
var bluffs: int = 0
var used: Dictionary = {}
var missing: Dictionary = {}
var called: bool = false
var up: bool = false                  ## świt: już nie wraca do łóżka
var _walk := NavWalker.new()
var _think: float = 0.0
var _seen: Dictionary = {}
var _where: Vector3
var _t: float = 0.0
var _lost: float = 0.0
var _path_t: float = 0.0
var _slap_cd: float = 0.0
var _say_cd: float = 0.0
var _stops: int = 0
var _homes: Dictionary = {}           ## mebel -> gdzie stał
var _look_step: int = 0
var _post: int = 0

var _bubble: ClientBubble
var _cap: Node3D
var _torch: SpotLight3D
var _torch_node: Node3D
var _slipper: Node3D
var _snore: AudioStreamPlayer3D
var _zzz: Label3D
var _blanket: Node3D
var _snore_t: float = 0.0
var _swing: float = 0.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_bubble = ClientBubble.new()
	_bubble.who = String(info["name"])
	_bubble.tint = Color(1.0, 0.85, 0.5)
	_bubble.show_face = false
	layer.add_child(_bubble)
	bed = _find_bed()
	if multiplayer.is_server():
		add_to_group("heist_talk")


func _exit_tree() -> void:
	var m := PedestrianManager.instance
	if multiplayer.is_server() and ped_id >= 0 and m != null and is_instance_valid(m):
		m.despawn(ped_id)


func ped() -> Pedestrian:
	var m := PedestrianManager.instance
	return m.peds.get(ped_id) as Pedestrian if m != null and ped_id >= 0 else null


func _find_bed() -> Grabbable:
	for it: Grabbable in session.house.items:
		if String(info.get("bed", "")) != "" and String(it.name) == String(info["bed"]):
			return it
		if String(info.get("bed", "")) == "" and info.has("sofa") and String(it.get_meta("kind", "")) == String(info["sofa"]):
			return it
	return null


## Jak leży na łóżku: na plecach, głową przy wezgłowiu (łóżko: -Z, kanapa: +X). Układ łóżka, początek = stopy.
func _rest_pose() -> Transform3D:
	var half: Vector3 = bed.size * 0.5
	var tall: float = 1.35
	if String(info.get("bed", "")) == "":
		var top: float = -half.y + 0.47
		return Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), Vector3(-tall * 0.5, top + 0.12, 0.06))
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)), Vector3(0.0 if half.x < 0.6 else -0.27, -half.y + 0.50, tall * 0.5 - 0.10))


# --- Host: początek i sen ----------------------------------------------------------------------------

func host_start() -> void:
	var m := PedestrianManager.instance
	ped_id = ID_BASE + index * 1000
	while Pedestrian.variant_for(ped_id) != int(info["variant"]):
		ped_id += 1
	for it: Grabbable in session.house.items:
		if it.loot == "" and it.mass >= 12.0 and it.value >= 200.0:
			_homes[it] = it.global_position
	var at: Vector3 = _side_of_bed() if bed != null else session.nav.random_point(true)
	var pd: Pedestrian = m.spawn_special(ped_id, at, 0.0)
	pd.speed_base = Pedestrian.WALK_SPEED * pd.pace()
	pd.side = 0.0
	_walk.nav = session.nav
	_walk.stop(pd)
	_go(PATROL if info.has("post") else SLEEP)


## Miejsce obok łóżka, z którego da się wyjść z pokoju (siatka ma też wysepki pod meblami i na nich).
func _side_of_bed() -> Vector3:
	var half: Vector3 = bed.size * 0.5
	var floor_y: float = bed.global_position.y - half.y + 0.1
	var out: Vector3 = session.nav.closest((session.house.find_child(String((session.target["doors"] as Array)[0]), true, false) as Node3D).global_position)
	var best: Vector3 = session.nav.closest(bed.global_position)
	var bd: float = INF
	for ring: float in [0.45, 0.8, 1.3]:
		for side: Vector3 in [Vector3(1, 0, 0.3), Vector3(-1, 0, 0.3), Vector3(1, 0, 0.8), Vector3(-1, 0, 0.8), Vector3(0, 0, 1), Vector3(0.6, 0, 1), Vector3(-0.6, 0, 1), Vector3(1, 0, -0.5), Vector3(-1, 0, -0.5), Vector3(0, 0, -1)]:
			var p: Vector3 = bed.global_transform * (side * Vector3(half.x, 0, half.z) + side.sign() * ring * Vector3(float(absf(side.x) == 1.0), 0, float(absf(side.z) == 1.0)))
			p.y = floor_y
			var q: Vector3 = session.nav.closest(p)
			var l: Vector3 = bed.global_transform.affine_inverse() * q
			if absf(q.y - floor_y) > 0.6 or absf(l.x) < half.x + 0.12 and absf(l.z) < half.z + 0.12:
				continue
			var d: float = q.distance_to(p) + ring * 0.5
			if d < bd and session.nav.path_length(q, out) < INF:
				bd = d
				best = q
		if bd < 0.7:
			break
	return best


func _go(s: int, seconds: float = 0.0, who: int = 0) -> void:
	_t = 0.0
	_lost = 0.0
	var args: Array = [s, ped_id, seconds, who]
	session_send("_rpc_state", args)


func session_send(method: String, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)


## Host: gość dopiero teraz ma u siebie ten dom.
func catch_up(peer: int) -> void:
	if ped_id >= 0:
		_rpc_state.rpc_id(peer, state, ped_id, timer, asked)


@rpc("authority", "call_local", "reliable")
func _rpc_state(s: int, id: int, seconds: float, who: int) -> void:
	state = s
	ped_id = id
	timer = seconds
	asked = who


func sleeping() -> bool:
	return state == SLEEP or state == STIR


func say(key: String, item: String = "", gap: float = 0.0) -> void:
	if gap > 0.0 and _say_cd > 0.0:
		return
	_say_cd = maxf(gap, 2.0)
	var pool: Array = LINES[key]
	session_send("_rpc_say", [ClientLines.fill(String(pool[randi() % pool.size()]), item), "normal" if key in ["stir", "nothing", "believe"] else "angry"])


@rpc("authority", "call_local", "reliable")
func _rpc_say(text: String, tone: String) -> void:
	_bubble.ped = ped()
	_bubble.say(text, tone)


# --- Słuch ---------------------------------------------------------------------------------------------

## Ile z tego hałasu dotarło (dopisane do czujności).
func hear(at: Vector3, loud: float, why: String) -> float:
	var pd: Pedestrian = ped()
	if pd == null or state == WAIT or called and state != LOOK:
		return 0.0
	var ear: Vector3 = pd.global_position + Vector3.UP * (0.4 if sleeping() else 1.4)
	var d: float = ear.distance_to(at)
	var reach: float = 5.0 + 20.0 * sqrt(loud)
	var k: float = pow(clampf(1.0 - d / reach, 0.0, 1.0), 1.2) * float(info["ears"]) * (1.0 + nerves)
	if absf(ear.y - at.y) > 1.9:
		k *= 0.45
	elif d > 1.5:
		var q := PhysicsRayQueryParameters3D.create(ear, at + Vector3.UP * 0.2, 1)
		if not pd.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			k *= 0.62
	if sleeping():
		k *= lerpf(0.8, 1.1, session.late())      # nad ranem śpi lżej
	var got: float = loud * k * GAIN
	if got <= 0.004:
		return 0.0
	alert = minf(1.0, alert + got)
	if got > 0.02 or state == LOOK:
		_where = at
		if state == LOOK and got > 0.03 and why != "tupanie":
			_look_step = 0
			_walk.go_to(pd, at, 1.35)
	return got


func shown_alert() -> float:
	match state:
		LOOK, PATROL:
			return maxf(alert, 0.72)
		ASK:
			return 0.88
		CHASE, CALL:
			return 1.0
	return alert


# --- Co klatkę ------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if timer > 0.0:
		timer = maxf(0.0, timer - delta)
	if not multiplayer.is_server() or state == WAIT:
		return
	var pd: Pedestrian = ped()
	if pd == null:
		return
	_t += delta
	_say_cd -= delta
	_slap_cd -= delta
	_path_t -= delta
	alert = maxf(0.0, alert - DECAY * delta)
	if sleeping():
		_watch_bed(pd)
	else:
		_walk.nav = session.nav
		_walk.steer(pd, delta)
	_think -= delta
	if _think > 0.0:
		return
	_think = THINK
	match state:
		SLEEP, STIR:
			_do_sleep(pd)
		LOOK:
			_do_look(pd)
		PATROL:
			_do_patrol(pd)
		ASK:
			_do_ask(pd)
		CHASE:
			_do_chase(pd)
		CALL:
			_do_call(pd)
		BACK:
			_do_back(pd)


## Łóżko niosą z nim w środku: byle równo. Przechylone za mocno - wypada i się budzi.
func _watch_bed(pd: Pedestrian) -> void:
	if bed == null or not is_instance_valid(bed) or bed._destroyed or bed.global_basis.y.y < 0.62:
		alert = 1.0
		_where = pd.global_position
		_wake(pd)


func _do_sleep(pd: Pedestrian) -> void:
	if alert >= WAKE_AT:
		_wake(pd)
	elif state == SLEEP and alert >= STIR_AT:
		_go(STIR)
		say("stir")
	elif state == STIR and alert < STIR_AT * 0.6:
		_go(SLEEP)


## Wstając i kładąc się nie rozbija własnych mebli: rzeczy przy łóżku na chwilę go nie czują.
func _spare(pd: Pedestrian, at: Vector3) -> void:
	var near: Array = []        # własna lista: silnik pytany o wyjątki zgłasza błąd za każdą rzecz, która w międzyczasie się rozbiła
	for it: Variant in session.house.items:
		if is_instance_valid(it) and (it as Grabbable).global_position.distance_to(at) < 3.0:
			pd.add_collision_exception_with(it)
			(it as Grabbable).add_collision_exception_with(pd)
			near.append(it)
	var ref: WeakRef = weakref(pd)
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		var who := ref.get_ref() as Pedestrian
		if who == null:
			return
		for it: Variant in near:
			if is_instance_valid(it):
				who.remove_collision_exception_with(it)
				(it as Grabbable).remove_collision_exception_with(who))


func _wake(pd: Pedestrian) -> void:
	nerves += 0.15
	session.note("woken")
	var at: Vector3 = _side_of_bed() if bed != null and is_instance_valid(bed) else session.nav.closest(pd.global_position)
	if bed != null and is_instance_valid(bed) and at.distance_to(bed.global_position) > 3.0:
		at = pd.ground_at(bed.global_position + Vector3.UP) * Vector3.UP + Vector3(bed.global_position.x + 1.2, 0, bed.global_position.z)   # obudzony na ulicy
	_look_step = 0
	alert = 0.5
	_go(LOOK)
	_spare(pd, at)
	pd.rest(null)            # od razu, bo leżący wraca co klatkę na łóżko
	pd.global_position = at
	pd._ground_y = at.y
	pd.vel = Vector3.ZERO
	_walk.stop(pd)
	say("wake")
	_walk.go_to(pd, _where, 1.35)


## Świt: budzik postawił go na nogi i już się nie położy. Kto śpi w waszym busie, śpi dalej.
func server_morning() -> void:
	var pd: Pedestrian = ped()
	if pd == null or state == WAIT or bed != null and is_instance_valid(bed) and session._is_ours(bed.global_position):
		return
	up = true
	if sleeping():
		_where = session.nav.random_point(true)
		_wake(pd)
		say("morning")


## Idzie do hałasu, rozgląda się, zagląda w jeszcze jedno miejsce i wraca.
func _do_look(pd: Pedestrian) -> void:
	_walk.open_doors(pd)
	if _spot_someone(pd) or _miss_something(pd):
		return
	if _walk.moving and _t < 25.0:
		return
	if _look_step < 6:
		_look_step += 1
		var a: float = _look_step * 1.1
		pd.face_target = pd.global_position + Vector3(sin(a), 0, cos(a)) * 3.0
		pd.face_on = true
		if _look_step == 2:
			say("look", "", 5.0)
	elif _look_step == 6:
		_look_step = 7
		_t = 0.0
		_walk.go_to(pd, session.nav.random_point(true), 1.2)
	elif _look_step == 7:
		_look_step = 8
		say("nothing")
		alert = 0.18
		_go(BACK if bed != null and not up else PATROL)


## Stróż: chodzi od punktu do punktu.
func _do_patrol(pd: Pedestrian) -> void:
	_walk.open_doors(pd)
	if _spot_someone(pd) or _miss_something(pd):
		return
	if alert >= WAKE_AT * 0.7:
		alert = 0.4
		_look_step = 0
		_go(LOOK)
		say("wake")
		_walk.go_to(pd, _where, 1.35)
		return
	if not _walk.moving and _t > 3.5:
		_t = 0.0
		var posts: Array = info.get("post", [])
		if posts.is_empty():            # nie ma już gdzie spać (łóżko wyniesione) - krąży po domu
			_walk.go_to(pd, session.nav.random_point(true), 1.0)
			return
		_post = (_post + 1) % posts.size()
		_walk.go_to(pd, session.house.to_global(Vector3(posts[_post][0], posts[_post][1], posts[_post][2])), 1.0)


# --- Wzrok -----------------------------------------------------------------------------------------------------

## Czy w tym miejscu pali się lampa.
func _lit(p: Vector3) -> bool:
	for node: Node in session.house.find_children("Lampa*", "OmniLight3D", true, false):
		var l := node as OmniLight3D
		if l.visible and l.light_energy > 0.2 and absf(l.global_position.y - p.y) < 3.4 and Vector2(l.global_position.x - p.x, l.global_position.z - p.z).length() < 4.6:
			return true
	return false


func sees(pd: Pedestrian, pl: Player) -> bool:
	if pl.gear.couch != null or pl.vehicle != null or session.cuffed.has(pl.get_multiplayer_authority()):
		return false      # kanapa jak kanapa
	var to: Vector3 = pl.global_position - pd.global_position
	var flat := Vector3(to.x, 0, to.z)
	var d: float = to.length()
	var bright: bool = pl.torch.on or _lit(pl.global_position)
	var ahead: float = pd.facing().dot(flat.normalized()) if flat.length() > 0.05 else 1.0
	if not bright and d < 7.5 and ahead > 0.86:
		bright = true     # sam na niego świeci
	var reach: float = SIGHT if bright else SIGHT_DARK
	if pl.net_height < 1.2:
		reach *= 0.62
	if d > reach or (d > 1.1 and ahead < SIGHT_COS):
		return false
	var from: Vector3 = pd.global_position + Vector3.UP * pd.head_height() * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, pl.global_position + Vector3.UP * pl.net_height * 0.75, 1 | 4)
	var hit: Dictionary = pd.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit["collider"] is Grabbable and (hit["collider"] as Grabbable).holders.has(pl.get_multiplayer_authority()))


## Najbliższy widziany gracz (po chwili patrzenia).
func _watched(pd: Pedestrian) -> Player:
	var best: Player = null
	var bd: float = INF
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl == null or not sees(pd, pl):
			_seen[peer] = maxf(0.0, float(_seen.get(peer, 0.0)) - THINK * 0.6)
			continue
		var d: float = pl.global_position.distance_to(pd.global_position)
		_seen[peer] = float(_seen.get(peer, 0.0)) + THINK * (2.5 if d < 2.5 else 1.0)
		if float(_seen[peer]) >= NOTICE and d < bd:
			bd = d
			best = pl
	return best


func _spot_someone(pd: Pedestrian) -> bool:
	var pl: Player = _watched(pd)
	if pl == null:
		return false
	var peer: int = pl.get_multiplayer_authority()
	session.note("seen")
	if pl.gear.wears("balaclava") or bluffs >= MAX_BLUFFS or called:
		_scream(pd)
		return true
	session._send("_rpc_face", [])
	_walk.stop(pd)
	pd.face_target = pl.global_position
	pd.face_on = true
	pd.gesture = "angry"
	say("ask")
	_go(ASK, ASK_TIME, peer)
	session.alert_all("%s wants to know what you're doing here! Walk up and make something up ([%s])." % [info["name"], Settings.event_text("interact")], "CartoonRed")
	return true


## Mebel, którego nie ma na miejscu.
func _miss_something(pd: Pedestrian) -> bool:
	for entry: Variant in _homes:
		if missing.has(entry):
			continue
		var home: Vector3 = _homes[entry]
		var gone: bool = not is_instance_valid(entry) or (entry as Grabbable).global_position.distance_to(home) > 2.5
		if not gone or home.distance_to(pd.global_position) > 3.6 or absf(home.y - pd.global_position.y) > 2.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(pd.global_position + Vector3.UP * 1.2, home + Vector3.UP * 0.2, 1)
		if not pd.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		missing[entry] = true
		alert = maxf(alert, 0.6)
		say("missing", (entry as Grabbable).item_name if is_instance_valid(entry) else "that thing")
		if missing.size() >= MISSING_MAX:
			_start_call(pd)
			return true
		return false
	return false


# --- Wymówka ----------------------------------------------------------------------------------------------------------

func _do_ask(pd: Pedestrian) -> void:
	var pl := Net.get_player(asked)
	pd.face_on = true
	if pl != null:
		pd.face_target = pl.global_position
	if pl == null or timer <= 0.0 or pl.global_position.distance_to(pd.global_position) > 11.0 or pl.gear.wears("balaclava"):
		say("doubt")
		_scream(pd)


## PedSocial: gracz wybrał wymówkę z koła.
func on_talk(who: Pedestrian, pl: Player, what: String) -> void:
	if who != ped() or state != ASK or pl == null:
		return
	var good: bool = what in (info["good"] as Array)
	var bad: bool = what in (info["bad"] as Array)
	var chance: float = 1.0 if good else (0.0 if bad else 0.45)
	if not good and not bad and what in ["przeprowadzka", "remont"] and pl.net_holding:
		chance = 0.75         # z szafą w rękach brzmi wiarygodniej
	if used.has(what) or not HeistCatalog.EXCUSES.has(what):
		chance = 0.0
	used[what] = true
	if randf() <= chance and chance > 0.0:
		bluffs += 1
		session.note("bluffed")
		say("believe")
		who.gesture = ""
		alert = 0.05
		_seen.clear()
		_go(BACK if bed != null and not up else PATROL)
		session.alert_all("%s bought it!" % info["name"], "CartoonGreen")
	else:
		say("doubt")
		_scream(who)


# --- Pościg i telefon ----------------------------------------------------------------------------------------------------

func _scream(pd: Pedestrian) -> void:
	pd.gesture = ""
	session.note("screamed")
	HeistSession.noise(pd.global_position + Vector3.UP, 0.9, "krzyk")
	_go(CHASE)
	_path_t = 0.0


func _do_chase(pd: Pedestrian) -> void:
	_walk.open_doors(pd)
	if not pd.is_standing():
		return
	var pl: Player = _nearest(pd)
	if pl == null:
		_lost += THINK
	else:
		_lost = 0.0
		_where = pl.global_position
		say("chase", "", 3.5)
		if pl.global_position.distance_to(pd.global_position) < SLAP_REACH and _slap_cd <= 0.0:
			_slap(pd, pl)
	if not called and (_t > CHASE_TIME or _lost > 3.5):
		_start_call(pd)
		return
	if called and _lost > 12.0 and not _walk.moving:
		_walk.go_to(pd, session.nav.random_point(true), 1.5)
		return
	if _path_t <= 0.0:
		_path_t = 0.4
		if not _walk.go_to(pd, _where, CHASE_SPEED * float(info["pace"]) / maxf(pd.speed_base, 0.2)):
			_lost += 0.5


func _nearest(pd: Pedestrian) -> Player:
	var best: Player = null
	var bd: float = 14.0
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl == null or pl.vehicle != null or pl.is_down() or session.cuffed.has(peer) or pl.gear.couch != null:
			continue
		var d: float = pl.global_position.distance_to(pd.global_position)
		if d < bd and session.nav.in_area(pl.global_position, 0.5) and (d < 2.0 or _clear(pd, pl)):
			bd = d
			best = pl
	return best


func _clear(pd: Pedestrian, pl: Player) -> bool:
	var q := PhysicsRayQueryParameters3D.create(pd.global_position + Vector3.UP * 1.2, pl.global_position + Vector3.UP, 1)
	return pd.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _slap(pd: Pedestrian, pl: Player) -> void:
	_slap_cd = 3.2
	var dir: Vector3 = (pl.global_position - pd.global_position)
	dir.y = 0.0
	pl.request_knockdown(dir.normalized() * 4.5 + Vector3.UP * 2.0, 1.8, 1.2)
	session.note("slapped")
	say("slap")
	session_send("_rpc_slap", [pl.global_position])


@rpc("authority", "call_local", "reliable")
func _rpc_slap(at: Vector3) -> void:
	GearFx.sound(get_tree(), "res://assets/audio/wlamanie/kapec.wav", at + Vector3.UP, 4.0)
	GearFx.word(get_tree(), "SMACK!", at + Vector3.UP * 1.5, Color(1.0, 0.75, 0.3))
	if _slipper != null:
		var tw := create_tween()
		_swing = -1.0
		tw.tween_property(self, "_swing", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _start_call(pd: Pedestrian) -> void:
	_walk.stop(pd)
	pd.gesture = "phone"
	say("call")
	_go(CALL, CALL_TIME)
	session.alert_all("%s is calling the police! Interrupt it (shove, or throw something)." % info["name"], "CartoonRed")


func _do_call(pd: Pedestrian) -> void:
	if not pd.is_standing():
		_stops += 1
		pd.gesture = ""
		say("stop_call")
		_go(CHASE)
		if _stops >= 3:
			_t = -20.0        # ma dość telefonów na dłużej
		return
	if timer > 0.0:
		return
	pd.gesture = ""
	called = true
	if session.phone_cut:
		say("cut")
		HeistSession.noise(pd.global_position, 1.0, "cry for help")
		session.police.server_call(HeistPolice.NEIGHBOUR_TIME)
	else:
		say("called")
		session.police.server_call()
	_go(CHASE)


func _do_back(pd: Pedestrian) -> void:
	_walk.open_doors(pd)
	if up:
		_go(PATROL)
		return
	if _miss_something(pd):
		return
	if bed == null or not is_instance_valid(bed) or bed._destroyed or (_homes.has(bed) and bed.global_position.distance_to(_homes[bed]) > 1.5):
		say("missing", "bed")
		_start_call(pd)
		return
	if _spot_someone(pd):
		return
	if not _walk.moving:
		var side: Vector3 = _side_of_bed()
		if pd.global_position.distance_to(side) < 1.0 or _t > 22.0:
			_walk.stop(pd)
			alert = minf(alert, 0.12)
			_spare(pd, pd.global_position)
			_go(SLEEP)
		else:
			_walk.go_to(pd, side, 1.0)


# --- Wygląd (u wszystkich) -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var pd: Pedestrian = ped()
	_bubble.ped = pd
	if pd == null:
		return
	if _torch_node == null:
		_dress(pd)
	var asleep: bool = sleeping() and bed != null and is_instance_valid(bed)
	if asleep:
		pd.rest(bed, _rest_pose())
	elif pd.rest_on != null:
		pd.rest(null)
	_blanket.visible = asleep
	if _cap != null and pd.variant == ClientLines.INFLU:
		_cap.visible = asleep         # to opaska na oczy, nie czapka
	_zzz.visible = asleep and state == SLEEP
	_torch.visible = not asleep and pd.is_standing()
	_torch_node.visible = _torch.visible
	_slipper.visible = state == CHASE and pd.is_standing()
	var yaw := Basis(Vector3.UP, pd.rotation.y)
	if not asleep:
		pd.hold_at[1] = Vector3(-0.17, 0.52, -0.25)
		pd.hold_pitch[1] = 0.45
		pd.hold_at[0] = Vector3(0.20, 0.98 + 0.34 * _swing, -0.10 + 0.30 * _swing) if _slipper.visible else null
		pd.hold_pitch[0] = 2.5 + 1.6 * _swing
		var hand: Transform3D = pd.grip(1)
		_torch_node.global_transform = Transform3D(yaw * Basis(Vector3.RIGHT, -0.10), hand.origin)
		_slipper.global_transform = pd.grip(0) * SLIPPER_GRIP
	else:
		var breath: float = sin(Time.get_ticks_msec() * 0.0016 + index)
		_blanket.global_transform = pd.global_transform * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0 + 0.04 * breath) * pd.size), Vector3.ZERO)
		var head: Vector3 = pd.global_transform * Vector3(0, 1.45, 0)
		var k: float = fmod(Time.get_ticks_msec() * 0.0004, 1.0)
		_zzz.global_position = head + Vector3.UP * (0.25 + 0.55 * k) + Vector3(sin(k * 9.0) * 0.08, 0, 0)
		_zzz.modulate.a = sin(k * PI)
		_zzz.outline_modulate.a = _zzz.modulate.a
		_snore.global_position = head
		_snore_t -= delta
		if state == SLEEP and _snore_t <= 0.0:
			_snore_t = randf_range(3.4, 4.4)
			_snore.pitch_scale = randf_range(0.92, 1.05) * (1.15 if int(info["variant"]) in Pedestrian.GRANNIES else 0.95)
			_snore.play()


## Kapeć w pięści: czubek (+Y modelu) od strony kciuka, podeszwa (-Z) w stronę palców.
const SLIPPER_GRIP := Transform3D(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0) * -1.0, Vector3.ZERO)


func _dress(pd: Pedestrian) -> void:
	_cap = wear_hat(pd, "szlafmyca")
	_torch_node = Node3D.new()
	add_child(_torch_node)
	var body: Node3D = _model("latarka")
	_torch_node.add_child(body)
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # inaczej zasłania własne światło
	_torch = Night.make_torch(1.0)
	_torch.position.z = -0.14
	_torch_node.add_child(_torch)
	_slipper = _model("kapec")
	add_child(_slipper)
	_blanket = _model("koldra_%s" % Pedestrian.VARIANTS[int(info["variant"])]["name"])
	add_child(_blanket)
	_snore = AudioStreamPlayer3D.new()
	_snore.stream = load("res://assets/audio/emotes/snore.wav")
	_snore.unit_size = 4.0
	_snore.max_distance = 22.0
	_snore.volume_db = 2.0
	add_child(_snore)
	_zzz = Label3D.new()
	_zzz.text = "Z z z"
	_zzz.font_size = 64
	_zzz.outline_size = 18
	_zzz.pixel_size = 0.0035
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.modulate = Color(0.75, 0.85, 1.0)
	add_child(_zzz)


## Czapki są uszyte na konkretną głowę (tools/furniture/heist.py), w układzie kości głowy z pozy spoczynkowej.
## "szlafmyca" -> szlafmyca_<postać>.glb (u influ: opaska na oczy); kto nie ma swojej (szef chodzi w kaszkiecie), śpi z gołą głową.


static func wear_hat(pd: Pedestrian, model_name: String) -> Node3D:
	var own: String = "%s_%s" % [model_name, Pedestrian.VARIANTS[pd.variant]["name"]]
	if ResourceLoader.exists("res://assets/models/wlamanie/%s.glb" % own):
		model_name = own
	elif model_name == "szlafmyca":
		return null
	var bone := BoneAttachment3D.new()
	bone.bone_name = "mixamorig_Head"
	pd.skeleton.add_child(bone)
	var hat: Node3D = _model(model_name)
	bone.add_child(hat)
	# Miara jest w metrach gry przy wzroście x1, a kość ma własny obrót i skalę.
	var rest: Basis = pd.skeleton.get_bone_global_rest(pd.skeleton.find_bone("mixamorig_Head")).basis
	hat.basis = rest.inverse() * Basis.from_scale(Vector3.ONE * pd.size / maxf(pd.skeleton.global_basis.get_scale().x, 0.0001))
	return hat


static func _model(model_name: String) -> Node3D:
	return (load("res://assets/models/wlamanie/%s.glb" % model_name) as PackedScene).instantiate()
