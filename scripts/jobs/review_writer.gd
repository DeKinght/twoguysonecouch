class_name ReviewWriter
extends RefCounted
## Opinia klienta po zleceniu (liczy host): gwiazdki i tekst nawiązujący do tego, co się działo.
##
## Gwiazdki: z wypłaty względem idealnej (w niej są już szkody, braki, rzeczy nie na miejscu
## i spóźnienie), do tego kradzież (−1), lepkie ręce ekipy (przyłapani −1, braki odkryte po
## robocie −1) i szybka robota (+½).
## Tekst: powitanie (w stylu klienta - ziomek / kark, ClientPersona) + 1-3 zdania o wydarzeniach
## (najważniejsze pierwsze: kradzież, zniszczenia, braki...) + pożegnanie zależne od gwiazdek.
##
## ctx (JobComputer, host): job, result (JobCatalog.compute_result), time_left, damage (zł, bez
## kradzieży), worst (najbardziej obita rzecz), destroyed / stolen (nazwy), events (JobSession),
## stats (zsumowane statystyki ekipy z AwardTracker), theft (LootTracker.outcome - lepkie ręce).

## Wypłata / idealna wypłata, od której jest 1 i 5 gwiazdek.
const PAY_SHARE_MIN: float = 0.2
const PAY_SHARE_MAX: float = 0.95
## Szybka robota: wszystko dowiezione i zostało tyle czasu (część limitu).
const FAST_SHARE: float = 0.35

const OPEN: Dictionary = {
	0: {  # ziomek - na luzie, slang z rapu
		5: ["Yo, elo, sztos ekipa, szacun ziomki.", "Bracie, czyste złoto, nie ściemniam.",
				"Mordeczki odjebały robotę jak trzeba.", "Ziomuś, to był flex, a nie przeprowadzka.",
				"Yo yo yo, propsy dla ekipy, serio.", "Bez kitu, ziomki wjechały jak w klipie."],
		4: ["Ogólnie git, ziomki dowieźli.", "Spoko ekipa, bracie, nie pierdolę.", "Było fresh, prawie bez wtopy, yo.",
				"Chillout, ziomki ogarnęły temat.", "Mordo, solidnie, tylko bez szału."],
		3: ["No tak średnio na jeża, ziomki.", "Ani sztos, ani dramat. Takie se, bracie.",
				"Bywało lepiej, bywało gorzej, yo.", "Meh, ziomuś. Po prostu meh."],
		2: ["Ziom, co to kurwa miało być?", "Słabo, mordo, słabiutko.", "Kurwa, ziomki, ogarnijcie się.",
				"Bracie, to nie był vibe. Zero vibe'u."],
		1: ["Ja pierdolę, najgorsza ekipa w tym mieście, bracie.", "Zero szacunku, zero skilla, zero wszystkiego.",
				"Yo, to był jakiś pranking? Bo nie wierzę.", "Mordo, ja nawet nie mam słów. Dobra, mam: chujnia."],
	},
	1: {  # kark - grypsera, rejon, pod celą
		5: ["Git ludzie, kierowniku. Szacunek jak pod celą.", "Robota czysta jak cela przed kipiszem.",
				"Chłopaki trzymają fason, żadni frajerzy.", "Szacunek na dzielni, chłopaki znają fach."],
		4: ["Git robota, ale bez przesady.", "Konkretnie, po męsku, bez pierdolenia.", "Może być. Fason trzymali."],
		3: ["Lipa, ale nie do końca.", "Ani ziębi, ani grzeje, kierowniku.",
				"Takie se. Pod celą widziałem lepsze ogarnięcie."],
		2: ["Frajerstwo, kierowniku. Czyste frajerstwo.", "Ja się pytam, kto was tego uczył?",
				"Lipa na całego. Wstyd na rejonie."],
		1: ["Frajerzy, nie fachowcy.", "Kurwa mać, takiej amatorki dawno nie widziałem.",
				"Te jebane kurwa łamagi potykają się o własne nogi.",
				"Takich fajansiarzy to nawet w pierdlu by do kuchni nie wzięli."],
	},
	2: {  # babcia - jak na Facebooku u wnuczka: Szczęść Boże, Zdzisiu i "za moich czasów"
		5: ["Złote dzieci, jak moje wnuki, tylko grzeczniejsze.",
				"Chłopcy jak malowani, pomogli starszej pani i ani razu nie przeklęli. Prawie.",
				"Szczęść Boże tym chłopcom, takich teraz ze świecą szukać.",
				"Dawno nie widziałam takich porządnych kawalerów. Wszystko w rękach się paliło."],
		4: ["Porządni chłopcy, chociaż trochę hałasowali.", "Ogólnie dobrze, tylko mało jedli, a ja tyle pierogów narobiłam.",
				"Sprawni, grzeczni, tylko po schodach biegali jak dzikie konie."],
		3: ["Takie sobie. Za moich czasów to się robiło porządnie.", "Ani dobrze, ani źle. Jak u fryzjera w PRL-u.",
				"No, przeżyłam. Ale ciśnienie mierzyłam dwa razy."],
		2: ["Łobuzy, nie fachowcy. Psiakrew.", "Chuligani jacyś przyjechali, a nie firma.",
				"Do jasnej anielki, kto tych chłopców wychowywał?"],
		1: ["Bandyci! Chuligani! Napiszę do telewizji!", "Cholera jasna, za Gierka by was wsadzili.",
				"Takich łachudrów to ja w życiu nie widziałam, a żyję długo.",
				"Kurwa mać, przepraszam za słowo, ale inaczej się nie da."],
	},
	3: {  # grubas - pisze z kanapy, między meczem a kebabem
		5: ["Panowie złoto. Nawet nie musiałem wstawać z kanapy.", "Pełen profesjonalizm, aż mi się piwko ugrzało z wrażenia.",
				"Robota jak trzeba, sprawnie jak dowóz z kebabu.", "Takiej ekipy to szwagier nie ma, a szwagier ma wszystko."],
		4: ["Ogólnie dobrze, tylko chipsy mi rozdeptali.", "Porządnie, panowie, bez większych jaj.",
				"Może być. Ja bym się bardziej nie przemęczał."],
		3: ["Takie se. Jak mecz zero do zera.", "Ani dobrze, ani źle. Jak dieta od poniedziałku.",
				"No, przeżyłem. Ale piwo mi się zagrzało."],
		2: ["Słabo, panowie. Słabiutko jak nasza reprezentacja.", "Pajace, nie przeprowadzka. Grażyna miała rację.",
				"Kurwa, aż mi się odechciało jeść. Prawie."],
		1: ["Ja pierdolę, najgorsza ekipa, jaką widziałem, a ja dużo widziałem z kanapy.",
				"Takich łajz to nawet do noszenia piwa bym nie wziął.", "Zero gwiazdek by się należało, ale system nie daje.",
				"Przez nich mi ciśnienie skoczyło, a lekarz mówił: tylko spokojnie, panie, tylko spokojnie."],
	},
	4: {  # nerd - jak recenzja gry na forum: oceny w skali, TL;DR, bugi i patche
		5: ["Ocena: 10/10, zero bugów. Ekipa jak legendarny loot.",
				"TL;DR: najlepsza drużyna, z jaką kiedykolwiek grałem. Znaczy, się przeprowadzałem.",
				"Pełen profesjonalizm, zero lagów, wszystko dowiezione. GG.", "Wow. Po prostu wow. Mama też jest zachwycona."],
		4: ["Ogólnie dobrze, drobne bugi, ale grywalne.", "Solidne 8/10. Odejmuję za brak synchronizacji przy noszeniu.",
				"Porządnie, choć na moich wykresach widać spadki wydajności."],
		3: ["Takie 5/10. Grywalne, ale bez patcha nie polecam.", "Średnio. Jak gra we wczesnym dostępie.",
				"Ani dobrze, ani źle. Neutralnie, jak moja mimika."],
		2: ["Słabo. Jak drużyna z losowania z samymi noobami.", "Kurwa, rzadko przeklinam, ale tu muszę.",
				"Ekipa z modem na niezdarność. To był bug czy feature?"],
		1: ["Ja pierdolę. 0/10, dałbym ujemne, ale system nie pozwala.",
				"Najgorszy speedrun przeprowadzki w historii. Fail za failem.", "Error 404: profesjonalizm not found. Kurwa.",
				"Tak źle nie było nawet na premierze gry, która się nie uruchamiała."],
	},
	5: {  # Tonya - głośno, po polsku i po angielsku
		5: ["Oh my God, amazing! Najlepsza ekipa w tym mieście, kochani!", "Perfect! Tak się robi robotę!",
				"Five stars! Zbyszek nawet nie musiał wstawać z kanapy!"],
		4: ["Dobra robota, prawie perfect.", "Good job, tylko trochę wolno. Ale okej.", "Porządnie, kochani, nie narzekam. Dużo."],
		3: ["So-so. Średnio, jak polskie lato.", "Ani dobrze, ani źle. Meh.", "Było okej. Okej i nic więcej."],
		2: ["What the fuck to było? Słabo, kurwa.", "Słabiutko, kochani. W LA by was wyrzucili po godzinie.",
				"Oh hell no. To nie była przeprowadzka, to był cyrk."],
		1: ["Najgorsza firma na świecie, motherfuckers!", "Ja pierdolę, kurwa mać, son of a bitch! Tyle w temacie.",
				"Dwanaście lat jeździłam autobusem w LA i nie widziałam takich idiotów.", "Dałabym zero gwiazdek, ale się nie da. Fuck you."],
	},
	6: {  # szef - krótko, spokojnie, z klasą; im gorzej, tym ciszej
		5: ["Klasa. Nie mam nic więcej do dodania. A jednak dodaję pięć gwiazdek.",
				"Nie biję braw. Kiwam głową. To więcej.", "Robota jak dobry winyl: gładko i bez trzasków."],
		4: ["Dobrze. Prawie bardzo dobrze. Prawie.", "Szacunek dla ekipy. Drobne potknięcia, ale rytm trzymali.",
				"Solidnie, panowie. Mama też by kiwnęła głową."],
		3: ["Ani hit, ani kit. Strona B.", "Średnio. Kiwnąłem głową, ale tylko raz.",
				"Widziałem lepsze. Widziałem też gorsze. Stałem i patrzyłem."],
		2: ["Nie jestem zły. Jestem rozczarowany. To gorsze, synku.", "Słabo. Mówię to bardzo cicho.",
				"Zdjąłem okulary, żeby to lepiej zobaczyć. Założyłem z powrotem."],
		1: ["Nie podniosłem głosu. Od teraz piszę, kurwa, mniejszymi literami.",
				"Dwadzieścia lat w branży i nikt mnie tak spokojnie nie wkurwił.",
				"Jedna gwiazdka. Ta z mojego łańcucha świeci jaśniej.", "Brak mi słów. A ja i tak mówię mało."],
	},
	7: {  # taryfiarz - ocenia jak kurs: trasa, stłuczki, napiwek; hiszpańskie wtręty
		5: ["Perfecto, amigos! Kurs marzeń, bez jednego korka!", "Ay, ay, ay, ale ekipa! Napiwek z ręki do ręki!",
				"Dwadzieścia lat wożę ludzi i mówię: ci dojadą wszędzie!", "Ole! Gładko jak nową obwodnicą!"],
		4: ["Muy bien, muchachos! Jedna dziura po drodze, ale dojechali.", "Dobry kurs, hombre. Prawie bez objazdów.",
				"Fajna ekipa, tylko lusterek mało używają."],
		3: ["Tak sobie, amigo. Dojechali, ale przez trzy ronda za dużo.", "Kurs jak kurs. Bez stłuczki, bez napiwku.",
				"No, ujdzie. Mój kuzyn by to zrobił gorzej, ale kuzyn to osioł."],
		2: ["Ay, hombre... wysiadłbym w połowie drogi.", "Słabo, amigos. Kontrolki się świecą i coś stuka.",
				"Híjole, co to była za jazda. I to na wstecznym."],
		1: ["Ay, caramba, kurwa mać! Karambol, nie przeprowadzka!", "Pendejos! Osły mojego wujka mają więcej wyczucia!",
				"Jedna gwiazdka, a i to z litości, cabrones!",
				"Dios mío! Takiej kraksy to ja przez dwadzieścia lat nie miałem!"],
	},
	8: {  # turysta - zachwycony nawet ruiną, wykrzykniki, liczba zdjęć i ocena całego kraju
		5: ["Pięć gwiazdek! Zrobiłem siedemset zdjęć! Najlepsza atrakcja w Europie!",
				"Wspaniale! Cudownie! Hen hao! Już poleciłem całej rodzinie, sto dwadzieścia osób!",
				"Byłem w dwunastu krajach i nic mi się tak nie podobało jak ci tragarze!",
				"Najpierw myślałem, że to przedstawienie. A oni naprawdę nosili! Brawo!"],
		4: ["Bardzo dobrze! Odejmuję gwiazdkę, bo nie chcieli pozować z lodówką!",
				"Świetne doświadczenie, bardzo autentyczne! Kilka zdjęć wyszło rozmazanych, bo biegali!",
				"Polecam! Tylko trzeba przyjść wcześniej, żeby zająć dobre miejsce do patrzenia!"],
		3: ["Ciekawe! Raz ładnie, raz strasznie! Jak kolejka górska!",
				"Średnio, ale zdjęcia wyszły piękne! To chyba najważniejsze!",
				"Trzy gwiazdki za przeprowadzkę, pięć za widoki, daje cztery! System mówi trzy. Dobrze, trzy."],
		2: ["Hm! Bardzo... lokalne! Bardzo odważne podejście do mebli!",
				"Dwie gwiazdki, ale serdeczne! Płakałem tylko raz!",
				"W przewodniku pisali co innego! Napiszę do przewodnika! Długo napiszę!"],
		1: ["Aiya! Aiya, aiya, aiya! I jeszcze słowo od taksówkarza: kurwa!",
				"Zniszczenia piękne na zdjęciach! W życiu trochę mniej!",
				"Jedna gwiazdka! Pierwszy raz w życiu! Musiałem zapytać syna, gdzie się to klika!",
				"Jestem kulturalny człowiek, więc powiem tylko: katastrofa, pożar, dramat, nie polecam nikomu!"],
	},
	9: {  # ważniak - opinia jak pismo urzędowe: tryb, załączniki, pieczątka i kuzyn w ministerstwie
		5: ["Zatwierdzam! Pięć gwiazdek, z możliwością przedłużenia na kolejną kadencję!",
				"Wykonawca wzorowy. Rekomenduję do odznaczenia. Sam ich odznaczę, mam zapas odznaczeń.",
				"W imieniu własnym, zarządu i osiedla: brawo! Zarząd był jednogłośny, bo był jednoosobowy.",
				"Trzydzieści lat w samorządzie i pierwszy raz coś zrobiono na czas. Wzruszyłem się służbowo."],
		4: ["Cztery gwiazdki. Piąta wstrzymana do czasu wyjaśnienia, czemu nikt nie rozwinął dywanu na mój widok.",
				"Usługa dobra. Uwagi w załączniku. Załącznik dołączę, jak żona pokaże, gdzie się klika.",
				"Polecam na szczeblu powiatowym. Na wojewódzkim jeszcze się wstrzymam."],
		3: ["Opinia pozytywna warunkowo. Komisja obraduje. Komisja je obiad.",
				"Średnio. Jak moje poparcie w okręgu, a mimo to się nie poddaję.",
				"Ani pochwała, ani nagana. Pismo o charakterze informacyjnym."],
		2: ["Dwie gwiazdki i pouczenie. Następnym razem będzie pouczenie z pieczątką!",
				"Wykonano częściowo i bez szacunku dla osoby publicznej!",
				"Słabo. Powołuję się na paragraf. Który, to jeszcze sprawdzę."],
		1: ["Skandal! Czy oni wiedzą, KIM JA JESTEM?! Nie wiedzieli! Pytałem! Trzy razy!",
				"Jedna gwiazdka, trzy skargi i jeden telefon do komendanta! Poczta głosowa też słyszała!",
				"Katastrofa budowlana, administracyjna i, kurwa, moralna!",
				"Dopilnuję, żeby tę firmę zamknięto! Kuzyn wraca z urlopu w poniedziałek!"],
	},
	10: {  # Janusz - e-mail służbowy z bluzgiem, wszystko wycenia i chciałby rabat
		5: ["Szanowni Państwo, jako prezes z trzydziestoletnim stażem oceniam usługę jako zajebistą. Z poważaniem.",
				"Pełen profesjonalizm. Próbowałem ich podkupić najniższą krajową i owocami. Odmówili. Szanuję, choć nie rozumiem.",
				"Gdyby moi ludzie tak robili, tobym im zapłacił. No, rozważyłbym.",
				"Pięć gwiazdek. Gwiazdki są za darmo, sprawdzałem."],
		4: ["Dobrze, panowie, dobrze. Jedną gwiazdkę zatrzymuję jako kaucję.",
				"Solidna firma. Tylko faktura przyszła za szybko, w biznesie się tak nie robi.",
				"Polecam biznesowo. Targować się można. Nie ustąpią, ale można."],
		3: ["Współpraca na poziomie mojej hurtowni. Kto zna moją hurtownię, ten wie. Kto nie zna, temu zazdroszczę.",
				"Usługa wykonana. Bez szału, bez premii.",
				"Trzy gwiazdki netto. Brutto wychodzi prawie cztery, ale ja liczę netto."],
		2: ["Szwagier zrobiłby to za flaszkę. Tak samo źle, ale taniej.",
				"Zamawiałem przeprowadzkę, dostałem rozbiórkę. Rozbiórki biorę u kogo innego, bo taniej.",
				"Dwie gwiazdki. Termin płatności: kiedyś."],
		1: ["Kurwa, Szanowni Państwo.", "Trzydzieści lat w biznesie, a nikt mnie tak nie wychujał jak ta firma.",
				"Jedna gwiazdka, bo zera system nie przyjmuje. Dzwoniłem. Pytałem też o minus.",
				"Takich partaczy nie wziąłbym nawet na bezpłatny staż, a na bezpłatny staż biorę WSZYSTKICH."],
	},
	11: {  # influ - wszystko jest odcinkiem, współpracą albo dramą
		5: ["Kochani, ODKRYCIE ROKU! To NIE jest współpraca, zapłaciłam sama i nadal jestem w szoku!",
				"Pięć gwiazdek, bo szóstej nie ma, sprawdzałam z menedżerem.", "Hejka! Tak się wzruszyłam, że musiałam poprawiać rzęsy. Dwa razy.",
				"Oni noszą meble tak, jak ja noszę futerko: z charakterem.",
				"Kochani, NAJLEPSZA ekipa! To nie jest współpraca, naprawdę płaciłam! Szok!",
				"Pięć gwiazdek, dziesięć serduszek i jedna łza! Prawdziwa! Tusz przeżył!",
				"Hejka! Dzisiaj polecajka od serca! Ta ekipa zmieniła moje życie i mój adres!",
				"O MATKO. O MATKO. O MATKO. Tak, to jest cała opinia. Ale rozwinę."],
		4: ["Cztery gwiazdki, bo piątą trzymam dla ekipy, która sama z siebie zrobi mi zdjęcie.",
				"Super energia, ładne światło, jeden pan miał nawet niezły profil.", "Prawie ideał! Jak ja bez filtra. Czyli prawie.",
				"Cztery gwiazdki, kochani! Piątą zostawiam sobie, bo ładnie wygląda na profilu!",
				"Super ekipa, ale żaden nie umie trzymać telefonu poziomo.", "Było prawie idealnie! Jak ja przed południem!"],
		3: ["Trzy gwiazdki. Zasięgowo średnio, emocjonalnie też.", "Takie »okej«. A »okej« w moim świecie to obelga.",
				"Było poprawnie. Nikt nie płacze, nikt nie udostępnia.", "Ani hit, ani drama. Najgorsze, co może być dla zasięgów.",
				"Trzy gwiazdki. Czyli no... no hej.", "Średnio, kochani. Jak moje relacje w poniedziałek."],
		2: ["Dwie gwiazdki: jedna za obecność, druga za to, że sobie poszli.", "Zgłaszam jako treść nieodpowiednią.",
				"To miała być metamorfoza domu. Metamorfoza JEST, tylko w złą stronę.",
				"Dwie gwiazdki. Za futro, bo nie zostało naruszone. Reszta: no nie.",
				"Kochani, nie polecam. A ja polecam WSZYSTKO, nawet herbatę na włosy.", "Smutna minka. I druga smutna minka."],
		1: ["Kochani, siadajcie, bo to będzie, kurwa, ciężki odcinek.", "ZERO polecajek. Blokuję, zgłaszam i idę płakać w ładnym świetle.",
				"Jedna gwiazdka i mój wzrok na miniaturce. Ten wzrok.",
				"Najgorsza współpraca w życiu, a reklamowałam kiedyś herbatkę, po której się biegało.",
				"DRAMA. Kochani, usiądźcie. Weźcie herbatę. Będzie długo.", "Jedna gwiazdka i jest to gwiazdka HEJTU!",
				"Kurwa mać, kochani! Przepraszam reklamodawców! Reklamodawcę! No dobra, nie mam!",
				"Nagrałam o nich film. Osiem części. Płaczę w siedmiu."],
	},
}

