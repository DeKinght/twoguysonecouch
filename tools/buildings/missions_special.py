"""Budynki specjalne: rzadkie, dobrze płatne zlecenia. Uruchamiane przez missions.py."""
import math
import random

import numpy as np

import fittings as F
from geo import Facade, V
from missions import OUT, RES, SCN, R4, leaf_base, lever, thresholds
from missions_city import rosette, sculptor
from walkin import P, T, Walk


def leaves():
    # dwuskrzydłowe udające jedno: mahoń, mosiądz i witrażowe okienko
    for name, w, h, cell in (("drzwi_pogrzeb", 1.50, 2.45, 2), ("drzwi_salon_p", .95, 2.10, 6), ("drzwi_biuro_p", .95, 2.10, 7)):
        g, a, b = leaf_base(name)
        g.box(-.026, .026, 0, h, -w / 2, w / 2, "@drewno_mahon")
        for f in (a, b):
            f.o = f.o + f.n * .006
            s = f.u[2]
            F.rb(f, -w / 2 + .02, w / 2 - .02, .02, .22, 0, .006, "@zloto", .004)
            n = 2 if w > 1.2 else 1
            for i in range(n):
                u0, u1 = -w / 2 + .10 + i * (w - .10) / n, -w / 2 + (i + 1) * (w - .10) / n
                F.rb(f, u0, u1, .32, .98, 0, .012, "@drewno_ciemne", .010); F.rb(f, u0 + .06, u1 - .06, .38, .92, .008, .022, "@drewno_mahon", .012)
                F.rb(f, u0, u1, 1.18, h - .14, 0, .012, "@drewno_ciemne", .010)
                if n == 2:
                    q = u1 - u0 - .10; g.decal_on(f, (u0 + u1) / 2, 1.24, q, h - .14 - 1.30, 1 + i, 0, .0135, "pogrzeb")
                else:
                    F.rb(f, u0 + .06, u1 - .06, 1.24, h - .20, .008, .022, "@drewno_mahon", .012); g.decal_on(f, 0, 1.28, .60, .60, cell, 0, .024, "pogrzeb")
            if n == 2:
                F.rb(f, -.018, .018, .02, h - .02, 0, .020, "@zloto", .006)
            lever(f, s * (w / 2 - .07), 1.06, -s, "@zloto")
            for v in (.3, h - .3):
                F.lathe(g, f.P(-s * (w / 2 - .015), v - .06, .008), (0, 1, 0), [(0, 0), (.014, 0), (.014, .12), (0, .12)], "@zloto", 10)
        g.write(f"{OUT}/{name}.glb")


def column(g, x, z, y0, y1, r=.17, slot="@gips"):
    """Kolumna z kanelurami, bazą i głowicą."""
    g.box(x - r * 1.45, x + r * 1.45, y0, y0 + .10, z - r * 1.45, z + r * 1.45, slot)
    F.lathe(g, (x, y0 + .10, z), (0, 1, 0), [(r * 1.38, 0), (r * 1.42, .04), (r * 1.20, .08), (r * 1.18, .11), (r * 1.26, .14), (r * 1.02, .18), (r, .22), (r * .86, y1 - y0 - .42), (r * .98, y1 - y0 - .39), (r * .92, y1 - y0 - .35), (r * 1.10, y1 - y0 - .28), (r * 1.34, y1 - y0 - .20)], slot, 28)
    for i in range(14):
        t = math.tau * i / 14; e = V(math.cos(t), 0, math.sin(t))
        F.sweep(g, [V(x, y0 + .36, z) + e * r * .985, V(x, y1 - .36, z) + e * r * .86], .010, slot, 6)
    g.box(x - r * 1.45, x + r * 1.45, y1 - .10, y1, z - r * 1.45, z + r * 1.45, slot)
    g.boxes.append(("Kolumna", x - r, x + r, y0, y1, z - r, z + r))


def topiary(g, x, z, y, n=5):
    """Tuja strzyżona w kule, w donicy na lwich łapach."""
    F.lathe(g, (x, y, z), (0, 1, 0), [(0, 0), (.17, 0), (.18, .03), (.13, .08), (.15, .14), (.25, .36), (.28, .38), (.28, .44), (.23, .44), (.22, .38), (0, .38)], "@gips", 26)
    F.lathe(g, (x, y + .37, z), (0, 1, 0), [(0, .02), (.22, .0), (0, .03)], "@czekolada", 20)
    v = y + .44; r = .27; rr = random.Random(int(x * 100))
    F.sweep(g, [V(x, y + .38, z), V(x, y + 1.9, z)], .030, "@drewno_ciemne", 9)
    for i in range(n):
        g.ball(x, v + r * .8, z, r, r * .92, r, "tk_zielen", 24, 14)
        for k in range(46):
            t = k * 2.4; h = 1 - 2 * (k + .5) / 46; q = math.sqrt(1 - h * h); g.ball(x + r * .97 * q * math.cos(t), v + r * .8 + r * .90 * h, z + r * .97 * q * math.sin(t), .040, .034, .040, "tk_zielen" if rr.random() < .7 else "tk_oliwka", 6, 4)
        v += r * 1.42; r *= .78
    g.boxes.append(("Tuja", x - .25, x + .25, y, y + 1.9, z - .25, z + .25))


