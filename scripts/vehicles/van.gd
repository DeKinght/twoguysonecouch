class_name Van
extends VehicleBody3D
## Dostawczak do przeprowadzek (model z wymiennymi częściami: tools/blender/player_van.py).
##
## - Miejsca są tylko w kabinie: kierowca (lewe drzwi) i pasażerowie (prawe drzwi). Szyby są
##   nieprzezroczyste, a kto wsiądzie, znika (hides_occupants) - proporcje kabiny nie muszą
##   pasować do postaci. Jedzie się z kamerą zza auta, V = widok znad maski.
## - Tylne drzwi otwierają się w dół i robią za rampę (E, patrząc na drzwi).
## - Paka to strefa załadunku dla JobManagera (`cargo_zone`).
##
## SIEĆ (tak jak przedmioty): fizykę jazdy liczy wyłącznie host. Kierowca wysyła
## hostowi swoje wejście (gaz, skręt, ręczny), host jedzie i rozsyła pozycję, a klienci
## tylko interpolują. Miejsca i stan drzwi też zmienia tylko host (gracze proszą RPC).
##
## Koła, kolizję, klapę i dźwięki budujemy w kodzie, więc scena pojazdu to tylko ten skrypt na
## VehicleBody3D. Które części widać i w jakich kolorach - VanStyle (warsztat).

const MODEL: PackedScene = preload("res://assets/models/van/van.glb")
const SHADER: Shader = preload("res://shaders/player_van.gdshader")
## Skala modelu: 1 jednostka = 1,66 m (ładownia 1,66 m wysokości - robotnik się mieści).
const S: float = 1.66
const SOUND_DIR: String = "res://assets/audio/van/"

enum { SEAT_DRIVER, SEAT_PASSENGER }
const SEAT_COUNT: int = 4  ## 0 = kierowca, reszta = pasażerowie

# --- Stawianie na koła (F przy przewróconym aucie) ---
## Auto jest przewrócone, gdy jego "góra" odchyla się od pionu o więcej niż ~60°.
const TIPPED_UP_DOT: float = 0.5
## Przewrócone auto da się postawić tylko, gdy prawie stoi [m/s].
const FLIP_MAX_SPEED: float = 2.0
## Z jakiej odległości od środka auta gracz może je postawić [m] (auto ma ~5 m długości).
const FLIP_REACH: float = 4.5
const FLIP_TIME: float = 1.1
## Na tyle nad ziemią podnosimy auto, zanim opadnie na koła [m].
const FLIP_LIFT: float = 1.6

@export_group("Drivetrain")
@export var vehicle_mass: float = 1800.0
## Siła silnika na każde z dwóch tylnych kół [N] (razem ~3,3 m/s² na pusto).
@export var engine_force_max: float = 3000.0
@export var max_speed_kmh: float = 70.0
@export var reverse_speed_kmh: float = 15.0
## Hamulec (wartość Godota ~ impuls na koło na klatkę; 45 ≈ 6 m/s² przy 1,8 t).
@export var brake_strength: float = 45.0
@export var handbrake_strength: float = 25.0
## Hamowanie silnikiem, gdy nic nie wciskamy.
@export var engine_braking: float = 3.0
## Opór powietrza F = c·v² i toczenia F = c·m·g.
@export var drag_coefficient: float = 2.0
@export var rolling_resistance: float = 0.015

@export_group("Steering")
@export var max_steer: float = 0.6
## Maks. skręt przy prędkości maksymalnej (żeby nie wywracać się na zakrętach).
@export var high_speed_steer: float = 0.14
@export var steer_rate: float = 1.6  ## rad/s
@export var steer_return_rate: float = 2.4

@export_group("Other")
## Od tej prędkości [m/s] potrącony gracz się przewraca.
@export var knock_speed: float = 3.0
## Od tej prędkości [m/s] (z jaką bok auta najeżdża na pieszego) pieszy się przewraca; wolniej
## auto go tylko odpycha (piesi nie są dla aut przeszkodą - bez tego auto by przez nich przenikało).
@export var ped_knock_speed: float = 1.2
@export var door_open_time: float = 0.9
var door_latch: int = LATCH_ROPE
## Po ilu sekundach bez wejścia od kierowcy host uznaje, że puścił pedały.
@export var input_timeout: float = 0.4

@export_group("Sound")
@export var engine_volume_db: float = -4.0
## Prędkości [km/h], przy których skrzynia wrzuca wyższy bieg (do dźwięku i obrotów).
@export var gear_top_speeds: PackedFloat32Array = PackedFloat32Array([16.0, 32.0, 50.0, 72.0])

## Ulepszenia z warsztatu (UpgradeCatalog, stan w Company) - ustawia je apply_upgrades().
## Przedmioty w pace (Grabbable) biorą stąd mnożniki szkód.
var susp_stiffness: float = SUSP_STIFFNESS
var cargo_damage_mult: float = 1.0
var cargo_threshold_mult: float = 1.0
## Opony, napęd, klapa, wysokość zawieszenia i nitro (też z warsztatu).
var tire_grip: float = 2.6
var drive_type: int = DRIVE_REAR
var ride_height: float = 0.0       ## [m] w górę (+) albo w dół (-)
var nitro_force: float = 0.0       ## dodatkowa siła na koło napędowe [N]; 0 = brak butli
var nitro_time: float = 2.5        ## na ile starcza pełna butla [s]
enum { DRIVE_REAR, DRIVE_LOCKED, DRIVE_ALL }
const NITRO_REFILL: float = 22.0   ## ładowanie pustej butli [s]
const NITRO_SPEED: float = 1.3     ## o ile rośnie prędkość maksymalna na nitro
const NITRO_MIN: float = 0.12      ## tyle musi być w butli, żeby odpalić

## Lakier kabiny (i części przy niej) oraz paki - dwa materiały tego samego shadera.
var mat_cab: ShaderMaterial
var mat_box: ShaderMaterial
const FACTORY_CAB: Color = Color(0.93, 0.92, 0.88)
const FACTORY_BOX: Color = Color(0.16, 0.45, 0.27)
var _wheel_mounts: Array[Vector3] = []  ## miejsca mocowania kół fizycznych (tylko host)
var _wheel_lift: Array[float] = []      ## o ile podniesiona jest rysowana siatka koła (_settle_wheels)
var _wheel_center_y: Array[float] = []  ## środek koła w modelu (u klientów koła to zwykłe węzły)
var _wheel_rest_y: Array[float] = []  ## wysokość ośki koła bez ugięcia (tylko host - koła fizyczne)

## Replikowane z hosta:
var net_position: Vector3
var net_rotation: Quaternion = Quaternion.IDENTITY
var fx: VanFx = null
var net_speed: float = 0.0  ## prędkość do przodu [m/s] (koła, prędkościomierz)
var net_steer: float = 0.0
var net_throttle: float = 0.0  ## gaz kierowcy (-1..1) - do dźwięku silnika
var net_door_open: bool = false
var net_nitro: float = 1.0     ## ile zostało w butli (0..1)
var net_boost: bool = false    ## nitro właśnie działa
var net_handbrake: bool = false
## Opony (do dźwięku i śladów): x = pisk w zakręcie, y = tarcie zablokowanych / jadących bokiem, z = 1 na trawie i ziemi.
var net_skid: Vector3 = Vector3.ZERO
var net_lean: int = 0          ## którzy pasażerowie wychylają się z okna (bit = miejsce)
var crew: VanCrew
var _left_seat: Dictionary = {}   ## gracz -> kiedy wstał z fotela (host)
var net_radio: Vector3i = Vector3i(1, 0, -1)   ## [stacja (0 = cisza), segment, komunikat] - VanRadio
var radio: VanRadio
## peer_id na każdym miejscu (0 = wolne).
var net_seats: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])

var net_sync: MultiplayerSynchronizer
var cargo_zone: Area3D
## Połowa szerokości i długości (do omijania przez ruch uliczny).
var obstacle_half: Vector2 = Vector2(1.3, 2.75)
## Gdzie są koła i dokąd sięga nos [m, układ auta]. Skradzione auta (StolenCar) mają swoje.
var wheel_radius: float = WHEEL_RADIUS_U * S
var axle_front: float = AXLE_F_U * S
var axle_rear: float = AXLE_R_U * S
var half_track: float = TRACK_U * S
var nose: float = 1.62 * S
var cam_scale: float = 1.0               ## jak daleko stoi kamera zza auta (1 = jak za busem)

