class_name SuburbBuilder
extends RefCounted
## Przedmieścia: działki domów jednorodzinnych z ogrodami, chodniki, ogrodzenia.
##
## PLANOWANIE (przed budową miasta):
##  - każdy moduł przedmieścia przy ulicy to działka (czasem dwa moduły wzdłuż ulicy - szersza),
##  - działka sięga w głąb kwartału: zabiera moduł parku za sobą (całą głębokość 18 m), a gdy
##    za tym modułem stoi działka z sąsiedniej ulicy (plecami) - po połowie (13,5 m),
##  - domy ze zlecenia (JobHouse) też dostają ogród z tyłu i są cofnięte od chodnika.
##
## BUDOWA działki (lokalnie: u - wzdłuż ulicy, v - w głąb od krawędzi ulicy):
##  chodnik (pas SIDEWALK_W przy ulicy), płot od frontu z bramą wjazdową i furtką (różne
##  materiały: sztachety, deski, metalowe pręty, mur z cegły, cegła z prętami, żywopłot),
##  płoty boczne i tylny (prostsze - siatka, deski, żywopłot; wspólne dla dwóch sąsiadów,
##  stawiane raz), dom cofnięty losowo od ulicy, podjazd do bramy garażowej albo z boku domu
##  (czasem z autem), ścieżka do drzwi, ogródek przed domem (rabaty, drzewko, kosze na
##  śmieci, skrzynka na listy) i ogród za domem (taras ze stołem, grill, altana/szopa,
##  warzywnik, piaskownica, suszarka na pranie, drzewa, krzewy).
##
## Ogrodzenia rysuje i rozbija GardenFences (przęsła - da się je staranować autem).
## Reszta: zbiorcze siatki generatora (_merge_box) i MultiMesh-e modeli (_add) - tanio.

const M: float = 9.0
const SIDEWALK_W: float = 1.6
const SIDEWALK_TOP: float = 0.03
const FENCE_V: float = SIDEWALK_W + 0.2   ## linia płotu od frontu (od krawędzi ulicy)
const OPEN_FRONT: float = 2.2   ## dom bliżej żywopłotu/muru niż tyle (płotu: o 0,6 m mniej) - przed nim utwardzone przedpole zamiast płotu
const SIDE_START: float = 0.5              ## płot przy bocznej ulicy zaczyna się za frontowym
const FRONT_INSET: float = 0.25            ## płot od ulicy kończy się przed granicą z sąsiadem
## Najkrótszy samodzielny kawałek płotu [m]. Krótsze resztki (np. między wjazdem a granicą
## działki) wyglądają jak śmieci - zamiast nich zostaje przerwa.
const FENCE_MIN_RUN: float = 1.5
## O tyle cofamy dom ze zlecenia: z pełnym ogrodem z tyłu (cały moduł) i z połówką - ogródek
## przed domem (płot z szerokim wejściem, rabaty) między chodnikiem a frontem.
const TARGET_SHIFT: float = 4.5
const TARGET_SHIFT_HALF: float = 3.0
## Domy mają drzwi na wzrost postaci (WorldGenerator.DOOR_MIN_H) - są duże, więc zwykle
## stoją na działce na dwa moduły wzdłuż ulicy.
const PAIR_CHANCE: float = 0.85
const ORCHARD_CHANCE: float = 0.06
const L0: float = 2.0                      ## długość nominalna przęsła

const C_SIDEWALK := Color(0.63, 0.63, 0.61)
const C_SIDEWALK_JOINT := Color(0.54, 0.54, 0.52)
const C_EDGING := Color(0.72, 0.71, 0.68)
const C_WHITE := Color(0.93, 0.93, 0.9)
const C_WOOD := Color(0.55, 0.38, 0.24)
const C_WOOD_LIGHT := Color(0.66, 0.5, 0.33)
const C_WOOD_GRAY := Color(0.47, 0.48, 0.46)
const C_DARK := Color(0.17, 0.18, 0.19)
const C_CONCRETE := Color(0.62, 0.61, 0.58)
const C_CAP := Color(0.74, 0.73, 0.7)
const C_CHAIN_POST := Color(0.2, 0.3, 0.22)
const C_HEDGE := Color(0.2, 0.4, 0.18)
const C_HEDGE_LIGHT := Color(0.26, 0.47, 0.22)
const C_SOIL := Color(0.36, 0.26, 0.18)
const C_SAND := Color(0.86, 0.78, 0.56)
## Nawierzchnie podjazdów i ścieżek: [kolor, kolor fug (lub przezroczysty = bez fug)]
const PAVINGS: Array = [
	[Color(0.6, 0.59, 0.56), Color(0, 0, 0, 0)],          # wylewka betonowa
	[Color(0.57, 0.47, 0.43), Color(0.47, 0.39, 0.36)],   # kostka czerwona
	[Color(0.52, 0.52, 0.54), Color(0.43, 0.43, 0.45)],   # kostka szara
	[Color(0.7, 0.64, 0.52), Color(0.6, 0.55, 0.44)],     # kostka piaskowa
]
const BIN_COLORS: Array = [Color(0.22, 0.24, 0.25), Color(0.2, 0.45, 0.25), Color(0.2, 0.35, 0.65),
		Color(0.85, 0.72, 0.15), Color(0.45, 0.3, 0.2)]

## Style ogrodzeń: przęsło, słupek (końce, bramy), czy murowane (słupy przy bramach).
const STYLES: Dictionary = {
	"picket": {"panel": ["picket"], "post": "post_white"},
	"ranch": {"panel": ["ranch"], "post": "post_wood"},
	"planks": {"panel": ["planks"], "post": "post_wood"},
	"planks_gray": {"panel": ["planks_gray"], "post": "post_dark"},
	"bars": {"panel": ["bars"], "post": "post_dark"},
	"brick_bars": {"panel": ["brick_bars"], "post": "brick_pillar"},
	"brick": {"panel": ["brick_wall"], "post": "brick_pillar"},
	"chain": {"panel": ["chain"], "post": "post_green"},
	"hedge": {"panel": ["hedge_a", "hedge_b"], "post": ""},
}
## Płot od ulicy: [styl, waga] ("" = bez płotu).
const FRONT_STYLES: Array = [["picket", 2.0], ["ranch", 1.2], ["planks", 1.0], ["bars", 2.0],
		["brick_bars", 2.2], ["brick", 1.0], ["hedge", 1.4], ["", 1.2]]
## Boczne i tylne płoty pasujące do frontowego.
const REAR_STYLES: Dictionary = {
	"picket": ["picket", "ranch", "hedge"],
	"ranch": ["ranch", "hedge", "chain"],
	"planks": ["planks", "hedge", "chain"],
	"planks_gray": ["planks_gray", "chain", "hedge"],
	"bars": ["chain", "bars", "hedge"],
	"brick_bars": ["chain", "hedge", "planks_gray"],
	"brick": ["chain", "hedge", "planks"],
	"hedge": ["hedge", "ranch", "chain"],
	"": ["hedge", "chain", "ranch", ""],
}

var gen: WorldGenerator
var fences: GardenFences
var props: GardenProps
var _model_parts_cache: Dictionary = {}
var lots: Array = []               ## {mods, d, w, depth, kind, front, shift, house}
var lot_of: Dictionary = {}        ## moduł przy ulicy -> indeks działki
var yard_claims: Dictionary = {}   ## moduł parku -> {kierunek działki: zabrana głębokość}
var _fence_done: Dictionary = {}   ## odcinek płotu (środek) -> true - wspólne płoty raz
var _rng: RandomNumberGenerator
var _vc_mat: StandardMaterial3D
var _brick_mat: StandardMaterial3D


func _init(generator: WorldGenerator) -> void:
	gen = generator
	_rng = gen._rng


static func opposite(d: int) -> int:
	return {1: 4, 4: 1, 2: 8, 8: 2}[d]


func _is_sub(m: Vector2i) -> bool:
	return gen._district_of(m) == WorldGenerator.SUBURBAN


# --- Planowanie ---------------------------------------------------------------------------------

## Ile ogrodu za modułami `mods` (front w stronę `d`) da się zabrać z parku: 0, M/2 albo M.
func back_available(mods: Array, d: int) -> float:
	var extra: float = M
	for x: Vector2i in mods:
		var q: Vector2i = x - WorldGenerator.DIRS[d]
		if gen._type.get(q, WorldGenerator.EMPTY) != WorldGenerator.PARK or not _is_sub(q) \
				or gen._plot_of.has(q):
			return 0.0
		var claim: Dictionary = yard_claims.get(q, {})
		var avail: float = M
		if not claim.is_empty():
			# Zajęty: zostaje tylko druga połowa, jeśli zabrała ją działka z przeciwka.
			if claim.size() == 1 and claim.has(opposite(d)) and float(claim[opposite(d)]) <= M * 0.5:
				avail = M * 0.5
			else:
				return 0.0
		else:
			var q2: Vector2i = q - WorldGenerator.DIRS[d]
			var t2: int = gen._type.get(q2, WorldGenerator.EMPTY)
			if (t2 == WorldGenerator.BUILDING or t2 == WorldGenerator.TARGET) \
					and gen._face.get(q2, 0) == opposite(d) and _is_sub(q2) and not gen._plot_of.has(q2):
				avail = M * 0.5  # plecami do działki z sąsiedniej ulicy - po połowie
		extra = minf(extra, avail)
	return extra


func _claim_back(mods: Array, d: int, extra: float) -> void:
	if extra <= 0.0:
		return
	for x: Vector2i in mods:
		var q: Vector2i = x - WorldGenerator.DIRS[d]
		var claim: Dictionary = yard_claims.get(q, {})
		claim[d] = extra
		yard_claims[q] = claim


func _add_lot(mods: Array, d: int, kind: String, extra: float) -> int:
	var dir: Vector2i = WorldGenerator.DIRS[d]
	var to_road := Vector3(dir.x, 0, dir.y)
	var c := Vector3.ZERO
	for x: Vector2i in mods:
		c += gen._center(x)
	c /= mods.size()
	_claim_back(mods, d, extra)
	var lot: Dictionary = {"mods": mods, "d": d, "w": mods.size(), "depth": M + extra, "kind": kind,
			"front": c + to_road * (M * 0.5), "shift": 0.0, "house": null}
	for x: Vector2i in mods:
		lot_of[x] = lots.size()
	lots.append(lot)
	return lots.size() - 1


