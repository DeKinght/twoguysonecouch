class_name Player
extends CharacterBody3D
## Postać FPP: ruch, sprint, skok, kucanie, kamera, przewracanie. Chwytanie jest w Grabber.
##
## SIEĆ: każdy gracz symuluje SWOJĄ postać (jest jej autorytetem), więc sterowanie
## nie ma opóźnienia. Stan (net_*) leci do pozostałych przez MultiplayerSynchronizer,
## a cudze postacie wygładzamy interpolacją.
##
## PRZEWRACANIE: przez `down_duration` sekund gracz nie steruje, a postać to prawdziwy
## ragdoll (Ragdoll, liczony u każdego gracza osobno). Kapsuła idzie za miednicą, kamera
## jest "w głowie" ragdolla. Potem postać wstaje (płynny powrót do animacji, chwilę bez sprintu).
## Przewrócić może uderzenie ciężkiego przedmiotu, upadek z wysoka albo popchnięcie (F).

## Kroki: jeden plik = JEDEN krok. Na każdą nawierzchnię (Surfaces.ALL) pliki
## <nawierzchnia>.wav, <nawierzchnia>_2.wav ... (też .ogg/.mp3) - losowany przy każdym kroku.
const FOOTSTEP_DIR: String = "res://assets/audio/footsteps/"
## Stary dźwięk (2 s chodzenia) - tylko gdy nie ma żadnego z nowych.
const STEP_SOUND: String = "res://assets/audio/footsteps/footstep.mp3"
## Głos i odgłosy postaci: shove (popchnięcie), hurt (przewrócenie) + warianty _2, _3...
const VOICE_DIR: String = "res://assets/audio/player/"
const SOUND_EXTS: Array[String] = [".wav", ".ogg", ".mp3"]

@export_group("Movement")
@export var walk_speed: float = 4.1
@export var sprint_speed: float = 6.3
@export var crouch_speed: float = 2.2
@export var jump_velocity: float = 4.5

@export_group("Inertia")
## Rozpędzanie się na ziemi [m/s²] (do marszu w ~0,15 s).
@export var ground_accel: float = 30.0
## Hamowanie po puszczeniu klawiszy przy zwykłym chodzie [m/s²].
@export var ground_brake: float = 22.0
## Hamowanie i skręcanie, gdy ma się rozpęd sprintu [m/s²] - mniej = dłuższy poślizg, szersze łuki.
@export var sprint_grip: float = 12.0
## Sterowanie w powietrzu [m/s²].
@export var air_accel: float = 8.0
## Tarcie leżącego gracza [m/s²] - mniej = dalej sunie po przewróceniu.
@export var down_friction: float = 9.0
## Masa postaci [kg] - ile znaczy szarpnięcie trzymanego przedmiotu.
@export var body_mass: float = 85.0
## Jak mocno ciągnięcie przedmiotu przesuwa gracza: siła [N] / (body_mass * pull_drag) = dodatkowa prędkość [m/s].
@export var pull_drag: float = 2.5
## Ponad tę prędkość [m/s] przedmiot nie pociągnie gracza (żeby nie wystrzeliło).
@export var max_pull_speed: float = 3.0

@export_group("Camera")
## Bazowa czułość; gracz mnoży ją suwakiem w ustawieniach (Settings.sensitivity_mult).
@export var mouse_sensitivity: float = 0.0025

@export_group("Crouch")
@export var stand_height: float = 1.45
@export var crouch_height: float = 1.0
## Kamera na wysokości oczu postaci (zmierzone na modelu w grze, pod rondem kasku): stojąc 1,24 m, w marszu 1,16-1,24 m.
@export var stand_eyes: float = 1.22
@export var crouch_eyes: float = 0.94  ## oczy są na ~1,07 m, ale kamera musi się zmieścić w kapsule
@export var seat_eyes: float = 0.87    ## w pojeździe, od punktu fotela: widok znad maski, z okna i spod dachu wózka

@export_group("Physics")
## Siła, z jaką gracz popycha luźne przedmioty, na które wpada.
@export var push_force: float = 1.5
## Rozpęd ponad `bump_from` [m/s] dokłada się do pierwszego pchnięcia (x bump_gain): wbiegnięcie w wieżę pudeł ją przewraca.
@export var bump_from: float = 2.0
@export var bump_gain: float = 3.0
## Impuls [N·s] dla kawałka leżącego ciała, w który wchodzimy (co 0,1 s).
@export var rag_push_impulse: float = 9.0

@export_group("Falling over")
@export var down_duration: float = 2.5
## Prędkość lądowania [m/s], od której upadek przewraca.
@export var fall_knockdown_speed: float = 9.0
## Zasięg popchnięcia (klawisz F) i czas leżenia popchniętego.
@export var shove_reach: float = 2.0
@export var shove_down_duration: float = 2.0
@export var shove_cooldown: float = 1.0
@export var shove_impulse: float = 3.2
## Lekkie podbicie przy zwykłym popchnięciu - postać się przewraca, zamiast sunąć po ziemi.
@export var shove_lift: float = 1.2
## Wstawanie z ragdolla: ile trwa powrót do animacji [s].
@export var getup_blend: float = 0.6
## Po wstaniu przez tyle sekund nie da się sprintować.
@export var getup_no_sprint: float = 0.8

@export_group("Stamina")
## Sprint: tyle staminy (0..1) na sekundę - pełny pasek starcza na ~10 s biegu.
@export var stamina_sprint_drain: float = 0.1
## Noszenie: do tylu kg (na osobę) nie męczy wcale.
@export var stamina_carry_free: float = 15.0
## Noszenie: ubytek na sekundę = to * ((kg na osobę - stamina_carry_free) / 30)^2.
## Lodówka 75 kg we dwóch: ~30 s; 50 kg w pojedynkę: ~12 s; 25 kg: ~2,5 min.
@export var stamina_carry_drain: float = 0.06
## Trzymanie w miejscu męczy słabiej (ułamek).
@export var stamina_hold_still: float = 0.6
@export var stamina_jump_cost: float = 0.03
## Odpoczynek: tyle na sekundę w marszu / na stojąco (po krótkiej przerwie od wysiłku).
@export var stamina_regen_walk: float = 0.08
@export var stamina_regen_rest: float = 0.14
@export var stamina_regen_delay: float = 0.8
## Po wyczerpaniu: bez sprintu i ciężkich rzeczy, dopóki stamina nie wróci do tylu.
@export var stamina_recover: float = 0.35

@export_group("Chaos")
## Potknięcie: czas zachwiania [s], ile sterowania zostaje (0..1), kopnięcie [m/s].
@export var stumble_duration: float = 0.55
@export var stumble_control: float = 0.3
@export var stumble_kick: float = 2.2
## Szansa (0..1), że uderzenie przewróci - inaczej tylko zachwianie (patrz take_hit). Zawsze
## przewracają tylko: popchnięcie B, zderzenie z graczem biegnącym na nas, auto, upadek z wysoka.
@export var knock_chance: float = 0.1
## Sprint ponad tyle [m/s] potyka się o leżące przedmioty.
@export var trip_speed: float = 5.0
## Przedmiot o górze niżej niż tyle nad stopami [m] podcina nogi.
@export var trip_max_height: float = 0.55
## Lżejsze [kg] = zawsze tylko potknięcie, cięższe = szansa na glebę twarzą w podłogę.
@export var trip_light_mass: float = 6.0
## Wbiegnięcie w ścianę (wysoka przeszkoda) przy maksymalnej prędkości postaci: osuwa się na
## ziemię pod ścianą (bez odbicia jak od sprężyny). Prędkość wprost w ścianę >= tyle x sprint_speed;
## 0,97 = pełny sprint prawie na wprost (do ~14°). Wolniej - nic się nie dzieje.
@export var wall_knock_fraction: float = 0.97
## Niska przeszkoda (karton, skrzynka, ławka - górą najwyżej tyle [m] nad stopami, ale nie
## krawężnik): w biegu potknięcie, w pełnym sprincie - szansa na przewrotkę przez nią, do przodu.
@export var low_obstacle_max: float = 0.85
@export var low_obstacle_min: float = 0.2
## Potknięcie o niską przeszkodę od tej prędkości wprost w nią [m/s] (marsz - bez potknięcia).
@export var low_trip_speed: float = 4.4
## Zderzenie graczy: prędkość zbliżania [m/s] - od tej uderzenie (zachwianie / szansa na glebę),
## od tej, gdy obaj biegną na siebie, obaj zawsze leżą.
@export var bump_stumble_speed: float = 5.5
@export var bump_knock_speed: float = 9.0
## Schody / pochylnia z ciężarem: szansa potknięcia na sekundę przy 60 kg na osobę i pełnym marszu.
@export var slope_stumble_rate: float = 0.15
## Nachylenie [°], od którego podłoga liczy się jako schody.
@export var slope_min_angle: float = 12.0
## Poniżej tej masy na osobę [kg] schody są bezpieczne.
@export var slope_min_mass: float = 15.0
## Popchnięcie (F) w biegu (szybciej niż to [m/s]): poziomy impuls, podrzut i dłuższe leżenie.
@export var shove_sprint_speed: float = 5.0
@export var shove_sprint_impulse: float = 4.3
@export var shove_sprint_lift: float = 1.9
## Skok na głowę kumpla: odbicie [m/s] (kumpel się potyka).
@export var head_bounce_velocity: float = 5.5

@export_group("Footstep sound")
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

@export_group("Network")
@export var remote_smoothing: float = 20.0
## Z jaką prędkością [m/s] kopia cudzej postaci napiera na meble.
const COPY_PUSH: float = 1.5
## Najdłuższy krok nadrabiającej kopii [m na klatkę]. Od ok. 1 m silnik uznaje ruch za przeskok i liczy go inaczej.
const COPY_STEP: float = 0.6

@export_group("Falling off the map")
## Poniżej tej wysokości gracz wraca na punkt startowy mapy (w Siedzibie: do budynku).
@export var fall_respawn_y: float = -15.0

@export_group("Vehicles")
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
## Pozycja miednicy ragdolla leżącego gracza (cudze kopie przyciągają do niej swój ragdoll).
var net_hips: Vector3 = Vector3.ZERO

## Wygląd postaci (indeks w CharacterModel.VARIANTS). Losuje host przy spawnie; -1 = losuj lokalnie.
var skin: int = -1
## Warstwa renderowania własnej postaci - kamera FPP jej nie widzi (widać tylko cień i kamerę zza auta).
const OWN_BODY_LAYER: int = 1 << 9
const OWN_BODY_LAYER_2: int = 1 << 8       ## to samo dla drugiego gracza na podzielonym ekranie
## Warstwa fizyki graczy (kapsuły). Stojący gracze zderzają się ze sobą.
const PLAYERS_LAYER: int = 2
## Rampy schodów są w tej grupie: w biegu po schodach (i chwilę po nich, na spoczniku) o poręcze
## i ściany się nie przewracamy.
const STAIRS_GROUP: StringName = &"stairs"
const STAIRS_GRACE_MS: int = 500
var _stairs_until: int = 0
var _model: CharacterModel
## Emotki (koło pod H, animacje z rekwizytami) - u każdego gracza, wejście tylko u właściciela.
var emotes: Emotes
## Lepkie ręce: chowanie drobnych łupów do kieszeni (przytrzymaj E).
var pocketing: Pocketing
var torch: Torch
## Skuty na włamaniu (HeistSession): nie chodzi i nic nie łapie, aż ktoś go uwolni.
var cuffed: bool = false
var _cuffs: Node3D
var talk: PedTalk = null  ## zagadywanie przechodniów (E)
## Minigierka w Siedzibie, w którą właśnie gra (u każdego gracza) - rządzi wtedy postacią, myszą i klawiszami.
var minigame: MiniGame = null
## Sprzęt w kieszeniach 1 i 2 (u każdego gracza, stan od hosta).
var gear: GearHands
## Wytrych do zaparkowanych aut (tylko własna postać).
var car_pick: CarPick = null
## Stawianie mebli z listy w trybie kreatywnym (tylko własna postać).
var builder: Builder = null

var is_local: bool = true
## "Użyj" (E) - tylko u lokalnego gracza.
var interactor: Interactor = null

## Auto, w którym siedzimy (null = idziemy pieszo), i numer miejsca (Van.SEAT_*).
## Miejsca przydziela host (Van.net_seats) - tu tylko za tym nadążamy.
var vehicle: Van = null
var _ejected: int = 0                 ## [klatki fizyki] odklejony z auta: jeszcze tyle nie wraca na fotel
var seat: int = -1
const RIDE_FIRM: float = 4.0          ## [m/s2] do takiego przyspieszenia busa stoi się na pace pewnie...
const RIDE_PUSH: float = 3.0         ## ...a nadwyżka rzuca z taką siłą (tarcie nóg i tak ją hamuje)
var leave_to_bed: bool = false       ## pasażer przechodzi z kabiny na pakę zamiast wysiadać
## Bus, na którego pace (albo dachu) teraz jedzie na własnych nogach; ruch gracza liczy się wtedy względem busa.
var ride_van: Van = null
var net_ride: bool = false           ## pozycja w net_position jest w układzie busa
var _ride_from: Transform3D
var _ride_vel: Vector3
var _ride_seen: Van = null
## Podpowiedź dla HUD-a ("[E] Wsiądź za kierownicę" itp.).
var interact_hint: String = ""
var _interact_van: Van = null
var _interact_action: String = ""
var _seat_yaw: float = 0.0
var _third_person: bool = false
var _eye_fov: float = 75.0
var _chase_slide: float = 0.0
var _chase_cam: Camera3D
var _chase_fraction: float = 1.0

