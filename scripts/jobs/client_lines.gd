class_name ClientLines
extends RefCounted
## Co mówi klient w mieszkaniu (JobClient - dymek nad głową). Kwestie wspólne (COMMON) i według
## charakteru (BY_TRAIT - mają pierwszeństwo). {item} = nazwa rzeczy (małymi literami).
## voice() dokleja czasem zwrot w stylu klienta: ziomek (slang z rapu) albo kark (grypsera).

const COMMON: Dictionary = {
	"greet": ["No, jesteście wreszcie.", "Dzień dobry, wszystko jest w środku.", "Siema. To bierzcie się do roboty."],
	"late": ["Czas minął, a wy dalej się guzdracie!", "Miało być na czas! Na CZAS!", "Po czasie, panowie. Liczę."],
	"idle": ["Uważajcie na schody.", "Tylko nie porysujcie podłogi.", "Ja tu postoję, nie przeszkadzam.",
			"To wszystko moje, jakby co.", "Ile wam to jeszcze zajmie?"],
	"angry_idle": ["Już nigdy więcej waszej firmy.", "Wystawię wam taką opinię, że popamiętacie.",
			"Ja pierdolę, co za ekipa.", "Dzwonię do konkurencji. Serio."],
	"happy_idle": ["Ale fachowcy!", "No, z wami to przyjemność.", "Polecę was szwagrowi."],
	"knocked": ["Co wy odpierdalacie?!", "Mnie też chcecie wynieść?!", "Ała! Patrz, jak leziesz!",
			"Zapłacicie mi za kręgosłup!"],
	"shoved": ["Nie pchaj się!", "Spokojnie, kurwa, nie przepychaj!", "Ej, ej, ja tu stoję!"],
	"stolen": ["Złodziej! Zwinął: {item}! A wy co, spaliście?!", "Kradną mi rzeczy! {item}! Pilnować trzeba było!"],
	"damage_small": ["Ej, ostrożnie!", "Delikatnie z tym!", "To nie worek z kartoflami!", "Uważaj, to {item}!"],
	"damage_big": ["Ej! To jest {item}, nie piłka!", "Kurwa! {item}!", "{item}! Nieeee!",
			"Rachunek za: {item}. Dostaniecie pocztą."],
	"placed": ["O, ładnie stoi.", "No, tak może być.", "Tu dobrze. Dokładnie tu."],
	"taxi": ["Dobra, jadę już na nowe. Widzimy się na miejscu!", "Biorę taksówkę, czekam w nowym mieszkaniu."],
	"arrive": ["Jestem! To gdzie moje rzeczy?", "No to pokażcie, co przywieźliście."],
	"cut": ["Uważaj na framugę!", "Pokaż, jak to niesiesz!", "Nie tędy! ...Dobra, tędy."],
	"nag": ["Co tak stoicie? Płacę od godziny!", "Szybciej, szybciej!", "Ja bym to już trzy razy przeniósł!"],
	"help_take": ["Biorę to!", "Ja to wyniosę, spoko.", "Raz, dwa, hop!"],
	"help_done": ["Postawiłem przed domem!", "Proszę bardzo, jedno mniej.", "Pomagam, jak mogę!"],
	"help_oops": ["Ups... to chyba nic mu nie jest.", "Wyślizgnęło się. Samo.", "O kurwa. Nie widzieliście tego."],
	"emote_pee": ["Ty kurwa, sikasz mi pod domem?!", "Toaleta jest w środku, zwierzaku!", "Na moje tuje?!"],
	"emote_fart": ["Fuj, kto to był?!", "Okna otwórzcie, ja pierdolę.", "Coś tu zdechło?"],
	"emote_nap": ["Spać to w domu!", "Płacę za drzemkę?!", "Wstawaj, śpiąca królewno!"],
	"emote_beer": ["Pijecie w robocie?!", "Browar? Teraz?!", "Najpierw meble, potem piwo!"],
	"emote_smoke": ["Nie palić mi tu!", "Szlug w trakcie roboty?", "Śmierdzi mi tu fajkami!"],
	"emote_boss": ["Kierownik się znalazł.", "Ty nie pokazuj, tylko noś!"],
	"emote_nose": ["Fuj, nie dłub mi tu!", "Tymi palcami będziesz nosił moje rzeczy?"],
	"emote_cash_ok": ["Bez faktury? No, można pogadać.", "Gotówką? Lubię to."],
	"emote_beer_ok": ["O, browarek! Dajcie jednego!", "Piwko? Szanuję."],
	"emote_smoke_ok": ["Zapalisz? Dobra, ja też.", "Luz, palcie."],
	"emote_nap_ok": ["Odpocznij, odpocznij.", "Też bym się zdrzemnął."],
	"emote_fart_ok": ["Hehe, mocne!", "Ha! Dziesięć na dziesięć."],
}

