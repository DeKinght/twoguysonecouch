# Two Guys One Couch

Godot 4.7 (standardowy, nie .NET; najmniej 4.6, bo tak nowy jest odczyt mikrofonu do rozmów). Otwórz `project.godot` w Godot Project Manager (Import) i wciśnij F5.

## Struktura

```
project.godot
scenes/
  player/player.tscn      Gracz (CharacterBody3D + Head + Camera3D + Grabber + HUD)
  items/grabbable.tscn    Uniwersalny przedmiot (RigidBody3D); wygląd z `size` i `color`
  levels/street.tscn      Osiedle: ulica, 3 domy (w tym piętrowy ze schodami), ciężarówka = strefa załadunku
  levels/house.tscn       Mapa testowa: dom (salon, kuchnia, sypialnia) + ciężarówka z rampą
  levels/test_room.tscn   Poligon: podłoga, ściana z wąskimi drzwiami, 4 przedmioty
assets/models/furniture/  Kenney Furniture Kit (CC0), modele .glb
assets/models/building/   Kenney Building Kit (CC0) - ściany, schody domów
assets/models/city/       KayKit City Builder Bits (CC0) - ulica, kamienice, auta
assets/models/nature/     KayKit Forest Nature Pack (CC0) - drzewa, krzaki, kamienie, trawa
scripts/
  core/input_setup.gd     Autoload, rejestruje klawisze
  core/pad.gd             Autoload, granie padem PS4
  core/award_tracker.gd   Autoload, statystyki graczy do nagród na podsumowaniu
  player/player.gd        Ruch, kamera (na wysokości oczu postaci: `stand_eyes`, `crouch_eyes`), kucanie
  player/grabber.gd       Chwytanie sprężyną (serce gry)
  items/grabbable.gd      Dane przedmiotu + lista trzymających; `model` = .glb, kolizja liczy się sama
  levels/street_level.gd  Osiedle: tworzy zlecenie (JobManager) ze strefą $Truck/LoadZone
  levels/static_prop.gd   Nieruchomy model (ściany, zabudowa) z kolizją z siatki
ui/hud.gd                 Celownik i podpowiedź
ui/hud_compass.gd         Kompas u góry: ikonki Siedziby, odbioru, dostawy i busa (+/- 60°, dalej = mała ikonka na krawędzi)
```

## Sterowanie
WASD, Shift sprint, Spacja skok, Ctrl/C kucanie, LPM (trzymaj) chwyt, PPM (trzymaj) + mysz obracanie trzymanej rzeczy (kółko: przechył), R (przytrzymaj i puść, trzymając mebel) rzut, kółko myszy odległość, 1/2 sprzęt z kieszeni, G wyrzuć sprzęt, F popchnij kumpla, X padnij, H (trzymaj) koło emotek, T odbierz telefon, N wycisz mikrofon (albo trzymaj i mów), Esc menu (ustawienia: głośność, czułość, klawisze), F11 pełny ekran. Tryb kreatywny: 2× Spacja latanie, B lista mebli, Z usuń mebel.

**Pad PS4** (`core/pad.gd`, autoload `Pad`; działa każdy pad z tym układem przycisków, podłączony kablem albo przez Bluetooth): wystarczy coś na nim wcisnąć, a podpowiedzi
w grze zmieniają się na przyciski pada (klawisz albo mysz przywraca klawiaturę). Pieszo: lewa gałka chodzenie (lekko = wolniej), prawa kamera, ✕ skok, ○ kucanie (przełącza), □ użyj,
△ popchnij, R2 chwyt, L2 + prawa gałka obracanie, R1 rzut, L1 koło emotek, L3 sprint, R3 padnij, krzyżak: góra latarka albo telefon, dół wyrzuć sprzęt, boki kieszenie
(z rzeczą w rękach góra / dół: dalej / bliżej), Share notes, Options menu, touchpad mikrofon. Auto: R2 gaz, L2 hamulec, ✕ ręczny, ○ nitro, △ radio, L3 klakson, L1 / R1 widły;
pasażer: L2 wychyl się, R2 rzut. Menu i komputer: lewa gałka wodzi kursorem, krzyżak skacze po przyciskach, ✕ klika, ○ cofa, prawa gałka przewija. Kreatywny: △ lista mebli, krzyżak w dół usuń.
Ustawienia → Pad: szybkość kamery, odwrócenie, drgania i ściąga. Pad udaje akcje, klawisze i mysz, więc nowa akcja wymaga tylko wpisu w tabelach na górze `pad.gd`, a minigierka `pad_key()`.
Na klawiaturze klakson to Q. Znaki ✕ ○ □ △ i krzyżak rysują `ui/pad_cap.gd` oraz czcionka `pad.ttf` (`tools/ui/pad_font.py`). Test: `pad_check` (w oknie, `-- pieszo` i `-- gry`).

**Granie lokalnie** (`net/couch.gd`, autoload `Couch`; menu „Graj lokalnie”, `ui/local_panel.gd`): samemu bez Steama albo we dwóch na podzielonym ekranie (klawiatura z myszą + pad albo dwa pady).
Podzielony ekran to jedna gra i jeden świat. Pierwszy gracz siedzi tam, gdzie zawsze, a postać drugiego (węzeł „2”), jego HUD i ekrany są w osobnym widoku `Couch.view` (`SubViewport` z tym samym światem 3D).
Oba obrazy są przypięte do połówek okna (`viewport_attach_to_screen`). Świat, fizyka, przechodnie i obrazki liczą się raz. Menu, wczytywanie i podsumowanie zajmują całą szerokość (`Couch.wide`).
Kod gry nadal myśli, że gracz jest jeden i że kumpel jest w sieci. Godzą to cztery rzeczy, o których trzeba pamiętać przy nowym kodzie:
- `Couch.who` mówi, czyj kod się wykonuje (bramki `Gate` puszczają po kolei: świat, gracz 1, gracz 2). Tweeny, zegary i sygnały tego nie wiedzą, więc ekran gracza owija je w `Couch.owned(self, …)` albo `Couch.as_owner(self, …)`.
- `net/couch_api.gd` udaje sieć: `.rpc()` wykonuje się raz, a `.rpc_id()` czeka do następnej klatki. Zamiast `Net.get_player(multiplayer.get_unique_id())` piszemy `Net.me(self)` (w rzeczach ze świata: bliższy z dwóch), a zamiast `peer == multiplayer.get_unique_id()` `Net.mine(peer)`.
- `Keys` zamiast `Input`, `Couch.mouse_mode` zamiast `Input.mouse_mode`, `Couch.pad(self)` zamiast `Pad`.
- `Couch.eye(pozycja)` zamiast `get_viewport().get_camera_3d()`, `Couch.stage().add_child(ekran)` dla ekranów gracza, komunikat na HUD: `call_group("hud", "tell", …)` albo `player.tell(…)`.
Przy jednym graczu wszystko to działa jak zwykły Godot. Drugi gracz ma własny wygląd i ustawienia pada (`settings_2.cfg`), zapis firmy jest wspólny. Pad podłączony w menu przydziela się sam; gdy system go nie odda, strona „Podzielony ekran” pokazuje przycisk ponownego uruchomienia.
Testy: `couch_check -- sam|dwoch|zabawy|zlecenie|pady|malpa <hq, kasyno albo dom> <ziarno>` (`malpa`: obaj wciskają, co popadnie).
Obrazki pada, klawiatury, myszy i telewizora: `tools/ui/menu_render.py pad klawiatura mysz telewizor karton_lokalnie`.

Auto: E patrząc na drzwi kabiny = wsiądź (kierowca po lewej, pasażer po prawej), E patrząc na tył paki = otwórz/zamknij
(otwarte drzwi robią za rampę). W aucie: W gaz, S hamulec / wsteczny,
A/D skręt, Spacja ręczny, V kamera (zza auta / znad maski), Shift nitro, E wysiądź.

### Język (`scripts/core/lang.gd`)
- Ustawienia → Gra i obraz → Język: English / Polski (`Settings.language`, za pierwszym razem jak w systemie). Zmiana działa od razu, każdy gracz ma swój.
- W kodzie, scenach, zapisie i sieci teksty są **po angielsku**. `Lang` to `Translation`, którego silnik pyta przy wyświetlaniu każdej kontrolki;
  napisy rysowane ręcznie (`draw_string`, `get_string_size`) trzeba owinąć w `Lang.t(...)`.
- Po polsku są interfejs, podpowiedzi i rozmowy. Plakaty, szyldy i wszystkie `Label3D` zostają po angielsku.
- Słownik `assets/lang/pl.json` buduje `python tools/lang/lang.py pl` z mapy `tools/lang/en.json` i `tools/lang/pl_extra.json`. Nowy tekst: dopisz
  `"angielski": "polski"` w `pl_extra.json` (`%s`, `%d` i `{nazwy}` działają) i zbuduj słownik. Braki zapisuje zmienna `LANG_MISS=plik`.
- Długi tekst, w którym co chwilę zmienia się liczba, tłumacz po kawałku (jak F3: `Settings._in_parts`). Szukanie całości od nowa to nawet 40 ms na klatkę.
- Sprawdzian: `godot --headless --path . res://tools/preview/lang_check.tscn`

### Ruch postaci (bezwładność)
`Player._apply_horizontal_motion()`, parametry w grupie „Bezwładność” (`player.gd`) i „Szarpanie gracza” (`grabber.gd`).
- Rozpęd do marszu ~0,15 s, hamowanie z marszu ~0,2 s. Z rozpędu sprintu przyczepność spada (`sprint_grip`):
  hamowanie to ~1 m poślizgu, a ostry skręt w biegu idzie szerokim łukiem.
- Ciężar na osobę spowalnia rozpędzanie i hamowanie (`inertia_mass`).
- Trzymany przedmiot ciągnie gracza: gdy odstaje od rąk bardziej niż normalnie (zwisa ze schodów, zaklinował się,
  kumpel ciągnie w drugą stronę), gracz dostaje dodatkową prędkość w jego stronę (do ~1,9 m/s przy pełnej sile).
  Liczone lokalnie z pozycji przedmiotu (`Grabber.get_pull_force()`), bez dodatkowych RPC; lekkie rzeczy ciągną słabo
  (`pull_full_mass`).

### Przewracanie - ragdoll (`scripts/player/ragdoll.gd`)
- Przewrócony gracz to prawdziwy ragdoll: 11 brył (miednica, tułów, głowa, ramiona, przedramiona, uda, łydki)
  na stawach cone-twist, w przestrzeni świata (warstwa fizyki 12). `Ragdoll` to `SkeletonModifier3D` - co klatkę
  przepisuje bryły na kości; dłonie, stopy i szyja zostają z animacji. Działa na szkielecie Mixamo i proceduralnym.
- Bryły zderzają się ze światem (też z autami i vanem), przedmiotami i innymi ragdollami, nie z kapsułami graczy.
  Impuls przewrócenia mocniej dostaje góra ciała, więc postać się przewraca, a nie sunie.
- Kapsuła gracza idzie za miednicą. Kamera własnego gracza jest w głowie ragdolla (świat się kręci).
- Wstawanie: bryły zamarzają, kości wracają do animacji w `getup_blend` (0,6 s), potem `getup_no_sprint` (0,8 s) bez sprintu.
- **Gwiazdki i skowronki** (`scripts/player/dizzy_stars.gd`): 0,4 s po przewróceniu wokół głowy zaczyna krążyć pięć gwiazdek i słychać
  ćwierkanie; znikają przy wstawaniu. Dokłada je `Ragdoll.start()`, więc mają je gracze, przechodnie, klient i konkurencja. Własna postać widzi je
  przed oczami. Nic nie leci po sieci. Dźwięk: `assets/audio/player/dizzy_birds.wav` (generator `tools/audio/dizzy_birds.py`, suwak „Postacie”).
  Sprawdzian: `godot --headless --path . --fixed-fps 60 res://tools/preview/dizzy_check.tscn` (klatki: z oknem i katalogiem po `--`).
- Potknięcie (`Player.stumble()`): 0,55 s zachwiania - 30% sterowania, kopnięcie, przechył kamery, przedmiot
  zostaje w rękach. Samo nigdy nie przewraca. Dźwięk: `assets/audio/player/stumble*.wav`
  (bez pliku - stęknięcie z popchnięcia). Wszystkie progi w grupie „Chaos” (`player.gd`).
- **Zawsze przewraca** tylko: popchnięcie F, zderzenie z graczem, który też na nas biegnie (zbliżanie od 9 m/s), potrącenie
  autem / vanem i upadek z wysoka (oraz X na życzenie).
- **Uderzenie** (`Player.take_hit()`, od hosta `request_hit()`): 10% szansy na glebę (`knock_chance`, suwak w F4),
  inaczej zachwianie. Losuje właściciel postaci; w trakcie zachwiania kolejne uderzenia się nie liczą.
- Co uderza / potyka (wykrywa właściciel postaci):
  - sprint (> 5 m/s) w leżący przedmiot niższy niż 0,55 m: lekki (< 6 kg) = potknięcie, cięższy = uderzenie (gleba twarzą w dół);
  - wbiegnięcie w ścianę / auto (kontakt powyżej kolan): tylko przy maksymalnej prędkości (pełny sprint prawie na wprost, `wall_knock_fraction` x `sprint_speed`) uderzenie; wolniej nic się nie dzieje;
  - zderzenie z graczem (kapsuły przez siebie przechodzą - liczy się zbliżenie i prędkość zbliżania):
	od 5,5 m/s obaj dostają uderzenie, od 9 m/s, gdy biegną na siebie, obaj zawsze leżą; drugiemu graczowi przekazuje to host;
  - schody / pochylnia (> 12°) z ciężarem (> 15 kg na osobę): losowe potknięcie, w dół zbocza częściej;
  - kumpel puścił wspólny mebel, a sami go nie utrzymamy (`max_force`) - zachwianie w stronę mebla;
  - uderzenia: spadający / rzucony przedmiot z dużym pędem (`Grabbable.knock_momentum`), skok na głowę,
    lecące ciało.
- **Ciągnięcie leżącego kumpla**: celownik na jego ragdoll -> LPM łapie za tę część ciała (ręka, noga, głowa...).
  Siłę (sprężyna jak przy przedmiotach, `Grabber.stiffness/damping/max_force`) liczy ragdoll właściciela
  postaci - ciągnący co klatkę wysyła mu cel ręki (`Player.request_drag`, RPC bez gwarancji). Ciągnący czuje
  ~35 kg (wolniej, bez sprintu, szarpie). Złapany leży, dopóki go trzymają; po swoim czasie leżenia może się
  wyrwać Spacją (potem 2 s spokoju). Kapsuła przeskakuje do ragdolla, gdy ten jest wyżej/niżej albo za przeszkodą
  (np. wrzucony na pakę), więc wstaje się tam, gdzie się leży.
- **X - padnij**: ragdoll na żądanie. **F w biegu** (> 5 m/s): kumpel leci w powietrze i leży 0,5 s dłużej.
  **Skok na głowę** kumpla: odbicie w górę, a on dostaje uderzenie.
- **Strojenie na żywo - F4** (`scripts/core/chaos_tuning.gd`, autoload `ChaosTuning`): panel z suwakami
  dla ~30 parametrów ruchu, noszenia, gleby, potknięć i zderzeń. Zmiana działa od razu na wszystkie postacie
  i leci do pozostałych graczy (nowy gracz dostaje zestaw hosta). Własne zmiany zapisują się w
  `user://chaos_tuning.cfg`; „Kopiuj zmiany” daje listę `skrypt: nazwa = wartość` do wpisania jako nowe
  domyślne w skryptach, „Domyślne” wszystko cofa. Nowy parametr = wiersz w `ChaosTuning.PARAMS`.
- Sieć: ragdoll liczy się u każdego osobno; właściciel wysyła tylko pozycję miednicy (`net_hips`), a cudze kopie
  są do niej przyciągane sprężyną (przy > 4 m różnicy - przesuwane).

## Ruch robotnika (`scripts/player/worker_motion.gd`)
Klip daje tylko postawę (stanie, noszenie, kucanie), a resztę liczy na żywo `WorkerMotion`: kroki z IK stóp, kołysanie, zamach rąk,
obrót w miejscu, lot i lądowanie, sięganie do niesionej rzeczy, gesty (`ACTS`: popchnięcie, rzut, użycie, potknięcie, oberwanie)
i odruchy przy staniu (`FIDGETS`). Nic nie leci po sieci: każdy gracz liczy to z ruchu, który widzi.
- Sprawdzian: `godot --headless --path . res://tools/preview/anim_check.tscn` (stopy na podłodze, poślizg).
- Klatki: `anim_check.tscn` i `anim_sheet.tscn` (gesty, bok, tył, spadanie) z katalogiem po `--`, potrzebują okna.
- Ręce nie wchodzą w ciało: po ułożeniu pozy dłonie, przedramiona i łokcie są wypychane na powierzchnię (`WorkerShape`, mapa
  kształtu z `tools/characters/worker_shape.py`), a dłonie od siebie nawzajem. Kolana to zawiasy, kostka ma ograniczenie, w bok krok dostawny.
