class_name CityRiver
extends RefCounted
## Rzeka: w części miast płynie na wskroś, między dwiema ulicami nadbrzeżnymi. Ma źródło (wodospad ze skał we
## wzgórzach za miastem) i ujście do morza przy porcie. Ulice w poprzek się na niej urywają: zostają mosty na
## obwodnicy i dwa w środku, a na części uciętych ulic stoją najazdy, z których da się przeskoczyć.
##
## Woda sięga pasa: w dnie nic nie ginie, ale bus w niej grzęźnie, a ładunek moknie (RiverWater). Wyjeżdża się
## łagodnymi zjazdami w brzegu. Współrzędne: u - w poprzek od osi, s - wzdłuż (x albo z świata).

const M: float = WorldGenerator.M
const CHANCE: float = 0.5
const BRIDGES: int = 2                 ## mosty w środku miasta (dwa skrajne ma obwodnica)
const JUMPS: int = 4
const WATER: float = -0.64             ## tuż nad taflą morza (CityEdge.WATER_Y), żeby się nie migotały
const BED: float = -2.0
const BED_HALF: float = 4.4            ## pół szerokości dna
const TOP_HALF: float = 9.0            ## tu kończy się skarpa
const SLIP_HALF: float = 12.6          ## łagodny zjazd do wody
const HUMP: float = 1.55               ## garb mostu
const ARCH: float = 8.2                ## pół rozpiętości łuku
const DECK: float = 3.0                ## most szerszy od jezdni o tyle z każdej strony
const SPRING: float = 38.0             ## źródło tyle metrów za miastem
const C_STONE := Color(0.66, 0.62, 0.55)
const C_STONE_B := Color(0.52, 0.48, 0.43)
const C_PLANK := Color(0.72, 0.52, 0.31)
const C_PLANK_B := Color(0.55, 0.38, 0.22)

## Rzeka miasta, w którym teraz jesteśmy (albo null) - dla gracza i busa.
static var current: CityRiver = null

var gen: WorldGenerator
var rng := RandomNumberGenerator.new()
var along_z: bool = true               ## płynie wzdłuż Z (inaczej wzdłuż X)
var rows: Array[int] = []              ## linie ulic, na których stoją mosty...
var cols: Array[int] = []              ## ...i między którymi liniami w poprzek
var points: Array[Vector2] = []        ## [s, środek nurtu] pod mostami
var deck_len: Dictionary = {}          ## s mostu -> pół długości płyty
var spans: Array = []                  ## [moduły jezdni na moście, kierunek]
var _plain: Dictionary = {}            ## skrzyżowania, które mają zostać proste
var gone: Dictionary = {}              ## zalane skrzyżowania
var runway: Dictionary = {}            ## s najazdu -> [metry od osi do ulicy z lewej, z prawej]
var half: float = 14.0                 ## pół długości mostu
var _lock: float = NAN                 ## budowa mostu / najazdu: środek nurtu z tego miejsca
var s0: float = 0.0                    ## granice miasta wzdłuż rzeki
var s1: float = 0.0
var flow: int = 1                      ## 1 = ujście przy s1
var mods: Dictionary = {}              ## moduły rzeki
var bridges: Array[float] = []         ## s mostów
var jumps: Array[float] = []           ## s najazdów
var slips: Array[float] = []           ## s zjazdów do wody


func _init(generator: WorldGenerator) -> void:
	gen = generator
	rng.seed = gen.seed_value * 71 + 13


## Czy w tym mieście jest rzeka (sprawdzane przed budową, tylko z ziarna).
static func wanted(world_seed: int) -> bool:
	var r := RandomNumberGenerator.new()
	r.seed = world_seed * 71 + 13
	return r.randf() < CHANCE


# --- Plan: sieć ulic -------------------------------------------------------------------------------------

func _across() -> Array:
	return gen._xl if along_z else gen._zl


func _down() -> Array:
	return gen._zl if along_z else gen._xl


func _node(a: int, b: int) -> Vector2i:
	return Vector2i(a, b) if along_z else Vector2i(b, a)