var _door: AnimatableBody3D
## Tylna ściana paki przy zamkniętej klapie: kształt samego auta, więc jedzie dokładnie z nim. Przy otwartej
## wyłączona, a kolizję ma wtedy ruchoma klapa (_door_shape) jako rampa.
var _rear_wall: CollisionShape3D
var _door_shape: CollisionShape3D
var _door_angle: float = 0.0  ## 0 = zamknięte, 1 = otwarte
var _door_mesh: Node3D
var _rattle_t: float = 0.0    ## klapa grzechocze jeszcze tyle sekund
var _rope_left: float = -1.0  ## host: ile jeszcze jazdy wytrzyma sznurek [s] (< 0 = dopiero związany)
var _rope_warned: bool = false
var _wheels: Array[VehicleWheel3D] = []
var _wheel_front: Array[bool] = []  ## czy koło (siatka) jest skrętne - też u klientów
var _wheel_meshes: Array[Node3D] = []
var _wheel_spin: float = 0.0
var _bump_area: Area3D
var _bump_timer: float = 0.0
var _guard_shape: CollisionShape3D  ## kolizja orurowania / tarana przed zderzakiem
var _start_transform: Transform3D
var _flip_t: float = -1.0  ## postęp stawiania na koła (host), -1 = nie stawiamy
var _flip_from: Transform3D
var _flip_to: Transform3D

var sound: VanSound
# Tylko host: poślizg i uderzenia.
var _drift_amount: float = 0.0        ## 0..1: na ile tył stracił przyczepność (ręczny)
var _wheel_grip: Array[float] = []    ## przyczepność każdego koła z warsztatu
var _impact_vel: Vector3 = Vector3.ZERO
var _impact_wait: float = 1.0
var _surface_wait: float = 0.0
var _on_loose: bool = false

# Tylko host: ostatnie wejście kierowcy.
var _in_throttle: float = 0.0
var _in_steer: float = 0.0
var _in_handbrake: bool = false
var _in_nitro: bool = false
var _in_stamp: float = -100.0
# Tylko host - statystyki do nagród (AwardTracker): prędkość z poprzedniej klatki i przerwa
# między liczonymi zderzeniami.
var _crash_prev_vel: Vector3 = Vector3.ZERO
var _crash_cd: float = 0.0
## Nagła zmiana prędkości poziomej w jednej klatce [m/s], od której liczymy "dzwona".
const CRASH_DV: float = 4.0
## Drift: ręczny przy prędkości ponad tyle [km/h].
const DRIFT_MIN_KMH: float = 25.0

# Wymiary w jednostkach modelu (mnożone przez S). Oś +Z = przód auta.
const WHEEL_RADIUS_U: float = 0.3
const SUSP_REST: float = 0.3
const SUSP_STIFFNESS: float = 30.0
const CARGO_FLOOR_U: float = 0.5
const CARGO_CEIL_U: float = 1.5
const CARGO_HALF_W_U: float = 0.55
const CARGO_BACK_U: float = -1.6
const CARGO_FRONT_U: float = 0.36
const HINGE_U: Vector3 = Vector3(0.0, 0.5, -1.55)

## Zamek klapy (ulepszenie "Klapa").
const LATCH_ROPE: int = 0
const LATCH_GAS: int = 1
const LATCH_HYDRO: int = 2
const LATCH_KMH: float = 40.0                     ## sznurek i siłowniki puszczają, gdy bus uderza w coś szybciej niż tyle
const LATCH_JOLT: float = 3.0                     ## i naprawdę nim szarpnie [m/s]: krawężnik i poślizg dają do 0,3, małe auto przy 40 km/h 3,6
const ROPE_HOLDS: Vector2 = Vector2(50.0, 190.0)  ## po tylu sekundach jazdy sznurek puszcza sam (ostre zakręty luzują go szybciej)
const ROPE_SAVED: Vector2 = Vector2(8.0, 25.0)    ## tyle jeszcze potrzyma, gdy kierowca zwolni, słysząc grzechot
const ROPE_RATTLE: float = 2.2                    ## tyle wcześniej klapa zaczyna grzechotać [s]
const ROPE_CALM_KMH: float = 30.0                 ## kto w tym czasie zwolni poniżej, uratuje klapę
const ROPE_MIN_KMH: float = 15.0                  ## wolniej sznurek się nie luzuje
const LATCH_LINES: Dictionary = {
	"sam": ["The tailgate opened by itself. The string had enough", "The string came undone. Nobody admits to tying it", "The tailgate went out for some air"],
	"dzwon": ["One crash and no more string. The tailgate's down", "The string snapped, the tailgate's open"],
	"gaz": ["The struts didn't survive that crash. The tailgate's open", "The tailgate popped off its latch"],
}
## Poniżej tej wysokości auto uznajemy za spadnięte z mapy i stawiamy z powrotem na starcie.
const FALL_Y: float = -15.0
## Zakręty: przeciążenie boczne [m/s²], do którego pozwala skręt, i stabilizator przechyłu.
const CORNER_ACCEL: float = 9.0
const ROLL_STIFFNESS: float = 22.0
const ROLL_DAMPING: float = 2.5
## Najwięcej o tyle podnosimy rysowane koło, żeby nie tonęło w ziemi [m].
const WHEEL_SINK_MAX: float = 0.12
## Ręczny: ile bocznej przyczepności zostaje z tyłu, jak długo wraca [s], skręt i kąt poślizgu [rad].
const DRIFT_GRIP: float = 0.20
const DRIFT_RECOVER: float = 1.1
const DRIFT_STEER: float = 0.34
const DRIFT_MAX_ANGLE: float = 0.8
const DRIFT_SPIN: float = 1.8       ## najszybszy obrót w poślizgu [rad/s]
## Pomoc jak w grach zręcznościowych: skręt na ręcznym zarzuca tył także przy miejskich prędkościach,
## a gaz w poślizgu pcha auto tam, gdzie jedzie (nie traci całego rozpędu).
const DRIFT_KICK: float = 10.0
const DRIFT_PUSH: float = 3.0
const DRIFT_FRONT_GRIP: float = 0.45   ## tyle przyczepności zostaje z przodu - auto sunie, zamiast ciasno skręcać
## Osie kół w modelu (player_van.py): z przedniej i tylnej, połowa rozstawu.
const AXLE_F_U: float = 1.01
const AXLE_R_U: float = -0.61
const TRACK_U: float = 0.665
## Oko kamery "znad maski" (V) - przed przednią szybą.
const HOOD_EYE_U: Vector3 = Vector3(0.0, 1.06, 1.4)


func _ready() -> void:
	add_to_group("vehicles")
	process_physics_priority = -1  # przed graczami, żeby siedzący brali aktualną pozycję auta
	mass = vehicle_mass
	collision_layer = 1      # jak świat: gracze i przedmioty się od nas odbijają
	collision_mask = 1 | 4   # świat + przedmioty (graczy wykrywa _bump_area)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.3, 0.15)  # nisko (ciężkie podwozie), żeby nie przewracać się na zakrętach
	can_sleep = false
	# Bez domyślnego tłumienia Godota (0,1/s = kilka tysięcy N przy 60 km/h) - opory liczymy sami.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0

	var visual: Node3D = MODEL.instantiate()
	visual.name = "Model"
	visual.scale = Vector3.ONE * S
	add_child(visual)
	_build_wheels(visual)
	_build_door(visual)
	_build_collision()
	_build_materials(visual)
	_build_zones()
	_build_audio()
	crew = VanCrew.new()   # robota pasażera
	crew.name = "Crew"
	add_child(crew)
	if not has_method("send_fork_input"):   # wózek widłowy nie ma radia
		radio = VanRadio.new()
		radio.name = "Radio"
		add_child(radio)
		if multiplayer.is_server():
			net_radio.y = randi() % 100 * 2   # każde zlecenie zaczyna od innego kawałka
	var style := VanStyle.new()  # okleina, szyby, reflektory, tablice, felgi, klakson (warsztat)
	style.name = "Style"
	add_child(style)
	LampGate.mark_car.call_deferred(self)

	net_position = global_position
	net_rotation = global_basis.get_rotation_quaternion()
	_start_transform = global_transform
	_setup_sync()
	Company.changed.connect(apply_upgrades)
	apply_upgrades()

	if multiplayer.is_server():
		Net.peer_left.connect(_server_free_seats_of)
		_set_brakes(engine_braking * 4.0, engine_braking * 4.0)  # zaparkowany stoi na hamulcu
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_mask = 0            # auto tylko jedzie za hostem: zderzenia liczy on, a gracze i ragdolle same na nie wpadają (ich maska)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if global_position.y < FALL_Y:
			_server_reset_position()
		if _parked(delta):
			_animate_door(delta)
			return
		if _flip_t >= 0.0:
			_server_flip_step(delta)
		else:
			_server_drive(delta)
		_server_impacts(delta)
		_server_rope(delta)
		_server_skid(delta)
		_server_knock_players(delta)
		if AwardTracker.active:
			_server_track_awards(delta)
		net_position = global_position
		net_rotation = global_basis.get_rotation_quaternion()
		net_speed = linear_velocity.dot(global_basis.z)
		net_steer = steering
		net_throttle = _in_throttle
	else:
		if global_position.distance_to(net_position) > 15.0:
			global_transform = Transform3D(Basis(net_rotation), net_position)  # teleport (parking)
		else:
			var t: float = 1.0 - exp(-18.0 * delta)
			var turn: Quaternion = global_basis.get_rotation_quaternion()
			if global_position.distance_squared_to(net_position) > 0.000001 or turn.angle_to(net_rotation) > 0.0005:
				global_position = global_position.lerp(net_position, t)
				global_basis = Basis(turn.slerp(net_rotation, t))
		_client_wheel_visuals(delta)
	_animate_door(delta)


