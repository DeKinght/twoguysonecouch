class_name VanSound
extends Node3D
## Wszystkie dźwięki dostawczaka. Liczone u każdego gracza osobno z replikowanego stanu auta
## (prędkość, gaz, ręczny, poślizg), więc brzmi tak samo u wszystkich. Uderzenia i wyboje
## zgłasza host (impact).
##
## SILNIK: jedno V8 z syntezy (tools/audio/van_engine.py): BANDS zakresów obrotów, każdy pod gazem i bez gazu. Wszystkie lecą w jednym
## AudioStreamSynchronized, w zgodnej fazie co do próbki; wysokość = obroty / REF, a zakresy tylko przenikają się głośnością.
## SKRZYNIA: 4 biegi (przy pięciu na starcie stukało co pół sekundy). Zmianę słychać z samego silnika: gaz schodzi, obroty opadają na luzie, bieg wchodzi z głuchym „tup”, auto lekko
## szarpie i silnik ciągnie dalej od niższych obrotów. W dół: krótka przygazówka, żeby obroty trafiły w niższy bieg.
## OPONY: pisk na granicy przyczepności w zakręcie, niskie tarcie zablokowanych kół i jazdy bokiem,
## na trawie i ziemi zamiast pisku chrzęst.
##
## GŁOŚNOŚĆ: pliki są wyrównane do jednej głośności słyszanej (tools/audio/van_process.py), więc
## proporcje ustawia tylko MIX. Żeby nie męczyły: jazda stałym tempem po chwili cichnie (CALM_DB),
## długi pisk opon też (SQUEAL_TIRED_DB), a pojedyncze dźwięki mają przerwy i losową wysokość.

const DIR: String = "res://assets/audio/van/%s.wav"
## Obroty, przy których policzono zakresy, i obroty, z jakimi zapisano wszystkie pliki (van_engine.py: RPMS, REF).
const BANDS: Array[float] = [700.0, 1050.0, 1500.0, 2100.0, 2900.0, 3900.0]
const REF: float = 1500.0
const IDLE_RPM: float = 700.0
const REDLINE: float = 3900.0
const SHIFT_RPM: float = 3450.0      ## zmiana w górę przy pełnym gazie
const CALM_SHIFT_RPM: float = 2150.0 ## i przy lekkim
const DOWN_RPM: float = 1250.0       ## redukcja przy zwalnianiu
const KICKDOWN_RPM: float = 1900.0
## Prędkość na końcu każdego biegu jako część prędkości maksymalnej auta. Czwórka jest długa:
## przy pełnej prędkości silnik mruczy na 2400 obr/min, a nie wyje.
const GEARS: Array[float] = [0.27, 0.50, 0.82, 1.60]
const CLUTCH_TIME: float = 0.30      ## tyle silnik jest odpięty od kół przy zmianie [s]
const SHIFT_GAP: float = 1.0         ## najkrótsza przerwa między zmianami [s]
const START_TIME: float = 0.80       ## rozrusznik, zanim silnik zaskoczy
const FLARE_RPM: float = 1750.0      ## tyle łapie w chwili zaskoczenia, zanim opadnie na jałowe
const JERK_RPM: float = 130.0        ## szarpnięcie napędu po zazębieniu biegu

## Głośności [dB]. Pliki pętli mają -16 dB, pojedyncze -12 dB (LUFS). Zmierzone na nagraniu z gry
## (kamera zza auta): bieg jałowy ok. -36, pełny gaz -28, stałe tempo -32, tło miasta -40.
const MIX: Dictionary = {
	"engine": 0.0, "road": -12.0, "whine": -21.0, "brake_rub": -15.0,
	"tire_squeal": 0.0, "tire_scrub": -1.0, "tire_dirt": -2.0,
	"starter": -9.0, "gear": -9.0,
	"air_stop": -9.0,
	"brake_squeak": -15.0, "handbrake_on": -11.0, "handbrake_off": -14.0, "tire_chirp": -11.0,
	"bump": -7.0, "crash_light": -4.0, "crash_hard": -2.0,
	"cab": -4.0, "tailgate": -3.0, "latch": -5.0,
}
const CALM_DB: float = -3.0          ## o tyle cichnie silnik przy jeździe stałym tempem
const SQUEAL_TIRED_DB: float = -6.0  ## o tyle cichnie pisk, który trwa dłużej niż ~1,5 s
const UNIT: float = 12.0             ## do tylu metrów pełna głośność (kamera zza auta jest ~10 m dalej)
const MAX_DISTANCE: float = 85.0
## Wydechy z warsztatu: wysokość dźwięku (kominy dudnią niżej, dysze wyżej). Głośność: engine_volume_db.
const EXHAUST_TONE: Array[float] = [1.0, 0.97, 0.9, 1.05]