## Prowadzi rzekę przez miasto. Pod mostami (obwodnica i dwa w środku) płynie prosto w poprzek ulicy, a między nimi
## przechodzi o przecznicę - dwie w bok. Ulice, które zalała, znikają. Wołane po przerzedzeniu sieci, przed łukami.
## -> false, gdy żaden układ nie pasuje (miasto bez rzeki).
func choose() -> bool:
	rng.randf()
	var h: Dictionary = gen._h.duplicate()
	var v: Dictionary = gen._v.duplicate()
	for attempt in 40:
		along_z = rng.randf() < 0.5
		if _lay() and _flood():
			return true
		gen._h = h.duplicate()
		gen._v = v.duplicate()
		gone.clear()
	return false


func _lay() -> bool:
	var hq: int = _across().find(0)
	var last: int = _down().size() - 1
	var third: int = last / 3
	rows = [0, third + rng.randi_range(0, 1), last - third - rng.randi_range(0, 1), last]
	cols.clear()
	points.clear()
	var o: float = WorldGenerator.ORIGIN.x if along_z else WorldGenerator.ORIGIN.y
	var od: float = WorldGenerator.ORIGIN.y if along_z else WorldGenerator.ORIGIN.x
	var c: int = rng.randi_range(2, _across().size() - 4)
	var turned: int = 0
	var way: int = 1 if rng.randf() < 0.5 else -1
	for b: int in rows:
		if not cols.is_empty():
			var step: int = rng.randi_range(1, 2) * way
			way = -way if rng.randf() < 0.75 else way
			c += step
			turned += absi(step)
		if c < 1 or c > _across().size() - 3 or absi(c - hq) < 2 or (not cols.is_empty() and (c - hq) * (cols[0] - hq) < 0):
			return false
		cols.append(c)
		points.append(Vector2(od + float(_down()[b]) * M, o + (float(_across()[c]) + float(_across()[c + 1])) * 0.5 * M))
	s0 = od + ((gen._bmin if along_z else gen._amin) - 0.5) * M
	s1 = od + ((gen._bmax if along_z else gen._amax) + 0.5) * M
	bridges.clear()
	for p: Vector2 in points:
		bridges.append(p.x)
	return turned >= 4


## Usuwa zalane ulice; ślepe końce też znikają. Sprawdza, czy reszta miasta dalej się łączy.
func _flood() -> bool:
	for i in gen._xl.size():
		for j in gen._zl.size():
			if _wet_module(Vector2i(gen._xl[i], gen._zl[j])):
				var n := Vector2i(i, j)
				for d: int in [WorldGenerator.E, WorldGenerator.S]:
					var dict: Dictionary = gen._h if d == WorldGenerator.E else gen._v
					dict.erase(n)
					dict.erase(n - WorldGenerator.DIRS[d])
	var cross: Dictionary = gen._h if along_z else gen._v
	for kind: Array in [[gen._h, Vector2i(1, 0)], [gen._v, Vector2i(0, 1)]]:
		var dict: Dictionary = kind[0]
		for key: Vector2i in dict.keys():
			var a := Vector2i(gen._xl[key.x], gen._zl[key.y])
			var to := Vector2i(gen._xl[key.x + kind[1].x], gen._zl[key.y + kind[1].y])
			while a != to:
				if _wet_module(a):
					dict.erase(key)
				a += kind[1]
	for i in rows.size():   # mosty zostają
		cross[_node(cols[i], rows[i])] = true
		for e: int in [0, 1]:
			if _wet_module(Vector2i(gen._xl[_node(cols[i] + e, rows[i]).x], gen._zl[_node(cols[i] + e, rows[i]).y])):
				return false
	var changed: bool = true
	while changed:
		changed = false
		for i in gen._xl.size():
			for j in gen._zl.size():
				var n := Vector2i(i, j)
				var mask: int = gen._node_mask(n)
				if mask == 0:
					if i == 0 or j == 0 or i == gen._xl.size() - 1 or j == gen._zl.size() - 1:
						return false
					gone[n] = true
				elif gen._degree(n) == 1:
					for d: int in WorldGenerator.DIRS:
						if mask & d:
							var dict: Dictionary = gen._h if d in [WorldGenerator.E, WorldGenerator.W] else gen._v
							var key: Vector2i = n if d in [WorldGenerator.E, WorldGenerator.S] else n + WorldGenerator.DIRS[d]
							for q in rows.size():
								if dict == cross and key == _node(cols[q], rows[q]):
									return false   # most donikąd
							dict.erase(key)
							changed = true
	return gone.size() < 16 and gen._connected()


## Środek nurtu w odległości s wzdłuż miasta i jego nachylenie.
func center(s: float) -> float:
	return _curve(s).x


