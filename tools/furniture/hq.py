"""Wystrój Siedziby: biuro, łazienka i garaż -> assets/models/siedziba/<nazwa>.glb

    python tools/furniture/hq.py [nazwa ...]      potem import w Godocie

Te same klocki i zasady co gear.py i staff.py: metry, środek podstawy w (0, 0, 0), przód w stronę +Z; rzeczy na ścianę
mają ścianę w z = 0. Wyjątek: *_sciany i *_podloga są od razu w układzie Siedziby (stawiać w zerze). Napisy: atlas "siedziba".
Miejsca w pokojach: scripts/levels/office_room.gd, bath_room.gd, garage_room.gd.
"""
import math
import os
import random
import sys

import build as B
import numpy as np

from build import F, I, V, Facade
from gear import CROP, G, TAU, bill, drop
from staff import boot, cloth, pillow, tape

OUT = "assets/models/siedziba"
A = "siedziba"
ALL = {}

for _k, _t, _c, _r in (("sd_mieta", "farba", (.46, .72, .66), .6), ("sd_granat", "farba", (.17, .29, .41), .65), ("sd_sosna", "drewno_jasne", (.90, .66, .38), .85),
                       ("sd_boazeria", "boazeria", (.92, .72, .52), .8), ("sd_drzwi", "farba", (.20, .43, .52), .6), ("sd_guma", "farba", (.36, .13, .10), .7), ("sd_siatka", "tkanina", (.98, .95, .88), .9), ("sd_kreda", "tynk_gladki", (.80, .84, .74), None)):
    I.MATS[_k] = (_t, _c, _r, 0)


def item(fn):
    ALL[fn.__name__] = fn
    return fn


def sign(g, w, cell, y=0.0, z=0.0, t=.026, rim="drewno_ciemne", x=0.0):
    """Tabliczka w ramie; y = dolna krawędź."""
    h = w * (CROP[3] - CROP[1]) / (CROP[2] - CROP[0])
    e = .020
    g.pad(x - w / 2 - e, x + w / 2 + e, y, y + h + 2 * e, z, z + t, rim, .010)
    g.tag(g.front(z + t, x), 0, y + e + h / 2, w, cell, .0015, CROP, A)
    return h + 2 * e


# --- ściany i podłogi (układ Siedziby) ---------------------------------------------------------------------

class Wall:
    """Okładzina ściany: ax = oś normalnej ("x"/"z"), c = położenie ściany, s = w którą stronę patrzy."""
    def __init__(self, g, ax, c, s, a0, a1, holes=()):
        self.g, self.ax, self.c, self.s, self.a0, self.a1, self.holes = g, ax, c, s, a0, a1, holes

    def P(self, a, y, d):
        return V(self.c + self.s * d, y, a) if self.ax == "x" else V(a, y, self.c + self.s * d)

    def n(self):
        return V(self.s, 0, 0) if self.ax == "x" else V(0, 0, self.s)

    def face(self, y0, y1, d, slot):
        xs = sorted({self.a0, self.a1} | {min(max(v, self.a0), self.a1) for h in self.holes for v in h[:2]})
        ys = sorted({y0, y1} | {min(max(v, y0), y1) for h in self.holes for v in h[2:]})
        for a, b in zip(xs, xs[1:]):
            for p, q in zip(ys, ys[1:]):
                m, k = (a + b) / 2, (p + q) / 2
                if b - a > 1e-4 and q - p > 1e-4 and not any(h[0] < m < h[1] and h[2] < k < h[3] for h in self.holes):
                    self.g.poly([self.P(a, p, d), self.P(b, p, d), self.P(b, q, d), self.P(a, q, d)], "@" + slot, self.n())

    def strip(self, y0, y1, d, slot, b=.006):
        cuts = sorted((h[0], h[1]) for h in self.holes if h[2] < y1 and h[3] > y0)
        a = self.a0
        for p, q in cuts + [(self.a1, self.a1)]:
            if p - a > .02:
                e = sorted((self.c, self.c + self.s * d))
                self.g.pad(*((e[0], e[1], y0, y1, a, p) if self.ax == "x" else (a, p, y0, y1, e[0], e[1])), slot, b)
            a = max(a, q)


LAZ = lambda g: [Wall(g, "z", 12.48, 1, 9.80, 13.60), Wall(g, "x", 13.60, -1, 12.48, 16.88, [(13.86, 15.70, 1.18, 2.64)]),
                 Wall(g, "z", 16.88, -1, 9.25, 13.60, [(11.58, 12.82, 2.98, 4.64)]), Wall(g, "x", 9.25, 1, 14.40, 16.88, [(15.06, 16.30, 0, 2.23)]), Wall(g, "x", 9.80, 1, 12.48, 14.40)]


@item
def lazienka_sciany(g):
    """Płytki metro do 2 m, miętowy pas i listwa, wyżej miętowa farba."""
    for w in LAZ(g):
        w.face(0, 1.94, .014, "plytki_metro"); w.face(2.04, 5.0, .006, "sciana_mieta")
        w.strip(0, .11, .030, "sd_granat"); w.strip(1.93, 2.05, .030, "sd_mieta", .012); w.strip(2.05, 2.075, .042, "bl_biala", .008)


@item
def lazienka_podloga(g):
    for x0, x1, z0, z1 in ((9.25, 13.6, 14.40, 16.88), (9.80, 13.6, 12.48, 14.40)):
        g.poly([V(x0, .006, z0), V(x1, .006, z0), V(x1, .006, z1), V(x0, .006, z1)], "@plytki_szachownica", V(0, 1, 0))
    g.turn(11.7, .006, 14.7, [(.080, 0), (.080, .004), (.066, .005), (0, .003)], "stal", 28)                        # kratka ściekowa
    for i in range(8):
        a = TAU * i / 8; g.turn(11.7 + .042 * math.cos(a), .0105, 14.7 + .042 * math.sin(a), [(.009, 0), (0, .0006)], "czarny", 10)


BIU = lambda g: [Wall(g, "z", 14.48, 1, 2.95, 8.85, [(5.68, 6.92, 0, 2.23)]), Wall(g, "x", 8.85, -1, 14.48, 20.08, [(15.06, 16.30, 0, 2.23)]),
                 Wall(g, "z", 20.08, -1, 2.95, 8.85, [(3.63, 4.57, 1.18, 2.44), (4.88, 7.12, 1.18, 2.44), (7.43, 8.37, 1.18, 2.44)]), Wall(g, "x", 2.95, 1, 14.48, 20.08, [(14.76, 16.0, 0, 2.23), (16.66, 18.30, 1.18, 2.44)])]


@item
def biuro_sciany(g):
    """Boazeria do pasa, wyżej zgaszona zieleń."""
    for w in BIU(g):
        w.face(0, 1.02, .016, "sd_boazeria"); w.face(1.08, 5.0, .006, "sd_kreda")
        w.strip(0, .12, .032, "drewno_ciemne", .010); w.strip(1.00, 1.09, .034, "drewno_ciemne", .012); w.strip(1.085, 1.11, .052, "drewno_ciemne", .010)


@item
def biuro_podloga(g):
    g.poly([V(2.95, .006, 14.48), V(8.85, .006, 14.48), V(8.85, .006, 20.08), V(2.95, .006, 20.08)], "@podloga_parkiet", V(0, 1, 0))


# --- łazienka ----------------------------------------------------------------------------------------------

@item
def kabina(g):
    """Ścianka i front kabiny z uchylonymi drzwiami (bez dołu, jak w szkole). Narożnik: x od 0 do 1,30, z od 0 do 1,50; ściana w z = 0 i x = 1,30."""
    H, L, Y = 2.05, 1.50, .16
    g.pad(-.02, .02, Y, H, .02, L, "sd_mieta", .010)
    g.pad(-.03, .16, Y, H, L - .02, L + .02, "sd_mieta", .010); g.pad(1.02, 1.29, Y, H, L - .02, L + .02, "sd_mieta", .010)
    g.pad(-.05, 1.30, H - .01, H + .045, L - .03, L + .03, "stal", .012); g.pad(-.03, .03, H - .01, H + .045, .0, L, "stal", .012)
    for x, z in ((0, .06), (0, L), (.13, L), (1.05, L)):
        g.turn(x, 0, z, [(.045, 0), (.042, .012), (.016, .018), (.016, Y + .02)], "stal", 18)
    with g.at((.16, 0, L), ry=-90):                                                   # drzwi na zawiasach, otwarte na zewnątrz
        g.pad(.005, .84, Y + .02, H - .04, -.016, .016, "sd_granat", .010)
        g.pad(.09, .75, .40, 1.05, -.024, .024, "sd_granat", .014); g.pad(.09, .75, 1.17, 1.78, -.024, .024, "sd_granat", .014)
        for y in (.40, 1.72):
            g.turn(.0, y, 0, [(.016, 0), (.018, .01), (.018, .09), (.016, .10)], "stal", 14)
        for s in (-1, 1):
            g.turn(.77, 1.05, s * .016, [(.030, 0), (.030, .010), (.013, .014), (.013, .034), (.026, .040), (.024, .060), (0, .064)], "zloto", 18, (0, 0, s))
        g.tag(Facade(g, V(.42, 1.475, .0245), V(0, 0, 1), 1, 0, 1, "@stal"), 0, 0, .44, 1, .001, CROP, A)
        for i, (x, y) in enumerate(((.20, .62), (.23, .70), (.26, .62), (.29, .70), (.32, .62))):   # ktoś liczył dni
            g.bar(x, x + .008, y - .05, y + .06, .0242, .0252, "papier", .0003)
        g.tube([(.18, .59, .0255), (.35, .74, .0255)], .003, "papier", 6)


def seat_ring(g, y, z, k, slot, r=.022):
    g.curve([(.165 * k * math.cos(a), y, z + .215 * k * math.sin(a)) for a in (TAU * i / 28 for i in range(28))], r, slot, 12, 1, True)


