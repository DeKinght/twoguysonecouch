extends Node
## Zasłony domów (Occluders): na każdej ścianie i stropie szuka prostokątów w całości zakrytych nieprzezroczystą
## siatką - okna, świetliki i przeszklenia zostają dziurami. Po zmianie ścian w scenie domu uruchomić ponownie:
## godot --headless --path . res://tools/preview/occluders.tscn

const STEP: float = 0.2      ## siatka próbek [m]
const NEAR: float = 0.15     ## siatka może odstawać od pudła kolizji [m]
const MIN_SIDE: float = 0.6
const GLASS: Array[String] = ["szyb", "szkl", "glass", "siatk", "krat"]


func _ready() -> void:
	var out := Occluders.new()
	for file: String in DirAccess.get_files_at("res://scenes/houses"):
		if not file.ends_with(".tscn") or file.begins_with("_"):
			continue
		var house: JobHouse = (load("res://scenes/houses/" + file) as PackedScene).instantiate()
		for l: Node3D in house.layout_nodes():
			l.get_parent().remove_child(l)
			l.free()
		var walls: Array = Occluders.walls(house)
		var key: String = Occluders.mark(walls)
		for n: Node in house.find_children("*", "", true, false):
			if n is Door or n is StaticProp:
				n.get_parent().remove_child(n)
				n.free()
		add_child(house)
		await get_tree().process_frame
		var mesh := TriangleMesh.new()
		mesh.create_from_faces(_solid(house))
		var quads := PackedVector3Array()
		for w: Array in walls:
			_cover(mesh, house.global_transform * (w[0] as Transform3D), w[1], quads)
		if not quads.is_empty():
			out.houses[file] = {"mark": key, "quads": house.global_transform.affine_inverse() * quads}
		var area: float = 0.0
		for i in range(0, quads.size(), 4):
			area += quads[i].distance_to(quads[i + 1]) * quads[i + 1].distance_to(quads[i + 2])
		print("%s: ścian %d, zasłon %d, %.0f m2" % [file, walls.size(), quads.size() / 4, area])
		house.free()
	print("Zapis: ", ResourceSaver.save(out, Occluders.PATH, ResourceSaver.FLAG_COMPRESS))
	get_tree().quit()


func _is_glass(mi: MeshInstance3D, surface: int) -> bool:
	var m: Material = mi.get_active_material(surface)
	var names: String = String(mi.name).to_lower()
	for src: Material in [m, mi.mesh.surface_get_material(surface)]:
		if src != null:
			names += " %s %s" % [src.resource_name.to_lower(), src.resource_path.get_file().to_lower()]
	return GLASS.any(func(w: String) -> bool: return names.contains(w)) \
			or (m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)


func _solid(root: Node) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			if _is_glass(mi, s):
				continue
			var a: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = mi.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if a[Mesh.ARRAY_INDEX] == null:
				out.append_array(v)
			else:
				for i: int in a[Mesh.ARRAY_INDEX]:
					out.append(v[i])
	return out


## Największe prostokąty z zakrytych próbek (zachłannie), jako 4 rogi w środku grubości ściany.
func _cover(mesh: TriangleMesh, t: Transform3D, size: Vector3, quads: PackedVector3Array) -> void:
	var ax: int = size.min_axis_index()
	var u: int = (ax + 1) % 3
	var w: int = (ax + 2) % 3
	var nu: int = maxi(1, ceili(size[u] / STEP)) + 1
	var nw: int = maxi(1, ceili(size[w] / STEP)) + 1
	var hit: Array[PackedByteArray] = []
	for i in nu:
		var row := PackedByteArray()
		for j in nw:
			var a := Vector3.ZERO
			a[u] = _at(i, nu, size[u])
			a[w] = _at(j, nw, size[w])
			var b: Vector3 = a
			a[ax] = -size[ax] * 0.5 - NEAR
			b[ax] = -a[ax]
			row.append(int(not mesh.intersect_segment(t * a, t * b).is_empty() or not mesh.intersect_segment(t * b, t * a).is_empty()))
		hit.append(row)
	while true:
		var best: Array = []   # [pole, i0, i1, j0, j1]
		for i0 in nu:
			var free: PackedByteArray = hit[i0].duplicate()
			for i1 in range(i0, nu):
				var run: int = 0
				for j in nw:
					free[j] = free[j] & hit[i1][j]
					run = run + 1 if free[j] else 0
					var lu: float = _at(i1, nu, size[u]) - _at(i0, nu, size[u])
					var lw: float = _at(j, nw, size[w]) - _at(j - run + 1, nw, size[w])
					if run > 1 and minf(lu, lw) >= MIN_SIDE and (best.is_empty() or lu * lw > float(best[0])):
						best = [lu * lw, i0, i1, j - run + 1, j]
		if best.is_empty():
			return
		for c: Array in [[1, 3], [2, 3], [2, 4], [1, 4]]:
			var p := Vector3.ZERO
			p[u] = _at(best[c[0]], nu, size[u])
			p[w] = _at(best[c[1]], nw, size[w])
			quads.append(t * p)
		for i in range(best[1], int(best[2]) + 1):
			for j in range(best[3], int(best[4]) + 1):
				hit[i][j] = 0


func _at(i: int, n: int, length: float) -> float:
	return lerpf(-0.5, 0.5, float(i) / (n - 1)) * maxf(length - 0.06, 0.01)
