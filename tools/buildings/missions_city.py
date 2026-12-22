"""Budynki ze zleceń w śródmieściu (PLAN_ZLECEN.md). Uruchamiane przez missions.py - tam opis i wspólne klocki."""
import math
import random

import numpy as np

import fittings as F
from geo import Facade, V
from missions import OUT, RES, SCN, R4, hood, kitchen, leaf_base, lever, mirror, curtain_rod, panels, thresholds, toilet
from walkin import T, Walk


def padded(f, w, h, slot, no=None):
    """Drzwi obite skórą na gwoździki, z wizjerem i numerem - jak w każdej starej klatce."""
    g = f.g
    F.rb(f, -w / 2 + .012, w / 2 - .012, .02, h - .02, 0, .016, slot, .010)
    nx, ny = 4, 9
    pw, ph = (w - .14) / nx, (h - .16) / ny
    for j in range(ny):
        for i in range(nx):
            u, v = -w / 2 + .07 + pw * i, .08 + ph * j
            F.rb(f, u + .003, u + pw - .003, v + .003, v + ph - .003, .012, .034, slot, .020)
    for j in range(ny + 1):
        for i in range(nx + 1):
            F.lathe(g, f.P(-w / 2 + .07 + pw * i, .08 + ph * j, .014), f.n, [(.013, 0), (.010, .008), (0, .012)], "@zloto", 8)
    F.lathe(g, f.P(0, 1.50, .02), f.n, [(.020, 0), (.020, .018), (.011, .022), (0, .018)], "@zloto", 14)
    if no is not None:
        g.decal_on(f, 0, 1.58, .24, .24, no, 0, .042, "klatka")


def leaves():
    g, a, b = leaf_base("drzwi_mieszkanie")
    w, h = 1.0, 2.1
    g.box(-.02, .02, 0, h, -w / 2, w / 2, "@drewno_mahon")
    for f, no in ((a, None), (b, 10)):
        s = f.u[2]
        padded(f, w, h, "@sk_bordo", no)
        f.o = f.o + f.n * .014
        lever(f, s * (w / 2 - .035), 1.02, -s, "@zloto")
        F.lathe(g, f.P(s * (w / 2 - .05), 1.30, 0), f.n, [(.026, 0), (.024, .012), (.012, .016), (0, .016)], "@zloto", 16)
    g.write(f"{OUT}/drzwi_mieszkanie.glb")
    g, a, b = leaf_base("drzwi_kamienica")          # ciężka brama wejściowa z kratą
    w, h = 1.3, 2.35
    sl = "@drewno_ciemne"
    g.box(-.026, .026, 0, h, -w / 2, w / 2, sl)
    for f in (a, b):
        f.o = f.o + f.n * .006
        s = f.u[2]
        panels(f, w, h, [(.24, .92)], sl)
        F.rb(f, -w / 2 + .10, w / 2 - .10, 1.06, 2.24, 0, .020, sl, .010)
        f.quad(-w / 2 + .17, w / 2 - .17, 1.13, 2.17, .021, "glass_block", "d")
        for i in range(7):                          # krata z kółkami
            u = -.42 + i * .14
            f.box(u - .008, u + .008, 1.13, 2.17, .026, .042, "@zeliwo", "d")
        for v in (1.30, 2.00):
            f.box(-w / 2 + .17, w / 2 - .17, v - .008, v + .008, .024, .046, "@zeliwo", "d")
            for i in range(6):
                F.sweep(g, [f.P(-.35 + i * .14 + .045 * math.cos(t), v + .053 + .045 * math.sin(t), .034) for t in (math.tau * k / 10 for k in range(11))], .006, "@zeliwo", 6)
        f.box(-w / 2 + .05, w / 2 - .05, .03, .20, 0, .004, "@zloto", "d")
        q = s * (w / 2 - .075)
        F.rb(f, q - .035, q + .035, .88, 1.28, 0, .010, "@zloto", .008)
        for v in (.95, 1.21):
            F.lathe(g, f.P(q, v, .01), f.n, [(.012, 0), (.012, .05)], "@zloto", 10)
        F.sweep(g, [f.P(q, .92, .062), f.P(q, 1.24, .062)], .016, "@zloto", 12)
    g.write(f"{OUT}/drzwi_kamienica.glb")


