class_name StreetLamps
extends Node3D
## Latarnie w mieście - da się je przewrócić autem.
##
## Stojące latarnie rysują MultiMesh-e - po jednym na kwadrat CHUNK m (zasięg rysowania liczy
## się od środka kwadratu, więc latarnie nie znikają, gdy gracz jest daleko od środka miasta).
## Każda latarnia ma własną kolizję (słupek). Gdy van
## albo auto z ruchu ulicznego wjedzie w latarnię szybciej niż BREAK_SPEED (15 km/h), latarnia
## pęka u podstawy: przewraca się w stronę uderzenia (krótka animacja, iskry), leży na ziemi
## i nie ma kolizji - da się przez nią przejechać. Auto, które ją ścięło, lekko zwalnia.
## Wolniej - latarnia stoi i zatrzymuje auto jak słup.
##
## Przewrócona latarnia wraca na miejsce (jak auta z ruchu): gdy leży już RESPAWN_AFTER sekund,
## żaden gracz jej nie widzi, nikt nie stoi bliżej niż RESPAWN_FAR, a w miejscu słupka nic nie
## stoi (zaparkowany van, mebel, auto) - inaczej czeka, aż ktoś to zabierze.
##
## SIEĆ: zderzenia sprawdza tylko host; przewrócenie i powrót idą do wszystkich (RPC), animacja
## jest liczona u każdego tak samo. Ścieżka węzła ("World/Lamps") i numery latarń są takie
## same u wszystkich (miasto generuje się z tego samego ziarna).

## Rodzaje latarni (CityDecorCatalog): 0 - zwykła z ramieniem (lokalne -X), 1 - klasyczna w śródmieściu.
const MODELS: Array[String] = ["lampa_a", "lampa_b"]
const BREAK_SPEED: float = 15.0 / 3.6
const RESPAWN_AFTER: float = 25.0
const RESPAWN_FAR: float = 30.0
const POLE_HEIGHT: float = 4.0
const CELL: float = 8.0
const CHUNK: float = 72.0
const FADE_END: float = 140.0
const FADE_MARGIN: float = 35.0

## [pozycja podstawy, obrót Y, rodzaj] każdej latarni (numer = indeks).
var lamps: Array = []

var _broken: Dictionary = {}       ## numer -> {"t": czas przewrócenia, "node": leżąca latarnia}
var _shapes: Array[CollisionShape3D] = []
var _chunk_mms: Dictionary = {}    ## [kwadrat, rodzaj] -> [MultiMesh dla każdej części modelu]
var _slot: Array = []              ## numer latarni -> [kwadrat, indeks w jego MultiMesh-ach]
var _parts: Array = []             ## rodzaj -> [[siatka, transform lokalny, materiał], ...]
var _grid: Dictionary = {}         ## Vector2i -> [numery]
var _time: float = 0.0
var _respawn_timer: float = 1.0
var _extents: Dictionary = {}      ## pojazd -> Vector2 (połowa szerokości, połowa długości)
var _spark_mat: StandardMaterial3D


func add(pos: Vector3, rot: float, kind: int = 0) -> void:
	lamps.append([pos, rot, kind])


## Po wygenerowaniu miasta: rysowanie i kolizje.
func build() -> void:
	if lamps.is_empty():
		return
	for name: String in MODELS:
		var model: Node3D = (load(CityDecorCatalog.path(name)) as PackedScene).instantiate()
		var list: Array = []
		for node in model.find_children("*", "MeshInstance3D", true, false):
			list.append([(node as MeshInstance3D).mesh, Transform3D.IDENTITY, CityDecorCatalog.MATERIAL])
		_parts.append(list)
		model.free()
	var by_chunk: Dictionary = {}
	for i in lamps.size():
		var pos: Vector3 = lamps[i][0]
		var key := Vector3i(floori(pos.x / CHUNK), floori(pos.z / CHUNK), lamps[i][2])
		if not by_chunk.has(key):
			by_chunk[key] = []
		_slot.append([key, (by_chunk[key] as Array).size()])
		(by_chunk[key] as Array).append(i)
	for key: Vector3i in by_chunk:
		var ids: Array = by_chunk[key]
		var list: Array = []
		for part: Array in _parts[key.z]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = ids.size()
			for k in ids.size():
				mm.set_instance_transform(k, _lamp_transform(ids[k]) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if part[2] != null:
				mmi.material_override = part[2]
			mmi.visibility_range_end = FADE_END
			mmi.visibility_range_end_margin = FADE_MARGIN
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
			list.append(mm)
		_chunk_mms[key] = list
	var body := StaticBody3D.new()
	body.name = "LampCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for i in lamps.size():
		var pos: Vector3 = lamps[i][0]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.25, POLE_HEIGHT, 0.25)
		cs.shape = box
		cs.position = pos + Vector3(0, POLE_HEIGHT * 0.5, 0)
		body.add_child(cs)
		_shapes.append(cs)
		var key := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
		if not _grid.has(key):
			_grid[key] = []
		(_grid[key] as Array).append(i)


