class_name GardenProps
extends Node3D
## Rzeczy w ogrodach przedmieść, które reagują na auta - nie są twardą ścianą.
##
## Rodzaje zachowań (Kind):
##  KNOCK  - śmietniki, grille, skrzynki na listy, donice, meble ogrodowe: auto je przesuwa albo
##           wybija (zamieniają się w luźny kawałek z fizyką, który toczy się i przewraca);
##           wracają na miejsce po RESPAWN_AFTER s, gdy nikt nie patrzy (jak latarnie/płoty).
##           Graczy zatrzymują jak zwykły przedmiot (warstwa PROP_LAYER - auta jej nie widzą).
##  BEND   - młode drzewka: auto przejeżdża, drzewko ugina się pod nim i sprężynuje z powrotem.
##  SHAKE  - duże drzewa: twardy pień (jak dotąd), ale po uderzeniu korona się trzęsie i sypie liśćmi.
##  SQUASH - krzaki: zgniatają się pod kołami i powoli odrastają.
##
## Oszczędnie:
##  - rysowanie: MultiMesh na kwadrat CHUNK m i rodzaj (jak płoty), zanikanie z odległością,
##  - kolizje: jedno pudełko na rzecz w ciałach statycznych po kwadratach,
##  - zderzenia: tylko jadące pojazdy; komórki CELL m pod obrysem pojazdu + szybkie odrzucenie
##    po odległości (zwykle kilka rzeczy do sprawdzenia na auto, zero na środku jezdni),
##  - animacje: tylko aktywne instancje (kilka naraz), reszta stoi w MultiMesh,
##  - wybite kawałki: najwyżej MAX_DEBRIS fizycznych naraz (starsze zamarzają).
##
## SIEĆ: wybicie (KNOCK) i powrót rozstrzyga host (RPC do wszystkich). Lot kawałka liczy każdy
## u siebie (to tylko wygląd - kawałek nie wpływa na auta ani graczy). Uginanie, trzęsienie
## i zgniatanie każdy liczy sam z pozycji aut (te są u wszystkich), bez wysyłania czegokolwiek.

enum Kind { KNOCK, BEND, SHAKE, SQUASH }

const PROP_LAYER: int = 1 << 12    ## warstwa 13: rzeczy ogrodowe - zatrzymują graczy, nie auta
const CHUNK: float = 72.0
const CELL: float = 4.0
const BODY_CHUNK: float = 36.0
const MIN_SPEED: float = 0.6       ## [m/s] wolniej auto niczego nie rusza
const SHAKE_SPEED: float = 2.5     ## [m/s] od tej prędkości drzewo się trzęsie
const RESPAWN_AFTER: float = 40.0
const RESPAWN_FAR: float = 30.0
const MAX_DEBRIS: int = 32
const MAX_LEAVES: int = 10
const DEBRIS_MASK: int = 1 | 2     ## świat (też auta) i gracze - wybity kawałek się od nich odbija

## nazwa -> {parts: [[siatka, transform lokalny, materiał]], kind, box: AABB, mass, fade, solid, slow}
var types: Dictionary = {}

var _type: PackedStringArray = []
var _xf: Array[Transform3D] = []
var _box: Array[AABB] = []         ## kolizja w układzie rzeczy (bez skali), metry
var _r: PackedFloat32Array = []    ## promień trafienia [m]
var _shapes: Array = []            ## numer -> CollisionShape3D albo null
var _mms: Dictionary = {}          ## "kwadrat|rodzaj" -> [MultiMesh na część]
var _slot: Array = []              ## numer -> [klucz MultiMesh, indeks instancji]
var _grid: Dictionary = {}         ## komórka -> PackedInt32Array numerów
var _max_r: float = 0.0

var _knocked: Dictionary = {}      ## numer -> {"t": czas, "body": RigidBody3D}
var _debris: Array[RigidBody3D] = []
var _anims: Dictionary = {}        ## numer -> {kind, axis, amp, hold, cur, rel_t, rel_a}
var _cool: Dictionary = {}         ## numer -> czas, do którego nie reagujemy ponownie
var _prev: Dictionary = {}         ## id pojazdu -> pozycja z poprzedniej klatki (prędkość u klientów)
var _extents: Dictionary = {}
var _time: float = 0.0
var _respawn_timer: float = 1.0
var _leaves_alive: int = 0
var _leaf_mat: StandardMaterial3D
var _leaf_mesh: BoxMesh
var _debris_phys: PhysicsMaterial


