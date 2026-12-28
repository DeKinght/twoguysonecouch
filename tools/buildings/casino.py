"""Kasyno „Złota Kanapa”: bryła na działce 18 × 9 m, trzy poziomy (piwnica, parter, salon kart).

    python tools/buildings/casino.py [drzwi] [bryla]      potem import w Godocie

Wynik: assets/models/zlecenia/kasyno.glb + drzwi_kasyno.glb i scena scenes/casino/kasyno.tscn (bryła, kolizje, schody, drzwi, lampy).
Gry stawia na niej scripts/casino/casino_house.gd (PLACES), wystrój: tools/buildings/casino_decor.py.

Układ jak wszędzie: front = -Z, metry, środek działki = początek. Wchodząc patrzymy w +Z, więc +X jest po LEWEJ.
Schody w górę i w dół leżą jedne nad drugimi przy ścianie +X; oba biegi wznoszą się w stronę tyłu (+Z).
Nad wejściem strop ma otwór (ATRIUM): z salonu kart widać hol. Piwnica schodzi pod chodnik, więc miasto musi pod kasynem wyciąć grunt.
"""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V
from missions import OUT, RES, door_ramp, leaf_base
import missions_city as MC
from walkin import Open, T, Walk, rects

SCN = "scenes/casino"
# --- wymiary, z których korzystają też wystrój i rozstawienie gier ---
OX, OZ0, OZ1 = 8.95, -3.88, 4.48              # obrys z zewnątrz
X0, X1, Z0, Z1 = -OX + T, OX - T, OZ0 + T, OZ1 - T      # wnętrze
YB, CB, ZB = -3.35, -.15, -4.22               # piwnica: podłoga, sufit, przednia ściana (wychodzi pod chodnik, bo ulica ma 7,2 m)
Y0, C0 = .15, 3.60                            # parter
Y1, C1 = 3.90, 7.10                           # salon kart
ROOF, TOP = 7.40, 8.25                        # dach, góra attyki
SX, SZ0, SZ1 = X1 - 1.50, -2.40, 3.00         # schody: x od SX do X1, stopnie od SZ0 (dół) do SZ1 (góra)
AX, AZ = 2.20, -.90                           # atrium: |x| < AX, z od Z0 do AZ
DOOR_W, DOOR_H = 2.04, 2.45
M, PANEL, BEAM, GOLD = "@mahon_kasyno", "@mahon_plycina", "@mahon_belka", "@zloto_kasyno"      # ramy, płyciny, belki ze słojami w poziomie, mosiądz
WAINS = 1.15                                  # wysokość boazerii
ATRIUM = (-AX, AX, Z0, AZ)
SHAFT = (SX, X1, SZ0, SZ1)
WIN_LOW = (-7.12, 7.12)          # wąskie okna parteru (środki x), wysoko, żeby nie zasłaniały ich gry
WIN_UP = (-7.20, -4.60, 4.60, 7.20)
WIN_BACK = (-6.30, -2.10, 2.10, 5.60)


def leaves():
    """Skrzydło drzwi: mahoń, złote okucia i okrągłe okienko z żetonem."""
    g, a, b = leaf_base("drzwi_kasyno")
    w, h = 1.0, DOOR_H
    g.box(-.026, .026, 0, h, -w / 2, w / 2, M)
    for f in (a, b):
        f.o = f.o + f.n * .006
        s = f.u[2]                       # +Z = wolny brzeg
        F.rb(f, -w / 2 + .10, w / 2 - .10, .30, 1.00, 0, .020, M, .010); F.rb(f, -w / 2 + .17, w / 2 - .17, .37, .93, .018, .030, "@sk_bordo", .012)
        f.box(-w / 2 + .05, w / 2 - .05, .04, .22, 0, .004, GOLD, "d")
        ring = lambda r0, r1, d, m: F.lathe(g, f.P(0, 1.66, 0), f.n, [(r0, d), (r1, d), (r1, 0)], m, 40)
        F.lathe(g, f.P(0, 1.66, 0), f.n, [(.27, .006), (.27, .034), (.33, .034), (.35, .022), (.35, 0)], GOLD, 44)
        F.lathe(g, f.P(0, 1.66, 0), f.n, [(0, .008), (.27, .008)], "@szyba_mleczna", 40)
        for i in range(8):
            t = math.tau * i / 8
            F.sweep(g, [f.P(.10 * math.sin(t), 1.66 + .10 * math.cos(t), .016), f.P(.27 * math.sin(t), 1.66 + .27 * math.cos(t), .016)], .008, GOLD, 6)
        F.lathe(g, f.P(0, 1.66, .008), f.n, [(.10, 0), (.10, .012), (.07, .018), (0, .018)], GOLD, 28)
        q = s * (w / 2 - .09)
        for v in (.90, 1.50):
            F.lathe(g, f.P(q, v, 0), f.n, [(.030, 0), (.026, .010), (.013, .016), (.013, .066)], GOLD, 14)
        F.sweep(g, [f.P(q, .78, .070), f.P(q, 1.62, .070)], .017, GOLD, 12)
        for v in (.78, 1.62):
            g.ball((f.P(q, v, .070)), (.028, .028, .028), GOLD, 10, 8) if hasattr(g, "ball") else None
        f.box(-w / 2 + .02, w / 2 - .02, h - .10, h - .06, 0, .012, GOLD, "d")
    g.write(f"{OUT}/drzwi_kasyno.glb")


