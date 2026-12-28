class_name SteamWorks
extends Node3D
## Napęd fabryki: węgiel do paleniska „Heleny” podnosi ciśnienie, a dopóki jest para, kręci się wszystko naraz - koło zamachowe, wał, koła na ścianie,
## taśma z trybikami, prasa i podnośnik (FreightHoist). Za dużo węgla = gwizdek i okopcone twarze. Układ osi jak w domu.
## Koła: `spin_at` środek, `spin_yaw` kierunek osi, `spin_kind` model z `wheels`, `spin_rate` obroty względem wału (ujemne = w drugą stronę).

const SHOVEL: float = 0.36                ## tyle ciśnienia daje szufla
const LEAK: float = 0.0125                ## ubytek na sekundę
const RUN: float = 0.12                   ## od tego ciśnienia maszyna rusza
const BEAT: float = 1.7                   ## prasa: jedno uderzenie [s]
const STEP: float = 0.50                  ## odstęp trybików na taśmie
const COAL: Array = ["One shovelful, down the hatch. Helen's purring.", "Coal from 1961. A good vintage.", "\"One more for daddy,\" hisses the valve.", "Shovel, shovel, sweat, shovel. Progress!"]
const BANG: Array = ["QUOTA EXCEEDED! Helen whistled, and everybody's covered in soot.", "The needle ran off the gauge. It came back with a promotion.", "Too much steam! The chairman would be proud. And insured."]

@export var wheels: Array[PackedScene]
@export var spin_at: PackedVector3Array
@export var spin_yaw: PackedFloat32Array
@export var spin_kind: PackedInt32Array
@export var spin_rate: PackedFloat32Array
@export var needle: PackedScene
@export var needle_at: Vector3
@export var needle_yaw: float = -90.0
@export var piston: PackedScene
@export var piston_at: Vector3
@export var piston_yaw: float = -90.0
@export var ram: PackedScene
@export var ram_at: Vector3                ## spód bijaka, gdy leży na trybiku
@export var blank: PackedScene
@export var cog: PackedScene
@export var belt_from: Vector3
@export var belt_to: Vector3
@export var door_at: Vector3               ## palenisko (tu się sypie)
@export var whistle_at: Vector3

var pressure: float = 0.0
var speed: float = 0.0                    ## 0..1, rozpędza się i zwalnia
var shovels: int = 0
var stamps: int = 0
var blown: int = 0
var squashed: int = 0
var _wheels: Array[Node3D] = []
var _needle: Node3D
var _piston: Node3D
var _ram: Node3D
var _items: Array = []                    ## [krążek, trybik]
var _turn: float = 0.0
var _beat: float = 0.0
var _moved: int = 0
var _cool: float = 0.0
var _shake: float = 0.0
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _puff: float = 0.0


func _ready() -> void:
	add_to_group("steam")
	for i in spin_at.size():
		var hub := Node3D.new()
		add_child(hub)
		hub.position = spin_at[i]
		hub.rotation_degrees.y = spin_yaw[i]
		_wheels.append(_part(wheels[spin_kind[i]], hub))
	_needle = _hub(needle, needle_at, needle_yaw)
	_piston = _hub(piston, piston_at, piston_yaw)
	_ram = _hub(ram, ram_at, 0.0)
	var n: int = int((belt_to - belt_from).length() / STEP)
	for i in n:
		_items.append([_hub(blank, belt_from, 0.0), _hub(cog, belt_from, 0.0)])
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.52, 0.18)
	_light.omni_range = 3.2
	_light.position = door_at
	add_child(_light)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = load("res://assets/audio/van/lift.wav")
	_hum.volume_db = -9.0
	_hum.max_distance = 24.0
	_hum.pitch_scale = 0.6
	_hum.bus = &"Effects"
	_hum.position = door_at
	add_child(_hum)
	var mouth := Mouth.new()
	mouth.works = self
	add_child(mouth)
	mouth.position = door_at
	_pose()


func _part(scene: PackedScene, to: Node3D) -> Node3D:
	var n: Node3D = scene.instantiate()
	to.add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 40.0
	return n


func _hub(scene: PackedScene, at: Vector3, yaw: float) -> Node3D:
	var h := Node3D.new()
	add_child(h)
	h.position = at
	h.rotation_degrees.y = yaw
	return _part(scene, h)


func running() -> bool:
	return speed > 0.35


