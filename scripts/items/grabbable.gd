@tool
class_name Grabbable
extends RigidBody3D
## Mebel / przedmiot, który można złapać.
##
## SIEĆ: fizykę liczy wyłącznie host. Na klientach ciało jest "zamrożone"
## (kinematyczne), a jego pozycję ustawia interpolacja do wartości
## `net_position` / `net_rotation` replikowanych przez MultiplayerSynchronizer.
##
## CHWYT: gracz (Grabber) woła request_* - na hoście wykonują się od razu,
## na kliencie idą RPC do hosta. Host co klatkę fizyki liczy siłę sprężyny
## dla każdego trzymającego (parametry bierze ze swojej kopii postaci tego gracza).
##
## SZKODY (tylko host): w _integrate_forces mierzymy zmianę prędkości przy
## kontakcie (impuls / masa). Powyżej progu odejmujemy wartość i zapisujemy
## winowajcę (kto trzymał) w Ledgerze.
##
## EDYTOR: skrypt działa też w edytorze (@tool) tylko po to, żeby pokazać podgląd modelu
## (przedmiot ułożony ręcznie w scenie widać od razu). Podgląd nie zapisuje się w scenie.

@export var item_name: String = "Box"
## Model 3D (.glb). Puste = zwykły kolorowy prostopadłościan z `size` i `color`.
## Z modelem kolizja (box) i `size` liczą się same z jego wymiarów.
@export var model: PackedScene:
	set(v):
		model = v
		_refresh_preview()
## Skala modelu. Modele Kenney Furniture Kit są w skali ~1:2, więc 2.0.
@export var model_scale: float = 2.0:
	set(v):
		model_scale = v
		_refresh_preview()
@export var size: Vector3 = Vector3(0.5, 0.5, 0.5)
@export var color: Color = Color(0.72, 0.55, 0.35)
## Napis na ściankach (np. "GLASS"). Puste = brak.
@export var label_text: String = ""
## Pozycja węzła to środek PODSTAWY (a nie środek bryły) - w _ready przesuwamy się
## w górę o pół wysokości modelu. Wygodne przy stawianiu rzeczy na blatach i półkach.
@export var spawn_from_bottom: bool = false:
	set(v):
		spawn_from_bottom = v
		_refresh_preview()
## Przyczepiony (np. półka na ścianie, kula pod sufitem): nie spada, dopóki ktoś go nie złapie.
@export var start_frozen: bool = false
## Do przewiezienia w zleceniu: lekko pulsuje na żółto, dopóki ktoś go nie złapie (LPM).
@export var required: bool = false
## Łup (lepkie ręce): rodzaj z LootCatalog ("" = zwykła rzecz). Drobne można schować do
## kieszeni (Pocketing), resztę wywieźć do Siedziby (LootTracker).
var loot: String = ""

@export_group("Damage")
## Wartość w zł - spada przy uderzeniach.
@export var value: float = 100.0
## Wytrzymałość: 100 = zwykły mebel, do FRAGILE = kruche (szkło, porcelana), od STURDY = nie do zdarcia.
## Im niższa, tym lżejsze stuknięcie już szkodzi i tym większą CZĘŚĆ wartości zabiera.
@export var durability: float = 100.0
## Szkło, lustro, porcelana, lód: brzęczy przy stłuczeniu.
@export var glass: bool = false
## Zmiana prędkości [m/s] przy kontakcie, poniżej której nic się nie dzieje (przy durability = 100).
@export var hit_speed_threshold: float = 2.5
## Jaką część początkowej wartości zabiera każdy m/s ponad próg (przy durability = 100).
@export var damage_part: float = 0.022

## Nie szkodzi jej woda (basen).
@export var waterproof: bool = false
## Na kółkach (sejf): po równym jedzie nawet za jednym, dźwignąć go można dopiero w kilka osób,
## a na schodach i rampie zjeżdża sam.
@export var on_wheels: bool = false
## Jedzie na złom: szkody widać, ale nikt ich nie liczy i nic nie rozpada się po drodze.
@export var scrap: bool = false
## Okrągłe: kolizja to walec wzdłuż najdłuższego boku (sztanga, hantel) albo kula (piłka) - toczy się.
@export var roller: bool = false

@export_group("Knocking players over")
## Przedmiot uderzający gracza musi lecieć szybciej niż to [m/s]...
@export var knock_speed: float = 3.0
## ...i mieć pęd (masa * prędkość) większy niż to.
@export var knock_momentum: float = 30.0

## W pace vana (zabezpieczony ładunek): próg uderzenia x2, szkody x0,35.
const WHEEL_FRICTION := 0.07
const CARGO_THRESHOLD_MULT: float = 2.0
const CARGO_DAMAGE_MULT: float = 0.35
const FRAGILE: float = 30.0
const STURDY: float = 180.0
## Próg uderzenia rośnie z wytrzymałością: x (durability / 100) ^ to (szkło: ok. 1,6 m/s, sejf: ok. 3,5 m/s).
const THRESHOLD_POW: float = 0.18
const SOAK_MAX: float = 0.6
## Warstwa "barier tylko dla przedmiotów" (np. za tylną klapą vana) - gracze jej nie czują.
const ITEM_BARRIER_LAYER: int = 64
## Warstwa 16: przedmiot niesiony przez przechodnia - nic z nim nie koliduje (nie taranuje innych
## rzeczy, ścian ani płotów), ale promień chwytania gracza go widzi (można zabrać z rąk).
const CARRIED_LAYER: int = 1 << 15
## Po odłożeniu przez przechodnia: tyle sekund bez szkód od zderzeń (osiadanie na ziemi).
const SETTLE_GRACE: float = 1.2

## Ile sekund bez aktualizacji od klienta, zanim host uzna chwyt za zerwany.
const HOLD_TIMEOUT: float = 0.6
const NET_SMOOTHING: float = 18.0
const THERE: float = 0.001            ## klient: tak blisko miejsca z hosta rzecz już stoi [m]
const THERE_TURN: float = 0.999999    ## i tak równo (iloczyn kwaternionów, ok. 0,15 stopnia)
## Host wysyła rzecz 30 razy na sekundę tylko wtedy, gdy coś się z nią dzieje. Leżące szły tak samo często: dom ze 127 rzeczami
## zajmował 209 KB/s, a Steam przepuszcza 256 KB/s na gracza. Po przekroczeniu nadmiar stoi w kolejce i wszystko, razem
## z klawiszem E, dochodzi z opóźnieniem kilku sekund.
const SEND_LIVE: float = 1.0 / 30.0
const SEND_REST: float = 1.0
const FRESH: float = 0.5              ## tak długo po ostatniej zmianie jeszcze idzie często - pakiety czasem giną [s]
const FRESH_PEER: float = 3.0         ## a tak długo, gdy ktoś dopiero wczytał poziom
const PULSE_EVERY: int = 4            ## co tyle kroków fizyki zmienia się blask rzeczy do przewiezienia
const MAX_PUSH_IMPULSE: float = 15.0
const NUDGE_SPEED: float = 3.0           ## szybciej rzecz nie ucieka spod nóg [m/s]
const UNDERFOOT_SPEED: float = 0.8
const HIT_COOLDOWN: float = 0.25
## Przez ile sekund po puszczeniu przedmiotu szkody nadal liczą się trzymającemu.
const BLAME_WINDOW: float = 3.0

## Replikowane z hosta do klientów:
var net_position: Vector3
var _heard: bool = false       ## klient: host już powiedział, gdzie rzecz stoi
## Auto, w którego pace jedzie rzecz (skrót ścieżki, 0 = żadne): wtedy net_position / net_rotation są względem auta.
## Dzięki temu u klienta jedzie razem z nim, nawet gdy pakiet się zgubi albo spóźni.
var net_ride: int = 0
var net_rotation: Quaternion = Quaternion.IDENTITY
var holder_count: int = 0
## Ilu trzymających bierze zamach do rzutu (drugi widzi, że czas się przyłączyć).
var winding: int = 0
## Dziwactwa ze stanem (ItemQuirk): klatka = (1, pozycja uciekiniera) albo zera, akwarium = (ubytek wody 0..1, 0, 0, 0).
## Pisze tylko host; replikowane, gdy syncs_odd (ustawiane przed dodaniem do drzewa).
var odd_state: Vector4 = Vector4.ZERO
var syncs_odd: bool = false

## Tylko host: peer_id -> {point: Vector3, target: Vector3, stamp: float}
var holders: Dictionary = {}
## peer_id ostatniego trzymającego (do rozliczenia szkód per gracz).
var last_holder_id: int = 0

var net_sync: MultiplayerSynchronizer
## Sprzęt przyczepiony do rzeczy (folia, taśma, wózek...) - null, dopóki nikt nic nie przyczepił.
var gear: GearState = null

## Niesie go pieszy (złodziej, klient, konkurencja), para tragarzy (RivalLoad) albo stoi na miejscu w busie
## konkurencji (RivalVan.Slot): pozycję co klatkę daje carry_transform() - u każdego gracza z jego własnej
## kopii niosącego. Na hoście ciało jest wtedy zamrożone (kinematyczne).
var carrier: Node3D = null
var _carried: bool = false            ## ktoś ją niesie (także gdy niosący właśnie zniknął)
var _carry_from: Transform3D
## Niesie go duch (Haunting): zamrożony i bez zderzeń, ale gracz może go złapać i odebrać.
var haunted: bool = false
var _carry_k: float = 1.0