- Siatka: `worker_parts.py` -> `worker_weights.py` -> `worker_armpit.py` (rozcina zrośnięte pachy, wszywa klin, porządkuje wagi) -> `worker_shape.py`.
- Ragdoll (`ragdoll.gd`): stawy to przeguby z zakresem ruchu człowieka (`LIMITS`, kąty od pozy stojącej, nie od chwili upadku), kolano
  i łokieć to zawiasy. Ręce zderzają się z własnym brzuchem, buty i dłonie mają bryły, leżące ciało się uspokaja (`_settle`).
  Sprawdzian: `ragdoll_dump.tscn -- upadki.json` i `joint_check.py`, klatki `ragdoll_sheet.tscn`, przechodnie `ped_ragdoll_check.tscn`.
- Sprawdzian siatki: `mesh_dump.tscn -- pozy.json`, potem `mesh_check.py` (rozciągnięcia, przenikanie) i `leg_check.py` (skręt nóg).
  Zbliżenia dowolnej chwili: `pose_shots.tscn -- <katalog> emote_dance@3.6@25`. Wszystko w `tools/preview`.
- Kolory z garderoby shader dodaje do malowanej tekstury oryginału; domyślny strój to dokładnie ta tekstura.

## Niebo i efekty jazdy
- Chmury: `RenderTuning.add_clouds` (kopuła za kamerą, `shaders/clouds.gdshader`), panorama z `tools/textures/clouds.py`. Płyną powoli,
  kolor i światło liczy shader z kierunku słońca. Nie są częścią Sky, więc odbicia nie przeliczają się co klatkę.
- `VanFx` (`scripts/vehicles/van_fx.gd`): ślady opon (jeden MultiMesh, 700 kawałków, znikają po 45 s), iskry i odłamki przy dzwonie, `shake` i `slide`
  dla kamery za autem (`Player._place_chase_cam`: szersze pole widzenia z prędkością, zaglądanie w poślizg). Nic nie dochodzi do sieci.

## Emotki (`scripts/player/emotes.gd`, `scripts/player/emotes/`)
Trzymaj **H**: koło emotek (`ui/emote_wheel.gd`), myszą wskazujesz, puszczasz H (albo LPM) = emotka. Na czas emotki
kamera przechodzi za postać (mysz ją obraca), potem wraca do oczu. Przerywa: ruch, skok, kucanie, chwyt, gleba, auto.
Nie da się zacząć w powietrzu, w kucki ani z czymś w rękach.
- **Fajka** (`emote_smoke.gd`, ~9,7 s): papieros z kieszeni do ust, zapalniczka (pierwsze krzesanie nie wychodzi),
  buch, dym ustami, drugi buch, dym nosem, pstryk kiepa przed siebie. Kiep to bryła fizyczna, tli się ~6 s,
  znika po minucie (maks. 40 na mapie). Przerwana w trakcie palenia - papieros wypada i tli się na ziemi.
- **Browar** (`emote_beer.gd`, ~9,8 s): puszka zza szelek, otwarcie z sykiem i pianą, picie duszkiem z odchyloną
  głową, „aaah”, beknięcie (zielonkawa chmurka), otarcie wąsa przedramieniem, zgniecenie puszki o kask i rzut przez
  ramię. Puszka to bryła fizyczna, brzęczy o podłogę (maks. 30 na mapie). Etykieta „Loose Load”:
  `assets/textures/emotes/beer_label.png` (2:1, owija walec - podmiana pliku = nowa etykieta).
- Pozostałe: Cześć (szerokie machnięcia, salut), Taniec (krok dostawny, disco, hula z brzuchem, obrót, finał; własna muzyczka, nutki), Kierownik (gwizdek,
  „ty tam, ty tu”, grożenie, klaskanie), Bez faktury (śliniony kciuk, liczenie, „ćśś”), Drzemka (ziewa, chrapie, drapie się po brzuchu, zrywa się),
  Sikanie bez trzymanki (kałuża, pikseloza `EmoteCensor`), Pierd, Dłubanie. Klient reaguje na każdą (`JobClient.on_emote`, `ClientLines`).
- Pozy są w `scripts/player/worker_emotes.gd`: funkcje czasu, które podają, gdzie mają być dłonie, stopy i tułów. Punkt można
  przypiąć do głowy (`on_head`), więc puszka i papieros trafiają w usta także przy odchylonej głowie. Klocki: `put` (dłoń w miejscu i ułożona:
  dokąd palce, gdzie patrzy jej wnętrze - skręt dzieli się z przedramieniem), `hold` (chwyt: wskazane miejsce w dłoni trafia
  dokładnie w punkt, a dłoń układa się wzdłuż rzeczy - tak trzymane są puszka, papieros, zapalniczka i rulon, stałe `GRIP`/`BETWEEN`/`PINCH` przy rekwizytach),
  `step` (stopa odrywa się i staje gdzie indziej), `hit` (uderzenie i wygasanie),
  `flip` (co takt na drugą stronę), `k` z rodzajem dojazdu (`"b"` przestrzeliwuje, `"i"` rozpędza się, `"o"` hamuje). Dłonie trzymaj z boku twarzy i pamiętaj,
  że ręka sięga ledwie 0,35-0,45 m od barku: dalszy cel tylko ją wyprostuje.
- Tułów, głowa i biodra idą za pozą na sprężynach (`WorkerMotion._follow`, tłumienie na emotkę w `WorkerEmotes.SOFT`), stąd zamach i dobicie.
  Brzuch faluje sam za ruchem bioder; `belly` go wypina, `puff` rozciąga głowę albo nadyma policzki (`WorkerMotion._squash`, skala kości cofnięta w następnej).
- Nowa emotka: funkcja i długość w `WorkerEmotes`, podklasa `EmoteFx` z rekwizytami i dźwiękiem, wpis w `Emotes.LIST`.
- Podgląd klatek: `godot --path . --resolution 400x400 --fixed-fps 30 res://tools/preview/emote_sheet.tscn -- <katalog> <id>`. Szybciej (wiele chwil w jednym
  obrazku, zbliżenia): `emote_strip.tscn -- <katalog> <id ...> [chwile=1.2,3.4] [zoom=1.5]`, film: `emote_film.tscn`.
- Sprawdzian: `godot --headless --path . --fixed-fps 60 res://tools/preview/emote_check.tscn [-- id]` (czas, podłoga, szarpnięcia).
- Jedna klatka z wybranej strony: `godot --windowed --resolution 640x720 --path . -s tools/emote_preview.gd -- smoke <katalog> --side 3.2`.
- Dźwięki: `assets/audio/emotes/*.wav` z ElevenLabs (`tools/audio/elevenlabs_sfx.py`, prompty w
  `tools/audio/emote_sounds.sh`), przycięte `tools/audio/process_sfx.py trim`. Nazwa pliku = nazwa w `play("...")`.
  Dźwięki nowszych emotek liczy `tools/audio/emote_synth.py`.
- Sieć: start/koniec wysyła właściciel (`Player.rpc_emote`), rekwizyty i dym liczy każdy gracz u siebie.

## Rozmowa głosowa (`scripts/voice/`)
Głos na odległość jak w Lethal Company: słychać tego, kto stoi blisko, z jego strony i coraz ciszej, a od 30 m wcale. Zza ściany, zamkniętych
drzwi i szyby auta głos jest przytłumiony, w jednym aucie pełny. W lobby, na wczytywaniu i na podsumowaniu wszyscy słyszą się zwyczajnie.
- **Dla gracza**: domyślnie mikrofon sam wykrywa mowę, N go wycisza. Ustawienia → Rozmowy: tryb „Na klawisz” (trzymaj N) albo wyłączenie, wybór mikrofonu,
  czułość z miernikiem, „Posłuchaj siebie”, głośność wszystkich i każdego kumpla osobno (do końca wspólnej gry). Mikrofon jest włączony tylko, gdy ktoś
  jest w ekipie albo widać zakładkę Rozmowy.
- **Co widać**: mikrofon w lewym dolnym rogu (`ui/hud_voice.gd`: blady czeka, z falami nadaje, przekreślony wyciszony), ikona przy imieniu mówiącego
  (`VoiceMark`), jego głowa podskakuje w rytm głosu (`Voice.nod`), a w lobby ikona jest na identyfikatorze.
- **Droga głosu**: `VoiceMic` (osobny wątek: filtr, wykrywanie mowy względem szumu pokoju, wyrównanie głośności) → `VoiceCodec` (IMA ADPCM 24 kHz, paczki po 40 ms,
  97 kb/s na mówiącego, bez dodatków) → `Voice._rpc_talk` → `VoiceSpeaker` (bufor ~0,1 s, zaklejanie zgubionych paczek, dźwięk 3D na własnej szynie z filtrem).
- **Megafon** (sprzęt ze sklepu, na stałe): nic się nie klika, wystarczy mieć go w ręku i mówić. Głos niesie się na 70 m, jest głośniejszy, blaszany
  i przesterowany (`VoiceSpeaker._horn`, stałe `MEGA_*`), a dopóki się mówi, ludzie i auta w promieniu 15 m robią miejsce (`GearWorld.server_megaphone`).
  Klient w domu narzeka, na włamaniu budzi nawet szept (`HeistSession.MEGAPHONE`). Działa też bez ekipy: mikrofon włącza się, gdy ma się megafon przy sobie.
- **Szept czy krzyk** (`VoiceMic.take_effort`): głośność liczy się względem tego, jak gracz zwykle mówi przez ten mikrofon. Gra uczy się tego sama
  poza włamaniami (6 s mówienia wystarczy) i pamięta w ustawieniach (`voice_usual`); po zmianie mikrofonu uczy się od nowa. Na włamaniu fale przy
  mikrofonie są zielone (szept), żółte (rozmowa) albo czerwone (krzyk).
- **Sieć**: paczkę dostaje tylko ten, kto jest w zasięgu; między gośćmi przekazuje ją host. Osobny kanał, bez gwarancji.
- **Strojenie**: zasięg i ściany to stałe na górze `voice_speaker.gd` (`RANGE`, `NEAR`, `WALL_CUT`, `WALL_GAIN`), próg i wyrównanie w `voice_mic.gd`.
  Odległość liczy się od głowy postaci, nie od kamery.
- `audio/driver/enable_input` w `project.godot` musi zostać włączone. Eksport na macOS potrzebuje opisu użycia mikrofonu (`privacy/microphone_usage_description`).
- Testy: `voice_check` (sam) i `voice_net_check -- host|mowi|slucha <port>` (trzy procesy, bez `--fixed-fps`) w `tools/preview`, z udawanym mikrofonem.

## Auto (`scenes/vehicles/van.tscn`, `scripts/vehicles/van.gd`)
- **Model** (`assets/models/van/van.glb`) robi `tools/blender/player_van.py` tymi samymi narzędziami i slotami kolorów
  co auta NPC. To zestaw węzłów: kabina, podwozie, paka, klapa i wymienne części `<kategoria>_<numer>`
  (`bumper_2`, `roof_5`...), felgi `rim_<n>` i opony `tire_<n>`. Kolory nakłada `shaders/player_van.gdshader`.
- **Nowa część do tuningu**: węzeł `<kategoria>_<n>` w generatorze + wpis w `UpgradeCatalog.CATEGORIES`
  (`"mods": {"=<kategoria>": n, ...}`). Nowa kategoria - także w `VanStyle.PARTS` i `BASE`. Ikona nowej kategorii: wiersz w `PARTS` (`tools/ui/menu_render.py`)
  i w `ModShopMenu.PICTURES`. Ikony mają tylko grupy i kategorie, same części nie. Test menu tuningu: `tuning_check -- <port>`, zdjęcia: `tuning_view -- <katalog> <port>`.
- **Kabina**: szyby są nieprzezroczyste, a kto wsiądzie, znika (`hides_occupants`), więc proporcje kabiny nie zależą od
  postaci. Lewe drzwi = kierowca, prawe = pasażerowie. Kamera zza auta, V = znad maski. Na pace nie ma miejsc siedzących.
- **Jazda** (`VehicleBody3D`, liczy host): opory liczymy sami (domyślne tłumienie Godota wyłączone), a `drive_force` je dodaje,
  więc auto naprawdę dochodzi do `max_speed_kmh`. Paski w warsztacie liczą się z tych samych wzorów (0-50, hamowanie).
  Skręt przy prędkości ogranicza `CORNER_ACCEL`, przechył trzyma `_stabilize` - van nie kładzie się na zakrętach.
- **Tuning zmieniający jazdę**: silnik, wydech, hamulce, opony (przyczepność), napęd (tył / szpera / 4x4), zawieszenie,
  wysokość, nitro (sprint za kierownicą, butla ładuje się 22 s), szybkość klapy, owiewka, orurowanie / taran (ochrona ładunku).
- **Ręczny (Spacja)** zrywa tył: ze skrętem auto jedzie bokiem (`_drift`, stałe `DRIFT_*`), po puszczeniu przyczepność wraca
  w ~1 s. Spod tylnych opon leci dym, na trawie kurz (`van_smoke.gd`).
- **Dźwięk** (`van_sound.gd`) liczy każdy gracz z replikowanego stanu (`net_speed`, `net_throttle`, `net_handbrake`, `net_skid`):
  duże V8 strojone do obrotów, 5 biegów w górę i w dół (bulgot wydechu + głuchy stuk), hamulce, pisk opon na granicy
  przyczepności, szuranie przy jeździe bokiem, wyboje i stłuczki. Proporcje ustawia tabelka `MIX` - pliki mają równą głośność.
  Nagrania: `tools/audio/van_sfx.sh` (ElevenLabs, płatne), obróbka i strojenie: `tools/audio/van_process.py`.
  Wózek widłowy ma własny, prostszy dźwięk (`forklift.gd`).
- Klaksony i nitro: `assets/audio/workshop/`. Miejsca (`net_seats`), klapę i nitro zmienia host. Paka (`cargo_zone`) to strefa
  załadunku zlecenia; szkody przedmiotów w pace, których nikt nie trzyma, idą na konto kierowcy.
  Potrącenie przy > 3 m/s przewraca gracza.
- **Zamek klapy** (`Van.LATCH_*`, ulepszenie "Klapa"): sznurek puszcza od uderzenia powyżej 40 km/h i sam co 50-190 s jazdy (najpierw 2,2 s
  grzechocze - kto zwolni poniżej 30 km/h, uratuje klapę), siłowniki tylko od uderzenia powyżej 40 km/h, hydraulika nigdy.
  Test: `cargo_check.tscn` (`-- zamek0`, `zamek1`, `zamek2`).
- Domykana klapa wpycha wystającą rzecz do środka, a duża rzecz leżąca na rampie działa jak katapulta i potrafi wywrócić busa.
  To celowe (śmieszne), nie naprawiać. Test: `tools/preview/cargo_check.tscn` (`-- jazda` albo `-- klapa`).

## Zapisy, menu i wczytywanie
- Są 3 sloty zapisu (`Company.SLOTS`, pierwszy to dawny `company.cfg`). W menu **Graj** pokazuje karty firm (`ui/save_card.gd`),
  a w lobby host może jeszcze zmienić firmę. Skrót zapisu do karty: `Company.slot_info`.
- **Tryb kreatywny**: zielona karta pod firmami (`Company.CREATIVE`, własny zapis `company_creative.cfg`, żadnej firmy nie rusza). Odpala się jak firma,
  także z kumplami. Konto i gotówka wracają do 999 999 zł po każdej operacji (`Company._top_up`), nie ma kredytu, rat ani limitu zleceń, części do busa są
  odblokowane (`owns`), na regale leży cały sprzęt, a VIP-y, przetargi i włamania nie patrzą na ocenę ani zaufanie. Reguły: `Company.creative`, u gościa ze stanu hosta.
  W Zleceniach na komputerze jest wtedy zakładka **Wybierz budynek**: każdy budynek da się odpalić od razu i dowolnie wiele razy, a „Przelosuj” zmienia rzeczy,
  układ i drugi adres (`JobBoard.test_id`, id `t<ziarno>_<budynek>`). Tablica dnia się od tego nie zmienia.
  Test (dwa procesy naraz): `tools/preview/creative_check.tscn -- host|join`.
- **Latanie** (tylko tryb kreatywny, `Player.flying`): dwa razy skok włącza i wyłącza, skok w górę, kucanie w dół (do podłogi = ląduje), sprint szybciej.
  Ściany zatrzymują, sufit lotu to `FLY_CEILING`, w locie nikt się nie potyka, a po wyłączeniu ląduje się miękko. Noclip pod F12 został bez zmian.
