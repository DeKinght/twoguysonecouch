class_name CityEdge
extends RefCounted
## Krawędź miasta - każda strona inna, zależnie od dzielnicy, która do niej dochodzi:
##  - PRZEMYSŁ  -> PORT: nabrzeże z pachołkami, kontenery, suwnice, statek, woda, daleki brzeg;
##  - ŚRÓDMIEŚCIE -> OBWODNICA: estakada z ekranami akustycznymi i ruchem aut, na końcach
##    łagodnie odbija od miasta i znika w tunelu we wzgórzu (albo we mgle);
##  - PRZEDMIEŚCIE -> WZGÓRZA: domy z ogrodami, ogródki działkowe i łąki, potem pas lasu
##    i zalesione wzgórza; przy drogach leśnych za zaporą kilka domków.
## Wyloty niektórych ulic są zamknięte (szlaban + tablica) i prowadzą dalej jako droga
## leśna / asfalt pod estakadą / brama portu, a jeden albo dwa kończą się zakratowanym tunelem.
## Na samej granicy zawsze stoi coś, co widać (build_rim): płotek z furtką, siatka, żerdzie, głazy -
## niewidzialna ściana jest dopiero za nimi.
##
## Oszczędność zasobów: cała geometria z prostych brył idzie do zbiorczych siatek
## (WorldGenerator._merge_box - jedna siatka na kwadrat 72 m), teren to jedna siatka,
## woda jedna płaszczyzna, las daleko - MultiMesh prostych drzewek bez cieni.
## Wszystko zależy tylko od ziarna miasta (te same wyniki u każdego gracza).

enum { PORT, HIGHWAY, HILLS }
enum { H_HOUSE, H_ALLOT, H_MEADOW }
const OCC_CELL: float = 3.0
const OCC_DECK: int = 1
const OCC_TRACK: int = 2
const OCC_YARD: int = 4
const DECK_H: float = 7.0        ## wysokość jezdni estakady
const DECK_W: float = 13.0
const DECK_OFF: float = 5.5      ## oś estakady od krawędzi miasta (na zewnątrz)
const WATER_Y: float = -0.7
const SEABED: float = -5.0
const RIM_Y: float = -0.06         ## teren tuż za krawędzią: odrobinę pod ziemią miasta (bez migotania i bez uskoku)
const TRACK_LENGTH: int = 120     ## droga za zaporą [m]
const MIN_RUN: int = 4           ## najkrótszy odcinek jednego typu krawędzi (w modułach)

const C_CONCRETE := Color(0.62, 0.61, 0.58)
const C_ASPHALT := Color(0.33, 0.34, 0.36, 0.5)   ## a: rodzaj faktury (shaders/solid.gdshader)
const C_WHITE := Color(0.92, 0.92, 0.9)
const C_YELLOW := Color(0.95, 0.78, 0.15)
const C_RED := Color(0.82, 0.18, 0.16)
const C_PANEL := Color(0.36, 0.50, 0.50, 0.25)
const C_PANEL_TOP := Color(0.62, 0.74, 0.76, 0.25)
const C_STEEL := Color(0.50, 0.52, 0.53, 0.25)

var gen: WorldGenerator
var rect: Rect2
var types: Dictionary = {}       ## moduł brzegowy -> PORT / HIGHWAY / HILLS
var ring: Array[Vector2i] = []   ## moduły brzegowe w kolejności obwodu
var stubs: Dictionary = {}       ## moduł zamkniętego wylotu ulicy -> kierunek na zewnątrz

var _noise := FastNoiseLite.new()
var _rng: RandomNumberGenerator
var _port_count: int = 0
## Odcinki portu jako zakresy kątów od środka miasta: [kąt środka, połowa rozpiętości].
## Z nich rośnie wachlarz otwartego morza (szerszy im dalej od miasta).
var _sea_arcs: Array = []
var _occ: Dictionary = {}         ## komórka 3 m -> flagi OCC_* (las i dodatki omijają zajęte)
var _hw_paths: Array = []         ## trasy estakad (PackedVector3Array), liczone w prepare()
var _hw_visible: Array[Vector2i] = []  ## zakres widocznych punktów każdej trasy (między portalami)
var _hw_portals: Array = []       ## portale tuneli każdej trasy: [[punkt, kierunek w głąb wzgórza], ...]
var _carve: bool = false          ## po zaplanowaniu estakad teren wzdłuż nich jest podcięty (wykop przed tunelem)
var _hills_plan: Dictionary = {}  ## moduł wzgórz -> H_HOUSE / H_ALLOT / H_MEADOW
var _ridge := FastNoiseLite.new() ## szerokie fale na dalekie góry (węższe od oczka siatki robiły z grzbietów piłę)
var _stands := FastNoiseLite.new() ## skupiska lasu i polany między nimi
var _gf := PackedFloat32Array()   ## gęstość lasu 0..1 w wierzchołkach siatki terenu
var _gx := PackedFloat32Array()   ## siatka terenu: podział w X i Z, wysokości i kolory wierzchołków
var _gz := PackedFloat32Array()
var _gh := PackedFloat32Array()
var _gc := PackedColorArray()
var _ground_mat: ShaderMaterial
var tunnels: Dictionary = {}      ## moduł wylotu -> kierunek na zewnątrz: ulica kończy się zamkniętym tunelem
var landmarks: Array = []         ## punkty orientacyjne: {kind, at, y, r (wolne miejsce), face (kierunek do miasta), side, tilt}
var rim: Array = []               ## [początek, koniec, rodzaj] widocznych zapór na granicy (testy)
var _parkings: Dictionary = {}    ## moduły z parkingiem pod estakadą


func _init(generator: WorldGenerator) -> void:
	gen = generator
	_rng = gen._rng


## Przed budową dróg: typy krawędzi i zamknięte wyloty ulic (zmieniają kafle skrzyżowań).
func prepare() -> void:
	rect = gen._city_rect()
	_noise.seed = _rng.randi()
	_noise.frequency = 0.006
	_ridge.seed = _noise.seed + 1
	_ridge.frequency = 0.0028
	_ridge.fractal_octaves = 2
	_stands.seed = _noise.seed + 2
	_stands.frequency = 0.011
	_stands.fractal_octaves = 2
	_build_ring_order()
	var raw: Array[int] = []
	for m in ring:
		var forced: int = gen.river.edge_type(m) if gen.river != null else -1   # źródło we wzgórzach, ujście w porcie
		raw.append(forced if forced >= 0 else _type_for(gen._district_at(gen._center2(_inner_neighbor(m)))))
	var smooth: Array[int] = _smooth_runs(raw)
	for i in ring.size():
		types[ring[i]] = smooth[i]
	_build_sea_arcs(smooth)
	_choose_stubs()
	_plan_highways()
	_plan_hills()
	_plan_tunnels()
	_mark_tracks()
	_plan_landmarks()
	_plan_ground()


## Po budowie miasta: teren, woda, las, estakady, statki, zamknięte wyloty.
func build() -> void:
	_build_terrain()
	_build_water()
	_build_highways()
	_build_ships()
	_build_stubs()
	_build_landmarks()
	_build_forest()


## Zawartość modułu brzegowego (wołane z WorldGenerator._build_blocks).
func build_module(m: Vector2i) -> void:
	var outs: Array[int] = _outward_dirs(m)
	match types.get(m, HILLS):
		PORT:
			_port_module(m, outs)
		HIGHWAY:
			_highway_module(m, outs)
		_:
			_hills_module(m, outs)


# --- Typy krawędzi ------------------------------------------------------------------------

func _type_for(district: int) -> int:
	match district:
		WorldGenerator.INDUSTRIAL:
			return PORT
		WorldGenerator.COMMERCIAL:
			return HIGHWAY
	return HILLS


func _build_ring_order() -> void:
	for a in range(gen._amin, gen._amax + 1):
		ring.append(Vector2i(a, gen._bmin))
	for b in range(gen._bmin + 1, gen._bmax + 1):
		ring.append(Vector2i(gen._amax, b))
	for a in range(gen._amax - 1, gen._amin - 1, -1):
		ring.append(Vector2i(a, gen._bmax))
	for b in range(gen._bmax - 1, gen._bmin, -1):
		ring.append(Vector2i(gen._amin, b))


## Krótkie odcinki (< MIN_RUN modułów) wchłania sąsiedni typ - bez migotania typów.
func _smooth_runs(raw: Array[int]) -> Array[int]:
	var t: Array[int] = raw.duplicate()
	var n: int = t.size()
	for guard in 200:
		var runs: Array = _runs(t)
		if runs.size() <= 1:
			break
		var shortest: Array = runs[0]
		var idx: int = 0
		for k in runs.size():
			if runs[k][1] < shortest[1]:
				shortest = runs[k]
				idx = k
		if shortest[1] >= MIN_RUN:
			break
		var prev: Array = runs[(idx - 1 + runs.size()) % runs.size()]
		var next: Array = runs[(idx + 1) % runs.size()]
		var fill: int = prev[2] if prev[1] >= next[1] else next[2]
		for k in shortest[1]:
			t[(shortest[0] + k) % n] = fill
	return t


## [[start, długość, typ], ...] po obwodzie (cyklicznie).
func _runs(t: Array[int]) -> Array:
	var n: int = t.size()
	var start: int = -1
	for i in n:
		if t[i] != t[(i - 1 + n) % n]:
			start = i
			break
	if start == -1:
		return [[0, n, t[0]]]
	var out: Array = []
	var i: int = start
	var count: int = 0
	while count < n:
		var run_len: int = 0
		var typ: int = t[i]
		while run_len < n - count and t[(i + run_len) % n] == typ:
			run_len += 1
		out.append([i, run_len, typ])
		i = (i + run_len) % n
		count += run_len
	return out


func _build_sea_arcs(t: Array[int]) -> void:
	var c: Vector2 = rect.get_center()
	for run: Array in _runs(t):
		if run[2] != PORT:
			continue
		var mid_m: Vector2i = ring[(run[0] + run[1] / 2) % ring.size()]
		var mid: float = (gen._center2(mid_m) - c).angle()
		var half: float = 0.0
		for k in run[1]:
			var a: float = (gen._center2(ring[(run[0] + k) % ring.size()]) - c).angle()
			half = maxf(half, absf(angle_difference(mid, a)))
		_sea_arcs.append([mid, half])


## 0..1: na ile punkt leży na otwartym morzu przed portem. Wachlarz zaczyna się dokładnie
## na szerokości nabrzeża i rozszerza o 45° w każdą stronę ku horyzontowi.
func _sea(p: Vector2, d: float) -> float:
	if _sea_arcs.is_empty():
		return 0.0
	var ang: float = (p - rect.get_center()).angle()
	var best: float = 0.0
	for arc: Array in _sea_arcs:
		var diff: float = absf(angle_difference(ang, arc[0]))
		var width: float = arc[1] + deg_to_rad(45.0) * smoothstep(20.0, 420.0, d)
		var margin: float = deg_to_rad(4.0) + deg_to_rad(6.0) * smoothstep(0.0, 300.0, d)
		best = maxf(best, 1.0 - smoothstep(width - margin, width + margin, diff))
	return best * smoothstep(12.0, 50.0, d)  # przy samej krawędzi decyduje moduł (nabrzeże)


func _outward_dirs(m: Vector2i) -> Array[int]:
	var out: Array[int] = []
	if m.y == gen._bmin:
		out.append(WorldGenerator.N)
	if m.x == gen._amax:
		out.append(WorldGenerator.E)
	if m.y == gen._bmax:
		out.append(WorldGenerator.S)
	if m.x == gen._amin:
		out.append(WorldGenerator.W)
	return out


func _inner_neighbor(m: Vector2i) -> Vector2i:
	var r: Vector2i = m
	for d: int in _outward_dirs(m):
		r -= WorldGenerator.DIRS[d]
	return r


func _dir3(d: int) -> Vector3:
	var v: Vector2i = WorldGenerator.DIRS[d]
	return Vector3(v.x, 0, v.y)


## Środek zewnętrznej krawędzi modułu w danym kierunku.
func _edge_mid(m: Vector2i, d: int) -> Vector3:
	return gen._center(m) + _dir3(d) * (WorldGenerator.M * 0.5)


# --- Zamknięte wyloty ulic ----------------------------------------------------------------

func _choose_stubs() -> void:
	var sides: Array = [
		[gen._zl, 0, WorldGenerator.N, true], [gen._xl, gen._xl.size() - 1, WorldGenerator.E, false],
		[gen._zl, gen._zl.size() - 1, WorldGenerator.S, true], [gen._xl, 0, WorldGenerator.W, false],
	]
	for side: Array in sides:
		var line_val: int = (side[0] as Array)[side[1]]
		var cross: Array = gen._xl if side[3] else gen._zl
		var made: int = 0
		for k in range(1, cross.size() - 1):
			var node := Vector2i(cross[k], line_val) if side[3] else Vector2i(line_val, cross[k])
			var mask: int = gen._road_mask.get(node, 0)
			var out: int = side[2]
			if gen.river != null and gen.river.edge_type(node) >= 0:
				continue   # przy końcach rzeki bez wylotów
			var inward: int = {WorldGenerator.N: WorldGenerator.S, WorldGenerator.S: WorldGenerator.N,
					WorldGenerator.E: WorldGenerator.W, WorldGenerator.W: WorldGenerator.E}[out]
			if not (mask & inward) or (mask & out) or made >= 2 or _rng.randf() > 0.4:
				continue
			var stub: Vector2i = node + WorldGenerator.DIRS[out]
			gen._road_mask[node] = mask | out
			gen._type[stub] = WorldGenerator.ROAD
			gen._road_mask[stub] = out | inward
			stubs[stub] = out
			made += 1


const TUNNEL_X: float = 6.3        ## portal (tools/decor/rim.py): pół szerokości, wysokość i głębokość bryły
const TUNNEL_H: float = 7.4
const TUNNEL_D: float = 6.0
const TUNNEL_AT: float = 0.25      ## lico portalu tyle za krawędzią miasta


## Jeden albo dwa wyloty kończą się tunelem w górze. Wybieramy te, za którymi teren i tak rośnie najwyżej, i podnosimy go
## w prawdziwą górę (_mountain) - z dala od estakady, rzeki i morza.
func _plan_tunnels() -> void:
	var found: Array = []   # [wysokość wzgórz za wylotem, moduł]
	for m: Vector2i in stubs:
		if types[m] != HILLS:
			continue
		var out := Vector2(_step_of(_dir3(stubs[m])))
		var edge: Vector2 = gen._center2(m) + out * WorldGenerator.M * 0.5
		var step := Vector2i(roundi(out.orthogonal().x), roundi(out.orthogonal().y))
		var calm: bool = gen.river == null or absf(gen.river.local(edge + out * 40.0).x) > 120.0
		for k in range(-2, 3):   # z obu stron same wzgórza
			calm = calm and types.get(m + step * k, PORT) == HILLS and _outward_dirs(m + step * k).size() == 1
		var tall: float = 0.0
		for q: Vector2 in [Vector2(25, 0), Vector2(70, 0), Vector2(130, 0), Vector2(60, 60), Vector2(60, -60), Vector2(130, 90), Vector2(130, -90)]:
			var at: Vector2 = edge + out * q.x + out.orthogonal() * q.y
			calm = calm and _deck_dist(at) > 42.0 and _weights(at).x < 0.2
			tall += _height(at)
		if calm:
			found.append([tall, m])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	for f: Array in found:
		if tunnels.size() < 2 and not tunnels.values().has(stubs[f[1]]):   # drugi po innej stronie miasta
			tunnels[f[1]] = stubs[f[1]]


