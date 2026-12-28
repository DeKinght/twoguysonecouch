class_name HeistStreet
extends Node
## Ulica podczas włamania ("World/Job/Street"): przechodnie, którzy widzą, jak ktoś przed domem dłubie przy zamku, chodzi
## w kominiarce albo wynosi meble, robią się podejrzliwi. Myśli host, reszta dostaje listę świadków (marks).
##
##   patrzy i idzie dalej ("?") -> przystaje i się dziwi -> dzwoni na policję ("!")
##   Zniknięcie mu z oczu studzi, zagadanie (E: koło z wymówkami i stówka na lody) załatwia sprawę od ręki, a popchnięty
##   nie dodzwoni się nigdzie. Co jakiś czas ktoś wraca nocą do domu akurat tą ulicą.

const TICK: float = 0.2
const SEE: float = 16.0
const AREA: float = 45.0              ## dalej od domu nikogo nie obchodzi, co niesiecie
const GLANCE_AT: float = 0.30
const STARE_AT: float = 0.55
const CALM_AT: float = 0.22
const COOL: float = 0.05              ## na sekundę, gdy nic nie widzi
const CALL_TIME: float = 8.0
const BRIBE: int = 100
const BRIBE_ID: String = "lapowka"
## Jak szybko rośnie podejrzliwość [na sekundę] z bliska i na widoku.
const RATES: Dictionary = {"mask": 0.26, "door": 0.15, "look": 0.13}
## Szansa, że przechodzień kupi bajkę (w kominiarce dużo mniejsza).
const EXCUSES: Dictionary = {"przeprowadzka": 0.7, "remont": 0.45, "gaz": 0.6, "rodzina": 0.5, "telewizja": 0.55, "sen": 0.1}

const LINES: Dictionary = {
	"look": ["Moving house at this hour?", "Hey, are you sure that's your couch?", "I know the people who live there. You're not them.", "What normal person carries a wardrobe in the middle of the night?",
			"You're carrying that awfully quietly. Movers always swear.", "Does the owner know their dresser's going out?"],
	"mask": ["A ski mask? It isn't even cold.", "Boys, the slopes are the other way.", "Why's that guy's face covered?!", "I think the costume party's over."],
	"door": ["Did you lose your keys or your conscience?", "That's not how you walk into your own house.", "Hello, the doorbell's on the right!", "Since when do you open a lock on your knees?"],
	"calm": ["Okay, I'm staying out of it.", "I'm probably seeing things.", "Not my wardrobe, not my circus.", "It's too late for puzzles. I'm going to bed."],
	"believe": ["Oh, good luck, then. From the legs, not the back!", "Uh-huh. Then I'm not saying anything.", "Night rate, huh? Have fun.", "Phew, and I was about to call somebody."],
	"doubt": ["Sure. And I'm the Queen of England.", "That's a weak story. Got a better one?", "Yeah. I'll get you some help right now. With sirens.", "Make up another one, I've got time."],
	"bribe": ["What couch? I don't see any couch.", "At this hour I'm asleep anyway.", "I didn't see anything. I'm not even wearing my glasses.", "For a hundred bucks I'll hold the door for you."],
	"call": ["Hello, police? Some people are carrying out an entire house!", "Good evening, I'd like to report a runaway couch.", "Hello? They're stealing a wardrobe! Send somebody with a strong back."],
	"called": ["They're on their way! Serves you right!", "All taken care of. Enjoy your evening in jail."],
}

enum { GLANCE = 1, STARE = 2, CALL = 3 }

var session: HeistSession

## U wszystkich: id przechodnia -> {level, left}
var marks: Dictionary = {}

## Host.
var bribes: int = 0                   ## wydane na lody (rozliczenie)
var _susp: Dictionary = {}            ## id -> 0..1
var _done: Dictionary = {}            ## z tymi już załatwione
var _told: Dictionary = {}            ## id -> użyte wymówki
var _tick: float = 0.0
var _walker_t: float = 30.0
var _coming: Dictionary = {}          ## id idących pod dom
var _warned: bool = false
var _rng := RandomNumberGenerator.new()

var _signs: Dictionary = {}           ## id -> Label3D