func _curve(s: float) -> Vector2:
	if not is_nan(_lock):
		s = _lock
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		if s <= a.x:
			return Vector2(a.y, 0.0)
		if s < b.x:
			var t: float = (s - a.x) / (b.x - a.x)
			return Vector2(lerpf(a.y, b.y, t * t * (3.0 - 2.0 * t)), (b.y - a.y) * 6.0 * t * (1.0 - t) / (b.x - a.x))
	return Vector2(points[-1].y, 0.0)


## Prawdziwa odległość od środka nurtu (skośny odcinek jest w poprzek szerszy).
func distance(p: Vector2) -> float:
	var c: Vector2 = _curve(p.y if along_z else p.x)
	return absf((p.x if along_z else p.y) - c.x) / sqrt(1.0 + c.y * c.y)


func _wet_module(m: Vector2i) -> bool:
	var c: Vector2 = gen._center2(m)
	for d: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		if distance(c + d * M * 0.5) < TOP_HALF + 0.3:
			return true
	return false


## Węzły ulic blisko wody: bez łuków i na poziomie zero (rzeka płynie doliną).
func touches(n: Vector2i) -> bool:
	return distance(gen._center2(Vector2i(gen._xl[n.x], gen._zl[n.y]))) < 52.0


## Moduł mostu albo ulicy na wprost najazdu: bez latarni i zaparkowanych aut z generatora.
func touches_module(m: Vector2i) -> bool:
	var q: Vector2 = local(gen._center2(m))
	return absf(q.x) < 66.0 and (bridges + jumps).any(func(b: float) -> bool: return absf(b - q.y) < M * (1.2 if absf(q.x) > half else 0.6))


## Przed łukami: ulice, które urywają się nad wodą z obu stron, dostają najazdy. Ich skrzyżowania zostają proste.
func pick_jumps() -> void:
	var cross: Dictionary = gen._h if along_z else gen._v
	var o: float = WorldGenerator.ORIGIN.x if along_z else WorldGenerator.ORIGIN.y
	var od: float = WorldGenerator.ORIGIN.y if along_z else WorldGenerator.ORIGIN.x
	var can: Array = []
	for b in range(1, _down().size() - 1):
		if b in rows:
			continue
		var s: float = od + float(_down()[b]) * M
		var c: Vector2 = _curve(s)
		var left: int = -1
		for i in _across().size():   # ostatnie żywe skrzyżowanie przed wodą i pierwsze za nią
			if o + float(_across()[i]) * M < c.x and not gone.has(_node(i, b)):
				left = i
		var right: int = left + 1
		while right < _across().size() and gone.has(_node(right, b)):
			right += 1
		if left < 1 or right > _across().size() - 2 or absf(c.y) > 0.46 or cross.has(_node(left, b)):
			continue
		var ends: Array = [c.x - o - (float(_across()[left]) + 0.5) * M, o + (float(_across()[right]) - 0.5) * M - c.x]
		var runs: Array = [cross.has(_node(left - 1, b)), cross.has(_node(right, b))]
		var ok: bool = true
		for e in 2:   # rozbieg: prosta ulica przed skrzyżowaniem albo dłuższy dojazd za nim
			ok = ok and ends[e] >= 7.0 * _skew(s) + absf(c.y) * 1.6 + 8.0 and ends[e] <= 62.0 and (runs[e] or ends[e] > 34.0)
		if ok:
			can.append([s, ends, b, left, right])
	can.sort_custom(func(a: Array, b: Array) -> bool: return absf(_curve(a[0]).y) < absf(_curve(b[0]).y))   # najprościej w poprzek
	while jumps.size() < JUMPS and not can.is_empty():
		var pick: Array = can.pop_front()
		jumps.append(pick[0])
		runway[pick[0]] = pick[1]
		for a in [pick[3] - 1, pick[3], pick[4], pick[4] + 1]:
			_plain[_node(a, pick[2])] = true
		for a in range(int(_across()[pick[3]]) + 1, int(_across()[pick[4]])):   # dojazd do najazdu zostaje pusty
			mods[_node(a, _down()[pick[2]])] = true
	for i in points.size() - 1:
		for t: float in [0.3, 0.7]:
			var s: float = lerpf(points[i].x, points[i + 1].x, t)
			if jumps.all(func(q: float) -> bool: return absf(q - s) > 16.0):
				slips.append(s)


