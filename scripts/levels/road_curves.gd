class_name RoadCurves
extends RefCounted
## Zakręty miasta: łuki o dużym promieniu w miejscu ciasnych kafli i esy (ulica przeskakuje o jeden rząd modułów).
##
## Ulica nadal idzie po modułach siatki (WorldGenerator._road_mask) - moduły łuku mają wyloty jak kafel zakrętu,
## więc ruch uliczny widzi zwykłą drogę. Inna jest tylko oś jezdni: `leg_points` daje ją autom, a `build` wygina
## wzdłuż niej kafel "ulica_pas". Miejsca odcięte przez łuk to moduły CORNER (zieleńce).
## Układ łuku: x od skrzyżowania wzdłuż ulicy `da`, y wzdłuż ulicy `db` (obie wychodzą z narożnika).

const M: float = WorldGenerator.M
const STEP: float = 0.75
const CORNERS: int = 11          ## tyle skrzyżowań zamieniamy na zakręty (oprócz tych, które wyjdą same)
const BENDS: int = 4             ## tyle długich prostych próbujemy zamienić w esy
const BEND_R: float = 22.5       ## es: przesunięcie o 9 m na 27 m drogi

var gen: WorldGenerator
var curves: Array = []           ## [{mods, pts (PackedVector2Array), cum, r}]
var at: Dictionary = {}          ## moduł -> [numer łuku, s od, s do, kierunek wjazdu, kierunek wyjazdu]
var corners: Dictionary = {}     ## moduły zieleńców przy łukach -> true
var used: Dictionary = {}        ## koniec odcinka ulicy [węzeł, kierunek] -> ile modułów od węzła zajmuje łuk
var bent: Dictionary = {}        ## odcinki ulic (klucz _edge_key) zajęte przez es: bez różnicy poziomów


func _init(generator: WorldGenerator) -> void:
	gen = generator


# --- Plan sieci: skrzyżowania zamienione na zakręty i długie proste ------------------------------

## Usuwa ulice tak, żeby powstały zakręty (dwa wyloty pod kątem prostym) i proste przelotowe (es).
func shape_network() -> void:
	var nodes: Array[Vector2i] = []
	for i in range(1, gen._xl.size() - 1):
		for j in range(1, gen._zl.size() - 1):
			if not _near_hq(Vector2i(i, j), 1) and not (gen.river != null and gen.river.touches(Vector2i(i, j))):
				nodes.append(Vector2i(i, j))
	for k in range(nodes.size() - 1, 0, -1):
		var r: int = gen._rng.randi_range(0, k)
		var t: Vector2i = nodes[k]
		nodes[k] = nodes[r]
		nodes[r] = t
	var taken: Array[Vector2i] = []
	var left: Array[int] = [CORNERS, BENDS]
	for n: Vector2i in nodes:
		if left[0] + left[1] <= 0:
			break
		if taken.any(func(o: Vector2i) -> bool: return absi(o.x - n.x) + absi(o.y - n.y) < 2):
			continue
		var kind: int = 0 if left[0] > 0 and (left[1] <= 0 or gen._rng.randf() < 0.65) else 1
		var keeps: Array = [WorldGenerator.N | WorldGenerator.E, WorldGenerator.E | WorldGenerator.S, WorldGenerator.S | WorldGenerator.W,
				WorldGenerator.W | WorldGenerator.N] if kind == 0 else [WorldGenerator.N | WorldGenerator.S, WorldGenerator.E | WorldGenerator.W]
		var first: int = gen._rng.randi_range(0, keeps.size() - 1)
		for k in keeps.size():
			if _keep_only(n, keeps[(first + k) % keeps.size()]):
				taken.append(n)
				left[kind] -= 1
				break


## Zostawia przy węźle tylko wyloty `keep`; cofa, gdy sieć się rozpada albo robi się ślepa uliczka.
func _keep_only(n: Vector2i, keep: int) -> bool:
	var mask: int = gen._node_mask(n)
	if mask & keep != keep:
		return false
	var gone: Array = []
	for d: int in WorldGenerator.DIRS:
		if mask & d and not keep & d:
			var dict: Dictionary = gen._h if d in [WorldGenerator.E, WorldGenerator.W] else gen._v
			var key: Vector2i = n if d in [WorldGenerator.E, WorldGenerator.S] else n + WorldGenerator.DIRS[d]
			if _hq_edge(dict == gen._h, key):
				_restore(gone)
				return false
			dict.erase(key)
			gone.append([dict, key])
			if gen._degree(n + WorldGenerator.DIRS[d]) < 2:
				_restore(gone)
				return false
	if not gone.is_empty() and not gen._connected():
		_restore(gone)
		return false
	return true


