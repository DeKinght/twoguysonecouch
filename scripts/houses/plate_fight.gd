class_name PlateFight
extends Node3D
## Małżeństwo kłóci się przed domem i rzuca w siebie serwisem ślubnym ponad chodnikiem, którym nosi się meble. Kto wejdzie w lot talerza,
## oberwie (Player.take_hit). Zagadane robią przerwę. Rzuty losuje host, tor lotu i trafienie liczy każdy u siebie.
## `thrower` = [jej miejsce, jego miejsce] w układzie domu, na ziemi.

const FLIGHT: float = 0.95
const WARN: float = 1.0                   ## tyle przed rzutem krzyczą
const EVERY := Vector2(4.5, 8.0)
const TRUCE: float = 45.0
const FAR: float = 26.0
const ARC: float = 0.55
const YELLS: Array = [["\"HERE'S YOUR GRAVY!\"", "\"YOUR MOTHER WAS RIGHT! ABOUT YOU!\"", "\"That's for the convertible!\"", "\"THE DISHES ARE MINE TOO!\"", "\"And that's for the socks!\""],
	["\"That was a present from my uncle!\"", "\"YOU PICKED THIS COUCH!\"", "\"You missed! Like always!\"", "\"Give me the remote!\"", "\"AND THAT'S FOR THE YOGA!\""]]
const PEACE: Array = ["\"Fine. One minute's break. Not a second more.\"", "\"Truce. But I'm keeping the plates.\"", "\"Technical break. I'm out of saucers.\""]

@export var plate: PackedScene
@export var thrower: PackedVector3Array = [Vector3(-3.2, 0, -5.0), Vector3(3.0, 0, -5.0)]

var truce: float = 0.0
var throws: int = 0
var hits: int = 0
var _next: float = 5.0
var _who: int = 0
var _flying: Array = []                   ## [talerz, od kogo, wiek, trafił]
var _labels: Array[Label3D] = []
var _said: PackedFloat32Array = [0.0, 0.0]


func _ready() -> void:
	add_to_group("plate_fight")
	for i in 2:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 52
		l.pixel_size = 0.0034
		l.outline_size = 16
		l.modulate = [Color(1.0, 0.72, 0.82), Color(0.70, 0.84, 1.0)][i]
		l.visibility_range_end = 22.0
		add_child(l)
		l.position = thrower[i] + Vector3.UP * 2.05
		l.visible = false
		_labels.append(l)
		var talk := Talk.new()
		talk.fight = self
		talk.who = i
		add_child(talk)
		talk.position = thrower[i] + Vector3.UP * 0.95


## Rozejm: na chwilę przestają rzucać (każdy może poprosić, liczy host).
func ask_truce(who: int) -> void:
	if multiplayer.is_server():
		_server_truce(who)
	else:
		_rpc_ask.rpc_id(1, who)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask(who: int) -> void:
	if multiplayer.is_server():
		_server_truce(clampi(who, 0, 1))


## Nocne włamanie: nikogo tu nie ma.
func night() -> void:
	queue_free()


func _server_truce(who: int) -> void:
	if truce > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_truce(who, randi() & 0xFFFF)
	else:
		_rpc_truce.rpc(who, randi() & 0xFFFF)


@rpc("authority", "call_local", "reliable")
func _rpc_truce(who: int, roll: int) -> void:
	truce = TRUCE
	_shout(who, PEACE[roll % PEACE.size()], 3.0)


## Szpilka w laleczkę (VoodooDoll): on łapie się za plecy i na chwilę nie rzuca.
func ouch(roll: int) -> void:
	truce = maxf(truce, 9.0)
	_shout(1, ["\"OW! My knee!\"", "\"Something STUNG me!\"", "\"My back! My back again!\"", "\"Who was that?! It was her! I know it was her!\""][roll % 4], 3.5)
	GearFx.sound(get_tree(), "res://assets/audio/emotes/aah.wav", to_global(thrower[1]) + Vector3.UP * 1.5, 4.0, 0.9, 40.0)


func _shout(who: int, line: String, time: float) -> void:
	_labels[who].text = line
	_said[who] = time


