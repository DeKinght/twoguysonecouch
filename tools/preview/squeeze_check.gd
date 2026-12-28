extends "res://tools/preview/nudge_check.gd"
## Ściski: drzwi zamykane na rzecz, mebel puszczony pod sufitem i w ciasnym kącie, jazda na meblu niesionym przez kumpla, wieża z pudeł.

const ROWS: Array = [["tablet 0,5 kg", 0.5, Vector3(0.27, 0.05, 0.21)], ["pudełko 4 kg", 4.0, Vector3(0.4, 0.35, 0.4)], ["krzesło 6 kg", 6.0, Vector3(0.45, 0.9, 0.45)],
	["obraz 3 kg", 3.0, Vector3(0.9, 0.7, 0.04)], ["szafka 40 kg", 40.0, Vector3(0.8, 0.9, 0.45)], ["kanapa 55 kg", 55.0, Vector3(1.9, 0.8, 0.85)]]


func _run() -> void:
	_block(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	me = _player(1)
	copy = _player(2)
	copy.net_position = Vector3(-30, 0.1, 12)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if only.is_empty() or "drzwi" in only:
		for row: Array in ROWS:
			await _slam(row)
	if only.is_empty() or "sufit" in only:
		for row: Array in ROWS:
			await _ceiling(row)
	if only.is_empty() or "kat" in only:
		for row: Array in ROWS:
			await _corner(row)
	if only.is_empty() or "winda" in only:
		for row: Array in ROWS:
			await _ride_up(row)
	if only.is_empty() or "wieza" in only:
		await _tower(false)
		await _tower(true)
	if only.is_empty() or "glowa" in only:
		for row: Array in ROWS:
			await _on_head(row)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


## Drzwi 0,9 m w ścianie, rzecz w progu, ktoś je zamyka i otwiera.
func _slam(row: Array) -> void:
	me.global_position = Vector3(6, 0.05, 6)
	var walls: Array = [_block(Vector3(3, 2.4, 0.12), Vector3(-1.95, 1.2, 0)), _block(Vector3(3, 2.4, 0.12), Vector3(1.95, 1.2, 0))]
	var door := Door.new()
	door.position = Vector3(-0.45, 0, 0)
	door.panel_size = Vector3(0.9, 2.1, 0.05)
	door.panel_offset = Vector3(0.45, 1.05, 0)
	add_child(door)
	await _frames(4)
	var top: float = 0.0
	var far: float = 0.0
	var worth: float = 300.0
	for z: float in [-0.35, -0.12, 0.0, 0.12, 0.35]:
		for x: float in [-0.2, 0.15]:
			if not door.is_open:
				door.interact()
				await _frames(40)
			var it: Grabbable = _thing(row, Vector3(x, 0, z))
			await _frames(30)
			var from: Vector3 = it.global_position
			door.interact()
			for i in 70:
				await get_tree().physics_frame
				top = maxf(top, it.linear_velocity.length())
			door.interact()
			for i in 40:
				await get_tree().physics_frame
				top = maxf(top, it.linear_velocity.length())
			far = maxf(far, it.global_position.distance_to(from))
			worth = minf(worth, it.value)
			it.free()
	_check("%s w progu, drzwi zamknięte i otwarte 10 razy: do %.1f m/s, odsunięte o %.2f m, wart %.0f z 300" % [row[0], top, far, worth], top < 2.5 and far < 1.0 and worth > 290.0)
	door.free()
	for w in walls:
		w.free()
	await _frames(5)


func _grab(it: Grabbable) -> bool:
	var eye: Vector3 = me.grabber.camera.global_position
	me.grabber.camera.rotation.x = atan2(it.global_position.y - eye.y, eye.z - it.global_position.z - it.size.z * 0.5)
	await _frames(3)
	Input.action_press("grab")
	await _frames(6)
	return me.grabber.held == it


## Mebel uniesiony pod niski sufit i puszczony.
func _ceiling(row: Array) -> void:
	var roof: StaticBody3D = _block(Vector3(12, 0.3, 12), Vector3(0, 2.45, 0))
	me.global_position = Vector3(0, 0.05, 1.3 + (row[2] as Vector3).z * 0.5)
	me.rotation.y = 0.0
	me.velocity = Vector3.ZERO
	var it: Grabbable = _thing(row, Vector3.ZERO)
	await _frames(20)
	var got: bool = await _grab(it)
	me.grabber.camera.rotation.x = 0.9
	var top: float = 0.0
	var through: bool = false
	for i in 150:
		if i % 50 == 30:
			Input.action_press("jump")
		elif i % 50 == 34:
			Input.action_release("jump")
		await get_tree().physics_frame
		through = through or it.global_position.y > 2.3
	Input.action_release("grab")
	for i in 90:
		await get_tree().physics_frame
		top = maxf(top, Vector2(it.linear_velocity.x, it.linear_velocity.z).length())
		through = through or it.global_position.y > 2.3 or it.global_position.y < 0.0
	me.grabber.camera.rotation.x = 0.0
	_check("%s pod sufitem (złapane: %s): po puszczeniu w bok do %.1f m/s, przez strop: %s" % [row[0], got, top, through], got and top < 3.0 and not through)
	it.free()
	roof.free()
	await _frames(5)


## Mebel wciśnięty w róg dwóch ścian i puszczony.
func _corner(row: Array) -> void:
	var walls: Array = [_block(Vector3(6, 2.6, 0.12), Vector3(0, 1.3, -2.4)), _block(Vector3(0.12, 2.6, 6), Vector3(-1.0, 1.3, 0))]
	var top: float = 0.0
	var mine: float = 0.0
	var through: int = 0
	var down: int = 0
	for k in 8:
		me.global_position = Vector3(0.1, 0.05, 1.4 + (row[2] as Vector3).z * 0.5)
		me.rotation.y = 0.0
		me.velocity = Vector3.ZERO
		var it: Grabbable = _thing(row, Vector3(0.1, 0, 0))
		await _frames(15)
		await _grab(it)
		me.grabber.camera.rotation.x = -0.15
		Input.action_press("move_forward")
		for i in 130:
			me.rotation.y = clampf(i / 60.0, 0.0, 1.0) * (0.3 + 0.12 * k)
			await get_tree().physics_frame
		Input.action_release("grab")
		var from := Vector2(it.global_position.x, it.global_position.z)
		for i in 60:
			await get_tree().physics_frame
			top = maxf(top, from.distance_to(Vector2(it.global_position.x, it.global_position.z)))
			mine = maxf(mine, me.velocity.length())
			down += int(me.is_down())
			if i == 5:
				Input.action_release("move_forward")
		through += int(it.global_position.z < -2.4 or it.global_position.x < -1.0)
		it.free()
		await _frames(4)
	me.grabber.camera.rotation.x = 0.0
	_check("%s w rogu, 8 razy: po puszczeniu odjechało o %.2f m, gracz do %.1f m/s, za ścianą %d razy, przewrócony: %s" % [row[0], top, mine, through, down > 0], top < 0.6 and mine < 7.0 and through == 0 and down == 0)
	for w in walls:
		w.free()
	await _frames(5)


## Kumpel podnosi mebel, na którym stoję, nosi go i puszcza.
func _ride_up(row: Array) -> void:
	var it: Grabbable = _thing(row, Vector3.ZERO)
	await _frames(20)
	me.global_position = Vector3(0, 0.03 + (row[2] as Vector3).y, 0)
	me.rotation.y = 0.0
	me.velocity = Vector3.ZERO
	copy.net_position = Vector3(0, 0.05, 1.6)
	await _frames(20)
	it._server_begin_hold(2, Vector3(0, 0, it.size.z * 0.4), it.global_position)
	var top: float = 0.0
	var high: float = 0.0
	for i in 260:
		var t: float = clampf((i - 20) / 60.0, 0.0, 1.0)
		var swing: float = 0.9 * sin(maxf(i - 80, 0) * 0.05)
		it._server_update_hold(2, Vector3(swing, 0.3 + 1.1 * t, 0.0))
		await get_tree().physics_frame
		top = maxf(top, me.velocity.length())
		high = maxf(high, me.global_position.y)
	it.server_end_hold(2)
	for i in 60:
		await get_tree().physics_frame
		top = maxf(top, me.velocity.length())
	_check("stoję na: %s, kumpel podnosi i macha: mój pęd do %.1f m/s, najwyżej %.1f m, wart %.0f z 300" % [row[0], top, high, it.value], top < 7.5 and high < 3.2)
	copy.net_position = Vector3(-30, 0.1, 12)
	it.free()
	await _frames(20)


## Wieża z pięciu pudeł: stoi sama, a po wbiegnięciu się przewraca, nie wybucha.
func _tower(run: bool) -> void:
	me.global_position = Vector3(0.05, 0.05, 2.6)
	me.rotation.y = 0.0
	me.velocity = Vector3.ZERO
	var all: Array[Grabbable] = []
	for i in 5:
		all.append(_thing(["pudło", 5.0, Vector3(0.45, 0.35, 0.45)], Vector3(0, i * 0.352, 0)))
	var still: float = 0.0
	for i in 120:
		await get_tree().physics_frame
		for it in all:
			still = maxf(still, Vector2(it.global_position.x, it.global_position.z).length())
	Input.action_press("move_forward")
	if run:
		Input.action_press("sprint")
	var top: float = 0.0
	for i in 90:
		await get_tree().physics_frame
		for it in all:
			top = maxf(top, it.linear_velocity.length())
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _frames(60)
	var fell: int = all.filter(func(it: Grabbable) -> bool: return it.global_position.y < 0.6).size() - 2   # dwa dolne i tak są nisko
	_check("wieża z 5 pudeł: sama przesunęła się o %.2f m, po %s do %.1f m/s" % [still, "biegu" if run else "marszu", top], still < 0.05 and top < 8.0 and (not run or fell >= 2))
	for it in all:
		it.free()
	await _frames(10)


## Rzecz spada mi na głowę i zostaje na niej albo zjeżdża; nie wiruje i nie odlatuje.
func _on_head(row: Array) -> void:
	me.global_position = Vector3(0, 0.05, 0)
	me.velocity = Vector3.ZERO
	await _frames(10)
	var it: Grabbable = _thing(row, Vector3(0.05, 1.95, 0.03))
	var top: float = 0.0
	var spin: float = 0.0
	var moved: float = 0.0
	for i in 180:
		await get_tree().physics_frame
		top = maxf(top, Vector2(it.linear_velocity.x, it.linear_velocity.z).length())
		spin = maxf(spin, it.angular_velocity.length())
		moved = maxf(moved, Vector2(me.global_position.x, me.global_position.z).length())
	_check("%s spada na głowę: w bok do %.1f m/s, obrót do %.1f rad/s, ja przesunięty o %.2f m, leżę: %s" % [row[0], top, spin, moved, me.is_down()], top < 4.0 and spin < 35.0 and moved < 0.3)
	it.free()
	await _frames(10)
