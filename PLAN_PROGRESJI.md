# Plan progresji: firma rośnie, gra się otwiera

Stan: **plan, nic z tego jeszcze nie działa w grze.** Trud i stawki budynków oraz skład dnia zmierzyłem na prawdziwym generatorze zleceń
(4000 ofert, po 60 dni na rangę). Tempo awansów i stan konta to symulacja na założonych wynikach ekipy, czyli punkt wyjścia do testów.

## Co jest teraz nie tak
- **Wszystko jest dostępne od pierwszego dnia.** Nowa ekipa może jako pierwsze zlecenie trafić na nawiedzony dwór (91% jego zleceń jest trudnych),
  a 18 budynków, 30 rzeczy ze sklepu, darkweb i sabotaż czekają naraz. Po kilku dniach nie ma już nic nowego.
- **Same pieniądze nie dawkują.** Dobra ekipa ma po pierwszej racie ok. 54 tys. zł, a cała mechanika busa kosztuje 54 300 zł.
- **VIP otwiera się od jednej opinii.** Ocena to średnia, więc 5★ za pierwsze zlecenie od razu daje wymagane 4,0.
- **Po spłacie kredytu nie ma celu.**

## Zasada: ranga otwiera, pieniądze kupują
1. **Ranga firmy (1-10)** rośnie od **renomy**. Renoma nigdy nie spada, więc nie da się utknąć ani cofnąć.
2. Ranga odsłania rzecz, ale jej nie daje: część do busa dalej trzeba kupić. Ocena w gwiazdkach zostaje osobno (VIP, przetargi).
3. **Zamknięte widać.** Kłódka i „od rangi 5” zamiast ukrywania, żeby było na co czekać.
4. **Każda ranga ma nowy budynek**, a do 5. dochodzi z nią też nowa zasada gry. Kartka awansu pokazuje najwyżej cztery nowości, resztę znajduje się samemu.
5. **Stroje, emotki, kolory lakieru i tapety są otwarte od razu.** Kumpel, który wpada na wieczór, ma mieć pełną zabawę.
6. Ranga należy do firmy (zapis hosta), więc cała ekipa ma to samo.

Przy zakładaniu firmy wybiera się tryb: **Kariera** (domyślny, ten plan) albo **Wszystko otwarte** (gra jak dziś).

## Skąd się bierze renoma
| Za co | Ile |
|---|---|
| Zlecenie łatwe / średnie / trudne / VIP | 10 / 14 / 18 / 24, razy część dowiezionych rzeczy |
| Opinia 5★ / 4★ / 3★ | +5 / +3 / +1 |
| Zakłady szefa | +1 za każdy, +2 za komplet |
| Pierwsze zlecenie w danym budynku | +5 |

Nocne roboty nie dają renomy: mają własną drabinkę (zaufanie w półświatku) i ona zostaje bez zmian.

**Tempo** (po którym zleceniu wpada ranga, mediana z 400 symulacji; do spłaty kredytu jest 45 zleceń w 15 dni):

| Ranga | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|
| Próg renomy | 35 | 100 | 170 | 250 | 335 | 425 | 520 | 620 | 730 |
| Słaba ekipa | 3 | 8 | 13 | 19 | 26 | 33 | 42 | 50 | 59 |
| Typowa | 2 | 6 | 9 | 13 | 18 | 22 | 27 | 33 | 39 |
| Dobra | 2 | 5 | 8 | 11 | 14 | 17 | 20 | 24 | 28 |

Typowa ekipa ma wszystko ok. 13. dnia, czyli przed ostatnią ratą. Pierwszy awans jest już pierwszego dnia.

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

**Skład dnia:** ranga 1 to dwie łatwe i średnia, bez konkurencji. Ranga 2 dokłada drugą średnią. Od rangi 3 dzień wygląda jak dziś (6 ofert).
VIP wisi na tablicy od pierwszego dnia, ale wziąć go można od rangi 3 **i** oceny 4,0.

