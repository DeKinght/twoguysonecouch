"""Buduje wszystkie budynki tła miasta.

Użycie (z katalogu projektu, zwykły Python z numpy i Pillow - Blender niepotrzebny):
    python tools/buildings/build.py [nazwa ...]     # bez nazw: wszystkie + katalog + atlas szyldów
    python tools/buildings/build.py --katalog       # sam katalog (np. po zmianie kolizji), modele zostają
Wynik: assets/models/buildings/<nazwa>.glb, signs.webp, scripts/levels/building_catalog.gd
Podgląd: tools/preview/building_preview.tscn, miasto: tools/preview/city_preview.tscn
"""
import os
import sys
from multiprocessing import Pool

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import backs
import cars
import houses
import industry
import shed
import town

OUT = "assets/models/buildings"
CAT = "scripts/levels/building_catalog.gd"
HEAD = '''class_name BuildingCatalog
extends RefCounted
## PLIK GENEROWANY przez tools/buildings/build.py - nie poprawiaj ręcznie.
##
## Budynki tła (domy, śródmieście, zakłady). Modele są w metrach (skala 1), front = -Z.
##  kind  - "sub" / "com" / "ind" (dzielnica), "shed" / "gate" / "stack" (dodatki),
##  foot  - obrys do ustawiania na działce [x0, x1, z0, z1], h - wysokość,
##  open  - drzwi i bramy od frontu [środek x, szerokość, brama?, z, wysokość],
##  col   - prostopadłościany kolizji [x0, x1, y0, y1, z0, z1],
##  roof  - kolizja dachu: pudełka [x0, x1, y0, y1, z0, z1] i bryły wypukłe [x, y, z, x, y, z, ...] (RoofShapes),
##  walls / roofs - dozwolone kolory ścian i dachu (indeksy palet w shaders/building.gdshader),
##  cars  - auta na parkingu [model, lakier, x, y, z, obrót, pod dachem?] (GarageCars).

const DIR: String = "res://assets/models/buildings/"
const DATA: Dictionary = {
'''


MODS = (houses, town, industry, shed)


def one(job):
    """Jeden budynek (w osobnym procesie): plik GLB, opis i wiersz katalogu."""
    name, build, meta = MODS[job[0]].MODELS[job[1]]
    write = len(job) < 3
    g = build(name)
    g.style = {"sub": "sub", "com": "com", "ind": "ind"}.get(meta["kind"])
    g.finish()
    backs.close(g)
    if write:
        g.write(f"{OUT}/{name}.glb")
    b, d = len(g.tri["b"]) // 3, len(g.tri["d"]) // 3
    f = [round(float(v), 3) for v in g.foot]
    gd = lambda v: str(v).replace("True", "true").replace("False", "false")
    roof = g.roof()        # przed `col`: ściany z attyką kończą się na dachu
    col = [[round(float(q), 2) for q in c] for c in g.col]
    op = [[float(o[0]), float(o[1]), o[2], float(o[3]), float(o[4])] for o in g.open]
    parked = ',\n\t\t"cars": ' + gd(g.cars).replace("'", '"') if g.cars else ""
    return (f"{meta['kind']:5} {name:24} {f[1] - f[0]:5.1f} x {f[3] - f[2]:5.1f} x {g.h:5.1f} m  trójkąty {b:6} + {d:5}",
            f'\t"{name}": {{"kind": "{meta["kind"]}", "foot": {f}, "h": {round(g.h, 2)}, "open": {gd(op)},\n'
            f'\t\t"col": {col},\n\t\t"roof": {roof},\n\t\t"walls": {meta["walls"]}, "roofs": {meta["roofs"]}{parked}}},\n', b + d)


def main():
    os.makedirs(OUT, exist_ok=True)
    bare = "--katalog" in sys.argv
    only = set(sys.argv[1:]) - {"--katalog"}
    jobs = [(m, k, "bez modelu")[:3 if bare else 2] for m, mod in enumerate(MODS) for k, (name, _, _) in enumerate(mod.MODELS) if not only or name in only]
    with Pool(min(6, os.cpu_count() or 1)) as pool:
        done = pool.map(one, jobs, chunksize=1)
    rows = [r for _, r, _ in done]
    for text, _, _ in done:
        print(text)
    total = sum(t for _, _, t in done)
    if not only:
        if not bare:
            import labels
            import signs
            labels.make(f"{OUT}/labels.png")
            signs.make(f"{OUT}/signs.webp")
            cars.write(f"{OUT}/auta.glb")
        with open(CAT, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(HEAD + "".join(rows) + "}\n")
    print("razem", len(rows), "modeli,", total, "trójkątów")


if __name__ == "__main__":
    main()
