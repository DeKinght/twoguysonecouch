extends Node
## Goście kasyna: cztery minuty życia. Każdy ma się ruszyć, nikt nie może utknąć, ktoś ma skorzystać ze schodów. Grają za swoje (pula ekipy stoi),
## w różne gry, komentują, odpowiadają na E i zwalniają automat, gdy siada przy nim gracz.
## godot --headless --fixed-fps 60 --path . res://tools/preview/casino_guest_check.tscn

const TIME: float = 240.0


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
	var games: Dictionary = {}
	var house: CasinoHouse = decor.house
	var pool: int = house.bank.pool
	var lines: Dictionary = {}
	for key: String in house.games:
		house.games[key].npc_done.connect(func(_who: int, amount: int, won: int) -> void:
			var q: Array = games.get(house.games[key].id, [0, 0, 0])
			games[house.games[key].id] = [q[0] + 1, q[1] + amount, q[2] + won])
	for g: CasinoGuest in decor.guests:                    # wszyscy umieją odpowiedzieć
		p.global_position = g.global_position + Vector3(0.6, 0.1, 0.6)
		g.chat_rest = 0.0
		decor.talk(g)
		await get_tree().process_frame
		if g.chat == null or g.chat._text.text == "" or g.chat.who == String(g.name) and not CasinoLines.PEOPLE.has(String(g.name)):
			print("BŁĄD nic nie mówi: %s" % g.name)
			lines["brak"] = 1
	p.global_position = Vector3(0.2, 0.2, 0.9)
	var yielded: int = 0                                   # 0 = jeszcze nie próbowałem, 1 = usiadłem, 2 = ustąpił
	var asked: CasinoGuest = null
	var t: float = 0.0
	while t < TIME:
		await get_tree().process_frame
		var d: float = get_process_delta_time()
		t += d
		for g: CasinoGuest in decor.guests:
			if g.chat != null and not g.chat.is_done():
				lines[g.chat._text.text] = true
		if yielded == 0 and t > 60.0:
			for g: CasinoGuest in walk:
				var key: String = CasinoDecor.PLAY_AT.get(g.spot, "")
				if key.begins_with("bandyta") and not g.walking() and yielded == 0:
					house.games[key]._asked = 0.0
					house.games[key].join(0)
					yielded = 1
					asked = g
		elif yielded == 1 and asked.walking():
			yielded = 2
			p.minigame.leave()
			p.global_position = Vector3(0.2, 0.2, 0.9)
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
	for id: String in games:
		print("     %-9s rund %3d, postawili %5d zł, wygrali %5d zł" % [id, games[id][0], games[id][1], games[id][2]])
	for q: Array in [["grają w co najmniej 4 gry", games.size() >= 4], ["pula ekipy bez zmian", house.bank.pool == pool], ["usłyszane różne kwestie: %d" % lines.size(), lines.size() > 25 and not lines.has("brak")], ["ustąpił miejsca przy automacie", yielded == 2]]:
		print(("ok   " if q[1] else "BŁĄD ") + q[0])
		bad += int(not q[1])
	print("GOŚCIE: %d błędów, %d osób na schodach, najbliżej gracza %.2f m" % [bad + int(climbed == 0), climbed, near])
	get_tree().quit(1 if bad > 0 or climbed == 0 else 0)
