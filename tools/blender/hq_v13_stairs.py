"""Krok 6 przebudowy Siedziby: schody pożarowe (siedziba_v12 -> siedziba_v13).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v12.blend \
      -P tools/blender/hq_v13_stairs.py -- assets/models/hq/source/siedziba_v13.blend

Współrzędne Blendera: front biura x = 2,35 (podwórko w +x), biuro y 10,2..16,2, dach biura 5,25,
attyka 5,77; hala przylega od y = 10,2, jej okap 9,0 (krawędź dachu y = 10,55).
Wszystkie obiekty schodów mają nazwy "Schody_pozarowe_*": gra nie robi z nich kolizji, tylko
kładzie niewidoczne rampy (lista STAIRS w scripts/levels/hq_level.gd) - po stopniach postać
by nie weszła. Biegi są pod ~37° (limit podłogi w Godot to 45°).

Biegi (od dołu):
  A1  podwórko -> półpiętro:  x 3,0..3,85, z y 11,8 (z 0) do y 15,6 (z 2,885) - wejście od strony drzwi biura
  L1  półpiętro:              x 3,0..4,7,  y 15,6..16,4, z 2,885 (przy murku)
  A2  półpiętro -> góra:      x 3,85..4,7, z y 15,6 (z 2,885) do y 11,8 (z 5,77)
  L2  pomost nad attyką:      x 2,0..4,7,  y 11,0..11,8, z 5,77 (nad wejściem do biura)
  S   stopnie w dół na dach:  x 2,0 -> 1,0 (z 5,77 -> 5,25), y 11,1..11,7
  B   dach biura -> dach hali: y 10,8..11,6, z x 0,6 (z 5,25) do x -4,4 (z 9,15)
  LB  podest przy okapie:     x -5,2..-4,4, y 10,4..11,6, z 9,15 (nad dachem przybudówki)
"""
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1]
BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
STEP_RISE = 0.19
TREAD_T = 0.05
RAIL_H = 1.0


def world_uv(bm, scale=1.5):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        for loop in f.loops:
            p = loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.x / scale, p.y / scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = (p.y / scale, p.z / scale)
            else:
                loop[uv].uv = (p.x / scale, p.z / scale)


