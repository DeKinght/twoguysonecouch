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
    gym_leaves()
    zoo_leaves()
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


def gym_leaves():
    # czarna rama, szyba z hantlem zamiast klamki
    for name, w, h, glass in (("drzwi_silownia", 1.60, 2.45, True), ("drzwi_szatnia_s", .95, 2.10, False)):
        g, a, b = leaf_base(name)
        fr = "@bl_czarna"
        g.box(-.024, .024, 0, h, -w / 2, -w / 2 + .10, fr); g.box(-.024, .024, 0, h, w / 2 - .10, w / 2, fr)
        g.box(-.024, .024, 0, .28, -w / 2 + .1, w / 2 - .1, fr); g.box(-.024, .024, h - .12, h, -w / 2 + .1, w / 2 - .1, fr)
        g.box(-.006, .006, .28, h - .12, -w / 2 + .1, w / 2 - .1, "@szyba" if glass else "@tk_zielen")
        for f in (a, b):
            s = f.u[2]
            if glass:
                g.decal_on(f, -s * .10, 1.45, .62, .62, 0, 0, -.012, "silownia")
            else:
                g.decal_on(f, 0, 1.22, .66, .66, 8, 0, -.012, "silownia"); [F.rb(f, -.30, .30, .36 + i * .06, .395 + i * .06, -.016, .004, fr, .006) for i in range(9)]
            F.rb(f, -w / 2 + .03, w / 2 - .03, .03, .20, 0, .006, "@stal", .004)
            u = s * (w / 2 - .05); q = f.P(u, 1.10, .075)                 # klamka-hantel
            for v in (.90, 1.30):
                F.sweep(g, [f.P(u, v, 0), f.P(u, v, .075)], .012, "@chrom", 8)
            F.lathe(g, f.P(u, .80, .075), (0, 1, 0), [(0, 0), (.044, 0), (.050, .008), (.050, .062), (.044, .070), (.016, .072), (.016, .528), (.044, .530), (.050, .538), (.050, .592), (.044, .600), (0, .600)], "@chrom", 18)
        g.write(f"{OUT}/{name}.glb")


def giant_dumbbell(g, f, u, v, d, k=1.0, bend=.10):
    """Hantel na pół elewacji, z gryfem ugiętym pod własnym ciężarem."""
    q = [f.P(u + a * 1.55 * k, v - abs(a) ** 2 * bend * k * 3, d) for a in np.linspace(-1, 1, 13)]
    F.sweep(g, q, .10 * k, "@chrom", 18)
    for i in range(9):
        a = (i - 4) * .11; F.lathe(g, f.P(u + a * 1.55 * k - .02, v - a * a * bend * k * 3, d), tuple(f.u), [(.10 * k, 0), (.118 * k, .01), (.118 * k, .03), (.10 * k, .04)], "@stal", 18)
    for s in (-1, 1):
        ax = F.unit(f.u * s + V(0, -bend * 1.5, 0)); o = f.P(u + s * 1.02 * k, v - .44 * bend * k * 3, d); t = 0
        for r, w, sl in ((.98, .30, "@guma"), (.80, .24, "@bl_czerwona"), (.58, .18, "@zolty")):
            r *= k; w *= k
            F.lathe(g, o + ax * t, tuple(ax), [(0, 0), (r - .05, 0), (r, .05), (r, w - .05), (r - .05, w), (r * .84, w), (r * .80, w - .05), (r * .42, w - .05), (r * .38, w + .01), (0, w + .01)], sl, 44); t += w + .01
        F.lathe(g, o + ax * t, tuple(ax), [(0, 0), (.16 * k, 0), (.17 * k, .02), (.17 * k, .16 * k), (.13 * k, .20 * k), (0, .20 * k)], "@chrom", 24)


