class_name GearRack
extends Node3D
## Towar w sklepie BHP (pokój z bojlerem, meble stawia ShopRoom). Leży tu tylko ostatnia dostawa (Company.shop, nowa po
## każdym zleceniu), a gdzie co trafi, losuje się z Company.shop_seed - u wszystkich graczy tak samo.
## E kupuje za pieniądze firmy: drobiazg idzie do kieszeni, duża rzecz staje przed graczem.

const LEVELS: Array[float] = [0.12, 0.62, 1.06, 1.46]     ## półki regału (tools/furniture/shop.py)
const TOP: float = 1.94
const HOOKS_X: Array[float] = [-0.735, -0.245, 0.245, 0.735]
const HOOKS_Y: Array[float] = [0.68, 1.33]
## Na wystawie mniejsze niż naprawdę, bo inaczej nie wchodzą między półki.
const SHRINK: Dictionary = {"golf": 0.47, "magnetofon": 0.8, "suchy_lod": 0.9}
## Drobiazgi, które można powiesić na haku.
const HANG: Array[String] = ["tasma", "rekawice", "pasy", "megafon", "kask", "pistolet", "aparat", "hak", "kaczka", "petarda", "poduszka", "wytrych"]
## Duże: na podłogę albo na ścianę (i jak je obrócić, żeby stały).
const ON_FLOOR: Dictionary = {"kanapa": Vector3.ZERO, "winda": Vector3.ZERO, "wozek": Vector3.ZERO}
const ON_WALL: Dictionary = {"trampolina": Vector3(PI / 2, 0, 0), "rampa": Vector3.ZERO, "deska": Vector3(PI / 2, 0, 0)}
## Półki, na których może stanąć karton „Wkrótce” (na wysokości oczu najpierw).
const SOON_AT: Array[int] = [5, 4, 3, 2, 6, 7, 1, 10, 11]
const TAG: float = 0.3               ## szerokość metki
const INK := Color("2a2320")
## Zwykłe graty na puste półki: [ścieżka, model, wysokość].
const FILL: Array = [[ShopRoom.NEW, "box_taped", 0.26], [ShopRoom.NEW, "box_open", 0.17], [ShopRoom.NEW, "tote_yellow", 0.2], [ShopRoom.MEBLE, "pudlo_jej", 0.24],
		[ShopRoom.MEBLE, "gazety", 0.2], [ShopRoom.NEW, "traffic_cone", 0.3], [ShopRoom.NEW, "bubble_wrap", 0.1], [ShopRoom.MEBLE, "sloiki", 0.2],
		[ShopRoom.NEW, "plant_succulent", 0.26], [ShopRoom.NEW, "tires_stack", 0.28]]
const BULKY: Array = [[ShopRoom.NEW, "box_taped", 0.5], [ShopRoom.NEW, "box_open", 0.42], [ShopRoom.NEW, "tires_stack", 0.62], [ShopRoom.NEW, "barrel_blue", 0.75]]

var _board: Label3D
var _account: Label3D
var _goods: Node3D                ## towar z metkami; budowany od nowa przy każdej dostawie
var _shown: Array = []            ## [dostawa, ziarno], które widać
var _slots: Dictionary = {}       ## id -> [Slot] (sztuki)
var _prices: Dictionary = {}      ## id -> Label3D z ceną


func _ready() -> void:
	add_to_group("golf_board")
	add_to_group("gear_rack")
	_account = _sign(Transform3D(Basis(Vector3.UP, PI), Vector3(11.85, 2.4, 12.03)), Vector2(1.7, 0.2), "", 40)
	_board = _sign(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(13.58, 2.78, 6.82)), Vector2(1.05, 0.95), "", 34)
	Company.changed.connect(_restock)
	_restock()
	refresh()


# --- Miejsca na towar ------------------------------------------------------------------------------------