var _base_angular_damp: float
const CALM_TIME: float = 2.0     ## tyle rzecz stoi w miejscu, zanim zaśnie [s]
const CALM_MOVE: float = 0.03
const PLATE: float = 0.2             ## najcieńszy wymiar względem średniego - poniżej to płyta
const PLATE_INERTIA: float = 2.5         ## przy 1.8 już nie drży, ale bywa wbita
const STEP_MAX: float = 1.0          ## dalej w jednej klatce rzecz sama nie zaleci - to teleport
const CALM_TURN: float = 0.15
const FALL_Y: float = -15.0          ## niżej nic nie ma: rzecz wpadła pod ziemię
const STUCK_TIME: float = 8.0    ## drży tyle w jednym miejscu = jest zaklinowana i sama się nie uspokoi [s]
const STUCK_MOVE: float = 0.12
var _stuck_t: float = 0.0
var _stuck_at := Vector3.INF
var _calm_t: float = 0.0
var _calm_at := Vector3.INF          ## na początku nieznane: świeżo postawiona rzecz nie leci od środka mapy
const THIN: float = 0.2              ## cieńsza rzecz daje się przecisnąć przez mur [m]
var _side_at := Vector3.INF          ## ostatnie miejsce trzymanej rzeczy po naszej stronie muru
var _safe_at: Transform3D            ## gdzie ostatnio leżała spokojnie, była w rękach albo na pace
var _calm_turn := Quaternion.IDENTITY
var _max_value: float
var _shown_value: float = -1.0
var _material: StandardMaterial3D
## Przy modelu: półprzezroczysta czerń nakładana na model, ciemnieje ze szkodami.
var _overlay: StandardMaterial3D
var _prev_velocity: Vector3 = Vector3.ZERO
var _last_hit_time: float = -10.0
var _hit_peak: float = 0.0
var _soft_tick: int = -100
var _hit_soft: float = 1.0           ## folia: taka część szkody przechodzi
const IMPACT_NOISE: float = 0.35     ## mniejsza zmiana prędkości w jednej klatce to tarcie i osiadanie
var _known_dv: Vector3 = Vector3.ZERO
var _impact: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]   ## ostatnie trzy klatki
const HUSH: float = 1.5              ## świeżo postawiona rzecz osiada po cichu [s]
const THUD_WAIT: int = 2             ## uderzenie trwa kilka klatek: tyle czekamy na najmocniejszą
const THUD_GAP: int = 10             ## najkrótsza przerwa między dźwiękami uderzeń [klatki fizyki]
var _hush_until: float = 0.0
var _thud_peak: float = 0.0
var _thud_at: int = 0
var _thud_next: int = 0
var _state_tick: int = -10
var _solid_tick: int = -10
var _no_hit_until: float = -10.0  ## do tej chwili zderzenia nie niszczą (po odłożeniu przez przechodnia)
var _carry_layers: Vector2i = Vector2i(-1, -1)  ## warstwa/maska sprzed niesienia
var _last_release_time: float = -10.0
## Drobiazg w szufladzie (Storage): jedzie z nią, a bierze się go dopiero z otwartej.
var stowed: Storage = null
var _put_away: bool = false           ## leży w szufladzie (także gdy mebel właśnie zniknął)
## Czyjaś kieszeń (peer), w której siedzi łup; 0 = nie w kieszeni. Ustawia LootTracker u wszystkich.
var pocket_of: int = 0
## Tej rzeczy szuka paser.
var wanted: bool = false
var stow_part: int = 0
## Host: stoi na wadze w kasynie i właśnie o niego grają - nikt go nie ruszy (CasinoScale).
var pledged: bool = false
var _stow_yaw: float = 0.0
var _stow_shift := Vector3.ZERO
var _destroyed: bool = false
var _in_cargo: bool = false
var _roof: Node = null   ## dom, pod którego dachem stoi rzecz (JobHouse._roof_items)
## Auto, w którego pace jedzie przedmiot (jego ulepszenia zmniejszają szkody).
var _cargo_van: Van = null
var _fresh: float = FRESH_PEER       ## host: jeszcze tyle wysyłamy często
var _rest_at := Transform3D()        ## host: gdzie leży rzecz, o której goście już wiedzą
var _told: Array = []                ## host: reszta stanu, o której goście już wiedzą
var _goal_at := Vector3.INF          ## klient: miejsce z hosta, do którego rzecz już doszła, i gdzie wtedy stała
var _goal_turn := Quaternion.IDENTITY
var _stood := Vector3.INF
var _rode: int = 0                  ## klient: net_ride z poprzedniej klatki i miejsce rzeczy w tym aucie
var _ride_at: Transform3D
## Ktoś już go złapał (u każdego gracza z replikowanego holder_count) - koniec podświetlenia.
var touched: bool = false
var _highlight_done: bool = false
var _host: bool = false                  ## u kogo leży prawda o rzeczach (nie zmienia się w trakcie poziomu)
var _cargo_check: float = 0.0
var _had_value: bool = true
## Tylko host - rzut do nagród (AwardTracker "throw_dist"): kto rzucił (0 = nie leci), skąd,
## najwyższy punkt lotu, czas lotu.
var _throw_by: int = 0
var _throw_from: Vector3
var _throw_peak: float = 0.0
var _throw_t: float = 0.0

## Rzut liczy się od takiej prędkości przy puszczeniu [m/s] (wolniej = odłożenie).
const THROW_MIN_SPEED: float = 4.5
## Przeniesienie liczy się do "kg przeniesionych", gdy przedmiot przejechał w rękach tyle [m].
const CARRY_MIN_DISTANCE: float = 2.0
## Od tej masy [kg] noszenie w pojedynkę liczy się do "Sam Se Poniosę".
const SOLO_HEAVY_MASS: float = 20.0


func _ready() -> void:
	if Engine.is_editor_hint():
		_refresh_preview()
		return
	add_to_group("grabbables")
	add_to_group(THINGS)
	collision_layer = 4  # items
	collision_mask = 7 | ITEM_BARRIER_LAYER | Pedestrian.CLIENT_LAYER | Door.OPEN_LAYER   # world + players + items + bariery + klient zlecenia + otwarte drzwi
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 16
	_hush_until = Time.get_ticks_msec() / 1000.0 + HUSH
	_base_angular_damp = angular_damp
	_max_value = maxf(value, 1.0)
	_had_value = value > 0.0
	if on_wheels:
		var slick := PhysicsMaterial.new()
		slick.friction = WHEEL_FRICTION
		physics_material_override = slick
	if get_child_count() == 0:
		if model != null:
			_build_from_model()
		else:
			_build_placeholder()
	if spawn_from_bottom:
		position.y += size.y * 0.5
	_steady_plate()

	net_position = global_position
	net_rotation = global_basis.get_rotation_quaternion()
	_setup_sync()
	_host = multiplayer.is_server()

	if multiplayer.is_server():
		Net.peer_left.connect(server_end_hold)
		sleeping_state_changed.connect(func() -> void: if sleeping and global_position.y > FALL_Y: _safe_at = global_transform)
		if start_frozen:
			freeze = true  # wisi/stoi przyczepiony, aż ktoś go złapie
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_mask = 0           # rzecz tylko jedzie za hostem i sama niczego nie szuka; gracze, auta i ragdolle dalej na nią wpadają (ich maska)
		contact_monitor = false      # uderzenia i szkody liczy host
		max_contacts_reported = 0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if pocket_of != 0:
		var thief: Player = Net.get_player(pocket_of)
		if thief != null:
			global_position = thief.global_position + Vector3.UP
		net_position = global_position
		return
	# Flagi zamiast `!= null`: usunięty obiekt porównuje się już jak null, a rzecz zostałaby niewidzialna albo zawieszona w powietrzu.
	if _put_away:
		if is_instance_valid(stowed) and (multiplayer.is_server() or not touched):
			_follow_drawer()
			return
		_leave_drawer()
	if _carried:
		if is_instance_valid(carrier):
			_follow_carrier(delta)
			return
		_carried = false
		carrier = null
		_end_carry()
	# Gość: leży tam, gdzie mówi host, i nic się nie zmieniło. Takich rzeczy jest ponad setka, a przy spadku klatek fizyka liczy
	# kilka kroków na klatkę, więc każdy zbędny ruch mnoży się właśnie wtedy, gdy brakuje czasu.
	if not _host and sleeping and holder_count == 0 and net_ride == 0 and _rode == 0 and _heard and net_position == _goal_at and net_rotation == _goal_turn \
			and global_position == _stood and value == _shown_value and (_highlight_done or not required) and (_layers == 1) == (_roof == null):
		return
	# Leży i śpi, nikt jej nie trzyma, nic się nie zmieniło i goście już to wiedzą (_pace): takich rzeczy jest w domu ponad setka.
	if sleeping and _cargo_check > delta and (not _in_cargo or is_instance_valid(_cargo_van) and _cargo_van.sleeping) and holder_count == 0 and _throw_by == 0 and _set_down_left <= 0.0 \
			and value == _shown_value and (_highlight_done or not required) and _host and _fresh <= 0.0 and touched == _told[3] and not syncs_odd and global_transform == _rest_at:
		_cargo_check -= delta
		return
	if multiplayer.is_server():
		if _in_cargo and is_instance_valid(_cargo_van):
			_stay_in_box()
		else:
			_boxed = false
		_cargo_check -= delta
		if _cargo_check <= 0.0:
			_cargo_check = 0.25
			var was: Van = _cargo_van if is_instance_valid(_cargo_van) else null
			_in_cargo = false
			_cargo_van = null
			for node in get_tree().get_nodes_in_group("vehicles"):
				if (node as Van).is_in_cargo(global_position):
					_in_cargo = true
					_cargo_van = node as Van
			if was != _cargo_van:
				if was != null:
					was.load_.erase(self)
				if _cargo_van != null:
					_cargo_van.load_[self] = Vector3.INF
			# CCD liczy ruch względem świata, a ściany paki jadą razem z rzeczą: brałoby je za przeszkodę,
			# hamowało rzecz i rzucało nią o tył. Ściany są grube, więc w pace nie jest potrzebne.
			continuous_cd = not _in_cargo
		# Leży, śpi i goście już to wiedzą: nie ma czego liczyć ani wysyłać.
		if _fresh <= 0.0 and sleeping and holder_count == 0 and not _in_cargo and _throw_by == 0 and _set_down_left <= 0.0 \
				and value == _shown_value and touched == _told[3] and not syncs_odd and global_transform == _rest_at:
			_shine()
			return
		_server_apply_holds()
		if _set_down_left > 0.0:
			_set_down(delta)
		if _throw_by != 0:
			_track_throw(delta)
		if not sleeping:
			_watch_people()
			_settle(delta)
		var at: Transform3D = global_transform
		net_ride = 0
		if is_instance_valid(_cargo_van):
			net_ride = _ride_key(_cargo_van)
			at = _cargo_van.global_transform.affine_inverse() * at
		var turn: Quaternion = at.basis.get_rotation_quaternion()
		if net_position.distance_squared_to(at.origin) > THERE * THERE or absf(net_rotation.dot(turn)) < THERE_TURN:
			_fresh = maxf(_fresh, FRESH)
		if _fresh > 0.0:             # drobne pełzanie w granicach THERE zbiera się, aż je przekroczy
			net_position = at.origin
			net_rotation = turn
		_pace(delta)
	else:
		_client_follow(1.0 - exp(-NET_SMOOTHING * delta))

	if value != _shown_value:
		if glass and _shown_value - value > _max_value * 0.04 and value > 0.0:
			DestroyEffect.clink(self, 1.0 - value / _max_value)
		_shown_value = value
		_update_visual()
	_shine()


## Host: jak często wysyłać tę rzecz.
func _pace(delta: float) -> void:
	var now: Array = [net_ride, holder_count, winding, touched, value, odd_state]
	if now != _told:
		_told = now
		_fresh = maxf(_fresh, FRESH)
	elif _fresh > 0.0:
		_fresh -= delta
	_rest_at = global_transform
	var gap: float = SEND_LIVE if _fresh > 0.0 else SEND_REST
	if net_sync.replication_interval != gap:
		net_sync.replication_interval = gap


## Rzecz do przewiezienia świeci, dopóki nikt jej nie ruszył.
func _shine() -> void:
	if holder_count > 0 or net_ride != 0 or _layers != 1:
		_dress_layers()
	if required and not _highlight_done:
		if touched or holder_count > 0:
			touched = true
			_highlight_done = true
			_shown_value = -1.0  # wraca zwykły wygląd (ciemnienie od szkód)
			if _overlay != null:
				_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		elif (Engine.get_physics_frames() + get_instance_id()) % PULSE_EVERY == 0:
			_pulse_highlight()


## Leży i już się nigdzie nie wybiera: usypiamy ją sami. Lampa, hoker czy krzesło po przewróceniu opierały się na wąskim
## obwodzie i silnik nigdy nie uznawał ich za spokojne - drżały i pełzły w kółko do końca zlecenia.
func _settle(delta: float) -> void:
	if global_position.y < FALL_Y or not global_position.is_finite():
		_back_from_below()
		return
	if holder_count > 0 or _in_cargo or _safe_at == Transform3D.IDENTITY:
		_safe_at = global_transform
	_calm_t += delta
	var q: Quaternion = global_basis.get_rotation_quaternion()
	if holder_count == 0 and not _in_cargo and not freeze:
		_stay_this_side()
	elif holder_count > 0 and not _in_cargo and minf(size.x, minf(size.y, size.z)) < THIN:
		_hold_this_side()
	if holder_count > 0 or _in_cargo or freeze or global_position.distance_squared_to(_calm_at) > CALM_MOVE * CALM_MOVE or q.angle_to(_calm_turn) > CALM_TURN:
		_calm_t = 0.0
		_calm_at = global_position
		_calm_turn = q
	elif _calm_t > CALM_TIME and not _doze():
		_calm_t = CALM_TIME - DOZE_AGAIN
	_stuck_t += delta
	if holder_count > 0 or freeze or global_position.distance_squared_to(_stuck_at) > STUCK_MOVE * STUCK_MOVE:
		_stuck_t = 0.0
		_stuck_at = global_position
	elif _stuck_t > STUCK_TIME and not _in_cargo and not _doze():     # na pace usypia bus (Van._parked)
		_stuck_t = STUCK_TIME - DOZE_AGAIN


