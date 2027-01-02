class_name TrafficStop
extends Node3D
## Jedna kontrola drogowa (otwiera je TrafficStops): radiowóz na światłach stoi w połowie na chodniku, przed nim zatrzymane auto.
## Gdy ekipa jest w pobliżu, gliniarz podchodzi do okna kierowcy i prowadzi rozmowę (StopLines) - słychać tylko jego. Zawsze kończy się
## łapówką: kierowca odjeżdża, gliniarz wraca do radiowozu i też odjeżdża.
##
## Układ (`at`) jak w robotach drogowych: a - w prawo od osi jezdni, s - do przodu, tak jak jedzie ruch na tym pasie.
##
## Gracz może się wtrącić: gliniarz jest zwykłym przechodniem (PedSocial), więc da się z nim gadać, obrazić go albo przewrócić.
## Kiedy leży albo kogoś goni, kierowca korzysta z okazji i ucieka bez płacenia. Radiowóz da się ukraść.
##
## SIEĆ: auta i gliniarza prowadzi host (TrafficManager, PedestrianManager). Gościom mówi tylko, które to auta (_rpc_cars), i puszcza
## efekty (_rpc_fx).

const SEE: float = 125.0
const GONE: float = 160.0
const START: float = 30.0                ## z tak bliska zaczyna rozmowę
const PAUSE: float = 62.0                ## wszyscy tak daleko: przerywa i zacznie od nowa
const LEASH: float = 60.0
const LATE: float = 12.0                 ## tyle próbuje dojść, gdy coś mu stoi na drodze
const IDS: int = 800_000
const THINK: float = 0.1
const PATROL := Vector2(2.85, -3.0)      ## krawężnik jest w a = 2,8
const CIVIL := Vector2(1.72, 2.4)
const DOOR := Vector2(1.38, -2.5)        ## przy drzwiach kierowcy radiowozu
const AROUND := Vector2(0.38, 0.25)      ## tędy obchodzi tył zatrzymanego auta
const SWING: float = 0.30                ## tyle po zamachu pałka trafia w lampę [s]
const ARRIVED: float = 0.13
const STAY: float = 0.35
const LISTEN: Array[String] = ["lean", "lean", "belt", "slap"]   ## co robi, gdy słucha
const SOUNDS: Dictionary = {
	"glass": "res://assets/audio/items/szklo.wav", "door": "res://assets/audio/van/door_slam.ogg",
}


## Światła na dachu radiowozu: klosze z modelu rozświetlają się na zmianę, po trzy krótkie błyski. Zostają na aucie, gdy ktoś je ukradnie.
class Lightbar extends Node3D:
	const AT := Vector3(0.385, 1.792, -0.337)        ## środek klosza (drugi jest po przeciwnej stronie)
	const SIZE := Vector3(0.43, 0.12, 0.245)
	const COLORS: Array[Color] = [Color("2452ff"), Color("ff1a1a")]
	static var _box: BoxMesh
	static var _halo: QuadMesh
	var t: float = 0.0
	var _lamps: Array = []               ## po jednej stronie: [szkło, poświata]
	var _was: Array[int] = [-1, -1]

	func _ready() -> void:
		if _box == null:
			_box = BoxMesh.new()
			_box.size = SIZE
			_halo = QuadMesh.new()
			_halo.size = Vector2.ONE * 1.5
		for i in 2:
			var at: Vector3 = AT * Vector3(1 - 2 * i, 1, 1)      # lewy klosz modelu jest niebieski (przód auta to +Z)
			var glass := MeshInstance3D.new()
			glass.mesh = _box
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = COLORS[i].lightened(0.25)
			glass.material_override = m
			glass.position = at
			glass.visibility_range_end = 150.0
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(glass)
			var halo := MeshInstance3D.new()
			halo.mesh = _halo
			var h := StandardMaterial3D.new()
			h.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			h.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			h.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			h.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			h.albedo_texture = EmoteFx.puff_texture()
			h.albedo_color = Color(COLORS[i], 0.55)
			halo.material_override = h
			halo.position = at + Vector3.UP * 0.04
			halo.visibility_range_end = 110.0
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(halo)
			_lamps.append([glass, halo])

	func _process(dt: float) -> void:
		t += dt
		var k: float = fposmod(t, 0.9) / 0.9
		for i in 2:
			var q: float = fposmod(k + 0.5 * i, 1.0) * 6.0      # pół cyklu na stronę, w nim trzy błyski
			var on: int = int(q < 3.0 and fposmod(q, 1.0) < 0.55)
			if on == _was[i]:
				continue
			_was[i] = on
			for part: MeshInstance3D in _lamps[i]:
				part.visible = on == 1


