class_name GardenFences
extends Node3D
## Ogrodzenia ogrodów na przedmieściach - da się je rozbić autem (jak latarnie, StreetLamps).
##
## Ogrodzenie to ciąg PRZĘSEŁ (ok. 2 m). Wygląd przęseł (rodzaje) definiuje generator miasta
## (define): lista części [siatka, transform lokalny, materiał] dla przęsła o długości
## nominalnej L0 wzdłuż lokalnej osi Z (środek w 0, podstawa na y = 0, słupek na początku -Z).
## Krótsze/dłuższe przęsło to ta sama siatka rozciągnięta wzdłuż Z.
##
## Oszczędnie:
##  - rysowanie: MultiMesh na kwadrat CHUNK m i rodzaj (jedno wywołanie rysowania na część
##    modelu w kwadracie, zasięg i zanikanie z odległością),
##  - kolizje: jedno pudełko na przęsło, ciała statyczne po kwadratach,
##  - zderzenia: tylko pojazdy szybsze niż najniższy próg; szukanie w siatce komórek CELL m
##    wokół pojazdu (kilka-kilkanaście przęseł do sprawdzenia, nie tysiące).
##
## Przęsło pęka, gdy pojazd wjedzie w nie szybciej niż próg rodzaju (drewno najłatwiej, mur
## najtrudniej). Wolniej - stoi i zatrzymuje auto. Rozbite przewraca się w stronę jazdy
## (żywopłot - zgniata się), nie ma kolizji i wraca na miejsce po RESPAWN_AFTER s, gdy nikt
## nie patrzy, nikogo nie ma blisko i w tym miejscu nic nie stoi (jak latarnie).
##
## SIEĆ: zderzenia sprawdza tylko host; rozbicie i powrót idą do wszystkich (RPC). Ścieżka
## węzła ("World/Fences") i numery przęseł są takie same u wszystkich (to samo ziarno miasta).

enum Style { TIP, SQUASH }

const CHUNK: float = 72.0
const CELL: float = 8.0
const BODY_CHUNK: float = 36.0
const RESPAWN_AFTER: float = 30.0
const RESPAWN_FAR: float = 30.0
const FADE_END: float = 100.0
const FADE_MARGIN: float = 25.0
const THICK: float = 0.22          ## grubość kolizji przęsła

## Rodzaj -> {parts, l0, h, speed (próg pęknięcia [m/s]), slow (mnożnik prędkości auta), style,
## t (grubość kolizji)}
var types: Dictionary = {}
## Przęsła: [rodzaj, a, b] (numer = indeks).
var panels: Array = []
## Prostokąty (świat, XZ), w których nie może stać płot - np. narożniki chodnika na zakrętach.
## Przęsła są przy budowie przycinane do ich krawędzi.
var keep_out: Array[Rect2] = []

var _broken: Dictionary = {}       ## numer -> {"t": czas, "node": rozbite przęsło}
var _shapes: Array[CollisionShape3D] = []
var _mms: Dictionary = {}          ## "rodzaj|kwadrat" -> [MultiMesh dla każdej części]
var _slot: Array = []              ## numer -> [klucz MultiMesh, indeks instancji]
var _grid: Dictionary = {}         ## komórka -> [numery]
var _min_speed: float = INF
var _time: float = 0.0
var _respawn_timer: float = 1.0
var _extents: Dictionary = {}
var _leaf_mat: StandardMaterial3D


## Wysokość ziemi w punkcie (WorldGenerator.ground_y).
var ground: Callable


func define(type: String, parts: Array, l0: float, height: float, break_kmh: float, slow: float,
		style: int = Style.TIP, thick: float = THICK) -> void:
	types[type] = {"parts": parts, "l0": l0, "h": height, "speed": break_kmh / 3.6, "slow": slow,
			"style": style, "t": thick}


func add(type: String, a: Vector3, b: Vector3) -> void:
	if not types.has(type) or a.distance_to(b) < 0.25:
		return
	var y: float = ground.call((a + b) * 0.5) if ground.is_valid() else 0.0
	panels.append([type, Vector3(a.x, y, a.z), Vector3(b.x, y, b.z)])


## Ciąg przęseł od a do b (równe, nie dłuższe niż `max_len`).
func add_run(type: String, a: Vector3, b: Vector3, max_len: float = 2.3) -> void:
	var n: int = maxi(1, ceili(a.distance_to(b) / max_len))
	for k in n:
		add(type, a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n))


