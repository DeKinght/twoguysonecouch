"""Budynki specjalne: rzadkie, dobrze płatne zlecenia. Uruchamiane przez missions.py."""
import math
import random

import numpy as np

import club as KL
import fittings as F
import gymkit as KG
import grave as GR
import haunt as HT
import zookit as ZK
import villa as VL
from geo import Facade, V
from missions import OUT, RES, SCN, R4, door_ramp, head_of, leaf_base, lever, node, thresholds
from missions_city import puddle, rosette, sculptor, slip_node
from rek import rek
from stapl import frame
from walkin import P, T, Walk


def leaves():
    gym_leaves()
    zoo_leaves()
    manor_leaves()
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
    g.box(px - 1.95, px + 1.95, 0, y - .02, pz - .28, z0 + .02, "stone"); g.slab(px - 1.95, px + 1.95, 0, y - .02, pz - .28, z0, name="Portyk"); door_ramp(g, px, pz - .28, 2.7, y - .02, slot="stone", mat=False)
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
    extra = funeral_inside(g, x0, x1, z0, z1, y, c) + funeral_yard(g, z0)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/dom_pogrzebowy.glb")
    g.mission = {"mission_title": "The Final Move", "mission_pay": 1.6, "mission_time": 1.15, "district": 1,
                 "mission_text": "The funeral home's changing its address. The coffins are empty, almost certainly. Carry them level, like a tray of soup. Tilt one and the lid opens, and the client sees it."}
    g.scene(f"{SCN}/dom_pogrzebowy.tscn", RES + "dom_pogrzebowy.glb", "funeral home", (1, 4, 0, 9), B + 4.4, weight=.5, walk=(px - 1.0, px + 1.0, -4.5, pz - .28), extra=extra,
            scripts={"guest": "res://scripts/houses/house_guest.gd", "cue": "res://scripts/houses/cue_sign.gd", "pipes": "res://scripts/houses/pipe_organ.gd", "peek": "res://scripts/houses/peek_coffin.gd", "hearse": "res://scripts/houses/hearse.gd", "hearse_kit": RES + "zab_karawan.glb"})


def funeral_props(g, y, X0, X1, Z0, Z1, hx, sx, mz):
    """Pogrzeb jako program na żywo: mównica z guzikiem, tablica dla publiczności, żałobnicy, organy, sklepik, bufet, stojąca trumna z lokatorem."""
    BL = "@bl_czarna"; W = lambda ax, cc, sd, a, v=0.0: Facade(g, V(cc, y + v, a) if ax == "x" else V(a, y + v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, BL)
    S = lambda f, u, v, w, cell, t=0.0, d=.008: g.decal_on(f, u, v, w, w, cell, t, d, "pogrzeb2"); za, py = .80, y + .14
    with rek(g, "pog_lawy_a") as q:
        [GR.pew(q, -4.70 + i * 1.02, Z0 + .30, za - .78, y, i) for i in range(4)]
    with rek(g, "pog_lawy_b") as q:
        [GR.pew(q, -4.70 + i * 1.02, za + .78, Z1 - .30, y, i + 6) for i in range(4)]
    # podest: mównica, portret, kwiaty, organy, dym
    lx, lz = -6.55, 2.28; P = frame((lx, py, lz), 90)
    with rek(g, "pog_mownica") as q:
        GR.lectern(q, frame((lx, py, lz), 90)); KL.boxer(q, frame((lx - .55, py, lz), 90))(-.30, .30, 0, .20, -.24, .24, "drewno_ciemne", .014)
    g.boxes += [("Mownica", lx - .24, lx + .24, y, py + 1.12, lz - .30, lz + .30), ("Stopien", lx - .79, lx - .31, y, py + .20, lz - .30, lz + .30)]
    g.toy("kwestia", *P(.22, 1.16, -.02), 90, (.24, .20, .24)); g.toy("mowa", *P(-.10, 1.36, .10), 90, (.38, .50, .30))
    sy, sz_ = y + 2.72, 2.74
    with rek(g, "pog_tablica") as q:
        GR.cue_frame(q, -6.10, sy, sz_, c=3.75)
    with rek(g, "pog_portret") as q:
        E = GR.easel(q, frame((-8.00, py, -.52), 72)); g.boxes.append(("Sztaluga", -8.12, -7.82, py, py + 1.45, -.83, -.33))
    E = frame((-8.00, py, -.52), 72); T = lambda u, v, d: E(u, .57 + v, .055 - v * .07 + .017 + d); g.poly([T(a, b, 0) for a, b in ((-.31, .055), (.31, .055), (.31, .735), (-.31, .735))], "@pogrzeb2", E(0, 0, 1) - E(0, 0, 0), uv2=[(.0225, .248), (.2275, .248), (.2275, .003), (.0225, .003)])
    with rek(g, "pog_kwiaty", False) as q:
        for i, (x, z, k) in enumerate(((-5.74, -.78, 1.15), (-5.74, 2.42, 1.15), (-8.30, 3.15, .95), (1.62, -.10, .90))):
            GR.bouquet(q, x, z, y, k, i + 2); g.boxes.append(("Kwiaty", x - .15, x + .15, y, y + .60 * k, z - .15, z + .15))
    ox, oz = -7.32, -1.86; O = frame((ox, y, oz), 90)
    with rek(g, "pog_organy") as q:
        GR.organ_console(q, frame((ox, y, oz), 90))
    g.boxes += [("Organy", ox - .33, ox + .28, y, y + 1.30, oz - .66, oz + .66), ("LawaOrgany", ox + .47, ox + .77, y, y + .50, oz - .40, oz + .40)]; g.toy("organy", *O(0, .98, .22), 90, (1.10, .56, .46))
    with rek(g, "pog_dym") as q:
        KL.smoker(q, -6.26, 1.70, py, 90)
    g.boxes.append(("Dymiarka", -6.48, -6.04, py, py + .28, 1.52, 1.88)); g.toy("dymiarka", -6.20, py + .20, 1.70, 90, (.42, .42, .52), None, (), ["Heaven effect, 49 dollars. Angels are extra.", "The harpist's sick. Kevin's on kazoo.", "Heaven smells like strawberries.", "The client's ascending. Oh, no, it's the fog."]); S(W("z", Z0, 1, -6.05), 0, 1.50, .62, 14, .02)
    # tył sali: bufet i sklepik
    bx0, bx1, bz0, bz1 = -.98, .72, 1.44, 2.08      # dalej od sklepiku, bo kanapa z biura (2,14 m) musi tu skręcić
    with rek(g, "pog_bufet") as q:
        GR.buffet(q, bx0, bx1, bz0, bz1, y)
    S(W("z", bz0 - .035, -1, -.13), 0, .10, .66, 2, 0, .012); g.toy("bufet", -.13, y + .92, bz0 + .26, 180, (1.50, .40, .60)); fs = W("z", Z1, -1, -.36)
    with rek(g, "pog_sklepik") as q:
        GR.gift_shop(q, KG.at(q, fs))
    S(fs, 0, 2.14, 1.0, 1, .01, .09); S(fs, -.18, 1.70, .21, 4, 0, .135); g.boxes.append(("Sklepik", -1.36, .64, y, y + 1.26, Z1 - .37, Z1)); g.toy("pamiatki", -.36, y + 1.05, Z1 - .30, 180, (1.80, 1.10, .40))
    S(W("z", Z1, -1, -3.10), 0, 1.35, .66, 9, -.02); S(W("x", hx, -1, .22), 0, .62, 1.10, 10)
    # salon: trumna na stojąco
    cz = .56
    with rek(g, "pog_stojaca") as q:
        GR.standing_coffin(q, frame((sx + .34, y, cz), 90))
    g.boxes.append(("Stojaca", sx, sx + .54, y, y + 1.86, cz - .50, cz + .50)); g.lamps.append(("LampaStojaca", sx + 1.25, y + 2.5, cz - .2, 1.2, 3.4, (1, .86, .66))); S(W("x", sx, 1, cz), 0, 1.98, .86, 3, .01)
    # biuro: regał-trumna z kawą i Haroldem, pracownik miesiąca
    fk = W("z", mz + .06, 1, 3.02)
    with rek(g, "pog_regal") as q:
        GR.coffin_shelf(q, KG.at(q, fk))
    g.boxes.append(("RegalKawa", 2.62, 3.42, y, y + 2.05, mz + .06, mz + .37)); g.toy("kawa_urna", 3.02, y + .95, mz + .30, 0, (.80, .46, .30)); S(W("z", mz + .06, 1, 3.86), 0, 1.30, .56, 15, .03)
    fb = W("z", mz + .06, 1, 5.35)
    for i in range(3):
        u = -.80 + i * .80; F.rb(fb, u - .28, u + .28, 1.34, 2.04, 0, .030, "@zloto", .012); g.decal_on(fb, u, 1.375, .63, .63, 12, (0, .02, -.05)[i], .036, "pogrzeb2")
    hs = "1.45, 1.72, 1.95, 2.12, 2.20, 2.12, 1.95, 1.72, 1.45"; seat = y + .50
    out = [node("Piszczalki", "Node3D", 71550010, "pipes", X0 + .13, y + 1.05, za, 90, f"heights = PackedFloat32Array({hs})\n"), node("Tablica", "Node3D", 71550011, "cue", -6.10, sy, sz_, 90),
           node("Trumna500", "Area3D", 71550012, "peek", sx + .34, y, cz, 90), node("Lokator", "Node3D", 71550013, "guest", sx + .30, y + .06, cz, -90, 'kinds = PackedInt32Array(0, 4, 7, 8)\nclips = PackedStringArray("Idle_3", "Listening_Gesture")\nkey = 4\n'),
           node("Dyrektor", "Node3D", 71550014, "guest", lx - .54, py + .20, lz, -90, 'kinds = PackedInt32Array(9)\nclips = PackedStringArray("Talk_with_Hands_Open", "Talk_Passionately", "Talk_with_Right_Hand_Open")\nkey = 5\n')]
    crowd = (("Wdowa", 2, -4.72, -.62, "Listening_Gesture"), ("Kuzyn", 4, -3.70, 2.30, "Idle_3"), ("Turysta", 8, -2.68, -1.50, "Talk_with_Right_Hand_Open"), ("Szwagier", 6, -4.72, 1.98, "Idle_3"), ("Sasiadka", 5, -1.66, 2.95, "Phone_Conversation"), ("Taksowkarz", 7, -3.70, -.60, "Idle_3"))
    for i, (nm, k, x, z, clip) in enumerate(crowd):
        out.append(node(nm, "Node3D", 71550020 + i, "guest", x, seat, z, 90, f'kinds = PackedInt32Array({k})\nclips = PackedStringArray("Idle_3", "{clip}")\nsit = true\ncrowd = true\nkey = {i + 6}\n'))
    out.append(node("Glodny", "Node3D", 71550030, "guest", 1.02, y, 1.76, 90, 'kinds = PackedInt32Array(3)\nclips = PackedStringArray("Idle_3", "Talk_with_Hands_Open")\ncrowd = true\nkey = 14\n'))
    g.toy("zalobnik", -4.60, y + 1.02, -.62, -90, (.62, .80, .70)); g.toy("zalobnik", -2.56, y + 1.02, -1.50, -90, (.62, .80, .70), None, (), ["\"Excuse me, when does the tour start?\"", "\"Great escape room. Where are the clues?\"", "He took a picture. With flash. Of the client.", "\"The guidebook gave it five stars.\""]); g.toy("zalobnik", 1.05, y + .95, 2.28, 0, (.60, 1.30, .60), None, (), ["\"I'd known him since… which cake is that?\"", "\"Third funeral this week. This one has the best shrimp.\"", "\"I'm not crying. It's the horseradish.\"", "He slipped a sandwich up his sleeve. Respect."])
    return out


def funeral_yard(g, z0):
    """Przed domem: cmentarzyk pokazowy (z ręką) po lewej, karawan-lowrider po prawej."""
    SGN = lambda f, u, v, w, cell, d=.004: g.decal_on(f, u, v, w, w, cell, 0, d, "pogrzeb2"); gz = z0 - 1.12; rows = ((-8.15, 0, 5, .34, .80), (-7.10, 2, 7, .28, .74), (-6.05, 1, 6, .33, .78), (-5.00, 3, 8, .36, .78), (-3.95, 4, 13, .33, .74))
    with rek(g, "pog_nagrobki") as q:
        for i, (x, kind, cell, w, h) in enumerate(rows):
            GR.tombstone(q, frame((x, 0, gz), 180 + (0, 4, -7, 2, -3)[i]), kind, w, h); g.boxes.append(("Nagrobek", x - w, x + w, 0, h, gz - .12, gz + .12))
        GR.fence(q, -8.78, -3.30, gz - 1.42); GR.spade(q, frame((-5.52, .02, gz - .75), 30, 1, 9))
    with rek(g, "pog_groby", False) as q:
        for i, (x, *_) in enumerate(rows):
            GR.plot(q, x, gz - .17, 0, .38, .98, i + 3, i == 2)
    g.boxes.append(("Plotek", -8.82, -3.26, 0, .66, gz - 1.45, gz - 1.39))
    for i, (x, kind, cell, w, h) in enumerate(rows):
        T = frame((x, 0, gz), 180 + (0, 4, -7, 2, -3)[i]); d = {0: .077, 1: .072, 2: .061, 3: .072, 4: .102}[kind]; f = Facade(g, T(0, .11, d), T(0, 0, 1) - T(0, 0, 0), 1, 0, 1, "white"); c = {0: .14, 1: .12, 2: .22, 3: -.04, 4: .10}[kind]; SGN(f, 0, c, {0: .56, 1: .56, 2: .46, 3: .56, 4: .48}[kind], cell)
    g.toy("reka", -6.05, .17, gz - .66, 180, (.62, .60, .72), "zab_reka"); crow(g, -8.15, .92, gz, .95)
    hx_, hz = 6.35, z0 - 1.55
    with rek(g, "pog_parking") as q:
        VL.sign_post(q, frame((8.28, 0, hz + .55), 180), .66, .46, .92)
    P = frame((8.28, 0, hz + .55), 180); g.decal_on(Facade(g, P(0, 0, .016), V(0, 0, -1), 1, 0, 1, "white"), 0, .82, .66, .66, 11, 0, .004, "pogrzeb2"); g.boxes += [("Znak", 8.24, 8.32, 0, 1.4, hz + .51, hz + .59), ("Karawan", hx_ - 1.46, hx_ + 1.50, 0, 1.05, hz - .76, hz + .76), ("KarawanDach", hx_ - .55, hx_ + 1.40, 1.05, 1.86, hz - .60, hz + .60)]; g.toy("karawan", hx_, .85, hz - .72, 180, (2.60, 1.30, .44))
    return [node("Karawan", "Node3D", 71550040, "hearse", hx_, 0, hz, -90, 'extra = ExtResource("hearse_kit")\n')]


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
    g.box(X0, X0 + .24, y + .92, y + 1.06, za - .78, za + .78, "@drewno_mahon"); g.boxes.append(("Piszczalki", X0, X0 + .24, y, y + 3.2, za - .78, za + .78)); g.box(X0, X0 + .18, y + .14, y + .92, za - .70, za + .70, "@boazeria")
    chandelier(g, "ZyrandolPrzod", -4.6, za, c, y, 2.0, 7.0); chandelier(g, "ZyrandolTyl", -.6, za, c, y, 1.7, 6.5)
    g.lamps.append(("SwiatloPodest", -7.3, y + 2.7, za, 1.1, 4.0, (1, .70, .45)))
    D("z", Z0, 1, -4.75, 1.40, .58, 8, .02); D("x", hx, -1, 1.30, 1.35, .60, 14, -.02); D("z", Z1, -1, 1.28, 1.40, .55, 15, .03); D("x", hx, -1, 2.35, 1.40, .55, 5, .02)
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
    q = g.slot; py = y + .14
    q("Katafalk", "m_katafalk", -7.35, py, za, 90); q("TrumnaGlowna", "m_trumna", -7.35, py, za, 90, "Katafalk")
    q("KandelabrL", "m_kandelabr", -6.45, py, -.62, 90); q("KandelabrP", "m_kandelabr", -8.15, py, 2.25, 90)
    q("WieniecA", "m_wieniec", -5.55, y, -1.98, 60); q("WieniecB", "m_wieniec", -5.60, y, 3.62, 120)
    q("Fisharmonia", "m_fisharmonia", -7.65, y, Z1 - .36, 180); q("Zegar", "m_zegar", -1.02, y, Z0 + .32, 0); q("Kwietnik", "m_kwietnik", 8.28, y, 2.74, 270); q("Parasole", "m_parasole", 1.62, y, Z0 + .35)
    q("TrumnaDab", "m_trumna", 3.85, y + .48, -1.35, 90, only=("trumna_debowa",)); q("TrumnaTurbo", "m_trumna", 5.65, y + .48, -1.35, 90, only=("trumna_turbo",))
    for i, x in enumerate((4.55, 5.55, 6.55)):
        q(f"Urna{i + 1}", "m_urna", x, y + .95, zb - .20, 180)
    q("Aniol", "m_aniol", 8.12, y, .62, 235); q("Nagrobek", "m_nagrobek", 7.95, y, -1.85, 300)
    q("Biurko", "biurko_drewniane", 6.6, y, 2.75, 180); q("Fotel", "fotel_biurowy", 6.6, y, 3.55, 180); q("Maszyna", "m_maszyna_pisania", 6.6, y, 2.75, 180, "Biurko"); q("Krzeslo", "m_krzeslo", 6.1, y, 1.90, 0)
    q("Kanapa", "m_chesterfield", 4.15, y, Z1 - .62, 180); q("Akta", "szafka_na_dokumenty", 8.10, y, 3.62, 180); q("Globus", "m_globus", 8.2, y, 1.90, 270)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]
    return funeral_props(g, y, X0, X1, Z0, Z1, hx, sx, mz)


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
    g.box(1.25, 3.45, 0, y - .02, z0 - .95, z0 + .02, "concrete"); g.slab(1.25, 3.45, 0, y - .02, z0 - .95, z0, name="Stopien"); door_ramp(g, 2.35, z0 - .95, 2.2, y - .02, mat=False); g.box(1.70, 3.0, y - .02, y - .004, z0 - .80, z0 - .12, "@guma")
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
    g.decal_on(n, 5.0, .55, 1.40, 1.40, 15, 0, .012, "silownia2"); n.box(4.30, 5.70, .55, 1.95, .0, .010, "metal_dark")          # PRZED / PO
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
                 "mission_text": "The gym's moving out, because the ceiling below has stopped asking and started begging. The things are small, the weight isn't. Anything round knows its way down the stairs better than you do."}
    turn = lambda deg: (lambda t: f"{math.cos(t):.4g}, 0, {math.sin(t):.4g}, 0, 1, 0, {-math.sin(t):.4g}, 0, {math.cos(t):.4g}")(math.radians(deg)); extra = [slip_node("Mydlo", 71540040, -6.95, .85, y, 1.45, 1.1, .12, 3.0)]
    for i, (nm, tp, key, deg, a, b, d, more) in enumerate((
            ("Silomierz", "Area3D", "striker", -90, 8.05, y, .25, ""), ("BiezniaBieg", "Node3D", "treadmill", 90, -2.35, 2.88, -.74, "runner = true\n"), ("BiezniaTurbo", "Node3D", "treadmill", 90, -2.35, 2.88, .36, ""),
            ("Biegacz", "Node3D", "guest", -90, -2.25, 2.88 + .13, -.74, 'role = "biegacz"\nkey = 4\n'), ("Wanda", "Node3D", "guest", -31, 5.72, y + .30, 2.70, 'role = "trenerka"\nkey = 5\n'), ("Sauna", "Node3D", "guest", 0, -7.70, y - .10, 3.62, 'role = "sauna"\nkey = 6\n'))):
        extra.append(f'[node name="{nm}" type="{tp}" parent="Shell" unique_id={71540041 + i}]\ntransform = Transform3D({turn(deg)}, {a:g}, {b:g}, {d:g})\nscript = ExtResource("{key}")\n{more}')
    g.scene(f"{SCN}/silownia.tscn", RES + "silownia.glb", "siłownia", (0, 4, 0, 3), B + .5, weight=.8, walk=(1.4, 3.3, -4.5, z0 - .9), extra=extra,
            scripts={"slip": "res://scripts/houses/slip_zone.gd", "striker": "res://scripts/houses/strength_tester.gd", "treadmill": "res://scripts/houses/treadmill.gd", "guest": "res://scripts/houses/gym_guest.gd"})


