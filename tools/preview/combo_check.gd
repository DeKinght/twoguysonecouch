extends "res://tools/preview/gear_check.gd"
## Dwa efekty naraz na jednej rzeczy (folia, taśma, wózek, deska, klej, rakieta, hak, trzymanie) x zdarzenie. Potem nic nie może wisieć,
## druga rzecz ma się dać podnieść, a gracz normalnie chodzić.
## godot --headless --path . --fixed-fps 60 res://tools/preview/combo_check.tscn [-- <pierwszy efekt>...]

const EFFECTS: Array[String] = ["folia", "tasma", "wozek", "deska", "klej", "rakieta", "hak", "trzyma"]
const EVENTS: Array[String] = ["nic", "zniszczenie", "kradzież", "zniszczenie drugiej", "koniec zlecenia", "gleba"]


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160, 1, 160)
	cs.shape = box
	floor_body.add_child(cs)
	add_child(floor_body)
	floor_body.global_position = Vector3(0, Y - 0.5, 0)
	gear = GearWorld.new()
	gear.name = "Gear"
	add_child(gear)
	me = _player(1)
	await _wait(0.5)
	Ledger.reset()
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for i in EFFECTS.size():
		if not only.is_empty() and not EFFECTS[i] in only:
			continue
		for j in range(i + 1, EFFECTS.size()):
			if EFFECTS[i] == "wozek" and EFFECTS[j] == "deska":
				continue      # gra na to nie pozwala (GearWorld.wheels_blocker)
			for e: String in EVENTS:
				await _one(EFFECTS[i], EFFECTS[j], e)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(mini(bad, 1))


func _one(a: String, b: String, event: String) -> void:
	await _reset()
	_clear()
	await _wait(0.1)
	var nodes: int = gear.get_child_count()
	var it: Grabbable = _thing(Vector3(0.6, 0.8, 0.6), 12.0, Vector3(0, Y + 0.41, -1.5), 500.0)
	var other: Grabbable = _thing(Vector3(0.5, 0.5, 0.5), 6.0, Vector3(0.62, Y + 0.26, -1.5), 300.0)
	await _wait(0.3)
	await _put(a, it, other)
	await _put(b, it, other)
	await _wait(0.3)
	match event:
		"zniszczenie":
			it._server_destroy()
		"kradzież":
			it._server_destroy(false)
		"zniszczenie drugiej":
			other._server_destroy()
		"koniec zlecenia":
			gear.server_cleanup(func(_p: Vector3) -> bool: return false)
		"gleba":
			me.request_knockdown(Vector3(0.5, 1.0, 1.0), 1.0)
	var top: float = 0.0
	for i in 150:
		await get_tree().physics_frame
		for g: Variant in [it, other]:
			if is_instance_valid(g):
				top = maxf(top, (g as Grabbable).linear_velocity.length())
	Input.action_release("grab")
	Input.action_release("throw")
	GearState.skew += 25.0       # klej wysechł, rakieta dopalona
	await _wait(1.0)
	var why: PackedStringArray = []
	if top > 14.0:
		why.append("wystrzeliło %.0f m/s" % top)
	for g: Variant in [it, other]:
		if not is_instance_valid(g):
			continue
		var x := g as Grabbable
		var who: String = "pierwsza" if x == it else "druga"
		if x._destroyed:
			continue
		if not x.global_position.is_finite() or x.global_position.y < Y - 0.2 or x.global_position.y > Y + 3.0:
			why.append("%s na wysokości %.1f" % [who, x.global_position.y - Y])
		if x.freeze:
			why.append(who + " zamrożona")
		if x.gear != null and x.gear.partner == null and (x.gear._tape != null or x.gear._joint != null) and not x.gear.shut:
			why.append(who + ": wisi taśma")
		if x.gear != null and x.gear.partner != null and x.gear.partner._destroyed:
			why.append(who + ": sklejona z niczym")
		if x.holder_count != x.holders.size() or not x.holders.is_empty() and not me.grabber.is_holding():
			why.append(who + ": trzyma ją duch")
		if x.gear != null and x.gear.partner != null:
			gear.server_tear(x)
	if not gear._hooks.is_empty() and event != "nic" and event != "zniszczenie drugiej":
		why.append("hak dalej zaczepiony")
	if gear._ropes.size() != gear._hooks.size():
		why.append("lina bez haka")
	for id: String in ["wozek", "deska"]:
		var on: int = 0
		for s: Node in get_tree().get_nodes_in_group("gear_state"):
			on += 1 if (s as GearState).wheels == id and not (s as GearState).item._destroyed else 0
		if id in [a, b] and event != "koniec zlecenia" and _count(id) + on != 1:
			why.append("%s: sztuk %d" % [id, _count(id) + on])
	await _reset()
	_clear()
	gear._unhook(1)
	# Co zostało, ma się dać wziąć do ręki.
	for g: Variant in [it, other]:
		if not is_instance_valid(g) or (g as Grabbable)._destroyed:
			continue
		var x := g as Grabbable
		if x.gear != null and x.gear.wheels != "":
			gear.tell("wheels", [x.get_path(), ""])
		me.global_position = Vector3(x.global_position.x, Y + 0.05, x.global_position.z + 1.3)
		await _wait(0.15)
		await _look(x.global_position)
		me.grabber._begin_grab(x, x.global_position)
		Input.action_press("grab")
		await _look(x.global_position * Vector3(1, 0, 1) + Vector3.UP * (Y + 1.5))      # wzrok w górę = rzecz w górę
		await _wait(0.7)
		if me.grabber.held != x or x.global_position.y < Y + x.size.y * 0.5 + 0.1:
			why.append("%s nie daje się podnieść (y %.2f)" % ["pierwsza" if x == it else "druga", x.global_position.y - Y])
		Input.action_release("grab")
		await _wait(0.2)
	for g: Variant in [it, other]:
		if is_instance_valid(g):
			(g as Node).queue_free()
	await _reset()
	await _wait(0.3)
	if gear.get_child_count() > nodes + 2:
		why.append("zostało %d węzłów" % (gear.get_child_count() - nodes))
	if me.is_down() or not me.visible or me.collision.disabled:
		why.append("gracz popsuty")
	_check("%s + %s + %s%s" % [a, b, event, "" if why.is_empty() else ": " + ", ".join(why)], why.is_empty())


func _put(what: String, it: Grabbable, other: Grabbable) -> void:
	match what:
		"folia":
			gear.tell("foil", [it.get_path(), GearState.FOIL_HITS, true])
		"tasma":
			gear.tell("tape", [it.get_path(), other.get_path()])
		"wozek", "deska":
			gear.tell("wheels", [it.get_path(), what])
		"klej":
			gear.tell("glue", [it.get_path()])
		"rakieta":
			gear.tell("rocket", [it.get_path(), Vector3(0, 0, -1)])
		"hak":
			await _give("hak")
			await _look(it.global_position)
			var from: Vector3 = me.camera.global_position
			gear.request("use", [{"from": from, "pos": it.global_position, "dir": (it.global_position - from).normalized()}])
			gear.request("reel", [1.0])
		"trzyma":
			await _look(it.global_position)
			me.grabber._begin_grab(it, it.global_position)
			Input.action_press("grab")
			await _wait(0.4)
