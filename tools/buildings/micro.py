"""Klocki mikroapartamentów „The Hole Residences” (missions_city.mikro): ściana kapsuł i "udogodnienia" na korytarzu metr na dwanaście."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K

A = "mikro2"
TAU = math.tau
HW, HH, R_ = .425, .455, .15                 # połowa szerokości i wysokości wnętrza kapsuły, promień rogu
COLS, ROWS = (-1.5, -.5, .5, 1.5), (.665, 1.785)
DEEP = 1.70


def hexa(g, x0, x1, y0, y1, z0, z1, slot, b=.012):
    g.soft_hexa([[[V(a, p, q) for q in sorted((z0, z1))] for p in sorted((y0, y1))] for a in sorted((x0, x1))], slot, b=b)


def soft(f, u0, u1, v0, v1, d0, d1, slot, b=.03):
    """Miękka poduszka / koc w układzie ściany."""
    f.g.soft_hexa([[[f.P(u, v, d) for d in (d0, d1)] for v in (v0, v1)] for u in (u0, u1)], slot, b=b)


def loop(hw, hh, r, n=10):
    """Zaokrąglony prostokąt przeciwnie do zegara."""
    q = []
    for k, (a, b) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(n):
            t = TAU / 4 * (k + i / (n - 1)); q.append((a * (hw - r) + r * math.cos(t), b * (hh - r) + r * math.sin(t)))
    return q


def capsules(g, f, accents):
    """Osiem kapsuł sypialnych w dwóch rzędach: plastikowa ściana z okrągłymi rogami, uszczelki w kolorze lokatora, tunele, materace, drabinka."""
    H = loop(HW, HH, R_)
    for r, vc in enumerate(ROWS):
        for i, uc in enumerate(COLS):
            half = (.5, .56); edge = []
            for a, b in H:                                                  # płyta czołowa z otworem
                k = min(half[0] / max(abs(a), 1e-9), half[1] / max(abs(b), 1e-9)); edge.append((a * k, b * k))
            n = len(H); Q = lambda p, d: f.P(uc + p[0], vc + p[1], d)
            for j in range(n):
                q = (j + 1) % n; g.poly([Q(H[j], .02), Q(edge[j], .02), Q(edge[q], .02), Q(H[q], .02)], "@bl_biala", f.n)
            for c, sg in (((half[0], half[1]), (1, 1)), ((-half[0], half[1]), (-1, 1)), ((-half[0], -half[1]), (-1, -1)), ((half[0], -half[1]), (1, -1))):   # narożniki płyty
                j = max(range(n), key=lambda t: edge[t][0] * sg[0] / half[0] + edge[t][1] * sg[1] / half[1])
                for q in (j - 1, (j + 1) % n):
                    g.poly([Q(edge[j], .02), Q(c, .02), Q(edge[q], .02)], "@bl_biala", f.n)
            for d0, d1, s0, s1, slot in ((.02, -.10, 1, .985, accents[r][i]), (-.10, -DEEP, .985, .985, "@bl_biala")):          # tunel, ścianki do środka
                for j in range(n):
                    q = (j + 1) % n; m = lambda p: -(f.u * p[0] + V(0, p[1], 0)); a, b = H[j], H[q]
                    if j % 10 == 9:
                        no = m(((a[0] + b[0]) / 2 if abs(a[0] - b[0]) < 1e-6 else 0, (a[1] + b[1]) / 2 if abs(a[1] - b[1]) < 1e-6 else 0)); ns = None
                    else:
                        no = m((a[0] + b[0], a[1] + b[1])); ns = None
                    g.poly([f.P(uc + a[0] * s0, vc + a[1] * s0, d0), f.P(uc + b[0] * s0, vc + b[1] * s0, d0), f.P(uc + b[0] * s1, vc + b[1] * s1, d1), f.P(uc + a[0] * s1, vc + a[1] * s1, d1)], slot, no / np.linalg.norm(no))
            g.poly([f.P(uc + a * .985, vc + b * .985, -DEEP) for a, b in H], accents[r][i], f.n)                                 # tylna ścianka w kolorze
            C_ = loop(HW + .018, HH + .018, R_ + .018, 9); rim = []
            for a, b in zip(C_, C_[1:] + C_[:1]):                             # gęsto także na prostych odcinkach
                m = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / .05)); rim += [f.P(uc + a[0] + (b[0] - a[0]) * t / m, vc + a[1] + (b[1] - a[1]) * t / m, .028) for t in range(m)]
            K.tube(g, rim + [rim[0], rim[1]], .026, accents[r][i][1:], 12, 1, None, False)
            soft(f, uc - HW + .035, uc + HW - .035, vc - HH + .012, vc - HH + .115, -DEEP + .03, -.07, "@tk_krem", .035)                # materac
            for k in range(5):
                a = -.25 - k * .32; F.rb(f, uc - HW + .04, uc + HW - .04, vc - HH + .055, vc - HH + .062, a - .004, a, "@tk_szary", .001)
            for e in (-1, 1):                                              # kratki i półeczka w środku
                for k in range(4):
                    F.rb(f, uc + e * (HW - .012) - .006, uc + e * (HW - .012) + .006, vc + .10 + k * .035, vc + .115 + k * .035, -1.30, -1.02, "@tk_szary", .002)
            K.lathe(g, f.P(uc + .455, vc - .30, .02), [(.030, 0), (.030, .012), (.022, .020), (0, .021)], "bl_czarna", 18, 3, f.n)          # zamek
            K.lathe(g, f.P(uc + .455, vc - .30, .040), [(.009, 0), (.008, .004), (0, .005)], "bl_czerwona" if (i + r) % 3 else "tk_zielen", 10, 2, f.n)
    for v, slot in zip(ROWS, ("krata_niebieska", "krata_czerwona")):
        blanket(g, f, COLS[0], v - HH + .115, slot)
    for u in (-2.0, -1.0, 0, 1.0, 2.0):                                   # słupki między kapsułami
        F.rb(f, u - .022, u + .022, .10, 2.345, .012, .038, "@tk_szary", .010)
        for v in (.20, 1.22, 2.24):
            K.lathe(g, f.P(u, v, .038), [(.011, 0), (.009, .005), (0, .006)], "chrom", 10, 2, f.n)
    F.rb(f, -2.03, 2.03, 1.205, 1.240, .012, .046, "@tk_szary", .010)
    F.rb(f, -2.06, 2.06, 0, .105, -.10, .050, "@bl_czarna", .014); F.rb(f, -2.06, 2.06, 2.345, 2.42, -.10, .050, "@bl_czarna", .014)
    for i in range(26):                                                   # cokół z kratką wentylacyjną
        F.rb(f, -1.90 + i * .152, -1.80 + i * .152, .045, .060, .049, .054, "@tk_szary", .002)
    for e in (-.17, .17):                                                 # drabinka na środku
        K.tube(g, [f.P(e, .12, .03), f.P(e, .16, .085), f.P(e, 1.0, .088), f.P(e, 1.48, .085), f.P(e, 1.52, .03)], .013, "zolty", 12, 5)
    for k in range(5):
        K.tube(g, [f.P(-.17, .30 + k * .27, .088), f.P(.17, .30 + k * .27, .088)], .011, "zolty", 10, 2)
    p, q = f.P(-2.06, 0, .0), f.P(2.06, 0, -DEEP); g.boxes.append(("Kapsuly", min(p[0], q[0]), max(p[0], q[0]), f.o[1], f.o[1] + 2.42, min(p[2], q[2]), max(p[2], q[2])))


def blanket(g, f, u, v, slot, d0=-.62, d1=-1.52):
    """Kołdra na śpiącym: kopczyk z fałdami, stopy odznaczają się na końcu."""
    w = HW - .05; R = []
    for i in range(23):
        t = i / 22; d = d0 + (d1 - d0) * t; h = .20 - .05 * t + .055 * math.exp(-((t - .93) / .06) ** 2) - (.05 if i == 0 else 0); row = []
        for j in range(33):
            a = j / 32 * 2 - 1; e = max(0, 1 - abs(a) ** 3.2); row.append(f.P(u + a * w, v + .006 + h * e ** .75 + .008 * math.sin(a * 9 + t * 11) * e + .006 * math.sin(a * 17 - t * 7) * e, d))
        R.append(row)
    K.skin(g, R, slot, False, f.P(u, v - 5, (d0 + d1) / 2)); K.tube(g, [p + V(0, .012, 0) for p in R[0][1:-1:3]], .026, "bl_biala", 10, 4)
    soft(f, u - .30, u + .30, v + .0, v + .10, -.42, -.09, "@bl_biala", .045)


def curtain(g, f, u0, u1, v0, v1, slot, d=-.05, amp=.030, folds=9, gather=0.0):
    """Gęsta zasłona z miękkich fałd, na żabkach; gather = o ile zebrana u dołu."""
    n, m = folds * 10, 10; row = []
    for i in range(m + 1):
        t = i / m; w = 1 - gather * math.sin(t * math.pi) * .5; a = amp * (.55 + .45 * t)
        row.append([f.P(u0 + (u1 - u0) * (.5 + (j / n - .5) * w) + .006 * math.sin(j * .9 + t * 3), v1 + (v0 - v1) * t + .010 * math.sin(j / n * folds * TAU) * t, d + a * math.sin(j / n * folds * TAU) + .008 * math.sin(j * .23 + t * 4)) for j in range(n + 1)])
    for s in (1, -1):
        K.skin(g, [[p + f.n * s * .002 for p in r_] for r_ in row], slot, False, f.P((u0 + u1) / 2, (v0 + v1) / 2, d - s * 5))
    for k in range(folds):
        u = u0 + (u1 - u0) * (k + .25) / folds; K.lathe(g, f.P(u, v1 + .004, d + amp * .5), [(.012, -.012), (.014, 0), (.008, .016), (0, .018)], "chrom", 9, 2)


def sheet_hang(g, a, b, slot, drop, sag=.03, w_=1.0):
    """Ręcznik przewieszony przez sznur od a do b."""
    a, b = np.asarray(a, float), np.asarray(b, float); s = np.cross(K.unit(b - a), V(0, 1, 0)); n = 12; R = []
    for t, l, e in ((0, drop, 1), (.2, drop * .7, 1), (.35, drop * .35, 1), (.45, .03, .8), (.5, -.004, 0), (.55, .03, -.8), (.7, drop * .3, -1), (.85, drop * .6, -1), (1, drop * .86, -1)):
        R.append([a + (b - a) * (j / n) + V(0, -sag * math.sin(math.pi * j / n) - l + .006 * math.sin(j * 1.9), 0) + s * (e * (.016 + .016 * l / drop) + .010 * math.sin(j * 1.4 + t * 5) * min(1, l / .2)) for j in range(n + 1)])
    for q in (1, -1):
        K.skin(g, [[p + s * 0 for p in r] for r in R], slot, False, a + (b - a) / 2 + V(0, -q * 9 + (0 if q > 0 else 0), 0))


def garment(g, o, u, n, kind, slot, k=1.0):
    """Pranie w powietrzu: koszulka, gacie w serca, skarpeta albo spodnie. o = środek góry, u = wzdłuż sznura, n = w bok."""
    o, u, n = np.asarray(o, float), np.asarray(u, float), np.asarray(n, float); P = lambda a, b, c=0.0: o + u * a * k + V(0, b * k, 0) + n * c * k
    def slab(outline, t=.018, sl=slot):                                   # wypchane, miękkie "ciastko" z obrysu
        q = K.cat([(*p, 0) for p in outline], 4, True)[:, :2]; c = q.mean(0)
        for s in (-1, 1):
            K.skin(g, [[P(c[0] + (a - c[0]) * e, c[1] + (b - c[1]) * e, s * t * math.sqrt(max(0, 1 - e ** 4)) + .012 * math.sin(a * 22 + b * 9)) for a, b in q] for e in (1, .93, .78, .5, .02)], sl, True, P(c[0], c[1], -s * 3))
    pins = []
    if kind == "koszulka":
        slab([(-.13, 0), (-.05, -.03), (.05, -.03), (.13, 0), (.27, -.10), (.23, -.20), (.155, -.17), (.16, -.46), (0, -.475), (-.16, -.46), (-.155, -.17), (-.23, -.20), (-.27, -.10)]); pins = (-.11, .11)
        for a, b in ((-.05, -.20), (.05, -.20)):
            g.ball(*P(a, b, .024), .020, .020, .006, "bl_biala", 12, 8)
        F.sweep(g, [P(-.06, -.29, .026), P(0, -.32, .028), P(.06, -.29, .026)], .006 * k, "@bl_biala", 6)
    elif kind == "gacie":
        slab([(-.19, 0), (0, -.012), (.19, 0), (.21, -.10), (.20, -.27), (.06, -.27), (.0, -.17), (-.06, -.27), (-.20, -.27), (-.21, -.10)], .022); pins = (-.16, .16)
        for a, b in ((-.12, -.10), (.02, -.075), (.13, -.17), (-.11, -.20), (.12, -.07)):
            for e in (-1, 1):
                g.ball(*P(a + e * .010, b, .026), .013, .012, .004, "bl_czerwona", 10, 7)
            g.ball(*P(a, b - .012, .026), .012, .014, .004, "bl_czerwona", 10, 7)
    elif kind == "skarpeta":
        slab([(-.045, 0), (.045, 0), (.045, -.16), (.075, -.20), (.13, -.215), (.13, -.27), (.02, -.275), (-.045, -.24)], .020); slab([(-.049, -.005), (.049, -.005), (.049, -.05), (-.049, -.05)], .023, "bl_biala"); pins = (0,)
    else:
        slab([(-.17, 0), (0, -.01), (.17, 0), (.185, -.30), (.17, -.58), (.05, -.585), (.012, -.22), (-.012, -.22), (-.05, -.585), (-.17, -.58), (-.185, -.30)], .024); pins = (-.14, .14)
    for i, a in enumerate(pins):                                          # klamerki
        for s in (-1, 1):
            g.soft_hexa([[[P(a + x_, y_, s * .020 + z_ * .006) for z_ in (-1, 1)] for y_ in (-.045, .035)] for x_ in (-.009, .009)], ("@zolty", "@bl_czerwona")[i % 2], b=.003)


def slipper(g, o, d, slot):
    """Futrzany kapeć czubkiem w stronę d: podeszwa, wierzch, pompon, w środku stopa w skarpecie."""
    o, d = np.asarray(o, float), K.unit(d); l = np.cross(V(0, 1, 0), d); n = 26
    out = [((.125 if math.cos(t) > 0 else .115) * math.cos(t), .050 * math.sin(t) * (1 + .12 * math.cos(t))) for t in (TAU * j / n for j in range(n))]
    K.skin(g, [[o + d * a * e + l * b * e + V(0, y_, 0) for a, b in out] for y_, e in ((0, .94), (.006, 1), (.018, 1), (.024, .95))], "tk_krem", True, None, True)
    K.skin(g, [[o + d * (.125 * math.cos(t) * e + .0) + l * .050 * (1 + .12 * math.cos(t)) * math.sin(t) * e + V(0, .022 + .062 * math.sqrt(max(0, 1 - e ** 2.4)) * (.72 + .28 * (1 - math.cos(t)) / 2), 0) for t in (-TAU * .27 + TAU * .54 * j / n for j in range(n + 1))] for e in (1.0, .97, .88, .72, .5, .25, .02)], slot, False, o - V(0, 5, 0))
    K.tube(g, [o - d * .03 + V(0, .045, 0), o - d * .075 + V(0, .055, 0), o - d * .10 + V(0, .13, 0)], .036, "bl_biala", 14, 4)
    r = random.Random(3)
    for _ in range(16):
        a, b = r.uniform(0, TAU), r.uniform(-1, 1); q = V(math.cos(a) * math.sqrt(1 - b * b), b, math.sin(a) * math.sqrt(1 - b * b)); g.ball(*(o + d * .072 + V(0, .080, 0) + q * .014), .012, .012, .012, "bl_biala", 8, 6)


def laundry(g, x0, x1, z, y):
    """LAUNDRY: dwa sznury pod sufitem i całe czyjeś życie w klamerkach."""
    u, n = V(1, 0, 0), V(0, 0, 1)
    for zz, items in ((z - .22, (("koszulka", "bl_czerwona", .32), ("gacie", "bl_biala", .86), ("skarpeta", "tk_musztarda", 1.22), ("spodnie", "tk_granat", 1.58))),
                      (z + .24, (("skarpeta", "tk_musztarda", .16), ("spodnie", "tk_oliwka", .52), ("koszulka", "tk_lila", 1.06), ("skarpeta", "bl_mieta", 1.42), ("gacie", "tk_pudr", 1.72)))):
        K.tube(g, [V(x0, y + .02, zz), V((x0 + x1) / 2, y - .02, zz), V(x1, y + .02, zz)], .0045, "sznur", 7, 8)
        for e in (x0, x1):
            K.tube(g, [V(e, y + .30, zz), V(e, y + .06, zz), V(e + .02, y + .02, zz), V(e, y, zz)], .008, "chrom", 9, 4); K.lathe(g, V(e, y + .30, zz), [(.03, .0), (.03, -.008), (.012, -.016), (0, -.017)], "chrom", 14, 2)
        for kind, slot, a in items:
            garment(g, V(x0 + a, y - .012, zz), u, n, kind, slot)


def bike_rack(g, f, w=1.0):
    """Dwa ramiona pod sufitem, na których wisi rower."""
    for e in (-1, 1):
        F.rb(f, e * w / 2 - .03, e * w / 2 + .03, -.16, .10, 0, .018, "@bl_czarna", .006); K.tube(g, [f.P(e * w / 2, .0, .01), f.P(e * w / 2, .0, .30), f.P(e * w / 2, .012, .52), f.P(e * w / 2, .07, .56)], .015, "bl_czarna", 12, 5); K.tube(g, [f.P(e * w / 2, -.13, .012), f.P(e * w / 2, -.02, .30)], .010, "bl_czarna", 9, 3); K.tube(g, [f.P(e * w / 2, .0, .12), f.P(e * w / 2, .0, .30), f.P(e * w / 2, .012, .50)], .021, "pomarancz", 12, 4)


def library(g, f):
    """LIBRARY: półka na jedną książkę, przykutą łańcuchem."""
    F.rb(f, -.30, .30, 0, .030, 0, .17, "@drewno_mahon", .008); F.rb(f, -.30, -.272, .03, .30, 0, .17, "@drewno_mahon", .008); F.rb(f, .272, .30, .03, .30, 0, .17, "@drewno_mahon", .008); F.rb(f, -.32, .32, .30, .328, 0, .18, "@drewno_mahon", .008); F.rb(f, -.28, .28, .02, .31, 0, .012, "@drewno_ciemne", .002)
    q = lambda a, b, d: f.P(-.02 + a * math.cos(.16) - b * math.sin(.16), .034 + b * math.cos(.16) + a * math.sin(.16), d)
    g.soft_hexa([[[q(a, b, d) for d in (.03, .145)] for b in (0, .205)] for a in (0, .050)], "@bl_czerwona", b=.006); g.soft_hexa([[[q(a, b, d) for d in (.034, .148)] for b in (.006, .199)] for a in (.007, .043)], "@papier", b=.002)
    for b in (.035, .165):
        g.soft_hexa([[[q(a, b + e, d) for d in (.142, .147)] for e in (0, .010)] for a in (-.001, .051)], "@zloto", b=.001)
    pts = K.cat([q(.025, .02, .15), f.P(.06, -.05, .175), f.P(.15, -.09, .165), f.P(.215, -.02, .172), f.P(.225, .012, .172)], 8)          # łańcuch
    for i, (a, b) in enumerate(zip(pts[::2], pts[2::2])):
        t = K.unit(b - a); s = f.n if i % 2 else K.unit(np.cross(t, f.n)); m = (a + b) / 2; l = np.linalg.norm(b - a) * .72
        K.tube(g, [m + t * l * math.cos(k * TAU / 8) + s * .007 * math.sin(k * TAU / 8) for k in range(9)], .0024, "chrom", 6, 2, None, False)
    F.rb(f, .205, .245, .002, .040, .168, .186, "@zloto", .006)
    for i in range(3):                                                    # pajęczyna w pustym rogu
        t = .10 + i * .035; K.tube(g, [f.P(.270, .298 - t, .10), f.P(.270 - t * .55, .298 - t * .55, .10), f.P(.270 - t, .298, .10)], .0010, "bl_biala", 5, 4)
    for a in (.25, .5, .75):
        K.tube(g, [f.P(.270, .298, .10), f.P(.270 - .19 * math.sin(a * TAU / 4), .298 - .19 * math.cos(a * TAU / 4), .10)], .0010, "bl_biala", 5, 2)


def coworking(g, f):
    """CO-WORKING: blat na jeden łokieć, składany stołek na haku, licznik na gniazdko."""
    F.rb(f, -.26, .26, 0, .032, 0, .20, "@drewno_jasne", .012)
    for e in (-.20, .20):
        K.tube(g, [f.P(e, -.17, .010), f.P(e, -.05, .06), f.P(e, -.005, .165)], .009, "bl_czarna", 9, 5)
    F.rb(f, .33, .47, -.10, .08, 0, .055, "@bl_biala", .014); F.rb(f, .355, .445, .025, .060, .053, .060, "@czarny", .003); F.rb(f, .385, .415, -.03, -.022, .053, .058, "@czarny", .001)
    K.lathe(g, f.P(.40, -.065, .055), [(.022, 0), (.022, .004), (.015, .004), (.015, -.003), (0, -.003)], "bl_czarna", 16, 1, f.n, False)
    K.tube(g, [f.P(.40, -.065, .06), f.P(.36, -.16, .09), f.P(.20, -.13, .09), f.P(.15, .01, .06), f.P(.12, .036, .08)], .0045, "czarny", 7, 7)
    o = f.P(-.19, .032, .10); K.lathe(g, o, [(0, 0), (.026, 0), (.032, .012), (.034, .055), (.035, .070), (.031, .070), (.029, .020), (0, .018)], "bl_czerwona", 20, 3); K.lathe(g, o, [(.0305, .050), (0, .051)], "czekolada", 16, 1); K.tube(g, [o + f.u * -.033 + V(0, .055, 0), o + f.u * -.062 + V(0, .048, 0), o + f.u * -.060 + V(0, .022, 0), o + f.u * -.034 + V(0, .018, 0)], .0055, "bl_czerwona", 8, 5)


def gym(g, f):
    """GYM: drążek od ściany do ściany, ręcznik, lina i kredens na talk."""
    for e in (-.43, .43):
        F.rb(f, e - .05, e + .05, 2.20, 2.40, 0, .020, "@bl_czarna", .008); K.tube(g, [f.P(e, 2.36, .01), f.P(e, 2.36, .30), f.P(e, 2.33, .36)], .016, "bl_czarna", 12, 5); K.tube(g, [f.P(e, 2.23, .01), f.P(e, 2.33, .28)], .011, "bl_czarna", 9, 2)
        K.lathe(g, f.P(e * .62 - .06, 2.33, .36), [(.026, 0), (.028, .01), (.028, .11), (.026, .12)], "bl_czerwona", 16, 3, f.u)
    K.tube(g, [f.P(-.50, 2.33, .36), f.P(.50, 2.33, .36)], .017, "chrom", 14, 2)
    F.rb(f, -.40, .40, 0, .030, .02, .44, "@guma", .010)                    # mata
    for i in range(7):
        F.rb(f, -.36, .36, .030, .034, .06 + i * .054, .076 + i * .054, "@bl_czarna", .002)


def toll_view(g, f):
    """VIEW $1: okno z widokiem na rolkę tapety, automat na monety, parapet z muszlą."""
    for a, b, p, q in ((-.44, -.36, .92, 2.02), (.36, .44, .92, 2.02), (-.44, .44, 1.94, 2.02), (-.44, .44, .92, 1.00), (-.020, .020, .96, 1.98)):
        F.rb(f, a, b, p, q, 0, .055, "@bl_biala", .010)
    F.rb(f, -.48, .48, .885, .925, 0, .13, "@drewno_jasne", .012)
    K.lathe(g, f.P(-.40, 1.975, .075), [(0, 0), (.036, .001), (.038, .02), (.038, .78), (.036, .799), (0, .80)], "tk_musztarda", 20, 2, f.u)                          # zwinięta roleta
    F.rb(f, -.385, .385, 1.80, 1.955, .050, .056, "@tk_musztarda", .002); F.rb(f, -.385, .385, 1.785, 1.810, .044, .062, "@drewno_jasne", .006); K.tube(g, [f.P(.30, 1.79, .055), f.P(.30, 1.62, .058)], .0025, "sznur", 6, 2); g.ball(*f.P(.30, 1.605, .058), .013, .016, .013, "drewno_mahon", 12, 8)
    for k in range(5):                                                    # muszla i rozgwiazda na parapecie
        t = -.9 + k * .45; p = f.P(-.24, .925, .070); g.ball(*(p + f.u * .030 * math.sin(t) + V(0, .008 + .030 * math.cos(t), 0)), .015, .024, .012, "tk_pudr", 12, 8)
        a = TAU * k / 5; K.strand(g, f.P(.05, .934, .070), f.u * math.cos(a) + f.n * math.sin(a), .042, .012, "tk_pomarancz", .0, None, 8, .55)
    F.rb(f, .56, .74, 1.10, 1.48, 0, .11, "@bl_czerwona", .022); F.rb(f, .585, .715, 1.34, 1.445, .105, .116, "@bl_biala", .006); F.rb(f, .638, .662, 1.275, 1.318, .107, .114, "@chrom", .003); F.rb(f, .647, .653, 1.282, 1.311, .113, .1155, "@czarny", .0005); F.rb(f, .60, .70, 1.13, 1.215, .107, .114, "@czarny", .008); F.rb(f, .59, .71, 1.12, 1.135, .107, .150, "@chrom", .004)
    K.lathe(g, f.P(.74, 1.24, .055), [(.018, 0), (.018, .016), (.010, .018), (.010, .030)], "chrom", 12, 2, f.u); K.tube(g, [f.P(.768, 1.24, .055), f.P(.772, 1.30, .075), f.P(.772, 1.345, .085)], .007, "chrom", 9, 4); g.ball(*f.P(.772, 1.360, .087), .019, .019, .019, "bl_czarna", 14, 9)


def beach_box(g, x0, x1, z0, z1, y):
    """PRIVATE BEACH: skrzynia piasku z parasolką od drinka, klapkami i wiaderkiem."""
    h = .135; r = random.Random(4)
    for a in ((x0, x1, z0, z0 + .028), (x0, x1, z1 - .028, z1)):
        hexa(g, a[0], a[1], y, y + h, a[2], a[3], "@drewno_jasne", .008)
    for a in ((x0, x0 + .028), (x1 - .028, x1)):
        hexa(g, a[0], a[1], y, y + h - .004, z0 + .026, z1 - .026, "@drewno_jasne", .008)
    K.pile(g, x0 + .024, x1 - .024, z0 + .024, z1 - .024, lambda u, v: y + .080 + .030 * math.sin(u * 5 + .6) * math.sin(v * 7 + .4) + .008 * math.sin(u * 40 + v * 9), "piasek", 16, 26)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; top = V(cx + .08, y + .80, cz - .20)
    K.tube(g, [V(cx + .03, y + .06, cz - .20), V(cx + .055, y + .45, cz - .20), top], .011, "bl_biala", 10, 5)
    ax = K.unit(top - V(cx + .03, y + .06, cz - .20)); s = K.unit(np.cross(ax, (0, 0, 1))); w = np.cross(ax, s); n = 48; R = []
    for q, b in ((.02, .035), (.12, .026), (.22, -.002), (.31, -.050), (.36, -.092)):
        R.append([top + ax * (b - .012 * abs(math.cos(4 * TAU * j / n)) * (q / .36) ** 2) + (s * math.cos(TAU * j / n) + w * math.sin(TAU * j / n)) * q for j in range(n)])
    for e in (0, -.004):
        K.skin(g, [[p + ax * e for p in q] for q in R], lambda i, j: "bl_czerwona" if j // 6 % 2 else "bl_biala", True, top + ax * (-9 if e == 0 else 9))
    g.ball(*(top + ax * .042), .016, .016, .016, "zolty", 12, 8)
    for e, t in ((0, .30), (.115, .05)):                                  # klapki
        o = V(cx - .06 + e, y + .115, cz + .26); d, l = V(math.sin(t), 0, math.cos(t)), V(math.cos(t), 0, -math.sin(t))
        K.skin(g, [[o + d * a * .100 + l * b * .040 * (1 + .18 * a) + V(0, k, 0) for a, b in ((math.cos(TAU * j / 20), math.sin(TAU * j / 20)) for j in range(20))] for k in (0, .003, .014, .017)], "bl_niebieska", True, None, True)
        for q in (-1, 1):
            K.tube(g, [o + d * .052 + V(0, .018, 0), o + d * .02 + l * q * .026 + V(0, .040, 0), o - d * .03 + l * q * .040 + V(0, .016, 0)], .0055, "zolty", 8, 5)
    o = V(cx - .085, y + .098, cz + .02); K.lathe(g, o, [(0, 0), (.040, 0), (.044, .008), (.058, .100), (.063, .104), (.060, .108), (.054, .102), (.042, .070), (0, .068)], "bl_blekit", 22, 2); K.tube(g, [o + V(-.058, .10, 0), o + V(-.055, .15, .02), o + V(0, .178, .035), o + V(.055, .15, .02), o + V(.058, .10, 0)], .004, "bl_biala", 7, 6)
    p = V(cx + .10, y + .10, cz + .06); K.tube(g, [p + V(.05, .115, .02), p + V(.02, .045, .008), p], .008, "bl_czerwona", 9, 3); g.ball(*(p + V(-.012, -.004, -.004)), .030, .042, .010, "bl_czerwona", 14, 9)
    for _ in range(9):                                                    # muszelki
        g.ball(r.uniform(x0 + .06, x1 - .06), y + .100, r.uniform(z0 + .06, z1 - .06), .010, .006, .008, r.choice(("tk_pudr", "bl_biala", "tk_pomarancz")), 9, 6)
    g.boxes.append(("Plaza", x0, x1, y, y + h, z0, z1))


def shower_stuff(g, f):
    """Kosz pod prysznicem: toster, ketchup, łopatka i kaczka - bo tu też jest kuchnia."""
    for d in (.030, .165):
        for v in (0, .055):
            K.tube(g, [f.P(-.17, v, d), f.P(.17, v, d)], .004, "chrom", 8, 2)
    for i in range(12):
        u = -.17 + .34 * i / 11; K.tube(g, [f.P(u, .055, .030), f.P(u, 0, .030), f.P(u, 0, .165), f.P(u, .055, .165)], .0028, "chrom", 6, 2)
    F.rb(f, -.155, .035, .006, .125, .045, .150, "@bl_mieta", .026)
    for d in (.077, .108):
        F.rb(f, -.130, .010, .1245, .1265, d, d + .012, "@czarny", .001)
    F.rb(f, -.115, -.005, .100, .172, .078, .088, "@drewno_jasne", .008); F.rb(f, .034, .046, .070, .090, .088, .108, "@bl_czarna", .004)
    o = f.P(.080, .006, .095); K.lathe(g, o, [(0, 0), (.022, 0), (.025, .008), (.025, .070), (.016, .095), (.010, .102)], "bl_czerwona", 18, 3); K.lathe(g, o, [(.012, .100), (.012, .108), (.005, .132), (0, .133)], "bl_biala", 12, 2)
    K.tube(g, [f.P(.125, .01, .09), f.P(.135, .16, .085)], .006, "drewno_mahon", 8, 2); g.soft_hexa([[[f.P(.137 + a * .026, .165 + b * .085, .083 + c * .004) for c in (-1, 1)] for b in (0, 1)] for a in (-1, 1)], "@bl_czarna", b=.006)


def dish_rack(g, f):
    """Ociekacz na ścianie: cztery talerze, dwa kubki i sitko."""
    F.rb(f, -.32, .32, 0, .022, 0, .22, "@drewno_jasne", .007); K.tube(g, [f.P(-.31, .13, .02), f.P(-.31, .13, .21), f.P(.31, .13, .21), f.P(.31, .13, .02)], .006, "chrom", 9, 2)
    for e in (-.31, .31):
        K.tube(g, [f.P(e, .02, .21), f.P(e, .13, .21)], .006, "chrom", 8, 2)
    for i, c in enumerate(("bl_biala", "bl_blekit", "bl_biala", "tk_pudr", "bl_biala")):
        o = f.P(-.265 + i * .055, .022 + .100, .115); ax = K.unit(f.u + V(0, .10, 0)); K.lathe(g, o, [(0, 0), (.055, .001), (.075, .006), (.100, .016), (.101, .020), (.074, .012), (0, .006)], c, 26, 2, ax)
    for i, c in enumerate(("bl_czerwona", "zolty")):
        o = f.P(.09 + i * .115, .024, .11); K.lathe(g, o, [(0, .080), (.030, .080), (.036, .074), (.038, .004), (.036, 0), (.032, .004), (.030, .06), (0, .062)], c, 18, 2); K.tube(g, [o + f.u * .036 + V(0, .062, 0), o + f.u * .064 + V(0, .052, 0), o + f.u * .062 + V(0, .024, 0), o + f.u * .036 + V(0, .016, 0)], .0055, c, 8, 5)


def cabinet(g, f):
    """Szafka łazienkowa; lustro dokleja dom (slot @lustro)."""
    F.rb(f, -.21, .21, 0, .50, 0, .115, "@bl_biala", .014); F.rb(f, .176, .186, .20, .30, .115, .140, "@chrom", .004)