## Półki: {xf, w = szerokość, clear = ile w górę, depth, tag = metka (y, z)}. Układ: +X wzdłuż, +Z do klienta, y = 0 na półce,
## z = 0 w środku głębokości.
static func shelves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Array in ShopRoom.MOUNTS:
		var at := Transform3D(Basis(Vector3.UP, m[2]), m[1])
		match m[0]:
			"regal":
				for i in LEVELS.size():
					var clear: float = (LEVELS[i + 1] if i + 1 < LEVELS.size() else TOP) - LEVELS[i] - 0.075
					for x: float in [-0.6, 0.6]:
						out.append({"xf": at * Transform3D(Basis(), Vector3(x, LEVELS[i], 0)), "w": 1.12, "clear": clear, "depth": 0.46, "tag": Vector2(-0.05, 0.25)})
			"zaplecze":
				for y: float in [1.18, 1.74]:
					for x: float in [-0.84, 0.84]:
						out.append({"xf": at * Transform3D(Basis(), Vector3(x, y, 0.19)), "w": 1.6, "clear": 0.49, "depth": 0.33, "tag": Vector2(-0.035, 0.18)})
			"stol_okazji":
				out.append({"xf": at * Transform3D(Basis(), Vector3(0, 0.6, 0)), "w": 1.02, "clear": 0.62, "depth": 0.8, "tag": Vector2(0.0, 0.462)})
	return out


## Haki: xf = punkt zawieszenia, w / h = ile miejsca jest wokół.
static func hooks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Array in ShopRoom.MOUNTS:
		var at := Transform3D(Basis(Vector3.UP, m[2]), m[1])
		if m[0] == "tablica":
			for y: float in HOOKS_Y:
				for x: float in HOOKS_X:
					out.append({"xf": at * Transform3D(Basis(), Vector3(x, y, 0.05)), "w": 0.62 if absf(x) > 0.5 else 0.45, "h": 0.5, "d": 0.6, "tag": 0.75})
		elif m[0] == "stojak":
			for y: float in [0.98, 1.56]:
				for i in 4:
					out.append({"xf": at * Transform3D(Basis(Vector3.UP, TAU * i / 4.0), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, y, 0.09)), "w": 0.33, "h": 0.4, "d": 0.24, "tag": 0.6})
	return out


## Podłoga pod duże rzeczy: xf = środek tylnej krawędzi, front = gdzie stoi metka.
static func floors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Array in ShopRoom.MOUNTS:
		if m[0] == "podest":
			for x: float in [-0.5, 0.5]:
				out.append({"xf": Transform3D(Basis(Vector3.UP, m[2]), m[1]) * Transform3D(Basis(), Vector3(x, 0.14, -0.46)), "front": 0.9})
	out.append({"xf": Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(13.42, 0, 8.5)), "front": 0.72})  # pod oknem, przy kaloryferze
	return out


## Ściany: xf = środek spodu rzeczy na ścianie, w = szerokość miejsca.
static func walls() -> Array[Dictionary]:
	return [{"xf": Transform3D(Basis(), Vector3(11.75, 2.62, 5.49)), "w": 1.9}, {"xf": Transform3D(Basis(Vector3.UP, PI / 2), Vector3(9.81, 1.68, 11.12)), "w": 1.2},
			{"xf": Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(13.59, 2.56, 8.72)), "w": 1.2}]


## Rozkłada dostawę po sklepie: {"shelf": {nr półki: [[id, ile modeli, szerokość]]}, "hook": {nr: id}, "floor": {nr: id}, "wall": {nr: id}}.
static func plan(stock: Dictionary, from_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = from_seed
	var out: Dictionary = {"shelf": {}, "hook": {}, "floor": {}, "wall": {}}
	var shelf: Array[Dictionary] = shelves()
	var hook: Array[Dictionary] = hooks()
	var ground: Array[Dictionary] = floors()
	var wall: Array[Dictionary] = walls()
	var room: Array[float] = []
	for s: Dictionary in shelf:
		room.append(s["w"])
	var sizes: Dictionary = {}
	for id: String in stock:
		sizes[id] = shape(id).size
	var ids: Array = stock.keys()
	ids.sort()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return a < b if is_equal_approx(sizes[a].x, sizes[b].x) else sizes[a].x > sizes[b].x)
	for id: String in ids:
		var size: Vector3 = sizes[id]
		if ON_WALL.has(id):
			out["wall"][_draw(rng, range(wall.size()).filter(func(i: int) -> bool:
				return not out["wall"].has(i) and size.x <= float(wall[i]["w"])))] = id
			continue
		if ON_FLOOR.has(id):
			out["floor"][_draw(rng, range(ground.size()).filter(func(i: int) -> bool: return not out["floor"].has(i)))] = id
			continue
		if id in HANG and rng.randf() < 0.85:
			var free: Array = range(hook.size()).filter(func(i: int) -> bool:
				return not out["hook"].has(i) and size.x <= float(hook[i]["w"]) and size.y <= float(hook[i]["h"]) and size.z <= float(hook[i]["d"]))
			if not free.is_empty():
				out["hook"][_draw(rng, free)] = id
				continue
		var n: int = int(stock[id])
		var w: float = 0.0
		var fits: Array = []
		while n > 0 and fits.is_empty():
			w = maxf(float(n) * (size.x + 0.03) - 0.03, TAG)
			fits = range(shelf.size()).filter(func(i: int) -> bool:
				return room[i] >= w + 0.06 and size.y <= float(shelf[i]["clear"]) and size.z <= float(shelf[i]["depth"]) + 0.14)
			n -= 1
		if fits.is_empty():
			push_warning("Shop: there's no room for %s" % id)
			continue
		var empty: Array = fits.filter(func(i: int) -> bool: return not out["shelf"].has(i))
		var pick: int = _draw(rng, empty if not empty.is_empty() else fits)
		if not out["shelf"].has(pick):
			out["shelf"][pick] = []
		out["shelf"][pick].append([id, n + 1, w])
		room[pick] -= w + 0.06
	return out