func define(type: String, parts: Array, kind: int, box: AABB, mass: float = 10.0, fade: float = 110.0,
		solid: bool = true, slow: float = 0.97) -> void:
	types[type] = {"parts": parts, "kind": kind, "box": box, "mass": mass, "fade": fade,
			"solid": solid, "slow": slow}


func has_type(type: String) -> bool:
	return types.has(type)


## Rzecz rodzaju `type` w miejscu `t` (obrót wokół pionu + jednolita skala). `shape` - kolizja
## w metrach w układzie rzeczy (domyślnie pudełko rodzaju razy skala), `hit_r` - promień, w którym
## auto ją "łapie" (domyślnie z kolizji).
func add(type: String, t: Transform3D, shape: AABB = AABB(), hit_r: float = -1.0) -> void:
	if not types.has(type):
		return
	var spec: Dictionary = types[type]
	var s: float = t.basis.get_scale().x
	if not shape.has_volume():
		var b: AABB = spec["box"]
		shape = AABB(b.position * s, b.size * s)
	if hit_r < 0.0:
		hit_r = maxf(maxf(absf(shape.position.x), absf(shape.end.x)), maxf(absf(shape.position.z), absf(shape.end.z)))
	_type.append(type)
	_xf.append(t)
	_box.append(shape)
	_r.append(hit_r)
	_max_r = maxf(_max_r, hit_r)


func count() -> int:
	return _type.size()


