class_name Pedestrian
extends AnimatableBody3D
## Pieszy na chodniku (PedestrianManager): chodzi po sieci chodników (SidewalkGraph), czasem
## przystanie, przy pasach czeka, aż kierowcy go przepuszczą, i przechodzi przez jezdnię.
##
## HOST liczy ruch (host_tick) - bez fizyki, ciało kinematyczne przesuwane co klatkę. Gracze się
## o nie obijają (warstwa LAYER jest w ich masce), auta i van nie (przewracają pieszego same,
## jak gracza - TrafficCar._knock_pedestrians, Van._server_knock_players). Piesi nie zderzają
## się ze sobą: omijają się (rozsuwanie, kolejka za wolniejszym, prawa strona chodnika).
##
## PRZEWRÓCENIE: prawdziwy ragdoll (ten sam co u gracza, kosmetyczny u każdego), host wysyła
## pozycję miednicy i jest do niej przyciągany u klientów. Gdy ciało się uspokoi, host wybiera
## animację wstawania (z pleców albo z brzucha - z obrotu tułowia), ustawia postać tak, żeby
## pierwsza klatka animacji leżała tam, gdzie leży ragdoll (głowa w tę samą stronę, biodra
## w tym samym miejscu), i ragdoll płynnie oddaje kości animacji (Ragdoll.stop).
##
## KLIENT: pozycja i stan z migawek hosta (interpolacja z opóźnieniem, jak auta).

## Rodzaje pieszych (modele z animacjami mixamo, te same klipy wstawania):
##   scene - model; walk - klip chodu; walk_speed / run_speed - prędkość [m/s], przy której klip
##   w tempie 1 nie ślizga stopami (dla SCALE); arm_out / leg_out - odchylenie rąk / nóg [°]
##   przeciw przenikaniu; height - wzrost modelu [m]; mass - mnożnik masy ragdolla;
##   share - jaka część pieszych to ten rodzaj (razem 1).
## Ziomek: 1,70 m, czapka i fioletowa koszula. Kark: 1,80 m, łysy, w podkoszulku - wyższy
## i szerszy od reszty, cięższy. Babcia: 1,55 m, kok, okulary, bordowy sweter - przygarbiona
## (hunch [°]: plecy w przód, głowa z powrotem w górę), drobi powoli (pace - mnożnik tempa marszu),
## chodzi o lasce (cane). Grubas: 1,70 m, brzuch, podkoszulek w plamach - ręce i nogi mocniej
## odchylone, chodzi wolniej, cięższy; szerszy (body_r - mnożnik promienia kapsuły) i grubszy ragdoll
## (rag_girth - mnożniki promieni części, rag_belly - tułów w przód [m], rag_friction - tarcie, żeby
## jeden gracz jeszcze go ruszył, choć z trudem). Nerd: 1,64 m, chudy, okulary, sweter w romby -
## lżejszy, szczuplejszy ragdoll i kapsuła, chodzi żwawo (pace > 1). Tonya: 1,62 m, gruba, szeroka
## w biodrach, fioletowy dres - szeroki ragdoll (najszersza miednica), kobiecy chód (Walking_Woman).
## Boss: 1,78 m, wielki brzuch, kaszkiet, ciemne okulary, złoty łańcuch - najgrubszy ragdoll, kołysze się
## powoli (nigdzie się nie spieszy). Taryfiarz: 1,65 m, kowbojski kapelusz, wąs, koszula w kratę, krótkie
## nogi (lie_lift [m] - leżąc i siedząc biodra wyżej, inaczej zapadałby się w chodnik). Turysta: 1,62 m,
## kapelusik, okulary, kamizelka i aparat na brzuchu - drepcze żwawo. Ważniak: 1,72 m, łysina, wąs, garnitur
## z krawatem i złoty zegarek - kroczy, jakby otwierał autostradę. Janusz: ten sam
## model (prezes Januszexu), ale nosi teczkę (briefcase - klasa Briefcase).
## Influ: 1,71 m, różowe futerko, szpilki, kucyk i okulary na włosach, z telefonem w ręce (phone - klasa SelfiePhone).
## Mafiozo: 1,66 m, szelki, krawat, sygnet i fedora (klasa Fedora, zakłada ją PedLook) - spada, gdy ktoś go przewróci.
## Dziadek: 1,68 m, lekko przygarbiony, siwa broda i jarmułka, a do tego okulary na końcu nosa (Specs), pejsy i frędzle (Dangle).
## Diler: 1,69 m, granatowa bluza z kapturem na oczach, nerka przez pierś, złoty łańcuch - zgarbiony i w biegu, bo za nim ktoś idzie.
## Żul: 1,71 m, czapka z pomponem, płaszcz na sznurku, buty nie do pary - pijany (drunk - klasa PedDrunk) i z reklamówką puszek
## (bag - klasa CarrierBag). Bezdomny, więc klientem jest tylko tam, gdzie wpisał go dom (client_share 0), za to chętnie siada na ławkach (bench).
## Robotnik: 1,70 m, młody od brudnej roboty na drogach - kask, kamizelka z odblaskami, spodnie ochlapane betonem. Nie jest niczyim klientem;
## kręci się głównie po dzielnicy przemysłowej (PedestrianManager.DISTRICT_TASTE) i zawsze jest na przerwie, więc też lubi ławki.
## Brygadzista: 1,74 m, jego szef - wielki brzuch, wąs, granatowy kask, żółta kamizelka na rozpiętą koszulę. Też niczyj klient i też z przemysłowej.
## Kamerdyner: 1,71 m, pozszywany potwór w bordowym surducie. Nie chodzi po ulicach (share 0), jest tylko klientem nawiedzonego dworu;
## ma swoje numery (butler - klasa Butler, na hoście ButlerAct) i jest wczytywany dopiero, gdy jest potrzebny (rare).
## Pimp: 1,72 m (bez kapelusza), garnitur w panterkę, złoty łańcuch z medalionem, kapelusz z piórem (PimpHat) i laska ze złotą głową lamparta
## (cane "gold"). Kroczy dumnie; jest klientem klubu nocnego, a na ulicy trafia się rzadko i tylko w dzielnicy handlowej.
## Moherowa: 1,59 m, wielki beret, płaszcz z kożuszkiem i siatka z zakupami (bag "net" - klasa ShoppingNet). Wścibska sąsiadka: drobi szybko
## po przedmieściach, wszystko widzi i straszy policją. W zleceniach zamienia się z babcią (GRANNIES).
## Profesor: 1,70 m, siwe włosy wokół łysiny, okulary w brązowych oprawkach, sweter, krawat i zegarek. Emerytowany wykładowca: spaceruje
## bez pośpiechu po przedmieściach i śródmieściu, chętnie siada na ławkach i o wszystkim ma wykład.
## alt_walk: drugi styl chodu
## [klip, walk_speed], losowany per pieszy z szansą alt_share. client_share - jak często to klient
## zlecenia (ClientPersona). getup - własne klipy wstawania zamiast GETUP: {rodzaj: [jak w GETUP]}.
## Listonosz: 1,70 m, granatowy mundur, czapka z daszkiem i znaczkiem koperty, skórzana torba na lewym biodrze. W pracy, więc nigdy nie
## bywa klientem: chodzi po przedmieściach od skrzynki do skrzynki (PedMail), a przewrócony rozsypuje listy.
## Gliniarz: 1,79 m, granatowy mundur z gwiazdą, złoty zegarek, czapka (CopCap) i pilotki (Aviators), pałka za pasem (PedCop). Na służbie,
## więc nie bywa klientem: patroluje miasto, czepia się wszystkiego, bierze do łapy, a po obeldze od razu bije (PedSocial._arrest).
const VARIANTS: Array = [
	{"name": "ziomek", "scene": "res://assets/characters/ziomek/ziomek.glb", "walk": "walking_2_inplace",
		"walk_speed": 0.45, "run_speed": 1.5, "arm_out": 13.0, "leg_out": 9.0, "height": 1.7, "mass": 1.0,
		"share": 0.1, "client_share": 0.45},
	{"name": "kark", "scene": "res://assets/characters/kark/kark.glb", "walk": "Walking",
		"walk_speed": 0.77, "run_speed": 1.84, "arm_out": 0.0, "leg_out": 0.0, "height": 1.8, "mass": 1.15,
		"share": 0.06, "client_share": 0.3, "alt_walk": ["Proud_Strut", 0.47], "alt_share": 0.5},
	{"name": "babcia", "scene": "res://assets/characters/babcia/babcia.glb", "walk": "Walking",
		"walk_speed": 0.36, "run_speed": 1.1, "arm_out": 6.0, "leg_out": 7.0, "height": 1.55, "mass": 0.8,
		"share": 0.068, "client_share": 0.25, "pace": 0.55, "hunch": 22.0, "cane": "wood"},
	{"name": "grubas", "scene": "res://assets/characters/grubas/grubas.glb", "walk": "Walking",
		"walk_speed": 0.73, "run_speed": 1.72, "arm_out": 18.0, "leg_out": 5.0, "height": 1.7, "mass": 1.35,
		"share": 0.06, "client_share": 0.25, "pace": 0.8, "body_r": 1.15, "rag_friction": 0.21,
		"rag_belly": 0.05, "rag_girth": {"torso": 1.9, "pelvis": 1.7, "head": 1.6, "upper_arm": 1.5,
				"lower_arm": 1.35, "upper_leg": 1.7, "lower_leg": 1.5}},
	{"name": "nerd", "scene": "res://assets/characters/nerd/nerd.glb", "walk": "Walking",
		"walk_speed": 0.64, "run_speed": 1.5, "arm_out": 8.0, "leg_out": 4.0, "height": 1.64, "mass": 0.85,
		"share": 0.06, "client_share": 0.25, "pace": 1.1, "body_r": 0.9, "rag_girth": {"torso": 0.85,
				"pelvis": 0.9, "upper_arm": 0.85, "lower_arm": 0.85, "upper_leg": 0.85, "lower_leg": 0.85},
		"getup": {1: ["Stand_Up6", 1.1, 4.0, 1.3]}},
	{"name": "tonya", "scene": "res://assets/characters/czarnababa/czarnababa.glb", "walk": "Walking_Woman",
		"walk_speed": 0.62, "run_speed": 1.59, "arm_out": 16.0, "leg_out": 6.0, "height": 1.62, "mass": 1.3,
		"share": 0.06, "client_share": 0.25, "pace": 0.85, "body_r": 1.12, "rag_friction": 0.22,
		"alt_walk": ["Walking", 0.67], "alt_share": 0.3, "rag_belly": 0.03, "rag_girth": {"torso": 1.6,
				"pelvis": 1.85, "head": 1.3, "upper_arm": 1.4, "lower_arm": 1.25, "upper_leg": 1.65, "lower_leg": 1.35}},
	{"name": "boss", "scene": "res://assets/characters/czarnygruby/czarnygruby.glb", "walk": "walking_2_inplace",
		"walk_speed": 0.54, "run_speed": 1.83, "arm_out": 17.0, "leg_out": 5.0, "height": 1.78, "mass": 1.4, "lie_lift": 0.05,
		"share": 0.06, "client_share": 0.25, "pace": 0.75, "body_r": 1.2, "rag_friction": 0.2,
		"alt_walk": ["Walking", 0.75], "alt_share": 0.35, "rag_belly": 0.05, "rag_girth": {"torso": 2.1,
				"pelvis": 1.9, "head": 1.5, "upper_arm": 1.6, "lower_arm": 1.4, "upper_leg": 1.7, "lower_leg": 1.5}},
	{"name": "taryfiarz", "scene": "res://assets/characters/meksykanin/meksykanin.glb", "walk": "Walking",
		"walk_speed": 0.7, "run_speed": 1.75, "arm_out": 13.0, "leg_out": 3.0, "height": 1.65, "mass": 1.0, "lie_lift": 0.14,
		"share": 0.05, "client_share": 0.25, "rag_belly": 0.03, "rag_girth": {"torso": 1.3, "pelvis": 1.25,
				"head": 1.3}},
	{"name": "turysta", "scene": "res://assets/characters/chinczyk/chinczyk.glb", "walk": "Walking",
		"walk_speed": 0.76, "run_speed": 1.87, "arm_out": 11.0, "leg_out": 3.0, "height": 1.62, "mass": 0.9,
		"share": 0.05, "client_share": 0.25, "pace": 1.05, "rag_girth": {"torso": 1.15, "head": 1.15}},
	{"name": "wazniak", "scene": "res://assets/characters/wazniak/wazniak.glb", "walk": "Walking",
		"walk_speed": 0.65, "run_speed": 1.57, "arm_out": 8.0, "leg_out": 3.0, "height": 1.72, "mass": 1.2, "lie_lift": 0.03,
		"share": 0.05, "client_share": 0.25, "pace": 0.9, "body_r": 1.1, "rag_friction": 0.23,
		"rag_belly": 0.04, "rag_girth": {"torso": 1.55, "pelvis": 1.4, "head": 1.35, "upper_arm": 1.25,
				"lower_arm": 1.15, "upper_leg": 1.3, "lower_leg": 1.2}},
	{"name": "janusz", "scene": "res://assets/characters/wazniak/wazniak.glb", "walk": "Walking",
		"walk_speed": 0.64, "run_speed": 1.58, "arm_out": 14.0, "leg_out": 4.0, "height": 1.72, "mass": 1.2, "lie_lift": 0.08,
		"share": 0.05, "client_share": 0.25, "body_r": 1.12, "rag_friction": 0.23, "briefcase": true, "rag_belly": 0.03,
		"rag_girth": {"torso": 1.7, "pelvis": 1.6, "head": 1.35, "upper_arm": 1.35, "lower_arm": 1.25, "upper_leg": 1.4,
				"lower_leg": 1.3}},
	{"name": "influ", "scene": "res://assets/characters/influ/influ.glb", "walk": "Walking_Woman",
		"walk_speed": 0.71, "run_speed": 1.67, "arm_out": 8.0, "leg_out": 0.0, "height": 1.71, "mass": 0.9,
		"share": 0.05, "client_share": 0.25, "phone": true, "rag_girth": {"torso": 0.95, "head": 1.2}},
	{"name": "mafiozo", "scene": "res://assets/characters/mafiozo/mafiozo.glb", "walk": "Walking",
		"walk_speed": 0.66, "run_speed": 1.56, "arm_out": 8.0, "leg_out": 3.0, "height": 1.66, "mass": 1.15, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.25, "pace": 0.85, "body_r": 1.08, "rag_friction": 0.23, "rag_belly": 0.03,
		"rag_girth": {"torso": 1.55, "pelvis": 1.4, "head": 1.4, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.3,
				"lower_leg": 1.2}},
	{"name": "dziadek", "scene": "res://assets/characters/dziadek/dziadek.glb", "walk": "Walking",
		"walk_speed": 0.59, "run_speed": 1.4, "arm_out": 8.0, "leg_out": 3.0, "height": 1.68, "mass": 1.0, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.25, "pace": 0.7, "hunch": 9.0, "body_r": 1.05, "rag_girth": {"torso": 1.35, "pelvis": 1.3,
				"head": 1.45, "upper_arm": 1.25, "lower_arm": 1.2, "upper_leg": 1.2, "lower_leg": 1.15}},
	{"name": "diler", "scene": "res://assets/characters/diler/diler.glb", "walk": "Walking",
		"walk_speed": 0.67, "run_speed": 2.0, "arm_out": 6.0, "leg_out": 2.0, "height": 1.69, "mass": 1.0, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.25, "pace": 1.1, "hunch": 7.0, "rag_girth": {"torso": 1.35, "pelvis": 1.3,
				"head": 1.4, "upper_arm": 1.25, "lower_arm": 1.2, "upper_leg": 1.2, "lower_leg": 1.15}},
	{"name": "zul", "scene": "res://assets/characters/zul/zul.glb", "walk": "Walking",
		"walk_speed": 0.63, "run_speed": 2.1, "arm_out": 6.0, "leg_out": 2.0, "height": 1.71, "mass": 1.05, "lie_lift": 0.05,
		"share": 0.04, "client_share": 0.0, "pace": 0.72, "hunch": 6.0, "drunk": true, "bag": "plastic", "bench": 2.2,
		"rag_girth": {"torso": 1.4, "pelvis": 1.35, "head": 1.4, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.25, "lower_leg": 1.15}},
	{"name": "robotnik", "scene": "res://assets/characters/robotnik/robotnik.glb", "walk": "Walking",
		"walk_speed": 0.62, "run_speed": 2.1, "arm_out": 7.0, "leg_out": 2.0, "height": 1.7, "mass": 1.05, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.0, "pace": 0.85, "bench": 1.5,
		"rag_girth": {"torso": 1.4, "pelvis": 1.3, "head": 1.4, "upper_arm": 1.25, "lower_arm": 1.2, "upper_leg": 1.25, "lower_leg": 1.2}},
	{"name": "brygadzista", "scene": "res://assets/characters/brygadzista/brygadzista.glb", "walk": "Walking",
		"walk_speed": 0.58, "run_speed": 1.97, "arm_out": 14.0, "leg_out": 4.0, "height": 1.74, "mass": 1.35, "lie_lift": 0.06,
		"share": 0.05, "client_share": 0.0, "pace": 0.8, "body_r": 1.15, "rag_friction": 0.21, "rag_belly": 0.05,
		"rag_girth": {"torso": 1.95, "pelvis": 1.75, "head": 1.5, "upper_arm": 1.45, "lower_arm": 1.3, "upper_leg": 1.6, "lower_leg": 1.4}},
	{"name": "kamerdyner", "scene": "res://assets/characters/kamerdyner/kamerdyner.glb", "walk": "Monster_Walk",
		"walk_speed": 0.32, "run_speed": 2.1, "arm_out": 4.0, "leg_out": 2.0, "height": 1.71, "mass": 1.2, "lie_lift": 0.05,
		"share": 0.0, "client_share": 0.0, "pace": 0.62, "butler": true, "rare": true,
		"rag_girth": {"torso": 1.4, "pelvis": 1.35, "head": 1.45, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.25, "lower_leg": 1.2}},
	{"name": "pimp", "scene": "res://assets/characters/pimp/pimp.glb", "walk": "Proud_Strut",
		"walk_speed": 0.42, "run_speed": 1.76, "arm_out": 8.0, "leg_out": 2.0, "height": 1.72, "mass": 1.05, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.0, "pace": 0.62, "body_r": 1.05, "cane": "gold", "alt_walk": ["Walking", 0.72], "alt_share": 0.35,
		"rag_girth": {"torso": 1.45, "pelvis": 1.35, "head": 1.45, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.25, "lower_leg": 1.2}},
	{"name": "moherowa", "scene": "res://assets/characters/moherowa/moherowa.glb", "walk": "Walking",
		"walk_speed": 0.32, "run_speed": 1.26, "arm_out": 8.0, "leg_out": 2.0, "height": 1.59, "mass": 0.95, "lie_lift": 0.05,
		"share": 0.06, "client_share": 0.0, "pace": 0.6, "hunch": 5.0, "body_r": 1.05, "bag": "net", "bench": 1.5,
		"rag_girth": {"torso": 1.5, "pelvis": 1.5, "head": 1.45, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.3, "lower_leg": 1.2}},
	{"name": "profesor", "scene": "res://assets/characters/profesor/profesor.glb", "walk": "Walking",
		"walk_speed": 0.59, "run_speed": 2.05, "arm_out": 8.0, "leg_out": 2.0, "height": 1.7, "mass": 1.05, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.25, "pace": 0.75, "hunch": 4.0, "body_r": 1.05, "bench": 1.6,
		"rag_girth": {"torso": 1.5, "pelvis": 1.4, "head": 1.45, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.25, "lower_leg": 1.2}},
	{"name": "listonosz", "scene": "res://assets/characters/listonosz/listonosz.glb", "walk": "Walking",
		"walk_speed": 0.58, "run_speed": 1.98, "arm_out": 9.0, "leg_out": 2.0, "height": 1.7, "mass": 1.05, "lie_lift": 0.05,
		"share": 0.05, "client_share": 0.0, "pace": 1.25, "hunch": 3.0, "mail": true, "bench": 0.02,
		"rag_girth": {"torso": 1.45, "pelvis": 1.4, "head": 1.45, "upper_arm": 1.3, "lower_arm": 1.2, "upper_leg": 1.25, "lower_leg": 1.2}},
	{"name": "gliniarz", "scene": "res://assets/characters/gliniarz/gliniarz.glb", "walk": "Walking",
		"walk_speed": 0.66, "run_speed": 2.23, "arm_out": 11.0, "leg_out": 2.0, "height": 1.79, "mass": 1.25, "lie_lift": 0.04,
		"share": 0.045, "client_share": 0.0, "pace": 0.85, "hunch": 1.5, "body_r": 1.08, "cop": true, "bench": 0.3, "getup": {1: ["Stand_Up6", 1.1, 4.0, 1.3]},
		"rag_girth": {"torso": 1.55, "pelvis": 1.45, "head": 1.45, "upper_arm": 1.35, "lower_arm": 1.25, "upper_leg": 1.3, "lower_leg": 1.25}},
]
## Dwie babcie: ta z laską i moherowa sąsiadka z siatką. Na ulicy to osobne postacie (moherowa nie zabiera tamtej miejsca: stąd "share" 0.068),
## a gdzie zlecenie, dom albo telefon potrzebuje babci, losuje się jedna z nich (granny).
const GRANNIES: Array[int] = [2, 20]
## Skala modeli jak robotnik (CharacterModel.IMPORTED_SCALE): ziomek 1,70 m -> ok. 1,36 m,
## kark 1,80 m -> ok. 1,44 m (proporcje wzrostu zostają).
const SCALE: float = 0.8
## Każdy pieszy ma trochę inny wzrost: mnożnik SCALE z tego zakresu (stały dla id - taki sam u wszystkich graczy).
const SIZE_MIN: float = 0.9
const SIZE_MAX: float = 1.1
## Tempo marszu: mnożnik losowego tempa (0,8-1,2 m/s) - spokojny, osiedlowy krok.
const WALK_SPEED: float = 0.8
## O ile w lewo schodzi z toru, wyprzedzając wolniejszego [m].
const PASS_OFFSET: float = 0.75
## Przeszkody na chodniku (ławki, hydranty, zaparkowane auta, auto na pasach): co tyle sekund
## patrzymy PROBE_DIST metrów przed siebie i szukamy obejścia bokiem (DETOURS - przesunięcia
## w bok [m], od najmniejszego). Obejście po jezdni: najpierw stoimy ROAD_WAIT s, potem idziemy,
## gdy nic nie nadjeżdża (PedestrianManager.road_clear). Bez wyjścia - po BLOCK_GIVE_UP s zawracamy.
const PROBE_EVERY: float = 0.2
const PROBE_DIST: float = 1.7
const PROBE_FAR: float = 3.5  ## tak daleko wypatrujemy aut stojących na chodniku
const DETOUR_MAX: float = 3.8
const PROBE_MASK: int = 1 | (1 << 12)  ## świat (też auta i vany) + rzeczy w ogrodach (GardenProps.PROP_LAYER)
const DETOURS: Array[float] = [0.6, -0.6, 1.0, -1.0, 1.5, -1.5, 2.1, -2.1, 2.8, -2.8]
const ROAD_WAIT: Vector2 = Vector2(1.5, 3.0)
const BLOCK_GIVE_UP: float = 12.0
const REJOIN_WAIT: float = 3.0       ## wracając na trasę (po wstaniu) nie czeka przed murem tak długo [s]
const REJOIN: float = 12.0           ## z tak daleka [m] wraca na trasę, gdy utknął poza nią
## Gracz: tyle [m] (środek-środek) pieszy nigdy nie podchodzi - nie przepycha stojącego.
const PLAYER_KEEP: float = 0.85
## Warstwa fizyki 14: piesi (zderzają się z nimi tylko stojący gracze).
const LAYER: int = 1 << 13
## Warstwa 15: klient zlecenia - zatrzymuje przedmioty (meble odbijają się od niego, nie przenikają).
const CLIENT_LAYER: int = 1 << 14
## Lżejsze przedmioty klient odsuwa idąc, cięższe obchodzi [kg].
const CLIENT_PUSH_MASS: float = 25.0
const RADIUS: float = 0.27
const CAPSULE_H: float = 1.3  ## dla modelu 1,70 m (wyższe proporcjonalnie)
const CLIP_RUN: String = "Running"
const CLIP_IDLE: String = "Idle_3"
## Gesty klienta grane animacją (stoi): nazwa gestu -> klip z modelu (Meshy, kark i ziomek).
## Pozostałe gesty (cross / fist / point) to IK rąk na zwykłym staniu (_gesture_arms).
const GESTURE_CLIPS: Dictionary = {
	"chat": "Stand_and_Chat",
	"talk_open": "Talk_with_Hands_Open",
	"talk_right": "Talk_with_Right_Hand_Open",
	"talk_passion": "Talk_Passionately",
	"hip": "Talk_with_Left_Hand_on_Hip",
	"phone": "Phone_Conversation",
	"angry": "Stand_Talking_Angry",
	"stomp": "Angry_Stomp",
	"agree": "Agree_Gesture",
	"listen": "Listening_Gesture",
	"bow": "Formal_Bow",                # od "bow" w dół ma je tylko kamerdyner (Butler)
	"shock": "Electrocution_Reaction",
	"short": "Electrocuted_Fall",
	"headache": "Headache_Relief",
	"scream": "Zombie_Scream",
}
## Klipy grane raz: [od której sekundy, do której, tempo]. Potem zwykłe stanie, aż gest się zmieni.
const ONCE: Dictionary = {
	"Formal_Bow": [1.2, 5.6, 1.15], "Electrocution_Reaction": [0.0, 4.6, 1.3], "Electrocuted_Fall": [0.0, 3.6, 1.0],
	"Headache_Relief": [0.0, 4.7, 1.0], "Zombie_Scream": [0.0, 2.75, 1.0],
}
## Gesty, przy których ręce zwisają jak przy staniu.
const HANDS_DOWN: Array[String] = ["sleep"]
## Gesty-ciosy (PedSocial): szybkie, odgrywane od początku.
const STRIKES: Array[String] = ["shove", "swat", "ouch", "ouch_head"]
static var _gesture_clips: Dictionary = {}  ## klip -> true (wartości GESTURE_CLIPS)
const RUN_SPEED: float = 2.5
## Wstawanie: [klip, od której sekundy (jeszcze leży), do której (już stoi), tempo].
## 0 = z pleców, 1 = z brzucha.
const GETUP: Array = [["Stand_Up1", 1.2, 6.3, 1.35], ["Stand_Up8", 0.25, 1.9, 1.05]]


