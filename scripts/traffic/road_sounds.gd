class_name RoadSounds
extends RefCounted
## Dźwięki robót drogowych: młot pneumatyczny liczony w kodzie (pętla), reszta z plików, które gra już ma.

const FILES: Dictionary = {
	"gulp": ["res://assets/audio/emotes/gulp.wav"],
	"burp": ["res://assets/audio/emotes/burp.wav", "res://assets/audio/sprzet/bek_1.wav"],
	"can": ["res://assets/audio/emotes/can_open.wav"],
	"whistle": ["res://assets/audio/emotes/whistle_hey.wav"],
	"splash": ["res://assets/audio/items/chlust.wav"],
	"water": ["res://assets/audio/items/wodospad.wav"],
}

static var _hammer: AudioStreamWAV
static var _gravel: AudioStreamWAV
static var _plate: AudioStreamWAV


static func play(at_node: Node, what: String, at: Vector3, db: float = 0.0) -> void:
	var s: AudioStream = null
	match what:
		"gravel":
			s = gravel()
		"plate":
			s = plate()
		_:
			var list: Array = FILES[what]
			s = load(list[randi() % list.size()])
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = randf_range(0.92, 1.08)
	p.unit_size = 4.0
	p.max_distance = 40.0
	p.bus = &"Effects"
	at_node.add_child(p)
	p.top_level = true
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


## Młot: 15 uderzeń na sekundę (szum + tępy stuk) i syk sprężonego powietrza.
static func hammer() -> AudioStreamWAV:
	if _hammer == null:
		var beats: int = 15
		_hammer = _make(1.0, func(t: float, r: RandomNumberGenerator) -> float:
			var q: float = fposmod(t * beats, 1.0) / beats
			return (r.randf_range(-1.0, 1.0) * 0.55 * exp(-q * 70.0) + sin(TAU * 92.0 * q) * 0.75 * exp(-q * 42.0) + sin(TAU * 1270.0 * q) * 0.16 * exp(-q * 110.0) \
					+ r.randf_range(-1.0, 1.0) * 0.07) * 0.8)
		_hammer.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_hammer.loop_end = _hammer.data.size() / 2
	return _hammer


static func gravel() -> AudioStreamWAV:
	if _gravel == null:
		_gravel = _make(0.42, func(t: float, r: RandomNumberGenerator) -> float:
			var grain: float = 1.0 if r.randf() < 0.28 * (1.0 - t / 0.42) else 0.12
			return r.randf_range(-1.0, 1.0) * grain * minf(1.0, t / 0.02) * exp(-t * 7.0) * 0.8)
	return _gravel


## Blacha na wykopie pod kołami.
static func plate() -> AudioStreamWAV:
	if _plate == null:
		_plate = _make(0.7, func(t: float, r: RandomNumberGenerator) -> float:
			var s: float = r.randf_range(-1.0, 1.0) * 0.5 * exp(-t * 60.0)
			for f: Array in [[118.0, 9.0], [287.0, 11.0], [463.0, 14.0], [811.0, 20.0], [1390.0, 26.0]]:
				s += sin(TAU * float(f[0]) * t) * 0.24 * exp(-t * float(f[1]))
			return s)
	return _plate


static func _make(seconds: float, f: Callable) -> AudioStreamWAV:
	var rate: int = 22050
	var n: int = int(rate * seconds)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(float(f.call(float(i) / rate, r)), -1.0, 1.0) * 31000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	return wav
