"""Krok 12 przebudowy Siedziby: schody, barierki i obramowania (siedziba_v16 -> siedziba_v17).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v16.blend \
      -P tools/blender/hq_v17_trims.py -- assets/models/hq/source/siedziba_v17.blend

Skrypt:
  1. schody pożarowe od nowa, w tych samych miejscach: ażurowe stopnie z żółtym noskiem, ceowniki
     ze śrubami, pomosty z krat, słupy dwuteowe na stopach, rurowe poręcze z bortnicą,
  2. barierka na dachu biura z rur na stopach ze śrubami,
  3. obramowania: opaski ze śrubami wokół okien, okucia drzwi biura, obróbki attyk z łączeniami,
     wiatrownice i gąsior na dachu hali, śruby na szyldach,
  4. tekstury na wszystko, co miało goły kolor: żółta i czarna farba, brama, drzwi, ramy, beton.

Nazwy "Schody_pozarowe_*" mają znaczenie w grze: "_stopnie", "_policzki", "_rama" i "_blacha" są tylko
wyglądem (chodzi się po rampach z listy STAIRS w hq_level.gd), "_porecze" i "_slupy" mają kolizję.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, remove, set_texture, world_uv  # noqa: E402
from hq_v14_windows import WINDOWS  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
STEP_RISE = 0.19
RAIL_H = 1.0
UP = Vector((0, 0, 1))
SLOPE = math.tan(math.radians(15.0))

## Materiał -> tekstura z assets/textures/hq_ext (kolorowe drzwi barwi hq_v19_interior.py)
TEXTURED = {
    "Zolty_bhp": "metal_yellow.jpg", "Czarny_bhp": "metal_dark.jpg", "Rama_ciemna": "metal_dark.jpg",
    "Attyka_obrobka": "metal_zinc.jpg", "Brama_lamele": "metal_gate.jpg", "Drzwi_biuro": "metal_door.jpg",
    "Klamka_metal": "metal_light.jpg", "Cokol": "concrete_dark.jpg", "Beton_jasny": "concrete_light.jpg",
    "Schody_beton": "concrete_light.jpg", "Strop_antresoli": "concrete_light.jpg",
}


def textures():
    for name, tex in TEXTURED.items():
        mat = bpy.data.materials.get(name)
        if mat is not None:
            set_texture(mat, tex)


# --- Klocki -----------------------------------------------------------------------------------

def plank(m, a, b, side, t_side, z0, z1):
    """Płaskownik wzdłuż a->b: grubość t_side w kierunku side, od z0 do z1 prostopadle do biegu."""
    a, b, side = Vector(a), Vector(b), Vector(side).normalized()
    d = (b - a).normalized()
    up = side.cross(d).normalized()
    if up.z < 0:
        up = -up
    pts = []
    for z in (z0, z1):
        for p, s in ((a, -1), (b, -1), (b, 1), (a, 1)):
            pts.append(p + side * s * t_side * 0.5 + up * z)
    m.hexa(pts)


def bolt(m, p, normal, r=0.016):
    p, n = Vector(p), Vector(normal).normalized()
    m.tube(p, p + n * 0.014, r, segments=6)


def handrail(solid, detail, a, b, posts, toe=False, height=RAIL_H):
    """Poręcz z rur od a do b: pochwyt, dwa przeciągi, słupki na stopach, opcjonalnie bortnica."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    side = d.cross(UP).normalized()
    solid.tube(a + UP * height, b + UP * height, 0.028, segments=8)
    for k in (0.36, 0.68):
        solid.tube(a + UP * height * k, b + UP * height * k, 0.017, segments=6)
    for i in range(posts):
        p = a.lerp(b, i / (posts - 1))
        solid.tube(p, p + UP * height, 0.024, segments=8)
        detail.tube(p + UP * (height - 0.035), p + UP * (height + 0.033), 0.036, segments=8)  # złączka
        for k in (0.36, 0.68):
            detail.tube(p + UP * (height * k - 0.022), p + UP * (height * k + 0.022), 0.032, segments=8)
        detail.box(p - Vector((0.055, 0.055, 0.0)), p + Vector((0.055, 0.055, 0.012)))
        for sx in (-1, 1):
            bolt(detail, p + Vector((sx * 0.036, -sx * 0.036, 0.012)), UP, 0.011)
    if toe:
        plank(detail, a + UP * 0.02, b + UP * 0.02, side, 0.012, 0.0, 0.11)


