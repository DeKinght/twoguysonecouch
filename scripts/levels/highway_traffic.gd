class_name HighwayTraffic
extends Node3D
## Auta jadące estakadą obwodnicy (czysta dekoracja, liczona lokalnie u każdego gracza).
## Każda trasa to łamana (punkty co ~4,5 m). Auta jadą swoim pasem, na końcu trasy
## (w tunelu albo we mgle) wracają na jej początek. Co klatkę liczą się tylko auta przed mgłą (CityView): dalsze są ukryte,
## a ich miejsce na trasie nadrabiamy jednym krokiem co PEEK sekund.

const WHEELS_VISIBLE: float = 130.0      ## dalej koła aut się nie rysują [m]
const LANES: Array[float] = [1.6, 4.6]   ## odległość pasa od osi jezdni [m]
const PEEK: float = 0.5
## Auto i gracz jadący naprzeciw siebie nie zdążą przez PEEK sekund przejechać tego zapasu, więc nic nie wyskakuje z mgły.
static var AWAKE: float:
	get:
		return CityView.far() + 35.0
const SPACING: float = 75.0              ## średnio jedno auto na tyle metrów pasa

var deck_height: float = 7.0
## [{points: PackedVector3Array, lengths: PackedFloat32Array, closed: bool}]
var _paths: Array = []
## [{node, path, dist, speed, lane, dir}]
var _cars: Array = []


func setup(paths: Array, height: float, rng_seed: int) -> void:
	deck_height = height
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for entry: Array in paths:
		var pts: PackedVector3Array = entry[0]
		var lengths := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			lengths.append(lengths[i - 1] + pts[i].distance_to(pts[i - 1]))
		var total: float = lengths[lengths.size() - 1]
		if total < 40.0:
			continue
		_paths.append({"points": pts, "lengths": lengths, "closed": entry[1], "total": total})
	for p in _paths.size():
		var total: float = _paths[p]["total"]
		for dir: int in [1, -1]:
			for lane: float in LANES:
				var count: int = int(total / SPACING / 2.0) + 1
				for k in count:
					var car: Node3D = NpcCars.load_scene(NpcCars.names()[NpcCars.pick(rng, 0)]).instantiate()
					NpcCars.apply_paint(car, rng.randi_range(0, NpcCars.PALETTE.size() - 1))
					for wheel: MeshInstance3D in car.find_children("wheel*", "MeshInstance3D", true, false):
						wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						wheel.visibility_range_end = WHEELS_VISIBLE
					add_child(car)
					_cars.append({"node": car, "path": p, "dist": rng.randf() * total,
							"speed": rng.randf_range(19.0, 27.0) * (0.85 if lane > 3.0 else 1.0),
							"lane": lane * dir, "dir": dir, "gap": 0.0, "peek": rng.randf() * PEEK, "far": false})


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for car: Dictionary in _cars:
		car["gap"] += delta
		car["peek"] -= delta
		var look: bool = car["peek"] <= 0.0
		if car["far"] and not look:
			continue
		var path: Dictionary = _paths[car["path"]]
		var dist: float = fposmod(car["dist"] + car["speed"] * car["gap"] * car["dir"], path["total"])
		car["dist"] = dist
		car["gap"] = 0.0
		var frame: Array = _sample(path, dist)
		var pos: Vector3 = frame[0]
		var tangent: Vector3 = frame[1] * float(car["dir"])
		var right: Vector3 = tangent.cross(Vector3.UP).normalized()
		var node: Node3D = car["node"]
		if look:
			car["peek"] = PEEK
			car["far"] = cam != null and cam.global_position.distance_squared_to(pos + Vector3.UP * deck_height) > AWAKE * AWAKE
			node.visible = not car["far"]
		node.global_position = pos + right * absf(car["lane"]) + Vector3(0, deck_height + 0.05, 0)
		node.global_basis = Basis(Vector3.UP, atan2(tangent.x, tangent.z)).scaled(Vector3.ONE * TrafficManager.SCALE)


## [punkt, kierunek] na trasie w odległości `dist` (wyszukiwanie binarne po długościach).
func _sample(path: Dictionary, dist: float) -> Array:
	var lengths: PackedFloat32Array = path["lengths"]
	var pts: PackedVector3Array = path["points"]
	var i: int = clampi(lengths.bsearch(dist) - 1, 0, pts.size() - 2)
	var seg: float = maxf(lengths[i + 1] - lengths[i], 0.001)
	var t: float = clampf((dist - lengths[i]) / seg, 0.0, 1.0)
	var a: Vector3 = pts[i]
	var b: Vector3 = pts[i + 1]
	return [a.lerp(b, t), (b - a).normalized()]
