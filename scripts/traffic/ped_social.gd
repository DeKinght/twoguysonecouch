class_name PedSocial
extends Node
## Przechodnie jako ludzie: gadają z ekipą (E), komentują, wkurzają się po popchnięciu, oddają, uciekają,
## rozmawiają między sobą. Dziecko PedestrianManager (ta sama ścieżka u wszystkich - RPC).
##
## HOST decyduje o wszystkim (Mind - pamięć przechodnia: charakter, złość, z kim i co robi), reszta dostaje
## dymki, gesty i dźwięki. Klient zlecenia (persistent) ma własny mózg (JobClient) - tu tylko przekazujemy
## mu zaczepki. Teksty: PedLines.
##
## ZŁOŚĆ rośnie od szturchnięć, popchnięć i obelg, spada z czasem i od przeprosin. Od niej i od charakteru
## zależy, co przechodzień zrobi po wstaniu (_react): nawrzuca i pójdzie, zadzwoni po policję, ucieknie
## albo ruszy za graczem i go popchnie (CHASE).

enum { NONE, TALK, SPEAK, CHASE, FLEE, MEET }

## Charakter losowany z id, zależnie od rodzaju (Pedestrian.VARIANTS).
const TEMPERS: Array[String] = ["spokojny", "nerwus", "zadziorny", "tchorz", "wesoly"]
const TEMPER_SHARE: Array = [
	[0.25, 0.2, 0.25, 0.08, 0.22],   # ziomek
	[0.15, 0.2, 0.55, 0.02, 0.08],   # kark
	[0.2, 0.3, 0.3, 0.1, 0.1],       # babcia (ma laskę i nie zawaha się jej użyć)
	[0.35, 0.2, 0.08, 0.1, 0.27],    # grubas
	[0.15, 0.13, 0.05, 0.55, 0.12],  # nerd
	[0.15, 0.3, 0.25, 0.02, 0.28],   # Tonya
	[0.62, 0.05, 0.18, 0.0, 0.15],   # szef (spokój, który straszy)
	[0.12, 0.32, 0.2, 0.06, 0.3],    # taryfiarz
	[0.1, 0.15, 0.03, 0.17, 0.55],   # turysta (wszystko go cieszy)
	[0.12, 0.42, 0.24, 0.14, 0.08],  # ważniak (obrażony z urzędu)
	[0.1, 0.42, 0.2, 0.13, 0.15],    # Janusz (nerwy na pracowników, odwaga do pierwszego sprzeciwu)
	[0.08, 0.36, 0.2, 0.12, 0.24],   # influ (wszystko jest albo dramą, albo contentem)
	[0.5, 0.1, 0.22, 0.06, 0.12],    # mafiozo (uprzejmy aż do gęsiej skórki; miał się nie wychylać)
	[0.3, 0.38, 0.12, 0.02, 0.18],   # dziadek (zrzędzi na wszystko, ale serce ma dobre)
	[0.06, 0.38, 0.18, 0.2, 0.18],   # diler (nerwy po czterech nocach bez snu, odwaga do pierwszej syreny)
	[0.26, 0.1, 0.12, 0.1, 0.42],    # żul (wszystko mu jedno, byle było do picia)
	[0.44, 0.08, 0.1, 0.16, 0.22],   # robotnik (za nerwy mu nie płacą)
	[0.1, 0.52, 0.26, 0.02, 0.1],    # brygadzista (ciśnienie dwieście, tyle co sprężarka)
	[0.1, 0.5, 0.05, 0.35, 0.0],    # kamerdyner (potwór, który boi się duchów)
	[0.46, 0.14, 0.16, 0.04, 0.2],   # pimp (opanowany jak aksamit, dopóki ktoś nie dotknie garnituru)
	[0.08, 0.44, 0.4, 0.02, 0.06],   # moherowa (sama nikogo się nie boi, to jej się boi cała klatka)
	[0.52, 0.16, 0.1, 0.06, 0.16],   # profesor (spokojny, dopóki ktoś nie powie "poszłem")
	[0.36, 0.16, 0.08, 0.16, 0.24],  # listonosz (pogodny z urzędu, boi się tylko jamnika)
	[0.0, 0.4, 0.6, 0.0, 0.0],       # gliniarz (innych nastrojów nie mają na stanie)
]
## Kolor ksywki w dymku - po nim widać, z kim ma się do czynienia.
const TEMPER_COLOR: Dictionary = {"spokojny": Color("3f9d5a"), "nerwus": Color("e07a1f"), "zadziorny": Color("d5382f"),
		"tchorz": Color("4a7fd6"), "wesoly": Color("c79a12")}
const TALK_REACH: float = 4.2        ## zaczepka przyjmowana z tylu metrów (zapas na sieć)
const TALK_LEAVE: float = 4.6        ## gracz odszedł dalej - koniec rozmowy
const TALK_SILENCE: float = 6.0
const TALK_TOPICS: int = 4           ## po tylu tematach przechodzień musi lecieć
const TALK_REST: float = 45.0
const ANGER_FADE: float = 0.018      ## na sekundę (jedno popchnięcie = 1,5 - pamięta ok. 80 s)
const CHASE_TIME: float = 11.0
const CHASE_FAR: float = 20.0
const CHASE_REST: float = 25.0
## Prędkość pogoni [m/s] wg rodzaju - gracz idzie 4,1, biegnie 6,3 (przed karkiem trzeba uciekać biegiem).
const CHASE_SPEED: Array[float] = [4.3, 4.5, 2.6, 2.9, 3.6, 3.7, 2.7, 3.8, 3.5, 3.0, 3.2, 3.3, 3.1, 2.7, 4.0, 2.8, 3.4, 2.9, 2.2, 2.9, 2.7, 2.8, 3.5, 4.7]
## Szansa, że oddając, przewróci gracza (reszta - gracz się tylko zachwieje).
const STRIKE_KNOCK: Array[float] = [0.6, 1.0, 0.35, 0.9, 0.3, 0.75, 1.0, 0.6, 0.35, 0.45, 0.55, 0.4, 0.8, 0.3, 0.5, 0.4, 0.65, 0.95, 0.5, 0.45, 0.45, 0.35, 0.4, 1.0]
const STRIKE_REACH: float = 1.3
const HEAR: float = 9.0              ## świadkowie, emotki, gleba gracza
const BUBBLE_FAR: float = 16.0
const MEET_DIST: float = 2.2
const MEET_SEEN: float = 24.0        ## rozmawiają tylko przy graczach (inaczej nikt tego nie widzi)
const MEET_MAX: int = 3
const REMARK_GAP := Vector2(11.0, 22.0)
const COINS_REST: float = 40.0
## "wait" - gracz podszedł i wcisnął E: przechodzień przystaje i czeka, co powie.
const WHATS: Array[String] = ["wait", "talk", "compliment", "insult", "sorry", "coins", "scare", "give", "bribe"]
## Tyle dostaje żul, gdy gracz się zlituje [zł].
const GIVE: int = 5
## Gliniarz czepia się mijanej ekipy (_nitpick) i wystawia mandat temu, kto nie zareaguje. Łapówka jest tańsza i na długo daje spokój
## ze wszystkimi gliniarzami w mieście. Po obeldze nie ma rozmowy: pałka w dłoń i za graczem (_arrest).
const FINE: int = 25
const COP_BRIBE: int = 10
const COP_REST := Vector2(70.0, 120.0)   ## tyle nikt się nie czepia po zaczepce bez mandatu [s]
const COP_PAID: float = 300.0            ## ...po mandacie albo łapówce
const COP_MERCY: Dictionary = {"sorry": 0.3, "compliment": 0.45}
const COP_GESTS: Array[String] = ["belt", "slap", "wag", "belt", "talk_right", "hip"]
## Kwestie rzucane graczowi w twarz - czasem ze zwrotem (ClientLines.voice: "mordeczko", "złociutki"...).
const TO_FACE: Array[String] = ["hello", "bump1", "bump2", "rant", "rant2", "run", "honk", "near_van", "hit_van",
		"talk_angry", "hit_light", "insult", "sorry_no", "coins_no"]

