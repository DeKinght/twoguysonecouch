class_name EngineBank
extends Node3D
## Silnik z wielu zakresów obrotów, każdy pod gazem i bez gazu, razem: "v8" (bus, muscle cary), "v10" (supersamochód).
## Pliki robi tools/audio/engine_synth.py: mają zgodną fazę, więc wysokość odtwarzacza = obroty / ref, a zakresy tylko przenikają się głośnością.

const SETS: Dictionary = {
	"v8": {"file": "res://assets/audio/van/v8_%d%s.wav", "ref": 1500.0, "bands": [700.0, 900.0, 1150.0, 1500.0, 1950.0, 2500.0, 3200.0, 4000.0, 5000.0]},
	"v10": {"file": "res://assets/audio/engines/v10_%d%s.wav", "ref": 3000.0, "bands": [1000.0, 1500.0, 2200.0, 3100.0, 4200.0, 5500.0, 7000.0, 8600.0]},
}
## Każdy zakres ma własny odtwarzacz, bo tylko jego głośność zmienia się gładko: AudioStreamSynchronized i Polyphonic zmieniają ją skokami co blok miksera
## i silnik trzeszczał. Żeby nie straciły zgodnej fazy, startują i zmieniają wysokość pod AudioServer.lock(), czyli w tej samej chwili miksera.
const WARM: int = 4              ## tyle klatek czekamy, aż wszystkie odtwarzacze naprawdę ruszą (puste), zanim dostaną dźwięk
const FADE: float = 0.8          ## tony sumują się wprost (1,0), szum mocą (0,5) - pośrodku nic nie skacze

static var _loops: Dictionary = {}

var _bands: Array
var _ref: float
var _file: String
var _cap: bool
var _players: Array[AudioStreamPlayer3D] = []   ## po dwa na zakres: pod gazem, bez gazu
var _warm: int = -1                             ## -1 = stoi, 0..WARM = rusza


## cap: bliżej niż unit nie robi się głośniej (bus).
func setup(kind: String, unit: float, reach: float, cap: bool = false) -> void:
	_bands = SETS[kind]["bands"]
	_ref = SETS[kind]["ref"]
	_file = SETS[kind]["file"]
	_cap = cap
	for i in _bands.size() * 2:
		var p := AudioStreamPlayer3D.new()
		p.stream = AudioStreamPolyphonic.new()
		(p.stream as AudioStreamPolyphonic).polyphony = 1
		p.stream.set_path_cache(_file % [0, ""])   # po ścieżce ustawienia rozpoznają grupę głośności "Pojazdy"
		p.unit_size = unit
		p.max_distance = reach
		p.volume_db = -80.0
		p.attenuation_filter_db = 0.0   # filtr odległości liczy się z głośności: przygaszałby górę cichszym zakresom i barwa by falowała
		add_child(p)
		_players.append(p)


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and _warm > 0:   # po pauzie odtwarzacze ruszają nierówno
		stop()


func stop() -> void:
	if _warm < 0:
		return
	_warm = -1
	for p: AudioStreamPlayer3D in _players:
		p.stop()


## Co klatkę: obroty, gaz 0..1, głośność i strojenie. Sam rusza, gdy stał.
func play(rpm: float, gas: float, db: float, tone: float = 1.0) -> void:
	if _warm < WARM:
		if _warm < 0:
			for p: AudioStreamPlayer3D in _players:
				p.play()
		_warm += 1
		if _warm < WARM:
			return
		var from: float = randf() * 3.0
		AudioServer.lock()
		for i in _players.size():
			(_players[i].get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(_loop(_file % [int(_bands[i / 2]), "_c" if i % 2 == 1 else ""]), from)
		AudioServer.unlock()
	var at: int = 0
	while at < _bands.size() - 2 and rpm > _bands[at + 1]:
		at += 1
	var k: float = smoothstep(0.0, 1.0, clampf(log(maxf(rpm, 1.0) / _bands[at]) / log(_bands[at + 1] / _bands[at]), 0.0, 1.0))
	gas = clampf(gas, 0.0, 1.0)
	var pitch: float = clampf(rpm / _ref * tone, 0.12, 4.0)
	AudioServer.lock()
	for p: AudioStreamPlayer3D in _players:
		p.pitch_scale = pitch
	AudioServer.unlock()
	for i in _players.size():
		var b: int = i / 2
		var w: float = (1.0 - k) if b == at else (k if b == at + 1 else 0.0)
		var part: float = maxf(-80.0, db + linear_to_db(maxf(pow(w * (gas if i % 2 == 0 else 1.0 - gas), FADE), 0.0001)))
		if part != _players[i].volume_db:   # większość zakresów milczy: nic nie ustawiamy
			_players[i].volume_db = part
			if _cap:
				_players[i].max_db = part


static func _loop(path: String) -> AudioStreamWAV:
	if not _loops.has(path) and ResourceLoader.exists(path):
		var wav := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		_loops[path] = wav
	return _loops.get(path)