def crow(g, x, y, z, k=1.0):
    """Kruk w muszce: pracuje tu dłużej niż kierownik."""
    c = V(x, y, z); a = lambda *q: c + V(*q) * k
    g.loft([(a(.20, .20, 0), V(0, .003, 0), V(0, 0, .003)), (a(.12, .22, 0), V(.02 * k, .07 * k, 0), V(0, 0, .07 * k)), (a(0, .26, 0), V(.03 * k, .115 * k, 0), V(0, 0, .105 * k)), (a(-.10, .33, 0), V(.05 * k, .09 * k, 0), V(0, 0, .085 * k)), (a(-.15, .40, 0), V(.055 * k, .055 * k, 0), V(0, 0, .065 * k))], "bl_czarna", 20)
    g.ball(*a(-.17, .47, 0), .080 * k, .075 * k, .072 * k, "bl_czarna", 20, 12)
    g.loft([(a(-.22, .47, 0), V(0, .034 * k, 0), V(0, 0, .030 * k)), (a(-.30, .455, 0), V(0, .020 * k, 0), V(0, 0, .018 * k)), (a(-.355, .43, 0), V(0, .003, 0), V(0, 0, .003))], "zolty", 14)
    for s in (-1, 1):
        g.ball(*a(-.205, .495, s * .052), .020 * k, .022 * k, .014 * k, "bl_biala", 14, 9); g.ball(*a(-.215, .495, s * .062), .009 * k, .010 * k, .006 * k, "czarny", 10, 7)
        g.loft([(a(-.08, .34, s * .085), V(0, .055 * k, 0), V(0, 0, .018 * k)), (a(.06, .27, s * .105), V(0, .065 * k, 0), V(0, 0, .018 * k)), (a(.20, .20, s * .075), V(0, .035 * k, 0), V(0, 0, .012 * k)), (a(.30, .15, s * .04), V(0, .004, 0), V(0, 0, .003))], "fortepian", 14)
        F.sweep(g, [a(-.01, .17, s * .04), a(-.02, .02, s * .045)], .009 * k, "@zolty", 7)
        for q in (-1, 0, 1):
            F.sweep(g, [a(-.02, .02, s * .045), a(-.075, .008, s * .045 + q * .028)], .007 * k, "@zolty", 6)
        g.loft([(a(-.215, .375, 0), V(0, .012 * k, 0), V(.010 * k, 0, 0)), (a(-.215, .378, s * .045), V(0, .030 * k, 0), V(.012 * k, 0, 0)), (a(-.205, .378, s * .062), V(0, .026 * k, 0), V(.008 * k, 0, 0))], "bl_czerwona", 12)
    g.ball(*a(-.222, .375, 0), .013 * k, .014 * k, .013 * k, "bl_czerwona", 12, 8)


