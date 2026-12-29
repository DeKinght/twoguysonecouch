extends Node3D
## Nagranie dźwięku busa z gry (kamera 10 m za autem): rozruch, pełny gaz przez wszystkie biegi, stałe tempo, odpuszczenie, hamowanie, wsteczny, zgaszenie.
## Jazda jest z rozpiski, więc dwa nagrania (przed i po zmianie) da się porównać sekunda po sekundzie. Trwa tyle, ile nagranie (ok. 45 s).
## godot --headless --path . --audio-driver Dummy res://tools/preview/van_sound_rec.tscn -- <plik.wav> [silnik z EngineSound.TYPES]     (bez --fixed-fps)
## Z nazwą silnika nagrywa zamiast busa auto z miasta (6 m od kamery), rozpędzane do 26 m/s.

var van: Van
var _t: float = 0.0
var _v: float = 0.0
var _car: EngineSound
var _log: String = ""


func _ready() -> void:
	TestCompany.open()
	van = (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate()
	add_child(van)
	van.freeze = true
	van.set_physics_process(false)
	van.net_radio = Vector3i(0, 0, -1)      # bez muzyki
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = van.position + Vector3(0, 3.0, -9.5)
	cam.look_at(van.position + Vector3.UP)
	cam.make_current()
	if OS.get_cmdline_user_args().size() > 1:
		_car = EngineSound.new()
		add_child(_car)
		_car.position = cam.position + Vector3(0, -1.0, 6.0)
		_car.setup(OS.get_cmdline_user_args()[1], 0.9, 5)
	for i in AudioServer.bus_count:
		AudioServer.set_bus_volume_db(i, 0.0)
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	await get_tree().create_timer(0.5).timeout
	rec.set_recording_active(true)
	_t = 0.0
	while _t < 45.0:
		await get_tree().process_frame
		_step(get_process_delta_time())
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav(OS.get_cmdline_user_args()[0])
	print(_log)
	print("biegi w górę %d, w dół %d" % [van.sound.shifts_up, van.sound.shifts_down])
	get_tree().quit()


func _step(dt: float) -> void:
	_t += dt
	if _car != null:
		_v = clampf(_v + dt * (0.0 if _t < 4.0 else (4.5 * (1.0 - _v / 34.0) if _t < 16.0 else (0.0 if _t < 20.0 else (-2.0 if _t < 24.0 else (3.0 if _t < 28.0 else -6.0))))), 0.0, 26.0)
		_car.tick(dt, _v)
		if int(_t) != int(_t - dt):
			_log += "%.0f s  %3.0f km/h  bieg %d  %4.0f obr  gaz %.1f\n" % [_t, _v * 3.6, _car.gear + 1, _car.rpm, _car.engine_load]
		return
	var gas: float = 0.0
	var top: float = van.max_speed_kmh / 3.6
	van.net_seats = PackedInt32Array([1 if _t > 0.5 and _t < 42.5 else 0, 0, 0, 0])
	if _t < 4.5:
		pass
	elif _t < 18.0:                      # pełny gaz
		gas = 1.0
		_v = minf(_v + dt * lerpf(3.6, 0.7, _v / top), top)
	elif _t < 22.0:                      # stałe tempo
		gas = 0.35
	elif _t < 24.0:                      # noga z gazu
		_v -= dt * 1.2
	elif _t < 27.0:                      # i znowu gaz
		gas = 1.0
		_v = minf(_v + dt * 1.6, top)
	elif _t < 32.5:                      # hamowanie do zera
		gas = -1.0
		_v = maxf(_v - dt * 5.0, 0.0)
		if _v <= 0.0:
			gas = 0.0
	elif _t < 34.0:
		pass
	elif _t < 38.0:                      # wsteczny
		gas = -0.8
		_v = maxf(_v - dt * 1.8, -van.reverse_speed_kmh / 3.6)
	elif _t < 39.5:
		gas = 0.6
		_v = minf(_v + dt * 5.0, 0.0)
		if _v >= 0.0:
			gas = 0.0
	van.net_speed = _v
	van.net_throttle = gas
	if int(_t * 2.0) != int((_t - dt) * 2.0):
		_log += "%.1f s  %3.0f km/h  bieg %d  %4.0f obr  gaz %.1f\n" % [_t, _v * 3.6, van.sound.gear + 1, van.sound.rpm, van.sound.engine_load]