func _step_of(v: Vector3) -> Vector2i:
	return Vector2i(roundi(v.x), roundi(v.z))


## Góra z tunelem: od wierzchu portalu wspina się stromo na jakieś 75 m i szeroko łączy ze wzgórzami. Na głębokości
## ogrodów (10 m) mieści się między sąsiednimi modułami.
func _mountain(p: Vector2, h: float, sea: float) -> float:
	for m: Vector2i in tunnels:
		var out := Vector2(_step_of(_dir3(tunnels[m])))
		var rel: Vector2 = p - gen._center2(m) - out * WorldGenerator.M * 0.5
		var u: float = rel.dot(out)
		var v: float = absf(rel.dot(out.orthogonal()))
		if u <= 0.0 or u > 430.0 or v > 190.0:
			continue
		var wide: float = 13.4 + 145.0 * smoothstep(9.0, 120.0, u)
		var top: float = TUNNEL_H * minf(u / 5.0, 1.0) + 68.0 * smoothstep(2.0, 128.0, u) + 15.0 * _noise.get_noise_2d(p.x * 1.6, p.y * 1.6) * smoothstep(12.0, 60.0, u)
		var hill: float = top * (1.0 - smoothstep(4.5 + wide * 0.12 * smoothstep(9.0, 40.0, u), wide, v)) * (1.0 - smoothstep(210.0, 420.0, u)) * (1.0 - smoothstep(0.05, 0.3, sea))
		var soft: float = 8.0 * smoothstep(10.0, 40.0, u)   # łagodne przejście w sąsiednie wzgórza zamiast załamania
		h = maxf(h, hill) + (pow(maxf(soft - absf(h - hill), 0.0), 2.0) / (4.0 * soft) if soft > 0.01 else 0.0)
	return h


## Tablice przed tunelem (po angielsku, jak reklamy w mieście). Wiersz do ok. 20 znaków.
const TUNNEL_SIGNS: Array[String] = [
	"YOUR TAXES\nSTOPPED HERE",
	"LIGHT AT THE END\nSOLD SEPARATELY",
	"TUNNEL CLOSED\nTHE MOUNTAIN SUED",
	"97% FINISHED\nSINCE 1987",
	"SHORTCUT CLOSED\nTRY THERAPY",
	"TUNNEL CLOSED\nMAYOR'S WINE CELLAR",
	"BUDGET WENT IN\nNEVER CAME OUT",
	"DIG SITE OF THE YEAR\n(ONLY ENTRANT)",
]


## Portal na końcu ulicy, przed kratą betonowe zapory i tablica.
func _tunnel(m: Vector2i, d: int) -> void:
	var out: Vector3 = _dir3(d)
	var side: Vector3 = out.cross(Vector3.UP)
	var edge: Vector3 = _edge_mid(m, d)
	var face: float = atan2(-out.x, -out.z)
	var at: Vector3 = edge + out * TUNNEL_AT
	gen._add(CityDecorCatalog.path("tunel_zamkniety"), Transform3D(Basis(Vector3.UP, face), at))
	gen._box_collider(at + out * 1.1 + Vector3(0, 3.0, 0), Vector3(0.6, 6.0, TUNNEL_X * 2.0), atan2(side.x, side.z))
	for s_: float in [-1.0, 1.0]:
		gen._box_collider(at + out * 0.4 + side * s_ * 5.4 + Vector3(0, 3.0, 0), Vector3(1.2, 6.0, 1.8), atan2(side.x, side.z))
	gen.grass.cover_box(at + out * TUNNEL_D * 0.5 + Vector3.UP, Basis(Vector3.UP, face), Vector3(TUNNEL_X * 2.0 + 0.4, 2.5, TUNNEL_D + 0.4), C_CONCRETE)
	for x: float in [-3.3, -1.1, 1.1, 3.3]:
		gen._add(CityDecorCatalog.path("bariera_betonowa"), Transform3D(Basis(Vector3.UP, face + 0.05 * sin(x * 3.0)), edge - out * 1.3 + side * x))
	gen._box_collider(edge - out * 1.3 + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 8.8), atan2(side.x, side.z))
	var sign_pos: Vector3 = edge - out * 2.6 + side * 3.75
	gen._add(CityDecorCatalog.path("tablica_a"), Transform3D(Basis(Vector3.UP, face), sign_pos))
	_sign_text(TUNNEL_SIGNS[(gen.seed_value + tunnels.keys().find(m)) % TUNNEL_SIGNS.size()], sign_pos, out)
	for x: float in [-3.6, -1.1, 1.1]:
		gen.decor.put("pacholek_drogowy", edge - out * 2.5 + side * x, 0.0)
	_occ_mark(Vector2(at.x, at.z) + Vector2(out.x, out.z) * 3.0, 6.5, OCC_YARD)
	# Skały po bokach i nad portalem: wykuty w górze, a nie postawiony na trawniku.
	var r := RandomNumberGenerator.new()
	r.seed = hash(m) + gen.seed_value
	for k in 26:
		var s_: float = -1.0 if k % 2 == 0 else 1.0
		var above: bool = k >= 18
		var p: Vector3 = edge + (side * r.randf_range(-6.0, 6.0) + out * r.randf_range(7.4, 11.0) if above else side * s_ * r.randf_range(7.6, 12.6) + out * r.randf_range(2.6, 12.0))
		var big: float = r.randf_range(1.5, 2.6) if above else r.randf_range(2.0, 4.2)
		var y: float = _surface(Vector2(p.x, p.z)) - big * 0.35
		gen._add(CityDecorCatalog.path(CityDecor.ROCKS[r.randi_range(0, 3)]), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * big), Vector3(p.x, y, p.z)))
		_occ_mark(Vector2(p.x, p.z), 1.0, OCC_YARD)


func _sign_text(text: String, at: Vector3, out: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 56
	label.pixel_size = 0.0055
	for row: String in text.split("\n"):   # tablica ma 2,2 m
		label.pixel_size = minf(label.pixel_size, 0.064 / row.length())
	label.outline_size = 0
	label.modulate = Color(0.1, 0.1, 0.1)
	label.position = at + Vector3(0, 2.2, 0) - out * 0.05
	label.rotation.y = atan2(-out.x, -out.z)
	gen.add_child(label)


## Pas drogi za zaporą - las i filary estakady go omijają.
func _mark_tracks() -> void:
	for m: Vector2i in stubs:
		if tunnels.has(m):
			continue
		var typ: int = types.get(m, HILLS)
		if typ == PORT:
			continue
		var path: PackedVector2Array = _track_path(m)
		for k in range(0, path.size(), 2):
			_occ_mark(path[k], 5.0 if typ == HIGHWAY else 3.2, OCC_TRACK)


## Oś drogi za zaporą co 1 m: najpierw prosto (domki przy drodze), dalej skręca i ginie między drzewami.
func _track_path(m: Vector2i) -> PackedVector2Array:
	var out: Vector3 = _dir3(stubs[m])
	var side: Vector3 = out.cross(Vector3.UP) * (1.0 if absi(hash(m) + gen.seed_value) % 2 == 0 else -1.0)
	var edge: Vector3 = _edge_mid(m, stubs[m])
	var path := PackedVector2Array()
	for d in range(0, TRACK_LENGTH + 1):
		var q: Vector3 = edge + out * d + side * 0.0042 * pow(maxf(d - 44.0, 0.0), 2.0)
		path.append(Vector2(q.x, q.z))
		if d > 24 and absf(_height(path[d]) - _height(path[d - 5])) > 5.0 * 0.36:   # dalej za stromo na drogę
			break
	return path


## Skraj przedmieścia: na przemian krótkie ciągi domów jednorodzinnych (z ogrodem za domem),
## ogródków działkowych i łąk. Dom stoi tylko tam, gdzie moduł ma ulicę (nigdy w szczerym polu).
func _plan_hills() -> void:
	var kind: int = H_MEADOW
	var left: int = 0
	for m in ring:
		if types[m] != HILLS or (gen.river != null and gen.river.mods.has(m)):
			left = 0
			continue
		if _outward_dirs(m).size() != 1:
			_hills_plan[m] = H_MEADOW
			continue
		if left <= 0:
			var r: float = _rng.randf()
			kind = H_HOUSE if r < 0.5 else (H_ALLOT if r < 0.82 else H_MEADOW)
			left = [_rng.randi_range(2, 4), _rng.randi_range(1, 3), _rng.randi_range(1, 2)][kind]
		left -= 1
		var face: int = gen._face.get(m, 0)
		var on_street: bool = gen._type.get(m + WorldGenerator.DIRS[face], WorldGenerator.EMPTY) == WorldGenerator.ROAD
		# Dom i działki tylko przy ulicy - bez ulicy zostaje łąka.
		_hills_plan[m] = kind if on_street else H_MEADOW


func _build_stubs() -> void:
	var keys: Array = stubs.keys()
	keys.sort()
	for m: Vector2i in keys:
		var d: int = stubs[m]
		if tunnels.has(m):
			_tunnel(m, d)
			continue
		var out: Vector3 = _dir3(d)
		var side: Vector3 = out.cross(Vector3.UP)
		var edge: Vector3 = _edge_mid(m, d)
		var typ: int = types.get(m, HILLS)
		var yaw: float = atan2(side.x, side.z)
		var bar_pos: Vector3 = edge - out * 1.2
		# Zapora z biało-czerwonych desek na słupkach w poprzek jezdni.
		var face: float = atan2(-out.x, -out.z)
		gen._add(CityDecorCatalog.path("zapora"), Transform3D(Basis(Vector3.UP, face), bar_pos))
		gen._box_collider(bar_pos + Vector3(0, 1.0, 0), Vector3(0.4, 2.0, 8.0), yaw)
		# Tablica przy zaporze.
		var text: String = {PORT: "PORT\nNO ENTRY", HIGHWAY: "ROADWORKS\nBACK IN 5 YEARS", HILLS: "FOREST ROAD\nBEARS ONLY"}[typ]
		var sign_pos: Vector3 = bar_pos - out * 0.6 + side * 3.0
		gen._add(CityDecorCatalog.path("tablica_a" if typ != PORT else "tablica_b"), Transform3D(Basis(Vector3.UP, face), sign_pos))
		_sign_text(text, sign_pos, out)
		_add_cones(bar_pos - out * 1.4, side)
		match typ:
			PORT:
				_quay_wall(m, d)
			HIGHWAY:
				_asphalt_track(_track_path(m))
			_:
				_dirt_track(_track_path(m))
				_track_houses(edge, out, side)
	_flush_ribbons()


func _add_cones(at: Vector3, side: Vector3) -> void:
	var yaw: float = atan2(side.x, side.z) + PI * 0.5
	for x: float in [-1.6, 1.6]:
		gen.decor.put("barierka", at + side * x, yaw)
	for x: float in [-3.1, 0.0, 3.1]:
		gen.decor.put("pacholek_drogowy", at + side * x, 0.0)


const C_DIRT := Color(0.43, 0.34, 0.235)
## Przekrój drogi leśnej: [metry od osi, ile w tym miejscu gołej ziemi] - dwie koleiny i trawa między nimi.
const DIRT_PROFILE: Array = [[-2.1, 0.0], [-1.5, 0.7], [-0.95, 1.0], [-0.45, 0.85], [0.0, 0.35], [0.45, 0.85], [0.95, 1.0], [1.5, 0.7], [2.1, 0.0]]
var _ribbons: Dictionary = {}     ## materiał -> _Ribbon


## Droga leśna: ten sam materiał co teren, więc pobocza i koniec drogi przechodzą w trawę bez krawędzi.
func _dirt_track(path: PackedVector2Array) -> void:
	var n: int = path.size()
	_ribbon(path, DIRT_PROFILE, _ground_mat, func(q: Vector2, bare: float, i: int) -> Color:
		return _ground_color(q).lerp(C_DIRT.darkened(0.18 * maxf(bare - 0.8, 0.0) * 5.0), bare * (1.0 - smoothstep(n - 26.0, n - 4.0, i))))


func _asphalt_track(path: PackedVector2Array) -> void:
	_ribbon(path, [[-3.5, -1.0], [-3.4, 1.0], [-1.7, 1.0], [0.0, 1.0], [1.7, 1.0], [3.4, 1.0], [3.5, -1.0]], WorldGenerator.SOLID_MATERIAL,
			func(_q: Vector2, _bare: float, _i: int) -> Color: return C_ASPHALT)


## Wstęga ułożona na siatce terenu (co 1 m): `profile` = [metry od osi, waga]; waga <= 0 to brzeg schowany w ziemi.
func _ribbon(path: PackedVector2Array, profile: Array, mat: Material, color: Callable) -> void:
	if not _ribbons.has(mat):
		_ribbons[mat] = _Ribbon.new()
	var r: _Ribbon = _ribbons[mat]
	var row: int = 0
	for i in path.size():
		var t: Vector2 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if _surface(path[i]) < WATER_Y + 0.35:
			break
		var base: int = r.verts.size()
		for k in profile.size():
			var q: Vector2 = path[i] + Vector2(-t.y, t.x) * float(profile[k][0])
			r.verts.append(Vector3(q.x, _ribbon_y(q, t) if float(profile[k][1]) > 0.0 else _surface(q) - 0.05, q.y))
			r.norms.append(_surface_normal(q))
			r.cols.append(color.call(q, float(profile[k][1]), i))
			if row > 0 and k > 0:
				var a: int = base - profile.size() + k - 1
				r.idx.append_array([a, base + k, a + 1, a, base + k - 1, base + k])   # przodem do góry
		row += 1
		gen.grass.cover_box(Vector3(path[i].x, 0.02, path[i].y), Basis(Vector3(-t.y, 0, t.x), Vector3.UP, Vector3(t.x, 0, t.y)),
				Vector3(absf(float(profile[0][0])) * 1.7, 0.04, 1.1), C_DIRT)


## Wysokość wstęgi: tuż nad terenem, a na jego garbach wyżej, żeby nie wyszedł między wierzchołkami (co 1 m wzdłuż `t`).
func _ribbon_y(q: Vector2, t: Vector2) -> float:
	var y: float = _surface(q)
	return y + 0.06 + maxf(0.0, maxf(_surface(q + t * 0.5) - (y + _surface(q + t)) * 0.5, _surface(q - t * 0.5) - (y + _surface(q - t)) * 0.5))


func _flush_ribbons() -> void:
	for mat: Material in _ribbons:
		var mi := MeshInstance3D.new()
		mi.mesh = (_ribbons[mat] as _Ribbon).commit(mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			gen.add_child(mi)
	_ribbons.clear()


class _Ribbon:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func commit(mat: Material) -> ArrayMesh:
		if idx.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		return mesh


# --- Port -----------------------------------------------------------------------------------

func _port_module(m: Vector2i, outs: Array[int]) -> void:
	var c: Vector3 = gen._center(m)
	gen._flat_box(c, Vector2(WorldGenerator.M, WorldGenerator.M), Color(0.56, 0.56, 0.54), 0.013)
	for d: int in outs:
		_quay_wall(m, d)
	_port_count += 1
	if outs.size() == 1 and _port_count % 5 == 2:
		_crane(m, outs[0])
	elif outs.size() == 1 and _rng.randf() < 0.65:
		# Kontener ma 2,24 x 4,94 m, a moduł 9 m: albo jeden stos wzdłuż nabrzeża, albo rząd
		# do trzech stosów w poprzek (co 2,6 m) - nigdy nie nachodzą na siebie ani na sąsiednie moduły.
		var out: Vector3 = _dir3(outs[0])
		var side: Vector3 = out.cross(Vector3.UP)
		var spots: Array = []  # [środek, obrót]
		# Za bokiem modułu bywa ulica: przy niej zostaje miejsce na chodnik.
		var by_road := func(u: float) -> bool:
			var next: Vector3 = side * signf(u)
			return gen._type.get(m + Vector2i(roundi(next.x), roundi(next.z)), WorldGenerator.EMPTY) == WorldGenerator.ROAD
		if _rng.randf() < 0.4:
			var shift: float = _rng.randf_range(-1.5, 1.5)
			spots.append([c + out * 0.5 + side * (clampf(shift, -0.9, 0.9) if by_road.call(shift) else shift), atan2(side.x, side.z)])
		else:
			var first: int = _rng.randi_range(0, 2)
			for k in range(first, mini(first + _rng.randi_range(1, 3), 3)):
				var u: float = -2.6 + k * 2.6
				if u != 0.0 and by_road.call(u):
					continue
				spots.append([c + out * 0.3 + side * u, atan2(out.x, out.z)])
		for spot: Array in spots:
			var p: Vector3 = spot[0]
			var yaw: float = spot[1]
			gen.decor.containers(p, yaw, _rng.randi_range(1, 3))


## Ściana nabrzeża od wody (do dna), żółta krawędź i pachołki cumownicze.
func _quay_wall(m: Vector2i, d: int) -> void:
	var out: Vector3 = _dir3(d)
	var side: Vector3 = out.cross(Vector3.UP)
	var yaw: float = atan2(side.x, side.z)
	var edge: Vector3 = _edge_mid(m, d)
	var wall_len: float = WorldGenerator.M + 0.8
	var depth: float = 0.05 - SEABED + 0.5
	gen._merge_box(Transform3D(Basis(Vector3.UP, yaw), edge + out * 0.4 + Vector3(0, 0.05 - depth * 0.5, 0)), Vector3(0.8, depth, wall_len), C_CONCRETE)
	gen._merge_box(Transform3D(Basis(Vector3.UP, yaw), edge - out * 0.35 + Vector3(0, 0.03, 0)), Vector3(0.3, 0.03, WorldGenerator.M), C_YELLOW)
	var face: float = atan2(out.x, out.z)
	for k in 3:
		gen._add(CityDecorCatalog.path("poler"), Transform3D(Basis(Vector3.UP, face), edge - out * 0.42 + side * (-3.0 + k * 3.0) + Vector3(0, 0.03, 0)))
	gen._add(CityDecorCatalog.path("odbojnica"), Transform3D(Basis(Vector3.UP, face), edge + out * 0.8 + Vector3(0, 0.05, 0)))


## Suwnica nabrzeżowa (tools/decor/port.py): brama z wysięgnikiem nad wodą i osobny wózek z kabiną
## i chwytakiem, każdy w innym miejscu wysięgnika; w części dźwigów wisi kontener.
func _crane(m: Vector2i, d: int) -> void:
	var out: Vector3 = _dir3(d)
	var side: Vector3 = Vector3.UP.cross(out)
	var o: Vector3 = _edge_mid(m, d)
	var yaw: float = atan2(out.x, out.z)
	for x: float in [-3.8, 3.8]:
		for z: float in [-1.0, -7.8]:
			gen._box_collider(o + side * x + out * z + Vector3.UP * 0.7, Vector3(1.9, 1.4, 1.0), yaw)
			gen._box_collider(o + side * x + out * z + Vector3.UP * 12.0, Vector3(0.9, 24.0, 0.9), yaw)
	gen.decor.put("suwnica", o, yaw)
	var trolley: float = remap(_rng.randf_range(6.0, 26.0), 6.0, 26.0, 5.0, 22.0)
	gen.decor.put("suwnica_wozek", o + out * trolley, yaw)
	if fposmod(trolley * 7.0, 1.0) < 0.6:
		gen._add(CityDecorCatalog.path("kontener_a"), Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), o + out * trolley + Vector3.UP * 11.93))




