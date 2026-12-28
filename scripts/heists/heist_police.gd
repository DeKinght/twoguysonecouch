class_name HeistPolice
extends Node
## Policja na włamaniu ("World/Job/Cops"): po telefonie odlicza, podjeżdża radiowóz na sygnale, wysiada dwóch funkcjonariuszy
## i zbiera wszystkich, kogo widzi. Dotknięty gracz jest skuty (HeistSession.server_cuff), kumpel może go uwolnić.
## Po wezwaniu radiowozy w mieście patrzą też na busa z łupami (PoliceWatch).

const CALL_TIME: float = 60.0
const NEIGHBOUR_TIME: float = 100.0
const COPS: int = 2
const ID_BASE: int = 4_000_000
const SPEED: float = 4.4              ## [m/s]: szybciej niż marsz, wolniej niż sprint
const SIGHT: float = 17.0
const REACH: float = 1.15
const THINK: float = 0.2
const LANE_SIDE: float = 1.35          ## od osi jezdni w stronę domu
const BRAKE_TIME: float = 3.4         ## dojazd radiowozu [s]
const LINES: Dictionary = {
	"arrive": ["POLICE! Put down the couch and put your hands up!", "Police! Nobody move the wardrobe!"],
	"chase": ["Stop! In the name of the neighborhood!", "Stop or I'll write you up!", "Don't run, we've got a guy on the other side anyway!", "Stop! This is official police running!"],
	"cuff": ["I've got him! He's heavy, it must be the silverware.", "You have the right to remain in your slippers.", "In the car. The one with the lights."],
	"lost": ["Where'd he go?", "Check under the bed!", "Did you see him? Because I'm out of breath."],
}

const STOP_X: float = 6.5             ## tyle w bok od drzwi zatrzymuje się radiowóz [m]
const STOP_FAR: float = 34.0          ## najdalej tu, gdy ulica zastawiona

var session: HeistSession
var called: bool = false
var arrived: bool = false
var left: float = 0.0                 ## odliczanie do przyjazdu
var fined: int = 0:
	get:
		return watch.fined if watch != null else fined
var watch: PoliceWatch

var _ids: Array[int] = []
var _walks: Dictionary = {}
var _goal: Dictionary = {}            ## id -> {t, lost, at}
var _think: float = 0.0
var _say_cd: float = 0.0
var _car: Node3D
var _road_z: float = INF               ## środek bliższego pasa w układzie domu
var _car_t: float = -1.0
var _stop_x: float = STOP_X
var _taken: Array[Vector3] = []        ## gdzie już ktoś wysiadł
var _lights: Array[OmniLight3D] = []
var _siren: AudioStreamPlayer3D
var _bubbles: Dictionary = {}
var _hats: Dictionary = {}


## Host: ktoś zadzwonił.
func server_call(seconds: float = CALL_TIME) -> void:
	if not called:
		_share("_rpc_called", [seconds])


@rpc("authority", "call_local", "reliable")
func _rpc_called(seconds: float) -> void:
	called = true
	left = seconds
	get_tree().call_group("hud", "show_alert", "Police on the way! %d s left." % roundi(seconds), "CartoonRed")
	watch = PoliceWatch.new()
	watch.name = "Police"
	session.add_child(watch)


func _exit_tree() -> void:
	var m := PedestrianManager.instance
	if multiplayer.is_server() and m != null and is_instance_valid(m):
		for id: int in _ids:
			m.despawn(id)
	if _car != null and is_instance_valid(_car):
		_car.queue_free()


func _physics_process(delta: float) -> void:
	if not called:
		return
	if not arrived:
		left = maxf(0.0, left - delta)
		if left <= BRAKE_TIME and _car == null:
			_drive_in()
		if left <= 0.0 and multiplayer.is_server():
			_arrive()
		return
	if not multiplayer.is_server():
		return
	_say_cd -= delta
	for id: int in _ids:
		var pd: Pedestrian = _cop(id)
		if pd != null:
			(_walks[id] as NavWalker).nav = session.nav
			(_walks[id] as NavWalker).steer(pd, delta)
	_think -= delta
	if _think <= 0.0:
		_think = THINK
		for id: int in _ids:
			_think_cop(id)


func _cop(id: int) -> Pedestrian:
	var m := PedestrianManager.instance
	return m.peds.get(id) as Pedestrian if m != null else null


# --- Radiowóz (u wszystkich) ------------------------------------------------------------------------------

