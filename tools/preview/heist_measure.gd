extends Node3D
## Zdejmuje miarę z postaci dla rzeczy szytych na nie (tools/furniture/heist.py): trójkąty głowy, tułowia i dłoni w układzie kości
## (osie jak w pozie spoczynkowej: przód +Z, góra +Y, lewa ręka +X), w metrach gry przy wzroście x1. -> tools/furniture/miary/<postać>_<część>.bin (float32, 9 na trójkąt)
## xvfb-run godot --path . res://tools/preview/heist_measure.tscn

const OUT := "res://tools/furniture/miary/"


func _ready() -> void:
	for i in Pedestrian.VARIANTS.size():
		var m: Node3D = Pedestrian.make_visual(i)
		add_child(m)
		var sk := m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for part: Array in [["glowa", "Head"], ["prawa", "RightHand"], ["lewa", "LeftHand"]]:
			_save("%s_%s" % [Pedestrian.VARIANTS[i]["name"], part[0]], _tris(sk, "mixamorig_" + part[1], sk.get_bone_global_rest(sk.find_bone("mixamorig_" + part[1])).origin))
		m.free()
	for i: int in [1, 2, 5, 11, 20]:                    # śpiący domownik to postać z pozy stania, położona na plecach (układ Pedestrian: przód -Z)
		var m: Node3D = Pedestrian.make_visual(i, true)
		add_child(m)
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		ap.play(Pedestrian.CLIP_IDLE)
		ap.seek(1.0, true)
		for q in 3:
			await get_tree().process_frame
		var raw: PackedFloat32Array = _tris(m.find_children("*", "Skeleton3D", true, false)[0], "", Vector3.ZERO, [], true)
		for q in range(0, raw.size(), 3):
			raw[q] = -raw[q]
			raw[q + 2] = -raw[q + 2]
		_save("%s_poza" % Pedestrian.VARIANTS[i]["name"], raw)
		m.free()
	for helmet: bool in [true, false]:
		var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
		pl.name = "7"
		add_child(pl)
		pl.set_physics_process(false)
		var cm: CharacterModel = pl.get_model()
		cm.set_helmet(helmet)
		await get_tree().process_frame
		await get_tree().process_frame
		for mi: MeshInstance3D in cm.find_children("*", "MeshInstance3D", true, false):
			print(mi.name, " ", mi.visible, " ", mi.get_aabb())
		_save("robotnik_%s" % ("kask" if helmet else "glowa"), _tris(cm.skeleton, cm._head_bone, CharacterModel.HEAD_CENTER))
		if helmet:
			var chest: String = cm.bone_name("Chest")
			print("chest ", cm.skeleton.get_bone_global_rest(cm.skeleton.find_bone(chest)).origin)
			_save("robotnik_cialo", _tris(cm.skeleton, "", cm.skeleton.get_bone_global_rest(cm.skeleton.find_bone(chest)).origin))
			for q in 60:
				await get_tree().process_frame
			var idle: PackedFloat32Array = _tris(cm.skeleton, "", Vector3.ZERO, [], true)       # stoi z opuszczonymi rękami: na to lina
			var into: Transform3D = cm.chest_frame().orthonormalized().affine_inverse() * Transform3D(cm.skeleton.global_basis.orthonormalized(), cm.skeleton.global_position)
			for q in range(0, idle.size(), 3):
				var v: Vector3 = into * Vector3(idle[q], idle[q + 1], idle[q + 2])
				idle[q] = v.x
				idle[q + 1] = v.y
				idle[q + 2] = v.z
			_save("robotnik_poza", idle)
			var at: Vector3 = cm.skeleton.get_bone_global_rest(cm.skeleton.find_bone(chest)).origin
			_save("robotnik_tulow", _tris(cm.skeleton, "mixamorig_Hips", at, ["mixamorig_LeftArm", "mixamorig_RightArm", "mixamorig_Head", "mixamorig_LeftUpLeg", "mixamorig_RightUpLeg"]))
		pl.free()
	get_tree().quit()


## Trójkąty, które idą głównie za kością `bone` i jej dziećmi ("" = wszystkie), w pozie spoczynkowej, względem `from`.
func _tris(sk: Skeleton3D, bone: String, from: Vector3, without: Array = [], posed: bool = false) -> PackedFloat32Array:
	var mine: Dictionary = {}
	for b in sk.get_bone_count():
		var p: int = b
		while p >= 0 and bone != "":
			if sk.get_bone_name(p) == bone:
				mine[b] = true
			elif without.has(String(sk.get_bone_name(p))):
				mine.erase(b)
				break
			p = sk.get_bone_parent(p)
	var k: float = sk.global_basis.get_scale().x
	var out := PackedFloat32Array()
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.skin == null:
			continue
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var n: int = bones.size() / v.size()
			var pos := PackedVector3Array()
			var keep := PackedByteArray()
			for i in v.size():
				var sum: float = 0.0
				var at := Vector3.ZERO
				for j in n:
					var wt: float = w[i * n + j]
					if wt <= 0.0:
						continue
					var bind: int = bones[i * n + j]
					var b: int = mi.skin.get_bind_bone(bind)
					if b < 0:
						b = sk.find_bone(mi.skin.get_bind_name(bind))
					at += wt * ((sk.get_bone_global_pose(b) if posed else sk.get_bone_global_rest(b)) * mi.skin.get_bind_pose(bind) * v[i])
					if mine.has(b):
						sum += wt
				pos.append((at - from) * k)
				keep.append(int(bone == "" or sum > 0.5))
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for t in range(0, idx.size(), 3):
				if keep[idx[t]] and keep[idx[t + 1]] and keep[idx[t + 2]]:
					for q in 3:
						var p3: Vector3 = pos[idx[t + q]]
						out.append_array([p3.x, p3.y, p3.z])
	return out


func _save(n: String, tris: PackedFloat32Array) -> void:
	var f := FileAccess.open(OUT + n + ".bin", FileAccess.WRITE)
	f.store_buffer(tris.to_byte_array())
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in range(0, tris.size(), 3):
		var p := Vector3(tris[i], tris[i + 1], tris[i + 2])
		lo = lo.min(p)
		hi = hi.max(p)
	print("%s: %d trójkątów, %.3v .. %.3v" % [n, tris.size() / 9, lo, hi])
