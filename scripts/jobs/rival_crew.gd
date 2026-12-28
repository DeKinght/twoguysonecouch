class_name RivalCrew
extends Node
## Ekipa konkurencji na zleceniu: gdy wy nosicie meble, pod dom klienta podjeżdża bus innej firmy
## (RivalVan), z paki wyskakuje dwóch tragarzy i zaczyna wynosić te same rzeczy do siebie. Drobniejsze
## biorą w pojedynkę, meble we dwóch (Load). Po czasie, po kilku rzeczach albo gdy dostaną po głowie,
## wskakują do busa i uciekają. Czego nie odbijecie, zanim znikną, przepada (jak u złodzieja).
##
## JAK SIĘ BRONIĆ: zabrać rzecz z rąk albo z otwartej paki; przewrócić tragarza (F, wbiegnięcie, rzut) -
## upuszcza łup, a po GRIT upadkach ma dość; staranować busa - otwiera się klapa i wypadają graty;
## zastawić mu drogę i szarpać klapę (E). Pobici oddają wszystko sami. Tragarze też się biją: temu, kto
## im zabiera łup albo włazi na pakę, dają z barka.
##
## KIEDY: Company.server_rival_crew() decyduje na starcie zlecenia (im dawniej byli i im bardziej wkurzona
## firma, tym pewniej), a podjeżdżają dopiero, gdy ekipa graczy jest już na miejscu i jest co brać.
##
## SIEĆ: węzeł "Rivals" pod JobSession ("World/Job/Rivals" - ta sama ścieżka u wszystkich). Całość liczy host.
## Do klientów idzie pełny stan (_pack: bus, klapa, kto co niesie, co stoi w pace) po każdej zmianie, a
## _reconcile() doprowadza do niego scenę - także u kogoś, kto dołączył w trakcie.

enum { OFF, WAIT, DRIVE, OPEN, WORK, BOARD, ESCAPE }

const ID_BASE: int = 2_000_000
const MATES: int = 2
## Kto pracuje u konkurencji: rodzaj postaci -> waga (bez babci i turysty).
const STAFF: Dictionary = {"kark": 3.0, "ziomek": 3.0, "grubas": 2.0, "boss": 1.5, "nerd": 1.0, "taryfiarz": 1.5, "tonya": 1.0, "wazniak": 0.8,
		"mafiozo": 1.0}

## Od wejścia graczy na miejsce do wyjazdu busa konkurencji [s].
const DELAY := Vector2(45.0, 100.0)
const RETRY: float = 5.0
## Gracze są "na miejscu", gdy ktoś jest tak blisko domu [m].
const NEAR: float = 45.0
const MIN_ITEMS: int = 2            ## mniej rzeczy do wzięcia - nie opłaca im się
const WORK_TIME := Vector2(95.0, 125.0)
const QUOTA := Vector2i(2, 4)
const SHARE: float = 0.33           ## najwyżej taka część wartości ładunku
const SOLO_MASS: float = 22.0
const SOLO_SIZE: float = 1.2
const DUO_MASS: float = 85.0
const MAX_PATH: float = 48.0        ## dalej od busa nie chodzą [m trasy]
const GRIT: int = 2                 ## po tylu upadkach ma dość
const DRIVE_TIME: float = 110.0
const BOARD_TIME: float = 35.0
## Uciekli: tak daleko, gdy nikt nie widzi, albo tak daleko w ogóle [m].
const GONE_UNSEEN: float = 105.0
const GONE: float = 165.0

const WALK: float = 1.45
const CARRY: float = 1.2
const DUO: float = 0.95
const HURRY: float = 2.1
const STAIRS: float = 0.8           ## mnożnik tempa na schodach
## Rzeczy od tylu kg tragarze obchodzą, jeśli się da (cięższe od HouseNav.FURNITURE_MASS - zawsze).
const FINE_MASS: float = 1.0
## Tak daleko od drogi kolegi trzeba stać, żeby mógł przejść [m] (z rzeczą w rękach szerzej).
const PASS: float = 0.72
const PASS_LOAD: float = 0.2

## Testy: firma, która przyjedzie na pewno, i po ilu sekundach.
static var force_firm: int = -1
static var force_delay: float = -1.0


## Jeden z tragarzy (host).
class Mate extends RefCounted:
	var id: int = -1
	var i: int = 0
	var ped: Pedestrian = null
	var walk := NavWalker.new()
	var act: String = "inside"        ## inside, seek, task, chase, home, aboard, gone
	var t: float = 0.0
	var task: Task = null
	var grit: int = GRIT
	var down: bool = false
	var foe: Player = null
	var cool: float = 0.0             ## tyle nie bije
	var think: float = 0.0
	var idle: float = 0.0
	var say_t: float = 0.0
	var gest_t: float = 0.0
	var aside := Vector3.INF          ## tu przepuszcza kolegę (albo INF)
	var aside_t: float = 0.0
	var aside_cool: float = 0.0
	var slow_t: float = 0.0           ## tyle idzie za kolegą, nie wchodząc mu na pięty
	var slow: float = 1.0

	func ready() -> bool:
		return ped != null and is_instance_valid(ped) and ped.is_standing()


## Wynoszenie jednej rzeczy, przez jednego albo dwóch (host).
class Task extends RefCounted:
	var item: Grabbable
	var name: String
	var who: Array[Mate] = []         ## pierwszy prowadzi
	var stage: String = "go"          ## go, lift, haul, stow
	var t: float = 0.0
	var n: int = 0                    ## numer miejsca w pace
	var at: Transform3D
	var box: AABB
	var gap: float = 1.0              ## odległość między noszącymi
	var trail := PackedVector3Array() ## którędy szedł prowadzący


## Mebel niesiony we dwóch: wisi między nimi, dłuższym bokiem wzdłuż, uchwycony na wysokości pasa.
class Load extends Node3D:
	var a: Pedestrian
	var b: Pedestrian
	var _last := Transform3D.IDENTITY

	func begin_carry(_size: Vector3, _mass: float) -> void:
		for p: Pedestrian in [a, b]:
			p.begin_carry(Vector3(0.42, 0.3, 0.1), 20.0)

	func end_carry() -> void:
		for p in [a, b]:
			if is_instance_valid(p):
				(p as Pedestrian).end_carry()

	## [obrót rzeczy, wymiary po obrocie: szerokość, wysokość, długość] - wysokie kładą, a szerokie
	## i płaskie stawiają na bok (inaczej nie przeszłyby przez drzwi).
	static func lay(s: Vector3) -> Array:
		if s.y > 1.3 and s.y >= maxf(s.x, s.z):
			if s.x <= s.z:
				return [Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), Vector3(s.x, s.z, s.y)]
			return [Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)), Vector3(s.z, s.x, s.y)]
		var wide: float = minf(s.x, s.z)
		var turned: bool = s.x > s.z     # dłuższy bok wzdłuż drogi
		if wide > 1.0 and s.y < wide:
			if turned:
				return [Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(s.y, s.z, s.x)]
			return [Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(s.y, s.x, s.z)]
		if turned:
			return [Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(s.z, s.y, s.x)]
		return [Basis.IDENTITY, s]

	func carry_transform(size: Vector3) -> Transform3D:
		if not is_instance_valid(a) or not is_instance_valid(b):
			return _last
		var pa: Vector3 = a.global_position
		var pb: Vector3 = b.global_position
		var d: Vector3 = pa - pb
		if Vector2(d.x, d.z).length() < 0.15:
			d = -a.facing()
		var z: Vector3 = d.normalized()
		var x: Vector3 = Vector3.UP.cross(z).normalized()
		var lie: Array = lay(size)
		var hold: float = 0.44 * minf(a.head_height(), b.head_height())
		var mid: Vector3 = (pa + pb) * 0.5 + Vector3.UP * maxf(hold, (lie[1] as Vector3).y * 0.5 + 0.12)
		_last = Transform3D(Basis(x, z.cross(x), z) * (lie[0] as Basis), mid)
		return _last


## Miejsce na ziemi, w które leci wypadająca albo wyrzucana rzecz.
class Spot extends Node3D:
	func begin_carry(_size: Vector3, _mass: float) -> void:
		pass

	func end_carry() -> void:
		pass

	func carry_transform(_size: Vector3) -> Transform3D:
		return global_transform


# Stan u wszystkich (_pack / _reconcile).
var firm: int = -1
var phase: int = OFF
var van_id: int = -1
var door: bool = false
var mate_ids := PackedInt32Array()
var links: Dictionary = {}          ## ścieżka rzeczy -> kto ją trzyma: "p<id>", "d<id>_<id>", "s<miejsce>", "x<miejsce>"
var slots: Dictionary = {}          ## numer -> ustawienie w pace
var spots: Dictionary = {}          ## numer -> ustawienie w świecie

var _nodes: Dictionary = {}         ## klucz "d..." / "x..." -> Node3D
var _ours: Dictionary = {}          ## ścieżka -> Grabbable (u kogo już ustawiliśmy niosącego)
var _dirty: bool = false
var _synced: bool = false
var _ask_t: float = 0.0
var _dressed: Dictionary = {}       ## id pieszego -> węzeł, który już przebraliśmy
var _bubbles: Dictionary = {}       ## id pieszego (0 = kierowca) -> ClientBubble
var _layer: CanvasLayer

# Host.
var house: JobHouse
var mates: Array[Mate] = []
var tasks: Array[Task] = []
var stolen: Array[String] = []      ## co przepadło na dobre
var _rng := RandomNumberGenerator.new()
var _manager: PedestrianManager
var _traffic: TrafficManager
var _nav: HouseNav                  ## omija ciężkie meble - tędy da się przejść na pewno
var _fine: HouseNav                 ## omija też krzesła, kartony i lampy - tędy chodzą, gdy tylko się da
var _nav_ready: bool = false
var _t: float = 0.0
var _delay: float = -1.0
var _work_left: float = 0.0
var _quota: int = 0
var _taken: int = 0
var _taken_value: float = 0.0
var _cap: float = 0.0
var _touched: bool = false          ## cokolwiek wynieśli
var _next_n: int = 0
var _booked: Dictionary = {}        ## numer -> AABB (zajęte i obiecane miejsca w pace)
var _skip: Dictionary = {}          ## id rzeczy -> do kiedy ich nie biorą [ms]
var _furn_t: float = 0.0
var _check_t: float = 0.0
var _airborne: Array = []           ## [[ścieżka, ile jeszcze leci, prędkość na koniec]]
var _given_up: bool = false
var _won_said: bool = false
var _yanks: Array[float] = []
var _pass_t: float = 0.0
var _open_t: float = 0.0
var _kick_t: float = 0.0
var _rammed_t: float = -10.0
var _parked_at: Vector3
var _off_road_t: float = 0.0
# Ulica przed domem.
var _dist: Dictionary = {}
var _din: int = 0
var _along: Vector3
var _gate: Vector3
var _spot: Array = []               ## [moduł, środek busa]
var _last_line: Dictionary = {}


