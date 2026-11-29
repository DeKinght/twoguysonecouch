extends "res://scripts/levels/level.gd"
## Siedziba firmy (baza między zleceniami): budynek z modelu 3D (Meshy AI) + wystrój.
##
## WYSTRÓJ DO EDYCJI RĘCZNEJ: wszystko, co stoi w siedzibie (budynek, okładziny ścian, lampy,
## meble, regały, dekoracje, kartony, drzwi, plakaty) jest w scenie scenes/levels/hq_layout.tscn
## (węzeł "Layout" w hq.tscn) - otwórz ją w edytorze i przestawiaj myszką. Kod robi tylko to,
## co musi działać w grze: kolizję budynku z jego siatki, komputer ze zleceniami w monitorze
## "PCMonitor", mruganie lamp (każde OmniLight3D z sąsiednim "Fixture"), miasto po zleceniu.
## Gdyby sceny Layout nie było, wystrój buduje się z kodu poniżej (tym samym kodem powstała
## scena - tools/bake_hq_layout.gd; NIE uruchamiaj go ponownie, bo nadpisze ręczne zmiany).
##
## Model: assets/models/hq/hq_building.glb, przygotowany skryptem
## tools/blender/prepare_hq_building.py (usunięta ściana między garażem a sklepem, roleta
## z otworu bramy i wtopione w model drobiazgi; skala i obrót do układu poziomu).
## Kolizja budynku = dokładnie jego siatka (trimesh), więc hitboxy zgadzają się ze ścianami.
##
## Rzut (x w prawo = wschód, z w dół = południe), wymiary wnętrza w metrach:
##
##   z=3,5   ┌──────────── GARAŻ (sufit 7,5 m) ──────────────────┐ x=10,2
##           │ skrzynia  regał z kartonami     stół warsztatowy   │
##   BRAMA   │ ┌─────────── miejsce na busa ───────────┐          │
##   (x=0,   │ │                                        │  pachołki│
##   z 4,7-  │ └────────────────────────────────────────┘          │
##   10,4)   │ kartony do noszenia                                 │
##   z=12    └──┬────────── przejście (dawna ściana) ───────────┬──┘
##              │ półka                              regał      │
##              │ SKLEPU      kanapa                            │
##              ├─────┐       (dywan)                  biurko   │
##              │ WC  drzwi   TV na kartonach          z PC     │
##   z=18,9     └─────┴─────────────────────────────────────────┘ x=9,6
##             x=2,0     dawny sklep (sufit 6,3 m)
##
## Tekstury i plakaty są opcjonalne - jeśli pliki istnieją, podpinają się same:
##   res://assets/textures/hq_floor.(png|jpg)   posadzka
##   res://assets/textures/hq_wall.(png|jpg)    ściany wewnątrz (panele na ścianach modelu) i WC
##   res://assets/textures/hq_ceiling.(png|jpg) sufity
##   res://assets/textures/garage_door.(png|jpg) brama garażowa
##   res://assets/posters/poster_1..9.(png|jpg) plakaty (pionowe 2:3)

const ITEM_SCENE: PackedScene = preload("res://scenes/items/grabbable.tscn")
const FURNITURE: String = "res://assets/models/furniture/%s.glb"
const BUILDING_MODEL: String = "res://assets/models/hq/hq_building.glb"

## Wnętrze (wewnętrzne powierzchnie ścian, zmierzone na siatce budynku).
const GARAGE_X0: float = 1.3
const GARAGE_X1: float = 10.17
const GARAGE_Z0: float = 3.53       ## północna ściana garażu
const GARAGE_Z1: float = 11.8       ## południowa krawędź garażu (dalej przejście)
const GARAGE_CEIL: float = 7.53
const SHOP_X0: float = 2.01
const SHOP_X1: float = 9.58
const SHOP_Z0: float = 12.5
const SHOP_Z1: float = 18.86        ## południowa ściana
const SHOP_CEIL: float = 6.27
const WALL_H: float = SHOP_CEIL     ## ścianki działowe (WC) sięgają sufitu sklepu
const T: float = 0.2                ## grubość ścianek działowych
const DOOR_H: float = 2.1
## Otwór bramy garażowej: od-do (Z), wysokość i położenie skrzydła (X, w grubości ściany).
## Dostawczak ma 2,8 m szerokości i 3,05 m wysokości.
const GATE_Z0: float = 4.5     ## skrzydło zachodzi lekko w ściany (otwór: 4,6-10,75)
const GATE_Z1: float = 10.85
const GATE_H: float = 5.33
const GATE_X: float = 1.0
## WC w południowo-zachodnim rogu dawnego sklepu.
const WC_X1: float = 4.1
const WC_Z0: float = 16.8

const COL_WALL: Color = Color(0.86, 0.84, 0.79)
const COL_FLOOR: Color = Color(0.56, 0.56, 0.54)
## Skala tekstury posadzki: obrazek (2 x 2 płyty) powtarza się co 1 / FLOOR_UV m - płyty po 2 m.
const FLOOR_UV: float = 0.25
## Tekstura ścian wewnątrz (hq_wall): powtarza się co 1 / WALL_UV m.
const WALL_UV: float = 0.6  # cegły (4 w rzędzie na obrazku) ~0,4 x 0,17 m
## Tekstura sufitu (hq_ceiling, 2 x 4 płyty): powtarza się co 1 / CEILING_UV m - płyty ~2 x 1 m.
const CEILING_UV: float = 0.25
## Wewnętrzna powierzchnia zachodniej ściany garażu i nadproża nad przejściem do sklepu.
const GARAGE_WEST_X: float = 1.33
## Okładzina ścian (panele z teksturą) stoi tyle przed ścianą modelu - nierówna siatka z AI
## nigdzie przez nią nie przebija. Wszystko, co wisi na ścianach lub stoi przy nich, jest
## odsunięte o tyle samo.
const SKIN: float = 0.07
const LINTEL_Z: float = 11.86
const COL_GROUND: Color = Color(0.33, 0.5, 0.29)
const COL_ASPHALT: Color = Color(0.2, 0.2, 0.22)
const COL_GARAGE: Color = Color(0.55, 0.12, 0.12)
const COL_RACK: Color = Color(0.95, 0.72, 0.15)      ## żółte regały
const COL_RACK_SHELF: Color = Color(0.42, 0.42, 0.45)
const COL_WOOD: Color = Color(0.55, 0.38, 0.22)
const COL_PAINT: Color = Color(1.0, 0.85, 0.2)
## Jak gęsto stoją kartony na regałach (0..1).
const RACK_FILL: float = 0.28
## Jak często zamiast pustego miejsca na regale stoi drobiazg (0..1).
const RACK_DECOR: float = 0.18
## Dekoracje mają losową wielkość z tego zakresu (1.0 = 100 %, 2.0 = 200 %).
const DECOR_SCALE_MIN: float = 1.4
const DECOR_SCALE_MAX: float = 2.0

## Kolor świetlówek (ciepły, żółtawy) i ich losowe mruganie.
const LAMP_COLOR: Color = Color(1.0, 0.82, 0.52)
const FLICKER_MIN: float = 3.0
const FLICKER_MAX: float = 7.0
const FLICKER_OFF: float = 0.5
## Lampy wiszą na linkach pod wysokim sufitem: oprawa na tej wysokości (nad otwartą bramą,
## która leży poziomo na wysokości GATE_H), ale co najmniej 1,2 m pod sufitem.
const LAMP_HEIGHT: float = 5.9

