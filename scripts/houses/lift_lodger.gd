class_name LiftLodger
extends Node3D
## Lokator windy: prezes Zenon wsiadł w 2011 na chwilę i został. Stoi w kącie kabiny i waży swoje (Lift.lodger_mass), więc zabiera udźwig.
## Poproszony wysiada na AWAY sekund, a potem wraca. Do tego głos windy, który zapowiada piętra. Węzeł leży obok windy i sam wstawia kącik do kabiny.

const MASS: float = 80.0
const AWAY: float = 90.0
const OUT: Array = ["\"I'm getting out! But only for a minute. Watch my kettle.\"", "\"All right, all right. I'll stretch the other leg.\"", "\"So, is the meeting still on four?\""]
const BACK: Array = ["Chairman Lenny's back. \"Somebody touched my calendar.\"", "\"The doors were closing, so I hopped in.\" Lenny's in the elevator again.", "Chairman Lenny got in. \"I'm only going to four.\" (since 2011)"]
const CHAT: Array = ["\"Is it still 2011 out there?\"", "\"My wife told me to take the stairs.\""]
const FLOORS: Array = [
	["The elevator says, \"Ground floor. Mail, flyers, fresh air.\"", "The elevator says, \"Ground floor. It doesn't go any lower, I've tried.\""],
	["The elevator says, \"First floor. Really? The stairs were right there.\"", "The elevator says, \"One. Casseroles and arguments.\""],
	["The elevator says, \"Second floor. Shoes, underwear, despair.\"", "The elevator says, \"Two. The dog in number six says hello.\""],
	["The elevator says, \"Third floor. I'm starting to sweat.\"", "The elevator says, \"Three. Home of the guy with the drill.\""],
	["The elevator says, \"Fourth floor. A view, dust, a grand piano.\"", "The elevator says, \"Four. Above this it's just pigeons and the machine room.\""]]
const HEAVY: Array = ["The elevator says, \"Which one of you had lunch?\"", "The elevator says, \"I'm not moving. On principle. And weight.\"", "The elevator says, \"Somebody get out, please. Ideally the piano.\""]

@export var lift: NodePath = ^"../Winda"
@export var corner: PackedScene
@export var kinds: PackedInt32Array = [9]
@export var corner_at: Vector3 = Vector3(1.85, 0.0, -0.84)      ## narożnik kabiny
@export var spot: Vector3 = Vector3(1.50, 0.0, -0.50)

var away: float = 0.0
var _lift: Lift
var _guest: HouseGuest
var _talk: Talk
var _phase: int = 0
var _at: int = 0
var _roll: int = 0


func _ready() -> void:
	_lift = get_node(lift) as Lift
	if _lift.car == null:
		await _lift.ready
	var c: Node3D = corner.instantiate()
	_lift.car.add_child(c)
	WalkinShell.dress(c)
	c.position = corner_at
	c.rotation.y = PI * 0.5
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 14.0
	_guest = HouseGuest.new()
	_guest.name = "PrezesZenon"
	_guest.kinds = kinds
	_guest.clips = PackedStringArray(["Idle_3", "Listening_Gesture", "Talk_with_Right_Hand_Open"])
	_guest.key = 3
	_lift.car.add_child(_guest)
	_guest.position = spot
	_guest.rotation.y = PI * 0.5 + 0.5
	_talk = Talk.new()
	_talk.owner_ = self
	_guest.add_child(_talk)
	_lift.lodger_mass = MASS
	_at = _lift.at


## Zdjęcia (tools/preview/house_shots).
func interact() -> void:
	ask()


func text() -> String:
	return "Ask Chairman Lenny to get out (180 lbs)" if away <= 0.0 else "Chat with Chairman Lenny"


func ask() -> void:
	if multiplayer.is_server():
		_server_ask()
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_ask()