def grating(m, x0, y0, x1, y1, z, along_x=True, step=0.075, depth=0.035):
    """Krata pomostowa: rama, płaskowniki co step, pręty poprzeczne."""
    t = 0.007
    m.box((x0, y0, z - depth - 0.01), (x1, y0 + 0.02, z))
    m.box((x0, y1 - 0.02, z - depth - 0.01), (x1, y1, z))
    m.box((x0, y0, z - depth - 0.01), (x0 + 0.02, y1, z))
    m.box((x1 - 0.02, y0, z - depth - 0.01), (x1, y1, z))
    lo, hi = (y0, y1) if along_x else (x0, x1)
    n = max(2, int((hi - lo) / step))
    for i in range(1, n):
        c = lo + (hi - lo) * i / n
        if along_x:
            m.box((x0, c - t / 2, z - depth), (x1, c + t / 2, z - 0.002))
        else:
            m.box((c - t / 2, y0, z - depth), (c + t / 2, y1, z - 0.002))
    lo, hi = (x0, x1) if along_x else (y0, y1)
    n = max(2, int((hi - lo) / 0.16))
    for i in range(1, n):
        c = lo + (hi - lo) * i / n
        if along_x:
            m.box((c - 0.005, y0, z - 0.012), (c + 0.005, y1, z - 0.003))
        else:
            m.box((x0, c - 0.005, z - 0.012), (x1, c + 0.005, z - 0.003))


def flight(name, a, b, width, axis, mats, col, rails=(True, True)):
    a, b = Vector(a), Vector(b)
    rise = b.z - a.z
    n = max(1, round(abs(rise) / STEP_RISE))
    run = Vector((b.x - a.x, b.y - a.y, 0))
    across = Vector((0, 1, 0)) if axis == "x" else Vector((1, 0, 0))
    hw = width * 0.5
    fwd = run.normalized() * (1 if rise > 0 else -1)  # kierunek "pod górę"
    treads, nose, steel = Mesh(), Mesh(), Mesh()
    for i in range(n):
        p0, p1 = a + run * (i / n), a + run * ((i + 1) / n)
        z = a.z + rise * ((i + 1) / n if rise > 0 else i / n)
        lo = Vector((min(p0.x, p1.x), min(p0.y, p1.y), 0)) - across * hw
        hi = Vector((max(p0.x, p1.x), max(p0.y, p1.y), 0)) + across * hw
        edge = p0 if rise > 0 else p1          # przednia krawędź stopnia
        grating(treads, lo.x, lo.y, hi.x, hi.y, z, along_x=(axis == "y"))
        e0 = Vector((edge.x, edge.y, z)) - across * hw - fwd * 0.012
        e1 = Vector((edge.x, edge.y, z)) + across * hw + fwd * 0.04
        nose.box((e0.x, e0.y, z - 0.045), (e1.x, e1.y, z + 0.004))
        mid = (p0 + p1) * 0.5
        for s in (-1, 1):  # śruby stopnia na zewnątrz policzka
            for k in (-0.07, 0.07):
                bolt(steel, Vector((mid.x, mid.y, z - 0.045)) + across * s * (hw + 0.045) + fwd * k, across * s, 0.013)
    d = (b - a).normalized()
    a2, b2 = a - d * 0.04, b + d * 0.04
    for s in (-1, 1):  # policzki z ceownika
        off = across * s * (hw + 0.036)
        plank(steel, a2 + off, b2 + off, across, 0.014, -0.23, 0.02)
        for z0, z1 in ((-0.244, -0.23), (0.02, 0.034)):
            plank(steel, a2 + off + across * s * 0.03, b2 + off + across * s * 0.03, across, 0.075, z0, z1)
    treads.save(name + "_stopnie", mats["dark"], col)
    nose.save(name + "_noski_stopnie", mats["yellow"], col)
    solid, detail = Mesh(), steel
    for s, want in zip((-1, 1), rails):
        if want:
            off = across * s * (hw + 0.04)
            handrail(solid, detail, a + off, b + off, 3 if (b - a).length < 5.5 else 4)
    steel.save(name + "_policzki", mats["steel"], col)
    if any(rails):
        solid.save(name + "_porecze", mats["dark"], col)
    else:
        solid.bm.free()


