"""Krok 8 przebudowy Siedziby: przemysłowe okna w siatkę (siedziba_v13 -> siedziba_v14).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v13.blend \
      -P tools/blender/hq_v14_windows.py -- assets/models/hq/source/siedziba_v14.blend

Skrypt:
  1. powiększa w dół duże okna na bocznych ścianach hali,
  2. wycina nowe okna: pas pod okapem tylnej ściany hali (doświetla antresolę), piętro
     przybudówki (tył i bok), dwa dodatkowe okna biura z daszkami,
  3. wszystkie okna dostają stalowe ramy ze szprosami (szybki ~40 cm), świetlik też,
  4. daszki nad oknami biura z blachy falistej, płaskie cieniowanie ścian ciętych wcześniej.
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, cut_opening, flat, remove, set_texture, world_uv  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
PANE = 0.42       ## przybliżony bok jednej szybki

## Okna: nazwa -> (oś wzdłuż ściany, płaszczyzna szyby, zewnętrzne lico ściany lub None, u0, u1, z0, z1)
WINDOWS = {
    "Okno_hala_poludnie": ("x", 0.2, 0.0, 1.2, 3.6, 5.0, 7.6),
    "Okno_hala_polnoc": ("x", 10.0, 10.2, 1.2, 3.4, 5.6, 7.6),
    "Okno_hala_wschod": ("y", 4.7, 4.9, 6.4, 8.0, 6.0, 7.6),
    "Okno_biuro_poludnie": ("x", 0.2, 0.0, -3.4, -1.6, 5.4, 6.8),
    "Okno_biuro_polnoc": ("x", 10.0, 10.2, -3.4, -1.6, 5.7, 7.0),
    "Okno_antresola_hala": ("y", 0.0, None, 1.4, 3.8, 5.4, 6.8),
    "Okno_magazyn_poludnie": ("x", 1.0, 0.8, -7.6, -6.0, 1.2, 2.6),
    "Okno_magazyn_zachod": ("y", -8.9, -9.1, 3.6, 5.4, 1.2, 2.6),
    "Okno_pokoj_zachod": ("y", -8.9, -9.1, 9.6, 11.4, 1.2, 2.6),
    "Okno_zaplecze_polnoc": ("x", 16.0, 16.2, -2.2, 0.0, 1.2, 2.4),
    "Okno_zaplecze_wschod": ("y", 2.15, 2.35, 12.4, 14.0, 1.2, 2.4),
    # nowe otwory
    "Okno_hala_tyl_1": ("y", -4.7, -4.9, 1.0, 3.6, 7.15, 8.0),
    "Okno_hala_tyl_2": ("y", -4.7, -4.9, 6.2, 9.2, 7.15, 8.0),
    "Okno_magazyn_pietro": ("y", -8.9, -9.1, 3.9, 5.1, 3.8, 5.0),
    "Okno_pokoj_bok": ("x", 12.8, 13.0, -7.9, -6.7, 3.0, 4.6),
    "Okno_zaplecze_bok_1": ("x", 16.0, 16.2, 0.35, 1.25, 1.2, 2.4),
    "Okno_zaplecze_bok_2": ("x", 16.0, 16.2, -3.45, -2.55, 1.2, 2.4),
}
## Nowe otwory: okno -> (ściana, lica ściany, materiał ościeży)
CUTS = {
    "Okno_hala_tyl_1": ("Hala_sciana_zachodnia", (-4.9, -4.5), "Rama_ciemna"),
    "Okno_hala_tyl_2": ("Hala_sciana_zachodnia", (-4.9, -4.5), "Rama_ciemna"),
    "Okno_magazyn_pietro": ("Magazyn_sciana_zachodnia", (-9.1, -8.7), "Rama_ciemna"),
    "Okno_pokoj_bok": ("Magazyn_sciana_polnocna", (12.6, 13.0), "Sciana_przybudowka"),
    "Okno_zaplecze_bok_1": ("Zaplecze_sciana_polnocna", (15.8, 16.2), "Rama_ciemna"),
    "Okno_zaplecze_bok_2": ("Zaplecze_sciana_polnocna", (15.8, 16.2), "Rama_ciemna"),
}
## Powiększenie w dół: ściana, zakres x otworu, stara i nowa dolna krawędź.
LOWER = [("Hala_sciana_poludniowa", 1.2, 3.6, 6.0, 5.0), ("Hala_sciana_polnocna", 1.2, 3.4, 6.0, 5.6)]
UV_SCALE = {"Blacha_sciana": 2.0, "Sciana_przybudowka": 3.0}


def refresh_uv(obj):
    names = [m.name if m else "" for m in obj.data.materials]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    world_uv(bm, obj.matrix_world, {i: UV_SCALE.get(n, 2.0) for i, n in enumerate(names)})
    bm.to_mesh(obj.data)
    bm.free()


def lower_opening(wall, x0, x1, z_old, z_new):
    mw = wall.matrix_world
    inv = mw.inverted()
    moved = 0
    for v in wall.data.vertices:
        w = mw @ v.co
        # cała dolna krawędź, nie tylko narożniki - cięcia z kroku 5 dołożyły wierzchołki pośrodku
        if abs(w.z - z_old) < 0.02 and x0 - 0.02 < w.x < x1 + 0.02:
            w.z = z_new
            v.co = inv @ w
            moved += 1
    print("okno niżej %s: %d wierzchołków" % (wall.name, moved))
    if moved < 4:
        raise RuntimeError("spodziewane co najmniej 4 wierzchołki otworu, jest %d" % moved)


def window(name, spec, mats, col):
    axis, plane, outer, u0, u1, z0, z1 = spec
    remove(name + "_rama", name + "_szyba", name + "_parapet")

    def bar(m, ua, ub, za, zb, depth):
        a, b = (ua, plane - depth * 0.5, za), (ub, plane + depth * 0.5, zb)
        if axis == "y":
            a, b = (a[1], a[0], a[2]), (b[1], b[0], b[2])
        m.box(a, b)

    frame = Mesh()
    fw = 0.075
    bar(frame, u0 - 0.01, u0 + fw, z0 - 0.01, z1 + 0.01, 0.16)
    bar(frame, u1 - fw, u1 + 0.01, z0 - 0.01, z1 + 0.01, 0.16)
    bar(frame, u0 + fw, u1 - fw, z0 - 0.01, z0 + fw, 0.16)
    bar(frame, u0 + fw, u1 - fw, z1 - fw, z1 + 0.01, 0.16)
    cols, rows = max(2, round((u1 - u0) / PANE)), max(2, round((z1 - z0) / PANE))
    for i in range(1, cols):
        u = u0 + (u1 - u0) * i / cols
        main = cols >= 4 and i == cols // 2
        t = 0.04 if main else 0.018
        bar(frame, u - t, u + t, z0 + fw, z1 - fw, 0.1 if main else 0.06)
    for i in range(1, rows):
        z = z0 + (z1 - z0) * i / rows
        bar(frame, u0 + fw, u1 - fw, z - 0.018, z + 0.018, 0.056)
    frame.save(name + "_rama", mats["frame"], col)
    glass = Mesh()
    bar(glass, u0, u1, z0, z1, 0.016)
    glass.save(name + "_szyba", mats["glass"], col)
    if outer is not None:  # parapet z obróbki blacharskiej
        sign = 1.0 if outer > plane else -1.0
        sill = Mesh()
        a, b = (u0 - 0.08, outer - sign * 0.02, z0 - 0.07), (u1 + 0.08, outer + sign * 0.14, z0 + 0.01)
        if axis == "y":
            a, b = (a[1], a[0], a[2]), (b[1], b[0], b[2])
        sill.box(a, b)
        sill.save(name + "_parapet", mats["sill"], col)


def main():
    col = bpy.data.collections["Okna"]
    det = bpy.data.collections["Detale_zewnetrzne"]
    mats = {"frame": bpy.data.materials["Rama_ciemna"], "glass": bpy.data.materials["Szyba"],
            "sill": bpy.data.materials["Attyka_obrobka"]}

    for name, x0, x1, z_old, z_new in LOWER:
        lower_opening(bpy.data.objects[name], x0, x1, z_old, z_new)
    for name, (wall, faces, reveal) in CUTS.items():
        axis, _plane, _outer, u0, u1, z0, z1 = WINDOWS[name]
        cut_opening(bpy.data.objects[wall], axis, u0, u1, z0, z1, faces, reveal)
    for name in {w for w, *_ in LOWER} | {c[0] for c in CUTS.values()} | {"Zaplecze_sciana_wschodnia"}:
        flat(bpy.data.objects[name])
        refresh_uv(bpy.data.objects[name])
    for obj in bpy.data.objects:  # reszta bryły: bez fazek (szwy i poszarpane narożniki attyk)
        if obj.name == "Cokol" or obj.name.startswith(("Magazyn_sciana", "Zaplecze_sciana", "Attyka_", "Obrobka_attyki")):
            flat(obj)

    for name, spec in WINDOWS.items():
        window(name, spec, mats, col)

    # Świetlik: szprosy między słupkami.
    for side, y in (("L", 3.975), ("P", 6.225)):
        m = Mesh()
        m.box((-3.75, y - 0.03, 10.76), (3.75, y + 0.03, 10.8))
        for i in range(6):
            x = -3.75 + 7.5 * (i + 0.5) / 6
            m.box((x - 0.018, y - 0.03, 10.4), (x + 0.018, y + 0.03, 11.1))
        m.save("Swietlik_szprosy_" + side, mats["frame"], col)

    # Daszki nad oknami biura: blacha falista, nowe okna też je mają.
    awning = bpy.data.materials["Daszek_okno"]
    set_texture(awning, "roof_corrugated_grey.png")
    for name, x0, x1 in (("Okno_zaplecze_bok_1_daszek", 0.25, 1.35), ("Okno_zaplecze_bok_2_daszek", -3.55, -2.45)):
        m = Mesh()
        m.hexa([(x0, 16.2, 2.7), (x1, 16.2, 2.7), (x1, 16.75, 2.5), (x0, 16.75, 2.5),
                (x0, 16.2, 2.75), (x1, 16.2, 2.75), (x1, 16.75, 2.55), (x0, 16.75, 2.55)])
        m.save(name, awning, det, 2.0)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


if __name__ == "__main__":
    main()