- **Meble z listy** (`scripts/creative`): B otwiera listę (`ui/furniture_screen.gd`), wybrany mebel stoi pod celownikiem (`Builder`): LPM stawia, kółko obraca,
  PPM chowa, Z usuwa mebel z listy. Stawia i usuwa host (`BuildWorld`, najwyżej `MAX` naraz). To zwykłe `Grabbable` bez wartości, więc da się je nosić i wozić, ale się nie
  niszczą. Co stoi w Siedzibie, jest w zapisie (`Company.furniture`), reszta znika z miastem.
  Lista to cały `ItemCatalog`; nowy rodzaj dopisz do działu w `FurnitureCatalog.GROUPS`, inaczej trafi do „Różne”. Zdjęcia robi gra (`FurniturePhotos`).
  Test (dwa procesy naraz): `tools/preview/build_check.tscn -- host|join <port>`.
- Ekran wczytywania: `ui/loading_screen.gd` (start gry w `Net._load_level`, zlecenie w `hq_level.gd`). Póki stoi, gracze nie
  sterują postacią. Naklejki: `tools/preview/loading_art.tscn`, potem `tools/ui/wczytywanie.py`.
- Wygląd obu menu to rendery z Blendera (`tools/ui/menu_render.py [nazwa ...]` -> `assets/ui/menu/render`): kartony (`ui/menu_carton.gd`),
  podkładka z klipsem (`ui/clipboard.gd`), przyciski i pola do barwienia (`ui/render_box.gd`, motyw `UITheme.paper_theme`) i przedmioty 3D.
  Nowa pozycja w menu: wiersz w `CARTONS`, potem `python tools/ui/menu_render.py karton_<nazwa>`. Po nowym obrazku włącz mu mipmapy w imporcie.
- Menu pod Esc: `ui/pause_menu.gd`, a stan zlecenia i ekipę obok przycisków pokazuje `ui/job_report.gd`. Ustawienia (zakładki) są wspólne: `ui/settings_panel.gd`.
- Muzyka w menu głównym: `ui/menu_music.gd` (lista `SONGS` = pliki z `assets/audio/radio`), osobna szyna „Music” z suwakiem w ustawieniach (razem z radiem w autach); w lobby gra ciszej, a przy wejściu do gry cichnie.
- Test obu menu: `menu_check -- <port>`, zdjęcia wszystkich stron: `menu_view -- <katalog> <tlo.png> [glowne|pauza]` z `--fixed-fps 60`.
- Ikona gry (`icon.png`, `icon.ico`) to robotnik z modelu postaci: `menu_render.py ikona`. Ekran startowy: `tools/ui/ekran_startowy.py`
  (jego kolor musi się zgadzać z `boot_splash/bg_color`, bo logo zjeżdża z niego prosto do menu).
- Czy przy wejściach do domów nie ma stopni do przeskakiwania: `tools/preview/house_step_check.tscn`. Podjazd dodaje `door_ramp` w `tools/buildings/missions.py`.
- Czy ładunek przeżywa jazdę: `godot --headless --path . --fixed-fps 60 res://tools/preview/cargo_check.tscn` (uruchom po zmianach w kolizjach auta albo rzeczy).
- Czy przez każde drzwi w domach ze zleceń da się wejść: `tools/preview/house_door_check.tscn` (uruchom po zmianie mebli, okien albo drzwi).
- Czy na każdym dachu da się stanąć: `tools/preview/roof_check.tscn` (`-- nazwa` = jeden dom; `DZIURY=1` pokazuje, gdzie brakuje). Kształt dachu liczy generator domów
  razem z modelem: `tools/buildings/build.py --katalog` (domy tła) i `missions.py --dachy [nazwa]` (domy ze zleceń, `house_roofs.gd`), a zakłada go `RoofShapes`.
  Kolizji dachu nie dokładać do `Shell/Sciany`: z tych ścian liczą się zasłony (`Occluders`).
- Czy miejska zieleń nie rośnie w środku domów ze zleceń: `tools/preview/house_green_check.tscn -- <pierwsze ziarno> <ile miast>` (uruchom po zmianie sadzenia albo wielkości domu).
- Czy wczytywanie nie rozłącza kolegi (połączenie po IP): `tools/preview/net_silence_check.tscn -- host|join <port>`, dwa procesy naraz
  (uruchom po zmianach w `net.gd`; czas ciszy, po którym gracz wypada, to `SILENCE_MIN` / `SILENCE_MAX`).
- Dojście do towaru w sklepie sprawdza `tools/preview/shop_reach_check.tscn` (uruchom po przestawieniu mebli).

- Pierwsze zlecenie nowej firmy prowadzi kartka `ui/hud_guide.gd` w 7 krokach (krok wynika ze stanu gry, po rozliczeniu znika). Krok dzieli się na kroczki
  (brama, bus, paka, rzecz w rękach...), a `ui/guide_pointer.gd` stawia pinezkę z odległością na tym, do czego teraz podejść. Zdjęcia całej drogi: `guide_view -- <katalog> [pl]`.
- Modele z naszego generatora rysują się z obu stron (`scripts/core/two_sided.gd`), bo miejscami są wywrócone na lewą stronę.
  Dziury w modelach wykrywa `tools/preview/face_check.tscn` (potrzebuje okna).
- Dwie różne powierzchnie w jednej płaszczyźnie mrugają. W modelach rozsuwa je o 0,5-3 mm `tools/furniture/fix_flicker.py <plik|katalog>`
  (generatory wołają go same, model z zewnątrz trzeba przepuścić ręcznie; z biblioteką `embreex` pomija miejsca niewidoczne).
  Na mapie każda warstwa nawierzchni ma własną wysokość: grunt 0, jezdnia 4 mm, plac 12, dom 16,5, żwir 26-28, chodnik 30, przejście 33.
  Okiennice, lampę i dzwonek ustawia na wolnym miejscu ściany `Facade.settle()` w `tools/buildings/geo.py`.
- Cienkim ściankom budynków i rzeczy z ulicy (markiza, daszek, bok wiaty) drugą stronę dorabia `tools/buildings/backs.py` (wołają je
  oba `build.py`, potrzebna biblioteka `embreex`). Bez tego spod markizy widać niebo.

## Mapa i modele
Mapę (lista `Net.LEVELS`) wybiera się w menu na stronie testu lokalnego; zwykła gra zawsze zaczyna w Siedzibie. Mebel do noszenia: wstaw `grabbable.tscn`,
ustaw `model` (plik .glb z `assets/models/furniture/`), `item_name`, `mass`, `value`. Modele Kenney
mają skalę ~1:2, stąd domyślne `model_scale = 2`.

## Postacie (`scripts/player/character_model.gd`)
3 oryginalne postacie tragarzy: Bartek (polówka, czapka, broda), Ola (odblaskowa kurtka, kucyk) i Dawid
(ogrodniczki, okulary, kręcone włosy). Siatki (`assets/characters/*.res`, ~60 tys. trójkątów) są wyrzeźbione
skryptem `tools/characters/sculpt.py` (miękko łączone kształty + marching cubes, płynne wagi kości na stawach)
i zamienione na zasoby Godota przez `tools/characters/build_meshes.gd`. Szkielet: 17 kości (biodra, kręgosłup,
klatka, szyja, głowa, ramiona/przedramiona/dłonie, uda/łydki/stopy). Animacje: idle, walk, run, carry,
carry_walk, crouch, crouch_walk, sit, jump, fall. Host losuje każdemu graczowi postać przy spawnie (bez powtórek).

Przebudowa postaci po zmianie w sculpt.py:
```
python tools/characters/sculpt.py /tmp/chars        # wymaga numpy, scikit-image, pyfqmr
godot --headless --path . -s tools/characters/build_meshes.gd -- /tmp/chars
```

## Siedziba - edycja w edytorze (`scenes/levels/hq_layout.tscn`)
Budynek Siedziby to model `assets/models/hq/hq_building.glb` (źródło `assets/models/hq/source/siedziba_v22.blend`,
eksport: `tools/blender/export_hq_building.py`): hala z bramą rolowaną i antresolą, magazyn, pokój, biuro.
Wygląd z zewnątrz powstaje krokami: `tools/blender/hq_v7_roof.py` ... `hq_v22_yard.py`, każdy skrypt bierze
poprzedni plik `siedziba_vN.blend` i zapisuje następny (dach, blacha, front, dach hali, biuro, schody pożarowe,
okna w siatkę, przybudówka i rury, sprzęt na dachach, barierki i obramowania, wyciągnik i drabina, wnętrze, lampy, instalacje, podwórko). Tekstury: `assets/textures/hq_ext/`. Klatki z butlami: `tools/blender/gas_cage.py`, kaseta przełącznika bramy: `tools/blender/gate_switch.py`.
Plac, biurko z komputerem i warsztat stoją w scenie `scenes/levels/hq_layout.tscn` (w `hq.tscn` węzeł `Layout`;
sekcje: Ground, Building, Yard, Office, Workshop, Garden). Drzwi i bramę z modelu, światła pod lampami modelu i rampy na schodach
robi kod (`hq_level.gd`) przy starcie - w edytorze ich nie widać.
- **Przesuwanie**: W / E / R (przesuń / obróć / skaluj), Ctrl = przyciąganie. Przy meblach w środku
  wygodnie ukryć sekcję `Building` (oko w drzewie sceny) - model budynku zasłania widok z zewnątrz.
- **Nowy mebel stały**: przeciągnij `.glb` z `assets/models/furniture/` (skala Kenney 2.0), potem
  Mesh -> Create Trimesh/Single Convex Static Body (bez tego da się przez niego przejść).
- **Nowy przedmiot do noszenia**: przeciągnij `scenes/items/grabbable.tscn` do sekcji `Decor` / `Items`
  i w Inspektorze ustaw `model` (np. scena z `scenes/props/decor/` albo `scenes/props/boxes/`),
  `model_scale`, `item_name`, `mass`, `value` (0 = bez szkód). `spawn_from_bottom` = węzeł stoi na
  spodzie przedmiotu. Model widać od razu w edytorze.
- **Drzwi / brama**: węzeł ze skryptem `door.gd` = zawias; skrzydło z `panel_size` / `panel_offset` /
  `panel_material` / `panel_model` (widać w edytorze). Drzwi z modelu budynku (`Drzwi_*`, `Brama_garazowa`)
  podpina kod - `Door.adopt_wing()`; brama wjeżdża w górę (`open_offset`), obok niej są przełączniki (E; `door_switch.gd`, kontrolka: zielona = gotowa, bursztynowa = w ruchu, czerwona = zablokowana).
  Dźwięki: `sound_open` / `sound_close` (puste = drewniane z `assets/audio/doors/`, Siedziba ma metalowe;
  generuje `tools/audio/door_sounds.sh`), a `sound` = jeden dźwięk na cały ruch (brama).
- **Komputer ze zleceniami** działa w monitorze o nazwie `PCMonitor` (przesuń biurko z monitorem,
  a komputer pojedzie razem z nim). Kolizję budynku kod robi sam z siatki `HQBuilding`.
- Nazwy przedmiotów (`Decor12`, `Karton3`) muszą być unikalne - sieć rozpoznaje je po ścieżce.
- Gość z wolniejszym komputerem buduje miasto dłużej niż host: meble i klient trafiają do niego dopiero, gdy zgłosi gotowe miasto
  (`Net.notify_world_built`). Test: `slow_guest_check.tscn -- host|join <port>` (dwa procesy).
- U gościa leżące rzeczy mają spać tak jak u hosta (`Grabbable._client_follow` nie rusza tego, co już stoi na miejscu), RPC z Siedziby idą
  tylko do graczy, którzy ją wczytali (`WorldGenerator.tell_crew`), a kanały sieci to 0-3, bo więcej Steam nie ma.
  Test: `guest_load_check.tscn -- host|join <port>` (dwa procesy).

### Okleiny busa
Projekty mają drugą warstwę ozdób w `tools/liveries/polish.py`. Jeden obrazek (2560 x 4860) opisuje całe auto: boki, dach z maską, przód i tył; rzutuje go `shaders/player_van.gdshader`. Przezroczyste
miejsca pokazują lakier z warsztatu. Projekty: `tools/liveries/designs.py` (pomoce i wymiary: `kit.py`), składanie: `make.py` (Chromium).
Postacie to modele z gry sfotografowane przez `livery_art.tscn` i przerobione na komiks przez `cel.py`. Podgląd i miniatury do
warsztatu: `livery_view.tscn`. Nową okleinę dopisuje się na KOŃCU listy "livery" w `UpgradeCatalog`: numer jest w zapisie gry.

### Pokoje, rzeczy do noszenia i interakcje
Wystrój pokoi jest w tabelach w kodzie (`RoomDecor`): `office_room.gd` (biuro), `bath_room.gd` (łazienka), `garage_room.gd` (warsztat),
`shop_room.gd`, `staff_room.gd`. Modele: `tools/furniture/hq.py` -> `assets/models/siedziba`, tabliczki: `tools/textures/posters.py`.
- **LOOSE** = rzeczy do noszenia i rzucania (bez wartości, więc bez szkód). Po zleceniu wracają na miejsce (`RoomDecor.bring_home`).
- **GADGETS** = rzeczy na E (`hq_gadget.gd`, spis w `KINDS`): dźwięk, efekt i czynność postaci. Czynności to emotki spoza koła
  (`Emotes.USES`, pozy w `worker_emotes.gd`, rekwizyty w `emote_use.gd`). Podgląd klatek: `use_sheet.tscn`.
- **Kosz w garażu** liczy punkty (`GarageRoom`): 2, a z daleka 3.
- **Drzwi biura na podwórko** działają jak brama: zamknięte bez zlecenia i muszą być zamknięte, żeby je zakończyć.
- **Szyldy** "2 Guys 1 Couch": grafika `tools/textures/firma.py` (scenka: `poster_art.tscn -- <katalog> logo`), modele `szyld_*`.
- **Światło**: `hq_level.gd` `_light_rooms`. Nieruchome meble i ściany rzucają jeden wspólny cień (`RenderTuning.merge_shadow`), a zaparkowane
  auta zasypiają (`Van._parked`). Cokolwiek rusza się bez przerwy przy lampie, kosztuje tysiące rysowań na klatkę.
- Test całości (przejścia, wystające modele, interakcje, drzwi, kosz): `tools/preview/hq_check.tscn`.

## Minigierki w Siedzibie (`scripts/minigames/`)
E przy grze zajmuje miejsce, E znowu kończy. Przewrócenie też kończy. Rekordy są wspólne dla firmy (`Company.records`, w zapisie).
- **Rzutki** (`darts_game.gd`, sypialnia, 1-3 osoby): 301, mysz celuje, przytrzymany LPM uspokaja rękę, puszczenie rzuca.
- **Zespół** (`band_game.gd`, sypialnia): gitara i perkusja z wiader. Granie po swojemu (A-J akordy, 1-8 dźwięki, bębny A-H)
  albo piosenki na klawiszach A S D F, samemu lub we dwóch. Dwanaście piosenek, muzyka i nuty: `tools/audio/minigame_music.py`
  (cztery pierwsze i wszystkie dźwięki na żywo) i `tools/audio/band_songs.py` (osiem następnych) -> `assets/audio/minigry`. Spis i nuty trzyma `piosenki.json`,
  więc nowa piosenka pojawia się w grze sama.
- **Siłowanie na rękę** (`arm_game.gd`, szpula w szatni, zawsze dwóch), **Couch Tower** (`arcade_game.gd`, automat w garażu),
  **siłomierz** (`strength_game.gd`, garaż), **konkurs 60 sekund** przy koszu (`hoop_contest.gd`, czerwony guzik).
  Punkty daje tylko piłka (`Grabbable.roller`), obręcz ma swoją bryłę (`GarageRoom._rim`). Gitara grajka i pasek: `BandGame._held`, `_strap`.
- **Plac zabaw** (`scripts/minigames/plac/`, w parkach i na skwerach; stawia go `CityDecor.put`): huśtawka (W w przód, S w tył, SPACJA = skok na
  odległość, druga SPACJA tuż przed ziemią = telemark, za mocno = obrót przez drążek), karuzela (A i D na zmianę, SPACJA trzyma chwyt, potem kręci się
  w głowie: `Player.woozy`), rodeo na kaczce (WSAD, strony jak na ekranie), zjeżdżalnia (A i D, gdy postać się zaklinuje). E przy zajętej = popchnij kumpla.
  Wspólne w `PlayToy`: siedzenie dokładnie na zabawce u wszystkich, lot i lądowanie. Sprawdzian: `playground_check.tscn [-- host|join <port>]`.