func setup(pickup: JobHouse) -> void:
	house = pickup


func _ready() -> void:
	_rng.randomize()
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	if multiplayer.is_server():
		_synced = true
		add_to_group("rival_talk")
		_host_init.call_deferred()


func _exit_tree() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if _manager != null and is_instance_valid(_manager):
		for m: Mate in mates:
			_manager.despawn(m.id)
	if _traffic != null and is_instance_valid(_traffic) and van_id >= 0:
		_traffic.despawn(van_id)
	for n: HouseNav in [_nav, _fine]:
		if n != null:
			n.free_rids()


## Ekipa konkurencji w trwającym zleceniu (albo null).
static func of(tree: SceneTree) -> RivalCrew:
	var s := tree.get_first_node_in_group("job") as JobSession
	return s.rivals() if s != null else null


func session() -> JobSession:
	return get_parent() as JobSession


func firm_name() -> String:
	return String(RivalCatalog.RIVALS[firm]["name"]) if firm >= 0 else ""


## Są na miejscu albo uciekają (złodziej wtedy nie zaczyna).
func active() -> bool:
	return phase >= DRIVE


func van() -> RivalVan:
	var world: Node = session().get_parent() if session() != null else null
	var t := world.get_node_or_null("Traffic") as TrafficManager if world != null else null
	return t.cars.get(van_id) as RivalVan if t != null and van_id >= 0 else null


## Znaczek na kompasie: bus pod domem albo uciekający z łupem.
func target_position() -> Variant:
	var v: RivalVan = van()
	if v == null or phase < OPEN or (phase == ESCAPE and slots.is_empty()):
		return null
	return v.global_position


## Pasek w HUD: co się dzieje i co z tym zrobić.
func notice() -> String:
	var held := PackedStringArray()
	for path in _ours:
		if is_instance_valid(_ours[path]) and String(links.get(path, "")).begins_with("s"):
			held.append((_ours[path] as Grabbable).item_name)
	match phase:
		OPEN, WORK, BOARD:
			var tip: String = "Knock them down [%s] or take the loot off their van" % Settings.event_text("shove")
			return "The %s crew is taking the furniture%s!  %s" % [firm_name(), " (in their van: %d)" % held.size() if not held.is_empty() else "", tip]
		ESCAPE:
			if not held.is_empty():
				return "The %s crew is getting away with: %s%s!  Ram their van" % [firm_name(), ", ".join(held.slice(0, 2)),
						" (+%d)" % (held.size() - 2) if held.size() > 2 else ""]
	return ""


# --- Stan u wszystkich ----------------------------------------------------------------------------

func _pack() -> Dictionary:
	return {"firm": firm, "phase": phase, "van": van_id, "door": door, "mates": mate_ids, "links": links,
			"slots": slots, "spots": spots}


## Host: coś się zmieniło - ustawia u siebie i rozsyła.
func _sync() -> void:
	_reconcile()
	WorldGenerator.tell_crew(self, &"_rpc_state", [_pack()], false)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_rpc_state.rpc_id(multiplayer.get_remote_sender_id(), _pack())


@rpc("authority", "call_remote", "reliable")
func _rpc_state(s: Dictionary) -> void:
	_synced = true
	firm = clampi(int(s.get("firm", -1)), -1, RivalCatalog.RIVALS.size() - 1)
	phase = int(s.get("phase", OFF))
	van_id = int(s.get("van", -1))
	door = bool(s.get("door", false))
	mate_ids = s.get("mates", PackedInt32Array())
	links = s.get("links", {})
	slots = s.get("slots", {})
	spots = s.get("spots", {})
	_reconcile()


## Doprowadza scenę do stanu: klapa, miejsca w pace, kto co niesie. Czego jeszcze nie ma (bus albo tragarz
## dopiero dojdzie z sieci), to spróbuje ustawić w następnej klatce.
func _reconcile() -> void:
	_dirty = false
	var v: RivalVan = van()
	if v == null and van_id >= 0:
		_dirty = true
	if v != null:
		v.set_door(door)
		for n: int in slots:
			v.put_slot(n, slots[n])
	for path: String in _ours.keys():
		if links.has(path):
			continue
		if is_instance_valid(_ours[path]):
			var it := _ours[path] as Grabbable
			if it.carrier != null and not it._destroyed:
				it.set_carrier(null)
		_ours.erase(path)
	for path: String in links:
		var it := get_node_or_null(path) as Grabbable
		if it == null or it._destroyed:
			continue
		var holder: Node3D = _holder(links[path], v)
		if holder == null:
			_dirty = true
			continue
		if it.carrier != holder:
			it.set_carrier(holder)
		_ours[path] = it
	if v != null:
		for n: int in v.slots.keys():
			if not slots.has(n):
				v.remove_slot(n)
	var used: Array = links.values()
	for key: String in _nodes.keys():
		if not key in used:
			(_nodes[key] as Node3D).queue_free()
			_nodes.erase(key)


func _holder(key: String, v: RivalVan) -> Node3D:
	var rest: String = key.substr(1)
	match key[0]:
		"p":
			return _ped(int(rest))
		"s":
			return v.slots.get(int(rest)) if v != null else null
		"x":
			if not _nodes.has(key):
				var spot := Spot.new()
				spot.transform = spots.get(int(rest), Transform3D.IDENTITY)
				add_child(spot)
				_nodes[key] = spot
			return _nodes[key]
		"d":
			var ids: PackedStringArray = rest.split("_")
			var a: Pedestrian = _ped(int(ids[0]))
			var b: Pedestrian = _ped(int(ids[1]))
			if a == null or b == null:
				return null
			var l: Load = _nodes.get(key)
			if l == null:
				l = Load.new()
				add_child(l)
				_nodes[key] = l
			l.a = a
			l.b = b
			return l
	return null


func _ped(id: int) -> Pedestrian:
	var m: PedestrianManager = PedestrianManager.instance
	return m.peds.get(id) as Pedestrian if m != null else null


func _process(delta: float) -> void:
	if not _synced:
		_ask_t -= delta
		if _ask_t <= 0.0:
			_ask_t = 1.0
			_rpc_ask.rpc_id(1)
	for id: int in mate_ids:
		var pd: Pedestrian = _ped(id)
		if pd != null and _dressed.get(id) != pd:
			_dressed[id] = pd
			pd.crew = true
			PedLook.dress(pd.model, pd.variant, uniform(pd.variant, id, RivalCatalog.RIVALS[firm]["color"]))
	for id: int in _bubbles:
		(_bubbles[id] as ClientBubble).ped = _ped(id) if id > 0 else van()


## Kolory jak zwykłego przechodnia, ale góra i czapka firmowe, a spodnie robocze.
static func uniform(variant: int, look: int, color: Color) -> Array[String]:
	var out: Array[String] = PedLook.roll(variant, look)
	out[PedLook.TOP] = color.darkened(0.1).to_html(false)
	out[PedLook.BOTTOM] = "2c313a"
	if PedLook.BASE[variant][PedLook.HAT] != "":
		out[PedLook.HAT] = color.darkened(0.35).to_html(false)
	if String(Pedestrian.VARIANTS[variant]["name"]) == "boss":  # koszula w pasy
		out[PedLook.EXTRA1] = color.lightened(0.35).to_html(false)
		out[PedLook.EXTRA2] = color.darkened(0.3).to_html(false)
		out[PedLook.HAIR] = "f0ece2"
	return out


# --- Komunikaty -----------------------------------------------------------------------------------

func _send(method: String, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)      # tylko do tych, którzy mają już to miasto


func _tell(text: String, style: String) -> void:
	_send("_rpc_alert", [text, style])


@rpc("authority", "call_local", "reliable")
func _rpc_alert(text: String, style: String) -> void:
	get_tree().call_group("hud", "show_alert", text, style)


## Kwestia tragarza (m) albo kierowcy (null).
func _say(m: Mate, key: String, item: String = "", tone: String = "normal") -> void:
	var id: int = m.id if m != null else 0
	if m != null:
		# Zwykłe gadanie po kolei (dymki by na siebie weszły); krzyki - od razu.
		if key in ["take", "loaded", "duo"] and mates.any(func(o: Mate) -> bool: return o.say_t > 0.0):
			return
		m.say_t = 3.5
	var variant: int = m.ped.variant if m != null and is_instance_valid(m.ped) else 1
	var line: String = RivalLines.pick(_rng, key, variant, firm_name(), item, _last_line.get(id, ""))
	if line == "":
		return
	_last_line[id] = line
	_send("_rpc_say", [id, line, tone])


@rpc("authority", "call_local", "reliable")
func _rpc_say(id: int, text: String, tone: String) -> void:
	if firm < 0:
		return
	var b: ClientBubble = _bubbles.get(id)
	if b == null:
		b = ClientBubble.new()
		b.show_face = false
		b.far = 26.0
		b.who = firm_name() if id > 0 else "%s (kierowca)" % firm_name()
		b.tint = RivalCatalog.RIVALS[firm]["color"]
		_layer.add_child(b)
		_bubbles[id] = b
	b.ped = _ped(id) if id > 0 else van()
	b.say(text, tone)


func _gesture(m: Mate, g: String, time: float = 1.2) -> void:
	m.gest_t = time
	_send("_rpc_gesture", [m.id, g])


@rpc("authority", "call_local", "reliable")
func _rpc_gesture(id: int, g: String) -> void:
	var pd: Pedestrian = _ped(id)
	if pd != null:
		pd.gesture = g


## Gracz zagadał tragarza (PedSocial).
func on_talk(ped: Pedestrian, _pl: Player, _what: String) -> void:
	for m: Mate in mates:
		if m.ped == ped and m.say_t <= 0.0:
			_say(m, "talk")


# --- Host: przygotowanie --------------------------------------------------------------------------