## Dom ze zlecenia: rezerwuje ogród za domem. Zwraca środek domu (cofnięty od ulicy, gdy jest
## miejsce na chodnik i ogródek przed nim; bez ogrodu - dosuwa go fit_house).
func plan_target(mods: Array, d: int) -> Vector3:
	var extra: float = back_available(mods, d)
	var idx: int = _add_lot(mods, d, "target", extra)
	var lot: Dictionary = lots[idx]
	var dir: Vector2i = WorldGenerator.DIRS[d]
	var to_road := Vector3(dir.x, 0, dir.y)
	if extra >= M:
		lot["shift"] = TARGET_SHIFT
	elif extra >= M * 0.5:
		lot["shift"] = TARGET_SHIFT_HALF
	else:
		lot["fit"] = true
	return (lot["front"] as Vector3) - to_road * (M * 0.5 + float(lot["shift"]))


## Dom ze zlecenia bez ogrodu z tyłu (cały na jednym module w głąb): odsuwa go od ulicy tyle,
## żeby przed ścianą zmieścił się chodnik - ale nie dalej niż do tylnej granicy działki.
## Woła WorldGenerator zaraz po wstawieniu domu (przed meblami). Zwraca nowy środek domu.
func fit_house(mods: Array, house: Node3D, center: Vector3, d: int) -> Vector3:
	if not lot_of.has(mods[0]):
		return center
	var lot: Dictionary = lots[lot_of[mods[0]]]
	if not lot.get("fit", false):
		return center
	var dir: Vector2i = WorldGenerator.DIRS[d]
	var to_road := Vector3(dir.x, 0, dir.y)
	var box: AABB = _house_box(house)
	var front: float = -INF
	var back: float = -INF
	for c: Vector3 in [box.position, box.end, Vector3(box.position.x, 0, box.end.z), Vector3(box.end.x, 0, box.position.z)]:
		front = maxf(front, (c - center).dot(to_road))
		back = maxf(back, -(c - center).dot(to_road))
	var need: float = maxf(0.0, front - (M * 0.5 - SIDEWALK_W - 0.1))
	var room: float = maxf(0.0, M * 0.5 - 0.15 - back)
	var shift: float = minf(need, room)
	lot["shift"] = shift
	return center - to_road * shift


func set_target_house(mods: Array, house: Node3D) -> void:
	if lot_of.has(mods[0]):
		lots[lot_of[mods[0]]]["house"] = house


## Wszystkie działki przedmieścia (po działkach zakładów i domach ze zlecenia).
func plan() -> void:
	var keys: Array = gen._type.keys()
	keys.sort()
	for m: Vector2i in keys:
		if gen._type[m] != WorldGenerator.BUILDING or gen._plot_of.has(m) or lot_of.has(m) or not _is_sub(m):
			continue
		var d: int = gen._face[m]
		var along := Vector2i(1, 0) if d in [WorldGenerator.N, WorldGenerator.S] else Vector2i(0, 1)
		var kind: String = "orchard" if _rng.randf() < ORCHARD_CHANCE else "house"
		var mods: Array = [m]
		var other: Vector2i = m + along
		if kind == "house" and _rng.randf() < PAIR_CHANCE and gen._type.get(other, 0) == WorldGenerator.BUILDING \
				and gen._face.get(other, 0) == d and _is_sub(other) and not gen._plot_of.has(other) \
				and not lot_of.has(other):
			mods.append(other)
		_add_lot(mods, d, kind, back_available(mods, d))


# --- Budowa: chodniki -----------------------------------------------------------------------------

## Chodnik wzdłuż każdej krawędzi modułu przedmieścia przy ulicy (narożne moduły - z dwóch stron).
## Też w śródmieściu i w dzielnicy przemysłowej - przed budynkami, placami i zakładami
## (WorldGenerator._register_walkways), bez kamienic KayKit, które mają własny chodnik w podstawie.
func build_sidewalks() -> void:
	var built: Dictionary = {}  ## Vector3i(moduł, strona) -> true: położony pas chodnika
	var keys: Array = gen._type.keys()
	keys.sort()
	for m: Vector2i in keys:
		var t: int = gen._type[m]
		if not (t == WorldGenerator.BUILDING or t == WorldGenerator.TARGET or t == WorldGenerator.PARK):
			continue
		# Śródmieście i dzielnica przemysłowa (też działki zakładów) - tam, gdzie generator
		# zarejestrował chodnik; kamienice KayKit mają własny w podstawie.
		var shop: bool = not _is_sub(m) and not lot_of.has(m) and not gen._front_reach.has(m)
		if not (_is_sub(m) or lot_of.has(m) or shop):
			continue
		var c: Vector3 = gen._center(m)
		var road := func(dd: int) -> bool:
			return gen._type.get(m + WorldGenerator.DIRS[dd], 0) == WorldGenerator.ROAD
		for d: int in WorldGenerator.DIRS:
			if not road.call(d) or (shop and not gen.walkways.has(Vector3i(m.x, m.y, d))):
				continue
			var n := Vector3(WorldGenerator.DIRS[d].x, 0, WorldGenerator.DIRS[d].y)
			var along := Vector3(-n.z, 0, n.x)
			# Narożnik: pas wzdłuż osi Z skracamy tam, gdzie leży już pas wzdłuż osi X.
			var lo: float = -M * 0.5
			var hi: float = M * 0.5
			if d in [WorldGenerator.E, WorldGenerator.W]:
				for dd: int in [WorldGenerator.N, WorldGenerator.S]:
					if road.call(dd):
						var s: float = along.dot(Vector3(WorldGenerator.DIRS[dd].x, 0, WorldGenerator.DIRS[dd].y))
						if s > 0.0:
							hi -= SIDEWALK_W
						else:
							lo += SIDEWALK_W
			var a: Vector3 = c + n * (M * 0.5 - SIDEWALK_W * 0.5) + along * lo
			var b: Vector3 = c + n * (M * 0.5 - SIDEWALK_W * 0.5) + along * hi
			_strip(a, b, SIDEWALK_W, C_SIDEWALK, SIDEWALK_TOP)
			var count: int = roundi((hi - lo) / 1.5)
			for k in range(1, count):
				var p: Vector3 = a.lerp(b, float(k) / count)
				_strip(p - along * 0.025, p + along * 0.025, SIDEWALK_W - 0.04, C_SIDEWALK_JOINT, SIDEWALK_TOP + 0.001)
			# Obrzeże od strony trawnika.
			var e: Vector3 = -n * (SIDEWALK_W * 0.5 + 0.04)
			_strip(a + e, b + e, 0.08, C_EDGING, 0.05)
			gen.sidewalks.append([Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z)])
			gen.walkways[Vector3i(m.x, m.y, d)] = M * 0.5 - SIDEWALK_W * 0.5  # linia marszu pieszych
			built[Vector3i(m.x, m.y, d)] = true
	_bend_corners(built)


## Zewnętrzny róg zakrętu ulicy: chodnik działki przed zakrętem i działki za nim stykają się
## tylko narożnikami - brakujący kwadrat leży w module na skos od kafla drogi. Dokładamy go,
## żeby chodnik szedł literą L wokół zakrętu.
func _bend_corners(built: Dictionary) -> void:
	var done: Dictionary = {}
	var keys: Array = built.keys()
	keys.sort()
	for key: Vector3i in keys:
		var m := Vector2i(key.x, key.y)
		var d: int = key.z
		var dv: Vector2i = WorldGenerator.DIRS[d]
		for e: int in WorldGenerator.DIRS:
			var ev: Vector2i = WorldGenerator.DIRS[e]
			if ev == dv or ev == -dv:
				continue
			var q: Vector2i = m + dv + ev
			if gen._type.get(m + ev, 0) == WorldGenerator.ROAD or gen._type.get(q, 0) == WorldGenerator.ROAD \
					or not built.has(Vector3i(q.x, q.y, opposite(e))):
				continue
			var n := Vector3(dv.x, 0, dv.y)
			var side := Vector3(ev.x, 0, ev.y)
			var k: Vector3 = gen._center(m) + (n + side) * M * 0.5  # wspólny narożnik obu pasów
			var ck := Vector2i(roundi(k.x * 10.0), roundi(k.z * 10.0))
			if done.has(ck):
				continue
			done[ck] = true
			var mid: Vector3 = k - n * SIDEWALK_W * 0.5
			_strip(mid, mid + side * SIDEWALK_W, SIDEWALK_W, C_SIDEWALK, SIDEWALK_TOP)
			# Płoty ogrodu na skos dochodzą do samego narożnika - przycinamy je do chodnika.
			var far: Vector3 = k - n * SIDEWALK_W + side * SIDEWALK_W
			fences.keep_out.append(Rect2(Vector2(minf(k.x, far.x), minf(k.z, far.z)),
					Vector2(absf(far.x - k.x), absf(far.z - k.z))).grow(0.15))
			# Obrzeże od strony modułu na skos (dwa boki kwadratu).
			var e1: Vector3 = k - n * (SIDEWALK_W + 0.04)
			_strip(e1, e1 + side * (SIDEWALK_W + 0.08), 0.08, C_EDGING, 0.05, false)
			var e2: Vector3 = k + side * (SIDEWALK_W + 0.04)
			_strip(e2, e2 - n * (SIDEWALK_W + 0.04), 0.08, C_EDGING, 0.05, false)