def run(g, x0, x1, za, zb, ya, yb, n, inner, tread="@lastryko", rail=True, closed=False):
    """Bieg schodów wzdłuż Z w dowolną stronę, z sufitem od spodu, policzkiem i żelazną balustradą.
    inner = "x0" / "x1": strona duszy klatki."""
    s = 1 if zb > za else -1
    d, r = (zb - za) / n, (yb - ya) / n
    xi, side = (x0, -1) if inner == "x0" else (x1, 1)
    k = (yb - ya) / (zb - za)
    sof = lambda z: ya + k * (z - za) - .17
    for i in range(n):
        z0, z1, top = za + i * d, za + (i + 1) * d, ya + (i + 1) * r
        lo, hi = sorted((z0 - s * .025, z1))
        g.soft_hexa([[[V(a, b, e) for e in (lo, hi)] for b in (top - .035, top)] for a in (x0, x1)], tread, b=.009)
        g.poly([V(x0, top - r, z0), V(x1, top - r, z0), V(x1, top - .035, z0), V(x0, top - .035, z0)], "@listwa_biala", V(0, 0, -s))
        b0, b1 = (ya, ya) if closed else (sof(z0), sof(z1))
        g.poly([V(xi, b0, z0), V(xi, b1, z1), V(xi, top - .035, z1), V(xi, top - .035, z0)], "@lamperia" if closed else "@listwa_biala", V(side, 0, 0))
        g.box(*sorted((xi - side * .10, xi - side * .02)), top, top + .004, min(z0, z1) + .02, max(z0, z1) - .02, "@lamperia_pas", "b", skip=("y0",))
    if not closed:
        g.poly([V(x0, sof(za), za), V(x1, sof(za), za), V(x1, sof(zb), zb), V(x0, sof(zb), zb)], "@sufit", V(0, -1, 0))
    dz, dy = zb - za, yb - ya
    ln, a = math.hypot(dz, dy), math.atan2(dy, abs(dz)) * s
    up = V(0, math.cos(a), -math.sin(a))
    c = V((x0 + x1) / 2, (ya + yb) / 2, (za + zb) / 2 - d / 2)
    g.ramps.append(("Schody", c - up * .1, (x1 - x0, .2, ln), a, 0.0))
    g.boxes.append(("SchodyGora", x0, x1, yb - .2, yb, *sorted((zb - d * .5, zb + s * .02))))
    if closed:
        for i in range(6):
            h = k * (dz * i / 6) - .22
            if h > .1:
                g.boxes.append(("PodSchodami", x0, x1, ya, ya + h, *sorted((za + dz * i / 6, za + dz * (i + 1) / 6))))
    if rail:
        x = xi - side * .06
        hand = lambda z: ya + r + k * (z - za) + .90
        F.sweep(g, [V(x, hand(za) , za), V(x, hand(zb), zb)], .030, "@drewno_ciemne", 12)
        F.sweep(g, [V(x, hand(za) - .06, za), V(x, hand(zb) - .06, zb)], .010, "@zeliwo", 6)
        for i in range(n):
            for q in (.25, .75):
                z = za + (i + q) * d
                b = ya + (i + 1) * r
                g.box(x - .008, x + .008, b, hand(z) - .055, z - .008, z + .008, "@zeliwo")
                m = b + .45
                if q < .5:
                    g.box(x - .015, x + .015, m - .03, m + .03, z - .015, z + .015, "@zeliwo")
                else:
                    for e in (-1, 1):
                        F.sweep(g, [V(x, m + e * .10, z), V(x, m + e * .16, z + .035), V(x, m + e * .215, z + .012), V(x, m + e * .18, z - .012)], .005, "@zeliwo", 5)
        g.ramps.append(("Porecz", V(x, (hand(za) + hand(zb)) / 2 - .43, (za + zb) / 2), (.05, .82 * math.cos(a), ln), a, 0.0))


def post(g, x, z, y, h=1.08):
    F.lathe(g, (x, y, z), (0, 1, 0), [(.040, 0), (.040, .05), (.022, .07), (.022, h - .12), (.034, h - .10), (.034, h - .06), (.020, h - .04)], "@zeliwo", 12)
    F.lathe(g, (x, y + h - .04, z), (0, 1, 0), [(.020, 0), (.046, .03), (.050, .055), (.036, .085), (0, .098)], "@drewno_ciemne", 16)


def iron(g, a, b, y, h=1.0):
    """Prosty odcinek żelaznej balustrady, z kolizją."""
    A, B = V(a[0], y, a[1]), V(b[0], y, b[1])
    n = max(2, int(np.linalg.norm(B - A) / .14))
    F.sweep(g, [A + V(0, h, 0), B + V(0, h, 0)], .030, "@drewno_ciemne", 12)
    for v in (h - .06, .08):
        F.sweep(g, [A + V(0, v, 0), B + V(0, v, 0)], .010, "@zeliwo", 6)
    for i in range(1, n):
        p = A + (B - A) * i / n
        g.box(p[0] - .008, p[0] + .008, y + .08, y + h - .05, p[2] - .008, p[2] + .008, "@zeliwo")
        g.box(p[0] - .015, p[0] + .015, y + .42, y + .48, p[2] - .015, p[2] + .015, "@zeliwo")
    x0, x1 = sorted((a[0], b[0])); z0, z1 = sorted((a[1], b[1]))
    g.boxes.append(("Balustrada", x0 - .03, x1 + .03, y, y + h, z0 - .03, z1 + .03))