## Host: auto, w którym nikt nie siedzi, zasypia. Zawieszenie drży o ułamki milimetra bez końca, a każdy taki ruch kazał lampom
## w Siedzibie rysować cienie od nowa. Uderzenie albo kierowca budzi je od razu.
const REST_AFTER: float = 1.5
var _still_t: float = 0.0


func _parked(delta: float) -> bool:
	if driver_id() != 0 or _flip_t >= 0.0 or not is_zero_approx(net_nitro - 1.0) and nitro_force > 0.0 or _bumper_near():
		_still_t = 0.0
		_rest_ok = false
		if can_sleep:
			can_sleep = false
			sleeping = false
			_hold_still(false)
		return false
	if sleeping or _held:
		return true
	can_sleep = false
	_still_t = _still_t + delta if linear_velocity.length() < 0.07 and angular_velocity.length() < 0.07 else 0.0
	_rest_ok = _still_t >= REST_AFTER if load_.is_empty() else _load_calm(delta)
	_rest_try -= delta
	if not _rest_ok or _rest_try > 0.0:
		return false
	_rest_try = Grabbable.DOZE_AGAIN
	return Grabbable.doze_with(self)      # razem z tym, co leży tuż obok auta


var _rest_ok: bool = false            ## auto i ładunek stoją dość długo, żeby zasnąć
var _rest_try: float = 0.0


func can_rest() -> bool:
	return _rest_ok


## Dokąd sięga bryła auta (świat), z zapasem, z jakim silnik łączy ciała w pary.
func reach() -> AABB:
	var box := AABB()
	for node: Node in get_children():
		var c := node as CollisionShape3D
		if c != null and c.shape != null and not c.disabled:
			var part: AABB = global_transform * (c.transform * c.shape.get_debug_mesh().get_aabb())
			box = part if box.size == Vector3.ZERO else box.merge(part)
	return box.grow(Grabbable.DOZE_NEAR)


func rest_now() -> void:
	for it: Grabbable in load_:         # wszystko w tej samej chwili: jedna drżąca rzecz budziłaby całą resztę
		it.linear_velocity = Vector3.ZERO
		it.angular_velocity = Vector3.ZERO
		it.sleeping = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	can_sleep = true
	sleeping = true
	_hold_still(true)


## Rzeczy na pace (dopisują się same) -> gdzie były na początku spokojnej chwili (układ auta). Pełna paka trzęsła się i liczyła
## zderzenia bez końca także na parkingu: resory budziły ładunek, a ładunek resory.
var load_: Dictionary[Grabbable, Vector3] = {}
const LOAD_REST: float = 2.0
const LOAD_MOVE: float = 0.03       ## tyle może się przesunąć w LOAD_REST i dalej uchodzi za spokojną [m]
var _load_t: float = 0.0


func _load_calm(delta: float) -> bool:
	if load_.keys().any(func(it: Variant) -> bool: return not is_instance_valid(it)):
		var left: Dictionary[Grabbable, Vector3] = {}      # usuniętej rzeczy erase() ze słownika z typem nie wykreśli
		for it: Variant in load_.keys():
			if is_instance_valid(it):
				left[it] = load_[it]
		load_ = left
	var inv: Transform3D = global_transform.affine_inverse()
	_load_t += delta
	var calm: bool = linear_velocity.length() < 0.25 and angular_velocity.length() < 0.25
	for it: Grabbable in load_:
		if it.holder_count > 0 or it.freeze or ((inv * it.global_position).distance_squared_to(load_[it]) > LOAD_MOVE * LOAD_MOVE and not it.is_stuck()):
			calm = false
			break
	if not calm:
		_load_t = 0.0
		for it: Grabbable in load_:
			load_[it] = inv * it.global_position
		return false
	return _load_t >= LOAD_REST


var _held: bool = false


## Wózek widłowy musi być do tego zamrożony (Forklift) - jego widły to osobne ciało, które stale go budzi.
func _hold_still(_on: bool) -> void:
	pass


func _bumper_near() -> bool:
	return false


var _cargo_shut: bool = false         ## paka zamknięta, a patrzący jest na zewnątrz


## Czy rzeczy w punkcie `at` nie widać, bo leży w zamkniętej pace (na dachu busa widać ją zawsze).
func hides(at: Vector3) -> bool:
	var p: Vector3 = to_local(at)
	return _cargo_shut and absf(p.x) < CARGO_HALF_W_U * S and p.z > CARGO_BACK_U * S and p.z < CARGO_FRONT_U * S \
			and p.y > (CARGO_FLOOR_U - 0.05) * S and p.y < CARGO_CEIL_U * S


func _process(delta: float) -> void:
	_cargo_shut = _door_angle <= 0.0 and _rattle_t <= 0.0
	if _cargo_shut:
		for cam: Camera3D in Couch.eyes():
			_cargo_shut = _cargo_shut and not is_in_cargo(cam.global_position)
	if not sleeping and not _held:
		_settle_wheels(delta)


## Koła fizyczne Godota rysują się kilka cm pod ziemią - podnosimy same siatki tak, żeby opona
## stała na punkcie styku. Tylko wygląd (host); u klientów koła są tam, gdzie w modelu.
func _settle_wheels(delta: float) -> void:
	var up: Vector3 = global_basis.y
	for i in _wheels.size():
		var w: VehicleWheel3D = _wheels[i]
		var lift: float = 0.0
		if w.is_in_contact():
			lift = clampf(_radius_of(i) - (w.global_position - w.get_contact_point()).dot(up), 0.0, WHEEL_SINK_MAX)
		_wheel_lift[i] = lerpf(_wheel_lift[i], lift, 1.0 - exp(-20.0 * delta))
		_wheel_meshes[i].global_position = w.global_position + up * _wheel_lift[i]


func _radius_of(_wheel: int) -> float:
	return wheel_radius


# --- API dla graczy ---------------------------------------------------------------

## Firmowy bus (jedyny z paką, zleceniami i warsztatem). Wózek widłowy i skradzione auta - nie.
func is_company_van() -> bool:
	return true


## Kolor odłamków przy dzwonie.
func paint_color() -> Color:
	var paint: Color = Company.van_params().get("cab_color", Color(0, 0, 0, 0))
	return paint if paint.a > 0.5 else Color(0.8, 0.78, 0.74)


## Miejsce danego gracza albo -1.
func seat_of(peer_id: int) -> int:
	return net_seats.find(peer_id) if peer_id != 0 else -1


func driver_id() -> int:
	return net_seats[SEAT_DRIVER]


func speed_kmh() -> float:
	return absf(net_speed) * 3.6


## Siedzący znikają (nieprzezroczyste szyby), a kamera domyślnie jest za autem.
## Wózek widłowy jest odkryty, więc tam kierowcę widać.
func hides_occupants() -> bool:
	return true


## Gdzie "siedzi" gracz (forward = -Z bazy). Postaci nie widać, więc liczy się tylko oko
## (0,9 m nad stopami): kamera V patrzy znad maski.
func seat_transform(seat: int) -> Transform3D:
	if crew != null and crew.leaning(seat):
		return crew.window_transform()
	return global_transform * Transform3D(Basis(Vector3.UP, PI), HOOD_EYE_U * S - Vector3(0.0, 0.9, 0.0))


