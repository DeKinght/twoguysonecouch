"""Wystrój sklepu BHP (pokój z bojlerem w Siedzibie) -> assets/models/sklep/<nazwa>.glb

    python tools/furniture/shop.py [nazwa ...]      potem import w Godocie

Te same klocki i zasady co gear.py: metry, środek podstawy w (0, 0, 0), przód w stronę +Z. Rzeczy na ścianę mają
ścianę w z = 0, a y = 0 na dole (półka: na wierzchu deski). Napisy: atlas "sklep" (tools/textures/decals.py).
Wymiary półek i miejsca haków są przepisane do scripts/gear/gear_rack.gd - zmiana tu = zmiana tam.
"""
import math
import os
import sys

import build as B
from build import F, I, V, Facade

from gear import CROP, G, TAU, bill

OUT = "assets/models/sklep"
A = "sklep"
ALL = {}

for _k, _c, _r in (("sk_granat", (.21, .34, .43), .65), ("sk_sosna", (.90, .66, .38), .85), ("sk_plyta", (.80, .60, .38), .9), ("sk_dziura", (.30, .21, .15), .95)):
    I.MATS[_k] = ("drewno_jasne" if _k == "sk_sosna" else "farba", _c, _r, 0)


def item(fn):
    ALL[fn.__name__] = fn
    return fn


def side(g, x, y, z, n):
    return Facade(g, V(x, y, z), V(*n), 1, 0, 1, "@stal")


def sign(g, w, cell, y=0.0, z=0.0, crop=CROP, t=.03, rim="drewno_ciemne", x=0.0, atlas=A):
    """Szyld w ramie: y = dolna krawędź."""
    h = w * (crop[3] - crop[1]) / (crop[2] - crop[0])
    e = .022
    g.pad(x - w / 2 - e, x + w / 2 + e, y, y + h + 2 * e, z, z + t, rim, .010)
    f = g.front(z + t, x)
    g.tag(f, 0, y + e + h / 2, w, cell, .0015, crop, atlas)
    return h + 2 * e


LEVELS, TOP = (.12, .62, 1.06, 1.46), 1.94


@item
def regal(g):
    """Metalowy regał: perforowane słupki, sosnowe półki, żółte listwy na ceny."""
    W, D = 1.2, .23
    for x in (-W, 0, W):
        for z in (-D + .025, D - .025):
            g.pad(x - .028, x + .028, .02, TOP + .10, z - .022, z + .022, "sk_granat", .008)
            g.pad(x - .042, x + .042, 0, .03, z - .036, z + .036, "czarny", .008)
            g.pad(x - .030, x + .030, TOP + .095, TOP + .115, z - .024, z + .024, "zolty", .007)
        f = g.front(D - .003)
        for i in range(17):
            v = .10 + i * .115
            if min(abs(v - q) for q in LEVELS + (TOP,)) > .055:
                F.lathe(g, f.P(x, v, 0), f.n, [(.0085, 0), (.0085, .0012), (0, .0012)], "@czarny", 8)
    for y in LEVELS + (TOP,):
        for i in range(3):
            z0 = -D + .018 + i * .141
            g.pad(-W + .012, W - .012, y - .034, y - .001, z0, z0 + .136, "sk_sosna", .007)
        for z in (-D + .010, D - .010):
            g.pad(-W - .012, W + .012, y - .072, y - .020, z - .014, z + .014, "sk_granat", .006)
        for x in (-W, 0, W):
            g.screw(g.front(D + .004, x), 0, y - .046, 0, .008, "chrom")
    for s in (-1, 1):                                                 # stężenie na krzyż i boki
        g.tube([(s * (W - .03), .15, -D + .006), (s * .03, 1.86, -D + .006)], .007, "stal", 8)
        g.tube([(s * .03, .15, -D + .006), (s * (W - .03), 1.86, -D + .006)], .007, "stal", 8)
        for a, b in ((.18, .98), (.98, 1.84)):
            g.tube([(s * W, a, -D + .03), (s * W, b, D - .03)], .007, "stal", 8)


HOOKS_X, HOOKS_Y = (-.735, -.245, .245, .735), (.68, 1.33)


