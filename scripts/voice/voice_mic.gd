class_name VoiceMic
extends RefCounted
## Mikrofon gracza: w osobnym wątku (żeby przycięcia gry nie rwały głosu i żeby nic nie kosztował klatek) zbiera dźwięk, czyści go,
## wyrównuje głośność, wykrywa mowę i składa gotowe paczki dla sieci. Głos gry (Voice) tylko je odbiera: take().
##
## Mowa: głośniej niż szum pokoju, który mikrofon sam na bieżąco mierzy. Dopisujemy chwilę sprzed progu (żeby nie ucinać początku słowa)
## i czekamy po ciszy (żeby nie rwać zdań).
##
## Wysiłek głosu (szept, zwykła rozmowa, krzyk) liczymy względem tego, jak ten gracz mówi na co dzień przez ten mikrofon: usual_db. Sama siła
## sygnału nic nie mówi, bo jeden mikrofon szept nagrywa głośniej niż drugi krzyk.

const RATE: int = 24000              ## próbek na sekundę w sieci
const CHUNK: int = 480               ## 20 ms: tyle naraz oceniamy
const PER_PACKET: int = 2            ## paczka = 40 ms
const LEAD: int = 4                  ## tyle kawałków sprzed progu dopisujemy na początku
const ATTACK: int = 2                ## tyle głośnych kawałków z rzędu otwiera mikrofon (stuknięcie w klawisz nie)
const HOLD_VOICE: int = 22           ## tyle cichych czekamy, zanim zamkniemy
const HOLD_KEY: int = 8              ## to samo po puszczeniu klawisza
const QUEUE: int = 12                ## więcej zaległych paczek nie trzymamy (gra stała na wczytywaniu)

const FLOOR_DB: float = -70.0        ## lewy koniec miernika
const LOUD: float = 0.11             ## do takiej głośności mowy (średnia kwadratowa) wyrównujemy
const GAIN_MIN: float = 0.4
const GAIN_MAX: float = 9.0

const EFFORT_WINDOW: int = 25        ## wysiłek oceniamy co pół sekundy mówienia
const EFFORT_LEAST: int = 5          ## ...jeśli było w nim choć tyle głośnych kawałków (kaszlnięcie nie)
const USUAL_DB: float = -28.0        ## zanim poznamy gracza
const USUAL_FIRST: int = 12          ## po tylu ocenach (6 s mówienia) już go znamy
const USUAL_SLOW: int = 120          ## potem średnia z mniej więcej minuty mówienia

# Ustawia gra, czyta wątek.
var sense: float = 0.5               ## czułość 0..1: ile głośniej od szumu trzeba mówić
var by_key: bool = false             ## mówienie na klawisz zamiast wykrywania mowy
var key_down: bool = false
var muted: bool = false
var learning: bool = true            ## poznaje zwykły głos gracza; na włamaniu nie, bo po minucie szeptania szept byłby zwyczajny

# Ustawia wątek, czyta gra.
var level: float = 0.0               ## 0..1 (skala jak threshold)
var threshold: float = 0.0           ## od tylu mikrofon się otwiera
var talking: bool = false
var usual_db: float = USUAL_DB
var known: int = 0                   ## ile ocen złożyło się na usual_db

var _thread: Thread
var _run: bool = false
var _lock := Mutex.new()
var _ready: Array[PackedByteArray] = []

var _codec := VoiceCodec.new()
var _number: int = 0
var _fresh: bool = true              ## następna paczka zaczyna wypowiedź
var _chunk := PackedFloat32Array()
var _fill: int = 0
var _lead: Array[PackedFloat32Array] = []
var _pending: Array[PackedFloat32Array] = []
var _loud_run: int = 0
var _hold: int = 0
var _noise_db: float = -55.0
var _effort: float = -INF            ## największy od ostatniego take_effort()
var _eff_sum: float = 0.0
var _eff_loud: int = 0
var _eff_all: int = 0
var _gain: float = 2.0

# Filtr i zmiana częstotliwości.
var _hp_in: float = 0.0
var _hp_out: float = 0.0
var _box := PackedFloat32Array()
var _box_at: int = 0
var _box_sum: float = 0.0
var _last: float = 0.0
var _phase: float = 0.0


func _init() -> void:
	_chunk.resize(CHUNK)


## Otwiera urządzenie. Woła główny wątek (Windows tego wymaga).
func start(device: String) -> bool:
	stop()
	AudioServer.input_device = device if device in AudioServer.get_input_device_list() else "Default"
	if AudioServer.set_input_device_active(true) != OK:
		return false
	_run = true
	_thread = Thread.new()
	_thread.start(_work)
	return true


func stop() -> void:
	if _thread == null:
		return
	_run = false
	_thread.wait_to_finish()
	_thread = null
	AudioServer.set_input_device_active(false)
	_ready.clear()
	_close()
	level = 0.0


func is_open() -> bool:
	return _thread != null


## Zwykły głos gracza z poprzednich razów (0 = jeszcze go nie znamy).
func remember(db: float) -> void:
	known = 0 if db == 0.0 else USUAL_SLOW
	usual_db = USUAL_DB if db == 0.0 else db


## O ile decybeli głośniej niż zwykle mówił od ostatniego razu (0 = normalnie, minus = szept). -INF = nic nie mówił.
func take_effort() -> float:
	_lock.lock()
	var out: float = _effort
	_effort = -INF
	_lock.unlock()
	return out


## Gotowe paczki od ostatniego razu.
func take() -> Array[PackedByteArray]:
	_lock.lock()
	var out: Array[PackedByteArray] = _ready
	_ready = []
	_lock.unlock()
	return out


