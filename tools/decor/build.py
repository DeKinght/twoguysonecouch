"""Buduje wszystkie dekoracje miasta.

Użycie (z katalogu projektu): python tools/decor/build.py [nazwa ...]   # bez nazw: wszystko + katalog + atlas
Wynik: assets/models/decor/<nazwa>.glb, decor_signs.png, scripts/levels/city_decor_catalog.gd
Podgląd: tools/preview/building_preview.tscn -- <katalog> decor
"""
import os
import sys
from multiprocessing import Pool

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402,F401  (dokłada tools/buildings do ścieżki)
import backs  # noqa: E402
import details  # noqa: E402
import garden  # noqa: E402
import plants  # noqa: E402
import port  # noqa: E402
import rim  # noqa: E402
import river  # noqa: E402
import roads  # noqa: E402
import ships  # noqa: E402
import sport  # noqa: E402
import street  # noqa: E402
import yard  # noqa: E402

OUT = "assets/models/decor"
CAT = "scripts/levels/city_decor_catalog.gd"
HEAD = '''class_name CityDecorCatalog
extends RefCounted
## PLIK GENEROWANY przez tools/decor/build.py - nie poprawiaj ręcznie.
##
## Dekoracje miasta (zieleń, ulica, ogrody, place). Modele w metrach (skala 1), przód = +Z.
##  kind - "knock" (auto wybija, da się podnieść), "hard" (stoi na stałe), "flat" (bez kolizji),
##         "tree" / "young" / "bush" / "grass" / "rock" / "lamp",
##  box  - cała siatka, hit - kolizja [x0, x1, y0, y1, z0, z1], mass [kg], label - nazwa w grze.

const DIR: String = "res://assets/models/decor/"
## Wspólny materiał z budynkami (slot materiału w UV.x siatki).
const MATERIAL := preload("res://assets/models/buildings/building_material.tres")
## Rośliny: to samo z liśćmi wycinanymi z atlasu (tools/decor/leaves.py).
const LEAF_MATERIAL := preload("res://assets/models/decor/leaf_material.tres")
## Kafle ulic: asfalt, pasy i krawężniki (shaders/road.gdshader).
const ROAD_MATERIAL := preload("res://assets/models/decor/road_material.tres")
const DATA: Dictionary = {
'''
TAIL = '''}


static func path(name: String) -> String:
	return DIR + name + ".glb"


static func material(model: String) -> ShaderMaterial:
	var d: Dictionary = info(model)
	return ROAD_MATERIAL if d.has("road") else (LEAF_MATERIAL if d.has("leafy") else MATERIAL)


## Czy materiał bierze kolory z look() (INSTANCE_CUSTOM).
static func owns(mat: Material) -> bool:
	return mat == MATERIAL or mat == LEAF_MATERIAL


static func info(model: String) -> Dictionary:
	return DATA.get(model.get_file().get_basename(), {}) if model.begins_with(DIR) else {}


static func box(name: String, key: String = "box") -> AABB:
	var b: Array = DATA[name][key]
	return AABB(Vector3(b[0], b[2], b[4]), Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4]))


## Kolory i warianty (jak INSTANCE_CUSTOM budynków) z miejsca, w którym rzecz stoi - bez losowania,
## więc u wszystkich graczy tak samo.
static func look(at: Vector3) -> Color:
	var h: int = absi(hash(Vector3i((at * 20.0).round())))
	return Color(h % 16, (h >> 4) % 8, (h >> 7) % 8, (h >> 10) % 997)
'''


MODS = (plants, street, garden, yard, port, ships, roads, river, rim, sport)


def one(job):
    """Jeden model (w osobnym procesie): plik GLB, opis, wiersz katalogu i liczba trójkątów."""
    m = MODS[job[0]].MODELS[job[1]]
    name, build, kind = m[:3]
    kit.Decor.whole = kind == "knock"      # bierze się to do ręki, więc widać też spód
    g = build(name)
    details.add(name, g)
    g.finish()
    if kind in ("knock", "hard", "flat") and not g.leafy and not getattr(g, "road", False):
        g.patch(kind == "knock")
    if kind in ("knock", "hard", "flat", "lamp") and not g.leafy and not getattr(g, "road", False):
        backs.close(g)       # ścianki bez pleców widoczne z ulicy (bok wiaty, klosz latarni)
    g.write(f"{OUT}/{name}.glb")
    t = len(g.tri["b"]) // 3
    b, h = ([round(float(v), 3) for v in q] for q in (g.aabb, g.hit))
    extra = f', "mass": {float(m[3])}, "label": "{m[4]}"' if len(m) > 3 else ""
    extra += ', "leafy": true' if g.leafy else ""
    extra += ', "road": true' if getattr(g, "road", False) else ""
    return (f"{kind:6} {name:22} {b[1] - b[0]:5.2f} x {b[5] - b[4]:5.2f} x {b[3]:5.2f} m  trójkąty {t}",
            f'\t"{name}": {{"kind": "{kind}", "box": {b}, "hit": {h}{extra}}},\n', t)


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    jobs = [(i, k) for i, mod in enumerate(MODS) for k, m in enumerate(mod.MODELS) if not only or m[0] in only]
    with Pool(min(6, os.cpu_count() or 1)) as pool:
        done = pool.map(one, jobs, chunksize=2)
    rows, total = [r for _, r, _ in done], sum(t for _, _, t in done)
    for text, _, _ in done:
        print(text)
    if not only:
        import ads
        ads.make(f"{OUT}/decor_signs.png")
        roads.marks(f"{OUT}/road_marks.png")
        roads.noise_map(f"{OUT}/road_noise.png")
        with open(CAT, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(HEAD + "".join(rows) + TAIL)
    print("razem", len(rows), "modeli,", total, "trójkątów")


if __name__ == "__main__":
    main()