def ring(g, x0, x1, z0, z1, y, h=.30):
    """Ring: model w gymkit.ring, tu tylko kolizje."""
    with rek(g, "gym_ring") as q:
        KG.ring(q, x0, x1, z0, z1, y, h)
    g.slab(x0, x1, y, y + h, z0, z1, name="Ring"); g.slab(x0 + .25, x1 - .25, y, y + h / 2, z0 - .34, z0, name="RingStopien")
    for x in (x0 + .16, x1 - .16):
        for z in (z0 + .16, z1 - .16):
            g.boxes.append(("Naroznik", x - .07, x + .07, y + h, y + h + 1.25, z - .07, z + .07))


def climb_wall(g, c, side, a0, a1, y0, y1):
    """Ścianka: sklejkowe panele z dziurkami; chwyty to rek_gym_chwyty."""
    f = g.on_wall("x", c, side, 0); su = f.u[2]; nx, ny = 3, 4; w, h = (a1 - a0) / nx, (y1 - y0) / ny
    for i in range(nx):
        for j in range(ny):
            u0, u1 = sorted(((a0 + i * w + .008) * su, (a0 + (i + 1) * w - .008) * su)); F.rb(f, u0, u1, y0 + j * h + .008, y0 + (j + 1) * h - .008, 0, .035, ("@drewno_jasne", "@drewno_jasne", "@tk_musztarda", "@bl_mieta")[(i * 3 + j * 2) % 4], .006)
            for a in range(4):
                for b in range(5):
                    F.lathe(g, f.P(u0 + (a + .5) * (u1 - u0) / 4, y0 + j * h + (b + .5) * h / 5, .035), f.n, [(.010, 0), (.010, .001), (0, .001)], "@czarny", 8)
    with rek(g, "gym_chwyty") as q:
        KG.holds(q, KG.at(q, f), su, a0, a1, y0, y1)


