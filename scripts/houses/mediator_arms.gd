class_name MediatorArms
extends SkeletonModifier3D
## Ręce mediatora (Mediator): po animacji i SitPose obie dłonie trzymają trzonki tabliczek tam, gdzie każe Mediator.grip.

## Od kości dłoni do środka trzonka w zaciśniętej pięści [m]: wzdłuż palców, w stronę wnętrza dłoni.
const REACH: float = 0.095
const PALM: float = 0.012
## Dokąd patrzą palce (układ mediatora): przed siebie i trochę w dół.
const FINGERS := Vector3(0.0, -0.3, -1.0)

var desk: Mediator
var _arms: Array = []                     ## jej (lewa), jego (prawa): [ramię, przedramię, dłoń, palce, układ dłoni w spoczynku]


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or not is_instance_valid(desk):
		return
	if _arms.is_empty():
		for side: String in ["Left", "Right"]:
			_arms.append(Briefcase._arm(sk, side))
			var hand: int = _arms[-1][2]
			var at := func(finger: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone("mixamorig_%sHand%s1" % [side, finger])).origin
			var out: Vector3 = at.call("Middle") - sk.get_bone_global_rest(hand).origin
			_arms[-1].append(_frame(out, at.call("Index") - at.call("Pinky"), side == "Left"))
	var to_sk: Transform3D = sk.global_transform.affine_inverse() * desk.global_transform
	var turn: Basis = to_sk.basis.orthonormalized()
	var k: float = to_sk.basis.get_scale().x
	for i in 2:
		var arm: Array = _arms[i]
		if arm[0] < 0 or arm[1] < 0 or arm[2] < 0:
			continue
		var hold: Transform3D = desk.grip(i)
		var stick: Vector3 = turn * hold.basis.y
		var want: Basis = _frame(turn * FINGERS, stick, i == 0)
		var target: Vector3 = to_sk * hold.origin - (want.x * REACH + want.z * PALM) * k
		Pedestrian.two_bone(sk, arm[0], arm[1], arm[2], target, turn * Vector3(-0.5 if i == 0 else 0.5, -1.0, 0.6), 1.0)
		var turned: Basis = want * (arm[4] as Basis).inverse() * sk.get_bone_global_rest(arm[2]).basis.orthonormalized()
		Pedestrian._rotate_global(sk, arm[2], turned * sk.get_bone_global_pose(arm[2]).basis.orthonormalized().inverse())
		for f: Array in arm[3]:
			sk.set_bone_pose_rotation(f[0], f[1])


## Układ dłoni: palce, trzonek (wychodzi przy kciuku), wnętrze dłoni.
static func _frame(fingers: Vector3, stick: Vector3, left: bool) -> Basis:
	var y: Vector3 = stick.normalized()
	var x: Vector3 = (fingers - y * fingers.dot(y)).normalized()
	return Basis(x, y, x.cross(y) if left else y.cross(x))
