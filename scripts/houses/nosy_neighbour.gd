class_name NosyNeighbour
extends Node3D
## Sąsiad z klatki: zapukany zdejmuje łańcuch, uchyla drzwi i mówi swoje. Babcia (`mood` 0) poi kompotem (siła jak po napoju), nerwus (1) nie znosi hałasu
## - gdy na jego piętrze coś się obija albo leci po schodach, otwiera i rzuca kapciem, plotkarz (2) tylko gada.
## Środek progu w (0, 0, 0), na klatkę patrzy +Z, zawias po stronie -X, skrzydło uchyla się do środka.

enum { GRANNY, GRUMP, GOSSIP }

const OPEN: float = 4.2
const REST: float = 80.0                  ## kompot dla tego samego gracza
const CALM: float = 9.0                   ## przerwa między kapciami
const REACH: float = 5.0
const FLIGHT: float = 0.55
const DAMAGE: float = 8.0                 ## tyle szkody w pobliżu to już hałas
const SPEED: float = 5.2                  ## rzecz lecąca po schodach [m/s]
const COMPLAINTS: int = 3
const SAY: Array = [
	["\"Some lemonade? Homemade. Good for strength, digestion, everything.\"", "\"Drink, drink. My Walter carried furniture too. That's why he's my late Walter.\"", "\"Leave the glass on the windowsill.\""],
	["\"QUIET! And that goes for 6 a.m. to 10 p.m. too!\"", "\"I'm calling the super!\"", "\"My foot, my door, my peace and quiet!\"", "\"One more bang and I'm throwing a slipper.\""],
	["\"Fourth floor? That couch came in through the window. In thirty-eight.\"", "\"Did you know that one in number two has two cats? She says it's one!\"", "\"I'm not saying anything. But I see everything.\"", "\"Leave the boxes downstairs. I want to see what she's throwing out.\""]]
const FULL: Array = ["\"You just had some! You'll spring a leak.\"", "\"First bring it down, then you get a refill.\""]
const ANGRY: Array = ["\"QUIET HOURS!\" It's two in the afternoon. Incoming slipper!", "\"MY PLASTER!\" There's a slipper on its way.", "\"TAKE THAT!\" Size ten, left."]

@export var leaf: PackedScene
@export var chain: PackedScene
@export var slipper: PackedScene
@export var inside: PackedScene
@export var mood: int = GOSSIP
@export var kinds: PackedInt32Array = [2]
@export var key: int = 1

var open: float = 0.0
var thrown: int = 0
var hits: int = 0
var fed: Dictionary = {}                  ## peer -> do kiedy napojony
var _k: float = 0.0
var _calm: float = 0.0
var _scan: float = 0.0
var _worth: Dictionary = {}               ## rzecz -> wartość przy ostatnim spojrzeniu
var _complaints: int = 0
var _door: Node3D
var _chain: Node3D
var _guest: HouseGuest
var _light: OmniLight3D
var _shoe: Node3D
var _fly: float = -1.0
var _to: Vector3


func _ready() -> void:
	_door = Node3D.new()
	add_child(_door)
	_door.position = Vector3(-0.49, 0.012, -0.03)
	_part(leaf, _door)
	_part(inside, self)
	_chain = _part(chain, self)
	_chain.position = Vector3(0.50, 1.30, -0.09)
	_chain.visible = false
	_shoe = _part(slipper, self)
	_shoe.visible = false
	_guest = HouseGuest.new()
	_guest.name = "Lokator"
	_guest.kinds = kinds
	_guest.clips = PackedStringArray([["Idle_3", "Talk_with_Hands_Open"], ["Stand_Talking_Angry", "Angry_Stomp"], ["Talk_Passionately", "Listening_Gesture"]][mood])
	_guest.key = key
	_guest.position = Vector3(0.24, 0.012, -0.44)
	_guest.rotation.y = PI
	add_child(_guest)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.82, 0.56)
	_light.omni_range = 2.2
	_light.position = Vector3(0.10, 1.9, -0.75)
	add_child(_light)
	var area := Knock.new()
	area.door = self
	add_child(area)
	_pose()


func _part(scene: PackedScene, to: Node3D) -> Node3D:
	var n: Node3D = scene.instantiate()
	to.add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 18.0
	return n


## Zdjęcia (tools/preview/house_shots).
func interact() -> void:
	knock()


func text() -> String:
	return "" if open > 0.0 else "Knock on the neighbor's door"


