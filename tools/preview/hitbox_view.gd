extends Node3D
## Podgląd kolizji mebli: model, a obok ten sam model z nałożonymi bryłami kolizji.
## godot --path . --windowed --resolution 1600x900 res://tools/preview/hitbox_view.tscn -- <plik.png> <model> [model ...]

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var file: String = args.pop_front()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("c9ccd0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	add_child(sun)
	var x: float = 0.0
	var top: float = 0.0
	for m: String in args:
		for with_shape: bool in [false, true]:
			var item := Grabbable.new()
			item.model = load(ItemCatalog.model_path(m))
			item.model_scale = ItemCatalog.model_scale(m)
			add_child(item)
			item.freeze = true
			var w: float = maxf(item.size.x, item.size.z) * 1.15
			item.position = Vector3(x + w * 0.5, item.size.y * 0.5, 0)
			item.rotation.y = 0.5
			x += w + 0.15
			top = maxf(top, item.size.y)
			if with_shape:
				var i: int = 0
				for cs: Node in item.get_children():
					if cs is CollisionShape3D:
						var mi := MeshInstance3D.new()
						mi.mesh = (cs as CollisionShape3D).shape.get_debug_mesh()
						mi.transform = (cs as CollisionShape3D).transform
						var solid := MeshInstance3D.new()
						solid.mesh = _hull((cs as CollisionShape3D).shape)
						solid.transform = mi.transform
						var mat := StandardMaterial3D.new()
						mat.albedo_color = Color.from_hsv(fposmod(i * 0.381, 1.0), 0.75, 1.0)
						solid.material_override = mat
						item.add_child(solid)
						i += 1
				item.get_node("Model").visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(x * 9.0 / 16.0, top * 1.6)
	cam.position = Vector3(x * 0.5, top * 0.5 + 3.0, 8.0)
	cam.look_at(Vector3(x * 0.5, top * 0.5, 0))
	for k in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(file)
	get_tree().quit()


func _hull(shape: Shape3D) -> Mesh:
	if shape is BoxShape3D:
		var b := BoxMesh.new()
		b.size = (shape as BoxShape3D).size
		return b
	if not shape is ConvexPolygonShape3D:
		return shape.get_debug_mesh()
	var pts: PackedVector3Array = (shape as ConvexPolygonShape3D).points
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in pts.size():       # ścianki otoczki: trójki, po których jednej stronie leży reszta
		for b in range(a + 1, pts.size()):
			for c in range(b + 1, pts.size()):
				var n: Vector3 = (pts[b] - pts[a]).cross(pts[c] - pts[a])
				if n.length() < 1e-7:
					continue
				n = n.normalized()
				var hi: float = -INF
				var lo: float = INF
				for p: Vector3 in pts:
					var d: float = n.dot(p - pts[a])
					hi = maxf(hi, d)
					lo = minf(lo, d)
				if hi > 1e-4 and lo < -1e-4:
					continue
				var out: bool = hi <= 1e-4
				for p: Vector3 in ([pts[a], pts[c], pts[b]] if out else [pts[a], pts[b], pts[c]]):
					st.set_normal(n if out else -n)
					st.add_vertex(p)
	return st.commit()