def entrance(g, n):
    """Dwuskrzydłowe drzwi z naświetlem; oba skrzydła otwierają się do środka."""
    e, w, h, dep = .06, DOOR_W, DOOR_H, .10
    u0, u1, v1 = -w / 2 - e, w / 2 + e, Y0 + h + e
    n.reg_open(u0, u1, Y0, v1, "door"); n.through(u0, u1, Y0, v1, dep, GOLD, M, floor=False)
    D0, D1 = -dep - .10, -dep
    for a, b in ((u0, -w / 2), (w / 2, u1)):
        n.ibox(a, b, Y0, v1, D0, D1, M)
    n.ibox(u0, u1, v1 - e, v1, D0, D1, M)
    n.ibox(u0, u1, Y0 - .03, Y0 + .012, -T, .02, GOLD)
    for s in (-1, 1):
        g.add_door("Wejscie" + ("L" if s < 0 else "P"), n.P(s * w / 2, Y0 + .015, -dep - .05), -n.u * s, w / 2 - .008, h - .02, "drzwi_kasyno", -n.n)
    n.reg(0, w, False, h)


def shell_front(g, m):
    n = m.n
    entrance(g, n)
    gold, mah = "@elewacja_zloto", M
    # wysokie okno holu nad wejściem i okna boków
    n.win(0, Y1 + .55, 3.40, 2.35, fr=mah, nx=5, ny=[.72], sill=gold, sur=gold, sw=.16, handle=False, rev=gold)
    for x in WIN_LOW:
        n.win(-x, 2.28, 1.50, .92, fr=mah, nx=3, sill=gold, sur=gold, sw=.10, handle=False, rev=gold)
    for x in WIN_UP:
        n.win(-x, Y1 + 1.24, 1.25, 1.66, fr=M, nx=2, ny=[.70], sill=gold, sur=gold, sw=.13, rev=gold)
        if x == 4.60:                    # od środka stoi tu ściana butelek: z ulicy widać zaciągniętą zasłonę
            for i in range(16):
                a, b = (x - .64 + 1.28 * k / 16 for k in (i, i + 1)); d = lambda k: Z0 - .035 - .03 * (k % 2); g.poly([V(a, Y1 + 1.2, d(i)), V(b, Y1 + 1.2, d(i + 1)), V(b, Y1 + 2.95, d(i + 1)), V(a, Y1 + 2.95, d(i))], "@tk_bordo", V(0, 0, -1))
    # pilastry, cokół, gzymsy, portal
    n.plinth(.55, .06, "stone", gaps=((-1.25, 1.25),))
    n.pilasters((-8.70, -5.55, 5.55, 8.70), .55, C0 + .05, .42, .10, gold); n.pilasters((-2.35, 2.35), .55, C0 + .05, .50, .16, gold)
    n.pilasters((-8.70, -5.90, -2.35, 2.35, 5.90, 8.70), C0 + .42, ROOF - .05, .36, .09, gold)
    n.band(C0 + .05, .14, .20, gold); n.band(C0 + .19, .16, .14, "trim"); n.band(C0 + .35, .07, .24, gold)
    for f in m.all():
        f.band(ROOF - .05, .12, .16, gold); f.band(ROOF + .07, .18, .24, "trim"); f.band(ROOF + .25, .08, .32, gold)
    for f in (m.e, m.w, m.s):
        f.zone(0, "concrete"); f.zone(.55, "@elewacja_bordo")
    # portal: łuk ze stopni nad drzwiami
    for i in range(3):
        a = DOOR_W / 2 + .12 + i * .13
        n.box(-a - .13, -a, Y0, Y0 + DOOR_H + .22 + i * .13, 0, .20 - i * .06, gold); n.box(a, a + .13, Y0, Y0 + DOOR_H + .22 + i * .13, 0, .20 - i * .06, gold)
        n.box(-a, a, Y0 + DOOR_H + .09 + i * .13, Y0 + DOOR_H + .22 + i * .13, 0, .20 - i * .06, gold)
    # szczyt attyki nad wejściem (tu stanie szyld)
    n.box(-2.60, 2.60, TOP - .05, TOP + .62, -T, .10, "@elewacja_bordo", back=True)
    n.box(-2.68, 2.68, TOP + .58, TOP + .67, -T - .03, .16, gold, back=True)


def shell_back(g, m):
    s = m.s
    for x in WIN_BACK:
        s.win(x, Y1 + 1.24, 1.15, 1.45, fr=M, nx=2, sill="concrete", lint="concrete")
    F.door(s, -7.6, -6.6, .1, 2.2, .02, "metal_dark"); s.pipe(8.6, 0, ROOF); s.pipe(-8.6, 0, ROOF)