def hook(g, x, y, z, l=.13, slot="chrom"):
    f = g.front(z, x)
    F.rb(f, -.017, .017, y - .035, y + .030, 0, .008, "@" + slot, .004)
    g.curve([(x, y, z + .004), (x, y, z + l * .55), (x, y + .004, z + l * .9), (x, y + .030, z + l)], .0058, slot, 10)
    g.ball(x, y + .034, z + l, .011, .011, .011, "bl_czerwona", 10, 6)


@item
def tablica(g):
    """Tablica perforowana na narzędzia, dwa rzędy po cztery haki."""
    W, H = 1.0, 1.55
    g.pad(-W, W, 0, H, .012, .036, "sk_plyta", .006)
    for a, b, c, d in ((-W - .035, W + .035, -.035, .03), (-W - .035, W + .035, H - .03, H + .035), (-W - .035, -W + .03, -.03, H + .03), (W - .03, W + .035, -.03, H + .03)):
        g.pad(a, b, c, d, 0, .060, "drewno_ciemne", .012)
    f = g.front(.0362)
    for i in range(23):
        for j in range(17):
            u, v = (i - 11) * .083, .095 + j * .085
            f.box(u - .008, u + .008, v - .008, v + .008, 0, .0006, "@sk_dziura", "d")
    for y in HOOKS_Y:
        for x in HOOKS_X:
            hook(g, x, y, .036)
    for x in (-W, W):
        for y in (0, H):
            g.screw(g.front(.060, x), 0, y, 0, .010, "chrom")


@item
def polka(g):
    """Deska na wspornikach 1,6 m; wierzch deski w y = 0, ściana w z = 0."""
    W, D = .80, .34
    for i in range(2):
        g.pad(-W, W, -.040, 0, .012 + i * .165, .172 + i * .165, "sk_sosna", .010)
    g.pad(-W, W, -.060, -.004, D - .008, D + .012, "zolty", .006)
    for x in (-.56, .56):
        g.pad(x - .022, x + .022, -.33, -.040, 0, .016, "sk_granat", .006); g.pad(x - .022, x + .022, -.056, -.040, .006, D - .03, "sk_granat", .006)
        g.curve([(x, -.30, .014), (x, -.22, .10), (x, -.12, .21), (x, -.054, .285)], .009, "sk_granat", 10)
        for y in (-.10, -.28):
            g.screw(g.front(.016, x), 0, y, 0, .009, "chrom")