const CLOSE: Dictionary = {
	0: {
		5: ["Polecam na sto pro, peace.", "Wbijajcie częściej, ziomki.", "Pięć gwiazdek i żółwik.",
				"Respekt, mordy. Nara.", "Na grilla was zapraszam, bez kitu."],
		4: ["Następnym razem będzie full wypas.", "Daję cztery, bo piąta za pizzę, której nie było.",
				"Spoko, bracie, peace."],
		3: ["Zobaczymy następnym razem, yo.", "Trzy gwiazdki i ani jednej więcej.", "Elo, do następnego. Może."],
		2: ["Nie polecam, chyba że ktoś lubi cierpieć.", "Dwie gwiazdki z litości, bracie.",
				"Weźcie się w garść, mordy, serio."],
		1: ["Omijać szerokim łukiem, ziomy.", "Oddawajcie hajs, serio.", "Jedna gwiazdka, bo zera się nie da.",
				"Nara, frajerzy. Bez odbioru."],
	},
	1: {
		5: ["Polecam. Jak coś, mówcie, że od {name}.", "Jak ktoś wam podskoczy, to dzwońcie.",
				"Tak się robi robotę, byku. Git."],
		4: ["Następnym razem bez tych numerów i będzie piątka.", "Dobra, piwo się należy.", "Git, ale pilnujcie się."],
		3: ["Trzy gwiazdki. Nie dyskutuję.", "Może być. Ale tylko może.", "Na razie bez przypału. Na razie."],
		2: ["Nie polecam, kierowniku.", "Dwie gwiazdki i tak za dużo.", "Jeszcze raz taki numer i będzie rozmowa."],
		1: ["Omijać. A jak się nie da, to biec.", "Szef firmy niech do mnie zadzwoni. Pogadamy.",
				"Jedna gwiazdka i wpierdol w gratisie.", "Frajerom nie odpuszczam. Adres firmy znam."],
	},
	2: {
		5: ["Polecam z całego serca. Pozdrawiam, {name}.", "Dałabym sześć gwiazdek, ale wnuczek mówi, że się nie da.",
				"Następnym razem przyjdźcie na pierogi. Pozdrawiam serdecznie."],
		4: ["Cztery gwiazdki, bo jeden nie zjadł zupy.", "Polecam, tylko niech się ciepło ubierają. Pozdrawiam."],
		3: ["Trzy gwiazdki. Wnuczek mi pomógł nacisnąć.", "Może być. Ale ja to bym jeszcze poprawiła.",
				"Pozdrawiam, ale bez wylewności."],
		2: ["Nie polecam. Zadzwonię do syna, niech się zajmie.", "Dwie gwiazdki, bo jestem miłosierna.",
				"Powiem w parafii, żeby nikt was nie brał."],
		1: ["Jedna gwiazdka i niech was Bóg skarze. Pozdrawiam NIESERDECZNIE.",
				"Dzwonię do telewizji, do programu interwencyjnego. Zobaczycie.",
				"Całe osiedle się dowie. Na ławce wszystko się mówi."],
	},
	3: {
		5: ["Polecam, a w sobotę grill u mnie. Pozdro, {name}.", "Pięć gwiazdek i piwko w lodówce na następny raz.",
				"Szwagrowi już dałem wasz numer. Pozdro."],
		4: ["Cztery, bo piąta za kebaba, którego nie zamówiliście.", "Polecam, tylko niech nie depczą po chipsach."],
		3: ["Trzy gwiazdki. Więcej mi się nie chce klikać.", "Może być. Idę na drzemkę.", "Pozdro, ale bez szału."],
		2: ["Nie polecam. Szwagier by to lepiej zrobił, a szwagier jest debil.", "Dwie gwiazdki, bo jestem dobry człowiek.",
				"Idę coś zjeść na nerwy."],
		1: ["Omijać szerokim łukiem. Ja się nie mieszczę, ale wy ominiecie.", "Oddawajcie hajs, kurwa, na kebaba mi brakuje.",
				"Jedna gwiazdka i reklamacja do szefa. Pozdrawiam, {name}."],
	},
	4: {
		5: ["Polecam. EDIT: dalej polecam. Pozdrawiam, {name}.", "Dodaję do ulubionych i daję łapkę w górę.",
				"GG, chłopaki. Następnym razem zapraszam na planszówki."],
		4: ["Cztery gwiazdki, piąta po aktualizacji.", "Polecam, ale niech zainstalują patch na ostrożność."],
		3: ["Trzy gwiazdki. Wykres w załączniku. Nie ma załącznika, ale wykres jest.", "Może być. Wątek na forum zostawiam otwarty.",
				"Pozdrawiam, {name}. Bez emotek."],
		2: ["Nie polecam. Szczegóły w wątku na forum, ma czterdzieści stron.", "Dwie gwiazdki, bo mama mówi, żeby być miłym.",
				"Zgłaszam do pomocy technicznej."],
		1: ["Omijać. Daję reporta i bana.", "Jedna gwiazdka i żądam zwrotu pieniędzy. Pozdrawiam NIESERDECZNIE, {name}.",
				"Odinstalowuję was z mojego życia. Kurwa."],
	},
	5: {
		5: ["Polecam! Przyjdźcie na paznokcie, zrobię rabat. Love, {name}.", "Five stars i buziaki od Tonyi!",
				"Zbyszek też poleca. Znaczy, ja polecam za Zbyszka."],
		4: ["Cztery gwiazdki. Piąta, jak przyjdziecie na pierogi.", "Polecam, ale ruszajcie się szybciej."],
		3: ["Trzy gwiazdki i nie dyskutuję.", "Może być. Bye.", "Pozdrawiam, {name}. Bez buziaków."],
		2: ["Nie polecam. Powiem wszystkim klientkom w salonie.", "Dwie gwiazdki, bo Zbyszek prosił, żebym była miła.",
				"Całe osiedle się dowie. Mam salon, mam zasięgi."],
		1: ["Omijać! Stay away, kurwa!", "Jedna gwiazdka i oddawajcie hajs, motherfuckers!",
				"Pozdrawiam NIESERDECZNIE, {name}. Fuck you very much."],
	},
	6: {
		5: ["Macie mój numer. Mało kto go ma.", "Szacunek, rodzino.", "Mama pozdrawia."],
		4: ["Zadzwonię jeszcze. Spokojnie, z dobrymi wieściami.", "Trzymajcie rytm."],
		3: ["Poćwiczcie. Wrócę posłuchać.", "Bez urazy, młodzi."],
		2: ["Więcej klasy, mniej hałasu.", "Pomyślę o was. Niekoniecznie dobrze."],
		1: ["Nie grożę. Ja tylko mam, kurwa, bardzo dobrą pamięć.", "Mama do was zadzwoni. Bójcie się.", "Koniec płyty."],
	},
	7: {
		5: ["Dla was zawsze wolny, amigos!", "Hasta la vista i szerokiej drogi!",
				"Dzwońcie po taryfę. Rabat! No, porozmawiamy o rabacie."],
		4: ["Adiós, muchachos, do następnego kursu!", "Polecam. I polecam też moją taksówkę."],
		3: ["Następnym razem znam skrót.", "Napiwku nie będzie, ale pozdrawiam."],
		2: ["Adiós. Na długo.", "Poproszę innego kierowcę, hombre."],
		1: ["Wysiadać, cabrones! Koniec trasy!", "Rachunek przyniesie kuzyn. Ten od boksu.",
				"Nawet mój wąs, kurwa, posiwiał."],
	},
	8: {
		5: ["Zdjęcia w załączniku! Wszystkie siedemset! Proszę nacisnąć dalej!",
				"Wracam za rok z całą rodziną! Znowu się przeprowadzimy!",
				"Pozdrawiam panów, busa, kierowcę i gołębia, który tam był!"],
		4: ["Wysyłam wam magnes na lodówkę! Dwa magnesy!", "Do zobaczenia! Zrobię jeszcze dwa zdjęcia i kończę! Trzy!"],
		3: ["Mam jeszcze dużo do powiedzenia, ale skończyło się miejsce w tej opi",
				"Gorącą wodę pijcie, siły będzie więcej!"],
		2: ["Mimo wszystko pozdrawiam! Kulturalny człowiek zawsze pozdrawia!",
				"Proszę o rabat! Mogę negocjować! Mam cały tydzień!"],
		1: ["Album ze szkodami wysyłam pocztą. Trzy tomy.",
				"Mimo wszystko piękny kraj. Tylko nie dawajcie im mebli, kurwa.",
				"Zdjęcie waszego busa wisi u mnie w fabryce. Jako ostrzeżenie."],
	},
	9: {
		5: ["Z poważaniem, i to prawdziwym.", "Podpisano, przybito, zatwierdzono.", "Możecie powoływać się na znajomość ze mną. Ostrożnie."],
		4: ["Z poważaniem. Umiarkowanym.", "Do wiadomości: burmistrz, wojewoda, żona."],
		3: ["Pismo nie wymaga podpisu. Ale się podpisałem.", "Proszę czekać na decyzję. Średni czas: dwa lata."],
		2: ["Bez poważania.", "Od niniejszej opinii przysługuje odwołanie. Do mnie."],
		1: ["Bez, kurwa, poważania!", "Sprawie nadano numer. Osiemdziesiąt cztery.", "Do zobaczenia w Strasburgu! Kupiłem już bilet!"],
	},
	10: {
		5: ["Proszę o kontakt w sprawie stałej współpracy. Płacę w terminie dziewięćdziesięciu dni. Roboczych.",
				"Zamówię ponownie. Rabacik poproszę na maila.",
				"Z poważaniem, Prezes Zarządu, Dyrektor Handlowy i magazynier (jedna osoba)."],
		4: ["Dziesięć procent rabatu i będzie piąta gwiazdka. Proszę to przemyśleć.",
				"Z wyrazami szacunku. Wyrazów mam więcej, ale szkoda papieru."],
		3: ["Proszę o korektę faktury. W dół. Znacznie.", "Resztę uwag wyślę listem poleconym. Jak znaczki stanieją."],
		2: ["Zapłacę. W ratach. W bólach.", "Sprawę przekazałem szwagrowi. Szwagier zna się na prawie, bo siedział."],
		1: ["Spotkamy się w sądzie. Albo na parkingu, jak wolicie.", "Nie pozdrawiam. Pozdrowienia są płatne.",
				"Odszkodowanie proszę przelać na konto żony. Ja nie mam konta. Ja nic nie mam."],
	},
	11: {
		5: ["Kod INFLU10 niestety u nich nie działa, ale próbujcie, może się złamią!", "Serduszko, dzwoneczek i kanapa na miejscu. Kocham!",
				"Biorę ich do intro. Kamil przesiądzie się do outro.", "Buziaczki! Kod: SZAFA10!", "Lecicie z serduszkiem!",
				"Całuski, wasza ulubiona (mama tak mówi)!"],
		4: ["Z oznaczeniem byłoby pięć. Kontakt przez menedżera.", "Buziaki! Resztę opowiem na lajwie, mniej więcej o dwudziestej.",
				"Całuski, kochani!", "Piąta gwiazdka za oznaczenie mnie!"],
		3: ["Link w bio. Do innej firmy.", "Pozdrawiam, idę retuszować wspomnienia.", "No hej.", "Dajcie znać w komentarzu. Ktokolwiek."],
		2: ["Napiszcie w komentarzach, co byście zrobili na moim miejscu. Ja już zrobiłam: zdjęcia.",
				"Mój mąż jest prawnikiem. Był. Ale może znowu być!", "Bez buziaczków.", "Odobserwowane. Nie obserwowałam, ale odobserwowane."],
		1: ["Unfollow. Na zawsze. Nawet w realu.", "Część druga jutro. Będzie gorzej. Dla NICH.",
				"Nie pozdrawiam. Ani jednego serduszka. Ani, kurwa, jednego.", "BLOKUJĘ!", "Część druga jutro, bo mi rzęsy odpłynęły!",
				"Żadnych, kurwa, buziaczków!"],
	},
}

