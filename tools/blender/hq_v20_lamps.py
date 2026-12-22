"""Krok 15 przebudowy Siedziby: nowe, okrągłe lampy (siedziba_v19 -> siedziba_v20).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v19.blend \
      -P tools/blender/hq_v20_lamps.py -- assets/models/hq/source/siedziba_v20.blend

Usuwa wszystkie kanciaste lampy i stawia nowe:
  Lampa_wysiegnik_*  emaliowane klosze na giętych ramionach nad bramą
  Lampa_maszt_*      to samo, mniejsze, nad tablicą na dachu
  Lampa_zewn_*       okrągłe oprawy w drucianym koszu (pod daszkiem bramy i nad drzwiami biura)
  Lampa_hala_*       duże klosze przemysłowe na linkach
  Lampa_antresola_*, Lampa_magazyn_*, Lampa_pokoj_*  mniejsze klosze na przewodzie
  Lampa_podstrop_*   oprawy w koszu pod antresolą (dotąd było tam ciemno)
  Lampa_biuro_*      trzy mleczne kule na wspólnej rozecie

Świecąca część każdej lampy kończy się na "_zarowka" - pod nią gra wiesza światło (hq_level.gd, LAMPS).
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, color_material, remove  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
WALL_X = 4.9
GATE_Y = 3.3
DOWN = Vector((0, 0, -1))
SMOOTH_ANGLE = math.radians(38)


def lathe(m, profile, origin, axis=DOWN, segs=32, closed=False):
    """Bryła obrotowa. profile: [(promień, odległość wzdłuż osi)], closed: łączy koniec z początkiem."""
    mw = Matrix.Translation(Vector(origin)) @ Vector(axis).to_track_quat("Z", "Y").to_matrix().to_4x4()
    rings = []
    for r, t in profile:
        if r < 1e-5:
            rings.append([m.bm.verts.new(mw @ Vector((0, 0, t)))])
        else:
            rings.append([m.bm.verts.new(mw @ Vector((r * math.cos(a), r * math.sin(a), t)))
                          for a in (2 * math.pi * i / segs for i in range(segs))])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for a, b in pairs:
        for i in range(segs):
            j = (i + 1) % segs
            if len(a) == 1:
                m.bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                m.bm.faces.new((a[i], a[j], b[0]))
            else:
                m.bm.faces.new((a[i], a[j], b[j], b[i]))


def sweep(m, pts, r, segs=10, loop=False):
    """Gładki gięty pręt (wspólne pierścienie na zgięciach). loop: zamknięta obręcz."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    rings, side = [], None
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if loop or i else p
        b = pts[(i + 1) % n] if loop or i < n - 1 else p
        d = (b - a).normalized()
        if side is None:
            side = d.cross(Vector((0, 0, 1)))
            if side.length < 1e-3:
                side = d.cross(Vector((0, 1, 0)))
        side = (side - d * side.dot(d)).normalized()
        up = d.cross(side)
        rings.append([m.bm.verts.new(p + (side * math.cos(t) + up * math.sin(t)) * r)
                      for t in (2 * math.pi * k / segs for k in range(segs))])
    for a, b in list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if loop else []):
        for k in range(segs):
            m.bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    if not loop:
        m.bm.faces.new(rings[0])
        m.bm.faces.new(rings[-1])


def ring(m, center, axis, radius, r, n=18):
    q = Vector(axis).to_track_quat("Z", "Y")
    sweep(m, [Vector(center) + q @ Vector((radius * math.cos(a), radius * math.sin(a), 0))
              for a in (2 * math.pi * i / n for i in range(n))], r, segs=4, loop=True)


def sphere(m, center, r, segs=22, rows=11):
    prof = [(r * math.sin(math.pi * i / rows), -r * math.cos(math.pi * i / rows)) for i in range(rows + 1)]
    prof[0], prof[-1] = (0, prof[0][1]), (0, prof[-1][1])
    lathe(m, prof, center, DOWN, segs)


def save(m, name, mat, col):
    obj = m.save(name, mat, col, uv_scale=1.6)
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.set_sharp_from_angle(angle=SMOOTH_ANGLE)
    return obj