## Po ułożeniu łuków: oznacza moduły rzeki.
func mark() -> void:
	for a in range(gen._amin, gen._amax + 1):
		for b in range(gen._bmin, gen._bmax + 1):
			var m := Vector2i(a, b)
			if _wet_module(m):
				mods[m] = true
	for m: Vector2i in mods.keys():
		if gen._type.has(m):
			mods.erase(m)
		else:
			gen._type[m] = WorldGenerator.RIVER
	for i in rows.size():
		var span: Array[Vector2i] = []
		for a in range(int(_across()[cols[i]]) + 1, int(_across()[cols[i] + 1])):
			span.append(_node(a, _down()[rows[i]]))
		spans.append([span, WorldGenerator.E if along_z else WorldGenerator.S])
		deck_len[bridges[i]] = span.size() * M * 0.5


## Ujście przy końcu, do którego dochodzi przemysł (tam jest port); bez niego losowo.
func choose_mouth() -> void:
	var a: bool = gen._district_at(_p2(0.0, s0 + 12.0)) == WorldGenerator.INDUSTRIAL
	var b: bool = gen._district_at(_p2(0.0, s1 - 12.0)) == WorldGenerator.INDUSTRIAL
	flow = (1 if b else -1) if a != b else (1 if rng.randf() < 0.5 else -1)


## Rodzaj krawędzi miasta (CityEdge) narzucony przy końcach rzeki albo -1.
func edge_type(m: Vector2i) -> int:
	var p: Vector2 = local(gen._center2(m))
	if absf(p.x) > half + M * 4.0:
		return -1
	if absf(p.y - mouth()) < M:
		return CityEdge.PORT
	return CityEdge.HILLS if absf(p.y - source()) < M else -1


func mouth() -> float:
	return s1 if flow > 0 else s0


func source() -> float:
	return s0 if flow > 0 else s1


# --- Miejsca ------------------------------------------------------------------------------------------------

func local(p: Vector2) -> Vector2:
	var s: float = p.y if along_z else p.x
	return Vector2((p.x if along_z else p.y) - center(s), s)


func _p2(u: float, s: float) -> Vector2:
	var x: float = center(s) + u
	return Vector2(x, s) if along_z else Vector2(s, x)


## Punkt o bezwzględnej wysokości y - funkcje stawiania same dodadzą wysokość ziemi, więc tu ją odejmujemy.
func _abs(u: float, s: float, y: float) -> Vector3:
	var p: Vector2 = _p2(u, s)
	var q := Vector3(p.x, 0.0, p.y)
	return Vector3(p.x, y - gen.ground_y(q), p.y)


## Obrót: lokalne X w poprzek rzeki, Z wzdłuż.
func _yaw() -> float:
	return 0.0 if along_z else PI * 0.5


func _basis() -> Basis:
	return Basis(Vector3(1, 0, 0), Vector3.UP, Vector3(0, 0, 1)) if along_z else Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))


func on_deck(p: Vector3) -> bool:
	var q: Vector2 = local(Vector2(p.x, p.z))
	for i in bridges.size():
		if absf(q.y - bridges[i]) < M * 0.5 + DECK + 0.3 and absf((p.x if along_z else p.z) - points[i].y) < _deck_half(bridges[i]):
			return true
	return false


func _slip(s: float) -> float:
	var near: float = 0.0
	for c: float in slips:
		near = maxf(near, 1.0 - smoothstep(4.5, 9.0, absf(s - c)))
	return near


## Przy najazdach rzeka się zwęża (1 = pełna szerokość).
func _narrow(s: float) -> float:
	var out: float = 1.0
	for j: float in jumps:
		out = minf(out, lerpf(0.62, 1.0, smoothstep(8.0, 20.0, absf(s - j))))
	return out


## Wysokość dna i brzegu.
func bed(p: Vector2) -> float:
	var slip: float = _slip(p.y if along_z else p.x)
	var from: float = lerpf(BED_HALF, 3.0, slip)
	return BED * (1.0 - clampf((distance(p) / _narrow(p.y if along_z else p.x) - from) / (lerpf(TOP_HALF, SLIP_HALF, slip) - from), 0.0, 1.0))


## O tyle skośny nurt jest szerszy mierzony w poprzek.
func _skew(s: float) -> float:
	var c: float = _curve(s).y
	return sqrt(1.0 + c * c)