static func _draw(rng: RandomNumberGenerator, from: Array) -> int:
	return from[rng.randi_range(0, from.size() - 1)]


## Jak rzecz stoi na wystawie: rakieta i hak bokiem, deska na sztorc.
static func pose(id: String) -> Basis:
	if ON_FLOOR.has(id) or ON_WALL.has(id):
		return Basis.from_euler(ON_FLOOR.get(id, ON_WALL.get(id, Vector3.ZERO)))
	var b: AABB = GearCatalog.bounds(GearCatalog.info(id)["model"])
	var turn: float = PI / 2 if b.size.z > 0.44 and b.size.x < b.size.z else 0.0
	return Basis(Vector3.UP, turn).scaled(Vector3.ONE * float(SHRINK.get(id, 1.0)))


static var _shapes: Dictionary = {}


static func shape(id: String) -> AABB:
	if not _shapes.has(id):
		_shapes[id] = (Transform3D(pose(id), Vector3.ZERO) * GearCatalog.bounds(GearCatalog.info(id)["model"])).abs()
	return _shapes[id]


# --- Wystawa -----------------------------------------------------------------------------------------------

## Stan sklepu się zmienił: nowa dostawa rozstawia wszystko od nowa, zakup tylko zdejmuje sztukę.
func _restock() -> void:
	_account.text = "Account: $%s" % CasinoCatalog.money(Company.money)
	_account.modulate = INK if Company.money > 0 else Color("b3261e")
	var fresh: bool = _goods == null or _shown != [Company.shop_full, Company.shop_seed]
	if fresh:
		_shown = [Company.shop_full.duplicate(), Company.shop_seed]
		_lay_out()
	for id: String in _slots:
		var left: int = int(Company.shop.get(id, 0))
		var list: Array = _slots[id]
		for k in list.size():
			var slot := list[k] as Slot
			if slot.visible and k >= left and not _whole.is_empty():
				_split_goods()
			slot.stock(k < left)
		var l: Label3D = _prices[id]
		l.text = ("$%s" % CasinoCatalog.money(GearCatalog.price(id)) + (" ×%d" % left if left > 1 else "")) if left > 0 else "SOLD OUT"
		l.font_size = 60 if left > 0 else 40
	if fresh and _joined:
		join_goods()


