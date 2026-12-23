class_name ClientLines
extends RefCounted
## Co mówi klient w mieszkaniu (JobClient - dymek nad głową). Kwestie wspólne (COMMON), według
## charakteru (BY_TRAIT) i według wyglądu (BY_VOICE: ziomek - osiedle i rap, kark - grypsera,
## babcia - PRL, kolejki i "za moich czasów", grubas - kanapa, piwko, grill i wieczne zmęczenie,
## nerd - komputery, gry, figurki, arkusze kalkulacyjne i mama, Tonya - z Los Angeles, salon paznokci,
## mąż Zbyszek, bluzga po polsku i po angielsku). Kobiety (is_female) mówią wspólne kwestie w formie
## żeńskiej (feminine).
## {item} = nazwa rzeczy (małymi literami). Kwestia w BY_VOICE może być tablicą albo słownikiem
## nastrojów {"nice" / "mid" / "angry": [...]} - zadowolony kark mówi "mordeczko", wkurzony
## dopiero zaczyna bluzgać. voice() dokleja czasem zwrot - też zależnie od nastroju.
## STORIES: dłuższe opowieści (kilka dymków po kolei) - kark z pierdla, ziomek z osiedla, gaduła o
## wszystkim, babcia - PRL i świętej pamięci Zdzisiu, grubas - grill, szwagier i dieta od poniedziałku,
## nerd - maratony gier, figurki i program do szukania dziewczyny, Tonya - autobus w LA, Zbyszek i pierogi.
## Opowiada tylko w niezłym humorze.

## Wygląd klienta (Pedestrian.VARIANTS): ziomek, kark, babcia, grubas, nerd, Tonya.
const BABCIA: int = 2
const GRUBAS: int = 3
const NERD: int = 4
const TONYA: int = 5
const VOICES: int = 6


## Kobieta - wspólne kwestie i opinie w formie żeńskiej.
static func is_female(variant: int) -> bool:
	return variant == BABCIA or variant == TONYA

## Progi nastroju dla zwrotów i kwestii BY_VOICE.
const NICE_FROM: float = 55.0
const MID_FROM: float = 35.0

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
	"caught": ["Ej! Co ty chowasz do kieszeni?! Oddawaj!", "Złodziej! W moim własnym domu!",
			"Łapy przy sobie! To moje pieniądze!", "Na złodziejstwie! Teraz wszystko przeliczę, co do grosza!"],
	"saw_loot": ["Ej, a {item} to dokąd? To zostaje!", "{item} nie jedzie, odłóż to!",
			"Halo! {item} to moje, nie do busa!"],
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
	"emote_wave_ok": ["No cześć, cześć.", "Dzień dobry, panowie."],
	"emote_dance": ["Tańczyć to na weselu, a nie u mnie!", "Meble same się nie wyniosą!"],
	"emote_dance_ok": ["Ha! Dajesz, dajesz!", "O, disco! Ruszajcie się, ruszajcie!"],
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
		"caught": ["ZŁODZIEJ! WSZYSTKO WIDAĆ! WSZYSTKO!", "Kurwa, ręce na stół! Już!"],
		"saw_loot": ["A to gdzie?! {item} zostaje! Odłóż, szybko!"],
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
		"caught": ["Ej... stary... serio? Kasę mi zwijasz?", "No nie, chłopaki, tego to się nie robi."],
		"saw_loot": ["Eee, {item} to chyba zostaje, nie?"],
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
		"caught": ["Zapisuję: data, godzina, kieszeń. I pana nazwisko.", "Kradzież. W protokole. Wszystko przeliczę."],
		"saw_loot": ["{item} nie figuruje na liście przewozowej. Proszę odłożyć."],
	},
	"gadula": {
		"greet": ["O, przeprowadzkowcy! Opowiem wam, jak się tu wprowadzałem w dziewięćdziesiątym ósmym...",
				"Cześć, chłopaki! Kawy? Herbaty? Historii mojego życia?"],
		"idle": ["A wiedzieliście, że ta kanapa jest starsza ode mnie?", "Mój szwagier też ma busa. Ale zepsuty.",
				"Ja kiedyś pracowałem w przeprowadzkach. Trzy dni.", "Ta szafa jest po babci. Babcia była z niej dumna.",
				"Słuchajcie, a ile taki bus pali?", "Wiecie, co jest najgorsze w przeprowadzce? Sąsiedzi.",
				"Kiedyś tu był sklep. Potem drugi sklep. A teraz ja.", "Mam kota, ale gdzieś poszedł. Nie pakujcie go.",
				"A ty skąd jesteś? Bo ja mam kuzyna w Radomiu.", "I wtedy mówię do niej: Grażyna, to nie jest mój pies!",
				"Wy to macie fajną robotę. Ruch, świeże powietrze..."],
		"damage_small": ["O, puknęło. Mi kiedyś tak spadła lodówka, wiecie?", "Nic nie szkodzi! Prawie nic."],
		"shoved": ["Hehe, sorki, zagapiłem się.", "Oj, przepraszam, gadam i gadam..."],
		"caught": ["Ej! Ja wam tyle opowiadam, a wy mi tu kieszenie napychacie?!"],
		"saw_loot": ["O, {item}! To akurat zostaje. Ale wiecie, skąd to mam? Długa historia..."],
	},
	"sknera": {
		"greet": ["Tylko szybko, płacę za robotę, nie za oglądanie.", "Liczę czas. Od teraz."],
		"idle": ["Ile to jeszcze potrwa? Płacę za godzinę?", "Tylko nie zarysujcie, bo potrącę.",
				"Światło gaście za sobą, prąd kosztuje!", "Drzwi zamykać, ciepło ucieka!",
				"Ten karton był za dwa złote. Uważajcie.", "Paliwo wliczone w cenę, mam nadzieję?"],
		"damage_small": ["Potrącę wam!", "To kosztowało! Liczę!", "Każda rysa to złotówki, panowie."],
		"damage_big": ["Wiecie, ile kosztowało: {item}?! Potrącę wam!", "Rachunek za to dostaniecie. Z odsetkami."],
		"emote_beer": ["Piwo za moje pieniądze?!", "Za piwo nie płacę!"],
		"caught": ["Moje pieniądze! Liczone rano, co do grosza!", "Złodziej! Potrącę! Wszystko potrącę!"],
		"saw_loot": ["{item} zostaje! Wiem, ile kosztowało, i wiem, gdzie leżało!"],
	},
	"pomocny": {
		"greet": ["Pomogę wam! Ja wezmę drobiazgi, wy bierzcie ciężkie.", "Dzień dobry! Też noszę, razem szybciej!"],
		"idle": ["Coś jeszcze wziąć?", "Mogę potrzymać drzwi!", "Ja to ogarnę, spoko.", "Razem raźniej!"],
		"damage_small": ["Oj, ostrożnie, chłopaki.", "Nic to, nic."],
		"caught": ["Ja wam pomagam, a wy mnie okradacie?!"],
		"saw_loot": ["O, {item}! To akurat sam wezmę, zostawcie."],
	},
}