class Mesh:
    """Zbiera bryły jednego elementu i zapisuje je jako jeden obiekt."""

    def __init__(self):
        self.bm = bmesh.new()

    def box(self, mn, mx):
        x0, y0, z0 = mn
        x1, y1, z1 = mx
        vs = [self.bm.verts.new(p) for p in [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                              (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]]
        for f in BOX_F:
            self.bm.faces.new([vs[i] for i in f])

    def beam(self, a, b, t):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        h = t * 0.5
        vs = []
        for p in (a, b):
            for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                vs.append(self.bm.verts.new(p + side * sx * h + up * sy * h))
        for f in [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]:
            self.bm.faces.new([vs[i] for i in f])

    def save(self, name, mat, collection):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        world_uv(self.bm)
        self.bm.to_mesh(me)
        self.bm.free()
        me.materials.append(mat)
        obj = bpy.data.objects.new(name, me)
        collection.objects.link(obj)
        return obj


def flight(name, a, b, width, axis, mats, collection, rail_sides=(True, True)):
    """Bieg schodów od a do b (dolny i górny środek), wzdłuż osi 'x' albo 'y'."""
    a, b = Vector(a), Vector(b)
    rise = b.z - a.z
    n = max(1, round(abs(rise) / STEP_RISE))
    run = b - a
    run.z = 0.0
    across = Vector((0, 1, 0)) if axis == "x" else Vector((1, 0, 0))
    hw = width * 0.5
    treads, steel, rails = Mesh(), Mesh(), Mesh()
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        p0 = a + run * t0
        p1 = a + run * t1
        z = a.z + rise * t1 if rise > 0 else a.z + rise * t0
        lo = Vector((min(p0.x, p1.x), min(p0.y, p1.y), z - TREAD_T))
        hi = Vector((max(p0.x, p1.x), max(p0.y, p1.y), z))
        lo -= across * hw
        hi += across * hw
        treads.box(tuple(lo), tuple(hi))
    for s in (-1, 1):  # policzki (belki boczne)
        off = across * (hw + 0.04) * s
        steel.beam(a + off + Vector((0, 0, -0.12)), b + off + Vector((0, 0, -0.12)), 0.1)
    for s, want in zip((-1, 1), rail_sides):
        if not want:
            continue
        off = across * (hw + 0.04) * s
        rails.beam(a + off + Vector((0, 0, RAIL_H)), b + off + Vector((0, 0, RAIL_H)), 0.05)
        rails.beam(a + off + Vector((0, 0, RAIL_H * 0.5)), b + off + Vector((0, 0, RAIL_H * 0.5)), 0.035)
        for t in (0.0, 0.5, 1.0):
            p = a.lerp(b, t) + off
            rails.beam(p, p + Vector((0, 0, RAIL_H)), 0.05)
    treads.save(name + "_stopnie", mats["tread"], collection)
    steel.save(name + "_policzki", mats["steel"], collection)
    rails.save(name + "_porecze", mats["rail"], collection)


def landing(name, mn, mx, mats, collection, posts_to=None, rails=(), post_min_x=None):
    """Podest (blacha) z opcjonalnymi słupami do z = posts_to i poręczami na wskazanych bokach."""
    plate, steel, rail = Mesh(), Mesh(), Mesh()
    x0, y0, x1, y1, z = mn[0], mn[1], mx[0], mx[1], mx[2]
    plate.box((x0, y0, z - 0.06), (x1, y1, z))
    steel.box((x0, y0, z - 0.2), (x1, y0 + 0.08, z - 0.06))
    steel.box((x0, y1 - 0.08, z - 0.2), (x1, y1, z - 0.06))
    if posts_to is not None:
        for px, py in ((x0 + 0.05, y0 + 0.05), (x1 - 0.05, y0 + 0.05), (x1 - 0.05, y1 - 0.05), (x0 + 0.05, y1 - 0.05)):
            if post_min_x is not None and px < post_min_x:
                continue  # nad attyką biura - słup wszedłby w ścianę
            steel.box((px - 0.05, py - 0.05, posts_to), (px + 0.05, py + 0.05, z - 0.06))
    corners = {"x0": ((x0, y0), (x0, y1)), "x1": ((x1, y0), (x1, y1)), "y0": ((x0, y0), (x1, y0)), "y1": ((x0, y1), (x1, y1))}
    for side in rails:
        (ax, ay), (bx, by) = corners[side]
        for h in (RAIL_H, RAIL_H * 0.5):
            rail.beam((ax, ay, z + h), (bx, by, z + h), 0.05)
        for px, py in ((ax, ay), (bx, by)):
            rail.beam((px, py, z), (px, py, z + RAIL_H), 0.05)
    plate.save(name + "_blacha", mats["tread"], collection)
    steel.save(name + "_rama", mats["steel"], collection)
    if rails:
        rail.save(name + "_porecze", mats["rail"], collection)


def main():
    col = bpy.data.collections.get("Schody_pozarowe") or bpy.data.collections.new("Schody_pozarowe")
    if col.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(col)
    mats = {"tread": bpy.data.materials["Metal_ciemny"], "steel": bpy.data.materials["Stal_rdza"],
            "rail": bpy.data.materials["Metal_ciemny"]}
    z_mid, z_top = 2.885, 5.77
    # Z podwórka na dach biura (dwa biegi z półpiętrem przed frontem biura).
    flight("Schody_pozarowe_A1", (3.425, 11.8, 0.0), (3.425, 15.6, z_mid), 0.85, "y", mats, col, (True, False))
    landing("Schody_pozarowe_L1", (3.0, 15.6, 0), (4.7, 16.4, z_mid), mats, col, posts_to=0.0, rails=("y1", "x0", "x1"))
    flight("Schody_pozarowe_A2", (4.275, 15.6, z_mid), (4.275, 11.8, z_top), 0.85, "y", mats, col, (False, True))
    landing("Schody_pozarowe_L2", (2.0, 11.0, 0), (4.7, 11.8, z_top), mats, col, posts_to=0.0, rails=("y0", "x1"),
            post_min_x=2.5)
    flight("Schody_pozarowe_S", (2.0, 11.4, z_top), (1.0, 11.4, 5.25), 0.6, "x", mats, col, (False, False))
    # Z dachu biura na dach hali (wzdłuż ściany hali, podest nad dachem przybudówki przy okapie).
    flight("Schody_pozarowe_B", (0.6, 11.2, 5.25), (-4.4, 11.2, 9.15), 0.8, "x", mats, col, (False, True))
    landing("Schody_pozarowe_LB", (-5.2, 10.4, 0), (-4.4, 11.6, 9.15), mats, col, posts_to=6.25, rails=("y1", "x0"))

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