class Mind:
	var temper: String = "spokojny"
	var anger: float = 0.0
	var peer: int = 0            ## z kim gada / na kogo jest zły (0 - nikt konkretny)
	var cause: String = ""       ## co go przewróciło (do reakcji po wstaniu)
	var item: String = ""        ## czym dostał
	var mode: int = NONE
	var t: float = 0.0           ## jak długo w tym trybie
	var queue: Array = []        ## następne kwestie: [tekst, ton, gest]
	var wait: float = 0.0        ## do następnej kwestii (ujemne: tyle już milczy)
	var gest_t: float = 0.0
	var groan_t: float = 0.0
	var bump_t: float = 0.0
	var remark_t: float = 0.0    ## tyle jeszcze nie zagaduje sam z siebie
	var meet_t: float = 0.0
	var asked: Array[int] = []
	var topics: int = 0
	var rest: float = 0.0        ## nagadał się - tyle jeszcze odmawia
	var coins: bool = false
	var chase_t: float = 0.0     ## tyle jeszcze nie goni znowu
	var start := Vector3.ZERO
	var strike: float = -1.0     ## zamach: za tyle sekund cios
	var stuck: float = 0.0
	var at := Vector3.ZERO       ## na co patrzy, gdy peer = 0
	var idle: String = ""        ## co robi z rękami między kwestiami, gdy nikt go nie zaczepia (TrafficStop)
	var ticket: String = ""      ## gliniarz: za co właśnie chce mandat (COP_WHY)

var manager: PedestrianManager
var _minds: Dictionary = {}      ## id pieszego -> Mind (host)
var _meets: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _watch_t: float = 0.0
var _remark: Dictionary = {}     ## gracz -> kiedy znów ktoś coś do niego rzuci [s]
var _was_down: Dictionary = {}   ## gracz -> czy leżał (śmiech po glebie)
var _coins_t: float = 0.0
var _cop_t: float = 25.0         ## tyle jeszcze gliniarze nie czepiają się ekipy
var _cop_paid: float = 0.0       ## tyle jeszcze pamiętają łapówkę
var _said: Array[String] = []    ## ostatnie kwestie (bez powtórek)
var _layer: CanvasLayer
var _bubbles: Dictionary = {}    ## id pieszego (albo "g<id gracza>") -> ClientBubble
var _sfx: Dictionary = {}


func _ready() -> void:
	_rng.randomize()
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	if manager.is_host():
		add_to_group("emote_watch")
		add_to_group("horn_watch")
		add_to_group("theft_watch")


# --- Co wie i czuje przechodzień (host) ----------------------------------------------------------

func mind(ped: Pedestrian) -> Mind:
	if not _minds.has(ped.id):
		var m := Mind.new()
		m.temper = temper_for(ped.id, ped.variant)
		m.meet_t = _rng.randf_range(3.0, 20.0)
		_minds[ped.id] = m
	return _minds[ped.id]


static func temper_for(id: int, variant: int) -> String:
	var x: float = Pedestrian._hash01(id, 7717)
	var share: Array = TEMPER_SHARE[clampi(variant, 0, TEMPER_SHARE.size() - 1)]
	for i in share.size():
		x -= float(share[i])
		if x < 0.0:
			return TEMPERS[i]
	return TEMPERS[0]


## Ksywka z puli klientów (ClientPersona), stała dla id.
static func name_for(id: int, variant: int) -> String:
	var pool: Array[String] = ClientPersona.names_for(variant)
	return pool[(id * 7 + 3) % pool.size()]  # kolejni przechodnie nie noszą tej samej ksywki


func _mood(m: Mind) -> float:
	return clampf(74.0 - m.anger * 24.0, 5.0, 90.0)


## Można go zaczepić z własnej inicjatywy: idzie albo stoi na chodniku i nic nie robi.
func _free(ped: Pedestrian) -> bool:
	if ped.persistent or ped.busy or ped.pause_t > 0.0 or ped._hurry_t > 0.0 or ped._on_road:
		return false
	if ped.state != Pedestrian.WALK and ped.state != Pedestrian.IDLE and ped.state != Pedestrian.SIT:
		return false
	return not _is_thief(ped) and (not _minds.has(ped.id) or (_minds[ped.id] as Mind).mode == NONE)


func _is_thief(ped: Pedestrian) -> bool:
	return manager.thief != null and manager.thief.ped == ped


func _player(peer: int) -> Player:
	var pl: Player = Net.get_player(peer)
	return pl if pl != null and is_instance_valid(pl) else null


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func ped_removed(ped: Pedestrian) -> void:
	_minds.erase(ped.id)
	_drop_bubble(ped.id)


# --- Tykanie (host) ------------------------------------------------------------------------------

func host_tick(dt: float) -> void:
	_coins_t -= dt
	_cop_t -= dt
	_cop_paid -= dt
	for id: int in _minds.keys():
		var ped: Pedestrian = manager.peds.get(id)
		if ped == null:
			_minds.erase(id)
			continue
		_tick(ped, _minds[id], dt)
	_tick_meets(dt)
	_watch_t -= dt
	if _watch_t <= 0.0:
		_watch_t = 0.4
		_watch(0.4)


func _tick(ped: Pedestrian, m: Mind, dt: float) -> void:
	m.anger = maxf(0.0, m.anger - ANGER_FADE * dt)
	m.wait -= dt
	m.bump_t -= dt
	m.groan_t -= dt
	m.remark_t -= dt
	m.meet_t -= dt
	m.rest -= dt
	m.chase_t -= dt
	if m.gest_t > 0.0:
		m.gest_t -= dt
		if m.gest_t <= 0.0:
			_gesture(ped, _rest_gesture(ped, m))
	if ped.is_down():
		if m.groan_t <= 0.0 and ped._state_t > 0.7:
			if ped.is_dragged():
				m.anger = minf(m.anger + 0.3, 5.0)
				_say(ped, m, "dragged", "angry")
				m.groan_t = 4.5
			elif m.cause != "":
				_say(ped, m, "down", "normal")
				m.groan_t = 30.0
		return
	if not ped.is_standing():
		return
	m.t += dt
	if not m.queue.is_empty() and m.wait <= 0.0:
		var q: Array = m.queue.pop_front()
		_speak(ped, m, q[0], q[1], q[2])
	match m.mode:
		TALK:
			var pl: Player = _player(m.peer)
			if pl == null or pl.is_down() or pl.vehicle != null or _flat(pl.global_position, ped.global_position) > TALK_LEAVE:
				if m.ticket != "":
					_fine(ped, m, pl)
				else:
					_finish(ped, m)
				return
			_hold(ped, pl.global_position)
			if m.ticket != "" and m.queue.is_empty() and m.wait < -TALK_SILENCE - 2.0:
				_fine(ped, m, pl)
			elif m.ticket == "" and m.queue.is_empty() and m.wait < -TALK_SILENCE:
				_say(ped, m, "bye", "normal")
				m.rest = 12.0
				_finish(ped, m)
		SPEAK:
			var pl: Player = _player(m.peer) if m.peer != 0 else null
			_hold(ped, pl.global_position if pl != null else m.at)
			if m.queue.is_empty() and m.wait <= 0.0:
				_finish(ped, m)
		CHASE:
			_tick_chase(ped, m, dt)
		FLEE:
			if m.t > 2.4 and m.t - dt <= 2.4 and _rng.randf() < 0.6:
				_say(ped, m, "flee", "angry")
			if ped._hurry_t <= 0.0:
				_finish(ped, m)


func _rest_gesture(ped: Pedestrian, m: Mind) -> String:
	if ped.cop != null:
		return "baton" if m.mode == CHASE else ("belt" if m.mode == TALK or m.mode == MEET else (m.idle if m.mode == NONE else ""))
	return "listen" if m.mode == TALK or m.mode == MEET else ""