@item
def lada(g):
    """Lada z desek z pasem ostrzegawczym, na niej kasa, dzwonek i skarbonka."""
    W, D, H = 1.10, .32, .94
    g.pad(-W, W, 0, .09, -D + .05, D - .05, "czarny", .01)
    n = 11
    for i in range(n):
        a = -W + i * 2 * W / n
        g.pad(a + .003, a + 2 * W / n - .003, .08, H - .02, D - .035, D - .008 + .006 * (i % 2), "sk_sosna" if i % 3 else "drewno_jasne", .008)
    for s in (-1, 1):
        g.pad(s * W - .02, s * W + .02, .06, H - .01, -D, D, "drewno_ciemne", .010)
    g.pad(-W, W, .10, H - .02, -D + .02, -D + .05, "drewno_jasne", .008)
    g.pad(-W - .06, W + .06, H - .02, H + .035, -D - .05, D + .07, "drewno_ciemne", .018)
    f = g.front(D + .004)
    g.pad(-W, W, .70, .84, D - .02, D + .004, "zolty", .005)
    k = .14
    for i in range(16):
        u = -W + .01 + i * k
        if u + k * .5 + .10 <= W:
            g.poly([f.P(u, .702, .0012), f.P(u + k * .5, .702, .0012), f.P(u + k * .5 + .10, .838, .0012), f.P(u + .10, .838, .0012)], "@czarny", f.n)
    # kasa fiskalna z korbką
    y = H + .035
    with g.at((-.52, y, -.02), ry=14):
        g.pad(-.20, .20, 0, .11, -.17, .19, "bl_czerwona", .018); g.pad(-.17, .17, .022, .088, .178, .200, "bl_biala", .006); g.pull(g.front(.200), 0, .055, 0, .10, "chrom")
        g.loft([((0, .10, .0), (.19, 0, 0), (0, 0, .16)), ((0, .17, -.02), (.185, 0, 0), (0, 0, .14)), ((0, .27, -.07), (.17, 0, 0), (0, 0, .08)), ((0, .31, -.08), (.15, 0, 0), (0, 0, .06))], "bl_czerwona", 28)
        for r in range(3):
            for c in range(5):
                g.turn(-.10 + c * .05, .155 + r * .040, .118 - r * .034, [(.015, 0), (.015, .010), (.010, .016), (0, .016)], "bl_biala" if (r + c) % 4 else "zolty", 12, (0, .75, .66))
        g.pad(-.13, .13, .315, .415, -.105, -.050, "bl_biala", .014); g.pad(-.112, .112, .332, .398, -.054, -.046, "ekran", .004)
        q = g.front(-.0455)
        for i, u in enumerate((-.06, -.02, .02, .06)):                # 0,00
            for a, b, c, d in ((-.012, .012, .348, .352), (-.012, .012, .378, .382), (-.012, -.008, .348, .382), (.008, .012, .348, .382)):
                q.box(u + a, u + b, c, d, 0, .001, "@neon_zolty", "d")
        g.tube([(.19, .16, 0), (.245, .16, 0), (.245, .25, .03)], .009, "chrom", 10, .02); g.ball(.245, .265, .034, .020, .020, .020, "czarny", 12, 8)
        g.ribbon([(-.05, .30, -.13), (-.05, .40, -.16), (-.05, .46, -.12), (-.05, .44, -.06)], (.08, 0, 0), .002, "papier", 5)
    # dzwonek
    g.turn(.02, y, .17, [(0, 0), (.055, 0), (.055, .012), (.050, .016), (.048, .030), (.036, .050), (.014, .062), (0, .064)], "zloto", 24); g.turn(.02, y + .062, .17, [(.007, 0), (.007, .010), (.012, .014), (.012, .020), (0, .022)], "czarny", 12)
    # skarbonka z karteczką
    g.ball(.40, y + .085, .02, .115, .085, .080, "bl_roz", 24, 14)
    g.turn(.505, y + .085, .02, [(.036, 0), (.038, .018), (.028, .026), (0, .026)], "bl_roz", 18, (1, 0, 0))
    for s in (-1, 1):
        g.ball(.533, y + .088, .02 + s * .012, .003, .009, .006, "czarny", 8, 6); g.ball(.455, y + .128, .02 + s * .066, .008, .008, .008, "czarny", 10, 6)
        g.ball(.43, y + .165, .02 + s * .045, .020, .024, .014, "bl_roz", 10, 6)
        for x in (.34, .46):
            g.turn(x, y, .02 + s * .042, [(0, 0), (.018, 0), (.020, .04), (0, .05)], "bl_roz", 12)
    g.pad(.375, .425, y + .1665, y + .1715, .014, .026, "czarny", .002); g.curve([(.29, y + .09, .02), (.265, y + .11, .035), (.255, y + .085, .02), (.24, y + .10, .01)], .005, "bl_roz", 8)
    # kalkulator i ołówek
    g.pad(.72, .84, y, y + .020, .04, .21, "czarny", .007); g.pad(.734, .826, y + .019, y + .023, .056, .092, "sluz", .002)
    for r in range(4):
        for c in range(3):
            g.pad(.737 + c * .032, .759 + c * .032, y + .018, y + .026, .104 + r * .025, .121 + r * .025, "bl_biala" if r else "pomarancz", .002)
    g.turn(.90, y + .008, .22, [(0, 0), (.0015, 0), (.008, .024), (.008, .16), (0, .16)], "zolty", 8, (-.35, 0, -1))
    # tabliczka KASA na boku lady, dwustronnie
    with g.at((.92, y, -.16)):
        for x in (-.10, .10):
            g.tube([(x, 0, 0), (x, .20, 0)], .007, "stal", 8)
        sign(g, .34, 1, .17, -.012, t=.024)


