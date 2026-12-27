extends Node3D
## Kasyno w mieście: czy stoi na każdym ziarnie, dwa razy w tym samym miejscu, na równym, z dziurą na piwnicę, bez budynków w środku i z całym chodnikiem.
## godot --headless --path . res://tools/preview/casino_city_check.tscn -- <ziarno> [ziarno ...]

var bad: int = 0


func _check(text: String, ok: bool) -> void:
	print(("ok   " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _ready() -> void:
	TestCompany.open()
	for a: String in OS.get_cmdline_user_args():
		var s: int = int(a)
		var first := await _city(s, true)
		var second := await _city(s, false)
		_check("ziarno %d: to samo miejsce za drugim razem %s" % [s, first], first == second and first != Transform3D.IDENTITY)
	print("KASYNO W MIEŚCIE: %d błędów" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _city(s: int, look: bool) -> Transform3D:
	var gen := WorldGenerator.new()
	if s % 3 == 0:
		gen.free_roam = true
	else:
		var jobs: Array = JobBoard.generate(s)
		gen.job = JobCatalog.for_crew(jobs[s % jobs.size()], 1)
	gen.casino_open = true
	add_child(gen)
	var t: int = Time.get_ticks_msec()
	gen.generate(s * 7919)
	t = Time.get_ticks_msec() - t
	var out := Transform3D.IDENTITY
	if gen.casino == null:
		_check("ziarno %d: kasyno stoi" % s, false)
	else:
		out = gen.casino.transform
		if look:
			await _look(gen, s, t)
	gen.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	return out


func _hit(gen: WorldGenerator, from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(gen.casino.to_global(from), gen.casino.to_global(to), 1))


func _look(gen: WorldGenerator, s: int, ms: int) -> void:
	for i in 4:
		await get_tree().physics_frame
	var c: CasinoHouse = gen.casino
	var wrong: PackedStringArray = []
	for x in range(-8, 9, 2):                         # chodnik, próg, podwórko: grunt co 2 m
		for z: float in [-5.3, -4.8, -4.2, 5.0, 8.0, 12.0]:
			var h: Dictionary = _hit(gen, Vector3(x, 3.0 if z > 0.0 or z < -4.5 else 0.6, z), Vector3(x, -2.0, z))
			if h.is_empty() or absf(c.to_local(h["position"]).y) > 0.2:
				wrong.append("grunt %.0f,%.1f: %s" % [x, z, "dziura" if h.is_empty() else "%.2f" % c.to_local(h["position"]).y])
	for p: Vector3 in [Vector3(0, -1.6, -1.6), Vector3(-7.9, -1.6, -3.8), Vector3(8.0, -1.6, 3.4), Vector3(6.6, -1.6, 0.6)]:       # piwnica: podłoga jest tam, gdzie ma być, i nic jej nie zasypuje
		var h: Dictionary = _hit(gen, p, p + Vector3.DOWN * 4.0)
		if h.is_empty() or absf(c.to_local(h["position"]).y - CasinoDecor.YB) > 1.4:
			wrong.append("piwnica %s: %s" % [p, h.get("position", "dziura")])
	var box := BoxShape3D.new()                       # obcy budynek, latarnia albo skarpa w środku
	box.size = Vector3(17.6, 7.0, 8.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = c.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 3.8, 0.3))
	q.collision_mask = 1
	for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 256):
		if not c.is_ancestor_of(h["collider"]):
			wrong.append("w środku: %s" % h["collider"].get_path())
	q.transform = c.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -2.0, 0.0))
	box.size = Vector3(17.0, 3.0, 8.0)
	for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 256):
		if not c.is_ancestor_of(h["collider"]):
			wrong.append("w piwnicy: %s" % h["collider"].get_path())
	var road: Dictionary = _hit(gen, Vector3(0, 2.0, -8.0), Vector3(0, -2.0, -8.0))
	if road.is_empty() or absf(c.to_local(road["position"]).y) > 0.25:
		wrong.append("ulica przed wejściem na %s" % road.get("position", "-"))
	_check("ziarno %d: działka i piwnica w porządku (miasto %d ms)%s" % [s, ms, "" if wrong.is_empty() else ": " + "; ".join(wrong.slice(0, 6))], wrong.is_empty())
