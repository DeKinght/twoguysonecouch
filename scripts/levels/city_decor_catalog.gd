class_name CityDecorCatalog
extends RefCounted
## PLIK GENEROWANY przez tools/decor/build.py - nie poprawiaj ręcznie.
##
## Dekoracje miasta (zieleń, ulica, ogrody, place). Modele w metrach (skala 1), przód = +Z.
##  kind - "knock" (auto wybija, da się podnieść), "hard" (stoi na stałe), "flat" (bez kolizji),
##         "tree" / "young" / "bush" / "grass" / "rock" / "lamp",
##  box  - cała siatka, hit - kolizja [x0, x1, y0, y1, z0, z1], mass [kg], label - nazwa w grze.

const DIR: String = "res://assets/models/decor/"
## Wspólny materiał z budynkami (slot materiału w UV.x siatki).
const MATERIAL := preload("res://assets/models/buildings/building_material.tres")
## Rośliny: to samo z liśćmi wycinanymi z atlasu (tools/decor/leaves.py).
const LEAF_MATERIAL := preload("res://assets/models/decor/leaf_material.tres")
## Kafle ulic: asfalt, pasy i krawężniki (shaders/road.gdshader).
const ROAD_MATERIAL := preload("res://assets/models/decor/road_material.tres")
const DATA: Dictionary = {
	"drzewo_dab": {"kind": "tree", "box": [-3.084, 3.251, 0.0, 7.654, -3.101, 3.247], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_klon": {"kind": "tree", "box": [-2.918, 2.9, 0.0, 7.835, -2.615, 2.476], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_lipa": {"kind": "tree", "box": [-2.566, 2.402, 0.0, 6.536, -2.604, 2.434], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_brzoza": {"kind": "tree", "box": [-1.65, 1.824, 0.0, 8.082, -1.885, 1.995], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_topola": {"kind": "tree", "box": [-1.161, 1.008, 0.0, 9.025, -1.046, 1.133], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_wierzba": {"kind": "tree", "box": [-2.655, 3.005, 0.0, 6.512, -2.591, 2.722], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_swierk": {"kind": "tree", "box": [-2.576, 2.274, 0.0, 7.69, -2.432, 2.266], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewo_sosna": {"kind": "tree", "box": [-2.214, 2.973, 0.0, 6.723, -2.06, 2.128], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewko_male": {"kind": "young", "box": [-1.249, 1.144, 0.0, 3.782, -1.139, 1.131], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewko_owocowe": {"kind": "young", "box": [-1.55, 1.567, 0.0, 3.469, -1.591, 1.422], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewko_wisnia": {"kind": "young", "box": [-1.531, 1.68, 0.0, 3.753, -1.702, 1.51], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewko_cyprys": {"kind": "young", "box": [-0.639, 0.565, 0.0, 3.313, -0.625, 0.696], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"drzewko_swierk": {"kind": "young", "box": [-1.351, 1.516, 0.0, 3.112, -1.575, 1.431], "hit": [-0.28, 0.28, 0.0, 3.0, -0.28, 0.28], "leafy": true},
	"krzak_kula": {"kind": "bush", "box": [-0.684, 0.801, 0.0, 1.078, -0.783, 0.757], "hit": [-0.684, 0.801, 0.0, 1.078, -0.783, 0.757], "leafy": true},
	"krzak_szeroki": {"kind": "bush", "box": [-0.998, 1.051, 0.0, 1.092, -0.657, 0.772], "hit": [-0.998, 1.051, 0.0, 1.092, -0.657, 0.772], "leafy": true},
	"krzak_kwitnacy": {"kind": "bush", "box": [-0.85, 0.867, 0.0, 1.111, -0.691, 0.723], "hit": [-0.85, 0.867, 0.0, 1.111, -0.691, 0.723], "leafy": true},
	"krzak_wysoki": {"kind": "bush", "box": [-0.737, 0.646, 0.0, 1.673, -0.602, 0.619], "hit": [-0.737, 0.646, 0.0, 1.673, -0.602, 0.619], "leafy": true},
	"krzak_jalowiec": {"kind": "bush", "box": [-0.948, 1.029, 0.0, 0.712, -0.827, 0.84], "hit": [-0.948, 1.029, 0.0, 0.712, -0.827, 0.84], "leafy": true},
	"zywoplot_a": {"kind": "bush", "box": [-0.572, 0.555, 0.0, 1.508, -1.209, 1.252], "hit": [-0.572, 0.555, 0.0, 1.508, -1.209, 1.252], "leafy": true},
	"zywoplot_b": {"kind": "bush", "box": [-0.461, 0.514, 0.0, 1.598, -1.196, 1.245], "hit": [-0.461, 0.514, 0.0, 1.598, -1.196, 1.245], "leafy": true},
	"trawa_a": {"kind": "grass", "box": [-0.29, 0.315, 0.0, 0.396, -0.284, 0.361], "hit": [-0.29, 0.315, 0.0, 0.396, -0.284, 0.361]},
	"trawa_b": {"kind": "grass", "box": [-0.562, 0.615, 0.0, 0.59, -0.483, 0.54], "hit": [-0.562, 0.615, 0.0, 0.59, -0.483, 0.54]},
	"trawa_c": {"kind": "grass", "box": [-0.234, 0.182, 0.0, 0.273, -0.032, 0.356], "hit": [-0.234, 0.182, 0.0, 0.273, -0.032, 0.356]},
	"laka": {"kind": "grass", "box": [-0.535, 0.558, 0.0, 0.368, -0.661, 0.585], "hit": [-0.535, 0.558, 0.0, 0.368, -0.661, 0.585]},
	"skala_a": {"kind": "rock", "box": [-0.526, 0.551, 0.0, 0.605, -0.44, 0.444], "hit": [-0.526, 0.551, 0.0, 0.605, -0.44, 0.444]},
	"skala_b": {"kind": "rock", "box": [-0.671, 0.906, 0.0, 0.836, -0.52, 0.618], "hit": [-0.671, 0.906, 0.0, 0.836, -0.52, 0.618]},
	"skala_c": {"kind": "rock", "box": [-0.794, 0.799, 0.0, 0.593, -0.594, 0.589], "hit": [-0.794, 0.799, 0.0, 0.593, -0.594, 0.589]},
	"skala_d": {"kind": "rock", "box": [-0.498, 0.878, 0.0, 1.457, -0.48, 0.557], "hit": [-0.498, 0.878, 0.0, 1.457, -0.48, 0.557]},
	"pien": {"kind": "rock", "box": [-0.56, 0.57, 0.0, 0.426, -0.554, 0.565], "hit": [-0.56, 0.57, 0.0, 0.426, -0.554, 0.565]},
	"lampa_a": {"kind": "lamp", "box": [-1.975, 0.19, 0.0, 5.87, -0.185, 0.185], "hit": [-0.13, 0.13, 0.0, 4.0, -0.13, 0.13]},
	"lampa_b": {"kind": "lamp", "box": [-0.74, 0.74, 0.0, 4.854, -0.195, 0.195], "hit": [-0.13, 0.13, 0.0, 4.0, -0.13, 0.13]},
	"lawka_a": {"kind": "knock", "box": [-0.85, 0.85, 0.0, 0.907, -0.344, 0.3], "hit": [-0.85, 0.85, 0.0, 0.907, -0.344, 0.262], "mass": 45.0, "label": "Ławka"},
	"lawka_b": {"kind": "knock", "box": [-0.95, 0.95, 0.0, 0.493, -0.275, 0.275], "hit": [-0.95, 0.95, 0.0, 0.46, -0.25, 0.25], "mass": 70.0, "label": "Ławka"},
	"lawka_c": {"kind": "knock", "box": [-0.665, 0.665, 0.0, 0.95, -0.26, 0.26], "hit": [-0.66, 0.66, 0.0, 0.95, -0.26, 0.26], "mass": 30.0, "label": "Ławka ogrodowa"},
	"kosz_a": {"kind": "knock", "box": [-0.292, 0.292, 0.016, 1.15, -0.288, 0.288], "hit": [-0.28, 0.28, 0.02, 1.12, -0.28, 0.28], "mass": 22.0, "label": "Kosz na śmieci"},
	"kosz_b": {"kind": "knock", "box": [-0.45, 0.477, 0.0, 1.033, -0.29, 0.327], "hit": [-0.284, 0.477, 0.0, 0.995, -0.288, 0.327], "mass": 14.0, "label": "Przepełniony kosz"},
	"hydrant": {"kind": "knock", "box": [-0.29, 0.29, 0.0, 0.76, -0.185, 0.277], "hit": [-0.26, 0.26, 0.0, 0.76, -0.185, 0.26], "mass": 60.0, "label": "Hydrant"},
	"skrzynka_pocztowa": {"kind": "knock", "box": [-0.275, 0.275, 0.0, 1.13, -0.245, 0.253], "hit": [-0.26, 0.26, 0.0, 1.13, -0.23, 0.253], "mass": 45.0, "label": "Skrzynka pocztowa"},
	"budka_telefoniczna": {"kind": "knock", "box": [-0.49, 0.49, 0.0, 2.65, -0.504, 0.504], "hit": [-0.45, 0.45, 0.0, 2.55, -0.45, 0.45], "mass": 110.0, "label": "Budka telefoniczna"},
	"parkometr": {"kind": "knock", "box": [-0.1, 0.1, 0.0, 1.379, -0.097, 0.097], "hit": [-0.1, 0.1, 0.0, 1.377, -0.097, 0.097], "mass": 18.0, "label": "Parkometr"},
	"stojak_rowery": {"kind": "knock", "box": [-0.933, 0.86, 0.0, 0.972, -0.868, 0.852], "hit": [-0.95, 0.95, 0.0, 0.95, -0.42, 0.42], "mass": 45.0, "label": "Stojak z rowerami"},
	"pacholek": {"kind": "knock", "box": [-0.11, 0.11, 0.0, 0.945, -0.107, 0.107], "hit": [-0.11, 0.11, 0.0, 0.945, -0.107, 0.107], "mass": 30.0, "label": "Słupek"},
	"szafka_energetyczna": {"kind": "knock", "box": [-0.49, 0.49, 0.0, 1.22, -0.22, 0.22], "hit": [-0.49, 0.49, 0.0, 1.22, -0.22, 0.22], "mass": 80.0, "label": "Szafka z prądem"},
	"gazetomat": {"kind": "knock", "box": [-0.505, 0.505, 0.0, 1.22, -0.2, 0.228], "hit": [-0.5, 0.5, 0.0, 1.22, -0.2, 0.228], "mass": 35.0, "label": "Automat z gazetami"},
	"slup_ogloszeniowy": {"kind": "knock", "box": [-0.537, 0.537, 0.0, 3.15, -0.537, 0.537], "hit": [-0.53, 0.53, 0.0, 3.15, -0.526, 0.526], "mass": 140.0, "label": "Słup ogłoszeniowy"},
	"przystanek": {"kind": "knock", "box": [-1.7, 1.62, 0.0, 2.8, -0.62, 0.66], "hit": [-1.5, 1.5, 0.0, 2.5, -0.55, 0.5], "mass": 140.0, "label": "Przystanek"},
	"znak_ulica": {"kind": "knock", "box": [-0.5, 0.5, 0.0, 2.63, -0.5, 0.5], "hit": [-0.12, 0.12, 0.0, 2.6, -0.12, 0.12], "mass": 12.0, "label": "Znak"},
	"znak_30": {"kind": "knock", "box": [-0.347, 0.347, 0.0, 2.647, -0.076, 0.07], "hit": [-0.12, 0.12, 0.0, 2.6, -0.12, 0.12], "mass": 12.0, "label": "Znak"},
	"znak_zakaz": {"kind": "knock", "box": [-0.347, 0.347, 0.0, 2.647, -0.076, 0.07], "hit": [-0.12, 0.12, 0.0, 2.6, -0.12, 0.12], "mass": 12.0, "label": "Znak"},
	"krata": {"kind": "flat", "box": [-0.637, 0.637, 0.002, 0.042, -0.637, 0.637], "hit": [-0.637, 0.637, 0.002, 0.042, -0.637, 0.637]},
	"donica_a": {"kind": "knock", "box": [-0.598, 0.579, 0.0, 1.54, -0.607, 0.583], "hit": [-0.5, 0.5, 0.0, 1.0, -0.5, 0.5], "mass": 70.0, "label": "Donica", "leafy": true},
	"donica_b": {"kind": "knock", "box": [-0.676, 0.681, 0.0, 0.824, -0.344, 0.327], "hit": [-0.62, 0.62, 0.0, 0.55, -0.24, 0.24], "mass": 35.0, "label": "Skrzynia z kwiatami", "leafy": true},
	"donica_c": {"kind": "knock", "box": [-0.364, 0.345, 0.0, 0.887, -0.401, 0.317], "hit": [-0.22, 0.22, 0.0, 0.6, -0.22, 0.22], "mass": 10.0, "label": "Doniczka", "leafy": true},
	"donica_d": {"kind": "knock", "box": [-0.574, 0.547, 0.0, 1.51, -0.353, 0.375], "hit": [-0.36, 0.47, 0.0, 1.1, -0.2, 0.28], "mass": 25.0, "label": "Donice", "leafy": true},
	"worki_smieci": {"kind": "knock", "box": [-0.592, 0.66, 0.0, 0.8, -0.439, 0.38], "hit": [-0.57, 0.66, 0.0, 0.8, -0.42, 0.35], "mass": 15.0, "label": "Worki ze śmieciami"},
	"potykacz_a": {"kind": "knock", "box": [-0.34, 0.34, 0.0, 1.082, -0.28, 0.28], "hit": [-0.34, 0.34, 0.0, 1.072, -0.28, 0.28], "mass": 8.0, "label": "Potykacz"},
	"potykacz_b": {"kind": "knock", "box": [-0.34, 0.34, 0.0, 1.082, -0.28, 0.28], "hit": [-0.34, 0.34, 0.0, 1.072, -0.28, 0.28], "mass": 8.0, "label": "Potykacz"},
	"automat": {"kind": "knock", "box": [-0.475, 0.482, 0.0, 1.91, -0.36, 0.415], "hit": [-0.475, 0.475, 0.0, 1.91, -0.36, 0.415], "mass": 120.0, "label": "Automat z napojami"},
	"wozek_hotdog": {"kind": "knock", "box": [-0.8, 1.35, 0.0, 2.56, -1.2, 0.8], "hit": [-0.85, 1.05, 0.0, 1.3, -0.45, 0.45], "mass": 80.0, "label": "Wózek z hot dogami"},
	"kontener_smieci": {"kind": "knock", "box": [-1.06, 1.06, 0.001, 1.99, -0.68, 0.82], "hit": [-1.05, 1.05, 0.0, 1.2, -0.68, 0.68], "mass": 130.0, "label": "Śmietnik"},
	"recykling": {"kind": "hard", "box": [-1.827, 1.827, 0.0, 1.57, -0.573, 0.573], "hit": [-1.8, 1.8, 0.0, 1.57, -0.546, 0.555]},
	"pacholek_drogowy": {"kind": "knock", "box": [-0.2, 0.2, 0.0, 0.726, -0.2, 0.2], "hit": [-0.2, 0.2, 0.0, 0.72, -0.2, 0.2], "mass": 4.0, "label": "Pachołek"},
	"barierka": {"kind": "knock", "box": [-1.0, 1.0, 0.0, 1.16, -0.3, 0.3], "hit": [-1.0, 1.0, 0.0, 1.16, -0.271, 0.271], "mass": 15.0, "label": "Zapora drogowa"},
	"bariera_betonowa": {"kind": "hard", "box": [-1.03, 1.03, 0.0, 0.89, -0.31, 0.31], "hit": [-1.0, 1.0, 0.0, 0.82, -0.3, 0.3]},
	"pomnik": {"kind": "hard", "box": [-1.2, 1.2, 0.0, 4.945, -1.2, 1.2], "hit": [-1.2, 1.2, 0.0, 4.0, -1.2, 1.2]},
	"fontanna": {"kind": "hard", "box": [-2.02, 2.02, 0.0, 2.25, -2.054, 2.054], "hit": [-1.75, 1.75, 0.0, 0.75, -1.75, 1.75]},
	"hustawka": {"kind": "hard", "box": [-1.71, 1.71, 0.0, 2.325, -0.857, 0.857], "hit": [-1.7, 1.7, 0.0, 2.299, -0.792, 0.792]},
	"zjezdzalnia": {"kind": "hard", "box": [-0.6, 0.6, 0.0, 2.585, -1.967, 2.437], "hit": [-0.5, 0.5, 0.0, 2.55, -1.967, 1.702]},
	"bujak": {"kind": "knock", "box": [-0.3, 0.3, 0.0, 1.19, -0.48, 0.555], "hit": [-0.22, 0.22, 0.0, 1.1, -0.36, 0.5], "mass": 25.0, "label": "Bujak"},
	"karuzela": {"kind": "knock", "box": [-0.99, 0.99, 0.0, 0.935, -0.985, 0.985], "hit": [-0.95, 0.95, 0.0, 0.9, -0.943, 0.943], "mass": 90.0, "label": "Karuzela"},
	"stol_piknikowy": {"kind": "knock", "box": [-0.9, 0.9, 0.0, 1.1, -0.875, 0.875], "hit": [-0.9, 0.9, 0.0, 0.88, -0.875, 0.875], "mass": 50.0, "label": "Stół piknikowy"},
	"rabata": {"kind": "flat", "box": [-1.67, 1.683, 0.0, 1.27, -1.645, 1.637], "hit": [-1.67, 1.683, 0.0, 1.27, -1.645, 1.637], "leafy": true},
	"oczko_wodne": {"kind": "flat", "box": [-1.994, 1.987, 0.0, 0.953, -1.533, 1.5], "hit": [-1.9, 1.9, 0.0, 0.22, -1.4, 1.4]},
	"piaskownica": {"kind": "knock", "box": [-0.93, 0.93, 0.0, 0.438, -0.93, 0.93], "hit": [-0.93, 0.93, 0.0, 0.438, -0.93, 0.93], "mass": 60.0, "label": "Piaskownica"},
	"smietnik_0": {"kind": "knock", "box": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "hit": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "mass": 25.0, "label": "Kosz na śmieci"},
	"smietnik_1": {"kind": "knock", "box": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "hit": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "mass": 25.0, "label": "Kosz na śmieci"},
	"smietnik_2": {"kind": "knock", "box": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "hit": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "mass": 25.0, "label": "Kosz na śmieci"},
	"smietnik_3": {"kind": "knock", "box": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "hit": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "mass": 25.0, "label": "Kosz na śmieci"},
	"smietnik_4": {"kind": "knock", "box": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "hit": [-0.33, 0.33, 0.002, 1.099, -0.448, 0.4], "mass": 25.0, "label": "Kosz na śmieci"},
	"skrzynka_0": {"kind": "knock", "box": [-0.1, 0.119, 0.0, 1.31, -0.24, 0.26], "hit": [-0.1, 0.119, 0.0, 1.31, -0.24, 0.26], "mass": 12.0, "label": "Skrzynka na listy"},
	"skrzynka_1": {"kind": "knock", "box": [-0.21, 0.21, 0.0, 1.39, -0.13, 0.13], "hit": [-0.21, 0.21, 0.0, 1.39, -0.13, 0.13], "mass": 12.0, "label": "Skrzynka na listy"},
	"skrzynka_2": {"kind": "knock", "box": [-0.22, 0.22, 0.0, 1.445, -0.18, 0.18], "hit": [-0.22, 0.22, 0.0, 1.445, -0.18, 0.18], "mass": 12.0, "label": "Skrzynka na listy"},
	"grill_a": {"kind": "knock", "box": [-0.373, 0.373, 0.0, 1.113, -0.31, 0.354], "hit": [-0.32, 0.32, 0.0, 1.113, -0.3, 0.354], "mass": 14.0, "label": "Grill"},
	"grill_b": {"kind": "knock", "box": [-0.82, 0.82, 0.0, 1.192, -0.28, 0.333], "hit": [-0.82, 0.82, 0.0, 1.192, -0.28, 0.33], "mass": 45.0, "label": "Grill gazowy"},
	"stol_ogrodowy": {"kind": "knock", "box": [-0.75, 0.75, 0.0, 1.02, -0.473, 0.473], "hit": [-0.75, 0.75, 0.0, 1.02, -0.473, 0.473], "mass": 35.0, "label": "Stolik ogrodowy"},
	"stol_okragly": {"kind": "knock", "box": [-0.571, 0.571, 0.0, 1.02, -0.571, 0.571], "hit": [-0.57, 0.57, 0.0, 1.02, -0.57, 0.57], "mass": 25.0, "label": "Stolik ogrodowy"},
	"krzeslo_a": {"kind": "knock", "box": [-0.238, 0.238, 0.0, 0.904, -0.232, 0.235], "hit": [-0.24, 0.24, 0.0, 0.88, -0.27, 0.27], "mass": 8.0, "label": "Krzesło ogrodowe"},
	"krzeslo_b": {"kind": "knock", "box": [-0.279, 0.28, 0.0, 0.865, -0.325, 0.271], "hit": [-0.24, 0.24, 0.0, 0.88, -0.27, 0.27], "mass": 4.0, "label": "Krzesło ogrodowe"},
	"parasol": {"kind": "knock", "box": [-1.366, 1.366, 0.0, 2.475, -1.366, 1.366], "hit": [-0.12, 0.12, 0.0, 2.3, -0.12, 0.12], "mass": 15.0, "label": "Parasol"},
	"lezak": {"kind": "knock", "box": [-0.37, 0.37, 0.0, 0.795, -0.858, 0.9], "hit": [-0.325, 0.325, 0.0, 0.795, -0.858, 0.9], "mass": 15.0, "label": "Leżak"},
	"hustawka_ogrodowa": {"kind": "knock", "box": [-1.0, 1.0, 0.0, 1.82, -0.628, 0.625], "hit": [-1.0, 1.0, 0.0, 1.82, -0.628, 0.62], "mass": 40.0, "label": "Huśtawka ogrodowa"},
	"trampolina": {"kind": "knock", "box": [-1.41, 1.41, 0.0, 2.27, -1.4, 1.4], "hit": [-1.41, 1.41, 0.0, 2.27, -1.4, 1.4], "mass": 60.0, "label": "Trampolina"},
	"basenik": {"kind": "knock", "box": [-1.115, 1.072, 0.006, 0.56, -1.045, 1.045], "hit": [-1.045, 1.045, 0.006, 0.56, -1.045, 1.045], "mass": 40.0, "label": "Basenik"},
	"krasnal_a": {"kind": "knock", "box": [-0.201, 0.231, 0.0, 0.704, -0.132, 0.168], "hit": [-0.201, 0.21, 0.0, 0.68, -0.132, 0.168], "mass": 5.0, "label": "Krasnal"},
	"krasnal_b": {"kind": "knock", "box": [-0.135, 0.135, 0.0, 0.398, -0.523, 0.159], "hit": [-0.135, 0.135, 0.0, 0.398, -0.523, 0.15], "mass": 5.0, "label": "Krasnal"},
	"flaming": {"kind": "knock", "box": [-0.115, 0.115, 0.0, 1.015, -0.31, 0.313], "hit": [-0.11, 0.11, 0.0, 1.015, -0.3, 0.313], "mass": 2.0, "label": "Flaming"},
	"taczka": {"kind": "knock", "box": [-0.344, 0.344, 0.0, 0.96, -0.984, 0.815], "hit": [-0.33, 0.33, 0.0, 0.7, -0.95, 0.8], "mass": 20.0, "label": "Taczka"},
	"kompostownik": {"kind": "knock", "box": [-0.55, 0.55, 0.0, 0.97, -0.552, 0.552], "hit": [-0.55, 0.55, 0.0, 0.95, -0.54, 0.54], "mass": 60.0, "label": "Kompostownik"},
	"drewutnia": {"kind": "hard", "box": [-1.0, 1.48, 0.0, 1.707, -0.45, 0.465], "hit": [-1.0, 1.411, 0.0, 1.707, -0.45, 0.45]},
	"grzadka_a": {"kind": "flat", "box": [-0.53, 0.543, 0.0, 0.95, -1.3, 1.309], "hit": [-0.53, 0.543, 0.0, 0.95, -1.3, 1.309], "leafy": true},
	"grzadka_b": {"kind": "flat", "box": [-0.53, 0.543, 0.0, 0.95, -0.86, 0.85], "hit": [-0.53, 0.543, 0.0, 0.95, -0.86, 0.85], "leafy": true},
	"suszarka": {"kind": "knock", "box": [-1.385, 1.45, 0.0, 1.85, -0.4, 0.724], "hit": [-1.4, 1.4, 0.0, 1.85, -0.4, 0.4], "mass": 15.0, "label": "Suszarka z praniem"},
	"buda": {"kind": "knock", "box": [-0.506, 0.76, 0.0, 0.954, -0.52, 0.76], "hit": [-0.506, 0.68, 0.0, 0.954, -0.52, 0.679], "mass": 25.0, "label": "Buda"},
	"poidlo": {"kind": "knock", "box": [-0.36, 0.36, 0.0, 1.005, -0.36, 0.36], "hit": [-0.36, 0.36, 0.0, 1.005, -0.36, 0.36], "mass": 30.0, "label": "Poidło dla ptaków"},
	"kontener_a": {"kind": "hard", "box": [-1.16, 1.16, 0.0, 2.08, -2.5, 2.5], "hit": [-1.16, 1.16, 0.0, 2.08, -2.5, 2.5]},
	"kontener_b": {"kind": "hard", "box": [-1.16, 1.16, 0.0, 2.08, -2.5, 2.5], "hit": [-1.16, 1.16, 0.0, 2.08, -2.5, 2.5]},
	"palety": {"kind": "hard", "box": [-0.644, 0.619, 0.0, 0.869, -0.534, 0.538], "hit": [-0.644, 0.619, 0.0, 0.869, -0.534, 0.538]},
	"paleta_kartony": {"kind": "hard", "box": [-0.61, 0.61, 0.0, 1.129, -0.5, 0.533], "hit": [-0.61, 0.61, 0.0, 1.129, -0.5, 0.5]},
	"paleta_worki": {"kind": "hard", "box": [-0.61, 0.61, 0.0, 0.785, -0.5, 0.5], "hit": [-0.61, 0.61, 0.0, 0.785, -0.5, 0.5]},
	"beczka_a": {"kind": "knock", "box": [-0.305, 0.305, 0.0, 0.915, -0.305, 0.306], "hit": [-0.305, 0.305, 0.0, 0.9, -0.305, 0.305], "mass": 25.0, "label": "Beczka"},
	"beczka_b": {"kind": "knock", "box": [-0.305, 0.305, 0.0, 0.915, -0.305, 0.306], "hit": [-0.305, 0.305, 0.0, 0.9, -0.305, 0.306], "mass": 25.0, "label": "Zardzewiała beczka"},
	"koksownik": {"kind": "knock", "box": [-0.312, 0.312, 0.0, 1.14, -0.307, 0.307], "hit": [-0.305, 0.311, 0.0, 1.127, -0.305, 0.305], "mass": 20.0, "label": "Koksownik"},
	"ibc": {"kind": "hard", "box": [-0.61, 0.61, 0.0, 1.17, -0.501, 0.56], "hit": [-0.61, 0.61, 0.0, 1.17, -0.501, 0.56]},
	"zbiornik": {"kind": "hard", "box": [-0.872, 0.9, 0.0, 2.42, -1.85, 1.916], "hit": [-0.87, 0.9, 0.0, 2.25, -1.85, 1.916]},
	"zbiornik_duzy": {"kind": "hard", "box": [-2.05, 2.33, 0.0, 5.067, -2.035, 2.035], "hit": [-1.9, 1.9, 0.0, 4.5, -1.9, 1.9]},
	"wieza_cisnien": {"kind": "hard", "box": [-1.95, 1.95, 0.0, 9.4, -1.936, 1.936], "hit": [-1.6, 1.6, 0.0, 9.0, -1.6, 1.6]},
	"panele_sloneczne": {"kind": "hard", "box": [-2.385, 2.775, 0.0, 1.525, -2.08, 1.275], "hit": [-2.385, 2.775, 0.0, 1.525, -2.08, 1.275]},
	"beben_kablowy": {"kind": "knock", "box": [-0.49, 0.49, 0.0, 1.489, -0.75, 0.75], "hit": [-0.49, 0.49, 0.0, 1.489, -0.75, 0.75], "mass": 90.0, "label": "Bęben z kablem"},
	"rury": {"kind": "hard", "box": [-1.15, 1.15, 0.0, 1.21, -1.525, 1.577], "hit": [-1.15, 1.15, 0.0, 1.21, -1.525, 1.577]},
	"opony": {"kind": "knock", "box": [-0.365, 1.05, 0.007, 1.028, -0.365, 0.618], "hit": [-0.365, 1.05, 0.007, 1.028, -0.365, 0.618], "mass": 30.0, "label": "Opony"},
	"toi_toi": {"kind": "knock", "box": [-0.6, 0.6, 0.0, 2.65, -0.6, 0.68], "hit": [-0.6, 0.6, 0.0, 2.65, -0.6, 0.605], "mass": 70.0, "label": "Toi toi"},
	"agregat": {"kind": "knock", "box": [-0.69, 0.69, 0.004, 1.5, -1.0, 1.879], "hit": [-0.68, 0.68, 0.0, 1.3, -1.0, 1.1], "mass": 120.0, "label": "Agregat"},
	"zwir": {"kind": "hard", "box": [-1.249, 1.305, 0.0, 1.355, -1.262, 1.221], "hit": [-1.0, 1.1, 0.0, 0.75, -0.95, 0.95]},
	"piasek": {"kind": "hard", "box": [-1.235, 1.301, 0.0, 1.355, -1.314, 1.21], "hit": [-1.0, 1.1, 0.0, 0.75, -0.95, 0.95]},
	"skrzynie": {"kind": "hard", "box": [-0.835, 1.035, 0.0, 1.4, -0.515, 0.515], "hit": [-0.835, 1.035, 0.0, 1.4, -0.515, 0.515]},
	"skrzynki": {"kind": "knock", "box": [-0.47, 0.519, 0.0, 1.25, -0.17, 0.174], "hit": [-0.47, 0.519, 0.0, 1.25, -0.17, 0.174], "mass": 12.0, "label": "Skrzynki po piwie"},
	"billboard": {"kind": "hard", "box": [-3.3, 3.3, 0.0, 7.15, -1.445, 1.22], "hit": [-2.4, 2.4, 0.0, 4.4, -0.35, 0.2]},
	"suwnica": {"kind": "flat", "box": [-4.72, 4.75, 0.02, 40.15, -16.05, 34.2], "hit": [-4.5, 4.5, 0.0, 24.0, -9.0, 0.0]},
	"suwnica_wozek": {"kind": "flat", "box": [-2.579, 2.579, 13.72, 26.056, -4.005, 2.1], "hit": [-1.0, 1.0, 14.0, 26.0, -1.0, 1.0]},
	"poler": {"kind": "flat", "box": [-0.47, 0.47, 0.0, 0.6, -0.34, 0.34], "hit": [-0.47, 0.47, 0.0, 0.6, -0.34, 0.34]},
	"odbojnica": {"kind": "flat", "box": [-1.25, 1.25, 0.0, 0.051, -0.18, 0.57], "hit": [-1.25, 1.25, 0.0, 0.051, -0.18, 0.57]},
	"statek_a": {"kind": "flat", "box": [-7.97, 7.97, 0.0, 20.77, -37.013, 42.148], "hit": [-7.97, 7.97, 0.0, 20.77, -37.013, 42.148]},
	"statek_b": {"kind": "flat", "box": [-7.77, 7.77, 0.0, 20.57, -37.013, 42.236], "hit": [-7.77, 7.77, 0.0, 20.57, -37.013, 42.236]},
	"statek_c": {"kind": "flat", "box": [-7.77, 7.77, 0.0, 20.77, -37.013, 42.148], "hit": [-7.77, 7.77, 0.0, 20.77, -37.013, 42.148]},
	"holownik": {"kind": "flat", "box": [-2.968, 2.968, 0.0, 10.56, -7.777, 8.669], "hit": [-2.968, 2.968, 0.0, 10.56, -7.777, 8.669]},
	"boja_a": {"kind": "flat", "box": [-1.3, 1.3, 0.0, 3.65, -1.3, 1.3], "hit": [-1.3, 1.3, 0.0, 3.65, -1.3, 1.3]},
	"boja_b": {"kind": "flat", "box": [-1.3, 1.3, 0.0, 3.65, -1.3, 1.3], "hit": [-1.3, 1.3, 0.0, 3.65, -1.3, 1.3]},
	"ulica_pas": {"kind": "flat", "box": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "hit": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "road": true},
	"ulica_a": {"kind": "flat", "box": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "hit": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "road": true},
	"ulica_b": {"kind": "flat", "box": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "hit": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "road": true},
	"ulica_c": {"kind": "flat", "box": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "hit": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "road": true},
	"ulica_pasy": {"kind": "flat", "box": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "hit": [-4.5, 4.5, 0.0, 0.035, -4.5, 4.5], "road": true},
	"ulica_zakret": {"kind": "flat", "box": [-4.5, 4.512, 0.0, 0.035, -4.5, 4.512], "hit": [-4.5, 4.512, 0.0, 0.035, -4.5, 4.512], "road": true},
	"ulica_t": {"kind": "flat", "box": [-4.5, 4.512, 0.0, 0.035, -4.512, 4.512], "hit": [-4.5, 4.512, 0.0, 0.035, -4.512, 4.512], "road": true},
	"ulica_krzyz": {"kind": "flat", "box": [-4.512, 4.512, 0.0, 0.035, -4.512, 4.512], "hit": [-4.512, 4.512, 0.0, 0.035, -4.512, 4.512], "road": true},
	"filar": {"kind": "flat", "box": [-3.8, 3.8, 0.0, 0.1, -1.06, 1.27], "hit": [-3.8, 3.8, 0.0, 0.1, -1.06, 1.27]},
	"lampa_estakada": {"kind": "flat", "box": [-2.75, 2.75, 0.0, 8.22, -0.17, 0.17], "hit": [-2.75, 2.75, 0.0, 8.22, -0.17, 0.17]},
	"tunel": {"kind": "flat", "box": [-21.228, 21.228, 0.0, 15.7, -3.6, 5.746], "hit": [-1.0, 1.0, 0.0, 1.0, -1.0, 1.0]},
	"zapora": {"kind": "flat", "box": [-4.0, 4.0, 0.0, 1.538, -0.42, 0.42], "hit": [-4.0, 4.0, 0.0, 1.538, -0.42, 0.42]},
	"tablica_a": {"kind": "flat", "box": [-1.2, 1.2, 0.0, 2.78, -0.177, 0.077], "hit": [-1.2, 1.2, 0.0, 2.78, -0.177, 0.077]},
	"tablica_b": {"kind": "flat", "box": [-1.2, 1.2, 0.0, 2.78, -0.177, 0.077], "hit": [-1.2, 1.2, 0.0, 2.78, -0.177, 0.077]},
	"plot_beton": {"kind": "flat", "box": [-0.1, 0.1, 0.0, 2.13, -0.09, 1.92], "hit": [-0.1, 0.1, 0.0, 2.13, -0.09, 1.92]},
	"plot_siatka": {"kind": "flat", "box": [-0.12, 0.273, 0.0, 2.373, -0.117, 2.5], "hit": [-0.12, 0.273, 0.0, 2.373, -0.117, 2.5]},
	"plot_beton_slup": {"kind": "flat", "box": [-0.1, 0.1, 0.0, 2.13, -0.09, 0.09], "hit": [-0.1, 0.1, 0.0, 2.13, -0.09, 0.09]},
	"plot_siatka_slup": {"kind": "flat", "box": [-0.12, 0.26, 0.0, 2.354, -0.117, 0.117], "hit": [-0.12, 0.26, 0.0, 2.354, -0.117, 0.117]},
	"brama_slup": {"kind": "flat", "box": [-0.2, 0.2, 0.0, 2.56, -0.2, 0.2], "hit": [-0.2, 0.2, 0.0, 2.56, -0.2, 0.2]},
	"brama_skrzydlo": {"kind": "flat", "box": [-0.09, 0.09, 0.0, 1.88, 0.0, 6.0], "hit": [-0.09, 0.09, 0.0, 1.88, 0.0, 6.0]},
	"szlaban": {"kind": "flat", "box": [-0.259, 1.374, 0.0, 5.846, -0.2, 0.29], "hit": [-0.259, 1.374, 0.0, 5.846, -0.2, 0.29]},
	"plotek": {"kind": "flat", "box": [-0.045, 0.085, 0.0, 1.002, -0.045, 1.5], "hit": [-0.045, 0.085, 0.0, 1.002, -0.045, 1.5]},
}


static func path(name: String) -> String:
	return DIR + name + ".glb"


static func material(model: String) -> ShaderMaterial:
	var d: Dictionary = info(model)
	return ROAD_MATERIAL if d.has("road") else (LEAF_MATERIAL if d.has("leafy") else MATERIAL)


## Czy materiał bierze kolory z look() (INSTANCE_CUSTOM).
static func owns(mat: Material) -> bool:
	return mat == MATERIAL or mat == LEAF_MATERIAL


static func info(model: String) -> Dictionary:
	return DATA.get(model.get_file().get_basename(), {}) if model.begins_with(DIR) else {}


static func box(name: String, key: String = "box") -> AABB:
	var b: Array = DATA[name][key]
	return AABB(Vector3(b[0], b[2], b[4]), Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4]))


## Kolory i warianty (jak INSTANCE_CUSTOM budynków) z miejsca, w którym rzecz stoi - bez losowania,
## więc u wszystkich graczy tak samo.
static func look(at: Vector3) -> Color:
	var h: int = absi(hash(Vector3i((at * 20.0).round())))
	return Color(h % 16, (h >> 4) % 8, (h >> 7) % 8, (h >> 10) % 997)