## Plakaty: [pozycja środka, obrót Y (w stronę pokoju), roboczy tytuł]
const POSTERS: Array = [
	[Vector3(3.9, 3.3, GARAGE_Z0 + SKIN + 0.02), 0.0, "Lift with your back"],
	[Vector3(5.75, 3.3, GARAGE_Z0 + SKIN + 0.02), 0.0, "Days without an incident"],
	[Vector3(7.3, 2.4, SHOP_Z1 - SKIN - 0.02), PI, "Employee of the month"],
	[Vector3(GARAGE_X1 - SKIN - 0.02, 2.4, 10.6), -PI / 2.0, "Fragile is just a suggestion"],
	[Vector3(SHOP_X1 - SKIN - 0.02, 2.4, 16.0), -PI / 2.0, "Wanted: pivot"],
	[Vector3(SHOP_X0 + SKIN + 0.02, 2.9, 15.6), PI / 2.0, "The Stairs 2"],
	[Vector3(3.0, 2.9, WC_Z0 - T * 0.5 - 0.01), PI, "Restroom"],
	[Vector3(WC_X1 + T * 0.5 + 0.01, 2.0, 17.8), PI / 2.0, "Your back belongs to the company"],
	[Vector3(SHOP_X0 + SKIN + 0.02, 2.9, 13.4), PI / 2.0, "Shop"],
]

var _geo: Node3D
var _layout: Node3D
var _items_root: Node3D
var _materials: Dictionary = {}
## Świetlówki: [OmniLight3D, siatka oprawy] - do mrugania.
var _lamps: Array = []
## Dekoracje-przedmioty (Decor1, Decor2... - stałe nazwy dla sieci).
var _decor_root: Node3D
var _decor_count: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var layout := get_node_or_null("Layout") as Node3D
	if layout == null:  # brak ręcznie ułożonej sceny - budujemy wystrój z kodu
		layout = Node3D.new()
		layout.name = "Layout"
		add_child(layout)
		build_layout(layout)
	_setup_runtime(layout)
	_tune_rendering()
	super()
	if multiplayer.is_server():
		_schedule_flicker()


## Cały wystrój siedziby w `root`, w sekcjach (Building, Garage, Office...). Ten sam układ
## u wszystkich graczy (stałe ziarno). attach_items = false: Decor i Items zostają poza
## drzewem (do zapisu sceny przez tools/bake_hq_layout.gd).
func build_layout(root: Node3D, attach_items: bool = true) -> void:
	_rng.seed = 1337
	_layout = root
	_decor_root = Node3D.new()
	_decor_root.name = "Decor"
	_items_root = Node3D.new()
	_items_root.name = "Items"
	if attach_items:
		root.add_child(_decor_root)
		root.add_child(_items_root)
	for step: Array in [["Ground", _build_ground], ["Building", _build_building], ["WallSkin", _build_wall_skin],
			["Walls", _build_walls], ["Lamps", _build_lights], ["Lounge", _build_lounge], ["Office", _build_office],
			["Racks", _build_racks], ["Garage", _build_garage], ["Shop", _build_shop], ["Toilet", _build_toilet],
			["Garage", _build_decor], ["Posters", _build_posters]]:
		_geo = root.get_node_or_null(String(step[0])) as Node3D
		if _geo == null:
			_geo = Node3D.new()
			_geo.name = step[0]
			root.add_child(_geo)
		(step[1] as Callable).call()
	_build_items()


## To, co w scenie zapisać się nie da: kolizja budynku z siatki, komputer, lista lamp.
func _setup_runtime(layout: Node3D) -> void:
	var building := layout.find_child("HQBuilding", true, false) as Node3D
	if building != null:
		for node: Node in building.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			mi.create_trimesh_collision()
			# Siatka z generatora ma część ścianek odwróconych - cień z obu stron, inaczej słońce
			# przebija przez dach do środka.
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_lamps.clear()
	for node: Node in layout.find_children("*", "OmniLight3D", true, false):
		_lamps.append([node, node.get_parent().get_node_or_null("Fixture")])
	var monitor := layout.find_child("PCMonitor", true, false) as Node3D
	if monitor != null:
		# Komputer ze zleceniami w monitorze (E = usiądź). Stała nazwa = ta sama ścieżka RPC u wszystkich.
		var pc := JobComputer.new()
		pc.name = "Computer"
		add_child(pc)
		pc.global_transform = monitor.global_transform
		var m: Vector3 = monitor.get_meta("size", Vector3.ZERO)
		if m == Vector3.ZERO:
			m = _mesh_aabb(monitor, monitor).size
		pc.setup(Vector2(m.x * 0.86, m.y * 0.56), Vector3(0.0, m.y * 0.6, m.z * 0.5 - 0.035))
		pc.gate = layout.find_child("GarageDoor", true, false) as Door
		pc.inside_check = _is_inside_hq
		# Po przyjęciu zlecenia wokół Siedziby powstaje losowe miasto (to samo u wszystkich).
		pc.state_changed.connect(func() -> void: _on_job_state(pc))


# --- Budynek --------------------------------------------------------------------------

func _build_ground() -> void:
	_aabb(Vector3(-40, -0.5, -30), Vector3(60, 0, 40), COL_GROUND)                     # trawa
	_box(Vector3(-5.0, 0.003, 7.58), Vector3(10.0, 0.006, 5.0), COL_ASPHALT, 0.0, false)  # podjazd


## Model budynku z kolizją dokładnie po siatce (ściany, podłoga, sufity, dach).
func _build_building() -> void:
	if not ResourceLoader.exists(BUILDING_MODEL):
		push_warning("Brak modelu Siedziby: %s" % BUILDING_MODEL)
		return
	var building: Node3D = (load(BUILDING_MODEL) as PackedScene).instantiate()
	building.name = "HQBuilding"  # kolizję z siatki dokłada _setup_runtime
	building.position.y = 0.005  # podłoga minimalnie nad trawą (bez migotania)
	_geo.add_child(building)
	# Posadzka na podłodze modelu (tekstura z generatora miała na podłodze czarne plamy).
	# Tylko wygląd - kolizja podłogi to siatka budynku.
	var floor_tex: String = "res://assets/textures/hq_floor"
	_box(Vector3((GARAGE_X0 + GARAGE_X1) * 0.5, 0.012, (GARAGE_Z0 + SHOP_Z0) * 0.5),
			Vector3(GARAGE_X1 - GARAGE_X0, 0.006, SHOP_Z0 - GARAGE_Z0), COL_FLOOR, 0.0, false, floor_tex, FLOOR_UV)
	_box(Vector3((SHOP_X0 + SHOP_X1) * 0.5, 0.012, (SHOP_Z0 + SHOP_Z1) * 0.5),
			Vector3(SHOP_X1 - SHOP_X0, 0.006, SHOP_Z1 - SHOP_Z0), COL_FLOOR, 0.0, false, floor_tex, FLOOR_UV)
	# Po usunięciu ściany między garażem a sklepem: łata w podłodze (szpara między bryłami)
	# i strop nad przejściem (między ścianami była szczelina do nieba).
	_aabb(Vector3(GARAGE_X0, -0.2, GARAGE_Z1 - 0.1), Vector3(GARAGE_X1, 0.005, SHOP_Z0 + 0.1), COL_FLOOR)
	_aabb(Vector3(GARAGE_X0, SHOP_CEIL - 0.02, GARAGE_Z1 - 0.1), Vector3(GARAGE_X1, SHOP_CEIL + 0.2, SHOP_Z0 + 0.1),
			COL_WALL)


