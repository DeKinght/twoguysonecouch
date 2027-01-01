extends Node3D
## Kamerdyner w swoim dworze: jest klientem tylko tam, kłania się, boi ducha, pod prądem wraca mu humor, przy organach łapie się za
## głowę, po obudzeniu prababci ma zwarcie i pada sam, odpada mu dłoń (i po nią idzie), a z nudów zasypia na stojąco.
## godot --headless --path . --fixed-fps 60 res://tools/preview/kamerdyner_check.tscn [-- ziarno [część: 1 | 2]]

var bad: int = 0
var jc: JobClient
var pd: Pedestrian
var act: ButlerAct
var me: Player


func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var world_seed: int = int(a[0]) if a.size() > 0 else 1
	seed(world_seed)
	_only_here()
	var job: Dictionary = JobCatalog.for_crew(JobBoard.get_offer(JobBoard.test_id(world_seed, "stary_dwor")), 1)
	_ok(int(job["client"]["variant"]) == ClientLines.KAMERDYNER and String(job["client"]["name"]).begins_with("Mortimer")
			and job["client"]["trait"] in ["pomocny", "pedant"], "klient dworu: %s" % [job["client"]])
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items)
	jc = JobClient.new()
	jc.name = "Client"
	jc.setup(job, gen.pickup_house, gen.destination_house)
	session.add_child(jc)
	gen.add_child(session)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = gen.pickup_house.global_position + Vector3(0, 60, 0)
	add_child(me)
	me.set_physics_process(false)
	Net.players[1] = me
	await _until(func() -> bool: return jc._ready_host, 30.0)
	pd = jc.ped()
	act = jc.butler
	_ok(pd != null and pd.variant == ClientLines.KAMERDYNER and pd.is_client() and pd.butler != null and act != null, "stoi w dworze (nr %d)" % jc.ped_id)
	if pd == null or act == null:
		get_tree().quit(1)
		return
	_ok(Pedestrian.refs.has(pd.variant), "ma pozy do wstawania")
	Ledger.damage_recorded.connect(func(who: int, what: String, loss: int) -> void: print("     szkoda: %s -%d (gracz %d), klient %s, stan %d" % [what, loss, who, jc.houses[0].to_local(pd.global_position), pd.state]))
	jc.trait_id = "pedant"             # nie nosi rzeczy w trakcie prób
	var ghost := gen.pickup_house.get_node("Shell/Duch") as Haunting
	ghost.set_physics_process(false)   # duch tylko na zawołanie
	await _until(func() -> bool: return act.asleep, 12.0)
	_why()
	_ok(act.asleep and not jc._greeted, "ekipa zastaje go śpiącego na stojąco")
	_come(2.4)
	var woke: float = await _until(func() -> bool: return jc._gesture == "bow", 12.0)
	_ok(jc._greeted and not act.asleep, "budzi się i wita (ukłon: %s, po %.1f s)" % [jc._gesture == "bow", woke])
	var part: int = int(a[1]) if a.size() > 1 else 0
	if part != 2:
		await _bow()
		await _spook()
		await _seance(ghost)
		await _organ()
		await _short(ghost)
	if part != 1:
		await _hand(1)
		await _shoved()
		await _nap()
		await _mad()
	print("zrobił: ", act.done)
	jc._say_t = 0.0
	act.hand = ButlerAct.Hand.ON
	act._wait.clear()
	act.lose_hand(pd, 0.0)
	act.reset()
	_ok(act.hand == ButlerAct.Hand.ON and not pd.butler.hand_off, "przed taksówką dłoń jest na miejscu")
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


## Nie ma go na ulicach, w losowanych zleceniach ani w innych domach.
func _only_here() -> void:
	var seen: int = 0
	for id in range(1, 30000):
		seen += int(Pedestrian.variant_for(id) == ClientLines.KAMERDYNER)
	var rng := RandomNumberGenerator.new()
	for i in 3000:
		seen += int(int(ClientPersona.roll(rng)["variant"]) == ClientLines.KAMERDYNER)
	for i in 100:
		seen += int(Pedestrian.housed(i) == ClientLines.KAMERDYNER)
	_ok(seen == 0, "nie chodzi po ulicach i nie trafia się w zwykłych zleceniach")
	var homes: Array = JobBoard.houses().filter(func(h: Dictionary) -> bool: return "kamerdyner" in (h["client"] as String)).map(func(h: Dictionary) -> String: return String(h["path"]).get_file())
	_ok(homes == ["stary_dwor.tscn"], "jest klientem tylko tu: %s" % [homes])