func _ready() -> void:
	_rng.randomize()


func _physics_process(delta: float) -> void:
	for id: int in marks:
		marks[id]["left"] = maxf(0.0, float(marks[id]["left"]) - delta)
	if not multiplayer.is_server():
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	var m := PedestrianManager.instance
	if m == null or m.social == null or not m._graph_ready:
		return
	if session.police.called:
		for id: int in marks.keys():
			_drop(m.peds.get(id) as Pedestrian, id)
		return
	for id: int in marks.keys():
		if not m.peds.has(id):          # zniknął razem z miastem za rogiem
			_drop(null, id)
	var near: bool = _anyone_near()
	if not near and _susp.is_empty():
		return
	var sus: Array = _suspects()
	for ped: Pedestrian in m.peds.values():
		if not ped.persistent and not _done.has(ped.id) and (not sus.is_empty() or _susp.has(ped.id)):
			_watch(ped, sus)
	for id: int in _coming.keys():          # w drodze pod dom nie znika, choć nikt go jeszcze nie widzi
		var ped := m.peds.get(id) as Pedestrian
		if ped == null or ped.route.is_empty():
			_coming.erase(id)
			if ped != null:
				ped.awaited = false
	if not near:
		return
	_walker_t -= TICK
	if _walker_t <= 0.0:
		_walker_t = _rng.randf_range(0.8, 1.2) * lerpf(85.0, 50.0, (int(session.target["risk"]) - 1) / 3.0) if _send_walker(m) else 5.0


func _exit_tree() -> void:
	var m := PedestrianManager.instance
	if multiplayer.is_server() and m != null and is_instance_valid(m):
		for id: int in marks:
			_free_ped(m.peds.get(id) as Pedestrian)
		for id: int in _coming:
			if m.peds.has(id):
				(m.peds[id] as Pedestrian).awaited = false


func _anyone_near() -> bool:
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl != null and pl.global_position.distance_to(session.house.global_position) < AREA:
			return true
	return false


# --- Co widać z ulicy (host) -------------------------------------------------------------------------

## Kto przed domem wygląda podejrzanie: [gracz, tempo, powód].
func _suspects() -> Array:
	var out: Array = []
	var busy: Dictionary = {}
	for it: Variant in session.house.items:
		if is_instance_valid(it):
			for peer: int in (it as Grabbable).holders:
				busy[peer] = true
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl == null or pl.vehicle != null or pl.gear.couch != null or session.cuffed.has(peer) \
				or pl.global_position.distance_to(session.house.global_position) > AREA or session.inside(pl.global_position):
			continue
		var why: String = ""
		if pl.gear.wears("balaclava"):
			why = "mask"
		elif busy.has(peer):
			why = "look"
		elif _at_lock(pl):
			why = "door"
		if why != "":
			var k: float = float(RATES[why]) * (0.75 + 0.1 * int(session.target["risk"]))
			out.append([pl, k + (float(RATES["look"]) * 0.5 if why == "mask" and busy.has(peer) else 0.0), why])
	return out


func _at_lock(pl: Player) -> bool:
	for n: String in session.target["doors"]:
		var d := session.house.find_child(n, true, false) as Door
		if d != null and d.lock != null and d.lock.locked and d.global_position.distance_to(pl.global_position) < 1.9:
			return true
	return false


## Jak dobrze przechodzień widzi gracza: 0 wcale, 1 z bliska w świetle.
func _sees(ped: Pedestrian, pl: Player) -> float:
	var to: Vector3 = pl.global_position - ped.global_position
	to.y = 0.0
	var d: float = to.length()
	var reach: float = SEE
	if pl.net_height < 1.2 and not pl.torch.on:
		reach = 7.0          # kuca po ciemku
	if d > reach or (d > 3.0 and ped.facing().dot(to / d) < 0.05):
		return 0.0
	var space: PhysicsDirectSpaceState3D = ped.get_world_3d().direct_space_state
	var side: Vector3 = to.cross(Vector3.UP).normalized() * 0.35
	for k: float in [0.0, 1.0, -1.0]:          # słupek ani latarnia nie zasłaniają całego człowieka
		var q := PhysicsRayQueryParameters3D.create(ped.global_position + Vector3.UP * ped.head_height() * 0.9, pl.global_position + Vector3.UP * pl.net_height * 0.8 + side * k, 1)
		if space.intersect_ray(q).is_empty():
			return lerpf(1.2, 0.55, clampf(d / reach, 0.0, 1.0))
	return 0.0