## Nowy wygląd wnętrza: cienkie panele z teksturami hq_wall (ściany) i hq_ceiling (sufity) tuż
## przed powierzchniami modelu (tylko wygląd - kolizja to siatka budynku). Plakaty i półki
## wiszą przed panelami.
func _build_wall_skin() -> void:
	var tex: String = "res://assets/textures/hq_wall"
	var d: float = SKIN * 0.5  # środek okładziny; sama okładzina ma grubość SKIN (od ściany do d * 2)
	var panel := func(a: Vector3, b: Vector3) -> void:
		var size: Vector3 = (b - a).abs()
		for i in 3:  # oś, w której panel jest płaski, dostaje grubość okładziny
			if size[i] < 0.001:
				size[i] = SKIN
		_box((a + b) * 0.5, size, COL_WALL, 0.0, false, tex, WALL_UV)
	# Garaż: północ, wschód, zachód (wokół bramy), południe (nadproże i końcówki ścian).
	panel.call(Vector3(GARAGE_WEST_X, 0, GARAGE_Z0 + d), Vector3(GARAGE_X1, GARAGE_CEIL, GARAGE_Z0 + d))
	panel.call(Vector3(GARAGE_X1 - d, 0, GARAGE_Z0), Vector3(GARAGE_X1 - d, GARAGE_CEIL, LINTEL_Z))
	panel.call(Vector3(GARAGE_WEST_X + d, 0, GARAGE_Z0), Vector3(GARAGE_WEST_X + d, GARAGE_CEIL, GATE_Z0 + 0.1))
	panel.call(Vector3(GARAGE_WEST_X + d, 0, GATE_Z1 - 0.1), Vector3(GARAGE_WEST_X + d, GARAGE_CEIL, LINTEL_Z))
	panel.call(Vector3(GARAGE_WEST_X + d, GATE_H, GATE_Z0), Vector3(GARAGE_WEST_X + d, GARAGE_CEIL, GATE_Z1))
	panel.call(Vector3(GARAGE_WEST_X, SHOP_CEIL, LINTEL_Z - d), Vector3(GARAGE_X1, GARAGE_CEIL, LINTEL_Z - d))
	# Dawny sklep: południe, wschód, zachód.
	panel.call(Vector3(SHOP_X0, 0, SHOP_Z1 - d), Vector3(SHOP_X1, SHOP_CEIL, SHOP_Z1 - d))
	panel.call(Vector3(SHOP_X1 - d, 0, SHOP_Z0), Vector3(SHOP_X1 - d, SHOP_CEIL, SHOP_Z1))
	panel.call(Vector3(SHOP_X0 + d, 0, SHOP_Z0), Vector3(SHOP_X0 + d, SHOP_CEIL, SHOP_Z1))
	# Sufity: garaż, strop nad przejściem, dawny sklep (pod sufitami modelu).
	var ceil_tex: String = "res://assets/textures/hq_ceiling"
	# 4 cm pod sufitem modelu - jego spód nie jest idealnie płaski (różnice ~2 cm).
	var ceiling := func(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
		_box(Vector3((x0 + x1) * 0.5, y - 0.04, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.004, z1 - z0), COL_WALL,
				0.0, false, ceil_tex, CEILING_UV)
	ceiling.call(GARAGE_WEST_X, GARAGE_X1, GARAGE_Z0, LINTEL_Z, GARAGE_CEIL)
	ceiling.call(GARAGE_WEST_X, GARAGE_X1, LINTEL_Z, SHOP_Z0 + 0.05, SHOP_CEIL - 0.02)
	ceiling.call(SHOP_X0, SHOP_X1, SHOP_Z0, SHOP_Z1, SHOP_CEIL)
	# Końce ścian po bokach przejścia: model ma tam puste wnętrze ściany (dało się do niego
	# zajrzeć i wejść) - pełne bryły z kolizją.
	_aabb(Vector3(GARAGE_WEST_X, 0, LINTEL_Z), Vector3(SHOP_X0, SHOP_CEIL, SHOP_Z0 + 0.05), COL_WALL, tex, WALL_UV)
	_aabb(Vector3(SHOP_X1, 0, LINTEL_Z), Vector3(GARAGE_X1, SHOP_CEIL, SHOP_Z0 + 0.05), COL_WALL, tex, WALL_UV)


## Ścianki działowe WC (reszta ścian to model budynku).
func _build_walls() -> void:
	_wall(true, WC_Z0, SHOP_X0, WC_X1 + T * 0.5, [[2.4, 3.4, 0.0, DOOR_H]])
	_wall(false, WC_X1, WC_Z0, SHOP_Z1)


func _build_lights() -> void:
	var garage: Array[Vector3] = [Vector3(3.6, 0, 5.6), Vector3(7.6, 0, 5.6), Vector3(3.6, 0, 9.9), Vector3(7.6, 0, 9.9)]
	for i in garage.size():
		_ceiling_light(garage[i], GARAGE_CEIL, 10.0, 1.6, i < 2)
	for at: Vector3 in [Vector3(4.6, 0, 14.4), Vector3(7.8, 0, 14.4), Vector3(6.4, 0, 17.4)]:
		_ceiling_light(at, SHOP_CEIL, 8.0, 1.3, false)
	_ceiling_light(Vector3(3.0, 0, 17.9), SHOP_CEIL, 4.0, 0.8, false)   # WC


# --- Strefy z rzutu ------------------------------------------------------------------

## Kanapa naprzeciw telewizora stojącego na kartonach (pod południową ścianą dawnego sklepu).
func _build_lounge() -> void:
	var tv_x: float = 6.2
	_prop("rugRectangle", Vector3(tv_x, 0.0, 17.3), 0.0, 3.2, false)
	_wersalka(Vector3(tv_x, 0.0, 16.0), 0.0)  # przodem do telewizora (na południe)

	var box_top: float = 0.0
	for dx: float in [-0.77, 0.0, 0.77]:
		var box := _prop(BoxCatalog.path(["box_bedroom", "box_basement", "box_arrows"][int((tv_x + dx) * 10) % 3]),
				Vector3(tv_x + dx, 0.0, SHOP_Z1 - 0.5), _rng.randf_range(-0.08, 0.08), 0.75)
		_back_to_wall(box, SHOP_Z1 - SKIN)
		box_top = _size(box).y
	var tv := _prop("televisionModern", Vector3(tv_x, box_top, SHOP_Z1 - 0.5), PI, 1.9)
	_back_to_wall(tv, SHOP_Z1 - SKIN)


## Klasyczna wersalka z PRL-u: kanciasta, z boczkami i dwiema poduchami.
## Każda część ma własny hitbox, więc da się na niej usiąść/wskoczyć i nic nie wisi w powietrzu.
## Lokalnie: szerokość wzdłuż X, przód w stronę +Z (obrót rot_y kieruje ją do telewizora).
func _wersalka(pos: Vector3, rot_y: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Wersalka"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = rot_y
	_geo.add_child(body)

	var fabric := Color(0.58, 0.34, 0.2)       # brązowo-rudy plusz
	var cushion := Color(0.66, 0.4, 0.24)
	var base := Color(0.32, 0.2, 0.13)
	var half_w: float = 0.95                   # pół szerokości bez boczków
	var arm: float = 0.16
	var depth: float = 0.9
	var back_d: float = 0.22                   # grubość oparcia

	# Skrzynia (podstawa na pościel) i nóżki.
	_part(body, Vector3(0, 0.23, 0), Vector3(half_w * 2.0, 0.3, depth), base)
	for x: float in [-half_w - arm * 0.5, half_w + arm * 0.5]:
		for z: float in [-depth * 0.5 + 0.06, depth * 0.5 - 0.06]:
			_part(body, Vector3(x, 0.04, z), Vector3(0.06, 0.08, 0.06), Color(0.15, 0.1, 0.07), false)
	# Siedzisko: dwie poduchy.
	var seat_d: float = depth - back_d
	for side: float in [-1.0, 1.0]:
		_part(body, Vector3(side * half_w * 0.5, 0.45, back_d * 0.5), Vector3(half_w - 0.02, 0.14, seat_d), cushion)
	# Oparcie: skrzynia + dwie poduchy.
	_part(body, Vector3(0, 0.62, -depth * 0.5 + back_d * 0.5), Vector3(half_w * 2.0, 0.5, back_d), fabric)
	for side: float in [-1.0, 1.0]:
		_part(body, Vector3(side * half_w * 0.5, 0.66, -depth * 0.5 + back_d + 0.06),
				Vector3(half_w - 0.04, 0.34, 0.12), cushion)
	# Boczki.
	for side: float in [-1.0, 1.0]:
		_part(body, Vector3(side * (half_w + arm * 0.5), 0.36, 0), Vector3(arm, 0.56, depth), fabric)


## Część mebla: siatka + (opcjonalnie) jej własny hitbox w tym samym ciele.
func _part(body: StaticBody3D, center: Vector3, size: Vector3, color: Color, collide: bool = true) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = _material(color)
	mesh.position = center
	body.add_child(mesh, true)
	if collide:
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.position = center
		body.add_child(shape, true)


## Biurko z komputerem (wybór zleceń) - tyłem do wschodniej ściany dawnego sklepu.
## Układ liczony w lokalnym układzie biurka: X wzdłuż blatu, -Z = ściana za biurkiem.
func _build_office() -> void:
	var rot: float = -PI / 2.0                   # przód biurka na zachód (do pokoju)
	var desk_basis := Basis(Vector3.UP, rot)
	var desk_z: float = 17.8
	var desk := _prop("desk", Vector3(SHOP_X1 - 0.5, 0.0, desk_z), rot, 2.0)
	var depth: float = _size(desk).z if desk != null else 1.0
	var origin := Vector3(SHOP_X1 - SKIN - depth * 0.5, 0.0, desk_z)
	if desk != null:
		desk.position = origin
	var top: float = _size(desk).y if desk != null else 0.75
	var at := func(lx: float, ly: float, lz: float) -> Vector3: return origin + desk_basis * Vector3(lx, ly, lz)

	var monitor := _prop("computerScreen", at.call(-0.35, top, -0.15), rot + 0.12, 0.7, false)
	if monitor != null:
		monitor.name = "PCMonitor"  # w tym monitorze działa komputer ze zleceniami
	_prop("computerScreen", at.call(0.4, top, -0.15), rot - 0.12, 0.7, false)
	_prop("computerKeyboard", at.call(0.0, top, 0.2), rot, 0.5, false)
	_prop("computerMouse", at.call(0.5, top, 0.22), rot, 0.1, false)
	_prop("radio", at.call(-0.85, top, -0.1), rot - 0.2, 0.4, false)
	_prop("chairDesk", at.call(0.0, 0.0, depth * 0.5 + 0.35), rot + PI + 0.15, 0.7)
	_prop("pottedPlant", Vector3(SHOP_X1 - 0.35, 0.0, 16.4), 0.0, 0.6)
	# Drobiazgi na biurku.
	_decor("mug", at.call(0.8, top, 0.05), 0.4)
	_decor("plant_succulent", at.call(-0.8, top, 0.2), 0.0)
	_decor("photo_frame", at.call(0.85, top, -0.25), rot - 0.25)

	_marker("JobComputer", at.call(0.0, 0.0, depth * 0.5 + 0.9))
	_sign("JOB BOARD", at.call(0.0, 2.0, -0.4))


var world: WorldGenerator


## Cienie bez marnowania: patrz RenderTuning.
func _tune_rendering() -> void:
	RenderTuning.tune_sun(get_node_or_null("Sun") as DirectionalLight3D)
	for light in find_children("*", "OmniLight3D", true, false):
		RenderTuning.tune_lamp(light)
	RenderTuning.mark_interior(self, AABB(Vector3(GARAGE_X0, -0.2, GARAGE_Z0),
			Vector3(GARAGE_X1 - GARAGE_X0, GARAGE_CEIL, SHOP_Z1 - GARAGE_Z0)))


## Wnętrze Siedziby (garaż + dawny sklep) - tu muszą być wszyscy, żeby zakończyć zlecenie.
func _is_inside_hq(p: Vector3) -> bool:
	return AABB(Vector3(GARAGE_X0, -1.0, GARAGE_Z0), Vector3(GARAGE_X1 - GARAGE_X0, GARAGE_CEIL + 1.0,
			SHOP_Z1 - GARAGE_Z0)).has_point(p)


## Przyjęte zlecenie: miasto wokół Siedziby + przebieg zlecenia (JobSession "World/Job").
## Zakończone (accepted_job puste): miasto znika razem z meblami i ruchem ulicznym.
func _on_job_state(pc: JobComputer) -> void:
	if pc.accepted_job == "":
		if world != null:
			world.name = "WorldOld"  # nowe miasto może powstać, zanim to zniknie - nazwa "World" wolna
			world.queue_free()
			world = null
			pc.session = null
		return
	if world != null or pc.world_seed == 0:
		return
	var job: Dictionary = JobCatalog.get_job(pc.accepted_job)
	world = WorldGenerator.new()
	world.name = "World"
	world.job = job
	add_child(world)
	world.generate(pc.world_seed)
	var session := JobSession.new()
	session.name = "Job"
	var required: Array[Grabbable] = []
	for item: Grabbable in world.target_items:
		if item.required:
			required.append(item)
	session.setup(job, world.destination_house.delivery_zone if world.destination_house != null else null,
			required)
	world.add_child(session)
	pc.session = session


## Żółte regały dekoracyjne pełne kartonów.
func _build_racks() -> void:
	_rack(2.9, 6.6, GARAGE_Z0 + SKIN + 0.03, GARAGE_Z0 + SKIN + 1.13, 2.6, 5)   # garaż, pod północną ścianą
	_rack(SHOP_X1 - SKIN - 0.78, SHOP_X1 - SKIN - 0.03, 12.75, 15.3)            # dawny sklep, pod wschodnią ścianą


## Brama, miejsce na auto i stół warsztatowy (ulepszenia pojazdu).
func _build_garage() -> void:
	# Brama garażowa: zawias u góry otworu, na E skrzydło unosi się pod sufit (do środka).
	var gate := Door.new()
	gate.name = "GarageDoor"
	var gate_w: float = GATE_Z1 - GATE_Z0
	gate.position = Vector3(GATE_X, GATE_H, (GATE_Z0 + GATE_Z1) * 0.5)
	# Otwarta brama leży poziomo pod sufitem (na wysokości zawiasu), więc nie zahacza o auto.
	gate.open_rotation = Vector3(0.0, 0.0, PI * 0.5)
	gate.duration = 1.6
	gate.label_closed = "Otwórz bramę"
	gate.label_open = "Zamknij bramę"
	# Tekstura bramy przyczepiona do skrzydła (nie do świata), żeby nie "pływała" przy otwieraniu.
	var gate_mat := StandardMaterial3D.new()
	var gate_tex: Texture2D = UITheme.load_texture("res://assets/textures/garage_door.png")
	if gate_tex != null:
		gate_mat.albedo_texture = gate_tex
		gate_mat.uv1_triplanar = true
		gate_mat.uv1_scale = Vector3.ONE / 3.0  # tekstura co 3 m = żeberka ~19 cm
	else:
		gate_mat.albedo_color = COL_GARAGE
	# Skrzydło buduje się samo z tych ustawień (widać je też w edytorze).
	gate.panel_size = Vector3(0.1, GATE_H, gate_w)
	gate.panel_offset = Vector3(0.0, -GATE_H * 0.5, 0.0)
	gate.panel_material = gate_mat
	_geo.add_child(gate)

	# Miejsce na auto: żółte linie na posadzce (na osi bramy).
	var x0: float = 1.6
	var x1: float = 8.4
	var z0: float = 5.75
	var z1: float = 9.41
	for line: Array in [[x0, z0, x1, z0 + 0.1], [x0, z1 - 0.1, x1, z1], [x1 - 0.1, z0, x1, z1]]:
		_box(Vector3((line[0] + line[2]) * 0.5, 0.012, (line[1] + line[3]) * 0.5),
				Vector3(line[2] - line[0], 0.01, line[3] - line[1]), COL_PAINT, 0.0, false)
	_marker("CarSpot", Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5))
	var floor_label := Label3D.new()
	floor_label.text = "VAN PARKING"
	floor_label.font = TextFit.font(false)
	floor_label.pixel_size = 0.01
	floor_label.modulate = Color(COL_PAINT, 0.85)
	floor_label.rotation = Vector3(-PI / 2.0, PI / 2.0, 0.0)
	floor_label.position = Vector3(7.5, 0.02, (z0 + z1) * 0.5)
	floor_label.name = "FloorLabel"
	_geo.add_child(floor_label)

	# Stół warsztatowy pod północną ścianą: blat na nogach + półka, tablica na narzędzia na ścianie.
	var bx0: float = 6.95
	var bx1: float = 10.05
	var bz0: float = GARAGE_Z0 + SKIN + 0.02
	var bz1: float = GARAGE_Z0 + SKIN + 1.13
	_aabb(Vector3(bx0, 0.88, bz0), Vector3(bx1, 0.96, bz1), COL_WOOD)
	_aabb(Vector3(bx0 + 0.08, 0.2, bz0 + 0.08), Vector3(bx1 - 0.08, 0.24, bz1 - 0.08), COL_WOOD.darkened(0.2))
	for corner: Vector2 in [Vector2(bx0 + 0.08, bz0 + 0.08), Vector2(bx1 - 0.08, bz0 + 0.08),
			Vector2(bx0 + 0.08, bz1 - 0.08), Vector2(bx1 - 0.08, bz1 - 0.08)]:
		_aabb(Vector3(corner.x - 0.04, 0.0, corner.y - 0.04), Vector3(corner.x + 0.04, 0.88, corner.y + 0.04),
				Color(0.25, 0.25, 0.27))
	var board_z: float = GARAGE_Z0 + SKIN + 0.03
	_box(Vector3((bx0 + bx1) * 0.5, 1.75, board_z), Vector3(bx1 - bx0 - 0.2, 1.2, 0.03), Color(0.78, 0.66, 0.48), 0.0, false)
	for i in 8:  # zarysy narzędzi na tablicy
		var tx: float = bx0 + 0.45 + i * 0.32
		var tool_h: float = _rng.randf_range(0.25, 0.55)
		_box(Vector3(tx, 1.75 + _rng.randf_range(-0.2, 0.2), board_z + 0.02), Vector3(0.07, tool_h, 0.03),
				Color(0.18, 0.18, 0.2), 0.0, false)
	# Skrzynka narzędziowa i imadło na blacie.
	_aabb(Vector3(bx0 + 0.25, 0.96, bz0 + 0.2), Vector3(bx0 + 0.8, 1.2, bz0 + 0.7), Color(0.8, 0.15, 0.12))
	_aabb(Vector3(bx1 - 0.6, 0.96, bz0 + 0.3), Vector3(bx1 - 0.3, 1.15, bz0 + 0.6), Color(0.3, 0.35, 0.42))
	_marker("Workbench", Vector3((bx0 + bx1) * 0.5, 0.0, bz1 + 0.7))
	_sign("WORKSHOP\nvan upgrades (soon)", Vector3((bx0 + bx1) * 0.5, 2.75, bz0 + 0.4))


## Sklep: długa drewniana półka wzdłuż zachodniej ściany, przodem na wschód,
## z przedmiotami do kupienia (na razie zapychacze).
func _build_shop() -> void:
	var x0: float = SHOP_X0 + SKIN + 0.02
	var x1: float = SHOP_X0 + SKIN + 0.76
	var z0: float = 12.75
	var z1: float = 16.55
	var levels: Array[float] = [0.1, 0.65, 1.2, 1.75]
	for y in levels:
		_aabb(Vector3(x0, y - 0.04, z0), Vector3(x1, y, z1), COL_WOOD)
	for i in 5:
		var pz: float = lerpf(z0 + 0.03, z1 - 0.03, i / 4.0)
		_aabb(Vector3(x0, 0.0, pz - 0.03), Vector3(x1, 2.0, pz + 0.03), COL_WOOD.darkened(0.25))

	var goods: Array[String] = ["lampSquareTable", "radio", "speakerSmall", "plantSmall1", "toaster",
			"kitchenBlender", "books", "kitchenCoffeeMachine", "plantSmall2", "laptop", "plantSmall3"]
	var xc: float = (x0 + x1) * 0.5
	var gi: int = 0
	for li in 3:
		var y: float = levels[li]
		var z: float = z0 + 0.5
		while z < z1 - 0.35:
			var prop := _prop(goods[gi % goods.size()], Vector3(xc, y, z), PI / 2.0 + _rng.randf_range(-0.2, 0.2), 0.42, false)
			gi += 1
			if prop != null:
				var tag := Label3D.new()
				tag.text = "PRICE ???"
				tag.font = TextFit.font(false)
				tag.pixel_size = 0.0025
				tag.modulate = COL_PAINT
				tag.rotation.y = PI / 2.0
				tag.position = Vector3(x1 + 0.01, y + 0.05, z)
				tag.name = "PriceTag"
				_geo.add_child(tag, true)
			z += 0.95
	_marker("Shop", Vector3(x1 + 1.0, 0.0, (z0 + z1) * 0.5))
	_sign("SHOP\n(soon)", Vector3(x1 + 0.2, 2.5, (z0 + z1) * 0.5))


func _build_toilet() -> void:
	# Drzwi do WC (zawias przy krawędzi otworu, otwierają się do łazienki).
	_door("DoorWC", Vector3(2.4, 0.0, WC_Z0), PI / 2.0, 1.0)
	var toilet := _prop("toilet", Vector3(3.0, 0.0, SHOP_Z1 - 0.4), PI, 0.55)
	_back_to_wall(toilet, SHOP_Z1 - SKIN)
	var sink := _prop("bathroomSink", Vector3(SHOP_X0 + 0.4, 0.0, 17.6), PI / 2.0, 0.6)
	if sink != null:
		sink.position.x = SHOP_X0 + SKIN + _size(sink).z * 0.5  # plecami do zachodniej ściany
	_prop("trashcan", Vector3(3.75, 0.0, SHOP_Z1 - 0.3), 0.0, 0.3)


## Dekoracje (scenes/props/decor): narzędzia na warsztacie, półki ścienne z drobiazgami,
## rośliny, pachołki przy miejscu na busa, kula dyskotekowa nad kanapą.
func _build_decor() -> void:
	# Warsztat: narzędzia na blacie (y 0,96) i na dolnej półce (y 0,24).
	var bz: float = GARAGE_Z0 + SKIN + 0.6
	_decor("tool_hammer", Vector3(7.9, 0.96, bz), 0.3)
	_decor("tool_wrench", Vector3(8.35, 0.96, bz + 0.1), -0.4)
	_decor("tool_screwdriver", Vector3(8.75, 0.96, bz), 0.2)
	_decor("tool_drill", Vector3(9.05, 0.96, bz + 0.1), PI)
	_decor("tool_tape_measure", Vector3(7.55, 0.96, bz + 0.25), 0.5)
	_decor("thermos", Vector3(8.05, 0.96, bz - 0.25), 0.0)
	_decor("hard_hat", Vector3(9.75, 0.96, bz + 0.1), 0.6)
	_decor("tool_saw", Vector3(9.5, 0.24, bz), PI / 2.0)
	_decor("paint_can_red", Vector3(7.25, 0.24, bz), 0.0)
	_decor("paint_can_blue", Vector3(7.7, 0.24, bz + 0.05), 1.0)
	_decor("paint_can_white", Vector3(8.2, 0.24, bz), 2.0)

	# Półki ścienne: [drobiazg, przesunięcie wzdłuż półki]
	_wall_shelf(Vector3(SHOP_X1 - SKIN - 0.21, 1.57, 18.2), -PI / 2.0,          # nad biurkiem
			[["globe", -0.35], ["trophy", 0.0], ["alarm_clock", 0.35]])
	_wall_shelf(Vector3(4.6, 1.37, SHOP_Z1 - SKIN - 0.21), PI,                  # obok telewizora
			[["rubik_cube", -0.35], ["snow_globe", 0.0], ["lava_lamp", 0.35]])
	_wall_shelf(Vector3(SHOP_X0 + SKIN + 0.21, 1.25, 18.3), PI / 2.0,            # w WC
			[["duck_rubber", -0.25], ["flowers_vase", 0.25]])
	_wall_shelf(Vector3(GARAGE_X1 - SKIN - 0.21, 1.32, 7.6), -PI / 2.0,          # w garażu, przy busie
			[["piggy_bank", -0.35], ["book_stack", 0.0], ["bowling_pin", 0.35]])

	# Podłoga.
	_decor("plant_fern", Vector3(3.75, 0.0, 17.2), 1.0)             # w rogu WC
	_decor("traffic_cone", Vector3(9.0, 0.0, 5.9), 0.3)             # przy miejscu na busa
	_decor("traffic_cone", Vector3(9.0, 0.0, 9.3), -0.2)
	_decor("pizza_boxes", Vector3(8.0, 0.0, 16.2), 0.4)             # obok kanapy
	_decor("dumbbell", Vector3(9.4, 0.0, 10.9), 1.2)
	_decor("garden_gnome", Vector3(4.5, 0.0, 16.5), 0.3)            # pilnuje drzwi do WC
	var ball_scale: float = _rng.randf_range(1.0, 1.3)  # większa wisiałaby za nisko nad głowami
	# Kula (0,34 m) + sznurek (0,8 m), oba w skali - sznurek ma sięgać sufitu. Wisi, aż ktoś ją zerwie.
	_decor("disco_ball", Vector3(6.2, SHOP_CEIL - 1.14 * ball_scale, 16.9), 0.0, true, ball_scale)


## Dekoracja jako przedmiot do noszenia (bez wartości) w losowej skali 100-140 %.
## pos = środek podstawy. frozen = przyczepiona (półka, kula), spada dopiero po złapaniu.
func _decor(decor_name: String, pos: Vector3, rot_y: float, frozen: bool = false, fixed_scale: float = -1.0) -> Grabbable:
	var s: float = fixed_scale if fixed_scale > 0.0 else _rng.randf_range(DECOR_SCALE_MIN, DECOR_SCALE_MAX)
	var item := ITEM_SCENE.instantiate() as Grabbable
	_decor_count += 1
	item.name = "Decor%d" % _decor_count  # stała nazwa = ta sama ścieżka sieciowa u każdego
	item.item_name = DecorCatalog.display_name(decor_name)
	item.model = DecorCatalog.scene(decor_name)
	item.model_scale = s
	item.mass = DecorCatalog.mass(decor_name) * s * s * s
	item.value = 0.0
	item.spawn_from_bottom = true
	item.start_frozen = frozen
	item.position = pos + Vector3(0, 0.005, 0)
	item.rotation.y = rot_y
	_decor_root.add_child(item)
	return item


## Półka ścienna (tył przy ścianie, zawsze 100 %, przyczepiona) z drobiazgami ustawionymi wzdłuż niej.
func _wall_shelf(pos: Vector3, rot_y: float, items: Array) -> void:
	_decor("wall_shelf", pos, rot_y, true, 1.0)
	var along := Vector3(cos(rot_y), 0.0, -sin(rot_y))
	for entry: Array in items:
		var at: Vector3 = pos + along * float(entry[1]) + Vector3(0, Decor.SHELF_TOP + 0.01, 0)
		_decor(entry[0], at, rot_y + _rng.randf_range(-0.3, 0.3))


## Plakaty: obrazek z assets/posters, a bez niego kolorowa zaślepka z tytułem.
func _build_posters() -> void:
	for i in POSTERS.size():
		var entry: Array = POSTERS[i]
		_poster(i + 1, entry[0], entry[1], entry[2])

	# Logo firmy na północnej ścianie garażu, nad regałem.
	var logo: Texture2D = UITheme.load_texture(UITheme.LOGO_PATH)
	if logo != null:
		var logo_sign := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.4, 2.4 * logo.get_height() / logo.get_width())
		logo_sign.mesh = quad
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = logo
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		logo_sign.material_override = mat
		logo_sign.position = Vector3(4.8, 4.9, GARAGE_Z0 + SKIN + 0.03)
		logo_sign.name = "Logo"
		_geo.add_child(logo_sign)


