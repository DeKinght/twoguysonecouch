"""Klocki klubu BASEMENT (missions_city.klub): rodeo na kanapie, bar z prawdziwego zdarzenia, szatnia z rzeczami znalezionymi, dymiarka, bimbrownia, automat z żalem."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from micro import hexa, loop
from stapl import body, frame

A = "klub2"
TAU = math.tau


def boxer(g, P):
    return lambda a, b, c, d, e, f, sl, k=.012: g.soft_hexa([[[P(p, q, w) for w in (e, f)] for q in (c, d)] for p in (a, b)], "@" + sl, b=k)


# --- rodeo ---------------------------------------------------------------------------------------------------

def rodeo_ring(g, x, z, y, r=.70):
    """Dmuchana mata, cokół z falbaną i pulpit z wajchą (sama kanapa jest osobno, bo wierzga)."""
    for i, (c, v, q, t) in enumerate((("bl_czerwona", .075, r, .080), ("zolty", .19, r - .02, .066))):
        P = [V(x + q * math.cos(TAU * k / 48), y + v, z + q * math.sin(TAU * k / 48)) for k in range(49)]; K.tube(g, P + [P[1]], t, c, 14, 1, lambda j: 1 + .03 * math.cos(j * TAU / 6), False)
    K.lathe(g, V(x, y, z), [(r - .01, .10), (r * .7, .125), (r * .3, .13), (0, .13)], "bl_niebieska", 40, 3)
    for k in range(8):                                                     # szwy na macie
        a = TAU * k / 8; K.tube(g, [V(x + q * math.cos(a), y + .128 - (.022 if q > .6 else 0), z + q * math.sin(a)) for q in (.16, .35, r - .06)], .008, "bl_biala", 6, 2)
    K.lathe(g, V(x, y + .12, z), [(.17, 0), (.18, .02), (.15, .06), (.085, .09), (.075, .20), (.10, .22), (.10, .25), (0, .26)], "chrom", 28, 3)
    for k in range(7):                                                     # miech na sprężynie
        K.lathe(g, V(x, y + .20 + k * .022, z), [(.092, 0), (.112, .011), (.092, .022)], "bl_czarna", 24, 2)


def rodeo_couch(g):
    """Kanapa z rogami, lejcami i siodłem; oś ruchu w (0, 0, 0), przód +Z."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); y = .06
    S(-.50, .50, y - .05, y + .09, -.24, .26, "drewno_mahon", .02)
    for u in (-.235, .235):
        body(g, lambda a, b, c, u=u: V(u + c, y + b, a), [(-.20, .13, .05, .19), (-.14, .145, .075, .225), (.10, .145, .078, .228), (.24, .135, .066, .222), (.295, .125, .030, .19)], "bl_czerwona", 22, .45, 4)
        body(g, lambda a, b, c, u=u: V(u + c, y + .20 + a, -.235 + b - a * .22), [(-.02, 0, .05, .18), (.06, .01, .075, .222), (.26, .01, .078, .225), (.37, 0, .060, .20), (.415, -.01, .02, .12)], "bl_czerwona", 22, .45, 4)
    for s in (-1, 1):                                                      # poręcze-walce
        body(g, lambda a, b, c, s=s: V(s * .53 + c, y + .14 + b, a), [(-.27, 0, .10, .055), (-.24, 0, .15, .085), (.24, .01, .155, .088), (.29, .01, .12, .062)], "bl_czerwona", 22, .6, 4); K.lathe(g, V(s * .53, y + .22, .292), [(.072, 0), (.066, .010), (.030, .016), (0, .017)], "zloto", 22, 2, V(0, 0, 1))
        P = [V(s * .17, y + .60, -.32), V(s * .30, y + .66, -.31), V(s * .42, y + .78, -.27), V(s * .43, y + .92, -.23)]; K.tube(g, P, [.048, .042, .028, .006], "kosc", 16, 6, lambda i: 1 + .05 * math.sin(i * 1.7)); K.tube(g, [P[0], P[0] + V(s * .03, .012, 0)], .055, "drewno_ciemne", 14, 2)
    S(-.18, .18, y + .56, y + .625, -.365, -.275, "drewno_ciemne", .025)
    n = 18                                                                 # siodło w łaty
    K.skin(g, [[V(-.26 + .52 * i / n, y + .232 + .055 * math.cos((i / n - .5) * math.pi) + .055 * (2 * j / 10 - 1) ** 4, -.16 + .36 * j / 10) for i in range(n + 1)] for j in range(11)], lambda i, j: "futro" if False else "drewno_ciemne" if (i * 3 + j) % 7 else "tk_braz", False, V(0, -5, 0))
    K.lathe(g, V(0, y + .29, .15), [(.020, 0), (.018, .06), (.036, .075), (.036, .092), (0, .098)], "zloto", 18, 3)
    for s in (-1, 1):
        K.tube(g, [V(s * .03, y + .37, .15), V(s * .16, y + .40, .02), V(s * .24, y + .60, -.24)], .009, "drewno_jasne", 8, 6); K.tube(g, [V(s * .27, y + .22, .05), V(s * .60, y + .16, .08), V(s * .64, y - .03, .10)], .010, "drewno_ciemne", 7, 4); q = [V(s * .64 + .001, y - .03 - .055 + .055 * math.cos(t), .10 + .045 * math.sin(t)) for t in (TAU * k / 14 for k in range(15))]; K.tube(g, q, .008, "chrom", 8, 1, None, False)
    for i in range(9):                                                     # frędzle
        u = -.40 + i * .10; K.tube(g, [V(u, y - .04, .262), V(u + .006, y - .13 - .02 * (i % 2), .272)], .007, "zolty", 7, 2)


