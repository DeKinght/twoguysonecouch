class_name HouseToy
extends StaticBody3D
## Rzecz do zabawy w domu ze zlecenia (na E): worek do bicia, koło fortuny, jednoręki bandyta, organy, drzwi sąsiada, włącznik
## światła... Nie da się jej wynieść i nic od niej nie zależy - jest po to, żeby było śmiesznie.
##
## Stawia je generator (Walk.toy() w tools/buildings/walkin.py, wystrój domów w dressing.py). Host losuje wynik, a każdy gracz
## odgrywa go u siebie, więc wszyscy słyszą i widzą to samo.
##   text  - podpis przy celowniku      sound - dźwięk [plik, głośność dB, zasięg m]
##   hold  - na ile sekund zajęte       say   - co przeczyta ten, kto użył (i stojący obok)
##   move  - ruch modelu: swing (dynda), spin (kręci się wokół Z), turn (wokół Y), slide (wysuwa po Z), press (wciska), flip (wajcha)
##   fx    - dodatek: confetti, paper, flash, snow, alarm, dart, clock

const NEAR: float = 7.0       ## tak blisko trzeba stać, żeby przeczytać cudzy wynik [m]

const KINDS: Dictionary = {
	"swiatlo": {"text": "Zgaś światło", "off": "Zapal światło", "hold": 0.25, "sound": ["domy/pstryk", -4.0, 14.0]},
	"sasiad": {"text": "Zapukaj do sąsiada", "hold": 3.2, "sound": ["domy/pukanie", 0.0, 24.0], "wait": 1.1, "say": [
			"„Nie kupuję!”", "„Ciszej tam z tą kanapą!”", "„Panie, windy pan nie widział?”", "„Zostawcie pod drzwiami.”", "„Nikogo nie ma w domu.”",
			"„A cukier macie?”", "„Dzwonię do administracji. Znowu.”", "„Mój szwagier wniósłby to sam.”", "(ktoś bardzo głośno udaje, że go nie ma)", "„To wy tak tłuczecie od rana?”",
			"„Kod do domofonu? 1234, ale nie mówcie nikomu.”", "(szczeka pies. albo sąsiad)"]},
	"spluczka": {"text": "Spuść wodę", "hold": 4.5, "sound": ["hq/spluczka", -3.0, 18.0]},
	"prysznic": {"text": "Odkręć prysznic", "hold": 8.0, "sound": ["hq/prysznic", -4.0, 20.0], "fx": "water", "say": ["Zimna.", "Bardzo zimna.", "Ciepła była w abonamencie premium."]},
	"pies": {"text": "Pogłaszcz Bardzo Złego Psa", "hold": 2.5, "sound": ["ambient/dog_a", -2.0, 26.0], "say": ["Bardzo Zły Pies pomachał ogonem. Nie mówcie szefowi.", "Pies otworzył jedno oko. Zamknął. Praca skończona.", "Chrapie. Na dwa głosy.", "Lubi was bardziej niż klienta."]},
	"klakson": {"text": "Zatrąb wrakiem", "hold": 1.4, "sound": ["workshop/horn_clown", 0.0, 40.0], "say": ["Klakson działa. Reszta była opcją dodatkową.", "Przebieg: 14 km. W tym tygodniu: 0.", "Radio też gra, ale tylko jedną nutę."]},
	"suszarka": {"text": "Osusz łapy", "hold": 3.0, "sound": ["hq/suszarka", -4.0, 18.0]},
	"domofon": {"text": "Odbierz domofon", "hold": 3.0, "sound": ["domy/domofon", -4.0, 20.0], "wait": 0.8, "say": [
			"„Pizza!” (nikt nie zamawiał)", "„To ja.” (nie wiadomo kto)", "„Pan hydraulik?” „Nie, przeprowadzki.” „To też dobrze.”", "Ktoś oddycha. Potem: „pomyłka”.", "„Ulotki!”"]},
	"telefon": {"text": "Odbierz telefon", "hold": 3.5, "sound": ["ui/tel_odbierz", 0.0, 18.0], "say": [
			"„Halo? Kanapa już wyjechała? To czemu stoi?”", "„Dzień dobry, fotowoltaika.” Odłożone.", "Sygnał zajętości. Uspokaja.", "„Czy rozmawiam z osobą decyzyjną?” Nie.", "„Tu szef. Macie pozdrowienia od pleców.”"]},
	"telefon_zaswiaty": {"text": "Zadzwoń w zaświaty", "hold": 4.0, "sound": ["domy/krysztal", -4.0, 22.0], "say": [
			"„Wszystkie duchy są zajęte. Czas oczekiwania: wieczność.”", "Prababcia pyta, czy jesz.", "„Hieronim kazał przekazać, że krzesło stało w lewo.”", "„Aby rozmawiać z wujkiem, naciśnij krzyż.”"]},
	"radio": {"text": "Pokręć gałką radia", "hold": 5.0, "sound": ["radio/strojenie", -4.0, 20.0], "say": ["„...a teraz komunikat dla przeprowadzających się: plecy prosto.”", "Szum, szum, disco polo, szum.", "„Korek na Głównej. Podobno stoi tam kanapa.”"]},
	"worek": {"text": "Przywal w worek", "hold": 0.7, "sound": ["domy/worek", 0.0, 24.0], "move": ["swing", 0.62, 2.6], "say": [
			"Siła: 12 kg. Komar oddałby mocniej.", "Siła: 87 kg. Worek jest pod wrażeniem.", "Siła: 340 kg! (waga kłamie)", "Siła: 41 kg. Nadgarstek: też 41, na kawałki.", "Siła: tak.", "Siła: 63 kg i jeden palec."]},
	"lokator": {"text": "Zapukaj w kapsułę", "hold": 3.0, "sound": ["emotes/snore", 0.0, 20.0], "wait": 0.9, "say": [
		"„Pięć minut, mamo.”", "„Pół roku tu mieszkam. Nogi wyprostuję we wtorek.”", "Chrapie w rytmie disco.", "„Wynajęte! Śpimy na zmiany!”",
		"„Płacę za ciszę. Osiemdziesiąt złotych za ciszę.”", "Przewrócił się na drugi bok. To zajęło mu kwadrans."]},
	"rybka": {"text": "Pomachaj rybce", "hold": 1.6, "sound": ["emotes/gulp", -4.0, 10.0], "say": ["Rybka ma większy metraż na głowę niż wy.", "Gary zrobił „blub”. To była odmowa.",
		"Gary ogląda serial. Zasłaniacie.", "Rybka udaje, że was nie zna. Zapomni za trzy sekundy naprawdę.", "Czynsz płaci z góry. Skąd ma, nikt nie pyta."]},
	"kapcie": {"text": "Połaskocz stopę", "hold": 2.0, "sound": ["sprzet/pisk_gumy", -2.0, 18.0], "say": ["Zza zasłony: „Jestem na wideorozmowie!”", "Kapeć się poruszył. Potem wrócił do pracy.",
		"„HR się o tym dowie.”", "To nie była stopa. To był drugi lokator."]},
	"silka": {"text": "Zrób serię", "hold": 1.6, "sound": ["domy/worek", -2.0, 18.0], "say": ["Jeden. Wystarczy na ten rok.", "Karnet wygasł w połowie powtórzenia.", "Lustro mówi, że wielki. Lustro kłamie zawodowo.",
		"Trening pleców zaliczony. Teraz druga część: futon.", "Kettlebell patrzy krzywo. Wy patrzycie w podłogę."]},
	"ksiazka": {"text": "Wypożycz książkę", "hold": 1.8, "sound": ["ui/notebook_open", 0.0, 12.0], "say": ["„Jak żyć na 9 metrach”. Stron: dziewięć.", "Łańcuch ma 20 cm. Czyta się na stojąco.",
		"Kolejka oczekujących: 214 osób.", "Ostatnia strona wyrwana. Ktoś wie, jak się kończy, i nie mówi.", "Dedykacja: „Dla żony. Wyprowadziła się na 11 metrów.”"]},
	"widok": {"text": "Wrzuć złotówkę za widok", "hold": 3.2, "sound": ["domy/bandyta", -4.0, 16.0], "wait": 0.8, "say": ["Morze szumi. To kaloryfer.", "Palma się odkleja. Nadal lepiej niż na parking.",
		"Minuta minęła. Dopłata za zachód słońca.", "Za tapetą jest ściana. Za ścianą też ściana.", "Mewa w pakiecie premium.", "Automat wydał resztę: guzik i muszelkę."]},
	"zszywacz": {"text": "Zszyj coś", "hold": 0.9, "sound": ["items/wieko_trzask", 0.0, 24.0], "move": ["bite", 0.24, 0.5], "say": ["KŁAP. Zszyliście powietrze.", "KŁAP. Aplikacja naliczyła 14,99.",
		"Kartka zszyta z ladą. Lada zszyta z kartką. Synergia.", "KŁAP. Palec cały. Tym razem.", "Zszywacz oddał serię. Inwestor by płakał, gdyby był.", "Ocena przejazdu: cztery zszywki na pięć."]},
	"flota": {"text": "Zamów zszywacz", "hold": 2.4, "sound": ["ui/komp_bip", 0.0, 16.0], "say": ["Zszywacz przyjedzie za 47 minut. Stoi metr od was.", "Kierowca Marek anulował zszycie.", "Wzmożony popyt! Mnożnik x9. Zszyjcie śliną.",
		"Wybrano: STAPLR Premium. Ten sam, tylko drożej.", "Najbliższy zszywacz zaciął się w korku. Dosłownie.", "Dzielicie przejazd z dziurkaczem. Nie rozmawia."]},
	"inwestor": {"text": "Uściśnij dłoń inwestorowi", "hold": 1.8, "sound": ["domy/niszczarka", -8.0, 10.0], "say": ["Uścisk papierowy. Umowa też.", "Inwestor milczy. Czyli jak zwykle.", "„Wrócimy do tematu w przyszłym kwartale” - mówi karton.",
		"Dał wam wizytówkę. Jest nią on cały.", "Zapytał o EBITDA. Udajecie, że to pies."]},
	"kulki": {"text": "Zanurkuj po kulkę", "hold": 1.2, "sound": ["domy/kolowrotek", 0.0, 16.0], "say": ["Wyłowiliście: kulkę, klucze i stażystę. Stażysta wrócił.", "Na dnie jest umowa o pracę. Wygasła.", "Ręka z kubkiem prosi o dolewkę.",
		"Coś was złapało za kostkę. To Bartek, od wtorku.", "Tysiąc kulek. Jeden pomysł. Kiepski."]},
	"prezesobot": {"text": "Zapytaj prezesa", "hold": 3.0, "sound": ["ui/tel_gada_gwiazda", -2.0, 18.0], "wait": 0.9, "say": ["„Halo? Słychać mnie? Nie? Świetnie, to wypłat nie będzie.”", "„Jestem myślami z zespołem. Ciałem w basenie.”",
		"„Zróbmy pivot. Nie, nie wiem, w co. W lewo.”", "„Kanapy? Uber dla kanap! Zapiszcie to!”", "„To nie szum morza, to... zakłócenia.”", "Obraz się zaciął. Mina prezesa też."]},
	"placz": {"text": "Popłacz sobie", "hold": 4.0, "sound": ["hq/prysznic", -10.0, 12.0], "say": ["Dziesięć minut minęło. Proszę płakać dalej przy biurku.", "Chusteczka: dwa dolary. Łzy: bez VAT-u.", "Chmurka popłakała razem z wami. Zespołowo.",
		"Ulżyło. Kanapa nadal waży 60 kilo.", "Zajęte! Kadry też mają uczucia. Kto by pomyślał."]},
	"platki": {"text": "Nasyp sobie płatków", "hold": 2.0, "sound": ["emotes/clap", -14.0, 10.0], "say": ["Chrupie. To chyba były zszywki.", "Bogate w żelazo. Bardzo dosłownie.", "Mleka brak. Mleko ma inwestor.", "Płatki czekoladowe, rocznik 2019. Nuty kartonu.", "To jest wasza premia. Smacznego."]},
	"krytycy": {"text": "Zapytaj krytyków o zdanie", "hold": 2.4, "sound": ["emotes/exhale_nose", 2.0, 16.0], "say": ["Pięć oczu przewróciło się naraz. Zero gwiazdek.", "„Ten chwyt od spodu? Wtórny.”", "„Doceniamy odwagę. Nie doceniamy reszty.”",
		"Najmniejsze oko mrugnęło. To najlepsza recenzja w tym roku.", "„Kombinezon: ironiczny? Nie? Ojej.”"]},
	"pralnia": {"text": "Wypierz pieniądze", "hold": 5.0, "sound": ["hq/suszarka", -3.0, 20.0], "move": ["spin", 0.0, 4.2], "wait": 3.6, "say": ["Wyprane. Pachną lawendą i paragrafem.", "Program: delikatne, 30 stopni, bez faktury.",
		"Jedna stówka się zbiegła. Teraz to pięćdziesiątka.", "Skarbówka lubi to dzieło. Bardzo. Zadają pytania.", "Kolorowe z kolorowymi, lewe z lewymi."]},
	"turysta": {"text": "Przyjrzyj się rzeźbie", "hold": 2.0, "sound": ["emotes/sniff", 0.0, 10.0], "say": ["Jak żywy. Nawet śmierdzi hot dogiem.", "Czy on przed chwilą nie stał inaczej?", "Tabliczka: „nie karmić”.",
		"Puls: 74. Świetny detal.", "Mrugnął. NIE. Tak. Nie?"]},
	"niewidzialny": {"text": "Dotknij rzeźby", "hold": 2.0, "sound": ["items/szust", 0.0, 12.0], "say": ["Mięśnie jak z marmuru. Chyba.", "Alarm milczy. On też jest niewidzialny.", "Zimny. I trochę obrażony.",
		"To było ucho. Mamy nadzieję.", "Dwa miliony dolarów i nadal nikt nie wie, gdzie ma twarz."]},
	"kowadlo": {"text": "Szturchnij kowadło", "hold": 3.0, "sound": ["items/wieko_skrzyp", 0.0, 26.0], "move": ["swing", 0.16, 3.0], "say": ["Trzyma jedna nitka. I ubezpieczenie.", "Tytuł: „Suspens”. Działa.", "Skrzypnęło. Krzyżyk na podłodze jest dla was.",
		"Artysta mówi, że spadnie w czwartek. Nie powiedział, w który."]},
	"aukcja": {"text": "Podbij cenę", "hold": 1.6, "sound": ["domy/odbij", 3.0, 26.0], "fx": "bid", "say": ["Kto da więcej? Wy. Zawsze wy.", "Podbiliście własną ofertę. Klasyka.", "Sprzedane! Nie wiadomo co, ale sprzedane!",
		"Pan w kombinezonie licytuje cegłą. Akceptujemy cegły.", "Po raz pierwszy, po raz drugi, po raz czynsz...", "Ktoś się podrapał. Gratulujemy zakupu."]},
	"sklepik": {"text": "Kup pamiątkę", "hold": 2.0, "sound": ["domy/dzwonek", -2.0, 14.0], "say": ["Puszka oddechu: 300 dolarów. Otwarta. Przepadło.", "Kula śnieżna z niczym w środku. Limitowana.", "Kubek „I paid $40”. Kosztował 45.",
		"Magnes z bananem. Banan prawdziwy. Był.", "Torba na pustkę. Wchodzi cała."]},
	"wymiana": {"text": "Wymień dzieło na świeże", "hold": 1.8, "sound": ["sprzet/tasma", -2.0, 16.0], "say": ["Nowy banan, nowa taśma, ta sama cena: 120 tysięcy.", "Stare dzieło zjedzone. Konserwacja zakończona.", "Kustosz mówi: pod kątem 37 stopni. Inaczej to owoc.",
		"Skórka idzie do kosza. Kosz też jest na sprzedaż.", "Czwartek. Sztuka znowu dojrzała."]},
	"rodeo": {"text": "Ujeżdżaj kanapę", "hold": 5.0, "sound": ["items/wieko_skrzyp", 2.0, 24.0], "move": ["rodeo", 0.34, 4.6], "wait": 4.2, "say": ["Wynik: 3 sekundy. Rekord Zenka wisi. Zenek też.", "Kanapa wygrała. Jak zawsze.", "Nosicie je codziennie. Dziś ona niosła was.",
		"Lejce zostały w ręku. Reszta poleciała.", "Kręgosłup zgłosił sprzeciw. Odrzucony."]},
	"didzej": {"text": "Zamów kawałek", "hold": 4.0, "sound": ["emotes/disco", -4.0, 24.0], "fx": "drop", "say": ["Didżej pokazał kciuk. Nie słyszał ani słowa.", "„To dla ekipy od mebli!” - i puścił to samo.", "Jego największy hit: „Pralka na wirowaniu”.",
		"Powiedzieliście mu, że zamykają. Podgłośnił.", "Konsoli już nie ma? On jeszcze nie wie."]},
	"mark": {"text": "Powiedz mu, że zamknięte", "hold": 2.6, "sound": ["emotes/whistle", -4.0, 16.0], "say": ["Mark nie słyszy. Mark CZUJE.", "Tańczy od 1998. Wtedy też mówili, że zamykają.", "„Jeszcze jeden kawałek” - od 25 lat.",
		"Zakręcił się i wskazał na was. To zaszczyt.", "Mark: „To jest mój dom. Dosłownie, eksmisja była w marcu.”"]},
	"bramkarz": {"text": "Spytaj bramkarza", "hold": 2.4, "sound": ["emotes/exhale_nose", 0.0, 12.0], "say": ["„Masz na liście?” Nie masz. „Kanapa ma. Kanapa wchodzi.”", "„W tych butach?” Spojrzał na wasze buty. Długo.", "„Klub zamknięty.” A pan? „Ja otwarty.”",
		"Odmówił wejścia inwestorowi, komornikowi i własnej mamie.", "„Nie wpuszczam. Wypuszczam też niechętnie.”"]},
	"dymiarka": {"text": "Włącz dymiarkę", "hold": 6.0, "sound": ["sprzet/dmuchawa", -4.0, 22.0], "fx": "smoke", "say": ["To sztuka, nie pożar. Na razie.", "Pachnie truskawką i pozwem.", "Nic nie widać. Czyli jak co sobotę.", "Dym zasłonił mankamenty. Wszystkie. Was też."]},
	"drink": {"text": "Ostatnia kolejka", "hold": 2.2, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["„Sofa Sour”. Smakuje jak tapicerka. Drogą tapicerką.", "„Bloody Kyle”. Kyle prosi o oddanie.", "„Old Landlord”: gorzki i podnosi cenę co miesiąc.",
		"Woda z kranu: 16 dolarów. Ale jaki kran!", "Sześć słomek, jeden koktajl. Trzy z nich to rurki od pralki."]},
	"znalezione": {"text": "Pogrzeb w rzeczach znalezionych", "hold": 2.0, "sound": ["items/szust", 0.0, 12.0], "say": ["Sztuczna szczęka. Ugryzła.", "Lewy kalosz. Prawy przyjeżdża tylko w piątki.", "Peruka, puchar i pozew. Ktoś miał wieczór.",
		"Czyjeś kluczyki. Do kosiarki. Ma alarm.", "Godność: wyprzedana. Dostawa niepewna."]},
	"zal": {"text": "Kup coś w automacie", "hold": 2.6, "sound": ["domy/bandyta", -3.0, 16.0], "wait": 1.0, "say": ["Wypadł fałszywy numer telefonu. Numer do was.", "Odwaga (używana). Pół opakowania.", "Cofnięcie SMS-a: 50 dolarów. Ex już przeczytała.",
		"Miętówki. Pierwsza dobra decyzja tej nocy.", "Automat zjadł monetę i westchnął."]},
	"bimber": {"text": "Skosztuj z kranika", "hold": 2.4, "sound": ["emotes/gulp", 2.0, 14.0], "say": ["Widzicie dźwięki. Kolor E-dur jest fioletowy.", "98 procent mocy, dwa procent żalu.", "Kieliszek wyżarło. Dobry rocznik: wtorek.", "Czyści silniki, sumienia i przełyk.", "Zenek po tym mówił po duńsku. Przez tydzień."]},
	"szef_boks": {"text": "Przywal szefowi", "hold": 1.1, "sound": ["domy/worek", 2.0, 26.0], "move": ["wobble", 0.62, 3.4], "say": ["Wstał. Zawsze wstaje. Jak w poniedziałek.", "„Porozmawiamy o tym na ocenie rocznej.”", "Krawat bez zmian. Ego też.", "Terapia: 120 za godzinę. To: za darmo.",
		"Premia przepadła. Było warto.", "Wanda: „Biodrem! BIODREM!”"]},
	"gruszka": {"text": "Bij w gruszkę", "hold": 0.28, "sound": ["domy/worek", -6.0, 18.0], "move": ["speed", 0.95, 1.4], "say": ["Tak-tak-tak-tak.", "Gruszka oddała.", "Rocky robił to szybciej. I pod muzykę.", "Rytm: pralka z butem w środku."]},
	"szafka": {"text": "Zapukaj w szafkę", "hold": 2.6, "sound": ["domy/pukanie", 2.0, 18.0], "move": ["rattle", 0.014, 2.4], "wait": 1.1, "say": ["(ze środka) „Czy Wanda już poszła?”", "(ze środka) „Zajęte.”", "(ze środka) „Robię deskę. Pionowo.”", "(ze środka) „Macie może drugie skarpety?”",
		"(ze środka) „To nie jest moja szafka. To długa historia.”"]},
	"sauna": {"text": "Polej kamienie", "hold": 6.0, "sound": ["items/syk", 3.0, 20.0], "fx": "smoke", "wait": 1.2, "say": ["„Za zimno” - pan w środku, bordowy.", "Siedzi tu od wtorku. Nie pamięta którego.", "112 stopni. Klucz do szafki się stopił.", "„Zamknijcie drzwi, bo ucieka!” Drzwi są zamknięte.",
		"Zapytał, kto jest prezydentem. Zmartwił się."]},
	"balia": {"text": "Zanurz rękę w lodzie", "hold": 2.2, "sound": ["items/chlust", 0.0, 16.0], "say": ["Ręka wróciła. Czucie wróci w czwartek.", "Na dnie ktoś trzyma się za kostkę. Nieważne czyją.", "Kaczka patrzy bez współczucia. Kwa.", "Skurczyło się. Zegarek też.", "Regeneracja: 100%. Godność: pływa obok."]},
	"gainz": {"text": "Kup coś na masę", "hold": 2.6, "sound": ["domy/bandyta", -3.0, 16.0], "wait": 1.0, "say": ["Surowe jajko. Automat życzy odwagi.", "Jajko starsze. Coś w nim zapukało.", "Pot (light). Gazowany.", "Szyja za 400: rozmiar niedostępny od 2003.", "Baton 40 g białka i 41 g klejnotów."]},
	"szejk": {"text": "Wypij szejka", "hold": 2.4, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["Smak: kreda z nutą ściany.", "Zielone. Nie pytajcie, co było zielone.", "Sześć jajek duszkiem. Siódme się broniło.", "Urósł biceps. Lewy. Tylko lewy."]},
	"trenerka": {"text": "Zapytaj trenerkę o radę", "hold": 2.6, "sound": ["emotes/whistle_hey", -2.0, 18.0], "say": ["Wanda: „Ja w twoim wieku nosiłam pianino. Pod górę. W zębach.”", "Wanda: „To nie ból, to charakter wychodzi!”", "Wanda: „Kanapę nosi się z nóg, a nie z narzekania!”",
		"Wanda: „Jeszcze jedno! …I jeszcze sweter byś ubrał.”", "Wanda: „Płaczesz? Dobrze. To kardio.”"]},
	"biegacz": {"text": "Powiedz mu, że zamknięte", "hold": 2.4, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["„Jeszcze… pięć… minut…” (od stycznia)", "Nie może przestać. Guzik STOP jest za daleko.", "„Którędy… na… Florydę?”", "Zegarek mówi, że minął Meksyk.", "Karnet skończył mu się w marcu. On nie."]},
	"turbo": {"text": "Wciśnij TURBO", "hold": 0.8, "sound": ["sprzet/korba", 2.0, 20.0], "fx": "turbo", "say": ["Szybciej! Kto to projektował?", "Turbo. Naklejka „nie wciskać” odpadła.", "Bieżnia zawyła z radości.", "Kolega na pasie będzie wam wdzięczny."]},
	"jet": {"text": "Leć prywatnie", "hold": 2.2, "sound": ["sprzet/migawka", 2.0, 18.0], "fx": "flash", "say": ["Lecicie! Do ściany. Klasą biznes.", "Turbulencje: ktoś kopnął dyktę.", "Chmury za 4,99. Wodolot byłby droższy.", "„Dziękujemy za wybranie płyty wiórowej.”"]},
	"boty": {"text": "Kup lajki", "hold": 2.4, "sound": ["sprzet/banknoty", 0.0, 16.0], "say": ["+5000 lajków od pana Botka i jego 4999 braci.", "Telefon nr 17 napisał: „pomocy”.", "Boty pytają, czy wy też jesteście boty.", "Zasięgi wzrosły. Rachunek za prąd też."]},
	"brunch": {"text": "Zjedz tosta", "hold": 2.4, "sound": ["emotes/burp", 0.0, 14.0], "wait": 0.9, "say": ["Awokado smakuje farbą. Bo to farba.", "Syrop klonowy skleił zęby. Klej kontaktowy, 5 sekund.", "Croissant z 2021. Rocznik wybitny.", "Tost okazał się gąbką. Nadal lepszy niż wasz obiad."]},
	"mleko": {"text": "Zamieszaj płatki", "hold": 2.4, "sound": ["items/chlust", 0.0, 18.0], "say": ["Chrupie. Z jacuzzi nie powinno nic chrupać.", "Gość mówi, że siedzi tu od imprezy. Od której - nie mówi.", "Mleko 2%. Reszta to goście.", "Znaleźliście łyżkę. I czyjś kolczyk. I czyjś ząb.", "Sponsor kazał uśmiechać się przy żuciu."]},
	"karton": {"text": "Zapozuj z influencerką", "hold": 2.2, "sound": ["sprzet/migawka", 2.0, 18.0], "fx": "flash", "say": ["To karton. Dwanaście tysięcy osób jeszcze nie zauważyło.", "Na zdjęciu wyszła lepiej niż ty. I to ONA jest z tektury.", "Karton nie mruga. Oryginał też nie, to przez rzęsy.", "Mąż rozmawia z nią dłużej niż z żoną.", "Ma umowę na trzy reklamy. Karton. Ty nie masz żadnej."]},
	"maz": {"text": "Zagadaj do męża", "hold": 2.6, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["„Trzymam światło od rana. Ona poszła o dziesiątej.”", "„Kiedyś byłem prawnikiem.”", "„Czy mój cień jest w kadrze? Mój cień nigdy nie jest w kadrze.”", "„Zdjęcie nr 4012. To było prawie to.”", "„Kolacja? Tak, fotografowałem kiedyś kolację.”"]},
	"asystentka": {"text": "„Alexis, zrób klimat”", "hold": 4.0, "sound": ["emotes/disco", -8.0, 16.0], "fx": "party", "say": ["Alexis: „Zamówiłam 40 kilo cukinii.”", "Alexis: „Nie znam słowa »proszę«. Wy najwyraźniej też.”", "Alexis: „Nastrój: rozwód. Włączam saksofon.”", "Alexis: „Słyszałam wszystko. Od 2019.”"]},
	"roza": {"text": "Powąchaj różę", "hold": 1.6, "sound": ["emotes/sniff", 0.0, 10.0], "say": ["Pachnie folią i ambicją.", "100% poliester. Uczucia też.", "Pszczoła w środku jest prawdziwa. I rozczarowana."]},
	"kwestia": {"text": "Wciśnij guzik dla publiczności", "hold": 4.4, "sound": ["domy/pstryk", 4.0, 14.0], "fx": "cue", "say": ["Publiczność czuje to, co na tablicy.", "Reżyseria łez: 49,99.", "Emocje z puszki, ale świeżej.", "Wdowa prosi o bis."]},
	"mowa": {"text": "Poproś o przemówienie", "hold": 3.4, "sound": ["sprzet/megafon", -4.0, 24.0], "say": ["„Gary był jak drukarka: nikt nie wiedział, czemu przestał.”", "„Zostawił po sobie żonę, psa i otwarty kran.”", "„Był dobrym człowiekiem. Czytam z kartki, nie znałem go.”",
		"„Kochał życie. Bez wzajemności.”", "„Jego ostatnie słowa: »patrzcie, umiem na jednej nodze«.”", "„Pamiętajmy go takim, jakim był na zdjęciu z dowodu.”", "„A teraz minuta ciszy. Reklamy po przerwie.”"]},
	"zalobnik": {"text": "Zagadaj do żałobników", "hold": 2.6, "sound": ["emotes/sniff", 0.0, 12.0], "say": ["„Znałam go dobrze. Kto to był?”", "„To nie jest zwiedzanie browaru?”", "„Płaczę zawodowo. Pięćdziesiąt za godzinę, łzy osobno.”", "„Ciii! On śpi.” Pokazuje na sąsiada. Chyba.",
		"„Przyszłam na bufet.”", "„Piękna uroczystość. Lepsza niż jego wesele.”"]},
	"bufet": {"text": "Poczęstuj się", "hold": 2.4, "sound": ["emotes/burp", 0.0, 14.0], "wait": 0.8, "say": ["Tort w kształcie trumny. Nadzienie: niespodzianka.", "Kanapka z żalem. I z tuńczykiem.", "Krewetki pamiętają poprzedniego klienta.", "Poncz mocny. Balsamista polecił.", "Zjadłeś nagrobek z marcepanu. Czyjś."]},
	"pamiatki": {"text": "Obejrzyj pamiątki", "hold": 2.0, "sound": ["sprzet/banknoty", 0.0, 14.0], "say": ["Kubek „Najlepszy świętej pamięci tata”.", "Piankowy palec: „WDOWA NR 1”.", "Gary z kiwającą głową. Kiwa bardziej niż oryginał.", "Koszulka z trasy koncertowej: jedna data.", "Magnes na lodówkę. Lodówka też po kimś."]},
	"kawa_urna": {"text": "Zrób sobie kawę", "hold": 2.6, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["To nie była kawa. To był Harold.", "Kawa. Chyba. Ma nutę dębu.", "Cukier, śmietanka, wujek. Jedna łyżeczka.", "Instrukcja: „lewa kawa, prawa Harold”. Czyja lewa?"]},
	"reka": {"text": "Uściśnij dłoń", "hold": 3.0, "sound": ["items/szust", 2.0, 18.0], "move": ["rise", 0.46, 2.8], "say": ["Zimna. Ale mocny uścisk.", "Pokazała kciuk. Obsługa klienta wzorowa.", "Prosi o jeszcze pięć minut.", "Wcisnęła wam wizytówkę. Sprzedaje ubezpieczenia."]},
	"karawan": {"text": "Zatrąb karawanem", "hold": 4.8, "sound": ["workshop/horn_melody", 2.0, 45.0], "fx": "hearse", "say": ["Od zera do sześciu stóp w cztery sekundy.", "Hydraulika działa. Klient też podskoczył.", "Ostatnia jazda. Z basem.", "Sąsiad się przeżegnał. Drugi zaklaskał."]},
	"kotlet": {"text": "Zwędź kotleta", "hold": 2.2, "sound": ["emotes/gulp", 0.0, 14.0], "say": ["Było czterdzieści trzy. Jest czterdzieści dwa. Ona WIE.", "Chrupie jak dowód rzeczowy.", "Przesunęliście resztę, żeby nie było widać. Widać.", "W środku był drugi kotlet. Szacunek.", "Panierka na wąsach. Wytrzyjcie przed 18."]},
	"ziec": {"text": "Pogadaj z zięciem", "hold": 2.8, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["„Stoję na czatach. Jak zobaczę beret, gwiżdżę.”", "„Kanapa? Jaka kanapa. Ja tu tylko mieszkam.”", "„Ona liczy kotlety. I ślady. I moje błędy.”", "„Portret? Nie patrz. Jak nie patrzysz, to się zbliża.”", "„Jak zadzwoni, mów, że odkurzasz. ZAWSZE odkurzam.”", "„Dwanaście lat czekam na ten dzień. Bierzcie wszystko.”"]},
	"klaksony": {"text": "Zagraj na klaksonach", "hold": 5.0, "sound": ["workshop/horn_melody", 3.0, 45.0], "fx": "organ", "say": ["Koncert na sześć klaksonów i jedną pretensję.", "Ktoś z ulicy odtrąbił. Mamy sekcję dętą.", "Pies wyje w tercji. Ma słuch.", "Utwór: „Zielone już było”. Kompozytor nieznany, wściekły.", "Kierowca z trzeciego rzędu prosi o bis. Palcem."]},
	"grzybek": {"text": "Naciśnij STOP", "hold": 2.4, "sound": ["domy/alarm", -6.0, 24.0], "say": ["Zgniatarka nie zna tego słowa.", "Zielony: jedź. Czerwony: jedź szybciej.", "Taśma westchnęła. I pojechała dalej.", "Kabel od guzika kończy się metr dalej. W trawie.", "Szef: „To dla ubezpieczyciela. Działa na niego.”"]},
	"strajk": {"text": "Zapytaj, o co strajk", "hold": 2.8, "sound": ["emotes/clap", -2.0, 20.0], "say": ["„O ciasto! I o fotele! W tej kolejności!”", "„Strajkujemy od 1989. Nikt nie zauważył.”", "„Kiełbaskę? Solidarnościową?”", "„Sejf wywożą? To z czego nam nie zapłacą?”", "„Precz z poniedziałkiem! Poniedziałek precz!”"]},
	"zupa": {"text": "Poproś o zupę", "hold": 2.6, "sound": ["emotes/gulp", 0.0, 14.0], "say": ["„Czerwona czy zielona? Smakują tak samo.”", "„Dokładka jest karą, nie nagrodą.”", "Drożdżówka odbiła się od lady. Dwa razy.", "„Od tej zupy jeszcze nikt nie narzekał. Drugi raz.”", "Chochla stoi pionowo. Zupa ma charakter."]},
	"spioch": {"text": "Obudź go (spróbuj)", "hold": 3.0, "sound": ["emotes/snore", 2.0, 20.0], "say": ["„Jestem na nadgodzinach” - mruknęła gazeta.", "Chrapie w rytmie prasy.", "„Zmiana? Zmień mnie na lewy bok.”", "Norma snu: wyrobiona w 240%.", "But drgnął. To znaczy „nie”."]},
	"sekretarka": {"text": "Zapytaj sekretarkę", "hold": 2.8, "sound": ["ui/tel_gada_halinka", -2.0, 16.0], "say": ["„Pan prezes jest zajęty byciem ze złota.”", "„Proszę wziąć numerek. Numerki się skończyły.”", "„Sejf? Szyfr zna tylko prezes. I ja. I kurier.”", "„Windą towarową proszę. Schody są dla ludzi z planem.”", "„Tak, tak… nie, nie… to pomyłka, ale miła.”"]},
	"wozek_ziemniaki": {"text": "Zajrzyj do wózka", "hold": 2.2, "sound": ["emotes/exhale", 0.0, 12.0], "say": ["Ziemniaki. Śpią. Ciii.", "Trzy pokolenia i dwadzieścia kilo irgi.", "Jeden ma oczy po dziadku.", "Beczka obok bulgocze. Kapusta też ma marzenia.", "Kartka: „Nie budzić przed niedzielą”."]},
	"garnek": {"text": "Zamieszaj w garze", "hold": 2.2, "sound": ["emotes/gulp", -2.0, 14.0], "say": ["Dwieście czternaście pierogów. Jeden mrugnął.", "Łyżka stoi sama. Od środy.", "Babcia z salonu: „Nie za szybko, bo się obrażą!”", "Bulgocze w tonacji dur.", "Gar na pułk wojska. Pułk nie dał rady."]},
	"reklamowki": {"text": "Wyjmij reklamówkę", "hold": 1.6, "sound": ["items/szust", 0.0, 14.0], "say": ["W środku była reklamówka. W niej reklamówka.", "Sklep z tej reklamówki zamknęli w 1996.", "Wyjęliście jedną. Przybyły dwie. Fizyka.", "Zaszeleściło w całym domu. Siedem kotów spojrzało.", "Limitowana edycja: „Pewex”. Babcia wycenia ją na dom."]},
	"tort": {"text": "Zjedz kawałek (z której strony?)", "hold": 2.4, "sound": ["emotes/burp", 0.0, 14.0], "wait": 0.8, "say": ["Jej połówka: malina i triumf.", "Jego połówka: sucha. Jak rozmowy.", "Trafiliście w pana młodego. Marcepan. Z goryczką.", "Piła do metalu w biszkopcie. Klasyczna technika.", "Tort z 2017. Tak samo świeży jak uczucia."]},
	"motor": {"text": "Odpal maszynę", "hold": 3.2, "sound": ["workshop/horn_melody", 3.0, 40.0], "fx": "confetti", "say": ["Silnik gra melodyjkę z lodziarni. To jej strona.", "Brokat w gaźniku. Dużo brokatu.", "Od połowy do przodu: bunt. Od połowy do tyłu: stokrotki.", "Kokardki trzymają się lepiej niż małżeństwo.", "Osiemset centymetrów i jedna łezka. Jego."]},
	"gacha": {"text": "Wylosuj zwierzaka", "hold": 3.2, "sound": ["domy/bandyta", -2.0, 18.0], "move": ["spin", 0.0, 2.2], "wait": 2.2, "say": ["W kapsułce: karteczka „wyszedł na chwilę”.", "Gratulacje! Kamień. Ma na imię Darek.", "Chomik. A nie, to był kłaczek. A nie, to był chomik.", "Jajko. Instrukcja: „czekać i żałować”.", "Kapsułka zasyczała. Oddajcie ją. Szybko.", "Złota rybka w wersji „do samodzielnego montażu”."]},
	"klient_fryzjer": {"text": "Zagadaj do klienta", "hold": 2.6, "sound": ["emotes/exhale", 0.0, 14.0], "say": ["„Co? Dziewięć dolarów. U ludzi biorą czterdzieści.”", "„Poproszę na pudla. Króciutko po bokach.”", "„Pani od psów rozumie mnie jak nikt.”", "„Dostałem na koniec smakołyk. I naklejkę.”", "„Nie, nie gryzę. No chyba że maszynka szarpie.”"]},
	"agentka": {"text": "Zapytaj o cenę", "hold": 2.8, "sound": ["ui/tel_gada_halinka", -2.0, 16.0], "say": ["„Dwór ma duszę! Dokładnie jedną, siedzi na strychu.”", "„Zimno? To klimatyzacja. Proszę nie pytać, gdzie wtyczka.”", "„Poprzedni właściciele nie wyszli… z długów! Z długów.”",
		"„Duch jest w cenie. Zwrotu ducha nie przyjmujemy.”", "„Ciasteczko? Jedno. Te w kształcie palca są… w kształcie palca.”", "„Sprzedany! A nie, to był krzyk.”"]},
	"paszcza": {"text": "Dorzuć rachunek do ognia", "hold": 2.2, "sound": ["emotes/burp", 5.0, 26.0], "wait": 0.7, "fx": "fire", "say": ["Kominek zjadł rachunek za prąd. Beknął ulgą.", "Smakowało. Prosi o fakturę, najlepiej z VAT-em.", "Zielony ogień: ekologiczny. Chyba. Raczej nie.", "Policzcie palce. Nadal dziesięć? To dopłata.", "Ząb trzonowy zgrzytnął. Trafił się podatek od deszczu."]},
	"donikad": {"text": "Zajrzyj do garderoby", "hold": 4.6, "sound": ["items/wieko_skrzyp", 3.0, 22.0], "move": ["hinge", 1.9, 4.4], "wait": 1.0, "say": ["Mur. Za murem ktoś mrugnął.", "Garderoba na jedną koszulę. Zamurowaną.", "Zza cegły: „Zajęte od 1911!”", "Architekt mówił, że to „przestrzeń do interpretacji”.", "„Czy moglibyście podać mi kanapkę? Płaską?”"]},
	"piatka": {"text": "Przybij piątkę ścianie", "hold": 1.2, "sound": ["wlamanie/kapec", 0.0, 16.0], "say": ["PLASK. Ściana ma lepszy chwyt niż wy.", "Trzecia ręka pokazała rogi. Szanuje metal.", "Ręka trzyma szalik od 1902. Nikt nie wrócił.", "Uścisk dłoni bez reszty ciała. Jak na rozmowie o pracę."]},
	"waga": {"text": "Stań na wadze", "hold": 2.0, "sound": ["ui/komp_bip", 0.0, 12.0], "say": ["Waga: „Jeden na raz, proszę.”", "82 kg. Z butami. Buty ważą 20.", "Waga pokazuje „OJ”.", "60 kg na oko. Drugie oko mówi 95."]},
	"gong": {"text": "Uderz w gong", "hold": 2.0, "sound": ["items/gong", 2.0, 40.0], "move": ["swing", 0.7, 3.0], "say": ["RUNDA PIERWSZA! Ty kontra pianino.", "Runda druga. Pianino prowadzi.", "Koniec rundy. Wygrały schody."]},
	"gong_sukcesu": {"text": "Uderz w gong sukcesu", "hold": 2.4, "sound": ["items/gong", 2.0, 40.0], "move": ["swing", 0.7, 3.0], "fx": "confetti", "say": ["Sprzedaż! (zszywacza, używanego)", "Runda finansowania zamknięta. Na klucz.", "Sukces! Kto teraz posprząta konfetti?"]},
	"dzwon": {"text": "Zadzwoń", "hold": 2.0, "sound": ["items/gong", -2.0, 34.0], "move": ["swing", 0.7, 3.0], "say": ["Ostatnia kolejka!", "Ding dong. Nikt nie przyszedł.", "Wszyscy na pokład! Kanapa pierwsza."]},
	"dzwonek_trumna": {"text": "Zadzwoń (gdybyś się obudził)", "hold": 2.4, "sound": ["items/gong", -4.0, 30.0], "move": ["swing", 0.7, 3.0], "say": ["Coś w trumnie odpukało. Albo to rura.", "Instrukcja: „Dzwonić trzy razy. Potem też nikt nie otworzy.”", "Klient nie zgłasza zastrzeżeń."]},
	"kolo": {"text": "Zakręć Kołem Pivotów", "hold": 5.0, "sound": ["domy/kolo", 0.0, 24.0], "move": ["spin", 0.0, 4.2], "wait": 4.2, "say": [
			"PIVOT: Uber dla kanap.", "PIVOT: kanapa w chmurze.", "PIVOT: zszywacze, ale na abonament.", "PIVOT: sztuczna inteligencja do noszenia pralek.", "PIVOT: zwolnić wszystkich. Znowu.",
			"PIVOT: kupić drugiego jednorożca.", "PIVOT: normalna praca.", "PIVOT: jeszcze jedno koło."]},
	"bandyta": {"text": "Zagraj (tylko dla zabawy)", "hold": 3.8, "sound": ["domy/bandyta", 0.0, 22.0], "move": ["", 0.0, 0.0], "wait": 3.0, "say": [
			"KANAPA • KANAPA • SCHODY. Tak blisko!", "Trzy wisienki! Wygrywasz: nic, ale z klasą.", "7 • 7 • 6. Klasyk.", "Automat zjadł monetę i beknął.", "PIWO • PIWO • PIWO. Wygrana była, ale się wylała."]},
	"konfetti": {"text": "Naciśnij guzik", "hold": 1.6, "sound": ["sprzet/konfetti", 0.0, 34.0], "move": ["press", 0.03, 0.4], "fx": "confetti"},
	"tajny_guzik": {"text": "Naciśnij tajny guzik prezesa", "hold": 3.2, "sound": ["domy/niszczarka", 0.0, 24.0], "move": ["press", 0.03, 0.4], "fx": "paper", "say": ["Dokumenty zniszczone. Których dokumentów?", "Niszczarka: 1. Komornik: 0.", "To była lista płac. Krótka."]},
	"alarm": {"text": "NIE NACISKAĆ", "hold": 4.5, "sound": ["domy/alarm", -2.0, 45.0], "move": ["press", 0.03, 0.4], "fx": "alarm", "say": ["To była instalacja artystyczna pt. „Alarm”. 2023, syrena, wstyd.", "Brawo. Jesteś teraz częścią wystawy.", "Ochrona już biegnie. Ma zakwasy, będzie jutro."]},
	"mobil": {"text": "Rozkręć sztukę", "hold": 1.0, "sound": ["items/szust", -4.0, 14.0], "move": ["turn", 9.0, 6.5]},
	"banan": {"text": "Podziwiaj banana", "hold": 1.5, "sound": ["emotes/sniff", 0.0, 10.0], "say": ["Wart 120 tysięcy. Wczoraj był drugi, ale Zenek był głodny.", "Pachnie sztuką. I trochę bananem.", "Autor wymienia go co wtorek. Taśma jest oryginalna."]},
	"ksiega": {"text": "Zajrzyj do księgi", "hold": 1.5, "sound": ["ui/notebook_open", 0.0, 10.0], "say": ["„Piękna uroczystość. Dobre pierogi. 5/5.”", "„Wrócę na pewno.” Podpis: wszyscy.", "„Nic nie rozumiem, ale drogo.”", "„Szukałem toalety.” 14 takich wpisów."]},
	"organy": {"text": "Zagraj na organach", "hold": 6.0, "sound": ["domy/organy", 2.0, 45.0], "fx": "organ", "say": ["Zagrałeś jedyny utwór, jaki znasz. Pasował.", "Wszystkie świece przygasły. Teatralnie.", "Ktoś z tylnej ławki klaszcze. Ławka jest pusta."]},
	"czaszka": {"text": "Zapal świeczkę i zapytaj", "hold": 4.0, "sound": ["domy/krysztal", -2.0, 24.0], "say": ["Duchy mówią: „Lewy bok wyżej”.", "Duchy mówią: „Nie przez okno”.", "Duchy mówią: „To nie my. To Hieronim”.", "Duchy milczą. Są obrażone o fotel."]},
	"kukulka": {"text": "Popędź kukułkę", "hold": 3.4, "sound": ["domy/kukulka", 0.0, 26.0], "move": ["slide", 0.16, 3.0], "say": ["Kukułka wyszła, popatrzyła i wróciła.", "Kuku. Czyli piętnasta. Albo szósta.", "Czas mija szybciej, jak nosi się cudzy fortepian."]},
	"spizarnia": {"text": "Podjedz ze słoika", "hold": 2.0, "sound": ["emotes/gulp", 0.0, 10.0], "say": ["Ogórek z 1994. Dobry rocznik.", "To nie był dżem.", "Babcia policzyła słoiki. Zawsze liczy."]},
	"skarbonka": {"text": "Potrząśnij skarbonką", "hold": 1.2, "sound": ["domy/dzwonek", -4.0, 10.0], "say": ["W środku: guzik, grosz i karteczka „wiem, że to ty”.", "Brzęczy. Teściowa usłyszała to w pociągu.", "Kot patrzy z wyrzutem. Ceramicznym."]},
	"rzutki": {"text": "Rzuć lotką", "hold": 0.6, "sound": ["domy/rzutka", 0.0, 14.0], "fx": "dart", "say": ["20 punktów!", "Podwójna trójka. Chyba.", "W ścianę. Ściana jest jej.", "Środek! (nikt nie patrzył)", "7 punktów i dziura w tapecie."]},
	"talerze": {"text": "Popraw talerze", "hold": 1.6, "sound": ["domy/talerz", 0.0, 24.0], "say": ["Ten był jej. Ten jego. Ten był całkiem ładny.", "Talerze z wesela. Tak samo całe jak małżeństwo.", "Spokojnie. I tak nikt go nie lubił."]},
	"selfie": {"text": "Zrób selfie", "hold": 1.6, "sound": ["sprzet/migawka", 0.0, 14.0], "fx": "flash", "say": ["3 polubienia. Dwa od mamy.", "#przeprowadzka #ból #sponsorowane", "Oznaczyłeś kanapę. Kanapa nie potwierdziła.", "Zasięg: Radom."]},
	"syrena": {"text": "Pociągnij za sznur", "hold": 2.6, "sound": ["workshop/horn_truck", 2.0, 50.0], "say": ["TUUUUT. Statek odpłynął bez was.", "Celnicy udają, że nie słyszeli. Wy też.", "Mewa wystraszona. Mewa już wraca."]},
	"syrena_fab": {"text": "Włącz syrenę fabryczną", "hold": 5.0, "sound": ["domy/syrena_fab", 2.0, 55.0], "say": ["Fajrant! (od 1989)", "Zmiana B do roboty. Zmiana B to wy.", "Trzy osoby na mieście odruchowo zjadły kanapkę."]},
	"odbij": {"text": "Odbij kartę", "hold": 1.0, "sound": ["domy/odbij", 0.0, 14.0], "say": ["Spóźnienie: 35 lat.", "Karta odbita. Nadgodziny niepłatne, jak zawsze.", "Zegar dziękuje, Heniek."]},
	"wajcha": {"text": "Przełóż wajchę", "hold": 1.4, "sound": ["van/handbrake_on", 2.0, 20.0], "move": ["flip", 1.7, 0.35], "say": ["Gdzieś daleko zgasło światło.", "Nic. Podejrzanie nic.", "Coś zabuczało i się obraziło.", "Wajcha była atrapą. Dobrą."]},
	"zamiec": {"text": "Włącz zamieć", "hold": 6.0, "sound": ["domy/zamiec", 0.0, 34.0], "move": ["flip", 1.7, 0.35], "fx": "snow", "say": ["Zima zaskoczyła przeprowadzkowców.", "-18 i wiatr. Mamut się uśmiechnął.", "Prognoza: lód, a po południu lód."]},
	"klakson_wozek": {"text": "Zatrąb wózkiem", "hold": 1.6, "sound": ["workshop/horn_clown", 2.0, 40.0], "say": ["Napisane było: nie trąbić.", "Mewy zgłosiły skargę.", "Wózek ma przegląd ważny do 1994.", "Teraz już wszyscy wiedzą, że tu nikogo nie ma."]},
	"karty": {"text": "Zagraj rozdanie", "hold": 2.0, "sound": ["domy/kolo", -4.0, 16.0], "say": ["Pięć asów. Zenek mówi, że to normalne.", "Wygrywasz kanapkę. Nadgryzioną.", "Przegrywasz. Niesiesz tę, która nie szczeka.", "Blef udany. Nikt nie patrzył, ale udany.", "Para dwójek. Mewa ma karetę."]},
	"nie_tygrys": {"text": "Zajrzyj do skrzyni", "hold": 2.6, "sound": ["items/skrzek", 0.0, 26.0], "wait": 0.6, "say": ["To chomik. Duży. Pomarańczowy. W paski.", "Chomik mruczy. Podłoga też.", "Zwierzę oblizało się i spojrzało na kolegę.", "Podaje łapę. Nie bierzcie.", "Dieta: ryby, buty, celnicy."]},
	"niszczarka": {"text": "Zniszcz dowód", "hold": 3.0, "sound": ["domy/niszczarka", 0.0, 20.0], "fx": "paper", "say": ["Dowód zniszczony. Został paragon na niszczarkę.", "To był jadłospis.", "To była umowa z wami. Oryginał.", "Niszczarka beknęła."]},
	"tunczyk": {"text": "Trzepnij tuńczyka", "hold": 0.8, "sound": ["wlamanie/kapec", 2.0, 24.0], "move": ["swing", 0.55, 2.8], "say": ["PLASK. Tuńczyk nie skomentował.", "Zmrożony na kość. Kości: twoje.", "38 kg. Sushi dla całej ulicy.", "Kołysze się jak szef po imieninach.", "Ryba patrzy. Ryba pamięta."]},
	"lodowy": {"text": "Zapukaj w lód", "hold": 2.6, "sound": ["domy/krysztal", -2.0, 22.0], "wait": 0.7, "say": ["(ze środka, bardzo cicho) „Czy to już fajrant?”", "Ktoś w środku mrugnął. Albo to pęcherzyk powietrza.", "Tabliczka: „Nie rozmrażać przed świętami”.", "„Zamknijcie drzwi, bo ciągnie.”", "Stoi tak od wczoraj. Wczoraj był tu ktoś inny."]},
	"herbata": {"text": "Napij się herbaty", "hold": 2.4, "sound": ["emotes/gulp", 0.0, 12.0], "say": ["Ciepło wróciło do palców. Do ośmiu na pewno.", "Herbata z 1978. Mocna jak Roman.", "Trzy łyżki cukru i jedna gwoździ.", "W kubku pływał sopel. Teraz już nie."]},
	"lody": {"text": "Nalej sobie lodów", "hold": 2.6, "sound": ["domy/lody", 0.0, 14.0], "say": ["Śmietankowe. Mróz w mózgu gratis.", "Smak: niebieski.", "Automat zrobił „pfff” i to był pistacjowy."]},
	"chomik": {"text": "Zakręć kołowrotkiem", "hold": 1.2, "sound": ["domy/kolowrotek", -2.0, 14.0], "move": ["spin", 0.0, 3.2], "say": ["Chomik Mietek trenuje do maratonu. Zaocznie.", "Prąd w sklepie wrócił na 3 sekundy."]},
	"rekin": {"text": "Zajrzyj do kratki", "hold": 1.6, "sound": ["sprzet/pisk_gumy", 2.0, 18.0], "move": ["slide", 0.30, 1.2], "say": ["REKIN! Gumowy. Ale serce już nie.", "Ryba, której nie ma w cenniku.", "Zębów: osiem. Strachu: dziewięć."]},
	"kaczka": {"text": "Ściśnij zabawkę", "hold": 0.5, "sound": ["sprzet/kaczka", 0.0, 24.0], "say": ["Kwa.", "Kwa?", "KWA.", "Wszystkie psy w okolicy na was czekają."]},
	"barek": {"text": "Zajrzyj do barku prezesa", "hold": 2.0, "sound": ["emotes/gulp", 0.0, 10.0], "say": ["Koniak „Postęp”. Pędzony na hali 1.", "Butelka po herbacie. Prezes nie był głupi.", "Na etykiecie: „tylko po wykonaniu planu”. Pełna."]},
}

