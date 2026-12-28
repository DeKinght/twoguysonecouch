extends Node3D
## Nocne włamanie od początku do końca bez renderowania: zamek, sejf, hałas, pobudka, wymówka, kapeć, telefon, policja, kajdanki, rozliczenie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/heist_check.tscn -- <dom z HeistCatalog.TARGETS, np. tesciowa>

var bad: int = 0
var heist: HeistSession
var gen: WorldGenerator
var me: Player
var mate: Player


var _was: Dictionary = {}
var _done: bool = false


## Zmiany stanu domowników (do czytania przebiegu).
func _physics_process(_dt: float) -> void:
	if heist == null:
		return
	for o: HomeOwner in heist.owners:
		if _was.get(o) != o.state:
			_was[o] = o.state
			print("    %.1f s: %s -> %s (czujność %.2f, wezwano %s, pyta %d, blefy %d)" % [Engine.get_physics_frames() / 60.0, o.info["name"], ["czeka", "śpi", "wierci się", "szuka", "pyta", "goni", "dzwoni", "wraca", "obchód"][o.state], o.alert, o.called, o.asked, o.bluffs])


func _check(what: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", what)
	bad += int(not ok)


func _sec(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame


## Czeka na warunek najwyżej `s` sekund gry.
func _until(f: Callable, s: float) -> bool:
	for i in int(s * 60):
		if f.call():
			return true
		await get_tree().physics_frame
	return f.call()


func _player(id: String, at: Vector3) -> Player:
	var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	pl.name = id
	pl.position = at
	pl.set_multiplayer_authority(int(id))
	add_child(pl)
	Net.players[int(id)] = pl
	pl.set_physics_process(false)
	return pl


func _ready() -> void:
	var which: String = _which()
	var o: HomeOwner = await _setup(which)
	if o == null:
		get_tree().quit(1)
		return
	await _sec(1.0)
	var pd: Pedestrian = o.ped()
	_check("leży na łóżku (%.2f m)" % pd.global_position.distance_to(o.bed.global_position), pd.rest_on == o.bed and pd.global_position.distance_to(o.bed.global_position) < 1.6)
	_places()
	for ow: HomeOwner in heist.owners:
		var side: Vector3 = ow._side_of_bed()
		var row: Array = []
		for n: String in heist.target["doors"]:
			row.append(heist.nav.path_length(side, heist.nav.closest((heist.house.find_child(n, true, false) as Node3D).global_position)))
		var ring: Array = []
		for k in 8:
			var q: Vector3 = heist.nav.closest(ow.bed.global_position + Vector3(1.6, -0.3, 0).rotated(Vector3.UP, TAU * k / 8.0))
			ring.append("%s %.1f" % [heist.house.to_local(q).snappedf(0.01), heist.nav.path_length(side, q)])
		print("  start: wstaje %s, łóżko %s wymiar %s, trasy do drzwi %s, wokół %s" % [heist.house.to_local(side), heist.house.to_local(ow.bed.global_position), ow.bed.size, row, ring])
	for s: HeistSpot in heist.spots:
		if s.kind == "alarm":
			await _alarm(s)
	await _doors()
	if heist.safe() != null:
		await _safe()
	await _noise(o)
	await _voice(o)
	await _excuse(o)
	await _chase(o)
	await _police()
	_settle()
	_done = true
	print("KONIEC %s, błędów: %d" % [which, bad])
	get_tree().quit(mini(bad, 100))


static func _which() -> String:
	return OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "tesciowa"


## Miasto z tym domem, dwóch graczy wysoko nad nim i śpiący domownik.
func _setup(which: String) -> HomeOwner:
	TestCompany.open()
	var gear := GearWorld.new()
	gear.name = "Gear"
	add_child(gear)
	var job: Dictionary = {}
	for j: Dictionary in HeistCatalog.contracts(77):
		print("  %s: łup ~%d zł, rzeczy %d, drobiazgów %d, zamówienie %s (%s), sprzęt %s" % [j["title"], j["value"], j["items"].size(), j["loot"].size(), j["prize"].get("name", "BRAK"), j["prize"].get("node", "BRAK"), j["tools"]])
		_check("jest zamówiona rzecz: %s" % j["title"], j["prize"].has("node"))
		if j["target"] == which:
			job = j
	gen = WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(7)
	Night.begin(self, gen)
	heist = HeistSession.new()
	heist.name = "Job"
	heist.setup(job, gen.pickup_house)
	var loot := LootTracker.new()
	loot.name = "Loot"
	loot.setup(gen.pickup_house.loot)
	heist.add_child(loot)
	gen.add_child(heist)
	var far: Vector3 = gen.pickup_house.global_position + Vector3(0, 60, 0)
	me = _player("1", far)
	mate = _player("2", far + Vector3(3, 0, 0))
	for it: Grabbable in heist.house.items:
		it.tree_exiting.connect(func() -> void: if not _done: print("  ZNIKA %s (%s) w %d ms, ostatni hałas: %s" % [it.name, it.item_name, Time.get_ticks_msec(), heist.events]))
	var o: HomeOwner = heist.owners[0]
	var up: bool = await _until(func() -> bool: return o.ped() != null and o.state != HomeOwner.WAIT, 60.0)
	_check("domownik jest i śpi", up and o.sleeping())
	return o if up else null


## Sejf nie stoi w meblu, skrzynka i panel wiszą na ścianie, klucze leżą na podłodze.
func _places() -> void:
	var space := get_world_3d().direct_space_state
	if heist.safe() != null:
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.50, 0.40, 0.34)
		q.shape = box
		q.transform = heist.safe().global_transform * Transform3D(Basis(), Vector3(0, 0.32, 0))
		q.collision_mask = 5
		q.exclude = [heist.safe().get_rid()]
		var hits: Array = space.intersect_shape(q, 8).map(func(h: Dictionary) -> String: return String((h["collider"] as Node).name))
		_check("sejf ma swoje miejsce %s" % [hits], hits.is_empty())
		if not hits.is_empty():
			_find_place(q)
		q.transform = heist.safe().global_transform * Transform3D(Basis(), Vector3(0, 0.4, 0.62))
		hits = space.intersect_shape(q, 8).map(func(h: Dictionary) -> String: return String((h["collider"] as Node).name))
		_check("jest miejsce przed sejfem %s" % [hits], hits.is_empty())
	for s: HeistSpot in heist.spots:
		var from: Vector3 = s.global_position + (s.global_basis.z * 0.2 if s.kind in ["telefon", "alarm"] else Vector3.UP * 0.4)
		var to: Vector3 = s.global_position - (s.global_basis.z * 0.1 if s.kind in ["telefon", "alarm"] else Vector3.UP * 0.12)
		_check("%s ma oparcie" % s.kind, not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty())


## Panel alarmu odlicza po otwarciu drzwi, zagłuszacz go ucisza.
func _alarm(s: HeistSpot) -> void:
	s.server_arm()
	await _sec(2.0)
	_check("alarm odlicza (%.0f s)" % s.left, s.left > 5.0)
	me.gear.slots[0] = {"id": "alarm_jammer", "uses": 0}
	print("  panel: ", s.interact_text() if s.has_method("interact_text") else "")
	s.server_use(me, "jammer")
	await _sec(1.0)
	_check("zagłuszony (%.0f)" % s.left, s.left <= 0.0 and not heist.police.called)
	me.gear.slots[0] = {}


## Wypisuje wolne miejsca przy ścianach, gdzie zmieści się sejf (układ domu, obrót w stopniach).
func _find_place(q: PhysicsShapeQueryParameters3D) -> void:
	var space := get_world_3d().direct_space_state
	var y: float = float(heist.target["safe"][1])
	var out: Array = []
	for xi in range(-36, 37):
		for zi in range(-20, 21):
			for deg: float in [0.0, 90.0, 180.0, 270.0]:
				var t: Transform3D = heist.house.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3(xi * 0.25, y, zi * 0.25))
				var wall: bool = true
				for sx: float in [-0.22, 0.22]:
					wall = wall and not space.intersect_ray(PhysicsRayQueryParameters3D.create(t * Vector3(sx, 0.3, 0.0), t * Vector3(sx, 0.3, -0.42), 1)).is_empty()
				if not wall or not heist.nav.in_area(t.origin, 0.0):
					continue
				q.transform = t * Transform3D(Basis(), Vector3(0, 0.32, 0))
				if not space.intersect_shape(q, 1).is_empty():
					continue
				q.transform = t * Transform3D(Basis(), Vector3(0, 0.4, 0.62))
				if space.intersect_shape(q, 1).is_empty():
					out.append("%.2f,%.2f,%d" % [xi * 0.25, zi * 0.25, int(deg)])
	print("  wolne miejsca: ", " | ".join(out))