def gym_props(g, y, y2, X0, X1, Z0, Z1, xw, h, c1):
    """Wszystko, co na siłowni żyje: siłomierz, bieżnie, ring z szefem i Wandą, szafki, sauna, lód. Ludzie: scripts/houses/gym_guest.gd."""
    W = lambda ax, cc, sd, a, v=0.0: Facade(g, V(cc, y + v, a) if ax == "x" else V(a, y + v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "@bl_czarna")
    S = lambda f, u, v, w, cell, t=0.0, d=.008, k=None: g.decal_on(f, u, v, w, k or w, cell, t, d, "silownia2"); BL = "@bl_czarna"
    # hala: siłomierz
    P = frame((8.05, y, .25), -90)
    with rek(g, "gym_silomierz") as q:
        KG.striker(q, frame((8.05, y, .25), -90))
    ft = Facade(g, P(0, 0, -.25), P(0, 0, 1) - P(0, 0, 0), 1, 0, 1, BL); S(ft, -.035, .95, .34, 0, 0, .012, 2.75); S(W("x", X1, -1, -.64), 0, 1.66, .86, 1, .02)
    g.boxes += [("Silomierz", 7.52, 8.50, y, y + .16, -.21, .71), ("Silomierz", 8.24, 8.44, y, y + 4.5, -.06, .56)]
    # bar, hokery, menu
    with rek(g, "gym_bar") as q:
        KG.bar(q, 1.45, 3.45, 2.62, 3.12, y)
    with rek(g, "gym_hokery") as q:
        KG.stool(q, 1.95, 2.28, y); KG.stool(q, 2.95, 2.24, y)
    fr = Facade(g, V(2.45, y, 2.67), V(0, 0, -1), 1, 0, 1, BL); F.rb(fr, -.40, .40, .30, .86, .034, .048, BL, .008); g.decal_on(fr, 0, .18, .78, .78, 0, 0, .055, "silownia"); S(W("z", Z1, -1, 1.50), 0, 2.13, .60, 9, .02); g.toy("szejk", 2.70, y + 1.22, 2.88, 180, (.62, .40, .44))
    # gruszka i piłki lekarskie
    fg = W("z", Z0, 1, .45, 1.45)
    with rek(g, "gym_gruszka") as q:
        KG.speed_stand(q, KG.at(q, fg))
    g.toy("gruszka", *fg.P(0, .465, .36), 0, (.40, .55, .40), "zab_gruszka")
    with rek(g, "gym_pilki") as q:
        KG.med_balls(q, 3.42, 4.20, Z0 + .24, y)
    g.boxes.append(("Pilki", 3.38, 4.24, y, y + .84, Z0 + .02, Z0 + .44))
    with rek(g, "gym_opona") as q:
        KG.tire(q, .98, Z0 + .38, y, 0)
    g.boxes.append(("Opona", .54, 1.42, y, y + .92, Z0, Z0 + .50)); S(W("z", Z1, -1, 3.98), 0, 1.22, .70, 12, .015); S(Facade(g, V(1.0, y, 2.25), V(1, 0, 0), 1, 0, 1, BL), 0, .55, .80, 7, .03, .012)
    # ring: dmuchany szef i Wanda
    g.toy("szef_boks", 6.35, y + .30, 1.80, 205, (.72, 1.45, .72), "zab_szef"); g.boxes.append(("SzefBoks", 6.15, 6.55, y + .30, y + 1.70, 1.60, 2.00)); g.toy("trenerka", 5.72, y + 1.15, 2.70, 180, (.60, 1.40, .60)); S(W("z", Z1, -1, 6.60), 0, 2.60, .92, 10, -.02)
    # szatnia: ściana szafek, wyspa, ławka, wózek z ręcznikami, automat
    Q = frame((-2.34, y, Z1 - .465), 180)
    with rek(g, "gym_szafki") as q:
        KG.lockers(q, Q, 6, 2, skip=(1, 10), bare=(9,))
    g.boxes.append(("Szafki", -5.10, -2.34, y, y + 1.96, Z1 - .47, Z1)); g.toy("szafka", *Q(3.5 * .46, .08 + 1.5 * .93, 0), 180, (.46, .93, .20), "zab_szafka")
    with rek(g, "gym_wyspa") as q:
        KG.lockers(q, frame((-4.0, y, .15), 0), 3, 1, h=1.20, d=.30, seed=2); KG.lockers(q, frame((-2.62, y, -.45), 180), 3, 1, h=1.20, d=.30, seed=3, skip=(1,))
    g.boxes.append(("Wyspa", -4.02, -2.60, y, y + 1.31, -.46, .16))
    with rek(g, "gym_lawka") as q:
        KG.bench(q, -4.70, -2.70, 1.725, y)
    g.boxes.append(("LawkaSzatnia", -4.7, -2.7, y, y + .45, 1.55, 1.90)); ww = W("x", xw - h, -1, 2.30)
    with rek(g, "gym_reczniki") as q:
        KG.towel_cart(q, -1.55, 2.30, y)
    S(ww, 0, 1.22, .62, 13, .02); S(W("x", xw - h, -1, .55), 0, 1.22, .95, 8, -.01)
    A = frame((-4.55, y, Z0 + .38), 0)
    with rek(g, "gym_automat") as q:
        KG.vendo(q, A)
    fa = Facade(g, A(0, 0, .30), V(0, 0, 1), 1, 0, 1, BL); S(fa, .335, 1.05, .27, 3, 0, .032, .60); g.boxes.append(("Automat", -5.03, -4.07, y, y + 1.90, Z0, Z0 + .68)); g.toy("gainz", -4.55, y + 1.10, Z0 + .66, 0, (.90, 1.50, .24))
    # natryski: sauna z lokatorem, balia z lodem, umywalki, mydło
    sx1, sz0 = X0 + 1.76, 2.62
    with rek(g, "gym_sauna") as q:
        dx, wx = KG.sauna(q, X0, sx1, sz0, Z1, y)
        KL.boxer(q, frame((X0 + .90, y + 1.76, sz0 - .06), 180))(-.40, .40, 0, .52, -.02, .02, "drewno_mahon", .012)
    fs = Facade(g, V(0, y, sz0), V(0, 0, -1), 1, 0, 1, BL)
    for a, b, v0, v1 in ((dx[0] + .05, dx[1] - .05, .42, 1.62), (wx[0] + .02, wx[1] - .02, .65, 1.41)):
        g.poly([V(a, y + v0, sz0), V(b, y + v0, sz0), V(b, y + v1, sz0), V(a, y + v1, sz0)], "@szyba", V(0, 0, -1))
    S(Facade(g, V(X0 + .90, y + 1.76, sz0 - .06), V(0, 0, -1), 1, 0, 1, BL), 0, -.13, .76, 4, 0, .032); g.boxes.append(("Sauna", X0, sx1 + .04, y, y + 1.76, sz0 - .03, Z1)); g.lamps.append(("LampaSauna", X0 + 1.0, y + 1.45, sz0 + .75, 1.3, 2.4, (1, .55, .25))); g.toy("sauna", X0 + .90, y + 1.0, sz0 - .06, 180, (1.60, 1.50, .24))
    with rek(g, "gym_balia") as q:
        KG.ice_bath(q, -6.20, -1.98, y)
    S(W("z", Z0, 1, -6.02), 0, 1.30, .66, 5, .02); g.toy("balia", -6.20, y + .72, -1.98, 0, (1.02, .44, 1.02))
    fu = W("x", -5.55 - h, -1, 2.92)
    with rek(g, "gym_umywalki") as q:
        f = KG.at(q, fu); KG.sinks(q, f, 1.08); [KG.mirror(q, f, s * .52 - .42, s * .52 + .42, 1.08, 1.86, 4) for s in (-1, 1)]; KL.dryer(q, KG.at(q, W("x", -5.55 - h, -1, -1.12, 1.05)))
    for s in (-1, 1):
        F.rb(fu, s * .52 - .42, s * .52 + .42, 1.08, 1.86, 0, .016, "@lustro", .002)
        KG.glare(g, fu, s * .52 - .42, s * .52 + .42, 1.08, 1.86, .018)
    g.boxes.append(("Umywalki", -5.55 - h - .52, -5.55 - h, y, y + .92, 1.84, 4.00)); fd = W("x", -5.55 - h, -1, -1.12, 1.05); g.toy("suszarka", *fd.P(0, .15, .10), -90, (.34, .46, .24))
    puddle(g, -6.95, .85, 1.35, 1.0, y, 6, "@lod")
    with rek(g, "gym_mydlo") as q:
        ws = KL.wet_sign(q, -6.35, 1.62, y, 25); b = frame((-6.80, y + .012, .95), 35); KL.body(q, lambda a, e, c: b(a, e, c), [(-.075, .022, .012, .028), (-.055, .024, .024, .042), (.055, .024, .024, .042), (.075, .022, .012, .028)], "bl_roz", 20, .7, 3)
        for i in range(9):
            q.ball(-6.80 + .10 * math.cos(i * 2.4), y + .014, .95 + .08 * math.sin(i * 1.7), .010 + .004 * (i % 3), .008, .010 + .004 * (i % 3), "bl_biala", 9, 6)
    for w_ in ws:
        S(w_, 0, .20, .30, 6, 0, .012)
    # antresola: dwie bieżnie z widokiem na halę, szyld donikąd, lustra w ramie
    for z, nm, sl in ((-.74, "gym_bieznia_a", "zolty"), (.36, "gym_bieznia_b", "bl_czerwona")):
        with rek(g, nm) as q:
            KG.treadmill(q, frame((-2.35, y2, z), 90), sl)
        g.boxes += [("Bieznia", -3.25, -1.70, y2, y2 + .125, z - .40, z + .40), ("Konsola", -1.72, -1.52, y2, y2 + 1.30, z - .38, z + .38)]
    N = lambda q: frame((-1.40, y2, -.19), -90)
    with rek(g, "gym_donikad") as q:
        KG.nowhere_sign(q, N(q))
    S(Facade(g, N(g)(0, 0, .02), V(-1, 0, 0), 1, 0, 1, BL), 0, 1.44, 1.20, 2, 0, .010); g.toy("biegacz", -2.35, y2 + 1.10, -.74, -90, (.90, 1.70, .60)); g.toy("turbo", -1.72, y2 + 1.16, .36, -90, (.62, .34, .30))
    fm = Facade(g, V(X0, y2, 1.84), V(1, 0, 0), 1, 0, 3, BL)
    with rek(g, "gym_lustra") as q:
        KG.mirror(q, KG.at(q, fm), -1.48, 1.48, .85, 2.42, 9); KG.dumbbell_rack(q, X0 + .03, X0 + .46, .36, 3.28, y2)
    for i in range(3):
        KG.glare(g, fm, -1.46 + i * .98, -.52 + i * .98, .87, 2.40, .023, .7 + .25 * i)
    S(fm, 1.98 * fm.u[2] * -1, 1.30, .66, 14, .02); S(fm, 2.02 * fm.u[2], 1.30, .56, 11, -.03)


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
        KG.plaster_dent(g, f, yy, r.uniform(.12, .19), i + 3)
    # hala: ring, ścianka, lina, rury, lampy
    rx0, rx1, rz0, rz1 = 4.55, 7.95, .95, 3.98
    ring(g, rx0, rx1, rz0, rz1, y); climb_wall(g, X1, -1, .9, 3.9, y + .35, c2 - .15)
    g.snake([V(4.0, c2, 2.1), V(4.0, 3.6, 2.1), V(4.03, 2.0, 2.12), V(3.98, .75, 2.08)], [.024] * 4, "sznur", 12); g.ball(3.98, .74, 2.08, .055, .075, .055, "sznur", 16, 10); F.lathe(g, (4.0, c2, 2.1), (0, -1, 0), [(.08, 0), (.08, .02), (.03, .05), (0, .05)], BL, 16)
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
    g.boxes.append(("Recepcja", 1.40, 3.50, y, y + 1.05, 2.57, 3.17))
    for v in (1.25, 1.75):                                                # półki z odżywkami
        g.soft_hexa([[[V(p, y + v + q, zz) for zz in (Z1 - .30, Z1 - .005)] for q in (-.035, 0)] for p in (1.45, 3.35)], "@drewno_jasne", b=.006)
        for i in range(6):
            x = 1.63 + i * .305; j = (i + int(v * 4)) % 5; k = (.098, .082, .090, .104, .086)[j]
            def art(o, n, w, h_, y0, j=j):
                q = g.on_wall("z", o[2], -1, o[0]); g.decal_on(q, 0, o[1] + y0 - w * .12, w * 1.02, w * 1.02, (7, 7, 5, 7, 6)[j], 0, .0012, "silownia")
            F.tub(g, V(x, y + v, Z1 - .15), V(0, 0, -1), k, k * (2.55, 2.9, 2.5, 2.35, 2.8)[j], ("@bl_czarna", "@bl_czerwona", "@tk_granat", "@bl_czarna", "@tk_zielen")[j], ("@bl_niebieska", "@bl_czerwona", "@zolty", "@tk_fiolet", "@pomarancz")[j], ("@bl_niebieska", "@bl_czarna", "@bl_biala", "@bl_czerwona", "@bl_czarna")[j], art if j in (0, 1, 3) else None)
    g.lamps.append(("LampaBar", 2.45, y + 2.3, 3.1, .9, 3.6, (1, .82, .58)))
    D("x", xw + h, 1, -2.20, 1.30, .50, 2, .02); D("x", xw + h, 1, .45, 3.45, 1.10, 4, -.02)
    D("z", Z0, 1, 3.55, 1.35, .42, 10, .03); D("z", Z0, 1, 6.05, 1.55, .62, 11, .02); g.switch("z", Z0, 1, 1.25, y)
    # pas biegowy na posadzce
    for i in range(10):
        g.box(1.35 + i * .58, 1.70 + i * .58, y, y + .004, .16, .24, "@zolty")
    # szatnia: szafki z karteczkami, ławka, zapomniana skarpeta
    g.snake([V(-3.2, y + .47, 1.70), V(-3.1, y + .475, 1.74), V(-3.02, y + .47, 1.68), V(-2.93, y + .465, 1.70)], [.030, .034, .032, .022], "tk_biel", 12)
    g.light("LampaSzatnia", -3.3, c1, .4, 1.4, 5.0, (1, .90, .74)); g.switch("x", xw - h, -1, -1.05, y); D("x", -5.55 + h, 1, 2.6, 1.30, .56, 5, .02); g.radiator("z", Z0, 1, -2.65, y, 1.2)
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
    g.boxes.append(("StojakHantle", X0, X0 + .46, y2, y2 + .44, .36, 3.28))
    for z in (1.05, 2.75):
        g.box(-6.15, -3.85, y2, y2 + .025, z - .55, z + .55, "@drewno_jasne"); [g.box(q, q + .55, y2 + .025, y2 + .032, z - .55, z + .55, BL) for q in (-6.15, -4.40)]
    fz = g.on_wall("z", Z1, -1, 0); sz = fz.u[0]                                # drabinki gimnastyczne
    with rek(g, "gym_drabinki") as q_:
        KG.wall_bars(q_, KG.at(q_, Facade(g, V(-2.95, y2, Z1), V(0, 0, -1), 1, 0, 1, BL)), -.50, .50, .05, 2.55)
    g.boxes.append(("Drabinki", -3.5, -2.4, y2, y2 + 2.55, Z1 - .14, Z1))
    D("z", Z0, 1, -6.18, 1.45, .62, 12, .02, y2); D("z", Z0, 1, -3.82, 1.45, .62, 9, -.03, y2); D("x", X0, 1, -1.35, 1.35, .90, 11, .02, y2); D("z", Z1, -1, -5.05, 1.45, .70, 7, .02, y2)
    for i, x in enumerate((-6.6, -3.2)):
        g.light(f"LampaAntresola{i}", x, c2, .8, 1.7, 6.5, (1, .88, .70), style="wisz")
    q = g.slot
    for i, z in enumerate((.72, 1.38, 2.04, 2.70)):
        q(f"Hantel{i + 1}", "m_hantel", X0 + .235, y2 + .44, z, 90)
    q("SztangaA", "m_sztanga", -5.0, y2 + .032, 1.05, 0); q("SztangaB", "m_sztanga", -5.0, y2 + .032, 2.75, 0)
    q("LawkaA", "m_lawka_sztanga", -7.2, y2, -1.70, 0); q("LawkaB", "m_lawka_sztanga", -5.1, y2, -1.70, 0)
    q("KettlebellA", "m_kettlebell", -6.75, y2, .72, 120); q("KettlebellB", "m_kettlebell", -3.35, y2, -2.15, 10); q("Stojak", "m_hantle", -7.30, y2, 3.80, 180)
    q("WorekGora", "m_worek", -2.25, y2, -1.95, 0); q("PilkaGora", "m_pilka", -1.85, y2, 1.50, 200)
    q("Bieznia", "m_bieznia", 7.70, y, -1.95, 270); q("BiezniaB", "m_bieznia", 7.70, y, -.85, 270)
    q("RowerA", "m_rower_st", 5.75, y, -1.85, 180); q("RowerB", "m_rower_st", 4.70, y, -1.85, 180)
    q("WorekRing", "m_worek", 7.0, y + .30, 3.0, 180); q("PilkaRing", "m_pilka", 5.3, y + .30, 1.8, 200)
    q("Waga", "m_waga", -1.65, y, 3.75, 180); q("BialkoA", "m_odzywka", -4.2, y + .45, 1.72, 180); q("BialkoB", "m_odzywka", 1.85, y, Z1 - .25, 180); q("BialkoC", "m_odzywka", 2.35, y, Z1 - .25, 180); q("Kwietnik", "m_kwietnik", 1.42, y, 1.05, 90)
    gym_props(g, y, y2, X0, X1, Z0, Z1, xw, h, c1)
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
    g.box(-1.05, 1.05, 0, y - .02, z0 - .85, z0 + .02, "stone"); door_ramp(g, 0, z0 - .85, 2.1, y - .02, slot="stone", mat=False); g.slab(-1.05, 1.05, 0, y - .02, z0 - .85, z0, name="Stopien"); g.box(-.62, .62, y - .02, y - .005, z0 - .75, z0 - .12, "@guma")
    hx, hz = 4.95, z0 - .55
    F.lathe(g, (hx, 0, hz), (0, 1, 0), [(0, 0), (.19, 0), (.19, .05), (.13, .07), (.13, .50), (.17, .52), (.17, .58), (.13, .60), (.12, .68), (.07, .76), (.04, .78), (.04, .83), (0, .83)], "@bl_czerwona", 26)
    for d in ((1, 0, 0), (-1, 0, 0), (0, 0, -1)):
        F.lathe(g, V(hx, .42, hz) + V(*d) * .11, d, [(.06, 0), (.06, .06), (.075, .07), (.075, .10), (.03, .11), (.03, .14), (0, .14)], "@zolty", 18)
    F.sweep(g, [V(hx + .18, .42, hz), V(hx + .25, .30, hz - .05), V(hx + .14, .22, hz - .13)], .010, "@chrom", 7); g.boxes.append(("Hydrant", hx - .2, hx + .2, 0, .8, hz - .2, hz + .2))
    F.lathe(g, (1.55, 0, z0 - .35), (0, 1, 0), [(0, 0), (.17, 0), (.18, .01), (.14, .10), (.12, .10), (.11, .03), (0, .025)], "@bl_niebieska", 26); F.lathe(g, (1.55, .075, z0 - .35), (0, 1, 0), [(.118, 0), (0, .001)], "@woda", 22)
    g.flat(x0, x1, z0, z1, B, .45, "plaster", "trim"); g.hvac(5.4, 2.4, B, 1.6, 1.2, 1.0); g.vent(-4.6, 2.9, B); g.vent(1.6, 3.1, B); g.skylight(-1.8, 1.6, B, 1.5, 1.3); s.pipe(8.3, .1, B - .3)
    crow(g, -7.6, B + .45, z0 + .1, 1.2)
    extra = zoo_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/sklep_zoologiczny.glb")
    g.mission = {"mission_title": "Zwierzyniec", "mission_pay": 1.45, "mission_time": 1.2, "district": 1,
                 "mission_text": "The pet shop's moving, tenants and all. Carry the fish tanks level, and don't throw the cages. The latches give at the first knock. An empty cage doesn't count, so you catch the runaways yourselves (the treat jar on the counter helps a lot)."}
    g.scene(f"{SCN}/sklep_zoologiczny.tscn", RES + "sklep_zoologiczny.glb", "pet shop", (4, 4, 1, 7), B + 1.6, weight=.8, walk=(-1.1, 1.1, -4.5, z0 - .85), extra=extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("tank", "fish_tank"), ("metro", "hamster_metro"), ("cats", "cat_meeting"), ("croc", "croc_tub"), ("race", "turtle_race"), ("head", "turning_head"), ("treats", "treat_jar"), ("guest", "house_guest"))}
            | {k: f"{RES}zab_{v}.glb" for k, v in (("kurier", "chomik_kurier"), ("rex", "pies_glowa"), ("rex_zuchwa", "pies_zuchwa"), ("sloj", "smakolyki"), *((q, q) for q in "ryba_a ryba_b ryba_c ryba_d ryba_e zolw_a zolw_b krokodyl krok_szczeka kot_szef kot_rudy kot_czarny".split()))})