func _come(far: float) -> void:
	var nav: HouseNav = jc._nav()
	for i in 16:
		var p: Vector3 = pd.global_position + Vector3.FORWARD.rotated(Vector3.UP, pd.rotation.y + i * TAU / 16.0) * far
		var q: Vector3 = nav.closest(p)
		me.global_position = q + Vector3.UP * 0.05
		if jc._flat(p, q) < 0.3 and jc._sees(pd, me):
			return


func _leave() -> void:
	me.global_position = jc.houses[0].global_position + Vector3(0, 60, 0)


## Wolne miejsce na środku pokoju, cisza i wszystko już odpoczęło.
func _calm() -> void:
	_leave()
	await _until(func() -> bool: return pd.is_standing() and act._busy <= 0.0 and act.hand == ButlerAct.Hand.ON, 25.0)
	jc._stop(pd)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var front: Vector3 = jc._nav().closest(jc.houses[0].to_global(Vector3(0, 0.2, -JobHouse.LOT_SIZE.y * 0.5 - 1.5)))
	for i in 200:
		var p: Vector3 = jc._nav().random_point(true)
		var free: bool = jc.houses[0].to_local(p).y < 1.2 and jc._nav().path_length(front, p) < INF and pd.clear_of_items(p)
		for k in 12:
			var from: Vector3 = p + Vector3.UP * 1.0
			free = free and space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0) * 1.6, 1 | 4)).is_empty()
		if free:
			pd.global_position = p
			pd._ground_y = p.y
			pd.goal = p
			break
	act._wait.clear()
	act._awake = 60.0
	jc._say_t = 0.0
	jc._talk_t = 0.0
	jc._idle_left = 99.0
	jc._act_t = 0.0
	jc._set_gesture("")
	await _wait(0.6)
	jc._stop(pd)


func _bow() -> void:
	await _calm()
	jc._greeted = false
	_come(2.6)
	await _until(func() -> bool: return jc._gesture == "bow", 4.0)
	_ok(jc._gesture == "bow" and jc._greeted, "kłania się na powitanie")
	await _wait(2.0)
	var low: float = _head()
	_ok(pd._clip == "Formal_Bow" and low < 0.95, "zgięty w pół (głowa %.2f m nad podłogą)" % low)
	await _wait(3.5)
	_ok(jc._gesture != "bow" and _head() > 0.9, "i się prostuje (%.2f)" % _head())


func _spook() -> void:
	await _calm()
	for i in 20:
		if not act.done.has("spook"):
			act.spook(pd.global_position + Vector3(2, 0, 0))
	_ok(jc._gesture == "scream" and act._busy > 0.0, "wrzeszczy na ducha (%s)" % jc._gesture)
	act._then = ""
	await _wait(1.0)
	_ok(pd._clip == "Zombie_Scream", "klip: %s" % pd._clip)
	await _wait(2.5)
	_ok(jc._gesture != "scream", "i mu przechodzi")


func _seance(ghost: Haunting) -> void:
	await _calm()
	jc._set_mood(50.0)
	ghost.please()
	_ok(jc._gesture == "shock" and jc.mood > 55.0 and jc._hurry_t > 20.0, "seans: prąd, lepszy humor (%.0f) i energia" % jc.mood)
	await _wait(1.0)
	_ok(pd._clip == "Electrocution_Reaction" and pd.butler.live(), "ręce przed siebie, iskrzy")


func _organ() -> void:
	await _calm()
	get_tree().call_group("organ", "play", 0)
	_why()
	_ok(jc._gesture == "headache", "organy: łapie się za głowę (%s)" % jc._gesture)


func _short(ghost: Haunting) -> void:
	await _calm()
	jc._set_mood(40.0)
	var knocked: int = int(jc.tally.get("client_knocked", 0))
	ghost.anger()
	_ok(jc._gesture == "short", "obudzona prababcia: zwarcie (%s)" % jc._gesture)
	var t: float = await _until(func() -> bool: return pd.state == Pedestrian.DOWN, 6.0)
	_ok(pd.state == Pedestrian.DOWN, "pada sam po %.1f s" % t)
	t = await _until(func() -> bool: return pd.is_standing(), 20.0)
	await _wait(0.6)
	_ok(pd.is_standing() and jc._said.any(func(l: String) -> bool: return l in ClientLines.BY_VOICE[18]["short_up"] or "Good morning" in l or "I'm back" in l) and jc.mood >= ButlerAct.REBOOT_MOOD - 1.0 and int(jc.tally.get("client_knocked", 0)) == knocked and not act.own_fall,
			"wstaje po %.1f s bez żalu do ekipy (nastrój %.0f)" % [t, jc.mood])


