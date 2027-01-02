extends Node3D
## Ragdolle wszystkich rodzajów przechodniów: ile poza zakres stawów jest poza chodu (ma być mało), czy ciało się uspokaja
## i nie wpada pod podłogę. Z oknem i katalogiem po "--" zapisuje zdjęcie leżących.
## godot --headless --path . --fixed-fps 60 res://tools/preview/ped_ragdoll_check.tscn

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)
	seed(3)
	var rags: Array[Ragdoll] = []
	var bad: int = 0
	for kind in Pedestrian.VARIANTS.size():
		for way in 2:
			var holder := Node3D.new()
			add_child(holder)
			holder.position = Vector3(kind * 1.7 - 3.0, 0.03, way * 2.6 - 1.0)
			var visual: Node3D = Pedestrian.make_visual(kind)
			holder.add_child(visual)
			var sk := visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var anim := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
			anim.play(Pedestrian.VARIANTS[kind]["walk"])
			anim.seek(0.3 + 0.35 * way, true)
			anim.pause()
			var rag := Ragdoll.new()
			rag.character = holder
			var v: Dictionary = Pedestrian.VARIANTS[kind]
			rag.mass_scale = Pedestrian.RAG_MASS_SCALE * float(v["mass"])
			rag.girth = v.get("rag_girth", {})
			rag.belly = float(v.get("rag_belly", 0.0))
			rag.bone_map = func(n: String) -> String: return CharacterModel.MIXAMO_BONES.get(n, n)
			sk.add_child(rag)
			await get_tree().process_frame
			var front: Vector3 = sk.global_basis.z.normalized()
			rag.start(front * 1.5, (front if way == 0 else -front) * 4.0 + Vector3.UP, front, 1.1)
			var over: String = ""
			for part: String in rag._order:
				if rag._parts[part].has("limit"):
					var b: Basis = rag.body(part).global_basis.orthonormalized()
					var fixed: Basis = rag._limited(part, rag.body(rag._parts[part]["parent"]).global_basis.orthonormalized(), b)
					var deg: float = rad_to_deg((fixed * b.inverse()).get_rotation_quaternion().get_angle())
					deg = minf(deg, 360.0 - deg)
					if deg > 12.0:
						over += " %s %.0f°" % [part, deg]
			print("%s rodzaj %d/%d poza zakresem na starcie:%s" % ["OK  " if over == "" else "UWAGA", kind, way, over if over != "" else " nic"])
			rags.append(rag)
	# Spokój = choć raz w sekundzie nic się nie rusza. Jeden pomiar trafiał czasem w chwilę, gdy na leżącym zsuwa się samo przedramię;
	# ciało, które drga bez przerwy, i tak nie przejdzie.
	var calm: Array[float] = []
	calm.resize(rags.size())
	calm.fill(INF)
	for i in 360:
		await get_tree().physics_frame
		if i < 300 or i % 6 != 0:
			continue
		for k in rags.size():
			var v: float = 0.0
			for part: String in rags[k]._order:
				v = maxf(v, rags[k].body(part).linear_velocity.length())
			calm[k] = minf(calm[k], v)
	for k in rags.size():
		var fast: float = calm[k]
		var low: float = 9.0
		var apart: float = 0.0
		for part: String in rags[k]._order:
			var rb: RigidBody3D = rags[k].body(part)
			low = minf(low, rb.global_position.y)
			var d: Dictionary = rags[k]._parts[part]
			if d.has("parent"):
				apart = maxf(apart, (rb.global_transform * (d["pivot_child"] as Vector3)).distance_to(
						rags[k].body(d["parent"]).global_transform * (d["pivot_parent"] as Vector3)))
		var ok: bool = fast < 0.4 and low > -0.02 and apart < 0.08
		bad += int(not ok)
		print("%s rodzaj %d/%d po 5 s: prędkość %.2f, najniżej %.2f m, stawy %.3f m" % ["OK  " if ok else "ŹLE ", k / 2, k % 2, fast, low, apart])
	print("WYNIK: ", "OK" if bad == 0 else "%d ŹLE" % bad)
	if not args.is_empty():
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-60, 20, 0)
		add_child(sun)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.6, 0.64, 0.7)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.7
		add_child(env)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 6.0
		add_child(cam)
		cam.look_at_from_position(Vector3(1, 8, 4), Vector3(1, 0, 0.4))
		cam.make_current()
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[0].path_join("przechodnie.png"))
	get_tree().quit(bad)