def neighbour(g, c, side, z, y, kind, seed):
    """Zamknięte drzwi sąsiada: ościeżnica, skrzydło, dzwonek, wycieraczka, licznik i drobiazgi."""
    r = random.Random(seed)
    f = Facade(g, V(c, y, z), V(side, 0, 0), 1, 0, 3, "@stolarka_biala")
    w, h = 1.0, 2.1
    fr = "@drewno_mahon" if kind else "@stolarka_biala"
    for a, b, v0, v1 in ((-w / 2 - .10, -w / 2, 0, h + .10), (w / 2, w / 2 + .10, 0, h + .10), (-w / 2, w / 2, h, h + .10)):
        F.rb(f, a, b, v0, v1, 0, .045, fr, .008)
    if kind == 0:
        padded(f, w, h, ("@sk_braz", "@sk_czarna", "@sk_bordo")[seed % 3])
    else:
        F.rb(f, -w / 2, w / 2, .01, h, 0, .022, "@drewno_ciemne" if kind == 1 else "@stolarka_biala", .004)
        q = Facade(g, f.P(0, 0, .022), f.n, 1, 0, 3, "@stolarka_biala")
        panels(q, w, h, [(.16, .84), (1.08, 1.94)], "@drewno_ciemne" if kind == 1 else "@stolarka_biala")
        F.lathe(g, f.P(0, 1.50, .022), f.n, [(.020, 0), (.020, .016), (.011, .020), (0, .016)], "@zloto", 14)
    e = 1 if seed % 2 else -1
    lever(Facade(g, f.P(0, 0, .034), f.n, 1, 0, 3, fr), e * (w / 2 - .055), 1.02, -e, "@zloto")
    F.rb(f, e * .68 - .035, e * .68 + .035, 1.24, 1.34, 0, .022, "@bl_biala", .008)                  # dzwonek
    F.lathe(g, f.P(e * .68, 1.29, .022), f.n, [(.014, 0), (.012, .007), (0, .009)], "@bl_czerwona" if seed % 3 == 0 else "@czarny", 12)
    col = ("@tk_bordo", "@tk_zielen", "@tk_musztarda", "@tk_granat")[seed % 4]                       # wycieraczka
    p = f.P(0, 0, .42)
    g.soft_hexa([[[V(p[0] + a, y + b, p[2] + d) for d in (-.36, .36)] for b in (0, .016)] for a in (-.21, .21)], col, b=.005)
    for d in (-.31, .31):
        g.box(p[0] - .18, p[0] + .18, y + .016, y + .018, p[2] + d - .012, p[2] + d + .012, "@tk_krem", "b", skip=("y0",))
    if seed % 3 == 1:                                                                                # kapcie przed drzwiami
        for d in (-.08, .08):
            o = f.P(-e * .70 + d, 0, .20)
            g.soft_hexa([[[V(o[0] + a * .13, y + b, o[2] + q_) for q_ in (-.045, .045)] for b in (0, .022)] for a in (-1, 1)], "@guma", b=.008)
            F.lathe(g, (o[0] + side * .05, y + .018, o[2]), (0, 1, 0), [(.050, 0), (.046, .035), (.026, .055), (0, .06)], ("@tk_roz", "@tk_granat")[r.randrange(2)], 14)


def czwarte():
    """Kamienica w pierzei: trzy sklepy, wąska klatka z duszą i mieszkanie na czwartym piętrze. Windy brak."""
    g = Walk("czwarte")
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    Y = [.15, 3.45, 6.45, 9.45, 12.45]
    ct, H = 15.30, 15.70
    zc = (z0 + z1) / 2
    m = g.mass(x0, x1, z0, z1, 0, H + .55, "plaster")
    n, s = m.n, m.s
    for f in (n, s, m.e, m.w):
        f.zone(0, "stone"); f.zone(3.30, "plaster")
    sx = 2.86                                           # oś klatki
    # parter: sklepy i brama
    n.shop(-8.55, -4.75, 2.55, 0, "frame_dark", awning=True, sign=True, sh=.5)         # u = -x: prawa strona
    n.shop(-1.10, 3.75, 2.55, .5, "frame_brown", awning=False, sign=True, sh=.5)
    n.shop(4.05, 8.60, 2.55, 1, "door", awning=True, sign=True, sh=.5)
    n.door(-sx, 1.3, 2.35, Y[0], light=.35, fr="frame_dark", rev="stone", sur="trim", leaf="drzwi_kamienica", hinge=1, name="Brama")
    g.decal_on(n, -sx - 1.12, 2.05, .46, .46, 11, 0, .012, "klatka")
    for a, b, v0, v1, d in ((-sx - 1.02, -sx - .84, .0, 2.95, .10), (-sx + .84, -sx + 1.02, .0, 2.95, .10)):
        n.box(a, b, v0, v1, 0, d, "trim", back=True)
    n.box(-sx - 1.10, -sx + 1.10, 3.02, 3.16, 0, .30, "trim", back=True)
    n.band(3.28, .22, .16)
    # okna: na 1-3 piętrze nieprawdziwe (tam nie wejdziemy), na 4 i na klatce prawdziwe
    X = [-7.05, -4.60, -2.05, .12, sx, 5.35, 7.45]
    fake = lambda f, *a, **k: Facade.win(f, *a, **k)
    r = random.Random(5)
    for lv in range(1, 5):
        y = Y[lv]
        for i, x in enumerate(X):
            real = i == 4 or (lv == 4 and x < 1.5)
            k = dict(fr="frame_white", ny=[.66], sur="trim", lint=("tri" if lv == 1 else "corn") if lv < 4 and i != 4 else None)
            h = 1.65 if i != 4 else 1.45
            v = y + .85 if i != 4 else y + .95
            if real:
                k.pop("lint")
                n.win(-x, v, 1.10 if i != 4 else 1.0, h, extra="box" if lv == 4 and i in (0, 2) else None, **k)
            elif i in (1, 5) and lv < 4:
                n.balcony(-x, y + .10, 1.9, .85, "bars", "stone", brackets=True, junk=(lv + i) % 2 == 0)
            else:
                fake(n, -x, v, 1.10, h, extra=r.choice([None, None, "box"]), **k)
        if lv > 1:
            n.band(y - .02, .10, .06, ext=False)
    for f, sg in ((n, 1),):
        f.pilasters([-8.72, 8.72], 3.5, H - .1, .40, .08)
        f.pilasters([-sx - 1.02, -sx + 1.02], 3.5, H - .1, .26, .06)
    for f in (n, m.e, m.w):
        f.band(H - .08, .14, .2); f.band(H + .06, .18, .42)
    n.dentils(H - .22)
    # podwórko
    for lv in range(1, 5):
        y = Y[lv]
        for x, w, h, v in ((-7.30, 1.15, 1.5, .85), (-5.00, 1.15, 1.5, .85), (-2.46, .8, .9, 1.45), (.12, 1.15, 1.45, .95), (6.6, 1.15, 1.5, .85)):
            if lv == 4 and x < 1.5:
                s.win(x, y + v, w, h, ny=[.66], sur=None)
            else:
                fake(s, x, y + v, w, h, ny=[.66])
        if lv > 1 or True:
            ym = (Y[lv - 1] + Y[lv]) / 2
            s.win(sx, ym + .95, 1.0, 1.35, ny=[.66], fr="frame_brown")
    s.row(5, .9, 1.0, 1.1, .5) if False else None
    s.pipe(-4.0, .1, H - .2); s.pipe(4.9, .1, H - .2)
    n.pipe(8.86, .1, H - .3)
    # dach
    g.flat(x0, x1, z0, z1, H, .55, "plaster", "zinc")
    g.stairhead(5.6, 2.6, H, 2.0, 1.8, 2.1, "plaster")
    g.chimney(-6.6, 1.0, H, H + 1.6, 1.6, .5); g.chimney(-1.0, 2.6, H, H + 1.5, 1.1, .45); g.chimney(7.6, .4, H, H + 1.5, 1.3, .45)
    g.antenna(-3.6, 1.6, H, 2.4); g.dish((-8.0, H + .9, -2.0), (.3, .5, -.9)); g.skylight(sx, 1.6, H); g.vent(.8, .2, H)
    n.box(-1.2 + .0, 1.2, H + .3, H + 1.35, -.25, .04, "plaster", back=True); n.box(-1.35, 1.35, H + 1.35, H + 1.5, -.35, .16, "trim", back=True)
    g.decal_on(n, 0, H + .42, .86, .86, 11, 0, .046, "klatka")
    staircase(g, sx, z0, z1, Y, ct)
    flat4(g, x0, z0, z1, Y[4], ct)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/czwarte.glb")
    g.mission = {"mission_title": "Czwarte Bez Windy", "mission_pay": 1.3, "mission_time": 1.3, "district": 1,
                 "mission_text": "Czwarte piętro, windy nie ma i nie będzie. Kanapa jakoś weszła w 1938, więc jakoś musi wyjść."}
    g.scene(f"{SCN}/czwarte.tscn", RES + "czwarte.glb", "kamienica bez windy", (5, 2, 3, 11), 17.4, weight=1.0)


