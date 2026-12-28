class_name MuddyFloor
extends Node3D
## „Żadnych śladów na podłodze”: kto wejdzie do domu z podwórka, zostawia błotniste odciski, dopóki nie postoi chwilę na wycieraczce.
## Filcowe kapcie z kosza nie brudzą, ale ślizgają się; mop przez chwilę zmywa ślady pod nogami. Ślady liczy host: co 10 psuje klientowi humor,
## a wytarcie wszystkiego go poprawia. `mats` = środki wycieraczek, `inside` = wnętrze w układzie domu.

const STEPS: int = 14                     ## tyle kroków brudzi wchodzący
const STRIDE: float = 0.62
const WIPE: float = 0.7                   ## tyle trzeba postać na wycieraczce [s]
const MAX_PRINTS: int = 160
const MOP_TIME: float = 25.0
const MOP_REACH: float = 0.75
const FELT_GRIP: float = 0.42
const PER_MOOD: int = 10
const MOOD_BAD: float = -0.35
const MOOD_GOOD: float = 0.8

@export var inside: AABB = AABB(Vector3(-5.9, 0.05, -3.2), Vector3(11.8, 2.6, 7.1))
@export var ground: float = 0.17
@export var mats: PackedVector3Array = [Vector3(0.05, 0.17, -2.75)]
@export var print_mesh: PackedScene
@export var mop: PackedScene
@export var basket_at: Vector3 = Vector3(0.8, 0.17, -2.0)
@export var bucket_at: Vector3 = Vector3(0.8, 0.17, -1.4)
@export var sign_at: Vector3 = Vector3(1.1, 1.6, -2.0)
@export var sign_yaw: float = -90.0

var prints: Array = []                    ## [pozycja, obrót, lewy]
var felt: Dictionary = {}                 ## peer -> w kapciach
var mopping: Dictionary = {}              ## peer -> ile jeszcze zmywa [s]
var made: int = 0
var _who: Dictionary = {}                 ## peer -> {in, dirty, way, left, wipe, last}
var _angry: int = 0
var _worst: int = 0
var _multi: MultiMesh
var _label: Label3D
var _mops: Dictionary = {}                ## peer -> model mopa
var _t: float = 0.0


func _ready() -> void:
	var src: Node3D = print_mesh.instantiate()
	WalkinShell.dress(src)
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	_multi = MultiMesh.new()
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	_multi.mesh = mi.mesh
	_multi.instance_count = MAX_PRINTS
	_multi.visible_instance_count = 0
	src.free()
	var show_ := MultiMeshInstance3D.new()
	show_.multimesh = _multi
	show_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(show_)
	_label = Label3D.new()
	_label.font = UITheme.hud_font(900)
	_label.font_size = 96
	_label.pixel_size = 0.0022
	_label.outline_size = 18
	_label.position = sign_at
	_label.rotation_degrees.y = sign_yaw
	add_child(_label)
	for i in 2:
		var spot := Spot.new()
		spot.floor_ = self
		spot.mop = i == 1
		add_child(spot)
		spot.position = [basket_at, bucket_at][i]
	_refresh()


func toggle_felt() -> void:
	_ask(0)


func take_mop() -> void:
	_ask(1)


func _ask(what: int) -> void:
	if multiplayer.is_server():
		_server_ask(multiplayer.get_unique_id(), what)
	else:
		_rpc_ask.rpc_id(1, what)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask(what: int) -> void:
	if multiplayer.is_server():
		_server_ask(multiplayer.get_remote_sender_id(), what)


func _server_ask(peer: int, what: int) -> void:
	if what == 0:
		_send(&"_rpc_felt", [peer, not bool(felt.get(peer, false))])
	else:
		_send(&"_rpc_mop", [peer])


func _send(method: StringName, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)      # tylko do tych, którzy mają już to miasto


