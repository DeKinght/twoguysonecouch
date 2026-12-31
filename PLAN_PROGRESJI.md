# Plan progresji: firma rośnie, gra się otwiera

Stan: **działa w grze.** Trud i stawki budynków zmierzyłem na prawdziwym generatorze zleceń (4000 ofert), a skład dnia każdej rangi pilnuje test.
Tempo awansów i stan konta to symulacja na założonych wynikach ekipy: punkt wyjścia do sprawdzenia w grze. Wszystkie liczby są w
`scripts/core/progress_catalog.gd`.

## Po co to jest
- **Wszystko było dostępne od pierwszego dnia.** Nowa ekipa mogła jako pierwsze zlecenie trafić na nawiedzony dwór (91% jego zleceń jest trudnych),
  a 18 budynków, 30 rzeczy ze sklepu, darkweb i sabotaż czekały naraz. Po kilku dniach nie było już nic nowego.
- **Same pieniądze nie dawkowały.** Dobra ekipa miała po pierwszej racie ok. 54 tys. zł, a cała mechanika busa kosztuje 54 300 zł.
- **VIP otwierał się od jednej opinii.** Ocena to średnia, więc 5★ za pierwsze zlecenie od razu dawało wymagane 4,0.
- **Po spłacie kredytu nie było celu.**

## Zasada: ranga otwiera, pieniądze kupują
1. **Ranga firmy (1-10)** rośnie od **renomy**. Renoma nigdy nie spada, więc nie da się utknąć ani cofnąć.
2. Ranga odsłania rzecz, ale jej nie daje: część do busa dalej trzeba kupić. Ocena w gwiazdkach zostaje osobno (VIP, przetargi).
3. **Zamknięte widać.** Kłódka i „od rangi 5” zamiast ukrywania, żeby było na co czekać.
4. **Każda ranga ma nowy budynek**, a do 5. dochodzi z nią też nowa zasada gry. Kartka awansu pokazuje najwyżej cztery nowości, resztę znajduje się samemu.
5. **Stroje, emotki, kolory lakieru i tapety są otwarte od razu.** Kumpel, który wpada na wieczór, ma mieć pełną zabawę.
6. Ranga należy do firmy (zapis hosta), więc cała ekipa ma to samo.

Przy zakładaniu firmy wybiera się tryb: **Kariera** (domyślny) albo **Wszystko otwarte** (bez rang, wszystko od początku).

## Skąd się bierze renoma
| Za co | Ile |
|---|---|
| Zlecenie łatwe / średnie / trudne / VIP | 10 / 14 / 18 / 24, razy część dowiezionych rzeczy |
| Opinia 5★ / 4★ / 3★ | +5 / +3 / +1 |
| Zakłady szefa | +1 za każdy, +2 za komplet |
| Pierwsze zlecenie w danym budynku | +5 |
| Złota pieczątka (od rangi 10) | +5 |

Nocne roboty nie dają renomy: mają własną drabinkę (zaufanie w półświatku) i ona zostaje bez zmian.

**Tempo** (po którym zleceniu wpada ranga, mediana z 400 symulacji; do spłaty kredytu jest 45 zleceń w 15 dni):

| Ranga | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|
| Próg renomy | 6 | 100 | 170 | 250 | 335 | 425 | 520 | 620 | 730 |
| Słaba ekipa | 1 | 8 | 13 | 19 | 26 | 33 | 42 | 50 | 59 |
| Typowa | 1 | 6 | 9 | 13 | 18 | 22 | 27 | 33 | 39 |
| Dobra | 1 | 5 | 8 | 11 | 14 | 17 | 20 | 24 | 28 |

Typowa ekipa ma wszystko ok. 13. dnia, czyli przed ostatnią ratą. Pierwszy awans jest zawsze po pierwszym zrobionym zleceniu: 6 renomy to najmniej, ile może ono dać.

## Co się kiedy otwiera
Budynki ułożone od najłatwiejszych (zmierzony trud w nawiasie; od 12 średnie, od 17,5 trudne). Wchodzą na tablicę **następnego ranka**, reszta od razu.