@item
def sedes(g):
    """Kompakt z podniesioną klapą, spłuczka z porcelitu i chromowana wajcha."""
    c = "ceramika"
    E = lambda y, z, a, b: (V(0, y, z), V(a, 0, 0), V(0, 0, b))
    g.loft([E(0, .02, .135, .215), E(.03, .02, .140, .220), E(.10, .01, .112, .185), E(.20, .03, .128, .200), E(.31, .07, .182, .250), E(.375, .08, .200, .270), E(.395, .08, .196, .266)], c, 40, True)
    g.loft([E(.3975, .08, .150, .212), E(.398, .08, .149, .210)], "bl_czarna", 36, True)
    g.loft([E(.3990, .08, .128, .180), E(.4000, .08, .126, .178)], "woda", 36, True)
    seat_ring(g, .412, .085, 1.0, "sd_sosna", .021)
    with g.at((0, .425, -.145), rx=-14):
        g.pad(-.185, .185, .0, .44, -.018, .012, "sd_sosna", .014)
    for x in (-.09, .09):
        g.turn(x, .405, -.150, [(.020, 0), (.020, .02), (.012, .028), (0, .028)], "zloto", 14)
    g.pad(-.225, .225, .40, .78, -.375, -.185, c, .040); g.pad(-.240, .240, .775, .815, -.388, -.172, c, .018)
    g.turn(-.150, .690, -.186, [(.026, 0), (.024, .010), (.012, .014), (.010, .026)], "zloto", 16, (0, 0, 1)); g.snake([V(-.150, .690, -.158), V(-.110, .686, -.152), V(-.070, .672, -.150)], [.008, .010, .013], "zloto", 12)
    g.curve([(.19, .43, -.30), (.27, .36, -.31), (.27, .24, -.33), (.27, .18, -.385)], .010, "zloto", 10); g.turn(.27, .165, -.385, [(.026, 0), (.022, .012), (.012, .016)], "zloto", 14, (0, 0, 1))
    with g.at((0, .818, -.28), ry=14):                                                # zapasowa rolka
        rolka(g, 0, 0, 0)


def rolka(g, x, y, z, up=True, k=1.0):
    r, h = .056 * k, .098 * k
    o = (0, 1, 0) if up else (1, 0, 0)
    g.turn(x if up else x - h / 2, y, z, [(.021 * k, 0), (r - .005, 0), (r, .005), (r, h - .005), (r - .005, h), (.021 * k, h), (.021 * k, 0)], "papier", 30, o)
    for s in (0, 1):
        for q in (.030, .039, .048):
            p = (x, y + (h + .0004) * s, z) if up else (x + (s - .5) * h * 1.004, y, z)
            g.ring(p, o, q * k, .0009, "karton", 26, 4)


@item
def papier_rolka(g):
    """Jedna rolka do rzucania (na stojąco), z oderwanym listkiem."""
    rolka(g, 0, 0, 0, True, 1.25)
    g.ribbon([V(0, .061, .0695), V(.045, .061, .064), V(.085, .061, .080), V(.110, .061, .105)], (0, .112, 0), .0016, "papier")


@item
def papier_uchwyt(g):
    """Uchwyt na ścianę z rolką."""
    g.pad(-.085, .085, .02, .13, 0, .014, "sd_sosna", .008)
    for s in (-1, 1):
        g.snake([V(s * .072, .085, .012), V(s * .074, .085, .055), V(s * .072, .062, .080)], [.009, .009, .010], "zloto", 12)
    g.tube([(-.072, .062, .080), (.072, .062, .080)], .007, "zloto", 10); rolka(g, 0, .062, .080, False, 1.05)
    g.ribbon([V(0, .118, .100), V(0, .070, .141), V(0, .010, .143), V(0, -.060, .138), V(0, -.075, .146)], (.100, 0, 0), .0016, "papier")


@item
def pisuar(g):
    """Pisuar na ścianę z czujnym okiem spłuczki."""
    c = "ceramika"
    R = lambda y, a, z0, z1: (V(0, y, (z0 + z1) / 2), V(a, 0, 0), V(0, 0, (z1 - z0) / 2))
    g.pad(-.185, .185, .46, 1.12, 0, .060, c, .040)
    g.loft([R(.40, .06, .0, .12), R(.44, .13, .0, .25), R(.52, .175, .0, .335), R(.60, .190, .0, .355), R(.635, .186, .0, .350)], c, 40, True)
    g.loft([R(.6365, .148, .045, .315), R(.637, .146, .046, .313)], "bl_czarna", 34, True); g.loft([R(.6380, .120, .070, .285), R(.6385, .118, .072, .283)], "woda", 34, True)
    for s in (-1, 1):
        g.snake([V(s * .172, .62, .20), V(s * .178, .78, .125), V(s * .170, .96, .080), V(s * .120, 1.09, .062)], [.022, .021, .018, .012], c, 16)
    g.tube([(0, 1.10, .035), (0, 1.36, .035)], .012, "zloto", 12); g.turn(0, 1.30, .030, [(.044, 0), (.044, .022), (.034, .032), (0, .034)], "stal", 22, (0, 0, 1)); g.turn(0, 1.30, .063, [(.016, 0), (.012, .005), (0, .006)], "bl_czerwona", 16, (0, 0, 1))
    g.turn(0, .640, .18, [(.028, 0), (.026, .014), (.0, .016)], "bl_niebieska", 16)            # kostka zapachowa
    g.curve([(0, .44, .10), (0, .34, .10), (0, .30, .06), (0, .30, .0)], .020, "stal", 14)


@item
def umywalki(g):
    """Blat z dwiema misami, mosiężne krany, szafka z koszami. Szerokość 1,9 m, głębokość 0,52."""
    W, D, H = .95, .50, .84
    g.pad(-W, W, H - .055, H, .0, D + .02, "blat_marmur", .016); g.pad(-W, W, H, H + .16, 0, .026, "blat_marmur", .010)
    for x in (-W + .05, W - .05):
        g.pad(x - .045, x + .045, .06, H - .05, .02, D - .02, "sd_sosna", .014)
    g.pad(-W + .05, W - .05, .20, .245, .03, D - .03, "sd_sosna", .012); g.pad(-W + .05, W - .05, .05, .20, .06, D - .06, "sd_granat", .012)
    for x in (-.47, .47):
        E = lambda y, a, b: (V(x, y, .275), V(a, 0, 0), V(0, 0, b))
        g.loft([E(H - .002, .10, .07), E(H + .03, .165, .125), E(H + .085, .215, .170), E(H + .120, .228, .180)], "ceramika", 40, False)
        g.loft([E(H + .120, .228, .180), E(H + .128, .220, .172), E(H + .118, .208, .160), E(H + .07, .175, .130), E(H + .035, .10, .07), E(H + .032, .0005, .0005)], "ceramika", 40, False)
        g.turn(x, H + .036, .275, [(.024, 0), (.022, .004), (0, .003)], "zloto", 18)
        g.turn(x, H, .070, [(.030, 0), (.028, .014), (.015, .022), (.014, .15)], "zloto", 18); g.curve([(x, H + .15, .070), (x, H + .245, .080), (x, H + .270, .140), (x, H + .245, .200), (x, H + .205, .210)], .0115, "zloto", 14)
        for s in (-1, 1):
            g.turn(x + s * .095, H, .070, [(.022, 0), (.020, .012), (.011, .018), (.011, .045)], "zloto", 16)
            for a in (0, math.pi / 2):
                q = V(math.cos(a + .4), 0, math.sin(a + .4)) * .030; o = V(x + s * .095, H + .052, .070); g.tube([o - q, o + q], .0060, "zloto", 8)
            g.turn(x + s * .095, H + .056, .070, [(.011, 0), (.009, .006), (0, .007)], "bl_czerwona" if s < 0 else "bl_niebieska", 12)
    g.turn(0, H, .13, [(.036, 0), (.038, .005), (.036, .105), (.016, .125), (.014, .145), (0, .145)], "sd_mieta", 24); g.snake([V(0, H + .145, .13), V(0, H + .172, .135), V(0, H + .172, .175)], [.007, .008, .006], "zloto", 12)
    g.turn(.115, H, .20, [(.030, 0), (.034, .004), (.036, .085), (.031, .088), (.029, .010), (0, .010)], "bl_roz", 22)
    for a, s_ in ((.35, "bl_niebieska"), (2.6, "bl_czerwona")):
        p = V(.115, H + .02, .20); q = p + V(.05 * math.cos(a), .150, .03 * math.sin(a)); g.tube([p, q], .0045, s_, 8); g.pad(q[0] - .008, q[0] + .008, q[1] - .004, q[1] + .024, q[2] - .006, q[2] + .010, "papier", .003)
    for x, sl in ((-.45, "tk_musztarda"), (.0, "tk_krem"), (.42, "tk_zielen")):                     # ręczniki w rulonach
        for i, (dx, dy) in enumerate(((-.085, 0), (.085, 0), (0, .135))):
            g.turn(x + dx, .245 + .074 + dy, .10, [(0, .0), (.045, .0), (.072, .015), (.076, .04), (.076, .27), (.072, .30), (.045, .31), (0, .306)], sl if i < 2 else "tk_biel", 22, (0, 0, 1))
            for r in (.022, .040, .057):
                g.ring((x + dx, .245 + .074 + dy, .412), (0, 0, 1), r, .0022, "tk_szary", 18, 4)


@item
def lustro_dlugie(g):
    """Lustro 1,8 x 0,95 m w drewnianej ramie z żarówkami i odciskami palców."""
    W, H = .90, .95
    g.pad(-W, W, 0, H, .0, .022, "drewno_ciemne", .006)
    for a, b, c, d in ((-W - .03, W + .03, -.03, .055), (-W - .03, W + .03, H - .055, H + .03), (-W - .03, -W + .055, -.03, H + .03), (W - .055, W + .03, -.03, H + .03)):
        g.pad(a, b, c, d, 0, .056, "sd_sosna", .016)
    f = g.front(.0245)
    g.poly([f.P(a, b, 0) for a, b in ((-W + .05, .05), (W - .05, .05), (W - .05, H - .05), (-W + .05, H - .05))], "@lustro", f.n)
    for i in range(7):
        x = -.72 + i * .24
        g.turn(x, H - .012, .056, [(.026, 0), (.024, .012), (.018, .018)], "zloto", 18, (0, 0, 1)); g.ball(x, H - .012, .100, .032, .032, .034, "klosz", 18, 10)
    for i, (u, v, w) in enumerate(((-.62, .22, 0), (-.585, .245, 0), (-.55, .24, 0), (.50, .70, 0))):
        F.lathe(g, f.P(u, v, .0004), f.n, [(.012, 0), (0, .0002)], "@papier", 12)
    for k, (cell, u, v, w, r) in enumerate(((2, .60, .27, .34, -4),)):
        with g.at((u, v, .026), rz=r):
            g.tag(g.front(0), 0, 0, w, cell, .001, CROP, A)
            for s in (-1, 1):
                g.bar(s * w / 2 - .03, s * w / 2 + .03, .098, .118, .0012, .0022, "tasma", .0004)