## Pół szerokości tafli.
func water_half(s: float) -> float:
	var slip: float = _slip(s)
	return lerpf(6.7, 9.6, slip) * _narrow(s)


## Głębokość wody nad punktem (0 = suchy).
func depth(p: Vector3) -> float:
	var q: Vector2 = local(Vector2(p.x, p.z))
	if p.y > WATER or q.y < s0 or q.y > s1 or absf(q.x) > half * 1.4:
		return 0.0
	return WATER - p.y


## Po której stronie rzeki jest punkt: -1 / 1, 0 = nad korytem, 9 = daleko.
func side(p: Vector3) -> int:
	var q: Vector2 = local(Vector2(p.x, p.z))
	if absf(q.x) > half + 14.0 or q.y < s0 or q.y > s1 or on_deck(p):
		return 9
	return 0 if distance(Vector2(p.x, p.z)) < 8.0 else int(signf(q.x))


## Teren za miastem (CityEdge._height): koryto do źródła, a nad źródłem skała.
func outside(p: Vector2, h: float) -> float:
	var q: Vector2 = local(p)
	var d: float = (source() - q.y) * flow   # metry za krawędzią po stronie źródła
	if d < -0.1 or absf(q.x) > 24.0:
		return h
	if d < SPRING:
		return minf(h, BED) if absf(q.x) < BED_HALF + 4.7 else h
	if d < SPRING + 26.0 and absf(q.x) < 19.0:
		return maxf(h, 7.0)
	return h


# --- Budowa -----------------------------------------------------------------------------------------------

func build() -> void:
	_build_water()
	for b: float in bridges:
		_lock = b
		_bridge(b)
	for j: float in jumps:
		_lock = j
		for sd: float in [-1.0, 1.0]:
			_ramp(j, sd)
	_lock = NAN
	_banks()
	_spring()


func _box(u: float, s: float, y: float, size: Vector3, color: Color, solid: bool = false, shadow: bool = true) -> void:
	var c: Vector3 = _abs(u, s, y)
	gen._merge_box(Transform3D(_basis(), c), size, color, shadow)
	if solid:
		gen._box_collider(c, size, _yaw())