@item
def zaplecze(g):
    """Ściana z desek za ladą: dwa rzędy półek na towar i rząd szufladek na śrubki."""
    W, H = 1.72, 2.5
    n = 17
    for i in range(n):
        a = -W + i * 2 * W / n
        g.pad(a + .003, a + 2 * W / n - .003, .36, H - .012 * (i * 7 % 3), .005, .028 + .004 * (i % 2), ("sk_sosna", "drewno_jasne", "sk_sosna")[i % 3], .006)
    for y in (.44, 2.36):
        g.pad(-W, W, y - .035, y + .035, .026, .046, "drewno_ciemne", .008)
    g.pad(-W - .03, W + .03, H - .01, H + .045, 0, .10, "drewno_ciemne", .014)
    for y in (1.18, 1.74):                                            # półki
        for i in range(2):
            g.pad(-W + .03, W - .03, y - .040, y, .030 + i * .160, .186 + i * .160, "drewno_jasne", .010)
        g.pad(-W + .03, W - .03, y - .060, y - .004, .342, .360, "zolty", .006)
        for x in (-1.45, -.5, .5, 1.45):
            g.pad(x - .02, x + .02, y - .24, y - .04, .030, .050, "sk_granat", .006); g.curve([(x, y - .22, .045), (x, y - .15, .13), (x, y - .055, .28)], .009, "sk_granat", 10)
    cols = ("bl_czerwona", "sk_granat", "zolty", "bl_mieta")          # szufladki
    g.pad(-W + .20, W - .20, .60, .885, .030, .20, "czarny", .010)
    for r in range(3):
        for c in range(14):
            x = -W + .225 + c * .2135
            g.pad(x, x + .198, .615 + r * .088, .692 + r * .088, .12, .212 + .02 * ((r * 5 + c * 3) % 7 == 0), cols[(r + c * 3) % 4], .008)
            g.ball(x + .099, .648 + r * .088, .222 + .02 * ((r * 5 + c * 3) % 7 == 0), .013, .010, .012, "bl_biala", 8, 5)


@item
def stol_okazji(g):
    """Stół-skrzynia z towarem luzem: rant z listewek, na słupku szyld OKAZJE. Blat na 0,60."""
    W, D, H = .56, .44, .60
    for x in (-W + .05, W - .05):
        for z in (-D + .05, D - .05):
            g.pad(x - .040, x + .040, 0, H + .10, z - .040, z + .040, "drewno_ciemne", .012)
    for y0, y1 in ((H - .16, H - .06), (H - .045, H + .055)):
        for s in (-1, 1):
            g.pad(-W, W, y0, y1, s * D - .014, s * D + .014, "sk_sosna", .009); g.pad(s * W - .014, s * W + .014, y0, y1, -D, D, "sk_sosna", .009)
    g.pad(-W + .02, W - .02, .14, .175, -D + .02, D - .02, "sk_sosna", .010)
    for i in range(5):
        g.pad(-W + .02, W - .02, H - .028, H, -D + .018 + i * .169, -D + .180 + i * .169, "drewno_jasne", .007)
    for i in range(4):                                                # zapas pod spodem
        x = -.36 + i * .24
        g.pad(x - .10, x + .10, .175, .33 + .03 * (i % 2), -.18, .14, "karton", .010); g.pad(x - .025, x + .025, .33 + .03 * (i % 2) - .002, .333 + .03 * (i % 2), -.181, .141, "tasma", .001)
    g.tube([(-W + .05, H, -D + .05), (-W + .05, 1.62, -D + .05)], .014, "sk_granat", 12)
    g.tube([(W - .05, H, -D + .05), (W - .05, 1.62, -D + .05)], .014, "sk_granat", 12)
    with g.at((0, 0, -D + .05)):
        for ry in (0, 180):
            with g.at((0, 0, 0), ry=ry):
                sign(g, .98, 14, 1.26, 0, t=.016, rim="sk_granat")


