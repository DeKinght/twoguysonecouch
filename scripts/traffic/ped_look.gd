class_name PedLook
extends RefCounted
## Losowe kolory przechodniów i klientów: skóra, włosy, ubrania. Jeden model = dziesiątki różnych ludzi.
##
## Wygląd wynika z samego ziarna (id pieszego albo `look` klienta), więc u wszystkich graczy jest ten sam
## i nic nie trzeba przesyłać. Strefy na teksturach to maski z tools/characters/ped_zones.py, a kolor
## podmienia shaders/pedestrian.gdshader - cienie i szwy zostają z oryginału.
##
## Palety są dobrane ręcznie do postaci: części, które muszą do siebie pasować (sweter i romby, kapelusz
## i pasek), losują się razem jako zestaw. "" = zostaje namalowany kolor. Kolory to sRGB tekstury,
## w grze światło je rozjaśnia - dlatego są ciemniejsze, niż się wydaje.

enum {SKIN, HAIR, TOP, BOTTOM, HAT, SHOES, EXTRA1, EXTRA2}

const SHADER: Shader = preload("res://shaders/pedestrian.gdshader")
const DIR: String = "res://assets/characters/looks/"
const NAMES: Array[String] = ["ziomek", "kark", "babcia", "grubas", "nerd", "czarnababa", "czarnygruby", "meksykanin", "chinczyk", "wazniak", "wazniak", "influ", "mafiozo", "dziadek", "diler", "zul", "robotnik", "brygadzista", "kamerdyner", "pimp", "moherowa", "profesor", "listonosz", "gliniarz"]

## Namalowany kolor stref (wypisuje go ped_zones.py; buty ziomka - czerwień cholewki, bez podeszwy).
## Kolejność jak w enum. U bossa HAIR to najniższy pas swetra, u mafioza HAT to kapelusz (nie ma go na teksturze).
const BASE: Array[Array] = [
	["8e5638", "", "763ab6", "8697aa", "111213", "bc2421", "", ""],
	["d1835f", "", "f7f7f6", "2d333a", "", "191310", "", ""],
	["e8b196", "a4a19c", "662b2e", "1a1f25", "", "161714", "", ""],
	["cf9577", "1c1309", "cdc0ae", "3c3e3f", "", "0e2032", "", ""],
	["dfa88e", "2d1e13", "b48447", "5b3a1f", "", "", "774d28", ""],
	["7a4e38", "24180f", "764885", "171717", "f4c45e", "", "d86b4d", ""],
	["7b4d38", "1d2741", "d4a45e", "151b2b", "0e100e", "c69559", "ab3939", "396d69"],
	["b77453", "1a1713", "145c64", "172e42", "edd9b7", "512d15", "", ""],
	["d7a07b", "38342c", "b34331", "b59f7e", "c4ae8e", "", "998562", "353c2a"],
	["e7ae91", "382c24", "452f1b", "452f1a", "f8e59f", "0a0a0a", "05371b", "f7f0e8"],
	["e7ae91", "382c24", "452f1b", "452f1a", "f8e59f", "0a0a0a", "05371b", "f7f0e8"],
	["cc8e64", "e2caa1", "d96087", "f6ece1", "d15e82", "bb4c6d", "31251e", "faf5ee"],
	["e0a385", "0f0f0e", "0f0f0f", "393939", "3b3c3e", "10100f", "f2e6d1", "f2e7d3"],
	["fcb7a4", "bbbbbb", "222325", "363637", "1e1e21", "151616", "535354", "fefefe"],
	["fabea7", "a98771", "30343f", "4a4b4d", "", "2e2e31", "2a2b2c", ""],
	["f7ab9e", "70665f", "66645e", "322822", "76554a", "", "503927", "a99880"],
	["d28f7b", "995531", "4c5358", "3f3b35", "ece6df", "775e44", "ca7443", ""],
	["d98f7a", "6b5f55", "b5a081", "1b2127", "12283f", "463421", "b0bb4c", ""],
	["", "", "", "", "", "", "", ""],
	["885b45", "141313", "59285e", "bb9054", "4f2374", "562b5f", "", ""],
	["ebb094", "a0999b", "2a503e", "856f5f", "9f3b50", "4a3425", "", ""],
	["e1aa93", "8e8b89", "172a44", "9f8f79", "4c2612", "412516", "59212e", "aebed1"],
	["e9ab91", "433025", "", "", "", "", "", ""],
	["a06953", "2a2620", "1c1e27", "343534", "", "181916", "", ""],
]
## Kto nosi kapelusz (osobna siatka): mafiozo fedorę (Fedora, wstążka - EXTRA1), pimp swój z piórem (PimpHat, opaska - BOTTOM). Filc to kolor strefy HAT.
const HATS: Array[String] = ["mafiozo", "pimp"]
## Kto nosi okulary na końcu nosa (Specs), pejsy w kolorze włosów i frędzle (Dangle).
const SPECS: Array[String] = ["dziadek"]

