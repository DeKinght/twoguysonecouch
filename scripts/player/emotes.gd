class_name Emotes
extends Node3D
## Emotki gracza: koło wyboru (trzymaj H), odtwarzanie animacji z rekwizytami (EmoteFx)
## i kamera zza postaci na czas emotki (własne ciało w FPP jest niewidoczne).
##
## SIEĆ: start i przerwanie wysyła właściciel postaci (Player.rpc_emote); efekty
## (dym, kiep...) liczy każdy gracz u siebie.
##
## Przerywa: ruch, skok, kucanie, chwyt, przewrócenie, wejście do auta.

## Lista w kole (zgodnie z ruchem wskazówek, od góry). Bez "fx" = jeszcze nie zrobiona.
const LIST: Array[Dictionary] = [
	{"id": "smoke", "name": "Fajka", "fx": "EmoteSmoke"},
	{"id": "beer", "name": "Browar", "fx": "EmoteBeer"},
	{"id": "wave", "name": "Cześć", "fx": "EmoteWave"},
	{"id": "dance", "name": "Taniec", "fx": "EmoteDance"},
	{"id": "boss", "name": "Kierownik", "fx": "EmoteBoss"},
	{"id": "cash", "name": "Bez faktury", "fx": "EmoteCash"},
	{"id": "nap", "name": "Drzemka", "fx": "EmoteNap"},
	{"id": "pee", "name": "Sikanie", "fx": "EmotePee"},
	{"id": "fart", "name": "Pierd", "fx": "EmoteFart"},
	{"id": "nose", "name": "Dłubanie", "fx": "EmoteNose"},
]
## Czynności przy rzeczach w Siedzibie (HqGadget) - te same emotki, ale bez miejsca w kole.
const USES: Array[String] = ["mycie", "suszenie", "kubek", "kawa", "siad", "tron", "prysznic", "lustro"]
const SOUND_DIR: String = "res://assets/audio/emotes/"
## Dźwięki powtarzane (łyki) - za każdym razem trochę inna wysokość.
const RANDOM_PITCH: Array[String] = ["gulp", "bill", "clap", "fart", "pop"]

## Kamera emotki: odległość [m], wysokość punktu, na który patrzy, początkowy kąt
## (0 = za plecami, PI = przodem do postaci).
const CAM_DISTANCE: float = 2.1
const CAM_PIVOT_HEIGHT: float = 0.95
const CAM_START_YAW: float = PI * 0.78
const CAM_START_PITCH: float = -0.12

var player: Player
var model: CharacterModel

var current: String = ""
var _fx: EmoteFx
var _t: float = 0.0

var _wheel: EmoteWheel
var _cam: Camera3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = 0.0
var _cam_return: float = 0.0  ## > 0: kamera wraca do oczu
## Kamera zza postaci bez emotki (np. chowanie łupu do kieszeni - Pocketing).
var _cam_hold: bool = false
## Wysokość punktu, wokół którego krąży kamera (przy stole wyżej - kula kamery nie zahacza o blat).
var _cam_pivot_h: float = CAM_PIVOT_HEIGHT
## Kilka odtwarzaczy na zmianę - nowy dźwięk nie ucina poprzedniego (np. "aaah" przed beknięciem).
var _sfx: Array[AudioStreamPlayer3D] = []
var _sfx_next: int = 0
var _streams: Dictionary = {}


func _ready() -> void:
	process_priority = 100  # po animacji - rekwizyty idą za bieżącą pozą, nie za poprzednią klatką
	for i in 3:
		var sfx := AudioStreamPlayer3D.new()
		sfx.position = Vector3(0, 1.0, 0)  # na wysokości głowy
		sfx.unit_size = 4.0
		sfx.max_distance = 25.0
		add_child(sfx)
		_sfx.append(sfx)
	if player.is_local:
		_wheel = EmoteWheel.new()
		_wheel.items = LIST
		var hud: Node = player.get_node_or_null("HUD")
		if hud != null:
			hud.add_child(_wheel)


func is_playing() -> bool:
	return current != ""


func wheel_open() -> bool:
	return _wheel != null and _wheel.visible


static func is_ready(id: String) -> bool:
	if id in USES:
		return true
	for e: Dictionary in LIST:
		if e["id"] == id:
			return e.has("fx")
	return false


# --- Wejście (tylko własna postać) --------------------------------------------------------

## Ruch myszy: koło albo obrót kamery emotki. true = zużyty (Player nie obraca postaci).
func handle_mouse(relative: Vector2, sens: float) -> bool:
	if wheel_open():
		_wheel.aim(relative)
		return true
	if (is_playing() or _cam_hold) and _cam != null:
		_cam_yaw = wrapf(_cam_yaw - relative.x * sens, -PI, PI)
		_cam_pitch = clampf(_cam_pitch - relative.y * sens, -1.1, 0.5)
		return true
	return false


## Co klatkę fizyki z Player (własna postać). can_start = stoi na ziemi, nic nie niesie itd.
func local_input(can_start: bool) -> void:
	if Settings.input_blocked():
		if wheel_open():
			_wheel.close()
		return
	if Input.is_action_just_pressed("emote") and can_start:
		_wheel.open()
	elif wheel_open() and (not Input.is_action_pressed("emote") or Input.is_action_just_pressed("grab")):
		var picked: String = _wheel.selected_id()
		_wheel.close()
		if picked != "" and is_ready(picked) and can_start:
			player.request_emote(picked)
	elif wheel_open() and not can_start:
		_wheel.close()