## Stoi i patrzy na `at` (na pasach nie staje - to by było samobójstwo).
func _hold(ped: Pedestrian, at: Vector3) -> void:
	if ped.state == Pedestrian.CROSS:
		return
	if ped.state == Pedestrian.WAIT:
		manager.zebra_leave(ped)  # auta nie czekają, aż się nagada
		ped._set_state(Pedestrian.WALK)
	ped.pause_t = 0.3
	ped.face_on = true
	ped.face_target = at


func _begin(ped: Pedestrian, m: Mind, mode: int, peer: int) -> void:
	_leave_meet(ped)
	if m.mode == CHASE and mode != CHASE:
		ped.stop_chase()
	m.mode = mode
	m.t = 0.0
	m.peer = peer
	m.queue.clear()
	m.strike = -1.0
	if mode != TALK:
		m.ticket = ""
	ped.busy = true


func _finish(ped: Pedestrian, m: Mind) -> void:
	if m.mode == CHASE:
		ped.stop_chase()
	m.mode = NONE
	m.queue.clear()
	m.remark_t = maxf(m.remark_t, 20.0)
	ped.busy = false
	ped.pause_t = 0.0
	ped.face_on = false
	if m.gest_t <= 0.0:
		_gesture(ped, "")


# --- Mówienie ------------------------------------------------------------------------------------

## Kwestia dla tego przechodnia: najpierw jego własne (rodzaj), potem wspólne; bez powtórek z ostatnich chwil.
func _line(ped: Pedestrian, m: Mind, key: String, item: String = "") -> String:
	var set_: Dictionary = PedLines.LINES.get(key, {})
	var own: Array = set_.get(m.temper, []) + (set_.get(ped.variant, []) as Array)
	var common: Array = set_.get("all", [])
	var line: String = ""
	for i in 8:
		var pool: Array = own if not own.is_empty() and (common.is_empty() or _rng.randf() < 0.6) else common
		if pool.is_empty():
			return ""
		line = pool[_rng.randi_range(0, pool.size() - 1)]
		if not _said.has(line):
			break
	_said.append(line)
	if _said.size() > 40:
		_said.pop_front()
	if ClientLines.is_female(ped.variant) and not (set_.get(ped.variant, []) as Array).has(line):
		line = ClientLines.feminine(line)  # swoje kwestie kobiety mają już po żeńsku
	line = ClientLines.fill(line, item)
	if TO_FACE.has(key):
		return ClientLines.voice(line, ped.variant, _rng, _mood(m))
	return line


func _say(ped: Pedestrian, m: Mind, key: String, tone: String = "normal", gest: String = "", item: String = "") -> void:
	var line: String = _line(ped, m, key, item)
	if line != "":
		_speak(ped, m, line, tone, gest)


func _queue(ped: Pedestrian, m: Mind, key: String, tone: String = "normal", gest: String = "", item: String = "") -> void:
	var line: String = _line(ped, m, key, item)
	if line != "":
		m.queue.append([line, tone, gest])


func _speak(ped: Pedestrian, m: Mind, line: String, tone: String, gest: String) -> void:
	if ped.drunk != null:
		line = ClientLines.slur(line, _rng)
	m.wait = 1.5 + line.length() * 0.05
	_send("_rpc_say", [ped.id, line, tone, _mood(m)])
	if gest == "" and ped.is_standing() and m.mode != CHASE and m.mode != FLEE:
		gest = "angry" if tone == "angry" else ["chat", "talk_open", "talk_right"][_rng.randi_range(0, 2)]
		if ped.cop != null:
			gest = ["slap", "wag", "point", "angry"][_rng.randi_range(0, 3)] if tone == "angry" else COP_GESTS[_rng.randi_range(0, COP_GESTS.size() - 1)]
	if gest != "":
		_gesture(ped, gest)
		m.gest_t = m.wait - 0.15


func _gesture(ped: Pedestrian, g: String) -> void:
	if ped.gesture != g:
		_send("_rpc_gesture", [ped.id, g])


func _send(method: String, args: Array) -> void:
	callv(method, args)
	for peer: int in manager._peers:
		callv("rpc_id", [peer, method] + args)


# --- Szturchanie i przewracanie (host) -----------------------------------------------------------

## Gracz napiera na przechodnia. false = zignoruj odpychanie (właśnie biegnie oddać).
func on_bump(ped: Pedestrian, peer: int) -> bool:
	if ped.persistent:
		return true
	var m: Mind = mind(ped)
	if m.mode == CHASE:
		return false
	if m.bump_t > 0.0 or m.mode == FLEE:
		return true
	m.bump_t = 1.3
	if ped.drunk != null and _rng.randf() < PedDrunk.TOPPLE:
		var by: Player = _player(peer)
		var away: Vector3 = (ped.global_position - by.global_position) * Vector3(1, 0, 1) if by != null else ped.facing()
		ped.drunk.topple(away.normalized(), "gracz", peer)      # ledwo stał
		return false
	m.anger += 0.5 if ped.cop == null else 0.85
	if m.anger >= 2.2 and m.temper != "spokojny" and m.temper != "wesoly":
		_react(ped, m, peer)
		return true
	_begin(ped, m, SPEAK, peer)
	_say(ped, m, "bump1" if m.anger < 1.1 else "bump2", "normal" if m.anger < 1.1 else "angry",
			"" if m.anger < 1.1 else "fist")
	return true


## Przechodzień właśnie pada (PedestrianManager.knock). `cause`: gracz / van / auto / rzecz / inne / bójka,
## `peer` - kto to zrobił (0 - nikt z ekipy).
func on_knock(ped: Pedestrian, cause: String, peer: int, item: String = "") -> void:
	if ped.persistent or not ped.is_standing():
		return
	var m: Mind = mind(ped)
	if m.mode != NONE:
		_begin(ped, m, NONE, 0)
	ped.busy = false
	m.cause = cause
	m.item = item
	m.peer = peer
	m.groan_t = 0.0
	m.anger = minf(m.anger + {"gracz": 1.5, "rzut": 1.7, "van": 1.6, "auto": 0.5, "rzecz": 1.0, "inne": 0.6, "lawka": 1.4, "gleba": 0.0}.get(cause, 0.4), 5.0)
	_gesture(ped, "")
	m.gest_t = 0.0
	if cause in ["gracz", "van", "rzut", "lawka"] and peer != 0:
		_witnesses(ped, peer)


## Dostał czymś i stoi dalej (PedestrianManager.flinch). Po kilku razach rusza oddać.
func on_hit(ped: Pedestrian, cause: String, peer: int, head: bool, item: String) -> void:
	_send("_rpc_sfx", [ped.id, "hurt"])
	if ped.persistent or _is_thief(ped):
		return      # klient zlecenia: JobClient widzi pchnięcie; złodziej nie ma czasu na gadki
	var m: Mind = mind(ped)
	m.anger = minf(m.anger + 0.9, 5.0)
	if m.mode == CHASE or m.mode == FLEE:
		return
	if m.temper == "tchorz" and peer != 0:
		var pl: Player = _player(peer)
		m.peer = peer
		_flee(ped, m, pl.global_position if pl != null else ped.global_position - ped.facing())
		return
	if peer != 0 and ped.cop != null:
		_arrest(ped, m, peer, "cop_hit", item)
		return
	if peer != 0 and m.anger >= 2.5 and m.temper != "spokojny" and m.temper != "wesoly":
		_react(ped, m, peer)
		return
	_begin(ped, m, SPEAK, peer)
	if peer == 0:
		m.at = ped.global_position + ped.facing()
	_say(ped, m, "hit_light" if cause == "rzut" else "hit_item", "happy" if m.temper == "wesoly" and m.anger < 2.0 else "angry",
			"ouch_head" if head else "ouch", item)
	if peer != 0 and m.temper == "nerwus":
		_queue(ped, m, "rant", "angry", "fist")


