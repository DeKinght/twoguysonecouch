"""Przygotowuje model Siedziby z Meshy AI do gry.

Uruchomienie (bez okna):
  blender -b --factory-startup -P tools/blender/prepare_hq_building.py -- <wejście.glb> <wyjście.glb> [folder_podglądów]

Model z generatora (znormalizowany do ~1 jednostki, przód w +Z glTF) to dwie bryły:
wyższy garaż z bramą (lewa) i niższy sklep (prawa), rozdzielone podwójną ścianą.
Skrypt:
  1. usuwa ścianę między garażem a sklepem (od podłogi do sufitu sklepu) - jedna hala,
  2. usuwa półotwartą roletę z otworu bramy (w grze jest osobna, otwierana brama),
  3. usuwa drobne bryły wtopione we wnętrze (kartony, krzesło) - wystrój robi gra,
  4. po przeskalowaniu usuwa wszystko, co wisi we wnętrzu z dala od ścian, podłogi i sufitu
     (resztki kartonów i desek z generatora, którym nie wczytywały się tekstury),
  5. odwraca trójkąty podłogi skierowane w dół (generator miał je odwrócone - były czarne),
  5. skaluje i obraca model do współrzędnych poziomu HQ (patrz WORLD_* niżej):
     brama na zachodniej ścianie (x = 0), w tym samym miejscu co w starej Siedzibie,
     więc podjazd, dostawczak i generator miasta pasują bez zmian.
Współrzędne glTF modelu (gx, gy, gz): Blender ma (x, y, z) = (gx, -gz, gy).
"""
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
IN_GLB, OUT_GLB = argv[0], argv[1]
PREVIEW_DIR = argv[2] if len(argv) > 2 else ""

SCALE = 18.0                 ## 1 jednostka modelu = 18 m (otwór bramy ~5,8 x 5,4 m)
FRONT_GZ = 0.3035            ## przód modelu (fasada z bramą) -> x = 0 w grze
GATE_CENTER_GX = -0.21       ## środek otworu bramy w modelu ...
GATE_CENTER_Z = 7.58         ## ... ląduje w grze na z = 7,58 (jak stara brama / podjazd)
FLOOR_GY = -0.2481           ## wierzch podłogi w środku -> y = 0 (spód budynku lekko w gruncie)

# Ściana między garażem a sklepem i wnętrze sklepu (w jednostkach modelu glTF).
DIVIDER_GX = (0.012, 0.078)
SHOP_GZ = (-0.247, 0.188)
SHOP_CEIL_GY = 0.097
# Roleta w otworze bramy.
GATE_GX = (-0.366, -0.054)
GATE_BOTTOM_GY = 0.046
# Wnętrza (do wyszukania drobnych brył): (gx od, gx do, gz od, gz do, sufit gy)
INTERIORS = [(-0.452, 0.018, -0.266, 0.222, 0.165), (0.072, 0.414, -0.228, 0.19, 0.098)]


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=IN_GLB)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    world = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = world
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.data.objects):
        if o != obj:
            bpy.data.objects.remove(o, do_unlink=True)
    obj.name = "HQBuilding"
    return obj


def g(co):
    """Współrzędne Blendera -> glTF modelu."""
    return co.x, co.z, -co.y


def cut_divider(bm):
    """Przecina ścianę środkową na krawędziach przejścia, potem usuwa jej środek."""
    def in_divider_zone(f):
        c = f.calc_center_median()
        gx, gy, gz = g(c)
        return DIVIDER_GX[0] - 0.01 < gx < DIVIDER_GX[1] + 0.01
    for plane_co, plane_no in (
            (Vector((0, 0, SHOP_CEIL_GY)), Vector((0, 0, 1))),       # sufit sklepu (gy)
            (Vector((0, -SHOP_GZ[0], 0)), Vector((0, 1, 0))),         # tył (gz)
            (Vector((0, -SHOP_GZ[1], 0)), Vector((0, 1, 0)))):        # przód (gz)
        faces = [f for f in bm.faces if in_divider_zone(f)]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=plane_co, plane_no=plane_no)
    doomed = []
    for f in bm.faces:
        gx, gy, gz = g(f.calc_center_median())
        if (DIVIDER_GX[0] < gx < DIVIDER_GX[1] and FLOOR_GY + 0.004 < gy < SHOP_CEIL_GY
                and SHOP_GZ[0] < gz < SHOP_GZ[1]):
            doomed.append(f)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    print("ściana środkowa: usunięto %d ścianek" % len(doomed))


def cut_gate(bm):
    doomed = []
    for f in bm.faces:
        gx, gy, gz = g(f.calc_center_median())
        if GATE_GX[0] < gx < GATE_GX[1] and FLOOR_GY + 0.01 < gy < GATE_BOTTOM_GY and gz > 0.2:
            doomed.append(f)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    print("roleta: usunięto %d ścianek" % len(doomed))