## Drży wciśnięta między inne rzeczy (albo właśnie próbuje przez to zasnąć).
func is_stuck() -> bool:
	return _stuck_t > STUCK_TIME - 2.0 * DOZE_AGAIN


## Znika ze świata: bus ma ją wykreślić ze spisu ładunku, bo z usuniętą rzeczą na liście już by nie zasnął.
func _exit_tree() -> void:
	if is_instance_valid(_cargo_van):
		_cargo_van.load_.erase(self)
	_cargo_van = null
	_in_cargo = false


## Dla raportu F2: dlaczego ta rzecz nie śpi.
func why_awake() -> String:
	var near: PackedStringArray = []
	for body: Node3D in get_colliding_bodies():
		if body is RigidBody3D and not (body as RigidBody3D).sleeping:
			near.append(String(body.name))
	return "still for %.1f s, in one place %.1f s, speed %.3f, turn %.2f%s%s, awake next to it: %s" % [_calm_t, _stuck_t, linear_velocity.length(),
			angular_velocity.length(), ", held" if holder_count > 0 else "", ", in the van" if _in_cargo else "", ", ".join(near) if not near.is_empty() else "-"]


## Usypia od razu całą grupę rzeczy, które stoją przy sobie. Pojedynczą uśpioną rzecz silnik zaraz budzi, gdy sąsiad (nawet
## taki, którego tylko prawie dotyka) jeszcze drga: puchar chwiejący się na szafce trzymał tak na nogach pół sypialni.
const THINGS: String = "all_things"   ## także te spoza zlecenia (sprzęt, piłka): trzy na kupce nie zasypiały nigdy i budziły lampy
const DOZE_CALM: float = 0.4    ## tyle musi stać w miejscu każda z nich [s]
const DOZE_AGAIN: float = 0.25  ## po takim czasie następna próba [s]
const DOZE_NEAR: float = 0.25   ## z takim zapasem silnik łączy rzeczy w pary [m]
func _doze() -> bool:
	return doze_with(self)


## Od rzeczy albo auta `first`: ono i wszystko, co nie śpi tuż przy nim, przy tym następnym itd. zasypia w tej samej chwili.
## Auto też: bus zasypiał sam, budził go sprzęt leżący przy zderzaku, a sprzęt budził bus - w kółko, do końca gry.
static func doze_with(first: RigidBody3D) -> bool:
	var rest: Array[RigidBody3D] = []     # reszta tych, które nie śpią
	var boxes: Dictionary = {first: _box_of(first)}
	for node: Node in first.get_tree().get_nodes_in_group(THINGS) + first.get_tree().get_nodes_in_group("vehicles"):
		var it := node as RigidBody3D
		if it != null and it != first and not it.sleeping and not it.freeze and it.is_inside_tree() and (it is Grabbable or it is Van):
			rest.append(it)
			boxes[it] = _box_of(it)
	var pile: Array[RigidBody3D] = [first]
	var i: int = 0
	while i < pile.size():
		if pile[i] is Grabbable:
			for body: Node3D in pile[i].get_colliding_bodies():
				if body is RigidBody3D and not body is Grabbable and not body is Van and not (body as RigidBody3D).sleeping and not (body as RigidBody3D).freeze:
					return false     # leży na niej ktoś przewrócony albo oparło się auto z ulicy
		for k in range(rest.size() - 1, -1, -1):
			var it: RigidBody3D = rest[k]
			if not (boxes[it] as AABB).intersects(boxes[pile[i]]):
				continue
			var thing := it as Grabbable
			if thing != null and thing._in_cargo:
				continue             # ładunek usypia ze swoim autem, a jego skrzynia i tak tu sięga
			if (it as Van).can_rest() if thing == null else thing.holder_count == 0 and (thing._calm_t >= DOZE_CALM or thing.is_stuck()):
				pile.append(it)
				rest.remove_at(k)
			else:
				return false
		i += 1
	for it: RigidBody3D in pile:
		if it is Van:
			(it as Van).rest_now()
			continue
		var thing := it as Grabbable
		thing._calm_t = 0.0
		thing._stuck_t = 0.0
		thing._safe_at = thing.global_transform     # uśpienie z kodu nie wysyła sygnału
		thing.linear_velocity = Vector3.ZERO
		thing.angular_velocity = Vector3.ZERO
		thing.sleeping = true
	return true


static func _box_of(it: RigidBody3D) -> AABB:
	return (it as Van).reach() if it is Van else (it as Grabbable)._around()


func _around() -> AABB:
	return (global_transform * AABB(-size * 0.5, size)).grow(DOZE_NEAR)


## Wciśnięta pod ziemię (np. przygnieciona autem) spadałaby bez końca i zlecenia nie dałoby się skończyć.
func _back_from_below() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO        # nagłe zatrzymanie i spadek z wysokości rąk to nie uderzenie
	_no_hit_until = Time.get_ticks_msec() / 1000.0 + 2.0
	global_transform = _safe_at.translated(Vector3.UP * 0.05)
	_calm_at = global_position
	_calm_t = 0.0


## Mur, podłoga albo zamknięte drzwi (warstwę świata mają tylko nieruchome). Winda i inne ruchome bryły - nie.
static func _is_wall(body: Object) -> bool:
	return body is StaticBody3D and (not body is AnimatableBody3D or (body as Node).get_parent() is Door)


## Cienka rzecz w rękach, wciśnięta między gracza a mur, przesuwała się po trochu na drugą stronę. Pamiętamy ostatnie
## miejsce po naszej stronie i tam wraca.
func _hold_this_side() -> void:
	var way: float = global_position.distance_to(_side_at)
	if way < 0.01:
		return
	if way < STEP_MAX:
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_side_at, global_position, 1))
		if not hit.is_empty() and _is_wall(hit["collider"]):
			global_position = _side_at
			var into: float = linear_velocity.dot(hit["normal"])
			if into < 0.0:
				linear_velocity -= (hit["normal"] as Vector3) * into
			return
	_side_at = global_position


## Cienka płyta (obraz, tablica) leżąca na podłodze wpadała w rezonans: co klatkę przechylała się na inny róg i siedziała
## 4 cm w podłodze. Trochę większy opór przed obracaniem to uspokaja.
func _steady_plate() -> void:
	var d: Array = [size.x, size.y, size.z]
	d.sort()
	if d[0] < d[1] * PLATE:
		inertia = Vector3(size.y * size.y + size.z * size.z, size.x * size.x + size.z * size.z, size.x * size.x + size.y * size.y) * mass / 12.0 * PLATE_INERTIA


## Rzucone zdjęcie, laptop czy taca, trafiając w mur prawie na płasko, potrafiły się obrócić i wyjść po drugiej stronie
## (continuous_cd pilnuje tylko lotu na wprost). Środek rzeczy, który w tej klatce przeszedł przez ścianę lub podłogę, wraca.
func _stay_this_side() -> void:
	var moved: float = global_position.distance_to(_calm_at)
	if moved < 0.002 or moved > STEP_MAX:       # stoi albo przestawiona przez grę
		return
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_calm_at, global_position, 1))
	if hit.is_empty() or not _is_wall(hit["collider"]):
		return
	var n: Vector3 = hit["normal"]
	var b: Basis = global_basis.orthonormalized()
	var half: float = 0.5 * (absf(b.x.dot(n)) * size.x + absf(b.y.dot(n)) * size.y + absf(b.z.dot(n)) * size.z)
	global_position = (hit["position"] as Vector3) + n * minf(half, 0.3)
	var into: float = linear_velocity.dot(n)
	if into < 0.0:
		linear_velocity -= n * into * 1.2
	angular_velocity *= 0.5


const BOX_STEP: float = 4.0            ## dociśnięta w środku potrafi wystrzelić o ponad metr w jednej klatce
var _boxed: bool = false               ## środek rzeczy był przed chwilą w zamkniętej pace


## Na wybojach wąska rzecz (stojąca lampa) potrafiła przeskoczyć przez ścianę paki i zostać na drodze. Środek rzeczy, który przy
## zamkniętej klapie znalazł się za ścianą, wraca do środka i jedzie dalej z autem.
func _stay_in_box() -> void:
	if not _cargo_van.is_company_van() or _cargo_van.net_door_open or holder_count > 0 or freeze:
		_boxed = false
		return
	var p: Vector3 = _cargo_van.global_transform.affine_inverse() * global_position
	var back: Vector3 = _cargo_van.out_of_box(p)
	if back == Vector3.ZERO:
		_boxed = true
	elif _boxed and back.length() < BOX_STEP:
		var inside: Vector3 = p + back + back.normalized() * minf(0.15, minf(size.x, minf(size.y, size.z)))
		global_position = _cargo_van.global_transform * inside
		var dv: Vector3 = _cargo_van.linear_velocity - linear_velocity
		linear_velocity += dv
		angular_velocity *= 0.3
		shoved(dv)
	else:
		_boxed = false


## Bus o podanym kluczu (_ride_key) albo null.
func _van_of(ride: int) -> Van:
	if ride != 0:
		for node: Node in get_tree().get_nodes_in_group("vehicles"):
			if _ride_key(node) == ride:
				return node as Van
	return null


static func _ride_key(van: Node) -> int:
	return String(van.get_path()).hash()


## Klient: dogania pozycję z hosta - w świecie albo w układzie auta, w którym rzecz jedzie.
func _client_follow(t: float) -> void:
	if not _heard:
		return   # bez pierwszego pakietu net_position to jeszcze środek działki, a nie miejsce mebla
	if net_ride == 0 and _rode == 0 and net_position == _goal_at and net_rotation == _goal_turn and global_position == _stood:
		return   # od ostatniego razu nic się nie zmieniło
	var base := Transform3D.IDENTITY
	if net_ride != 0:
		if not is_instance_valid(_cargo_van) or _ride_key(_cargo_van) != net_ride:
			_cargo_van = null
			for node in get_tree().get_nodes_in_group("vehicles"):
				if _ride_key(node) == net_ride:
					_cargo_van = node as Van
		if _cargo_van == null:
			return
		base = _cargo_van.global_transform
	elif _cargo_van != null:
		_cargo_van = null
	if net_ride != _rode:  # wsiadła albo wysiadła: dalej od miejsca, w którym ją widać
		_rode = net_ride
		_ride_at = base.affine_inverse() * global_transform
	elif net_ride == 0:
		_ride_at = global_transform
	# Już na miejscu: nie ruszamy. Każde przestawienie budzi bryłę i liczy jej zderzenia, a u gościa robiły to naraz wszystkie
	# rzeczy na mapie, choć leżały - krok fizyki trwał przez to 8 razy dłużej niż u hosta.
	var goal: Transform3D = base * Transform3D(Basis(net_rotation), net_position)
	if global_position.distance_squared_to(goal.origin) < THERE * THERE \
			and absf(global_basis.get_rotation_quaternion().dot(goal.basis.get_rotation_quaternion())) > THERE_TURN:
		_goal_at = net_position
		_goal_turn = net_rotation
		_stood = global_position
		return
	_ride_at.origin = _ride_at.origin.lerp(net_position, t)
	_ride_at.basis = Basis(_ride_at.basis.get_rotation_quaternion().slerp(net_rotation, t))
	global_transform = base * _ride_at