func knock() -> void:
	if open > 0.0:
		return
	var me: int = multiplayer.get_unique_id()
	var thirsty: bool = mood == GRANNY and Time.get_ticks_msec() / 1000.0 >= float(fed.get(me, 0.0))
	if thirsty:
		fed[me] = Time.get_ticks_msec() / 1000.0 + REST
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_open(me, thirsty, randi() & 0xFFFF)
	else:
		_rpc_open.rpc(me, thirsty, randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_open(peer: int, thirsty: bool, roll: int) -> void:
	open = OPEN
	var at: Vector3 = to_global(Vector3(0, 1.4, 0.05))
	GearFx.sound(get_tree(), "res://assets/audio/domy/pukanie.wav", at, 0.0, 1.0, 16.0)
	GearFx.sound(get_tree(), "res://assets/audio/items/rygiel.wav", at, 0.0, 1.1, 14.0)
	get_tree().call_group("live", "react", "toy")
	var who: Player = Net.get_player(peer)
	if thirsty and who != null:
		who.gear.drink()
		GearFx.sound(get_tree(), "res://assets/audio/emotes/gulp.wav", who.global_position + Vector3.UP * 1.3, 2.0)
	var lines: Array = FULL if mood == GRANNY and not thirsty else SAY[mood]
	_tell(lines[roll % lines.size()])


func _tell(line: String) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or (me.global_position.distance_to(global_position) < 7.0 and absf(me.global_position.y - global_position.y) < 2.2):
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


## Kapeć leci tam, gdzie gracz stał w chwili rzutu: kto się ruszy, ten nie oberwie.
@rpc("authority", "call_local", "reliable")
func _rpc_throw(target: Vector3, roll: int) -> void:
	thrown += 1
	open = OPEN
	_fly = 0.0
	_to = target
	_shoe.visible = true
	GearFx.sound(get_tree(), "res://assets/audio/items/rygiel.wav", global_position + Vector3.UP * 1.2, 3.0, 0.8, 20.0)
	GearFx.word(get_tree(), "QUIET!", global_position + global_basis.z * 0.3 + Vector3.UP * 1.9, Color(1.0, 0.35, 0.25))
	_tell(ANGRY[roll % ANGRY.size()])


func _process(delta: float) -> void:
	_calm = maxf(_calm - delta, 0.0)
	if open > 0.0 or _k > 0.0:
		open = maxf(open - delta, 0.0)
		_k = move_toward(_k, 1.0 if open > 0.0 else 0.0, delta * (4.0 if open > 0.0 else 2.4))
		_pose()
	if _fly >= 0.0:
		_fly += delta
		var from: Vector3 = to_global(Vector3(0.25, 1.35, 0.05))
		var t: float = clampf(_fly / FLIGHT, 0.0, 1.0)
		_shoe.global_position = from.lerp(_to, t) + Vector3.UP * 0.35 * sin(PI * t)
		_shoe.rotation = Vector3(t * 14.0, t * 5.0, 0.0)
		if t >= 1.0:
			_land()
	if multiplayer.is_server() and mood == GRUMP:
		_scan -= delta
		if _scan <= 0.0:
			_scan = 0.35
			_listen()


func _land() -> void:
	_fly = -1.0
	_shoe.visible = false
	GearFx.sound(get_tree(), "res://assets/audio/wlamanie/kapec.wav", _to, 4.0, 1.0, 20.0)
	GearFx.puff(get_tree(), _to, Color(0.85, 0.78, 0.66), 8, 1.2, 0.07, 0.5)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.is_local and (me.global_position + Vector3.UP * 1.1).distance_to(_to) < 0.75:
		hits += 1
		me.take_hit((_to - global_position).normalized() * 2.2 + Vector3.UP * 0.4, 1.0, 1.3)


## Host: co się dzieje na piętrze.
func _listen() -> void:
	var loud: bool = false
	for node: Node in get_tree().get_nodes_in_group("grabbables"):
		var it := node as Grabbable
		if it == null or it._destroyed:
			continue
		var d: Vector3 = it.global_position - global_position
		if absf(d.y) > 2.4 or Vector2(d.x, d.z).length() > REACH:
			_worth.erase(it)
			continue
		var before: float = float(_worth.get(it, it.value))
		loud = loud or before - it.value > DAMAGE or (it.linear_velocity.length() > SPEED and not it.freeze)
		_worth[it] = it.value
	if loud and _calm <= 0.0:
		complain()


func complain() -> void:
	var target: Player = null
	var best: float = REACH + 1.0
	for node: Node in get_tree().get_nodes_in_group("players"):
		var p := node as Player
		if p == null or p.is_down():
			continue
		var d: float = p.global_position.distance_to(global_position)
		if d < best and absf(p.global_position.y - global_position.y) < 2.2:
			best = d
			target = p
	if target == null:
		return
	_calm = CALM
	var at: Vector3 = target.global_position + Vector3.UP * 1.1
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_throw(at, randi() & 0xFFFF)
	else:
		_rpc_throw.rpc(at, randi() & 0xFFFF)
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if s != null and s.client() != null and _complaints < COMPLAINTS:
		_complaints += 1
		s.client().gear_mood(-0.3, "The neighbor's calling to complain. Quieter on the stairs!")


func _pose() -> void:
	var k: float = smoothstep(0.0, 1.0, _k)
	_door.rotation.y = 1.0 * k                 # do środka
	_chain.visible = _k > 0.02
	_chain.rotation = Vector3(0.0, 0.0, -PI * 0.5 + 0.35 * sin(open * 7.0) * maxf(open - OPEN + 1.6, 0.0))      # zdjęty dynda przy framudze
	_light.light_energy = 1.1 * k
	_guest.visible = _k > 0.01
	_guest.process_mode = Node.PROCESS_MODE_INHERIT if _k > 0.01 else Node.PROCESS_MODE_DISABLED


class Knock extends Area3D:
	var door: NosyNeighbour

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 2.0, 0.16)
		cs.shape = box
		cs.position = Vector3(0, 1.05, 0.02)
		add_child(cs)

	func interact_text() -> String:
		return door.text()

	func interact() -> void:
		door.knock()
