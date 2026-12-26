extends Node3D
## Willa: skok z trampoliny ląduje w basenie i dostaje noty, transmisja reaguje na zniszczenia, krzak chodzi tylko, gdy nikt nie patrzy,
## robot trzyma się swojego pokoju, a goście stoją na miejscach.
## godot --headless --path . --fixed-fps 60 res://tools/preview/villa_check.tscn

var bad: int = 0
var cam: Camera3D


func _ready() -> void:
	cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.0, 2.2, -1.0)
	cam.current = true
	var house := (load("res://scenes/houses/willa.tscn") as PackedScene).instantiate() as JobHouse
	add_child(house)
	house.spawn_items({"id": "test", "items": []})
	await _wait(0.5)
	for who: String in ["Maz", "GoscJacuzzi"]:   # influencerka jest klientką (influ_check)
		var g := house.get_node("Shell/" + who) as HouseGuest
		_ok(g != null and g._anim != null and g._anim.is_playing(), "%s jest (%s)" % [who, g.who])

	# transmisja
	var live := house.get_node("Shell/Transmisja") as LiveStream
	var lamp := Grabbable.new()
	lamp.model = load(ItemCatalog.model_path("lampa_stojaca"))
	lamp.value = 100.0
	add_child(lamp)
	lamp.global_position = Vector3(30, 1, 30)
	lamp.freeze = true
	await _wait(1.0)
	var before: float = live.viewers
	lamp.value = 60.0
	await _wait(0.6)
	_ok(live.viewers > before + 300.0, "zniszczenia przyciągają widzów (%d -> %d)" % [before, live.viewers])
	get_tree().call_group("live", "react", "toy")
	_ok(live._rows.size() == live.LINES and live._chat.text != "", "czat się przewija")

	# robot
	var robot := house.get_node("Shell/Robot") as RoboVacuum
	var home: Vector3 = robot._home          # środek prostokąta; robot jeździ już od startu
	var path: float = 0.0
	var last: Vector3 = robot.position
	var far: float = 0.0
	for i in 60 * 14:
		await get_tree().physics_frame
		path += last.distance_to(robot.position)
		last = robot.position
		far = maxf(far, maxf(absf(last.x - home.x) - robot.area.x, absf(last.z - home.z) - robot.area.y))
	_ok(path > 1.0 and far < 0.15, "robot jeździ (%.1f m) i nie wyjeżdża za swój prostokąt" % path)

	# krzak
	var fan := house.get_node("Shell/Fan") as FanBush
	fan.at = 0
	fan.position = fan.spots[0]
	var spot: int = fan.at
	fan._wait = 0.0
	cam.global_position = fan.global_position + Vector3(0, 1.2, -4.0)
	cam.look_at(fan.global_position + Vector3.UP * 0.6)
	await _wait(3.0)
	_ok(fan.at == spot, "krzak stoi, kiedy się na niego patrzy")
	cam.look_at(cam.global_position + Vector3(0, 0, -5))
	await _wait(3.0)
	_ok(fan.at != spot, "krzak zmienia miejsce za plecami (%d -> %d)" % [spot, fan.at])

	# trampolina
	var board := house.get_node("Shell/Trampolina") as DivingBoard
	cam.global_position = Vector3(6, 3, 6)
	var p := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	p.name = "1"
	add_child(p)
	for flop: bool in [false, true]:
		p._down_timer = 0.0
		p.velocity = Vector3.ZERO
		p.global_position = board.to_global(Vector3(2.15, board.top + 0.05, 0))
		await _wait(0.5)
		var bend: float = board._bend
		p.velocity.y = p.jump_velocity
		var top: float = 0.0
		for i in 60 * 5:
			await get_tree().physics_frame
			top = maxf(top, p.global_position.y)
			if board.diving and not p.is_down():
				p.velocity.x = 1.6                 # gracz trzyma "do przodu"
			if flop and i == 30:
				p.knock_down(Vector3.UP * 0.5, 2.0, -1.0, true)
			if not board.diving and i > 40:
				break
		_ok(bend > 0.04 and board._boards[0].text != "-.-", "skok%s: ugięcie %.2f m, szczyt %.1f m, noty %s" % [" na brzuch" if flop else "", bend, top, ", ".join(board._boards.map(func(l: Label3D) -> String: return l.text))])
		if not flop:
			_ok(not p.is_down(), "woda ratuje nogi")
		await _wait(3.5)
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _ok(fine: bool, what: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + what)
	bad += 0 if fine else 1


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
