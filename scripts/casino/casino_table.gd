class_name CasinoTable
extends CasinoGame
## Stół z rundami: wszyscy obstawiają pola, potem jedno losowanie dla całego stołu i wypłata. Ruletka, koło, gonitwa, bakarat, kości.
##
## Podklasa podaje options() (pola do obstawiania), server_roll() (wynik), pays() (ile płaci pole) i play_time() (kiedy wynik widać).
## Runda rusza, gdy wszyscy przy stole nacisną START, a jeśli ktoś się ociąga, po WAIT sekundach od pierwszego żetonu.

const WAIT: float = 15.0
const CHIPS_MOST: int = 10
const NPC_WAIT: float = 4.0            ## przy pustym stole goście grają sami: tyle po pierwszym żetonie
enum { BET, PLAY, SHOW }

var phase: int = BET
var bets: Dictionary = {}              ## peer -> [[pole, kwota, poziom]]
var go: Array = []                     ## kto nacisnął START
var left_t: float = -1.0               ## odliczanie do startu (-1 = nie leci)
var outcome: Variant = null
var wins: Dictionary = {}              ## peer -> wygrana ostatniej rundy
var phase_t: float = 0.0
var _last: Array:   ## moje żetony z poprzedniej rundy [[pole, poziom]]
	set(v): own_set(&"_last", v)
	get: return own_get(&"_last", [])
var _stacks: Array[Node3D] = []


# --- Do nadpisania ------------------------------------------------------------------------------------------------

## pole -> {at: Vector3, r: px, name: String, mult: float}
func options() -> Dictionary:
	return {}


## Host: wynik rundy (cokolwiek, co da się wysłać).
func server_roll() -> Variant:
	return null


func pays(_option: String, _out: Variant) -> float:
	return 0.0


func play_time(_out: Variant) -> float:
	return 3.0


func show_time() -> float:
	return 2.6


## U wszystkich: losowanie ruszyło / wynik widać / można znowu obstawiać.
func on_play() -> void:
	pass


func on_show() -> void:
	pass


func on_bets() -> void:
	pass


## Pola, które mają `size` w options() (i `mid`, gdy żeton leży z boku), świecą pod kursorem i po wygranej.
func field(what: Variant) -> Dictionary:
	var o: Dictionary = options().get(what, {}) if what is String else {}
	return flat(o.get("mid", o["at"]), o["size"]) if o.has("size") else {}


## Pola, które wygrały tę rundę.
func winners() -> Array:
	var out: Array = []
	for o: String in options():
		if pays(o, outcome) > 0.0 and not field(o).is_empty():
			out.append(field(o))
	return out


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	if phase != BET:
		return
	var peer: int = seats[seat]
	var mine: Array = bets.get(peer, [])
	match what:
		&"bet":
			if args.size() != 2 or not args[0] is String or not options().has(args[0]) or mine.size() >= CHIPS_MOST:
				return
			var amount: int = server_stake(seat, int(args[1]))
			if amount <= 0:
				return
			mine.append([args[0], amount, int(args[1])])
			bets[peer] = mine
			go.erase(peer)
			if left_t < 0.0 and count() > 1:
				left_t = WAIT
		&"undo":
			if mine.is_empty():
				return
			var c: Array = mine.pop_back()
			bank().server_refund(peer, c[1], id, c[2])
			if mine.is_empty():
				bets.erase(peer)
			go.erase(peer)
			if bets.is_empty():
				left_t = -1.0
		&"go":
			if not peer in go:
				go.append(peer)
			if not bets.is_empty() and seats.all(func(p: int) -> bool: return p == 0 or p in go):
				_server_start()
				return
	_share()


## Gość dorzuca żeton. Gdy przy stole ktoś z ekipy siedzi, żeton czeka na jego rundę; inaczej stół rusza sam.
func server_npc(who: int, amount: int) -> bool:
	if phase != BET or (bets.has(who) and bets[who].size() >= 2):
		return false
	var all: Array = options().keys()
	var mine: Array = bets.get(who, [])
	mine.append([npc_pick(all), amount, -1])
	bets[who] = mine
	if left_t < 0.0 and count() == 0:
		left_t = NPC_WAIT
	_share()
	return true


## Na co stawia gość.
func npc_pick(all: Array) -> String:
	return all.pick_random()


func _only_npc() -> bool:
	return not bets.is_empty() and bets.keys().all(func(p: int) -> bool: return p < 0)


func _share() -> void:
	push(&"bets", [bets, go, left_t])


func _server_start() -> void:
	left_t = -1.0
	push(&"play", [server_roll(), bets])
	later(play_time(outcome), _server_settle)


func _server_settle() -> void:
	var out: Dictionary = {}
	for peer: int in bets:
		var list: Array = []
		for c: Array in bets[peer]:
			list.append([c[1], pays(c[0], outcome), c[2]])
		out[peer] = bank().server_pay_many(peer, list, id) if peer > 0 else roundi(list.reduce(func(n: float, c: Array) -> float: return n + float(c[0]) * float(c[1]), 0.0))
	push(&"show", [out])
	later(show_time(), func() -> void:
		bets = {}
		go = []
		_share())