## Klip wstawania danego rodzaju postaci (VARIANTS[...]["getup"] albo wspólny GETUP).
static func getup_clip(kind: int, how: int) -> Array:
	how = clampi(how, 0, GETUP.size() - 1)
	return (VARIANTS[kind].get("getup", {}) as Dictionary).get(how, GETUP[how])
const GETUP_BLEND: float = 0.35
const ACCEL: float = 3.0
## Leży co najmniej tyle [s], potem wstaje, gdy ciało się uspokoi (najpóźniej po DOWN_MAX).
## Popychanie (gracz idzie na pieszego): największa prędkość odsunięcia i jak szybko gaśnie.
const PUSH_MAX: float = 1.3
const PUSH_DECEL: float = 9.0
## Ragdoll pieszego: cięższy niż gracza (nie fruwa po kopnięciu), z mniejszym tarciem, żeby
## dało się go ciągnąć w pojedynkę jak gracza (0,25 x 116 kg x g = 284 N, gracz: 0,32 x 92 kg x g = 288 N).
const RAG_MASS_SCALE: float = 1.25
const RAG_FRICTION: float = 0.25
const DOWN_MIN: float = 2.5
## Ciągnięty leży dalej (nie wstaje w rękach gracza), ale najwyżej tyle sekund.
const DOWN_DRAGGED_MAX: float = 45.0
const DOWN_MAX: float = 9.0

enum { WALK, IDLE, WAIT, CROSS, DOWN, UP, SIT, RISE }  ## SIT / RISE - na ławce (PedSit)

## Pozy odniesienia dla każdego rodzaju: refs[rodzaj][...] (liczone raz, PedestrianManager.prepare_refs): dla każdego klipu wstawania
## [biodra (układ postaci), kierunek biodra->głowa (XZ)], a dla stania [biodra, przód bioder].
static var refs: Dictionary = {}
## Model trzymany w pamięci przez całą grę. Samo load() przy każdym spawnie wczytywało go
## z dysku od nowa (nikt nie trzymał referencji do PackedScene) - skoki po kilkaset ms.
static var _scenes: Dictionary = {}  ## rodzaj -> PackedScene (ładowany raz)

var id: int = 0
var manager: PedestrianManager
var state: int = WALK
var speed_base: float = 1.0
var size: float = 1.0
var variant: int = 0  ## rodzaj (VARIANTS) - z id, u wszystkich taki sam
var _v: Dictionary = VARIANTS[0]
## Odsunięcie od osi chodnika w prawo (piesi z naprzeciwka mijają się bez zderzeń) [m].
var side: float = 0.3
var vel: Vector3 = Vector3.ZERO
var unseen: float = 0.0
var awaited: bool = false      ## idzie w konkretne miejsce (świadek włamania): nie znika po drodze, choć nikt go nie widzi