def staircase(g, sx, z0, z1, Y, ct):
    a, b = sx - 1.36, sx + 1.36                         # 1.50..4.22
    Z0, Z1 = z0 + T, z1 - T                             # -2.57..4.17
    f0, f1 = -.15, 2.55                                 # biegi między podestami
    A, B = (a, sx - .06), (sx + .06, b)
    wh, la = "@sciana_krem", "@lamperia"
    dz = -1.32                                          # drzwi do mieszkań
    M = [(p + q) / 2 for p, q in zip(Y, Y[1:])]
    g.inner_door("DrzwiMieszkanie", "x", a - .10, dz, Y[4], w=1.0, h=2.1, t=.20, leaf="drzwi_mieszkanie", hinge=1, swing=-1, slot="@drewno_mahon")
    top = Y[4]
    # ściany: krem, a na dole zielona lamperia z ciemnym paskiem, która idzie za schodami
    L = 1.30
    for c, side in ((a, 1), (b, -1)):
        hs = g.holes_on("x", c, Z0, Z1, Y[0], ct)
        g.plane("x", c, Z0, Z1, Y[0], ct, side, [(0, wh)], hs)
        g.wall_col("x", c - side * .03, Z0, Z1, Y[0], ct, .06, hs)
        q = c + side * .004
        def slope(ya, yb, za, zb):
            for d, v0, v1, sl in ((0, 0, L, la), (.002, L, L + .035, "@lamperia_pas")):
                g.poly([V(q + side * d, ya + v0, za), V(q + side * d, yb + v0, zb), V(q + side * d, yb + v1, zb), V(q + side * d, ya + v1, za)], sl, V(side, 0, 0))
        def level(y, u0, u1):
            for d, v0, v1, sl in ((0, 0, L, la), (.002, L, L + .035, "@lamperia_pas")):
                g.plane("x", q + side * d, u0, u1, y + v0, y + v1, side, [(0, sl)], hs)
        for i in range(5):
            level(Y[i], Z0, f0)
            if i < 4:
                level(M[i], f1, Z1)
                slope(Y[i], M[i], f0, f1) if side > 0 else slope(M[i], Y[i + 1], f1, f0)
        if side < 0:
            level(Y[0], f0, f1)
    for c, side in ((Z0, 1), (Z1, -1)):
        hs = g.holes_on("z", c, a, b, Y[0], ct)
        g.plane("z", c, a, b, Y[0], ct, side, [(0, wh)], hs)
        g.wall_col("z", c - side * .03, a, b, Y[0], ct, .06, hs)
        for y in (Y if side > 0 else M):
            for d, v0, v1, sl in ((.004, 0, L, la), (.006, L, L + .035, "@lamperia_pas")):
                g.plane("z", c + side * d, a, b, y + v0, y + v1, side, [(0, sl)], hs)
    g.poly([V(a, ct, Z0), V(b, ct, Z0), V(b, ct, Z1), V(a, ct, Z1)], "@sufit", V(0, -1, 0))
    g.slab(a - .2, b + .2, ct, ct + .1, Z0 - .1, Z1 + .1, name="SufitKlatka")
    # podesty
    def deck(y, za, zb, edge, t=.20, under=True):
        g.poly([V(a, y, za), V(b, y, za), V(b, y, zb), V(a, y, zb)], "@lastryko", V(0, 1, 0))
        if under:
            g.poly([V(a, y - t, za), V(b, y - t, za), V(b, y - t, zb), V(a, y - t, zb)], "@sufit", V(0, -1, 0))
            c = za if edge < 0 else zb
            g.poly([V(a, y - t, c), V(b, y - t, c), V(b, y, c), V(a, y, c)], "@listwa_biala", V(0, 0, edge))
            g.slab(a - .05, b + .05, y - t, y, za, zb, name="Podest")
        k = .10                                        # ciemna obwódka
        for r in ((a + .06, b - .06, za + .06, za + .06 + .05), (a + .06, b - .06, zb - .11, zb - .06), (a + .06, a + .11, za + .11, zb - .11), (b - .11, b - .06, za + .11, zb - .11)):
            g.poly([V(r[0], y + .002, r[2]), V(r[1], y + .002, r[2]), V(r[1], y + .002, r[3]), V(r[0], y + .002, r[3])], "@lamperia_pas", V(0, 1, 0))
    deck(Y[0], Z0, f1, 1, under=False)
    g.slab(a - .3, b + .3, -.05, Y[0], z0 + .05, f1 + .1, name="Podloga")
    for y in Y[1:]:
        deck(y, Z0, f0, 1)
    for y in M:
        deck(y, f1, Z1, -1)
    # biegi
    for i in range(4):
        k = 10 if i == 0 else 9
        run(g, *A, f0, f1, Y[i], M[i], k, "x1", closed=i == 0)
        run(g, *B, f1, f0, M[i], Y[i + 1], k, "x0")
        post(g, sx, f1 + .04, M[i]); post(g, sx, f0 - .04, Y[i])
    post(g, sx, f0 - .04, top)
    iron(g, (a, f0 - .04), (sx, f0 - .04), top)
    # pod schodami: komórka i kratka
    g.poly([V(B[0] - .12, Y[0], f1), V(b, Y[0], f1), V(b, M[0] - .2, f1), V(B[0] - .12, M[0] - .2, f1)], wh, V(0, 0, -1))
    g.boxes.append(("Komorka", A[0], b, Y[0], M[0] - .2, f1, f1 + .1))
    f = Facade(g, V(sx + .72, Y[0], f1), V(0, 0, -1), 1, 0, 2, "@drewno_ciemne")
    for i in range(6):
        F.rb(f, -.42 + i * .14, -.285 + i * .14, .02, 1.30, 0, .028, "@drewno_ciemne", .006)
    for v in (.25, 1.05):
        F.rb(f, -.42, .42, v - .05, v + .05, .024, .044, "@drewno_ciemne", .006); F.rb(f, .16, .44, v - .018, v + .018, .044, .052, "@zeliwo", .004)
    F.rb(f, -.36, -.28, .62, .72, .028, .050, "@zloto", .008); F.lathe(g, f.P(-.32, .655, .05), f.n, [(.012, 0), (0, .002)], "@czarny", 10)
    g.decal_on(f, .02, .60, .40, .40, 13, .03, .032, "klatka")
    # skrzynki na listy, tablica ogłoszeń, gaśnica
    f = Facade(g, V(b, Y[0], .75), V(-1, 0, 0), 1, 0, 3, "@bl_mieta")
    f = Facade(g, V(b, Y[0], -1.55), V(-1, 0, 0), 1, 0, 3, "@zeliwo")
    F.rb(f, -.66, .66, 1.00, 1.86, 0, .16, "@zeliwo", .012)
    for i in range(4):
        for j in range(3):
            u, v = -.485 + i * .323, 1.155 + j * .275
            F.rb(f, u - .150, u + .150, v - .125, v + .125, .155, .176, ("@lamperia", "@front_kremowy")[(i + j) % 2], .008)
            f.box(u - .10, u + .10, v + .062, v + .078, .176, .179, "@czarny")
            F.rb(f, u - .05, u + .05, v - .01, v + .025, .175, .180, "@papier", .001)
            F.lathe(g, f.P(u, v - .062, .176), f.n, [(.012, 0), (.012, .006), (0, .006)], "@zloto", 10)
            if (i * 3 + j) % 4 == 1:                    # wystające listy i ulotki
                f.box(u - .08, u + .07, v + .066, v + .10, .15, .235, "@papier"); f.box(u - .06, u + .08, v + .070, v + .118, .15, .215, "@tk_roz")
    D = lambda c, side, z, y, w, cell, t=0.0: g.decal("x", c, side, z, y, w, w, cell, t, .010, "klatka")
    f = Facade(g, V(a, Y[0], -1.45), V(1, 0, 0), 1, 0, 3, "@drewno_jasne")
    F.rb(f, -.72, .72, 1.12, 2.02, 0, .03, "@drewno_ciemne", .008); F.rb(f, -.67, .67, 1.17, 1.97, .02, .034, "@karton", .004)
    for u, v, w, c, t in ((-.42, 1.44, .46, 4, .03), (.04, 1.46, .42, 14, -.04), (.44, 1.42, .48, 8, .02), (-.40, 1.17, .30, 9, 0), (.12, 1.17, .30, 7, .06)):
        g.decal_on(f, u, v, w, w, c, t, .038, "klatka")
    for i in range(1, 5):
        D(b, -1, -.52, Y[i] + 1.50, .44, i - 1)          # numer piętra przy schodach
    D(a, 1, 3.35, M[0] + 1.42, .44, 5, .03); D(b, -1, 3.30, M[1] + 1.40, .46, 6, -.03); D(a, 1, 3.40, M[2] + .55, .75, 9); D(b, -1, 3.30, M[2] + 1.42, .42, 7, .02)
    D(a, 1, 3.35, M[3] + 1.42, .42, 14, -.03); D(b, -1, 1.2, M[0] + 1.95, .42, 15, 0); D(b, -1, 1.2, M[2] + 1.95, .42, 12)
    # sąsiedzi
    for i in range(1, 5):
        if i < 4:
            neighbour(g, a, 1, dz, Y[i], (0, 1, 2)[i % 3], i * 2 + 1)
        neighbour(g, b, -1, dz - .0, Y[i], (1, 0, 0, 2)[i - 1], i * 3)
    p = g.openings[-1]
    # liczniki prądu i rury na półpiętrach, kaloryfer na dole
    for i, y in enumerate(M):
        f = Facade(g, V(a, y, 3.75), V(1, 0, 0), 1, 0, 3, "@grzejnik")
        F.sweep(g, [V(a + .05, y - 1.4 if i else Y[0], Z1 - .06), V(a + .05, y + 1.62, Z1 - .06)], .022, "@grzejnik", 10)
        for v in (.4, 1.2):
            F.rb(Facade(g, V(a, y, Z1 - .06), V(1, 0, 0), 1, 0, 3, "@stal"), -.035, .035, v, v + .03, 0, .08, "@stal", .004)
    F.sweep(g, [V(a + .05, M[3] + 1.5, Z1 - .06), V(a + .05, ct, Z1 - .06)], .022, "@grzejnik", 10)
    g.radiator("z", f1, -1, sx + .1, Y[0], .1) if False else None
    for i, y in enumerate(Y):
        g.light(f"LampaKlatka{i}", sx, (Y[i + 1] - .2) if i < 4 else ct, -1.4, 1.25, 4.6, (1, .84, .62), "klosz")
    for i, y in enumerate(M):
        g.light(f"LampaPolpietro{i}", sx, (M[i + 1] - .2) if i < 3 else ct, 3.35, .8, 3.8, (1, .84, .62), "klosz")
    for i, y in enumerate(Y):
        g.switch("x", b, -1, -2.30, y)