## Strefa bez cieniowania po jasności: krata i wąs taryfiarza (maska mówi, ile w pikselu ciemnego koloru).
const FLAT: Dictionary = {7: [TOP, HAIR]}

## Palety: na wariant lista [strefy, zestawy kolorów]. Z każdej listy losuje się jeden zestaw.
const PALETTES: Array[Array] = [
	# Ziomek: koszula, czapka i buty razem; spodnie zawsze spokojne.
	[
		[[SKIN], [[""], ["7a4729"], ["5f3822"], ["a0673f"]]],
		[[TOP, HAT, SHOES], [["", "", ""], ["1f6b45", "", "1c1c1e"], ["96242a", "", ""], ["2456a0", "1a2440", "1d4fa0"],
				["26262b", "8c1d22", ""], ["1c7278", "d4d2cc", "8a8d90"], ["b8591f", "", "1c1c1e"], ["6d7177", "1a2440", "1d4fa0"],
				["b8932c", "", "1c1c1e"], ["5c6236", "4a4034", "4a4034"], ["7690b4", "8c1d22", ""], ["6a2440", "55585c", "8a8d90"]]],
		[[BOTTOM], [[""], ["35465e"], ["1f2125"], ["8d7c5c"], ["63676c"], ["5b7088"]]],
	],
	# Kark: podkoszulek i dresy.
	[
		[[SKIN], [[""], ["df9b7b"], ["bb6f4b"], ["c97a52"]]],
		[[TOP], [[""], [""], ["202124"], ["8b8e92"], ["20304e"], ["6c2028"], ["555b3c"], ["7d97ab"]]],
		[[BOTTOM], [[""], ["18191b"], ["6b6f74"], ["1c2b50"], ["454b34"], ["46343a"]]],
		[[SHOES], [[""], [""], ["1d3f86"], ["8c1d22"], ["4b4e52"]]],
	],
	# Babcia: włosy siwe, białe, z płukanką albo świeżo od fryzjera.
	[
		[[SKIN], [[""], ["efc0a8"], ["dba386"]]],
		[[HAIR], [[""], [""], ["cdcac5"], ["a596b8"], ["97a4b6"], ["b0946a"], ["6e4334"], ["5d4536"]]],
		[[TOP], [[""], ["2b5240"], ["2a3659"], ["94702f"], ["a2646d"], ["6b5b88"], ["9a8468"], ["66696e"], ["29606a"], ["8a4a2c"]]],
		[[BOTTOM], [[""], ["1b1b1d"], ["3d2d23"], ["494b50"], ["3d2030"], ["2c3a30"]]],
		[[SHOES], [[""], [""], ["3f2a1c"], ["3c1c22"]]],
	],
	# Grubas: znoszony podkoszulek i dres.
	[
		[[SKIN], [[""], ["dca98e"], ["c1865f"], ["d99682"]]],
		[[HAIR], [[""], ["3a2515"], ["5a3b22"], ["74706a"], ["100e0c"]]],
		[[TOP], [[""], ["dedbd4"], ["8d8f90"], ["8aa2b4"], ["7c8062"], ["435069"], ["c4b47e"], ["8a5a50"]]],
		[[BOTTOM], [[""], ["27324a"], ["4a3b2e"], ["474b32"], ["4d2428"], ["777a7c"], ["1b1c1e"]]],
		[[SHOES], [[""], ["161618"], ["3e2a1c"], ["7a1e22"], ["1f4a34"]]],
	],
	# Nerd: sweter i romby w parze.
	[
		[[SKIN], [[""], ["ecbfa9"], ["d29b7c"]]],
		[[HAIR], [[""], ["17130f"], ["5f4027"], ["94703f"], ["96481f"], ["b08a52"]]],
		[[TOP, EXTRA1], [["", ""], ["3e6b4a", "21402b"], ["7a2c34", "43181e"], ["33486f", "1a2643"], ["888a8d", "4a4d52"],
				["6b8fb0", "2f4a68"], ["6c4b32", "b8935c"], ["75628e", "42345a"], ["2f6a6c", "183c40"], ["c4b594", "8a5a34"]]],
		[[BOTTOM], [[""], ["242d41"], ["55585c"], ["968360"], ["1f2023"], ["494b34"]]],
	],
	# Tonya: dres i opaska na włosach w parze.
	[
		[[SKIN], [[""], ["68402d"], ["8c5d44"], ["573524"]]],
		[[HAIR], [[""], ["131110"], ["35221a"]]],
		[[TOP, HAT, EXTRA1], [["", "", ""], ["9a3b70", "e8d9bc", "9a3b70"], ["1f7074", "dd9440", "8c3f22"], ["93292f", "e6d8bc", "93292f"],
				["2a4d9c", "", ""], ["2f7547", "", "8a4a20"], ["b05a28", "3f9490", "1d4a52"], ["2b2b2f", "d4688c", "7a2648"],
				["7e8186", "9a70b0", "4a2a60"], ["b88a2c", "5a4030", "d8a048"]]],
		[[BOTTOM], [[""], [""], ["3b3c40"], ["1d2744"], ["3f1c28"], ["33302a"]]],
	],
	# Boss: pasy swetra od góry (złoty, czerwony, morski, granat) jako zestaw.
	[
		[[SKIN], [[""], ["674030"], ["8b5b43"], ["563626"]]],
		[[TOP, EXTRA1, EXTRA2, HAIR], [["", "", "", ""], ["d6c5a0", "8a5a34", "5c6238", "3a281e"], ["c8a05a", "2f6b4c", "962e2e", "1c1d20"],
				["9db1c6", "3f6aa0", "26406e", "151f38"], ["d08546", "8a2f3c", "5a2a55", "2a1a38"], ["c6c4be", "85878b", "4a4d52", "1c1d20"],
				["d8c9a8", "2f7478", "1f4a66", "18243e"], ["cfa84e", "3a3a3e", "8a2a2c", "1a1a1c"]]],
		[[BOTTOM], [[""], ["121214"], ["2d2f33"], ["34261c"], ["334866"]]],
		[[HAT], [[""], [""], ["1b2442"], ["3c2a1e"], ["4c4e52"], ["4a1c22"]]],
		[[SHOES], [[""], ["5a3923"], ["1e1c1b"], ["8a5e38"]]],
	],
	# Taryfiarz: kapelusz i skóry (pas, opaska kapelusza, kowbojki) w parze; koszula zawsze w kratę.
	[
		[[SKIN], [[""], ["c98a67"], ["a16243"], ["8f573b"]]],
		[[HAIR], [[""], [""], ["2f2119"], ["5f5d59"], ["8a8782"]]],
		[[TOP], [[""], ["8c1c20"], ["1b4586"], ["256032"], ["643e20"], ["26262a"], ["55306e"], ["ac5218"], ["8a6a14"]]],
		[[BOTTOM], [[""], ["58718a"], ["18191c"], ["3e2d20"], ["4a4c50"]]],
		[[HAT, SHOES], [["", ""], ["ab8656", ""], ["24201d", "1c1916"], ["57392a", "7a4c28"], ["e6e2d8", "1c1916"], ["8b8478", "3a2a1e"], ["c4a878", "7a4c28"]]],
	],
	# Turysta: kapelusik, kamizelka i spodenki w zestawie, pod spodem kolorowa koszulka.
	[
		[[SKIN], [[""], ["e2b494"], ["ca9069"]]],
		[[HAIR], [[""], [""], ["2e2118"], ["7e7b76"], ["b2afa9"]]],
		[[TOP], [[""], ["2f5f9a"], ["3a7848"], ["dcd8ce"], ["c0942c"], ["27365c"], ["b8642a"], ["7ba2c0"], ["7a4a78"]]],
		[[HAT, EXTRA1, BOTTOM], [["", "", ""], ["7d8059", "5f6442", "8b8a64"], ["9c9e9e", "6b6e70", "85888a"], ["2a3654", "998562", "b59f7e"],
				["dcd8ce", "7c8084", "3a4358"], ["876849", "694e36", "a08b69"], ["7f94a4", "586d7d", "b3a686"], ["c3ae8e", "4a4c50", "6b5a44"]]],
		[[EXTRA2], [[""], ["1f1f21"], ["84291f"], ["243f6c"], ["a8621f"]]],
	],
	# Ważniak: garnitur z butami, krawat dobrany do poszetki (u niego i u Janusza poszetka to strefa HAT, EXTRA2 to koszula).
	[
		[[SKIN], [[""], ["f0bfa5"], ["d69a7c"], ["e29d86"]]],
		[[HAIR], [[""], [""], ["1c1815"], ["6e6a66"], ["b9b5ae"], ["6a4326"]]],
		[[TOP, BOTTOM, SHOES], [["", "", ""], ["1f2a44", "1f2a44", ""], ["2c2d31", "2c2d31", ""], ["5b5e64", "5b5e64", ""], ["8a7a5e", "8a7a5e", "4a2c18"],
				["33452f", "33452f", "3a2414"], ["571d26", "571d26", ""], ["17181a", "17181a", ""], ["2b4a5a", "2b4a5a", "3a2414"],
				["7a4a24", "7a4a24", "4a2c18"], ["b9ab8c", "b9ab8c", "6a3f22"], ["452a50", "452a50", ""]]],
		[[EXTRA1, HAT], [["", ""], ["8c1c22", "f0ece2"], ["1d3f86", "c8dcf0"], ["b8862a", "b8862a"], ["6a2a6e", "e0b0d8"], ["b8501e", "f2d9b0"], ["1a1a1c", "a82a2a"]]],
	],
	# Janusz: garnitur (góra i dół z jednego kompletu, ta sama tkanina) z krawatem, koszula biała albo ledwo kolorowa.
	[
		[[SKIN], [[""], ["e9b59c"], ["d99a7c"], ["e39d86"]]],
		[[HAIR], [[""], [""], ["1f1a17"], ["5a3c26"], ["6e6863"], ["7d7975"]]],
		[[TOP, BOTTOM, EXTRA1], [["", "", ""], ["1c2540", "1c2540", "7a1c22"], ["1c2540", "1c2540", "b08a3c"], ["35373b", "35373b", "23406e"],
				["35373b", "35373b", "6a1f2c"], ["5e6166", "5e6166", "1f3558"], ["7d6d54", "7d6d54", "4a1f1c"], ["2c3a2e", "2c3a2e", "8a6a2a"],
				["4a1f26", "4a1f26", "a8925c"], ["1b1b1d", "1b1b1d", "8c1d22"], ["6b4a2c", "6b4a2c", "1f5a5c"], ["4c5a70", "4c5a70", "7a3a1c"]]],
		[[EXTRA2], [[""], [""], [""], ["c9d6e4"], ["e6d9b8"], ["dcc3c4"]]],
		[[SHOES], [[""], [""], ["3a2114"], ["5a3820"]]],
	],
	# Influ: futerko, szpilki i gumka do włosów zawsze w jednym kolorze (tak każe marka), spódnica i rajstopy do pary.
	[
		[[SKIN], [[""], [""], ["e0aa84"], ["b87a50"], ["d9824e"]]],
		[[HAIR], [[""], [""], [""], ["f0e4cc"], ["6b4429"], ["2c211c"], ["b4552e"], ["e6a3b8"], ["a9b4c8"]]],
		[[TOP, SHOES, HAT, BOTTOM, EXTRA1], [["", "", "", "", ""], ["", "", "", "2b2529", ""], ["8f5fc0", "6f45a0", "8f5fc0", "", ""], ["58b7b2", "3a918d", "58b7b2", "", ""],
				["e8dccb", "c9a27a", "c9a27a", "c9a27a", "8a6448"], ["d23a3a", "a82626", "d23a3a", "", ""], ["2f2c31", "2a2529", "d96087", "d96087", ""],
				["7fa8dc", "5a82b8", "7fa8dc", "", "d8b49a"], ["c8e04a", "2a2529", "c8e04a", "2b2529", ""], ["c08a4e", "7a4c28", "c08a4e", "e8dccb", "5a3b28"],
				["f3b8cc", "e58aa8", "f3b8cc", "", "c99a78"], ["e08a3a", "b8641e", "e08a3a", "3a2c28", ""]]],
		[[EXTRA2], [[""], [""], ["1d1b1e"], ["d96087"], ["c9a24a"]]],
	],
	# Mafiozo: cały strój z jednej szafy - koszula, krawat z szelkami i wstążką, spodnie w prążki z fedorą, dwukolorowe buty.
	[
		[[SKIN], [[""], [""], ["ebb79b"], ["cd9070"]]],
		[[HAIR], [[""], [""], [""], ["2a1c14"], ["55524e"], ["8b8782"]]],
		[[TOP, EXTRA1, BOTTOM, HAT, SHOES, EXTRA2], [["", "", "", "", "", ""], ["", "", "", "", "", ""],
				["", "94191f", "26272a", "1d1d1f", "", ""], ["e4dfd4", "1b1b1d", "303134", "232326", "", ""],
				["571a20", "", "343436", "2c2c2f", "", ""], ["1b2540", "d3bd8a", "2a3448", "222b40", "", ""],
				["e4dfd4", "7a1c24", "243050", "1f2840", "2c1a10", ""], ["203a2c", "e2d4b4", "4a3a2b", "44352a", "3a2315", ""],
				["d6c7a6", "6b1c22", "5c4734", "523f30", "44291a", ""], ["8ea3b8", "1d2a4a", "55585e", "50535a", "", ""],
				["595c62", "17171a", "2a2b2e", "28292c", "", "c9c6bf"], ["3a2140", "c2c3c8", "35353a", "303035", "", ""]]],
	],
	# Dziadek: marynarka, spodnie i kamizelka z jednego sklepu, najczęściej czarne; jarmułka (HAT) i koszula (EXTRA2) osobno.
	[
		[[SKIN], [[""], [""], ["f0b59d"], ["e2a488"]]],
		[[HAIR], [[""], ["a9a7a4"], ["dddbd6"], ["8f8c87"], ["a8a198"]]],
		[[TOP, BOTTOM, EXTRA1], [["", "", ""], ["", "", ""], ["", "", "2a2a2c"], ["1f2940", "2a3245", "414b61"], ["30271f", "3b3129", "5e4f41"],
				["42444a", "33353a", "6a6c71"], ["27302b", "343b36", "535d50"], ["222325", "4a4b4e", "66302f"]]],
		[[HAT], [[""], [""], [""], ["1c2543"], ["4a1b24"], ["34373d"]]],
		[[EXTRA2], [[""], [""], [""], ["ebe3cf"], ["d6e0ea"]]],
		[[SHOES], [[""], [""], [""], ["35231a"]]],
	],
	# Diler: ciemne bluzy (ma go nie być widać), znoszone dresy, broda jak po czterech nocach bez snu.
	[
		[[SKIN], [[""], [""], ["f0c4b0"], ["e0a68c"], ["c98f70"]]],
		[[HAIR], [[""], [""], ["6b4a34"], ["4a3527"], ["8a8078"], ["b08d62"]]],
		[[TOP], [[""], [""], ["1f2022"], ["45474b"], ["2c3b30"], ["46232a"], ["3f3a30"], ["2f2b40"], ["233f49"]]],
		[[BOTTOM], [[""], ["232427"], ["2b3346"], ["6a6c70"], ["4b4a3a"]]],
		[[SHOES], [[""], [""], ["3d2f26"], ["55575b"]]],
		[[EXTRA1], [[""], [""], ["3c4030"], ["4a3324"]]],
	],
	# Żul: płaszcze po kimś, wszystko wyblakłe i przybrudzone. Nos zawsze czerwony, buty zawsze nie do pary.
	[
		[[SKIN], [[""], [""], ["eda08c"], ["d99078"]]],
		[[HAIR], [[""], [""], ["8f8983"], ["5a4636"], ["b0aaa2"], ["6e4a34"]]],
		[[TOP], [[""], [""], ["6b5a45"], ["4d5540"], ["47505c"], ["5c4238"], ["7a6e58"], ["3f3d3c"]]],
		[[BOTTOM], [[""], ["3a3d45"], ["4a4636"], ["2b2b2d"]]],
		[[HAT, EXTRA1], [["", ""], ["4f5b3e", ""], ["7a3030", "3a3a3c"], ["3e4c63", "4a4038"], ["8a6a2e", ""], ["4a4a4c", "5a3b2a"]]],
		[[EXTRA2], [[""], ["8d8f8a"], ["9a8f7c"]]],
	],
	# Robotnik: najczęściej rudy; skóra dobrana do włosów, od bladej po opaloną w słońcu, kask i kamizelka w kolorach z budowy, reszta z magazynu z ciuchami roboczymi.
	[
		[[SKIN, HAIR], [["", ""], ["", ""], ["", ""], ["e2a68f", "b5652f"], ["eab8a2", "c27a3c"], ["dfa48b", "b9925a"], ["d69a7f", "6e4a30"], ["cf9477", "4a3424"]]],
		[[HAT], [[""], [""], [""], ["f0c02c"], ["f0c02c"], ["e5702a"], ["2f62a8"], ["b5332c"], ["3f7d4c"]]],
		[[EXTRA1], [[""], [""], [""], ["c9d72f"], ["c9d72f"], ["c9412b"]]],
		[[TOP], [[""], [""], ["2f3b55"], ["5a5d42"], ["a9a8a2"], ["66302f"], ["4f6d8c"], ["2b2c2e"]]],
		[[BOTTOM], [[""], [""], ["2f3a4e"], ["5d5140"], ["55575a"], ["4a4f3c"]]],
		[[SHOES], [[""], [""], ["4a3626"], ["2f2e2d"], ["9a7043"]]],
	],
	# Brygadzista: włosy, brwi i wąs w jednym kolorze, najczęściej szpakowate; skóra od bladej po opaloną, kask najczęściej granatowy albo biały.
	[
		[[SKIN], [[""], [""], ["ecb7a0"], ["e2a48c"], ["d2957a"], ["c98b6f"]]],
		[[HAIR], [[""], [""], [""], ["8d8882"], ["a8a39c"], ["4a3a2e"], ["75543a"], ["33302d"]]],
		[[HAT], [[""], [""], [""], ["e6e2da"], ["e6e2da"], ["dfae2a"], ["ac352e"], ["33704a"]]],
		[[EXTRA1], [[""], [""], [""], ["d0702f"], ["d0702f"], ["bf4230"]]],
		[[TOP], [[""], [""], ["8b9fb0"], ["a39f97"], ["767f5f"], ["7f5142"], ["5b6a7c"], ["c9c4ba"]]],
		[[BOTTOM], [[""], [""], ["3d3831"], ["474b39"], ["4b4c4f"], ["5a4e3e"]]],
		[[SHOES], [[""], [""], ["2b2928"], ["5f4329"], ["7c5a35"]]],
	],
	# Kamerdyner: jest jeden na świecie, więc zawsze w swoich kolorach (i bez masek).
	[],
	# Pimp: koszula, kapelusz i podeszwy w jednym kolorze; garnitur zawsze w cętki - lampart, pantera śnieżna, jaguar albo beż.
	[
		[[SKIN], [[""], [""], ["75492f"], ["63402f"], ["9a6a4e"]]],
		[[HAIR], [[""], [""], [""], ["24150c"], ["4a4745"]]],
		[[TOP, HAT, SHOES], [["", "", ""], ["", "", ""], ["6a1626", "5e1422", "5a1422"], ["14523f", "124838", "144a3a"], ["1d2f6e", "1a2a62", "1c2c62"],
				["1b1a1e", "1d1b20", "1d1b20"], ["8a2458", "7a204e", "7a204e"], ["0f5a66", "0e505a", "0f505a"]]],
		[[BOTTOM], [[""], [""], [""], ["b9b2a6"], ["a87438"], ["c9a877"]]],
	],
	# Moherowa: płaszcz i beret razem (beret zawsze żywszy), włosy po płukance, rajstopy i botki spokojne.
	[
		[[SKIN], [[""], ["f0bea6"], ["dea488"]]],
		[[HAIR], [[""], [""], ["a898b4"], ["94a2b4"], ["c9c5c0"], ["a07a58"], ["6a4234"]]],
		[[TOP, HAT], [["", ""], ["", "b0752c"], ["6b2433", "2e6652"], ["2b3a5c", "a83a44"], ["2b3a5c", "8e9cb4"], ["7a5a36", "7a2f3c"], ["6e6a68", "9c4a7c"],
				["4a3350", "b58a3c"], ["8f4a30", "3f6b5a"], ["3c5a66", "c08a94"], ["93805f", "4c6a44"], ["333236", "b03a30"]]],
		[[BOTTOM], [[""], [""], ["4a4340"], ["9a8068"], ["3a3a40"]]],
		[[SHOES], [[""], [""], ["1e1b1a"], ["5c2a26"]]],
	],
	# Profesor: stonowane swetry z krawatem dobranym do pary, koszula biała, błękitna albo kremowa, włosy od szpakowatych po białe.
	[
		[[SKIN], [[""], [""], ["ecb8a2"], ["d79c82"]]],
		[[HAIR], [[""], [""], ["b9b6b3"], ["d2cfcb"], ["a5a19d"]]],
		[[TOP, EXTRA1], [["", ""], ["", ""], ["", "8a6a2c"], ["23402f", "6b2a22"], ["23402f", "2b3550"], ["4f1f28", "23304c"], ["5b4630", "2f4a3a"],
				["7b7670", "4a1f2b"], ["8a7350", "233a5a"], ["3a3c40", "7a2a2e"], ["3f5563", "5a2230"], ["4b4a34", "8a5a2a"]]],
		[[BOTTOM], [[""], [""], ["6d6459"], ["4c4b4d"], ["3b3f4a"], ["6a513a"]]],
		[[EXTRA2], [[""], [""], ["ece8e0"], ["ece8e0"], ["e6dcc2"]]],
		[[SHOES], [[""], [""], ["201c1a"], ["5a3a22"]]],
		[[HAT], [[""], [""], [""], ["1b1a1a"], ["5a5c60"]]],
	],
	# Listonosz: mundur, czapka i torba to przydział, więc zawsze te same - różnią się tylko ludzie.
	[
		[[SKIN], [[""], [""], ["f2bda6"], ["dc9f85"], ["b97a5c"], ["7d4f39"]]],
		[[HAIR], [[""], [""], ["2a211d"], ["6e4a2c"], ["8a8682"], ["b9b6b2"]]],
	],
	# Gliniarz: mundur jeden dla wszystkich (czapka z tego samego sukna), ludzie różni: odcienie brązu i włosy od czarnych po szpakowate.
	# Koszula granatowa, spodnie ciemniejsze: namalowany, prawie czarny mundur był z daleka jedną czarną plamą.
	[
		[[TOP, BOTTOM], [["2c3f68", "1f2739"]]],
		[[SKIN], [["42271a"], ["3a2217"], ["321d13"], ["47291b"], ["2c1a12"]]],
		[[HAIR], [["1a1715"], ["1a1715"], ["25201d"], ["57534f"], ["77736e"]]],
	],
]

