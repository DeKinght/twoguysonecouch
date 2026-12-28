class_name GuestHands
extends SkeletonModifier3D
## Ręce postaci w domu (FrozenWorker i pochodne), po animacji i SitPose. Trzyma w dłoniach to, co podaje `holder` (tabliczki mediatora, blenda),
## a gdy animacja rozmawia przez telefon (SelfiePhone.CALL), wkłada jej ten telefon do ręki i przykłada do ucha.

## Dokąd patrzą palce (układ `holder`): przed siebie i trochę w dół.
const FINGERS := Vector3(0.0, -0.3, -1.0)

var holder: Node3D                        ## ma grip(i): trzonek w jego układzie, Y = wzdłuż trzonka od strony kciuka; 0 = lewa, 1 = prawa dłoń
var phone: MeshInstance3D

var _anim: AnimationPlayer
var _ear: float = 0.18
var _arms: Array = []                     ## lewa, prawa (Briefcase._arm)
var _call_w: float = 0.0
var _side: int = 0                        ## w której dłoni telefon (jak w Pedestrian.grip: 0 prawa)


## `kind` = numer z Pedestrian.VARIANTS.
static func attach(model: Node3D, kind: int, holds: Node3D = null) -> GuestHands:
	var h := GuestHands.new()
	h.holder = holds
	h._anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	h._ear = Pedestrian.FIGURE[kind][1]
	h.phone = MeshInstance3D.new()
	h.phone.name = "Phone"
	h.phone.mesh = SelfiePhone._mesh_for(SelfiePhone.PLAIN[kind % SelfiePhone.PLAIN.size()])
	h.phone.top_level = true
	h.phone.visible = false
	h.add_child(h.phone)
	LampGate.split(h, LampGate.LAYER)
	model.find_children("*", "Skeleton3D", true, false)[0].add_child(h)
	return h


func _process_modification_with_delta(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if _arms.is_empty():
		for side: String in ["Left", "Right"]:
			_arms.append(Briefcase._arm(sk, side))
	if is_instance_valid(holder):
		_hold(sk)
	else:
		_call(sk, delta)


func _hold(sk: Skeleton3D) -> void:
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var turn: Basis = holder.global_basis.orthonormalized()
	for i in 2:
		var arm: Array = _arms[i]
		var stick: Transform3D = holder.global_transform * (holder.grip(i) as Transform3D)
		var z: Vector3 = -stick.basis.y.normalized()
		var y: Vector3 = -(turn * FINGERS)
		y = (y - z * y.dot(z)).normalized()
		var axes := Basis(y.cross(z), y, z)
		var out: float = -1.0 if i == 0 else 1.0
		var wrist: Vector3 = stick.origin - axes * (Pedestrian.GRIP_AT * Vector3(out, 1, 1))
		Pedestrian.two_bone(sk, arm[0], arm[1], arm[2], to_sk * wrist, (to_sk.basis * turn * Vector3(0.5 * out, -1.0, 0.6)).normalized(), 1.0)
		Pedestrian.hand_turn(sk, 1 - i, axes, 1.0)
		for f: Array in arm[3]:
			sk.set_bone_pose_rotation(f[0], f[1])


## Rozmowa przez telefon: jak u przechodnia (SelfiePhone.pose), telefon w tej dłoni, którą animacja trzyma bliżej ucha.
func _call(sk: Skeleton3D, delta: float) -> void:
	var calls: bool = _anim.assigned_animation == SelfiePhone.CALL
	if calls and _call_w <= 0.0:
		var ear: Vector3 = Pedestrian.head_of(sk).origin
		var d: Array = [0, 1].map(func(i: int) -> float: return Pedestrian.grip_of(sk, i, 1.0).origin.distance_squared_to(ear))
		_side = 0 if d[0] <= d[1] else 1
	_call_w = move_toward(_call_w, 1.0 if calls else 0.0, delta * 3.0)
	if not _anim.is_playing():
		_call_w = 1.0 if calls else 0.0   # zastygła poza (chłodnia, rzeźba)
	phone.visible = _call_w > 0.0
	if _call_w <= 0.0:
		return
	var c: float = smoothstep(0.0, 1.0, _call_w)
	var arm: Array = _arms[1 - _side]
	var curl: Dictionary = SelfiePhone.curls(sk, arm)
	for f: Array in arm[3]:
		sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(f[1], curl[f[0]]))
	SelfiePhone.to_ear(sk, arm, _side, _ear, 1.0, c)
	phone.global_transform = Pedestrian.grip_of(sk, _side, 1.0) * SelfiePhone.lie_in(_side, c, 1.0)