func _host_init() -> void:
	firm = force_firm if force_firm >= 0 else Company.server_rival_crew(session().job)
	if firm < 0 or house == null:
		firm = -1
		return
	for i in 3:
		await get_tree().physics_frame
	while is_inside_tree() and (PedestrianManager.instance == null or not PedestrianManager.instance._graph_ready):
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	_manager = PedestrianManager.instance
	_traffic = _manager.traffic
	if not _find_street():
		firm = -1
		return
	_nav = HouseNav.new()
	_nav.build(house, true)
	_fine = _nav.fine_copy(FINE_MASS)
	for n: HouseNav in [_nav, _fine]:
		n.refresh_furniture()
	for i in 180:
		if _nav.synced() and _fine.synced():
			break
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	_cap = float(JobCatalog.cargo_value(session().job)) * SHARE
	phase = WAIT
	_nav_ready = true


## Ulica przed domem: kierunek, w którym dom jest po prawej (po tej stronie staną), i jego środek na pasie.
func _find_street() -> bool:
	var front: Vector3 = house.global_transform * Vector3(0.0, 0.0,
			float(house.get_meta("street_z", -JobHouse.LOT_SIZE.y * 0.5)) - WorldGenerator.M * 0.5)
	var m: Vector2i = _traffic.nearest_road(front)
	if m.x == -99999 or NavWalker.flat(_traffic.gen._center(m), front) > WorldGenerator.M * 1.5:
		return false
	for d: int in WorldGenerator.DIRS:
		if _traffic.dir3(d).cross(Vector3.UP).dot(house.global_basis.z) > 0.9:
			_din = d
	if _din == 0:
		return false
	_along = _traffic.dir3(_din)
	var lane: Vector3 = _traffic.gen._center(m) + _along.cross(Vector3.UP) * TrafficManager.LANE
	_gate = lane + _along * (front - lane).dot(_along)
	_gate = _traffic.gen.on_ground(_gate)
	return true


## Najlepsze miejsce postoju: [moduł, środek busa] albo []. `from` - najmniej tyle metrów za bramą domu.
func _pick_spot(from: float = -INF) -> Array:
	var best: Array = []
	var best_cost: float = INF
	var inside: Vector3 = _nav.closest(house.global_transform * Vector3(0.0, 0.2, 0.0))
	for i in range(-7, 8):
		var s: float = i * 2.0 + 3.0
		if s < from:
			continue
		var p: Vector3 = _traffic.gen.on_ground((_gate + _along * s) * Vector3(1, 0, 1))  # bez tego wzgórze liczyło się dwa razy
		var m: Vector2i = _module_at(p)
		if not _straight(m) or not _clear(p):
			continue
		var foot: Vector3 = _nav.closest(p - _along * (Van.HINGE_U.z * -RivalVan.S + 1.85))
		if foot.distance_to(p) > 6.0:
			continue
		var way: float = _nav.path_length(foot, inside)
		var cost: float = way if way < INF else 60.0 + absf(s - 4.0)
		if _traffic.gen.terrain != null and not _traffic.gen.terrain.is_flat(m):
			cost += 25.0  # na pochyłym staje, tylko gdy nie ma gdzie indziej
		if cost < best_cost:
			best_cost = cost
			best = [m, p]
	return best


func _module_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - WorldGenerator.ORIGIN.x) / WorldGenerator.M), roundi((p.z - WorldGenerator.ORIGIN.y) / WorldGenerator.M))


## Prosty kawałek ulicy wzdłuż domu (nie skrzyżowanie i nie zakręt).
func _straight(m: Vector2i) -> bool:
	var mask: int = _traffic._mask.get(m, 0)
	return mask & _din and mask & TrafficManager.opposite(_din) and not _traffic.is_junction(m) \
			and not _traffic.gen.curves.at.has(m)


## Czy bus razem z rampą zmieści się na pasie w punkcie `p` (stojące auta, wasz bus, kosze na jezdni).
func _clear(p: Vector3) -> bool:
	var c: Vector3 = p - _along * (RivalVan.TAIL * 0.5)
	for o: Array in _traffic.obstacles:
		if o[3] == TrafficManager.OBS_PED or (o[2] as Vector3).length() > 1.0 or (is_instance_valid(o[4]) and o[4] is RivalVan):
			continue
		if TrafficCar._obb_hit(c, _along, Vector2(1.45, 2.9 + RivalVan.TAIL * 0.5), o[0], o[6], o[5]):
			return false
	return true


# --- Host: pętla ----------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if _dirty:
		_reconcile()
	if not multiplayer.is_server() or not _nav_ready or phase == OFF:
		return
	_t += dt
	_track_links()
	_tick_airborne(dt)
	match phase:
		WAIT:
			_tick_wait(dt)
		DRIVE:
			_tick_drive(dt)
		OPEN:
			_tick_open(dt)
		WORK, BOARD:
			_tick_work(dt)
		ESCAPE:
			_tick_escape(dt)


func _set_phase(p: int) -> void:
	phase = p
	_t = 0.0
	_sync()


func _tick_wait(dt: float) -> void:
	_check_t -= dt
	if _check_t > 0.0:
		return
	_check_t = 0.5
	var here: float = _traffic._nearest_player_dist(house.global_position)
	if _delay < 0.0:
		if here < 16.0:
			_delay = force_delay if force_delay >= 0.0 else _rng.randf_range(DELAY.x, DELAY.y)
		return
	_delay -= 0.5
	if _delay > 0.0:
		return
	_delay = RETRY
	if here > NEAR or _manager.thief.phase != PedThief.NONE:
		return
	if _candidates().size() < MIN_ITEMS:
		return
	_set_out()


## Bus rusza: stoi już kilka ulic dalej, gdzie nikt go nie widzi.
func _set_out() -> bool:
	_spot = _pick_spot()
	if _spot.is_empty():
		return false
	_dist = _traffic.distances_to(_spot[0], _din)
	var keys: Array = _dist.keys()
	keys.shuffle()
	var from: Vector3i = Vector3i.ZERO
	var found: bool = false
	for far: Vector2i in [Vector2i(7, 16), Vector2i(5, 40)]:
		for k: Vector3i in keys:
			var d: int = _dist[k]
			var m := Vector2i(k.x, k.y)
			if d < far.x or d > far.y or not m in _traffic._spawnable:
				continue
			var h: Vector3 = _traffic.dir3(k.z)
			var p: Vector3 = _traffic.gen.on_ground(_traffic.gen._center(m) + h.cross(Vector3.UP) * TrafficManager.LANE)
			if _traffic._nearest_player_dist(p) < 38.0 or _traffic.seen_by_anyone(_traffic.car_points(p, h, 2.9)) \
					or not _free_road(p):
				continue
			from = k
			found = true
			break
		if found:
			break
	if not found:
		return false
	var v: RivalVan = _traffic.spawn_rival(firm, Vector2i(from.x, from.y), from.z)
	v.bumped.connect(_on_bumped)
	v.yanked.connect(_on_yanked)
	v.drive_to(_spot[0], _din, _spot[1])
	van_id = v.id
	Company.server_rival_crew_came()
	_quota = _rng.randi_range(QUOTA.x, QUOTA.y)
	_work_left = _rng.randf_range(WORK_TIME.x, WORK_TIME.y)
	_set_phase(DRIVE)
	return true


func _free_road(p: Vector3) -> bool:
	for car: TrafficCar in _traffic.cars.values():
		if car.global_position.distance_to(p) < 12.0:
			return false
	for o: Array in _traffic.obstacles:
		if o[3] != TrafficManager.OBS_ITEM and (o[0] as Vector3).distance_to(p) < 12.0:
			return false
	return true


func _tick_drive(dt: float) -> void:
	var v: RivalVan = van()
	if v == null:
		_finish()
		return
	if v.halted:
		_arrive(v)
		return
	var to_gate: float = v.global_position.distance_to(_gate)
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 1.0
		# Ktoś zajął miejsce - szuka następnego, zanim dojedzie.
		if to_gate < 50.0 and v.stop_distance() > 5.0 and not _clear(_spot[1]):
			var next: Array = _pick_spot()
			if not next.is_empty() and v.stop_distance() < INF \
					and (next[1] as Vector3 - v.global_position).dot(_along) < 6.0 and v.forward().dot(_along) > 0.9:
				next = _pick_spot((v.global_position - _gate).dot(_along) + 6.0)
			if not next.is_empty():
				_spot = next
				v.drive_to(next[0], _din, next[1])
	if (v.stalled > 4.0 or _t > DRIVE_TIME) and to_gate < 22.0 and v.forward().dot(_along) > 0.8:
		v.stop_here()  # zastawione - staje, gdzie stoi
	elif _t > DRIVE_TIME:
		v.keep = false  # nie dojechali; zniknie jak zwykłe auto
		_traffic._kept_count -= 1
		van_id = -1
		_finish()


func _arrive(v: RivalVan) -> void:
	_parked_at = v.global_position
	mates.clear()
	mate_ids.clear()
	for i in MATES:
		var m := Mate.new()
		m.i = i
		m.id = _new_id(i)
		var spot: Vector3 = v.stand_spot(i)
		m.ped = _manager.spawn_special(m.id, spot, atan2(v.forward().x, v.forward().z))
		m.ped.speed_base = 1.0
		m.ped.side = 0.0
		m.ped.boards = [v.get_rid()] as Array[RID]
		m.ped.ground_every = true
		m.ped.global_position = spot
		m.ped._ground_y = spot.y
		m.ped.goal = spot
		m.walk.nav = _fine
		m.walk.ahead = 0.6
		m.walk.stop(m.ped)
		mates.append(m)
		mate_ids.append(m.id)
	_traffic.honk(v)
	_set_phase(OPEN)


## Numer pieszego odpowiedniego rodzaju (wygląd wynika z numeru). Każdy z ekipy jest innym rodzajem postaci.
func _new_id(i: int) -> int:
	var staff: Dictionary = STAFF.duplicate()
	for m: Mate in mates:
		staff.erase(String(Pedestrian.VARIANTS[m.ped.variant]["name"]))
	var total: float = 0.0
	for w: float in staff.values():
		total += w
	var x: float = _rng.randf() * total
	var want: String = staff.keys()[0]
	for n: String in staff:
		x -= float(staff[n])
		if x <= 0.0:
			want = n
			break
	var id: int = ID_BASE + _rng.randi_range(0, 400000) * 2 + i
	while String(Pedestrian.VARIANTS[Pedestrian.variant_for(id)]["name"]) != want or _manager.peds.has(id):
		id += 2
	return id


