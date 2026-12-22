"""Krok 16 przebudowy Siedziby: instalacje w środku od nowa (siedziba_v20 -> siedziba_v21).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v20.blend \
      -P tools/blender/hq_v21_pipes.py -- assets/models/hq/source/siedziba_v21.blend

Usuwa całą kolekcję Rury_instalacje (rury wisiały w powietrzu i się przecinały) i buduje układ, który
ma sens - każda rura skądś wychodzi i gdzieś dochodzi:
  kotłownia w magazynie  kocioł na wysokości rąk pod istniejącym kominem, zasobnik wody, naczynie
                         wzbiorcze, pompa; gaz (żółty) i woda (niebieska) wchodzą przez ścianę
  ogrzewanie             zasilanie (czerwone) i powrót (niebieskie) idą parą do grzejników w magazynie,
                         pokoju i biurze oraz do nagrzewnicy pod antresolą
  hala                   okrągły kanał wentylacyjny na opaskach, hydrant z pionem i tryskaczami,
                         rozdzielnica z korytem kablowym i rurkami do lamp i bramy
  biuro                  klimatyzator ścienny
Na końcu sprawdza, czy rury różnych instalacji się nie przecinają i nie zasłaniają okien ani drzwi.
"""
import math
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import Mesh, color_material, tint_texture  # noqa: E402
from hq_v20_lamps import DOWN, lathe, ring, save, sphere, sweep  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


class Kit:
    """Bryły zebrane wg (instalacja, materiał); zapis: jeden obiekt na parę."""

    def __init__(self):
        self.parts = {}

    def __call__(self, system, mat):
        return self.parts.setdefault((system, mat), Mesh())


K = Kit()


def rounded(pts, radius, steps=5):
    """Łamana z zaokrąglonymi narożami + lista prostych odcinków."""
    pts = [Vector(p) for p in pts]
    out, straights, prev = [pts[0]], [], pts[0]
    for a, p, b in zip(pts, pts[1:], pts[2:]):
        u, v = (a - p).normalized(), (b - p).normalized()
        ang = u.angle(v)
        if ang > math.pi - 0.02:
            continue  # punkt na prostej
        cut = min(radius / math.tan(ang / 2), (a - p).length * 0.45, (b - p).length * 0.45)
        rad = cut * math.tan(ang / 2)
        c = p + (u + v).normalized() * (rad / math.sin(ang / 2))
        s, e = p + u * cut, p + v * cut
        straights.append((prev, s))
        q0, q1 = s - c, e - c
        for i in range(steps + 1):
            out.append(c + q0.normalized().slerp(q1.normalized(), i / steps) * rad)
        prev = e
    straights.append((prev, pts[-1]))
    out.append(pts[-1])
    return out, straights


def collar(m, p, axis, r, length, segs=12):
    lathe(m, [(0, -length / 2), (r * 0.94, -length / 2), (r, -length / 2 + 0.004), (r, length / 2 - 0.004), (r * 0.94, length / 2), (0, length / 2)], p, axis, segs)


def pipe(system, mat, pts, r, wall=None, gap=0.07, ends=(None, None), step=1.5, segs=10, clamps=True):
    """Rura z łukami, mufami przy łukach i obejmami do ściany.
    wall: kierunek od rury do ściany (wektor albo lista - po jednym na odcinek, None = bez obejm),
    gap: odległość osi rury od ściany, ends: "wall" = rozeta tam, gdzie rura wchodzi w ścianę."""
    m, metal = K(system, mat), K(system, "metal")
    path, straights = rounded(pts, r * 3.2)
    sweep(m, path, r, segs=segs)
    for i, (a, b) in enumerate(straights):
        d = b - a
        if d.length < 0.05:
            continue
        n = d.normalized()
        if r >= 0.02:
            if i > 0:
                collar(m, a + n * r * 0.5, n, r * 1.28, r * 1.3)
            if i < len(straights) - 1:
                collar(m, b - n * r * 0.5, n, r * 1.28, r * 1.3)
        w = wall[i] if isinstance(wall, (list, tuple)) else wall
        if w is None or not clamps:
            continue
        w = Vector(w)
        count = max(1, round(d.length / step)) if d.length > 0.5 else 0
        for k in range(count):
            c = a + d * ((k + 0.5) / count)
            collar(metal, c, n, r * 1.22, 0.022)
            if gap > r + 0.006:
                metal.tube(c + w * r, c + w * (gap - 0.004), 0.006, segments=6)
                lathe(metal, [(0, 0), (0.02, 0), (0.02, 0.005), (0, 0.005)], c + w * (gap - 0.004), w, 8)
    for p, q, end in ((path[0], path[1], ends[0]), (path[-1], path[-2], ends[1])):
        if end == "wall":
            n = (q - p).normalized()
            lathe(metal, [(0, -0.01), (r * 2.1, -0.01), (r * 2.1, 0.006), (r * 1.5, 0.016), (0, 0.016)], p, n, 16)


