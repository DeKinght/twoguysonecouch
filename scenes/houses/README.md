# Domy do zleceń

Każdy plik `.tscn` w tym folderze (oprócz tych, których nazwa zaczyna się od `_`) to dom,
który może wylosować się w zleceniu - jako dom klienta (z meblami) albo jako pusty dom
docelowy (z konturami, gdzie co postawić). Nic więcej nie trzeba nigdzie dopisywać:
nowa scena = nowy dom w grze.

Przykłady: `domek.tscn` (parterowy, 2 układy), `kamienica.tscn` (3 kondygnacje,
klatka schodowa, 3 układy - po jednym mieszkaniu na każdym piętrze), `dom_pietrowy.tscn`
(Kenney `building-type-d` przez ModelShell: parter + piętro, schody przy lewej ścianie,
otwór w stropie z balustradą; podłoga parteru y = 0,03, piętra y = 3,58).

## Nowy dom - krok po kroku

1. W panelu FileSystem kliknij `_szablon.tscn` → **Duplicate...** i nazwij np. `blok.tscn`
   (bez `_` na początku). Otwórz go.
2. Zaznacz korzeń (skrypt **JobHouse**) i ustaw w Inspectorze:
   - `display_name` - jak dom nazywa się na karcie zlecenia ("blok", "dom z ogrodem"...),
   - `weight` - jak często się trafia (1 = normalnie, 3 = trzy razy częściej - wygodne przy testach),
   - `can_be_pickup` / `can_be_destination` - czy może być domem klienta / domem docelowym,
   - `roof_height` - wysokość dachu w metrach (np. tabliczka nad domem na mapie testowej).
   Nowy budynek jest od razu dostępny dla każdej firmy. Żeby otwierał się z rangą, dopisz `"house:<nazwa pliku>"` do `RANKS` i tytuł zlecenia do `HOUSES`
   w `scripts/core/progress_catalog.gd`, a figurkę na półkę do `TROPHIES` w `scripts/levels/trophy_shelf.gd` (pilnuje tego `progress_check`).
3. **Działka**: żółty prostokąt 18 × 9 m widoczny w edytorze. Strzałka "ULICA" pokazuje
   front - drzwi wejściowe mają być od strony **-Z** (do strzałki). Środek sceny = środek działki.
   Podłoga parteru na wysokości ok. 0,05 m (chodnik jest na 0).
4. **Shell** - bryła, ta sama w każdym układzie:
   - ściany: `CSGCombiner3D` z włączonym **Use Collision**, w nim `CSGBox3D` (rozciągasz
	 uchwytami). Otwór na drzwi/okno = `CSGBox3D` z **Operation: Subtraction** (na końcu listy),
   - podłogi i sufity: `MeshInstance3D` z `BoxMesh` albo też `CSGBox3D`,
   - materiały gotowe do przeciągnięcia: `scenes/houses/materials/*.tres`,
   - drzwi: węzeł **Door** w zawiasie (ustaw `panel_size`, `panel_offset`, `panel_model`
	 - najprościej skopiuj drzwi z szablonu i przesuń),
   - schody: węzeł **StairsFlight** (stoi na dole biegu, idzie w +Z; `rise` = wysokość piętra,
	 `run` ≥ 1,4 × rise). Ma gładką rampę jako kolizję - wnosi się po niej meble,
   - światła: `OmniLight3D`,
   - gotowy budynek z modelu (np. Kenney Suburban): węzeł **ModelShell** - robi przezroczyste
	 szyby, ściany widoczne od środka i wycina `cut_boxes` (np. drzwi z modelu). Kolizję ścian
	 trzeba wtedy dodać osobno (`StaticBody3D` + `CollisionShape3D`) - patrz `domek.tscn`.
5. **DeliveryZone** (`Area3D` z `CollisionShape3D`, kształt Box) - całe wnętrze. Rzeczy w tej
   strefie liczą się jako "dowiezione".