func _watch(ped: Pedestrian, sus: Array) -> void:
	var id: int = ped.id
	var social: PedSocial = PedestrianManager.instance.social
	var level: int = int((marks.get(id, {}) as Dictionary).get("level", 0))
	if not ped.is_standing():
		if level > 0:               # popchnięty: ma teraz inne zmartwienia
			if level == CALL:
				session.alert_all("The call got cut off. Get out of there before they pull themselves together!", "CartoonGreen")
			_finish(ped)
		return
	var gain: float = 0.0
	var who: Player = null
	var why: String = ""
	for s: Array in sus:
		var g: float = float(s[1]) * _sees(ped, s[0])
		if g > gain:
			gain = g
			who = s[0]
			why = s[2]
	if gain <= 0.0 and not _susp.has(id):
		return
	if level == 0 and not social._free(ped):
		return                      # właśnie gada, ucieka albo przechodzi przez jezdnię
	var v: float = clampf(float(_susp.get(id, 0.0)) + (gain if gain > 0.0 else -COOL) * TICK, 0.0, 1.0)
	_susp[id] = v
	if level == CALL:
		_do_call(ped)
		return
	if level < STARE and v >= STARE_AT and who != null:
		_mark(id, STARE)
		ped.busy = true
		social._speak(ped, social.mind(ped), _line(ped, why), "angry", "hip")
		if not _warned:
			_warned = true
			session.alert_all("A passerby's staring! Get out of sight, or talk to them ([%s])." % Settings.event_text("interact"), "CartoonYellow")
	elif level == 0 and v >= GLANCE_AT:
		_mark(id, GLANCE)
	elif level == GLANCE and v < CALM_AT:
		_mark(id, 0)
	elif level == STARE:
		social._hold(ped, who.global_position if who != null else ped.face_target)
		if v >= 1.0 and not _someone_calls():
			_start_call(ped)
		elif v < CALM_AT:
			social._speak(ped, social.mind(ped), _line(ped, "calm"), "normal", "")
			_finish(ped)


func _someone_calls() -> bool:
	return marks.values().any(func(m: Dictionary) -> bool: return int(m["level"]) == CALL)


# --- Telefon ---------------------------------------------------------------------------------------------

func _start_call(ped: Pedestrian) -> void:
	var social: PedSocial = PedestrianManager.instance.social
	_mark(ped.id, CALL, CALL_TIME)
	social._speak(ped, social.mind(ped), _line(ped, "call"), "angry", "phone")
	session.note("witness")
	session.alert_all("A passerby's calling the police! Talk to them or interrupt it.", "CartoonRed")


func _do_call(ped: Pedestrian) -> void:
	var social: PedSocial = PedestrianManager.instance.social
	social._hold(ped, ped.face_target)
	if ped.gesture != "phone":
		social._gesture(ped, "phone")
	if float(marks[ped.id]["left"]) > 0.0:
		return
	social._speak(ped, social.mind(ped), _line(ped, "called"), "angry", "fist")
	session.police.server_call(HeistPolice.NEIGHBOUR_TIME)
	_finish(ped)


# --- Rozmowa ----------------------------------------------------------------------------------------------

func handles(id: int) -> bool:
	return marks.has(id) and int(marks[id]["level"]) >= GLANCE


## Pozycje koła rozmowy: wymówki i lody.
static func options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in HeistCatalog.EXCUSES:
		out.append({"id": id, "name": HeistCatalog.EXCUSES[id], "fx": ""})
	out.append({"id": BRIBE_ID, "name": "$%d for ice cream" % BRIBE, "fx": ""})
	return out