## Zdania o wydarzeniach w stylu klienta (ziomek / kark) - mają pierwszeństwo przed wspólnymi
## (EVENTS), których używamy rzadziej (VOICE_CHANCE), żeby opinie się nie powtarzały.
const VOICE_CHANCE: float = 0.7
const VOICE_EVENTS: Dictionary = {
	0: {
		"stolen": ["Yo, jakiś typ zajumał mi z chodnika – {items} – a ziomki nawet nie kumały, bracie.",
				"Bracie, {items} – pyk i nie ma. Złodziej szybszy niż Usain Bolt."],
		"theft_caught": ["Yo, typ chował moje rzeczy do kieszeni, jakby to był jego chill room. Widziałem wszystko, bracie."],
		"theft_found": ["Bracie, po ich wyjeździe patrzę – {loot} – nie ma. Zwrot plus kara i jesteśmy kwita. Prawie."],
		"rivals_took": ["Yo, w trakcie wbiła konkurencja, {firma}, i zawinęła mi: {ritems}. Ekipa kumała to jakieś pół godziny."],
		"rivals_beaten": ["Podjechała konkurencja, chciała mnie obrobić, a ziomki wzięły i zrobiły im z dupy garaż. Propsy."],
		"thief_scared": ["Propsy, że pogoniliście złodzieja, spierdalał jak w GTA."],
		"destroyed": ["{Items} – rozjebane w drobny mak, mordo. Tego się nie da odzobaczyć."],
		"damage_heavy": ["{zl} zł strat, bracie. Za tyle to miałbym nowe Jordany. Dwie pary."],
		"damage_some": ["Trochę poobijane: {worst}, ale chill, przeżyję."],
		"no_damage": ["Ani jednej ryski, bracie. Czyściutko jak nowe Air Maxy."],
		"missing": ["Bracie, w starym mieszkaniu dalej czekają rzeczy (sztuk: {n}). Mam to sam nosić czy jak?"],
		"late": ["Spóźnieni jak raper na własny koncert."],
		"fast": ["Uwinęli się w {min} min, bracie. Speedrun."],
		"peds_hit": ["Yo, przechodniów skoszonych po drodze: {n}. Jak w GTA, tylko na serio."],
		"van_crashes": ["Bracie, ten bus to już nie bus, tylko złom. Dzwonów: {n}."],
		"beer": ["Browarek w trakcie roboty? Szanuję, ale mogli kopsnąć jednego, mordo."],
		"smoke": ["Jarali na klatce, bracie, a ja myślałem, że to coś lepszego niż szlugi."],
		"pee": ["Jeden odlał się w moim ogródku, ziomuś. Kwiatki mówią dziękuję."],
		"fart": ["Bracie, w mieszkaniu wali, jakby ktoś tam zjadł trzy kebaby."],
		"nap": ["Jeden kimnął sobie w trakcie roboty. Chill to chill, ale bez przesady, mordo."],
		"knockdowns": ["Wywalali się co chwilę jak na lodowisku, bracie."],
		"throw": ["Yo, meble latały na {n} metrów. Flex, ale nie z moimi rzeczami."],
		"drift": ["Drifty busem pod blokiem? Bracie, to było jak w Szybkich i Wściekłych."],
	},
	1: {
		"stolen": ["Jakiś frajer zajumał mi sprzed nosa – {items} – a chłopaki stali jak klawisze na spacerniaku."],
		"theft_caught": ["Przyłapałem jednego, jak mi chował fanty do kieszeni. Na rejonie za coś takiego się zęby zbiera."],
		"theft_found": ["Po robocie brakowało: {loot}. Mnie się nie okrada, frajerzy. Zwrócili z nawiązką."],
		"rivals_took": ["{firma} wjechała mi na rejon i wzięła: {ritems}. A ci moi? Zero reakcji. Na zawiasach mam lepszych ludzi."],
		"rivals_beaten": ["Konkurencja podbiła pod blok i dostała taki wpierdol, że aż mi się łezka zakręciła. Szanuję."],
		"thief_scared": ["Złodzieja pogonili, git. Jumać na moim rejonie? Nie ma takiej opcji."],
		"destroyed": ["{Items} – w drzazgi. Za takie coś pod celą to by się płaciło inaczej."],
		"damage_heavy": ["{zl} zł strat. Za mniej ludzie u nas chodzili w gipsie.",
				"Te jebane kurwa łamagi wszystko poobijały. {Worst} najbardziej."],
		"damage_some": ["Trochę obite: {worst}. Przymykam oko, ale tylko raz."],
		"no_damage": ["Wszystko całe. Szacunek, nawet szklanki przeżyły."],
		"missing": ["Brakuje rzeczy: {n}. Jak coś wypłynie w lombardzie, to wiem, kogo szukać."],
		"late": ["Spóźnieni. Ja w kiciu na apel się nie spóźniałem, a oni na robotę tak."],
		"fast": ["W {min} minut się uwinęli. Jak cela przed kipiszem."],
		"peds_hit": ["Przechodniów potrąconych: {n}. Psy już krążą po rejonie, dzięki."],
		"van_crashes": ["Busem jeździli jak po wódzie, dzwonów naliczyłem: {n}. Frajerzy za kółkiem."],
		"police_fines": ["Policja zatrzymała ich z moim towarem. Mieli nie rzucać się w oczy, kurwa.",
			"Prosiłem o dyskrecję. Kontroli po drodze: {n}.",
			"Dzwoni do mnie dzielnicowy i pyta, co było w skrzyniach. A skąd ja mam wiedzieć?"],
	"run_over": ["Jeden drugiego przejechał busem. Kumpla, kurwa. Pod celą by za to była rozmowa."],
		"beer": ["Browara pili na moim podwórku i nawet nie kopsnęli. Brak kultury."],
		"smoke": ["Jarali szlugi na klatce. Kopsnęliby jednego, to bym nic nie mówił."],
		"pee": ["Jeden lał mi do ogródka jak pies pod blokiem. Widziałem wszystko."],
		"fart": ["W chacie śmierdzi gorzej niż w kiblu pod celą."],
		"nap": ["Jeden poszedł w kimę na środku roboty. Kima to w pierdlu, nie u klienta."],
		"knockdowns": ["Te jebane kurwa łamagi potykają się o własne nogi.",
				"Co chwilę któryś na glebie. Jak na trzeźwo tak latają, to nie chcę widzieć po wódzie."],
		"throw": ["Rzucali moimi meblami na {n} metrów. Ja tak rzucam frajerami, nie szafkami."],
		"partner_drops": ["Jeden puścił, drugi nie utrzymał. Łamagi, kurwa, łamagi."],
		"shoves": ["Popychali ludzi na chodniku. Na rejonie się tak bez powodu nie robi."],
		"drift": ["Drifty busem pod blokiem. Nawet git, ale psy się przyglądały."],
		"client_knocked": ["Mnie, klienta, na glebę położyli. Pod celą za to by była rozmowa."],
		"client_angry": ["Nerwy mi szarpali jak klawisze na spacerniaku."],
		"client_happy": ["Git chłopaki, pogadało się jak na spacerniaku."],
	},
	2: {
		"stolen": ["Jakiś łobuz ukradł mi sprzed domu – {items} – a chłopcy nic, gapy jedne."],
		"theft_caught": ["Złapałam jednego za rękę, jak mi do kieszeni chował! Złodzieje, łachudry, policję wołać!"],
		"theft_found": ["Liczę po nich wszystko, a tu brakuje – {loot}! Ja mam wszystko spisane w zeszycie, łobuzy."],
		"rivals_took": ["Podjechali jacyś drudzy, {firma}, i wynieśli mi: {ritems}. Myślałam, że to swoi, to im jeszcze drzwi przytrzymałam!"],
		"rivals_beaten": ["Obca firma chciała mi meble podebrać, ale chłopcy ich pogonili, aż im czapki pospadały. Złote dzieci."],
		"thief_scared": ["Złodzieja pogonili, aż się kurzyło. Jak mój Zdzisiu w siedemdziesiątym ósmym."],
		"destroyed": ["{Items} – w drobny mak. To było jeszcze z wiana, psiakrew!"],
		"damage_heavy": ["{zl} zł strat. Tyle to ja mam emerytury przez dwa miesiące!",
				"Najbardziej poobijane: {worst}. Kto tym rzucał, cholera jasna?"],
		"damage_some": ["Trochę obite: {worst}. Przykryję serwetką, nikt nie zobaczy."],
		"no_damage": ["Wszystko całe, nawet kryształy z Czechosłowacji. Cud!"],
		"missing": ["W starym mieszkaniu zostały rzeczy (sztuk: {n}). Mam to sama na wózku przewieźć?"],
		"late": ["Spóźnieni jak autobus do przychodni."],
		"fast": ["Uwinęli się w {min} minut. Nie zdążyłam nawet zaparzyć herbaty."],
		"peds_hit": ["Przechodniów potrącili po drodze: {n}. Pani Krysia z naprzeciwka wszystko widziała."],
		"van_crashes": ["Jeździli tym busem jak pijani milicjanci. Stłuczek: {n}."],
		"beer": ["Piwo w trakcie roboty! Za moich czasów by z roboty wylecieli. I dobrze."],
		"smoke": ["Palili papierosy na klatce, firanki mi przesiąkną."],
		"pee": ["Jeden załatwił się w moje pelargonie! Widziałam, wszystko widziałam!"],
		"fart": ["W mieszkaniu czuć, jakby kapusta się zepsuła. A ja nie gotowałam kapusty."],
		"nap": ["Jeden mi zasnął na wersalce. Jak mój Zdzisiu po obiedzie."],
		"knockdowns": ["Przewracali się co chwilę. Zrobiłabym im rosołku, bo słabi jacyś."],
		"throw": ["Rzucali moimi rzeczami na {n} metrów! Mój serwis z Ćmielowa!"],
		"drift": ["Kręcili busem bączki pod blokiem. Pan Mietek aż balkon zamknął."],
		"shoves": ["Popychali ludzi na chodniku jak w kolejce po pomarańcze."],
		"client_knocked": ["Mnie, starszą kobietę, przewrócili na ziemię! Biodro boli mnie do dziś."],
		"client_angry": ["Ciśnienie skoczyło mi do dwustu. Trzy razy brałam krople."],
		"client_happy": ["Dobrze się z nimi gadało, tacy grzeczni słuchacze."],
		"client_helped": ["Sama im nosiłam drobiazgi, a co, jeszcze mam siłę."],
	},
	3: {
		"stolen": ["Złodziej zawinął mi sprzed domu – {items} – a ja go nie dogonię, ja mam klapki."],
		"theft_caught": ["Jeden pakował moje rzeczy do kieszeni. Ja pakuję do kieszeni tylko kabanosy, i to swoje."],
		"theft_found": ["Po ich wyjeździe patrzę: {loot} – zniknęło. Szybciej niż moja pizza, a to wyczyn."],
		"rivals_took": ["Druga firma, {firma}, zjadła mi z domu: {ritems}. Tak, zjadła. Tak to przeżywam."],
		"rivals_beaten": ["Konkurencja chciała mi podebrać meble, a chłopaki ich rozłożyli jak ja schabowego. Pięknie."],
		"thief_scared": ["Złodzieja pogonili. Ja bym nie pogonił, ale kibicowałem z całych sił."],
		"destroyed": ["{Items} – w drzazgi. Odkładałem na to trzy wypłaty bez piwa!"],
		"damage_heavy": ["{zl} zł strat. Za tyle to ja mam kebaby na pół roku.",
				"Najbardziej poobijane: {worst}. Wyglądało gorzej niż ja po weselu szwagra."],
		"damage_some": ["Trochę obite: {worst}. Nie szkodzi, ja też jestem trochę obity."],
		"no_damage": ["Wszystko całe, nawet telewizor. Mecz obejrzę bez stresu."],
		"missing": ["W starym mieszkaniu zostały rzeczy (sztuk: {n}). Ja ich nie przeniosę, ja mam kręgosłup."],
		"late": ["Spóźnieni. Przez nich przegapiłem pierwszą połowę."],
		"fast": ["Uwinęli się w {min} minut. Szybciej niż ja zjadam pizzę. Prawie."],
		"peds_hit": ["Przechodniów potrąconych po drodze: {n}. A ja myślałem, że to ja jestem zagrożeniem na chodniku."],
		"van_crashes": ["Busem jeździli jak szwagier po imieninach. Dzwonów: {n}."],
		"beer": ["Pili piwo w robocie i nawet nie poczęstowali. To jest dopiero chamstwo."],
		"smoke": ["Palili na klatce, a ja rzucam od trzech lat. Kusiło mnie strasznie."],
		"pee": ["Jeden odlał się pod moim grillem. Grill się obraził."],
		"fart": ["W mieszkaniu śmierdzi, a Grażyna myśli, że to ja. Tym razem to nie ja!"],
		"nap": ["Jeden poszedł spać w trakcie roboty. Szanuję, ale to moja specjalność."],
		"knockdowns": ["Przewracali się co chwilę. A ja myślałem, że to ja mam problem z równowagą."],
		"throw": ["Rzucali moimi rzeczami na {n} metrów. Ja tak daleko to nawet nie chodzę."],
		"drift": ["Kręcili bączki busem pod blokiem. Aż mi piwo z ręki wypadło."],
		"shoves": ["Popychali ludzi na chodniku. Mnie by nie przepchnęli, ale innych tak."],
		"client_knocked": ["Mnie przewrócili! Pół godziny wstawałem, a sąsiedzi nagrywali."],
		"client_angry": ["Ciśnienie mi skoczyło tak, że musiałem zjeść coś słodkiego na uspokojenie."],
		"client_happy": ["Fajnie się z nimi gadało o piłce. Znają się prawie tak dobrze jak ja."],
		"client_helped": ["Sam im pomagałem nosić. Pilot i paczkę chipsów. Też się liczy."],
	},
	4: {
		"stolen": ["Złodziej zawinął mi sprzed domu – {items} – szybciej niż bot na wyprzedaży kart graficznych."],
		"theft_caught": ["Jeden chował moje rzeczy do kieszeni. Myślał, że nie widzę, a ja mam minus siedem i widzę WSZYSTKO."],
		"theft_found": ["Porównałem stan z arkuszem: brakuje – {loot}. Excel nie kłamie. Zwrot i kara potrącone."],
		"rivals_took": ["{firma} przeprowadziła atak typu man-in-the-middle na moje mieszkanie. Straty: {ritems}."],
		"rivals_beaten": ["Obca ekipa próbowała przejąć moje meble. Atak odparty, logi czyste, wróg na chodniku."],
		"thief_scared": ["Złodzieja pogonili jak bossa na ostatnim etapie. Szacun."],
		"destroyed": ["{Items} – w arkuszu zmieniam status na: ZNISZCZONE. Nie do odzyskania, nawet z kopii zapasowej. Idę popłakać."],
		"damage_heavy": ["{zl} zł strat. Za tyle miałbym nową kartę graficzną.",
				"Najbardziej poobijane: {worst}. Wygląda jak tekstura na najniższych ustawieniach."],
		"damage_some": ["Trochę obite: {worst}. Drobne błędy graficzne, da się żyć."],
		"no_damage": ["Zero uszkodzeń. Sprawdziłem wszystko pod lupą. Dosłownie, mam lupę."],
		"missing": ["W starym mieszkaniu zostały rzeczy (sztuk: {n}). Questu nie ukończono."],
		"late": ["Spóźnieni. Deadline minął, a ja mam to zapisane co do sekundy."],
		"fast": ["Uwinęli się w {min} min. Rekord świata w speedrunie przeprowadzek. Zgłaszam do rankingu."],
		"peds_hit": ["Przechodniów potrąconych po drodze: {n}. Jak w tej grze, w którą mama nie pozwalała mi grać."],
		"van_crashes": ["Busem jechali jak w grze bez prawa jazdy. Kolizji: {n}. Policzyłem."],
		"beer": ["Pili piwo w trakcie pracy. Mama mówi, że to nieprofesjonalne. Mama ma rację."],
		"smoke": ["Palili na klatce. Mój oczyszczacz powietrza świecił na czerwono."],
		"pee": ["Jeden odlał się w moim ogródku. Nagrałem to. Nie wiem po co, ale nagrałem."],
		"fart": ["W mieszkaniu śmierdzi tak, że czujnik jakości powietrza pokazał błąd."],
		"nap": ["Jeden poszedł AFK i spał w trakcie roboty. Kick z drużyny."],
		"knockdowns": ["Przewracali się co chwilę, jakby mieli zbugowaną fizykę ragdolla."],
		"throw": ["Rzucali moimi rzeczami na {n} metrów. Policzyłem trajektorię. Nie była optymalna."],
		"drift": ["Kręcili busem bączki pod blokiem. Sąsiad myślał, że kręcą film."],
		"shoves": ["Popychali ludzi na chodniku jak NPC-ów."],
		"client_knocked": ["Mnie, klienta, przewrócili! Okulary poleciały mi na dwa metry!"],
		"client_angry": ["Tak mnie zdenerwowali, że musiałem zrobić przerwę i pograć na uspokojenie."],
		"client_happy": ["Fajnie się gadało. Jeden nawet wiedział, co to jest RPG."],
		"client_helped": ["Sam im nosiłem rzeczy. Karton z kablami. Liczy się jako cardio."],
	},
	5: {
		"stolen": ["Złodziej zabrał mi sprzed domu – {items} – a ci idioci nawet nie zauważyli. Oh hell no."],
		"theft_caught": ["Jeden chował moje rzeczy do kieszeni! Przy mnie! Złapałam go za rękę i nie puściłam."],
		"theft_found": ["Po robocie patrzę: brakuje – {loot}. Myśleli, że Tonya nie zauważy? Tonya zauważa wszystko."],
		"rivals_took": ["Podjechała {firma} i zabrała mi: {ritems}! Prosto z domu! A moja ekipa? Looking like fools!"],
		"rivals_beaten": ["Konkurencja chciała mnie okraść, a oni im pokazali, whose house this is. Yes, sir!"],
		"thief_scared": ["Złodzieja pogonili. Good job, ale ja bym go jeszcze dogoniła."],
		"destroyed": ["{Items} – rozjebane. To przypłynęło z Ameryki, motherfuckers!"],
		"damage_heavy": ["{zl} zł strat! Tyle zarabiam w salonie przez miesiąc!",
				"Najbardziej poobijane: {worst}. Jakby autobusem po tym przejechali."],
		"damage_some": ["Trochę obite: {worst}. Okej, przeżyję. Ale zapamiętam."],
		"no_damage": ["Wszystko całe, nawet moje lakiery. Amazing!"],
		"missing": ["W starym mieszkaniu zostały rzeczy (sztuk: {n}). Mam je sama nosić? Seriously?"],
		"late": ["Spóźnieni. W LA mój autobus się nie spóźniał. No, prawie."],
		"fast": ["W {min} minut zrobione. Szybciej niż hybryda u mnie w salonie!"],
		"peds_hit": ["Przechodniów potrąconych po drodze: {n}. Jesus Christ, wy jeździcie gorzej niż ja autobusem."],
		"van_crashes": ["Kolizji busem: {n}. Dwanaście lat jeździłam autobusem po LA i miałam mniej."],
		"beer": ["Pili piwo w robocie i nawet nie poczęstowali. Rude!"],
		"smoke": ["Palili na klatce. Teraz moje lakiery śmierdzą fajkami."],
		"pee": ["Jeden odlał się pod moim domem. Widziałam wszystko. WSZYSTKO."],
		"fart": ["W mieszkaniu śmierdzi, jakby ktoś tam zdechł. Zbyszek mówi, że to nie on."],
		"nap": ["Jeden poszedł spać w trakcie roboty. Obudziłam go. Szybko wstał."],
		"knockdowns": ["Przewracali się co chwilę. Pijani byli czy co?"],
		"throw": ["Rzucali moimi rzeczami na {n} metrów! Ja tak daleko rzucam tylko kapciem w Zbyszka."],
		"drift": ["Kręcili busem bączki pod blokiem. Fast and Furious, kurwa."],
		"shoves": ["Popychali ludzi na chodniku. Mnie by nie popchnęli. Mnie się nie popycha."],
		"client_knocked": ["Mnie przewrócili! Tonyę! Na ziemię! Biodro boli mnie do dziś!"],
		"client_angry": ["Tak mnie wkurwili, że krzyczałam po angielsku i po polsku naraz."],
		"client_happy": ["Fajnie się z nimi gadało. Jeden nawet wiedział, gdzie jest Los Angeles."],
		"client_helped": ["Sama im nosiłam rzeczy. Tonya nie czeka, Tonya robi."],
	},
	6: {
		"stolen": ["Ktoś zabrał mi sprzed domu: {items}. Ekipa patrzyła. Ja patrzyłem, jak patrzą."],
		"theft_caught": ["Jeden włożył moje rzeczy do swojej kieszeni. Porozmawialiśmy. Cicho. Wyjął."],
		"theft_found": ["Po robocie policzyłem. Brakuje: {loot}. Nie pytam kto. Wiem kto."],
		"rivals_took": ["{firma} zabrała mi: {ritems}. Z mojego domu. Przy mojej ekipie. Będziemy o tym rozmawiać."],
		"rivals_beaten": ["Ktoś obcy sięgnął po moje. Ekipa wytłumaczyła, że nie warto. Lubię ludzi, którzy umieją tłumaczyć."],
		"thief_scared": ["Złodzieja pogonili. Dobrze. Oszczędzili mi biegania, a jemu rozmowy ze mną."],
		"destroyed": ["{Items}. Na kawałki. Minuta ciszy. A teraz, kurwa, rachunek."],
		"damage_heavy": ["Straty: {zl} zł. Zapisałem. Tuszem.",
				"Najbardziej ucierpiało: {worst}. Pożegnaliśmy się z klasą."],
		"damage_some": ["Drobne rysy: {worst}. Patyna. Wybaczam."],
		"no_damage": ["Wszystko całe. Nawet winyle. Szczególnie winyle."],
		"missing": ["Rzeczy, które nie dojechały: {n}. Ja czekam, synku. Umiem czekać."],
		"late": ["Spóźnili się. Ja się spóźniam z klasą. Oni po prostu się spóźnili."],
		"fast": ["Czas: {min} min. Krócej niż moje intro."],
		"peds_hit": ["Przechodniów potrąconych po drodze: {n}. Większość to klienci mojej pralni. Teraz na pewno."],
		"van_crashes": ["Kolizji busem naliczyłem: {n}. Każda nie w rytm."],
		"police_fines": ["Policja sprawdzała moje rzeczy. Kontroli: {n}. Pytali o pralnie. Znowu."],
		"run_over": ["Jeden przejechał drugiego busem. Rodziny się nie przejeżdża, synku."],
		"beer": ["Pili w pracy. Bez toastu. To mnie zabolało najbardziej."],
		"smoke": ["Palili przy moim swetrze. Mama już wie."],
		"pee": ["Jeden podlał mi ogródek. Nie wodą. Obserwowałem w milczeniu."],
		"fart": ["W salonie wisi niski ton. Od wczoraj."],
		"nap": ["Jeden zasnął w pracy. Oddychał równo, na cztery. Nie budziłem."],
		"knockdowns": ["Przewracali się regularnie. Prawie dało się do tego rapować."],
		"throw": ["Rzucali moimi rzeczami. Rekord: {n} metrów. Kariery z tego nie będzie."],
		"partner_drops": ["Jeden puścił, drugi patrzył. Duet się rozpadł."],
		"drift": ["Kręcili busem bączki. Przyznaję, uniosłem brew."],
		"shoves": ["Popychali ludzi na chodniku. Ja tam mówię: przepraszam. Schodzą sami."],
		"client_knocked": ["Przewrócili mnie. Podnosiło mnie pięciu sąsiadów. Z szacunkiem."],
		"client_angry": ["Byłem tak spokojny, że sąsiedzi zaczęli się pakować."],
		"client_happy": ["Dobra rozmowa. Mało słów, dużo kiwania."],
		"client_helped": ["Sam zaniosłem parę drobiazgów. Proszę o tym nie rozpowiadać."],
	},
	7: {
		"stolen": ["Ladrón zabrał mi sprzed domu: {items}! A ekipa co? Postój, silnik zgaszony!"],
		"theft_caught": ["Jeden pakował moje rzeczy do kieszeni! W lusterku go widziałem, cabróna!"],
		"theft_found": ["Liczę bagaże, hombre, i brakuje: {loot}! Pasażer na gapę to jedno, ale bagaż na gapę?!"],
		"rivals_took": ["{firma} zrobiła mi lewy kurs: {ritems}! Bez licznika! A ekipa stała na postoju!"],
		"rivals_beaten": ["Konkurencja chciała mi podebrać pasażerów, znaczy meble! Wysadzeni w biegu! Olé!"],
		"thief_scared": ["Złodzieja pogonili jak pasażera bez biletu! Ole!"],
		"destroyed": ["{Items} - do kasacji! Nawet mój kuzyn blacharz się przeżegnał!"],
		"damage_heavy": ["Szkód na {zl} zł! Tyle to ja mam za miesiąc nocek, hombre!",
				"Najbardziej skasowane: {worst}. Czołówka, amigo."],
		"damage_some": ["Lekka stłuczka: {worst}. Kuzyn wyklepie."],
		"no_damage": ["Zero rys! Jak taksówka przed przeglądem!"],
		"missing": ["Bagaże zostawione na starym postoju: {n} szt. Kto po nie pojedzie? No ja, i sam sobie zapłacę!"],
		"late": ["Spóźnieni, hombre. A mówiłem, że znam skrót."],
		"fast": ["Czas przejazdu: {min} min! Ja bym zdążył, ale tylko skrótem!"],
		"peds_hit": ["Przechodniów potrąconych po drodze: {n}. Madre mía, od tego są pasy, a nie punkty!"],
		"van_crashes": ["Kolizji busem: {n}. Dwadzieścia lat jeżdżę i nie mam tylu! No, prawie!"],
		"police_fines": ["Kontroli policji po drodze: {n}! Trzeba było jechać skrótem, amigos!"],
		"run_over": ["Jeden przejechał drugiego busem! Własnego kolegę! Lusterka, hombre, LUSTERKA!"],
		"beer": ["Pili piwo, a potem do busa! I nawet nie zapytali: amigo, a ty? No jak tak można!"],
		"smoke": ["Palili na klatce. Zapach jak w taryfie z dziewięćdziesiątego drugiego."],
		"pee": ["Jeden zrobił sobie postój przy moich krzakach. Postój techniczny, cabrón!"],
		"fart": ["W mieszkaniu śmierdzi jak po nocnym kursie z kebabem. Szyby otwarte od rana!"],
		"nap": ["Jeden uciął sobie sjestę. Szanuję tradycję, ale nie za moje pesos!"],
		"knockdowns": ["Co chwilę któryś leżał. Łyse opony, amigo, łyse opony."],
		"throw": ["Bagaż leciał {n} metrów! Lotnisko jest po drugiej stronie miasta, hombre!"],
		"partner_drops": ["Jeden puścił, drugi nie utrzymał. Dwóch kierowców, zero kierownicy."],
		"drift": ["Bączki busem pod blokiem! Ay, łezka mi poleciała. Pięknie weszli w zakręt."],
		"shoves": ["Popychali ludzi na chodniku. Bez kierunkowskazu!"],
		"client_knocked": ["Potrącili mnie w moim domu! Kapelusz poleciał osobno, ja osobno!"],
		"client_angry": ["Tak mnie wkurzyli, że zapomniałem polskiego! Mówiłem tylko: ay, ay, ay!"],
		"client_happy": ["Pogadaliśmy jak na postoju! O życiu, o korkach, o kuzynach!"],
		"client_helped": ["Sam im nosiłem bagaże! I napiwku nie dostałem, hombre!"],
	},
	8: {
		"stolen": ["Złodziej wziął sprzed domu: {items}! Mam jego zdjęcie! Kciuk w połowie kadru, ale reszta to on!"],
		"theft_caught": ["Jeden pan chował moje rzeczy do kieszeni! Zrobiłem serię! Dwanaście klatek! Można z tego zrobić film!"],
		"theft_found": ["Porównałem zdjęcia przed i po: brakuje - {loot}! Zagadka! Uwielbiam zagadki! Oddajcie!"],
		"rivals_took": ["Przyjechała druga firma, {firma}, i zabrała: {ritems}! Myślałem, że to atrakcja! To NIE była atrakcja!"],
		"rivals_beaten": ["Dwie ekipy biły się o moje meble! Czułem się taki ważny! Zdjęć: trzysta! Ostrych: cztery!"],
		"thief_scared": ["Pogoń za złodziejem! Na żywo! Za darmo! W Paryżu tego nie mieli!"],
		"destroyed": ["{Items} - w kawałkach! Każdy kawałek sfotografowany osobno! Będzie wystawa!"],
		"damage_heavy": ["Szkody na {zl} zł! Targowałem się ze sobą, żeby mniej bolało. Nie pomogło!",
				"Najbardziej zniszczone: {worst}! Zdjęcie przed: piękne! Zdjęcie po: aiya!"],
		"damage_some": ["Trochę obite: {worst}! U nas mówią: ma historię! Teraz ma historię!"],
		"no_damage": ["Nic nie zbite! Szukałem z lupą! Potem z drugą lupą! Nic!"],
		"missing": ["Nie dojechały rzeczy, sztuk: {n}! Są na zdjęciu numer trzy! Na zdjęciu numer dziewięćset już nie!"],
		"late": ["Spóźnili się! Ale dzięki temu był zachód słońca! Trzydzieści zdjęć zachodu!"],
		"fast": ["Tylko {min} min! Zmieniałem obiektyw i już było po wszystkim! Proszę powtórzyć!"],
		"peds_hit": ["Przechodniów potrąconych po drodze: {n}! Czy to jakiś festyn?! Nikt mi nie umiał odpowiedzieć!"],
		"van_crashes": ["Kolizji busem: {n}! Siedziałem przy oknie, wszystko widziałem! Lepsze niż safari!"],
		"police_fines": ["Kontroli policji: {n}! Mam zdjęcie z policjantem! Bardzo miły, kazał skasować!"],
		"run_over": ["Jeden pan przejechał drugiego pana busem! Ten wstał! Jacy tu wytrzymali ludzie!"],
		"beer": ["Pili zimne piwo w trakcie pracy! Zimne! Żołądek! Proponowałem gorącą wodę! Odmówili!"],
		"smoke": ["Palili na klatce! Myślałem, że mgła! Zrobiłem jej zdjęcia!"],
		"pee": ["Jeden pan podlał mi krzak. Osobiście. W przewodniku nic o tym nie ma, dopiszę!"],
		"fart": ["W mieszkaniu zapach! Zapytałem sąsiadów, czy to bigos! Nie był to bigos!"],
		"nap": ["Jeden zasnął w trakcie! Przykryłem kocem i mówiłem ciszej! Prawie ciszej!"],
		"knockdowns": ["Przewracali się jak w kabarecie! Klaskałem! Potem zrozumiałem, że to nie było specjalnie!"],
		"throw": ["Rzut moim meblem na {n} metrów! Rekord kraju? Proszę o potwierdzenie na piśmie!"],
		"partner_drops": ["Jeden puścił, drugi nie utrzymał! Aiya! W zwolnionym tempie wygląda to pięknie!"],
		"drift": ["Bus kręcił kółka pod blokiem! Pokaz specjalny! Czy trzeba dopłacić?!"],
		"shoves": ["Popychali ludzi na chodniku! Jak u nas w metrze o ósmej! Aż się wzruszyłem!"],
		"client_knocked": ["Przewrócili mnie! Leżałem i robiłem zdjęcia sufitu! Bardzo ładny sufit!"],
		"client_angry": ["Zdenerwowałem się tak, że przez całą minutę nic nie mówiłem! Pytajcie żonę, to się nie zdarza!"],
		"client_happy": ["Wspaniale się rozmawiało! Mówiłem trzy godziny! Słuchali! Chyba słuchali!"],
		"client_helped": ["Pozwolili mi nosić! Mnie! Prawdziwy karton! Oprawię to zdjęcie!"],
	},
	9: {
		"stolen": ["Ukradziono mienie osoby publicznej: {items}! Komendant powiadomiony! Nagrałem mu się dwa razy!"],
		"theft_caught": ["Przyłapałem jednego z ręką w szufladzie. W moim urzędzie by awansował, ale u mnie w domu NIE!"],
		"theft_found": ["Inwentaryzacja wykazała braki: {loot}! Spis robiłem osobiście, z pieczątką na każdej stronie!"],
		"rivals_took": ["Firma {firma} weszła bez przetargu i zabrała: {ritems}! Bez wadium! BEZ WADIUM!"],
		"rivals_beaten": ["Obroniono mienie przed obcą firmą. Wnioskowałem o medal. Do siebie. Wniosek rozpatruję."],
		"thief_scared": ["Złodziej przepędzony! W raporcie napiszę, że razem ze mną. Stałem przecież blisko."],
		"destroyed": ["{Items}: wykreślono ze stanu! Powód: BARBARZYŃSTWO!"],
		"damage_heavy": ["Straty: {zl} zł! Za tyle buduje się pół ławki! Wiem, bo drugi rok ją buduję!",
				"Najbardziej ucierpiało: {worst}. Minuta ciszy odbyła się o czternastej."],
		"damage_some": ["Drobne uszkodzenia: {worst}. Wpisałem \"zabytek\" i sprawa zamknięta."],
		"no_damage": ["Zero szkód! Komisja szukała! Komisja klęczała na podłodze z lupą! Komisję bolą kolana!"],
		"missing": ["Brakuje rzeczy, sztuk: {n}! Rozpisuję śledztwo i trochę płaczę!"],
		"late": ["Termin przekroczono. Jak na inwestycję publiczną i tak rekord."],
		"fast": ["Czas realizacji: {min} min! Sprawdziłem na złotym zegarku, potem na działającym!"],
		"peds_hit": ["Potrąceni przechodnie: {n}. To byli WYBORCY, panowie! Każdy głos się liczy!"],
		"van_crashes": ["Kolizje busem: {n}. Tyle samo co moich interpelacji i podobny skutek."],
		"police_fines": ["Kontrole policji: {n}! Powołali się na mnie? I co? Nic?! To zadzwonię JESZCZE RAZ!"],
		"run_over": ["Pracownik przejechał pracownika! W godzinach pracy! Bez oddelegowania!"],
		"beer": ["Alkohol na służbie! I ani jednego toastu za gospodarza! To drugie bolało bardziej!"],
		"smoke": ["Palono pod tabliczką z zakazem. Tabliczkę wieszałem ja. Boli mnie to osobiście."],
		"pee": ["Oddano mocz w miejscu przyszłego pomnika! MOJEGO!"],
		"fart": ["Zanieczyszczono powietrze w gabinecie! Norma przekroczona, okno otwarte, godność utracona!"],
		"nap": ["Spali w godzinach pracy! Bez etatu! To przywilej, na który ja pracowałem trzydzieści lat!"],
		"knockdowns": ["Załoga przewracała się bez zezwolenia i poza wyznaczonym miejscem."],
		"throw": ["Mebel w locie na {n} metrów! Przestrzeń powietrzna jest POZA moją kompetencją, ale protestuję!"],
		"partner_drops": ["Jeden puścił, drugi nie dopilnował. Czyli klasyczna spółka skarbu państwa."],
		"drift": ["Poślizgi busem pod blokiem! Na MOIM asfalcie! Kładzionym w dwóch kadencjach!"],
		"shoves": ["Popychali obywateli! Obywateli popycha się PISEMNIE!"],
		"client_knocked": ["Powalono MNIE! Osobę publiczną! Prawie na posadzkę z herbem!"],
		"client_angry": ["Podnieśli mi ciśnienie do poziomu sesji budżetowej!"],
		"client_happy": ["Wysłuchali całego przemówienia! Z bisem! Złoci ludzie!"],
		"client_helped": ["Nosiłem własnoręcznie! Dołączam do życiorysu: \"doświadczenie fizyczne\"."],
	},
	10: {
		"stolen": ["Sprzed domu wyparowało: {items}. W koszty już tego nie wpiszę, a miałem, kurwa, gotową rubrykę."],
		"theft_caught": ["Jeden chował mi towar do kieszeni! U mnie w firmie robi się to chociaż po godzinach!"],
		"theft_found": ["Przeprowadziłem inwentaryzację. Na stanie brakuje: {loot}. Nota obciążeniowa poszła."],
		"rivals_took": ["W trakcie usługi wjechała {firma} i przejęła: {ritems}. Wrogie przejęcie, panowie. Dosłownie."],
		"rivals_beaten": ["Konkurencja chciała wejść na mój rynek i dostała po ryju. Tak się robi gospodarkę."],
		"thief_scared": ["Pogonili złodzieja sprawniej niż ja komornika. Wyrazy uznania."],
		"destroyed": ["{Items} - spisane ze stanu. Protokół zniszczenia w trzech egzemplarzach, kurwa.",
				"Zniszczyli mi: {items}. To był majątek firmy! Tej na żonę, ale firmy!"],
		"damage_heavy": ["Szkody na {zl} zł. Za tyle mam cały dział marketingu na rok. Siostrzeńca.",
				"Najbardziej ucierpiało: {worst}. Miało się amortyzować pięć lat, a nie pięć schodów."],
		"damage_some": ["Drobne uszkodzenia: {worst}. Sprzedam jako powystawowe."],
		"no_damage": ["Zero strat. ZERO. Sprawdziłem trzy razy, bo liczyłem na rabat."],
		"missing": ["Nie dojechały rzeczy, sztuk: {n}. Protokół odbioru podpisałem, ale krzywo. Specjalnie."],
		"late": ["Spóźnili się bardziej niż moje przelewy, a to jest, kurwa, osiągnięcie."],
		"fast": ["Obrobili się w {min} min. Gdybym wiedział, płaciłbym od godziny."],
		"peds_hit": ["Po drodze skosili przechodniów, sztuk: {n}. BHP leży. Przechodnie też."],
		"van_crashes": ["Stłuczek busem: {n}. Odkupię ten wrak. Dam dwie stówy i wizytówkę."],
		"police_fines": ["Kontroli policji: {n}. Uczcie się, panowie: teczka na kolana i mówi się, że wieziecie dokumenty."],
		"run_over": ["Jeden przejechał drugiego busem i nikt tego nie zgłosił. Wzorowa firma. Poczułem się jak u siebie."],
		"beer": ["Pili piwo w godzinach pracy i nie zaproponowali prezesowi. To się nazywa wykluczenie."],
		"smoke": ["Na papierosie spędzili siedemnaście minut. Mierzyłem. Proszę odliczyć."],
		"pee": ["Jeden odlał się w miejscu nieprzeznaczonym. Wartość nieruchomości spadła o trzy procent."],
		"fart": ["Jeden puścił takiego bąka, że musiałem przewietrzyć strategię firmy."],
		"nap": ["Jeden zasnął w trakcie zlecenia. Chrapania nie było w cenniku, sprawdzałem."],
		"knockdowns": ["Przewracali się jeden po drugim, zupełnie jak moje spółki."],
		"throw": ["Rzucili moim meblem na {n} metrów. Logistyka ekspresowa, ale chujowa."],
		"partner_drops": ["Jeden puścił, drugi nie utrzymał. Typowa spółka cywilna."],
		"drift": ["Kręcili busem bączki pod oknem. Na czyim paliwie, się pytam?!"],
		"shoves": ["Popychali przechodniów. Panowie, to są potencjalni klienci! Popycha się PRACOWNIKÓW!"],
		"client_knocked": ["Przewrócili mnie. Prezesa. Faktury latały po całej okolicy. Zapłaconej nie znalazłem żadnej."],
		"client_angry": ["Podnieśli mi ciśnienie bardziej niż urząd skarbowy. Doceniam rozmach, nie doceniam usługi."],
		"client_happy": ["Słuchali moich rad biznesowych przez całą przeprowadzkę i nikt nie uciekł. To się nie zdarza."],
		"client_helped": ["Pomagałem im nosić. Osobiście. Fakturę za nadzór wysłałem osobno."],
	},
	11: {
		"stolen": ["Sprzed domu zniknęło: {items}. Kochani, jak ktoś zobaczy to na aukcji, dajcie znać, mam alerty!",
				"Złodziej wziął sprzed domu: {items}! Mam nagranie! Jest na nim głównie moja twarz, ale za uchem coś ucieka!"],
		"theft_caught": ["Jeden pakował mi rzeczy do kieszeni! NA LAJWIE! Człowieku, tu była setka świadków! No, dwunastu!",
				"Przyłapałam jednego, jak chował moje rzeczy do kieszeni! NA ŻYWO! Ludzie pisali: za tobą, {name}, za tobą!"],
		"theft_found": ["Po przeprowadzce brakuje: {loot}. Sprawdziłam na starych zdjęciach, a zdjęć mam czterdzieści tysięcy.",
				"Oglądam nagranie z dziewiątej: jest. Z dziesiątej: nie ma! Zniknęło: {loot}! Kochani, zostałam DETEKTYWEM!"],
		"rivals_took": ["Wjechała {firma} i zabrała: {ritems}. Bez pytania, bez oznaczenia, bez KLASY.",
				"Przyjechała {firma} i wyniosła mi: {ritems}! Myślałam, że to wasi! Machałam im!"],
		"rivals_beaten": ["Pobili się z konkurencją na moim trawniku i to jest mój najlepiej klikający się materiał od lat."],
		"thief_scared": ["Przegonili złodzieja! Mam to w zwolnionym tempie! Prawdziwi bohaterowie, takich się nie retuszuje!",
				"Pogonili złodzieja! Biegł idealnie pod słońce! Piękne ujęcie!"],
		"destroyed": ["{Items} - już tylko na zdjęciach. Dosłownie. Na zdjęciach wygląda pięknie.",
				"Zniszczyli mi: {items}. To było z barteru, więc oficjalnie nigdy tego nie miałam, ale BOLI!",
				"{Items}: nie żyje. Puściłam smutną muzyczkę. Pan na dole prosił, żeby ciszej."],
		"damage_heavy": ["Szkody na {zl} zł. Tyle kosztuje jedna szczera relacja. No dobra, pół.",
				"Najbardziej ucierpiało: {worst}. Zrobiłam zdjęcie pożegnalne. Czarno-białe.",
				"Straty: {zl} zł! To jest osiem współprac! Albo osiemset, zależy, czy liczyć szampon!",
				"Najbardziej poobijane: {worst}. Kochani, żaden filtr tego nie złapie. Sprawdziłam wszystkie."],
		"damage_some": ["Drobne rysy: {worst}. Dałam filtr i jakby nic. Ale w realu widzę!",
				"Lekko obite: {worst}. Fotografuję z drugiej strony i nie ma tematu."],
		"no_damage": ["Ani jednej rysy! ANI JEDNEJ! Szukałam z lampą pierścieniową!",
				"Ani ryski! Sprawdzałam z lampą pierścieniową! Nawet na mnie nic nie znaleźli!"],
		"missing": ["Nie dojechały rzeczy, sztuk: {n}. To nie jest minimalizm, kochani, to jest BRAK.",
				"Nie dojechały rzeczy, sztuk: {n}! W tym chyba moja ulubiona ściana! No, tło!"],
		"late": ["Spóźnili się tak, że zdążyłam mieć dwie dramy i jedno pojednanie.",
				"Tak długo, że bateria mi padła DWA razy. Widziałam życie bez telefonu. Nie polecam."],
		"fast": ["Zrobili to w {min} min! Ja tyle wybieram czcionkę!", "Zrobili to w {min} minut! Ja w tyle robię jedną brew!"],
		"peds_hit": ["Po drodze potrącili przechodniów, sztuk: {n}. Nie wrzucam, bo platforma tego nie przepuści. Próbowałam.",
				"Potrąceni przechodnie: {n}! Jeden mnie obserwował! OBSERWOWAŁ, kochani!"],
		"van_crashes": ["Stłuczek busem: {n}. Moje rzeczy przeżyły więcej kraks niż moje współprace.", "Kolizji busem: {n}. Myślałam, że to basy."],
		"police_fines": ["Policja zatrzymała ich tyle razy: {n}. Policjant mnie nie obserwuje. Najgorszy moment dnia.",
				"Kontroli policji: {n}! Mundur super, światło niebieskie, wyszłam bosko!"],
		"run_over": ["Jeden przejechał drugiego busem, a potem przybili piątkę. Męska przyjaźń. Płakałam.",
				"Przejechali WŁASNEGO kolegę! Kochani, a ja myślałam, że to u mnie na profilu jest toksycznie!"],
		"beer": ["Pili piwo w pracy i etykieta była BOKIEM do kamery. Amatorzy.",
				"Pili piwo i nawet nie obrócili etykiety do kamery! Zero wyczucia!"],
		"smoke": ["Palili przy białych ścianach. Teraz mam ściany w kolorze »latte«. Mówię, że tak chciałam.",
				"Futro śmierdzi fajkami! Piorę je w płynie do naczyń i łzach!"],
		"pee": ["Jeden zrobił siku w kąciku mindfulness. Teraz to jest kącik sika.",
				"Jeden nasikał mi w mieszkaniu! Musiałam to ZAMAZAĆ! Dwie godziny montażu!"],
		"fart": ["Jeden puścił bąka na lajwie. Najwięcej komentarzy w historii kanału. Ani jeden o mnie.",
				"Ktoś puścił bąka w trakcie transmisji. Czat zwariował. Mój najlepszy dzień w tym roku."],
		"nap": ["Jeden zasnął w połowie roboty. Dodałam mu maseczkę i oznaczyłam markę.",
				"Jeden zasnął w robocie. Dorysowałam mu wąsy. On nadal nie wie."],
		"knockdowns": ["Przewracali się tak często, że zrobiłam z tego kompilację. Trzy minuty. Sama akcja.",
				"Przewracali się tak często, że zrobiłam z tego składankę. Trzy minuty! Z muzyczką!"],
		"throw": ["Rzucili moim meblem na {n} metrów. Pytacie w komentarzach, czy to fejk. NIE, kochani. Niestety.",
				"Rzucali meblami na {n} metrów! W zwolnionym tempie wygląda pięknie. Na żywo KRZYCZAŁAM!"],
		"partner_drops": ["Jeden puścił, drugi został z całością. Znam to ze współprac."],
		"drift": ["Kręcili bączki busem z moją garderobą w środku. Futra się wymieszały. Kolorami!",
				"Driftowali busem z moją toaletką! Lusterko widziało rzeczy, których nie zapomni!"],
		"shoves": ["Popychali ludzi na ulicy. A to mogli być moi obserwujący! No, ktoś tam mógł być!",
				"Popychali ludzi na ulicy! Myślałam, że to wyzwanie z internetu, i też jednego popchnęłam! Przepraszam pana!"],
		"client_knocked": ["Przewrócili MNIE. Na szpilkach. Rzęsę znaleziono dopiero wieczorem, była na Kamilu.",
				"Przewrócili MNIE! Obcas złamany, rzęsa w zlewie, godność nie wiem gdzie!"],
		"client_angry": ["Tak mnie zdenerwowali, że zapomniałam wciągnąć brzuch. W relacji to widać. Nie wybaczę.",
				"Byłam tak zła, że wyszła mi zmarszczka! JEDNA! Ale TRWAŁA!"],
		"client_happy": ["Tak mi się dobrze gadało, że zapomniałam nagrywać. Pierwszy raz od czterech lat.",
				"Słuchali mnie! Bez telefonów w rękach! Aż nie wiedziałam, co mówić!"],
		"client_helped": ["Sama nosiłam! Własnymi rękami! Jest jedno zdjęcie, rozmazane, ale JEST!",
				"Nosiłam SAMA! Mam dowód! Osiemdziesiąt cztery zdjęcia dowodu!"],
	},
}