func _server_ask() -> void:
	if away > 0.0:
		_send(&"_rpc_say", [CHAT[randi() % CHAT.size()]])
	elif _lift.phase != Lift.Phase.IDLE or not _lift.is_open():
		_send(&"_rpc_say", ["\"But we're moving. I'll get out when we stop and the doors open.\""])
	else:
		_send(&"_rpc_move", [_lift.at, OUT[randi() % OUT.size()]])


func _send(method: StringName, args: Array) -> void:
	WorldGenerator.tell_crew(self, method, args)      # tylko do tych, którzy mają już to miasto


@rpc("authority", "call_local", "reliable")
func _rpc_say(line: String) -> void:
	_tell(line)


## floor_ = piętro, na którym wysiadł, albo -1 = wraca do kabiny.
@rpc("authority", "call_local", "reliable")
func _rpc_move(floor_: int, line: String) -> void:
	var here: Vector3 = _guest.global_position
	GearFx.puff(get_tree(), here + Vector3.UP * 0.5, Color(0.88, 0.86, 0.80), 14, 1.4, 0.12, 0.7)
	_guest.get_parent().remove_child(_guest)
	if floor_ >= 0:
		away = AWAY
		_lift.lodger_mass = 0.0
		_lift.add_child(_guest)
		_guest.position = Vector3(-0.42, _lift.floors[floor_], 0.98)
		_guest.rotation.y = PI * 0.5
	else:
		away = 0.0
		_lift.lodger_mass = MASS
		_lift.car.add_child(_guest)
		_guest.position = spot
		_guest.rotation.y = PI * 0.5 + 0.5
	GearFx.sound(get_tree(), "res://assets/audio/emotes/exhale.wav", _guest.global_position + Vector3.UP * 1.3, 0.0, 1.0, 14.0)
	_tell(line)


func _tell(line: String) -> void:
	_guest.face.say("normal", GuestFace.length(line))
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(_guest.global_position) < 4.0 or _inside(me):
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func _inside(p: Player) -> bool:
	var at: Vector3 = _lift.car.to_local(p.global_position)
	return at.x > -0.1 and at.x < _lift.car_size.x + 0.1 and absf(at.z) < _lift.car_size.z * 0.5 + 0.1 and at.y > -0.3 and at.y < 1.5


func _process(delta: float) -> void:
	if _guest == null:
		return
	if away > 0.0:
		away -= delta
		# wraca, gdy winda stoi (jedzie = zdąży na następnym przystanku)
		if away <= 0.0 and multiplayer.is_server():
			if _lift.phase == Lift.Phase.IDLE:
				_send(&"_rpc_move", [-1, BACK[randi() % BACK.size()]])
			else:
				away = 1.5
	var now: int = _lift.phase
	if now == _phase:
		return
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var riding: bool = me != null and _inside(me)
	_roll += 1
	if riding and now == Lift.Phase.OPENING and _phase == Lift.Phase.RIDE:
		GearFx.sound(get_tree(), "res://assets/audio/domy/dzwonek.wav", _lift.car.global_position + Vector3.UP * 2.0, -4.0, 1.3, 10.0)
		var lines: Array = FLOORS[mini(_lift.at, FLOORS.size() - 1)]
		get_tree().call_group("hud", "show_alert", lines[_roll % lines.size()], "CartoonPanel")
	elif riding and now == Lift.Phase.STUCK:
		get_tree().call_group("hud", "show_alert", HEAVY[_roll % HEAVY.size()], "CartoonPanel")
	elif riding and now == Lift.Phase.RIDE:
		GearFx.sound(get_tree(), "res://assets/audio/domy/lody.wav", _lift.car.global_position + Vector3.UP * 2.0, -12.0, 0.72, 8.0)
	_phase = now


class Talk extends Area3D:
	var owner_: LiftLodger

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.50, 1.70, 0.46)
		cs.shape = box
		cs.position.y = 0.88
		add_child(cs)

	func interact_text() -> String:
		return owner_.text()

	func interact() -> void:
		owner_.ask()