def deck(g, y0, y1, holes, name):
    """Płyta stropu z otworami: kolizja i czoła widoczne w otworach."""
    pts = [(X0 - T, Z0 - T), (X1 + T, Z0 - T), (X1 + T, Z1 + T), (X0 - T, Z1 + T)]
    for x0, x1, z0, z1 in rects(pts, [h + ("f",) for h in holes]):
        g.boxes.append((name, x0, x1, y0, y1, z0, z1))


def hole_edge(g, h, y0, y1, sides, slot):
    x0, x1, z0, z1 = h
    for s in sides:
        if s in "we":
            x = x0 if s == "w" else x1
            g.poly([V(x, y0, z0), V(x, y0, z1), V(x, y1, z1), V(x, y1, z0)], slot, V(1 if s == "w" else -1, 0, 0))
        else:
            z = z0 if s == "n" else z1
            g.poly([V(x0, y0, z), V(x1, y0, z), V(x1, y1, z), V(x0, y1, z)], slot, V(0, 0, 1 if s == "n" else -1))


def plaster(g, ax, c, side, a, y, w, h, seed, slot="@tynk_stary", d=.022):
    """Płat starego tynku na cegle: nieregularny, z zaokrągloną krawędzią. (a, y) = środek na ścianie."""
    r = random.Random(seed); n = 44; ph = [r.uniform(0, math.tau) for _ in range(5)]
    P = lambda u, v, e: V(c + side * e, v, u) if ax == "x" else V(u, v, c + side * e)
    N_ = V(side, 0, 0) if ax == "x" else V(0, 0, side); rim = []
    lo, hi = (YB, CB)
    for i in range(n):
        t = math.tau * i / n
        k = 1 + .16 * math.sin(2 * t + ph[0]) + .12 * math.sin(3 * t + ph[1]) + .08 * math.sin(5 * t + ph[2]) + .06 * math.sin(9 * t + ph[3]) + .035 * math.sin(14 * t + ph[4])
        e = 2 / 3.2          # superelipsa: bardziej płat niż koło
        u, v = abs(math.cos(t)) ** e * math.copysign(w / 2, math.cos(t)) * k, abs(math.sin(t)) ** e * math.copysign(h / 2, math.sin(t)) * k
        rim.append((u, min(max(y + v, lo + .001), hi - .001) - y))
    for i in range(n):
        (u0, v0), (u1, v1) = rim[i], rim[(i + 1) % n]; q = .965
        g.poly([P(a, y, d), P(a + u0 * q, y + v0 * q, d), P(a + u1 * q, y + v1 * q, d)], slot, N_)
        g.poly([P(a + u0 * q, y + v0 * q, d), P(a + u0, y + v0, 0), P(a + u1, y + v1, 0), P(a + u1 * q, y + v1 * q, d)], slot, N_ + (P(u0, v0, 0) - P(0, 0, 0)) * .5)


CHIPS = (("z", Z1, -1, 1.35, 1.05, .42, .30), ("z", Z1, -1, 4.0, .72, .55, .38), ("z", ZB, 1, 3.55, 1.02, .50, .34), ("z", ZB, 1, -3.1, .80, .60, .36), ("x", X0, 1, .6, 1.10, .60, .40), ("x", SX, -1, 1.9, .55, .70, .42), ("z", ZB, 1, -.1, .62, .34, .26))
PILLARS = ((-4.30, ZB), (1.50, ZB), (1.50, Z1))       # słupy pod podciągami (przy tylnej ścianie w -4,30 stoi klatka z fantami)


def ragged(L, seed, full=()):
    """Jak nisko schodzi tynk od sufitu [m] co 4 cm: fale, poszarpany brzeg, więcej w rogach. full = [(od, do, ile)] - tu tynk ma zostać."""
    r = np.random.default_rng(seed); n = int(L / .04) + 1; u = np.linspace(0, L, n); w = lambda f, k: k * np.sin(u * f + r.uniform(0, 6.3))
    d = .62 + w(.9, .42) + w(1.9, .30) + w(3.7, .15) + w(8.3, .06) + w(17, .030) + w(41, .012)
    for c in (0, L):
        d += 1.9 * np.exp(-(np.abs(u - c) / .42) ** 1.6)
    for a, b, k in full:
        t = np.clip(np.minimum(u - a, b - u) / .45, 0, 1); d = np.maximum(d, (k + w(2.3, .10) + w(9, .035)) * t * t * (3 - 2 * t))
    return u, np.clip(d, .05, CB - YB - .30)


