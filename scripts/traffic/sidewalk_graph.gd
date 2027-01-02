class_name SidewalkGraph
extends RefCounted
## Sieć chodników, po których chodzą piesi (PedestrianManager).
##
## Z WorldGenerator.walkways: każdy moduł działki przy ulicy ma odcinek chodnika wzdłuż tej
## ulicy (węzeł w środku i dwa końce). Końce łączą się z:
##  - sąsiednią działką przy tej samej ulicy (wspólny węzeł na granicy modułów),
##  - chodnikiem bocznej ulicy na rogu kwartału (wspólny węzeł w narożniku),
##  - chodnikiem kwartału po drugiej stronie zakrętu ulicy (wewnętrzny róg),
##  - chodnikiem wzdłuż łuku ulicy (_follow_curves): bez niego ludzie przy łukach krążyli w kółko przed dwoma domami,
## a jeśli nic z tego - chodnik się kończy (ślepy koniec, pieszy zawraca).
## Pasy (WorldGenerator.crossings): od środka chodnika do krawężnika, przez jezdnię po zebrze
## i dalej na chodnik po drugiej stronie - tylko gdy chodnik jest po obu stronach.
## Na koniec odcinki zablokowane przez coś twardego (budynek, drzewo, ławka) są usuwane.

## Miejsce czekania przed pasami: tyle od osi jezdni (tuż przy krawężniku) [m].
const CURB: float = 3.9
## Ślepy koniec chodnika: tyle od środka modułu wzdłuż ulicy [m].
const DEAD_END: float = 3.6
const SAMPLE_STEP: float = 0.45
## Chodnik łuku: tyle od osi jezdni i co tyle węzeł [m].
const CURVE_LINE: float = 3.75
const CURVE_STEP: float = 3.0
const CURVE_REACH: float = 13.0  ## ślepy koniec nie dalej niż tyle od łuku dostaje z nim połączenie
const BODY_RADIUS: float = 0.22

var pos: PackedVector3Array = PackedVector3Array()
var adj: Array = []            ## węzeł -> Array[int] sąsiadów
## Krawędź przejścia przez jezdnię: Vector2i(mniejszy, większy węzeł) -> moduł drogi z pasami.
var crossing: Dictionary = {}
## Węzeł przy krawężniku -> [moduł z pasami, węzeł po drugiej stronie jezdni].
var curb: Dictionary = {}
var _keys: Dictionary = {}
var _ground: Callable          ## WorldGenerator.ground_y


func size() -> int:
	return pos.size()


