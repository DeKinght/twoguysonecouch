class_name Grabber
extends Node3D
## Chwytanie przedmiotów (strona gracza). Dziecko Camera3D.
##
## Grabber tylko CELUJE i zgłasza przedmiotowi: "trzymam Cię w tym punkcie,
## cel jest tu". Siłę sprężyny liczy host w Grabbable (parametry poniżej są
## czytane z kopii tej postaci na hoście, więc muszą być takie same u wszystkich).
## Chwyt podtrzymuje ciężar (swoją część), a sprężyna tylko dociąga do celu - całość
## ograniczona `max_force`: do ~50 kg w pojedynkę, lodówka 75 kg we dwóch. Ciężkie noszenie
## męczy (Player.stamina) - wyczerpany gracz upuszcza ciężar.

signal target_changed(item: Grabbable)
signal grab_started(item: Grabbable)
signal grab_ended(item: Grabbable)

@export_group("Zasięg")
@export var reach: float = 3.0
@export var min_hold_distance: float = 1.0
@export var max_hold_distance: float = 2.5
@export var scroll_step: float = 0.15
## Jeśli przedmiot oddali się od celu bardziej niż tyle (np. utknął za ścianą) - puszczamy.
@export var max_stretch: float = 2.0

@export_group("Siła chwytu")
@export var stiffness: float = 250.0   ## sztywność sprężyny [N/m]
@export var damping: float = 35.0      ## tłumienie [N*s/m] - mniej = bardziej chwiejnie
@export var max_force: float = 500.0   ## maks. siła jednego gracza [N] (ok. 50 kg w górę)

@export_group("Obciążenie gracza")
@export var heavy_mass: float = 80.0       ## masa, przy której gracz zwalnia do minimum
@export var min_speed_factor: float = 0.25
## Masa [kg] (na osobę), przy której gracz rozpędza się i hamuje 2x wolniej.
@export var inertia_mass: float = 50.0

@export_group("Szarpanie gracza")
## Masa [kg] (na osobę), od której przedmiot ciągnie gracza z pełną siłą; lżejsze - proporcjonalnie słabiej.
@export var pull_full_mass: float = 40.0
## Luz [m]: tyle przedmiot może odstawać od rąk, zanim zacznie ciągnąć.
@export var pull_deadzone: float = 0.25

@export_group("Rzut")
@export var throw_charge: float = 0.8      ## tyle sekund trwa pełny zamach
@export var throw_impulse: float = 240.0   ## pełny rzut jednego gracza [N*s] (25 kg -> 9,5 m/s)
@export var throw_max_speed: float = 9.5
## Kondycja za pełny zamach rzeczą 40 kg (lżejsze proporcjonalnie taniej).
@export var throw_tire: float = 0.18

@export_group("Obracanie")
## Moment obrotowy jednego gracza [N*m]: krzesło obraca się od ręki, szafa powoli, we dwóch szybciej.
@export var turn_torque: float = 110.0
@export var turn_sensitivity: float = 1.6
const FEET: float = 0.25                   ## tyle od osi gracza rzecz jest jeszcze pod jego nogami [m]
const UNDER_GAP: float = 0.35              ## i najwyżej tyle niżej od stóp
const UNDERFOOT_PULL: float = 0.5
const TURN_WHEEL: float = PI / 12.0        ## kółko przy wciśniętym R: przechył na bok
const TURN_LEAD: float = 1.0               ## cel wyprzedza rzecz najwyżej o tyle [rad] (gdy się zaklinuje)

var held: Grabbable = null
var _gripping: bool = false          ## coś trzyma (`held` usunięte z gry porównuje się już jak null)
## Zamach 0..1, -1 = nie zamachuje się.
var charge: float = -1.0
var looked_at: Grabbable = null
var arc: ThrowArc = null
## Ustawienie trzymanej rzeczy względem gracza (po użyciu R); do pierwszego obrotu rzecz wisi luźno.
var _turn: Quaternion = Quaternion.IDENTITY
var _turned: bool = false
const BOTH_WINDOW: float = 0.12       ## tyle może dzielić puszczenie obu przycisków przy rzucie [s]
const REGRIP_WINDOW: float = 0.45     ## tyle jest czasu, by po odwołaniu zamachu znów złapać [s]
var _loose_t: float = -1.0            ## ile trwa puszczony chwyt w zamachu, -1 = trzyma