| Ranga | Budynki | Sklep | Bus | Nowe w grze |
|---|---|---|---|---|
| **1. Dwóch gości i kanapa** | Mikroapartament (11,7), Willa (12,6), Babcia (13,3), Złomowisko (13,3), Klub (14,2) | folia, taśma, napój, pączki, kaczka, poduszka, petarda, klej, aparat, rękawice, deska, pistolet, wytrych | lakiery, felgi, tablice, ozdoby, grille, progi, maty na pakę, siłowniki klapy, wzmocnione hamulce | zlecenia, bank, opinie, warsztat; od 2. zlecenia telefon i zakłady szefa |
| **2. Firma z pieczątką** | Galeria (13,1), Startup (13,4) | smar, megafon, wózek, kask z kamerką | silnik po tuningu, miękkie zawieszenie, klaksony | konkurencja zabiera oferty, polisa w banku |
| **3. Znani na klatce** | Teściowa (18,5), Winda (20,1) | materac, pasy, magnetofon | opony, reflektory, owiewka | zlecenia trudne i VIP, przetargi, lokata |
| **4. Firma od wszystkiego** | Port (17,8), Rozwód (19,2) | banknoty, rampa, minigolf | szpera, sportowe hamulce, wysokość, orurowanie | **darkweb**: paser, pralnia, nocne roboty; ekipa konkurencji podjeżdża busem |
| **5. Postrach schodów** | Chłodnia (18,5), Fabryka (20,3) | suchy lód, dmuchawa, trampolina | nitro 1, pasy i koce, hydrauliczna klapa | sabotaż, rozejmy i wojna firm |
| **6. Poważna firma (podobno)** | Dom pogrzebowy (15,6) | rakieta | turbo, wydechy, spojlery | półka pamiątek w Siedzibie |
| **7. Ulubieńcy dzielnicy** | Zoologiczny (21,0) | hak z liną | 4x4, neony, kanapa i kaczka na dach | |
| **8. Eksperci od pianin** | Czwarte bez windy (23,8) | winda okienna | nitro 2, pneumatyka, taran | |
| **9. Kręgosłupy ze stali** | Siłownia (25,3) | przebranie kanapy | perła, chrom | |
| **10. Legenda miasta** | Nawiedzony dwór (25,2) | | nitro 3, dysze odrzutowe | złote pieczątki |

- Czego nie ma w tabeli, jest otwarte od początku. Nowy budynek albo sprzęt bez wpisu zadziała od razu.
- Dom pogrzebowy jest łatwiejszy od sąsiadów, ale ma trudną zasadę (trumna w poziomie), a po rangach 4 i 5 daje oddech.
- **Darkweb otwiera się wcześniej, jeśli ekipa coś ukradnie**: pierwszy fant w kryjówce = anonimowy telefon od pasera.
  Inaczej słaba ekipa nie miałaby jak ratować raty fantami.
- **Premia za awans**: 200 zł razy numer rangi (razem 10 800 zł). Powód niżej, w „Pieniądze”.

**Skład dnia:** ranga 1 to dwie łatwe i średnia, bez konkurencji. Ranga 2 dokłada drugą średnią. Od rangi 3 jest pełne 6 ofert.
VIP wisi na tablicy od pierwszego dnia, ale wziąć go można od rangi 3 **i** oceny 4,0. Nowy budynek jest na tablicy na pewno pierwszego ranka po
awansie, czeka do wieczora i nie wpada do przetargu.

## Wyczyny: okleiny za głupoty
Żarty na okleinach proszą się o historię. Z 35 w sprzedaży od początku jest 10
(osiem subtelnych, Free Candy, It Came Like That), 12 wchodzi do sprzedaży z rangami, a 13 dostaje się **za darmo za wyczyn**:

| Okleina | Wyczyn |
|---|---|
| Low Expectations | Pierwsza opinia 1★ |
| Rust & Regret | 3 zlecenia na złom |
| Grandma Drift Club | Razem 60 s driftu na zleceniach |
| Ambulance-ish | 10 zleceń z rzędu bez spóźnienia |
| Dead Last Racing | 3 razy zakład „Skończ w połowie czasu” |
| Shark Attack | 3 razy pogoniona ekipa konkurencji |
| Not Police | Zlecenie z portu bez ani jednego mandatu |
| Lone Hamster | 5★ w sklepie zoologicznym |
| Grand Theft Couch | Pierwsza udana nocna robota |
| Dirty Money | 10 000 zł brudnej gotówki naraz |
| Laundered Money | 10 000 zł wyprane w pralni |
| High Roller | Rozbity bank w kasynie |
| Sticker Bomb | Zlecenie w każdym z 18 budynków |

