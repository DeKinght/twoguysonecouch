class_name StaffRoom
extends RoomDecor
## Pokój pracowniczy: całe piętro nad halą. Przy schodach szatnia z garderobą, aneksem i kanapą, a za drzwiami w głębi sypialnia.
## Modele: assets/models/ekipa (tools/furniture/staff.py), nowe_assety i meble. Wszystko w układzie piętra (y = 0 na podłodze).
##
## Szatnia: x 5,10-9,40, z 9,68-14,08, wejście ze schodów w zachodniej ścianie (z 12,58-14,08).
## Sypialnia: x 5,10-9,40, z 4,68-9,28. Otwór na drzwi w ścianie między nimi: x 6,50-7,70, wysoki na 2,4 m.

const DIR: String = "res://assets/models/ekipa/%s.glb"
const FLOOR: float = 4.405
## Zawias drzwi do sypialni (skrzydło idzie od niego w stronę -X).
const HINGE := Vector3(7.63, 0.0, 9.48)
## Miejsce przed lustrem garderoby (węzeł "WardrobeSpot", -Z patrzy w lustro).
const WARDROBE := Vector3(8.0, 0.0, 11.65)

const BUNK: Array = [[Vector3(0, 0.25, 0), Vector3(2.0, 0.5, 0.9)], [Vector3(0, 1.29, 0), Vector3(2.0, 0.17, 0.9)],
		[Vector3(-0.98, 0.87, 0), Vector3(0.06, 1.74, 0.9)], [Vector3(0.98, 0.87, 0), Vector3(0.06, 1.74, 0.9)], [Vector3(0.63, 0.7, 0.49), Vector3(0.4, 1.4, 0.05)]]
const SOFA: Array = [[Vector3(0, 0.24, 0), Vector3(1.96, 0.46, 0.84)], [Vector3(0, 0.6, -0.31), Vector3(1.8, 0.66, 0.22)],
		[Vector3(-0.88, 0.31, 0), Vector3(0.2, 0.62, 0.84)], [Vector3(0.88, 0.31, 0), Vector3(0.2, 0.62, 0.84)]]
const DRESSER: Array = [[Vector3(0, 1.05, -0.02), Vector3(2.18, 2.1, 0.6)]]
const KITCHEN: Array = [[Vector3(0, 0.45, 0), Vector3(2.04, 0.9, 0.6)]]
const SPOOL: Array = [[Vector3(0, 0.72, 0), Vector3(0.8, 0.05, 0.8)], [Vector3(0, 0.37, 0), Vector3(0.46, 0.72, 0.46)], [Vector3(0, 0.02, 0), Vector3(0.8, 0.05, 0.8)]]
const PALLETS: Array = [[Vector3(0, 0.2, 0), Vector3(2.04, 0.4, 1.0)]]

const DECOR: Array = [
	[HQ, "pietro_sufit", Vector3(0, -FLOOR, 0), S, 1.0, false],
	# --- szatnia ---
	[DIR, "garderoba", Vector3(9.08, 0, 10.95), E, 1.0, DRESSER],
	[DIR, "aneks", Vector3(7.28, 0, 13.77), N, 1.0, KITCHEN],
	[MEBLE, "lodowka_retro", Vector3(8.72, 0, 13.66), N, 1.0, true],
	[MEBLE, "mikrofala_retro", Vector3(8.72, 1.72, 13.72), N, 0.95, false],
	[NEW, "trash_bin", Vector3(9.22, 0, 13.84), N, 0.42, true],
	[DIR, "stol_szpula", Vector3(8.3, 0, 12.72), 0.5, 1.0, SPOOL],
	[DIR, "siedzisko", Vector3(5.4, 0, 12.26), 0.1, 1.0, true],
	[DIR, "siedzisko", Vector3(5.34, 0, 9.9), -0.1, 0.96, true],
	[DIR, "kanapa_weteran", Vector3(5.54, 0, 11.02), W, 1.0, SOFA],
	[NEW, "water_cooler", Vector3(8.1, 0, 9.9), S, 1.25, true],
	[NEW, "plant_fern", Vector3(5.95, 0, 13.82), N, 0.42, true],
	[DIR, "tablica_korkowa", Vector3(5.11, 1.2, 11.02), W, 1.0, false],
	[SHOP, "polka", Vector3(5.11, 2.72, 11.02), W, 1.3, false],
	[NEW, "tv_vintage", Vector3(5.36, 2.72, 10.45), W, 0.55, false],
	[NEW, "box_open", Vector3(5.34, 2.72, 11.1), W, 0.45, false],
	[NEW, "plant_succulent", Vector3(5.34, 2.72, 11.75), W, 0.36, false],
	[DIR, "plakat_pracownik", Vector3(5.8, 1.3, 9.69), S, 1.0, false],
	[DIR, "tab_wifi", Vector3(8.2, 1.3, 9.69), S, 0.9, false],
	[DIR, "plakat_taniec", Vector3(8.25, 1.62, 9.69), S, 1.0, false],
	[DIR, "tab_zmywanie", Vector3(5.72, 1.5, 14.07), N, 1.0, false],
	[MEBLE, "zegar_zakladowy", Vector3(5.11, 2.72, 13.32), W, 0.9, false],
	[DIR, "hamak", Vector3(8.375, 3.05, 13.055), PI / 4, 1.0, false],
	[DIR, "lampki", Vector3(7.25, 3.0, 12.15), S, 1.02, false],
	[DIR, "lampki", Vector3(7.25, 3.15, 9.71), S, 1.02, false],
	# --- sypialnia ---
	[DIR, "lozko_pietrowe_a", Vector3(8.9, 0, 5.76), E, 1.0, BUNK],
	[DIR, "lozko_pietrowe_b", Vector3(8.9, 0, 7.86), E, 1.0, BUNK],
	[DIR, "lozko_z_palet", Vector3(5.64, 0, 6.85), W, 1.0, PALLETS],
	[DIR, "nocna_skrzynka", Vector3(5.32, 0, 5.54), W, 1.0, true],
	[MEBLE, "szafka_bhp", Vector3(5.56, 0, 4.98), S, 1.0, true],
	[DIR, "polka_na_buty", Vector3(6.72, 0, 4.87), S, 1.0, true],
	[DIR, "kosz_prania", Vector3(8.17, 0, 5.0), 0.3, 1.0, true],
	[DIR, "dywan", Vector3(7.2, 0, 6.75), W, 1.0, false],
	[DIR, "wiadro_przeciek", Vector3(6.02, 0, 8.72), 0.4, 1.0, true],
	[DIR, "lotki", Vector3(5.85, 1.72, 9.27), N, 1.1, false],   # tarcza do gry: DartsGame
	[DIR, "tab_drzemka", Vector3(9.05, 2.0, 9.27), N, 0.9, false],
	[DIR, "plakat_urlop", Vector3(9.39, 1.82, 5.2), E, 1.0, false],
	[DIR, "plakat_chrapanie", Vector3(9.39, 1.82, 6.1), E, 1.0, false],
	[DIR, "plakat_film", Vector3(9.39, 1.8, 7.3), E, 1.0, false],
	[DIR, "plakat_disco", Vector3(8.78, 1.86, 4.69), S, 1.0, false],
	[DIR, "tab_prycze", Vector3(9.39, 1.9, 8.35), E, 1.0, false],
	[DIR, "pranie", Vector3(7.25, 2.75, 5.45), S, 1.014, false],
	[DIR, "lampki", Vector3(7.25, 2.9, 7.0), S, 1.02, false],
	[DIR, "lampki", Vector3(7.25, 3.0, 9.25), N, 1.02, false],
]
## Łóżka, w których można zakończyć dzień: [środek, rozmiar strefy na E].
const BEDS: Array = [[Vector3(8.9, 0.9, 5.76), Vector3(0.96, 1.8, 2.06)], [Vector3(8.9, 0.9, 7.86), Vector3(0.96, 1.8, 2.06)],
		[Vector3(5.64, 0.26, 6.85), Vector3(1.06, 0.52, 2.1)]]