def zoo_inside(g, x0, x1, z0, z1, y, c):
    """Wnętrze PAWS & CLAWS; klocki w zookit.py. Zwraca dodatkowe węzły sceny (ryby, chomiki, narada kotów, krokodyl, żółwie, Rex)."""
    import json
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T; xb = 4.60; r = random.Random(14); W = "@drewno_jasne"; out = []
    g.inner_door("DrzwiZaplecze", "x", xb, -.75, y, .95, 2.10, leaf="drzwi_zaplecze_z", hinge=1, swing=1, slot="@tk_musztarda")
    g.room(R4(X0, xb - P / 2, Z0, Z1), y, c, "@sciana_krem", "@plytki_wzor", skirt=W, lower=(1.0, "@bl_mieta"), crown="@gips")
    g.room(R4(xb + P / 2, X1, Z0, Z1), y, c, "@sciana_mieta", "@linoleum", skirt=W, lower=(1.35, "@plytki_metro"))
    thresholds(g, W)
    g.slab(x0 + .05, x1 - .05, 0, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .2, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .008, "zoolog"); D2 = lambda ax, cc, sd, a, v, w, cell, t=0.0, d=.010: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, d, "zoolog2"); L = lambda q: ", ".join(json.dumps(t, ensure_ascii=False) for t in q)
    # ślady łap na posadzce: od drzwi do lady i dalej, gdzie pachnie
    px, pz, a = .0, -2.1, 1.6
    for i in range(26):
        a += .20 * math.sin(i * .55) - (.09 if i > 10 else 0); px += math.cos(a) * .27; pz += math.sin(a) * .27; s_ = 1 if i % 2 else -1
        if X0 + .3 < px < xb - .3 and Z0 + .3 < pz < 3.0:
            e, q = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a)); o = V(px, y, pz) + q * .09 * s_; F.lathe(g, o, (0, 1, 0), [(.052, .002), (0, .003)], "@tk_pomarancz", 16); [F.lathe(g, o + e * u + q * v, (0, 1, 0), [(.019, .002), (0, .003)], "@tk_pomarancz", 10) for u, v in ((.050, -.055), (.076, -.020), (.076, .020), (.050, .055))]
    # ściana żywych akwariów: zatopiony bus, Atlantyda z kanapą, biuro na dnie
    a0, a1, zf = -3.35, 1.45, Z1 - .56; n = 3; w = (a1 - a0 - .07) / n; zm = (zf + Z1) / 2 - .01
    with rek(g, "zoo_akwaria") as q:
        ZK.tank_case(q, a0, a1, zf, Z1, y, (2, 3))
    g.boxes.append(("ScianaAkwariow", a0, a1, y, y + 2.55, zf, Z1)); g.box(a0, a1, y + .72, y + 1.90, Z1 - .03, Z1 - .015, "@tk_granat"); fz = Facade(g, V(0, 0, zf), V(0, 0, -1), 1, 0, 3, "white")
    with rek(g, "zoo_dno", shadow=False) as q:
        for i in range(n):
            p0, p1 = a0 + .07 + i * w, a0 + (i + 1) * w; ZK.bed(q, p0 + .004, p1 - .004, zf + .02, Z1 - .04, y + .72, ("tk_krem", "bl_blekit", "tk_pudr")[i], i + 1)
        c0, c1, c2 = (a0 + .035 + w * (i + .5) for i in range(3)); yb = y + .775; ZK.sunken_van(q, frame((c0 - .05, yb + .01, zm - .01), 9, 1.55, 7)); ZK.atlantis(q, frame((c1 + .02, yb, zm - .02), 180, 1.45)); ZK.fish_office(q, frame((c2 - .02, yb + .03, zm + .01), 0, 1.60))
        for i, (x, h, sl) in enumerate(((c0 - .58, .42, "bl_czerwona"), (c0 + .60, .34, "tk_fiolet"), (c1 - .62, .46, "pomarancz"), (c1 + .60, .30, "bl_roz"), (c2 + .66, .30, "zolty"))):
            ZK.coral(q, (x, yb, Z1 - .15), h, sl, i + 2)
    with rek(g, "zoo_wodorosty", False, False) as q:
        for i, x in enumerate((c0 - .64, c0 - .48, c0 + .52, c0 + .66, c1 - .68, c1 - .52, c1 + .52, c1 + .68, c2 - .70, c2 - .62, c2 + .56, c2 + .68)):
            for k in range(3):
                ZK.kelp(q, (x + .035 * k, yb, Z1 - .10 - .05 * k), (.62, .84, .50)[(i + k) % 3], ("tk_zielen", "tk_oliwka", "bl_mieta")[(i + k) % 3], i * 3 + k)
    crowd = (("ryba_a", "ryba_b", "ryba_c"), ("ryba_b", "ryba_e", "ryba_a"), ("ryba_d", "ryba_c", "ryba_d")); says = (["\"LIFT WITH YOUR GILLS.\" The school of fish demonstrates.", "The fish are looking. The van's captain is looking too. With all eight arms.", "They knocked back. Twice. That means, \"You're blocking the view.\"", "The orange one memorized your face. For three seconds."],
             ["There's a couch on the throne of Atlantis. The fish serve it.", "The anglerfish blinked its bulb. It's Morse code for \"get lost.\"", "All of Atlantis is staring at you. No pressure.", "A column fell over. The fish say it was you."], ["Everybody in the office stopped pretending to work.", "The CEO in the tie put you down for an interview. At the bottom.", "\"Do you have an appointment?\" Blub.", "Somebody from HR swam up. They'll be in touch."])
    for i in range(n):
        pm = a0 + .035 + w * (i + .5); g.box(pm - w / 2 + .04, pm + w / 2 - .04, y + .72, y + 1.90, zf + .004, zf + .007, "@szyba"); g.box(pm - w / 2 + .05, pm + w / 2 - .05, y + 1.875, y + 1.90, zf + .06, Z1 - .10, "@swiatlo"); g.lamps.append((f"SwiatloAkwarium{i}", pm, y + 1.78, zm - .06, .28, 1.9, (.62, .88, 1)))
        out.append(node(f"Akwarium{i + 1}", "Area3D", 71670010 + i, "tank", pm, y + 1.36, zm, 180, f"kinds = Array[PackedScene]([{', '.join(f'ExtResource(' + chr(34) + k + chr(34) + ')' for k in crowd[i])}])\ncount = {(8, 7, 7)[i]}\nroom = Vector3({w - .30:.4g}, 0.80, 0.34)\nscale_of = 1.15\nsay = PackedStringArray({L(says[i])})\n"))
    g.decal_on(fz, -(a0 + a1) / 2, y + 1.95, .58, .58, 0, 0, .042, "zoolog"); [g.decal_on(fz, -(a0 + .035 + w * (i + .5)) + dx, y + 1.965, .50, .50, cell, t, .042, "zoolog2") for i, dx, cell, t in ((0, .15, 13, .02), (2, -.15, 12, -.02))]; dx = (w - .07) / 2; g.decal_on(fz, -(a0 + .07 + w + dx * .5), y + .13, .52, .52, 7, -.02, .034, "zoolog2")
    # chomikowe metro: tunele pod sufitem, kurierzy w kaskach biegają naprawdę
    yt = y + 3.05; path = [V(X0 + .35, y + 1.42, 1.75), V(X0 + .35, yt - .3, 1.75), V(X0 + .35, yt, 2.0), V(X0 + .35, yt, Z1 - .65), V(X0 + .65, yt, Z1 - .35), V(1.7, yt, Z1 - .35), V(2.0, yt, Z1 - .65), V(2.0, yt, .4), V(1.7, yt, .1), V(-4.4, yt, .1), V(-4.7, yt, -.2), V(-4.7, yt, Z0 + .35)]
    g.snake(path, [.135] * len(path), "szyba", 18)
    with rek(g, "zoo_metro", shadow=False) as q:
        for a_, b_ in zip(path, path[1:]):
            l_ = np.linalg.norm(b_ - a_); d = F.unit(b_ - a_)
            for i in range(max(1, int(l_ / 1.15)) + 1):
                o = a_ + d * min(l_, i * 1.15); HT.K.lathe(q, o - d * .030, [(.134, 0), (.150, .004), (.158, .018), (.158, .042), (.150, .056), (.134, .060)], ("bl_czerwona", "zolty", "bl_niebieska", "tk_zielen")[i % 4], 26, 2, tuple(d))
                if abs(d[1]) < .1 and 0 < i < int(l_ / 1.15) + 1 and l_ > 1.5:
                    HT.K.tube(q, [o + V(0, .15, 0), V(o[0], c - .002, o[2])], .008, "chrom", 7, 1); HT.K.lathe(q, V(o[0], c, o[2]), [(.035, 0), (.030, .010), (0, .012)], "chrom", 14, 2, (0, -1, 0))
        o = V(X0 + .35, y + .98, 1.75); HT.K.lathe(q, o, [(0, 0), (.24, 0), (.275, .03), (.28, .20), (.25, .31), (.17, .36), (.15, .40), (.15, .45)], "bl_mieta", 36, 3); HT.K.lathe(q, o, [(.279, .08), (.284, .09), (.284, .13), (.279, .14)], "bl_czerwona", 36, 1); HT.K.lathe(q, o + V(.262, .19, 0), [(.085, 0), (.088, .012), (.070, .022), (.066, .010), (0, .012)], "zloto", 26, 2, (1, 0, 0)); HT.K.lathe(q, o + V(.27, .19, 0), [(.066, .002), (0, .003)], "czarny", 22, 1, (1, 0, 0)); [HT.K.tube(q, [o + V(.12 * math.cos(t), -.34, .12 * math.sin(t)), o + V(.17 * math.cos(t), .02, .17 * math.sin(t))], .018, "bl_mieta", 9, 1) for t in (.8, 2.4, 4.0, 5.5)]
    pts = ", ".join(f"{v:.4g}" for p_ in path for v in p_); out.append(node("Metro", "Area3D", 71670014, "metro", X0 + .35, y + 1.18, 1.75, 0, f'model = ExtResource("kurier")\npath = PackedVector3Array({pts})\ncount = 6\n')); D2("x", X0, 1, 1.75, 1.52, .56, 6, -.02)
    # lady: klatki pod zachodnią ścianą, kasa z Rexem, regał z karmą
    with rek(g, "zoo_lada_klatki") as q:
        ZK.counter(q, X0, X0 + .58, -.56, 2.96, y, .64, "tk_musztarda", ax="x", sd=1, panels=5, paws="tk_pomarancz")
    g.boxes.append(("LadaKlatki", X0, X0 + .62, y, y + .64, -.60, 3.0)); D("x", X0, 1, .20, 1.45, .60, 5, .02); D2("x", X0, 1, 2.72, 1.30, .50, 9, -.03)
    a, b, zc = 2.35, 3.95, 1.55; yk = y + .97
    with rek(g, "zoo_kasa") as q:
        ZK.counter(q, a, b, zc, zc + .55, y, .97, panels=3, paws=None); ZK.register(q, frame((3.55, yk, zc + .30), 174))
        HT.K.lathe(q, V(2.52, yk, zc + .14), [(0, 0), (.055, 0), (.062, .012), (.058, .15), (.052, .15), (.05, .02), (0, .02)], "bl_roz", 24, 2); [HT.K.tube(q, [V(2.52 + .02 * math.cos(i * 1.3), yk + .03, zc + .14 + .02 * math.sin(i * 1.3)), V(2.52 + .05 * math.cos(i * 1.3), yk + .23 + .015 * (i % 2), zc + .14 + .05 * math.sin(i * 1.3))], .010, ("kosc", "tk_braz")[i % 2], 9, 2) for i in range(6)]
    g.boxes.append(("Kasa", a - .05, b + .05, y, y + .97, zc - .04, zc + .60)); fk = Facade(g, V((a + b) / 2, 0, zc), V(0, 0, -1), 1, 0, 1, "white"); g.decal_on(fk, .53, y + .24, .52, .52, 7, .02, .036, "zoolog"); g.decal_on(fk, 0, y + .24, .52, .52, 5, 0, .036, "zoolog2"); g.decal_on(fk, -.53, y + .24, .52, .52, 14, -.02, .036, "zoolog2")
    R = frame((3.10, y + .66, 2.47), 180)
    with rek(g, "zoo_rex") as q:
        ZK.dog_body(q, R, .66)
    g.boxes.append(("Rex", 2.88, 3.32, y, y + 1.2, 2.28, 2.66)); out.append(node("Rex", "Area3D", 71670015, "head", *R(0, .485, .075), 180, head_of("rex", "rex_zuchwa", "Chat with the cashier", ["\"Woof.\" That was the price.", "Rex gave you your change. In bones.", "\"Do you have a rewards card?\" He's asking with his tail.", "He sniffed the bill. It's fake. He ate it.", "There's drool on the receipt. All sales are final.", "Shift manager. Best one we ever had."],
        'sound = "ambient/dog_b"\npitch = 1.15\nbox = Vector3(0.46, 0.60, 0.40)\nbox_at = Vector3(0, 0.06, 0.08)\njaw_at = Vector3(0, 0.075, 0.07)\nchew = 0.42\n')))
    out.append(node("Smakolyki", "Area3D", 71670016, "treats", 2.86, yk, zc + .22, 180, 'model = ExtResource("sloj")\n')); D2("x", xb - P / 2, -1, 2.45, 1.45, .56, 8, .02)
    with rek(g, "zoo_regal") as q:
        shop_shelf(q, 2.05, 4.45, Z1, y, r)
    g.boxes.append(("Regal", 2.03, 4.47, y, y + 2.4, Z1 - .35, Z1))
    # podest w witrynie z trawą
    with rek(g, "zoo_podest") as q:
        HT.hexa(q, X0, -2.15, y, y + .215, Z0, Z0 + 1.05, W, .018); HT.hexa(q, X0 + .03, -2.19, y + .205, y + .232, Z0 + .03, Z0 + 1.01, "@tk_zielen", .008)
        for i in range(150):
            x, z = r.uniform(X0 + .05, -2.25), r.choice((Z0 + r.uniform(.04, .10), Z0 + r.uniform(.90, .99), Z0 + r.uniform(.04, .99))); h = r.uniform(.04, .09) if .15 < z - Z0 < .85 else r.uniform(.06, .12); t = r.uniform(0, 6.28); HT.K.tube(q, [V(x, y + .225, z), V(x + .012 * math.cos(t), y + .225 + h * .6, z + .012 * math.sin(t)), V(x + .035 * math.cos(t), y + .225 + h, z + .035 * math.sin(t))], [.006, .005, .001], ("tk_oliwka", "tk_zielen")[i % 2], 5, 2)
    g.boxes.append(("PodestWitryna", X0, -2.15, y, y + .235, Z0, Z0 + 1.05))
    # okrągły stół na kule, postument papugi, automat z losowym zwierzakiem, tor żółwi
    tx, tz = -2.75, 1.15; qx, qz = -5.55, 1.35
    with rek(g, "zoo_stol") as q:
        HT.K.lathe(q, V(tx, y, tz), [(0, 0), (.36, 0), (.40, .02), (.36, .055), (.12, .10), (.075, .18), (.060, .32), (.085, .50), (.16, .64), (.20, .69), (0, .69)], "bl_niebieska", 36, 3); HT.K.lathe(q, V(tx, y + .69, tz), [(0, 0), (.62, 0), (.665, .012), (.675, .028), (.66, .045), (.62, .05), (0, .05)], "drewno_jasne", 54, 2); [ZK.paw(q, V(tx + .30 * math.cos(t), y + .046, tz + .30 * math.sin(t)), V(0, 1, 0), .7, "zolty", t) for t in (.4, 1.6, 2.8, 4.0, 5.2)]
        HT.hexa(q, qx - .34, qx + .34, y, y + .05, qz - .34, qz + .34, "@drewno_ciemne", .012); HT.hexa(q, qx - .31, qx + .31, y + .045, y + .42, qz - .31, qz + .31, "@tk_musztarda", .025); HT.hexa(q, qx - .35, qx + .35, y + .41, y + .46, qz - .35, qz + .35, "@drewno_jasne", .014)
    g.boxes += [("StolKule", tx - .52, tx + .52, y, y + .74, tz - .52, tz + .52), ("Postument", qx - .34, qx + .34, y, y + .46, qz - .34, qz + .34)]; g.decal_on(Facade(g, V(qx, 0, qz - .31), V(0, 0, -1), 1, 0, 1, "white"), 0, y + .05, .38, .38, 4, 0, .010, "zoolog")
    fg = g.on_wall("z", Z0, 1, -1.48)
    with rek(g, "zoo_gacha") as q:
        ZK.gacha(q, KG.at(q, fg))
    g.boxes.append(("Gacha", -1.70, -1.26, y, y + 1.30, Z0, Z0 + .42)); g.toy("gacha", -1.48, y + .80, Z0 + .395, 0, (.40, .52, .20), "zab_galka"); D2("z", Z0, 1, -1.48, 1.62, .56, 4, .02)
    zt = 3.30; TR = frame((-.95, y, zt), 0)
    with rek(g, "zoo_tor", shadow=False) as q:
        ZK.race_track(q, TR)
    g.boxes += [("Tor", -1.95, .05, y, y + .04, zt - .24, zt + .24), ("Meta", -.13, -.09, y, y + .56, zt - .23, zt - .20), ("Meta", -.13, -.09, y, y + .56, zt + .20, zt + .23)]; out.append(node("Wyscig", "Area3D", 71670017, "race", -.95, y, zt, 0, 'models = Array[PackedScene]([ExtResource("zolw_a"), ExtResource("zolw_b")])\n')); g.decal_on(fz, -(a0 + .07 + w + dx * 1.5), y + .13, .52, .52, 3, .02, .034, "zoolog2")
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
    g.switch("z", Z0, 1, 1.12, y); D("x", xb - P / 2, -1, .55, 1.40, .62, 13, .02); D2("x", xb - P / 2, -1, -1.85, 1.45, .54, 11, -.03)
    # zaplecze: krokodyl w wannie, klient pod suszarką, narada kotów
    X = xb + P / 2; wx, wz = 7.72, 3.35
    with rek(g, "zoo_wanna") as q:
        ZK.tub(q, wx, wz, y)
    out.append(node("Krokodyl", "Area3D", 71670018, "croc", wx + .10, y + .60, wz + .02, 215, 'head = ExtResource("krokodyl")\njaw = ExtResource("krok_szczeka")\n')); D2("z", Z1, -1, 6.95, 1.42, .58, 1, .03)
    sx, sz = 5.72, 3.42; G_ = frame((sx, y, sz), 180)
    with rek(g, "zoo_fryzjer") as q:
        ZK.groom_table(q, G_)
    g.boxes += [("StolFryzjer", sx - .52, sx + .52, y, y + .80, sz - .30, sz + .30), ("Wozek", *sorted((G_(-.96, 0, 0)[0], G_(-.60, 0, 0)[0])), y, y + .84, sz - .20, sz + .12)]; out.append(node("Klient", "Node3D", 71670019, "guest", sx, y + .80, sz + .02, 0, 'kinds = PackedInt32Array(1, 3, 6)\nclips = PackedStringArray("Idle_3", "Listening_Gesture")\nsit = true\nkey = 5\n')); g.toy("klient_fryzjer", sx, y + 1.20, sz - .16, 180, (.74, .74, .56))
    for i in range(16):                                                  # kłaki na podłodze
        x, z = sx + r.uniform(-.8, .8), sz + r.uniform(-.85, -.35); g.ball(x, y + .012, z, r.uniform(.03, .07), .012, r.uniform(.03, .06), r.choice(("pomarancz", "tk_krem", "drewno_ciemne")), 9, 5)
    D2("z", Z1, -1, 5.05, 1.45, .58, 2, .02); D("x", X, 1, 2.2, 1.40, .55, 14, -.02)
    mx, mz = 6.62, .92; seats = [(-.66, .02, 90), (.04, .58, 178), (.62, -.06, -88), (-.02, -.58, 4)]; fur = (("tk_szary", "bl_biala", "krawat"), ("tk_pomarancz", "bl_biala", "muszka"), ("bl_czarna", None, "dzwonek"), ("tk_krem", "bl_biala", "krawat")); fur = fur[:3]; seats = seats[:3]
    with rek(g, "zoo_narada") as q:
        ZK.war_table(q, frame((mx, y, mz), 6))
        for (a, b, t), (sl, be, ex) in zip(seats, fur):
            ZK.cat_body(q, frame((mx + a, y, mz + b), t), sl, be, ex); g.boxes.append(("Kot", mx + a - .11, mx + a + .11, y, y + .34, mz + b - .13, mz + b + .13))
    neck = [frame((mx + a, y, mz + b), t)(0, .238, .058) for a, b, t in seats]; out.append(node("Narada", "Area3D", 71670020, "cats", 0, 0, 0, 0, 'heads = Array[PackedScene]([ExtResource("kot_szef"), ExtResource("kot_rudy"), ExtResource("kot_czarny")])\nseats = PackedVector3Array(' + ", ".join(f"{v:.4g}" for p_ in neck for v in p_) + ")\nyaws = PackedFloat32Array(" + ", ".join(str(t) for *_, t in seats) + ")\n"))
    PB = frame((X1 - .16, y, 1.78), -90)
    with rek(g, "zoo_tablica") as q:
        ZK.plan_board(q, PB)
    g.boxes.append(("Tablica", X1 - .20, X1 - .12, y, y + 1.42, 1.23, 2.33)); fb = Facade(g, PB(0, 0, .012), V(-1, 0, 0), 1, 0, 3, "white"); g.decal_on(fb, -.02, y + .66 - y, .70, .70, 0, .02, .004, "zoolog2")
    g.light("LampaZaplecze", 6.6, c, .7, 1.7, 6.0, (1, .92, .80)); g.switch("x", X, 1, -.05, y); D2("x", X1, -1, -.55, 1.45, .52, 15, .03)
    q = g.slot; yk = y + .64; pw = y + .235
    q("Zygmunt", "m_waz", X0 + .30, yk, .10, 90); q("ChomikA", "m_chomik", X0 + .30, yk, .95, 90); q("ChomikB", "m_chomik", X0 + .30, yk, 2.55, 90)
    q("AkwariumA", "m_akwarium_xl", -7.35, y, Z1 - .32, 180); q("AkwariumB", "m_akwarium_xl", -4.55, y, Z1 - .32, 180)
    for i in range(3):
        t = math.tau * i / 3 + .5; q(f"Kula{i + 1}", "m_kula", tx + .36 * math.cos(t), y + .74, tz + .36 * math.sin(t), 180 + i * 40)
    q("Henryk", "m_papuga", qx, y + .46, qz, 180); q("Papuga2", "m_papuga", 4.12, y, Z0 + .50, 330)
    q("Buda", "m_buda", -7.85, pw, Z0 + .54, 180); q("KanapaPsa", "m_kanapa_psa", -6.35, pw, Z0 + .50, 180); q("DrapakA", "m_drapak", -4.75, pw, Z0 + .52, 180); q("KanapaPsaB", "m_kanapa_psa", -3.25, pw, Z0 + .50, 180)
    for i in range(3):
        q(f"Karma{i + 1}", "m_karma", 1.85 + i * .56, y + .122, Z0 + .50, 180)
    q("DrapakB", "m_drapak", 8.20, y, -2.15, 0); q("BudaB", "m_buda", 6.35, y, -1.95, 0); q("ChomikC", "m_chomik", 8.25, y, .55, 270); q("KarmaZ1", "m_karma", 5.0, y, 1.25, 90); q("KarmaZ2", "m_karma", 5.0, y, 1.85, 90); q("KwietnikZ", "m_kwietnik", 7.35, y, -2.25, 0)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]
    return out