@rpc("authority", "call_local", "reliable")
func _rpc_felt(peer: int, on: bool) -> void:
	felt[peer] = on
	var p: Player = Net.get_player(peer)
	if p == null:
		return
	GearFx.sound(get_tree(), "res://assets/audio/items/szust.wav", p.global_position, 0.0, 1.0, 12.0)
	if p.is_local:
		if not on:
			p.slip_zones.erase(self)
		get_tree().call_group("hud", "show_alert", "Felt slippers. Zero footprints, zero brakes." if on else "The slippers are back in the basket. Your shoes remember the mud.", "CartoonPanel")


@rpc("authority", "call_local", "reliable")
func _rpc_mop(peer: int) -> void:
	mopping[peer] = MOP_TIME
	var p: Player = Net.get_player(peer)
	if p == null:
		return
	if not _mops.has(peer):
		var m: Node3D = mop.instantiate()
		add_child(m)
		WalkinShell.dress(m)
		_mops[peer] = m
	GearFx.sound(get_tree(), "res://assets/audio/items/chlust.wav", p.global_position, -2.0, 1.1, 14.0)
	if p.is_local:
		get_tree().call_group("hud", "show_alert", "Mop deployed! For 25 seconds you clean whatever you walk over.", "CartoonPanel")


@rpc("authority", "call_local", "reliable")
func _rpc_print(at: Vector3, yaw: float, left: bool) -> void:
	prints.append([at, yaw, left])
	if prints.size() > MAX_PRINTS:
		prints.pop_front()
	made += 1
	_refresh()


@rpc("authority", "call_local", "reliable")
func _rpc_clean(which: PackedInt32Array) -> void:
	for k in range(which.size() - 1, -1, -1):
		if which[k] < prints.size():
			prints.remove_at(which[k])
	_refresh()


@rpc("authority", "call_local", "reliable")
func _rpc_wiped(peer: int) -> void:
	var p: Player = Net.get_player(peer)
	if p != null:
		GearFx.sound(get_tree(), "res://assets/audio/wlamanie/kapec.wav", p.global_position, -2.0, 1.2, 10.0)
		GearFx.word(get_tree(), "CZYSTE", p.global_position + Vector3.UP * 1.9, Color(0.62, 0.95, 0.70))


func _refresh() -> void:
	_multi.visible_instance_count = prints.size()
	for i in prints.size():
		var p: Array = prints[i]
		_multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p[1]).scaled(Vector3(-1.0 if p[2] else 1.0, 1.0, 1.0)), p[0]))
	_label.text = "%02d" % prints.size()
	_label.modulate = Color(0.45, 0.95, 0.50) if prints.is_empty() else (Color(1.0, 0.82, 0.30) if prints.size() < PER_MOOD else Color(1.0, 0.35, 0.28))


func _process(delta: float) -> void:
	_t += delta
	for peer: int in _mops.keys():
		var p: Player = Net.get_player(peer)
		mopping[peer] = maxf(float(mopping.get(peer, 0.0)) - delta, 0.0)
		var m: Node3D = _mops[peer]
		m.visible = p != null and mopping[peer] > 0.0 and p.vehicle == null and not p.is_down()
		if m.visible:                          # mop jeździ przed nogami
			var ahead: Vector3 = -p.global_basis.z
			m.global_position = p.global_position + ahead * 0.62 + p.global_basis.x * 0.22 * sin(_t * 6.0)
			m.global_basis = Basis(p.global_basis.x.normalized(), 0.32) * Basis(Vector3.UP, p.global_rotation.y + 0.3 * sin(_t * 6.0))
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.is_local and bool(felt.get(multiplayer.get_unique_id(), false)):
		if inside.has_point(to_local(me.global_position)):
			me.slip_zones[self] = FELT_GRIP
		else:
			me.slip_zones.erase(self)
	if multiplayer.is_server():
		for node: Node in get_tree().get_nodes_in_group("players"):
			_track(node as Player, delta)


func _exit_tree() -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id()) if multiplayer.has_multiplayer_peer() else null
	if me != null:
		me.slip_zones.erase(self)


