"""Krok 4 przebudowy Siedziby: wyposażenie dachu hali (siedziba_v10 -> siedziba_v11).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v10.blend \
      -P tools/blender/hq_v11_rooftop.py -- assets/models/hq/source/siedziba_v11.blend

Dach hali (z hq_v7_roof.py): kalenica wzdłuż X na y = 5,1, spadek 15°, okap 9 m; świetlik
x -3,9..3,9, y 3,9..6,3 (do ~11,6 m). Brama/front na x = 4,9, tył na x = -4,9.
Skrypt dodaje:
  1. wieżę ciśnień na kalenicy za świetlikiem (cztery nogi, stężenia, zbiornik, stożkowy daszek),
  2. maszt z pustą tablicą nad frontowym szczytem (słupy, zastrzały, rama, tablica na napis),
  3. rdzawy komin z kołnierzami i trzema odciągami na prawej połaci z tyłu,
  4. agregat klimatyzacji na stalowym podeście na prawej połaci.
"""
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1]

YM = 5.1
EAVE = 9.0
SLOPE = math.tan(math.radians(15.0))
ROOF_T = 0.2 / math.cos(math.radians(15.0))
BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def roof_top(y: float) -> float:
    """Wierzch połaci nad punktem y."""
    return EAVE + min(y, 10.2 - y) * SLOPE + ROOF_T


def world_uv(bm, mw, scale):
    uv = bm.loops.layers.uv.verify()
    rot = mw.to_3x3()
    for f in bm.faces:
        n = (rot @ f.normal).normalized()
        for loop in f.loops:
            p = mw @ loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.x / scale, p.y / scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (p.y / scale, p.z / scale)
            else:
                loop[uv].uv = (p.x / scale, p.z / scale)


def finish(name, bm, mat, collection, uv_scale=1.5):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    world_uv(bm, Matrix.Identity(4), uv_scale)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    return obj


def box(name, mn, mx, mat, collection, uv_scale=1.5):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                     (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]]
    for f in BOX_F:
        bm.faces.new([vs[i] for i in f])
    return finish(name, bm, mat, collection, uv_scale)


def beam(name, a, b, t, mat, collection):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-4:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(d).normalized()
    h = t * 0.5
    bm = bmesh.new()
    vs = []
    for p in (a, b):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append(bm.verts.new(p + side * sx * h + up * sy * h))
    for f in [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]:
        bm.faces.new([vs[i] for i in f])
    return finish(name, bm, mat, collection)


def cylinder(name, center, r_bottom, r_top, height, mat, collection, segments=14, uv_scale=1.5):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=r_bottom, radius2=r_top, depth=height)
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(center) + Vector((0, 0, height * 0.5)))
    return finish(name, bm, mat, collection, uv_scale)