## Kartony do noszenia (i rzucania w kumpli) między zleceniami.
## Nie są ze zleceń, więc nie mają wartości: nie liczą się do szkód i się nie niszczą.
## [wariant, nazwa w grze, masa, środek na podłodze]
const HQ_ITEMS: Array = [
	["box_kitchen", "Karton (kuchnia)", 6.0, Vector3(2.2, 0.0, 10.9)],
	["box_kuba", "Rzeczy Kuby", 5.0, Vector3(2.95, 0.0, 10.9)],
	["box_mystery", "Tajemniczy karton", 7.0, Vector3(3.7, 0.0, 10.9)],
	["box_fragile", "Karton ze szkłem", 5.0, Vector3(4.6, 0.0, 10.9)],
	["box_books", "Książki", 14.0, Vector3(2.6, 0.0, 4.95)],
	["box_wardrobe", "Karton na szafę", 9.0, Vector3(7.2, 0.0, 13.3)],
	["box_painting", "Obraz w kartonie", 6.0, Vector3(7.4, 0.0, 14.6)],
	["box_tv", "Telewizor w kartonie", 16.0, Vector3(6.0, 0.0, 13.4)],
]


func _build_items() -> void:
	var items: Node3D = _items_root
	for i in HQ_ITEMS.size():
		var entry: Array = HQ_ITEMS[i]
		var scene: PackedScene = BoxCatalog.scene(entry[0])
		var item := ITEM_SCENE.instantiate() as Grabbable
		item.name = "Karton%d" % (i + 1)
		item.item_name = entry[1]
		item.model = scene
		item.model_scale = 1.0  # kartony proceduralne mają już prawdziwe wymiary
		item.mass = entry[2]
		item.value = 0.0
		# Grabbable centruje model na środku ciała, więc stawiamy go na połowie wysokości.
		var probe := scene.instantiate() as CardboardBox
		var height: float = probe.size.y
		probe.free()
		item.position = (entry[3] as Vector3) + Vector3(0, height * 0.5 + 0.02, 0)
		items.add_child(item)


