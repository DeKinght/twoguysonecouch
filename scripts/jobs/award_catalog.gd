class_name AwardCatalog
extends RefCounted
## Nagrody "po imprezie" na ekranie podsumowania zlecenia: definicje (dane) i przydział.
##
## NOWA NAGRODA = nowy wpis w AWARDS. Pola:
##   id        - unikalny identyfikator,
##   name      - nazwa (duża, kolorowa na karcie),
##   joke      - podtytuł-żart,
##   stat      - klucz statystyki z AwardTracker (lista kluczy: AwardTracker, opis na górze pliku),
##   dir       - "max" (wygrywa najwyższy wynik) albo "min" (najniższy),
##   min_value - próg: przy "max" wynik musi być >= tyle (żeby nie dać "Pijanego Mistrza" za 0 piw);
##               przy "min" wynik musi być <= tyle,
##   text      - szablon wartości na karcie ("gleby: %d", "%.0f kg", "%d s"); "" = bez wartości,
##   color     - kolor nazwy (opcjonalnie; domyślnie żółty HUD-a),
##   min_players - opcjonalnie: tyle graczy musi być na zmianie (np. 2 dla "najmniej ..."),
##   weight    - opcjonalnie: mnożnik "mocy" nagrody przy wyborze 4 najmocniejszych (domyślnie 1).
##
## Przydział (assign): nagroda trafia do gracza z najlepszym wynikiem, jeśli przekroczył próg.
## Remis - losowo (losuje host, wynik rozsyła AwardTracker). Każdy gracz dostaje co najmniej
## 1 nagrodę (pocieszenia - CONSOLATION) i najwyżej MAX_PER_PLAYER (najmocniejsze względem progu:
## moc = (1 + log2(wynik / próg)) * weight). Nagrody "min" mają stałą moc (2 * weight).

const MAX_PER_PLAYER: int = 4

const C_RED: Color = Color("ff4d3d")
const C_YELLOW: Color = Color("ffd23f")
const C_GREEN: Color = Color("5fd068")
const C_ORANGE: Color = Color(0.949, 0.647, 0.255)
const C_BLUE: Color = Color("4fb6ff")
const C_PINK: Color = Color("ff7ac8")
const C_PURPLE: Color = Color("b48cff")

