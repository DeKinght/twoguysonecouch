class_name GearRack
extends Node3D
## Sklep ze sprzętem: regał w pomieszczeniu z bojlerem w Siedzibie. Stoi na nim tylko to, co przyjechało w ostatniej
## dostawie (Company.shop, losowane po każdym zleceniu). E kupuje za pieniądze firmy: drobiazg idzie do kieszeni,
## duża rzecz staje przed graczem.
## Początek układu = lewy dolny róg regału przy ścianie, +X wzdłuż ściany, +Z w głąb hali.

const WIDTH: float = 2.4
const DEPTH: float = 0.46
const LEVELS: Array[float] = [0.12, 0.62, 1.06, 1.46]     ## wysokości półek
const TOP: float = 1.94
## Na wystawie mniejsze niż naprawdę, bo inaczej nie wchodzą między półki.
const SHRINK: Dictionary = {"golf": 0.47, "magnetofon": 0.8, "suchy_lod": 0.9}
## Duże rzeczy obok regału: [id, środek x, wysokość spodu, obrót].
const BIG: Array = [
	["kanapa", 3.05, 0.0, Vector3.ZERO],
	["winda", 4.07, 0.0, Vector3.ZERO],
	["deska", 5.00, 0.0, Vector3(PI / 2, 0, 0)],
	["wozek", 5.79, 0.0, Vector3.ZERO],
	["trampolina", 3.45, 1.28, Vector3(PI / 2, 0, 0)],
	["rampa", 5.02, 1.38, Vector3.ZERO],
	["dmuchawa", 6.26, 0.0, Vector3(-PI / 2, 0, 0)],
]
const TAG: float = 0.3               ## szerokość metki
const FRAME := Color("35566e")
const BOARD := Color("9b6b3f")
const INK := Color("2a2320")

var _board: Label3D
var _account: Label3D
var _goods: Node3D                ## towar z metkami; budowany od nowa przy każdej dostawie
var _shown: Dictionary = {}       ## dostawa, którą widać
var _slots: Dictionary = {}       ## id -> [Slot] (sztuki)
var _prices: Dictionary = {}      ## id -> Label3D z ceną


func _ready() -> void:
	add_to_group("golf_board")
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	solid.collision_layer = 1
	solid.collision_mask = 0
	add_child(solid)
	for x: float in [0.0, WIDTH * 0.5, WIDTH]:
		for z: float in [0.03, DEPTH - 0.03]:
			_box(solid, Vector3(x, 0.98, z), Vector3(0.05, 1.96, 0.05), FRAME, 0.35)
	for y: float in LEVELS + [TOP]:
		_box(solid, Vector3(WIDTH * 0.5, y - 0.02, DEPTH * 0.5), Vector3(WIDTH, 0.035, DEPTH - 0.03), BOARD, 0.8)
		_box(solid, Vector3(WIDTH * 0.5, y - 0.03, DEPTH), Vector3(WIDTH + 0.05, 0.07, 0.025), FRAME, 0.35)
	for s: float in [-1.0, 1.0]:  # stężenie na krzyż z tyłu
		var bar := _box(solid, Vector3(WIDTH * 0.25, 1.0, 0.012), Vector3(0.03, 2.1, 0.012), FRAME, 0.35)
		bar.rotation.z = s * 0.55
	_sign(Vector3(WIDTH * 0.5, 2.2, 0.03), Vector2(1.9, 0.36), "SKLEP BHP", 84)
	_account = _sign(Vector3(WIDTH * 0.5, 2.545, 0.03), Vector2(1.9, 0.2), "", 40)
	add_to_group("gear_rack")
	Company.changed.connect(_restock)
	_restock()
	_board = _sign(Vector3(6.02, 1.95, 0.03), Vector2(1.05, 0.95), "", 34)
	refresh()


## Stan sklepu się zmienił: nowa dostawa przebudowuje półki, zakup tylko zdejmuje sztukę.
func _restock() -> void:
	_account.text = "Na koncie: %d zł" % Company.money
	_account.modulate = INK if Company.money > 0 else Color("b3261e")
	if _goods == null or _shown != Company.shop_full:
		if _goods != null:
			_goods.queue_free()
		_goods = Node3D.new()
		add_child(_goods)
		_shown = Company.shop_full.duplicate()
		_slots.clear()
		_prices.clear()
		var rows: Array = plan(_shown)
		for r in rows.size():
			_fill(r, rows[r])
		for at: Array in BIG:
			if _shown.has(at[0]):
				_stand(at)
	for id: String in _slots:
		var left: int = int(Company.shop.get(id, 0))
		var list: Array = _slots[id]
		for k in list.size():
			(list[k] as Slot).stock(k < left)
		var l: Label3D = _prices[id]
		l.text = ("%d zł" % GearCatalog.price(id) + (" ×%d" % left if left > 1 else "")) if left > 0 else "SPRZEDANE"
		l.font_size = 60 if left > 0 else 40