## Dwóch najbliższych widzi, co się stało: krzyczą, dzwonią na policję, śmieją się albo uciekają.
func _witnesses(victim: Pedestrian, peer: int) -> void:
	var near: Array = []
	for o: Pedestrian in manager.peds.values():
		if o != victim and _free(o) and _flat(o.global_position, victim.global_position) < HEAR:
			near.append(o)
	near.sort_custom(func(a: Pedestrian, b: Pedestrian) -> bool:
		return _flat(a.global_position, victim.global_position) < _flat(b.global_position, victim.global_position))
	for i in mini(near.size(), 2):
		var o: Pedestrian = near[i]
		var m: Mind = mind(o)
		if m.temper == "tchorz":
			_flee(o, m, victim.global_position)
			continue
		_begin(o, m, SPEAK, peer)
		m.wait = 0.5 + i * 1.6 + _rng.randf() * 0.4
		if m.temper == "wesoly":
			_queue(o, m, "laugh", "happy", "agree")
		elif _rng.randf() < 0.3 and o.cop == null:
			_queue(o, m, "phone", "normal", "phone")
		else:
			_queue(o, m, "witness", "angry", "point" if _rng.randf() < 0.5 else "angry")


## Przechodzień wstał (Pedestrian._finish_getup).
func on_getup(ped: Pedestrian) -> void:
	if ped.persistent or not _minds.has(ped.id):
		return
	var m: Mind = _minds[ped.id]
	var cause: String = m.cause
	m.cause = ""
	if cause == "":
		return
	ped._hurry_t = 0.0
	ped._flee = false
	var pl: Player = _player(m.peer) if m.peer != 0 else null
	if pl != null and _flat(pl.global_position, ped.global_position) > 16.0:
		pl = null
	match cause:
		"gracz":
			if pl != null:
				_react(ped, m, m.peer)
				return
		"rzut":
			if pl != null:
				_react(ped, m, m.peer, "hit_light")
				return
		"lawka":
			if pl != null:
				_react(ped, m, m.peer, "lawka")
				return
		"van":
			if pl != null and pl.vehicle == null and m.anger > 2.5:
				_react(ped, m, m.peer)
				return
			if m.temper == "tchorz":
				_flee(ped, m, ped.global_position - ped.facing())
				return
	var key: String = {"gracz": "rant", "van": "hit_van", "auto": "hit_car", "rzecz": "hit_item", "rzut": "hit_item", "bójka": "fight", "lawka": "lawka", "gleba": "gleba"}.get(cause, "hit_other")
	var peer: int = m.peer if pl != null else 0
	_begin(ped, m, SPEAK, peer)
	m.at = ped.global_position + ped.facing()
	if ped.cop != null and ped.cop.mourns():
		key = "cop_lost"
	_say(ped, m, key, "normal" if cause == "gleba" else "angry", "fist" if cause == "van" and _rng.randf() < 0.5 else "")


## Ma dość: co robi, zależy od charakteru i od tego, ile już zebrał.
## `open` - od jakiej kwestii zaczyna, zamiast zwykłego nawrzucania.
func _react(ped: Pedestrian, m: Mind, peer: int, open: String = "") -> void:
	var pl: Player = _player(peer)
	var how: String = "krzyk"
	match m.temper:
		"tchorz":
			how = "gonitwa" if m.anger > 3.6 else "ucieczka"  # przebrała się miarka
		"zadziorny":
			how = "gonitwa"
		"nerwus":
			how = "gonitwa" if m.anger > 2.4 else "krzyk"
		"spokojny":
			how = "gonitwa" if m.anger > 3.6 else ("telefon" if m.anger > 2.4 else "krzyk")
		"wesoly":
			how = "gonitwa" if m.anger > 3.6 else ("krzyk" if m.anger > 2.4 else "żart")
	if ped.cop != null:
		how = "gonitwa"     # napaść na funkcjonariusza
		m.chase_t = 0.0
	if how == "gonitwa" and (m.chase_t > 0.0 or pl == null or pl.vehicle != null or pl.is_down()):
		how = "krzyk"
	match how:
		"ucieczka":
			_flee(ped, m, pl.global_position if pl != null else ped.global_position)
		"gonitwa":
			_begin(ped, m, CHASE, peer)
			m.start = ped.global_position
			m.stuck = 0.0
			_say(ped, m, "cop_lost" if ped.cop != null and ped.cop.mourns() else "chase", "angry", "fist" if ped.cop == null else "baton")
		"telefon":
			_begin(ped, m, SPEAK, peer)
			_queue(ped, m, "rant2" if open == "" else open, "angry", "", m.item)
			_queue(ped, m, "phone", "normal", "phone")
		"żart":
			_begin(ped, m, SPEAK, peer)
			_queue(ped, m, "joke", "happy", "agree")
		_:
			_begin(ped, m, SPEAK, peer)
			_queue(ped, m, open if open != "" else ("rant" if m.anger < 2.4 else "rant2"), "angry",
					["stomp", "angry", "fist"][_rng.randi_range(0, 2)], m.item)
			_queue(ped, m, "rant_end", "angry", "hip")


func _flee(ped: Pedestrian, m: Mind, from: Vector3) -> void:
	_begin(ped, m, FLEE, m.peer)
	ped.pause_t = 0.0
	ped.face_on = false
	ped.flee_from(from, 6.0)
	_say(ped, m, "flee", "angry")


## Biegnie za graczem i oddaje: kto dobiegnie, popycha (babcia i nie tylko - laską).
func _tick_chase(ped: Pedestrian, m: Mind, dt: float) -> void:
	var pl: Player = _player(m.peer)
	var p: Vector3 = ped.global_position
	if pl != null and pl.is_down() and m.strike < 0.0:
		_strike_done(ped, m)  # sam się przewrócił - też dobrze
		return
	m.stuck = m.stuck + dt if ped.vel.length() < 0.4 and m.strike < 0.0 else 0.0
	if pl == null or pl.vehicle != null or m.t > CHASE_TIME or _flat(p, m.start) > CHASE_FAR or m.stuck > 2.0 \
			or absf(pl.global_position.y - p.y) > 1.6:
		var peer: int = m.peer
		m.anger = maxf(0.0, m.anger - 0.8)
		m.chase_t = CHASE_REST
		_begin(ped, m, SPEAK, peer)
		_queue(ped, m, "giveup", "angry", "fist")
		return
	ped.chase(pl, CHASE_SPEED[ped.variant])
	var d: float = _flat(p, pl.global_position)
	if m.strike >= 0.0:
		m.strike -= dt
		if m.strike < 0.0:
			if d < STRIKE_REACH + 0.5:
				_strike(ped, pl)
				_strike_done(ped, m)
			else:
				_gesture(ped, _rest_gesture(ped, m))  # uskoczył - goni dalej
	elif d < STRIKE_REACH:
		m.strike = 0.3
		m.gest_t = 0.0
		_gesture(ped, "swat" if ped.is_armed() else "shove")


func _strike(ped: Pedestrian, pl: Player) -> void:
	var dir: Vector3 = pl.global_position - ped.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else ped.facing()
	_send("_rpc_sfx", [ped.id, "shove"])
	ped._immune_t = maxf(ped._immune_t, 1.5)  # lecący gracz nie zabiera go ze sobą (reakcja łańcuchowa)
	if _rng.randf() < STRIKE_KNOCK[ped.variant]:
		pl.request_knockdown(dir * 2.4 + Vector3.UP * 0.6, 1.6, 1.0)
	else:
		pl.request_hit(dir * 1.8 + Vector3.UP * 0.4, 1.4, 1.0)


func _strike_done(ped: Pedestrian, m: Mind) -> void:
	var peer: int = m.peer
	m.anger = 0.4
	m.chase_t = CHASE_REST
	_begin(ped, m, SPEAK, peer)
	m.wait = 0.5
	m.gest_t = 0.45
	_queue(ped, m, "hit_back", "happy", "hip" if ped.cop == null else "slap")


# --- Rozmowa z graczem ---------------------------------------------------------------------------

## Lokalny gracz zagaduje (PedTalk): what - z WHATS.
func request_talk(ped: Pedestrian, what: String) -> void:
	if manager.is_host():
		_server_talk(multiplayer.get_unique_id(), ped.id, what)
	else:
		rpc_talk.rpc_id(1, ped.id, what)


@rpc("any_peer", "call_remote", "reliable")
func rpc_talk(id: int, what: String) -> void:
	if manager.is_host():
		_server_talk(multiplayer.get_remote_sender_id(), id, what)


