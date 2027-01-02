class_name ParkBench
extends PlayToy
## Ławka na ulicy, w parku i nad rzeką (CityDecor.put stawia ją razem z rzeczą z GardenProps). E = siadasz, kamera krąży za myszą, a nogi
## same się bujają. Dwa miejsca: dla ekipy i dla przechodniów (PedSit).
##
## Ławkę dalej można złapać, wybić autem albo zmielić: kto na niej siedzi, ten zlatuje (toss, u przechodnia PedSit.spill). Odstawiona
## prosto gdzie indziej działa tam tak samo - chodzi za swoim przedmiotem (follow).

const HIP: float = 0.47               ## [m] biodra siedzącego gracza nad jego "stopami"
const BUTT: float = 0.165             ## [m] tyle ma pod kością bioder - o tyle wyżej niż deska są biodra
## Wierzch siedziska, jego przedni brzeg, oparcie (z; -1 = bez) i miejsca w bok od środka [m].
const KINDS: Dictionary = {
	"lawka_a": {"top": 0.475, "edge": 0.235, "back": -0.19, "x": 0.42, "box": Vector3(1.74, 1.0, 0.70)},
	"lawka_b": {"top": 0.460, "edge": 0.245, "back": -1.0, "x": 0.46, "box": Vector3(1.94, 0.9, 0.60)},
	"lawka_c": {"top": 0.455, "edge": 0.240, "back": -0.18, "x": 0.33, "box": Vector3(1.36, 1.0, 0.60)},
}
const FRONT: float = 0.62             ## tyle przed ławką staje się przed siadaniem i po wstaniu [m od środka]
const UPRIGHT: float = 0.97
const TIPPED: float = 0.93
const LINES: Array[String] = ["Somebody took the bench! With you on it.", "Break's over. The bench has places to be.", "The bench got up faster than you.",
		"This seat has been removed."]

var kind: Dictionary = KINDS["lawka_a"]
var item: Grabbable                   ## ławka jako przedmiot (złapana albo wybita), null = stoi na swoim miejscu
var folk: Array[Pedestrian] = [null, null]   ## host: przechodnie, którzy tu siedzą albo już idą
var _home := Transform3D.IDENTITY
var _grip := Transform3D.IDENTITY     ## ławka względem przedmiotu
var _was := Vector3.INF
var _still: float = 0.0               ## [s] ile już stoi odstawiona
var _yaw: float:
	set(v): own_set(&"_yaw", v)
	get: return own_get(&"_yaw", 0.0)
var _pitch: float:
	set(v): own_set(&"_pitch", v)
	get: return own_get(&"_pitch", 0.0)
var _dist: float:
	set(v): own_set(&"_dist", v)
	get: return own_get(&"_dist", 0.0)


static func of(model: String) -> ParkBench:
	var b := ParkBench.new()
	b.kind = KINDS[model]
	return b


func _init() -> void:
	super(2)


func _ready() -> void:
	super()
	_home = transform
	set_physics_process(false)
	var box: Vector3 = kind["box"]
	MiniSeat.make(self, Vector3(0, box.y * 0.5, -0.02), box)
	props.benches[slot] = self


## W mieście są setki ławek - komuś, kto dochodzi, opowiadają o sobie tylko zajęte.
func _on_peer_ready(peer: int) -> void:
	if playing():
		super(peer)


# --- Miejsca ------------------------------------------------------------------------------------------------------

## Środek siedziska na miejscu `seat` (układ ławki).
func place(seat: int) -> Vector3:
	return Vector3(float(kind["x"]) * (-1.0 if seat == 0 else 1.0), float(kind["top"]), 0.0)


## Punkt na ziemi przed tym miejscem.
func front(seat: int) -> Vector3:
	return Vector3(place(seat).x, 0.0, FRONT)


## Biodra tak daleko od brzegu, żeby kolana wystawały przed siedzisko, ale plecy nie wchodziły w oparcie.
func hips_z(thigh: float, back: float) -> float:
	return maxf(float(kind["edge"]) + 0.07 - thigh, float(kind["back"]) + back)


