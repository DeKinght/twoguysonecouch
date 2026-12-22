"""Kaseta sterująca bramą Siedziby (przełącznik na ścianie) -> assets/models/hq/gate_switch.glb.

Uruchomienie (bez okna):
  blender -b --factory-startup --disable-autoexec -P tools/blender/gate_switch.py -- assets/models/hq/gate_switch.glb

Środek obudowy w (0, 0, 0), ściana w płaszczyźnie y = 0, przód w stronę -Y (w grze +Z), metry.
Węzły ruszane przez grę (scripts/interact/door_switch.gd): Przycisk_gora, Przycisk_dol, Kontrolka.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, bsdf_of, collection, color_material, set_texture  # noqa: E402
from hq_v20_lamps import lathe, sweep  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
FRONT = Vector((0, -1, 0))
W, H = 0.18, 0.32
LID = 0.084             # przód pokrywy od ściany
UP_Z, DOWN_Z, LAMP_Z = 0.022, -0.078, 0.112


def rbox(m, w, h, back, front, rad, edge=0.0, cz=0.0):
    """Płyta z zaokrąglonymi rogami i miękką krawędzią przodu. back/front: odległość od ściany."""
    def outline(inset, depth):
        r, pts = max(rad - inset, 0.0005), []
        cx, ch = w / 2 - inset - r, h / 2 - inset - r
        for sx, sz, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for i in range(7):
                a = math.radians(start + 15 * i)
                pts.append(m.bm.verts.new((sx * cx + r * math.cos(a), -depth, cz + sz * ch + r * math.sin(a))))
        return pts

    steps = [(0.0, back)] + ([(edge * (1 - math.cos(t)), front - edge * (1 - math.sin(t))) for t in (math.pi / 2 * i / 4 for i in range(5))]
                             if edge else [(0.0, front)])
    rings = [outline(*s) for s in steps]
    m.bm.faces.new(rings[0])
    m.bm.faces.new(rings[-1])
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            m.bm.faces.new((a[i], a[j], b[j], b[i]))


def bolt(m, x, z, depth, r=0.009):
    m.tube((x, -depth, z), (x, -depth - 0.0025, z), r * 1.35, segments=16)
    m.tube((x, -depth - 0.0025, z), (x, -depth - 0.0085, z), r, r * 0.92, segments=6)


def arrow(m, z, depth, up):
    """Biała, lekko wypukła strzałka: grot i trzonek."""
    s = 1 if up else -1
    shape = [(0, 0.019), (0.0165, 0.001), (0.0068, 0.001), (0.0068, -0.016), (-0.0068, -0.016), (-0.0068, 0.001), (-0.0165, 0.001)]
    a = [m.bm.verts.new((x, -depth + 0.002, z + s * h)) for x, h in shape]
    b = [m.bm.verts.new((x, -depth - 0.0012, z + s * h)) for x, h in shape]
    m.bm.faces.new(a)
    m.bm.faces.new(b)
    for i in range(len(a)):
        j = (i + 1) % len(a)
        m.bm.faces.new((a[i], a[j], b[j], b[i]))


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    parts = {k: Mesh() for k in ("stal", "zolty", "guma", "chrom", "tabliczka")}
    stal, zolty, guma, chrom = (parts[k] for k in ("stal", "zolty", "guma", "chrom"))

    rbox(stal, 0.235, 0.385, 0.0, 0.008, 0.02, 0.003)                  # płyta na ścianie
    for x in (-0.103, 0.103):
        for z in (-0.178, 0.178):
            bolt(chrom, x, z, 0.008, 0.0065)
    rbox(zolty, W, H, 0.006, 0.054, 0.026)                             # skrzynka, uszczelka, pokrywa
    rbox(guma, W - 0.006, H - 0.006, 0.053, 0.059, 0.024)
    rbox(zolty, W + 0.004, H + 0.004, 0.058, LID, 0.028, 0.009)
    for x in (-0.074, 0.074):
        for z in (-0.143, 0.143):
            lathe(chrom, [(0.0075, -0.002), (0.0075, 0.0015), (0.0055, 0.003), (0, 0.003)], (x, -LID, z), FRONT, 16)
            guma.box((x - 0.0052, -LID - 0.0034, z - 0.0009), (x + 0.0052, -LID - 0.002, z + 0.0009))
    rbox(guma, 0.112, 0.216, LID - 0.002, LID + 0.003, 0.016, 0.0015, (UP_Z + DOWN_Z) / 2)
    face = LID + 0.003
    for z in (UP_Z, DOWN_Z):                                           # kołnierze przycisków
        lathe(chrom, [(0.0335, -0.002), (0.0335, 0.007), (0.036, 0.0095), (0.040, 0.0085), (0.0435, 0.004), (0.0445, -0.002)], (0, -face, z), FRONT, 40)
    lathe(chrom, [(0.0155, -0.002), (0.0155, 0.005), (0.0175, 0.0065), (0.021, 0.0045), (0.0225, -0.002)], (0, -LID, LAMP_Z), FRONT, 32)

    # Rurka z kablem: dławik, uchwyt, łuk i rozeta w ścianie. Od dołu zaślepka.
    stal.tube((0, -0.034, H / 2 - 0.004), (0, -0.034, H / 2 + 0.014), 0.019, segments=6)
    chrom.tube((0, -0.034, H / 2 + 0.014), (0, -0.034, H / 2 + 0.03), 0.0155, 0.0135, segments=20)
    guma.tube((0, -0.034, -H / 2 + 0.004), (0, -0.034, -H / 2 - 0.007), 0.0135, 0.0115, segments=20)
    top, rad = 0.5, 0.028
    path = [(0, -0.034, H / 2 + 0.02), (0, -0.034, top - rad)]
    path += [(0, -0.034 + rad * (1 - math.cos(t)), top - rad + rad * math.sin(t)) for t in (math.pi / 2 * i / 8 for i in range(1, 9))]
    sweep(stal, path + [(0, 0.03, top)], 0.0095, 14)
    lathe(stal, [(0.0095, 0.012), (0.018, 0.010), (0.024, 0.004), (0.025, 0.0)], (0, 0, top), FRONT, 24)
    stal.box((-0.032, -0.004, 0.317), (0.032, 0, 0.335))
    stal.tube((0, -0.034, 0.317), (0, -0.034, 0.335), 0.0125, segments=16)
    stal.box((-0.008, -0.034, 0.317), (0.008, 0, 0.335))
    for x in (-0.023, 0.023):
        bolt(chrom, x, 0.326, 0.004, 0.0038)

    # Emaliowana tabliczka z napisem.
    rbox(parts["tabliczka"], 0.2, 0.056, 0.0, 0.005, 0.008, 0.002, -0.238)
    for x in (-0.088, 0.088):
        bolt(chrom, x, -0.238, 0.005, 0.0034)

    mats = {"guma": color_material("Kaseta_guma", (0.022, 0.022, 0.025), 0.6), "chrom": color_material("Kaseta_chrom", (0.62, 0.62, 0.6), 0.32),
            "tabliczka": color_material("Kaseta_tabliczka", (0.86, 0.83, 0.74), 0.4),
            "zielony": color_material("Kaseta_zielony", (0.03, 0.36, 0.09), 0.35), "czerwony": color_material("Kaseta_czerwony", (0.55, 0.025, 0.02), 0.35),
            "bialy": color_material("Kaseta_bialy", (0.9, 0.9, 0.86), 0.5), "szklo": color_material("Kaseta_szklo", (0.9, 0.5, 0.1), 0.2)}
    bsdf_of(mats["chrom"]).inputs["Metallic"].default_value = 0.85
    for name, tex, rough in (("stal", "metal_dark.jpg", 0.6), ("zolty", "metal_yellow.jpg", 0.5)):
        mats[name] = bpy.data.materials.new("Kaseta_" + name)
        set_texture(mats[name], tex)
        bsdf_of(mats[name]).inputs["Roughness"].default_value = rough

    col = collection("Kaseta")

    def save(mesh, name, mat, parent=None):
        o = mesh.save(name, mats[mat], col, 0.7, parent)
        for p in o.data.polygons:
            p.use_smooth = True
        o.data.set_sharp_from_angle(angle=math.radians(35))
        return o

    for k, mesh in parts.items():
        save(mesh, "Kaseta_" + k, k)
    for name, z, mat, up in (("Przycisk_gora", UP_Z, "zielony", True), ("Przycisk_dol", DOWN_Z, "czerwony", False)):
        cap, sign = Mesh(), Mesh()
        lathe(cap, [(0.0325, -0.001), (0.0325, 0.013), (0.0315, 0.0155), (0.029, 0.017), (0, 0.0175)], (0, -face, z), FRONT, 40)
        arrow(sign, z, face + 0.0175, up)
        save(sign, name + "_strzalka", "bialy", save(cap, name, mat))
    glass = Mesh()
    lathe(glass, [(0.0155, 0.0)] + [(0.0155 * math.cos(t), 0.004 + 0.013 * math.sin(t)) for t in (math.pi / 2 * i / 6 for i in range(6))] + [(0, 0.017)],
          (0, -LID, LAMP_Z), FRONT, 28)
    save(glass, "Kontrolka", "szklo")

    curve = bpy.data.curves.new("Napis", "FONT")
    curve.body, curve.size, curve.align_x, curve.align_y = "BRAMA", 0.043, "CENTER", "CENTER"
    curve.extrude, curve.offset, curve.space_character, curve.resolution_u = 0.0008, 0.0011, 1.12, 3
    text = bpy.data.objects.new("Kaseta_napis", curve)
    text.location, text.rotation_euler = (0, -0.0056, -0.238), (math.pi / 2, 0, 0)
    curve.materials.append(mats["guma"])
    col.objects.link(text)

    dg = bpy.context.evaluated_depsgraph_get()
    print("trójkąty:", sum(len(o.evaluated_get(dg).to_mesh().loop_triangles) for o in col.objects))
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_yup=True)


if __name__ == "__main__":
    main()
