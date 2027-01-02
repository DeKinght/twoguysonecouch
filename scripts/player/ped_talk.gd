class_name PedTalk
extends Node
## Zagadywanie przechodniów (własna postać): patrzysz na przechodnia, E = zagadaj, przytrzymane E = koło
## z wyborem (komplement, obelga, przeprosiny...). Co odpowie - PedSocial na hoście.

const REACH: float = 2.9
## Jak daleko od osi patrzenia może być środek postaci [m].
const AIM: float = 0.42
const HOLD: float = 0.22
const OPTIONS: Array[Dictionary] = [
	{"id": "talk", "name": "Chat", "fx": ""},
	{"id": "compliment", "name": "Compliment", "fx": ""},
	{"id": "coins", "name": "Beg", "fx": ""},
	{"id": "insult", "name": "Insult", "fx": ""},
	{"id": "scare", "name": "Scare", "fx": ""},
	{"id": "sorry", "name": "Apologize", "fx": ""},
]
## Żul sam prosi, więc można mu dać.
const OPTIONS_ZUL: Array[Dictionary] = [{"id": "give", "name": "Give $5", "fx": ""}]
## Gliniarz bierze do łapy.
const OPTIONS_COP: Array[Dictionary] = [{"id": "bribe", "name": "Slip him $10", "fx": ""}]

var player: Player
var target: Pedestrian = null
var _press: Pedestrian = null   ## na kim wciśnięto E
var _held: float = 0.0
var _wheel: EmoteWheel


func _ready() -> void:
	var hud: Node = player.get_node_or_null("HUD")
	if player.is_local and hud != null:
		_wheel = EmoteWheel.new()
		_wheel.items = OPTIONS
		_wheel.title = "Talk"
		hud.add_child(_wheel)


func wheel_open() -> bool:
	return _wheel != null and _wheel.visible


func handle_mouse(relative: Vector2) -> bool:
	if not wheel_open():
		return false
	_wheel.aim(relative)
	return true


## Przechodzień na celowniku (stojący, blisko, nie za ścianą) - do podpowiedzi i E.
func find_target() -> Pedestrian:
	target = null
	var m: PedestrianManager = PedestrianManager.instance
	if m == null or m.social == null:
		return null
	var from: Vector3 = player.camera.global_position
	var dir: Vector3 = -player.camera.global_basis.z
	var best: float = REACH
	for ped: Pedestrian in m.peds.values():
		if not ped.is_standing():
			continue
		var h: float = ped.head_height()
		var to: Vector3 = ped.global_position + Vector3.UP * h * 0.6 - from
		if to.length() > REACH + 0.6:
			continue
		var along: float = to.dot(dir)
		if along <= 0.0 or along >= best:
			continue
		var off: Vector3 = to - dir * along
		if Vector2(off.x, off.z).length() < AIM and absf(off.y) < h * 0.5:
			best = along
			target = ped
	if target != null:
		var q := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3.UP * target.head_height() * 0.8, 1)
		if not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			target = null
	return target


func hint() -> String:
	var key: String = Settings.event_text("interact")
	if target.id >= HomeOwner.ID_BASE:
		return "hold [%s]: excuse (%d s)" % [key, ceili(_asking(target).timer)] if _asking(target) != null else ""
	if _witness(target):
		return "hold [%s]: sweet-talk the witness" % key
	if target.crew:
		return "[%s]  Talk to the competition" % key
	if _is_client(target):
		return "[%s]  Talk to the client (they won't watch the others)" % key
	return "[%s]  Chat   •   hold [%s]: more" % [key, key]


## Wciśnięto E (Player._on_interact) - puszczone szybko to "zagadaj", przytrzymane otwiera koło.
func press() -> void:
	_press = target
	_held = 0.0
	if _press.id >= HomeOwner.ID_BASE:
		if _asking(_press) == null:
			_press = null
		elif _wheel != null:
			_wheel.items.assign(HeistCatalog.EXCUSES.keys().map(func(id: String) -> Dictionary: return {"id": id, "name": HeistCatalog.EXCUSES[id], "fx": ""}))
			_wheel.title = "Excuse"
			_wheel.open()
		return
	if _witness(_press):
		if _wheel != null:
			_wheel.items = HeistStreet.options()
			_wheel.title = "Witness"
			_wheel.open()
		return
	if _wheel != null:
		_wheel.items = OPTIONS
		if _press.variant == ClientLines.ZUL:
			_wheel.items = OPTIONS + OPTIONS_ZUL
		elif _press.cop != null:
			_wheel.items = OPTIONS + OPTIONS_COP
		_wheel.title = "Talk"
	if not _is_client(target):
		PedestrianManager.instance.social.request_talk(target, "wait")  # przystaje, zanim wybiorę


## Domownik, który właśnie czeka na wymówkę (włamanie), albo null.
static func _asking(ped: Pedestrian) -> HomeOwner:
	if HeistSession.live != null:
		for o: HomeOwner in HeistSession.live.owners:
			if o.ped_id == ped.id and o.state == HomeOwner.ASK:
				return o
	return null


## Przechodzień, który właśnie podejrzewa włamanie (HeistStreet).
static func _witness(ped: Pedestrian) -> bool:
	return HeistSession.live != null and HeistSession.live.street.handles(ped.id)


## Klient zlecenia albo konkurencja (persistent zna tylko host - u reszty poznajemy ich po id).
static func _is_client(ped: Pedestrian) -> bool:
	return ped.id >= JobClient.ID_BASE


func local_update(delta: float, steady: bool) -> void:
	if _press == null:
		return
	if not is_instance_valid(_press) or not steady or Settings.input_blocked() \
			or player.global_position.distance_to(_press.global_position) > REACH + 1.2:
		_cancel()
		return
	_held += delta
	if Input.is_action_pressed("interact") and not (wheel_open() and Input.is_action_just_pressed("grab")):
		if _held >= HOLD and not wheel_open() and not _is_client(_press) and _wheel != null:
			_wheel.open()
		return
	var what: String = _wheel.selected_id() if wheel_open() else "talk"
	var ped: Pedestrian = _press
	_cancel()
	if what != "" and PedestrianManager.instance != null:
		PedestrianManager.instance.social.request_talk(ped, what)


func _cancel() -> void:
	_press = null
	if wheel_open():
		_wheel.close()