func _server_talk(peer: int, id: int, what: String) -> void:
	var ped: Pedestrian = manager.peds.get(id)
	var pl: Player = _player(peer)
	if ped == null or pl == null or not (WHATS.has(what) or HeistCatalog.EXCUSES.has(what) or what == HeistStreet.BRIBE_ID) or pl.is_down() or not ped.is_standing() \
			or pl.global_position.distance_to(ped.global_position) > TALK_REACH:
		return
	if HeistSession.live != null and HeistSession.live.street.handles(ped.id):
		HeistSession.live.street.on_talk(ped, pl, what)     # świadek włamania
		return
	if HeistCatalog.EXCUSES.has(what) and ped.id < HomeOwner.ID_BASE or what == HeistStreet.BRIBE_ID:
		return          # wymówka spóźniona: już poszedł
	if what == "wait":
		if _free(ped):
			_begin(ped, mind(ped), TALK, peer)
			mind(ped).wait = 3.0 - TALK_SILENCE
		return
	if ped.id >= HomeOwner.ID_BASE:
		get_tree().call_group("heist_talk", "on_talk", ped, pl, what)
		return
	if ped.persistent:
		_player_line(peer, ped, what)
		if ped.crew:
			get_tree().call_group("rival_talk", "on_talk", ped, pl, what)
		else:
			get_tree().call_group("client_talk", "on_talk", pl, what)
		return
	var m: Mind = mind(ped)
	if m.mode == TALK and what == "talk" and not m.queue.is_empty():
		return  # jeszcze opowiada
	if what == "talk":
		_talk(ped, m, peer)
		return
	_player_line(peer, ped, what)
	if _is_thief(ped):
		_say(ped, m, "thief")
		return
	match what:
		"sorry":
			_sorry(ped, m, peer)
		"insult":
			_insult(ped, m, peer)
		"scare":
			_scare(ped, m, peer)
		"give":
			_give(ped, m, peer)
		"bribe":
			_bribe(ped, m, peer)
		_:
			if m.mode == CHASE or m.mode == FLEE:
				return  # nie teraz
			if m.anger > 1.2:
				_answer(ped, m, peer, "talk_angry", "angry")
			elif what == "coins":
				_coins(ped, m, peer)
			elif m.ticket != "":
				_mercy(ped, m, peer, "compliment")
			else:
				m.anger = maxf(0.0, m.anger - 0.6)
				_answer(ped, m, peer, "compliment", "happy", "agree")


## Odpowiedź po chwili (gracz najpierw mówi swoje), potem dalej rozmawiają.
func _answer(ped: Pedestrian, m: Mind, peer: int, key: String, tone: String = "normal", gest: String = "") -> void:
	_begin(ped, m, TALK, peer)
	m.wait = 0.9
	_queue(ped, m, key, tone, gest)


func _talk(ped: Pedestrian, m: Mind, peer: int) -> void:
	if _is_thief(ped):
		_player_say(peer, "", "talk", ped)
		_say(ped, m, "thief")
		return
	if m.mode == CHASE or m.mode == FLEE:
		return
	if m.mode == MEET:
		_player_say(peer, "", "talk", ped)
		for meet: Dictionary in _meets:
			if meet["a"] == ped or meet["b"] == ped:
				meet["t"] = 2.6
		_say(ped, m, "busy_meet")
		return
	if m.anger > 1.2 or m.rest > 0.0:
		_player_say(peer, "", "talk", ped)
		_answer(ped, m, peer, "talk_angry" if m.anger > 1.2 else "talk_enough", "angry" if m.anger > 1.2 else "normal")
		return
	var topics: Array = PedLines.TOPICS[ped.variant]
	var fresh: Array[int] = []
	for i in topics.size():
		if not m.asked.has(i):
			fresh.append(i)
	var chatty: bool = ped.variant == ClientLines.TURYSTA  # gada, dopóki ktoś stoi
	if m.topics >= TALK_TOPICS + (3 if chatty else 0) or fresh.is_empty():
		_player_say(peer, "", "talk", ped)
		_answer(ped, m, peer, "talk_enough")
		m.rest = TALK_REST
		m.topics = 0
		return
	m.topics += 1
	# Czasem zamiast tematu dłuższa opowieść (ta sama, co u klientów, ale nie o przeprowadzce).
	if m.topics > 1 and _rng.randf() < (0.5 if chatty else 0.3):
		var story: Array = _story(ped.variant)
		if not story.is_empty():
			_player_say(peer, "So, what's new and exciting?", "", ped)
			_begin(ped, m, TALK, peer)
			m.wait = 0.9
			for line: String in story:
				m.queue.append([line, "happy", "talk_passion" if _rng.randf() < 0.4 else ""])
			return
	var pick: int = fresh[_rng.randi_range(0, fresh.size() - 1)]
	m.asked.append(pick)
	var topic: Array = topics[pick]
	_player_say(peer, topic[0], "", ped)
	_begin(ped, m, TALK, peer)
	m.wait = 0.9
	for i in range(1, topic.size()):
		m.queue.append([topic[i], "normal", ""])


## Opowieść z ClientLines.STORIES bez nawiązań do trwającej przeprowadzki klienta.
func _story(variant: int) -> Array:
	var key: String = ClientLines.STORY_KEYS[clampi(variant, 0, ClientLines.STORY_KEYS.size() - 1)]
	var ok: Array = []
	for story: Array in ClientLines.STORIES.get(key, []):
		var text: String = " ".join(story).to_lower()
		var fits: bool = not _said.has(story[0])
		for word: String in ["you're moving", "your van", "you're carrying", "called you", "do the same thing", "today", "this house", "van of"]:
			fits = fits and not text.contains(word)
		if fits:
			ok.append(story)
	if ok.is_empty():
		return []
	var picked: Array = ok[_rng.randi_range(0, ok.size() - 1)]
	_said.append(picked[0])
	return picked


func _sorry(ped: Pedestrian, m: Mind, peer: int) -> void:
	if m.mode == FLEE:
		return
	if m.ticket != "":
		_mercy(ped, m, peer, "sorry")
		return
	if m.anger < 0.25:
		_answer(ped, m, peer, "sorry_what")
		return
	var chance: float = 0.95 - 0.14 * m.anger + float({"spokojny": 0.15, "wesoly": 0.2, "zadziorny": -0.15,
			"nerwus": -0.08}.get(m.temper, 0.0))
	if _rng.randf() < chance:
		m.anger = 0.0
		_answer(ped, m, peer, "sorry_ok", "happy", "agree")
	elif m.mode == CHASE:
		_say(ped, m, "sorry_no", "angry")  # biegnie dalej
	else:
		m.anger = maxf(0.0, m.anger - 0.4)
		_answer(ped, m, peer, "sorry_no", "angry")


func _insult(ped: Pedestrian, m: Mind, peer: int) -> void:
	if m.mode == CHASE or m.mode == FLEE:
		return
	if ped.cop != null:
		_arrest(ped, m, peer, "insult")
		return
	m.anger = minf(m.anger + float({"spokojny": 0.5, "wesoly": 0.5, "zadziorny": 1.2, "nerwus": 1.0}.get(m.temper, 0.6)), 5.0)
	if m.temper == "tchorz" and m.anger < 3.6:
		_begin(ped, m, SPEAK, peer)
		m.wait = 0.9
		_queue(ped, m, "insult_cry", "normal", "listen")
	elif m.anger > 2.3:
		_react(ped, m, peer)
	else:
		_answer(ped, m, peer, "insult", "happy" if m.temper == "wesoly" else "angry", "hip" if _rng.randf() < 0.4 else "")