## Jezdnia przed domem (bliższy pas), x metrów w bok od drzwi.
func _street(x: float) -> Vector3:
	if is_inf(_road_z):
		_road_z = float(session.house.get_meta("street_z", -8.0)) - 6.0
		var world := session.get_parent() as WorldGenerator
		var traffic: TrafficManager = world.find_child("Traffic", false, false) as TrafficManager if world != null else null
		if traffic != null:
			var m: Vector2i = traffic.nearest_road(session.house.global_transform * Vector3(0, 0, _road_z))
			if m.x != -99999:
				_road_z = session.house.to_local(world._center(m)).z + LANE_SIDE
	return session.house.global_transform * Vector3(x, 0, _road_z)


func _drive_in() -> void:
	_car = StaticBody3D.new()
	(_car as StaticBody3D).collision_layer = 1
	_car.name = "Radiowoz"
	session.get_parent().add_child(_car)
	var body: Node3D = NpcCars.load_scene("policja").instantiate()
	_car.add_child(body)
	NpcCars.apply_paint(body, 3)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 1.3, 3.9)
	cs.shape = box
	cs.position.y = 0.8
	_car.add_child(cs)
	for side: float in [-1.0, 1.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(0.15, 0.3, 1.0) if side > 0.0 else Color(1.0, 0.1, 0.1)
		l.omni_range = 15.0
		l.light_energy = 0.0
		l.position = Vector3(side * 0.45, 1.9, 0)
		_car.add_child(l)
		_lights.append(l)
	_siren = GearFx.loop("res://assets/audio/items/kogut.wav", 2.0, 80.0)
	_car.add_child(_siren)
	_siren.play()
	_car_t = 0.0
	_stop_x = _find_stop()


## Radiowóz na jezdni, x metrów od drzwi (na wysokości nawierzchni).
func _car_at(x: float) -> Transform3D:
	var at: Vector3 = _street(x)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at + Vector3.DOWN * 8.0, 1)
	var skip: Array[RID] = [(_car as StaticBody3D).get_rid()]
	for node: Node in get_tree().get_nodes_in_group("vehicles"):      # jedzie po ulicy, a nie po dachu busa
		skip.append((node as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit: Dictionary = _car.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		at.y = hit["position"].y
	var way: Vector3 = _street(0.0) - _street(1.0)
	return Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), at)


## Gdzie stanie: naprzeciwko domu, a gdy stoi tam jakieś auto (najczęściej wasz bus) - za nim, zamiast je zepchnąć.
func _find_stop() -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.2, 5.0)
	q.shape = box
	q.collision_mask = 1
	q.exclude = [(_car as StaticBody3D).get_rid()]
	var stop: float = STOP_FAR
	var x: float = STOP_FAR
	while x > STOP_X:
		x = maxf(x - 1.0, STOP_X)
		q.transform = _car_at(x).translated(Vector3.UP * 1.1)
		for hit: Dictionary in _car.get_world_3d().direct_space_state.intersect_shape(q, 8):
			var other := hit["collider"] as RigidBody3D
			if other != null and other.linear_velocity.length() < 1.0:
				return stop
		stop = x
	return stop


func _process(delta: float) -> void:
	for id: int in _ids:
		_dress(id)
	if _car == null or not is_instance_valid(_car):
		return
	_car_t += delta
	var k: float = clampf(_car_t / BRAKE_TIME, 0.0, 1.0)
	if k < 1.0 or _car_t < BRAKE_TIME + 0.2:
		_car.global_transform = _car_at(lerpf(44.0, _stop_x, 1.0 - pow(1.0 - k, 2.0)))
	var blink: float = fmod(_car_t * 3.2, 1.0)
	_lights[0].light_energy = 5.0 if blink < 0.5 else 0.0
	_lights[1].light_energy = 5.0 if blink >= 0.5 else 0.0
	if _car_t > 14.0 and _siren.playing:
		_siren.stop()


# --- Host: funkcjonariusze -----------------------------------------------------------------------------------

func _arrive() -> void:
	for o: HomeOwner in session.owners:
		o.called = true
	for door_name: String in session.target["doors"]:
		var door := session.house.find_child(door_name, true, false) as Door
		if door != null and door.lock != null and door.lock.locked:
			door.lock.server_open("policja")
	var ids: Array[int] = []
	for i in COPS:
		var id: int = ID_BASE + i * 1000
		while Pedestrian.variant_for(id) != 1 or (i > 0 and id == ids[0]):
			id += 1
		ids.append(id)
		var at: Vector3 = _step_out(i)
		var pd: Pedestrian = PedestrianManager.instance.spawn_special(id, at, 0.0)
		pd.speed_base = Pedestrian.WALK_SPEED
		var w := NavWalker.new()
		w.nav = session.nav
		w.stop(pd)
		_walks[id] = w
		_goal[id] = {"t": 0.0, "lost": 0.0, "at": session.house.global_position}
	_share("_rpc_arrived", [ids])
	session.note("police")
	_say(ids[0], "arrive")