var n: int
var stops: TrafficStops
var module: Vector2i
var seed_: int
var frame := Transform3D.IDENTITY
var life: float = 600.0                  ## host: potem kontrola może zniknąć
var scene: String = ""                   ## StopLines.STOPS
var phase: String = "wait"               ## wait, talk, pay, back, lost, done
var step: int = 0
var cop_id: int = 0
var patrol_id: int = 0
var civil_id: int = 0

var _lit: bool = true                    ## radiowóz ma włączone światła
var _slow: float = 0.0
var _rng := RandomNumberGenerator.new()

# Host
var _block: Array = []
var _alive: bool = false
var _t: float = 0.0
var _look: float = 0.0
var _wait: float = 0.0
var _phase_t: float = 0.0
var _path: Array[Vector2] = []
var _there: bool = false
var _late: float = 0.0
var _hit_t: float = -1.0
var _civil_at: Vector3
var _patrol_at: Vector3
var _half: Vector2 = Vector2(1.03, 1.95)   ## zatrzymane auto: połowa szerokości i długości
var _gawk: float = 0.0
var _cool: Dictionary = {}
var _robbed: int = 0                     ## kto ukradł radiowóz


func at(a: float, s: float, y: float = 0.0) -> Vector3:
	return frame * Vector3(a, y, -s)


func _spot(v: Vector2) -> Vector3:
	return at(v.x, v.y)


func _forward() -> Vector3:
	return -frame.basis.z


func _ready() -> void:
	_rng.seed = seed_
	if multiplayer.is_server():
		add_to_group("theft_watch")
		add_to_group("horn_watch")


## Radiowóz miga, a zatrzymanego auta nikt nie ukradnie, bo w środku siedzi kierowca.
func _process(dt: float) -> void:
	_slow -= dt
	if _slow > 0.0:
		return
	_slow = 0.25
	_dress()


func _dress() -> void:
	var traffic: TrafficManager = stops.traffic
	var patrol: Node3D = traffic.cars.get(patrol_id, traffic.stolen.get(patrol_id)) if patrol_id != 0 else null
	if patrol != null and is_instance_valid(patrol):
		var bar: Node = patrol.get_node_or_null("Swiatla")
		if _lit and bar == null:
			bar = Lightbar.new()
			bar.name = "Swiatla"
			patrol.add_child(bar)
		elif not _lit and bar != null:
			bar.queue_free()
	var civil: TrafficCar = traffic.cars.get(civil_id) if civil_id != 0 else null
	if civil != null:
		civil.occupied = civil.parked


@rpc("authority", "call_remote", "reliable")
func _rpc_cars(patrol: int, civil: int, cop: int, lit: bool) -> void:
	patrol_id = patrol
	civil_id = civil
	cop_id = cop
	_lit = lit
	_slow = 0.0


@rpc("authority", "call_remote", "reliable")
func _rpc_fx(what: String, p: Vector3) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = load(SOUNDS[what])
	s.unit_size = 5.0
	s.max_distance = 40.0
	s.volume_db = -3.0
	s.bus = &"Effects"
	s.position = p
	add_child(s)
	s.finished.connect(s.queue_free)
	s.play()
	if what == "glass":
		_shards(p)


func _shards(p: Vector3) -> void:
	var fx := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.05, 0.012, 0.035)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("d31f1f")
	m.roughness = 0.15
	b.material = m
	fx.mesh = b
	fx.amount = 16
	fx.lifetime = 1.1
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.direction = -_forward() + Vector3.UP * 0.5
	fx.spread = 40.0
	fx.initial_velocity_min = 0.8
	fx.initial_velocity_max = 2.3
	fx.angular_velocity_min = -500.0
	fx.angular_velocity_max = 500.0
	fx.position = p
	add_child(fx)
	fx.emitting = true
	get_tree().create_timer(2.0).timeout.connect(fx.queue_free)


func catch_up(peer: int) -> void:
	_rpc_cars.rpc_id(peer, patrol_id, civil_id, cop_id, _lit)


# --- Host: przyjazd i odjazd ---------------------------------------------------------------------------

func host_open() -> void:
	var half := Vector2(1.5, 5.6)
	_block = [at(1.72, -0.4), half.length(), Vector3.ZERO, TrafficManager.OBS_ITEM, self, half, _forward(), 999.0]
	stops.traffic.blocks.append(_block)
	_phase_t = 0.0


func host_close() -> void:
	stops.traffic.blocks.erase(_block)
	_leave()


