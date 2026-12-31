extends Node3D
## Auta na estakadzie (HighwayTraffic) za mgłą: uśpione, a po podejściu gracza dokładnie tam, gdzie byłyby bez usypiania. Do tego ile kosztują.
## godot --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/preview/highway_check.tscn


func _ready() -> void:
	var pts := PackedVector3Array()
	for i in 700:
		pts.append(Vector3(i * 4.5, 0, sin(i * 0.02) * 60.0))
	var a := HighwayTraffic.new()
	add_child(a)
	a.setup([[pts, false]], 7.0, 5)
	var was: Array = a._cars.map(func(c: Dictionary) -> float: return c["dist"])
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.position = Vector3(200, 8, 0)
	var bad: int = 0
	var t: float = 0.0
	var jump: float = 0.0
	var last: Dictionary = {}
	for f in 1200:
		await get_tree().process_frame
		t += get_process_delta_time()
		cam.position.x += 20.0 / 60.0             # jedziemy 72 km/h wzdłuż trasy
		for i in a._cars.size():
			var c: Dictionary = a._cars[i]
			var n: Node3D = c["node"]
			var d: float = n.global_position.distance_to(cam.global_position)
			if f > 3 and n.visible and last.has(i):
				var step: float = n.global_position.distance_to(last[i])
				if step < 100.0:                    # pomijamy powrót na początek trasy
					jump = maxf(jump, step)
			if n.visible:
				last[i] = n.global_position
			else:
				last.erase(i)
			if f > 60 and not n.visible and _true_pos(a, i, was[i], t).distance_to(cam.global_position) < CityView.far():
				bad += 1
	var off: float = 0.0
	var awake: int = 0
	for i in a._cars.size():
		if (a._cars[i]["node"] as Node3D).visible:
			awake += 1
			off = maxf(off, (a._cars[i]["node"] as Node3D).global_position.distance_to(_true_pos(a, i, was[i], t)))
	print("%s  aut %d, przed mgłą %d; ukryte bliżej niż mgła: %d razy; skok w klatce najwyżej %.2f m; odchyłka od prawdziwego miejsca %.3f m" % ["OK" if bad == 0 and jump < 0.6 and off < 0.6 else "ŹLE", a._cars.size(), awake, bad, jump, off])
	var cost: Array[float] = [0.0, 0.0]
	for k in 2:
		cam.position = Vector3(200, 8, 0) if k == 0 else Vector3(1500, 5000, 0)
		for i in 40:
			await get_tree().process_frame
		var us: int = Time.get_ticks_usec()
		for i in 600:
			a._process(1.0 / 60.0)
		cost[k] = (Time.get_ticks_usec() - us) / 600.0
	print("koszt klatki: przy estakadzie %.0f us, daleko %.0f us" % cost)
	get_tree().quit(int(bad > 0 or jump >= 0.6 or off >= 0.6))


func _true_pos(a: HighwayTraffic, i: int, from: float, t: float) -> Vector3:
	var c: Dictionary = a._cars[i]
	var path: Dictionary = a._paths[c["path"]]
	var f: Array = a._sample(path, fposmod(from + c["speed"] * t * c["dir"], path["total"]))
	var tan: Vector3 = f[1] * float(c["dir"])
	return (f[0] as Vector3) + tan.cross(Vector3.UP).normalized() * absf(c["lane"]) + Vector3(0, a.deck_height + 0.05, 0)