@export var kind: String = "swiatlo"
@export var size: Vector3 = Vector3(0.3, 0.3, 0.2)
@export var model: PackedScene            ## ruchoma część (środek w środku pola)
@export var lamps: PackedStringArray      ## włącznik: nazwy lamp obok (dzieci Shell)
@export var say: PackedStringArray        ## własne teksty zamiast tych z KINDS

var busy: float = 0.0
var off: bool = false          ## światło zgaszone / wajcha przełożona
var _t: float = -1.0
var _visual: Node3D
var _alarm: OmniLight3D


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	add_child(cs)
	if model != null:
		_visual = model.instantiate()
		add_child(_visual)
		WalkinShell.dress(_visual)
		for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 30.0
			if not kind in ["worek", "tunczyk"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "szef_boks":     # podstawa z gymkit.py, na niej Ważniak z boss_dummy.py
			_visual.add_child((load("res://assets/models/zlecenia/zab_szef_gora.glb") as PackedScene).instantiate())
		if kind == "tunczyk":
			cs.position.y = -0.75
		elif kind == "worek":
			cs.position.y = -0.95      # zawieszony wysoko, celuje się w korpus
		elif kind == "szef_boks":
			cs.position.y = 0.72
		elif kind == "gruszka":
			cs.position.y = -0.18
		elif kind == "rodeo":
			cs.position.y = 0.32
		elif kind == "kowadlo":
			cs.position.y = -1.45
		elif kind == "zszywacz":
			cs.position = Vector3(0, 0, 0.32)
		elif kind == "mobil":
			cs.position.y = -1.6
		elif size.y > 0.55 and kind in ["gong", "gong_sukcesu", "dzwon", "dzwonek_trumna"]:
			cs.position.y = -0.25
	set_process(false)


func interact_text() -> String:
	if busy > 0.0:
		return ""
	var k: Dictionary = KINDS[kind]
	return k["off"] if off and k.has("off") else k["text"]


func interact() -> void:
	if busy > 0.0:
		return
	if multiplayer.is_server():
		_server_use(multiplayer.get_unique_id())
	else:
		_rpc_ask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask() -> void:
	if multiplayer.is_server():
		_server_use(multiplayer.get_remote_sender_id())


func _server_use(peer: int) -> void:
	if busy > 0.0:
		return
	HeistSession.noise(global_position, clampf(0.02 + float((KINDS[kind]["sound"] as Array)[2]) * 0.011, 0.0, 0.7) if kind != "swiatlo" else 0.012, KINDS[kind]["text"].to_lower())
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_play(peer, randi() & 0xFFFF, not off)
	else:
		_rpc_play.rpc(peer, randi() & 0xFFFF, not off)


@rpc("authority", "call_local", "reliable")
func _rpc_play(peer: int, roll: int, now_off: bool) -> void:
	var k: Dictionary = KINDS[kind]
	busy = float(k["hold"])
	off = now_off
	_t = 0.0
	set_process(true)
	if not lamps.is_empty():
		_switch_lamps()
	var s: Array = k["sound"]
	_sound(String(s[0]), float(s[1]), float(s[2]))
	if k.has("move") and String(k["move"][0]) == "spin":
		_spin_to = TAU * (4.0 + float(roll % 8) / 8.0) + PI / 8.0
	if k.has("move") and String(k["move"][0]) == "wobble":
		_lean = -PI / 2.0 + PI * float(roll % 16) / 15.0 + PI
	_effect(String(k.get("fx", "")), roll)
	get_tree().call_group("live", "react", "toy")
	var lines: Array = Array(say) if not say.is_empty() else (k.get("say", []) as Array)
	if not lines.is_empty():
		_tell(peer, lines[roll % lines.size()], float(k.get("wait", 0.25)))


var _spin_to: float = 0.0
const ROUND: float = 0.40                 ## promień kulistego spodu manekina
var _lean: float = 0.0                   ## w którą stronę przewraca się dmuchany szef


func _sound(file: String, db: float, far: float) -> void:
	var path: String = "res://assets/audio/%s.wav" % file
	if not ResourceLoader.exists(path):
		path = path.replace(".wav", ".ogg")
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = randf_range(0.96, 1.04)
	p.unit_size = 5.0
	p.max_distance = far
	p.bus = &"Effects"
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Wynik czyta ten, kto użył, i wszyscy, którzy stoją blisko (śmieszniej razem).
func _tell(peer: int, line: String, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	if not is_inside_tree():
		return
	GuestFace.speak(self, line)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if peer == multiplayer.get_unique_id() or (me != null and me.global_position.distance_to(global_position) < NEAR):
		get_tree().call_group("hud", "show_alert", line, "CartoonPanel")


func _switch_lamps() -> void:
	for id: String in lamps:
		var lamp := get_parent().get_node_or_null(id) as OmniLight3D
		if lamp != null:
			lamp.visible = not off


func _process(delta: float) -> void:
	busy = maxf(busy - delta, 0.0)
	_t += delta
	var still: bool = _move()
	if _alarm != null:
		_alarm.light_energy = 3.0 * (0.5 + 0.5 * sin(_t * 14.0))
		if _t > 4.0:
			_alarm.queue_free()
			_alarm = null
	if busy <= 0.0 and still and _alarm == null:
		set_process(false)


## Ruch modelu w chwili _t; true = już stoi.
func _move() -> bool:
	if _visual == null or not KINDS[kind].has("move"):
		return true
	var m: Array = KINDS[kind]["move"]
	var amount: float = m[1]
	var time: float = m[2]
	var p: float = clampf(_t / maxf(time, 0.01), 0.0, 1.0)
	match String(m[0]):
		"swing":
			_visual.rotation.x = -amount * sin(_t * 7.0) * exp(-_t * 1.5) * (1.0 - p)
			_visual.rotation.z = amount * 0.35 * sin(_t * 5.1) * exp(-_t * 1.3) * (1.0 - p)
		"spin":
			_visual.rotation.z = -_spin_to * (1.0 - pow(1.0 - p, 3.0))
		"turn":
			_visual.rotation.y = amount * (1.0 - pow(1.0 - p, 3.0))
		"slide":
			# trzy kuknięcia u kukułki, jeden wyskok u reszty
			var n: float = 3.0 if kind == "kukulka" else 1.0
			_visual.position.z = amount * pow(absf(sin(PI * n * p)), 0.45) if p < 1.0 else 0.0
		"press":
			_visual.position.z = -amount * sin(PI * p)
		"rise":                    # ręka z grobu: wystrzela, macha i chowa się
			var up: float = smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.86, 1.0, p))
			_visual.position.y = amount * up
			_visual.rotation.z = 0.32 * sin(_t * 9.0) * up
		"wobble":                  # wańka-wstańka: leci w jedną stronę i wraca coraz mniej
			var q: float = amount * sin(_t * 5.2) * exp(-_t * 1.15) * (1.0 - p)
			var axis := Vector3(cos(_lean), 0.0, sin(_lean))
			var centre := Vector3(0, ROUND, 0)      # toczy się po kulistym spodzie, nie wchodzi w podłogę
			_visual.basis = Basis(axis, q)
			_visual.position = centre + axis.cross(Vector3.UP) * q * ROUND - _visual.basis * centre
		"speed":                   # gruszka bokserska
			_visual.rotation.x = -amount * absf(sin(_t * 26.0)) * exp(-_t * 3.2) * (1.0 - p)
			_visual.rotation.z = 0.2 * sin(_t * 19.0) * exp(-_t * 3.0) * (1.0 - p)
		"hinge":                   # drzwi: uchylają się ze skrzypem, chwilę stoją, zatrzaskują
			_visual.rotation.y = -amount * smoothstep(0.0, 0.22, p) * (1.0 - smoothstep(0.86, 0.92, p))
		"rattle":                  # ktoś w środku: trzy szarpnięcia drzwiami
			var r: float = maxf(sin(_t * 6.6), 0.0) * (1.0 - p)
			_visual.position.z = amount * absf(sin(_t * 47.0)) * r
			_visual.rotation.z = 0.012 * sin(_t * 39.0) * r
		"rodeo":                   # wierzgająca kanapa: rozpędza się i hamuje
			var k: float = sin(PI * p) * (1.0 - p) * 1.6
			_visual.rotation = Vector3(sin(_t * 11.0) * amount, sin(_t * 3.1) * 1.9, sin(_t * 7.3) * amount * 0.7) * k
			_visual.position.y = absf(sin(_t * 11.0)) * 0.09 * k
		"bite":                    # szczęka zszywacza: zamyka się i odskakuje
			_visual.rotation.x = amount * pow(sin(PI * p), 0.5) if p < 1.0 else 0.0
		"flip":
			_visual.rotation.x = lerpf(0.0 if off else amount, amount if off else 0.0, ease(p, 0.4))
	return p >= 1.0


