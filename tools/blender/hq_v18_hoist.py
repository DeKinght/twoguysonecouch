"""Krok 13 przebudowy Siedziby: front nad bramą, drabina i narożnik (siedziba_v17 -> siedziba_v18).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v17.blend \
      -P tools/blender/hq_v18_hoist.py -- assets/models/hq/source/siedziba_v18.blend

Skrypt:
  1. ustawia daszek, jego cięgna i lampy symetrycznie względem osi bramy (y = 3,3),
  2. buduje od nowa wyciągnik linowy na osi bramy: dwuteownik na odciągach, wózek na kółkach, bęben
     z liną, silnik, zblocze i kuty hak - wysunięty przed daszek, żeby dało się coś podnieść,
  3. odsuwa drabinę przed okap (dawna przechodziła przez dach) i przewija jej poręcze nad dach,
  4. prostuje narożnik przy przybudówce: blacha zamiast paska tynku, obróbka nie wystaje za ścianę.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, remove  # noqa: E402
from hq_v17_trims import UP, bolt, plank  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
WALL_X = 4.9
GATE_Y = 3.3        # oś bramy
BEAM_X1 = 7.4       # koniec belki (daszek kończy się na x = 5,94)
BEAM_Z = 7.15       # spód belki
HOIST_X = 6.85
HOOK_Z = 4.75       # środek haka: cały wisi nad krawędzią daszka (4,34), więc nic, co mieści się w bramie, go nie zaczepi


def shift(name, dy, only_below=None):
    obj = bpy.data.objects[name]
    inv = obj.matrix_world.inverted()
    for v in obj.data.vertices:
        w = obj.matrix_world @ v.co
        if only_below is None or w.y < only_below:
            v.co = inv @ (w + Vector((0, dy, 0)))


def polytube(m, pts, r0, r1=None, segments=8):
    """Gięty pręt przez kolejne punkty, może się zwężać."""
    pts = [Vector(p) for p in pts]
    r1 = r0 if r1 is None else r1
    n = len(pts) - 1
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        ra, rb = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
        d = (b - a).normalized()
        m.tube(a - d * ra * 0.25, b + d * rb * 0.25, ra, rb, segments=segments)


def hoist(mats, col):
    steel, yellow, dark, light = Mesh(), Mesh(), Mesh(), Mesh()
    y, z0, z1 = GATE_Y, BEAM_Z, BEAM_Z + 0.32
    # Dwuteownik, płyta na ścianie, żebra, odbój.
    steel.box((WALL_X, y - 0.11, z0), (BEAM_X1, y + 0.11, z0 + 0.022))
    steel.box((WALL_X, y - 0.11, z1 - 0.022), (BEAM_X1, y + 0.11, z1))
    steel.box((WALL_X, y - 0.008, z0), (BEAM_X1, y + 0.008, z1))
    steel.box((BEAM_X1, y - 0.13, z0 - 0.05), (BEAM_X1 + 0.015, y + 0.13, z1 + 0.03))
    for x in (5.25, 5.92):
        steel.box((x, y - 0.1, z0), (x + 0.012, y + 0.1, z1))
    steel.box((WALL_X, y - 0.22, z0 - 1.02), (WALL_X + 0.03, y + 0.22, z1 + 0.26))
    for zb in (z0 - 0.94, z0 - 0.62, z0 - 0.1, z1 + 0.18):
        for s in (-1, 1):
            bolt(light, (WALL_X + 0.03, y + s * 0.17, zb), (1, 0, 0), 0.024)
    for s in (-1, 1):  # gumowe odboje wózka
        dark.tube((BEAM_X1 - 0.07, y + s * 0.07, z0 + 0.08), (BEAM_X1, y + s * 0.07, z0 + 0.08), 0.032, segments=10)
    # Zastrzał pod belką i dwa odciągi ze śrubami rzymskimi.
    steel.beam((WALL_X + 0.02, y, z0 - 0.82), (5.93, y, z0), 0.09)
    steel.box((5.8, y - 0.09, z0 - 0.02), (6.05, y + 0.09, z0))
    steel.box((BEAM_X1 - 0.34, y - 0.02, z1), (BEAM_X1 - 0.16, y + 0.02, z1 + 0.12))
    for s in (-1, 1):
        a, b = Vector((WALL_X + 0.05, y + s * 0.8, 8.75)), Vector((BEAM_X1 - 0.25, y + s * 0.02, z1 + 0.07))
        dark.tube(a, b, 0.016, segments=8)
        c = a.lerp(b, 0.3)
        d = (b - a).normalized()
        light.tube(c - d * 0.13, c + d * 0.13, 0.034, segments=6)
        steel.box((WALL_X, y + s * 0.8 - 0.1, 8.63), (WALL_X + 0.025, y + s * 0.8 + 0.1, 8.87))
        steel.box((WALL_X, y + s * 0.8 - 0.012, 8.69), (WALL_X + 0.09, y + s * 0.8 + 0.012, 8.81))
        for sy in (-1, 1):
            for sz in (-1, 1):
                bolt(light, (WALL_X + 0.025, y + s * 0.8 + sy * 0.065, 8.75 + sz * 0.085), (1, 0, 0), 0.016)

    # Wózek: dwie blachy z kółkami na dolnej półce.
    x = HOIST_X
    for s in (-1, 1):
        ya, yb = y + s * 0.135, y + s * 0.15
        yellow.hexa([(x - 0.2, ya, z0 - 0.02), (x + 0.2, ya, z0 - 0.02), (x + 0.2, yb, z0 - 0.02), (x - 0.2, yb, z0 - 0.02),
                     (x - 0.17, ya, z0 + 0.14), (x + 0.17, ya, z0 + 0.14), (x + 0.17, yb, z0 + 0.14), (x - 0.17, yb, z0 + 0.14)])
        yellow.box((x - 0.12, ya, z0 - 0.2), (x + 0.12, yb, z0 - 0.02))
        for dx in (-0.11, 0.11):
            light.tube((x + dx, y + s * 0.045, z0 + 0.067), (x + dx, y + s * 0.13, z0 + 0.067), 0.045, segments=14)
            bolt(light, (x + dx, yb, z0 + 0.067), (0, s, 0), 0.024)
    for dx in (-0.08, 0.08):
        dark.tube((x + dx, y - 0.16, z0 - 0.12), (x + dx, y + 0.16, z0 - 0.12), 0.018, segments=8)

    # Wciągarka: bęben z liną między blachami, silnik z żebrami, przekładnia.
    zc = z0 - 0.33
    dark.tube((x - 0.2, y, zc), (x + 0.2, y, zc), 0.1, segments=18)
    for i in range(11):
        cx = x - 0.165 + i * 0.033
        light.tube((cx - 0.012, y, zc), (cx + 0.012, y, zc), 0.114, segments=18)
    for dx in (-0.215, 0.215):
        yellow.box((x + dx - 0.012, y - 0.17, zc - 0.15), (x + dx + 0.012, y + 0.17, zc + 0.2))
    for s in (-1, 1):
        yellow.box((x - 0.22, y + s * 0.13 - 0.02, zc + 0.14), (x + 0.22, y + s * 0.13 + 0.02, zc + 0.2))
        for dz in (-0.12, 0.12):
            for sx in (-1, 1):
                bolt(light, (x + sx * 0.227, y + s * 0.14, zc + dz), (sx, 0, 0), 0.016)
    yellow.tube((x + 0.227, y, zc), (x + 0.5, y, zc), 0.115, segments=16)
    for i in range(6):
        cx = x + 0.255 + i * 0.038
        yellow.tube((cx - 0.006, y, zc), (cx + 0.006, y, zc), 0.138, segments=16)
    dark.tube((x + 0.5, y, zc), (x + 0.55, y, zc), 0.125, 0.1, segments=16)
    yellow.box((x - 0.43, y - 0.13, zc - 0.13), (x - 0.227, y + 0.13, zc + 0.13))
    dark.box((x - 0.445, y - 0.09, zc - 0.09), (x - 0.43, y + 0.09, zc + 0.09))
    for sy in (-1, 1):
        for sz in (-1, 1):
            bolt(light, (x - 0.43, y + sy * 0.11, zc + sz * 0.11), (-1, 0, 0), 0.014)
    # Kabel zasilający w pętlach pod belką.
    xs = [WALL_X + 0.08 + i * (x - 0.45 - WALL_X - 0.08) / 4 for i in range(5)]
    for a, b in zip(xs, xs[1:]):
        polytube(dark, [(a + (b - a) * k / 6, y - 0.13, z0 - 0.01 - 0.17 * math.sin(math.pi * k / 6)) for k in range(7)], 0.011, segments=6)
        dark.box((b - 0.02, y - 0.145, z0 - 0.03), (b + 0.02, y - 0.1, z0 + 0.03))

    # Dwa pasma liny, zblocze z krążkiem, krętlik i hak.
    zs = HOOK_Z + 0.42
    for s in (-1, 1):
        light.tube((x + s * 0.02, y + s * 0.105, zc), (x, y + s * 0.09, zs), 0.011, segments=6)
    light.tube((x - 0.022, y, zs), (x + 0.022, y, zs), 0.1, segments=20)
    for s in (-1, 1):
        a, b = x + s * 0.03, x + s * 0.052
        yellow.hexa([(a, y - 0.07, zs - 0.17), (b, y - 0.07, zs - 0.17), (b, y + 0.07, zs - 0.17), (a, y + 0.07, zs - 0.17),
                     (a, y - 0.14, zs - 0.03), (b, y - 0.14, zs - 0.03), (b, y + 0.14, zs - 0.03), (a, y + 0.14, zs - 0.03)])
        yellow.hexa([(a, y - 0.14, zs - 0.03), (b, y - 0.14, zs - 0.03), (b, y + 0.14, zs - 0.03), (a, y + 0.14, zs - 0.03),
                     (a, y - 0.09, zs + 0.13), (b, y - 0.09, zs + 0.13), (b, y + 0.09, zs + 0.13), (a, y + 0.09, zs + 0.13)])
        dark.box((x + s * 0.05, y - 0.13, zs - 0.075), (x + s * 0.056, y + 0.13, zs - 0.035))  # czarny pas ostrzegawczy
        bolt(light, (x + s * 0.052, y, zs), (s, 0, 0), 0.034)
    dark.box((x - 0.05, y - 0.065, zs - 0.21), (x + 0.05, y + 0.065, zs - 0.14))
    dark.tube((x, y, zs - 0.26), (x, y, zs - 0.2), 0.045, segments=12)
    r = 0.105
    arc = [(x, y, zs - 0.24), (x, y, HOOK_Z + r + 0.04)]
    for i in range(15):
        t = math.radians(90 - 265 * i / 14)
        arc.append((x, y + r * math.cos(t), HOOK_Z + r * math.sin(t)))
    polytube(dark, arc[:9], 0.027, 0.036, segments=10)
    polytube(dark, arc[8:], 0.036, 0.016, segments=10)
    polytube(dark, [arc[-1], (x, y - r - 0.03, HOOK_Z + 0.045)], 0.016, 0.01, segments=10)
    light.beam((x, y - 0.01, HOOK_Z + r + 0.005), (x, y - r + 0.012, HOOK_Z + 0.012), 0.014)  # zapadka

    steel.save("Wciagarka_belka", mats["steel"], col)
    yellow.save("Wciagarka_obudowa", mats["yellow"], col)
    dark.save("Wciagarka_hak", mats["dark"], col)
    light.save("Wciagarka_lina", mats["light"], col)


def ladder(mats, col):
    m, dark = Mesh(), Mesh()
    ys = (8.82, 9.38)
    xr = 5.39                      # okap z wiatrownicą kończy się na x = 5,31

    def roof(y):
        return 9.0 + (10.2 - y) * math.tan(math.radians(15.0)) + 0.207

    for y in ys:
        m.box((xr - 0.03, y - 0.018, 0.3), (xr + 0.03, y + 0.018, 10.3))
        top = [(xr, y, 10.28)]     # pałąk nad okapem, oparty na dachu
        for i in range(5):
            t = math.radians(90 * i / 4)
            top.append((xr - 0.14 * (1 - math.cos(t)), y, 10.48 + 0.14 * math.sin(t)))
        for i in range(5):
            t = math.radians(90 * i / 4)
            top.append((4.86 - 0.14 * math.sin(t), y, 10.48 + 0.14 * math.cos(t)))
        top.append((4.72, y, roof(y) - 0.03))
        polytube(m, top, 0.022)
        dark.box((4.65, y - 0.07, roof(y) - 0.04), (4.79, y + 0.07, roof(y) + 0.02))
        for z in (0.7, 2.4, 4.1, 5.8, 7.5, 8.55):  # wsporniki do ściany
            m.box((WALL_X, y - 0.012, z - 0.025), (xr, y + 0.012, z + 0.025))
            dark.box((WALL_X, y - 0.06, z - 0.09), (WALL_X + 0.02, y + 0.06, z + 0.09))
            for s in (-1, 1):
                bolt(m, (WALL_X + 0.02, y, z + s * 0.06), (1, 0, 0), 0.016)
    for i in range(33):
        m.tube((xr, ys[0], 0.5 + i * 0.3), (xr, ys[1], 0.5 + i * 0.3), 0.016, segments=8)
    # Podest z kraty nad okapem, żeby było na co zejść z drabiny.
    z = 9.62
    for y in ys:
        dark.box((4.95, y - 0.015, z - 0.05), (xr - 0.03, y + 0.015, z))
    for i in range(6):
        xa = 4.96 + i * 0.075
        dark.box((xa, ys[0], z - 0.03), (xa + 0.02, ys[1], z))
    m.save("Drabina_na_dach", mats["light"], col)
    dark.save("Drabina_mocowania", mats["dark"], col)


def main():
    det = bpy.data.collections["Detale_zewnetrzne"]
    mats = {"dark": bpy.data.materials["Metal_ciemny"], "steel": bpy.data.materials["Stal_rdza"],
            "yellow": bpy.data.materials["Zolty_bhp"], "light": bpy.data.materials["Metal_jasny"]}

    # 1. Daszek był 15 cm obok osi bramy, lampy stały obie po prawej.
    for name in ("Daszek_belka_sciana", "Daszek_blacha", "Daszek_obrobka_przod", "Daszek_obrobka_lewa", "Daszek_ciegno_0", "Daszek_kotwa_0"):
        shift(name, 0.3, only_below=1.5)
    for name in ("Daszek_poprzeczka_0", "Daszek_poprzeczka_1"):
        shift(name, 0.15)
    for i, dy in ((0, GATE_Y - 1.6 - 3.6), (1, GATE_Y + 1.6 - 5.2)):
        for part in ("klosz", "mocowanie", "ramie", "zarowka"):
            shift("Lampa_wysiegnik_%d_%s" % (i, part), dy)

    # 2. Wyciągnik.
    remove(*[o.name for o in bpy.data.objects if o.name.startswith("Wciagarka_")])
    hoist(mats, det)

    # 3. Drabina.
    remove("Drabina_na_dach")
    ladder(mats, det)

    # 4. Narożnik przy przybudówce (y 0..0,8 to jeszcze ściana hali, nie przybudówka).
    obj = bpy.data.objects["Dach_przybudowka_obrobka"]
    for v in obj.data.vertices:
        if (obj.matrix_world @ v.co).y < 0.8:
            v.co.y += 0.8 - (obj.matrix_world @ v.co).y
    m = Mesh()
    m.box((-4.92, 0.0, 0.55), (-4.89, 0.8, 6.02))
    m.save("Hala_naroznik_blacha", bpy.data.materials["Blacha_sciana"], det, uv_scale=2.0)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