func panel_transform(i: int) -> Transform3D:
	var p: Array = panels[i]
	var a: Vector3 = p[1]
	var b: Vector3 = p[2]
	var spec: Dictionary = types[p[0]]
	var yaw: float = atan2(b.x - a.x, b.z - a.z)  # lokalne +Z wzdłuż przęsła
	var k: float = a.distance_to(b) / float(spec["l0"])
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1.0, 1.0, k)), (a + b) * 0.5)


## Przycina przęsła do prostokątów keep_out (zostają kawałki na zewnątrz, krótkie znikają).
func _clip_keep_out() -> void:
	if keep_out.is_empty():
		return
	var out: Array = []
	for p: Array in panels:
		var pieces: Array = [[p[1], p[2]]]
		for r: Rect2 in keep_out:
			var next: Array = []
			for seg: Array in pieces:
				next.append_array(_outside(seg[0], seg[1], r))
			pieces = next
		for seg: Array in pieces:
			if (seg[0] as Vector3).distance_to(seg[1]) >= 0.25:
				out.append([p[0], seg[0], seg[1]])
	panels = out


## Części odcinka a-b poza prostokątem r (Liang-Barsky w XZ).
static func _outside(a: Vector3, b: Vector3, r: Rect2) -> Array:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var t0: float = 0.0
	var t1: float = 1.0
	for k in 4:
		var pk: float = [-d.x, d.x, -d.y, d.y][k]
		var qk: float = [a.x - r.position.x, r.end.x - a.x, a.z - r.position.y, r.end.y - a.z][k]
		if absf(pk) < 1e-6:
			if qk < 0.0:
				return [[a, b]]  # równolegle i na zewnątrz
			continue
		var t: float = qk / pk
		if pk < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
	if t0 >= t1:
		return [[a, b]]
	var res: Array = []
	if t0 > 0.0:
		res.append([a, a.lerp(b, t0)])
	if t1 < 1.0:
		res.append([a.lerp(b, t1), b])
	return res


## Po wygenerowaniu miasta: rysowanie, kolizje, siatka do zderzeń.
func build() -> void:
	_clip_keep_out()
	var by_key: Dictionary = {}
	for i in panels.size():
		var mid: Vector3 = ((panels[i][1] as Vector3) + (panels[i][2] as Vector3)) * 0.5
		var key: String = "%s|%d|%d" % [panels[i][0], floori(mid.x / CHUNK), floori(mid.z / CHUNK)]
		if not by_key.has(key):
			by_key[key] = []
		_slot.append([key, (by_key[key] as Array).size()])
		(by_key[key] as Array).append(i)
	var keys: Array = by_key.keys()
	keys.sort()
	for key: String in keys:
		var ids: Array = by_key[key]
		var spec: Dictionary = types[key.get_slice("|", 0)]
		var list: Array = []
		for part: Array in spec["parts"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = CityDecorCatalog.owns(part[2])   # żywopłoty
			mm.mesh = part[0]
			mm.instance_count = ids.size()
			for k in ids.size():
				mm.set_instance_transform(k, panel_transform(ids[k]) * (part[1] as Transform3D))
				if mm.use_custom_data:
					mm.set_instance_custom_data(k, CityDecorCatalog.look(panel_transform(ids[k]).origin.snapped(Vector3(12, 12, 12))))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if part[2] != null:
				mmi.material_override = part[2]
			mmi.visibility_range_end = FADE_END
			mmi.visibility_range_end_margin = FADE_MARGIN
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
			list.append(mm)
		_mms[key] = list
	var bodies: Dictionary = {}
	for i in panels.size():
		var spec: Dictionary = types[panels[i][0]]
		var a: Vector3 = panels[i][1]
		var b: Vector3 = panels[i][2]
		var mid: Vector3 = (a + b) * 0.5
		var bkey := Vector2i(floori(mid.x / BODY_CHUNK), floori(mid.z / BODY_CHUNK))
		var body: StaticBody3D = bodies.get(bkey)
		if body == null:
			body = StaticBody3D.new()
			body.name = "FenceBody_%d_%d" % [bkey.x, bkey.y]
			body.collision_layer = 1
			body.collision_mask = 0
			add_child(body)
			bodies[bkey] = body
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var h: float = spec["h"]
		box.size = Vector3(float(spec["t"]), h, a.distance_to(b))
		cs.shape = box
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)), mid + Vector3(0, h * 0.5, 0))
		body.add_child(cs)
		_shapes.append(cs)
		_min_speed = minf(_min_speed, float(spec["speed"]))
		# Przęsło trafia do każdej komórki, przez którą przechodzi (końce i środek).
		var cells: Dictionary = {}
		for p: Vector3 in [a, mid, b]:
			cells[Vector2i(floori(p.x / CELL), floori(p.z / CELL))] = true
		for c: Vector2i in cells:
			if not _grid.has(c):
				_grid[c] = []
			(_grid[c] as Array).append(i)