@item
def prysznic(g):
    """Brodzik w narożniku (ściany: x = 0 z lewej i z = 0 z tyłu), kolumna z deszczownicą i zasłonka w kaczki. 1,1 x 1,05 m."""
    X, Z = 1.10, 1.05
    g.pad(.0, X, 0, .13, .0, Z, "ceramika", .030); g.pad(.07, X - .07, .1295, .1305, .07, Z - .07, "plytki_szare", .0004)
    g.turn(X / 2, .1305, Z / 2, [(.045, 0), (.043, .004), (0, .003)], "zloto", 22)
    g.tube([(.30, .95, .045), (.30, 2.22, .045)], .012, "zloto", 14); g.curve([(.30, 2.22, .045), (.30, 2.32, .09), (.30, 2.33, .22), (.30, 2.28, .30)], .012, "zloto", 14)
    g.turn(.30, 2.275, .30, [(.016, .0), (.022, -.012), (.120, -.028), (.122, -.040), (0, -.042)], "zloto", 30)
    for i in range(18):
        a, r = i * 2.4, .024 * math.sqrt(i + .5); g.turn(.30 + r * math.cos(a), 2.2335, .30 + r * math.sin(a), [(.0045, 0), (0, -.003)], "czarny", 6)
    g.pad(.16, .44, .99, 1.055, .02, .085, "zloto", .022)
    for s in (-1, 1):
        g.turn(.30 + s * .14, 1.022, .052, [(.030, 0), (.034, .012), (.030, .040), (0, .044)], "bl_czerwona" if s < 0 else "bl_niebieska", 20, (s, 0, 0))
    for y, w, sl in ((1.30, .30, "stal"),):                                                      # półka z kosmetykami
        g.pad(.60, .92, y, y + .016, .01, .13, sl, .006); g.tube([(.60, y + .055, .13), (.92, y + .055, .13)], .005, "stal", 8)
        for x, h, r, s2 in ((.66, .17, .030, "sd_mieta"), (.74, .12, .034, "bl_roz"), (.83, .20, .026, "bl_zolta" if "bl_zolta" in I.MATS else "zolty")):
            g.turn(x, y + .016, .07, [(r, 0), (r + .003, .006), (r, h * .78), (r * .45, h * .86), (r * .45, h), (0, h)], s2, 20)
    rail = [V(X + .0, 2.02, .10), V(X + .0, 2.02, Z - .22), V(X - .22, 2.02, Z), V(.0, 2.02, Z)]
    g.curve(rail, .013, "zloto", 12); g.turn(0, 2.02, Z, [(.034, 0), (.030, .010), (.014, .016)], "zloto", 16, (1, 0, 0))
    n = 46                                                                                        # zasłonka zsunięta na prawą część

    def P(u, v):
        t = u * .62
        a = t * 14 * TAU / 2
        k = .035 * math.sin(a) * (1 + .5 * v)
        z = .12 + t * (Z - .34) / .62 * .98
        return (X + k + .012 * math.sin(v * 7 + u * 5), 1.985 - v * 1.80, z)
    cloth(g, P, n, 18, "tk_biel", .006)
    for i in range(8):
        p = P((i + .5) / 8, 0); g.ring((X, 2.012, p[2]), (0, 0, 1), .024, .0035, "stal", 16, 6)
    for i, (u, v) in enumerate(((.12, .22), (.45, .30), (.80, .24), (.28, .52), (.63, .56), (.10, .80), (.48, .82), (.86, .78))):   # kaczki na zasłonce
        p = V(*P(u, v)); s = 1 if i % 2 else -1
        for m in (1, -1):
            o = p + V(m * .010, 0, 0); g.ball(o[0], o[1], o[2], .004, .036, .052, "zolty", 14, 7); g.ball(o[0], o[1] + .044, o[2] + s * .036, .005, .026, .026, "zolty", 12, 7); g.ball(o[0] + m * .002, o[1] + .040, o[2] + s * .068, .004, .008, .016, "pomarancz", 8, 5); g.ball(o[0] + m * .004, o[1] + .050, o[2] + s * .042, .003, .005, .005, "czarny", 6, 4)


@item
def suszarka(g):
    """Suszarka do rąk z rekinem: dmucha paszczą."""
    g.pad(-.15, .15, 0, .30, 0, .17, "bl_biala", .050)
    f = g.front(.171)
    g.turn(0, .165, .165, [(.080, 0), (.084, .010), (.070, .016), (0, .014)], "stal", 30, (0, 0, 1)); g.ball(0, .165, .183, .034, .034, .016, "bl_czerwona", 18, 9)
    g.pad(-.075, .075, -.030, .015, .045, .135, "czarny", .014)
    for i in range(6):                                                                 # zęby wycięte z papieru
        u = -.09 + i * .036; g.poly([f.P(u - .016, .052, .001), f.P(u, .018, .001), f.P(u + .016, .052, .001)], "@papier", f.n)
    for s in (-1, 1):
        F.lathe(g, f.P(s * .075, .255, 0), f.n, [(.022, 0), (.020, .004), (0, .005)], "@papier", 16); F.lathe(g, f.P(s * .070, .252, .005), f.n, [(.010, 0), (0, .002)], "@czarny", 12)
    g.curve([(.10, .30, .08), (.10, .44, .05), (.10, .60, .02)], .007, "czarny", 8)


@item
def przepychacz(g):
    """Przepychacz: gumowa bania i trzonek po dziadku."""
    g.turn(0, 0, 0, [(.078, .0), (.084, .006), (.080, .016), (.068, .040), (.066, .058), (.050, .084), (.026, .098), (.022, .125), (.016, .132)], "sd_guma", 32); g.turn(0, .002, 0, [(.076, 0), (.05, .03), (0, .04)], "czarny", 26)
    g.snake([V(0, .10, 0), V(.002, .30, 0), V(-.002, .50, 0), V(0, .58, 0)], [.014, .0125, .0125, .015], "sd_sosna", 14); g.ball(0, .585, 0, .017, .014, .017, "sd_sosna", 14, 8)
    tape(g, 0, .36, 0, .06, .015)


@item
def mop_wiadro(g):
    """Wiadro z wyżymaczką i mopem opartym o krawędź."""
    g.loft([(V(0, .05, 0), V(.150, 0, 0), V(0, 0, .115)), (V(0, .30, 0), V(.200, 0, 0), V(0, 0, .150)), (V(0, .315, 0), V(.212, 0, 0), V(0, 0, .162)), (V(0, .325, 0), V(.206, 0, 0), V(0, 0, .156)), (V(0, .30, 0), V(.188, 0, 0), V(0, 0, .138)), (V(0, .245, 0), V(.180, 0, 0), V(0, 0, .130))], "bl_niebieska", 36, False)
    g.loft([(V(0, .245, 0), V(.180, 0, 0), V(0, 0, .130)), (V(0, .246, 0), V(.001, 0, 0), V(0, 0, .001))], "woda", 30, False); g.loft([(V(0, .048, 0), V(.148, 0, 0), V(0, 0, .113)), (V(0, .05, 0), V(.150, 0, 0), V(0, 0, .115))], "bl_niebieska", 30, True)
    for x in (-.11, .11):
        for z in (-.08, .08):
            g.wheel(x, .026, z, .026, .020, "stal", "guma", (1, 0, .3))
    g.pad(.03, .20, .30, .42, -.11, .11, "zolty", .020); g.pad(.055, .175, .405, .425, -.085, .085, "czarny", .006)
    g.curve([(-.20, .30, 0), (-.27, .40, 0), (-.20, .50, 0)], .007, "stal", 8)
    g.snake([V(-.06, .22, .02), V(-.13, .90, -.05), V(-.18, 1.42, -.10)], [.013, .012, .013], "sd_sosna", 12); g.ball(-.182, 1.43, -.101, .016, .016, .016, "bl_czerwona", 12, 7)
    r = random.Random(3)
    for i in range(26):
        a = TAU * i / 26; q = r.uniform(.055, .115); g.snake([V(-.06, .30, .02), V(-.06 + q * .7 * math.cos(a), .285, .02 + q * .7 * math.sin(a)), V(-.06 + q * math.cos(a), .235, .02 + q * math.sin(a) * .9)], [.010, .010, .008], "sd_siatka", 8)


@item
def wieszak_reczniki(g):
    """Deska z haczykami i ręcznikami ekipy."""
    g.pad(-.52, .52, 0, .13, 0, .026, "sd_sosna", .010)
    for i, (x, sl, st, L) in enumerate(((-.36, "tk_bordo", "tk_krem", .62), (0, "tk_granat", "tk_musztarda", .74), (.36, "tk_musztarda", "tk_bordo", .55))):
        g.snake([V(x, .075, .022), V(x, .070, .075), V(x, .100, .095)], [.009, .009, .010], "zloto", 12); g.ball(x, .106, .096, .013, .013, .013, "zloto", 12, 7)

        def P(u, v, w=.115, x=x, L=L, i=i):
            a = 2 * u - 1
            sp = w * (.12 + .88 * min(1, v * 2.4) ** .7)
            return (x + a * sp + .008 * math.sin(v * 9 + i), .092 - v * L - .03 * abs(a) * (1 - v), .060 + .020 * math.cos(a * 9) * (1 - .4 * v) + .012 * math.sin(v * 4))
        cloth(g, P, 24, 18, sl, .012)
        for v0 in (.80, .90):
            for j in range(24):
                q = [V(*P(j / 24, v0)), V(*P((j + 1) / 24, v0)), V(*P((j + 1) / 24, v0 + .035)), V(*P(j / 24, v0 + .035))]
                g.poly([p + V(0, 0, .0075) for p in q], "@" + st, V(0, 0, 1))