def old_plaster(g):
    """Ściany piwnicy: tynk odpada od sufitu dwiema warstwami (gładka i szara obrzutka), pod nim cegła, na dole betonowy cokół."""
    for i, (ax, c, a0, a1, side, full) in enumerate((("z", Z1, X0, X1, -1, ()), ("z", ZB, X0, X1, 1, ((X1 + 3.55, X1 + 7.45, 2.60),)), ("x", X0, ZB, Z1, 1, ()), ("x", X1, ZB, SZ0, -1, ()), ("x", SX, SZ0 + 2.6, SZ1, -1, ()))):
        P = (lambda u, y, e: V(c + side * e, y, u)) if ax == "x" else (lambda u, y, e: V(u, y, c + side * e)); n = V(side, 0, 0) if ax == "x" else V(0, 0, side)
        u, d = ragged(a1 - a0, 70 + i, full); extra = .055 + .040 * np.abs(np.sin(u * 5.1 + i)) + .020 * np.sin(u * 23 + i)
        for depth, off, slot in ((d + extra, .012, "@tynk_spod"), (d, .034, "@tynk_stary")):
            y = CB - depth
            for k in range(len(u) - 1):
                p, q = a0 + u[k], a0 + u[k + 1]
                g.poly([P(p, y[k], off), P(q, y[k + 1], off), P(q, CB, off), P(p, CB, off)], slot, n)
                g.poly([P(p, y[k], off), P(q, y[k + 1], off), P(q, y[k + 1] - .012, 0), P(p, y[k] - .012, 0)], slot, n * .6 + V(0, -.6, 0))
    for i, (ax, c, side, a, v, w, h) in enumerate(CHIPS):
        plaster(g, ax, c, side, a, YB + v, w, h, i + 3, d=.018)
    con = "@beton_gladki"
    B = lambda x0, x1, y0, y1, z0, z1, b: g.soft_hexa([[[V(x, y, z) for z in (z0, z1)] for y in (y0, y1)] for x in (x0, x1)], con, b=b)
    for z0, z1 in ((ZB, ZB + .055), (Z1 - .055, Z1)):
        B(X0, X1, YB, YB + .22, z0, z1, .016)
    B(X0, X0 + .055, YB, YB + .22, ZB, Z1, .016); B(SX - .055, SX, YB, YB + .22, SZ0 + .4, Z1 - 1.2, .016)
    for x, z in PILLARS:
        z0, z1 = (z, z + .20) if z < 0 else (z - .20, z); B(x - .20, x + .20, YB, CB - .10, z0, z1, .030); e = .045
        B(x - .20 - e, x + .20 + e, YB, YB + .30, *((z0, z1 + e) if z < 0 else (z0 - e, z1)), .020); B(x - .20 - e, x + .20 + e, CB - .24, CB - .02, *((z0, z1 + e) if z < 0 else (z0 - e, z1)), .024)
        g.solid(x - .22, x + .22, z0, z1, CB, YB, "SlupPiwnicy")


def loose_bricks(g):
    """Kilkadziesiąt cegieł wystających z muru: dokładnie tam, gdzie są cegły na teksturze (8 w rzędzie, 20 rzędów na 2,1 m)."""
    r = random.Random(17); W, H = 2.1 / 8, 2.1 / 20; done = 0
    for ax, c, a0, a1, side, n in (("z", Z1, X0, X1, -1, 26), ("z", ZB, X0, X1, 1, 24), ("x", X0, ZB, Z1, 1, 12), ("x", SX, SZ0 + 2.8, SZ1, -1, 4)):
        s = side if ax == "z" else -side              # w którą stronę rośnie u tekstury (Walk.poly)
        for _ in range(n):
            y1 = YB + (r.random() * 1.9 + .25); row = math.floor(-y1 / H - BRICK_V); y1 = -(row + BRICK_V) * H; u = r.uniform(a0 + .3, a1 - .3)
            k = math.floor(s * u / W - BRICK_U - (BRICK_ODD if row % 2 else 0)); u0 = s * (k + BRICK_U + (BRICK_ODD if row % 2 else 0)) * W; p, q = sorted((u0, u0 + s * W)); d = r.uniform(.012, .030); m = .012
            if ax == "z" and c == ZB and -7.6 < (p + q) / 2 < -5.6 and y1 > YB + 1.5:      # tu zagląda kamera gry „Przejdź przez ulicę”, zza tej ściany
                continue
            b = (*sorted((c, c + side * d)), y1 - H + m * .8, y1 - m * .8, p + m, q - m) if ax == "x" else (p + m, q - m, y1 - H + m * .8, y1 - m * .8, *sorted((c, c + side * d)))
            g.soft_hexa([[[V(b[i], b[2 + j], b[4 + l]) for l in (0, 1)] for j in (0, 1)] for i in (0, 1)], "@cegla_luzna", b=.010); done += 1


BRICK_U, BRICK_V, BRICK_ODD = 0.0, 0.0, .5            # gdzie na teksturze zaczyna się pierwsza cegła (w cegłach)