## Gdzie wysiada i-ty policjant: na wolnym miejscu przy radiowozie od strony domu, a nie w środku stojącego obok busa.
func _step_out(i: int) -> Vector3:
	var home: Vector3 = (_street(0.0) - session.house.global_position) * Vector3(-1, 0, -1)
	home = home.normalized()
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.4
	q.shape = body
	q.collision_mask = 1
	var x: float = _stop_x if _car != null else STOP_X
	for away: float in [1.7, 3.2, 4.7]:
		for dx: float in [-0.8, 0.8, -2.4, 2.4, -4.0, 4.0]:
			var at: Vector3 = session.nav.closest(_street(x + dx) + home * away + Vector3.UP * 0.3)
			q.transform.origin = at + Vector3.UP * 1.0
			if _taken.any(func(p: Vector3) -> bool: return p.distance_to(at) < 0.9) or not session.house.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				continue
			_taken.append(at)
			return at
	return session.nav.closest(_street(4.0 + i * 1.6) + Vector3.UP * 0.3)


@rpc("authority", "call_local", "reliable")
func _rpc_arrived(ids: Array) -> void:
	arrived = true
	_ids.assign(ids)
	get_tree().call_group("hud", "show_alert", "POLICE! Get to the van or over the fence. On foot they won't chase you past the lot.", "CartoonRed")


func _say(id: int, key: String) -> void:
	if _say_cd > 0.0 and key != "cuff":
		return
	_say_cd = 4.0
	_share("_rpc_say", [id, String(LINES[key][randi() % (LINES[key] as Array).size()])])


@rpc("authority", "call_local", "reliable")
func _rpc_say(id: int, text: String) -> void:
	if not _bubbles.has(id):
		var layer := CanvasLayer.new()
		layer.layer = 3
		add_child(layer)
		var b := ClientBubble.new()
		b.who = "Officer"
		b.tint = Color(0.6, 0.8, 1.0)
		b.show_face = false
		layer.add_child(b)
		_bubbles[id] = b
	(_bubbles[id] as ClientBubble).ped = _cop(id)
	(_bubbles[id] as ClientBubble).say(text, "angry")


func _think_cop(id: int) -> void:
	var pd: Pedestrian = _cop(id)
	if pd == null or not pd.is_standing():
		return
	var w: NavWalker = _walks[id]
	var g: Dictionary = _goal[id]
	w.open_doors(pd)
	g["t"] = float(g["t"]) - THINK
	var pl: Player = _nearest(pd, id)
	if pl != null:
		g["lost"] = 0.0
		g["at"] = pl.global_position
		_say(id, "chase")
		if pl.global_position.distance_to(pd.global_position) < REACH:
			session.server_cuff(pl.get_multiplayer_authority())
			_say(id, "cuff")
			w.stop(pd)
			g["t"] = 1.5
			return
	else:
		g["lost"] = float(g["lost"]) + THINK
	if float(g["t"]) > 0.0:
		return
	if pl != null:
		g["t"] = 0.35
		w.go_to(pd, g["at"], SPEED / maxf(pd.speed_base, 0.2))
	elif not w.moving:
		g["t"] = 1.2
		if float(g["lost"]) > 4.0:
			_say(id, "lost")
			g["at"] = session.nav.random_point(randf() < 0.75)
		w.go_to(pd, g["at"], SPEED * 0.62 / maxf(pd.speed_base, 0.2))


func _nearest(pd: Pedestrian, id: int) -> Player:
	var best: Player = null
	var bd: float = SIGHT
	for peer: int in Net.players:
		var pl := Net.get_player(peer)
		if pl == null or pl.vehicle != null or session.cuffed.has(peer) or pl.gear.couch != null or not session.nav.in_area(pl.global_position, 0.3):
			continue
		var d: float = pl.global_position.distance_to(pd.global_position)
		# Każdy policjant ma "swojego" złodzieja: ten, którego goni kolega, jest trochę dalej.
		if id != _ids[0] and Net.players.size() > 1 and d > 3.0 and (_goal[_ids[0]]["at"] as Vector3).distance_to(pl.global_position) < 1.0:
			d += 6.0
		if d >= bd:
			continue
		var q := PhysicsRayQueryParameters3D.create(pd.global_position + Vector3.UP * 1.3, pl.global_position + Vector3.UP * pl.net_height * 0.7, 1)
		if d < 2.5 or pd.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			bd = d
			best = pl
	return best


func _dress(id: int) -> void:
	var pd: Pedestrian = _cop(id)
	if pd == null or _hats.has(id) and is_instance_valid(_hats[id]):
		return
	_hats[id] = HomeOwner.wear_hat(pd, "czapka_policji")


func _share(method: String, args: Array) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		callv(method, args)
	else:
		callv("rpc", [method] + args)
