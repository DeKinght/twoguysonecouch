class_name SitPose
extends SkeletonModifier3D
## Sadza postać z biblioteki Mixamo: po każdej animacji uda idą do przodu, łydki zwisają w dół. Reszta ciała gra dalej swoje.

const KNEES: float = 1.35                 ## o tyle podnosi uda [rad]

var reach: float = 0.0                    ## jak daleko kolano wystaje przed biodro [m, układ szkieletu] (test)

var _legs: Array = []


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if _legs.is_empty():
		for b in sk.get_bone_count():
			var n: String = sk.get_bone_name(b)
			if n.ends_with("UpLeg"):
				for c in sk.get_bone_children(b):
					_legs.append([b, c])
	for pair: Array in _legs:
		var shin: Basis = sk.get_bone_global_pose(pair[1]).basis
		var up: Transform3D = sk.get_bone_global_pose(pair[0])
		up.basis = Basis(Vector3.RIGHT, -KNEES) * up.basis
		sk.set_bone_global_pose(pair[0], up)
		var low: Transform3D = sk.get_bone_global_pose(pair[1])
		reach = low.origin.z - up.origin.z
		low.basis = shin
		sk.set_bone_global_pose(pair[1], low)