@item
def dywanik(g):
    """Dywanik łazienkowy w kształcie stopy."""
    c = [(0, .0, .16, .23), (0, -.02, .15, .20)]
    g.loft([(V(0, 0, 0), V(.155, 0, 0), V(0, 0, .235)), (V(0, .020, 0), V(.165, 0, 0), V(0, 0, .245)), (V(0, .030, 0), V(.150, 0, 0), V(0, 0, .230))], "tk_pudr", 40, True)
    for x, z, r in ((-.135, -.255, .058), (-.045, -.300, .046), (.030, -.300, .040), (.095, -.275, .036), (.148, -.235, .032)):
        g.turn(x, 0, z, [(r * .94, 0), (r, .012), (r * .88, .030), (0, .032)], "tk_pudr", 24)


# --- biuro -------------------------------------------------------------------------------------------------

@item
def tablica_trasy(g):
    """Korkowa tablica 2,2 x 1,15 m: plan miasta, karteczki i czerwona nitka."""
    W, H = 1.10, 1.15
    g.pad(-W, W, 0, H, 0, .024, "karton", .004)
    for a, b, c, d in ((-W - .035, W + .035, -.035, .035), (-W - .035, W + .035, H - .035, H + .035), (-W - .035, -W + .035, -.035, H + .035), (W - .035, W + .035, -.035, H + .035)):
        g.pad(a, b, c, d, 0, .052, "drewno_ciemne", .014)
    f = g.front(.0245)
    g.tag(f, -.36, .60, 1.26, 5, .002, CROP, A)
    g.tag(f, .70, .84, .60, 14, .002, CROP, A)
    r = random.Random(9)
    pins = [(-.93, .98), (.21, .98), (.21, .22), (.45, 1.01), (.95, 1.01)]
    for i, (u, v, sl) in enumerate(((.47, .42, "zolty"), (.62, .47, "bl_roz"), (.79, .42, "bl_mieta"), (.94, .46, "zolty"), (.55, .22, "bl_mieta"), (.72, .20, "zolty"), (.90, .22, "pomarancz"))):
        with g.at((u, v, .0255), rz=r.uniform(-9, 9)):
            g.poly([V(-.066, -.066, .001), V(.066, -.066, .010), V(.066, .066, .001), V(-.066, .066, .001)], "@" + sl, V(0, 0, 1))
            for k in range(r.randint(2, 4)):
                g.bar(-.045, .045 - r.uniform(0, .05), .028 - k * .024, .032 - k * .024, .0045, .0055, "czarny", .0003)
        pins.append((u, v + .052))
    for i, (u, v) in enumerate(pins):
        s = ("bl_czerwona", "bl_niebieska", "zolty")[i % 3]
        g.turn(*f.P(u, v, .0), [(.004, 0), (.004, .010), (.013, .014), (.011, .024), (.015, .030), (0, .034)], s, 12, (0, 0, 1))
    q = [(-.83, .34), (-.40, .64), (.10, .52), (.47, .47), (.72, .25)]
    for a, b in zip(q, q[1:]):
        A_, B_ = V(*f.P(*a, .022)), V(*f.P(*b, .022)); g.curve([A_, (A_ + B_) / 2 - V(0, .018, -.004), B_], .0022, "bl_czerwona", 6)
    for a in q:
        g.turn(*f.P(*a, 0), [(.004, 0), (.004, .012), (.014, .016), (.012, .028), (0, .032)], "bl_czerwona", 12, (0, 0, 1))
    g.pad(.30, 1.02, .035, .055, .020, .075, "stal", .005)                                              # półka na flamastry
    for i, s in enumerate(("bl_czerwona", "bl_niebieska", "czarny")):
        g.turn(.42 + i * .17, .066, .052, [(.0, 0), (.010, 0), (.011, .10), (.008, .102), (.008, .130), (0, .130)], s, 14, (1, 0, .1 * (i - 1)))


@item
def szafka_segregatory(g):
    """Niski regał z segregatorami, na wierzchu puchary. 1,5 x 0,95 m."""
    W, D, H = .75, .36, .92
    for x in (-W, 0, W):
        g.pad(x - .020, x + .020, .05, H, 0, D, "drewno_ciemne", .010)
    for y in (.07, .48, H):
        g.pad(-W - .03, W + .03, y - .024, y + .020, -.0, D + .02, "drewno_ciemne" if y < H else "sd_sosna", .012)
    g.pad(-W, W, .05, H, 0, .016, "drewno_ciemne", .004); g.pad(-W + .02, W - .02, 0, .06, .03, D - .03, "czarny", .008)
    r = random.Random(12)
    cols = ("bl_czerwona", "sd_granat", "sd_mieta", "zolty", "bl_czarna", "pomarancz")
    for y in (.092, .502):
        for x0 in (-W + .03, .03):
            x = x0
            while x < x0 + W - .12:
                w = r.uniform(.055, .078); h = r.uniform(.30, .335); s = r.choice(cols); lean = r.random() < .12
                with g.at((x + (.02 if lean else 0), y, 0), rz=-7 if lean else 0):
                    g.pad(0, w - .005, 0, h, .06, D - .03, s, .008)
                    ff = Facade(g, V(w / 2, 0, D - .0295), V(0, 0, 1), 1, 0, 1, "@stal")
                    ff.box(-w * .32, w * .32, h * .56, h * .84, 0, .0014, "@papier", "d"); F.lathe(g, ff.P(0, h * .20, 0), ff.n, [(.013, 0), (.011, .003), (.007, .001), (0, .001)], "@stal", 14)
                    for k in range(2):
                        ff.box(-w * .22, w * .22, h * (.65 + k * .08), h * (.67 + k * .08), .0014, .002, "@czarny", "d")
                x += w + (.03 if lean else 0)
    y = H + .02
    for x, k in ((-.52, 1.0), (-.22, .72)):
        g.turn(x, y, .19, [(.062 * k, 0), (.064 * k, .012 * k), (.050 * k, .040 * k), (.016 * k, .055 * k), (.014 * k, .10 * k), (.030 * k, .13 * k), (.078 * k, .19 * k), (.092 * k, .27 * k), (.084 * k, .275 * k), (.068 * k, .20 * k), (0, .15 * k)], "zloto", 30)
        for s in (-1, 1):
            g.curve([(x + s * .086 * k, y + .25 * k, .19), (x + s * .140 * k, y + .24 * k, .19), (x + s * .130 * k, y + .17 * k, .19), (x + s * .070 * k, y + .165 * k, .19)], .009 * k, "zloto", 10)
        g.pad(x - .03 * k, x + .03 * k, y + .006, y + .030 * k, .19 + .052 * k, .19 + .060 * k, "papier", .002)
    g.pad(.18, .46, y, y + .040, .10, .30, "bl_czerwona", .010); g.pad(.20, .45, y + .040, y + .075, .11, .29, "sd_granat", .010); g.pad(.19, .43, y + .075, y + .105, .10, .28, "zolty", .010)


@item
def biurko_dodatki(g):
    """Drobiazgi na blat: kuweta z fakturami i kubek z długopisami (jeden węzeł, środek na blacie)."""
    for i in range(3):
        y = i * .075
        g.pad(-.13, .13, y, y + .008, -.10, .10, "sd_granat", .003); g.pad(-.13, -.122, y, y + .050, -.10, .10, "sd_granat", .003); g.pad(.122, .13, y, y + .050, -.10, .10, "sd_granat", .003)
        g.bar(-.112, .108, y + .009, y + .028 - .006 * i, -.09, .096, "papier", .002)
    r = random.Random(2)
    for i in range(5):
        with g.at((r.uniform(-.02, .02), .178 + i * .0022, r.uniform(-.02, .02)), ry=r.uniform(-14, 14)):
            g.bar(-.10, .10, 0, .0016, -.075, .075, "papier", .0004)


@item
def lawka_gosci(g):
    """Ławka dla klientów z dworca: stalowe nogi, sosnowe listwy."""
    for x in (-.62, .62):
        g.pad(x - .025, x + .025, 0, .42, -.18, -.13, "sd_granat", .010); g.pad(x - .025, x + .025, 0, .42, .13, .18, "sd_granat", .010); g.pad(x - .025, x + .025, .38, .43, -.20, .20, "sd_granat", .010)
    for i in range(4):
        z = -.18 + i * .098; g.pad(-.80, .80, .43, .468, z, z + .086, "sd_sosna", .012)


for _n, _w, _c, _rim in (("tab_lazienka", .52, 0, "sd_granat"), ("tab_prysznic", .42, 3, "sd_sosna"), ("tab_biuro", .62, 4, "sd_sosna"), ("tab_miesiaca", .56, 6, "zloto"), ("tab_dyplom", .46, 7, "drewno_ciemne"),
                         ("tab_wypadek", .80, 8, "sd_granat"), ("tab_kluczyki", .50, 9, "sd_sosna"), ("tab_warsztat", .90, 11, "czarny"), ("tab_kask", .62, 13, "czarny"), ("tab_papier", .34, 15, "sd_sosna")):
    def _f(g, w=_w, c=_c, rim=_rim):
        sign(g, w, c, 0, 0, .026, rim)
        if c == 9:                                                                      # haczyki i jeden smutny breloczek
            for i in range(5):
                x = -.20 + i * .10; g.snake([V(x, .035, .024), V(x, .030, .052), V(x, .048, .062)], [.005, .005, .006], "zloto", 10)
            g.ring((.10, .010, .054), (0, .2, 1), .016, .002, "stal", 16, 5); g.ball(.10, -.030, .054, .020, .024, .010, "bl_czerwona", 14, 8)
    _f.__name__ = _n
    item(_f)


# --- garaż -------------------------------------------------------------------------------------------------

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures"))
from firma import BOX                                                                    # pola arkusza "firma"


def poster(g, f, u, v, w, name, d=.002):
    """Obraz z arkusza firma.png; (u, v) = środek, w = szerokość."""
    x, y, a, b = BOX[name]
    h = w * b / a
    P = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    T = [(x, y + b), (x + a, y + b), (x + a, y), (x, y)]
    g.poly([f.P(u + p, v + q, d) for p, q in P], "@firma", f.n, uv2=[(p / 4096, q / 4096) for p, q in T])
    return h


def bulbs(g, W, H, z, n, m, slot="klosz", r=.040):
    """Żarówki dookoła szyldu (szer. 2W, wys. H, dół w zerze)."""
    q = [(-W + 2 * W * i / (n - 1), y) for i in range(n) for y in (0, H)] + [(x, H * i / m) for i in range(1, m) for x in (-W, W)]
    for x, y in q:
        g.turn(x, y, z, [(r * .85, 0), (r * .8, r * .35), (r * .55, r * .5)], "zloto", 14, (0, 0, 1)); g.ball(x, y, z + r * 1.25, r, r, r * 1.05, slot, 14, 8)


