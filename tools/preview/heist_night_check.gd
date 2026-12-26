extends "res://tools/preview/heist_check.gd"
## Włamanie: ulica (podejrzliwi przechodnie) i świt (limit czasu).
## godot --headless --path . --fixed-fps 60 res://tools/preview/heist_night_check.tscn -- <dom z HeistCatalog.TARGETS>

const FAR := Vector3(0, 60, 0)

var street: HeistStreet
var m: PedestrianManager
var up: Vector3
var _front: Vector3
var _loot: Grabbable


func _ready() -> void:
	var which: String = _which()
	var o: HomeOwner = await _setup(which)
	if o == null:
		get_tree().quit(1)
		return
	street = heist.street
	m = PedestrianManager.instance
	up = heist.house.global_position + FAR
	_front = heist.house.global_transform * Vector3(0, 0, float(heist.house.get_meta("street_z", -8.0)))
	street._walker_t = 1e9
	for it: Grabbable in heist.house.items:
		if it.stowed == null and it.mass > 5.0 and it.mass < 40.0:
			_loot = it
	await _stare()
	await _talk()
	await _phone()
	await _walker()
	await _dawn(o)
	_done = true
	print("KONIEC noc %s, błędów: %d" % [which, bad])
	get_tree().quit(mini(bad, 100))


func _clear() -> void:
	me.global_position = up
	me.gear.body = []
	if _loot != null:
		_loot.holders.clear()


## Przechodzień na chodniku przed domem, przodem do gracza, który stoi `d` metrów dalej.
func _passer(d: float) -> Pedestrian:
	var n: int = m.graph.nearest(_front)
	var ped: Pedestrian = null
	while ped == null or ped.variant == 2:
		ped = m._spawn(n)
	var way: Vector3 = (heist.house.global_position - ped.global_position)
	way.y = 0.0
	way = way.normalized()
	var at: Vector3 = ped.global_position + way.rotated(Vector3.UP, 0.6) * d
	for k in 12:            # wolna linia wzroku
		var q := PhysicsRayQueryParameters3D.create(ped.global_position + Vector3.UP * 1.4, at + Vector3.UP * 1.3, 1)
		if not heist.inside(at) and get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			break
		at = ped.global_position + way.rotated(Vector3.UP, 0.6 + k * 0.5) * d
	me.global_position = at
	ped.busy = false
	ped.pause_t = 0.0
	ped.speed_base = 0.05            # nie odchodzi za szybko
	ped.rotation.y = atan2(-(at.x - ped.global_position.x), -(at.z - ped.global_position.z))
	return ped


func _level(ped: Pedestrian) -> int:
	return int((street.marks.get(ped.id, {}) as Dictionary).get("level", 0))


func _stare() -> void:
	var ped: Pedestrian = _passer(5.0)
	await _sec(4.0)
	_check("zwykły spacer nikogo nie dziwi", _level(ped) == 0)
	_loot.holders[1] = {"point": Vector3.ZERO, "target": _loot.global_position, "support": Vector3.ZERO}
	_loot.set_physics_process(false)
	var t: float = Time.get_ticks_msec()
	var ticks: int = Engine.get_physics_frames()
	var stared: bool = await _until(func() -> bool: return _level(ped) == HeistStreet.STARE, 20.0)
	_check("noszenie mebli: gapi się po %.1f s" % ((Engine.get_physics_frames() - ticks) / 60.0), stared)
	_clear()
	var calm: bool = await _until(func() -> bool: return _level(ped) == 0, 20.0)
	_check("zniknięcie z oczu uspokaja", calm and street._done.has(ped.id) and not ped.busy)
	m.despawn(ped.id)
	ped = _passer(5.0)
	me.gear.body = ["balaclava"]
	ticks = Engine.get_physics_frames()
	stared = await _until(func() -> bool: return _level(ped) == HeistStreet.STARE, 20.0)
	_check("kominiarka: gapi się po %.1f s" % ((Engine.get_physics_frames() - ticks) / 60.0), stared)
	_clear()
	var gone: int = ped.id
	m.despawn(ped.id)
	await _sec(0.5)
	_check("świadek znika z listy", not street.marks.has(gone))