## Płaski pas od a do b (oś pasa), szerokość `width`, wierzch na wysokości `top`.
## Zapamiętuje utwardzenie (dźwięk kroków).
func _strip(a: Vector3, b: Vector3, width: float, color: Color, top: float, pave: bool = true) -> void:
	var length: float = a.distance_to(b)
	if length < 0.02:
		return
	var yaw: float = atan2(b.x - a.x, b.z - a.z)
	var mid: Vector3 = (a + b) * 0.5
	gen._merge_box(Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, top - 0.01, mid.z)),
			Vector3(width, 0.02, length), color, false)
	if pave:
		var dir: Vector3 = (b - a) / length
		var side := Vector3(-dir.z, 0, dir.x) * width * 0.5
		var r := Rect2(Vector2(a.x, a.z), Vector2.ZERO)
		for p: Vector3 in [a + side, a - side, b + side, b - side]:
			r = r.expand(Vector2(p.x, p.z))
		gen.add_paved(r)


# --- Budowa: działki ------------------------------------------------------------------------------

func build_lot(idx: int) -> void:
	var lot: Dictionary = lots[idx]
	gen._house_rect = []
	var ctx := _Ctx.new()
	ctx.lot = lot
	var d: int = lot["d"]
	var dir: Vector2i = WorldGenerator.DIRS[d]
	ctx.to_road = Vector3(dir.x, 0, dir.y)
	ctx.along = Vector3(-ctx.to_road.z, 0, ctx.to_road.x)
	ctx.front = lot["front"]
	ctx.width = float(lot["w"]) * M
	ctx.depth = lot["depth"]
	ctx.face_yaw = atan2(ctx.to_road.x, ctx.to_road.z)
	# Boki przy ulicy (działka narożna): tam też chodnik, płot cofnięty jak od frontu.
	var mods: Array = lot["mods"]
	ctx.road_left = _side_road(mods, d, -1)
	ctx.road_right = _side_road(mods, d, 1)
	ctx.u0 = -ctx.width * 0.5 + (FENCE_V if ctx.road_left else 0.0)
	ctx.u1 = ctx.width * 0.5 - (FENCE_V if ctx.road_right else 0.0)
	match String(lot["kind"]):
		"house":
			_build_house_lot(ctx)
		"orchard":
			_build_orchard(ctx)
		"target":
			_build_target_lot(ctx)


## Czy z boku działki (znak `s` osi u - wzdłuż ulicy) jest ulica.
func _side_road(mods: Array, d: int, s: int) -> bool:
	var dir: Vector2i = WorldGenerator.DIRS[d]
	var step := Vector2i(-dir.y, dir.x) * s   # oś u działki (jak `along` w _Ctx)
	var best: Vector2i = mods[0]
	for x: Vector2i in mods:
		if (x.x * step.x + x.y * step.y) > (best.x * step.x + best.y * step.y):
			best = x
	return gen._type.get(best + step, 0) == WorldGenerator.ROAD


class _Ctx:
	var lot: Dictionary
	var to_road: Vector3
	var along: Vector3
	var front: Vector3
	var width: float
	var depth: float
	var face_yaw: float
	var road_left: bool
	var road_right: bool
	var u0: float
	var u1: float
	var front_style: String = ""
	var rear_style: String = ""
	var gaps: Array = []          ## przerwy w płocie od frontu [u od, u do, rodzaj ("drive"/"gate")]
	var house_v0: float = 0.0     ## front domu (v)
	var house_v1: float = 0.0     ## tył domu (v)
	var house_u0: float = 0.0
	var house_u1: float = 0.0
	var busy: Array = []          ## zajęte prostokąty [u0, u1, v0, v1] (ścieżki, podjazdy, taras...)

	func at(u: float, v: float) -> Vector3:
		return front + along * u - to_road * v

	func is_free(u0: float, u1: float, v0: float, v1: float) -> bool:
		for r: Array in busy:
			if u1 > float(r[0]) and u0 < float(r[1]) and v1 > float(r[2]) and v0 < float(r[3]):
				return false
		return true


func _pick_styles(ctx: _Ctx) -> void:
	var total: float = 0.0
	for s: Array in FRONT_STYLES:
		total += float(s[1])
	var roll: float = _rng.randf() * total
	ctx.front_style = ""
	for s: Array in FRONT_STYLES:
		roll -= float(s[1])
		if roll <= 0.0:
			ctx.front_style = s[0]
			break
	var rear: Array = REAR_STYLES[ctx.front_style]
	ctx.rear_style = rear[_rng.randi_range(0, rear.size() - 1)]


## Dom z ogrodem.
func _build_house_lot(ctx: _Ctx) -> void:
	_pick_styles(ctx)
	var narrow: bool = int(ctx.lot["w"]) == 1
	var side_m: float = 0.4 if narrow else 1.0
	var deep: bool = ctx.depth > M + 1.0
	var full: bool = ctx.depth > M * 1.5 + 1.0  # cały moduł ogrodu za domem
	# Duże domy (drzwi na wzrost postaci): na płytszej działce bliżej płotów, ale z przodu zawsze
	# zostaje miejsce na wejście (drzwi nie mogą wychodzić prosto w żywopłot).
	var front_min: float = 2.0 if full else (1.2 if deep else 0.6)
	var back_min: float = 3.0 if full else (1.5 if deep else 0.3)
	var inner_w: float = ctx.u1 - ctx.u0
	var inner_d: float = ctx.depth - FENCE_V
	var street: String = gen._street_key(ctx.lot["mods"][0], ctx.lot["d"])
	var fit := Vector2(inner_w - side_m * 2.0, inner_d - front_min - back_min)
	if not narrow:
		fit.x = minf(fit.x, inner_w * 0.72)  # szeroka działka: zostaje miejsce na podjazd z boku
	var choice: Array = gen._pick_model(WorldGenerator.SUBURBAN, fit, false, gen._recent.get(street, []))
	if choice.is_empty():
		_build_orchard(ctx)
		return
	var path: String = choice[0]
	var s: float = choice[1]
	var variant: int = choice[2]
	var recent: Array = gen._recent.get(street, [])
	recent.append("%s|%d" % [path, variant])
	gen._recent[street] = recent.slice(-2)
	var box: AABB = gen._model_aabb(path)
	var size: Vector3 = box.size * s
	var openings: Array = gen._openings(path)
	var has_garage: bool = false
	for o: Array in openings:
		has_garage = has_garage or bool(o[2])

	# Cofnięcie od ulicy: losowe, od ciasnego ogródka po duży trawnik przed domem.
	var slack_d: float = maxf(inner_d - size.z - front_min - back_min, 0.0)
	var setback: float = front_min + minf(slack_d, 7.0) * pow(_rng.randf(), 0.8)
	# W bok: bez garażu na szerokiej działce dom stoi bliżej jednej strony (z drugiej podjazd).
	var slack_w: float = maxf(inner_w - size.x - side_m * 2.0, 0.0)
	var u_mid: float = (ctx.u0 + ctx.u1) * 0.5
	var side_drive: float = 0.0   ## znak boku z podjazdem (0 = brak)
	var u_house: float = u_mid + slack_w * 0.5 * _rng.randf_range(-0.5, 0.5)
	if not has_garage and slack_w >= 3.4:
		side_drive = 1.0 if _rng.randf() < 0.5 else -1.0
		u_house = u_mid - side_drive * slack_w * 0.5
	var v_house: float = FENCE_V + setback + size.z * 0.5
	var yaw: float = deg_to_rad(2.5) * _rng.randf_range(-1.0, 1.0)
	var rot: float = atan2(-ctx.to_road.x, -ctx.to_road.z) + yaw
	var house_basis := Basis(Vector3.UP, rot)
	var place: Vector3 = ctx.at(u_house, v_house)
	var bc: Vector3 = box.get_center()
	var pos: Vector3 = place - house_basis * Vector3(bc.x * s, 0.0, bc.z * s) + Vector3(0, 0.012, 0)
	gen._add(path, Transform3D(house_basis.scaled(Vector3.ONE * s), pos), variant)
	gen._building_collider(path, Vector3.ONE * s, house_basis, pos, place + Vector3(0, size.y * 0.5, 0), size, rot)
	gen._house_rect = [place, size, rot]
	ctx.house_v0 = v_house - size.z * 0.5
	ctx.house_v1 = v_house + size.z * 0.5
	ctx.house_u0 = u_house - size.x * 0.5
	ctx.house_u1 = u_house + size.x * 0.5
	ctx.busy.append([ctx.house_u0 - 0.4, ctx.house_u1 + 0.4, ctx.house_v0 - 0.4, ctx.house_v1 + 0.4])

	var paving: Array = PAVINGS[_rng.randi_range(0, PAVINGS.size() - 1)]
	# Dom tuż za płotem: przed nim bez płotu - utwardzone przedpole od chodnika do ściany (wejście z chodnika).
	var open_at: float = OPEN_FRONT if ctx.front_style in ["hedge", "brick", "brick_bars"] else OPEN_FRONT - 0.6
	if ctx.front_style != "" and ctx.house_v0 - FENCE_V < open_at:
		var a: float = maxf(ctx.house_u0 - 0.3, ctx.u0 + 0.4)
		var b: float = minf(ctx.house_u1 + 0.3, ctx.u1 - 0.4)
		_paved_area(ctx, a, b, SIDEWALK_W, ctx.house_v0, paving, 0.017)  # niżej: podjazd i ścieżka leżą na nim
		ctx.gaps.append([a, b, "open"])
		ctx.busy.append([a, b, SIDEWALK_W, ctx.house_v0])
	# Podjazdy do bram garażowych i ścieżka do drzwi (z modelu domu).
	var door_done: bool = false
	for o: Array in openings:
		var at_w: Vector3 = pos + house_basis * (Vector3(o[0], 0.0, o[3]) * s)
		var u: float = (at_w - ctx.front).dot(ctx.along)
		var v_face: float = -(at_w - ctx.front).dot(ctx.to_road)
		if v_face < FENCE_V + 0.5:
			continue
		if bool(o[2]):
			var w: float = float(o[1]) * s + 0.8
			_driveway(ctx, u, w, v_face, paving)
		elif not door_done:
			door_done = true
			_door_path(ctx, u, v_face, paving)
	if side_drive != 0.0:
		var du: float = (ctx.house_u1 + 1.75) if side_drive > 0.0 else (ctx.house_u0 - 1.75)
		du = clampf(du, ctx.u0 + 1.6, ctx.u1 - 1.6)
		_driveway(ctx, du, 3.0, minf(ctx.house_v0 + size.z * 0.6, ctx.depth - 1.0), paving, true)

	_front_fence(ctx)
	_rear_fences(ctx)
	_front_garden(ctx)
	_back_garden(ctx)