## Statki (tools/decor/ships.py, dziób = +Z, linia wody y = 0): kontenerowiec przy dłuższym nabrzeżu, statki na redzie
## (na otwartym morzu przed portem), holownik pływający wzdłuż nabrzeża, boje toru wodnego.
func _build_ships() -> void:
	for sub: Array in _side_runs(PORT):
		var mid: Vector2i = sub[floori(sub.size() / 2.0)]
		var out: Vector3 = _dir3(_outward_dirs(mid)[0])
		var side: Vector3 = out.cross(Vector3.UP)
		var edge: Vector3 = _edge_mid(mid, _outward_dirs(mid)[0])
		var yaw: float = atan2(side.x, side.z)  # model statku: długość wzdłuż lokalnej osi Z
		if sub.size() >= 6:
			var ship: String = ["statek_a", "statek_a", "statek_c"][_rng.randi_range(0, 2)]
			var at: Vector3 = edge + out * 10.6
			if gen.river != null:   # ujście rzeki zostaje otwarte: statek cumuje obok albo wcale
				var q: Vector2 = gen.river.local(Vector2(at.x, at.z))
				if absf(q.y - gen.river.mouth()) < 30.0 and absf(q.x) < 70.0:
					var room: float = sub.size() * WorldGenerator.M * 0.5
					var way: float = 1.0 if q.x > 0.0 else -1.0
					at += gen.river._basis() * Vector3(way * (70.0 - absf(q.x)), 0, 0)
					if room < 95.0:
						at = Vector3.INF
			if at != Vector3.INF:
				_place_ship(ship, at, yaw + (PI if _rng.randf() < 0.5 else 0.0), 1.0)
		if sub.size() >= 4:
			var tug := _Boat.new()
			tug.name = "Tug"
			gen.add_child(tug)
			var half_len: float = sub.size() * WorldGenerator.M * 0.45
			tug.setup("holownik", edge + out * 40.0 + Vector3(0, WATER_Y, 0), side, half_len, 4.5)
		# Boje toru wodnego.
		for k in 3:
			for s_: float in [-1.0, 1.0]:
				var p: Vector3 = edge + out * (70.0 + k * 45.0) + side * s_ * 28.0
				gen._add(CityDecorCatalog.path("boja_a" if s_ < 0.0 else "boja_b"), Transform3D(Basis(Vector3.UP, k * 1.3), Vector3(p.x, WATER_Y, p.z)))
	# Statki na redzie: kilka miejsc na głębokiej wodzie przed portem.
	var placed: int = 0
	for arc: Array in _sea_arcs:
		for attempt in 12:
			if placed >= 2 + _sea_arcs.size():
				break
			var ang: float = arc[0] + _rng.randf_range(-arc[1] - 0.4, arc[1] + 0.4)
			var dist: float = _rng.randf_range(260.0, 520.0)
			var c: Vector2 = rect.get_center() + Vector2.from_angle(ang) * (rect.size.length() * 0.5 + dist)
			if _height(c) > SEABED - 1.0:
				continue
			var ship: String = ["statek_a", "statek_b", "statek_c"][_rng.randi_range(0, 2)]
			_place_ship(ship, Vector3(c.x, 0, c.y), _rng.randf() * TAU, _rng.randf_range(0.9, 1.15))
			placed += 1


func _place_ship(model: String, at: Vector3, yaw: float, scale: float) -> void:
	gen._add(CityDecorCatalog.path(model), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), Vector3(at.x, WATER_Y, at.z)))


## Łódka pływająca tam i z powrotem po prostej (dekoracja, liczona lokalnie).
class _Boat:
	extends Node3D
	var _a: Vector3
	var _dir: Vector3
	var _half: float
	var _speed: float
	var _t: float = 0.0
	var _model: Node3D

	func setup(model: String, center: Vector3, dir: Vector3, half_len: float, speed: float) -> void:
		_a = center
		_dir = dir.normalized()
		_half = half_len
		_speed = speed
		_model = (load(CityDecorCatalog.path(model)) as PackedScene).instantiate()
		add_child(_model)
		var look: Color = CityDecorCatalog.look(center)
		for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = CityDecorCatalog.MATERIAL
			mi.set_instance_shader_parameter("look", Vector4(look.r, look.g, look.b, look.a))

	func _process(delta: float) -> void:
		if _model == null:
			return
		_t += delta * _speed / maxf(_half, 1.0)
		var s: float = sin(_t)  # łagodne zwalnianie i zawracanie na końcach
		var heading: Vector3 = _dir * (1.0 if cos(_t) >= 0.0 else -1.0)
		_model.global_position = _a + _dir * s * _half + Vector3(0, sin(_t * 3.0) * 0.08, 0)
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(heading.x, heading.z), clampf(delta * 1.5, 0.0, 1.0))


# --- Obwodnica ------------------------------------------------------------------------------

func _highway_module(m: Vector2i, outs: Array[int]) -> void:
	var c: Vector3 = gen._center(m)
	var inward: Vector3 = -_dir3(outs[0])
	if outs.size() == 1 and _rng.randf() < 0.45:
		# Parking pod estakadą.
		_parkings[m] = true
		gen._flat_box(c, Vector2(WorldGenerator.M, WorldGenerator.M), Color(0.3, 0.3, 0.32), 0.012)
		var side: Vector3 = inward.cross(Vector3.UP)
		for k in 4:
			var x: float = -3.4 + k * 2.3
			gen._merge_box(Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.z)), c + side * (x - 1.15) + Vector3(0, 0.03, 0)), Vector3(0.12, 0.02, 4.6), C_WHITE)
			if _rng.randf() < 0.55:
				_rng.randi_range(0, 3)  # (dawniej model auta - zostaje, żeby reszta losowania się nie zmieniła)
				var heading: float = atan2(inward.x, inward.z) + (PI if _rng.randf() < 0.5 else 0.0)
				gen.add_parked(c + side * x, heading)
	else:
		# Zieleń pod estakadą i billboard frontem do ulicy.
		for k in _rng.randi_range(2, 4):
			var p: Vector3 = c + Vector3(_rng.randf_range(-3.5, 3.5), 0, _rng.randf_range(-3.5, 3.5))
			gen._add(CityDecorCatalog.path(CityDecor.BUSHES[_rng.randi_range(0, CityDecor.BUSHES.size() - 1)]),
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.3)), p))
		if outs.size() == 1 and _rng.randf() < 0.5 and _deck_dist(Vector2(c.x, c.z) - Vector2(inward.x, inward.z) * 1.5) > 8.0:
			_billboard(c - inward * 1.5, inward)


## Billboard przodem w stronę `facing` (reklamy: tools/textures/billboards.py).
func _billboard(at: Vector3, facing: Vector3) -> void:
	gen.decor.put("billboard", at, atan2(facing.x, facing.z), 1.25)


## Estakada: jedna ciągła trasa na każdy odcinek obwodnicy - narożniki miasta objeżdża
## szerokim łukiem, a na końcach odbija od miasta łagodnie (albo jedzie dalej prosto,
## gdy odcinek kończy się przy narożniku) i znika w tunelu we wzgórzu albo we mgle.
## Geometria to jedna ciągła bryła wyciągnięta wzdłuż trasy (bez szczelin na łukach).
const CORNER_TANGENT: float = 52.0  ## łuk na narożniku miasta (promień 52 m, nad rogiem obwodnicy)
const END_TANGENT: float = 46.0     ## odbicie na końcu: 28° z promieniem ~185 m
const END_ANGLE: float = 28.0
const LEG_LENGTH: float = 430.0
const DECK_CLEAR: float = 20.0      ## tyle [m] między osiami dwóch estakad
const MIN_DECK_RUN: int = 8      ## krótsze odcinki obwodnicy - tylko zieleń / parking, bez estakady


func _plan_highways() -> void:
	var t: Array[int] = []
	for m in ring:
		t.append(types[m])
	var runs: Array = _runs(t)
	var decks: Array = []   # [pierwszy moduł na obwodzie, liczba modułów]
	for run: Array in runs:
		if run[2] == HIGHWAY:
			decks.append([run[0], run[1]] if runs.size() > 1 else [run[0] + 1, run[1] - 1])  # cała obwodnica - rozcięta na narożniku
	decks = decks.filter(func(d: Array) -> bool:
		return _deck_mods(d).filter(func(m: Vector2i) -> bool: return _outward_dirs(m).size() == 1).size() >= MIN_DECK_RUN)
	# Trasy sąsiednich odcinków potrafią się przeciąć (wszystkie jadą na tej samej wysokości): łączymy je wtedy w jedną.
	for guard in 24:
		_lay_decks(decks)
		var pair: Vector2i = _clash()
		if pair.x < 0:
			break
		_join_decks(decks, pair)
	for k in _hw_paths.size():
		var pts: PackedVector3Array = _hw_paths[k]
		for i in range(_hw_visible[k].x, _hw_visible[k].y + 1):
			_occ_mark(Vector2(pts[i].x, pts[i].z), 8.0, OCC_DECK)
	_carve = true


func _deck_mods(deck: Array) -> Array:
	var mods: Array = []
	for k in int(deck[1]):
		mods.append(ring[(int(deck[0]) + k) % ring.size()])
	return mods


func _lay_decks(decks: Array) -> void:
	_hw_paths.clear()
	_hw_visible.clear()
	_hw_portals.clear()
	for d: Array in decks.duplicate():
		var pts: PackedVector3Array = _highway_path(_deck_mods(d))
		if pts.size() > 2:
			_hw_paths.append(pts)
		else:
			_hw_visible.remove_at(_hw_visible.size() - 1)
			_hw_portals.remove_at(_hw_portals.size() - 1)
			decks.erase(d)


## Dwie trasy, które na widocznym odcinku podchodzą do siebie bliżej niż na szerokość jezdni (albo (-1, -1)).
## (i, i) = trasa dookoła prawie całego miasta, której końce się krzyżują.
func _clash() -> Vector2i:
	for i in _hw_paths.size():
		for j in range(i, _hw_paths.size()):
			if i == j and _hw_paths[i][0] == _hw_paths[i][-1]:
				continue   # pętla
			for u in range(_hw_visible[i].x, _hw_visible[i].y + 1, 2):
				var p: Vector3 = _hw_paths[i][u]
				for v in range(_hw_visible[j].x if i != j else u + 40, _hw_visible[j].y + 1, 2):
					if p.distance_squared_to(_hw_paths[j][v]) < DECK_CLEAR * DECK_CLEAR:
						return Vector2i(i, j)
	return Vector2i(-1, -1)


## Dwa odcinki stają się jednym: estakada przechodzi też nad krótszą przerwą między nimi (za ogrodami, nad rzeką).
## Przez port się nie da (suwnice, statki) - wtedy znika krótszy odcinek.
func _join_decks(decks: Array, pair: Vector2i) -> void:
	var a: Array = decks[pair.x]
	var b: Array = decks[pair.y]
	var n: int = ring.size()
	if pair.x == pair.y:   # końce tej samej trasy: pętla wokół miasta, a przy porcie krótsza trasa
		var rest: Array = range(int(a[1]), n)
		if rest.all(func(k: int) -> bool: return types[ring[(int(a[0]) + k) % n]] != PORT):
			a[1] = n
		elif int(a[1]) > MIN_DECK_RUN + 8:
			a[0] = int(a[0]) + 4
			a[1] = int(a[1]) - 8
		else:
			decks.erase(a)
		return
	var best: Array = []
	for order: Array in [[a, b], [b, a]]:
		var from: int = int(order[0][0]) + int(order[0][1])
		var gap: int = posmod(int(order[1][0]) - from, n)
		var free: bool = range(gap).all(func(k: int) -> bool: return types[ring[(from + k) % n]] != PORT)
		if free and (best.is_empty() or gap < best[2]):
			best = [order[0], order[1], gap]
	if best.is_empty():
		decks.erase(a if int(a[1]) < int(b[1]) else b)
		return
	decks.erase(a)
	decks.erase(b)
	decks.append([best[0][0], int(best[0][1]) + int(best[2]) + int(best[1][1])])


