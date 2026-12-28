class_name CasinoLines
extends RefCounted
## Co mówią ludzie w kasynie. PEOPLE: węzeł -> [ksywka, kolor, własne kwestie na E]; TALKS: krótkie rozmowy dwóch osób;
## reszta to wspólne komentarze do tego, co się dzieje. {kto} = nick gracza, {gra} = nazwa gry, {kwota} = kwota w zł.

const PEOPLE: Dictionary = {
	"Ochroniarz": ["Pan Zbyszek", "4a7fd6", [
		"Regulamin jest krótki: nie płaczemy na dywan.", "Pianina wnosimy bokiem. Wynosimy... rzadko.", "Trzy razy dziś słyszałem „ostatni raz”. Od tej samej osoby.", "Kaski zostają na głowie. Różnie bywa przy zsypie.",
		"Ja nie gram. Ja widziałem, jak grają inni.", "Wchodzicie z kanapą czy po kanapę?", "Dziś spokój. Jeden pan przegrał lodówkę, ale z godnością."]],
	"Kasjerka": ["Pani Grażynka", "c0476b", [
		"Żetony wymieniam, wspomnień nie.", "Meble przyjmujemy, teściowych nie. Pytali.", "Kochany, zwrotów nie ma. Jest za to tabliczka, że nie ma.", "Limit dzienny to nie kara, to troska. Tak mi kazali mówić.",
		"Jak wygracie, to się uśmiechnę. Jak przegracie, to też, bo mam taką twarz.", "Banknoty prosimy podawać bez łez, bo liczarka się zacina.", "Proszę nie opierać szafy o ladę."]],
	"Barman": ["Pan Mietek", "3f9d5a", [
		"Co podać? Mam wodę, wodę z cytryną i współczucie.", "Napiwek może być w żetonach. W szafkach nocnych już nie.", "Ta szklanka jest czysta. Poleruję ją, żeby nie patrzeć na bakarat.", "„The Last Drop”, ostatnia kropla. Zwykle jest to ostatnia kropla cierpliwości.",
		"Słyszałem tu trzysta systemów na ruletkę. Wszystkie opowiadali ludzie, którzy wracali piechotą.", "Pan przy oknie czeka na swoją szansę od wtorku.", "Zenon pije tu herbatę. Mówi, że winda sama się nie zepsuje."]],
	"Pianista": ["Maestro", "8a5fc0", [
		"Znam trzy utwory. Ten jest czwarty.", "Fortepian jest służbowy. Poprzedni ktoś postawił na czerwone.", "Gram smutno, gdy bank wygrywa. Czyli gram smutno.", "Na życzenie zagram marsza. Pogrzebowego, dla kanapy.", "Cii... teraz będzie ładny moment. O, już był."]],
	"Przy barze A": ["Wiesiek", "c79a12", [
		"Ja tu tylko siedzę. Żona myśli, że na rybach.", "Postawiłem dziś na siódemkę. Siódemka postawiła na mnie krzyżyk.", "Hoker niski, stawka wysoka. Tak trzeba żyć.", "Miałem kanapę. Teraz mam historię o kanapie.", "Nie pij tej z zieloną etykietą. To płyn do podłogi, stoi dla koloru."]],
	"Przy barze B": ["Edek Kombinator", "e07a1f", [
		"Mam system. Najpierw przegrywam, potem opowiadam o systemie.", "Bank zawsze wygrywa? To ja postawię na bank. Nie pozwolili.", "Umiesz liczyć karty? Ja umiem. Jest ich pięćdziesiąt dwie.", "Kiedyś tu wygrałem. Mam świadka, ale przegrał telefon."]],
	"Przy stoliku A": ["Kujon Bartek", "4a7fd6", [
		"Policzyłem to. Statystycznie powinienem być teraz w domu.", "Zwrot dziewięćdziesiąt siedem procent brzmi świetnie, póki nie zagrasz trzydzieści razy.", "Pani Krysia ogrywa mnie w wojnę. W wojnę!", "Entropia zawsze rośnie, a moje żetony wręcz przeciwnie."]],
	"Przy stoliku B": ["Pani Krysia", "c0476b", [
		"Ja, dziecko, przyszłam tylko do toalety. W dziewięćdziesiątym ósmym.", "Ten młody blefuje. Uszy mu się ruszają.", "Karty są jak bigos: trzeba umieć odczekać.", "Postawiłam raz wnuka. Oddali. Dopłacili.", "Usiądź, bo się garbisz. I nie dobieraj do siedemnastu."]],
	"Karciarz A": ["Taryfiarz Rysiek", "e07a1f", [
		"Na dole gra się uczciwie. Każdy oszukuje tak samo.", "Taryfa stoi pod drzwiami. Od środy.", "Beczka jest pusta. Sprawdzaliśmy. Dwa razy.", "Kubki? Patrz na ręce, nie na kubki. Albo odwrotnie, ja przegrałem oboma sposobami."]],
	"Karciarz B": ["Seba", "d5382f", [
		"Spoko, my tu tylko w makao.", "Kości pod ścianą to jest sport. Rozgrzewkę robiłem.", "Widziałeś szczura? To Ryszard. Jest starszy stażem niż barman.", "Bijesz się na liczenie? Bo na ręce to za łatwo."]],
	"Sam przy beczce": ["Heniek", "7a6a58", [
		"Kelner! A, prawda. To piwnica.", "Czekam, aż klatka się otworzy. Tam jest mój fotel.", "Moja lodówka świeci tam światełkiem. Wie, że patrzę.", "Lotto z betoniarki to jedyna betoniarka, która coś mi dała. Raz."]],
	"Turysta": ["Turysta Tomek", "2f9aa8", [
		"Przewodnik mówił: muzeum mebli. Trochę się zgadza!", "Zrobiłem kanapie sto zdjęć. Na każdym się obraca!", "Tu w piwnicy jest ulica. Czy ona jest na mapie?", "U nas też jest kasyno, ale tam nikt nie krzyczy na szafę.", "Kupiłem magnes na lodówkę. Potem przegrałem lodówkę."]],
	"Brzuchaty": ["Stefan", "c79a12", [
		"Ta kanapa mnie rozumie.", "Wygląda na miękką. Pytałem, czy można usiąść. Nie można.", "Przyszedłem w butach, wyjdę w kapciach. Jak dobrze pójdzie.", "Gram na czuja. Czuj mówi, żeby iść na kebab."]],
	"Wazniak": ["Prezes Nowak", "8a5fc0", [
		"Nie „przegrałem”. Zainwestowałem w emocje.", "Moja asystentka wie, że jestem na spotkaniu. Z ruletką.", "W biznesie liczy się ryzyko. I faktura. Dostanę fakturę?", "Kupiłbym to kasyno, ale najpierw odbiję się na wyścigu."]],
	"Ziomek": ["Kosa", "d5382f", [
		"Byku, dawaj na lodówkę w gonitwie, ona ma ciąg!", "Widziałem, jak pianino wygrało o klawisz. Płakałem.", "Ten automat jest ciepły. Dosłownie, dotknij, grzeje.", "Dziś mam dzień. Wczoraj też miałem, ale gorszy."]],
	"Boss": ["Don Kanapone", "3a3c44", [
		"Złożyli mi propozycję nie do odrzucenia. Trzy do dwóch na oczko.", "Szanuję ludzi, którzy stawiają meble. To jest honor.", "Nie pytaj, skąd mam drobne.", "Rodzina jest najważniejsza. Zaraz po niej czerwone."]],
	"Tonya": ["Tonya", "c0476b", [
		"Koło fortuny patrzy na mnie krzywo. Ja na nie też.", "Mam szczęśliwe klapki. Przegrywam w nich wygodniej.", "Kto położył kanapę na podeście? Kto to odkurza?!", "Skarbie, nie stój tak, bo mi szczęście zasłaniasz."]],
	"Pechowiec": ["Mirek Pech", "7a6a58", [
		"Postawiłem na czerwone. Wypadło, że mam iść do domu.", "Zsyp dał mi pół stawki. To mój rekord.", "Czarny kot przebiegł mi drogę i sam zawrócił.", "Raz wygrałem. Alarm przeciwpożarowy przerwał rundę.", "Nie stój blisko, to się przenosi."]],
	"Nerd": ["Statystyk Paweł", "4a7fd6", [
		"Kulka nie ma pamięci. Ja niestety mam.", "Oczko ma najlepszy zwrot w lokalu. Zwracam uwagę, że to nadal nie jest sto.", "Zapisuję wyniki. Na razie wychodzi mi rachunek.", "Gdyby grać nieskończenie długo, przegra się nieskończenie dokładnie."]],
	"Influ": ["Dżesika", "ff6aa8", [
		"Hejka, dzisiaj sprawdzamy, czy kanapa przynosi lajki!", "Czekaj, nagraj mnie, jak wygrywam. No to nagraj, jak prawie.", "To światło przy neonach robi mi taką cerę, że mogę przegrywać.", "Kod rabatowy KANAPA daje minus sto procent portfela."]],
	"Janusz": ["Janusz", "e07a1f", [
		"Panie, za komuny to się grało na kapsle i też było co przegrać.", "Kartony? Ja kartony znam. Ja w kartonie trzymam karton.", "Dwadzieścia złotych?! Za tyle to ja mam obiad i jeszcze słoik na jutro.", "Szwagier mówi, że kostka jest krzywa. Szwagier też jest krzywy."]],
	"Babcia": ["Babcia Jadzia", "8a5fc0", [
		"Ulicę mają w piwnicy, a przejścia dla pieszych ani jednego porządnego.", "Synku, zjadłeś coś? Bo na pusty żołądek to się tylko przegrywa.", "Ten z obrazu przeszedł raz. Potem chciał drugi.", "Emerytura jest pierwszego. Do pierwszego jest dużo zabawy."]],
	"Kark": ["Łysy", "d5382f", [
		"Podniosę każdą stawkę. I każdą szafę.", "Pytali, czy umiem blefować. Powiedziałem, że tak. Skłamałem.", "Ta wajcha jest za lekka. Oderwałem dwie.", "Gram ostrożnie. Raz wygrałem automat, bo się urwał."]],
}

