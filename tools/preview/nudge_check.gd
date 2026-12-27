extends "res://tools/preview/warp_check.gd"
## Gracz wchodzi w rzecz albo na niej staje: drobiazg może się odsunąć, ale nie odlecieć jak z procy, a ciężki mebel daje się pchać.

func _run() -> void:
	_block(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	me = _player(1)
	for row: Array in [["portfel 0,2 kg", 0.2, Vector3(0.14, 0.05, 0.10)], ["tablet 0,5 kg", 0.5, Vector3(0.27, 0.07, 0.21)], ["pudełko 4 kg", 4.0, Vector3(0.35, 0.3, 0.35)], ["szafka 40 kg", 40.0, Vector3(0.6, 0.6, 0.6)]]:
		for run: bool in [false, true]:
			await _walk_into(row, run)
	for row: Array in [["portfel 0,2 kg", 0.2, Vector3(0.14, 0.05, 0.10)], ["tablet 0,5 kg", 0.5, Vector3(0.27, 0.07, 0.21)], ["pudełko 4 kg", 4.0, Vector3(0.35, 0.3, 0.35)],
			["mikrofala 12 kg", 12.0, Vector3(0.5, 0.3, 0.4)], ["obraz 3 kg", 3.0, Vector3(0.9, 0.05, 0.7)], ["szafka 40 kg", 40.0, Vector3(0.6, 0.6, 0.6)]]:
		await _stand_on(row, false)
		await _stand_on(row, true)
	for row: Array in [["obraz 3 kg", 3.0, Vector3(0.9, 0.05, 0.7)], ["pudełko 4 kg", 4.0, Vector3(0.45, 0.3, 0.45)], ["mikrofala 12 kg", 12.0, Vector3(0.6, 0.35, 0.5)],
			["dywan 15 kg", 15.0, Vector3(2.0, 0.05, 1.4)], ["szafka 40 kg", 40.0, Vector3(0.9, 0.6, 0.8)]]:
		await _lift_self(row)
	var wall: StaticBody3D = _block(Vector3(40, 6, 0.12), Vector3(0, 3, -2.2))
	for row: Array in [["portfel", 0.2, Vector3(0.14, 0.05, 0.10)], ["tablet", 0.5, Vector3(0.27, 0.03, 0.21)], ["obraz", 3.0, Vector3(0.9, 0.7, 0.04)], ["lustro", 9.0, Vector3(0.7, 1.4, 0.05)]]:
		await _press(row, 14, "ściany")
	wall.free()
	var hinge := Door.new()       # zamknięte drzwi: bryła na zawiasie, jak w Door.build_panel
	var wing := AnimatableBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 6, 0.05)
	cs.shape = box
	wing.add_child(cs)
	wing.sync_to_physics = false
	hinge.add_child(wing)
	hinge.position = Vector3(0, 3, -2.2)
	add_child(hinge)
	for row: Array in [["portfel", 0.2, Vector3(0.14, 0.05, 0.10)], ["tablet", 0.5, Vector3(0.27, 0.03, 0.21)]]:
		await _press(row, 30, "zamkniętych drzwi")
	hinge.free()
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