def valve(system, p, axis, handle_dir, r, colour="red", lever=False):
    """Zawór: korpus z kołnierzami, trzpień i pokrętło (albo dźwignia)."""
    p, axis, h = Vector(p), Vector(axis).normalized(), Vector(handle_dir).normalized()
    brass, hand = K(system, "brass"), K(system, colour)
    lathe(brass, [(0, -r * 2), (r * 1.5, -r * 2), (r * 1.5, -r * 1.4), (r * 1.2, -r * 1.3), (r * 1.55, 0), (r * 1.2, r * 1.3),
                  (r * 1.5, r * 1.4), (r * 1.5, r * 2), (0, r * 2)], p, axis, 12)
    brass.tube(p + h * r, p + h * r * 3.2, r * 0.45, segments=8)
    top = p + h * r * 3.2
    if lever:
        side = axis
        hand.beam(top - side * r, top + side * r * 5.0, r * 0.7)
    else:
        ring(hand, top, h, r * 2.0, r * 0.32, 14)
        u = axis
        v = h.cross(u)
        for d in (u, v):
            sweep(hand, [top - d * r * 2.0, top + d * r * 2.0], r * 0.22, segs=5)
        lathe(hand, [(0, -r * 0.4), (r * 0.6, -r * 0.4), (r * 0.6, r * 0.4), (0, r * 0.4)], top, h, 10)


def gauge(system, p, face, r=0.045):
    """Manometr: tarcza z obwódką i wskazówką."""
    p, face = Vector(p), Vector(face).normalized()
    lathe(K(system, "metal"), [(0, 0), (r, 0), (r, 0.03), (r * 0.86, 0.034), (r * 0.86, 0.028), (0, 0.028)], p, face, 18)
    lathe(K(system, "white"), [(0, 0.026), (r * 0.85, 0.026), (r * 0.85, 0.03), (0, 0.03)], p, face, 18)
    side = face.cross(Z)
    K(system, "red").beam(p + face * 0.033, p + face * 0.033 + (Z + side) * r * 0.45, 0.005)


def rbox(m, lo, hi, bevel=0.02):
    """Skrzynka ze ściętymi krawędziami pionowymi i poziomymi."""
    lo, hi = Vector(lo), Vector(hi)
    c = (lo + hi) / 2
    h = (hi - lo) / 2
    verts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                verts.append((c + Vector((sx * (h.x - bevel), sy * (h.y - bevel), sz * h.z))))
                verts.append((c + Vector((sx * (h.x - bevel), sy * h.y, sz * (h.z - bevel)))))
                verts.append((c + Vector((sx * h.x, sy * (h.y - bevel), sz * (h.z - bevel)))))
    import bmesh
    bvs = [m.bm.verts.new(v) for v in verts]
    bmesh.ops.convex_hull(m.bm, input=bvs)


def radiator(system, start, along, out, width, red, blue):
    """Grzejnik żeliwny z członów. start: dolny lewy róg przy ścianie, along: wzdłuż ściany, out: do pokoju.
    Zwraca punkty podłączenia (góra, dół) po stronie `start`."""
    s, a, o = Vector(start), Vector(along), Vector(out)
    m = K(system, "white")
    depth, h, n = 0.1, 0.62, int(width / 0.07)
    base = s + Z * 0.14 + o * 0.03
    for i in range(n):
        c = base + a * (0.035 + i * 0.07)
        for k in (0.022, depth - 0.022):       # dwie kolumny członu
            sweep(m, [c + o * k + Z * 0.02, c + o * k + Z * (h - 0.02)], 0.021, segs=8)
        for z in (0.03, h - 0.03):             # głowica górna i dolna
            sweep(m, [c + o * 0.008 + Z * z, c + o * (depth - 0.008) + Z * z], 0.03, segs=8)
    mid = o * (depth / 2)
    for z in (0.03, h - 0.03):
        sweep(m, [base + mid + Z * z, base + a * n * 0.07 + mid + Z * z], 0.022, segs=10)
    for i in (1, n - 2):                       # nóżki
        c = base + a * (0.035 + i * 0.07) + mid
        K(system, "metal").tube(c - Z * 0.14, c + Z * 0.02, 0.014, segments=8)
    top, bot = base + mid + Z * (h - 0.03), base + mid + Z * 0.03
    lathe(K(system, "metal"), [(0, 0), (0.026, 0), (0.026, 0.02), (0, 0.02)], top + a * n * 0.07, a, 10)
    # Głowica termostatyczna.
    lathe(m, [(0, 0), (0.016, 0), (0.024, 0.012), (0.026, 0.055), (0.02, 0.065), (0, 0.065)], top - a * 0.055 + o * 0.022, o, 12)
    return top - a * 0.005, bot - a * 0.005