func _scare(ped: Pedestrian, m: Mind, peer: int) -> void:
	if m.mode == CHASE or m.mode == FLEE:
		return
	var pl: Player = _player(peer)
	if m.temper == "tchorz":
		_flee(ped, m, pl.global_position)
		return
	if m.temper == "wesoly":
		_answer(ped, m, peer, "scare_laugh", "happy", "agree")
		return
	m.anger += 0.5
	if ped.is_armed() and _flat(ped.global_position, pl.global_position) < 2.2 and _rng.randf() < 0.65:
		_begin(ped, m, SPEAK, peer)  # odruch: laską, teczką
		_gesture(ped, "swat")
		m.gest_t = 0.6
		m.wait = 0.55
		_queue(ped, m, "swat", "angry", "hip")
		_send("_rpc_sfx", [ped.id, "shove"])
		pl.request_hit((pl.global_position - ped.global_position).normalized() * 1.6 + Vector3.UP * 0.3, 1.2, 1.0)
		return
	if m.temper == "nerwus":
		ped.shove_aside((ped.global_position - pl.global_position).normalized() * 1.2)  # podskoczył
	_answer(ped, m, peer, "scare_no", "angry" if m.temper != "spokojny" else "normal")


# --- Gliniarz ------------------------------------------------------------------------------------

## Obelga, popchnięcie, oberwanie czymś: żadnej dyskusji, wyciąga pałkę i rusza na gracza. Dobiegnie - powala.
func _arrest(ped: Pedestrian, m: Mind, peer: int, key: String, item: String = "") -> void:
	var pl: Player = _player(peer)
	m.anger = 5.0
	m.ticket = ""
	if pl == null or pl.vehicle != null or pl.is_down():
		_begin(ped, m, SPEAK, peer)
		_say(ped, m, "rant2", "angry", "slap")
		return
	_begin(ped, m, CHASE, peer)
	m.start = ped.global_position
	m.stuck = 0.0
	_say(ped, m, key, "angry", "baton", item)


## Ekipa przechodzi obok: zawsze się do czegoś przyczepi. Najpierw za co, potem ile.
func _nitpick(ped: Pedestrian, m: Mind, peer: int, why: String, item: String) -> void:
	_cop_t = _rng.randf_range(COP_REST.x, COP_REST.y)
	_begin(ped, m, TALK, peer)
	m.ticket = why
	_say(ped, m, "cop_" + why, "normal", ["wag", "slap", "belt"][_rng.randi_range(0, 2)], item)
	_queue(ped, m, "cop_ask", "normal", "slap" if _rng.randf() < 0.5 else "belt")


## Przeprosiny albo komplement zamiast pieniędzy: czasem odpuszcza.
func _mercy(ped: Pedestrian, m: Mind, peer: int, how: String) -> void:
	var ticket: String = m.ticket
	if _rng.randf() < float(COP_MERCY[how]):
		m.ticket = ""
		_answer(ped, m, peer, "cop_mercy", "happy", "belt")
		return
	_answer(ped, m, peer, "cop_no_mercy", "angry", "wag")
	m.ticket = ticket


## Poszedł sobie albo milczy, zamiast sięgnąć do kieszeni: mandat z kasy firmy.
func _fine(ped: Pedestrian, m: Mind, pl: Player) -> void:
	var peer: int = m.peer
	var told: bool = m.queue.is_empty()
	m.ticket = ""
	_begin(ped, m, SPEAK, peer)
	m.at = pl.global_position if pl != null else ped.global_position + ped.facing()
	if not told or pl == null or pl.is_down():          # uciekł, zanim padła kwota
		_say(ped, m, "cop_ran", "angry", "fist")
		return
	if Company.money < FINE or not multiplayer.is_server():
		_say(ped, m, "cop_broke", "normal", "belt")
		return
	_cop_t = COP_PAID
	Company.server_add_money(-FINE, "Police fine")
	_say(ped, m, "cop_fined", "happy", "write")
	_send("_rpc_coins", [name_for(ped.id, ped.variant), -FINE, true])


## Dycha do łapy: niczego nie widział i przez jakiś czas nikt się nie czepia.
func _bribe(ped: Pedestrian, m: Mind, peer: int) -> void:
	if ped.cop == null or m.mode == CHASE or not multiplayer.is_server():
		return
	if Company.money < COP_BRIBE:
		_answer(ped, m, peer, "cop_broke", "normal", "wag")
		return
	Company.server_add_money(-COP_BRIBE, "Coffee for the officer")
	m.ticket = ""
	m.anger = 0.0
	_cop_t = COP_PAID
	_cop_paid = COP_PAID
	_answer(ped, m, peer, "cop_paid", "happy", "bribe")
	_queue(ped, m, "cop_blind", "happy", "salute")
	_send("_rpc_coins", [name_for(ped.id, ped.variant), -COP_BRIBE])


## Żul: pięć złotych od ekipy. Od razu wszystko wybacza.
func _give(ped: Pedestrian, m: Mind, peer: int) -> void:
	if ped.variant != ClientLines.ZUL or not multiplayer.is_server():
		return
	if Company.money < GIVE:
		_answer(ped, m, peer, "beg_none")
		return
	Company.server_add_money(-GIVE, "For someone in need")
	m.anger = 0.0
	m.rest = 0.0
	_answer(ped, m, peer, "beg_thanks", "happy", "agree")
	_send("_rpc_coins", [name_for(ped.id, ped.variant), -GIVE])


func _coins(ped: Pedestrian, m: Mind, peer: int) -> void:
	if ped.cop != null:      # żebranie od gliniarza to wykroczenie
		_answer(ped, m, peer, "coins_no", "angry", "wag")
		if _cop_paid <= 0.0 and m.ticket == "" and multiplayer.is_server():
			m.ticket = "coins"
			_queue(ped, m, "cop_ask", "normal", "belt")
		return
	if ped.variant == ClientLines.ZUL:      # sam żebrze - nic się od niego nie wyciągnie
		_answer(ped, m, peer, "coins_again" if m.coins else "coins_no", "normal" if m.coins else "happy")
		m.coins = true
		return
	if m.coins:
		m.anger += 0.4
		_answer(ped, m, peer, "coins_again")
		return
	var scared: bool = m.temper == "tchorz"
	var chance: float = float({"wesoly": 0.55, "spokojny": 0.4, "tchorz": 0.75, "nerwus": 0.15, "zadziorny": 0.15}.get(m.temper, 0.3))
	if ped.variant == ClientLines.BABCIA:
		chance += 0.2
	if _coins_t > 0.0 or _rng.randf() > chance or not multiplayer.is_server():
		_answer(ped, m, peer, "coins_no")
		m.coins = _rng.randf() < 0.5
		return
	m.coins = true
	_coins_t = COINS_REST
	var amount: int = [2, 5, 5, 7, 10, 10, 15, 20][_rng.randi_range(0, 7)]
	_answer(ped, m, peer, "coins_scared" if scared else "coins_ok", "normal" if scared else "happy")
	m.queue[0][0] = String(m.queue[0][0]).replace("{zl}", str(amount))
	Company.server_add_money(amount, "Change from a passerby")
	_send("_rpc_coins", [name_for(ped.id, ped.variant), amount])


## Co mówi gracz: gotowa kwestia albo losowa z PedLines.PLAYER.
func _player_say(peer: int, line: String, key: String, ped: Pedestrian) -> void:
	if line == "":
		var pool: Array = PedLines.PLAYER[key]
		line = pool[_rng.randi_range(0, pool.size() - 1)]
	if ClientLines.is_female(ped.variant):
		line = PedSocial.to_her(line)
	_send("_rpc_player_say", [peer, line])


func _player_line(peer: int, ped: Pedestrian, key: String) -> void:
	_player_say(peer, "", key, ped)


## Zwrot do kobiety: "pal" -> "lady", "my friend" -> "ma'am".
static func to_her(line: String) -> String:
	return Lang.TO_HER + line.replace("pal.", "lady.").replace("my friend.", "ma'am.")


# --- Rozmowy przechodniów ------------------------------------------------------------------------

