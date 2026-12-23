extends Node3D
## Rozcina siatkę robotnika na postać bez kasku i sam kask (po żółtym kolorze atlasu i wysokości).
## Wynik: assets/characters/worker/bez_kasku.res i kask.res. Uruchomienie:
##   godot --headless --path . res://tools/characters/split_helmet.tscn

const DIR: String = "res://assets/characters/worker/"
const BRIM: float = 1.30      ## niżej żółte są już tylko guziki [m]


func _ready() -> void:
	var root: Node = (load(DIR + "worker.glb") as PackedScene).instantiate()
	var mi := root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh: Mesh = mi.mesh
	var mat := mesh.surface_get_material(0) as BaseMaterial3D
	var img: Image = mat.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var arr: Array = mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var top: float = mesh.get_aabb().end.y
	var k: float = 1.73 / top   # siatka bywa w innej skali niż kości
	var body := PackedInt32Array()
	var hat := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var c: Vector3 = (pos[idx[t]] + pos[idx[t + 1]] + pos[idx[t + 2]]) / 3.0 * k
		var yellow: int = 0
		for i in 3:
			var q: Vector2 = uv[idx[t + i]].lerp((uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0, 0.4)
			var col: Color = img.get_pixel(clampi(int(fposmod(q.x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(q.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
			if col.h > 0.09 and col.h < 0.19 and col.s > 0.55 and col.v > 0.6:
				yellow += 1
		var out: PackedInt32Array = hat if c.y > BRIM and (yellow >= 2 or c.y > 1.53 or (c.y > 1.345 and Vector2(c.x, c.z).length() > 0.232 and absf(c.x) < 0.22 and c.z < 0.1)) else body
		for i in 3:
			out.append(idx[t + i])
	print("ciało ", body.size() / 3, " kask ", hat.size() / 3, " skala ", k)
	var a: Array = arr.duplicate()
	a[Mesh.ARRAY_INDEX] = body
	var bare := ArrayMesh.new()
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	ResourceSaver.save(bare, DIR + "bez_kasku.res", ResourceSaver.FLAG_COMPRESS)
	# Kask: tylko jego wierzchołki, bez kości, środek w punkcie obrotu.
	var remap: Dictionary = {}
	var p2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	var u2 := PackedVector2Array()
	var i2 := PackedInt32Array()
	for i: int in hat:
		if not remap.has(i):
			remap[i] = p2.size()
			p2.append(pos[i] * k - Vector3(0, 1.55, 0))
			n2.append((arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
			u2.append(uv[i])
		i2.append(remap[i])
	var h: Array = []
	h.resize(Mesh.ARRAY_MAX)
	h[Mesh.ARRAY_VERTEX] = p2
	h[Mesh.ARRAY_NORMAL] = n2
	h[Mesh.ARRAY_TEX_UV] = u2
	h[Mesh.ARRAY_INDEX] = i2
	var helmet := ArrayMesh.new()
	helmet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h)
	print("kask ", helmet.get_aabb())
	ResourceSaver.save(helmet, DIR + "kask.res", ResourceSaver.FLAG_COMPRESS)
	root.free()
	get_tree().quit()