def rodeo_desk(g, x, z, y, yaw=0.0):
    P = frame((x, y, z), yaw); S = boxer(g, P); K.lathe(g, P(0, 0, 0), [(0, 0), (.13, 0), (.13, .015), (.03, .035), (.028, .74), (0, .75)], "bl_czarna", 24, 2); g.soft_hexa([[[P(a, .74 + b * .12 + (.07 if c < 0 else 0) * 1, c) for c in (-.11, .12)] for b in (0, 1)] for a in (-.17, .17)], "@bl_czerwona", b=.018)
    K.tube(g, [P(-.05, .88, 0), P(-.07, 1.02, .03)], .010, "chrom", 10, 2); g.ball(*P(-.072, 1.04, .034), .030, .030, .030, "bl_czarna", 16, 10); g.ball(*P(.09, .895, .02), .020, .014, .020, "neon", 12, 8)


# --- bar -----------------------------------------------------------------------------------------------------

BOTTLES = {"wodka": [(0, 0), (.034, 0), (.037, .008), (.037, .150), (.030, .175), (.013, .200), (.013, .255), (.016, .257), (.016, .280), (0, .282)], "wino": [(0, 0), (.032, 0), (.035, .008), (.035, .140), (.024, .185), (.0125, .215), (.0125, .275), (.015, .277), (.015, .300), (0, .301)],
           "likier": [(0, 0), (.044, 0), (.050, .012), (.052, .060), (.040, .115), (.016, .150), (.014, .195), (.022, .200), (.024, .225), (.016, .240), (0, .242)], "kwadrat": [(0, 0), (.040, 0), (.043, .008), (.043, .130), (.036, .148), (.014, .158), (.014, .185), (.020, .187), (.020, .215), (0, .217)],
           "karafka": [(0, 0), (.050, 0), (.058, .014), (.050, .070), (.024, .120), (.016, .165), (.022, .190), (.014, .192), (.026, .215), (.018, .240), (0, .246)], "piersiowka": [(0, 0), (.036, 0), (.040, .010), (.034, .050), (.040, .100), (.030, .150), (.013, .175), (.013, .230), (.017, .232), (.017, .250), (0, .252)]}


def bottle(g, x, y, z, kind, slot, k=1.0, label="papier", cap="zloto", n=16):
    p = [(a * k, b * k) for a, b in BOTTLES[kind]]; K.lathe(g, V(x, y, z), p[:-3], slot, n, 2); K.lathe(g, V(x, y, z), p[-4:], cap, max(8, n - 6), 1); r = max(a for a, b in p) + .0014; b = {"likier": .05, "karafka": .016}.get(kind, .045) * k; K.lathe(g, V(x, y, z), [(r, b), (r, b + .062 * k)] if kind not in ("likier", "karafka", "piersiowka") else [(r * .99, b), (r * .995, b + .02 * k), (r * .97, b + .035 * k)], label, n, 1, (0, 1, 0), False)


def glass(g, x, y, z, h=.11, fill=0.0, drink="pomarancz", kind="szklanka"):
    if kind == "szklanka":
        K.lathe(g, V(x, y, z), [(0, 0), (.028, 0), (.031, .006), (.036, h), (.0335, h), (.028, .012), (0, .011)], "sloik", 18, 1)
        if fill:
            K.lathe(g, V(x, y, z), [(0, .012), (.0275, .012), (.0275 + .006 * fill, .012 + (h - .03) * fill), (0, .013 + (h - .03) * fill)], drink, 16, 1)
    else:                                                                  # koktajlowy
        K.lathe(g, V(x, y, z), [(0, 0), (.034, 0), (.034, .003), (.006, .010), (.004, .080), (.010, .088), (.052, .140), (.050, .140), (.008, .092), (0, .091)], "sloik", 20, 2); K.lathe(g, V(x, y, z), [(0, .094), (.010, .096), (.042, .129), (0, .130)], drink, 18, 1)