func _hand(times: int) -> void:
	for i in times:
		await _calm()
		act.lose_hand(pd, 1.0)
		_ok(act.hand == ButlerAct.Hand.LYING and pd.butler.hand_off, "odpada mu dłoń")
		await _wait(0.8)
		var b: Butler = pd.butler
		_ok(b._hand.visible and b._hand.global_position.distance_to(act._hand_at) < 0.2 and b._hand.mesh.surface_get_array_len(0) > 300
				and pd.skeleton.get_bone_pose_scale(b._wrist).x < 0.1, "leży na podłodze %.1f m od niego" % jc._flat(pd.global_position, act._hand_at))
		var t: float = await _until(func() -> bool: return act.hand == ButlerAct.Hand.ON, 20.0)
		await _wait(0.8)
		_ok(not b.hand_off and not b._hand.visible and pd.skeleton.get_bone_pose_scale(b._wrist).x > 0.9, "idzie po nią i przykręca po %.1f s" % t)


func _shoved() -> void:
	await _calm()
	if act.hand != ButlerAct.Hand.ON:      # coś spadło obok i dłoń odpadła już od huku
		act._give_back()
	act._wait.erase("hand")
	var n: int = int(act.done.get("hand", 0))
	for i in 30:
		if int(act.done.get("hand", 0)) == n:
			act.jolt(pd)
	if int(act.done.get("hand", 0)) == n:
		_why()
		var nav: HouseNav = jc._nav()
		for i in 8:
			var want: Vector3 = pd.global_position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 1.5
			var at: Vector3 = nav.closest(want)
			print("     kierunek %d: obok o %.2f m, wyżej o %.2f m, droga %.1f m" % [i, jc._flat(at, want), at.y - pd.global_position.y, nav.path_length(nav.closest(pd.global_position), at)])
	_ok(int(act.done.get("hand", 0)) == n + 1, "od popchnięcia też")
	await _until(func() -> bool: return act.hand == ButlerAct.Hand.ON, 20.0)


func _nap() -> void:
	await _calm()
	act._awake = 0.0
	await _until(func() -> bool: return act.asleep, 14.0)
	await _wait(2.0)
	_why()
	_ok(act.asleep and jc._gesture == "sleep" and pd.butler._nap > 0.9 and not jc._moving, "zasypia na stojąco")
	_come(1.3)
	await _wait(0.6)
	_ok(not act.asleep and jc._gesture != "sleep", "budzi się, gdy ktoś podejdzie")
	await _wait(1.0)


func _mad() -> void:
	await _calm()
	jc._set_mood(28.0)
	jc._hurt(8.0, "")
	_ok(jc._gesture == "short" and act._then == "fall", "wściekły: przepala mu się bezpiecznik (%s)" % jc._gesture)
	await _until(func() -> bool: return pd.state == Pedestrian.DOWN, 6.0)
	await _until(func() -> bool: return pd.is_standing(), 20.0)


func _head() -> float:
	var sk: Skeleton3D = pd.skeleton
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head"))).origin.y - pd.global_position.y


func _until(what: Callable, limit: float) -> float:
	var t: float = 0.0
	while t < limit and not what.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return t


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _ok(fine: bool, what: String) -> void:
	if not fine:
		bad += 1
	print("OK   " if fine else "ŹLE  ", what)


func _why() -> void:
	print("     gest=%s baza=%s mówi=%.1f idzie=%s faza=%d nastrój=%.0f czuwa=%.1f numer=%.1f stan=%d dłoń=%d przerwy=%s ostatnie=%s głowa=%.2f gest pieszego=%s" % [jc._gesture, jc._gest_base, jc._say_t, jc._moving, jc._help_phase, jc.mood, act._awake, act._busy, pd.state, act.hand, act._wait, jc._said.slice(-2), pd.butler._nap, pd.gesture])