def boiler_room():
    s = "Kotlownia"
    w = -4.9                                   # ściana wschodnia magazynu
    # Kocioł pod kominem, który już jest na dachu (-5,25; 4,2).
    rbox(K(s, "white"), (w - 0.42, 3.9, 1.2), (w - 0.015, 4.5, 2.05), 0.03)
    K(s, "metal").box((w - 0.02, 3.95, 1.25), (w, 4.45, 2.0))
    rbox(K(s, "dark"), (w - 0.428, 3.98, 1.27), (w - 0.41, 4.42, 1.47), 0.008)
    for i, y in enumerate((4.06, 4.14)):
        lathe(K(s, "metal"), [(0, 0), (0.026, 0), (0.024, 0.022), (0, 0.022)], (w - 0.428, y, 1.37), -X, 16)
    K(s, "green").box((w - 0.431, 4.22, 1.34), (w - 0.426, 4.34, 1.41))
    lathe(K(s, "red"), [(0, 0), (0.008, 0), (0.008, 0.006), (0, 0.006)], (w - 0.428, 4.38, 1.37), -X, 8)
    for i in range(4):                         # wywietrzniki
        K(s, "metal").box((w - 0.425, 4.05, 1.86 + i * 0.035), (w - 0.418, 4.35, 1.874 + i * 0.035))
    # Rura spalinowa: opaski na łączeniach, rozeta pod sufitem.
    flue = Vector((-5.25, 4.2, 0))
    lathe(K(s, "zinc"), [(0, 2.04), (0.1, 2.04), (0.1, 2.12), (0.082, 2.16), (0.082, 6.0), (0, 6.0)], flue, Z, 20)
    for z in (2.9, 3.9, 4.9):
        collar(K(s, "zinc"), flue + Z * z, Z, 0.092, 0.05, 20)
    for z in (3.4, 5.3):                       # obejmy do ściany
        collar(K(s, "metal"), flue + Z * z, Z, 0.09, 0.03, 20)
        K(s, "metal").box((-5.18, 4.19, z - 0.012), (w, 4.21, z + 0.012))
    lathe(K(s, "zinc"), [(0, -0.002), (0.17, -0.002), (0.17, 0.012), (0.095, 0.03), (0, 0.03)], flue + Z * 6.0, DOWN, 24)

    # Zasobnik ciepłej wody na nóżkach.
    tank = Vector((-5.36, 2.85, 0))
    lathe(K(s, "white"), [(0, 0.12), (0.2, 0.13), (0.29, 0.18), (0.31, 0.25), (0.31, 1.45), (0.29, 1.53), (0.2, 1.59), (0, 1.61)], tank, Z, 28)
    for z in (0.32, 1.38):
        collar(K(s, "metal"), tank + Z * z, Z, 0.315, 0.03, 28)
    for a in (45, 135, 225, 315):
        c = tank + Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) * 0.22
        K(s, "metal").tube(c, c + Z * 0.17, 0.02, segments=8)
    gauge(s, tank + Vector((-0.305, 0, 1.05)), -X, 0.055)
    # Naczynie wzbiorcze na ścianie.
    ves = Vector((-5.1, 2.1, 1.75))
    lathe(K(s, "red"), [(0, -0.21), (0.08, -0.2), (0.145, -0.15), (0.165, -0.08), (0.17, 0), (0.165, 0.08), (0.145, 0.15), (0.08, 0.2), (0, 0.21)], ves, Z, 24)
    collar(K(s, "metal"), ves, Z, 0.176, 0.025, 24)
    K(s, "metal").box((-4.93, 2.05, 1.735), (w, 2.15, 1.765))

    g = 0.07                                   # odległość rur od ściany
    xw = w - g
    # Podejścia pod kocioł: gaz, zasilanie, powrót, woda zimna.
    # Gaz: przez ścianę południową, pod sufitem okna, do kotła od dołu.
    pipe(s, "yellow", [(xw, 1.2, 2.6), (xw, 4.64, 2.6), (xw, 4.64, 0.95), (xw - 0.02, 4.4, 0.95), (xw - 0.02, 4.4, 1.21)], 0.02, X, g, ("wall", None))
    valve(s, (xw, 4.64, 1.55), Z, -X, 0.02, "yellow", lever=True)
    # Woda: zimna przez ścianę południową, wodomierz, do zasobnika i dalej do kotła.
    pipe(s, "blue", [(xw, 1.2, 0.95), (xw, 2.3, 0.95), (xw, 2.3, 0.4), (xw, 2.48, 0.4), (-5.14, 2.66, 0.4)], 0.018, X, g, ("wall", None))
    lathe(K(s, "brass"), [(0, -0.05), (0.05, -0.05), (0.055, 0.01), (0.05, 0.05), (0, 0.05)], (xw - 0.01, 1.77, 0.95), -X, 18)
    lathe(K(s, "white"), [(0, 0.05), (0.042, 0.05), (0.042, 0.056), (0, 0.056)], (xw - 0.01, 1.77, 0.95), -X, 18)
    valve(s, (xw, 1.95, 0.95), Y, -X, 0.018, "red")
    pipe(s, "blue", [(ves.x, ves.y, 1.55), (ves.x, ves.y, 1.2), (xw, 2.1, 1.2), (xw, 2.1, 0.955)], 0.012, None)

    # Rozdzielacz CO: zasilanie i powrót schodzą z kotła do dwóch belek nad podłogą.
    zf, zr = 0.62, 0.42
    for mat, z, y in (("red", zf, 4.05), ("teal", zr, 4.22)):
        K(s, mat)
        collar(K(s, "zinc"), (xw - 0.03, 4.0, z), Y, 0.042, 1.0, 16)
        pipe(s, mat, [(xw - 0.03, y, 1.21), (xw - 0.03, y, z)], 0.02, X, g + 0.03, step=9)
        valve(s, (xw - 0.03, y, 0.9), Z, -X, 0.02, "red" if mat == "red" else "blue")
        for b in (3.62, 4.38):
            K(s, "metal").box((xw - 0.03, b - 0.01, z - 0.01), (w, b + 0.01, z + 0.01))
    # Pompa na powrocie i manometr na zasilaniu.
    pump = Vector((xw - 0.03, 4.22, 0.68))
    lathe(K(s, "red"), [(0, -0.06), (0.06, -0.06), (0.066, -0.02), (0.066, 0.03), (0.05, 0.045), (0.05, 0.12), (0, 0.12)], pump, -X, 18)
    lathe(K(s, "dark"), [(0, 0.12), (0.04, 0.12), (0.04, 0.128), (0, 0.128)], pump, -X, 14)
    gauge(s, (xw - 0.07, 3.66, zf), -X)
    # Zasobnik zasilany z rozdzielacza.
    pipe(s, "red", [(xw - 0.03, 3.52, zf), (xw - 0.03, 3.3, zf), (xw - 0.03, 3.3, 1.2), (xw - 0.2, 3.1, 1.2)], 0.018, None)
    pipe(s, "teal", [(xw - 0.03, 3.52, zr), (xw - 0.03, 3.2, zr), (xw - 0.2, 3.08, zr)], 0.018, None)
    # Ciepła woda z zasobnika: do umywalki w hali po drugiej stronie ściany.
    pipe(s, "red", [tank + Z * 1.6, tank + Z * 1.78, (xw, 2.85, 1.78), (w, 2.85, 1.78)], 0.016, None, ends=(None, "wall"))