## Przechodzień na tym miejscu (u każdego gracza - ze stanu, który przysyła host).
func ped_on(seat: int) -> Pedestrian:
	var m: PedestrianManager = PedestrianManager.instance
	if m == null:
		return null
	var at: Vector3 = to_global(place(seat))
	for ped: Pedestrian in m.peds.values():
		if ped.is_seated() and Vector2(ped.global_position.x - at.x, ped.global_position.z - at.z).length() < 0.32 and absf(ped.global_position.y - at.y) < 1.2:
			return ped
	return null


## Miejsce, na które patrzy moja postać: wolne albo -1. Na zajęte przez przechodnia patrzy się, żeby go zagadać, a nie usiąść obok.
func aim() -> int:
	var p: Player = Net.me(self)
	if p == null:
		return -1
	var from: Vector3 = to_local(p.camera.global_position)
	var dir: Vector3 = (global_transform.basis.inverse() * -p.camera.global_basis.z).normalized()
	var best: int = 0
	var off: float = INF
	for i in 2:
		var to: Vector3 = place(i) + Vector3.UP * 0.2 - from
		var d: float = (to - dir * to.dot(dir)).length()
		if d < off:
			off = d
			best = i
	if ped_on(best) != null:
		return -1
	if seats[best] != 0:
		best = 1 - best
		if seats[best] != 0 or ped_on(best) != null:
			return -1
	return best


func seat_text(_seat: int) -> String:
	return "Sit on the bench" if usable() and aim() >= 0 else ""


func join(_seat: int) -> void:
	var s: int = aim()
	if s >= 0 and usable():
		super(s)


func _server_join(peer: int, seat: int) -> void:
	if not usable() or seat < 0 or seat > 1 or ped_on(seat) != null:
		return
	super(peer, seat)


func server_joined(seat: int) -> void:
	var walker: Pedestrian = folk[seat]
	if walker != null and is_instance_valid(walker):
		walker.sit.beaten(seats[seat])               # właśnie tu szedł
	var next: Pedestrian = ped_on(1 - seat)
	if next != null:
		PedestrianManager.instance.social.on_neighbour(next, seats[seat])
	elif randf() < 0.35:
		super(seat)


func comment() -> String:
	return "lawka"


# --- Ławka jako przedmiot -----------------------------------------------------------------------------------------

## Stoi prosto i spokojnie - można siadać.
func usable() -> bool:
	if not props.is_knocked(slot):
		return true
	return is_instance_valid(item) and item.visible and _still > 0.3 and global_basis.y.y > UPRIGHT


## Zabrana spod tyłka: ktoś ją złapał, przewrócił albo wybił.
func gone() -> bool:
	if not props.is_knocked(slot):
		return false
	return not is_instance_valid(item) or item.holder_count > 0 or global_basis.y.y < TIPPED or _still <= 0.0


## GardenProps, u każdego: rzecz stała się przedmiotem (null = już go nie ma).
func uprooted(it: Grabbable) -> void:
	item = it
	_still = 0.0
	_was = Vector3.INF
	if it != null:
		_grip = it.global_transform.affine_inverse() * global_transform
		set_physics_process(true)
	for i in 2:
		if folk[i] != null and is_instance_valid(folk[i]):
			folk[i].sit.spill(props.taken_by.get(slot, 0))
		folk[i] = null


## GardenProps, u każdego: wróciła na swoje miejsce.
func settled() -> void:
	item = null
	set_physics_process(false)
	transform = _home


func _physics_process(delta: float) -> void:
	if not is_instance_valid(item):
		item = null
		set_physics_process(false)
		position.y = -50.0          # zmielona - nie ma na czym siadać
		return
	global_transform = (item.global_transform * _grip).orthonormalized()
	var v: float = _was.distance_to(global_position) / delta if _was.is_finite() else 9.0
	_was = global_position
	_still = _still + delta if v < 0.25 and item.holder_count == 0 else 0.0


# --- Siedzenie ----------------------------------------------------------------------------------------------------

func ride(seat: int) -> Transform3D:
	var at: Vector3 = place(seat)
	return Transform3D(Basis(Vector3.UP, PI), Vector3(at.x, at.y - HIP + BUTT, hips_z(0.195, 0.28)))


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	_send_t = 1e9                   # nogi bujają się u każdego same, nie ma czego wysyłać
	_solid(p, false)
	if p.is_local:
		_yaw = -0.65 if seat == 0 else 0.65
		_pitch = 0.24
		_dist = 2.7


