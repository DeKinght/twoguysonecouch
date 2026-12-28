class_name ClientPersona
extends RefCounted
## Klient zlecenia: wygląd (model przechodnia - Pedestrian.VARIANTS) i ksywka pasująca do postaci.
## Ta sama osoba jest na karcie zlecenia i wystawia opinię po robocie (ReviewWriter).
##   {variant: int, name: String, look: int (ziarno zdjęcia: obrót, tło), trait: String}
## Charakter (TRAITS) widać na karcie zlecenia - od niego zależy, co klient robi w mieszkaniu
## (JobClient), jak szybko się wkurza i co z tego ma firma (premie przy rozliczeniu).

## Ziomek (czapka, fioletowa koszula, łańcuch) - ksywki z ulicy i z rapu.
const NAMES_ZIOMEK: Array[String] = ["Big Jay", "Lil Tony", "Dżamal z Pragi", "Darnell", "MC Kwame",
		"Young Malik", "Dre", "Kevo z Bałut", "Biggie Marcus", "Tyrone", "DJ Shaq", "Smooth Jerome",
		"Kendrick z Nowej Huty", "Lil Darius", "Ice Kofi", "Big Dawg Ade", "Jayden 2 Złote",
		"Slim Tayo", "Notorious Nate", "Lil Bonsu"]
## Kark (łysy, podkoszulek) - ksywki z siłowni, z rejonu i spod celi.
const NAMES_KARK: Array[String] = ["Maniu", "Adi", "Seba", "Dzik", "Byku", "Łysy", "Kafar", "Gruby Rysiek",
		"Mati Mięsień", "Szczena", "Brzytwa", "Młody z Rejonu", "Kiełbasa", "Zdzichu Bandzior", "Kark",
		"Grucha", "Waldi Klata", "Bolo", "Mariuszek", "Tadek Sztanga"]
## Babcia (kok, okulary, bordowy sweter, laska) - pani z ławki pod blokiem.
const NAMES_BABCIA: Array[String] = ["Pani Halinka", "Babcia Jadzia", "Pani Krysia", "Babcia Zdzisia",
		"Pani Bożenka", "Babcia Stasia", "Pani Wiesia z trzeciego", "Ciocia Danusia", "Babcia Genia",
		"Pani Irena", "Babcia Helenka", "Pani Mietka", "Babcia Basia", "Pani Lodzia spod siódemki",
		"Babcia Kazia", "Pani Jadwiga", "Babcia Wanda", "Pani Zofia z ławki", "Babcia Tereska", "Pani Grażynka"]
## Grubas (brzuch, podkoszulek w plamach, dresy, klapki ze skarpetami) - pan spod Żabki, z kanapy i z grilla.
const NAMES_GRUBAS: Array[String] = ["Janusz", "Pan Zbyszek", "Mirek Brzuch", "Heniek", "Grubcio", "Pan Rysiu spod Żabki",
		"Zdzisiek", "Bogdan", "Waldek Kebab", "Pan Krzysiek z trzeciego", "Mietek", "Leszek Kanapa", "Jurek Grill",
		"Pan Andrzej", "Stasiu Piwko", "Pan Darek", "Tadzio Golonka", "Józek", "Pan Wiesiek", "Edek Pilot"]
## Nerd (grube okulary, sweter w romby, etui z długopisami) - pierwszy raz wyprowadza się od mamy.
const NAMES_NERD: Array[String] = ["Kacperek", "Pan Informatyk", "Bartuś od komputerów", "Szymon z piwnicy", "Mateusz",
		"Kuba Okularnik", "Pan Sebastian z IT", "Krystian", "Dawidek", "Tomek Linux", "Pan Programista", "Piotruś",
		"Maciek Piksel", "Łukasz od Excela", "Kamil Modem", "Pan Adrian", "Marcin z serwerowni", "Wojtek Wi-Fi",
		"Patryk Ctrl+Z", "Szymek Figurka"]
## Tonya (fioletowy dres, kok, różowe paznokcie) - z Los Angeles, od dwudziestu lat na polskim osiedlu.
const NAMES_TONYA: Array[String] = ["Tonya", "Pani Tonya z ósmego", "Tasha", "Monique", "Keisha", "Denise od paznokci",
		"Tonya Kowalska", "Latoya", "Yolanda", "Tamika", "Rhonda", "Vanessa", "Crystal", "Pani Angela", "Jasmine",
		"Brenda", "Kim", "Shante", "Tonya Nails", "Pani Monique spod Żabki"]