func _highway_path(mods: Array) -> PackedVector3Array:
	if mods.size() == ring.size():
		return _highway_loop()
	# Końce na narożniku - pomijamy (estakada jedzie dalej prosto wzdłuż boku).
	while mods.size() > 2 and _outward_dirs(mods[0]).size() != 1:
		mods.remove_at(0)
	while mods.size() > 2 and _outward_dirs(mods[-1]).size() != 1:
		mods.remove_at(mods.size() - 1)
	var poly := PackedVector3Array()
	var tangents: PackedFloat32Array = []
	var a: Vector2i = mods[0]
	var b: Vector2i = mods[-1]
	var a_leg: Array = _end_leg(a, mods[1])
	var b_leg: Array = _end_leg(b, mods[-2])
	poly.append(_ring_point(a) + a_leg[0] * LEG_LENGTH)
	tangents.append(0.0)
	poly.append(_ring_point(a))
	tangents.append(a_leg[1])
	for k in range(1, mods.size() - 1):
		if _outward_dirs(mods[k]).size() == 2:
			poly.append(_ring_point(mods[k]))
			tangents.append(CORNER_TANGENT)
	poly.append(_ring_point(b))
	tangents.append(b_leg[1])
	poly.append(_ring_point(b) + b_leg[0] * LEG_LENGTH)
	tangents.append(0.0)
	var pts: PackedVector3Array = _smooth_path(poly, tangents, 3.0)
	# Obcięcie obu wylotów za portalem tunelu (dalej trasa i tak jest pod ziemią).
	# Jezdnia jest widoczna od portalu do portalu, za portalem jeszcze 30 m pod ziemią (auta znikają w tunelu).
	var portals: Array = []
	var lo: int = 0
	var hi: int = pts.size() - 1
	var mid: int = floori(pts.size() / 2.0)
	for i in range(mid, -1, -1):
		if _height(Vector2(pts[i].x, pts[i].z)) > DECK_H + 2.0:
			portals.append([pts[i], (pts[maxi(i - 1, 0)] - pts[i]).normalized()])
			lo = maxi(i - 10, 0)
			break
	for i in range(mid, pts.size()):
		if _height(Vector2(pts[i].x, pts[i].z)) > DECK_H + 2.0:
			portals.append([pts[i], (pts[mini(i + 1, pts.size() - 1)] - pts[i]).normalized()])
			hi = mini(i + 10, pts.size() - 1)
			break
	var out: PackedVector3Array = pts.slice(lo, hi + 1)
	_hw_visible.append(Vector2i(10 if lo > 0 else 0, out.size() - (11 if hi < pts.size() - 1 else 1)))
	_hw_portals.append(portals)
	return out


## Obwodnica dookoła całego miasta: zamknięta pętla bez tuneli (pierwszy punkt = ostatni).
func _highway_loop() -> PackedVector3Array:
	var start: Vector3 = _ring_point(ring[10])
	var poly := PackedVector3Array([start])
	var tangents: PackedFloat32Array = [0.0]
	for k in range(11, ring.size() + 10):
		var m: Vector2i = ring[k % ring.size()]
		if _outward_dirs(m).size() == 2:
			poly.append(_ring_point(m))
			tangents.append(CORNER_TANGENT)
	poly.append(start)
	tangents.append(0.0)
	var pts: PackedVector3Array = _smooth_path(poly, tangents, 3.0)
	pts[-1] = start
	_hw_visible.append(Vector2i(0, pts.size() - 1))
	_hw_portals.append([])
	return pts


## Kierunek wylotu z końca odcinka [kierunek, długość stycznej]: dalej wzdłuż boku,
## odchylony od miasta o END_ANGLE - chyba że tuż za końcem jest narożnik (wtedy prosto).
func _end_leg(m: Vector2i, inner: Vector2i) -> Array:
	var along: Vector3 = (gen._center(m) - gen._center(inner)).normalized()
	var idx: int = ring.find(m)
	var step: int = 1 if ring[(idx + 1) % ring.size()] != inner else -1
	for k in range(1, 3):
		if _outward_dirs(ring[(idx + step * k + ring.size()) % ring.size()]).size() == 2:
			return [along, 0.0]
	var n: Vector3 = _ring_normal(m)
	var ang: float = deg_to_rad(END_ANGLE)
	return [(along * cos(ang) + n * sin(ang)).normalized(), END_TANGENT]


func _build_highways() -> void:
	var paths: Array = []
	for k in _hw_paths.size():
		_extrude_deck(_hw_paths[k], _hw_visible[k])
		for portal: Array in _hw_portals[k]:
			_portal(portal[0], portal[1])
		paths.append([_hw_paths[k], _hw_paths[k][0] == _hw_paths[k][-1]])
	if not paths.is_empty():
		var traffic := HighwayTraffic.new()
		traffic.name = "HighwayTraffic"
		gen.add_child(traffic)
		traffic.setup(paths, DECK_H, gen.seed_value)


## Odległość od osi najbliższej estakady (w poziomie).
func _deck_dist(p: Vector2) -> float:
	var best: float = INF
	for pts: PackedVector3Array in _hw_paths:
		for k in range(0, pts.size(), 2):
			best = minf(best, p.distance_squared_to(Vector2(pts[k].x, pts[k].z)))
	return sqrt(best)


## Ciągłe odcinki danego typu na jednym boku (moduły z jednym kierunkiem na zewnątrz).
func _side_runs(kind: int) -> Array:
	var out: Array = []
	var cur: Array = []
	var cur_dir: int = -1
	for i in ring.size() + 1:
		var m: Vector2i = ring[i % ring.size()]
		var outs: Array[int] = _outward_dirs(m)
		var ok: bool = i < ring.size() and types[m] == kind and outs.size() == 1
		if ok and (cur.is_empty() or outs[0] == cur_dir):
			cur.append(m)
			cur_dir = outs[0]
			continue
		if not cur.is_empty():
			out.append(cur)
		cur = [m] if ok else []
		cur_dir = outs[0] if ok else -1
	# Odcinek na początku listy może być dalszym ciągiem ostatniego (obwód jest cykliczny).
	if out.size() > 1 and out[0][0] == ring[0] and out[-1][-1] == ring[ring.size() - 1] \
			and _outward_dirs(out[0][0]) == _outward_dirs(out[-1][-1]):
		out[-1].append_array(out[0])
		out.remove_at(0)
	return out


func _ring_point(m: Vector2i) -> Vector3:
	var p: Vector3 = gen._center(m)
	for d: int in _outward_dirs(m):
		p += _dir3(d) * (WorldGenerator.M * 0.5 + DECK_OFF)
	return p


func _ring_normal(m: Vector2i) -> Vector3:
	var n := Vector3.ZERO
	for d: int in _outward_dirs(m):
		n += _dir3(d)
	return n.normalized()


func _portal(at: Vector3, normal: Vector3) -> void:
	gen._add(CityDecorCatalog.path("tunel"), Transform3D(Basis(Vector3.UP, atan2(-normal.x, -normal.z)), Vector3(at.x, 0, at.z)))


## Łamana z zaokrąglonymi wierzchołkami (łuk okręgu styczny do obu odcinków w odległości
## tangents[i] od wierzchołka - stały promień, bez ostrzejszego środka), punkty co ~`step` m.
func _smooth_path(poly: PackedVector3Array, tangents: PackedFloat32Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array([poly[0]])
	for i in range(1, poly.size() - 1):
		var a: Vector3 = poly[i - 1]
		var b: Vector3 = poly[i]
		var c: Vector3 = poly[i + 1]
		var d1: Vector3 = (b - a).normalized()
		var d2: Vector3 = (c - b).normalized()
		var r: float = minf(tangents[i], minf(a.distance_to(b), b.distance_to(c)) * 0.48)
		if r < 0.5 or d1.dot(d2) > 0.9995:
			_line_to(out, b, step)
			continue
		var p0: Vector3 = b - d1 * r
		var turn: float = d1.signed_angle_to(d2, Vector3.UP)
		var radius: float = r / tan(absf(turn) * 0.5)
		var center: Vector3 = p0 + (d2 - d1 * d1.dot(d2)).normalized() * radius
		_line_to(out, p0, step)
		var n: int = maxi(4, int(ceil(absf(turn) * radius / step)))
		for k in range(1, n + 1):
			out.append(center + (p0 - center).rotated(Vector3.UP, turn * float(k) / n))
	_line_to(out, poly[poly.size() - 1], step)
	return out


func _line_to(out: PackedVector3Array, to: Vector3, step: float) -> void:
	var from: Vector3 = out[out.size() - 1]
	var d: float = from.distance_to(to)
	if d < 0.01:
		return
	var n: int = maxi(1, int(ceil(d / step)))
	for k in range(1, n + 1):
		out.append(from.lerp(to, float(k) / n))


# --- Zajętość terenu za miastem (las, filary i dodatki się nie nakładają) ----------------------

func _occ_mark(p: Vector2, r: float, flag: int) -> void:
	for x in range(floori((p.x - r) / OCC_CELL), floori((p.x + r) / OCC_CELL) + 1):
		for z in range(floori((p.y - r) / OCC_CELL), floori((p.y + r) / OCC_CELL) + 1):
			var k := Vector2i(x, z)
			_occ[k] = _occ.get(k, 0) | flag


func _occ_at(p: Vector2) -> int:
	return _occ.get(Vector2i(floori(p.x / OCC_CELL), floori(p.y / OCC_CELL)), 0)


func _occ_free(p: Vector2, r: float, mask: int) -> bool:
	for x in range(floori((p.x - r) / OCC_CELL), floori((p.x + r) / OCC_CELL) + 1):
		for z in range(floori((p.y - r) / OCC_CELL), floori((p.y + r) / OCC_CELL) + 1):
			if _occ.get(Vector2i(x, z), 0) & mask:
				return false
	return true


## Moduł miasta pod punktem (albo (-9999, ...) poza miastem).
func _module_at(p: Vector3) -> Vector2i:
	if not rect.has_point(Vector2(p.x, p.z)):
		return Vector2i(-9999, -9999)
	return Vector2i(roundi((p.x - WorldGenerator.ORIGIN.x) / WorldGenerator.M), roundi((p.z - WorldGenerator.ORIGIN.y) / WorldGenerator.M))


## Przekrój estakady wyciągnięty wzdłuż trasy, obrys przeciwnie do wskazówek zegara: [x, y, kolor odcinka do następnego
## punktu]. Dźwigar skrzynkowy, wsporniki, bariery New Jersey po bokach i w środku, dwie jezdnie.
const DECK_OUTLINE: Array = [
	[-3.2, -1.5, 0], [3.2, -1.5, 0], [4.9, -0.5, 0], [6.55, -0.32, 0], [6.55, 0.02, 0], [6.5, 0.02, 0], [6.5, 1.0, 0], [6.26, 1.0, 0],
	[6.17, 0.38, 0], [5.98, 0.16, 0], [5.98, 0.05, 1], [0.32, 0.05, 0], [0.3, 0.16, 0], [0.13, 0.38, 0], [0.08, 0.9, 0],
	[-0.08, 0.9, 0], [-0.13, 0.38, 0], [-0.3, 0.16, 0], [-0.32, 0.05, 1], [-5.98, 0.05, 0], [-5.98, 0.16, 0], [-6.17, 0.38, 0],
	[-6.26, 1.0, 0], [-6.5, 1.0, 0], [-6.5, 0.02, 0], [-6.55, 0.02, 0], [-6.55, -0.32, 0], [-4.9, -0.5, 0], [-3.2, -1.5, 0],
]


## Ekran akustyczny: cokół, żebrowane kasety i jasny pas u góry (obrys jak wyżej, x od osi ekranu).
func _screen_outline() -> Array:
	var right: Array = [[0.09, 1.0, 0], [0.09, 1.5, 2]]
	var y: float = 1.5
	while y < 3.45:
		right.append_array([[0.05, y + 0.02, 2], [0.05, y + 0.09, 2], [0.10, y + 0.13, 2], [0.10, y + 0.2, 2]])
		y += 0.2
	right.append_array([[0.03, 3.52, 3], [0.03, 4.15, 4], [0.07, 4.15, 4], [0.07, 4.24, 4]])
	var out: Array = right.duplicate()
	for k in range(right.size() - 1, -1, -1):   # lustrzana druga strona, z góry na dół
		out.append([-float(right[k][0]), right[k][1], right[maxi(k - 1, 0)][2]])
	return out


## Ekran nie urywa się pionową ścianą: na ostatnich SCREEN_TAPER metrach opada aż do bariery (klatka[5] = ułamek wysokości).
const SCREEN_TAPER: float = 24.0


func _taper_screens(frames: Array) -> void:
	for way: int in [1, -1]:
		var far: float = SCREEN_TAPER
		for k in frames.size():
			var i: int = k if way == 1 else frames.size() - 1 - k
			var was: int = i - way
			if was >= 0 and was < frames.size():
				far = 0.0 if frames[was][3] != frames[i][3] else far + (frames[was][0] as Vector3).distance_to(frames[i][0])
			frames[i][5] = minf(frames[i][5], smoothstep(0.0, SCREEN_TAPER, far))


func _extrude_deck(pts: PackedVector3Array, visible: Vector2i) -> void:
	var n: int = pts.size()
	var frames: Array = []  # [punkt, wektor w prawo, widoczny, ekran po stronie (-1/0/1)]
	for i in n:
		var t: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var right: Vector3 = t.cross(Vector3.UP).normalized()
		var p: Vector3 = pts[i]
		var ground: float = _height(Vector2(p.x, p.z))
		var wall: int = 0
		if _out_dist(Vector2(p.x, p.z)) < DECK_OFF + 3.0:
			var l: Vector3 = p - right * 6.25
			var r: Vector3 = p + right * 6.25
			var cc: Vector2 = rect.get_center()
			wall = -1 if Vector2(l.x, l.z).distance_to(cc) < Vector2(r.x, r.z).distance_to(cc) else 1
		frames.append([p, right, i >= visible.x and i <= visible.y and ground <= DECK_H + 2.5, wall, ground, 1.0])
	_taper_screens(frames)
	var colors: Array[Color] = [C_CONCRETE, C_ASPHALT, C_PANEL, C_PANEL_TOP, C_STEEL, C_WHITE, C_YELLOW]
	var screen: Array = _screen_outline()
	var next_lamp: float = 12.0
	var chunk := _Extruder.new()
	var travelled: float = 0.0
	var next_pillar: float = 0.0
	for i in n - 1:
		var f0: Array = frames[i]
		var f1: Array = frames[i + 1]
		if f0[2] and f1[2]:
			chunk.outline(f0, f1, DECK_OUTLINE, 0.0, DECK_H, colors)
			for x: float in [-5.75, 5.6]:      # linie krawędziowe i żółte przy barierze środkowej
				chunk.outline(f0, f1, [[x + 0.15, 0.056, 5], [x, 0.056, 5]], 0.0, DECK_H, colors)
			for x: float in [-0.7, 0.58]:
				chunk.outline(f0, f1, [[x + 0.12, 0.056, 6], [x, 0.056, 6]], 0.0, DECK_H, colors)
			if f0[3] != 0 and f1[3] == f0[3]:
				chunk.outline(f0, f1, screen, f0[3] * 6.38, DECK_H, colors, f0[5], f1[5])
			for s: int in [-1, 1]:             # poręcz na barierze (tam, gdzie nie ma ekranu)
				if f0[3] != s or f1[3] != s:
					chunk.prism(f0, f1, s * 6.38 - 0.03, s * 6.38 + 0.03, DECK_H + 1.26, DECK_H + 1.32, C_STEEL)
			var seg: Vector3 = (f1[0] as Vector3) - (f0[0] as Vector3)
			if i % 4 == 0:
				for lane: float in [-3.1, 3.1]:
					var mid: Vector3 = (f0[0] as Vector3).lerp(f1[0], 0.5) + (f0[1] as Vector3) * lane + Vector3(0, DECK_H + 0.07, 0)
					gen._merge_box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), mid), Vector3(0.15, 0.02, 2.2), C_WHITE, false)
			if f0[3] != 0 and i % 5 == 0 and f0[5] > 0.15:
				var tall: float = 0.25 + 3.25 * float(f0[5])
				var post: Vector3 = (f0[0] as Vector3) + (f0[1] as Vector3) * (f0[3] * 6.38) + Vector3(0, DECK_H + 0.85 + tall * 0.5, 0)
				gen._merge_box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), post), Vector3(0.28, tall, 0.2), C_STEEL)
			if i % 2 == 0:
				for s: int in [-1, 1]:
					if f0[3] != s:
						gen._merge_box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (f0[0] as Vector3) + (f0[1] as Vector3) * (s * 6.38) + Vector3(0, DECK_H + 1.13, 0)),
								Vector3(0.05, 0.28, 0.05), C_STEEL, false)
			if travelled >= next_lamp and i > visible.x + 6 and i < visible.y - 6:
				next_lamp = travelled + 32.0
				gen._add(CityDecorCatalog.path("lampa_estakada"), Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (f0[0] as Vector3) + Vector3(0, DECK_H + 0.9, 0)))
			var under: int = gen._type.get(_module_at(f0[0]), WorldGenerator.BOUNDARY)
			if travelled >= next_pillar and float(f0[4]) < DECK_H - 2.0 and under == WorldGenerator.BOUNDARY \
					and not (_occ_at(Vector2(f0[0].x, f0[0].z)) & OCC_TRACK) and not _in_river(f0[0]):
				next_pillar = travelled + 15.0
				# Na narożniku filar stoi jeszcze w mieście: tam musi zatrzymywać (za granicą kolizja tylko zasłania trawę).
				gen._box_collider(Vector3(f0[0].x, 2.5, f0[0].z), Vector3(2.3, 5.0, 2.3), atan2(seg.x, seg.z))
				gen._add(CityDecorCatalog.path("filar"), Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), Vector3(f0[0].x, DECK_H - 1.5, f0[0].z)))
		travelled += (f0[0] as Vector3).distance_to(f1[0])
		if chunk.quads > 3500 or i == n - 2:
			var near: bool = rect.grow(40.0).has_point(Vector2(f1[0].x, f1[0].z))
			chunk.flush(gen, near)
			chunk = _Extruder.new()