def h_post(solid, detail, x, y, z0, z1):
    solid.box((x - 0.055, y - 0.055, z0), (x + 0.055, y - 0.043, z1))
    solid.box((x - 0.055, y + 0.043, z0), (x + 0.055, y + 0.055, z1))
    solid.box((x - 0.006, y - 0.045, z0), (x + 0.006, y + 0.045, z1))
    detail.box((x - 0.12, y - 0.12, z0), (x + 0.12, y + 0.12, z0 + 0.018))
    for sx in (-1, 1):
        for sy in (-1, 1):
            bolt(detail, (x + sx * 0.09, y + sy * 0.09, z0 + 0.018), UP, 0.017)
    for s in (-1, 1):  # żeberka stopy
        detail.hexa([(x + s * 0.055, y - 0.006, z0 + 0.018), (x + s * 0.11, y - 0.006, z0 + 0.018),
                     (x + s * 0.11, y + 0.006, z0 + 0.018), (x + s * 0.055, y + 0.006, z0 + 0.018),
                     (x + s * 0.055, y - 0.006, z0 + 0.14), (x + s * 0.06, y - 0.006, z0 + 0.14),
                     (x + s * 0.06, y + 0.006, z0 + 0.14), (x + s * 0.055, y + 0.006, z0 + 0.14)])


def landing(name, mn, mx, mats, col, posts_to, rails, post_min_x=None, brace=None):
    x0, y0, x1, y1, z = mn[0], mn[1], mx[0], mx[1], mx[2]
    plate, frame, posts, rail = Mesh(), Mesh(), Mesh(), Mesh()
    grating(plate, x0, y0, x1, y1, z, along_x=(x1 - x0) >= (y1 - y0))
    for ya, s in ((y0, 1), (y1, -1)):  # rama z ceowników
        frame.box((x0, ya, z - 0.2), (x1, ya + s * 0.014, z - 0.045))
        for zz in (z - 0.2, z - 0.059):
            frame.box((x0, ya, zz), (x1, ya + s * 0.07, zz + 0.014))
    for xa, s in ((x0, 1), (x1, -1)):
        frame.box((xa, y0, z - 0.2), (xa + s * 0.014, y1, z - 0.045))
    spots = [(x, y) for x in (x0 + 0.06, x1 - 0.06) for y in (y0 + 0.06, y1 - 0.06) if post_min_x is None or x > post_min_x]
    for px, py in spots:
        h_post(posts, frame, px, py, posts_to, z - 0.2)
        for s in (-1, 1):
            bolt(frame, (px + s * 0.03, y0 if py < (y0 + y1) / 2 else y1, z - 0.12),
                 (0, -1 if py < (y0 + y1) / 2 else 1, 0), 0.016)
    if brace is not None:  # stężenie na krzyż w płaszczyźnie y = brace, z węzłem pośrodku
        xa, xb, za, zb = x0 + 0.08, x1 - 0.08, posts_to + 0.35, z - 0.3
        frame.beam((xa, brace, za), (xb, brace, zb), 0.035)
        frame.beam((xa, brace + 0.02, zb), (xb, brace + 0.02, za), 0.035)
        cx, cz = (xa + xb) / 2, (za + zb) / 2
        frame.box((cx - 0.08, brace - 0.012, cz - 0.08), (cx + 0.08, brace + 0.03, cz + 0.08))
    corners = {"x0": ((x0, y0), (x0, y1)), "x1": ((x1, y0), (x1, y1)), "y0": ((x0, y0), (x1, y0)), "y1": ((x0, y1), (x1, y1))}
    for side in rails:
        (ax, ay), (bx, by) = corners[side]
        length = math.hypot(bx - ax, by - ay)
        handrail(rail, frame, (ax, ay, z), (bx, by, z), 2 if length < 1.4 else 3, toe=True)
    plate.save(name + "_blacha", mats["dark"], col)
    frame.save(name + "_rama", mats["steel"], col)
    posts.save(name + "_slupy", mats["steel"], col)
    rail.save(name + "_porecze", mats["dark"], col)