def cut_clutter(bm):
    """Drobne, nie-płaskie bryły w całości we wnętrzu (kartony, krzesło) - bez ścian, podłogi, sufitu."""
    bm.verts.ensure_lookup_table()
    seen = set()
    doomed = []
    parts = 0
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        comp = []
        while stack:
            a = stack.pop()
            comp.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index)
                    stack.append(b)
        pts = np.array([g(a.co) for a in comp])
        lo, hi = pts.min(axis=0), pts.max(axis=0)
        size = hi - lo
        if size[1] < 0.004 or max(size[0], size[2]) > 0.25:
            continue  # płaskie (podłoga, sufit) albo duże (ściany)
        for x0, x1, z0, z1, ceil in INTERIORS:
            if x0 < lo[0] and hi[0] < x1 and z0 < lo[2] and hi[2] < z1 and hi[1] < ceil:
                doomed.extend(comp)
                parts += 1
                break
    bmesh.ops.delete(bm, geom=doomed, context="VERTS")
    print("drobne bryły we wnętrzu: usunięto %d" % parts)


def fix_floor_normals(bm):
    """Trójkąty wierzchu podłogi (płaskie, na wysokości FLOOR_GY) muszą patrzeć w górę."""
    flipped = []
    for f in bm.faces:
        ys = [g(v.co)[1] for v in f.verts]
        if max(ys) - min(ys) < 0.001 and abs(sum(ys) / len(ys) - FLOOR_GY) < 0.002 and f.normal.z < 0:
            flipped.append(f)
    bmesh.ops.reverse_faces(bm, faces=flipped)
    print("podłoga: odwrócono %d trójkątów" % len(flipped))


def to_world(obj):
    """Skala i obrót do współrzędnych poziomu (Godot: x wschód, z południe, brama na x = 0).

    Godot X = -gz * S + FRONT_GZ * S, Godot Z = gx * S + (GATE_CENTER_Z - GATE_CENTER_GX * S),
    Godot Y = (gy - FLOOR_GY) * S. Eksport glTF zamienia Blender (X, Y, Z) -> Godot (X, Z, -Y),
    więc w Blenderze: X = Godot X, Y = -Godot Z, Z = Godot Y.
    """
    s = SCALE
    oz = GATE_CENTER_Z - GATE_CENTER_GX * s
    for v in obj.data.vertices:
        gx, gy, gz = g(v.co)
        gxw = -gz * s + FRONT_GZ * s
        gzw = gx * s + oz
        gyw = (gy - FLOOR_GY) * s
        v.co = Vector((gxw, -gzw, gyw))
    obj.data.update()
    co = np.array([tuple(v.co) for v in obj.data.vertices])
    print("granice w grze: x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % (
        co[:, 0].min(), co[:, 0].max(), co[:, 2].min(), co[:, 2].max(), -co[:, 1].max(), -co[:, 1].min()))


# Wnętrza w układzie gry (x, z, sufit), już pomniejszone o margines od ścian, podłogi i sufitu.
INTERIOR_BOXES = [
    (1.42, 10.09, 3.62, 11.78, 7.45),   # garaż
    (2.09, 9.5, 11.78, 18.78, 6.2),     # przejście + dawny sklep
    (0.3, 1.42, 4.68, 10.68, 5.2),      # próg i otwór bramy (bez ościeży i nadproża)
]


def cut_interior_debris(obj):
    """Ścianki, których środek leży we wnętrzu, a nie na ścianie/podłodze/suficie."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    doomed = []
    for f in bm.faces:
        c = f.calc_center_median()
        x, y, z = c.x, c.z, -c.y   # Blender -> gra
        for x0, x1, z0, z1, top in INTERIOR_BOXES:
            if x0 < x < x1 and z0 < z < z1 and 0.01 < y < top:  # podłoga modelu jest na 0
                doomed.append(f)
                break
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    print("resztki we wnętrzu: usunięto %d ścianek" % len(doomed))


def render_previews(obj, folder):
    os.makedirs(folder, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x, scene.render.resolution_y = 1000, 750
    scene.world = bpy.data.worlds.new("W")
    cam_data = bpy.data.cameras.new("C")
    cam = bpy.data.objects.new("C", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    center = Vector((5.5, -11.3, 3.0))
    for name, pos, clip in (("outside", (-14, 2, 14), 0.1), ("inside_from_gate", (-6, -7.6, 3.0), 7.5),
                            ("top_cut", (5.5, -11.3, 60), 55.0)):
        cam.location = Vector(pos)
        target = center if name != "inside_from_gate" else Vector((10, -12, 2.0))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam_data.type = "ORTHO" if name == "top_cut" else "PERSP"
        cam_data.ortho_scale = 22
        cam_data.lens = 24 if name == "inside_from_gate" else 35
        cam_data.clip_start = clip
        cam_data.clip_end = 200
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)


def main():
    obj = load()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    cut_divider(bm)
    cut_gate(bm)
    cut_clutter(bm)
    bm.normal_update()
    fix_floor_normals(bm)
    bm.to_mesh(obj.data)
    bm.free()
    to_world(obj)
    cut_interior_debris(obj)
    print("tris:", sum(len(p.vertices) - 2 for p in obj.data.polygons))
    if PREVIEW_DIR:
        render_previews(obj, PREVIEW_DIR)
    os.makedirs(os.path.dirname(os.path.abspath(OUT_GLB)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_yup=True)
    print("exported", OUT_GLB)


main()