func shovel() -> void:
	if _cool > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_shovel(minf(pressure + SHOVEL, 2.0), randi() & 0xFFFF)
	else:
		_rpc_shovel.rpc(minf(pressure + SHOVEL, 2.0), randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_shovel(now: float, roll: int) -> void:
	_cool = 0.7
	shovels += 1
	pressure = now
	var at: Vector3 = to_global(door_at)
	GearFx.sound(get_tree(), "res://assets/audio/items/szust.wav", at, 2.0, 0.7, 16.0)
	GearFx.puff(get_tree(), at, Color(1.0, 0.55, 0.18), 12, 1.2, 0.08, 0.6, 1.4)
	get_tree().call_group("live", "react", "toy")
	var line: String = COAL[roll % COAL.size()]
	if pressure > 1.0:
		_blow()
		line = BANG[roll % BANG.size()]
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(at) < 9.0:
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func _blow() -> void:
	blown += 1
	pressure = 0.62
	_shake = 1.2
	var top: Vector3 = to_global(whistle_at)
	GearFx.sound(get_tree(), "res://assets/audio/domy/syrena_fab.wav", top, 4.0, 1.25, 45.0)
	GearFx.word(get_tree(), "WHEEEEE!", top + Vector3.UP * 0.4, Color(0.95, 0.97, 1.0))
	GearFx.puff(get_tree(), top, Color(0.96, 0.97, 1.0), 46, 3.4, 0.24, 1.8, 0.8)
	GearFx.puff(get_tree(), to_global(door_at), Color(0.08, 0.07, 0.07), 40, 2.6, 0.20, 1.6, 0.4)
	HeistSession.noise(top, 0.9, "gwizdek")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.is_local and me.global_position.distance_to(to_global(door_at)) < 1.9:
		me.take_hit((me.global_position - to_global(door_at)).normalized() * 3.0 + Vector3.UP, 1.2)


func _process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	_shake = maxf(_shake - delta, 0.0)
	pressure = maxf(pressure - LEAK * delta, 0.0)
	speed = move_toward(speed, 1.0 if pressure > RUN else 0.0, delta * (0.45 if pressure > RUN else 0.22))
	_light.light_energy = 0.35 + 1.5 * clampf(pressure, 0.0, 1.0) + 0.12 * sin(Time.get_ticks_msec() * 0.011)
	if speed <= 0.0 and _shake <= 0.0:
		if _hum.playing:
			_hum.stop()
		_needle.rotation.z = lerpf(_needle.rotation.z, _dial(), clampf(delta * 3.0, 0.0, 1.0))
		return
	if not _hum.playing:
		_hum.play()
	_hum.pitch_scale = 0.35 + 0.35 * speed
	_turn += delta * speed * 2.6
	var before: float = _beat
	_beat += delta * speed / BEAT
	if floorf(_beat) > floorf(before):
		_moved += 1
	if fposmod(before, 1.0) < 0.80 and fposmod(_beat, 1.0) >= 0.80:
		_stamp()
	_puff -= delta * speed
	if _puff <= 0.0:
		_puff = 1.2
		GearFx.puff(get_tree(), to_global(piston_at) + Vector3.UP * 0.16, Color(0.94, 0.95, 0.97), 6, 0.8, 0.09, 0.7, 0.5)
	_pose()
	_squash()


func _dial() -> float:
	return deg_to_rad(135.0 - 270.0 * clampf(pressure, 0.0, 1.0))


func _pose() -> void:
	for i in _wheels.size():
		_wheels[i].rotation.z = _turn * spin_rate[i]
	_needle.rotation.z = _dial() + (0.25 * sin(_shake * 60.0) if _shake > 0.0 else 0.0)
	_piston.position.x = 0.11 * sin(_turn)
	var k: float = fposmod(_beat, 1.0)
	# 0..0.55 taśma jedzie i bijak w górze, 0.80 uderza, potem wraca
	var up: float = 1.0 if k < 0.62 else (1.0 - pow((k - 0.62) / 0.18, 3.0) if k < 0.80 else smoothstep(0.84, 1.0, k))
	_ram.position.y = 0.52 * up
	var go: float = smoothstep(0.0, 0.55, k)
	var n: int = _items.size()
	var length: float = STEP * n
	var way: Vector3 = (belt_to - belt_from).normalized()
	var hit: float = (ram_at - belt_from).dot(way)
	for i in n:
		var d: float = fposmod(i * STEP + (_moved + go) * STEP, length)
		var p: Vector3 = belt_from + way * d
		var done: bool = d > hit + 0.02 or (absf(d - hit) <= 0.02 and k >= 0.80)
		for j in 2:
			var node: Node3D = (_items[i][j] as Node3D)
			node.visible = (j == 1) == done
			(node.get_parent() as Node3D).position = p


func _stamp() -> void:
	stamps += 1
	var at: Vector3 = to_global(ram_at)
	GearFx.sound(get_tree(), "res://assets/audio/items/zgniatarka.wav", at, -7.0, 1.7, 20.0)
	GearFx.puff(get_tree(), at, Color(0.90, 0.90, 0.92), 8, 1.4, 0.07, 0.5)


## Kto wsadzi się pod bijak, ten wychodzi płaski (na chwilę).
func _squash() -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or not me.is_local or me.is_down() or not running():
		return
	var p: Vector3 = to_local(me.global_position) - ram_at
	if absf(p.x) < 0.40 and absf(p.z) < 0.42 and p.y > -0.3 and p.y < 0.6 and fposmod(_beat, 1.0) > 0.76 and fposmod(_beat, 1.0) < 0.9:
		squashed += 1
		me.knock_down(Vector3(0.6, 0.5, -3.4), 2.2)
		GearFx.word(get_tree(), "STAMPED!", me.global_position + Vector3.UP * 0.9, Color(1.0, 0.82, 0.25))
		get_tree().call_group("hud", "show_alert", "Quality control says, \"One cog, wearing shoes. Reject.\"", "CartoonPanel")


class Mouth extends Area3D:
	var works: SteamWorks

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.66, 0.80, 0.96)
		cs.shape = box
		add_child(cs)

	func interact_text() -> String:
		if works._cool > 0.0:
			return ""
		return "Shovel in some coal (pressure %d%%)" % roundi(clampf(works.pressure, 0.0, 1.0) * 100.0)

	func interact() -> void:
		works.shovel()
