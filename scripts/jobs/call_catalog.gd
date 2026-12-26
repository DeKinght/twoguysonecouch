class_name CallCatalog
extends RefCounted
## Telefony w trakcie zlecenia (JobCalls): kto dzwoni, czego chce i co mówi na koniec.
##
## KIND: rodzaj zadania. part - nagroda jako część pełnej zapłaty za zlecenie, fine - ile się traci po przegranej
## (też część zapłaty; tylko zakłady), time - czas [s] (w JobCalls dochodzi dojazd), goal - ile trzeba.
## Kwestie są w OFFERS; {item} = rzecz ze zlecenia, {n} = ile, {m} = metry, {rival} = firma konkurencji.

const KINDS: Dictionary = {
	"pilne": {"part": 0.07, "time": 75.0, "goal": 1, "task": "Dowieźcie jako pierwsze: {item}"},
	"paczka": {"part": 0.07, "time": 100.0, "goal": 1, "task": "Zawieźcie paczkę pod wskazany adres"},
	"podwozka": {"part": 0.08, "time": 90.0, "goal": 1, "task": "Podrzućcie panią Halinkę"},
	"klakson": {"part": 0.05, "time": 60.0, "goal": 3, "task": "Zatrąbcie {n} razy pod oknem"},
	"taniec": {"part": 0.04, "time": 60.0, "goal": 5, "task": "Tańczcie razem przez {n} sekund"},
	"numery": {"part": 0.06, "time": 80.0, "goal": 3, "task": "Zróbcie {n} numery: rzut, kosz albo podanie"},
	"zaklad": {"part": 0.08, "fine": 0.04, "time": 50.0, "goal": 3, "task": "Załadujcie {n} rzeczy na pakę"},
	"gladko": {"part": 0.06, "time": 70.0, "goal": 300, "task": "{m} m z ładunkiem, bez dzwona"},
}

## Dzwoniący: podpis na ekranie, portret (assets/ui/telefon) i głos (tel_gada_*).
const PEOPLE: Dictionary = {
	"szef": {"name": "Szef"},
	"szwagier": {"name": "Szwagier"},
	"halinka": {"name": "Pani Halinka"},
	"zenek": {"name": "Zenek spod szóstki"},
	"gwiazda": {"name": "Vanessa (500 tys. obs.)"},
	"rywal": {"name": "{rival}"},
	"klient": {"name": "Klient"},   # zdjęcie i ksywka z karty zlecenia
}

