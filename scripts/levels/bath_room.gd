class_name BathRoom
extends RoomDecor
## Łazienka ekipy w pokoju za biurem. Pokój: x 9,25-13,60 (przy z < 14,40 od 9,80), z 12,48-16,88, wysoki na 5 m.
## Wejście z biura: x = 9,25, z 15,1-16,3. Środek zostaje pusty.

const DECOR: Array = [
	[HQ, "lazienka_podloga", Vector3.ZERO, S, 1.0, false],
	[HQ, "lazienka_sciany", Vector3.ZERO, S, 1.0, false],
	[HQ, "lazienka_sufit", Vector3.ZERO, S, 1.0, false],
	[HQ, "kabina", Vector3(12.3, 0, 12.495), S, 1.0, [[Vector3(0, 1.1, 0.76), Vector3(0.05, 1.9, 1.5)], [Vector3(0.06, 1.1, 1.5), Vector3(0.2, 1.9, 0.06)],
			[Vector3(1.16, 1.1, 1.5), Vector3(0.28, 1.9, 0.06)], [Vector3(0.16, 1.1, 1.92), Vector3(0.06, 1.9, 0.84)]]],
	[HQ, "sedes", Vector3(12.95, 0, 12.9), S, 1.0, [[Vector3(0, 0.2, -0.1), Vector3(0.4, 0.42, 0.28)], [Vector3(0, 0.4, -0.28), Vector3(0.48, 0.82, 0.22)]]],
	[HQ, "papier_uchwyt", Vector3(13.585, 0.78, 13.3), E, 1.0, false],
	[HQ, "pisuar", Vector3(10.45, 0, 12.495), S, 1.0, [[Vector3(0, 0.78, 0.17), Vector3(0.38, 0.8, 0.34)]]],
	[HQ, "pisuar", Vector3(11.3, 0, 12.495), S, 1.0, [[Vector3(0, 0.78, 0.17), Vector3(0.38, 0.8, 0.34)]]],
	[HQ, "umywalki", Vector3(10.95, 0, 16.864), N, 1.0, [[Vector3(0, 0.45, 0.26), Vector3(1.9, 0.9, 0.52)]]],
	[HQ, "lustro_dlugie", Vector3(10.95, 1.12, 16.866), N, 1.0, false],
	[HQ, "prysznic", Vector3(13.584, 0, 16.864), N, 1.0, [[Vector3(0.55, 0.065, 0.525), Vector3(1.1, 0.13, 1.05)]]],
	[HQ, "suszarka", Vector3(9.816, 1.08, 13.92), W, 1.0, false],
	[HQ, "wieszak_reczniki", Vector3(9.816, 1.5, 13.08), W, 1.0, false],
	[HQ, "mop_wiadro", Vector3(11.92, 0, 12.76), 0.3, 1.0, [[Vector3(0, 0.2, 0), Vector3(0.36, 0.4, 0.28)]]],
	[HQ, "dywanik", Vector3(12.05, 0.007, 15.75), 1.2, 1.0, false],
	[HQ, "tab_prysznic", Vector3(12.24, 1.42, 16.866), N, 0.92, false],
	[HQ, "polka_lazienka", Vector3(9.816, 2.32, 13.45), W, 1.0, false],
	[HQ, "sznur_skarpet", Vector3(11.7, 3.02, 14.3), S, 1.04, false],
	[EKIPA, "lampki", Vector3(11.7, 2.6, 12.52), S, 0.86, false],
	[HQ, "tab_papier", Vector3(12.95, 1.42, 12.496), S, 1.0, false],
]
const LOOSE: Array = [
	[HQ, "przepychacz", "Plunger", Vector3(12.52, 0.008, 12.78), 0.4, 1.0, 1.2],
	[HQ, "papier_rolka", "Toilet Paper Roll", Vector3(10.02, 0.008, 12.86), 0.2, 1.0, 0.4],
	[HQ, "papier_rolka", "Toilet Paper Roll", Vector3(10.02, 0.008, 13.02), 1.7, 1.0, 0.4],
	[HQ, "papier_rolka", "Toilet Paper Roll", Vector3(10.02, 0.008, 13.18), 0.9, 1.0, 0.4],
	[HQ, "papier_rolka", "Toilet Paper Roll", Vector3(10.02, 0.133, 12.94), 2.2, 1.0, 0.4],
	[HQ, "papier_rolka", "Toilet Paper Roll", Vector3(10.02, 0.133, 13.1), 0.5, 1.0, 0.4],
	[HQ, "papier_rolka", "Toilet Paper Roll", Vector3(10.02, 0.258, 13.02), 1.1, 1.0, 0.4],
	[PROPS, "duck_rubber", "Duck", Vector3(12.75, 0.135, 16.1), 2.4, 1.0, 0.3],
	[NEW, "trash_bin", "Trash Can", Vector3(9.72, 0.008, 16.6), 0.3, 0.42, 2.5],
	[NEW, "plant_fern", "Fern", Vector3(11.76, 0.85, 16.68), 0.3, 0.3, 2.0],
]
const GADGETS: Array = [
	[Vector3(12.95, 0.62, 12.72), Vector3(0.5, 0.5, 0.42), "spluczka", S],
	[Vector3(12.95, 0.3, 13.05), Vector3(0.46, 0.34, 0.5), "sedes", S],
	[Vector3(10.45, 0.85, 12.67), Vector3(0.4, 1.0, 0.36), "pisuar", S],
	[Vector3(11.3, 0.85, 12.67), Vector3(0.4, 1.0, 0.36), "pisuar", S],
	[Vector3(11.42, 1.02, 16.6), Vector3(0.52, 0.36, 0.5), "kran", N],
	[Vector3(10.48, 1.02, 16.6), Vector3(0.52, 0.36, 0.5), "kran", N],
	[Vector3(10.95, 1.62, 16.82), Vector3(0.62, 0.9, 0.12), "lustro", N],
	[Vector3(13.28, 1.05, 16.81), Vector3(0.5, 0.36, 0.2), "prysznic", N],
	[Vector3(9.91, 1.22, 13.92), Vector3(0.24, 0.42, 0.36), "suszarka", W],
]


func _ready() -> void:
	furnish(DECOR)
	scatter(LOOSE)
	gadgets(GADGETS)
	hang([[2, Vector3(13.588, 1.72, 13.05), E, 0.6, 2.0], [5, Vector3(12.272, 1.3, 13.0), W, 0.66, -1.5], [4, Vector3(12.272, 1.34, 13.6), W, 0.58, 2.0], [8, Vector3(12.02, 1.62, 12.502), S, 0.62, -2.0]])
	glow(Vector3(10.95, 1.95, 16.4), 3.2, 0.7)   # żarówki nad lustrem
