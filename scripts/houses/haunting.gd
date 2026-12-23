class_name Haunting
extends Node3D
## Hieronim, duch ze starego dworu. Zatrzaskuje drzwi (najchętniej tuż przed nosem niosącego), a meble
## odstawione bez opieki łapie i niesie z powrotem na miejsce - przez ściany. Złapany mebel puszcza od razu.
##
## Decyzje i ruch liczy host, reszta dostaje pozycję i odzywki przez RPC.

enum Mode { HIDDEN, SLAM, FETCH, CARRY }

const MODEL: PackedScene = preload("res://assets/models/meble/duch.glb")
const WAIL: AudioStream = preload("res://assets/audio/items/duch.wav")
const GIGGLE: AudioStream = preload("res://assets/audio/items/duch_chichot.wav")

const SLAM_EVERY := Vector2(8.0, 15.0)    ## co ile sekund trzaska drzwiami
const FETCH_EVERY := Vector2(16.0, 26.0)  ## co ile sekund rozgląda się za meblem
const FETCH_AFTER := 9.0      ## tyle mebel musi postać bez opieki
const GUARD_RADIUS := 3.5     ## gracz bliżej niż tyle pilnuje mebla
const HOME_RADIUS := 1.5      ## bliżej swojego miejsca mebel jest "na miejscu"
const MAX_TRIPS := 2          ## jeden mebel odnosi najwyżej tyle razy
const FLY_SPEED := 3.4
const CARRY_SPEED := 2.0
const TRANSPARENCY := 0.32
const SEND_EVERY := 1.0 / 15.0

const LINES := {
	"slam": ["Przeciąg!", "Zamykamy, bo wieje", "Hihihi", "To nie ja"],
	"fetch": ["O, zguba!", "Kto to tu zostawił?", "Mebelku, wracamy"],
	"home": ["Tu było. Tu ma być.", "I tak ma zostać", "Porządek musi być"],
	"caught": ["Ej! Moje!", "Buuu... no dobra", "Jeszcze wrócę!"],
	"guard": ["Tylko patrzę...", "Nic, nic, przelatywałem"],
}

## Obrys dworu z gankiem (układ sceny). Mebli wyniesionych poza niego duch nie rusza.
@export var room: AABB = AABB(Vector3(-9, 0, -4.5), Vector3(18, 6.5, 9))

var mode: Mode = Mode.HIDDEN
var trips: int = 0            ## ile razy coś odniósł na miejsce (testy)
var slams: int = 0

var _model: Node3D
var _meshes: Array[MeshInstance3D] = []
var _label: Label3D
var _light: OmniLight3D
var _voice: AudioStreamPlayer3D
var _fade: float = 0.0
var _time: float = 0.0
var _said: float = 0.0
var _net_at: Vector3
var _net_yaw: float = 0.0

var _doors: Array[Door] = []
var _homes: Dictionary = {}   ## Grabbable -> Transform3D (tam stał na początku)
var _left: Dictionary = {}    ## Grabbable -> od ilu sekund stoi bez opieki
var _count: Dictionary = {}   ## Grabbable -> ile razy już wracał
var _slam_in: float = 12.0
var _fetch_in: float = 14.0
var _look_in: float = 0.0
var _leave_in: float = 0.0
var _send_in: float = 0.0
var _item: Grabbable
var _grip: Vector3            ## duch względem niesionego mebla


func _ready() -> void:
	_model = MODEL.instantiate()
	add_child(_model)
	for node in _model.find_children("*", "CollisionObject3D", true, false):
		node.queue_free()
	for node: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_meshes.append(node)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.0036
	_label.font_size = 64
	_label.outline_size = 18
	_label.position.y = 1.75
	_model.add_child(_label)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.62, 0.95, 0.85)
	_light.omni_range = 3.5
	_light.position = Vector3(0, 1.1, 0.5)
	_model.add_child(_light)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 5.0
	_voice.max_distance = 30.0
	_voice.position.y = 1.2
	_model.add_child(_voice)
	_model.visible = false
	for node in get_parent().get_children():
		if node is Door:
			_doors.append(node)


