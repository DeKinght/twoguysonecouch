class_name NpcCars
extends RefCounted
## Katalog aut NPC (ruch uliczny, zaparkowane, obwodnica) i losowe lakiery.
## Modele robi `tools/blender/npc_cars.py`, kolory nakłada `shaders/npc_car.gdshader`.
## Auta cywilne losują jeden z kolorów PALETTE; taxi i służby mają stałe barwy w modelu.

const DIR: String = "res://assets/models/npc_cars/%s.glb"
const SHADER: String = "res://shaders/npc_car.gdshader"

## nazwa -> [częstość na ulicy, częstość na parkingu, ciężkie (wolniejsze), silnik (EngineSound.TYPES)]
const CARS: Dictionary = {
	"sedan": [2.0, 2.0, false, "i4"],
	"kombi": [1.4, 1.5, false, "diesel4"],
	"hatchback": [2.0, 2.0, false, "i3"],
	"garbus": [1.0, 1.0, false, "boxer4"],
	"suv": [1.6, 1.6, false, "v6"],
	"terenowka": [1.0, 1.0, false, "diesel4"],
	"coupe": [1.0, 0.8, false, "turbo6"],
	"supersport": [0.5, 0.4, false, "v12"],
	"muscle": [0.9, 0.8, false, "v8_muscle"],
	"pickup": [1.3, 1.2, false, "v8"],
	"minivan": [1.3, 1.4, false, "v6"],
	"kabriolet": [0.8, 0.7, false, "i4_sport"],
	"gruz": [1.0, 1.2, false, "misfire"],
	"dostawczak": [0.9, 0.6, true, "diesel4"],
	"ciezarowka": [0.7, 0.0, true, "diesel6"],
	"foodtruck": [0.4, 0.0, true, "diesel4"],
	"taxi": [1.3, 0.4, false, "diesel4"],
	"policja": [0.5, 0.0, false, "v8"],
	"karetka": [0.3, 0.0, false, "diesel4"],
	"straz": [0.2, 0.0, true, "diesel6"],
	"smieciarka": [0.3, 0.0, true, "diesel6"],
	"maluch": [1.2, 1.4, false, "i3"],
	"kamper": [0.7, 0.9, false, "boxer4"],
	"elektryk": [0.6, 0.6, false, "i4_sport"],
	"hotrod": [0.4, 0.4, false, "v8_muscle"],
	"limuzyna": [0.3, 0.0, false, "v8"],
	"szkolny": [0.4, 0.0, true, "diesel6"],
	"lodziarnia": [0.4, 0.0, true, "diesel4"],
	"rajdowka": [0.5, 0.5, false, "turbo6"],
}

## 16 lakierów aut cywilnych.
const PALETTE: Array[Color] = [
	Color("e9e6dc"),  # biel perłowa
	Color("a9afb5"),  # srebrny
	Color("565c64"),  # grafit
	Color("1f2126"),  # czarny
	Color("c4231f"),  # czerwony
	Color("6d1a2a"),  # bordo
	Color("e8641b"),  # pomarańczowy
	Color("f0b51e"),  # żółty
	Color("a5bf2e"),  # limonka
	Color("2c6e3f"),  # zieleń butelkowa
	Color("7cc4a4"),  # mięta
	Color("1d9a9c"),  # turkus
	Color("68aedb"),  # błękit
	Color("2350a8"),  # granat
	Color("6b3a93"),  # fiolet
	Color("e77fa5"),  # róż
]

## Jak auto nazywa się przy kradzieży (HUD).
const LABELS: Dictionary = {
	"sedan": "\"Flat Broke\" sedan", "kombi": "station wagon with wood paneling", "hatchback": "hot hatch with ambitions", "garbus": "wind-up bug", "suv": "school run SUV",
	"terenowka": "off-roader on medication", "coupe": "midlife crisis coupe", "supersport": "Testosterona V12", "muscle": "post-divorce muscle car",
	"pickup": "pickup on a payment plan", "minivan": "minivan, five kids", "kabriolet": "convertible with a life preserver", "gruz": "beater, runs", "dostawczak": "plumber's van",
	"taxi": "\"Scenic Route\" taxi", "maluch": "pizza car", "kamper": "peace bus", "elektryk": "steel triangle", "hotrod": "grandpa's hot rod", "rajdowka": "rally car, no co-driver",
}

static var _material: ShaderMaterial


static func names() -> Array:
	return CARS.keys()


static func label(index: int) -> String:
	return String(LABELS.get(names()[index], names()[index])) if index >= 0 and index < CARS.size() else "auto"


static func is_police(scene: PackedScene) -> bool:
	return scene != null and scene.resource_path == DIR % "policja"


static func load_scene(car_name: String) -> PackedScene:
	return load(DIR % car_name) as PackedScene


## Wspólny materiał floty na wszystkich siatkach + lakier (indeks PALETTE) tego egzemplarza.
static func apply_paint(visual: Node, paint: int, lights: bool = true) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load(SHADER)
	for mi: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _material
		if not String(mi.name).begins_with("wheel"):
			mi.set_instance_shader_parameter("paint", PALETTE[posmod(paint, PALETTE.size())])
			mi.set_instance_shader_parameter("lights", (Night.CAR_LAMPS if Night.active else 1.0) if lights else 0.0)


## Losowanie z wagami z kolumny `column` CARS (0 = ulica, 1 = parking). Zwraca indeks w names().
static func pick(rng: RandomNumberGenerator, column: int) -> int:
	var total: float = 0.0
	for entry: Array in CARS.values():
		total += entry[column]
	var r: float = rng.randf() * total
	var i: int = 0
	for entry: Array in CARS.values():
		r -= entry[column]
		if r < 0.0:
			return i
		i += 1
	return 0