## Wydarzenia: [klucz, waga (kolejność), teksty]. {ekipa} {item} {items} {worst} {n} {zl} {min} {name},
## {firma} {ritems} - konkurencja, która podjechała (RivalCrew), i co wywiozła
const EVENTS: Dictionary = {
	"stolen": ["Jakiś typ zawinął mi sprzed nosa – {items} – a {ekipa} stali jak słupy soli.",
			"Zniknęło mi z chodnika: {items}. Złodziej spierdolił, a ja zostałem z niczym.",
			"Kurwa, w biały dzień poszło z ulicy: {items}. Kto zostawia rzeczy na chodniku?!"],
	"theft_caught": ["Złapałem jednego na gorącym uczynku – chował moje rzeczy do kieszeni. Złodzieje, a nie przeprowadzka.",
			"Jeden z nich pakował moje rzeczy do kieszeni, jakby był u siebie. Widziałem, kurwa, wszystko.",
			"Przeprowadzka z bonusem: jeden próbował mi coś zajumać. Przyłapany, ale niesmak został."],
	"theft_found": ["Po ich wyjeździe brakowało: {loot}. Zwrot i kara potrącone z rachunku, ale zaufania już nie odzyskają.",
			"Patrzę po robocie – a tu {loot} wyparowało. Przypadek? Nie sądzę.",
			"Lepkie ręce ma ta ekipa. Zniknęło mi: {loot}. Odliczyłem z wypłaty z nawiązką."],
	"rivals_took": ["W trakcie roboty podjechała {firma} i wyniosła mi: {ritems}. A {ekipa} patrzyli jak na film.",
			"Zamawiam jedną firmę, przyjeżdżają dwie, a druga zabiera: {ritems}. Do SWOJEGO busa. Ja pierdolę.",
			"{firma} obrobiła mi mieszkanie w biały dzień, zniknęło: {ritems}. Pilnować to nie łaska?"],
	"rivals_beaten": ["Konkurencja próbowała podebrać mi meble, ale {ekipa} pogonili ich, aż się kurzyło. Szacun.",
			"Pod domem bitwa dwóch firm przeprowadzkowych o moje rzeczy. Moi wygrali. Lepsze niż telewizja."],
	"thief_scared": ["Plus za to, że pogoniliście złodzieja. Spierdalał, aż się kurzyło.",
			"Widziałem akcję ze złodziejem, {ekipa} spłoszyli go jak gołębia."],
	"destroyed": ["{Items} – w drzazgi. To była pamiątka po babci, kurwa!",
			"Zamawiałem przeprowadzkę, a nie rozbiórkę. RIP: {items}.",
			"Rozpierdolone w drobny mak: {items}. Brawo, kurwa, brawo."],
	"damage_heavy": ["Połowa rzeczy wygląda, jakby przeszła przez wojnę. Szkody na {zl} zł.",
			"Najbardziej poobijane: {worst}. Kto tym, kurwa, rzucał o ścianę?",
			"{zl} zł strat. Za tyle to ja bym sam przeniósł, na plecach."],
	"damage_some": ["Parę rys tu i tam, najbardziej poobijane: {worst}. Przeżyję.",
			"{Worst} ma nowe wgniecenia. Dzięki, kurwa.", "Drobne obicia na {zl} zł. Przeżyję."],
	"no_damage": ["Ani jednej ryski, jak w muzeum.", "Wszystko całe, nawet szklanki. Szok.",
			"Nic nie stłukli. Pierwszy raz w życiu coś takiego widzę."],
	"missing": ["W starym mieszkaniu dalej czekają rzeczy (sztuk: {n}). Mam to sobie sam przenieść?",
			"Część rzeczy zapomnieli ({n} szt.). Chyba na pamiątkę zostawili.",
			"Brakuje mi rzeczy: {n}. Gdzie to jest, w lombardzie?"],
	"nothing": ["Nic nie dowieźli. NIC. Przyjechali, pokręcili się i pojechali.",
			"Mieszkanie dalej puste. Wpuściłem ich chyba tylko na kawę."],
	"unplaced": ["Wszystko rzucone byle gdzie, szafa na środku salonu.",
			"Meble stoją jak po trzęsieniu ziemi, nic na swoim miejscu."],
	"all_placed": ["Każdy mebel na swoim miejscu, jakby od linijki.",
			"Poustawiali wszystko jak w katalogu z Ikei."],
	"late": ["Spóźnieni jak PKP w zimie.", "Umawiałem się na dziś, nie na przyszły tydzień.",
			"Czekałem tyle, że zdążyłem się zestarzeć."],
	"fast": ["Uwinęli się w {min} min, szacun.", "Szybciej niż kurier z pizzą.",
			"Ledwo herbatę zaparzyłem, a tu już po robocie."],
	"peds_hit": ["Przechodniów potrąconych po drodze: {n}. Nie moja sprawa, ale sąsiadka już dzwoni na policję.",
			"Busem wjechali w ludzi jak w kręgle. Strike'ów: {n}.",
			"Widziałem, jak przechodnie fruwali spod tego waszego busa. Liczyłem: {n}."],
	"van_crashes": ["Busem jeździli jak po wódzie. Dzwonów naliczyłem: {n}.",
			"Ten wasz bus ma więcej wgnieceń niż moja stara Corsa."],
	"run_over": ["Jeden drugiego przejechał busem. Własnego kumpla, kurwa.",
			"Widziałem, jak jeden leżał pod busem. Normalna firma."],
	"beer": ["Piwko w trakcie roboty? A mnie nie poczęstowali, chuje.",
			"Widziałem, jak żłopią browara na moim podwórku."],
	"smoke": ["Jarali fajki na mojej klatce, cała klatka śmierdzi.",
			"Co chwilę przerwa na szluga. Rak płuc się sam nie zrobi."],
	"pee": ["Jeden odlał się w moim ogródku. Widziałem, kurwa, wszystko widziałem.",
			"Kto sika na tuje sąsiada? Wasz pracownik, o tak."],
	"fart": ["W nowym mieszkaniu śmierdzi, jakby coś tam zdechło. Dzięki, chłopaki."],
	"nap": ["Jeden uciął sobie drzemkę na środku roboty. Na mój koszt."],
	"knockdowns": ["Co chwilę któryś leżał na glebie. Pijani czy jak?",
			"Wywalali się częściej niż piłkarze w polu karnym."],
	"throw": ["Rzucali moimi rzeczami na {n} metrów. To nie olimpiada, kurwa.",
			"Moje meble latały jak w kreskówce. {n} metrów, mierzyłem."],
	"partner_drops": ["Jeden puścił, drugi nie utrzymał – i mebel na ziemi. Klasyka."],
	"drift": ["Drifty busem pod moim blokiem? Szanuję, ale kurwa."],
	"shoves": ["Popychali ludzi na chodniku jak w tramwaju w godzinach szczytu."],
	"client_knocked": ["Mnie samego przewrócili we własnym domu. MNIE. Klienta.",
			"Jeden wpadł na mnie jak tur, leżałem na podłodze jak dywan."],
	"client_angry": ["Cały czas mnie wkurwiali, ciśnienie mam do dziś.", "Nerwów mi napsuli na rok do przodu.",
			"Stałem i patrzyłem, jak to robią, i aż mi się słabo robiło."],
	"client_happy": ["Fajne chłopaki, dobrze się z nimi gadało.", "Atmosfera jak na grillu u szwagra.",
			"Aż żal było, że już kończą."],
	"client_helped": ["Sam im pomagałem nosić drobiazgi, ale nie narzekam – razem raźniej."],
	"client_oops": ["Raz mi coś wypadło z rąk, ale to ich wina, bo mnie poganiali."],
}

