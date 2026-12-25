extends Node3D
## Dom pogrzebowy: goście siedzą na ławach, tablica każe im czuć i sama wraca, trumna uchyla się tylko za plecami, organy i karawan skaczą i stają.
## godot --headless --path . --fixed-fps 60 res://tools/preview/funeral_check.tscn

const CROWD: Array = ["Wdowa", "Kuzyn", "Turysta", "Szwagier", "Sasiadka", "Taksowkarz"]

var bad: int = 0


func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.0, 1.8, 0.8)
	cam.current = true
	cam.look_at(Vector3(-6, 1.4, 0.8))
	var house := (load("res://scenes/houses/dom_pogrzebowy.tscn") as PackedScene).instantiate() as JobHouse
	add_child(house)
	house.spawn_items({"id": "test", "items": []})
	await _wait(1.0)
	var shell := house.get_node("Shell")
	for who: String in CROWD:
		var g := shell.get_node(who) as HouseGuest
		var sk: Skeleton3D = g._model.find_children("*", "Skeleton3D", true, false)[0]
		var pose := sk.find_children("*", "SkeletonModifier3D", false, false)[0] as SitPose
		_ok(pose.reach > 0.06 and absf(g.global_position.y - 0.66) < 0.02, "%s siedzi (%s, kolana %.2f m przed biodrami)" % [who, g.who, pose.reach])

	var sign_ := shell.get_node("Tablica") as CueSign
	var seen: Dictionary = {}
	for i in 5:
		sign_.show_cue(0)
		await _wait(0.8)
		var g := shell.get_node("Wdowa") as HouseGuest
		seen[g._act] = true
		if i == 0:
			_ok(sign_._labels[0].text == CueSign.CUES[sign_.last][0] and g._act == CueSign.CUES[sign_.last][1], "tablica „%s” -> publiczność robi „%s”" % [sign_._labels[0].text, g._act])
	_ok(seen.size() == 5, "pięć różnych reakcji: " + ", ".join(seen.keys()))
	await _wait(CueSign.HOLD + 0.8)
	var w := shell.get_node("Wdowa") as HouseGuest
	_ok(w._act == "" and sign_._labels[0].text == CueSign.IDLE and is_equal_approx(w._model.position.y, w._floor), "po wszystkim wracają do żałoby")

	var box := shell.get_node("Trumna500") as PeekCoffin
	cam.global_position = box.global_position + Vector3(3.0, 1.6, 0.3)
	cam.look_at(box.global_position + Vector3.UP)
	await _wait(5.0)
	_ok(box.angle < 0.02, "wieko zamknięte, kiedy się patrzy")
	cam.look_at(cam.global_position + Vector3(5, 0, 0))
	await _wait(4.0)
	_ok(box.angle > 0.25, "za plecami uchyla się (%.2f rad)" % box.angle)
	var before: int = box.slams
	cam.look_at(box.global_position + Vector3.UP)
	await _wait(0.1)
	_ok(box.slams == before + 1 and box.angle < 0.05, "przyłapane zatrzaskuje się")
	box.interact()
	await _wait(1.6)
	_ok(box.angle > 1.5, "[użyj] otwiera na oścież (%.2f rad)" % box.angle)
	await _wait(4.0)
	_ok(box.angle < 0.1, "i samo się zamyka")

	var pipes := shell.get_node("Piszczalki") as PipeOrgan
	pipes.play(0)
	var top: float = 0.0
	for i in 200:
		await get_tree().physics_frame
		for p: Node3D in pipes._pipes:
			top = maxf(top, p.position.y)
	await _wait(4.5)
	_ok(top > 0.08 and pipes._pipes.all(func(p: Node3D) -> bool: return absf(p.position.y) < 0.001), "piszczałki podskakują (%.2f m) i wracają" % top)
	var car := shell.get_node("Karawan") as Hearse
	car.bounce(0)
	var up: float = 0.0
	for i in 200:
		await get_tree().physics_frame
		up = maxf(up, car._body.position.y)
	await _wait(2.0)
	_ok(up > 0.1 and car._body.position == Vector3.ZERO, "karawan skacze (%.2f m) i staje na kołach" % up)
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _ok(fine: bool, what: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + what)
	bad += 0 if fine else 1


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