func _restore(gone: Array) -> void:
	for g: Array in gone:
		(g[0] as Dictionary)[g[1]] = true


func _near_hq(n: Vector2i, r: int) -> bool:
	var a := Vector2i(gen._xl.find(0), gen._zl.find(0))
	return n.x >= a.x - r + 1 and n.x <= a.x + r and n.y >= a.y - r + 1 and n.y <= a.y + r


func _hq_edge(horizontal: bool, key: Vector2i) -> bool:
	var a := Vector2i(gen._xl.find(0), gen._zl.find(0))
	return key in ([a, a + Vector2i(0, 1)] if horizontal else [a, a + Vector2i(1, 0)])


# --- Łuki ------------------------------------------------------------------------------------------

## Po _mark_roads(): zamienia kafle zakrętów i proste przelotowe na łuki.
func plan() -> void:
	for i in gen._xl.size():
		for j in gen._zl.size():
			var n := Vector2i(i, j)
			var mask: int = gen._node_mask(n)
			if gen._bits(mask) != 2 or _near_hq(n, 1):
				continue
			if mask == (WorldGenerator.N | WorldGenerator.S) or mask == (WorldGenerator.E | WorldGenerator.W):
				continue
			var ds: Array[int] = []
			for d: int in WorldGenerator.DIRS:
				if mask & d:
					ds.append(d)
			_corner(n, ds[0], ds[1])
	for i in range(1, gen._xl.size() - 1):
		for j in range(1, gen._zl.size() - 1):
			var n := Vector2i(i, j)
			var mask: int = gen._node_mask(n)
			if _near_hq(n, 2) or (gen.river != null and gen.river.touches(n)):
				continue
			if mask == (WorldGenerator.E | WorldGenerator.W):
				_bend(n, WorldGenerator.E)
			elif mask == (WorldGenerator.N | WorldGenerator.S):
				_bend(n, WorldGenerator.S)


## Ile zwykłych modułów ma ulica z węzła `n` w stronę `d` (bez zajętych przez łuki).
func free_modules(n: Vector2i, d: int) -> int:
	var line: Array[int] = gen._xl if d in [WorldGenerator.E, WorldGenerator.W] else gen._zl
	var a: int = n.x if d in [WorldGenerator.E, WorldGenerator.W] else n.y
	var b: int = a + (1 if d in [WorldGenerator.E, WorldGenerator.S] else -1)
	return absi(line[b] - line[a]) - 1 - _used(n, d) - _used(n + WorldGenerator.DIRS[d], SuburbBuilder.opposite(d))


func _used(n: Vector2i, d: int) -> int:
	return int(used.get(Vector3i(n.x, n.y, d), 0))


func _module(n: Vector2i) -> Vector2i:
	return Vector2i(gen._xl[n.x], gen._zl[n.y])


func _corner(n: Vector2i, a: int, b: int) -> void:
	var c: Vector2i = _module(n)
	var da: Vector2i = WorldGenerator.DIRS[a]
	var db: Vector2i = WorldGenerator.DIRS[b]
	var ring: bool = n.x == 0 or n.y == 0 or n.x == gen._xl.size() - 1 or n.y == gen._zl.size() - 1
	var room: int = mini(free_modules(n, a), free_modules(n, b))
	var k: int = 2 if room >= 3 and not ring else 1
	if room < 2:
		return
	var inner: Array[Vector2i] = [c + da + db]
	if k == 2:
		inner.append_array([c + da * 2 + db, c + da + db * 2])
	if gen.river != null and (gen.river.bridge_node(n) or inner.any(gen.river._wet_module)):
		return
	for m: Vector2i in inner:
		if gen._type.has(m) or gen._module_rect(m).intersects(WorldGenerator.HQ_RECT):
			return
	var r: float = M * (k + 0.5)
	var pts := PackedVector2Array()
	var steps: int = ceili(r * PI * 0.5 / STEP)
	for i in steps + 1:
		var t: float = PI * 0.5 * i / steps
		pts.append(_center(c) + Vector2(da) * (r - r * sin(t)) + Vector2(db) * (r - r * cos(t)))
	var mods: Array[Vector2i]
	if k == 1:
		mods = [c + da, c, c + db]
		corners[inner[0]] = true
	else:
		mods = [c + da * 2, c + da, c + da + db, c + db, c + db * 2]
		gen._type.erase(c)
		gen._road_mask.erase(c)
		for m: Vector2i in [c, inner[1], inner[2]]:
			corners[m] = true
	used[Vector3i(n.x, n.y, a)] = k
	used[Vector3i(n.x, n.y, b)] = k
	_add(mods, pts, r, SuburbBuilder.opposite(a), b)
	curves[-1]["arcs"] = [_arc(_center(c) + Vector2(da + db) * r, r, -Vector2(da + db), PI * 0.25, pts)]