- **Ławki** (`ParkBench` w `scripts/minigames/plac/park_bench.gd`, stawia je `CityDecor._bench`): E = siadasz (kamera z boku, mysz obraca, kółko przybliża), robotnik beztrosko macha nogami, E albo ESC = wstajesz.
  Na ławce mieszczą się dwie osoby, także gracz z przechodniem. Przechodnie czasem siadają sami (`PedSit` w `scripts/traffic/ped_sit.gd`: podejście, poza liczona z wymiarów modelu, wstanie), część siedzi już, gdy podchodzimy (`PedestrianManager.BENCH_SPAWN`).
  Ławkę dalej można podnieść: kto na niej siedzi, spada (`Ragdoll.pass_items` - przez chwilę przenika przez ławkę, żeby go nie wystrzeliło) i się wkurza (`PedLines` „lawka”). Nowa postać potrzebuje wiersza w `PedSit.SEAT_OF`. Sprawdzian: `bench_check.tscn` (też we dwóch).
- Nowa gra: podklasa `MiniGame` (miejsca, kamera, poza postaci, sieć są w bazie), HUD z `ui/mini_hud.gd`, wpis w `GAMES` w
  `staff_room.gd` albo `garage_room.gd`. Modele: `tools/furniture/minigry.py`, obrazki: `tools/textures/minigry.py`.
- Sprawdzian: `godot --headless --path . res://tools/preview/minigames_check.tscn [-- host|join <port>]`.

## Komputer ze zleceniami (Siedziba)
Lewy monitor na biurku (`scripts/interact/job_computer.gd`, ekran `ui/computer_screen.gd`). E = kamera podjeżdża
do monitora i otwiera się giełda zleceń; Esc lub "Wyloguj" zamyka. Z komputera korzysta jedna osoba naraz
(stan trzyma host) - pozostali widzą "Komputer zajęty". Na czas korzystania gra używa własnego, większego kursora.
Komputer działa na systemie **Kanapa 98**: po podejściu uruchamia się 3 sekundy (`ui/computer/boot_screen.gd`, klik albo
klawisz pomija). Tapetę zmienia ikona obrazka w rogu pulpitu albo prawy przycisk myszy; jest wspólna dla ekipy i zapisuje się
z firmą. Nowa tapeta to plik w `assets/ui/tapety/` i wiersz w `DesktopWallpaper.LIST`. Ikony rysuje `tools/ui/ikony.py`,
tarcze rang i medale rankingu `tools/ui/odznaki.py` (numer dopisuje `ui/rank_badge.gd`). Okno ma jeden pasek: rysuje go sama aplikacja (`ComputerApp.header`, w `APPS` `"head": true`),
tylko Darkweb ma zwykły pasek systemu. Zdjęcia wszystkich ekranów: `computer_view -- <katalog> [pl] [nowa|srodek|zlecenie]`.

## Progresja: rangi, wyczyny, kronika ([PLAN_PROGRESJI.md](PLAN_PROGRESJI.md))
Firma ma 10 rang i awansuje za renomę ze zleceń, opinii i zakładów. Ranga otwiera budynki, sprzęt, części do busa i zasady gry, a kupuje się dalej za pieniądze.
- **Wszystko w jednej tabeli:** `scripts/core/progress_catalog.gd` (`RANKS`). Czego tam nie ma, jest otwarte od początku, więc nowy budynek albo sprzęt działa od razu.
  Pytanie o blokadę: `Company.is_open("gear:hak")`, tekst na kłódkę: `Company.lock_text(...)`.
- **Tryb** wybiera się przy nowej firmie (`SaveCard`): kariera albo wszystko otwarte (`Company.career`).
- **Wyczyny** (`scripts/core/deed_catalog.gd`): 12 oklein busa za głupoty. **Kronika** (`ui/computer/chronicle_app.gd`): rangi, adresy, pieczątki i wyczyny.
- **Półka pamiątek** w biurze (`scripts/levels/trophy_shelf.gd`): figurka za pierwsze 5★ w budynku. Nowy budynek = wiersz w `TROPHIES`.
- Do testów: F4, przycisk „+1 ranga”. Testy: `progress_check`, `progress_net_check -- host|join <port>`, zdjęcia: `progress_view -- <katalog>`.
- Zapis firmy i ustawień (`SafeConfig`): najpierw obok (`.tmp`), potem podmiana, poprzedni zostaje jako `.bak` - urwany zapis nie kasuje firmy. Test: `save_check`.

## Giełda zleceń (`scripts/jobs/job_board.gd`, `ui/computer/jobs_app.gd`)
Zasady opisuje [PLAN_ZLECEN.md](PLAN_ZLECEN.md). Rano host losuje 6 ofert na cały dzień (2 łatwe, 2 średnie, trudna, VIP; w rangach 1 i 2 mniej), zrobić można 3.
Nowe pojawiają się po spaniu. Tablica jest w zapisie firmy (`Company.board`).
- **Poziom i stawka** wynikają z trudu (`JobBoard.effort_of`: liczba i waga rzeczy, schody, wartość, uciążliwość budynku). Stałe `PAY_*`, `EFFORT_*` na górze pliku.
- **Konkurencja** zabiera oferty po naszym pierwszym albo drugim zleceniu dnia (`wait`), pierwsza łatwa czeka do wieczora. **VIP** wymaga oceny `VIP_REP` i rangi 3.
- **Budynki** bierze z `scenes/houses/*.tscn`. Odznaczone `in_jobs` na korzeniu sceny = dom testowy, nie pojawia się w zleceniach.
- **Obrazki** budynków i rzeczy (`assets/ui/zlecenia`): `tools/preview/job_art.tscn -- domy|rzeczy`. Nowy budynek albo mebel = trzeba je zrobić od nowa.
- Test: `tools/preview/board_check.tscn`.

## Pętla zlecenia (`scripts/jobs/`)
1. **Komputer w Siedzibie** pokazuje oferty na dziś: trasę, klienta, rzeczy, czas i wypłatę za idealne wykonanie.
2. **Przyjmij** - wokół Siedziby powstaje miasto z dwoma domami: dom klienta z meblami
   (słup „ZLECENIE”) i pusty dom docelowy (słup „DOSTAWA”, ≥130 m dalej).
3. Przewieźć trzeba tylko część rzeczy (pole `required`) - te
   lekko pulsują ciepłym światłem, dopóki ktoś ich nie złapie (LPM). Liczy się to, co leży
   we wnętrzu nowego domu (nikt tego nie trzyma). HUD: czas, dowiezione x / y, wypłata teraz.
   W pace vana ładunek jest "zabezpieczony" (próg uderzenia x2, szkody x0,35), a za klapą
   stoi niewidzialna bariera tylko dla przedmiotów (nic nie przelatuje przy hamowaniu).
   W nowym domu każda rzecz do przewiezienia ma błękitny, przerywany kontur swojej bryły
   w miejscu, gdzie ma stanąć (`JobCatalog.dest_of` - domyślnie jak u klienta). Postawiona
   z tolerancją (przesunięcie ~0,3 m + 10% rozmiaru, obrót do 25°, stoi prosto, nikt nie
   trzyma) - kontur robi się zielony (`PlacementGuide`). Rzecz tylko wniesiona do domu daje
   80% swojej części wypłaty (`UNPLACED_FACTOR`), postawiona na miejscu - 100%.
4. Powrót do Siedziby i na komputerze **Zakończ zlecenie** - tylko gdy brama garażu jest
   zamknięta i wszyscy gracze są w środku (inaczej komputer pokazuje, czego brakuje).
5. **Podsumowanie** u wszystkich: zapłata, niedowiezione, szkody (Ledger), spóźnienie, wypłata.
   Miasto znika, można przyjąć następne zlecenie (nowe, losowe miasto).
- `JobCatalog` (`job_catalog.gd`): opis słownika zlecenia i `compute_result()` - jedyne miejsce ze wzorem na rozliczenie.
- `JobSession` (`job_session.gd`, węzeł `World/Job`): czas i liczenie dowiezionych (host, 2x/s
  rozsyła stan klientom); `hud_text()` dla HUD.
- `JobComputer`: przyjęcie, warunki zakończenia (`finish_blocker()`), rozliczenie (`job_finished`).
- Wypłata trafia na konto firmy (`Company`).

## Telefon służbowy (`scripts/jobs/job_calls.gd`, `call_catalog.gd`, `ui/hud_phone.gd`)
W trakcie zlecenia do 3 razy dzwoni ktoś z fuchą. **T** odbiera (dowolny gracz), nieodebrany nic nie kosztuje.
- **Rodzaje** (`CallCatalog.KINDS`): pilna rzecz, paczka po drodze, klakson pod oknem, wspólny taniec, trzy numery, zakład
  z konkurencją (przegrany kosztuje), jazda bez dzwona. Host dzwoni tylko z tym, co da się w tej chwili zrobić (`JobCalls._prepare`).
- **Nowa kwestia** = wiersz w `CallCatalog.OFFERS`. Nowy rodzaj: wpis w `KINDS`, warunek w `_prepare` i liczenie w `_track`.
- Zarobek trafia do rozliczenia (`compute_result`, "calls"). Cel w mieście: `CallMarker` i różowa ikona na kompasie.
- Obudowa, szkło i portrety to rendery (`menu_render.py komorka komorka_szklo dzwoni_<kto>`, obsada w `CALLERS`), dźwięki: `tools/audio/phone_sounds.py`. Testy: `call_check -- <port>` (sam),
  `call_check -- <port> host|join` (dwa procesy), zdjęcia: `call_view -- <katalog> <port>`.
- **Telefon ma zawsze ten sam kształt i wielkość** (`HudPhone.SIZE`). Zmienia się tylko ekran, a za długi tekst dostaje mniejszą
  czcionkę (`_fit`). W trakcie fuchy pieszo wystaje do połowy, w aucie stoi nad prędkościomierzem. Drga krótko co 2,6 s.
- **Notes ze zleceniem** (`ui/notebook.gd`) ma dwa wyglądy do wyboru w ustawieniach (`SKINS`): papierowy (render) i plastelinowy
  (`assets/ui/notebook.png`, nie usuwać). Kolejny wygląd = wiersz w `SKINS` i nazwa w `Settings.NOTEBOOK_NAMES`.
- **Kartki szefa** (`ui/boss_note.gd`): wspólny papier zakładów i przewodnika, z renderów (`menu_render.py notatka szef tasma flamaster`). Test wszystkich ekranów, kartek i kroków:
  `hud_check -- <port>`, szybkie zdjęcia bez 3D: `hud_view -- <katalog> <tlo.png> [kartki|telefon]` z `--fixed-fps 60`.

## Dni, kredyt i bank (`scripts/core/company.gd`, `ui/computer/bank_app.gd`, `ui/loan_screen.gd`)
Cel gry: spłacić 100 000 zł kredytu. Dzień kończy tylko sen: E przy łóżku w pokoju pracowniczym (`Bed`),
o każdej porze, byle nie w trakcie zlecenia. Po 3 zleceniach (`JOBS_PER_DAY`) nowe są zablokowane, dopóki ekipa się nie prześpi. Wolna jazda się nie liczy.
- **Rata co 3 dni** (`LOAN_RATES`: 10, 15, 20, 25, 30 tys.). Bank bierze ją sam w nocy po dniu terminu, w razie braku
  zrywa lokatę. Wpłata przed terminem zalicza się na najbliższe raty.
- **Brak na ratę = koniec firmy.** Łóżko najpierw ostrzega. Host zakłada nową firmę: konto, auto, sprzęt i opinie od zera.
- **Spłacony kredyt = wygrana**, gra toczy się dalej bez rat i bez limitu zleceń (nowa firma od zera: menu pod Esc, host).
- **Usługi banku:** lokata (2 noce, 8%), polisa na jedno zlecenie (oddaje połowę szkód, które zostały po zwykłym
  ubezpieczeniu), odroczenie raty o dzień za 10% (raz na firmę).
- Obrazki 3D banku (`assets/ui/bank`): `python tools/ui/bank_art.py [nazwa]` (Python z bpy, scipy i scikit-image). Mina świnki zależy od tego, czy jest na ratę;
  jej bryła, uszy i rysy są w `tools/ui/bank_pig.py`. Podgląd zakładek i min: `tools/preview/bank_view.tscn -- <katalog>`.
- Test dwóch graczy: `tools/preview/loan_check.tscn -- host|join <port>`.

## Rzut, numery, combo i zakłady szefa
- **Obracanie** (`grabber.gd`, `turn_torque`): przytrzymaj PPM i ruszaj myszą, kółko przechyla na bok. Rzecz trzyma potem ustawienie
  i obraca się razem z graczem; do pierwszego obrotu wisi luźno na chwycie. Siła jest ograniczona, we dwóch idzie szybciej.
- **Celowanie**: w zamachu widać tor (`throw_arc.gd`), zielony = trafi na pakę. Puszczenie R (albo R i LPM
  naraz) rzuca, puszczenie na chwilę samego LPM odwołuje zamach. Gdy kumpel bierze zamach, drugi trzymający widzi podpowiedź. Rzut męczy zależnie od masy.
- **Rzut** (`grabber.gd` -> `grabbable.gd`): trzymając mebel przytrzymaj R (0,8 s do pełnego zamachu) i puść.
  12 kg leci ok. 10 m, 60 kg samemu ok. 2 m; gdy obaj puszczą w odstępie 0,5 s (1,2 s, jeśli drugi już się zamachuje), siły się sumują (60 kg: ok. 7 m).
  Celowy rzut niszczy meble słabiej niż wypadek (próg ×2, szkoda ×0,35 przez 4 s).
- **Numery** (`scripts/jobs/stunt_watch.gd`, tylko host liczy): kosz na pakę, daleki rzut, podanie kumplowi, zrzut z góry,
  rzecz od razu na swoim miejscu, drift i skok z ładunkiem. Kolejny w ciągu 25 s podbija combo (×1 do ×3),
  jedna szkoda od 25 zł (albo od 1% stawki, jeśli to więcej) je kasuje. Premia wchodzi do wypłaty, najwyżej 25% stawki.
- **Zakłady szefa** (`scripts/jobs/dare_catalog.gd`): trzy na zlecenie, tylko wykonalne w tym domu. Kartka po lewej na
  początku i przy notesie (Tab), wygląd: `ui/hud_stunts.gd`.
- **Ręczny** w busie zarzuca tył już od ok. 30 km/h (stałe `DRIFT_*` w `van.gd`).
- Testy: `turn_check` (obracanie, tor, odwołanie), `stunt_check`, `drift_check`, `play_check -- <katalog> <port>` (prawdziwe klawisze),
  `net_check -- host|join <port>` (dwa procesy naraz), `stunt_view -- <katalog> <port>` (zdjęcia HUD-u).

## Sprzęt ze sklepu (`PLAN_SKLEPU.md`)

Działanie (`scripts/gear/`): `gear_catalog.gd` = lista rzeczy, `gear_world.gd` = host i sieć (gracz prosi `request`, host ogłasza `tell`),
`gear_hands.gd` = dwie kieszenie i rzecz w ręku, `gear_item.gd` = sprzęt leżący, `gear_prop.gd` = rozstawiony (materac, rampa, winda...),
`gear_state.gd` = przyczepiony do mebla (folia, taśma, kółka, rakieta), `helmet_cam.gd` = powtórka wpadki, `shop_room.gd` = meble i dekoracje sklepu w pokoju z bojlerem (modele: `tools/furniture/shop.py`), `gear_rack.gd` = towar na nich
(towar i zakup w `Company`: `shop`, `kit`, `server_buy_gear`, `server_restock`; losowanie: `GearCatalog.roll_stock`).
Testy: `tools/preview/gear_check`, `gear_job_check` (klient, policja, złodziej), `gear_net_check` (dwa procesy), `gear_shop_check` (sklep, zapis, kurier).
Ikony: `tools/preview/gear_icons`, kształty kolizji: `tools/preview/gear_shapes`, dźwięki: `tools/audio/gear_sounds.py`.
Modele: `tools/furniture/gear.py [nazwa ...]` -> `assets/models/sprzet/*.glb` (te same klocki co meble,
przód +Z, dół na y = 0), napisy z atlasu `sprzet` (`tools/textures/decals.py`). Podgląd: `items_preview.tscn -- <katalog> res://assets/models/sprzet/<nazwa>.glb`.

Pokój pracowniczy (całe piętro Siedziby): `scripts/levels/staff_room.gd` = układ mebli, drzwi do sypialni i garderoba; wspólny kod mebli i plakatów z tabeli: `room_decor.gd`.
Modele: `tools/furniture/staff.py` -> `assets/models/ekipa`. Test (dwa procesy): `staff_check.tscn -- host|join <port>`.
Plakaty i tabliczki sklepu oraz pokoju: `tools/textures/posters.py` (scenki z modeli gry robi `poster_art.tscn -- <repo>/tools/textures/plakaty [nazwa ...]`), wynik to `plakaty.png`, `sklep.png` i `ekipa.png` w `assets/textures/wnetrza`.

