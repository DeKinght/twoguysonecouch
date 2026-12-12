"""Krok 3b przebudowy Siedziby: front jak na wizualizacji (siedziba_v9 -> siedziba_v10).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v9.blend \
      -P tools/blender/hq_v10_front_fix.py -- assets/models/hq/source/siedziba_v10.blend

Współrzędne Blendera: ściana z bramą x = 4,9, brama y 1,1..5,5, drabina y 8,8..9,4.
Skrypt:
  1. przenosi szyld (pomarańczowa tablica + ciemne tło) z nad bramy na prawo od niej,
  2. dodaje daszek w żółto-czarne pasy nad oknem frontowym (prawa strona, wysoko),
  3. przebarwia blachę dachu na szaro-niebieską (rdzawe plamy zostają) - nowy plik
     assets/textures/hq_ext/roof_corrugated_grey.png.
"""
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures", "hq_ext")

WALL_X = 4.9
SIGN_Y = (6.0, 8.4)
SIGN_Z = (2.55, 3.95)
BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def box(name, mn, mx, mat, collection, uv_scale=1.0):
    x0, y0, z0 = mn
    x1, y1, z1 = mx
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(p) for p in v], [], BOX_F)
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        for loop in f.loops:
            p = loop.vert.co
            if abs(n.z) > max(abs(n.x), abs(n.y)):
                loop[uv].uv = (p.x / uv_scale, p.y / uv_scale)
            elif abs(n.x) >= abs(n.y):
                loop[uv].uv = ((p.y + p.z) / uv_scale, (p.z - p.y) / uv_scale)
            else:
                loop[uv].uv = ((p.x + p.z) / uv_scale, (p.z - p.x) / uv_scale)
    bm.to_mesh(me)
    bm.free()
    return obj


def grey_roof() -> str:
    """Szaro-niebieska wersja blachy dachu; rdzawe plamy zostają."""
    out = os.path.join(TEX, "roof_corrugated_grey.png")
    src = bpy.data.images.load(os.path.join(TEX, "roof_corrugated.jpg"), check_existing=True)
    w, h = src.size
    px = np.empty(w * h * 4, dtype=np.float32)
    src.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    rgb = px[:, :3]
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    tint = np.array([0.80, 0.90, 1.0], dtype=np.float32)
    grey = np.clip(lum[:, None] * tint * 1.25, 0.0, 1.0)
    rust = np.clip((rgb[:, 0] - rgb[:, 2]) * 4.0 - 0.35, 0.0, 1.0)[:, None]
    rgb[:] = grey * (1.0 - rust * 0.85) + rgb * (rust * 0.85)
    img = bpy.data.images.new("roof_corrugated_grey", w, h)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)  # w modelu ma być obrazek z pliku, nie wygenerowany w pamięci
    print("zapisano", out)
    return out


def main():
    col = bpy.data.collections["Detale_zewnetrzne"]
    # 1. Szyld na prawo od bramy.
    sign_mat = bpy.data.materials["Szyld"]
    back_mat = bpy.data.materials["Rama_ciemna"]
    for name in ("Szyld", "Szyld_tlo"):
        o = bpy.data.objects.get(name)
        if o is not None:
            bpy.data.objects.remove(o, do_unlink=True)
    y0, y1 = SIGN_Y
    z0, z1 = SIGN_Z
    box("Szyld_tlo", (WALL_X, y0 - 0.08, z0 - 0.08), (WALL_X + 0.07, y1 + 0.08, z1 + 0.08), back_mat, col)
    box("Szyld", (WALL_X + 0.05, y0, z0), (WALL_X + 0.11, y1, z1), sign_mat, col)

    # 2. Daszek w pasy nad oknem frontowym (okno: y 6,4..8,0, z 6,0..7,6).
    hazard = bpy.data.materials["Pasy_bhp_daszek"]
    box("Okno_daszek_pasy", (WALL_X, 6.2, 7.75), (WALL_X + 0.45, 8.2, 7.92), hazard, col, 1.2)

    # 3. Szaro-niebieska blacha dachu.
    path = grey_roof()
    roof = bpy.data.materials["Dach_blacha"]
    for n in roof.node_tree.nodes:
        if n.type == "TEX_IMAGE":
            n.image = bpy.data.images.load(path)

    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


main()