func _tick_open(dt: float) -> void:
	var v: RivalVan = van()
	if v == null:
		_finish()
		return
	_guard_mates(dt)
	if not door and _t > 0.6 and (v.ramp_clear() or _t > 14.0):
		door = true
		_open_t = 0.0
		_sync()
		_tell("Competition! The %s crew pulled up to the house and they're going for your furniture!" % firm_name(), "CartoonRed")
		_client("rivals")
	if v.door_ready():
		_say(mates[0], "arrive")
		_furn_t = 0.0
		_set_phase(WORK)


## Kończą robotę: do busa.
func _call_off(why: String) -> void:
	if phase != WORK:
		return
	var v: RivalVan = van()
	if v != null:
		_traffic.honk(v)
	for m: Mate in mates:
		m.idle = 0.0
	if why == "empty":
		_say(mates[0], "empty")
	elif why == "leave":
		_say(mates[_rng.randi_range(0, mates.size() - 1)], "leave")
	_set_phase(BOARD)


func _tick_work(dt: float) -> void:
	var v: RivalVan = van()
	if v == null:
		_finish()
		return
	# Bus wywrócony albo zepchnięty z miejsca.
	if v.global_basis.y.y < 0.55:
		_off_road_t += dt
		if _off_road_t > 1.5:
			_abandon()
			return
	else:
		_off_road_t = 0.0
	_furn_t -= dt
	if _furn_t <= 0.0:
		_furn_t = 1.5
		var blocks: Array = _blocks(v)
		for n: HouseNav in [_nav, _fine]:
			n.refresh_furniture(blocks)
	if phase == WORK:
		_work_left -= dt
		var up: int = mates.filter(func(m: Mate) -> bool: return m.grit > 0 and m.act != "gone").size()
		if up == 0:
			_given_up = true
			_call_off("beaten")
		elif _work_left <= 0.0 or _taken >= _quota or _taken_value >= _cap or v.global_position.distance_to(_parked_at) > 9.0:
			_call_off("leave")
		elif _t > 8.0 and tasks.is_empty() and mates.all(func(m: Mate) -> bool: return m.act != "seek" or m.idle > 7.0) \
				and mates.any(func(m: Mate) -> bool: return m.act == "seek"):
			_call_off("leave" if _touched else "empty")
	_guard_mates(dt)
	_guard_hold(v)
	_tick_passing(v, dt)
	for m: Mate in mates:
		_tick_mate(m, v, dt)
	for task: Task in tasks.duplicate():
		if task in tasks:
			_tick_task(task, v, dt)
	if phase == BOARD:
		_tick_board(v, dt)


## Auta stojące przed domem (i nasz bus z rampą) jako przeszkody w chodzeniu.
func _blocks(v: RivalVan) -> Array:
	var out: Array = []
	var t: Transform3D = v.global_transform
	out.append([t.translated_local(Vector3(0.0, 1.0, 0.0)), Vector3(v.half_w, 1.0, v.half_l)])
	out.append([t.translated_local(Vector3(0.0, 0.5, RivalVan.BACK - 0.65)), Vector3(0.95, 0.5, 0.75)])
	for o: Array in _traffic.obstacles:
		if o[3] == TrafficManager.OBS_PED or o[3] == TrafficManager.OBS_ITEM or o[4] == v or (o[2] as Vector3).length() > 0.3:
			continue
		if not _nav.in_area(o[0], 3.0):
			continue
		var f: Vector3 = o[6]
		out.append([Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), (o[0] as Vector3) + Vector3.UP), Vector3((o[5] as Vector2).x, 1.0, (o[5] as Vector2).y)])
	return out


# --- Host: tragarze -------------------------------------------------------------------------------

## Wspólne dla każdej fazy: kto leży, kto wstał, odliczanie.
func _guard_mates(dt: float) -> void:
	for m: Mate in mates:
		m.t += dt
		m.cool -= dt
		m.say_t -= dt
		if m.act == "gone":
			continue
		if not is_instance_valid(m.ped) or not _manager.peds.has(m.id):
			_cancel(m.task)
			m.act = "gone"
			continue
		if m.gest_t > 0.0:
			m.gest_t -= dt
			if m.gest_t <= 0.0:
				_gesture(m, "", 0.0)
		if m.ped.state == Pedestrian.DOWN:
			if not m.down:
				m.down = true
				_on_down(m)
		elif m.down and m.ped.is_standing():
			m.down = false
			_on_up(m)


func _on_down(m: Mate) -> void:
	m.grit -= 1
	var had: Task = m.task
	if had != null and had.stage in ["lift", "haul"]:
		var other: Mate = had.who[0] if had.who[0] != m else (had.who[1] if had.who.size() > 1 else null)
		if other != null:
			_say(other, "partner", "", "angry")
	_cancel(had)
	m.act = "seek" if phase != BOARD else "home"
	m.foe = null
	m.ped.chasing = null
	_gesture(m, "", 0.0)


func _on_up(m: Mate) -> void:
	m.ped._hurry_t = 0.0
	m.ped._flee = false
	m.idle = 0.0
	m.walk.stop(m.ped)
	if m.grit <= 0:
		_say(m, "beaten", "", "angry")
		m.act = "home"
		return
	_say(m, "knocked", "", "angry")
	var pl: Player = Net.get_player(m.ped.hit_by) if m.ped.hit_by != 0 else null
	m.ped.hit_by = 0
	if pl != null and pl.global_position.distance_to(m.ped.global_position) < 7.0:
		_chase(m, pl)


func _chase(m: Mate, pl: Player) -> void:
	if m.cool > 0.0 or m.grit <= 0 or pl == null or not m.ready() or not _can_hit(pl):
		return
	_cancel(m.task)
	m.act = "chase"
	m.t = 0.0
	m.think = 0.0
	m.foe = pl


func _can_hit(pl: Player) -> bool:
	return is_instance_valid(pl) and not pl.is_down() and pl.vehicle == null and pl.gear.couch == null


func _tick_chase(m: Mate, v: RivalVan, dt: float) -> void:
	if m.t > 5.5 or not _can_hit(m.foe):
		m.foe = null
		m.ped.chasing = null
		m.act = "seek"
		m.walk.stop(m.ped)
		return
	var to: Vector3 = m.foe.global_position
	m.ped.chasing = m.foe
	# Kto wlazł na mebel, tego dosięgnie z najbliższego miejsca, do którego da się dojść.
	var reach: float = 1.25 if m.walk.moving or m.t < 0.5 else 1.9
	if NavWalker.flat(to, m.ped.global_position) < reach and absf(to.y - m.ped.global_position.y) < 1.1:
		m.ped.face_on = true
		m.ped.face_target = to
		_gesture(m, "shove", 0.9)
		_say(m, "shove" if not v.in_hold(to) else "inside", "", "angry")
		_manager.social._strike(m.ped, m.foe)
		m.cool = 9.0
		m.foe = null
		m.ped.chasing = null
		m.act = "seek"
		m.walk.stop(m.ped)
		return
	m.think -= dt
	if m.think <= 0.0:
		m.think = 0.3
		if not m.walk.follow(m.ped, _route.bind(to), 2.5, 0.8):
			m.t = 99.0


## Gracz na pace: wolny tragarz idzie go wyprosić.
func _guard_hold(v: RivalVan) -> void:
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl == null or not is_instance_valid(pl) or not v.in_hold(pl.global_position) or not _can_hit(pl):
			continue
		var best: Mate = null
		for m: Mate in mates:
			if m.act == "chase" and m.foe == pl:
				return
			if m.cool > 0.0 or m.grit <= 0 or not m.ready() or (m.task != null and m.task.stage != "go"):
				continue
			if m.act in ["seek", "task", "home", "aboard"] and m.ped.global_position.distance_to(v.global_position) < 9.0:
				if best == null or m.ped.global_position.distance_to(pl.global_position) < best.ped.global_position.distance_to(pl.global_position):
					best = m
		if best != null:
			_chase(best, pl)


func _tick_mate(m: Mate, v: RivalVan, dt: float) -> void:
	if m.act == "gone":
		return
	m.ped.load_rids.clear()
	if m.task != null and m.task.stage == "haul" and is_instance_valid(m.task.item) and not v.in_hold(m.ped.global_position, 1.2):
		m.ped.load_rids.append(m.task.item.get_rid())
	if phase == BOARD and m.act == "seek":
		m.act = "home"
	match m.act:
		"inside":
			if phase == WORK and m.ready() and _t > 0.3 + m.i * 1.3:
				m.act = "seek"
			elif phase == BOARD:
				m.act = "aboard"
		"seek":
			m.idle += dt
			m.think -= dt
			if m.ready() and m.think <= 0.0:
				m.think = 0.5
				_seek(m, v)
		"chase":
			_tick_chase(m, v, dt)
		"home":
			if m.ready() and not m.walk.moving:
				if v.in_hold(m.ped.global_position):
					m.act = "aboard"
				elif not m.walk.follow(m.ped, _route_home.bind(m.i), HURRY if m.grit > 0 else 2.6, 0.5):
					_leave_on_foot(m)
					return
		"aboard":
			m.ped.face_on = true
			m.ped.face_target = v.ramp_foot(3.0)
			if not v.in_hold(m.ped.global_position, 0.3):
				m.act = "home"
	var leads: bool = m.task == null or m.task.stage != "haul" or m.task.who[0] == m
	if m.aside != Vector3.INF:
		_wait_aside(m)
	elif leads:
		if m.walk.steer(m.ped, dt) and m.act == "home":
			m.idle += 1.0
			if m.idle > 3.0:
				_leave_on_foot(m)
				return
		if m.walk.on_stairs():
			m.ped.speed_mult *= STAIRS
		if m.slow_t > 0.0:
			m.slow_t -= dt
			m.ped.speed_mult *= m.slow
		m.walk.open_doors(m.ped)
	if m.act in ["seek", "inside", "aboard", "home"] and not m.walk.moving and m.act != "aboard":
		m.ped.face_target = _nearest_view(m.ped.global_position)


func _nearest_view(p: Vector3) -> Vector3:
	var best: Vector3 = _gate
	var best_d: float = 12.0
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl != null and is_instance_valid(pl) and pl.global_position.distance_to(p) < best_d:
			best_d = pl.global_position.distance_to(p)
			best = pl.global_position
	return best