## Gdzie stoi towar (host sprawdza, czy kupujący jest przy nim).
func spot(id: String) -> Vector3:
	var list: Array = _slots.get(id, [])
	return (list[0] as Slot).global_position if not list.is_empty() else Vector3.INF


func _fill(r: int, plan: Dictionary) -> void:
	var room: float = WIDTH - 0.16
	for id: String in plan:
		room -= float(plan[id][1])
	var gap: float = room / maxf(plan.size(), 1.0)
	var x: float = 0.08 + gap * 0.5
	for id: String in plan:
		var b: AABB = _turned(id).abs()
		var w: float = plan[id][1]
		var n: int = plan[id][0]
		var from: float = x + (w - float(n) * (b.size.x + 0.03) + 0.03) * 0.5
		for k in n:
			_place(id, Vector3(from + b.size.x * 0.5 + float(k) * (b.size.x + 0.03), LEVELS[r], DEPTH * 0.5 + 0.02), _turn(id), b)
		_tag(id, Vector3(x + w * 0.5, LEVELS[r] - 0.035, DEPTH + 0.02))
		x += w + gap


## Co stanie na której półce: dla każdej {id: [ile modeli, ile miejsca]}. Najszersze rzeczy najpierw, każda na najluźniejszą
## półkę, na którą wchodzi. Jak jest ciasno, stoi mniej sztuk, a liczba jest na metce.
static func plan(stock: Dictionary) -> Array:
	var sizes: Dictionary = {}
	for id: String in stock:
		if not BIG.any(func(at: Array) -> bool: return at[0] == id):
			sizes[id] = _turned(id).abs().size
	var ids: Array = sizes.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return a < b if is_equal_approx(sizes[a].x, sizes[b].x) else sizes[a].x > sizes[b].x)
	var out: Array = []
	for most: int in [3, 2, 1]:
		out = [{}, {}, {}, {}]
		var room: Array[float] = [WIDTH - 0.16, WIDTH - 0.16, WIDTH - 0.16, WIDTH - 0.16]
		for id: String in ids:
			var n: int = mini(int(stock[id]), most)
			var w: float = maxf(float(n) * (sizes[id].x + 0.03) - 0.03, TAG)
			var best: int = -1
			for r in LEVELS.size():
				var clear: float = (LEVELS[r + 1] if r + 1 < LEVELS.size() else TOP) - LEVELS[r] - 0.04
				if sizes[id].y <= clear and (best < 0 or room[r] > room[best]):
					best = r
			best = maxi(best, 0)
			out[best][id] = [n, w]
			room[best] -= w
		if room.min() >= 0.0:
			break
	return out


## Na regale: rakieta i hak bokiem, żeby się mieściły.
static func _turn(id: String) -> Vector3:
	var b: AABB = GearCatalog.bounds(GearCatalog.info(id)["model"])
	return Vector3(0, PI / 2, 0) if b.size.z > DEPTH - 0.02 and b.size.x < b.size.z else Vector3.ZERO


static func _turned(id: String) -> AABB:
	return Transform3D(Basis.from_euler(_turn(id)).scaled(Vector3.ONE * float(SHRINK.get(id, 1.0))), Vector3.ZERO) * GearCatalog.bounds(GearCatalog.info(id)["model"])


func _stand(spot: Array) -> void:
	var id: String = spot[0]
	var b: AABB = Transform3D(Basis.from_euler(spot[3]), Vector3.ZERO) * GearCatalog.bounds(GearCatalog.info(id)["model"])
	var at := Vector3(spot[1], spot[2], (0.05 if float(spot[2]) > 0.5 else 0.22) + b.size.z * 0.5)
	_place(id, at, spot[3], b)
	if float(spot[2]) > 0.5:  # wieszaki
		for s: float in [-0.3, 0.3]:
			_box(_goods, Vector3(at.x + s * b.size.x, at.y - 0.015, 0.09), Vector3(0.04, 0.03, 0.2), FRAME, 0.35)
	_tag(id, Vector3(at.x, at.y - 0.05 if float(spot[2]) > 0.5 else minf(b.size.y + 0.05, 1.2), 0.2 if float(spot[2]) > 0.5 else 0.02), 1.5)