Wygląd postaci: E przy garderobie (`ui/outfit_screen.gd`). Kolor skóry, wąsa, kasku i butów
oraz kolory i wzór koszuli i spodni - palety w `scripts/player/worker_look.gd`, wzory w `shaders/fabric.gdshaderinc`. Wygląd
zapisuje się u gracza w ustawieniach, a ekipie rozsyła go `Net` (`set_look`, `look_of`). Podgląd strojów:
`tools/outfit_preview.tscn`. Uwaga: `worker_parts.glb` musi mieć w imporcie wyłączone LOD-y, bo psują twarz pod wąsem.

## Wytrzymałość rzeczy (`scripts/items/grabbable.gd`, wartości w `item_catalog.gd`)
- `durability`: 100 = zwykły mebel, do 30 = KRUCHE (plakietka w HUD-zie, brzęk, rzut nie chroni), od 180 = WYTRZYMAŁE.
  Szkoda to CZĘŚĆ wartości: (uderzenie - próg) × `damage_part` × 100 / durability; próg też maleje z kruchością.
- Upadek z 1 m: wazon ok. 60%, telewizor ok. 25%, krzesło ok. 4%, gazety i sejf 0%.
- Uderzenie mierzymy zmianą prędkości (`_measure_impact`), nie impulsami styków - te są w silniku przypadkowe. Kto sam
  zmienia prędkość rzeczy (nie przez uderzenie), woła `shoved(dv)`.
- Rzecz puszczona powoli przy ziemi sama staje prosto (`_set_down`).
- Ubezpieczenie (`JobCatalog.insurance`): szkody ponad 35% stawki pokrywa w 75%.
- Rodzaje brzęczące przy stłuczeniu: `ItemCatalog.GLASS`. Test: `tools/preview/fragile_check.tscn` (tabela upadków).
- Dźwięki uderzeń: `scripts/items/item_sounds.gd` (`ItemSounds.FAMILIES`: model -> rodzina brzmień, po 3 nagrania w `assets/audio/uderzenia`).
  Siłę mierzy host (`Grabbable._listen`) i rozsyła. Nowy model dopisz do rodziny. Nagrania: `tools/audio/impact_sounds.py` (ElevenLabs, płatne),
  test: `tools/preview/impact_check.tscn` (każda rzecz ma rodzinę i pliki, upadki z trzech wysokości).

## Nagrody po zmianie (`scripts/core/award_tracker.gd`, `scripts/jobs/award_catalog.gd`)
Na ekranie podsumowania, obok rozliczenia, jest kolumna **„Wyróżnienia zmiany”**: karty
z nagrodami „po imprezie” (Fachowiec z OLX-a, Pijany Mistrz, Dywanik Firmowy...). Karty
wjeżdżają po kolei z krótkim „pyk” (dźwięk generowany w kodzie). Pod kartami - nagrody
zespołowe (Polska Punktualność, Ekipa Marzeń, Ekipa Remontowa).

**Skąd biorą się statystyki** - autoload `AwardTracker` (pełna lista kluczy na górze pliku):
- reset przy przyjęciu zlecenia (`JobComputer`, razem z `Ledger.reset()`);
- **u właściciela postaci** (`AwardTracker.local_add`): gleby i wbiegnięcia w ścianę
  (`Player.knock_down` - bez „padnij” na żądanie, `_check_collisions_chaos`), skoki na głowę,
  emotki (`Emotes.start` → `emote_<id>`), czasy (leżenie, puste ręce, ciągnięcie / bycie
  ciągniętym, za kierownicą, pasażer, emotki) i dystans sprintem - sumowane w `_physics_process`
  (`Player._track_awards`), trzymane lokalnie i wysyłane hostowi **raz, na koniec**;
- zdarzenie o innym graczu (ktoś skoczył mu na głowę) - `AwardTracker.report` od razu RPC do hosta;
- **na hoście** (`server_add` / `server_max`): przeniesione kg, noszenie w pojedynkę, puszczenie
  wspólnego mebla, rzuty, zniszczone meble (`Grabbable`), dzwony i drift busem (`Van`),
  potrącenia (`Van`, `TrafficCar` - `Player.request_knockdown` zwraca, czy przewrócenie poszło),
  popchnięcia F (`Player._server_shove`);
- **przy rozliczeniu** (`AwardTracker.server_finish`, woła `JobComputer._server_finish`): szkody
  w zł z `Ledger`, dowiezione i postawione na konturze (`JobSession.credit_by_peer` - liczy się
  ostatni trzymający). Host prosi klientów o ich statystyki (czeka max 1,5 s), losuje remisy,
  przydziela nagrody i rozsyła wszystkim komplet - podsumowanie pokazuje je, gdy dojdą
  (sygnał `results_ready`). Solo działa tak samo, tylko bez czekania.

**Przydział** (`AwardCatalog.assign`): nagroda dla najlepszego wyniku, jeśli przekroczył próg
(`min_value`); remis - losowo (losuje host). Każdy dostaje min. 1 nagrodę (pocieszenia „Był
Obecny”), max 4 - najmocniejsze względem progu ((1 + log2(wynik / próg)) × `weight`).

**Nowa nagroda** = nowy wpis w `AwardCatalog.AWARDS`:
```gdscript
{"id": "lazy", "name": "Nazwa", "joke": "Żart.", "stat": "idle_time", "dir": "max",
		"min_value": 60.0, "text": "%d s", "color": C_ORANGE},
```
Jeśli potrzebna statystyka jeszcze nie istnieje: dopisz jedno `AwardTracker.local_add("klucz")`
(zdarzenie u właściciela postaci) albo `AwardTracker.server_add(peer_id, "klucz")` (host) w miejscu,
gdzie to się dzieje - nie dubluj logiki gry, tylko dolicz. Pola: `dir` = `"max"`/`"min"`,
`min_players` (np. 2 dla nagród wymagających kumpla), `weight` (mnożnik mocy). Nagrody
zespołowe: `TEAM_AWARDS` + warunek w `AwardTracker._team_check`.
TODO: gdy dojdą przechodnie - w miejscu potrącenia `server_add(winowajca, "pedestrians_hit")`
i odkomentować „Kręgle Na Chodniku” w katalogu.

## Generator miasta (`scripts/levels/world_generator.gd`)
Po przyjęciu zlecenia na komputerze host losuje ziarno (`JobComputer.world_seed`) i rozsyła je graczom - każdy
buduje identyczne miasto wokół Siedziby. Siatka modułów 9 x 9 m (kafel drogi = budynek z podstawą):
linie ulic co 36 albo 45 m, 11 przecznic w każdą stronę; losowo usuwane odcinki ulic (sieć zawsze spójna, bez
ślepych uliczek); kafle skrzyżowań dobierane do wylotów; budynki frontem do ulic, w głębi kwartałów parki
i parkingi; obrzeże zabudowane wysokimi budynkami + niewidzialne ściany. Kwartał Siedziby (27 x 18 m, sam
budynek z podjazdem) jest zawsze otoczony ulicami, wjazd do garażu łączy się z ulicą przy x = -14,5; wokół
działki ceglany murek tuż przy chodnikach, z przerwą na wjazd (`scripts/levels/hq_fence.gd`, stoi też przed zleceniem). Dom docelowy (z meblami do zabrania) w losowym kwartale >110 m od Siedziby,
wskazywany na kompasie w HUD-zie. Modele rysowane przez MultiMesh (kilkadziesiąt węzłów zamiast tysięcy).

### Teren, zakręty, przejścia, place
Generator planuje miasto na płasko, a wspólne funkcje stawiania (`_add`, `_merge_box`, `_box_collider`, latarnie, płoty, chodniki) na końcu
dodają wysokość ziemi (`ground_y`). Współrzędne w planowaniu mają więc y liczone od ziemi.
- **Wysokości** (`city_terrain.gd`): skrzyżowania mają poziomy co 4 m, ulica między różnymi poziomami to podjazd. Siedziba, skraj miasta, łuki
  i skrzyżowania są płaskie. Domy przy podjazdach stoją na tarasach z fundamentem i schodkami (`city_slopes.gd`), reszta stoku to skarpy.
- **Zakręty** (`road_curves.gd`): łuki 13,5 i 22,5 m w miejscu skrzyżowań z dwoma wylotami oraz esy. Moduły łuku mają wyloty jak zwykły
  kafel, więc ruch uliczny ich nie odróżnia; oś jezdni daje `leg_points`. Kafel `ulica_pas` jest wyginany w `sweep`.
- **Przejścia** (`city_passages.gd`): schody na skarpie, budowa ze skocznią, park, zaułek - przejezdne busem skróty przez kwartał.
- **Rzeka** (`city_river.gd`, w około połowie miast): wodospad we wzgórzach za miastem -> cztery garbate mosty -> morze przy porcie.
  Wije się między mostami, zalane ulice znikają, a na części uciętych stoją rampy (ok. 60 km/h wystarcza na skok). Woda sięga pasa
  (`river_water.gd`): bus w niej grzęźnie, ładunek moknie, rzeczy spływają z nurtem; wyjeżdża się łagodnymi zjazdami.
- **Place** (`city_squares.gd`): rynek, park, boisko - całe kwartały bez domów.
- **Boisko** (`sports_pitch.gd`, modele `tools/decor/sport.py`, linie `shaders/court.gdshader`): bramki z siatką, kosze na słupach, trybuny, na które da się wejść, ławki rezerwowych
  i tablica wyników. Leżą na nim dwie piłki (`scripts/items/kick_ball.gd`): E kopie tam, gdzie patrzysz (w górę = lob, z rozbiegu mocniej), wbiegnięcie prowadzi piłkę, a chwyt i rzut działają jak zwykle.
  Gole i kosze liczy host, mecz jest do 10 goli, a piłka kopnięta w siną dal sama wraca. Sprawdzian: `pitch_check.tscn [-- host|join <port>]`.
- Test: `terrain_check.tscn -- <ziarno>`; `-- bus <ziarno>` jeździ busem po podjazdach, schodach i skoczni;
  `-- plan <katalog> <ziarno>` rysuje mapkę bez karty graficznej; `-- foto <katalog> <ziarno> schody podjazd2 luk es plac ...` robi zdjęcia.

- **Trawa i zieleń**: `city_grass.gd` prowadzi mapę zakrycia (co 0,5 m; zapełniają ją `_merge_box`, `_box_collider` i domy) i sieje
  kępki 3D oraz kwiaty tylko wokół kamery (gęstość zależy od jakości grafiki). `city_greens.gd` dosadza na końcu krzewy, drzewa i łąkę tam,
  gdzie została goła trawa. Kolor trawy ma jedno źródło: `shaders/grass.gdshaderinc`.
- **Ziemia i woda**: `ground.gdshader` (miasto, brzeg rzeki), `edge_ground.gdshader` (wzgórza, plaże), `river.gdshader`, `water.gdshader` (morze).
  Płaskie nawierzchnie same układają się na pochyłościach (`_MeshAcc.drape`). Kolor z alfą 0,9 w `_merge_box` = układany kamień.
- Modele znad rzeki: `tools/decor/river.py`; szum nurtu i wodospadu: `tools/audio/ride_sounds.py`.

### Jazda od A do B
- `drive_style.gd` (World/Job/Drive): seria za styl (muśnięcia, drift, loty, skróty, rzeka), dzwon ją kasuje, spokój wypłaca. Liczby idą na
  planszę w podsumowaniu, rekordy firmy trzyma `Company.extras["ride"]`.
- `van_crew.gd` (Van/Crew): pasażer - PPM wychyla, LPM rzuca ulotką do skrzynek, E łapie rzeczy z chodnika, spacja przechodzi na pakę.
  Gracz na pace jedzie w układzie busa (`Player._ride_along`), także w sieci.
- `item_quirk.gd` + `ItemCatalog.LIVELY`: instrumenty grają na wybojach, szafy gubią ubrania.
- `road_events.gd` (World/Job/Road): materace z auta przed busem i konkurencja; babcia na podwózkę jest telefonem (`podwozka`; dzwoni pani Halina albo pani Jadwiga i ta sama czeka przy krawężniku - `CallCatalog.PEOPLE`, `looks`).
- `casino_glow.gd` (dziecko każdej gry kasyna): żarówki, lampa nad stołem, ramka na polu pod kursorem i na wygranych polach, monety. Gra podaje tylko
  `field()` (gdzie leży pole) i ewentualnie `lamp()`, `bulbs()`, `winners()`. Zdjęcia gier: `casino_view.tscn -- <katalog> budynek <gra>:<sekundy|wygrana>`.
- `van_radio.gd` (Van/Radio): kto nie siedzi w aucie, słyszy radio ciszej i stłumione (`OUTSIDE_DB`, `OUTSIDE_CUTOFF`). R zmienia stację, wiadomości komentują jazdę. Na stacji jest pięć kawałków z `tools/audio/radio_songs.py`
  (nuty zapisane tekstem, prawdziwe instrumenty). Nowy kawałek = funkcja w `radio_songs.py` i nazwa pliku w `VanRadio.STATIONS`.
- Wspólne dla radia i nowszych piosenek zespołu: `tools/audio/song_maker.py` (zapis nut, instrumenty, wzmacniacz, pogłos, głośność, szukanie fałszów).
- Testy: `drive_check.tscn -- <ziarno> [zdarzenia]`, `ride_net_check.tscn -- host|join <port>` (dwa procesy), zdjęcia `ride_view.tscn`, liczba rysowań `draw_check.tscn`.

### Budynki tła (`tools/buildings/`)
81 modeli (25 domów, 33 budynki śródmieścia, 17 zakładowych, altanki, portiernia, kominy) robi generator w Pythonie
(numpy + Pillow, bez Blendera). Domów ze zleceń i Siedziby to nie dotyczy.
- `python tools/buildings/build.py [nazwy]` zapisuje `assets/models/buildings/*.glb`, atlas szyldów `signs.webp`
  i `scripts/levels/building_catalog.gd` (obrys, wysokość, drzwi, kolizje, dozwolone kolory - pliku nie poprawiać ręcznie).
  Domy: `houses.py`, śródmieście: `town.py`, zakłady: `industry.py`, dodatki: `shed.py`, szyldy i plakaty: `signs.py`.
- Modele są w metrach (skala 1, front = -Z) i szyte na szerokość działki; drzwi mają ok. 2,1 m. Nic nie jest skalowane.
- Jeden wspólny materiał (`shaders/building.gdshader`): cegła, dachówka, tynk, blacha i wnętrza sklepów liczone
  w shaderze. Kolor ścian, dachu, akcentów i szyld losuje miasto osobno dla każdego budynku (`building_look`).
- Okna mieszkań (slot `glass`, `window_glass` w `shaders/building.gdshaderinc`): za szybą jest zdjęcie jednego z 16 pokoi
  umeblowanych modelami z gry (ściany osobno, meble jako wycinanki w dwóch rzędach, więc z boku się przesuwają), a przed
  nim losowo: firanka (4 koronki), zasłony (5 wzorów, 10 par kolorów), roleta, żaluzja, zazdrostka, rzadko gazety, folia na
  upał albo panterka; na parapecie kwiatki, krasnal, papuga, czasem sąsiad. W części mieszkań pali się światło, miga
  telewizor albo trwa impreza. Szyba lekko odbija niebo i ulicę, więc widać przez nią słabiej. Małe szybki (drzwi, garaż)
  mają szkło ornamentowe, a zakłady (`look.w` od 256) żaluzje i kartony zamiast firanek. Wszystko wynika z `UV.y` okna
  i ziarna budynku, więc u obu graczy jest takie samo. Tekstury `okna_*` w `assets/models/buildings`: pokoje i parapety
  renderuje `tools/preview/window_rooms.tscn` (tam lista mebli), składa je i rysuje tkaniny `tools/textures/windows.py`.
  Podgląd ściany okien: `tools/preview/window_wall.tscn`.
- Szklane wieżowce (slot `glass_curtain`, `office_glass`): za szybami ciągnie się przez całe piętro jedno biuro
  (`office_space`): wspólny sufit z panelami światła, wykładzina, ściana w głębi, ścianki działowe i trzy rzędy mebli.
  Meble to wycinanki z warstw 16-23 tekstury `okna_meble` (biurka, konferencyjna, sofy, drukarki, gabinet, kuchnia,
  recepcja; przygaszone kolory), a ściany i sufit rysuje sam shader. Dwa-trzy sąsiednie piętra mają ten sam wystrój,
  światło i żaluzje idą piętrami, a szyba jest przyciemniona i odbija niebo. Hol na parterze używa tego samego kodu.