var van: Van
var rpm: float = 0.0
var gear: int = 0                    ## -1 wsteczny, 0..3 do przodu
var engine_load: float = 0.0
var shifts_up: int = 0               ## liczniki do testów
var shifts_down: int = 0

var _loops: Dictionary = {}          ## nazwa -> AudioStreamPlayer3D
var _hits: Dictionary = {}           ## nazwa -> AudioStreamPlayer3D
var _on: bool = false
var _level: float = 0.0
var _start_left: float = 0.0
var _engine_player: AudioStreamPlayer3D
var _mix: AudioStreamSynchronized     ## zakresy po kolei: pod gazem, bez gazu, pod gazem...
var _clutch: float = 0.0              ## tyle jeszcze silnik kręci się na luzie [s]
var _jerk: float = 9.0                ## ile temu wszedł bieg
var _shift_wait: float = 0.0
var _speed: float = 0.0
var _accel: float = 0.0
var _throttle: float = 0.0
var _press_age: float = 9.0          ## ile temu wciśnięto gaz (kickdown)
var _calm: float = 0.0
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
	_add_engine(front)
	_add_loop("road", Vector3(0, 0.2, 0) * s)
	_add_loop("whine", Vector3(0, 0.3, 0.2) * s)
	_add_loop("brake_rub", Vector3(0, 0.3, 0.4) * s)
	for part: String in ["tire_squeal", "tire_scrub", "tire_dirt"]:
		_add_loop(part, Vector3(0, 0.1, -0.4) * s)
	_add_hit("starter", ["starter"], front)
	_add_hit("air_stop", ["air_stop"], Vector3(0, 0.3, 0) * s)
	_add_hit("gear", ["gear_a", "gear_b", "gear_c"], Vector3(0, 0.4, 0.5) * s)
	for part: String in ["brake_squeak", "tire_chirp"]:
		_add_hit(part, [part], Vector3(0, 0.2, -0.3) * s)
	for part: String in ["handbrake_on", "handbrake_off"]:
		_add_hit(part, [part], Vector3(0, 0.7, 0.6) * s)
	_add_hit("bump", ["bump_a", "bump_b", "bump_c"], Vector3(0, 0.5, -0.5) * s)
	_add_hit("crash_light", ["crash_light"], Vector3(0, 0.6, 0.8) * s)
	_add_hit("crash_hard", ["crash_hard"], Vector3(0, 0.6, 0.8) * s)
	for part: String in ["cab_enter", "cab_exit"]:
		_add_ogg(part, "cab", Vector3(0.7, 0.8, 0.9) * s)
	_add_ogg("door_slam", "tailgate", Vector3(0, 0.6, -1.6) * s)
	_add_hit("latch", ["bump_a", "bump_b"], Vector3(0, 0.9, -1.6) * s)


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


func _add_engine(at: Vector3) -> void:
	_mix = AudioStreamSynchronized.new()
	_mix.stream_count = BANDS.size() * 2
	for i in BANDS.size():
		for k in 2:
			var path: String = DIR % ("v8_%d%s" % [int(BANDS[i]), "_c" if k == 1 else ""])
			if ResourceLoader.exists(path):
				_mix.set_sync_stream(i * 2 + k, _looped(path))
			_mix.set_sync_stream_volume(i * 2 + k, -60.0)
	_mix.set_path_cache(DIR % "v8")        # po ścieżce ustawienia rozpoznają grupę głośności "Pojazdy"
	_engine_player = _player(at, -80.0)
	_engine_player.stream = _mix
	add_child(_engine_player)


static func _looped(path: String) -> AudioStreamWAV:
	var wav := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	return wav


func _add_loop(part: String, at: Vector3) -> void:
	var p := _player(at, -80.0)
	if ResourceLoader.exists(DIR % part):
		var wav: AudioStreamWAV = _looped(DIR % part)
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