static func edge_key(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


func is_crossing(a: int, b: int) -> bool:
	return crossing.has(edge_key(a, b))


func build(gen: WorldGenerator) -> void:
	_ground = gen.ground_y
	var ways: Dictionary = gen.walkways
	var keys: Array = ways.keys()
	keys.sort()
	for key: Vector3i in keys:
		var m := Vector2i(key.x, key.y)
		var d: int = key.z
		var line: float = ways[key]
		var n: Vector3 = _v(d)
		var c: Vector3 = gen._center(m)
		var mid: int = _node("mid|%d|%d|%d" % [m.x, m.y, d], c + n * line)
		for e: int in _perp(d):
			var ev: Vector3 = _v(e)
			var end: int
			if _is_road(gen, m + WorldGenerator.DIRS[e]):
				# Róg kwartału: chodnik skręca w boczną ulicę (ten sam węzeł co tamten chodnik).
				var le: float = ways.get(Vector3i(m.x, m.y, e), WorldGenerator.WALK_LINE)
				var p: Vector3 = c + n * line + ev * le
				end = _node("corner|%d|%d|%d" % [m.x, m.y, d | e], p)
			else:
				var nb: Vector2i = m + WorldGenerator.DIRS[e]
				var nk := Vector3i(nb.x, nb.y, d)
				var q: Vector2i = m + WorldGenerator.DIRS[d] + WorldGenerator.DIRS[e]
				var qk := Vector3i(q.x, q.y, TrafficManager.opposite(e))
				if ways.has(nk):
					# Dalej ta sama ulica: wspólny węzeł na granicy modułów.
					var lm: float = (line + float(ways[nk])) * 0.5
					var lo: Vector2i = m if (m.x < nb.x or m.y < nb.y) else nb
					end = _node("edge|%d|%d|%d|%d" % [lo.x, lo.y, d, e | TrafficManager.opposite(e)], c + n * lm + ev * WorldGenerator.M * 0.5)
				elif _is_road(gen, m + WorldGenerator.DIRS[d]) and ways.has(qk):
					# Ulica skręca: przez narożnik modułu do chodnika po drugiej stronie zakrętu -
					# środkiem narożnego kwadratu chodnika (SuburbBuilder._bend_corners), nie przez
					# sam narożnik, gdzie zwykle stoi słupek płotu. Ten sam punkt liczy działka za zakrętem.
					var off: float = WorldGenerator.M * 0.5 - minf(line, float(ways[qk]))
					var corner: Vector3 = c + (n + ev) * WorldGenerator.M * 0.5 + (ev - n) * off
					var edge_pt: int = _node("in|%d|%d|%d|%d" % [m.x, m.y, d, e], c + n * line + ev * WorldGenerator.M * 0.5)
					end = _node(_point_key(corner), corner)
					_link(edge_pt, end)
					end = edge_pt
				else:
					end = _node("dead|%d|%d|%d|%d" % [m.x, m.y, d, e], c + n * line + ev * DEAD_END)
			_link(mid, end)

	_follow_curves(gen)

	# Przejścia dla pieszych.
	var roads: Array = gen.crossings.keys()
	roads.sort()
	for r: Vector2i in roads:
		var mask: int = gen._road_mask.get(r, 0)
		var sides: Array[int] = [WorldGenerator.N, WorldGenerator.S]
		if mask == (WorldGenerator.N | WorldGenerator.S):
			sides = [WorldGenerator.E, WorldGenerator.W]
		var mids: Array[int] = []
		for s: int in sides:
			var lot: Vector2i = r + WorldGenerator.DIRS[s]
			var mk: String = "mid|%d|%d|%d" % [lot.x, lot.y, TrafficManager.opposite(s)]
			if _keys.has(mk):
				mids.append(_keys[mk])
		if mids.size() < 2:
			continue  # chodnik tylko z jednej strony - nie ma dokąd przejść
		var c: Vector3 = gen._center(r)
		var ca: int = _node("curb|%d|%d|a" % [r.x, r.y], c + _v(sides[0]) * CURB)
		var cb: int = _node("curb|%d|%d|b" % [r.x, r.y], c + _v(sides[1]) * CURB)
		_link(mids[0], ca)
		_link(ca, cb)
		_link(cb, mids[1])
		crossing[edge_key(ca, cb)] = r
		curb[ca] = [r, cb]
		curb[cb] = [r, ca]


## Po obu stronach każdego łuku idzie chodnik. Łączą się z nim wszystkie ślepe końce w pobliżu.
func _follow_curves(gen: WorldGenerator) -> void:
	var made: PackedInt32Array = []
	for i in gen.curves.curves.size():
		var c: Dictionary = gen.curves.curves[i]
		var l: float = c["cum"][-1]
		var n: int = maxi(2, roundi(l / CURVE_STEP))
		for side: int in [-1, 1]:
			var last: int = -1
			for k in n + 1:
				var q: Array = RoadCurves.sample(c, l * k / n)
				var p: Vector2 = (q[0] as Vector2) + (q[1] as Vector2).orthogonal() * side * CURVE_LINE
				var at: int = _node("arc|%d|%d|%d" % [i, side, k], Vector3(p.x, 0.0, p.y))
				made.append(at)
				if last >= 0:
					_link(last, at)
				last = at
	for key: String in _keys.keys():
		if not key.begins_with("dead|"):
			continue
		var from: int = _keys[key]
		var best: int = -1
		var near: float = CURVE_REACH
		for to: int in made:
			var d: float = pos[from].distance_to(pos[to])
			if d < near and _dry(gen, pos[from], pos[to]):
				near = d
				best = to
		if best >= 0:
			_link(from, best)


## Prosta droga z `a` do `b` nie prowadzi przez jezdnię.
func _dry(gen: WorldGenerator, a: Vector3, b: Vector3) -> bool:
	var n: int = ceili(a.distance_to(b) / SAMPLE_STEP)
	for k in range(1, n):
		if gen.surface_at(a.lerp(b, float(k) / n)) == Surfaces.ASPHALT:
			return false
	return true


## Usuwa odcinki, na których stoi coś twardego (świat i rzeczy z ogrodów), oraz węzły bez
## połączeń. Wołać, gdy kolizje miasta są już w świecie fizyki.
func prune(space: PhysicsDirectSpaceState3D, mask: int) -> int:
	var sphere := SphereShape3D.new()
	sphere.radius = BODY_RADIUS
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.collision_mask = mask
	var removed: int = 0
	for a in pos.size():
		for b: int in (adj[a] as Array).duplicate():
			if b < a or crossing.has(edge_key(a, b)):
				continue
			var seg_len: float = pos[a].distance_to(pos[b])
			var steps: int = maxi(1, ceili(seg_len / SAMPLE_STEP))
			var blocked: bool = false
			for k in steps + 1:
				var p: Vector3 = pos[a].lerp(pos[b], float(k) / steps)
				for h: float in [0.55, 1.1]:
					q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, h, 0))
					if not space.intersect_shape(q, 1).is_empty():
						blocked = true
						break
				if blocked:
					break
			if blocked:
				(adj[a] as Array).erase(b)
				(adj[b] as Array).erase(a)
				removed += 1
	# Przejścia, z których nie da się zejść na chodnik, też znikają.
	for k: Vector2i in crossing.keys():
		for node: int in [k.x, k.y]:
			if (adj[node] as Array).size() < 2:
				(adj[k.x] as Array).erase(k.y)
				(adj[k.y] as Array).erase(k.x)
				crossing.erase(k)
				curb.erase(k.x)
				curb.erase(k.y)
				break
	return removed