def heating():
    """Para rur CO przy podłodze: magazyn -> pokój -> biuro, i druga para do nagrzewnicy w hali."""
    s = "Ogrzewanie"
    zf, zr, g = 0.3, 0.2, 0.06
    w, e, so, no = -8.7, -4.9, 1.2, 12.6
    # Z rozdzielacza w dół i dookoła magazynu (drzwi są na północ od kotła, więc idziemy przez południe).
    for mat, z, x0, z0, y0, d in (("red", zf, -5.0, 0.62, 3.75, 0.0), ("teal", zr, -5.0, 0.42, 3.9, 0.0)):
        pipe(s, mat, [(x0, y0, z0 - 0.03), (x0, y0, z), (e - g, y0 - 0.35, z), (e - g, so + g, z), (w + g, so + g, z), (w + g, 7.8, z)],
             0.016, [None, None, X, -Y, -X], g, (None, "wall"))
        pipe(s, mat, [(w + g, 8.2, z), (w + g, no - g, z), (-4.35 - g, no - g, z), (-4.35 - g, no - g, 2.72 + (z - zr)), (-4.35, no - g, 2.72 + (z - zr))],
             0.016, [-X, Y, X, None], g, ("wall", "wall"))
        # Biuro: wzdłuż zachodniej ściany nad meblami, potem nad oknami i w dół między oknami.
        zo, xo, n2 = 2.72 + (z - zr), -3.95 + g, 15.8 - g
        xd = -2.42 if mat == "teal" else -2.33
        pts = [(-3.95, no - g, zo), (xo, no - g, zo), (xo, n2, zo), (xd, n2, zo)]
        pts += [(xd, n2, 0.73), (-2.1, 15.72, 0.73)] if mat == "red" else [(xd, n2, 0.17), (-2.1, 15.72, 0.17)]
        pipe(s, mat, pts, 0.016, [None, -X, Y, Y, None], g, ("wall", None))
    for start, along, out, width in (((w, 3.75, 0), Y, X, 1.4), ((w, 9.8, 0), Y, X, 1.4)):
        # Grzejnik stoi przed rurami, więc jest odsunięty od ściany; gałązki idą z rur w bok.
        st = Vector(start) + out * 0.085
        top, bot = radiator(s, st, along, out, width, None, None)
        for mat, z, p in (("red", zf, top), ("teal", zr, bot)):
            y = p.y - (0.12 if mat == "red" else 0.07)
            pipe(s, mat, [(w + g, y, z), (p.x, y, z), (p.x, y, p.z), p] if abs(p.z - z) > 0.08 else [(w + g, y, z), (p.x, y, p.z), p], 0.012, None)
    radiator(s, (-2.1, 15.8, 0), X, -Y, 1.55, None, None)

    # Hala: nagrzewnica z wentylatorem na ścianie południowej, pod antresolą.
    s = "Nagrzewnica"
    c = Vector((-1.25, 0.72, 3.0))
    rbox(K(s, "grey"), (c.x - 0.34, 0.52, c.z - 0.32), (c.x + 0.34, 0.92, c.z + 0.32), 0.03)
    lathe(K(s, "dark"), [(0, 0), (0.25, 0), (0.25, 0.012), (0, 0.012)], (c.x, 0.915, c.z), Y, 28)
    for r in (0.08, 0.14, 0.2, 0.255):
        ring(K(s, "metal"), (c.x, 0.945, c.z), Y, r, 0.005, 24)
    for i in range(4):
        a = math.radians(45 * i)
        d = Vector((math.cos(a), 0, math.sin(a))) * 0.255
        sweep(K(s, "metal"), [Vector((c.x, 0.945, c.z)) - d, Vector((c.x, 0.945, c.z)) + d], 0.005, segs=5)
    for i in range(5):                          # łopatki wentylatora
        a = math.radians(72 * i)
        d = Vector((math.cos(a), 0, math.sin(a)))
        t = Vector((-d.z, 0, d.x))
        K(s, "grey").hexa([Vector((c.x, 0.93, c.z)) + d * u + t * v + Y * k for k in (0, 0.004) for u, v in ((0.03, -0.02), (0.22, -0.055), (0.22, 0.055), (0.03, 0.02))])
    lathe(K(s, "metal"), [(0, 0), (0.035, 0), (0.03, 0.02), (0, 0.02)], (c.x, 0.93, c.z), Y, 14)
    for x in (c.x - 0.24, c.x + 0.24):          # wspornik do ściany
        K(s, "metal").box((x - 0.02, 0.4, c.z + 0.2), (x + 0.02, 0.53, c.z + 0.24))
        K(s, "metal").box((x - 0.02, 0.4, c.z - 0.24), (x + 0.02, 0.53, c.z - 0.2))
        K(s, "metal").box((x - 0.035, 0.4, c.z - 0.3), (x + 0.035, 0.41, c.z + 0.3))
    # Zasilanie z kotłowni przez ścianę (magazyn zaczyna się na y = 1,2, więc rura wchodzi do hali na 1,45).
    for mat, z, y, dy in (("red", 3.12, 1.45, 0.07), ("teal", 2.88, 1.6, 0.07)):
        z0 = 0.3 if mat == "red" else 0.2
        pipe(s, mat, [(-4.96, y, z0), (-5.05, y, z0), (-5.05, y, z), (-4.9, y, z)], 0.016, [None, X, None], 0.15, (None, "wall"), step=2.0)
        pipe(s, mat, [(-4.5, y, z), (-4.43, y, z), (-4.43, 0.4 + dy, z), (c.x - 0.33, 0.4 + dy, z)] if mat == "red" else
             [(-4.5, y, z), (-4.43, y, z), (-4.43, 0.4 + dy, z), (c.x - 0.33, 0.4 + dy, z)], 0.016, [None, -X, -Y], 0.07, ("wall", None))
        lathe(K(s, "brass"), [(0, 0), (0.03, 0), (0.03, 0.05), (0, 0.05)], (c.x - 0.36, 0.47, z), X, 6)
        K(s, "grey").box((c.x - 0.325, 0.45, z - 0.03), (c.x - 0.25, 0.56, z + 0.03))