func _lamp_transform(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(lamps[i][1])), lamps[i][0])


func is_broken(i: int) -> bool:
	return _broken.has(i)


# --- Host: zderzenia i powroty ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	if lamps.is_empty() or not multiplayer.is_server():
		return
	for node in get_tree().get_nodes_in_group("vehicles"):
		_check_vehicle(node as RigidBody3D)
	var traffic: Node = get_parent().get_node_or_null("Traffic")
	if traffic != null:
		for car in (traffic.get("cars") as Dictionary).values():
			_check_vehicle(car as RigidBody3D)
	_respawn_timer -= delta
	if _respawn_timer <= 0.0:
		_respawn_timer = 1.0
		_try_respawn(traffic)


func _check_vehicle(v: RigidBody3D) -> void:
	if v == null or not is_instance_valid(v) or v.sleeping:
		return
	var vel: Vector3 = v.linear_velocity
	var speed: float = Vector2(vel.x, vel.z).length()
	if speed < BREAK_SPEED:
		return
	var ext: Vector2 = _vehicle_extents(v)
	var pos: Vector3 = v.global_position
	var inv: Transform3D = v.global_transform.affine_inverse()
	var cx: int = floori(pos.x / CELL)
	var cz: int = floori(pos.z / CELL)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _grid.get(Vector2i(cx + dx, cz + dz), []):
				if _broken.has(i):
					continue
				var lp: Vector3 = lamps[i][0]
				var local: Vector3 = inv * (lp + Vector3(0, 0.8, 0))
				# Tuż przed zderzeniem (z zapasem) - latarnia pęka, zanim auto się na niej zatrzyma.
				if absf(local.x) < ext.x + 0.35 and absf(local.z) < ext.y + 0.45 and local.y > -2.5 and local.y < 3.0:
					var dir := Vector3(vel.x, 0.0, vel.z) / speed
					v.linear_velocity = vel * 0.88  # ścięcie latarni trochę hamuje
					WorldGenerator.tell_crew(self, &"_rpc_break", [i, dir, speed])


## Połowa szerokości i długości pojazdu (z jego kształtów kolizji, w jego układzie).
func _vehicle_extents(v: RigidBody3D) -> Vector2:
	if _extents.has(v):
		return _extents[v]
	var box := AABB()
	var first: bool = true
	for c in v.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var b: AABB = cs.transform * cs.shape.get_debug_mesh().get_aabb()
		box = b if first else box.merge(b)
		first = false
	var ext := Vector2(1.1, 2.2)
	if not first:
		ext = Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))
	_extents[v] = ext
	return ext


func _try_respawn(traffic: Node) -> void:
	for i: int in _broken.keys():
		if _time - float(_broken[i]["t"]) < RESPAWN_AFTER:
			continue
		var pos: Vector3 = lamps[i][0]
		var near: bool = false
		for id: int in Net.players:
			var p := Net.players[id] as Node3D
			if p != null and is_instance_valid(p) and p.global_position.distance_to(pos) < RESPAWN_FAR:
				near = true
				break
		if near or not _spot_free(i):
			continue
		if traffic != null and traffic.has_method("seen_by_anyone"):
			var lying: Node3D = _broken[i]["node"]
			var pts: Array[Vector3] = [pos + Vector3(0, 1.0, 0), pos + Vector3(0, 3.0, 0)]
			if lying != null and is_instance_valid(lying):
				pts.append(lying.global_transform * Vector3(0, POLE_HEIGHT * 0.7, 0))
			if traffic.call("seen_by_anyone", pts):
				continue
		WorldGenerator.tell_crew(self, &"_rpc_restore", [i])


## Czy w miejscu słupka nic nie stoi (zaparkowany van, auto, mebel, gracz, leżące ciało) -
## latarnia nie może wyrosnąć w środku czegoś. Statyczny świat (chodnik, budynki) się nie liczy.
func _spot_free(i: int) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, POLE_HEIGHT, 0.9)  # słupek z zapasem
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, (lamps[i][0] as Vector3) + Vector3(0, POLE_HEIGHT * 0.5 + 0.15, 0))
	q.collision_mask = 1 | 2 | 4 | Ragdoll.RAGDOLL_LAYER  # świat (też auta), gracze, przedmioty, ragdolle
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if not (hit["collider"] is StaticBody3D):
			return false
	return true