func _in_river(p: Vector3) -> bool:
	return gen.river != null and absf(gen.river.local(Vector2(p.x, p.z)).x) < CityRiver.BED_HALF + 5.0


## Zbiera prostopadłościany wyciągnięte między kolejnymi przekrojami trasy w jedną siatkę.
class _Extruder:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var quads: int = 0

	## Prostopadłościan od przekroju f0 do f1: x - w poprzek (w prawo), y - wysokość.
	func prism(f0: Array, f1: Array, x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
		var p0: Vector3 = f0[0]
		var r0: Vector3 = f0[1]
		var p1: Vector3 = f1[0]
		var r1: Vector3 = f1[1]
		var c := func(p: Vector3, r: Vector3, x: float, y: float) -> Vector3:
			return Vector3(p.x, 0, p.z) + r * x + Vector3.UP * y
		_quad(c.call(p0, r0, x0, y1), c.call(p0, r0, x1, y1), c.call(p1, r1, x1, y1), c.call(p1, r1, x0, y1), Vector3.UP, Vector3.UP, col)
		_quad(c.call(p0, r0, x0, y0), c.call(p0, r0, x1, y0), c.call(p1, r1, x1, y0), c.call(p1, r1, x0, y0), Vector3.DOWN, Vector3.DOWN, col)
		_quad(c.call(p0, r0, x1, y0), c.call(p0, r0, x1, y1), c.call(p1, r1, x1, y1), c.call(p1, r1, x1, y0), r0, r1, col)
		_quad(c.call(p0, r0, x0, y0), c.call(p0, r0, x0, y1), c.call(p1, r1, x0, y1), c.call(p1, r1, x0, y0), -r0, -r1, col)

	## Obrys [x, y, kolor] wyciągnięty od przekroju f0 do f1 (bez denek), przesunięty o `dx`; k0 i k1 obniżają to, co wystaje nad 1 m.
	func outline(f0: Array, f1: Array, pts: Array, dx: float, y0: float, colors: Array[Color], k0: float = 1.0, k1: float = 1.0) -> void:
		var p0 := Vector3(f0[0].x, y0, f0[0].z)
		var p1 := Vector3(f1[0].x, y0, f1[0].z)
		var r0: Vector3 = f0[1]
		var r1: Vector3 = f1[1]
		for k in pts.size() - 1:
			var a := Vector2(float(pts[k][0]) + dx, pts[k][1])
			var b := Vector2(float(pts[k + 1][0]) + dx, pts[k + 1][1])
			var n := Vector2(b.y - a.y, a.x - b.x).normalized()
			var h := func(y: float, k: float) -> Vector3: return Vector3.UP * (y if k >= 1.0 or y <= 1.0 else 1.0 + (y - 1.0) * k)
			_quad(p0 + r0 * a.x + h.call(a.y, k0), p0 + r0 * b.x + h.call(b.y, k0), p1 + r1 * b.x + h.call(b.y, k1), p1 + r1 * a.x + h.call(a.y, k1),
					r0 * n.x + Vector3.UP * n.y, r1 * n.x + Vector3.UP * n.y, colors[pts[k][2]])

	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3, col: Color) -> void:
		var base: int = verts.size()
		var n_mid: Vector3 = (n0 + n1).normalized()
		verts.append_array([a, b, c, d])
		norms.append_array([n0, n0, n1, n1] if n0 != n1 else [n0, n0, n0, n0])
		cols.append_array([col, col, col, col])
		# Front Godota = zgodnie ze wskazówkami: normalna z iloczynu ma wskazywać do środka.
		if (b - a).cross(c - a).dot(n_mid) > 0.0:
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		quads += 1

	func flush(gen: WorldGenerator, shadow: bool) -> void:
		if verts.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, WorldGenerator.SOLID_MATERIAL)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gen.add_child(mi)


# --- Punkty orientacyjne -----------------------------------------------------------------------------------

## Na każdej stronie świata co innego: po tym, co widać na końcu ulicy, wiadomo, dokąd się jedzie. Nad portem latarnia morska,
## za estakadą turbiny, na wzgórzach wiatrak, góralska wioska albo gospodarstwo z polem.
const HUBS: Dictionary = {"wiatrak": Vector3(0, 11.3, 3.5), "turbina": Vector3(0, 38.6, 3.3)}   ## piasty śmigieł (tools/decor/rim.py)


func _plan_landmarks() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = gen.seed_value * 23 + 5
	var rural: Array = []
	var pool: Array = ["wiatrak", "wioska", "gospodarstwo"]
	while not pool.is_empty():
		rural.append(pool.pop_at(r.randi_range(0, pool.size() - 1)))
	rural.append("wiatrak")   # czwarta strona wzgórz
	for d: int in [WorldGenerator.N, WorldGenerator.E, WorldGenerator.S, WorldGenerator.W]:
		var count: Array[int] = [0, 0, 0]
		for m in ring:
			if d in _outward_dirs(m):
				count[types[m]] += 1
		var lit: bool = landmarks.any(func(l: Dictionary) -> bool: return l["kind"] == "latarnia")   # latarnia jest jedna
		if count[PORT] >= MIN_RUN and not lit and _try_landmark("latarnia", d, 11.0, r):
			continue
		if count[HIGHWAY] > count[HILLS]:
			_try_landmark("turbiny", d, 7.0, r)
			continue
		var kind: String = rural[0]
		if _try_landmark(kind, d, 15.0 if kind == "wiatrak" else 27.0, r):
			rural.pop_front()
		elif not _try_landmark("wiatrak", d, 13.0, r):
			_try_landmark("turbiny", d, 7.0, r)


func _try_landmark(kind: String, d: int, room: float, r: RandomNumberGenerator) -> bool:
	var out := Vector2(_step_of(_dir3(d)))
	var best := Vector2.INF
	var score: float = -INF
	for q: Array in (_shore_spots(d) if kind == "latarnia" else _street_spots(d, Vector2(130, 250) if kind == "turbiny" else (Vector2(50, 140) if room < 20.0 else Vector2(48, 96)))):
		var p: Vector2 = q[0]
		var h: float = _height(p)
		if h < 4.0 or h > 44.0 or not _occ_free(p, room, OCC_DECK | OCC_TRACK | OCC_YARD) or absf(h - _height(p, true)) > 2.0:   # nie na górze z tunelem
			continue
		if _deck_dist(p) < room + 10.0 or (gen.river != null and absf(gen.river.local(p).x) < room + 22.0):   # także nad podziemnym końcem trasy
			continue
		if landmarks.any(func(l: Dictionary) -> bool: return p.distance_to(l["at"]) < 170.0):
			continue
		var steep: float = 0.0
		for o: Vector2 in [Vector2(room, 0), Vector2(-room, 0), Vector2(0, room), Vector2(0, -room)]:
			steep = maxf(steep, absf(_height(p + o * 0.8) - h))
		if kind != "latarnia" and (steep > room * 0.5 or _weights(p).x > 0.12):
			continue
		var s: float = h * 0.8 - steep * 0.7 + float(q[1]) + r.randf() * 4.0
		if s > score:
			score = s
			best = p
	if best == Vector2.INF:
		return false
	var spots: Array = [best]
	if kind == "turbiny":   # farma: obok niej jeszcze dwie, na przemian bliżej i dalej
		for o: Vector2 in [out.orthogonal() * 62.0 + out * 26.0, out.orthogonal() * -58.0 + out * 34.0]:
			if _height(best + o) > 1.0 and _occ_free(best + o, room, OCC_DECK | OCC_TRACK | OCC_YARD):
				spots.append(best + o)
	for at: Vector2 in spots:
		var y: float = _height(at) + (0.8 if kind == "latarnia" else 0.0)
		if kind in ["wiatrak", "wioska", "gospodarstwo"]:   # na wzniesieniu, które z ulicy wystaje ponad dachy
			y = maxf(y, minf(0.17 * (_out_dist(at) + 45.0), y + 13.0))
		landmarks.append({"kind": "turbina" if kind == "turbiny" else kind, "at": at, "y": y, "r": room, "face": -out, "side": d,
				"tilt": 0.24 if room > 20.0 else 0.0})   # osada na zboczu pochylonym do miasta: grzbiet jej nie zasłania
		_occ_mark(at, room, OCC_YARD)
	# Polana przed obiektem, żeby drzewa go nie zasłaniały.
	var inner: float = maxf(0.0, _out_dist(best) - 24.0)
	var t: float = 0.0
	while t < inner and kind != "turbiny":
		_occ_mark(best - out * t, lerpf(room * 0.75, 5.0, t / maxf(inner, 1.0)), OCC_YARD)
		t += 6.0
	return true


## Miejsca na przedłużeniu ulic: [punkt, premia]. Widać je z daleka, patrząc wzdłuż ulicy.
func _street_spots(d: int, reach: Vector2) -> Array:
	var out: Array = []
	var along_x: bool = d in [WorldGenerator.N, WorldGenerator.S]
	var line: Array = gen._xl if along_x else gen._zl
	for k in range(1, line.size() - 1):
		var m: Vector2i = {WorldGenerator.N: Vector2i(line[k], gen._bmin), WorldGenerator.S: Vector2i(line[k], gen._bmax),
				WorldGenerator.W: Vector2i(gen._amin, line[k]), WorldGenerator.E: Vector2i(gen._amax, line[k])}[d]
		var edge: Vector3 = _edge_mid(m, d)
		var dist: float = reach.x
		while dist <= reach.y:
			var p: Vector3 = edge + _dir3(d) * dist
			out.append([Vector2(p.x, p.z), -0.04 * absf(dist - lerpf(reach.x, reach.y, 0.4))])
			dist += 9.0
	return out


## Cypel nad portem: ląd, z którego w stronę morza jest zaraz woda.
func _shore_spots(d: int) -> Array:
	var out: Array = []
	var o := Vector2(_step_of(_dir3(d)))
	var c: Vector2 = rect.get_center()
	var half: float = (rect.size.x if o.x == 0.0 else rect.size.y) * 0.5
	var edge: float = (rect.size.y if o.x == 0.0 else rect.size.x) * 0.5
	var t: float = -half - 60.0
	while t <= half + 60.0:
		var dist: float = 34.0
		while dist < 170.0:
			var p: Vector2 = c + o * (edge + dist) + o.orthogonal() * t
			if _height(p) > 4.0:
				var wet: float = INF
				for k in 8:
					var a := Vector2.from_angle(TAU * k / 8.0)
					for far: float in [14.0, 24.0, 36.0]:
						if _height(p + a * far) < WATER_Y - 0.5:
							wet = minf(wet, far)
				if wet < INF:
					out.append([p, 14.0 - wet * 0.4 - dist * 0.05])
			dist += 12.0
		t += 12.0
	return out


func _build_landmarks() -> void:
	for l: Dictionary in landmarks:
		var at: Vector2 = l["at"]
		var face: Vector2 = l["face"]
		var yaw: float = atan2(face.x, face.y)
		match l["kind"]:
			"latarnia":
				gen._add(CityDecorCatalog.path("latarnia_morska"), Transform3D(Basis(Vector3.UP, yaw), _ground(at, -0.1)))
			"wiatrak":
				_mill("wiatrak", at, yaw + 0.35, 1.25, 0.5)
			"turbina":
				_mill("turbina", at, yaw + 0.5, 1.0, 0.85 + 0.12 * sin(at.x))
			"wioska":
				for h: Array in [[-22.0, 6.0, "goralski"], [-7.0, -5.0, "goralski_duzy"], [9.0, -2.0, "weranda"], [23.0, 7.0, "goralski"], [1.0, -20.0, "stodola"], [-21.0, -13.0, "domek_deska"]]:
					_cottage(h[2], at + face.orthogonal() * float(h[0]) + face * float(h[1]), face.rotated(float(h[0]) * 0.012))
			"gospodarstwo":
				for h: Array in [[-17.0, 0.0, "stodola"], [0.0, -7.0, "weranda"], [14.0, -8.0, "silosy"], [25.0, 0.0, "stodola_garaz"]]:
					_cottage(h[2], at + face.orthogonal() * float(h[0]) + face * float(h[1]), face)
				gen._add(CityDecorCatalog.path("wieza_cisnien"), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.5), _ground(at - face * 19.0 + face.orthogonal() * 4.0, -0.2)))
				for k in 7:   # zaorane pole od strony miasta
					var row := PackedVector2Array()
					for x in 46:
						row.append(at + face * (12.0 + k * 3.6) + face.orthogonal() * (x - 23.0))
					_ribbon(row, [[-1.5, 0.0], [-1.15, 1.0], [0.0, 0.8], [1.15, 1.0], [1.5, 0.0]], _ground_mat, func(q: Vector2, bare: float, i: int) -> Color:
						return _ground_color(q).lerp(C_DIRT.darkened(0.12), bare * smoothstep(0.0, 3.0, minf(i, 45 - i))))
	_flush_ribbons()


