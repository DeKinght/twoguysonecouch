@tool
class_name ModelShell
extends Node3D
## Bryła domu z gotowego modelu (np. Kenney City Kit Suburban), przerobiona tak, żeby dało się
## do niej wejść: ściany rysują się z obu stron (od środka też są ściany), szyby okien są
## przezroczyste, a w miejscach `cut_boxes` trójkąty są wycięte (np. skrzydło drzwi wejściowych,
## które zastępujemy prawdziwymi drzwiami Door).
##
## Siatkę buduje skrypt przy starcie (w edytorze też - jako podgląd), nie zapisuje się w scenie.
## Kolizji NIE robi - ściany ustaw osobno (StaticBody3D z kształtami albo CSG z use_collision).

@export var model: PackedScene:
	set(v):
		model = v
		_rebuild()
@export var model_scale: float = 8.5:
	set(v):
		model_scale = v
		_rebuild()
## Prostopadłościany (w metrach, w układzie tego węzła) - trójkąty ze środkiem w środku znikają.
@export var cut_boxes: Array[AABB] = []:
	set(v):
		cut_boxes = v
		_rebuild()
## Przezroczyste szyby: piksele tekstury "niebieskie jak szkło" poniżej tej wysokości [m].
@export var glass_below: float = 2.55


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var old: Node = get_node_or_null("Mesh")
	if old != null:
		old.free()
	if model == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = _build_mesh()
	mi.scale = Vector3.ONE * model_scale
	add_child(mi)
	WalkinShell.add_roof(self, model.resource_path.get_file().get_basename())


func _build_mesh() -> ArrayMesh:
	var src_root: Node3D = model.instantiate()
	var mesh := ArrayMesh.new()
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.7, 0.85, 0.95, 0.22)
	glass_mat.roughness = 0.05
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var k: float = maxf(model_scale, 0.001)
	for node in src_root.find_children("*", "MeshInstance3D", true, false):
		var src: ArrayMesh = (node as MeshInstance3D).mesh as ArrayMesh
		if src == null:
			continue
		for s in src.get_surface_count():
			var arrays: Array = src.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var mat := src.surface_get_material(s) as BaseMaterial3D
			var tex_img: Image = null
			if mat != null and mat.albedo_texture != null:
				tex_img = mat.albedo_texture.get_image()
				if tex_img != null and tex_img.is_compressed():
					tex_img.decompress()
			var solid := PackedInt32Array()
			var glass := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var c: Vector3 = (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
				var cut: bool = false
				for box: AABB in cut_boxes:
					if box.has_point(c * k):
						cut = true
						break
				if cut:
					continue
				var is_glass: bool = false
				if tex_img != null and uvs.size() > 0 and c.y * k < glass_below:
					var uv: Vector2 = (uvs[idx[t]] + uvs[idx[t + 1]] + uvs[idx[t + 2]]) / 3.0
					var px := Vector2i(clampi(int(uv.x * tex_img.get_width()), 0, tex_img.get_width() - 1),
							clampi(int(uv.y * tex_img.get_height()), 0, tex_img.get_height() - 1))
					var col: Color = tex_img.get_pixelv(px)
					is_glass = col.b > 0.78 and col.b - col.r > 0.22
				for j in 3:
					(glass if is_glass else solid).append(idx[t + j])
			if not solid.is_empty():
				var a: Array = arrays.duplicate()
				a[Mesh.ARRAY_INDEX] = solid
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				var m2: BaseMaterial3D = (mat.duplicate() as BaseMaterial3D) if mat != null else StandardMaterial3D.new()
				m2.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh.surface_set_material(mesh.get_surface_count() - 1, m2)
			if not glass.is_empty():
				var b: Array = arrays.duplicate()
				b[Mesh.ARRAY_INDEX] = glass
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
				mesh.surface_set_material(mesh.get_surface_count() - 1, glass_mat)
	src_root.free()
	return mesh