## Po wygenerowaniu miasta: rysowanie, kolizje, siatka do zderzeń.
func build() -> void:
	var by_key: Dictionary = {}
	for i in _type.size():
		var o: Vector3 = _xf[i].origin
		var key: String = "%d|%d|%s" % [floori(o.x / CHUNK), floori(o.z / CHUNK), _type[i]]  # rodzaj na końcu (ma "|")
		if not by_key.has(key):
			by_key[key] = []
		_slot.append([key, (by_key[key] as Array).size()])
		(by_key[key] as Array).append(i)
	var keys: Array = by_key.keys()
	keys.sort()
	for key: String in keys:
		var ids: Array = by_key[key]
		var spec: Dictionary = types[key.split("|", true, 2)[2]]
		var list: Array = []
		for part: Array in spec["parts"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = ids.size()
			for k in ids.size():
				mm.set_instance_transform(k, _xf[ids[k]] * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if part[2] != null:
				mmi.material_override = part[2]
			if float(spec["fade"]) > 0.0:
				mmi.visibility_range_end = spec["fade"]
				mmi.visibility_range_end_margin = 25.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
			list.append(mm)
		_mms[key] = list
	var bodies: Dictionary = {}
	for i in _type.size():
		var spec: Dictionary = types[_type[i]]
		var kind: int = spec["kind"]
		var layer: int = 0
		if kind == Kind.SHAKE:
			layer = 1                       # duże drzewo: twarde dla wszystkich
		elif kind == Kind.BEND or (kind == Kind.KNOCK and bool(spec["solid"])):
			layer = PROP_LAYER              # zatrzymuje graczy, auta przejeżdżają
		var o: Vector3 = _xf[i].origin
		if layer != 0:
			var bkey := Vector3i(floori(o.x / BODY_CHUNK), floori(o.z / BODY_CHUNK), layer)
			var body: StaticBody3D = bodies.get(bkey)
			if body == null:
				body = StaticBody3D.new()
				body.name = "PropBody_%d_%d_%d" % [bkey.x, bkey.y, layer]
				body.collision_layer = layer
				body.collision_mask = 0
				add_child(body)
				bodies[bkey] = body
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = _box[i].size
			cs.shape = box
			cs.transform = Transform3D(_xf[i].basis.orthonormalized(), o + _xf[i].basis.orthonormalized() * _box[i].get_center())
			body.add_child(cs)
			_shapes.append(cs)
		else:
			_shapes.append(null)
		var c := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		if not _grid.has(c):
			_grid[c] = PackedInt32Array()
		var arr: PackedInt32Array = _grid[c]
		arr.append(i)
		_grid[c] = arr
	set_process(false)


func is_knocked(i: int) -> bool:
	return _knocked.has(i)


# --- Zderzenia (każdy u siebie; wybicie - host) --------------------------------------------------

func _physics_process(delta: float) -> void:
	_time += delta
	if _type.is_empty():
		return
	var server: bool = multiplayer.is_server()
	var traffic: Node = get_parent().get_node_or_null("Traffic")
	var prev: Dictionary = {}
	for node in get_tree().get_nodes_in_group("vehicles"):
		_check_vehicle(node as RigidBody3D, delta, server, prev)
	if traffic != null:
		for car in (traffic.get("cars") as Dictionary).values():
			_check_vehicle(car as RigidBody3D, delta, server, prev)
	_prev = prev
	if server:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_timer = 1.0
			_try_respawn(traffic)


func _check_vehicle(v: RigidBody3D, delta: float, server: bool, prev: Dictionary) -> void:
	if v == null or not is_instance_valid(v):
		return
	var pos: Vector3 = v.global_position
	var id: int = v.get_instance_id()
	prev[id] = pos
	var vel: Vector3 = v.linear_velocity
	if v.freeze:  # u klienta auto jest kinematyczne (ruch z sieci) - prędkość z przesunięcia
		if not _prev.has(id) or delta <= 0.0:
			return
		vel = (pos - (_prev[id] as Vector3)) / delta
	var speed: float = Vector2(vel.x, vel.z).length()
	if speed < MIN_SPEED or speed > 80.0:
		return
	var ext: Vector2 = _vehicle_extents(v)
	var reach: float = ext.length() + _max_r
	var x0: int = floori((pos.x - reach) / CELL)
	var x1: int = floori((pos.x + reach) / CELL)
	var z0: int = floori((pos.z - reach) / CELL)
	var z1: int = floori((pos.z + reach) / CELL)
	var inv: Transform3D
	var have_inv: bool = false
	var now: float = _time
	for cx in range(x0, x1 + 1):
		for cz in range(z0, z1 + 1):
			var ids: Variant = _grid.get(Vector2i(cx, cz))
			if ids == null:
				continue
			for i: int in ids:
				var o: Vector3 = _xf[i].origin
				var dx: float = o.x - pos.x
				var dz: float = o.z - pos.z
				if dx * dx + dz * dz > reach * reach:
					continue
				if _knocked.has(i) or float(_cool.get(i, -1.0)) > now:
					continue
				var spec: Dictionary = types[_type[i]]
				var kind: int = spec["kind"]
				if kind == Kind.KNOCK and not server:
					continue
				if kind == Kind.SHAKE and speed < SHAKE_SPEED:
					continue
				if not have_inv:
					inv = v.global_transform.affine_inverse()
					have_inv = true
				var local: Vector3 = inv * (o + Vector3(0, 0.5, 0))
				var r: float = _r[i]
				if absf(local.x) > ext.x + r or absf(local.z) > ext.y + r or local.y < -2.0 or local.y > 2.5:
					continue
				var dir := Vector3(vel.x, 0.0, vel.z) / speed
				match kind:
					Kind.KNOCK:
						if not v.freeze:
							v.linear_velocity = v.linear_velocity * float(spec["slow"])
						if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
							_rpc_knock(i, vel, pos)
						else:
							_rpc_knock.rpc(i, vel, pos)
					Kind.BEND:
						_animate(i, kind, dir, clampf(0.45 + speed * 0.03, 0.45, 1.0), 0.25)
						_cool[i] = now + 0.12
					Kind.SHAKE:
						_animate(i, kind, dir, clampf(speed * 0.012, 0.035, 0.12), 0.0)
						_cool[i] = now + 1.2
					Kind.SQUASH:
						_animate(i, kind, dir, clampf(0.45 + speed * 0.02, 0.45, 0.7), 0.25)
						_cool[i] = now + 0.12


func _vehicle_extents(v: RigidBody3D) -> Vector2:
	var id: int = v.get_instance_id()
	if _extents.has(id):
		return _extents[id]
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
	_extents[id] = ext
	return ext


# --- Uginanie / trzęsienie / zgniatanie (tylko wygląd) --------------------------------------------

func _animate(i: int, kind: int, dir: Vector3, amp: float, hold: float) -> void:
	var axis: Vector3 = Vector3.UP.cross(dir).normalized()
	if axis.length_squared() < 0.5:
		axis = Vector3.RIGHT
	var st: Dictionary = _anims.get(i, {})
	var fresh: bool = st.is_empty() or float(st["rel_t"]) >= 0.0 and _time - float(st["rel_t"]) > 0.6
	if st.is_empty():
		st = {"cur": 0.0}
		_anims[i] = st
	st["kind"] = kind
	st["axis"] = axis
	st["amp"] = amp
	st["hold"] = _time + hold
	st["rel_t"] = -1.0
	if kind == Kind.SHAKE:
		st["cur"] = amp
	if fresh:
		var h: float = _box[i].end.y
		var top: Vector3 = _xf[i].origin + Vector3(0, maxf(h * 0.7, 0.6) if kind != Kind.SQUASH else 0.5, 0)
		_leaves(top, dir, kind == Kind.SHAKE)
	set_process(true)


func _process(delta: float) -> void:
	if _anims.is_empty():
		set_process(false)
		return
	var done: Array = []
	for i: int in _anims:
		var st: Dictionary = _anims[i]
		var kind: int = st["kind"]
		var cur: float = st["cur"]
		if _time < float(st["hold"]):
			cur = move_toward(cur, float(st["amp"]), delta * (9.0 if kind == Kind.BEND else 6.0))
		else:
			if float(st["rel_t"]) < 0.0:
				st["rel_t"] = _time
				st["rel_a"] = cur
			var e: float = _time - float(st["rel_t"])
			var a0: float = st["rel_a"]
			match kind:
				Kind.SQUASH:  # powoli odrasta (lekko sprężynując)
					cur = a0 * exp(-1.4 * e) * (1.0 + 0.15 * sin(e * 5.0))
					if e > 3.5:
						done.append(i)
				Kind.SHAKE:
					cur = a0 * exp(-2.2 * e) * cos(e * 14.0)
					if e > 2.2:
						done.append(i)
				_:
					cur = a0 * exp(-3.2 * e) * cos(e * 8.5)
					if e > 2.0:
						done.append(i)
		st["cur"] = cur
		_set_instance(i, _anim_transform(i, st))
	for i: int in done:
		_anims.erase(i)
		_set_instance(i, _xf[i])


func _anim_transform(i: int, st: Dictionary) -> Transform3D:
	var base: Transform3D = _xf[i]
	var cur: float = st["cur"]
	var axis: Vector3 = st["axis"]
	if int(st["kind"]) == Kind.SQUASH:
		var q: float = clampf(cur, -0.2, 0.8)
		return Transform3D(Basis(axis, q * 0.35) * Basis.from_scale(Vector3(1.0 + q * 0.3, 1.0 - q, 1.0 + q * 0.3)) * base.basis, base.origin)
	return Transform3D(Basis(axis, cur) * base.basis, base.origin)


func _set_instance(i: int, t: Transform3D) -> void:
	var list: Array = _mms[_slot[i][0]]
	var parts: Array = types[_type[i]]["parts"]
	for k in list.size():
		(list[k] as MultiMesh).set_instance_transform(_slot[i][1], t * (parts[k][1] as Transform3D))


func _leaves(at: Vector3, dir: Vector3, many: bool) -> void:
	if _leaves_alive >= MAX_LEAVES:
		return
	if _leaf_mat == null:
		_leaf_mat = StandardMaterial3D.new()
		_leaf_mat.albedo_color = Color(0.3, 0.55, 0.22)
		_leaf_mat.roughness = 1.0
		_leaf_mesh = BoxMesh.new()
		_leaf_mesh.size = Vector3.ONE
		_leaf_mesh.material = _leaf_mat
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 24 if many else 14
	p.lifetime = 1.6 if many else 1.0
	p.explosiveness = 0.85
	p.direction = (dir * 0.6 + Vector3.UP).normalized()
	p.spread = 80.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -3.5, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0 if many else 0.4
	p.mesh = _leaf_mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	_leaves_alive += 1
	p.finished.connect(_leaves_done.bind(p))


func _leaves_done(p: CPUParticles3D) -> void:
	_leaves_alive -= 1
	p.queue_free()


# --- Wybicie i powrót (host -> wszyscy) -----------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _rpc_knock(i: int, vel: Vector3, from: Vector3) -> void:
	if i < 0 or i >= _type.size() or _knocked.has(i):
		return
	if _shapes[i] != null:
		(_shapes[i] as CollisionShape3D).set_deferred("disabled", true)
	_set_instance(i, Transform3D(Basis().scaled(Vector3.ZERO), _xf[i].origin))
	_knocked[i] = {"t": _time, "body": _spawn_debris(i, vel, from)}


@rpc("authority", "call_local", "reliable")
func _rpc_restore(i: int) -> void:
	if not _knocked.has(i):
		return
	var body: RigidBody3D = _knocked[i]["body"]
	if body != null and is_instance_valid(body):
		_debris.erase(body)
		body.queue_free()
	_knocked.erase(i)
	if _shapes[i] != null:
		(_shapes[i] as CollisionShape3D).set_deferred("disabled", false)
	_set_instance(i, _xf[i])


## Wybita rzecz: luźny kawałek z fizyką (ta sama siatka), wyrzucony w stronę jazdy.
func _spawn_debris(i: int, vel: Vector3, from: Vector3) -> RigidBody3D:
	var spec: Dictionary = types[_type[i]]
	var base: Transform3D = _xf[i]
	var rot: Basis = base.basis.orthonormalized()
	var box: AABB = _box[i]
	var body_t := Transform3D(rot, base.origin + rot * box.get_center())
	var body := RigidBody3D.new()
	body.name = "Knocked%d" % i
	body.collision_layer = 0          # nikt się od niego nie odbija (auta, gracze) - tylko on od nich
	body.collision_mask = DEBRIS_MASK
	body.mass = spec["mass"]
	body.continuous_cd = true
	body.angular_damp = 1.5
	body.linear_damp = 0.3
	if _debris_phys == null:
		_debris_phys = PhysicsMaterial.new()
		_debris_phys.friction = 0.9
		_debris_phys.bounce = 0.15
	body.physics_material_override = _debris_phys
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(box.size.x, 0.12), maxf(box.size.y, 0.12), maxf(box.size.z, 0.12))
	cs.shape = shape
	body.add_child(cs)
	var to_body: Transform3D = body_t.affine_inverse() * base
	for part: Array in spec["parts"]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = to_body * (part[1] as Transform3D)
		if part[2] != null:
			mi.material_override = part[2]
		mi.visibility_range_end = maxf(float(spec["fade"]), 120.0)
		body.add_child(mi)
	add_child(body)
	body.global_transform = body_t
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919 + int(_time * 10.0)
	var h := Vector3(vel.x, 0.0, vel.z)
	var speed: float = h.length()
	var away := Vector3(base.origin.x - from.x, 0.0, base.origin.z - from.z)
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.ZERO
	if speed < 2.5:  # wolno: auto tylko przepycha (kawałek dostaje prędkość auta i trochę w bok)
		body.linear_velocity = h * rng.randf_range(1.05, 1.25) + away * 0.4 + Vector3(0, 0.3, 0)
		body.angular_velocity = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8
	else:
		var lift: float = clampf(speed * 0.3, 1.0, 5.5) * (0.6 if float(spec["mass"]) > 25.0 else 1.0)
		body.linear_velocity = h * rng.randf_range(1.0, 1.3) + away * speed * 0.25 + Vector3(0, lift, 0)
		var spin := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.4), rng.randf_range(-1, 1)).normalized()
		body.angular_velocity = spin * speed * rng.randf_range(0.35, 0.8)
	_debris.append(body)
	# Limit: najstarsze kawałki przestają być liczone (zostają, gdzie leżą).
	var active: int = 0
	for k in range(_debris.size() - 1, -1, -1):
		var d: RigidBody3D = _debris[k]
		if not is_instance_valid(d):
			_debris.remove_at(k)
			continue
		if d.freeze:
			continue
		active += 1
		if active > MAX_DEBRIS:
			d.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			d.freeze = true
	return body