func _ground(p: Vector2, lift: float = 0.0) -> Vector3:
	return Vector3(p.x, _surface(p) + lift, p.y)


## Wiatrak albo turbina: nieruchoma bryła i osobny wirnik.
func _mill(model: String, at: Vector2, yaw: float, size: float, speed: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), _ground(at, -0.25))
	gen._add(CityDecorCatalog.path(model), t)
	var rotor := _Rotor.new()
	rotor.name = "Smigla"
	gen.add_child(rotor)
	rotor.setup(model + "_smigla", t * Transform3D(Basis.IDENTITY, HUBS[model]), speed, at.x * 0.37)


## Śmigła kręcące się powoli wokół własnego +Z (dekoracja, liczona lokalnie).
class _Rotor:
	extends Node3D
	var _speed: float
	var _angle: float
	var _base: Transform3D

	func setup(model: String, at: Transform3D, speed: float, phase: float) -> void:
		_speed = speed
		_angle = phase
		_base = at
		var node: Node3D = (load(CityDecorCatalog.path(model)) as PackedScene).instantiate()
		add_child(node)
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = CityDecorCatalog.MATERIAL
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_process(0.0)

	func _process(delta: float) -> void:
		_angle = fposmod(_angle - _speed * delta, TAU)
		transform = _base * Transform3D(Basis(Vector3.BACK, _angle), Vector3.ZERO)


## Budynek na podmurówce wyrównującej zbocze, frontem w stronę `face`.
func _cottage(name: String, at: Vector2, face: Vector2) -> void:
	var path: String = WorldGenerator.building_path(name)
	var size: Vector3 = gen._model_aabb(path).size
	var rot: float = atan2(-face.x, -face.y)
	var lo: float = INF
	var hi: float = -INF
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var h: float = _surface(at + (face.orthogonal() * c.x * size.x + face * c.y * size.z) * 0.5)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	var y: float = lerpf(lo, hi, 0.75) + 0.1
	gen._merge_box(Transform3D(Basis(Vector3.UP, rot), Vector3(at.x, (lo - 0.4 + y) * 0.5, at.y)), Vector3(size.x + 0.3, y - lo + 0.4, size.z + 0.3), Color(0.47, 0.44, 0.4))
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(at)) + gen.seed_value
	gen._put_building(path, Vector3(at.x, y, at.y), rot, WorldGenerator.building_look(name, r), false)


# --- Granica: zapora, którą widać ------------------------------------------------------------------------

const RIM_IN: float = 0.3          ## linia płotów tyle przed krawędzią miasta (jak płot ogródków działkowych)
const RIM_STEP: float = 0.25


## Na końcu budowy (domy, drzewa i zieleń już stoją): obchód granicy. Każdy wolny kawałek dostaje zaporę pasującą do miejsca,
## a do domów, altan i pni dochodzi na styk. Osobne losowanie - miasto z tego samego ziarna się nie zmienia.
func build_rim() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = gen.seed_value * 37 + 11
	for d: int in [WorldGenerator.N, WorldGenerator.E, WorldGenerator.S, WorldGenerator.W]:
		var out: Vector3 = _dir3(d)
		var side: Vector3 = out.cross(Vector3.UP)
		var half: float = (rect.size.x if side.x != 0.0 else rect.size.y) * 0.5
		var c: Vector2 = rect.get_center()
		var line: Vector3 = Vector3(c.x, 0, c.y) + out * ((rect.size.y if side.x != 0.0 else rect.size.x) * 0.5 - RIM_IN)
		var kind: String = ""
		var from: float = -half
		var t: float = -half + RIM_IN
		while t <= half - RIM_IN + 0.01:
			var now: String = _rim_kind(line + side * t, d)
			if now != kind:
				_rim_run(line, side, out, from, t, kind, r)
				kind = now
				from = t
			t += RIM_STEP
		_rim_run(line, side, out, from, half - RIM_IN, kind, r)


## Co stawiamy w punkcie granicy; "" = nic (stoi tu dom, woda portu, wylot ulicy).
func _rim_kind(p: Vector3, d: int) -> String:
	var m: Vector2i = _module_at(p)
	var typ: int = types.get(m, PORT)
	if stubs.has(m) or typ == PORT:
		return ""
	if gen.ground_y(p) < -0.35:
		return "glazy"
	if gen.grass.taller(Vector2(p.x, p.z), 0.6) or gen.grass.taller(Vector2(p.x, p.z) - Vector2(_step_of(_dir3(d))) * 0.2, 0.6):
		return ""
	if typ == HIGHWAY:
		return "siatka"
	match _hills_plan.get(m, H_MEADOW):
		H_HOUSE:
			return "plotek"
		H_ALLOT:   # ogródki mają własny płot, zostają szpary między nimi
			return "plotek" if absf((p - gen._center(m)).dot(_dir3(d).cross(Vector3.UP))) > 4.2 else "dzialki"
	return "zerdzie"


func _rim_run(line: Vector3, side: Vector3, out: Vector3, t0: float, t1: float, kind: String, r: RandomNumberGenerator) -> void:
	if kind == "":
		return
	var a: Vector3 = line + side * t0
	var b: Vector3 = line + side * t1
	rim.append([a, b, kind])
	var length: float = t1 - t0
	if length < 0.3:
		return
	var yaw: float = atan2(side.x, side.z)
	if kind == "dzialki":   # płot już stoi (_hills_module), brakuje mu tylko kolizji
		gen._box_collider((a + b) * 0.5 + Vector3(0, 0.55, 0), Vector3(0.12, 1.1, length), yaw)
		return
	match kind:
		"glazy":     # rzeka: próg z głazów w poprzek nurtu
			var x: float = 0.4
			while x < length + 0.6:
				var s: float = r.randf_range(1.25, 1.9)
				var p: Vector3 = a + side * x - out * r.randf_range(0.2, 0.9)
				gen._add(CityDecorCatalog.path(CityDecor.ROCKS[r.randi_range(0, 3)]), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), p + Vector3(0, -0.15, 0)))
				gen._box_collider(p + Vector3(0, 0.7, 0), Vector3(1.2, 1.6, 1.2) * s * 0.75, 0.0)
				x += s * 0.8
			return
		"siatka":
			gen._fence(a, b, false)
			_rim_parking(a, side, out, length)
		"plotek":
			_rim_pickets(a, side, length, r)
			gen._box_collider((a + b) * 0.5 + Vector3(0, 0.55, 0), Vector3(0.12, 1.1, length), yaw)
		"zerdzie":
			var n: int = maxi(1, roundi(length / 2.25))
			var fit := Basis(Vector3.UP.cross(side), Vector3.UP, side * (length / n / 2.25))
			for k in n:
				gen._add(CityDecorCatalog.path("plot_zerdzie"), Transform3D(fit, a + side * (length * k / n)))
			gen._add(CityDecorCatalog.path("plot_zerdzie_slup"), Transform3D(Basis(Vector3.UP, yaw), b))
			gen._box_collider((a + b) * 0.5 + Vector3(0, 0.55, 0), Vector3(0.14, 1.1, length), yaw)
	_rim_green(a, side, out, length, kind, r)


## Płotek sztachetami do miasta. Wąskie przejście między domami zamyka sama furtka, dłuższy odcinek ma ją co kilka metrów.
func _rim_pickets(a: Vector3, side: Vector3, length: float, r: RandomNumberGenerator) -> void:
	const GATE: float = 1.1
	var x: float = 0.0
	while x < length - 0.05:
		var left: float = length - x
		var gate: float = GATE if left > 0.8 else 0.0
		if left < 1.6 and gate > 0.0:
			gate = left
		var before: float = 0.0 if left < 1.6 else minf(r.randf_range(0.6, 5.0), left - gate)
		var after: float = 0.0 if left < 1.6 else minf(r.randf_range(2.0, 5.0), left - gate - before)
		if left - before - gate - after < 2.0:
			after = left - before - gate
		_fence_line(a + side * (x + before), a + side * x)
		x += before
		if gate > 0.0:
			gen._add(CityDecorCatalog.path("furtka"), Transform3D(Basis(Vector3.UP.cross(-side), Vector3.UP, -side * (gate / GATE)), a + side * (x + gate)))
			x += gate
		elif before <= 0.0:   # szpara węższa niż furtka
			_fence_line(a + side * length, a + side * x)
			return
		_fence_line(a + side * (x + after), a + side * x)
		x += after


## Betonowe bariery na końcu miejsc parkingowych pod estakadą.
func _rim_parking(a: Vector3, side: Vector3, out: Vector3, length: float) -> void:
	var x: float = 1.1
	while x < length - 1.0:
		var p: Vector3 = a + side * x - out * 0.62
		var by_road: bool = stubs.has(_module_at(p + side * 2.6)) or stubs.has(_module_at(p - side * 2.6))   # tam idzie chodnik wylotu
		if _parkings.has(_module_at(p)) and not by_road:
			gen.decor.put("bariera_betonowa", p, atan2(out.x, out.z))
		x += 2.25


## Krzewy i głazy przy zaporze, po obu jej stronach, żeby nie wyglądała jak od linijki.
func _rim_green(a: Vector3, side: Vector3, out: Vector3, length: float, kind: String, r: RandomNumberGenerator) -> void:
	var wild: bool = kind != "plotek"
	var x: float = r.randf_range(0.8, 3.0)
	while x < length - 0.6:
		var outer: bool = r.randf() < (0.7 if wild else 0.35)
		var p: Vector3 = a + side * x + out * (r.randf_range(0.9, 2.6) if outer else -r.randf_range(0.6, 1.1))
		var q := Vector2(p.x, p.z)
		p.y = _surface(q) - 0.05 if outer else 0.0
		if _occ_at(q) & (OCC_TRACK | OCC_YARD) == 0 and (outer or (gen.grass.grows(q) and gen.decor.is_clear(p, 0.4))):
			var name: String = CityDecor.BUSHES[r.randi_range(0, CityDecor.BUSHES.size() - 1)]
			if wild and r.randf() < 0.22:
				name = CityDecor.ROCKS[r.randi_range(0, 3)]
			elif not wild or r.randf() < 0.25:
				name = "laka" if r.randf() < 0.6 else "trawa_b"
			gen._add(CityDecorCatalog.path(name), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.15)), p))
		x += r.randf_range(1.2, 3.4) if wild else r.randf_range(2.0, 5.0)


# --- Wzgórza: ogródki działkowe ---------------------------------------------------------------

## Altanka / domek narzędziowy, drzwiami w stronę ulicy (`out` = na zewnątrz miasta).
func _garden_house(p: Vector3, out: Vector3, solid: bool) -> void:
	var shed: String = ["altanka_a", "altanka_b", "altanka_c"][_rng.randi_range(0, 2)]
	gen._put_building(WorldGenerator.building_path(shed), p, atan2(out.x, out.z), WorldGenerator.building_look(shed, _rng), solid)


func _hills_module(m: Vector2i, outs: Array[int]) -> void:
	var c: Vector3 = gen._center(m)
	var plan: int = _hills_plan.get(m, H_MEADOW)
	if plan == H_HOUSE:
		var face: int = gen._face[m]
		var yard: float = 1.2 if TrafficManager.opposite(face) == outs[0] and _yard_ok(m, outs[0]) else 0.0
		gen._place_lot(c, face, 1, WorldGenerator.SUBURBAN, gen._street_key(m, face), 1, yard)
		_backyard(m, outs[0])
		return
	if outs.size() != 1 or plan == H_MEADOW:
		# Łąka na skraju lasu.
		for k in _rng.randi_range(1, 3):
			var p: Vector3 = c + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
			gen._add(CityDecorCatalog.path(CityDecor.TREES[_rng.randi_range(0, CityDecor.TREES.size() - 1)]),
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.15)), p))
			gen._box_collider(p + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6), 0.0)
		for k in _rng.randi_range(2, 4):
			var p2: Vector3 = c + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4))
			gen._add(CityDecorCatalog.path(CityDecor.BUSHES[_rng.randi_range(0, CityDecor.BUSHES.size() - 1)]),
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.3)), p2))
		return
	var out: Vector3 = _dir3(outs[0])
	var side: Vector3 = out.cross(Vector3.UP)
	var yaw: float = atan2(side.x, side.z)
	var basis := Basis(Vector3.UP, yaw)
	var at := func(x: float, z: float) -> Vector3:
		return c + side * x + out * z
	var half: float = 4.2
	# Płot dookoła (słupki + dwie żerdzie), furtka od ulicy, płot dzielący dwie działki.
	_fence_line(at.call(-half, -half), at.call(-0.8, -half))
	_fence_line(at.call(0.8, -half), at.call(half, -half))
	_fence_line(at.call(-half, half), at.call(half, half))
	_fence_line(at.call(-half, -half), at.call(-half, half))
	_fence_line(at.call(half, -half), at.call(half, half))
	_fence_line(at.call(0, -1.5), at.call(0, half))
	for x_sign: float in [-1.0, 1.0]:
		var sx: float = x_sign * 2.1
		# Altanka w głębi działki.
		var shed: Vector3 = at.call(sx + x_sign * 0.4, 2.6)
		_garden_house(shed, out, true)
		# Grządki.
		for k in 2:
			var bed: Vector3 = at.call(sx, -2.6 + k * 1.5)
			gen.decor.put("grzadka_a", bed, yaw)
		if _rng.randf() < 0.6:
			var tp: Vector3 = at.call(sx - x_sign * 1.2, 0.6)
			gen._add(CityDecorCatalog.path(CityDecor.TREES[_rng.randi_range(0, CityDecor.TREES.size() - 1)]),
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 0.75)), tp))
	for x: float in [-2.5, 2.5]:  # płot od ulicy (między nimi furtka)
		gen._box_collider(at.call(x, -half) + Vector3(0, 0.5, 0), Vector3(0.2, 1.0, 3.4), yaw)


## Ogród za domem na skraju miasta (już za granicą mapy, na terenie): płot, drzewa,
## czasem szopa, grządka albo suszarka na pranie. Bez kolizji - i tak nie da się tam dojść.
func _backyard(m: Vector2i, o: int) -> void:
	var out: Vector3 = _dir3(o)
	var side: Vector3 = out.cross(Vector3.UP)
	var edge: Vector3 = gen._center(m) + out * (WorldGenerator.M * 0.5)
	var depth: float = _rng.randf_range(6.5, 10.0)
	var half: float = WorldGenerator.M * 0.5 - 0.05
	var mid: Vector3 = edge + out * (depth * 0.5)
	if not _yard_ok(m, o):
		return
	var at := func(x: float, z: float) -> Vector3:
		var p: Vector3 = edge + side * x + out * z
		return Vector3(p.x, _surface(Vector2(p.x, p.z)), p.z)
	_occ_mark(Vector2(mid.x, mid.z), depth * 0.5 + 1.0, OCC_YARD)
	_fence_line(at.call(half, 0.2), at.call(half, depth))
	var prev: Vector2i = m - Vector2i(roundi(side.x), roundi(side.z))
	if _hills_plan.get(prev, H_MEADOW) != H_HOUSE or not _yard_ok(prev, o):  # wspólny płot rysuje sąsiad
		_fence_line(at.call(-half, 0.2), at.call(-half, depth))
	_fence_line(at.call(-half, depth), at.call(half, depth))
	var yaw: float = atan2(side.x, side.z)
	var basis := Basis(Vector3.UP, yaw)
	for k in _rng.randi_range(1, 2):
		var tp: Vector3 = at.call(_rng.randf_range(-3.2, 3.2), _rng.randf_range(depth * 0.45, depth - 1.2))
		gen._add(CityDecorCatalog.path(CityDecor.TREES[_rng.randi_range(0, CityDecor.TREES.size() - 1)]),
				Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 0.95)), tp - Vector3(0, 0.1, 0)))
	var extra: float = _rng.randf()
	var sx: float = _rng.randf_range(-2.5, 2.5)
	if extra < 0.4:
		var shed: Vector3 = at.call(sx, depth - 1.4)
		_garden_house(shed, out, false)
	elif extra < 0.7:
		var bed: Vector3 = at.call(sx, depth * 0.55)
		gen._add(CityDecorCatalog.path("grzadka_a"), Transform3D(basis, bed))
	else:
		gen._add(CityDecorCatalog.path("suszarka"), Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), at.call(sx, depth * 0.5)))