def shop_shelf(q, x0, x1, Z1, y, r):
    """Regał z karmą: puszki z etykietą, pudełka, worki z łapą, każda półka inna."""
    K = HT.K; hexa = HT.hexa; xm = (x0 + x1) / 2; pal = ("bl_czerwona", "zolty", "bl_niebieska", "tk_zielen", "bl_roz", "pomarancz", "bl_mieta"); hexa(q, x0, x1, y, y + 2.40, Z1 - .018, Z1 - .002, "@bl_mieta", .003)
    for v in (.55, 1.05, 1.55, 2.05):
        hexa(q, x0, x1, y + v - .035, y + v, Z1 - .34, Z1 - .01, "@drewno_jasne", .008); hexa(q, x0, x1, y + v - .045, y + v + .010, Z1 - .352, Z1 - .338, "@bl_biala", .003)
        [hexa(q, x, x + .10, y + v - .038, y + v + .004, Z1 - .357, Z1 - .350, "@zolty", .001) for x in (x0 + .2, x0 + .8, x0 + 1.5, x0 + 2.0)]
    hexa(q, x0, x1, y, y + .035, Z1 - .34, Z1 - .01, "@drewno_jasne", .008); hexa(q, x0 - .04, x1 + .04, y + 2.38, y + 2.44, Z1 - .37, Z1 - .01, "@drewno_jasne", .014)
    for x in (x0, xm, x1):
        hexa(q, x - .022, x + .022, y, y + 2.40, Z1 - .35, Z1 - .005, "@drewno_jasne", .008)
    for j, v in enumerate((.035, .55, 1.05, 1.55, 2.05)):
        x = x0 + .08
        while x < x1 - .13:
            w, h = r.uniform(.11, .19), r.uniform(.17, .36); w = max(w, .13)
            if x < xm + .03 and x + w > xm - .03:
                x = xm + .04; continue
            if x + w > x1 - .03:
                break
            sl = pal[r.randrange(7)]; t = (j + int(x * 7)) % 3; m = x + w / 2
            if t == 0:
                for k in range(2 if j < 4 else 1):
                    o = V(m, y + v + k * .108, Z1 - .17); K.lathe(q, o, [(0, 0), (.054, 0), (.058, .005), (.055, .012), (.055, .092), (.058, .099), (.054, .104), (0, .100)], "stal", 16, 1, (0, 1, 0), False); K.lathe(q, o, [(.0562, .016), (.0566, .018), (.0566, .086), (.0562, .088)], sl, 16, 1, (0, 1, 0), False); K.lathe(q, o + V(0, .052, -.0545), [(.024, 0), (.022, .003), (0, .004)], "bl_biala", 12, 1, (0, 0, -1))
            elif t == 1:
                hexa(q, x + .004, x + w - .004, y + v, y + v + h, Z1 - .28, Z1 - .08, "@" + sl, .008); hexa(q, x + .018, x + w - .018, y + v + h * .28, y + v + h * .74, Z1 - .285, Z1 - .275, "@bl_biala", .003); ZK.paw(q, V(m, y + v + h * .50, Z1 - .285), V(0, 0, -1), w * 3.6, sl)
            else:
                P = lambda a, b, c_: V(m + a, y + v + b, Z1 - .18 + c_); R = [[P(a * w * .48 * (abs(math.cos(t_)) ** .7) * math.copysign(1, math.cos(t_)), b, d * (abs(math.sin(t_)) ** .8) * math.copysign(1, math.sin(t_))) for t_ in (math.tau * k / 20 for k in range(20))] for b, a, d in ((0, .86, .045), (.015, .95, .062), (h * .45, 1.0, .074), (h * .80, .95, .040), (h * .88, .93, .012), (h, .96, .007))]; K.skin(q, R, lambda i, j_: sl if i < 4 else "bl_biala", True); ZK.paw(q, P(0, h * .42, -.073), V(0, 0, -1), w * 3.8, "bl_biala")
            x += w + .025


def manor_leaves():
    for name, w, h, cell in (("drzwi_dwor_wej", 1.40, 2.35, 4), ("drzwi_dwor", .95, 2.05, 6), ("drzwi_dwor_bib", .95, 2.05, 14), ("drzwi_dwor_gab", .95, 2.05, 15)):
        g, a, b = leaf_base(name); g = sculptor(g); big = w > 1.2; g.box(-.026, .026, 0, h, -w / 2, w / 2, "@drewno_ciemne")
        for f in (a, b):
            f.o = f.o + f.n * .006; s = f.u[2]; n = 7 if big else 5
            for i in range(n):                                           # pionowe deski, każda trochę inna
                u = -w / 2 + i * w / n; F.rb(f, u + .006, u + w / n - .006, .012 + .006 * (i % 3), h - .012 - .008 * ((i * 2) % 3), 0, .012, "@drewno_mahon" if i % 2 else "@drewno_ciemne", .005)
            for v in (.32, h - .36):                                     # kute zawiasy z zawijasem
                F.rb(f, -w / 2 + .01, w / 2 - .08, v - .032, v + .032, .010, .022, "@zeliwo", .005)
                for i in range(4):
                    F.lathe(g, f.P(-w / 2 + .10 + i * (w - .28) / 3, v, .021), f.n, [(.015, 0), (.012, .010), (0, .012)], "@zeliwo", 9)
            u = s * (w / 2 - .09); F.lathe(g, f.P(u, 1.02, .014), f.n, [(.035, 0), (.035, .008), (0, .01)], "@zloto", 16); F.sweep(g, [f.P(u + .040 * math.sin(t), .97 + .050 * math.cos(t), .034) for t in (math.tau * i / 16 for i in range(17))], .009, "@zloto", 7)
            if big:                                                       # kołatka: buzia z kółkiem w zębach
                k = lambda x, v, d, rx, ry, rd, sl: g.ball(*f.P(x, v, d), rd, ry, rx, sl, 18, 11)
                k(0, 1.62, .030, .125, .135, .055, "zloto"); [k(q * .05, 1.66, .078, .030, .034, .014, "bl_biala") or k(q * .046, 1.655, .090, .012, .015, .006, "czarny") or k(q * .05, 1.705, .074, .040, .012, .016, "zloto") for q in (-1, 1)]; k(0, 1.615, .090, .026, .030, .024, "zloto")
                F.sweep(g, [f.P(.088 * math.sin(t), 1.475 + .088 * math.cos(t), .086 + .012 * math.cos(t)) for t in (math.tau * i / 20 for i in range(21))], .012, "@zloto", 8)
            else:
                g.decal_on(f, 0, 1.22, .56, .56, cell, 0, .0135, "dwor")
        g.write(f"{OUT}/{name}.glb")


def web(g, o, a, b, k=1.0, n=5):
    """Pajęczyna w kącie: o = róg, a i b = krawędzie."""
    o, a, b = V(*o), V(*a), V(*b); at = lambda t, r: o + (a * math.cos(t) + b * math.sin(t)) * r
    A = [math.pi / 2 * i / n for i in range(n + 1)]
    for t in A:
        F.sweep(g, [at(t, 0), at(t, 1.0 if t in (A[0], A[-1]) else .86)], .0028 * k, "@bl_biala", 4)
    for r in (.22, .40, .58, .76):
        for p, q in zip(A, A[1:]):
            m = (p + q) / 2; F.sweep(g, [at(p, r), at(m, r * .87), at(q, r)], .0024 * k, "@bl_biala", 4)


def candle(g, x, y, z, h=.16, r=.020):
    """Świeca z zaciekami i płomykiem (y = spód)."""
    F.lathe(g, (x, y, z), (0, 1, 0), [(0, 0), (r, 0), (r, h), (r * .8, h + .006), (0, h)], "@wosk", 12)
    for i in range(3):
        t = i * 2.1 + x * 9; e = V(math.sin(t), 0, math.cos(t)) * r; l = h * (.25 + .2 * i); F.sweep(g, [V(x, y + h + .002, z) + e * .9, V(x, y + h - .012, z) + e * 1.08, V(x, y + h - l, z) + e * 1.1], r * .24, "@wosk", 6)
    g.ball(x, y + h + .030, z, r * .50, .026, r * .50, "swiatlo", 9, 7)


def bat(g, o, n, k=1.0):
    """Nietoperz śpiący głową w dół; n = w stronę widza."""
    o, n = V(*o), V(*n); u = np.cross(V(0, 1, 0), n); at = lambda a, b, d: o + u * a * k + V(0, b * k, 0) + n * d * k; bl = lambda p, r, sl: g.ball(*p, r * k, r * k, r * k, sl, 12, 8)
    for q in (-1, 1):
        F.sweep(g, [at(q * .02, 0, 0), at(q * .02, -.06, .01)], .006 * k, "@bl_czarna", 6); g.loft([(at(q * .03, -.05, .02), u * .010 * k, V(0, .02 * k, 0)), (at(q * .075, -.14, .035), u * .030 * k, V(0, .09 * k, 0) * .9), (at(q * .055, -.24, .055), u * .020 * k, V(0, .05 * k, 0))], "tk_fiolet", 12)
        bl(at(q * .022, -.278, .082), .013, "bl_biala"); bl(at(q * .022, -.280, .093), .006, "czarny"); g.loft([(at(q * .034, -.30, .04), u * .020 * k, n * .010 * k), (at(q * .052, -.365, .045), u * .004 * k, n * .003 * k)], "tk_fiolet", 9)
    g.ball(*at(0, -.15, .03), .050 * k, .085 * k, .042 * k, "bl_czarna", 14, 10); bl(at(0, -.27, .045), .048, "bl_czarna")