# Trasa (host): idziemy z node_a do node_b, potem do node_c (wybrany zawczasu - płynny skręt).
var node_a: int = -1
var node_b: int = -1
var node_c: int = -1
var zebra: Vector2i = Vector2i(-99999, -99999)  ## pasy, przy których czeka / po których idzie
var _state_t: float = 0.0
var _idle_for: float = 0.0
var _check_t: float = 0.0
var _hurry_t: float = 0.0
var _push: Vector3 = Vector3.ZERO
## Wyprzedzanie: chwilowe przesunięcie toru marszu w lewo [m] i jak długo jeszcze (odświeżane,
## dopóki wolniejszy jest przed nami albo obok).
var _pass: float = 0.0
var _pass_t: float = 0.0
## Obchodzenie przeszkody: przesunięcie toru [m] (+ w prawo), jak długo je trzymać, ile już stoimy
## przed przeszkodą, ile musimy postać przed wejściem na jezdnię, co blokuje (auto - do road_clear).
var _detour: float = 0.0
var _detour_hold: float = 0.0
var _probe_t: float = 0.0
var _gave_up_at := Vector3.INF        ## gdzie ostatnio zrezygnował przed przeszkodą
var _block_t: float = 0.0
var _road_wait: float = 0.0
var _on_road: bool = false
var _blocker: Object = null
var _cur_lat: float = 0.0  ## gdzie jesteśmy w poprzek toru [m] (+ w prawo od linii chodnika)
var _stuck_t: float = 0.0
var _ground_t: float = 0.0
var _ground_y: float = 0.0
var _down_still: float = 0.0
var _immune_t: float = 0.0
var _flee: bool = false
## Host: tyle sekund stoi w miejscu (sprzęt ekipy: banknoty, kaczka).
var pause_t: float = 0.0
## Złodziej (PedThief, tylko host): trasa po węzłach chodnika (pick_next bierze z niej po kolei),
## cel poza chodnikiem (idzie prosto do przedmiotu) i zajętość (bez przystawania).
var route: Array[int] = []
var goal: Vector3 = Vector3.ZERO
var has_goal: bool = false
## Wysokość stóp sprawdzana co klatkę (złodziej na rampie vana), zwykle co 0,4 s.
var ground_every: bool = false
var busy: bool = false
var speed_mult: float = 1.0
## Goni tego gracza (PedSocial) - nie schodzi mu z drogi.
var chasing: Player = null
## Ławki (u wszystkich poza, u hosta też szukanie miejsca i siadanie).
var sit: PedSit
## Cel bliżej niż tyle [m] = doszedł (stoi). Klient idący trasą po domu ustawia 0 - jego cel to
## punkt na trasie przed nim, który przy zakręcie (schody, drzwi) bywa tuż obok, a stać nie wolno.
var goal_slack: float = 0.55
## Nie znika, gdy nikt go nie widzi (klient zlecenia - JobClient pilnuje go sam).
var persistent: bool = false
## Śpi na tej rzeczy (HomeOwner): leży tam, gdzie ona, choćby ją właśnie nieśli.
var rest_on: Node3D = null
var rest_local := Transform3D.IDENTITY
## Ekipa konkurencji (RivalCrew, u wszystkich): może iść tyłem i nie schodzi z drogi swoim.
var crew: bool = false
## Razem niosą jeden mebel (RivalLoad) - nie odsuwa się od tej osoby.
var yoke: Pedestrian = null
## To niesie (nie zatrzyma się na własnym ładunku, a na innych ciężkich meblach tak).
var load_rids: Array[RID] = []
## Po tych autach może chodzić (podłoga paki busa konkurencji) - zwykle stopy szukają ziemi pod autem.
var boards: Array[RID] = []
## Kto go ostatnio przewrócił (id gracza, 0 = nikt z ekipy).
var hit_by: int = 0
var _tilt := Vector2.ZERO            ## przechył po oberwaniu (x: przód-tył, y: na bok) [rad]
var _sway_v := Vector2.ZERO
## Stojąc, obraca się przodem do tego punktu (face_on) - klient patrzy na graczy.
var face_target: Vector3 = Vector3.ZERO
var face_on: bool = false
## Gest (klient): "" / klip z GESTURE_CLIPS (chat, angry, phone, hip, listen...) albo IK rąk:
## fist (grozi pięścią) / point (wskazuje) / cross (ręce skrzyżowane). U każdego gracza.
var gesture: String = ""
var _gest_w: float = 0.0
var _gest_last: String = ""
var _gest_t: float = 0.0
var _hand_bone: int = -2
## Niesiony przedmiot (u wszystkich - Grabbable.set_carrier): wymiary i chwyt (jedna ręka / obie).
var carry_size: Vector3 = Vector3.ZERO
var carry_two: bool = false
var _carry_w: float = 0.0     ## 0..1 - ręce płynnie wchodzą w chwyt oburącz
var _arm_bones: Array = []    ## [[ramię, przedramię, dłoń, strona (+1 prawa)] x2]
## Gracze ciągnący leżącego: id gracza -> chwyt (jak Player._drags; u hosta i u ciągnącego).
var _drags: Dictionary = {}

# Wygląd
var model: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
var ragdoll: Ragdoll
var _shape: CollisionShape3D
var look: int = -1             ## ziarno kolorów skóry, włosów i ubrań (PedLook), zwykle = id
var _clip: String = ""
var _once: String = ""         ## klip grany raz (ONCE), który już zaczął
var _fix_w: float = 1.0
var _hunch_w: float = 1.0  ## przygarbienie (babcia) - też w gestach, bez niego tylko leżąc / wstając
var _walk_clip: String = ""
var _walk_speed: float = 1.0
## Laska (babcia): w prawej dłoni, przy chodzie i staniu pionowo w dół; po przewróceniu wypada
## (osobne ciało, kosmetyczne u każdego) i wraca do ręki po wstaniu.
var _cane: WalkingCane               ## laska babci
## Teczka (Janusz) - układa się sama, tu tylko dostaje znać, co się dzieje.
var _case: Briefcase
var drunk: PedDrunk
var mail: PedMail                    ## listonosz: obchód i listy
var cop: PedCop                      ## gliniarz: pałka i gliniarskie ruchy
var butler: Butler                   ## kamerdyner: iskry, drgawki, drzemka, odpadająca dłoń
var face: PedFace                    ## mruganie i mimika
## Telefon influ - też układa się sam.
var _phone: SelfiePhone
## Robotnik na robotach drogowych (RoadSite): nie znika sam, stoi na swojej budowie i ma narzędzia.
var works: bool = false
var fenced: bool = false             ## ... właśnie za swoimi pachołkami
var road_tool: RoadTool
var pit: float = 0.0                 ## host: tyle pod ziemią ma stopy (stoi w studzience) [m]
## Co ma na głowie (jest na modelu od PedLook.apply): fedora mafioza, okulary dziadka, czapka i pilotki gliniarza.
var _hats: Array[HeadWear] = []
var _hat: HeadWear                   ## pierwsza z tych rzeczy
var _getup_left: float = 0.0
var _up_host_t: float = -INF   ## (klient) czas hosta, od którego wstaje - starsze migawki "leży" się nie liczą

# Klient
var _buf: Array = []           ## [czas hosta, pozycja, obrót, prędkość, stan]
var net_state: int = WALK
var _down_local_t: float = 0.0


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	sync_to_physics = false
	size = size_for(id)
	variant = variant_for(id)
	_v = VARIANTS[variant]
	_walk_clip = _v["walk"]
	_walk_speed = float(_v["walk_speed"])
	if _v.has("alt_walk") and _hash01(id, 4441) < float(_v.get("alt_share", 0.5)):
		_walk_clip = _v["alt_walk"][0]
		_walk_speed = float(_v["alt_walk"][1])
	var tall: float = size * float(_v["height"]) / 1.7
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS * tall * float(_v.get("body_r", 1.0))
	cap.height = CAPSULE_H * tall
	_shape = CollisionShape3D.new()
	_shape.shape = cap
	_shape.position.y = CAPSULE_H * tall * 0.5
	add_child(_shape)
	model = make_visual(variant)
	model.scale *= size
	add_child(model)
	look = id
	PedLook.apply(model, variant, look)
	_hats = HeadWear.all(model)
	_hat = _hats[0] if not _hats.is_empty() else null
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	anim.mixer_applied.connect(func() -> void:
		fix_pose(skeleton, _fix_w, variant, _hunch_w)
		if cop != null:
			cop.bend(_anim_dt())
		if drunk != null:
			drunk.pose()
		sit.pose(_anim_dt())
		_carry_arms()
		_gesture_arms()
		_tool_arms()
		if _cane != null:
			_cane.pose(_anim_dt())
		if _case != null:
			_case.pose(_anim_dt())
		if _phone == null and _clip == SelfiePhone.CALL:
			_phone = SelfiePhone.attach(self)      # dzwoni, więc ma z czego
			face.pace.props = true
		if _phone != null:
			_phone.pose(_anim_dt())
		if mail != null:
			mail.pose()
		if cop != null:
			cop.pose(_anim_dt())
		if butler != null:
			butler.pose()
		if road_tool != null:
			road_tool.pose(_anim_dt()))
	sit = PedSit.new(self)
	if _v.has("cane"):
		_cane = WalkingCane.attach(self, _v["cane"])
	if _v.get("briefcase", false):
		_case = Briefcase.attach(self)
	if _v.has("bag"):
		_case = ShoppingNet.attach(self) if _v["bag"] == "net" else CarrierBag.attach(self)
	if _v.get("drunk", false):
		drunk = PedDrunk.new(self)
	if _v.get("mail", false):
		mail = PedMail.attach(self)
	if _v.get("cop", false):
		cop = PedCop.attach(self)
	if _v.get("phone", false):
		_phone = SelfiePhone.attach(self)
	if _v.get("butler", false):
		butler = Butler.attach(self)
	face = PedFace.attach(self)
	face.uneven = butler != null
	face.pace.props = _cane != null or _case != null or _phone != null
	LampGate.mark(self)
	ragdoll = Ragdoll.new()
	ragdoll.name = "Ragdoll"
	ragdoll.character = self
	ragdoll.mass_scale = RAG_MASS_SCALE * float(_v["mass"])
	ragdoll.friction = float(_v.get("rag_friction", RAG_FRICTION))
	ragdoll.girth = _v.get("rag_girth", {})
	ragdoll.belly = float(_v.get("rag_belly", 0.0)) * size
	ragdoll.bone_map = func(n: String) -> String: return CharacterModel.MIXAMO_BONES.get(n, n)
	skeleton.add_child(ragdoll)
	_ground_y = global_position.y
	_play(CLIP_IDLE, 0.0)
	anim.seek(randf() * 9.0, true)  # nie wszyscy w tej samej fazie


## Ile czasu nadrabia właśnie liczona animacja: daleko od gracza to kilka klatek naraz (AnimPace).
func _anim_dt() -> float:
	return face.pace.dt if face != null else 0.0


## Rodzaj dla kogoś, kto ma dach nad głową (gość klubu, pracownik, lokator): bez tych, którzy nigdy nie są klientami.
static func housed(n: int) -> int:
	var kinds: Array = range(VARIANTS.size()).filter(func(i: int) -> bool: return float(VARIANTS[i]["client_share"]) > 0.0)
	var kind: int = kinds[n % kinds.size()]
	return granny(n) if kind in GRANNIES else kind


## Która z dwóch babć - z ziarna, więc u wszystkich ta sama.
static func granny(roll: int) -> int:
	return GRANNIES[posmod(hash([roll, "babcia"]), GRANNIES.size())]


## Wzrost pieszego (mnożnik) z jego id - bez przesyłania, każdy liczy to samo.
static func size_for(ped_id: int) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash(ped_id * 7919 + 104729)
	return r.randf_range(SIZE_MIN, SIZE_MAX)


## Kolory z innego ziarna niż id (klient zlecenia wygląda tak, jak na swoim zdjęciu).
func set_look(value: int) -> void:
	if look != value:
		look = value
		PedLook.apply(model, variant, look)


## Liczba 0..1 z id (stała u wszystkich graczy) - do losowania cech pieszego.
static func _hash01(ped_id: int, salt: int) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash(ped_id * 9973 + salt)
	return r.randf()


## Mnożnik tempa marszu tego rodzaju (babcia drobi powoli) - PedestrianManager / JobClient.
func pace() -> float:
	return float(_v.get("pace", 1.0))


## Bieg (ucieczka przed autem): wolniejsi biegną też wolniej, ale nie aż tak.
func _run_speed() -> float:
	return RUN_SPEED * (1.0 + pace()) * 0.5


## Kto nie chodzi po ulicach (share 0), nie wyjdzie z losowania numeru - ma swój: CAST_BASE + rodzaj (w zakresie klientów zleceń).
const CAST_BASE: int = 1_900_000

static var _share_sum: float = 0.0


## Rodzaj pieszego z jego id (jak wzrost - bez przesyłania).
static func variant_for(ped_id: int) -> int:
	if ped_id >= CAST_BASE and ped_id < CAST_BASE + VARIANTS.size():
		return ped_id - CAST_BASE
	var r := RandomNumberGenerator.new()
	r.seed = hash(ped_id * 6151 + 3571)
	if _share_sum <= 0.0:
		for v: Dictionary in VARIANTS:
			_share_sum += float(v["share"])
	var x: float = r.randf() * _share_sum       # udziały nie muszą dawać w sumie 1
	for i in VARIANTS.size():
		x -= float(VARIANTS[i]["share"])
		if x < 0.0:
			return i
	return 0


## Model z animacjami: obrócony przodem do -Z (Meshy patrzy w +Z) i przeskalowany.
static func make_visual(kind: int = 0, with_fix: bool = false) -> Node3D:
	if not _scenes.has(kind):
		_scenes[kind] = load(VARIANTS[kind]["scene"]) as PackedScene
	var m := (_scenes[kind] as PackedScene).instantiate() as Node3D
	m.name = "Model"
	m.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * SCALE), Vector3.ZERO)
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var loops: Array = [VARIANTS[kind]["walk"], CLIP_RUN, CLIP_IDLE] + GESTURE_CLIPS.values()
	if VARIANTS[kind].has("alt_walk"):
		loops.append(VARIANTS[kind]["alt_walk"][0])
	for clip: String in loops:
		if ap.has_animation(clip) and not ONCE.has(clip):
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0  # ragdoll odsuwa kości od pozy spoczynkowej
		mi.visibility_range_end = 150.0  # dalej i tak go nie widać (oszczędność na rysowaniu)
	if with_fix:
		var sk := m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		ap.mixer_applied.connect(func() -> void: fix_pose(sk, 1.0, kind, 1.0))
	return m


## Poprawka póz po animacji: ramiona i nogi odchylone na zewnątrz (stopy zostają płasko),
## a babcia przygarbiona (hw - waga garbu, osobno: zostaje też w gestach).
## W układzie szkieletu przód postaci to +Z, lewa strona +X.
static func fix_pose(sk: Skeleton3D, w: float, kind: int = 0, hw: float = 1.0) -> void:
	var lift: float = float(VARIANTS[kind].get("lie_lift", 0.0))
	if lift > 0.0:
		_lift_hips(sk, lift)
	var hunch: float = float(VARIANTS[kind].get("hunch", 0.0)) * hw
	if hunch > 0.01:
		# Plecy w przód (górny odcinek kręgosłupa), szyja i głowa z powrotem - patrzy przed siebie.
		var fwd := Vector3(1, 0, 0)
		for bend: Array in [["mixamorig_Spine1", 0.45], ["mixamorig_Spine2", 0.55], ["mixamorig_Neck", -0.55], ["mixamorig_Head", -0.35]]:
			var b: int = sk.find_bone(bend[0])
			if b >= 0:
				_rotate_global(sk, b, Basis(fwd, deg_to_rad(hunch * float(bend[1]))))
	var arm: float = float(VARIANTS[kind]["arm_out"]) * w
	var leg: float = float(VARIANTS[kind]["leg_out"]) * w
	if arm > 0.01:
		_rotate_out(sk, "mixamorig_LeftArm", arm, "")
		_rotate_out(sk, "mixamorig_RightArm", -arm, "")
	if leg > 0.01:
		_rotate_out(sk, "mixamorig_LeftUpLeg", leg, "mixamorig_LeftFoot")
		_rotate_out(sk, "mixamorig_RightUpLeg", -leg, "mixamorig_RightFoot")


## Leżąc i siedząc (wstawanie) biodra wyżej o tyle [m], stojąc - bez zmian: animacja opuszcza biodra
## o tyle samo u każdego, więc krótkonogi albo gruby zapadałby się w chodnik.
static func _lift_hips(sk: Skeleton3D, lift: float) -> void:
	var b: int = sk.find_bone("mixamorig_Hips")
	if b < 0:
		return
	var g: Transform3D = sk.get_bone_global_pose(b)
	var k: float = clampf(1.0 - g.origin.y / sk.get_bone_global_rest(b).origin.y, 0.0, 1.0)
	if k > 0.05:
		g.origin.y += lift * (k - 0.05) / 0.95
		sk.set_bone_global_pose(b, g)


static func _rotate_out(sk: Skeleton3D, bone: String, deg: float, keep_flat: String) -> void:
	var b: int = sk.find_bone(bone)
	if b < 0:
		return
	var r := Basis(Vector3(0, 0, 1), deg_to_rad(deg))
	_rotate_global(sk, b, r)
	if keep_flat != "":
		var f: int = sk.find_bone(keep_flat)
		if f >= 0:
			_rotate_global(sk, f, r.inverse())