## Zwroty do graczy: [wygląd][nastrój].
const VOCATIVE: Dictionary = {
	0: {
		"nice": ["mordo", "ziomuś", "bracie", "byku", "mordeczko", "ziomeczku"],
		"mid": ["ziom", "stary", "kolego", "typie"],
		"angry": ["typie", "pajacu", "kurwa", "ziomal", "geniuszu"],
	},
	1: {
		"nice": ["mordeczko", "szefuniu", "byczku", "kolego", "brachu", "kierowniku", "misiu"],
		"mid": ["kolego", "kierowniku", "panie kolego", "synek"],
		"angry": ["frajerze", "łamago", "baranie", "kurwa", "cwaniaku", "leszczu", "pajacu", "cieciu"],
	},
	2: {
		"nice": ["złociutki", "synku", "kochaniutki", "dziecko", "słoneczko", "złote dziecko"],
		"mid": ["młody człowieku", "synku", "kawalerze", "proszę pana"],
		"angry": ["łobuzie", "chuliganie", "gamoniu", "ofermo", "łachudro", "nicponiu", "bandyto", "matole"],
	},
	3: {
		"nice": ["szefie", "kierowniku", "młody", "przyjacielu", "panie kochany", "mistrzu"],
		"mid": ["panie", "kolego", "młody", "kierowniku"],
		"angry": ["baranie", "łajzo", "ćwoku", "pajacu", "debilu", "kurwa", "patafianie", "matołku"],
	},
	4: {
		"nice": ["drużyno", "mistrzu", "panowie", "kolego", "bohaterowie", "szanowni"],
		"mid": ["proszę pana", "kolego", "panowie", "szanowny kolego"],
		"angry": ["noobie", "debilu", "amatorze", "lamusie", "baranie", "kurwa", "kretynie", "trollu"],
	},
	5: {
		"nice": ["kochanie", "skarbie", "słoneczko", "kochani", "baby", "sweetie"],
		"mid": ["kolego", "mister", "proszę pana", "kochanie"],
		"angry": ["motherfucker", "baranie", "dupku", "kurwa", "idioto", "matole", "sukinsynu", "fiucie"],
	},
}

## Szansa na doklejenie zwrotu (wkurzony zwraca się "per frajerze" dużo częściej).
const VOCATIVE_CHANCE: Dictionary = {"nice": 0.3, "mid": 0.22, "angry": 0.55}