func left(seat: int) -> void:
	var p: Player = Net.get_player(riders[seat].peer) if riders[seat].peer != 0 else null
	if p != null:
		_solid(p, true)
	super(seat)
	_late = 0.0


## Siedzący nie rozpycha przestawionej ławki swoją kapsułą.
func _solid(p: Player, on: bool) -> void:
	if is_instance_valid(item):
		if on:
			item.remove_collision_exception_with(p)
		else:
			item.add_collision_exception_with(p)


func fling(_v: Vector3) -> void:
	var out: Vector3 = global_basis.z * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.2 else Vector3.BACK
	super(out * randf_range(1.2, 1.9) + global_basis.x * randf_range(-0.6, 0.6) + Vector3.UP * randf_range(2.6, 3.2))
	say(LINES.pick_random())


## Wstaje się przed ławką; gdy tam ciasno - z boku albo za nią.
func _free_near(p: Player, at: Vector3, far: float) -> Vector3:
	var x: float = place(maxi(me, 0)).x
	for q: Vector3 in [Vector3(x, 0, FRONT), Vector3(x, 0, FRONT + 0.3), Vector3(-x, 0, FRONT + 0.1), Vector3(signf(x) * 1.45, 0, 0.1),
			Vector3(-signf(x) * 1.45, 0, 0.1), Vector3(x, 0, -0.85)]:
		var w: Vector3 = to_global(q) + Vector3.UP * 0.05
		if p._space_free(w):
			return w
	return super(p, at, far)


## Beztroskie bujanie: raz jedna, raz druga noga, raz mocniej, raz słabiej; dłonie na brzegu siedziska, głowa rozgląda się po okolicy.
func sit(m: WorkerMotion, t: float, seat: int) -> void:
	t += seat * 1.7
	var big: float = 0.75 + 0.25 * sin(t * 0.55)
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var a: float = 0.44 + big * 0.50 * sin(t * 3.9 + PI * i)               # łydka wokół kolana [rad], do tyłu tylko do deski
		var foot := Vector3(s * 0.015, 0.385 - 0.205 * cos(a), -0.205 - 0.205 * sin(a))
		m.foot(i, body(foot), rad_to_deg(a) * 0.75 - 6.0, -s * 4.0, 1.0)
		m.hand(i, body(Vector3(s * 0.27, HIP - BUTT + 0.05, 0.005)), 1.0, 0.0, 0.0)
		m.aim_hand(i, Vector3(s * 0.15, -0.55, -0.8), 1.0)
		m.curl(i, 0.25)
		m.elbow_out(i, 0.35)
	m.pelvis(Vector3(3.0, 0, 1.2 * sin(t * 1.95)))
	m.chest(Vector3(5.0 + 1.5 * sin(t * 0.9), 0, 2.2 * sin(t * 1.95 + 0.5)))
	m.head(Vector3(-4.0 + 3.0 * sin(t * 0.7), 24.0 * sin(t * 0.37) * smoothstep(1.5, 4.0, t), 5.0 * sin(t * 1.95)))


# --- Kamera -------------------------------------------------------------------------------------------------------

func mouse(relative: Vector2, sens: float) -> void:
	_yaw = wrapf(_yaw - relative.x * sens, -PI, PI)
	_pitch = clampf(_pitch + relative.y * sens, -0.12, 1.25)


func pad_key(button: String) -> String:
	return {Pad.UP: "wheel+", Pad.DOWN: "wheel-"}.get(button, super(button))


func key(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_dist = clampf(_dist * (0.88 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.13), 1.3, 5.5)
		return true
	return super(event) if me >= 0 and riders[me].fly else false


func view(seat: int) -> Transform3D:
	if riders[seat].fly:
		return chase(Vector3(signf(place(seat).x) * 1.6, 0.9, 2.6))
	return orbit(place(seat) + Vector3(0, 0.55, 0.05), _yaw, _pitch, _dist)


func view_fov(_seat: int) -> float:
	return 62.0


func hint() -> String:
	if me >= 0 and riders[me].fly:
		return "[SPACE]: land on your feet!"
	return "[MOUSE]: look around   [WHEEL]: closer / farther   [E]: get up"