func server_gone(peer: int, _seat: int) -> void:
	if phase == BET and bets.has(peer):
		for c: Array in bets[peer]:
			bank().server_refund(peer, c[1], id, c[2])
		bets.erase(peer)
	go.erase(peer)
	if phase == BET:
		if bets.is_empty():
			left_t = -1.0
		_share()


func state() -> Array:
	return [phase, bets, go, left_t, outcome]


func set_state(s: Array) -> void:
	phase = s[0]
	bets = s[1]
	go = s[2]
	left_t = s[3]
	outcome = s[4]
	_lay_chips()


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"bets":
			var before: int = _count_chips()
			if phase != BET:
				phase = BET
				phase_t = 0.0
				wins = {}
				glow.show_wins([])
			bets = (args[0] as Dictionary).duplicate(true)
			go = (args[1] as Array).duplicate()
			left_t = args[2]
			_lay_chips()
			if _count_chips() > before:
				play("zeton", Vector3(0, 0.9, 0), -4.0, randf_range(0.94, 1.08))
			on_bets()
		&"play":
			outcome = args[0]
			bets = (args[1] as Dictionary).duplicate(true)
			phase = PLAY
			phase_t = 0.0
			left_t = -1.0
			Couch.each(func() -> void:
				var mine: Array = bets.get(multiplayer.get_unique_id(), [])
				if not mine.is_empty():
					_last = mine.filter(func(c: Array) -> bool: return c[2] >= 0 and c[2] < CasinoCatalog.ALL_IN).map(func(c: Array) -> Array: return [c[0], c[2]])
				if level >= CasinoCatalog.ALL_IN:
					level = 1)
			on_play()
		&"show":
			wins = args[0]
			phase = SHOW
			phase_t = 0.0
			for peer: int in wins:
				if peer < 0:
					npc_done.emit(peer, _staked(peer), wins[peer])
				else:
					celebrate(peer, _staked(peer), wins[peer], Vector3(0, 1.2, 0))
			if me >= 0 and bets.has(seats[me]) and int(wins.get(seats[me], 0)) == 0:
				play("przegrana", Vector3(0, 1.2, 0), -10.0)
			on_show()
			glow.show_wins(winners())


func _staked(peer: int) -> int:
	return (bets.get(peer, []) as Array).reduce(func(n: int, c: Array) -> int: return n + int(c[1]), 0)


func _count_chips() -> int:
	return bets.values().reduce(func(n: int, l: Array) -> int: return n + l.size(), 0)


## Żetony na polach: każdy gracz ma swój stosik obok środka pola.
func _lay_chips() -> void:
	for s: Node3D in _stacks:
		s.queue_free()
	_stacks.clear()
	var all: Dictionary = options()
	for peer: int in bets:
		var seat: int = maxi(seat_of(peer), 0) if peer > 0 else absi(peer) % 3
		var sums: Dictionary = {}
		for c: Array in bets[peer]:
			if c[2] == CasinoCatalog.ITEM and all.has(c[0]) and not bank().item.is_empty():
				_stacks.append(_mini((all[c[0]]["at"] as Vector3) + chip_shift(seat)))
				continue
			sums[c[0]] = int(sums.get(c[0], 0)) + int(c[1])
		for o: String in sums:
			if all.has(o):
				_stacks.append(chips(seat, sums[o], (all[o]["at"] as Vector3) + chip_shift(seat)))


## Postawiony mebel stoi na polu w miniaturze.
func _mini(at: Vector3) -> Node3D:
	var box := Node3D.new()
	add_child(box)
	box.position = at
	var scene: PackedScene = CasinoBank.item_model(bank().item)
	var m: Node3D = scene.instantiate() if scene != null else thing("karton_maly")
	if m.get_parent() != null:
		m.get_parent().remove_child(m)
	box.add_child(m)
	var b: AABB = ItemCatalog.mesh_bounds(m, m)
	var k: float = 0.10 / maxf(maxf(b.size.x, b.size.y), b.size.z)
	m.scale = Vector3.ONE * k
	m.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * k
	return box


func chip_shift(seat: int) -> Vector3:
	return [Vector3(0, 0, 0), Vector3(0.028, 0, 0.012), Vector3(-0.028, 0, 0.012)][seat]


func frame(delta: float) -> void:
	phase_t += delta
	if multiplayer.is_server() and phase == BET and _only_npc() and (left_t < 0.0) != (count() > 0):
		left_t = -1.0 if count() > 0 else NPC_WAIT      # ktoś z ekipy usiadł (goście czekają na niego) albo właśnie wstał
		_share()
	if left_t >= 0.0:
		left_t -= delta
		if left_t < 0.0 and multiplayer.is_server() and phase == BET and not bets.is_empty():
			_server_start()