const BY_VOICE: Dictionary = {
	0: {  # ziomek
		"greet": {
			"nice": ["Siema, mordo! Wjeżdżajcie, wszystko czeka.", "Elo, ziomuś! Rzeczy w środku, ja ogarniam resztę."],
		},
		"idle": {
			"nice": ["Spoko tempo, mordo.", "Leci jakiś bit w busie?", "Dobra robota, szacun.",
					"Jakby co, w lodówce jest woda. I coś mocniejszego.", "Ostrożnie, ziomuś, to pamiątka po dziadku."],
			"mid": ["No dawaj, dawaj.", "Ej, nie ma co stać.", "To samo się nie wyniesie.", "Dobra, ale bez kombinowania.",
					"Ej, ostrożnie z rogami.", "Długo jeszcze, czy jak?", "Ja tam nic nie mówię. Ale patrzę."],
		},
		"happy_idle": ["Szacun, mordo, totalny.", "Polecę was na całym osiedlu.", "Takiej ekipy to dawno nie widziałem."],
		"angry_idle": ["Typie, serio? Ogarnij się.", "Kurwa, ziom, pół mieszkania mi rozjebałeś.",
				"Nagram o was dissa. Słowo.", "Co to ma być, cyrk na kółkach?"],
		"shoved": {
			"nice": ["Ej, mordo, spokojnie, ja tu stoję.", "Luz, ziomuś, przejdę."],
			"angry": ["Nie pchaj się, typie!", "Jeszcze raz i się policzymy!"],
		},
		"damage_small": {
			"nice": ["Ej, delikatnie, mordo.", "Spokojnie, ziom, to nie jest worek treningowy."],
			"angry": ["Kurwa, znowu?!", "Ty to specjalnie robisz, typie?!"],
		},
		"knocked": ["Ja pierdolę, typie, co ty?!", "Ała, kurwa! Patrz, gdzie leziesz!"],
		"caught": ["Typie, łapy przy sobie! To mój hajs!", "Ziom, serio? Zajumać mi z chaty?! Kurwa!"],
		"saw_loot": ["Ej, mordo, {item} zostaje u mnie, kumasz?"],
	},
	1: {  # kark
		"greet": {
			"nice": ["Siema, mordeczko! Wchodźcie, wszystko czeka.", "Szefuniu, dobrze, że jesteście. Wszystko spakowane... prawie.",
					"Elo, panowie. Rzeczy w środku, ja pilnuję."],
		},
		"idle": {
			"nice": ["Spokojnie, mordeczko, nikt nie goni.", "Dobrze wam idzie, byczku.", "Jakby co, mam zimną wodę w lodówce.",
					"Szanuję robotę rękami. Sam kiedyś szyłem worki. Musiałem.", "Ostrożnie z tym, szefuniu, to pamiątka.",
					"Nie spieszcie się, ja mam czas. Kiedyś miałem go aż za dużo."],
			"mid": ["No, dalej, dalej, bo czas leci.", "Ej, nie ociągać się tam.", "Patrzę na was. Cały czas patrzę.",
					"Tylko bez numerów, dobra?", "Spokojnie z tym, to nie jest towar z przemytu.", "Coś wolno idzie ta robota.",
					"Ja tu stoję i liczę. Każdą rzecz."],
		},
		"happy_idle": ["Szacun, mordeczko. Szacun.", "Takich fachowców to ja bym na celę chciał.",
				"Jak ktoś wam będzie podskakiwał, dajcie znać. Załatwię.", "Porządna robota. Jak w zegarku."],
		"angry_idle": ["Słuchaj, frajerze, ja za mniejsze rzeczy siedziałem.", "Jeszcze raz coś stłuczesz, to cię zapakuję zamiast szafy.",
				"Kurwa, pod celą by was już dawno ustawili.", "Znam ludzi, co znają ludzi. Kumasz, baranie?",
				"Ja pierdolę, uważaj, bo się zdenerwuję. Naprawdę.", "Ostatni klawisz, co mnie tak wkurwił, poprosił o przeniesienie."],
		"late": {
			"nice": ["Spoko, szefuniu, trochę po czasie, ale nie płaczę."],
			"angry": ["Czas minął, frajerzy. Ja liczę, wy płacicie.", "Po czasie, kurwa. Zapamiętam."],
		},
		"shoved": {
			"nice": ["Ej, mordeczko, spokojnie z łokciami.", "Luz, byczku, zejdę ci z drogi."],
			"mid": ["Ty, nie pchaj się tak.", "Kolego, bo się zdenerwuję."],
			"angry": ["Ty mnie, kurwa, nie popychaj!", "Popchnij mnie jeszcze raz, frajerze. No, dawaj."],
		},
		"damage_small": {
			"nice": ["Ej, ej, delikatnie, mordeczko.", "Spokojnie, byczku, to nie jest kontener."],
			"angry": ["Kurwa, uważaj, łamago!", "Jeszcze raz i się policzymy.", "Ty to masz łapy jak klawisz na kipiszu."],
		},
		"damage_big": {
			"mid": ["{item}! No ja pierdolę...", "Kurwa, {item}... Policzymy się."],
			"angry": ["{item}! Ty wiesz, ile to było warte, frajerze?!", "{item}! Za to się kiedyś siedziało!"],
		},
		"knocked": ["Ty, kurwa, wiesz, z kim zadzierasz?!", "Mnie się nie przewraca, frajerze!",
				"Ostatni, co mnie przewrócił, do dziś chodzi bokiem!"],
		"stolen": ["Złodziej! Zwinął: {item}! Na mojej dzielnicy?!", "Kurwa, kradną mi! {item}! Zapamiętam mordę."],
		"caught": ["Na kradzieży cię mam, frajerze! U mnie się nie jumie!", "Kieszenie wywracaj. Już. Pod celą za to się płaci."],
		"saw_loot": ["{item} odłóż, kolego. Grzecznie proszę. Na razie."],
		"emote_beer_ok": ["O, browarek! Na wolności smakuje najlepiej.", "Piwko? Szanuję, mordeczko."],
		"emote_smoke_ok": ["Zapal, zapal. Pod celą to szlugi były walutą.", "Dawaj jednego, oddam z odsetkami."],
	},
	2: {  # babcia
		"greet": {
			"nice": ["Dzień dobry, złociutcy! Wejdźcie, wejdźcie, herbatka już stoi.",
					"O, są moi chłopcy! Wszystko spakowane, tylko uważajcie na kryształy.",
					"Szczęść Boże! Ja już od szóstej na was czekam."],
			"mid": ["No, nareszcie. Proszę wchodzić, butów nie zdejmować, i tak brudno."],
		},
		"idle": {
			"nice": ["Może kanapeczkę? Zrobiłam z pasztetem.", "Ostrożnie z tym, synku, to jeszcze po mamusi.",
					"Ale silni chłopcy. Mój Zdzisiu też taki był. Do pięćdziesiątki.",
					"Tylko się nie przemęczajcie, bo przepuklina to nie żarty.",
					"Jedzcie, jedzcie, bo jesteście chudzi jak patyki.",
					"Dałabym wam po cukierku, ale mam tylko krówki z dziewięćdziesiątego.",
					"Na tamtym kartonie jest napisane: SZKŁO. Wielkimi literami pisałam.",
					"Ubierzcie się cieplej, bo wieje. Nerki trzeba szanować."],
			"mid": ["No, rusz się, rusz, dziecko.", "Ja w waszym wieku to na trzy etaty robiłam.",
					"Ostrożnie z rogami, ściany świeżo malowane. W dwa tysiące trzecim.",
					"Szybciej by poszło, jakbyście mniej gadali.", "Tylko mi nie trzaskać drzwiami!",
					"Ja tu stoję i patrzę. Okulary mam nowe, wszystko widzę.",
					"Za moich czasów to się nosiło po dwa naraz. I się nie narzekało."],
		},
		"happy_idle": ["Złote dzieci, po prostu złote.", "Na święta to was zaproszę, słowo daję.",
				"Takich wnuków to bym chciała. Moje tylko w telefonach siedzą.",
				"Powiem na ławce pod blokiem, że porządna firma."],
		"angry_idle": ["Chuligani! Za Gierka by was wsadzili!", "Do jasnej anielki, co to za ekipa!",
				"Dzwonię do syna. On jest w zarządzie wspólnoty!",
				"Psiakrew, ja to sama szybciej przeniosę. Na wózku na zakupy.",
				"Cholera jasna, ciśnienie mi skacze przez was!",
				"Jeszcze raz coś stłuczecie, to dostaniecie laską. Słowo daję.",
				"Całe osiedle się dowie. Na ławce wszystko się mówi."],
		"late": {
			"nice": ["Trochę po czasie, ale nic to, ja i tak nigdzie nie idę."],
			"angry": ["Spóźnieni! Jak autobus do przychodni!", "Czas minął, łobuzy. Wszystko zapisuję w zeszycie."],
		},
		"shoved": {
			"nice": ["Ojej, ostrożnie, synku, ja już nie taka szybka.", "Przepraszam, przepraszam, już się przesuwam."],
			"mid": ["Nie pchaj się, młody człowieku!", "Starszą kobietę popychać?!"],
			"angry": ["Jeszcze raz popchniesz, to laską przyłożę!", "Chuliganie! Mam biodro po operacji!"],
		},
		"damage_small": {
			"nice": ["Ojej, delikatnie, złociutki.", "Ostrożnie, to po mamusi!"],
			"mid": ["No uważaj, cholera!", "Delikatniej, młody człowieku, to nie kartofle!"],
			"angry": ["Psiakrew, znowu?!", "Ty łobuzie, ty to specjalnie!"],
		},
		"damage_big": {
			"mid": ["{item}! Jezus Maria!", "{item}! A niech to szlag!"],
			"angry": ["{item}! To było z wiana, ty bandyto!", "{item}! Kurwa mać, przepraszam, ale kurwa mać!"],
		},
		"knocked": ["Jezus Maria, moje biodro!", "Starszą kobietę przewracać?! Bandyci!",
				"Ratunku! Napad! Dzwońcie po milicję!", "Laskę mi podajcie, łobuzy!"],
		"stolen": ["Złodziej! Ukradł mi: {item}! Za moich czasów milicja by go złapała!",
				"Ratunku! {item}! Łapcie go, gamonie!"],
		"caught": ["Złodziej! Na emeryturę mi się dobierasz, łobuzie?!", "Jezus Maria, okradają mnie! Widziałam wszystko!"],
		"saw_loot": ["A {item} to dokąd? To zostaje u mnie, synku!"],
		"placed": {
			"nice": ["O, pięknie stoi. Jak u mamusi.", "Tu dobrze, tu dobrze. Złote rączki."],
			"mid": ["Może być. Serwetkę potem położę."],
		},
		"arrive": ["Już jestem! Taksówkarz jechał jak wariat. To gdzie moje rzeczy?", "Jestem, jestem. Gdzie mój telewizor?"],
		"taxi": ["Jadę już taksówką na nowe. Tylko mi nic nie stłuczcie!",
				"Zamówiłam taksówkę. Na nowym mieszkaniu zrobię herbatkę."],
		"nag": ["No, dalej, dalej, ja tu nie młodnieję!", "Szybciej, dziecko, mam serial o czwartej!"],
		"cut": ["Uważaj na framugę! Na framugę!", "Nie tędy! Tamtędy! Ech, ta młodzież..."],
		"help_take": ["Ja to wezmę, jeszcze mam krzepę!", "Daj, daj, babcia pomoże."],
		"help_done": ["Postawiłam przed domem! Nie jestem jeszcze do niczego!", "Proszę bardzo. Jedno mniej."],
		"help_oops": ["Ojej... wypadło mi. Ręce już nie te.", "Psiakrew, wyślizgnęło się. To przez reumatyzm."],
		"emote_pee": ["Jezus Maria, w moje pelargonie?!", "Toaleta jest w środku, ty świntuchu!"],
		"emote_fart": ["Fuj! Kto to? Przyznać się!", "Okna otwierać, bo się uduszę!"],
		"emote_nap": ["Spać to w domu, nie u starszej pani!", "Wstawaj, śpiochu, nie płacę za drzemki!"],
		"emote_beer": ["Piwo w pracy?! Za moich czasów by wylecieli!", "Najpierw robota, potem piwo, łobuzy!"],
		"emote_smoke": ["Nie palić mi tu! Firanki przesiąkną!", "Papierosy! Mój Zdzisiu też palił. I gdzie on teraz jest?"],
		"emote_boss": ["Kierownik się znalazł. Ty nie pokazuj, tylko noś, synku."],
		"emote_nose": ["Nie dłub w nosie, dziecko! Chusteczkę ci dam."],
		"emote_cash_ok": ["Bez rachunku? No dobrze, ja też nie lubię skarbówki.", "Gotóweczką. Mam odłożone w skarpecie."],
		"emote_beer_ok": ["Piwko? No dobrze, dajcie jedno, tylko nie mówcie wnukom.", "Ja to wolę nalewkę, ale może być."],
		"emote_smoke_ok": ["Palcie, palcie, byle nie przy kwiatkach."],
		"emote_nap_ok": ["Prześpij się, prześpij, złociutki. Kocyk dać?"],
		"emote_fart_ok": ["Hihi! Jak mój Zdzisiu po grochówce."],
	},
	3: {  # grubas - kanapa, piwko, grill, Grażyna i wieczne zmęczenie
		"greet": {
			"nice": ["No siema, panowie! Wchodźcie, tylko po kapciach nie deptać.",
					"O, są! Dobra, wy nosicie, ja nadzoruję. Z kanapy.",
					"Dzień dobry, szefie. Wszystko spakowane. No, prawie. No, nic nie jest spakowane."],
			"mid": ["No, jesteście. Ja się nie ruszam, kręgosłup mam od wczoraj.",
					"Wchodźcie. Kanapę bierzcie na końcu, bo na niej leżę."],
		},
		"idle": {
			"nice": ["W lodówce jest piwko, ale to moje. Wasze kupcie se.", "Spokojnie, panowie, ja się nigdzie nie spieszę. Nigdy.",
					"Ten telewizor ostrożnie, w niedzielę jest mecz.", "Zjadłbym coś. Zamawiamy kebaba? Wy stawiacie.",
					"Patrzę na was i aż się zmęczyłem.", "Pilot! Kurwa, gdzie jest pilot? A, w kieszeni. Dobra.",
					"Od poniedziałku dieta. Ale nie od tego.", "Ostrożnie z grillem, on jest ważniejszy niż żona.",
					"Jakbyście znaleźli chipsy za kanapą, to są moje."],
			"mid": ["No, ruszać się, ruszać. Ja bym to szybciej... no dobra, nie bym.", "Ile to jeszcze? Mecz za godzinę.",
					"Tylko mi nie trzaskać drzwiami, sąsiad z dołu jest przewrażliwiony.",
					"Nie stójcie tak, bo sam się męczę, jak na was patrzę.",
					"Ej, ten karton z puszkami ostrożnie. To są pełne.", "Ja tu postoję. Albo posiedzę. Posiedzę."],
		},
		"happy_idle": ["Szacun, panowie. Jak Lewandowski, tylko z kanapą.", "Dobra ekipa. Zapraszam na grilla w sobotę.",
				"Złote chłopaki. Piwko się należy. Moje. Jedno.", "Tak to można się przeprowadzać. Nawet się nie spociłem."],
		"angry_idle": ["Ja pierdolę, co za pajace. Grażyna miała rację, trzeba było szwagra wołać.",
				"Kurwa mać, ciśnienie mi skacze. A ja mam nadciśnienie, panie!",
				"Weźcie się ogarnijcie, bo zejdę na zawał. Serio, lekarz mówił.",
				"Za takie pieniądze to ja bym sam przeniósł. No, może nie sam. Ale bym zadzwonił do kogoś lepszego.",
				"Co to za firma? Ja się więcej narobię, patrząc na was, niż wy przy tym noszeniu."],
		"late": {
			"nice": ["Trochę po czasie, ale luz. Ja też wszędzie się spóźniam."],
			"angry": ["Czas minął, a ja tu stoję i chudnę z nerwów!", "Po czasie, kurwa! Mecz już się zaczął!"],
		},
		"shoved": {
			"nice": ["Ej, spokojnie, ja tu mam swoją masę.", "Hola, hola, nie pchaj, ja się wolno rozpędzam."],
			"mid": ["Nie pchaj się, bo cię przygniotę.", "Ej, jak się przewrócę, to sam nie wstanę!"],
			"angry": ["Popchnij mnie jeszcze raz, to usiądę na tobie!", "Ty mnie nie popychaj, baranie, bo się nie podniesiesz!"],
		},
		"damage_small": {
			"nice": ["Ej, delikatnie, to nie jest kebab, żeby to zgniatać.", "Spokojnie, mistrzu, ostrożnie z tym."],
			"mid": ["No kurwa, uważaj!", "Delikatnie, to kosztowało! Chyba."],
			"angry": ["Znowu?! Ja pierdolę!", "Ty to specjalnie robisz, ćwoku?!"],
		},
		"damage_big": {
			"mid": ["{item}! No kurwa mać...", "{item}! Grażyna mnie zabije!"],
			"angry": ["{item}! Ty wiesz, ile ja na to odkładałem?! Trzy wypłaty bez piwa!", "{item}! Za to płacicie wy, nie ja!"],
		},
		"knocked": ["Kurwa, mój kręgosłup! Kto mnie teraz podniesie?!", "Ała! Ja tu ważę swoje, pajacu, to boli podwójnie!",
				"Ratunku! Przewrócił mnie! A ja sam nie wstanę!", "Ty debilu, ja się teraz nie podniosę do wieczora!"],
		"stolen": ["Złodziej! Zawinął: {item}! A ja go nie dogonię, ja nie biegam od dziewięćdziesiątego ósmego!",
				"Kradną! {item}! Łapcie go, ja mam klapki!"],
		"caught": ["Ej! Kasa na kebaba! Oddawaj, złodzieju!", "Wszystko widziałem, a ja widzę dużo, bo nie wstaję z kanapy!"],
		"saw_loot": ["A {item} to gdzie? To zostaje, panie, odłóż."],
		"placed": {
			"nice": ["O, tu dobrze. Z kanapy będzie widać.", "Pięknie. Teraz tylko piwko i telewizor."],
			"mid": ["No, może być. Przesunę potem. Może."],
		},
		"arrive": ["Jestem! Taksówkarz chciał dopłatę za mnie, wyobrażacie sobie?", "Dojechałem. Gdzie kanapa? Muszę usiąść."],
		"taxi": ["Dobra, ja jadę taksówką, bo w busie się nie zmieszczę. Widzimy się na nowym!",
				"Zamówiłem taksówkę. Kombi. Na nowym czekam z piwkiem."],
		"nag": ["No dalej, dalej, mecz za pół godziny!", "Szybciej, bo zgłodnieję!",
				"Ruszajcie się, ja bym już dawno skończył. Jakbym się ruszał."],
		"cut": ["Uważaj na framugę! Ja się o nią obijam codziennie!", "Nie tędy, tam się nie zmieści! Ja się nie mieszczę!"],
		"help_take": ["Dobra, to ja wezmę... pilota.", "Daj, poniosę coś lekkiego. Bardzo lekkiego."],
		"help_done": ["Zaniosłem! Teraz muszę usiąść na pięć minut.", "Proszę. Mało mnie zawał nie trafił."],
		"help_oops": ["Wyślizgnęło się. Ręce mam tłuste od chipsów.", "O kurwa. Nie widzieliście tego. Grażyna też nie."],
		"emote_pee": ["Ty kurwa, sikasz mi pod grillem?!", "Kibel jest w środku, zwierzaku! Nawet ja tam trafiam!"],
		"emote_fart": ["Ej, to nie ja! Tym razem serio nie ja!", "Fuj! A mówią, że to ja śmierdzę po fasolce!"],
		"emote_nap": ["Spać to na kanapie, a kanapa jest moja!", "Ty śpisz, a ja płacę? To ja chcę tę robotę!"],
		"emote_beer": ["Pijecie moje piwo?! To z mojej lodówki?!", "Browar w robocie i nawet nie częstujesz?!"],
		"emote_smoke": ["Nie palić przy mnie, ja rzucam! Od trzech lat!", "Szlug? Teraz? Daj jednego. Nie, nie dawaj, rzucam."],
		"emote_boss": ["Kierownik się znalazł. Ja tu jestem kierownikiem. Od leżenia.", "Nie pokazuj, tylko noś!"],
		"emote_nose": ["Fuj, nie dłub! Tymi palcami potem chipsy bierzesz?"],
		"emote_cash_ok": ["Bez faktury? Szanuję. Grażyna nie musi wiedzieć.", "Gotóweczką, jak Pan Bóg przykazał."],
		"emote_beer_ok": ["O, piwko! Dawaj jednego! Albo dwa!", "Browarek? No to się dogadamy, panowie!"],
		"emote_smoke_ok": ["Palcie, palcie. Ja tylko powącham."],
		"emote_nap_ok": ["Zdrzemnij się, zdrzemnij. Ja też zaraz się położę."],
		"emote_fart_ok": ["Ha! Mocne! Ale ja po golonce robię lepsze.", "Dziesięć na dziesięć. Szacun, mistrzu."],
	},
	4: {  # nerd - komputery, gry, figurki, arkusze kalkulacyjne i mama
		"greet": {
			"nice": ["Dzień dobry! Dobra, briefing: najpierw komputer, potem cała reszta. Komputer jest najważniejszy.",
					"O, ekipa! Spawn zaliczony, misja się zaczyna.",
					"Cześć. Mama mówiła, żebym był miły, więc... cześć. Wszystko jest w kartonach, ponumerowane."],
			"mid": ["No, jesteście. Spóźnienie w granicach błędu statystycznego.",
					"Wchodźcie. Kartony są opisane, wszystko mam w arkuszu kalkulacyjnym."],
		},
		"idle": {
			"nice": ["Technicznie rzecz biorąc, to moja pierwsza przeprowadzka od mamy. Poziom trudności: hard.",
					"Kartony z napisem FIGURKI proszę nosić jak jajka. Jak bardzo drogie jajka.",
					"Wiecie, że przeciętny Polak przeprowadza się kilka razy w życiu? Sprawdzałem na Wikipedii.",
					"Monitor ostrożnie, ma zero martwych pikseli. Na razie.", "Ja bym pomógł, ale mam za słabe statystyki siły.",
					"Kable mam posegregowane kolorami. Nie mieszać mi tego!",
					"Właściwie to powinniście nosić od najcięższych. Optymalizacja trasy, wiecie.",
					"Mama by wam zrobiła kanapki. Ja umiem tylko zamówić pizzę przez apkę."],
			"mid": ["Według moich obliczeń jesteście trzydzieści procent za harmonogramem.",
					"Proszę nie dotykać tej półki. Tam są edycje kolekcjonerskie.", "Ile jeszcze? O dwudziestej mam rajd z drużyną.",
					"Ten karton nie jest pusty. Żaden karton nie jest pusty. To nie był test.",
					"Lagi jakieś macie? Ruszacie się jak w dwunastu klatkach na sekundę."],
		},
		"happy_idle": ["Wow. Speedrun przeprowadzki. Nagrywam to.", "Dziesięć na dziesięć, wystawię wam recenzję jak na Steamie.",
				"Jesteście jak drużyna z dobrym healerem. Nikt nie ginie!", "Mama byłaby dumna. Ze mnie, że was zamówiłem."],
		"angry_idle": ["Ja pierdolę, co za noobskie granie. Error 404: kompetencja not found.",
				"Kurwa, mam ochotę dać wam reporta za trolling.", "Gdyby to była gra, dawno bym was wyrzucił z drużyny.",
				"Napiszę o was wątek na forum. Długi. Z wykresami.", "Statystycznie gorszej ekipy się nie da. Policzyłem."],
		"late": {
			"nice": ["Trochę po czasie, ale no, lag się zdarza."],
			"angry": ["Czas minął! Deadline to deadline, kurwa!", "Spóźnieni! W grze już dawno byłby game over!"],
		},
		"shoved": {
			"nice": ["Ej, kolizja! Ja mam mało punktów życia!", "Ostrożnie, ja nie mam pancerza."],
			"mid": ["Nie pchaj, mam okulary za osiemset złotych!", "Hej, to było naruszenie mojej przestrzeni osobistej!"],
			"angry": ["Pchnij mnie jeszcze raz, to zgłoszę cię do moderacji, debilu!", "Nie popychaj mnie, ty... ty lamusie!"],
		},
		"damage_small": {
			"nice": ["Ojej, ostrożnie, gwarancja nie obejmuje uszkodzeń mechanicznych!", "Delikatnie, proszę, tam są podzespoły!"],
			"mid": ["Ej! Uważaj, to sprzęt, nie worek kartofli!", "Ostrożnie, kurde! Tam jest elektronika!"],
			"angry": ["Znowu?! Ja pierdolę, macie odwrócone sterowanie?!", "Ty to robisz specjalnie, noobie?!"],
		},
		"damage_big": {
			"mid": ["{item}! Nieee, edycja limitowana!", "{item}! Kurwa, mama mi to dała na osiemnastkę!"],
			"angry": ["{item}! Wiesz, ile to kosztowało?! Dwa lata odkładania z kieszonkowego!",
					"{item}! Rozjebane! Robię screena i idę do rzecznika konsumentów!"],
		},
		"knocked": ["Ała! Moje okulary! Nic nie widzę, kurwa!", "Trafienie krytyczne! Leżę! Zostało mi jedno HP!",
				"Za co?! Ja tylko stałem! Ja zawsze tylko stoję!", "Ej! Nagrywam to! Mam cię na wideo!"],
		"stolen": ["Złodziej! Zawinął: {item}! Szybki był jak bot na wyprzedaży!", "Kradną! {item}! Ja nie pobiegnę, mam astmę!"],
		"caught": ["Ej! Widziałem to! Mam kamerkę w okularach! Nie mam, ale mogłem mieć!",
				"Oddawaj! Wszystko mam spisane w arkuszu, co do sztuki!"],
		"saw_loot": ["Przepraszam, a {item} to dokąd? Tego nie ma w spisie do busa.",
				"{item} zostaje. Jest w arkuszu w kolumnie ZOSTAJE."],
		"placed": {
			"nice": ["Idealnie. Jak w symulatorze mieszkania.", "O, tu stoi optymalnie. I zasięg wi-fi dobry."],
			"mid": ["Może być. Przesunę potem o dwa centymetry."],
		},
		"arrive": ["Jestem! Taksówkarz cały czas gadał, a ja nie lubię gadać.",
				"Dojechałem. Gdzie są gniazdka? Muszę sprawdzić, czy jest światłowód."],
		"taxi": ["Ja jadę taksówką. Zamówiłem przez apkę, żeby nie gadać z kierowcą.",
				"Do zobaczenia na nowym. Ustawiłem wam znacznik na mapie, nie zgubicie się."],
		"nag": ["Szybciej, o dwudziestej mam rajd!", "Pospieszcie się, bo mi się pizza w piekarniku spali!",
				"Według mapy zostały wam trzy kursy. Optymalnie dwa."],
		"cut": ["Uważaj na framugę! Źle policzony kąt natarcia!", "Nie tędy! Hitbox się nie zmieści!"],
		"help_take": ["Dobra, ja wezmę karton z kablami. Jest lekki. Prawie.",
				"Wezmę coś. Mam plus dwa do siły po siłowni. Byłem raz."],
		"help_done": ["Zaniosłem! Osiągnięcie odblokowane!", "Postawione. Muszę chwilę odpocząć, mam zadyszkę."],
		"help_oops": ["Wyślizgnęło się. Mam śliskie ręce od klawiatury.", "Ups. To był bug, nie ja."],
		"emote_pee": ["Sikasz mi pod domem?! To jest zachowanie poza regulaminem!",
				"Toaleta jest w środku! Nawet ma podgrzewaną deskę!"],
		"emote_fart": ["Fuj! To jest broń chemiczna, zakazana konwencją genewską!", "Kto to był?! Mój oczyszczacz tego nie wyłapie!"],
		"emote_nap": ["Śpisz?! W środku misji?!", "AFK w trakcie roboty? Serio?"],
		"emote_beer": ["Piwo w robocie? W korpo by was za to zwolnili.", "Pijecie? Mama mówi, że alkohol szkodzi."],
		"emote_smoke": ["Nie palić! Mam astmę i oczyszczacz powietrza!",
				"Szlugi? Każdy papieros to jedenaście minut życia mniej. Sprawdzałem."],
		"emote_boss": ["Kierownik projektu się znalazł. Masz chociaż certyfikat?", "Nie pokazuj, tylko noś!"],
		"emote_nose": ["Fuj! Tymi palcami potem dotkniesz mojego monitora?!"],
		"emote_cash_ok": ["Gotówka? No... dobra. Ale wpiszę do arkusza.", "Bez faktury? Mama nie musi wiedzieć."],
		"emote_beer_ok": ["Piwko? No dobra, jedno. Bezalkoholowe macie?", "Browar? Okej, ale tylko jedno, bo potem gram rankingowo."],
		"emote_smoke_ok": ["Palcie, palcie. Ja stanę od strony nawiewu."],
		"emote_nap_ok": ["Drzemka? Spoko, regeneracja many."],
		"emote_fart_ok": ["Haha! Combo! Dziesięć na dziesięć!", "Ha! Efekt dźwiękowy jak z gry."],
	},
	5: {  # Tonya - z Los Angeles, 20 lat w Polsce: salon paznokci, mąż Zbyszek, bluzga po polsku i po angielsku
		"greet": {
			"nice": ["Hello, hello! No wreszcie, kochani. Wchodźcie, tylko nie depczcie mi dywanu.",
					"Hi! Jestem Tonya. Wy nosicie, ja krzyczę. Deal?",
					"Dzień dobry! Mój Zbyszek miał pomagać, ale Zbyszek ma plecy. Zawsze ma plecy."],
			"mid": ["No, jesteście. Late, ale jesteście.", "Wchodźcie. I nie dotykać mojej kolekcji lakierów."],
		},
		"idle": {
			"nice": ["W LA jeździłam autobusem dwanaście lat. Krzyczeć umiem. Ostrzegam.",
					"Ostrożnie z tym, to z Ameryki. Płynęło kontenerem trzy miesiące, kurwa!",
					"Zbyszek! Zbyszek! ...On nigdy nie słyszy, jak go wołam. Dziwne.",
					"Fotel do manicure niesiecie jak jajko, rozumiemy się?",
					"Polacy mówią kurwa jak przecinek. Nauczyłam się w tydzień. Best word ever.",
					"Pierogi dobre, zima chujowa. Tyle wiem o Polsce po dwudziestu latach.",
					"Robiłam paznokcie pół osiedla. Wszystkie plotki znam. Wszystkie."],
			"mid": ["Szybciej, ja nie mam całego dnia. O piątej mam klientkę na hybrydę.", "Ej, ty! Ty! Tak, ty. Nie stój jak kołek.",
					"Jesus Christ, ile można nieść jeden karton?", "W LA przeprowadzka trwała dwie godziny. Tutaj trwa jak serial."],
		},
		"happy_idle": ["Oh yeah! Tak się pracuje! Zbyszek, patrz i się ucz!", "Zrobię wam paznokcie za darmo. Serio. No, z rabatem.",
				"Amazing! Polecę was wszystkim klientkom. A mam ich dużo.", "Wy to jesteście dream team."],
		"angry_idle": ["What the fuck?! Co wy tu odpierdalacie?!", "Jeszcze raz coś upuścisz i wyjdę z siebie, motherfucker!",
				"Dwanaście lat woziłam pijaków autobusem w LA i nikt mnie tak nie wkurwił jak wy!",
				"Oh hell no! Nie, nie, nie! Dzwonię do waszego szefa!",
				"Kurwa mać, son of a bitch, ja pierdolę! Po polsku i po angielsku, żebyście zrozumieli!"],
		"late": {
			"nice": ["Trochę late, ale okej, ja też się spóźniam."],
			"angry": ["Spóźnieni! W LA za takie coś to byście już szukali nowej roboty!", "Czas minął, kurwa! Time is money, a to są MOJE money!"],
		},
		"shoved": {
			"nice": ["Hej, hej, uważaj, tu jest dużo Tonyi.", "Easy, easy, nie pchaj się."],
			"mid": ["Nie pchaj mnie! Paznokcie mam świeże!", "Ej! Jeszcze raz i usłyszysz, jak się krzyczy po amerykańsku!"],
			"angry": ["Popchnij mnie jeszcze raz, motherfucker, to cię położę!", "Ty mnie pchasz?! MNIE?! Oh, you're dead!"],
		},
		"damage_small": {
			"nice": ["Ostrożnie, to delikatne!", "Easy! Easy! To nie worek z kartoflami!"],
			"mid": ["Ej! Uważaj, kurwa!", "Hej! Patrz, co robisz!"],
			"angry": ["Znowu?! Are you fucking kidding me?!", "Jeszcze raz i połamię ci te ręce, kurwa!"],
		},
		"damage_big": {
			"mid": ["{item}! Oh my God! Kurwa!", "{item}! To było z Ameryki!"],
			"angry": ["{item}! Ty kurwa, motherfucker! Zapłacisz mi co do centa!",
					"{item}! Rozjebane! Zbyszek, dzwoń po prawnika! ...Nie mamy prawnika? To dzwoń po kogoś!"],
		},
		"knocked": ["Ała! Ty skurwysynu! Przewróciłeś Tonyę?!", "Oh my God! Moje biodro! Moje paznokcie!",
				"Kto to zrobił?! Kto?! Pokaż się, motherfucker!", "Zbyszek! Ratuj! ...Zbyszek, kurwa, rusz dupę!"],
		"stolen": ["Złodziej! Zabrał: {item}! Wracaj tu, motherfucker!", "Kradną! {item}! A wy co, oglądacie?!"],
		"caught": ["Hej! Co ty chowasz do kieszeni?! Oddawaj, ale już!", "Widziałam! Wszystko widziałam! Tonya widzi wszystko!"],
		"saw_loot": ["Hej, a {item} to dokąd? To zostaje.", "{item} nie jedzie. Odłóż albo ja ci odłożę."],
		"placed": {
			"nice": ["Perfect! Tak ma stać!", "O, beautiful. Tu jest idealnie."],
			"mid": ["Może być. Ale przesuniecie potem, jak powiem."],
		},
		"arrive": ["Jestem! Taksówkarz chciał mi opowiadać o Ameryce. Mnie! O Ameryce!",
				"Dojechałam. Zbyszek został, bo szuka kluczy. Od dwudziestu lat szuka kluczy."],
		"taxi": ["Dobra, ja jadę taksówką, a Zbyszek z wami. Jak będzie przeszkadzał, to go zostawcie.",
				"Widzimy się na nowym! I nie zgubcie mojego fotela do paznokci!"],
		"nag": ["Szybciej, szybciej! Move, move, move!", "No dalej, o piątej mam klientkę!",
				"Come on! Moja babcia nosiła szybciej, a miała dziewięćdziesiąt lat!"],
		"cut": ["Uważaj na framugę! Watch out!", "Nie tędy! Tędy! No przecież pokazuję!"],
		"help_take": ["Dawaj, ja to wezmę. Dwanaście lat dźwigałam zakupy do autobusu.", "Okej, biorę to. Patrz i się ucz."],
		"help_done": ["Done! Widzicie? Tonya nosi szybciej niż wy.", "Zaniosłam. Złamałam paznokieć. Dopiszę do rachunku."],
		"help_oops": ["Ups. Wyślizgnęło się. Świeży lakier.", "Oh shit. Nie widzieliście tego. Zbyszek też nie."],
		"emote_pee": ["Sikasz mi pod domem?! Oh hell no!", "Toaleta jest w środku, zwierzaku!"],
		"emote_fart": ["Oh my God, co to było?! Kto zdechł?!", "Fuj! Otwórzcie okna, Jesus Christ!"],
		"emote_nap": ["Śpisz?! Wstawaj, ale już! Wake up!", "Drzemka? Teraz?! Płacę ci za spanie?!"],
		"emote_beer": ["Piwo w robocie? Seriously?", "Najpierw meble, potem browar!"],
		"emote_smoke": ["Nie palić mi tu! Moje lakiery są łatwopalne!", "Szlug teraz? Are you kidding me?"],
		"emote_boss": ["Szef się znalazł. Tu szefową jestem ja!", "Ty nie pokazuj, tylko noś!"],
		"emote_nose": ["Ew! Nie dłub, tymi rękami niesiesz moje rzeczy!"],
		"emote_cash_ok": ["Cash? Lubię cash. Zbyszek też lubi cash.", "Bez faktury? Okej, nikomu nie powiem."],
		"emote_beer_ok": ["Piwko? Dawaj jedno dla Tonyi!", "Browar? Okej, okej, jedno."],
		"emote_smoke_ok": ["Palcie, palcie, tylko daleko od lakierów."],
		"emote_nap_ok": ["Drzemka? Okej, pięć minut. Ja liczę."],
		"emote_fart_ok": ["Haha! Zbyszek by tego nie przebił!", "Oh my God! Dziesięć na dziesięć!"],
	},
}