## Rozmowy: [kto, kto, [kwestie na zmianę]].
const TALKS: Array = [
	["Przy barze A", "Przy barze B", ["Edek, a ten twój system działa?", "Działa. Tylko pieniędzy w nim nie ma."]], ["Przy barze A", "Przy barze B", ["Pożycz stówę.", "Pożyczyłem ci wczoraj.", "Bo wczoraj było pewne."]],
	["Przy barze B", "Barman", ["Mietek, jeszcze raz to samo.", "To samo, czyli na zeszyt?"]], ["Barman", "Przy barze A", ["Żona dzwoniła.", "Powiedz, że biorą. Na robaka."]],
	["Przy stoliku A", "Przy stoliku B", ["To niemożliwe, znowu dama?", "Możliwe, dziecko. Mam ich pięć."]], ["Przy stoliku B", "Przy stoliku A", ["Co ty tak liczysz?", "Prawdopodobieństwo.", "Licz lepiej na siebie."]],
	["Przy stoliku A", "Przy stoliku B", ["Pani Krysiu, w kartach nie ma jokera kier.", "A w moich jest."]],
	["Karciarz A", "Karciarz B", ["Makao!", "Miałeś powiedzieć przed rzutem.", "To powiem po makale."]], ["Karciarz B", "Karciarz A", ["Rysiek, ile masz na liczniku?", "Trzy tysiące. Stoi i nabija."]], ["Karciarz A", "Karciarz B", ["Słyszałeś, że na górze mają dywan?", "Dywan to się dopiero przegrywa."]],
]