## Szef (kaszkiet, ciemne okulary, złoty łańcuch, sweter w fale) - nigdy nie podnosi głosu, a i tak wszyscy słuchają.
const NAMES_SZEF: Array[String] = ["Big Moe", "Ojciec Chrzestny Pralni", "Wielki Lou", "Duży Format", "Papa Curtis",
		"Big Otis", "Pan Prezes Leroy", "Don Marcellus", "Gruby Bas", "Fat Reggie", "Wujek Cedric", "Big Earl",
		"Złoty Vernon", "Pan Spokojny", "King Clarence", "DJ Sernik", "Sweter Joe", "Prezes z Brooklynu",
		"Tony Trzy Pralnie", "Big Wendell"]
## Taryfiarz (kowbojski kapelusz, wąs, koszula w kratę) - złotówa z Guadalajary, zna każdy skrót i ma kuzyna od wszystkiego.
const NAMES_TARYFIARZ: Array[String] = ["Don Pedro", "Señor Gómez", "Paco Skrót", "Pablo Taxi", "Don Ernesto",
		"Wujek Chucho", "Ramírez Taryfa Nocna", "El Bigote", "Miguel z postoju", "Don Hernando", "José Objazd",
		"Panie Sánchez", "Rodrigo Reszty Nie Ma", "Felipe Pięć Minut", "Kapelusz Raúl", "Don Alfonso", "Diego Autostrada",
		"Señor Taksometr", "Manolo z dworca", "Czarny Wąs"]
## Turysta (kapelusik, okrągłe okulary, aparat na brzuchu, skarpety do sandałów) - zachwycony wszystkim, gada bez przerwy.
const NAMES_TURYSTA: Array[String] = ["Pan Li", "Pan Wang z wycieczki", "Pan Chen", "Dyrektor Zhang", "Wujek Liu",
		"Pan Huang", "Pan Zhao Dwa Obiektywy", "Pan Wu", "Pan Lin Pięć Gwiazdek", "Kierownik Sun", "Pan Zhou",
		"Pan Xu od zdjęć", "Dyrektor Gao", "Pan Ma Jeszcze Jedno", "Pan Guo", "Wujek Deng", "Pan Feng",
		"Pan Song z przewodnikiem", "Pan Tang", "Pan Hu z sandałami"]
## Ważniak (garnitur, krawat, łysina, złoty zegarek) - zna wszystkich świętych, tylko nikt od niego nie odbiera.
const NAMES_WAZNIAK: Array[String] = ["Pan Dyrektor", "Przewodniczący Rady Osiedla", "Prezes Bogusław", "Mecenas Wąs",
		"Radny z drugiej listy", "Dyrektor Departamentu Spraw", "Pan Naczelnik", "Prezes Spółdzielni", "Kierownik Kierowników",
		"Prawie Poseł Ryszard", "Dyrektor Złoty Zegarek", "Zastępca Zastępcy", "Pan Konsul (honorowy)", "Radca Bogumił",
		"Prezes Samego Siebie", "Pan Protokół", "Wiceprezes od Krawatów", "Dyrektor Wiesław bez Trybu",
		"Pan Czy-Wie-Pan-Kim-Ja-Jestem", "Kanclerz Klatki B"]
## Janusz (garnitur, wąs, gniazdo na czubku głowy, zegarek na mankiecie, teczka) - prezes firmy Januszex: najniższa krajowa,
## owocowe czwartki i wszystko w koszty.
const NAMES_JANUSZ: Array[String] = ["Pan Prezes", "Wiesław Brutto", "Krzysztof Netto", "Zbychu Faktura",
		"Bogdan Inwestycja", "Prezes Stasio", "Andrzej Paleta", "Mariusz Leasing", "Heniek Hurtownia", "Tadeusz Dotacja",
		"Waldek Import-Eksport", "Mirosław VAT", "Jurek Przetarg", "Edward Koszty", "Dyrektor Zenon",
		"Leszek Umowa-Zlecenie", "Kazimierz Nadgodzina", "Ryszard Zaliczka", "Pan Prezes Romek", "Roman Januszex"]
## Influ (różowe futerko, szpilki, okulary na włosach) - żyje ze współprac i kodów rabatowych, mąż trzyma lampę.
const NAMES_INFLU: Array[String] = ["Klaudia Glow", "Nikola Zasięg", "Sandra od Unboxingu", "Wiki Hashtag",
		"Oliwia Współpraca", "Pati Rolka", "Amelka Storki", "Roksana Kod Rabatowy", "Dżesika Filtr", "Angelika Live",
		"Vanessa Barter", "Weronika Przed i Po", "Julka z Relacji", "Karina Link w Bio", "Natalia Reklama", "Ola Obserwuj",
		"Marcela Algorytm", "Lena Dzwoneczek", "Sara Złota Godzina", "Blanka Unfollow", "Dżasta", "Andżela", "Dżesika",
		"Pati", "Sandra", "Nikola", "Dżasta Official", "Andżela Glow", "Dżesika Bez Filtra", "Pati Kod Rabatowy",
		"Sandra Lajfstajl", "Nikola od Rolek", "Andżelika Szept Luksusu", "Roksana Rozdanie", "Wanessa Paznokieć",
		"Oliwka Relacja", "Klaudia Złota Godzina", "Dżesika Współpraca", "Majka z Malediwów", "Dżasta Prawie Milion"]