## Host: gracz wybrał z koła (PedSocial).
func on_talk(ped: Pedestrian, pl: Player, what: String) -> void:
	var social: PedSocial = PedestrianManager.instance.social
	var m: PedSocial.Mind = social.mind(ped)
	var peer: int = pl.get_multiplayer_authority()
	if what == BRIBE_ID:
		bribes += BRIBE
		social._player_say(peer, "Here, get yourself an ice cream. And good night.", "talk", ped)
		_reply(m, _line(ped, "bribe"), "happy", "agree")
		_finish(ped)
		return
	if not EXCUSES.has(what):
		return
	social._player_say(peer, "%s." % String(HeistCatalog.EXCUSES[what]).trim_suffix("!"), "talk", ped)
	var used: Dictionary = _told.get_or_add(ped.id, {})
	var chance: float = 0.0 if used.has(what) else float(EXCUSES[what])
	used[what] = true
	if pl.gear.wears("balaclava"):
		chance *= 0.4
	elif what == "przeprowadzka" and pl.net_holding:
		chance = 0.9
	if int(marks[ped.id]["level"]) == CALL:
		chance *= 0.7
	if _rng.randf() < chance:
		session.note("bluffed")
		_reply(m, _line(ped, "believe"), "normal", "agree")
		_finish(ped)
		return
	ped.busy = true
	_reply(m, _line(ped, "doubt"), "angry", "hip")
	_susp[ped.id] = clampf(float(_susp.get(ped.id, 0.0)) + 0.2, STARE_AT, 1.0)
	if int(marks[ped.id]["level"]) < STARE:
		_mark(ped.id, STARE)


## Odpowiedź po chwili: gracz najpierw mówi swoje.
func _reply(m: PedSocial.Mind, line: String, tone: String, gest: String) -> void:
	m.queue.clear()
	m.queue.append([line, tone, gest])
	m.wait = 0.9


func _line(ped: Pedestrian, key: String) -> String:
	var pool: Array = LINES[key]
	var line: String = pool[_rng.randi_range(0, pool.size() - 1)]
	return ClientLines.feminine(line) if ClientLines.is_female(ped.variant) else line


# --- Koniec znajomości ------------------------------------------------------------------------------------

## Ten już się nie wtrąca.
func _finish(ped: Pedestrian) -> void:
	_done[ped.id] = true
	_drop(ped, ped.id)


func _drop(ped: Pedestrian, id: int) -> void:
	_susp.erase(id)
	if marks.has(id):
		_mark(id, 0)
	_free_ped(ped)


func _free_ped(ped: Pedestrian) -> void:
	if ped == null or not is_instance_valid(ped) or not ped.is_standing():
		return
	ped.busy = false
	ped.pause_t = 2.4            # dopowie swoje i rusza dalej
	ped.face_on = false
	if ped.gesture == "phone":
		PedestrianManager.instance.social._gesture(ped, "")


func _mark(id: int, level: int, seconds: float = 0.0) -> void:
	session.send_all(self, "_rpc_mark", [id, level, seconds])


@rpc("authority", "call_local", "reliable")
func _rpc_mark(id: int, level: int, seconds: float) -> void:
	if level == 0:
		marks.erase(id)
	else:
		marks[id] = {"level": level, "left": seconds}


# --- Ktoś wraca do domu --------------------------------------------------------------------------------------

## Przechodzień, który za chwilę przejdzie chodnikiem pod okradanym domem. false = nie było skąd.
func _send_walker(m: PedestrianManager) -> bool:
	var front: Vector3 = session.house.global_transform * Vector3(0, 0, float(session.house.get_meta("street_z", -8.0)))
	var here: int = 0
	for ped: Pedestrian in m.peds.values():
		if not ped.persistent and ped.global_position.distance_to(front) < 26.0:
			here += 1
	if here >= 2:
		return true
	var g: SidewalkGraph = m.graph
	var pass_: Vector2i = _pavement(g, front)
	if pass_.x < 0:
		return true
	if _rng.randf() < 0.5:
		pass_ = Vector2i(pass_.y, pass_.x)
	var next: Dictionary = {}
	var picks: Array[int] = _starts(m, pass_.x, pass_.y, next)
	if picks.is_empty():            # z tej strony widać wszystko: niech przyjdzie z drugiej
		pass_ = Vector2i(pass_.y, pass_.x)
		picks = _starts(m, pass_.x, pass_.y, next)
	if picks.is_empty():
		return false
	var at: int = picks[_rng.randi_range(0, picks.size() - 1)]
	var ped: Pedestrian = m._spawn(at)
	var route: Array[int] = []
	var step: int = next[at]
	while step >= 0:
		route.append(step)
		step = next[step]
	route.append(pass_.y)
	ped.node_b = route.pop_front()
	ped.route = route
	_coming[ped.id] = true
	ped.awaited = true
	ped.node_c = ped.pick_next(at, ped.node_b)
	return true