## Leżący kumpel: na kogo patrzymy / kogo ciągniemy, za jaką część ciała.
var looked_player: Player = null
var dragged: Player = null
## To samo dla leżącego przechodnia (Pedestrian) - ciągnie się go tak samo jak kumpla.
var looked_ped: Pedestrian = null
var dragged_ped: Pedestrian = null
## Ile kilogramów "czuje" ciągnący leżącego kumpla (spowolnienie, bezwładność, szarpanie).
const DRAG_MASS: float = 35.0
## Puszczamy kumpla, gdy jego ręka/noga odjedzie od celu dalej niż tyle [m] (jego kopia jest z sieci).
const DRAG_MAX_STRETCH: float = 3.0
## Siła ciągnięcia leżącego [N] (jak dawny chwyt - mocniej rzucałoby ragdollem).
const DRAG_FORCE: float = 350.0
var _look_part: String = ""
var _drag_part: String = ""

var _look_hit_position: Vector3
## Stojąca rzecz w ogrodzie (GardenProps), na którą patrzymy / którą właśnie łapiemy (host
## zamienia ją w przedmiot - czekamy chwilę na węzeł).
var _look_props: GardenProps = null
var _look_prop: int = -1
var _take_props: GardenProps = null
var _take_prop: int = -1
var _take_hit: Vector3
var _take_wait: float = 0.0
var _local_point: Vector3
var _hold_distance: float = 1.5
var _last_holder_count: int = 0

@onready var camera: Camera3D = get_parent() as Camera3D


func _ready() -> void:
	# Kopie cudzych postaci (na hoście i u innych klientów) nie celują ani nie łapią.
	var local: bool = owner == null or owner.is_multiplayer_authority()
	set_physics_process(local)
	set_process_unhandled_input(local)