class Lamp:
    """Części jednej lampy wg materiału."""

    def __init__(self, name, col, shade="shade"):
        self.name, self.col, self.shade_mat = name, col, shade
        self.shade, self.inner, self.metal, self.brass, self.bulb = Mesh(), Mesh(), Mesh(), Mesh(), Mesh()

    def dome(self, apex, axis, radius, height, segs=26):
        """Emaliowany klosz: szyjka, dzwon, wywinięty rant; biały od środka. Zwraca środek otworu."""
        apex, axis = Vector(apex), Vector(axis).normalized()
        neck = 0.055 + radius * 0.06
        top = 0.1

        def bell(shift):
            pts = []
            for i in range(8):
                a = math.radians(90 / 7 * i)
                pts.append((neck + (radius - neck) * math.sin(a) - shift, top + shift + height * (1 - math.cos(a))))
            return pts

        rim = [(radius + 0.022, top + height + 0.01), (radius + 0.026, top + height + 0.02), (radius + 0.018, top + height + 0.026)]
        outer = [(0.0, 0.0), (neck * 0.7, 0.0), (neck * 0.85, 0.012), (neck * 0.85, top * 0.8), (neck, top * 0.9)] + bell(0) + rim
        lathe(self.shade, outer + bell(0.008)[::-1] + [(0.0, top + 0.008)], apex, axis, segs)
        inside = bell(0.011)
        lathe(self.inner, inside + [(r - 0.004, t + 0.002) for r, t in inside[::-1]], apex, axis, segs, closed=True)
        for t in (0.03, 0.05, 0.07):   # żeberka chłodzące na szyjce
            lathe(self.shade, [(neck * 0.8, t - 0.005), (neck * 1.12, t - 0.004), (neck * 1.12, t + 0.004), (neck * 0.8, t + 0.005)],
                  apex, axis, 14, closed=True)
        # Oprawka i żarówka-gruszka.
        lathe(self.brass, [(0, top), (0.034, top), (0.034, top + 0.07), (0.028, top + 0.08), (0, top + 0.08)], apex, axis, 10)
        b = min(0.095, radius * 0.24)
        t0 = top + 0.075
        prof = [(0, t0), (0.024, t0), (0.026, t0 + 0.02)]
        prof += [(b * math.sin(math.radians(a)), t0 + 0.05 + b * (1 - math.cos(math.radians(a)))) for a in range(30, 180, 25)]
        lathe(self.bulb, prof + [(0, t0 + 0.05 + 2 * b)], apex, axis, 14)
        return apex + axis * (top + height)

    def guard(self, center, axis, radius, drop, spokes=8):
        """Druciany kosz pod otworem klosza."""
        center, axis = Vector(center), Vector(axis).normalized()
        q = axis.to_track_quat("Z", "Y")

        def at(r, a, t):
            return center + q @ Vector((r * math.cos(a), r * math.sin(a), t))

        prof = [(math.cos(math.radians(k * 19.5)), math.sin(math.radians(k * 19.5))) for k in range(5)]
        for i in range(spokes):
            a = 2 * math.pi * i / spokes
            sweep(self.metal, [at(radius * c, a, drop * s) for c, s in prof], 0.0045, segs=4)
        for k in (0, 2, 4):
            ring(self.metal, center + axis * drop * prof[k][1], axis, radius * prof[k][0], 0.0055)

    def rose(self, p, r=0.075, axis=DOWN):
        """Podsufitka / talerzyk mocujący."""
        lathe(self.metal, [(0, -0.004), (r, -0.004), (r, 0.012), (r * 0.8, 0.03), (r * 0.3, 0.042), (0, 0.042)], p, axis, 24)

    def bulkhead(self, base, axis, r=0.13):
        """Okrągła oprawa w koszu: żeliwny talerz, mleczne szkło, kosz ze śrubami."""
        base, axis = Vector(base), Vector(axis).normalized()
        q = axis.to_track_quat("Z", "Y")
        lathe(self.shade, [(0, 0), (r * 1.12, 0), (r * 1.18, 0.012), (r * 1.18, 0.034), (r * 1.08, 0.052), (r * 0.86, 0.056), (0, 0.056)], base, axis, 24)
        prof = [(r * 0.84 * math.cos(math.radians(a)), 0.05 + r * 0.8 * math.sin(math.radians(a))) for a in range(0, 90, 15)]
        lathe(self.bulb, [(0, 0.05)] + prof + [(0, 0.05 + r * 0.8)], base, axis, 20)
        self.guard(base + axis * 0.052, axis, r * 0.97, r * 0.95, spokes=6)
        for i in range(4):
            a = math.radians(45 + 90 * i)
            c = base + q @ Vector((r * 1.04 * math.cos(a), r * 1.04 * math.sin(a), 0.044))
            lathe(self.brass, [(0, 0), (0.013, 0), (0.013, 0.014), (0, 0.014)], c, axis, 6)

    def save(self, mats):
        for suffix, m, mat in (("", self.shade, self.shade_mat), ("_wnetrze", self.inner, "inner"), ("_osprzet", self.metal, "metal"),
                               ("_oprawka", self.brass, "brass"), ("_zarowka", self.bulb, "bulb")):
            if m.bm.faces:
                save(m, self.name + suffix, mats[mat], self.col)
            else:
                m.bm.free()


