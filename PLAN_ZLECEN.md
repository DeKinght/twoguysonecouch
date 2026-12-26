# Giełda zleceń: jak to działa

**Co było źle:** trzy losowe oferty, stawki od 200 do 21 790 zł bez związku z trudem (dwór dawał dwie raty naraz, czwarte
piętro bez windy grosze), liczniki leciały, gdy czytało się opis, wszystko wymieniało się po każdym zleceniu, a na ekranie mieściło się
półtorej karty ściany tekstu.

**Zasada: poranek to plan dnia.** Rano host losuje 6 ofert na cały dzień, a zrobić można 3. Czas stoi, kiedy wybieracie.
1. **Skład dnia** (młoda firma ma mniej, patrz [PLAN_PROGRESJI.md](PLAN_PROGRESJI.md)): 2 łatwe, 2 średnie, 1 trudne i 1 VIP. Zawsze jest coś spokojnego i coś, co spłaca ratę. Budynki się nie powtarzają.
   W obiegu jest 18 budynków. Trzy domki testowe z zielonym dachem (`domek`, `domek2`, `dom_pietrowy`) mają odznaczone `in_jobs`.
2. **Trud** (`JobBoard.effort_of`) liczy się z konkretnych rzeczy: ile ich jest, ile ważą, ile kilogramów idzie po schodach, ile są warte
   i jak uciążliwy jest budynek (`mission_pay`, krótki `mission_time`). Z trudu wynika poziom i **stawka**: zwykle łatwe ok. 2 tys.,
   średnie 4 tys., trudne 7 tys., VIP 9 tys. zł.
3. **Konkurencja gra w turach.** Każda oferta mówi, kto na nią czyha i po którym waszym zleceniu ją zabierze. Pierwsza łatwa czeka
   zawsze do wieczora, a ostatniej dostępnej oferty nikt nie zabiera, więc trzy zlecenia da się zrobić zawsze.
4. **Przetarg** (najwyżej jeden dziennie): płaci więcej, ale klient wybiera firmę według oceny. Przegrany przepada.
5. **VIP** wymaga oceny 4,0 i rangi 3. Widać go od pierwszego dnia, żeby było po co dbać o opinie.
6. **Zrobione** oferty zostają na tablicy z zarobioną kwotą, zabrane z nazwą firmy. Nowe są dopiero po spaniu. Tablica jest w zapisie gry.

**Ekran:** po lewej 6 kart z makietą budynku na tle w kolorze dzielnicy, stawką i poziomem, po prawej szczegóły wybranej: skąd i dokąd, klient, zasada
budynku, obrazki wszystkich rzeczy. W trakcie zlecenia ten sam ekran pokazuje postęp, listę rzeczy i czego brakuje, żeby zakończyć.

# Zlecenia i ich budynki

Typ zlecenia decyduje, jaki budynek się pojawi, a budynek narzuca własną mechanikę. Gdzie gotowy budynek tła pasuje
do zlecenia, przerabiamy go na taki, do którego da się wejść (`tools/buildings/walkin.py`), zamiast robić nowy.

Stan: `-` nie zaczęte, `bryła` budynek z wnętrzem bez mebli, `gra` losuje się w zleceniach, `mechanika` działa zasada specjalna.

## Przedmieście
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Rozwód Ekspresowy** | Dom z połową rzeczy "jego" i "jej" | Mediator mówi, czyja jest rzecz w rękach, a eks rzucają nad ganek talerzami. Dwa adresy dostawy (jej i jego, na kompasie osobno). Rzecz zostawiona u niewłaściwego eks to kara 25% jej wartości | gra |
| **Babcia Nie Wyrzuca** | Dom zbieracza zawalony gratami | Najpierw trzeba wykopać przejście, stosy się walą, szafa w korytarzu wysypuje się na głowę. Babcia karmi pierogami na siłę, a za znalezienie siedmiu kotów jest premia | gra |
| **Teściowa Wraca o 18** | Zwykły domek | Krótki czas: zegar w holu pokazuje, ile zostało, o 18 ona staje w progu. Brudne buty zostawiają ślady (wycieraczka, filcowe kapcie, mop), odebrany telefon dodaje 25 s, przegapiony zabiera 15 s | gra |
| **Willa Influencerki** | Nowoczesna willa z basenem | Wszystko białe i kruche, meble wpadają do basenu. Klientką jest zawsze influencerka Klaudia Glow (postać `influ`): nagrywa ekipę i komentuje na transmisji | gra |

## Śródmieście
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Czwarte Bez Windy** | Kamienica | Ciasna klatka, kanapa klinuje się na półpiętrach. Rzeczy do 70 kg zjadą koszem za oknem (cięższe spadną), sąsiedzi za hałas rzucają kapciami, a babcie dają kompot | gra |
| **Winda Jaka Jest, Każdy Widzi** | Blok z wielkiej płyty | Limit wagi, przeciążona staje między piętrami. 80 kg z limitu zajmuje prezes Zenon, który mieszka w windzie, chyba że się go poprosi, żeby wysiadł | gra |
| **Mikroapartament 9 m²** | Klitka dewelopera | Meble z dużego domu trzeba ułożyć jak puzzle | gra |
| **Startup Się Skończył** | Biurowiec | Wynosicie biurka i automat, zanim przyjdzie komornik | gra |
| **Sztuka Nowoczesna** | Galeria | Bardzo drogie, kruche eksponaty. Jeden to zwykły śmietnik, ale który? | gra |
| **Ostatnia Kolejka** | Nocny klub | Ciemno, śliska podłoga, bar i kula dyskotekowa do wyniesienia | gra |

## Przemysł i port
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Nie Pytaj, Co W Środku** | Magazyn w porcie | Skrzynie bez opisu: jedna cieknie, jedna tyka, jedna szczeka. Radiowozy przyglądają się busowi: jazda na widoku nabija podejrzenia, pełny pasek to kontrola i mandat; pomaga skręcić za róg albo stanąć | gra |
| **Sejf Prezesa** | Stara fabryka | Jeden sejf na 3-4 osoby (na kółkach: po równym popchnie go jedna), na schodach nie do zatrzymania. Po rozpaleniu pod maszyną parową zwozi go podnośnik, bez pary puszcza hamulec | gra |
| **Towar Wrażliwy** | Chłodnia | Ślisko, a towar rozmraża się w drodze (mrożonki trzymane razem topnieją wolniej, w komorze marzną z powrotem) | gra |
| **Wszystko Na Złom** | Złomowisko | Szkody się nie liczą, płacą za wrzucanie rzeczy do zgniatarki (jadą taśmą, wypada z nich kostka; miejsce dostawy, nie odbioru). Magnes nosi rzeczy z żółtego koła na taśmę, a szef złomu płaci dobrym humorem za combo | gra |

## Budynki specjalne (rzadkie, dobrze płatne)
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Ostatnia Przeprowadzka** | Dom pogrzebowy | Trumna musi jechać poziomo. Przechylisz (27°) i wieko się otwiera (-10% za każdym razem) | gra |
| **Dieta Cud** | Siłownia | Małe, ale absurdalnie ciężkie hantle, sztangi toczą się po schodach | gra |
| **Zwierzyniec** | Sklep zoologiczny | Akwaria się wylewają, klatki się otwierają, trzeba łapać uciekinierów (słoik smakołyków ich woła), w wannie mieszka krokodyl | gra |
| **Nawiedzona Okazja** | Stary dwór | Drzwi same się zamykają, a duch Hieronim odnosi meble zostawione bez opieki (złapany mebel puszcza). Seansem, muzyką i zabawą da się go obłaskawić, wtedy pomaga nosić | gra |