@item
def podest(g):
    """Podest z palet na duże rzeczy, 1,9 x 0,95 m, z pasem ostrzegawczym. Wierzch na 0,14."""
    W, D, H = .95, .475, .14
    for x in (-W + .09, 0, W - .09):
        g.pad(x - .06, x + .06, 0, H - .03, -D + .02, D - .03, "drewno_ciemne", .010)
    for i in range(7):
        z = -D + i * 2 * D / 7
        g.pad(-W, W, H - .034, H, z + .005, z + 2 * D / 7 - .005, "sk_sosna" if i % 2 else "drewno_jasne", .008)
    g.pad(-W, W, .015, H - .028, D - .03, D, "zolty", .005)
    f = g.front(D + .0004)
    for i in range(14):
        u = -W + .01 + i * .135
        if u + .147 < W:
            g.poly([f.P(u, .018, .001), f.P(u + .067, .018, .001), f.P(u + .147, H - .032, .001), f.P(u + .08, H - .032, .001)], "@czarny", f.n)


@item
def stojak(g):
    """Obrotowy stojak na haki, jak na okulary na stacji. Haki w dwóch piętrach po cztery strony."""
    g.turn(0, 0, 0, [(0, 0), (.26, 0), (.27, .02), (.25, .045), (.08, .065), (.05, .09), (0, .09)], "sk_granat", 32)
    g.turn(0, .06, 0, [(.022, 0), (.022, 1.62), (0, 1.62)], "chrom", 16)
    for y in (.98, 1.56):
        g.turn(0, y - .03, 0, [(.022, 0), (.055, 0), (.055, .06), (.022, .06)], "bl_czerwona", 20)
        for i in range(4):
            a = TAU * i / 4
            s, c = math.sin(a), math.cos(a)
            g.curve([(s * .05, y, c * .05), (s * .14, y, c * .14), (s * .20, y + .004, c * .20), (s * .225, y + .035, c * .225)], .0065, "chrom", 10)
            g.ball(s * .226, y + .040, c * .226, .012, .012, .012, "bl_czerwona", 10, 6)
    g.turn(0, 1.66, 0, [(0, 0), (.05, 0), (.10, .03), (.10, .05), (.05, .075), (0, .08)], "zolty", 24)


@item
def wieszak(g):
    """Dwa grube haki na belce: na trampolinę albo rampę. Belka w y = 0."""
    g.pad(-.55, .55, -.055, .055, 0, .036, "drewno_ciemne", .010)
    for x in (-.36, .36):
        g.pad(x - .035, x + .035, -.075, .075, .030, .044, "bl_czerwona", .008)
        g.curve([(x, .02, .04), (x, -.03, .10), (x, -.03, .19), (x, .035, .225)], .013, "bl_czerwona", 12)
        for v in (-.05, .05):
            g.screw(g.front(.044, x), 0, v, 0, .009, "chrom")


@item
def szyld(g):
    """Główny szyld z neonową obwódką."""
    h = sign(g, 1.9, 0, 0, .02, t=.05, rim="sk_granat")
    a, b, c, d, z = -.985, .985, -.012, h + .012, .078
    q = [(0, c, z), (b, c, z), (b, d, z), (a, d, z), (a, c, z), (0, c, z)]
    g.tube(q, .009, "neon_zolty", 10, .10)
    for x, y in ((-.6, c), (.6, c), (-.6, d), (.6, d), (a, h / 2), (b, h / 2)):
        g.pad(x - .016, x + .016, y - .016, y + .016, .03, .074, "chrom", .005)


@item
def lampa(g):
    """Emaliowana lampa warsztatowa na kablu; początek w suficie, żarówka na -2,55."""
    y = -2.62
    g.turn(0, -.05, 0, [(0, 0), (.03, 0), (.06, .03), (.06, .05), (0, .05)], "czarny", 18)
    g.tube([(0, 0, 0), (0, y + .30, 0)], .007, "czarny", 8)
    g.turn(0, y, 0, [(.27, 0), (.275, .006), (.255, .05), (.19, .13), (.09, .19), (.055, .22), (.055, .30), (.03, .32), (0, .32)], "sk_granat", 36)
    g.turn(0, y, 0, [(.27, .001), (.25, .05), (.185, .125), (.05, .175), (0, .175)], "bl_biala", 36)
    g.ring((0, y + .003, 0), (0, 1, 0), .272, .008, "zolty", 40, 8)
    g.ball(0, y + .07, 0, .055, .065, .055, "swiatlo", 18, 12)


