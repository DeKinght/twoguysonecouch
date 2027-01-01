class_name CasinoGuest
extends HouseGuest
## Gość albo obsługa kasyna. Kibicuje: gdy przy grze obok ktoś dużo wygra, klaszcze, a gdy przepadnie duża stawka, łapie się za głowę.
## Goście z `walks` krążą po całym kasynie: CasinoDecor wybiera im cel, a oni idą po siatce, omijają się i przepuszczają graczy.
## Przód = -Z, stopy (albo siedzisko) w zerze.

const NEAR: float = 6.5                 ## z tak daleka widzi, co się dzieje przy grze [m]
const PACE: float = 0.92                ## krok na spacerze [m/s]
const AHEAD: float = 1.25               ## z tak daleka widzi, że ktoś stoi na drodze [m]
const CLEAR: float = 0.66               ## tak daleko z boku go mija
const PATIENCE: float = 2.2             ## tyle czeka, aż ktoś się odsunie; potem przeciska się bokiem [s]
const TURN: float = 7.0

var shown: bool = true                  ## czy jego piętro widać (CasinoDecor)
var walks: bool = false
var spot: int = -1                      ## miejsce, przy którym stoi albo do którego idzie
var rest: float = 0.0                   ## host: ile jeszcze postoi [s]

var rounds: int = 0                     ## host: ile jeszcze razy zagra w tym miejscu
var patience: float = 0.0               ## host: ile jeszcze poczeka, aż da się obstawić [s]
var chat: ClientBubble
var chat_rest: float = 0.0              ## host: do kiedy milczy [s]

var _stop: float = 0.0                  ## przystanął pogadać [s]
var _face: Node3D                       ## na kogo wtedy patrzy
var _home: float = 0.0
var _things: Array[Grabbable] = []
var _things_t: float = 0.0
var _path: PackedVector3Array = []
var _step_no: int = 0
var _look: Vector3 = Vector3.ZERO
var _wait: float = 0.0
var _squeeze: float = 0.0
var _speed: float = 0.0
var _base: Vector3                      ## miejsce na trasie; on sam idzie obok, gdy kogoś mija
var _side: float = 0.0
var _body: AnimatableBody3D
var _shape: CollisionShape3D


static func make(parent: Node3D, id: String, at: Vector3, yaw: float, kind: int, p_clips: Array, p_sit: bool = false, p_hold: float = 5.0) -> CasinoGuest:
	var g := CasinoGuest.new()
	g.name = id
	g.kinds = PackedInt32Array([kind])
	g.clips = PackedStringArray(p_clips)
	g.hold = p_hold
	g.pace = randf_range(0.85, 1.05)
	g.sit = p_sit
	g.key = hash(id) % 1000
	g.position = at
	g.rotation_degrees.y = yaw
	parent.add_child(g)
	g._solid()
	return g


## W kasynie są obie babcie, każda na swoim miejscu (CasinoDecor).
func _cast(v: int) -> int:
	return v


## Prosta bryła, żeby nie dało się przez niego przejść.
func _solid() -> void:
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.3
	_shape.shape = cap
	_shape.position.y = 0.65 if not sit else 0.35
	_body.add_child(_shape)
	var talk := GuestTalk.new()
	talk.guest = self
	talk.collision_layer = Door.INTERACT_LAYER
	talk.collision_mask = 0
	var zone := CollisionShape3D.new()
	var big := CapsuleShape3D.new()
	big.radius = 0.34
	big.height = 1.5 if not sit else 1.1
	zone.shape = big
	zone.position.y = 0.75 if not sit else 0.45
	talk.add_child(zone)
	_body.add_child(talk)
	add_child(_body)
	_home = rotation.y


func pick(value: int) -> void:
	var keep: Node = _body
	if keep != null:
		remove_child(keep)
	super(value)
	if keep != null:
		add_child(keep)


func head_up() -> float:
	return 1.45 if not sit else 0.98


## Przystaje na chwilę i odwraca się do rozmówcy.
func listen_to(who: Node3D, sec: float) -> void:
	_face = who
	_stop = sec


func walking() -> bool:
	return _step_no < _path.size()


## Idź tą trasą (układ kasyna), a na końcu popatrz na `look`.
func go(path: PackedVector3Array, look: Vector3) -> void:
	_path = path
	_step_no = 1
	_look = look
	_wait = 0.0
	_side = 0.0
	_base = position
	_act = ""
	if face != null:
		face.act = ""


func _process(delta: float) -> void:
	var seen: bool = shown and not CasinoGlow.blocks(self)
	if visible != seen:
		visible = seen
	if _stop > 0.0:
		_stop -= delta
		if is_instance_valid(_face) and (not sit or _anim == null):
			var d: Vector3 = _face.global_position - global_position
			rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z) - (get_parent() as Node3D).global_rotation.y, clampf(delta * 6.0, 0.0, 1.0))
		if walking():
			if _anim != null and _anim.current_animation != "Talk_with_Hands_Open":
				_anim.speed_scale = 1.0
				_anim.play("Talk_with_Hands_Open", 0.25)
			return
	elif walking():
		_walk(delta)
		return
	elif not walks and not sit:
		rotation.y = lerp_angle(rotation.y, _home, clampf(delta * 3.0, 0.0, 1.0))
	if walks and _stop <= 0.0 and _look != Vector3.ZERO:
		var to: Vector3 = _look - position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(delta * 4.0, 0.0, 1.0))
	if shown:
		super(delta)
	elif _anim != null:
		_anim.active = false