## Podjazd od chodnika do `v_end` (brama garażu albo miejsce obok domu), czasem z autem.
func _driveway(ctx: _Ctx, u: float, width: float, v_end: float, paving: Array, side: bool = false) -> void:
	var v0: float = SIDEWALK_W
	if v_end - v0 < 1.0:
		return
	_paved_area(ctx, u - width * 0.5, u + width * 0.5, v0, v_end, paving)
	ctx.busy.append([u - width * 0.5 - 0.3, u + width * 0.5 + 0.3, v0, v_end + 0.3])
	ctx.gaps.append([u - width * 0.5 - 0.1, u + width * 0.5 + 0.1, "drive"])
	gen._gates.append(ctx.at(u, 0.0))  # przed wjazdem bez latarni i zaparkowanych aut
	# Auto: tylko gdy całe zmieści się przed domem (albo obok - podjazd boczny).
	var room_end: float = v_end if side else minf(v_end, ctx.house_v0 - 0.3)
	if room_end - FENCE_V >= 4.9 and _rng.randf() < 0.5:
		var v_car: float = room_end - 2.45
		var heading: float = ctx.face_yaw + (PI if _rng.randf() < 0.5 else 0.0)
		gen.add_parked(ctx.at(u, v_car), heading)


## Ścieżka od furtki do drzwi: płyty, kostka albo kamienie w trawie.
func _door_path(ctx: _Ctx, u: float, v_door: float, paving: Array) -> void:
	var w: float = 1.2
	for g: Array in ctx.gaps:  # przed domem bez płotu - już wyłożone
		if String(g[2]) == "open" and u > float(g[0]) and u < float(g[1]):
			return
	for r: Array in ctx.busy:  # drzwi tuż przy podjeździe - wejście z podjazdu
		if u + w * 0.5 > float(r[0]) and u - w * 0.5 < float(r[1]) and float(r[2]) < FENCE_V + 0.1 and float(r[3]) > v_door - 1.0:
			return
	for g: Array in ctx.gaps:
		if u + w > float(g[0]) and u - w < float(g[1]):
			_paved_area(ctx, u - w * 0.5, u + w * 0.5, FENCE_V, v_door, paving)
			return
	var stones: bool = _rng.randf() < 0.3
	if stones:
		var v: float = SIDEWALK_W + 0.1
		while v + 0.5 < v_door:
			var p: Vector3 = ctx.at(u + _rng.randf_range(-0.08, 0.08), v + 0.25)
			gen._merge_box(Transform3D(Basis(Vector3.UP, ctx.face_yaw + _rng.randf_range(-0.2, 0.2)), p + Vector3(0, 0.012, 0)),
					Vector3(0.55, 0.03, 0.5), Color(0.6, 0.58, 0.55), false)
			v += 0.72
		gen.add_paved(_rect(ctx, u - 0.3, u + 0.3, SIDEWALK_W, v_door))
	else:
		_paved_area(ctx, u - w * 0.5, u + w * 0.5, SIDEWALK_W, v_door, paving)
	ctx.busy.append([u - w * 0.5 - 0.2, u + w * 0.5 + 0.2, SIDEWALK_W, v_door])
	ctx.gaps.append([u - 0.6, u + 0.6, "gate"])


func _rect(ctx: _Ctx, u0: float, u1: float, v0: float, v1: float) -> Rect2:
	var r := Rect2()
	var first: bool = true
	for p: Vector3 in [ctx.at(u0, v0), ctx.at(u1, v0), ctx.at(u0, v1), ctx.at(u1, v1)]:
		if first:
			r = Rect2(Vector2(p.x, p.z), Vector2.ZERO)
			first = false
		else:
			r = r.expand(Vector2(p.x, p.z))
	return r


## Utwardzony prostokąt (podjazd, ścieżka, taras) z fugami kostki.
func _paved_area(ctx: _Ctx, u0: float, u1: float, v0: float, v1: float, paving: Array, top: float = 0.022) -> void:
	var c: Vector3 = ctx.at((u0 + u1) * 0.5, (v0 + v1) * 0.5)
	gen._merge_box(Transform3D(Basis(Vector3.UP, ctx.face_yaw), Vector3(c.x, top - 0.01, c.z)),
			Vector3(u1 - u0, 0.02, v1 - v0), paving[0], false)
	gen.add_paved(_rect(ctx, u0, u1, v0, v1))
	var joint: Color = paving[1]
	if joint.a <= 0.0:
		return
	var n: int = int((v1 - v0) / 0.6)
	for k in range(1, n):
		var p: Vector3 = ctx.at((u0 + u1) * 0.5, v0 + (v1 - v0) * k / n)
		gen._merge_box(Transform3D(Basis(Vector3.UP, ctx.face_yaw), Vector3(p.x, top + 0.0005, p.z)),
				Vector3(u1 - u0 - 0.04, 0.02, 0.035), joint, false)


# --- Ogrodzenia -----------------------------------------------------------------------------------

## Płot od ulicy z przerwami na wjazd i furtkę; słupki (albo murowane słupy) przy przerwach.
## Kawałek krótszy niż FENCE_MIN_RUN pomijamy (przerwa robi się szersza).
func _front_fence(ctx: _Ctx) -> void:
	if ctx.front_style == "":
		return
	var gaps: Array = ctx.gaps.duplicate()
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# Przy granicy z sąsiadem płot kończy się kawałek wcześniej (słupki obu płotów się nie dublują,
	# wspólny płot boczny zaczyna się w tej szczelinie).
	var e0: float = ctx.u0 + (0.0 if ctx.road_left else FRONT_INSET)
	var e1: float = ctx.u1 - (0.0 if ctx.road_right else FRONT_INSET)
	var u: float = e0
	var spans: Array = []
	for g: Array in gaps:
		var g0: float = maxf(float(g[0]), e0)
		var g1: float = minf(float(g[1]), e1)
		if g1 <= u:
			continue
		if g0 >= u + FENCE_MIN_RUN:
			spans.append([u, g0])
		u = maxf(u, g1)
	if e1 >= u + FENCE_MIN_RUN:
		spans.append([u, e1])
	for sp: Array in spans:
		_fence_line(ctx.front_style, ctx.at(sp[0], FENCE_V), ctx.at(sp[1], FENCE_V), true)
	# Boki przy ulicy (działka narożna) - ten sam płot co od frontu.
	if ctx.road_left:
		_fence_line(ctx.front_style, ctx.at(ctx.u0, FENCE_V + SIDE_START), ctx.at(ctx.u0, ctx.depth - 0.15), false)
	if ctx.road_right:
		_fence_line(ctx.front_style, ctx.at(ctx.u1, FENCE_V + SIDE_START), ctx.at(ctx.u1, ctx.depth - 0.15), false)


## Płoty boczne (nie przy ulicy) i tylny - po kawałkach 4,5 m, każdy kawałek raz
## (sąsiad, który zbuduje swój ogród później, już go nie dubluje).
func _rear_fences(ctx: _Ctx) -> void:
	var style: String = ctx.rear_style
	if not ctx.road_left:
		_shared_line(style, ctx, ctx.u0, FENCE_V, ctx.u0, ctx.depth)
	if not ctx.road_right:
		_shared_line(style, ctx, ctx.u1, FENCE_V, ctx.u1, ctx.depth)
	_shared_line(style, ctx, ctx.u0, ctx.depth, ctx.u1, ctx.depth)


func _shared_line(style: String, ctx: _Ctx, ua: float, va: float, ub: float, vb: float) -> void:
	var along_u: bool = absf(ub - ua) > absf(vb - va)
	var t0: float = ua if along_u else va
	var t1: float = ub if along_u else vb
	if absf(t1 - t0) < FENCE_MIN_RUN:
		return
	var cuts: Array[float] = [t0]
	var g: float = ceilf(t0 / (M * 0.5) + 0.001) * M * 0.5
	while g < t1 - 0.05:
		cuts.append(g)
		g += M * 0.5
	cuts.append(t1)
	for k in cuts.size() - 1:
		var a: Vector3 = ctx.at(cuts[k], va) if along_u else ctx.at(ua, cuts[k])
		var b: Vector3 = ctx.at(cuts[k + 1], va) if along_u else ctx.at(ua, cuts[k + 1])
		var key := Vector2i(roundi((a.x + b.x) * 2.0), roundi((a.z + b.z) * 2.0))
		if _fence_done.has(key):
			continue
		_fence_done[key] = true
		if style != "":
			_fence_line(style, a, b, false)


## Ciąg przęseł od a do b (słupek na początku każdego przęsła; `end_post` - też na końcu).
func _fence_line(style: String, a: Vector3, b: Vector3, end_post: bool) -> void:
	if a.distance_to(b) < 0.3:
		return
	var spec: Dictionary = STYLES[style]
	var panels: Array = spec["panel"]
	var n: int = maxi(1, ceili(a.distance_to(b) / 2.3))
	for k in n:
		fences.add(panels[k % panels.size()], a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n))
	if end_post and String(spec["post"]) != "":
		var dir: Vector3 = (b - a).normalized()
		var l0: float = float(fences.types[spec["post"]]["l0"])
		fences.add(spec["post"], b - dir * l0 * 0.5, b + dir * l0 * 0.5)


# --- Ogródki --------------------------------------------------------------------------------------