def tile_stove(g, x0, x1, z0, z1, y):
    """Piec kaflowy: cokół, kafle z ramką, gzyms, drzwiczki. Front w stronę -Z."""
    s = "@kafle_piec"
    xc, w = (x0 + x1) / 2, x1 - x0
    g.box(x0 - .04, x1 + .04, y, y + .10, z0 - .04, z1, "@zeliwo")
    g.box(x0 + .02, x1 - .02, y + .10, y + 2.12, z0 + .02, z1, s)
    for f, ww in ((Facade(g, V(xc, y, z0 + .02), V(0, 0, -1), 1, 0, 3, s), w - .04), (Facade(g, V(x0 + .02, y, (z0 + z1 + .02) / 2), V(-1, 0, 0), 1, 0, 3, s), z1 - z0 - .02), (Facade(g, V(x1 - .02, y, (z0 + z1 + .02) / 2), V(1, 0, 0), 1, 0, 3, s), z1 - z0 - .02)):
        n = round(ww / .215)
        for j in range(9):
            for i in range(n):
                u, v = -ww / 2 + ww * i / n, .12 + j * .222
                if abs(f.n[2]) > .5 and i in (1, 2) and j in (1, 2, 5):
                    continue
                a = ww / n
                F.rb(f, u + .004, u + a - .004, v + .004, v + .218, 0, .020, s, .008)
                F.rb(f, u + .035, u + a - .035, v + .035, v + .187, .016, .030, s, .012)
    f = Facade(g, V(xc, y, z0 + .02), V(0, 0, -1), 1, 0, 3, s)
    for v0, v1 in ((.36, .76), (1.25, 1.44)):            # drzwiczki żeliwne
        F.rb(f, -.20, .20, v0, v1, 0, .030, "@zeliwo", .010); F.rb(f, -.165, .165, v0 + .035, v1 - .035, .026, .044, "@zeliwo", .012)
        F.lathe(g, f.P(.135, (v0 + v1) / 2, .044), f.n, [(.016, 0), (.008, .008), (.008, .024), (.017, .032), (.012, .044), (0, .046)], "@zloto", 12)
    for i in range(5):
        f.box(-.10 + i * .045, -.08 + i * .045, .42, .52, .044, .046, "@swiatlo")
    for a, b, v0, v1, d in ((-.05, w + .05, 2.10, 2.17, .05), (-.08, w + .08, 2.17, 2.26, .08), (-.04, w + .04, 2.26, 2.30, .04)):
        g.soft_hexa([[[V(p, y + q, r) for r in (z0 - d, z1)] for q in (v0, v1)] for p in (x0 + a, x0 + b)], s, b=.014)
    q = [(-w * .36, 2.30), (-w * .30, 2.40), (-.10, 2.44), (0, 2.52), (.10, 2.44), (w * .30, 2.40), (w * .36, 2.30)]
    g.poly([V(xc + a, y + b, z0 + .02) for a, b in q], s, V(0, 0, -1))
    g.poly([V(xc + a, y + b, z0 + .08) for a, b in q], s, V(0, 0, 1))
    for a, b in zip(q, q[1:]):
        g.poly([V(xc + a[0], y + a[1], z0 + .02), V(xc + b[0], y + b[1], z0 + .02), V(xc + b[0], y + b[1], z0 + .08), V(xc + a[0], y + a[1], z0 + .08)], s, V(a[1] - b[1], b[0] - a[0], 0))
    g.box(x0 - .10, x1 + .10, y, y + .012, z0 - .45, z0 - .04, "@stal", skip=("y0",))      # blacha przed paleniskiem
    g.boxes.append(("Piec", x0 - .06, x1 + .06, y, y + 2.45, z0 - .06, z1))


