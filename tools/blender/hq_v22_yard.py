"""Krok 17 przebudowy Siedziby: podwórko i instalacje na elewacji (siedziba_v21 -> siedziba_v22).

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v21.blend \
      -P tools/blender/hq_v22_yard.py -- assets/models/hq/source/siedziba_v22.blend

  naprawa      drobne migotania; czoło płyty dachu biura leżało w licu ściany pokoju (migający czarny klin nad drzwiami)
  elewacja     rury i kable przy skrzynkach od nowa: z ziemi do skrzynki, ze skrzynki w ścianę
  plac         kontener, wiata śmietnikowa, palarnia, latarnia, taca pod beczki, słupki i znak przy
               butlach, stojak na rowery, skrzynka na listy, odwodnienie, studzienka, malowanie, opaska
Rzeczy, które stoją luzem (palety, beczki, opony...), są w scenes/levels/hq_layout.tscn.
Punkty placu podajemy w układzie gry: G(x, wysokość, z).
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq_common import collection, color_material, remove, set_texture, tint_texture, world_uv  # noqa: E402
from hq_v20_lamps import DOWN, Lamp, lathe, ring, save, sweep  # noqa: E402
from hq_v21_pipes import K, collar, pipe, rounded, valve  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def G(x, h, z):
    return Vector((4.9 - x, z - 4.28, h))


def gbox(system, mat, a, b):
    K(system, mat).box(G(*a), G(*b))


def gbeam(system, mat, a, b, t):
    K(system, mat).beam(G(*a), G(*b), t)


def prism(m, profile, z0, z1):
    """Graniastosłup wzdłuż osi z gry. profile: [(x, wysokość)]."""
    a = [m.bm.verts.new(G(x, h, z0)) for x, h in profile]
    b = [m.bm.verts.new(G(x, h, z1)) for x, h in profile]
    m.bm.faces.new(a)
    m.bm.faces.new(b[::-1])
    for i in range(len(a)):
        j = (i + 1) % len(a)
        m.bm.faces.new((a[i], b[i], b[j], a[j]))


UV_SCALE = {"morski": 2.7, "morski_rama": 2.7, "farba_zolta": 1.3, "trawnik": 3.2}   # metry na obrazek


def rescale_uv(obj, scale):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    world_uv(bm, Matrix.Identity(4), scale)
    bm.to_mesh(obj.data)
    bm.free()


def wood_uv(obj):
    """Każda belka dostaje jedną deskę z tekstury (8 rzędów), słoje wzdłuż belki, bez łączeń desek."""
    rnd = random.Random(7)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.verify()
    todo = set(bm.verts)
    while todo:
        stack, part = [todo.pop()], []
        while stack:
            v = stack.pop()
            part.append(v)
            for e in v.link_edges:
                w = e.other_vert(v)
                if w in todo:
                    todo.remove(w)
                    stack.append(w)
        lo = [min(v.co[i] for v in part) for i in range(3)]
        size = [max(v.co[i] for v in part) - lo[i] for i in range(3)]
        along = size.index(max(size))
        for k, f in enumerate({f for v in part for f in v.link_faces}):
            row = rnd.randrange(8)              # od dołu obrazka; parzyste mają łączenie na 0,75, nieparzyste na 0,25
            joint = 0.75 if row % 2 == 0 else 0.25
            n = max(range(3), key=lambda i: abs(f.normal[i]))
            axes = [i for i in range(3) if i != n]
            u = along if along in axes else axes[0]
            v2 = axes[0] if axes[1] == u else axes[1]
            length = max(1.3, size[u] / 0.9)
            start = joint + 0.05 + rnd.random() * max(0.0, 0.9 - size[u] / length)
            width = max(size[v2], 0.09)
            for loop in f.loops:
                p = loop.vert.co
                loop[uv].uv = (start + (p[u] - lo[u]) / length, (row + 0.09 + 0.82 * (p[v2] - lo[v2]) / width) / 8)
    bm.to_mesh(obj.data)
    bm.free()


def fix_roof_edge():
    """Płyta dachu biura: czoło widoczne tylko tam, gdzie ściana jest zewnętrzna (z gry > 17,28)."""
    o = bpy.data.objects["Dach_zaplecze"]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    inv = o.matrix_world.inverted()
    face = next(f for f in bm.faces if (o.matrix_world.to_3x3() @ f.normal).x < -0.9)
    cut, n = inv @ G(9.25, 5.0, 17.28), inv.to_3x3() @ Y
    bmesh.ops.bisect_plane(bm, geom=[face, *face.edges, *face.verts], plane_co=cut, plane_no=n)
    inside = [f for f in bm.faces if (o.matrix_world.to_3x3() @ f.normal).x < -0.9
              and (o.matrix_world @ f.calc_center_median()).y < 13.0]
    assert len(inside) == 1, inside
    bmesh.ops.delete(bm, geom=inside, context="FACES_ONLY")
    bm.to_mesh(o.data)
    bm.free()


def inflate(names, by=0.003):
    """Odsuwa ścianki o włos, żeby nie leżały dokładnie w licu ściany / stopnia (migotanie)."""
    for name in names:
        bm = bmesh.new()
        me = bpy.data.objects[name].data
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        for v, n in [(v, v.normal.copy()) for v in bm.verts]:
            v.co += n * by
        bm.to_mesh(me)
        bm.free()


def facade():
    """Każda skrzynka: kabel wychodzi z ziemi od dołu, a od góry wchodzi rozetą w ścianę."""
    remove("Instalacje_rury", "Skrzynka_elektryczna_rura")
    s = "Elewacja"

    def sleeve(p, r):           # betonowy kołnierz w ziemi
        lathe(K(s, "beton"), [(0, 0), (r * 3.4, 0), (r * 3.4, 0.05), (r * 2.4, 0.07), (0, 0.07)], p, Z, 14)

    def feed(base, wall_dir, gap, z_bottom, z_top, z_wall, r=0.026, mat="grey"):
        """base: punkt na osi rury (z = 0), gap: odległość osi od ściany."""
        b, w = Vector(base), Vector(wall_dir)
        pipe(s, mat, [b + Z * 0.02, b + Z * (z_bottom + 0.02)], r, w, gap)
        sleeve(b, r)
        pipe(s, mat, [b + Z * (z_top - 0.02), b + Z * z_wall, b + Z * z_wall + w * gap], r, [w, None], gap, (None, "wall"))

    # Lewa ściana hali: rozdzielnia, sterowanie, licznik.
    feed((-3.55, -0.12, 0), Y, 0.12, 0.95, 1.75, 3.6)
    feed((-0.75, -0.1, 0), Y, 0.1, 0.7, 1.25, 2.6, 0.02)
    feed((4.2, -0.11, 0), Y, 0.11, 0.85, 1.65, 3.2)
    # Front: skrzynka bramy pod szyldem.
    feed((4.99, 6.65, 0), -X, 0.09, 0.85, 1.7, 2.15, 0.02)
    # Hala przy biurze: zasilanie klimatyzatora.
    b = Vector((4.12, 10.29, 0))
    pipe(s, "grey", [b + Z * 0.02, b + Z * 1.02], 0.022, -Y, 0.09)
    sleeve(b, 0.022)
    pipe(s, "grey", [b + Z * 1.73, b + Z * 3.6, Vector((3.96, 10.29, 3.6))], 0.022, [-Y, None], 0.09)
    # Tył przybudówki: dwie skrzynki spięte rurką.
    feed((-9.22, 7.4, 0), X, 0.12, 1.0, 1.95, 3.2)
    pipe(s, "grey", [(-9.18, 6.63, 1.38), (-9.18, 7.07, 1.38)], 0.018, None)
    feed((-9.18, 6.48, 0), X, 0.08, 1.15, 1.6, 2.4, 0.018)
    # Bok przybudówki i wejście do biura.
    feed((-4.95, 13.1, 0), -Y, 0.1, 0.95, 1.6, 2.9)
    feed((2.45, 12.02, 0), -X, 0.1, 1.2, 1.8, 2.95, 0.02)

    # Gaz: szafka przy ścianie magazynu dokładnie tam, gdzie w środku zaczyna się żółta rura do kotła.
    y = 0.8
    K(s, "zolty").box((-5.72, y, 0.5), (-5.12, y - 0.24, 1.15))
    K(s, "zolty").box((-5.69, y - 0.24, 0.53), (-5.15, y - 0.255, 1.12))
    K(s, "metal").box((-5.21, y - 0.255, 0.78), (-5.18, y - 0.28, 0.88))
    for i in range(4):
        K(s, "dark").box((-5.6, y - 0.255, 0.98 + i * 0.03), (-5.35, y - 0.259, 0.992 + i * 0.03))
    g = Vector((-5.42, y - 0.1, 0))
    pipe(s, "yellow", [g + Z * 0.02, g + Z * 0.52], 0.024, None)
    sleeve(g, 0.024)
    pipe(s, "yellow", [g + Z * 1.13, g + Z * 2.6, (-5.1, y - 0.1, 2.6), (-5.1, y, 2.6)], 0.024, [Y, None, None], 0.1, (None, "wall"))
    valve(s, g + Z * 1.45, Z, -Y, 0.024, "yellow", lever=True)


def paving():
    """Malowanie, odwodnienie i opaska - wszystko płaskie, bez kolizji."""
    s = "Nawierzchnia"
    h = 0.011                   # tuż nad betonem placu (0,006)

    def line(mat, x0, z0, x1, z1, w=0.1):
        if abs(x1 - x0) > abs(z1 - z0):
            gbox(s, mat, (x0, 0, z0 - w / 2), (x1, h, z0 + w / 2))
        else:
            gbox(s, mat, (x0 - w / 2, 0, z0), (x0 + w / 2, h, z1))

    # Miejsce wózka widłowego.
    x0, x1, z0, z1 = -4.15, -0.55, 11.35, 13.1
    for z in (z0, z1):
        line("farba_zolta", x0, z, x1, z)
    line("farba_zolta", x0, z0, x0, z1)
    for i in range(4):          # skośne pasy z przodu
        a = z0 + 0.12 + i * 0.4
        K(s, "farba_zolta").hexa([G(x0 - 0.12, 0, a), G(x0 - 0.42, 0, a + 0.24), G(x0 - 0.42, 0, a + 0.38), G(x0 - 0.12, 0, a + 0.14),
                                  G(x0 - 0.12, h, a), G(x0 - 0.42, h, a + 0.24), G(x0 - 0.42, h, a + 0.38), G(x0 - 0.12, h, a + 0.14)])
    # Odwodnienie liniowe przed bramą: rynna z kratą.
    gbox(s, "dark", (-3.06, 0, 5.2), (-2.78, 0.012, 9.96))
    for x in (-3.07, -2.78):
        gbox(s, "metal", (x - 0.015, 0, 5.2), (x + 0.015, 0.03, 9.96))
    for i in range(48):
        z = 5.25 + i * 0.098
        gbox(s, "metal", (-3.06, 0.005, z), (-2.78, 0.026, z + 0.045))
    # Studzienka.
    c = G(-5.6, 0, 13.6)
    lathe(K(s, "metal"), [(0, 0), (0.42, 0), (0.42, 0.02), (0.36, 0.022), (0.36, 0.014), (0.34, 0.014), (0.34, 0.022), (0, 0.022)], c, Z, 28)
    for i in range(-2, 3):
        for j in range(-2, 3):
            if i * i + j * j < 6:
                K(s, "metal").box(c + Vector((i * 0.11 - 0.03, j * 0.11 - 0.03, 0.02)), c + Vector((i * 0.11 + 0.03, j * 0.11 + 0.03, 0.03)))
    # Trawnik za budynkiem (do murku).
    for a, b, c1, d in ((0.0, 3.5, 16.85, 4.5), (14.58, 4.5, 16.85, 20.9), (9.83, 17.86, 14.58, 20.9)):
        gbox(s, "trawnik", (a, -0.03, b), (c1, 0.012, d))
    # Opaska wokół budynku od strony trawy, z krawężnikiem.
    w = 0.5
    strips = [(0.05, 3.78, 9.8, 4.28), (9.8, 4.58, 14.5, 5.08), (14.0, 5.08, 14.5, 17.28), (9.25, 17.28, 14.5, 17.78),
              (9.25, 17.78, 9.75, 20.78), (2.6, 20.48, 9.25, 20.78)]
    for a, b, c1, d in strips:
        gbox(s, "beton", (a, -0.05, b), (c1, 0.035, d))
    for a, b, c1, d in ((9.8, 4.5, 14.58, 4.58), (14.5, 4.58, 14.58, 17.86), (9.75, 17.78, 14.5, 17.86), (9.75, 17.86, 9.83, 20.78)):
        gbox(s, "beton", (a, -0.05, b), (c1, 0.09, d))


def container():
    """Kontener magazynowy 10 stóp na belkach, drzwi na wschód."""
    s = "Kontener"
    x0, x1, z0, z1, h0, h1 = -9.4, -6.4, 18.25, 20.65, 0.14, 2.72
    for x in (x0 + 0.35, x1 - 0.35):
        gbox(s, "drewno", (x - 0.12, 0, z0 - 0.05), (x + 0.12, h0, z1 + 0.05))
    t = 0.12
    # Rama: słupy, podłużnice, poprzeczki, narożniki.
    for x in (x0, x1 - t):
        for z in (z0, z1 - t):
            gbox(s, "morski_rama", (x, h0, z), (x + t, h1, z + t))
            for h in (h0 - 0.005, h1 - 0.115):
                gbox(s, "steel", (x - 0.012, h, z - 0.012), (x + t + 0.012, h + 0.12, z + t + 0.012))
    for h in (h0, h1 - t):
        for z in (z0, z1 - t):
            gbox(s, "morski_rama", (x0 + t, h, z + 0.01), (x1 - t, h + t, z + t - 0.01))
        for x in (x0, x1 - t):
            gbox(s, "morski_rama", (x + 0.01, h, z0 + t), (x + t - 0.01, h + t, z1 - t))
    # Ściany z trapezowymi przetłoczeniami.
    m = K(s, "morski")

    def ribs(a0, a1, put):
        n = round((a1 - a0) / 0.26)
        p = (a1 - a0) / n
        pts = [(a0, 0.0)]
        for i in range(n):
            a = a0 + i * p
            pts += [(a + p * 0.25, 0.0), (a + p * 0.38, 0.045), (a + p * 0.75, 0.045), (a + p * 0.88, 0.0)]
        pts.append((a1, 0.0))
        low = [m.bm.verts.new(put(u, d, 0)) for u, d in pts]
        up = [m.bm.verts.new(put(u, d, 1)) for u, d in pts]
        for i in range(len(pts) - 1):
            m.bm.faces.new((low[i], low[i + 1], up[i + 1], up[i]))

    lo, hi = h0 + t, h1 - t
    gbox(s, "morski", (x0 + 0.075, lo, z0 + 0.075), (x1 - 0.03, hi + 0.06, z1 - 0.075))     # pełny środek (i dach)
    ribs(x0 + t, x1 - t, lambda u, d, k: G(u, (lo, hi)[k], z0 + 0.07 - d))
    ribs(x0 + t, x1 - t, lambda u, d, k: G(u, (lo, hi)[k], z1 - 0.07 + d))
    ribs(z0 + t, z1 - t, lambda u, d, k: G(x0 + 0.07 - d, (lo, hi)[k], u))
    ribs(x0 + t, x1 - t, lambda u, d, k: G(u, hi + 0.062 + d, (z0 + t, z1 - t)[k]))
    # Drzwi: dwa skrzydła, cztery drągi, klamki, zawiasy.
    mid = (z0 + z1) / 2
    for a, b in ((z0 + t + 0.015, mid - 0.008), (mid + 0.008, z1 - t - 0.015)):
        gbox(s, "morski_rama", (x1 - 0.03, lo + 0.015, a), (x1 + 0.012, hi - 0.015, b))
        for f in (0.0, 0.34, 0.68):     # przetłoczenia skrzydła
            h = lo + 0.1 + f * (hi - lo)
            gbox(s, "morski", (x1 + 0.012, h, a + 0.07), (x1 + 0.024, h + 0.6, b - 0.07))
        for f in (0.28, 0.72):
            z = a + (b - a) * f
            sweep(K(s, "metal"), [G(x1 + 0.05, lo + 0.02, z), G(x1 + 0.05, hi - 0.02, z)], 0.016, segs=8)
            for h in (lo + 0.06, lo + 0.75, lo + 1.5, hi - 0.06):
                gbox(s, "metal", (x1 + 0.01, h - 0.03, z - 0.035), (x1 + 0.068, h + 0.03, z + 0.035))
            gbeam(s, "metal", (x1 + 0.075, lo + 0.95, z), (x1 + 0.075, lo + 0.93, z + (0.24 if f < 0.5 else -0.24)), 0.022)
    for z in (z0 + 0.06, z1 - 0.06):
        for h in (0.5, 1.15, 1.8, 2.35):
            K(s, "metal").tube(G(x1 + 0.02, h - 0.06, z), G(x1 + 0.02, h + 0.06, z), 0.026, segments=8)
    gbox(s, "metal", (x1 + 0.06, 1.28, mid - 0.05), (x1 + 0.1, 1.4, mid + 0.05))       # kłódka
    ring(K(s, "zinc"), G(x1 + 0.08, 1.4, mid), X, 0.035, 0.008, 12)


def shelter(s, x0, x1, z0, z1, h_back, h_front, sides, bays=2):
    """Wiata przy murku: tył na zachód (x0), otwarta na wschód (x1)."""
    for i in range(bays + 1):
        z = z0 + (z1 - z0) * i / bays
        for x, h in ((x0 + 0.04, h_back), (x1 - 0.04, h_front)):
            if x > x0 + 0.5 and 0 < i < bays:
                continue        # z przodu tylko słupy skrajne
            gbox(s, "steel", (x - 0.035, 0, z - 0.035), (x + 0.035, h, z + 0.035))
            gbox(s, "steel", (x - 0.08, 0, z - 0.08), (x + 0.08, 0.014, z + 0.08))
        gbeam(s, "steel", (x0 - 0.05, h_back + 0.005, z), (x1 + 0.1, h_front + 0.02, z), 0.06)
    for x, h in ((x0 + 0.04, h_back), (x1 - 0.04, h_front)):
        gbeam(s, "steel", (x, h - 0.05, z0), (x, h - 0.05, z1), 0.055)
    # Dach z blachy trapezowej, żebra zgodnie ze spadkiem.
    m = K(s, "blacha")
    a, b = z0 - 0.15, z1 + 0.15
    n = round((b - a) / 0.2)
    p = (b - a) / n
    pts = []
    for i in range(n):
        pts += [(a + i * p, 0), (a + (i + 0.4) * p, 0), (a + (i + 0.52) * p, 0.035), (a + (i + 0.88) * p, 0.035)]
    pts.append((b, 0))
    xb, xf = x0 - 0.08, x1 + 0.2
    slope = (h_front - h_back) / (x1 - x0)
    base = h_back + 0.05
    outline = [(z, d) for z, d in pts] + [(z, -0.014) for z, d in pts[::-1]]      # płaski spód (słońce nie przecieka)
    r0 = [m.bm.verts.new(G(xb, base + d, z)) for z, d in outline]
    r1 = [m.bm.verts.new(G(xf, base + slope * (xf - xb) + d, z)) for z, d in outline]
    k = len(outline)
    for i in range(k):
        m.bm.faces.new((r0[i], r0[(i + 1) % k], r1[(i + 1) % k], r1[i]))
    for i in range(len(pts) - 1):
        for r in (r0, r1):
            m.bm.faces.new((r[i], r[i + 1], r[k - 2 - i], r[k - 1 - i]))
    hf = base + slope * (xf - xb)
    gbeam(s, "metal", (xf, hf - 0.01, a), (xf, hf - 0.01, b), 0.05)
    # Osłony z blachy między słupami. Żebra tylko od zewnątrz: od środka słońce przeciekało na ich boki.
    def sheet(p0, p1, lo, hi):
        d = (Vector(p1) - Vector(p0))
        k = max(2, round(d.length / 0.16))
        n = Vector((0.01, 0)) if abs(d.y) > abs(d.x) else Vector((0, 0.01))
        gbox(s, "blacha", (p0[0] - n.x, lo + 0.005, p0[1] - n.y), (p1[0] + n.x, hi - 0.005, p1[1] + n.y))
        for i in range(k):
            q0, q1 = Vector(p0) + d * (i / k), Vector(p0) + d * ((i + 0.55) / k)
            across = 0.022
            if abs(d.x) > abs(d.y):
                out = math.copysign(across, q0.y - (z0 + z1) / 2)
                gbox(s, "blacha", (q0.x, lo, q0.y), (q1.x, hi, q0.y + out))
            else:
                gbox(s, "blacha", (q0.x - across, lo, q0.y), (q0.x, hi, q1.y))

    sheet((x0 + 0.04, z0 + 0.04), (x0 + 0.04, z1 - 0.04), 0.25, h_back - 0.25)
    for z in sides:
        sheet((x0 + 0.08, z), (x1 - 0.08, z), 0.25, h_back - 0.25)
        gbeam(s, "steel", (x0 + 0.04, h_back - 0.24, z), (x1 - 0.04, h_back - 0.24, z), 0.04)
        gbeam(s, "steel", (x0 + 0.04, 0.24, z), (x1 - 0.04, 0.24, z), 0.04)


def bin_inside(x0, zc, h):
    """Światło kubła na wysokości h: (x od, x do, z od, z do)."""
    t = (h - 0.2) / 0.96
    return (x0 + 0.14 - 0.07 * t, x0 + 0.84 + 0.08 * t, zc - 0.49 - 0.07 * t, zc + 0.49 + 0.07 * t)


def bin_1100(s, x0, zc, mat, lid_open=0.0):
    """Pojemnik 1100 l na kółkach, tył przy murku."""
    m = K(s, mat)
    d, w = 0.98, 1.24
    z0, z1 = zc - w / 2, zc + w / 2
    # Wanna: dno, ścianki, kołnierz i pusty środek - jedna zamknięta skorupa z pierścieni (wysokość, x, x, z, z).
    loops = [(0.2, x0 + 0.1, x0 + d - 0.1, z0 + 0.09, z1 - 0.09), (1.1, x0 + 0.03, x0 + d - 0.02, z0 + 0.03, z1 - 0.03),
             (1.1, x0, x0 + d + 0.02, z0, z1), (1.16, x0, x0 + d + 0.02, z0, z1),
             (1.16,) + bin_inside(x0, zc, 1.16), (0.25,) + bin_inside(x0, zc, 0.25)]
    rings = [[m.bm.verts.new(G(x, h, z)) for x, z in ((xa, za), (xb, za), (xb, zb), (xa, zb))] for h, xa, xb, za, zb in loops]
    m.bm.faces.new(rings[0])
    m.bm.faces.new(rings[-1])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            m.bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    for k in range(4):          # żebra na froncie
        z = z0 + 0.2 + k * (w - 0.4) / 3
        gbeam(s, mat, (x0 + d - 0.09, 0.24, z), (x0 + d - 0.012, 1.1, z), 0.05)
    # Pokrywa: łukowa, zawias z tyłu.
    arc = [(x0 + 0.03 + (d - 0.03) * i / 8, 1.165 + 0.24 * math.sin(math.pi * (0.12 + 0.88 * i / 8)) ** 0.8) for i in range(9)]
    full = arc + [(x0 + 0.03, 1.165)]
    hollow = arc + [(x0 + d - 0.03, 1.165)] + [(x, h - 0.025) for x, h in arc[7:0:-1]] + \
        [(x0 + 0.055, arc[0][1] - 0.025), (x0 + 0.055, 1.165), (x0 + 0.03, 1.165)]
    c, sn = math.cos(lid_open), math.sin(lid_open)
    ox, oh = x0 + 0.03, 1.165

    def turned(prof):
        return [(ox + (x - ox) * c - (h - oh) * sn, oh + (x - ox) * sn + (h - oh) * c) for x, h in prof]

    lid = K(s, mat + "_wieko")
    prism(lid, turned(hollow), z0 + 0.045, z1 - 0.045)      # pusta od spodu skorupa i dwa policzki
    prism(lid, turned(full), z0 + 0.02, z0 + 0.045)
    prism(lid, turned(full), z1 - 0.045, z1 - 0.02)
    for z in (z0 - 0.02, z1 + 0.02):            # czopy do podnoszenia
        K(s, "metal").tube(G(x0 + d / 2, 1.05, z - 0.05), G(x0 + d / 2, 1.05, z + 0.05), 0.025, segments=10)
    sweep(K(s, "metal"), [G(x0 + d + 0.0, 0.95, z0 + 0.25), G(x0 + d + 0.06, 0.95, z0 + 0.27), G(x0 + d + 0.06, 0.95, z1 - 0.27), G(x0 + d, 0.95, z1 - 0.25)], 0.014, segs=8)
    for x in (x0 + 0.2, x0 + d - 0.2):
        for z in (z0 + 0.2, z1 - 0.2):
            K(s, "dark").tube(G(x, 0.08, z - 0.025), G(x, 0.08, z + 0.025), 0.08, segments=14)
            for q in (-0.035, 0.035):
                gbox(s, "metal", (x - 0.02, 0.07, z + q - 0.004), (x + 0.02, 0.21, z + q + 0.004))


def bag(s, x, z, r, tilt=0.0, h=0.0, mat="worki", inside=None):
    """Zawiązany worek na śmieci. inside=(x0, zc): leży w kuble, więc ścianki go spłaszczają."""
    prof = [(0, 0), (r * 0.55, 0.0), (r * 0.9, r * 0.12), (r * 1.04, r * 0.4), (r * 1.0, r * 0.75), (r * 0.82, r * 1.1), (r * 0.5, r * 1.38),
            (r * 0.2, r * 1.52), (r * 0.09, r * 1.62), (r * 0.17, r * 1.78), (r * 0.24, r * 1.95), (0, r * 1.84)]
    m = K(s, mat)
    n0 = len(m.bm.verts)
    c = G(x, h, z)
    lathe(m, prof, c, Z, 20)
    m.bm.verts.ensure_lookup_table()
    for v in m.bm.verts[n0:]:                   # pogniecenia i fałdy zbiegające się do węzła
        a, up = math.atan2(v.co.y - c.y, v.co.x - c.x), (v.co.z - c.z) / r
        k = 1 + 0.07 * math.sin(a * 5 + up * 3 + x * 7) + 0.05 * math.sin(a * 3 - up * 4 + z * 5) + 0.06 * min(up, 1.4) * math.sin(a * 10)
        v.co.x, v.co.y = c.x + (v.co.x - c.x) * k + tilt * up * r, c.y + (v.co.y - c.y) * k
        if inside:
            xa, xb, za, zb = bin_inside(*inside, min(v.co.z, 1.16))
            v.co.x = min(max(v.co.x, 4.9 - xb + 0.008), 4.9 - xa - 0.008)
            v.co.y = min(max(v.co.y, za - 4.28 + 0.008), zb - 4.28 - 0.008)


def bins():
    s = "Smietnik"
    x0, x1, z0, z1 = -9.5, -7.95, 11.35, 14.5
    shelter(s, x0, x1, z0, z1, 1.95, 2.2, (z0 + 0.04, z1 - 0.04))
    bin_1100(s, -9.32, 12.16, "zielony")
    bin_1100(s, -9.32, 13.66, "granat", math.radians(58))
    box = (-9.32, 13.66)
    for x, z, r, tilt, h, mat in ((-9.02, 13.4, 0.29, 0.0, 0.42, "worki"), (-8.68, 13.42, 0.28, 0.0, 0.42, "worki"),     # spód
                                  (-9.0, 13.92, 0.29, 0.0, 0.42, "worki"), (-8.68, 13.94, 0.28, 0.0, 0.42, "worki"),
                                  (-8.98, 13.38, 0.27, 0.15, 0.84, "worki"), (-8.66, 13.36, 0.23, -0.2, 0.8, "worki_szare"),    # wierzch
                                  (-9.0, 13.9, 0.26, -0.1, 0.9, "worki_szare"), (-8.68, 13.68, 0.25, 0.2, 0.86, "worki"),
                                  (-8.67, 14.0, 0.22, 0.1, 0.8, "worki_zolte")):
        bag(s, x, z, r, tilt, h, mat, box)
    bag(s, -8.02, 14.02, 0.27, 0.12)
    bag(s, -7.72, 13.6, 0.22, -0.1)


def smoking():
    """Palarnia: ławka pod wiatą, popielnica i tabliczka z papierosem."""
    s = "Palarnia"
    x0, x1, z0, z1 = -9.5, -7.95, 15.0, 17.45
    shelter(s, x0, x1, z0, z1, 2.15, 2.4, (z0 + 0.04,))
    # Ławka z desek.
    for i in range(4):
        gbox(s, "drewno", (-9.32 + i * 0.12, 0.44, 15.35), (-9.22 + i * 0.12, 0.48, 17.1))
    for h in (0.68, 0.84):
        gbox(s, "drewno", (-9.375, h, 15.35), (-9.335, h + 0.11, 17.1))
    for z in (15.6, 16.85):
        gbeam(s, "metal", (-9.3, 0, z), (-9.3, 0.42, z), 0.05)
        gbeam(s, "metal", (-8.92, 0, z), (-8.92, 0.42, z), 0.05)
        gbeam(s, "metal", (-9.33, 0.42, z), (-8.86, 0.42, z), 0.05)
        gbeam(s, "metal", (-9.31, 0.42, z), (-9.36, 0.97, z), 0.045)
    # Popielnica stojąca z niedopałkami.
    c = G(-8.45, 0, 17.05)
    lathe(K(s, "zinc"), [(0, 0), (0.17, 0), (0.17, 0.03), (0.12, 0.05), (0.12, 0.62), (0.16, 0.66), (0.16, 0.72), (0.145, 0.72), (0.145, 0.69), (0, 0.69)], c, Z, 20)
    lathe(K(s, "piasek"), [(0, 0.68), (0.143, 0.68), (0.1, 0.705), (0, 0.71)], c, Z, 16)
    for a, r in ((0.3, 0.06), (1.7, 0.09), (2.9, 0.04), (4.4, 0.085), (5.3, 0.05)):
        p = c + Vector((math.cos(a) * r, math.sin(a) * r, 0.7))
        K(s, "white").tube(p, p + Vector((0.012, 0.008 * math.cos(a), 0.035)), 0.006, segments=6)
    # Tabliczka: papieros z dymem.
    x, zc, h = -9.42, 16.22, 1.45
    gbox(s, "white", (x, h - 0.2, zc - 0.3), (x + 0.012, h + 0.2, zc + 0.3))
    xf = x + 0.013
    gbox(s, "dark", (x - 0.004, h - 0.215, zc - 0.315), (x + 0.008, h + 0.215, zc + 0.315))
    gbox(s, "dark", (xf, h - 0.09, zc - 0.21), (xf + 0.003, h - 0.03, zc + 0.02))
    gbox(s, "orange", (xf, h - 0.09, zc + 0.02), (xf + 0.003, h - 0.03, zc + 0.12))
    gbox(s, "red", (xf, h - 0.09, zc - 0.24), (xf + 0.003, h - 0.03, zc - 0.215))
    sweep(K(s, "dark"), [G(xf + 0.003, h - 0.01 + i * 0.022, zc - 0.225 + 0.025 * math.sin(i * 1.1)) for i in range(8)], 0.007, segs=6)


def barrels_tray():
    """Żółta taca wychwytowa z kratą - beczki ze sceny stoją na niej (wierzch 0,24 m)."""
    s = "Taca"
    x0, x1, z0, z1 = -5.7, -4.0, 3.72, 4.72
    gbox(s, "zolty", (x0, 0.08, z0), (x1, 0.21, z1))
    for x in (x0 + 0.1, (x0 + x1) / 2 - 0.08, x1 - 0.26):
        gbox(s, "zolty", (x, 0, z0 + 0.04), (x + 0.16, 0.08, z1 - 0.04))
    for a, b in (((x0, z0), (x1, z0 + 0.04)), ((x0, z1 - 0.04), (x1, z1)), ((x0, z0), (x0 + 0.04, z1)), ((x1 - 0.04, z0), (x1, z1))):
        gbox(s, "zolty", (a[0], 0.2, a[1]), (b[0], 0.24, b[1]))
    for i in range(1, 17):
        x = x0 + i * (x1 - x0) / 17
        gbox(s, "metal", (x - 0.012, 0.205, z0 + 0.04), (x + 0.012, 0.238, z1 - 0.04))
    for i in range(1, 4):
        z = z0 + i * (z1 - z0) / 4
        gbox(s, "metal", (x0 + 0.04, 0.21, z - 0.008), (x1 - 0.04, 0.234, z + 0.008))
    # Kliny pod leżącą beczką.
    for z, k in ((3.93, 1), (4.47, -1)):
        for x in (-2.95, -2.45):
            K(s, "drewno").hexa([G(x, 0, z - 0.09), G(x + 0.12, 0, z - 0.09), G(x + 0.12, 0, z + 0.09), G(x, 0, z + 0.09),
                                 G(x, 0.13, z - 0.09 if k > 0 else z + 0.05), G(x + 0.12, 0.13, z - 0.09 if k > 0 else z + 0.05),
                                 G(x + 0.12, 0.13, z - 0.05 if k > 0 else z + 0.09), G(x, 0.13, z - 0.05 if k > 0 else z + 0.09)])


def gas_corner():
    """Słupki chroniące butle przed wózkiem i znak zakazu ognia."""
    s = "Butle"
    for x in (-5.95, -4.3, -2.65):
        c = G(x, 0, 19.3)
        lathe(K(s, "zolty"), [(0, 0), (0.075, 0), (0.075, 0.86), (0.06, 0.91), (0.03, 0.935), (0, 0.94)], c, Z, 16)
        lathe(K(s, "dark"), [(0.0755, 0.55), (0.077, 0.55), (0.077, 0.68), (0.0755, 0.68)], c, Z, 16, closed=True)
        lathe(K(s, "beton"), [(0, 0), (0.15, 0), (0.15, 0.03), (0.1, 0.045), (0, 0.045)], c, Z, 16)
    x, z, h = -4.3, 20.72, 1.72
    sweep(K(s, "zinc"), [G(x, 0, z), G(x, 2.0, z)], 0.026, segs=10)
    lathe(K(s, "white"), [(0, 0), (0.24, 0), (0.24, 0.01), (0, 0.01)], G(x, h, z - 0.03), -Y, 32)
    f = z - 0.042
    lathe(K(s, "red"), [(0.18, 0), (0.24, 0), (0.24, 0.005), (0.18, 0.005)], G(x, h, f + 0.001), -Y, 32, closed=True)
    # Płomień i przekreślenie.
    flame = [(0, -0.12), (0.06, -0.09), (0.075, -0.03), (0.045, 0.04), (0.04, 0.0), (0.01, 0.12), (-0.03, 0.05), (-0.04, 0.01), (-0.07, 0.04), (-0.075, -0.05), (-0.05, -0.1)]
    m = K(s, "dark")
    a = [m.bm.verts.new(G(x + u, h + v, f - 0.001)) for u, v in flame]
    b = [m.bm.verts.new(G(x + u, h + v, f - 0.004)) for u, v in flame]
    m.bm.faces.new(a)
    m.bm.faces.new(b[::-1])
    for i in range(len(a)):
        j = (i + 1) % len(a)
        m.bm.faces.new((a[i], b[i], b[j], a[j]))
    d = 0.2 * math.sqrt(0.5)
    K(s, "red").hexa([G(x + u, h + v, w) for w in (f - 0.004, f - 0.008) for u, v in ((-d - 0.017, d - 0.017), (-d + 0.017, d + 0.017), (d + 0.017, -d + 0.017), (d - 0.017, -d - 0.017))])


def bikes():
    """Stojak: jeden rower i samotne koło przypięte łańcuchem (ktoś był szybszy)."""
    s = "Rowery"
    for x in (-1.35, -0.6):
        path, _ = rounded([G(x, 0, 19.75), G(x, 0.8, 19.75), G(x, 0.8, 20.4), G(x, 0, 20.4)], 0.16)
        sweep(K(s, "zinc"), path, 0.024, segs=10)
        for z in (19.75, 20.4):
            lathe(K(s, "metal"), [(0, 0), (0.06, 0), (0.06, 0.012), (0, 0.012)], G(x, 0, z), Z, 12)

    def wheel(c):
        ring(K(s, "dark"), c, X, 0.315, 0.019, 32)
        ring(K(s, "zinc"), c, X, 0.292, 0.009, 32)
        K(s, "zinc").tube(c - X * 0.035, c + X * 0.035, 0.02, segments=10)
        for i in range(12):
            a = math.pi * 2 * i / 12
            K(s, "zinc").tube(c + X * (0.02 if i % 2 else -0.02), c + Vector((0, math.cos(a) * 0.29, math.sin(a) * 0.29)), 0.0025, segments=4)

    x = -1.47
    rear, front = G(x, 0.335, 19.42), G(x, 0.335, 20.44)
    wheel(rear)
    wheel(front)
    bb, seat, head, headlow = G(x, 0.3, 19.86), G(x, 0.83, 19.68), G(x, 0.84, 20.22), G(x, 0.7, 20.27)
    fr = K(s, "red")
    for a, b, r in ((bb, seat, 0.017), (seat - Z * 0.05, head, 0.017), (bb, headlow, 0.019), (head + Z * 0.05, headlow - Z * 0.04, 0.021)):
        sweep(fr, [a, b], r, segs=8)
    for k in (-0.045, 0.045):
        sweep(fr, [bb + X * k * 0.4, rear + X * k], 0.009, segs=6)
        sweep(fr, [seat - Z * 0.07 + X * k * 0.3, rear + X * k], 0.009, segs=6)
        sweep(fr, [headlow - Z * 0.05 + X * k * 0.6, headlow - Z * 0.07 + X * k, front + X * k], 0.011, segs=6)
    sweep(K(s, "zinc"), [seat, seat + (seat - bb).normalized() * 0.13], 0.012, segs=8)
    top = seat + (seat - bb).normalized() * 0.14
    K(s, "dark").hexa([top + Vector(v) for v in ((-0.075, -0.13, 0), (0.075, -0.13, 0), (0.018, 0.13, 0), (-0.018, 0.13, 0),
                                               (-0.065, -0.12, 0.045), (0.065, -0.12, 0.045), (0.014, 0.12, 0.035), (-0.014, 0.12, 0.035))])
    stem = head + Z * 0.05
    sweep(K(s, "zinc"), [stem, stem + Z * 0.09, stem + Z * 0.1 + Y * 0.06], 0.012, segs=8)
    bar = stem + Z * 0.1 + Y * 0.06
    path, _ = rounded([bar + X * 0.27 - Y * 0.14 + Z * 0.02, bar + X * 0.2 + Z * 0.02, bar - X * 0.2 + Z * 0.02, bar - X * 0.27 - Y * 0.14 + Z * 0.02], 0.05)
    sweep(K(s, "zinc"), path, 0.011, segs=8)
    for k in (-1, 1):
        sweep(K(s, "dark"), [bar + X * k * 0.27 - Y * 0.15 + Z * 0.02, bar + X * k * 0.24 - Y * 0.07 + Z * 0.02], 0.017, segs=8)
    K(s, "metal").tube(bb - X * 0.03, bb - X * 0.036, 0.085, segments=18)
    for k in (-1, 1):                           # korby i pedały
        e = bb + X * k * 0.05 + Vector((0, 0.1 * k, -0.12 * k))
        K(s, "metal").beam(bb + X * k * 0.045, e, 0.016)
        K(s, "dark").box(e + Vector((k * 0.005, -0.04, -0.01)), e + Vector((k * 0.09, 0.04, 0.01)))
    # Samotne koło oparte o pałąk, z kłódką.
    c = G(-0.68, 0.335, 20.12)
    wheel(c)
    ring(K(s, "orange"), G(-0.645, 0.63, 20.18), Y, 0.06, 0.011, 16)
    gbox(s, "metal", (-0.67, 0.5, 20.155), (-0.62, 0.575, 20.205))


def mailbox():
    """Skrzynka na listy na słupku przy wjeździe (słupek: scripts/levels/hq_fence.gd)."""
    s = "Poczta"
    x, z = -10.06, 10.68
    K(s, "granat").box(G(x, 1.05, z - 0.17), G(x - 0.16, 1.4, z + 0.17))
    K(s, "granat").hexa([G(x, 1.4, z - 0.19), G(x - 0.19, 1.39, z - 0.19), G(x - 0.19, 1.39, z + 0.19), G(x, 1.4, z + 0.19),
                         G(x, 1.46, z - 0.19), G(x - 0.19, 1.405, z - 0.19), G(x - 0.19, 1.405, z + 0.19), G(x, 1.46, z + 0.19)])
    gbox(s, "dark", (x - 0.163, 1.29, z - 0.12), (x - 0.158, 1.315, z + 0.12))
    gbox(s, "zinc", (x - 0.166, 1.32, z - 0.13), (x - 0.158, 1.335, z + 0.13))
    lathe(K(s, "zinc"), [(0, 0), (0.014, 0), (0.014, 0.008), (0, 0.008)], G(x - 0.16, 1.16, z), X, 10)
    # List, który się nie zmieścił.
    gbox(s, "white", (x - 0.24, 1.298, z - 0.07), (x - 0.15, 1.302, z + 0.09))


def yard_lamp(col, mats):
    lamp = Lamp("Lampa_plac_1", col, "black")
    f = G(-9.3, 0, 17.88)
    r = lamp.metal
    lathe(lamp.shade, [(0, 0), (0.16, 0), (0.16, 0.02), (0.1, 0.04), (0.085, 0.35), (0.06, 0.4), (0.05, 0.45), (0.045, 4.6), (0, 4.6)], f, Z, 18)
    for i in range(4):
        a = math.pi / 4 + math.pi / 2 * i
        lathe(r, [(0, 0), (0.016, 0), (0.016, 0.02), (0, 0.02)], f + Vector((math.cos(a) * 0.13, math.sin(a) * 0.13, 0.02)), Z, 6)
    d = Vector((-1, -0.35, 0)).normalized()     # nad plac
    pts = [f + Z * 4.5] + [f + Z * 4.75 + d * 0.65 * (1 - math.cos(a)) + Z * 0.55 * math.sin(a) for a in (math.radians(12 * i) for i in range(16))]
    sweep(r, pts, 0.026, segs=10)
    sweep(r, [f + Z * 4.1, f + Z * 4.72 + d * 0.2], 0.012, segs=6)
    for z in (4.1, 4.55):
        collar(r, f + Z * z, Z, 0.06, 0.06)
    mouth = lamp.dome(pts[-1] + Z * 0.01, DOWN, 0.3, 0.2, 26)
    lamp.guard(mouth, DOWN, 0.29, 0.1)
    lamp.save(mats)


def coplanar():
    """Szuka ścianek różnych obiektów leżących w tej samej płaszczyźnie i patrzących w tę samą stronę (migotanie)."""
    dg = bpy.context.evaluated_depsgraph_get()
    planes = {}
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        rot = o.matrix_world.to_3x3()
        for p in me.polygons:
            n = (rot @ p.normal).normalized()
            k = max(range(3), key=lambda i: abs(n[i]))
            if abs(n[k]) < 0.9999 or p.area < 0.004 or len(p.vertices) != 4:
                continue
            vs = [o.matrix_world @ me.vertices[i].co for i in p.vertices]
            u, w = [i for i in range(3) if i != k]
            box = (min(v[u] for v in vs), max(v[u] for v in vs), min(v[w] for v in vs), max(v[w] for v in vs))
            if (box[1] - box[0]) * (box[3] - box[2]) > p.area * 1.02 + 1e-4:
                continue
            mat = o.data.materials[p.material_index].name if o.data.materials else ""
            planes.setdefault((k, n[k] > 0, round(vs[0][k], 3)), []).append((box, o.name, mat))
        ev.to_mesh_clear()
    found = {}
    for key, faces in planes.items():
        for i, (a, na, ma) in enumerate(faces):
            for b, nb, mb in faces[i + 1:]:
                if ma == mb:
                    continue
                w, h = min(a[1], b[1]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[2], b[2])
                if w > 0.01 and h > 0.01 and w * h > 0.004:
                    cu, cv = (max(a[0], b[0]) + min(a[1], b[1])) / 2, (max(a[2], b[2]) + min(a[3], b[3])) / 2
                    c = [cu, cv]
                    c.insert(key[0], key[2])
                    d = Vector((0, 0, 0))
                    d[key[0]] = 1 if key[1] else -1
                    # Zasłonięte (styk brył, ścianka w innej bryle) nie szkodzi: patrzymy, czy przed nią jest wolne miejsce.
                    hit = bpy.context.scene.ray_cast(dg, Vector(c) + d * 0.002, d)
                    if hit[0] and (hit[2].dot(d) > 0 or (hit[1] - Vector(c)).length < 0.03):
                        continue
                    k2 = tuple(sorted((na, nb)))
                    if k2 not in found or found[k2][0] < w * h:
                        found[k2] = (w * h, "gra (%.2f, %.2f, %.2f)" % (4.9 - c[0], c[2], c[1] + 4.28))
    for (a, b), (area, where) in sorted(found.items(), key=lambda t: -t[1][0]):
        print("MIGOTANIE %s x %s: %.3f m2 %s" % (a, b, area, where))


def main():
    fix_roof_edge()
    inflate(["Okna_opaski", "Brama_rama_zolta", "Brama_rama_czarna"] + ["Schody_pozarowe_%s_noski_stopnie" % k for k in ("A1", "A2", "B", "S")])
    facade()
    paving()
    container()
    bins()
    smoking()
    barrels_tray()
    gas_corner()
    bikes()
    mailbox()

    mats = {k: bpy.data.materials["Instalacja_" + k] for k in ("grey", "yellow", "red", "blue", "white")}
    mats.update(metal=bpy.data.materials["Metal_ciemny"], zinc=bpy.data.materials["Attyka_obrobka"], brass=bpy.data.materials["Mosiadz"],
                dark=bpy.data.materials["Instalacja_czarna"], orange=bpy.data.materials["Instalacja_pomaranczowa"],
                steel=bpy.data.materials["Stal_rdza"], beton=bpy.data.materials["Beton_jasny"], blacha=bpy.data.materials["Dach_blacha"],
                zolty=bpy.data.materials["Zolty_bhp"], piasek=color_material("Plac_piasek", (0.55, 0.43, 0.26), 0.95))
    for name, tex, rgb in (("morski_rama", "container_teal.jpg", (0.62, 0.62, 0.62)),
                           ("zielony", "metal_light.jpg", (0.12, 0.55, 0.2)), ("zielony_wieko", "metal_light.jpg", (0.09, 0.4, 0.15)),
                           ("granat", "metal_light.jpg", (0.1, 0.27, 0.68)), ("granat_wieko", "metal_light.jpg", (0.07, 0.2, 0.5))):
        mats[name] = bpy.data.materials.new("Plac_" + name)
        tint_texture(mats[name], tex, rgb)

    for name, rgb in (("worki", (0.035, 0.037, 0.045)), ("worki_szare", (0.3, 0.33, 0.37)), ("worki_zolte", (0.75, 0.5, 0.05))):
        mats[name] = color_material("Plac_" + name, rgb, 0.38)

    for name, tex in (("morski", "container_teal.jpg"), ("drewno", "wood_planks.jpg"),
                      ("farba_zolta", "paint_yellow.jpg"), ("trawnik", "yard_lawn.jpg")):
        mats[name] = bpy.data.materials.new("Plac_" + name)
        set_texture(mats[name], tex)

    col = collection("Plac")
    objs = [save(m, "Plac_%s_%s" % key, mats[key[1]], col) for key, m in K.parts.items() if m.bm.faces]
    for o in objs:
        kind = o.name.split("_", 2)[2]
        if kind == "drewno":
            wood_uv(o)
        elif kind in UV_SCALE:
            rescale_uv(o, UV_SCALE[kind])
    yard_lamp(col, {"metal": mats["metal"], "bulb": bpy.data.materials["Swiatlo"], "black": bpy.data.materials["Emalia_czarna"],
                    "inner": bpy.data.materials["Emalia_biala"], "brass": mats["brass"]})
    bpy.context.view_layer.update()
    coplanar()
    print("trójkąty placu:", sum(len(p.vertices) - 2 for o in col.objects for p in o.data.polygons), "obiektów:", len(col.objects))
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("zapisano", OUT)


if __name__ == "__main__":
    main()