def big_sign(g, w, name, n, m):
    """Szyld: stalowe wsporniki, granatowa skrzynia w drewnianej ramie, żarówki."""
    H = w * BOX[name][3] / BOX[name][2]
    for i in range(3):
        x = (i - 1) * w * .36; g.pad(x - .05, x + .05, -.06, H + .06, 0, .10, "stal", .012)
    g.pad(-w / 2 - .02, w / 2 + .02, -.02, H + .02, .08, .20, "sd_granat", .020)
    for a, b, c, d in ((-w / 2 - .11, w / 2 + .11, -.11, .015), (-w / 2 - .11, w / 2 + .11, H - .015, H + .11), (-w / 2 - .11, -w / 2 + .015, -.11, H + .11), (w / 2 - .015, w / 2 + .11, -.11, H + .11)):
        g.pad(a, b, c, d, .07, .255, "drewno_ciemne", .028)
    poster(g, g.front(.201), 0, H / 2, w, name)
    with g.at((0, -.05, 0)):
        bulbs(g, w / 2 + .05, H + .10, .255, n, m)


@item
def szyld_front(g):
    """Główny szyld firmy nad bramą: 5,2 x 1,93 m."""
    big_sign(g, 5.2, "front", 17, 6)


@item
def szyld_dach(g):
    """Tablica na dachu: 6,2 x 1,86 m, z lampami od góry."""
    big_sign(g, 6.2, "dach", 21, 6)
    H = 6.2 * .3
    for x in (-2.2, 0, 2.2):
        g.curve([(x, H + .08, .12), (x, H + .34, .20), (x, H + .40, .50), (x, H + .34, .66)], .020, "czarny", 12)
        g.turn(x, H + .35, .66, [(.03, 0), (.045, -.03), (.15, -.12), (.155, -.135), (.14, -.128), (.03, -.04)], "bl_czerwona", 26); g.ball(x, H + .24, .66, .045, .05, .045, "klosz", 14, 8)


@item
def szyld_tabliczka(g):
    """Tabliczka przy bramie: 2,4 x 1,4 m."""
    big_sign(g, 2.3, "tabliczka", 9, 5)


@item
def szyld_firmy(g):
    """Ten sam szyld do garażu: 3,2 x 1,2 m."""
    big_sign(g, 3.2, "front", 13, 5)


# --- sufity (układ Siedziby) -------------------------------------------------------------------------------

def beams(g, x0, x1, z0, z1, y, n, slot, w=.11, h=.20, along="x"):
    """Belki z zastrzałami przy ścianach."""
    for i in range(n):
        t = (i + .5) / n
        if along == "x":
            z = z0 + (z1 - z0) * t; g.pad(x0, x1, y - h, y, z - w, z + w, slot, .018)
            for x, s in ((x0, 1), (x1, -1)):
                g.loft([(V(x + s * .06, y - h - .62, z), V(0, .055, 0), V(0, 0, .06)), (V(x + s * .52, y - h + .02, z), V(.055, 0, 0), V(0, 0, .06))], slot, 4, True)
                g.pad(*sorted((x, x + s * .10)), y - h - .80, y - h, z - w * .8, z + w * .8, slot, .014)
        else:
            x = x0 + (x1 - x0) * t; g.pad(x - w, x + w, y - h, y, z0, z1, slot, .018)


@item
def biuro_sufit(g):
    """Deski, pięć belek w poprzek i jedna wzdłuż, na niej zwinięte plany i zapomniana walizka."""
    y = 5.0
    n = 16
    for i in range(n):
        x = 2.95 + 5.9 * i / n; g.pad(x + .006, x + 5.9 / n - .006, y - .035, y - .004, 14.48, 20.08, "sd_boazeria" if i % 3 else "sd_sosna", .006)
    beams(g, 2.95, 8.85, 14.48, 20.08, y - .03, 4, "drewno_ciemne")
    g.pad(5.80, 6.02, y - .42, y - .23, 14.48, 20.08, "drewno_ciemne", .018)
    for k, (z, r, s) in enumerate(((19.1, .05, "papier"), (19.22, .045, "papier"), (19.16, .04, "sd_mieta"))):
        g.turn(3.6, y - .23 + r + (.08 if k == 2 else 0), z, [(0, 0), (r, 0), (r, 1.1), (0, 1.1)], s, 18, (1, 0, .06 * (k - 1)))


@item
def lazienka_sufit(g):
    """Białe belki, ocynkowany przewód wentylacyjny z kratkami i rury z kapiącym kolankiem."""
    y = 5.0
    beams(g, 9.80, 13.60, 12.48, 16.88, y, 3, "bl_biala", .09, .17)
    g.pad(9.25, 9.80, y - .17, y, 14.42, 16.88, "bl_biala", .014)
    c, r = 4.42, .19
    g.turn(9.30, c, 15.95, [(r, 0), (r, 4.30)], "stal", 28, (1, 0, 0))
    for i in range(8):
        g.ring((9.45 + i * .56, c, 15.95), (1, 0, 0), r + .004, .012, "stal", 28, 6)
    for x in (10.6, 12.3):
        g.pad(x - .21, x + .21, c - r - .06, c - r + .05, 15.80, 16.10, "bl_biala", .014)
        for i in range(5):
            g.pad(x - .17, x + .17, c - r - .066, c - r - .058, 15.835 + i * .052, 15.86 + i * .052, "czarny", .002)
    for x in (9.9, 11.5, 13.1):
        g.tube([(x, c + r - .01, 15.95), (x, y, 15.95)], .010, "stal", 8)
    for z, s, h in ((13.0, "bl_czerwona", 4.30), (13.16, "bl_niebieska", 4.30)):
        g.curve([(9.80, h, z), (11.4, h, z), (12.9, h, z), (13.30, h, z), (13.42, h - .12, z), (13.42, h - .5, z), (13.42, 3.2, z), (13.42, 2.6, z)], .026, s, 12, 3)
        for x in (10.3, 11.5, 12.6):
            g.tube([(x, h, z), (x, y - .1, z)], .008, "stal", 6)
    with g.at((11.9, 4.30, 13.0)):                                                              # zawór owinięty taśmą
        tape(g, .45, 0, 0, .12, .034, (1, 0, 0)); g.turn(0, .02, 0, [(.02, 0), (.02, .07)], "zloto", 12); g.ring((0, .10, 0), (0, 1, 0), .065, .011, "bl_czerwona", 22, 8); g.tube([(-.065, .10, 0), (.065, .10, 0)], .006, "bl_czerwona", 6); g.tube([(0, .10, -.065), (0, .10, .065)], .006, "bl_czerwona", 6)


@item
def warsztat_sufit(g):
    """Pod antresolą: stalowe dwuteowniki, korytko z kablami, przewód wentylacyjny i czerwona rura."""
    Y = 3.70
    for z in (6.2, 8.4, 12.2):
        g.pad(5.10, 9.40, Y - .035, Y, z - .10, z + .10, "sd_granat", .006); g.pad(5.10, 9.40, Y - .20, Y - .165, z - .10, z + .10, "sd_granat", .006); g.pad(5.10, 9.40, Y - .17, Y - .03, z - .018, z + .018, "sd_granat", .004)
        for x in (5.5, 9.0):
            for q in (-.06, .06):
                g.turn(x, Y - .20, z + q, [(.016, 0), (.014, -.010), (0, -.011)], "stal", 10)
    x, c, r = 8.95, 3.30, .15
    g.turn(x, c, 4.72, [(r, 0), (r, 9.30)], "stal", 26, (0, 0, 1))
    for i in range(12):
        g.ring((x, c, 5.1 + i * .76), (0, 0, 1), r + .003, .010, "stal", 26, 6)
    for z in (6.9, 10.4, 13.0):
        g.pad(x - .16, x - .13, c - .13, c + .13, z - .22, z + .22, "bl_biala", .008)
        for i in range(5):
            g.pad(x - .168, x - .158, c - .10 + i * .045, c - .075 + i * .045, z - .18, z + .18, "czarny", .002)
    for q in (0, .20):                                                                      # korytko kablowe
        g.pad(5.62 + q - .008, 5.62 + q + .008, 3.36, 3.42, 4.72, 14.04, "stal", .003)
    for i in range(24):
        g.pad(5.62, 5.82, 3.36, 3.372, 4.9 + i * .39, 4.93 + i * .39, "stal", .002)
    for k, s in enumerate(("czarny", "pomarancz", "czarny", "bl_niebieska")):
        g.curve([(5.655 + k * .043 + .008 * math.sin(i * 1.7 + k), 3.385 + .006 * (i % 2), 4.72 + i * 1.035) for i in range(10)], .012, s, 8, 3)
    for z in (6.2, 8.4, 12.2):
        g.tube([(5.62, 3.40, z), (5.62, Y - .2, z)], .006, "stal", 6); g.tube([(5.82, 3.40, z), (5.82, Y - .2, z)], .006, "stal", 6)
    g.curve([(6.35, 3.44, 4.72), (6.35, 3.44, 8.0), (6.35, 3.44, 11.0), (6.35, 3.44, 14.04)], .026, "bl_czerwona", 12, 2)
    for z in (6.6, 10.0, 13.2):
        g.turn(6.35, 3.41, z, [(.020, 0), (.020, -.05), (.05, -.06), (.05, -.066), (0, -.066)], "zloto", 14)


@item
def sklep_sufit(g):
    """Sklep: drewniane belki z hakami, a na nich stara lina i sanki."""
    y = 6.0
    beams(g, 9.80, 13.60, 5.48, 12.08, y, 4, "drewno_ciemne")
    g.pad(11.60, 11.80, y - .40, y - .20, 5.48, 12.08, "drewno_ciemne", .018)
    for i in range(4):
        g.ring((12.6, y - .62, 7.13 + i * .05), (0, 0, 1), .22 - .01 * i, .022, "tk_krem", 30, 8)
    with g.at((10.75, y - .36, 8.78), rz=0):                                                  # sanki zawieszone pod belką
        for q in (-.17, .17):
            g.curve([(-.55, -.42, q), (.30, -.42, q), (.52, -.36, q), (.60, -.22, q), (.50, -.12, q)], .014, "bl_czerwona", 10)
            for x in (-.40, .05, .40):
                g.tube([(x, -.42, q), (x, -.24, q)], .010, "bl_czerwona", 8)
        for i in range(5):
            z = -.19 + i * .078; g.pad(-.55, .45, -.24, -.215, z, z + .066, "sd_sosna", .006)
        for x in (-.4, .35):
            g.tube([(x, -.22, 0), (x, .02, 0)], .007, "tk_krem", 6)


