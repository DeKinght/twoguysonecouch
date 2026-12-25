extends Node3D
## Siłownia: siłomierz (słabo / mocno / dzwonek, krążek wraca), bieżnia ciągnie do tyłu i przyspiesza, turbo dokłada, stali bywalcy są na miejscach.
## godot --headless --path . --fixed-fps 60 res://tools/preview/gym_check.tscn

var bad: int = 0


func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.5, 3.5, 0.0)
	cam.current = true
	var house := (load("res://scenes/houses/silownia.tscn") as PackedScene).instantiate() as JobHouse
	add_child(house)
	house.spawn_items({"id": "test", "items": []})
	await _wait(0.5)
	var hit := house.get_node("Shell/Silomierz") as StrengthTester
	var most: float = 0.0
	var least: float = 1.0
	for i in 150:
		await get_tree().physics_frame
		most = maxf(most, hit.power())
		least = minf(least, hit.power())
	_ok(most > 0.98 and least < 0.02, "pasek mocy chodzi od dołu do góry (%.2f..%.2f)" % [least, most])
	for force: float in [0.3, 0.7, 1.0]:
		hit._server_hit(1, force)
		var top: float = 0.0
		for i in 180:
			await get_tree().physics_frame
			top = maxf(top, hit._puck.position.y)
		var want: float = lerpf(hit.LOW, hit.HIGH, force) if force < hit.BELL else hit.HIGH + 0.52
		_ok(absf(top - want) < 0.05 and absf(hit._puck.position.y - hit.REST) < 0.02, "moc %.1f: krążek na %.2f m i z powrotem, wynik %s" % [force, top, hit._score.text])
		await _wait(0.3)
	_ok(hit.best == 999 and hit.interact_text() != "", "dzwonek = 999, można bić dalej")
	var mill := house.get_node("Shell/BiezniaTurbo") as TreadmillTurbo
	_ok(is_equal_approx(mill.speed, mill.IDLE), "pusty pas ledwo się rusza")
	var p := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	p.name = "1"
	add_child(p)
	p.global_position = mill.to_global(Vector3(0, 0.2, 0.3))
	await _wait(0.4)
	var from: float = mill.to_local(p.global_position).z
	await _wait(0.4)
	var moved: float = from - mill.to_local(p.global_position).z
	_ok(moved > 0.35 and moved < 0.9, "stojącego wywozi do tyłu (%.2f m w 0,4 s)" % moved)
	mill.speed = 5.0
	p.global_position = mill.to_global(Vector3(0, 0.2, 0.3))
	mill.time = 2.0
	var fell: bool = false
	for i in 120:
		await get_tree().physics_frame
		fell = fell or p.is_down()
	_ok(fell, "rozpędzona bieżnia zrzuca")
	p.queue_free()
	await _wait(3.0)
	_ok(absf(mill.speed - mill.IDLE) < 0.01, "sama zwalnia (%.1f)" % mill.speed)
	get_tree().call_group("treadmill", "turbo")
	_ok(mill.speed > mill.IDLE + 1.0, "TURBO przyspiesza")
	for toy: HouseToy in house.get_node("Shell").find_children("*", "HouseToy", false, false):
		if toy.kind == "szef_boks":
			toy.interact()
			var lean: float = 0.0
			var low: float = 1.0
			for i in 60:
				await get_tree().physics_frame
				lean = maxf(lean, toy._visual.basis.y.angle_to(Vector3.UP))
				low = minf(low, (toy._visual.transform * Vector3(0, toy.ROUND, 0)).y)
			await _wait(3.2)
			_ok(lean > 0.25 and absf(low - toy.ROUND) < 0.01 and toy._visual.basis.y.angle_to(Vector3.UP) < 0.02, "szef się kiwa (%.2f rad) i wstaje" % lean)
	for who: String in ["Biegacz", "Wanda", "Sauna"]:
		var g := house.get_node("Shell/" + who) as GymGuest
		_ok(g != null and g._anim != null and g._anim.is_playing(), "%s jest i się rusza (%s, %s)" % [who, g.who, g._anim.current_animation])
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _ok(fine: bool, what: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + what)
	bad += 0 if fine else 1


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