6. **Layouts / Uklad1, Uklad2...** - schematy wnętrza tej samej bryły. Gra losuje jeden,
   resztę usuwa. W układzie:
   - ścianki działowe (CSG jak wyżej), drzwi między pokojami,
   - zabudowa, która zostaje (kuchnia, wanna, toaleta, dywany): węzeł **StaticProp** z modelem
	 z `assets/models/furniture` (skala 2 jest domyślna, `collide` wyłącz dla dywanów),
   - **ItemSlot** - miejsce na mebel (patrz niżej),
   - opcjonalnie własna `DeliveryZone` - gdy zlecenie dotyczy tylko jednego mieszkania
	 w budynku (tak jest w kamienicy: każdy układ to inne piętro).
   Nowy układ: zaznacz `Uklad1` → **Ctrl+D**, zmień nazwę i poprzestawiaj. Podczas edycji
   ukryj pozostałe układy ikoną oka (w grze wybrany i tak będzie widoczny).

## ItemSlot - miejsce na mebel

Dodaj węzeł **ItemSlot** (Add Child Node → wpisz ItemSlot) i postaw go **na podłodze** tam,
gdzie ma stać środek mebla. Niebieska oś (+Z) i strzałka = przód mebla (np. siedzisko kanapy).
W edytorze widać półprzezroczysty podgląd i nazwę rodzaju.

- `kind` - rodzaj (kanapa, łóżko, lodówka, karton...). Model, cenę i masę gra losuje
  z tego rodzaju (`scripts/houses/item_catalog.gd`).
- `fill_chance` - szansa, że w domu klienta coś tu stoi (0,85 = zwykle tak).
- `support` - slot, na którym ta rzecz stoi (telewizor na szafce RTV, lampka na szafce
  nocnej, karton na kartonie). Postaw go w tym samym miejscu co tamten.
- `only_models` - zawężenie do konkretnych modeli (nazwy plików bez `.glb`), zwykle puste.
- Rzecz na blacie (mikrofalówka) - slot na wysokości blatu (0,9 m nad podłogą).

Ten sam slot działa w obie strony: w domu klienta coś na nim stoi, w domu docelowym to
kontur, na który trzeba postawić rzecz tego samego rodzaju. Im więcej slotów różnych rodzajów,
tym więcej kombinacji zleceń.

## Jak losuje się zlecenie

- dom klienta + układ, dom docelowy + układ (najczęściej inny dom),
- w domu klienta każdy slot losuje, czy coś stoi (`fill_chance`) i jaki to model,
- 4-16 z tych rzeczy jest "do przewiezienia" - tylko takie, dla których w domu docelowym jest
  wolny slot tego samego rodzaju; reszta zostaje u klienta,
- czas: 4 min + 45 s na rzecz + 15 s za każde piętro (u klienta i w nowym domu),
- wynagrodzenie: 40% wartości rzeczy do przewiezienia.
Liczby są w `scripts/jobs/job_board.gd` (stałe na górze) i `scripts/jobs/job_catalog.gd`.

## Nowy rodzaj mebla

Dopisz go w `scripts/houses/item_catalog.gd` (`KINDS`) **oraz** do listy `@export_enum`
w `scripts/houses/item_slot.gd` - ta sama nazwa w obu miejscach.

## Wystrój i zabawki (domy ze zleceń)

Domy ze zleceń powstają z generatora (`tools/buildings/missions*.py`), a ich **wystrój** z osobnych plików:

- `tools/buildings/dressing.py` - co jest w którym domu (obrazy, zasłony, neony, murale, rzeczy pod sufitem, zabawki),
- `tools/furniture/skin.py` - gładkie bryły wspólne dla mebli i domów: przekroje (`rings`), toczenie (`lathe`), rury, sierść, pióra, bryły lodu.
- `tools/buildings/cold.py` - rzeczy z chłodni (tuńczyk, człowiek w lodzie, sprężarki, szafki, kartony z nadrukiem, paleta w folii). Kto siedzi w bryle lodu: `scripts/houses/frozen_worker.gd` (postać i poza z numeru zlecenia, podgląd `tools/preview/frozen_view.tscn`). Waga w podłodze: `scripts/houses/house_scale.gd`, sprawdzenie `tools/preview/scale_check.tscn`.
- `tools/buildings/port.py` - rzeczy z magazynu (wózek widłowy, stolik karciany, nie-tygrys, zamknięty kontener, niszczarka, mewy, kaczka).
- `tools/buildings/rek.py` - rekwizyt domu jako osobny model `rek_*.glb` (`with rek(g, "nazwa") as q:`), żeby dało się go pomalować.
- `tools/furniture/paint.py` - **malowanie modeli**: krzywizny, zaokrąglone krawędzie i jeden wypalony obraz (cienie w szczelinach, przetarcia, brud). Po zbudowaniu mebla lub domu: `python tools/furniture/paint.py --czekajace` (ok. 40 s na model, można przerwać i wznowić). Szuflady i drzwiczki (osobne węzły) zostają ruchome, trumna i jej wieko dostają tę samą krzywiznę (`family`), a siła krzywizny to `WOB`. Zanim powstanie własny model, sprawdź `nowe_assety/` - gotowe rzeczy wstawia `g.prop()`.
- `tools/buildings/dresskit.py` - klocki i szukanie wolnego miejsca: element sam omija okna, drzwi, meble stałe i rzeczy klienta
  (wymiary w `item_sizes.json`; po dodaniu nowych rzeczy odśwież je z `ItemCatalog`),
