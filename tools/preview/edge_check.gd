extends Node3D
## Krawędź miasta (CityEdge) bez okna: estakady się nie przecinają, droga za zaporą leży na terenie.
## godot --headless --path . res://tools/preview/edge_check.tscn -- <ziarno> [ziarno ... | od-do]

var bad: int = 0


func _ready() -> void:
	var seeds: Array[int] = []
	for a: String in OS.get_cmdline_user_args():
		for k in range(int(a.get_slice("-", 0)), int(a.get_slice("-", a.get_slice_count("-") - 1)) + 1):
			seeds.append(k)
	for k: int in seeds:
		var gen := WorldGenerator.new()
		gen.free_roam = true
		add_child(gen)
		gen.generate(k)
		var wrong: PackedStringArray = []
		_decks(gen._edge, wrong)
		_tracks(gen._edge, wrong)
		print("%s ziarno %d: estakad %d, wylotów %d%s" % ["OK  " if wrong.is_empty() else "ŹLE ", k, gen._edge._hw_paths.size(), gen._edge.stubs.size(),
				"" if wrong.is_empty() else " - " + ", ".join(wrong)])
		bad += wrong.size()
		gen.free()
	print("WYNIK: %s" % ("OK" if bad == 0 else "BŁĘDY: %d" % bad))
	get_tree().quit(0 if bad == 0 else 1)


## Odstęp między trasami i żadna nie wraca na siebie.
func _decks(e: CityEdge, wrong: PackedStringArray) -> void:
	for i in e._hw_paths.size():
		for j in range(i, e._hw_paths.size()):
			if i == j and e._hw_paths[i][0] == e._hw_paths[i][-1]:
				continue   # pętla wokół miasta
			var near: float = INF
			for u in range(e._hw_visible[i].x, e._hw_visible[i].y + 1, 2):
				for v in range(e._hw_visible[j].x if i != j else u + 30, e._hw_visible[j].y + 1, 2):
					near = minf(near, (e._hw_paths[i][u] as Vector3).distance_to(e._hw_paths[j][v]))
			if near < 14.0:
				wrong.append("estakady %d i %d co %.0f m" % [i, j, near])


## Między wierzchołkami wstęgi teren nie może wyjść ponad drogę.
func _tracks(e: CityEdge, wrong: PackedStringArray) -> void:
	for m: Vector2i in e.stubs:
		if e.types[m] == CityEdge.PORT:
			continue
		var path: PackedVector2Array = e._track_path(m)
		var over: float = -INF
		for i in range(1, path.size()):
			if e._surface(path[i]) < CityEdge.WATER_Y + 0.35:
				break
			for off: float in [-1.0, 0.0, 1.0]:
				var along: Vector2 = (path[i] - path[i - 1]).normalized()
				var side: Vector2 = along.orthogonal() * off
				var road: float = (e._ribbon_y(path[i] + side, along) + e._ribbon_y(path[i - 1] + side, along)) * 0.5
				over = maxf(over, e._surface((path[i] + path[i - 1]) * 0.5 + side) - road)
		if over > 0.0:
			wrong.append("droga %s pod ziemią %.2f m" % [m, over])
