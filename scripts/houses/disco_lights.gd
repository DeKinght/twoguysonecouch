class_name DiscoLights
extends Node3D
## Światła klubu: kolorowe reflektory krążą po parkiecie, a dudnienie dobiega z głośnika w suficie.
## Tylko ozdoba - każdy gracz liczy ją u siebie. Po burst() (grupa "disco") przez chwilę błyska stroboskop.

const COLORS: Array[Color] = [Color(1.0, 0.18, 0.55), Color(0.20, 0.55, 1.0), Color(0.65, 0.25, 1.0), Color(0.15, 0.95, 0.75)]
const MUSIC: AudioStream = preload("res://assets/audio/ambient/klub_petla.wav")
const BPM := 124.0

@export var spots: int = 4
@export var spread: Vector2 = Vector2(2.4, 1.6)   ## jak daleko od środka wędrują plamy światła
@export var drop: float = 3.6                     ## wysokość nad podłogą
@export var music_db: float = -13.0

var _lamps: Array[SpotLight3D] = []
var _time: float = 0.0
var _drop: float = 0.0
var _player: AudioStreamPlayer3D


## Numer uderzenia muzyki z ułamkiem - wspólny dla świateł, parkietu i tańczących.
static func beat() -> float:
	return Time.get_ticks_msec() * BPM / 60000.0


## "Drop": trzy i pół sekundy stroboskopu.
func burst() -> void:
	_drop = 3.5


func _ready() -> void:
	add_to_group("disco")
	for i in spots:
		var lamp := SpotLight3D.new()
		lamp.light_color = COLORS[i % COLORS.size()]
		lamp.light_energy = 5.0
		lamp.spot_range = drop + 3.5
		lamp.spot_angle = 17.0
		lamp.spot_attenuation = 0.6
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 30.0
		lamp.distance_fade_length = 8.0
		lamp.position = Vector3((i - (spots - 1) * 0.5) * 0.9, 0.0, 0.0)
		add_child(lamp)
		_lamps.append(lamp)
	var player := AudioStreamPlayer3D.new()
	player.stream = MUSIC
	player.volume_db = music_db
	player.unit_size = 5.0
	player.max_distance = 26.0
	player.attenuation_filter_cutoff_hz = 1400.0
	add_child(player)
	player.finished.connect(player.play)
	player.play()
	_player = player
	_aim()


func _process(delta: float) -> void:
	_time += delta * (2.4 if _drop > 0.0 else 1.0)
	_drop = maxf(_drop - delta, 0.0)
	_player.volume_db = music_db + (7.0 if _drop > 0.0 else 0.0)
	_aim()


func _aim() -> void:
	var pulse: float = fposmod(beat(), 1.0)
	var strobe: bool = _drop > 0.0 and fposmod(_drop * 7.0, 1.0) < 0.45
	for i in _lamps.size():
		var a: float = _time * (0.55 + 0.13 * i) + i * 1.9
		var to := Vector3(cos(a) * spread.x, -drop, sin(a * 1.3) * spread.y)
		_lamps[i].look_at_from_position(_lamps[i].global_position, global_transform * to, Vector3.RIGHT)
		_lamps[i].light_energy = 3.4 + 3.2 * exp(-4.0 * pulse) + (9.0 if strobe else 0.0)
		_lamps[i].light_color = Color.WHITE if strobe else COLORS[i % COLORS.size()]
