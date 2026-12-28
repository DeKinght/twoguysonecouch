class_name DoomClock
extends Node3D
## Zegar u teściowej: pokazuje prawdziwy czas zlecenia. Zlecenie startuje o 17:00, a o 18:00 (time_left = 0) wraca teściowa. W ostatniej minucie
## tyka na cały dom, dzwoni i świeci na czerwono. O szóstej wraca naprawdę: staje w progu, kto jest obok - siada, a jeśli kogoś zastanie w środku,
## klient traci humor. Tarcza jest naklejką domu; oś wskazówek w (0, 0, 0), przód = +Z.

const LAST: float = 60.0
const REACH: float = 3.0                  ## tak blisko siada się z wrażenia [m]
const MOOD: float = -1.5

@export var minute: PackedScene
@export var hour: PackedScene
@export var boss_at: Vector3 = Vector3(0.1, 0.17, -2.3)      ## tu staje teściowa (układ domu)
@export var inside: AABB = AABB(Vector3(-5.9, 0.05, -3.2), Vector3(11.8, 2.6, 7.1))

var left: float = 1.0                     ## ułamek czasu, który został (test, portret)
var _m: Node3D
var _h: Node3D
var _light: OmniLight3D
var _t: float = 0.0
var _boss: Node3D
var _tick: int = -1


func _ready() -> void:
	add_to_group("doom")
	_h = hour.instantiate()
	_m = minute.instantiate()
	for n: Node3D in [_h, _m]:
		add_child(n)
		WalkinShell.dress(n)
	_m.position.z = 0.012
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.16, 0.10)
	_light.omni_range = 4.5
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.62, 0.35)
	add_child(_light)
	show_time(1.0, 600.0)


## 0..1 = ile czasu zostało, `seconds` = sekundy.
func show_time(part: float, seconds: float) -> void:
	left = clampf(part, 0.0, 1.0)
	var done: float = 1.0 - left
	_m.rotation.z = -TAU * done
	_h.rotation.z = -TAU * (5.0 + done) / 12.0
	var hot: bool = seconds <= LAST and seconds > 0.0
	_light.light_energy = (1.6 + 1.4 * sin(_t * 9.0)) if hot else 0.0
	position.x = _home.x + (0.006 * sin(_t * 70.0) if hot and fposmod(_t, 1.0) < 0.25 else 0.0)
	if hot and int(seconds) != _tick:
		_tick = int(seconds)
		GearFx.sound(get_tree(), "res://assets/audio/items/tik.wav", global_position, 4.0 if _tick % 2 == 0 else 1.0, 0.8, 26.0)
		if _tick in [59, 30, 10]:
			GearFx.sound(get_tree(), "res://assets/audio/items/budzik.wav", global_position, 2.0, 0.9, 40.0)


@onready var _home: Vector3 = position


func _process(delta: float) -> void:
	_t += delta
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if s == null:
		return
	show_time(s.time_left / maxf(JobCatalog.time_limit(s.job), 1.0), s.time_left)
	if s.time_left <= 0.0 and _boss == null:
		come_back()


## Wróciła. Każdy widzi ją u siebie (czas zlecenia jest wspólny), humor klienta rozlicza host.
func come_back() -> void:
	var house: Node3D = get_parent()
	var guest := HouseGuest.new()
	guest.name = "Tesciowa"
	guest.kinds = PackedInt32Array([2])
	guest.clips = PackedStringArray(["Stand_Talking_Angry", "Angry_Stomp", "Talk_Passionately"])
	guest.hold = 2.4
	guest.position = boss_at
	guest.rotation.y = PI
	house.add_child(guest)
	guest.face.say("angry", 5.0)
	_boss = guest
	var at: Vector3 = house.to_global(boss_at)
	GearFx.puff(get_tree(), at + Vector3.UP * 0.4, Color(0.85, 0.80, 0.72), 26, 2.4, 0.2, 1.2, 0.2)
	GearFx.word(get_tree(), "I'M BACK!", at + Vector3.UP * 2.0, Color(1.0, 0.30, 0.22))
	GearFx.sound(get_tree(), "res://assets/audio/items/wieko_trzask.wav", at, 6.0, 0.7, 40.0)
	GearFx.sound(get_tree(), "res://assets/audio/items/gong.wav", global_position, 4.0, 0.8, 40.0)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me != null and me.is_local and me.global_position.distance_to(at) < REACH:
		me.knock_down((me.global_position - at).normalized() * 2.4 + Vector3.UP * 0.6, 1.6, 0.8)
	var caught: bool = false
	for node: Node in get_tree().get_nodes_in_group("players"):
		caught = caught or inside.has_point(house.to_local((node as Node3D).global_position))
	get_tree().call_group("hud", "show_alert", "Six o'clock. \"And who are these people?! And WHERE'S THE COUCH?!\"" if caught else "Six o'clock. The mother-in-law's back. The house is empty. Act like you were never here.", "CartoonPanel")
	var s := get_tree().get_first_node_in_group("job") as JobSession
	if caught and multiplayer.is_server() and s != null and s.client() != null:
		s.client().gear_mood(MOOD, "She wasn't supposed to notice! SHE NOTICED!")