Z rangami: 2 Taxi, Regret Cola; 3 Probably Lamb, M.I.L.F.; 4 Mamma Mafia Pizza, Classified Couch; 5 Hot Rod; 6 Couch City; 7 Leopard;
8 Lost in Space; 9 The Great Wave; 10 'Merica.

## Półka pamiątek w Siedzibie
Pierwsze 5★ w budynku stawia figurkę na długiej półce nad oknami w biurze. Podpis widać po spojrzeniu na nią:
rudy kot (Babcia), walizka (Mikro), flaming (Willa), kula dyskotekowa (Klub), magnes (Złomowisko), banan na taśmie (Galeria), jednorożec (Startup),
krasnal (Teściowa), akordeon (Winda), tykająca skrzynia (Port), puchar (Rozwód), pingwin Roman (Chłodnia), złoty trybik (Fabryka), urna (Pogrzebowy),
klatka z chomikiem (Zoologiczny), globus (Czwarte), kettlebell (Siłownia), mimik (Dwór). Półka liczy też 5★ sprzed rangi 6.

## Po spłacie i po bankructwie
- **Złote pieczątki** (od rangi 10): każdy budynek ma trzy: 5★, komplet zakładów, szkody do 5%. Razem 54, licznik na karcie zapisu.
  Na złomowisku szkody się nie liczą, więc trzecia jest za wrzucenie wszystkiego w czasie.
- **Legenda II, III...**: każde kolejne 150 renomy to 2000 zł i numer przy nazwie rangi.
- **Bankructwo dalej kasuje firmę**, ale nowa ma „stare znajomości”: renoma razy 1,5, aż dojdzie do najwyższej rangi, jaką host kiedyś miał.
  Druga próba nie każe przechodzić początku w tym samym tempie.

## Jak gracz to widzi
1. **Podsumowanie zlecenia**: „Renoma +23” z rozpisaniem i kanapa na miarce, która jedzie do następnej rangi.
2. **Awans**: po „DALEJ” kartka od szefa z nazwą rangi, premią i czterema obrazkami tego, co doszło. Wyczyn dostaje osobną kartkę.
3. **Ekran nocy**: „Od dziś na giełdzie: Teściowa Wraca o 18”. Rano ta oferta ma naklejkę „Nowość”.
4. **Komputer**: pasek rangi w nagłówku zleceń, darkweb z kłódką i **Kronika**: drabinka rang, wszystkie adresy z gwiazdkami i pieczątkami, wyczyny.
5. **Warsztat i sklep**: część z kłódką i „Od rangi 5” albo „Za wyczyn”; na regale karton „Wkrótce” z obrazkami następnych rzeczy.
6. **Karta zapisu w menu**: ranga obok dnia, od rangi 10 także liczba pieczątek.

## Pieniądze: czy raty dalej da się spłacić
Mediany stanu konta z 500 symulacji, bez wydatków na części i sprzęt. Założenia: słaba ekipa wyciąga ok. 60% stawki, typowa 90%, dobra 110%.

| Ekipa | Bez rang: po 1. racie / po ostatniej | Kariera bez premii | Kariera z premią za awans |
|---|---|---|---|
| Typowa | 23 400 / 58 600 zł | 15 600 / 49 200 zł | 17 400 / 60 000 zł |
| Dobra | 54 500 / 212 900 zł | 32 800 / 191 100 zł | 34 600 / 201 900 zł |
| Słaba | pada przy 4. lub 5. racie | pada przy 4. lub 5. racie | pada zwykle dopiero przy 5. racie |

Łatwiejszy początek płaci gorzej, dlatego jest premia: typowa ekipa kończy z tym samym co bez rang, a słaba ma trochę lżej. Raty zostały bez zmian.