@rpc("authority", "call_local", "reliable")
func _rpc_throw(who: int, roll: int) -> void:
	_shout(who, YELLS[who][roll % (YELLS[who] as Array).size()], 2.4)
	await get_tree().create_timer(WARN).timeout
	if not is_inside_tree() or truce > 0.0:
		return
	throws += 1
	var p: Node3D = plate.instantiate()
	add_child(p)
	WalkinShell.dress(p)
	_flying.append([p, who, 0.0, false])
	_fly(_flying.back())
	GearFx.sound(get_tree(), "res://assets/audio/emotes/toss.wav", p.global_position, 0.0, 1.0, 22.0)


func _process(delta: float) -> void:
	for i in 2:
		_said[i] = maxf(_said[i] - delta, 0.0)
		_labels[i].visible = _said[i] > 0.0
	truce = maxf(truce - delta, 0.0)
	for f: Array in _flying.duplicate():
		f[2] += delta
		_fly(f)
		if not f[3]:
			_try_hit(f)
		if f[2] >= FLIGHT:
			_smash(f)
	if not multiplayer.is_server():
		return
	_next -= delta
	if _next > 0.0 or truce > 0.0 or not _anyone_near():
		return
	_next = randf_range(EVERY.x, EVERY.y)
	_who = 1 - _who if randf() < 0.8 else _who
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_throw(_who, randi() & 0xFFFF)
	else:
		_rpc_throw.rpc(_who, randi() & 0xFFFF)


func _anyone_near() -> bool:
	for p: Node in get_tree().get_nodes_in_group("players"):
		if (p as Node3D).global_position.distance_to(global_position) < FAR:
			return true
	return false


func _fly(f: Array) -> void:
	var k: float = clampf(float(f[2]) / FLIGHT, 0.0, 1.0)
	var a: Vector3 = thrower[f[1]] + Vector3.UP * 1.35
	var b: Vector3 = thrower[1 - int(f[1])] + Vector3(0, 1.15, 0.45)
	var p: Node3D = f[0]
	p.position = a.lerp(b, k) + Vector3.UP * ARC * 4.0 * k * (1.0 - k)
	p.rotation = Vector3(0.35 * sin(k * 9.0), float(f[2]) * 22.0, 0.5)


## Oberwać może tylko własny gracz (każdy liczy swojego), kapsuła ok. 0,45 m wokół osi ciała.
func _try_hit(f: Array) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or not me.is_local:
		return
	var p: Vector3 = (f[0] as Node3D).global_position
	var low: Vector3 = me.global_position
	if Vector2(p.x - low.x, p.z - low.z).length() > 0.45 or p.y < low.y or p.y > low.y + 1.95:
		return
	f[3] = true
	hits += 1
	var dir: Vector3 = (to_global(thrower[1 - int(f[1])]) - to_global(thrower[f[1]])).normalized()
	me.take_hit(dir * 2.2 + Vector3.UP * 0.6, 1.2, 1.4)
	get_tree().call_group("hud", "show_alert", ["You got hit with a gravy boat. It wasn't about you.", "Plate to the hard hat. Hard hat 1, marriage 0.", "A dinner service for twelve. It was."].pick_random(), "CartoonPanel")
	f[2] = FLIGHT


func _smash(f: Array) -> void:
	var p: Node3D = f[0]
	_flying.erase(f)
	GearFx.sound(get_tree(), "res://assets/audio/domy/talerz.wav", p.global_position, 2.0, randf_range(0.95, 1.15), 30.0)
	GearFx.puff(get_tree(), p.global_position, Color(0.98, 0.96, 0.92), 16, 3.2, 0.055, 0.8, 9.0)
	p.queue_free()


## Pole do zagadania jednej ze stron.
class Talk extends StaticBody3D:
	var fight: PlateFight
	var who: int

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.70, 1.80, 0.70)
		cs.shape = box
		add_child(cs)

	func interact_text() -> String:
		return "" if fight.truce > 0.0 else ["Ask her for a truce", "Ask him for a truce"][who]

	func interact() -> void:
		fight.ask_truce(who)