## Wyczyny: okleiny za głupoty
Okleiny są dziś tylko za pieniądze, a ich żarty proszą się o historię. Z 34 zostaje w sprzedaży od początku 10
(osiem subtelnych, Free Candy, It Came Like That), 12 wchodzi do sprzedaży z rangami, a 12 dostaje się **za darmo za wyczyn**:

| Okleina | Wyczyn |
|---|---|
| Low Expectations | Pierwsza opinia 1★ |
| Rust & Regret | 3 zlecenia na złom |
| Grandma Drift Club | Razem 60 s driftu z ładunkiem |
| Ambulance-ish | 10 zleceń z rzędu bez spóźnienia |
| Dead Last Racing | 3 razy zakład „Skończ w połowie czasu” |
| Shark Attack | 3 razy pogoniona ekipa konkurencji |
| Not Police | Zlecenie z portu bez ani jednego mandatu |
| Lone Hamster | 5★ w sklepie zoologicznym |
| Grand Theft Couch | Pierwsza udana nocna robota |
| Dirty Money | 10 000 zł brudnej gotówki naraz |
| Laundered Money | 10 000 zł wyprane w pralni |
| Sticker Bomb | Zlecenie w każdym z 18 budynków |

Z rangami: 2 Taxi, Regret Cola; 3 Probably Lamb, M.I.L.F.; 4 Mamma Mafia Pizza, Classified Couch; 5 Hot Rod; 6 Couch City; 7 Leopard;
8 Lost in Space; 9 The Great Wave; 10 'Merica.

## Półka pamiątek w Siedzibie
Pierwsze 5★ w budynku stawia na półce figurkę, którą widzi cała ekipa. Wszystkie modele już są, wystarczy je zmniejszyć:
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
1. **Podsumowanie zlecenia**: wiersz „Renoma +23” z rozpisaniem i pasek do następnej rangi.
2. **Awans**: po „DALEJ” kartka od szefa (`BossNote`) z nazwą rangi, premią i najwyżej czterema obrazkami tego, co doszło.
3. **Ekran nocy**: „Od dziś na giełdzie: Teściowa Wraca o 18”. Rano ta oferta ma naklejkę „NOWOŚĆ”.
4. **Komputer**: ranga i pasek w nagłówku zleceń, darkweb do rangi 4 jako ikona z kłódką.
5. **Warsztat i sklep**: część z kłódką i „od rangi 5”; w sklepie stoi zaklejony karton „Wkrótce” z obrazkiem następnej rzeczy.
6. **Karta zapisu w menu**: nazwa rangi obok dnia i konta.

## Pieniądze: czy raty dalej da się spłacić
Mediany stanu konta z 500 symulacji, bez wydatków na części i sprzęt. Założenia: słaba ekipa wyciąga ok. 60% stawki, typowa 90%, dobra 110%.

| Ekipa | Dziś: po 1. racie / po ostatniej | Kariera bez premii | Kariera z premią za awans |
|---|---|---|---|
| Typowa | 23 400 / 58 600 zł | 15 600 / 49 200 zł | 17 400 / 60 000 zł |
| Dobra | 54 500 / 212 900 zł | 32 800 / 191 100 zł | 34 600 / 201 900 zł |
| Słaba | pada przy 4. lub 5. racie | pada przy 4. lub 5. racie | pada zwykle dopiero przy 5. racie |

Łatwiejszy początek płaci gorzej, dlatego jest premia: typowa ekipa kończy z tym samym co dziś, a słaba ma trochę lżej. Rat nie trzeba ruszać.

## Jak to zrobić w kodzie
Jedna tabela, reszta tylko o nią pyta. Prawie wszystkie blokady już są w jednym miejscu (`Company.*_blocker`) i sprawdza je host.