func is_broken(i: int) -> bool:
	return _broken.has(i)


# --- Host: zderzenia i powroty ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	if panels.is_empty() or not multiplayer.is_server():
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
	if speed < _min_speed:
		return
	var ext: Vector2 = _vehicle_extents(v)
	var pos: Vector3 = v.global_position
	var inv: Transform3D = v.global_transform.affine_inverse()
	var cx: int = floori(pos.x / CELL)
	var cz: int = floori(pos.z / CELL)
	var seen: Dictionary = {}
	var reach: float = ext.length() + 1.5  # + pół najdłuższego przęsła (2.3 m) i zapas
	var reach2: float = reach * reach
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i: int in _grid.get(Vector2i(cx + dx, cz + dz), []):
				if seen.has(i) or _broken.has(i):
					continue
				seen[i] = true
				var a: Vector3 = panels[i][1]
				var b: Vector3 = panels[i][2]
				var mx: float = (a.x + b.x) * 0.5 - pos.x
				var mz: float = (a.z + b.z) * 0.5 - pos.z
				if mx * mx + mz * mz > reach2:  # daleko - bez liczenia w układzie auta
					continue
				var spec: Dictionary = types[panels[i][0]]
				if speed < float(spec["speed"]):
					continue
				# Kilka punktów wzdłuż przęsła (na wysokości zderzaka) w układzie pojazdu.
				var hit: bool = false
				for t: float in [0.1, 0.5, 0.9]:
					var local: Vector3 = inv * (a.lerp(b, t) + Vector3(0, 0.6, 0))
					if absf(local.x) < ext.x + 0.3 and absf(local.z) < ext.y + 0.4 and local.y > -2.0 and local.y < 2.5:
						hit = true
						break
				if not hit:
					continue
				var dir := Vector3(vel.x, 0.0, vel.z) / speed
				v.linear_velocity = vel * float(spec["slow"])
				WorldGenerator.tell_crew(self, &"_rpc_break", [i, dir, speed])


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
		var mid: Vector3 = ((panels[i][1] as Vector3) + (panels[i][2] as Vector3)) * 0.5
		var near: bool = false
		for id: int in Net.players:
			var p := Net.players[id] as Node3D
			if p != null and is_instance_valid(p) and p.global_position.distance_to(mid) < RESPAWN_FAR:
				near = true
				break
		if near or not _spot_free(i):
			continue
		if traffic != null and traffic.has_method("seen_by_anyone"):
			var pts: Array[Vector3] = [panels[i][1] + Vector3(0, 0.8, 0), mid + Vector3(0, 0.8, 0), panels[i][2] + Vector3(0, 0.8, 0)]
			var lying: Node3D = _broken[i]["node"]
			if lying != null and is_instance_valid(lying):
				pts.append(lying.global_position + Vector3(0, 0.3, 0))
			if traffic.call("seen_by_anyone", pts):
				continue
		WorldGenerator.tell_crew(self, &"_rpc_restore", [i])


## Czy w miejscu przęsła nic nie stoi (auto, van, mebel, gracz) - statyczny świat się nie liczy.
func _spot_free(i: int) -> bool:
	var spec: Dictionary = types[panels[i][0]]
	var a: Vector3 = panels[i][1]
	var b: Vector3 = panels[i][2]
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, float(spec["h"]), a.distance_to(b) + 0.3)
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)), (a + b) * 0.5 + Vector3(0, float(spec["h"]) * 0.5 + 0.1, 0))
	q.collision_mask = 1 | 2 | 4 | Ragdoll.RAGDOLL_LAYER
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if not (hit["collider"] is StaticBody3D):
			return false
	return true