- Parking piętrowy (`town.py: parking`): stropy, świetlówki, rampa za bramą, winda i linie są w modelu, a auta stawia
  miasto z katalogu (`"cars"`, `GarageCars`): jeden MultiMesh na model auta, lakier z ziarna budynku, znikają od 120 m.
  Modele aut to uproszczone samochody z ruchu (`tools/buildings/cars.py` -> `auta.glb`; po zmianie aut w grze najpierw
  `tools/preview/car_lods.tscn`). Do środka nie da się wejść ani wjechać: wjazd zamykają kraty rolowane za szlabanami,
  otwory na parterze siatka, a kolizja obejmuje cały parter poza wnęką wjazdu.
- Siatka `detail` (balustrady, klamki, lampy...) znika z daleka i nie rzuca cienia; `body` widać zawsze.
- Na mapach składanych ręcznie: skrypt `building_prop.gd` (`BuildingProp` - nazwa modelu i `look`), jak na "Osiedlu".
- Sprawdzanie: `tools/preview/building_preview.tscn` (zdjęcie każdego modelu), `city_preview.tscn` (ujęcia miasta
  + pomiar GPU), `city_check.tscn` (bez okna: nakładanie się budynków, ulice, powtarzalność ziarna),
  `flow_check.tscn` (host -> mapa -> zlecenie). Argumenty opisane na początku skryptów.

### Dekoracje miasta (`tools/decor/`)
181 modeli (drzewa, krzewy, latarnie, ławki, place zabaw, kontenery, billboardy, port, statki, ulice, ogrodzenia...) z generatora
w Pythonie, na wspólnym shaderze z budynkami.
- `python tools/decor/build.py [nazwy]` zapisuje `assets/models/decor/*.glb`, atlasy `decor_signs.webp`, `street_names.webp` i
  `scripts/levels/city_decor_catalog.gd` (`CityDecorCatalog`: rodzaj, obrys, kolizja, masa, nazwa); potem import w Godocie.
  `DecorCatalog` z `scripts/props/` to co innego (wystrój z pudeł).
- `scripts/levels/city_decor.gd` stawia je na ulicach, w parkach, na placach i w zakładach (osobne ziarno, u wszystkich graczy
  tak samo). Rodzaj "knock" auto wybija i da się go podnieść (`GardenProps`).
- `city_check.tscn` sprawdza też dekoracje i latarnie: jezdnia (za krawężnikiem), linia pieszych, bramy, budynki, latarnie, nakładanie się.
- Pliki: `street.py` ulica, `garden.py` / `yard.py` ogrody i place, `plants.py` rośliny, `port.py` suwnica i nabrzeże, `ships.py` statki,
  `roads.py` kafle ulic, estakada, tunel, zapory, płoty i bramy zakładów; `rim.py` furtka, żerdzie, zamknięty tunel i punkty orientacyjne; `kit.py` / `details.py` wspólne klocki.
- **Billboardy** (24 reklamy, atlas `decor_signs.webp` jest pełny): scena 3D z postaci i rzeczy z gry w `tools/textures/billboards.py` (Blender, `sceny [nazwa]` -> wycinanki
  `tools/textures/billboardy/*.webp`), układ graficzny w `billboards_layout.py` (lista `ORDER`, podgląd: `billboards.py podglad KATALOG`), atlas składa
  `tools/decor/ads.py`. Podgląd wypisuje „SŁABO”, gdy napis zlewa się z tłem (kontrast poniżej 4,5). Po dodaniu reklamy: `CityDecor.ADS` i liczba w shaderze.
  Stoją przy obwodnicy i na płaskich dachach (`CityDecor.ROOF_ADS`); ta sama reklama nie wisi obok siebie (`_next_ad`).
- **Nazwy ulic**: lista w `scripts/levels/street_names.gd` (najwyżej 64), po zmianie `python tools/decor/streets.py`. Każda ulica ma jedną nazwę, a tabliczka
  stoi na rogu każdego skrzyżowania. Szyldy sklepów i plakaty z przystanków: `python tools/buildings/signs.py`; znaki, gazety i tablice kredowe: `ads.py`.
- Test: `billboard_check.tscn -- <ziarno>`, zdjęcia: `billboard_view.tscn -- <katalog> <ziarno> [ujęcie]`.
- **Chodniki przy łukach, place i ścieżki** (`CityPaths`, `gen.paths`): wszystko, co nie mieści się w kratce kafli, jest malowane na gruncie (`ground.gdshader`, obrazek z odległościami od brzegu): pas chodnika wzdłuż łuku,
  okrągły plac wokół fontanny, żwirowe ścieżki od placu do najbliższych chodników, podjazdy. Trawa i krzaki omijają to przez `paths.paved`, a piesi chodzą po łukach dzięki `SidewalkGraph._follow_curves`.
- Kafle ulic (9 x 9 m): lico krawężnika `K` = 3,3 m od osi, żółta linia 2,7 m, rzeczy na chodniku w pasie `CityDecor.BAND`, piesi 5,3 m.
  Pas chodnika na kaflu (do 4,5 m) i pas obok (`SuburbBuilder.build_sidewalks`) mają ten sam beton i fugi: kolor zmienia się w obu miejscach naraz.
  Materiał `shaders/road.gdshader`: pasy z `road_marks.png`, szum i pęknięcia z `road_noise.png` (obie tekstury robi `build.py`).
- Bryły z `WorldGenerator._merge_box` i estakada: `shaders/solid.gdshader`, alfa koloru = faktura (1 beton, 0.5 asfalt, 0.25 gładkie).
- Daleki las: kartki przodem do kamery (`shaders/far_tree.gdshader`). Atlas po zmianie drzew: `tools/preview/tree_impostors.tscn -- <plik.png>`,
  potem `python tools/textures/far_trees.py <plik.png>`.
- `tekstury/` - listy wszystkich tekstur do wygenerowania z promptami; `tools/textures/gemini.bat` kopiuje kolejne prompty
  do schowka i przenosi obrazy z Pobranych do `nowe_assety/gemini/`.
- `tools/textures/lekki_png.py` - zapis dużych arkuszy (plakaty, dywany, okleiny). Po zmianie jednego obrazka `git pull` pobiera tylko jego
  pas, a nie cały arkusz. Nowe skrypty, które robią duże PNG, też mają zapisywać przez `lekki_png.save()`.

### Dzielnice, horyzont, dom klienta
- Każdy moduł miasta należy do dzielnicy: przedmieście, śródmieście albo przemysł (własne modele - patrz
  "Budynki tła"). Śródmieście i przemysł mają losowe "centra" po przeciwnych stronach
  Siedziby, a granice wyznacza płynny szum (`FastNoiseLite`) - przejścia są nieregularne i mieszane.
  Działki jedno- lub dwumodułowe (większe domy, hale, biurowce), w śródmieściu także 2 x 2 w głąb kwartału
  (wieżowce, parking, supermarket); im bliżej centrum, tym wyższe budynki. Wnętrza kwartałów zależne od dzielnicy
  (parki / ogródki kawiarni / place z kontenerami i zbiornikami), kominy przy halach.
- Krawędź mapy: za pierścieniem budynków trzy pierścienie dalekiej zabudowy (Kenney low-detail, matowe, w kolorze
  mgły) przetykane lasem, wzgórza na horyzoncie i niebo w kolorze mgły. Mgła (`RenderTuning.city_fog`) jest pełna przy `FOG_END` = 160 m, a dalej kamera nic nie
  rysuje (`CityView`); widać tylko snopy reflektorów kasyna i ikonę celu (`CallMarker`). Podgląd i liczba rysowań: `fog_view.tscn`.
- Dom klienta (`scripts/levels/target_house.gd`): dom z Kenney Suburban (building-type-h) z wyciętym skrzydłem drzwi,
  przezroczystymi szybami i wnętrzem: salon z aneksem kuchennym, sypialnia za ścianką działową, drzwi wejściowe
  i do sypialni otwierane na E, lampy, 17 mebli do zabrania. Dom losuje się na przedmieściu.


## Ruch uliczny (`scripts/traffic/`)
29 modeli aut (sedan, garbus, kamper, hot rod, food truck, policja, autobus szkolny...) ze skrętnymi kołami jeżdżą
prawym pasem po wygenerowanych ulicach. Liczbę aut ustawia się w Ustawieniach -> **Ruch uliczny**
(Wyłączony / Mały 8 / Średni 14 / Duży 22; liczy się ustawienie hosta).
- **Modele i lakiery** (`npc_cars.gd`): lista aut, ich częstość i paleta 16 kolorów. Auta cywilne losują kolor
  (host wysyła go klientom), taxi i służby mają stałe barwy. Modele generuje `tools/blender/npc_cars.py`
  (projekty aut: `npc_cars_fleet.py`), kolory nakłada `shaders/npc_car.gdshader` - jeden materiał na całą flotę.
- **Silniki** (`engine_sound.gd`): każde auto ma swój typ (V12, V8, boxer, diesel...; kolumna w `NpcCars.CARS`).
  Obroty liczone z prędkości i biegu, głośność z przyspieszenia. Nagrania z ElevenLabs
  (`tools/audio/engine_sfx.sh`, płatne), pętle robi z nich `tools/audio/engine_loops.py`. Zwykłe auta są ciche,
  sportowe głośne, ciężarówki sapią (syk powietrza). Zaparkowane auta mają silnik zgaszony.
- **Gdzie**: auta pojawiają się 35-80 m od graczy, zawsze poza ich wzrokiem. Auto, którego nikt nie widzi
  (poza polem widzenia albo za budynkiem) przez 3 s i które jest dalej niż 90 m, znika i pojawia się nowe
  bliżej któregoś gracza; bliżej niż 22 m auto nigdy nie znika.
- **Pierwszeństwo**: każde skrzyżowanie przydziela przejazd; kolidujące tory (z zapasem na obrys
  skręcającego auta) jadą po kolei - pierwszeństwo ma ten, kto przyjechał wcześniej, a przy równoczesnym
  dojeździe ten z prawej. Auta trzymają odstęp, zwalniają przed zakrętami, stają z zapasem przed linią.
- **Wymijanie**: auto zjeżdża w bok tylko o tyle, ile trzeba (przeszkoda + 0,45 m zapasu),
  nie na cały przeciwny pas. Gdy przeszkoda tylko wystaje na pas (do 1,8 m), odbija w biegu
  bez zatrzymania; gdy wystaje z lewej - do 1 m w prawo, na swoim pasie. Gdy przeszkoda
  zastawia cały pas (zaparkowany van, gracz, rozbite auto - albo auto, które samo za nią stoi),
  staje 5 m wcześniej i po 3 s wymija, jeśli nic nie jedzie z naprzeciwka i przed skrzyżowaniem
  zdąży wrócić na swój pas.
- **Piesi**: kierowca zauważa gracza na swoim torze dopiero po czasie reakcji (0,55-1,9 s, różny dla
  każdego) i hamuje z ograniczoną przyczepnością - wejście tuż przed auto kończy się potrąceniem
  (gracz się przewraca i odlatuje). Stojącego na jezdni gracza (albo zaparkowany van) auto obtrąbi,
  a po kilku sekundach ominie przeciwnym pasem, jeśli nic z naprzeciwka nie jedzie.
- **Fizyka** (`traffic_car.gd`): ciało sztywne, przyczepność opon liczona ręcznie (koło tarcia µ = 0,9).
  Uderzone vanem auto ślizga się, obraca, może wylecieć z drogi; kierowca chwilę stoi, potem wraca
  na pas (w razie potrzeby cofając). Kontakt z jezdnią przez 4 kule w miejscu kół (bez zaczepiania
  o styki podłoża).
- **Sieć**: fizykę i SI liczy host; klienci dostają zdarzenia (pojawienie, zniknięcie, klakson) i 15x/s
  stan wszystkich aut, który interpolują (~0,12 s opóźnienia). Dźwięk silnika tylko dla aut blisko kamery,
  klakson generowany w pamięci.
- Zaparkowane auta stoją na poboczu (nie na pasie) i nie tuż przy skrzyżowaniach.
- **Kradzież** (`car_pick.gd`, `stolen_car.gd`): z wytrychem do aut (albo zestawem z darkwebu) w kieszeni E przy zaparkowanym aucie
  odpala zapadki. Po otwarciu host zamienia `TrafficCar` na `StolenCar` - pojazd dziedziczący po vanie, z miejscami, jazdą bokiem,
  radiem i silnikiem swojego modelu (osiągi: `StolenCar.PERF`). Porzucone dalej niż 170 m od graczy znika. Testy:
  `steal_check.tscn` (cała droga i jazda każdym modelem), `steal_net_check.tscn` (dwa procesy).

## Przechodnie: rozmowy i złość (`scripts/traffic/ped_social.gd`)
- **E przy stojącym przechodniu** (`scripts/player/ped_talk.gd`): stuknięcie = zagadaj, przytrzymanie = koło (zagadaj,
  komplement, pożebraj, obraź, nastrasz, przeproś). Klienta zlecenia da się tylko zagadać (`JobClient.on_talk`).
- **Charakter** (spokojny, nerwus, zadziorny, tchórz, wesoły) losuje się z id według rodzaju (`TEMPER_SHARE`) i widać go
  po kolorze ksywki w dymku (`TEMPER_COLOR`). **Złość** rośnie od szturchnięć, popchnięć i obelg, spada z czasem
  (`ANGER_FADE`) i od przeprosin.
- **Po popchnięciu** (`_react`, gdy wstanie): nawrzuca, dzwoni „na policję” (tylko gada - prawdziwej nie wzywa), ucieka
  albo goni gracza i go popycha (`CHASE`; prędkości `CHASE_SPEED`, szansa na glebę `STRIKE_KNOCK`). Babcia bije laską.
- **Sami z siebie**: komentują niesione rzeczy, bieg, glebę, emotki, klakson i vana jadącego obok; świadkowie reagują
  na popchnięcia; dwóch przechodniów potrafi stanąć i pogadać (`PedLines.MEETS`, `"end": "b_leci"` = kończy się popchnięciem).
- **Teksty**: `scripts/traffic/ped_lines.gd` - `LINES[klucz]` ma kwestie wspólne (`"all"`), dla rodzaju (0-15) i dla charakteru;
  `{item}` to nazwa niesionej rzeczy, `{zl}` kwota. Nowa kwestia = dopisany wiersz.
- Sieć: decyduje host (`host_tick`), reszta dostaje dymki, gesty i dźwięki przez RPC.
- **Rzut rzeczą**: lecąca rzecz (`Grabbable.HIT_FROM`) trafia przechodnia: lekka nim zachwieje i odbija się (`Pedestrian.flinch`, łapie się za brzuch albo głowę),
  ciężka albo szybka go kładzie (`HIT_DOWN`, w głowę łatwiej). Złość idzie na tego, kto rzucił. Niesiony mebel odsuwa ludzi z drogi. Sprawdzian: `throw_check.tscn [-- host|join <port>]`.
- **Rzeczy w rękach**: `SelfiePhone` (influ zawsze, reszta tylko gdy dzwoni), `WalkingCane` (laska babci, a ze złotą głową - pimpa), `Briefcase` (teczka Janusza), `CarrierBag` (reklamówka żula), `ShoppingNet` (siatka z zakupami moherowej: owoce rozsypują się po upadku). Miejsce w dłoni liczy
  `Pedestrian.grip()`, a wymiary głowy i brzucha rodzaju są w `Pedestrian.FIGURE` - nowa postać potrzebuje tam wiersza.
- **Roboty drogowe** (`RoadWorks` w świecie, każde miejsce to `RoadSite`): najwyżej 5 naraz, host losuje je na prostych ulicach z dala od Siedziby i domów ze zlecenia, chętniej po drodze ekipy; po 7-12 minutach
  znikają, gdy nikt nie patrzy, i powstają gdzie indziej. Zastawiony pas (`dziura`, `studzienka`, `pasy`): auta omijają go lewym (`TrafficManager.blocks`). Cała droga (`rura`, `mlot`): auta tam nie skręcają
  (`close_run`, `open_run`), gracz może się przebić. Pachołki, zapory, znaki i agregat to zwykłe `GardenProps`, więc dają się rozjechać i nosić; młody zbiera lekkie z powrotem. Szef i młody to przechodnie nr 17 i 16
  z `works = true`, prowadzi ich `RoadSite` (tylko host), narzędzia, szlugi i piwo trzyma `RoadTool` (u każdego), modele i dziury robi `RoadKit` z `road_hole.gdshader`, dźwięki `RoadSounds`.
  Kwestie są w `road_lines.gd`. Wszystko można wywołać w kodzie: `RoadWorks.open(moduł, kierunek, rodzaj)`.
