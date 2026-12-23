extends Node3D
## Obracanie trzymanej rzeczy (R + mysz), tor rzutu i anulowanie zamachu - na prawdziwym graczu.
## godot --headless --path . --fixed-fps 60 res://tools/preview/turn_check.tscn

var bad: int = 0
var me: Player


func _ready() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 2, 80)
	cs.shape = box
	cs.position.y = -1.0
	ground.add_child(cs)
	add_child(ground)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	add_child(me)
	await _frames(40)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for row: Array in [["krzesło", 6.0, Vector3(0.45, 0.9, 0.45), 1.0], ["kanapa", 40.0, Vector3(1.9, 0.8, 0.8), 2.5], ["szafa", 48.0, Vector3(1.0, 1.7, 0.5), 3.0]]:
		await _turn(row[0], row[1], row[2], row[3])
	for row: Array in [[4.0, 0.5], [12.0, 1.0], [30.0, 1.0]]:
		await _arc(row[0], row[1])
	await _cancel()
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _item(kg: float, dims: Vector3) -> Grabbable:
	var it := Grabbable.new()
	it.size = dims
	it.mass = kg
	it.value = 500.0
	add_child(it)
	it.global_position = me.global_position - me.global_basis.z * (0.8 + dims.z * 0.5) + Vector3.UP * (dims.y * 0.5 + 0.05)
	return it


## Złapać z boku (nie za środek), obrócić o 90° w poziomie i sprawdzić, że tak zostaje.
func _turn(what: String, kg: float, dims: Vector3, limit: float) -> void:
	me.stamina = 1.0
	var it := _item(kg, dims)
	await _frames(20)
	Input.action_press("grab")
	me.grabber._begin_grab(it, it.to_global(Vector3(dims.x * 0.3, 0.1, dims.z * 0.5)))
	await _frames(40)
	var from: Quaternion = it.global_basis.get_rotation_quaternion()
	var goal: Quaternion = Quaternion(Vector3.UP, PI * 0.5) * from
	Input.action_press("rotate")
	var steps: int = 30
	var k: float = me.mouse_sensitivity * Settings.sensitivity_mult * me.grabber.turn_sensitivity
	var took: float = -1.0
	var yaw: float = me.rotation.y
	var asked: float = 0.0
	for i in 300:
		if asked < PI * 0.5 and it.global_basis.get_rotation_quaternion().angle_to(Quaternion(Vector3.UP, asked) * from) < 0.8:
			# bez okna mysz nie da się złapać, więc omijamy sam warunek MOUSE_MODE_CAPTURED
			me.grabber.turn_held(Vector2(PI * 0.5 / steps / k, 0.0), me.mouse_sensitivity * Settings.sensitivity_mult)
			asked += PI * 0.5 / steps
		await get_tree().physics_frame
		if took < 0.0 and it.global_basis.get_rotation_quaternion().angle_to(goal) < 0.2:
			took = (i + 1) / 60.0
			break
	Input.action_release("rotate")
	await _frames(60)
	var off: float = rad_to_deg(it.global_basis.get_rotation_quaternion().angle_to(goal))
	_check("%s %.0f kg: 90° w %.1f s, po sekundzie odchyłka %.0f°, głowa stoi: %s, trzyma: %s" % [what, kg, took, off, is_equal_approx(yaw, me.rotation.y), me.grabber.held == it],
			took > 0.0 and took < limit and off < 15.0 and is_equal_approx(yaw, me.rotation.y) and me.grabber.held == it)
	# Gracz się odwraca - rzecz idzie za nim.
	for i in 60:
		me.rotate_y(PI * 0.5 / 60.0)
		await get_tree().physics_frame
	await _frames(60)
	off = rad_to_deg(it.global_basis.get_rotation_quaternion().angle_to(Quaternion(Vector3.UP, PI * 0.5) * goal))
	_check("   po obrocie gracza odchyłka %.0f°" % off, off < 25.0 and me.grabber.held == it)
	Input.action_release("grab")
	await _frames(5)
	it.free()


## Podgląd toru zgadza się z lotem.
func _arc(kg: float, power: float) -> void:
	me.stamina = 1.0
	var it := _item(kg, Vector3(0.4, 0.4, 0.4))
	it.global_position.y = 1.0
	Input.action_press("grab")
	me.grabber._begin_grab(it, it.global_position)
	await _frames(30)
	Input.action_press("throw")
	await _frames(roundi(me.grabber.throw_charge * 60.0 * power) + (5 if power >= 1.0 else 0))
	var spot: Vector3 = me.grabber.arc.landing
	_check("tor widać", me.grabber.arc.visible)
	Input.action_release("throw")
	Input.action_release("grab")
	await _frames(3)
	var low: bool = false
	for i in 300:
		await get_tree().physics_frame
		if it.global_position.y < 0.35 and i > 10:
			low = true
			break
	var gap: float = Vector2(it.global_position.x - spot.x, it.global_position.z - spot.z).length()
	_check("%.0f kg, zamach %.0f%%: tor %.1f m, minął się o %.2f m, kondycja %.2f, tor zgasł: %s" % [kg, power * 100.0, Vector2(spot.x - me.global_position.x, spot.z - me.global_position.z).length(), gap, me.stamina, not me.grabber.arc.visible], low and gap < 0.8 and not me.grabber.arc.visible and me.stamina < 1.0)
	it.free()


func _cancel() -> void:
	var it := _item(10.0, Vector3(0.4, 0.4, 0.4))
	Input.action_press("grab")
	me.grabber._begin_grab(it, it.global_position)
	await _frames(20)
	Input.action_press("throw")
	await _frames(20)
	var wound: int = it.winding
	Input.action_release("grab")
	await _frames(12)
	Input.action_press("grab")
	await _frames(20)
	Input.action_release("throw")
	await _frames(20)
	_check("LPM puszczony na chwilę odwołuje zamach (zamachów %d -> %d), rzecz dalej w rękach" % [wound, it.winding], wound == 1 and it.winding == 0 and me.grabber.held == it and me.grabber.charge < 0.0)
	# Puszczony na dobre: rzecz zostaje odłożona, nie rzucona.
	Input.action_press("throw")
	await _frames(20)
	Input.action_release("grab")
	await _frames(40)
	_check("LPM puszczony na dobre: odłożona (%.1f m/s)" % it.linear_velocity.length(), me.grabber.held == null and it.holder_count == 0 and Vector2(it.linear_velocity.x, it.linear_velocity.z).length() < 1.5)
	Input.action_release("throw")
	await _frames(3)
	# LPM o włos przed PPM to nadal rzut.
	me.grabber._begin_grab(it, it.global_position)
	Input.action_press("grab")
	await _frames(20)
	Input.action_press("throw")
	await _frames(50)
	Input.action_release("grab")
	await _frames(4)
	Input.action_release("throw")
	await _frames(4)
	var v: float = it.linear_velocity.length()
	_check("LPM tuż przed PPM: rzut (%.1f m/s)" % v, me.grabber.held == null and v > 5.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + text)
	bad += 0 if ok else 1