func _process(delta: float) -> void:
	_time += delta
	_fade = move_toward(_fade, 0.0 if mode == Mode.HIDDEN else 1.0, delta * 2.2)
	_model.visible = _fade > 0.0
	if not _model.visible:
		return
	var k: float = 1.0 - exp(-14.0 * delta)
	_model.global_position = _model.global_position.lerp(_net_at + Vector3.UP * (0.10 + 0.05 * sin(_time * 2.6)), k)
	_model.rotation = Vector3(0.0, lerp_angle(_model.rotation.y, _net_yaw, k), 0.06 * sin(_time * 1.9))
	for mesh in _meshes:
		mesh.transparency = 1.0 - _fade * (1.0 - TRANSPARENCY)
	_light.light_energy = _fade * (0.9 + 0.2 * sin(_time * 7.0))
	_said = maxf(_said - delta, 0.0)
	_label.modulate.a = _fade * clampf(_said * 2.0, 0.0, 1.0)
	_label.outline_modulate.a = _label.modulate.a


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.5
		_look_around(0.5)
	match mode:
		Mode.HIDDEN:
			_slam_in -= delta
			_fetch_in -= delta
			if _fetch_in <= 0.0:
				_fetch_in = randf_range(FETCH_EVERY.x, FETCH_EVERY.y) if _begin_fetch() else 2.0
			elif _slam_in <= 0.0:
				_slam_in = randf_range(SLAM_EVERY.x, SLAM_EVERY.y) if _begin_slam() else 1.0
		Mode.SLAM:
			_leave_in -= delta
			if _leave_in <= 0.0:
				_set_mode(Mode.HIDDEN)
		Mode.FETCH:
			_fetch(delta)
		Mode.CARRY:
			_carry(delta)
	if mode != Mode.HIDDEN:
		_send_in -= delta
		if _send_in <= 0.0:
			_send_in = SEND_EVERY
			if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
				_rpc_move.rpc(_net_at, _net_yaw)


# --- host: na co ma ochotę ------------------------------------------------------

func _inside(at: Vector3) -> bool:
	return room.has_point(get_parent_node_3d().global_transform.affine_inverse() * at)


func _players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("players"):
		if node is Node3D:
			out.append(node)
	return out


func _guarded(at: Vector3, radius: float) -> bool:
	return _players().any(func(p: Node3D) -> bool: return p.global_position.distance_to(at) < radius)


## Zapamiętuje, gdzie co stało, i liczy, jak długo ruszone meble stoją bez opieki.
func _look_around(step: float) -> void:
	for node in get_tree().get_nodes_in_group("grabbables"):
		var item := node as Grabbable
		if item == null or item.is_queued_for_deletion():
			continue
		if not item.touched:
			if _inside(item.global_position):
				_homes[item] = item.global_transform.orthonormalized()
			continue
		if not _homes.has(item):
			continue
		if _may_fetch(item):
			_left[item] = float(_left.get(item, 0.0)) + step
		else:
			_left[item] = 0.0


func _may_fetch(item: Grabbable) -> bool:
	return item.holder_count == 0 and item.carrier == null and not item.is_in_cargo() and item.has_value() \
		and int(_count.get(item, 0)) < MAX_TRIPS and _inside(item.global_position) \
		and item.global_position.distance_to((_homes[item] as Transform3D).origin) > HOME_RADIUS \
		and not _guarded(item.global_position, GUARD_RADIUS)


func _begin_fetch() -> bool:
	var best: Grabbable = null
	for key: Variant in _left.keys():
		if not is_instance_valid(key):
			_left.erase(key)
			_homes.erase(key)
			continue
		var item := key as Grabbable
		if float(_left[item]) >= FETCH_AFTER and _may_fetch(item) and (best == null or _left[item] > _left[best]):
			best = item
	if best == null:
		return false
	_item = best
	var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_net_at = _floor_of(best) + side * 3.0
	_net_yaw = atan2(-side.x, -side.z)
	_set_mode(Mode.FETCH, "fetch")
	return true


## Najchętniej drzwi, do których ktoś właśnie idzie z meblem; inaczej dowolne otwarte.
func _begin_slam() -> bool:
	var best: Door = null
	var score: float = 0.0
	for door in _doors:
		if not is_instance_valid(door) or not door.is_open or door.is_moving():
			continue
		var s: float = randf()
		for p in _players():
			var far: float = p.global_position.distance_to(door.global_position)
			if far > 1.6 and far < 6.0:
				s += 1.0
		for node in get_tree().get_nodes_in_group("grabbables"):
			var item := node as Grabbable
			if item != null and item.holder_count > 0 and item.global_position.distance_to(door.global_position) < 5.0:
				s += 2.0
		if s > score:
			score = s
			best = door
	if best == null:
		return false
	slams += 1
	var middle: Vector3 = best.global_transform * Vector3(0.0, 0.0, best.panel_size.z * 0.5)
	_net_at = Vector3(middle.x, best.global_position.y, middle.z) + Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8))
	_net_yaw = randf() * TAU
	_leave_in = 1.6
	_set_mode(Mode.SLAM, "slam")
	best.interact()
	return true


# --- host: niesienie ------------------------------------------------------------

