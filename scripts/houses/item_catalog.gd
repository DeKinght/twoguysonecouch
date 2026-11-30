class_name ItemCatalog
extends RefCounted
## Rodzaje rzeczy, które mogą stać w domach ze zleceń (sloty ItemSlot mają `kind`).
##
## Każdy rodzaj: nazwa w grze, modele do wylosowania (Kenney Furniture, w skali 1:2),
## masa [kg] i wartość [zł] (losowane z zakresu), wytrzymałość (100 = norma, mniej = łatwiej
## o szkody) i czy model jest symetryczny (obojętne, którym bokiem stoi - co 90°).
##
## NOWY RODZAJ: dopisz go tutaj ORAZ do listy @export_enum w item_slot.gd (ta sama nazwa).
## Model z przodem w stronę +Z (tak są zrobione meble Kenney: oparcie kanapy z tyłu, -Z).

const FURNITURE: String = "res://assets/models/furniture/%s.glb"
const MODEL_SCALE: float = 2.0

const KINDS: Dictionary = {
	"kanapa": {"name": "Kanapa", "models": ["loungeSofa", "loungeDesignSofa"],
			"mass": [35, 50], "value": [400, 900], "durability": 120},
	"kanapa_dluga": {"name": "Kanapa z szezlongiem", "models": ["loungeSofaLong"],
			"mass": [45, 60], "value": [700, 1300], "durability": 120},
	"naroznik": {"name": "Narożnik", "models": ["loungeSofaCorner", "loungeDesignSofaCorner"],
			"mass": [55, 75], "value": [900, 1600], "durability": 120},
	"fotel": {"name": "Fotel", "models": ["loungeChair", "loungeDesignChair", "loungeChairRelax"],
			"mass": [12, 20], "value": [200, 450], "durability": 100},
	"krzeslo": {"name": "Krzesło", "models": ["chair", "chairCushion", "chairModernCushion", "chairModernFrameCushion", "chairRounded"],
			"mass": [4, 7], "value": [40, 120], "durability": 100},
	"krzeslo_biurowe": {"name": "Krzesło biurowe", "models": ["chairDesk"],
			"mass": [9, 13], "value": [150, 400], "durability": 90},
	"hoker": {"name": "Hoker", "models": ["stoolBar", "stoolBarSquare"],
			"mass": [4, 6], "value": [60, 140], "durability": 100},
	"stol": {"name": "Stół", "models": ["table", "tableCloth", "tableCross", "tableCrossCloth", "tableGlass"],
			"mass": [18, 30], "value": [250, 600], "durability": 100},
	"stol_okragly": {"name": "Okrągły stół", "models": ["tableRound"],
			"mass": [15, 22], "value": [200, 450], "durability": 100, "symmetric": true},
	"stolik_kawowy": {"name": "Stolik kawowy", "models": ["tableCoffee", "tableCoffeeGlass", "tableCoffeeSquare", "tableCoffeeGlassSquare"],
			"mass": [8, 14], "value": [100, 300], "durability": 90, "symmetric": true},
	"komoda": {"name": "Komoda", "models": ["sideTable", "sideTableDrawers"],
			"mass": [15, 22], "value": [180, 400], "durability": 100},
	"szafka_nocna": {"name": "Szafka nocna", "models": ["cabinetBed", "cabinetBedDrawer", "cabinetBedDrawerTable"],
			"mass": [5, 9], "value": [60, 180], "durability": 100},
	"szafka_rtv": {"name": "Szafka RTV", "models": ["cabinetTelevision", "cabinetTelevisionDoors"],
			"mass": [16, 24], "value": [180, 400], "durability": 100},
	"telewizor": {"name": "Telewizor", "models": ["televisionModern", "televisionVintage"],
			"mass": [8, 15], "value": [400, 1800], "durability": 40},
	"regal": {"name": "Regał", "models": ["bookcaseClosed", "bookcaseClosedDoors", "bookcaseOpen"],
			"mass": [22, 32], "value": [150, 400], "durability": 100},
	"regal_szeroki": {"name": "Szeroki regał", "models": ["bookcaseClosedWide"],
			"mass": [35, 45], "value": [250, 550], "durability": 100},
	"regal_niski": {"name": "Niski regał", "models": ["bookcaseOpenLow"],
			"mass": [10, 15], "value": [80, 200], "durability": 100},
	"lozko": {"name": "Łóżko", "models": ["bedDouble"],
			"mass": [40, 55], "value": [500, 1200], "durability": 120},
	"lozko_pojedyncze": {"name": "Łóżko pojedyncze", "models": ["bedSingle"],
			"mass": [25, 35], "value": [300, 650], "durability": 120},
	"lozko_pietrowe": {"name": "Łóżko piętrowe", "models": ["bedBunk"],
			"mass": [45, 60], "value": [500, 900], "durability": 110},
	"biurko": {"name": "Biurko", "models": ["desk"],
			"mass": [18, 26], "value": [250, 600], "durability": 100},
	"biurko_narozne": {"name": "Biurko narożne", "models": ["deskCorner"],
			"mass": [28, 38], "value": [400, 800], "durability": 100},
	"lodowka": {"name": "Lodówka", "models": ["kitchenFridge", "kitchenFridgeLarge"],
			"mass": [55, 80], "value": [700, 2200], "durability": 80},
	"lodowka_mala": {"name": "Mała lodówka", "models": ["kitchenFridgeSmall"],
			"mass": [30, 40], "value": [400, 800], "durability": 80},
	"pralka": {"name": "Pralka", "models": ["washer", "dryer"],
			"mass": [60, 75], "value": [800, 1800], "durability": 80},
	"lampa": {"name": "Lampa", "models": ["lampRoundFloor", "lampSquareFloor"],
			"mass": [3, 6], "value": [80, 250], "durability": 50, "symmetric": true},
	"lampka": {"name": "Lampka", "models": ["lampRoundTable", "lampSquareTable"],
			"mass": [1, 3], "value": [40, 150], "durability": 45, "symmetric": true},
	"roslina": {"name": "Roślina", "models": ["pottedPlant"],
			"mass": [5, 10], "value": [50, 200], "durability": 60, "symmetric": true},
	"glosnik": {"name": "Głośnik", "models": ["speaker"],
			"mass": [8, 14], "value": [300, 900], "durability": 50},
	"monitor": {"name": "Monitor", "models": ["computerScreen"],
			"mass": [4, 7], "value": [300, 1000], "durability": 35},
	"radio": {"name": "Radio", "models": ["radio", "speakerSmall"],
			"mass": [2, 5], "value": [100, 400], "durability": 50},
	"mikrofalowka": {"name": "Mikrofalówka", "models": ["kitchenMicrowave"],
			"mass": [10, 14], "value": [200, 500], "durability": 60},
	"ekspres": {"name": "Ekspres do kawy", "models": ["kitchenCoffeeMachine"],
			"mass": [6, 9], "value": [300, 1500], "durability": 50},
	"wieszak": {"name": "Wieszak", "models": ["coatRackStanding"],
			"mass": [4, 7], "value": [60, 180], "durability": 90, "symmetric": true},
	"lawka": {"name": "Ławka", "models": ["bench", "benchCushion"],
			"mass": [10, 16], "value": [100, 250], "durability": 100},
	"kosz": {"name": "Kosz na śmieci", "models": ["trashcan"],
			"mass": [2, 4], "value": [20, 60], "durability": 100},
	"karton": {"name": "Karton", "models": ["cardboardBoxClosed"],
			"mass": [4, 9], "value": [50, 150], "durability": 100, "symmetric": true},
}