func _tick_meets(dt: float) -> void:
	for meet: Dictionary in _meets.duplicate():
		var a: Pedestrian = meet["a"] if is_instance_valid(meet["a"]) else null
		var b: Pedestrian = meet["b"] if is_instance_valid(meet["b"]) else null
		if a == null or b == null or not manager.peds.has(a.id) or not manager.peds.has(b.id) \
				or not a.is_standing() or not b.is_standing():
			_end_meet(meet)
			continue
		_hold(a, b.global_position)
		_hold(b, a.global_position)
		meet["t"] = float(meet["t"]) - dt
		if float(meet["t"]) > 0.0:
			continue
		var i: int = meet["i"]
		var lines: Array = meet["lines"]
		if i >= lines.size():
			_end_meet(meet)
			if String(meet["end"]) == "b_leci":
				_gesture(a, "swat" if a.is_armed() else "shove")
				mind(a).gest_t = 0.5
				_send("_rpc_sfx", [a.id, "shove"])
				var dir: Vector3 = (b.global_position - a.global_position) * Vector3(1, 0, 1)
				manager.knock(b, dir.normalized() * 2.4 + Vector3.UP * 0.6, 1.0, false, "bójka")
			continue
		var who: Pedestrian = a if int(lines[i][0]) == 0 else b
		var other: Pedestrian = b if who == a else a
		var last_angry: bool = String(meet["end"]) != "" and i >= lines.size() - 2
		var text: String = lines[i][1]
		if int(meet["roles"][lines[i][0]]) < 0 and ClientLines.is_female(who.variant):
			text = ClientLines.feminine(text)  # rozmowa ogólna - pisana po męsku
		_speak(who, mind(who), text, "angry" if last_angry else "normal", "")
		_gesture(other, "listen")
		meet["t"] = mind(who).wait
		meet["i"] = i + 1


## Dwóch wolnych przechodniów mija się blisko gracza - czasem przystają pogadać.
func _find_meet() -> void:
	if _meets.size() >= MEET_MAX:
		return
	for ped: Pedestrian in manager.peds.values():
		if not _free(ped) or mind(ped).meet_t > 0.0 \
				or manager.traffic._nearest_player_dist(ped.global_position) > MEET_SEEN:
			continue
		for o: Pedestrian in manager.peds_near(ped.global_position):
			if o == ped or not _free(o) or mind(o).meet_t > 0.0 \
					or _flat(o.global_position, ped.global_position) > MEET_DIST \
					or manager.graph.curb.has(o.node_b) and manager.graph.curb.has(ped.node_b):
				continue
			if _rng.randf() > 0.45:
				mind(ped).meet_t = 12.0
				mind(o).meet_t = 12.0
				continue
			start_meet(ped, o)
			return


func start_meet(a: Pedestrian, b: Pedestrian) -> void:
	var fit: Array = []
	for d: Dictionary in PedLines.MEETS:
		if _said.has(d["lines"][0][1]):
			continue
		var special: bool = int(d["a"]) >= 0
		for swap in 2:
			var x: Pedestrian = a if swap == 0 else b
			var y: Pedestrian = b if swap == 0 else a
			if (int(d["a"]) in [-1, x.variant]) and (int(d["b"]) in [-1, y.variant]):
				for k in (4 if special else 1):  # rozmowa pod te dwie postacie częściej niż ogólna
					fit.append([d, x, y])
	if fit.is_empty():
		return
	var pick: Array = fit[_rng.randi_range(0, fit.size() - 1)]
	var dialog: Dictionary = pick[0]
	_said.append(dialog["lines"][0][1])
	for p: Pedestrian in [pick[1], pick[2]]:
		_begin(p, mind(p), MEET, 0)
	_meets.append({"a": pick[1], "b": pick[2], "roles": [dialog["a"], dialog["b"]], "lines": dialog["lines"], "end": dialog.get("end", ""), "i": 0, "t": 0.6})


func _end_meet(meet: Dictionary) -> void:
	_meets.erase(meet)
	for key: String in ["a", "b"]:
		if not is_instance_valid(meet[key]):
			continue
		var p: Pedestrian = meet[key]
		var m: Mind = mind(p)
		m.meet_t = _rng.randf_range(50.0, 110.0)
		if m.mode == MEET:
			_finish(p, m)


## Ktoś przerwał (gracz zagadał, popchnął) - drugi też idzie dalej.
func _leave_meet(ped: Pedestrian) -> void:
	for meet: Dictionary in _meets.duplicate():
		if meet["a"] == ped or meet["b"] == ped:
			_end_meet(meet)


# --- Rozglądanie się: co robi ekipa (host) -------------------------------------------------------

func _watch(dt: float) -> void:
	_find_meet()
	for peer: int in Net.players:
		var pl: Player = _player(peer)
		if pl == null:
			continue
		var down: bool = pl.is_down()
		if down and not bool(_was_down.get(peer, false)):
			_laugh_at(pl, peer)
		_was_down[peer] = down
		_remark[peer] = float(_remark.get(peer, 4.0)) - dt
		if down or pl.vehicle != null or float(_remark[peer]) > 0.0:
			continue
		_passing(pl, peer)
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van:
			_near_van(v as Van)


## Najbliższy wolny przechodzień bez ściany między nim a `at`. `casual` - zwykłe zagadnięcie: tylko ten,
## kto ma `at` przed sobą (albo tuż obok) i niedawno już czegoś nie rzucił.
func _onlooker(at: Vector3, reach: float, casual: bool) -> Pedestrian:
	var best: Pedestrian = null
	var bd: float = reach
	for ped: Pedestrian in manager.peds.values():
		var to: Vector3 = at - ped.global_position
		if absf(to.y) > 2.5 or not _free(ped):
			continue
		to.y = 0.0
		var d: float = to.length()
		if d >= bd or (casual and (mind(ped).remark_t > 0.0 or (d > 1.5 and ped.facing().dot(to / d) < 0.1))):
			continue
		var q := PhysicsRayQueryParameters3D.create(ped.global_position + Vector3.UP * 1.2, at + Vector3.UP * 1.0, 1)
		if ped.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			best = ped
			bd = d
	return best


func _held_by(peer: int) -> Grabbable:
	for n: Node in get_tree().get_nodes_in_group("grabbables"):
		var it := n as Grabbable
		if it != null and it.holder_count > 0 and it.holders.has(peer):
			return it
	return null


## Przechodzień rzuca coś do mijanego gracza: o niesionej rzeczy, o bieganiu, czasem zwykłe dzień dobry.
func _passing(pl: Player, peer: int) -> void:
	var ped: Pedestrian = _onlooker(pl.global_position, 5.0, true)
	if ped == null:
		return
	var m: Mind = mind(ped)
	var v := Vector2(pl._remote_vel.x, pl._remote_vel.z).length() if not pl.is_local else Vector2(pl.velocity.x, pl.velocity.z).length()
	var it: Grabbable = _held_by(peer)
	if ped.cop != null and HeistSession.live == null and (_cop_t <= 0.0 or _cop_paid > 0.0):
		if _cop_paid > 0.0:
			_say(ped, m, "cop_friend", "happy", "salute")
		elif ped.cop.snack() and _rng.randf() < 0.4:      # z pełnymi ustami mandatu się nie wypisze
			_say(ped, m, "cop_snack", "normal", "donut")
		else:
			_nitpick(ped, m, peer, "carry" if it != null else ("run" if v > 5.0 else ("walk" if v > 0.6 else "stand")), it.item_name if it != null else "")
	elif it != null:
		_begin(ped, m, SPEAK, peer)
		_say(ped, m, "carry", "normal", "point" if _rng.randf() < 0.35 else "", it.item_name)
	elif v < 5.0 and ped.variant == ClientLines.ZUL and _rng.randf() < 0.8:      # przystaje i żebrze
		_begin(ped, m, SPEAK, peer)
		_say(ped, m, "beg", "normal", "talk_open")
	elif v > 5.0 and _flat(ped.global_position, pl.global_position) < 2.6:
		_say(ped, m, "run", "angry" if m.temper == "nerwus" else "normal", "listen")
	elif v < 5.0 and _rng.randf() < (0.85 if ped.variant == ClientLines.TURYSTA else 0.3):  # turysta zagada każdego
		_say(ped, m, "hello", "happy" if m.temper == "wesoly" else "normal", "listen")
	elif v < 5.0 and _rng.randf() < 0.25:  # nikogo nie zaczepia - mruczy do siebie albo gada przez telefon
		var line: String = _line(ped, m, "mutter")
		_speak(ped, m, line, "normal", "phone" if line.begins_with("Hello") else "chat")
	else:
		_remark[peer] = 2.0
		return
	m.remark_t = 60.0
	_remark[peer] = _rng.randf_range(REMARK_GAP.x, REMARK_GAP.y)