func _sync() -> void:
	WorldGenerator.tell_crew(self, &"_rpc_cars", [patrol_id, civil_id, cop_id, _lit])


func _arrive() -> void:
	_alive = true
	phase = "wait"
	step = 0
	if scene == "":
		scene = stops.pick_scene()
	var traffic: TrafficManager = stops.traffic
	var cars: Array = StopLines.STOPS[scene]["cars"]
	var patrol: TrafficCar = traffic.spawn_work_car("policja", 0, _spot(PATROL) + Vector3.UP * 0.12, _forward().rotated(Vector3.UP, 0.07))
	var civil: TrafficCar = traffic.spawn_work_car(cars[_rng.randi_range(0, cars.size() - 1)], traffic._pick_paint(), _spot(CIVIL) + Vector3.UP * 0.03, _forward().rotated(Vector3.UP, -0.02))
	civil.occupied = true
	_half = Vector2(civil.half_w, civil.half_l)
	_patrol_at = patrol.global_position
	_civil_at = civil.global_position
	patrol_id = patrol.id
	civil_id = civil.id
	cop_id = IDS + n * 1000 + _rng.randi_range(0, 400)
	while Pedestrian.variant_for(cop_id) != ClientLines.GLINIARZ or stops.peds.peds.has(cop_id):
		cop_id += 1
	var f: Vector3 = _forward()
	var ped: Pedestrian = stops.peds.spawn_worker(cop_id, _spot(DOOR), atan2(-f.x, -f.z))
	ped.fenced = true
	_path = [DOOR]
	_there = true
	_sync()


func _leave() -> void:
	_alive = false
	if cop_id != 0 and _cop() != null and _cop().works:
		stops.peds.despawn(cop_id)
	for id: int in [patrol_id, civil_id]:
		var car: TrafficCar = stops.traffic.cars.get(id)
		if car != null and car.parked:
			stops.traffic.despawn(id)
	patrol_id = 0
	civil_id = 0
	cop_id = 0


func _cop() -> Pedestrian:
	return stops.peds.peds.get(cop_id)


# --- Host: przebieg --------------------------------------------------------------------------------------

func host_tick(dt: float) -> void:
	life -= dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.5
		var d: float = stops.traffic._nearest_player_dist(frame.origin)
		if Night.active and not _alive:
			life = 0.0
		elif not _alive and d < SEE and phase == "wait":
			_arrive()
		elif _alive and d > GONE:
			_leave()
			if phase != "wait":
				phase = "done"
	if not _alive:
		if phase == "done":
			life = 0.0
		return
	_t -= dt
	if _t <= 0.0:
		_t = THINK
		_think(THINK)


func _mind() -> PedSocial.Mind:
	return stops.peds.social.mind(_cop())


func _calm(ped: Pedestrian) -> bool:
	return ped != null and ped.is_standing() and _mind().mode == PedSocial.NONE


func _go(next: String, after: float = 0.0) -> void:
	phase = next
	_phase_t = after


func _think(dt: float) -> void:
	for k: String in _cool.keys():
		_cool[k] = float(_cool[k]) - dt
	_wait -= dt
	_phase_t -= dt
	var ped: Pedestrian = _cop()
	_watch_civil(ped)
	if phase == "done":
		_finish_up()
		return
	if ped == null:
		_cop_gone()
		return
	if Night.active or _flat(ped.global_position, frame.origin) > LEASH:
		_let_go(ped)
		return
	ped.fenced = _flat(ped.global_position, frame.origin) < 7.5
	if not _calm(ped):
		_mind().idle = ""
		if ped.is_down() or _mind().mode == PedSocial.CHASE or _mind().mode == PedSocial.FLEE:
			if civil_id != 0 and phase != "back":
				_go("lost", 0.9)
				_drive_civil()
		return
	ped.busy = true
	if _robbed != 0:          # radiowóz odjechał z kimś innym: skarży się i dalej patroluje pieszo
		if _robbed > 0 and _say("car", "angry", "angry"):
			_robbed = -1
			_wait = 5.0
		elif _robbed < 0 and _wait <= 0.0:
			_let_go(ped)
			patrol_id = 0
		return
	match phase:
		"wait":
			_path = [DOOR]
			_walk(ped, at(DOOR.x, 20.0))
			if _wait <= 0.0 and stops.traffic._nearest_player_dist(frame.origin) < START:
				step = 0
				_say("start", "normal", "belt")
				_wait = 1.6
				_path = [AROUND, _window()]
				_go("talk")
		"talk":
			_tick_talk(ped, dt)
		"pay":
			_walk(ped, _look_in())
			if _phase_t <= 0.0:
				_drive_civil()
				_go("bye", 1.8)
		"bye":
			_walk(ped, _look_in())
			if _phase_t <= 0.0:
				_mind().idle = ""
				_say("bye", "normal", "salute")
				_path = [AROUND, DOOR]
				_wait = 2.5
				_go("back")
		"lost":
			_walk(ped, _look_in())
			if _phase_t <= 0.0 and civil_id == 0:
				_mind().idle = ""
				_say("gone", "angry", "angry")
				_wait = 3.5
				_path = [DOOR]
				_go("back")
		"back":
			if _wait > 0.0:
				return
			_walk(ped, at(DOOR.x, 20.0))
			if not _cool.has("count") and _path.size() == 1 and _flat(ped.global_position, frame.origin) > 1.0:
				_cool["count"] = 99.0
				_say("count", "happy", "")
			if _there and _path.size() == 1 and _mind().wait <= 0.0:
				WorldGenerator.tell_crew(self, &"_rpc_fx", ["door", ped.global_position + Vector3.UP * 0.8])
				stops.peds.despawn(cop_id)
				cop_id = 0
				_go("done", 1.6)