func _effect(fx: String, roll: int) -> void:
	var at: Vector3 = global_position
	var out: Vector3 = global_basis.z
	match fx:
		"cue":
			get_tree().call_group("cue", "show_cue", roll)
		"organ":
			get_tree().call_group("organ", "play", roll)
		"fire":
			get_tree().call_group("fire", "burst")
			_cloud(Color(0.55, 1.0, 0.35), 60, at + out * 0.1, out + Vector3.UP * 1.2, 1.3, Vector2(0.018, 0.018), 3.6, 0.6)
		"hearse":
			get_tree().call_group("hearse", "bounce", roll)
		"party":
			_party()
		"turbo":
			get_tree().call_group("treadmill", "turbo")
		"drop":
			get_tree().call_group("disco", "burst")
		"smoke":
			_smoke(at + out * 0.3)
		"bid":
			get_tree().call_group("price_ticker", "bid", roll)
		"confetti":
			GearFx.confetti(get_tree(), at + out * 0.35 + Vector3.UP * 0.4, (out + Vector3.UP * 1.4).normalized())
		"paper":
			_cloud(Color(0.98, 0.95, 0.86), 90, at + out * 0.3 + Vector3.UP * 0.6, out + Vector3.UP, 2.6, Vector2(0.03, 0.12), 4.0, 0.5)
		"snow":
			_cloud(Color(1, 1, 1), 220, at + out * 1.5 + Vector3.UP * 1.6, out, 3.4, Vector2(0.035, 0.035), 5.5, 0.0)
		"water":
			_cloud(Color(0.70, 0.90, 1.0), 260, at + out * 0.10 + Vector3.UP * 0.42, Vector3.DOWN, 0.55, Vector2(0.010, 0.05), 3.2, 0.0, 14)
		"flash":
			var flash := OmniLight3D.new()
			flash.light_color = Color(1, 0.97, 0.94)
			flash.omni_range = 6.0
			flash.light_energy = 9.0
			add_child(flash)
			flash.position = Vector3(0, 0, 0.4)
			var tw := flash.create_tween()
			tw.tween_property(flash, "light_energy", 0.0, 0.35)
			tw.tween_callback(flash.queue_free)
		"alarm":
			if _alarm == null:
				_alarm = OmniLight3D.new()
				_alarm.light_color = Color(1, 0.08, 0.05)
				_alarm.omni_range = 9.0
				add_child(_alarm)
				_alarm.position = Vector3(0, 1.0, 0.6)
		"dart":
			_dart(roll)