## Kawałek chodnika (dwa sąsiednie węzły), który biegnie najbliżej furtki.
func _pavement(g: SidewalkGraph, front: Vector3) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd: float = 20.0
	var p := Vector2(front.x, front.z)
	for a: int in g.pos.size():
		if g.curb.has(a) or g.pos[a].distance_squared_to(front) > 3600.0:
			continue
		for b: int in g.adj[a]:
			if b < a or g.curb.has(b) or g.is_crossing(a, b):
				continue
			var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(g.pos[a].x, g.pos[a].z), Vector2(g.pos[b].x, g.pos[b].z)))
			if d < bd:
				bd = d
				best = Vector2i(a, b)
	return best


## Skąd można dojść chodnikiem do `gate`, nie idąc przez `beyond` (dalej niż widzą gracze). `next`: którędy.
func _starts(m: PedestrianManager, gate: int, beyond: int, next: Dictionary) -> Array[int]:
	var g: SidewalkGraph = m.graph
	next.clear()
	next[gate] = -1
	next[beyond] = -1
	var far: Dictionary = {gate: 0.0}
	var open: Array[int] = [gate]
	var picks: Array[int] = []
	while not open.is_empty():
		var n: int = open.pop_front()
		for k: int in g.adj[n]:
			var d: float = float(far[n]) + g.pos[n].distance_to(g.pos[k])
			if next.has(k) or d > 60.0:
				continue
			next[k] = n
			far[k] = d
			open.append(k)
			if d > 12.0 and not g.curb.has(k) and m.traffic._nearest_player_dist(g.pos[k]) > PedestrianManager.SPAWN_MIN \
					and not m.traffic.seen_by_anyone(m._points(g.pos[k])):
				picks.append(k)
	picks.sort_custom(func(a: int, b: int) -> bool: return far[a] < far[b])
	return picks.slice(0, 4)            # z bliska, żeby nie szedł półtorej minuty


# --- Znaki nad głowami (u wszystkich) ---------------------------------------------------------------------------

func _process(_delta: float) -> void:
	var m := PedestrianManager.instance
	for id: int in _signs.keys():
		if not marks.has(id) or m == null or not m.peds.has(id):
			(_signs[id] as Label3D).queue_free()
			_signs.erase(id)
	if m == null:
		return
	for id: int in marks:
		var ped := m.peds.get(id) as Pedestrian
		if ped == null:
			continue
		var level: int = marks[id]["level"]
		if not _signs.has(id):
			var l := Label3D.new()
			l.font = UITheme.hud_font(900)
			l.font_size = 110
			l.outline_size = 34
			l.pixel_size = 0.0030
			l.outline_modulate = UITheme.INK
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			add_child(l)
			_signs[id] = l
		var s: Label3D = _signs[id]
		var beat: float = sin(Time.get_ticks_msec() * (0.004 if level < CALL else 0.014))
		s.text = "!" if level == CALL else "?"
		s.modulate = [Color.WHITE, Color(1, 1, 1, 0.8), HudHeist.YELLOW, HudHeist.RED][level]
		s.scale = Vector3.ONE * ((0.7 if level == GLANCE else 1.0) + 0.08 * beat)
		s.global_position = ped.global_position + Vector3.UP * (ped.head_height() + 0.42)


## Najgorszy świadek (dla HUD-u): [poziom, ile zostało].
func worst() -> Array:
	var level: int = 0
	var left: float = 0.0
	for m: Dictionary in marks.values():
		if int(m["level"]) > level:
			level = m["level"]
			left = m["left"]
	return [level, left]