**Stawki rosną z rangą:** łatwe i średnie zlecenia płacą +4% za każdą rangę powyżej pierwszej (`ProgressCatalog.PAY_STEP`), czyli do +36% na randze 10. Trudne i VIP bez zmian,
bo płacą dużo od początku, a brałyby je głównie ekipy, które i tak mają nadmiar. W trybie „Wszystko otwarte” dodatku nie ma. Powód: po drugiej racie zarobki stały w miejscu, a raty rosły.

**Ile zostaje na zakupy** (`tools/balans/ekonomia.py` na prawdziwych ofertach, dane z `economy_dump`; nowszy model niż tabela wyżej: trudne zlecenia wychodzą gorzej, jest jedno odroczenie raty):

| Ekipa (część pełnej stawki) | Spłaca kredyt, gdy oszczędza (bez dodatku) | Na zakupy do końca kredytu (bez dodatku) |
|---|---|---|
| Słaba (60%) | 92% (66%) | ok. 8 700 zł (4 400) |
| Przeciętna (75%) | zawsze | ok. 42 000 zł (29 000) |
| Dobra (90%) | zawsze | ok. 106 000 zł (93 000) |

Dla porównania: części ze stopniami kosztują razem 40 900 zł, sprzęt na stałe 11 930 zł, wygląd busa i reszta 106 550 zł.

## Gdzie co jest w kodzie
| Plik | Co robi |
|---|---|
| `scripts/core/progress_catalog.gd` | **Jedna tabela**: `RANKS` (nazwa, próg, co otwiera), za co jest renoma, teksty zasad. Nowy budynek, sprzęt albo część bez wpisu działa od razu; żeby dać mu rangę, dopisz klucz (`house:`, `gear:`, `part:`, `bank:`, `app:`, `rule:`) |
| `scripts/core/deed_catalog.gd` | Wyczyny i ich okleiny; liczenie w `Company._server_job_deeds` |
| `scripts/core/company.gd` | `renoma`, `career`, `chronicle`, `board_rank` w zapisie i w sieci; `rank()`, `is_open(klucz)`, blokady `*_blocker`, awans `_server_raise`, pieczątki `_new_stamps` |
| `scripts/jobs/job_board.gd` | `generate(ziarno, ranga, poprzednia ranga)`: skład dnia, otwarte budynki, nowości |
| `scripts/levels/trophy_shelf.gd` | Półka pamiątek w biurze: który budynek, jaka figurka |
| `ui/rank_screen.gd`, `ui/rank_bar.gd`, `ui/computer/chronicle_app.gd` | Kartka awansu i wyczynu, pasek rangi, Kronika |

**O czym pamiętać:**
1. **Tablicę liczy każdy gracz sam z ziarna.** Ranga siedzi w id oferty (`b<ziarno>_<nr>_<ranga>_<poprzednia>`), więc awans w ciągu dnia nic nie podmienia.
   Id bez rang = wszystkie budynki: tak działają stare zapisy i testy wołające `generate(ziarno)`.
2. **Renoma liczy się razem z opinią** (`server_add_review`), a dostawa do sklepu dopiero po niej, więc nowy sprzęt przyjeżdża od razu po awansie.
3. **Stare zapisy**: renoma = `jobs_done` x 19, a wszystko kupione zostaje i dalej da się montować.
4. **Najwyższa ranga gracza** (stare znajomości) jest w ustawieniach (`Settings.best_rank`), bo ma przeżyć skasowanie firmy.

## Testy
- `progress_check.tscn` (`-- firma`, `-- dni <od> <do>`): tabela, skład dnia każdej rangi, blokady, awans, wyczyny, pieczątki, stare zapisy.
- `progress_net_check.tscn -- host|join <port>` (dwa procesy): to samo u hosta i gościa, na końcu prawdziwe zlecenie.
- `progress_view.tscn -- <katalog> [awans|wyczyny|podsumowanie|gielda|kronika|karty|noc|sklep|warsztat|biuro]`: zdjęcia ekranów.
- **F4, przycisk „+1 ranga”** (host): sprawdzanie dalszych rang bez grania 40 zleceń. Nowe budynki przychodzą rano.
- Testy Siedziby grają na osobnym zapisie (`TestCompany.open()`), z wszystkim otwartym.
