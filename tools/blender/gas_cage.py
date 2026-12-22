"""Klatki z butlami gazowymi na podwórko Siedziby -> nowe_assety/gas_cage_red.glb i gas_cage_blue.glb.

Uruchomienie (bez okna):
  blender -b --factory-startup -P tools/blender/gas_cage.py -- nowe_assety

Klatka 1,5 x 0,75 x 1,15 m (prawdziwe wymiary, skala w grze = 1), środek podstawy w zerze, front w +Z gry.
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, collection, color_material  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
W, D, H = 1.5, 0.75, 1.15


def build(name, frame_rgb, bottle_rgb, band_rgb):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    col = collection("Klatka")
    frame_m = color_material(name + "_rama", frame_rgb)
    bottle_m = color_material(name + "_butla", bottle_rgb, 0.55)
    band_m = color_material(name + "_pasek", band_rgb, 0.6)
    metal_m = color_material(name + "_zawor", (0.32, 0.31, 0.30), 0.5)
    x, y = W * 0.5, D * 0.5
    frame = Mesh()
    for px in (-x, 0.0, x):
        for py in (-y, y):
            frame.box((px - 0.025, py - 0.025, 0.0), (px + 0.025, py + 0.025, H))
    for z in (0.09, H * 0.52, H - 0.025):  # obwody
        for py in (-y, y):
            frame.box((-x, py - 0.02, z - 0.02), (x, py + 0.02, z + 0.02))
        for px in (-x, x):
            frame.box((px - 0.02, -y, z - 0.02), (px + 0.02, y, z + 0.02))
    for i in range(1, 12):  # pręty
        px = -x + W * i / 12
        for py in (-y, y):
            frame.box((px - 0.007, py - 0.007, 0.09), (px + 0.007, py + 0.007, H - 0.03))
    for i in range(1, 6):
        py = -y + D * i / 6
        for px in (-x, x):
            frame.box((px - 0.007, py - 0.007, 0.09), (px + 0.007, py + 0.007, H - 0.03))
    frame.box((-x, -y, 0.07), (x, y, 0.1))  # podłoga
    frame.save(name + "_klatka", frame_m, col)
    bottles, bands, valves = Mesh(), Mesh(), Mesh()
    for i in range(4):
        for py in (-0.18, 0.18):
            px = -x + W * (i + 0.5) / 4
            top = 0.86 if (i + (py > 0)) % 3 else 0.78  # nierówna wysokość
            bottles.tube((px, py, 0.1), (px, py, top), 0.145, segments=12)
            bottles.tube((px, py, top), (px, py, top + 0.09), 0.145, 0.06, segments=12)
            bands.tube((px, py, top - 0.16), (px, py, top - 0.08), 0.149, segments=12)
            valves.tube((px, py, top + 0.09), (px, py, top + 0.17), 0.03, segments=8)
            valves.box((px - 0.055, py - 0.014, top + 0.15), (px + 0.055, py + 0.014, top + 0.18))
    bottles.save(name + "_butle", bottle_m, col)
    bands.save(name + "_paski", band_m, col)
    valves.save(name + "_zawory", metal_m, col)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True)
    print("zapisano", path)


build("gas_cage_red", (0.16, 0.20, 0.25), (0.62, 0.10, 0.07), (0.85, 0.80, 0.70))
build("gas_cage_blue", (0.13, 0.26, 0.38), (0.72, 0.74, 0.74), (0.12, 0.30, 0.48))