## Kolejność ważności (pierwsze trafiają do opinii na pewno, dalsze - jak starczy miejsca).
const PRIORITY: Array[String] = ["nothing", "theft_caught", "rivals_took", "stolen", "theft_found", "destroyed", "client_knocked",
		"damage_heavy", "police_fines", "peds_hit", "run_over", "client_angry",
		"missing", "late", "pee", "rivals_beaten", "thief_scared", "beer", "van_crashes", "throw", "smoke", "fart", "nap",
		"drift", "knockdowns", "partner_drops", "shoves", "client_oops", "unplaced", "damage_some", "client_happy",
		"fast", "client_helped", "all_placed", "no_damage"]
## Ile zdań o wydarzeniach (najwyżej).
const MAX_EVENTS: int = 3


static func write(ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	var client: Dictionary = ClientPersona.of(job)
	var stars: int = stars_for(ctx)
	var voice: int = clampi(int(client.get("variant", 0)), 0, ClientLines.VOICES - 1)
	var vars: Dictionary = _vars(ctx, client, voice)
	var parts: PackedStringArray = []
	parts.append(_pick(rng, OPEN[voice][stars]))
	var picked: int = 0
	for key in _events(ctx):
		if picked >= MAX_EVENTS:
			break
		var pool: Array = EVENTS[key]
		var own: Array = (VOICE_EVENTS[voice] as Dictionary).get(key, [])
		if not own.is_empty() and rng.randf() < VOICE_CHANCE:
			pool = own
		var sentence: String = _fill(_pick(rng, pool), vars)
		parts.append(ClientLines.feminine(sentence) if ClientLines.is_female(voice) and not is_same(pool, own) else sentence)
		picked += 1
	parts.append(_fill(_pick(rng, CLOSE[voice][stars]), vars))
	return {
		"stars": stars,
		"text": " ".join(parts),
		"name": client.get("name", "Klient"),
		"variant": voice,
		"look": int(client.get("look", 1)),
		"trait": ClientPersona.trait_of(job),
		"day": Company.day,
		"house": JobsApp._house_of(job),
		"district": JobsApp._district_of(job),
		"title": result.get("title", job.get("title", "Przeprowadzka")),
		"pay": int(result.get("total_pay", 0)),
		"t": int(Time.get_unix_time_from_system()),
	}


static func stars_for(ctx: Dictionary) -> int:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	if int(result.get("delivered", 0)) == 0:
		return 1
	var perfect: float = maxf(float(JobCatalog.perfect_pay(job)), 1.0)
	var share: float = float(result.get("total_pay", 0)) / perfect
	var score: float = 1.0 + 4.0 * clampf((share - PAY_SHARE_MIN) / (PAY_SHARE_MAX - PAY_SHARE_MIN), 0.0, 1.0)
	if not (ctx.get("stolen", []) as Array).is_empty() or not (ctx.get("rivals_took", []) as Array).is_empty():
		score -= 1.0
	var theft: Dictionary = ctx.get("theft", {})
	if int(theft.get("caught", 0)) > 0:
		score -= 1.0
	if not (theft.get("found", []) as Array).is_empty():
		score -= 1.0
	if _fast(ctx):
		score += 0.5
	# Klient na miejscu: jak się czuł, to też liczy (JobClient - nastrój 0-100).
	var client: Dictionary = ctx.get("client", {})
	if not client.is_empty():
		var mood: float = float(client.get("mood", 60.0))
		if mood >= 85.0:
			score += 0.75
		elif mood >= 70.0:
			score += 0.25
		elif mood < 15.0:
			score -= 1.5
		elif mood < 30.0:
			score -= 1.0
		elif mood < 45.0:
			score -= 0.5
	return clampi(roundi(score), 1, 5)


static func _fast(ctx: Dictionary) -> bool:
	var result: Dictionary = ctx.get("result", {})
	var limit: float = JobCatalog.time_limit(ctx.get("job", {}))
	return not result.get("late", false) and int(result.get("delivered", 0)) >= int(result.get("total", 1)) \
			and float(ctx.get("time_left", 0.0)) >= limit * FAST_SHARE


## Wydarzenia, które pasują do tego zlecenia (w kolejności ważności).
static func _events(ctx: Dictionary) -> Array[String]:
	var result: Dictionary = ctx.get("result", {})
	var st: Dictionary = ctx.get("stats", {})
	var ev: Dictionary = ctx.get("events", {})
	var cargo: float = maxf(float(JobCatalog.cargo_value(ctx.get("job", {}))), 1.0)
	var damage: float = float(ctx.get("damage", 0))
	var delivered: int = int(result.get("delivered", 0))
	var total: int = int(result.get("total", 0))
	var placed: int = int(result.get("placed", 0))
	var on: Dictionary = {
		"nothing": delivered == 0,
		"stolen": not (ctx.get("stolen", []) as Array).is_empty(),
		"rivals_took": not (ctx.get("rivals_took", []) as Array).is_empty(),
		"rivals_beaten": int(ev.get("rival_beaten", 0)) > 0 and (ctx.get("rivals_took", []) as Array).is_empty(),
		"theft_caught": int((ctx.get("theft", {}) as Dictionary).get("caught", 0)) > 0 \
				or int(ev.get("client_caught_theft", 0)) > 0,
		"theft_found": not ((ctx.get("theft", {}) as Dictionary).get("found", []) as Array).is_empty(),
		"thief_scared": int(ev.get("thief_scared", 0)) > 0,
		"destroyed": not (ctx.get("destroyed", []) as Array).is_empty(),
		"damage_heavy": damage >= cargo * 0.2,
		"damage_some": damage > 0.0 and damage < cargo * 0.2 and String(ctx.get("worst", "")) != "",
		"no_damage": damage <= 0.0 and delivered > 0,
		"missing": delivered > 0 and delivered < total,
		"unplaced": delivered > 0 and placed < delivered * 0.5,
		"all_placed": total > 0 and placed >= total,
		"late": result.get("late", false),
		"fast": _fast(ctx),
		"police_fines": int(ev.get("police_fines", 0)) > 0,
		"peds_hit": int(ev.get("peds_hit", 0)) > 0,
		"van_crashes": float(st.get("van_crashes", 0.0)) >= 3.0,
		"run_over": float(st.get("run_over", 0.0)) >= 1.0,
		"beer": float(st.get("emote_beer", 0.0)) >= 1.0,
		"smoke": float(st.get("emote_smoke", 0.0)) >= 1.0,
		"pee": float(st.get("emote_pee", 0.0)) >= 1.0,
		"fart": float(st.get("emote_fart", 0.0)) >= 2.0,
		"nap": float(st.get("emote_nap", 0.0)) >= 1.0,
		"knockdowns": float(st.get("knockdowns", 0.0)) >= 4.0,
		"throw": float(st.get("throw_dist", 0.0)) >= 8.0,
		"partner_drops": float(st.get("partner_drops", 0.0)) >= 2.0,
		"drift": float(st.get("drift_time", 0.0)) >= 5.0,
		"shoves": float(st.get("shoves", 0.0)) >= 6.0,
		"client_knocked": int(ev.get("client_knocked", 0)) > 0,
		"client_angry": _client_mood(ctx) < 30.0,
		"client_happy": _client_mood(ctx) >= 85.0,
		"client_helped": int((ctx.get("client", {}) as Dictionary).get("tally", {}).get("helped", 0)) >= 2,
		"client_oops": int((ctx.get("client", {}) as Dictionary).get("tally", {}).get("help_oops", 0)) >= 1,
	}
	var out: Array[String] = []
	for key: String in PRIORITY:
		if on.get(key, false):
			out.append(key)
	return out


static func _client_mood(ctx: Dictionary) -> float:
	var client: Dictionary = ctx.get("client", {})
	return float(client.get("mood", 60.0)) if not client.is_empty() else 60.0


static func _vars(ctx: Dictionary, client: Dictionary, voice: int) -> Dictionary:
	var result: Dictionary = ctx.get("result", {})
	var st: Dictionary = ctx.get("stats", {})
	var ev: Dictionary = ctx.get("events", {})
	var stolen: Array = ctx.get("stolen", [])
	var destroyed: Array = ctx.get("destroyed", [])
	var limit: float = JobCatalog.time_limit(ctx.get("job", {}))
	var used_min: int = maxi(1, roundi((limit - float(ctx.get("time_left", 0.0))) / 60.0))
	var n: int = int(result.get("total", 0)) - int(result.get("delivered", 0))
	return {
		"ekipa": ["ziomki", "chłopaki", "chłopcy", "panowie", "tragarze", "chłopaki", "młodzi", "muchachos", "tragarze", "panowie wykonawcy", "pracownicy", "kochani"][clampi(voice, 0, 11)],
		"name": client.get("name", ""),
		"items": _list(stolen if not stolen.is_empty() else destroyed),
		"ritems": _list(ctx.get("rivals_took", [])),
		"firma": String(ctx.get("rival_firm", "")) if String(ctx.get("rival_firm", "")) != "" else "konkurencja",
		"loot": _list((ctx.get("theft", {}) as Dictionary).get("found", [])),
		"worst": String(ctx.get("worst", "")).to_lower(),
		"zl": str(int(ctx.get("damage", 0))),
		"min": str(used_min),
		"n_missing": str(n),
		"n_police": str(int(ev.get("police_fines", 0))),
		"n_peds": str(int(ev.get("peds_hit", 0))),
		"n_crash": str(int(st.get("van_crashes", 0.0))),
		"n_throw": str(roundi(float(st.get("throw_dist", 0.0)))),
	}


## Podstawia {zmienne}. {n} zależy od zdania (braki / przechodnie / dzwony / metry), {Items} / {Worst}
## - z wielkiej litery (na początku zdania).
static func _fill(text: String, vars: Dictionary) -> String:
	var n: String = vars["n_missing"]
	var low: String = text.to_lower()
	if "przechodni" in low or "strike" in low:
		n = vars["n_peds"]
	elif "kontroli" in low:
		n = vars["n_police"]
	elif "dzwon" in low or "stłuczek" in low or "kolizji" in low:
		n = vars["n_crash"]
	elif "metr" in low:
		n = vars["n_throw"]
	var out: String = text.replace("{n}", n)
	for key: String in ["items", "worst", "loot"]:
		var v: String = vars[key]
		out = out.replace("{%s}" % key.capitalize(), v.left(1).to_upper() + v.substr(1))
	for key: String in vars:
		out = out.replace("{%s}" % key, str(vars[key]))
	return out


## "lampka", "lampka i radio", "lampka, radio i laptop" (małymi literami).
static func _list(names: Array) -> String:
	var low: PackedStringArray = []
	for nm in names:
		var s: String = String(nm).to_lower()
		if not s in low:
			low.append(s)
	if low.size() <= 1:
		return low[0] if low.size() == 1 else ""
	return ", ".join(low.slice(0, low.size() - 1)) + " i " + low[-1]


static func _pick(rng: RandomNumberGenerator, options: Array) -> String:
	return options[rng.randi_range(0, options.size() - 1)]