func _build_water() -> void:
	var from: float = s0 - (16.0 if flow < 0 else SPRING + 1.0)
	var to: float = s1 + (16.0 if flow > 0 else SPRING + 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = ceili((to - from) / 3.0)
	for r in rows:
		var a: float = lerpf(from, to, float(r) / rows)
		var b: float = lerpf(from, to, float(r + 1) / rows)
		for c in 3:
			for v: Array in [[a, c], [b, c + 1], [b, c], [a, c], [a, c + 1], [b, c + 1]]:
				var s: float = v[0]
				var open: float = clampf(maxf(s0 - s, s - s1) / 10.0, 0.0, 1.0)      # za miastem koryto jest szersze
				var w: float = (lerpf(water_half(s), 9.0, open) + 0.6) * _skew(s)
				var col: int = v[1]
				var u: float = [-w, -w + 1.6, w - 1.6, w][col]
				var calm: float = clampf((s - mouth()) * flow / 14.0, 0.0, 1.0)       # na morzu nurt się wygładza
				st.set_color(Color(1.0 if col in [0, 3] else 0.0, 1.0 - calm, 0, 1))
				st.set_uv(Vector2(u, s * flow))
				st.set_normal(Vector3.UP)
				var p: Vector2 = _p2(u, s)
				st.add_vertex(Vector3(p.x, WATER, p.y))
	var mi := MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = st.commit()
	mi.material_override = _material(false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen.add_child(mi)


func _material(fall: bool) -> ShaderMaterial:
	var mat: ShaderMaterial = CityEdge.water_material("res://shaders/river.gdshader")
	mat.set_shader_parameter("fall", 1.0 if fall else 0.0)
	return mat


## Kamienny garbaty most z jednym łukiem, pod którym płynie woda. Jezdnię układa CityTerrain (wygięty kafel).
func _bridge(b: float) -> void:
	var length: float = _deck_half(b)
	var n: int = roundi(length)
	var wide: float = M + DECK * 2.0
	for i in n:   # płyta: spód i chodniki, z kolizją
		var u0: float = lerpf(-length, length, float(i) / n)
		var u1: float = lerpf(-length, length, float(i + 1) / n)
		var y0: float = _hump(u0, length)
		var y1: float = _hump(u1, length)
		_slab(u0, u1, y0 - 0.062, y1 - 0.062, b, wide, 0.45)
		var c: Vector3 = _abs((u0 + u1) * 0.5, b, (y0 + y1) * 0.5 - 0.285)
		var tilt := Basis(Vector3(0, 0, 1), atan2(y1 - y0, u1 - u0))
		gen._merge_box(Transform3D(_basis() * tilt, c), Vector3((u1 - u0) / cos(atan2(y1 - y0, u1 - u0)) + 0.03, 0.5, wide), C_STONE)
	for sd: float in [-1.0, 1.0]:
		var face: float = b + sd * (M * 0.5 + DECK)
		var step: float = 0.45
		var u: float = -length + step * 0.5
		var k: int = 0
		while u < length:
			var top: float = _hump(u, length)
			var arch: float = -2.3                      # przyczółek sięga dna
			if absf(u) < ARCH:
				arch = lerpf(-1.5, _hump(0.0, length) - 0.62, sqrt(1.0 - pow(u / ARCH, 2.0)))
				_box(u, face + sd * 0.06, arch + 0.14, Vector3(step + 0.02, 0.34, 0.62), C_STONE_B, false, false)
			_box(u, face, (top + arch) * 0.5, Vector3(step + 0.01, top - arch, 0.5), C_STONE)
			_box(u, face, top + 1.0, Vector3(step + 0.02, 0.16, 0.42), C_STONE)      # poręcz
			if k % 3 == 1:
				_box(u, face, top + 0.48, Vector3(0.22, 0.96, 0.28), C_STONE_B)
			k += 1
			u += step
		for i in 6:
			var c: float = lerpf(-length, length, (i + 0.5) / 6.0)
			var size := Vector3(length / 3.0, 1.5, 0.42)
			gen._box_collider(_abs(c, face, _hump(c, length) + 0.45), size, _yaw())
		for e: float in [-1.0, 1.0]:
			_box(e * (length - 0.35), face, 0.62, Vector3(0.7, 1.24, 0.7), C_STONE, true)
			var lamp: Vector2 = _p2(e * 5.2, face - sd * 0.8)
			gen.lamps.add(gen.on_ground(Vector3(lamp.x, 0, lamp.y)), _yaw() + PI * 0.5 * sd, 1)


func _deck_half(b: float) -> float:
	return float(deck_len[b])


static func _hump(u: float, length: float) -> float:
	return HUMP * 0.5 * (1.0 + cos(PI * clampf(u / length, -1.0, 1.0)))


## Wysokość płyty mostu nad ulicą.
func deck_height(p: Vector3) -> float:
	var q: Vector2 = local(Vector2(p.x, p.z))
	for i in bridges.size():
		if absf(q.y - bridges[i]) < M * 0.5 + DECK + 0.6:
			return _hump((p.x if along_z else p.z) - points[i].y, _deck_half(bridges[i]))
	return 0.0


func deck_gradient(p: Vector2) -> Vector2:
	const E: float = 0.3
	var d: Vector2 = Vector2(E, 0) if along_z else Vector2(0, E)
	var rise: float = (deck_height(Vector3(p.x + d.x, 0, p.y + d.y)) - deck_height(Vector3(p.x - d.x, 0, p.y - d.y))) / (2.0 * E)
	return Vector2(rise, 0) if along_z else Vector2(0, rise)


## Skrzyżowanie na końcu mostu albo przed najazdem (zostaje zwykłe, bez łuku).
func bridge_node(n: Vector2i) -> bool:
	if _plain.has(n):
		return true
	for i in rows.size():
		if n == _node(cols[i], rows[i]) or n == _node(cols[i] + 1, rows[i]):
			return true
	return false


## Najazd z desek na prawym pasie, z tablicą. Równy, z jednej bryły. `sd` - brzeg, z którego się skacze.
func _ramp(j: float, sd: float) -> void:
	var road: float = (runway[j] as Array)[0 if sd < 0.0 else 1]          # tu zaczyna się skrzyżowanie
	var lip: float = 4.7 * _skew(j)
	var length: float = clampf(road - lip - 0.4, 7.4, 9.5)
	var from: float = lip + length
	var tall: float = length * 0.295
	if road > from:   # dojazd od skrzyżowania
		_box(sd * (road + from) * 0.5, j, 0.0, Vector3(road - from, 0.05, 8.4), Color(0.36, 0.36, 0.38), false, false)
	var lane: float = 2.5 * sd * (1.0 if along_z else -1.0)     # prawa strona dla jadącego w stronę wody
	var s: float = j - lane
	var n: int = 10
	var up := func(t: float) -> float: return tall * t
	for i in n:
		var t0: float = float(i) / n
		var t1: float = float(i + 1) / n
		var y0: float = up.call(t0)
		var y1: float = up.call(t1)
		var c: Vector3 = _abs(sd * (from - length * (t0 + t1) * 0.5), s, (y0 + y1) * 0.5 + 0.02)
		var tilt: float = atan2(y1 - y0, length / n) * sd
		gen._merge_box(Transform3D(_basis() * Basis(Vector3(0, 0, 1), -tilt), c), Vector3(length / n + 0.02, 0.09, 3.9), C_PLANK if i % 2 == 0 else C_PLANK_B)
		if i > 1:
			for z: float in [-1.75, 1.75]:
				_box(sd * (from - length * t1), s + z, y1 * 0.5 - 0.3, Vector3(0.14, y1 + 0.6, 0.14), C_PLANK_B)
	_slab(sd * from, sd * (from - length), 0.0, tall, s, 3.9, 0.3)   # jedna bryła: na łączeniach klocków bus zahaczałby przodem
	for i in 8:   # pasiasta krawędź
		_box(sd * (from - length - 0.03), s - 1.7 + i * 0.486, tall - 0.08, Vector3(0.06, 0.2, 0.486), Color("f2c230") if i % 2 == 0 else Color("26242b"), false, false)
	# Tablica po zewnętrznej stronie najazdu - drugi pas zostaje wolny, bo tam ląduje się z przeciwka.
	var side: float = j - lane * 2.45
	var board: Vector3 = _abs(sd * (from - 1.1), side + signf(lane) * 0.2, 0.0)
	for z: float in [-1.15, 1.15]:
		_box(sd * (from - 1.2), side + z, 1.1, Vector3(0.12, 2.2, 0.12), C_PLANK_B, true)
	_box(sd * (from - 1.1), side, 2.15, Vector3(0.1, 1.05, 2.9), Color("f2c230"))
	var text := Label3D.new()
	text.text = ["BRIDGE OUT\nSINCE 1987", "NO BRIDGE\nNO REFUNDS", "BRIDGE CLOSED\nGRAVITY OPEN", "DO NOT JUMP\n(60 KM/H)"][absi(roundi(j)) % 4]
	text.font = UITheme.hud_font(800)
	text.font_size = 72
	text.modulate = Color("26242b")
	text.outline_size = 0
	text.pixel_size = 0.0052
	text.line_spacing = -14.0
	var at: Vector2 = _p2(sd * (from - 1.03), side)
	text.position = Vector3(at.x, 2.15 + gen.ground_y(board) * 0.0, at.y)
	text.rotation.y = atan2(sd, 0.0) if along_z else (0.0 if sd > 0.0 else PI)
	text.visibility_range_end = 70.0
	gen.add_child(text)


## Kolizja pochylni między u0 a u1 (wysokości bezwzględne).
func _slab(u0: float, u1: float, y0: float, y1: float, s: float, width: float, thick: float = 0.1) -> void:
	var pts := PackedVector3Array()
	for q: Array in [[u0, y0], [u1, y1]]:
		for z: float in [-width * 0.5, width * 0.5]:
			var p: Vector2 = _p2(q[0], s + z)
			pts.append(Vector3(p.x, float(q[1]) + 0.065, p.y))
			pts.append(Vector3(p.x, float(q[1]) - thick, p.y))
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	shape.shape = hull
	gen._collision.add_child(shape)


func _clear_of(s: float, r: float) -> bool:
	for c: float in bridges + jumps:
		if absf(s - c) < r:
			return false
	return true


## Zieleń nad wodą: drzewa i ławki u góry, trawy i głazy przy tafli.
func _banks() -> void:
	for sd: float in [-1.0, 1.0]:
		var s: float = s0 + 6.0
		var n: int = 0
		while s < s1 - 6.0:
			n += 1
			var wide: float = _skew(s)
			if _clear_of(s, 11.0) and _slip(s) < 0.05:
				var at: Vector3 = _ground(sd * (TOP_HALF + 1.2) * wide, s)
				if mods.has(gen._module_at(at)) and gen.decor.is_clear(at, 1.7):
					gen.decor.keep_clear(at, 0.6)
					match n % 4:
						0, 2:
							gen.decor.tree(at, 0.75, 1.0)
						1 when gen.decor.is_clear(at, 1.6):
							gen.decor.put("lawka_a", at, _yaw() - PI * 0.5 * sd)
						_:
							gen.decor.put(CityDecor.BUSHES[rng.randi_range(0, CityDecor.BUSHES.size() - 1)], at, rng.randf() * TAU, 0.8)
			if _clear_of(s, 8.0) and _slip(s) < 0.05:
				var edge: float = (water_half(s) + rng.randf_range(-0.7, 0.5)) * wide
				if rng.randf() < 0.5 and _clear_of(s, 13.0):
					gen.decor.put(CityDecor.ROCKS[rng.randi_range(0, 3)], _ground(sd * edge, s + rng.randf_range(-1.5, 1.5)), rng.randf() * TAU, rng.randf_range(0.8, 1.5))
				for g in 2:
					gen.decor.put(CityDecor.GRASS[rng.randi_range(0, 2)], _ground(sd * (edge + rng.randf_range(0.2, 1.4)), s + rng.randf_range(-2.0, 2.0)), rng.randf() * TAU, rng.randf_range(1.3, 1.9))
			s += rng.randf_range(4.0, 6.0)


func _ground(u: float, s: float) -> Vector3:
	var p: Vector2 = _p2(u, s)
	return Vector3(p.x, 0.0, p.y)


## Źródło: woda spada ze skał we wzgórzach.
func _spring() -> void:
	var s: float = source() - (SPRING + 0.6) * flow
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:   # tafla: wypływa ze szczytu i opada łukiem
		for v: Array in [[i, -1.0], [i + 1, 1.0], [i, 1.0], [i, -1.0], [i + 1, -1.0], [i + 1, 1.0]]:
			var t: float = float(v[0]) / 6.0
			var p: Vector2 = _p2(float(v[1]) * lerpf(2.6, 3.6, t), s + flow * (-3.0 + 4.6 * sqrt(t)))
			st.set_color(Color(absf(float(v[1])) * 0.0, 1, 0, 1))
			st.set_uv(Vector2(float(v[1]) * 3.0, t * 8.5))
			st.set_normal(Vector3(0, 0.4, 0) + _basis() * Vector3(0, 0, flow))
			st.add_vertex(Vector3(p.x, lerpf(7.15, WATER - 0.1, t * t), p.y))
	var mi := MeshInstance3D.new()
	mi.name = "Waterfall"
	mi.mesh = st.commit()
	mi.material_override = _material(true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen.add_child(mi)
	for i in 26:   # skały po bokach i pod wodospadem
		var sd: float = -1.0 if i % 2 == 0 else 1.0
		var low: bool = i > 15
		var u: float = sd * (rng.randf_range(4.4, 11.0) if not low else rng.randf_range(3.2, 9.5))
		var at: Vector2 = _p2(u, s + flow * (rng.randf_range(-2.0, 1.2) if not low else rng.randf_range(1.5, 7.0)))
		var y: float = rng.randf_range(-1.0, 5.6) if not low else BED
		gen._add(CityDecorCatalog.path(CityDecor.ROCKS[rng.randi_range(0, 3)]), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(2.6, 4.6)), Vector3(at.x, y, at.y)))


func view(what: String, n: int) -> Array:
	var up := Vector3(0, 1, 0)
	match what:
		"most":
			var b: float = bridges[1 + n % 2]
			return [_ground(-half - 4.0, b + 30.0) + up * 7.0, _ground(3.0, b) - up * 0.5]
		"skok":
			var j: float = jumps[n % jumps.size()]
			return [_ground(6.0, j - 21.0) + up * 8.0, _ground(0.0, j + 1.0) + up * 0.5]
		"zrodlo":
			return [_ground(4.0, source() + 16.0 * flow) + up * 5.0, _ground(0.0, source() - SPRING * flow) + up * 2.0]
		"ujscie":
			return [_ground(-6.0, mouth() - 34.0 * flow) + up * 8.0, _ground(4.0, mouth() + 30.0 * flow)]
	return [_ground(-10.0, points[1].x - 60.0) + up * 34.0, _ground(0.0, points[1].x + 30.0)]
