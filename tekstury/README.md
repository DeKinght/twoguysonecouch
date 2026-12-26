# Tekstury do gry

Wszystkie obrazy, które warto wygenerować albo namalować, z gotowymi promptami.

| Plik | Co zawiera | Ile |
|---|---|---|
| `01_miasto.md` | Budynki, ulice, drzewa, witryny, billboardy, szyldy | 64 |
| `02_zlecenia.md` | Podłogi, ściany, materiały mebli oraz tabliczki i kartki w domach klientów | 285 |
| `03_nowe.md` | Futro mamuta, szynki, lód, kartony, opony, druki z magazynu, plakaty, tabliczki Siedziby, obrazy, dywany, łupy, sprzęt do włamań, mikroapartamenty, startup, galeria, klub, siłownia, willa, dom pogrzebowy, dwór, zoologiczny, rozwód, babcia, teściowa, złomowisko, fabryka, klatki schodowe | 405 |

**Od czego zacząć:** `03_nowe.md` grupa A (8 sztuk), potem `02_zlecenia.md` grupa A i `01_miasto.md` grupa B.

**Jak wgrać:** zapisz obraz pod podaną nazwą w `nowe_assety/gemini/`. Potem uruchom skrypt podany przy grupie albo daj mi znać.
Na Windowsie `tools/textures/gemini.bat` sam kopiuje kolejne prompty i układa pobrane obrazy (`gemini.bat 3A` = tylko grupa A z pliku 03).

**Już zrobione (9):** `dach_dachowka`, `dach_gont`, `dach_papa`, `sciana_beton`, `sciana_blacha`, `sciana_cegla`, `sciana_deski`, `sciana_kamien`, `sciana_tynk`, czyli cała grupa A z pliku 01.

Niczego nie trzeba robić od razu: każdy obraz ma już w grze wersję rysowaną kodem (albo sam kolor w grupie 03/A).

**Nie ma tu** (celowo): oklein busa (rysunek musi dokładnie pasować do rozkroju karoserii), ikon sprzętu (to zdjęcia modeli z gry),
postaci, logo firmy oraz ścian i plakatów budynku Siedziby, które mają już gotowe malowane tekstury.

Nowa rzecz w grze, która potrzebuje obrazu = nowy wpis w `03_nowe.md`.