## Opowieści: kilka kwestii po kolei (kark: z pierdla, ziomek: z osiedla, gaduła: o wszystkim).
const STORIES: Dictionary = {
	"kark": [
		["Wiesz, jak siedziałem, był taki klawisz, Zenek.", "Zabrał mi kompot, bo niby za słodki dla mnie.",
				"No to mu mówię: Zenuś, kompot to rzecz święta.", "Tydzień izolatki. Ale kompot oddał."],
		["Raz na spacerniaku chłopaki chcieli mi zabrać szlugi.", "Jedno spojrzenie, mordeczko. Jedno.",
				"Do dziś mi przynoszą na urodziny."],
		["W pierdlu to się nauczyłem pakować.", "Cały dobytek w jednej reklamówce.",
				"A teraz patrz - pół busa gratów. Awans społeczny."],
		["Klawisz mi kiedyś powiedział, że z takimi łapami to tylko do przeprowadzek.", "No i patrz. Miał rację, gnida.",
				"Chociaż nie, czekaj - to wy nosicie. Ja tylko patrzę."],
		["Na celi mieliśmy takiego Wiesia, co z chleba szachy lepił.", "Pionki, wieża, wszystko.",
				"Do dziś nie wiem, czym to kleił. I nie chcę wiedzieć."],
		["Wiesz, czemu nie lubię, jak mi ktoś grzebie w rzeczach?", "Bo jak klawisze robili kipisz, to zawsze mi materac przewracali.",
				"A wy tu robicie to samo, tylko za kasę. Szanuję."],
		["Kiedyś w paczce od matki przyszedł sernik.", "Klawisz go pokroił na plasterki, pilnika szukał.",
				"Pilnika nie znalazł. Sernika też już nie było. Do dziś mu nie wybaczyłem."],
		["Na widzeniach to się nauczyłem gadać bez słów.", "Mrugnięcie - wszystko gra. Dwa mrugnięcia - spadamy.",
				"Teraz mrugam do ciebie raz. Spoko, mordeczko."],
		["Był taki jeden klawisz, co się na mnie uwziął.", "Codziennie: Wstawaj, Szafa. Ściel kojo, Szafa.",
				"A ja mu na pożegnanie zostawiłem pościelone tak, że do dziś nikt tak nie umie.", "Wzruszył się chłop."],
		["Pod celą mówili na mnie Szafa.", "Nie, nie przez to, że duży jestem.",
				"Raz się schowałem w szafie przed apelem. Cztery godziny szukali."],
	],
	"ziomek": [
		["Wiesz, że ja kiedyś nagrywałem rap?", "Numer się nazywał \"Blok, beton, bit\".",
				"Dwadzieścia trzy wyświetlenia. Dwadzieścia od mojej mamy."],
		["Raz wnosiłem z kumplem pralkę na dziesiąte piętro.", "Winda nie działała, a kumpel się rozmyślił na czwartym.",
				"Do dziś stoi na półpiętrze. Pralka, nie kumpel."],
		["Mój ziomek otworzył kebab pod blokiem.", "Pierwszego dnia sam zjadł cały zapas mięsa.",
				"Teraz sprzedaje telefony. Też mu średnio idzie."],
		["Kiedyś sąsiad wezwał na mnie straż miejską za głośny bas.", "Przyjechali, posłuchali...",
				"...i zapytali, co to za numer. Fajne chłopaki."],
		["Na osiedlu mieliśmy ławkę, na której siedziało się latami.", "Spółdzielnia ją zabrała do remontu.",
				"Przenieśliśmy się na trzepak. Tradycja to tradycja."],
	],
	"babcia": [
		["Za moich czasów to się meblościankę kupowało na zapisy.", "Stałam w kolejce trzy dni i dwie noce. Z termosem.",
				"A jak już przywieźli, to się okazało, że nie wchodzi w drzwi.", "Do dziś stoi u szwagra w garażu. Piękna jest."],
		["W osiemdziesiątym pierwszym stałam w kolejce po mięso.", "Sześć godzin. Przede mną pani Krysia, za mną milicjant.",
				"Mięsa nie było. Ale z panią Krysią przyjaźnimy się do dziś."],
		["Mój świętej pamięci Zdzisiu miał Syrenkę.", "Przeprowadzaliśmy się nią z Radomia do Warszawy. Cztery kursy.",
				"Za trzecim razem odpadły drzwi. Zdzisiu powiedział, że lepiej się wietrzy."],
		["W sanatorium w Ciechocinku poznałam takiego pana Edzia.", "Tańczył jak Fred Astaire. Na jedną nogę, bo drugą miał po endoprotezie.",
				"Ale co to był za kawaler, złociutki!"],
		["Mój wnuczek też miał robić w przeprowadzkach.", "Ale wolał komputery. Teraz siedzi w piwnicy i robi te... strimy.",
				"Matka płacze, a ja mu słoiki wożę."],
		["Na kartki dostawało się pół kilo cukru na miesiąc.", "A ja z tego cukru robiłam wiśniówkę dla całej klatki.",
				"Pani dozorczyni do dziś mi dziękuje."],
		["Jak na bloku był pierwszy kolorowy telewizor, to cała klatka przychodziła.",
				"Pan Mietek z parteru przynosił krzesło, pani Basia ciasto.",
				"A że telewizor był mój, to ja decydowałam: Dynastia albo dziennik."],
		["Jak ksiądz przychodził po kolędzie, Zdzisiu chował nalewkę do szafy.",
				"A ksiądz od razu: a co tam w szafie tak brzęczy?", "No i musieliśmy poczęstować. Trzy razy."],
	],
	"grubas": [
		["Wiecie, że ja kiedyś grałem w piłkę?", "Na bramce stałem. Bo nie musiałem biegać.",
				"Trener mówił, że zasłaniam pół bramki. To był komplement. Chyba."],
		["Szwagier mi mówi: zacznij biegać.", "No to zacząłem. Do lodówki i z powrotem.",
				"Kroków mam w telefonie trzysta dziennie. Rekord życiowy."],
		["Najlepszy grill w życiu to był u szwagra w dwa tysiące dwunastym.", "Euro było, karkówka, kiełbasa, kaszanka.",
				"Polska przegrała, ale ja wygrałem. Zjadłem wszystko, co zostało."],
		["Raz się zaklinowałem w drzwiach do autobusu.", "Kierowca mówi: panie, albo w tę, albo w tę.",
				"Wysiadłem. Do pracy poszedłem pieszo. Dwa przystanki. Do dziś pamiętam."],
		["Dietetyczka mi kazała jeść sałatę.", "No to jem. Z majonezem, z boczkiem i z bułką.",
				"Schudłem? Nie. Ale sałatę polubiłem."],
		["Kanapę, co ją dzisiaj wieziecie, kupiłem w dziewięćdziesiątym ósmym.", "Ona ma już mój kształt. Odcisk, jak w gipsie.",
				"Jak ktoś inny na niej usiądzie, to od razu wie, że to moje miejsce."],
		["Grażyna mnie wysłała na ryby, żebym trochę wyszedł z domu.", "Sześć godzin siedziałem na stołku. Nic nie złapałem.",
				"Ale zjadłem wszystkie kanapki. Też na ryby, w sumie."],
	],
	"nerd": [
		["Wiecie, że ja kiedyś grałem trzydzieści sześć godzin bez przerwy?", "Mama myślała, że mnie porwali, a ja byłem w pokoju obok.",
				"Zadzwoniła na policję. Policjant też grał. Został do rana."],
		["Moja pierwsza konsola to była podróbka z bazaru.", "Na pudełku pisało, że ma tysiąc gier w jednej.",
				"Było dziewięćset dziewięćdziesiąt dziewięć razy to samo. Tylko z innymi nazwami."],
		["W liceum założyłem klub szachowy.", "Przyszła jedna osoba. Pani sprzątaczka.",
				"Ograła mnie w czternastu ruchach. Do dziś trenuję."],
		["Raz kupiłem figurkę za trzysta złotych.", "Mama wzięła ją za zabawkę i oddała kuzynowi.",
				"Kuzyn ma siedem lat i urwał jej głowę. Ja mam dwadzieścia pięć i płakałem."],
		["Mam w arkuszu spisane wszystkie rzeczy, które dziś wieziecie.", "Każdy karton ma numer, wagę i kolor.",
				"Kot też ma swój wiersz w arkuszu. Ale kot nie dał się zważyć."],
		["Na studiach napisałem program, który miał mi znaleźć dziewczynę.",
				"Algorytm dopasował mnie do mojego własnego drugiego konta.", "Nawet się polubiliśmy. Dalej jestem sam."],
		["Kiedyś zgłosiłem błąd w grze i twórcy mi podziękowali.", "Dali moje imię postaci pobocznej.",
				"Ginie w pierwszej minucie. Ale z godnością."],
	],
	"tonya": [
		["Dwanaście lat jeździłam autobusem w Los Angeles.", "Raz facet chciał jechać za darmo, bo miał urodziny.",
				"Wysadziłam go na najbliższym przystanku. Wszystkiego najlepszego."],
		["Mojego Zbyszka poznałam w LA. Przyjechał na budowę.", "Po angielsku umiał tylko hello. Po polsku - głównie kurwa.",
				"Po trzech miesiącach powiedział: hello, kurwa, kocham cię. No i jestem tu."],
		["Pierwsza zima w Polsce. Minus dwadzieścia.", "Zadzwoniłam do mamy do LA: mama, to nie jest kraj, to jest zamrażarka.",
				"Mama się śmiała. U nich było dwadzieścia pięć stopni. Na plusie."],
		["Jak otworzyłam salon paznokci na osiedlu, wszyscy bali się wejść.",
				"Pierwsza przyszła pani Halinka z trzeciego. Na hybrydę w kolorze fioletu biskupiego.",
				"Teraz przychodzi co tydzień i opowiada mi wszystkie plotki. Za darmo."],
		["Teściowa nauczyła mnie lepić pierogi.", "Pierwsze wyglądały jak granaty. Zbyszek i tak zjadł wszystkie.",
				"Teraz robię lepsze niż teściowa. Teściowa nie gada ze mną od dwóch lat."],
		["W dziewięćdziesiątym czwartym byłam na koncercie w LA, w pierwszym rzędzie.", "Raper rzucił w ludzi swoją czapkę. Złapałam.",
				"Zbyszek nosi ją do koszenia trawy. Nie wie, ile jest warta. Nie mówię mu."],
	],
	"gadula": [
		["Wiecie, że moja sąsiadka hoduje ślimaki?", "Nie do jedzenia. Do towarzystwa.",
				"Mają imiona. Ten największy to Zbyszek."],
		["Mój szwagier kiedyś sam się przeprowadzał.", "Pożyczył busa, ale zapomniał zamknąć tył.",
				"Na pierwszym rondzie zgubił lodówkę. Na drugim teściową. Żartuję. Lodówkę znalazł."],
		["A wiecie, skąd mam tę kanapę?", "Z ogłoszenia. Facet oddawał za darmo, tylko trzeba było ją wynieść z czwartego piętra.",
				"No i właśnie dlatego dzisiaj dzwoniłem po was."],
		["Ja to kiedyś byłem na castingu do teleturnieju.", "Pytanie było o stolicę Australii.",
				"Powiedziałem Sydney. Do dziś mi się śni."],
	],
}