def dwor():
    """Dwór Okazja: krzywa wieża, szczyt nad wejściem, ganek na wykrzywionych słupach i tabliczka agenta nieruchomości."""
    g = sculptor(Walk("stary_dwor")); r = random.Random(31)
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, y1, c1, B = .16, 3.05, 3.35, 6.15, 6.45
    m = g.mass(x0, x1, z0, z1, 0, B, "stone"); n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "stone"); f.zone(.66, "plaster"); f.zone(3.42, "siding"); f.band(.62, .08, .06, "trim"); f.band(3.24, .20, .10, "wood_dark"); f.band(B - .30, .28, .12, "wood_dark")
    for f in (n, s):
        for i in range(int(f.w / .9)):                                   # wsporniki pod okapem
            u = -f.w / 2 + .45 + i * (f.w - .9) / (int(f.w / .9) - 1); f.box(u - .05, u + .05, B - .62, B - .28, 0, .20, "wood_dark"); f.box(u - .04, u + .04, B - .40, B - .28, .20, .32, "wood_dark")
    k = dict(fr="frame_dark", sill="wood_dark", rev="wood_dark", sur="wood_dark", sw=.11)
    n.door(.40, 1.40, 2.35, y, light=0, fr="frame_dark", rev="wood_dark", leaf="drzwi_dwor_wej", hinge=1, lamp=False, name="Wejscie", sur="wood_dark")
    wins = [(n, 6.90, .85, 1.25, 1.75, 2), (n, 4.20, .85, 1.25, 1.75, 2), (n, -4.55, .85, 1.25, 1.75, 2), (n, 6.90, y1 + .75, 1.2, 1.55, 2), (n, 4.20, y1 + .75, 1.2, 1.55, 2), (n, .40, y1 + .75, 1.5, 1.55, 3), (n, -4.55, y1 + .75, 1.2, 1.55, 2),
            (s, -7.4, 1.0, 1.1, 1.5, 2), (s, -3.55, 1.0, 1.0, 1.5, 2), (s, 0.0, 1.0, 1.1, 1.5, 2), (s, -7.2, y1 + .85, 1.2, 1.4, 2), (s, -1.2, y1 + .85, 1.1, 1.4, 2), (s, 6.6, y1 + .85, 1.2, 1.4, 2), (m.w, 2.35, 1.0, 1.0, 1.5, 2), (m.w, -1.6, y1 + .85, 1.1, 1.4, 2), (m.e, -1.55, 1.0, 1.0, 1.5, 2), (m.e, .4, y1 + .85, 1.2, 1.4, 2)]
    for i, (f, u, v, w, h, nx) in enumerate(wins):
        f.win(u, v, w, h, nx=nx, ny=3, **k); top = v + h + .11
        F.sweep(g, [f.P(u - w / 2 - .20, top + .02, .06), f.P(u - w * .22, top + .17, .08), f.P(u, top + .24, .08), f.P(u + w * .22, top + .17, .08), f.P(u + w / 2 + .20, top + .02, .06)], .045, "@drewno_ciemne", 9)
        for q in (-1, 1):                                                # okiennice, niektóre wiszą na jednym zawiasie
            if f is n and abs(u - .40) < .1:
                continue
            t = {2: .13, 7: -.10, 10: .16, 13: -.12}.get(i * 2 + (q > 0), 0.0) * 1.0; sw = w * .40; o = u + q * (w / 2 + .13 + sw / 2); at = lambda a, b, d: f.P(o + a * math.cos(t) - (b - h / 2) * math.sin(t), v + h / 2 + a * math.sin(t) + (b - h / 2) * math.cos(t), d)
            sl = "@tk_fiolet"
            for a, e, b0, b1, d in [(-sw / 2, sw / 2, 0, h, .030), (-sw / 2, -sw / 2 + .06, 0, h, .052), (sw / 2 - .06, sw / 2, 0, h, .052), (-sw / 2, sw / 2, 0, .08, .050), (-sw / 2, sw / 2, h - .08, h, .050), (-sw / 2, sw / 2, h * .5 - .04, h * .5 + .04, .050)] + [(-sw / 2 + .06, sw / 2 - .06, .11 + j * (h - .2) / 12, .11 + j * (h - .2) / 12 + .045, .042) for j in range(12)]:
                g.soft_hexa([[[at(a_, b_, d_) for d_ in (.004, d)] for b_ in (b0, b1)] for a_ in (a, e)], sl, b=.004)
    for u, a in ((4.20, .20), (4.20, -.16)):                              # okno zabite deskami
        p, q = n.P(u - .85, 1.55 - a * 3, .10 + abs(a) * .2), n.P(u + .85, 1.55 + a * 3, .10 + abs(a) * .2); d = F.unit(q - p); e = np.cross(d, n.n) * .10; e = e if e[1] > 0 else -e
        g.soft_hexa([[[o_ + e * v + n.n * w for w in (-.018, .018)] for v in (-1, 1)] for o_ in (p, q)], "@drewno_jasne", b=.006); [F.lathe(g, o_ + d * w + n.n * .018, n.n, [(.014, 0), (0, .010)], "@stal", 8) for o_, w in ((p, .08), (q, -.08))]
    # dach, szczyt nad wejściem
    g.hip(x0, x1, z0, z1, B, 2.75, eave=.50, slot="shingle", soffit="wood_dark")
    g.hulls.append([V(-.40 + q, B + v, z) for q, v, back in ((-2.3, .0, 1.0), (2.3, .0, 1.0), (-2.3, .1, 1.1), (2.3, .1, 1.1), (0, 2.68, 3.8)) for z in (z0 - .46, z0 + back)])
    px, w_, h_ = -.40, 2.25, 2.55; A = [V(px - w_, B, z0 - .04), V(px + w_, B, z0 - .04), V(px, B + h_, z0 - .04)]; g.poly(A, "siding", V(0, 0, -1))
    for a, b in ((A[0], A[2]), (A[1], A[2])):
        d = F.unit(b - a); nn = F.unit(V(-d[1], d[0], 0)); nn = nn if nn[1] > 0 else -nn; a_ = a - d * .55
        g.hexa([[[p + nn * v + V(0, 0, zz) for zz in (-.42, 1.0 + max(0, p[1] - B) * 1.10)] for v in (.0, .12)] for p in (a_, b + d * .06)], "shingle"); g.hexa([[[p + nn * v + V(0, 0, zz) for zz in (-.46, -.36)] for v in (-.16, .06)] for p in (a_, b + d * .02)], "wood_dark")
        for i in range(7):                                               # koronkowe ząbki
            p = a_ + (b - a_) * (i + .6) / 7.4 - nn * .20 + V(0, 0, -.41); F.lathe(g, p + V(0, 0, .02), (0, 0, -1), [(0, 0), (.085, 0), (.085, .03), (0, .034)], "@drewno_ciemne", 14)
    ft = Facade(g, V(px, 0, z0 - .04), V(0, 0, -1), 1, 0, 5, "trim"); cy = B + .95                       # okrągłe okno-oko na strychu
    F.lathe(g, ft.P(0, cy, 0), ft.n, [(.50, 0), (.52, .05), (.44, .09), (.42, .03)], "@drewno_ciemne", 34); F.lathe(g, ft.P(0, cy, .01), ft.n, [(.43, 0), (0, .003)], "@swiatlo", 30); F.lathe(g, ft.P(.03, cy - .02, .018), ft.n, [(.17, 0), (0, .004)], "@czarny", 24)
    for q in (0, math.pi / 2):
        F.sweep(g, [ft.P(.43 * math.cos(q), cy + .43 * math.sin(q), .05), ft.P(-.43 * math.cos(q), cy - .43 * math.sin(q), .05)], .020, "@drewno_ciemne", 7)
    F.lathe(g, V(px, B + h_ + .05, z0 - .30), (0, 1, 0), [(.07, 0), (.05, .10), (.10, .20), (.10, .26), (.03, .34), (.02, .72), (0, .74)], "@zeliwo", 14)
    # krzywa wieża na rogu
    tx, tz, R = 7.62, z0 - .18, 1.10; N = 28; ring = lambda h, q, dx=0.0, dz=0.0: [V(tx + dx + q * math.sin(math.tau * i / N), h, tz + dz + q * math.cos(math.tau * i / N)) for i in range(N)]
    levels = [(0, R + .12, "@kamien"), (.66, R + .12, None), (.66, R, "@tk_szary"), (3.24, R, None), (3.24, R + .09, "@drewno_ciemne"), (3.44, R + .09, None), (3.44, R, "@tk_szary"), (B + .02, R, "@tk_szary"), (B + 1.05, R, None), (B + 1.05, R + .14, "@drewno_ciemne"), (B + 1.28, R + .20, None)]
    def shell(a, b, sl, dx0=0.0, dx1=0.0):
        A_, B_ = ring(a[0], a[1], dx0), ring(b[0], b[1], dx1)
        for i in range(N):
            j = (i + 1) % N; e = V(math.sin(math.tau * (i + .5) / N), 0, math.cos(math.tau * (i + .5) / N)); nn = [F.unit(V(math.sin(math.tau * q / N), max(0, (a[1] - b[1]) / max(.01, b[0] - a[0])), math.cos(math.tau * q / N))) for q in (i, j, j, i)]
            if b[0] < B + .5 and min(A_[i][2], A_[j][2]) > z0 + .25:
                continue
            g.poly([A_[i], A_[j], B_[j], B_[i]], sl, e, normals=nn)
    for a, b in zip(levels, levels[1:]):
        if a[2]:
            shell(a, b, a[2])
    for h, a, b in ((.66, R, R + .12), (3.44, R, R + .09)):
        F.lathe(g, (tx, h, tz), (0, 1, 0), [(b, -.001), (a, .012)], "@drewno_ciemne", 28)
    cone = [(B + 1.16, R + .42, 0), (B + 1.75, R * .80, .03), (B + 2.75, R * .50, .10), (B + 3.75, R * .26, .24), (B + 4.45, .10, .46), (B + 4.75, .03, .62)]
    A_ = ring(cone[0][0], cone[0][1]); g.poly(A_, "wood_dark", V(0, -1, 0))
    g.hulls.append([p for h, q in ((B + .05, R), (B + 1.16, R + .3)) for p in ring(h, q)[::4]] + ring(cone[2][0], cone[2][1], cone[2][2])[::4] + [V(tx + .3, B + 4.0, tz)])
    for a, b in zip(cone, cone[1:]):
        P0, P1 = ring(a[0], a[1], a[2]), ring(b[0], b[1], b[2])
        for i in range(N):
            j = (i + 1) % N; g.poly([P0[i], P0[j], P1[j], P1[i]], "shingle", V(math.sin(math.tau * (i + .5) / N), .4, math.cos(math.tau * (i + .5) / N)))
    q = V(tx + .62, B + 4.72, tz); F.sweep(g, [q, q + V(.05, .55, 0)], .018, "@zeliwo", 8); g.ball(*(q + V(.01, .06, 0)), .06, .06, .06, "zloto", 12, 8); q = q + V(.05, .50, 0)                      # chorągiewka: kot
    g.loft([(q + V(-.22, .05, 0), V(0, .05, 0), V(0, 0, .015)), (q + V(-.05, .09, 0), V(0, .09, 0), V(0, 0, .022)), (q + V(.14, .10, 0), V(0, .08, 0), V(0, 0, .020)), (q + V(.20, .08, 0), V(0, .02, 0), V(0, 0, .010))], "bl_czarna", 12); g.ball(*(q + V(.20, .22, 0)), .075, .070, .025, "bl_czarna", 14, 9); F.sweep(g, [q + V(-.20, .07, 0), q + V(-.34, .18, 0), q + V(-.30, .34, 0)], .014, "@bl_czarna", 7)
    for a in (.15, .25):
        F.sweep(g, [q + V(a, .27, 0), q + V(a + (a - .2) * .3, .35, 0)], .016, "@bl_czarna", 6)
    for ang, vs in ((math.pi, (1.0, 4.1, B + .15)), (math.pi - .95, (2.3, 5.3)), (math.pi + .95, (2.3, 5.3))):                                       # okna wieży: ostrołuk, w jednym ktoś stoi
        e = V(math.sin(ang), 0, math.cos(ang)); f = Facade(g, V(tx, 0, tz) + e * (R - .03), e, 1, 0, 3, "white")
        for v in vs:
            w, h = .25, (1.15 if v < B else .62); pts = [(-w, 0), (w, 0), (w, h * .66), (w * .62, h * .86), (0, h), (-w * .62, h * .86), (-w, h * .66)]
            g.poly([f.P(a, v + b, .045) for a, b in pts], "@swiatlo" if (v, ang) != (1.0, math.pi) else "@tk_granat", e); F.sweep(g, [f.P(a, v + b, .06) for a, b in pts + pts[:1]], .042, "@drewno_ciemne", 8); F.sweep(g, [f.P(0, v, .06), f.P(0, v + h, .06)], .016, "@drewno_ciemne", 6); F.sweep(g, [f.P(-w, v + h * .42, .06), f.P(w, v + h * .42, .06)], .016, "@drewno_ciemne", 6)
            if v == 4.1:
                g.ball(*f.P(.06, v + .50, .050), .11, .14, .012, "czarny", 16, 10); g.ball(*f.P(.06, v + .20, .050), .17, .24, .010, "czarny", 16, 10); [g.ball(*f.P(.06 + q_ * .04, v + .52, .062), .018, .022, .006, "bl_biala", 9, 6) for q_ in (-1, 1)]
    g.boxes.append(("Wieza", tx - 1.0, tx + 1.0, 0, B, tz - .95, z0 + .05)); g.boxes.append(("WiezaBok", tx - 1.18, tx + 1.18, 0, 3, tz - .45, z0 + .05))
    # ganek
    pz = z0 - 1.30; a0, a1 = px - 1.75, px + 1.75
    g.box(a0, a1, 0, y - .02, pz - .22, z0 + .02, "stone"); g.slab(a0, a1, 0, y - .02, pz - .22, z0, name="Ganek"); door_ramp(g, px, pz - .22, 2.7, y - .02, slot="stone", mat=False)
    for i in range(12):
        zz = pz - .22 + i * (z0 - pz + .22) / 12; g.soft_hexa([[[V(a, b, e) for e in (zz + .006, zz + (z0 - pz + .22) / 12 - .004)] for b in (y - .02, y)] for a in (a0 - .03 + .02 * (i % 3), a1 + .03 - .02 * (i * 2 % 3))], "@drewno_ciemne", b=.004)
    g.box(-.40 - .55, -.40 + .55, y, y + .012, z0 - .72, z0 - .10, "@tk_fiolet"); [F.lathe(g, (-.40 + q * .16, y + .012, z0 - .36), (0, 1, 0), [(.055, 0), (0, .002)], "@bl_biala", 14) or F.lathe(g, (-.40 + q * .16, y + .014, z0 - .37), (0, 1, 0), [(.022, 0), (0, .002)], "@czarny", 10) for q in (-1, 1)]
    for q, t in ((-1, .10), (1, -.05)):                                    # słupy: krzywe, z głowicą
        o = V(px + q * 1.52, y, pz); tp = V(px + q * 1.52 + t, 2.92, pz)
        g.snake([o, o + V(t * .1 - q * .05, .75, 0), o + V(t * .9 + q * .05, 1.8, 0), tp], [.085, .065, .062, .080], "drewno_ciemne", 16); g.box(o[0] - .13, o[0] + .13, y, y + .20, pz - .13, pz + .13, "@drewno_ciemne"); g.box(tp[0] - .14, tp[0] + .14, 2.80, 2.94, pz - .14, pz + .14, "@drewno_ciemne"); g.boxes.append(("Slup", o[0] - .11, o[0] + .11, y, 2.9, pz - .11, pz + .11))
        for w in (.35, .70):
            F.sweep(g, [tp + V(-q * .06, -.55, 0), tp + V(-q * w * .7, -.16, 0), tp + V(-q * w, -.02, 0)], .026, "@drewno_ciemne", 8)
        web(g, (tp[0] - q * .06, 2.80, pz - .02), (-q * .62, 0, 0), (0, -.60, 0), 1.6)
        for i in range(6):                                               # balustrada
            zz = pz + .22 + i * .19; F.sweep(g, [V(px + q * 1.62, y, zz), V(px + q * (1.62 + .02 * (i % 2)), y + .74, zz)], .018, "@drewno_ciemne", 7)
        F.sweep(g, [V(px + q * 1.60, y + .82, pz), V(px + q * 1.64, y + .76, pz + .6), V(px + q * 1.62, y + .84, z0)], .036, "@drewno_ciemne", 9); g.boxes.append(("Porecz", *sorted((px + q * 1.56, px + q * 1.68)), y, y + .85, pz, z0))
    g.hexa([[[V(a, b + (0 if e < z0 - 1 else .36), e) for e in (pz - .42, z0)] for b in (2.92, 3.04)] for a in (a0 - .15, a1 + .15)], "shingle"); g.box(a0 - .10, a1 + .10, 2.84, 2.93, pz - .30, pz - .20, "@drewno_ciemne"); g.boxes.append(("DachGanku", a0, a1, 2.92, 3.2, pz - .4, z0))
    for i in range(14):
        F.lathe(g, V(a0 - .02 + i * (a1 - a0 + .04) / 13, 2.86, pz - .30), (0, 0, -1), [(0, 0), (.10, 0), (.10, .02), (0, .024)], "@drewno_ciemne", 14)
    for i, x in enumerate((-1.25, -.95, .30)):
        bat(g, (x, 2.92, pz + .25 + .12 * i), (0, 0, -1), 1.0)
    lx = px + .95; F.sweep(g, [V(lx, 3.0, pz + .1), V(lx, 2.66, pz + .1)], .008, "@zeliwo", 6); F.lathe(g, (lx, 2.36, pz + .1), (0, 1, 0), [(0, 0), (.08, 0), (.09, .02), (.07, .03), (.09, .22), (.12, .24), (.05, .31), (0, .32)], "@klosz", 6); F.lathe(g, (lx, 2.58, pz + .1), (0, 1, 0), [(.12, 0), (.05, .09), (.02, .11), (0, .11)], "@zeliwo", 6); g.lamps.append(("Latarnia", lx, 2.35, pz + .1, 1.3, 4.2, (1, .62, .28)))
    with rek(g, "dwor_dynie") as q:
        HT.pumpkin(q, a1 - .30, y, pz + .02, 1.0, -16, 1); HT.pumpkin(q, a0 - .36, 0, pz - .05, 1.35, 14); HT.pumpkin(q, a0 - .86, 0, pz + .28, .85, 34, 1)
    g.decal_on(n, 1.70, 1.35, .55, .55, 5, .04, .012, "dwor")
    # tablica agenta, uschnięte drzewo, nagrobki, płotek
    sx, sz = 5.0, -4.05
    for q in (-.52, .52):
        F.sweep(g, [V(sx + q, 0, sz), V(sx + q * 1.02 + .04, 1.75, sz)], .035, "@drewno_jasne", 8)
    fs = Facade(g, V(sx, 0, sz - .04), V(0, 0, -1), 1, 0, 1, "white"); g.decal_on(fs, -.02, .62, 1.30, 1.30, 0, .05, .012, "dwor"); g.decal_on(Facade(g, V(sx, 0, sz + .04), V(0, 0, 1), 1, 0, 1, "white"), .02, .62, 1.30, 1.30, 0, -.05, .012, "dwor"); g.decal_on(fs, .12, .02, .80, .80, 4, -.07, .030, "dwor"); g.boxes.append(("Tablica", sx - .6, sx + .6, 0, 1.75, sz - .05, sz + .05)); crow(g, sx - .35, 1.66, sz, 1.0)
    with rek(g, "dwor_drzewo") as q:
        HT.dead_tree(q, -8.30, -3.75)
    for x, t, w in ((-6.55, .07, "@kamien"), (-5.35, -.10, "@tk_szary")):
        f = Facade(g, V(x, 0, -3.75), V(0, 0, -1), 1, 0, 1, "white"); at = lambda a, b, d: f.P(a * math.cos(t) - b * math.sin(t), b * math.cos(t) + a * math.sin(t), d); pts = [(-.27, -.05), (.27, -.05), (.27, .55)] + [(.27 * math.cos(q_ * math.pi / 8), .55 + .24 * math.sin(q_ * math.pi / 8)) for q_ in range(1, 8)] + [(-.27, .55)]
        g.poly([at(a, b, .07) for a, b in pts], w, f.n); g.poly([at(a, b, -.07) for a, b in pts], w, -f.n)
        for p_, q_ in zip(pts, pts[1:] + pts[:1]):
            g.poly([at(*p_, .07), at(*q_, .07), at(*q_, -.07), at(*p_, -.07)], w, at(p_[0] + q_[0], p_[1] + q_[1] - .5, 0) - at(0, -.05, 0))
        F.sweep(g, [at(0, .34, .074), at(0, .66, .074)], .018, "@czarny", 7); F.sweep(g, [at(-.09, .55, .074), at(.09, .55, .074)], .018, "@czarny", 7); [F.sweep(g, [at(-.15 + .02 * j, .26 - j * .07, .074), at(.15 - .03 * j, .26 - j * .07, .074)], .007, "@czarny", 6) for j in range(3)]
        g.ball(x, .0, -4.05, .30, .10, .42, "czekolada", 16, 9); g.boxes.append(("Nagrobek", x - .28, x + .28, 0, .78, -3.84, -3.66))
        for i in range(8):
            F.sweep(g, [V(x - .35 + i * .1, 0, -3.62 - .28 * (i % 2)), V(x - .36 + i * .1 + .04 * (i % 3 - 1), .16 + .05 * (i % 3), -3.64 - .28 * (i % 2))], .008, "@tk_oliwka", 5)
    g.chimney(-4.8, 1.9, B + 1.0, B + 3.5, .8); g.chimney(3.6, 2.4, B + .9, B + 3.0, .6); crow(g, -4.8, B + 3.62, 1.9, 1.4); crow(g, -1.55, B + 1.25, z0 - .35, 1.1)
    s.pipe(8.5, .1, B - .4)
    extra = manor_inside(g, x0, x1, z0, z1, y, c, y1, c1)
    g.foot = [x0, x1, z0, z1]; g.style = "com"
    g.zones = [(x0 + T, x1 - T, y - .1, c1, z0 + T, z1 - T)]
    g.finish(); g.write(f"{OUT}/stary_dwor.glb")
    g.mission = {"mission_title": "Haunted Bargain", "mission_pay": 1.7, "mission_time": 1.3, "district": 1,
                 "mission_text": "The manor's cheap because it comes with a tenant. Jerome slams the doors and carries furniture back the moment you look away. Grab what he's carrying and he'll let go. He likes séances and organ music. He does not like people waking Great-Grandma."}
    ghost = ['[node name="Duch" type="Node3D" parent="Shell" unique_id=71660001]\nscript = ExtResource("ghost")\nroom = AABB(%g, 0, %g, %g, %g, %g)\n' % (x0, z0 - 1.6, x1 - x0, B, z1 - z0 + 1.6)]
    g.scene(f"{SCN}/stary_dwor.tscn", RES + "stary_dwor.glb", "stary dwór", (11, 4, 4, 5), B + 5.3, weight=.5, walk=(-1.4, .6, -4.5, pz - .22), extra=ghost + extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("ghost", "haunting"), ("fire", "green_fire"), ("seance", "seance_table"), ("pivot", "pivot_case"), ("head", "turning_head"), ("sleepy", "sleepy_ghost"), ("slide", "slide_stairs"), ("guest", "house_guest"), ("eye", "critic_eye"), ("pipes", "pipe_organ"))}
            | {"hrabia": RES + "zab_hrabia.glb", "zuchwa": RES + "zab_zuchwa.glb", "flame": RES + "zab_plomien.glb", "duch": "res://assets/models/meble/duch.glb"})