## Gospodyni Willi Influencerki zawsze wygląda jak na plakatach: ziarno, które daje same namalowane kolory.
static var _plain: Dictionary = {}


## Pierwsze ziarno, w którym postać ma wszystkie kolory oryginalne.
static func plain_look(variant: int) -> int:
	if not _plain.has(variant):
		var look: int = 1
		while look < 20000 and "".join(roll(variant, look)) != "":
			look += 1
		_plain[variant] = look
	return _plain[variant]

const LUMA: Vector3 = Vector3(0.299, 0.587, 0.114)
## Ciemne strefy (czarna czapka, włosy) mają drobne różnice jasności - od tej jasności w dół liczymy cienie łagodniej.
const DARK: float = 0.22

## Tyle zestawów kolorów pamiętamy (sam materiał jest malutki, tekstury są wspólne), najstarsze wypadają.
const MATERIALS_MAX: int = 300

static var _materials: Dictionary = {}


## Kolory stref dla ziarna: 8 napisów jak w BASE ("" = bez zmian).
static func roll(variant: int, look: int) -> Array[String]:
	var out: Array[String] = ["", "", "", "", "", "", "", ""]
	var r := RandomNumberGenerator.new()
	r.seed = hash(look * 15731 + 789221)
	for group: Array in PALETTES[variant]:
		var sets: Array = group[1]
		var pick: Array = sets[r.randi_range(0, sets.size() - 1)]
		for i in pick.size():
			out[group[0][i]] = pick[i]
	return out


