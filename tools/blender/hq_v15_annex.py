"""Krok 9 przebudowy Siedziby: dach przybudówki i instalacje na ścianach (siedziba_v14 -> siedziba_v15).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v14.blend \
      -P tools/blender/hq_v15_annex.py -- assets/models/hq/source/siedziba_v15.blend

Skrypt:
  1. kładzie między attykami przybudówki blachę falistą z lekkim spadkiem od hali (sufit w środku
     bez zmian), z wywietrznikami i włazem,
  2. stawia na niej wysoki rdzawy komin z odciągami (obok zostaje krótki komin kotła),
  3. rury, liczniki, skrzynki i klimatyzatory na ścianach hali i przybudówki,
  4. stalowe rygle w połowie wysokości bocznych ścian hali,
  5. żwir na dachu biura (assets/textures/hq_ext/roof_gravel.png - jeśli pliku nie ma, powstaje
     prosta wersja z szumu; można go podmienić na własną teksturę).
"""
import os
import sys

import bmesh
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import TEX, Mesh, collection, flat, set_texture, world_uv  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
GRAVEL = "roof_gravel.png"


def sheet_z(x: float) -> float:
    """Wierzch blachy nad punktem x (spadek od hali na zewnątrz, pod krawędzią attyki 6,77)."""
    return 6.34 + (x + 8.85) * 0.08


def make_gravel():
    path = os.path.join(TEX, GRAVEL)
    if os.path.exists(path):
        return
    n = 512
    rng = np.random.default_rng(7)
    img = np.ones((n, n, 3), np.float32) * np.array([0.30, 0.285, 0.275], np.float32)
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(5200):  # kamyki z jaśniejszym wierzchem, zawijane na krawędziach (bez szwów)
        cx, cy = rng.integers(0, n, 2)
        r = rng.uniform(2.0, 5.5)
        k = int(r) + 2
        ys, xs = (np.arange(cy - k, cy + k + 1) % n), (np.arange(cx - k, cx + k + 1) % n)
        dy, dx = np.mgrid[-k:k + 1, -k:k + 1]
        d = np.sqrt(dx ** 2 + (dy * rng.uniform(1.0, 1.4)) ** 2) / r
        tone = rng.uniform(0.22, 0.52) * np.array([1.0, rng.uniform(0.93, 1.0), rng.uniform(0.86, 0.98)])
        lit = 1.0 + 0.25 * (dy - dx) / (r * 2.0)
        block = img[np.ix_(ys, xs)]
        block[d < 1.0] = (tone[None, :] * lit[d < 1.0][:, None])
        block[(d >= 1.0) & (d < 1.25)] *= 0.82
        img[np.ix_(ys, xs)] = block
    px = np.ones((n, n, 4), np.float32)
    px[..., :3] = np.clip(img, 0, 1)
    out = bpy.data.images.new("roof_gravel", n, n)
    out.pixels.foreach_set(px.ravel())
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)
    print("zapisano", path)


def ac_unit(name, wall, along, side, out, z, mats, col):
    """Klimatyzator na ścianie. wall: oś normalna ściany ("x"/"y"), along: środek wzdłuż ściany,
    side: lico ściany, out: +1/-1 kierunek na zewnątrz."""
    def p(u, d, zz):
        return (side + out * d, u, zz) if wall == "x" else (u, side + out * d, zz)

    body, dark = Mesh(), Mesh()
    body.box(p(along - 0.45, 0.06, z), p(along + 0.45, 0.4, z + 0.62))
    dark.tube(p(along - 0.12, 0.4, z + 0.31), p(along - 0.12, 0.425, z + 0.31), 0.24, segments=14)
    for u in (along - 0.33, along + 0.33):
        dark.beam(p(u, 0.0, z - 0.03), p(u, 0.42, z - 0.03), 0.05)
        dark.beam(p(u, 0.0, z - 0.3), p(u, 0.36, z - 0.05), 0.035)
    body.save(name, mats["light"], col)
    dark.save(name + "_detale", mats["dark"], col)