## Przed domem: rabaty przy ścianie, drzewko w rogu, kosze przy wjeździe, skrzynka na listy.
func _front_garden(ctx: _Ctx) -> void:
	var v0: float = FENCE_V + 0.4
	var v1: float = ctx.house_v0 - 0.5
	var yard: float = v1 - v0
	# Rabata z krzewami albo donice wzdłuż frontu domu.
	if ctx.house_v0 - FENCE_V > 1.6 and _rng.randf() < 0.7:
		var n: int = int((ctx.house_u1 - ctx.house_u0) / 1.4)
		var v: float = ctx.house_v0 - 0.55
		for k in n:
			var u: float = lerpf(ctx.house_u0 + 0.5, ctx.house_u1 - 0.5, (k + 0.5) / n)
			if not ctx.is_free(u - 0.5, u + 0.5, v - 0.4, v + 0.4):
				continue
			if _rng.randf() < 0.5:
				props.add(_model_type(WorldGenerator.SUB % "planter", GardenProps.Kind.KNOCK, 70.0, "Donica"),
						Transform3D(Basis(Vector3.UP, ctx.face_yaw + PI).scaled(Vector3.ONE * 3.5), ctx.at(u, v)))
			else:
				_bush(ctx.at(u, v), _rng.randf_range(1.4, 1.9))
			ctx.busy.append([u - 0.55, u + 0.55, v - 0.5, v + 0.5])
	# Drzewko w rogu ogródka.
	if yard > 2.2 and _rng.randf() < 0.6:
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		var u: float = (ctx.u0 + 1.1) if side < 0.0 else (ctx.u1 - 1.1)
		var v: float = v0 + minf(yard * 0.5, 1.2)
		if ctx.is_free(u - 0.9, u + 0.9, v - 0.9, v + 0.9) and not gen._in_house(ctx.at(u, v), 1.2):
			_tree(ctx.at(u, v), yard > 4.0)
			ctx.busy.append([u - 1.2, u + 1.2, v - 1.2, v + 1.2])
	# Krzewy wzdłuż płotu od środka (gdy płot nie jest żywopłotem).
	if ctx.front_style != "hedge" and ctx.front_style != "" and yard > 1.5 and _rng.randf() < 0.35:
		var u: float = ctx.u0 + 0.8
		while u < ctx.u1 - 0.6:
			if ctx.is_free(u - 0.5, u + 0.5, FENCE_V, FENCE_V + 1.0):
				_bush(ctx.at(u, FENCE_V + 0.55), _rng.randf_range(1.3, 1.7))
				ctx.busy.append([u - 0.55, u + 0.55, FENCE_V, FENCE_V + 1.1])
			u += _rng.randf_range(0.9, 1.4)
	# Skrzynka na listy przy furtce (z wolnej strony; potem kosze jej nie zastawią).
	if ctx.front_style != "" and ctx.front_style != "hedge" and _rng.randf() < 0.6:
		for g: Array in ctx.gaps:
			if String(g[2]) != "gate":
				continue
			var mv: float = FENCE_V + 0.25
			for mu: float in [float(g[1]) + 0.35, float(g[0]) - 0.35]:
				if mu > ctx.u0 + 0.2 and mu < ctx.u1 - 0.2 and ctx.is_free(mu - 0.3, mu + 0.3, mv - 0.25, mv + 0.35):
					_mailbox(ctx.at(mu, mv), ctx.face_yaw)
					ctx.busy.append([mu - 0.35, mu + 0.35, mv - 0.3, mv + 0.4])
					break
			break
	# Kosze na śmieci (segregacja) przy wjeździe albo furtce, od środka płotu.
	if _rng.randf() < 0.7 and not ctx.gaps.is_empty():
		var g: Array = ctx.gaps[0]
		var count: int = _rng.randi_range(2, 4)
		var dir: float = 1.0 if float(g[1]) + count * 0.75 + 0.3 < ctx.u1 else -1.0
		var u: float = (float(g[1]) + 0.55) if dir > 0.0 else (float(g[0]) - 0.55)
		var v: float = FENCE_V + 0.55
		for k in count:
			var uk: float = u + dir * k * 0.75
			if not ctx.is_free(uk - 0.35, uk + 0.35, v - 0.4, v + 0.4) or gen._in_house(ctx.at(uk, v), 0.3):
				break
			_bin(ctx.at(uk, v), ctx.face_yaw, k % BIN_COLORS.size())
		ctx.busy.append([minf(u, u + dir * count * 0.75) - 0.4, maxf(u, u + dir * count * 0.75) + 0.4, v - 0.5, v + 0.5])


## Za domem: kilka "pól" wzdłuż działki, każde z inną atrakcją.
func _back_garden(ctx: _Ctx) -> void:
	var v0: float = ctx.house_v1 + 0.8
	var v1: float = ctx.depth - 0.5
	if v1 - v0 < 2.0:
		return
	var inner_w: float = ctx.u1 - ctx.u0
	var cells: int = clampi(int(inner_w / 4.2), 1, 4)
	var options: Array = ["patio", "trees", "shed", "veggies", "sandbox", "clothes", "bushes", "trees"]
	var used: Dictionary = {}
	for k in cells:
		var cu0: float = lerpf(ctx.u0, ctx.u1, float(k) / cells) + 0.4
		var cu1: float = lerpf(ctx.u0, ctx.u1, float(k + 1) / cells) - 0.4
		var pick: String = ""
		for attempt in 6:
			var o: String = options[_rng.randi_range(0, options.size() - 1)]
			if used.has(o) and o != "trees" and o != "bushes":
				continue
			pick = o
			break
		if pick == "" or _rng.randf() < 0.12:
			continue
		used[pick] = true
		match pick:
			"patio":
				_patio(ctx, cu0, cu1, v0, v1)
			"trees":
				for t in _rng.randi_range(1, 2):
					var u: float = _rng.randf_range(cu0 + 0.8, cu1 - 0.8)
					var v: float = _rng.randf_range(v0 + 0.8, v1 - 0.6) if v1 - v0 > 1.6 else (v0 + v1) * 0.5
					if ctx.is_free(u - 1.0, u + 1.0, v - 1.0, v + 1.0) and not gen._in_house(ctx.at(u, v), 1.2):
						_tree(ctx.at(u, v), _rng.randf() < 0.6)
						ctx.busy.append([u - 1.3, u + 1.3, v - 1.3, v + 1.3])
			"shed":
				if v1 - v0 >= 2.6 and cu1 - cu0 >= 2.6:
					var right: bool = _rng.randf() < 0.5
					var u: float = (cu1 - 1.2) if right else (cu0 + 1.2)
					var v: float = v1 - 1.0
					if ctx.is_free(u - 1.3, u + 1.3, v - 1.1, v + 1.1):
						_shed(ctx.at(u, v), ctx.face_yaw)
						ctx.busy.append([u - 1.4, u + 1.4, v - 1.3, v + 1.3])
			"veggies":
				var beds: int = clampi(int((cu1 - cu0) / 1.5), 1, 3)
				var bl: float = minf(2.6, v1 - v0 - 0.6)
				if bl >= 1.4:
					for b in beds:
						var u: float = lerpf(cu0, cu1, (b + 0.5) / beds)
						var v: float = v1 - bl * 0.5 - 0.2
						if ctx.is_free(u - 0.6, u + 0.6, v - bl * 0.5, v + bl * 0.5):
							_veg_bed(ctx, u, v, bl)
							ctx.busy.append([u - 0.7, u + 0.7, v - bl * 0.5 - 0.2, v + bl * 0.5 + 0.2])
			"sandbox":
				var u: float = (cu0 + cu1) * 0.5
				var v: float = (v0 + v1) * 0.5
				if ctx.is_free(u - 1.0, u + 1.0, v - 1.0, v + 1.0):
					_sandbox(ctx.at(u, v), ctx.face_yaw)
					ctx.busy.append([u - 1.0, u + 1.0, v - 1.0, v + 1.0])
			"clothes":
				var u: float = (cu0 + cu1) * 0.5
				var v: float = (v0 + v1) * 0.5
				if ctx.is_free(u - 1.4, u + 1.4, v - 0.5, v + 0.5) and cu1 - cu0 > 2.8:
					_clothesline(ctx.at(u - 1.3, v), ctx.at(u + 1.3, v))
					ctx.busy.append([u - 1.5, u + 1.5, v - 0.4, v + 0.4])
			"bushes":
				for b in _rng.randi_range(2, 4):
					var u: float = _rng.randf_range(cu0 + 0.4, cu1 - 0.4)
					var v: float = _rng.randf_range(v1 - 1.2, v1 - 0.3)
					if ctx.is_free(u - 0.5, u + 0.5, v - 0.5, v + 0.5):
						_bush(ctx.at(u, v), _rng.randf_range(1.6, 2.3))
						ctx.busy.append([u - 0.6, u + 0.6, v - 0.6, v + 0.6])
				if _rng.randf() < 0.4:
					var u2: float = _rng.randf_range(cu0 + 0.4, cu1 - 0.4)
					gen._add(WorldGenerator.NATURE % "Rock_1_A_Color1", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 0.8), ctx.at(u2, v1 - 0.8)))


## Taras przy tylnej ścianie: płyty, stół z krzesłami, czasem parasol i grill.
func _patio(ctx: _Ctx, cu0: float, cu1: float, v0: float, v1: float) -> void:
	var w: float = minf(cu1 - cu0, 3.6)
	var dpt: float = minf(v1 - v0 + 0.6, 3.2)
	if w < 2.6 or dpt < 2.4:
		return
	var uc: float = clampf((ctx.house_u0 + ctx.house_u1) * 0.5, cu0 + w * 0.5, cu1 - w * 0.5)
	var pv0: float = ctx.house_v1 + 0.2
	if not ctx.is_free(uc - w * 0.5, uc + w * 0.5, pv0 + 0.4, pv0 + dpt):
		return
	_paved_area(ctx, uc - w * 0.5, uc + w * 0.5, pv0, pv0 + dpt, [Color(0.66, 0.6, 0.52), Color(0.58, 0.53, 0.46)], 0.03)
	ctx.busy.append([uc - w * 0.5, uc + w * 0.5, pv0, pv0 + dpt + 0.3])
	var c: Vector3 = ctx.at(uc, pv0 + dpt * 0.55)
	var round_table: bool = _rng.randf() < 0.4
	_knock_prop(WorldGenerator.FURN % ("tableRound" if round_table else "table"), 1.8, c, ctx.face_yaw, 35.0, "Stolik ogrodowy")
	# [wzdłuż, do ulicy, obrót] - krzesło (model) patrzy w +Z, oparcie ma z tyłu (-Z).
	var chairs: Array = [[-1.05, 0.0, -PI * 0.5], [1.05, 0.0, PI * 0.5]]
	if not round_table:
		chairs = [[-0.4, -0.75, 0.0], [0.4, -0.75, 0.0], [-0.4, 0.75, PI], [0.4, 0.75, PI]]
	for ch: Array in chairs:
		var p: Vector3 = c + ctx.along * float(ch[0]) + ctx.to_road * float(ch[1])
		_knock_prop(WorldGenerator.FURN % "chair", 1.9, p, ctx.face_yaw + float(ch[2]) + _rng.randf_range(-0.2, 0.2), 15.0, "Krzesło ogrodowe")
	if _rng.randf() < 0.5:
		_knock_prop(WorldGenerator.COM % "detail-parasol-a", 5.5, c, _rng.randf() * TAU, 15.0, "Parasol", false)
	if _rng.randf() < 0.6:
		var gu: float = uc + (w * 0.5 - 0.5) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_grill(ctx.at(gu, pv0 + 0.6), ctx.face_yaw)