## Inteligentny dom: cztery sekundy kolorowych świateł.
func _party() -> void:
	var l := OmniLight3D.new()
	l.omni_range = 7.0
	l.light_energy = 3.5
	add_child(l)
	l.global_position = global_position + Vector3.UP * 0.9 + global_basis.z * 0.8
	var tw := l.create_tween()
	for i in 10:
		tw.tween_property(l, "light_color", Color.from_hsv(fposmod(0.83 + i * 0.27, 1.0), 0.75, 1.0), 0.08)
		tw.tween_interval(0.32)
	tw.tween_callback(l.queue_free)


## Dymiarka: miękkie kłęby, które kładą się na parkiecie i powoli rzedną.
func _smoke(at: Vector3) -> void:
	var c := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	var puff := GradientTexture2D.new()
	puff.gradient = ramp
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = puff
	mat.albedo_color = Color(0.86, 0.80, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.4
	quad.material = mat
	c.mesh = quad
	c.amount = 34
	c.lifetime = 6.5
	c.one_shot = true
	c.explosiveness = 0.15
	c.direction = global_basis.z + Vector3.UP * 0.05
	c.spread = 26.0
	c.initial_velocity_min = 0.8
	c.initial_velocity_max = 2.0
	c.damping_min = 0.35
	c.damping_max = 0.6
	c.gravity = Vector3(0, 0.02, 0)
	c.angle_max = 360.0
	c.angular_velocity_max = 14.0
	c.scale_amount_min = 0.8
	c.scale_amount_max = 1.7
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(0.35, 0.9))
	grow.add_point(Vector2(1.0, 1.0))
	c.scale_amount_curve = grow
	var thin := Gradient.new()
	thin.offsets = PackedFloat32Array([0.0, 0.08, 0.6, 1.0])
	thin.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	c.color_ramp = thin
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(c)
	c.global_position = at
	c.emitting = true
	c.finished.connect(c.queue_free)