func running() -> bool:
	return super() or phase != BET or not bets.is_empty()


# --- Grający ------------------------------------------------------------------------------------------------------

func my_bets() -> Array:
	return bets.get(seats[me], []) if me >= 0 else []


func targets() -> Array:
	if phase != BET:
		return []
	var out: Array = []
	var all: Dictionary = options()
	for o: String in all:
		out.append([o, all[o]["at"], all[o].get("r", 60.0)])
	return out


func buttons() -> Array:
	if phase != BET:
		return []
	var out: Array = []
	if my_bets().is_empty() and not _last.is_empty():
		out.append({"id": "again", "text": "Same as Last Time", "key": "Space"})
	else:
		out.append({"id": "go", "text": "Waiting for the others" if me >= 0 and seats[me] in go else "Start", "key": "Space", "off": my_bets().is_empty() and count() < 2 or me >= 0 and seats[me] in go,
				"color": UITheme.HUD_GREEN})
	if not my_bets().is_empty():
		out.append({"id": "undo", "text": "Undo", "key": "RMB"})
	return out


func can_stake() -> bool:
	return phase == BET


func shows_me() -> bool:
	return false   # własny kask zasłaniałby stół; kumpli widać


func click(what: Variant) -> void:
	match what:
		"go":
			ask(&"go")
		"undo":
			undo()
		"again":
			for c: Array in _last:
				ask(&"bet", [c[0], c[1]])
		_:
			if what is String and options().has(what) and can_pay():
				ask(&"bet", [what, level])


func undo() -> void:
	if phase == BET and not my_bets().is_empty():
		ask(&"undo")


func hover_text(what: Variant) -> String:
	var all: Dictionary = options()
	if not what is String or not all.has(what):
		return ""
	return "%s  %s" % [all[what]["name"], CasinoCatalog.times(all[what]["mult"])]


func rows() -> Array:
	var out: Array = []
	var all: Dictionary = options()
	for o: String in all:
		out.append([all[o]["name"], CasinoCatalog.times(all[o]["mult"]), my_bets().any(func(c: Array) -> bool: return c[0] == o)])
	return out


## Postać przy stole: łapy na blacie (wysokość y), w trakcie losowania nerwy, po wygranej ręce w górę, po przegranej za głowę.
func table_pose(m: WorkerMotion, t: float, seat: int, y: float) -> void:
	var a: float = t + seat * 1.7
	var bet: bool = bets.has(seats[seat])
	if phase == SHOW and bet:
		var up: float = smoothstep(0.0, 0.25, phase_t)
		if int(wins.get(seats[seat], 0)) > 0:
			for i in 2:
				m.hand(i, Vector3(-0.26 if i == 0 else 0.26, 1.45 + 0.07 * sin(t * 13.0 + i), -0.12), up, 0.0, 0.0)
				m.curl(i, 0.9)
			m.hips(Vector3(0, 0.05 * absf(sin(t * 6.5)), 0))
			m.head(Vector3(10.0, 0, 5.0 * sin(t * 6.5)))
		else:
			for i in 2:
				m.hand(i, Vector3(-0.17 if i == 0 else 0.17, 1.50, 0.0), up, 0.0, 0.0)
				m.curl(i, 0.2)
			m.head(Vector3(-16.0 * up, 9.0 * sin(t * 5.0) * up, 0))
			m.chest(Vector3(-9.0 * up, 0, 0))
		return
	var tense: float = float(phase == PLAY and bet)
	for i in 2:
		m.hand(i, Vector3(-0.20 if i == 0 else 0.20, y + 0.025 * tense * absf(sin(a * 9.0 + i * PI * 0.5)), -0.40), 1.0, 0.0, 0.0)
		m.curl(i, 0.15 + 0.7 * tense)
	m.chest(Vector3(-8.0 - 5.0 * tense, 3.0 * sin(a * 0.8), 0))
	m.head(Vector3(-2.0 + 4.0 * tense, 6.0 * sin(a * 0.6) * (1.0 - tense), 0))
	m.hips(Vector3(0.012 * sin(a * 1.1), -0.01, 0))


## Krupier przy stole z kartami: ręce na suknie, w trakcie rozdania prawa chodzi między sabotem a stołem.
static func croupier(m: WorkerMotion, t: float, busy: bool) -> void:
	var k: float = 0.5 + 0.5 * sin(t * 7.0) if busy else 0.0
	m.hand(0, Vector3(-0.42, 0.88, -0.44).lerp(Vector3(-0.10, 0.90, -0.58), k), 1.0, 0.0, 0.0)
	m.hand(1, Vector3(0.20, 0.87, -0.42), 1.0, 0.0, 0.0)
	m.curl(0, 0.5)
	m.chest(Vector3(-9.0, 5.0 * sin(t * 0.8), 0))
	m.head(Vector3(-9.0, 12.0 * sin(t * 0.55), 0))
