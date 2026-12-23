extends Node3D
## Ręczny z różnych prędkości na płaskim placu: ile sekund i jak mocno bokiem jedzie bus.
## godot --headless --path . --fixed-fps 60 res://tools/preview/drift_check.tscn

func _ready() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 2, 600)
	cs.shape = box
	cs.position.y = -1.0
	ground.add_child(cs)
	add_child(ground)
	var bad: int = 0
	for speed: float in [8.0, 11.0, 14.0, 18.0]:
		var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
		add_child(van)
		van.global_position = Vector3(0, 0.7, -100)
		await _frames(60)
		van.linear_velocity = van.global_basis.z * speed
		await _frames(10)
		var side_t: float = 0.0
		var best: float = 0.0
		var turned: float = 0.0
		var tipped: bool = false
		for k in 200:
			van.net_seats = PackedInt32Array([1, 0, 0, 0])
			van._server_set_input(1, 1.0 if k > 40 else 0.4, 1.0, k < 80)
			await get_tree().physics_frame
			var flat := Vector3(van.linear_velocity.x, 0, van.linear_velocity.z)
			var angle: float = asin(clampf(absf(flat.dot(van.global_basis.x)) / maxf(flat.length(), 0.5), 0.0, 1.0))
			if flat.length() > StuntWatch.DRIFT_SPEED and sin(angle) > StuntWatch.DRIFT_SLIP:
				side_t += 1.0 / 60.0
				best = maxf(best, side_t)
			else:
				side_t = 0.0
			turned = maxf(turned, angle)
			tipped = tipped or van.global_basis.y.y < 0.6
		var ok: bool = not tipped and (speed < 10.0 or best >= StuntWatch.DRIFT_TIME)
		bad += 0 if ok else 1
		print("%s z %.0f km/h: kąt do %.0f°, bokiem %.1f s, na koniec %.0f km/h%s" % ["OK  " if ok else "ŹLE ", speed * 3.6, rad_to_deg(turned), best, van.linear_velocity.length() * 3.6, "  PRZEWRÓCONY" if tipped else ""])
		van.free()
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
