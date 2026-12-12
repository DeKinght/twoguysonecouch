"""Krok 2 przebudowy Siedziby: blacha falista na hali i stalowe słupy (siedziba_v7 -> siedziba_v8).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v7.blend \
      -P tools/blender/hq_v8_walls.py -- assets/models/hq/source/siedziba_v8.blend

Współrzędne Blendera jak w hq_v7_roof.py (hala x -4,9..4,9, y 0..10,2, brama na x = 4,9).
Skrypt:
  1. zewnętrzne lica ścian hali i świetlika dostają blachę falistą (wall_corrugated.jpg,
     żeberka pionowo, UV w skali świata); lica od środka hali zostają gładkie (Sciana_hala),
  2. stawia stalowe słupy (steel_rust.jpg) na narożnikach hali i w połowie długich ścian,
     od ziemi do okapu.
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures", "hq_ext")

X0, X1, Y0, Y1 = -4.9, 4.9, 0.0, 10.2
HALL_CENTER = Vector(((X0 + X1) * 0.5, (Y0 + Y1) * 0.5, 4.5))
WALL_UV = 2.0          # obrazek blachy = ok. 2 m szerokości (żeberka co ~15 cm)
STEEL_UV = 1.5
COL = 0.32             # przekrój słupa
COL_TOP = 9.05
WALLS = ["Hala_sciana_wschodnia", "Hala_sciana_zachodnia", "Hala_sciana_polnocna", "Hala_sciana_poludniowa",
         "Swietlik_sciana_L_dol", "Swietlik_sciana_P_dol", "Swietlik_sciana_L_gora", "Swietlik_sciana_P_gora",
         "Swietlik_szczyt_przod", "Swietlik_szczyt_tyl"]


def image_material(name: str, image: str):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(TEX, image), check_existing=True)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def world_uv(bm, mw, faces, scale):
    uv = bm.loops.layers.uv.verify()
    rot = mw.to_3x3()
    for f in faces:
        n = (rot @ f.normal).normalized()
        for loop in f.loops:
            p = mw @ loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.x / scale, p.y / scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (p.y / scale, p.z / scale)
            else:
                loop[uv].uv = (p.x / scale, p.z / scale)


def clad(obj, mat):
    """Lica skierowane na zewnątrz hali -> blacha (nowy slot materiału)."""
    me = obj.data
    if mat.name not in [m.name for m in me.materials if m]:
        me.materials.append(mat)
    idx = [m.name if m else "" for m in me.materials].index(mat.name)
    base = [m.name if m else "" for m in me.materials]
    wall_idx = base.index("Sciana_hala") if "Sciana_hala" in base else 0
    bm = bmesh.new()
    bm.from_mesh(me)
    mw = obj.matrix_world
    rot = mw.to_3x3()
    outer = []
    for f in bm.faces:
        if f.material_index != wall_idx:
            continue
        n = (rot @ f.normal).normalized()
        c = mw @ f.calc_center_median()
        if abs(n.z) > 0.7:
            continue  # góra/spód ściany
        to_center = Vector((HALL_CENTER.x - c.x, HALL_CENTER.y - c.y, 0.0))
        if n.dot(to_center) < 0.0:  # lico patrzy od środka hali = na zewnątrz
            f.material_index = idx
            outer.append(f)
    world_uv(bm, mw, bm.faces, WALL_UV)
    bm.to_mesh(me)
    bm.free()
    return len(outer)


def box(name, mn, mx, mat, collection):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(p) for p in v], [], f)
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    bm = bmesh.new()
    bm.from_mesh(me)
    world_uv(bm, obj.matrix_world, bm.faces, STEEL_UV)
    bm.to_mesh(me)
    bm.free()
    return obj


def main():
    sheet = image_material("Blacha_sciana", "wall_corrugated.jpg")
    steel = image_material("Stal_rdza", "steel_rust.jpg")
    for name in WALLS:
        o = bpy.data.objects.get(name)
        if o is None:
            print("brak", name)
            continue
        print(name, "lica z blachą:", clad(o, sheet))

    building = bpy.data.collections["Budynek"]
    h = COL * 0.5
    # Narożniki hali (słup na zewnątrz, wtopiony w narożnik) i środek długich ścian.
    for i, (x, y) in enumerate([(X1, Y0), (X1, Y1), (X0, Y0), (X0, Y1)]):
        sx = 1 if x > 0 else -1
        sy = 1 if y > 5 else -1
        box("Slup_narozny_%d" % i, (x - h + sx * 0.06, y - h + sy * 0.06, 0.0),
            (x + h + sx * 0.06, y + h + sy * 0.06, COL_TOP), steel, building)
    for i, y in enumerate((Y0, Y1)):
        sy = 1 if y > 5 else -1
        box("Slup_sciana_%d" % i, (-h, y - h + sy * 0.12, 0.0), (h, y + h + sy * 0.12, COL_TOP), steel, building)
    # Stalowa belka (rygiel) pod okapem na długich ścianach i nad szczytem z bramą.
    for i, y in enumerate((Y0, Y1)):
        sy = 1 if y > 5 else -1
        box("Rygiel_%d" % i, (X0 - 0.2, y + sy * 0.12 - 0.1, 8.55), (X1 + 0.2, y + sy * 0.12 + 0.1, 8.85), steel, building)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