## Nie wsiadł (zastawiona rampa, brak drogi) - odchodzi piechotą jak zwykły przechodzień.
func _leave_on_foot(m: Mate) -> void:
	_cancel(m.task)
	m.act = "gone"
	if not is_instance_valid(m.ped):
		return
	m.walk.stop(m.ped)
	m.ped.boards.clear()
	m.ped.ground_every = false
	m.ped.persistent = false
	m.ped.busy = false
	m.ped.has_goal = false
	m.ped.face_on = false
	m.ped.chasing = null
	m.ped.collision_layer = Pedestrian.LAYER
	m.ped.speed_mult = 1.2
	m.ped._to_sidewalk()


# --- Host: mijanie się ----------------------------------------------------------------------------

## Dwóch na jednej drodze: ten z pustymi rękami schodzi z drogi, zanim się zderzą, i czeka, aż kolega przejdzie.
## (Zwykłe omijanie pieszych rozpychało ich o ściany i meble - w domu nie ma na to miejsca.)
func _tick_passing(v: RivalVan, dt: float) -> void:
	for m: Mate in mates:
		m.aside_cool -= dt
		if m.aside == Vector3.INF:
			continue
		m.aside_t += dt
		var other: Mate = _colleague(m)
		if m.aside_t > 7.0 or not m.ready() or not m.walk.moving or other == null or not other.ready() \
				or (m.aside_t > 0.8 and _way_clear(m, other)):
			_step_back_in(m)
	_pass_t -= dt
	if _pass_t > 0.0:
		return
	_pass_t = 0.15
	for m: Mate in mates:
		var other: Mate = _colleague(m)
		if other == null or m.aside != Vector3.INF or other.aside != Vector3.INF or not _yields(m, other):
			continue
		if not other.walk.moving or m.act == "chase" or not m.ready() or not other.ready():
			continue
		if not m.walk.moving:
			# Stoi i czeka na robotę akurat na drodze kolegi - przesuwa się.
			if m.act == "seek" and _will_meet(m, other):
				var free: Vector3 = _side_spot(m, other, v)
				if free != Vector3.INF and NavWalker.flat(free, m.ped.global_position) > 0.2:
					m.walk.follow(m.ped, _route.bind(free), WALK, 0.2)
			continue
		if m.ped.yoke != null or m.aside_cool > 0.0 or not _will_meet(m, other):
			continue
		var mine: Vector3 = m.ped.vel
		var alongside: bool = mine.length() > 0.3 and other.ped.vel.length() > 0.3 \
				and mine.normalized().dot(other.ped.vel.normalized()) > 0.5
		if alongside or m.walk.goal.distance_to(other.walk.goal) < 1.6:
			# W tę samą stronę albo w to samo miejsce: kto ma dalej, zostaje z tyłu.
			var last: Mate = other
			if m.slow_t > 0.0 or (other.slow_t <= 0.0 and m.walk.left() >= other.walk.left()):
				last = m
			last.slow_t = 0.4
			last.slow = 0.35 if m.ped.global_position.distance_to(other.ped.global_position) < 1.5 else 0.65
			continue
		var spot: Vector3 = _side_spot(m, other, v)
		if spot != Vector3.INF:
			m.aside = spot
			m.aside_t = 0.0
		elif _on_ramp(v, m.ped.global_position):
			other.slow_t = 0.4   # schodzi z rampy - kolega chwilę czeka na dole
			other.slow = 0.15


func _colleague(m: Mate) -> Mate:
	for o: Mate in mates:
		if o != m and o.act != "gone" and is_instance_valid(o.ped):
			return o
	return null


## Kto ustępuje: ten bez ładunku, a przy równych - drugi.
func _yields(m: Mate, other: Mate) -> bool:
	var a: int = 1 if m.task != null and m.task.stage == "haul" else 0
	var b: int = 1 if other.task != null and other.task.stage == "haul" else 0
	return a < b or (a == b and m.i > other.i)


func _room_for(m: Mate, other: Mate) -> float:
	var out: float = PASS
	for k: Mate in [m, other]:
		if k.task != null and k.task.stage == "haul":
			out += PASS_LOAD
	return out


## Czy idąc dalej tak jak teraz, zderzą się w ciągu 3 s.
func _will_meet(m: Mate, other: Mate) -> bool:
	var now: float = m.ped.global_position.distance_to(other.ped.global_position)
	if now > 9.0:
		return false
	var a: PackedVector3Array = m.walk.coming(m.ped, 5.0)
	var b: PackedVector3Array = other.walk.coming(other.ped, 5.0)
	for i in range(1, 9):
		var t: float = i * 0.35
		var pa: Vector3 = _along_way(a, m.walk.speed * t)
		var pb: Vector3 = _along_way(b, other.walk.speed * t)
		var d: float = NavWalker.flat(pa, pb)
		if d < PASS * 0.9 and d < now - 0.05 and absf(pa.y - pb.y) < 1.3:
			return true
	return false


static func _along_way(pts: PackedVector3Array, dist: float) -> Vector3:
	for i in range(1, pts.size()):
		var seg: float = NavWalker.flat(pts[i - 1], pts[i])
		if seg >= dist:
			return pts[i - 1].lerp(pts[i], dist / maxf(seg, 0.0001))
		dist -= seg
	return pts[pts.size() - 1]


## Najkrótsza odległość punktu od drogi (tylko to samo piętro).
static func _off_way(p: Vector3, pts: PackedVector3Array) -> float:
	var best: float = INF
	for i in range(1, pts.size()):
		if minf(absf(pts[i - 1].y - p.y), absf(pts[i].y - p.y)) < 1.4:
			best = minf(best, NavWalker._seg_dist(p, pts[i - 1], pts[i]))
	if pts.size() == 1 and absf(pts[0].y - p.y) < 1.4:
		best = NavWalker.flat(p, pts[0])
	return best


## Najbliższe miejsce, z którego nie zawadza koledze (czasem trzeba się cofnąć za drzwi albo na podest).
func _side_spot(m: Mate, other: Mate, v: RivalVan) -> Vector3:
	var p: Vector3 = m.ped.global_position
	if v.in_hold(p, 0.3):
		return v.stand_spot(m.i)     # w pace mają osobne miejsca
	if _on_ramp(v, p):
		return Vector3.INF
	var way: PackedVector3Array = other.walk.coming(other.ped, 8.0)
	var need: float = _room_for(m, other)
	if _off_way(p, way) >= need:
		return p
	var to_other: Vector3 = (other.ped.global_position - p) * Vector3(1, 0, 1)
	to_other = to_other.normalized()
	for r: float in [0.45, 0.8, 1.2, 1.7, 2.3, 3.0, 4.0]:
		var best := Vector3.INF
		var best_cost: float = INF
		for k in 12:
			var dir := Vector3(sin(k * TAU / 12.0), 0.0, cos(k * TAU / 12.0))
			var q: Vector3 = _fine.closest(p + dir * r)
			if NavWalker.flat(q, p + dir * r) > 0.5 or _off_way(q, way) < need:
				continue
			var there: float = _fine.path_length(_fine.closest(p), q)
			# Nie na wylot obok kolegi: ma zdążyć zejść, zanim ten dojdzie.
			if there > r * 1.5 + 0.7 or q.distance_to(other.ped.global_position) < need:
				continue
			var cost: float = there + maxf(0.0, dir.dot(to_other)) * 0.8
			if cost < best_cost:
				best_cost = cost
				best = q
		if best != Vector3.INF:
			return best
	return Vector3.INF


## Kolega przeszedł (albo skręcił): nasza droga i jego droga już się nie krzyżują.
func _way_clear(m: Mate, other: Mate) -> bool:
	if not other.walk.moving:
		return true
	if _off_way(m.ped.global_position, other.walk.coming(other.ped, 6.0)) < PASS * 0.8:
		return false
	return not _will_meet(m, other)


func _step_back_in(m: Mate) -> void:
	m.aside = Vector3.INF
	m.aside_cool = 0.6
	if is_instance_valid(m.ped) and m.ped.is_standing():
		m.walk.again(m.ped)


## Schodzi z drogi i patrzy, jak kolega przechodzi.
func _wait_aside(m: Mate) -> void:
	var d: float = NavWalker.flat(m.ped.global_position, m.aside)
	var other: Mate = _colleague(m)
	m.ped.has_goal = true
	m.ped.goal = m.aside
	m.ped.goal_slack = 0.12
	m.ped.speed_mult = maxf(m.walk.speed, WALK) * (1.0 if d > 0.5 else 0.7)
	m.ped.face_on = d < 0.35
	if other != null:
		m.ped.face_target = other.ped.global_position


# --- Host: trasy ----------------------------------------------------------------------------------

## Droga po domu: omija wszystko, co stoi na podłodze, a gdy tak się nie da (albo wychodzi dużo dalej) - tylko
## ciężkie meble. Zakręty odsunięte od rogów, żeby nie ocierali się o futryny i szafki.
func _walkway(from: Vector3, to: Vector3) -> PackedVector3Array:
	var sure: PackedVector3Array = _on_net(_nav, from, to)
	var fine: PackedVector3Array = _on_net(_fine, from, to)
	if not fine.is_empty() and (sure.is_empty() or _length(fine) < _length(sure) * 1.8 + 3.0):
		return _fine.ease_corners(fine)
	return _nav.ease_corners(sure)


static func _on_net(net: HouseNav, from: Vector3, to: Vector3) -> PackedVector3Array:
	var end: Vector3 = net.closest(to)
	if NavWalker.flat(end, to) > 0.75 or absf(end.y - to.y) > 0.8:
		return PackedVector3Array()
	var way: PackedVector3Array = net.path(net.closest(from), end)
	if way.is_empty() or way[way.size() - 1].distance_to(end) > 0.6:
		return PackedVector3Array()
	return way


static func _length(pts: PackedVector3Array) -> float:
	var out: float = 0.0
	for i in range(1, pts.size()):
		out += pts[i - 1].distance_to(pts[i])
	return out