- `roboty_check.tscn -- auta|ekipa|taran|losy`: objazd i zamknięta droga, praca i rozmowy ekipy, staranowanie i zbieranie, limit miejsc; `roboty_net_check.tscn`: to samo widzą host i gość.
- **Kontrole drogowe** (`TrafficStops` w świecie, każda to `TrafficStop`): najwyżej 3 naraz, w tych samych miejscach i równie rzadko jak roboty, nigdy obok siebie. Radiowóz miga stojąc w połowie na chodniku (miejsce
  bez latarni i kubłów wybiera `TrafficStops.room`), przed nim zatrzymane auto. Gdy ekipa jest bliżej niż 30 m, gliniarz idzie do okna kierowcy i mówi jedną z 11 scenek z `stop_lines.gd` - kierowcy nie słychać, są tylko
  pauzy. Każda kończy się łapówką: kierowca odjeżdża (`TrafficManager.set_off`), gliniarz liczy kasę, wraca i też odjeżdża. Można się wtrącić: gdy gliniarz leży, goni kogoś albo ktoś stuknie zatrzymane auto, kierowca ucieka
  bez płacenia; radiowóz da się ukraść (światła dalej migają), auta z kierowcą w środku nie (`TrafficCar.occupied`). Ruch omija oba auta przez `traffic.blocks`.
- `kontrola_check.tscn -- scena|auta|ucieczka|radiowoz|losy|patrol`: wszystkie scenki, objazd, wtrącanie się i zwykły gliniarz na patrolu; `kontrola_net_check.tscn`: to samo widzą host i gość.
- `traffic_jam_check.tscn`: dwa auta zakleszczone pod kątem na skrzyżowaniu rozjeżdżają się same (jedno cofa).
- `ped_walk_check.tscn`: przewróceni na różnych wysokościach terenu po wstaniu idą dalej (trasę liczymy w rzucie z góry).
- **Mimika** (`PedFace`, `shaders/pedestrian.gdshader`): modele nie mają powiek ani kości twarzy, więc shader domalowuje powiekę w otworze oka (mruganie, przymrużenie, sen), a brwi, usta i szczękę lekko przesuwa.
  Minę wybiera `PedFace` z charakteru przechodnia (`PedSocial.temper_for`), nastroju klienta, tonu kwestii z dymka, gestu, wypitego i tego, czy leży albo śpi; każdy liczy ją u siebie, po sieci nic nie idzie, a dalej niż 16 m
  się nie liczy. Pliki .glb się nie zmieniły: położenie spoczynkowe punktów dopisuje do siatki `PedFace.fit` przy pierwszym użyciu. Kształt oczu mierzy `tools/characters/ped_face.py`; ziomek, boss i diler mają oczy zasłonięte,
  więc tylko ruszają ustami. Test: `tools/preview/mimika_check.tscn`.
- **Miny gości** (`GuestFace`): klub, siłownia, kasyno i postacie w domach (`HouseGuest`) mrugają i mają minę z animacji, którą akurat grają (`GuestFace.CLIPS`), z reakcji na tablicę albo grę obok (`ACTS`) i z kwestii:
  dymek w kasynie sam rusza ustami, a zabawka do pogadania w domu robi to przez `GuestFace.speak`. Zamrożeni i rzeźba w galerii celowo mają nieruchome twarze, śpiący - zamknięte oczy.
- **Nowa postać**: wpis w `Pedestrian.VARIANTS` (udziały `share` razem 1), maski kolorów (`tools/characters/ped_zones.py`, `PedLook`), oczy, brwi i usta (`PedFace.DATA`), teksty w `ped_lines.gd`,
  `client_lines.gd`, `review_writer.gd`, `client_persona.gd` i liczby w `ped_social.gd`, `loot_catalog.gd`, `job_client.gd`. `influ_check.tscn` sprawdza komplet, `influ_net_check.tscn` (dwa procesy) to samo zlecenie przez sieć.
- **Klient pasuje do budynku**: `JobHouse.mission_client` w scenie domu to jedna albo kilka postaci po przecinku (np. klub: `ziomek,kark,boss,diler`), z których gra
  losuje jedną i jej ksywkę (`ClientPersona.cast`). Żul jest klientem tylko przy podejrzanych robotach (magazyn, chłodnia, klub) jako podstawiony właściciel. Pilnuje tego `board_check`.
- **Influ** (nr 11) ma telefon w ręce (`SelfiePhone`) i nagrywa, gdy tylko stanie. W Willi Influencerki jest zawsze klientką (`JobHouse.mission_client`), a w nocy
  właścicielką (`HeistCatalog`). W studiu zastępuje ją karton: `tools/preview/standee_shot.tscn` + `tools/furniture/standee.py`.
- **Mafiozo** (nr 12) nosi fedorę (`Fedora`): osobna siatka, zakłada i farbuje ją `PedLook.dress` (`PedLook.HATS`), spada przy upadku i wraca po wstaniu.
  Naprawa modelu z Meshy (szelki, sygnet): `tools/characters/mafiozo_fix.py`. Po przebudowie modelu trzeba zrobić import, puścić `tools/characters/ped_zones.py mafiozo` i zaimportować jeszcze raz (maski biorą się z wyciągniętej tekstury). Maski kolorów importujemy z `fix_alpha_border=false`, inaczej na szwach robią się kreski.
  Sprawdzian: `mafiozo_check.tscn`.
- **Dziadek** (nr 13), stary mistrz z warsztatu „Zawias i Syn”: jarmułka jest w modelu, a okulary na końcu nosa (`Specs`), pejsy i frędzle (`Dangle`) to osobne siatki, które zakłada `PedLook.dress` (`PedLook.SPECS`). Okulary spadają przy upadku i wracają na nos, śpiący ma je na czole. Pejsy i frędzle bujają się przy ruchu.
  Wszystko, co postać nosi na głowie, dziedziczy po `HeadWear` (`Fedora`, `Specs`): siatka na kości głowy, zgubienie i drzemka są tam, a klasa pochodna tylko buduje kształt.
  Naprawa modelu z Meshy (błyszczące czernie, różowe i białe plamy na marynarce): `tools/characters/dziadek_fix.py`, potem import, `ped_zones.py dziadek` i jeszcze raz import. Sprawdzian: `dziadek_check.tscn`.
- **Diler** (nr 14), cwaniaczek z trzema telefonami i długiem u Łysego: kaptur zasłania oczy, ale pod nim jest normalna twarz (widać ją, gdy leży). Naprawa modelu z Meshy
  (dłonie, łańcuch, oczy): `tools/characters/diler_fix.py`, potem import, `ped_zones.py diler` i jeszcze raz import. Sprawdziany: `postac_check.tscn -- kto=diler` (teksty, tablice,
  klient zlecenia), `ulica_check.tscn -- kto=diler` (chodnik, ławka, upadek). Oba nadają się do każdej następnej postaci.
- **Drogowcy** (nr 16 `robotnik` - rudy, od brudnej roboty, i nr 17 `brygadzista` - jego gruby szef z wąsem): tylko przechodnie, nigdy klienci ani opinie (`client_share` 0). Skóra zawsze biała, od bladej
  po opaloną; losują się kask, kamizelka, koszulka/koszula, spodnie, buty i włosy (u szefa razem z wąsem i brwiami). Gdy się spotkają, mają własne rozmowy. Modele z Meshy poprawiają
  `tools/characters/robotnik_fix.py` i `brygadzista_fix.py`, maski kolorów liczy `ped_zones.py robotnik brygadzista`.
- **Kamerdyner** (nr 18, „Mortimer”), pozszywany służący z nawiedzonego dworu: klient tylko w `stary_dwor.tscn` (`mission_client`), poza tym nie ma go nigdzie (`share` i `client_share` 0, a `"rare"` znaczy,
  że jego pozy do wstawania liczą się dopiero, gdy jest potrzebny). `Butler` (`scripts/traffic/butler.gd`) to, co widać u każdego: drgająca głowa, iskry z blaszki na czole, nierówne mruganie, drzemka na stojąco i odpadająca lewa dłoń
  (siatka wycięta z modelu). `ButlerAct` (`scripts/jobs/butler_act.gd`, tylko host) decyduje kiedy: ukłon na powitanie, krzyk na widok ducha, prąd po seansie, ból głowy przy organach, zwarcie po obudzeniu prababci.
  `Haunting` woła go przez grupę `"butler"`. Animacje grane raz, a nie w pętli: `Pedestrian.ONCE`. Model z Meshy poprawia `tools/characters/kamerdyner_fix.py` (podbródek był przypięty do szyi),
  dźwięki robi `tools/audio/butler_sounds.py`. Sprawdziany: `kamerdyner_check.tscn -- <ziarno> [1|2]` i `kamerdyner_net_check.tscn` (dwa procesy).
- **Pimp** (nr 19, „Silky”): menadżer gwiazd, którym rządzą jego gwiazdy. Klient tylko w klubie nocnym (`klub.tscn`, `mission_client`: nazwa wpisana kilka razy trafia się częściej - on w połowie przypadków), na ulicy rzadko
  i tylko w dzielnicy handlowej (`PedestrianManager.DISTRICT_TASTE`), chodzi też po salonie kasyna (`CasinoDecor.WALKERS`). Kapelusz to `PimpHat` (filc w kolorze strefy HAT, opaska - BOTTOM), laska to `WalkingCane`
  w stylu `"gold"`. Model z Meshy miał zepsuty szkielet: `tools/characters/pimp_fix.py` naprawia go, przenosi ruchy od innych postaci, czyści cętki i dokłada złoto; maski liczy `ped_zones.py pimp`. Sprawdzian: `postac_check.tscn -- kto=pimp`.
- **Moherowa** (nr 20): wścibska sąsiadka w berecie, z siatką i zeszytem. Na ulicy to osobna postać (głównie przedmieścia) i nie zabiera miejsca babci z laską (stąd `share` 0.068 u tamtej).
  Gdzie gra potrzebuje „babci” - zlecenie, zdjęcie w opinii, gość w domu, telefon, włamanie, kasyno - losuje się jedna z dwóch (`Pedestrian.GRANNIES`, `Pedestrian.granny(ziarno)`; gościem w domu
  jest ta, która nie jest klientką: `HouseGuest.granny`). Zleceń z babcią nie przybyło. Model poprawia `tools/characters/moherowa_fix.py`. Sprawdziany: `postac_check.tscn -- kto=moherowa`, `dzielnice_check.tscn`.
- **Profesor** (nr 21): emerytowany wykładowca w swetrze i pod krawatem, poprawia wszystkim błędy. Chodzi po przedmieściach i śródmieściu, a zamawia tam, gdzie klienta losuje się z ulicy
  (`client_share`), oraz w „Modern Art” (`galeria.tscn`) i „Fourth Floor, No Elevator” (`czwarte.tscn`). Model poprawia `tools/characters/profesor_fix.py`. Sprawdzian: `postac_check.tscn -- kto=profesor`.
- **Listonosz** (nr 22): w mundurze i z torbą na listy, chodzi po przedmieściach od skrzynki do skrzynki (`PedMail`): staje, wyjmuje list i wrzuca go do środka, a na rogach skręca
  tam, gdzie poczta jeszcze nie doszła. Wybitą skrzynkę komentuje, przewrócony rozsypuje listy, w nocy nie pracuje. Jest na służbie, więc nigdy nie zamawia przeprowadzki.
  Torbę i poprawki modelu robi `tools/characters/listonosz_fix.py`. Sprawdziany: `poczta_check.tscn`, `ulica_check.tscn` i `postac_check.tscn -- kto=listonosz`.
- **Gliniarz** (nr 23): tylko przechodzień, nigdy klient. Czapka (`CopCap`) i pilotki (`Aviators`) spadają przy upadku, pałka (`PedCop`) wisi w kółku przy pasie albo jest w ręce. Stojąc, trzyma się za pas i klepie pałką o dłoń.
  Co trzeci (`WITH_DONUT`, zależnie od numeru pieszego, więc u wszystkich tak samo) chodzi z pączkiem, a niektórzy jeszcze z kawą: je kęs po kęsie i wyciąga następnego, przy mandacie trzyma go w zębach,
  a przewrócony gubi go na dobre i ma o to pretensje.
  Czepia się ekipy o byle co (`PedSocial._nitpick`): zignorowany wystawia mandat 25 zł, za 10 zł (opcja „Daj w łapę” w kole rozmowy) daje spokój na 5 minut, przeprosiny pomagają czasem, żebranie kończy się mandatem.
  Po obeldze nie dyskutuje: od razu goni z pałką i powala (`PedSocial._arrest`). Model i maski robi `tools/characters/gliniarz_fix.py`. Sprawdziany: `kontrola_check.tscn -- patrol`, `ulica_check.tscn` i `postac_check.tscn -- kto=gliniarz`.
- **Kto w jakiej dzielnicy**: `PedestrianManager.DISTRICT_TASTE` - mnożnik dla każdej postaci w przemysłowej, na przedmieściach i w śródmieściu. Zero znaczy, że tam się nie pojawia i zawraca na granicy
  (influ, turysta, babcia, nerd i dziadek w przemysłowej). Drogowców najwięcej jest w przemysłowej, najmniej w śródmieściu. Sprawdzian: `dzielnice_check.tscn`.
- **Żul** (nr 15), wiecznie wczorajszy: mieszka na ulicy (`client_share` 0, więc zamawia przeprowadzkę tylko tam, gdzie wpisał go dom; `Pedestrian.housed` pomija go też w klubie i kapsułach) i chętnie
  siada na ławkach (`"bench"`). `PedDrunk` (`scripts/traffic/ped_drunk.gd`): idzie zygzakiem, chwieje się, co minutę-dwie sam się przewraca, a szturchnięty czasem się kładzie.
  Język plącze mu `ClientLines.slur` (zdwojone głoski, słowa zaczynane od nowa, czkawka) - także w kwestiach wspólnych. `CarrierBag` to jego reklamówka: `Briefcase` z inną siatką,
  który się buja, a przy upadku gubi puszki. Nic się od niego nie wyżebra (`PedSocial._coins`), za to sam zaczepia (`"beg"`), a w kole rozmowy ma dodatkowe „Daj 5 zł” (`PedSocial._give`).
  Naprawa modelu z Meshy (niebieska plama na czole, buty, sznurek, rękawiczki): `tools/characters/zul_fix.py`, potem import, `ped_zones.py zul` i jeszcze raz import.
  Sprawdziany: `postac_check.tscn -- kto=zul`, `ulica_check.tscn -- kto=zul` (we dwóch: `-- host <port>` i `-- join <port>`).

## Nocne włamania (`scripts/heists/`)
Zlecenia z darkwebu. Dom, domownik, zamówiona rzecz i czas są w `heist_catalog.gd`, przebieg liczy host w `heist_session.gd`.
- **Świt** (`Night.dawn`): zegar rusza przy pierwszym wejściu do domu. Czas to `"night"` domu razy `CREW_TIME` (mniejsza ekipa ma
  więcej). Pod koniec niebo jaśnieje i sen jest lżejszy, o świcie domownik wstaje, a po chwili sąsiedzi dzwonią na policję.
- **Hałas**: domownika budzą uderzenia według masy (`Grabbable._integrate_forces`); gotówka prawie nie hałasuje.
- **Głos graczy** (`HeistSession.voice`) to też hałas: szeptu nikt nie słyszy, zwykła rozmowa przy łóżku budzi po kilkunastu sekundach lub dłużej,
  krzyk po 2-3 s, a szukający domownik idzie do głosu. Ściany i odległość tłumią tak jak inne dźwięki, w zamkniętym busie można gadać do woli.
  Liczy się tylko to, co idzie do ekipy (wyciszony, wyłączony i grający solo nie hałasują). Balans: `TALK`, `TALK_GROWS`, `TALK_MAX`, `WHISPER`.
- **Ulica** (`heist_street.gd`): przechodzień, który widzi kominiarkę, dłubanie przy zamku albo wynoszone meble, najpierw zerka („?”),
  potem przystaje, a na końcu dzwoni („!”, 8 s do policji). Pomaga zniknięcie z oczu, wymówka z koła [E], stówka na lody albo popchnięcie.
- **HUD** (`ui/hud_heist.gd`): czujność domownika, zegar do świtu i świadek pod kompasem; dom ma ikonę włamywacza.
- Nowy domownik: wariant w `heist_catalog.gd` i kołdra na miarę (`tools/preview/heist_measure.tscn`, potem
  `python3 tools/furniture/heist.py koldra_<postać>` z katalogu projektu).
- Sprawdziany: `heist_check.tscn` i `heist_night_check.tscn` (`-- tesciowa|babcia|rozwod|willa`), `heist_net_check.tscn` (`-- host|join <port>`).