## Węzły, na których może pojawić się pieszy (zwykły chodnik z połączeniami, nie krawężnik).
func spawn_nodes() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in pos.size():
		if (adj[i] as Array).size() >= 1 and not curb.has(i):
			out.append(i)
	return out


## Najbliższy węzeł z połączeniami (albo -1).
func nearest(p: Vector3, max_dist: float = INF) -> int:
	var best: int = -1
	var best_d: float = max_dist * max_dist
	for i in pos.size():
		if (adj[i] as Array).is_empty() or curb.has(i):
			continue
		var d: float = Vector2(pos[i].x - p.x, pos[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


func _node(key: String, p: Vector3) -> int:
	if _keys.has(key):
		return _keys[key]
	var i: int = pos.size()
	pos.append(Vector3(p.x, _ground.call(p) if _ground.is_valid() else 0.0, p.z))
	adj.append([])
	_keys[key] = i
	return i


func _link(a: int, b: int) -> void:
	if a == b or (adj[a] as Array).has(b):
		return
	(adj[a] as Array).append(b)
	(adj[b] as Array).append(a)


static func _point_key(p: Vector3) -> String:
	return "pt|%d|%d" % [roundi(p.x * 10.0), roundi(p.z * 10.0)]


static func _v(d: int) -> Vector3:
	return Vector3(WorldGenerator.DIRS[d].x, 0, WorldGenerator.DIRS[d].y)


static func _perp(d: int) -> Array[int]:
	if d == WorldGenerator.N or d == WorldGenerator.S:
		return [WorldGenerator.E, WorldGenerator.W]
	return [WorldGenerator.N, WorldGenerator.S]


static func _is_road(gen: WorldGenerator, m: Vector2i) -> bool:
	return gen._type.get(m, WorldGenerator.EMPTY) == WorldGenerator.ROAD