var _darts: Array[Node3D] = []


## Lotka zostaje w tarczy (albo obok niej); najstarsze znikają.
func _dart(roll: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var a: float = rng.randf() * TAU
	var r: float = sqrt(rng.randf()) * size.x * 0.62
	var dart := Node3D.new()
	for part: Array in [[0.006, 0.10, 0.05, Color(0.8, 0.8, 0.82)], [0.016, 0.05, 0.115, [Color(0.85, 0.2, 0.18), Color(0.2, 0.4, 0.75), Color(0.95, 0.75, 0.2)][roll % 3]]]:
		var c := CylinderMesh.new()
		c.top_radius = part[0]
		c.bottom_radius = float(part[0]) * 0.5
		c.height = part[1]
		c.radial_segments = 6
		c.rings = 0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[3]
		c.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.rotation.x = PI / 2.0
		mi.position.z = part[2]
		dart.add_child(mi)
	add_child(dart)
	dart.position = Vector3(cos(a) * r, sin(a) * r, 0.7)
	dart.rotation = Vector3(rng.randf_range(-0.25, 0.1), rng.randf_range(-0.2, 0.2), 0)
	create_tween().tween_property(dart, "position:z", -0.03, 0.10).set_delay(0.05)
	_darts.append(dart)
	if _darts.size() > 9:
		_darts.pop_front().queue_free()


func _cloud(color: Color, amount: int, at: Vector3, dir: Vector3, life: float, flake: Vector2, speed: float, burst: float, cycles: int = 1) -> void:
	var c := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = flake
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if flake.x == flake.y:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	c.mesh = quad
	c.amount = amount
	c.lifetime = life
	c.one_shot = cycles == 1
	c.explosiveness = burst
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.15, 0.1, 0.15) if burst > 0.0 else Vector3(1.6, 0.8, 1.6)
	c.direction = dir.normalized()
	c.spread = 42.0
	c.initial_velocity_min = speed * 0.4
	c.initial_velocity_max = speed
	c.damping_min = 1.5
	c.damping_max = 3.0
	c.gravity = Vector3(0, -1.6 if burst > 0.0 else -0.7, 0)
	c.angle_max = 360.0
	c.angular_velocity_max = 320.0
	c.particle_flag_rotate_y = burst > 0.0
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(c)
	c.global_position = at
	c.emitting = true
	if cycles > 1:       # prysznic: wąski strumień, leci przez kilka sekund
		c.emission_box_extents = Vector3(0.05, 0.01, 0.05)
		c.spread = 6.0
		c.gravity = Vector3(0, -9.0, 0)
		c.angle_max = 0.0
		c.angular_velocity_max = 0.0
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		get_tree().create_timer(life * cycles).timeout.connect(c.set.bind("emitting", false))
	get_tree().create_timer(life * (cycles + 1.0) + 0.5).timeout.connect(c.queue_free)