def interior(g):
    R = [(X0, Z0), (X1, Z0), (X1, Z1), (X0, Z1)]           # ściany: 0 front, 1 schody (+X), 2 tył, 3 (-X)
    mah = M
    # piwnica
    g.room([(X0, ZB), (X1, ZB), (X1, Z1), (X0, Z1)], YB, CB, "@cegla", "@beton_gladki", "@beton_gladki", None, holes=[SHAFT + ("c",)])
    old_plaster(g); loose_bricks(g)
    g.solid(X0 - .4, X1 + .4, ZB - .4, Z1 + .4, YB, YB - .4, "Fundament")
    for x0, x1, z0, z1 in ((X0 - .4, X0, ZB - .4, Z1 + .4), (X1, X1 + .4, ZB - .4, Z1 + .4), (X0, X1, ZB - .4, ZB), (X0, X1, Z1, Z1 + .4)):
        g.solid(x0, x1, z0, z1, 0, YB - .4, "MurPiwnicy")
    # parter
    g.room(R, Y0, C0, "@tapeta_kasyno", "@dywan_kasyno", "@sufit_kasyno", holes=[SHAFT + ("fc",), ATRIUM + ("c",)], lower=(WAINS, M), crown=GOLD)
    deck(g, CB, Y0, [SHAFT], "StropPiwnicy")
    # salon kart
    g.room(R, Y1, C1, "@tapeta_salon", "@dywan_salon", "@sufit_kasyno", holes=[SHAFT + ("f",), ATRIUM + ("f",)], lower=(WAINS, M), crown=GOLD)
    deck(g, C0, Y1, [SHAFT, ATRIUM], "StropParteru"); deck(g, C1, ROOF, [], "StropSalonu")
    # ściany w grubości stropów, tam gdzie otwór dochodzi do muru
    hs = g.holes_on("z", Z0, -AX, AX, C0, Y1)
    g.plane("z", Z0, -AX, AX, C0, Y1, 1, [(0, mah)], hs); g.plane("x", X1, SZ0, SZ1, C0, Y1, -1, [(0, mah)], [])
    g.plane("x", X1, SZ0, SZ1, CB, Y0, -1, [(-9, "@cegla")], [])
    hole_edge(g, ATRIUM, C0, Y1, "wes", mah); hole_edge(g, SHAFT, C0, Y1, "wns", mah); hole_edge(g, SHAFT, CB, Y0, "wns", mah)


def wainscot(g, y):
    """Boazeria z płycinami i wnętrza okien. Wołane, gdy wszystkie otwory są już znane."""
    walls = (("z", Z0, X0, X1, 1), ("z", Z1, X0, X1, -1), ("x", X0, Z0, Z1, 1), ("x", X1, Z0, Z1, -1))
    for ax, c, a0, a1, side in walls:
        q = lambda u0, u1, v0, v1, d0, d1: (*sorted((c + side * d0, c + side * d1)), v0, v1, u0, u1) if ax == "x" else (u0, u1, v0, v1, *sorted((c + side * d0, c + side * d1)))
        doors = sorted((o.a0 - .12, o.a1 + .12) for o in g.holes_on(ax, c, a0, a1, y, y + WAINS) if o.walk)
        if ax == "x" and c > 0:
            doors.append((SZ0, SZ1))             # tu biegną schody
        if ax == "z" and c < 0 and y == Y1:
            doors.append((-AX, AX))              # nad holem nie ma podłogi
        at = a0
        for s, e in doors + [(a1, a1)]:
            L = s - at
            if L > .3:
                g.box(*q(at, s, y, y + .15, 0, .030), M); g.box(*q(at, s, y + .15, y + .17, 0, .020), GOLD)
                g.box(*q(at, s, y + WAINS - .05, y + WAINS + .03, 0, .050), M); g.box(*q(at, s, y + WAINS - .075, y + WAINS - .05, 0, .030), GOLD)
                n = max(1, round(L / .92)); w = L / n
                for i in range(n):
                    u0, u1, v0, v1 = at + i * w + .09, at + (i + 1) * w - .09, y + .28, y + WAINS - .19
                    b = q(u0 + .045, u1 - .045, v0 + .045, v1 - .045, 0, .016)
                    g.soft_hexa([[[V(b[i1], b[2 + j], b[4 + k]) for k in (0, 1)] for j in (0, 1)] for i1 in (0, 1)], PANEL, b=.012)
                    for p in ((u0, u1, v0, v0 + .035), (u0, u1, v1 - .035, v1), (u0, u0 + .035, v0, v1), (u1 - .035, u1, v0, v1)):
                        g.box(*q(*p, 0, .022), M)
            at = max(at, e)
    for o in g.openings:                         # opaski i parapety okien od środka
        if o.kind == "win" and y < o.y0 < y + 3.2:
            c, side = (Z0, 1) if o.c < 0 else (Z1, -1)
            z = lambda d0, d1: sorted((c + side * d0, c + side * d1))
            for a, b, v0, v1, d in ((o.a0 - .12, o.a0, o.y0, o.y1 + .12, .035), (o.a1, o.a1 + .12, o.y0, o.y1 + .12, .035), (o.a0 - .12, o.a1 + .12, o.y1, o.y1 + .12, .035), (o.a0 - .17, o.a1 + .17, o.y1 + .12, o.y1 + .17, .065), (o.a0 - .15, o.a1 + .15, o.y0 - .14, o.y0 - .04, .035)):
                g.box(a, b, v0, v1, *z(0, d), M)


