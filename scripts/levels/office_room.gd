class_name OfficeRoom
extends RoomDecor
## Biuro (na dole, przy podwórku). Biurko z komputerem stoi w scenie Layout, reszta jest tutaj; układ Siedziby.
## Pokój: x 2,95-8,85, z 14,48-20,08, wysoki na 5 m. Drzwi: hala (północ ściany z=14,48, x 5,7-6,9), podwórko (x=2,95,
## z 14,8-16), łazienka (x=8,85, z 15,1-16,3) - pas do z = 16,5 zostaje pusty, żeby dało się przebiec z meblem.

## Siedzisko bez przedniej krawędzi: siadający staje tuż przy kanapie.
const SOFA: Array = [[Vector3(0, -0.13, -0.04), Vector3(0.95, 0.21, 0.26)], [Vector3(0, 0.05, -0.16), Vector3(0.9, 0.36, 0.12)],
		[Vector3(-0.43, -0.06, 0.03), Vector3(0.1, 0.32, 0.4)], [Vector3(0.43, -0.06, 0.03), Vector3(0.1, 0.32, 0.4)]]

const DECOR: Array = [
	[HQ, "biuro_podloga", Vector3.ZERO, S, 1.0, false],
	[HQ, "biuro_sciany", Vector3.ZERO, S, 1.0, false],
	[HQ, "biuro_sufit", Vector3.ZERO, S, 1.0, false],
	[HQ, "wentylator_trzon", Vector3(4.45, 3.63, 17.5), S, 1.0, false],
	# stanowisko dowodzenia: tablica nad biurkiem, szafa na papiery, sejf
	[HQ, "tablica_trasy", Vector3(8.83, 1.42, 18.1), E, 1.0, false],
	[HQ, "biurko_dodatki", Vector3(8.5, 0.755, 18.78), E, 0.9, false],
	[NEW, "filing_cabinet", Vector3(8.3, 0, 19.62), E, 1.12, true],
	[MEBLE, "sejf_prezesa", Vector3(7.36, 0, 19.62), N, 0.74, true],
	[HQ, "szafka_segregatory", Vector3(7.93, 0, 14.5), S, 1.0, [[Vector3(0, 0.47, 0.19), Vector3(1.56, 0.94, 0.4)]]],
	# kącik dla gości
	[EKIPA, "dywan", Vector3(4.7, 0.008, 17.5), W, 1.12, false],
	[NEW, "sofa_brown", Vector3(3.5, 0, 17.5), W, 2.1, SOFA],
	[MEBLE, "stolik_kawowy", Vector3(4.96, 0, 17.5), W, 0.95, true],
	[MEBLE, "lampa_stojaca", Vector3(3.3, 0, 18.86), W, 1.1, [[Vector3(0, 0.76, 0), Vector3(0.16, 1.5, 0.16)]]],
	[NEW, "coffee_counter", Vector3(4.12, 0, 19.68), N, 1.36, true],
	[NEW, "water_cooler", Vector3(5.12, 0, 19.82), N, 1.2, true],
	[MEBLE, "monstera", Vector3(4.36, 0, 14.82), 0.4, 0.52, [[Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 0.45)]]],
	# ściany
	[HQ, "tab_biuro", Vector3(6.3, 2.36, 14.49), S, 1.0, false],
	[HQ, "tab_lazienka", Vector3(8.84, 2.34, 15.68), E, 1.0, false],
	[HQ, "tab_miesiaca", Vector3(7.93, 1.62, 14.49), S, 1.0, false],
	[HQ, "tab_dyplom", Vector3(5.38, 1.3, 14.49), S, 0.8, false],
	[HQ, "tab_dyplom", Vector3(5.38, 1.72, 14.49), S, 0.8, false],
	[MEBLE, "portret_prezesa", Vector3(3.0, 1.42, 19.2), W, 0.95, false],
	[HQ, "wieszak_kaski", Vector3(3.72, 1.62, 14.49), S, 1.0, false],
	[HQ, "polka_biuro", Vector3(2.962, 2.62, 17.48), W, 1.25, false],
	[HQ, "polka_biuro", Vector3(8.84, 2.98, 18.1), E, 1.2, false],
	[EKIPA, "lampki", Vector3(5.9, 3.2, 20.05), N, 1.35, false],
	[SHOP, "kalendarz", Vector3(7.06, 1.62, 20.07), N, 0.9, false],
	[MEBLE, "drukarka", Vector3(3.3, 0, 16.19), W, 0.62, true],
	[MEBLE, "akwarium_kula", Vector3(8.56, 0.94, 14.7), S, 0.8, false],
	[MEBLE, "neon_lajk", Vector3(7.0, 2.75, 14.565), S, 0.9, false],
	[MEBLE, "zegar_zakladowy", Vector3(8.735, 2.72, 16.62), E, 0.62, false],
]
const LOOSE: Array = [
	[NEW, "office_chair", "Fotel biurowy", Vector3(7.28, 0, 18.05), 1.3, 1.05, 11.0],
	[NEW, "trash_bin", "Kosz na śmieci", Vector3(8.45, 0, 16.92), 0.7, 0.48, 3.0],
	[NEW, "table_lamp", "Lampka", Vector3(8.38, 0.75, 17.52), E, 0.4, 2.0],
	[PROPS, "mug", "Kubek szefa", Vector3(8.12, 0.75, 17.72), 0.6, 1.0, 0.6],
	[PROPS, "rubik_cube", "Kostka", Vector3(8.05, 0.75, 18.72), 0.4, 1.0, 0.4],
	[PROPS, "globe", "Globus", Vector3(7.36, 1.1, 19.62), 2.6, 1.0, 2.0],
	[NEW, "radio_retro", "Radio", Vector3(8.35, 1.08, 19.6), E + 0.3, 0.36, 3.0],
	[PROPS, "book_stack", "Książki", Vector3(4.84, 0.43, 17.12), 0.4, 1.0, 2.5],
	[NEW, "pizza_boxes", "Pizza (stara)", Vector3(4.99, 0.43, 17.62), 1.2, 0.36, 1.0],
	[PROPS, "duck_rubber", "Kaczka szefa", Vector3(4.96, 0.43, 17.98), 1.9, 1.0, 0.3],
	[NEW, "box_taped", "Karton", Vector3(6.05, 0, 19.45), 0.2, 0.5, 6.0],
	[NEW, "box_taped", "Karton", Vector3(6.6, 0, 19.5), -0.15, 0.46, 5.0],
	[NEW, "box_open", "Pusty karton", Vector3(6.2, 0.44, 19.45), 0.5, 0.5, 1.5],
	[PROPS, "garden_gnome", "Krasnal prezesa", Vector3(3.25, 0, 14.85), 0.8, 1.0, 5.0],
]
## [środek strefy E, rozmiar, rodzaj] - patrz HqGadget.
const GADGETS: Array = [
	[Vector3(5.12, 0.62, 19.82), Vector3(0.5, 1.24, 0.5), "dystrybutor", N],
	[Vector3(4.12, 1.12, 19.68), Vector3(1.32, 0.42, 0.78), "kawa", N],
	[Vector3(3.5, 0.45, 17.02), Vector3(1.0, 0.72, 0.9), "kanapa", W],
	[Vector3(3.5, 0.45, 17.98), Vector3(1.0, 0.72, 0.9), "kanapa", W],
	[Vector3(7.36, 0.55, 19.56), Vector3(0.8, 1.05, 0.74), "sejf", N],
	[Vector3(8.8, 2.0, 18.1), Vector3(0.12, 1.1, 2.2), "tablica", E],
	[Vector3(3.3, 0.45, 16.19), Vector3(0.52, 0.85, 0.62), "drukarka", W],
	[Vector3(8.56, 1.08, 14.7), Vector3(0.36, 0.34, 0.36), "akwarium", S],
]


const POSTERS: Array = [
	[3, Vector3(2.955, 1.85, 16.32), W, 0.72, 2.0],
	[6, Vector3(8.845, 1.75, 16.62), E, 0.62, -2.0],
]
## Półka pamiątek (TrophyShelf): środek długiej deski nad oknami, od lampy do rur.
const SHELF := Vector3(5.05, 2.5, 20.07)
const FAN_SPEED: float = 2.4   ## [rad/s]
var _fan: Node3D


func _process(delta: float) -> void:
	_fan.rotate_y(FAN_SPEED * delta)


func _ready() -> void:
	furnish(DECOR)
	scatter(LOOSE)
	gadgets(GADGETS)
	hang(POSTERS)
	var shelf := TrophyShelf.new()
	add_child(shelf)
	shelf.position = SHELF
	shelf.rotation.y = N
	_fan = _put(HQ % "wentylator", Vector3(4.45, 3.63, 17.5), 0.0, 1.0)
	_fan.set_meta("moves", true)
	for mi: Node in _fan.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # kręci się - jego cień kosztowałby co klatkę
	glow(Vector3(3.3, 1.55, 18.86), 3.4, 0.8)