## Chowa rzecz w części `part` mebla (u każdego gracza, zaraz po wstawieniu do sceny).
func stow(storage: Storage, part: int, yaw: float, shift := Vector3.ZERO) -> void:
	_stow_shift = shift
	stowed = storage
	_put_away = true
	stow_part = part
	_stow_yaw = yaw
	add_to_group("stowed")
	collision_layer = 0
	collision_mask = 0
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	_follow_drawer()


func _follow_drawer() -> void:
	var at: Transform3D = stowed.spot(stow_part)
	var lying: bool = stowed.parts[stow_part].drawer and size.y > 0.13      # miś w szufladzie leży na plecach
	at.origin += at.basis * _stow_shift
	at.origin += at.basis.y * ((size.z if lying else size.y) * 0.5 + 0.004)
	at.basis = at.basis * Basis(Vector3.UP, _stow_yaw)
	if lying:
		at.basis = at.basis * Basis(Vector3.RIGHT, -PI * 0.5)
	if not global_transform.is_equal_approx(at):      # zamknięta szafka: rzecz śpi
		global_transform = at
	net_position = at.origin
	net_rotation = at.basis.get_rotation_quaternion()
	net_ride = 0
	visible = stowed.parts[stow_part].k > 0.05


## Host: ktoś bierze rzecz z szuflady albo wypada ona z przechylonego mebla. Staje przed frontem, żeby nie utknęła w kolizji.
func server_unstow(toward: Vector3 = Vector3.INF) -> void:
	if stowed == null:
		return
	if is_instance_valid(stowed):
		var part: Storage.Part = stowed.parts[stow_part]
		var at: Transform3D = stowed.spot(stow_part, maxf(size.x, size.z) * 0.5 + (0.10 if part.drawer else 0.28))
		at.origin += Vector3.UP * (size.y * 0.5 + 0.05)
		at.basis = at.basis * Basis(Vector3.UP, _stow_yaw)
		global_transform = _beside_wall(at, (part.node.global_basis * part.out).normalized(), toward)
	touched = true
	_leave_drawer()
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_no_hit_until = Time.get_ticks_msec() / 1000.0 + 0.5


## Szafka w kącie: wyjęta rzecz nie może pojawić się w ścianie ani w sąsiedniej szafce, więc przesuwa się wzdłuż frontu
## na wolne miejsce, najpierw w stronę tego, kto ją bierze.
func _beside_wall(at: Transform3D, out: Vector3, toward: Vector3) -> Transform3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	q.shape = box
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var side: Vector3 = out.cross(Vector3.UP).normalized()
	if toward.is_finite() and side.dot(toward - at.origin) < 0.0:
		side = -side
	for along: float in [0.0, 0.06, -0.06, 0.12, -0.12, 0.2, -0.2, 0.3, 0.4, 0.5]:
		for away: float in [0.0, 0.12]:
			q.transform = at.translated(side * along + out * away)
			if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				return q.transform
	return at


## Do kieszeni gracza `peer` albo z niej (0): znika ze świata, ale nadal istnieje - może wypaść.
func set_pocket(peer: int) -> void:
	if peer == pocket_of:
		return
	pocket_of = peer
	if peer != 0:
		touched = true
		if stowed != null:
			_leave_drawer()
		visible = false
		collision_layer = 0
		collision_mask = 0
		if multiplayer.is_server():
			freeze_here()
	else:
		var visual := get_node_or_null("Model") as Node3D
		if visual != null:
			visual.visible = true
		_leave_drawer()
		_ride_at = global_transform
		if multiplayer.is_server():
			freeze = false
			sleeping = false
			_no_hit_until = Time.get_ticks_msec() / 1000.0 + 1.5      # wysypane z kieszeni nie tłuką się od razu


func _leave_drawer() -> void:
	stowed = null
	_put_away = false
	remove_from_group("stowed")
	visible = true
	collision_layer = 4
	collision_mask = 7 | ITEM_BARRIER_LAYER | Pedestrian.CLIENT_LAYER | Door.OPEN_LAYER if _host else 0      # u gościa: patrz _ready


## Ktoś podnosi przedmiot (null = puszcza): Node3D z begin_carry / end_carry / carry_transform. Na hoście:
## zamrożenie na czas niesienia, potem znowu zwykła fizyka z prędkością niosącego. U klientów tylko
## przestawienie, skąd brać pozycję.
func set_carrier(ped: Node3D) -> void:
	if carrier != null and is_instance_valid(carrier):
		carrier.end_carry()
	carrier = ped
	_carried = ped != null
	if ped != null:
		ped.begin_carry(size, mass)
		_carry_from = global_transform
		_carry_k = 0.0
		if _carry_layers.x < 0:
			_carry_layers = Vector2i(collision_layer, collision_mask)
		collision_layer = CARRIED_LAYER
		collision_mask = 0
		if multiplayer.is_server():
			freeze_here()
	else:
		_end_carry()


## Host: zamraża rzecz tam, gdzie jest, żeby ktoś mógł ją nieść. Samo freeze w trakcie kroku fizyki na jedną klatkę cofa ciało tam,
## gdzie ustawiono je ostatnio (mebel na stare miejsce w domu, sprzęt na środek mapy) - razem z graczem przebranym za kanapę.
func freeze_here() -> void:
	var here: Transform3D = global_transform
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	global_transform = here


## Host: mebel idzie w zastaw (true) albo wraca do ekipy.
func set_pledged(on: bool) -> void:
	if pledged == on or _destroyed:
		return
	pledged = on
	if on:
		for peer: int in holders.keys():
			server_end_hold(peer)
		freeze_here()
	else:
		_no_hit_until = Time.get_ticks_msec() / 1000.0 + SETTLE_GRACE
		freeze = false
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC


## Host: przegrany w kasynie. Szkoda idzie na konto tego, kto postawił; znika bez huku (zapadnię pokazuje CasinoScale).
func server_forfeit(peer: int) -> void:
	if _destroyed:
		return
	pledged = false
	Ledger.record(peer, item_name, roundi(value))
	value = 0.0
	_server_destroy(false)


## Duch bierze przedmiot (true) albo puszcza (false). Wołane u wszystkich; przesuwa go host.
func set_haunted(on: bool) -> void:
	if haunted == on:
		return
	haunted = on
	if not on:
		_end_carry()
		return
	if _carry_layers.x < 0:
		_carry_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = CARRIED_LAYER
	collision_mask = 0
	if multiplayer.is_server():
		freeze_here()


func is_in_cargo() -> bool:
	return _in_cargo


## Koniec niesienia: wracają kolizje, przedmiot ląduje w wolnym miejscu (nie w płocie, ścianie
## ani w innej rzeczy - stamtąd wystrzeliłby i się rozbił) i chwilę osiada bez szkód.
func _end_carry() -> void:
	if _destroyed:
		return
	if _carry_layers.x >= 0:
		collision_layer = _carry_layers.x
		collision_mask = _carry_layers.y
		_carry_layers = Vector2i(-1, -1)
	if not multiplayer.is_server():
		return
	if holder_count == 0:  # gracz zabrał z rąk - zostaje tam, gdzie go trzyma
		global_position = _free_spot(global_position)
	_no_hit_until = Time.get_ticks_msec() / 1000.0 + SETTLE_GRACE
	freeze = false
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC


