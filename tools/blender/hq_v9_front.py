"""Krok 3 przebudowy Siedziby: front hali (siedziba_v8 -> siedziba_v9).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v8.blend \
      -P tools/blender/hq_v9_front.py -- assets/models/hq/source/siedziba_v9.blend

Współrzędne Blendera: ściana z bramą to x = 4,9 (na zewnątrz +x), brama y 1,1..5,5 i do 4,25 m,
szyld nad bramą z 4,85..6,05. Patrząc na bramę z ulicy, lewa strona to y = 0, prawa (biuro) y = 10,2.
Skrypt dodaje:
  1. daszek nad bramą: stalowa rama, blacha na dachu (lekki spadek od ściany), obróbka w żółto-czarne
     pasy (tekstura generowana w skrypcie), dwa ukośne cięgna do ściany,
  2. belkę z wciągarką nad lewą stroną daszku (dwuteownik, wózek, łańcuch, hak),
  3. dwie lampy na wysięgnikach nad szyldem; stare kinkiety przy bramie schodzą pod daszek.
"""
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1]

WALL_X = 4.9
CAN_Y0, CAN_Y1 = 0.35, 5.95        # daszek (szerzej niż brama 1,1..5,5)
CAN_OUT = 1.0                      # wysięg daszku od ściany (płytki, jak na wizualizacji)
CAN_Z_WALL, CAN_Z_OUT = 4.72, 4.60 # góra daszku przy ścianie i na końcu (spadek na zewnątrz)
FASCIA_H = 0.26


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
                loop[uv].uv = ((p.y + p.z) / scale, (p.z - p.y) / scale)  # pasy po skosie
            else:
                loop[uv].uv = ((p.x + p.z) / scale, (p.z - p.x) / scale)


def mesh(name, verts, faces, mat, collection, uv_scale=1.0):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(v) for v in verts], [], faces)
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    world_uv(bm, obj.matrix_world, uv_scale)
    bm.to_mesh(me)
    bm.free()
    return obj


BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def box(name, mn, mx, mat, collection, uv_scale=1.0):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    return mesh(name, v, BOX_F, mat, collection, uv_scale)


