class_name VanSound
extends Node3D
## Wszystkie dźwięki dostawczaka. Liczone u każdego gracza osobno z replikowanego stanu auta
## (prędkość, gaz, ręczny, poślizg), więc brzmi tak samo u wszystkich. Uderzenia i wyboje
## zgłasza host (impact).
##
## SILNIK: trzy pętle (jałowa, średnia, wysoka) o zmierzonych obrotach (REC), strojone do obrotów
## z prędkości i biegu. Pod gazem gra nagranie jasne, bez gazu przytłumione ("_coast").
## Ciężki diesel jak w ciężarówce: wolne obroty (620-2150), po każdej zmianie biegu sapnięcie powietrza.
## SKRZYNIA: 5 biegów. W górę: gaz schodzi, stuk, sapnięcie, obroty spadają. W dół: przy hamowaniu z międzygazem,
## a po wciśnięciu gazu przy niskich obrotach (kickdown) od razu.
## OPONY: pisk na granicy przyczepności w zakręcie, niskie tarcie zablokowanych kół i jazdy bokiem,
## na trawie i ziemi zamiast pisku chrzęst.
##
## GŁOŚNOŚĆ: pliki są wyrównane do jednej głośności słyszanej (tools/audio/van_process.py), więc
## proporcje ustawia tylko MIX. Żeby nie męczyły: jazda stałym tempem po chwili cichnie (CALM_DB),
## długi pisk opon też (SQUEAL_TIRED_DB), a pojedyncze dźwięki mają przerwy i losową wysokość.

const DIR: String = "res://assets/audio/van/%s.wav"
## Obroty nagrań (wypisuje je van_process.py).
const REC: Dictionary = {"idle": 766.0, "mid": 991.0, "high": 1656.0}
const IDLE_RPM: float = 620.0
const REDLINE: float = 2150.0
const SHIFT_RPM: float = 2000.0      ## zmiana w górę przy pełnym gazie
const DOWN_RPM: float = 830.0        ## redukcja przy zwalnianiu
const KICKDOWN_RPM: float = 980.0
## Prędkość na końcu każdego biegu jako część prędkości maksymalnej auta. Piątka jest długa:
## przy pełnej prędkości silnik mruczy na 1600 obr/min, a nie wyje.
const GEARS: Array[float] = [0.2, 0.36, 0.55, 0.78, 1.35]
const SHIFT_TIME: float = 0.34
const SHIFT_GAP: float = 0.9         ## najkrótsza przerwa między zmianami [s]
const START_TIME: float = 1.6        ## rozruch, zanim wejdą pętle silnika

## Głośności [dB]. Pliki pętli mają -16 dB, pojedyncze -12 dB (LUFS). Zmierzone na nagraniu z gry
## (kamera zza auta): bieg jałowy ok. -36, pełny gaz -28, stałe tempo -32, tło miasta -40.
const MIX: Dictionary = {
	"engine": -1.0, "road_roll": -11.0, "brake_rub": -15.0,
	"tire_squeal": 0.0, "tire_scrub": -1.0, "tire_dirt": -2.0,
	"engine_start": -9.0, "engine_stop": -11.0, "shift_up": -10.0, "shift_down": -11.0, "blowoff": -10.0,
	"air_shift": -3.0, "air_stop": -9.0,
	"brake_squeak": -15.0, "handbrake_on": -11.0, "handbrake_off": -14.0, "tire_chirp": -11.0,
	"body_bump": -8.0, "crash_light": -4.0, "crash_hard": -2.0,
	"cab": -4.0, "tailgate": -3.0,
}
const CALM_DB: float = -4.5          ## o tyle cichnie silnik przy jeździe stałym tempem
const SQUEAL_TIRED_DB: float = -6.0  ## o tyle cichnie pisk, który trwa dłużej niż ~1,5 s
const UNIT: float = 12.0             ## do tylu metrów pełna głośność (kamera zza auta jest ~10 m dalej)
const MAX_DISTANCE: float = 85.0
## Wydechy z warsztatu: wysokość dźwięku (kominy dudnią niżej, dysze wyżej). Głośność: engine_volume_db.
const EXHAUST_TONE: Array[float] = [1.0, 0.97, 0.9, 1.05]

var van: Van
var rpm: float = 0.0
var gear: int = 0                    ## -1 wsteczny, 0..4 do przodu
var engine_load: float = 0.0
var shifts_up: int = 0               ## liczniki do testów
var shifts_down: int = 0