def sink():
    """Umywalka gospodarcza na zachodniej ścianie hali, zasilana z zasobnika zza ściany."""
    s = "Umywalka"
    w, y = -4.5, 2.3                            # na prawo od regału, żeby dało się podejść
    outer, inner = ((w, y - 0.26, 0.62), (w + 0.42, y + 0.26, 0.88)), 0.03
    lo, hi = Vector(outer[0]), Vector(outer[1])
    m = K(s, "white")
    m.box((lo.x, lo.y, lo.z), (hi.x, hi.y, lo.z + inner))
    m.box((lo.x, lo.y, lo.z + inner), (lo.x + inner, hi.y, hi.z + 0.12))
    m.box((hi.x - inner, lo.y, lo.z + inner), (hi.x, hi.y, hi.z))
    m.box((lo.x + inner, lo.y, lo.z + inner), (hi.x - inner, lo.y + inner, hi.z))
    m.box((lo.x + inner, hi.y - inner, lo.z + inner), (hi.x - inner, hi.y, hi.z))
    for yy in (lo.y + 0.05, hi.y - 0.05):
        K(s, "metal").beam((w, yy, 0.45), (w + 0.34, yy, 0.62), 0.025)
    lathe(K(s, "metal"), [(0, 0), (0.03, 0), (0.03, 0.006), (0, 0.006)], (w + 0.21, y, lo.z + inner), Z, 14)
    # Odpływ z syfonem do ściany.
    pipe(s, "grey", [(w + 0.21, y, 0.62), (w + 0.21, y, 0.42), (w + 0.12, y, 0.42), (w + 0.12, y, 0.5), (w, y, 0.5)], 0.022, None, ends=(None, "wall"))
    # Bateria.
    for dy, mat in ((-0.08, "blue"), (0.08, "red")):
        lathe(K(s, "zinc"), [(0, 0), (0.025, 0), (0.025, 0.01), (0.014, 0.014), (0.014, 0.07), (0, 0.07)], (w, y + dy, 1.12), X, 12)
        lathe(K(s, mat), [(0, 0), (0.022, 0), (0.026, 0.02), (0.02, 0.028), (0, 0.028)], (w + 0.055, y + dy, 1.135), Z, 10)
    sweep(K(s, "zinc"), [(w + 0.055, y - 0.1, 1.12), (w + 0.055, y + 0.1, 1.12)], 0.016, segs=10)
    path, _ = rounded([(w + 0.055, y, 1.12), (w + 0.055, y, 1.3), (w + 0.21, y, 1.3), (w + 0.21, y, 1.16)], 0.05)
    sweep(K(s, "zinc"), path, 0.011, segs=10)


