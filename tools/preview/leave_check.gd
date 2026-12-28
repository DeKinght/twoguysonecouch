extends "res://tools/preview/state_check.gd"
## Kumpel wychodzi z gry w środku czegoś (za kierownicą, w minigrze, w przebraniu, z rzeczą w rękach...). U hosta nie może po nim
## zostać zajęte miejsce, wisząca rzecz ani pas, a host ma móc zrobić to samo co on.
## Dwa procesy, jeden stan naraz: godot --headless --path . --audio-driver Dummy res://tools/preview/leave_check.tscn -- host|join <port> <stan>

const LEAVES: Array[String] = ["Rzutki", "Zespol", "Reka", "Automat", "Silomierz", "kanapa", "fotel", "wozek", "rzecz", "dwoje", "pas", "ciagnie", "lezy"]


func _pair() -> void:
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Forklift:
			lift = v as Van
		elif van == null and not v is StolenCar:
			van = v as Van
	var state: String = OS.get_cmdline_user_args()[2]
	var ball: Grabbable = garage.find_children("Rzecz*", "", false, false)[0]
	if who == "join":
		await _sec(2.0)
		await _enter_state(state, ball)
		await _sec(0.8)
		Net.leave()
		await _sec(0.5)
		return
	var guest: int = multiplayer.get_peers()[0]
	var p: Player = Net.get_player(guest)
	await _sec(1.0)
	if state == "kanapa":
		p.gear.server_put({"id": "kanapa", "uses": 9}, 0)
	elif state == "pas":
		p.gear.server_put({"id": "pasy", "uses": 0}, 0)
		p.gear.server_hand(0)
	elif state == "ciagnie":
		await _sec(0.6)
		_me().knock_down(Vector3(0.5, 1.0, 0), 5.0)
	elif state == "dwoje":
		_me().global_position = ball.global_position + Vector3(0.9, 0.3, 0)
		await _sec(1.0)
		_me().grabber._begin_grab(ball, ball.global_position)
		Input.action_press("grab")
	var seen: bool = false
	while multiplayer.get_peers().size() > 0:
		seen = seen or _busy(state, guest, ball)
		await get_tree().physics_frame
	await _sec(1.5)
	Input.action_release("grab")
	var why: PackedStringArray = []
	if not seen:
		why.append("gość nie wszedł w stan")
	why.append_array(_leftovers(guest))
	if state == "ciagnie":
		await _until(func() -> bool: return not _me().is_down(), 9.0)
		if _me().is_down():
			why.append("host dalej leży")
	_check("odejście: %s%s" % [state, "" if why.is_empty() else ": " + ", ".join(why)], why.is_empty())
	await _sec(1.0)
	if state in ["Rzutki", "Zespol", "Reka", "Automat", "Silomierz", "kanapa", "fotel", "wozek"]:
		await _one(state, "przewrócenie")
	else:
		await _one("nic", "zachwianie")


func _busy(state: String, guest: int, ball: Grabbable) -> bool:
	var p: Player = Net.get_player(guest)
	if p == null:
		return false
	match state:
		"kanapa": return p.gear.couch != null
		"fotel": return van.net_seats.has(guest)
		"wozek": return lift.net_seats.has(guest)
		"rzecz": return ball.holders.has(guest)
		"dwoje": return ball.holders.size() == 2
		"pas": return p.gear.buddy != 0
		"ciagnie": return not _me()._drags.is_empty()
		"lezy": return p.is_down()
	return (games[state] as MiniGame).seats.has(guest)


func _enter_state(state: String, ball: Grabbable) -> void:
	var me: Player = _me()
	match state:
		"kanapa":
			_gear().request("hand", [0])
			await _sec(0.5)
			await _tap_long("grab", 0.1)
			await _sec(0.5)
		"fotel":
			van.request_interact("seat0")
		"wozek":
			lift.request_interact("seat0")
		"rzecz", "dwoje":
			me.global_position = ball.global_position + Vector3(-0.9, 0.3, 0)
			await _sec(1.0)
			me.grabber._begin_grab(ball, ball.global_position)
			Input.action_press("grab")
		"pas":
			me.global_position = Net.get_player(1).global_position + Vector3(1.0, 0.1, 0)
			await _sec(0.6)
			_gear().request("use", [{"player": 1, "pos": me.global_position, "from": me.global_position + Vector3.UP, "dir": Vector3.FORWARD}])
		"ciagnie":
			var host: Player = Net.get_player(1)
			await _until(func() -> bool: return host.is_down(), 8.0)
			await _sec(1.0)
			var rag: Ragdoll = host.get_ragdoll()
			if rag != null:
				me.global_position = rag.pelvis_position() + Vector3(0.9, 0.3, 0)
				await _sec(0.3)
				me.grabber._begin_drag(host, "pelvis", rag.pelvis_position())
				Input.action_press("grab")
		"lezy":
			me.request_knockdown(Vector3(1.0, 1.5, 0.5), 4.0)
		_:
			var g: MiniGame = games[state]
			me.global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
			await _sec(0.5)
			g._asked = 0.0
			g.join(0)


## Co zostało po kumplu u hosta.
func _leftovers(guest: int) -> PackedStringArray:
	var out: PackedStringArray = []
	if Net.players.size() != 1 or Net.get_player(guest) != null:
		out.append("dalej jest na liście graczy")
	for n: String in NAMES:
		if (games[n] as MiniGame).seats.has(guest):
			out.append("zajmuje miejsce w grze " + n)
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and (v as Van).net_seats.has(guest):
			out.append("siedzi w " + v.name)
	for it: Node in get_tree().get_nodes_in_group("grabbables"):
		if (it as Grabbable).holders.has(guest):
			out.append("trzyma " + (it as Grabbable).item_name)
		if (it as Grabbable).holder_count != (it as Grabbable).holders.size():
			out.append("zły licznik rąk: " + (it as Grabbable).item_name)
		if it is GearItem and (it as GearItem).rider != 0:
			out.append("siedzi w przebraniu")
		if not (it as Grabbable).visible:
			out.append("niewidzialne: " + (it as Grabbable).item_name)
	if _me().gear.buddy != 0:
		out.append("host dalej spięty pasem")
	if not _me()._drags.is_empty():
		out.append("dalej ciągnie hosta")
	for r: Node in get_tree().root.find_children("*", "Ragdoll", true, false):
		if not _me().is_ancestor_of(r) and r != _me().get_ragdoll() and not get_tree().get_first_node_in_group("nic") and (r as Node3D).visible and not PedestrianManager.instance:
			out.append("zostało ciało %s" % r.get_path())
	return out