## Wydajność
- Ustawienia → **Limit klatek** (30/60/90/120/144/bez limitu, domyślnie 60). **F3** w grze: licznik FPS,
  liczba rysowanych obiektów, wywołań rysowania i trójkątów.
  Dwie ostatnie linie (`SpeedMeter`) mówią, czy zwolnił sam komputer: prędkość procesora wobec najlepszej na nim, a przy karcie NVIDII jej
  zegar, temperatura, pamięć zajęta przez wszystkie programy i powód zwolnienia. Gdy karta ma 400 z 2100 MHz, gra nie ma z tym nic wspólnego.
  **F2 przy włączonym F3** (`SpeedReport`): ok. pół minuty pomiarów w miejscu, w którym się stoi. Wyłącza po kolei cienie, światła, miasto, meble itd. i mierzy,
  ile karta oddaje; dzieli krok fizyki na gałęzie sceny; wypisuje, co się rusza przy lampach i ile karty zabierają inne programy (Windows).
  Wynik trafia do schowka i do `user://speed_report.txt`. Tym zaczynaj szukanie spadków: liczby z cudzego komputera mówią mało.
- Cel: 60 FPS w 1080p na laptopie z i5 12. gen. i RTX 3050. `DynamicResolution` mierzy czas karty i zmienia rozdzielczość 3D w 5 stopniach
  (w dół od razu, w górę po 6 s zapasu). **Jakość grafiki** (Ustawienia): Automatyczna schodzi z efektów, gdy to nie wystarcza.
- **Shader z `TIME` w `vertex()` = obiekt ruchomy**: każda lampa z cieniem w pobliżu rysuje wtedy mapę cieni od nowa co klatkę. Wnętrza mają
  dlatego `building_still.gdshader`, auta migają w `fragment()`, a lampy nie widzą miasta (`RenderTuning.CITY_LAYER`).
- **Rzeczy, które się ruszają** (postacie, auta, rzeczy w rękach i na pace), same nie rzucają cienia - robi to ich niewidoczna kopia
  na osobnej warstwie (`LampGate.split`, wołane z `LampGate.mark` / `mark_car`). Lampa widzi tę warstwę tylko wtedy, gdy jest jedną z dwóch
  najjaśniejszych przy tej postaci. Nowa postać albo nowe auto: na końcu budowy zawołać `mark` / `mark_car`.
  Postać na innym piętrze liczy się tylko wtedy, gdy kamera naprawdę ją widzi (`LampGate.STOREY`): w kasynie krupierzy z parteru odświeżali
  lampy w salonie nad nimi. Wynik promieni postać-lampa jest pamiętany, dopóki postać stoi (`_sees`).
- **Ulica, gdy gracze są w budynku**: niewidoczny przechodzień liczy się co trzeci krok fizyki (`Pedestrian.paced_tick`), a wymiana bliskich
  przechodniów i aut na nowych stoi, dopóki wszyscy są pod dachem (`TrafficManager.all_inside`).
- **Prace okresowe ruchu ulicznego** mają osobne kroki fizyki (`TrafficManager._physics_process`): przeszkody, parkowanie i nowe auta nigdy
  w jednym, widoczność po jednym-dwóch autach na krok, a kierowcy czekają na swoją kolej (`may_think`). Nowa praca: dopisać ją do tej kolejki.
- **Cienie domów ze zleceń**: skorupa, zabudowa i rekwizyty (`StaticProp`) dają jedną wspólną bryłę cienia na piętro (`RenderTuning.weld_shades`),
  bo każda lampa rysuje je sześć razy. Rekwizyt, który ma się ruszać albo znikać, nie może być `StaticProp`: jego cień zostałby na miejscu.
- **Urządzenia w domach** (koty, zegary, roboty): `CalmShadows` sam znajduje siatki, które się ruszają, i przesuwa ich cień dopiero po 2 cm.
  Bez tego kot, który tylko oddycha, odświeżał co klatkę cienie wszystkich lamp w okolicy.
- **Meble muszą zasypiać**: `Grabbable._doze` usypia od razu całą grupę rzeczy stojących przy sobie. Chwiejący się puchar trzymał na nogach
  pół sypialni, a to kosztuje fizykę, cienie i sieć. Sprawdzian: po paru sekundach w nowym domu nic nie powinno mieć `sleeping == false`.
- **Warstwy i kształty kolizji ustawiaj tylko przy zmianie.** `collision_layer`, `collision_mask`, wymiar albo położenie kształtu ustawione co klatkę
  (nawet na to samo) każą silnikowi obudzić wszystkie rzeczy w pobliżu. Każdy gracz i klient budził tak meble dookoła siebie. Uwaga na `!=`:
  `1.8` ze skryptu to nie to samo co `1.8` oddane przez silnik, więc liczby porównuj przez `is_equal_approx`.
- **Za mgłą nic się nie liczy**: auta z ruchu znikają tuż za nią (`TrafficManager.VIS_FAR`), piesi już przy 140 m, a auta na estakadzie śpią i wracają dokładnie
  tam, gdzie by dojechały (`HighwayTraffic`, test `highway_check.tscn`). Nowa ozdoba, która rusza się co klatkę, też ma spać dalej niż `CityView.FAR`.
- **Gość tylko naśladuje hosta**: rzeczy i auta mają u niego `collision_mask = 0` (same niczego nie szukają; gracze i ragdolle wpadają na nie przez swoją maskę).
  Nowe ciało sterowane z sieci też ma tak mieć. Pomiar obu stron w tym samym zleceniu: `guest_perf.tscn -- host|join <port>`.
- **Wielka strefa `Area3D` z maską rzeczy jest droga**: silnik co krok przykłada do niej każdą bryłę każdej ruszającej się rzeczy (mebel ma ich kilkanaście), nawet
  z `monitoring = false`. Strefa dostawy działa więc tylko w domach docelowych (`JobHouse.take_deliveries`), a pakę auta sprawdza `Van.is_in_cargo`.
- **Nieruchome siatki Siedziby** skleja po materiale `RenderTuning.join` (oryginały zostają ukryte). Co się rusza albo zmienia wygląd, a nie jest
  drzwiami, sprzętem z `GearRack`, minigrą itp. (`hq_level.gd` `_moves`), musi dostać `set_meta("moves", true)` - inaczej na ekranie stanie w miejscu.
- **Jezdnie** to jedna siatka na kwadrat (`RenderTuning.weld`), a drzewa dalej niż 180 m to zdjęcia (`CityEdge.tree_photo`). Nowy gatunek
  drzewa: pole w atlasie (`tree_impostors.tscn`, `far_trees.py`) i wpis w `CityEdge.PHOTOS`; bez niego z daleka zostaje model.
- **Rzecz, która leży**, wysyła pozycję raz na sekundę, a nie 30 razy (`Grabbable._pace`). Pełna kolejka Steama (512 KB) to ok. 2 s
  opóźnienia wszystkiego, więc nic nie może nadawać bez przerwy „na zapas”. Na Steamie `unreliable_ordered` działa jak `reliable`.
- **Nic nowego na karcie w trakcie gry**: `Shape3D.get_debug_mesh()`, `surface_get_arrays()` i `get_image()` zakładają albo czytają bufory karty. Przy zapchanej
  pamięci jedno takie wywołanie zatrzymywało grę na 25 ms przy każdym nowym aucie. Wymiary kolizji daje `WorldGenerator.shape_box`.
- **Rzeczy na kupce** usypia razem `Grabbable._doze` (grupa `THINGS`, także sprzęt i piłki), a na pace bus (`Van._parked`). Auto i to, co leży
  tuż przy nim, zasypia w tej samej chwili (`Grabbable.doze_with`), inaczej budzą się nawzajem bez końca. Jedna drżąca budzi lampy w całej Siedzibie (40 zamiast 80 FPS). F2 wypisuje, co nie śpi i dlaczego (`not asleep`).
- **Słownik z typem węzła** (`Dictionary[Grabbable, ...]`) nie wykreśli przez `erase()` usuniętego już węzła, tylko zgłosi błąd. Wykreślać w `_exit_tree`.
- **Pamięć karty**: obrazek do 3D importuj jako VRAM Compressed z High Quality i mipmapami (normalna: Normal Map = Enable). Arkusz 4096 x 4096
  bez kompresji to 64 MB, a cała gra ma się zmieścić na karcie 4 GB razem z edytorem. Bufor sond odbić jest na 10 (`reflection_count`, gra używa 9; domyślne
  64 zabierało 480 MB). Pilnuje tego `vram_check.tscn`.
  Obrazki menu i komputera (`assets/ui/…`) też mają VRAM Compressed z High Quality: nieściśnięte brały cztery razy więcej. Kasyno oddaje obrazki wnętrza,
  gdy kamera jest dalej niż 100 m (`RoomTextures`), a po wczytywaniu karta zakłada bufory obrazu od nowa (`DynamicResolution.renew`), żeby nie zostały w RAM-ie.
- Lampy i sklejanie działają tylko z obrazem; test bez okna włącza je zmienną `CIENIE=1`.
- Pomiar: `perf_check.tscn` (CPU na klatkę i ile zabiera każda część gry; z `rysowanie` liczba rysowań).
- Miasto rysowane w kwadratach 72 x 72 m (panorama 150 x 150 m), więc kwadraty poza kadrem i poza warstwami
  cienia są pomijane, a dalekie kwadraty używają automatycznych LOD-ów z importu. Drobiazgi (ławki, hydranty,
  auta, kontenery, latarnie...) płynnie znikają za 90-190 m (dithering, już we mgle); budynki nigdy.
  Meble do noszenia nie są tym objęte.
- `scripts/core/render_tuning.gd`: słońce z 2 warstwami cienia do 80 m i bez drobiazgów z wnętrz budynków
  (warstwa renderowania 2 - dach i tak je zasłania); lampy wygaszają się z odległości. Lampy w domach: `tune_house_lamp` (cienie), `add_room_light` (światło otoczenia bez nieba), `add_shade_glow` (abażur).
- Różnorodność zabudowy: `_pick_model` wybiera model, który najlepiej wypełnia działkę, i omija modele oraz kolor
  ścian ostatnich sąsiadów z pierzei. Śródmieście stoi równo, ściana w ścianę; domy mają losowe cofnięcie,
  przesunięcie i lekki obrót. Część działek zostaje pusta (ogród / parking / plac), przed cofniętymi domami
  czasem rośnie żywopłot.
- Kamera zza auta (V) nie wchodzi w budynki: kula sprawdza drogę od auta do kamery, a kamera staje tuż przed
  przeszkodą (przybliża się od razu, oddala płynnie).

### Krawędź miasta (`scripts/levels/city_edge.gd`)
Każdy odcinek obwodu zależy od dzielnicy, która do niego dochodzi (odcinki min. 4 moduły):
- przemysł -> **port**: nabrzeże z pachołkami i żółtą krawędzią, kontenery, suwnice nad wodą, statek z kontenerami
  przy dłuższych odcinkach, woda (shader `shaders/water.gdshader`), daleki brzeg ze wzgórzami;
- śródmieście -> **obwodnica**: estakada z ekranami akustycznymi, barierami i filarami, ruch aut
  (`highway_traffic.gd`), pod nią parkingi, zieleń i billboardy; na końcach odcinka łagodnie odbija od miasta
  (albo jedzie dalej prosto, gdy kończy się przy narożniku) i znika w tunelu we wzgórzu (albo we mgle);
- przedmieście -> **wzgórza**: na przemian krótkie ciągi domów jednorodzinnych z ogrodami za domem (płot, drzewa,
  szopa / grządka / suszarka), ogródków działkowych i łąk, za nimi pas gęstszego lasu i zalesione wzgórza.
  Dom stoi tylko przy ulicy (nigdy w szczerym polu); przy drogach leśnych za zaporą 1-3 domki na podmurówce
  z dojściem od drogi (tylko na łagodnym zboczu).
Część wylotów ulic jest zamknięta (zapora, pachołki, tablica) i prowadzi dalej jako droga leśna / asfalt pod
estakadą / brama portu, a jeden albo dwa przy wzgórzach kończą się zakratowanym tunelem w górze (`_plan_tunnels`, `_mountain`). Teren to jedna siatka z kolorami wierzchołków (dolina zamknięta pasmem gór),
las daleko to MultiMesh zdjęć drzew bez cieni. Statyczne bryły (krawędź, płoty, place) trafiają do
zbiorczych siatek - jedna na kwadrat 72 m (`WorldGenerator._merge_box`).
- Estakada to jedna ciągła bryła wyciągnięta wzdłuż trasy (bez szczelin), jedna na każdy odcinek obwodnicy (min. 8 modułów):
  narożnik miasta objeżdża łukiem okręgu R 52 m (filary tylko poza ulicami), na końcach odbija o 28° łukiem
  R ~185 m; teren przed portalem tunelu jest podcięty (wykop), więc jezdnia dochodzi równo do portalu.
  Gdy trasy dwóch odcinków zeszłyby się bliżej niż 20 m, łączą się w jedną (`_join_decks`), a trasa dookoła całego miasta
  zamyka się w pętlę. Ekran akustyczny na końcach opada do bariery (`SCREEN_TAPER`).
- Wysokość za miastem: `_height` to wzór, z którego raz powstaje siatka terenu, a `_surface` to wysokość narysowanej siatki.
  Wszystko, co stoi na terenie, bierze `_surface` - inaczej tonie albo wisi. Drogi za zaporą to wstęgi na siatce (`_ribbon`).
- **Las** (`_forest_density`, `_build_forest`): gęstość 0..1 z szumu (`_stands`), więc rośnie skupiskami z polanami, gęściej za ogrodami
  i pasem za estakadą. Trzy pasy (`FOREST_BELTS`): do 52 m prawdziwe drzewa z podszytem i krzewami na skraju, dalej kartki, coraz rzadsze
  i większe. Iglaste wyżej, liściaste w dolinach (`_conifer`). Ta sama gęstość barwi ściółkę.
- **Punkty orientacyjne** (`_plan_landmarks`): na każdej stronie świata co innego - latarnia morska na cyplu nad portem, turbiny za estakadą,
  na wzgórzach wiatrak, góralska wioska albo gospodarstwo z polem. Stoją na przedłużeniu ulic, na wyrównanym wzniesieniu, z polaną od strony miasta.
  Śmigła obraca `_Rotor`; piasty w `HUBS` muszą zgadzać się z `tools/decor/rim.py`.
- **Granica mapy** (`build_rim`, na samym końcu budowy): obchód obwodu co 25 cm, na wolnych kawałkach staje zapora pasująca do miejsca:
  płotek z furtką przy domach, siatka i betonowe bariery pod estakadą, żerdzie z krzewami i głazami na łące, próg z głazów w rzece.
  Niewidzialna ściana (`WorldGenerator._build_bounds`) jest 30 cm za nią. Trawa 3D rośnie jeszcze dwa moduły dalej (`CityGrass.RIM`).
  Losowanie jest osobne, więc zmiany na krawędzi nie przestawiają miasta z tego samego ziarna.
- Test: `edge_check.tscn -- 1-25` (estakady, drogi, zapory na granicy, punkty orientacyjne; bez okna), zdjęcia: `edge_view.tscn -- <katalog> <ziarno>`.
  Las, filary i dodatki za miastem omijają się nawzajem (siatka zajętości 3 m).
- Domy jednorodzinne: ścieżka z płyt do drzwi i podjazd do bramy garażowej - położenie drzwi i bramy
  z `BuildingCatalog` (`open`), czasem auto na podjeździe. Port: kontenerowiec (`tools/decor/ships.py`) przy nabrzeżu,
  statki na redzie, holownik i boje. Parkingi: rzędy miejsc w śródmieściu i pod estakadą, auta na podjazdach
  przed niektórymi domami (bez pojedynczych aut na skwerach).

### Kształt kolizji i przejścia przez drzwi
- Kolizja mebla to do 18 wypukłych brył z `assets/models/ksztalty.res` (`ItemShapes`). Nowy / zmieniony model:
  `shapes_export.tscn` -> `tools/furniture/shapes.py` -> `routes_export.tscn` -> `tools/furniture/doors.py` -> `shapes_pack.tscn`.
  Model bez wpisu dostaje zwykłe pudło. Podgląd: `tools/preview/hitbox_view.tscn`.
- `tools/preview/carry_check.tscn -- <dom>` szuka drogi dla każdego dużego mebla od jego miejsca na ulicę.
- Lekkie rekwizyty (`PROPS` w `tools/buildings/walkin.py`: kartonowe postacie, sztalugi) trafiają do osobnego ciała `Rekwizyty`: zatrzymują ludzi, a nie niesione meble.
- Wysiadanie z pojazdu (`Player._exit_spot`) wybiera miejsce, między którym a fotelem nie ma ściany, a gdy wszystko zastawione - dach. Test: `exit_check`.
- Klient i domownik obchodzą stojącego na trasie gracza (`NavWalker._around_player`) tą stroną, po której jest miejsce, a przy uniku nie wchodzą w ścianę. Test: `client_way_check`.
- Płaskie rzeczy (obrazy, laptopy) po locie wracają na swoją stronę ściany (`Grabbable._stay_this_side`) i mają większą bezwładność, żeby nie drżały w podłodze.
- Drzwi pokojowe otwierają się od gracza (w obie strony), więc skrzydło zawsze da się odchylić z drogi.