- `tools/textures/dressing_art.py` - arkusze `obrazy` i `dywany` (4 x 4 pola) oraz koronka firan; obrazy to postacie i widoki
  z gry przemalowane pędzlem,
- `tools/textures/mission_posters.py` - plakaty `plansze` (4 x 4 pola 2:3) ze scenek z modeli (`tools/preview/poster_art.gd`),
- `scripts/houses/house_toy.gd` - rzeczy do zabawy na E (worek, koło pivotów, organy, drzwi sąsiada, włączniki światła...);
  nowy rodzaj = wpis w `KINDS` i `toy_on(...)` / `d.g.toy(...)` w `dressing.py`; dźwięki: `tools/audio/house_toys.py`.
- **Dom, który żyje** - ruchome części (`zab_*.glb`) i rekwizyty stałe (`rek_*.glb`) mają osobne pliki klocków, mechanikę robi skrypt węzła w scenie domu
  (`extra=` i `scripts=` w `missions*.py`), a sprawdza test w `tools/preview/`:

  | Dom | Klocki | Mechanika (`scripts/houses/`) | Test |
  |---|---|---|---|
  | stary dwór | `haunt.py` | `slide_stairs`, `seance_table`, `pivot_case`, `sleepy_ghost`, `green_fire`, nastroje ducha w `haunting` | `manor_check` |
  | sklep zoologiczny | `zookit.py` | `fish_tank`, `hamster_metro`, `cat_meeting`, `croc_tub`, `turtle_race`, `treat_jar` | `zoo_check` |
  | rozwód | `splitkit.py` | `mediator`, `plate_fight`, `voodoo_doll` | `split_check` |
  | babcia | `hoard.py` | `granny_chair` (pierogi = siła), `avalanche_closet`, `cat_hunt` (7 kotów = premia) | `granny_check` |
  | teściowa | `mil.py` | `doom_clock` (18:00 = koniec czasu), `mood_portrait`, `phone_panic` (+25 / -15 s), `muddy_floor`, `rug_lump` | `doom_check` |
  | złomowisko | `scrapkit.py` | `magnet_crane`, `cube_judge` (combo = premia), `crusher`; wraki powstają z `assets/models/npc_cars` | `scrap_check`, `crane_check`, `crusher_check` |
  | fabryka | `millkit.py` | `steam_works` (węgiel rusza linię), `freight_hoist` | `mill_check`, `safe_check` |
  | kamienica i blok | `stairkit.py` | `nosy_neighbour` (kompot, kapcie), `freight_hoist` z `motor` (kosz za oknem), `lift`, `lift_lodger` | `stairs_check`, `lift_check` |

  Wspólne: `turning_head` (głowa, która patrzy za graczem i gada), `house_guest` (postać z animacją), `pipe_organ`. Postać stojąca w drzwiach albo za meblem
  nie może wchodzić w ruchome skrzydło - przetnie jej twarz.
- `tools/preview/house_shots.tscn` - zdjęcia domu z podanych miejsc, `uzyj=<węzeł>,<s>` uruchamia przedtem mechanikę; `items_preview` pokazuje same modele.

Plakat albo tabliczka z generatora domu zachodząca na okno lub drzwi sama się odsuwa (`dresskit.nudge`).