## Zamek klapy: grzechot (coraz mocniejsze stuki) albo trzask, gdy puścił - samo otwieranie słychać z _doors.
func latch(popped: bool) -> void:
	if popped:
		_hit("latch", 3.0, 1.5)
		return
	for i in 7:
		get_tree().create_timer(i * 0.3).timeout.connect(_hit.bind("latch", -5.0 + i, 1.6 + 0.06 * i))


## Uderzenie albo wybój (od hosta): siła = skok prędkości [m/s].
func impact(crash: bool, strength: float) -> void:
	if crash:
		if strength > 5.0:
			_hit("crash_hard", clampf((strength - 9.0) * 0.6, -4.0, 2.0))
		else:
			_hit("crash_light", clampf((strength - 4.0) * 2.5, -8.0, 2.0))
	elif _bump_wait <= 0.0:
		_bump_wait = 0.35
		_hit("bump", clampf((strength - 2.5) * 4.0, -8.0, 3.0))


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
		_hit("starter")
	elif not want and _on:
		_on = false
		(_hits["starter"] as AudioStreamPlayer3D).stop()
	if _on and _speed > 1.5:
		_start_left = minf(_start_left, 0.15)  # już jedzie - nie ma co dalej kręcić rozrusznikiem
	var cranking: bool = _start_left > 0.0
	_start_left = maxf(0.0, _start_left - delta)
	var running: bool = _on and _start_left <= 0.0
	if cranking and running:              # zaskoczył: krótkie „wrum” i opada na jałowe
		rpm = FLARE_RPM
		engine_load = 0.8
	# Zgaszony dokręca się jeszcze parę obrotów, coraz wolniej i ciszej (_engine).
	_level = move_toward(_level, 1.0 if running else 0.0, delta * (12.0 if running else 1.7))


# --- Skrzynia biegów ------------------------------------------------------------------------

func _gear_rpm(g: int, v: float) -> float:
	if g < 0:
		return 2900.0 * v / maxf(van.reverse_speed_kmh / 3.6, 0.1)
	return REDLINE * v / (GEARS[g] * van.max_speed_kmh / 3.6)


func _gearbox(delta: float, v: float) -> void:
	var gas: float = absf(van.net_throttle) if van.net_throttle * van.net_speed >= -0.5 else 0.0
	if gas > 0.6 and _throttle <= 0.6:
		_press_age = 0.0
	_press_age += delta
	_throttle = gas
	_shift_wait = maxf(0.0, _shift_wait - delta)
	_jerk += delta
	if _clutch > 0.0:
		_clutch -= delta
		if _clutch <= 0.0:
			_jerk = 0.0
			_hit("gear", lerpf(-7.0, 0.0, clampf(inverse_lerp(1200.0, 3000.0, rpm), 0.0, 1.0)) + (-5.0 if _level < 0.5 else 0.0))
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
	if gear < GEARS.size() - 1 and now > lerpf(CALM_SHIFT_RPM, SHIFT_RPM, gas) and _accel > -0.5:
		_change(gear + 1)
	elif gear > 0 and now < DOWN_RPM:
		# Przy mocnym hamowaniu przeskakuje biegi, żeby trafić w sensowne obroty jedną zmianą.
		var to: int = gear - 1
		while to > 0 and _gear_rpm(to, v) < 1550.0:
			to -= 1
		_change(to)
	elif gear > 0 and _press_age < 0.35 and now < KICKDOWN_RPM and _gear_rpm(gear - 1, v) < 3300.0:
		_change(gear - 1)


func _change(to: int) -> void:
	if _level >= 0.5:
		if to > gear and gear >= 0:
			shifts_up += 1
		else:
			shifts_down += 1
	gear = to
	_clutch = CLUTCH_TIME
	_shift_wait = SHIFT_GAP
	_calm = 0.0


# --- Silnik ---------------------------------------------------------------------------------