def baluster(g, x, z, y0, y1, slot, ring):
    """Toczona, pękata tralka - gruba jak nogi mebli z nowe_assety."""
    h = y1 - y0
    F.lathe(g, (x, y0, z), (0, 1, 0), [(.030, 0), (.030, h * .10), (.020, h * .14), (.036, h * .34), (.034, h * .42), (.020, h * .62), (.018, h * .74), (.028, h * .84), (.028, h)], slot, 12)
    F.lathe(g, (x, y0 + h * .73, z), (0, 1, 0), [(.018, 0), (.030, .010), (.030, .022), (.018, .032)], ring, 12)


def newel(g, x, z, y, h=1.06, slot=M, ball=GOLD):
    """Gruby słupek z kulą."""
    e = .062
    g.soft_hexa([[[V(a, b, c) for c in (z - e, z + e)] for b in (y, y + h)] for a in (x - e, x + e)], slot, b=.018)
    g.soft_hexa([[[V(a, b, c) for c in (z - e - .02, z + e + .02)] for b in (y, y + .14)] for a in (x - e - .02, x + e + .02)], slot, b=.014)
    g.soft_hexa([[[V(a, b, c) for c in (z - e - .018, z + e + .018)] for b in (y + h - .03, y + h + .02)] for a in (x - e - .018, x + e + .018)], slot, b=.014)
    g.boxes.append(("Slupek", x - e, x + e, y, y + h, z - e, z + e))
    F.lathe(g, (x, y + h + .02, z), (0, 1, 0), [(.030, 0), (.030, .015), (.056, .040), (.068, .080), (.056, .120), (.028, .143), (0, .148)], ball, 20)


def rail(g, a, b, y, y1=None, h=.94, slot=M, bal=PANEL, ring=GOLD, pipe=False, step=.20):
    """Balustrada od a do b (x, z); y1 = wysokość na końcu, gdy biegnie po schodach. pipe = prosta, żelazna (piwnica)."""
    y1 = y if y1 is None else y1
    A, B = V(a[0], y, a[1]), V(b[0], y1, b[1]); up = V(0, h, 0)
    F.sweep(g, [A + up, B + up], .042 if not pipe else .034, slot, 14)
    n = max(2, round(math.hypot(B[0] - A[0], B[2] - A[2]) / (step if not pipe else .32)))
    for i in range(n):
        p = A + (B - A) * (i + .5) / n
        if pipe:
            F.lathe(g, p, (0, 1, 0), [(.016, 0), (.016, h)], bal, 10)
        else:
            baluster(g, p[0], p[2], p[1], p[1] + h - .03, bal, ring)
    if abs(y1 - y) < .01:
        if pipe:
            F.sweep(g, [A + V(0, .12, 0), B + V(0, .12, 0)], .016, bal, 8)
        else:
            q = [sorted((a[0], b[0])), sorted((a[1], b[1]))]
            e = .035
            g.soft_hexa([[[V(u, v, w) for w in (q[1][0] - (e if q[1][0] == q[1][1] else 0), q[1][1] + (e if q[1][0] == q[1][1] else 0))] for v in (y, y + .05)] for u in (q[0][0] - (e if q[0][0] == q[0][1] else 0), q[0][1] + (e if q[0][0] == q[0][1] else 0))], slot, b=.012)
        g.boxes.append(("Balustrada", min(a[0], b[0]) - .04, max(a[0], b[0]) + .04, y, y + h, min(a[1], b[1]) - .04, max(a[1], b[1]) + .04))
    else:                       # wzdłuż Z po schodach
        dz, dy = b[1] - a[1], y1 - y; ang = math.atan2(dy, dz)
        g.ramps.append(("Porecz", V(a[0], (y + y1) / 2 + h / 2 + .10 * math.sin(ang), (a[1] + b[1]) / 2 + .10 * math.cos(ang)), (.06, h * math.cos(ang), math.hypot(dz, dy) - .50), ang, 0.0))