def main():
    col = bpy.data.collections["Dachy"]
    steel = bpy.data.materials["Stal_rdza"]
    dark = bpy.data.materials["Metal_ciemny"]
    light = bpy.data.materials["Metal_jasny"]
    sheet = bpy.data.materials["Dach_blacha"]
    frame_mat = bpy.data.materials["Rama_ciemna"]
    board_mat = bpy.data.materials.get("Szyld_tlo_napisu") or bpy.data.materials.new("Szyld_tlo_napisu")
    board_mat.use_nodes = True
    next(n for n in board_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.86, 0.8, 0.66, 1.0)

    # 1. Wieża ciśnień (za świetlikiem, na kalenicy).
    cx, cy = -4.55, YM
    half = 0.55
    legs_top = 13.2
    legs = [(cx - half, cy - 0.7), (cx + half, cy - 0.7), (cx + half, cy + 0.7), (cx - half, cy + 0.7)]
    for i, (lx, ly) in enumerate(legs):
        base = (lx, ly, roof_top(ly) - 0.05)
        top = (cx + (lx - cx) * 0.75, cy + (ly - cy) * 0.75, legs_top)
        beam("Wieza_noga_%d" % i, base, top, 0.14, steel, col)
    for i in range(4):  # stężenia na krzyż między sąsiednimi nogami
        (ax, ay), (bx, by) = legs[i], legs[(i + 1) % 4]
        z0 = max(roof_top(ay), roof_top(by)) + 0.3
        beam("Wieza_stezenie_%da" % i, (ax, ay, z0), (cx + (bx - cx) * 0.8, cy + (by - cy) * 0.8, legs_top - 0.4), 0.05, steel, col)
        beam("Wieza_stezenie_%db" % i, (bx, by, z0), (cx + (ax - cx) * 0.8, cy + (ay - cy) * 0.8, legs_top - 0.4), 0.05, steel, col)
    box("Wieza_podest", (cx - 1.05, cy - 1.05, legs_top), (cx + 1.05, cy + 1.05, legs_top + 0.12), steel, col)
    cylinder("Wieza_zbiornik", (cx, cy, legs_top + 0.12), 0.95, 0.95, 2.1, sheet, col, 16, 3.0)
    for i, z in enumerate((legs_top + 0.75, legs_top + 1.5)):
        cylinder("Wieza_obrecz_%d" % i, (cx, cy, z), 0.99, 0.99, 0.07, dark, col, 16)
    cylinder("Wieza_daszek", (cx, cy, legs_top + 2.22), 1.08, 0.12, 0.65, dark, col, 16)
    cylinder("Wieza_wywiewka", (cx, cy, legs_top + 2.87), 0.12, 0.12, 0.2, dark, col, 8)

    # 2. Maszt z tablicą nad frontowym szczytem (tablica przodem do ulicy, +x).
    bx = 4.6
    y0, y1 = 1.6, 6.6
    bz0, bz1 = 11.9, 13.4
    posts = (1.8, YM, 6.4)
    for i, py in enumerate(posts):
        beam("Maszt_slup_%d" % i, (bx - 0.1, py, roof_top(py) - 0.05), (bx - 0.1, py, bz1 + 0.15), 0.12, steel, col)
        if py < 3.8 or py > 6.4 - 0.01:  # środkowy słup bez zastrzału - stoi przed świetlikiem
            beam("Maszt_zastrzal_%d" % i, (bx - 1.6, py, roof_top(py) - 0.05), (bx - 0.15, py, bz0 + 0.6), 0.08, steel, col)
    box("Maszt_rama", (bx - 0.05, y0 - 0.1, bz0 - 0.1), (bx + 0.08, y1 + 0.1, bz1 + 0.1), frame_mat, col)
    box("Maszt_tablica", (bx + 0.06, y0, bz0), (bx + 0.12, y1, bz1), board_mat, col)
    box("Maszt_pomost", (bx - 0.4, y0, bz0 - 0.25), (bx + 0.1, y1, bz0 - 0.18), steel, col)
    for i, ly in enumerate((2.6, 4.1, 5.6)):  # lampy oświetlające tablicę
        beam("Maszt_lampa_%d_ramie" % i, (bx + 0.08, ly, bz1 + 0.05), (bx + 0.5, ly, bz1 + 0.25), 0.04, dark, col)
        box("Maszt_lampa_%d_klosz" % i, (bx + 0.4, ly - 0.12, bz1 + 0.12), (bx + 0.62, ly + 0.12, bz1 + 0.27), dark, col)

    # 3. Komin z odciągami (prawa połać, z tyłu).
    kx, ky = -2.2, 8.3
    kz = roof_top(ky) - 0.1
    top = 14.2
    cylinder("Komin_hala", (kx, ky, kz), 0.24, 0.24, top - kz, steel, col, 12)
    for i, z in enumerate((kz + 0.3, 11.8, 13.4)):
        cylinder("Komin_hala_kolnierz_%d" % i, (kx, ky, z), 0.3, 0.3, 0.08, dark, col, 12)
    cylinder("Komin_hala_daszek", (kx, ky, top + 0.15), 0.42, 0.05, 0.3, dark, col, 12)
    for i in range(3):
        box("Komin_hala_wspornik_%d" % i, (kx - 0.03 + 0.0, ky - 0.03, top), (kx + 0.03, ky + 0.03, top + 0.16), dark, col)
    for i, (gx, gy) in enumerate(((kx - 1.6, ky - 1.2), (kx + 1.5, ky - 1.0), (kx + 0.2, ky + 1.5))):
        beam("Komin_hala_odciag_%d" % i, (kx, ky, 12.9), (gx, gy, roof_top(gy)), 0.025, dark, col)

    # 4. Agregat na podeście (prawa połać, przed kominem).
    ax0, ax1, ay0, ay1 = -0.9, 0.5, 6.9, 8.1
    deck = roof_top(ay0) + 0.12
    for i, (px, py) in enumerate(((ax0, ay0), (ax1, ay0), (ax1, ay1), (ax0, ay1))):
        box("Agregat_noga_%d" % i, (px - 0.04, py - 0.04, roof_top(py) - 0.05), (px + 0.04, py + 0.04, deck), steel, col)
    box("Agregat_podest", (ax0 - 0.05, ay0 - 0.05, deck), (ax1 + 0.05, ay1 + 0.05, deck + 0.08), steel, col)
    box("Agregat", (ax0 + 0.1, ay0 + 0.1, deck + 0.08), (ax1 - 0.1, ay1 - 0.1, deck + 0.9), light, col)
    cylinder("Agregat_wentylator", ((ax0 + ax1) * 0.5, (ay0 + ay1) * 0.5, deck + 0.9), 0.4, 0.4, 0.06, dark, col, 14)
    beam("Agregat_rura", (ax0 + 0.2, ay0 + 0.2, deck + 0.3), (ax0 + 0.2, 6.5, roof_top(6.5) + 0.1), 0.1, dark, col)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