def gooseneck(name, col, foot, reach, rise, radius, height, tilt):
    """Klosz na ramieniu w kształcie laski: stopa na ścianie, łuk, głowica pochylona o tilt od pionu."""
    lamp = Lamp(name, col, "black")
    f = Vector(foot)
    axis = Vector((math.sin(tilt), 0, -math.cos(tilt)))
    lathe(lamp.metal, [(0, 0), (0.085, 0), (0.085, 0.012), (0.05, 0.03), (0.034, 0.05), (0, 0.05)], f, (1, 0, 0), 24)
    r = reach * 0.5
    pts = [f + Vector((0.02, 0, 0)), f + Vector((reach * 0.12, 0, 0.005))]
    for i in range(1, 6):         # od ściany w górę
        a = math.radians(18 * i)
        pts.append(f + Vector((reach * 0.12 + reach * 0.18 * math.sin(a), 0, reach * 0.18 * (1 - math.cos(a)))))
    x0 = reach * 0.3
    pts.append(f + Vector((x0, 0, rise - r * 0.7)))
    end = math.pi - tilt
    rr = (reach - x0) / (1 + math.cos(tilt)) if tilt >= 0 else (reach - x0) / 2
    for i in range(13):
        a = end * i / 12
        pts.append(f + Vector((x0 + rr * (1 - math.cos(a)), 0, rise - r * 0.7 + rr * math.sin(a))))
    sweep(lamp.metal, pts, 0.019 if radius > 0.2 else 0.014, segs=8)
    apex = pts[-1] - axis * 0.005
    mouth = lamp.dome(apex, axis, radius, height, 26 if radius > 0.2 else 18)
    lamp.guard(mouth, axis, radius * 0.98, radius * 0.3)
    return lamp


def pendant(name, col, x, y, top, z_mouth, radius, height, shade, wires):
    """Klosz na przewodzie; wires: trzy linki od rozety do klosza (duże lampy hali)."""
    lamp = Lamp(name, col, shade)
    apex = Vector((x, y, z_mouth + height + 0.1))
    lamp.rose((x, y, top), 0.1 if wires else 0.07)
    sweep(lamp.metal, [(x, y, top - 0.02), (x, y, apex.z - 0.01)], 0.009, segs=8)
    if wires:
        knot = apex.z + 0.55
        lathe(lamp.metal, [(0, 0), (0.03, 0.01), (0.03, 0.05), (0, 0.06)], (x, y, knot + 0.03), DOWN, 14)
        for i in range(3):
            a = math.radians(90 + 120 * i)
            c, s = math.cos(a), math.sin(a)
            hook = Vector((x + c * radius * 0.62, y + s * radius * 0.62, apex.z - 0.1 - height * 0.17))
            sweep(lamp.metal, [(x + c * 0.02, y + s * 0.02, knot), hook], 0.006, segs=6)
            lathe(lamp.brass, [(0, -0.02), (0.016, -0.02), (0.016, 0.03), (0, 0.03)], hook, DOWN, 10)
    mouth = lamp.dome(apex, DOWN, radius, height)
    if wires:
        lamp.guard(mouth, DOWN, radius * 0.98, radius * 0.22, spokes=10)
    return lamp


def globes(col, x, y, top, mats):
    """Biuro: trzy mleczne kule na różnych wysokościach."""
    base = Lamp("Lampa_biuro", col, "black")
    lathe(base.shade, [(0, -0.004), (0.34, -0.004), (0.34, 0.03), (0.32, 0.042), (0, 0.042)], (x, y, top), DOWN, 32)
    base.save(mats)
    for i, (ang, z, r) in enumerate(((90, 3.35, 0.2), (210, 3.75, 0.16), (330, 3.55, 0.14))):
        lamp = Lamp("Lampa_biuro_%d" % (i + 1), col, "black")
        px, py = x + 0.24 * math.cos(math.radians(ang)), y + 0.24 * math.sin(math.radians(ang))
        sweep(lamp.metal, [(px, py, top - 0.03), (px, py, z + r + 0.06)], 0.007, segs=8)
        lathe(lamp.brass, [(0, 0), (0.02, 0), (0.026, 0.02), (r * 0.42, 0.055), (r * 0.44, 0.09), (0, 0.09)], (px, py, z + r + 0.07), DOWN, 24)
        sphere(lamp.bulb, (px, py, z), r)
        lamp.save(mats)