## Es: ulica przez skrzyżowanie bez bocznych wylotów przeskakuje na sąsiedni rząd modułów i wraca.
func _bend(n: Vector2i, d: int) -> void:
	var back: int = SuburbBuilder.opposite(d)
	var na: Vector2i = n + WorldGenerator.DIRS[back]
	var nb: Vector2i = n + WorldGenerator.DIRS[d]
	var a: Vector2i = _module(na)
	var along: Vector2i = WorldGenerator.DIRS[d]
	var length: int = absi((_module(nb) - a).x + (_module(nb) - a).y)
	var s: int = _used(na, d) + 2
	var e: int = length - 2 - _used(nb, back)
	if e - s < 6:
		s -= 1
	if e - s < 6:
		e += 1
	if e - s < 6 or edge_bent(n, d) or edge_bent(n, back) or _used(n, d) > 0 or _used(n, back) > 0:
		return
	var sides: Array = [WorldGenerator.N, WorldGenerator.S] if d == WorldGenerator.E else [WorldGenerator.E, WorldGenerator.W]
	if gen._rng.randf() < 0.5:
		sides.reverse()
	for side: int in sides:
		var up: Vector2i = WorldGenerator.DIRS[side]
		var clear: bool = true
		for x in range(s - 1, e + 2):
			for y in [1, 2]:
				var m: Vector2i = a + along * x + up * y
				if gen._type.has(m) or corners.has(m) or gen._module_rect(m).intersects(WorldGenerator.HQ_RECT.grow(M)):
					clear = false
		if not clear:
			continue
		for x in range(s + 2, e - 1):
			var m: Vector2i = a + along * x
			gen._type.erase(m)
			gen._road_mask.erase(m)
			gen._type[m + up] = WorldGenerator.ROAD
			gen._road_mask[m + up] = d | back
		for x: int in [s + 1, e - 1]:
			gen._type[a + along * x + up] = WorldGenerator.ROAD
		_half_bend(a + along * s, along, up, d, side)
		_half_bend(a + along * e, -along, up, back, side)
		for m: Vector2i in [a + along * s + up, a + along * (s + 2), a + along * (e - 2), a + along * e + up]:
			corners[m] = true
		bent[_edge_key(na, d)] = true
		bent[_edge_key(n, d)] = true
		return


## Połowa esa: 3 moduły wzdłuż ulicy, w połowie drogi na sąsiedni rząd.
func _half_bend(m0: Vector2i, along: Vector2i, up: Vector2i, d: int, side: int) -> void:
	var from: Vector2 = _center(m0) - Vector2(along) * M * 0.5
	var half: float = asin(13.5 / BEND_R)
	var pts := PackedVector2Array()
	var steps: int = ceili(half * BEND_R / STEP)
	for i in steps + 1:
		var t: float = half * i / steps
		pts.append(from + Vector2(along) * BEND_R * sin(t) + Vector2(up) * BEND_R * (1.0 - cos(t)))
	for i in range(steps - 1, -1, -1):
		var p: Vector2 = pts[i] - from
		pts.append(from + Vector2(along) * 27.0 + Vector2(up) * M - p)
	_add([m0, m0 + along, m0 + along + up, m0 + along * 2 + up], pts, BEND_R, d, d)
	var tilt: Vector2 = Vector2(along) * sin(half * 0.5) - Vector2(up) * cos(half * 0.5)
	curves[-1]["arcs"] = [_arc(from + Vector2(up) * BEND_R, BEND_R, tilt, half * 0.5, pts.slice(0, steps + 1)),
			_arc(from + Vector2(along) * 27.0 + Vector2(up) * (M - BEND_R), BEND_R, -tilt, half * 0.5, pts.slice(steps))]