func _doors() -> void:
	var locks: Array = heist.target["doors"].map(func(n: String) -> Door: return heist.house.find_child(n, true, false) as Door)
	_check("drzwi zamknięte: %d" % locks.size(), locks.all(func(d: Door) -> bool: return d != null and d.lock != null and d.lock.locked))
	var d: Door = locks[0]
	d._server_toggle()
	_check("bez otwarcia zamka nie wejdą", not d.is_open)
	me.gear.slots[0] = {"id": "lockpick", "uses": 0}
	_check("podpowiedź: %s" % d.interact_text(), d.interact_text().contains("wytrych"))
	me.global_position = d.global_position + Vector3(0, 0, -1)
	d.interact()
	_check("minigra ruszyła", heist.work.active() and heist.work.need == 3)
	heist.work._from = me.global_position
	for i in 3:
		heist.work.progress = (heist.work.zone.x + heist.work.zone.y) * 0.5
		heist.work.tap()
	await _sec(0.6)
	_check("wytrych otworzył", not d.lock.locked and d.is_open)
	d._server_toggle()
	for s: HeistSpot in heist.spots:
		if s.lucky:
			s.server_use(me, "look")
	await _sec(0.2)
	if not (heist.target["keys"] as Array).is_empty():
		_check("klucz znaleziony: %s" % locks[1].interact_text(), heist.has_key)
	me.gear.slots[0] = {}