static func _rotate_global(sk: Skeleton3D, b: int, r: Basis) -> void:
	var parent: int = sk.get_bone_parent(b)
	var pg: Basis = sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var g: Basis = sk.get_bone_global_pose(b).basis
	sk.set_bone_pose_rotation(b, (pg.inverse() * (r * g)).get_rotation_quaternion())


func is_standing() -> bool:
	return state != DOWN and state != UP


## Na ławce (także gdy właśnie siada albo wstaje).
func is_seated() -> bool:
	return state == SIT or state == RISE


## Ziemia pod postacią - siedząca ma stopy modelu niżej (PedSit.sink).
func floor_y() -> float:
	return global_position.y + (sit.sink() * sit.w if sit != null and sit.w > 0.0 else 0.0)


## Klient zlecenia - także u gościa (`persistent` zna tylko host).
func is_client() -> bool:
	return id >= JobClient.ID_BASE and id < RivalCrew.ID_BASE


## Ma czym przyłożyć (laska, teczka) - bije "swat" zamiast popychać.
func is_armed() -> bool:
	return _cane != null or _case != null or cop != null


func is_down() -> bool:
	return state == DOWN


## Kierunek patrzenia (poziomy).
func facing() -> Vector3:
	var f: Vector3 = -global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func _play(clip: String, blend: float = 0.25) -> void:
	if _clip == clip or not anim.has_animation(clip):
		return
	_clip = clip
	anim.play(clip, blend)


## Numer do odegrania raz, od początku do końca cięcia (ONCE); potem stoi, dopóki gest się nie zmieni.
func _play_once(clip: String) -> void:
	var cut: Array = ONCE[clip]
	if _once != clip:
		_once = clip
		_play(clip, 0.25)
		anim.seek(float(cut[0]))
	if _clip == clip and anim.current_animation == clip and anim.current_animation_position < float(cut[1]):
		anim.speed_scale = float(cut[2])
	else:
		_play(CLIP_IDLE, 0.45)
		anim.speed_scale = 1.0


## Dostał czymś (u wszystkich): całe ciało odchyla się od uderzenia i chwilę się buja.
func flinch(dir: Vector3, power: float) -> void:
	var local: Vector3 = global_basis.orthonormalized().inverse() * dir
	_sway_v += Vector2(local.z, -local.x) * lerpf(2.6, 5.2, power)


func _sway(st: int, delta: float) -> void:
	var lean := Vector2.ZERO
	if drunk != null:
		drunk.advance(st, delta)
		lean = drunk.lean()
	elif _tilt == Vector2.ZERO and _sway_v == Vector2.ZERO:
		return
	var dt: float = minf(delta, 0.05)
	_sway_v += (_tilt * -95.0 - _sway_v * 6.5) * dt
	_tilt = (_tilt + _sway_v * dt).limit_length(0.5)
	if st == DOWN or st == UP or (_tilt.length() < 0.003 and _sway_v.length() < 0.03):
		_tilt = Vector2.ZERO
		_sway_v = Vector2.ZERO
	model.rotation = Vector3(_tilt.x + lean.x, model.rotation.y, _tilt.y + lean.y)


## Animacja chodu / biegu / stania z prędkości.
## Klient zlecenia zatrzymuje przedmioty tylko wtedy, gdy stoi (stoi na drodze) - idąc, nie
## zderza się z nimi (inaczej kopałby kartony po pokojach i je obijał). Nie twardnieje, stojąc
## w środku przedmiotu (wypchnąłby go z rozpędem).
func _update_client_solid() -> void:
	var solid: bool = vel.length() < 0.35 and is_standing()
	if solid and collision_layer & CLIENT_LAYER == 0:
		solid = clear_of_items(global_position)
	var layer: int = LAYER | (CLIENT_LAYER if solid else 0)
	if collision_layer != layer:      # samo ustawienie (nawet na to samo) budzi wszystkie rzeczy w pobliżu
		collision_layer = layer


## Czy stojąc w tym punkcie, nie wchodziłby w żaden przedmiot.
func clear_of_items(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape.shape
	q.transform = _shape.global_transform.translated(at - global_position)
	q.collision_mask = 4
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _update_anim(speed: float, st: int, delta: float) -> void:
	_sway(st, delta)
	# Odchylanie rąk na zewnątrz (fix_pose) jest pod chód - gesty z animacji mają ręce
	# już ułożone pod tę sylwetkę (telefon przy uchu, ręka na biodrze).
	if _gesture_clips.is_empty():
		for c: String in GESTURE_CLIPS.values():
			_gesture_clips[c] = true
	var gest_clip: bool = _gesture_clips.has(_clip)
	_fix_w = move_toward(_fix_w, 1.0 if st != DOWN and st != UP and not gest_clip else 0.0, delta * 3.0)
	_hunch_w = move_toward(_hunch_w, 1.0 if st != DOWN and st != UP else 0.0, delta * 2.0)
	sit.advance(st, delta)
	if st == DOWN or st == UP:
		return
	if speed > _run_speed() * 0.75:
		_play(CLIP_RUN, 0.2)
		anim.speed_scale = clampf(speed / (float(_v["run_speed"]) * size), 0.8, 1.7)
	elif speed > 0.2 and st != IDLE and st != WAIT and st != SIT and st != RISE:
		_play(_walk_clip)
		anim.speed_scale = clampf(speed / (_walk_speed * size), 0.7, 2.4)  # wyższy = dłuższy krok
		if crew and vel.dot(facing()) < -0.25 * speed:
			anim.speed_scale *= -1.0  # niesie mebel tyłem
	else:
		var gc: String = GESTURE_CLIPS.get(gesture, "")
		if gc == "" or is_carrying() or not anim.has_animation(gc):
			_play(CLIP_IDLE, 0.35)
			_once = ""
			anim.speed_scale = 1.0
		elif ONCE.has(gc):
			_play_once(gc)
		else:
			_play(gc, 0.45)  # klient gada / słucha / dzwoni
			anim.speed_scale = 1.0


# --- Host: chodzenie ----------------------------------------------------------------------------

## Kładzie na rzeczy (układ rzeczy, początek = stopy, -Z = twarz) albo z niej podnosi (null).
func rest(on: Node3D, local := Transform3D.IDENTITY) -> void:
	if on == null and rest_on != null:
		rotation = Vector3(0, rotation.y, 0)
	rest_on = on
	rest_local = local
	face.asleep = on != null
	_shape.disabled = on != null


func _lie(dt: float) -> bool:
	if rest_on == null or not is_instance_valid(rest_on) or state == DOWN or state == UP:
		return false
	global_transform = rest_on.global_transform.orthonormalized() * rest_local
	vel = Vector3.ZERO
	_update_anim(0.0, IDLE, dt)
	anim.speed_scale = 0.35
	return true


const UNSEEN_STEPS: int = 3
var _owed: float = 0.0   ## czas, którego jeszcze nie przeszedł [s]


## Kto spokojnie idzie tam, gdzie nie patrzy żaden z graczy, liczy się co trzeci krok fizyki, za to dłuższym krokiem. Gdy gracz jest
## w budynku, dotyczy to prawie wszystkich. Przejście przez jezdnię, ucieczka, dojście do celu i niesienie rzeczy zawsze co krok.
func paced_tick(dt: float) -> void:
	_owed += dt
	if unseen > 0.0 and (state == WALK or state == IDLE) and not (persistent or has_goal or _flee or _hurry_t > 0.0 or is_carrying() or rest_on != null) \
			and (Engine.get_physics_frames() + id) % UNSEEN_STEPS != 0:
		return
	var all: float = _owed
	_owed = 0.0
	host_tick(all)


func host_tick(dt: float) -> void:
	if _lie(dt):
		return
	_state_t += dt
	_immune_t = maxf(0.0, _immune_t - dt)
	match state:
		DOWN:
			_tick_down(dt)
			return
		UP:
			_tick_up(dt)
			return
		SIT, RISE:
			sit.tick(dt)
			return
		WALK:
			sit.walk(dt)
			if state == SIT:
				return
			if mail != null:
				mail.walk(dt)
	var g: SidewalkGraph = manager.graph
	var speed: float = speed_base * speed_mult
	if drunk != null and state == WALK and not has_goal:
		drunk.tick(dt)
		if state == DOWN:
			return
		speed *= drunk.tempo()
	if _hurry_t > 0.0:
		_hurry_t -= dt
		speed = _run_speed() if _flee else maxf(speed, speed_base * 1.35)
	var desired := Vector3.ZERO
	match state:
		IDLE:
			if _state_t > _idle_for:
				_set_state(WALK)
		WAIT:
			_check_t -= dt
			if _check_t <= 0.0:
				_check_t = 0.25
				if manager.crossing_clear(zebra, self):
					_start_cross()
				elif _state_t > 30.0:
					_set_state(WALK)  # nikt nie przepuszcza - rezygnujemy
					manager.zebra_leave(self)
					_turn_back()
		CROSS:
			speed = maxf(speed, speed_base * 1.15)
			_check_t -= dt
			if _check_t <= 0.0:
				_check_t = 0.25
				if manager.crossing_danger(zebra, self):
					_hurry_t = 1.0  # coś jedzie i nie zwalnia - biegiem!
					_flee = true
			if _hurry_t > 0.0:
				speed = _run_speed()
			desired = _follow_path(g, speed)
		WALK:
			desired = _steer_to_goal(speed) if has_goal else _follow_path(g, speed)
	if (state == WALK or state == CROSS) and desired.length() > 0.05 and not has_goal:
		desired = _obstacles(desired, speed, dt)
	if state == WALK or state == CROSS:
		desired = _avoid(desired, speed)
	if pause_t > 0.0:  # zbiera banknoty, gapi się na kaczkę
		pause_t -= dt
		if state != CROSS:
			desired = Vector3.ZERO
		if pause_t <= 0.0 and not persistent:
			face_on = false
	_pass_t -= dt
	_pass = move_toward(_pass, -PASS_OFFSET if _pass_t > 0.0 else 0.0, 0.9 * dt)
	vel = vel.move_toward(desired, (ACCEL if _hurry_t <= 0.0 else ACCEL * 2.5) * dt)
	var step: Vector3 = (vel + _push) * dt
	# Najpierw odsunięcie od gracza, potem ściany: odwrotnie gracz stojący skosem wpychał go w mur.
	step = _slide_on_obstacles(_keep_off_players(step))  # nie wchodzi w ściany, płoty ani auta (także popychany)
	if not _keep_off_players(step).is_equal_approx(step):
		step = Vector3(0, step.y, 0)  # między graczem a murem nie ma przejścia
	# Zatrzymany (mur, gracz) naprawdę staje: z niezmienioną prędkością maszerował w miejscu twarzą do ściany i nigdy nie zawracał.
	if not persistent and Vector2(step.x, step.z).length() < Vector2(vel.x, vel.z).length() * dt * 0.25:
		vel = Vector3(step.x, 0, step.z) / maxf(dt, 0.001)
	var p: Vector3 = global_position + step
	_push = _push.move_toward(Vector3.ZERO, PUSH_DECEL * dt)
	p.y = _ground(p, dt)
	# Utknął (gracz stoi na drodze, tłok) - po chwili zawraca.
	if state == WALK and desired.length() > 0.3 and vel.length() < 0.15 and not has_goal:
		_stuck_t += dt
		if _stuck_t > 5.0:
			_stuck_t = 0.0
			_turn_back()
	else:
		_stuck_t = 0.0
	global_position = p
	if persistent:
		_update_client_solid()
	var look: Vector3 = vel
	if state == WAIT and node_c >= 0:
		look = g.pos[node_c] - g.pos[node_b]  # patrzy na drugą stronę ulicy
	look.y = 0.0
	if face_on and (persistent or works or look.length() <= 0.15):
		look = face_target - global_position
		look.y = 0.0
		if look.length() > 0.05:
			look = look.normalized()  # stoi - odwraca się do celu (spokojnie, jak przy marszu)
	if look.length() > (0.15 if state != WAIT else 0.01):
		var yaw: float = atan2(-look.x, -look.z)
		rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, dt * 6.0))
	_update_anim(Vector2(vel.x, vel.z).length(), state, dt)


## Chwyt: małe albo cienkie i lekkie rzeczy (lampka, laptop, radio, blender) w jednej ręce,
## reszta (karton, szafka, mikrofalówka, telewizor) oburącz przed sobą.
static func two_handed(item_size: Vector3, item_mass: float) -> bool:
	var thin: float = minf(item_size.x, item_size.z)
	var big: float = maxf(item_size.x, maxf(item_size.y, item_size.z))
	return not (item_mass <= 4.5 and (thin <= 0.25 or big <= 0.35))


func begin_carry(item_size: Vector3, item_mass: float) -> void:
	carry_two = two_handed(item_size, item_mass)
	# Szerszy bok w poprzek tułowia byłby za szeroki dla rąk - wtedy obrócony o 90°.
	carry_size = item_size
	if carry_two and item_size.x > 0.55 and item_size.z < item_size.x:
		carry_size = Vector3(item_size.z, item_size.y, item_size.x)


func end_carry() -> void:
	carry_size = Vector3.ZERO
	carry_two = false


func is_carrying() -> bool:
	return carry_size != Vector3.ZERO


## Gdzie trzyma niesiony przedmiot (złodziej). Jedną ręką: zwisa z prawej dłoni; oburącz: przed
## sobą na wysokości pasa (ręce dociąga do boków _carry_arms). Liczone u każdego gracza z jego
## własnej kopii pieszego - przedmiot nie rozjeżdża się z ręką.
func carry_transform(item_size: Vector3) -> Transform3D:
	var yaw := Basis(Vector3.UP, rotation.y)
	var right: Vector3 = yaw.x
	if carry_two:
		var h: float = float(_v["height"]) * SCALE * size
		var sz: Vector3 = carry_size
		var b: Basis = yaw if sz == item_size else yaw * Basis(Vector3.UP, PI * 0.5)
		var mid: Vector3 = global_position + facing() * (0.13 * h + sz.z * 0.5) + Vector3.UP * 0.44 * h
		mid.y = maxf(mid.y, global_position.y + sz.y * 0.5 + 0.04)
		return Transform3D(b, mid)
	var hand: Vector3 = global_position + Vector3.UP * 0.62 * size + right * 0.22 * size
	if _hand_bone == -2:
		_hand_bone = skeleton.find_bone("mixamorig_RightHand")
	if _hand_bone >= 0 and state != DOWN:
		hand = skeleton.global_transform * skeleton.get_bone_global_pose(_hand_bone).origin
	var c: Vector3 = hand + right * (item_size.x * 0.5 - 0.04) - Vector3.UP * (item_size.y * 0.5 - 0.06)
	c.y = maxf(c.y, global_position.y + item_size.y * 0.5 + 0.03)
	return Transform3D(yaw, c)


## Chwyt oburącz: dłonie na bokach przedmiotu (prosta IK dwóch kości: ramię + przedramię), łokcie
## w dół i lekko na zewnątrz. Po animacji, płynnie (_carry_w).
func _carry_arms() -> void:
	var want: float = 1.0 if carry_two and state != DOWN and state != UP else 0.0
	_carry_w = move_toward(_carry_w, want, get_physics_process_delta_time() * 3.0)
	if _carry_w <= 0.001:
		return
	if _arm_bones.is_empty():
		for arm_side: Array in [["Right", 1.0], ["Left", -1.0]]:
			var ids: Array = []
			for part: String in ["Arm", "ForeArm", "Hand"]:
				ids.append(skeleton.find_bone("mixamorig_%s%s" % [arm_side[0], part]))
			ids.append(arm_side[1])
			_arm_bones.append(ids)
	var item_t: Transform3D = carry_transform(carry_size)
	var to_sk: Transform3D = skeleton.global_transform.affine_inverse()
	var yaw := Basis(Vector3.UP, rotation.y)
	for arm: Array in _arm_bones:
		if int(arm[0]) < 0 or int(arm[1]) < 0 or int(arm[2]) < 0:
			continue
		var sgn: float = arm[3]
		var hand_w: Vector3 = item_t.origin + yaw.x * sgn * (carry_size.x * 0.5 + 0.02) \
				- facing() * carry_size.z * 0.1
		var pole_w: Vector3 = Vector3.DOWN + yaw.x * sgn * 0.7 - facing() * 0.3
		_two_bone(arm[0], arm[1], arm[2], to_sk * hand_w, (to_sk.basis * pole_w).normalized(), _carry_w)


