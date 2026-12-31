class_name NavWalker
extends RefCounted
## Chodzenie po siatce domu (HouseNav) pieszego "na zamówienie" (host): klient zlecenia (JobClient), ekipa
## konkurencji (RivalCrew). Prowadzi pieszego trasą, nie ścina rogów przez ściany, otwiera drzwi, a gdy utknie,
## liczy trasę od nowa i w końcu rezygnuje.

const CARROT: float = 0.9           ## punkt, do którego idzie: tyle [m] dalej po trasie (domyślnie)
const ARRIVE: float = 0.65
const DOOR_REACH: float = 1.35      ## otwiera drzwi z takiej odległości
const STUCK_TIME: float = 2.5
const TRIES: int = 3

var nav: HouseNav
var path := PackedVector3Array()
var moving: bool = false
var goal: Vector3                   ## koniec trasy
var speed: float = 1.0
var arrive: float = ARRIVE
var ahead: float = CARROT           ## mniej = dokładniej trzyma się trasy na zakrętach

var _plan: Callable                 ## (skąd) -> punkty trasy; pusta = nie da się dojść
var _ver: int = -1                  ## wersja siatki (HouseNav.version), z której jest trasa
var _best: float = INF
var _still: float = 0.0
var _fails: int = 0
var _side: float = 0.0              ## którą stroną obchodzi gracza (1 = prawą)
var _side_t: float = 0.0
var _opened: Array[Door] = []       ## drzwi, które sam otworzył (close_doors)


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Idź do punktu (false - nie da się tam dojść).
func go_to(ped: Pedestrian, p: Vector3, mult: float = 1.0) -> bool:
	return nav != null and follow(ped, _nav_path.bind(p), mult)


## Idź trasą z planu (liczonego od nowa, gdy siatka się zmieni albo pieszy utknie).
func follow(ped: Pedestrian, plan: Callable, mult: float = 1.0, near: float = ARRIVE) -> bool:
	var pts: PackedVector3Array = plan.call(ped.global_position)
	if pts.size() < 2:
		return false
	_plan = plan
	path = pts
	goal = pts[pts.size() - 1]
	_ver = nav.version if nav != null else 0
	moving = true
	_best = INF
	_still = 0.0
	speed = mult
	arrive = near
	return true


func _nav_path(from: Vector3, p: Vector3) -> PackedVector3Array:
	var to: Vector3 = nav.closest(p)
	var pts: PackedVector3Array = nav.path(nav.closest(from), to)
	if pts.size() < 2 or pts[pts.size() - 1].distance_to(to) > 0.6:
		return PackedVector3Array()
	return pts


func stop(ped: Pedestrian) -> void:
	moving = false
	path.clear()
	ped.goal = ped.global_position
	ped.goal_slack = 0.55