func _talk() -> void:
	var ped: Pedestrian = _passer(2.0)
	street._mark(ped.id, HeistStreet.STARE)
	street._susp[ped.id] = 0.6
	_check("koło wymówek: %d pozycji" % HeistStreet.options().size(), street.handles(ped.id) and HeistStreet.options().size() == 7)
	street._told[ped.id] = {"sen": true}         # raz już to słyszał
	m.social._server_talk(1, ped.id, "sen")
	_check("dwa razy ta sama bajka nie przejdzie", street._susp.get(ped.id, 0.0) > 0.7 and not street._done.has(ped.id))
	m.social._server_talk(1, ped.id, HeistStreet.BRIBE_ID)
	_check("stówka na lody załatwia sprawę", street._done.has(ped.id) and street.bribes == HeistStreet.BRIBE and _level(ped) == 0)
	await _sec(4.0)
	_check("i idzie dalej", not ped.busy and ped.pause_t <= 0.0)
	m.despawn(ped.id)
	_clear()


func _phone() -> void:
	var ped: Pedestrian = _passer(5.0)
	me.gear.body = ["balaclava"]
	var calls: bool = await _until(func() -> bool: return _level(ped) == HeistStreet.CALL, 25.0)
	_check("dzwoni (gest: %s)" % ped.gesture, calls)
	m.knock(ped, Vector3(3, 2, 0), 1.0, false, "gracz", 1)
	await _sec(1.0)
	_check("popchnięty nie dodzwonił się", _level(ped) == 0 and not heist.police.called)
	_clear()
	m.despawn(ped.id)
	await _sec(0.5)
	ped = _passer(5.0)
	me.gear.body = ["balaclava"]
	calls = await _until(func() -> bool: return heist.police.called, 40.0)
	_check("dodzwonił się: policja za %.0f s" % heist.police.left, calls and heist.police.left > 60.0)
	await _sec(0.5)
	_check("po telefonie znaki znikają", street.marks.is_empty())
	_clear()
	m.despawn(ped.id)
	heist.police.called = false
	heist.police.watch.queue_free()
	heist.police.watch = null


## Ktoś wraca nocą do domu: rodzi się poza wzrokiem i przechodzi pod domem.
func _walker() -> void:
	for id: int in m.peds.keys():
		if not (m.peds[id] as Pedestrian).persistent:
			m.despawn(id)
	me.global_position = heist.house.global_position + Vector3(0, 0.3, 0)
	mate.global_position = me.global_position
	var before: Array = m.peds.keys()
	var ok: bool = street._send_walker(m)
	var who: Pedestrian = null
	for id: int in m.peds:
		if not before.has(id):
			who = m.peds[id]
	_check("ktoś wraca do domu z %.0f m" % (who.global_position.distance_to(_front) if who != null else -1.0), ok and who != null)
	if who == null:
		return
	var near: Array = [99.0]
	await _until(func() -> bool:
		if is_instance_valid(who):
			near[0] = minf(near[0], who.global_position.distance_to(_front))
		return near[0] < 4.5 or not is_instance_valid(who), 70.0)
	_check("przeszedł pod domem (%.1f m od furtki)" % near[0], near[0] < 4.5)
	me.global_position = up


func _dawn(o: HomeOwner) -> void:
	me.global_position = heist.house.global_position + Vector3(0, 0.3, 0)
	await _sec(1.0)
	_check("po wejściu leci czas: do świtu %s" % HeistSession.clock(heist.left), heist.night > 300.0 and heist.left > 0.0 and heist.left < heist.night)
	me.global_position = up
	mate.global_position = up + Vector3(2, 0, 0)
	heist.left = 31.0
	await _until(func() -> bool: return o.sleeping(), 60.0 if not o.sleeping() else 0.0)
	heist.left = minf(heist.left, 3.0)
	await _until(func() -> bool: return heist.morning >= 0.0, 5.0)
	await _sec(1.0)
	var all_up: bool = heist.owners.all(func(w: HomeOwner) -> bool: return not w.sleeping() and w.up)
	_check("świt: budzik i wszyscy na nogach", heist.morning >= 0.0 and all_up)
	_check("nikogo pod domem, więc sąsiedzi śpią", not heist._at_house())
	heist.morning = 41.0
	await _sec(2.0)
	_check("policji nie ma", not heist.police.called)
	var slept: Array = [false]
	await _until(func() -> bool:
		slept[0] = slept[0] or heist.owners.any(func(w: HomeOwner) -> bool: return w.sleeping())
		return slept[0], 40.0)
	_check("nikt się już nie kładzie (stan %d)" % o.state, not slept[0])
	me.global_position = _front
	await _sec(2.0)
	_check("ekipa pod domem o świcie: sąsiedzi dzwonią", heist.police.called)