## Kawałek okręgu dla CityPaths: [środek, promień, kierunek połowy, cosinus połowy kąta, początek, koniec, prostokąt z chodnikiem].
static func _arc(o: Vector2, r: float, mid: Vector2, half: float, pts: PackedVector2Array) -> Array:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		box = box.expand(p)
	return [o, r, mid.normalized(), cos(half), pts[0], pts[-1], box.grow(CityPaths.BAND)]


func _add(mods: Array, pts: PackedVector2Array, r: float, din: int, dout: int) -> void:
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum.append(cum[k - 1] + pts[k - 1].distance_to(pts[k]))
	var idx: int = curves.size()
	# Końce patrzą dokładnie wzdłuż ulicy: kierunek z samych punktów był przekręcony o stopień i na styku z prostym kaflem ziała szpara.
	curves.append({"mods": mods, "pts": pts, "cum": cum, "r": r, "t0": Vector2(WorldGenerator.DIRS[din]), "t1": Vector2(WorldGenerator.DIRS[dout])})
	# Granice modułów na osi: tam, gdzie najbliższy środek przeskakuje na następny moduł łuku.
	var k: int = 0
	var s0: float = 0.0
	var enter: int = din
	for i in mods.size():
		var s1: float = cum[-1]
		var out: int = dout
		if i < mods.size() - 1:
			out = _dir_of((mods[i + 1] as Vector2i) - (mods[i] as Vector2i))
			var edge: Vector2 = (_center(mods[i]) + _center(mods[i + 1])) * 0.5
			var n := Vector2((mods[i + 1] as Vector2i) - (mods[i] as Vector2i))
			while k < pts.size() - 1 and (pts[k] - edge).dot(n) < 0.0:
				k += 1
			s1 = cum[k]
		at[mods[i]] = [idx, s0, s1, enter, out]
		gen._type[mods[i]] = WorldGenerator.ROAD
		gen._road_mask[mods[i]] = SuburbBuilder.opposite(enter) | out
		s0 = s1
		enter = out


static func _dir_of(v: Vector2i) -> int:
	for d: int in WorldGenerator.DIRS:
		if WorldGenerator.DIRS[d] == v:
			return d
	return 0


static func _edge_key(n: Vector2i, d: int) -> Vector3i:
	if d in [WorldGenerator.W, WorldGenerator.N]:
		n += WorldGenerator.DIRS[d]
		d = SuburbBuilder.opposite(d)
	return Vector3i(n.x, n.y, d)


func edge_bent(n: Vector2i, d: int) -> bool:
	return bent.has(_edge_key(n, d))


func _center(m: Vector2i) -> Vector2:
	return gen._center2(m)


# --- Oś jezdni ---------------------------------------------------------------------------------------

## [punkt, kierunek] na osi łuku `c` w odległości s.
static func sample(c: Dictionary, s: float) -> Array:
	var cum: PackedFloat32Array = c["cum"]
	var pts: PackedVector2Array = c["pts"]
	var k: int = clampi(cum.bsearch(s), 1, pts.size() - 1)
	var t: float = (s - cum[k - 1]) / maxf(cum[k] - cum[k - 1], 0.001)
	var d0: Vector2 = pts[k] - pts[maxi(k - 2, 0)]
	var d1: Vector2 = pts[mini(k + 1, pts.size() - 1)] - pts[k - 1]
	if k == 1:
		d0 = c.get("t0", d0)
	if k == pts.size() - 1:
		d1 = c.get("t1", d1)
	return [pts[k - 1].lerp(pts[k], t), d0.normalized().lerp(d1.normalized(), clampf(t, 0.0, 1.0)).normalized()]


## Tor pasa ruchu przez moduł łuku (oś + `lane` w prawo od kierunku jazdy) i prędkość na łuku.
func leg_points(m: Vector2i, din: int, lane: float) -> PackedVector3Array:
	var a: Array = at[m]
	var c: Dictionary = curves[a[0]]
	var forward: bool = din == int(a[3])
	var s0: float = a[1]
	var s1: float = a[2]
	var n: int = maxi(2, ceili((s1 - s0) / 2.0))
	var out := PackedVector3Array()
	for k in n + 1:
		var q: Array = sample(c, lerpf(s0, s1, float(k) / n) if forward else lerpf(s1, s0, float(k) / n))
		var dir: Vector2 = q[1] if forward else -(q[1] as Vector2)
		var p: Vector2 = (q[0] as Vector2) + Vector2(-dir.y, dir.x) * lane
		out.append(Vector3(p.x, 0.0, p.y))
	return out