const NAMES_MAFIOZO: Array[String] = ["Don Zbigniew", "Don Karton", "Sal Szelka", "Rocco Cichosza", "Gino Bagażnik", "Marcello Alibi",
		"Carmine Kapelusz", "Angelo Bez Adresu", "Dino od Dywanów", "Bruno Beton", "Silvio Sygnet", "Enzo Nie Było Mnie", "Nino Prążek",
		"Tommy Dwa Notesy", "Frankie Futerał", "Don Przysługa", "Lorenzo Zaplecze", "Aldo Oliwa", "Rico Z Prawego Okna", "Wujek Carmine",
		"Don Pomidor", "Luciano Mankiet", "Zbigniew Kowalski (serio)", "Pan Zbyszek z Radomia", "Guido Świadek", "Paolo Trzy Paszporty", "Don Kapuś",
		"Mario Milczenie", "Vinnie Krawat", "Nikt Ważny"]
const NAMES_DZIADEK: Array[String] = ["Pan Natan", "Natan Zawias", "Szymon od Szaf", "Dziadek Szymon", "Izaak Klamka", "Józef Politura",
		"Samuel Dębowy", "Pan Samuel z Warsztatu", "Dawid Hebel", "Jakub Czopik", "Mistrz Jakub", "Beniamin Fornir", "Eliasz Szuflada", "Pan Eliasz", "Abram Kredens", "Majster Abram",
		"Henryk Lakier", "Aron od Krzeseł", "Dziadek Aron", "Leon Miarka", "Pan Leon Poziomica", "Mojżesz Bejca", "Salomon Taboret", "Rubin Zapiecek",
		"Pan Maurycy", "Maurycy Jeszcze Się Przyda", "Dziadek Od Sznurków", "Zawias i Syn", "Pan Beniamin (naprawię)", "Natan Bez Pośpiechu"]
const NAMES_DILER: Array[String] = ["Damian Nic Nie Mam", "Kaptur", "Cichy Mati", "Kolega Kolegi", "Szczurek", "Patryk Paczka", "Młody Ustawka", "Kuba Bez Paragonu", "Alan Oregano",
		"Siwy Dym", "Rafał Nie Znam Typa", "Trzy Telefony", "Bartek Od Czwartku", "Marcin (nie Damian)", "Dominik Promka", "Kamil Nerka", "Pan Nikt",
		"Łukasz Zaraz Będę", "Rejon Trzeci", "Przemek Pięć Minut", "Kris Okazja", "Czujny Olek", "Dawid Zza Winkla", "Wiktor Kabanos",
		"Konrad Próbka", "Tajemniczy Tymek", "Igor Na Kreskę", "Majki Spod Klatki", "Świeży Numer", "Grzesiu Alergia"]
const NAMES_ZUL: Array[String] = ["Zdzichu Reklamówka", "Pan Mietek", "Heniek Dworcowy", "Rysiek Procent", "Stasiek Ławka", "Waldek Puszka", "Kazik Promil", "Edek Kapsel",
		"Lucjan Z Klatki B", "Czesiek Dwa Złote", "Marian Wczorajszy", "Jurek Jeszcze Jeden", "Bolek Korek", "Leszek Lekki Skos", "Profesor Nalewka",
		"Gienek Bez Popity", "Tadek Czkawka", "Władek Na Zeszyt"]