func _try_respawn(traffic: Node) -> void:
	for i: int in _knocked.keys():
		if _time - float(_knocked[i]["t"]) < RESPAWN_AFTER:
			continue
		var o: Vector3 = _xf[i].origin
		var near: bool = false
		for id: int in Net.players:
			var p := Net.players[id] as Node3D
			if p != null and is_instance_valid(p) and p.global_position.distance_to(o) < RESPAWN_FAR:
				near = true
				break
		if near or not _spot_free(i):
			continue
		if traffic != null and traffic.has_method("seen_by_anyone"):
			var pts: Array[Vector3] = [o + Vector3(0, 0.6, 0)]
			var body: RigidBody3D = _knocked[i]["body"]
			if body != null and is_instance_valid(body):
				pts.append(body.global_position + Vector3(0, 0.3, 0))
			if traffic.call("seen_by_anyone", pts):
				continue
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_rpc_restore(i)
		else:
			_rpc_restore.rpc(i)


## Czy w miejscu rzeczy nic nie stoi (auto, gracz, przedmiot) - statyczny świat się nie liczy.
func _spot_free(i: int) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = _box[i].size + Vector3(0.3, 0.0, 0.3)
	q.shape = box
	var rot: Basis = _xf[i].basis.orthonormalized()
	q.transform = Transform3D(rot, _xf[i].origin + rot * _box[i].get_center() + Vector3(0, 0.05, 0))
	q.collision_mask = 1 | 2 | 4 | Ragdoll.RAGDOLL_LAYER
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if not (hit["collider"] is StaticBody3D):
			return false
	return true