@item
def girlanda(g):
    """Chorągiewki na sznurku, 3,7 m wzdłuż x."""
    L, n = 1.85, 15
    y = lambda x: -.34 * (1 - (x / L) ** 2)
    g.curve([(-L + i * 2 * L / 12, y(-L + i * 2 * L / 12), 0) for i in range(13)], .004, "bl_biala", 6)
    cols = ("bl_czerwona", "zolty", "bl_mieta", "bl_biala", "sk_granat")
    for i in range(n):
        x = -L + (i + .5) * 2 * L / n
        a, c = (V(x - .085, y(x - .085), 0), V(x + .085, y(x + .085), 0))
        b = V(x + .01 * (i % 3 - 1), y(x) - .21, .02 * ((i * 5) % 3 - 1))
        for s in (1, -1):
            g.poly([a, c, b] if s > 0 else [a, b, c], "@" + cols[i % 5], V(0, 0, s), normals=[V(0, 0, s)] * 3)


@item
def koszyki(g):
    """Stos sklepowych koszyków."""
    for k in range(4):
        with g.at((.012 * (k % 2), k * .072, -.01 * (k % 3)), ry=3 * (k % 3 - 1)):
            slot = "bl_czerwona" if k != 2 else "zolty"
            W, D, H, e = .21, .15, .20, .016
            g.pad(-W + .03, W - .03, 0, .018, -D + .02, D - .02, slot, .006)
            for i in range(9):
                u = -1 + i / 4
                for s in (-1, 1):
                    g.bar((W - .035) * u - .007, (W - .035) * u + .007, .01, H, s * D - .006, s * D + .006, slot, .003)
            for i in range(7):
                u = -1 + i / 3
                for s in (-1, 1):
                    g.bar(s * W - .006, s * W + .006, .01, H, (D - .03) * u - .007, (D - .03) * u + .007, slot, .003)
            for v in (.07, .13):
                for s in (-1, 1):
                    g.bar(-W, W, v - .006, v + .006, s * D - .005, s * D + .005, slot, .002); g.bar(s * W - .005, s * W + .005, v - .006, v + .006, -D, D, slot, .002)
            g.tube([(0, H, D), (W, H, D), (W, H, -D), (-W, H, -D), (-W, H, D), (0, H, D)], .009, slot, 8, .03)
    g.tube([(-.21, .42, 0), (-.20, .54, .06), (.20, .54, .06), (.21, .42, 0)], .007, "czarny", 8, .04)


@item
def kamera(g):
    """Kamera, której Zenek jeszcze nie podłączył: kabel kończy się wtyczką w powietrzu."""
    g.pad(-.05, .05, -.05, .05, 0, .02, "bl_biala", .008); g.tube([(0, 0, .02), (0, 0, .10), (0, .05, .14)], .012, "bl_biala", 12, .03)
    with g.at((0, .08, .15), rx=22):
        g.pad(-.055, .055, -.045, .045, -.10, .17, "bl_biala", .018); g.pad(-.064, .064, .042, .056, -.10, .21, "sk_granat", .006)
        g.turn(0, 0, .168, [(.040, 0), (.040, .025), (.030, .028), (0, .020)], "czarny", 22, (0, 0, 1)); g.ball(0, 0, .186, .020, .020, .010, "ekran", 14, 8); g.ball(.036, .028, .172, .006, .006, .005, "neon", 8, 6)
    g.curve([(.03, -.03, .015), (.05, -.16, .03), (.03, -.30, .05), (.06, -.42, .03)], .005, "czarny", 8)
    g.pad(.042, .078, -.475, -.415, .018, .044, "czarny", .006)
    for s in (-1, 1):
        g.turn(.060 + s * .008, -.475, .031, [(0, 0), (.0035, 0), (.0035, .022), (0, .022)], "chrom", 8, (0, -1, 0))