## Czy za domem zmieści się ogród (nie pod estakadą, nie przy drodze leśnej, nie w wodzie).
func _yard_ok(m: Vector2i, o: int) -> bool:
	if _outward_dirs(m) != [o]:
		return false
	var out: Vector3 = _dir3(o)
	var side: Vector3 = out.cross(Vector3.UP)
	var edge: Vector3 = gen._center(m) + out * (WorldGenerator.M * 0.5)
	var mid: Vector3 = edge + out * 5.0
	if _deck_dist(Vector2(mid.x, mid.z)) < 13.5:
		return false
	for nb: Vector2i in [m + Vector2i(roundi(side.x), roundi(side.z)), m - Vector2i(roundi(side.x), roundi(side.z))]:
		if stubs.has(nb):
			return false  # obok wylotu drogi leśnej - tam stoją domki przy drodze
	for c: Vector3 in [mid, edge + side * 4.4 + out * 10.0, edge - side * 4.4 + out * 10.0]:
		if _height(Vector2(c.x, c.z), true) < WATER_Y + 0.4:
			return false
	return true


const TRACK_HOUSES: Array[String] = ["domek_maly", "domek_deska", "domek_ganek", "domek_cegla", "goralski", "goralski_duzy",
		"weranda", "stodola", "domek_dlugi"]


## Kilka domków przy drodze leśnej za zaporą (na podmurówce, z dojściem od drogi).
## Tylko na łagodnym zboczu tuż przy drodze - nigdy na środku łąki.
func _track_houses(edge: Vector3, out: Vector3, side: Vector3) -> void:
	var count: int = _rng.randi_range(1, 3)
	var d: float = _rng.randf_range(8.0, 12.0)
	var side_sign: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var placed: int = 0
	var flipped: bool = false
	for attempt in 10:
		if placed >= count or d > 44.0:
			break
		var name: String = TRACK_HOUSES[_rng.randi_range(0, TRACK_HOUSES.size() - 1)]
		var path: String = WorldGenerator.building_path(name)
		var box: AABB = gen._model_aabb(path)
		var size: Vector3 = box.size
		var facing: Vector3 = -side * side_sign  # front domu do drogi
		var place: Vector3 = edge + out * d + side * side_sign * (1.8 + 2.6 + size.z * 0.5)
		var spot := Vector2(place.x, place.z)
		var r: float = maxf(size.x, size.z) * 0.5 + 1.5
		var hs: Array[float] = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
			var q: Vector3 = place + side * c.x * (size.z * 0.5 + 1.0) + out * c.y * (size.x * 0.5 + 1.0)
			hs.append(_surface(Vector2(q.x, q.z)))
		var lo: float = hs.min()
		var hi: float = hs.max()
		if hi - lo < 2.8 and lo > WATER_Y + 1.0 and _occ_free(spot, r, OCC_DECK | OCC_YARD):
			_occ_mark(spot, r, OCC_YARD)
			var rot: float = atan2(-facing.x, -facing.z)
			var basis := Basis(Vector3.UP, rot)
			var y: float = lerpf(lo, hi, 0.75)  # od góry zbocza dom lekko wkopany, od dołu podmurówka
			# Podmurówka wyrównuje zbocze.
			gen._merge_box(Transform3D(basis, Vector3(place.x, (lo - 0.4 + y) * 0.5, place.z)), Vector3(size.x + 0.3, y - lo + 0.4, size.z + 0.3), Color(0.47, 0.44, 0.4))
			var cen: Vector3 = box.get_center()
			var pos: Vector3 = gen._put_building(path, Vector3(place.x, y, place.z), rot, WorldGenerator.building_look(name, _rng), false)
			# Szutrowe dojście od drogi do drzwi.
			var openings: Array = gen._openings(path)
			var door_x: float = openings[0][0] if not openings.is_empty() else cen.x
			var door_z: float = openings[0][3] if not openings.is_empty() else box.position.z
			var door: Vector3 = pos + basis * Vector3(door_x, 0, door_z)
			var road: Vector3 = place + facing * (size.z * 0.5 + 2.4) + out * (door - place).dot(out)
			road.y = _surface(Vector2(road.x, road.z))
			door.y = y
			var seg: Vector3 = door - road
			if seg.length() > 0.5:
				gen._merge_box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (door + road) * 0.5 + Vector3(0, 0.03, 0)),
						Vector3(1.3, 0.08, seg.length() + 0.4), Color(0.58, 0.52, 0.44), false)
			if _rng.randf() < 0.6:
				var tp: Vector3 = place + out * (size.x * 0.5 + 1.8) * (1 if _rng.randf() < 0.5 else -1) + side * side_sign * _rng.randf_range(-1.0, 2.0)
				tp.y = _surface(Vector2(tp.x, tp.z)) - 0.15
				gen._add(CityDecorCatalog.path(CityDecor.TREES[_rng.randi_range(0, CityDecor.TREES.size() - 1)]),
						Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.75, 1.1)), tp))
		else:
			# Nie pasuje (stromo / zajęte) - druga strona drogi, potem kawałek dalej.
			side_sign = -side_sign
			if not flipped:
				flipped = true
			else:
				flipped = false
				d += 5.0
			continue
		placed += 1
		flipped = false
		d += maxf(size.x, 7.0) + _rng.randf_range(3.0, 7.0)
		if _rng.randf() < 0.6:
			side_sign = -side_sign


func _fence_line(a: Vector3, b: Vector3) -> void:
	var fence_len: float = a.distance_to(b)
	if fence_len < 0.2:
		return
	# Przęsła 1,5 m idą po zboczu: długość wzdłuż terenu, sztachety zostają w pionie.
	var n: int = maxi(1, roundi(fence_len / 1.5))
	var step: Vector3 = (b - a) / n
	var right: Vector3 = Vector3.UP.cross(step).normalized()
	for k in n:
		gen._add(CityDecorCatalog.path("plotek"), Transform3D(Basis(right, Vector3.UP, step / 1.5), a + step * k))


# --- Teren, woda, las -------------------------------------------------------------------------

## Odległość punktu na zewnątrz miasta (0 w środku).
func _out_dist(p: Vector2) -> float:
	var dx: float = maxf(rect.position.x - p.x, p.x - rect.end.x)
	var dz: float = maxf(rect.position.y - p.y, p.y - rect.end.y)
	if dx <= 0.0 and dz <= 0.0:
		return 0.0
	return Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()


## Wagi typów krawędzi [port, obwodnica, wzgórza] w punkcie za miastem. Przy samej krawędzi
## ostre (jak moduł naprzeciw), dalej uśrednione wzdłuż krawędzi - płynne przejścia.
func _weights(p: Vector2) -> Vector3:
	var q := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
	var d: float = p.distance_to(q)
	var sea: float = _sea(p, d)
	if d >= 760.0:
		return _with_sea(Vector3(0, 0, 1), sea)  # daleko ląd to wzgórza - bez liczenia
	var tangent := Vector2(0, 1) if (q.x <= rect.position.x + 0.01 or q.x >= rect.end.x - 0.01) else Vector2(1, 0)
	var spread: float = clampf(d / 45.0, 0.02, 1.0) * WorldGenerator.M * 2.5
	var w := Vector3.ZERO
	for k in range(-2, 3):
		var s: Vector2 = q + tangent * (k * spread)
		s = Vector2(clampf(s.x, rect.position.x + 0.5, rect.end.x - 0.5), clampf(s.y, rect.position.y + 0.5, rect.end.y - 0.5))
		var m := Vector2i(roundi((s.x - WorldGenerator.ORIGIN.x) / WorldGenerator.M), roundi((s.y - WorldGenerator.ORIGIN.y) / WorldGenerator.M))
		m = Vector2i(clampi(m.x, gen._amin, gen._amax), clampi(m.y, gen._bmin, gen._bmax))
		if not types.has(m):  # środek boku - najbliższy moduł brzegowy
			var to_side: Array = [absf(m.x - gen._amin), absf(m.x - gen._amax), absf(m.y - gen._bmin), absf(m.y - gen._bmax)]
			var best: int = to_side.find(to_side.min())
			m = [Vector2i(gen._amin, m.y), Vector2i(gen._amax, m.y), Vector2i(m.x, gen._bmin), Vector2i(m.x, gen._bmax)][best]
		match types.get(m, HILLS):
			PORT:
				w.x += 1.0
			HIGHWAY:
				w.y += 1.0
			_:
				w.z += 1.0
	w /= 5.0
	# Daleko od miasta ląd przechodzi we wzgórza (dolina), ale przed portem zostaje otwarte morze.
	return _with_sea(w.lerp(Vector3(0, 0, 1), smoothstep(380.0, 760.0, d)), sea)


func _with_sea(w: Vector3, sea: float) -> Vector3:
	if sea <= w.x:
		return w
	var rest: float = w.y + w.z
	if rest > 0.0001:
		w.y *= (1.0 - sea) / rest
		w.z *= (1.0 - sea) / rest
	w.x = sea
	return w


## `natural` = bez góry z tunelem (o ogrodach za domami decyduje to, jak teren leży sam z siebie).
func _height(p: Vector2, natural: bool = false) -> float:
	var d: float = _out_dist(p)
	if d <= 0.0:
		return RIM_Y if gen.river == null else gen.river.outside(p, RIM_Y)
	var w: Vector3 = _weights(p)
	var n1: float = _noise.get_noise_2dv(p)
	var n2: float = _noise.get_noise_2d(p.x * 2.7 + 311.0, p.y * 2.7 - 97.0)
	var hills: float = smoothstep(3.0, 140.0, d) * (26.0 + 20.0 * n1) + smoothstep(140.0, 620.0, d) * (34.0 + 26.0 * _ridge.get_noise_2dv(p)) \
			+ n2 * 2.0 * smoothstep(3.0, 40.0, d)
	var port: float = SEABED - smoothstep(20.0, 400.0, d) * 6.0  # otwarte morze, coraz głębiej
	var hwy: float = smoothstep(70.0, 460.0, d) * (26.0 + 16.0 * n1)
	# Dwa pasma gór zamykają widok, dalsze wyższe i bledsze we mgle (kraniec terenu ginie za nim).
	var ridge: float = 0.0
	if d > 560.0:
		ridge = smoothstep(560.0, 830.0, d) * (1.0 - smoothstep(830.0, 1060.0, d)) * maxf(0.0, 62.0 + 95.0 * _ridge.get_noise_2d(p.x * 1.2 + 700.0, p.y * 1.2)) \
				+ smoothstep(960.0, 1360.0, d) * (165.0 + 150.0 * _ridge.get_noise_2d(p.x - 900.0, p.y + 400.0))
	var h: float = w.x * port + w.y * hwy + w.z * hills + ridge * (1.0 - w.x)
	if w.x > 0.03:   # przy morzu stok łagodnieje w plażę
		var over: float = h - WATER_Y
		h = WATER_Y + over * lerpf(0.30, 1.0, smoothstep(0.0, 1.0, absf(over) / 3.4))
	if _carve and h > DECK_H - 1.5 and (_occ_at(p) & OCC_DECK):
		return DECK_H - 1.5  # wykop pod estakadą aż do portalu tunelu
	if not natural:
		h = _mountain(p, h, w.x)
		for l: Dictionary in landmarks:   # wyrównane miejsce pod nogami
			var near: float = p.distance_to(l["at"])
			if near < float(l["r"]) + 24.0:
				var floor_y: float = float(l["y"]) - (p - Vector2(l["at"])).dot(l["face"]) * float(l["tilt"])
				h = lerpf(floor_y, h, smoothstep(float(l["r"]) * 0.7, float(l["r"]) + 24.0, near))
	return h if gen.river == null else gen.river.outside(p, h)


func _terrain_color(h: float, slope: float, forest: float, port_w: float) -> Color:
	if h < WATER_Y - 0.4:
		return Color(0.4, 0.4, 0.33).lerp(Color(0.24, 0.27, 0.25), clampf((WATER_Y - h) / 4.0, 0.0, 1.0))
	if h < WATER_Y + 1.15 and port_w > 0.05:  # plaża tylko nad wodą
		return Color(0.78, 0.72, 0.54)
	var col: Color = Color(0.36, 0.52, 0.29).lerp(Color(0.2, 0.34, 0.2), forest * 0.9)   # łąka -> ściółka w cieniu drzew
	if slope > 0.55:   # strome zbocza (góra z tunelem) - goła skała
		col = col.lerp(Color(0.5, 0.48, 0.44), clampf((slope - 0.55) * 3.0, 0.0, 0.75))
	return col


## Gęstość lasu 0..1. Zwarte skupiska z wyraźnym skrajem i polany między nimi - a nie równo rozsiane drzewa.
func _forest_density(p: Vector2, h: float, w: Vector3) -> float:
	if h < WATER_Y + 0.4 or (h < WATER_Y + 1.2 and w.x > 0.05):   # woda, plaża
		return 0.0
	var d: float = _out_dist(p)
	var more: float = 0.12 * w.z - 0.06 * w.y
	# Ściana lasu zaraz za ogrodami przedmieścia, a za estakadą pas drzew zasłaniający płaską równinę.
	more += w.z * 0.26 * smoothstep(13.0, 20.0, d) * (1.0 - smoothstep(40.0, 80.0, d))
	more += w.y * 0.62 * smoothstep(24.0, 32.0, d) * (1.0 - smoothstep(60.0, 92.0, d))
	more -= 0.7 * (1.0 - smoothstep(9.0, 15.0 + 9.0 * w.y, d))
	more -= 0.5 * smoothstep(105.0, 170.0, h)                       # szczyty gór ponad granicą lasu
	for m: Vector2i in tunnels:                                     # góra z tunelem cała w lesie
		var out := Vector2(_step_of(_dir3(tunnels[m])))
		more += 0.3 * (1.0 - smoothstep(70.0, 150.0, p.distance_to(gen._center2(m) + out * 75.0)))
	return smoothstep(-0.05, 0.10, _stands.get_noise_2dv(p) + more)


func _forest_at(p: Vector2) -> float:
	var c: Array = _cell(p)
	var k: int = c[0]
	return lerpf(lerpf(_gf[k], _gf[k + 1], c[1]), lerpf(_gf[k + _gx.size()], _gf[k + _gx.size() + 1], c[1]), c[2])


## Iglaste wyżej i całymi połaciami, w dolinach liściaste.
func _conifer(p: Vector2, h: float) -> float:
	return clampf(0.16 + 0.7 * smoothstep(10.0, 50.0, h) + 1.1 * _noise.get_noise_2d(p.x * 0.9 + 60.0, p.y * 0.9), 0.04, 0.96)