def pogrzebowy():
    """"Ostatni Przystanek": biały dworek pod ciemnym dachem, portyk, witraże i kruk na wieżyczce."""
    g = sculptor(Walk("dom_pogrzebowy"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, B = .16, 3.75, 4.15
    m = g.mass(x0, x1, z0, z1, 0, B, "plaster")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "stone"); f.zone(.62, "plaster")
        for a, b in (((-f.w / 2 - .03, -1.24), (.44, f.w / 2 + .03)) if f is n else ((-f.w / 2 - .03, f.w / 2 + .03),)):
            f.box(a, b, .60, .68, -.02, .05, "trim")
        f.box(-f.w / 2 - .04, f.w / 2 + .04, B - .42, B - .02, -.02, .08, "trim"); f.dentils(B - .52, d=.10, h=.10)
        f.quoins(.70, B - .55, w=.36, d=.04)
    k = dict(fr="frame_brown", sill="trim", rev="trim", sur="trim", sw=.10)
    n.door(-.40, 1.50, 2.45, y, light=.45, fr="frame_brown", rev="trim", leaf="drzwi_pogrzeb", hinge=1, lamp=False, name="Wejscie")
    wins = [(n, 7.2, 1.10), (n, 2.95, 1.10), (n, -4.55, 1.7), (n, -7.35, 1.5), (s, -7.0, 1.10), (s, -4.4, 1.10), (s, -1.8, 1.10), (s, 4.6, 1.3), (s, 7.2, 1.3), (m.w, 1.9, 1.10), (m.w, -2.3, 1.10), (m.e, .6, 1.3)]
    for f, u, w in wins:
        tall = w == 1.10
        f.win(u, y + (.75 if tall else .95), w, 2.15 if tall else 1.65, nx=1 if tall else 2, **k)
        v = y + (.75 + 2.15 if tall else .95 + 1.65) + .10
        f.box(u - w / 2 - .20, u + w / 2 + .20, v, v + .07, 0, .13, "trim")
        F.lathe(g, f.P(u, v + .03, .03), f.n, [(.13, 0), (.14, .02), (.10, .05), (0, .07)], "@gips", 22)
        if tall:                                                         # witraż w dwóch kwaterach, z obu stron
            cell = 1 if round(abs(u) * 10) % 2 else 2
            for q in range(2):
                for d_ in (-.128, -.172):
                    ff = Facade(g, f.P(0, 0, d_), f.n if d_ > -.15 else -f.n, 1, 0, 4, "white")
                    g.decal_on(ff, u if d_ > -.15 else -u, y + .80 + q * 1.03, .96, 1.02, cell, 0, 0, "pogrzeb")
    # portyk
    px, pz = .40, z0 - 1.32
    g.box(px - 1.95, px + 1.95, 0, y - .02, pz - .28, z0 + .02, "stone"); g.slab(px - 1.95, px + 1.95, 0, y - .02, pz - .28, z0, name="Portyk")
    g.box(px - 1.2, px + 1.2, y - .02, y, pz - .20, z0, "@tk_bordo")
    for q in (-1.62, 1.62):
        column(g, px + q, pz, y - .02, 3.28); column(g, px + q, z0 - .24, y - .02, 3.28)
    g.box(px - 1.98, px + 1.98, 3.28, 3.62, pz - .30, z0 + .02, "trim"); g.box(px - 2.08, px + 2.08, 3.62, 3.72, pz - .40, z0 + .02, "trim")
    g.box(px - 1.5, px + 1.5, 3.262, 3.28, pz + .1, z0 - .1, "lamp", "d")
    A = [V(px - 2.08, 3.72, pz - .30), V(px + 2.08, 3.72, pz - .30), V(px, 4.72, pz - .30)]
    g.poly(A, "plaster", V(0, 0, -1))
    for a, b in ((A[0], A[2]), (A[2], A[1])):                                # dach i gzymsy frontonu
        d = b - a; nn = F.unit(V(-d[1], d[0], 0)); nn = nn if nn[1] > 0 else -nn
        g.hexa([[[p + nn * h + V(0, 0, zz) for zz in (-.14, 1.55 + (p[1] - 3.72) * .95)] for h in (-.02, .10)] for p in (a - F.unit(d) * (.10 if a[1] < 4 else 0), b + F.unit(d) * (.10 if b[1] < 4 else 0))], "shingle")
        g.hexa([[[p + nn * h + V(0, 0, zz) for zz in (-.16, .02)] for h in (-.10, .0)] for p in (a, b)], "trim")
    ft = Facade(g, V(px, 0, pz - .30), V(0, 0, -1), 1, 0, 5, "trim")
    F.lathe(g, ft.P(0, 4.12, 0), ft.n, [(.30, 0), (.32, .03), (.27, .06), (.25, .03)], "@zloto", 34); F.lathe(g, ft.P(0, 4.12, .005), ft.n, [(.26, .02), (0, .025)], "@papier", 30)       # zegar, zawsze za pięć dwunasta
    for i in range(12):
        t = math.tau * i / 12; F.lathe(g, ft.P(.205 * math.sin(t), 4.12 + .205 * math.cos(t), .028), ft.n, [(.016 if i % 3 == 0 else .009, 0), (0, .003)], "@czarny", 10)
    for t, L, w in ((math.radians(-2.5), .13, .012), (math.radians(-30), .19, .008)):
        F.sweep(g, [ft.P(0, 4.12, .034), ft.P(L * math.sin(t), 4.12 + L * math.cos(t), .034)], w, "@czarny", 8)
    for q in (-1, 1):                                                     # lampiony przy drzwiach
        o = n.P(-.40 + q * 1.22, 2.05, 0); F.sweep(g, [o, o + V(0, .10, -.10), o + V(0, .06, -.20)], .016, "@bl_czarna", 8)
        F.lathe(g, o + V(0, -.28, -.20), (0, 1, 0), [(0, 0), (.05, 0), (.075, .03), (.075, .04)], "@bl_czarna", 12); F.lathe(g, o + V(0, -.24, -.20), (0, 1, 0), [(.066, 0), (.082, .20)], "@klosz", 12); F.lathe(g, o + V(0, -.04, -.20), (0, 1, 0), [(.10, 0), (.10, .012), (.03, .07), (.015, .11), (0, .12)], "@bl_czarna", 12)
    n.box(3.95, 6.20, 1.22, 2.72, .02, .07, "metal_dark"); g.decal_on(n, 5.08, .86, 2.22, 2.22, 0, 0, .076, "pogrzeb")
    g.decal_on(n, -2.55, 1.30, .62, .62, 3, .02, .012, "pogrzeb"); g.decal_on(n, -6.0, 1.05, .95, .95, 4, -.03, .012, "pogrzeb")
    topiary(g, -2.10, z0 - .55, 0); topiary(g, 2.95, z0 - .55, 0)
    for x in (-5.08, 5.95):                                              # rabaty z bratkami pod ścianą
        g.box(x - 1.1, x + 1.1, 0, .16, z0 - .50, z0 - .02, "stone"); g.box(x - 1.04, x + 1.04, .16, .18, z0 - .44, z0 - .06, "@czekolada"); g.boxes.append(("Rabata", x - 1.1, x + 1.1, 0, .18, z0 - .50, z0)); r = random.Random(int(x * 9))
        for i in range(34):
            a, b = x - .96 + 1.92 * ((i * .618) % 1), z0 - .40 + .30 * r.random(); h = .22 + r.random() * .08
            F.sweep(g, [V(a, .17, b), V(a, h, b)], .006, "@tk_zielen", 5)
            for j in range(5):
                t = math.tau * j / 5 + i; g.ball(a + .024 * math.cos(t), h + .004, b + .024 * math.sin(t), .020, .009, .020, ("tk_fiolet", "bl_biala", "zolty")[i % 3], 8, 5)
            g.ball(a, h + .010, b, .010, .008, .010, "zolty" if i % 3 != 2 else "tk_fiolet", 7, 5); g.ball(a + .03, .19, b + .02, .036, .014, .024, "tk_zielen", 8, 5)
    # dach z wieżyczką
    g.hip(x0, x1, z0, z1, B, 2.15, eave=.42, slot="shingle", soffit="trim")
    tx, tz, ty = .40, .80, B + 1.95
    g.box(tx - .62, tx + .62, ty - .7, ty + .95, tz - .62, tz + .62, "plaster"); g.box(tx - .72, tx + .72, ty + .95, ty + 1.06, tz - .72, tz + .72, "trim"); g.box(tx - .70, tx + .70, ty + .10, ty + .20, tz - .70, tz + .70, "trim")
    for nn in ((0, 0, -1), (0, 0, 1), (1, 0, 0), (-1, 0, 0)):
        f = Facade(g, V(tx, 0, tz) + V(*nn) * .62, V(*nn), 1, 0, 9, "white")
        for i in range(7):
            F.rb(f, -.30, .30, ty + .30 + i * .08, ty + .345 + i * .08, 0, .04, "@drewno_ciemne", .006)
        F.rb(f, -.36, -.30, ty + .26, ty + .88, 0, .05, "@gips", .006); F.rb(f, .30, .36, ty + .26, ty + .88, 0, .05, "@gips", .006)
    top = V(tx, ty + 2.15, tz); q = [V(tx + a * .82, ty + 1.05, tz + b * .82) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for a, b in zip(q, q[1:] + q[:1]):
        g.poly([a, b, top], "shingle", (a + b) / 2 - V(tx, ty + .6, tz)); g.ridge(a, top, "shingle")
    F.lathe(g, top - V(0, .06, 0), (0, 1, 0), [(.05, 0), (.03, .06), (.07, .12), (.07, .16), (.02, .22), (.02, .42), (0, .44)], "@zloto", 18)
    crow(g, 3.35, B + 2.13, .80, 1.55); crow(g, px - .15, 4.80, pz - .1, 1.1)
    g.chimney(-5.6, 1.9, B + .9, B + 3.0)
    funeral_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/dom_pogrzebowy.glb")
    g.mission = {"mission_title": "Ostatnia Przeprowadzka", "mission_pay": 1.6, "mission_time": 1.15, "district": 1,
                 "mission_text": "Zakład pogrzebowy zmienia adres. Trumny są puste, prawie na pewno. Nieście je równo jak tacę z rosołem: przechylicie i wieko się otwiera, a klient to widzi."}
    g.scene(f"{SCN}/dom_pogrzebowy.tscn", RES + "dom_pogrzebowy.glb", "dom pogrzebowy", (1, 4, 0, 9), B + 4.4, weight=.5, walk=(px - 1.0, px + 1.0, -4.5, pz - .28))


def pew(g, x, z0, z1, y):
    """Ława przodem do zachodu (−X): rzeźbione boki, siedzisko z poduchą, półka na chusteczki."""
    for z in (z0, z1):
        g.soft_hexa([[[V(x + a, y + (0 if q == 0 else (.62 if a < 0 else .96)), z + b * .030) for b in (-1, 1)] for q in (0, 1)] for a in (-.26, .24)], "@drewno_mahon", b=.012)
        F.lathe(g, (x + .22, y + .93, z - .035), (0, 0, 1), [(0, 0), (.065, 0), (.075, .012), (.075, .058), (.065, .070), (0, .070)], "@drewno_mahon", 20)
    L0, L1 = z0 + .03, z1 - .03
    g.soft_hexa([[[V(x + a, y + b, z) for z in (L0, L1)] for b in (.41, .45)] for a in (-.22, .20)], "@drewno_mahon", b=.008)
    g.soft_hexa([[[V(x + a, y + b, z) for z in (L0 + .03, L1 - .03)] for b in (.45, .50)] for a in (-.21, .13)], "@sk_bordo", b=.018)
    g.soft_hexa([[[V(x + .155 + (.075 if q else 0) + a, y + (.90 if q else .46), z) for z in (L0, L1)] for q in (0, 1)] for a in (0, .035)], "@drewno_mahon", b=.008)
    g.soft_hexa([[[V(x + a, y + b, z) for z in (L0, L1)] for b in (.66, .685)] for a in (.215, .34)], "@drewno_ciemne", b=.006)
    zc = z0 + (z1 - z0) * .3
    g.box(x + .235, x + .325, y + .686, y + .745, zc - .09, zc + .09, "@bl_blekit"); g.loft([(V(x + .28, y + .742, zc), V(.022, 0, 0), V(0, 0, .040)), (V(x + .285, y + .79, zc + .01), V(.012, 0, 0), V(0, 0, .055)), (V(x + .275, y + .83, zc - .005), V(.002, 0, 0), V(0, 0, .030))], "tk_biel", 12)      # chusteczki
    g.boxes += [("Lawa", x - .26, x + .24, y, y + .50, z0 - .03, z1 + .03), ("LawaOparcie", x + .13, x + .26, y, y + .95, z0 - .03, z1 + .03)]


def drape(g, ax, c, side, a0, a1, y0, y1, slot="tk_bordo", tie=None, amp=.035, fold=.17, d0=.05):
    """Ciężka kotara w fałdach przy ścianie; tie = (wysokość, w którą stronę) - upięcie."""
    f = g.on_wall(ax, c, side, 0)
    s = f.u[0] if ax == "z" else f.u[2]
    m = max(8, int((a1 - a0) / .035)); rows = 13
    def pt(i, j):
        u = i / m; v = j / (rows - 1); a = a0 + (a1 - a0) * u; h = y0 + (y1 - y0) * v; d = d0 + amp * (1 + math.sin(u * (a1 - a0) / fold * math.tau)) * .5
        if tie:
            q = math.exp(-((h - tie[0]) / .55) ** 2) * .62 + (.35 if h < tie[0] else 0) * (1 - math.exp(-((h - tie[0]) / .55) ** 2)); e = a0 if tie[1] < 0 else a1
            a = a + (e - a) * q
        return f.P(a * s, h, d)
    G = [[pt(i, j) for j in range(rows)] for i in range(m + 1)]
    N = [[F.unit(np.cross(G[min(i + 1, m)][j] - G[max(i - 1, 0)][j], G[i][min(j + 1, rows - 1)] - G[i][max(j - 1, 0)])) for j in range(rows)] for i in range(m + 1)]
    N = [[q if np.dot(q, f.n) > 0 else -q for q in r] for r in N]
    for i in range(m):
        for j in range(rows - 1):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            g.poly([G[a][b] for a, b in k], "@" + slot, sum(N[a][b] for a, b in k), normals=[N[a][b] for a, b in k])
    if tie:
        e = (a0 if tie[1] < 0 else a1); g.ball(*f.P(e * s + (.12 if tie[1] < 0 else -.12) * s, tie[0], .09), .05, .05, .05, "zloto", 14, 9)
        F.sweep(g, [f.P((e - tie[1] * .02) * s, tie[0] + .02, .02), f.P((e - tie[1] * .16) * s, tie[0], .13), f.P((e - tie[1] * .34) * s, tie[0] + .02, .08)], .018, "@zloto", 9)


def chandelier(g, name, x, z, c, y, e=2.0, r=7.0):
    """Żyrandol: mosiężny trzon, osiem świec i sznury kryształków."""
    h = c - y - 2.35; o = V(x, c - h, z)
    rosette(g, x, z, c, .42)
    F.sweep(g, [V(x, c, z), o + V(0, .35, 0)], .012, "@zloto", 8)
    F.lathe(g, o - V(0, .10, 0), (0, 1, 0), [(0, 0), (.02, .01), (.05, .05), (.03, .09), (.045, .16), (.09, .22), (.05, .28), (.025, .34), (.03, .46), (0, .48)], "@zloto", 20)
    q = []
    for i in range(8):
        t = math.tau * i / 8; d = V(math.cos(t), 0, math.sin(t))
        g.snake([o + d * .03 + V(0, .10, 0), o + d * .22 + V(0, -.02, 0), o + d * .42 + V(0, .06, 0), o + d * .44 + V(0, .16, 0)], [.014, .013, .012, .012], "zloto", 10)
        p = o + d * .44 + V(0, .16, 0); q.append(p)
        F.lathe(g, p, (0, 1, 0), [(0, 0), (.03, .006), (.045, .016), (.04, .018), (.016, .012), (.016, .13), (0, .13)], "@zloto", 14); F.lathe(g, p + V(0, .03, 0), (0, 1, 0), [(.015, 0), (.015, .09), (0, .09)], "@wosk", 12); g.ball(*(p + V(0, .145, 0)), .013, .026, .013, "swiatlo", 10, 8)
        for j in range(3):
            g.ball(*(p - V(0, .03 + j * .035, 0)), .012 - j * .002, .015 - j * .002, .012 - j * .002, "bl_blekit", 8, 6)
    for a, b in zip(q, q[1:] + q[:1]):
        for k in range(1, 8):
            t = k / 8; g.ball(*(a + (b - a) * t - V(0, .11 * 4 * t * (1 - t), 0)), .010, .010, .010, "bl_blekit", 7, 5)
    g.lamps.append((name, x, c - h - .15, z, e, r, (1, .82, .60)))


def funeral_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T
    hx, sx, mz = 1.94, 2.06, 1.32
    g.inner_door("DrzwiSalon", "x", (hx + sx) / 2, -.95, y, .95, 2.10, leaf="drzwi_salon_p", hinge=1, swing=1, slot="@drewno_mahon")
    g.inner_door("DrzwiBiura", "x", (hx + sx) / 2, 3.30, y, .95, 2.10, leaf="drzwi_biuro_p", hinge=-1, swing=1, slot="@drewno_mahon")
    g.room(R4(X0, hx, Z0, Z1), y, c, "@sciana_krem", "@podloga_marmur", skirt=None, lower=(1.05, "@boazeria"), crown="@gips")
    g.room(R4(sx, X1, Z0, mz - P / 2), y, c, "@sciana_sliwka", "@jodelka", skirt="@drewno_mahon", crown="@gips")
    g.room(R4(sx, X1, mz + P / 2, Z1), y, c, "@sciana_miod", "@wykladzina", skirt="@drewno_mahon")
    thresholds(g, "@zloto")
    g.slab(x0 + .05, x1 - .05, 0, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .2, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .008, "pogrzeb")
    # sala ceremonii: dywan, podest, kotary, atrapa organów
    za = .80
    g.box(-6.0, 1.70, y, y + .012, za - .62, za + .62, "@tk_bordo")
    for s in (-1, 1):
        g.box(-6.0, 1.70, y, y + .014, za + s * .56 - .02, za + s * .56 + .02, "@zloto")
    g.box(X0, -6.0, y, y + .13, -1.05, 2.65, "@drewno_ciemne"); g.box(X0, -6.0, y + .13, y + .142, -1.0, 2.60, "@tk_bordo"); g.slab(X0, -6.0, y, y + .14, -1.05, 2.65, name="Podest")
    for a, b, s in ((-1.45, -.10, -1), (1.70, 3.05, 1)):
        drape(g, "x", X0, 1, a, b, y + .02, y + 3.05, tie=(y + 1.35, s))
    f = g.on_wall("x", X0, 1, 0); su = f.u[2]
    for i in range(12):                                                  # lambrekin
        a = -1.55 + i * .392; L = lambda t: f.P((a + .392 * t) * su, y + 3.18 - .30 * math.sin(math.pi * t) ** .8 if 0 < t < 1 else y + 3.18, .15)
        for j in range(8):
            t0, t1 = j / 8, (j + 1) / 8
            p, q = f.P((a + .392 * t0) * su, y + 3.42, .15), f.P((a + .392 * t1) * su, y + 3.42, .15); g.poly([L(t0), L(t1), q, p], "@tk_bordo", f.n)
        F.sweep(g, [L(j / 8) for j in range(9)], .014, "@zloto", 7)
    g.box(X0, X0 + .19, y + 3.40, y + 3.50, -1.60, 3.20, "@drewno_mahon")
    hs = [1.45, 1.72, 1.95, 2.12, 2.20, 2.12, 1.95, 1.72, 1.45]             # piszczałki nad katafalkiem
    for i, h in enumerate(hs):
        zz = za + (i - 4) * .155
        F.lathe(g, (X0 + .13, y + 1.05, zz), (0, 1, 0), [(0, 0), (.018, 0), (.062, .16), (.062, h), (.055, h), (.054, h - .02), (0, h - .02)], "@zloto" if i % 2 == 0 else "@stal", 18); F.rb(Facade(g, V(X0 + .192, 0, zz), V(1, 0, 0), 1, 0, 1, "white"), -.020, .020, y + 1.24, y + 1.27, -.004, .002, "@czarny", .001)
    g.box(X0, X0 + .24, y + .92, y + 1.06, za - .78, za + .78, "@drewno_mahon"); g.boxes.append(("Piszczalki", X0, X0 + .24, y, y + 3.2, za - .78, za + .78)); g.box(X0, X0 + .18, y + .14, y + .92, za - .70, za + .70, "@boazeria")
    for i in range(4):
        px = -4.70 + i * 1.02
        pew(g, px, Z0 + .30, za - .78, y); pew(g, px, za + .78, Z1 - .30, y)
    # mównica z mikrofonem
    lx, lz = -6.55, 2.30; ly = y + .14
    g.soft_hexa([[[V(lx + a * (1 if q else .8), ly + q * 1.02 + (.10 if q and a < 0 else 0) * 0, lz + b * (1 if q else .8)) for b in (-.24, .24)] for q in (0, 1)] for a in (-.19, .19)], "@drewno_mahon", b=.015)
    g.soft_hexa([[[V(lx + a, ly + 1.02 + (.13 if a > 0 else 0) + q * .03, lz + b) for b in (-.28, .28)] for q in (0, 1)] for a in (-.22, .22)], "@drewno_ciemne", b=.008); g.boxes.append(("Mownica", lx - .2, lx + .2, y, ly + 1.1, lz - .26, lz + .26))
    F.sweep(g, [V(lx + .18, ly + 1.17, lz + .15), V(lx + .16, ly + 1.34, lz + .12), V(lx + .04, ly + 1.42, lz + .06)], .007, "@bl_czarna", 7); g.ball(lx + .02, ly + 1.43, lz + .05, .030, .026, .026, "bl_czarna", 14, 9)
    fm = Facade(g, V(lx + .192, 0, lz), V(1, 0, 0), 1, 0, 1, "white"); F.lathe(g, fm.P(0, ly + .60, 0), fm.n, [(.11, 0), (.12, .010), (.09, .02), (0, .022)], "@zloto", 26)
    chandelier(g, "ZyrandolPrzod", -4.6, za, c, y, 2.0, 7.0); chandelier(g, "ZyrandolTyl", -.6, za, c, y, 1.7, 6.5)
    g.lamps.append(("SwiatloPodest", -7.3, y + 2.7, za, 1.1, 4.0, (1, .70, .45)))
    D("z", Z0, 1, -.95, 1.35, .58, 8, .02); D("x", hx, -1, 1.20, 1.35, .60, 14, -.02); D("z", Z1, -1, .9, 1.40, .55, 15, .03); D("x", hx, -1, 2.35, 1.40, .55, 5, .02)
    g.switch("z", Z0, 1, 1.62, y)
    # salon: postumenty, regał z urnami, ceny
    for i, x in enumerate((3.85, 5.65)):
        g.box(x - .42, x + .42, y, y + .05, -2.42, -.27, "@bl_czarna"); g.soft_hexa([[[V(x + a, y + b, zz) for zz in (-2.37, -.32)] for b in (.05, .46)] for a in (-.38, .38)], "@drewno_biale", b=.012); g.box(x - .40, x + .40, y + .46, y + .48, -2.39, -.30, "@satyna")
        g.boxes.append((f"Postument{i}", x - .42, x + .42, y, y + .48, -2.42, -.27)); fp = Facade(g, V(x, y, -.318), V(0, 0, 1), 1, 0, 1, "white"); g.decal_on(fp, 0, .04, .44, .44, 10 if i == 0 else 13, 0, .010, "pogrzeb")
        g.lamps.append((f"Punktowe{i}", x, c - .5, -1.32, 1.1, 3.6, (1, .88, .70)))
        for q in (-.7, .7):
            F.lathe(g, (x, c, -1.32 + q), (0, -1, 0), [(.07, 0), (.075, .01), (.055, .10), (.050, .10)], "@zloto", 18); F.lathe(g, (x, c - .095, -1.32 + q), (0, -1, 0), [(.050, 0), (0, .004)], "@klosz", 16)
    zb = mz - P / 2
    for v in (.45, .95, 1.55, 2.05):                                      # regał na urny
        g.soft_hexa([[[V(x, y + v + q, zz) for zz in (zb - .36, zb - .005)] for q in (-.035, 0)] for x in (4.05, 7.05)], "@drewno_mahon", b=.006)
    for x in (4.05, 5.05, 6.05, 7.05):
        g.soft_hexa([[[V(x + a, y + v, zz) for zz in (zb - .37, zb - .005)] for v in (0, 2.40)] for a in (-.022, .022)], "@drewno_mahon", b=.006)
    g.soft_hexa([[[V(x, y + v, zz) for zz in (zb - .42, zb)] for v in (2.38, 2.48)] for x in (3.98, 7.12)], "@drewno_ciemne", b=.012); g.boxes.append(("RegalUrny", 4.03, 7.07, y, y + .95, zb - .37, zb)); g.boxes.append(("RegalUrnyGora", 4.03, 7.07, y + 1.52, y + 2.45, zb - .37, zb))
    r = random.Random(21)
    for v in (.45, 1.55, 2.05):
        for i in range(7):
            x = 4.32 + i * .42 + r.uniform(-.03, .03)
            if min(abs(x - q) for q in (5.05, 6.05)) < .13 or (v == 2.05 and i % 2):
                continue
            k = r.uniform(.075, .10); s_ = ("@bl_niebieska", "@gips", "@bl_mieta", "@zloto", "@tk_lila", "@fortepian", "@bl_czerwona")[r.randrange(7)]; o = (x, y + v, zb - .19)
            F.lathe(g, o, (0, 1, 0), [(0, 0), (k * .7, 0), (k * .55, .03), (k, .11), (k * .98, .17), (k * .55, .215), (k * .62, .235), (k * .62, .245), (k * .3, .275), (k * .14, .285), (k * .2, .305), (0, .32)], s_, 20)
            F.lathe(g, (x, y + v + .10, zb - .19), (0, 1, 0), [(k * 1.0, 0), (k * 1.03, .008), (k * 1.0, .016)], "@zloto", 20)
    D("z", Z0, 1, 5.95, 1.35, .62, 3, -.02); D("x", X1, -1, -.90, 1.55, .70, 4, .04)
    g.light("LampaSalon", 7.3, c, -.6, 1.2, 5.0, (1, .84, .62), style="wisz"); g.switch("x", sx, 1, -.20, y)
    # biuro
    g.light("LampaBiuro", 5.4, c, 2.7, 1.5, 6.0, (1, .86, .62), style="wisz"); g.switch("x", sx, 1, 2.62, y); g.radiator("z", Z1, -1, 4.6, y, 1.2)
    D("x", X1, -1, 2.7, 1.45, .60, 5, .02)
    fb = g.on_wall("z", mz + P / 2, 1, 5.2)                               # dyplomy: Pracownik Miesiąca, wciąż ten sam
    for i in range(3):
        u = (-.75 + i * .75) * fb.u[0]
        F.rb(fb, u - .24, u + .24, y + 1.45, y + 2.03, 0, .025, "@zloto", .010); F.rb(fb, u - .20, u + .20, y + 1.49, y + 1.99, .02, .028, "@papier", .002); g.ball(*fb.P(u, y + 1.74, .03), .075, .095, .012, "skora_twarz", 18, 10); g.ball(*fb.P(u, y + 1.84, .034), .080, .030, .012, "czarny", 16, 8)
        for q in (-1, 1):
            F.sweep(g, [fb.P(u + q * .045, y + 1.752, .043), fb.P(u + q * .018, y + 1.748, .044)], .005, "@czarny", 6)
        F.sweep(g, [fb.P(u - .03, y + 1.70 + (0 if i < 2 else .008), .042), fb.P(u, y + 1.695, .044), fb.P(u + .03, y + 1.70, .042)], .004, "@bl_czerwona", 6); F.rb(fb, u - .10, u + .10, y + 1.52, y + 1.57, .028, .031, "@zloto", .002)
    q = g.slot; py = y + .14
    q("Katafalk", "m_katafalk", -7.35, py, za, 90); q("TrumnaGlowna", "m_trumna", -7.35, py, za, 90, "Katafalk")
    q("KandelabrL", "m_kandelabr", -6.45, py, -.62, 90); q("KandelabrP", "m_kandelabr", -8.15, py, 2.25, 90)
    q("WieniecA", "m_wieniec", -8.05, y, -1.75, 90); q("WieniecB", "m_wieniec", -6.55, y, -1.90, 40)
    q("Fisharmonia", "m_fisharmonia", -7.65, y, Z1 - .36, 180); q("Zegar", "m_zegar", -.75, y, Z1 - .32, 180); q("Kwietnik", "m_kwietnik", 1.45, y, Z1 - .45, 180); q("Parasole", "m_parasole", 1.62, y, Z0 + .35)
    q("TrumnaDab", "m_trumna", 3.85, y + .48, -1.35, 90, only=("trumna_debowa",)); q("TrumnaTurbo", "m_trumna", 5.65, y + .48, -1.35, 90, only=("trumna_turbo",))
    for i, x in enumerate((4.55, 5.55, 6.55)):
        q(f"Urna{i + 1}", "m_urna", x, y + .95, zb - .20, 180)
    q("Aniol", "m_aniol", 8.12, y, .62, 235); q("Nagrobek", "m_nagrobek", 7.95, y, -1.85, 300)
    q("Biurko", "biurko_drewniane", 6.6, y, 2.75, 180); q("Fotel", "fotel_biurowy", 6.6, y, 3.55, 180); q("Maszyna", "m_maszyna_pisania", 6.6, y, 2.75, 180, "Biurko"); q("Krzeslo", "m_krzeslo", 6.1, y, 1.90, 0)
    q("Kanapa", "m_chesterfield", 3.45, y, Z1 - .62, 180); q("Akta", "szafka_na_dokumenty", 8.10, y, 3.62, 180); q("Globus", "m_globus", 8.2, y, 1.90, 270)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


BUILD = {"dom_pogrzebowy": pogrzebowy}
