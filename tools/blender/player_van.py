"""Dostawczak graczy - generator modelu z wymiennymi częściami (warsztat).

Użycie (z katalogu projektu):
    blender -b --factory-startup -P tools/blender/player_van.py -- [--preview plik.png] [--back]
Wyjście: assets/models/van/van.glb

Ten sam warsztat co auta NPC: narzędzia, sloty kolorów i styl brył są z npc_cars.py (kolory nakłada
shaders/player_van.gdshader, kolejność SLOTS wspólna).

UKŁAD jak w van.gd: x = lewo auta, y = góra, z = przód, 1 j. = Van.S (1,66 m). Wymiary ładowni, zawias
klapy i osie kół muszą się zgadzać ze stałymi w van.gd (CARGO_*, HINGE_U, AXLE_*, TRACK_U).

WĘZŁY: cab, chassis (stałe), box (goła blacha paki - tylko na nią padają okleiny), box_trim, door,
    <kategoria>_<n> - wymienne części: VanStyle pokazuje jedną z każdej kategorii,
    rim_<n>, tire_<n> - koło w środku układu, twarzą w stronę +x (kod stawia je na osiach).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "npc_cars.py"), encoding="utf-8").read()
_src = _src[:_src.rindex("\nmain()")]          # same narzędzia, bez budowania floty
__file__ = os.path.join(HERE, "npc_cars.py")
exec(compile(_src, "npc_cars.py", "exec"))

OUT_FILE = "assets/models/van/van.glb"

AXLE_F, AXLE_R, R, TRACK, TREAD = 1.01, -.61, .3, .665, .18
FLOOR, CEIL, IN_W, BACK, FRONT = .5, 1.5, .55, -1.6, .36      # ładownia
SIDE, BOX_Y0, BOX_Y1, BOX_Z0, BOX_Z1 = .74, .36, 1.62, -1.61, .44   # paka z zewnątrz
ARCH = R + .05

GROUPS = {}


class part:
    """Wszystko, co powstanie w bloku `with`, trafi do węzła `name`."""

    def __init__(self, name):
        self.name = name

    def __enter__(self):
        self.before = {o.name for o in COL.objects}

    def __exit__(self, *a):
        new = [o for o in COL.objects if o.name not in self.before and not o.hide_render]
        GROUPS.setdefault(self.name, []).extend(new)


def soft(ob, angle=40):
    """Płaskie blachy z miękkimi krawędziami (normalne ważone polem)."""
    shade(ob, angle)
    m = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    m.keep_sharp = True
    m.weight = 100
    return baked(ob)


def pair(f):
    for s in (1, -1):
        f(s)


def tube(points, r, slot, n=10):
    """Rura po łamanej: walce + kulki w załamaniach."""
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = b - a
        ob = cyl((0, 0, 0), r, d.length, "z", slot, n)
        q = to_bl((0, 0, 1)).rotation_difference(to_bl(d.normalized()))
        ob.data.transform(Matrix.Translation(to_bl((a + b) / 2)) @ q.to_matrix().to_4x4())
    for p in points[1:-1]:
        ball(p, r, slot, n)


def ball(c, r, slot, n=12, sc=(1, 1, 1)):
    k = max(n // 2, 4)
    prof = [(-r * math.cos(math.pi * i / k), max(r * math.sin(math.pi * i / k), .0004)) for i in range(k + 1)]
    ob = lathe(prof, slot, n, 60)
    ob.data.transform(Matrix.Diagonal((sc[0], sc[2], sc[1], 1)))
    return move(ob, c)


# --- Kabina i podwozie ----------------------------------------------------------------------------

def cab():
    k = Car((AXLE_R, AXLE_F), R, TREAD)
    k.b = Loft([(.45, .86), (1.24, .86), (1.5, .80), (1.6, .70)], [(.45, .2), (1.6, .22)],
               [(.45, .725), (1.15, .725), (1.6, .655)], .5, r=.075, tum=.05, tuck=.1, end_r=.075, h=.04, crown=.012)
    k.b.cut_arches([AXLE_F], ARCH)
    k.cabin([(.45, .84), (.47, 1.395), (.62, 1.43), (1.02, 1.43), (1.13, 1.38), (1.36, .85)], .705, .86,
            tum=.13, r=.085, h=.035, end_r=.045)
    k.side_windows([(.57, 1.24)], m=.075)
    k.screens(rear=False, mid=.7, m=.075, top=1.35)
    # drzwi: szczelina, klamka, próg, listwa
    b = k.b
    b.side(rect(.535, .3, .547, .9), "seam", .003)
    b.side([(1.262, .62), (1.274, .62), (1.274, .9), (1.262, .9)], "seam", .003)
    k.c.side([(1.262, .8), (1.274, .8), (1.2, 1.06), (1.188, 1.06)], "seam", .003)
    b.side(rect(.5, .70, 1.56, .722), "trim", .012, True, .4)
    pair(lambda s: rbox((s * (b.x(.63, .78) + .012), .785, .64), (.03, .026, .12), "chrome", .01))
    pair(lambda s: rbox((s * .70, .235, .57), (.12, .04, .2), "trim", .012))        # stopień
    b.side(circle(AXLE_F, .3, ARCH + .045, 24), "trim", .02, True, .45)             # poszerzenie nadkola
    b.side(rect(1.42, .60, 1.5, .635), "amber", .014, True, .4)
    # maska
    k.hood(1.33, 1.58, .47)
    b.patch(rect(-.006, 1.36, .006, 1.56), "y", .5, 2, "seam", .002)
    # lusterka na wysięgnikach
    for s in (1, -1):
        x = k.c.x(1.2, .98)
        tube([(s * (x - .02), .93, 1.2), (s * (x + .085), .95, 1.24), (s * (x + .085), 1.16, 1.24), (s * (x - .04), 1.18, 1.13)], .009, "trim", 7)
        rbox((s * (x + .085), 1.055, 1.245), (.075, .19, .05), "paint", .022)
        rbox((s * (x + .085), 1.055, 1.217), (.056, .16, .006), "chrome", .002, seg=1)
    # okrągłe lampy w chromowanych ramkach, kierunkowskazy
    for s in (1, -1):
        c = (s * .475, .585, 1.565)
        cyl(c, .118, .1, "z", "chrome", 26)
        cyl((c[0], c[1], c[2] + .045), .1, .03, "z", "seam", 24)
        cyl((c[0], c[1], c[2] + .05), .096, .035, "z", "head", 24, .09)
        ball((c[0], c[1], c[2] + .058), .078, "lens", 18, (1, 1, .42))
        rbox((s * .475, .445, 1.595), (.15, .04, .04), "amber", .014)
    # światełka obrysowe
    k.markers(1.04, (-.42, -.21, 0, .21, .42))
    # wewnętrzna strona nadkola i tył kabiny
    rbox((0, 1.1, .455), (1.2, .5, .012), "seam", 0)
    return k


def chassis():
    for s in (1, -1):
        rbox((s * .27, .3, -.12), (.07, .1, 2.95), "trim", .012, seg=1)
        rbox((s * .655, .25, -1.02), (.18, .26, .014), "rubber", .004, seg=1)          # chlapacze
        rbox((s * .655, .25, .645), (.16, .24, .014), "rubber", .004, seg=1)
        # rama pod paką, tylne lampy na słupkach
        rbox((s * .648, .69, -1.612), (.145, .36, .035), "trim", .018)
        rbox((s * .648, .79, -1.632), (.105, .1, .024), "hot", .012)
        rbox((s * .648, .685, -1.632), (.105, .08, .024), "amber", .012)
        rbox((s * .648, .585, -1.632), (.105, .08, .024), "white", .012)
        rbox((s * .57, .2, -1.6), (.2, .035, .012), "red", 0)
    for z in (-1.4, -.95, -.2, .3):
        rbox((0, .3, z), (.5, .07, .06), "trim", 0)
    for z in (AXLE_F, AXLE_R):
        cyl((0, R, z), .035, 1.16, "x", "grey", 10)
        ball((0, R - .01, z), .1, "trim", 12)
        for s in (1, -1):
            cyl((s * .4, .36, z), .05, .16, "y", "grey", 10)
    cyl((0, .28, .2), .03, 1.5, "z", "grey", 8)
    rbox((0, .28, .98), (.42, .18, .5), "trim", .05)                                    # skrzynia biegów
    rbox((0, .2, -1.6), (1.36, .1, .07), "trim", .025)                                  # tylny zderzak / stopień
    rbox((0, .305, -1.6), (.44, .1, .02), "trim", .01, seg=1)                           # pod tablicę
    # zbiornik paliwa (lewa strona) i skrzynka narzędziowa (prawa)
    cyl((.6, .285, .2), .105, .52, "z", "chrome", 20)
    for z in (.04, .36):
        cyl((.6, .285, z), .11, .03, "z", "trim", 20)
    cyl((.665, .35, .3), .03, .05, "y", "trim", 10)
    rbox((-.61, .285, .2), (.2, .19, .5), "grey", .02)
    rbox((-.712, .31, .2), (.012, .03, .1), "chrome", .004, seg=1)


# --- Paka -----------------------------------------------------------------------------------------

def box():
    cz, lz = (BOX_Z0 + BOX_Z1) / 2, BOX_Z1 - BOX_Z0
    ob = rbox((0, (BOX_Y0 + BOX_Y1) / 2, cz), (SIDE * 2, BOX_Y1 - BOX_Y0, lz), "paint", .045, seg=3)
    c = prism(rect(-IN_W, FLOOR, IN_W, CEIL), "z", -3, FRONT, "cream")
    boolean(ob, c, "DIFFERENCE")
    drop(c)
    for s in (1, -1):                       # nadkola: tylko od zewnątrz, w ładowni gładka ściana
        c = prism(circle(AXLE_R, .3, ARCH, 28), "x", s * .562, s * 1.0, "trim")
        boolean(ob, c, "DIFFERENCE")
        drop(c)
    return soft(ob)


def box_trim():
    zc, lz = (BOX_Z0 + BOX_Z1) / 2, BOX_Z1 - BOX_Z0
    for s in (1, -1):
        for z in (BOX_Z0 + .025, BOX_Z1 - .025):
            rbox((s * (SIDE - .018), .99, z), (.05, 1.27, .062), "chrome", .014, seg=2)
        rbox((s * (SIDE - .018), BOX_Y1 - .018, zc), (.05, .05, lz + .012), "chrome", .014, seg=2)
        for z0, z1 in ((BOX_Z0, AXLE_R - ARCH), (AXLE_R + ARCH, BOX_Z1)):
            rbox((s * (SIDE - .012), .378, (z0 + z1) / 2), (.04, .045, z1 - z0), "chrome", .012, seg=1)
        # łuk nadkola
        arc = [(AXLE_R + rr * math.cos(a), .3 + rr * math.sin(a)) for rr, rng in
               ((ARCH + .045, range(0, 19)), (ARCH - .004, range(18, -1, -1))) for a in [math.radians(6 + 168 * i / 18) for i in rng]]
        prism(arc, "x", s * (SIDE - .03), s * (SIDE + .022), "trim")
        for z in (-1.45, -.95, -.45, .05, .3):
            rbox((s * (SIDE + .004), BOX_Y1 - .02, z), (.012, .026, .06), "amber" if z > -1.4 else "hot", .004, seg=1)
        # listwy na pasy w środku
        for y in (.86, 1.2):
            rbox((s * (IN_W - .004), y, (BACK + FRONT) / 2), (.012, .035, 1.86), "grey", .003, seg=1)
        rbox((s * (IN_W - .003), .6, (BACK + FRONT) / 2), (.01, .18, 1.9), "wood", 0)
    for z in (BOX_Z0 + .025, BOX_Z1 - .025):
        rbox((0, BOX_Y1 - .018, z), (SIDE * 2 - .02, .05, .062), "chrome", .014)
    # deski podłogi i lampka
    n = 7
    w = IN_W * 2 / n
    for i in range(n):
        rbox((-IN_W + w * (i + .5), FLOOR - .004, (BACK + FRONT) / 2 + .02), (w - .003, .014, 1.9), "wood", .003, seg=1)
    rbox((0, CEIL - .01, -.5), (.16, .024, .5), "white", .01)


def door():
    """Klapa: zamknięta stoi pionowo, otwarta jest rampą (po wewnętrznej stronie się wchodzi)."""
    zc = -1.592
    rbox((0, 1.0, zc), (1.086, .985, .066), "paint", .014)
    for i in range(6):
        rbox((0, .60 + i * .155, zc - .035), (1.0, .02, .014), "paint_dark", .005, seg=1)
    for s in (1, -1):
        rbox((s * .5, 1.0, zc - .036), (.05, .94, .014), "chrome", .005, seg=1)
        tube([(s * .2, 1.33, zc - .035), (s * .2, 1.33, zc - .07), (s * .06, 1.33, zc - .07), (s * .06, 1.33, zc - .035)], .012, "trim", 8)
        rbox((s * .42, .53, zc - .03), (.12, .05, .04), "trim", .01)
    # strona do chodzenia: blacha z listwami antypoślizgowymi
    rbox((0, 1.0, zc + .036), (1.04, .95, .008), "grey", 0)
    for i in range(10):
        rbox((0, .57 + i * .098, zc + .042), (.94, .018, .008), "trim", .003, seg=1)


# --- Koła -----------------------------------------------------------------------------------------

RIMS = ["steel", "hubcap", "five", "multi", "dark", "cross", "bowl"]


def rim(i, style):
    if style == "bowl":                       # głęboki talerz ze środkowym kołpakiem (lowrider)
        rr, hw = R * .66, TREAD / 2
        with part("rim_%d" % i):
            lathe([(hw * .3, rr), (hw * .97, rr), (hw * .97, rr * .93), (-hw * .2, rr * .78), (-hw * .3, rr * .3), (hw * .5, rr * .2),
                   (hw * .7, .004)], "rim", 26, 45)
            for a in range(24):
                t = math.tau * a / 24
                tube([(-hw * .1, rr * .28 * math.cos(t), rr * .28 * math.sin(t)),
                      (hw * .55, rr * .86 * math.cos(t + .3), rr * .86 * math.sin(t + .3))], .0045, "chrome", 5)
            cyl((hw * .72, 0, 0), rr * .2, .04, "x", "chrome", 3)
        return
    with part("rim_%d" % i):
        ob = wheel("tmp", (0, 0, 0), R, TREAD, style, 1)
        drop_faces(ob, "rubber")
        # Warsztat maluje slot "rim" - główny metal każdego wzoru musi nim być.
        old = {"hubcap": "chrome", "cross": "chrome", "dark": "black"}.get(style)
        if old:
            for lp in ob.data.uv_layers[0].data:
                if int(lp.uv.x * N) == SLOTS.index(old):
                    lp.uv.x = (SLOTS.index("rim") + .5) / N


def tires():
    hw, rr, r = TREAD / 2, R * .66, R
    inner = [(hw * .15, rr), (-hw * .85, rr)]
    with part("tire_0"):
        lathe(inner[1:] + [(-hw, r * .8), (-hw * .85, r * .96), (-hw * .5, r), (hw * .5, r), (hw * .85, r * .96), (hw, r * .8), (hw * .9, rr), inner[0]],
              "rubber", 26, 50)
        for x in (-.4, 0, .4):
            lathe([(hw * (x - .06), r + .0006), (hw * (x + .06), r + .0006)], "seam", 26, ring=False)
    with part("tire_1"):                       # sportowe: szerokie, płaskie, czerwony pasek
        w = hw * 1.12
        lathe([(-w * .85, rr), (-w, r * .82), (-w * .96, r * .975), (-w * .8, r), (w * .8, r), (w * .96, r * .975), (w, r * .82), (w * .9, rr), inner[0]],
              "rubber", 30, 50)
        lathe([(w * .985, r * .86), (w * 1.012, r * .85), (w * 1.012, r * .82), (w * .985, r * .81)], "red", 30, ring=True)
    with part("tire_2"):                       # terenowe: klocki bieżnika
        lathe(inner[1:] + [(-hw, r * .8), (-hw * .9, r * .93), (hw * .9, r * .93), (hw, r * .8), (hw * .9, rr), inner[0]], "rubber", 24, 50)
        for i in range(18):
            for x, off in ((-.62, 0), (.62, .5), (0, .25)):
                a = 360 * (i + off) / 18
                b = rbox((0, 0, 0), (hw * (.62 if x else .42), r * .085, r * .2), "rubber", .006, seg=1)
                b.data.transform(Matrix.Translation(to_bl((hw * x, r * .955, 0))))
                b.data.transform(Matrix.Rotation(math.radians(a), 4, "X"))
    with part("tire_3"):                       # białe boki
        lathe(inner[1:] + [(-hw, r * .8), (-hw * .85, r * .96), (-hw * .5, r), (hw * .5, r), (hw * .85, r * .96), (hw, r * .8), (hw * .9, rr), inner[0]],
              "rubber", 26, 50)
        lathe([(hw * .92, r * .90), (hw * 1.03, r * .88), (hw * 1.03, r * .73), (hw * .93, r * .70)], "white", 30, 60, ring=True)


# --- Części wymienne ------------------------------------------------------------------------------

def couch(c, k, slot="interior", ry=0):
    """Kanapa - znak firmowy."""
    obs0 = {o.name for o in COL.objects}
    rbox((0, .13, 0), (.8, .14, .36), slot, .035)
    rbox((0, .3, -.15), (.8, .32, .12), slot, .05)
    for s in (1, -1):
        rbox((s * .41, .2, .0), (.13, .28, .38), slot, .055)
        rbox((s * .18, .225, .03), (.34, .09, .3), slot, .035)
        for z in (.13, -.13):
            cyl((s * .38, .03, z), .022, .07, "y", "black", 8)
    rbox((-.16, .33, -.05), (.2, .18, .07), "tape", .035, (-14, 0, 10))
    for o in [o for o in COL.objects if o.name not in obs0]:
        o.data.transform(Matrix.Translation(to_bl(c)) @ Matrix.Rotation(math.radians(ry), 4, "Z") @ Matrix.Scale(k, 4))


def bumpers_front(k):
    z = k.b.z1
    with part("bumper_0"):
        k.front(rect(-1, .12, 1, .36), "trim", .034, True, .3, False)
        rbox((0, .25, z + .045), (.46, .11, .03), "trim", .012)
    with part("bumper_1"):                      # chrom z kłami
        k.front(rect(-1, .15, 1, .36), "chrome", .045, True, .3, False)
        for s in (1, -1):
            rbox((s * .33, .28, z + .055), (.07, .24, .07), "chrome", .03)
            cyl((s * .56, .26, z + .02), .045, .1, "z", "lens", 14)
    with part("bumper_2"):                      # orurowanie z halogenami
        k.front(rect(-1, .12, 1, .34), "trim", .034, True, .3, False)
        zz = z + .12
        tube([(-.6, .3, z - .02), (-.6, .3, zz), (-.56, .72, zz), (.56, .72, zz), (.6, .3, zz), (.6, .3, z - .02)], .028, "chrome", 12)
        tube([(-.58, .5, zz), (.58, .5, zz)], .02, "chrome", 10)
        for x in (.2, -.2):
            tube([(x, .22, z), (x, .3, zz), (x, .72, zz)], .02, "chrome", 10)
        for x in (-.31, 0, .31):
            cyl((x, .8, zz), .068, .06, "z", "trim", 18)
            cyl((x, .8, zz + .025), .056, .02, "z", "lens", 16)
    with part("bumper_3"):                      # taran: klin w pasy ostrzegawcze
        k.front(rect(-1, .12, 1, .34), "trim", .034, True, .3, False)
        y0, y1, z0, zt = .1, .5, z + .02, z + .27
        prism([(z0, y0), (zt, y0), (zt - .04, y0 + .05), (z0 + .06, y1), (z0, y1)], "x", -.72, .72, "yellow")
        n = 7
        for i in range(n):
            x = -.72 + 1.44 * (i + .25) / n
            v = [(x, y0 + .055, zt - .036), (x + .1, y0 + .055, zt - .036), (x + .2, y1 - .005, z0 + .066), (x + .1, y1 - .005, z0 + .066)]
            v = [(min(p[0], .718), p[1], p[2]) for p in v]
            mk("stripe", v + [(p[0], p[1] - .004, p[2] - .01) for p in v],
               [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], "black")
        for i in range(9):
            x = -.64 + 1.28 * i / 8
            lathe([(0, .028), (.09, .002)], "chrome", 8).data.transform(
                Matrix.Translation(to_bl((x, y0 + .03, zt - .02))) @ Matrix.Rotation(-math.pi / 2, 4, "Z"))
        for s in (1, -1):
            tube([(s * .4, .4, z0 + .06), (s * .4, .62, z0 - .05)], .022, "trim", 8)


def grilles(k):
    z = k.b.z1
    x, y0, y1 = .325, .42, .70
    with part("grille_0"):
        k.grille(x, y0, y1, 5, "chrome")
        k.front(circle(0, .665, .04, 16), "chrome", .03, True, .2, False)
    with part("grille_1"):                      # szczerzy zęby
        k.front(rect(-x, y0, x, y1), "black", .01, False, .3, False)
        n = 6
        for i in range(n):
            a, b2 = -x + 2 * x * i / n, -x + 2 * x * (i + 1) / n
            k.front([(a + .006, y1 - .01), ((a + b2) / 2, y1 - .135), (b2 - .006, y1 - .01)], "white", .024, True, .2, False)
            k.front([(a + .006, y0 + .01), ((a + b2) / 2, y0 + .115), (b2 - .006, y0 + .01)], "white", .024, True, .2, False)
        k.front(rect(-x - .012, y1 - .01, x + .012, y1 + .012), "red", .028, True, .2, False)
        k.front(rect(-x - .012, y0 - .012, x + .012, y0 + .01), "red", .028, True, .2, False)
    with part("grille_2"):                      # sportowa siatka
        k.front(rect(-x, y0, x, y1), "black", .01, False, .3, False)
        for i in range(9):
            t = -x + 2 * x * (i + .5) / 9
            k.front(rect(t - .005, y0, t + .005, y1), "grey", .016, True, .2, False)
        for i in range(5):
            t = y0 + (y1 - y0) * (i + .5) / 5
            k.front(rect(-x, t - .005, x, t + .005), "grey", .016, True, .2, False)
        k.front(rect(-x, y0 + .06, x, y0 + .08), "red", .026, True, .2, False)
    with part("grille_3"):                      # złote pionowe zęby
        k.front(rect(-x, y0, x, y1), "black", .01, False, .3, False)
        for i in range(9):
            t = -x + 2 * x * (i + .5) / 9
            k.front(rect(t - .02, y0 + .012, t + .02, y1 - .012), "mustard", .034, True, .2, False)
        for y in (y0, y1):
            k.front(rect(-x - .014, y - .014, x + .014, y + .014), "mustard", .038, True, .2, False)


def roofs(k):
    y = 1.44
    with part("roof_1"):                        # owiewka
        v = [(-.6, y - .03, 1.06), (.6, y - .03, 1.06), (-.66, 1.66, .5), (.66, 1.66, .5), (-.64, y - .04, .5), (.64, y - .04, .5)]
        ob = mk("fair", v, [(0, 1, 3, 2), (2, 3, 5, 4), (0, 2, 4), (1, 5, 3), (0, 4, 5, 1)], "paint")
        m = ob.modifiers.new("bv", "BEVEL")
        m.width, m.segments, m.limit_method = .05, 3, "NONE"
        baked(ob)
        paint_uv(ob.data, "paint")
        soft(ob, 50)
    with part("roof_2"):                        # rampa z halogenami
        tube([(-.56, y - .04, .92), (-.52, y + .1, .92), (.52, y + .1, .92), (.56, y - .04, .92)], .02, "trim", 10)
        for i in range(5):
            x = -.4 + .2 * i
            cyl((x, y + .11, .955), .078, .07, "z", "trim", 18)
            cyl((x, y + .11, .985), .066, .024, "z", "lens", 18)
    with part("roof_3"):                        # koguty (pomoc drogowa... powiedzmy)
        rbox((0, y + .015, .8), (.84, .03, .17), "trim", .012)
        for x in (.27, -.27):
            cyl((x, y + .085, .8), .075, .12, "y", "orange", 20, .062)
        rbox((0, y + .065, .8), (.24, .08, .14), "white", .02)
    with part("roof_4"):                        # kanapa na dachu
        couch((0, y - .015, .76), 1.12)
        for x in (.3, -.3):
            tube([(x, y - .02, .99), (x, y + .27, .93), (x, y + .53, .62), (x, y - .02, .52)], .011, "yellow", 6)
    with part("roof_5"):                        # kaczka
        ball((0, y + .13, .74), .19, "yellow", 22, (1, .78, 1.25))
        ball((0, y + .33, .88), .135, "yellow", 20)
        ball((0, y + .20, .5), .07, "yellow", 14, (1, .8, 1.2))
        rbox((0, y + .305, 1.02), (.13, .045, .1), "orange", .02)
        pair(lambda s: ball((s * .062, y + .37, .985), .024, "black", 10))
        pair(lambda s: ball((s * .17, y + .15, .72), .09, "yellow", 14, (.4, .8, 1.4)))


def exhausts():
    with part("exhaust_0"):
        tube([(-.3, .22, .5), (-.3, .2, -1.1), (-.42, .17, -1.58)], .028, "rust", 9)
        rbox((-.3, .21, -.2), (.17, .11, .42), "grey", .04)
        cyl((-.42, .168, -1.6), .021, .006, "z", "black", 9)
    with part("exhaust_1"):                     # boczne chromowane rury
        for s in (1, -1):
            for i in range(2):
                yy = .2 + i * .075
                tube([(s * .5, yy, .62), (s * .76, yy, .52), (s * .76, yy, -.18), (s * .82, yy, -.26)], .03, "chrome", 12)
    with part("exhaust_2"):                     # kominy
        for s in (1, -1):
            tube([(s * .5, .28, .62), (s * .775, .3, .5), (s * .775, 1.78, .5), (s * .80, 1.86, .44)], .038, "chrome", 14)
            cyl((s * .775, .95, .5), .056, .6, "y", "grey", 14)
            for i in range(5):
                cyl((s * .775, .72 + i * .115, .5), .06, .02, "y", "trim", 14)
    with part("exhaust_3"):                     # dysza odrzutowa
        for s in (1, -1):
            lathe_z = lathe([(0, .1), (.05, .115), (.24, .1), (.36, .072), (.36, .055), (.2, .07), (.1, .02)], "chrome", 20, 50)
            lathe_z.data.transform(Matrix.Translation(to_bl((s * .5, .2, -1.36))) @ Matrix.Rotation(math.pi / 2, 4, "Z"))
            cyl((s * .5, .2, -1.58), .055, .02, "z", "hot", 16)


def misc(k):
    with part("nitro_1"):
        nitro_bottles(1)
    with part("nitro_2"):
        nitro_bottles(2)
    with part("nitro_3"):
        nitro_bottles(3)
    with part("skirt_1"):                       # progi
        for s in (1, -1):
            rbox((s * .728, .245, .2), (.045, .2, .82), "paint", .02)
            rbox((s * .755, .16, .2), (.05, .03, .84), "trim", .01)
            rbox((s * .728, .28, -1.28), (.045, .16, .6), "paint", .02)
    with part("skirt_2"):                       # bojowe, z nitami
        for s in (1, -1):
            for a, b2 in ((-.2, .62), (-1.58, -1.0)):
                rbox((s * .735, .27, (a + b2) / 2), (.03, .24, b2 - a), "rust", .008, seg=1)
                n = 6 if b2 > 0 else 4
                for i in range(n):
                    for y in (.18, .36):
                        ball((s * .752, y, a + (b2 - a) * (i + .5) / n), .013, "chrome", 8)
    with part("spoiler_1"):                     # skrzydło
        for s in (1, -1):
            rbox((s * .5, 1.75, -1.42), (.03, .28, .12), "trim", .01, (-10, 0, 0))
            rbox((s * .76, 1.9, -1.5), (.03, .2, .36), "paint", .012)
        rbox((0, 1.9, -1.5), (1.5, .035, .3), "paint", .016, (10, 0, 0))
        rbox((0, 1.955, -1.63), (1.5, .025, .1), "red", .01, (24, 0, 0))
    with part("spoiler_2"):                     # lotka
        rbox((0, 1.665, -1.6), (1.36, .06, .2), "paint", .025, (12, 0, 0))
        rbox((0, 1.655, -1.705), (.4, .03, .02), "hot", .006, seg=1)
    # ozdoby
    b = k.b
    with part("bling_1"):                       # rzęsy
        for s in (1, -1):
            for i in range(6):
                a = math.radians(28 + 124 * i / 5)
                dx, dy = math.cos(a), math.sin(a)
                p = [(s * .475 + dx * r, .585 + dy * r + up, 1.6 + z) for r, up, z in ((.108, 0, 0), (.15, .004, .045), (.19, .022, .075))]
                tube(p, .0085, "black", 6)
    with part("bling_2"):                       # rogi
        z0, y0 = 1.44, b.y1(1.44)
        rbox((0, y0 + .02, z0), (.2, .06, .08), "interior", .025)
        for s in (1, -1):
            pts = [(s * .08, y0 + .03, z0), (s * .28, y0 + .05, z0 + .02), (s * .44, y0 + .12, z0 + .04), (s * .5, y0 + .26, z0 + .05)]
            for i, (p, q) in enumerate(zip(pts, pts[1:])):
                tube([p, q], (.036, .03, .02)[i], "cream", 10)
                ball(q, (.03, .02, .012)[i], "cream", 10)
    with part("bling_3"):                       # złota kanapa na masce
        cyl((0, b.y1(1.46) + .012, 1.46), .06, .03, "y", "chrome", 16)
        couch((0, b.y1(1.46) + .02, 1.46), .27, "mustard")
    with part("bling_4"):                       # klejnoty na haku
        rbox((0, .13, -1.62), (.05, .04, .12), "trim", .01)
        tube([(0, .12, -1.665), (0, .06, -1.665)], .007, "chrome", 6)
        pair(lambda s: ball((s * .032, .03 - .008 * (s > 0), -1.665), .042, "chrome", 16, (.9, 1.25, .95)))
    with part("bling_5"):                       # wlot powietrza przez maskę
        y0 = b.y1(1.44)
        rbox((0, y0 + .045, 1.42), (.26, .11, .2), "chrome", .03)
        for i in range(3):
            cyl((-.075 + .075 * i, y0 + .13, 1.42), .034, .08, "y", "chrome", 14, .042)
            cyl((-.075 + .075 * i, y0 + .172, 1.42), .034, .006, "y", "red", 14)
    # wyposażenie ładowni
    zc = (BACK + FRONT) / 2 + .03
    with part("cargo_1"):
        rbox((0, FLOOR + .006, zc), (1.06, .008, 1.84), "rubber", 0)
        for i in range(17):
            rbox((0, FLOOR + .012, zc - .88 + i * .11), (1.0, .006, .02), "trim", 0)
    with part("cargo_2"):
        for s in (1, -1):
            for i, z in enumerate((-1.2, -.62, -.04)):
                rbox((s * (IN_W - .012), 1.03, z), (.012, .4, .045), ("yellow", "orange", "yellow")[i], .003, seg=1)
                rbox((s * (IN_W - .018), 1.0, z), (.024, .07, .06), "chrome", .006, seg=1)
            rbox((s * (IN_W - .016), .72, .12), (.03, .36, .36), "blue", .012)
            rbox((s * (IN_W - .02), .72, -.36), (.034, .36, .36), "red", .012)
        rbox((0, .75, FRONT - .02), (.9, .46, .035), "blue", .014)
        for x in (-.3, 0, .3):
            rbox((x, .75, FRONT - .04), (.012, .44, .01), "cream", 0)
    with part("neon_1"):
        for s in (1, -1):
            cyl((s * .6, .15, .2), .014, .8, "z", "beacon_blue", 8)
            cyl((s * .6, .15, -1.25), .014, .5, "z", "beacon_blue", 8)
        cyl((0, .13, 1.45), .014, 1.0, "x", "beacon_blue", 8)
        cyl((0, .13, -1.5), .014, 1.0, "x", "beacon_blue", 8)


def nitro_bottles(n):
    """Butle na ramie za kabiną, po prawej stronie (zamiast skrzynki widać je na wierzchu)."""
    for i in range(n):
        y, x = .46 + .145 * i, -.8
        z = .16
        cyl((x, y, z), .062, .4, "z", "blue", 18)
        ball((x, y, z + .2), .062, "blue", 16, (1, 1, .7))
        ball((x, y, z - .2), .062, "blue", 16, (1, 1, .7))
        cyl((x, y, z + .27), .018, .07, "z", "chrome", 10)
        cyl((x, y, z + .31), .032, .02, "z", "red", 10)
        for zz in (z - .1, z + .1):
            cyl((x, y, zz), .066, .025, "z", "chrome", 18)
        text("GO", (x - .0635, y, z), .1, "white", "-x", max_h=.05)
    rbox((-.755, .46 + .145 * (n - 1) / 2, .16), (.03, .14 * n + .02, .3), "trim", .008, seg=1)


# --- Składanie ------------------------------------------------------------------------------------

def build():
    global COL
    bpy.ops.wm.read_factory_settings(use_empty=True)
    COL = bpy.data.collections.new("van")
    bpy.context.scene.collection.children.link(COL)
    with part("cab"):
        k = cab()
    bumpers_front(k)
    grilles(k)
    roofs(k)
    misc(k)
    k.b.finish()
    k.c.finish()
    with part("chassis"):
        chassis()
    with part("box"):
        box()
    with part("box_trim"):
        box_trim()
    with part("door"):
        door()
    exhausts()
    for i, s in enumerate(RIMS):
        rim(i, s)
    tires()
    obs = {}
    total = 0
    for name, items in GROUPS.items():
        items = [o for o in items if o.data.polygons]
        obs[name] = join(items, name)
        obs[name].data.calc_loop_triangles()
        total += len(obs[name].data.loop_triangles)
        print("CZĘŚĆ %-12s %6d trójk." % (name, len(obs[name].data.loop_triangles)))
    print("RAZEM %d" % total)
    return obs


def show(obs, picks, dx, turn=0.0):
    """Kopie części do podglądu: picks = {kategoria: numer}."""
    names = ["cab", "chassis", "box", "box_trim", "door"] + ["%s_%d" % kv for kv in picks.items() if kv[0] not in ("rim", "tire")]
    out = []
    for n in names:
        if n in obs:
            o = obs[n].copy()
            o.data = obs[n].data.copy()
            COL.objects.link(o)
            out.append(o)
    for n in ("rim_%d" % picks.get("rim", 0), "tire_%d" % picks.get("tire", 0)):
        for z in (AXLE_F, AXLE_R):
            for s in (1, -1):
                o = obs[n].copy()
                o.data = obs[n].data.copy()
                COL.objects.link(o)
                o.matrix_world = Matrix.Translation(to_bl((s * TRACK, R, z))) @ (Matrix.Rotation(math.pi, 4, "Z") if s < 0 else Matrix.Identity(4))
                out.append(o)
    return out


def run():
    obs = build()
    os.makedirs(os.path.dirname(OUT_FILE), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs.values():
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT_FILE, use_selection=True, export_materials="NONE", export_yup=True,
                              export_apply=False, export_animations=False)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in args:
        sets = [dict(bumper=0, grille=0, exhaust=0),
                dict(bumper=2, grille=1, roof=4, exhaust=2, rim=4, tire=2, skirt=2, bling=1, nitro=2),
                dict(bumper=1, grille=3, roof=1, exhaust=1, rim=6, tire=3, skirt=1, spoiler=1, bling=3),
                dict(bumper=3, grille=2, roof=5, exhaust=3, rim=2, tire=1, spoiler=2, bling=2)]
        groups = [show(obs, s, i) for i, s in enumerate(sets)]
        for o in obs.values():
            o.hide_render = True
        preview(args[args.index("--preview") + 1], groups)


run()