func _safe() -> void:
	var s: HeistSafe = heist.safe()
	var hidden: Array = heist.house.loot.filter(func(it: Grabbable) -> bool: return it.stowed == s.store)
	_check("w sejfie %d rzeczy" % hidden.size(), hidden.size() == 3 and not hidden[0].visible)
	me.global_position = s.to_global(Vector3(0, 0.1, 0.9))
	me.gear.slots[0] = {"id": "safe_drill", "uses": 0}
	s.server_use(me, "drill")
	_check("wiertarka założona", s.drill >= 0.0 and not me.gear.has("safe_drill"))
	var gear := GearWorld.of(get_tree())
	_check("spis sprzętu zna wiertarkę na sejfie", _drills(gear.kit(func(_p: Vector3) -> bool: return true)) == 1)
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)      # odchodzi, żeby domownik go nie zastał
	var jams: Array = [0]
	await _until(func() -> bool:
		if s.jammed:
			jams[0] += 1
			s.server_use(me, "kick")
		return not s.locked, 45.0)
	_check("sejf otwarty wiertarką, zacięć %d" % jams[0], not s.locked and jams[0] == 2)
	await _sec(1.0)
	_check("gotówka na wierzchu", hidden[0].visible)
	# Kumpel otwiera na słuch, gdy wiertarka jeszcze wierci: odpada na podłogę, a nie przepada.
	s.locked = true
	s._rpc_drill(5.0, false)
	s.server_use(mate, "ear")
	s.server_use(mate, "ear")
	await _sec(0.2)
	_check("otwarty na słuch w trakcie wiercenia: wiertarek %d" % _drills(gear.kit(func(_p: Vector3) -> bool: return true)),
			_drills(gear.kit(func(_p: Vector3) -> bool: return true)) == 2)
	for n: Node in gear.get_children():
		if n is GearItem:
			gear.server_remove(n as GearItem)          # nie leżą na drodze przy wyjmowaniu
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)
	await _take_out(s, hidden)
	for o: HomeOwner in heist.owners:
		print("  po wierceniu czujność %.2f, stan %d" % [o.alert, o.state])


func _drills(kit: Array) -> int:
	return kit.filter(func(d: Dictionary) -> bool: return d["id"] == "safe_drill").size()


