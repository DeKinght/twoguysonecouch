class_name GearRack
extends Node3D
## Regał ze sprzętem w Siedzibie. Dopóki nie ma sklepu, wszystko bierze się stąd za darmo i bez ograniczeń:
## E na drobiazgu wkłada go do kieszeni, E na dużej rzeczy stawia ją przed graczem.
## Początek układu = lewy dolny róg regału przy ścianie, +X wzdłuż ściany, +Z w głąb hali.

const WIDTH: float = 2.4
const DEPTH: float = 0.46
const LEVELS: Array[float] = [0.12, 0.62, 1.06, 1.46]     ## wysokości półek
const ROWS: Array = [
	["suchy_lod", "magnetofon", "materac", "rakieta"],
	["folia", "megafon", "rekawice", "hak", "pasy", "golf"],
	["pistolet", "kask", "paczki", "poduszka", "klej", "aparat"],
	["napoj", "kaczka", "banknoty", "petarda", "tasma", "smar"],
]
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
const FRAME := Color("35566e")
const BOARD := Color("9b6b3f")
const INK := Color("2a2320")

var _board: Label3D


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
	for y: float in LEVELS + [1.94]:
		_box(solid, Vector3(WIDTH * 0.5, y - 0.02, DEPTH * 0.5), Vector3(WIDTH, 0.035, DEPTH - 0.03), BOARD, 0.8)
		_box(solid, Vector3(WIDTH * 0.5, y - 0.03, DEPTH), Vector3(WIDTH + 0.05, 0.07, 0.025), FRAME, 0.35)
	for s: float in [-1.0, 1.0]:  # stężenie na krzyż z tyłu
		var bar := _box(solid, Vector3(WIDTH * 0.25, 1.0, 0.012), Vector3(0.03, 2.1, 0.012), FRAME, 0.35)
		bar.rotation.z = s * 0.55
	for r in ROWS.size():
		_fill(r)
	for spot: Array in BIG:
		_stand(spot)
	_sign(Vector3(WIDTH * 0.5, 2.2, 0.03), Vector2(1.9, 0.36), "SPRZĘT EKIPY", 74)
	_board = _sign(Vector3(6.02, 1.95, 0.03), Vector2(1.05, 0.95), "", 34)
	refresh()


func _fill(r: int) -> void:
	var ids: Array = ROWS[r]
	var total: float = 0.0
	var boxes: Array[AABB] = []
	for id: String in ids:
		var b: AABB = _turned(id).abs()
		boxes.append(b)
		total += b.size.x
	var gap: float = (WIDTH - 0.1 - total) / float(ids.size())
	var x: float = 0.05 + gap * 0.5
	for i in ids.size():
		var b: AABB = boxes[i]
		_place(ids[i], Vector3(x + b.size.x * 0.5, LEVELS[r], DEPTH * 0.5 + 0.02), _turn(ids[i]), b)
		_tag(ids[i], Vector3(x + b.size.x * 0.5, LEVELS[r] - 0.03, DEPTH + 0.016))
		x += b.size.x + gap


## Na regale: rakieta i hak bokiem, żeby się mieściły.
static func _turn(id: String) -> Vector3:
	var b: AABB = GearCatalog.bounds(GearCatalog.info(id)["model"])
	return Vector3(0, PI / 2, 0) if b.size.z > DEPTH - 0.02 and b.size.x < b.size.z else Vector3.ZERO


static func _turned(id: String) -> AABB:
	return Transform3D(Basis.from_euler(_turn(id)), Vector3.ZERO) * GearCatalog.bounds(GearCatalog.info(id)["model"])


func _stand(spot: Array) -> void:
	var id: String = spot[0]
	var b: AABB = Transform3D(Basis.from_euler(spot[3]), Vector3.ZERO) * GearCatalog.bounds(GearCatalog.info(id)["model"])
	var at := Vector3(spot[1], spot[2], (0.05 if float(spot[2]) > 0.5 else 0.22) + b.size.z * 0.5)
	_place(id, at, spot[3], b)
	if float(spot[2]) > 0.5:  # wieszaki
		for s: float in [-0.3, 0.3]:
			_box(self, Vector3(at.x + s * b.size.x, at.y - 0.015, 0.09), Vector3(0.04, 0.03, 0.2), FRAME, 0.35)
	_tag(id, Vector3(at.x, at.y - 0.05 if float(spot[2]) > 0.5 else minf(b.size.y + 0.05, 1.2), 0.2 if float(spot[2]) > 0.5 else 0.02), 0.0013)


## Model ze środkiem spodu w punkcie at i strefą klawisza E.
func _place(id: String, at: Vector3, turn: Vector3, b: AABB) -> void:
	var slot := Slot.new()
	slot.name = "Slot_" + id
	slot.id = id
	add_child(slot)
	slot.position = at
	var model: Node3D = GearCatalog.scene(GearCatalog.info(id)["model"]).instantiate()
	slot.add_child(model)
	model.rotation = turn
	model.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = b.size.max(Vector3(0.12, 0.12, 0.12))
	cs.shape = shape
	cs.position.y = shape.size.y * 0.5
	slot.add_child(cs)


func _tag(id: String, at: Vector3, px: float = 0.0008) -> void:
	var l := Label3D.new()
	l.font = UITheme.hud_font(700)
	l.text = GearCatalog.label(id)
	l.font_size = 40
	l.pixel_size = px
	l.outline_size = 8
	l.outline_modulate = INK
	l.modulate = Color("fff3d6")
	l.position = at
	l.width = 420.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.line_spacing = -8.0
	l.visibility_range_end = 6.0
	add_child(l)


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

	func interact_text() -> String:
		return GearCatalog.label(id)

	## Podpis pod nazwą w HUD-zie: co się z tym robi.
	func gear_note() -> String:
		var info: Dictionary = GearCatalog.info(id)
		var text: String = "%s: [%s] %s" % ["duże, nosi się w rękach", Settings.event_text("interact"), info["e"]] if GearCatalog.is_big(id) else "do kieszeni: " + String(info["use"])
		var uses: int = int(info.get("uses", 0))
		return text + ("   (%d użyć)" % uses if uses > 1 else "")

	func interact() -> void:
		GearWorld.of(get_tree()).request("shelf", [id])