func _engine(delta: float, v: float) -> void:
	var road: float = _gear_rpm(gear, v)       # obroty, które narzucają koła
	var target: float = maxf(IDLE_RPM, road)
	if gear <= 0 and v < 5.0:   # ruszanie: sprzęgło się ślizga, silnik wkręca się przed autem
		target = maxf(target, IDLE_RPM + 1250.0 * _throttle * (1.0 - v / 7.0))
	if van.net_handbrake and v > 2.0:   # na ręcznym sprzęgło jest wciśnięte
		target = lerpf(IDLE_RPM, 3300.0, _throttle)
	target = minf(target, REDLINE * 1.03)
	var want: float = _throttle
	if _clutch > 0.0:
		# Na luzie: w górę obroty same opadają bez gazu, w dół krótka przygazówka podciąga je do niższego biegu.
		want = 0.0 if target < rpm else 0.7
		rpm = move_toward(rpm, target, delta * (4200.0 if target < rpm else 5200.0))
	elif _level < 1.0 and not _on:
		rpm = maxf(rpm - delta * 900.0, 260.0)  # zgaszony
	else:
		rpm = lerpf(rpm, target, 1.0 - exp(-delta * (13.0 if gear > 0 or v > 5.0 else (6.0 if target > rpm else 3.0))))
	# Gaz wraca miękko dopiero, gdy bieg siedzi.
	engine_load = lerpf(engine_load, want, 1.0 - exp(-delta * (22.0 if _clutch > 0.0 else (7.0 if _jerk > 0.4 else 11.0))))

	# Jazda stałym tempem: po ~3 s silnik schodzi w tło, każda zmiana gazu go przywraca.
	var steady: bool = absf(_accel) < 0.7 and v > 4.0 and not van.net_boost
	_calm = move_toward(_calm, 1.0 if steady else 0.0, delta * (0.3 if steady else 1.5))

	var tone: float = EXHAUST_TONE[clampi(Company.equipped_level("exhaust"), 0, EXHAUST_TONE.size() - 1)]
	var louder: float = (van.engine_volume_db + 4.0) * 0.6   # wydechy i kompresor z warsztatu (seryjnie 0)
	var hear: float = rpm + JERK_RPM * exp(-_jerk * 7.0) * sin(_jerk * 38.0) + rpm * 0.004 * sin(_wobble * 5.3) * sin(_wobble * 2.1)
	var db: float = float(MIX["engine"]) + louder + CALM_DB * _calm + lerpf(-7.0, 0.0, engine_load) \
			+ 4.0 * clampf(inverse_lerp(900.0, REDLINE, rpm), 0.0, 1.0) + (1.5 if van.net_boost else 0.0) + linear_to_db(maxf(_level, 0.001))
	if _level <= 0.0:
		if _engine_player.playing:
			_engine_player.stop()
	else:
		_blend(hear)
		_set_db(_engine_player, db)
		_engine_player.pitch_scale = clampf(hear / REF * tone, 0.12, 3.2)
		if not _engine_player.playing:
			_engine_player.play()
	_loop("road", pow(clampf(inverse_lerp(2.0, 24.0, v), 0.0, 1.0), 1.2), MIX["road"], lerpf(0.72, 1.12, clampf(v / 25.0, 0.0, 1.0)))
	# Proste zęby wyją na wstecznym i trochę na jedynce, coraz wyżej z prędkością.
	var teeth: float = (1.0 if gear < 0 else (0.45 if gear == 0 else 0.0)) * smoothstep(0.6, 3.0, v) * _level * (1.0 if _clutch <= 0.0 else 0.3)
	_loop("whine", teeth, MIX["whine"], clampf(hear / 2100.0, 0.3, 2.2))


## Dwa sąsiednie zakresy obrotów i proporcja gaz / bez gazu. Grają w zgodnej fazie, więc wystarcza prawie liniowe przenikanie.
func _blend(at: float) -> void:
	var i: int = 0
	while i < BANDS.size() - 2 and at > BANDS[i + 1]:
		i += 1
	var k: float = clampf(log(maxf(at, 1.0) / BANDS[i]) / log(BANDS[i + 1] / BANDS[i]), 0.0, 1.0)
	k = smoothstep(0.0, 1.0, k)
	var gas: float = clampf(engine_load, 0.0, 1.0)
	for b in BANDS.size():
		var w: float = (1.0 - k) if b == i else (k if b == i + 1 else 0.0)
		_mix.set_sync_stream_volume(b * 2, linear_to_db(maxf(pow(w * gas, 0.65), 0.0005)))
		_mix.set_sync_stream_volume(b * 2 + 1, linear_to_db(maxf(pow(w * (1.0 - gas), 0.65), 0.0005)))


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