# --- Obramowania ---------------------------------------------------------------------------------

def window_trims(mats, col):
    trim, bolts, cap = Mesh(), Mesh(), Mesh()
    for name, (axis, plane, outer, u0, u1, z0, z1) in WINDOWS.items():
        if outer is None:
            continue
        s = 1.0 if outer > plane else -1.0

        def p(u, d, z):
            return Vector((u, outer + s * d, z)) if axis == "x" else Vector((outer + s * d, u, z))

        w, t = 0.085, 0.028
        trim.box(p(u0 - w, -0.03, z0), p(u0, t, z1 + w))
        trim.box(p(u1, -0.03, z0), p(u1 + w, t, z1 + w))
        trim.box(p(u0, -0.03, z1), p(u1, t, z1 + w))
        n = p(0, 1, 0) - p(0, 0, 0)
        for u in (u0 - w / 2, u1 + w / 2):
            k = max(2, round((z1 - z0) / 0.5) + 1)
            for i in range(k):
                bolts_z = z0 + 0.08 + (z1 - z0 - 0.08) * i / (k - 1)
                bolt(bolts, p(u, t, bolts_z), n, 0.014)
        k = max(2, round((u1 - u0) / 0.5))
        for i in range(1, k):
            bolt(bolts, p(u0 + (u1 - u0) * i / k, t, z1 + w / 2), n, 0.014)
        # Okapnik nad oknem (ze spadkiem).
        a, b = u0 - w - 0.03, u1 + w + 0.03
        pts = [p(a, -0.02, z1 + w), p(b, -0.02, z1 + w), p(b, 0.09, z1 + w - 0.005), p(a, 0.09, z1 + w - 0.005),
               p(a, -0.02, z1 + w + 0.05), p(b, -0.02, z1 + w + 0.05), p(b, 0.09, z1 + w + 0.015), p(a, 0.09, z1 + w + 0.015)]
        cap.hexa(pts)
    trim.save("Okna_opaski", mats["frame"], col)
    bolts.save("Okna_sruby", mats["light"], col)
    cap.save("Okna_okapniki", mats["zinc"], col)


def coping(m, joints, a, b, top, w=0.3):
    """Obróbka attyki: blacha z kapinosami po bokach i listwami na łączeniach co ~1,5 m."""
    a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
    d = (b - a).normalized()
    s = Vector((-d.y, d.x, 0))
    h = w / 2

    def slab(p, q, half, z0, z1):
        c = [p - s * half, q - s * half, q + s * half, p + s * half]
        m_.hexa([v + UP * z0 for v in c] + [v + UP * z1 for v in c])

    m_ = m
    a0, b0 = a - d * h, b + d * h
    slab(a0, b0, h, top - 0.045, top)
    for k in (-1, 1):
        plank(m, a0 + s * k * (h - 0.006) + UP * top, b0 + s * k * (h - 0.006) + UP * top, s, 0.012, -0.12, -0.02)
    m_ = joints
    n = max(1, round((b - a).length / 1.5))
    for i in range(n + 1):
        c = a.lerp(b, i / n)
        slab(c - d * 0.035, c + d * 0.035, h + 0.012, top - 0.05, top + 0.007)