@item
def pietro_sufit(g):
    """Piętro ekipy: jętki pod dachem, na jednej zapomniana opona, na drugiej skarpeta."""
    y = 8.35
    for z in (5.6, 7.9, 10.6, 13.0):
        g.pad(5.10, 9.40, y - .19, y, z - .10, z + .10, "drewno_ciemne", .018)
        for x, s in ((5.10, 1), (9.40, -1)):
            g.pad(*sorted((x, x + s * .10)), y - .85, y - .17, z - .085, z + .085, "drewno_ciemne", .014)
            g.loft([(V(x + s * .06, y - .72, z), V(0, .055, 0), V(0, 0, .06)), (V(x + s * .52, y - .17, z), V(.055, 0, 0), V(0, 0, .06))], "drewno_ciemne", 4, True)
    with g.at((8.55, y - .19 - .34, 10.6), rx=90):
        opona(g)
    g.loft([(V(6.6, y - .01, 7.78), V(.045, 0, 0), V(0, 0, .012)), (V(6.6, y - .22, 7.77), V(.048, 0, 0), V(0, 0, .015)), (V(6.62, y - .30, 7.77), V(.055, 0, 0), V(0, 0, .020)), (V(6.72, y - .335, 7.77), V(.02, -.03, 0), V(0, 0, .018))], "tk_bordo", 18, True)


@item
def wentylator(g):
    """Skrzydła wentylatora (kręcą się wokół osi Y), środek w zerze."""
    g.turn(0, -.05, 0, [(0, 0), (.075, .0), (.10, .02), (.10, .085), (.08, .11), (0, .11)], "zloto", 28)
    for i in range(5):
        with g.at((0, 0, 0), ry=72 * i, rx=0):
            g.pad(.08, .24, -.004, .010, -.022, .022, "zloto", .005)
            with g.at((.20, .004, 0), rx=11):
                g.pad(0, .66, -.007, .007, -.072, .072, "drewno_jasne", .006); g.pad(.56, .665, -.0085, .0085, -.074, .074, "sd_mieta", .006)


@item
def wentylator_trzon(g):
    """Nieruchoma część: rozeta i rurka 0,8 m; góra w y = 0,95."""
    g.turn(0, .87, 0, [(.02, 0), (.055, .02), (.075, .06), (.078, .08), (0, .08)], "zloto", 24); g.tube([(0, .05, 0), (0, .90, 0)], .012, "zloto", 12)
    g.turn(0, -.175, 0, [(0, 0), (.055, .012), (.085, .05), (.09, .09), (.07, .115), (0, .12)], "klosz", 26)
    for s in (-1, 1):
        g.tube([(s * .05, -.07, 0), (s * .06, -.34, 0)], .0025, "zloto", 6); g.ball(s * .06, -.355, 0, .011, .014, .011, "bl_czerwona", 10, 6)


@item
def kanapa_na_haku(g):
    """Kanapa firmowa na łańcuchach z suwnicy: spód w zerze, hak w y = 2,6."""
    from staff import ALL as M
    M["kanapa_weteran"](g)
    P = V(0, 2.42, 0)
    for x in (-.86, .86):
        for z in (-.36, .36):
            a = V(x, .30, z)
            n = 22
            for i in range(n):
                p = a + (P - a) * ((i + .5) / n); d = F.unit(P - a); s = F.unit(np.cross(d, V(0, 0, 1))) if i % 2 else F.unit(np.cross(d, V(1, 0, 0)))
                g.curve([p + d * .050 * math.cos(t) + s * .020 * math.sin(t) for t in (TAU * k / 8 for k in range(8))], .0065, "stal", 6, 1, True)
        g.pad(x - .06, x + .06, -.012, .010, -.44, .44, "tasma", .004)                              # pasy pod spodem
    g.snake([P + V(0, .16, 0), P + V(0, .06, 0), P + V(.075, -.01, 0), P + V(.06, -.09, 0), P + V(0, -.115, 0), P + V(-.06, -.08, 0)], [.026, .028, .030, .030, .024, .012], "bl_czerwona", 16)
    g.turn(0, 2.56, 0, [(.0, 0), (.075, .01), (.085, .04), (.085, .16), (.06, .19), (0, .19)], "zolty", 24)


# --- więcej życia ------------------------------------------------------------------------------------------

@item
def polka_lazienka(g):
    """Półka z kosmetykami, kaktusem i radiem na baterie. 1,1 m; wierzch deski w y = 0."""
    g.pad(-.55, .55, -.034, 0, 0, .20, "sd_sosna", .012)
    for x in (-.40, .40):
        g.curve([(x, -.24, .010), (x, -.20, .08), (x, -.10, .15), (x, -.034, .165)], .010, "zloto", 10); g.pad(x - .016, x + .016, -.25, -.03, 0, .014, "zloto", .004)
    r = random.Random(4)
    x = -.48
    for h, w, s in ((.19, .032, "bl_roz"), (.13, .040, "sd_mieta"), (.22, .028, "zolty"), (.16, .034, "bl_niebieska"), (.11, .044, "bl_biala"), (.20, .030, "pomarancz")):
        z = .10 + r.uniform(-.02, .02); g.turn(x + w, 0, z, [(w, 0), (w + .003, .006), (w, h * .74), (w * .45, h * .84), (w * .45, h), (0, h)], s, 20); g.pad(x + w - .014, x + w + .014, h * .25, h * .52, z + w - .003, z + w + .002, "papier", .002); x += 2 * w + .018
    g.turn(.20, 0, .10, [(.045, 0), (.060, .08), (.063, .085), (.055, .088), (0, .080)], "sd_guma", 22); g.ball(.20, .15, .10, .042, .080, .042, "tk_zielen", 18, 11); g.ball(.245, .165, .10, .020, .036, .020, "tk_zielen", 12, 7); g.ball(.20, .235, .10, .018, .012, .018, "bl_roz", 12, 6)
    for i in range(26):
        a, y = i * 2.4, .09 + .13 * (i / 26); e = V(math.cos(a), .1, math.sin(a)); p = V(.20, y, .10) + e * .041 * math.sqrt(max(.1, 1 - ((y - .15) / .085) ** 2)); g.tube([p, p + e * .016], .0011, "papier", 4)
    g.pad(.32, .52, 0, .13, .05, .14, "bl_czerwona", .022); f = g.front(.1405, .42)
    F.lathe(g, f.P(-.045, .065, 0), f.n, [(.042, 0), (.042, .004), (0, .003)], "@bl_czarna", 22); f.box(.012, .085, .075, .105, 0, .002, "@papier", "d"); F.lathe(g, f.P(.05, .038, 0), f.n, [(.016, 0), (.014, .010), (0, .011)], "@zloto", 16); g.tube([(.34, .12, .07), (.24, .40, .04)], .003, "stal", 6)


@item
def sznur_skarpet(g):
    """Linka z praniem pod sufitem łazienki: skarpety, gacie w serca i jeden mokry list miłosny. 3,6 m, z = 0."""
    L = 1.80
    Y = lambda x: .16 * (x / L) ** 2
    g.curve([(x, Y(x), 0) for x in (-L, -1.2, -.6, 0, .6, 1.2, L)], .0045, "tk_krem", 6)

    def peg(x):
        g.pad(x - .007, x + .007, Y(x) - .035, Y(x) + .025, -.010, .010, "sd_sosna", .003)
    for i, (x, sl, tip) in enumerate(((-1.5, "tk_bordo", "tk_krem"), (-1.28, "tk_granat", "tk_musztarda"), (-.72, "tk_musztarda", "tk_bordo"), (.62, "tk_zielen", "tk_krem"), (.86, "tk_bordo", "tk_krem"), (1.42, "tk_krem", "tk_granat"))):
        y = Y(x) - .01; peg(x)
        g.loft([(V(x, y, 0), V(.048, 0, 0), V(0, 0, .014)), (V(x, y - .20, 0), V(.050, 0, 0), V(0, 0, .018)), (V(x + .015, y - .27, 0), V(.056, 0, 0), V(0, 0, .024)), (V(x + .055, y - .32, 0), V(.030, -.030, 0), V(0, 0, .026)), (V(x + .115, y - .335, 0), V(.006, -.036, 0), V(0, 0, .024)), (V(x + .150, y - .335, 0), V(.002, -.018, 0), V(0, 0, .012))], sl, 20, True)
        g.loft([(V(x, y + .002, 0), V(.052, 0, 0), V(0, 0, .017)), (V(x, y - .045, 0), V(.052, 0, 0), V(0, 0, .018))], tip, 20, False)
    x = -.05                                                                                  # gacie
    for q in (-.17, .07):
        peg(x + q)
    P = lambda u, v, s: (x - .05 + (u - .5) * (.42 + .06 * v), Y(x) - .015 - v * .34 + (.10 * max(0, 1 - abs(u - .5) * 6) if v > .7 else 0), s * .012 + .012 * math.sin(u * 9 + v * 3))
    cloth(g, lambda u, v: P(u, v, 0), 22, 12, "tk_biel", .012)
    f = g.front(.022)
    for u, v in ((-.18, -.10), (-.05, -.16), (.08, -.10), (-.12, -.24), (.03, -.27), (.12, -.22)):
        g.heart(f, u, Y(0) + v, .030, "bl_czerwona", .004)