## Co klatkę. true = właśnie zrezygnował (utknął kilka razy z rzędu).
func steer(ped: Pedestrian, dt: float) -> bool:
	ped.has_goal = true
	if not ped.is_standing():
		_still = 0.0  # leży / wstaje - po wstaniu idzie dalej tą samą trasą
		return false
	if not moving:
		if flat(ped.goal, ped.global_position) > 0.5:
			ped.goal = ped.global_position
		ped.speed_mult = 1.0
		ped.face_on = true
		return false
	ped.face_on = false
	# Siatka przepieczona z nowymi obrysami mebli - trasa od nowa (stara mogła iść przez łóżko).
	if nav != null and nav.version != _ver:
		_ver = nav.version
		follow(ped, _plan, speed, arrive)
	var p: Vector3 = ped.global_position
	# Odcinki za nami - wyrzucamy (rzut na odcinek dalej niż jego koniec).
	while path.size() > 2:
		var a: Vector3 = path[0]
		var b: Vector3 = path[1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var t: float = ap.dot(ab) / maxf(ab.length_squared(), 0.0001)
		if t >= 1.0 or flat(p, b) < 0.4:
			path.remove_at(0)
		else:
			break
	# Marchewka: CARROT metrów dalej po trasie od rzutu naszej pozycji.
	var a0: Vector3 = path[0]
	var b0: Vector3 = path[1]
	var ab0 := Vector2(b0.x - a0.x, b0.z - a0.z)
	var t0: float = clampf(Vector2(p.x - a0.x, p.z - a0.z).dot(ab0) / maxf(ab0.length_squared(), 0.0001), 0.0, 1.0)
	var cur: Vector3 = a0.lerp(b0, t0)
	var left: float = ahead
	var carrot: Vector3 = path[path.size() - 1]
	var way: float = 0.0            # ile jeszcze do końca trasy
	var found: bool = false
	for i in range(1, path.size()):
		var seg: float = flat(cur, path[i])
		if not found and seg >= left:
			carrot = cur.lerp(path[i], left / maxf(seg, 0.0001))
			found = true
		left -= seg
		way += seg
		cur = path[i]
	# Nie celuje za róg przez ścianę (ścinał zakręty w drzwiach) - wtedy najpierw do narożnika trasy.
	if path.size() > 2 and wall_between(ped, p, carrot):
		carrot = path[1]
	_side_t = maxf(_side_t - dt, 0.0)
	var aside: Vector3 = _around_player(ped, carrot, way)
	if aside != Vector3.INF:
		ped.goal = aside
		ped.goal_slack = 0.0
		return _count_stuck(ped, way, dt)
	ped.goal = carrot
	# Punkt na trasie (nie jej koniec) - idzie do niego, choćby był tuż obok (zakręt).
	ped.goal_slack = 0.0 if carrot.distance_to(goal) > 0.05 else minf(0.55, arrive * 0.85)
	var remaining: float = flat(p, goal)
	ped.speed_mult = speed * (1.0 if remaining > 1.5 else 0.8)
	if remaining < arrive and absf(p.y - goal.y) < 1.4:
		stop(ped)
		_fails = 0
		return false
	return _count_stuck(ped, way, dt)


## Utknął (gracz w przejściu, mebel) - po chwili nowa trasa, po kilku razach rezygnuje.
func _count_stuck(ped: Pedestrian, way: float, dt: float) -> bool:
	if way < _best - 0.25:
		_best = way
		_still = 0.0
		return false
	_still += dt
	if _still <= STUCK_TIME:
		return false
	_fails += 1
	open_door_near(ped, 1.6)
	if _fails > TRIES or not follow(ped, _plan, speed, arrive):
		stop(ped)
		_fails = 0
		return true
	return false


## Gracz stoi na trasie, a cel jest dalej: obchodzi go tą stroną, po której jest miejsce (klient, domownik; wcześniej zatrzymywał
## się na nim albo ześlizgiwał w ścianę). INF - nikt nie stoi na drodze albo nie ma którędy obejść.
func _around_player(ped: Pedestrian, carrot: Vector3, way: float) -> Vector3:
	var p: Vector3 = ped.global_position
	var fwd := Vector3(carrot.x - p.x, 0.0, carrot.z - p.z)
	if not ped.persistent or fwd.length() < 0.05:
		return Vector3.INF
	fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl == null or not is_instance_valid(pl) or pl.collision.disabled or pl.is_down() or pl == ped.chasing or pl.velocity.length() > 0.8:
			continue
		var d: Vector3 = pl.global_position - p
		if absf(d.y) > 1.2:
			continue
		d.y = 0.0
		if d.length() > 1.4 or d.dot(fwd) < 0.15 or absf(d.dot(right)) > Pedestrian.PLAYER_KEEP or way < d.length() + 0.9:
			continue
		var tries: Array[float] = [_side, -_side]
		if _side_t <= 0.0 or _side == 0.0:
			var near: float = 1.0 if d.dot(right) < 0.0 else -1.0
			tries = [near, -near]
		for s: float in tries:
			var at: Vector3 = p + d + right * s * (Pedestrian.PLAYER_KEEP + 0.15)
			if wall_between(ped, p, at) or (nav != null and flat(nav.closest(at), at) > 0.2):
				continue
			if _side_t <= 0.0 or s != _side:
				_side_t = 1.5
			_side = s
			return at
	return Vector3.INF


## Liczy trasę od nowa (zszedł z niej, żeby kogoś przepuścić).
func again(ped: Pedestrian) -> void:
	if moving and not follow(ped, _plan, speed, arrive):
		stop(ped)


## Najbliższy kawałek trasy: punkty od pieszego do `dist` metrów dalej.
func coming(ped: Pedestrian, dist: float) -> PackedVector3Array:
	var out := PackedVector3Array([ped.global_position])
	if not moving:
		return out
	var cur: Vector3 = ped.global_position
	for i in range(1, path.size()):
		var seg: float = flat(cur, path[i])
		if seg >= dist:
			out.append(cur.lerp(path[i], dist / maxf(seg, 0.0001)))
			return out
		dist -= seg
		cur = path[i]
		out.append(cur)
	return out


## Ile metrów trasy zostało.
func left() -> float:
	var out: float = 0.0
	for i in range(1, path.size()):
		out += flat(path[i - 1], path[i])
	return out


## Trasa przed nim idzie po schodach (nachylenie najbliższego kawałka).
func on_stairs() -> bool:
	return moving and path.size() > 1 and absf(path[1].y - path[0].y) > 0.35 * maxf(flat(path[0], path[1]), 0.3)


## Ściana (albo zamknięte drzwi) między nami a punktem - na wysokości bioder, szerokość barków.
static func wall_between(ped: Pedestrian, a: Vector3, b: Vector3) -> bool:
	var space := ped.get_world_3d().direct_space_state
	var d: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	if d.length() < 0.05:
		return false
	var side: Vector3 = d.normalized().cross(Vector3.UP) * Pedestrian.RADIUS * 0.8
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var from: Vector3 = a + Vector3.UP * 0.6 + off
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(b.x, from.y, b.z) + off, 1)
		if not space.intersect_ray(q).is_empty():
			return true
	return false