Zasady: wystrój wisi albo leży płasko (nie blokuje drogi i nie udaje rzeczy do wyniesienia), a każdy dom ma co najmniej trzy zabawki.

    python tools/buildings/dressing.py            # ruchome części zabawek (zab_*.glb)
    python tools/buildings/missions.py <dom>      # model i scena domu, potem import w Godocie

Sprawdzanie: `house_toy_check` (czy zabawki da się dosięgnąć i użyć), `house_door_check`, `house_step_check`, `house_nav_check`,
`house_items_check`; oglądanie: `interior_tour` (wszystkie pokoje z oczu gracza) i `toy_view`.

## Szuflady, szafki i drobiazgi

- Ruchome części robią w generatorach `fittings.drawer` i `fittings.leaf` (osobne siatki `Szuflada_*`, `Drzwiczki_*`), pusty
  korpus z półkami `fittings.hollow`, zawartość `fittings.stuff`. W grze otwiera je `scripts/houses/storage.gd` (E).
  Nowy mebel z szufladami trzeba dopisać do `Storage.MODELS`.
- Co leży w środku i na blatach, losuje `LootCatalog.roll`: coś cennego trafia się w około połowie zleceń (`THEFT_CHANCE`),
  pamiątki (album, szczęka, pilot, klucze, miś) leżą w szufladach. Odwiezione klientowi dają premię, schowane do kieszeni
  albo wywiezione do Siedziby są łupem. Modele: `lup_*` w `tools/furniture/build.py`,
  druki na nich (banknot, ekran, etykiety): `tools/textures/loot_art.py`.
- Kradzież (`Pocketing`, `LootTracker`, `JobClient`): E chowa do kieszeni, puszczone w zielonym polu kółka kończy od razu
  (`LootCatalog.quick_zone`). Kieszenie mieszczą 3 rzeczy, przewrócenie je wysypuje, E na kumplu podaje mu fant. Oko w HUD-ie
  pokazuje, czy klient widzi; zagadany (E) patrzy tylko na rozmówcę. Przyłapanego goni i przeszukuje. Paser czasem szuka jednej
  rzeczy i płaci za nią 2,5 raza tyle. Sprawdzenie: `res://tools/preview/theft_check.tscn`.
- Sprawdzenie szuflad: `res://tools/preview/storage_check.tscn`, zdjęcia: `res://tools/preview/storage_shots.tscn`.

## Nocne włamania (darkweb)

Roboty z darkwebu używają tych samych domów co zlecenia. Dane domu są w `scripts/heists/heist_catalog.gd` (`TARGETS`), wszystko w układzie domu:

- `owners` - kto śpi: `variant` (Pedestrian.VARIANTS), `bed` (nazwa slotu łóżka; `""` + `sofa` = rodzaj mebla), wymówki `good`/`bad` (`EXCUSES`), słuch, tempo;
- `doors` - drzwi z zamkiem (pierwsze = wejście, przy nich lampka), `padlock` - kłódka na nożyce;
- `keys` - `[wycieraczka|doniczka|krasnal, x, y, z]`, w jednym z tych miejsc leży klucz;
- `safe` - `[x, y, z, obrót]`, tył 19 cm od środka, przed nim musi być metr miejsca;
- `phone`, `alarm` - z grubsza przy ścianie, skrzynka sama się do niej przykleja;
- `prize` - zamówiona rzecz (nazwa slotu) i zapłata.

Po zmianie: `heist_check.tscn -- <id>` (cały przebieg bez renderowania; gdy sejf nie ma miejsca, wypisuje wolne ściany),
`heist_net_check.tscn -- host|join <port>` (dwóch graczy), `heist_shots.tscn` (zdjęcia nocy), `heist_ui.tscn` (darkweb, pasek, gazeta).

Rzeczy na postacie szyje `tools/furniture/heist.py` z miar w `tools/furniture/miary/`. Nowy domownik = dopisana pozycja w `szlafmyca` i `koldra`,
a po zmianie modelu postaci najpierw `heist_measure.tscn`. Przymiarka: `heist_dress.tscn`, `heist_mask.tscn`.
Napisy na rzeczach są po angielsku, w humorze GTA (`tools/textures/heist_art.py`).
