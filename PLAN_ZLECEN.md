# Zlecenia i ich budynki

Typ zlecenia decyduje, jaki budynek się pojawi, a budynek narzuca własną mechanikę. Gdzie gotowy budynek tła pasuje
do zlecenia, przerabiamy go na taki, do którego da się wejść (`tools/buildings/walkin.py`), zamiast robić nowy.

Stan: `-` nie zaczęte, `bryła` budynek z wnętrzem bez mebli, `gra` losuje się w zleceniach, `mechanika` działa zasada specjalna.

## Przedmieście
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Rozwód Ekspresowy** | Dom z połową rzeczy "jego" i "jej" | Dwa adresy dostawy (jej i jego, na kompasie osobno). Rzecz zostawiona u niewłaściwego eks to kara 25% jej wartości | gra |
| **Babcia Nie Wyrzuca** | Dom zbieracza zawalony gratami | Najpierw trzeba wykopać przejście, stosy się walą | gra |
| **Teściowa Wraca o 18** | Zwykły domek | Krótki czas, nic nie może zostać na podłodze | gra |
| **Willa Influencerki** | Nowoczesna willa z basenem | Wszystko białe i kruche, meble wpadają do basenu | gra |

## Śródmieście
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Czwarte Bez Windy** | Kamienica | Ciasna klatka, kanapa klinuje się na półpiętrach | gra |
| **Winda Jaka Jest, Każdy Widzi** | Blok z wielkiej płyty | Limit wagi, przeciążona staje między piętrami | gra |
| **Mikroapartament 9 m²** | Klitka dewelopera | Meble z dużego domu trzeba ułożyć jak puzzle | gra |
| **Startup Się Skończył** | Biurowiec | Wynosicie biurka i automat, zanim przyjdzie komornik | gra |
| **Sztuka Nowoczesna** | Galeria | Bardzo drogie, kruche eksponaty. Jeden to zwykły śmietnik, ale który? | gra |
| **Ostatnia Kolejka** | Nocny klub | Ciemno, śliska podłoga, bar i kula dyskotekowa do wyniesienia | gra |

## Przemysł i port
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Nie Pytaj, Co W Środku** | Magazyn w porcie | Skrzynie bez opisu: jedna cieknie, jedna tyka, jedna szczeka. Radiowozy przyglądają się busowi: jazda na widoku nabija podejrzenia, pełny pasek to kontrola i mandat; pomaga skręcić za róg albo stanąć | gra |
| **Sejf Prezesa** | Stara fabryka | Jeden sejf na 3-4 osoby (na kółkach: po równym popchnie go jedna), na schodach nie do zatrzymania | gra |
| **Towar Wrażliwy** | Chłodnia | Ślisko, a towar rozmraża się w drodze (mrożonki trzymane razem topnieją wolniej, w komorze marzną z powrotem) | gra |
| **Wszystko Na Złom** | Złomowisko | Szkody się nie liczą, płacą za wrzucanie rzeczy do zgniatarki (jadą taśmą, wypada z nich kostka; miejsce dostawy, nie odbioru) | gra |

## Budynki specjalne (rzadkie, dobrze płatne)
| Zlecenie | Budynek | Co je wyróżnia | Stan |
|---|---|---|---|
| **Ostatnia Przeprowadzka** | Dom pogrzebowy | Trumna musi jechać poziomo. Przechylisz (27°) i wieko się otwiera (-10% za każdym razem) | gra |
| **Dieta Cud** | Siłownia | Małe, ale absurdalnie ciężkie hantle, sztangi toczą się po schodach | gra |
| **Zwierzyniec** | Sklep zoologiczny | Akwaria się wylewają, klatki się otwierają, trzeba łapać uciekinierów | gra |
| **Nawiedzona Okazja** | Stary dwór | Drzwi same się zamykają, a duch Hieronim odnosi meble zostawione bez opieki (złapany mebel puszcza) | gra |