# --- Elementy wielokrotnego użytku --------------------------------------------------

## Ściana wzdłuż X (z = fixed) albo Z (x = fixed), z otworami [od, do, dół, góra].
func _wall(along_x: bool, fixed: float, from: float, to: float, openings: Array = []) -> void:
	var cuts: Array = openings.duplicate()
	cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var cursor: float = from
	for o: Array in cuts:
		if o[0] > cursor:
			_wall_piece(along_x, fixed, cursor, o[0], 0.0, WALL_H)
		if o[2] > 0.0:
			_wall_piece(along_x, fixed, o[0], o[1], 0.0, o[2])       # pod oknem
		if o[3] < WALL_H:
			_wall_piece(along_x, fixed, o[0], o[1], o[3], WALL_H)    # nadproże
		cursor = o[1]
	if cursor < to:
		_wall_piece(along_x, fixed, cursor, to, 0.0, WALL_H)


func _wall_piece(along_x: bool, fixed: float, a: float, b: float, y0: float, y1: float) -> void:
	var tex: String = "res://assets/textures/hq_wall"
	if along_x:
		_aabb(Vector3(a, y0, fixed - T * 0.5), Vector3(b, y1, fixed + T * 0.5), COL_WALL, tex, WALL_UV)
	else:
		_aabb(Vector3(fixed - T * 0.5, y0, a), Vector3(fixed + T * 0.5, y1, b), COL_WALL, tex, WALL_UV)