@item
def wieszak_kaski(g):
    """Deska w biurze: dwa kaski, kurtka robocza i parasol."""
    g.pad(-.60, .60, 0, .14, 0, .030, "drewno_ciemne", .012)
    for x in (-.45, -.15, .15, .45):
        g.snake([V(x, .07, .026), V(x, .064, .085), V(x, .10, .11)], [.011, .011, .012], "zloto", 12)
    for x, s in ((-.45, "zolty"), (-.15, "pomarancz")):
        with g.at((x, .02, .115), rx=62):
            g.turn(0, 0, 0, [(.175, 0), (.172, .012), (.135, .020), (.130, .06), (.105, .110), (.055, .138), (0, .145)], s, 34); g.pad(-.016, .016, .10, .152, -.10, .10, s, .012); g.turn(0, .001, 0, [(.125, 0), (.10, .07), (0, .11)], "czarny", 26)

    def J(u, v):
        a = 2 * u - 1; w = .10 + .16 * min(1, v * 3) + .03 * v
        return (.15 + a * w, .085 - v * .82 - .05 * abs(a) * (1 - v), .075 + .055 * math.cos(a * 1.5) + .012 * math.sin(a * 8 + v * 5))
    cloth(g, J, 26, 22, "tk_granat", .014)
    for v0 in (.52, .60):
        for j in range(26):
            q = [V(*J(j / 26, v0)), V(*J((j + 1) / 26, v0)), V(*J((j + 1) / 26, v0 + .045)), V(*J(j / 26, v0 + .045))]; g.poly([p + V(0, 0, .009) for p in q], "@" + ("zolty" if v0 < .55 else "tk_szary"), V(0, 0, 1))
    g.curve([(.45, .10, .10), (.47, .13, .10), (.50, .10, .10), (.49, .02, .10)], .009, "sd_sosna", 10); g.turn(.49, -.62, .10, [(.004, 0), (.012, .06), (.034, .40), (.030, .58), (.010, .62), (.008, .66)], "bl_czerwona", 18)


@item
def polka_biuro(g):
    """Półka 1,3 m z książkami, busem-zabawką i maneki z młotkiem; wierzch deski w y = 0."""
    g.pad(-.65, .65, -.040, 0, 0, .24, "drewno_ciemne", .014)
    for x in (-.48, .48):
        g.pad(x - .022, x + .022, -.26, -.04, 0, .035, "drewno_ciemne", .010); g.loft([(V(x, -.24, .03), V(.02, 0, 0), V(0, .02, .02)), (V(x, -.045, .20), V(.02, 0, 0), V(0, .02, .02))], "drewno_ciemne", 4, True)
    r = random.Random(7); x = -.62
    for i in range(9):
        w, h = r.uniform(.028, .046), r.uniform(.19, .26); s = r.choice(("bl_czerwona", "sd_granat", "sd_mieta", "zolty", "tk_zielen", "bl_roz")); g.pad(x, x + w, 0, h, .03, .19, s, .005); g.pad(x + .004, x + w - .004, h * .7, h * .76, .188, .1915, "papier", .001); x += w + .003
    c = (-.02, .08)                                                                            # bus
    g.pad(c[0] - .02, c[0] + .22, .045, .20, .06, .19, "sd_mieta", .012); g.pad(c[0] - .13, c[0] - .015, .045, .155, .065, .185, "bl_biala", .020); g.pad(c[0] - .122, c[0] - .05, .095, .145, .062, .188, "bl_czarna", .008); g.pad(c[0] - .13, c[0] + .22, .032, .052, .065, .185, "bl_czarna", .006)
    for xx in (-.085, .155):
        for z in (.066, .184):
            g.wheel(c[0] + xx, .034, z, .034, .022, "stal", "guma", (0, 0, 1))
    g.pad(c[0] + .03, c[0] + .17, .205, .235, .075, .175, "sd_guma", .010); g.pad(c[0] + .03, c[0] + .17, .23, .265, .075, .105, "sd_guma", .010)     # kanapa na dachu
    X, Z = .43, .11                                                                            # maneki w kasku
    g.loft([(V(X, 0, Z), V(.062, 0, 0), V(0, 0, .055)), (V(X, .05, Z), V(.070, 0, 0), V(0, 0, .060)), (V(X, .12, Z), V(.050, 0, 0), V(0, 0, .044))], "bl_biala", 26, True); g.ball(X, .175, Z, .062, .054, .054, "bl_biala", 24, 13)
    for s in (-1, 1):
        g.loft([(V(X + s * .038, .205, Z), V(.020, 0, 0), V(0, 0, .012)), (V(X + s * .046, .250, Z), V(.002, 0, 0), V(0, 0, .002))], "bl_biala", 10, True); g.curve([(X + s * .034, .178, Z + .048), (X + s * .024, .186, Z + .051), (X + s * .014, .178, Z + .053)], .0024, "czarny", 6); g.ball(X + s * .034, .160, Z + .046, .009, .006, .005, "bl_roz", 8, 5)
    g.ball(X, .168, Z + .054, .005, .004, .003, "bl_roz", 8, 5); g.ring((X, .125, Z), (0, 1, 0), .046, .007, "bl_czerwona", 24, 8); g.ball(X, .112, Z + .048, .014, .014, .012, "zloto", 14, 8)
    g.snake([V(X + .055, .11, Z + .01), V(X + .095, .16, Z + .015), V(X + .092, .225, Z + .02)], [.018, .018, .022], "bl_biala", 12); g.tube([(X + .092, .20, Z + .04), (X + .092, .30, Z + .04)], .006, "sd_sosna", 8); g.pad(X + .062, X + .122, .295, .322, Z + .027, Z + .053, "stal", .005)


@item
def kosz(g):
    """Kosz do rzucania: tarcza z palety, obręcz z prawdziwego kosza i siatka. Obręcz: środek (0, 0.16, 0.44), promień 0.30."""
    for i in range(5):
        y = -.02 + i * .165; g.pad(-.62, .62, y, y + .150, .055, .080, "sd_sosna" if i % 2 else "drewno_jasne", .008)
    for x in (-.45, .45):
        g.pad(x - .045, x + .045, -.05, .84, 0, .056, "drewno_ciemne", .010)
        for i in range(5):
            g.screw(g.front(.080, x), 0, .055 + i * .165, 0, .010, "stal")
    f = g.front(.0806)
    for a, b, c, d in ((-.24, .24, .22, .25), (-.24, .24, .52, .55), (-.24, -.21, .22, .55), (.21, .24, .22, .55)):
        f.box(a, b, c, d, 0, .0012, "@bl_czerwona", "d")
    g.tag(f, 0, .690, .30, 12, .0014, CROP, A)
    R, y, z = .30, .16, .44
    g.ring((0, y, z), (0, 1, 0), R, .014, "bl_czerwona", 40, 10)
    for s in (-1, 1):
        g.tube([(s * .10, y, .080), (s * .17, y, z - .245)], .011, "bl_czerwona", 10); g.tube([(s * .10, .02, .080), (s * .13, y - .005, .20)], .009, "bl_czerwona", 10)
    g.pad(-.14, .14, .0, .20, .080, .092, "bl_czerwona", .006)
    n = 12
    Q = lambda i, k: V((R - .012 - .095 * k / 4) * math.cos(TAU * (i + .5 * (k % 2)) / n), y - .012 - .085 * k, z + (R - .012 - .095 * k / 4) * math.sin(TAU * (i + .5 * (k % 2)) / n))
    for k in range(4):
        for i in range(n):
            for j in ((i, i - 1) if k % 2 == 0 else (i, i + 1)):
                g.tube([Q(i, k), Q(j, k + 1)], .0040, "sd_siatka", 6)


@item
def pilka(g):
    """Piłka do kosza, środek w (0, 0.155, 0)."""
    r, o = .155, V(0, .155, 0)
    g.ball(0, r, 0, r, r, r, "pomarancz", 36, 20)
    g.ring(o, (0, 1, 0), r + .0002, .0026, "czarny", 48, 6); g.ring(o, (1, 0, 0), r + .0002, .0026, "czarny", 48, 6)
    for s in (-1, 1):
        g.curve([o + V(s * r * (.433 + .35 * math.cos(a) ** 2), 0, 0) * 1 + V(0, math.sqrt(max(0, r * r - r * (.433 + .35 * math.cos(a) ** 2) ** 2)) * math.sin(a), math.sqrt(max(0, r * r - r * (.433 + .35 * math.cos(a) ** 2) ** 2)) * math.cos(a)) for a in (TAU * i / 32 for i in range(32))], .0019, "czarny", 6, 1, True)


@item
def opona(g):
    """Jedna opona na płasko."""
    g.turn(0, 0, 0, [(.175, .02), (.21, .004), (.29, 0), (.325, .024), (.335, .06), (.335, .13), (.325, .166), (.29, .19), (.21, .186), (.175, .17), (.172, .095), (.175, .02)], "guma", 36)
    for i in range(30):
        a = TAU * i / 30
        for y0, t in ((.030, .10), (.105, -.10)):
            with g.at((0, 0, 0), ry=math.degrees(a)):
                g.soft_hexa([[[V(.330 + (.012 if q else 0), y, zz + t * (y - y0) * 2.2) for zz in (-.017, .017)] for y in (y0, y0 + .055)] for q in (0, 1)], "@guma", b=.002)
    for s in (0, 1):
        g.ring((0, .003 + .184 * s, 0), (0, 1, 0), .262, .004, "tk_szary", 40, 6)


@item
def stojak_opon(g):
    """Rama na ścianę z czterema oponami na stojąco i wolnym miejscem. 1,6 m."""
    for x in (-.82, .82):
        g.pad(x - .03, x + .03, 0, 1.20, .02, .08, "sd_granat", .010); g.pad(x - .03, x + .03, 0, .06, .02, .62, "sd_granat", .010); g.tube([(x, 1.16, .05), (x, .06, .58)], .013, "sd_granat", 10)
    for z, y in ((.16, .16), (.52, .16)):
        g.tube([(-.82, y, z), (.82, y, z)], .017, "zolty", 12)
    for i, x in enumerate((-.62, -.38, -.13, .34)):
        with g.at((x - .095, .165 + .285, .34), rz=-90 + (0, 0, 3, -7)[i], ry=0):
            opona(g)