## Wyjmowanie z sejfu w rękach: banknoty i zegarek wiszą spokojnie, a samo wyjęcie nikogo nie budzi.
func _take_out(s: HeistSafe, hidden: Array) -> void:
	var top: float = 0.0
	var far: float = 0.0
	var before: float = 0.0
	for o: HomeOwner in heist.owners:
		o.alert = 0.0
		o.nerves = 0.0
	for it: Grabbable in hidden:
		var hand: Vector3 = s.to_global(Vector3(0, 0.9, 1.1))
		it._server_begin_hold(1, Vector3(it.size.x * 0.4, 0.0, it.size.z * 0.4), hand)
		for i in 150:
			if i > 90:
				hand += s.global_basis.x * 0.02
			it._server_update_hold(1, hand)
			await get_tree().physics_frame
			top = maxf(top, it.linear_velocity.length())
			far = maxf(far, it.global_position.distance_to(hand) if i > 60 else 0.0)
			for o: HomeOwner in heist.owners:
				before = maxf(before, o.alert)
		it.server_end_hold(1)
		await _sec(0.7)       # spada na podłogę
	_check("rzeczy z sejfu wiszą spokojnie: najwyżej %.1f m/s, %.2f m od ręki" % [top, far], top < 9.5 and far < 0.6)
	_check("wyjmowanie nikogo nie budzi: czujność %.2f" % before, before < HomeOwner.STIR_AT)


func _noise(o: HomeOwner) -> void:
	await _until(func() -> bool: return o.sleeping(), 90.0)
	print("  stan %d, wezwano %s, brakuje %s" % [o.state, o.called, o.missing])
	o.alert = 0.0
	o.nerves = 0.0
	var pd: Pedestrian = o.ped()
	var hall: Vector3 = pd.global_position + Vector3(3.5, 1.0, 2.0)
	var a: Array = []
	for t: Array in [["krok", 0.055], ["krzesło", 0.2], ["łom", 0.55]]:
		o.alert = 0.0
		HeistSession.noise(hall, t[1], t[0])
		a.append("%s %.2f" % [t[0], o.alert])
	_check("słyszy: %s" % ", ".join(a), o.alert > 0.15 and o.alert < 0.65)
	o.alert = 0.4
	await _sec(0.5)
	_check("wierci się", o.state == HomeOwner.STIR)
	o.alert = 0.0
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)
	HeistSession.noise(o.bed.global_position + Vector3(1.5, 0, 0), 1.6, "gong")
	await _sec(0.6)
	_check("obudził się i sprawdza (stoi: %s)" % pd.is_standing(), o.state == HomeOwner.LOOK and pd.rest_on == null)
	var back: bool = await _until(func() -> bool: return o.sleeping(), 90.0)
	_check("nic nie znalazł i wrócił do łóżka", back and o.missing.is_empty())
	print("  brakuje mu: ", o.missing, " łóżko: ", is_instance_valid(o.bed))


## Rozmowa graczy obok śpiącego: ile czujności po `s` sekundach mówienia (co pół sekundy jedna ocena, jak z Voice).
func _speak(o: HomeOwner, db: float, d: float, s: float) -> float:
	o.alert = 0.0
	o.nerves = 0.0
	await _until(func() -> bool: return o.sleeping(), 90.0)
	# Tam, gdzie nic nie zasłania: wprost nad łóżkiem w bok od głowy.
	var ear: Vector3 = o.ped().global_position + Vector3.UP * 0.4
	var best := Vector3.INF
	for k in 16:
		var at: Vector3 = ear + Vector3(d, 0.7, 0).rotated(Vector3.UP, TAU * k / 16.0)
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ear, at, 1)).is_empty() and heist.inside(at - Vector3.UP * 1.0):
			best = at
			break
	if best == Vector3.INF:
		best = ear + Vector3(0, 0.7, d)
	me.global_position = best - (VoiceSpeaker.mouth(me) - me.global_position)
	await _sec(0.6)          # samo przeniesienie gracza liczy się jak skok
	o.alert = 0.0
	var top: float = 0.0
	for i in int(s * 2.0):
		HeistSession.voice(1, db)
		top = maxf(top, o.alert)
		if await _until(func() -> bool: return not o.sleeping(), 0.5):
			break
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)      # zanim obudzony go zobaczy
	return top