## Co trzyma w rękach (HomeOwner: latarka, kapeć): [prawa, lewa] - punkt dłoni w układzie postaci (przód -Z) w ułamkach wzrostu albo null.
var hold_at: Array = [null, null]
## Pochylenie dłoni z rzeczą [rad]: 0 = palce w dół, uchwyt poziomo do przodu (jak przy opuszczonej ręce), PI/2 = palce przed siebie, uchwyt w górę.
var hold_pitch: Array[float] = [0.0, 0.0]
var _hold_w: Array[float] = [0.0, 0.0]


func _tool_arms() -> void:
	if hold_at[0] == null and hold_at[1] == null and _hold_w[0] + _hold_w[1] <= 0.0:
		return
	var h: float = float(_v["height"]) * SCALE * size
	var yaw := Basis(Vector3.UP, rotation.y)
	var to_sk: Transform3D = skeleton.global_transform.affine_inverse()
	for i in 2:
		var want: float = 1.0 if hold_at[i] != null and state != DOWN and state != UP and rest_on == null else 0.0
		_hold_w[i] = move_toward(_hold_w[i], want, _anim_dt() * 5.0)
		if _hold_w[i] <= 0.0 or hold_at[i] == null:
			continue
		var side: String = ["Right", "Left"][i]
		var at: Vector3 = global_position + yaw * ((hold_at[i] as Vector3) * h)
		var pole: Vector3 = Vector3.DOWN + yaw.x * (0.8 if i == 0 else -0.8)
		_two_bone(skeleton.find_bone("mixamorig_%sArm" % side), skeleton.find_bone("mixamorig_%sForeArm" % side), skeleton.find_bone("mixamorig_%sHand" % side),
				to_sk * at, (to_sk.basis * pole).normalized(), _hold_w[i])
		var hand: int = skeleton.find_bone("mixamorig_%sHand" % side)
		var now: Basis = skeleton.get_bone_global_pose(hand).basis.orthonormalized()
		var want_b: Basis = to_sk.basis.orthonormalized() * yaw * Basis(Vector3.RIGHT, hold_pitch[i]) * Basis(Vector3.UP, PI) \
				* skeleton.get_bone_global_rest(hand).basis.orthonormalized()
		var turn := Quaternion.IDENTITY.slerp((want_b * now.inverse()).get_rotation_quaternion(), _hold_w[i])
		_rotate_global(skeleton, hand, Basis(turn))


## Środek zamkniętej pięści względem nadgarstka, w osiach uchwytu (prawa; lewa ma odbite X).
const GRIP_AT := Vector3(-0.012, -0.105, -0.015)


## Obraca samą dłoń tak, żeby osie jej uchwytu (grip) były `axes` w świecie, z wagą `w`.
func turn_hand(i: int, axes: Basis, w: float) -> void:
	hand_turn(skeleton, i, axes, w)


static func hand_turn(sk: Skeleton3D, i: int, axes: Basis, w: float) -> void:
	var hand: int = sk.find_bone("mixamorig_%sHand" % ["Right", "Left"][i])
	var now: Basis = sk.get_bone_global_pose(hand).basis.orthonormalized()
	var want: Basis = sk.global_transform.basis.orthonormalized().inverse() * axes * Basis(Vector3.UP, PI) \
			* sk.get_bone_global_rest(hand).basis.orthonormalized()
	_rotate_global(sk, hand, Basis(Quaternion.IDENTITY.slerp((want * now.inverse()).get_rotation_quaternion(), w)))