## Trasa z dowolnego miejsca (także z paki) do punktu.
func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var v: RivalVan = van()
	var pts := PackedVector3Array()
	var out: PackedVector3Array = pts
	if v == null:
		return out
	var there: bool = v.in_hold(to, 0.3)
	if v.in_hold(from, 0.3) or _on_ramp(v, from):
		if there:
			return PackedVector3Array([from, to])
		pts.append(from)
		if v.in_hold(from):
			pts.append(v.ramp_top())
		pts.append(v.ramp_foot())
		from = v.ramp_foot()
	# Auto stanęło tuż za busem i miejsce przed rampą wypadło z siatki: kto już tam jest, idzie prosto na rampę
	# (trasa z siatki zawracała go na chodnik).
	var foot: Vector3 = v.ramp_foot()
	if there and pts.is_empty() and NavWalker.flat(_nav.closest(from), from) > 0.3 \
			and NavWalker.flat(from, foot) < NavWalker.flat(_nav.closest(from), foot) + 0.2:
		return PackedVector3Array([from, foot, v.ramp_top(), to])
	var end: Vector3 = _nav.closest(foot if there else to)
	var way: PackedVector3Array = _walkway(from, end)
	if way.is_empty():
		if NavWalker.flat(from, end) > 0.7:
			return out if pts.is_empty() else PackedVector3Array()
		way = PackedVector3Array([from, end])
	if pts.is_empty():
		pts.append(from)
	for p: Vector3 in way:
		if NavWalker.flat(p, pts[pts.size() - 1]) > 0.05 or absf(p.y - pts[pts.size() - 1].y) > 0.3:
			pts.append(p)
	if there:
		pts.append(v.ramp_foot())
		pts.append(v.ramp_top())
		pts.append(to)
	if pts.size() < 2:
		pts.append(end)
	return pts


func _route_home(from: Vector3, i: int) -> PackedVector3Array:
	var v: RivalVan = van()
	return _route(from, v.stand_spot(i)) if v != null else PackedVector3Array()


func _on_ramp(v: RivalVan, p: Vector3) -> bool:
	var l: Vector3 = v.global_transform.affine_inverse() * p
	return absf(l.x) < 1.0 and l.z <= RivalVan.BACK + 0.1 and l.z > RivalVan.BACK - 1.6 and l.y > 0.12


# --- Host: co wziąć -------------------------------------------------------------------------------

## Czy konkurencja może to teraz wziąć: leży pod domem albo w nim, nikt nie trzyma i nic na tym nie stoi.
func _can_take(it: Grabbable) -> bool:
	if it._destroyed or it.freeze or it.haunted or it.holder_count > 0 or it.carrier != null or it.is_in_cargo():
		return false
	if it.mass > DUO_MASS or not it.has_value() or int(_skip.get(it.get_instance_id(), 0)) > Time.get_ticks_msec():
		return false
	return _nav.in_area(it.global_position, 0.5) and it.linear_velocity.length() < 0.5


## Rzeczy w zasięgu: [[rzecz, gdzie stanąć, ile metrów od busa]].
func _candidates() -> Array:
	var out: Array = []
	var v: RivalVan = van()
	var start: Vector3 = _nav.closest(v.ramp_foot() if v != null else _gate)
	for it: Grabbable in session().live_items():
		if not _can_take(it):
			continue
		var p: Vector3 = _nav.closest(it.global_position - Vector3.UP * it.size.y * 0.4)
		if not _reach(it, p):
			continue
		var way: float = _nav.path_length(start, p)
		if way <= MAX_PATH:
			out.append([it, p, way])
	return out


func _reach(it: Grabbable, p: Vector3) -> bool:
	var half: float = maxf(it.size.x, it.size.z) * 0.5
	return NavWalker.flat(p, it.global_position) < half + 0.95 and p.y - it.global_position.y < 0.6 \
			and it.global_position.y - it.size.y * 0.5 - p.y < 1.3


func _solo(it: Grabbable) -> bool:
	return it.mass <= SOLO_MASS and maxf(it.size.x, maxf(it.size.y, it.size.z)) <= SOLO_SIZE


## Na meblu coś stoi - zdjęcie go wszystko by zrzuciło.
func _loaded(it: Grabbable) -> bool:
	var box: AABB = it.global_transform * AABB(-it.size * 0.5, it.size)
	for o: Grabbable in session().live_items():
		if o == it or o.global_position.y < box.position.y + box.size.y * 0.6:
			continue
		var p: Vector3 = o.global_position
		if p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z \
				and p.y - o.size.y * 0.75 < box.end.y + 0.1:
			return true
	return false


func _boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for b: AABB in _booked.values():
		out.append(b)
	return out


func _seek(m: Mate, v: RivalVan) -> void:
	if _taken + tasks.size() >= _quota:
		_wait_by_van(m, v)
		return
	var mate: Mate = null
	for o: Mate in mates:
		if o != m and o.act == "seek" and o.ready() and o.grit > 0:
			mate = o
	var from: Vector3 = _nav.closest(v.ramp_foot() if v.in_hold(m.ped.global_position, 0.3) else m.ped.global_position)
	var best: Array = []
	var best_score: float = 0.0
	for c: Array in _candidates():
		var it: Grabbable = c[0]
		if tasks.any(func(k: Task) -> bool: return k.item == it):
			continue
		var alone: bool = _solo(it)
		if (not alone and mate == null) or _taken_value + it.value > _cap * 1.2 and _taken > 0 or _loaded(it):
			continue
		var way: float = _nav.path_length(from, c[1]) + float(c[2])
		if way == INF:
			continue
		var score: float = (90.0 + it.value) / (8.0 + way) * _rng.randf_range(0.75, 1.25)
		if not alone:
			score *= 1.25  # po meble tu przyjechali
		if _traffic._nearest_player_dist(it.global_position) < 2.2:
			score *= 0.35  # gracz stoi tuż obok
		if score > best_score:
			best_score = score
			best = c
	if best.is_empty():
		_wait_by_van(m, v)
		return
	var item: Grabbable = best[0]
	var room: Array = RivalVan.find_room(item.size, _boxes())
	if room.is_empty():
		_skip[item.get_instance_id()] = Time.get_ticks_msec() + 60000
		return
	var task := Task.new()
	task.item = item
	task.name = item.item_name
	task.n = _next_n
	_next_n += 1
	task.at = room[0]
	task.box = room[1]
	task.who.append(m)
	if not _solo(item):
		task.who.append(mate)
	if not _send_for(task):
		_skip[item.get_instance_id()] = Time.get_ticks_msec() + 30000
		return
	_booked[task.n] = task.box
	tasks.append(task)
	for w: Mate in task.who:
		w.act = "task"
		w.task = task
		w.idle = 0.0
	if _rng.randf() < 0.7:
		_say(m, "take" if task.who.size() == 1 else "duo", item.item_name)


## Nie ma co brać: schodzi z paki i czeka obok rampy, od strony domu - nie w przejściu, którym nosi się rzeczy.
func _wait_by_van(m: Mate, v: RivalVan) -> void:
	var p: Vector3 = m.ped.global_position
	if m.walk.moving or not (v.in_hold(p, 0.3) or _on_ramp(v, p) or NavWalker.flat(p, v.ramp_foot()) < 0.9):
		return
	var foot: Vector3 = v.ramp_foot(0.7 + m.i * 0.9)
	var side: Vector3 = v.global_transform.basis.x * 1.5
	var near: Vector3 = foot + side if (foot + side).distance_to(_gate) < (foot - side).distance_to(_gate) else foot - side
	for spot: Vector3 in [near, foot * 2.0 - near, v.ramp_foot(1.2 + m.i * 0.8)]:
		if m.walk.follow(m.ped, _route.bind(spot), WALK):
			return


## Gdzie stanąć, żeby podnieść rzecz: na brzegu jej obrysu, od strony, z której przychodzi.
func _beside(it: Grabbable, low: Vector3, from: Vector3) -> Vector3:
	var best: Vector3 = _nav.closest(low)
	var best_way: float = INF
	var half: float = maxf(it.size.x, it.size.z) * 0.5
	for k in 8:
		var dir := Vector3(sin(k * TAU / 8.0), 0.0, cos(k * TAU / 8.0))
		var p: Vector3 = _fine.closest(low + dir * (half + 0.35))
		if not _reach(it, p) or NavWalker.flat(p, low) > half + 0.6:
			continue
		var way: float = _length(_on_net(_fine, from, p))
		if way > 0.0 and way < best_way:
			best_way = way
			best = p
	return best


## Wysyła noszących po rzecz: jednego obok niej, dwóch na dłuższe końce.
func _send_for(task: Task) -> bool:
	var it: Grabbable = task.item
	var low: Vector3 = it.global_position - Vector3.UP * it.size.y * 0.4
	if task.who.size() == 1:
		# Obok rzeczy (dokładna siatka kończy się przy jej brzegu), nie w niej.
		var by: Vector3 = _beside(it, low, task.who[0].ped.global_position)
		return task.who[0].walk.follow(task.who[0].ped, _route.bind(by), WALK, 0.3 if by != _nav.closest(low) else NavWalker.ARRIVE)
	var axis: Vector3 = it.global_basis.x * it.size.x
	for a: Vector3 in [it.global_basis.y * it.size.y, it.global_basis.z * it.size.z]:
		if Vector2(a.x, a.z).length() > Vector2(axis.x, axis.z).length():
			axis = a
	axis.y = 0.0
	var ends: Array[Vector3] = []
	for sgn: float in [1.0, -1.0]:
		var want: Vector3 = low + axis * 0.5 * sgn + axis.normalized() * 0.4 * sgn
		var p: Vector3 = _fine.closest(want)
		if NavWalker.flat(p, want) > 0.5 or not _reach(it, p):
			p = _nav.closest(want)
		ends.append(p if _reach(it, p) else _nav.closest(low))
	if ends[0].distance_to(ends[1]) < 0.5:
		ends[1] = _nav.closest(ends[0] + axis.normalized().cross(Vector3.UP) * 0.8)
	# Prowadzi ten, kto stanie bliżej wyjścia.
	var foot: Vector3 = _nav.closest(van().ramp_foot())
	if _nav.path_length(ends[1], foot) < _nav.path_length(ends[0], foot):
		ends.reverse()
	if task.who[0].ped.global_position.distance_to(ends[0]) > task.who[1].ped.global_position.distance_to(ends[0]) + 0.5:
		task.who.reverse()
	for i in 2:
		if not task.who[i].walk.follow(task.who[i].ped, _route.bind(ends[i]), WALK, 0.45):
			return false
	return true


# --- Host: noszenie -------------------------------------------------------------------------------

