class_name EngineBank
extends RefCounted
## Silnik z wielu zakresów obrotów, każdy pod gazem i bez gazu, w jednym AudioStreamSynchronized: "v8" (bus, muscle cary), "v10" (supersamochód).
## Pliki robi tools/audio/engine_synth.py: mają zgodną fazę, więc wysokość odtwarzacza = obroty / ref, a zakresy tylko przenikają się głośnością.

const SETS: Dictionary = {
	"v8": {"file": "res://assets/audio/van/v8_%d%s.wav", "ref": 1500.0, "bands": [700.0, 900.0, 1150.0, 1500.0, 1950.0, 2500.0, 3200.0, 4000.0, 5000.0]},
	"v10": {"file": "res://assets/audio/engines/v10_%d%s.wav", "ref": 3000.0, "bands": [1000.0, 1500.0, 2200.0, 3100.0, 4200.0, 5500.0, 7000.0, 8600.0]},
}
const FADE: float = 0.8          ## tony sumują się wprost (1,0), szum mocą (0,5) - pośrodku nic nie skacze

static var _loops: Dictionary = {}

var stream: AudioStreamSynchronized
var _bands: Array
var _ref: float


func _init(kind: String) -> void:
	_bands = SETS[kind]["bands"]
	_ref = SETS[kind]["ref"]
	var file: String = SETS[kind]["file"]
	stream = AudioStreamSynchronized.new()
	stream.stream_count = _bands.size() * 2
	for i in _bands.size():
		for k in 2:
			stream.set_sync_stream(i * 2 + k, _loop(file % [int(_bands[i]), "_c" if k == 1 else ""]))
			stream.set_sync_stream_volume(i * 2 + k, -60.0)
	stream.set_path_cache(file % [0, ""])   # po ścieżce ustawienia rozpoznają grupę głośności "Pojazdy"


static func _loop(path: String) -> AudioStreamWAV:
	if not _loops.has(path) and ResourceLoader.exists(path):
		var wav := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		_loops[path] = wav
	return _loops.get(path)


## Ustawia proporcje zakresów i gazu, zwraca wysokość dla odtwarzacza.
func blend(rpm: float, gas: float) -> float:
	var i: int = 0
	while i < _bands.size() - 2 and rpm > _bands[i + 1]:
		i += 1
	var k: float = smoothstep(0.0, 1.0, clampf(log(maxf(rpm, 1.0) / _bands[i]) / log(_bands[i + 1] / _bands[i]), 0.0, 1.0))
	gas = clampf(gas, 0.0, 1.0)
	for b in _bands.size():
		var w: float = (1.0 - k) if b == i else (k if b == i + 1 else 0.0)
		stream.set_sync_stream_volume(b * 2, linear_to_db(maxf(pow(w * gas, FADE), 0.0005)))
		stream.set_sync_stream_volume(b * 2 + 1, linear_to_db(maxf(pow(w * (1.0 - gas), FADE), 0.0005)))
	return clampf(rpm / _ref, 0.12, 4.0)