const AWARDS: Array[Dictionary] = [
	{"id": "olx", "name": "Fachowiec Z OLX-a", "joke": "Wycena była darmowa. Szkody już nie.",
			"stat": "damage", "dir": "max", "min_value": 50.0, "text": "szkody: %d zł", "color": C_RED},
	{"id": "foreman", "name": "Kierownik Budowy", "joke": "Ktoś musi patrzeć.",
			"stat": "idle_time", "dir": "max", "min_value": 60.0, "text": "%d s z rękami w kieszeni",
			"color": C_ORANGE},
	{"id": "steel_back", "name": "Kręgosłup Ze Stali (Jeszcze)", "joke": "ZUS już nie może się doczekać.",
			"stat": "kg_carried", "dir": "max", "min_value": 100.0, "text": "%.0f kg przeniesione",
			"color": C_GREEN},
	{"id": "rug", "name": "Dywanik Firmowy", "joke": "Najlepiej zabezpieczona podłoga w mieście.",
			"stat": "down_time", "dir": "max", "min_value": 15.0, "text": "%d s na glebie", "color": C_PURPLE},
	{"id": "gravity", "name": "Grawitacja 1 : 0 Ty", "joke": "Newton byłby dumny.",
			"stat": "knockdowns", "dir": "max", "min_value": 2.0, "text": "gleby: %d", "color": C_BLUE},
	{"id": "drunk_master", "name": "Pijany Mistrz", "joke": "Nawodnienie to podstawa BHP.",
			"stat": "emote_beer", "dir": "max", "min_value": 1.0, "text": "browary: %d", "color": C_YELLOW,
			"weight": 1.3},
	{"id": "lungs", "name": "Płuca Do Wymiany", "joke": "Przerwa na papieroska trwała całą zmianę.",
			"stat": "emote_smoke", "dir": "max", "min_value": 1.0, "text": "fajki: %d", "color": C_ORANGE,
			"weight": 1.3},
	{"id": "disco", "name": "Król Remizy", "joke": "Meble poczekają, piosenka nie.",
			"stat": "emote_dance", "dir": "max", "min_value": 1.0, "text": "tańce: %d", "color": C_PINK,
			"weight": 1.2},
	{"id": "on_demand", "name": "Urlop Na Żądanie", "joke": "Pracował, ale duchem.",
			"stat": "emote_time", "dir": "max", "min_value": 20.0, "text": "%d s w emotkach", "color": C_PINK},
	{"id": "uber", "name": "Kierowca Ubera Po 20 Godzinach", "joke": "Pięć gwiazdek. Od blacharza.",
			"stat": "van_crashes", "dir": "max", "min_value": 1.0, "text": "dzwony busem: %d", "color": C_RED},
	{"id": "run_over", "name": "Rozjechany Przez Życie", "joke": "Pierwszeństwo ma zawsze silniejszy.",
			"stat": "run_over", "dir": "max", "min_value": 1.0, "text": "pod kołami: %d×", "color": C_PURPLE,
			"weight": 1.2},
	{"id": "judas", "name": "Judasz Z Przeprowadzek", "joke": "Trzymam! ...nie trzymam.",
			"stat": "partner_drops", "dir": "max", "min_value": 1.0, "text": "zostawił kumpla z meblem: %d×",
			"color": C_RED, "min_players": 2, "weight": 1.3},
	{"id": "mobbing", "name": "Mobbing W Miejscu Pracy", "joke": "HR został poinformowany. HR nie istnieje.",
			"stat": "shoves", "dir": "max", "min_value": 3.0, "text": "popchnięcia: %d", "color": C_ORANGE,
			"min_players": 2},
	{"id": "gravedigger", "name": "Grabarz", "joke": "Zwłoki też trzeba przewieźć.",
			"stat": "drag_time", "dir": "max", "min_value": 5.0, "text": "%d s ciągnięcia kumpla",
			"color": C_PURPLE, "min_players": 2},
	{"id": "potato_sack", "name": "Worek Ziemniaków", "joke": "Ładunek niestandardowy.",
			"stat": "dragged_time", "dir": "max", "min_value": 5.0, "text": "%d s ciągnięty po ziemi",
			"color": C_YELLOW, "min_players": 2},
	{"id": "wailing_wall", "name": "Ściana Płaczu", "joke": "Ściana wygrała. Znowu.",
			"stat": "wall_hits", "dir": "max", "min_value": 1.0, "text": "w ścianę: %d×", "color": C_BLUE},
	{"id": "trampoline", "name": "Trampolina Zakładowa", "joke": "Kask się przydał.",
			"stat": "trampoline", "dir": "max", "min_value": 2.0, "text": "skoki po głowach: %d",
			"color": C_GREEN, "min_players": 2},
	{"id": "physicist", "name": "Fizyk Teoretyk", "joke": "Przeprowadzka metodą balistyczną.",
			"stat": "throw_dist", "dir": "max", "min_value": 4.0, "text": "rzut na %.1f m", "color": C_BLUE},
	{"id": "showman", "name": "Człowiek Cyrk", "joke": "Klient prosił o przeprowadzkę, nie o występ.",
			"stat": "stunts", "dir": "max", "min_value": 6.0, "text": "numery: %d", "color": C_PINK},
	{"id": "call_center", "name": "Centrala Telefoniczna", "joke": "Halo? Tak, bierzemy. Co bierzemy?",
			"stat": "calls", "dir": "max", "min_value": 2.0, "text": "załatwione telefony: %d", "color": C_PINK},
	{"id": "solo_carry", "name": "Sam Se Poniosę", "joke": "Kumple są dla słabych.",
			"stat": "kg_solo", "dir": "max", "min_value": 40.0, "text": "%.0f kg w pojedynkę", "color": C_GREEN},
	{"id": "unemployed", "name": "Bezrobotny Z Wyboru", "joke": "Moralne wsparcie też się liczy.",
			"stat": "delivered", "dir": "min", "min_value": 0.0, "text": "dowiezione rzeczy: %d",
			"color": C_PINK, "min_players": 2, "weight": 1.2},
	{"id": "stowaway", "name": "Pasażer Na Gapę", "joke": "Bilet? Jaki bilet?",
			"stat": "passenger_time", "dir": "max", "min_value": 30.0, "text": "%d s na doczepkę",
			"color": C_YELLOW},
	{"id": "shift_boss", "name": "Szef Zmiany Za Kółkiem", "joke": "Nie noszę, ja prowadzę.",
			"stat": "driver_time", "dir": "max", "min_value": 60.0, "text": "%d s za kierownicą",
			"color": C_ORANGE},
	{"id": "architect", "name": "Architekt Wnętrz", "joke": "Feng shui za 40% wartości mienia.",
			"stat": "placed", "dir": "max", "min_value": 3.0, "text": "idealnie na miejscu: %d",
			"color": C_GREEN},
	{"id": "sprinter", "name": "Sprinter Z ZUS-u", "joke": "Na L4 to samo tempo.",
			"stat": "sprint_dist", "dir": "max", "min_value": 300.0, "text": "%.0f m sprintem", "color": C_BLUE},
	{"id": "ninja", "name": "Ninja Z Biedronki", "joke": "Podejrzanie kompetentny.",
			"stat": "ninja", "dir": "max", "min_value": 1.0, "text": "0 gleb, 0 szkód", "color": C_GREEN,
			"weight": 1.5},
	{"id": "drift_king", "name": "Drift Król Osiedla", "joke": "Lodówka w pace czuła każdy zakręt.",
			"stat": "drift_time", "dir": "max", "min_value": 2.0, "text": "%.1f s bokiem na ręcznym",
			"color": C_PINK},
	{"id": "vintage", "name": "Mebel Z Historią", "joke": "Teraz to vintage.",
			"stat": "destroyed", "dir": "max", "min_value": 1.0, "text": "w drzazgi: %d", "color": C_RED,
			"weight": 1.4},
	# TODO (system przechodniów - robi go kolega): gdy przechodnie będą potrącani, wystarczy w miejscu
	# potrącenia (host) dopisać AwardTracker.server_add(winowajca, "pedestrians_hit", 1) i odkomentować:
	# {"id": "bowling", "name": "Kręgle Na Chodniku", "joke": "Strike! Ubezpieczyciel nie klaszcze.",
	# 		"stat": "pedestrians_hit", "dir": "max", "min_value": 1.0, "text": "przechodnie: %d", "color": C_RED},
]