## Osie uchwytu dłoni `i`, której wnętrze patrzy w `palm`, a palce w `fingers`.
static func palm_axes(i: int, palm: Vector3, fingers: Vector3) -> Basis:
	var y: Vector3 = -fingers.normalized()
	var x: Vector3 = -palm if i == 0 else palm
	x = (x - y * x.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Kość głowy w świecie, osie: przód -Z, góra Y (bez pochylenia, jakie kość ma w spoczynku).
func head_axes() -> Transform3D:
	return head_of(skeleton)


static func head_of(sk: Skeleton3D) -> Transform3D:
	var b: int = sk.find_bone("mixamorig_Head")
	var t: Transform3D = sk.global_transform * sk.get_bone_global_pose(b)
	return Transform3D((t.basis.orthonormalized() * sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * Basis(Vector3.UP, PI)).orthonormalized(), t.origin)


## Uchwyt w dłoni (0 prawa, 1 lewa) w świecie: środek zamkniętej pięści; osie: -Z wzdłuż uchwytu (od strony kciuka), -Y w stronę palców.
func grip(i: int) -> Transform3D:
	return grip_of(skeleton, i, size)


static func grip_of(sk: Skeleton3D, i: int, size: float) -> Transform3D:
	var hand: int = sk.find_bone("mixamorig_%sHand" % ["Right", "Left"][i])
	var t: Transform3D = sk.global_transform * sk.get_bone_global_pose(hand)
	var axes: Basis = (t.basis.orthonormalized() * sk.get_bone_global_rest(hand).basis.orthonormalized().inverse() * Basis(Vector3.UP, PI)).orthonormalized()
	return Transform3D(axes, t.origin + axes * (GRIP_AT * Vector3(-1.0 if i == 1 else 1.0, 1.0, 1.0) * size))


func _two_bone(ia: int, ib: int, ic: int, target: Vector3, pole: Vector3, w: float) -> void:
	two_bone(skeleton, ia, ib, ic, target, pole, w)


## Ręka albo noga (kości ia-ib-ic) tak, żeby koniec trafił w target; zgięcie idzie w stronę pole. Układ szkieletu.
static func two_bone(sk: Skeleton3D, ia: int, ib: int, ic: int, target: Vector3, pole: Vector3, w: float) -> void:
	var a: Vector3 = sk.get_bone_global_pose(ia).origin
	var b: Vector3 = sk.get_bone_global_pose(ib).origin
	var c: Vector3 = sk.get_bone_global_pose(ic).origin
	var la: float = a.distance_to(b)
	var lb: float = b.distance_to(c)
	var to: Vector3 = target - a
	var d: float = clampf(to.length(), absf(la - lb) + 0.01, (la + lb) * 0.999)
	var dir: Vector3 = to.normalized()
	var cos_a: float = clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var perp: Vector3 = pole - dir * pole.dot(dir)
	if perp.length_squared() < 0.0001:
		return
	perp = perp.normalized()
	var elbow: Vector3 = a + dir * cos_a * la + perp * sqrt(1.0 - cos_a * cos_a) * la
	var q1 := Quaternion((b - a).normalized(), (elbow - a).normalized())
	_rotate_global(sk, ia, Basis(Quaternion.IDENTITY.slerp(q1, w)))
	b = sk.get_bone_global_pose(ib).origin
	c = sk.get_bone_global_pose(ic).origin
	var q2 := Quaternion((c - b).normalized(), (a + dir * d - b).normalized())
	_rotate_global(sk, ib, Basis(Quaternion.IDENTITY.slerp(q2, w)))


## Sylwetka przy size = 1 [m], wg rodzaju: brzuch przed osią ciała, ucho w bok od kości głowy, czubek nad kością głowy.
const FIGURE: Array = [[0.135, 0.205, 0.41], [0.21, 0.175, 0.34], [0.21, 0.181, 0.41], [0.20, 0.205, 0.40], [0.13, 0.19, 0.43], [0.255, 0.167, 0.48],
		[0.25, 0.189, 0.345], [0.16, 0.182, 0.485], [0.205, 0.172, 0.40], [0.225, 0.218, 0.445], [0.225, 0.222, 0.44], [0.21, 0.185, 0.45], [0.19, 0.205, 0.44],
		[0.16, 0.25, 0.488], [0.165, 0.225, 0.41], [0.193, 0.203, 0.54], [0.145, 0.2, 0.485], [0.24, 0.205, 0.5], [0.16, 0.211, 0.411],
		[0.175, 0.205, 0.47], [0.215, 0.19, 0.48], [0.227, 0.197, 0.462], [0.208, 0.191, 0.478], [0.242, 0.206, 0.47]]


## Czubek głowy nad stopami [m] (dymek klienta).
func head_height() -> float:
	return float(_v["height"]) * SCALE * size


## Gest rąk (klient zlecenia) - IK jak przy noszeniu, płynnie (_gest_w), po animacji.
func _gesture_arms() -> void:
	var dt: float = _anim_dt()
	var now: String = "film" if gesture == "" and _phone != null and _phone.wants_to_film() else gesture
	if now == "" and cop != null:
		now = cop.habit()
	var want: bool = now != "" and not GESTURE_CLIPS.has(now) and not HANDS_DOWN.has(now) and state != DOWN and state != UP \
			and not is_carrying()
	if want and now != _gest_last:
		if _gest_w > 0.05:
			want = false  # najpierw opuszcza ręce ze starego gestu
		else:
			_gest_last = now
			_gest_t = 0.0
	elif want and _gest_w <= 0.001:
		_gest_t = 0.0      # ten sam gest jeszcze raz, od początku
	_gest_w = move_toward(_gest_w, 1.0 if want else 0.0, dt * (9.0 if _gest_last in STRIKES or gesture in STRIKES else 3.5))
	if _gest_w <= 0.001 or _gest_last == "":
		return
	_gest_t += dt
	if _arm_bones.is_empty():
		for arm_side: Array in [["Right", 1.0], ["Left", -1.0]]:
			var ids: Array = []
			for part: String in ["Arm", "ForeArm", "Hand"]:
				ids.append(skeleton.find_bone("mixamorig_%s%s" % [arm_side[0], part]))
			ids.append(arm_side[1])
			_arm_bones.append(ids)
	var h: float = head_height()
	var to_sk: Transform3D = skeleton.global_transform.affine_inverse()
	var yaw := Basis(Vector3.UP, rotation.y)
	var fwd: Vector3 = -yaw.z
	var base: Vector3 = global_position
	var t: float = _gest_t
	for arm: Array in _arm_bones:
		if int(arm[0]) < 0 or int(arm[1]) < 0 or int(arm[2]) < 0:
			continue
		var sgn: float = arm[3]  # +1 prawa
		var side: Vector3 = yaw.x * sgn
		var shoulder: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(arm[0]).origin
		var hand := Vector3.INF
		var lay := Basis()          # osie uchwytu dłoni, gdy dłoń ma na czymś leżeć
		var pole: Vector3 = Vector3.DOWN + side * 0.6 - fwd * 0.4
		match _gest_last:
			"cross":
				hand = base + Vector3.UP * 0.68 * h - side * 0.06 * h + fwd * 0.13 * h \
						+ Vector3.UP * 0.02 * h * sgn
				pole = Vector3.DOWN * 0.6 + side * 0.4 + fwd * 0.3
			"fist":
				if sgn > 0.0:
					hand = shoulder + Vector3.UP * (0.3 + 0.04 * sin(t * 16.0)) * h + fwd * 0.12 * h + side * 0.05 * h
					pole = side * 1.0 + Vector3.DOWN * 0.3
				else:
					hand = base + Vector3.UP * 0.55 * h + side * 0.17 * h
					pole = side * 1.0 - fwd * 0.6
			"shove":  # obie dłonie od piersi do przodu
				var k: float = smoothstep(0.12, 0.3, t)
				hand = base + Vector3.UP * (0.72 + 0.03 * k) * h + fwd * lerpf(0.14, 0.42, k) * h + side * 0.09 * h
				pole = Vector3.DOWN + side * 0.7
			"swat":  # zamach zza głowy w dół przed siebie
				if sgn > 0.0:
					var k: float = smoothstep(0.16, 0.34, t)
					hand = shoulder + Vector3.UP * lerpf(0.3, 0.02, k) * h + fwd * lerpf(-0.04, 0.38, k) * h + side * 0.05 * h
					pole = side * 1.0 + Vector3.DOWN * 0.3
			"ouch_head":  # prawa dłoń na głowie
				if sgn > 0.0:
					var f: Array = FIGURE[variant]
					var hd: Transform3D = head_axes()
					var at: Vector3 = hd * (Vector3(float(f[1]) * 0.5, float(f[2]) - 0.045 + 0.006 * sin(t * 11.0), -0.01) * size)
					lay = palm_axes(0, hd.basis * Vector3(-0.6, -0.8, 0.0), hd.basis * Vector3(-0.8, 0.6, -0.15))
					hand = at - lay * GRIP_AT * size
					pole = side * 1.0 + Vector3.DOWN * 0.2
			"ouch":  # obie dłonie na brzuchu
				lay = palm_axes(0 if sgn > 0.0 else 1, -fwd, -side + Vector3.DOWN * 0.25)
				hand = base + fwd * (float(FIGURE[variant][0]) + 0.01) * size + side * 0.055 * h \
						+ Vector3.UP * (0.43 + 0.015 * sgn + 0.008 * sin(t * 9.0)) * h - lay * (GRIP_AT * Vector3(sgn, 1.0, 1.0)) * size
				pole = side * 1.0 + Vector3.DOWN * 0.4 - fwd * 0.5
			"point":
				if sgn > 0.0:
					hand = shoulder + fwd * 0.42 * h + Vector3.UP * (0.03 + 0.015 * sin(t * 9.0)) * h + side * 0.04 * h
					pole = Vector3.DOWN + side * 0.5
			"mail":  # lewą ręką, bo torba wisi po lewej: po list do torby i do skrzynki (PedMail)
				if sgn < 0.0 and mail != null:
					hand = mail.wrist(t, h, fwd, side)
					pole = Vector3.DOWN + side * 0.9 - fwd * 0.5
			"film":  # telefon w wyciągniętej ręce, lekko się buja, druga ręka zostaje na dole
				if sgn > 0.0:
					hand = shoulder + fwd * 0.31 * h + Vector3.UP * (0.13 + 0.008 * sin(t * 1.7)) * h - side * (0.05 + 0.03 * sin(t * 0.8)) * h
					pole = Vector3.DOWN + side * 0.8
		if cop != null and _gest_last in PedCop.GESTURES:
			var r: Array = cop.reach(_gest_last, sgn, t, yaw, shoulder)
			if not r.is_empty():
				hand = r[0]
				lay = r[1]
				pole = r[2]
		if hand == Vector3.INF:
			continue
		_two_bone(arm[0], arm[1], arm[2], to_sk * hand, (to_sk.basis * pole).normalized(), _gest_w)
		if lay != Basis():
			turn_hand(0 if sgn > 0.0 else 1, lay, _gest_w)


## Prosto do punktu `goal` (poza siecią chodników - po przedmiot w ogrodzie), zwalnia na końcu.
func _steer_to_goal(speed: float) -> Vector3:
	var to: Vector3 = goal - global_position
	to.y = 0.0
	var d: float = to.length()
	if d < maxf(goal_slack, 0.03):
		return Vector3.ZERO
	if goal_slack <= 0.0:
		return to / d * speed
	return to / d * speed * clampf(d / 1.2, 0.35, 1.0)


func _set_state(s: int) -> void:
	state = s
	_state_t = 0.0
	_check_t = 0.0


## Kierunek marszu: punkt 0,9 m przed nami na trasie (płynnie za zakręt), przesunięty w prawo. Wszystko w rzucie z góry (y = 0): z wysokością
## terenu pieszy na górce nigdy nie "dochodził" do punktu (stał po wstaniu, złodziej z łupem), a na pochyłości mijał zakręty.
func _follow_path(g: SidewalkGraph, speed: float) -> Vector3:
	var p := Vector3(global_position.x, 0.0, global_position.z)
	if node_b < 0:
		return Vector3.ZERO
	var b: Vector3 = g.pos[node_b] * Vector3(1, 0, 1)
	var carrot: Vector3
	var cdir: Vector3
	if node_a < 0:
		# Dojście do sieci chodników (po wstaniu albo z dala od chodnika).
		cdir = (b - p).normalized() if p.distance_to(b) > 0.01 else Vector3.FORWARD
		if p.distance_to(b) < 0.45:
			_advance()
			return vel
		carrot = b
	else:
		var a: Vector3 = g.pos[node_a] * Vector3(1, 0, 1)
		var ab: Vector3 = b - a
		var length: float = maxf(ab.length(), 0.01)
		var dir: Vector3 = ab / length
		var s: float = clampf((p - a).dot(dir), 0.0, length)
		var remain: float = length - s
		if remain < 0.4:
			return _reached(g)
		var look: float = 0.9
		if absf(_detour) > 0.01 and absf(_cur_lat - side - _pass - _detour) > 0.35:
			look = 0.4  # schodzimy w bok przed przeszkodą - ostrzej, żeby nie ściąć jej rogu
		cdir = dir
		if remain >= look or node_c < 0:
			carrot = a + dir * minf(s + look, length)
		else:
			var c: Vector3 = g.pos[node_c] * Vector3(1, 0, 1)
			cdir = (c - b).normalized() if c.distance_to(b) > 0.01 else dir
			carrot = b + cdir * (look - remain)
	if node_a >= 0:
		var la: Vector3 = g.pos[node_a]
		var ld: Vector3 = (g.pos[node_b] - la)
		ld.y = 0.0
		_cur_lat = (p - Vector3(la.x, 0.0, la.z)).dot(ld.normalized().cross(Vector3.UP)) if ld.length() > 0.01 else 0.0
	var lat: float = (side + _pass if state == WALK else 0.15) + _detour
	if drunk != null and state == WALK and absf(_detour) < 0.01:
		lat += drunk.weave()
	carrot += cdir.cross(Vector3.UP) * lat
	var to: Vector3 = carrot - p
	to.y = 0.0
	if to.length() > 0.05:
		return to.normalized() * speed
	# Ciasny róg: stoi dokładnie w punkcie, do którego idzie, więc bez tego nie ruszyłby się już nigdy.
	return _reached(g) if node_a >= 0 and node_c >= 0 else Vector3.ZERO


## Doszedł do node_b: czeka przy pasach albo bierze następny odcinek.
func _reached(g: SidewalkGraph) -> Vector3:
	if state == WALK and g.curb.has(node_b) and node_c >= 0 and g.is_crossing(node_b, node_c):
		_wait_at_zebra(g)
		return Vector3.ZERO
	if state == CROSS and g.curb.has(node_b):
		manager.zebra_leave(self)
		_set_state(WALK)
	_advance()
	return vel


func _advance() -> void:
	var g: SidewalkGraph = manager.graph
	var prev: int = node_b
	node_a = node_b
	node_b = node_c if node_c >= 0 else pick_next(-1, prev)
	node_c = pick_next(node_a, node_b)
	# Obejście przeszkody dotyczyło poprzedniego odcinka - za rogiem wprowadziłoby nas w budynek.
	_detour = 0.0
	_detour_hold = 0.0
	_on_road = false
	# Czasem przystanie na chwilę (rozgląda się, sprawdza telefon...).
	if state == WALK and not busy and not g.curb.has(node_a) and randf() < 0.035:
		_set_state(IDLE)
		_idle_for = randf_range(2.0, 6.0)


func _turn_back() -> void:
	if node_a < 0:
		# Wraca na trasę, a do najbliższego punktu nie da się dojść (ściana, płot): próbuje do któregoś z sąsiednich.
		var other: int = pick_next(-1, node_b)
		if other >= 0:
			node_b = other
			node_c = pick_next(-1, other)
		return
	var t: int = node_a
	node_a = node_b
	node_b = t
	node_c = pick_next(node_a, node_b)


## Następny węzeł z `at` (bez zawracania do `prev`, chyba że to ślepy koniec). Na wprost
## chętniej niż w bok; na pasy skręca co któryś. Z dzielnicy, w której go widać, nie wchodzi do takiej, do której
## nie pasuje (PedestrianManager.DISTRICT_TASTE) - zawraca na granicy.
func pick_next(prev: int, at: int) -> int:
	var g: SidewalkGraph = manager.graph
	if at < 0:
		return -1
	if not route.is_empty():
		return route.pop_front()
	var nbs: Array = g.adj[at]
	var home: bool = manager.fits(self, at)
	if mail != null and randf() < 0.9:
		var on: int = manager.mail_way(self, prev, at)
		if on >= 0:
			return on  # najkrótszą drogą tam, gdzie skrzynki czekają na listy
	if g.curb.has(at) and prev >= 0 and g.is_crossing(prev, at):
		pass  # po przejściu: dalej na chodnik
	elif g.curb.has(at):
		var other: int = g.curb[at][1]
		if nbs.has(other) and prev != other and (not home or manager.fits(self, other)):
			return other  # przy krawężniku - przez pasy
	var opts: Array[int] = []
	var weights: Array[float] = []
	var din := Vector3.ZERO
	if prev >= 0:
		din = (g.pos[at] - g.pos[prev]).normalized()
	for n: int in nbs:
		if n == prev or g.is_crossing(at, n) or (home and not manager.fits(self, n)):
			continue
		var w: float = 1.0
		if g.curb.has(n):
			w = 1.5  # w stronę pasów (przejdzie przez ulicę)
		elif din != Vector3.ZERO:
			w += 2.0 * maxf(0.0, din.dot((g.pos[n] - g.pos[at]).normalized()))
		opts.append(n)
		weights.append(w)
	if opts.is_empty():
		return prev  # ślepy koniec - zawraca
	var total: float = 0.0
	for w: float in weights:
		total += w
	var r: float = randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			return opts[i]
	return opts[-1]


func _wait_at_zebra(g: SidewalkGraph) -> void:
	zebra = g.curb[node_b][0]
	_set_state(WAIT)
	manager.zebra_join(self)


func _start_cross() -> void:
	_set_state(CROSS)
	node_a = node_b
	node_b = node_c
	node_c = pick_next(node_a, node_b)


## Omijanie: rozsuwanie od innych pieszych i graczy, kolejka za wolniejszym, krok w bok przed
## stojącym. Piesi nigdy się nie popychają (tylko gracze popychają pieszych).
func _avoid(desired: Vector3, speed: float) -> Vector3:
	var p: Vector3 = global_position
	var fwd: Vector3 = desired / speed if desired.length() > 0.05 else facing()
	var right: Vector3 = fwd.cross(Vector3.UP)
	var out: Vector3 = desired
	var limit: float = INF
	for o: Pedestrian in manager.peds_near(p):
		if o == self or o == yoke or o.is_seated():     # ławkę i tak się obchodzi
			continue
		var d: Vector3 = p - o.global_position
		d.y = 0.0
		var dist: float = d.length()
		if dist > 1.6:
			continue
		if crew and o.crew:
			if absf(p.y - o.global_position.y) > 1.2:
				continue
			if dist > 0.001 and dist < 0.65:
				out += d / dist * (0.65 - dist) * 3.0
			# Swój stoi na drodze (podnosi coś, przepuszcza) - krok w bok; mijanie w ruchu pilnuje RivalCrew.
			if o.vel.length() < 0.3 and desired.length() > 0.2 and dist < 1.1 and -d.dot(fwd) > 0.1 and absf(d.dot(right)) < 0.55:
				out += (right if d.dot(right) > 0.0 else -right) * (1.1 - dist) * 1.6
			continue
		if dist < 0.001:
			d = right
			dist = 0.001
		if dist < 0.7:
			out += d / dist * (0.7 - dist) * 3.0  # za blisko - rozsuwamy się
		var ahead: float = -d.dot(fwd)
		var lateral: float = absf(d.dot(right))
		var ov: float = o.vel.dot(fwd)
		var faster: bool = ov > 0.3 and speed > ov + 0.12 and state == WALK
		if faster and ahead > -0.6 and ahead < 1.6 and lateral < 1.2:
			_pass_t = 0.8  # wolniejszy przed nami albo obok - zostajemy na lewym torze
		if ahead > 0.15 and ahead < 1.5 and lateral < 0.65:
			# W bok od niego: lewą stroną, jak się wyprzedza (z prawej tylko, gdy już tam jesteśmy).
			var away: Vector3 = right if d.dot(right) > 0.3 else -right
			if faster:
				# Idzie w tę samą stronę, ale wolniej - wyprzedzamy (tuż za nim nie wchodzimy
				# mu na pięty, póki się nie odsuniemy).
				out += away * (1.5 - ahead) * 1.0
				if ahead < 0.6 and lateral < 0.45:
					limit = minf(limit, ov + 0.15)
			elif ov > 0.3:
				if lateral < 0.5:
					limit = minf(limit, ov + (ahead - 0.7))  # tak samo szybko - idziemy za nim
			elif o.vel.length() < 0.3 and desired.length() > 0.05:
				# Stoi - obchodzimy. Kto sam stoi, nie ma czego obchodzić: dwóch rozmówców schodziło sobie z drogi i wracało,
				# aż telepało nimi na boki (drogowcy na przerwie).
				out += away * 0.9 * (1.5 - ahead)
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl == null or not is_instance_valid(pl) or pl.collision.disabled or pl.is_down() or pl == chasing or pl.minigame is ParkBench:
			continue
		var d: Vector3 = p - pl.global_position
		if absf(d.y) > 1.5:
			continue
		d.y = 0.0
		var dist: float = d.length()
		if dist > 3.2 or dist < 0.001:
			continue
		if persistent or works:
			# Klient sam wybiera, gdzie stanąć przy graczu (JobClient) - tylko lekko się odsuwa,
			# bez schodzenia z drogi (gracz jest przed nim cały czas, gdy za nim idzie: strona
			# uniku przeskakiwała co klatkę i klient trząsł się lewo-prawo).
			if dist < 0.8:
				out += d / dist * (0.8 - dist) * 1.5
			continue
		if dist < 1.3:
			out += d / dist * (1.3 - dist) * 2.5
		# Gracz przed nami - schodzimy mu z drogi szerokim łukiem (w stronę, po której już
		# jesteśmy względem niego) i zwalniamy, gdy jest blisko.
		var ahead: float = -d.dot(fwd)
		var lateral: float = d.dot(right)
		if ahead > -0.3 and ahead < 3.2 and absf(lateral) < 1.3:
			var away: Vector3 = right if lateral > 0.0 else -right
			out += away * (3.2 - maxf(ahead, 0.0)) * 0.45 * (1.3 - absf(lateral) + 0.3)
			if ahead < 1.5:
				limit = minf(limit, speed * 0.5)
	# Auto jedzie prosto na nas (wycofuje po stłuczce, zjechało z jezdni) - uskakujemy w bok.
	var dodge: bool = false
	for car: TrafficCar in manager.traffic.cars.values():
		var rel: Vector3 = p - car.global_position
		rel.y = 0.0
		if car.parked or rel.length_squared() > 49.0:
			continue
		var cv: Vector3 = car.linear_velocity
		cv.y = 0.0
		var cs: float = cv.length()
		if cs < (3.0 if crew else 0.5) or rel.dot(cv) <= 0.0:
			continue  # (tragarze pracują na jezdni - przed hamującym autem nie uciekają)
		var cdir: Vector3 = cv / cs
		var off: Vector3 = rel - cdir * rel.dot(cdir)  # odsunięcie od toru auta
		# Drogowiec pracuje tuż przy wolnym pasie: auta mijające go o pół metra to dla niego codzienność.
		if off.length() < car.half_w + (0.3 if works else 0.9) and (rel.dot(cdir) - car.half_l) / cs < 1.2:
			var away: Vector3 = off.normalized() if off.length() > 0.05 else cdir.cross(Vector3.UP)
			out += away * RUN_SPEED
			limit = INF
			dodge = true
			_hurry_t = maxf(_hurry_t, 0.3)  # szybka reakcja
	var along: float = out.dot(fwd)
	if along > limit:
		out -= fwd * (along - maxf(limit, 0.0))
	return out.limit_length(RUN_SPEED if dodge else maxf(speed, 1.0) * 1.3)


## Wysokość ziemi pod pieszym (promień co 0,4 s, wygładzona).
func _ground(p: Vector3, dt: float) -> float:
	if pit > 0.0:
		_ground_t = 0.6      # wychodząc, najpierw wynurza się na starą wysokość: promień spod jezdni niczego by nie znalazł
		return move_toward(p.y, _ground_y - pit, 2.4 * dt)
	# W domu (klient, ekipa) w ruchu co klatkę - na schodach stopy zapadały się w stopnie albo wisiały nad nimi.
	_ground_t = 0.0 if ground_every or (persistent and vel.length() > 0.1) else _ground_t - dt
	if _ground_t <= 0.0:
		_ground_t = 0.4
		var y: float = ground_at(p)
		if y > -INF:
			_ground_y = y
	return move_toward(p.y, _ground_y, (3.0 if persistent else 2.0) * dt)


func ground_at(p: Vector3) -> float:
	var y: float = _floor_under(p)
	# Szpara w kolizji (próg między podłogą a klatką): klient wpadał w nią po szyję. Gdy podłoga nagle znika, liczy się ta tuż obok.
	if persistent and y < p.y - SLIT_DEEP:
		for off: Vector3 in [Vector3(SLIT, 0, 0), Vector3(-SLIT, 0, 0), Vector3(0, 0, SLIT), Vector3(0, 0, -SLIT)]:
			var near: float = _floor_under(p + off)
			if near < p.y + SLIT_DEEP:
				y = maxf(y, near)
	return y


const SLIT: float = 0.12        ## [m]
const SLIT_DEEP: float = 0.3    ## stopień schodów jest niższy [m]


func _floor_under(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 0.9, p.z), Vector3(p.x, p.y - 2.0, p.z), 1)
	q.exclude = manager.traffic._ray_exclude
	if not boards.is_empty():
		q.exclude = q.exclude.filter(func(r: RID) -> bool: return not r in boards)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## Przeszkoda przed nami: obchodzimy bokiem (tor przesunięty o _detour), a gdy obejście