@item
def kompresor(g):
    """Kompresor na kółkach: czerwona butla, silnik i zwinięty wąż."""
    g.turn(-.40, .30, 0, [(0, 0), (.09, .008), (.150, .040), (.165, .085), (.165, .715), (.150, .76), (.09, .792), (0, .80)], "bl_czerwona", 36, (1, 0, 0))
    for x in (-.20, .20):
        g.ring((x, .30, 0), (1, 0, 0), .166, .006, "bl_czarna", 36, 8)
    for z in (-.17, .17):
        g.wheel(-.26, .10, z, .10, .055, "stal", "guma", (0, 0, 1))
    g.pad(.24, .30, 0, .17, -.10, .10, "bl_czarna", .012)
    g.pad(-.26, .16, .455, .485, -.13, .13, "bl_czarna", .008); g.turn(-.24, .60, 0, [(0, 0), (.085, 0), (.105, .02), (.105, .20), (.085, .225), (0, .225)], "sd_granat", 28, (1, 0, 0))
    for i in range(7):
        g.ring((-.20 + i * .024, .60, 0), (1, 0, 0), .106, .005, "sd_granat", 26, 5)
    g.pad(.02, .15, .485, .72, -.07, .07, "stal", .016)
    for i in range(5):
        g.pad(.005, .165, .52 + i * .040, .534 + i * .040, -.085, .085, "stal", .005)
    g.turn(.085, .72, 0, [(.050, 0), (.055, .010), (.055, .055), (.045, .070), (0, .072)], "zolty", 22)
    g.curve([(.12, .60, .07), (.22, .58, .10), (.30, .48, .08), (.30, .42, .02)], .009, "zloto", 10)
    for x, a in ((.27, .7), (.34, -.6)):                                                 # manometry
        g.turn(x, .455, .04, [(.010, 0), (.010, .035)], "zloto", 10); g.turn(x, .515, .030, [(.036, 0), (.038, .010), (.034, .022), (0, .020)], "stal", 22, (0, 0, 1)); g.turn(x, .515, .0525, [(.029, 0), (0, .0006)], "papier", 20, (0, 0, 1)); g.tube([V(x, .515, .0545), V(x + .022 * math.sin(a), .515 + .022 * math.cos(a), .0545)], .0018, "bl_czerwona", 5)
    g.curve([(-.40, .40, .10), (-.56, .52, .10), (-.62, .74, .06), (-.62, .74, -.06), (-.56, .52, -.10), (-.40, .40, -.10)], .015, "sd_granat", 12)
    for i in range(5):                                                                   # wąż
        g.ring((-.04 + .004 * i, .34 - .004 * i, .185 + i * .020), (0, 0, 1), .13 + .004 * (i % 2), .010, "pomarancz", 34, 8)


@item
def girlanda_ostrzegawcza(g):
    """Narożnik ochronny na słup: żółto-czarne pasy, wysokość 1,1 m, słup 0,4 x 0,4 (środek w zerze)."""
    a, H = .212, 1.10
    g.pad(-a, a, .10, H, -a, a, "zolty", .020)
    for n in ((0, 0, 1), (0, 0, -1), (1, 0, 0), (-1, 0, 0)):
        f = Facade(g, V(n[0] * a, 0, n[2] * a), V(*n), 1, 0, 1, "@stal")
        for i in range(-2, 7):
            y = .06 + i * .20
            q = [(-a + .02, y), (a - .02, y + .30), (a - .02, y + .40), (-a + .02, y + .10)]
            lo, hi = .122, H - .022
            if all(v < lo for _, v in q) or all(v > hi for _, v in q):
                continue
            out = []
            for (u0, v0), (u1, v1) in zip(q, q[1:] + q[:1]):                                    # przycięcie do pasa lo..hi
                out.append((u0, v0))
                for c in (lo, hi):
                    if (v0 - c) * (v1 - c) < 0:
                        t = (c - v0) / (v1 - v0); out.append((u0 + (u1 - u0) * t, c))
            out = [(u, min(max(v, lo), hi)) for u, v in out if lo - 1e-6 <= v <= hi + 1e-6]
            if len(out) >= 3:
                m = (sum(u for u, _ in out) / len(out), sum(v for _, v in out) / len(out)); out.sort(key=lambda p: math.atan2(p[1] - m[1], p[0] - m[0]))
                g.poly([f.P(u, v, .0015) for u, v in out], "@bl_czarna", f.n)


@item
def skrzynka_piwa(g):
    """Skrzynka po oranżadzie z butelkami."""
    W, D, H = .20, .15, .24
    for x0, x1, z0, z1 in ((-W, W, -D, -D + .012), (-W, W, D - .012, D), (-W, -W + .012, -D, D), (W - .012, W, -D, D)):
        g.pad(x0, x1, 0, .16, z0, z1, "bl_czerwona", .005); g.pad(x0, x1, .195, H, z0, z1, "bl_czerwona", .005)
    for x in (-W + .012, W - .012):
        for z in (-D + .012, D - .012):
            g.pad(x - .013, x + .013, 0, H, z - .013, z + .013, "bl_czerwona", .005)
    g.pad(-W, W, 0, .012, -D, D, "bl_czerwona", .003)
    for i in range(4):
        for j in range(3):
            if (i, j) == (2, 1):
                continue
            x, z = -.138 + i * .092, -.092 + j * .092
            g.turn(x, .012, z, [(.028, 0), (.032, .006), (.032, .13), (.024, .165), (.013, .195), (.012, .245), (.015, .250), (.015, .258), (0, .260)], ("bl_zielona", "sk_braz")[(i + j) % 2] if "bl_zielona" in I.MATS else "tk_zielen", 16)
            g.turn(x, .268, z, [(.017, 0), (.016, .008), (0, .010)], ("zloto", "bl_czerwona")[i % 2], 14)


@item
def drzwi_biuro(g):
    """Skrzydło wejścia do biura 0,98 x 2,07: rama z płycinami, małe mleczne okienko (za drzwiami często nie ma jeszcze miasta), mosiężna klamka z szyldem,
    blacha na kopniaki, wizytówka i samozamykacz od środka. Przód (+Z) na podwórko, klamka po stronie +X."""
    W, H, D, S = .49, 2.07, .026, .115                                  # S = szerokość ramiaka
    k, w0, w1, o = "sd_drzwi", 1.44, 1.84, .22                        # szyba od w0 do w1, o = pół szerokości
    for s in (-1, 1):
        g.pad(*sorted((s * W, s * (W - S))), .010, H, -D, D, k, .007)
    for v0, v1 in ((.010, .24), (.94, w0), (w1, H)):                    # ramiaki poziome i pola nad klamką
        g.pad(-W + S - .004, W - S + .004, v0, v1, -D + .001, D - .001, k, .006)
    g.pad(-.045, .045, .235, .945, -D + .001, D - .001, k, .006)
    g.pad(-W + S - .01, W - S + .01, .23, .95, -.010, .010, k, .002)    # tło płycin
    u = W - S
    for s in (-1, 1):
        g.pad(*sorted((s * o, s * (u + .004))), w0 - .01, w1 + .01, -D + .001, D - .001, k, .004)
    for sg in (1, -1):
        f = g.front(sg * .010, 0, sg < 0)
        for a, b in ((-u + .028, -.073), (.073, u - .028)):             # wypukłe pola płycin
            F.rb(f, a, b, .27, .91, 0, .011, "@" + k, .010)
        h = g.front(0, 0, sg < 0)
        for a, b, c, d in ((-o - .012, o + .012, w0 - .012, w0 + .012), (-o - .012, o + .012, w1 - .012, w1 + .012), (-o - .012, -o + .012, w0, w1), (o - .012, o + .012, w0, w1)):
            F.rb(h, a, b, c, d, .004, D + .006, "@zloto", .004)             # listwy przyszybowe
        F.rb(h, -.009, .009, w0, w1, .004, .017, "@zloto", .004); F.rb(h, -o, o, (w0 + w1) / 2 - .009, (w0 + w1) / 2 + .009, .004, .0165, "@zloto", .004)
        e = g.front(sg * D, 0, sg < 0)
        F.rb(e, -W + .025, W - .025, .030, .205, 0, .003, "@alu", .002)
        for x in (-W + .045, 0, W - .045):
            for v in (.048, .187):
                g.screw(e, x, v, .003, .007)
        x = sg * (W - S / 2)                                            # szyld, klamka i wkładka
        F.rb(e, x - .024, x + .024, .925, 1.165, 0, .008, "@zloto", .006)
        g.turn(*e.P(x, 1.105, .006), [(.019, 0), (.019, .006), (.012, .010), (.011, .046), (0, .047)], "zloto", 18, tuple(e.n))
        g.tube([e.P(x, 1.105, .044), e.P(x - sg * .030, 1.107, .052), e.P(x - sg * .080, 1.104, .053), e.P(x - sg * .125, 1.098, .046)], .0095, "zloto", 12, .02)
        g.turn(*e.P(x, .985, .007), [(.012, 0), (.012, .005), (.009, .006), (0, .006)], "stal", 16, tuple(e.n)); F.rb(e, x - .0015, x + .0015, .979, .991, .013, .0135, "@czarny", .0003)
        for v in (.942, 1.150):
            g.screw(e, x, v, .008, .005, "zloto")
    f = g.front(0)
    f.quad(-o, o, w0, w1, .0015, "@szyba_mleczna"); g.front(0, 0, True).quad(-o, o, w0, w1, .0015, "@szyba_mleczna")
    for v in (.24, 1.02, 1.80):                                         # zawiasy
        g.turn(-W - .004, v, D + .006, [(0, 0), (.009, 0), (.009, .10), (.006, .108), (0, .110)], "zloto", 12)
    b = g.front(-D, 0, True)                                            # od środka: samozamykacz
    F.rb(b, .13, .39, H - .098, H - .040, 0, .045, "@alu", .008)
    g.turn(*b.P(.20, H - .040, .024), [(.014, 0), (.014, .012), (0, .013)], "stal", 14)
    g.tube([b.P(.20, H - .024, .024), b.P(.02, H - .024, .13), b.P(.17, H - .024, .20)], .007, "stal", 8, .004)
    e = g.front(D)                                                      # od ulicy: szpara na listy
    F.rb(e, -.135, .135, .975, 1.055, 0, .006, "@zloto", .005); F.rb(e, -.110, .110, .998, 1.034, .006, .010, "@zloto", .003); F.rb(e, -.112, .112, .9935, .9975, .0055, .0066, "@czarny", .0003)


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        g = G(n)
        ALL[n](g)
        for key in ("b", "d"):
            assert not g.tri[key], f"{n}: ścianki bez materiału"
        g.scale_uv()
        g.write(f"{OUT}/{n}.glb")
        print(n, sum(len(v) for v in g.mat.values()) // 3, "trójkątów")


if __name__ == "__main__":
    main()
