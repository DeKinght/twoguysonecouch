extends Node
## Rozmowa głosowa bez sieci i bez mikrofonu: kodek, wykrywanie mowy, szept i krzyk, zgubione i spóźnione paczki, odległość, ściany.
## godot --headless --path . --fixed-fps 60 res://tools/preview/voice_check.tscn

var bad: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_codec()
	_mic()
	_effort()
	_fade()
	await _stream()
	await _horn()
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(mini(bad, 1))


func _ok(good: bool, what: String) -> void:
	print("  %s %s" % ["ok " if good else "ŹLE", what])
	if not good:
		bad += 1


## Coś jak samogłoska: ton podstawowy z harmonicznymi i sylaby 4 razy na sekundę.
static func _voice(seconds: float, rate: float, loud: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in int(seconds * rate):
		var t: float = i / rate
		var x: float = 0.0
		for h in range(1, 12):
			x += sin(TAU * 140.0 * h * t) / h
		out.append(Vector2.ONE * x * 0.5 * loud * (0.55 + 0.45 * sin(TAU * 4.0 * t)))
	return out


static func _hiss(seconds: float, rate: float, loud: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in int(seconds * rate):
		out.append(Vector2.ONE * rng.randf_range(-loud, loud))
	return out


func _codec() -> void:
	print("Kodek")
	var clean := PackedFloat32Array()
	for v: Vector2 in _voice(2.0, VoiceMic.RATE, 0.5):
		clean.append(v.x)
	var codec := VoiceCodec.new()
	var back := PackedVector2Array()
	var size: int = 0
	var t: int = Time.get_ticks_usec()
	var packets: Array[PackedByteArray] = []
	for at in range(0, clean.size() - 959, 960):
		packets.append(codec.pack(clean.slice(at, at + 960), at / 960, 0))
		size = packets[-1].size()
	var packing: float = (Time.get_ticks_usec() - t) / 1000.0 / packets.size()
	t = Time.get_ticks_usec()
	for p: PackedByteArray in packets:
		back.append_array(VoiceCodec.unpack(p))
	var opening: float = (Time.get_ticks_usec() - t) / 1000.0 / packets.size()
	var power: float = 0.0
	var error: float = 0.0
	for i in back.size():
		power += clean[i] * clean[i]
		error += pow(clean[i] - back[i].x, 2.0)
	var snr: float = 10.0 * log(power / error) / log(10.0)
	_ok(snr > 25.0, "głos do szumu kodeka: %.1f dB" % snr)
	_ok(size == 486, "paczka 40 ms: %d B, %.0f kb/s" % [size, size * 25 * 8 / 1000.0])
	_ok(packing < 5.0 and opening < 5.0, "paczka 40 ms: pakowanie %.2f ms, rozpakowanie %.2f ms" % [packing, opening])
	# Każda paczka daje się otworzyć osobno.
	var alone: PackedVector2Array = VoiceCodec.unpack(packets[20])
	_ok(alone[500].is_equal_approx(back[20 * 960 + 500]), "zgubiona paczka nie psuje następnej")
	var loud := PackedFloat32Array()
	loud.resize(960)
	loud.fill(5.0)
	_ok(absf(VoiceCodec.unpack(VoiceCodec.new().pack(loud, 0, 0))[959].x) <= 1.0, "przesterowanie nie przepełnia")
	var junk := PackedByteArray([1, 2, 3])
	var rude: PackedByteArray = packets[0].duplicate()
	rude[5] = 200
	var huge := PackedByteArray()
	huge.resize(60000)
	_ok(not VoiceCodec.valid(junk, Voice.BIGGEST) and not VoiceCodec.valid(rude, Voice.BIGGEST) and not VoiceCodec.valid(huge, Voice.BIGGEST)
			and VoiceCodec.valid(packets[0], Voice.BIGGEST), "śmieci z sieci odrzucone")


static func _seconds(packets: Array[PackedByteArray]) -> float:
	var n: int = 0
	for p: PackedByteArray in packets:
		n += VoiceCodec.length(p)
	return n / float(VoiceMic.RATE)


static func _rms(packets: Array[PackedByteArray]) -> float:
	var sum: float = 0.0
	var n: int = 0
	for p: PackedByteArray in packets:
		for v: Vector2 in VoiceCodec.unpack(p):
			sum += v.x * v.x
			n += 1
	return sqrt(sum / maxi(n, 1))


func _feed(mic: VoiceMic, frames: PackedVector2Array, rate: float) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for at in range(0, frames.size(), 512):
		mic.feed(frames.slice(at, at + 512), rate)
		out.append_array(mic.take())
	return out


func _mic() -> void:
	print("Microphone")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for rate: float in [48000.0, 44100.0, 16000.0]:
		var mic := VoiceMic.new()
		var room: Array[PackedByteArray] = _feed(mic, _hiss(2.0, rate, 0.003, rng), rate)
		var talk: Array[PackedByteArray] = _feed(mic, _voice(2.0, rate, 0.12), rate)
		var after: Array[PackedByteArray] = _feed(mic, _hiss(1.5, rate, 0.003, rng), rate)
		_ok(room.is_empty(), "%d Hz: szum pokoju nie włącza mikrofonu" % rate)
		talk.append_array(after)
		var long: float = _seconds(talk)
		_ok(long > 2.0 and long < 2.7 and not mic.talking, "%d Hz: 2 s mowy -> %.2f s w sieci" % [rate, long])
		_ok(VoiceCodec.flags(talk[0]) & VoiceCodec.START and VoiceCodec.flags(talk[-1]) & VoiceCodec.END, "%d Hz: oznaczony początek i koniec" % rate)
	# Cichy i głośny mikrofon mają brzmieć podobnie.
	var levels: Array[float] = []
	for loud: float in [0.03, 0.9]:
		var mic := VoiceMic.new()
		_feed(mic, _hiss(1.0, 48000.0, 0.0005, rng), 48000.0)
		_feed(mic, _voice(4.0, 48000.0, loud), 48000.0)
		levels.append(_rms(_feed(mic, _voice(1.0, 48000.0, loud), 48000.0)))
	_ok(levels[0] > 0.06 and levels[1] < 0.22, "wyrównana głośność: cichy %.3f, głośny %.3f" % levels)
	# Stuknięcie w klawisz: 10 ms trzasku.
	var mic := VoiceMic.new()
	_feed(mic, _hiss(1.0, 48000.0, 0.002, rng), 48000.0)
	_ok(_feed(mic, _hiss(0.01, 48000.0, 0.4, rng) + _hiss(0.5, 48000.0, 0.002, rng), 48000.0).is_empty(), "stuknięcie nie włącza mikrofonu")
	mic.muted = true
	_ok(_feed(mic, _voice(1.0, 48000.0, 0.2), 48000.0).is_empty(), "wyciszony milczy")
	mic.muted = false
	mic.by_key = true
	_ok(_feed(mic, _voice(1.0, 48000.0, 0.2), 48000.0).is_empty(), "na klawisz: bez klawisza cisza")
	mic.key_down = true
	var held: float = _seconds(_feed(mic, _voice(1.0, 48000.0, 0.2), 48000.0))
	mic.key_down = false
	held += _seconds(_feed(mic, _hiss(0.5, 48000.0, 0.002, rng), 48000.0))
	_ok(held > 1.0 and held < 1.3, "na klawisz: 1 s z klawiszem -> %.2f s" % held)
	var t: int = Time.get_ticks_usec()
	_feed(VoiceMic.new(), _voice(2.0, 48000.0, 0.2), 48000.0)
	print("  wątek mikrofonu: %.1f%% jednego rdzenia (z paczkowaniem)" % ((Time.get_ticks_usec() - t) / 2.0e6 * 100.0))


## Szept, rozmowa i krzyk mają wychodzić tak samo na cichym i głośnym mikrofonie.
func _effort() -> void:
	print("Wysiłek głosu")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for usual: float in [0.02, 0.12]:
		var mic := VoiceMic.new()
		mic.remember(0.0)
		_feed(mic, _hiss(1.0, 24000.0, 0.0004, rng), 24000.0)
		_feed(mic, _voice(3.0, 24000.0, usual * 6.0), 24000.0)
		_ok(mic.take_effort() <= 0.0, "mikrofon %.2f: nieznajomego nie posądza o krzyk" % usual)
		mic.remember(0.0)
		_feed(mic, _voice(8.0, 24000.0, usual), 24000.0)
		mic.learning = false
		mic.take_effort()
		var said: Array[float] = []
		for by: float in [0.25, 1.0, 4.0]:
			_feed(mic, _hiss(1.0, 24000.0, 0.0004, rng), 24000.0)
			mic.take_effort()
			_feed(mic, _voice(2.0, 24000.0, usual * by), 24000.0)
			said.append(mic.take_effort())
		_ok(said[0] < HeistSession.WHISPER and absf(said[1]) < 3.0 and said[2] > HeistSession.YELL, "mikrofon %.2f: szept %+.0f dB, rozmowa %+.0f dB, krzyk %+.0f dB" % ([usual] + said))
		_feed(mic, _voice(30.0, 24000.0, usual * 0.3), 24000.0)
		mic.take_effort()
		_feed(mic, _voice(1.0, 24000.0, usual * 0.3), 24000.0)
		_ok(mic.take_effort() < HeistSession.WHISPER, "mikrofon %.2f: na włamaniu szept zostaje szeptem także po 30 s" % usual)
	var n: Array = [-10.0, 0.0, 4.0, 8.0, 12.0, 30.0].map(func(db: float) -> String: return "%+d dB: %.3f" % [db, HeistSession.voice_noise(db)])
	_ok(HeistSession.voice_noise(-10.0) == 0.0 and HeistSession.voice_noise(30.0) == HeistSession.TALK_MAX, "hałas: " + ", ".join(n))


func _fade() -> void:
	print("Odległość")
	var said: PackedStringArray = []
	var before: float = 2.0
	var falls: bool = true
	for m: float in [1.0, 2.5, 5.0, 10.0, 15.0, 20.0, 25.0, 29.0, 30.0]:
		var v: float = VoiceSpeaker.fade(m)
		falls = falls and v <= before
		before = v
		said.append("%d m: %s" % [m, "cisza" if v == 0.0 else "%d dB" % roundi(linear_to_db(v))])
	_ok(VoiceSpeaker.fade(40.0) == 0.0 and VoiceSpeaker.fade(40.0, true) > 0.1 and VoiceSpeaker.fade(70.0, true) == 0.0, "megafon: 40 m %.2f, 70 m cisza" % VoiceSpeaker.fade(40.0, true))
	_ok(falls and VoiceSpeaker.fade(1.0) == 1.0 and VoiceSpeaker.fade(VoiceSpeaker.RANGE) == 0.0, ", ".join(said))


## Odbiornik: dziury, kolejność, zatory.
func _stream() -> void:
	print("Odbiornik")
	var mic := VoiceMic.new()
	mic.by_key = true
	mic.key_down = true
	var packets: Array[PackedByteArray] = _feed(mic, _voice(3.0, 48000.0, 0.2), 48000.0)
	var s := VoiceSpeaker.make(0)
	add_child(s)
	_ok(AudioServer.get_bus_index("Talk0") > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index("Talk0")) == &"Talk", "własna szyna pod suwakiem")
	s.hear(packets[0])
	s.hear(packets[1])
	s.hear(packets[1])
	s.hear(packets[0])
	_ok(s._queue.size() == 2, "powtórzone i spóźnione paczki odpadają")
	s.hear(packets[3])
	_ok(s._queue.size() == 4 and s._queue[2].is_empty(), "dziura po zgubionej paczce zaklejona")
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(s._queue.is_empty() and s.level > 0.1, "gra, głośność %.2f" % s.level)
	for i in range(4, 40):
		s.hear(packets[i])
	await get_tree().process_frame
	await get_tree().process_frame
	var left: float = (s._room - s._sink.get_frames_available()) / float(VoiceMic.RATE)
	_ok(s._queue.is_empty() and left < VoiceSpeaker.MAX_DELAY, "1,4 s zatoru nadrobione, w buforze %.2f s" % left)
	s.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(AudioServer.get_bus_index("Talk0") == -1, "szyna znika z graczem")


## Ten sam głos zwyczajnie i przez megafon, nagrany z szyny: porównywalna siła, mniej basu, dużo dodatkowych harmonicznych.
func _horn() -> void:
	print("Megaphone")
	var mic := VoiceMic.new()
	mic.by_key = true
	mic.key_down = true
	var packets: Array[PackedByteArray] = _feed(mic, _voice(4.0, 48000.0, 0.2), 48000.0)
	var rms: Array[float] = []
	for horn: bool in [false, true]:
		var s := VoiceSpeaker.make(0)
		add_child(s)
		s.set_process(false)
		s._switch(horn)
		s._filter.cutoff_hz = VoiceSpeaker.MEGA_HIGH if horn else VoiceSpeaker.AIR_NEAR
		var tap := AudioEffectCapture.new()
		tap.buffer_length = 2.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(s._bus), tap)
		for i in range(10, 22):
			s._sink.push_buffer(VoiceCodec.unpack(packets[i]))
		var till: int = Time.get_ticks_msec() + 420
		while Time.get_ticks_msec() < till:
			await get_tree().process_frame
		var got: PackedVector2Array = tap.get_buffer(tap.get_frames_available())
		var sum: float = 0.0
		var top: float = 0.0
		for v: Vector2 in got:
			sum += v.x * v.x
			top = maxf(top, absf(v.x))
		rms.append(sqrt(sum / maxi(got.size(), 1)))
		if OS.get_cmdline_user_args().size() > 0:
			var f := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("megafon_%d.f32" % int(horn)), FileAccess.WRITE)
			f.store_buffer(got.to_byte_array())
		_ok(top < 1.5 and rms[-1] > 0.02, "%s: siła %.3f, szczyt %.2f" % ["megafon" if horn else "zwykły", rms[-1], top])
		s.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_ok(rms[1] > rms[0] * 0.8 and rms[1] < rms[0] * 2.0, "przester nie robi ciszy ani huku (x%.2f)" % (rms[1] / rms[0]))