def silownia():
    """"Żelazny Kefir": ceglany loft z hantlem na fasadzie, ringiem, ścianką wspinaczkową i antresolą pełną żelastwa."""
    g = sculptor(Walk("silownia"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, B = .12, 6.10
    m = g.mass(x0, x1, z0, z1, 0, B, "brick")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "concrete"); f.zone(.55, "brick"); f.band(B - .30, .26, .12, "concrete"); f.dentils(B - .46, d=.09, h=.12)
    k = dict(fr="frame_dark", sill="concrete", lint="concrete", rev="brick")
    n.door(-2.35, 1.60, 2.45, y, light=.40, fr="frame_dark", rev="metal_dark", leaf="drzwi_silownia", hinge=-1, lamp=False, name="Wejscie")
    for x, w in ((4.75, 1.9), (7.35, 1.9)):
        n.win(-x, y + .55, w, 4.35, nx=3, ny=5, **k)
    n.win(-2.35, y + 3.55, 1.9, 1.40, nx=3, ny=2, **k)
    for x in (-7.35, -5.0, -2.65):
        n.win(-x, y + 3.55, 1.75, 1.75, nx=3, ny=2, **k)
    for x in (-7.35, -2.65):
        n.win(-x, y + 1.55, 1.75, .75, nx=3, ny=1, **k)
    for x in (-6.9, -3.3):
        s.win(x, y + 3.55, 1.9, 1.75, nx=3, ny=2, **k)
    s.win(3.3, y + 2.6, 1.7, 2.3, nx=3, ny=3, **k); s.win(-6.9, y + 1.75, 1.3, .55, nx=2, **k)
    for f, us in ((n, (-8.72, -6.05, -3.62, -.98, 3.82, 6.18, 8.72)), (s, (-8.72, -5.1, 0, 5.2, 8.72)), (m.e, (-3.4, 0, 3.4)), (m.w, (-3.4, 0, 3.4))):
        for u in us:
            f.box(u - .17, u + .17, .55, B - .30, 0, .09, "brick"); f.box(u - .21, u + .21, B - .52, B - .30, 0, .13, "concrete"); f.box(u - .21, u + .21, .40, .62, 0, .13, "concrete")
    # wejście: stopień, zadaszenie z zegarowej obręczy, kinkiety
    g.box(1.25, 3.45, 0, y - .02, z0 - .95, z0 + .02, "concrete"); g.slab(1.25, 3.45, 0, y - .02, z0 - .95, z0, name="Stopien"); g.box(1.70, 3.0, y - .02, y - .004, z0 - .80, z0 - .12, "@guma")
    n.box(-3.40, -1.30, 3.02, 3.16, 0, 1.05, "metal_dark"); n.box(-3.20, -1.50, 2.99, 3.02, .15, .90, "lamp", "d")
    for u in (-3.3, -1.4):
        F.sweep(g, [n.P(u, 3.16, .96), n.P(u, 3.60, .10)], .016, "@zeliwo", 8)
    # neon i hantel
    giant_dumbbell(g, n, 4.95, 3.16, .62, .92)
    for u in (4.35, 5.55):                                                # wsporniki
        n.box(u - .06, u + .06, 3.00, 3.12, .06, .62, "metal_dark"); F.sweep(g, [n.P(u, 2.64, .06), n.P(u, 3.02, .54)], .025, "@zeliwo", 8)
    g.box(-.62, .70, B - .1, B + .05, z0 - .02, z0 + .5, "concrete")
    for u in (-.55, .55):                                                 # szyld na dachu
        g.box(u + .04 - .05, u + .04 + .05, B, B + 2.0, z0 + .35, z0 + .45, "metal_dark"); F.sweep(g, [V(u + .04, B + 1.7, z0 + .45), V(u + .04, B + .5, z0 + 1.6)], .03, "@zeliwo", 8)
    ff = Facade(g, V(.04, 0, z0 + .28), V(0, 0, -1), 1, 0, 9, "metal_dark"); fb = Facade(g, V(.04, 0, z0 + .32), V(0, 0, 1), 1, 0, 9, "metal_dark")
    g.box(-1.46, 1.54, B + .55, B + 2.75, z0 + .28, z0 + .40, "metal_dark"); g.decal_on(ff, 0, B + .15, 2.86, 2.86, 0, 0, .012, "silownia")
    F.sweep(g, [ff.P(a, b, .03) for a, b in ((-1.46, B + .58), (1.46, B + .58), (1.46, B + 2.72), (-1.46, B + 2.72), (-1.46, B + .58))], .035, "@neon_zolty", 8)
    g.decal_on(n, 5.0, .60, 1.30, 1.30, 1, 0, .012, "silownia"); n.box(4.30, 5.70, .55, 1.95, .0, .010, "metal_dark")          # PRZED / PO
    g.decal_on(n, -1.02, 1.30, .52, .52, 2, .03, .10, "silownia"); g.decal_on(n, -3.62, 1.35, .30, .30, 11, 0, .10, "silownia")
    # stojak na rowery z jednym kołem - reszta odjechała
    for i in range(4):
        x = -3.9 - i * .42; g.snake([V(x, 0, z0 - .55), V(x, .62, z0 - .55), V(x, .80, z0 - .72), V(x, .62, z0 - .90), V(x, 0, z0 - .90)], [.020] * 5, "stal", 10)
    c = V(-4.11, .33, z0 - .74)
    for r_, w, sl in ((.31, .024, "@guma"), (.283, .012, "@chrom")):
        F.sweep(g, [c + V(0, r_ * math.sin(t), r_ * math.cos(t)) for t in (math.tau * i / 30 for i in range(31))], w, sl, 8)
    for i in range(14):
        t = math.tau * i / 14; F.sweep(g, [c, c + V(0, math.sin(t), math.cos(t)) * .28], .0035, "@chrom", 5)
    F.lathe(g, c - V(.04, 0, 0), (1, 0, 0), [(0, 0), (.028, 0), (.020, .02), (.020, .06), (.028, .08), (0, .08)], "@chrom", 14); F.sweep(g, [c + V(0, -.30, .08), c + V(.12, -.25, .10), c + V(.20, .10, .06), c + V(.06, .28, .02)], .012, "@bl_czerwona", 7)
    g.boxes.append(("StojakRowery", -5.2, -3.85, 0, .75, z0 - .92, z0 - .52))
    # dach: wentylacja, zbiornik, świetlik
    g.flat(x0, x1, z0, z1, B, .5, "brick", "concrete")
    g.hvac(5.6, 1.9, B, 1.9, 1.4, 1.2); g.hvac(-5.2, 2.2, B, 1.5, 1.2, 1.0); g.vent(2.6, 3.2, B); g.vent(-2.8, 2.9, B); g.skylight(-6.9, .2, B, 1.4, 1.6)
    s.pipe(-8.3, .1, B - .4); m.w.grille(1.6, 4.6, .8, .5)
    gym_inside(g, x0, x1, z0, z1, y, B)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/silownia.glb")
    g.mission = {"mission_title": "Dieta Cud", "mission_pay": 1.35, "mission_time": 1.2, "district": 1,
                 "mission_text": "Siłownia się przeprowadza, bo strop już nie prosi, tylko błaga. Rzeczy małe, waga nie. Wszystko, co okrągłe, zna drogę po schodach lepiej od was."}
    g.scene(f"{SCN}/silownia.tscn", RES + "silownia.glb", "siłownia", (0, 4, 0, 3), B + .5, weight=.8, walk=(1.4, 3.3, -4.5, z0 - .9))


def ring(g, x0, x1, z0, z1, y, h=.30):
    """Ring: podest z falbaną, narożniki w dwóch kolorach, trzy liny."""
    g.soft_hexa([[[V(a, y + b, c) for c in (z0, z1)] for b in (0, h - .02)] for a in (x0, x1)], "@bl_niebieska", b=.02)
    g.soft_hexa([[[V(a, y + b, c) for c in (z0 - .02, z1 + .02)] for b in (h - .04, h)] for a in (x0 - .02, x1 + .02)], "@tk_krem", b=.012)
    g.slab(x0, x1, y, y + h, z0, z1, name="Ring")
    cs = [(x0 + .16, z0 + .16, "@bl_czerwona"), (x1 - .16, z0 + .16, "@bl_biala"), (x1 - .16, z1 - .16, "@bl_niebieska"), (x0 + .16, z1 - .16, "@bl_biala")]
    for x, z, sl in cs:
        F.lathe(g, (x, y + h, z), (0, 1, 0), [(.075, 0), (.075, .03), (.045, .05), (.045, 1.22), (.055, 1.23), (.055, 1.27), (0, 1.29)], "@bl_czarna", 18)
        ix, iz = (1 if x < (x0 + x1) / 2 else -1), (1 if z < (z0 + z1) / 2 else -1)
        for v in (.32, .66, 1.0):
            g.soft_hexa([[[V(x + ix * (.02 + a * .09), y + h + v + b, z + iz * (.02 + c * .09)) for c in (0, 1)] for b in (-.12, .12)] for a in (0, 1)], sl, b=.03)
        g.boxes.append(("Naroznik", x - .07, x + .07, y + h, y + h + 1.25, z - .07, z + .07))
    for i, v in enumerate((.32, .66, 1.0)):
        for a, b in ((1, 2), (2, 3), (3, 0)):                            # od wejścia (przód) lin nie ma: ktoś je pożyczył na pranie
            A, B = V(cs[a][0], y + h + v, cs[a][1]), V(cs[b][0], y + h + v, cs[b][1]); F.sweep(g, [A, (A + B) / 2 - V(0, .025, 0), B], .020, ("@bl_czerwona", "@bl_biala", "@bl_niebieska")[i], 9)
    g.box(x0 + .25, x1 - .25, y, y + h / 2, z0 - .34, z0 - .02, "@bl_czarna"); g.slab(x0 + .25, x1 - .25, y, y + h / 2, z0 - .34, z0, name="RingStopien")


def climb_wall(g, c, side, a0, a1, y0, y1, seed=4):
    """Ścianka: sklejkowe panele i kolorowe chwyty, które wyglądają jak przeżuta guma."""
    f = g.on_wall("x", c, side, 0); su = f.u[2]; r = random.Random(seed)
    nx, ny = 3, 4; w, h = (a1 - a0) / nx, (y1 - y0) / ny
    for i in range(nx):
        for j in range(ny):
            u0, u1 = sorted(((a0 + i * w + .008) * su, (a0 + (i + 1) * w - .008) * su))
            F.rb(f, u0, u1, y0 + j * h + .008, y0 + (j + 1) * h - .008, 0, .035, ("@drewno_jasne", "@drewno_jasne", "@tk_musztarda", "@bl_mieta")[(i * 3 + j * 2) % 4], .006)
            for a in range(4):
                for b in range(5):
                    F.lathe(g, f.P(u0 + (a + .5) * (u1 - u0) / 4, y0 + j * h + (b + .5) * h / 5, .035), f.n, [(.010, 0), (.010, .001), (0, .001)], "@czarny", 8)
    for i in range(46):
        a, v = a0 + .15 + (a1 - a0 - .3) * ((i * .618) % 1), y0 + .15 + (y1 - y0 - .3) * (i + .5) / 46; p = f.P(a * su, v, .045); q = r.uniform(.045, .085); t = r.uniform(0, 6.28)
        sl = ("bl_czerwona", "bl_niebieska", "zolty", "tk_zielen", "bl_roz", "tk_fiolet")[r.randrange(6)]
        g.ball(*p, .055, q * .7, q, sl, 14, 9); g.ball(*(p + V(side * .02, q * .35 * math.sin(t), q * .7 * math.cos(t))), .045, q * .5, q * .55, sl, 12, 8); g.ball(*(p + V(side * .052, 0, 0)), .008, .011, .011, "stal", 8, 6)


def gym_inside(g, x0, x1, z0, z1, y, B):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xw, c1, y2, c2 = -1.06, 2.70, 2.88, 5.70
    sz0, sz1 = -1.02, 2.90
    BL, CG = "@bl_czarna", "@sciana_krem"
    g.inner_door("DrzwiSzatnia", "x", xw, -1.83, y, w=.95, h=2.1, hinge=-1, swing=-1, leaf="drzwi_szatnia_s", slot=BL)
    g.arch("x", xw, -2.45, 4.10, y2, y2 + 2.55, slot=BL)
    g.arch("x", -5.55, -.60, 1.20, y, y + 2.15, slot=BL)
    g.room(R4(xw + h, X1, Z0, Z1), y, c2, CG, "@guma", ceil="@sciana_grafit", skirt=BL, lower=(1.10, "@tk_zielen"))
    g.room(R4(-5.55 + h, xw - h, Z0, Z1), y, c1, CG, "@linoleum", skirt=BL, lower=(1.10, "@tk_zielen"))
    g.room(R4(X0, -5.55 - h, Z0, Z1), y, c1, "@plytki_metro", "@plytki_szare", skirt=None)
    g.room(R4(X0, xw - h, Z0, Z1), y2, c2, CG, "@guma", ceil="@sciana_grafit", skirt=BL, lower=(1.10, "@bl_czerwona"))
    thresholds(g, BL)
    g.slab(x0 + .05, x1 - .05, 0, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c2, c2 + .1, z0 + .05, z1 - .05, name="Sufit")
    g.slab(x0 + .05, xw + .05, c1, y2, z0 + .05, z1 - .05, name="Strop"); g.slab(xw, 1.0, y2 - .20, y2, sz1, Z1, name="Podest")
    g.stairs(-1.0, 1.0, sz0, sz1, y, y2, 15, tread="@drewno_jasne", riser=BL, side="@tk_zielen", open_side="e")
    g.box(-1.0, 1.0, y2 - .20, y2, sz1 - .02, Z1, BL); g.poly([V(-1.0, y2 + .002, sz1), V(1.0, y2 + .002, sz1), V(1.0, y2 + .002, Z1), V(-1.0, y2 + .002, Z1)], "@guma", V(0, 1, 0))
    g.banister([(.95, sz1 + .06), (.95, Z1 - .04)], y2, tread=BL, white="@bl_czerwona"); g.banister([(xw + .02, -2.42), (xw + .02, sz1 - .02)], y2, tread=BL, white="@bl_czerwona")
    g.box(-1.0, 1.0, y2 - .01, y2 + .006, sz1 - .24, sz1 - .16, "@zolty", "d")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0, yy=y: g.decal(ax, cc, sd, a, yy + v, w, w, cell, t, .008, "silownia")
    r = random.Random(8)
    for i in range(5):                                                   # wgniecenia po sztangach na ścianie schodów
        z = 2.3 - i * .62; yy = y + (z - sz0) / (sz1 - sz0) * (y2 - y) + r.uniform(.25, .5); f = g.on_wall("x", xw + h, 1, z)
        F.lathe(g, f.P(0, yy, 0), f.n, [(.0, .002), (.09, .002), (.13, .006), (.15, .001)], "@gips", 14); [F.sweep(g, [f.P(0, yy, .004), f.P(.16 * math.cos(t), yy + .16 * math.sin(t), .004), f.P(.27 * math.cos(t + .3), yy + .27 * math.sin(t + .3), .003)], .005, "@tk_szary", 5) for t in (r.uniform(0, 6.28) for _ in range(5))]
    # hala: ring, ścianka, lina, rury, lampy
    rx0, rx1, rz0, rz1 = 4.55, 7.95, .95, 3.98
    ring(g, rx0, rx1, rz0, rz1, y); climb_wall(g, X1, -1, .9, 3.9, y + .35, c2 - .15)
    g.snake([V(3.9, c2, 3.2), V(3.9, 3.6, 3.2), V(3.93, 2.0, 3.22), V(3.88, .75, 3.18)], [.024] * 4, "sznur", 12); g.ball(3.88, .74, 3.18, .055, .075, .055, "sznur", 16, 10); F.lathe(g, (3.9, c2, 3.2), (0, -1, 0), [(.08, 0), (.08, .02), (.03, .05), (0, .05)], BL, 16)
    for z, r_ in ((3.75, .20),):                                         # spiralny kanał
        F.lathe(g, (1.2, 5.10, z), (1, 0, 0), [(0, 0), (r_, 0), (r_, X1 - 1.25), (0, X1 - 1.25)], "@stal", 26)
        for i in range(16):
            F.lathe(g, (1.35 + i * .46, 5.10, z), (1, 0, 0), [(r_, 0), (r_ + .012, .008), (r_ + .012, .022), (r_, .03)], "@stal", 26)
        for x in (2.4, 4.6, 6.8):
            F.lathe(g, (x, 5.10 - r_ + .02, z), (0, -1, 0), [(.12, 0), (.16, .07), (.14, .07), (0, .02)], BL, 20); F.sweep(g, [V(x + .5, 5.2, z), V(x + .5, c2, z)], .012, BL, 6)
    for i, (x, z) in enumerate(((2.8, .4), (5.9, -.9), (6.2, 2.45))):
        g.light(f"LampaHala{i}", x, c2, z, 2.0, 8.0, (1, .90, .74), style="wisz")
    g.lamps.append(("Doswietlenie", 3.4, y + 2.6, .8, .8, 6.0, (1, .88, .72)))
    # recepcja z barem białkowym
    a, b, zc = 1.45, 3.45, 2.62
    g.soft_hexa([[[V(p, y + q, zc + o) for o in (0, .50)] for q in (0, 1.0)] for p in (a, b)], BL, b=.02); g.soft_hexa([[[V(p, y + q, zc + o) for o in (-.06, .56)] for q in (1.0, 1.05)] for p in (a - .05, b + .05)], "@drewno_jasne", b=.014); g.boxes.append(("Recepcja", a - .05, b + .05, y, y + 1.05, zc - .05, zc + .55))
    fr = Facade(g, V((a + b) / 2, y, zc), V(0, 0, -1), 1, 0, 1, "white")
    for i in range(14):
        F.rb(fr, -.96 + i * .138, -.86 + i * .138, .06, .96, 0, .016, "@drewno_jasne", .008)
    F.rb(fr, -.42, .42, .20, .88, .012, .030, BL, .008); g.decal_on(fr, 0, .14, .80, .80, 0, 0, .032, "silownia")
    yt = y + 1.05
    F.lathe(g, (b - .32, yt, zc + .26), (0, 1, 0), [(0, 0), (.10, 0), (.11, .02), (.09, .16), (.05, .18), (.055, .20), (.095, .46), (.09, .46), (.05, .21), (0, .21)], "@bl_czerwona", 22); F.lathe(g, (b - .32, yt + .21, zc + .26), (0, 1, 0), [(.052, 0), (.080, .16), (0, .17)], "@bl_roz", 18)       # blender z koktajlem
    g.soft_hexa([[[V(p, yt + q, zc + .30 + o) for o in (0, .04)] for q in (.02, .30)] for p in (a + .55, a + 1.0)], BL, b=.01); g.soft_hexa([[[V(p, yt + q, zc + .22 + o) for o in (0, .14)] for q in (0, .025)] for p in (a + .68, a + .87)], BL, b=.006)
    F.lathe(g, (a + .22, yt, zc + .18), (0, 1, 0), [(0, 0), (.13, 0), (.15, .02), (.16, .035), (0, .02)], "@bl_biala", 24)                                             # pączki "tylko dla personelu"
    for i, sl in enumerate(("bl_roz", "czekolada", "bl_mieta")):
        t = i * 2.1; o = V(a + .22 + .065 * math.cos(t), yt + .042, zc + .18 + .065 * math.sin(t)); F.sweep(g, [o + V(.034 * math.cos(u), 0, .034 * math.sin(u)) for u in (math.tau * j / 16 for j in range(17))], .020, "@drewno_jasne", 10); F.sweep(g, [o + V(.034 * math.cos(u), .007, .034 * math.sin(u)) for u in (math.tau * j / 16 for j in range(17))], .0175, "@" + sl, 10)
    for v in (1.25, 1.75):                                                # półki z odżywkami
        g.soft_hexa([[[V(p, y + v + q, zz) for zz in (Z1 - .30, Z1 - .005)] for q in (-.035, 0)] for p in (1.45, 3.35)], "@drewno_jasne", b=.006)
        for i in range(6):
            x = 1.65 + i * .30; k = .085 + .02 * ((i + int(v * 4)) % 2); sl = ("@bl_czerwona", "@tk_granat", "@zolty", "@tk_zielen", "@bl_biala")[(i + int(v * 4)) % 5]
            F.lathe(g, (x, y + v, Z1 - .16), (0, 1, 0), [(0, 0), (k, 0), (k, k * 2.6), (k * .8, k * 2.9), (0, k * 2.9)], sl, 20); F.lathe(g, (x, y + v + k * 2.85, Z1 - .16), (0, 1, 0), [(0, 0), (k * .86, 0), (k * .86, .04), (0, .045)], BL, 18)
    g.lamps.append(("LampaBar", 2.45, y + 2.3, 3.1, .9, 3.6, (1, .82, .58)))
    D("z", Z1, -1, 2.40, 2.30, .95, 5, .01); D("x", xw + h, 1, -2.20, 1.30, .50, 2, .02); D("x", xw + h, 1, .45, 3.45, 1.10, 4, -.02)
    D("z", Z0, 1, 3.55, 1.35, .42, 10, .03); D("x", X1, -1, .35, 1.35, .60, 13, -.03); D("z", Z0, 1, 6.05, 1.55, .62, 11, .02); g.switch("z", Z0, 1, 1.25, y)
    # pas biegowy na posadzce
    for i in range(12):
        g.box(1.35 + i * .58, 1.70 + i * .58, y, y + .004, .16, .24, "@zolty")
    # szatnia: szafki z karteczkami, ławka, zapomniana skarpeta
    f = g.on_wall("z", Z1, -1, 0); su = f.u[0]
    for i in range(6):
        u0 = -5.10 + i * .46
        for j in range(2):
            u, v = sorted((u0 * su, (u0 + .44) * su)), y + .08 + j * .95
            F.rb(f, u[0], u[1], v, v + .93, 0, .46, ("@bl_czerwona", "@tk_zielen", "@zolty")[(i + j) % 3], .010); F.rb(f, u[0] + .03, u[1] - .03, v + .03, v + .90, .455, .468, ("@bl_czerwona", "@tk_zielen", "@zolty")[(i + j) % 3], .006)
            for q in range(4):
                F.rb(f, u[0] + .12, u[1] - .12, v + .72 + q * .035, v + .735 + q * .035, .466, .471, "@czarny", .001)
            g.ball(*f.P(u[1] - .08, v + .48, .475), .016, .022, .014, "zloto", 10, 7)
    g.boxes.append(("Szafki", -5.10, -2.32, y, y + 2.0, Z1 - .47, Z1)); F.rb(f, *sorted((-5.12 * su, -2.30 * su)), y, y + .08, 0, .43, BL, .004)
    g.soft_hexa([[[V(p, y + q, o) for o in (1.55, 1.90)] for q in (.40, .45)] for p in (-4.7, -2.7)], "@drewno_jasne", b=.012); g.boxes.append(("LawkaSzatnia", -4.7, -2.7, y, y + .45, 1.55, 1.90))
    for x in (-4.5, -2.9):
        F.sweep(g, [V(x, y, 1.62), V(x, y + .40, 1.62)], .018, "@bl_czarna", 9); F.sweep(g, [V(x, y, 1.83), V(x, y + .40, 1.83)], .018, "@bl_czarna", 9)
    g.snake([V(-3.2, y + .47, 1.70), V(-3.1, y + .475, 1.74), V(-3.02, y + .47, 1.68), V(-2.93, y + .465, 1.70)], [.030, .034, .032, .022], "tk_biel", 12)
    g.light("LampaSzatnia", -3.3, c1, .4, 1.4, 5.0, (1, .90, .74)); g.switch("x", xw - h, -1, -1.05, y); D("x", xw - h, -1, .7, 1.30, .60, 9, .02); D("z", Z0, 1, -3.9, 1.35, .60, 10, -.02); g.radiator("z", Z0, 1, -2.65, y, 1.2)
    # prysznice
    fs = g.on_wall("x", X0, 1, 0)
    for z in (-1.6, .0, 1.6):
        u = z * fs.u[2]; F.sweep(g, [fs.P(u, y + 1.0, .05), fs.P(u, y + 2.12, .05), fs.P(u, y + 2.20, .14), fs.P(u, y + 2.18, .30)], .014, "@chrom", 9); F.lathe(g, fs.P(u, y + 2.18, .30), (0, -1, 0), [(.02, 0), (.09, .05), (.09, .065), (0, .065)], "@chrom", 20)
        for q in (-.09, .09):
            F.lathe(g, fs.P(u + q, y + 1.05, 0), fs.n, [(.02, 0), (.02, .04), (.035, .045), (.035, .07), (0, .075)], "@bl_czerwona" if q < 0 else "@bl_niebieska", 14)
        F.lathe(g, (X0 + .45, y, z), (0, 1, 0), [(.075, 0), (.075, .004), (0, .005)], "@stal", 20); [g.box(X0 + .45 + .02 * i - .004, X0 + .45 + .02 * i + .004, y + .005, y + .0065, z - .045, z + .045, "@czarny") for i in (-2, -1, 0, 1, 2)]
    for z in (-.8, .8):
        g.soft_hexa([[[V(p, y + q, z + o) for o in (-.02, .02)] for q in (.15, 1.95)] for p in (X0, X0 + 1.0)], "@tk_zielen", b=.010); g.boxes.append(("Przegroda", X0, X0 + 1.0, y, y + 1.95, z - .03, z + .03))
    g.light("LampaPrysznic", -7.0, c1, .8, 1.2, 4.6, (.92, .96, 1)); g.switch("x", -5.55 + h, 1, -.95, y)
    # antresola: lustra, hantlowy stojak na stałe, pomosty do martwego ciągu, drabinki
    for i in range(3):
        F.rb(g.on_wall("x", X0, 1, 0), *sorted(((.36 + i * .98) * fs.u[2], (.36 + (i + 1) * .98 - .02) * fs.u[2])), y2 + .85, y2 + 2.45, 0, .02, "@lustro", .006)
    g.soft_hexa([[[V(p, y2 + q, o) for o in (.36, 3.28)] for q in (.38, .44)] for p in (X0 + .03, X0 + .46)], BL, b=.012); g.boxes.append(("StojakHantle", X0, X0 + .46, y2, y2 + .44, .36, 3.28))
    for z in (.50, 1.82, 3.14):
        g.soft_hexa([[[V(p, y2 + q, z + o) for o in (-.04, .04)] for q in (0, .39)] for p in (X0 + .05, X0 + .42)], "@bl_czerwona", b=.012)
    for z in (1.05, 2.75):
        g.box(-6.15, -3.85, y2, y2 + .025, z - .55, z + .55, "@drewno_jasne"); [g.box(q, q + .55, y2 + .025, y2 + .032, z - .55, z + .55, BL) for q in (-6.15, -4.40)]
    fz = g.on_wall("z", Z1, -1, 0); sz = fz.u[0]                                # drabinki gimnastyczne
    for x in (-3.45, -2.45):
        F.rb(fz, *sorted(((x - .035) * sz, (x + .035) * sz)), y2 + .05, y2 + 2.55, 0, .13, "@drewno_jasne", .008)
    for i in range(13):
        F.sweep(g, [fz.P(-3.45 * sz, y2 + .22 + i * .18, .10), fz.P(-2.45 * sz, y2 + .22 + i * .18, .10)], .018, "@drewno_mahon", 9)
    g.boxes.append(("Drabinki", -3.5, -2.4, y2, y2 + 2.55, Z1 - .14, Z1))
    D("z", Z0, 1, -6.18, 1.45, .62, 12, .02, y2); D("z", Z0, 1, -3.82, 1.45, .62, 9, -.03, y2); D("x", X0, 1, -1.0, 1.35, .95, 11, .02, y2); D("z", Z1, -1, -5.05, 1.45, .70, 7, .02, y2)
    for i, x in enumerate((-6.6, -3.2)):
        g.light(f"LampaAntresola{i}", x, c2, .8, 1.7, 6.5, (1, .88, .70), style="wisz")
    q = g.slot
    for i, z in enumerate((.72, 1.38, 2.04, 2.70)):
        q(f"Hantel{i + 1}", "m_hantel", X0 + .235, y2 + .44, z, 90)
    q("SztangaA", "m_sztanga", -5.0, y2 + .032, 1.05, 0); q("SztangaB", "m_sztanga", -5.0, y2 + .032, 2.75, 0)
    q("LawkaA", "m_lawka_sztanga", -7.2, y2, -1.70, 0); q("LawkaB", "m_lawka_sztanga", -5.1, y2, -1.70, 0)
    q("KettlebellA", "m_kettlebell", -6.75, y2, .72, 120); q("KettlebellB", "m_kettlebell", -3.35, y2, -2.15, 10); q("Stojak", "m_hantle", -7.30, y2, 3.80, 180)
    q("WorekGora", "m_worek", -2.25, y2, -1.85, 0); q("PilkaGora", "m_pilka", -1.75, y2, .35, 200)
    q("Bieznia", "m_bieznia", 7.70, y, -1.95, 270); q("BiezniaB", "m_bieznia", 7.70, y, -.85, 270)
    q("RowerA", "m_rower_st", 5.75, y, -1.85, 180); q("RowerB", "m_rower_st", 4.70, y, -1.85, 180)
    q("WorekRing", "m_worek", 6.25, y + .30, 2.9, 180); q("PilkaRing", "m_pilka", 5.3, y + .30, 1.8, 200)
    q("Waga", "m_waga", -1.65, y, 3.75, 180); q("BialkoA", "m_odzywka", -4.2, y + .45, 1.72, 180); q("BialkoB", "m_odzywka", 1.85, y, Z1 - .25, 180); q("BialkoC", "m_odzywka", 2.35, y, Z1 - .25, 180); q("Kwietnik", "m_kwietnik", 3.55, y, -2.15, 0)
    g.zones = [(X0, X1, y - .1, c2, Z0, Z1)]


def zoo_leaves():
    for name, w, h, cell in (("drzwi_zoo", 1.50, 2.35, 0), ("drzwi_zaplecze_z", .95, 2.10, 8)):
        g, a, b = leaf_base(name); fr = "@tk_musztarda"; big = w > 1.2
        for q in (-1, 1):
            g.box(-.026, .026, 0, h, *sorted((q * w / 2, q * (w / 2 - .11))), fr)
        g.box(-.026, .026, 0, .30, -w / 2 + .11, w / 2 - .11, fr); g.box(-.026, .026, h - .13, h, -w / 2 + .11, w / 2 - .11, fr); g.box(-.006, .006, .30, h - .13, -w / 2 + .11, w / 2 - .11, "@szyba" if big else "@bl_mieta")
        for f in (a, b):
            s = f.u[2]; g.decal_on(f, 0, 1.12, .74 if big else .62, .74 if big else .62, cell, 0, -.012, "zoolog"); F.rb(f, -w / 2 + .03, w / 2 - .03, .03, .22, 0, .006, "@stal", .004)
            u = s * (w / 2 - .055)                                       # klamka-kość
            for v in (.88, 1.22):
                F.sweep(g, [f.P(u, v, 0), f.P(u, v, .06)], .011, "@chrom", 8)
            F.sweep(g, [f.P(u, .84, .06), f.P(u, 1.26, .06)], .018, "@bl_biala", 10)
            for v in (.83, 1.27):
                for q in (-1, 1):
                    F.lathe(g, f.P(u + q * .020, v, .036), f.n, [(0, 0), (.022, .006), (.028, .024), (.022, .042), (0, .048)], "@bl_biala", 14)
        g.write(f"{OUT}/{name}.glb")


def pet(g, kind, x, y, z, k=1.0, yaw=0.0):
    """Zwierzak-statysta (nie do zabrania): chomik, kanarek albo żółw, przodem do +Z obrócony o yaw stopni."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); T_ = lambda a, b, d: (x + (a * c + d * s) * k, y + b * k, z + (-a * s + d * c) * k)
    B = lambda a, b, d, r, sl, n=14, m=9: g.ball(*T_(a, b, d), r[0] * k, r[1] * k, r[2] * k, sl, n, m)
    if kind == "chomik":
        B(0, .07, -.03, (.078, .070, .078), "drewno_jasne", 18, 11); B(0, .11, .05, (.062, .058, .060), "drewno_jasne", 18, 11); B(0, .06, .03, (.05, .05, .05), "bl_biala")
        for q in (-1, 1):
            B(q * .045, .165, .04, (.022, .024, .014), "bl_roz"); B(q * .030, .125, .098, (.010, .012, .010), "czarny", 9, 6); B(q * .026, .090, .092, (.028, .024, .022), "bl_biala")
        B(0, .102, .112, (.010, .007, .007), "bl_roz", 8, 6)
    elif kind == "kanarek":
        B(0, .06, 0, (.045, .050, .055), "zolty", 16, 10); B(0, .115, .03, (.036, .034, .034), "zolty", 14, 9); B(0, .108, .068, (.010, .007, .014), "pomarancz", 8, 6); B(0, .05, -.075, (.014, .008, .040), "tk_musztarda", 9, 6)
        for q in (-1, 1):
            B(q * .026, .122, .046, (.006, .007, .005), "czarny", 8, 6); B(q * .043, .062, -.010, (.010, .028, .036), "tk_musztarda", 10, 7); F.sweep(g, [V(*T_(q * .015, .02, 0)), V(*T_(q * .015, -.005, .005))], .004 * k, "@pomarancz", 5)
    else:
        B(0, .075, 0, (.13, .085, .15), "tk_oliwka", 22, 12); B(0, .045, 0, (.142, .030, .162), "drewno_jasne", 20, 8)
        for i in range(7):
            t = i * math.tau / 6; r_ = .072 if i < 6 else 0; B(r_ * math.cos(t), .128 if i < 6 else .150, r_ * 1.1 * math.sin(t), (.036, .020, .040), "tk_zielen", 9, 6)
        B(0, .085, .185, (.042, .040, .050), "tk_zielen", 14, 9)
        for q in (-1, 1):
            B(q * .028, .105, .212, (.012, .014, .010), "bl_biala", 9, 6); B(q * .029, .106, .221, (.005, .008, .004), "czarny", 7, 5)
            for d in (-.10, .10):
                B(q * .105, .025, d, (.036, .026, .042), "tk_zielen", 10, 7)


def cat_head(g, f, u, v, k=1.0):
    """Wielka głowa kota nad wejściem: uszy wystają nad attykę, wąsy z rur."""
    P_ = lambda a, b, d=0.0: f.P(u + a * k, v + b * k, d * k); m, U, N = "pomarancz", f.u, f.n
    E_ = lambda a, b, d, ra, rb, rd, sl, n=26, q=15: g.ball(*P_(a, b, d), ra * k, rb * k, rd * k, sl, n, q)       # elewacja przednia: u wzdłuż X, n wzdłuż Z
    E_(0, 0, .02, 1.32, 1.02, .52, m, 40, 22)
    for s in (-1, 1):
        for sc, sl, d in ((1, m, .06), (.62, "bl_roz", .20)):
            g.loft([(P_(s * .78, .52, d), U * .44 * k * sc, N * .16 * k * sc), (P_(s * .92, .92, d), U * .30 * k * sc, N * .13 * k * sc), (P_(s * 1.03, 1.12 + .22 * sc, d), U * .12 * k * sc, N * .08 * k * sc), (P_(s * 1.07, 1.18 + .27 * sc, d), U * .01, N * .01)], sl, 20)
        E_(s * .46, .12, .43, .27, .31, .14, "bl_biala"); E_(s * .43, .10, .535, .16, .20, .06, "tk_zielen"); E_(s * .42, .10, .585, .055, .165, .03, "czarny", 16, 10); E_(s * .37, .19, .605, .035, .045, .015, "bl_biala", 10, 7)
        E_(s * .23, -.36, .47, .32, .24, .18, "bl_biala"); g.snake([P_(s * .72, .46, .40), P_(s * .46, .53, .47), P_(s * .22, .47, .50)], [.045 * k, .055 * k, .04 * k], "drewno_ciemne", 12)
        for i in range(3):
            F.sweep(g, [P_(s * .36, -.34 + (i - 1) * .07, .60), P_(s * .95, -.28 + (i - 1) * .16, .66), P_(s * 1.55, -.30 + (i - 1) * .27, .54)], .018 * k, "@bl_czarna", 7)
        for i in range(2):
            g.snake([P_(s * 1.27, .10 - i * .24, .18), P_(s * 1.08, .07 - i * .22, .33), P_(s * .90, .08 - i * .20, .41)], [.02 * k, .05 * k, .03 * k], "bl_czerwona", 10)
    for q in (-1, 0, 1):
        g.snake([P_(q * .15, .94, .22), P_(q * .13, .76, .37), P_(q * .11, .60, .435)], [.03 * k, .055 * k, .03 * k], "bl_czerwona", 10)
    E_(0, -.20, .62, .12, .085, .07, "bl_roz", 18, 11); F.sweep(g, [P_(0, -.27, .655), P_(0, -.38, .645)], .014 * k, "@bl_czarna", 7)
    for s in (-1, 1):
        F.sweep(g, [P_(0, -.38, .645), P_(s * .10, -.46, .640), P_(s * .22, -.44, .625), P_(s * .30, -.37, .60)], .016 * k, "@bl_czarna", 7)
    E_(0, -.55, .46, .15, .10, .10, "bl_czerwona", 16, 10)


def zoologiczny():
    """"Łapa w Łapę": turkusowy sklep z kocią głową nad drzwiami i tunelami chomików pod sufitem."""
    g = sculptor(Walk("sklep_zoologiczny"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, B = .10, 3.70, 4.15
    m = g.mass(x0, x1, z0, z1, 0, B, "plaster")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "stone"); f.zone(.50, "plaster"); f.band(B - .26, .24, .12, "trim"); f.band(.50, .07, .05, "trim")
    k = dict(fr="frame_brown", sill="trim", rev="trim", sur="trim", sw=.10)
    n.door(0, 1.50, 2.35, y, light=0, fr="frame_brown", rev="trim", leaf="drzwi_zoo", hinge=1, lamp=False, name="Wejscie")
    for x in (-6.65, -3.45, 3.05):
        n.win(-x, y + .62, 2.35 if x < 0 else 2.1, 2.05, nx=3 if x < 0 else 2, **k)
    n.win(-6.75, y + 1.0, 1.5, 1.45, nx=2, **k)
    for x, w in ((-7.2, 1.3), (5.8, 1.4), (7.7, 1.1)):
        s.win(x, y + 1.55, w, 1.15, nx=2, **k)
    m.w.win(-2.4, y + 1.35, 1.2, 1.25, nx=2, **k); m.e.win(.8, y + 1.2, 1.4, 1.4, nx=2, **k)
    # markizy w pasy nad witrynami
    for x, w in ((-6.65, 2.75), (-3.45, 2.75), (3.05, 2.45), (6.75, 1.9)):
        q = 10; a = x - w / 2; d = w / q
        for i in range(q):
            sl = "@tk_pomarancz" if i % 2 else "@tk_biel"; p = [V(a + i * d, 3.22, z0 - .02), V(a + (i + 1) * d, 3.22, z0 - .02), V(a + (i + 1) * d, 2.86, z0 - .92), V(a + i * d, 2.86, z0 - .92)]
            g.poly(p, sl, V(0, .9, -.4)); g.poly(p, sl, V(0, -.9, .4))
            e = [V(a + (i + t) * d, 2.86 - .16 * math.sin(math.pi * t) ** .6 if 0 < t < 1 else 2.86 - .05, z0 - .92) for t in (1, .8, .5, .2, 0)]
            for nn in (V(0, 0, -1), V(0, 0, 1)):
                g.poly([p[3], p[2], *e], sl, nn)
        for q_ in (a + .03, a + w - .03):
            F.sweep(g, [V(q_, 2.84, z0 - .90), V(q_, 2.80, z0)], .014, "@bl_czarna", 7); g.poly([V(q_, 3.22, z0 - .02), V(q_, 2.86, z0 - .92), V(q_, 2.84, z0 - .02)], "@tk_pomarancz", V(1 if q_ > x else -1, 0, 0))
    # kot nad wejściem, szyldy
    g.box(-2.1, 2.1, B - .05, B + 1.1, z0 - .02, z0 + .30, "plaster"); g.box(-2.2, 2.2, B + 1.08, B + 1.22, z0 - .10, z0 + .38, "trim")
    cat_head(g, n, 0, 3.86, .98); n.box(-1.0, 1.0, 2.62, 2.74, 0, .78, "trim"); n.box(-.8, .8, 2.60, 2.62, .12, .66, "lamp", "d")
    for u in (-4.95, 4.95):
        n.box(u - 1.02, u + 1.02, 3.98, 5.94, .02, .10, "metal_dark"); g.decal_on(n, u, 3.99, 1.94, 1.94, 0, 0, .106, "zoolog")
        F.sweep(g, [n.P(a, b, .11) for a, b in ((u - 1.0, 4.0), (u + 1.0, 4.0), (u + 1.0, 5.92), (u - 1.0, 5.92), (u - 1.0, 4.0))], .028, "@neon_zolty", 8)
        for a in (-.8, .8):
            g.box(-u + a - .04, -u + a + .04, B, B + 1.5, z0 + .02, z0 + .10, "metal_dark"); F.sweep(g, [V(-u + a, B + 1.4, z0 + .08), V(-u + a, B + .45, z0 + .9)], .022, "@zeliwo", 7)
    for u, cell, w, t in ((1.10, 7, .52, .03), (-1.15, 14, .52, -.03), (-5.10, 13, .58, .04), (5.03, 1, .52, -.04)):
        g.decal_on(n, u, 1.35, w, w, cell, t, .012, "zoolog")
    # przed wejściem: wycieraczka-łapa, hydrant dla psów z barierką, miska
    g.box(-1.05, 1.05, 0, y - .02, z0 - .85, z0 + .02, "stone"); g.slab(-1.05, 1.05, 0, y - .02, z0 - .85, z0, name="Stopien"); g.box(-.62, .62, y - .02, y - .005, z0 - .75, z0 - .12, "@guma")
    hx, hz = 4.95, z0 - .55
    F.lathe(g, (hx, 0, hz), (0, 1, 0), [(0, 0), (.19, 0), (.19, .05), (.13, .07), (.13, .50), (.17, .52), (.17, .58), (.13, .60), (.12, .68), (.07, .76), (.04, .78), (.04, .83), (0, .83)], "@bl_czerwona", 26)
    for d in ((1, 0, 0), (-1, 0, 0), (0, 0, -1)):
        F.lathe(g, V(hx, .42, hz) + V(*d) * .11, d, [(.06, 0), (.06, .06), (.075, .07), (.075, .10), (.03, .11), (.03, .14), (0, .14)], "@zolty", 18)
    F.sweep(g, [V(hx + .18, .42, hz), V(hx + .25, .30, hz - .05), V(hx + .14, .22, hz - .13)], .010, "@chrom", 7); g.boxes.append(("Hydrant", hx - .2, hx + .2, 0, .8, hz - .2, hz + .2))
    F.lathe(g, (1.55, 0, z0 - .35), (0, 1, 0), [(0, 0), (.17, 0), (.18, .01), (.14, .10), (.12, .10), (.11, .03), (0, .025)], "@bl_niebieska", 26); F.lathe(g, (1.55, .075, z0 - .35), (0, 1, 0), [(.118, 0), (0, .001)], "@woda", 22)
    g.flat(x0, x1, z0, z1, B, .45, "plaster", "trim"); g.hvac(5.4, 2.4, B, 1.6, 1.2, 1.0); g.vent(-4.6, 2.9, B); g.vent(1.6, 3.1, B); g.skylight(-1.8, 1.6, B, 1.5, 1.3); s.pipe(8.3, .1, B - .3)
    crow(g, -7.6, B + .45, z0 + .1, 1.2)
    zoo_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/sklep_zoologiczny.glb")
    g.mission = {"mission_title": "Zwierzyniec", "mission_pay": 1.45, "mission_time": 1.2, "district": 1,
                 "mission_text": "Sklep zoologiczny się przenosi, z lokatorami. Akwaria nieście równo, klatkami nie rzucajcie: rygle puszczają od jednego stuknięcia. Pusta klatka się nie liczy, więc uciekinierów łapiecie sami."}
    g.scene(f"{SCN}/sklep_zoologiczny.tscn", RES + "sklep_zoologiczny.glb", "sklep zoologiczny", (4, 4, 1, 7), B + 1.6, weight=.8, walk=(-1.1, 1.1, -4.5, z0 - .85))


def zoo_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T
    xb = 4.60; r = random.Random(14); BL, W = "@bl_czarna", "@drewno_jasne"
    g.inner_door("DrzwiZaplecze", "x", xb, -.75, y, .95, 2.10, leaf="drzwi_zaplecze_z", hinge=1, swing=1, slot="@tk_musztarda")
    g.room(R4(X0, xb - P / 2, Z0, Z1), y, c, "@sciana_krem", "@plytki_wzor", skirt=W, lower=(1.0, "@bl_mieta"), crown="@gips")
    g.room(R4(xb + P / 2, X1, Z0, Z1), y, c, "@sciana_mieta", "@linoleum", skirt=W, lower=(1.35, "@plytki_metro"))
    thresholds(g, W)
    g.slab(x0 + .05, x1 - .05, 0, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .2, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .008, "zoolog")
    def paw(x, z, a, k=1.0):                                             # ślady łap na posadzce
        e, q = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a)); o = V(x, y, z)
        F.lathe(g, o, (0, 1, 0), [(.052 * k, .002), (0, .003)], "@tk_pomarancz", 16)
        for i, (u, v) in enumerate(((.050, -.055), (.076, -.020), (.076, .020), (.050, .055))):
            F.lathe(g, o + (e * u + q * v) * k, (0, 1, 0), [(.019 * k, .002), (0, .003)], "@tk_pomarancz", 10)
    px, pz, a = .0, -2.1, 1.6
    for i in range(26):
        a += .20 * math.sin(i * .55) - (.09 if i > 10 else 0); px += math.cos(a) * .27; pz += math.sin(a) * .27; s_ = 1 if i % 2 else -1
        if X0 + .3 < px < xb - .3 and Z0 + .3 < pz < 3.3:
            paw(px - math.sin(a) * .09 * s_, pz + math.cos(a) * .09 * s_, a)
    # ściana akwariów: trzy zbiorniki w obudowie, podświetlone
    a0, a1, zf = -3.35, 1.45, Z1 - .52
    g.soft_hexa([[[V(p, y + q, z) for z in (zf, Z1)] for q in (0, .72)] for p in (a0, a1)], "@bl_niebieska", b=.02); g.soft_hexa([[[V(p, y + q, z) for z in (zf - .02, Z1)] for q in (1.90, 2.55)] for p in (a0 - .02, a1 + .02)], "@bl_niebieska", b=.02); g.boxes.append(("ScianaAkwariow", a0, a1, y, y + 2.55, zf, Z1))
    g.box(a0, a1, y + .72, y + 1.90, Z1 - .04, Z1 - .02, "@tk_granat"); fz = Facade(g, V(0, 0, zf), V(0, 0, -1), 1, 0, 3, "white")
    for i in range(4):
        p = a0 + i * (a1 - a0 - .07) / 3; g.soft_hexa([[[V(p + e, y + q, z) for z in (zf, Z1)] for q in (.72, 1.90)] for e in (0, .07)], "@bl_niebieska", b=.008)
    fish = lambda x, v, z, sl, fin, d, k: (g.loft([(V(x - d * .05 * k, v, z), V(0, .006 * k, 0), V(0, 0, .004 * k)), (V(x - d * .02 * k, v, z), V(0, .030 * k, 0), V(0, 0, .017 * k)), (V(x + d * .015 * k, v, z), V(0, .034 * k, 0), V(0, 0, .021 * k)), (V(x + d * .045 * k, v, z), V(0, .012 * k, 0), V(0, 0, .010 * k)), (V(x + d * .052 * k, v, z), V(0, .002, 0), V(0, 0, .002))], sl, 12), [g.loft([(V(x - d * .045 * k, v, z), V(.006 * k, 0, 0), V(0, 0, .003 * k)), (V(x - d * .085 * k, v + q * .034 * k, z), V(.010 * k, 0, 0), V(0, 0, .002 * k)), (V(x - d * .092 * k, v + q * .040 * k, z), V(.001, 0, 0), V(0, 0, .001))], fin, 7) for q in (-1, 1)], g.ball(x + d * .030 * k, v + .009 * k, z - .018 * k, .010 * k, .011 * k, .006 * k, "bl_biala", 9, 6), g.ball(x + d * .033 * k, v + .010 * k, z - .023 * k, .005 * k, .006 * k, .003 * k, "czarny", 7, 5))
    sl = ("pomarancz", "zolty", "bl_roz", "bl_czerwona", "bl_mieta", "tk_fiolet", "bl_biala")
    for i in range(3):
        p0 = a0 + .07 + i * (a1 - a0 - .07) / 3; p1 = p0 + (a1 - a0 - .07) / 3 - .07; pm = (p0 + p1) / 2
        g.box(p0, p1, y + .72, y + .80, zf + .02, Z1 - .04, ("@tk_krem", "@bl_blekit", "@tk_pudr")[i]); g.box(p0, p1, y + 1.875, y + 1.90, zf + .05, Z1 - .08, "@swiatlo")
        for j in range(26):
            k = r.uniform(.012, .028); g.ball(r.uniform(p0 + .04, p1 - .04), y + .80, r.uniform(zf + .06, Z1 - .08), k, k * .6, k, r.choice(("tk_szary", "tk_krem", "bl_mieta", "pomarancz")), 7, 5)
        for j in range(5):
            x, z, h = r.choice((r.uniform(p0 + .08, p0 + .35), r.uniform(p1 - .35, p1 - .08))), Z1 - r.uniform(.12, .22), r.uniform(.35, .85)
            for q in range(3):
                g.snake([V(x, y + .79, z), V(x + .05 * math.sin(q * 2 + j), y + .79 + h * .4, z), V(x - .06 * math.sin(q * 2 + j), y + .79 + h * .75, z - .03 * q), V(x + .04 * (q - 1), y + .79 + h, z - .04 * q)], [.012, .016, .013, .002], r.choice(("tk_zielen", "tk_oliwka", "bl_mieta")), 7)
        if i == 0:                                                       # wrak kanapówki, żółta łódź i but
            g.loft([(V(pm - .30, y + 1.02, Z1 - .24), V(0, .02, 0), V(0, 0, .02)), (V(pm - .22, y + 1.02, Z1 - .24), V(0, .11, 0), V(0, 0, .10)), (V(pm + .20, y + 1.02, Z1 - .24), V(0, .12, 0), V(0, 0, .11)), (V(pm + .32, y + 1.02, Z1 - .24), V(0, .03, 0), V(0, 0, .03))], "zolty", 22); F.lathe(g, (pm - .02, y + 1.12, Z1 - .24), (0, 1, 0), [(.075, 0), (.070, .12), (0, .13)], "@zolty", 18); F.sweep(g, [V(pm + .02, y + 1.24, Z1 - .24), V(pm + .02, y + 1.36, Z1 - .24), V(pm + .08, y + 1.37, Z1 - .24)], .010, "@bl_czarna", 7)
            for q in (-.12, .04, .20):
                F.lathe(g, (pm + q, y + 1.03, Z1 - .24 - .108), (0, 0, -1), [(.034, 0), (.036, .010), (.026, .012), (0, .008)], "@bl_blekit", 14)
        elif i == 1:                                                     # kolumny Atlantydy
            for q in (-.22, .22):
                column(g, pm + q, Z1 - .22, y + .79, y + (1.55 if q < 0 else 1.28), .055)
                g.boxes.pop()
            g.box(pm - .34, pm - .06, y + 1.55, y + 1.62, Z1 - .32, Z1 - .12, "@gips")
        else:                                                            # skrzynka na listy i znak ZAKAZ POSTOJU
            F.sweep(g, [V(pm, y + .79, Z1 - .2), V(pm + .05, y + 1.38, Z1 - .2)], .012, "@stal", 8); F.lathe(g, (pm + .055, y + 1.44, Z1 - .215), (0, 0, -1), [(0, 0), (.115, 0), (.115, .008), (.085, .009), (.085, .006), (0, .006)], "@bl_czerwona", 26); F.lathe(g, (pm + .055, y + 1.44, Z1 - .2235), (0, 0, -1), [(.082, 0), (0, .001)], "@bl_niebieska", 24); F.sweep(g, [V(pm - .005, y + 1.50, Z1 - .226), V(pm + .115, y + 1.38, Z1 - .226)], .008, "@bl_czerwona", 6)
        for j in range(8):
            fish(p0 + .16 + (p1 - p0 - .32) * ((j * .618 + i * .3) % 1), y + 1.0 + .75 * ((j * .37 + i * .2) % 1), zf + r.uniform(.07, .16), sl[(j + i * 2) % 7], sl[(j + i * 2 + 3) % 7], 1 if j % 2 else -1, r.uniform(1.0, 1.7))
        g.box(p0, p1, y + .72, y + 1.90, zf + .005, zf + .008, "@szyba")
        g.lamps.append((f"SwiatloAkwarium{i}", pm, y + 1.5, zf - .25, .7, 2.6, (.55, .85, 1)))
    g.decal_on(fz, -(a0 + a1) / 2, y + 1.96, .54, .54, 0, 0, .026, "zoolog"); g.decal_on(fz, -(a0 + .75), y + .10, .52, .52, 2, -.02, .006, "zoolog"); g.decal_on(fz, -(a1 - .8), y + .10, .52, .52, 12, .03, .006, "zoolog")
    # tunele chomików pod sufitem
    yt = y + 3.05
    path = [V(X0 + .35, y + 1.35, 1.75), V(X0 + .35, yt - .3, 1.75), V(X0 + .35, yt, 2.0), V(X0 + .35, yt, Z1 - .65), V(X0 + .65, yt, Z1 - .35), V(1.7, yt, Z1 - .35), V(2.0, yt, Z1 - .65), V(2.0, yt, .4), V(1.7, yt, .1), V(-4.4, yt, .1), V(-4.7, yt, -.2), V(-4.7, yt, Z0 + .35)]
    g.snake(path, [.135] * len(path), "szyba", 18)
    for a_, b_ in zip(path, path[1:]):
        L = np.linalg.norm(b_ - a_); d = F.unit(b_ - a_)
        for i in range(max(1, int(L / 1.15)) + 1):
            o = a_ + d * min(L, i * 1.15); F.lathe(g, o - d * .025, tuple(d), [(.130, 0), (.152, .004), (.152, .046), (.130, .05)], ("@bl_czerwona", "@zolty", "@bl_niebieska", "@tk_zielen")[i % 4], 22)
            if abs(d[1]) < .1 and 0 < i < int(L / 1.15) + 1 and L > 1.5:
                F.sweep(g, [o + V(0, .15, 0), V(o[0], y + c - y - .0, o[2])], .008, "@chrom", 6)
    for x, z, yaw in ((-6.1, Z1 - .35, 90), (-1.2, Z1 - .35, 90), (-.6, .1, -90), (-2.9, .1, -90), (2.0, 2.0, 180)):
        pet(g, "chomik", x, yt - .115, z, .95, yaw)
    F.lathe(g, (X0 + .35, y + 1.10, 1.75), (0, 1, 0), [(0, 0), (.24, 0), (.26, .02), (.26, .24), (.15, .27), (0, .27)], "@bl_mieta", 28)
    # zachodnia lada na klatki
    g.soft_hexa([[[V(p, y + q, z) for z in (-.55, 2.95)] for q in (.06, .60)] for p in (X0, X0 + .56)], "@tk_musztarda", b=.015); g.soft_hexa([[[V(p, y + q, z) for z in (-.60, 3.0)] for q in (.60, .64)] for p in (X0, X0 + .62)], W, b=.010); g.box(X0, X0 + .50, y, y + .06, -.50, 2.90, BL); g.boxes.append(("LadaKlatki", X0, X0 + .62, y, y + .64, -.60, 3.0))
    fw = Facade(g, V(X0 + .56, 0, 1.2), V(1, 0, 0), 1, 0, 1, "white")
    for i in range(5):
        u = -1.40 + i * .70; F.rb(fw, u - .32, u + .32, y + .11, y + .55, 0, .016, W, .010); F.lathe(g, fw.P(u, y + .46, .016), fw.n, [(.018, 0), (.022, .014), (0, .022)], "@zloto", 14)
        for q, w in enumerate(((0, -.03), (-.035, .012), (-.012, .034), (.012, .034), (.035, .012))):
            F.lathe(g, fw.P(u + w[0] * 1.6, y + .30 + w[1] * 1.6, .016), fw.n, [(.038 if q == 0 else .016, 0), (.034 if q == 0 else .013, .006), (0, .007)], "@tk_pomarancz", 14)
    D("x", X0, 1, .20, 1.45, .60, 5, .02); D("x", X0, 1, 2.72, 1.30, .46, 11, -.03)
    # podest w witrynie
    g.soft_hexa([[[V(p, y + q, z) for z in (Z0, Z0 + 1.05)] for q in (0, .22)] for p in (X0, -2.15)], W, b=.015); g.box(X0 + .02, -2.18, y + .22, y + .235, Z0 + .02, Z0 + 1.02, "@tk_zielen"); g.boxes.append(("PodestWitryna", X0, -2.15, y, y + .235, Z0, Z0 + 1.05))
    for i in range(70):                                                  # sztuczna trawa
        x, z = r.uniform(X0 + .05, -2.25), r.choice((Z0 + r.uniform(.03, .09), Z0 + r.uniform(.93, 1.0))); F.sweep(g, [V(x, y + .23, z), V(x + r.uniform(-.02, .02), y + .23 + r.uniform(.05, .10), z)], .005, "@tk_oliwka", 5)
    # okrągły stół na kule
    tx, tz = -2.75, 1.15
    F.lathe(g, (tx, y, tz), (0, 1, 0), [(0, 0), (.36, 0), (.38, .02), (.34, .05), (.10, .10), (.075, .20), (.075, .55), (.14, .66), (.16, .69), (0, .69)], "@bl_niebieska", 28); F.lathe(g, (tx, y + .69, tz), (0, 1, 0), [(0, 0), (.64, 0), (.66, .015), (.66, .035), (.64, .05), (0, .05)], W, 40); g.boxes.append(("StolKule", tx - .52, tx + .52, y, y + .74, tz - .52, tz + .52))
    # postument papugi
    qx, qz = -5.55, 1.35
    g.soft_hexa([[[V(qx + p, y + q, qz + z) for z in (-.34, .34)] for q in (0, .46)] for p in (-.34, .34)], "@tk_musztarda", b=.03); g.boxes.append(("Postument", qx - .34, qx + .34, y, y + .46, qz - .34, qz + .34)); g.decal_on(Facade(g, V(qx, 0, qz - .34), V(0, 0, -1), 1, 0, 1, "white"), 0, y + .03, .40, .40, 4, 0, .004, "zoolog")
    # kasa z szafką i żółwiem, który uciekł w marcu
    a, b, zc = 2.35, 3.95, 1.55
    g.soft_hexa([[[V(p, y + q, zc + o) for o in (0, .55)] for q in (0, .92)] for p in (a, b)], "@bl_mieta", b=.03); g.soft_hexa([[[V(p, y + q, zc + o) for o in (-.05, .60)] for q in (.92, .97)] for p in (a - .05, b + .05)], W, b=.014); g.boxes.append(("Kasa", a - .05, b + .05, y, y + .97, zc - .04, zc + .60)); yk = y + .97
    fk = Facade(g, V((a + b) / 2, 0, zc), V(0, 0, -1), 1, 0, 1, "white"); g.decal_on(fk, .36, y + .20, .62, .62, 7, .02, .006, "zoolog"); g.decal_on(fk, -.38, y + .20, .62, .62, 10, -.02, .006, "zoolog")
    g.soft_hexa([[[V(3.45 + p, yk + q, zc + .28 + o) for o in (-.17, .17)] for q in (0, .13)] for p in (-.20, .20)], "@tk_krem", b=.02); g.soft_hexa([[[V(3.45 + p, yk + .13 + q, zc + .28 + o + q * .3) for o in (.0, .10)] for q in (0, .17)] for p in (-.18, .18)], "@tk_krem", b=.015)
    for i in range(12):
        F.lathe(g, (3.33 + (i % 4) * .06, yk + .13, zc + .15 + (i // 4) * .04), (0, 1, 0), [(.014, 0), (.014, .012), (0, .014)], ("@bl_czerwona", "@bl_biala", "@zolty")[i // 4], 9)
    g.box(3.33, 3.57, yk + .20, yk + .28, zc + .335, zc + .345, "@ekran"); pet(g, "zolw", 2.72, yk, zc + .26, 1.0, 200)
    F.lathe(g, (3.02, yk, zc + .16), (0, 1, 0), [(0, 0), (.055, 0), (.060, .01), (.060, .16), (.05, .17), (.05, .155), (0, .155)], "@bl_roz", 20); [F.sweep(g, [V(3.02 + .02 * math.cos(i * 1.3), yk + .10, zc + .16 + .02 * math.sin(i * 1.3)), V(3.02 + .05 * math.cos(i * 1.3), yk + .24 + .01 * (i % 2), zc + .16 + .05 * math.sin(i * 1.3))], .009, "@tk_pudr", 7) for i in range(5)]
    # regał za kasą
    for v in (.55, 1.05, 1.55, 2.05):
        g.soft_hexa([[[V(p, y + v + q, z) for z in (Z1 - .34, Z1 - .005)] for q in (-.035, 0)] for p in (2.05, 4.45)], W, b=.006)
    for x in (2.05, 3.25, 4.45):
        g.soft_hexa([[[V(x + e, y + q, z) for z in (Z1 - .35, Z1 - .005)] for q in (0, 2.40)] for e in (-.020, .020)], W, b=.006)
    g.boxes.append(("Regal", 2.03, 4.47, y, y + 2.4, Z1 - .35, Z1)); pal = ("@bl_czerwona", "@zolty", "@bl_niebieska", "@tk_zielen", "@bl_roz", "@pomarancz", "@bl_mieta")
    for j, v in enumerate((.035, .55, 1.05, 1.55, 2.05)):
        x = 2.13
        while x < 4.32:
            w, h = r.uniform(.10, .19), r.uniform(.16, .36)
            if abs(x + w / 2 - 3.25) < w / 2 + .04:
                x = 3.29; continue
            sl_ = pal[r.randrange(7)]; t = (j + int(x * 7)) % 3
            if t == 0:                                                   # puszki
                for q in range(2):
                    F.lathe(g, (x + w / 2, y + v + q * .105, Z1 - .17), (0, 1, 0), [(0, 0), (.055, 0), (.058, .006), (.055, .012), (.055, .088), (.058, .094), (.055, .100), (0, .100)], sl_, 18)
                    F.lathe(g, (x + w / 2, y + v + q * .105 + .03, Z1 - .17), (0, 1, 0), [(.0555, 0), (.0562, .002), (.0562, .038), (.0555, .04)], "@tk_biel", 18)
            elif t == 1:                                                 # pudełka
                g.soft_hexa([[[V(p, y + v + q, z) for z in (Z1 - .28, Z1 - .08)] for q in (0, h)] for p in (x + .005, x + w - .005)], sl_, b=.006); F.rb(Facade(g, V(x + w / 2, 0, Z1 - .28), V(0, 0, -1), 1, 0, 1, "white"), -w * .32, w * .32, y + v + h * .30, y + v + h * .72, 0, .004, "@tk_biel", .001)
            else:                                                        # torby
                g.loft([(V(x + w / 2, y + v + .004, Z1 - .18), V(w * .44, 0, 0), V(0, 0, .055)), (V(x + w / 2, y + v + h * .5, Z1 - .18), V(w * .48, 0, 0), V(0, 0, .070)), (V(x + w / 2, y + v + h * .85, Z1 - .18), V(w * .45, 0, 0), V(0, 0, .020)), (V(x + w / 2, y + v + h, Z1 - .18), V(w * .45, 0, 0), V(0, 0, .006))], sl_[1:], 14)
            x += w + .025
    # drabinka z kanarkami w oknie, paleta z karmą
    F.sweep(g, [V(1.75, y + 2.55, Z0 + .28), V(4.2, y + 2.55, Z0 + .28)], .016, W, 9)
    for i, x in enumerate((2.1, 2.45, 3.1, 3.62, 3.86)):
        pet(g, "kanarek", x, y + 2.565, Z0 + .28, 1.05, (170, 10, 190, 150, 30)[i])
    for x in (1.85, 4.1):
        F.sweep(g, [V(x, y + 2.55, Z0 + .28), V(x, c, Z0 + .28)], .005, "@sznur", 6)
    for i in range(5):
        g.soft_hexa([[[V(1.55 + p * 1.75, y + .10 + q, Z0 + .12 + i * .16 + o) for o in (0, .12)] for q in (0, .022)] for p in (0, 1)], W, b=.005)
    for x in (1.60, 2.36, 3.16):
        g.box(x, x + .09, y, y + .10, Z0 + .13, Z0 + .86, W)
    g.boxes.append(("Paleta", 1.55, 3.30, y, y + .122, Z0 + .12, Z0 + .88))
    for i, (x, z) in enumerate(((-6.4, .9), (-1.0, 1.0), (3.0, .2))):
        g.light(f"LampaSklep{i}", x, c, z - .35, 1.7, 6.5, (1, .88, .70), style="wisz")
    g.switch("z", Z0, 1, 1.12, y); D("z", Z0, 1, -1.42, 1.30, .50, 14, .02); D("x", xb - P / 2, -1, .55, 1.40, .62, 13, .02); D("x", xb - P / 2, -1, -1.85, 1.45, .50, 11, -.03)
    # zaplecze: salon fryzjerski dla psów, wanna w pianie, kartony
    X = xb + P / 2
    wx, wz = 7.75, 3.35                                                   # wanna
    g.loft([(V(wx, y + .16, wz), V(.52, 0, 0), V(0, 0, .26)), (V(wx, y + .20, wz), V(.64, 0, 0), V(0, 0, .34)), (V(wx, y + .60, wz), V(.78, 0, 0), V(0, 0, .43)), (V(wx, y + .66, wz), V(.82, 0, 0), V(0, 0, .47)), (V(wx, y + .69, wz), V(.80, 0, 0), V(0, 0, .45)), (V(wx, y + .66, wz), V(.74, 0, 0), V(0, 0, .39)), (V(wx, y + .60, wz), V(.72, 0, 0), V(0, 0, .37))], "ceramika", 40)
    for q in (-1, 1):
        for w in (-1, 1):
            g.snake([V(wx + q * .50, y + .24, wz + w * .22), V(wx + q * .60, y + .13, wz + w * .28), V(wx + q * .56, y + .03, wz + w * .30)], [.035, .032, .042], "zloto", 10)
    for i in range(60):
        t, q = r.uniform(0, 6.28), math.sqrt(r.random()); k = r.uniform(.05, .11); g.ball(wx + .62 * q * math.cos(t), y + .63 + r.uniform(0, .06) + (.10 if q < .4 else 0), wz + .30 * q * math.sin(t), k, k * .85, k, "tk_biel", 10, 7)
    g.ball(wx + .28, y + .84, wz - .04, .075, .055, .065, "zolty", 16, 10); g.ball(wx + .22, y + .92, wz - .06, .045, .042, .042, "zolty", 14, 9); g.ball(wx + .175, y + .915, wz - .075, .022, .010, .018, "pomarancz", 10, 7); [g.ball(wx + .195, y + .935, wz - .06 + q * .026, .007, .008, .006, "czarny", 8, 6) for q in (-1, 1)]      # kaczka
    g.boxes.append(("Wanna", wx - .80, wx + .80, y, y + .69, wz - .45, wz + .45)); F.sweep(g, [V(wx, y + .75, Z1 - .02), V(wx, y + 1.02, Z1 - .06), V(wx, y + 1.06, Z1 - .22), V(wx, y + .98, Z1 - .30)], .020, "@chrom", 10)
    sx, sz = 5.75, 3.55                                                   # stół do strzyżenia i suszarka-hełm
    F.lathe(g, (sx, y, sz), (0, 1, 0), [(0, 0), (.30, 0), (.31, .02), (.10, .06), (.045, .08), (.045, .72), (0, .72)], "@chrom", 26); g.soft_hexa([[[V(sx + p, y + q, sz + o) for o in (-.30, .30)] for q in (.72, .79)] for p in (-.50, .50)], "@bl_roz", b=.03); g.boxes.append(("StolFryzjer", sx - .5, sx + .5, y, y + .79, sz - .30, sz + .30))
    F.sweep(g, [V(sx + .44, y + .78, sz + .20), V(sx + .44, y + 1.65, sz + .20), V(sx + .30, y + 1.74, sz + .14), V(sx + .15, y + 1.70, sz + .08)], .018, "@chrom", 9); g.loft([(V(sx + .12, y + 1.78, sz + .06), V(.03, 0, 0), V(0, 0, .03)), (V(sx + .12, y + 1.74, sz + .06), V(.13, 0, 0), V(0, 0, .13)), (V(sx + .12, y + 1.58, sz + .06), V(.18, 0, 0), V(0, 0, .18)), (V(sx + .12, y + 1.50, sz + .06), V(.18, 0, 0), V(0, 0, .18)), (V(sx + .12, y + 1.52, sz + .06), V(.15, 0, 0), V(0, 0, .15))], "bl_mieta", 26)
    for i in range(16):                                                  # kłaki na podłodze
        x, z = sx + r.uniform(-.8, .8), sz + r.uniform(-.85, -.35); g.ball(x, y + .012, z, r.uniform(.03, .07), .012, r.uniform(.03, .06), r.choice(("pomarancz", "tk_krem", "drewno_ciemne")), 9, 5)
    D("z", Z1, -1, 5.0, 1.45, .62, 15, .02); D("x", X, 1, 2.2, 1.40, .55, 14, -.02)
    g.light("LampaZaplecze", 6.6, c, .7, 1.7, 6.0, (1, .92, .80)); g.switch("x", X, 1, -.05, y)
    # wieszak na smycze
    f = g.on_wall("x", X1, -1, 1.7); su = f.u[2]
    F.rb(f, -.55, .55, y + 1.70, y + 1.80, 0, .03, W, .008)
    for i in range(6):
        u = -.45 + i * .18; o = f.P(u, y + 1.72, .05); F.sweep(g, [f.P(u, y + 1.75, .03), o], .008, "@chrom", 7); F.sweep(g, [o, o + V(-.01, -.30, -.03), o + V(-.01, -.52 - .05 * (i % 2), 0), o + V(-.01, -.30, .03), o], .010, pal[i], 7)
    q = g.slot; yk = y + .64; pw = y + .235
    q("Zygmunt", "m_waz", X0 + .30, yk, .10, 90); q("ChomikA", "m_chomik", X0 + .30, yk, 1.10, 90); q("ChomikB", "m_chomik", X0 + .30, yk, 2.45, 90)
    q("AkwariumA", "m_akwarium_xl", -7.35, y, Z1 - .32, 180); q("AkwariumB", "m_akwarium_xl", -4.55, y, Z1 - .32, 180)
    for i in range(3):
        t = math.tau * i / 3 + .5; q(f"Kula{i + 1}", "m_kula", tx + .36 * math.cos(t), y + .74, tz + .36 * math.sin(t), 180 + i * 40)
    q("Henryk", "m_papuga", qx, y + .46, qz, 180); q("Papuga2", "m_papuga", 4.12, y, Z0 + .50, 330)
    q("Buda", "m_buda", -7.85, pw, Z0 + .54, 180); q("KanapaPsa", "m_kanapa_psa", -6.35, pw, Z0 + .50, 180); q("DrapakA", "m_drapak", -4.75, pw, Z0 + .52, 180); q("KanapaPsaB", "m_kanapa_psa", -3.25, pw, Z0 + .50, 180)
    for i in range(3):
        q(f"Karma{i + 1}", "m_karma", 1.85 + i * .56, y + .122, Z0 + .50, 180)
    q("DrapakB", "m_drapak", 8.20, y, -2.15, 0); q("BudaB", "m_buda", 6.35, y, -1.95, 0); q("ChomikC", "m_chomik", 8.25, y, .55, 270); q("KarmaZ1", "m_karma", 5.0, y, 1.25, 90); q("KarmaZ2", "m_karma", 5.0, y, 1.85, 90); q("KwietnikZ", "m_kwietnik", 7.35, y, -2.25, 0)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


BUILD = {"sklep_zoologiczny": zoologiczny, "dom_pogrzebowy": pogrzebowy, "silownia": silownia}