var _loops: Dictionary = {}          ## nazwa -> AudioStreamPlayer3D
var _hits: Dictionary = {}           ## nazwa -> AudioStreamPlayer3D
var _on: bool = false
var _level: float = 0.0
var _start_left: float = 0.0
var _shift_left: float = 0.0
var _shift_wait: float = 0.0
var _sigh_left: float = 0.0           ## za ile sapnie po zmianie biegu
var _sigh_db: float = 0.0
var _speed: float = 0.0
var _accel: float = 0.0
var _throttle: float = 0.0
var _press_age: float = 9.0          ## ile temu wciśnięto gaz (kickdown)
var _calm: float = 0.0
var _boosting: float = 0.0           ## doładowanie turbo 0..1
var _squeal: float = 0.0
var _scrub: float = 0.0
var _squeal_age: float = 0.0
var _peak: float = 0.0
var _hb: bool = false
var _hb_wait: float = 0.0
var _bump_wait: float = 0.0
var _seats: PackedInt32Array
var _door: bool = false
var _wobble: float = 0.0


func setup(owner_van: Van) -> void:
	van = owner_van
	_seats = van.net_seats.duplicate()
	var s: float = Van.S
	var front := Vector3(0, 0.6, 1.2) * s
	for part: String in ["engine_idle", "engine_mid", "engine_high", "engine_mid_coast", "engine_high_coast"]:
		_add_loop(part, front)
	_add_loop("road_roll", Vector3(0, 0.2, 0) * s)
	_add_loop("brake_rub", Vector3(0, 0.3, 0.4) * s)
	for part: String in ["tire_squeal", "tire_scrub", "tire_dirt"]:
		_add_loop(part, Vector3(0, 0.1, -0.4) * s)
	for part: String in ["engine_start", "engine_stop", "blowoff"]:
		_add_hit(part, [part], front)
	_add_hit("air_shift", ["air_shift_a", "air_shift_b"], Vector3(0, 0.35, 0.4) * s)
	_add_hit("air_stop", ["air_stop"], Vector3(0, 0.3, 0) * s)
	_add_hit("shift_up", ["shift_up_a", "shift_up_b"], Vector3(0, 0.5, 0.7) * s)
	_add_hit("shift_down", ["shift_down_a", "shift_up_b"], Vector3(0, 0.5, 0.7) * s)
	for part: String in ["brake_squeak", "tire_chirp"]:
		_add_hit(part, [part], Vector3(0, 0.2, -0.3) * s)
	for part: String in ["handbrake_on", "handbrake_off"]:
		_add_hit(part, [part], Vector3(0, 0.7, 0.6) * s)
	_add_hit("body_bump", ["body_bump_a", "body_bump_b"], Vector3(0, 0.5, -0.5) * s)
	_add_hit("crash_light", ["crash_light"], Vector3(0, 0.6, 0.8) * s)
	_add_hit("crash_hard", ["crash_hard"], Vector3(0, 0.6, 0.8) * s)
	for part: String in ["cab_enter", "cab_exit"]:
		_add_ogg(part, "cab", Vector3(0.7, 0.8, 0.9) * s)
	_add_ogg("door_slam", "tailgate", Vector3(0, 0.6, -1.6) * s)