# --- Wszyscy: przewrócenie i powrót ---------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _rpc_break(i: int, dir: Vector3, speed: float) -> void:
	if i < 0 or i >= lamps.size() or _broken.has(i):
		return
	_shapes[i].set_deferred("disabled", true)
	for mm: MultiMesh in _chunk_mms[_slot[i][0]]:
		mm.set_instance_transform(_slot[i][1], Transform3D(Basis().scaled(Vector3.ZERO), lamps[i][0]))
	_broken[i] = {"t": _time, "node": _fall(i, dir, speed), "dir": dir}


## Host: gość dopiero teraz ma u siebie miasto - latarnie, które padły bez niego, padają i u niego.
func _catch_up(peer: int) -> void:
	for i: int in _broken:
		_rpc_break.rpc_id(peer, i, _broken[i]["dir"], 3.0)


@rpc("authority", "call_local", "reliable")
func _rpc_restore(i: int) -> void:
	if not _broken.has(i):
		return
	var lying: Node3D = _broken[i]["node"]
	if lying != null and is_instance_valid(lying):
		lying.queue_free()
	_broken.erase(i)
	_shapes[i].set_deferred("disabled", false)
	var list: Array = _chunk_mms[_slot[i][0]]
	for k in list.size():
		(list[k] as MultiMesh).set_instance_transform(_slot[i][1], _lamp_transform(i) * (_parts[lamps[i][2]][k][1] as Transform3D))


## Latarnia pada w stronę uderzenia: obrót wokół podstawy (przyspiesza jak prawdziwy słup),
## odbicie od ziemi, przesunięcie w stronę jazdy. Iskry u podstawy i tam, gdzie uderzy lampa.
func _fall(i: int, dir: Vector3, speed: float) -> Node3D:
	var base: Vector3 = lamps[i][0]
	var pivot := Node3D.new()
	pivot.name = "Fallen%d" % i
	add_child(pivot)
	pivot.global_position = base
	var visual := Node3D.new()
	pivot.add_child(visual)
	visual.transform = Transform3D(Basis(Vector3.UP, float(lamps[i][1])), Vector3.ZERO)
	for part: Array in _parts[lamps[i][2]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		if part[2] != null:
			mi.material_override = part[2]
		mi.visibility_range_end = FADE_END
		mi.visibility_range_end_margin = FADE_MARGIN
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		visual.add_child(mi)
	var axis: Vector3 = Vector3.UP.cross(dir).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	var slide: float = clampf(speed * 0.18, 0.4, 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919 + int(_time * 10.0)
	var twist: float = rng.randf_range(-0.35, 0.35)
	var t := pivot.create_tween()      # tweeny leżącej latarni znikają razem z nią
	t.set_parallel(true)
	var fall: Callable = _set_fall.bind(pivot, axis, twist)
	# Pękanie: chwila przechyłu, potem coraz szybciej w dół (88° - leży na ramieniu lampy),
	# odbicie od ziemi i przesunięcie w stronę jazdy.
	t.tween_method(fall, 0.0, deg_to_rad(88.0), clampf(1.1 - speed * 0.04, 0.55, 1.0)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(pivot, "global_position", base + dir * slide, 0.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.chain().tween_method(fall, deg_to_rad(88.0), deg_to_rad(80.0), 0.09) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.chain().tween_method(fall, deg_to_rad(80.0), deg_to_rad(88.5), 0.14) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_sparks(base + Vector3(0, 0.4, 0), dir, 24)
	pivot.create_tween().tween_callback(_head_sparks.bind(pivot, dir)).set_delay(0.75)
	return pivot


func _set_fall(angle: float, pivot: Node3D, axis: Vector3, twist: float) -> void:
	if is_instance_valid(pivot):
		pivot.global_basis = Basis(axis, angle) * Basis(Vector3.UP, twist * clampf(angle / 1.54, 0.0, 1.0))


func _head_sparks(pivot: Node3D, dir: Vector3) -> void:
	if is_instance_valid(pivot):
		_sparks(pivot.global_position + dir * POLE_HEIGHT * 0.95 + Vector3(0, 0.2, 0), dir, 16)


func _sparks(at: Vector3, dir: Vector3, amount: int) -> void:
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.albedo_color = Color(1.0, 0.8, 0.35)
		_spark_mat.vertex_color_use_as_albedo = true
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = 0.5
	p.explosiveness = 0.95
	p.direction = (dir + Vector3.UP).normalized()
	p.spread = 55.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.06
	p.color = Color(1.0, 0.85, 0.4)
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 4
	mesh.rings = 2
	mesh.material = _spark_mat
	p.mesh = mesh
	add_child(p)
	p.global_position = at
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
