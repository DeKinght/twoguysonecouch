class_name EngineSound
extends Node3D
## Silnik auta NPC: dwie zapętlone próbki (niskie i wysokie obroty, `tools/audio/engine_sfx.sh`
## i `engine_loops.py`) płynnie przenikane i strojone do aktualnych obrotów.
##
## OBROTY liczymy z prędkości i biegu (skrzynia: `gears`): rosną przy przyspieszaniu, spadają przy
## zwalnianiu, po zmianie biegu w górę opadają. OBCIĄŻENIE (z przyspieszenia) robi głośność: pod gazem
## silnik ryczy, przy hamowaniu cichnie. Działa z samej prędkości, więc tak samo u hosta i klientów.

const DIR: String = "res://assets/audio/engines/%s_%s.wav"
const MAX_DISTANCE: float = 48.0
## Wysokość dźwięku rośnie wolniej niż obroty: nagranie przyspieszone 3x brzmi jak kosiarka, a spowolnione
## 4x jak bełkot. Resztę wrażenia robi przejście na drugie nagranie.
const PITCH_LOW: float = 0.55
const PITCH_HIGH: float = 0.75

## typ -> obroty nagrań [niskie, wysokie] (umowne: na słuch, nagranie nie ma obrotomierza), jałowe, zmiana biegu,
## głośność [dB], biegi = prędkość [m/s] przy obrotach zmiany.
const TYPES: Dictionary = {
	"i3": {"rec": [935.0, 4200.0], "idle": 850.0, "top": 5200.0, "db": -11.0, "gears": [4.5, 8.0, 12.5, 18.0]},
	"i4": {"rec": [880.0, 4000.0], "idle": 800.0, "top": 4800.0, "db": -11.0, "gears": [5.0, 9.0, 14.0, 20.0]},
	"i4_sport": {"rec": [990.0, 5000.0], "idle": 900.0, "top": 6200.0, "db": -8.0, "gears": [5.5, 9.5, 14.5, 21.0]},
	"boxer4": {"rec": [935.0, 3600.0], "idle": 850.0, "top": 4300.0, "db": -8.0, "gears": [4.5, 8.5, 14.0, 21.0]},
	"misfire": {"rec": [825.0, 3400.0], "idle": 750.0, "top": 4200.0, "db": -7.0, "gears": [5.0, 9.5, 15.0, 22.0]},
	"v6": {"rec": [792.0, 4000.0], "idle": 720.0, "top": 4800.0, "db": -11.0, "gears": [5.5, 10.0, 15.5, 22.0]},
	"turbo6": {"rec": [990.0, 5200.0], "idle": 900.0, "top": 6600.0, "db": -7.0, "gears": [6.0, 10.5, 15.5, 22.0]},
	"v8": {"rec": [715.0, 3600.0], "idle": 650.0, "top": 4600.0, "db": -9.0, "gears": [6.0, 10.5, 16.0, 23.0]},
	"v8_muscle": {"rec": [748.0, 3800.0], "idle": 680.0, "top": 5200.0, "db": -4.0, "gears": [6.5, 11.5, 18.0, 26.0]},
	"v12": {"rec": [1100.0, 6200.0], "idle": 1000.0, "top": 8000.0, "db": -5.0, "gears": [6.5, 11.0, 16.0, 23.0]},
	"diesel4": {"rec": [858.0, 2800.0], "idle": 780.0, "top": 3400.0, "db": -8.0, "gears": [4.0, 7.5, 12.0, 18.0]},
	"diesel6": {"rec": [660.0, 1900.0], "idle": 600.0, "top": 2300.0, "db": -5.0, "gears": [2.5, 4.5, 7.0, 10.5, 16.0]},
}

static var _streams: Dictionary = {}

var rpm: float = 0.0
var gear: int = 0
var engine_load: float = 0.0

var _t: Dictionary
var _shift_at: float = 0.95   ## przy jakiej części obrotów kierowca zmienia bieg (narwany kręci do końca)
var _tone: float = 1.0        ## drobna różnica wysokości między egzemplarzami
var _v: float = -1.0
var _acc: float = 0.0
var _low: AudioStreamPlayer3D
var _high: AudioStreamPlayer3D


func setup(type: String, aggr: float, seed_id: int) -> void:
	_t = TYPES[type]
	_shift_at = lerpf(0.68, 1.0, aggr)
	_tone = 1.0 + float(seed_id * 37 % 11 - 5) * 0.008
	rpm = _t["idle"]
	_low = _player(type, "low")
	_high = _player(type, "high")


func _player(type: String, part: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _loop(DIR % [type, part])
	p.unit_size = 6.0
	p.max_distance = MAX_DISTANCE
	p.volume_db = -60.0
	add_child(p)
	if p.stream != null:
		p.play(randf() * 4.0)
	return p


static func _loop(path: String) -> AudioStream:
	if not _streams.has(path):
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if s is AudioStreamWAV:
			s = s.duplicate()
			var wav := s as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		_streams[path] = s
	return _streams[path]


func tick(delta: float, speed: float) -> void:
	if delta <= 0.0:
		return
	var v: float = absf(speed)
	if _v < 0.0:
		_v = v  # silnik właśnie stał się słyszalny - od razu właściwy bieg i obroty
		while gear < _t["gears"].size() - 1 and v > float(_t["gears"][gear]) * _shift_at:
			gear += 1
		rpm = maxf(_t["idle"], float(_t["top"]) * v / float(_t["gears"][gear]))
	_acc = lerpf(_acc, clampf((v - _v) / delta, -12.0, 8.0), 1.0 - exp(-delta * 6.0))
	_v = v
	var gears: Array = _t["gears"]
	var idle: float = _t["idle"]
	var top: float = _t["top"]
	if gear < gears.size() - 1 and v > float(gears[gear]) * _shift_at:
		gear += 1
	elif gear > 0 and v < float(gears[gear - 1]) * _shift_at * 0.55:
		gear -= 1
	var want: float = clampf(_acc / 2.4 + (0.2 if v > 1.0 else 0.0), 0.0, 1.0)
	engine_load = lerpf(engine_load, want, 1.0 - exp(-delta * 7.0))
	var target: float = maxf(idle, top * v / float(gears[gear]))
	if gear == 0:  # ruszanie: sprzęgło się ślizga, silnik wkręca się przed autem
		target = maxf(target, idle + (top - idle) * 0.28 * engine_load)
	target = minf(target, top * 1.08)
	rpm = lerpf(rpm, target, 1.0 - exp(-delta * (9.0 if target > rpm else 6.0)))

	var r0: float = _t["rec"][0]
	var r1: float = _t["rec"][1]
	var mix: float = clampf(inverse_lerp(r1 * 0.36, r1 * 0.68, rpm), 0.0, 1.0)
	var db: float = float(_t["db"]) + lerpf(-8.0, 0.0, engine_load) + 3.0 * clampf(inverse_lerp(idle, top, rpm), 0.0, 1.0)
	_low.pitch_scale = pow(rpm / r0, PITCH_LOW) * _tone
	_high.pitch_scale = pow(rpm / r1, PITCH_HIGH) * _tone
	_low.volume_db = db + linear_to_db(maxf(cos(mix * PI * 0.5), 0.001))
	_high.volume_db = db + linear_to_db(maxf(sin(mix * PI * 0.5), 0.001))