# --- Drobne obiekty (z prostych brył, do zbiorczej siatki) ---------------------------------------

## Krzak: zgniata się pod kołami i odrasta (bez kolizji, jak dotąd).
func _bush(p: Vector3, s: float) -> void:
	var path: String = WorldGenerator.NATURE % WorldGenerator.BUSHES[_rng.randi_range(0, WorldGenerator.BUSHES.size() - 1)]
	props.add(_model_type(path, GardenProps.Kind.SQUASH), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p),
			AABB(), 0.3 * s)


## Drzewo: młode ugina się pod autem, duże ma twardy pień i trzęsie koroną.
func _tree(p: Vector3, big: bool) -> void:
	var path: String
	var t: Transform3D
	if _rng.randf() < 0.5:
		path = WorldGenerator.SUB % ("tree-large" if big else "tree-small")
		t = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(7.0, 8.5)), p)
	else:
		path = WorldGenerator.NATURE % WorldGenerator.TREES[_rng.randi_range(0, WorldGenerator.TREES.size() - 1)]
		t = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * (_rng.randf_range(1.0, 1.4) if big else _rng.randf_range(0.7, 0.95))), p)
	var kind: int = GardenProps.Kind.SHAKE if big else GardenProps.Kind.BEND
	props.add(_model_type(path, kind), t, AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 3.0, 0.5)), 0.75 if big else 0.55)


## Pojemnik na śmieci na kółkach - auto go wybija/przepycha.
func _bin(p: Vector3, yaw: float, color_idx: int) -> void:
	props.add("bin_%d" % color_idx, Transform3D(Basis(Vector3.UP, yaw), p))


func _mailbox(p: Vector3, yaw: float) -> void:
	props.add("mailbox_%d" % _rng.randi_range(0, 2), Transform3D(Basis(Vector3.UP, yaw), p))


func _grill(p: Vector3, yaw: float) -> void:
	props.add("grill", Transform3D(Basis(Vector3.UP, yaw), p))


## Drewniana szopa / domek narzędziowy z dwuspadowym daszkiem.
func _shed(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var col: Color = [C_WOOD, C_WOOD_LIGHT, Color(0.35, 0.45, 0.35), Color(0.55, 0.25, 0.2)][_rng.randi_range(0, 3)]
	var size := Vector3(2.2, 2.0, 1.8)
	gen._merge_box(Transform3D(b, p + Vector3(0, size.y * 0.5, 0)), size, col)
	# Daszek: dwie pochyłe płyty.
	for s: float in [-1.0, 1.0]:
		var rb: Basis = b * Basis(Vector3.FORWARD, s * deg_to_rad(28.0))
		gen._merge_box(Transform3D(rb, p + b * Vector3(s * 0.58, size.y + 0.3, 0)), Vector3(1.38, 0.08, size.z + 0.3), Color(0.3, 0.27, 0.26))
	# Szczyty (trójkąt zastąpiony schodkami z desek).
	for k in 3:
		gen._merge_box(Transform3D(b, p + Vector3(0, size.y + 0.1 + k * 0.18, 0)), Vector3(size.x - 0.4 - k * 0.6, 0.18, size.z - 0.02), col)
	# Drzwi od strony domu (+Z lokalnie = w stronę ulicy).
	gen._merge_box(Transform3D(b, p + b * Vector3(0, 0.9, size.z * 0.5 + 0.01)), Vector3(0.8, 1.7, 0.04), col.darkened(0.35))
	gen._box_collider(p + Vector3(0, 1.1, 0), Vector3(size.x, 2.2, size.z), yaw)


func _veg_bed(ctx: _Ctx, u: float, v: float, length: float) -> void:
	var c: Vector3 = ctx.at(u, v)
	var b := Basis(Vector3.UP, ctx.face_yaw)
	gen._merge_box(Transform3D(b, c + Vector3(0, 0.1, 0)), Vector3(1.0, 0.2, length), C_WOOD)
	gen._merge_box(Transform3D(b, c + Vector3(0, 0.2, 0)), Vector3(0.88, 0.04, length - 0.12), C_SOIL)
	var n: int = int(length / 0.45)
	for k in n:
		for row: float in [-0.22, 0.22]:
			var p: Vector3 = c + ctx.along * row + ctx.to_road * (-length * 0.5 + (k + 0.5) * length / n)
			gen._add(WorldGenerator.NATURE % "Bush_1_A_Color1", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 0.9), p + Vector3(0, 0.2, 0)))


func _sandbox(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for s: float in [-1.0, 1.0]:
		gen._merge_box(Transform3D(b, p + b * Vector3(s * 0.75, 0.12, 0)), Vector3(0.12, 0.24, 1.62), C_WOOD_LIGHT)
		gen._merge_box(Transform3D(b, p + b * Vector3(0, 0.12, s * 0.75)), Vector3(1.38, 0.24, 0.12), C_WOOD_LIGHT)
	gen._merge_box(Transform3D(b, p + Vector3(0, 0.08, 0)), Vector3(1.4, 0.12, 1.4), C_SAND)
	gen._merge_box(Transform3D(b, p + b * Vector3(0.3, 0.2, -0.25)), Vector3(0.25, 0.14, 0.25), Color(0.9, 0.3, 0.2))


func _clothesline(a: Vector3, b: Vector3) -> void:
	for p: Vector3 in [a, b]:
		gen._merge_box(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.9, 0)), Vector3(0.07, 1.8, 0.07), C_CONCRETE)
		gen._beam(p + Vector3(0, 1.75, -0.4), p + Vector3(0, 1.75, 0.4), 0.05, C_CONCRETE)
	var dir: Vector3 = (b - a).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	for k in 3:
		var o: Vector3 = side * (-0.3 + k * 0.3) + Vector3(0, 1.72, 0)
		gen._beam(a + o, b + o, 0.015, Color(0.9, 0.9, 0.88), false)
	# Pranie: kilka kolorowych prostokątów.
	for k in _rng.randi_range(2, 5):
		var t: float = _rng.randf_range(0.15, 0.85)
		var o: Vector3 = side * (-0.3 + _rng.randi_range(0, 2) * 0.3)
		var p: Vector3 = a.lerp(b, t) + o + Vector3(0, 1.45, 0)
		gen._merge_box(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), p), Vector3(0.02, 0.5, 0.45),
				Color.from_hsv(_rng.randf(), 0.45, 0.85), false)


# --- Inne rodzaje działek -------------------------------------------------------------------------

## Działka bez domu: ogród owocowy (drzewka w rzędach, ławka, czasem szopa).
func _build_orchard(ctx: _Ctx) -> void:
	if ctx.front_style == "":
		_pick_styles(ctx)
	ctx.house_v0 = ctx.depth
	ctx.house_v1 = FENCE_V
	var gu: float = (ctx.u0 + ctx.u1) * 0.5 + _rng.randf_range(-1.5, 1.5)
	ctx.gaps.append([gu - 0.6, gu + 0.6, "gate"])
	_front_fence(ctx)
	_rear_fences(ctx)
	var cols: int = maxi(1, int((ctx.u1 - ctx.u0 - 1.0) / 3.2))
	var rows: int = maxi(1, int((ctx.depth - FENCE_V - 2.0) / 3.4))
	for i in cols:
		for j in rows:
			if _rng.randf() < 0.2:
				continue
			var u: float = lerpf(ctx.u0 + 1.4, ctx.u1 - 1.4, (i + 0.5) / cols) if cols > 1 else (ctx.u0 + ctx.u1) * 0.5
			var v: float = FENCE_V + 2.2 + j * 3.4
			if absf(u - gu) < 1.2 and j == 0:
				continue
			var p: Vector3 = ctx.at(u + _rng.randf_range(-0.3, 0.3), v + _rng.randf_range(-0.3, 0.3))
			props.add(_model_type(WorldGenerator.NATURE % WorldGenerator.TREES[_rng.randi_range(0, 3)], GardenProps.Kind.BEND),
					Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 0.8)), p),
					AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 2.4, 0.4)), 0.5)
	if _rng.randf() < 0.5:
		_knock_prop(WorldGenerator.FURN % "bench", 2.0, ctx.at(gu + 1.8, FENCE_V + 1.0), ctx.face_yaw + PI, 45.0, "Ławka")
	if _rng.randf() < 0.4 and ctx.depth > M + 1.0:
		_shed(ctx.at(ctx.u1 - 1.4, ctx.depth - 1.2), ctx.face_yaw)


## Niskie płoty od ulicy przy domu ze zlecenia (widać dom, łatwo obejść z meblem).
const TARGET_FRONT_STYLES: Array[String] = ["picket", "ranch", "bars", "brick_bars", "hedge"]
## Szerokość wejścia w płocie przed domem ze zlecenia (meble noszone we dwóch) [m].
const TARGET_GATE: float = 3.6