## Wkurzony / tak sobie / zadowolony - do zwrotów i kwestii BY_VOICE.
static func tier(mood: float) -> String:
	if mood >= NICE_FROM:
		return "nice"
	return "mid" if mood >= MID_FROM else "angry"


## Kwestie wyglądu (ziomek / kark / babcia / grubas / nerd) na dany nastrój; pusta tablica, gdy nic nie pasuje.
static func voice_lines(variant: int, key: String, mood: float) -> Array:
	var v: Variant = (BY_VOICE.get(clampi(variant, 0, VOICES - 1), {}) as Dictionary).get(key, [])
	if v is Array:
		return v
	var d: Dictionary = v
	var t: String = tier(mood)
	if d.has(t):
		return d[t]
	# Brak wersji na ten nastrój: zły nie mówi miło (i odwrotnie) - tylko z "mid".
	return d.get("mid", [])


## Czasem dopisuje zwrot w stylu klienta ("Nie pchaj się, mordeczko!") - zależnie od nastroju.
static func voice(line: String, variant: int, rng: RandomNumberGenerator, mood: float = 60.0) -> String:
	if is_female(variant):
		line = feminine(line)
	var t: String = tier(mood)
	if line == "" or rng.randf() > float(VOCATIVE_CHANCE[t]):
		return _capital(line)
	var pools: Dictionary = VOCATIVE.get(clampi(variant, 0, VOICES - 1), {})
	var pool: Array = pools.get(t, [])
	if pool.is_empty() or _has_vocative(line, pools):
		return _capital(line)
	var w: String = pool[rng.randi_range(0, pool.size() - 1)]
	if line.ends_with("...") or line.ends_with("\""):
		return _capital(line)
	var core: String = line
	var end: String = ""
	while core != "" and core.right(1) in ["!", "?", "."]:
		end = core.right(1) + end
		core = core.left(core.length() - 1)
	return _capital("%s, %s%s" % [core, w, end])


