class_name ShopRoom
extends Node3D
## Sklep BHP w pokoju z bojlerem: meble sklepowe (assets/models/sklep, tools/furniture/shop.py), dekoracje i lampy.
## Towar rozstawia GearRack na miejscach z MOUNTS. Wszystko w układzie Siedziby, bez sieci (u każdego takie samo).
##
## Pokój: x 9,80-13,60, z 5,48-12,08, wysoki na 6 m. Drzwi z hali: zachodnia ściana, z 9,6-10,4.

const DIR: String = "res://assets/models/sklep/%s.glb"
const NEW: String = "res://nowe_assety/%s.glb"
const MEBLE: String = "res://assets/models/meble/%s.glb"
## Obroty: którą stroną mebel patrzy na pokój.
const E: float = -PI / 2      ## stoi przy wschodniej ścianie
const W: float = PI / 2
const N: float = PI
const S: float = 0.0
## Środek kwadratu na kupiony sprzęt ekipy (kąt za drzwiami, obok lady).
const OURS := Vector3(10.44, 0.0, 11.15)

## Meble, na których stoi towar: [model, miejsce, obrót, [bryły kolizji: środek, rozmiar]].
const MOUNTS: Array = [
	["regal", Vector3(13.25, 0, 6.82), E, [[Vector3(0, 1.03, -0.21), Vector3(2.44, 2.06, 0.05)], [Vector3(0, 0.09, 0), Vector3(2.44, 0.06, 0.46)],
			[Vector3(0, 0.59, 0), Vector3(2.44, 0.06, 0.46)], [Vector3(0, 1.03, 0), Vector3(2.44, 0.06, 0.46)], [Vector3(0, 1.43, 0), Vector3(2.44, 0.06, 0.46)],
			[Vector3(0, 1.91, 0), Vector3(2.44, 0.06, 0.46)]]],
	["tablica", Vector3(13.59, 0.98, 10.65), E, [[Vector3(0, 0.78, 0.03), Vector3(2.06, 1.6, 0.06)]]],
	["zaplecze", Vector3(11.85, 0, 12.07), N, [[Vector3(0, 1.25, 0.03), Vector3(3.44, 2.5, 0.06)], [Vector3(0, 0.75, 0.12), Vector3(3.04, 0.3, 0.2)],
			[Vector3(0, 1.15, 0.19), Vector3(3.4, 0.06, 0.34)], [Vector3(0, 1.71, 0.19), Vector3(3.4, 0.06, 0.34)]]],
	["stol_okazji", Vector3(11.8, 0, 8.3), E, [[Vector3(0, 0.32, 0), Vector3(1.14, 0.64, 0.9)], [Vector3(0, 1.62, -0.39), Vector3(1.02, 0.72, 0.05)]]],
	["stojak", Vector3(13.2, 0, 9.3), 0.4, [[Vector3(0, 0.05, 0), Vector3(0.46, 0.1, 0.46)], [Vector3(0, 0.85, 0), Vector3(0.09, 1.7, 0.09)]]],
	["podest", Vector3(11.85, 0, 5.98), S, [[Vector3(0, 0.07, 0), Vector3(1.9, 0.14, 0.95)]]],
]
## Reszta mebli i dekoracji: [ścieżka, miejsce spodu (na środku), obrót, skala, czy ma kolizję].
const DECOR: Array = [
	[DIR, "lada", Vector3(12.3, 0, 10.75), N, 1.0, true],
	[MEBLE, "hoker_barowy", Vector3(12.3, 0, 11.42), 0.3, 0.9, true],
	[DIR, "potykacz", Vector3(8.95, 0, 8.85), E, 1.0, true],  # w hali, przed drzwiami
	[DIR, "wycieraczka", Vector3(10.3, 0.005, 10.0), E, 0.9, false],
	[DIR, "koszyki", Vector3(10.08, 0, 9.2), W, 0.95, true],
	[DIR, "paczki_poczta", Vector3(10.35, 0, 5.98), S, 0.82, true],
	[MEBLE, "krasnal", Vector3(13.2, 0, 10.18), -2.6, 0.7, true],
	[NEW, "traffic_cone", Vector3(10.3, 0, 7.75), 0.2, 0.42, true],
	[NEW, "traffic_cone", Vector3(10.22, 0, 8.65), 1.2, 0.42, true],
	# ściany
	[DIR, "szyld", Vector3(11.85, 2.62, 12.07), N, 1.0, false],
	[DIR, "kamera", Vector3(13.2, 3.2, 12.07), N, 1.0, false],
	[DIR, "tab_monitoring", Vector3(13.2, 2.62, 12.07), N, 1.1, false],
	[DIR, "tab_dni", Vector3(13.59, 2.66, 10.65), E, 0.9, false],
	[DIR, "tab_zwroty", Vector3(12.3, 0.13, 10.42), N, 0.95, false],
	[DIR, "tab_promocja", Vector3(9.81, 2.32, 9.98), W, 1.2, false],
	[DIR, "tab_bojler", Vector3(9.81, 2.05, 7.3), W, 1.0, false],
	[DIR, "tab_duze", Vector3(9.81, 3.0, 7.6), W, 1.0, false],
	[DIR, "tab_ekipa", Vector3(9.81, 0.98, 11.15), W, 0.75, false],
	[DIR, "plakat_kask", Vector3(9.81, 2.75, 11.5), W, 0.95, false],
	[DIR, "plakat_nogi", Vector3(9.81, 2.75, 10.85), W, 0.95, false],
	[DIR, "plakat_szef", Vector3(12.68, 1.35, 5.49), S, 0.95, false],
	[DIR, "kalendarz", Vector3(9.81, 1.62, 9.2), W, 0.85, false],
	[NEW, "fire_extinguisher", Vector3(9.93, 0.98, 9.12), W, 0.5, false],
	[MEBLE, "zegar_zakladowy", Vector3(9.81, 3.15, 9.98), W, 1.0, false],
	[MEBLE, "portret_prezesa", Vector3(9.81, 3.75, 11.2), W, 1.0, false],
	[MEBLE, "neon_lajk", Vector3(9.81, 4.2, 9.65), W, 1.0, false],
	# za ladą i po kątach
	[NEW, "barrel_blue", Vector3(13.28, 0, 11.45), 0.6, 0.62, true],
	[NEW, "trash_bin", Vector3(11.45, 0, 11.5), N, 0.42, true],
	[NEW, "step_ladder", Vector3(10.75, 0, 6.72), 0.5, 1.3, true],
	# pod sufitem
	[DIR, "girlanda", Vector3(11.7, 4.0, 7.3), S, 1.02, false],
	[DIR, "girlanda", Vector3(11.7, 4.0, 8.9), S, 1.02, false],
	[DIR, "girlanda", Vector3(11.7, 4.0, 10.5), S, 1.02, false],
	[DIR, "polka", Vector3(13.59, 3.4, 6.85), E, 1.45, false],
	[DIR, "polka", Vector3(13.59, 3.4, 10.65), E, 1.45, false],
	[NEW, "tires_stack", Vector3(13.33, 3.4, 6.1), 0.5, 0.48, false],
	[NEW, "box_taped", Vector3(13.33, 3.4, 6.7), 1.7, 0.5, false],
	[NEW, "tv_vintage", Vector3(13.33, 3.4, 7.4), E, 0.55, false],
	[NEW, "tote_yellow", Vector3(13.33, 3.4, 9.95), E, 0.5, false],
	[NEW, "speaker_box", Vector3(13.33, 3.4, 10.55), E, 0.5, false],
	[NEW, "box_open", Vector3(13.33, 3.4, 11.25), E, 0.5, false],
	# na ladzie, regałach i parapetach
	[NEW, "plant_cactus", Vector3(13.22, 0.975, 10.95), N, 0.3, false],
	[NEW, "pizza_boxes", Vector3(13.25, 1.94, 6.05), E, 0.42, false],
	[NEW, "radio_retro", Vector3(13.25, 1.94, 6.7), E, 0.42, false],
	[NEW, "plant_monstera", Vector3(13.25, 1.94, 7.55), 1.3, 0.55, false],
	[MEBLE, "puchar", Vector3(10.4, 2.54, 11.99), N, 0.9, false],
	[NEW, "plant_succulent", Vector3(11.35, 1.23, 5.42), S, 0.26, false],
	[NEW, "plant_fern", Vector3(11.95, 1.23, 5.42), S, 0.28, false],
]
const LAMPS: Array = [Vector3(12.5, 5.95, 6.9), Vector3(11.7, 5.95, 8.9), Vector3(12.5, 5.95, 10.7)]


