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
	{"id": "olx", "name": "Guy From the Internet", "joke": "The estimate was free. The damage wasn't.",
			"stat": "damage", "dir": "max", "min_value": 50.0, "text": "damage: $%d", "color": C_RED},
	{"id": "foreman", "name": "Site Supervisor", "joke": "Somebody has to watch.",
			"stat": "idle_time", "dir": "max", "min_value": 60.0, "text": "%d s with hands in pockets",
			"color": C_ORANGE},
	{"id": "steel_back", "name": "Spine of Steel (For Now)", "joke": "His chiropractor just booked a cruise.",
			"stat": "kg_carried", "dir": "max", "min_value": 100.0, "text": "%.0f kg carried",
			"color": C_GREEN},
	{"id": "rug", "name": "Company Doormat", "joke": "The best-protected floor in town.",
			"stat": "down_time", "dir": "max", "min_value": 15.0, "text": "%d s on the ground", "color": C_PURPLE},
	{"id": "gravity", "name": "Gravity 1, You 0", "joke": "Newton would be proud.",
			"stat": "knockdowns", "dir": "max", "min_value": 2.0, "text": "falls: %d", "color": C_BLUE},
	{"id": "drunk_master", "name": "Drunken Master", "joke": "Hydration is a workplace safety issue.",
			"stat": "emote_beer", "dir": "max", "min_value": 1.0, "text": "beers: %d", "color": C_YELLOW,
			"weight": 1.3},
	{"id": "lungs", "name": "Replacement Lungs Needed", "joke": "The smoke break lasted a full shift.",
			"stat": "emote_smoke", "dir": "max", "min_value": 1.0, "text": "cigarettes: %d", "color": C_ORANGE,
			"weight": 1.3},
	{"id": "disco", "name": "King of the Dance Floor", "joke": "The furniture can wait. The song can't.",
			"stat": "emote_dance", "dir": "max", "min_value": 1.0, "text": "dances: %d", "color": C_PINK,
			"weight": 1.2},
	{"id": "on_demand", "name": "Unscheduled Leave", "joke": "He was there in spirit.",
			"stat": "emote_time", "dir": "max", "min_value": 20.0, "text": "%d s of emotes", "color": C_PINK},
	{"id": "uber", "name": "Rideshare Driver, Hour 20", "joke": "Five stars. From the body shop.",
			"stat": "van_crashes", "dir": "max", "min_value": 1.0, "text": "van crashes: %d", "color": C_RED},
	{"id": "run_over", "name": "Run Over by Life", "joke": "Right of way goes to whoever's bigger.",
			"stat": "run_over", "dir": "max", "min_value": 1.0, "text": "under the wheels: %d×", "color": C_PURPLE,
			"weight": 1.2},
	{"id": "judas", "name": "Judas of the Moving Trade", "joke": "\"I've got it!\" ...He did not have it.",
			"stat": "partner_drops", "dir": "max", "min_value": 1.0, "text": "left his buddy with the furniture: %d×",
			"color": C_RED, "min_players": 2, "weight": 1.3},
	{"id": "mobbing", "name": "Hostile Work Environment", "joke": "HR has been notified. There is no HR.",
			"stat": "shoves", "dir": "max", "min_value": 3.0, "text": "shoves: %d", "color": C_ORANGE,
			"min_players": 2},
	{"id": "gravedigger", "name": "Undertaker", "joke": "Bodies need moving too.",
			"stat": "drag_time", "dir": "max", "min_value": 5.0, "text": "%d s of dragging his buddy",
			"color": C_PURPLE, "min_players": 2},
	{"id": "potato_sack", "name": "Sack of Potatoes", "joke": "Non-standard cargo.",
			"stat": "dragged_time", "dir": "max", "min_value": 5.0, "text": "%d s dragged along the ground",
			"color": C_YELLOW, "min_players": 2},
	{"id": "wailing_wall", "name": "Wailing Wall", "joke": "The wall won. Again.",
			"stat": "wall_hits", "dir": "max", "min_value": 1.0, "text": "into the wall: %d×", "color": C_BLUE},
	{"id": "trampoline", "name": "Company Trampoline", "joke": "The hard hat came in handy.",
			"stat": "trampoline", "dir": "max", "min_value": 2.0, "text": "jumps on heads: %d",
			"color": C_GREEN, "min_players": 2},
	{"id": "physicist", "name": "Theoretical Physicist", "joke": "Moving by ballistic method.",
			"stat": "throw_dist", "dir": "max", "min_value": 4.0, "text": "throw: %.1f m", "color": C_BLUE},
	{"id": "showman", "name": "One-Man Circus", "joke": "The client ordered a move, not a show.",
			"stat": "stunts", "dir": "max", "min_value": 6.0, "text": "stunts: %d", "color": C_PINK},
	{"id": "call_center", "name": "Call Center", "joke": "Hello? Yes, we'll take it. Take what?",
			"stat": "calls", "dir": "max", "min_value": 2.0, "text": "calls handled: %d", "color": C_PINK},
	{"id": "solo_carry", "name": "I'll Carry It Myself", "joke": "Friends are for the weak.",
			"stat": "kg_solo", "dir": "max", "min_value": 40.0, "text": "%.0f kg solo", "color": C_GREEN},
	{"id": "unemployed", "name": "Unemployed by Choice", "joke": "Moral support counts too.",
			"stat": "delivered", "dir": "min", "min_value": 0.0, "text": "items delivered: %d",
			"color": C_PINK, "min_players": 2, "weight": 1.2},
	{"id": "stowaway", "name": "Stowaway", "joke": "Ticket? What ticket?",
			"stat": "passenger_time", "dir": "max", "min_value": 30.0, "text": "%d s hanging on",
			"color": C_YELLOW},
	{"id": "shift_boss", "name": "Shift Manager Behind the Wheel", "joke": "I don't carry. I drive.",
			"stat": "driver_time", "dir": "max", "min_value": 60.0, "text": "%d s behind the wheel",
			"color": C_ORANGE},
	{"id": "architect", "name": "Interior Designer", "joke": "Feng shui, at 40% of the property's value.",
			"stat": "placed", "dir": "max", "min_value": 3.0, "text": "perfectly placed: %d",
			"color": C_GREEN},
	{"id": "sprinter", "name": "Sprinter on Sick Leave", "joke": "Same speed as in bed.",
			"stat": "sprint_dist", "dir": "max", "min_value": 300.0, "text": "%.0f m of sprinting", "color": C_BLUE},
	{"id": "ninja", "name": "Bargain Bin Ninja", "joke": "Suspiciously competent.",
			"stat": "ninja", "dir": "max", "min_value": 1.0, "text": "0 falls, 0 damage", "color": C_GREEN,
			"weight": 1.5},
	{"id": "drift_king", "name": "Drift King of the Cul-de-Sac", "joke": "The fridge in the back felt every corner.",
			"stat": "drift_time", "dir": "max", "min_value": 2.0, "text": "%.1f s sideways on the handbrake",
			"color": C_PINK},
	{"id": "vintage", "name": "Furniture With a Past", "joke": "It's vintage now.",
			"stat": "destroyed", "dir": "max", "min_value": 1.0, "text": "in splinters: %d", "color": C_RED,
			"weight": 1.4},
	# TODO (system przechodniów - robi go kolega): gdy przechodnie będą potrącani, wystarczy w miejscu
	# potrącenia (host) dopisać AwardTracker.server_add(winowajca, "pedestrians_hit", 1) i odkomentować:
	# {"id": "bowling", "name": "Kręgle Na Chodniku", "joke": "Strike! Ubezpieczyciel nie klaszcze.",
	# 		"stat": "pedestrians_hit", "dir": "max", "min_value": 1.0, "text": "przechodnie: %d", "color": C_RED},
]

## Dla gracza, który nic nie zdobył.
const CONSOLATION: Dictionary = {"id": "present", "name": "Consolation Prize: Was Present",
		"joke": "Signed the attendance sheet.", "stat": "", "text": "", "color": Color("b5aac8")}

## Nagrody zespołowe (jedna linia pod kartami). "check" sprawdza AwardTracker._team_check.
const TEAM_AWARDS: Array[Dictionary] = [
	{"id": "punctual", "name": "Fashionably Late", "joke": "Booked for two o'clock. Two o'clock tomorrow.",
			"check": "late"},
	{"id": "dream_team", "name": "Dream Team", "joke": "The client cried. Tears of joy.",
			"check": "no_damage"},
	{"id": "renovation", "name": "Demolition Crew", "joke": "This one's coming out of our pockets.",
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