def main():
    textures()
    col = bpy.data.collections["Schody_pozarowe"]
    roofs = bpy.data.collections["Dachy"]
    doors = bpy.data.collections["Drzwi_i_brama"]
    det = bpy.data.collections["Detale_zewnetrzne"]
    mats = {"dark": bpy.data.materials["Metal_ciemny"], "steel": bpy.data.materials["Stal_rdza"],
            "yellow": bpy.data.materials["Zolty_bhp"], "light": bpy.data.materials["Metal_jasny"],
            "zinc": bpy.data.materials["Attyka_obrobka"], "frame": bpy.data.materials["Rama_ciemna"]}

    # 1. Schody pożarowe: ta sama geometria co w hq_v13_stairs.py (rampy w grze bez zmian).
    remove(*[o.name for o in bpy.data.objects if o.name.startswith("Schody_pozarowe_")])
    z_mid, z_top = 2.885, 5.77
    flight("Schody_pozarowe_A1", (3.425, 11.8, 0.0), (3.425, 15.6, z_mid), 0.85, "y", mats, col, (True, False))
    landing("Schody_pozarowe_L1", (3.0, 15.6), (4.7, 16.4, z_mid), mats, col, 0.0, ("y1", "x0", "x1"), brace=16.34)
    flight("Schody_pozarowe_A2", (4.275, 15.6, z_mid), (4.275, 11.8, z_top), 0.85, "y", mats, col, (False, True))
    landing("Schody_pozarowe_L2", (2.0, 11.0), (4.7, 11.8, z_top), mats, col, 0.0, ("y0", "x1"), post_min_x=2.5)
    flight("Schody_pozarowe_S", (2.0, 11.4, z_top), (1.0, 11.4, 5.25), 0.6, "x", mats, col, (False, False))
    flight("Schody_pozarowe_B", (0.6, 11.2, 5.25), (-4.4, 11.2, 9.15), 0.8, "x", mats, col, (False, True))
    landing("Schody_pozarowe_LB", (-5.2, 10.4), (-4.4, 11.6, 9.15), mats, col, 6.65, ("y1", "x0"), brace=11.54)

    # 2. Barierka na dachu biura.
    remove(*[o.name for o in bpy.data.objects if o.name.startswith("Barierka_biuro_")])
    solid, detail = Mesh(), Mesh()
    for (ax, ay), (bx, by) in (((2.25, 10.34), (2.25, 10.9)), ((2.25, 11.9), (2.25, 16.1)),
                               ((2.25, 16.1), (-4.25, 16.1)), ((-4.25, 16.1), (-4.25, 13.15))):
        n = max(2, round(math.hypot(bx - ax, by - ay) / 1.4) + 1)
        handrail(solid, detail, (ax, ay, 5.777), (bx, by, 5.777), n)
    solid.save("Barierka_biuro_rury", mats["dark"], roofs)
    detail.save("Barierka_biuro_stopy", mats["steel"], roofs)

    # 3. Obramowania.
    window_trims(mats, bpy.data.collections["Okna"])
    remove("Obrobka_attyki_zaplecze", "Obrobka_attyki_magazyn")
    m, j = Mesh(), Mesh()
    for a, b in (((2.25, 10.36), (2.25, 16.1)), ((2.25, 16.1), (-4.25, 16.1)), ((-4.25, 16.1), (-4.25, 13.16))):
        coping(m, j, a, b, 5.77)
    for a, b in (((-9.0, 0.9), (-5.06, 0.9)), ((-9.0, 0.9), (-9.0, 12.9)), ((-9.0, 12.9), (-4.05, 12.9)), ((-4.05, 12.9), (-4.05, 10.36))):
        coping(m, j, a, b, 6.77)
    m.save("Obrobka_attyki", mats["zinc"], roofs)
    j.save("Obrobka_attyki_laczenia", mats["light"], roofs)

    # Wiatrownice na szczytach i gąsiory (hala i świetlik).
    boards, ridge = Mesh(), Mesh()
    t = 0.2 / math.cos(math.radians(15.0))
    for x, y0, zc, half in ((5.27, 5.1, 9.0 + 5.1 * SLOPE, 5.45), (-5.27, 5.1, 9.0 + 5.1 * SLOPE, 5.45),
                            (4.17, 5.1, 11.25 + 1.2 * SLOPE, 1.45), (-4.17, 5.1, 11.25 + 1.2 * SLOPE, 1.45)):
        for s in (-1, 1):
            a = Vector((x, y0, zc + t))
            b = Vector((x, y0 + s * half, zc + t - half * SLOPE))
            plank(boards, a, b, (1, 0, 0), 0.05, -0.27, 0.03)
            for k in range(1, 8 if half > 3 else 3):
                p = a.lerp(b, k / (8 if half > 3 else 3)) - UP * 0.12
                bolt(ridge, p + Vector((math.copysign(0.025, x), 0, 0)), (math.copysign(1, x), 0, 0), 0.018)
    for x0, x1, zc in ((3.95, 5.3, 9.0 + 5.1 * SLOPE + t), (-4.2, 4.2, 11.25 + 1.2 * SLOPE + t)):
        for s in (-1, 1):
            plank(ridge, (x0, 5.1, zc + 0.012), (x1, 5.1, zc + 0.012), (0, 1, 0), 0.01, 0.0, 0.03)
            ridge.hexa([(x0, 5.1, zc + 0.01), (x1, 5.1, zc + 0.01), (x1, 5.1 + s * 0.28, zc + 0.01 - 0.28 * SLOPE),
                        (x0, 5.1 + s * 0.28, zc + 0.01 - 0.28 * SLOPE), (x0, 5.1, zc + 0.03), (x1, 5.1, zc + 0.03),
                        (x1, 5.1 + s * 0.28, zc + 0.03 - 0.28 * SLOPE), (x0, 5.1 + s * 0.28, zc + 0.03 - 0.28 * SLOPE)])
    boards.save("Dach_wiatrownice", mats["dark"], roofs)
    ridge.save("Dach_gasior", mats["zinc"], roofs)

    # Drzwi biura: okucia jeżdżą ze skrzydłem (dzieci), opaska ze śrubami na ścianie.
    leaf = bpy.data.objects["Drzwi_biuro_front"]
    zinc, dark = Mesh(), Mesh()
    for x0, x1 in ((2.288, 2.298), (2.232, 2.242)):
        zinc.box((x0, 10.66, 0.05), (x1, 11.54, 0.32))  # kopnik z obu stron
    zinc.box((2.288, 11.3, 0.9), (2.3, 11.5, 1.14))  # szyld klamki
    for ya, yb, za, zb in ((10.79, 11.41, 1.27, 1.31), (10.79, 11.41, 1.79, 1.83), (10.79, 10.83, 1.27, 1.83), (11.37, 11.41, 1.27, 1.83)):
        dark.box((2.29, ya, za), (2.325, yb, zb))
    for ya, yb in ((10.98, 11.0), (11.19, 11.21)):
        dark.box((2.29, ya, 1.3), (2.318, yb, 1.8))
    for z in (0.35, 1.05, 1.85):  # zawiasy
        dark.tube((2.31, 10.625, z), (2.31, 10.625, z + 0.13), 0.016, segments=8)
    # Uszczelki: bez nich przez szpary przy skrzydle i między lamelami bramy było widać wnętrze.
    dark.box((2.25, 10.604, 0.02), (2.28, 10.625, 2.07))
    dark.box((2.25, 11.575, 0.02), (2.28, 11.596, 2.07))
    dark.box((2.25, 10.604, 2.07), (2.28, 11.596, 2.096))
    seal = Mesh()
    for i in range(1, 8):
        seal.box((4.69, 1.21, i * 0.5 - 0.02), (4.73, 5.39, i * 0.5 + 0.02))
    seal.save("Brama_garazowa_uszczelki", mats["frame"], doors, parent=bpy.data.objects["Brama_garazowa"])
    zinc.save("Drzwi_biuro_front_okucia", mats["zinc"], doors, parent=leaf)
    dark.save("Drzwi_biuro_front_ramka", mats["frame"], doors, parent=leaf)
    b = Mesh()
    for y in (10.55, 11.65):
        for z in (0.15, 0.75, 1.4, 2.05):
            bolt(b, (2.42, y, z), (1, 0, 0), 0.014)
    # Szyld przy bramie i tablica na maszcie: śruby w narożnikach, rama bramy: śruby na słupkach.
    for y in (5.96, 7.2, 8.44):
        for z in (2.51, 3.99):
            bolt(b, (4.97, y, z), (1, 0, 0), 0.02)
    for y in (1.2, 5.4):
        for i in range(6):
            bolt(b, (5.02, y, 0.35 + i * 0.7), (1, 0, 0), 0.022)
    b.save("Sruby_front", mats["light"], det)

    # 4. UV w skali świata dla brył, które miały dotąd goły kolor.
    names = set(TEXTURED) | {"Metal_ciemny", "Metal_jasny"}
    for o in bpy.data.objects:
        if o.type != "MESH" or not o.data.materials or not all(m and m.name in names for m in o.data.materials):
            continue
        big = any(m.name in ("Cokol", "Beton_jasny", "Schody_beton", "Strop_antresoli") for m in o.data.materials)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        world_uv(bm, o.matrix_world, 2.5 if big else 1.6)
        bm.to_mesh(o.data)
        bm.free()

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


if __name__ == "__main__":
    main()