# --- Odtwarzanie (u każdego gracza) -------------------------------------------------------

func start(id: String) -> void:
	stop(true)
	if not is_ready(id) or model == null or not model.has_emote(id):
		return
	current = id
	_t = 0.0
	for e: Dictionary in LIST:
		if e["id"] == id:
			var script: Script = fx_script(e["fx"])
			_fx = script.new() as EmoteFx if script != null else null
	if id in USES:
		_fx = EmoteUse.new()
		(_fx as EmoteUse).id = id
		_fx.length = WorkerEmotes.LENGTHS[id]
	if _fx != null:
		_fx.model = model
		_fx.sound = _play_sound
		add_child(_fx)
		_fx.begin()
	model.play_emote(id)
	get_tree().call_group("emote_watch", "on_emote", player, id)  # klient zlecenia (host) reaguje
	if player.is_local:
		_begin_camera()
		AwardTracker.local_add("emote_" + id)  # nagrody: browary, fajki...


## cancelled = przerwana (ruch, gleba) - rekwizyty mogą zostać w świecie.
func stop(cancelled: bool) -> void:
	if current == "":
		return
	current = ""
	if _fx != null:
		_fx.finish(cancelled)
		_fx.queue_free()
		_fx = null
	if model != null:
		model.stop_emote()
	if player.is_local:
		_end_camera()


func _process(delta: float) -> void:
	if current != "":
		var prev: float = _t
		_t += delta
		if _fx != null:
			_fx.update(prev, _t)
			if _t >= _fx.length:
				if player.is_local:
					player.request_emote("", false)
				else:
					stop(false)  # właściciel i tak wyśle koniec - na wypadek zgubienia
				return
	_update_camera(delta)


static func fx_script(class_id: String) -> Script:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == class_id:
			return load(c["path"]) as Script
	return null


func _play_sound(sound_name: String) -> void:
	if not _streams.has(sound_name):
		var stream: AudioStream = null
		for ext: String in [".wav", ".ogg", ".mp3"]:
			if ResourceLoader.exists(SOUND_DIR + sound_name + ext):
				stream = load(SOUND_DIR + sound_name + ext) as AudioStream
				break
		_streams[sound_name] = stream
	if _streams[sound_name] == null:
		return
	var sfx: AudioStreamPlayer3D = _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	sfx.stream = _streams[sound_name]
	sfx.pitch_scale = randf_range(0.92, 1.08) if sound_name in RANDOM_PITCH else 1.0
	sfx.play()


# --- Kamera emotki (własna postać) --------------------------------------------------------

## Kamera zza postaci na czas czynności, która nie jest emotką (yaw: 0 = za plecami).
func begin_side_camera(yaw: float, pitch: float, pivot_height: float = CAM_PIVOT_HEIGHT) -> void:
	if not player.is_local:
		return
	_cam_hold = true
	_begin_camera()
	_cam_yaw = yaw
	_cam_pitch = pitch
	_cam_pivot_h = pivot_height


func end_side_camera() -> void:
	if not _cam_hold:
		return
	_cam_hold = false
	if not is_playing():
		_end_camera()


func _begin_camera() -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.top_level = true
		_cam.far = player.camera.far
		_cam.fov = player.camera.fov
		add_child(_cam)
	_cam_return = 0.0
	_cam_yaw = CAM_START_YAW
	_cam_pitch = CAM_START_PITCH
	_cam_pivot_h = CAM_PIVOT_HEIGHT
	_cam.global_transform = player.camera.global_transform
	_cam.make_current()


func _end_camera() -> void:
	if _cam != null and _cam.current:
		_cam_return = 0.3


func _update_camera(delta: float) -> void:
	if _cam == null or not _cam.current:
		return
	if _cam_return > 0.0:
		# Powrót do oczu: dojeżdżamy do kamery FPP i przełączamy.
		_cam_return -= delta
		var eye: Transform3D = player.camera.global_transform
		_cam.global_transform = _cam.global_transform.interpolate_with(eye, 1.0 - exp(-18.0 * delta))
		if _cam_return <= 0.0 or player.is_down() or player.vehicle != null:
			player.camera.make_current()
		return
	var pivot: Vector3 = player.global_position + Vector3.UP * _cam_pivot_h
	var yaw: float = player.global_rotation.y + _cam_yaw
	var dir := Vector3(sin(yaw), 0.0, cos(yaw)) * cos(_cam_pitch) + Vector3.UP * -sin(_cam_pitch)
	var wanted: Vector3 = pivot + dir * CAM_DISTANCE * _free_fraction(pivot, pivot + dir * CAM_DISTANCE)
	var blend: float = 1.0 - exp(-7.0 * delta)
	_cam.global_position = _cam.global_position.lerp(wanted, blend)
	var look := Transform3D(Basis.IDENTITY, _cam.global_position).looking_at(pivot, Vector3.UP)
	_cam.global_basis = _cam.global_basis.slerp(look.basis.orthonormalized(), blend)


## Jaka część drogi od postaci do kamery jest wolna (kamera nie wchodzi w ściany).
func _free_fraction(from: Vector3, to: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	var result: PackedFloat32Array = player.get_world_3d().direct_space_state.cast_motion(query)
	return clampf(result[0], 0.15, 1.0) if result.size() > 0 else 1.0
