class_name Player
extends CharacterBody3D
## Postać FPP: ruch, sprint, skok, kucanie, kamera, przewracanie. Chwytanie jest w Grabber.
##
## SIEĆ: każdy gracz symuluje SWOJĄ postać (jest jej autorytetem), więc sterowanie
## nie ma opóźnienia. Stan (net_*) leci do pozostałych przez MultiplayerSynchronizer,
## a cudze postacie wygładzamy interpolacją.
##
## PRZEWRACANIE ("ragdoll" w wersji FPP): przez `down_duration` sekund gracz nie może
## sterować, kamera opada i przechyla się, a cudza kapsuła leży na boku.
## Przewrócić może uderzenie ciężkiego przedmiotu, upadek z wysoka albo popchnięcie (B).

## Kroki: jeden plik = JEDEN krok. Na każdą nawierzchnię (Surfaces.ALL) pliki
## <nawierzchnia>.wav, <nawierzchnia>_2.wav ... (też .ogg/.mp3) - losowany przy każdym kroku.
const FOOTSTEP_DIR: String = "res://assets/audio/footsteps/"
## Stary dźwięk (2 s chodzenia) - tylko gdy nie ma żadnego z nowych.
const STEP_SOUND: String = "res://assets/audio/footsteps/footstep.mp3"
## Głos i odgłosy postaci: shove (popchnięcie), hurt (przewrócenie) + warianty _2, _3...
const VOICE_DIR: String = "res://assets/audio/player/"
const SOUND_EXTS: Array[String] = [".wav", ".ogg", ".mp3"]

@export_group("Ruch")
@export var walk_speed: float = 4.1
@export var sprint_speed: float = 6.3
@export var crouch_speed: float = 2.2
@export var ground_accel: float = 14.0
@export var air_accel: float = 3.0
@export var jump_velocity: float = 4.5

@export_group("Kamera")
## Bazowa czułość; gracz mnoży ją suwakiem w ustawieniach (Settings.sensitivity_mult).
@export var mouse_sensitivity: float = 0.0025

@export_group("Kucanie")
## Dopasowane do robotnika (model ~1,38 m z kaskiem, oczy pod rondem na ~1,12 m).
@export var stand_height: float = 1.45
@export var crouch_height: float = 1.0
@export var eye_offset: float = 0.13  ## odległość oczu (kamery) od czubka kapsuły

@export_group("Fizyka")
## Siła, z jaką gracz popycha luźne przedmioty, na które wpada.
@export var push_force: float = 1.5

@export_group("Przewracanie")
@export var down_duration: float = 2.5
## Prędkość lądowania [m/s], od której upadek przewraca.
@export var fall_knockdown_speed: float = 9.0
## Zasięg popchnięcia (klawisz B) i czas leżenia popchniętego.
@export var shove_reach: float = 2.0
@export var shove_down_duration: float = 2.0
@export var shove_cooldown: float = 1.0
@export var shove_impulse: float = 5.0

@export_group("Dźwięk kroków")
## Odstęp między krokami [s]: sprint szybciej, kucanie wolniej.
@export var step_interval_walk: float = 0.45
@export var step_interval_sprint: float = 0.3
@export var step_interval_crouch: float = 0.62
## Szybkość odtwarzania dźwięku kroku (1.0 = oryginał; wyżej = szybciej i wyżej).
@export var step_pitch_walk: float = 1.0
@export var step_pitch_sprint: float = 1.2
@export var step_pitch_crouch: float = 0.82
@export var step_volume_db: float = -4.0
## Ciszej przy kucaniu.
@export var crouch_step_volume_db: float = -12.0
## Lądowanie po skoku/upadku jest głośniejsze o tyle dB.
@export var landing_volume_boost_db: float = 5.0

@export_group("Sieć")
@export var remote_smoothing: float = 20.0

@export_group("Spadnięcie z mapy")
## Poniżej tej wysokości gracz wraca na punkt startowy mapy (w Siedzibie: do budynku).
@export var fall_respawn_y: float = -15.0

@export_group("Pojazdy")
## Z jakiej odległości można wsiąść / otworzyć drzwi auta.
@export var interact_reach: float = 3.0
## Kamera 3. osoby za autem: odległość i wysokość.
@export var chase_distance: float = 9.0
@export var chase_height: float = 4.0