## Model ze środkiem spodu w punkcie at i strefą klawisza E.
func _place(id: String, at: Vector3, turn: Vector3, b: AABB) -> void:
	var slot := Slot.new()
	slot.name = "Slot_" + id
	slot.id = id
	_goods.add_child(slot)
	if not _slots.has(id):
		_slots[id] = []
	_slots[id].append(slot)
	slot.position = at
	var model: Node3D = GearCatalog.scene(GearCatalog.info(id)["model"]).instantiate()
	slot.add_child(model)
	model.rotation = turn
	model.scale = Vector3.ONE * float(SHRINK.get(id, 1.0))
	model.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = b.size.max(Vector3(0.12, 0.12, 0.12))
	cs.shape = shape
	cs.position.y = shape.size.y * 0.5
	slot.add_child(cs)


## Metka: nazwa i cena na żółtym kartoniku.
func _tag(id: String, at: Vector3, k: float = 1.0) -> void:
	_box(_goods, at, Vector3(0.3, 0.1, 0.008) * k, INK, 0.7)
	_box(_goods, at + Vector3(0, 0, 0.002), Vector3(0.288, 0.088, 0.008) * k, Color("fff3d6"), 0.7)
	var name_ := _text(at + Vector3(0, 0.024 * k, 0.0075 * k + 0.002), 30, 0.00072 * k, 700)
	name_.text = GearCatalog.label(id)
	var size: float = UITheme.hud_font(700).get_string_size(name_.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	name_.pixel_size = minf(0.0011, 0.274 / size) * k
	_prices[id] = _text(at + Vector3(0, -0.02 * k, 0.0075 * k + 0.002), 60, 0.0008 * k, 900)


func _text(at: Vector3, font_size: int, px: float, weight: int) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.hud_font(weight)
	l.font_size = font_size
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = INK
	l.position = at
	_goods.add_child(l)
	return l


func _sign(at: Vector3, size: Vector2, text: String, font_size: int) -> Label3D:
	_box(self, at, Vector3(size.x + 0.06, size.y + 0.06, 0.03), INK, 0.7)
	_box(self, at + Vector3(0, 0, 0.01), Vector3(size.x, size.y, 0.03), Color("f2c230"), 0.7)
	var l := Label3D.new()
	l.font = UITheme.hud_font(900)
	l.text = text
	l.font_size = font_size
	l.pixel_size = 0.0032
	l.outline_size = 0
	l.modulate = INK
	l.position = at + Vector3(0, 0, 0.028)
	add_child(l)
	return l


## Tablica minigolfa (GearWorld woła po każdym trafieniu do dołka).
func refresh() -> void:
	var text: String = "MINIGOLF\n"
	for i in 5:
		text += "%d. %s\n" % [i + 1, "%s  %d" % [String(GearWorld.golf_scores[i]["who"]).left(12), GearWorld.golf_scores[i]["strokes"]] if i < GearWorld.golf_scores.size() else "..."]
	_board.text = text.strip_edges()


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, rough: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mesh.material = mat
	mi.mesh = mesh
	mi.position = at
	parent.add_child(mi)
	if parent is StaticBody3D and size.y > 0.03:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = at
		parent.add_child(cs)
	return mi


class Slot extends StaticBody3D:
	var id: String = ""

	func _init() -> void:
		collision_layer = Door.INTERACT_LAYER
		collision_mask = 0

	func stock(there: bool) -> void:
		visible = there
		collision_layer = Door.INTERACT_LAYER if there else 0

	func interact_text() -> String:
		return "Kup: %s, %d zł" % [GearCatalog.label(id), GearCatalog.price(id)]

	## Podpis pod nazwą w HUD-zie: co się z tym robi albo dlaczego nie można kupić.
	func gear_note() -> String:
		var me: Player = Net.get_player(multiplayer.get_unique_id())
		var why: String = GearWorld.of(get_tree()).buy_blocker(me, id) if me != null else ""
		if why != "":
			return why
		var info: Dictionary = GearCatalog.info(id)
		var text: String = "duże, [%s] %s" % [Settings.event_text("interact"), info["e"]] if GearCatalog.is_big(id) else String(info["use"])
		var uses: int = int(info.get("uses", 0))
		return text + ("   (%d użyć)" % uses if uses > 1 else ("   (jednorazowe)" if uses == 1 else ""))

	func interact() -> void:
		GearWorld.of(get_tree()).request("buy", [id])