func _unhandled_input(event: InputEvent) -> void:
	if held == null and not is_dragging():
		return
	if event is InputEventMouseButton and event.pressed:
		if is_turning() and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_add_turn(Quaternion(-camera.global_basis.z, TURN_WHEEL if event.button_index == MOUSE_BUTTON_WHEEL_UP else -TURN_WHEEL))
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_hold_distance = minf(_hold_distance + scroll_step, max_hold_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_hold_distance = maxf(_hold_distance - scroll_step, min_hold_distance)


func _physics_process(_delta: float) -> void:
	if Settings.input_blocked():
		release()
		return
	var player := owner as Player
	if player != null and player.is_down():
		return  # leżący gracz niczego nie łapie (przewrócenie samo puszcza przedmiot)
	if player != null and player.vehicle != null:
		release()  # w aucie się nie nosi
		looked_at = null
		return

	if is_dragging():
		_update_drag()
		return
	if player != null and (player.minigame != null or (player.gear != null and player.gear.in_hand())
			or (player.builder != null and player.builder.active())):
		release()  # w ręku jest sprzęt albo gra, albo pod celownikiem mebel do postawienia
		looked_at = null
		looked_player = null
		looked_ped = null
		return

	if held == null:
		if _gripping:
			release()  # trzymana rzecz przestała istnieć (u gości znika od razu): koniec zamachu i podglądu rzutu
		if _take_prop >= 0:
			_wait_take(_delta)
			return
		_update_look_target()
		if player != null and player.cuffed:
			return
		if _gloves_fumble(player, _delta):
			return
		if Input.is_action_just_pressed("grab"):
			if looked_at != null:
				_begin_grab(looked_at, _look_hit_position)
			elif looked_player != null:
				_begin_drag(looked_player, _look_part, _look_hit_position)
			elif looked_ped != null:
				_begin_drag_ped(looked_ped, _look_part, _look_hit_position)
			elif _look_prop >= 0 and is_instance_valid(_look_props):
				_take_props = _look_props
				_take_prop = _look_prop
				_take_hit = _look_hit_position
				_take_wait = 1.0
				_look_props.request_take(_look_prop)
		return

	if not is_instance_valid(held) or held._destroyed or not _still_gripping(_delta):
		release()
		return

	_check_partner_release(player)
	if _update_throw(_delta):
		return
	var point_world: Vector3 = held.to_global(_local_point)
	var target: Vector3 = _hold_target()
	if player != null and _stands_on(held, player.global_position):
		target = point_world + Vector3.DOWN * UNDERFOOT_PULL
	if (target - point_world).length() > max_stretch * (player.gear.stretch_mult() if player != null else 1.0):
		release()
		return
	held.request_update_hold(target, _turn_target(), player.ride_van if player != null else null)
	_update_arc()


## Grube rękawice: drobiazg łapie się z opóźnieniem. Zwraca, czy właśnie po niego sięga.
var _fumble: float = -1.0


func _gloves_fumble(player: Player, delta: float) -> bool:
	if player == null or not player.gear.wears("rekawice"):
		return false
	if Input.is_action_just_pressed("grab") and looked_at != null and looked_at.mass < GearHands.GLOVE_SMALL:
		_fumble = GearHands.GLOVE_DELAY
	if _fumble < 0.0:
		return false
	_fumble -= delta
	if not Input.is_action_pressed("grab") or looked_at == null:
		_fumble = -1.0
	elif _fumble < 0.0:
		_begin_grab(looked_at, _look_hit_position)
	return true


## Złapana stojąca rzecz z ogrodu: czekamy, aż host zamieni ją w przedmiot, i wtedy chwyt.
func _wait_take(delta: float) -> void:
	_take_wait -= delta
	if not Input.is_action_pressed("grab") or _take_wait <= 0.0 or not is_instance_valid(_take_props):
		_take_prop = -1
		return
	var item: Grabbable = _take_props.item_of(_take_prop)
	if item != null:
		_take_prop = -1
		_begin_grab(item, _take_hit)


## Puszczenie chwytu w zamachu: jeśli zaraz puści się też rzut, to rzut (ręce puszczają oba naraz), a jeśli nie,
## zamach jest odwołany i rzecz zostaje w rękach, o ile chwyt szybko wróci.
func _still_gripping(delta: float) -> bool:
	if Input.is_action_pressed("grab"):
		_loose_t = -1.0
		return true
	if charge >= 0.0 and _loose_t < 0.0:
		_loose_t = 0.0
	if _loose_t < 0.0:
		return false
	_loose_t += delta
	if charge >= 0.0 and _loose_t > BOTH_WINDOW and Input.is_action_pressed("throw"):
		charge = -1.0
		held.request_windup(false)
	return _loose_t < REGRIP_WINDOW


## Przytrzymany klawisz rzutu = zamach, puszczony = rzut. Zwraca, czy rzecz właśnie poleciała.
func _update_throw(delta: float) -> bool:
	if Input.is_action_pressed("throw"):
		if Input.is_action_just_pressed("throw"):
			held.request_windup(true)
		if charge >= 0.0 or Input.is_action_just_pressed("throw"):
			charge = minf(maxf(charge, 0.0) + delta / throw_charge, 1.0)
		return false
	if charge < 0.0:
		return false
	var power: float = maxf(charge, 0.15)
	var item := held
	held = null
	_gripping = false
	charge = -1.0
	_hide_arc()
	item.request_throw(_throw_dir(), power)
	var player := owner as Player
	if player != null:
		player.tire(throw_tire * power * clampf(item.mass / float(maxi(item.holder_count, 1)) / 40.0, 0.1, 1.0))
	grab_ended.emit(item)
	return true


func _throw_dir() -> Vector3:
	return (-global_basis.z + Vector3.UP * 0.22).normalized()


## Podgląd toru; gdy kumpel też się zamachuje, liczymy jego siłę jak swoją.
func _update_arc() -> void:
	if charge < 0.0:
		_hide_arc()
		return
	if arc == null:
		arc = ThrowArc.new()
		add_child(arc)
	var crew: int = maxi(held.winding, 1)
	var speed: float = minf(throw_impulse * maxf(charge, 0.15) * crew / held.mass, throw_max_speed)
	var skip: Array[RID] = [held.get_rid()]
	if owner is CollisionObject3D:
		skip.append((owner as CollisionObject3D).get_rid())
	arc.show_throw(held, _throw_dir() * speed, skip)


func _hide_arc() -> void:
	if arc != null:
		arc.visible = false


## Kumpel trzymający z nami tę samą rzecz właśnie bierze zamach.
func partner_winding() -> bool:
	return held != null and is_instance_valid(held) and held.winding > (1 if charge >= 0.0 else 0)


# --- Obracanie trzymanej rzeczy (PPM + mysz) ----------------------------------------------------

func is_turning() -> bool:
	return held != null and is_instance_valid(held) and charge < 0.0 and Input.is_action_pressed("rotate")


## Ruch myszy obraca rzecz, jakby się pchało jej przednią ścianę. Zwraca, czy mysz została zużyta.
func turn_held(relative: Vector2, sens: float) -> bool:
	if not is_turning():
		return false
	var k: float = sens * turn_sensitivity * ((owner as Player).gear.turn_mult() if owner is Player else 1.0)
	_add_turn(Quaternion(Vector3.UP, relative.x * k) * Quaternion(camera.global_basis.x.normalized(), relative.y * k))
	return true


func _facing() -> Quaternion:
	return (owner as Node3D).global_basis.get_rotation_quaternion() if owner is Node3D else Quaternion.IDENTITY


func _add_turn(by: Quaternion) -> void:
	if not _turned:
		_turned = true
		_turn = _facing().inverse() * held.global_basis.get_rotation_quaternion()
	_turn = (_facing().inverse() * by * _facing() * _turn).normalized()


## Cel obrotu dla hosta; same zera = rzecz wisi luźno.
func _turn_target() -> Quaternion:
	if not _turned:
		return Grabbable.LOOSE
	var want: Quaternion = _facing() * _turn
	var now: Quaternion = held.global_basis.get_rotation_quaternion()
	var gap: float = now.angle_to(want)
	if gap > TURN_LEAD:
		want = now.slerp(want, TURN_LEAD / gap)
		_turn = (_facing().inverse() * want).normalized()
	return want


func release() -> void:
	charge = -1.0
	_hide_arc()
	dragged = null
	dragged_ped = null
	if not _gripping:
		return
	_gripping = false
	var item := held
	held = null
	if is_instance_valid(item) and not item._destroyed:
		item.request_end_hold()
	grab_ended.emit(item)


## Mnożnik prędkości ruchu gracza (1.0 = bez obciążenia).
## Masa dzieli się na wszystkich trzymających (holder_count jest replikowany z hosta).
## Masa przedmiotu przypadająca na tego gracza [kg] (0, gdy nic nie trzyma).
func mass_share() -> float:
	if is_dragging():
		return DRAG_MASS
	if held == null or not is_instance_valid(held):
		return 0.0
	return held.carry_mass() / float(maxi(1, held.holder_count)) / _belt_help()


## Pas zdejmuje część ciężaru z pleców.
func _belt_help() -> float:
	var player := owner as Player
	return maxf(player.gear.force_mult(), 1.0) if player != null and player.gear != null else 1.0


## Kumpel puścił wspólnie niesiony mebel, a sami go nie utrzymamy - zachwianie w jego stronę.
func _check_partner_release(player: Player) -> void:
	var count: int = held.holder_count
	if player != null and count < _last_holder_count and count >= 1 \
			and held.carry_mass() * 9.8 / float(count) > max_force * _belt_help() * 1.05:
		player.stumble(held.global_position - player.global_position)
	_last_holder_count = count


func get_speed_factor() -> float:
	var share: float = mass_share()
	if share <= 0.0:
		return 1.0
	return clampf(1.0 - share / heavy_mass, min_speed_factor, 1.0)


## Mnożnik przyspieszenia i hamowania gracza (1.0 = bez obciążenia) - ciężar = ociężałość.
func get_inertia_factor() -> float:
	var share: float = mass_share()
	return 1.0 / (1.0 + share / inertia_mass)


## Pozioma siła [N], z jaką trzymany przedmiot ciągnie gracza (reakcja sprężyny chwytu).
## Liczona lokalnie z pozycji przedmiotu (u klienta - z sieci), więc bez dodatkowych RPC.
## Przedmiot zwisający ze schodów, zaklinowany albo szarpany przez kumpla ciągnie nas za sobą.
func get_pull_force() -> Vector3:
	var grip_point: Vector3
	if is_dragging():
		var part_body: RigidBody3D = _drag_body()
		if part_body == null:
			return Vector3.ZERO
		grip_point = part_body.to_global(_local_point)
	elif held != null and is_instance_valid(held):
		grip_point = held.to_global(_local_point)
	else:
		return Vector3.ZERO
	var player := owner as Player
	var stretch: Vector3 = grip_point - _hold_target()
	# Przy stałym marszu przedmiot zawsze zostaje trochę z tyłu (tłumienie sprężyny liczy się
	# od prędkości bezwzględnej) - ten "normalny" odstęp odejmujemy, żeby nie hamował.
	if player != null:
		stretch += player.velocity * (damping / stiffness)
	stretch.y = 0.0
	var excess: float = stretch.length() - pull_deadzone
	if excess <= 0.0:
		return Vector3.ZERO
	var weight: float = clampf(mass_share() / pull_full_mass, 0.0, 1.0)
	return stretch.normalized() * minf(excess * stiffness, max_force) * weight


## Trzyma przedmiot albo ciągnie kumpla (bez sprintu, animacja noszenia).
func is_holding() -> bool:
	return held != null or is_dragging()


func is_dragging() -> bool:
	return dragged != null or dragged_ped != null


func _hold_target() -> Vector3:
	return global_position + (-global_basis.z) * (_hold_distance - 0.4 * maxf(charge, 0.0))   # zamach cofa ręce


## Nikt nie podniesie tego, na czym sam stoi - na pudełku ciągniętym w górę pod własnymi nogami latało się na kilka metrów.
func _stands_on(item: Grabbable, feet: Vector3) -> bool:
	if feet.y < item.global_position.y:
		return false
	var half: Vector3 = item.size * 0.5
	var gap: Vector3 = feet - item.to_global(item.to_local(feet).clamp(-half, half))
	return Vector2(gap.x, gap.z).length() < FEET and absf(gap.y) < UNDER_GAP


## Wyczerpany gracz nie podniesie ciężaru (lekkie rzeczy - tak).
func _too_tired(share: float) -> bool:
	var player := owner as Player
	return player != null and not player.can_lift(share)


func _begin_grab(item: Grabbable, hit_position: Vector3) -> void:
	if item.gear != null and item.gear.drying():
		get_tree().call_group("hud", "show_alert", "Klej schnie, jeszcze %d s" % ceili(item.gear.dry_until - GearState.now()), "CartoonYellow")
		return
	if _too_tired(item.carry_mass() / float(item.holder_count + 1)):
		return
	held = item
	_gripping = true
	charge = -1.0
	_loose_t = -1.0
	_turned = false
	_local_point = item.to_local(hit_position)
	_hold_distance = clampf(
		camera.global_position.distance_to(hit_position), min_hold_distance, max_hold_distance
	)
	_last_holder_count = 0
	item.request_begin_hold(_local_point, _hold_target())
	grab_started.emit(item)


func _update_look_target() -> void:
	var from: Vector3 = camera.global_position
	var to: Vector3 = from + (-camera.global_basis.z) * reach
	# Świat, przedmioty, ragdolle i rzeczy w ogrodach (śmietniki, grille, meble ogrodowe).
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | Ragdoll.RAGDOLL_LAYER | GardenProps.PROP_LAYER \
			| Grabbable.CARRIED_LAYER)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	var found: Grabbable = null
	looked_player = null
	looked_ped = null
	_look_prop = -1
	if not hit.is_empty():
		found = hit["collider"] as Grabbable
		_look_hit_position = hit["position"]
		var collider := hit["collider"] as Node
		if found == null and collider != null and collider.has_meta("garden_props"):
			_look_props = collider.get_meta("garden_props") as GardenProps
			if is_instance_valid(_look_props):
				_look_prop = _look_props.prop_at(_look_hit_position)
		var part_body := hit["collider"] as RigidBody3D
		if found == null and part_body != null and part_body.has_meta("ragdoll"):
			var rag := part_body.get_meta("ragdoll") as Ragdoll
			var who := rag.character as Player if rag != null else null
			if who != null and who != owner and who.is_down():
				looked_player = who
				_look_part = part_body.get_meta("ragdoll_part")
			var ped := rag.character as Pedestrian if rag != null else null
			if ped != null and ped.is_down() and rag.is_simulating():
				looked_ped = ped
				_look_part = part_body.get_meta("ragdoll_part")

	var dir: Vector3 = -camera.global_basis.z
	var inside: Grabbable = Storage.item_on_ray(get_tree(), from, dir, reach)     # drobiazg w otwartej szufladzie
	if inside != null and (hit.is_empty() or found == null or found.stowed != null or found.get_node_or_null("Storage") != null \
			or from.distance_to(inside.global_position) < from.distance_to(hit["position"]) + 0.55):
		if hit.is_empty() or from.distance_to(inside.global_position) < from.distance_to(hit["position"]) + 0.7:
			found = inside
			_look_hit_position = inside.global_position
	if found != looked_at:
		looked_at = found
		target_changed.emit(looked_at)