func _voice(o: HomeOwner) -> void:
	var quiet: float = await _speak(o, -9.0, 1.2, 20.0)
	_check("szept przy łóżku przez 20 s: czujność %.2f" % quiet, quiet == 0.0 and o.state == HomeOwner.SLEEP)
	var talk: float = await _speak(o, 0.0, 6.0, 20.0)
	_check("rozmowa 6 m od łóżka przez 20 s: %.2f" % talk, talk < HomeOwner.STIR_AT)
	var near: float = await _speak(o, 0.0, 2.0, 20.0)
	_check("rozmowa przy samym łóżku przez 20 s: %.2f" % near, near > HomeOwner.STIR_AT)
	var yell: float = await _speak(o, 12.0, 4.0, 4.0)
	_check("krzyk 4 m od łóżka: %.2f, wstał: %s" % [yell, o.state == HomeOwner.LOOK], o.state == HomeOwner.LOOK)
	_check("na pasku: %s" % heist.last_noise, heist.last_noise == "wasze krzyki")
	o.alert = 0.0
	await _until(func() -> bool: return o.sleeping(), 90.0)
	me.gear.slots[0] = {"id": "megafon", "uses": 0}
	me.gear.active = 0
	var horn: float = await _speak(o, -12.0, 4.0, 3.0)
	me.gear.slots[0] = {}
	me.gear.active = -1
	_check("szept przez megafon budzi: %.2f, na pasku: %s" % [horn, heist.last_noise], o.state == HomeOwner.LOOK and heist.last_noise == "megafon")
	o.alert = 0.0
	_check("po krzykach wrócił do łóżka", await _until(func() -> bool: return o.sleeping(), 90.0))


## Stawia gracza przed domownikiem, tam gdzie go widać.
func _face(o: HomeOwner, pl: Player, d: float) -> bool:
	var pd: Pedestrian = o.ped()
	for dist: float in [d, d * 0.7, 1.5]:
		for k in 24:
			var way := Vector3(0, 0, dist).rotated(Vector3.UP, TAU * k / 24.0)
			var at: Vector3 = heist.nav.closest(pd.global_position + way)
			if at.distance_to(pd.global_position) < dist * 0.6 or absf(at.y - pd.global_position.y) > 0.4:
				continue
			pl.global_position = at + Vector3.UP * 0.05
			pl.torch.on = true
			pd.rotation.y = atan2(-(at.x - pd.global_position.x), -(at.z - pd.global_position.z))
			if o.sees(pd, pl):
				return true
	return false


func _excuse(o: HomeOwner) -> void:
	await _sec(1.0)
	o._where = o.bed.global_position + Vector3(1.5, 0, 0)
	o._wake(o.ped())
	await _sec(0.5)
	_check("widzi gracza", _face(o, me, 2.5))
	var asked: bool = await _until(func() -> bool:
		if o.state == HomeOwner.LOOK:
			_face(o, me, 2.5)
		return o.state == HomeOwner.ASK, 6.0)
	_check("pyta, co tu robią (stan %d)" % o.state, asked and o.asked == 1)
	o.on_talk(o.ped(), me, (o.info["good"] as Array)[0])
	_check("dobra wymówka działa", o.state == HomeOwner.BACK and o.bluffs == 1)
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)
	await _until(func() -> bool: return o.sleeping(), 90.0)
	_check("śpi dalej (stan %d)" % o.state, o.sleeping())


func _chase(o: HomeOwner) -> void:
	o._where = o.bed.global_position + Vector3(1.5, 0, 0)
	o._wake(o.ped())
	me.gear.body = ["balaclava"]
	await _sec(0.5)
	await _until(func() -> bool:
		if o.state == HomeOwner.LOOK:
			_face(o, me, 2.0)
		return o.state == HomeOwner.CHASE, 6.0)
	print("  start: domownik %s, gracz %s, łóżko %s" % [heist.house.to_local(o.ped().global_position), heist.house.to_local(me.global_position), heist.house.to_local(o.bed.global_position)])
	_check("kominiarka = pościg bez pytania", o.state == HomeOwner.CHASE)
	me._down_timer = 0.0
	var hit: bool = await _until(func() -> bool: return int(heist.events.get("slapped", 0)) > 0, 14.0)
	_check("dogonił i strzelił kapciem", hit)
	if not hit:
		var pd: Pedestrian = o.ped()
		print("  dzieli %.2f m, domownik %s, gracz %s, trasa %s, idzie %s, tempo %.2f" % [pd.global_position.distance_to(me.global_position), heist.house.to_local(pd.global_position), heist.house.to_local(me.global_position), heist.nav.path(heist.nav.closest(pd.global_position), heist.nav.closest(me.global_position)).size(), o._walk.moving, pd.vel.length()])
	me._down_timer = 0.0
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)
	var calling: bool = await _until(func() -> bool: return o.state == HomeOwner.CALL, 25.0)
	_check("dzwoni na policję", calling)
	var called: bool = await _until(func() -> bool: return heist.police.called, 12.0)
	_check("policja wezwana, %.0f s" % heist.police.left, called)