## Karton ze szkłem: tyle kartonów (średnio) - cenniejszy, delikatny, z napisem.
const FRAGILE_BOX_CHANCE: float = 0.25

static var _aabb_cache: Dictionary = {}


static func has_kind(kind: String) -> bool:
	return KINDS.has(kind)


static func kind_name(kind: String) -> String:
	return String((KINDS.get(kind, {}) as Dictionary).get("name", kind))


## Modele, które mogą stanąć w slocie danego rodzaju (`only` - zawężenie ze slotu).
static func models_for(kind: String, only: PackedStringArray = PackedStringArray()) -> Array[String]:
	var out: Array[String] = []
	var all: Array = (KINDS.get(kind, {}) as Dictionary).get("models", [])
	for m: String in all:
		if only.is_empty() or m in only:
			out.append(m)
	if out.is_empty():
		for m: String in only:  # slot może wskazać model spoza listy rodzaju
			if ResourceLoader.exists(FURNITURE % m):
				out.append(m)
	return out


static func is_symmetric(model_name: String) -> bool:
	for kind: String in KINDS:
		var k: Dictionary = KINDS[kind]
		if model_name in (k["models"] as Array):
			return bool(k.get("symmetric", false))
	return false


static func model_path(model_name: String) -> String:
	return FURNITURE % model_name


## Obrys modelu w skali gry (1:2), w układzie modelu.
static func model_aabb(model_name: String) -> AABB:
	if _aabb_cache.has(model_name):
		return _aabb_cache[model_name]
	var box := AABB()
	if ResourceLoader.exists(model_path(model_name)):
		var model: Node3D = (load(model_path(model_name)) as PackedScene).instantiate()
		box = mesh_bounds(model, model)
		model.free()
		box = AABB(box.position * MODEL_SCALE, box.size * MODEL_SCALE)
	_aabb_cache[model_name] = box
	return box


static func model_size(model_name: String) -> Vector3:
	return model_aabb(model_name).size


## Obrys wszystkich siatek pod `root` w układzie `relative_to`.
static func mesh_bounds(root: Node, relative_to: Node) -> AABB:
	var box := AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != relative_to and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b: AABB = t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Losuje konkretną rzecz rodzaju `kind` (model, masa, wartość...). Zwraca słownik pola
## przedmiotu w zleceniu (bez węzła i slotów - te dokłada JobBoard).
static func roll_item(kind: String, rng: RandomNumberGenerator, only: PackedStringArray = PackedStringArray()) -> Dictionary:
	var k: Dictionary = KINDS.get(kind, {})
	var models: Array[String] = models_for(kind, only)
	if models.is_empty():
		return {}
	var model: String = models[rng.randi_range(0, models.size() - 1)]
	var mass_r: Array = k.get("mass", [10, 10])
	var value_r: Array = k.get("value", [100, 100])
	var item: Dictionary = {
		"kind": kind,
		"model": model,
		"name": String(k.get("name", kind)),
		"mass": snappedf(rng.randf_range(float(mass_r[0]), float(mass_r[1])), 0.5),
		"value": roundi(rng.randf_range(float(value_r[0]), float(value_r[1])) / 10.0) * 10,
		"durability": float(k.get("durability", 100)),
		"label": "",
	}
	if kind == "karton" and rng.randf() < FRAGILE_BOX_CHANCE:
		item["name"] = "Karton (szkło)"
		item["value"] = roundi(rng.randf_range(200.0, 400.0) / 10.0) * 10
		item["durability"] = 25.0
		item["label"] = "SZKŁO"
	return item