# --- Wszyscy: rozbicie i powrót ------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _rpc_break(i: int, dir: Vector3, speed: float) -> void:
	if i < 0 or i >= panels.size() or _broken.has(i):
		return
	_shapes[i].set_deferred("disabled", true)
	for mm: MultiMesh in _mms[_slot[i][0]]:
		mm.set_instance_transform(_slot[i][1], Transform3D(Basis().scaled(Vector3.ZERO), panels[i][1]))
	_broken[i] = {"t": _time, "node": _fall(i, dir, speed), "dir": dir}


## Host: gość dopiero teraz ma u siebie miasto - płoty, które padły bez niego, padają i u niego.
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
	var list: Array = _mms[_slot[i][0]]
	var parts: Array = types[panels[i][0]]["parts"]
	for k in list.size():
		(list[k] as MultiMesh).set_instance_transform(_slot[i][1], panel_transform(i) * (parts[k][1] as Transform3D))


## Rozbite przęsło: przewraca się w stronę jazdy (obrót wokół dolnej krawędzi, odbicie od
## ziemi, przesunięcie), żywopłot zgniata się i sypie liśćmi.
func _fall(i: int, dir: Vector3, speed: float) -> Node3D:
	var spec: Dictionary = types[panels[i][0]]
	var t0: Transform3D = panel_transform(i)
	var pivot := Node3D.new()
	pivot.name = "Broken%d" % i
	add_child(pivot)
	pivot.global_position = t0.origin
	var visual := Node3D.new()
	pivot.add_child(visual)
	visual.transform = Transform3D(t0.basis, Vector3.ZERO)
	for part: Array in spec["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		if part[2] != null:
			mi.material_override = part[2]
		if CityDecorCatalog.owns(part[2]):
			var look: Color = CityDecorCatalog.look(t0.origin.snapped(Vector3(12, 12, 12)))
			mi.set_instance_shader_parameter("look", Vector4(look.r, look.g, look.b, look.a))
		mi.visibility_range_end = FADE_END
		visual.add_child(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919 + int(_time * 10.0)
	var tw := pivot.create_tween()      # tweeny rozbitego przęsła znikają razem z nim
	tw.set_parallel(true)
	if int(spec["style"]) == Style.SQUASH:
		tw.tween_property(visual, "scale", visual.scale * Vector3(1.15, 0.3, 1.0), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(pivot, "global_position", t0.origin + dir * 0.5, 0.35)
		_leaves(t0.origin + Vector3(0, float(spec["h"]) * 0.6, 0), dir)
		return pivot
	# Oś obrotu: wzdłuż przęsła, przewraca się na tę stronę, w którą jedzie auto.
	var along: Vector3 = t0.basis.z.normalized()
	var side: Vector3 = Vector3.UP.cross(along).normalized()
	var sgn: float = 1.0 if side.dot(dir) >= 0.0 else -1.0
	var axis: Vector3 = along * sgn
	var slide: float = clampf(speed * 0.12, 0.3, 1.6)
	var fall: Callable = _set_fall.bind(pivot, axis, rng.randf_range(-0.12, 0.12))
	tw.tween_method(fall, 0.0, deg_to_rad(86.0), clampf(0.8 - speed * 0.03, 0.35, 0.7)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(pivot, "global_position", t0.origin + dir * slide, 0.5) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_method(fall, deg_to_rad(86.0), deg_to_rad(80.0), 0.08) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_method(fall, deg_to_rad(80.0), deg_to_rad(88.0), 0.12) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return pivot


func _set_fall(angle: float, pivot: Node3D, axis: Vector3, twist: float) -> void:
	if is_instance_valid(pivot):
		pivot.global_basis = Basis(axis, angle) * Basis(Vector3.UP, twist * clampf(angle / 1.5, 0.0, 1.0))


func _leaves(at: Vector3, dir: Vector3) -> void:
	if _leaf_mat == null:
		_leaf_mat = StandardMaterial3D.new()
		_leaf_mat.albedo_color = Color(0.25, 0.5, 0.2)
		_leaf_mat.roughness = 1.0
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 28
	p.lifetime = 1.2
	p.explosiveness = 0.9
	p.direction = (dir + Vector3.UP).normalized()
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -6.0, 0)
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.1
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = _leaf_mat
	p.mesh = mesh
	add_child(p)
	p.global_position = at
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