## rodzaj -> [[kto, czego chce, co mówi po udanej robocie, co mówi po wpadce], ...]
const OFFERS: Dictionary = {
	"pilne": [
		["klient", "Słuchajcie, potrzebuję tego NA JUŻ: {item}. Zdążycie, to dorzucam z własnej kieszeni!",
				"Zdążyliście! Kocham was. Nie mówcie nikomu.", "No i po ptakach. Dobra, wieźcie normalnie."],
		["klient", "Teściowa jedzie. Jak nie zobaczy tego na miejscu, to mnie zje: {item}. Szybko!",
				"Weszła, zobaczyła, kiwnęła głową. Żyję!", "Zobaczyła puste miejsce. Módlcie się za mnie."],
		["szef", "Klient się wydziera do słuchawki. To ma być tam pierwsze: {item}. Migiem!",
				"No i pięknie. Premia wpada, zanim zmienię zdanie.", "Za późno. Klient już dzwoni do mojej mamy."],
	],
	"paczka": [
		["halinka", "Złociutcy, podrzućcie mi paczuszkę kawałek dalej. Tylko nie potrząsać i nie wąchać!",
				"Dziękuję! To mój mąż w urnie. Uwielbiał przejażdżki.", "Trudno. Kazik poczeka do jutra, jemu się nie spieszy."],
		["halinka", "Kochani, przy chodniku stoi karton z pierogami dla siostry. Zawieziecie?",
				"Siostra mówi, że trzech brakuje. Na zdrowie!", "Wystygły. Siostra się obraziła. Znowu."],
		["szwagier", "Weźcie paczkę i zawieźcie, gdzie pokażę. Nie pytajcie, co w środku. Nie, no serio, nie pytajcie.",
				"Super. A tykanie to normalne, spoko.", "Eee, dobra. To może nawet lepiej dla was."],
		["zenek", "Kurier zostawił mi paczkę pod złym domem. Ratujcie, w środku jest ŻÓŁW!",
				"Zdzisław cały i zdrowy! Trochę zielony, ale to normalne.", "Zdzisław ruszył pieszo. Będzie za miesiąc."],
	],
	"podwozka": [
		["halinka", "Złociutcy, tramwaj uciekł, a kolana nie te. Podwieźcie mnie kawałek, zapłacę z chusteczki!",
				"Dziękuję, kochani! Jeździcie jak mój Kazik. Kazik jeździł czołgiem.", "Doszłam pieszo. Szybciej było."],
		["halinka", "Kochani, promocja na cukier za kwadrans się kończy! Zabierzecie babcię?",
				"Zdążyłam! Czterdzieści kilo. Wniesiecie na trzecie piętro?", "Cukier wykupiony. Krystyna była pierwsza. Znowu ta Krystyna."],
	],
	"klakson": [
		["szwagier", "Koleś wisi mi dwie stówy i udaje, że śpi. Podjedźcie i zatrąbcie mu {n} razy pod oknem!",
				"HA! Wyskoczył w samych gaciach! Dzięki, mordy.", "Spał jak niemowlę. Moje dwie stówy też śpią."],
		["zenek", "Zaspałem do roboty! To znaczy: jeszcze śpię, dzwonię przez sen. Zatrąbcie {n} razy pod domem!",
				"JEZU! Wstałem! Stoję! Dziękuję!", "Zzzz... co? Która? O nie."],
		["halinka", "Sąsiad od rana wierci w ścianie. Zatrąbcie mu {n} razy, niech zobaczy, jak to jest!",
				"Przestał! Jest cisza. Pieką się drożdżówki.", "Dalej wierci. Chyba już do Chin."],
	],
	"taniec": [
		["gwiazda", "Hejka! Robię rolkę o ludziach pracy. Zatańczcie wszyscy naraz przez {n} sekund, płacę!",
				"Mega! Już piszą, że jesteście memem.", "Dobra, nagrałam gołębie. Też mają sztos ruchy."],
		["szef", "Zakład z księgową, że potraficie tańczyć. {n} sekund, cała ekipa. Nie róbcie mi wstydu!",
				"Księgowa płacze. Ze śmiechu, ale płaci.", "Przegrałem kawę. Kupujecie wy."],
	],
	"numery": [
		["gwiazda", "Potrzebuję kontentu! Zróbcie {n} numery, zanim skończy mi się pamięć w telefonie!",
				"Leci na główną! Oznaczę was, jak zapamiętam nazwę.", "Nuda. Wrzucam makijaż."],
		["szwagier", "Oglądam was z balkonu. {n} porządne numery i stawiam dychę. No, trochę więcej.",
				"Sąsiedzi biją brawo! Jeden nawet wstał.", "Widziałem lepsze rzeczy na weselu u Mariolki."],
	],
	"zaklad": [
		["rywal", "Tu {rival}, widzę, jak się guzdracie. Zakład, że nie załadujecie {n} rzeczy w tym czasie?",
				"Fart. Czysty fart. Forsa leży pod wycieraczką.", "Ha! Dzięki za kasę, amatorzy."],
		["rywal", "Halo, {rival} z tej strony. U nas {n} rzeczy na pakę to rozgrzewka. Dacie radę czy pękacie?",
				"Dobra, dobra. To był mój gorszy dzień.", "Tak myślałem. Pozdrówcie szefa!"],
	],
	"gladko": [
		["szef", "Ubezpieczyciel patrzy na nadajnik w busie. {m} metrów z ładunkiem i ani jednego dzwona. Błagam.",
				"Składka spadła! Pierwszy raz od 2009.", "Usłyszałem to aż w biurze. Składka też."],
		["halinka", "Kochani, założyłam się w kółku różańcowym, że umiecie jeździć. {m} metrów z ładunkiem, bez stłuczki!",
				"Wygrałam koronkę! Szczęść Boże i szerokiej drogi.", "Krystyna się śmieje. Krystyna nigdy się nie śmieje."],
	],
}