| Plik | Zmiana |
|---|---|
| `scripts/core/progress_catalog.gd` (nowy) | `RANKS`: nazwa, próg, lista kluczy (`house:klub`, `gear:hak`, `part:nitro:2`, `app:darkweb`, `rule:tender`). `rank_of(renoma)`, `rank_for(klucz)` |
| `scripts/core/company.gd` | `renoma`, `career`, `chronicle` (budynki, wyczyny) w zapisie i w `_state()`; `rank()`, `is_open(klucz)`, sygnał `rank_up`; warunek w `buy_blocker`, `gear_blocker`, `service_blocker`, `sabotage_blocker`, `server_rival_crew` |
| `scripts/jobs/job_board.gd` | `generate(ziarno, ranga)`, skład dnia z rangi, `_pick_house` tylko z otwartych, wymuszony nowy budynek |
| `scripts/interact/job_computer.gd` | ranga zamrożona rano razem z tablicą, VIP pyta też o rangę |
| `scripts/gear/gear_catalog.gd` | `roll_stock` losuje tylko z otwartych |
| `scripts/jobs/job_calls.gd`, `ui/computer_screen.gd`, `ui/mod_shop_menu.gd`, `scripts/gear/gear_rack.gd` | kłódki i start telefonu od 2. zlecenia |
| `ui/summary_screen.gd`, `ui/loan_screen.gd`, `ui/save_card.gd` | renoma, awans, nowość na jutro, ranga na karcie |

**Pułapki, na które trzeba uważać:**
1. **Tablicę liczy każdy gracz sam z ziarna.** Ranga musi więc iść w id oferty (`b<ziarno>_<nr>_<ranga>`) i nie może się zmienić w ciągu dnia,
   inaczej host i gość zobaczą inne zlecenia. Id bez rangi = wszystkie budynki, więc stare zapisy i testy wołające `generate(ziarno)` działają bez zmian.
2. **Gwiazdki są znane dopiero po zebraniu statystyk ekipy.** Renomę dolicza `server_add_review`, a `server_restock` jest dziś wołane wcześniej
   (`_server_finish`). Trzeba je przenieść za renomę, bo nowy sprzęt przyjechałby zlecenie później.
3. **`roll_stock` bierze zawsze 8 jednorazowych**, a w randze 1 jest ich 7. Bez `mini(...)` losowanie z pustej puli kończy się błędem.
4. **Nowy budynek sam się nie pokaże**: od rangi 6 trafia na tablicę tylko w 15-36% dni. Pierwszego ranka po awansie trzeba go wymusić.
5. **Domy docelowe też tylko z otwartych**, żeby nie zdradzać dworu. Sprawdzone: już przy 5 budynkach żadnego dnia nie zabrakło ofert ani nie powtórzył się budynek.
6. **Łóżko podpowiada darkweb** przy braku na ratę (`Bed.warning`): przy zamkniętym nie może.
7. **Stare zapisy**: renoma = `jobs_done` x 19, a wszystko kupione zostaje i dalej da się montować.

## Kolejność prac
Po każdym etapie gra działa i da się ją przetestować.
1. **Rdzeń**: tabela rang, renoma w zapisie i w sieci, budynki, skład dnia, sklep, warsztat. Zwykły komunikat przy awansie. W F4 przycisk „+1 ranga” do testów.
2. **Pokazywanie**: kartka awansu, pasek renomy, kłódki, „NOWOŚĆ”, ranga na karcie zapisu, wybór trybu przy nowej firmie.
3. **Zasady po kolei**: telefon i zakłady od 2. zlecenia, konkurencja, przetargi, bank, darkweb, sabotaż.
4. **Wyczyny i półka pamiątek.**
5. **Po spłacie**: złote pieczątki, Legenda, stare znajomości.

Test nowy: `tools/preview/progress_check.tscn` (progi, każda ranga układa 60 dni, blokady u hosta, stary zapis, ta sama tablica u hosta i gościa).
Do uruchomienia po etapie 1: `board_check`, `gear_shop_check`, `loan_check`, `rival_check`, `net_check`.