## Dla gracza, który nic nie zdobył.
const CONSOLATION: Dictionary = {"id": "present", "name": "Pocieszenia: Był Obecny",
		"joke": "Lista obecności podpisana.", "stat": "", "text": "", "color": Color("b5aac8")}

## Nagrody zespołowe (jedna linia pod kartami). "check" sprawdza AwardTracker._team_check.
const TEAM_AWARDS: Array[Dictionary] = [
	{"id": "punctual", "name": "Polska Punktualność", "joke": "Miało być na 14, jest na 14 jutro.",
			"check": "late"},
	{"id": "dream_team", "name": "Ekipa Marzeń", "joke": "Klient płakał. Ze szczęścia.",
			"check": "no_damage"},
	{"id": "renovation", "name": "Ekipa Remontowa", "joke": "Za to zapłacimy my.",
			"check": "damage_over_pay"},
]


static func find(id: String) -> Dictionary:
	if id == CONSOLATION["id"]:
		return CONSOLATION
	for a: Dictionary in AWARDS:
		if a["id"] == id:
			return a
	for a: Dictionary in TEAM_AWARDS:
		if a["id"] == id:
			return a
	return {}


## Tekst wartości na karcie (szablon z "text").
static func value_text(award: Dictionary, value: float) -> String:
	var template: String = award.get("text", "")
	if template == "" or not "%" in template:
		return template
	if "%d" in template:
		return template % roundi(value)
	return template % value


## Przydział nagród. stats: peer_id -> {stat: float}. rng losuje remisy (host).
## Zwraca [{peer, id, value, strength}] - pogrupowane po graczach (rosnąco po id),
## u każdego gracza od najmocniejszej.
static func assign(stats: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var peers: Array = stats.keys()
	peers.sort()
	var candidates: Array[Dictionary] = []
	for award: Dictionary in AWARDS:
		if peers.size() < int(award.get("min_players", 1)):
			continue
		var stat: String = award["stat"]
		var threshold: float = award.get("min_value", 0.0)
		var values: Array[float] = []
		for p in peers:
			values.append(float((stats[p] as Dictionary).get(stat, 0.0)))
		var best: float = values.max() if award["dir"] == "max" else values.min()
		var worst: float = values.min() if award["dir"] == "max" else values.max()
		var winners: Array = []
		for i in peers.size():
			if is_equal_approx(values[i], best):
				winners.append(peers[i])
		var strength: float = float(award.get("weight", 1.0))
		if award["dir"] == "max":
			if best < threshold or best <= 0.0:
				continue
			# Moc rośnie z krotnością progu, ale łagodnie (2x próg = 2, 4x = 3) - żeby różne skale
			# (kilogramy vs. sztuki) dało się porównać.
			strength *= 1.0 + log(best / maxf(threshold, 0.01)) / log(2.0)
		else:
			# "Najmniej": tylko gdy ktoś inny zrobił więcej (inaczej każdy dostałby "Bezrobotnego").
			if best > threshold or best >= worst:
				continue
			strength *= 2.0
		var winner: int = winners[rng.randi_range(0, winners.size() - 1)]
		candidates.append({"peer": winner, "id": award["id"], "value": best, "strength": strength})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["strength"] > b["strength"])
	var per_peer: Dictionary = {}
	for p in peers:
		per_peer[p] = []
	for c: Dictionary in candidates:
		var list: Array = per_peer[c["peer"]]
		if list.size() < MAX_PER_PLAYER:
			list.append(c)
	var out: Array[Dictionary] = []
	for p in peers:
		var list: Array = per_peer[p]
		if list.is_empty():
			list.append({"peer": p, "id": CONSOLATION["id"], "value": 0.0, "strength": 0.0})
		for c: Dictionary in list:
			out.append(c)
	return out
