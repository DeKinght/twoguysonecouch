extends Node
## Goście kasyna: trzy minuty spaceru. Każdy ma się ruszyć, nikt nie może utknąć ani wejść w ścianę, a ktoś ma skorzystać ze schodów.
## godot --headless --fixed-fps 60 --path . res://tools/preview/casino_guest_check.tscn

const TIME: float = 180.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	TestCompany.open()
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	while get_tree().current_scene == null or Net.players.is_empty():
		await get_tree().process_frame
	var decor: CasinoDecor = get_tree().current_scene.house.get_node("Wystroj")
	var walk: Array = decor.guests.filter(func(g: CasinoGuest) -> bool: return g.walks)
	var p: Player = Net.get_player(1)
	p.global_position = Vector3(0.2, 0.2, 0.9)          # gracz stoi na środku parteru: mają go omijać
	var far: Dictionary = {}
	var last: Dictionary = {}
	var floors: Dictionary = {}
	var stuck: Dictionary = {}
	var worst: Dictionary = {}
	var near: float = 9.0
	var visits: int = 0
	for g: CasinoGuest in walk:
		far[g] = 0.0
		last[g] = g.position
		floors[g] = {}
		stuck[g] = 0.0
		worst[g] = 0.0
	var t: float = 0.0
	while t < TIME:
		await get_tree().process_frame
		var d: float = get_process_delta_time()
		t += d
		for g: CasinoGuest in walk:
			var step: float = g.position.distance_to(last[g])
			far[g] += step
			last[g] = g.position
			floors[g][CasinoDecor._level(g.position.y)] = true
			stuck[g] = stuck[g] + d if g.walking() and step < 0.001 else 0.0
			worst[g] = maxf(worst[g], stuck[g])
			if g.walking():
				near = minf(near, Vector2(g.position.x - p.global_position.x, g.position.z - p.global_position.z).length() if absf(g.position.y - p.global_position.y) < 1.0 else 9.0)
	var bad: int = 0
	var climbed: int = 0
	for g: CasinoGuest in walk:
		climbed += int(floors[g].size() > 1)
		var ok: bool = far[g] > 3.0 and worst[g] < 5.0
		bad += int(not ok)
		print("%s %-10s przeszedł %5.1f m, pięter %d, najdłużej czekał %.1f s" % ["ok  " if ok else "BŁĄD", g.name, far[g], floors[g].size(), worst[g]])
	if near < 0.45:
		bad += 1
		print("BŁĄD ktoś przeszedł przez gracza")
	print("GOŚCIE: %d błędów, %d osób na schodach, najbliżej gracza %.2f m" % [bad + int(climbed == 0), climbed, near])
	get_tree().quit(1 if bad > 0 or climbed == 0 else 0)