## prowadzi po jezdni - najpierw chwilę stoimy i idziemy dopiero, gdy nic nie nadjeżdża.
## Zwraca kierunek marszu (zero = stoimy i czekamy).
func _obstacles(desired: Vector3, speed: float, dt: float) -> Vector3:
	var fwd := Vector3(desired.x, 0.0, desired.z).normalized()
	var right: Vector3 = fwd.cross(Vector3.UP)
	_detour_hold -= dt
	_probe_t -= dt
	if _probe_t <= 0.0:
		_probe_t = PROBE_EVERY + randf() * 0.05
		# Daleko sięgamy wzrokiem tylko po auta - schodzimy im z drogi zawczasu, zanim przy nich
		# utkniemy (między autem a ścianą nie ma już jak wyminąć).
		var ahead: float = _clear_dist(global_position, fwd, PROBE_FAR)
		if ahead < minf(PROBE_DIST, _straight_left()) or (ahead < PROBE_FAR and _is_vehicle(_last_hit)):
			var hit: Object = _last_hit
			if not _keep_line(fwd):
				_find_detour(fwd, right, hit)
		elif _blocker != null:
			_blocker = null  # przeszkoda odjechała (auto z pasów) - idziemy dalej
			_block_t = 0.0
			_road_wait = 0.0
		elif absf(_detour) > 0.01:
			# Obeszliśmy? Wracamy na swój tor, dopiero gdy droga w bok i przed nami jest wolna.
			var back: float = -signf(_detour)
			var back_to: Vector3 = global_position + right * back * absf(_detour)
			if _clear_dist(global_position, right * back, absf(_detour)) < absf(_detour) \
					or _clear_dist(back_to, fwd, PROBE_DIST) < PROBE_DIST:
				_detour_hold = 0.6  # przeszkoda jeszcze obok
		if _blocker == null and _detour_hold <= 0.0:
			_detour = 0.0
			_block_t = 0.0
			_on_road = false
	if _blocker != null:
		# Stoimy przed przeszkodą (bez obejścia albo czekamy na wolną jezdnię).
		_block_t += dt
		if _block_t > (BLOCK_GIVE_UP if node_a >= 0 else REJOIN_WAIT):
			_blocker = null
			_block_t = 0.0
			_detour = 0.0
			# Drugi raz w tym samym miejscu (odepchnięty za róg, wstał przy murze): samo zawracanie nic nie da.
			var again: bool = global_position.distance_to(_gave_up_at) < 2.5
			_gave_up_at = global_position
			if not (again or node_a < 0) or not _rejoin():
				_turn_back()
		return Vector3.ZERO
	if _on_road and absf(_detour) > 0.01:
		return desired.normalized() * maxf(speed, speed_base * 1.3)  # po jezdni żwawiej
	return desired


## Schodzi skosem w bok i ma przed sobą ścianę, ale wzdłuż trasy jest już wolno: idzie dalej tym torem, na którym jest.
## Szukanie obejścia od nowa odsuwało go coraz dalej w bok, aż szedł z ramieniem w murze.
func _keep_line(fwd: Vector3) -> bool:
	if absf(_detour) < 0.01 or node_a < 0:
		return false
	var along: Vector3 = (manager.graph.pos[node_b] - manager.graph.pos[node_a]) * Vector3(1, 0, 1)
	if along.length() < 0.1 or along.normalized().dot(fwd) > 0.97 or _clear_dist(global_position, along.normalized(), PROBE_DIST) < PROBE_DIST:
		return false
	_detour = clampf(_cur_lat - side - _pass, -DETOUR_MAX, DETOUR_MAX)
	_detour_hold = 1.0
	_blocker = null
	return true


## Ile metrów trasa biegnie jeszcze prosto (INF, gdy nie skręca). Dom stojący za rogiem nie jest przeszkodą, skoro na rogu skręcamy.
func _straight_left() -> float:
	if node_a < 0 or node_b < 0 or node_c < 0:
		return INF
	var g: SidewalkGraph = manager.graph
	var flat := Vector3(1, 0, 1)
	var b: Vector3 = g.pos[node_b] * flat
	var dir: Vector3 = (b - g.pos[node_a] * flat).normalized()
	if dir.dot((g.pos[node_c] * flat - b).normalized()) > 0.9:
		return INF
	return maxf((b - global_position * flat).dot(dir), 0.0) + RADIUS + 0.1


## Wraca na chodnik najbliższym punktem trasy, do którego ma wolną drogę. false = żadnego nie widać.
func _rejoin() -> bool:
	var g: SidewalkGraph = manager.graph
	var near: Array = []
	for i in g.pos.size():
		var d: float = g.pos[i].distance_to(global_position)
		if d > 0.6 and d < REJOIN and absf(g.pos[i].y - global_position.y) < 1.5 and not (g.adj[i] as Array).is_empty() and not g.curb.has(i):
			near.append([d, i])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in near.slice(0, 10):
		var to: Vector3 = (g.pos[e[1]] - global_position) * Vector3(1, 0, 1)
		if _clear_dist(global_position, to.normalized(), to.length()) < to.length() - 0.05:
			continue
		route.clear()
		node_a = -1
		node_b = e[1]
		node_c = pick_next(-1, node_b)
		return true
	return false


## Szukamy przesunięcia w bok, które omija przeszkodę (od najmniejszego). Po jezdni - tylko po
## odstaniu swojego i gdy nic nie nadjeżdża; inaczej stoimy (_blocker).
func _find_detour(fwd: Vector3, right: Vector3, hit: Object) -> void:
	var base: float = _cur_lat - side - _pass  # przesunięcie, w którym jesteśmy teraz
	var found: bool = false
	var offs: Array[float] = []
	var reach: float = PROBE_DIST + 1.2
	var skip: Array[RID] = []
	# Znany kształt przeszkody (auto, ławka, hydrant): mijamy ją tuż przy krawędzi, po tej
	# stronie, gdzie bliżej - dopiero potem próbujemy stałych przesunięć.
	var ext: Vector4 = _extent(hit, right, fwd)
	if ext.w > ext.z:
		var r: float = _edge_margin()
		var cand: Array[float] = [ext.y + r, ext.x - r]
		if absf(cand[1]) < absf(cand[0]):
			cand.reverse()
		for c: float in cand:
			if absf(base + c) <= DETOUR_MAX:
				offs.append(c)
		reach = maxf(reach, ext.w + 0.4)
		skip.append((hit as CollisionObject3D).get_rid())  # w bok możemy iść wzdłuż niej
	offs.append_array(DETOURS)
	for off: float in offs:
		var dist: float = absf(off)
		var dir: Vector3 = right * signf(off)
		if _clear_dist(global_position, dir, dist + 0.25, skip) < dist + 0.25:
			continue
		var at: Vector3 = global_position + right * off
		if _clear_dist(at, fwd, reach) < reach:
			continue
		var road: bool = manager.gen.surface_at(at + fwd * 1.0) == Surfaces.ASPHALT \
				or manager.gen.surface_at(at) == Surfaces.ASPHALT
		if road:
			if _road_wait <= 0.0:
				_road_wait = randf_range(ROAD_WAIT.x, ROAD_WAIT.y)
			if _block_t < _road_wait or not manager.road_clear(at, fwd, hit, state == CROSS):
				if _blocker == null:
					_blocker = hit if hit != null else self
				continue
		_detour = clampf(base + off, -DETOUR_MAX, DETOUR_MAX)
		_detour_hold = 1.0
		_on_road = road
		found = true
		break
	if found:
		_blocker = null
		_road_wait = 0.0
	elif _blocker == null:
		_blocker = hit if hit != null else self


## Odstęp od krawędzi przeszkody przy mijaniu (promień pieszego + zapas).
func _edge_margin() -> float:
	return RADIUS + 0.35


## Czy to stojące auto (zaparkowane, z ruchu na postoju albo van).
func _is_vehicle(o: Object) -> bool:
	return (o is RigidBody3D or o is VehicleBody3D) and is_instance_valid(o) \
			and (o as RigidBody3D).linear_velocity.length() < 0.6


## Obrys przeszkody (z jej pudełek kolizji) względem nas: x/y - zakres w bok (wzdłuż `right`),
## z/w - zakres w przód (wzdłuż `fwd`). Pusty (w <= z), gdy kształt nieznany albo to kawał
## świata (budynek, teren).
func _extent(o: Object, right: Vector3, fwd: Vector3) -> Vector4:
	var none := Vector4(0.0, 0.0, 0.0, -1.0)
	if not (o is CollisionObject3D) or not is_instance_valid(o) or (o as Node).get_child_count() > 12:
		return none  # (kolizja całego miasta - tysiące pudełek, a i tak nie da się jej obejść)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for ch: Node in (o as Node).get_children():
		var cs := ch as CollisionShape3D
		if cs == null or cs.disabled or not (cs.shape is BoxShape3D):
			continue
		var he: Vector3 = (cs.shape as BoxShape3D).size * 0.5
		var t: Transform3D = cs.global_transform
		var c: Vector3 = t.origin - global_position
		for k: int in 2:
			var u: Vector3 = right if k == 0 else fwd
			var r: float = absf(t.basis.x.dot(u)) * he.x + absf(t.basis.y.dot(u)) * he.y \
					+ absf(t.basis.z.dot(u)) * he.z
			var m: float = c.dot(u)
			lo[k] = minf(lo[k], m - r)
			hi[k] = maxf(hi[k], m + r)
	if lo.x == INF or hi.x - lo.x > 8.0 or hi.y - lo.y > 8.0:
		return none
	return Vector4(lo.x, hi.x, lo.y, hi.y)


var _last_hit: Object = null


## Jak daleko [m] da się przejść od `from` w kierunku `dir` (poziomym, długości 1) - promienie
## na wysokości kolan i bioder, środkiem i po bokach (szerokość pieszego). `dist`, gdy wolne. Chodnik pod górę to nie przeszkoda:
## promień z wysokości kolan trafiał w niego po 1,6 m, więc na podejściach piesi stawali co krok i nie znajdowali obejścia.
func _clear_dist(from: Vector3, dir: Vector3, dist: float, skip: Array[RID] = []) -> float:
	var space := get_world_3d().direct_space_state
	var side_v: Vector3 = dir.cross(Vector3.UP) * (RADIUS * 0.8)
	var best: float = dist
	for h: float in [0.35, 0.85]:
		for k: float in [-1.0, 0.0, 1.0]:
			var a: Vector3 = from + Vector3.UP * h + side_v * k
			var q := PhysicsRayQueryParameters3D.create(a, a + dir * dist, PROBE_MASK, skip)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.7:
				var d: float = a.distance_to(hit["position"])
				if d < best:
					best = d
					_last_hit = hit["collider"]
	return best


## Krok w stronę stojącego gracza bliżej niż PLAYER_KEEP jest obcinany (pieszy nie wchodzi
## w gracza i go nie przepycha - popychany przez gracza odsuwa się normalnie).
func _keep_off_players(step: Vector3) -> Vector3:
	for pid: int in Net.players:
		var pl := Net.players[pid] as Player
		if pl == null or not is_instance_valid(pl) or pl.collision.disabled or pl.is_down():
			continue
		var d: Vector3 = global_position + step - pl.global_position
		if absf(d.y) > 1.5:
			continue
		d.y = 0.0
		var dist: float = d.length()
		if dist >= (0.55 if pl.minigame is ParkBench else PLAYER_KEEP) or dist < 0.001:
			continue
		var n: Vector3 = d / dist
		var into: float = step.dot(n)
		if into < 0.0:
			step -= n * into
	return step


## Przesunięcie o `step` bez wchodzenia w świat (płoty, ściany, auta): promienie na wysokości
## kolan i piersi w stronę ruchu; przy przeszkodzie zostaje tylko ruch wzdłuż niej (a pchnięcie
## w ścianę gaśnie).
func _slide_on_obstacles(step: Vector3) -> Vector3:
	var flat := Vector3(step.x, 0.0, step.z)
	var dist: float = flat.length()
	if dist < 0.0001:
		return step
	var space := get_world_3d().direct_space_state
	# Klient zlecenia obchodzi też ciężkie meble (przedmioty go nie przenikają); lżejsze odsuwa
	# nogą (nawigacja ich nie zna - zablokowałyby mu przejścia). Niosąc coś - bez tego, bo
	# zatrzymałby się na własnym ładunku.
	var mask: int = 1 | (4 if persistent and (not is_carrying() or not load_rids.is_empty()) else 0)
	# Klient: na wysokości piersi kula o promieniu ciała (sam promień ze środka mijał futrynę,
	# a bok wchodził w ścianę przy przejściu skosem przez drzwi), nisko promienie ze środka
	# i z boków (kula zahaczałaby o kolejne stopnie schodów). Piesi na chodniku - dwa promienie, a poza swoim torem
	# (obejście, popchnięty) też z boków: przy ruchu prawie wzdłuż muru sam środek podchodził do niego na kilka centymetrów.
	var offsets: Array = [Vector3.ZERO]
	var heights: Array = [0.35, 0.95]
	if persistent or absf(_cur_lat - side) > 0.3 or absf(_detour) > 0.3 or _push.length_squared() > 0.01:
		var arm: Vector3 = (flat / dist).cross(Vector3.UP) * RADIUS * 0.85 * size * float(_v["height"]) / 1.7
		offsets = [Vector3.ZERO, arm, -arm]
	var dodged: bool = false
	if persistent:
		heights = [0.35]
		flat = _slide_body(space, flat, mask)
		dist = flat.length()
		if dist < 0.0001:
			step.x = 0.0
			step.z = 0.0
			return step
	for h: float in heights:
		for off: Vector3 in offsets:
			if dist < 0.0001:
				break
			var from: Vector3 = global_position + Vector3.UP * h + off
			var q := PhysicsRayQueryParameters3D.create(from, from + flat / dist * (RADIUS + dist + 0.05), mask, load_rids)
			var hit: Dictionary = space.intersect_ray(q)
			var tries: int = 0
			while not hit.is_empty() and hit["collider"] is Grabbable and (hit["collider"] as Grabbable).mass < CLIENT_PUSH_MASS \
					and tries < 3:
				q.exclude = q.exclude + [hit["rid"]]
				hit = space.intersect_ray(q)
				tries += 1
			if hit.is_empty():
				continue
			var n: Vector3 = hit["normal"]
			n.y = 0.0
			if n.length_squared() < 0.01:
				continue
			n = n.normalized()
			# Bok ciała zahacza o róg (futryna, policzek schodów), a środek ma wolną drogę - odsuwa
			# się trochę w bok i idzie dalej (zatrzymanie tu kończyło się staniem w miejscu).
			if off != Vector3.ZERO and n.dot(flat / dist) < -0.7:
				flat -= off.normalized() * dist * 0.6
				dist = flat.length()
				dodged = true
				continue
			var into: float = flat.dot(n)
			if into < 0.0:
				flat -= n * into
			var push_into: float = _push.dot(n)
			if push_into < 0.0:
				_push -= n * push_into
			dist = flat.length()
	# Odsunął się od rogu - z tej drugiej strony też może być ściana (w wąskim przejściu wchodził tak w ladę albo szybę).
	if dodged and dist > 0.0001:
		if persistent:
			flat = _slide_body(space, flat, mask)
			dist = flat.length()
		for h: float in heights:
			if dist < 0.0001:
				break
			var from: Vector3 = global_position + Vector3.UP * h
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + flat / dist * (RADIUS + dist), 1, load_rids))
			if hit.is_empty():
				continue
			var n: Vector3 = hit["normal"]
			n.y = 0.0
			if n.length_squared() > 0.01:
				flat -= n.normalized() * minf(flat.dot(n.normalized()), 0.0)
				dist = flat.length()
	step.x = flat.x
	step.z = flat.z
	return step


static var _body_sphere: SphereShape3D