def hydrant():
    s = "Hydrant"
    w, x0 = 0.4, 3.35
    # Szafka na ścianie południowej.
    rbox(K(s, "red"), (x0 - 0.33, w, 0.95), (x0 + 0.33, w + 0.2, 1.65), 0.012)
    rbox(K(s, "red"), (x0 - 0.3, w + 0.195, 0.98), (x0 + 0.3, w + 0.212, 1.62), 0.006)
    K(s, "white").box((x0 - 0.13, w + 0.211, 1.2), (x0 + 0.13, w + 0.216, 1.46))
    m = K(s, "red")                             # znak: zwijadło z wężem
    ring(m, (x0 - 0.02, w + 0.217, 1.34), Y, 0.062, 0.009, 20)
    ring(m, (x0 - 0.02, w + 0.217, 1.34), Y, 0.03, 0.007, 14)
    sweep(m, [(x0 + 0.042, w + 0.217, 1.34), (x0 + 0.05, w + 0.217, 1.26), (x0 + 0.1, w + 0.217, 1.245)], 0.008, segs=6)
    K(s, "metal").box((x0 + 0.25, w + 0.21, 1.26), (x0 + 0.28, w + 0.235, 1.36))
    for z in (1.08, 1.52):
        K(s, "metal").tube((x0 - 0.315, w + 0.2, z - 0.04), (x0 - 0.315, w + 0.2, z + 0.04), 0.01, segments=8)
    # Pion od podłogi do rozprowadzenia nad oknem, odejście do szafki, tryskacze.
    xr, g, zt = 4.2, 0.1, 8.0
    y = w + g
    lathe(K(s, "metal"), [(0, 0), (0.09, 0), (0.09, 0.012), (0.05, 0.02), (0, 0.02)], (xr, y, 0), Z, 18)
    pipe(s, "red", [(xr, y, 0.01), (xr, y, zt), (1.02, y, zt)], 0.035, [-Y, -Y], g, step=1.9, segs=12)
    collar(K(s, "red"), (1.02, y, zt), X, 0.045, 0.05)
    pipe(s, "red", [(xr, y, 1.3), (x0 + 0.32, y, 1.3)], 0.026, None)
    collar(K(s, "red"), (xr, y, 1.3), Z, 0.05, 0.12)
    valve(s, (xr, y, 0.7), Z, Y, 0.032, "red")
    gauge(s, (xr, y + 0.035, 1.75), Y, 0.05)
    for x in (1.2, 2.2, 3.2):
        pipe(s, "red", [(x, y, zt), (x, y + 0.28, zt), (x, y + 0.28, zt - 0.1)], 0.014, None)
        collar(K(s, "red"), (x, y, zt), X, 0.045, 0.07)
        p = Vector((x, y + 0.28, zt - 0.1))
        lathe(K(s, "brass"), [(0, 0), (0.016, 0), (0.016, 0.02), (0.006, 0.03), (0.006, 0.055), (0.03, 0.058), (0.03, 0.062), (0, 0.064)], p, DOWN, 12)


def duct(roof):
    """Okrągły kanał nawiewny pod dachem hali: od ściany północnej, 4 kratki, zaślepka."""
    s = "Kanal"
    x, z, r, y0, y1 = 3.72, 8.42, 0.27, 1.0, 9.8
    m = K(s, "zinc")
    lathe(m, [(0, 0), (r * 0.6, 0), (r, 0.03), (r, y1 - y0), (0, y1 - y0)], (x, y0, z), Y, 28)
    n = 8
    for i in range(1, n):                      # łączenia segmentów
        collar(m, (x, y0 + (y1 - y0) * i / n, z), Y, r + 0.014, 0.05, 28)
    lathe(K(s, "metal"), [(0, 0), (r + 0.09, 0), (r + 0.09, 0.012), (r + 0.01, 0.02), (0, 0.02)], (x, y1, z), -Y, 28)
    for y in (1.9, 3.4, 7.0, 8.6):             # opaski na prętach do dachu
        collar(K(s, "metal"), (x, y, z), Y, r + 0.008, 0.035, 28)
        for sx in (-1, 1):
            px = x + sx * (r + 0.012)
            K(s, "metal").tube((px, y, z - 0.02), (px, y, roof(px, y)), 0.007, segments=6)
            K(s, "metal").box((px - 0.02, y - 0.02, z - 0.03), (px + 0.02, y + 0.02, z))
    for y in (2.6, 4.4, 6.2, 7.9):             # nawiewniki: króciec i talerze
        c = Vector((x, y, z - r + 0.03))
        lathe(m, [(0, 0), (0.11, 0), (0.11, 0.1), (0.2, 0.17), (0.2, 0.18), (0.1, 0.115), (0, 0.115)], c, DOWN, 22)
        lathe(K(s, "white"), [(0, 0.135), (0.07, 0.135), (0.13, 0.172), (0.13, 0.178), (0, 0.16)], c, DOWN, 20)