var _pitch: float = 0.0
var _crouching: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _body_mesh: MeshInstance3D

var _down_timer: float = 0.0
var _down_blend: float = 0.0
var _shove_cd: float = 0.0
const ITEMS_LAYER: int = 4
const SPIN_FLOOR: float = 3.5        ## rzecz wirująca szybciej nikogo nie wozi [rad/s]
const FEET_ZONE: float = 0.45
const TRINKET: float = 3.0           ## [kg]
const TOSS_UP: float = 5.0           ## tyle najwyżej podrzuca rzecz wyrwana spod nóg [m/s]
const TOSS_SIDE: float = 22.0        ## w bok: z jadącego dachu zeskakuje się z jego pędem
var _getup_timer: float = 0.0
var _knock_impulse: Vector3 = Vector3.ZERO
## Prędkość postaci tuż przed przewróceniem (bez impulsu) i wysokość trafienia popchnięcia
## (-1 = brak) - ragdoll startuje z nich. U cudzych kopii przychodzą przez sieć (_rpc_knock_fx).
var _knock_base: Vector3 = Vector3.ZERO
var _knock_hit_h: float = -1.0
var _knock_fx_time: float = -100.0
## Po wstaniu chwilę nic nas nie przewraca (inaczej potknięcie o leżący karton przy wstawaniu
## kładło postać z powrotem - w kółko, z jęczeniem).
var _knock_immune: float = 0.0
var _stumble_timer: float = 0.0
var _stumble_side: float = 1.0
var _bump_cd: float = 0.0
## Kto nas ciągnie (leżących): id gracza -> {part, point, target, k, c, f, stamp}.
var _drags: Dictionary = {}
## Do tej chwili [s] ignorujemy ciągnięcie (właśnie się wyrwaliśmy).
var _drag_ignore_until: float = 0.0
## Leżymy dłużej niż normalnie, bo ktoś nas trzyma (Spacja = wyrwij się).
var _held_down: bool = false
var _on_forks: bool = false  ## leżymy na podniesionych widłach wózka (nie wstajemy sami)
## Kamera przy glebie: waga widoku "z głowy ragdolla" (0..1), przesunięcie kamery względem głowy.
var _rag_cam_w: float = 0.0
var _rag_cam_offset: Transform3D
var _rag_cam_tf: Transform3D
var _cam_local: Transform3D
## Cudza postać: prędkość z ruchu pozycji (do startu jej ragdolla).
var _remote_vel: Vector3 = Vector3.ZERO
var _remote_prev_pos: Vector3
## Tylko host (kopia cudzej postaci): kiedy ostatnio zlecono przewrócenie.
var _last_knock_request: float = -100.0
var _last_hit_request: float = -100.0
var _rag_push_last: float = -100.0

# Kroki (liczone lokalnie u każdego - także dla cudzych postaci, z ich ruchu).
var _step_player: AudioStreamPlayer3D
## Nawierzchnia -> AudioStreamRandomizer z wariantami kroku.
var _step_streams: Dictionary = {}
var _sfx_player: AudioStreamPlayer3D
var _sfx_streams: Dictionary = {}
var _step_timer: float = 0.0
var _last_step_pos: Vector3
var wade_factor: float = 1.0  ## < 1: brodzi w wodzie (Pool)
var slip_zones: Dictionary = {}  ## SlipZone -> przyczepność (rozlane piwo, lód)
var _step_vel: Vector3 = Vector3.ZERO  ## ruch względem podłoża (świat) - dla animacji
var _step_van: Van = null
var _step_in_van: Vector3
var _step_contact: int = 0
var _ground_speed: float = 0.0  ## wygładzona prędkość pozioma (też dla cudzych postaci)
var _sfx_on_floor: bool = true
var _air_time: float = 0.0

# Wejście z bieżącej klatki (patrz _read_input).
var _move_input: Vector2 = Vector2.ZERO
var _jump_pressed: bool = false
var _sprint_held: bool = false
var _crouch_held: bool = false

## Kondycja 0..1 (liczona u właściciela postaci; HUD i Grabber czytają ją lokalnie).
var stamina: float = 1.0
## Wyczerpany: puścił ciężar, nie biega i nie podniesie nic ciężkiego, dopóki nie odsapnie.
var exhausted: bool = false
var _stamina_rest: float = 0.0

@onready var head: Node3D = $Head
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var camera: Camera3D = $Head/Camera3D
@onready var grabber: Grabber = $Head/Camera3D/Grabber
@onready var _capsule: CapsuleShape3D = collision.shape as CapsuleShape3D


## Dalej w jednej klatce nikt sam nie zajdzie (60 m/s): to wsiadanie, wysiadanie, "Odklej postać" albo powrót po upadku.
const JUMP: float = 1.0
var _body_at: Vector3


## Silnik liczy prędkość postaci z przesunięcia, więc przestawiona o 9 m uderzała w dotykane rzeczy z 500 m/s
## i pudło spod nóg leciało w niebo. Ponowne włączenie trybu kinematycznego stawia ją na miejscu bez ruchu.
func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSFORM_CHANGED or not is_inside_tree():
		return
	var at: Vector3 = global_position
	if at.distance_squared_to(_body_at) > JUMP * JUMP:
		PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
		PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	_body_at = at


func _ready() -> void:
	add_to_group("players")
	is_local = is_multiplayer_authority()
	Net.register_player(self)
	net_position = global_position
	net_ride = false
	net_yaw = rotation.y
	net_height = stand_height
	_setup_sync()
	_setup_footsteps()
	_build_model()
	emotes = Emotes.new()
	emotes.name = "Emotes"
	emotes.player = self
	emotes.model = _model
	add_child(emotes)
	pocketing = Pocketing.new()
	pocketing.name = "Pocketing"
	pocketing.player = self
	add_child(pocketing)
	torch = Torch.new()
	torch.name = "Torch"
	torch.player = self
	add_child(torch)
	talk = PedTalk.new()
	talk.name = "PedTalk"
	talk.player = self
	add_child(talk)
	if is_local:
		car_pick = CarPick.new()
		car_pick.name = "CarPick"
		car_pick.player = self
		add_child(car_pick)
		builder = Builder.new()
		builder.name = "Builder"
		builder.player = self
		add_child(builder)
	gear = GearHands.new()
	gear.name = "GearHands"
	gear.player = self
	add_child(gear)
	_cam_local = camera.transform
	_eye_fov = camera.fov
	_remote_prev_pos = global_position
	ChaosTuning.apply_to(self)  # wartości ze strojenia na żywo (F4)

	if is_local:
		camera.cull_mask &= ~own_layer()
		interactor = Interactor.new()
		interactor.name = "Interactor"
		interactor.player = self
		camera.add_child(interactor)
		camera.make_current()
		Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.clear_current(false)
		$HUD.queue_free()
		set_process_unhandled_input(false)
		_build_remote_visual()
	_apply_height(stand_height)


func _exit_tree() -> void:
	Net.unregister_player(self)


## Warstwa własnego ciała: nie widzą go tylko własne oczy.
func own_layer() -> int:
	return OWN_BODY_LAYER_2 if Couch.whose(self) == Couch.TWO else OWN_BODY_LAYER


func is_down() -> bool:
	return _down_timer > 0.0 if is_local else net_down


## Noclip (F12): latanie przez ściany, bez grawitacji i kolizji. Kierunek = gdzie patrzy kamera,
## spacja w górę, kucanie w dół, sprint szybciej. Tylko własna postać (pozycja idzie do innych
## przez sieć jak zwykle).
const NOCLIP_SPEED: float = 9.0
const NOCLIP_FAST: float = 26.0
var noclip: bool = false


func toggle_noclip() -> void:
	if not is_local or vehicle != null:
		return
	if minigame != null:
		minigame.leave()
	noclip = not noclip
	flying = false
	if noclip:
		grabber.release()
		_down_timer = 0.0
		_crouching = false
	velocity = Vector3.ZERO
	collision.disabled = noclip
	collision_layer = 0 if noclip else PLAYERS_LAYER


func _noclip_process(delta: float) -> void:
	var blocked: bool = Settings.input_blocked()
	var move: Vector2 = Vector2.ZERO if blocked else Keys.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis: Basis = camera.global_basis
	var dir: Vector3 = basis.x * move.x + basis.z * move.y
	if not blocked:
		if Keys.is_action_pressed("jump"):
			dir += Vector3.UP
		if Keys.is_action_pressed("crouch"):
			dir += Vector3.DOWN
	var speed: float = NOCLIP_FAST if (not blocked and Keys.is_action_pressed("sprint")) else NOCLIP_SPEED
	velocity = dir.normalized() * speed if dir.length() > 0.01 else Vector3.ZERO
	global_position += velocity * delta
	_apply_height(stand_height)
	net_position = global_position
	net_ride = false
	net_yaw = rotation.y
	net_pitch = _pitch
	net_height = _capsule.height
	net_down = false
	net_on_floor = true
	net_holding = false
	interact_hint = "NOCLIP  •  [F12] off  •  [%s]/[%s] up/down  •  [%s] faster" % [
		Settings.event_text("jump"), Settings.event_text("crouch"), Settings.event_text("sprint")]
	_update_model(false)


## Lot w trybie kreatywnym: dwa razy skok, żeby wzbić się i żeby skończyć. Skok w górę, kucanie w dół (do podłogi = ląduje),
## sprint szybciej. Ściany zatrzymują jak zwykle, a chwytanie, drzwi i stawianie mebli działają w locie.
const FLY_SPEED: float = 7.5
const FLY_FAST: float = 18.0
const FLY_LIFT: float = 0.75          ## w pionie taką częścią prędkości poziomej
const FLY_ACCEL: float = 45.0
const FLY_CEILING: float = 50.0       ## niewidzialne ściany miasta kończą się na 55 m
const FLY_TAP: float = 0.32           ## tyle najwyżej dzieli dwa wciśnięcia skoku [s]
var flying: bool = false
var _fly_way: float = 0.0
var _fly_tap: float = -1.0
var _soft_fall: bool = false          ## po wyłączeniu lotu spada się bez gleby


func _update_fly(delta: float) -> void:
	_fly_tap -= delta
	if _jump_pressed:
		if Company.creative and _fly_tap > 0.0 and gear.couch == null and not cuffed:
			_fly_tap = -1.0
			flying = not flying
			_soft_fall = not flying
			if flying:
				velocity.y = maxf(velocity.y, 1.5)
				if emotes.is_playing():
					request_emote("")
		else:
			_fly_tap = FLY_TAP
	if flying and (not Company.creative or _down_timer > 0.0 or (is_on_floor() and _fly_way < 0.0)):
		flying = false


