class_name HouseGuest
extends FrozenWorker
## Postać, która została w domu po właścicielach (willa i następne): kto z listy `kinds` - z numeru zlecenia, animacje na zmianę z `clips`.
## Przód = -Z, stopy w (0, 0, 0); z `sit` = siedzi, a (0, 0, 0) to siedzisko. Bez kolizji; rusza się tylko, gdy ktoś jest blisko.
## Rozmowa to zabawka (HouseToy) obok. Publiczność (`crowd`) reaguje na tablicę CueSign: płacze, klaszcze, wzdycha, chrapie.

const FAR: float = 26.0

@export var kinds: PackedInt32Array = [0]           ## numery z Pedestrian.VARIANTS
@export var clips: PackedStringArray = ["Idle_3"]
@export var hold: float = 4.0                        ## tyle trwa jeden gest [s]
@export var pace: float = 1.0
@export var sit: bool = false
@export var crowd: bool = false
@export var holds: PackedVector3Array = []           ## gdzie lewa i prawa dłoń trzymają nieruchomą rzecz obok (jego układ), np. blendę

var _anim: AnimationPlayer
var _model: Node3D
var face: GuestFace
var _floor: float = 0.0
var _act: String = ""                     ## na co właśnie reaguje
var _t: float = 0.0
var _left: float = 0.0
var _step: int = 0
## Biodra nad siedziskiem [m]: zwykle 0.09, a moherowa siedzi na grubym płaszczu, z którego wystają tylko botki.
const SEAT_LIFT: Dictionary = {20: 0.13}

var _kind: int = 0
var _hands: GuestHands
var _holder: Node3D                       ## ruchoma rzecz w dłoniach (GuestHands.holder), np. tabliczki mediatora


func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, String(name)])
	_kind = _cast(kinds[rng.randi() % kinds.size()])
	_passerby(_kind, rng.randi() % 1000, "Idle_3", 1.0)
	_model = get_child(get_child_count() - 1)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	face = GuestFace.join(self, _model, _anim, clips)
	_left = 0.0
	if crowd:
		face.base = GuestFace.MOURNING
		add_to_group("crowd")
	if sit:
		var sk: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
		sk.add_child(SitPose.new())
		for b in sk.get_bone_count():
			if sk.get_bone_name(b).ends_with("Hips"):
				_model.position.y = float(SEAT_LIFT.get(_kind, 0.09)) - sk.get_bone_global_rest(b).origin.y * Pedestrian.SCALE
	_floor = _model.position.y
	if holds.size() == 2:
		_holder = self
	if _holder != null or SelfiePhone.CALL in clips:
		_hands = GuestHands.attach(_model, _kind, _holder)


## Kto naprawdę siedzi w domu: babcia to jedna z dwóch.
func _cast(v: int) -> int:
	return granny(self, key) if v in Pedestrian.GRANNIES else v


## Która babcia siedzi w domu: nie ta sama, co klientka, a gdy klientem jest ktoś inny - losowa na całe zlecenie.
static func granny(at: Node, roll: int) -> int:
	var session := at.get_tree().get_first_node_in_group("job")
	var job: Dictionary = session.get("job") if session != null else {}
	if job.has("client") and int(job["client"].get("variant", 0)) in Pedestrian.GRANNIES:
		return Pedestrian.GRANNIES[1 - Pedestrian.GRANNIES.find(int(job["client"]["variant"]))]
	return Pedestrian.granny(hash([roll, job.get("id", "")]))


## Od teraz trzyma w dłoniach `what` (ma grip(i) jak GuestHands.holder).
func give(what: Node3D) -> void:
	_holder = what
	if is_instance_valid(_hands):
		_hands.holder = what
	elif _model != null:
		_hands = GuestHands.attach(_model, _kind, what)


## Miejsca z `holds` (GuestHands.holder).
func grip(i: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, holds[i])


## Nocne włamanie (JobHouse.night): postać znika razem z zabawką do pogadania.
func night() -> void:
	for toy: HouseToy in get_parent().find_children("*", "HouseToy", false, false):
		var d: Vector3 = toy.global_position - global_position
		if Vector2(d.x, d.z).length() < 0.7 and absf(d.y) < 1.6:
			toy.queue_free()
	queue_free()


func _process(delta: float) -> void:
	if _anim == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var near: bool = cam != null and cam.global_position.distance_to(global_position) < FAR
	_anim.active = near
	if not near:
		return
	if _act != "":
		_react(delta)
		return
	_left -= delta
	if _left <= 0.0:
		_next()


func _next() -> void:
	if clips.size() > 1:
		_step = (_step + 1 + randi() % (clips.size() - 1)) % clips.size()
	var clip: String = clips[_step]
	if not _anim.has_animation(clip):
		clip = "Idle_3"
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, 0.25, pace)
	_left = hold * randf_range(0.7, 1.4) if clips.size() > 1 else INF


## Tablica mówi, co czuć: "cry", "clap", "gasp", "laugh" albo "snore".
func cue(what: String) -> void:
	_act = what
	_t = -randf_range(0.0, 0.35)              # nie wszyscy naraz
	if _anim == null:
		return
	face.act = what
	var clip: String = {"clap": "Talk_with_Hands_Open", "gasp": "Listening_Gesture", "laugh": "Talk_Passionately"}.get(what, "Idle_3")
	if _anim.has_animation(clip):
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_anim.play(clip, 0.15, 2.6 if what == "clap" else 1.0)


func _react(delta: float) -> void:
	_t += delta
	var t: float = maxf(_t, 0.0)
	var k: float = clampf(t * 4.0, 0.0, 1.0) * clampf((CueSign.HOLD - t) * 2.0, 0.0, 1.0)
	var up: float = 0.0
	var lean := Vector2.ZERO                  # x = do przodu, y = na bok
	match _act:
		"cry":
			lean.x = 0.34
			up = 0.012 * sin(t * 23.0)
		"clap":
			up = 0.03 * absf(sin(t * 9.0))
		"gasp":
			lean.x = -0.20
			up = 0.16 * maxf(sin(minf(t * 5.0, PI)), 0.0)
		"laugh":
			lean.x = -0.10 + 0.08 * sin(t * 14.0)
			up = 0.03 * absf(sin(t * 14.0))
		"snore":
			lean = Vector2(0.16 + 0.05 * sin(t * 2.2), 0.30)
	_model.position.y = _floor + up * k
	_model.rotation = Vector3(lean.x * k, PI, lean.y * k)
	if _t >= CueSign.HOLD:
		_act = ""
		face.act = ""
		_left = 0.0
		_model.position.y = _floor
		_model.rotation = Vector3(0, PI, 0)