def main():
    roofs = bpy.data.collections["Dachy"]
    col = collection("Instalacje_zewnetrzne")
    mats = {"steel": bpy.data.materials["Stal_rdza"], "dark": bpy.data.materials["Metal_ciemny"],
            "light": bpy.data.materials["Metal_jasny"], "sheet": bpy.data.materials["Dach_blacha"],
            "yellow": bpy.data.materials["Zolty_bhp"], "flash": bpy.data.materials["Attyka_obrobka"]}

    # 1. Blacha na przybudówce: część przy hali (do x -4,9) i część za biurem (do x -4,2).
    m = Mesh()
    for x0, x1, y0, y1 in ((-8.95, -4.88, 1.0, 10.2), (-8.95, -4.15, 10.2, 12.85)):
        a, b = sheet_z(x0), sheet_z(x1)
        m.hexa([(x0, y0, a - 0.06), (x1, y0, b - 0.06), (x1, y1, b - 0.06), (x0, y1, a - 0.06),
                (x0, y0, a), (x1, y0, b), (x1, y1, b), (x0, y1, a)])
    m.save("Dach_przybudowka_blacha", mats["sheet"], roofs, 4.0, swap=True)
    m = Mesh()  # obróbka przy ścianie hali
    m.box((-4.98, 0.4, sheet_z(-4.98) - 0.02), (-4.88, 10.2, sheet_z(-4.9) + 0.16))
    m.save("Dach_przybudowka_obrobka", mats["flash"], roofs)
    vents = bpy.data.objects["Wywiewki_magazyn"]
    vents.location.z += 0.22
    m, cap = Mesh(), Mesh()
    for x, y in ((-7.9, 3.0), (-7.6, 11.6)):  # wywietrzniki z daszkiem
        z = sheet_z(x) - 0.05
        m.tube((x, y, z), (x, y, z + 0.55), 0.2, segments=12)
        cap.tube((x, y, z + 0.6), (x, y, z + 0.82), 0.33, 0.06, segments=12)
        cap.tube((x, y, z + 0.5), (x, y, z + 0.6), 0.27, segments=12)
    x, y = -6.0, 5.9  # właz
    z = sheet_z(x)
    m.box((x - 0.45, y - 0.45, z - 0.1), (x + 0.45, y + 0.45, z + 0.22))
    cap.box((x - 0.5, y - 0.5, z + 0.22), (x + 0.5, y + 0.5, z + 0.28))
    m.save("Dach_przybudowka_wywietrzniki", mats["light"], roofs)
    cap.save("Dach_przybudowka_czapki", mats["dark"], roofs)

    # 2. Wysoki komin z odciągami.
    kx, ky, top = -6.75, 7.7, 13.1
    z = sheet_z(kx) - 0.05
    m, d = Mesh(), Mesh()
    m.tube((kx, ky, z), (kx, ky, top), 0.3, segments=14)
    m.box((kx - 0.5, ky - 0.5, z), (kx + 0.5, ky + 0.5, z + 0.18))
    for zz in (7.6, 9.6, 11.6, 12.95):
        d.tube((kx, ky, zz), (kx, ky, zz + 0.09), 0.36, segments=14)
    for i in range(4):
        sx, sy = ((1, 0), (-1, 0), (0, 1), (0, -1))[i]
        d.beam((kx + sx * 0.25, ky + sy * 0.25, top - 0.02), (kx + sx * 0.25, ky + sy * 0.25, top + 0.22), 0.035)
    d.tube((kx, ky, top + 0.2), (kx, ky, top + 0.48), 0.48, 0.05, segments=14)
    for g in ((-9.0, 4.6, 6.77), (-9.0, 11.6, 6.77), (-4.95, 9.7, 8.7), (-4.95, 5.4, 8.9)):
        d.beam((kx, ky, 11.65), g, 0.028)
    m.save("Komin_przybudowka", mats["steel"], roofs)
    d.save("Komin_przybudowka_detale", mats["dark"], roofs)

    # 3. Instalacje. Lewa ściana hali (na zewnątrz -y).
    pipes, boxes, trim = Mesh(), Mesh(), Mesh()
    y = -0.1
    pipes.pipe([(-4.25, y, 8.4), (-4.25, y, 2.9), (-3.55, y, 2.9), (-3.55, y, 1.75)], 0.055)
    pipes.pipe([(-3.25, y, 1.2), (-2.3, y, 1.2), (-2.3, y, 0.15)], 0.04)
    pipes.pipe([(-0.75, y, 0.9), (-0.75, y, 4.3), (0.6, y, 4.3), (0.6, y, 8.4)], 0.045)
    boxes.box((-3.85, 0.0, 0.95), (-3.25, -0.24, 1.75))
    boxes.box((-1.0, 0.0, 0.7), (-0.5, -0.2, 1.25))
    boxes.box((3.95, 0.0, 0.85), (4.45, -0.22, 1.65))
    pipes.pipe([(4.2, y, 1.65), (4.2, y, 4.55)], 0.04)
    # Front: skrzynka pod szyldem, rura za szyldem do okapu.
    boxes.box((4.9, 6.35, 0.85), (5.08, 6.95, 1.7))
    trim.box((5.08, 6.42, 0.95), (5.1, 6.88, 1.6))
    pipes.pipe([(4.97, 6.65, 1.7), (4.97, 6.65, 2.15), (4.97, 8.62, 2.15), (4.97, 8.62, 8.9)], 0.035)
    # Prawa ściana hali przy biurze.
    boxes.box((3.85, 10.2, 1.0), (4.4, 10.38, 1.75))
    pipes.pipe([(4.12, 10.27, 1.75), (4.12, 10.27, 3.35)], 0.04)
    # Tył przybudówki (na zewnątrz -x).
    x = -9.2
    pipes.pipe([(x, 12.2, 5.9), (x, 12.2, 3.35), (x, 7.4, 3.35), (x, 7.4, 1.95)], 0.055)
    pipes.pipe([(x, 7.05, 1.3), (x, 6.5, 1.3), (x, 6.5, 0.1)], 0.04)
    boxes.box((-9.1, 7.05, 1.0), (-9.34, 7.75, 1.95))
    boxes.box((-9.1, 6.3, 1.15), (-9.26, 6.65, 1.6))
    # Bok przybudówki (na zewnątrz +y).
    pipes.pipe([(-5.2, 13.1, 5.9), (-5.2, 13.1, 2.3), (-6.1, 13.1, 2.3), (-6.1, 13.1, 0.1)], 0.05)
    pipes.pipe([(-4.9, 13.1, 5.9), (-4.9, 13.1, 1.6)], 0.035)
    boxes.box((-5.15, 13.0, 0.95), (-4.65, 13.2, 1.6))
    pipes.save("Instalacje_rury", mats["dark"], col)
    boxes.save("Instalacje_skrzynki", mats["flash"], col)
    trim.save("Instalacje_ostrzezenie", mats["yellow"], col)
    ac_unit("Klimatyzator_hala_bok", "y", 3.4, 10.2, 1, 3.7, mats, col)
    ac_unit("Klimatyzator_przybudowka", "x", 2.3, -9.1, -1, 4.1, mats, col)

    # 4. Rygle w połowie wysokości bocznych ścian hali (po prawej tylko poza biurem).
    m = Mesh()
    m.box((-4.8, 0.02, 4.7), (4.8, -0.07, 4.84))
    m.box((2.42, 10.18, 4.7), (4.8, 10.27, 4.84))
    m.save("Rygiel_srodkowy", mats["steel"], bpy.data.collections["Budynek"])

    # 5. Żwir na dachu biura, podpórki kanału wentylacyjnego.
    make_gravel()
    set_texture(bpy.data.materials["Dach"], GRAVEL)
    for name in ("Dach_zaplecze", "Dach_magazyn"):
        o = bpy.data.objects[name]
        flat(o)
        o.data.materials.append(mats["dark"])
        bm = bmesh.new()
        bm.from_mesh(o.data)
        world_uv(bm, o.matrix_world, 1.6)
        for f in bm.faces:  # krawędź płyty to ciemny pas na elewacji, żwir tylko na wierzchu
            if abs(f.normal.z) < 0.5:
                f.material_index = 1
        bm.to_mesh(o.data)
        bm.free()
    m = Mesh()
    for x in (-1.75, -0.6):
        m.box((x - 0.05, 13.02, 5.22), (x + 0.05, 13.33, 5.46))
    m.save("Kanal_wentylacyjny_podpory", mats["dark"], roofs)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