func _tick_talk(ped: Pedestrian, dt: float) -> void:
	if stops.traffic._nearest_player_dist(frame.origin) > PAUSE:
		_mind().idle = ""
		_go("wait")
		return
	if _hit_t > 0.0:
		_hit_t -= dt
		if _hit_t <= 0.0:
			WorldGenerator.tell_crew(self, &"_rpc_fx", ["glass", at(CIVIL.x - _half.x * 0.72, CIVIL.y - _half.y, 0.85)])
	var say: Array = StopLines.STOPS[scene]["say"]
	var now: Array = say[mini(step, say.size() - 1)]
	var tail: bool = now[0] is String and now[0] == "@tail"
	var goal: Vector2 = _tail() if tail else _window()
	if _path[-1] != goal and _wait <= 0.0:
		_path = [AROUND, goal]
		_there = false
	_walk(ped, at(goal.x + 0.1, 8.0) if tail and _path.size() == 1 else _look_in())
	var here: bool = _there and _path.size() == 1
	_mind().idle = "lean" if here and not tail else ""
	if not here or _wait > 0.0 or _mind().wait > 0.0:
		return
	_watch_gawkers(ped)
	if _wait > 0.0:
		return
	if step >= say.size():
		_go("pay", 0.4)
		return
	step += 1
	var social: PedSocial = stops.peds.social
	var m: PedSocial.Mind = _mind()
	if tail:
		social._gesture(ped, "swat")
		m.gest_t = 0.8
		_hit_t = SWING
		_wait = 1.5
	elif now.size() == 1:        # słucha kierowcy
		_wait = float(now[0])
		m.idle = LISTEN[_rng.randi_range(0, LISTEN.size() - 1)]
		social._gesture(ped, m.idle)
	else:
		social._speak(ped, m, now[2], now[1], now[0])
		_wait = m.wait + 0.1
		if now[0] in ["plant", "take"]:
			_wait = maxf(_wait, 3.4)
			m.gest_t = maxf(m.gest_t, 3.2)


## Przy oknie kierowcy, tuż przy drzwiach.
func _window() -> Vector2:
	return Vector2(CIVIL.x - _half.x - 0.16, CIVIL.y + 0.25)


func _look_in() -> Vector3:
	return at(CIVIL.x + 3.0, CIVIL.y + 0.25)


func _tail() -> Vector2:
	return Vector2(CIVIL.x - _half.x * 0.72 - 0.12, CIVIL.y - _half.y - 0.52)


func _walk(ped: Pedestrian, look: Vector3) -> void:
	if _path.size() > 1 and _flat(ped.global_position, _spot(_path[0])) < 0.3:
		_path.pop_front()
		_there = false
	var goal: Vector3 = _spot(_path[0])
	if ped.state == Pedestrian.WAIT or ped.state == Pedestrian.CROSS:
		stops.peds.zebra_leave(ped)
	if ped.state != Pedestrian.WALK and not ped.is_seated():
		ped._set_state(Pedestrian.WALK)
	ped.has_goal = true
	ped.goal = goal
	var far: float = _flat(ped.global_position, goal)
	_late = 0.0 if _there else _late + THINK
	_there = far < (STAY if _there else ARRIVED) or _late > LATE and far < 3.0
	ped.goal_slack = STAY if _there else ARRIVED
	ped.speed_mult = 1.45
	ped.pause_t = 0.0
	ped.face_on = _path.size() == 1 and far < (0.8 if ped.face_on else 0.45)
	ped.face_target = look


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(key: String, tone: String, gest: String) -> bool:
	var ped: Pedestrian = _cop()
	if ped == null or float(_cool.get(key, 0.0)) > 0.0:
		return false
	var pool: Array = StopLines.TALK[key]
	stops.peds.social._speak(ped, _mind(), pool[_rng.randi_range(0, pool.size() - 1)], tone, gest)
	return true