func _ready() -> void:
	for m: Array in MOUNTS:
		var node: Node3D = _put(DIR % m[0], m[1], m[2], 1.0)
		var solid: StaticBody3D = _solid(node)
		for box: Array in m[3]:
			_box(solid, box[0], box[1])
	for d: Array in DECOR:
		var node: Node3D = _put(d[0] % d[1], d[2], d[3], d[4])
		var b: AABB = GearFx.mesh_bounds(node)
		if d[0] == NEW:  # te modele mają początek w środku
			node.position.y -= b.position.y * float(d[4])
		if d[5]:
			_box(_solid(node), b.get_center(), b.size * Vector3(0.94, 1.0, 0.94))
	for at: Vector3 in LAMPS:
		_put(DIR % "lampa", at, 0.0, 1.0)
		var light := OmniLight3D.new()
		light.position = at - Vector3(0, 2.72, 0)
		light.omni_range = 5.5
		light.light_energy = 1.1
		light.light_color = Color(1.0, 0.86, 0.62)
		add_child(light)
	_floor_mark(Rect2(OURS.x - 0.56, OURS.z - 0.6, 1.1, 1.2))


func _put(path: String, at: Vector3, turn: float, k: float) -> Node3D:
	var node: Node3D = (load(path) as PackedScene).instantiate()
	add_child(node)
	node.position = at
	node.rotation.y = turn
	node.scale = Vector3.ONE * k
	return node


func _solid(parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	body.position = parent.position
	body.rotation = parent.rotation
	body.set_meta("k", parent.scale.x)
	return body


## Skala idzie w rozmiar bryły, bo fizyka nie lubi przeskalowanych ciał.
func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var k: float = body.get_meta("k")
	shape.size = size * k
	cs.shape = shape
	cs.position = at * k
	body.add_child(cs)


## Żółta taśma na podłodze wokół miejsca na sprzęt ekipy.
func _floor_mark(r: Rect2) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("f2c230")
	mat.roughness = 0.9
	for side: Array in [[Vector2(r.get_center().x, r.position.y), Vector2(r.size.x, 0.07)], [Vector2(r.get_center().x, r.end.y), Vector2(r.size.x, 0.07)],
			[Vector2(r.position.x, r.get_center().y), Vector2(0.07, r.size.y)], [Vector2(r.end.x, r.get_center().y), Vector2(0.07, r.size.y)]]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(side[1].x, 0.006, side[1].y)
		mesh.material = mat
		mi.mesh = mesh
		mi.position = Vector3(side[0].x, 0.013, side[0].y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