func _tick_task(task: Task, v: RivalVan, dt: float) -> void:
	task.t += dt
	var it: Grabbable = task.item if is_instance_valid(task.item) else null
	if it == null or it._destroyed:
		_cancel(task)
		return
	if task.who.any(func(m: Mate) -> bool: return m.act == "gone"):
		_cancel(task)
		return
	match task.stage:
		"go":
			if phase == BOARD or not _can_take(it):
				_cancel(task)
				return
			for m: Mate in task.who:
				# Doszedł tak blisko, jak się da (stoi oparty o mebel) - to wystarczy.
				m.idle = m.idle + dt if m.walk.moving and m.ped.vel.length() < 0.3 and _reach(it, m.ped.global_position) else 0.0
				if m.idle > 0.5:
					m.walk.stop(m.ped)
			var there: bool = task.who.all(func(m: Mate) -> bool: return m.ready() and not m.walk.moving)
			if there:
				for m: Mate in task.who:
					if not _reach(it, m.ped.global_position):
						_give_up(task)
						return
					m.ped.face_on = true
					m.ped.face_target = it.global_position
				task.stage = "lift"
				task.t = 0.0
			elif task.t > 45.0:
				_give_up(task)
		"lift":
			if not _can_take(it):
				_cancel(task)
				return
			for m: Mate in task.who:
				m.ped.face_target = it.global_position
			if task.t > 0.5:
				_pick_up(task, v)
		"haul":
			var m: Mate = task.who[0]
			if task.who.size() > 1:
				_follow_lead(task)
			if task.stage != "haul":
				return
			var up: bool = v.in_hold(m.ped.global_position)
			if up and not m.walk.moving:
				_stow(task, v)
			elif not m.walk.moving and m.ready():
				if not m.walk.follow(m.ped, _route_home.bind(m.i), _haul_speed(task), 0.5):
					_give_up(task)
			elif task.t > 75.0:
				_give_up(task)
		"stow":
			if task.t > 0.75:
				_done(task)


func _haul_speed(task: Task) -> float:
	var it: Grabbable = task.item
	var k: float = 1.0 if phase == WORK else 1.25
	return (CARRY - it.mass * 0.012 if task.who.size() == 1 else DUO - it.mass * 0.0025) * k


func _pick_up(task: Task, _v: RivalVan) -> void:
	var it: Grabbable = task.item
	var lead: Mate = task.who[0]
	task.stage = "haul"
	task.t = 0.0
	if not _touched:
		_touched = true
		_client("rivals_took", it.item_name)
	if task.who.size() == 1:
		links[String(it.get_path())] = "p%d" % lead.id
	else:
		links[String(it.get_path())] = "d%d_%d" % [lead.id, task.who[1].id]
		task.gap = (Load.lay(it.size)[1] as Vector3).z + 0.52
		task.trail = PackedVector3Array([task.who[1].ped.global_position, lead.ped.global_position])
		lead.ped.yoke = task.who[1].ped
		task.who[1].ped.yoke = lead.ped
		task.who[1].walk.stop(task.who[1].ped)
	_sync()
	if not lead.walk.follow(lead.ped, _route_home.bind(lead.i), _haul_speed(task), 0.5):
		_give_up(task)


## Drugi idzie śladem prowadzącego, w odległości długości mebla. Prowadzący idzie tyłem i czeka na niego.
func _follow_lead(task: Task) -> void:
	var a: Pedestrian = task.who[0].ped
	var b: Pedestrian = task.who[1].ped
	var last: Vector3 = task.trail[task.trail.size() - 1]
	if last.distance_to(a.global_position) > 0.08:
		task.trail.append(a.global_position)
	# Punkt na śladzie `gap` metrów za prowadzącym.
	var left: float = task.gap
	var spot: Vector3 = task.trail[0]
	var i: int = task.trail.size() - 1
	var cur: Vector3 = a.global_position
	while i >= 0:
		var seg: float = cur.distance_to(task.trail[i])
		if seg >= left:
			spot = cur.lerp(task.trail[i], left / maxf(seg, 0.001))
			break
		left -= seg
		cur = task.trail[i]
		i -= 1
	if i > 2:
		task.trail = task.trail.slice(i - 1)
	var d: float = NavWalker.flat(b.global_position, spot)
	b.has_goal = true
	b.goal = spot
	b.goal_slack = 0.0
	b.speed_mult = clampf(d * 3.5, 0.0, 1.9)
	if d < 0.06:
		b.goal = b.global_position
	b.face_on = true
	b.face_target = a.global_position
	a.face_on = true
	a.face_target = b.global_position
	var apart: float = a.global_position.distance_to(b.global_position)
	if apart > task.gap + 1.4 and task.t > 2.0:
		_drop(task)  # drugi utknął za rogiem
		return
	if apart > task.gap + 0.3 or not task.who[1].ready():
		a.speed_mult *= 0.25


func _stow(task: Task, _v: RivalVan) -> void:
	var it: Grabbable = task.item
	task.stage = "stow"
	task.t = 0.0
	slots[task.n] = task.at
	links[String(it.get_path())] = "s%d" % task.n
	_unyoke(task)
	for m: Mate in task.who:
		m.walk.stop(m.ped)
	_taken += 1
	_taken_value += it.value
	_sync()


func _done(task: Task) -> void:
	tasks.erase(task)
	for m: Mate in task.who:
		if m.task == task:
			m.task = null
			m.act = "seek"
			m.think = 0.0
	if _taken < _quota and _rng.randf() < 0.5:
		_say(task.who[0], "loaded", task.name)


func _unyoke(task: Task) -> void:
	for m: Mate in task.who:
		if is_instance_valid(m.ped):
			m.ped.yoke = null


## Nie da się (brak dojścia, zator) - zostawia rzecz i przez chwilę jej nie rusza.
func _give_up(task: Task) -> void:
	if is_instance_valid(task.item):
		_skip[task.item.get_instance_id()] = Time.get_ticks_msec() + 30000
	_cancel(task)


func _drop(task: Task) -> void:
	_give_up(task)


## Przerywa noszenie: rzecz (jeśli ją niosą) spada, noszący są wolni.
func _cancel(task: Task) -> void:
	if task == null or not task in tasks:
		return
	tasks.erase(task)
	_unyoke(task)
	if task.stage != "stow":
		_booked.erase(task.n)
	if task.stage == "haul" and is_instance_valid(task.item):
		if links.erase(String(task.item.get_path())):
			_sync()
	for m: Mate in task.who:
		if m.task == task:
			m.task = null
			if m.act == "task":
				m.act = "seek"
			if is_instance_valid(m.ped):
				m.walk.stop(m.ped)


## Rzeczy, które nam zabrano albo które zniknęły.
func _track_links() -> void:
	var changed: bool = false
	for path: String in links.keys():
		var it: Grabbable = _ours[path] if _ours.has(path) and is_instance_valid(_ours[path]) else null
		if it != null and not it._destroyed and it.holder_count == 0:
			continue
		var key: String = links[path]
		links.erase(path)
		changed = true
		if key[0] == "s":
			_free_slot(int(key.substr(1)))
			_taken = maxi(_taken - 1, 0)
			if it != null:
				_taken_value = maxf(0.0, _taken_value - it.value)
		if it == null or it._destroyed:
			continue
		_skip[it.get_instance_id()] = Time.get_ticks_msec() + 4000
		_on_grabbed(it, key)
	if changed:
		_sync()


## Gracz wziął rzecz z rąk albo z paki.
func _on_grabbed(it: Grabbable, key: String) -> void:
	if key[0] == "x":
		return
	var peer: int = int(it.holders.keys()[0]) if not it.holders.is_empty() else 0
	var pl: Player = Net.get_player(peer)
	_tell("Taken back: %s" % it.item_name, "CartoonGreen")
	var angry: Mate = null
	for task: Task in tasks.duplicate():
		if task.item == it:
			angry = task.who[0]
			_cancel(task)
	if phase == ESCAPE:
		return
	if angry == null and pl != null:
		for m: Mate in mates:
			if m.act in ["seek", "home", "aboard"] and m.ready() and m.ped.global_position.distance_to(pl.global_position) < 8.0:
				angry = m
	if angry != null and angry.ready():
		_say(angry, "grabbed", it.item_name, "angry")
		_chase(angry, pl)


## Zwalnia miejsce w pace; co stało wyżej, zjeżdża w dół.
func _free_slot(n: int) -> void:
	slots.erase(n)
	_booked.erase(n)
	var order: Array = slots.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return (_booked[a] as AABB).position.y < (_booked[b] as AABB).position.y)
	var below: Array[AABB] = []
	for k: int in order:
		var box: AABB = _booked[k]
		var c: Vector3 = box.get_center()
		var y: float = RivalVan.top_under(c.x, c.z, box.size, below)
		if y < box.position.y - 0.01:
			var at: Transform3D = slots[k]
			at.origin.y += y - box.position.y
			slots[k] = at
			box.position.y = y
			_booked[k] = box
		below.append(box)


# --- Host: odjazd ---------------------------------------------------------------------------------

## Gracz trzyma rzecz, która jest jeszcze w pace albo w klapie.
func _pulled_out(v: RivalVan) -> bool:
	return session().live_items().any(func(it: Grabbable) -> bool:
			return it.holder_count > 0 and v.in_hold(it.global_position, 0.8))


func _tick_board(v: RivalVan, dt: float) -> void:
	var waiting: Array = mates.filter(func(m: Mate) -> bool: return not m.act in ["aboard", "gone"])
	if not waiting.is_empty():
		_open_t = 0.0
		if _t > BOARD_TIME:
			for m: Mate in waiting:
				_leave_on_foot(m)
		return
	_open_t += dt
	if _given_up and not slots.is_empty():
		# Pobici: wyrzucają wszystko, co wzięli.
		if _kick_t <= 0.0:
			_kick_t = 0.7
			_toss(slots.keys()[-1], v, false)
			if slots.is_empty():
				_open_t = -0.5
			for m: Mate in mates:
				if m.act == "aboard":
					_say(m, "give_up", "", "angry")
					break
		_kick_t -= dt
		return
	if not _airborne.is_empty() or _open_t < 0.6:
		return
	# Gracz siedzi na pace - wylatuje za klapę.
	var riders: Array[Player] = _riders(v)
	if not riders.is_empty():
		_kick_t -= dt
		if _kick_t <= 0.0 and _open_t > 3.0:
			_kick_t = 2.5
			for pl: Player in riders:
				pl.request_knockdown(-v.forward() * 5.0 + Vector3.UP * 1.6, 1.6, 0.9)
		if _open_t < 25.0:
			return
	if door:
		if _open_t < 20.0 and _pulled_out(v):
			return   # ktoś właśnie wyciąga łup - klapa by go przycięła
		door = false
		_sync()
		return
	if not v.door_closed():
		return
	for m: Mate in mates:
		if m.act == "aboard":
			_manager.despawn(m.id)
			m.act = "gone"
	mates.clear()
	mate_ids.clear()
	v.flee()
	_kick_t = 0.0
	_open_t = 0.0
	if slots.is_empty():
		_won(_touched)
	else:
		_say(null, "escape")
		_tell("The %s crew is getting away with your stuff (%d items)! Ram their van!" % [firm_name(), slots.size()], "CartoonRed")
	_set_phase(ESCAPE)