def rosette(g, x, z, y, r=.42):
    """Gipsowa rozeta na suficie."""
    F.lathe(g, (x, y, z), (0, -1, 0), [(r, 0), (r, .012), (r * .93, .028), (r * .84, .030), (r * .78, .014), (r * .45, .012), (r * .38, .030), (r * .26, .036), (0, .036)], "@gips", 36)
    for i in range(12):
        t = math.tau * i / 12
        F.lathe(g, (x + math.cos(t) * r * .62, y - .006, z + math.sin(t) * r * .62), (0, -1, 0), [(r * .12, 0), (r * .10, .014), (0, .022)], "@gips", 12)


def flat4(g, x0, z0, z1, y, c):
    X0, X1, Z0, Z1 = x0 + T, 1.30, z0 + T, z1 - T        # -8.67..1.30, -2.57..4.17
    xa, xb, za, zb, xc, xd = -1.16, -5.36, .36, 1.56, -1.16, -3.76
    wh, jo = "@sciana_krem", "@jodelka"
    # przejścia
    g.arch("x", xa, -1.80, -.25, y, y + 2.30)
    g.inner_door("DrzwiKuchnia", "z", za, .55, y, w=.95, hinge=1, swing=1)
    g.inner_door("DrzwiSypialnia", "x", xb, .80, y, w=.95, hinge=1, swing=-1)
    g.inner_door("DrzwiGabinet", "z", zb, -4.65, y, w=.95, hinge=-1, swing=1)
    g.inner_door("DrzwiLazienka", "z", zb, -2.95, y, w=.9, hinge=-1, swing=1, leaf="drzwi_lazienka")
    h = .06
    g.room(R4(xa + h, X1, Z0, za - h), y, c, wh, jo, crown="@gips")
    g.room(R4(xa + h, X1, za + h, Z1), y, c, "@sciana_mieta", "@plytki_szachownica", crown="@gips")
    g.room(R4(xb + h, xa - h, Z0, zb - h), y, c, "@sciana_morela", jo, crown="@gips")
    g.room(R4(X0, xb - h, Z0, zb - h), y, c, "@tapeta_ona", jo, crown="@gips")
    g.room(R4(X0, xd - h, zb + h, Z1), y, c, "@sciana_zielen", jo, crown="@gips")
    g.room(R4(xd + h, xc - h, zb + h, Z1), y, c, "@sciana_biala", "@plytki_szare", lower=(1.55, "@plytki_metro"))
    thresholds(g)
    g.slab(x0 + .05, X1 + .1, y - .2, y, z0 + .05, z1 - .05, name="Podloga")
    g.slab(x0 + .05, X1 + .1, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    for x, z in ((-3.25, -.55), (-7.0, -.55)):
        rosette(g, x, z, c)
    tile_stove(g, -2.20, -1.34, .92, zb - h, y)
    kitchen(g, xa + h, Z1, y, [("zlew", .75), ("szuflady", .32), ("plyta", .55)], top="@blat_kamien", win=(-.45, .70, .95 - .04))
    toilet(g, "SedesCzwarte", -1.65, y, Z1 - .37, 180)
    g.prop("UmywalkaCzwarte", "res://nowe_assety/sink_pedestal.glb", xc - h - .27, y, 2.55, 270, .95); mirror(g, "x", xc - h, -1, 2.55, y + 1.32, .5, .65)
    # grzejniki, zasłony
    for x, w in ((-7.05, 1.1), (-4.60, 1.1), (-2.05, 1.1), (.12, .9)):
        g.radiator("z", Z0, 1, x, y, w)
    g.radiator("z", Z1, -1, -5.00, y, 1.0)
    for a in (("z", Z0, 1, -7.05, y + 2.56, 1.9), ("z", Z0, 1, -4.60, y + 2.56, 1.8), ("z", Z0, 1, -2.05, y + 2.56, 1.6), ("z", Z1, -1, -7.30, y + 2.42, 1.7), ("z", Z1, -1, -5.0, y + 2.42, 1.7)):
        curtain_rod(g, *a)
    for n, x, z, e, r, st in (("Salon", -3.25, -.55, 1.5, 5.2, "wisz"), ("Sypialnia", -7.0, -.55, 1.3, 5.0, "wisz"), ("Przedpokoj", .1, -1.1, 1.2, 4.2, "klosz"), ("Kuchnia", .1, 2.2, 1.4, 4.4, "klosz"), ("Lazienka", -2.4, 2.9, 1.0, 3.4, "klosz"), ("Gabinet", -6.2, 2.9, 1.3, 4.6, "wisz")):
        g.light("Lampa" + n, x, c, z, e, r, (1, .88, .70), style=st)
    for a in (("x", X1, -1, -.62, y, 2), ("z", za + h, 1, 1.16, y), ("x", xa - h, -1, .02, y), ("z", zb + h, 1, -4.00, y), ("x", xb - h, -1, .12, y), ("z", zb - h, -1, -2.30, y)):
        g.switch(*a[:5], *(a[5:] or (1,)))
    for a in (("x", xb + h, 1, -1.9, y), ("x", X0, 1, -2.1, y), ("x", X0, 1, 2.0, y), ("z", Z1, -1, -4.0, y), ("x", X1, -1, 1.0, y), ("x", X1, -1, .15, y)):
        g.socket(*a)
    # ślady stu lat mieszkania
    g.ghost("x", xb + h, 1, -.35, y + 1.45, .7, .5); g.ghost("z", zb - h, -1, -6.9, y + 1.5, .55, .75); g.ghost("x", xd - h, -1, 3.0, y + 1.4, .8, .55)
    g.decal("x", xa + h, 1, -.18, y + .70, .8, .8, 12); g.decal("x", xa + h, 1, 2.75, y + 1.40, .55, .55, 6); g.decal("x", X1, -1, -2.05, y + 1.42, .34, .34, 13)
    # rzeczy
    q = g.slot
    # salon
    q("Kanapa", "m_chesterfield", -3.35, y, -1.90, 0)
    q("Stolik", "m_stolik_kawowy", -3.35, y, -.80, 0)
    q("Pianino", "m_pianino", xb + h + .36, y, -1.10, 90)
    q("Wiolonczela", "m_wiolonczela", -1.62, y, -2.12, 340)
    q("Lampa", "m_lampa", -5.02, y, -2.12)
    q("Fotel", "m_fotel", -1.95, y, .15, 215, only=("fotel_uszak",))
    q("Gazety", "m_gazety", -2.52, y, 1.28, 0)
    # sypialnia
    q("Lozko", "m_lozko", X0 + 1.10, y, -.70, 90)
    q("Nocna1", "m_szafka_nocna", X0 + .26, y, -1.92, 90); q("Nocna2", "m_szafka_nocna", X0 + .26, y, .52, 90)
    q("LampkaNocna", "lampka_biurkowa", X0 + .26, y, -1.92, 90, "Nocna1")
    q("Szafa", "m_szafa", -7.55, y, zb - h - .36, 180)
    q("Toaletka", "m_toaletka", xb - h - .26, y, -1.30, 270)
    q("Skrzynia", "m_skrzynia", -6.20, y, -2.10, 0)
    # gabinet
    q("Sekretarzyk", "m_sekretarzyk", -6.18, y, Z1 - .34, 180); q("KrzesloGabinet", "m_krzeslo", -6.18, y, 3.05, 0)
    q("Regal1", "m_regal", X0 + .20, y, 2.35, 90); q("Regal2", "m_regal", X0 + .20, y, 3.50, 90)
    q("Globus", "m_globus", -7.55, y, 2.10)
    q("Zegar", "m_zegar", xd - h - .20, y, 2.95, 270)
    q("KomodaGabinet", "m_komoda", -6.50, y, zb + h + .26, 0); q("Gramofon", "m_gramofon", -6.50, y, zb + h + .26, 0, "KomodaGabinet")
    q("KartonGabinet1", "pudlo", -4.35, y, 3.85, 180, only=("box_taped",)); q("KartonGabinet2", "pudlo", -4.35, y, 3.85, 180, "KartonGabinet1", only=("box_taped",))
    # łazienka i kuchnia
    q("Wanna", "m_wanna", -2.78, y, Z1 - .42, 180)
    q("Pralka", "m_pralka", xd + h + .38, y, 2.80, 90)
    q("Kredens", "m_kredens", X1 - .28, y, 2.10, 270)
    q("Lodowka", "m_lodowka", X1 - .42, y, Z1 - .42, 180)
    q("Stol", "stol", 0, y, 0) if False else None
    q("Krzeslo1", "m_krzeslo", -.72, y, .85, 90); q("Krzeslo2", "m_krzeslo", -.72, y, 1.45, 90)
    q("Sloiki", "m_sloiki", -.78, y, 2.10, 90)
    # przedpokój
    q("Rower", "m_rower", .10, y, -2.12, 90)
    q("KomodaHol", "m_komoda", -.48, y, za - h - .26, 180); q("Maszyna", "m_maszyna_pisania", -.48, y, za - h - .26, 180, "KomodaHol")
    q("Parasole", "m_parasole", 1.05, y, .05)
    q("Walizka", "m_walizka", -.93, y, -2.0, 90)
    q("Roslina", "roslina_doniczkowa", xb + h + .30, y, .02)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


BUILD = {"czwarte": czwarte}