def stairs(g):
    old, iron = dict(MC.ST), dict(slot="@drewno_ciemne", bal="@zeliwo", pipe=True)
    N, x = 20, SX + .07
    # w górę: mahoń, mosiądz i czerwony chodnik
    MC.ST.clear(); MC.ST.update(la=M, pas=M, iron=GOLD, hand=M, riser=PANEL, soffit=PANEL)
    MC.run(g, SX, X1, SZ0, SZ1, Y0, Y1, N, "x0", tread=M, rail=False)
    d, r = (SZ1 - SZ0) / N, (Y1 - Y0) / N
    for i in range(N):
        z, y = SZ0 + i * d, Y0 + (i + 1) * r
        for a, b, q, e in ((SX + .26, X1 - .18, "@tk_bordo", .010), (SX + .29, SX + .33, GOLD, .012), (X1 - .25, X1 - .21, GOLD, .012)):
            g.box(a, b, y, y + e, z - .032, z + d, q, skip=("y0",)); g.box(a, b, y - r + .004, y + e, z - .032 - e, z - .025, q)
        F.sweep(g, [V(SX + .22, y - r + .026, z - .012), V(X1 - .14, y - r + .026, z - .012)], .013, GOLD, 8)
    k = (Y1 - Y0) / (SZ1 - SZ0); zc = SZ0 + 1.10 / k; sof = lambda z: Y0 + k * (z - SZ0) - .17        # od zc spód biegu jest wyżej niż poręcz
    for x_, n_ in ((SX, -1), (SX + .05, 1)):
        g.poly([V(x_, Y0, SZ0), V(x_, Y0, zc), V(x_, sof(zc), zc), V(x_, sof(SZ0 + .17 / k), SZ0 + .17 / k)], PANEL, V(n_, 0, 0))
    g.boxes.append(("Bok", SX, SX + .05, Y0, sof(zc), SZ0 + .35, zc))
    rail(g, (x, SZ0 + .05), (x, SZ1 - .05), Y0 + r * 1.1, Y1 + r * .2, .90)
    newel(g, x, SZ0 - .06, Y0, 1.12); newel(g, x, SZ1 + .06, Y1, 1.06)
    rail(g, (x - .07, zc), (x - .07, SZ1), Y0); newel(g, x - .07, zc, Y0, 1.0); newel(g, x - .07, SZ1 + .02, Y0, 1.02)
    # balustrada salonu wokół schodów i balkon nad holem
    rail(g, (SX - .05, SZ1 - .05), (SX - .05, SZ0 - .05), Y1); rail(g, (SX - .05, SZ0 - .05), (X1, SZ0 - .05), Y1); newel(g, SX - .05, SZ0 - .05, Y1); newel(g, SX - .05, SZ1 + .06, Y1)
    bx, bz = AX + .06, AZ + .06
    rail(g, (-bx, Z0), (-bx, bz), Y1); rail(g, (-bx, bz), (bx, bz), Y1); rail(g, (bx, bz), (bx, Z0), Y1)
    for q in (-bx, 0, bx):
        newel(g, q, bz, Y1)
    # do piwnicy: beton i żelazo, bok zabudowany cegłą
    MC.ST.clear(); MC.ST.update(la="@cegla", pas="@tasma", riser="@beton_gladki", soffit="@beton_gladki", iron="@zeliwo", hand="@drewno_ciemne")
    MC.run(g, SX, X1, SZ0, SZ1, YB, Y0, 19, "x0", tread="@beton_gladki", closed=True, rail=False)
    r = (Y0 - YB) / 19
    rail(g, (x, SZ0 + .05), (x, SZ1 - .05), YB + r * 1.1, Y0 + r * .2, .90, **iron); newel(g, x, SZ0 - .06, YB, 1.12, "@drewno_ciemne", "@drewno_ciemne")
    g.poly([V(SX, YB, SZ1), V(X1, YB, SZ1), V(X1, CB, SZ1), V(SX, CB, SZ1)], "@cegla", V(0, 0, 1)); g.solid(SX, X1, SZ1 - .06, SZ1, CB, YB, "PodSchodami")
    g.plane("x", X1, SZ0, SZ1, YB, CB, -1, [(-9, "@cegla")], [])
    MC.ST.clear(); MC.ST.update(old)


def bones(g):
    """Belki, słupy i pilastry: to, co trzyma sufit."""
    mah, gold = M, GOLD

    def beam(x0, x1, z0, z1, y, d=.17):
        g.uvrot = z1 - z0 > x1 - x0
        g.soft_hexa([[[V(a, b, c) for c in (z0, z1)] for b in (y - d, y)] for a in (x0, x1)], BEAM, b=.034)
        g.uvrot = False

    def column(x, z, y0, y1, r=.15):
        g.box(x - .24, x + .24, y0, y0 + .10, z - .24, z + .24, mah)
        F.lathe(g, (x, y0 + .10, z), (0, 1, 0), [(r + .06, 0), (r + .06, .05), (r + .02, .08), (r + .02, .85), (r + .05, .88), (r + .05, .94), (r, .97)], mah, 28)
        F.lathe(g, (x, y0 + 1.07, z), (0, 1, 0), [(r, 0), (r - .02, y1 - y0 - 1.45)], "@marmur", 28)
        F.lathe(g, (x, y1 - .38, z), (0, 1, 0), [(r - .02, 0), (r + .02, .02), (r, .05), (r + .02, .10), (r + .12, .22), (r + .12, .26)], gold, 28)
        g.box(x - .28, x + .28, y1 - .12, y1, z - .28, z + .28, mah); g.solid(x - r - .04, x + r + .04, z - r - .04, z + r + .04, y1, y0, "Slup")
    # parter: kratownica sufitu omija windę Zenona w rogu (-X, tył)
    for z in (AZ + .12, 1.75):
        beam(-5.55, SX, z - .12, z + .12, C0)
    for x in (-5.45, -AX - .12, AX + .12, 5.85):
        beam(x - .11, x + .11, Z0, Z1, C0, .15)
    for x in (-AX - .12, AX + .12):
        column(x, AZ + .12, Y0, C0 - .15)
    # salon: belki w poprzek i kasetony
    for x in (-6.10, -2.24, 2.24, 5.40):
        beam(x - .12, x + .12, Z0, Z1, C1, .20)
    for z in (-1.0, 1.7):
        beam(X0, X1, z - .10, z + .10, C1, .15)
    # pilastry na ścianach
    for y, c in ((Y0, C0), (Y1, C1)):
        for x in (-5.45, -AX - .12, AX + .12, 5.85) if y == Y0 else (-4.20, 3.85):
            g.box(x - .16, x + .16, y, c - .12, Z1 - .07, Z1, mah); g.box(x - .20, x + .20, c - .42, c - .30, Z1 - .11, Z1, gold)
    # piwnica: betonowe podciągi, wysoko (Czwarte bez windy ma 3 m)
    for x in (-4.30, 1.50):
        g.soft_hexa([[[V(a, b, e) for e in (ZB, Z1)] for b in (CB - .12, CB)] for a in (x - .17, x + .17)], "@beton_gladki", b=.03)