## Charaktery klientów:
##   name, short (opis na karcie), plus / minus (zaleta i wada na karcie), anger (jak szybko się
##   wkurza - mnożnik złych wydarzeń), calm (jak szybko mu przechodzi - nastrój na sekundę
##   w stronę MOOD_REST), share (jak często się trafia).
const TRAITS: Dictionary = {
	"nerwus": {"name": "Nerwus", "short": "Łazi za wami krok w krok, pogania i wchodzi pod nogi.",
			"plus": "dopłaca za szybką robotę (+15%)", "minus": "wkurza się błyskawicznie",
			"anger": 1.8, "calm": 0.03, "share": 1.0, "color": Color(0.93, 0.36, 0.3)},
	"wyluz": {"name": "Wyluzowany", "short": "Stoi z boku i nie przeszkadza. Mało co go rusza.",
			"plus": "+20% czasu na zlecenie", "minus": "napiwek najwyżej symboliczny",
			"anger": 0.5, "calm": 0.12, "share": 1.0, "color": Color(0.35, 0.75, 0.45)},
	"pedant": {"name": "Pedant", "short": "Patrzy na ręce i pilnuje, żeby wszystko stało równo.",
			"plus": "+15% za wszystko na swoim miejscu", "minus": "każda rysa boli go podwójnie",
			"anger": 1.2, "calm": 0.05, "share": 0.9, "color": Color(0.35, 0.55, 0.9)},
	"gadula": {"name": "Gaduła", "short": "Chodzi za wami i gada. Bez przerwy. O wszystkim.",
			"plus": "zadowolony daje na piwo (+10%)", "minus": "zagaduje i plącze się pod nogami",
			"anger": 0.7, "calm": 0.08, "share": 0.9, "color": Color(0.85, 0.6, 0.2)},
	"sknera": {"name": "Sknera", "short": "Stoi w drzwiach i liczy każdą złotówkę.",
			"plus": "za spóźnienie potrąci o połowę mniej", "minus": "szkody liczy x1,5, napiwków nie daje",
			"anger": 1.0, "calm": 0.05, "share": 0.8, "color": Color(0.6, 0.5, 0.35)},
	"pomocny": {"name": "Złota rączka", "short": "Rwie się do pomocy - sam wynosi drobiazgi przed dom.",
			"plus": "wynosi drobne rzeczy za was", "minus": "czasem coś upuści",
			"anger": 0.9, "calm": 0.07, "share": 0.8, "color": Color(0.65, 0.4, 0.8)},
}
## Wyluzowany: tyle razy więcej czasu na zlecenie.
const CALM_TIME: float = 1.2
const TRAIT_ORDER: Array[String] = ["nerwus", "wyluz", "pedant", "gadula", "sknera", "pomocny"]


static func names_for(variant: int) -> Array[String]:
	return [NAMES_ZIOMEK, NAMES_KARK, NAMES_BABCIA, NAMES_GRUBAS, NAMES_NERD, NAMES_TONYA,
			NAMES_SZEF, NAMES_TARYFIARZ, NAMES_TURYSTA, NAMES_WAZNIAK,
			NAMES_JANUSZ, NAMES_INFLU, NAMES_MAFIOZO, NAMES_DZIADEK, NAMES_DILER, NAMES_ZUL][clampi(variant, 0, 15)]


## Losuje klienta (rng zlecenia - u wszystkich graczy ten sam).
static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for v: Dictionary in Pedestrian.VARIANTS:
		total += float(v.get("client_share", v["share"]))
	var r: float = rng.randf() * total
	var variant: int = 0
	for i in Pedestrian.VARIANTS.size():
		r -= float(Pedestrian.VARIANTS[i].get("client_share", Pedestrian.VARIANTS[i]["share"]))
		if r <= 0.0:
			variant = i
			break
	var pool: Array[String] = names_for(variant)
	var look: int = rng.randi_range(1, 999999)
	while variant == ClientLines.DZIADEK and trait_for(look) == "sknera":  # on nie skąpi, on naprawia
		look = rng.randi_range(1, 999999)
	return {"variant": variant, "name": pool[rng.randi_range(0, pool.size() - 1)],
			"look": look, "trait": trait_for(look)}


## Dom z własnym klientem (JobHouse.mission_client): zawsze ta sama osoba w swoich kolorach, charakter zostaje wylosowany.
static func cast(client: Dictionary, kind: String, who: String) -> Dictionary:
	for i in Pedestrian.VARIANTS.size():
		if kind != "" and Pedestrian.VARIANTS[i]["name"] == kind:
			client["variant"] = i
			client["look"] = PedLook.plain_look(i)
			client["name"] = who if who != "" else names_for(i)[0]
	return client


## Charakter z ziarna klienta (bez dodatkowego losowania - starsze zlecenia też go mają).
static func trait_for(look: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash(look * 92821 + 17)
	var total: float = 0.0
	for id: String in TRAIT_ORDER:
		total += float(TRAITS[id]["share"])
	var x: float = r.randf() * total
	for id: String in TRAIT_ORDER:
		x -= float(TRAITS[id]["share"])
		if x <= 0.0:
			return id
	return TRAIT_ORDER[0]


## Charakter klienta ze zlecenia (id z TRAITS).
static func trait_of(job: Dictionary) -> String:
	var c: Dictionary = of(job)
	return String(c.get("trait", trait_for(int(c.get("look", 1)))))


static func trait_info(id: String) -> Dictionary:
	return TRAITS.get(id, TRAITS["wyluz"])


## Klient ze zlecenia (starsze zapisy bez klienta - zastępczy, stały dla tytułu).
static func of(job: Dictionary) -> Dictionary:
	if job.has("client"):
		return job["client"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(job.get("description", "")))
	return roll(rng)