## Replikowane do pozostałych graczy:
var net_position: Vector3
var net_yaw: float = 0.0
var net_pitch: float = 0.0
var net_height: float = 1.45
var net_down: bool = false
var net_on_floor: bool = true
var net_holding: bool = false
## Obrót głowy względem ciała (w aucie ciało siedzi nieruchomo, rozgląda się tylko głowa).
var net_head_yaw: float = 0.0

## Wygląd postaci (indeks w CharacterModel.VARIANTS). Losuje host przy spawnie; -1 = losuj lokalnie.
var skin: int = -1
## Warstwa renderowania własnej postaci - kamera FPP jej nie widzi (widać tylko cień i kamerę zza auta).
const OWN_BODY_LAYER: int = 1 << 9
var _model: CharacterModel

var is_local: bool = true
## "Użyj" (E) - tylko u lokalnego gracza.
var interactor: Interactor = null

## Auto, w którym siedzimy (null = idziemy pieszo), i numer miejsca (Van.SEAT_*).
## Miejsca przydziela host (Van.net_seats) - tu tylko za tym nadążamy.
var vehicle: Van = null
var seat: int = -1
## Podpowiedź dla HUD-a ("[E] Wsiądź za kierownicę" itp.).
var interact_hint: String = ""
var _interact_van: Van = null
var _interact_action: String = ""
var _seat_yaw: float = 0.0
var _third_person: bool = false
var _chase_cam: Camera3D
var _chase_fraction: float = 1.0

var _pitch: float = 0.0
var _crouching: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _body_mesh: MeshInstance3D

var _down_timer: float = 0.0
var _down_blend: float = 0.0
var _shove_cd: float = 0.0
## Tylko host (kopia cudzej postaci): kiedy ostatnio zlecono przewrócenie.
var _last_knock_request: float = -100.0

# Kroki (liczone lokalnie u każdego - także dla cudzych postaci, z ich ruchu).
var _step_player: AudioStreamPlayer3D
## Nawierzchnia -> AudioStreamRandomizer z wariantami kroku.
var _step_streams: Dictionary = {}
var _sfx_player: AudioStreamPlayer3D
var _sfx_streams: Dictionary = {}
var _step_timer: float = 0.0
var _last_step_pos: Vector3
var _ground_speed: float = 0.0  ## wygładzona prędkość pozioma (też dla cudzych postaci)
var _sfx_on_floor: bool = true
var _air_time: float = 0.0

# Wejście z bieżącej klatki (patrz _read_input).
var _move_input: Vector2 = Vector2.ZERO
var _jump_pressed: bool = false
var _sprint_held: bool = false
var _crouch_held: bool = false

@onready var head: Node3D = $Head
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var camera: Camera3D = $Head/Camera3D
@onready var grabber: Grabber = $Head/Camera3D/Grabber
@onready var _capsule: CapsuleShape3D = collision.shape as CapsuleShape3D


func _ready() -> void:
	is_local = is_multiplayer_authority()
	Net.register_player(self)
	net_position = global_position
	net_yaw = rotation.y
	net_height = stand_height
	_setup_sync()
	_setup_footsteps()
	_build_model()

	if is_local:
		camera.cull_mask &= ~OWN_BODY_LAYER
		interactor = Interactor.new()
		interactor.name = "Interactor"
		interactor.player = self
		camera.add_child(interactor)
		camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.clear_current(false)
		$HUD.queue_free()
		set_process_unhandled_input(false)
		_build_remote_visual()
	_apply_height(stand_height)


func _exit_tree() -> void:
	Net.unregister_player(self)


func is_down() -> bool:
	return _down_timer > 0.0 if is_local else net_down