func _riders(v: RivalVan) -> Array[Player]:
	var out: Array[Player] = []
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl != null and is_instance_valid(pl) and v.in_hold(pl.global_position):
			out.append(pl)
	return out


func _tick_escape(dt: float) -> void:
	var v: RivalVan = van()
	if v == null:
		_lose_all()
		_finish()
		return
	if v.global_basis.y.y < 0.5:
		_off_road_t += dt
		if _off_road_t > 1.5:
			_abandon()
			return
	else:
		_off_road_t = 0.0
	_kick_t -= dt
	if door:
		_open_t += dt
		if _open_t > (6.0 if absf(v.speed()) < 1.5 else 1.8) and _riders(v).is_empty() and _airborne.is_empty():
			door = false
			_sync()
	var far: float = _traffic._nearest_player_dist(v.global_position)
	if not _airborne.is_empty():
		return
	if far > GONE or (far > (GONE_UNSEEN if not slots.is_empty() else 50.0) and v.unseen > 3.0):
		_lose_all()
		_finish()


## Ktoś w nas wjechał (RivalVan.bumped) - liczy się tylko auto graczy.
func _on_bumped(dv: float) -> void:
	var v: RivalVan = van()
	if v == null or _kick_t > 0.0 and phase == ESCAPE:
		return
	var hit: bool = false
	for node in get_tree().get_nodes_in_group("vehicles"):
		var c := node as Node3D
		if c != null and c.global_position.distance_to(v.global_position) < 6.8:
			hit = true
	if not hit or not phase in [WORK, BOARD, ESCAPE] or dv < 2.2:
		return
	if _t - _rammed_t > 5.0 or _t < _rammed_t:
		_rammed_t = _t
		_say(null, "rammed", "", "angry")
	if phase == ESCAPE:
		_kick_t = 2.0
		_spill(1 if dv < 4.0 else 2, v)


## Szarpanie klapy: trzy szybkie szarpnięcia ją otwierają.
func _on_yanked(_peer: int) -> void:
	var v: RivalVan = van()
	if v == null or door or not phase in [DRIVE, ESCAPE]:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	_yanks = _yanks.filter(func(t: float) -> bool: return now - t < 3.0)
	_yanks.append(now)
	_send("_rpc_rattle", [])
	if _yanks.size() >= 3 and phase == ESCAPE:
		_yanks.clear()
		door = true
		_open_t = 0.0
		_sync()
		_tell("Their tailgate gave out! Grab your things!", "CartoonGreen")


@rpc("authority", "call_local", "reliable")
func _rpc_rattle() -> void:
	var v: RivalVan = van()
	if v != null:
		v.rattle()


## Po uderzeniu odskakuje klapa i wypada `count` najcenniejszych rzeczy.
func _spill(count: int, v: RivalVan) -> void:
	if slots.is_empty():
		return
	if not door:
		door = true
	_open_t = 0.0
	var by_value: Array = []
	for path: String in links:
		if String(links[path])[0] == "s" and _ours.has(path) and is_instance_valid(_ours[path]):
			by_value.append([float((_ours[path] as Grabbable).value), int(String(links[path]).substr(1)), (_ours[path] as Grabbable).item_name])
	by_value.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var names := PackedStringArray()
	for e: Array in by_value.slice(0, count):
		names.append(e[2])
		_toss(e[1], v, true)
	if names.is_empty():
		return
	_tell("They dropped: %s!%s" % [", ".join(names), " Still in there: %d" % slots.size() if not slots.is_empty() else " That's all of it!"], "CartoonGreen")
	if slots.is_empty():
		_won(true)


## Rzecz z miejsca `n` wylatuje za klapę i ląduje na ziemi.
func _toss(n: int, v: RivalVan, wild: bool) -> void:
	var path: String = ""
	for p: String in links:
		if links[p] == "s%d" % n:
			path = p
	if path == "" or not _ours.has(path) or not is_instance_valid(_ours[path]):
		_free_slot(n)
		return
	var it: Grabbable = _ours[path]
	var k: int = _next_n
	_next_n += 1
	spots[k] = _landing(it, v, wild)
	links[path] = "x%d" % k
	_free_slot(n)
	_taken = maxi(_taken - 1, 0)
	_skip[it.get_instance_id()] = Time.get_ticks_msec() + 600000
	_airborne.append([path, 0.65, v.linear_velocity * (0.3 if wild else 0.0), k])
	_sync()


## Wolny kawałek ziemi za rampą (przy odjeździe - dalej, na jezdni).
func _landing(it: Grabbable, v: RivalVan, wild: bool) -> Transform3D:
	var space: PhysicsDirectSpaceState3D = v.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = it.size + Vector3.ONE * 0.12
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1 | 4 | 2 | Pedestrian.LAYER | (1 << 15)
	q.exclude = [it.get_rid()]
	var half: float = maxf(it.size.x, it.size.z) * 0.5
	var yaw := Basis(Vector3.UP, v.global_rotation.y + (_rng.randf_range(-0.8, 0.8) if wild else 0.0))
	var last := Transform3D(yaw, v.ramp_foot(1.0) + Vector3.UP * (it.size.y * 0.5 + 0.3))
	for back: float in [0.7, 1.7, 2.7, 3.7, 4.7]:
		for side: float in ([0.0, 0.8, -0.8] if wild else [-2.4, 2.0, -1.2, 0.0]):
			var p: Vector3 = v.global_transform * Vector3(side, 0.0, RivalVan.BACK - 1.5 - half - back)
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 2.0, 1)
			ray.exclude = [v.get_rid()]
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty():
				continue
			q.transform = Transform3D(yaw, (hit["position"] as Vector3) + Vector3.UP * (it.size.y * 0.5 + 0.1))
			if space.intersect_shape(q, 1).is_empty():
				return q.transform
			last = Transform3D(yaw, (hit["position"] as Vector3) + Vector3.UP * (it.size.y * 0.5 + 0.35))
	return last


func _tick_airborne(dt: float) -> void:
	var landed: bool = false
	for i in range(_airborne.size() - 1, -1, -1):
		var a: Array = _airborne[i]
		a[1] = float(a[1]) - dt
		if float(a[1]) > 0.0:
			continue
		_airborne.remove_at(i)
		spots.erase(a[3])
		if not links.has(a[0]):
			continue
		links.erase(a[0])
		landed = true
		var it: Variant = _ours.get(a[0])
		_sync()
		if is_instance_valid(it) and not (it as Grabbable)._destroyed and (it as Grabbable).holder_count == 0:
			(it as Grabbable).linear_velocity = a[2]
	if landed:
		_sync()


# --- Host: koniec ---------------------------------------------------------------------------------

## Bus leży na boku: ekipa ucieka piechotą, a graty zostają.
func _abandon() -> void:
	for task: Task in tasks.duplicate():
		_cancel(task)
	for m: Mate in mates:
		if m.act != "gone" and is_instance_valid(m.ped):
			_say(m, "beaten", "", "angry")
			_leave_on_foot(m)
	var had: bool = not slots.is_empty() or _touched
	var v: RivalVan = van()
	door = true
	for n: int in slots.keys():
		_toss(n, v, false)
	_tell("The %s van is on its side! Pick up your furniture!" % firm_name(), "CartoonGreen")
	_won(had)
	phase = OFF
	if v != null:
		v.keep = false
		_traffic._kept_count -= 1
	# Rzeczy jeszcze chwilę lecą - dopiero potem koniec.
	while not _airborne.is_empty() and is_inside_tree():
		_tick_airborne(get_physics_process_delta_time())
		await get_tree().physics_frame
	if is_inside_tree():
		van_id = -1
		_finish()


## Odbiliście wszystko, co zdążyli wziąć (albo nic nie wzięli i dostali po głowie).
func _won(took: bool) -> void:
	if _won_said:
		return
	_won_said = true
	var beat: bool = _given_up or took or mates.any(func(m: Mate) -> bool: return m.grit < GRIT)
	if not beat:
		_tell("The %s crew is leaving with nothing." % firm_name(), "CartoonGreen")
		return
	_tell("You ran off the %s crew! Everything's back." % firm_name(), "CartoonGreen")
	JobSession.note_in(get_tree(), "rival_beaten")
	_client("rivals_beaten")
	Company.server_rival_crew_done(String(RivalCatalog.RIVALS[firm]["id"]), 0, 0)


## Co zostało w busie, przepada: strata jak przy złodzieju.
func _lose_all() -> void:
	var names := PackedStringArray()
	var sum: int = 0
	for path: String in links.keys():
		var it: Variant = _ours.get(path)
		if not is_instance_valid(it) or (it as Grabbable)._destroyed or (it as Grabbable).holder_count > 0:
			continue
		var item := it as Grabbable
		var loss: int = roundi(item.value)
		names.append(item.item_name)
		stolen.append(item.item_name)
		sum += loss
		links.erase(path)
		item.set_carrier(null)
		_ours.erase(path)
		Ledger.record(Ledger.RIVAL, item.item_name, loss)
		JobSession.note_in(get_tree(), "rival_stole")
		item._server_destroy(false)
	slots.clear()
	_booked.clear()
	if names.is_empty():
		return
	_tell("The %s crew got away with: %s (−$%d)" % [firm_name(), ", ".join(names), sum], "CartoonRed")
	_client("rivals_escaped", names[0])
	Company.server_rival_crew_done(String(RivalCatalog.RIVALS[firm]["id"]), names.size(), sum)


## Koniec zlecenia (JobComputer): co konkurencja ma jeszcze u siebie, tego już nie odda.
func server_settle() -> void:
	if multiplayer.is_server() and phase in [WORK, BOARD, ESCAPE]:
		_lose_all()


func _finish() -> void:
	for task: Task in tasks.duplicate():
		_cancel(task)
	for m: Mate in mates:
		if m.act != "gone":
			_leave_on_foot(m)
	mates.clear()
	mate_ids.clear()
	if van_id >= 0:
		_traffic.despawn(van_id)
	van_id = -1
	door = false
	slots.clear()
	spots.clear()
	links.clear()
	_set_phase(OFF)


## Klient (JobClient) komentuje, co widzi.
func _client(event: String, item: String = "") -> void:
	var c: JobClient = session().client()
	if c != null:
		c.on_rivals(event, item)