def beam(name, a, b, t, mat, collection):
    """Pręt o przekroju t x t od punktu a do b."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-4:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(d).normalized()
    h = t * 0.5
    v = []
    for p in (a, b):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            v.append(p + side * sx * h + up * sy * h)
    f = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return mesh(name, [tuple(p) for p in v], f, mat, collection)


def hazard_material():
    """Żółto-czarne pasy po skosie (obrazek generowany i pakowany do pliku)."""
    img = bpy.data.images.get("pasy_bhp")
    if img is None:
        n = 128
        img = bpy.data.images.new("pasy_bhp", n, n)
        px = []
        for yy in range(n):
            for xx in range(n):
                stripe = ((xx + yy) // (n // 4)) % 2 == 0
                px += [0.95, 0.72, 0.08, 1.0] if stripe else [0.08, 0.08, 0.09, 1.0]
        img.pixels = px
        img.pack()
    m = bpy.data.materials.new("Pasy_bhp_daszek")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.7
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def main():
    col = bpy.data.collections["Drzwi_i_brama"]
    det = bpy.data.collections["Detale_zewnetrzne"]
    roof = bpy.data.materials["Dach_blacha"]
    steel = bpy.data.materials["Stal_rdza"]
    dark = bpy.data.materials["Metal_ciemny"]
    yellow = bpy.data.materials["Zolty_bhp"]
    light = bpy.data.materials["Swiatlo"]
    hazard = hazard_material()

    x0, x1 = WALL_X + 0.02, WALL_X + CAN_OUT
    t = 0.07
    # 1. Daszek: blacha (pochyła płyta), obróbka w pasy z trzech stron, cięgna.
    v = [(x0, CAN_Y0, CAN_Z_WALL - t), (x1, CAN_Y0, CAN_Z_OUT - t), (x1, CAN_Y1, CAN_Z_OUT - t), (x0, CAN_Y1, CAN_Z_WALL - t),
         (x0, CAN_Y0, CAN_Z_WALL), (x1, CAN_Y0, CAN_Z_OUT), (x1, CAN_Y1, CAN_Z_OUT), (x0, CAN_Y1, CAN_Z_WALL)]
    mesh("Daszek_blacha", v, BOX_F, roof, col, 3.0)
    fz0 = CAN_Z_OUT - FASCIA_H
    box("Daszek_obrobka_przod", (x1 - 0.08, CAN_Y0 - 0.06, fz0), (x1 + 0.04, CAN_Y1 + 0.06, CAN_Z_OUT + 0.04), hazard, col, 1.2)
    for name, ya, yb in (("lewa", CAN_Y0 - 0.06, CAN_Y0 + 0.04), ("prawa", CAN_Y1 - 0.04, CAN_Y1 + 0.06)):
        box("Daszek_obrobka_" + name, (x0, ya, fz0 + 0.06), (x1 - 0.08, yb, CAN_Z_WALL + 0.02), hazard, col, 1.2)
    # Rama pod blachą: belka przy ścianie i dwie poprzeczki.
    box("Daszek_belka_sciana", (x0, CAN_Y0, CAN_Z_WALL - t - 0.14), (x0 + 0.14, CAN_Y1, CAN_Z_WALL - t), steel, col, 1.5)
    for i, y in enumerate((CAN_Y0 + 1.9, CAN_Y1 - 1.9)):
        beam("Daszek_poprzeczka_%d" % i, (x0, y, CAN_Z_WALL - t - 0.06), (x1 - 0.08, y, CAN_Z_OUT - t - 0.06), 0.1, steel, col)
    # Cięgna: z rogów daszku do ściany wysoko nad szyldem (poza szyldem, który ma y 1,7..4,9).
    for i, y in enumerate((CAN_Y0 + 0.15, CAN_Y1 - 0.15)):
        beam("Daszek_ciegno_%d" % i, (x1 - 0.1, y, CAN_Z_OUT + 0.02), (WALL_X + 0.04, y, 6.75), 0.05, dark, col)
        box("Daszek_kotwa_%d" % i, (WALL_X, y - 0.1, 6.65), (WALL_X + 0.06, y + 0.1, 6.9), steel, col, 1.5)

    # 2. Belka z wciągarką (nad lewą częścią bramy, hak wisi przed daszkiem).
    by, bz, blen = 2.2, 7.15, 1.6
    box("Wciagarka_mocowanie", (WALL_X, by - 0.22, bz - 0.25), (WALL_X + 0.06, by + 0.22, bz + 0.55), steel, det, 1.5)
    box("Wciagarka_belka_dol", (WALL_X, by - 0.13, bz), (WALL_X + blen, by + 0.13, bz + 0.04), steel, det, 1.5)
    box("Wciagarka_belka_srodek", (WALL_X, by - 0.03, bz + 0.04), (WALL_X + blen, by + 0.03, bz + 0.28), steel, det, 1.5)
    box("Wciagarka_belka_gora", (WALL_X, by - 0.13, bz + 0.28), (WALL_X + blen, by + 0.13, bz + 0.32), steel, det, 1.5)
    box("Wciagarka_ogranicznik", (WALL_X + blen - 0.05, by - 0.13, bz - 0.06), (WALL_X + blen, by + 0.13, bz + 0.32), steel, det, 1.5)
    tx = WALL_X + blen - 0.3
    box("Wciagarka_wozek", (tx - 0.16, by - 0.14, bz - 0.22), (tx + 0.16, by + 0.14, bz), yellow, det)
    box("Wciagarka_lancuch", (tx - 0.025, by - 0.025, 5.15), (tx + 0.025, by + 0.025, bz - 0.22), dark, det)
    box("Wciagarka_hak", (tx - 0.07, by - 0.03, 4.95), (tx + 0.07, by + 0.03, 5.18), yellow, det)

    # 3. Lampy na wysięgnikach nad szyldem.
    for i, y in enumerate((3.6, 5.2)):
        box("Lampa_wysiegnik_%d_mocowanie" % i, (WALL_X, y - 0.08, 6.5), (WALL_X + 0.05, y + 0.08, 6.75), dark, det)
        beam("Lampa_wysiegnik_%d_ramie" % i, (WALL_X + 0.04, y, 6.65), (WALL_X + 0.62, y, 6.72), 0.05, dark, det)
        box("Lampa_wysiegnik_%d_klosz" % i, (WALL_X + 0.45, y - 0.16, 6.52), (WALL_X + 0.78, y + 0.16, 6.7), dark, det)
        box("Lampa_wysiegnik_%d_zarowka" % i, (WALL_X + 0.5, y - 0.1, 6.5), (WALL_X + 0.73, y + 0.1, 6.53), light, det)

    # Stare kinkiety przy bramie - pod daszek.
    for name in ("Lampa_zewn_1", "Lampa_zewn_1_klosz", "Lampa_zewn_2", "Lampa_zewn_2_klosz"):
        o = bpy.data.objects.get(name)
        if o is not None:
            o.matrix_world = Matrix.Translation((0, 0, -0.55)) @ o.matrix_world

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