## Regał: żółte słupki, szare półki, kartony na każdej półce (losowo, ale tak samo u wszystkich).
func _rack(x0: float, x1: float, z0: float, z1: float, height: float = 2.2, levels: int = 4) -> void:
	var long_x: bool = (x1 - x0) >= (z1 - z0)
	var length: float = (x1 - x0) if long_x else (z1 - z0)
	var depth: float = (z1 - z0) if long_x else (x1 - x0)
	var segments: int = maxi(1, ceili(length / 1.8))
	for i in segments + 1:
		var t: float = float(i) / segments
		for side in 2:
			var px: float
			var pz: float
			if long_x:
				px = lerpf(x0 + 0.04, x1 - 0.04, t)
				pz = z0 + 0.04 if side == 0 else z1 - 0.04
			else:
				px = x0 + 0.04 if side == 0 else x1 - 0.04
				pz = lerpf(z0 + 0.04, z1 - 0.04, t)
			_aabb(Vector3(px - 0.04, 0.0, pz - 0.04), Vector3(px + 0.04, height, pz + 0.04), COL_RACK)

	var gap: float = (height - 0.2) / (levels - 1)
	var rows: int = 2 if depth > 1.0 else 1
	for l in levels:
		var y: float = 0.12 + l * gap
		_aabb(Vector3(x0, y - 0.04, z0), Vector3(x1, y, z1), COL_RACK_SHELF)
		if l == levels - 1:
			break
		for r in rows:
			var across: float = (r + 0.5) / rows  # 0..1 w poprzek regału
			var cursor: float = 0.08
			while cursor < length - 0.45:
				var w: float = _rng.randf_range(0.38, 0.55)
				if cursor + w > length - 0.05:
					break
				var roll: float = _rng.randf()
				if roll < RACK_FILL + RACK_DECOR:
					var along: float = cursor + w * 0.5
					var pos: Vector3
					if long_x:
						pos = Vector3(x0 + along, y, lerpf(z0, z1, across))
					else:
						pos = Vector3(lerpf(x0, x1, across), y, z0 + along)
					if roll < RACK_FILL:  # karton
						var model: String = BoxCatalog.path(BoxCatalog.SHELF[_rng.randi() % BoxCatalog.SHELF.size()])
						var rot: float = (0.0 if long_x else PI / 2.0) + _rng.randf_range(-0.12, 0.12) \
								+ (PI if _rng.randf() < 0.5 else 0.0)  # napisy raz z jednej, raz z drugiej strony
						_prop(model, pos, rot, w * 0.92, false)
					else:  # drobiazg (kaczka, globus, puszka farby...) w prawdziwej skali
						var trinket: String = DecorCatalog.SHELF_TRINKETS[_rng.randi() % DecorCatalog.SHELF_TRINKETS.size()]
						_decor(trinket, pos, _rng.randf_range(0.0, TAU))
				cursor += w + 0.06


