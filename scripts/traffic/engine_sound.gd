class_name EngineSound
extends Node3D
## Silnik auta NPC (muscle cary i supersamochód mają pełny EngineBank): dwie zapętlone próbki (niskie i wysokie obroty, `tools/audio/engine_sfx.sh`
## i `engine_loops.py`) płynnie przenikane i strojone do aktualnych obrotów.
##
## OBROTY liczymy z prędkości i biegu (skrzynia: `gears`): rosną przy przyspieszaniu, spadają przy
## zwalnianiu, po zmianie biegu w górę opadają. OBCIĄŻENIE (z przyspieszenia) robi głośność: pod gazem
## silnik ryczy, przy hamowaniu cichnie. Działa z samej prędkości, więc tak samo u hosta i klientów.

const DIR: String = "res://assets/audio/engines/%s_%s.wav"
const MAX_DISTANCE: float = 48.0
const AIR: String = "res://assets/audio/van/brake_hiss.ogg"  ## sapanie ciężarówek ("air")
## Wysokość dźwięku rośnie wolniej niż obroty: nagranie przyspieszone 3x brzmi jak kosiarka, a spowolnione
## 4x jak bełkot. Resztę wrażenia robi przejście na drugie nagranie.
const PITCH_LOW: float = 0.55
const PITCH_HIGH: float = 0.75
## Diesle mają własne "pitch" (oba nagrania to ten sam klekot, wysokie = 1,5x szybciej): ciężki silnik nie wyje.

## Zwykłe auta są ciche, sportowe wyraźnie głośniejsze, ciężarówki dudnią i sapią.
## typ -> obroty nagrań [niskie, wysokie] (umowne: na słuch, nagranie nie ma obrotomierza), jałowe, zmiana biegu,
## głośność [dB], biegi = prędkość [m/s] przy obrotach zmiany.
const TYPES: Dictionary = {
	"i3": {"rec": [935.0, 4200.0], "idle": 850.0, "top": 5200.0, "db": -17.0, "gears": [4.5, 8.0, 12.5, 18.0]},
	"i4": {"rec": [880.0, 4000.0], "idle": 800.0, "top": 4800.0, "db": -17.0, "gears": [5.0, 9.0, 14.0, 20.0]},
	"i4_sport": {"rec": [990.0, 5000.0], "idle": 900.0, "top": 6200.0, "db": -6.0, "gears": [5.5, 9.5, 14.5, 21.0]},
	"boxer4": {"rec": [935.0, 3600.0], "idle": 850.0, "top": 4300.0, "db": -14.0, "gears": [4.5, 8.5, 14.0, 21.0]},
	"misfire": {"rec": [825.0, 3400.0], "idle": 750.0, "top": 4200.0, "db": -11.0, "gears": [5.0, 9.5, 15.0, 22.0]},
	"v6": {"rec": [792.0, 4000.0], "idle": 720.0, "top": 4800.0, "db": -16.0, "gears": [5.5, 10.0, 15.5, 22.0]},
	"turbo6": {"rec": [990.0, 5200.0], "idle": 900.0, "top": 6600.0, "db": -3.0, "gears": [6.0, 10.5, 15.5, 22.0]},
	"v8": {"rec": [715.0, 3600.0], "idle": 650.0, "top": 4600.0, "db": -12.0, "gears": [6.0, 10.5, 16.0, 23.0]},
	"v8_muscle": {"bank": "v8", "idle": 760.0, "top": 5200.0, "db": 0.0, "gears": [6.5, 11.5, 18.0, 26.0]},
	"v10": {"bank": "v10", "idle": 1050.0, "top": 8400.0, "db": -1.0, "gears": [6.5, 11.0, 16.0, 23.0]},
	"diesel4": {"rec": [858.0, 2110.0], "pitch": 0.45, "idle": 780.0, "top": 3400.0, "db": -14.0, "gears": [4.0, 7.5, 12.0, 18.0]},
	"diesel6": {"rec": [660.0, 1820.0], "pitch": 0.4, "air": true, "idle": 600.0, "top": 2300.0, "db": -5.0, "gears": [2.5, 4.5, 7.0, 10.5, 16.0]},
}

static var _streams: Dictionary = {}

var rpm: float = 0.0
var gear: int = 0
var engine_load: float = 0.0
var quiet: float = 0.0        ## tyle jeszcze kręci rozrusznik i silnika nie słychać [s]