def electric(roof):
    s = "Elektryka"
    w = 0.4
    xc = 0.72
    # Rozdzielnica: szafa z drzwiami, zamkiem, zawiasami, zielona i czerwona kontrolka.
    rbox(K(s, "grey"), (xc - 0.32, w, 1.15), (xc + 0.32, w + 0.21, 2.05), 0.014)
    rbox(K(s, "grey"), (xc - 0.29, w + 0.205, 1.18), (xc + 0.29, w + 0.224, 2.02), 0.007)
    for z in (1.35, 1.85):
        K(s, "metal").tube((xc - 0.3, w + 0.217, z - 0.045), (xc - 0.3, w + 0.217, z + 0.045), 0.011, segments=8)
    lathe(K(s, "metal"), [(0, 0), (0.024, 0), (0.024, 0.012), (0, 0.012)], (xc + 0.23, w + 0.224, 1.6), Y, 14)
    K(s, "metal").box((xc + 0.222, w + 0.236, 1.55), (xc + 0.238, w + 0.248, 1.65))
    for x, mat in ((xc - 0.06, "green"), (xc, "red"), (xc + 0.06, "yellow")):
        lathe(K(s, "metal"), [(0, 0), (0.02, 0), (0.02, 0.008), (0, 0.008)], (x, w + 0.224, 1.92), Y, 12)
        lathe(K(s, mat), [(0, 0.008), (0.014, 0.008), (0.01, 0.018), (0, 0.02)], (x, w + 0.224, 1.92), Y, 12)
    # Trójkąt ostrzegawczy z błyskawicą.
    tri = K(s, "yellow")
    cx, cz, yy = xc - 0.02, 1.58, w + 0.225
    a = [Vector((cx - 0.1, yy, cz - 0.07)), Vector((cx + 0.1, yy, cz - 0.07)), Vector((cx, yy, cz + 0.105))]
    front = [tri.bm.verts.new(p + Y * 0.004) for p in a]
    back = [tri.bm.verts.new(p) for p in a]
    tri.bm.faces.new(front)
    tri.bm.faces.new(back[::-1])
    for i in range(3):
        tri.bm.faces.new((front[i], back[i], back[(i + 1) % 3], front[(i + 1) % 3]))
    for p, q in (((cx + 0.012, cz + 0.055), (cx - 0.018, cz - 0.002)), ((cx - 0.018, cz - 0.002), (cx + 0.018, cz + 0.004)), ((cx + 0.018, cz + 0.004), (cx - 0.008, cz - 0.055))):
        K(s, "dark").beam((p[0], yy + 0.006, p[1]), (q[0], yy + 0.006, q[1]), 0.011)

    # Koryto kablowe w górę: drabinka z kablami.
    ztop = 8.75
    for x in (xc - 0.13, xc + 0.13):
        K(s, "zinc").box((x - 0.008, w + 0.02, 2.05), (x + 0.008, w + 0.08, ztop))
    for i in range(int((ztop - 2.15) / 0.35) + 1):
        zz = 2.2 + i * 0.35
        K(s, "zinc").box((xc - 0.13, w + 0.02, zz - 0.012), (xc + 0.13, w + 0.032, zz + 0.012))
        if i % 4 == 1:
            for x in (xc - 0.13, xc + 0.13):
                K(s, "metal").box((x - 0.02, w, zz - 0.02), (x + 0.02, w + 0.03, zz + 0.02))
    for x, mat, r in ((xc - 0.085, "dark", 0.016), (xc - 0.045, "dark", 0.013), (xc - 0.01, "grey", 0.012), (xc + 0.03, "dark", 0.016), (xc + 0.075, "orange", 0.011)):
        K(s, mat).tube((x, w + 0.049, 2.04), (x, w + 0.049, ztop - 0.02), r, segments=8)
    # Puszka na górze koryta i rurki do lamp hali po połaci dachu.
    rbox(K(s, "grey"), (xc - 0.16, w, ztop - 0.05), (xc + 0.16, w + 0.12, ztop + 0.17), 0.01)
    r = 0.011

    def on_roof(x, y):
        return Vector((x, y, roof(x, y) - 0.02))

    zc = roof(2.4, 0.45) - 0.14
    pipe(s, "grey", [(xc + 0.15, w + 0.03, zc), (2.4, w + 0.03, zc), on_roof(2.4, 0.62), on_roof(2.4, 3.1)], r, [-Y, None, None], 0.03, segs=7, step=0.9)
    # Druga lampa: obok świetlika, po szczycie ściany wschodniej.
    pipe(s, "grey", [(2.4, w + 0.03, zc), (4.32, w + 0.03, zc), on_roof(4.32, 0.62), on_roof(4.32, 3.8)], r, [-Y, None, None], 0.03, segs=7, step=0.9)
    pipe(s, "grey", [on_roof(4.32, 3.8), (4.32, 3.95, 10.0), (4.32, 6.25, 10.0), on_roof(4.32, 6.45), on_roof(4.32, 6.6), on_roof(2.52, 6.6)], r, None, segs=7)
    for p in (on_roof(2.4, 0.62), on_roof(4.32, 6.6)):
        lathe(K(s, "grey"), [(0, -0.022), (0.045, -0.022), (0.045, 0.02), (0, 0.02)], p, DOWN, 14)
    # Lampy pod antresolą: pod podciągiem, potem po stropie.
    zb = 3.55
    pipe(s, "grey", [(xc - 0.12, w + 0.02, zb), (-2.4, w + 0.02, zb), (-2.4, w + 0.02, 3.98), (-2.4, 2.41, 3.98)], r, [-Y, -Y, Z], 0.02, segs=7, step=0.9)
    pipe(s, "grey", [(-2.4, 2.79, 3.98), (-2.4, 7.21, 3.98)], r, Z, 0.02, segs=7, step=1.1)
    # Napęd bramy: nad drzwiami hydrantu, za pionem ppoż.
    pipe(s, "grey", [(xc + 0.12, w + 0.02, 2.75), (4.48, w + 0.02, 2.75), (4.48, 0.75, 2.75), (4.48, 0.75, 4.2), (4.48, 1.0, 4.2)], r, [-Y, X, X, X], 0.02, segs=7, step=0.9)
    # Gniazda przy warsztacie i stole, włączniki przy drzwiach z rurką od lampy.
    def switch(p, out):
        p, out = Vector(p), Vector(out)
        side = out.cross(Z)
        lo, hi = p - side * 0.042 - Z * 0.042, p + side * 0.042 + Z * 0.042 + out * 0.032
        rbox(K(s, "white"), [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)], 0.006)
        q = p + out * 0.03
        lo, hi = q - side * 0.026 - Z * 0.03, q + side * 0.026 + Z * 0.03 + out * 0.008
        rbox(K(s, "grey"), [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)], 0.003)

    k = 0.018
    pipe(s, "grey", [(-6.8, 4.57, 6 - k), (-6.8, 6.45, 6 - k), (-4.9 - k, 6.45, 6 - k), (-4.9 - k, 6.45, 1.19)], r, [Z, Z, X], k, segs=7)
    switch((-4.9, 6.45, 1.15), -X)
    pipe(s, "grey", [(-6.72, 10.5, 6 - k), (-4.35 - k, 10.5, 6 - k), (-4.35 - k, 10.5, 1.19)], r, [Z, X], k, segs=7)
    switch((-4.35, 10.5, 1.15), -X)
    pipe(s, "grey", [(-1.0, 12.86, 5 - k), (-1.0, 10.2 + k, 5 - k), (-1.0, 10.2 + k, 2.75), (-0.6, 10.2 + k, 2.75), (-0.6, 10.2 + k, 1.19)], r, [Z, -Y, -Y, -Y], k, segs=7)
    switch((-0.6, 10.2, 1.15), Y)


