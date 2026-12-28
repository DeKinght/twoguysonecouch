class_name CatMeeting
extends Area3D
## Narada kotów na zapleczu sklepu zoologicznego: gdy nikt nie patrzy, rozprawiają nad mapą osiedla (głowy, dymki z „planem”).
## Zauważony gracz: jeden kot milknie, potem wszystkie naraz gapią się na niego i udają zwykłe koty. [użyj] = podsłuchaj.
## Tułowia stoją w domu, tu są same głowy: `seats` = szyje, `yaws` = dokąd siedzą przodem [stopnie], przód głowy = +Z.

const NEAR: float = 5.5
const NOTICE: float = 1.1                 ## tyle trwa, zanim się zorientują
const PLAN: Array = ["…phase two, the couch…", "…the human knows nothing…", "…the can is NOT negotiable…", "…the laser is a psychological weapon…", "…at dawn. So, two in the afternoon…", "…the vacuum cleaner must go…", "…is the dog with us?…", "…we vote by paw…"]
const SAY: Array = ["\"…meow?\" Very unconvincing.", "Minutes of the meeting, 14 items. Every one of them says \"nap.\"", "They went quiet. The gray one wrote down your name.", "Your house is marked on the map. And your fridge.", "They served you milk. It's a bribe.", "\"Phase 3, we keep the human. It opens the cans.\""]

@export var heads: Array[PackedScene]
@export var seats: PackedVector3Array
@export var yaws: PackedFloat32Array

var caught: bool = false                  ## patrzą na gracza i udają koty
var _heads: Array[Node3D] = []
var _label: Label3D
var _seen: float = 0.0
var _gone: float = 0.0
var _t: float = 0.0
var _talk: float = 0.0
var _who: int = 0
var _busy: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var mid := Vector3.ZERO
	for i in seats.size():
		mid += seats[i] / seats.size()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 0.75, 1.5)
	cs.shape = box
	cs.position = mid - Vector3.UP * 0.05
	add_child(cs)
	for i in seats.size():
		var h: Node3D = heads[i % heads.size()].instantiate()
		add_child(h)
		WalkinShell.dress(h)
		h.position = seats[i]
		h.rotation.y = deg_to_rad(yaws[i])
		for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 22.0
		_heads.append(h)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.0021
	_label.outline_size = 14
	_label.visibility_range_end = 9.0
	add_child(_label)


func interact_text() -> String:
	return "" if _busy > 0.0 else "Eavesdrop on the meeting"


func interact() -> void:
	_busy = 2.4
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/items/pisk.wav")
	a.pitch_scale = 0.62
	a.max_distance = 12.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	get_tree().call_group("hud", "show_alert", SAY[randi() % SAY.size()], "CartoonPanel")
	get_tree().call_group("live", "react", "toy")


func _process(delta: float) -> void:
	_busy = maxf(_busy - delta, 0.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 16.0:
		return
	_t += delta
	var watched: bool = cam.global_position.distance_to(to_global(seats[0])) < NEAR and cam.is_position_in_frustum(to_global(seats[0]))
	_seen = _seen + delta if watched else 0.0
	_gone = 0.0 if watched else _gone + delta
	if _seen > NOTICE:
		caught = true
	elif _gone > 2.5:
		caught = false
	_talk -= delta
	if _talk <= 0.0 and not caught:
		_talk = randf_range(1.6, 2.8)
		_who = (_who + 1 + randi() % maxi(_heads.size() - 1, 1)) % _heads.size()
		_label.text = PLAN[randi() % PLAN.size()]
	_label.visible = not caught
	_label.position = _label.position.lerp(seats[_who] + Vector3.UP * 0.27, clampf(delta * 8.0, 0.0, 1.0))
	for i in _heads.size():
		var h: Node3D = _heads[i]
		var look: Vector3 = (seats[_who] - seats[i]) if i != _who else (seats[(_who + 1) % seats.size()] - seats[i]) * 0.4 + Vector3(0, -0.5, 0)
		if caught or (_seen > 0.35 and i == 0):       # szef orientuje się pierwszy
			look = to_local(cam.global_position) - seats[i]
		var base: float = deg_to_rad(yaws[i])
		var yaw: float = clampf(wrapf(atan2(look.x, look.z) - base, -PI, PI), -1.45, 1.45)
		var pitch: float = clampf(-atan2(look.y, Vector2(look.x, look.z).length()), -0.5, 0.5)
		var nod: float = 0.0 if caught or i != _who else 0.10 * sin(_t * 9.0)
		var k: float = clampf(delta * (14.0 if caught else 5.0), 0.0, 1.0)
		h.rotation = Vector3(lerpf(h.rotation.x, pitch + nod, k), lerp_angle(h.rotation.y, base + yaw, k), lerpf(h.rotation.z, 0.0 if caught else 0.08 * sin(_t * 1.7 + i * 2.0), k))
