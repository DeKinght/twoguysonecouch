class_name ItemShapes
extends Resource
## Kształty kolizji mebli: kilka-kilkanaście wypukłych brył na model zamiast jednego pudła na cały obrys -
## między nogami stołu i pod oparciem krzesła jest pusto także dla fizyki.
## Plik robi tools/furniture/shapes.py (patrz opis tam). Model bez wpisu dostaje pudło jak dawniej.

const PATH: String = "res://assets/models/ksztalty.res"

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
static func for_model(scene: PackedScene, size: Vector3) -> Array:
	if scene == null or scene.resource_path == "":
		return []
	var model: String = scene.resource_path.get_file().get_basename()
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