## Ślizg klienta na wysokości piersi: kula (promień ciała) przesuwana o krok - na ścianie czy
## ciężkim meblu zostaje tylko ruch wzdłuż niej. Zwraca poprawiony krok (poziomy).
func _slide_body(space: PhysicsDirectSpaceState3D, flat: Vector3, mask: int) -> Vector3:
	if _body_sphere == null:
		_body_sphere = SphereShape3D.new()
	var tall: float = size * float(_v["height"]) / 1.7
	var r: float = RADIUS * 0.9 * tall
	_body_sphere.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _body_sphere
	q.collision_mask = mask
	q.exclude = load_rids
	var base: Vector3 = global_position + Vector3.UP * 1.0 * tall
	# Już dotyka ściany (wepchnięty, przestawiony przez drzwi): powoli z niej wychodzi, zamiast iść w środku.
	_body_sphere.radius = r * 0.8
	q.transform = Transform3D(Basis.IDENTITY, base)
	q.collision_mask = 1
	var stuck: Dictionary = space.get_rest_info(q)
	if not stuck.is_empty():
		var out: Vector3 = stuck["normal"]
		out.y = 0.0
		if out.length_squared() > 0.01:
			out = out.normalized()
			flat += out * (maxf(-flat.dot(out), 0.0) + 0.008)
	_body_sphere.radius = r
	q.collision_mask = mask
	for attempt in 4:
		q.transform = Transform3D(Basis.IDENTITY, base)
		q.motion = flat
		var frac: PackedFloat32Array = space.cast_motion(q)
		if frac.size() < 2 or frac[1] >= 1.0:
			break
		q.transform = Transform3D(Basis.IDENTITY, base + flat * frac[1])
		q.motion = Vector3.ZERO
		var info: Dictionary = space.get_rest_info(q)
		if info.is_empty():
			break
		var other: Object = instance_from_id(int(info["collider_id"]))
		if other is Grabbable and (other as Grabbable).mass < CLIENT_PUSH_MASS:
			q.exclude = q.exclude + [info["rid"]]  # lekkie odsuwa
			continue
		var n: Vector3 = info["normal"]
		n.y = 0.0
		if n.length_squared() < 0.01:
			break
		n = n.normalized()
		var into: float = flat.dot(n)
		if into >= 0.0:
			break
		flat -= n * into
		var push_into: float = _push.dot(n)
		if push_into < 0.0:
			_push -= n * push_into
		if flat.length() < 0.0001:
			break
	return flat


## Gracz go popycha (idzie na niego): krótkie przesunięcie w kierunku pchania - pieszy się
## zapiera, więc odsuwa się tylko na tyle, na ile gracz napiera (nie odlatuje).
func shove_aside(v: Vector3) -> void:
	if not is_standing() or is_seated():
		return
	v.y = 0.0
	_push = (_push + v).limit_length(PUSH_MAX)
	if state == IDLE:
		_set_state(WALK)


## Ma teraz co innego na głowie: rezygnuje z ławki i ze skrzynki, do której szedł.
func _drop_errand() -> void:
	sit.quit()
	if mail != null:
		mail.leave(false)


## Biegnie prosto do gracza z prędkością `speed` (co klatkę z PedSocial); stop_chase - wraca na chodnik.
func chase(pl: Player, speed: float) -> void:
	if is_seated():
		sit.rise()  # najpierw musi wstać
		return
	_drop_errand()
	if state == WAIT or state == CROSS:
		manager.zebra_leave(self)
	if state != WALK:
		_set_state(WALK)
	chasing = pl
	has_goal = true
	goal = pl.global_position
	goal_slack = 0.0
	pause_t = 0.0
	speed_mult = speed / maxf(speed_base, 0.1)
	_flee = false
	_hurry_t = 0.3  # (szybciej się rozpędza)


func stop_chase() -> void:
	chasing = null
	has_goal = false
	goal_slack = 0.55
	speed_mult = 1.0
	_hurry_t = 0.0
	_to_sidewalk()


## Ucieka biegiem przez `seconds`, chodnikiem, ale nie w stronę `from`.
func flee_from(from: Vector3, seconds: float) -> void:
	if is_seated():
		sit.rise()
	else:
		_drop_errand()
	var at_curb: bool = state == WAIT
	if at_curb:
		manager.zebra_leave(self)
	if state == IDLE or at_curb:
		_set_state(WALK)
	_flee = true
	_hurry_t = seconds
	var g: SidewalkGraph = manager.graph
	if state == WALK and node_a < 0 and node_b >= 0:
		# Dopiero wstał: z najbliższego węzła i jego sąsiadów ten najdalej od napastnika.
		for n: int in g.adj[node_b]:
			if not g.is_crossing(node_b, n) and g.pos[n].distance_to(from) > g.pos[node_b].distance_to(from):
				node_b = n
		node_c = pick_next(-1, node_b)
	elif state == WALK and node_a >= 0 and node_b >= 0 \
			and (at_curb or g.pos[node_b].distance_to(from) < g.pos[node_a].distance_to(from)):
		_turn_back()


## Najbliższy chodnik (po uderzeniu autem albo pogoni może być na jezdni / w ogródku).
func _to_sidewalk() -> void:
	var n: int = manager.graph.nearest(global_position, 40.0)
	node_a = -1
	node_b = n
	node_c = pick_next(-1, n) if n >= 0 else -1


# --- Przewracanie i wstawanie (wszyscy) ---------------------------------------------------------

## Przewrócenie: ragdoll z prędkością `base` i impulsem (na hoście i u klientów).
func knock(base: Vector3, impulse: Vector3, hit_height: float) -> void:
	if state == DOWN and ragdoll.is_simulating():
		if ragdoll.sim_age() < 0.6:
			ragdoll.kick(impulse.limit_length(8.0), hit_height)
		return
	if manager != null and manager.is_host():
		manager.zebra_leave(self)
		_drop_errand()
	_set_state(DOWN)
	var sat: bool = sit.w > 0.3
	sit.w = 0.0
	_down_local_t = 0.0
	_down_still = 0.0
	_shape.disabled = true
	vel = Vector3.ZERO
	_push = Vector3.ZERO
	_fix_w = 0.0
	_hunch_w = 0.0
	_drags.clear()
	if _cane != null:
		_cane.drop(base)
	if _case != null:
		_case.drop(base)
	if _phone != null:
		_phone.drop(base)
	for h: HeadWear in _hats:
		h.drop(base, get_parent())
	if cop != null:
		cop.drop(base)
	if mail != null:
		mail.drop(base)
	ragdoll.start(base.limit_length(12.0), impulse.limit_length(8.0), facing(), hit_height)
	if sat:
		ragdoll.pass_items(0.45)    # ławka, z której zleciał, jest dokładnie w tym samym miejscu


func _tick_down(dt: float) -> void:
	if not ragdoll.is_simulating():
		_set_state(WALK)
		_shape.disabled = false
		return
	_eject_from_cargo()
	var pel: Vector3 = ragdoll.pelvis_position()
	global_position = Vector3(pel.x, _ground(Vector3(pel.x, global_position.y, pel.z), dt), pel.z)
	var rb: RigidBody3D = ragdoll.body("pelvis")
	var v: float = rb.linear_velocity.length() if rb != null else 0.0
	_down_still = _down_still + dt if v < 0.35 else 0.0
	apply_drags()
	# Ciągnięty albo leży na widłach wózka (nabierany, podniesiony) - leży dalej (do DOWN_DRAGGED_MAX).
	if is_dragged() or Forklift.scooping(get_tree(), pel):
		_down_still = 0.0
		if _state_t < DOWN_DRAGGED_MAX and pel.y > -10.0:
			return
	if (_state_t > DOWN_MIN and _down_still > 0.6) or _state_t > DOWN_MAX or pel.y < -10.0:
		manager.start_getup(self)


## Leżący wpadł do paki vana (np. van cofał z otwartą klapą): w środku ragdoll klinuje się
## między ścianami jadącego auta i wariuje - wyrzucamy go obok vana, na bliższy bok.
func _eject_from_cargo() -> void:
	var pel: Vector3 = ragdoll.pelvis_position()
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van == null or van.cargo_zone == null:
			continue  # wózek widłowy nie ma paki
		var l: Vector3 = van.global_transform.affine_inverse() * pel
		var s: float = Van.S
		if absf(l.x) > Van.CARGO_HALF_W_U * s + 0.1 or l.z < Van.CARGO_BACK_U * s - 0.3 \
				or l.z > Van.CARGO_FRONT_U * s or l.y < Van.CARGO_FLOOR_U * s - 0.3 or l.y > Van.CARGO_CEIL_U * s + 0.1:
			continue
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var base: float = _ray_floor(space, van, van.global_position, van.global_position.y - 0.6)
		var first: float = 1.0 if l.x >= 0.0 else -1.0
		var out: Vector3 = Vector3.ZERO
		for side: float in [first, -first, 0.0]:
			# Bok vana (bliższy, potem drugi), a gdy oba zastawione (ściana, auto) - za tyłem.
			var local := Vector3(side * (Van.CARGO_HALF_W_U * s + 1.0), 0.0,
					clampf(l.z, Van.CARGO_BACK_U * s + 0.4, Van.CARGO_FRONT_U * s - 0.2))
			if side == 0.0:
				local = Vector3(0.0, 0.0, Van.CARGO_BACK_U * s - s - 0.8)  # za otwartą klapą
			out = van.global_transform * local
			out.y = _ray_floor(space, van, out, base) + 0.3
			if absf(out.y - 0.3 - base) < 0.6:
				break
		ragdoll.shift_all(out - pel)
		return


func _ray_floor(space: PhysicsDirectSpaceState3D, van: Van, at: Vector3, fallback: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 4.0, 1)
	q.exclude = [van.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else fallback


# --- Ciągnięcie leżącego (jak leżącego kumpla, patrz Player.request_drag) ------------------------

func store_drag(peer: int, part: String, point: Vector3, target: Vector3, k: float, c: float, f: float) -> void:
	if state != DOWN:
		return
	_drags[peer] = {"part": part, "point": point, "target": target, "k": k, "c": c, "f": f,
			"stamp": Time.get_ticks_msec() / 1000.0}


func is_dragged() -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	for peer: int in _drags:
		if now - float(_drags[peer]["stamp"]) < 0.3:
			return true
	return false


## Siły chwytu na ragdollu (co krok fizyki, dopóki przychodzą zgłoszenia).
func apply_drags() -> void:
	if _drags.is_empty():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	for peer: int in _drags.keys():
		var d: Dictionary = _drags[peer]
		if now - float(d["stamp"]) > 0.3:
			_drags.erase(peer)  # puścił (albo zgubione pakiety)
			continue
		ragdoll.apply_hold(d["part"], d["point"], d["target"], d["k"], d["c"], d["f"])


## Jak wstać z obecnej pozy ragdolla: [rodzaj (0 z pleców, 1 z brzucha), pozycja, obrót].
func getup_pose() -> Array:
	var torso: RigidBody3D = ragdoll.body("torso")
	var kind: int = 0
	if torso != null and (-torso.global_basis.z).y < 0.0:
		kind = 1  # klatka piersiowa do ziemi - leży na brzuchu
	var pel: Vector3 = ragdoll.visual_transform("pelvis").origin
	var head: Vector3 = ragdoll.visual_transform("head").origin
	var ref: Array = (refs.get(variant, {}) as Dictionary).get(kind, [Vector3.ZERO, Vector2(0, 1)])
	var ref_dir: Vector2 = ref[1]
	var dr := Vector2(head.x - pel.x, head.z - pel.z)
	if dr.length() < 0.05:
		dr = Vector2(facing().x, facing().z)
	var yaw: float = atan2(dr.x, dr.y) - atan2(ref_dir.x, ref_dir.y)
	var hips: Vector3 = (ref[0] as Vector3) * size
	var off: Vector3 = Basis(Vector3.UP, yaw) * Vector3(hips.x, 0.0, hips.z)
	var y: float = ground_at(Vector3(pel.x, pel.y + 0.5, pel.z))
	if y == -INF:
		y = pel.y - 0.15
	return [kind, Vector3(pel.x - off.x, y, pel.z - off.z), yaw]


## Początek wstawania: postać ustawiona tak, by pierwsza klatka animacji pokryła się z leżącym
## ragdollem, a ragdoll płynnie oddaje kości animacji.
func begin_getup(kind: int, pos: Vector3, yaw: float) -> void:
	_set_state(UP)
	_drags.clear()
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	_ground_y = pos.y
	var g: Array = getup_clip(variant, kind)
	_clip = g[0]
	anim.play(g[0], 0.0)
	anim.seek(g[1], true)
	anim.speed_scale = g[3]
	_getup_left = (float(g[2]) - float(g[1])) / float(g[3])
	_fix_w = 0.0
	vel = Vector3.ZERO
	if ragdoll.is_simulating():
		ragdoll.stop(GETUP_BLEND)
	else:
		ragdoll.clear()


func _tick_up(dt: float) -> void:
	_getup_left -= dt
	if _getup_left > 0.0:
		return
	_finish_getup()


## Koniec wstawania: postać przestawiona tak, żeby stojąca poza pokryła się z końcem animacji
## (biodra i kierunek), dalej zwykły chód.
func _finish_getup() -> void:
	var stand: Array = (refs.get(variant, {}) as Dictionary).get("stand", [])
	var hb: int = skeleton.find_bone("mixamorig_Hips")
	if not stand.is_empty() and hb >= 0:
		var hips: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(hb)
		var fwd: Vector3 = hips.basis.z
		var ref_fwd: Vector2 = stand[1]
		var yaw: float = atan2(fwd.x, fwd.z) - atan2(ref_fwd.x, ref_fwd.y)
		var ref_hips: Vector3 = (stand[0] as Vector3) * size
		var off: Vector3 = Basis(Vector3.UP, yaw) * Vector3(ref_hips.x, 0.0, ref_hips.z)
		global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(hips.origin.x - off.x, global_position.y, hips.origin.z - off.z))
	_shape.disabled = false
	if _cane != null:
		_cane.take_back()
	if _case != null:
		_case.take_back()
	if _phone != null:
		_phone.take_back()
	for h: HeadWear in _hats:
		h.take_back()
	if cop != null:
		cop.take_back()
	if mail != null:
		mail.take_back()
	_clip = ""
	_play(CLIP_IDLE, 0.15)
	anim.speed_scale = 1.0
	_set_state(WALK)
	_immune_t = 1.0
	if manager != null and manager.is_host():
		_to_sidewalk()
		if _flee:
			_hurry_t = 2.5
		manager.social.on_getup(self)


# --- Klient -------------------------------------------------------------------------------------

func push_state(t: float, p: Vector3, yaw: float, spd: float, st: int) -> void:
	if not _buf.is_empty() and t <= _buf[-1][0]:
		return
	_buf.append([t, p, yaw, spd, st])
	if _buf.size() > 6:
		_buf.pop_front()


func client_update(render_t: float, delta: float) -> void:
	if state == UP:
		_tick_up(delta)
		if state == UP:
			return
	if _lie(delta) or _buf.is_empty():
		return
	var a: Array = _buf[0]
	var b: Array = _buf[0]
	for i in _buf.size():
		if _buf[i][0] <= render_t:
			a = _buf[i]
			b = _buf[mini(i + 1, _buf.size() - 1)]
	var t: float = clampf((render_t - a[0]) / (b[0] - a[0]), 0.0, 1.0) if b[0] > a[0] else 1.0
	var p: Vector3 = (a[1] as Vector3).lerp(b[1], t)
	net_state = b[4]
	if state == DOWN:
		_down_local_t += delta
		var latest: Array = _buf[-1]
		if int(latest[4]) == DOWN:
			_eject_from_cargo()  # jak na hoście - inaczej sprężyna ciągnęłaby go przez ścianę paki
			apply_drags()  # ciągnę go sam - od razu u siebie (host dostaje to samo)
			ragdoll.pull_pelvis(latest[1])
			global_position = Vector3((latest[1] as Vector3).x, global_position.y, (latest[1] as Vector3).z)
		elif _down_local_t > DOWN_MAX + 3.0:
			# Polecenie wstania nie doszło - wstajemy sami.
			var pose: Array = getup_pose()
			begin_getup(pose[0], pose[1], pose[2])
		return
	if net_state == DOWN and float(b[0]) > _up_host_t + 0.1:
		knock(Vector3.ZERO, Vector3.ZERO, -1.0)  # dołączył w trakcie (albo zgubił polecenie)
		return
	var prev: Vector3 = global_position
	global_position = p
	rotation.y = lerp_angle(a[2], b[2], t)
	vel = (p - prev) / maxf(delta, 0.001)
	state = net_state if net_state != DOWN and net_state != UP else WALK
	_update_anim(b[3], net_state, delta)


func mark_getup_time(host_t: float) -> void:
	_up_host_t = host_t