func _unhandled_input(event: InputEvent) -> void:
	# Esc obsługuje menu pauzy (ui/pause_menu.gd), tutaj tylko kamera.
	if Settings.input_blocked():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _down_timer > 0.0:
			return
		var sens: float = mouse_sensitivity * Settings.sensitivity_mult
		if vehicle != null:
			_seat_yaw = wrapf(_seat_yaw - event.relative.x * sens, -PI, PI)
			_pitch = clampf(_pitch - event.relative.y * sens, -1.3, 1.3)
			head.rotation.x = _pitch
			return
		rotate_y(-event.relative.x * sens)
		_pitch = clampf(_pitch - event.relative.y * sens, -1.5, 1.5)
		head.rotation.x = _pitch
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_local:
		_remote_update(delta)
		return

	_sync_vehicle_state()
	if Input.is_action_just_pressed("interact") and not Settings.input_blocked() and _down_timer <= 0.0:
		_on_interact()
	if vehicle != null:
		_seated_process(delta)
		return

	_read_input()
	_update_down(delta)
	_shove_cd = maxf(0.0, _shove_cd - delta)
	if Input.is_action_just_pressed("shove") and _down_timer <= 0.0 and _shove_cd <= 0.0 \
			and not Settings.input_blocked():
		_try_shove()

	_update_crouch(delta)

	var was_on_floor: bool = is_on_floor()
	if not was_on_floor:
		velocity.y -= _gravity * delta
	elif _jump_pressed and not _crouching:
		velocity.y = jump_velocity

	var speed: float = walk_speed
	if _crouching:
		speed = crouch_speed
	elif _sprint_held and not grabber.is_holding():
		speed = sprint_speed
	speed *= grabber.get_speed_factor()

	var dir: Vector3 = (global_basis * Vector3(_move_input.x, 0.0, _move_input.y)).normalized()
	var accel: float = ground_accel if is_on_floor() else air_accel
	if _down_timer > 0.0:
		speed = 0.0  # leżymy: hamujemy do zera
		accel = ground_accel * 0.5
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta * maxf(speed, 4.0))
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta * maxf(speed, 4.0))

	var vy_before: float = velocity.y
	if not velocity.is_finite():
		velocity = Vector3.ZERO  # NaN z fizyki - zerujemy, zanim zepsuje pozycję
	move_and_slide()
	if global_position.y < fall_respawn_y or not global_position.is_finite():
		_respawn()
		return
	if not was_on_floor and is_on_floor() and vy_before < -fall_knockdown_speed:
		knock_down(Vector3.ZERO, down_duration)
	_push_bodies()

	net_position = global_position
	net_yaw = rotation.y
	net_pitch = _pitch
	net_height = _capsule.height
	net_down = _down_timer > 0.0
	net_on_floor = is_on_floor()
	net_holding = grabber.is_holding()
	_update_footsteps(delta, net_on_floor)
	_update_interaction()
	_update_model(false)


func _read_input() -> void:
	if _down_timer > 0.0 or Settings.input_blocked():
		_move_input = Vector2.ZERO
		_jump_pressed = false
		_sprint_held = false
		_crouch_held = false
		return
	_move_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_jump_pressed = Input.is_action_just_pressed("jump")
	_sprint_held = Input.is_action_pressed("sprint")
	_crouch_held = Input.is_action_pressed("crouch")


func _update_crouch(delta: float) -> void:
	var want_crouch: bool = _crouch_held
	if _crouching and not want_crouch:
		# Wstajemy tylko jeśli nad głową jest miejsce.
		var extra: float = stand_height - crouch_height
		if test_move(global_transform, Vector3.UP * extra):
			want_crouch = true
	_crouching = want_crouch

	var target_height: float = crouch_height if _crouching else stand_height
	_apply_height(move_toward(_capsule.height, target_height, 6.0 * delta))


## Pozycja głowy/kapsuły zależy od wzrostu i od tego, jak bardzo jesteśmy "przewróceni".
func _apply_height(height: float) -> void:
	_capsule.height = height
	collision.position.y = height * 0.5
	head.position.y = lerpf(height - eye_offset, 0.35, _down_blend)
	head.rotation.z = _down_blend * 1.2
	if _model != null:
		_model.rotation.z = _down_blend * PI * 0.5
		_model.position.y = _down_blend * 0.3
	if _body_mesh != null:
		(_body_mesh.mesh as CapsuleMesh).height = height
		_body_mesh.position.y = lerpf(height * 0.5, 0.4, _down_blend)
		_body_mesh.rotation.z = _down_blend * PI * 0.5