## Dom ze zlecenia: ogródek przed domem (niski płot z szerokim wejściem, rabaty, drzewko),
## ogród z tyłu i płoty boczne. Dom bez miejsca przed sobą (dosunięty do chodnika) - bez płotu.
func _build_target_lot(ctx: _Ctx) -> void:
	_pick_styles(ctx)
	if not ctx.front_style in TARGET_FRONT_STYLES:
		ctx.front_style = TARGET_FRONT_STYLES[_rng.randi_range(0, TARGET_FRONT_STYLES.size() - 1)]
	var house: Node3D = ctx.lot["house"]
	ctx.house_u0 = -ctx.width * 0.5 + 1.0
	ctx.house_u1 = ctx.width * 0.5 - 1.0
	ctx.house_v0 = FENCE_V
	ctx.house_v1 = ctx.depth * 0.5
	var door_u: float = 0.0
	if house != null:
		var box: AABB = _house_box(house)
		var corners: Array[Vector3] = [box.position, box.end, Vector3(box.position.x, 0, box.end.z), Vector3(box.end.x, 0, box.position.z)]
		var first: bool = true
		for c: Vector3 in corners:
			var u: float = (c - ctx.front).dot(ctx.along)
			var v: float = -(c - ctx.front).dot(ctx.to_road)
			if first:
				ctx.house_u0 = u
				ctx.house_u1 = u
				ctx.house_v0 = v
				ctx.house_v1 = v
				first = false
			ctx.house_u0 = minf(ctx.house_u0, u)
			ctx.house_u1 = maxf(ctx.house_u1, u)
			ctx.house_v0 = minf(ctx.house_v0, v)
			ctx.house_v1 = maxf(ctx.house_v1, v)
		door_u = (house.global_position - ctx.front).dot(ctx.along)
		# Ścieżka z domu (Shell/Sciezka) przedłużona do chodnika.
		var walk := house.get_node_or_null("Shell/Sciezka") as MeshInstance3D
		if walk != null and float(ctx.lot["shift"]) > 0.0:
			var wb: AABB = walk.global_transform * walk.get_aabb()
			var u0: float = INF
			var u1: float = -INF
			var vmin: float = INF
			for c: Vector3 in [wb.position, wb.end]:
				var u: float = (c - ctx.front).dot(ctx.along)
				u0 = minf(u0, u)
				u1 = maxf(u1, u)
				vmin = minf(vmin, -(c - ctx.front).dot(ctx.to_road))
			door_u = (u0 + u1) * 0.5
			if vmin > SIDEWALK_W + 0.05:
				_paved_area(ctx, u0, u1, SIDEWALK_W, vmin + 0.02, [Color(0.6, 0.58, 0.55), Color(0, 0, 0, 0)], 0.02)
	var garden: bool = ctx.house_v0 - FENCE_V > 1.8  # jest miejsce na ogródek przed domem
	if garden:
		# Dom + wolny korytarz od chodnika do drzwi (tędy idą meble), szerokie wejście w płocie.
		ctx.busy.append([ctx.house_u0 - 0.5, ctx.house_u1 + 0.5, ctx.house_v0 - 0.5, ctx.house_v1 + 1.2])
		ctx.busy.append([door_u - TARGET_GATE * 0.5, door_u + TARGET_GATE * 0.5, 0.0, ctx.house_v0])
		ctx.gaps.append([door_u - TARGET_GATE * 0.5, door_u + TARGET_GATE * 0.5, "gate"])
		_front_fence(ctx)
		_front_garden(ctx)
	else:
		ctx.busy.append([ctx.house_u0 - 1.0, ctx.house_u1 + 1.0, 0.0, ctx.house_v1 + 1.2])
	if ctx.rear_style == "":
		ctx.rear_style = "hedge"
	# Boki: od tyłu domu do końca działki (z przodu wolne przejście dookoła domu).
	var side_from: float = ctx.house_v1 + 0.6
	if not ctx.road_left:
		_shared_line(ctx.rear_style, ctx, ctx.u0, side_from, ctx.u0, ctx.depth)
	if not ctx.road_right:
		_shared_line(ctx.rear_style, ctx, ctx.u1, side_from, ctx.u1, ctx.depth)
	if ctx.depth > M + 1.0:
		_shared_line(ctx.rear_style, ctx, ctx.u0, ctx.depth, ctx.u1, ctx.depth)
		var v0: float = ctx.house_v1 + 1.5
		var v1: float = ctx.depth - 0.8
		if v1 - v0 > 1.0:
			for k in _rng.randi_range(2, 3):
				var u: float = lerpf(ctx.u0 + 1.5, ctx.u1 - 1.5, (k + _rng.randf_range(0.2, 0.8)) / 3.0)
				var v: float = _rng.randf_range(v0, v1)
				if ctx.is_free(u - 1.0, u + 1.0, v - 1.0, v + 1.0):
					_tree(ctx.at(u, v), _rng.randf() < 0.5)
					ctx.busy.append([u - 1.4, u + 1.4, v - 1.4, v + 1.4])
			for k in _rng.randi_range(3, 6):
				var u: float = _rng.randf_range(ctx.u0 + 0.5, ctx.u1 - 0.5)
				var v: float = _rng.randf_range(v1 - 0.6, v1 + 0.3)
				if ctx.is_free(u - 0.4, u + 0.4, v - 0.4, v + 0.4):
					_bush(ctx.at(u, v), _rng.randf_range(1.5, 2.2))
					ctx.busy.append([u - 0.6, u + 0.6, v - 0.6, v + 0.6])
	# Bez ogródka: z przodu tylko niskie krzewy w rogach (nie na drodze do drzwi).
	for s: float in ([] if garden else [-1.0, 1.0]):
		var u: float = s * (ctx.width * 0.5 - 0.8)
		if (u > ctx.house_u0 - 1.2 and u < ctx.house_u1 + 1.2) and ctx.house_v0 < FENCE_V + 1.5:
			continue
		if _rng.randf() < 0.6:
			_bush(ctx.at(u, FENCE_V + 0.5), _rng.randf_range(1.3, 1.7))