def bar(g, x0, x1, z0, z1, y, h=1.08):
    """Kontuar: pikowany fiolet w złotych ramach, gruby zaokrąglony blat, reling pod nogi, nalewaki, kasa, słoik na napiwki, misa koktajlu na sześć słomek."""
    n = 26; cz = z1 - .30; R = (x1 - x0) / 2 + .06; cx = (x0 + x1) / 2
    ring = [V(x0 - .10, 0, z0), V(x0 - .10, 0, cz)] + [V(cx - (R + .04) * math.cos(t), 0, cz + (z1 + .08 - cz) * math.sin(t)) for t in (math.pi * i / n for i in range(1, n))] + [V(x1 + .06, 0, cz), V(x1 + .06, 0, z0)]; c = V(cx, 0, (z0 + cz) / 2)
    K.skin(g, [[V(c[0] + (p[0] - c[0]) * q, y + v, c[2] + (p[2] - c[2]) * q) for p in ring] for q, v in ((.4, h - .070), (.965, h - .070), (.99, h - .062), (1, h - .045), (1, h - .018), (.99, h - .004), (.965, h), (.4, h), (.01, h))], "drewno_mahon", True, V(c[0], y + h - .035, c[2]))
    f = Facade(g, V(x0 + .05, y, (z0 + z1) / 2), V(-1, 0, 0), 1, 0, 2, "@tk_fiolet"); L = z1 - z0; hexa(g, x0 + .05, x1 - .02, y, y + h - .06, z0, cz + .02, "@bl_czarna", .006); K.lathe(g, V(cx - .02, y, cz), [(R - .10, 0), (R - .10, h - .065)], "bl_czarna", 40, 1, (0, 1, 0), False)
    m = 7; w = (L - .28) / m
    for i in range(m):                                                     # panele: złota rama, pikowanie
        u = -L / 2 + .24 + w * i; F.rb(f, u + .010, u + w - .010, .17, .97, -.004, .014, "@zloto", .008)
        for a in range(2):
            for b in range(4):
                p, q = u + .030 + a * (w - .06) / 2, .19 + b * .19; F.rb(f, p + .002, p + (w - .06) / 2 - .002, q + .002, q + .188, .008, .048, "@tk_lila", .034)
        for b in range(1, 4):
            g.ball(*f.P(u + w / 2, .19 + b * .19, .026), .011, .011, .008, "zloto", 10, 7)
    F.rb(f, -L / 2 + .22, L / 2, .985, 1.005, 0, .050, "@neon", .004); F.rb(f, -L / 2 + .22, L / 2, 0, .13, -.01, .006, "@bl_czarna", .006)
    K.tube(g, [V(x0 - .13, y + .20, z0 + .06), V(x0 - .13, y + .20, cz), V(cx - .18, y + .20, z1 + .10), V(cx + .10, y + .20, z1 + .10)], .021, "zloto", 14, 8)
    for z in (z0 + .28, -1.45, -.62, cz):
        K.tube(g, [V(x0 - .13, y + .20, z), V(x0 - .02, y + .20, z), V(x0 + .04, y + .17, z)], .013, "zloto", 10, 3)
    T = y + h; r = random.Random(4)
    hexa(g, 6.60, 6.90, T, T + .010, -1.98, -1.22, "@stal", .004); K.tube(g, [V(6.76, T, -1.86), V(6.76, T + .30, -1.86), V(6.76, T + .34, -1.80), V(6.76, T + .34, -1.40), V(6.76, T + .30, -1.34), V(6.76, T, -1.34)], .030, "zloto", 18, 6)          # brama z trzema kranami
    for i, (z, c) in enumerate(((-1.80, "bl_czerwona"), (-1.60, "zolty"), (-1.40, "bl_niebieska"))):
        K.tube(g, [V(6.76, T + .34, z), V(6.66, T + .34, z), V(6.63, T + .30, z), V(6.63, T + .24, z)], [.016, .015, .012, .009], "chrom", 12, 5); K.lathe(g, V(6.73, T + .36, z), [(.010, 0), (.012, .02), (.024, .07), (.022, .16), (.012, .19), (0, .195)], c, 16, 3, (-.2, 1, 0)); K.lathe(g, V(6.73, T + .46, z), [(.0245, 0), (.025, .004), (.0245, .012)], "zloto", 16, 1, (-.2, 1, 0))
    P = frame((6.72, T, -.12), 90); S = boxer(g, P); S(-.19, .19, 0, .13, -.17, .15, "zloto", .02); g.soft_hexa([[[P(a, .12 + b * (.21 if c < 0 else .05), c) for c in (-.17, .13)] for b in (0, 1)] for a in (-.185, .185)], "@zloto", b=.02); S(-.13, .13, .33, .42, -.17, -.10, "drewno_mahon", .012); S(-.11, .11, .345, .405, -.101, -.094, "papier", .002)          # kasa
    for a in range(5):
        for b in range(3):
            K.lathe(g, P(-.13 + a * .065, .185 + b * .055, .085 - b * .083), [(.004, -.02), (.004, .012), (.020, .014), (.022, .020), (.018, .026), (0, .027)], "bl_biala" if (a + b) % 4 else "bl_czerwona", 12, 1, P(0, 1, .5) - P(0, 0, 0))
    o = V(6.62, T, .30); K.lathe(g, o, [(0, 0), (.062, 0), (.070, .010), (.072, .13), (.058, .155), (.058, .175), (.054, .175), (.066, .128), (.064, .012), (0, .010)], "sloik", 26, 2)               # napiwki
    for i in range(34):
        a, q, v = r.uniform(0, TAU), .055 * math.sqrt(r.random()), .014 + .055 * r.random(); K.lathe(g, o + V(q * math.cos(a), v, q * math.sin(a)), [(0, 0), (.011, 0), (.011, .003), (0, .003)], r.choice(("zloto", "zloto", "chrom")), 10, 1, (r.uniform(-.5, .5), 1, r.uniform(-.5, .5)))
    g.soft_hexa([[[o + V(-.02 + a * .045 + b * .01, .05 + b * .14, -.01 + c * .002 + a * .012) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@tk_zielen", b=.001)
    o = V(6.74, T, -.78); K.lathe(g, o, [(0, 0), (.075, 0), (.078, .006), (.020, .020), (.018, .055), (.07, .075), (.135, .130), (.150, .190), (.138, .235), (.130, .235), (.140, .190), (.125, .135), (.06, .085), (0, .080)], "sloik", 34, 3); K.lathe(g, o, [(0, .084), (.06, .090), (.122, .137), (.136, .188), (.134, .205), (0, .207)], "bl_roz", 30, 2)          # akwarium koktajlu
    for i in range(6):
        a = TAU * i / 6 + .3; K.tube(g, [o + V(.04 * math.cos(a), .10, .04 * math.sin(a)), o + V(.13 * math.cos(a), .27, .13 * math.sin(a)), o + V(.17 * math.cos(a), .31, .17 * math.sin(a)), o + V(.21 * math.cos(a), .312, .21 * math.sin(a))], .0055, ("bl_czerwona", "zolty", "bl_mieta")[i % 3], 7, 4)
    for i in range(5):
        a = r.uniform(0, TAU); q = r.uniform(.02, .09); g.soft_hexa([[[o + V(q * math.cos(a) + .017 * s, .200 + .016 * t, q * math.sin(a) + .017 * w) for w in (-1, 1)] for t in (-1, 1)] for s in (-1, 1)], "@bl_blekit", b=.006)
    K.lathe(g, o + V(.142, .235, 0), [(.036, 0), (.036, .008), (.028, .008), (.028, 0)], "pomarancz", 18, 1, (.2, .2, 1), False)
    K.lathe(g, V(6.92, T, -1.02), [(0, 0), (.036, 0), (.040, .01), (.047, .13), (.047, .16), (.040, .185), (.024, .21), (.020, .235), (0, .24)], "chrom", 24, 3)                                     # shaker
    for x, z, k, q, c in ((6.60, -.45, "koktajl", 0, "bl_czerwona"), (6.55, -2.22, "szklanka", .5, "pomarancz"), (6.80, -2.30, "szklanka", .15, "zolty"), (6.90, .02, "szklanka", .8, "bursztyn"), (6.56, -1.08, "koktajl", 0, "bl_mieta")):
        glass(g, x, T, z, .11, q or .5, c, k)
    for i in range(3):
        K.lathe(g, V(6.92, T + i * .001, -2.05 + i * .13), [(0, 0), (.046, 0), (.046, .004), (0, .004)], ("tk_bordo", "tk_krem", "tk_bordo")[i], 20, 1)
    hexa(g, 6.60, 6.72, T, T + .05, .06 - .07, .06 + .05, "@bl_biala", .006)
    for v in (.12, .52):                                                   # zaplecze baru: półki, zlew, lodówka z puszkami
        hexa(g, x1 - .30, x1 - .03, y + v, y + v + .02, z0 + .05, cz, "@drewno_mahon", .004)
    for i in range(16):
        z = z0 + .15 + i * .145; K.lathe(g, V(x1 - .14, y + .54, z), [(0, 0), (.028, 0), (.031, .006), (.031, .10), (.027, .108), (0, .108)], ("bl_czerwona", "zolty", "bl_niebieska", "bl_mieta")[i % 4], 14, 1) if i % 5 else K.lathe(g, V(x1 - .14, y + .54, z), [(0, 0), (.05, 0), (.075, .03), (.080, .09), (.074, .09), (.06, .03), (0, .02)], "bl_biala", 18, 2)


def shelves(g, x0, x1, z0, z1, y):
    """Ściana flaszek: mahoniowy ołtarz z łukami, lustrem i półkami podświetlonymi neonem."""
    hexa(g, x0, x1, y, y + .92, z0, z1, "@bl_czarna", .008); hexa(g, x0 - .04, x1, y + .915, y + .965, z0, z1 + .03, "@drewno_mahon", .014); m = 3; w = (z1 - z0) / m; r = random.Random(21); kinds = list(BOTTLES); cols = ("tk_zielen", "drewno_ciemne", "bl_niebieska", "bl_czerwona", "bursztyn", "bl_biala", "tk_fiolet", "pomarancz", "bl_mieta")
    for i in range(m):                                                     # drzwiczki
        a = z0 + w * i; f = Facade(g, V(x0, y, a + w / 2), V(-1, 0, 0), 1, 0, 1, "@bl_czarna"); F.rb(f, -w / 2 + .03, w / 2 - .03, .06, .86, 0, .016, "@drewno_mahon", .008); F.rb(f, -w / 2 + .09, w / 2 - .09, .12, .80, .014, .024, "@bl_czarna", .010); g.ball(*f.P(w / 2 - .06, .46, .030), .013, .013, .013, "zloto", 12, 8)
    g.poly([V(x1 - .012, y + .97, z0 + .02), V(x1 - .012, y + .97, z1 - .02), V(x1 - .012, y + 2.62, z1 - .02), V(x1 - .012, y + 2.62, z0 + .02)], "@lustro", V(-1, 0, 0))
    for i in range(m + 1):
        z = z0 + w * i + (.03 if i == 0 else -.03 if i == m else 0); hexa(g, x0 + .02, x1, y + .96, y + 2.62, z - .030, z + .030, "@drewno_mahon", .010); K.lathe(g, V(x0 + .02, y + .965, z), [(.030, 0), (.036, .02), (.022, .05), (.024, .80), (.022, 1.50), (.036, 1.55), (.030, 1.58)], "zloto", 16, 2)
    for i in range(m):                                                     # łuki u góry
        a, b = z0 + w * i + .03, z0 + w * (i + 1) - .03; c = (a + b) / 2; q = (b - a) / 2; K.tube(g, [V(x0 + .03, y + 2.40 + .17 * math.sin(math.pi * k / 16), c - q * math.cos(math.pi * k / 16)) for k in range(17)], .020, "zloto", 12, 1)
    hexa(g, x0 - .05, x1, y + 2.60, y + 2.69, z0, z1 + .04, "@drewno_mahon", .018); hexa(g, x0 - .09, x1, y + 2.69, y + 2.73, z0, z1 + .07, "@zloto", .010); K.lathe(g, V(x0 - .02, y + 2.73, (z0 + z1) / 2), [(0, 0), (.09, 0), (.095, .02), (.05, .05), (.075, .10), (.05, .15), (0, .17)], "zloto", 24, 3)
    for j, v in enumerate((.965, 1.47, 1.96)):
        if j:
            hexa(g, x0 + .03, x1, y + v - .028, y + v, z0 + .04, z1 - .04, "@drewno_mahon", .008); hexa(g, x0 + .026, x0 + .036, y + v - .024, y + v - .008, z0 + .06, z1 - .06, ("@neon", "@neon_cyjan", "@neon_fiolet")[j], .002)
        z = z0 + .10
        while z < z1 - .08:
            if min(abs(z - (z0 + w * i)) for i in range(m + 1)) > .075 and r.random() < .90:
                bottle(g, x1 - r.uniform(.11, .19), y + v, z, r.choice(kinds), r.choice(cols), r.uniform(1.0, 1.28), r.choice(("papier", "bl_biala", "bl_czarna", "zolty", "bl_czerwona")), r.choice(("zloto", "bl_czarna", "chrom", "drewno_jasne")), 14)
            z += r.uniform(.115, .150)


# --- szatnia -------------------------------------------------------------------------------------------------

def coat(g, o, slot, yaw=0.0, k=1.0, furry=False, tail=.98):
    """Płaszcz na wieszaku: kołnierz, rękawy, guziki, zagniecenia; o = drążek nad wieszakiem."""
    P = frame(o, yaw, k); n = 26; prof = K.cat([(-.10, .050, .036, 0), (-.13, .13, .060, 0), (-.18, .205, .075, 0), (-.40, .195, .085, .004), (-.62, .205, .092, .006), (-.82, .228, .098, .004), (-tail, .240, .100, 0), (-tail - .02, .225, .088, 0)], 4); w = lambda t, y: 1 + (.035 + .05 * max(0, -y - .4)) * math.sin(7 * t + y * 3)
    K.skin(g, [[P(a * w(t, y) * math.cos(t), y, c + b * w(t, y) * math.sin(t)) for t in (TAU * j / n for j in range(n))] for y, a, b, c in prof], slot, True, None, True)
    for s in (-1, 1):
        K.tube(g, [P(s * .175, -.17, 0), P(s * .235, -.32, .012), P(s * .245, -.50, .030), P(s * .238, -.66, .050)], [.056, .054, .050, .054], slot, 16, 5); K.lathe(g, P(s * .238, -.66, .050), [(.0555, -.045), (.058, -.02), (.0555, .0)], "bl_biala" if furry else "drewno_ciemne", 16, 1, P(0, 1, -.1) - P(0, 0, 0))
        g.soft_hexa([[[P(s * (.012 + .10 * a), -.115 - .20 * b + .05 * a, .074 + .012 * c - .012 * a) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@" + ("bl_biala" if furry else slot), b=.005)
    for i in range(4):
        K.lathe(g, P(.028, -.40 - i * .13, .090 + .006 * i), [(.014, 0), (.013, .005), (0, .006)], "zloto", 12, 1, P(0, 0, 1) - P(0, 0, 0))
    if furry:
        r = random.Random(3)
        for i in range(26):
            t = math.pi * (i / 25) ; K.strand(g, P(.11 * math.cos(t), -.13 - .05 * math.sin(t), .055 + .03 * math.sin(t)), P(math.cos(t), .3 - r.random(), .8) - P(0, 0, 0), .07, .016, "bl_biala", .5, None, 5)
    hanger(g, o, yaw, k)


def hanger(g, o, yaw=0.0, k=1.0):
    P = frame(o, yaw, k); K.tube(g, [P(0, -.10, 0), P(0, -.03, 0), P(.020, .008, 0), P(.004, .028, 0), P(-.016, .014, 0)], .0042, "chrom", 7, 5); K.tube(g, [P(-.19, -.155, 0), P(-.10, -.115, 0), P(0, -.092, 0), P(.10, -.115, 0), P(.19, -.155, 0)], [.008, .011, .013, .011, .008], "drewno_jasne", 10, 4); K.tube(g, [P(-.185, -.158, 0), P(.185, -.158, 0)], .005, "drewno_jasne", 7, 2)


def coat_rail(g, X0, z0, z1, y):
    x = X0 + .34
    for z in (z0, z1):
        K.tube(g, [V(X0 + .01, y + 1.74, z), V(x - .06, y + 1.74, z), V(x, y + 1.74, z + (.05 if z == z0 else -.05))], .017, "zloto", 12, 5); K.lathe(g, V(X0, y + 1.74, z), [(.045, 0), (.045, .010), (.020, .020), (0, .021)], "zloto", 20, 2, (1, 0, 0))
    K.tube(g, [V(x, y + 1.74, z0 + .04), V(x, y + 1.74, z1 - .04)], .017, "zloto", 14, 2); r = random.Random(5)
    for i, (c, t, q) in enumerate((("tk_musztarda", .98, False), ("tk_bordo", .80, True), ("tk_granat", 1.05, False))):
        coat(g, (x, y + 1.735, z0 + .30 + i * .30), c, 90 + r.uniform(-14, 14) - 90, 1.0, q, t)
    for i in range(5):
        hanger(g, (x, y + 1.735, z0 + 1.16 + i * .085), r.uniform(-16, 16))


def coat_desk(g, x0, x1, z0, z1, y):
    """Kontuar szatni: dzwonek, tablica z numerkami, słoik miętówek, rolka biletów."""
    h = .98; hexa(g, x0 + .02, x1 - .02, y, y + h - .04, z0 + .02, z1 - .02, "@drewno_mahon", .012); hexa(g, x0 - .02, x1 + .03, y + h - .045, y + h, z0 - .02, z1 + .02, "@bl_czarna", .014); f = Facade(g, V(x1 - .02, y, (z0 + z1) / 2), V(1, 0, 0), 1, 0, 1, "@zloto"); w = (z1 - z0) / 2 - .05
    F.rb(f, -w, w, .10, .86, -.004, .012, "@zloto", .008); F.rb(f, -w + .03, w - .03, .13, .83, .008, .030, "@tk_bordo", .022)
    o = V((x0 + x1) / 2 + .03, y + h, z0 + .16); K.lathe(g, o, [(0, 0), (.050, 0), (.053, .008), (.028, .018), (0, .020)], "bl_czarna", 22, 2); K.lathe(g, o + V(0, .018, 0), [(.046, 0), (.046, .010), (.036, .030), (.014, .041), (0, .043)], "zloto", 22, 3); g.ball(*(o + V(0, .067, 0)), .008, .009, .008, "zloto", 10, 7)
    t = Facade(g, V(x0 + .06, y + h, z1 - .28), K.unit(V(1, .18, 0)), 1, 0, 1, "@drewno_jasne"); F.rb(t, -.21, .21, 0, .34, -.012, .004, "@drewno_jasne", .008, True)                                       # tablica numerków
    for i in range(5):
        for j in range(3):
            if (i * 3 + j) % 7 == 3:
                continue
            u, v = -.16 + i * .08, .28 - j * .10; K.lathe(g, t.P(u, v + .025, .004), [(.004, 0), (.003, .014), (.006, .016), (0, .018)], "chrom", 8, 1, t.n); K.lathe(g, t.P(u, v - .008, .010), [(0, 0), (.024, 0), (.026, .003), (.024, .006), (0, .006)], ("zloto", "bl_czerwona", "zloto")[j], 16, 1, t.n)


def lost_box(g, x, z, y):
    """LOST & FOUND: skrzynia, z której wystają: kalosz, peruka, proteza, puchar, parasolka i czyjaś sztuczna szczęka na wierzchu."""
    S = lambda a, b, c, d, e, f, sl, k=.008: hexa(g, x + a, x + b, y + c, y + d, z + e, z + f, "@" + sl, k); w, d, h = .36, .22, .34
    for v in (.02, .13, .24):
        S(-w, w, v, v + .095, -d, -d + .02, "drewno_jasne"); S(-w, w, v, v + .095, d - .02, d, "drewno_jasne"); S(-w, -w + .02, v, v + .095, -d, d, "drewno_jasne"); S(w - .02, w, v, v + .095, -d, d, "drewno_jasne")
    for a in (-1, 1):
        for b in (-1, 1):
            S(*sorted((a * w, a * (w - .035))), 0, h + .02, *sorted((b * d, b * (d - .035))), "drewno_ciemne", .006)
    K.pile(g, x - w + .02, x + w - .02, z - d + .02, z + d - .02, lambda u, v: y + .24 + .06 * math.sin(u * 7 + 1) * math.sin(v * 5 + .5) + .03 * math.sin(u * 17), "tk_granat", 14, 12)
    K.tube(g, [V(x - .22, y + .20, z), V(x - .23, y + .42, z - .02), V(x - .24, y + .52, z - .03)], [.055, .052, .060], "zolty", 18, 5); body(g, lambda a, b, c: V(x - .24 + a * .9, y + .56 + b, z - .03 + c), [(-.05, 0, .045, .05), (.02, .005, .05, .055), (.10, -.012, .036, .048), (.15, -.020, .018, .030)], "zolty", 18, .7, 3)        # kalosz do góry nogami
    g.ball(x - .02, y + .36, z + .04, .10, .075, .095, "tk_pomarancz", 20, 13); r = random.Random(6)
    for i in range(40):                                                     # peruka
        t, q = r.uniform(0, TAU), r.uniform(.1, 1.2); K.strand(g, V(x - .02 + .09 * math.sin(q) * math.cos(t), y + .36 + .072 * math.cos(q), z + .04 + .09 * math.sin(q) * math.sin(t)), V(math.sin(q) * math.cos(t), .5, math.sin(q) * math.sin(t)), .085, .014, "tk_pomarancz", .9, None, 5)
    K.tube(g, [V(x + .17, y + .22, z - .08), V(x + .20, y + .50, z - .10), V(x + .215, y + .66, z - .105), V(x + .185, y + .70, z - .10), V(x + .160, y + .67, z - .095)], .011, "drewno_mahon", 10, 6); K.lathe(g, V(x + .175, y + .26, z - .083), [(.020, 0), (.034, .05), (.026, .20), (.013, .24)], "bl_czerwona", 16, 3, (.09, 1, -.07))      # parasolka
    K.lathe(g, V(x + .25, y + .26, z + .08), [(0, 0), (.035, 0), (.036, .01), (.012, .03), (.012, .06), (.045, .09), (.052, .15), (.046, .15), (.036, .095), (0, .09)], "zloto", 20, 3)
    for s, v in ((1, .010), (-1, .040)):                                     # szczęka na poręczy skrzyni
        P = [V(x + .10 + .034 * math.cos(t), y + h + .015 + v, z + d - .03 - .036 * math.sin(t)) for t in (math.pi * k / 12 for k in range(13))]; K.tube(g, P, .010, "bl_roz", 8, 1)
        for k in range(1, 12):
            g.ball(*(P[k] + V(0, s * .010, 0)), .0055, .009, .0055, "bl_biala", 7, 5)
    g.boxes.append(("Znalezione", x - w, x + w, y, y + h, z - d, z + d))


# --- drobiazgi -----------------------------------------------------------------------------------------------

def smoker(g, x, z, y, yaw=0.0):
    """Dymiarka: pudło na pałąku, dysza, bak z zielonym płynem."""
    P = frame((x, y, z), yaw); S = boxer(g, P); S(-.15, .15, .06, .25, -.22, .16, "bl_czarna", .018); S(-.135, .135, .075, .235, .155, .172, "stal", .006); K.lathe(g, P(0, .155, .17), [(.050, 0), (.050, .015), (.030, .022), (.026, .055), (.018, .055), (.018, .02), (0, .02)], "chrom", 22, 1, P(0, 0, 1) - P(0, 0, 0))
    K.tube(g, [P(-.175, .15, -.02), P(-.175, .30, -.03), P(0, .34, -.03), P(.175, .30, -.03), P(.175, .15, -.02)], .012, "chrom", 10, 5)
    for s in (-1, 1):
        K.lathe(g, P(s * .15, .155, -.02), [(.026, 0), (.028, .02), (.018, .032), (0, .033)], "bl_czerwona", 16, 2, P(s, 0, 0) - P(0, 0, 0)); S(*sorted((s * .16, s * .12)), 0, .07, -.18, .12, "guma", .008)
    K.lathe(g, P(0, .25, -.12), [(0, 0), (.062, 0), (.066, .01), (.066, .085), (.050, .10), (.020, .108), (.020, .125), (0, .126)], "bl_mieta", 22, 2)
    for i in range(5):
        S(-.11 + i * .046, -.085 + i * .046, .247, .254, .02, .12, "stal", .001)


def dispenser(g, f, w=.60, h=.84):
    """REGRET-O-MAT: czerwona szafka z podajnikiem (front dokleja dom)."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .20, "@bl_czerwona", .035); F.rb(f, -w / 2 + .03, w / 2 - .03, .20, h - .03, .194, .206, "@chrom", .006); F.rb(f, -.16, .16, .045, .155, .19, .212, "@chrom", .010); F.rb(f, -.13, .13, .062, .140, .206, .214, "@czarny", .006); K.lathe(g, f.P(.225, .10, .20), [(.022, 0), (.022, .008), (.010, .012), (.010, .022), (0, .024)], "zloto", 16, 1, f.n)
    for i in range(3):                                                      # paczki, które nie spadły
        F.rb(f, -.10 + i * .07, -.05 + i * .07, .050, .085 + .01 * i, .200, .235, ("@bl_mieta", "@zolty", "@bl_biala")[i], .005)


def dryer(g, f):
    """Suszarka do rąk z lat, gdy dmuchała."""
    n = 24; se = lambda t: np.sign(t) * abs(t) ** .55; K.skin(g, [[f.P(a * se(math.cos(t)), .17 + b * se(math.sin(t)), d) for t in (TAU * j / n for j in range(n))] for a, b, d in ((.145, .165, 0), (.150, .170, .03), (.145, .165, .10), (.115, .135, .145), (.05, .06, .158), (.001, .001, .159))], "bl_biala", True, f.P(0, .17, .02)); K.tube(g, [f.P(0, .04, .08), f.P(0, -.03, .10), f.P(0, -.05, .15)], [.040, .038, .034], "chrom", 18, 4); K.lathe(g, f.P(0, .20, .155), [(.032, 0), (.032, .010), (.024, .018), (0, .019)], "chrom", 20, 2, f.n)


def still(g, x, z, y):
    """Bimbrownia: miedziany kocioł na palniku, wężownica w beczce, kapiący kranik i butla z domieszką kapcia."""
    for t in (.5, 2.6, 4.7):
        K.tube(g, [V(x + .10 * math.cos(t), y + .30, z + .10 * math.sin(t)), V(x + .19 * math.cos(t), y, z + .19 * math.sin(t))], .013, "bl_czarna", 9, 2)
    K.lathe(g, V(x, y + .10, z), [(0, 0), (.07, 0), (.075, .02), (.06, .05), (0, .05)], "zeliwo", 20, 2)
    for i in range(9):                                                      # płomyki
        a = TAU * i / 9; K.lathe(g, V(x + .05 * math.cos(a), y + .15, z + .05 * math.sin(a)), [(.010, 0), (.014, .02), (.006, .05), (0, .075)], "neon_cyjan", 8, 2)
    K.lathe(g, V(x, y + .30, z), [(0, 0), (.13, .005), (.20, .05), (.225, .15), (.205, .26), (.13, .34), (.075, .39), (.07, .44), (.10, .49), (.085, .56), (.04, .60), (0, .605)], "sk_braz", 34, 4)
    for v, r in ((.14, .228), (.30, .175), (.43, .076)):
        K.tube(g, [V(x + r * math.cos(TAU * k / 28), y + .30 + v, z + r * math.sin(TAU * k / 28)) for k in range(30)], .007, "zloto", 8, 1, None, False)
    for i in range(12):
        a = TAU * i / 12; g.ball(x + .222 * math.cos(a), y + .485, z + .222 * math.sin(a), .008, .008, .008, "zloto", 8, 6)
    f = Facade(g, V(x, y + .62, z + .175), V(0, .35, 1) / np.linalg.norm((0, .35, 1)), 1, 0, 1, "@zloto"); K.lathe(g, f.P(0, .02, 0), [(.045, 0), (.047, .012), (.040, .020), (0, .021)], "zloto", 22, 2, f.n); K.lathe(g, f.P(0, .02, .020), [(.037, 0), (0, .001)], "bl_biala", 20, 1, f.n); F.rb(f, -.002, .024, .018, .022, .021, .024, "@bl_czerwona", .0005)
    bx = x + .62; K.tube(g, [V(x, y + .90, z), V(x + .02, y + 1.02, z), V(x + .20, y + 1.08, z), V(x + .46, y + 1.02, z), V(bx - .10, y + .80, z)], [.034, .030, .024, .018, .015], "sk_braz", 14, 6)
    K.lathe(g, V(bx, y, z), [(0, 0), (.165, 0), (.185, .10), (.195, .30), (.185, .50), (.168, .60), (.155, .60), (.170, .50), (0, .49)], "drewno_jasne", 30, 3)
    for v, r in ((.09, .188), (.48, .190)):
        K.tube(g, [V(bx + r * math.cos(TAU * k / 28), y + v, z + r * math.sin(TAU * k / 28)) for k in range(30)], .011, "stal", 8, 1, None, False)
    K.tube(g, [V(bx + .10 * math.cos(t + math.pi), y + .80 - t * .016, z + .10 * math.sin(t + math.pi)) for t in (i * .45 for i in range(48))], .013, "sk_braz", 10, 1); K.lathe(g, V(bx, y, z), [(.166, .54), (.10, .545), (0, .545)], "woda", 26, 1)
    K.tube(g, [V(bx + .15, y + .22, z + .08), V(bx + .23, y + .22, z + .12), V(bx + .25, y + .18, z + .13)], .012, "sk_braz", 10, 4); o = V(bx + .25, y, z + .13); K.lathe(g, o, [(0, 0), (.060, 0), (.068, .012), (.060, .08), (.022, .12), (.020, .15), (.026, .152), (.026, .160), (.020, .160), (.018, .12), (0, .02)], "sloik", 22, 3); K.lathe(g, o, [(0, .012), (.060, .014), (.056, .055), (0, .056)], "bl_mieta", 20, 1); g.ball(*(o + V(.0, .172, 0)), .005, .008, .005, "bl_mieta", 8, 6)
    for i, (a, b, k) in enumerate(((-.36, .16, "wodka"), (-.40, .02, "piersiowka"), (-.30, .28, "kwadrat"))):
        bottle(g, x + a, y, z + b, k, ("bl_biala", "tk_zielen", "bl_biala")[i], 1.15, "papier", "drewno_jasne")
    g.boxes += [("Bimber", x - .22, x + .22, y, y + .92, z - .22, z + .22), ("Bimber", bx - .19, bx + .19, y, y + .72, z - .19, z + .19)]


def crates(g, x, z, y):
    """Podest didżeja: dwie odwrócone skrzynki po piwie."""
    for s, c in ((-1, "bl_czerwona"), (1, "zolty")):
        cx = x + s * .150
        hexa(g, cx - .142, cx + .142, y + .355, y + .380, z - .19, z + .19, "@" + c, .008)
        for v in (0, .13, .26):
            for a, b, p, q in ((-.142, .142, -.19, -.172), (-.142, .142, .172, .19), (-.142, -.124, -.19, .19), (.124, .142, -.19, .19)):
                hexa(g, cx + a, cx + b, y + v, y + v + .095, z + p, z + q, "@" + c, .006)
        for a in (-.128, .128):
            for b in (-.176, .176):
                hexa(g, cx + a - .014, cx + a + .014, y, y + .36, z + b - .014, z + b + .014, "@" + c, .005)


def wet_sign(g, x, z, y, yaw=0.0):
    """Rozkładany stojak; zwraca dwie ścianki na napis."""
    P = frame((x, y, z), yaw); out = []
    for s in (-1, 1):
        g.soft_hexa([[[P(a * (.15 - .03 * b), .02 + b * .62, s * (.17 * (1 - b) + .012) + s * c * .014) for c in (0, 1)] for b in (0, 1)] for a in (-1, 1)], "@zolty", b=.008); out.append(Facade(g, P(0, .02, s * .198), K.unit(P(0, .27, s) - P(0, 0, 0)), 1, 0, 1, "@zolty"))
    K.tube(g, [P(-.05, .64, 0), P(-.03, .69, 0), P(.03, .69, 0), P(.05, .64, 0)], .010, "bl_czarna", 9, 4); g.boxes.append(("Stojak", x - .15, x + .15, y, y + .64, z - .19, z + .19)); return out


def ticker(g, x, y, z, w=1.30):
    """Wyświetlacz combo na kratownicy (cyfry: scripts/houses/dance_floor.gd)."""
    hexa(g, x - w / 2, x + w / 2, y, y + .30, z - .06, z + .06, "@bl_czarna", .014)
    for s in (-1, 1):
        hexa(g, x - w / 2 + .03, x + w / 2 - .03, y + .03, y + .27, *sorted((z + s * .058, z + s * .066)), "@czarny", .004)
        K.tube(g, [V(x + s * .5, y + .30, z), V(x + s * .5, y + .44, z)], .008, "chrom", 8, 2)


def headphones(g):
    """Słuchawki didżeja: środek głowy w (0, 0, 0), przód +Z."""
    K.tube(g, [V(.150 * math.cos(t), .02 + .165 * math.sin(t), 0) for t in (math.pi * k / 14 for k in range(15))], .016, "bl_czarna", 12, 2)
    for s in (-1, 1):
        K.lathe(g, V(s * .135, .0, 0), [(.052, -.012), (.062, .0), (.062, .018), (.050, .030), (.046, .044), (0, .046)], "bl_czarna", 24, 2, (s, 0, 0)); K.lathe(g, V(s * .135, 0, 0), [(.040, .044), (.040, .049), (0, .050)], "neon_cyjan", 22, 1, (s, 0, 0))
