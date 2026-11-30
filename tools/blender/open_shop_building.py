"""Usuwa ścianę między garażem a sklepem w modelu "low poly shop building" z Meshy AI (.blend).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec <źródło.blend> -P tools/blender/open_shop_building.py -- <wynik.blend>

Model: jedna siatka, garaż po lewej (x < 0), sklep po prawej (x > 0), przód w -Y.
Ściana działowa: x od -0,09 do 0,52 m, wzdłuż całej głębokości budynku (y 0..11,8),
od podłogi (z = 0,38) do sufitów (garaż 6,73 m, sklep 7,68 m) - zmierzone na siatce.

Skrypt:
  1. przecina ścianę na krawędziach wycięcia (przód, tył, wysokość nadproża),
  2. usuwa ją od podłogi do NADPROZE_Z - nad przejściem zostaje belka (pod wyższym
     sufitem sklepu), a przy ścianie frontowej i tylnej zostają ich końce,
  3. zamyka przekrój ściany: spód belki i oba końce (bez tego widać by było pustą
     ścianę od środka), z kolorem/UV skopiowanym z sąsiedniej powierzchni ściany.
"""
import sys

import bmesh
import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]

WALL_X = (-0.09, 0.52)        # powierzchnie ściany od strony garażu i sklepu
ZONE_X = (-0.2, 0.63)         # strefa szukania ścianek ściany (z zapasem)
CUT_Y = (0.75, 11.65)         # wycięcie wzdłuż ściany (zostają końce przy ścianie frontowej i tylnej)
FLOOR_Z = 0.38
NADPROZE_Z = 6.68             # tuż pod sufitem garażu (6,73)


def in_zone(f):
    c = f.calc_center_median()
    return ZONE_X[0] < c.x < ZONE_X[1]


def bisect_zone(bm, co, no):
    faces = [f for f in bm.faces if in_zone(f)]
    verts = list({v for f in faces for v in f.verts})
    edges = list({e for f in faces for e in f.edges})
    bmesh.ops.bisect_plane(bm, geom=verts + edges + faces, plane_co=co, plane_no=no)


def uv_of_wall(bm, uv_layer, x_side):
    """Średnie UV ścianki ściany (od strony x_side) nad nadprożem - kolor tynku na zaślepki."""
    best = None
    for f in bm.faces:
        c = f.calc_center_median()
        if abs(c.x - x_side) < 0.08 and abs(f.normal.x) > 0.9 and c.z > NADPROZE_Z and CUT_Y[0] < c.y < CUT_Y[1]:
            uv = sum((l[uv_layer].uv for l in f.loops), Vector((0, 0))) / len(f.loops)
            best = uv
            break
    if best is None:  # zapas: dowolna ścianka ściany w strefie
        for f in bm.faces:
            if in_zone(f) and abs(f.normal.x) > 0.9:
                best = sum((l[uv_layer].uv for l in f.loops), Vector((0, 0))) / len(f.loops)
                break
    return best


def add_quad(bm, pts, uv_layer, uv, mat_index):
    verts = [bm.verts.new(p) for p in pts]
    f = bm.faces.new(verts)
    f.material_index = mat_index
    for l in f.loops:
        l[uv_layer].uv = uv
    return f


def main():
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    if obj.matrix_world != obj.matrix_world.Identity(4):
        print("uwaga: obiekt ma transformację - współrzędne są w układzie świata")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    uv_layer = bm.loops.layers.uv.active
    mat_index = next((f.material_index for f in bm.faces if in_zone(f)), 0)

    bisect_zone(bm, Vector((0, CUT_Y[0], 0)), Vector((0, 1, 0)))
    bisect_zone(bm, Vector((0, CUT_Y[1], 0)), Vector((0, 1, 0)))
    bisect_zone(bm, Vector((0, 0, NADPROZE_Z)), Vector((0, 0, 1)))
    uv = uv_of_wall(bm, uv_layer, WALL_X[0])

    doomed = []
    for f in bm.faces:
        c = f.calc_center_median()
        if (ZONE_X[0] < c.x < ZONE_X[1] and CUT_Y[0] < c.y < CUT_Y[1]
                and FLOOR_Z + 0.02 < c.z < NADPROZE_Z):
            doomed.append(f)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    print("ściana działowa: usunięto %d ścianek" % len(doomed))

    x0, x1 = WALL_X
    y0, y1 = CUT_Y
    z0, z1 = FLOOR_Z, NADPROZE_Z
    # Spód belki (normalna w dół), końce ściany (normalne do środka przejścia).
    add_quad(bm, [(x0, y0, z1), (x0, y1, z1), (x1, y1, z1), (x1, y0, z1)], uv_layer, uv, mat_index)
    add_quad(bm, [(x0, y0, z0), (x0, y0, z1), (x1, y0, z1), (x1, y0, z0)][::-1], uv_layer, uv, mat_index)
    add_quad(bm, [(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)], uv_layer, uv, mat_index)
    bm.normal_update()

    bm.transform(obj.matrix_world.inverted())
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