func _work() -> void:
	while _run:
		var n: int = AudioServer.get_input_frames_available()
		if n > 0:
			feed(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate())
		OS.delay_msec(8)


## Surowe klatki z karty: na mono, bez buczenia (poniżej ~100 Hz) i na RATE próbek na sekundę.
func feed(frames: PackedVector2Array, rate: float) -> void:
	if rate < 4000.0:
		return
	var step: float = rate / RATE
	var wide: int = maxi(int(step), 1)      # średnia z tylu próbek przed przerzedzeniem, żeby wysokie tony nie wracały jako zgrzyt
	if _box.size() != wide:
		_box.resize(wide)
		_box.fill(0.0)
		_box_sum = 0.0
		_box_at = 0
	var keep: float = 1.0 / (1.0 + TAU * 100.0 / rate)
	for f: Vector2 in frames:
		var x: float = (f.x + f.y) * 0.5
		if not is_finite(x):
			x = 0.0
		_hp_out = keep * (_hp_out + x - _hp_in)
		_hp_in = x
		_box_sum -= _box[_box_at]
		_box[_box_at] = _hp_out
		_box_sum += _box[_box_at]
		_box_at = (_box_at + 1) % wide
		var now: float = _box_sum / wide
		while _phase < 1.0:
			_chunk[_fill] = lerpf(_last, now, _phase)
			_fill += 1
			_phase += step
			if _fill == CHUNK:
				_fill = 0
				_judge(_chunk.duplicate())
		_phase -= 1.0
		_last = now


## Kawałek 20 ms: czy to mowa i co z nim zrobić.
func _judge(chunk: PackedFloat32Array) -> void:
	var sum: float = 0.0
	for x: float in chunk:
		sum += x * x
	var rms: float = sqrt(sum / CHUNK)
	var db: float = maxf(linear_to_db(rms), -90.0)
	# Szum pokoju: w dół od razu (przerwy między słowami), w górę 2 dB na sekundę, a w trakcie mówienia o połowę wolniej.
	_noise_db = lerpf(_noise_db, db, 0.25) if db < _noise_db else minf(_noise_db + (0.02 if talking else 0.04), db)
	var needed: float = maxf(_noise_db + lerpf(19.0, 6.0, sense), lerpf(-36.0, -62.0, sense))
	var loud: bool = db > needed
	level = meter(db)
	threshold = meter(needed)
	_loud_run = _loud_run + 1 if loud else 0
	if muted:
		_hold = 0
	elif by_key:
		_hold = HOLD_KEY if key_down else maxi(_hold - 1, 0)
	elif _loud_run >= ATTACK or loud and _hold > 0:
		_hold = HOLD_VOICE
	else:
		_hold = maxi(_hold - 1, 0)
	if _hold <= 0:
		if talking:
			_finish()
			_weigh()
		_lead.append(chunk)
		if _lead.size() > LEAD:
			_lead.pop_front()
		return
	_eff_all += 1
	if loud:
		_eff_loud += 1
		_eff_sum += rms * rms
	if _eff_all >= EFFORT_WINDOW:
		_weigh()
	if loud:   # głośniejszych przyciszamy szybko, cichszych podgłaśniamy powoli
		var want: float = clampf(LOUD / maxf(rms, 0.0001), GAIN_MIN, GAIN_MAX)
		_gain = lerpf(_gain, want, 0.12 if want < _gain else 0.03)
	if not talking:
		talking = true
		_fresh = true
		_codec.reset()
		if not by_key:
			_pending.append_array(_lead)
		_lead.clear()
	_pending.append(chunk)
	while _pending.size() > PER_PACKET:     # jeden kawałek zostaje, żeby było co oznaczyć jako koniec
		_send(PER_PACKET, 0)


## Ocena wysiłku z ostatniej chwili mówienia.
func _weigh() -> void:
	if _eff_loud >= EFFORT_LEAST:
		var db: float = linear_to_db(maxf(sqrt(_eff_sum / _eff_loud), 0.00001))
		if learning or known < USUAL_FIRST:
			known = mini(known + 1, USUAL_SLOW)
			usual_db = lerpf(usual_db, db, 1.0 / known)
		var over: float = db - usual_db
		_lock.lock()
		_effort = maxf(_effort, over if known >= USUAL_FIRST else minf(over, 0.0))   # nieznajomego nie posądzamy o krzyk
		_lock.unlock()
	_eff_sum = 0.0
	_eff_loud = 0
	_eff_all = 0


func _finish() -> void:
	while _pending.size() > PER_PACKET:
		_send(PER_PACKET, 0)
	if not _pending.is_empty():
		_send(_pending.size(), VoiceCodec.END)
	_close()


func _close() -> void:
	talking = false
	_hold = 0
	_loud_run = 0
	_pending.clear()


func _send(chunks: int, flags: int) -> void:
	var samples := PackedFloat32Array()
	for i in chunks:
		samples.append_array(_pending.pop_front())
	for i in samples.size():
		var x: float = samples[i] * _gain
		if absf(x) > 0.7:                   # miękki sufit zamiast trzasku
			x = signf(x) * (0.7 + 0.3 * tanh((absf(x) - 0.7) / 0.3))
		samples[i] = x
	var packet: PackedByteArray = _codec.pack(samples, _number, flags | (VoiceCodec.START if _fresh else 0))
	_fresh = false
	_number = (_number + 1) & 0xFFFF
	_lock.lock()
	_ready.append(packet)
	if _ready.size() > QUEUE:
		_ready.pop_front()
	_lock.unlock()


## Decybele na 0..1 miernika.
static func meter(db: float) -> float:
	return clampf(1.0 - db / FLOOR_DB, 0.0, 1.0)