func _laugh_at(pl: Player, peer: int) -> void:
	var ped: Pedestrian = _onlooker(pl.global_position, HEAR, false)
	if ped == null or _rng.randf() < 0.2:
		return
	var m: Mind = mind(ped)
	_begin(ped, m, SPEAK, peer)
	m.wait = 0.7
	_queue(ped, m, "laugh", "happy", "agree")


## Van przemknął tuż obok: odskakuje i bluzga.
func _near_van(van: Van) -> void:
	var v: Vector3 = van.linear_velocity * Vector3(1, 0, 1)
	if v.length() < 6.5:
		return
	for ped: Pedestrian in manager.peds.values():
		var to: Vector3 = (ped.global_position - van.global_position) * Vector3(1, 0, 1)
		if to.length() > 5.5 or not _free(ped):
			continue
		var side: Vector3 = to - v.normalized() * to.dot(v.normalized())
		var m: Mind = mind(ped)
		if side.length() > 3.2 or m.remark_t > 0.0:
			continue
		ped.shove_aside(side.normalized() * 1.2)
		m.remark_t = 25.0
		m.anger += 0.3
		_begin(ped, m, SPEAK, van.driver_id())
		m.at = van.global_position
		_say(ped, m, "near_van", "angry", "fist")
		return


## Klakson vana (VanStyle).
func on_horn(van: Van) -> void:
	var ped: Pedestrian = _onlooker(van.global_position, 11.0, false)
	if ped == null or _rng.randf() < 0.25:
		return
	var m: Mind = mind(ped)
	m.anger += 0.25
	_begin(ped, m, SPEAK, van.driver_id())
	m.at = van.global_position
	m.wait = 0.4
	_queue(ped, m, "honk", "angry", "fist" if _rng.randf() < 0.5 else "")
	m.remark_t = 15.0


## Ktoś dłubie przy zaparkowanym aucie albo nim odjeżdża (TrafficManager).
func on_car_theft(at: Vector3, peer: int) -> void:
	var ped: Pedestrian = _onlooker(at, 14.0, false)
	if ped == null:
		return
	var m: Mind = mind(ped)
	m.anger += 0.2
	_begin(ped, m, SPEAK, peer)
	m.at = at
	m.wait = 0.5
	_queue(ped, m, "car_theft", "angry" if _rng.randf() < 0.6 else "happy", "fist" if _rng.randf() < 0.4 else "")
	m.remark_t = 15.0


## Emotka gracza (Emotes.start, grupa emote_watch).
func on_emote(player: Player, id: String) -> void:
	if not manager.is_host() or player == null:
		return
	var ped: Pedestrian = _onlooker(player.global_position, HEAR, false)
	if ped == null:
		return
	var m: Mind = mind(ped)
	var key: String = "emote_" + id
	if not PedLines.LINES.has(key):
		key = "emote_other"
	_begin(ped, m, SPEAK, player.get_multiplayer_authority())
	m.wait = _rng.randf_range(1.5, 3.0)
	_queue(ped, m, key, "angry" if id in ["pee", "fart"] else ("happy" if id == "beer" else "normal"))


## Listonosz przy skrzynce (PedMail): mruczy, co komu przyniósł, albo zastał sam słupek (`gone`).
func on_mail(ped: Pedestrian, gone: bool) -> void:
	if ped.busy or manager.traffic._nearest_player_dist(ped.global_position) > BUBBLE_FAR:
		return
	var m: Mind = mind(ped)
	if gone:
		m.anger = minf(m.anger + 0.4, 5.0)
		_begin(ped, m, SPEAK, 0)
		m.at = ped.mail.spot
		_say(ped, m, "mail_gone", "angry", "angry")
	else:
		_say(ped, m, "mail_put", "happy" if m.temper == "wesoly" else "normal", "listen")
	m.remark_t = 20.0


# --- Ławki (host, ParkBench / PedSit) -------------------------------------------------------------

## Gracz siadł obok tego przechodnia.
func on_neighbour(ped: Pedestrian, peer: int) -> void:
	if not _free(ped) or _rng.randf() < 0.25:
		return
	var m: Mind = mind(ped)
	_begin(ped, m, SPEAK, peer)
	m.wait = _rng.randf_range(0.8, 1.6)
	_queue(ped, m, "lawka_obok", "happy" if m.temper == "wesoly" else "normal")


## Gracz zajął miejsce, do którego ten przechodzień właśnie szedł.
func on_seat_taken(ped: Pedestrian, peer: int) -> void:
	if not _free(ped):
		return
	var m: Mind = mind(ped)
	m.anger = minf(m.anger + 0.3, 5.0)
	_begin(ped, m, SPEAK, peer)
	_say(ped, m, "lawka_zajeta", "angry" if m.temper in ["nerwus", "zadziorny"] else "normal")


# --- U wszystkich --------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	for key: Variant in _bubbles.keys():
		if (_bubbles[key] as ClientBubble).is_done():
			_drop_bubble(key)


func _drop_bubble(key: Variant) -> void:
	if _bubbles.has(key):
		(_bubbles[key] as ClientBubble).queue_free()
		_bubbles.erase(key)


func _bubble(key: Variant) -> ClientBubble:
	if not _bubbles.has(key):
		var b := ClientBubble.new()
		_bubbles[key] = b
		_layer.add_child(b)
	return _bubbles[key]


@rpc("authority", "call_remote", "reliable")
func _rpc_say(id: int, text: String, tone: String, mood: float) -> void:
	var ped: Pedestrian = manager.peds.get(id)
	if ped == null:
		return
	var b: ClientBubble = _bubble(id)
	b.ped = ped
	b.far = BUBBLE_FAR
	b.who = name_for(id, ped.variant)
	b.tint = TEMPER_COLOR[temper_for(id, ped.variant)]
	b.mood = mood
	b.say(text, tone)


## Kwestia gracza: u niego na dole ekranu, u reszty dymek nad jego głową.
@rpc("authority", "call_remote", "reliable")
func _rpc_player_say(peer: int, text: String) -> void:
	var pl: Player = _player(peer)
	if pl == null:
		return
	var b: ClientBubble = _bubble("g%d" % peer)
	b.ped = pl
	b.far = BUBBLE_FAR
	b.own = pl.is_local
	b.who = "You" if pl.is_local else Net.get_player_name(peer)
	b.tint = UITheme.INK
	b.show_face = false
	b.say(text, "normal")


@rpc("authority", "call_remote", "reliable")
func _rpc_gesture(id: int, g: String) -> void:
	var ped: Pedestrian = manager.peds.get(id)
	if ped != null:
		ped.gesture = g


@rpc("authority", "call_remote", "reliable")
func _rpc_coins(who: String, amount: int, fine: bool = false) -> void:
	if fine:
		get_tree().call_group("hud", "show_alert", "%s: a fine of $%d!" % [who, absi(amount)], "CartoonRed")
		return
	get_tree().call_group("hud", "show_alert", ("%s gives +$%d" if amount > 0 else "%s gets $%d") % [who, absi(amount)], "CartoonGreen" if amount > 0 else "CartoonYellow")


@rpc("authority", "call_remote", "unreliable")
func _rpc_sfx(id: int, sound: String) -> void:
	var ped: Pedestrian = manager.peds.get(id)
	if ped == null:
		return
	if not _sfx.has(sound):
		_sfx[sound] = load("res://assets/audio/player/%s.wav" % sound)
	var p := AudioStreamPlayer3D.new()
	p.stream = _sfx[sound]
	p.unit_size = 5.0
	p.max_distance = 30.0
	p.pitch_scale = randf_range(0.9, 1.1)
	p.position = Vector3.UP
	p.finished.connect(p.queue_free)
	ped.add_child(p)
	p.play()
