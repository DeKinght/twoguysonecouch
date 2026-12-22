"""Krok 11 przebudowy Siedziby: porządne urządzenia na dachu i ścianach (siedziba_v15 -> siedziba_v16).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v15.blend \
      -P tools/blender/hq_v16_details.py -- assets/models/hq/source/siedziba_v16.blend

Skrypt:
  1. podpina jasną i ciemną lakierowaną blachę (metal_light.jpg, metal_dark.jpg) pod materiały
     Metal_jasny / Metal_ciemny w całym budynku,
  2. zastępuje klocki szczegółowymi modelami: agregaty dachowe (żaluzje, wentylator z kratką,
     panel serwisowy), kanał z kołnierzami i kolanem, antena satelitarna, wywietrzniki obrotowe,
     włazy, klimatyzatory na ścianach, drzwiczki skrzynek,
  3. dokłada barierkę, drabinkę i rurę do wieży ciśnień oraz kominki i właz na dach biura.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, collection, color_material, remove, set_texture, world_uv  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
ROOF = 5.25            # wierzch dachu biura
SEG = 20


# --- Klocki -----------------------------------------------------------------------------------

def ring(m, r, z, t, segments=SEG):
    pts = [Vector((math.cos(a) * r, math.sin(a) * r, z)) for a in (2 * math.pi * i / segments for i in range(segments))]
    for i in range(segments):
        m.beam(pts[i], pts[(i + 1) % segments], t)


def fan(light, dark, r, blades=5):
    """Wentylator w płaszczyźnie XY, oś Z, spód w zerze: kołnierz, łopaty, kratka."""
    light.tube((0, 0, 0), (0, 0, 0.09), r + 0.05, segments=SEG)
    dark.tube((0, 0, 0.088), (0, 0, 0.094), r, segments=SEG)
    for i in range(blades):
        a = 2 * math.pi * i / blades
        rot = Matrix.Rotation(a, 4, "Z")
        quad = [(0.05, -0.04, 0.095), (r * 0.9, -r * 0.24, 0.095), (r * 0.9, r * 0.2, 0.118), (0.05, 0.05, 0.112)]
        light.hexa([rot @ Vector(p) for p in quad] + [rot @ (Vector(p) + Vector((0, 0, 0.008))) for p in quad])
    light.tube((0, 0, 0.09), (0, 0, 0.135), 0.07, segments=10)
    for k in (1.0, 0.72, 0.45):
        ring(dark, r * k, 0.145, 0.014)
    for i in range(8):
        a = math.pi * i / 8
        d = Vector((math.cos(a), math.sin(a), 0)) * (r + 0.02)
        z = Vector((0, 0, 0.15))
        dark.beam(-d + z, d + z, 0.012)


def place(parts, matrix):
    for m in parts:
        bmesh.ops.transform(m.bm, matrix=matrix, verts=m.bm.verts)


def merge(dst, src, matrix):
    """Dokłada siatkę src (przekształconą) do dst."""
    me = bpy.data.meshes.new("tmp")
    src.bm.to_mesh(me)
    src.bm.free()
    me.transform(matrix)
    dst.bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def roof_unit(name, center, size, mats, col, turn=0.0):
    """Agregat dachowy: środek podstawy, wymiary (x, y, z)."""
    w, d, h = size
    light, dark, trim = Mesh(), Mesh(), Mesh()
    x, y = w * 0.5, d * 0.5
    for sy in (-1, 1):  # płozy
        dark.box((-x - 0.06, sy * (y - 0.12) - 0.05, 0), (x + 0.06, sy * (y - 0.12) + 0.05, 0.09))
    dark.box((-x, -y, 0.09), (x, y, 0.15))
    light.box((-x + 0.02, -y + 0.02, 0.15), (x - 0.02, y - 0.02, h))
    for sx in (-1, 1):  # narożniki
        for sy in (-1, 1):
            light.box((sx * x, sy * y, 0.15), (sx * (x - 0.07), sy * (y - 0.07), h))
    light.box((-x - 0.03, -y - 0.03, h), (x + 0.03, y + 0.03, h + 0.05))
    # Żaluzje na dłuższych bokach.
    n = max(5, int((h - 0.32) / 0.062))
    for sy in (-1, 1):
        fy = sy * (y - 0.018)
        dark.box((-x + 0.1, fy, 0.22), (x - 0.1, fy + sy * 0.004, h - 0.06))
        for i in range(n):
            z = 0.24 + (h - 0.34) * i / (n - 1)
            a, b = fy + sy * 0.004, fy + sy * 0.035
            light.hexa([(-x + 0.1, a, z + 0.02), (x - 0.1, a, z + 0.02), (x - 0.1, b, z - 0.012), (-x + 0.1, b, z - 0.012),
                        (-x + 0.1, a, z + 0.03), (x - 0.1, a, z + 0.03), (x - 0.1, b, z - 0.002), (-x + 0.1, b, z - 0.002)])
        light.box((-0.02, fy, 0.2), (0.02, fy + sy * 0.04, h - 0.04))
    # Panel serwisowy na boku +X: zawiasy, klamka, tabliczka.
    px = x - 0.02
    light.box((px, -y + 0.14, 0.22), (px + 0.018, y - 0.14, h - 0.08))
    for z in (0.3, h - 0.18):
        dark.box((px, y - 0.17, z), (px + 0.03, y - 0.11, z + 0.07))
    dark.beam((px + 0.05, -y + 0.22, h * 0.5 - 0.07), (px + 0.05, -y + 0.22, h * 0.5 + 0.07), 0.02)
    for s in (-1, 1):
        dark.beam((px, -y + 0.22, h * 0.5 + s * 0.06), (px + 0.05, -y + 0.22, h * 0.5 + s * 0.06), 0.016)
    trim.box((px + 0.018, -0.02, h - 0.28), (px + 0.022, 0.17, h - 0.15))
    # Wentylator(y) na górze.
    r = min(x, y) - 0.09
    count = 2 if w > d * 1.7 else 1
    for i in range(count):
        fl, fd = Mesh(), Mesh()
        fan(fl, fd, r)
        m = Matrix.Translation((0.0 if count == 1 else (i - 0.5) * w * 0.5, 0, h + 0.05))
        merge(light, fl, m)
        merge(dark, fd, m)
    m = Matrix.Translation(center) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    place((light, dark, trim), m)
    light.save(name, mats["light"], col)
    dark.save(name + "_detale", mats["dark"], col)
    trim.save(name + "_tabliczka", mats["yellow"], col)


def wall_unit(name, origin, outward, mats, col, w=0.95, h=0.66):
    """Klimatyzator ścienny. origin: środek dolnej krawędzi na licu ściany, outward: kąt (°) od +Y."""
    light, dark = Mesh(), Mesh()
    d0, d1 = 0.08, 0.42
    light.box((-w / 2, d0, 0), (w / 2, d1, h))
    light.box((-w / 2 - 0.015, d0 - 0.01, h), (w / 2 + 0.015, d1 + 0.02, h + 0.03))
    dark.box((-w / 2 + 0.04, d0 + 0.04, -0.03), (w / 2 - 0.04, d1 - 0.04, 0))
    fl, fd = Mesh(), Mesh()
    r = h * 0.5 - 0.09
    fan(fl, fd, r)
    face = Matrix.Translation((-w * 0.5 + r + 0.1, d1 - 0.06, h * 0.5)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
    merge(light, fl, face)
    merge(dark, fd, face)
    x0 = -w * 0.5 + 2 * r + 0.22  # szczeliny obok wentylatora
    for i in range(7):
        z = 0.12 + (h - 0.24) * i / 6
        dark.box((x0, d1, z - 0.012), (w / 2 - 0.05, d1 + 0.006, z + 0.012))
    for i in range(6):
        z = 0.12 + (h - 0.24) * i / 5
        dark.box((-w / 2 - 0.004, d0 + 0.05, z - 0.012), (-w / 2, d1 - 0.06, z + 0.012))
    light.box((w / 2, d0 + 0.05, 0.06), (w / 2 + 0.03, d0 + 0.22, 0.3))  # zawory
    for x in (-w * 0.34, w * 0.34):  # wsporniki
        dark.beam((x, 0, -0.05), (x, d1 + 0.02, -0.05), 0.045)
        dark.beam((x, 0.02, -0.05), (x, 0.02, -0.36), 0.045)
        dark.beam((x, 0.03, -0.34), (x, d1 - 0.06, -0.06), 0.03)
    for i, x in enumerate((w / 2 + 0.06, w / 2 + 0.1)):  # rurki do ściany
        light.pipe([(w / 2 + 0.01, d0 + 0.1 + i * 0.05, 0.12 + i * 0.09), (x, d0 + 0.1 + i * 0.05, 0.12 + i * 0.09),
                    (x, 0.05, 0.12 + i * 0.09), (x, 0.05, -0.5)], 0.016, collars=False)
    m = Matrix.Translation(origin) @ Matrix.Rotation(math.radians(outward), 4, "Z")
    place((light, dark), m)
    light.save(name, mats["light"], col)
    dark.save(name + "_detale", mats["dark"], col)


def turbine(light, dark, base, r=0.24):
    """Obrotowy wywietrznik (cebulka z lamelek)."""
    x, y, z = base
    dark.box((x - r, y - r, z - 0.06), (x + r, y + r, z + 0.05))
    light.tube((x, y, z), (x, y, z + 0.28), r * 0.72, segments=12)
    dark.tube((x, y, z + 0.28), (x, y, z + 0.33), r * 0.95, segments=16)
    dark.tube((x, y, z + 0.33), (x, y, z + 0.68), r * 0.72, segments=12)
    prof = [(0.92, 0.33), (1.22, 0.45), (1.2, 0.57), (0.85, 0.68)]
    for i in range(16):
        a, b = 2 * math.pi * i / 16, 2 * math.pi * (i + 0.62) / 16
        for (k0, z0), (k1, z1) in zip(prof, prof[1:]):
            p = [Vector((x + math.cos(q) * r * k, y + math.sin(q) * r * k, z + zz))
                 for q, k, zz in ((a, k0, z0), (b, k0 * 0.93, z0), (b, k1 * 0.93, z1), (a, k1, z1))]
            c = Vector((x, y, 0))
            inner = [q - (Vector((q.x, q.y, 0)) - c).normalized() * 0.012 for q in p]
            light.hexa(inner + p)
    light.tube((x, y, z + 0.67), (x, y, z + 0.72), r * 0.9, r * 0.55, segments=16)
    dark.tube((x, y, z + 0.72), (x, y, z + 0.77), 0.035, segments=8)


def hatch(light, dark, x, y, z, s=0.45):
    light.box((x - s, y - s, z - 0.12), (x + s, y + s, z + 0.24))
    dark.box((x - s - 0.03, y - s - 0.03, z - 0.02), (x + s + 0.03, y + s + 0.03, z + 0.03))
    light.box((x - s - 0.05, y - s - 0.05, z + 0.24), (x + s + 0.05, y + s + 0.05, z + 0.29))
    for k in (-0.5, 0.0, 0.5):  # przetłoczenia na klapie
        light.box((x - s + 0.06, y + k * s - 0.03, z + 0.29), (x + s - 0.06, y + k * s + 0.03, z + 0.305))
    for k in (-1, 1):
        dark.box((x + k * s * 0.6 - 0.06, y + s, z + 0.2), (x + k * s * 0.6 + 0.06, y + s + 0.075, z + 0.3))
    dark.beam((x - 0.09, y - s - 0.09, z + 0.27), (x + 0.09, y - s - 0.09, z + 0.27), 0.022)
    for k in (-1, 1):
        dark.beam((x + k * 0.08, y - s - 0.05, z + 0.27), (x + k * 0.08, y - s - 0.09, z + 0.27), 0.018)


def dish(mats, col, foot, aim, r=0.52, height=1.05):
    """Antena satelitarna: czasza (paraboloida), ramię z konwerterem, maszt na trójnogu."""
    light, dark, trim = Mesh(), Mesh(), Mesh()
    foc = 0.42
    rings, segs = 5, 24

    def shell(offset):
        rows = []
        for i in range(rings + 1):
            q = r * i / rings
            z = q * q / (4 * foc) + offset
            if i == 0:
                rows.append([light.bm.verts.new((0, 0, z))])
            else:
                rows.append([light.bm.verts.new((math.cos(2 * math.pi * k / segs) * q, math.sin(2 * math.pi * k / segs) * q, z))
                             for k in range(segs)])
        for i in range(rings):
            for k in range(segs):
                k2 = (k + 1) % segs
                if i == 0:
                    light.bm.faces.new((rows[0][0], rows[1][k], rows[1][k2]))
                else:
                    light.bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k2], rows[i][k2]))
        return rows[-1]

    top, bottom = shell(0.0), shell(-0.022)
    for k in range(segs):
        k2 = (k + 1) % segs
        light.bm.faces.new((top[k], bottom[k], bottom[k2], top[k2]))
    rim = r * r / (4 * foc)
    ring(dark, r, rim - 0.01, 0.022, segs)
    dark.box((-0.12, -0.12, -0.1), (0.12, 0.12, -0.02))  # mocowanie z tyłu
    focus = Vector((0, -0.05, foc))
    dark.beam((0, -r * 0.98, rim), focus, 0.03)
    for k in (-1, 1):
        dark.beam((k * r * 0.7, r * 0.7, rim), focus, 0.012)
    light.tube(focus + Vector((0, 0, 0.09)), focus - Vector((0, 0, 0.05)), 0.045, 0.06, segments=10)
    trim.tube(focus - Vector((0, 0, 0.05)), focus - Vector((0, 0, 0.06)), 0.05, segments=10)
    aim = Vector(aim).normalized()
    head = Vector(foot) + Vector((0, 0, height))
    m = Matrix.Translation(head + aim * 0.16) @ aim.to_track_quat("Z", "Y").to_matrix().to_4x4()
    place((light, dark, trim), m)
    f = Vector(foot)
    dark.tube(f, head + Vector((0, 0, 0.08)), 0.035, segments=10)
    dark.box(f + Vector((-0.2, -0.2, 0)), f + Vector((0.2, 0.2, 0.025)))
    for a in (90, 210, 330):
        q = math.radians(a)
        dark.beam(f + Vector((math.cos(q) * 0.42, math.sin(q) * 0.42, 0.01)), f + Vector((0, 0, 0.6)), 0.03)
    dark.pipe([head - Vector((0, 0, 0.1)), f + Vector((0.06, 0.05, 0.03)), f + Vector((0.9, 0.05, 0.03))], 0.014, collars=False)
    light.save("Antena_czasza", mats["light"], col)
    dark.save("Antena_konstrukcja", mats["dark"], col)
    trim.save("Antena_konwerter", mats["yellow"], col)


def duct(light, dark, pts, w=0.36, h=0.3):
    """Prostokątny kanał wzdłuż X (pts: x0 -> x1, y, z środka) z kołnierzami i kolanem w dół do dachu."""
    x0, x1, y, z, zr = pts
    light.box((x0, y - w / 2, z - h / 2), (x1, y + w / 2, z + h / 2))
    n = 4
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        dark.box((x - 0.018, y - w / 2 - 0.025, z - h / 2 - 0.025), (x + 0.018, y + w / 2 + 0.025, z + h / 2 + 0.025))
    for i in range(n):  # przetłoczenia usztywniające
        x = x0 + (x1 - x0) * (i + 0.5) / n
        light.box((x - 0.05, y - w / 2 - 0.01, z - h / 2 + 0.05), (x + 0.05, y + w / 2 + 0.01, z + h / 2 - 0.05))
    s = -1 if x1 < x0 else 1
    c = x1 + s * h / 2
    light.box((x1, y - w / 2, z - h / 2), (c + s * h / 2, y + w / 2, z + h / 2))
    light.box((c - h / 2, y - w / 2, zr), (c + h / 2, y + w / 2, z - h / 2))
    dark.box((c - h / 2 - 0.05, y - w / 2 - 0.05, zr - 0.02), (c + h / 2 + 0.05, y + w / 2 + 0.05, zr + 0.06))
    for i in (1, 3):  # stojaki
        x = x0 + (x1 - x0) * i / n
        for k in (-1, 1):
            dark.beam((x, y + k * (w / 2 + 0.04), zr), (x, y + k * (w / 2 + 0.04), z), 0.03)
        dark.beam((x, y - w / 2 - 0.05, z - h / 2 - 0.03), (x, y + w / 2 + 0.05, z - h / 2 - 0.03), 0.03)


def cabinet_door(light, dark, axis, face, out, u0, u1, z0, z1):
    """Drzwiczki na froncie skrzynki: rama, klamka, zawiasy, szczeliny."""
    def p(u, d, z):
        return (u, face + out * d, z) if axis == "y" else (face + out * d, u, z)

    g = 0.035
    light.box(p(u0 + g, 0, z0 + g), p(u1 - g, 0.014, z1 - g))
    dark.box(p(u1 - g - 0.07, 0.014, (z0 + z1) / 2 - 0.05), p(u1 - g - 0.035, 0.04, (z0 + z1) / 2 + 0.05))
    for z in (z0 + 0.1, z1 - 0.14):
        dark.box(p(u0 + g - 0.02, 0, z), p(u0 + g + 0.015, 0.024, z + 0.05))
    for i in range(3):
        z = z0 + 0.1 + i * 0.045
        dark.box(p((u0 + u1) / 2 - (u1 - u0) * 0.2, 0.014, z), p((u0 + u1) / 2 + (u1 - u0) * 0.2, 0.018, z + 0.014))
    light.box(p(u0 - 0.02, 0.03, z1), p(u1 + 0.02, -0.2, z1 + 0.025))  # daszek


def main():
    roofs = bpy.data.collections["Dachy"]
    inst = collection("Instalacje_zewnetrzne")
    mats = {"light": bpy.data.materials["Metal_jasny"], "dark": bpy.data.materials["Metal_ciemny"],
            "steel": bpy.data.materials["Stal_rdza"], "yellow": color_material("Tabliczka", (0.80, 0.62, 0.14))}
    set_texture(mats["light"], "metal_light.jpg")
    set_texture(mats["dark"], "metal_dark.jpg")

    # Agregaty dachowe: biuro i hala (podest z kroku 4 zostaje).
    old = bpy.data.objects["Agregat"]
    bb = [old.matrix_world @ Vector(c) for c in old.bound_box]
    hall = (sum(v.x for v in bb) / 8, sum(v.y for v in bb) / 8, min(v.z for v in bb))
    remove("Agregat", "Agregat_wentylator", "Klimatyzator_zaplecze", "Klimatyzator_zaplecze_wentylator",
           "Kanal_wentylacyjny", "Kanal_wentylacyjny_podpory", "Antena_maszt", "Antena_talerz", "Antena_ramie",
           "Dach_przybudowka_wywietrzniki", "Dach_przybudowka_czapki", "Wywiewki_magazyn",
           "Klimatyzator_hala_bok", "Klimatyzator_hala_bok_detale", "Klimatyzator_przybudowka",
           "Klimatyzator_przybudowka_detale", "Klimatyzator_biuro", "Klimatyzator_biuro_kratka", "Klimatyzator_biuro_rura")
    roof_unit("Agregat_hala", hall, (1.2, 1.0, 0.8), mats, roofs, 180.0)
    roof_unit("Agregat_biuro", (0.35, 13.35, ROOF), (1.75, 0.95, 0.82), mats, roofs)
    light, dark = Mesh(), Mesh()
    duct(light, dark, (-0.53, -2.35, 13.35, ROOF + 0.52, ROOF))
    # Wywietrzniki, włazy i kominki.
    for x, y in ((-7.9, 3.0), (-7.6, 11.6), (-6.0, 2.2), (-6.1, 10.9)):
        turbine(light, dark, (x, y, 6.34 + (x + 8.85) * 0.08), 0.24 if x < -7 else 0.18)
    hatch(light, dark, -6.0, 5.9, 6.34 + (-6.0 + 8.85) * 0.08)
    hatch(light, dark, 1.0, 15.0, ROOF, 0.4)
    for x, y, h in ((-3.3, 12.6, 0.75), (-2.95, 12.6, 0.5)):
        light.tube((x, y, ROOF - 0.05), (x, y, ROOF + h), 0.075, segments=10)
        dark.tube((x, y, ROOF - 0.02), (x, y, ROOF + 0.05), 0.17, 0.09, segments=12)
        dark.tube((x, y, ROOF + h + 0.05), (x, y, ROOF + h + 0.14), 0.15, 0.03, segments=12)
        for k in (-1, 1):
            dark.beam((x + k * 0.06, y, ROOF + h - 0.03), (x + k * 0.06, y, ROOF + h + 0.07), 0.015)
    # Przewód od agregatu do ściany hali.
    dark.pipe([(-0.2, 12.95, ROOF + 0.22), (-0.2, 12.4, ROOF + 0.06), (-3.7, 12.4, ROOF + 0.06), (-3.7, 10.3, ROOF + 0.06),
               (-3.7, 10.24, ROOF + 0.3)], 0.025)
    light.save("Dach_dodatki", mats["light"], roofs)
    dark.save("Dach_dodatki_detale", mats["dark"], roofs)
    dish(mats, roofs, (-3.3, 15.1, ROOF), (-0.35, 0.75, 0.6))

    # Klimatyzatory na ścianach.
    wall_unit("Klimatyzator_hala_bok", (3.4, 10.2, 3.75), 0, mats, inst)
    wall_unit("Klimatyzator_przybudowka", (-9.1, 2.3, 4.15), 90, mats, inst)
    wall_unit("Klimatyzator_biuro", (2.35, 14.95, 3.0), -90, mats, inst)

    # Skrzynki: jasna blacha i drzwiczki.
    boxes = bpy.data.objects["Instalacje_skrzynki"]
    boxes.data.materials[0] = mats["light"]
    light, dark = Mesh(), Mesh()
    for spec in (("y", -0.24, -1, -3.85, -3.25, 0.95, 1.75), ("y", -0.2, -1, -1.0, -0.5, 0.7, 1.25),
                 ("y", -0.22, -1, 3.95, 4.45, 0.85, 1.65), ("y", 10.38, 1, 3.85, 4.4, 1.0, 1.75),
                 ("x", -9.34, -1, 7.05, 7.75, 1.0, 1.95), ("x", -9.26, -1, 6.3, 6.65, 1.15, 1.6),
                 ("y", 13.2, 1, -5.15, -4.65, 0.95, 1.6), ("x", 2.51, 1, 11.85, 12.2, 1.2, 1.8)):
        cabinet_door(light, dark, *spec)
    light.save("Instalacje_drzwiczki", mats["light"], inst)
    dark.save("Instalacje_drzwiczki_detale", mats["dark"], inst)

    # Komin kotła: kołnierze i daszek na nóżkach.
    dark = Mesh()
    for z in (7.0, 7.9):
        dark.tube((-5.25, 4.2, z), (-5.25, 4.2, z + 0.07), 0.36, segments=14)
    dark.save("Komin_wyciagowy_kolnierze", mats["dark"], roofs)

    # Wieża ciśnień: barierka na podeście, drabinka, rura spustowa.
    cx, cy, z = -4.55, 5.1, 13.32
    rail, steel = Mesh(), Mesh()
    pts = [Vector((cx + a * 1.02, cy + b * 1.02, z)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(4):
        a, b = pts[i], pts[(i + 1) % 4]
        for h in (0.42, 0.8):
            rail.beam(a + Vector((0, 0, h)), b + Vector((0, 0, h)), 0.035)
        for k in range(3):
            p = a.lerp(b, k / 3)
            rail.beam(p, p + Vector((0, 0, 0.82)), 0.035)
    for k in (-0.17, 0.17):  # drabinka od tyłu
        rail.beam((cx - 1.0, cy + k, 10.4), (cx - 1.0, cy + k, 15.4), 0.035)
    for i in range(17):
        zz = 10.6 + i * 0.29
        rail.beam((cx - 1.0, cy - 0.17, zz), (cx - 1.0, cy + 0.17, zz), 0.025)
    steel.pipe([(cx, cy, z), (cx, cy, 11.4), (cx, cy + 0.9, 11.4), (cx, cy + 0.9, 10.2)], 0.07)
    for i in range(12):  # klepki / nity na górnej obręczy
        a = 2 * math.pi * i / 12
        rail.box((cx + math.cos(a) * 1.0 - 0.03, cy + math.sin(a) * 1.0 - 0.03, 14.7),
                 (cx + math.cos(a) * 1.0 + 0.03, cy + math.sin(a) * 1.0 + 0.03, 14.77))
    rail.save("Wieza_barierka", mats["dark"], roofs)
    steel.save("Wieza_rura", mats["steel"], roofs)

    # UV dla wszystkiego, co używa jasnej / ciemnej blachy (część brył z v6 nie miała UV).
    for o in bpy.data.objects:
        if o.type != "MESH" or not {m.name for m in o.data.materials if m} & {"Metal_jasny", "Metal_ciemny"}:
            continue
        if any(m and m.name not in ("Metal_jasny", "Metal_ciemny") for m in o.data.materials):
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        world_uv(bm, o.matrix_world, 1.6)
        bm.to_mesh(o.data)
        bm.free()

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