func _player(at: Vector3, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = at
	p.unit_size = UNIT
	p.max_distance = MAX_DISTANCE
	_set_db(p, db)
	return p


## max_db = volume_db: bliżej niż UNIT nie robi się głośniej. Bez tego przy kamerze z przodu auta
## Godot dobija każdą warstwę do wspólnego limitu i proporcje miksu znikają.
func _set_db(p: AudioStreamPlayer3D, db: float) -> void:
	p.volume_db = db
	p.max_db = db


func _add_loop(part: String, at: Vector3) -> void:
	var p := _player(at, -80.0)
	if ResourceLoader.exists(DIR % part):
		var wav := (load(DIR % part) as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		wav.set_path_cache(DIR % part)  # po ścieżce ustawienia rozpoznają grupę głośności "Pojazdy"
		p.stream = wav
	add_child(p)
	_loops[part] = p


func _add_hit(key: String, files: Array, at: Vector3) -> void:
	var p := _player(at, MIX[key])
	var list: Array[AudioStream] = []
	for f: String in files:
		if ResourceLoader.exists(DIR % f):
			list.append(load(DIR % f))
	p.set_meta("list", list)
	if not list.is_empty():
		p.stream = list[0]
	p.max_polyphony = 2
	add_child(p)
	_hits[key] = p


func _add_ogg(part: String, mix: String, at: Vector3) -> void:
	var p := _player(at, MIX[mix])
	var path: String = "res://assets/audio/van/%s.ogg" % part
	if ResourceLoader.exists(path):
		p.stream = load(path)
	add_child(p)
	_hits[part] = p


func _hit(key: String, extra_db: float = 0.0, pitch: float = 1.0) -> void:
	var p := _hits.get(key) as AudioStreamPlayer3D
	if p == null or p.stream == null:
		return
	if p.has_meta("list"):
		var list: Array = p.get_meta("list")
		p.stream = list[randi() % list.size()]
		_set_db(p, float(MIX[key]) + extra_db)
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()


## Uderzenie albo wybój (od hosta): siła = skok prędkości [m/s].
func impact(crash: bool, strength: float) -> void:
	if crash:
		if strength > 5.0:
			_hit("crash_hard", clampf((strength - 9.0) * 0.6, -4.0, 2.0))
		else:
			_hit("crash_light", clampf((strength - 4.0) * 2.5, -8.0, 2.0))
	elif _bump_wait <= 0.0:
		_bump_wait = 0.35
		_hit("body_bump", clampf((strength - 2.5) * 4.0, -8.0, 3.0))


func _process(delta: float) -> void:
	if van == null or delta <= 0.0:
		return
	var v: float = absf(van.net_speed)
	_accel = lerpf(_accel, clampf((v - _speed) / delta, -14.0, 12.0), 1.0 - exp(-delta * 7.0))
	_speed = v
	_bump_wait -= delta
	_hb_wait -= delta
	_wobble += delta
	_doors()
	_ignition(delta)
	_gearbox(delta, v)
	_engine(delta, v)
	_brakes(delta, v)
	_tires(delta, v)


# --- Drzwi, zapłon --------------------------------------------------------------------------

func _doors() -> void:
	for i in mini(van.net_seats.size(), _seats.size()):
		if van.net_seats[i] != _seats[i]:
			var part: String = "cab_enter" if van.net_seats[i] != 0 else "cab_exit"
			var p := _hits[part] as AudioStreamPlayer3D
			p.position.x = absf(p.position.x) * (1.0 if i == Van.SEAT_DRIVER else -1.0)
			_hit(part)
	_seats = van.net_seats.duplicate()
	if van.net_door_open != _door:
		_door = van.net_door_open
		_hit("door_slam", 0.0, 0.85 if _door else 1.0)


func _ignition(delta: float) -> void:
	var want: bool = van.driver_id() != 0
	if want and not _on:
		_on = true
		_start_left = START_TIME
		rpm = 0.0
		_hit("engine_start")
	elif not want and _on:
		_on = false
		(_hits["engine_start"] as AudioStreamPlayer3D).stop()
		if _level > 0.3:
			_hit("engine_stop", 0.0, 0.75)
	if _on and _speed > 1.5:
		_start_left = minf(_start_left, 0.15)  # już jedzie - nie ma co dalej kręcić rozrusznikiem
	_start_left = maxf(0.0, _start_left - delta)
	var running: bool = _on and _start_left <= 0.0
	_level = move_toward(_level, 1.0 if running else 0.0, delta * (3.5 if running else 4.0))


# --- Skrzynia biegów ------------------------------------------------------------------------

func _gear_rpm(g: int, v: float) -> float:
	if g < 0:
		return 1900.0 * v / maxf(van.reverse_speed_kmh / 3.6, 0.1)
	return REDLINE * v / (GEARS[g] * van.max_speed_kmh / 3.6)


func _gearbox(delta: float, v: float) -> void:
	var gas: float = absf(van.net_throttle) if van.net_throttle * van.net_speed >= -0.5 else 0.0
	if gas > 0.6 and _throttle <= 0.6:
		_press_age = 0.0
	_press_age += delta
	_throttle = gas
	_shift_left = maxf(0.0, _shift_left - delta)
	_shift_wait = maxf(0.0, _shift_wait - delta)
	if _sigh_left > 0.0:
		_sigh_left -= delta
		if _sigh_left <= 0.0:
			_hit("air_shift", _sigh_db, randf_range(0.88, 1.08))
	if van.net_speed < -0.4:
		if gear != -1:
			_change(-1)
		return
	if gear < 0:
		if van.net_speed > 0.2 or (v < 0.3 and van.net_throttle > 0.05):
			_change(0)
		return
	if v < 0.8:
		gear = 0  # na postoju jedynka wchodzi po cichu
		return
	if _shift_wait > 0.0:
		return
	var now: float = _gear_rpm(gear, v)
	# Spokojna jazda zmienia wcześniej, pełny gaz kręci do końca.
	if gear < GEARS.size() - 1 and now > lerpf(1450.0, SHIFT_RPM, gas) and _accel > -0.5:
		_change(gear + 1)
	elif gear > 0 and now < DOWN_RPM:
		# Przy mocnym hamowaniu przeskakuje biegi, żeby trafić w sensowne obroty jedną zmianą.
		var to: int = gear - 1
		while to > 0 and _gear_rpm(to, v) < 980.0:
			to -= 1
		_change(to)
	elif gear > 0 and _press_age < 0.35 and now < KICKDOWN_RPM and _gear_rpm(gear - 1, v) < 1900.0:
		_change(gear - 1)


func _change(to: int) -> void:
	var up: bool = to > gear and gear >= 0
	var quiet: bool = _level < 0.5
	gear = to
	_shift_left = SHIFT_TIME
	_shift_wait = SHIFT_GAP
	_sigh_left = 0.0
	_calm = 0.0
	if quiet:
		return
	if up:
		shifts_up += 1
		_hit("shift_up")
		_sigh_left = 0.13        # powietrze schodzi tuż po stuku
		_sigh_db = lerpf(-6.0, 0.0, clampf(inverse_lerp(1100.0, SHIFT_RPM, rpm), 0.0, 1.0))
		if _boosting > 0.55:
			_hit("blowoff", lerpf(-5.0, 0.0, _boosting))
		_boosting = 0.0
	else:
		shifts_down += 1
		# Redukcje przy hamowaniu do zera lecą jedna po drugiej - te najniższe są ledwo słyszalne.
		_hit("shift_down", -6.0 if gear <= 0 else 0.0)
		if gear > 0:
			_sigh_left = 0.16
			_sigh_db = -5.0


# --- Silnik ---------------------------------------------------------------------------------

func _engine(delta: float, v: float) -> void:
	var shifting: bool = _shift_left > 0.0
	var target: float = maxf(IDLE_RPM, _gear_rpm(gear, v))
	if gear <= 0 and v < 5.0:   # ruszanie: sprzęgło się ślizga, silnik wkręca się przed autem
		target = maxf(target, IDLE_RPM + 750.0 * _throttle * (1.0 - v / 7.0))
	if van.net_handbrake and v > 2.0:   # na ręcznym sprzęgło jest wciśnięte
		target = lerpf(IDLE_RPM, 1900.0, _throttle)
	target = minf(target, REDLINE * 1.05)
	var want: float = _throttle
	if shifting:
		# W górę: gaz zdjęty. W dół: krótki międzygaz, żeby obroty trafiły w niższy bieg.
		want = 0.0 if target < rpm else 0.45
	engine_load = lerpf(engine_load, want, 1.0 - exp(-delta * (14.0 if shifting else 7.0)))
	rpm = lerpf(rpm, target, 1.0 - exp(-delta * (9.0 if target > rpm else 7.0)))

	# Turbo (ulepszenie silnika "Turbo") zbiera się pod gazem i schodzi z sykiem przy zmianie biegu.
	var turbo: bool = Company.equipped_level("engine") >= 2
	_boosting = move_toward(_boosting, 1.0 if turbo and engine_load > 0.7 and rpm > 1050.0 else 0.0, delta * 0.7)

	# Jazda stałym tempem: po ~3 s silnik schodzi w tło, każda zmiana gazu go przywraca.
	var steady: bool = absf(_accel) < 0.7 and v > 4.0 and not van.net_boost
	_calm = move_toward(_calm, 1.0 if steady else 0.0, delta * (0.3 if steady else 1.5))

	var tone: float = EXHAUST_TONE[clampi(Company.equipped_level("exhaust"), 0, EXHAUST_TONE.size() - 1)]
	var louder: float = (van.engine_volume_db + 4.0) * 0.6   # wydechy i kompresor z warsztatu (seryjnie 0)
	var db: float = float(MIX["engine"]) + louder + CALM_DB * _calm + lerpf(-6.0, 0.0, engine_load) \
			+ 2.0 * clampf(inverse_lerp(850.0, REDLINE, rpm), 0.0, 1.0) + (1.5 if van.net_boost else 0.0)
	var low: float = 1.0 - smoothstep(720.0, 980.0, rpm)
	var high: float = smoothstep(1200.0, 1650.0, rpm)
	var mid: float = clampf(1.0 - low - high, 0.0, 1.0)
	var on: float = sqrt(clampf(engine_load, 0.0, 1.0))
	var off: float = sqrt(1.0 - clampf(engine_load, 0.0, 1.0))
	_loop("engine_idle", _level * sqrt(low), db, pow(rpm / REC["idle"], 0.85) * tone)
	_loop("engine_mid", _level * sqrt(mid) * on, db, rpm / REC["mid"] * tone)
	_loop("engine_mid_coast", _level * sqrt(mid) * off, db, rpm / REC["mid"] * tone)
	_loop("engine_high", _level * sqrt(high) * on, db, rpm / REC["high"] * tone)
	_loop("engine_high_coast", _level * sqrt(high) * off, db, rpm / REC["high"] * tone)
	_loop("road_roll", pow(clampf(inverse_lerp(3.0, 24.0, v), 0.0, 1.0), 1.3), MIX["road_roll"], lerpf(0.8, 1.15, clampf(v / 25.0, 0.0, 1.0)))


func _loop(part: String, gain: float, db: float, pitch: float = 1.0) -> void:
	var p := _loops[part] as AudioStreamPlayer3D
	if p.stream == null:
		return
	if gain < 0.004:
		if p.playing:
			p.stop()
		return
	_set_db(p, db + linear_to_db(gain))
	p.pitch_scale = clampf(pitch, 0.3, 2.5)
	if not p.playing:
		p.play(randf() * p.stream.get_length() * 0.9)


# --- Hamulce i ręczny -----------------------------------------------------------------------

func _brakes(_delta: float, v: float) -> void:
	var braking: bool = van.driver_id() != 0 and van.net_throttle * van.net_speed < -0.05
	# Klocki słychać dopiero przy małej prędkości (wyżej zagłusza je jazda).
	var rub: float = clampf(-_accel / 6.0, 0.0, 1.0) * smoothstep(0.4, 2.5, v) * (1.0 - smoothstep(9.0, 16.0, v)) if braking else 0.0
	_loop("brake_rub", rub, MIX["brake_rub"], lerpf(0.85, 1.1, clampf(v / 12.0, 0.0, 1.0)))
	_peak = maxf(_peak, v)
	if v < 0.8 and _peak > 6.0:
		if van.driver_id() != 0:
			_hit("air_stop", randf_range(-3.0, 0.0), randf_range(0.92, 1.05))
		if braking and randf() < 0.25:   # pisk klocków tylko czasem - inaczej po godzinie masz dość
			_hit("brake_squeak", randf_range(-5.0, -1.0), randf_range(0.8, 0.95))
		_peak = 0.0
	if van.net_handbrake != _hb:
		_hb = van.net_handbrake
		if _hb_wait <= 0.0:
			_hit("handbrake_on" if _hb else "handbrake_off")
			_hb_wait = 0.25


# --- Opony ----------------------------------------------------------------------------------

func _tires(delta: float, v: float) -> void:
	var k: float = 1.0 - exp(-delta * 9.0)
	_squeal = lerpf(_squeal, van.net_skid.x, k)
	_scrub = lerpf(_scrub, van.net_skid.y, k)
	var loose: bool = van.net_skid.z > 0.5
	_squeal_age = _squeal_age + delta if _squeal > 0.25 else maxf(0.0, _squeal_age - delta * 1.5)
	var tired: float = SQUEAL_TIRED_DB * smoothstep(1.2, 3.0, _squeal_age)
	var tire: int = Company.equipped_level("tires")
	var tone: float = [1.0, 1.08, 0.86, 1.0][clampi(tire, 0, 3)]
	# Lekkie pływanie wysokości, jak guma szukająca przyczepności.
	var pitch: float = tone * (0.9 + 0.14 * _squeal + 0.03 * sin(_wobble * 7.3) + 0.02 * sin(_wobble * 17.0))
	_loop("tire_squeal", 0.0 if loose else _squeal, float(MIX["tire_squeal"]) + tired, pitch)
	_loop("tire_scrub", 0.0 if loose else _scrub, MIX["tire_scrub"], tone * lerpf(0.75, 1.1, clampf(v / 18.0, 0.0, 1.0)))
	_loop("tire_dirt", maxf(_squeal * 0.6, _scrub) if loose else 0.0, MIX["tire_dirt"], lerpf(0.85, 1.1, clampf(v / 18.0, 0.0, 1.0)))
	# Pisk przy ostrym ruszaniu - tylko z mocniejszym silnikiem albo na nitro.
	if v < 1.2 and _press_age < 0.05 and _on and not loose and Company.equipped_level("engine") >= 1:
		_hit("tire_chirp")