# --- Ciągnięcie leżącego kumpla -----------------------------------------------------

func _drag_body() -> RigidBody3D:
	var rag: Ragdoll = null
	if dragged_ped != null:
		rag = dragged_ped.ragdoll if is_instance_valid(dragged_ped) else null
	elif dragged != null and is_instance_valid(dragged):
		rag = dragged.get_ragdoll()
	return rag.body(_drag_part) if rag != null else null


func _begin_drag(who: Player, part: String, hit_position: Vector3) -> void:
	var part_body: RigidBody3D = who.get_ragdoll().body(part) if who.get_ragdoll() != null else null
	if part_body == null or _too_tired(DRAG_MASS):
		return
	dragged = who
	_drag_part = part
	_local_point = part_body.to_local(hit_position)
	_hold_distance = clampf(camera.global_position.distance_to(hit_position), min_hold_distance, max_hold_distance)
	looked_player = null


func _begin_drag_ped(ped: Pedestrian, part: String, hit_position: Vector3) -> void:
	var part_body: RigidBody3D = ped.ragdoll.body(part)
	if part_body == null or PedestrianManager.instance == null or _too_tired(DRAG_MASS):
		return
	dragged_ped = ped
	_drag_part = part
	_local_point = part_body.to_local(hit_position)
	_hold_distance = clampf(camera.global_position.distance_to(hit_position), min_hold_distance, max_hold_distance)
	looked_ped = null


## Co klatkę: cel ręki leci do właściciela ciągniętej postaci (tam liczy się jego ragdoll).
func _update_drag() -> void:
	var part_body: RigidBody3D = _drag_body()
	var down: bool = part_body != null and (dragged_ped.is_down() if dragged_ped != null else dragged.is_down())
	if not Input.is_action_pressed("grab") or part_body == null or not down:
		release()
		return
	var target: Vector3 = _hold_target()
	if (target - part_body.to_global(_local_point)).length() > DRAG_MAX_STRETCH:
		release()
		return
	if dragged_ped != null:
		if PedestrianManager.instance == null:
			release()
			return
		PedestrianManager.instance.request_drag(dragged_ped, _drag_part, _local_point, target, stiffness, damping, DRAG_FORCE)
	else:
		dragged.request_drag(_drag_part, _local_point, target, stiffness, damping, DRAG_FORCE)