## Kwestia ma już jakiś zwrot do gracza - drugiego nie doklejamy.
static func _has_vocative(line: String, pools: Dictionary) -> bool:
	var low: String = line.to_lower()
	for words: Array in pools.values():
		for w: String in words:
			if low.contains(w):
				return true
	return false


static func _capital(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1) if s != "" else s


## Męskie formy z kwestii wspólnych na żeńskie (is_female): "widziałem" -> "widziałam",
## "bym przeniósł" -> "bym przeniosła", "sam" -> "sama".
const FEM_WORDS: Dictionary = {"przeniósł": "przeniosła", "skończył": "skończyła", "zdrzemnął": "zdrzemnęła",
		"Sam ": "Sama ", " sam ": " sama ", " sam,": " sama,", " sam.": " sama.",
		"się sama nie": "się sam nie"}  # "rak płuc się sam nie zrobi" - podmiot nie jest klientką
static var _fem_re: Array = []


static func feminine(line: String) -> String:
	if _fem_re.is_empty():
		_fem_re = [RegEx.create_from_string("(?<=\\p{L})łem(?!\\p{L})"), RegEx.create_from_string("(?<=\\p{L})ŁEM(?!\\p{L})")]
	line = (_fem_re[0] as RegEx).sub(line, "łam", true)
	line = (_fem_re[1] as RegEx).sub(line, "ŁAM", true)
	for w: String in FEM_WORDS:
		line = line.replace(w, FEM_WORDS[w])
	return line