def main():
    det, ins, roof = (bpy.data.collections[n] for n in ("Detale_zewnetrzne", "Detale_wewnetrzne", "Dachy"))
    mats = {"metal": bpy.data.materials["Metal_ciemny"], "bulb": bpy.data.materials["Swiatlo"],
            "black": color_material("Emalia_czarna", (0.018, 0.02, 0.022), 0.4),
            "shade": color_material("Emalia_zielona", (0.022, 0.1, 0.075), 0.35),
            "orange": color_material("Emalia_pomaranczowa", (0.78, 0.2, 0.025), 0.4),
            "inner": color_material("Emalia_biala", (0.85, 0.82, 0.74), 0.45),
            "brass": color_material("Mosiadz", (0.55, 0.36, 0.12), 0.35)}
    remove(*[o.name for o in bpy.data.objects if o.name.startswith(("Lampa_", "Maszt_lampa_"))])
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()

    def ceiling(x, y, z):
        """Wysokość tego, co wisi nad punktem - do tego mocujemy lampę."""
        hit, p, _, _, obj, _ = bpy.context.scene.ray_cast(dg, Vector((x, y, z)), Vector((0, 0, 1)))
        if not hit:
            raise RuntimeError("nie ma sufitu nad %.2f %.2f %.2f" % (x, y, z))
        print("sufit %.2f nad (%.2f, %.2f): %s" % (p.z, x, y, obj.name))
        return p.z

    lamps = []
    # Zewnątrz: nad bramą, tablica na dachu, pod daszkami.
    for i, s in enumerate((-1, 1)):
        lamps.append(gooseneck("Lampa_wysiegnik_%d" % (i + 1), det, (WALL_X, GATE_Y + s * 1.6, 6.5), 1.0, 0.75, 0.27, 0.2, math.radians(8)))
    for i, y in enumerate((2.6, 4.1, 5.6)):
        lamps.append(gooseneck("Lampa_maszt_%d" % (i + 1), roof, (4.68, y, 13.45), 0.62, 0.55, 0.15, 0.11, math.radians(-25)))
    for i, (x, y, z) in enumerate(((5.45, GATE_Y - 1.4, 4.0), (5.45, GATE_Y + 1.4, 4.0), (2.78, 11.1, 2.3))):
        lamp = Lamp("Lampa_zewn_%d" % (i + 1), det, "black")
        lamp.bulkhead((x, y, ceiling(x, y, z)), DOWN, 0.13 if i < 2 else 0.1)
        lamps.append(lamp)

    # Wnętrze.
    for i, y in enumerate((3.2, 6.6)):
        lamps.append(pendant("Lampa_hala_%d" % (i + 1), ins, 2.4, y, ceiling(2.4, y, 6.0), 7.1, 0.46, 0.3, "shade", True))
    for name, x, ys, z0, mouth, shade in (("antresola", -2.2, (2.7, 7.5), 6.0, 7.5, "orange"), ("magazyn", -6.8, (4.5,), 2.0, 4.3, "shade"),
                                          ("pokoj", -6.8, (10.5,), 2.0, 3.7, "orange")):
        for i, y in enumerate(ys):
            lamps.append(pendant("Lampa_%s_%d" % (name, i + 1), ins, x, y, ceiling(x, y, z0), mouth, 0.3, 0.21, shade, False))
    for i, y in enumerate((2.6, 7.4)):
        lamp = Lamp("Lampa_podstrop_%d" % (i + 1), ins, "shade")
        lamp.bulkhead((-2.4, y, ceiling(-2.4, y, 2.0)), DOWN, 0.16)
        lamps.append(lamp)
    for lamp in lamps:
        lamp.save(mats)
    globes(ins, -1.0, 13.2, ceiling(-1.0, 13.2, 2.0), mats)

    print("trójkąty lamp:", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.name.startswith("Lampa_") for p in o.data.polygons))
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


if __name__ == "__main__":
    main()