func _floor_of(item: Grabbable) -> Vector3:
	return item.global_position - Vector3.UP * minf(item.size.y * 0.5, 1.0)


func _fetch(delta: float) -> void:
	if not is_instance_valid(_item) or _item.is_queued_for_deletion() or _item.holder_count > 0 or _item.carrier != null:
		_set_mode(Mode.HIDDEN)
		return
	if _guarded(_item.global_position, GUARD_RADIUS * 0.6):
		_say("guard")
		_left[_item] = 0.0
		_set_mode(Mode.HIDDEN)
		return
	var side: Vector3 = _net_at - _item.global_position
	side.y = 0.0
	var reach: float = Vector2(_item.size.x, _item.size.z).length() * 0.5 + 0.25
	var target: Vector3 = _floor_of(_item) + (side.normalized() if side.length() > 0.05 else Vector3.BACK) * reach
	_fly(target, FLY_SPEED * delta)
	if _net_at.distance_to(target) > 0.05:
		return
	_count[_item] = int(_count.get(_item, 0)) + 1
	_grip = _net_at - _item.global_position
	_call_item(true)
	_set_mode(Mode.CARRY)


func _carry(delta: float) -> void:
	if not is_instance_valid(_item) or _item.is_queued_for_deletion() or not _item.haunted:
		_set_mode(Mode.HIDDEN)
		return
	if _item.holder_count > 0:  # ktoś złapał: puszcza i ucieka
		_call_item(false)
		_left[_item] = 0.0
		_say("caught")
		_leave_in = 1.2
		_set_mode(Mode.SLAM)
		return
	var home: Transform3D = _homes[_item]
	var at: Vector3 = _item.global_position
	var flat := Vector3(home.origin.x, at.y, home.origin.z)
	# najpierw w górę nad podłogę, potem w bok, na końcu w dół na miejsce
	var goal: Vector3 = home.origin if at.distance_to(flat) < 0.05 else flat
	if goal == flat:
		goal.y = maxf(home.origin.y, at.y if absf(at.y - home.origin.y) > 1.5 else home.origin.y) + 0.25
	var next: Vector3 = at.move_toward(goal, CARRY_SPEED * delta)
	var turn: float = clampf(delta * 1.6, 0.0, 1.0)
	_item.global_transform = Transform3D(_item.global_basis.orthonormalized().slerp(home.basis, turn), next)
	var dir: Vector3 = goal - at
	_net_at = next + _grip
	if Vector2(dir.x, dir.z).length() > 0.05:
		_net_yaw = atan2(dir.x, dir.z)
	if next.distance_to(home.origin) < 0.01:
		_item.global_transform = home
		_call_item(false)
		_left[_item] = 0.0
		trips += 1
		_say("home")
		_leave_in = 1.8
		_set_mode(Mode.SLAM)


func _fly(target: Vector3, step: float) -> void:
	var dir: Vector3 = target - _net_at
	if Vector2(dir.x, dir.z).length() > 0.05:
		_net_yaw = atan2(dir.x, dir.z)
	_net_at = _net_at.move_toward(target, step)


# --- wspólne --------------------------------------------------------------------

func _call_item(on: bool) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_item(_item.get_path(), on)
	else:
		_rpc_item.rpc(_item.get_path(), on)


func _set_mode(to: Mode, line: String = "") -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_mode(to, _net_at, _net_yaw)
	else:
		_rpc_mode.rpc(to, _net_at, _net_yaw)
	if line != "":
		_say(line)


func _say(key: String) -> void:
	var i: int = randi() % (LINES[key] as Array).size()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_say(key, i)
	else:
		_rpc_say.rpc(key, i)


@rpc("authority", "call_local", "reliable")
func _rpc_item(path: NodePath, on: bool) -> void:
	var item := get_node_or_null(path) as Grabbable
	if item != null:
		item.set_haunted(on)


@rpc("authority", "call_local", "reliable")
func _rpc_mode(to: Mode, at: Vector3, yaw: float) -> void:
	if mode == Mode.HIDDEN and to != Mode.HIDDEN and _fade < 0.05:  # pojawia się od razu na miejscu
		_model.global_position = at
		_model.rotation.y = yaw
	mode = to
	_net_at = at
	_net_yaw = yaw


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_move(at: Vector3, yaw: float) -> void:
	_net_at = at
	_net_yaw = yaw


@rpc("authority", "call_local", "reliable")
func _rpc_say(key: String, i: int) -> void:
	_label.text = LINES[key][i]
	_said = 2.4
	_voice.stream = GIGGLE if key in ["slam", "home"] else WAIL
	_voice.pitch_scale = randf_range(0.92, 1.08)
	_voice.play()