def air_conditioner():
    """Jednostka wewnętrzna w biurze; agregat wisi po drugiej stronie tej ściany (y 14,35-15,44)."""
    s = "Klima"
    w, y0, y1, z = 1.95, 14.45, 15.35, 2.85
    prof = [(0.0, 0.0), (0.12, 0.0), (0.2, 0.06), (0.215, 0.14), (0.2, 0.27), (0.17, 0.3), (0.0, 0.3)]
    m = K(s, "white")
    a = [m.bm.verts.new((w - d, y0, z + h)) for d, h in prof]
    b = [m.bm.verts.new((w - d, y1, z + h)) for d, h in prof]
    m.bm.faces.new(a)
    m.bm.faces.new(b[::-1])
    for i in range(len(prof)):
        j = (i + 1) % len(prof)
        m.bm.faces.new((a[i], b[i], b[j], a[j]))
    K(s, "dark").box((w - 0.185, y0 + 0.06, z + 0.012), (w - 0.13, y1 - 0.06, z + 0.03))
    m.beam((w - 0.2, y0 + 0.05, z + 0.012), (w - 0.2, y1 - 0.05, z + 0.012), 0.012)
    for i in range(3):
        K(s, "dark").box((w - 0.16, y0 + 0.05, z + 0.292 + i * 0.0), (w - 0.03, y1 - 0.05, z + 0.302))
    K(s, "green").box((w - 0.217, y1 - 0.12, z + 0.1), (w - 0.21, y1 - 0.1, z + 0.107))


def check(objs):
    """Czy różne instalacje się nie przecinają, nie wchodzą w okna, drzwi, schody i lampy."""
    def tree(obs):
        vs, fs = [], []
        for o in obs:
            k = len(vs)
            vs += [o.matrix_world @ v.co for v in o.data.vertices]
            fs += [[k + i for i in p.vertices] for p in o.data.polygons]
        return BVHTree.FromPolygons(vs, fs)

    by = {}
    for o in objs:
        by.setdefault(o.name.split("_")[1], []).append(o)
    trees = {k: tree(v) for k, v in by.items()}
    names = sorted(trees)
    bad = 0
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            n = trees[a].overlap(trees[b])
            if n:
                bad += 1
                vs = [ob.matrix_world @ p.center for ob in by[a] for p in ob.data.polygons]
                print("KOLIZJA", a, "x", b, len(n), {tuple(round(c, 1) for c in vs[i]) for i, _ in n})
    others = [o for o in bpy.data.objects if o.type == "MESH" and o not in objs and o.data.vertices
              and (o.name.startswith(("Okno_", "Drzwi_", "Schody_", "Lampa_", "Brama_", "Antresola_slupy", "Antresola_podciag", "Swietlik", "Dach_"))) and not o.name.startswith("Schody_poz")]
    for o in others:
        t = tree([o])
        for a in names:
            n = t.overlap(trees[a])
            if n:
                bad += 1
                vs = [ob.matrix_world @ p.center for ob in by[a] for p in ob.data.polygons]
                print("STYK", a, "x", o.name, sorted({tuple(round(c, 2) for c in vs[j]) for _, j in n})[:6])
    print("kolizji:", bad, "(dozwolone: trójniki kotłownia-ogrzewanie-nagrzewnica, mocowania do dachu i lamp)")


def main():
    col = bpy.data.collections["Rury_instalacje"]
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    paint = {"red": (0.62, 0.05, 0.035), "blue": (0.05, 0.2, 0.5), "teal": (0.04, 0.24, 0.3), "yellow": (0.85, 0.5, 0.03),
             "grey": (0.36, 0.38, 0.38), "white": (0.8, 0.78, 0.7)}
    mats = {}
    for k, rgb in paint.items():
        m = bpy.data.materials.new("Instalacja_" + k)
        tint_texture(m, "metal_light.jpg", [min(1.0, c / 0.62) for c in rgb])
        mats[k] = m
    mats["metal"] = bpy.data.materials["Metal_ciemny"]
    mats["zinc"] = bpy.data.materials["Attyka_obrobka"]
    mats["brass"] = bpy.data.materials["Mosiadz"]
    mats["dark"] = color_material("Instalacja_czarna", (0.02, 0.02, 0.022), 0.5)
    mats["green"] = color_material("Instalacja_zielona", (0.05, 0.5, 0.12), 0.4)
    mats["orange"] = color_material("Instalacja_pomaranczowa", (0.8, 0.25, 0.03), 0.6)

    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()

    def roof(x, y):
        hit, p, _, _, obj, _ = bpy.context.scene.ray_cast(dg, Vector((x, y, 8.8)), Z)
        if not hit:
            raise RuntimeError("brak dachu nad %.2f %.2f" % (x, y))
        return p.z

    boiler_room()
    heating()
    sink()
    hydrant()
    duct(roof)
    electric(roof)
    air_conditioner()
    objs = [save(m, "Instalacja_%s_%s" % key, mats[key[1]], col) for key, m in K.parts.items() if m.bm.faces]
    bpy.context.view_layer.update()
    check(objs)
    print("trójkąty instalacji:", sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons), "obiektów:", len(objs))
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


if __name__ == "__main__":
    main()
