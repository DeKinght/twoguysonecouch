extends Node3D
## Siłownia: sztanga, hantel i piłka staczają się po schodach same, kettlebell zostaje; na płaskim nic nie ucieka.
## godot --headless --path . --fixed-fps 60 res://tools/preview/roll_check.tscn

const TOP := Vector3(0.0, 3.2, 3.0)  # krawędź podestu nad schodami

var house: JobHouse
var bad: int = 0


func _ready() -> void:
	house = load("res://scenes/houses/silownia.tscn").instantiate()
	house.use_layout(0)
	add_child(house)
	for kind: String in ["m_sztanga", "m_hantel", "m_pilka", "m_kettlebell"]:
		await _try(kind)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _try(kind: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var item := Grabbable.new()
	var roll: Dictionary = ItemCatalog.roll_item(kind, rng)
	item.model = load(ItemCatalog.model_path(roll["model"]))
	item.model_scale = ItemCatalog.model_scale(roll["model"])
	item.mass = roll["mass"]
	item.value = roll["value"]
	item.roller = ItemCatalog.flag(kind, "roller")
	add_child(item)
	item.global_position = Vector3(2.8, 0.7, 0.2)
	await _wait(3.0)
	var at: Vector3 = item.global_position
	await _wait(2.0)
	_check("%s %.0f kg na płaskim stoi (%.3f m)" % [kind, item.mass, at.distance_to(item.global_position)],
			at.distance_to(item.global_position) < 0.03)
	item.global_transform = Transform3D(Basis.IDENTITY, TOP)
	item.linear_velocity = Vector3(0, 0, -1.0)
	item.sleeping = false
	var fastest: float = 0.0
	var steps: int = 0
	while steps < 60 * 6 and item.global_position.y > 0.9:
		await get_tree().physics_frame
		fastest = maxf(fastest, item.linear_velocity.length())
		steps += 1
	var down: bool = item.global_position.y < 0.9
	_check("%s ze schodów: %s (%.1f s, %.1f m/s, y %.2f)" % [kind, "na dole" if down else "został", steps / 60.0, fastest,
			item.global_position.y], down == item.roller)
	item.queue_free()
	await _wait(0.1)


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