## Najbliższe miejsce koło pos, gdzie pudełko przedmiotu nie nachodzi na nic stałego.
func _free_spot(pos: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = size * 0.92
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = collision_mask & ~(Pedestrian.CLIENT_LAYER | Pedestrian.LAYER | 2)  # bez ludzi - ci się odsuną
	q.exclude = [get_rid()]
	var rot: Basis = global_basis.orthonormalized()
	for r: float in [0.0, 0.35, 0.7, 1.1]:
		var n: int = 1 if r == 0.0 else 8
		for i in n:
			var a: float = TAU * float(i) / float(n)
			for up: float in [0.0, 0.15, 0.4]:
				var p: Vector3 = pos + Vector3(cos(a) * r, up, sin(a) * r)
				q.transform = Transform3D(rot, p)
				if space.intersect_shape(q, 1).is_empty():
					return p
	return pos + Vector3.UP * 0.4


func _follow_carrier(delta: float) -> void:
	var target: Transform3D = carrier.carry_transform(size)
	_carry_k = minf(1.0, _carry_k + delta / 0.6)
	global_transform = _carry_from.interpolate_with(target, smoothstep(0.0, 1.0, _carry_k)) if _carry_k < 1.0 else target
	if multiplayer.is_server():
		net_ride = 0
		net_position = global_position
		net_rotation = global_basis.get_rotation_quaternion()


# --- API dla Grabbera (działa na hoście i na kliencie) -------------------------

func request_begin_hold(local_point: Vector3, target: Vector3) -> void:
	touched = true  # od razu u łapiącego; host rozsyła to pozostałym
	if multiplayer.is_server():
		_server_begin_hold(multiplayer.get_unique_id(), local_point, target)
	else:
		rpc_begin_hold.rpc_id(1, local_point, target)


## rot = pożądane ustawienie w świecie (R + mysz) albo LOOSE.
## `van` = trzymający stoi na pace jadącego busa: cel wędruje razem z busem (inaczej zostawałby w tyle o opóźnienie sieci).
func request_update_hold(target: Vector3, rot: Quaternion = LOOSE, van: Van = null) -> void:
	var ride: int = _ride_key(van) if van != null else 0
	if ride != 0:
		target = van.global_transform.affine_inverse() * target
	if multiplayer.is_server():
		_server_update_hold(multiplayer.get_unique_id(), target, rot, ride)
	else:
		rpc_update_hold.rpc_id(1, target, rot, ride)


func request_windup(on: bool) -> void:
	if multiplayer.is_server():
		_server_windup(multiplayer.get_unique_id(), on)
	else:
		rpc_windup.rpc_id(1, on)


func request_end_hold() -> void:
	if multiplayer.is_server():
		server_end_hold(multiplayer.get_unique_id())
	else:
		rpc_end_hold.rpc_id(1)


func request_throw(dir: Vector3, power: float) -> void:
	if multiplayer.is_server():
		_server_throw(multiplayer.get_unique_id(), dir, power)
	else:
		rpc_throw.rpc_id(1, dir, power)


func request_push(impulse: Vector3) -> void:
	if multiplayer.is_server():
		_server_push(impulse)
	else:
		rpc_push.rpc_id(1, impulse)


# --- RPC (wykonują się na hoście) ----------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func rpc_begin_hold(local_point: Vector3, target: Vector3) -> void:
	if multiplayer.is_server():
		_server_begin_hold(multiplayer.get_remote_sender_id(), local_point, target)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_update_hold(target: Vector3, rot: Quaternion, ride: int) -> void:
	if multiplayer.is_server():
		_server_update_hold(multiplayer.get_remote_sender_id(), target, rot, ride)


@rpc("any_peer", "call_remote", "reliable")
func rpc_windup(on: bool) -> void:
	if multiplayer.is_server():
		_server_windup(multiplayer.get_remote_sender_id(), on)


@rpc("any_peer", "call_remote", "reliable")
func rpc_end_hold() -> void:
	if multiplayer.is_server():
		server_end_hold(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func rpc_throw(dir: Vector3, power: float) -> void:
	if multiplayer.is_server():
		_server_throw(multiplayer.get_remote_sender_id(), dir, power)


@rpc("any_peer", "call_remote", "unreliable")
func rpc_push(impulse: Vector3) -> void:
	if multiplayer.is_server():
		_server_push(impulse)


## Ktoś wchodzi w rzecz (to samo pchnięcie co klatkę). Kto na niej stoi, przytrzymuje ją butem zamiast wbijać w podłogę,
## a drobiazg nie nabiera prędkości ponad krok gracza - tablet pod nogami rozpędzał się do 20 m/s i tracił połowę wartości.
func _server_push(impulse: Vector3) -> void:
	var ride: Vector3 = _cargo_van.linear_velocity if is_instance_valid(_cargo_van) else Vector3.ZERO
	var own: Vector3 = linear_velocity - ride
	if impulse.y < -0.6 * impulse.length():
		var slide := Vector3(own.x, 0.0, own.z)
		var hold: Vector3 = slide.limit_length(UNDERFOOT_SPEED) - slide
		linear_velocity += hold
		shoved(hold)
		return
	impulse.y = maxf(impulse.y, 0.0)
	impulse = impulse.limit_length(MAX_PUSH_IMPULSE)
	var dir: Vector3 = impulse.normalized()
	impulse = dir * minf(impulse.length(), maxf(NUDGE_SPEED - own.dot(dir), 0.0) * mass)
	apply_central_impulse(impulse)
	shoved(impulse / mass)


# --- Logika hosta: chwyt ------------------------------------------------------------

func _server_begin_hold(peer_id: int, local_point: Vector3, target: Vector3) -> void:
	if _destroyed or pledged or (gear != null and gear.drying()):
		return
	var taker := Net.get_player(peer_id)
	server_unstow(taker.global_position if taker != null else Vector3.INF)
	if freeze:
		freeze = false  # zerwany ze ściany / sufitu
	touched = true
	if _throw_by != 0 and _throw_by != peer_id:
		var stunts := StuntWatch.of(get_tree())
		if stunts != null:
			stunts.server_caught(self, _throw_by, global_position.distance_to(_throw_from))
	_throw_by = 0  # złapany w locie - rzut się nie liczy
	_thrown_until = -10.0
	holders[peer_id] = {
		"point": local_point,
		"target": target,
		"stamp": Time.get_ticks_msec() / 1000.0,
		"from": global_position,   # do statystyk (AwardTracker)
		"max_n": 1,
	}
	last_holder_id = peer_id
	holder_count = holders.size()
	for h: Dictionary in holders.values():
		h["max_n"] = maxi(int(h["max_n"]), holder_count)
	angular_damp = 4.0  # trzymany przedmiot mniej się kręci
	sleeping = false


## Zamiast ustawienia: rzecz wisi luźno na chwycie.
const LOOSE: Quaternion = Quaternion(0.0, 0.0, 0.0, 0.0)
## Jak żwawo rzecz goni ustawienie [rad/s] - siłę i tak ogranicza Grabber.turn_torque.
const TURN_RATE: float = 9.0


func _server_windup(peer_id: int, on: bool) -> void:
	if holders.has(peer_id):
		(holders[peer_id] as Dictionary)["wind"] = on
		_count_winding()


func _count_winding() -> void:
	winding = 0
	for h: Dictionary in holders.values():
		winding += 1 if h.get("wind", false) else 0


func _server_update_hold(peer_id: int, target: Vector3, rot: Quaternion = LOOSE, ride: int = 0) -> void:
	if not holders.has(peer_id):
		return
	var h: Dictionary = holders[peer_id]
	h["target"] = target
	h["van"] = _van_of(ride)
	h["rot"] = rot.normalized() if rot.is_finite() and rot.length_squared() > 0.5 else LOOSE
	h["stamp"] = Time.get_ticks_msec() / 1000.0


func server_end_hold(peer_id: int) -> void:
	var h: Dictionary = holders.get(peer_id, {})
	if not holders.erase(peer_id):
		return
	_last_release_time = Time.get_ticks_msec() / 1000.0
	holder_count = holders.size()
	_count_winding()
	if holders.is_empty():
		angular_damp = _base_angular_damp
		if linear_velocity.length() < SET_DOWN_SPEED and not on_wheels and not roller:
			_set_down_left = SET_DOWN_TIME
	_award_release(peer_id, h)


## Odstawianie: rzecz puszczona powoli przy samej podłodze staje na najbliższej ścianie, zamiast się wywrócić.
const SET_DOWN_SPEED: float = 1.5
const SET_DOWN_TIME: float = 0.8
const SET_DOWN_TILT: float = 0.7        ## najwyżej taki przechył [rad] ręce jeszcze wyprostują
var _set_down_left: float = 0.0


func _set_down(delta: float) -> void:
	_set_down_left -= delta
	if not holders.is_empty() or freeze or linear_velocity.length() > SET_DOWN_SPEED * 1.5:
		_set_down_left = 0.0
		return
	if get_contact_count() == 0:
		return
	for axis: Vector3 in [global_basis.x, global_basis.y, global_basis.z]:
		if absf(axis.y) > cos(SET_DOWN_TILT):
			var fix := Quaternion(axis.normalized() * signf(axis.y), Vector3.UP)
			var angle: float = fix.get_angle()
			if angle > 0.01:
				# Siła jak od podpierających rąk (z ciężaru), przy pionie łagodnie gaśnie.
				apply_torque(fix.get_axis() * mass * _gravity() * size.length() * 0.4 * clampf(angle * 5.0, 0.0, 1.0)
						- get_inverse_inertia_tensor().inverse() * angular_velocity * 6.0)
			return


## Tyle czeka się na kumpla: rzucacie razem, gdy obaj puścicie rzut w tym czasie [s].
const DUO_WINDOW: float = 0.5
## ...a gdy kumpel jest już w zamachu, czekamy dłużej.
const DUO_WINDOW_WINDING: float = 1.2
## Celowy rzut jest łagodniejszy od upadku: próg uderzenia x2, szkody x0,35 (przez THROW_SAFE s).
const THROW_SAFE: float = 4.0

var _thrown_until: float = -10.0
var _throw_crew: int = 1
var _throw_value: float = 0.0


## Leci po rzucie (host).
func is_flying() -> bool:
	return _throw_by != 0


## Host: gracz rzuca. Gdy trzyma ktoś jeszcze, rzut chwilę czeka, żeby zamachy się zsumowały.
func _server_throw(peer_id: int, dir: Vector3, power: float) -> void:
	if not holders.has(peer_id) or not dir.is_finite():
		return
	var h: Dictionary = holders[peer_id]
	h["throw"] = dir.normalized() * clampf(power, 0.0, 1.0)
	h["throw_at"] = Time.get_ticks_msec() / 1000.0
	for other: Dictionary in holders.values():
		if not other.has("throw"):
			return
	_server_launch()


## Rzut wszystkich, którzy się zamachnęli (reszta trzyma dalej).
func _server_launch() -> void:
	var push := Vector3.ZERO
	var top: float = 0.0
	var throwers: Dictionary = {}
	for id: int in holders.keys():
		var h: Dictionary = holders[id]
		if not h.has("throw"):
			continue
		var player: Player = Net.get_player(id)
		push += (h["throw"] as Vector3) * (player.grabber.throw_impulse if player != null else 240.0)
		top = maxf(top, player.grabber.throw_max_speed if player != null else 9.5)
		throwers[id] = h
	for id: int in throwers:
		holders.erase(id)
	holder_count = holders.size()
	_count_winding()
	var now: float = Time.get_ticks_msec() / 1000.0
	_last_release_time = now
	var before: Vector3 = linear_velocity
	linear_velocity = (push / mass).limit_length(top)
	shoved(linear_velocity - before)
	angular_velocity *= 0.3
	sleeping = false
	if holders.is_empty():
		angular_damp = _base_angular_damp
		_thrown_until = now + THROW_SAFE
	for id: int in throwers:
		_award_release(id, throwers[id])
	_throw_crew = throwers.size()


## Statystyki do nagród przy puszczeniu (host): przeniesione kg, noszenie w pojedynkę,
## zostawienie kumpla z meblem, początek rzutu.
func _award_release(peer_id: int, h: Dictionary) -> void:
	if not AwardTracker.active or h.is_empty():
		return
	var max_n: int = int(h.get("max_n", 1))
	if has_value() and (global_position - (h.get("from", global_position) as Vector3)).length() >= CARRY_MIN_DISTANCE:
		AwardTracker.server_add(peer_id, "kg_carried", mass / float(maxi(1, max_n)))
		if max_n == 1 and mass > SOLO_HEAVY_MASS:
			AwardTracker.server_add(peer_id, "kg_solo", mass)
	if holder_count >= 1:
		# Ten sam warunek, przy którym zostający się zachwieje (Grabber._check_partner_release).
		var other: Player = Net.get_player(holders.keys()[0])
		var grip: float = other.grabber.max_force if other != null else 500.0
		if mass * 9.8 / float(holder_count) > grip * 1.05:
			AwardTracker.server_add(peer_id, "partner_drops")
	elif linear_velocity.length() >= THROW_MIN_SPEED:
		_throw_by = peer_id
		_throw_from = global_position
		_throw_peak = global_position.y
		_throw_t = 0.0
		_throw_crew = 1
		_throw_value = value


## Host: lot rzuconego przedmiotu - na koniec (wylądował, złapany, za długo) zapisujemy rekord
## rzucającego: dalej w poziomie albo wyżej, co większe.
func _track_throw(delta: float) -> void:
	_throw_t += delta
	_throw_peak = maxf(_throw_peak, global_position.y)
	if _throw_t < 0.3 or (linear_velocity.length() > 0.5 and _throw_t < 6.0):
		return
	var flat := Vector2(global_position.x - _throw_from.x, global_position.z - _throw_from.z)
	AwardTracker.server_max(_throw_by, "throw_dist", maxf(flat.length(), _throw_peak - _throw_from.y))
	var stunts := StuntWatch.of(get_tree())
	if stunts != null and required:
		stunts.server_landed(self, {"by": _throw_by, "crew": _throw_crew, "dist": flat.length(),
				"drop": _throw_from.y - global_position.y, "lost": _throw_value - value, "cargo": _in_cargo})
	_throw_by = 0


var _soaked: float = 0.0

static var _g: float = -1.0


func _gravity() -> float:
	if _g < 0.0:
		_g = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	return _g * gravity_scale


func _server_apply_holds() -> void:
	if holders.is_empty():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	for peer_id: int in holders.keys():
		if not holders.has(peer_id):
			continue
		var h: Dictionary = holders[peer_id]
		if h.has("throw") and now - float(h["throw_at"]) > (DUO_WINDOW_WINDING if _partner_in_windup() else DUO_WINDOW):
			_server_launch()      # kumpel nie dołączył
			return
		var player: Player = Net.get_player(peer_id)
		if player == null or (peer_id != multiplayer.get_unique_id() and now - float(h["stamp"]) > HOLD_TIMEOUT):
			server_end_hold(peer_id)
			continue

		var grip: Grabber = player.grabber
		var point_world: Vector3 = to_global(h["point"])
		var bus: Van = h["van"] if h.has("van") and is_instance_valid(h["van"]) else null
		var error: Vector3 = (bus.global_transform * (h["target"] as Vector3) if bus != null else h["target"] as Vector3) - point_world
		var r: Vector3 = point_world - global_position
		var point_velocity: Vector3 = linear_velocity + angular_velocity.cross(r)
		if bus != null:   # tłumienie względem jadącej paki, nie ulicy
			point_velocity -= bus.linear_velocity + bus.angular_velocity.cross(point_world - bus.global_position)
		# Podtrzymanie swojej części ciężaru + sprężyna do celu - razem do siły gracza: za ciężkie
		# (na tylu trzymających) zostaje na ziemi albo opada, a nie wisi metr pod rękami.
		var whole: float = mass
		if gear != null and is_instance_valid(gear.partner):
			whole += gear.partner.mass
		var share: float = whole / float(holders.size())
		var force_max: float = grip.max_force * player.gear.force_mult()
		var support: Vector3 = Vector3.UP * share * _gravity()
		if (on_wheels or (gear != null and gear.rolls())) and support.y > force_max:
			support = Vector3.ZERO  # nie do udźwignięcia: cała siła idzie w pchanie po podłodze
		# Ciężkie rzeczy bez bujania na sprężynie: tłumienie rośnie z masą (ok. połowa krytycznego).
		var damping: float = maxf(grip.damping, 0.9 * sqrt(grip.stiffness * (carry_mass() / float(holders.size()) if gear != null else share)))
		var rot: Quaternion = h.get("rot", LOOSE)
		# Lekka rzecz: sprężyna pod meble przestrzeliwałaby cel w każdej klatce (piłka i banknoty szalały w rękach).
		var feel: float = (mass if rot != LOOSE else _mass_at(r)) / float(holders.size())
		damping = minf(damping, 2.0 * LIGHT_RATE * feel)
		var force: Vector3 = support + error * minf(grip.stiffness, LIGHT_RATE * LIGHT_RATE * feel) - point_velocity * damping
		force = _ease_off(force.limit_length(force_max))
		shoved(force / mass * get_physics_process_delta_time())
		if rot == LOOSE:
			apply_force(force, r)
			if holders.size() > 1 and player.gear.buddy != 0 and holders.has(player.gear.buddy):
				_level()
		else:
			# Ustawiona rękami: ciężar bierzemy pod środek (nie zwisa z chwytu), a obrót goni cel.
			apply_central_force(force)
			apply_torque(_turn_torque(rot).limit_length(grip.turn_torque * player.gear.turn_mult()))


## Rzecz oparta o ścianę albo sufit: ręce nie wciskają jej z całej siły - cienki obraz przechodził wtedy na drugą stronę.
func _ease_off(force: Vector3) -> Vector3:
	for n: Vector3 in _walls:
		var into: float = -force.dot(n)
		if into > mass * WALL_PRESS:
			force += n * (into - mass * WALL_PRESS)
	return force


const WALL_PRESS: float = 20.0            ## najmocniejszy docisk do ściany [m/s²]
var _walls: Array[Vector3] = []           ## kierunki od ścian, których dotyka trzymana rzecz


## Najszybsza sprężyna rąk [rad/s]: przy 60 krokach fizyki na sekundę jeszcze spokojnie trafia w cel.
const LIGHT_RATE: float = 18.0


## Ile rzecz "waży", gdy pociągnąć ją za punkt odległy o r od środka: za brzeg mniej, bo zamiast jechać, obraca się.
func _mass_at(r: Vector3) -> float:
	var d: float = r.length()
	if d < 0.001:
		return mass
	var u: Vector3 = (r / d).cross(Vector3.UP if absf(r.y) < 0.9 * d else Vector3.RIGHT).normalized()
	var v: Vector3 = (r / d).cross(u)
	var inv: Basis = get_inverse_inertia_tensor()
	var a: float = u.dot(inv * u)
	var b: float = v.dot(inv * v)
	var c: float = u.dot(inv * v)
	return 1.0 / (1.0 / mass + d * d * ((a + b) * 0.5 + sqrt((a - b) * (a - b) * 0.25 + c * c)))


## Niesiona na pasach: podpierana z obu stron, więc trzyma się prosto.
func _level() -> void:
	for axis: Vector3 in [global_basis.x, global_basis.y, global_basis.z]:
		if absf(axis.y) > 0.72:
			var lean: Vector3 = (axis * signf(axis.y)).cross(Vector3.UP)
			apply_torque(get_inverse_inertia_tensor().inverse() * (lean * 24.0 - angular_velocity * 3.0))
			return


## Moment, który obraca rzecz do ustawienia rot (sprężyna z tłumieniem krytycznym).
func _turn_torque(rot: Quaternion) -> Vector3:
	var diff: Quaternion = rot * global_basis.get_rotation_quaternion().inverse()
	if diff.w < 0.0:
		diff = -diff
	var angle: float = diff.get_angle()
	var turn: Vector3 = diff.get_axis() * angle if angle > 0.001 else Vector3.ZERO
	var acc: Vector3 = turn * TURN_RATE * TURN_RATE - angular_velocity * 2.0 * TURN_RATE
	return get_inverse_inertia_tensor().inverse() * acc


## Ktoś jeszcze trzyma i właśnie się zamachuje.
func _partner_in_windup() -> bool:
	for h: Dictionary in holders.values():
		if h.get("wind", false) and not h.has("throw"):
			return true
	return false


# --- Logika hosta: uderzenia i szkody ---------------------------------------------------

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _host or Engine.is_editor_hint():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	var solid: bool = false
	_walls.clear()
	for i in state.get_contact_count():
		var other: Object = state.get_contact_collider_object(i)
		if other is StaticBody3D and holder_count > 0:
			var n: Vector3 = state.get_contact_local_normal(i)
			if n.y < 0.7:
				_walls.append(n)
		if other is Player:
			_try_knock_player(other as Player)
		elif other is Pedestrian and (other as Pedestrian).persistent:
			_hit_client(other as Pedestrian, state.get_contact_collider_position(i))  # klient zlecenia: popchnięty albo przewrócony
		elif other is Pedestrian:
			_hit_passerby(other as Pedestrian, state.get_contact_collider_position(i))
		elif other is GearProp and (other as GearProp).softens(self, _prev_velocity):
			_soft_tick = Engine.get_physics_frames()  # materac, trampolina
		else:
			solid = true
	var max_dv: float = _measure_impact(state, solid)
	if now >= _no_hit_until and now >= _hush_until:
		_listen(max_dv)
	if max_dv > 1.3 and HeistSession.live != null and now >= _no_hit_until:
		var loud: float = (max_dv - 0.9) * (0.05 + 0.0035 * minf(mass, 60.0)) * (0.06 if LootCatalog.is_cash(loot) else clampf(mass / 2.0, 0.4, 1.0))
		HeistSession.noise(global_position, clampf(loud, 0.0, 0.6), ClientLines.lower_name(item_name))   # plik banknotów ledwo pacnie
	var threshold_mult: float = 1.0
	var damage_mult: float = 1.0
	if _in_cargo:
		threshold_mult = CARGO_THRESHOLD_MULT
		damage_mult = CARGO_DAMAGE_MULT
		if is_instance_valid(_cargo_van):  # maty, pasy, zawieszenie z warsztatu
			threshold_mult *= _cargo_van.cargo_threshold_mult
			damage_mult *= _cargo_van.cargo_damage_mult
	elif now < _thrown_until:
		# Ostrożny rzut chroni meble, ale nie szkło.
		var soft: float = smoothstep(FRAGILE, 90.0, durability)
		threshold_mult = lerpf(1.0, CARGO_THRESHOLD_MULT, soft)
		damage_mult = lerpf(1.0, CARGO_DAMAGE_MULT, soft)
	var threshold: float = hit_threshold() * threshold_mult
	if max_dv > threshold and now >= _no_hit_until:
		_apply_damage((max_dv - threshold) * damage_mult, now)
	_prev_velocity = state.linear_velocity


## Uderzenie [m/s] = zmiana prędkości, której nie tłumaczy grawitacja, ręce ani popchnięcie. Impulsy
## styków z silnika fizyki się do tego nie nadają: przychodzą klatkę później i z przypadkową wartością.
## Szybki lot kończy się czasem na dwie raty (continuous_cd), więc sumujemy trzy ostatnie klatki.
func _measure_impact(state: PhysicsDirectBodyState3D, solid: bool) -> float:
	if freeze:
		# Prowadzi ją skrypt (kieszeń, wózek, czyjeś ręce): przeskok w miejsce to nie uderzenie. Po puszczeniu liczy od zera.
		_state_tick = -10
		_solid_tick = -10
		return 0.0
	var tick: int = Engine.get_physics_frames()
	if tick - _state_tick > 1:
		_prev_velocity = Vector3.ZERO    # spała albo była zamrożona
		_impact = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	_state_tick = tick
	if solid:
		_solid_tick = tick
	var change: Vector3 = state.linear_velocity - _prev_velocity
	var jolt: Vector3 = (change - state.total_gravity * state.step - _known_dv).limit_length(change.length())
	_known_dv = Vector3.ZERO
	_impact = [_impact[1], _impact[2], jolt if jolt.length() > IMPACT_NOISE else Vector3.ZERO]
	if tick - _soft_tick <= 3:
		_impact = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		return 0.0
	return (_impact[0] + _impact[1] + _impact[2]).length() if tick - _solid_tick <= 2 else 0.0


## Host: dźwięk uderzenia (ItemSounds) - raz na uderzenie, z siłą najmocniejszej klatki. Na pace tłumiony.
func _listen(dv: float) -> void:
	var tick: int = Engine.get_physics_frames()
	if _thud_peak > 0.0 and tick - _thud_at > THUD_GAP:
		_thud_peak = 0.0                 # zasnęła albo ktoś ją zamroził w połowie uderzenia
	if _thud_peak <= 0.0:
		var least: float = ItemSounds.MIN_DV * (1.8 if _in_cargo else 1.0)
		if tick - _thud_next < THUD_GAP * 2:
			least *= 1.6                 # szorowanie i toczenie to nie seria uderzeń
		if tick >= _thud_next and dv > least:
			_thud_peak = dv
			_thud_at = tick + THUD_WAIT
		return
	_thud_peak = maxf(_thud_peak, dv)
	if tick >= _thud_at:
		_thud.call_deferred(_thud_peak * (0.65 if _in_cargo else 1.0))
		_thud_peak = 0.0
		_thud_next = tick + THUD_GAP


func _thud(dv: float) -> void:
	if not _destroyed and is_inside_tree():
		WorldGenerator.tell_crew(self, &"_rpc_thud", [dv])


@rpc("authority", "call_remote", "unreliable")
func _rpc_thud(dv: float) -> void:
	ItemSounds.hit(self, dv)


## Ile kilogramów trzeba nieść: z przyklejoną rzeczą, bez tego, co bierze na siebie wózek.
func carry_mass() -> float:
	return gear.carry_mass() if gear != null else mass


## Ktoś celowo zmienił prędkość (rzut, popchnięcie, widły) - to nie jest uderzenie.
func shoved(dv: Vector3) -> void:
	_known_dv += dv


func is_fragile() -> bool:
	return has_value() and durability <= FRAGILE


func is_sturdy() -> bool:
	return has_value() and durability >= STURDY


## Od jakiej zmiany prędkości [m/s] ta rzecz się obija.
func hit_threshold() -> float:
	return hit_speed_threshold * pow(maxf(durability, 1.0) / 100.0, THRESHOLD_POW)


func _apply_damage(excess_speed: float, now: float) -> void:
	if _destroyed or value <= 0.0:
		return
	# Jedno uderzenie trwa kilka klatek: w tym czasie liczy się tylko najmocniejsza z nich.
	if now - _last_hit_time < HIT_COOLDOWN:
		var peak: float = _hit_peak
		_hit_peak = maxf(peak, excess_speed)
		excess_speed -= peak
		if excess_speed <= 0.0:
			return
	else:
		_last_hit_time = now
		_hit_peak = excess_speed
		_hit_soft = gear.absorb(excess_speed) if gear != null else 1.0
	var loss: float = excess_speed * damage_part * _max_value * (100.0 / maxf(durability, 1.0)) * _hit_soft
	var loss_int: int = mini(roundi(loss), roundi(value))
	if loss_int <= 0:
		return
	if scrap:
		value = maxf(value - loss_int, 1.0)
		return
	value -= loss_int
	var blame: int = _blame_id(now)
	Ledger.record(blame, item_name, loss_int)
	if value <= 0.0:
		AwardTracker.server_add(blame, "destroyed")
		# Poza callbackiem fizyki - tam nie wolno zmieniać kolizji ani usuwać ciała.
		_server_destroy.call_deferred()


## Host: zamoczenie (Pool). part = ułamek pełnej wartości przy wytrzymałości 100;
## woda zabiera łącznie najwyżej SOAK_MAX - resztę da się jeszcze wysuszyć.
func server_soak(part: float) -> void:
	if scrap or waterproof or _destroyed or not _had_value or value <= 0.0:
		return
	var cut: float = minf(part * clampf(100.0 / maxf(durability, 1.0), 0.6, 2.5), SOAK_MAX - _soaked)
	if cut <= 0.0:
		return
	_soaked += cut
	var loss: int = mini(maxi(roundi(_max_value * cut), 1), roundi(value))
	value -= loss
	var blame: int = _blame_id(Time.get_ticks_msec() / 1000.0)
	Ledger.record(blame, item_name, loss)
	if value <= 0.0:
		AwardTracker.server_add(blame, "destroyed")
		_server_destroy.call_deferred()


## Host: rzecz przepada w całości (zgniatarka zjadła nie to, co trzeba).
func server_write_off() -> void:
	if _destroyed or value <= 0.0:
		return
	Ledger.record(_blame_id(Time.get_ticks_msec() / 1000.0), item_name, roundi(value))
	value = 0.0


## Host: mrożonka topnieje (ItemQuirk). part = ułamek pełnej wartości; wytrzymałość nie ma tu nic do rzeczy.
func server_melt(part: float) -> void:
	if _destroyed or not _had_value or value <= 1.0:
		return
	var loss: int = mini(maxi(roundi(_max_value * part), 1), roundi(value) - 1)
	if loss <= 0:
		return
	value -= loss
	Ledger.record(_blame_id(Time.get_ticks_msec() / 1000.0), item_name, loss)


## Host: przedmiot stracił całą wartość - znika u wszystkich (z efektem i dźwiękiem).
## effect = false: znika po cichu (ukradziony).
func _server_destroy(effect: bool = true) -> void:
	if effect:
		HeistSession.noise(global_position, 0.5, "clatter")
	if _destroyed:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_destroy(effect)
	else:
		_rpc_destroy.rpc(effect)


@rpc("authority", "call_local", "reliable")
func _rpc_destroy(effect: bool = true) -> void:
	if _destroyed:
		return
	_destroyed = true
	if carrier != null and is_instance_valid(carrier):
		carrier.end_carry()
	carrier = null
	if effect:
		DestroyEffect.spawn(get_tree().current_scene, global_position, color, size, glass)
	if not multiplayer.is_server():
		queue_free()
		return
	var tools: GearWorld = GearWorld.of(get_tree())
	if tools != null:
		tools.server_save_wheels(self)
	_empty_drawers(effect)
	# Host: od razu chowamy i wyłączamy ciało, ale usuwamy je chwilę później,
	# żeby polecenie zniszczenia zdążyło dojść do klientów przed zniknięciem węzła.
	holders.clear()
	holder_count = 0
	winding = 0
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	remove_from_group("grabbables")
	remove_from_group(THINGS)
	_stop_syncing.call_deferred()  # po wysłaniu RPC (niewidoczny węzeł blokuje też RPC)
	get_tree().create_timer(0.5).timeout.connect(queue_free)


## Host: rozbity mebel wysypuje to, co miał w szufladach; zgnieciony albo wywieziony zabiera zawartość ze sobą.
func _empty_drawers(spill: bool) -> void:
	for node: Node in get_tree().get_nodes_in_group("stowed"):
		var it := node as Grabbable
		if it == null or not is_instance_valid(it.stowed) or it.stowed.body != self:
			continue
		if spill:
			it.server_unstow()
		else:
			it._server_destroy(false)


func _stop_syncing() -> void:
	for peer_id: int in multiplayer.get_peers():
		net_sync.set_visibility_for(peer_id, false)


## Czy przedmiot ma jakąkolwiek wartość od początku (przedmioty ze zleceń).
## Bez wartości: nie liczą się do szkód, nie ciemnieją, nie niszczą się.
## Wysokość [m, świat] najwyższego punktu bryły kolizji (pudło `size` z obrotem).
func top_height() -> float:
	var b: Basis = global_basis
	var half_y: float = 0.5 * (absf(b.x.y) * size.x + absf(b.y.y) * size.y + absf(b.z.y) * size.z)
	return global_position.y + half_y


## Klatka, z której zwierzak uciekł i jeszcze go nie złapano - pusta nie liczy się jako dowieziona.
func is_empty_cage() -> bool:
	return syncs_odd and odd_state.x == 1.0 and odd_state.y != 0.0


func has_value() -> bool:
	return _had_value


func _blame_id(now: float) -> int:
	var id: int = _holder_blame_id(now)
	if id != 0:
		return id
	# Nikt nie trzymał, ale przedmiot jedzie w pace - winny kierowca.
	for vehicle in get_tree().get_nodes_in_group("vehicles"):
		id = vehicle.blame_for_item(self)
		if id != 0:
			return id
	return 0


func _holder_blame_id(now: float) -> int:
	if not holders.is_empty():
		return holders.keys()[0]
	if now - _last_release_time < BLAME_WINDOW:
		return last_holder_id
	return 0


func _try_knock_player(player: Player) -> void:
	var speed: float = _prev_velocity.length()
	if speed < knock_speed or speed * mass < knock_momentum:
		return
	if holders.has(player.get_multiplayer_authority()):
		return  # własny przedmiot nie przewraca trzymającego
	# Rzucony mebel zwykle tylko zachwieje (Player.knock_chance); gdy przewróci, nie wyrzuca w powietrze (impuls rośnie z prędkością, do 3,5 m/s).
	player.request_hit(_prev_velocity.normalized() * clampf(speed * 0.4, 1.5, 3.5), player.down_duration)


## Mebel napiera na klienta zlecenia (stoi na drodze): przesuwa go w stronę pchania; rzucony
## z rozpędem - przewraca (klient się wkurza: JobClient widzi pchnięcie / przewrócenie).
func _hit_client(ped: Pedestrian, at: Vector3) -> void:
	if not ped.is_standing() or carrier == ped:
		return
	# Kierunek od mebla do klienta (klient blokuje mebel jak ściana, więc prędkość mebla bywa ~0).
	var dir: Vector3 = ped.global_position - at
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = ped.global_position - global_position
		dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	# Jak szybko mebel leci na niego (sam ruch mebla: gdy to klient wchodzi w stojącą rzecz,
	# odsuwa ją nogą i nic się nie dzieje).
	var v: Vector3 = _prev_velocity
	v.y = 0.0
	var closing: float = v.dot(dir)
	if closing >= knock_speed and closing * mass >= knock_momentum and holders.is_empty():
		var m: PedestrianManager = PedestrianManager.instance
		if m != null:
			m.knock.call_deferred(ped, dir * minf(closing, 6.0) * 0.6, -1.0, false, "rzecz", last_holder_id)
		return
	if holders.is_empty() and closing < 0.3:
		return
	if holders.is_empty() and closing >= HIT_FROM:   # za lekkie, żeby przewrócić: oberwał, ale stoi
		if PedestrianManager.instance != null and _can_hit(ped, HIT_GAP):
			var high: float = at.y - ped.global_position.y
			PedestrianManager.instance.flinch.call_deferred(ped, dir, clampf(closing * mass / knock_momentum, 0.3, 1.0),
					high > ped.head_height() * 0.78, "rzut" if thrower() != 0 else "rzecz", last_holder_id, item_name)
		return
	ped.shove_aside(dir * 0.22 * clampf(mass / 8.0, 0.3, 1.0))  # lampką go nie przesuniesz


# --- Rzeczy i przechodnie (host) -------------------------------------------------------------------

## Szybciej lecąca rzecz [m/s] trafia w przechodniów (wolniejsza przez nich przechodzi: nikt nie kopie gratów na chodniku).
const HIT_FROM: float = 2.2
## Pęd [kg m/s], który przewraca człowieka o masie 1 (w głowę wystarczy HEAD_EASY tego); mniejszy tylko zachwieje.
const HIT_DOWN: float = 20.0
const HEAD_EASY: float = 0.6
const HIT_GAP: float = 0.7
var _hit_when: Dictionary = {}       ## id przechodnia -> kiedy dostał [s]
var _reach_shape: BoxShape3D


## Kto to rzucił (0 - nikt: spadło z auta, zjechało ze schodów).
func thrower() -> int:
	return last_holder_id if holders.is_empty() and Time.get_ticks_msec() / 1000.0 < _thrown_until else 0


func _watch_people() -> void:
	if not holders.is_empty():
		if Engine.get_physics_frames() % 3 == 0 and not _in_cargo:
			_press_people()
	if collision_mask == 0:
		return      # w kieszeni, w rękach pieszego, zniszczona
	var on: bool = collision_mask & Pedestrian.LAYER != 0
	var want: bool = holders.is_empty() and not _in_cargo and not freeze \
			and linear_velocity.length_squared() > (HIT_FROM * HIT_FROM if not on else 1.4 * 1.4)
	if want != on:
		collision_mask = collision_mask | Pedestrian.LAYER if want else collision_mask & ~Pedestrian.LAYER


func _can_hit(ped: Pedestrian, gap: float) -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	if PedestrianManager.instance == null or not ped.is_standing() or now - float(_hit_when.get(ped.id, -10.0)) < gap:
		return false
	_hit_when[ped.id] = now
	return true


## Lecąca rzecz trafiła w przechodnia: ciężka go przewraca i leci dalej, lekka się odbija, a on się zatacza.
func _hit_passerby(ped: Pedestrian, at: Vector3) -> void:
	if not holders.is_empty():
		return
	var v: Vector3 = _prev_velocity
	var axis: Vector3 = ped.global_position
	axis.y = clampf(at.y, axis.y + 0.2, axis.y + ped.head_height())
	var dir: Vector3 = (axis - at).normalized() if axis.distance_to(at) > 0.01 else v.normalized()
	var closing: float = (v - ped.vel).dot(dir)
	if closing < 1.5 or not _can_hit(ped, HIT_GAP):
		return
	var tall: float = ped.head_height()
	var high: float = at.y - ped.global_position.y
	var head: bool = high > tall * 0.78
	var bulk: float = float(Pedestrian.VARIANTS[ped.variant]["mass"])
	var need: float = HIT_DOWN * bulk * (HEAD_EASY if head else 1.0)
	var power: float = closing * mass / need
	var along: Vector3 = dir * v.dot(dir)
	var after: Vector3
	if power >= 1.0:
		after = (v - along) * 0.8 + along * clampf(mass / (mass + 30.0 * bulk), 0.08, 0.6)
	else:
		after = (v - along) * 0.7 - along * (0.5 if roller else 0.24) + Vector3.UP * 0.7
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3(v.x, 0.0, v.z).normalized()
	_strike.call_deferred(ped, flat, power, high, head, after, thrower())


## Po kroku fizyki: człowiek dostaje, a rzecz leci tak, jak się od niego odbiła (to nie uderzenie - nie psuje się).
func _strike(ped: Pedestrian, dir: Vector3, power: float, high: float, head: bool, after: Vector3, who: int) -> void:
	var m: PedestrianManager = PedestrianManager.instance
	if m == null or not is_instance_valid(ped):
		return
	_soft_tick = Engine.get_physics_frames()
	linear_velocity = after
	angular_velocity += Vector3.UP.cross(dir) * minf(power, 1.0) * -2.0
	var cause: String = "rzut" if who != 0 else "rzecz"
	if power >= 1.0:
		m.knock(ped, dir * clampf(1.0 + power * 0.8, 1.6, 4.2) + Vector3.UP * 0.4, high, false, cause, who, item_name)
	else:
		m.flinch(ped, dir, clampf(power * 1.4, 0.3, 1.0), head, cause, who, item_name)


## Niesiona rzecz wchodzi w przechodniów: odsuwa ich, a z rozpędu (biegiem) przewraca.
func _press_people() -> void:
	if _reach_shape == null:
		_reach_shape = BoxShape3D.new()
	_reach_shape.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _reach_shape
	q.transform = global_transform.orthonormalized()
	q.collision_mask = Pedestrian.LAYER
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
		var ped := hit["collider"] as Pedestrian
		if ped == null or ped.persistent or not ped.is_standing():
			continue
		var mid: Vector3 = ped.global_position + Vector3.UP * ped.head_height() * 0.5
		var near: Vector3 = global_transform.orthonormalized() * (global_transform.orthonormalized().affine_inverse() * mid).clamp(size * -0.5, size * 0.5)
		var dir: Vector3 = mid - near
		dir.y = 0.0
		if dir.length() < 0.02:
			dir = mid - global_position
			dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT
		var closing: float = (linear_velocity + angular_velocity.cross(near - global_position) - ped.vel).dot(dir)
		if closing < 0.2:
			continue
		var m: PedestrianManager = PedestrianManager.instance
		if closing > 4.6 and closing * mass > HIT_DOWN * 1.4 * float(Pedestrian.VARIANTS[ped.variant]["mass"]) and _can_hit(ped, HIT_GAP):
			m.knock(ped, dir * minf(closing * 0.4, 2.6) + Vector3.UP * 0.4, near.y - ped.global_position.y, false, "gracz", last_holder_id)
		elif m != null and m.social.on_bump(ped, last_holder_id):
			ped.shove_aside(dir * clampf(closing * 0.45, 0.25, Pedestrian.PUSH_MAX))


# --- Podgląd w edytorze ------------------------------------------------------------

## Model widoczny w edytorze (węzeł bez właściciela - nie trafia do pliku sceny).
## Ustawiony tak jak w grze: przy spawn_from_bottom początek węzła = spód modelu.
func _refresh_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var old: Node = get_node_or_null("EditorPreview")
	if old != null:
		old.free()
	var holder := Node3D.new()
	holder.name = "EditorPreview"
	add_child(holder)
	if model == null:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mesh.mesh = box
		mesh.position.y = size.y * 0.5 if spawn_from_bottom else 0.0
		holder.add_child(mesh)
		return
	var visual: Node3D = model.instantiate()
	visual.scale = Vector3.ONE * model_scale
	holder.add_child(visual)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(visual, meshes)
	if meshes.is_empty():
		return
	var bounds := AABB()
	for i in meshes.size():
		var box: AABB = _transform_to_self(meshes[i]) * meshes[i].get_aabb()
		bounds = box if i == 0 else bounds.merge(box)
	var c: Vector3 = bounds.get_center()
	visual.position = -Vector3(c.x, bounds.position.y if spawn_from_bottom else c.y, c.z)


# --- Pomocnicze -------------------------------------------------------------------

func _setup_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	var props: Array[String] = [":net_position", ":net_rotation", ":net_ride", ":holder_count", ":winding", ":value", ":touched"]
	if syncs_odd:
		props.append(":odd_state")
	for prop: String in props:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	net_sync = MultiplayerSynchronizer.new()
	net_sync.name = "NetSync"
	net_sync.replication_config = cfg
	net_sync.replication_interval = SEND_LIVE
	net_sync.visibility_changed.connect(func(_peer: int) -> void: _fresh = FRESH_PEER)
	# Host włącza widoczność dla danego peera dopiero, gdy ten wczyta poziom.
	# Klient MUSI mieć widoczność włączoną - od niej zależy, czy może wysyłać RPC do hosta.
	net_sync.public_visibility = not multiplayer.is_server()
	net_sync.synchronized.connect(func() -> void: _heard = true, CONNECT_ONE_SHOT)
	add_child(net_sync)


## Podświetlenie rzeczy do przewiezienia: ciepła, pulsująca nakładka na model.
## Siła blasku (środek i wahanie pulsu) - delikatnie, bo poświata (glow) w grze go wzmacnia.
const HIGHLIGHT_BASE: float = 0.16
const HIGHLIGHT_PULSE: float = 0.08


func _pulse_highlight() -> void:
	var a: float = HIGHLIGHT_BASE + HIGHLIGHT_PULSE * sin(Time.get_ticks_msec() / 1000.0 * 3.5)
	if _overlay != null:
		# Dodawanie światła: model jaśnieje ciepłym blaskiem, zamiast zmieniać kolor.
		_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_overlay.albedo_color = Color(1.0, 0.78, 0.35, a)
		update_cover()
	elif _material != null:
		_material.albedo_color = color.lerp(Color(1.0, 0.85, 0.35), a * 2.0)


func _update_visual() -> void:
	if not has_value():
		return  # przedmioty bez wartości (np. w siedzibie) nie ciemnieją
	var damaged: float = 1.0 - clampf(value / _max_value, 0.0, 1.0)
	if _material != null:
		_material.albedo_color = color.darkened(0.6 * damaged)
	if _overlay != null:
		_overlay.albedo_color = Color(0, 0, 0, 0.6 * damaged)
		update_cover()


## Wstawia model wyśrodkowany na środku ciała i dopasowuje do niego kolizję (ItemShapes).
func _build_from_model() -> void:
	var visual: Node3D = model.instantiate()
	visual.name = "Model"
	visual.scale = Vector3.ONE * model_scale
	add_child(visual)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(visual, meshes)
	var bounds := AABB()
	var first: bool = true
	for mi in meshes:
		var box: AABB = _transform_to_self(mi) * mi.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		push_warning("%s: model bez siatek, używam placeholdera" % name)
		visual.queue_free()
		_build_placeholder()
		return

	var center: Vector3 = bounds.get_center()
	visual.position -= center  # środek modelu = środek ciała (i środek masy)
	size = bounds.size

	var parts: Array = [] if roller else ItemShapes.for_model(model, size)
	for part: Shape3D in parts:  # kształt mebla z kilku brył
		var piece := CollisionShape3D.new()
		piece.shape = part
		add_child(piece)
	if parts.is_empty():
		var shape := CollisionShape3D.new()
		if roller:
			_round_shape(shape)
		else:
			var collision_box := BoxShape3D.new()
			collision_box.size = size
			shape.shape = collision_box
		add_child(shape)

	Storage.attach(self, visual)
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = Color(0, 0, 0, 0)
	for mi in meshes:
		cover(mi)

	_add_labels()


var _covered: Array[MeshInstance3D] = []
var _cover_on: bool = false


## Siatka `mi` ma świecić i ciemnieć razem z rzeczą.
func cover(mi: MeshInstance3D) -> void:
	_covered.append(mi)
	mi.material_overlay = _overlay if _cover_on else null


## Nakładka (blask, ciemnienie od szkód, folia) jest na siatkach tylko wtedy, gdy coś na niej widać: rysuje całą rzecz drugi raz.
func update_cover() -> void:
	var on: bool = _overlay != null and (_overlay.albedo_color.a > 0.0 or _overlay.next_pass != null)
	if on == _cover_on:
		return
	_cover_on = on
	for mi: MeshInstance3D in _covered:
		if is_instance_valid(mi):
			mi.material_overlay = _overlay if on else null


func _round_shape(shape: CollisionShape3D) -> void:
	var longest: float = maxf(size.x, maxf(size.y, size.z))
	var others: float = (size.x + size.y + size.z - longest) * 0.25  # średnia połówka pozostałych boków
	if longest * 0.5 < others * 1.2:
		var ball := SphereShape3D.new()
		ball.radius = longest * 0.5
		shape.shape = ball
		return
	var tube := CylinderShape3D.new()
	tube.height = longest
	tube.radius = minf(size.x + size.y + size.z - longest - minf(size.x, minf(size.y, size.z)), longest) * 0.5
	shape.shape = tube
	if longest == size.x:
		shape.rotation.z = PI * 0.5
	elif longest == size.z:
		shape.rotation.x = PI * 0.5


func is_indoors() -> bool:
	return _roof != null


## Rzecz weszła pod dach domu `house` albo z niego wyszła: pod dachem słońce jej nie cieniuje.
func set_roofed(house: Node, on: bool) -> void:
	if on == (_roof == house):
		return
	_roof = house if on else null
	_dress_layers()


var _layers: int = 1


## Warstwa rysowania: w rękach cień razem z postacią, w pace razem z autem (LampGate), pod dachem bez cienia od słońca, a w zamkniętej
## pace wcale - pełny bus rysował cały ładunek trzy razy na klatkę, choć nikt go nie widział.
func _dress_layers() -> void:
	var want: int = 1
	if holder_count > 0:
		want = LampGate.LAYER
	elif net_ride != 0 and is_instance_valid(_cargo_van):
		want = 0 if _cargo_van.hides(global_position) else LampGate.CAR_SMALL_LAYER
	elif _roof != null:
		want = RenderTuning.INTERIOR_LAYER
	if want == _layers:
		return
	if want == LampGate.LAYER:
		set_meta(LampGate.BOX, AABB(-size * 0.5, size))
		add_to_group(LampGate.HELD)
	elif _layers == LampGate.LAYER:
		remove_from_group(LampGate.HELD)
	_layers = want
	_apply_layers()


func _apply_layers() -> void:
	var moves: bool = _layers == LampGate.LAYER or _layers == LampGate.CAR_SMALL_LAYER
	if moves:
		LampGate.split(self, _layers)   # samą rzecz oświetlają wszystkie lampy, tylko cień idzie na osobną warstwę
	for node: Node in find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if geo.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			geo.layers = _shade_room if _layers == 1 else _layers
		else:
			geo.layers = 1 if moves else _layers


var _shade_room: int = 1


## Pokój Siedziby, w którym leży rzecz (LampGate.room_at): jej cień rysują tylko lampy, które tam zaglądają.
func set_shade_room(layer: int) -> void:
	if layer != _shade_room:
		_shade_room = layer
		_apply_layers()


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	# skip_bounds: np. odchylone klapy kartonu - widać je, ale nie powiększają hitboxa.
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and not node.has_meta("skip_bounds"):
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)


## Transformacja węzła potomnego względem tego ciała (bez zależności od global_transform).
func _transform_to_self(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != self and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


func _build_placeholder() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	add_child(shape)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	box_mesh.material = _material
	mesh_instance.mesh = box_mesh
	add_child(mesh_instance)
	_add_labels()


func _add_labels() -> void:
	if label_text != "":
		for side in [1.0, -1.0]:
			# Dopasowany do ścianki (80 % szerokości, 35 % wysokości) - nie wystaje poza nią.
			var label: Label3D = TextFit.make(label_text, size.x * 0.8, size.y * 0.35, Color(0.1, 0.1, 0.1))
			label.position = Vector3(0, 0, side * (size.z * 0.5 + 0.005))
			label.rotation.y = 0.0 if side > 0.0 else PI
			add_child(label)