func _poster(index: int, pos: Vector3, rot_y: float, title: String) -> void:
	var tex: Texture2D = UITheme.load_texture("res://assets/posters/poster_%d.png" % index)
	var size := Vector2(0.9, 1.35)  # pionowy 2:3 (bez obrazka)
	if tex != null:  # wysokość stała, szerokość z proporcji obrazka
		size.x = size.y * tex.get_width() / tex.get_height()
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	holder.name = "Poster%d" % index
	_geo.add_child(holder, true)

	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(size.x + 0.08, size.y + 0.08, 0.02)
	frame.mesh = frame_mesh
	frame.material_override = _material(Color(0.12, 0.1, 0.1))
	frame.position.z = -0.012
	holder.add_child(frame)

	var picture := MeshInstance3D.new()
	picture.name = "Picture"
	var quad := QuadMesh.new()
	quad.size = size
	picture.mesh = quad
	var mat := StandardMaterial3D.new()
	if tex != null:
		mat.albedo_texture = tex
	else:
		mat.albedo_color = Color.from_hsv(fmod(index * 0.13, 1.0), 0.45, 0.75)
		var label := Label3D.new()
		label.text = "POSTER %d\n%s" % [index, title]
		label.pixel_size = 0.004
		label.position.z = 0.01
		label.modulate = Color(0.1, 0.08, 0.06)
		label.outline_size = 0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = size.x / label.pixel_size * 0.9
		holder.add_child(label)
	picture.material_override = mat
	holder.add_child(picture)


## Drzwi na zawiasie w `hinge`. Skrzydło idzie od zawiasu wzdłuż lokalnego +Z
## (base_rot_y = PI/2 obraca je na oś +X). Otwierają się o -100° (do pokoju).
func _door(door_name: String, hinge: Vector3, base_rot_y: float, width: float) -> void:
	var door := Door.new()
	door.name = door_name
	door.position = hinge
	door.rotation.y = base_rot_y
	door.panel_size = Vector3(0.06, DOOR_H - 0.03, width - 0.04)
	door.panel_offset = Vector3(0.0, (DOOR_H - 0.03) * 0.5, width * 0.5)
	door.panel_material = _material(Color(0.42, 0.3, 0.2))
	door.panel_model = "res://assets/models/building/door-rotate-square-a.glb"
	_geo.add_child(door)


