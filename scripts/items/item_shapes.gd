class_name ItemShapes
extends Resource
## Kształty kolizji mebli: kilka-kilkanaście wypukłych brył na model zamiast jednego pudła na cały obrys -
## między nogami stołu i pod oparciem krzesła jest pusto także dla fizyki.
## Plik robi tools/furniture/shapes.py (patrz opis tam). Model bez wpisu dostaje pudło jak dawniej.

const PATH: String = "res://assets/models/ksztalty.res"
## Gęste siatki Siedziby: nazwa węzła -> {mark, hulls} (tools/furniture/static_shapes.py).
const HQ_PATH: String = "res://assets/models/hq/hq_ksztalty.res"
## Od tylu trójkątów siatka jako kolizja jest za droga: postać liczy zderzenie z każdym, którego dotyka
## (rampa 16 tys. = 130 ms na krok fizyki). Ściany i podłogi mają mniej i zostają siatkami.
const DENSE: int = 240
## Kartony i dekoracje budowane w kodzie: bryły w pliku są z modeli .glb, a niektóre mają tę samą nazwę (box_open).
const CODE_BUILT: String = "res://scenes/props/"
## Końcówka nazwy w `parts`: bryły rzeczy, która stoi w miejscu (rampa do przejechania, winda do wejścia).
## Ta sama rzecz niesiona w rękach ma prostsze, bo jest ciałem fizycznym.
const STANDING: String = "#stoi"

## nazwa modelu -> Array[PackedVector3Array]; punkty w ułamkach obrysu (-0,5..0,5), pusta tablica = pudło
@export var parts: Dictionary = {}
## nazwa modelu -> najwęższe drzwi [m], przez które przejdzie dobrze obrócony (tools/furniture/doors.py)
@export var gaps: Dictionary = {}
## dom -> {slot -> światło najwęższych drzwi [m] na drodze z ulicy}; brak slotu = tylko szerokie przejścia
@export var doors: Dictionary = {}

static var _data: ItemShapes
static var _made: Dictionary = {}   ## "model|rozmiar" -> Array[Shape3D] (wspólne dla egzemplarzy)


static func data() -> ItemShapes:
	if _data == null:
		_data = load(PATH) as ItemShapes if ResourceLoader.exists(PATH) else ItemShapes.new()
	return _data


## Czy model przejdzie przez wszystkie drzwi na drodze do slotu (`door` - pole slotu z JobBoard).
static func passes(model_name: String, door: float) -> bool:
	return float(data().gaps.get(model_name, 0.0)) <= door


static func narrowest_door(house: String, slot: String) -> float:
	return float((data().doors.get(house, {}) as Dictionary).get(slot, INF))


## Bryły dla modelu o obrysie `size`, w układzie środka obrysu. Pusta tablica = użyj pudła.
## `standing` - najpierw dokładniejsze bryły rozstawionej rzeczy (STANDING), jeśli model je ma.
static func for_model(scene: PackedScene, size: Vector3, standing: bool = false) -> Array:
	if scene == null or scene.resource_path == "" or scene.resource_path.begins_with(CODE_BUILT):
		return []
	var model: String = scene.resource_path.get_file().get_basename()
	if standing and data().parts.has(model + STANDING):
		model += STANDING
	var hulls: Array = data().parts.get(model, [])
	if hulls.is_empty():
		return []
	var key: String = "%s|%.3v" % [model, size]
	if not _made.has(key):
		var out: Array = []
		for hull: PackedVector3Array in hulls:
			var pts := PackedVector3Array()
			for p: Vector3 in hull:
				pts.append(p * size)
			var shape := ConvexPolygonShape3D.new()
			shape.points = pts
			shape.margin = 0.01
			out.append(shape)
		_made[key] = out
	return _made[key]


# --- Rzeczy, które stoją w miejscu (StaticProp, GearProp, Siedziba) -----------------------------------------

static func tris(mesh: Mesh) -> int:
	var n: int = 0
	for i in mesh.get_surface_count():
		var arr := mesh as ArrayMesh
		if arr == null:
			return mesh.get_faces().size() / 3
		n += maxi(arr.surface_get_array_index_len(i), arr.surface_get_array_len(i) if arr.surface_get_array_index_len(i) == 0 else 0) / 3
	return n


static func is_dense(mesh: Mesh) -> bool:
	return mesh != null and tris(mesh) >= DENSE


## Po czym poznać, że siatka jest ta sama, z której zrobiono bryły.
static func mesh_mark(mesh: Mesh) -> String:
	var box: AABB = mesh.get_aabb()
	return "%d|%.2v|%.2v" % [tris(mesh), box.position, box.size]


## Kolizja nieruchomego modelu z gotowych brył; `box` - obrys modelu w układzie ciała (już ze skalą).
## Pusta tablica = model nie ma brył (wtedy zostaje siatka).
static func pieces(scene: PackedScene, box: AABB) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for shape: Shape3D in for_model(scene, box.size, true):
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = box.get_center()
		out.append(cs)
	return out


static var _hq: ItemShapes


## Kolizja siatki budynku Siedziby: gęsta z brył, reszta (i siatki zmienione po zrobieniu brył) dokładna.
static func collide_hq(mi: MeshInstance3D) -> void:
	if is_dense(mi.mesh):
		if _hq == null:
			_hq = load(HQ_PATH) as ItemShapes if ResourceLoader.exists(HQ_PATH) else ItemShapes.new()
		var saved: Dictionary = _hq.parts.get(String(mi.name), {})
		if saved.get("mark", "") == mesh_mark(mi.mesh):
			if saved.get("mesh", false):   # duże płaskie blachy: brył wyszłoby więcej niż trójkątów
				mi.create_trimesh_collision()
				return
			if (saved["hulls"] as Array).is_empty():
				return   # same śrubki - nie ma o co zawadzić
			var body := StaticBody3D.new()
			body.name = "%s_col" % mi.name
			for hull: PackedVector3Array in saved["hulls"]:
				var cs := CollisionShape3D.new()
				var shape := ConvexPolygonShape3D.new()
				shape.points = hull
				shape.margin = 0.01
				cs.shape = shape
				body.add_child(cs)
			mi.add_child(body)
			return
		push_warning("Siedziba: siatka %s zmieniona - kolizja z %d trójkątów (tools/furniture/static_shapes.py)" % [mi.name, tris(mi.mesh)])
	mi.create_trimesh_collision()