## Punkty wysiadania (kilka, na wypadek gdyby pierwszy był zastawiony).
func exit_points(seat: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var side: float = 1.0 if seat == SEAT_DRIVER else -1.0  # kierowca wysiada w lewo (+X)
	pts.append(Vector3((0.75 * S + 0.6) * side, 0.1, 0.9 * S))
	pts.append(Vector3((0.75 * S + 0.6) * side, 0.1, -0.3 * S))
	pts.append(Vector3((0.75 * S + 0.6) * -side, 0.1, 0.9 * S))
	pts.append(Vector3(0, 0.1, 1.65 * S + 0.8))
	pts.append(Vector3(0, 0.1, CARGO_BACK_U * S - 3.2))  # za rampą
	var out: Array[Vector3] = []
	for p in pts:
		out.append(global_transform * p)
	return out


## Parametry z zamontowanych części (u każdego gracza; fizykę i tak liczy host).
func apply_upgrades() -> void:
	var p: Dictionary = Company.van_params()
	max_speed_kmh = p["max_speed_kmh"]
	engine_force_max = p["engine_force_max"]
	brake_strength = p["brake_strength"]
	max_steer = p["max_steer"]
	high_speed_steer = p["high_speed_steer"]
	cargo_damage_mult = p["cargo_damage_mult"]
	cargo_threshold_mult = p["cargo_threshold_mult"]
	susp_stiffness = p["susp_stiffness"]
	drag_coefficient = p["drag_coefficient"]
	door_open_time = p["door_time"]
	door_latch = int(p["door_latch"])
	engine_volume_db = p["engine_volume_db"]
	tire_grip = p["tire_grip"]
	drive_type = int(p["drive"])
	ride_height = p["ride_height"]
	nitro_force = p["nitro_force"]
	nitro_time = p["nitro_time"]
	var sag: float = 9.8 / (2.0 * susp_stiffness)
	for i in _wheels.size():
		var w: VehicleWheel3D = _wheels[i]
		w.suspension_stiffness = susp_stiffness
		# Godot czyta miejsce koła tylko przy wejściu do drzewa, więc po zmianie zawieszenia trzeba
		# je włożyć od nowa. Zawsze z zapamiętanego miejsca: w czasie jazdy transform węzła to
		# chwilowe położenie koła (ugięte, obrócone, skręcone) - wzięte za montaż wyrywa je z nadkola.
		var mount: Vector3 = Vector3(_wheel_mounts[i].x, _wheel_rest_y[i] - sag - ride_height, _wheel_mounts[i].z)
		if not mount.is_equal_approx(_wheel_mounts[i]):
			_wheel_mounts[i] = mount
			remove_child(w)
			w.transform = Transform3D(Basis.IDENTITY, mount)
			add_child(w)
		w.use_as_traction = not _wheel_front[i] or drive_type == DRIVE_ALL
		# Szpera: tył lepiej trzyma się drogi (mniej buksowania na wyjściu z zakrętu).
		_wheel_grip[i] = tire_grip * (1.12 if drive_type == DRIVE_LOCKED and not _wheel_front[i] else 1.0)
		w.wheel_friction_slip = _wheel_grip[i]
	if _wheels.is_empty():
		for i in _wheel_meshes.size():
			_wheel_meshes[i].position.y = _wheel_center_y[i] - ride_height
	if _guard_shape != null:
		var guard: int = int(p["bumper"])
		_guard_shape.disabled = guard < 2
		var depth: float = 0.27 if guard == 3 else 0.14
		(_guard_shape.shape as BoxShape3D).size = Vector3(1.42, 0.42, depth) * S
		_guard_shape.position = Vector3(0.0, 0.32, 1.6 + depth * 0.5) * S
	preview_paint(p["cab_color"], p["box_color"])


## Lakier kabiny i paki (warsztat pokazuje nim też podgląd przed kupnem). Alfa 0 = fabryczny.
func preview_paint(cab: Color, box: Color) -> void:
	if mat_cab == null:
		return
	mat_cab.set_shader_parameter("paint", FACTORY_CAB if cab.a < 0.5 else cab)
	mat_box.set_shader_parameter("paint", FACTORY_BOX if box.a < 0.5 else box)


## Najbliższa akcja w promieniu wzroku: {id, text, distance} albo pusty słownik.
func find_interaction(from: Vector3, dir: Vector3, reach: float, peer_id: int) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = INF
	for entry: Dictionary in _interaction_points(peer_id, is_in_cargo(from - Vector3.UP)):
		var p: Vector3 = global_transform * (entry["pos"] as Vector3)
		var along: float = (p - from).dot(dir)
		if along < 0.0 or along > reach:
			continue
		var off: float = (from + dir * along).distance_to(p)
		if off > float(entry["radius"]):
			continue
		var score: float = off + along * 0.1
		if score < best_score:
			best_score = score
			best = {"id": entry["id"], "text": entry["text"], "distance": along}
	return best


func request_interact(action: String) -> void:
	if multiplayer.is_server():
		_server_interact(multiplayer.get_unique_id(), action)
	else:
		rpc_interact.rpc_id(1, action)


func request_exit() -> void:
	request_interact("exit")


## Leży na boku / na dachu (u każdego gracza - pozycja auta jest replikowana).
func is_tipped() -> bool:
	return global_basis.y.normalized().dot(Vector3.UP) < TIPPED_UP_DOT


## Czy gracz stojący w `from` może teraz postawić auto na koła (B).
func can_flip_from(from: Vector3) -> bool:
	if not is_tipped() or _flip_t >= 0.0 or absf(net_speed) > FLIP_MAX_SPEED:
		return false
	var off: Vector3 = from - global_position
	off.y = 0.0
	return off.length() <= FLIP_REACH


func request_flip() -> void:
	if multiplayer.is_server():
		_server_start_flip(multiplayer.get_unique_id())
	else:
		rpc_flip.rpc_id(1)


## Kierowca woła co klatkę fizyki.
func send_drive_input(throttle: float, steer: float, handbrake: bool) -> void:
	if multiplayer.is_server():
		_server_set_input(multiplayer.get_unique_id(), throttle, steer, handbrake)
	else:
		rpc_drive_input.rpc_id(1, throttle, steer, handbrake)


## Kierowca trzyma nitro (Shift). Woła co klatkę fizyki, tylko gdy auto ma butlę.
func send_nitro(on: bool) -> void:
	if multiplayer.is_server():
		_server_set_nitro(multiplayer.get_unique_id(), on)
	else:
		rpc_nitro.rpc_id(1, on)


## Kogo obciążyć za szkodę przedmiotu, którego nikt nie trzyma: kierowcę, jeśli
## przedmiot jedzie w pace. 0 = nikogo.
func blame_for_item(item: Node3D) -> int:
	if driver_id() == 0 or cargo_zone == null:
		return 0
	return driver_id() if is_in_cargo(item.global_position) else 0


## Czy punkt (np. stopy gracza) jest w pace.
func is_in_cargo(world_point: Vector3) -> bool:
	var p: Vector3 = global_transform.affine_inverse() * world_point
	return absf(p.x) < CARGO_HALF_W_U * S + 0.1 and p.z > CARGO_BACK_U * S - 0.2 \
			and p.z < CARGO_FRONT_U * S and p.y > CARGO_FLOOR_U * S - 0.5


## Ile trzeba przesunąć punkt (układ auta), żeby był w środku paki. Zero = jest w środku.
func out_of_box(p: Vector3) -> Vector3:
	var low := Vector3(-CARGO_HALF_W_U, CARGO_FLOOR_U, HINGE_U.z) * S
	var high := Vector3(CARGO_HALF_W_U, CARGO_CEIL_U, CARGO_FRONT_U) * S
	return p.clamp(low, high) - p


# --- RPC (wykonują się na hoście) -------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func rpc_flip() -> void:
	if multiplayer.is_server():
		_server_start_flip(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func rpc_interact(action: String) -> void:
	if multiplayer.is_server():
		_server_interact(multiplayer.get_remote_sender_id(), action)


## Leci co krok fizyki, więc zwykłe "unreliable": "unreliable_ordered" Steam wysyła jak ważne wiadomości (TrafficManager._rpc_state).
@rpc("any_peer", "call_remote", "unreliable")
func rpc_drive_input(throttle: float, steer: float, handbrake: bool) -> void:
	if multiplayer.is_server():
		_server_set_input(multiplayer.get_remote_sender_id(), throttle, steer, handbrake)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_nitro(on: bool) -> void:
	if multiplayer.is_server():
		_server_set_nitro(multiplayer.get_remote_sender_id(), on)


func _server_set_nitro(peer_id: int, on: bool) -> void:
	if peer_id == driver_id():
		_in_nitro = on


func _server_interact(peer_id: int, action: String) -> void:
	var seats := net_seats.duplicate()
	if action == "exit":
		var i: int = seats.find(peer_id)
		if i >= 0:
			seats[i] = 0
			_left_seat[peer_id] = Time.get_ticks_msec()
	elif action == "door":
		net_door_open = not net_door_open
	elif action.begins_with("seat"):
		var i: int = int(action.substr(4))
		# Pasażer zajmuje pierwsze wolne miejsce (dwóch mogło wcisnąć E naraz).
		while i > SEAT_DRIVER and i < SEAT_COUNT - 1 and seats[i] != 0:
			i += 1
		if i >= 0 and i < SEAT_COUNT and seats[i] == 0 and seats.find(peer_id) == -1:
			seats[i] = peer_id
	net_seats = seats


func _server_set_input(peer_id: int, throttle: float, steer: float, handbrake: bool) -> void:
	if peer_id != driver_id():
		return
	_in_throttle = clampf(throttle, -1.0, 1.0)
	_in_steer = clampf(steer, -1.0, 1.0)
	_in_handbrake = handbrake
	_in_stamp = Time.get_ticks_msec() / 1000.0


func _server_free_seats_of(peer_id: int) -> void:
	var seats := net_seats.duplicate()
	var i: int = seats.find(peer_id)
	if i >= 0:
		seats[i] = 0
		net_seats = seats


# --- Jazda (host) ---------------------------------------------------------------------

func _server_drive(delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var has_driver: bool = driver_id() != 0
	if not has_driver or now - _in_stamp > input_timeout:
		_in_throttle = 0.0
		_in_steer = 0.0
		_in_handbrake = false
		_in_nitro = false

	var forward: Vector3 = global_basis.z
	var speed: float = linear_velocity.dot(forward)  # + do przodu, - do tyłu
	var max_fwd: float = max_speed_kmh / 3.6
	var max_rev: float = reverse_speed_kmh / 3.6

	# Nitro: działa przy gazie, dopóki coś jest w butli; potem powoli się ładuje.
	var want_boost: bool = _in_nitro and nitro_force > 0.0 and _in_throttle > 0.05 and speed > -0.5
	net_boost = want_boost and net_nitro > (0.0 if net_boost else NITRO_MIN)
	if net_boost:
		net_nitro = maxf(0.0, net_nitro - delta / nitro_time)
		max_fwd *= NITRO_SPEED
	else:
		net_nitro = minf(1.0, net_nitro + delta / NITRO_REFILL)

	var force: float = 0.0
	var brake_value: float = 0.0
	if _in_throttle > 0.05:
		if speed < -0.5:
			brake_value = brake_strength * _in_throttle  # jedziemy do tyłu - W hamuje
		else:
			force = _pull(speed, max_fwd, engine_force_max + (nitro_force if net_boost else 0.0)) * _in_throttle
	elif _in_throttle < -0.05:
		if speed > 0.5:
			brake_value = brake_strength * -_in_throttle  # jedziemy do przodu - S hamuje
		else:
			force = -engine_force_max * 0.6 * -_in_throttle * _torque_curve(-speed / max_rev)
	else:
		brake_value = engine_braking if has_driver else engine_braking * 4.0
	engine_force = force * (0.5 if drive_type == DRIVE_ALL else 1.0)  # ta sama moc na 4 koła
	# Ręczny blokuje tylne koła (przy prędkości zarzuca tyłem).
	_set_brakes(brake_value, maxf(brake_value, handbrake_strength if _in_handbrake else 0.0))

	_drift(delta, speed)

	# Skręt: im szybciej, tym mniejszy maksymalny kąt; powrót do zera szybszy.
	var speed_ratio: float = clampf(absf(speed) / max_fwd, 0.0, 1.0)
	var steer_limit: float = lerpf(max_steer, high_speed_steer, speed_ratio)
	# Na ręcznym i w poślizgu koła skręcają mocniej (wejście bokiem, kontra).
	steer_limit = lerpf(minf(steer_limit, _corner_steer(speed)), DRIFT_STEER, _drift_amount)
	var target: float = _in_steer * steer_limit
	var rate: float = steer_rate if absf(target) > absf(steering) else steer_return_rate
	steering = move_toward(steering, target, rate * delta)

	_stabilize()

	# Opory: powietrze (rośnie z kwadratem prędkości) i toczenie.
	var v: Vector3 = linear_velocity
	v.y = 0.0
	if v.length() > 0.1:
		apply_central_force(-v.normalized() * resistance(v.length(), drag_coefficient, rolling_resistance, mass))


## Największy skręt, przy którym zakręt nie przeciąża auta bardziej niż CORNER_ACCEL (razy opony
## i prowadzenie z warsztatu) - wysoki van przy pełnej prędkości inaczej się kładzie.
func _corner_steer(speed: float) -> float:
	var accel: float = CORNER_ACCEL * high_speed_steer / 0.14 * tire_grip / 2.6
	return atan((axle_front - axle_rear) * accel / maxf(speed * speed, 1.0))


## Jazda bokiem: ręczny blokuje tylne koła i zabiera im przyczepność boczną, więc ze skrętem tył
## wyjeżdża. Po puszczeniu przyczepność wraca przez DRIFT_RECOVER s - z gazem i kontrą da się
## poślizg przeciągnąć. Powyżej DRIFT_MAX_ANGLE auto samo hamuje obrót, żeby nie robić bączków.
func _drift(delta: float, speed: float) -> void:
	net_handbrake = _in_handbrake
	var active: bool = _in_handbrake and absf(speed) > 3.0
	_drift_amount = move_toward(_drift_amount, 1.0 if active else 0.0, delta / (0.1 if active else DRIFT_RECOVER))
	for i in _wheels.size():
		_wheels[i].wheel_friction_slip = _wheel_grip[i] * lerpf(1.0, DRIFT_FRONT_GRIP if _wheel_front[i] else DRIFT_GRIP, _drift_amount)
	if _drift_amount <= 0.0:
		return
	var side: float = linear_velocity.dot(global_basis.x)
	var angle: float = atan2(absf(side), maxf(absf(speed), 0.5))
	var wheels: int = wheels_down()
	if active and speed > 0.0 and absf(_in_steer) > 0.2 and wheels >= 3 and angle < DRIFT_MAX_ANGLE * 0.8:
		var want: float = DRIFT_SPIN * _in_steer * clampf(speed / 10.0, 0.4, 1.0)
		apply_torque(Vector3.UP * (want - angular_velocity.y) * mass * DRIFT_KICK)
	if _in_throttle > 0.05 and angle > 0.15 and wheels >= 3:
		apply_central_force(Vector3(linear_velocity.x, 0.0, linear_velocity.z).normalized() * mass * DRIFT_PUSH * _drift_amount)
	# Dozwolone tempo obrotu maleje, im bardziej bokiem już jedzie (nadmiar zdejmuje moment).
	if angular_velocity.y * side < 0.0 or angle < 0.15:
		var allowed: float = DRIFT_SPIN * clampf(1.0 - (angle - 0.35) / (DRIFT_MAX_ANGLE - 0.35), 0.0, 1.0)
		var excess: float = maxf(absf(angular_velocity.y) - allowed, 0.0) * signf(angular_velocity.y)
		apply_torque(Vector3.UP * -excess * mass * 30.0)


## Stabilizator: przy przechyle na bok w czasie jazdy prostuje auto. Mocno uderzone albo na
## stromym zboczu i tak się przewróci (działa tylko do ~45°).
func _stabilize() -> void:
	var up: Vector3 = global_basis.y
	if up.y < 0.7:
		return
	var lean: float = global_basis.x.y  # sinus przechyłu na bok
	if absf(lean) < 0.03:
		return
	var forward: Vector3 = global_basis.z
	apply_torque(-forward * (lean * ROLL_STIFFNESS + angular_velocity.dot(forward) * ROLL_DAMPING) * mass)


## Stawianie na koła: auto unosi się, obraca do pionu (kierunek jazdy zostaje) i opada
## na koła. Na czas obrotu auto nie zderza się ze światem i nie spada (bez grawitacji), a pozycję
## ustawiamy co klatkę. Nie zamrażamy ciała - zamrożony VehicleBody3D liczy koła z NaN.
func _server_start_flip(peer_id: int) -> void:
	var player: Node3D = Net.get_player(peer_id)
	if player == null or _flip_t >= 0.0 or not is_tipped():
		return
	var off: Vector3 = player.global_position - global_position
	off.y = 0.0
	if off.length() > FLIP_REACH + 1.0 or linear_velocity.length() > FLIP_MAX_SPEED:  # zapas na opóźnienie
		return
	_server_begin_flip()


func _server_begin_flip() -> void:
	# Kierunek jazdy: przód auta rzutowany na poziom (gdy stoi na nosie - jego bok).
	var fwd: Vector3 = global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.2:
		fwd = global_basis.x.cross(Vector3.UP)
	var up_basis := Basis(Vector3.UP, atan2(fwd.x, fwd.z))
	var ground: float = global_position.y - 1.0
	var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 6.0, 1, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		ground = (hit["position"] as Vector3).y
	_flip_from = global_transform
	_flip_to = Transform3D(up_basis, Vector3(global_position.x, ground + FLIP_LIFT, global_position.z))
	_flip_t = 0.0
	gravity_scale = 0.0
	collision_mask = 0


func _server_flip_step(delta: float) -> void:
	_flip_t = minf(1.0, _flip_t + delta / FLIP_TIME)
	var k: float = ease(_flip_t, -2.0)  # łagodny start i koniec
	var from_q: Quaternion = _flip_from.basis.get_rotation_quaternion()
	var to_q: Quaternion = _flip_to.basis.get_rotation_quaternion()
	# Najpierw w górę (żeby nie zahaczyć o ziemię), obrót w trakcie.
	var lift: float = clampf(k * 1.6, 0.0, 1.0)
	var pos: Vector3 = _flip_from.origin.lerp(_flip_to.origin, lift)
	global_transform = Transform3D(Basis(from_q.slerp(to_q, k)), pos)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if _flip_t >= 1.0:
		_flip_t = -1.0
		gravity_scale = 1.0
		collision_mask = 1 | 4  # jak w _ready: świat + przedmioty


## Przestawia auto na parking (koniec zlecenia, gdy zostało w mieście): stoi, klapa zamknięta.
## Siedzący jadą razem z nim (ich pozycję liczy seat_transform).
func server_park(xf: Transform3D) -> void:
	if not multiplayer.is_server():
		return
	_flip_t = -1.0
	gravity_scale = 1.0
	collision_mask = 1 | 4
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_impact_vel = Vector3.ZERO   # przestawienie to nie zderzenie
	global_transform = xf
	net_position = global_position
	net_rotation = global_basis.get_rotation_quaternion()
	net_door_open = false
	_door_angle = 0.0


func _server_reset_position() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_impact_vel = Vector3.ZERO
	global_transform = _start_transform
	net_position = global_position
	net_rotation = global_basis.get_rotation_quaternion()


func _set_brakes(front: float, rear: float) -> void:
	for wheel in _wheels:
		wheel.brake = front if wheel.use_as_steering else rear


## Opór powietrza i toczenia przy tej prędkości [N].
static func resistance(speed: float, drag: float, rolling: float, weight: float) -> float:
	return drag * speed * speed + rolling * weight * 9.8


## Siła na koło napędowe (z dwóch) przy pełnym gazie. Moc słabnie z prędkością, ale opory są
## doliczone, więc auto NAPRAWDĘ dochodzi do `max_speed` (dawniej moc spadała do zera przy
## prędkości z warsztatu, a opory zatrzymywały auto dużo wcześniej). Tuż przy maksymalnej odcina
## ogranicznik.
func _pull(speed: float, max_speed: float, engine: float) -> float:
	return drive_force(speed, max_speed, engine, resistance(speed, drag_coefficient, rolling_resistance, mass))


static func drive_force(speed: float, max_speed: float, engine: float, resist: float) -> float:
	var r: float = clampf(speed / maxf(max_speed, 0.1), 0.0, 1.2)
	var pull: float = engine * lerpf(1.0, 0.3, minf(r, 1.0))
	var limiter: float = clampf((1.01 - r) / 0.03, 0.0, 1.0)
	return pull * limiter + resist * 0.5 * clampf((1.03 - r) / 0.02, 0.0, 1.0)


## Wsteczny: ciągnie najmocniej przy małej prędkości i słabnie do zera przy maksymalnej.
func _torque_curve(ratio: float) -> float:
	ratio = clampf(ratio, 0.0, 1.0)
	return clampf(1.0 - ratio * ratio, 0.0, 1.0)


## Potrącenie: gracz w pobliżu jadącego auta (nie w środku) się przewraca.
## Jedzie razem z autem (na pace; w wózku widłowym - na widłach) - auto go nie potrąca.
func door_rid() -> RID:
	return _door.get_rid()


## Miejsca na pace dla kogoś, kto przechodzi z kabiny w czasie jazdy (od ścianki kabiny do tyłu).
func bed_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for z: float in [CARGO_FRONT_U - 0.3, CARGO_FRONT_U - 0.7, CARGO_FRONT_U - 1.1, CARGO_FRONT_U - 1.5]:
		for x: float in [0.0, 0.28, -0.28]:
			out.append(global_transform * (Vector3(x, CARGO_FLOOR_U + 0.03, z) * S))
	return out


## Czy ktoś w tym miejscu jedzie z busem (na pace albo na jej dachu).
func carries(world_point: Vector3) -> bool:
	return is_in_cargo(world_point)


func _server_knock_players(delta: float) -> void:
	_bump_timer -= delta
	if _bump_timer > 0.0:
		return
	var vel: Vector3 = linear_velocity
	# Szybko - co klatkę (inaczej auto zdąży wjechać w człowieka, zanim go przewróci, i ragdoll
	# startuje wbity w karoserię), wolno - co 0,1 s.
	_bump_timer = 0.1 if vel.length() < 4.0 else 0.0
	var fast: bool = vel.length() >= knock_speed
	for body in _bump_area.get_overlapping_bodies():
		var ped := body as Pedestrian
		if ped != null and PedestrianManager.instance != null:
			_server_bump_pedestrian(ped)
			continue
		if not fast:
			continue
		var player := body as Player
		if player == null or seat_of(player.get_multiplayer_authority()) >= 0:
			continue
		if player.net_ride or carries(player.global_position) or Time.get_ticks_msec() - int(_left_seat.get(player.get_multiplayer_authority(), -9999)) < 1200:
			continue   # jedzie na pace albo dopiero wstał z fotela (jego kopia jeszcze przelatuje przez kabinę)
		var away: Vector3 = player.global_position - global_position
		away.y = 0.0
		if away.normalized().dot(vel.normalized()) < 0.2:
			continue  # auto od niego odjeżdża
		var r: Vector3 = player.global_position - global_position
		var pv: Vector3 = vel + angular_velocity.cross(r)
		var push: Vector3 = PedestrianManager.vehicle_impulse(pv, away, Vector3(pv.x, 0.0, pv.z).dot(away.normalized()))
		if player.request_knockdown(push, player.down_duration, _hit_height(player.global_position)):
			AwardTracker.server_add(player.get_multiplayer_authority(), "run_over")


## Auto najeżdża na stojącego pieszego: liczy się prędkość punktu auta przy nim (też obracającego
## się w miejscu) w stronę pieszego. Szybko - przewraca, wolno - odpycha na bok.
func _server_bump_pedestrian(ped: Pedestrian) -> void:
	if not ped.is_standing():
		return  # leżący (ragdoll) sam zderza się z autem
	var shape := _bump_area.get_child(0) as CollisionShape3D
	var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
	var local: Vector3 = _bump_area.global_transform.affine_inverse() * ped.global_position - shape.position
	# Bok auta, przy którym stoi pieszy (normalna na zewnątrz).
	var n: Vector3
	if absf(local.x) / half.x > absf(local.z) / half.z:
		n = global_basis.x * signf(local.x)
	else:
		n = global_basis.z * signf(local.z)
	n.y = 0.0
	n = n.normalized()
	var r: Vector3 = ped.global_position - global_position
	var v: Vector3 = linear_velocity + angular_velocity.cross(r)
	v.y = 0.0
	var closing: float = v.dot(n)
	if closing >= ped_knock_speed and ped._immune_t <= 0.0:  # (świeżo wstały - tylko odepchnięty)
		JobSession.note_in(get_tree(), "peds_hit")  # do opinii klienta
		PedestrianManager.instance.knock(ped, PedestrianManager.vehicle_impulse(v, n, closing),
				_hit_height(ped.global_position), true, "van", driver_id())
		return
	if v.length() < 0.15:
		return  # auto stoi - piesi sami je obchodzą
	# Wolno (albo ociera się bokiem): wypycha go na zewnątrz, a spod przodu / tyłu także w bok -
	# schodzi na stronę, po której stoi.
	var push: Vector3 = n * (maxf(closing, 0.0) + 0.6)
	if absf(n.dot(global_basis.z)) > 0.5:
		var side: Vector3 = global_basis.x * (signf(local.x) if absf(local.x) > 0.02 else 1.0)
		side.y = 0.0
		push += side.normalized() * 0.6
	ped.shove_aside(push.limit_length(Pedestrian.PUSH_MAX))


## Na jakiej wysokości [m nad stopami] auto uderza człowieka stojącego w `feet` (przewraca się
## od tego miejsca): płaski przód vana - na wysokości bioder.
func _hit_height(_feet: Vector3) -> float:
	return 0.9


## Ile kół dotyka ziemi (numery: drift, skok).
func wheels_down() -> int:
	var n: int = 0
	for w: VehicleWheel3D in _wheels:
		n += 1 if w.is_in_contact() else 0
	return n


## Statystyki kierowcy do nagród (host): zderzenia (nagły spadek prędkości) i drift na ręcznym.
func _server_track_awards(delta: float) -> void:
	var vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var dv: float = (_crash_prev_vel - vel).length()
	_crash_prev_vel = vel
	_crash_cd = maxf(0.0, _crash_cd - delta)
	var driver: int = driver_id()
	if driver == 0:
		return
	if dv >= CRASH_DV and _crash_cd <= 0.0 and _flip_t < 0.0:
		_crash_cd = 1.0
		AwardTracker.server_add(driver, "van_crashes")
	if _in_handbrake and vel.length() * 3.6 > DRIFT_MIN_KMH:
		AwardTracker.server_add(driver, "drift_time", delta)


# --- Wygląd u klientów -------------------------------------------------------------

func _client_wheel_visuals(delta: float) -> void:
	_wheel_spin += net_speed / wheel_radius * delta
	for i in _wheel_meshes.size():
		var steer: float = net_steer if _wheel_front[i] else 0.0
		_wheel_meshes[i].rotation = Vector3(_wheel_spin, steer, 0.0)


func _animate_door(delta: float) -> void:
	_door_angle = move_toward(_door_angle, 1.0 if net_door_open else 0.0, delta / door_open_time)
	# Otwarte drzwi opierają się końcem o ziemię (kąt zależy od wysokości zawiasu).
	var length: float = 1.0 * S
	var hinge_h: float = _door.global_position.y - _ground_height_below(_door.global_position)
	var down: float = asin(clampf((hinge_h - 0.04) / length, 0.0, 1.0))
	var open_angle: float = PI * 0.5 + down
	var eased: float = _door_angle * _door_angle * (3.0 - 2.0 * _door_angle)
	_door.rotation = Vector3(-open_angle * eased, 0.0, 0.0)
	if _rattle_t > 0.0:
		_rattle_t = maxf(0.0, _rattle_t - delta)
		_door_mesh.rotation.x = -0.07 * absf(sin(_rattle_t * 31.0)) * minf(1.0, _rattle_t * 5.0) * remap(_rattle_t, ROPE_RATTLE, 0.0, 0.5, 1.4)
	var barrier_off: bool = _door_angle > 0.02  # otwarta (albo się otwiera) - wnosimy przez nią
	if _rear_wall != null and _rear_wall.disabled != barrier_off:
		_rear_wall.disabled = barrier_off
		_door_shape.disabled = not barrier_off


func _ground_height_below(p: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.1, p + Vector3.DOWN * 4.0, 1)
	query.exclude = [get_rid(), _door.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else p.y - CARGO_FLOOR_U * S


# --- Budowa ---------------------------------------------------------------------------

func _interaction_points(peer_id: int, inside: bool = false) -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	if seat_of(peer_id) >= 0:
		return pts
	if inside:   # z paki: okienko do kabiny i drzwi
		var seat: int = net_seats.find(0, SEAT_PASSENGER)
		if seat > 0:
			pts.append({"id": "seat%d" % seat, "pos": Vector3(0, 1.05, CARGO_FRONT_U) * S, "radius": 0.55, "text": "Go to the cab"})
	pts.append({"id": "seat%d" % SEAT_DRIVER, "pos": Vector3(0.76, 0.95, 0.9) * S, "radius": 1.0,
			"text": _seat_text(SEAT_DRIVER)})
	var free: int = net_seats.find(0, SEAT_PASSENGER)
	pts.append({"id": "seat%d" % maxi(free, SEAT_PASSENGER), "pos": Vector3(-0.76, 0.95, 0.9) * S, "radius": 1.0,
			"text": "Get in as a passenger" if free > 0 else "The cab's full"})
	var door_pos: Vector3 = Vector3(0, 1.0 * S, CARGO_BACK_U * S) if not net_door_open \
			else Vector3(0, CARGO_FLOOR_U * S, CARGO_BACK_U * S - 0.4)
	pts.append({"id": "door", "pos": door_pos, "radius": 1.2,
			"text": "Close the back" if net_door_open else "Open the back"})
	return pts


func _seat_text(seat: int) -> String:
	if net_seats[seat] != 0:
		return "Taken (%s)" % Net.get_player_name(net_seats[seat])
	return "Get behind the wheel"


func _build_wheels(_visual: Node3D) -> void:
	var sag: float = 9.8 / (2.0 * SUSP_STIFFNESS)  # ugięcie zawieszenia pod ciężarem (zmierzone)
	for wheel_name: String in ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]:
		var front: bool = wheel_name[5] == "F"
		var side: float = 1.0 if wheel_name[6] == "L" else -1.0
		var center: Vector3 = Vector3(TRACK_U * side, WHEEL_RADIUS_U, AXLE_F_U if front else AXLE_R_U) * S
		_wheel_front.append(front)
		_wheel_center_y.append(center.y)

		# Felga i opona (siatki wstawia VanStyle) pod pomocniczym węzłem. U hosta siedzi on
		# w VehicleWheel3D (obraca się samo). U klientów auto jest zamrożone, fizyki kół nie ma
		# (VehicleWheel3D na zamrożonym aucie liczyło NaN-y przy graczu obok auta - zalew ostrzeżeń
		# i zawieszanie gry), więc koła są zwykłymi węzłami pod karoserią, obracanymi ręcznie.
		var holder := Node3D.new()
		holder.name = "Visual" + wheel_name
		for part: String in ["Rim", "Tire"]:
			var mi := MeshInstance3D.new()
			mi.name = part
			mi.scale = Vector3.ONE * S
			mi.rotation.y = 0.0 if side > 0.0 else PI  # model koła patrzy w lewo (+X)
			holder.add_child(mi)
		_wheel_meshes.append(holder)
		if not multiplayer.is_server():
			holder.position = center
			add_child(holder)
			continue

		var wheel := VehicleWheel3D.new()
		wheel.name = wheel_name
		wheel.use_as_steering = front
		wheel.use_as_traction = not front  # napęd na tył (4x4 z warsztatu: apply_upgrades)
		wheel.wheel_radius = WHEEL_RADIUS_U * S
		wheel.wheel_rest_length = SUSP_REST
		wheel.suspension_travel = 0.25
		wheel.suspension_stiffness = SUSP_STIFFNESS
		wheel.suspension_max_force = vehicle_mass * 9.8 * 3.0
		wheel.damping_compression = 0.45
		wheel.damping_relaxation = 0.6
		wheel.wheel_friction_slip = tire_grip
		wheel.wheel_roll_influence = 0.04  # mniej = mniejszy przechył w zakręcie
		# Koło (ośka zawieszenia) wyżej o tyle, ile auto osiądzie - wtedy stoi jak w modelu.
		wheel.position = center + Vector3.UP * (SUSP_REST - sag)
		add_child(wheel)
		_wheels.append(wheel)
		_wheel_rest_y.append(center.y + SUSP_REST)
		_wheel_mounts.append(wheel.position)
		_wheel_lift.append(0.0)
		_wheel_grip.append(tire_grip)
		wheel.add_child(holder)


func _build_door(visual: Node3D) -> void:
	_door = AnimatableBody3D.new()
	_door.name = "RearDoor"
	_door.collision_layer = 1
	_door.collision_mask = 0
	# Bez tego drzwi (ciało kinematyczne) nie jadą razem z autem, tylko zostają w miejscu.
	_door.sync_to_physics = false
	_door.position = HINGE_U * S
	add_child(_door)
	add_collision_exception_with(_door)
	var mesh := visual.get_node("door") as Node3D
	mesh.reparent(_door, true)
	_door_mesh = mesh
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.0, 0.09) * S
	shape.shape = box
	# Pudło od zawiasu na zewnątrz: po otwarciu wewnętrzna strona drzwi (po której się
	# wchodzi) leży równo z podłogą paki i dotyka ziemi - bez progu na końcu rampy.
	shape.position = Vector3(0, 0.5 * S, -box.size.z * 0.5)
	_door.add_child(shape)

	# Zamknięta klapa to część karoserii: osobne ciało (_door) jedzie klatkę za autem, czyli przy 70 km/h
	# o 30 cm, i ładunek przez nie wypadał albo dostawał nim po bokach.
	_rear_wall = CollisionShape3D.new()
	_rear_wall.name = "RearWall"
	var wall := BoxShape3D.new()
	wall.size = Vector3(0.74 * 2.0, CARGO_CEIL_U - CARGO_FLOOR_U + 0.1, 0.14) * S
	_rear_wall.shape = wall
	_rear_wall.position = Vector3(0, (CARGO_FLOOR_U + CARGO_CEIL_U) * 0.5 * S, (HINGE_U.z - 0.02) * S)  # na zewnątrz tyle, co klapa
	add_child(_rear_wall)
	_door_shape = shape
	_door_shape.disabled = true


func _build_collision() -> void:
	# Pudła [min, max] w jednostkach modelu. Paka jest pusta w środku, z gładkimi ścianami.
	var boxes: Array = [
		[Vector3(-0.72, 0.22, -1.55), Vector3(0.72, 0.5, 1.58)],    # podwozie + podłoga (do zawiasu)
		[Vector3(0.55, 0.5, -1.62), Vector3(0.74, 1.62, 0.45)],     # lewa ściana paki
		[Vector3(-0.74, 0.5, -1.62), Vector3(-0.55, 1.62, 0.45)],   # prawa ściana paki
		[Vector3(-0.74, 1.5, -1.62), Vector3(0.74, 1.64, 0.45)],    # dach paki
		[Vector3(-0.74, 0.5, 0.36), Vector3(0.74, 1.5, 0.45)],      # ściana przy kabinie
		[Vector3(-0.72, 0.5, 0.45), Vector3(0.72, 1.42, 1.2)],      # kabina
		[Vector3(-0.68, 0.22, 1.2), Vector3(0.68, 0.86, 1.62)],     # maska
	]
	for b: Array in boxes:
		_add_box(b[0] * S, b[1] * S)
	_guard_shape = CollisionShape3D.new()
	_guard_shape.name = "Guard"
	_guard_shape.shape = BoxShape3D.new()
	_guard_shape.disabled = true
	add_child(_guard_shape)


func _add_box(min_p: Vector3, max_p: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = max_p - min_p
	shape.shape = box
	shape.position = (min_p + max_p) * 0.5
	add_child(shape)


## Dwa materiały auta. Lakier paki dostaje paka, klapa i spojler; całą resztę - kabina.
func _build_materials(visual: Node3D) -> void:
	mat_cab = ShaderMaterial.new()
	mat_cab.shader = SHADER
	mat_box = mat_cab.duplicate() as ShaderMaterial
	var meshes: Array[Node] = visual.find_children("*", "MeshInstance3D", true, false)
	meshes.append_array(_door.find_children("*", "MeshInstance3D", true, false))
	for node: Node in meshes:
		var on_box: bool = String(node.name).begins_with("box") or String(node.name) == "door" \
				or String(node.name).begins_with("spoiler")
		(node as MeshInstance3D).material_override = mat_box if on_box else mat_cab


## Host: jak bardzo opony się ślizgają (VanSound robi z tego pisk, szuranie albo chrzęst).
func _server_skid(delta: float) -> void:
	var grounded: int = 0
	for w in _wheels:
		if w.is_in_contact():
			grounded += 1
	if grounded < 2 or global_basis.y.y < 0.7:
		net_skid = Vector3(0, 0, net_skid.z)
		return
	_surface_wait -= delta
	if _surface_wait <= 0.0:
		_surface_wait = 0.2
		var exclude: Array[RID] = [get_rid()]
		if _door != null:
			exclude.append(_door.get_rid())
		_on_loose = Surfaces.under(get_world_3d().direct_space_state, global_position + Vector3.UP * 0.1, exclude) == Surfaces.GRASS
	var forward: float = absf(linear_velocity.dot(global_basis.z))
	# Boczna prędkość osi względem kierunku, w którym toczą się jej koła.
	var rear: Vector3 = linear_velocity + angular_velocity.cross(global_basis.z * axle_rear)
	var slide: float = absf(rear.dot(global_basis.x))
	# Zakręt na granicy: przeciążenie boczne względem tego, na ile pozwalają opony.
	var limit: float = CORNER_ACCEL * high_speed_steer / 0.14 * tire_grip / 2.6
	var corner: float = absf(angular_velocity.y) * forward / limit
	var squeal: float = smoothstep(0.82, 1.03, corner) * smoothstep(7.0, 13.0, forward) * 0.7
	squeal = maxf(squeal, smoothstep(1.5, 5.0, slide) * 0.9)
	var scrub: float = smoothstep(1.2, 5.0, slide) * 0.9
	if _in_handbrake:
		scrub = maxf(scrub, smoothstep(2.0, 9.0, forward) * 0.65)   # tylne koła stoją, auto jedzie
	net_skid = Vector3(squeal, scrub, 1.0 if _on_loose else 0.0)


# --- Dźwięk (VanSound) -----------------------------------------------------------------

func _build_audio() -> void:
	sound = VanSound.new()
	sound.name = "Sound"
	add_child(sound)
	sound.setup(self)
	var smoke := VanSmoke.new()  # dym spod tylnych opon przy jeździe bokiem
	smoke.name = "Smoke"
	add_child(smoke)
	smoke.setup(self)
	fx = VanFx.new()  # ślady opon, iskry, wstrząs kamery
	fx.name = "Fx"
	add_child(fx)
	fx.setup(self)


## Host: uderzenia (nagła zmiana prędkości w poziomie) i wyboje (w pionie) - słyszą wszyscy.
func _server_impacts(delta: float) -> void:
	var dv: Vector3 = linear_velocity - _impact_vel
	_server_latch_hit(_impact_vel, dv)
	_impact_vel = linear_velocity
	_impact_wait -= delta
	if _flip_t >= 0.0 or _impact_wait > 0.0:
		return
	var flat: float = Vector2(dv.x, dv.z).length()
	if flat > 1.3:
		_impact_wait = 0.4
		_send_impact(true, flat)
	elif absf(dv.y) > 1.1:
		_impact_wait = 0.25
		_send_impact(false, absf(dv.y))


## Host: uderzenie powyżej LATCH_KMH wyrywa klapę z zamka. Tylko domkniętą - klapa w ruchu sama szarpie autem.
func _server_latch_hit(before: Vector3, dv: Vector3) -> void:
	if door_latch >= LATCH_HYDRO or net_door_open or _door_angle > 0.0 or _flip_t >= 0.0 or not is_company_van():
		return
	if before.length() * 3.6 > LATCH_KMH and dv.length() > LATCH_JOLT:
		_server_pop_door("dzwon" if door_latch == LATCH_ROPE else "gaz")


## Host: sznurek luzuje się w czasie jazdy. Przed samym końcem klapa grzechocze - kto wtedy zwolni, zyska kilkanaście sekund.
func _server_rope(delta: float) -> void:
	if door_latch != LATCH_ROPE or not is_company_van():
		return
	if net_door_open or _door_angle > 0.0 or _rope_left < 0.0:
		_rope_left = randf_range(ROPE_HOLDS.x, ROPE_HOLDS.y)
		_rope_warned = false
		return
	if driver_id() == 0 or absf(speed_kmh()) < (ROPE_CALM_KMH if _rope_warned else ROPE_MIN_KMH):
		if _rope_warned:
			_rope_warned = false
			_rope_left = randf_range(ROPE_SAVED.x, ROPE_SAVED.y)
		return
	var side_g: float = absf(angular_velocity.y) * linear_velocity.length() / 9.8
	_rope_left -= delta * (1.0 + clampf(side_g * 3.0, 0.0, 1.5) if not _rope_warned else 1.0)
	if not _rope_warned and _rope_left <= ROPE_RATTLE:
		_rope_left = ROPE_RATTLE          # wolno jedzie: jeszcze trzyma, zacznie grzechotać, gdy przyspieszy
		if absf(speed_kmh()) > ROPE_CALM_KMH:
			_rope_warned = true
			_send_latch(false)
	elif _rope_left <= 0.0:
		_server_pop_door("sam")


func _server_pop_door(why: String) -> void:
	net_door_open = true
	_send_latch(true)
	var gear: GearWorld = GearWorld.of(get_tree())
	if gear != null:
		gear.tell("alert", [0, (LATCH_LINES[why] as Array).pick_random(), "CartoonRed"])


func _send_latch(popped: bool) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_latch(popped)
	else:
		_rpc_latch.rpc(popped)


## U wszystkich: klapa grzechocze (ostrzeżenie) albo właśnie puściła.
@rpc("authority", "call_local", "reliable")
func _rpc_latch(popped: bool) -> void:
	_rattle_t = 0.0 if popped else ROPE_RATTLE
	_door_mesh.rotation.x = 0.0
	if sound != null:
		sound.latch(popped)
	if popped:
		GearFx.word(get_tree(), "CLANG!", global_transform * Vector3(0.0, 1.7 * S, CARGO_BACK_U * S - 0.6), Color(1.0, 0.82, 0.25), self)


func _send_impact(crash: bool, strength: float) -> void:
	if crash:
		get_tree().call_group("crash_watch", "on_van_crash", strength)  # zakład o jazdę bez dzwona (JobCalls)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_impact(crash, strength)
	else:
		_rpc_impact.rpc(crash, strength)


@rpc("authority", "call_local", "unreliable")
func _rpc_impact(crash: bool, strength: float) -> void:
	_impact_sound(crash, strength)
	if fx != null:
		fx.impact(crash, strength)


func _impact_sound(crash: bool, strength: float) -> void:
	if sound != null:
		sound.impact(crash, strength)


func _build_zones() -> void:
	cargo_zone = Area3D.new()
	cargo_zone.name = "CargoZone"
	cargo_zone.collision_layer = 0
	cargo_zone.collision_mask = 0  # sama niczego nie szuka: przy pełnej pace silnik przykładał do niej co krok kilkaset brył (is_in_cargo liczy to samo za darmo)
	cargo_zone.monitorable = false
	var min_p := Vector3(-CARGO_HALF_W_U, CARGO_FLOOR_U, CARGO_BACK_U) * S
	var max_p := Vector3(CARGO_HALF_W_U, CARGO_CEIL_U, CARGO_FRONT_U) * S
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = max_p - min_p
	shape.shape = box
	shape.position = (min_p + max_p) * 0.5
	cargo_zone.add_child(shape)
	add_child(cargo_zone)

	_bump_area = Area3D.new()
	_bump_area.name = "BumpArea"
	_bump_area.collision_layer = 0
	_bump_area.collision_mask = 2 | Pedestrian.LAYER  # gracze i piesi
	_bump_area.monitorable = false
	var bump_shape := CollisionShape3D.new()
	var bump_box := BoxShape3D.new()
	bump_box.size = Vector3(1.7, 1.7, 3.4) * S
	bump_shape.shape = bump_box
	bump_shape.position = Vector3(0, 0.85, 0) * S
	_bump_area.add_child(bump_shape)
	add_child(_bump_area)


func _setup_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop: String in [":net_position", ":net_rotation", ":net_speed", ":net_steer", ":net_throttle", ":net_door_open", ":net_seats", ":net_nitro", ":net_boost", ":net_handbrake", ":net_skid", ":net_lean", ":net_radio"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	net_sync = MultiplayerSynchronizer.new()
	net_sync.name = "NetSync"
	net_sync.replication_config = cfg
	net_sync.replication_interval = 1.0 / 30.0
	# Jak przy przedmiotach: host włącza widoczność dla peera, gdy ten wczyta poziom.
	net_sync.public_visibility = not multiplayer.is_server()
	add_child(net_sync)