func radius(m: Vector2i) -> float:
	return curves[at[m][0]]["r"]


## Odległość punktu od osi najbliższego łuku w okolicy modułu (duża liczba, gdy łuku nie ma).
func distance(p: Vector2) -> float:
	var best: float = INF
	for c: Dictionary in curves:
		var pts: PackedVector2Array = c["pts"]
		if p.distance_to(pts[pts.size() / 2]) > 40.0:
			continue
		for q: Vector2 in pts:
			best = minf(best, p.distance_to(q))
	return best


# --- Budowa ------------------------------------------------------------------------------------------

func build() -> void:
	for c: Dictionary in curves:
		var total: float = c["cum"][-1]
		sweep(func(s: float) -> Array: return sample(c, s), total)


## Wygina kafel "ulica_pas" wzdłuż osi: `axis`(s) -> [punkt XZ, kierunek], wysokość z terenu.
func sweep(axis: Callable, length: float) -> void:
	var path: String = CityDecorCatalog.path("ulica_pas")
	if _strip.is_empty():
		var model: Node3D = (load(path) as PackedScene).instantiate()
		for mi: MeshInstance3D in gen._meshes(model):
			for k in mi.mesh.get_surface_count():
				_strip.append([mi.mesh.surface_get_arrays(k), gen._relative(mi, model)])
		model.free()
	for k in ceili(length / 0.4) + 1:   # nic nie wyrasta przez jezdnię i chodnik łuku (mapa zakrycia CityGrass)
		var q: Array = axis.call(minf(k * 0.4, length))
		var dir: Vector2 = q[1]
		gen.grass.cover_box(Vector3(q[0].x, 1.0, q[0].y), Basis(Vector3.UP, atan2(dir.x, dir.y)), Vector3(M + CityGrass.CELL, 2.5, 0.9), Color.WHITE)
	var pieces: int = maxi(1, roundi(length / M))
	var mesh := ArrayMesh.new()
	for src: Array in _strip:
		var sv: PackedVector3Array = src[0][Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = src[0][Mesh.ARRAY_NORMAL]
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var idx := PackedInt32Array()
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		for ch: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			if src[0][ch] != null:
				var joined = src[0][ch].duplicate()
				for piece in range(1, pieces):
					joined.append_array(src[0][ch])
				out[ch] = joined
		for piece in pieces:
			var base: int = verts.size()
			for v in sv.size():
				var p: Vector3 = (src[1] as Transform3D) * sv[v]
				var q: Array = _frame(axis, length * (piece + (p.z + M * 0.5) / M) / pieces, length)
				var b: Basis = q[1]
				verts.append((q[0] as Vector3) + b.x * p.x + Vector3.UP * (p.y + 0.0025))   # proste kafle leżą na 0,004 - na zakładce nie mrugają
				norms.append((b * ((src[1] as Transform3D).basis * sn[v])).normalized())
			for i: int in src[0][Mesh.ARRAY_INDEX]:
				idx.append(base + i)
		out[Mesh.ARRAY_VERTEX] = verts
		out[Mesh.ARRAY_NORMAL] = norms
		out[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_frames.clear()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = CityDecorCatalog.material(path)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen.add_child(node)


var _strip: Array = []
var _frames: Dictionary = {}


func _frame(axis: Callable, s: float, length: float) -> Array:
	var key: int = roundi(s * 100.0)
	if not _frames.has(key):
		var q: Array = axis.call(clampf(s, 0.0, length))
		var p: Vector2 = q[0]
		var d: Vector2 = q[1]
		var up := func(o: Vector2) -> float: return gen.ground_y(Vector3(o.x, 0, o.y))
		var slope: float = (up.call(p + d * 0.75) - up.call(p - d * 0.75)) / 1.5
		var f := Vector3(d.x, slope, d.y).normalized()
		var x := Vector3.UP.cross(Vector3(d.x, 0, d.y))
		_frames[key] = [Vector3(p.x, up.call(p), p.y), Basis(x, f.cross(x), f)]
	return _frames[key]