## Host: czy gracz wszedł z brudnymi butami, czy je wytarł i gdzie postawił stopę.
func _track(p: Player, delta: float) -> void:
	if p == null:
		return
	var peer: int = p.get_multiplayer_authority()
	var at: Vector3 = to_local(p.global_position)
	var now: bool = inside.has_point(at)
	if not _who.has(peer):
		_who[peer] = {"in": now, "dirty": 0, "way": 0.0, "left": false, "wipe": 0.0, "last": at}
	var w: Dictionary = _who[peer]
	var step: Vector3 = (at - (w["last"] as Vector3)) * Vector3(1, 0, 1)
	w["last"] = at
	if now and not w["in"]:
		w["dirty"] = STEPS
	w["in"] = now
	if not now or p.vehicle != null or p.is_down():
		return
	if float(mopping.get(peer, 0.0)) > 0.0:
		_wash(at + Vector3(-p.global_basis.z.x, 0, -p.global_basis.z.z) * 0.5)
	if int(w["dirty"]) <= 0 or bool(felt.get(peer, false)):
		return
	var on_mat: bool = false
	for m in mats:
		on_mat = on_mat or (absf(at.x - m.x) < 0.55 and absf(at.z - m.z) < 0.55)
	if on_mat:
		w["wipe"] = float(w["wipe"]) + delta if step.length() / maxf(delta, 0.0001) < 1.0 else 0.0
		if float(w["wipe"]) >= WIPE:
			w["dirty"] = 0
			w["wipe"] = 0.0
			_send(&"_rpc_wiped", [peer])
		return
	w["wipe"] = 0.0
	if step.length() > 1.0 or not p.is_on_floor() or absf(at.y - ground) > 0.3:       # na kanapie nie brudzi podłogi pod spodem
		return
	w["way"] = float(w["way"]) + step.length()
	if float(w["way"]) < STRIDE:
		return
	w["way"] = 0.0
	w["left"] = not w["left"]
	w["dirty"] = int(w["dirty"]) - 1
	var dir: Vector3 = step.normalized()
	var side: Vector3 = dir.cross(Vector3.UP) * (0.10 if not w["left"] else -0.10)
	_send(&"_rpc_print", [Vector3(at.x, ground + 0.006, at.z) + side, atan2(-dir.x, -dir.z), w["left"]])
	_worst = maxi(_worst, prints.size())
	if prints.size() >= (_angry + 1) * PER_MOOD:
		_angry += 1
		_mood(MOOD_BAD, ["Who tracked in mud?! She'll SEE that!", "Footprints! She counts footprints!", "On the doormat! ON THE DOORMAT!"].pick_random())


func _wash(at: Vector3) -> void:
	var gone := PackedInt32Array()
	for i in prints.size():
		if Vector2(prints[i][0].x - at.x, prints[i][0].z - at.z).length() < MOP_REACH:
			gone.append(i)
	if gone.is_empty():
		return
	_send(&"_rpc_clean", [gone])
	if prints.is_empty() and _worst >= PER_MOOD:
		_worst = 0
		_angry = 0
		_mood(MOOD_GOOD, "The floor's sparkling! She'll never notice. Maybe.")


func _mood(by: float, line: String) -> void:
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if s != null and s.client() != null:
		s.client().gear_mood(by, line)


## Kosz z kapciami i wiadro z mopem.
class Spot extends StaticBody3D:
	var floor_: MuddyFloor
	var mop: bool

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.62, 0.56, 0.46)
		cs.shape = box
		cs.position.y = 0.28
		add_child(cs)

	func interact_text() -> String:
		var me: int = multiplayer.get_unique_id()
		if mop:
			return "" if float(floor_.mopping.get(me, 0.0)) > 0.0 else "Grab the mop (25 s)"
		return "Put the slippers back" if bool(floor_.felt.get(me, false)) else "Put on felt slippers (no footprints, very slippery)"

	func interact() -> void:
		if mop:
			if float(floor_.mopping.get(multiplayer.get_unique_id(), 0.0)) <= 0.0:
				floor_.take_mop()
		else:
			floor_.toggle_felt()