func _push_bodies() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var item := col.get_collider() as Grabbable
		if item != null and item != grabber.held:
			item.request_push(-col.get_normal() * push_force)


# --- Przewracanie ---------------------------------------------------------------

func _update_down(delta: float) -> void:
	if _down_timer > 0.0:
		_down_timer -= delta
	_down_blend = move_toward(_down_blend, 1.0 if _down_timer > 0.0 else 0.0, 3.0 * delta)


## Wykonuje się na kliencie-właścicielu tej postaci.
func knock_down(impulse: Vector3, duration: float) -> void:
	if not is_local or _down_timer > 0.0 or vehicle != null:
		return
	_down_timer = duration
	net_down = true
	velocity += impulse.limit_length(8.0)
	grabber.release()
	_broadcast_sfx("hurt")


## Wołane na HOŚCIE (z uderzenia przedmiotu lub z popchnięcia): przekazuje
## przewrócenie do właściciela postaci.
func request_knockdown(impulse: Vector3, duration: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_knock_request < duration + 0.5:
		return  # już leży (lub dopiero wstał)
	_last_knock_request = now
	var owner_id: int = get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id():
		knock_down(impulse, duration)
	else:
		rpc_knockdown.rpc_id(owner_id, impulse, duration)


@rpc("any_peer", "call_remote", "reliable")
func rpc_knockdown(impulse: Vector3, duration: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return  # przewracać może tylko host
	knock_down(impulse, duration)


# --- Popchnięcie (B) ----------------------------------------------------------------

func _try_shove() -> void:
	var forward: Vector3 = -global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var best_id: int = -1
	var best_dist: float = shove_reach
	for id: int in Net.players:
		var other: Player = Net.players[id]
		if other == self:
			continue
		var to_other: Vector3 = other.global_position - global_position
		to_other.y = 0.0
		var dist: float = to_other.length()
		if dist < best_dist and dist > 0.01 and forward.dot(to_other / dist) > 0.5:
			best_dist = dist
			best_id = id
	if best_id == -1:
		# Nikogo do popchnięcia - może przewrócone auto do postawienia na koła?
		var van: Van = _tipped_van_nearby()
		if van != null:
			_shove_cd = shove_cooldown
			van.request_flip()
		return
	_shove_cd = shove_cooldown
	_broadcast_sfx("shove")
	if multiplayer.is_server():
		_server_shove(multiplayer.get_unique_id(), best_id)
	else:
		rpc_shove.rpc_id(1, best_id)


## Przewrócone auto obok gracza, które da się postawić na koła (B), albo null.
func _tipped_van_nearby() -> Van:
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van != null and van.can_flip_from(global_position):
			return van
	return null


@rpc("any_peer", "call_remote", "reliable")
func rpc_shove(target_id: int) -> void:
	if multiplayer.is_server():
		_server_shove(multiplayer.get_remote_sender_id(), target_id)


func _server_shove(sender_id: int, target_id: int) -> void:
	var sender: Player = Net.get_player(sender_id)
	var target: Player = Net.get_player(target_id)
	if sender == null or target == null or sender == target:
		return
	var offset: Vector3 = target.global_position - sender.global_position
	offset.y = 0.0
	if offset.length() > shove_reach + 1.0:  # zapas na opóźnienie sieci
		return
	target.request_knockdown(offset.normalized() * shove_impulse, shove_down_duration)


# --- Sieć -----------------------------------------------------------------------

func _setup_footsteps() -> void:
	for surface: String in Surfaces.ALL:
		var stream: AudioStream = _load_variants(FOOTSTEP_DIR, surface, 1.06, 1.5)
		if stream != null:
			_step_streams[surface] = stream
	if _step_streams.is_empty() and ResourceLoader.exists(STEP_SOUND):
		var legacy := AudioStreamRandomizer.new()
		legacy.add_stream(-1, load(STEP_SOUND) as AudioStream)
		legacy.random_pitch = 1.06
		_step_streams[Surfaces.CONCRETE] = legacy
	_setup_sfx()
	if _step_streams.is_empty():
		return
	_step_player = AudioStreamPlayer3D.new()
	_step_player.position = Vector3(0, 0.05, 0)  # przy stopach
	_step_player.unit_size = 4.0
	_step_player.max_distance = 25.0
	_step_player.max_polyphony = 3  # kroki mogą na siebie lekko nachodzić
	add_child(_step_player)
	_last_step_pos = global_position


## Kroki w rytmie zależnym od chodu (chód / sprint / kucanie) + głośniejsze lądowanie.
## Działa dla własnej postaci i dla cudzych - chód rozpoznajemy z prędkości ruchu,
## więc nie trzeba przesyłać przez sieć, czy ktoś sprintuje.
func _update_footsteps(delta: float, on_floor: bool) -> void:
	if _step_player == null or delta <= 0.0:
		return
	var moved: Vector3 = global_position - _last_step_pos
	moved.y = 0.0
	_last_step_pos = global_position
	var speed: float = moved.length() / delta
	if speed > 30.0:
		speed = 0.0  # teleport/spawn, nie ruch
	_ground_speed = lerpf(_ground_speed, speed, 0.2)

	var lying: bool = is_down()
	if not on_floor:
		_air_time += delta
	elif not _sfx_on_floor and _air_time > 0.25 and not lying:
		_play_step(_gait(), landing_volume_boost_db)  # lądowanie
		_step_timer = 0.0
	if on_floor:
		_air_time = 0.0
	_sfx_on_floor = on_floor

	if not on_floor or lying or _ground_speed < 0.6:
		_step_timer = 999.0  # po ruszeniu z miejsca pierwszy krok od razu
		return
	var gait: int = _gait()
	var interval: float = [step_interval_walk, step_interval_sprint, step_interval_crouch][gait]
	# Powoli (np. z lodówką w rękach) - kroki rzadsze.
	if gait == 0:
		interval *= clampf(walk_speed * 0.7 / _ground_speed, 1.0, 1.8)
	_step_timer += delta
	if _step_timer >= interval:
		_step_timer = 0.0
		_play_step(gait, 0.0)


## 0 = chód, 1 = sprint, 2 = kucanie.
func _gait() -> int:
	if _capsule.height < stand_height - 0.2:
		return 2
	if _ground_speed > (walk_speed + sprint_speed) * 0.5:
		return 1
	return 0


func _play_step(gait: int, extra_db: float) -> void:
	var surface: String = Surfaces.under(get_world_3d().direct_space_state, global_position, [get_rid()])
	while not _step_streams.has(surface) and Surfaces.FALLBACK.has(surface):
		surface = Surfaces.FALLBACK[surface]
	var stream: AudioStream = _step_streams.get(surface, _step_streams.values()[0])
	if _step_player.stream != stream:
		_step_player.stream = stream
	_step_player.pitch_scale = [step_pitch_walk, step_pitch_sprint, step_pitch_crouch][gait]
	_step_player.volume_db = (crouch_step_volume_db if gait == 2 else step_volume_db) + extra_db
	_step_player.play()


## Wszystkie warianty dźwięku `base` z katalogu (base, base_2, base_3...) w jednym randomizerze
## (losowy wariant + lekka zmiana wysokości i głośności). null = nie ma żadnego pliku.
func _load_variants(dir: String, base: String, pitch: float, volume_db: float) -> AudioStream:
	var r := AudioStreamRandomizer.new()
	r.random_pitch = pitch
	r.random_volume_offset_db = volume_db
	for i in range(1, 13):
		var name_i: String = base if i == 1 else "%s_%d" % [base, i]
		for ext: String in SOUND_EXTS:
			if ResourceLoader.exists(dir + name_i + ext):
				r.add_stream(-1, load(dir + name_i + ext) as AudioStream)
				break
	return r if r.streams_count > 0 else null


# --- Odgłosy postaci (popchnięcie, przewrócenie) --------------------------------------

func _setup_sfx() -> void:
	for sound: String in ["shove", "hurt"]:
		var stream: AudioStream = _load_variants(VOICE_DIR, sound, 1.08, 1.0)
		if stream != null:
			_sfx_streams[sound] = stream
	if _sfx_streams.is_empty():
		return
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.position = Vector3(0, 1.5, 0)  # na wysokości głowy
	_sfx_player.unit_size = 6.0
	_sfx_player.max_distance = 35.0
	_sfx_player.max_polyphony = 2
	add_child(_sfx_player)


## Odgłos tej postaci u wszystkich graczy (woła właściciel postaci).
func _broadcast_sfx(sound: String) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_play_sfx(sound)
	else:
		rpc_sfx.rpc(sound)


@rpc("authority", "call_local", "unreliable")
func rpc_sfx(sound: String) -> void:
	_play_sfx(sound)


func _play_sfx(sound: String) -> void:
	if _sfx_player == null or not _sfx_streams.has(sound):
		return
	_sfx_player.stream = _sfx_streams[sound]
	_sfx_player.play()


func _remote_update(delta: float) -> void:
	# Siedzący gracz: stawiamy go na miejscu w NASZEJ kopii auta (bez opóźnienia i drgań).
	var found: Array = _find_my_seat()
	if not found.is_empty():
		var van: Van = found[0]
		collision.disabled = true
		var seat_t: Transform3D = van.seat_transform(found[1])
		global_basis = seat_t.basis  # ciało przodem do kierunku fotela
		global_position = seat_t.origin
		head.rotation.y = lerp_angle(head.rotation.y, net_head_yaw, 1.0 - exp(-remote_smoothing * delta))
		head.rotation.x = net_pitch
		_apply_height(lerpf(_capsule.height, net_height, 0.3))
		_update_model(true)
		return
	collision.disabled = false
	head.rotation.y = 0.0
	if not net_position.is_finite():
		return  # uszkodzony stan z sieci - zostajemy w ostatnim dobrym miejscu
	var t: float = 1.0 - exp(-remote_smoothing * delta)
	global_position = global_position.lerp(net_position, t)
	rotation.y = lerp_angle(rotation.y, net_yaw, t)
	head.rotation.x = lerpf(head.rotation.x, net_pitch, t)
	_down_blend = move_toward(_down_blend, 1.0 if net_down else 0.0, 3.0 * delta)
	_apply_height(lerpf(_capsule.height, net_height, t))
	_update_footsteps(delta, net_on_floor)
	_update_model(false)


func _setup_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop: String in [":net_position", ":net_yaw", ":net_pitch", ":net_height", ":net_down", ":net_on_floor", ":net_holding", ":net_head_yaw"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "NetSync"
	sync.replication_config = cfg
	sync.replication_interval = 1.0 / 30.0
	# Węzły dodane w kodzie nie dziedziczą autorytetu - ustawiamy go ręcznie.
	sync.set_multiplayer_authority(get_multiplayer_authority())
	add_child(sync)


## Postać (model ze szkieletem) dla każdego gracza. Własną widać tylko w kamerze zza auta i po cieniu.
func _build_model() -> void:
	_model = CharacterModel.new()
	_model.name = "Model"
	add_child(_model)
	var fallback: int = CharacterModel.MAIN_VARIANT if CharacterModel.MAIN_ONLY else randi() % CharacterModel.VARIANTS.size()
	_model.setup(skin if skin >= 0 else fallback)
	if is_local:
		_model.set_render_layers(OWN_BODY_LAYER)


func _update_model(seated: bool) -> void:
	if _model == null:
		return
	var crouch: float = clampf((stand_height - net_height) / maxf(stand_height - crouch_height, 0.01), 0.0, 1.0)
	seated = seated or vehicle != null
	_model.update_state(0.0 if seated else _ground_speed, 0.0 if seated else crouch, net_on_floor,
			net_down, net_holding, seated)
	_model.look_yaw = (_seat_yaw if is_local else net_head_yaw) if seated else 0.0


## Nazwa nad głową cudzej postaci.
func _build_remote_visual() -> void:
	var id: int = get_multiplayer_authority()
	var label := Label3D.new()
	label.text = Net.get_player_name(id)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.005
	label.position = Vector3(0, stand_height + 0.4, 0)
	add_child(label)


# --- Auto ------------------------------------------------------------------------

## [Van, miejsce] albo [] - na podstawie net_seats każdego auta (stan od hosta).
func _find_my_seat() -> Array:
	var my_id: int = get_multiplayer_authority()
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		var i: int = van.seat_of(my_id)
		if i >= 0:
			return [van, i]
	return []


func _sync_vehicle_state() -> void:
	var found: Array = _find_my_seat()
	if found.is_empty():
		if vehicle != null:
			_leave_seat()
	elif found[0] != vehicle or found[1] != seat:
		_enter_seat(found[0], found[1])


func _on_interact() -> void:
	if vehicle != null:
		vehicle.request_exit()
	elif interactor != null and is_instance_valid(interactor.looked_at):
		return  # E obsługuje Interactor (drzwi, brama...)
	elif _interact_van != null and is_instance_valid(_interact_van):
		_interact_van.request_interact(_interact_action)


func _enter_seat(van: Van, seat_index: int) -> void:
	vehicle = van
	seat = seat_index
	collision.disabled = true
	velocity = Vector3.ZERO
	grabber.release()
	_crouching = false
	_seat_yaw = 0.0
	_third_person = false  # kabina ma wnętrze i szyby - domyślnie widok z fotela (V = zza auta)
	_update_camera()


func _leave_seat() -> void:
	var van: Van = vehicle
	var old_seat: int = seat
	vehicle = null
	seat = -1
	collision.disabled = false
	velocity = Vector3.ZERO
	var yaw: float = global_basis.get_euler().y + _seat_yaw  # wysiadamy patrząc tam, gdzie patrzyła głowa
	global_basis = Basis(Vector3.UP, yaw)
	head.rotation.y = 0.0
	_seat_yaw = 0.0
	net_head_yaw = 0.0
	if is_instance_valid(van):
		var points: Array[Vector3] = van.exit_points(old_seat)
		global_position = points[0]
		for p in points:
			if _space_free(p):
				global_position = p
				break
	_third_person = false
	_update_camera()


func _space_free(feet: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = _capsule.radius
	shape.height = stand_height - 0.1  # w pace jest tylko ~1,84 m - bez zapasu by się "nie mieściło"
	query.shape = shape
	query.transform = Transform3D(Basis(), feet + Vector3.UP * (stand_height * 0.5 + 0.02))
	query.collision_mask = 1 | 4
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _seated_process(delta: float) -> void:
	if not is_instance_valid(vehicle):
		_leave_seat()
		return
	if Input.is_action_just_pressed("camera_toggle") and not Settings.input_blocked():
		_third_person = not _third_person
		_update_camera()

	var t: Transform3D = vehicle.seat_transform(seat)
	global_basis = t.basis              # ciało siedzi nieruchomo przodem do kierownicy...
	head.rotation.y = _seat_yaw         # ...a mysz obraca tylko głowę (i kamerę FPP)
	global_position = t.origin
	_apply_height(move_toward(_capsule.height, crouch_height, 6.0 * delta))

	var keys: String = "[%s] Wysiądź   •   [%s] Kamera" % [Settings.event_text("interact"), Settings.event_text("camera_toggle")]
	if seat == Van.SEAT_DRIVER:
		var throttle: float = 0.0
		var steer: float = 0.0
		var handbrake: bool = false
		if not Settings.input_blocked():
			throttle = Input.get_axis("move_back", "move_forward")
			steer = Input.get_axis("move_right", "move_left")
			handbrake = Input.is_action_pressed("jump")
		vehicle.send_drive_input(throttle, steer, handbrake)
		interact_hint = "%d km/h   •   %s/%s gaz/hamulec   •   %s ręczny   •   %s" % [
			roundi(vehicle.speed_kmh()), Settings.event_text("move_forward"), Settings.event_text("move_back"),
			Settings.event_text("jump"), keys]
	else:
		interact_hint = keys

	net_position = global_position
	net_yaw = rotation.y
	net_head_yaw = _seat_yaw
	net_pitch = _pitch
	net_height = _capsule.height
	net_down = false
	net_on_floor = true
	net_holding = false
	_update_model(true)
	_update_chase_cam(delta)


func _update_interaction() -> void:
	interact_hint = ""
	_interact_van = null
	if grabber.is_holding() or _down_timer > 0.0:
		return
	var from: Vector3 = camera.global_position
	var dir: Vector3 = -camera.global_basis.z
	var my_id: int = get_multiplayer_authority()
	var best_distance: float = INF
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van.global_position.distance_to(global_position) > 14.0:
			continue
		var hit: Dictionary = van.find_interaction(from, dir, interact_reach, my_id)
		if not hit.is_empty() and float(hit["distance"]) < best_distance:
			best_distance = hit["distance"]
			_interact_van = van
			_interact_action = hit["id"]
			interact_hint = "[%s]  %s" % [Settings.event_text("interact"), hit["text"]]
	if interact_hint == "" and _tipped_van_nearby() != null:
		interact_hint = "[%s]  Postaw auto na koła" % Settings.event_text("shove")


func _update_camera() -> void:
	if not is_local:
		return
	if vehicle != null and _third_person:
		if _chase_cam == null:
			_chase_cam = Camera3D.new()
			_chase_cam.top_level = true
			_chase_cam.far = 400.0
			add_child(_chase_cam)
			_place_chase_cam(1.0)
		_chase_cam.make_current()
	else:
		camera.make_current()


func _update_chase_cam(delta: float) -> void:
	if _chase_cam != null and _third_person:
		_place_chase_cam(1.0 - exp(-6.0 * delta))


func _place_chase_cam(blend: float) -> void:
	var vt: Transform3D = vehicle.global_transform
	var forward: Vector3 = vt.basis.z
	forward.y = 0.0
	forward = forward.normalized().rotated(Vector3.UP, _seat_yaw)
	var pivot: Vector3 = vt.origin + Vector3.UP * 2.4  # nad dachem kabiny
	var target: Vector3 = vt.origin - forward * chase_distance + Vector3.UP * (chase_height - _pitch * 4.0)
	# Kamera nie wchodzi w ściany: kula leci od auta do celu, a kamera staje tuż przed przeszkodą.
	# Przybliża się od razu, oddala płynnie (bez skakania przy mijaniu słupów).
	var fraction: float = _chase_free_fraction(pivot, target)
	if fraction < _chase_fraction:
		_chase_fraction = fraction
	else:
		_chase_fraction = move_toward(_chase_fraction, fraction, get_physics_process_delta_time() * 1.2)
	var wanted: Vector3 = pivot + (target - pivot) * _chase_fraction
	if _chase_fraction < 0.999:
		blend = maxf(blend, 0.5)  # przy ścianie bez opóźnienia, żeby nie przelecieć przez nią
	_chase_cam.global_position = _chase_cam.global_position.lerp(wanted, blend)
	_chase_cam.look_at(vt.origin + Vector3.UP * 2.0 + forward * 2.0)


## Jaka część drogi od auta do kamery jest wolna (0..1).
func _chase_free_fraction(from: Vector3, to: Vector3) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = 1  # świat (budynki, ściany, płoty)
	var exclude: Array[RID] = [get_rid(), vehicle.get_rid()]
	for child in vehicle.get_children():
		if child is CollisionObject3D:
			exclude.append((child as CollisionObject3D).get_rid())
	query.exclude = exclude
	var result: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	return clampf(result[0], 0.05, 1.0) if result.size() > 0 else 1.0


## Spadliśmy pod mapę: wracamy na swój punkt startowy poziomu (SpawnPoints).
## "Unstuck" z menu pauzy: wysiada z auta, puszcza niesiony przedmiot, wstaje i wraca na
## punkt startowy poziomu. Tylko własna postać (pozycję gracza wysyła jego właściciel).
func unstuck() -> void:
	if not is_local:
		return
	if vehicle != null:
		_leave_seat()
	grabber.release()
	_down_timer = 0.0
	_respawn()


func _respawn() -> void:
	velocity = Vector3.ZERO
	# Gracz siedzi w <poziom>/Players, więc punkty startowe są u "dziadka".
	var level: Node = get_parent().get_parent() if get_parent() != null else null
	var points: Node = level.get_node_or_null("SpawnPoints") if level != null else null
	var target := Vector3(0, 2, 0)
	if points != null and points.get_child_count() > 0:
		var index: int = maxi(0, Net.ready_peers.find(get_multiplayer_authority()))
		target = (points.get_child(index % points.get_child_count()) as Node3D).global_position
	global_position = target + Vector3.UP * 0.1
	_last_step_pos = global_position
	net_position = global_position