## Świetlówka wisząca na dwóch linkach pod sufitem na wysokości ceil_y.
## Każda lampa to węzeł "Lamp" (świetlówka "Fixture", linki, światło "Light") - w edytorze
## można ją przesuwać i kopiować w całości (mruganie obejmie też nowe).
func _ceiling_light(at: Vector3, ceil_y: float, light_range: float, energy: float, shadows: bool) -> void:
	var section: Node3D = _geo
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(at.x, 0.0, at.z)
	section.add_child(lamp, true)
	_geo = lamp
	var y: float = minf(LAMP_HEIGHT, ceil_y - 1.2)
	var fixture: Node3D = _box(Vector3(0, y, 0), Vector3(1.3, 0.05, 0.18), Color(1, 1, 1),
			0.0, false, "", 1.0, true)
	fixture.name = "Fixture"
	for dx: float in [-0.5, 0.5]:
		_box(Vector3(dx, (y + ceil_y) * 0.5, 0), Vector3(0.015, ceil_y - y, 0.015), Color(0.15, 0.15, 0.15),
				0.0, false).name = "Wire"
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, y - 0.3, 0)
	light.omni_range = light_range
	light.light_energy = energy
	light.light_color = LAMP_COLOR
	light.shadow_enabled = shadows
	lamp.add_child(light)
	_geo = section


# --- Mruganie świetlówek --------------------------------------------------------------
# Host co losowe 3-7 s gasi jedną losową lampę na 0,5 s i rozsyła to graczom,
# więc wszyscy widzą to samo.

func _schedule_flicker() -> void:
	get_tree().create_timer(randf_range(FLICKER_MIN, FLICKER_MAX)).timeout.connect(_flicker_random)


func _flicker_random() -> void:
	if _lamps.is_empty():
		return
	var index: int = randi() % _lamps.size()
	_rpc_flicker(index)
	for id in Net.ready_peers:
		if id != multiplayer.get_unique_id():
			_rpc_flicker.rpc_id(id, index)
	_schedule_flicker()


@rpc("authority", "call_remote", "reliable")
func _rpc_flicker(index: int) -> void:
	if index < 0 or index >= _lamps.size():
		return
	var light: OmniLight3D = _lamps[index][0]
	var fixture := _lamps[index][1] as MeshInstance3D
	light.visible = false
	if fixture == null:
		get_tree().create_timer(FLICKER_OFF).timeout.connect(func() -> void: light.visible = true)
		return
	var on_material: Material = fixture.material_override
	fixture.material_override = _material(Color(0.55, 0.53, 0.5))  # zgaszona świetlówka
	get_tree().create_timer(FLICKER_OFF).timeout.connect(func() -> void:
		light.visible = true
		fixture.material_override = on_material)


func _sign(text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = TextFit.font(false)
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = UITheme.TAPE
	label.outline_modulate = UITheme.TEXT_DARK
	label.outline_size = 14
	label.font_size = 48
	label.position = pos
	label.name = "Sign"
	_geo.add_child(label, true)


func _marker(marker_name: String, pos: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = marker_name
	marker.position = pos
	_geo.add_child(marker)


# --- Modele -------------------------------------------------------------------------

## Wstawia model z Kenney Furniture Kit tak, że środek jego podstawy stoi w `pos`.
## fit_width > 0 skaluje model, by miał taką szerokość (oś X modelu, przed obrotem).
## Zwraca uchwyt (StaticBody3D z kolizją-pudełkiem albo Node3D bez kolizji), meta "size".
func _prop(model_name: String, pos: Vector3, rot_y: float = 0.0, fit_width: float = 0.0,
		collide: bool = true) -> Node3D:
	# Nazwa z Kenney Furniture Kit albo pełna ścieżka do sceny (np. karton z BoxCatalog).
	var path: String = model_name if model_name.begins_with("res://") else FURNITURE % model_name
	if not ResourceLoader.exists(path):
		push_warning("Brak modelu: %s" % path)
		return null
	var holder: Node3D
	if collide:
		holder = StaticBody3D.new()
	else:
		holder = Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	holder.name = path.get_file().get_basename().to_pascal_case()
	_geo.add_child(holder, true)

	var visual: Node3D = (load(path) as PackedScene).instantiate()
	visual.scale = Vector3.ONE * (1.0 if model_name.begins_with("res://") else 2.0)  # Kenney ~1:2
	holder.add_child(visual)
	var box: AABB = _mesh_aabb(visual, holder)
	if fit_width > 0.0 and box.size.x > 0.01:
		visual.scale *= fit_width / box.size.x
		box = _mesh_aabb(visual, holder)
	visual.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	holder.set_meta("size", box.size)

	if collide:
		var body := holder as StaticBody3D
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		var box_shape := BoxShape3D.new()
		box_shape.size = box.size
		shape.shape = box_shape
		shape.position.y = box.size.y * 0.5
		body.add_child(shape)
	return holder


func _size(node: Node3D) -> Vector3:
	return node.get_meta("size", Vector3.ZERO) if node != null else Vector3.ZERO


## Dosuwa przedmiot (obrócony o 0 lub PI) tyłem do ściany biegnącej wzdłuż X, której
## wewnętrzna powierzchnia leży na z = wall_face_z (z tej strony, po której stoi przedmiot).
func _back_to_wall(node: Node3D, wall_face_z: float, gap: float = 0.0) -> void:
	if node == null:
		return
	var depth: float = _size(node).z
	if node.position.z > wall_face_z:
		node.position.z = wall_face_z + gap + depth * 0.5
	else:
		node.position.z = wall_face_z - gap - depth * 0.5


func _mesh_aabb(root: Node3D, relative_to: Node) -> AABB:
	var result := AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		# skip_bounds: elementy, które nie powinny powiększać hitboxa (np. odchylone klapy kartonu).
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and not node.has_meta("skip_bounds"):
			var mi := node as MeshInstance3D
			var box: AABB = _transform_between(mi, relative_to) * mi.get_aabb()
			result = box if first else result.merge(box)
			first = false
		stack.append_array(node.get_children())
	return result


func _transform_between(node: Node3D, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != ancestor and n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


# --- Bryły -----------------------------------------------------------------------------

func _material(color: Color, texture_base: String = "", uv_scale: float = 1.0, emissive: bool = false) -> StandardMaterial3D:
	var key: String = "%s|%s|%s|%s" % [color, texture_base, uv_scale, emissive]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if texture_base != "":
		var tex: Texture2D = UITheme.load_texture(texture_base + ".png")
		if tex != null:
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = tex
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * uv_scale
	if emissive:
		mat.emission_enabled = true
		mat.emission = LAMP_COLOR
		mat.emission_energy_multiplier = 2.5
	_materials[key] = mat
	return mat


func _aabb(min_p: Vector3, max_p: Vector3, color: Color, texture_base: String = "",
		uv_scale: float = 1.0) -> StaticBody3D:
	return _box((min_p + max_p) * 0.5, max_p - min_p, color, 0.0, true, texture_base, uv_scale) as StaticBody3D


func _box(center: Vector3, box_size: Vector3, color: Color, rot_x: float = 0.0, solid: bool = true,
		texture_base: String = "", uv_scale: float = 1.0, emissive: bool = false) -> Node3D:
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_size
	mesh.mesh = box_mesh
	mesh.material_override = _material(color, texture_base, uv_scale, emissive)
	if not solid:
		mesh.position = center
		mesh.rotation.x = rot_x
		mesh.name = "Panel" if box_size.y < 0.02 or box_size.x < 0.1 or box_size.z < 0.1 else "Box"
		_geo.add_child(mesh, true)
		return mesh
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation.x = rot_x
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	mesh.name = "Mesh"
	var box_shape := BoxShape3D.new()
	box_shape.size = box_size
	shape.shape = box_shape
	body.add_child(shape)
	body.add_child(mesh)
	body.name = "Block"
	_geo.add_child(body, true)
	return body
