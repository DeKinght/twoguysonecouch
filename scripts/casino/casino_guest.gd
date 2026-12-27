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
	add_child(_body)


func pick(value: int) -> void:
	var keep: Node = _body
	if keep != null:
		remove_child(keep)
	super(value)
	if keep != null:
		add_child(keep)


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


func _process(delta: float) -> void:
	if visible != shown:
		visible = shown
	if walking():
		_walk(delta)
		return
	if walks and _look != Vector3.ZERO:
		var to: Vector3 = _look - position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(delta * 4.0, 0.0, 1.0))
	if shown:
		super(delta)
	elif _anim != null:
		_anim.active = false


func _walk(delta: float) -> void:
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
	return Vector3.INF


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