func _axis(lo: float, hi: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var d: float = 1500.0
	var outer := PackedFloat32Array()
	var x: float = 0.0
	while x < d:
		outer.append(x)
		x += clampf(5.0 + x * 0.075, 5.0, 70.0)
	for k in range(outer.size() - 1, 0, -1):
		out.append(lo - outer[k])
	var steps: int = maxi(1, int((hi - lo) / 9.0))
	for k in steps + 1:
		out.append(lo + (hi - lo) * k / steps)
	for k in range(1, outer.size()):
		out.append(hi + outer[k])
	return out


## Wysokości i kolory siatki terenu - liczone raz, przed budową. Wszystko, co stoi za miastem, bierze wysokość stąd
## (_surface), a nie z wzoru: siatka jest rzadsza, więc rzeczy tonęły w niej albo wisiały.
func _plan_ground() -> void:
	_gx = _axis(rect.position.x, rect.end.x)
	_gz = _axis(rect.position.y, rect.end.y)
	var nx: int = _gx.size()
	var nz: int = _gz.size()
	_gh.resize(nx * nz)
	_gc.resize(nx * nz)
	_gf.resize(nx * nz)
	for j in nz:
		for i in nx:
			_gh[j * nx + i] = _height(Vector2(_gx[i], _gz[j]))
	for j in nz:
		for i in nx:
			var h: float = _gh[j * nx + i]
			var n: Vector3 = _grid_normal(i, j)
			var p := Vector2(_gx[i], _gz[j])
			var w: Vector3 = _weights(p)
			var slope: float = 1.0 - n.y + absf(n.x / n.y) * 0.5
			_gf[j * nx + i] = _forest_density(p, h, w) * (1.0 - smoothstep(0.75, 1.15, slope)) * (0.1 if _occ_at(p) & OCC_YARD else 1.0)
			_gc[j * nx + i] = _terrain_color(h, slope, _gf[j * nx + i], w.x)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/edge_ground.gdshader")
	_ground_mat.set_shader_parameter("noise_map", CityGrass.NOISE)


## Oczko siatki, w którym siedzi wlot tunelu (tam wnętrze ma własną podłogę i ściany).
func _under_portal(mid: Vector2) -> bool:
	for m: Vector2i in tunnels:
		var out := Vector2(_step_of(_dir3(tunnels[m])))
		var rel: Vector2 = mid - gen._center2(m) - out * WorldGenerator.M * 0.5
		if rel.dot(out) > 0.0 and rel.dot(out) < 5.0 and absf(rel.dot(out.orthogonal())) < 1.0:
			return true
	return false


func _grid_normal(i: int, j: int) -> Vector3:
	var nx: int = _gx.size()
	var i0: int = maxi(i - 1, 0)
	var i1: int = mini(i + 1, nx - 1)
	var j0: int = maxi(j - 1, 0)
	var j1: int = mini(j + 1, _gz.size() - 1)
	return Vector3(-(_gh[j * nx + i1] - _gh[j * nx + i0]) / maxf(_gx[i1] - _gx[i0], 0.01), 1.0,
			-(_gh[j1 * nx + i] - _gh[j0 * nx + i]) / maxf(_gz[j1] - _gz[j0], 0.01)).normalized()


## Oczko siatki z punktem: [indeks lewego górnego wierzchołka, ułamek w X, ułamek w Z].
func _cell(p: Vector2) -> Array:
	var i: int = clampi(_gx.bsearch(p.x, false) - 1, 0, _gx.size() - 2)
	var j: int = clampi(_gz.bsearch(p.y, false) - 1, 0, _gz.size() - 2)
	return [j * _gx.size() + i, clampf((p.x - _gx[i]) / (_gx[i + 1] - _gx[i]), 0.0, 1.0), clampf((p.y - _gz[j]) / (_gz[j + 1] - _gz[j]), 0.0, 1.0)]


## Wysokość narysowanego terenu (ten sam podział oczka na trójkąty co w siatce); w mieście 0.
func _surface(p: Vector2) -> float:
	if rect.has_point(p):
		return 0.0
	var c: Array = _cell(p)
	var a: float = _gh[c[0]]
	var e: float = _gh[int(c[0]) + _gx.size() + 1]
	if c[1] >= c[2]:
		var b: float = _gh[int(c[0]) + 1]
		return a + float(c[1]) * (b - a) + float(c[2]) * (e - b)
	var d: float = _gh[int(c[0]) + _gx.size()]
	return a + float(c[2]) * (d - a) + float(c[1]) * (e - d)


func _surface_normal(p: Vector2) -> Vector3:
	return Vector3(_surface(p - Vector2(0.6, 0)) - _surface(p + Vector2(0.6, 0)), 1.2, _surface(p - Vector2(0, 0.6)) - _surface(p + Vector2(0, 0.6))).normalized()


func _ground_color(p: Vector2) -> Color:
	var c: Array = _cell(p)
	var k: int = c[0]
	return _gc[k].lerp(_gc[k + 1], c[1]).lerp(_gc[k + _gx.size()].lerp(_gc[k + _gx.size() + 1], c[1]), c[2])


## Jedna siatka terenu dookoła miasta (bez środka), wierzchołki z kolorami, bez kolizji.
func _build_terrain() -> void:
	var xs: PackedFloat32Array = _gx
	var zs: PackedFloat32Array = _gz
	var nx: int = xs.size()
	var nz: int = zs.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	for j in nz:
		for i in nx:
			verts[j * nx + i] = Vector3(xs[i], _gh[j * nx + i], zs[j])
			norms[j * nx + i] = _grid_normal(i, j)
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			var inside: bool = xs[i] >= rect.position.x - 0.01 and xs[i + 1] <= rect.end.x + 0.01 \
					and zs[j] >= rect.position.y - 0.01 and zs[j + 1] <= rect.end.y + 0.01
			if inside or _under_portal(Vector2(xs[i] + xs[i + 1], zs[j] + zs[j + 1]) * 0.5):
				continue
			var a: int = j * nx + i
			var b: int = a + 1
			var c: int = a + nx
			var e: int = c + 1
			idx.append_array([a, b, e, a, e, c])  # zgodnie z ruchem wskazówek (widok z góry)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = _gc
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _ground_mat)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gen.add_child(mi)


func _build_water() -> void:
	var has_port: bool = false
	for m in ring:
		if types[m] == PORT:
			has_port = true
	if not has_port:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000, 6000)  # morze aż po horyzont
	plane.material = water_material("res://shaders/water.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(rect.get_center().x, WATER_Y, rect.get_center().y)
	gen.add_child(mi)


## Materiał wody z dwiema mapami fal (morze, rzeka).
static func water_material(shader: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	for k in 2:
		var noise := FastNoiseLite.new()
		noise.seed = 17 + k
		noise.frequency = 0.02 + k * 0.015
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 6.0
		tex.noise = noise
		mat.set_shader_parameter("waves_a" if k == 0 else "waves_b", tex)
	mat.set_shader_parameter("noise_map", CityGrass.NOISE)
	return mat


const CONIFERS: Array[String] = ["drzewo_swierk", "drzewo_swierk", "drzewo_sosna"]
const LEAFY: Array[String] = ["drzewo_dab", "drzewo_klon", "drzewo_lipa", "drzewo_brzoza", "drzewo_brzoza", "drzewo_topola"]
## Pasy lasu [od, do (metry za miastem), odstęp drzew, powiększenie]: dalej rzadsze i większe, z tej odległości tego nie widać.
const FOREST_BELTS: Array = [[5.0, 52.0, 6.4, 1.0], [52.0, 260.0, 9.0, 1.0], [260.0, 820.0, 14.5, 1.3]]


## Las: w pierwszym pasie prawdziwe drzewa z podszytem, dalej ich zdjęcia przodem do kamery (MultiMesh, bez cieni).
func _build_forest() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = gen.seed_value * 41 + 7
	var cards: Dictionary = {}
	for belt: Array in FOREST_BELTS:
		var step: float = belt[2]
		var area: Rect2 = rect.grow(belt[1])
		var core: Rect2 = rect.grow(float(belt[0]) * 0.7 - step)   # w środku na pewno nic nie rośnie
		for i in int(area.size.x / step):
			for j in int(area.size.y / step):
				var p: Vector2 = area.position + Vector2(i + r.randf_range(0.05, 0.95), j + r.randf_range(0.05, 0.95)) * step
				if core.has_point(p):
					continue
				var d: float = _out_dist(p)
				if d < belt[0] or d >= belt[1] or _occ_at(p) != 0:
					continue
				if belt == FOREST_BELTS[0]:
					_plant_near(p, r)
				else:
					_plant_card(p, belt[3], r, cards)
	for key: Vector2i in cards:
		gen.add_child(tree_photos(cards[key]))


## Paczka zdjęć drzew: [[miejsce i wysokość, dane dla far_tree.gdshader]].
func tree_photos(list: Array) -> MultiMeshInstance3D:
	if _card == null:
		_card = _tree_card()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _card
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k][0])
		mm.set_instance_custom_data(k, list[k][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = FAR_TREE_MATERIAL
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


var _card: ArrayMesh
## Które pole atlasu to który gatunek (tools/preview/tree_impostors.gd, LIST).
const PHOTOS: Dictionary = {"drzewo_swierk": 0, "drzewo_sosna": 2, "drzewo_dab": 3, "drzewo_klon": 4, "drzewo_lipa": 5, "drzewo_brzoza": 6, "drzewo_topola": 7}


static func has_photo(path: String) -> bool:
	return PHOTOS.has(path.get_file().get_basename())


## Zdjęcie drzewa z miasta: ta sama wysokość co model i ta sama zieleń (look jak w building.gdshaderinc).
static func tree_photo(path: String, t: Transform3D, look: Color) -> Array:
	var name: String = path.get_file().get_basename()
	var b: AABB = CityDecorCatalog.box(name)
	var wide: float = maxf(maxf(absf(b.position.x), absf(b.end.x)), maxf(absf(b.position.z), absf(b.end.z))) * 2.0
	var size: float = maxf(b.end.y, wide) / 0.98 * t.basis.y.length()
	return [Transform3D(Basis.from_scale(Vector3.ONE * size), t.origin), Color(PHOTOS[name], look.r + look.g, 0.0, 1.0 + look.g)]


func _plant_card(p: Vector2, big: float, r: RandomNumberGenerator, cards: Dictionary) -> void:
	var full: float = _forest_at(p)
	if r.randf() > maxf(full * 0.94, 0.02):   # na polanach pojedyncze drzewa
		return
	var h: float = _surface(p)
	if h < WATER_Y + 0.4:
		return
	var tile: int = [0, 1, 2][r.randi_range(0, 2)] if r.randf() < _conifer(p, h) else r.randi_range(3, 7)
	if tile == 7 and r.randf() < 0.6:   # topola to drzewo przy drodze, w lesie rzadka
		tile = 3
	var size: float = r.randf_range(8.0, 14.5) * big * lerpf(0.72, 1.0, full)
	var tone: float = clampf(0.5 + 0.9 * _noise.get_noise_2d(p.x * 1.3 - 200.0, p.y * 1.3) + r.randf_range(-0.22, 0.22), 0.0, 1.0)   # odcień połaciami
	var key := Vector2i(floori(p.x / 400.0), floori(p.y / 400.0))   # wszędzie ta sama kartka, więc duże paczki
	if not cards.has(key):
		cards[key] = []
	(cards[key] as Array).append([Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(p.x, h - 0.3, p.y)), Color(tile, tone, r.randi_range(0, 1), 0)])


## Pierwsze 50 m: drzewa, na skraju skupiska krzewy i młode drzewka, na polanach łąka, nad wodą plaża i głazy.
func _plant_near(p: Vector2, r: RandomNumberGenerator) -> void:
	var h: float = _surface(p)
	if h < WATER_Y + 2.0:
		var sea: bool = _weights(p).x > 0.05
		if sea and h > WATER_Y + 0.15:
			if r.randf() < 0.75:
				_beach_thing(p, h)
			return
		if h < WATER_Y + 0.4:
			if h > WATER_Y - 0.6 and r.randf() < 0.14:
				_plant(CityDecor.ROCKS[r.randi_range(0, 3)], p, 0.3, r.randf_range(1.6, 3.2), r)
			return
	var full: float = _forest_at(p)
	if r.randf() < maxf(full * 0.86, 0.03):
		var kind: Array[String] = CONIFERS if r.randf() < _conifer(p, h) else LEAFY
		if gen.river != null and h < 1.5 and absf(gen.river.local(p).x) < 34.0 and r.randf() < 0.5:
			kind = ["drzewo_wierzba"]
		_plant(kind[r.randi_range(0, kind.size() - 1)], p, 0.2, r.randf_range(1.0, 1.5) * lerpf(0.72, 1.0, full), r)
	var edge: bool = full > 0.05 and full < 0.75
	for k in 3:
		var q: Vector2 = p + Vector2(r.randf_range(-3.2, 3.2), r.randf_range(-3.2, 3.2))
		if _out_dist(q) < 4.0 or _occ_at(q) != 0 or r.randf() > (0.85 if edge or full < 0.05 else 0.4):
			continue
		var name: String = ["laka", "trawa_b", "trawa_a"][k]
		if k == 0 and r.randf() < (0.75 if edge else 0.25):
			name = CityDecor.YOUNG[[0, 4][r.randi_range(0, 1)]] if edge and r.randf() < 0.3 else CityDecor.BUSHES[r.randi_range(0, 4)]
		_plant(name, q, 0.06, r.randf_range(0.8, 1.5), r)


func _plant(name: String, p: Vector2, sink: float, size: float, r: RandomNumberGenerator) -> void:
	gen._add(CityDecorCatalog.path(name), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p.x, _surface(p) - sink, p.y)))


## Plaża: na mokrym piasku głazy i kłody, wyżej parasole z leżakami, łódka wyciągnięta na brzeg i trawy na wydmach.
func _beach_thing(p: Vector2, h: float) -> void:
	var roll: float = _rng.randf()
	var at := Vector3(p.x, h - 0.05, p.y)
	var turn: float = _rng.randf() * TAU
	var put := func(name: String, o: Vector3, yaw: float, s: float) -> void:
		var q: Vector3 = at + o
		q.y = _surface(Vector2(q.x, q.z)) - 0.04
		gen._add(CityDecorCatalog.path(name), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), q))
	if h < WATER_Y + 0.7:
		if roll < 0.22:
			for k in _rng.randi_range(1, 3):
				put.call(CityDecor.ROCKS[_rng.randi_range(0, 3)], Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.6, 1.6)), turn + k, _rng.randf_range(0.6, 1.9))
		elif roll < 0.27:
			put.call("lodka_a" if roll < 0.245 else "lodka_b", Vector3.ZERO, turn, 1.1)
		elif roll < 0.33:
			put.call("pien", Vector3.ZERO, turn, 0.9)
	elif roll < 0.20:
		put.call("parasol", Vector3.ZERO, turn, 1.1)
		put.call("lezak", Vector3(cos(turn), 0, sin(turn)) * 0.95, -turn, 1.0)
		put.call("lezak", Vector3(cos(turn), 0, sin(turn)) * -0.95, -turn + 0.2, 1.0)
	else:
		for k in 5:
			put.call(["trawa_b", "trawa_a", "trzcina_a", "trawa_b", "krzak_jalowiec"][k] if k < 4 or roll > 0.7 else "trawa_a", Vector3(_rng.randf_range(-2.8, 2.8), 0, _rng.randf_range(-2.8, 2.8)), turn + k, _rng.randf_range(0.8, 1.5))


const FAR_TREE_MATERIAL: ShaderMaterial = preload("res://assets/models/decor/far_tree_material.tres")


## Kartka 1 x 1 m stojąca na ziemi; do kamery obraca ją shader, stąd pudełko z zapasem na każdą stronę.
func _tree_card() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.1, 1.2))
	return mesh