## Gdy sami obstawiają.
const BET: Dictionary = {
	"bandyta": ["No, mała, pokaż trzy kanapy!", "Ostatni raz. Serio. Dziś.", "Ciągnę delikatnie, bo się obraża.", "Kaczuszki, chodźcie do taty!"],
	"kolo": ["Zielone. Zawsze zielone. No, prawie.", "Kręć, kręć, byle nie w lewo!", "Złote. Raz się żyje.", "Różowe, bo pasuje do butów."],
	"ruletka": ["Czerwone!", "Czarne, mam przeczucie.", "Wszyscy na parzyste, ja z nimi.", "Siedemnaście. Tyle mam lat w środku."],
	"gonitwa": ["Fotel, biegnij, ty nierobie!", "Stawiam na szafę. Długi krok.", "Lodówka ma chłodną głowę. Biorę.", "No dalej, kanapa, jeszcze jeden dywan!"],
	"bakarat": ["Bankier. Bankierzy zawsze mają.", "Stawiam na gracza, z solidarności.", "Remis. Jak w małżeństwie."],
	"kosci": ["Tata potrzebuje nowych butów!", "Siódemka, no proszę cię!", "Chuchnij. Nie na mnie, na kości.", "Pod ścianę i z wiarą!"]}
const WIN: Array = ["Jest! Jest! Widzieliście?!", "Wygrałem {kwota} zł! Dzwonię do mamy!", "Mówiłem! Nikt nie słuchał, ale mówiłem!", "Kolacja dzisiaj z dwóch dań!", "To nie szczęście, to talent.", "Plus {kwota} zł. Szybko, zanim się rozmyśli!"]
const WIN_BIG: Array = ["{kwota} zł?! Trzymajcie mnie, bo kupię kanapę!", "O MATKO. O MATKO. O KANAPO!", "Kończę z pracą! No, przynajmniej do poniedziałku!"]
const LOSE: Array = ["No i po ptakach.", "Prawie. Znowu prawie.", "To była rozgrzewka.", "Kto mnie popchnął?", "Dobra, jeszcze jeden i idę. Naprawdę.", "Nie no, to jest ustawione.", "Pieniądze szczęścia nie dają. Ich brak też nie."]
## Gdy gracz obok coś wygra albo przegra.
const CHEER: Array = ["Brawo, {kto}! Stawiasz!", "Ależ im to idzie!", "Patrzcie na {kto}! Dziś ma dzień!", "Ja tu stałem obok, to moja zasługa!", "O rany, {kto}, nauczysz mnie?"]
const PITY: Array = ["Uuu. Zabolało, aż tu poczułem.", "Nie martw się, {kto}, ja przegrałem więcej.", "Klatka w piwnicy ma jeszcze miejsce.", "Szkoda. Ładna była ta kwota.", "{kto}, oddychaj. Nosem."]
const FURNITURE_WON: Array = ["Szafa wraca do domu! Wzruszyłem się!", "Obronili mebel! Szacunek!"]
const FURNITURE_LOST: Array = ["Oho, kolejny grat do klatki.", "Klient się ucieszy. Nie."]
## Kasjerka przy wadze: {mebel}, {kwota}.
const SCALE_PUT: Array = ["{mebel}. {kwota} zł i ani złotówki więcej.", "{mebel}, {kwota} zł. Ładny. Szkoda by było.", "Przyjmuję: {mebel}, {kwota} zł. Kwitka nie ma.", "O, {mebel}. Warte {kwota} zł, wzdychania gratis."]
const SCALE_BACK: Array = ["Zabieracie? Mądrze.", "I cały! Rzadki widok.", "Do widzenia, {mebel}. Było miło."]
const SCALE_LOST: Array = ["{mebel} pojechał do piwnicy.", "Uwaga, zapadnia! No, już po.", "Klientowi powiedzcie, że się zgubił w transporcie."]
## Kasjerka: {kwota}.
const DESK_IN: Array = ["Proszę, żetony za {kwota} zł. Nie jeść.", "{kwota} zł w żetonach. Niech wam służą, chociaż chwilę.", "Reszty nie wydaję, bo i tak wróci."]
const DESK_OUT: Array = ["{kwota} zł na konto firmy. No, no.", "Wypłacam {kwota} zł i udaję, że mi nie żal.", "{kwota} zł. Idźcie, póki dobrze idzie."]
const DESK_BUST: Array = ["Pusto? To ja wołam Zbyszka.", "Bez żetonów to tylko zwiedzanie, a zwiedzanie skończone.", "Zbyszek! Państwo już wychodzą!"]
const DESK_BROKEN: Array = ["Sejf pusty... SZEFIE!", "Rozbili bank! Ja tu tylko sprzątam!"]
const SCALE_DEAR: Array = ["{mebel} za {kwota} zł? Za drogie, bierzemy do {max} zł.", "Ładny grat, ale taki drogi? Do {max} zł, kochany.", "{mebel}? Sejf by tego nie udźwignął. Limit to {max} zł."]
const BOUNCER_OUT: Array = ["Zamknięte to zamknięte. Proszę bardzo, chodnik.", "Hop! I do jutra, {kto}.", "Kanapa śpi, {kto} też idzie spać."]
## Do spłukanych: na początku odliczania i przy wyrzucaniu.
const BOUNCER_BUST: Array = ["Puste kieszenie? Liczę do piętnastu.", "Idę po was. Powoli, ale idę.", "{kto}, drzwi są tam. Piętnaście sekund."]
const BOUNCER_KICK: Array = ["Hop! Chodnik jest za darmo, {kto}.", "Mówiłem: do piętnastu.", "{kto}: kieszenie puste, ale lot ładny."]
const BOUNCER: Array = ["Dalej wchodzą tylko poważne firmy. Wróćcie z rangą.", "Sznur wisi nie bez powodu.", "Widzicie sznur? Sznur widzi was."]
## Ustępuje miejsca przy automacie; ktoś stoi mu na drodze.
const YIELD: Array = ["Siadaj, siadaj, rozgrzałem ci go.", "Twoja kolej, i tak mnie nie lubi.", "Proszę bardzo. Zostawiam z żalem i długiem."]
const EXCUSE: Array = ["Przepraszam, przejście do szczęścia.", "Uwaga, idę z pełną kieszenią marzeń!", "Można? Dziękuję.", "Panie, nie stój pan na środku kasyna."]
## Gdy przystanie, żeby popatrzeć: gra albo rzecz.
const WATCHING: Array = ["Ładnie tu. Cicho tylko w portfelu.", "Popatrzę, patrzenie jest za darmo.", "Raz się rozejrzę i wracam do gry.", "Ktoś coś wygrał? Tak z ciekawości.", "Dzisiaj gra wieczoru to {wieczor}. Pierwsze wygrane płacą więcej!"]


static func who(id: String) -> String:
	return PEOPLE[id][0] if PEOPLE.has(id) else id


static func tint(id: String) -> Color:
	return Color(PEOPLE[id][1]) if PEOPLE.has(id) else Color("7a6a58")
