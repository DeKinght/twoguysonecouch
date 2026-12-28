class_name DecorCatalog
extends RefCounted
## Lista gotowych dekoracji (sceny z Decor w scenes/props/decor/).

const DIR: String = "res://scenes/props/decor/"

const ALL: Array[String] = [
	"tool_hammer", "tool_wrench", "tool_screwdriver", "tool_drill", "tool_tape_measure", "tool_saw",
	"paint_can_red", "paint_can_blue", "paint_can_white",
	"plant_succulent", "plant_cactus", "plant_fern", "plant_monstera", "flowers_vase",
	"wall_shelf",
	"duck_rubber", "globe", "trophy", "mug", "alarm_clock", "lava_lamp", "garden_gnome", "bowling_pin",
	"snow_globe", "piggy_bank", "book_stack", "pizza_boxes", "traffic_cone", "hard_hat", "dumbbell",
	"rubik_cube", "photo_frame", "disco_ball", "thermos",
]

## Drobiazgi, które mieszczą się na półkach regałów nawet w skali 200 % (bez lampy lava,
## krasnala i kręgla - za wysokie) - losowane między kartony.
const SHELF_TRINKETS: Array[String] = [
	"duck_rubber", "globe", "trophy", "mug", "alarm_clock",
	"snow_globe", "piggy_bank", "book_stack", "rubik_cube", "photo_frame", "thermos",
	"plant_succulent", "plant_cactus", "paint_can_red", "paint_can_blue", "hard_hat", "tool_drill",
]


## Nazwa w HUD i masa [kg] przy skali 100% (większe egzemplarze są cięższe).
const INFO: Dictionary = {
	"tool_hammer": ["Hammer", 1.0], "tool_wrench": ["Wrench", 0.6], "tool_screwdriver": ["Screwdriver", 0.2],
	"tool_drill": ["Drill", 1.8], "tool_tape_measure": ["Tape Measure", 0.3], "tool_saw": ["Saw", 0.8],
	"paint_can_red": ["Paint Can", 3.0], "paint_can_blue": ["Paint Can", 3.0],
	"paint_can_white": ["Paint Can", 3.0],
	"plant_succulent": ["Succulent", 0.6], "plant_cactus": ["Cactus", 0.7], "plant_fern": ["Fern", 4.0],
	"plant_monstera": ["Monstera", 9.0], "flowers_vase": ["Vase of Flowers", 1.2],
	"wall_shelf": ["Shelf", 4.0],
	"duck_rubber": ["Rubber Duck", 0.1], "globe": ["Globe", 1.2], "trophy": ["Trophy", 1.0],
	"mug": ["Mug", 0.3], "alarm_clock": ["Alarm Clock", 0.4], "lava_lamp": ["Lava Lamp", 1.2],
	"garden_gnome": ["Gnome", 2.5], "bowling_pin": ["Bowling Pin", 1.5], "snow_globe": ["Snow Globe", 0.6],
	"piggy_bank": ["Piggy Bank", 0.8], "book_stack": ["Books", 3.0], "pizza_boxes": ["Pizza Boxes", 0.6],
	"traffic_cone": ["Traffic Cone", 2.0], "hard_hat": ["Hard Hat", 0.4], "dumbbell": ["Dumbbell", 8.0],
	"rubik_cube": ["Puzzle Cube", 0.1], "photo_frame": ["Picture Frame", 0.4],
	"disco_ball": ["Disco Ball", 3.0], "thermos": ["Thermos", 0.8],
}


static func display_name(decor_name: String) -> String:
	return str(INFO.get(decor_name, [decor_name, 1.0])[0])


static func mass(decor_name: String) -> float:
	return float(INFO.get(decor_name, [decor_name, 1.0])[1])


static func path(decor_name: String) -> String:
	return DIR + decor_name + ".tscn"


static func scene(decor_name: String) -> PackedScene:
	return load(path(decor_name)) as PackedScene