func _walk(delta: float) -> void:
	_look_around(delta)
	var left: float = _pace() * delta
	var gap: Vector3 = _path[_step_no] - _base
	var dir := Vector3(gap.x, 0, gap.z).normalized()
	var right: Vector3 = dir.cross(Vector3.UP)
	var who: Vector3 = _ahead_of(dir)            # ktoś na drodze: obejść z tej strony, z której jest miejsce
	var free: bool = true
	var aside: float = 0.0
	if who != Vector3.INF:
		var lean: float = (who - _base).dot(right)
		for way: float in ([-1.0, 1.0] if lean >= 0.0 else [1.0, -1.0]):
			var off: float = lean + way * CLEAR
			if absf(off) < 1.1 and _fits(_base + right * off) and _fits(_base + dir * 0.6 + right * off):
				aside = off
				break
		free = aside != 0.0 or _squeeze > 0.0
	_side = move_toward(_side, aside, delta * 1.3)
	if free and who != Vector3.INF and _squeeze <= 0.0 and absf(_side - aside) > 0.25:
		free = (who - _base).dot(dir) > 0.95       # najpierw krok w bok, potem do przodu
	_squeeze = maxf(_squeeze - delta, 0.0)
	_shape.disabled = _squeeze > 0.0
	_speed = move_toward(_speed, 1.0 if free else 0.0, delta * 4.0)
	if free:
		_wait = maxf(_wait - delta * 0.5, 0.0)
	else:
		_wait += delta
		if _wait > PATIENCE:
			_wait = 0.0
			_squeeze = 1.6
	left *= _speed
	var before: Vector3 = position
	while left > 0.0 and walking():
		gap = _path[_step_no] - _base
		if gap.length() <= left:
			_base = _path[_step_no]
			left -= gap.length()
			_step_no += 1
		else:
			_base += gap.normalized() * left
			left = 0.0
	if not walking():
		_side = 0.0
	position = position.move_toward(_base + right * _side, _pace() * 2.2 * delta)
	var step := Vector3(position.x - before.x, 0, position.z - before.z)
	if step.length() > 0.002:
		rotation.y = lerp_angle(rotation.y, atan2(-step.x, -step.z), clampf(delta * TURN, 0.0, 1.0))
	if not walking():
		_shape.disabled = false
		_squeeze = 0.0
		_left = 0.0
		return
	if _anim == null:
		return
	_anim.active = shown
	if not shown:
		return
	var info: Dictionary = Pedestrian.VARIANTS[kinds[0]]
	var clip: String = info["walk"] if _speed > 0.15 else "Idle_3"
	if _anim.current_animation != clip:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_anim.play(clip, 0.25)
	_anim.speed_scale = clampf(_pace() * _speed / float(info["walk_speed"]), 0.7, 2.4) if _speed > 0.15 else 1.0


func _pace() -> float:
	return PACE * float(Pedestrian.VARIANTS[kinds[0]].get("pace", 1.0))


func _next() -> void:
	_anim.speed_scale = 1.0
	super()


## Kto stoi tuż przed nim (układ kasyna): gracz albo inny gość; z dwóch idących na siebie ustępuje ten o wyższym numerze. INF = nikt.
func _ahead_of(dir: Vector3) -> Vector3:
	for id: int in Net.players:
		var p := Net.players[id] as Node3D
		if p != null:
			var at: Vector3 = (get_parent() as Node3D).to_local(p.global_position)
			if _ahead(at, dir):
				return at
	for g: CasinoGuest in (get_parent() as CasinoDecor).guests:
		if g != self and _ahead(g.position, dir) and (not g.walking() or g.get_index() < get_index()):
			return g.position
	for it: Grabbable in _things:                # mebel zostawiony na środku
		if is_instance_valid(it) and it.visible and it.size.y > 0.3:
			var at: Vector3 = (get_parent() as Node3D).to_local(it.global_position) - Vector3.UP * it.size.y * 0.5
			if _ahead(at, dir):
				return at
	return Vector3.INF


## Meble w pobliżu; sprawdzane parę razy na sekundę, bo w mieście bywa ich dużo.
func _look_around(delta: float) -> void:
	_things_t -= delta
	if _things_t > 0.0:
		return
	_things_t = randf_range(0.3, 0.5)
	_things.clear()
	for n: Node in get_tree().get_nodes_in_group("grabbables"):
		if (n as Node3D).global_position.distance_squared_to(global_position) < 9.0:
			_things.append(n as Grabbable)


func _ahead(at: Vector3, dir: Vector3) -> bool:
	var d: Vector3 = at - _base
	if absf(d.y) > 1.2:
		return false
	d.y = 0.0
	var along: float = d.dot(dir)
	return along > -0.35 and along < AHEAD and absf(d.dot(dir.cross(Vector3.UP))) < CLEAR


func _fits(at: Vector3) -> bool:
	var q: Vector3 = (get_parent() as CasinoDecor).on_mesh(at)
	return Vector2(q.x - at.x, q.z - at.z).length() < 0.12 and absf(q.y - at.y) < 0.4


## Coś się stało przy grze w miejscu `at`; `size` = kwota w limitach wejścia (minus = strata).
func watch(at: Vector3, size: float) -> void:
	var d: Vector3 = at - global_position
	if walking() or absf(d.y) > 2.0 or Vector2(d.x, d.z).length() > NEAR * (1.0 if absf(size) < 2.0 else 3.0):
		return
	if size > 0.0:
		cue("clap" if randf() < 0.65 else "laugh")
	elif randf() < 0.5:
		cue("gasp" if randf() < 0.6 else "cry")