var _t: Dictionary
var _shift_at: float = 0.95   ## przy jakiej części obrotów kierowca zmienia bieg (narwany kręci do końca)
var _tone: float = 1.0        ## drobna różnica wysokości między egzemplarzami
var _v: float = -1.0
var _acc: float = 0.0
var _bank: EngineBank             ## muscle cary i supersamochód: pełny silnik zamiast dwóch nagrań ("bank")
var _low: AudioStreamPlayer3D
var _high: AudioStreamPlayer3D
var _air: AudioStreamPlayer3D   ## tylko ciężarówki: syk przy zmianie biegu, puszczeniu gazu i zatrzymaniu
var _air_wait: float = 0.0
var _pressure: float = 0.0      ## doładowanie: zbiera się pod gazem, ucieka z sykiem
var _was_moving: bool = false


func setup(type: String, aggr: float, seed_id: int) -> void:
	_t = TYPES[type]
	_shift_at = lerpf(0.68, 1.0, aggr)
	_tone = 1.0 + float(seed_id * 37 % 11 - 5) * 0.008
	rpm = _t["idle"]
	if _t.has("bank"):
		_bank = EngineBank.new(_t["bank"])
		_low = _speaker(_bank.stream)
	else:
		_low = _speaker(_loop(DIR % [type, "low"]))
		_high = _speaker(_loop(DIR % [type, "high"]))
	if _t.get("air", false):
		_air = AudioStreamPlayer3D.new()
		_air.stream = load(AIR)
		_air.unit_size = 6.0
		_air.max_distance = MAX_DISTANCE
		add_child(_air)


func _speaker(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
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
	quiet = maxf(0.0, quiet - delta)
	var v: float = absf(speed)
	if _v < 0.0:
		_v = v  # silnik właśnie stał się słyszalny - od razu właściwy bieg i obroty
		while gear < _t["gears"].size() - 1 and v > float(_t["gears"][gear]) * _shift_at:
			gear += 1
		rpm = maxf(_t["idle"], float(_t["top"]) * v / float(_t["gears"][gear]))
	_acc = lerpf(_acc, clampf((v - _v) / delta, -12.0, 8.0), 1.0 - exp(-delta * 6.0))
	_v = v
	var gears: Array = _t["gears"]
	var old_gear: int = gear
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

	if _air != null:
		_breathe(delta, v, gear > old_gear)

	if _bank != null:
		_low.pitch_scale = _bank.blend(rpm, engine_load) * _tone
		_low.volume_db = (-60.0 if quiet > 0.0 else 0.0) + float(_t["db"]) + lerpf(-7.0, 0.0, engine_load) + 3.0 * clampf(inverse_lerp(idle, top, rpm), 0.0, 1.0)
		return
	var r0: float = _t["rec"][0]
	var r1: float = _t["rec"][1]
	var mix: float = clampf(inverse_lerp(r1 * 0.36, r1 * 0.68, rpm), 0.0, 1.0)
	var db: float = (-60.0 if quiet > 0.0 else 0.0) + float(_t["db"]) + lerpf(-8.0, 0.0, engine_load) + 3.0 * clampf(inverse_lerp(idle, top, rpm), 0.0, 1.0)
	_low.pitch_scale = pow(rpm / r0, float(_t.get("pitch", PITCH_LOW))) * _tone
	_high.pitch_scale = pow(rpm / r1, float(_t.get("pitch", PITCH_HIGH))) * _tone
	_low.volume_db = db + linear_to_db(maxf(cos(mix * PI * 0.5), 0.001))
	_high.volume_db = db + linear_to_db(maxf(sin(mix * PI * 0.5), 0.001))


## Ciężarówka sapie: krótko przy zmianie biegu, dłużej po puszczeniu gazu, a najmocniej po zatrzymaniu.
func _breathe(delta: float, v: float, shifted: bool) -> void:
	_air_wait -= delta
	_pressure = clampf(_pressure + (engine_load - 0.4) * delta, 0.0, 1.0)
	if v > 2.5:
		_was_moving = true
	if _was_moving and v < 0.3:
		_was_moving = false
		_hiss(0.95, -4.0)
	elif shifted and _air_wait <= 0.0:
		_hiss(1.7, -11.0)
	elif _pressure > 0.3 and engine_load < 0.25 and _air_wait <= 0.0:
		_pressure = 0.0
		_hiss(1.3, -8.0)


func _hiss(pitch: float, db: float) -> void:
	_air_wait = 1.2
	_air.pitch_scale = pitch * _tone * randf_range(0.94, 1.06)
	_air.volume_db = db
	_air.play()