const BY_TRAIT: Dictionary = {
	"nerwus": {
		"greet": ["Nareszcie! Miało być pół godziny temu!", "Dobra, szybko, szybko, nie mam całego dnia!",
				"Jesteście? To czemu jeszcze nic nie niesiecie?!"],
		"idle": ["Szybciej!", "No dalej, dalej!", "Uważaj na róg! Na RÓG!", "Ja to bym już dawno skończył.",
				"Tędy! Nie, tamtędy!", "Ile jeszcze?!"],
		"shoved": ["Ty mnie nie popychaj!", "Co, bić się chcesz?!"],
		"damage_small": ["Kurwa, uważaj!", "Widziałem to! WIDZIAŁEM!", "Rysa! Jest rysa!"],
		"placed": ["No, wreszcie.", "Może być. Dalej, dalej!"],
		"arrive": ["Jestem! I dlaczego jeszcze nie skończyliście?!"],
	},
	"wyluz": {
		"greet": ["Siema panowie. Bierzcie, co trzeba, ja się nie spieszę.", "Spoko, róbcie swoje. Luz."],
		"idle": ["Spoko, spoko.", "Ja tu tylko mieszkam.", "Bierzcie, bierzcie.", "Pogoda dziś petarda.",
				"Tak, mamo, przeprowadzam się. Tak, jadłem.", "Gdzieś tu miałem zapalniczkę..."],
		"late": ["Trochę już po czasie, ale luz... chyba."],
		"damage_small": ["Ups. Dobra, nic się nie stało.", "E tam, i tak było stare."],
		"damage_big": ["O, {item}... no trudno. Chyba.", "Kurde, {item}. No ale cóż."],
		"knocked": ["Ej, spokojnie, chłopaki...", "Ała. No dobra, żyję."],
		"angry_idle": ["No, tego to się nie spodziewałem.", "Słuchajcie... to już przesada."],
	},
	"pedant": {
		"greet": ["Dzień dobry. Wszystko jest opisane i ponumerowane. Proszę uważać na rogi.",
				"Witam. Mam listę. Będę odhaczał."],
		"idle": ["Ten karton stroną z napisem do góry.", "Proszę nie dotykać ścian.", "Nóżki od stołu osobno, proszę.",
				"Czy to jest karton numer siedem?", "Odhaczam. Zgadza się.", "Rogi! Proszę pilnować rogów."],
		"damage_small": ["Tu jest rysa. Widzę ją. Zapisuję.", "Obicie: {item}. Zanotowane.",
				"Proszę spojrzeć: uszczerbek. Tu."],
		"damage_big": ["{item}! To było w idealnym stanie! IDEALNYM!", "Mam zdjęcia z przed. Porównam."],
		"placed": ["Krzywo o dwa centymetry. Ale ujdzie.", "Idealnie. Tak ma być.", "Zgodnie z planem. Odhaczam."],
	},
	"gadula": {
		"greet": ["O, przeprowadzkowcy! Opowiem wam, jak się tu wprowadzałem w dziewięćdziesiątym ósmym...",
				"Cześć, chłopaki! Kawy? Herbaty? Historii mojego życia?"],
		"idle": ["A wiedzieliście, że ta kanapa jest starsza ode mnie?", "Mój szwagier też ma busa. Ale zepsuty.",
				"Ja kiedyś pracowałem w przeprowadzkach. Trzy dni.", "Ta szafa jest po babci. Babcia była z niej dumna.",
				"Słuchajcie, a ile taki bus pali?", "Wiecie, co jest najgorsze w przeprowadzce? Sąsiedzi.",
				"Kiedyś tu był sklep. Potem drugi sklep. A teraz ja.", "Mam kota, ale gdzieś poszedł. Nie pakujcie go.",
				"A ty skąd jesteś? Bo ja mam kuzyna w Radomiu.", "I wtedy mówię do niej: Grażyna, to nie jest mój pies!",
				"Wy to macie fajną robotę. Ruch, świeże powietrze...", "Czekajcie, czekajcie, to wam opowiem..."],
		"damage_small": ["O, puknęło. Mi kiedyś tak spadła lodówka, wiecie?", "Nic nie szkodzi! Prawie nic."],
		"shoved": ["Hehe, sorki, zagapiłem się.", "Oj, przepraszam, gadam i gadam..."],
	},
	"sknera": {
		"greet": ["Tylko szybko, płacę za robotę, nie za oglądanie.", "Liczę czas. Od teraz."],
		"idle": ["Ile to jeszcze potrwa? Płacę za godzinę?", "Tylko nie zarysujcie, bo potrącę.",
				"Światło gaście za sobą, prąd kosztuje!", "Drzwi zamykać, ciepło ucieka!",
				"Ten karton był za dwa złote. Uważajcie.", "Paliwo wliczone w cenę, mam nadzieję?"],
		"damage_small": ["Potrącę wam!", "To kosztowało! Liczę!", "Każda rysa to złotówki, panowie."],
		"damage_big": ["Wiecie, ile kosztowało: {item}?! Potrącę wam!", "Rachunek za to dostaniecie. Z odsetkami."],
		"emote_beer": ["Piwo za moje pieniądze?!", "Za piwo nie płacę!"],
	},
	"pomocny": {
		"greet": ["Pomogę wam! Ja wezmę drobiazgi, wy bierzcie ciężkie.", "Dzień dobry! Też noszę, razem szybciej!"],
		"idle": ["Coś jeszcze wziąć?", "Mogę potrzymać drzwi!", "Ja to ogarnę, spoko.", "Razem raźniej!"],
		"damage_small": ["Oj, ostrożnie, chłopaki.", "Nic to, nic."],
	},
}

const VOCATIVE: Dictionary = {
	0: ["mordo", "ziom", "bracie", "byku", "yo", "ziomuś"],
	1: ["frajerze", "kierowniku", "łamago", "baranie", "kurwa", "cwaniaku"],
}


## Czasem dopisuje zwrot w stylu klienta ("Nie pchaj się, mordo!").
static func voice(line: String, variant: int, rng: RandomNumberGenerator) -> String:
	if line == "" or rng.randf() > 0.35:
		return _capital(line)
	var pool: Array = VOCATIVE.get(clampi(variant, 0, 1), [])
	if pool.is_empty():
		return _capital(line)
	var w: String = pool[rng.randi_range(0, pool.size() - 1)]
	var end: String = line.right(1)
	if end in ["!", "?", "."]:
		var core: String = line.left(line.length() - 1)
		while core.ends_with("!") or core.ends_with("?") or core.ends_with("."):
			end = core.right(1) + end
			core = core.left(core.length() - 1)
		if core.ends_with("..."):
			return _capital(line)
		return _capital("%s, %s%s" % [core, w, end])
	return _capital("%s, %s" % [line, w])


static func _capital(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1) if s != "" else s