## Obrys ścian domu ze zlecenia (kolizje statyczne) w układzie świata.
func _house_box(house: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for cs in house.find_children("*", "CollisionShape3D", true, false):
		if not (cs.get_parent() is StaticBody3D) or not ((cs as CollisionShape3D).shape is BoxShape3D):
			continue
		var s: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
		var b: AABB = (cs as Node3D).global_transform * AABB(-s * 0.5, s)
		box = b if first else box.merge(b)
		first = false
	if first:
		box = AABB(house.global_position - Vector3(5, 0, 4), Vector3(10, 3, 8))
	return box


# --- Wygląd przęseł -------------------------------------------------------------------------------

func define_fences() -> void:
	_vc_mat = StandardMaterial3D.new()
	_vc_mat.vertex_color_use_as_albedo = true
	_vc_mat.vertex_color_is_srgb = true
	_vc_mat.roughness = 0.85
	_brick_mat = StandardMaterial3D.new()
	var tex: Texture2D = UITheme.load_texture("res://assets/textures/hq_wall.png")
	if tex != null:
		_brick_mat.albedo_texture = tex
		_brick_mat.uv1_triplanar = true
		_brick_mat.uv1_world_triplanar = true
		_brick_mat.uv1_scale = Vector3.ONE
	else:
		_brick_mat.albedo_color = Color(0.72, 0.38, 0.28)
	_brick_mat.roughness = 0.95
	var h: float = L0 * 0.5

	# Sztachety (białe, z zaostrzonymi deskami).
	var a := _acc()
	for y: float in [0.3, 0.78]:
		a.box(_t(Vector3(0.035, y, 0)), Vector3(0.03, 0.07, L0), C_WHITE)
	for k in 12:
		var z: float = -h + (k + 0.5) * L0 / 12.0
		if z < -h + 0.12:
			continue
		a.box(_t(Vector3(0, 0.46, z)), Vector3(0.025, 0.9, 0.085), C_WHITE)
		a.box(Transform3D(Basis(Vector3.RIGHT, PI * 0.25), Vector3(0, 0.91, z)), Vector3(0.025, 0.06, 0.06), C_WHITE)
	_post(a, -h, 0.1, 1.1, C_WHITE)
	fences.define("picket", [_part(a)], L0, 1.05, 9.0, 0.92)

	# Płot "ranczo": słupki i trzy poziome deski.
	a = _acc()
	for y: float in [0.3, 0.6, 0.9]:
		a.box(_t(Vector3(0.07, y, 0)), Vector3(0.03, 0.14, L0), C_WOOD)
	_post(a, -h, 0.12, 1.15, C_WOOD.darkened(0.15))
	fences.define("ranch", [_part(a)], L0, 1.1, 9.0, 0.92)

	# Pełne deski pionowe (naturalne i szare).
	for spec: Array in [["planks", C_WOOD_LIGHT, C_WOOD], ["planks_gray", C_WOOD_GRAY, C_DARK]]:
		a = _acc()
		for y: float in [0.25, 0.95]:
			a.box(_t(Vector3(0.04, y, 0)), Vector3(0.03, 0.07, L0), (spec[2] as Color))
		for k in 14:
			var z: float = -h + (k + 0.5) * L0 / 14.0
			if z < -h + 0.1:
				continue
			var shade: Color = (spec[1] as Color).darkened(0.06 * (k % 3))
			a.box(_t(Vector3(0, 0.6, z)), Vector3(0.022, 1.15, 0.125), shade)
		_post(a, -h, 0.1, 1.25, (spec[2] as Color))
		fences.define(spec[0], [_part(a)], L0, 1.2, 10.0, 0.9)

	# Metalowe pręty na betonowym cokole.
	a = _acc()
	a.box(_t(Vector3(0, 0.15, 0)), Vector3(0.2, 0.3, L0), C_CONCRETE)
	for y: float in [0.45, 1.2]:
		a.box(_t(Vector3(0, y, 0)), Vector3(0.04, 0.04, L0), C_DARK)
	for k in 16:
		var z: float = -h + (k + 0.5) * L0 / 16.0
		if z < -h + 0.08:
			continue
		a.box(_t(Vector3(0, 0.825, z)), Vector3(0.022, 0.75, 0.022), C_DARK)
	_post(a, -h, 0.08, 1.35, C_DARK)
	fences.define("bars", [_part(a)], L0, 1.3, 14.0, 0.85)

	# Słupy z cegły, cokół z cegły, pręty między słupami.
	var br := _acc()
	var co := _acc()
	br.box(_t(Vector3(0, 0.75, -h)), Vector3(0.42, 1.5, 0.42), Color.WHITE)
	br.box(_t(Vector3(0, 0.225, 0)), Vector3(0.26, 0.45, L0), Color.WHITE)
	co.box(_t(Vector3(0, 1.53, -h)), Vector3(0.5, 0.06, 0.5), C_CAP)
	co.box(_t(Vector3(0, 0.47, 0)), Vector3(0.3, 0.04, L0), C_CAP)
	for y: float in [0.6, 1.25]:
		co.box(_t(Vector3(0, y, 0)), Vector3(0.04, 0.04, L0), C_DARK)
	for k in 16:
		var z: float = -h + (k + 0.5) * L0 / 16.0
		if z < -h + 0.25:
			continue
		co.box(_t(Vector3(0, 0.92, z)), Vector3(0.022, 0.65, 0.022), C_DARK)
	fences.define("brick_bars", [_part(br, _brick_mat), _part(co)], L0, 1.5, 18.0, 0.75)

	# Niski mur z cegły z daszkiem.
	br = _acc()
	co = _acc()
	br.box(_t(Vector3(0, 0.5, 0)), Vector3(0.25, 1.0, L0), Color.WHITE)
	br.box(_t(Vector3(0, 0.575, -h)), Vector3(0.38, 1.15, 0.38), Color.WHITE)
	co.box(_t(Vector3(0, 1.025, 0)), Vector3(0.31, 0.05, L0), C_CAP)
	co.box(_t(Vector3(0, 1.18, -h)), Vector3(0.46, 0.06, 0.46), C_CAP)
	fences.define("brick_wall", [_part(br, _brick_mat), _part(co)], L0, 1.15, 20.0, 0.7, GardenFences.Style.TIP, 0.3)

	# Siatka na słupkach.
	co = _acc()
	var wire := _acc()
	co.box(_t(Vector3(0, 1.22, 0)), Vector3(0.04, 0.04, L0), C_CHAIN_POST)
	_post(co, -h, 0.06, 1.3, C_CHAIN_POST)
	wire.box(_t(Vector3(0, 0.62, 0)), Vector3(0.015, 1.18, L0), Color.WHITE)
	fences.define("chain", [_part(co), _part(wire, gen._wire_material())], L0, 1.25, 11.0, 0.9)

	# Żywopłot (dwa warianty, żeby rząd nie był identyczny).
	for spec: Array in [["hedge_a", [1.25, 1.38, 1.3]], ["hedge_b", [1.35, 1.22, 1.32]]]:
		a = _acc()
		var hs: Array = spec[1]
		for k in 3:
			var z: float = -h + (k + 0.5) * L0 / 3.0
			var hh: float = hs[k]
			a.box(_t(Vector3(0, hh * 0.5, z)), Vector3(0.62, hh, L0 / 3.0 + 0.04), C_HEDGE if k % 2 == 0 else C_HEDGE.lerp(C_HEDGE_LIGHT, 0.4))
			a.box(_t(Vector3(0.05 * (k - 1), hh + 0.05, z + 0.1)), Vector3(0.45, 0.12, 0.4), C_HEDGE_LIGHT)
		fences.define(spec[0], [_part(a)], L0, 1.3, 7.0, 0.95, GardenFences.Style.SQUASH, 0.6)

	# Słupki do końców płotu i bram (krótkie "przęsła" bez rozciągania).
	for spec: Array in [["post_white", 0.1, 1.1, C_WHITE], ["post_wood", 0.12, 1.2, C_WOOD.darkened(0.15)],
			["post_dark", 0.09, 1.4, C_DARK], ["post_green", 0.07, 1.3, C_CHAIN_POST]]:
		a = _acc()
		_post(a, 0.0, spec[1], spec[2], spec[3])
		fences.define(spec[0], [_part(a)], spec[1], spec[2], 12.0, 0.9)
	br = _acc()
	co = _acc()
	br.box(_t(Vector3(0, 0.825, 0)), Vector3(0.46, 1.65, 0.46), Color.WHITE)
	co.box(_t(Vector3(0, 1.685, 0)), Vector3(0.54, 0.07, 0.54), C_CAP)
	fences.define("brick_pillar", [_part(br, _brick_mat), _part(co)], 0.46, 1.65, 25.0, 0.6)


## Rodzaje rzeczy ogrodowych z prostych brył (śmietniki, skrzynki, grill) - po define_fences.
func define_props() -> void:
	var K := GardenProps.Kind.KNOCK
	# Pojemnik na śmieci (bryła, pokrywa, uchwyt).
	for k in BIN_COLORS.size():
		var color: Color = BIN_COLORS[k]
		var a := _acc()
		a.box(_t(Vector3(0, 0.5, 0)), Vector3(0.58, 1.0, 0.7), color)
		a.box(_t(Vector3(0, 1.03, 0.02)), Vector3(0.62, 0.06, 0.76), color.darkened(0.15))
		a.box(_t(Vector3(0, 0.98, -0.38)), Vector3(0.5, 0.05, 0.05), C_DARK)
		props.define("bin_%d" % k, [_part(a)], K, AABB(Vector3(-0.3, 0, -0.37), Vector3(0.6, 1.04, 0.74)), 30.0, 100.0, true, 0.97, "Kosz na śmieci")
	# Skrzynka na listy na słupku.
	var mail_colors: Array = [Color(0.75, 0.15, 0.12), C_DARK, Color(0.2, 0.35, 0.6)]
	for k in mail_colors.size():
		var a := _acc()
		a.box(_t(Vector3(0, 0.55, 0)), Vector3(0.06, 1.1, 0.06), C_DARK)
		a.box(_t(Vector3(0, 1.15, 0)), Vector3(0.36, 0.3, 0.16), mail_colors[k])
		props.define("mailbox_%d" % k, [_part(a)], K, AABB(Vector3(-0.18, 0, -0.08), Vector3(0.36, 1.3, 0.16)), 15.0, 90.0, true, 0.99, "Skrzynka na listy")
	# Grill węglowy: nóżki, misa, pokrywa, półka boczna.
	var g := _acc()
	for k in 4:
		g.box(_t(Vector3(0.18 if k % 2 == 0 else -0.18, 0.35, 0.18 if k < 2 else -0.18)), Vector3(0.04, 0.7, 0.04), C_DARK)
	g.box(_t(Vector3(0, 0.8, 0)), Vector3(0.55, 0.22, 0.45), Color(0.12, 0.12, 0.13))
	g.box(_t(Vector3(0, 0.96, 0)), Vector3(0.5, 0.12, 0.4), Color(0.15, 0.15, 0.16))
	g.box(_t(Vector3(0, 1.05, 0)), Vector3(0.12, 0.05, 0.05), Color(0.6, 0.6, 0.6))
	g.box(_t(Vector3(0.42, 0.72, 0)), Vector3(0.3, 0.03, 0.36), C_WOOD_LIGHT)
	props.define("grill", [_part(g)], K, AABB(Vector3(-0.3, 0, -0.25), Vector3(0.87, 1.1, 0.5)), 30.0, 100.0, true, 0.97, "Grill")


## Części modelu [siatka, transform względem korzenia, materiał] (raz na ścieżkę).
func _model_parts(path: String) -> Array:
	if _model_parts_cache.has(path):
		return _model_parts_cache[path]
	var list: Array = []
	if ResourceLoader.exists(path):
		var model: Node3D = (load(path) as PackedScene).instantiate()
		for mi: MeshInstance3D in gen._meshes(model):
			list.append([mi.mesh, gen._relative(mi, model), mi.material_override])
		model.free()
	_model_parts_cache[path] = list
	return list


## Rodzaj rzeczy z modelu (bez przesunięcia - transform rzeczy jak w gen._add).
func _model_type(path: String, kind: int, mass: float = 10.0, label: String = "Rzecz") -> String:
	var type: String = "%s|%d" % [path, kind]
	if not props.has_type(type):
		var fade: Array = gen._fade_rule(path)
		props.define(type, _model_parts(path), kind, gen._model_aabb(path), mass, float(fade[1]) if not fade.is_empty() else 0.0,
				true, 0.97, label)
	return type


## Mebel z modelu postawiony jak gen._prop (środek podstawy w `at`) - auto go wybija.
func _knock_prop(path: String, scale: float, at: Vector3, yaw: float, mass: float, label: String, solid: bool = true) -> void:
	var type: String = "m|%s|%.2f|%d" % [path, scale, int(solid)]
	if not props.has_type(type):
		var box: AABB = gen._model_aabb(path)
		var bc: Vector3 = box.get_center()
		var off := Transform3D(Basis.from_scale(Vector3.ONE * scale), Vector3(-bc.x * scale, -box.position.y * scale + 0.012, -bc.z * scale))
		var parts: Array = []
		for p: Array in _model_parts(path):
			parts.append([p[0], off * (p[1] as Transform3D), p[2]])
		var size: Vector3 = box.size * scale
		var fade: Array = gen._fade_rule(path)
		props.define(type, parts, GardenProps.Kind.KNOCK, AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size), mass,
				float(fade[1]) if not fade.is_empty() else 110.0, solid, 0.98, label)
	props.add(type, Transform3D(Basis(Vector3.UP, yaw), at))


func _acc() -> WorldGenerator._MeshAcc:
	return WorldGenerator._MeshAcc.new()


func _t(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


func _post(acc: WorldGenerator._MeshAcc, z: float, w: float, height: float, color: Color) -> void:
	acc.box(_t(Vector3(0, height * 0.5, z)), Vector3(w, height, w), color)
	acc.box(_t(Vector3(0, height + 0.02, z)), Vector3(w + 0.03, 0.04, w + 0.03), color.darkened(0.1))


func _part(acc: WorldGenerator._MeshAcc, material: Material = null) -> Array:
	return [acc.commit(material if material != null else _vc_mat), Transform3D.IDENTITY, null]
