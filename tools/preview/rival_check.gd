extends Node
## Czy ekipa konkurencji radzi sobie w mieście ze wzgórzami: podjeżdża pod dom klienta, wysiada, wynosi i odjeżdża.
## godot --headless --path . --fixed-fps 60 res://tools/preview/rival_check.tscn -- <ziarno> [ziarno...]

const NAMES: Array[String] = ["OFF", "WAIT", "DRIVE", "OPEN", "WORK", "BOARD", "ESCAPE"]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var bad: int = 0
	for a: String in OS.get_cmdline_user_args():
		bad += await _one(int(a))
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(mini(bad, 100))


func _one(world_seed: int) -> int:
	Ledger.reset()
	RivalCrew.force_firm = world_seed % RivalCatalog.RIVALS.size()
	RivalCrew.force_delay = 3.0
	var job: Dictionary = {}
	for offer: Dictionary in JobBoard.generate(world_seed):
		if not offer["scrap"]:
			job = JobCatalog.for_crew(offer, 2)
			break
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	get_tree().current_scene.add_child(gen)
	gen.generate(world_seed)
	var house: JobHouse = gen.pickup_house
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	player.name = "1"
	gen.add_child(player)
	Net.players[1] = player
	player.global_position = gen.on_ground(house.to_global(Vector3(7.0, 0.0, float(house.get_meta("street_z", -4.5)) - 1.0)) * Vector3(1, 0, 1)) + Vector3.UP * 0.3
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items, gen.second_house)
	var rivals := RivalCrew.new()
	rivals.name = "Rivals"
	rivals.setup(house)
	session.add_child(rivals)
	gen.add_child(session)
	var bad: int = 0
	var seen: Dictionary = {}
	var phase: int = -1
	var most: int = 0
	var crew: RivalCrew = null
	var t: float = 0.0
	while t < 330.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		crew = session.rivals()
		if crew == null:
			continue
		if crew.phase != phase:
			phase = crew.phase
			seen[phase] = t
			var v: RivalVan = crew.van()
			var info: String = ""
			if v != null:
				var up: float = v.global_position.y - gen.ground_y(v.global_position)
				var foot: Vector3 = v.ramp_foot()
				info = " | bus nad ziemią %.2f m, wysokość ulicy %.1f, dom %.1f, przechył %.0f°, płasko: %s" % [up, gen.ground_y(foot), house.global_position.y,
						rad_to_deg(v.global_basis.y.angle_to(Vector3.UP)), gen.terrain.is_flat(crew._module_at(v.global_position))]
				if absf(up) > 0.6:
					bad += 1
					info += "  ŹLE: bus nie stoi na ulicy"
			print("  %5.1f s  %s%s" % [t, NAMES[phase], info])
			if phase == RivalCrew.OFF and seen.size() > 1:
				break
		most = maxi(most, crew.links.size())
	if not seen.has(RivalCrew.WORK):
		bad += 1
	if most == 0:
		bad += 1
	print("ziarno %d (%s, dom na %.1f m): wzięli %d rzeczy  %s" % [world_seed, job["title"], house.global_position.y, most, "OK" if bad == 0 else "ŹLE"])
	Net.players.erase(1)
	gen.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return bad