@item
def wycieraczka(g):
    g.pad(-.45, .45, 0, .022, -.30, .30, "tk_braz", .010)
    cx, cy = 8 % 4, 8 // 4
    g.poly([V(x, .0232, z) for x, z in ((-.42, .28), (.42, .28), (.42, -.28), (-.42, -.28))], "@" + A, V(0, 1, 0),
           uv2=[((cx + u) / 4, (cy + v) / 4) for u, v in ((CROP[0], CROP[3]), (CROP[2], CROP[3]), (CROP[2], CROP[1]), (CROP[0], CROP[1]))])
    for s in (-1, 1):
        for i in range(30):
            z = -.285 + i * .0197
            g.bar(s * .45 - (.03 if s < 0 else 0), s * .45 + (.03 if s > 0 else 0), .004, .012, z - .004, z + .004, "tk_krem", .001)


@item
def potykacz(g):
    """Potykacz przy wejściu: nowa dostawa po każdym zleceniu."""
    for ry in (0, 180):
        with g.at((0, .02, 0), ry=ry):
            with g.at((0, 0, .20), rx=-13):
                sign(g, .54, 0, .10, -.012, bill(10 if ry == 0 else 9), .024, "drewno_jasne", atlas="plakaty")
                for x in (-.27, .27):
                    g.pad(x - .02, x + .02, 0, .16, -.014, .014, "drewno_jasne", .006)
    g.tube([(-.25, .30, -.14), (-.25, .30, .14)], .004, "stal", 6); g.tube([(.25, .30, -.14), (.25, .30, .14)], .004, "stal", 6)


@item
def paczki_poczta(g):
    """Świeża dostawa: paczki z listami przewozowymi, folią i zapomnianym nożykiem."""
    def box(x, y, z, w, h, d, ry, tape="tasma"):
        with g.at((x, y, z), ry=ry):
            g.pad(-w, w, 0, h, -d, d, "karton", .010); g.pad(-.030, .030, h - .001, h + .003, -d - .002, d + .002, tape, .001); g.pad(-.030, .030, h * .62, h, d, d + .003, tape, .001)
            g.pad(-w * .75, -w * .05, h * .20, h * .55, d - .001, d + .003, "papier", .001)
            f = g.front(d + .0034)
            for i in range(9):
                u = -w * .70 + i * w * .065
                f.box(u, u + w * (.02 + .02 * (i % 3 == 0)), h * .24, h * .38, 0, .0006, "@czarny", "d")
            f.box(-w * .70, -w * .25, h * .44, h * .47, 0, .0006, "@czarny", "d")
    box(-.24, 0, 0, .27, .34, .24, 6); box(.33, 0, .04, .24, .26, .20, -10, "bl_czerwona"); box(-.20, .345, .01, .20, .24, .17, -8); box(.30, .265, .03, .17, .17, .15, 16); box(-.17, .59, 0, .13, .13, .12, 20, "bl_niebieska")
    with g.at((.32, .44, .05), ry=35):
        g.pad(-.075, .035, 0, .018, -.012, .012, "zolty", .005); g.pad(.03, .075, .006, .009, -.008, .008, "stal", .001)


for _n, _w, _c, _p in (("plakat_kask", .50, 8, 1), ("plakat_nogi", .50, 9, 1), ("plakat_dostawa", .50, 10, 1), ("plakat_szef", .54, 12, 1), ("kalendarz", .42, 13, 1), ("tab_dni", .56, 11, 1),
                       ("tab_promocja", .62, 2, 0), ("tab_bojler", .52, 3, 0), ("tab_monitoring", .40, 7, 0), ("tab_zwroty", .58, 9, 0), ("tab_duze", .84, 12, 0), ("tab_ekipa", .96, 13, 0)):
    def _f(g, w=_w, c=_c, p=_p, n=_n):
        rim = {"plakat_kask": "bl_biala", "plakat_szef": "czarny", "tab_dni": "czarny", "kalendarz": "papier"}.get(n, "drewno_jasne" if p else "drewno_ciemne")
        h = sign(g, w, 0 if p else c, 0, .002, bill(c) if p else CROP, .022, rim, atlas="plakaty" if p else A)
        if n == "kalendarz":                                           # gwóźdź i sznurek
            g.tube([(-.12, h - .02, .014), (0, h + .07, .010), (.12, h - .02, .014)], .003, "sznur", 6); g.turn(0, h + .07, 0, [(.004, 0), (.004, .02), (.010, .022), (0, .026)], "stal", 10, (0, 0, 1))
    _f.__name__ = _n
    item(_f)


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