func _police() -> void:
	# Bus stoi tam, gdzie zwykle zatrzymuje się radiowóz.
	var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
	gen.add_child(van)
	var spot: Vector3 = heist.police._street(6.5)
	van.global_transform = Transform3D(Basis(Vector3.UP, heist.house.global_rotation.y + PI * 0.5), spot + Vector3.UP * 0.8)
	await _sec(2.0)
	var parked: Vector3 = van.global_position
	heist.police.left = 4.0
	var there: bool = await _until(func() -> bool: return heist.police.arrived, 8.0)
	_check("radiowóz na miejscu, policjantów %d" % heist.police._ids.size(), there and heist.police._ids.size() == 2 and heist.police._car != null)
	var shove: float = 0.0
	for i in 240:
		await get_tree().physics_frame
		shove = maxf(shove, van.linear_velocity.length())
	_check("bus pod domem nie wystrzelił spod radiowozu (%.1f m/s, przesunięty %.1f m, od radiowozu %.1f m)" % [shove, parked.distance_to(van.global_position),
			van.global_position.distance_to(heist.police._car.global_position)], shove < 3.0 and parked.distance_to(van.global_position) < 1.5)
	_check("zamki puściły", heist.target["doors"].all(func(n: String) -> bool: return not (heist.house.find_child(n, true, false) as Door).lock.locked))
	var cop: Pedestrian = heist.police._cop(heist.police._ids[0])
	_check("policjant stoi przy ulicy (%.1f m od domu)" % cop.global_position.distance_to(heist.house.global_position), cop != null and heist.nav.in_area(cop.global_position, 1.0))
	me.gear.body = []
	me.global_position = heist.nav.closest(cop.global_position + Vector3(4, 0, 0))
	var got: bool = await _until(func() -> bool: return heist.cuffed.has(1), 14.0)
	_check("skuty", got and me.cuffed)
	mate.global_position = heist.house.global_position + Vector3(0, 60, 0)
	heist._serve(2, "free", me.get_path(), [1])
	_check("za daleko, żeby uwolnić", heist.cuffed.has(1))
	mate.global_position = me.global_position + Vector3(1, 0, 0)
	heist._serve(2, "free", me.get_path(), [1])
	_check("kumpel uwolnił", not heist.cuffed.has(1) and not me.cuffed)


func _settle() -> void:
	me.global_position = heist.house.global_position + Vector3(0, 60, 0)
	mate.global_position = me.global_position
	var prize: Grabbable = null
	var moved: int = 0
	for it: Variant in heist.house.items:
		if is_instance_valid(it) and String(it.name) == String(heist.job["prize"]["node"]):
			prize = it
	for it: Variant in [prize, heist.house.loot[0], heist.owners[0].bed]:
		if is_instance_valid(it):
			(it as Grabbable).freeze = true
			(it as Grabbable).global_position = Vector3(WorldGenerator.HQ_RECT.get_center().x, 5.0 + moved, WorldGenerator.HQ_RECT.get_center().y)
			moved += 1
	heist._count_haul()
	_check("łup policzony: %d rzeczy, %d zł, zamówienie %s" % [heist.haul_count, heist.haul_value, heist.prize_in], heist.haul_count == moved and heist.prize_in)
	var before: int = Company.cash
	var res: Dictionary = heist.server_settle(false)
	print("  ", res["headline"])
	for l: Array in res["lines"]:
		print("  ", l)
	_check("gotówka w kasie: %d -> %d, zaufanie %d, uwaga policji %d" % [before, Company.cash, Company.heist_rep, Company.heat], Company.cash > before and Company.heist_rep >= 2 and Company.heat > 0)