def manor_inside(g, x0, x1, z0, z1, y, c, y1, c1):
    """Wnętrze dworu; klocki w haunt.py. Zwraca dodatkowe węzły sceny (duchy, schody, stolik do seansu...)."""
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T; ha, hb = -2.40, 2.70; H = P / 2; W, G = "@drewno_ciemne", "@zloto"; r = random.Random(8); out = []
    sx0, sx1, sz0, sz1 = 1.52, hb - H, -1.35, 2.85; hole = (sx0, sx1, sz0, sz1)
    g.inner_door("DrzwiSalon", "x", ha, .05, y, .95, 2.05, leaf="drzwi_dwor", hinge=1, swing=-1, slot=W); g.inner_door("DrzwiBiblioteka", "x", hb, -1.96, y, .95, 2.05, leaf="drzwi_dwor_bib", hinge=1, swing=1, slot=W)
    g.inner_door("DrzwiGabinet", "x", ha, -.80, y1, .95, 2.05, leaf="drzwi_dwor_gab", hinge=1, swing=-1, slot=W); g.inner_door("DrzwiSypialnia", "x", hb, 3.48, y1, .95, 2.05, leaf="drzwi_dwor", hinge=1, swing=1, slot=W)
    hall = R4(ha + H, hb - H, Z0, Z1)
    g.room(R4(X0, ha - H, Z0, Z1), y, c, "@adamaszek_zielen", "@jodelka", skirt=W, lower=(1.0, "@boazeria"), crown=W)
    g.room(hall, y, c, "@adamaszek_sliwka", "@plytki_szachownica", skirt=W, lower=(1.0, "@boazeria"), holes=[hole + ("c",)])
    g.room(R4(hb + H, X1, Z0, Z1), y, c, "@adamaszek_granat", "@podloga_stara", skirt=W, crown=W)
    g.room(R4(X0, ha - H, Z0, Z1), y1, c1, "@adamaszek_granat", "@jodelka", skirt=W, lower=(1.0, "@boazeria"), crown=W)
    g.room(hall, y1, c1, "@adamaszek_sliwka", "@podloga_stara", skirt=W, holes=[hole + ("f",)])
    g.room(R4(hb + H, X1, Z0, Z1), y1, c1, "@adamaszek_bordo", "@podloga_stara", skirt=W, crown=W)
    thresholds(g, W)
    g.slab(x0 + .05, x1 - .05, 0, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, y1, z0 + .05, z1 - .05, hole, "Strop"); g.slab(x0 + .05, x1 - .05, c1, c1 + .15, z0 + .05, z1 - .05, name="Sufit")
    S2 = lambda ax, cc, sd, a, v, w, cell, t=0.0, d=.010: g.decal(ax, cc, sd, a, v, w, w, cell, t, d, "dwor2"); D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, v, w, w, cell, t, .008, "dwor")
    face = lambda ax, cc, sd, a, v: Facade(g, V(cc, v, a) if ax == "x" else V(a, v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "white")
    # schody: ścianka i poręcz stoją, stopnie są osobno (scripts/houses/slide_stairs.gd kładzie je w zjeżdżalnię)
    n = 17; steps(g, sx0, sx1, sz0, sz1, y, y1, n); rs, d = (y1 - y) / n, (sz1 - sz0) / n
    out.append(node("Schody", "Node3D", 71660010, "slide", (sx0 + sx1) / 2 + .03, y, sz0, 0, f"count = {n}\nrise = {rs:.5g}\nrun = {d:.5g}\nwidth = {sx1 - sx0:.4g}\nlever_at = Vector3({sx0 - .022 - (sx0 + sx1) / 2 - .03:.4g}, 1.22, 2.18)\nlever_yaw = -90.0\n"))
    with rek(g, "dwor_wajcha", shadow=False) as q:
        HT.lever_plate(q, frame((sx0 - .022, y + 1.22, sz0 + 2.18), -90))
    S2("x", sx0 - .012, -1, sz0 + 2.80, y + 1.02, .56, 4, .03)
    g.banister([(sx0 - .05, sz1 - .02), (sx0 - .05, sz0 - .06), (sx1 - .03, sz0 - .06)], y1, tread=W, white="@drewno_mahon", ends=(True, False))
    # portrety przodków: oczy wodzą wzrokiem
    eyes = {1: ((-.105, -.113), (.098, -.113)), 2: ((-.142, .040), (.052, .031)), 3: ((-.052, -.104), (.142, -.104))}; k_ = 0
    for ax, cc, sd, a, v, w, cell, t in (("x", hb - H, -1, -.70, y + 2.05, .72, 2, .04), ("x", hb - H, -1, .62, y + 2.72, .72, 3, -.03), ("x", hb - H, -1, 1.92, y1 + 1.08, .72, 1, .02), ("x", X0 + .345, 1, 1.75, y + 2.32, .84, 1, .02), ("x", X0, 1, 1.30, y1 + 1.80, .86, 2, -.03), ("x", X1, -1, 2.95, y1 + 1.72, .82, 3, .03), ("z", Z1, -1, -1.46, y + 1.86, .78, 1, -.02)):
        k_ += 1
        with rek(g, f"dwor_rama{k_}", shadow=False) as q:
            gilt_frame(q, ax, cc, sd, a, v, w, t)
        f = face(ax, cc, sd, a, v); g.decal_on(f, 0, -w / 2, w, w, cell, t, .026, "dwor2")
        for e, (u, b) in enumerate(eyes[cell]):
            rad = w * .031; p = f.P((u * math.cos(t) - b * math.sin(t)) * w, (b * math.cos(t) + u * math.sin(t)) * w, .026 - rad * .55); out.append(node(f"Oko{k_}{'ab'[e]}", "Node3D", 71660100 + k_ * 2 + e, "eye", *p, (90 if sd > 0 else -90) if ax == "x" else (0 if sd > 0 else 180), f"radius = {rad:.4g}\n"))
    # świece wiszące w powietrzu
    with rek(g, "dwor_swiece", shadow=False) as q:
        i_ = 0
        for xa, xb, za, zb, cc, m in ((ha + .5, .9, Z0 + .6, Z1 - .5, c, 11), (3.4, X1 - .6, Z0 + .5, Z1 - .9, c, 13), (X0 + .9, ha - .6, Z0 + .5, Z1 - .5, c1, 9)):
            for i in range(m):
                i_ += 1; HT.candle(q, V(xa + (xb - xa) * ((i * .618 + .2) % 1), cc - .42 - .42 * ((i * .37) % 1), za + (zb - za) * ((i * .414 + .3) % 1)), r.uniform(.12, .20), .021, i_)
    for nm, x, z, cc, e in (("SwiatloHol", -.6, .4, c, 1.5), ("SwiatloBiblioteka", 5.4, .6, c, 1.9), ("SwiatloGabinet", -5.6, .7, c1, 1.7)):
        g.lamps.append((nm, x, cc - .75, z, e, 6.5, (1, .74, .44)))
    chandelier(g, "ZyrandolSalon", -5.3, .9, c, y + .22, 1.8, 6.5); chandelier(g, "ZyrandolSypialnia", 6.0, .9, c1, y1 + .22, 1.6, 6.5); chandelier(g, "ZyrandolSchody", -.6, .6, c1, y1 + .22, 1.6, 6.5)
    g.box(-1.2, .4, y, y + .012, Z0 + .15, 2.6, "@tk_bordo"); [g.box(a, a + .05, y, y + .014, Z0 + .15, 2.6, G) for a in (-1.16, .31)]; [g.box(a, a + .02, y, y + .0135, Z0 + .15, 2.6, "@tk_fiolet") for a in (-1.05, .23)]
    # salon: kominek-paszcza z zielonym ogniem
    zk = 1.75; B = frame((X0, y, zk), 90)
    with rek(g, "dwor_kominek") as q:
        HT.hearth(q, B, c - y)
    with rek(g, "dwor_polana", shadow=False) as q:
        HT.logs(q, B); [HT.candle(q, B(a, 1.24, .40), h, .028, i) for i, (a, h) in enumerate(((-.96, .20), (-.84, .12), (.92, .17)))]; K_ = frame(B(.60, 1.24, .40), 74); HT.skull(q, K_); HT.candle(q, K_(0, .222, -.014), .07, .022, 9)
    g.box(X0 + .012, X0 + .03, y, y + .90, zk - .56, zk + .56, "@czarny"); g.boxes += [("Kominek", X0, X0 + .50, y, c, zk - .95, zk + .95), ("Polka", X0, X0 + .60, y + 1.1, y + 1.24, zk - 1.10, zk + 1.10), ("Jezyk", X0, X0 + .74, y, y + .055, zk - .62, zk + .62)]
    g.lamps.append(("OgienZielony", X0 + .78, y + .48, zk, 1.6, 4.2, (.45, 1, .35))); out.append(node("Ogien", "Node3D", 71660011, "fire", *B(0, .15, .27), 90, 'model = ExtResource("flame")\nlamp = "OgienZielony"\n')); g.toy("paszcza", *B(0, .55, .42), 90, (1.00, .80, .36))
    for s in (-1, 1):
        out.append(node(f"OkoKominka{'LP'[s > 0]}", "Node3D", 71660012 + (s > 0), "eye", *B(s * .27, 1.55, .325), 90, "radius = 0.108\n"))
    S2("x", X0, 1, 3.86, y + 1.55, .50, 12, -.04)
    # organy: piszczałki skaczą, Hieronim tańczy
    oz = -1.42; O = frame((X0 + .56, y, oz), 90); hs = "1.05, 1.24, 1.42, 1.56, 1.64, 1.56, 1.42, 1.24, 1.05"
    with rek(g, "dwor_organy") as q:
        GR.organ_console(q, O)
    g.boxes += [("Organy", X0, X0 + .84, y, y + 1.32, oz - .66, oz + .66), ("LawaOrgany", X0 + 1.02, X0 + 1.33, y, y + .50, oz - .40, oz + .40)]; g.toy("organy", *O(0, .98, .22), 90, (1.10, .56, .46), None, (), ["Jerome's dancing. He won't steal anything for a while.", "The only song he knows. The only one you know, too.", "There's a ghost on the dance floor. The doors get a break.", "You played \"Happy Birthday.\" He took offense, and then he danced."])
    out.append(node("Piszczalki", "Node3D", 71660014, "pipes", X0 + .11, y + 1.10, oz, 90, f"heights = PackedFloat32Array({hs})\n")); S2("z", Z0, 1, -7.98, y + 1.30, .46, 10, .04)
    tx, tz = -3.15, 3.45; F.lathe(g, (tx, y, tz), (0, 1, 0), [(0, 0), (.22, 0), (.24, .02), (.05, .10), (.04, .50), (.10, .62), (0, .62)], W, 22); F.lathe(g, (tx, y + .62, tz), (0, 1, 0), [(0, 0), (.42, 0), (.44, .015), (.44, .03), (.42, .045), (0, .045)], "@drewno_mahon", 34); g.boxes.append(("StolikSalon", tx - .34, tx + .34, y, y + .665, tz - .34, tz + .34))
    D("x", ha - H, -1, 2.42, y + 1.30, .58, 7, .03); S2("z", Z1, -1, -4.1, y + 1.30, .52, 5, -.03)
    # hol: agentka z ulotkami, ręce zamiast wieszaka
    R = frame((ha + H + .25, y, -1.68), 90)
    with rek(g, "dwor_agentka") as q:
        HT.realtor_table(q, R)
    g.boxes.append(("StolikAgentki", ha + H, ha + H + .50, y, y + .76, -2.16, -1.20)); S2("x", ha + H, 1, -1.68, y + 1.62, .80, 0, -.02, .012); S2("x", ha + H + .502, 1, -1.68, y + .20, .60, 6, 0, .012)
    out.append(node("Agentka", "Node3D", 71660015, "guest", ha + H + .30, y, -.86, -90, 'kinds = PackedInt32Array(5)\nclips = PackedStringArray("Talk_with_Hands_Open", "Talk_Passionately", "Talk_with_Right_Hand_Open", "Phone_Conversation")\nkey = 3\n')); g.toy("agentka", ha + H + .30, y + .95, -.86, 90, (.60, 1.50, .56))
    A = frame((ha + H, y + 1.55, 3.30), 90)
    with rek(g, "dwor_rece", shadow=False) as q:
        HT.hands(q, A)
    g.toy("piatka", *A(.51, .06, .16), 90, (1.35, .50, .34)); D("x", ha + H, 1, 1.45, y + 1.28, .56, 6, -.03); g.switch("z", Z0, 1, .62, y); S2("z", Z0, 1, 1.95, y + 1.35, .56, 13, -.05); S2("z", Z1, -1, 1.60, y + 1.30, .50, 14, .03)
    # biblioteka: księgi po sufit, obrotowy regał, seans
    with rek(g, "dwor_regal_a") as q:
        HT.shelves(q, frame((3.58, y, Z1), 180), 1.52, 2.60, 3)
    with rek(g, "dwor_regal_b") as q:
        HT.shelves(q, frame((5.12, y, Z1), 180), 1.46, 2.60, 7)
    g.boxes += [("Regal", 2.80, 5.87, y, y + 2.68, Z1 - .40, Z1), ("RegalObrotowy", 6.94, 8.46, y, y + 2.42, Z1 - .40, Z1)]; ladder(g, 4.30, y, Z1 - .46)
    out.append(node("RegalObrotowy", "Area3D", 71660016, "pivot", 7.70, y, Z1 - .215, 180, 'streamer = ExtResource("duch")\n'))
    ox, oz2 = 4.30, .10; g.boxes.append(("StolikSeans", ox - .46, ox + .46, y, y + .72, oz2 - .46, oz2 + .46)); out.append(node("Seans", "Area3D", 71660017, "seance", ox, y, oz2, 0))
    with rek(g, "dwor_kot", shadow=False) as q:
        HT.cat(q, frame((ox + .02, y, oz2 - .02), 145))
    with rek(g, "dwor_krag", shadow=False) as q:
        chalk(q, ox, y, oz2)
    S2("x", hb + H, 1, .95, y + 1.30, .60, 8, .03); D("x", X1, -1, .55, y + 1.42, .56, 9, -.03); D("z", Z0, 1, 6.6, y + 1.35, .56, 13, .02); D("x", hb + H, 1, 2.55, y + 1.35, .52, 8, -.02)
    # gabinet: hrabia przy biurku (głowa i żuchwa ruszają się osobno)
    qx, qz = -5.55, .95; Q = frame((qx, y1, qz), 0)
    with rek(g, "dwor_biurko") as q:
        HT.desk(q, Q)
    with rek(g, "dwor_tron") as q:
        HT.throne(q, frame((qx, y1, qz + .80), 0))
    with rek(g, "dwor_hrabia") as q:
        HT.count_body(q, frame((qx, y1 + .50, qz + .74), 0))
    g.boxes += [("BiurkoHrabiego", qx - .95, qx + .95, y1, y1 + .79, qz - .43, qz + .43), ("FotelHrabiego", qx - .40, qx + .40, y1, y1 + 1.45, qz + .52, qz + 1.16)]; out.append(node("Hrabia", "Area3D", 71660018, "head", qx, y1 + 1.075, qz + .775, 180, head_of("hrabia", "zuchwa", "Chat with the Count", ["\"I won't get up. It's my knee. And the other knee. And the rest.\"", "\"I'll sign it when I find my index finger.\"", "\"I've lost weight. Can you tell?\"", "\"Take the couch. It digs into me anyway.\"",
        "\"In my day it took FOURTEEN men to carry furniture.\"", "\"Coffee goes right through me. Literally.\"", "\"I'm selling the house with regret. And with my mother-in-law.\""])))
    with rek(g, "dwor_regal_c") as q:
        HT.shelves(q, frame((X0 + .82, y1, Z1), 180), 1.30, 2.34, 9)
    g.boxes.append(("Regal", X0 + .14, X0 + 1.50, y1, y1 + 2.42, Z1 - .40, Z1)); D("z", Z0, 1, -5.55, y1 + 1.30, .60, 10, .02); D("x", ha - H, -1, 1.3, y1 + 1.35, .54, 5, .03)
    # piętro: garderoba donikąd
    wz = 2.62; WB = frame((ha + H, y1, wz), 90)
    with rek(g, "dwor_mur") as q:
        HT.blind_wall(q, WB)
    g.boxes.append(("Mur", ha + H, ha + H + .075, y1, y1 + 2.1, wz - .55, wz + .55)); g.toy("donikad", *WB(-.45, 0, .078), 90, (.80, 1.70, .20), "zab_donikad"); S2("x", ha + H, 1, wz, y1 + 2.02, .62, 7, .02, .115)
    # sypialnia: prababcia chrapie, lepiej nie budzić
    bx, bz = 6.3, -1.45; BD = frame((bx, y1, bz), 0)
    with rek(g, "dwor_loze") as q:
        HT.bed(q, BD)
    g.boxes += [("Loze", bx - .91, bx + .91, y1, y1 + .56, bz - 1.07, bz + 1.07)] + [("Slup", bx + s * .86 - .05, bx + s * .86 + .05, y1, y1 + 2.13, bz + t * 1.02 - .05, bz + t * 1.02 + .05) for s in (-1, 1) for t in (-1, 1)]
    out.append(node("Prababcia", "Area3D", 71660019, "sleepy", bx - .38, y1 + .74, bz - .66, 0, "quilt_at = Vector3(0.38, -0.2, 0.60)\n")); S2("z", Z1, -1, 5.0, y1 + 1.35, .54, 11, -.04); D("x", hb + H, 1, 2.4, y1 + 1.35, .50, 6, .03)
    # pajęczyny i nietoperze w kątach
    with rek(g, "dwor_pajeczyny", False, False) as q:
        for xc, sx in ((X0, 1), (ha - H, -1), (ha + H, 1), (hb + H, 1), (X1, -1)):
            for zc, sz in ((Z0, 1), (Z1, -1)):
                for cc in (c, c1):
                    if r.random() < .55:
                        web(q, (xc + sx * .02, cc - .10, zc + sz * .02), (sx * .62, 0, 0), (0, -.55, 0), 1.4)
    for x, zz, cc in ((X0 + .7, -.2, c), (X0 + .9, 0.0, c), (hb + .8, 3.2, c1), (hb + 1.05, 3.35, c1), (-1.9, 3.6, c1)):
        bat(g, (x, cc, zz), (0, 0, -1) if zz > 0 else (0, 0, 1), 1.0)
    # rzeczy do wyniesienia
    S = lambda nm, kd, x, yy_, z, yaw=0.0: g.slot(nm, kd, x, yy_, z, yaw)
    S("Kanapa", "m_kanapa_duch", -5.6, y, Z1 - .55, 180); S("Fotel", "m_fotel", -6.45, y, .30, -55); S("Zbroja", "m_zbroja", -5.55, y, Z0 + .40, 0); S("Zegar", "m_zegar", -3.15, y, Z0 + .28, 0); S("Gramofon", "m_gramofon", tx, y + .665, tz, 200); S("LustroDuch", "m_lustro_duch", -3.05, y, 1.55, 270)
    S("Zbroja2", "m_zbroja", ha + .62, y, 2.35, 90); S("Kandelabr", "m_kandelabr", .75, y, 3.75, 180); S("Gargulec", "m_gargulec", 1.05, y, Z0 + .42, 0)
    S("Kufer", "m_mimik", X1 - .48, y, 1.55, 270); S("Ksiega", "m_ksiega", 6.05, y, .75, 200); S("Kociolek", "m_kociolek", 7.9, y, -1.85, 330); S("Globus", "m_globus", 6.36, y, 3.68, 180); S("Lalka", "m_lalka", 5.6, y, -2.0, 20)
    S("Skrzynia", "m_skrzynia", ha + .75, y1, Z1 - .40, 180); S("Manekin", "m_manekin", 2.15, y1, -2.05, 0); S("Lustro", "m_lustro", -.4 + 1.35, y1, Z0 + .42, 0); S("Lalka2", "m_lalka", -1.65, y1, 1.0, 90)
    S("Fisharmonia", "m_fisharmonia", -4.6, y1, Z1 - .50, 180);
    S("Gargulec2", "m_gargulec", X0 + .55, y1, .2, 90); S("Kandelabr2", "m_kandelabr", -3.0, y1, .85, 270); S("Kufer2", "m_mimik", -7.0, y1, Z0 + .45, 0)
    S("Szafa", "m_szafa", 4.0, y1, Z0 + .42, 0); S("Toaletka", "m_toaletka", 6.6, y1, Z1 - .42, 180); S("LustroDuch2", "m_lustro_duch", 8.15, y1, 1.2, 270); S("Manekin2", "m_manekin", 3.3, y1, 1.0, 90)
    return out


def steps(g, x0, x1, z0, z1, y0, y1, n):
    """Bieg schodów bez stopni (te są ruchome): pochylnia, boazeria pod biegiem, listwa i poręcz z tralkami."""
    r, d = (y1 - y0) / n, (z1 - z0) / n; ang = math.atan2(y1 - y0, z1 - z0); W, M = "@drewno_ciemne", "@drewno_mahon"
    for i in range(n):
        za, tp = z0 + i * d, y0 + (i + 1) * r; g.poly([V(x0, y0, za), V(x0, y0, za + d), V(x0, tp - .036, za + d), V(x0, tp - .036, za)], "@boazeria", V(-1, 0, 0)); g.box(x0 - .012, x0 + .012, tp - r - .10, tp - .036, za - .002, za + d + .002, M)
    g.poly([V(x0, y0, z1), V(x1, y0, z1), V(x1, y1 - .25, z1), V(x0, y1 - .25, z1)], "@boazeria", V(0, 0, 1)); g.poly([V(x0, y0 - .02, z0 + d), V(x1, y0 - .02, z0 + d), V(x1, y1 - r - .05, z1 + d * .0), V(x0, y1 - r - .05, z1)], W, V(0, 1, -.8))      # deska pod stopniami, widać ją tylko w zjeżdżalni
    a, b = V((x0 + x1) / 2, y0, z0 - d / 2), V((x0 + x1) / 2, y1, z1 - d / 2); ln = float(np.linalg.norm(b - a)); g.ramps.append(("Schody", (a + b) / 2 - V(0, math.cos(ang), -math.sin(ang)) * .15, (x1 - x0, .3, ln), ang, 0.0)); g.boxes.append(("SchodyGora", x0, x1, y1 - .2, y1, z1 - d / 2, z1 + .02)); k = (y1 - y0) / (z1 - z0)
    for i in range(10):          # sięgają w głąb pochylni, bez szpar w ściance (jak walkin.stairs)
        za = z0 + (z1 - z0) * i / 10; h = k * (za - z0 + d / 2) - .04
        if h > .04:
            g.boxes.append(("PodSchodami", x0, x1, y0, y0 + h, za, z0 + (z1 - z0) * (i + 1) / 10))
    x = x0 + .05; hand = lambda z: y0 + r + k * (z - z0) + .88; F.sweep(g, [V(x, hand(z0 + .02), z0 + .02), V(x, hand(z1 - .02), z1 - .02)], .026, W, 10); [g.baluster(x, z0 + (i + q) * d, y0 + (i + 1) * r - .03, hand(z0 + (i + q) * d), M) for i in range(n) for q in (.25, .75)]; g.newel(x, z0 + .04, y0, y0 + r + .95, W)


def gilt_frame(q, ax, cc, sd, a, v, w, t):
    """Złocona rama w liście, z koroną u góry i czaszką u dołu; obraz ma bok w."""
    f = Facade(q, V(cc, v, a) if ax == "x" else V(a, v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "white"); cs, sn = math.cos(t), math.sin(t); P_ = lambda u, b, d: f.P(u * cs - b * sn, u * sn + b * cs, d); h = w / 2 * .985
    HT.hexa_(q, P_, -h, h, -h, h, .004, .022, "drewno_ciemne", .004)
    for e in range(4):
        E = (lambda s, o, d, e=e: P_(*((s, h + o) if e == 0 else (h + o, -s) if e == 1 else (-s, -h - o) if e == 2 else (-h - o, s)), d)); L = h + .062
        HT.K.skin(q, [[E(s, o, d) for s in np.linspace(-L, L, 25)] for o, d in ((-.012, .024), (-.010, .040), (.012, .046), (.022, .060), (.048, .062), (.062, .040), (.064, .004))], "zloto", False, E(0, 0, -1))
        for i in range(13):
            s = -h + 2 * h * i / 12; q.ball(*E(s, .035, .060), .020, .020, .014, "zloto", 10, 7)
        for s in (-1, 1):
            HT.K.tube(q, [E(s * h * .62, .050, .055), E(s * h * .74, .085, .055), E(s * h * .88, .070, .058), E(s * h * .84, .045, .062)], [.008, .016, .014, .006], "zloto", 9, 4)
        HT.K.lathe(q, E(L, .0 + .030, .05), [(.050, 0), (.054, .010), (.030, .022), (.022, .016), (0, .026)], "zloto", 18, 2, f.n)
    for s in (-1, 1):
        HT.K.tube(q, [P_(s * .02, h + .10, .05), P_(s * .10, h + .125, .05), P_(s * .17, h + .085, .05), P_(s * .13, h + .068, .055)], [.020, .024, .016, .008], "zloto", 11, 5)
    q.ball(*P_(0, h + .115, .055), .034, .042, .026, "zloto", 16, 11); q.ball(*P_(0, -h - .045, .070), .036, .034, .022, "zloto", 16, 11); [q.ball(*P_(s * .013, -h - .040, .088), .009, .010, .006, "czarny", 9, 7) for s in (-1, 1)]


def ladder(g, x, y, z):
    """Drabina biblioteczna na szynie."""
    with rek(g, "dwor_drabina") as q:
        for s in (-.20, .20):
            HT.K.tube(q, [V(x + s, y + .05, z - .46), V(x + s, y + 2.62, z + .06)], .021, "drewno_jasne", 11, 6); HT.K.lathe(q, V(x + s - .014, y + .05, z - .46), [(.045, 0), (.050, .006), (.050, .022), (.045, .028)], "zeliwo", 18, 2, V(1, 0, 0)); HT.K.tube(q, [V(x + s, y + 2.52, z + .03), V(x + s, y + 2.66, z + .02), V(x + s, y + 2.66, z + .10)], .010, "zloto", 8, 4)
        for i in range(8):
            v = .30 + i * .30; e = z - .46 + .52 * (v - .05) / 2.57; HT.K.tube(q, [V(x - .23, y + v, e), V(x, y + v - .004, e), V(x + .23, y + v, e)], .015, "drewno_jasne", 10, 3)
    g.boxes.append(("Drabina", x - .22, x + .22, y, y + 2.4, z - .34, z + .06))


def chalk(g, x, y, z):
    """Krąg kredą na podłodze pod stolikiem: dwa okręgi, gwiazda, bazgroły."""
    ln = lambda a, b, w=.011: g.poly([a + V(0, 0, 0) + q for q in (lambda s: (s, (b - a) + s, (b - a) - s, -s))(np.cross(V(0, 1, 0), HT.K.unit(b - a)) * w)], "@bl_biala", V(0, 1, 0)); at = lambda t, r_: V(x + r_ * math.cos(t), y + .004, z + r_ * math.sin(t))
    for r_ in (.98, .84):
        [ln(at(math.tau * i / 48, r_), at(math.tau * (i + .86) / 48, r_)) for i in range(48)]
    [ln(at(math.tau * i / 5 + .3, .84), at(math.tau * (i + 2) / 5 + .3, .84)) for i in range(5)]
    for i in range(14):
        t = math.tau * (i + .3) / 14; ln(at(t, .87), at(t + .03 * (i % 3 - 1), .95), .008); ln(at(t - .03, .91), at(t + .04, .90 + .02 * (i % 2)), .008)


BUILD = {"stary_dwor": dwor, "sklep_zoologiczny": zoologiczny, "dom_pogrzebowy": pogrzebowy, "silownia": silownia}