func _fly_motion(dir: Vector3, delta: float) -> void:
	var speed: float = (FLY_FAST if _sprint_held and not grabber.is_holding() else FLY_SPEED) * grabber.get_speed_factor()
	var want := Vector3(dir.x * speed, _fly_way * speed * FLY_LIFT, dir.z * speed)
	if global_position.y > FLY_CEILING:
		want.y = minf(want.y, 0.0)
	velocity = velocity.move_toward(want, FLY_ACCEL * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		toggle_noclip()
		get_viewport().set_input_as_handled()
		return
	# Esc obsługuje menu pauzy (ui/pause_menu.gd), tutaj tylko kamera.
	if Settings.input_blocked():
		return
	if event is InputEventMouseMotion and Couch.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _down_timer > 0.0:
			return
		var sens: float = mouse_sensitivity * Settings.sensitivity_mult
		if minigame != null:
			minigame.mouse(event.relative, sens)
			return
		if talk != null and talk.handle_mouse(event.relative):
			return  # koło rozmowy z przechodniem
		if emotes != null and emotes.handle_mouse(event.relative, sens):
			return  # koło emotek albo kamera emotki - postać się nie obraca
		if vehicle != null:
			_seat_yaw = wrapf(_seat_yaw - event.relative.x * sens, -PI, PI)
			_pitch = clampf(_pitch - event.relative.y * sens, -1.3, 1.3)
			head.rotation.x = _pitch
			return
		if grabber.turn_held(event.relative, sens):
			return  # mysz obraca mebel, nie głowę
		rotate_y(-event.relative.x * sens)
		_pitch = clampf(_pitch - event.relative.y * sens, -1.5, 1.5)
		head.rotation.x = _pitch
	elif event is InputEventMouseButton and event.pressed \
			and Couch.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif minigame != null and (event is InputEventKey or event is InputEventMouseButton) and minigame.key(event):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_place_cuffs()


func _physics_process(delta: float) -> void:
	if not is_local:
		_remote_update(delta)
		return

	_sync_vehicle_state()
	if noclip:
		_noclip_process(delta)
		return
	if gear.couch != null or gear.couch_lost():
		_couch_process(delta)
		return
	if minigame != null:
		_minigame_process(delta)
		return
	_ride_along(delta)
	if Keys.is_action_just_pressed("interact") and not Settings.input_blocked() and _down_timer <= 0.0:
		_on_interact()
	if vehicle != null:
		_update_stamina(delta, false, false)  # w aucie się odpoczywa
		_seated_process(delta)
		return

	_read_input()
	_update_emotes()
	_update_pocketing(delta)
	_update_down(delta)
	_shove_cd = maxf(0.0, _shove_cd - delta)
	if Keys.is_action_just_pressed("shove") and _down_timer <= 0.0 and _shove_cd <= 0.0 \
			and not Settings.input_blocked():
		_try_shove()
	if Keys.is_action_just_pressed("flop") and _down_timer <= 0.0 and _getup_timer <= 0.0 \
			and not Settings.input_blocked():
		# Padnij: ragdoll na żądanie, z lekkim pchnięciem do przodu.
		knock_down(-global_basis.z * 1.5 + Vector3.UP * 0.5, down_duration, -1.0, true)

	_update_crouch(delta)
	_update_fly(delta)

	var was_on_floor: bool = is_on_floor()
	if flying:
		pass  # w pionie steruje _fly_motion
	elif not was_on_floor:
		velocity.y = maxf(velocity.y - _gravity * delta, -30.0)  # prędkość graniczna
	elif _jump_pressed and not _crouching:
		velocity.y = jump_velocity

	var speed: float = walk_speed
	if _crouching:
		speed = crouch_speed
	elif _sprint_held and not flying and not grabber.is_holding() and _getup_timer <= 0.0 and _stumble_timer <= 0.0 \
			and not exhausted:
		speed = sprint_speed
	var sprinting: bool = speed == sprint_speed and _move_input != Vector2.ZERO
	_update_stamina(delta, sprinting, was_on_floor and _jump_pressed and not _crouching and not flying)
	speed *= grabber.get_speed_factor() * wade_factor
	if CityRiver.current != null and CityRiver.current.depth(global_position) > 0.3:
		speed *= 0.55   # brodzi w rzece
	if _stumble_timer > 0.0:
		speed *= stumble_control

	var dir: Vector3 = (global_basis * Vector3(_move_input.x, 0.0, _move_input.y)).limit_length(1.0)      # gałka lekko wychylona = wolniejszy krok
	var rag: Ragdoll = _ragdoll()
	if rag != null and rag.is_simulating():
		# Leżymy: kapsuła idzie za miednicą ragdolla (w poziomie, ściany ją zatrzymają).
		var to_hips: Vector3 = rag.pelvis_position() - global_position
		var feet: Vector3 = rag.pelvis_position() - Vector3.UP * 0.1
		if (absf(feet.y - global_position.y) > 0.4 or Vector2(to_hips.x, to_hips.z).length() > 0.6) \
				and _space_free(feet):
			# Ragdoll jest gdzie indziej niż kapsuła (wrzucony na pakę, spadł z krawędzi,
			# przeciągnięty za ścianę) - przenosimy kapsułę, żeby wstać tam, gdzie leżymy.
			global_position = feet
			velocity = Vector3.ZERO
			to_hips = Vector3.ZERO
		to_hips.y = 0.0
		velocity.y = maxf(velocity.y, -6.0)  # kapsuła leżącego nie rozpędza się w nieskończoność w dół
		var follow: Vector3 = (to_hips / delta).limit_length(14.0)
		velocity.x = follow.x
		velocity.z = follow.z
	elif flying:
		_fly_motion(dir, delta)
	else:
		if _down_timer > 0.0:
			speed = 0.0  # leżymy (bez ragdolla): sunąc hamujemy do zera
		_apply_horizontal_motion(dir * speed, delta)
		gear.tether(delta)

	# Gracze się nie przenikają: stojący zderza się z innymi stojącymi i z leżącymi (ich
	# ragdollem - wchodząc w leżącego, popychamy go). Ciągnięty przez nas kumpel nie blokuje.
	# Leżący sam nikogo nie blokuje kapsułą (za niego zderza się ragdoll).
	if _down_timer <= 0.0:
		_set_layers(PLAYERS_LAYER, 5 | Door.OPEN_LAYER | PLAYERS_LAYER | GardenProps.PROP_LAYER | Pedestrian.LAYER \
				| (0 if grabber.is_dragging() else Ragdoll.RAGDOLL_LAYER))
	else:
		_set_layers(0, 5 | Door.OPEN_LAYER | GardenProps.PROP_LAYER)
	var vy_before: float = velocity.y
	if not velocity.is_finite():
		velocity = Vector3.ZERO  # NaN z fizyki - zerujemy, zanim zepsuje pozycję
	var hvel_before := Vector3(velocity.x, 0.0, velocity.z)
	var vel_before: Vector3 = velocity
	var pos_before: Vector3 = global_position
	_slide_along()
	if velocity.y < -3.0 and not is_on_floor():
		# zaklinowany między rzeczą a ścianą nie spada, więc nie nabiera prędkości: po puszczeniu przewracał się jak po skoku z piętra
		velocity.y = maxf(velocity.y, (global_position.y - pos_before.y) / delta - 1.0)
	if not flying:
		_unstick_from_wall(vel_before, pos_before, delta)
	if global_position.y < fall_respawn_y or not global_position.is_finite():
		_respawn()
		return
	var cushioned: bool = _down_timer <= 0.0 and is_on_floor() and _land_on_gear(vy_before)
	if not cushioned and not was_on_floor and is_on_floor() and vy_before < -fall_knockdown_speed and _knock_immune <= 0.0 \
			and _down_timer <= 0.0 and not flying and not _soft_fall:
		knock_down(Vector3.ZERO, down_duration)
	if is_on_floor():
		_soft_fall = false
	if not flying:  # w locie nikt się nie potyka i nie wpada na ściany
		_check_collisions_chaos(hvel_before)
		_check_players_chaos(hvel_before)
		_check_peds_chaos(hvel_before)
		_check_head_bounce(vy_before)
		_check_slope_chaos(delta)
	_push_bodies(vel_before)
	_kick_lying(hvel_before)
	if AwardTracker.active:
		_track_awards(delta, sprinting)

	net_ride = ride_van != null
	net_position = ride_van.global_transform.affine_inverse() * global_position if net_ride else global_position
	net_yaw = rotation.y - (atan2(ride_van.global_basis.z.x, ride_van.global_basis.z.z) if net_ride else 0.0)
	net_pitch = _pitch
	net_height = _capsule.height
	net_down = _down_timer > 0.0
	net_on_floor = is_on_floor()
	net_holding = grabber.is_holding()
	_update_ragdoll(delta)
	_update_footsteps(delta, net_on_floor)
	_update_interaction()
	if _held_down:
		interact_hint = "[%s]  %s" % [Settings.event_text("jump"), "Jump off the forks" if _on_forks else "Break free"]
	_update_model(false)


## Warstwy tylko przy zmianie: każde ustawienie warstwy, maski albo kształtu (nawet na to samo) każe silnikowi obudzić
## wszystkie rzeczy w pobliżu. Ustawiane co krok nie dawały zasnąć meblom wokół każdego z graczy.
func _set_layers(layer: int, mask: int) -> void:
	if collision_layer != layer:
		collision_layer = layer
	if collision_mask != mask:
		collision_mask = mask


## Trampolina albo materac pod nogami: odbija i chroni przed glebą.
func _land_on_gear(vy: float) -> bool:
	for i in get_slide_collision_count():
		var prop := get_slide_collision(i).get_collider() as GearProp
		if prop != null and get_slide_collision(i).get_normal().y > 0.5 and prop.player_landed(self, vy):
			return true
	return false


## Przebrany za kanapę: jest tam, gdzie ona.
func _couch_process(delta: float) -> void:
	gear.couch_process(delta)
	_update_stamina(delta, false, false)
	_apply_height(crouch_height)
	_stand_still()


## Stan dla innych graczy, gdy postacią rządzi coś innego niż klawisze ruchu.
func _stand_still() -> void:
	net_position = global_position
	net_ride = false
	net_yaw = rotation.y
	net_pitch = _pitch
	net_height = _capsule.height
	net_down = false
	net_on_floor = true
	net_holding = false
	interact_hint = ""


## Gra w minigierkę: stoi tam i patrzy tak, jak każe gra (MiniGame.drive).
func _minigame_process(delta: float) -> void:
	velocity = Vector3.ZERO
	_crouching = false
	_down_blend = 0.0
	_stumble_timer = 0.0
	minigame.drive(self, delta)
	_apply_height(move_toward(_capsule.height, stand_height, 6.0 * delta))
	_update_stamina(delta, false, false)
	_stand_still()
	_update_footsteps(delta, true)
	_update_model(false)


## Spojrzenie (góra-dół) i kąt widzenia oczu podczas minigierki; bez podania wraca do zwykłych.
func look_at_game(pitch: float, fov: float) -> void:
	_pitch = clampf(pitch, -1.5, 1.5)
	head.rotation.x = _pitch
	camera.fov = fov


func reset_view() -> void:
	look_at_game(clampf(_pitch, -0.5, 0.5), _eye_fov)


## Dźwięk czynności ze sprzętem (np. owijanie folią) - słyszą go wszyscy.
func request_gear_sound(sound_name: String) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		rpc_gear_sound(sound_name)
	else:
		rpc_gear_sound.rpc(sound_name)


@rpc("authority", "call_local", "unreliable")
func rpc_gear_sound(sound_name: String) -> void:
	GearFx.sound(get_tree(), sound_name.get_file(), global_position + Vector3.UP, -3.0, randf_range(0.95, 1.08))


## Ruch poziomy z bezwładnością: rozpęd, poślizg przy hamowaniu ze sprintu, szerokie
## łuki przy skręcie w biegu, ociężałość z ciężarem i szarpanie przez trzymany przedmiot.
func _apply_horizontal_motion(desired: Vector3, delta: float) -> void:
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	# Przedmiot ciągnie gracza: przesuwa "chcianą" prędkość w swoją stronę.
	# Gdy nic nie wciskamy, ciężar powoli nas za sobą wlecze.
	if _down_timer <= 0.0:
		var pull: Vector3 = grabber.get_pull_force()
		desired += (pull / (body_mass * pull_drag)).limit_length(max_pull_speed)

	if _down_timer > 0.0:
		hvel = hvel.move_toward(desired, down_friction * delta)
	elif not is_on_floor():
		hvel = hvel.move_toward(desired, air_accel * delta)
	else:
		var inertia: float = grabber.get_inertia_factor()
		for grip: float in slip_zones.values():
			inertia = minf(inertia, grip)
		var accel: float = ground_accel * inertia
		var cur: float = hvel.length()
		if cur < walk_speed * 0.5:
			var rate: float = accel if desired.length() > cur else ground_brake * inertia
			hvel = hvel.move_toward(desired, rate * delta)
		else:
			# Rozpęd ponad marsz (sprint, zjazd, pchnięcie) - gorsza przyczepność.
			var momentum: float = clampf((cur - walk_speed) / maxf(sprint_speed - walk_speed, 0.01), 0.0, 1.0)
			var brake: float = lerpf(ground_brake, sprint_grip, momentum) * inertia
			var turn: float = lerpf(ground_accel, sprint_grip, momentum) * inertia
			var vdir: Vector3 = hvel / cur
			var diff: Vector3 = desired - hvel
			var along: float = diff.dot(vdir)
			var side: Vector3 = diff - vdir * along
			along = clampf(along, -brake * delta, accel * delta)
			hvel += vdir * along + side.limit_length(turn * delta)
	velocity.x = hvel.x
	velocity.z = hvel.z


func _read_input() -> void:
	woozy = maxf(woozy - get_physics_process_delta_time(), 0.0)
	if _down_timer > 0.0 or Settings.input_blocked():
		_move_input = Vector2.ZERO
		_jump_pressed = false
		_sprint_held = false
		_crouch_held = false
		_fly_way = 0.0
		return
	_move_input = Keys.get_vector("move_left", "move_right", "move_forward", "move_back")
	if woozy > 0.0:
		_move_input = _move_input.rotated(_woozy_sway(0.95))
	_jump_pressed = Keys.is_action_just_pressed("jump")
	_sprint_held = Keys.is_action_pressed("sprint")
	_crouch_held = Keys.is_action_pressed("crouch")
	_fly_way = Keys.get_axis("crouch", "jump")
	if flying:
		_crouch_held = false  # w locie kucanie to zniżanie
	if cuffed:
		_move_input = Vector2.ZERO
		_jump_pressed = false
		_sprint_held = false
		_crouch_held = true


## Zawroty głowy (karuzela): kamera się kołysze, a nogi idą nie tam, gdzie trzeba. Mija po `woozy` sekundach.
var woozy: float = 0.0


func _woozy_sway(amount: float) -> float:
	var t: float = Time.get_ticks_msec() / 1000.0
	return amount * smoothstep(0.0, 3.0, woozy) * (sin(t * 2.3) * 0.7 + sin(t * 3.7) * 0.3) if woozy > 0.0 else 0.0


func set_cuffed(on: bool) -> void:
	if cuffed == on:
		return
	cuffed = on
	if on and is_local:
		grabber.release()
		pocketing.cancel()
	if _cuffs != null:
		_cuffs.queue_free()
		_cuffs = null
	if on and ResourceLoader.exists("res://assets/models/wlamanie/lina.glb"):
		_cuffs = (load("res://assets/models/wlamanie/lina.glb") as PackedScene).instantiate()
		add_child(_cuffs)
		_cuffs.top_level = true
		_place_cuffs()


## Lina jest uszyta na tułów robotnika - idzie za jego klatką piersiową.
func _place_cuffs() -> void:
	if _cuffs != null and get_model() != null:
		_cuffs.global_transform = get_model().chest_frame().orthonormalized()


## Skuty kumpel na celowniku.
func _cuffed_mate() -> Player:
	if HeistSession.live == null or HeistSession.live.cuffed.is_empty() or cuffed:
		return null
	for peer: int in HeistSession.live.cuffed:
		var pl: Player = Net.get_player(peer)
		if pl != null and pl != self and pl.global_position.distance_to(global_position) < 1.9 \
				and (-camera.global_basis.z).dot((pl.global_position + Vector3.UP * 0.7 - camera.global_position).normalized()) > 0.75:
			return pl
	return null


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
	if not is_equal_approx(_capsule.height, height):         # jak w _set_layers: samo ustawienie budzi rzeczy dookoła
		_capsule.height = height
	if not is_equal_approx(collision.position.y, _capsule.height * 0.5):
		collision.position.y = _capsule.height * 0.5
	# Udawane przewrócenie (przechył kamery i modelu) tylko gdy nie ma ragdolla.
	var fake: float = 0.0 if _ragdoll() != null else _down_blend
	head.position.y = lerpf(_eyes(height), 0.35, fake)
	head.rotation.z = fake * 1.2 + _stumble_roll() + _woozy_sway(0.17)
	if _model != null:
		_model.rotation.z = fake * PI * 0.5
		_model.position.y = fake * 0.3
	if _body_mesh != null:
		(_body_mesh.mesh as CapsuleMesh).height = height
		_body_mesh.position.y = lerpf(height * 0.5, 0.4, _down_blend)
		_body_mesh.rotation.z = _down_blend * PI * 0.5


## Wysokość oczu dla bieżącej wysokości kapsuły (w fotelu kapsuła jest skulona jak w kucki).
func _eyes(height: float) -> float:
	return remap(height, crouch_height, stand_height, crouch_eyes if vehicle == null else seat_eyes, stand_eyes)


func _slide_along() -> void:
	var before: Vector3 = velocity
	if ride_van == null:
		platform_floor_layers = 0xFFFFFFFF & ~ITEMS_LAYER if _odd_floor() else 0xFFFFFFFF
	move_and_slide()
	_calm_takeoff(before)


## Drobiazg wirujący między brzuchem gracza a ścianą silnik potrafi uznać za podłogę i liczy go jak karuzelę o promieniu metra:
## gracz odjeżdżał 20-40 m/s w bok. Podłogą nie jest to, co wiruje, co trzymamy w rękach i czego dotykamy wyżej niż stopami.
func _odd_floor() -> bool:
	if get_platform_angular_velocity().length() > SPIN_FLOOR:
		return true
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		for k in col.get_collision_count():
			var item := col.get_collider(k) as Grabbable
			if item != null and (item == grabber.held or (item.mass < TRINKET and col.get_position(k).y > global_position.y + FEET_ZONE)):
				return true
	return false


## Rzecz szarpnięta spod nóg oddaje graczowi swoją prędkość (silnik traktuje ją jak ruchomą platformę). Trochę podrzutu
## zostaje, ale nie lot nad dachy.
func _calm_takeoff(before: Vector3) -> void:
	if is_on_floor():
		return
	velocity.y = minf(velocity.y, maxf(before.y, 0.0) + TOSS_UP)
	var side := Vector3(velocity.x, 0.0, velocity.z)
	var most: float = maxf(TOSS_SIDE, Vector2(before.x, before.z).length())
	if side.length() > most:
		velocity = side.normalized() * most + Vector3.UP * velocity.y


## Co leży komuś na głowie, ma z niej zjechać: silnik wypychał spod niej gracza i sunął on z tabletem na czubku przez cały pokój.
func _push_way(item: Grabbable, way: Vector3) -> Vector3:
	if way.y < 0.6 or item.holder_count > 0:
		return way
	var off: Vector3 = item.global_position - global_position
	off.y = 0.0
	return (off.normalized() if off.length() > 0.02 else global_basis.z) * minf(item.mass * 0.13, 1.0)


func _push_bodies(before: Vector3) -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		# Każda dotknięta rzecz dostaje swoje: z wieży pudeł pchane było tylko dolne, przyciśnięte resztą, i wieża stała jak mur.
		var seen: Array[Grabbable] = []
		for k in col.get_collision_count():
			var item := col.get_collider(k) as Grabbable
			if item != null and item != grabber.held and not item in seen:
				seen.append(item)
				var way: Vector3 = -col.get_normal(k)
				var hit: float = maxf(before.dot(way) - bump_from, 0.0) if absf(way.y) < 0.6 else 0.0
				item.request_push(_push_way(item, way) * (push_force + bump_gain * hit))
		var part := col.get_collider() as RigidBody3D
		if part != null and part.has_meta("ragdoll"):
			# Wchodzimy w leżącego - przesuwamy go (u jego właściciela, od niego idzie pozycja).
			var rag: Ragdoll = part.get_meta("ragdoll")
			var who := rag.character as Player
			var push: Vector3 = -col.get_normal()
			push.y = 0.0
			if who != null and who != self and push.length() > 0.1:
				who.request_rag_push(String(part.get_meta("ragdoll_part")), push.normalized() * rag_push_impulse)
			var ped := rag.character as Pedestrian
			if ped != null and push.length() > 0.1 and PedestrianManager.instance != null and grabber.dragged_ped != ped:
				PedestrianManager.instance.request_rag_push(ped, String(part.get_meta("ragdoll_part")),
						push.normalized() * rag_push_impulse)


## Wchodzimy w leżącego kumpla (po niskich rękach i nogach kapsuła by po prostu przeszła) -
## kawałki ciała, które mamy pod nogami, dostają kopniaka w stronę naszego ruchu, a my
## trochę zwalniamy (brniemy przez ciało).
func _kick_lying(hvel: Vector3) -> void:
	var speed: float = hvel.length()
	if _down_timer > 0.0 or speed < 0.6:
		return
	var dir: Vector3 = hvel / speed
	for id: int in Net.players:
		var other: Player = Net.players[id]
		if other == self or not other.is_down() or (grabber.is_dragging() and grabber.dragged == other):
			continue
		var rag: Ragdoll = other.get_ragdoll()
		if rag == null or not rag.is_simulating() or rag.pelvis_position().distance_to(global_position) > 2.5:
			continue
		if rag.parts_near(global_position, _capsule.radius + 0.35, 0.9, dir).is_empty():
			continue
		other.request_rag_kick(global_position, dir, speed)
		velocity.x *= 0.8
		velocity.z *= 0.8
	var peds: PedestrianManager = PedestrianManager.instance
	if peds == null:
		return
	for ped: Pedestrian in peds.peds.values():
		if not ped.is_down() or not ped.ragdoll.is_simulating() or grabber.dragged_ped == ped \
				or ped.ragdoll.pelvis_position().distance_to(global_position) > 2.5:
			continue
		if ped.ragdoll.parts_near(global_position, _capsule.radius + 0.35, 0.9, dir).is_empty():
			continue
		peds.request_rag_kick(ped, global_position, dir, speed)
		velocity.x *= 0.8
		velocity.z *= 0.8


## Ktoś wszedł w nasze (leżące) ciało: impuls na kawałek, u właściciela tej postaci.
func request_rag_push(part: String, impulse: Vector3) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _rag_push_last < 0.1:
		return  # (kolizja zgłaszana co klatkę - wystarczy co 0,1 s)
	_rag_push_last = now
	_apply_rag_push(part, impulse)  # u siebie od razu (u właściciela - ta liczy się do pozycji)
	if not is_local:
		rpc_rag_push.rpc_id(get_multiplayer_authority(), part, impulse)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_rag_push(part: String, impulse: Vector3) -> void:
	if is_local and impulse.is_finite():
		_apply_rag_push(part, impulse.limit_length(rag_push_impulse * 1.5))


## Ktoś brnie przez nasze leżące ciało: kopniak dla kawałków przy jego nogach.
func request_rag_kick(from: Vector3, dir: Vector3, speed: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _rag_push_last < 0.1:
		return
	_rag_push_last = now
	_apply_rag_kick(from, dir, speed)
	if not is_local:
		rpc_rag_kick.rpc_id(get_multiplayer_authority(), from, dir, speed)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_rag_kick(from: Vector3, dir: Vector3, speed: float) -> void:
	var sender: Player = Net.get_player(multiplayer.get_remote_sender_id())
	if is_local and sender != null and from.is_finite() and dir.is_finite() \
			and sender.global_position.distance_to(from) < 4.0:
		_apply_rag_kick(from, dir.normalized(), clampf(speed, 0.0, 9.0))


func _apply_rag_kick(from: Vector3, dir: Vector3, speed: float) -> void:
	var rag: Ragdoll = _ragdoll()
	if rag == null:
		return
	dir.y = 0.0
	dir = dir.normalized()
	for part: String in rag.parts_near(from, 0.35 + 0.4, 0.9, dir):
		var rb: RigidBody3D = rag.body(part)
		# Kawałek dostaje mniej więcej prędkość idącego (lżejsze dalej, cięższe bliżej).
		rag.push_part(part, (dir + Vector3.UP * 0.2) * rb.mass * (speed * 0.5 + 0.3))


func _apply_rag_push(part: String, impulse: Vector3) -> void:
	var rag: Ragdoll = _ragdoll()
	if rag != null:
		rag.push_part(part, impulse)


# --- Przewracanie ---------------------------------------------------------------

func _update_down(delta: float) -> void:
	_getup_timer = maxf(0.0, _getup_timer - delta)
	_stumble_timer = maxf(0.0, _stumble_timer - delta)
	_bump_cd = maxf(0.0, _bump_cd - delta)
	_held_down = false
	_on_forks = _down_timer > 0.0 and _lying_on_forks()
	if _down_timer > 0.0 and (_is_dragged() or _on_forks):
		if _down_timer < 0.3:
			if Keys.is_action_just_pressed("jump") and not Settings.input_blocked():
				# Wyrywamy się: wstajemy i przez chwilę nikt nas nie złapie.
				_down_timer = 0.0
				_drag_ignore_until = Time.get_ticks_msec() / 1000.0 + 2.0
				_drags.clear()
			else:
				_down_timer = 0.3  # trzymany - leżymy dalej
				_held_down = true
	_knock_immune = maxf(0.0, _knock_immune - delta)
	if _down_timer > 0.0:
		_down_timer -= delta
		if _down_timer <= 0.0:
			_getup_timer = getup_no_sprint
			_knock_immune = 1.2
			velocity = Vector3.ZERO  # wstajemy z miejsca (prędkość "podążania" za ragdollem znika)
	_down_blend = move_toward(_down_blend, 1.0 if _down_timer > 0.0 else 0.0, 3.0 * delta)


## Wykonuje się na kliencie-właścicielu tej postaci.
## hit_height: wysokość trafienia od stóp (popchnięcie) - ta część ciała leci pierwsza.
## voluntary = "padnij" na żądanie (nie liczy się do gleb w nagrodach).
func knock_down(impulse: Vector3, duration: float, hit_height: float = -1.0, voluntary: bool = false) -> void:
	if not is_local or _down_timer > 0.0 or vehicle != null:
		return
	if minigame != null:
		minigame.leave()
	gear.shed_couch()
	if not voluntary:
		AwardTracker.local_add("knockdowns")
	_down_timer = duration
	flying = false
	net_down = true
	_knock_impulse = impulse.limit_length(6.5)  # (ciężka postać - nie lata po całej mapie)
	_knock_base = Vector3(velocity.x, maxf(velocity.y, -6.0), velocity.z).limit_length(10.0)
	_knock_hit_h = hit_height
	velocity += _knock_impulse
	# Cudze kopie muszą wiedzieć, jak postać poleciała - inaczej padają w miejscu, a dopiero
	# potem sprężyna synchronizacji ciągnie je tam, gdzie leży naprawdę.
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_knock_fx.rpc(_knock_base, _knock_impulse, hit_height)
	grabber.release()
	_broadcast_sfx("hurt")


## Wołane na HOŚCIE (z uderzenia przedmiotu lub z popchnięcia): przekazuje
## przewrócenie do właściciela postaci.
## Zwraca, czy przewrócenie poszło (false - już leży albo dopiero wstał).
func request_knockdown(impulse: Vector3, duration: float, hit_height: float = -1.0) -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_knock_request < duration + 0.5:
		return false  # już leży (lub dopiero wstał)
	_last_knock_request = now
	var owner_id: int = get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id():
		knock_down(impulse, duration, hit_height)
	else:
		rpc_knockdown.rpc_id(owner_id, impulse, duration, hit_height)
	return true


## Uderzenie (przedmiot, ściana, wpadnięcie na gracza, potknięcie o mebel...): z szansą `knock_chance`
## przewraca, inaczej tylko zachwianie. W trakcie zachwiania kolejne uderzenia się nie liczą -
## dłuższy kontakt to jeden rzut, a nie rzut co klatkę. Zwraca, czy przewróciło.
## Wykonuje się na kliencie-właścicielu tej postaci.
func take_hit(impulse: Vector3, duration: float, hit_height: float = -1.0) -> bool:
	if not is_local or _down_timer > 0.0 or _stumble_timer > 0.0 or vehicle != null:
		return false
	if randf() < knock_chance * gear.knock_mult():
		knock_down(impulse, duration, hit_height)
		return true
	stumble(impulse)
	return false


## Wołane na HOŚCIE: przekazuje uderzenie do właściciela postaci (on losuje skutek).
func request_hit(impulse: Vector3, duration: float, hit_height: float = -1.0) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_hit_request < stumble_duration:
		return  # jeszcze się chwieje po poprzednim
	_last_hit_request = now
	var owner_id: int = get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id():
		take_hit(impulse, duration, hit_height)
	else:
		rpc_hit.rpc_id(owner_id, impulse, duration, hit_height)


@rpc("any_peer", "call_remote", "reliable")
func rpc_hit(impulse: Vector3, duration: float, hit_height: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return  # uderzenia zgłasza tylko host
	take_hit(impulse, duration, hit_height)


@rpc("any_peer", "call_remote", "reliable")
func rpc_knockdown(impulse: Vector3, duration: float, hit_height: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return  # przewracać może tylko host
	knock_down(impulse, duration, hit_height)


## U pozostałych graczy: jak ta postać się przewróciła (do startu jej ragdolla u nich).
@rpc("authority", "call_remote", "reliable")
func _rpc_knock_fx(base: Vector3, impulse: Vector3, hit_height: float) -> void:
	if not (base.is_finite() and impulse.is_finite()):
		return
	_knock_base = base.limit_length(10.0)
	_knock_impulse = impulse.limit_length(6.5)
	_knock_hit_h = clampf(hit_height, -1.0, 2.0)
	_knock_fx_time = Time.get_ticks_msec() / 1000.0
	var rag: Ragdoll = _ragdoll()
	if rag != null and rag.is_simulating() and rag.sim_age() < 0.5:
		rag.kick(_knock_impulse, _knock_hit_h)  # stan "leży" doszedł pierwszy - dopychamy
		_knock_fx_time = -100.0


# --- Statystyki do nagród (AwardTracker) -------------------------------------------

## Czasy i dystans pieszo - tylko u właściciela postaci, sumowane lokalnie (host dostaje je
## raz, na koniec zlecenia).
func _track_awards(delta: float, sprinting: bool) -> void:
	if _down_timer > 0.0:
		AwardTracker.local_add("down_time", delta)
		if _is_dragged():
			AwardTracker.local_add("dragged_time", delta)
		return
	if grabber.is_dragging():
		AwardTracker.local_add("drag_time", delta)
	elif not grabber.is_holding():
		AwardTracker.local_add("idle_time", delta)
	if emotes != null and emotes.is_playing():
		AwardTracker.local_add("emote_time", delta)
	if sprinting and is_on_floor():
		AwardTracker.local_add("sprint_dist", Vector2(velocity.x, velocity.z).length() * delta)


# --- Potknięcia i inne źródła chaosu ----------------------------------------------

## Kondycja: sprint i noszenie ciężarów męczą (im cięższe, tym szybciej), marsz i postój
## regenerują. Na zero: ciężar wypada z rąk, a do odsapnięcia nie ma sprintu ani dźwigania.
func _update_stamina(delta: float, sprinting: bool, jumped: bool) -> void:
	var drain: float = 0.0
	if sprinting:
		drain += stamina_sprint_drain
	var share: float = grabber.mass_share()
	if share > stamina_carry_free:
		var over: float = (share - stamina_carry_free) / 30.0
		var moving: bool = _move_input != Vector2.ZERO
		drain += stamina_carry_drain * over * over * (1.0 if moving else stamina_hold_still)
	if jumped:
		stamina = maxf(0.0, stamina - stamina_jump_cost)
		_stamina_rest = 0.0
	if gear.drunk():
		drain = 0.0  # „Dźwig” trzyma na nogach
		_stamina_rest = stamina_regen_delay
	elif gear.winded():
		stamina = minf(stamina, 0.3)
		_stamina_rest = 0.0
	if drain > 0.0:
		stamina = maxf(0.0, stamina - drain * delta)
		_stamina_rest = 0.0
	else:
		_stamina_rest += delta
		if _stamina_rest >= stamina_regen_delay and not is_down():
			var rest: bool = _move_input == Vector2.ZERO or _crouching
			stamina = minf(1.0, stamina + (stamina_regen_rest if rest else stamina_regen_walk) * delta)
	if stamina <= 0.0 and not exhausted:
		exhausted = true
		if grabber.mass_share() > stamina_carry_free:
			grabber.release()  # nie dał rady - wypada z rąk
	elif exhausted and stamina >= stamina_recover:
		exhausted = false


## Jednorazowy wysiłek (rzut meblem).
func tire(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_stamina_rest = 0.0


## Czy w tym stanie podniesie (współ)dźwigany ciężar `share` kg.
func can_lift(share: float) -> bool:
	return not exhausted or share <= stamina_carry_free


## Potknięcie: krótkie zachwianie (mało sterowania, kopnięcie w `dir`, przechył kamery),
## przedmiotu nie puszczamy. Samo nigdy nie przewraca.
## Wykonuje się na kliencie-właścicielu tej postaci.
func stumble(dir: Vector3) -> void:
	if not is_local or _down_timer > 0.0 or _stumble_timer > 0.0 or vehicle != null:
		return
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else -global_basis.z
	_stumble_timer = stumble_duration
	_stumble_side = 1.0 if randf() < 0.5 else -1.0
	var side: Vector3 = dir.cross(Vector3.UP) * _stumble_side
	velocity += dir * stumble_kick + side * stumble_kick * 0.4
	_broadcast_sfx("stumble")


## Przechył kamery przy potknięciu [rad].
func _stumble_roll() -> float:
	if _stumble_timer <= 0.0:
		return 0.0
	var t: float = 1.0 - _stumble_timer / stumble_duration
	return sin(t * PI) * 0.2 * _stumble_side


## Komunikat na HUD-zie tego gracza (na podzielonym ekranie drugi go nie widzi).
func tell(text: String, style: String = "CartoonPanel") -> void:
	Couch.as_owner(self, func() -> void: get_tree().call_group("hud", "tell", text, style))


## Wołane na HOŚCIE: przekazuje potknięcie do właściciela postaci.
func request_stumble(dir: Vector3) -> void:
	var owner_id: int = get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id():
		stumble(dir)
	else:
		rpc_stumble.rpc_id(owner_id, dir)


@rpc("any_peer", "call_remote", "reliable")
func rpc_stumble(dir: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return  # potykać może tylko host
	stumble(dir)


## Godot przy floor_block_on_wall anuluje ruch, gdy idziemy ukośnie w pionową ścianę na
## przejściu z pochylni w płaską podłogę (np. na ostatnim stopniu schodów przy ścianie) -
## postać staje w miejscu. Jeśli mimo ruchu prawie się nie przesunęliśmy, a ściana jest
## pionowa, powtarzamy ruch bez tej blokady (zwykłe ślizganie wzdłuż ściany).
## Tylko pionowe ściany: na stromych pochyłościach (maski aut) blokada zostaje.
func _unstick_from_wall(vel_before: Vector3, pos_before: Vector3, delta: float) -> void:
	if not is_on_floor() or not is_on_wall() or absf(get_wall_normal().y) > 0.1:
		return
	var hvel := Vector3(vel_before.x, 0.0, vel_before.z)
	if hvel.length() < 0.5:
		return
	var moved: Vector3 = global_position - pos_before
	moved.y = 0.0
	if moved.length() > hvel.length() * delta * 0.25:
		return
	var n := Vector3(get_wall_normal().x, 0.0, get_wall_normal().z).normalized()
	if hvel.normalized().dot(-n) > 0.95:
		return  # prosto w ścianę - stoimy słusznie
	global_position = pos_before
	velocity = vel_before
	floor_block_on_wall = false
	_slide_along()
	floor_block_on_wall = true


## Po move_and_slide: o co uderzyliśmy i z jaką prędkością (sprzed zderzenia).
func _check_collisions_chaos(hvel_before: Vector3) -> void:
	if _down_timer > 0.0 or _knock_immune > 0.0:
		return
	var speed: float = hvel_before.length()
	for i in get_slide_collision_count():
		var ground := get_slide_collision(i).get_collider() as Node
		if ground != null and ground.is_in_group(STAIRS_GROUP):
			_stairs_until = Time.get_ticks_msec() + STAIRS_GRACE_MS
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n: Vector3 = col.get_normal()
		if n.y >= cos(floor_max_angle):
			continue  # po tym się chodzi (podłoga, schody, pochylnia) - to nie przeszkoda
		var n_h := Vector3(n.x, 0.0, n.z)
		if n_h.length() < 0.6:
			continue  # podłoga / pochylnia / sufit
		n_h = n_h.normalized()
		var into: float = hvel_before.dot(-n_h)
		var collider: Object = col.get_collider()
		var item := collider as Grabbable
		if collider is Player or collider is Pedestrian:
			continue  # (wpadnięcie na pieszego - _check_peds_chaos)
		if item != null:
			# Leżący gratul pod nogami przy sprincie.
			if speed < trip_speed or item == grabber.held or item.holder_count > 0 or into < 1.0:
				continue
			var top: float = item.top_height() - global_position.y
			if top > trip_max_height or top < 0.04:
				continue
			if item.mass < trip_light_mass:
				stumble(hvel_before)
			else:
				# Twarzą w podłogę: nogi zahaczone (część pędu zostaje), góra leci dalej - lekko,
				# bez wystrzelenia do przodu.
				velocity.x *= 0.55
				velocity.z *= 0.55
				take_hit(hvel_before.normalized() * 1.0 + Vector3.UP * 0.8, down_duration * 0.7)
			return
		# Świat (ściany, auta, van, kartony na placu). Niska przeszkoda: nogi stają, a reszta ciała
		# leci dalej - potknięcie / przewrotka przez nią (nie odbicie do tyłu).
		# Na schodach poręcze i ściany spoczników tylko zatrzymują.
		if into < low_trip_speed or Time.get_ticks_msec() < _stairs_until:
			continue
		var top: float = _obstacle_top(-n_h)
		if top >= low_obstacle_min and top <= low_obstacle_max:
			if into >= sprint_speed * 0.85:
				AwardTracker.local_add("wall_hits")
				take_hit(-n_h * 1.6 + Vector3.UP * 0.9, down_duration * 0.7)
			else:
				stumble(-n_h)
			return
		# Wysoka przeszkoda: tylko kontakt powyżej kolan - krawężniki i szwy podłogi się nie liczą.
		if col.get_position().y - global_position.y < 0.35:
			continue
		if into >= sprint_speed * wall_knock_fraction:
			AwardTracker.local_add("wall_hits")
			# Głowa w ścianę: zatacza się do tyłu albo osuwa się na ziemię pod nią (bez odlotu).
			take_hit(n_h * 1.1 + Vector3.UP * 0.3, down_duration * 0.7, 1.5)
			return


## Jak wysoka jest przeszkoda w kierunku `dir` (poziomo) [m nad stopami]: poziome promienie z osi
## postaci na kolejnych wysokościach - najwyższy, który jeszcze w coś trafia (0 = nic na wysokości
## kostek, np. krawężnik; 1,0 = wyższa niż low_obstacle_max).
func _obstacle_top(dir: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var reach: float = _capsule.radius + 0.3
	var top: float = 0.0
	for h: float in [0.22, 0.4, 0.55, 0.7, 0.85, 1.0]:
		var from: Vector3 = global_position + Vector3.UP * h
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1)
		q.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or hit["normal"].y >= cos(floor_max_angle):
			break  # nic albo pochylnia, na którą da się wejść
		top = h
	return top


## Zderzenie w biegu z innym graczem. Kapsuły graczy przez siebie przechodzą (maska kolizji
## bez warstwy graczy), więc liczy się zbliżenie na odległość ciał i prędkość zbliżania.
func _check_players_chaos(hvel_before: Vector3) -> void:
	if _down_timer > 0.0 or _bump_cd > 0.0 or _knock_immune > 0.0:
		return
	for id: int in Net.players:
		var other: Player = Net.players[id]
		if other == self or other.is_down() or other.collision.disabled:
			continue  # leżący albo siedzący w aucie
		var d: Vector3 = other.global_position - global_position
		if absf(d.y) > 1.2:
			continue
		d.y = 0.0
		var dist: float = d.length()
		if dist > _capsule.radius * 2.2 or dist < 0.001:
			continue
		var dir: Vector3 = d / dist
		var other_toward: float = -Vector3(other._remote_vel.x, 0.0, other._remote_vel.z).dot(dir)
		var closing: float = hvel_before.dot(dir) + other_toward
		if closing < bump_stumble_speed:
			continue
		_bump_cd = 1.0
		# Na pewno leżą tylko wtedy, gdy obaj wbiegają w siebie (nie w stojącego).
		var knock: bool = closing >= bump_knock_speed and other_toward > 1.0
		if knock:
			knock_down(-dir * 1.6 + Vector3.UP * 0.5, down_duration * 0.8)
		else:
			take_hit(-dir * 1.6 + Vector3.UP * 0.5, down_duration * 0.8)
		_request_bump(other, dir, knock)
		return


## Wpadnięcie na pieszego: w biegu go przewraca (a nas tylko spowalnia, przy pełnym impecie
## też się potykamy), idąc - odpychamy go z drogi.
func _check_peds_chaos(hvel_before: Vector3) -> void:
	var peds: PedestrianManager = PedestrianManager.instance
	if peds == null or _down_timer > 0.0:
		return
	for ped: Pedestrian in peds.peds.values():
		if not ped.is_standing():
			continue
		var d: Vector3 = ped.global_position - global_position
		if absf(d.y) > 1.2:
			continue
		d.y = 0.0
		var dist: float = d.length()
		if dist > _capsule.radius + Pedestrian.RADIUS + 0.2 or dist < 0.001:
			continue
		var dir: Vector3 = d / dist
		var closing: float = (hvel_before - Vector3(ped.vel.x, 0.0, ped.vel.z)).dot(dir)
		if closing < 0.8:
			continue
		peds.request_bump(ped, dir * closing)
		if closing >= PedestrianManager.KNOCK_CLOSING:
			velocity.x *= 0.6
			velocity.z *= 0.6
			if closing >= bump_knock_speed and _knock_immune <= 0.0:
				stumble(-dir)
		return


## Schody i pochylnie z ciężkim przedmiotem: losowe potknięcie (w dół zbocza groźniej).
func _check_slope_chaos(delta: float) -> void:
	if _down_timer > 0.0 or not is_on_floor() or not grabber.is_holding():
		return
	var n: Vector3 = get_floor_normal()
	if rad_to_deg(acos(clampf(n.y, -1.0, 1.0))) < slope_min_angle:
		return
	var share: float = grabber.mass_share()
	if share < slope_min_mass:
		return
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var downhill := Vector3(n.x, 0.0, n.z).normalized()
	var rate: float = slope_stumble_rate * clampf(share / 60.0, 0.0, 1.5) \
			* clampf(hvel.length() / walk_speed, 0.0, 1.5)
	if hvel.dot(downhill) > 0.0:
		rate *= 1.5
	if randf() < rate * delta:
		stumble(downhill)


## Zderzenie w biegu: drugiego gracza przewraca (`knock`) albo uderza host.
func _request_bump(other: Player, dir: Vector3, knock: bool) -> void:
	var target_id: int = other.get_multiplayer_authority()
	if multiplayer.is_server():
		_server_bump(multiplayer.get_unique_id(), target_id, dir, knock)
	else:
		rpc_bump.rpc_id(1, target_id, dir, knock)


@rpc("any_peer", "call_remote", "reliable")
func rpc_bump(target_id: int, dir: Vector3, knock: bool) -> void:
	if multiplayer.is_server():
		_server_bump(multiplayer.get_remote_sender_id(), target_id, dir, knock)


func _server_bump(sender_id: int, target_id: int, dir: Vector3, knock: bool) -> void:
	var sender: Player = Net.get_player(sender_id)
	var target: Player = Net.get_player(target_id)
	if sender == null or target == null or sender == target:
		return
	if sender.global_position.distance_to(target.global_position) > 3.0:
		return  # zapas na opóźnienie sieci
	dir = dir.limit_length(1.0)
	if knock:
		target.request_knockdown(dir * 1.6 + Vector3.UP * 0.5, target.down_duration * 0.8)
	else:
		target.request_hit(dir * 1.6 + Vector3.UP * 0.5, target.down_duration * 0.8)


## Spadamy komuś na głowę: odbijamy się, a on dostaje uderzenie (zwykle się chwieje). Kapsuły graczy przez siebie
## przechodzą, więc liczy się położenie stóp względem czubka jego głowy.
func _check_head_bounce(vy_before: float) -> void:
	if _down_timer > 0.0 or vy_before > -0.5 or _bump_cd > 0.0:
		return
	for id: int in Net.players:
		var other: Player = Net.players[id]
		if other == self or other.is_down() or other.collision.disabled:
			continue
		var d: Vector3 = other.global_position - global_position
		var head_top: float = other.global_position.y + other._capsule.height
		if Vector2(d.x, d.z).length() > _capsule.radius * 1.8:
			continue
		if global_position.y < head_top - 0.3 or global_position.y > head_top + 0.25:
			continue
		_bump_cd = 1.0
		velocity.y = head_bounce_velocity
		var dir := Vector3(d.x, 0.0, d.z)
		if dir.length() < 0.05:
			dir = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
		_request_bump(other, dir.normalized(), false)
		_broadcast_sfx("shove")
		AwardTracker.local_add("head_jumps")
		AwardTracker.report(other.get_multiplayer_authority(), "stomped")
		return


# --- Ciągnięcie leżącego (wołają chwytacze innych graczy) -------------------------

## Ktoś trzyma tę (leżącą) postać za część ciała. Siłę liczy ragdoll właściciela postaci
## (od niego idzie net_hips); u ciągnącego przykładamy ją też do jego kopii, żeby ręka
## kumpla szła za kursorem bez opóźnienia sieci.
func request_drag(part: String, point: Vector3, target: Vector3, k: float, c: float, f: float) -> void:
	var my_id: int = multiplayer.get_unique_id()
	_store_drag(my_id, part, point, target, k, c, f)
	var owner_id: int = get_multiplayer_authority()
	if owner_id != my_id:
		rpc_drag.rpc_id(owner_id, part, point, target, k, c, f)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_drag(part: String, point: Vector3, target: Vector3, k: float, c: float, f: float) -> void:
	var sender: Player = Net.get_player(multiplayer.get_remote_sender_id())
	if not is_local or sender == null or sender == self:
		return
	if sender.global_position.distance_to(global_position) > 6.0:
		return  # za daleko (zapas na opóźnienie sieci)
	if Time.get_ticks_msec() / 1000.0 < _drag_ignore_until:
		return
	# Siły jak w chwycie przedmiotu, ale z limitem (nie ufamy liczbom z sieci).
	_store_drag(multiplayer.get_remote_sender_id(), part, point, target,
			clampf(k, 0.0, 400.0), clampf(c, 0.0, 60.0), clampf(f, 0.0, 500.0))


func _store_drag(id: int, part: String, point: Vector3, target: Vector3, k: float, c: float, f: float) -> void:
	_drags[id] = {"part": part, "point": point, "target": target, "k": k, "c": c, "f": f,
			"stamp": Time.get_ticks_msec() / 1000.0}


## Leżymy (ragdoll) na podniesionych widłach wózka widłowego.
func _lying_on_forks() -> bool:
	var rag: Ragdoll = _ragdoll()
	return rag != null and rag.is_simulating() and Forklift.lifting(get_tree(), rag.pelvis_position())


func _is_dragged() -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	for id: int in _drags:
		if now - float(_drags[id]["stamp"]) < 0.3:
			return true
	return false


func _apply_drags(rag: Ragdoll) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	for id: int in _drags.keys():
		var d: Dictionary = _drags[id]
		if now - float(d["stamp"]) > 0.3:
			_drags.erase(id)  # puścił (albo zgubione pakiety)
			continue
		rag.apply_hold(d["part"], d["point"], d["target"], d["k"], d["c"], d["f"])


# --- Ragdoll ---------------------------------------------------------------------

func get_ragdoll() -> Ragdoll:
	return _ragdoll()


func _ragdoll() -> Ragdoll:
	return _model.ragdoll if _model != null else null


## Włącza ragdoll przy przewróceniu, wyłącza (wstawanie) po nim; kamera z głowy; sieć.
## Działa dla własnej postaci i dla cudzych kopii (każdy liczy ragdoll u siebie).
func _update_ragdoll(delta: float) -> void:
	var rag: Ragdoll = _ragdoll()
	if rag == null:
		return
	var down: bool = is_down() and vehicle == null
	if down and not rag.is_simulating():
		var vel: Vector3 = _knock_base
		var impulse: Vector3 = _knock_impulse
		var hit_h: float = _knock_hit_h
		if not is_local and Time.get_ticks_msec() / 1000.0 - _knock_fx_time > 1.0:
			# Cudza kopia bez danych z sieci (np. przewrócił się sam) - zgadujemy z ruchu.
			vel = _remote_vel
			impulse = Vector3.ZERO
			hit_h = -1.0
		rag.start(vel.limit_length(14.0), impulse, -global_basis.z, hit_h)
		_knock_impulse = Vector3.ZERO
		_knock_hit_h = -1.0
		_knock_fx_time = -100.0
		if is_local:
			_begin_ragdoll_camera()
	elif not down and rag.is_simulating():
		rag.stop(getup_blend)

	if rag.is_simulating():
		_apply_drags(rag)
		if is_local:
			net_hips = rag.pelvis_position()
		elif net_hips != Vector3.ZERO:
			rag.pull_pelvis(net_hips)
	else:
		_drags.clear()
	if is_local:
		_update_ragdoll_camera(delta)


func _begin_ragdoll_camera() -> void:
	var head_body: RigidBody3D = _ragdoll().body("head")
	if head_body == null:
		return
	# Obrót kamery względem głowy z chwili upadku; pozycja: środek głowy, lekko do przodu
	# (gdyby zostać na wysokości oczu, kamera wchodziłaby w podłogę przy leżeniu twarzą w dół).
	_rag_cam_offset = head_body.global_transform.affine_inverse() * camera.global_transform
	_rag_cam_offset.origin = (_rag_cam_offset.basis * Vector3.FORWARD) * 0.02
	_rag_cam_tf = head_body.global_transform * _rag_cam_offset
	_rag_cam_w = 1.0


func _update_ragdoll_camera(delta: float) -> void:
	var rag: Ragdoll = _ragdoll()
	var head_body: RigidBody3D = rag.body("head")
	if _rag_cam_w <= 0.0:
		return
	if head_body != null and rag.is_simulating():
		var wanted: Transform3D = rag.visual_transform("head") * _rag_cam_offset  # (bez skoków przy rozjechanym stawie)
		_rag_cam_tf = _rag_cam_tf.interpolate_with(wanted, 1.0 - exp(-14.0 * delta))
	else:
		_rag_cam_w = move_toward(_rag_cam_w, 0.0, delta / maxf(getup_blend, 0.05))
	if _rag_cam_w <= 0.0:
		camera.transform = _cam_local
		return
	var normal: Transform3D = head.global_transform * _cam_local
	camera.global_transform = normal.interpolate_with(_rag_cam_tf, _rag_cam_w)


# --- Popchnięcie (F) ----------------------------------------------------------------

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
	var peds: PedestrianManager = PedestrianManager.instance
	var ped: Pedestrian = peds.shove_target(global_position, forward, best_dist) if peds != null else null
	if ped != null:
		# Pieszy bliżej niż gracz (albo żadnego gracza) - popychamy pieszego.
		_shove_cd = shove_cooldown
		_broadcast_sfx("shove")
		var push_dir: Vector3 = ped.global_position - global_position
		push_dir.y = 0.0
		push_dir = push_dir.normalized()
		var hard: bool = Vector2(velocity.x, velocity.z).length() > shove_sprint_speed
		var impulse: Vector3 = push_dir * shove_sprint_impulse + Vector3.UP * shove_sprint_lift if hard \
				else push_dir * shove_impulse + Vector3.UP * shove_lift
		peds.request_shove(ped, impulse, _shove_aim_height(ped))
		return
	if best_id == -1:
		# Nikogo do popchnięcia - może przewrócone auto do postawienia na koła?
		var van: Van = _tipped_van_nearby()
		if van != null:
			_shove_cd = shove_cooldown
			van.request_flip()
		return
	_shove_cd = shove_cooldown
	_broadcast_sfx("shove")
	var strong: bool = Vector2(velocity.x, velocity.z).length() > shove_sprint_speed
	var hit_h: float = _shove_aim_height(Net.players[best_id])
	if multiplayer.is_server():
		_server_shove(multiplayer.get_unique_id(), best_id, strong, hit_h)
	else:
		rpc_shove.rpc_id(1, best_id, strong, hit_h)


## Na jakiej wysokości (od jego stóp) celujemy w popychanego: tam, gdzie promień z kamery
## mija jego oś (głowa, tułów, biodra, nogi).
func _shove_aim_height(other: Node3D) -> float:
	var o: Vector3 = camera.global_position
	var d: Vector3 = -camera.global_basis.z
	var dh := Vector2(d.x, d.z)
	var to := Vector2(other.global_position.x - o.x, other.global_position.z - o.z)
	var t: float = to.dot(dh) / maxf(dh.length_squared(), 0.0001)
	var y: float = o.y + d.y * maxf(t, 0.0)
	return clampf(y - other.global_position.y, 0.15, stand_height)


## Przewrócone auto obok gracza, które da się postawić na koła (F), albo null.
func _tipped_van_nearby() -> Van:
	for node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van != null and van.can_flip_from(global_position):
			return van
	return null


@rpc("any_peer", "call_remote", "reliable")
func rpc_shove(target_id: int, strong: bool, hit_height: float) -> void:
	if multiplayer.is_server():
		_server_shove(multiplayer.get_remote_sender_id(), target_id, strong, clampf(hit_height, 0.0, 2.0))


func _server_shove(sender_id: int, target_id: int, strong: bool, hit_height: float = 1.0) -> void:
	var sender: Player = Net.get_player(sender_id)
	var target: Player = Net.get_player(target_id)
	if sender == null or target == null or sender == target:
		return
	var offset: Vector3 = target.global_position - sender.global_position
	offset.y = 0.0
	if offset.length() > shove_reach + 1.0:  # zapas na opóźnienie sieci
		return
	AwardTracker.server_add(sender_id, "shoves")
	if strong:
		# Z rozbiegu: kumpel leci w powietrze.
		target.request_knockdown(offset.normalized() * shove_sprint_impulse + Vector3.UP * shove_sprint_lift,
				shove_down_duration + 0.5, hit_height)
	else:
		target.request_knockdown(offset.normalized() * shove_impulse + Vector3.UP * shove_lift, shove_down_duration,
				hit_height)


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
	var moved: Vector3 = _own_step()
	moved.y = 0.0
	var speed: float = moved.length() / delta
	if speed > 30.0:
		speed = 0.0  # teleport/spawn, nie ruch
		moved = Vector3.ZERO
	_step_vel = moved / delta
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
	# Dźwięk wtedy, gdy stopa naprawdę dotyka ziemi (WorkerMotion), w przybliżeniu co `interval`.
	var landed: bool = true
	if _model != null and _model.motion != null:
		landed = _model.motion.contacts != _step_contact
		_step_contact = _model.motion.contacts
	if (landed and _step_timer >= interval * 0.8) or _step_timer >= interval * 1.6:
		_step_timer = 0.0
		_play_step(gait, 0.0)


## Przesunięcie od poprzedniej klatki względem tego, na czym stoi: w pace jadącego auta gracz nie „idzie”.
func _own_step() -> Vector3:
	var van: Van = null
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		if node is Van and (node as Van).carries(global_position):
			van = node as Van
	var moved: Vector3 = global_position - _last_step_pos
	if van != null and van == _step_van:
		moved = van.global_basis * (van.to_local(global_position) - _step_in_van)
	_step_van = van
	if van != null:
		_step_in_van = van.to_local(global_position)
	_last_step_pos = global_position
	return moved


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
	for sound: String in ["shove", "hurt", "stumble"]:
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
	if _model != null and _model.motion != null:
		_model.motion.act(sound)  # popchnięcie, potknięcie, oberwanie
	if sound == "stumble" and not _sfx_streams.has(sound):
		sound = "shove"  # brak stumble*.wav w assets/audio/player/ - stęknięcie z popchnięcia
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
		visible = not van.hides_occupants() or (van.crew != null and van.crew.leaning(found[1]))  # w kabinie nikogo nie widać, wychylonego tak
		return
	visible = gear.couch == null
	collision.disabled = gear.couch != null
	_set_layers(0 if net_down or gear.couch != null else PLAYERS_LAYER, collision_mask)  # leżący nie blokuje innych
	head.rotation.y = 0.0
	if not net_position.is_finite():
		return  # uszkodzony stan z sieci - zostajemy w ostatnim dobrym miejscu
	var t: float = 1.0 - exp(-remote_smoothing * delta)
	var yaw_now: float = net_yaw
	var step: Vector3                 # krok w tej klatce (na pace: względem busa)
	if net_ride:   # jedzie na pace: gładko względem naszej kopii busa, nie ulicy
		var bus: Van = _nearest_van()
		if bus == null:
			return
		var here: Vector3 = bus.global_transform.affine_inverse() * global_position
		if bus == _ride_seen:
			here = _ride_from.origin
		_ride_seen = bus
		_ride_from.origin = here + ((net_position - here) * t).limit_length(COPY_STEP * 0.5)
		step = bus.global_basis * (_ride_from.origin - here)
		global_position = bus.global_transform * _ride_from.origin
		yaw_now += atan2(bus.global_basis.z.x, bus.global_basis.z.z)
	else:
		_ride_seen = null
		# Daleki skok (Unstuck, wysiadanie) od razu na miejsce - inaczej kopia przejechałaby przez wszystko po drodze.
		step = net_position - global_position
		if step.length() > 7.0:
			global_position = net_position
			step = Vector3.ZERO
		else:
			step = (step * t).limit_length(COPY_STEP)
			global_position += step
	if multiplayer.is_server():
		# Po przycięciu sieci kopia nadrabia zaległe metry z prędkością kilkunastu m/s i obijałaby meble, które jej właściciel
		# dawno obszedł: dla silnika fizyki napiera najwyżej tak, jak przy zwykłym opieraniu się o mebel.
		var speed: Vector3 = step / maxf(delta, 0.001)
		PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, speed.limit_length(COPY_PUSH) - speed)
	_remote_vel = _remote_vel.lerp((global_position - _remote_prev_pos) / maxf(delta, 0.001), 0.3)
	_remote_prev_pos = global_position
	# Zawsze pionowo: po wyjściu z auta zostawał przechył fotela (pochylone auto na zboczu).
	rotation = Vector3(0.0, lerp_angle(rotation.y, yaw_now, t), 0.0)
	head.rotation.x = lerpf(head.rotation.x, net_pitch, t)
	_down_blend = move_toward(_down_blend, 1.0 if net_down else 0.0, 3.0 * delta)
	_apply_height(lerpf(_capsule.height, net_height, t))
	_update_ragdoll(delta)
	_update_footsteps(delta, net_on_floor)
	_update_model(false)


func _nearest_van() -> Van:
	var best: Van = null
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van != null and van.is_company_van() and (best == null or van.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = van
	return best


func _setup_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop: String in [":net_position", ":net_yaw", ":net_pitch", ":net_height", ":net_down", ":net_on_floor", ":net_holding", ":net_head_yaw", ":net_hips", ":net_ride"]:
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


# --- Emotki --------------------------------------------------------------------------

## Koło emotek i przerywanie emotki (własna postać, co klatkę fizyki).
func _update_emotes() -> void:
	var steady: bool = _down_timer <= 0.0 and _stumble_timer <= 0.0 and _air_time < 0.25
	var can_start: bool = steady and not gear.in_hand() and not _crouching and not grabber.is_holding() and not grabber.is_dragging()
	talk.local_update(get_physics_process_delta_time(), steady and vehicle == null)
	emotes.local_input(can_start and not talk.wheel_open())
	if emotes.is_playing() and (not steady or _move_input != Vector2.ZERO or _jump_pressed or _crouch_held
			or grabber.is_holding() or Keys.is_action_just_pressed("grab")):
		request_emote("")


## Chowanie łupu do kieszeni (Pocketing): tylko stojąc w miejscu, z pustymi rękami.
func _update_pocketing(delta: float) -> void:
	var steady: bool = _down_timer <= 0.0 and _stumble_timer <= 0.0 and _air_time < 0.25 and not _crouch_held \
			and _move_input == Vector2.ZERO and not _jump_pressed and not Keys.is_action_pressed("grab")
	pocketing.local_update(delta, steady)


## Animacja chowania u wszystkich graczy (Pocketing.apply_anim): ścieżka rzeczy = start,
## pusta = przerwane, "." = schowane.
func request_pocket_anim(item_path: NodePath) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		pocketing.apply_anim(item_path)
	else:
		rpc_pocket_anim.rpc(item_path)


@rpc("authority", "call_local", "reliable")
func rpc_pocket_anim(item_path: NodePath) -> void:
	pocketing.apply_anim(item_path)


## Model postaci (CharacterModel) - też dla innych skryptów postaci (Pocketing).
func get_model() -> CharacterModel:
	return _model


## Start emotki (id) albo jej koniec ("") u wszystkich graczy. Woła właściciel postaci.
## cancelled = przerwana (rekwizyty mogą zostać w świecie, np. tlący się papieros).
func request_emote(id: String, cancelled: bool = true) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_apply_emote(id, cancelled)
	else:
		rpc_emote.rpc(id, cancelled)


@rpc("authority", "call_local", "reliable")
func rpc_emote(id: String, cancelled: bool) -> void:
	_apply_emote(id, cancelled)


func _apply_emote(id: String, cancelled: bool) -> void:
	if emotes == null:
		return
	if id == "":
		emotes.stop(cancelled)
	else:
		emotes.start(id)


## Postać jest trochę większa niż jej kapsuła i oczy: przy meblach wygląda jak dorosły chłop, a kamera zostaje na swojej wysokości.
const MODEL_SCALE: float = 1.09


## Postać (model ze szkieletem) dla każdego gracza. Własną widać tylko w kamerze zza auta i po cieniu.
func _build_model() -> void:
	_model = CharacterModel.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	var fallback: int = CharacterModel.MAIN_VARIANT if CharacterModel.MAIN_ONLY else randi() % CharacterModel.VARIANTS.size()
	_model.setup(skin if skin >= 0 else fallback)
	_wear_look()
	Net.looks_changed.connect(_wear_look)
	if is_local:
		_model.set_render_layers(own_layer())
	add_to_group(LampGate.BODIES)
	LampGate.split(_model, LampGate.LAYER)


## Kolory i wzory z garderoby (WorkerLook).
func _wear_look() -> void:
	_model.set_outfit(WorkerLook.outfit(Net.look_of(get_multiplayer_authority())))


func _update_model(seated: bool) -> void:
	if _model == null:
		return
	var crouch: float = clampf((stand_height - net_height) / maxf(stand_height - crouch_height, 0.01), 0.0, 1.0)
	seated = seated or vehicle != null
	_guide_motion()
	_model.update_state(0.0 if seated else _ground_speed, 0.0 if seated else crouch, net_on_floor,
			net_down, net_holding, seated)
	_model.look_yaw = (_seat_yaw if is_local else net_head_yaw) if seated else 0.0
	_model.look_pitch = 0.0 if net_down else head.rotation.x + Voice.nod(get_multiplayer_authority())


## Dla WorkerMotion: prawdziwy ruch, niesiona rzecz i zamach.
func _guide_motion() -> void:
	var m: WorkerMotion = _model.motion
	if m == null:
		return
	_model.guided = true
	var vy: float = velocity.y if is_local else _remote_vel.y
	m.velocity = global_basis.inverse() * Vector3(_step_vel.x, 0.0, _step_vel.z) / MODEL_SCALE + Vector3.UP * (0.0 if net_on_floor else vy)
	m.yaw = global_rotation.y
	m.gear_in_hand = gear != null and gear.in_hand()
	var was: Grabbable = m.item as Grabbable if is_instance_valid(m.item) else null
	var it: Grabbable = null
	if net_holding:
		it = grabber.held if is_local else _find_held(was)
	if is_instance_valid(it):
		m.item_size = it.size
		m.load_kg = it.mass / float(maxi(1, it.holder_count))
		m.windup = maxf(grabber.charge, 0.0) if is_local else (1.0 if it.winding > 0 else 0.0)
	else:
		if was != null and m.windup > 0.15 and not net_holding:
			m.act("throw")
		it = null
		m.windup = 0.0
		m.load_kg = 0.0
	m.item = it


## Co niesie cudza postać: najbliższa trzymana rzecz przed nią (z sieci wiadomo tylko, że coś niesie).
func _find_held(before: Grabbable) -> Grabbable:
	if before != null and before.holder_count > 0 and Engine.get_physics_frames() % 15 != 0:
		return before
	var best: Grabbable = null
	var best_d: float = 3.4
	for group: String in ["grabbables", "gear"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var it := node as Grabbable
			if it == null or it.holder_count == 0:
				continue
			var to: Vector3 = it.global_position - global_position
			var d: float = to.length() - it.size.length() * 0.25 + (1.0 if to.dot(-global_basis.z) < 0.0 else 0.0)
			if d < best_d:
				best_d = d
				best = it
	return best


## Gest widoczny dla wszystkich (np. "use" przy drzwiach). Woła właściciel postaci.
func show_act(act_name: String) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		rpc_act(act_name)
	else:
		rpc_act.rpc(act_name)


@rpc("authority", "call_local", "unreliable")
func rpc_act(act_name: String) -> void:
	if _model != null and _model.motion != null:
		_model.motion.act(act_name)


## Nazwa nad głową cudzej postaci.
func _build_remote_visual() -> void:
	var id: int = get_multiplayer_authority()
	var label := Label3D.new()
	label.text = Net.get_player_name(id)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.005
	label.position = Vector3(0, stand_height + 0.4, 0)
	add_child(label)
	var mark := VoiceMark.new()
	mark.peer_id = id
	mark.label = label
	add_child(mark)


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
	if _ejected > 0:   # "Odklej postać" z fotela: czekamy, aż host zwolni miejsce, zamiast wskoczyć z powrotem
		_ejected = 0 if found.is_empty() else _ejected - 1
		found = []
	if found.is_empty():
		if seat >= 0:   # nie `vehicle != null`: usunięte auto porównuje się już jak null, a gracz zostałby bez kolizji
			_leave_seat()
	elif found[0] != vehicle or found[1] != seat:
		_enter_seat(found[0], found[1])


func _on_interact() -> void:
	if vehicle != null:
		if vehicle.crew == null or not vehicle.crew.try_snatch(seat):
			vehicle.request_exit()
	elif interactor != null and is_instance_valid(interactor.looked_at):
		return  # E obsługuje Interactor (drzwi, brama...)
	elif _cuffed_mate() != null and not grabber.is_holding():
		var tied: Player = _cuffed_mate()
		HeistSession.live.work.start("free", tied, tied.get_multiplayer_authority())
	elif not grabber.is_holding() and pocketing.try_pass():
		return
	elif talk.target != null and is_instance_valid(talk.target):
		talk.press()
	elif car_pick != null and car_pick.active():
		return  # E zaczepia zapadki (CarPick)
	elif car_pick != null and car_pick.aimed != null:
		car_pick.begin()
	elif _interact_van != null and is_instance_valid(_interact_van):
		_interact_van.request_interact(_interact_action)


func _enter_seat(van: Van, seat_index: int) -> void:
	vehicle = van
	seat = seat_index
	flying = false
	collision.disabled = true
	velocity = Vector3.ZERO
	grabber.release()
	gear.shed_couch()
	collision.disabled = true
	_crouching = false
	_seat_yaw = 0.0
	# W pojeździe zawsze kamera zza pojazdu (bez widoku z pierwszej osoby). Van chowa postać w kabinie.
	visible = not van.hides_occupants()
	_third_person = true
	if emotes.is_playing():
		request_emote("")
	_update_camera()


func _leave_seat() -> void:
	var van: Van = vehicle
	var old_seat: int = seat
	vehicle = null
	seat = -1
	visible = true
	collision.disabled = false
	velocity = Vector3.ZERO
	# Wysiadamy pionowo (bez przechyłu auta), patrząc tam, gdzie patrzyła głowa.
	var fwd: Vector3 = -global_basis.z
	var yaw: float = atan2(-fwd.x, -fwd.z) + _seat_yaw
	global_basis = Basis(Vector3.UP, yaw)
	head.rotation.y = 0.0
	_seat_yaw = 0.0
	net_head_yaw = 0.0
	if is_instance_valid(van):
		var points: Array[Vector3] = van.exit_points(old_seat)
		var spot: Vector3 = _exit_spot(van, van.seat_transform(old_seat).origin, points)
		if leave_to_bed:
			for p in van.bed_points():
				if _space_free(p):
					spot = p
					break
		elif van.linear_velocity.length() > 6.0 or absf(van.net_speed) > 6.0:   # wyskok w biegu
			velocity = van.global_basis.z * van.net_speed * 0.8
		leave_to_bed = false
		global_position = spot
	_third_person = false
	_update_camera()


## Pierwszy wolny punkt, do którego z fotela nie prowadzi droga przez ścianę (auto dosunięte do domu nie wpuszcza do środka).
## Zastawione drzwi z każdej strony: na dach pojazdu.
func _exit_spot(van: Van, from: Vector3, points: Array[Vector3]) -> Vector3:
	var space := get_world_3d().direct_space_state
	var open: Array[Vector3] = points.filter(_space_free)
	for p in open:
		var way := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.9, p + Vector3.UP * 0.9, 1, [get_rid(), van.get_rid()])
		if space.intersect_ray(way).is_empty():
			return p
	var top: Vector3 = van.global_position + Vector3.UP * 5.0
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(top, van.global_position, van.collision_layer))
	if hit.get("collider") == van and _space_free(hit["position"] + Vector3.UP * 0.05):
		return hit["position"] + Vector3.UP * 0.05
	return points[0] if open.is_empty() else open[0]


## Pasażer wychylony z okna: widok z pierwszej osoby, po schowaniu się znowu zza busa.
func _show_window(on: bool) -> void:
	if on == not _third_person:
		return
	_third_person = not on
	visible = not vehicle.hides_occupants()
	_update_camera()


## Kierunek patrzenia: z okna kamera głowy, zza busa kamera za autem.
func view_direction() -> Vector3:
	if vehicle != null and _third_person and _chase_cam != null:
		return (-_chase_cam.global_basis.z + Vector3.UP * 0.12).normalized()
	return -camera.global_basis.z


## Jazda na pace na własnych nogach: gracz przesuwa się i obraca razem z busem, a rozpęd, hamowanie i zakręty
## nim rzucają. Po wypadnięciu leci dalej z prędkością busa.
func _ride_along(delta: float) -> void:
	var van: Van = null
	if vehicle == null and not noclip and not flying:
		for node: Node in get_tree().get_nodes_in_group("vehicles"):
			var v := node as Van
			if v != null and v.carries(global_position) and global_position.y - v.global_position.y < 3.6:
				van = v
	if van != ride_van:
		if ride_van != null and van == null and vehicle == null and is_instance_valid(ride_van):
			velocity += _ride_vel
			if _ride_vel.length() > 5.0 and _down_timer <= 0.0 and not flying:
				knock_down(_ride_vel.limit_length(3.0), down_duration)
		ride_van = van
		platform_floor_layers = 0 if van != null else 0xFFFFFFFF
		_ride_vel = Vector3.ZERO
		if van != null:
			_ride_from = van.global_transform
			_ride_vel = van.global_basis.z * van.net_speed
		return
	if van == null:
		return
	var now: Transform3D = van.global_transform
	var move: Transform3D = now * _ride_from.affine_inverse()
	var to: Vector3 = move * global_position
	var vel: Vector3 = (to - global_position) / delta
	if vel.length() < 60.0:
		global_position = to
		rotation.y += _ride_from.basis.z.signed_angle_to(now.basis.z, Vector3.UP)
		# Rzuca dopiero wygładzone przyspieszenie busa - surowe szarpie, bo u gościa bus dogania pozycje z sieci.
		var smooth: Vector3 = _ride_vel.lerp(vel, 1.0 - exp(-delta * 7.0))
		var push: Vector3 = (_ride_vel - smooth) / delta
		push.y = 0.0
		_ride_vel = smooth
		if is_on_floor() and push.length() > RIDE_FIRM:
			velocity += push.limit_length(22.0) * (1.0 - RIDE_FIRM / push.length()) * RIDE_PUSH * delta
	_ride_from = now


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
	var t: Transform3D = vehicle.seat_transform(seat)
	global_basis = t.basis              # ciało siedzi nieruchomo przodem do kierownicy...
	head.rotation.y = _seat_yaw         # ...a mysz obraca tylko głowę (i kamerę FPP)
	global_position = t.origin
	_apply_height(move_toward(_capsule.height, crouch_height, 6.0 * delta))

	if AwardTracker.active:
		AwardTracker.local_add("driver_time" if seat == Van.SEAT_DRIVER else "passenger_time", delta)
	if Keys.is_action_just_pressed("radio") and not Settings.input_blocked() and vehicle.radio != null and not vehicle is Forklift:
		vehicle.radio.request_next()
	var keys: String = "[%s] Get out" % Settings.event_text("interact")
	if seat == Van.SEAT_DRIVER:
		var throttle: float = 0.0
		var steer: float = 0.0
		var handbrake: bool = false
		if not Settings.input_blocked():
			throttle = Keys.get_axis("move_back", "move_forward")
			steer = Keys.get_axis("move_right", "move_left")
			handbrake = Keys.is_action_pressed("jump")
		vehicle.send_drive_input(throttle, steer, handbrake)
		var extra: String = ""
		if vehicle.nitro_force > 0.0:
			vehicle.send_nitro(Keys.is_action_pressed("sprint") and not Settings.input_blocked())
			extra = "   •   %s nitro %d%%" % [Settings.event_text("sprint"), roundi(vehicle.net_nitro * 100.0)]
		if vehicle.has_method("send_fork_input"):  # wózek widłowy: strzałki = widły
			var fork: float = 0.0
			if not Settings.input_blocked():
				fork = Keys.get_axis("fork_down", "fork_up")
			vehicle.call("send_fork_input", fork)
			extra = "   •   " + str(vehicle.call("driver_hint"))
		interact_hint = "%d km/h   •   %s/%s gas/brake   •   %s handbrake%s   •   %s" % [
			roundi(vehicle.speed_kmh()), Settings.event_text("move_forward"), Settings.event_text("move_back"),
			Settings.event_text("jump"), extra, keys]
	else:
		interact_hint = keys
		if vehicle.crew != null:
			vehicle.crew.passenger_input(self)
			_show_window(vehicle.crew.leaning(seat))

	net_position = global_position
	net_ride = false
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
	talk.target = null
	if car_pick != null:
		car_pick.look()
		if car_pick.aimed != null or car_pick.active():
			return
	if grabber.dragged_ped != null:
		interact_hint = "You're dragging a pedestrian"
		return
	if grabber.is_dragging():
		interact_hint = "You're dragging: %s" % Net.get_player_name(grabber.dragged.get_multiplayer_authority())
		return
	if grabber.is_holding() or _down_timer > 0.0 or gear.in_hand():
		return
	if grabber.looked_player != null:
		interact_hint = "[%s]  Grab: %s" % [Settings.event_text("grab"),
				Net.get_player_name(grabber.looked_player.get_multiplayer_authority())]
		return
	if grabber.looked_ped != null:
		interact_hint = "[%s]  Grab the pedestrian" % Settings.event_text("grab")
		return
	if cuffed:
		interact_hint = "You're in handcuffs. Call a buddy over to hold [%s] next to you." % Settings.event_text("interact")
		return
	var tied: Player = _cuffed_mate()
	if tied != null:
		interact_hint = "[%s]  Free: %s (hold)" % [Settings.event_text("interact"), Net.get_player_name(tied.get_multiplayer_authority())]
		return
	if interactor == null or interactor.looked_at == null:
		var mate: Player = pocketing.mate()
		if mate != null:
			interact_hint = "[%s]  Pass over what's in your pocket: %s" % [Settings.event_text("interact"), Net.get_player_name(mate.get_multiplayer_authority())]
			return
	if (interactor == null or interactor.looked_at == null) and talk.find_target() != null:
		interact_hint = talk.hint()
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
		interact_hint = "[%s]  Flip the car back over" % Settings.event_text("shove")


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
	var near: float = vehicle.cam_scale
	var pivot: Vector3 = vt.origin + Vector3.UP * 2.4 * near  # nad dachem kabiny
	var target: Vector3 = vt.origin - forward * chase_distance * near + Vector3.UP * (chase_height * near - _pitch * 4.0)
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
	# Szybciej = szersze pole widzenia, w poślizgu kamera zagląda tam, dokąd auto naprawdę jedzie, a dzwon nią trzęsie.
	var fast: float = clampf(absf(vehicle.net_speed) / 26.0, 0.0, 1.0)
	var fov: float = 75.0 + 11.0 * fast * fast + (7.0 if vehicle.net_boost else 0.0)
	_chase_cam.fov = lerpf(_chase_cam.fov, fov, blend * 0.6)
	var slide: float = clampf(vehicle.fx.slide, -9.0, 9.0) if vehicle.fx != null and absf(_seat_yaw) < 0.3 else 0.0
	_chase_slide = lerpf(_chase_slide, slide, blend * 0.5)
	_chase_cam.look_at(vt.origin + Vector3.UP * 2.0 * near + forward * 2.0 + vt.basis.x * _chase_slide * 0.16)
	if vehicle.fx != null and vehicle.fx.shake > 0.001:
		var power: float = vehicle.fx.shake * vehicle.fx.shake
		var t: float = Time.get_ticks_msec() * 0.001
		_chase_cam.global_position += (_chase_cam.global_basis.x * sin(t * 71.0) + _chase_cam.global_basis.y * sin(t * 93.0 + 1.3)) * 0.22 * power
		_chase_cam.rotate_object_local(Vector3.BACK, sin(t * 59.0 + 0.7) * 0.05 * power)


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
	_drop_everything()
	_respawn()


## Prosto na wolne miejsce `at` (np. z komisariatu do Siedziby), cokolwiek gracz teraz robi - także leżąc.
func send_to(at: Vector3) -> void:
	if not is_local:
		return
	_drop_everything()
	_respawn(at)


func _drop_everything() -> void:
	if vehicle != null:
		vehicle.request_exit()
		_ejected = 180
		if vehicle != null:
			_leave_seat()
	if minigame != null:
		minigame.leave()  # inaczej gra od razu cofa na swoje miejsce
	gear.shed_couch()
	grabber.release()
	_down_timer = 0.0


## Punkt startowy, a gdy ktoś na nim zaparkował albo postawił kanapę: następny wolny albo miejsce tuż obok (inaczej gracz utknie w środku).
func _free_spot(first: Vector3, points: Node) -> Vector3:
	var tries: Array[Vector3] = [first]
	for n: Node in points.get_children() if points != null else []:
		tries.append((n as Node3D).global_position)
	for r: float in [1.2, 2.2, 3.4]:
		for i in 8:
			tries.append(first + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 8.0))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = collision.shape
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	for at: Vector3 in tries:
		q.transform = Transform3D(Basis(), at + Vector3.UP * 0.12) * collision.transform
		if not space.intersect_shape(q, 1).is_empty():
			continue
		# Obok punktu, ale nie za ścianą i nie nad dziurą.
		var up := Vector3.UP * 1.0
		var wall := PhysicsRayQueryParameters3D.create(first + Vector3.UP * 2.2, at + Vector3.UP * 2.2, 1)
		var floor_ray := PhysicsRayQueryParameters3D.create(at + up, at - up, 1)
		if at == first or (space.intersect_ray(wall).is_empty() and not space.intersect_ray(floor_ray).is_empty()):
			return at
	return first


func _respawn(at: Vector3 = Vector3.INF) -> void:
	velocity = Vector3.ZERO
	_down_timer = 0.0
	if _ragdoll() != null:
		_ragdoll().clear()
	_rag_cam_w = 0.0
	camera.transform = _cam_local
	var level: Node = get_tree().current_scene
	var points: Node = level.get_node_or_null("SpawnPoints") if level != null else null
	var target := Vector3(0, 2, 0)
	if points != null and points.get_child_count() > 0:
		var index: int = maxi(0, Net.ready_peers.find(get_multiplayer_authority()))
		target = (points.get_child(index % points.get_child_count()) as Node3D).global_position
	if at != Vector3.INF:
		target = at
	global_position = _free_spot(target, points) + Vector3.UP * 0.1
	_last_step_pos = global_position
	net_position = global_position
	net_ride = false