## Krótki opis wyglądu - ten sam dla ziaren, które dały te same kolory (klucz pamięci podręcznej).
static func key(variant: int, look: int) -> String:
	return "%d:%s" % [variant, ",".join(roll(variant, look))]


## Przebiera model (Pedestrian.make_visual) w kolory z ziarna.
static func apply(model: Node3D, variant: int, look: int) -> void:
	dress(model, variant, roll(variant, look))


## Przebiera model w podane kolory (8 napisów jak w BASE, "" = bez zmian).
static func dress(model: Node3D, variant: int, colors: Array[String]) -> void:
	if NAMES[variant] == "pimp":      # kapelusz do pary z koszulą, opaska z materiału garnituru
		PimpHat.wear(model, _color(variant, HAT, colors), _color(variant, BOTTOM, colors))
	elif NAMES[variant] == "gliniarz":
		CopCap.wear(model, _color(variant, TOP, colors))
		Aviators.wear(model)
	elif NAMES[variant] in HATS:
		Fedora.wear(model, _color(variant, HAT, colors), _color(variant, EXTRA1, colors))
	if NAMES[variant] in SPECS:
		Specs.wear(model)
		Dangle.sidelocks(model, _color(variant, HAIR, colors))
		Dangle.fringes(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.skin != null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			PedFace.fit(mi)
			var m: ShaderMaterial = _material(mi.mesh.surface_get_material(0) as BaseMaterial3D, mi.skin, variant, colors)
			if m != null:
				mi.set_surface_override_material(0, m)


static func _color(variant: int, zone: int, colors: Array[String]) -> Color:
	return Color(colors[zone] if colors[zone] != "" else String(BASE[variant][zone]))


## Materiał dla zestawu kolorów. Piesi w tych samych kolorach mają wspólny.
static func _material(painted: BaseMaterial3D, skin: Skin, variant: int, colors: Array[String]) -> ShaderMaterial:
	if painted == null:
		return null
	var id: String = "%d:%s" % [variant, ",".join(colors)]
	if _materials.has(id):
		return _materials[id]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("paint_tex", painted.albedo_texture)
	m.set_shader_parameter("surface_tex", painted.roughness_texture)
	m.set_shader_parameter("normal_tex", painted.normal_texture)
	if not (PALETTES[variant] as Array).is_empty():
		m.set_shader_parameter("zones_a", load(DIR + NAMES[variant] + "_a.png"))
		m.set_shader_parameter("zones_b", load(DIR + NAMES[variant] + "_b.png"))
	var delta := PackedVector3Array()
	var gain := PackedFloat32Array()
	var bias := PackedFloat32Array()
	for i in 8:
		var from: String = BASE[variant][i]
		if from == "" or colors[i] == "":
			delta.append(Vector3.ZERO)
			gain.append(0.0)
			bias.append(1.0)
			continue
		var a := Color(from)
		var b := Color(colors[i])
		delta.append(Vector3(b.r - a.r, b.g - a.g, b.b - a.b))
		var luma: float = Vector3(a.r, a.g, a.b).dot(LUMA)
		var g: float = 0.0 if FLAT.get(variant, []).has(i) else 1.0 / maxf(luma, DARK)
		gain.append(g)
		bias.append(1.0 - luma * g)
	m.set_shader_parameter("delta", delta)
	PedFace.paint(m, skin, NAMES[variant])
	m.set_shader_parameter("gain_a", Vector4(gain[0], gain[1], gain[2], gain[3]))
	m.set_shader_parameter("bias_a", Vector4(bias[0], bias[1], bias[2], bias[3]))
	m.set_shader_parameter("gain_b", Vector4(gain[4], gain[5], gain[6], gain[7]))
	m.set_shader_parameter("bias_b", Vector4(bias[4], bias[5], bias[6], bias[7]))
	if _materials.size() >= MATERIALS_MAX:
		_materials.erase(_materials.keys()[0])
	_materials[id] = m
	return m
