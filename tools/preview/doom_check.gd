extends Node3D
## Teściowa Wraca o 18: zegar chodzi z czasem zlecenia, portret się zbliża tylko nieoglądany, telefon dodaje albo zabiera sekundy, buty z podwórka brudzą,
## wycieraczka i kapcie ratują, mop zmywa, dywanik rośnie, o szóstej staje w progu.
## godot --headless --path . --fixed-fps 60 res://tools/preview/doom_check.tscn

var bad: int = 0
var me: Player
var mud: MuddyFloor


func _ready() -> void:
	seed(6)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var house := (load("res://scenes/houses/tesciowa.tscn") as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var shell := house.get_node("Shell")
	for d: Node in house.find_children("*", "Door", true, false):
		d.queue_free()
	me = load("res://scenes/player/player.tscn").instantiate()
	me.name = "1"
	add_child(me)
	me.global_position = Vector3(0.05, 0.1, -6.5)
	var s := JobSession.new()
	s.job = {"time_limit": 300.0}
	add_child(s)
	s.set_physics_process(false)
	s.set_process(false)
	s.add_to_group("job")
	s.time_left = 300.0
	await _wait(0.6)

	mud = shell.get_node("Slady") as MuddyFloor
	await _walk([Vector3(0.1, 0, -4.2), Vector3(0.1, 0, 1.4)])
	_ok(mud.prints.size() >= 3, "z podwórka prosto do holu: %d śladów" % mud.prints.size())
	var n: int = mud.made
	mud.take_mop()
	await _walk([Vector3(0.1, 0, -2.6), Vector3(0.1, 0, 1.4)])
	_ok(mud.prints.is_empty(), "mop zmył wszystko (zostało %d)" % mud.prints.size())
	mud.mopping.clear()
	me.global_position = Vector3(0.05, 0.1, -6.5)
	await _wait(0.4)
	n = mud.made
	await _walk([Vector3(0.05, 0, -2.75)])
	await _wait(1.0)
	await _walk([Vector3(0.05, 0, 0.5)])
	_ok(mud.made == n, "po wytarciu butów na wycieraczce czysto (%d nowych)" % (mud.made - n))
	me.global_position = Vector3(0.05, 0.1, -6.5)
	await _wait(0.4)
	mud.toggle_felt()
	await _walk([Vector3(0.1, 0, -4.2), Vector3(0.1, 0, 1.4)])
	_ok(mud.made == n and me.slip_zones.has(mud), "kapcie nie brudzą, ale się ślizgają")
	mud.toggle_felt()
	_ok(not me.slip_zones.has(mud), "oddane kapcie: normalna przyczepność")

	var phone := shell.get_node("Telefon") as PhonePanic
	phone.interact()
	await _wait(0.2)
	_ok(is_equal_approx(s.time_left, 300.0), "telefon bez dzwonka nic nie zmienia")
	await _wait(3.0)
	phone._next = 0.0
	await _wait(0.5)
	_ok(phone.ringing > 0.0 and phone.interact_text().begins_with("ODBIERZ"), "dzwoni")
	phone.interact()
	_ok(is_equal_approx(s.time_left, 325.0) and phone.answered == 1, "odebrany: %.0f s" % s.time_left)
	await _wait(3.2)
	phone._next = 0.0
	await _wait(12.0)
	_ok(is_equal_approx(s.time_left, 310.0), "przegapiony: %.0f s" % s.time_left)

	var clock := shell.get_node("ZegarZaglady") as DoomClock
	var portrait := shell.get_node("PortretSalon") as MoodPortrait
	s.time_left = 150.0
	phone._next = 999.0
	await _wait(1.0)
	_ok(absf(clock._m.rotation.z + PI) < 0.02 and portrait.stage == 1 and portrait._shown == 1, "połowa czasu: wskazówka na dole, portret bliżej")
	s.time_left = 30.0
	await _wait(1.0)
	_ok(portrait._shown == 2 and clock._light.light_energy > 0.0, "ostatnia minuta: alarm i twarz na całą ramę")

	var rug := shell.get_node("Dywanik") as RugLump
	for i in 5:
		rug.interact()
		await _wait(1.0)
	_ok(rug.level == 5 and rug._rug.scale.y > 0.18, "guz pod dywanem: %.2f m" % rug._rug.scale.y)

	me.global_position = Vector3(0.1, 0.2, -0.6)
	me.velocity = Vector3.ZERO
	s.time_left = 0.0
	await _wait(0.4)
	_ok(clock._boss != null and me.is_down(), "o 18:00 teściowa stoi w progu, a my siedzimy")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


## Przesuwa gracza po podłodze z prędkością marszu.
func _walk(to: Array) -> void:
	for p: Vector3 in to:
		var left: float = 8.0
		while left > 0.0:
			var way: Vector3 = (p - me.global_position) * Vector3(1, 0, 1)
			if way.length() < 0.08:
				break
			var step: float = minf(2.6 / 60.0, way.length())
			me.global_position += way.normalized() * step
			me.global_position.y = 0.18 if me.global_position.z > -4.7 else 0.05
			me.velocity = Vector3.ZERO
			left -= 1.0 / 60.0
			await get_tree().physics_frame


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