## Gotowe plakaty (assets/posters).
const POSTERS: Array = [
	[7, Vector3(5.105, 1.75, 4.99 + 3.6), W, 0.78, 2.0],
	[5, Vector3(5.105, 1.72, 12.22), W, 0.74, -2.0],
	[1, Vector3(8.35, 2.2, 9.275), N, 0.8, 1.5],
	[4, Vector3(8.98, 2.35, 14.075), N, 0.74, -1.0],
]
## Minigierki: [nazwa węzła, miejsce, obrót].
const GAMES: Array = [["Rzutki", Vector3(5.85, 0, 9.27), N], ["Zespol", Vector3(7.5, 0, 6.6), S], ["Reka", Vector3(8.3, 0, 12.72), S]]
## Ciepłe światło lampek: [miejsce, zasięg, moc].
const GLOW: Array = [[Vector3(7.2, 2.7, 12.0), 4.5, 0.7], [Vector3(7.2, 2.6, 7.0), 4.5, 0.8]]


func _ready() -> void:
	position.y = FLOOR
	furnish(DECOR)
	hang(POSTERS)
	_door()
	var games: Dictionary = {"Rzutki": DartsGame, "Zespol": BandGame, "Reka": ArmGame}
	for g: Array in GAMES:
		add_game(games[g[0]].new(), g)
	for b: Array in BEDS:
		var bed := Bed.new()
		bed.position = b[0]
		bed.size = b[1]
		add_child(bed)
	var wardrobe := Wardrobe.new()
	wardrobe.position = Vector3(9.04, 1.05, 10.95)
	wardrobe.size = Vector3(0.72, 2.1, 2.22)
	add_child(wardrobe)
	var spot := Marker3D.new()
	spot.name = "WardrobeSpot"
	spot.position = WARDROBE
	spot.rotation.y = E
	add_child(spot)
	for g: Array in GLOW:
		var light := OmniLight3D.new()
		light.position = g[0]
		light.omni_range = g[1]
		light.light_energy = g[2]
		light.light_color = Color(1.0, 0.8, 0.55)
		add_child(light)


func _door() -> void:
	_put(DIR % "drzwi_rama", Vector3(7.1, 0, 9.48), S, 1.0)
	var frame := StaticBody3D.new()
	frame.collision_mask = 0
	frame.position = Vector3(7.1, 0, 9.48)
	frame.set_meta("k", 1.0)
	add_child(frame)
	for x: float in [-0.57, 0.57]:
		_box(frame, Vector3(x, 1.2, 0), Vector3(0.06, 2.4, 0.42))
	_box(frame, Vector3(0, 2.37, 0), Vector3(1.2, 0.06, 0.42))
	var model: Node3D = (load(DIR % "drzwi") as PackedScene).instantiate()
	var b: AABB = GearFx.mesh_bounds(model)
	model.free()
	var door := Door.new()
	door.name = "BedroomDoor"  # stała nazwa = ta sama ścieżka RPC u wszystkich
	door.position = HINGE + Vector3(0, 0.012, 0)
	door.rotation.y = -PI / 2
	door.panel_offset = Vector3(b.get_center().z, b.get_center().y, b.size.x * 0.5)
	door.panel_size = Vector3(b.size.z, b.size.y, b.size.x)
	door.panel_model = DIR % "drzwi"
	add_child(door)