func _block(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = at
	add_child(b)
	return b


func _thing(row: Array, at: Vector3) -> Grabbable:
	var it := Grabbable.new()
	it.size = row[2]
	it.mass = row[1]
	it.value = 300.0
	it.position = at + Vector3.UP * ((row[2] as Vector3).y * 0.5 + 0.01)
	add_child(it)
	return it


func _walk_into(row: Array, run: bool) -> void:
	me.global_position = Vector3(0.05, 0.05, 1.6)
	me.rotation.y = 0.0
	me.velocity = Vector3.ZERO
	var it: Grabbable = _thing(row, Vector3.ZERO)
	await _frames(30)
	Input.action_press("move_forward")
	if run:
		Input.action_press("sprint")
	var top: float = 0.0
	var mine: float = 0.0
	for i in 60:
		await get_tree().physics_frame
		top = maxf(top, it.linear_velocity.length())
		mine = maxf(mine, Vector2(me.velocity.x, me.velocity.z).length())
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _frames(40)
	var way: float = it.global_position.length()
	_check("%s, %s %.1f m/s: rzecz do %.1f m/s, odsunięta o %.1f m, wart %.0f z 300" % [row[0], "bieg" if run else "chód", mine, top, way, it.value],
			top < mine * 1.6 + 1.0 and it.value > 295.0 and (way > 0.05 or float(row[1]) < 1.0))
	it.free()
	await _frames(10)


## Rzecz leży na stole, gracz na niej staje: nie może zostać wbita w blat.
func _stand_on(row: Array, jump: bool) -> void:
	var table: StaticBody3D = _block(Vector3(2, 0.8, 2), Vector3(0, 0.4, 0))
	var it: Grabbable = _thing(row, Vector3(0, 0.8, 0))
	me.global_position = Vector3(0.02, 0.85 + (row[2] as Vector3).y, 0.02)
	me.velocity = Vector3.ZERO
	var top: float = 0.0
	for i in 90:
		if jump and i % 45 == 40:
			Input.action_press("jump")
		elif jump and i % 45 == 44:
			Input.action_release("jump")
		await get_tree().physics_frame
		top = maxf(top, it.linear_velocity.length())
	_check("%s pod nogami%s: do %.1f m/s, środek na %.2f m, wart %.0f z 300" % [row[0], ", gracz skacze" if jump else "", top, it.global_position.y, it.value], top < 2.5 and it.value > 295.0 and it.global_position.y > 0.0)
	it.free()
	table.free()
	await _frames(10)


## Gracz łapie to, na czym stoi, ciągnie w górę i podskakuje: nie może na tym polecieć.
func _lift_self(row: Array) -> void:
	me.global_position = Vector3(20, 0.1, 20)
	await _frames(5)
	var it: Grabbable = _thing(row, Vector3.ZERO)
	await _frames(10)
	me.global_position = Vector3(0.0, 0.05 + (row[2] as Vector3).y, 0.05)
	me.rotation.y = 0.0
	me.velocity = Vector3.ZERO
	me.grabber.camera.rotation.x = -1.45
	await _frames(20)
	var base: float = me.global_position.y
	Input.action_press("grab")
	await _frames(5)
	var got: bool = me.grabber.held == it
	var high: float = 0.0
	for i in 300:
		if i > 60:
			me.grabber.camera.rotation.x = lerpf(-1.45, 0.6, clampf((i - 60) / 120.0, 0.0, 1.0))
		if i > 100 and i % 40 == 20:
			Input.action_press("jump")
		elif i % 40 == 24:
			Input.action_release("jump")
		await get_tree().physics_frame
		high = maxf(high, me.global_position.y - base)
	Input.action_release("grab")
	me.grabber.camera.rotation.x = 0.0
	_check("%s trzymane pod własnymi nogami (złapane: %s): gracz w górę o %.1f m, wart %.0f z 300" % [row[0], got, high, it.value], got and high < 1.6 and it.value > 290.0)
	it.free()
	await _frames(10)


## Trzymana rzecz dociskana do ściany w ruchu: zostaje po naszej stronie, a gracz nie odlatuje od jej wirowania.
func _press(row: Array, tries: int, what: String) -> void:
	var through: int = 0
	var flown: int = 0
	for k in tries:
		me.global_position = Vector3(0, 0.05, 1.4)
		me.rotation.y = 0.0
		me.velocity = Vector3.ZERO
		var it: Grabbable = _thing(row, Vector3.ZERO)
		await _frames(15)
		var eye: Vector3 = me.grabber.camera.global_position
		me.grabber.camera.rotation.x = atan2(it.global_position.y - eye.y, eye.z - it.global_position.z - it.size.z * 0.5)
		await _frames(3)
		Input.action_press("grab")
		await _frames(6)
		me.grabber.camera.rotation.x = -0.15
		await _frames(40)
		Input.action_press("move_forward")
		var out: bool = false
		for i in 200:
			if i % 60 > 40:
				me.rotation.y = 0.7 * sin(i * (0.25 + 0.05 * k))
			await get_tree().physics_frame
			out = out or it.global_position.z < -2.3
		Input.action_release("move_forward")
		Input.action_release("grab")
		await _frames(20)
		through += int(out)
		flown += int(absf(me.global_position.z + 1.7) > 1.2)
		it.free()
		await _frames(4)
	me.grabber.camera.rotation.x = 0.0
	_check("%s dociskany do %s %d razy: przeszedł na drugą stronę %d razy, gracz odleciał %d razy" % [row[0], what, tries, through, flown], through == 0 and flown == 0)