def lamps(g):
    warm = (1, .87, .70)
    for i, (x, z) in enumerate(((-6.9, -1.6), (-3.6, 1.2), (.2, 1.0), (4.0, .6))):
        g.light(f"LampaParter{i + 1}", x, C0, z, 1.9, 6.5, warm, "klosz")
    g.light("LampaHol", 0, C1, -2.3, 2.4, 9.0, warm, "wisz")
    for i, (x, z) in enumerate(((-7.2, .4), (-3.6, .6), (.4, 1.9), (4.2, .8))):
        g.light(f"LampaSalon{i + 1}", x, C1, z, 1.8, 6.5, (1, .89, .72), "wisz" if i else "klosz")
    for i, (x, z) in enumerate(((-6.4, .4), (-2.4, 1.6), (.4, -1.8), (4.2, .6), (7.6, -3.0))):
        g.light(f"LampaPiwnica{i + 1}", x, CB, z, 1.7, 6.0, (1, .84, .64), "zarowka")
    g.light("LampaSchody", 7.9, C1, .6, 1.4, 6.5, warm, "klosz")


def bryla(decor=True):
    g = MC.sculptor(Walk("kasyno"))
    m = g.mass(-OX, OX, OZ0, OZ1, 0, TOP, "@elewacja_bordo")
    shell_front(g, m); shell_back(g, m)
    interior(g); wainscot(g, Y0); wainscot(g, Y1); stairs(g); bones(g)
    if not decor:
        lamps(g)
    g.flat(-OX, OX, OZ0, OZ1, ROOF, TOP - ROOF, "concrete", "zinc")
    door_ramp(g, 0, OZ0, 2.70, Y0)
    # skrawek chodnika na działce: pod kasynem miasto nie ma swojego gruntu
    for x0, x1, z0, z1 in ((-9, 9, -4.5, OZ0), (-9, 9, OZ1, 4.5), (-9, -OX, OZ0, OZ1), (OX, 9, OZ0, OZ1)):
        g.poly([V(x0, 0, z0), V(x1, 0, z0), V(x1, 0, z1), V(x0, 0, z1)], "concrete", V(0, 1, 0)); g.solid(x0, x1, z0, z1, 0, -1.0, "Chodnik")
    for old in ("listwa_biala", "sciana_biala"):         # parapety, glify i listwy z klocków domów: tu z mahoniu
        g.mat.setdefault(M[1:], []).extend(g.mat.pop(old, []))
    extra, scripts = [], None
    if decor:
        import casino_decor
        extra, scripts = casino_decor.apply(g, m, sys.modules[__name__])
    g.zones = [(X0, X1, YB, CB, ZB, Z1), (X0, X1, Y0, C0, Z0, Z1), (X0, X1, Y1, C1, Z0, Z1)]
    g.foot = [-OX, OX, OZ0, OZ1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/kasyno.glb")
    os.makedirs(SCN, exist_ok=True)
    g.scene(f"{SCN}/kasyno.tscn", RES + "kasyno.glb", "Złota Kanapa", (2, 4, 3, 7), TOP + 1.2, weight=0.0, pickup=False, dest=False, extra=extra, scripts=scripts)
    with open(f"{SCN}/kasyno.tscn", encoding="utf8") as q:
        s = q.read()
    with open(f"{SCN}/kasyno.tscn", "w", encoding="utf8", newline="\n") as q:
        q.write(s.replace("res://scripts/houses/job_house.gd", "res://scripts/casino/casino_house.gd"))


if __name__ == "__main__":
    what = sys.argv[1:] or ["drzwi", "bryla"]
    if "drzwi" in what:
        leaves()
    if "bryla" in what:
        bryla()
    if "goly" in what:
        bryla(False)