func _lay_out() -> void:
	_whole.clear()
	_pieces.clear()
	if _goods != null:
		_goods.queue_free()
	_goods = Node3D.new()
	add_child(_goods)
	_slots.clear()
	_prices.clear()
	var where: Dictionary = plan(_shown[0], _shown[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_shown[1]) + 7
	var shelf: Array[Dictionary] = shelves()
	var soon: Array = SOON_AT.filter(func(i: int) -> bool: return not where["shelf"].has(i)) if not next_goods().is_empty() else []
	for i in shelf.size():
		if where["shelf"].has(i):
			_fill(shelf[i], where["shelf"][i], rng)
		elif not soon.is_empty() and i == soon[0]:
			_soon(shelf[i])
		elif i > 0 and rng.randf() < 0.85:
			_junk(shelf[i], rng)
	var hook: Array[Dictionary] = hooks()
	for i: int in where["hook"]:
		var id: String = where["hook"][i]
		var b: AABB = shape(id)
		var on: Node3D = _at(hook[i]["xf"])
		_place(on, id, Vector3(0, 0.015 - b.size.y, b.size.z * 0.5 + 0.005))
		_tag(on, id, Vector3(0, 0.12, 0.012), hook[i]["tag"])
	var ground: Array[Dictionary] = floors()
	for i: int in where["floor"]:
		var id: String = where["floor"][i]
		var on: Node3D = _at(ground[i]["xf"])
		var front: float = maxf(ground[i]["front"], shape(id).size.z + 0.06)
		_place(on, id, Vector3(0, 0, shape(id).size.z * 0.5 + 0.02))
		_box(on, Vector3(0, 0.07, front - 0.012), Vector3(0.02, 0.14, 0.012), INK)
		_tag(on, id, Vector3(0, 0.16, front), 1.1)
	for i in ground.size():  # puste miejsce na podeście zajmują kartony
		if not where["floor"].has(i) and rng.randf() < 0.8:
			var f: Array = BULKY[rng.randi_range(0, BULKY.size() - 1)]
			var model: Node3D = (load(f[0] % f[1]) as PackedScene).instantiate()
			var b: AABB = GearFx.mesh_bounds(model)
			_at(ground[i]["xf"]).add_child(model)
			model.scale = Vector3.ONE * (float(f[2]) / b.size.y)
			model.rotation.y = rng.randf_range(-0.3, 0.3)
			model.position = Vector3(0, -b.position.y * model.scale.y, 0.45)
	var wall: Array[Dictionary] = walls()
	for i: int in where["wall"]:
		var id: String = where["wall"][i]
		var on: Node3D = _at(wall[i]["xf"])
		var b: AABB = shape(id)
		var peg: Node3D = (load(ShopRoom.DIR % "wieszak") as PackedScene).instantiate()
		on.add_child(peg)
		peg.position.y = b.size.y - (0.16 if id == "trampolina" else 0.02)
		_place(on, id, Vector3(0, 0, b.size.z * 0.5 + 0.05))
		_tag(on, id, Vector3(0, -0.1, 0.03), 1.4)
	_merge_shadows()


## Setki drobnych powierzchni na półkach rzucają cień prostymi bryłami: jedna na sztukę towaru (znika razem z nią, gdy ktoś
## ją kupi), a kartony i metki wspólnie.
func _merge_shadows() -> void:
	RenderTuning.merge_shadows(_by_slot(), 0.1, LampGate.room_layer)


## To samo z rysowaniem: cały towar skleja się po materiale. Pierwszy raz woła HQLevel, potem każda dostawa. Gdy ktoś coś kupi,
## do następnej dostawy wracają osobne sztuki - sklejanie od nowa zacięłoby grę na chwilę.
var _joined: bool = false
var _whole: Array[MeshInstance3D] = []   ## sklejony towar
var _pieces: Array[MeshInstance3D] = []  ## i siatki, które zastępuje


func join_goods() -> void:
	_joined = true
	var all: Array[MeshInstance3D] = []
	for parts: Array[MeshInstance3D] in _by_slot().values():
		all.append_array(parts)
	for mi: MeshInstance3D in all:
		if mi.visibility_range_end == 0.0:
			RenderTuning.set_range(mi, RenderTuning.INTERIOR_RANGE)
	_pieces = all.filter(func(mi: MeshInstance3D) -> bool: return mi.visible)
	_whole = RenderTuning.join(_goods, all, func(_at: Vector3) -> int: return 0)
	_pieces = _pieces.filter(func(mi: MeshInstance3D) -> bool: return not mi.visible)


func _split_goods() -> void:
	for mi: MeshInstance3D in _whole:
		mi.queue_free()
	for mi: MeshInstance3D in _pieces:
		mi.visible = true
	_whole.clear()
	_pieces.clear()


## {sztuka towaru albo _goods: jej siatki}
func _by_slot() -> Dictionary:
	var by_root: Dictionary = {_goods: [] as Array[MeshInstance3D]}
	for node: Node in _goods.find_children("*", "MeshInstance3D", true, false):
		var up: Node = node
		while up != _goods and not up is Slot:
			up = up.get_parent()
		if not by_root.has(up):
			by_root[up] = [] as Array[MeshInstance3D]
		by_root[up].append(node as MeshInstance3D)
	return by_root


## Gdzie stoi towar (host sprawdza, czy kupujący jest przy nim).
func spot(id: String) -> Vector3:
	var list: Array = _slots.get(id, [])
	return (list[0] as Slot).global_position if not list.is_empty() else Vector3.INF


func _at(xf: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.transform = xf
	_goods.add_child(n)
	return n


func _fill(s: Dictionary, list: Array, rng: RandomNumberGenerator) -> void:
	var on: Node3D = _at(s["xf"])
	var spare: float = s["w"]
	for e: Array in list:
		spare -= float(e[2])
	var gap: float = spare / float(list.size() + 1)
	var x: float = -float(s["w"]) * 0.5
	for e: Array in list:
		var id: String = e[0]
		var b: AABB = shape(id)
		x += gap
		var mid: float = x + float(e[2]) * 0.5 + rng.randf_range(-0.6, 0.6) * maxf(gap - 0.04, 0.0)
		for k in int(e[1]):
			var off: float = (float(k) - float(int(e[1]) - 1) * 0.5) * (b.size.x + 0.03)
			_place(on, id, Vector3(mid + off, 0, maxf(0.0, (b.size.z - float(s["depth"])) * 0.5 + 0.01)))
		_tag(on, id, Vector3(mid, (s["tag"] as Vector2).x, (s["tag"] as Vector2).y))
		x += float(e[2])


## Co dojdzie do sklepu z najbliższą rangą, która coś do niego wnosi: [ranga, id, id...] albo [].
static func next_goods() -> Array:
	for r in range(Company.rank() + 1, ProgressCatalog.MAX_RANK + 1):
		var out: Array = (ProgressCatalog.RANKS[r - 1]["opens"] as Array).filter(func(k: String) -> bool: return k.begins_with("gear:")).map(
				func(k: String) -> String: return k.trim_prefix("gear:"))
		if not out.is_empty():
			return [r] + out
	return []


## Zaklejony karton „Wkrótce” z obrazkami tego, co przyjedzie z następną rangą.
func _soon(s: Dictionary) -> void:
	var on: Node3D = _at(s["xf"])
	var goods: Array = next_goods()
	var model: Node3D = (load(ShopRoom.NEW % "box_taped") as PackedScene).instantiate()
	var b: AABB = GearFx.mesh_bounds(model)
	var k: float = minf(0.3 / b.size.y, 0.42 / maxf(b.size.x, b.size.z))
	on.add_child(model)
	model.scale = Vector3.ONE * k
	model.position = Vector3(-0.26, -b.position.y * k, -0.02)
	var at := Vector3(0.2, 0.15, 0.1)
	_box(on, at, Vector3(0.62, 0.26, 0.012), INK)
	_box(on, at + Vector3(0, 0, 0.004), Vector3(0.6, 0.24, 0.012), Color("fff3d6"))
	var head := _text(on, at + Vector3(0, 0.082, 0.012), 60, 900)
	head.text = "COMING SOON, RANK %d" % goods[0]
	head.pixel_size = 0.00072
	var many: int = mini(goods.size() - 1, 4)
	for i in many:
		var pic := Sprite3D.new()
		pic.texture = GearCatalog.icon(goods[i + 1])
		if pic.texture == null:
			continue
		pic.pixel_size = 0.13 / pic.texture.get_height()
		pic.position = at + Vector3((i - (many - 1) * 0.5) * 0.145, -0.03, 0.013)
		on.add_child(pic)
	var note := Soon.new()
	note.text = "Coming soon: %s (rank %d)" % [", ".join(goods.slice(1).map(func(id: String) -> String: return GearCatalog.label(id))), goods[0]]
	on.add_child(note)


## Pusta półka też nie stoi pusta: kartony, skrzynki i inne graty nie na sprzedaż.
func _junk(s: Dictionary, rng: RandomNumberGenerator) -> void:
	var on: Node3D = _at(s["xf"])
	var x: float = -float(s["w"]) * 0.5 + rng.randf_range(0.03, 0.2)
	for k in 4:
		var f: Array = FILL[rng.randi_range(0, FILL.size() - 1)]
		var model: Node3D = (load(f[0] % f[1]) as PackedScene).instantiate()
		var b: AABB = GearFx.mesh_bounds(model)
		var scale_: float = minf(float(f[2]) / b.size.y, 0.36 / maxf(b.size.x, b.size.z)) * rng.randf_range(0.9, 1.05)
		var w: float = maxf(b.size.x, b.size.z) * scale_
		if x + w > float(s["w"]) * 0.5 - 0.02:
			model.free()
			break
		on.add_child(model)
		model.scale = Vector3.ONE * scale_
		model.rotation.y = rng.randf_range(-0.25, 0.25)
		model.position = Vector3(x + w * 0.5, -b.position.y * scale_, -0.02)
		x += w + rng.randf_range(0.03, 0.22)


## Model ze środkiem spodu w punkcie at (układ on) i strefą klawisza E.
func _place(on: Node3D, id: String, at: Vector3) -> void:
	var slot := Slot.new()
	slot.name = "Slot_" + id
	slot.id = id
	on.add_child(slot)
	slot.position = at
	if not _slots.has(id):
		_slots[id] = []
	_slots[id].append(slot)
	var b: AABB = shape(id)
	var model: Node3D = GearCatalog.scene(GearCatalog.info(id)["model"]).instantiate()
	slot.add_child(model)
	model.transform = Transform3D(pose(id), -Vector3(b.get_center().x, b.position.y, b.get_center().z))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = b.size.max(Vector3(0.12, 0.12, 0.12))
	cs.shape = box
	cs.position.y = box.size.y * 0.5
	slot.add_child(cs)


## Metka: nazwa i cena na kartoniku.
func _tag(on: Node3D, id: String, at: Vector3, k: float = 1.0) -> void:
	_box(on, at, Vector3(TAG, 0.1, 0.008) * k, INK)
	_box(on, at + Vector3(0, 0, 0.002), Vector3(TAG - 0.012, 0.088, 0.008) * k, Color("fff3d6"))
	var name_ := _text(on, at + Vector3(0, 0.024 * k, 0.0045 * k + 0.004), 30, 700)
	name_.text = GearCatalog.label(id)
	name_.pixel_size = minf(0.0011, 0.274 / UITheme.hud_font(700).get_string_size(name_.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x) * k
	_prices[id] = _text(on, at + Vector3(0, -0.02 * k, 0.0045 * k + 0.004), 60, 900)
	_prices[id].pixel_size = 0.0008 * k


func _text(on: Node3D, at: Vector3, font_size: int, weight: int) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.hud_font(weight)
	l.font_size = font_size
	l.outline_size = 0
	l.modulate = INK
	l.position = at
	on.add_child(l)
	return l


func _sign(xf: Transform3D, size: Vector2, text: String, font_size: int) -> Label3D:
	var on := Node3D.new()
	on.transform = xf
	add_child(on)
	_box(on, Vector3.ZERO, Vector3(size.x + 0.06, size.y + 0.06, 0.03), INK)
	_box(on, Vector3(0, 0, 0.01), Vector3(size.x, size.y, 0.03), Color("f2c230"))
	var l: Label3D = _text(on, Vector3(0, 0, 0.028), font_size, 900)
	l.text = text
	l.pixel_size = 0.0032
	return l


## Tablica minigolfa (GearWorld woła po każdym trafieniu do dołka).
func refresh() -> void:
	var text: String = "MINIGOLF\n"
	for i in 5:
		text += "%d. %s\n" % [i + 1, "%s  %d" % [String(GearWorld.golf_scores[i]["who"]).left(12), GearWorld.golf_scores[i]["strokes"]] if i < GearWorld.golf_scores.size() else "..."]
	_board.text = text.strip_edges()


func _box(on: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	mesh.material = mat
	mi.mesh = mesh
	mi.position = at
	on.add_child(mi)


## Podpis kartonu „Wkrótce”: tylko mówi, co w nim jest.
class Soon extends StaticBody3D:
	var text: String = ""

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.05, 0.32, 0.3)
		cs.shape = box
		cs.position.y = 0.16
		add_child(cs)

	func interact_text() -> String:
		return text

	func interact() -> void:
		pass


class Slot extends StaticBody3D:
	var id: String = ""

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0

	func stock(there: bool) -> void:
		visible = there
		collision_layer = Door.INTERACT_LAYER if there else 0

	func interact_text() -> String:
		return "Buy: %s, $%s" % [GearCatalog.label(id), CasinoCatalog.money(GearCatalog.price(id))]

	## Podpis pod nazwą w HUD-zie: co się z tym robi albo dlaczego nie można kupić.
	func gear_note() -> String:
		var me: Player = Net.get_player(multiplayer.get_unique_id())
		var why: String = GearWorld.of(get_tree()).buy_blocker(me, id) if me != null else ""
		if why != "":
			return why
		var info: Dictionary = GearCatalog.info(id)
		var text: String = "big, [%s] %s" % [Settings.event_text("interact"), info["e"]] if GearCatalog.is_big(id) else GearCatalog.use_text(id)
		var uses: int = int(info.get("uses", 0))
		return text + ("   (%d uses)" % uses if uses > 1 else ("   (single use)" if uses == 1 else ""))

	func interact() -> void:
		GearWorld.of(get_tree()).request("buy", [id])
