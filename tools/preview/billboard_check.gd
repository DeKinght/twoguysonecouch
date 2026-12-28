extends Node3D
## Billboardy i nazwy ulic w wygenerowanym mieście (bez okna): czy ta sama reklama nie wisi dwa razy obok siebie, czy tablice nie wchodzą
## w sąsiednie budynki ani na jezdnię, czy na każdym skrzyżowaniu jest tabliczka z właściwymi nazwami i czy nazwy się nie powtarzają.
## godot --headless --path . res://tools/preview/billboard_check.tscn -- <ziarno> [ziarno ...]

const NEAR: float = 100.0     ## bliżej [m] ta sama reklama się nie powtarza

class Recorder extends WorldGenerator:
	var built: Array = []

	func _add_building(path: String, t: Transform3D, look: Color) -> void:
		built.append([path.get_file().get_basename(), t])
		super(path, t, look)


var bad: int = 0


func _ready() -> void:
	_ok(StreetNames.NAMES.size() <= 64, "nazw ulic: %d" % StreetNames.NAMES.size())
	for a: String in OS.get_cmdline_user_args():
		var gen := Recorder.new()
		gen.free_roam = true
		add_child(gen)
		gen.generate(int(a))
		_streets(gen, a)
		_ads(gen, a)
		var again := StreetNames.new(int(a))
		again.plan(gen._road_mask)
		_ok(again.text(Vector2i(3, 0), true) == gen.streets.text(Vector2i(3, 0), true) and again.text(Vector2i(0, 5), false) == gen.streets.text(Vector2i(0, 5), false), "%s: u drugiego gracza te same nazwy" % a)
		gen.queue_free()
		await get_tree().process_frame
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _streets(gen: WorldGenerator, city: String) -> void:
	var signs: Dictionary = {}
	for p: Array in gen.decor.placed:
		if p[0] == "znak_ulica":
			signs[gen._module_at((p[1] as Transform3D).origin)] = (p[1] as Transform3D).origin
	var crossings: int = 0
	var missing: int = 0
	var wrong: int = 0
	var names: Dictionary = {}
	for m: Vector2i in gen._road_mask:
		var mask: int = gen._road_mask[m]
		for along_x: bool in [true, false]:
			if mask & (WorldGenerator.E | WorldGenerator.W if along_x else WorldGenerator.N | WorldGenerator.S):
				var line := Vector2i(0, m.y) if along_x else Vector2i(1, m.x)
				names[line] = gen.streets.text(m, along_x)
		if gen._bits(mask) < 3 or gen.curves.at.has(m):
			continue
		crossings += 1
		if not signs.has(m):
			missing += 1
			continue
		var mark: Vector2i = gen.marks[CityDecorCatalog.mark_key(signs[m])]
		if StreetNames.NAMES[mark.x] != gen.streets.text(m, true) or StreetNames.NAMES[mark.y] != gen.streets.text(m, false):
			wrong += 1
	var used: Dictionary = {}
	for line: Vector2i in names:
		used[names[line]] = int(used.get(names[line], 0)) + 1
	_ok(missing <= crossings / 20 and wrong == 0, "%s: skrzyżowań %d, bez tabliczki %d, z błędną nazwą %d" % [city, crossings, missing, wrong])
	_ok(used.values().max() == 1 or names.size() > StreetNames.NAMES.size(), "%s: ulic %d, każda ma inną nazwę" % [city, names.size()])


func _ads(gen: Recorder, city: String) -> void:
	var ads: Array = []
	var seen: Dictionary = {}
	for p: Array in gen.decor.placed:
		if not String(p[0]).begins_with("billboard"):
			continue
		var t: Transform3D = p[1]
		var n: int = (gen.marks[CityDecorCatalog.mark_key(t.origin)] as Vector2i).x
		seen[n] = true
		for other: Array in ads:
			if other[0] == n and (other[1] as Transform3D).origin.distance_to(t.origin) < NEAR:
				_ok(false, "%s: reklama %d dwa razy w odległości %.0f m" % [city, n, (other[1] as Transform3D).origin.distance_to(t.origin)])
		ads.append([n, t, p[0]])
		var box: Array = CityDecorCatalog.DATA[p[0]]["box"]
		var area: PackedVector2Array = _rect(t, box[0], box[1], box[4], box[5])
		if p[0] == "billboard" and gen._type.get(gen._module_at(t.origin), WorldGenerator.EMPTY) == WorldGenerator.ROAD and gen._bits(gen._road_mask.get(gen._module_at(t.origin), 0)) > 0:
			_ok(false, "%s: billboard na jezdni %s" % [city, t.origin])
		var under: float = gen.on_ground(t.origin).y
		for b: Array in gen.built:
			var bt: Transform3D = b[1]
			if bt.origin.distance_to(t.origin) > 40.0:
				continue
			var info: Dictionary = BuildingCatalog.DATA[b[0]]
			if gen.on_ground(bt.origin).y + float(info["h"]) < under + 0.6 or (p[0] == "billboard_dach" and String(b[0]) in CityDecor.ROOF_ADS and _inside(bt, info, t.origin)):
				continue
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(area, _rect(bt, info["foot"][0], info["foot"][1], info["foot"][2], info["foot"][3])):
				if absf(_area(poly)) > 0.25:
					_ok(false, "%s: %s wchodzi w %s (%.1f m2) przy %s" % [city, p[0], b[0], absf(_area(poly)), t.origin])
	_ok(ads.size() >= 12 and seen.size() >= mini(ads.size(), CityDecor.ADS), "%s: billboardów %d (na dachach %d), różnych reklam %d" % [city, ads.size(), ads.filter(func(d: Array) -> bool: return d[2] == "billboard_dach").size(), seen.size()])


func _inside(bt: Transform3D, info: Dictionary, at: Vector3) -> bool:
	var q: Vector3 = bt.affine_inverse() * at
	return q.x > info["foot"][0] and q.x < info["foot"][1] and q.z > info["foot"][2] and q.z < info["foot"][3]


func _rect(t: Transform3D, x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
		var p: Vector3 = t * Vector3(c.x, 0, c.y)
		out.append(Vector2(p.x, p.z))
	return out


func _area(poly: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		sum += a.x * b.y - b.x * a.y
	return sum * 0.5


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)