## Drzwi na trasie (bliżej niż DOOR_REACH) - otwiera (host, jak gracz klawiszem E).
func open_doors(ped: Pedestrian) -> void:
	if nav == null or not moving:
		return
	for door: Door in nav.doors:
		if door.is_open or door.panel == null or door.locked_reason != "":
			continue
		var c: Vector3 = door.panel.global_position
		if absf(c.y - ped.global_position.y - 1.0) > 1.6 or flat(c, ped.global_position) > DOOR_REACH + 1.0:
			continue
		# Czy trasa (pierwsze ~3 m) przechodzi obok skrzydła.
		var near: bool = false
		var walked: float = 0.0
		var prev: Vector3 = ped.global_position
		for q: Vector3 in path:
			if _seg_dist(c, prev, q) < _half(door):
				near = walked + flat(prev, q) < DOOR_REACH + 1.5
				if near:
					break
			walked += flat(prev, q)
			prev = q
			if walked > 3.0:
				break
		if near and flat(c, ped.global_position) < DOOR_REACH:
			_open(door, ped)


## Tak blisko środka drzwi przechodzi trasa, która prowadzi przez nie, a nie obok [m].
static func _half(door: Door) -> float:
	return clampf(door.panel_size.z * 0.5, 0.55, 0.75)


func _open(door: Door, ped: Pedestrian) -> void:
	door._server_toggle(ped.global_position)
	if door.is_open and door.sound == null and not door in _opened:
		_opened.append(door)


## Zamyka za sobą drzwi, które sam otworzył. Nie przed nosem graczowi i nie wtedy, gdy trasa zaraz znów przez nie idzie.
const CLOSE_FROM: float = 1.6
const CLOSE_PLAYER: float = 3.5


func close_doors(ped: Pedestrian) -> void:
	for i in range(_opened.size() - 1, -1, -1):
		var door: Door = _opened[i]
		if not is_instance_valid(door) or not door.is_open:
			_opened.remove_at(i)
			continue
		var c: Vector3 = door.doorway()
		if door.is_moving() or (flat(c, ped.global_position) < CLOSE_FROM and absf(c.y - ped.global_position.y - 1.0) < 1.6):
			continue
		var busy: bool = false
		for pid: int in Net.players:
			var pl := Net.players[pid] as Player
			busy = busy or (pl != null and is_instance_valid(pl) and pl.global_position.distance_to(c) < CLOSE_PLAYER)
		var ahead_: PackedVector3Array = coming(ped, 3.0)
		for k in range(1, ahead_.size()):
			busy = busy or (_seg_dist(c, ahead_[k - 1], ahead_[k]) < _half(door) and absf(c.y - ahead_[k].y - 1.0) < 1.6)
		if not busy and door.can_close():
			door._server_toggle(ped.global_position)
			_opened.remove_at(i)


func open_door_near(ped: Pedestrian, r: float) -> void:
	if nav == null:
		return
	for door: Door in nav.doors:
		if not door.is_open and door.panel != null and door.locked_reason == "" \
				and flat(door.panel.global_position, ped.global_position) < r \
				and absf(door.panel.global_position.y - ped.global_position.y - 1.0) < 1.6:
			_open(door, ped)


static func _seg_dist(c: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ac := Vector2(c.x - a.x, c.z - a.z)
	var t: float = clampf(ac.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (ac - ab * t).length()