## Ktoś z ekipy stoi tuż obok i się gapi: między kwestiami odgania.
func _watch_gawkers(ped: Pedestrian) -> void:
	var close: bool = false
	for id: int in Net.players:
		var pl := Net.players[id] as Player
		if pl != null and is_instance_valid(pl) and pl.vehicle == null and not pl.is_down() and _flat(pl.global_position, ped.global_position) < 2.6:
			close = true
	_gawk = _gawk + 1.0 if close else 0.0
	if _gawk >= 2.0 and step > 1 and _say("gawk", "angry", "point"):
		_cool["gawk"] = 40.0
		_wait = _mind().wait + 0.2


# --- Host: auta -------------------------------------------------------------------------------------------

## Kierowca odjeżdża: po łapówce, po stłuczce albo gdy gliniarz ma co innego na głowie.
func _drive_civil() -> void:
	if civil_id == 0:
		return
	stops.traffic.blocks.erase(_block)
	stops.traffic.set_off(civil_id)
	civil_id = 0
	_sync()


func _watch_civil(ped: Pedestrian) -> void:
	var traffic: TrafficManager = stops.traffic
	var civil: TrafficCar = traffic.cars.get(civil_id) if civil_id != 0 else null
	if civil_id != 0 and (civil == null or _flat(civil.global_position, _civil_at) > 0.9):
		_drive_civil()              # ktoś w niego wjechał: nie będzie czekał na dalszy ciąg
		if phase in ["wait", "talk", "pay"]:
			_go("lost", 1.0)
	var patrol: TrafficCar = traffic.cars.get(patrol_id) if patrol_id != 0 else null
	if patrol != null and phase != "done" and _flat(patrol.global_position, _patrol_at) > 0.35:
		_patrol_at = patrol.global_position
		if _calm(ped) and _say("rammed", "angry", "fist"):
			_cool["rammed"] = 20.0
			_wait = 3.0


func _finish_up() -> void:
	if patrol_id != 0 and _phase_t <= 0.0:
		_lit = false
		_dress()
		_sync()
		stops.traffic.blocks.erase(_block)
		if stops.traffic.cars.has(patrol_id):
			stops.traffic.set_off(patrol_id)
		patrol_id = 0
	if patrol_id == 0:
		life = 0.0


## Gliniarza już nie ma (wywieźli go, zniknął): kierowca odjeżdża, a radiowóz stoi, póki ktoś patrzy.
func _cop_gone() -> void:
	_drive_civil()
	stops.traffic.blocks.erase(_block)
	life = 0.0


func _let_go(ped: Pedestrian) -> void:
	_drive_civil()
	_mind().idle = ""
	ped.works = false
	ped.fenced = false
	ped.has_goal = false
	ped.face_on = false
	if _mind().mode == PedSocial.NONE:
		ped.busy = false
	cop_id = 0


## Klakson (grupa horn_watch).
func on_horn(van: Node3D) -> void:
	if _alive and phase == "talk" and _flat(van.global_position, frame.origin) < 16.0 and _calm(_cop()) and _mind().wait <= 0.5 and _say("honk", "angry", "fist"):
		_cool["honk"] = 15.0
		_wait = _mind().wait + 0.2


## Komuś omsknął się wytrych przy radiowozie.
func _caught(peer: int) -> void:
	var ped: Pedestrian = _cop()
	if ped != null and ped.is_standing() and _mind().mode != PedSocial.CHASE:
		stops.peds.social._arrest(ped, _mind(), peer, "car_theft")
		_say("pick", "angry", "baton")


## Ktoś odjeżdża radiowozem albo majstruje przy zamku (grupa theft_watch).
func on_car_theft(where: Vector3, peer: int) -> void:
	if not _alive or _robbed != 0 or patrol_id == 0 or _flat(where, frame.origin) > 25.0:
		return
	if not stops.traffic.stolen.has(patrol_id):
		if _flat(where, _patrol_at) < 1.0:
			_caught.call_deferred(peer)         # po zwykłej reakcji przechodniów (PedSocial)
		return
	_robbed = maxi(peer, 1)
	_drive_civil()
	_cool.erase("car")
	_wait = 0.4
