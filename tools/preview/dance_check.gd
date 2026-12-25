extends Node3D
## Klub: parkiet liczy combo i zeruje je po czasie, co dziesiąty punkt leci "drop", goście stoją na miejscach, a kanapa z rodeo wraca na miejsce.
## godot --headless --path . --fixed-fps 60 res://tools/preview/dance_check.tscn

var bad: int = 0


func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(1.5, 1.7, -1.5)
	cam.current = true
	var house := (load("res://scenes/houses/klub.tscn") as PackedScene).instantiate() as JobHouse
	add_child(house)
	house.spawn_items({"id": "test", "items": []})
	var dancer := Node3D.new()
	add_child(dancer)
	dancer.position = Vector3(20, 0, 20)
	dancer.add_to_group("players")
	await _wait(0.5)
	var floor_ := house.get_node("Shell/Parkiet") as DanceFloor
	_ok(floor_.combo == 0, "na starcie combo 0")
	for i in 10:
		dancer.global_position = _gold(floor_)
		await _wait(0.1)
	_ok(floor_.combo == 10, "dziesięć złotych płyt = combo 10 (jest %d)" % floor_.combo)
	var lights := house.get_node("Shell/Swiatla") as DiscoLights
	_ok(lights._drop > 0.0, "dziesiąty punkt włącza stroboskop")
	dancer.position = Vector3(20, 0, 20)
	await _wait(DanceFloor.BEATS * 60.0 / DiscoLights.BPM + 0.5)
	_ok(floor_.combo == 0 and floor_.best == 10, "po przerwie combo wraca do 0, rekord zostaje")
	_ok(floor_.tile_at(floor_.global_position + Vector3(0.1, 1.5, 0.1)) == -1, "kto leci nad parkietem, nie tańczy")
	for who: String in ["Bramkarz", "Didzej", "Mark"]:
		var g := house.get_node("Shell/" + who) as ClubGuest
		_ok(g != null and g._anim != null and g._anim.is_playing(), "%s jest i się rusza (%s)" % [who, g.who if g != null else "?"])
	_ok(not house.get_node("Shell/Didzej").find_children("*", "BoneAttachment3D", true, false).is_empty(), "didżej ma słuchawki")
	for toy: HouseToy in house.get_node("Shell").find_children("*", "HouseToy", false, false):
		if toy.kind in ["rodeo", "didzej", "dymiarka"]:
			toy.interact()
	await _wait(1.0)
	var couch: HouseToy = null
	for toy: HouseToy in house.get_node("Shell").find_children("*", "HouseToy", false, false):
		if toy.kind == "rodeo":
			couch = toy
	var peak: float = 0.0
	for i in 30:
		await get_tree().physics_frame
		peak = maxf(peak, couch._visual.rotation.length())
	_ok(peak > 0.2, "kanapa wierzga (%.2f rad)" % peak)
	await _wait(5.5)
	_ok(couch._visual.rotation.length() < 0.02 and absf(couch._visual.position.y) < 0.01, "kanapa wraca na miejsce")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _gold(f: DanceFloor) -> Vector3:
	var i: int = f._gold
	return f.to_global(Vector3(((i % DanceFloor.COLS) + 0.5) / DanceFloor.COLS * f.size.x - f.size.x * 0.5, 0.0, (float(i / DanceFloor.COLS) + 0.5) / DanceFloor.ROWS * f.size.y - f.size.y * 0.5))


func _ok(fine: bool, what: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + what)
	bad += 0 if fine else 1


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
