"""Klocki domu babci zbieraczki (missions.babcia): bujany fotel, szalik przez pół domu, szafa-lawina, koty do policzenia, piec kaflowy,
pierogi, reklamówka z reklamówkami."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from club import boxer
from grave import slab
from haunt import dirz, hexa_
from micro import hexa
from stapl import body, frame
from zookit import cat_body, cat_face, paw

TAU = math.tau
WOOL = ("bl_czerwona", "zolty", "tk_zielen", "bl_roz", "tk_granat", "pomarancz", "bl_mieta", "tk_fiolet")


def rocker(g):
    """Fotel na biegunach (środek styku z podłogą w (0, 0, 0), przód +Z, siedzisko na .46): toczone szczebelki, haftowana poducha, kocyk z frędzlami."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); w = "drewno_mahon"
    for s in (-1, 1):
        K.tube(g, [P(s * .27, .10 + .34 * (z / .62) ** 2 * .42 - .10, z) + V(0, .03, 0) for z in np.linspace(-.62, .56, 13)], [.018] + [.026] * 11 + [.018], w, 13, 3)
        for z0, z1 in ((.24, .24), (-.22, -.24)):
            K.tube(g, [P(s * .27, .05 + .02, z0), P(s * .255, .24, (z0 + z1) / 2), P(s * .25, .44, z1)], [.020, .030, .020], w, 13, 4, lambda i: 1 + .22 * math.sin(i * 1.4))
        K.tube(g, [P(s * .26, .44, .20), P(s * .275, .58, .22), P(s * .28, .70, .20)], [.018, .026, .018], w, 12, 4, lambda i: 1 + .2 * math.sin(i * 1.5)); K.tube(g, [P(s * .285, .70, .30), P(s * .29, .715, .16), P(s * .285, .72, -.14), P(s * .27, .74, -.26)], [.022, .028, .024, .018], w, 13, 5)
        K.tube(g, [P(s * .25, .44, -.22), P(s * .265, .82, -.30), P(s * .27, 1.18, -.42)], [.024, .026, .022], w, 13, 5); g.ball(*P(s * .272, 1.215, -.432), .030, .036, .030, w, 14, 10)
    S(-.29, .29, .425, .465, -.25, .27, w, .016); slab(lambda a, b, t: P(a, 1.02 + b, -.385 - b * .30 + t), g, [(-.27, -.02), (.27, -.02), (.28, .10), (.16, .17), (0, .20), (-.16, .17), (-.28, .10)], -.016, .016, w, 4, .008)
    for i in range(6):
        a = -.19 + i * .076; K.tube(g, [P(a, .46, -.235), P(a * 1.05, .74, -.285), P(a * 1.10, 1.02, -.385)], [.010, .016, .010], w, 9, 4)
    for c, h, sl in (((0, .490, .01), 0, "tk_bordo"),):
        body(g, lambda a, b, d: P(a, .492 + b, .01 + d), [(-.25, 0, .012, .17), (-.21, 0, .034, .225), (0, .004, .040, .235), (.21, 0, .034, .225), (.25, 0, .012, .17)], sl, 24, .5, 4)
    n, m = 22, 14; pal = ("tk_krem", "bl_czerwona", "tk_musztarda", "tk_zielen")                                             # kocyk przerzucony przez oparcie
    K.skin(g, [[P(x, (1.20 - .02 * math.cos(9 * x) if abs(v) < .02 else 1.205 - abs(v) * (1.0 if v > 0 else .95)), -.445 + (.055 if v > 0 else -.035) + (v * .28 if v > 0 else -.16 * v * -.6) + .010 * math.sin(11 * x + 6 * v)) for x in np.linspace(-.25, .25, n + 1)] for v in np.linspace(-.46, .40, m + 1)], lambda i, j: pal[(i // 2 + j // 3) % 4], False, P(0, .6, -3))


def yarn(g, o, r, slot, seed=1, loops=6):
    """Kłębek wełny z nawiniętych pętli."""
    o = np.asarray(o, float); q = random.Random(seed); g.ball(*o, r * .94, r * .94, r * .94, slot, 18, 12)
    for i in range(loops):
        a, b = q.uniform(0, TAU), q.uniform(-.9, .9); n = V(math.cos(a) * math.cos(b), math.sin(b), math.sin(a) * math.cos(b)); u = K.unit(np.cross(n, (.3, 1, .2))); v = np.cross(n, u); [K.tube(g, [o + (u * math.cos(t) + v * math.sin(t)) * r * .985 * math.cos(h) + n * r * math.sin(h) for t in (TAU * k / 18 for k in range(20))], r * .065, slot, 6, 1, None, False) for h in (-.16, 0, .16)]


def basket(g, P):
    """Wiklinowy kosz z kłębkami i drutami."""
    n = 40; prof = [(0, .13), (.02, .16), (.10, .19), (.18, .185), (.215, .195)]; K.skin(g, [[P((r + .006 * math.sin(10 * t + i * math.pi)) * math.cos(t), h, (r + .006 * math.sin(10 * t + i * math.pi)) * math.sin(t)) for t in (TAU * j / n for j in range(n))] for i, (h, r) in enumerate((h_, r_) for h_, r_ in [(k * .0215, float(np.interp(k * .0215, [p[0] for p in prof], [p[1] for p in prof]))) for k in range(11)])], "rattan", True, P(0, .1, 0)); K.tube(g, [P(.195 * math.cos(t), .218, .195 * math.sin(t)) for t in (TAU * i / 26 for i in range(28))], .013, "rattan", 9, 1, lambda i: 1 + .15 * (i % 2), False); K.lathe(g, P(0, 0, 0), [(0, .10), (.17, .10)], "czarny", 20, 1)
    for i, (a, c, h, r, sl) in enumerate(((-.07, .05, .17, .075, WOOL[0]), (.08, .06, .16, .070, WOOL[1]), (.02, -.08, .18, .080, WOOL[6]), (.03, .02, .26, .065, WOOL[3]))):
        yarn(g, P(a, h, c), r, sl, i)
    for a, b in ((P(-.12, .20, -.02), P(.10, .50, .06)), (P(.10, .20, -.05), P(-.08, .52, .02))):
        K.tube(g, [a, b], .0055, "stal", 7, 1); g.ball(*b, .013, .013, .013, "bl_czerwona", 10, 7)


def scarf(g, path, w=.17, seed=1, lift=.006):
    """Niekończący się szalik w paski: wstęga po punktach (x, y, z), leży na podłodze i trochę się faluje."""
    C = K.cat([np.asarray(p, float) for p in path], 14); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]; n = int(d[-1] / .045); s = np.linspace(0, d[-1], n); C = np.stack([np.interp(s, d, C[:, k]) for k in range(3)], 1); T = np.gradient(C, axis=0); R, B = [], []
    for i in range(n):
        t = K.unit(T[i]); u = K.unit(np.cross(V(0, 1, 0) if abs(t[1]) < .9 else V(1, 0, 0), t)); wv = .012 * max(0, math.sin(s[i] * 5.0 + seed)) ** 2; row = [C[i] + u * w * q * (1 + .03 * math.sin(s[i] * 9)) + V(0, lift + wv * (1 - q * q) + .003 * (1 - abs(q)) + .0025 * math.cos(q * 26), 0) for q in np.linspace(-1, 1, 11)]; R.append(row); B.append([p - V(0, lift + .001, 0) if abs(t[1]) < .5 else p - K.unit(np.cross(t, u)) * .006 for p in row])
    pal = WOOL; K.skin(g, R, lambda i, j: pal[(i // 6) % 8], False, C.mean(0) - V(0, 9, 0)); [K.skin(g, [[R[i][j], B[i][j]] for i in range(n)], lambda i, k: pal[(i // 6) % 8], False, C.mean(0) - V(0, 9, 0)) for j in (0, 10)]
    for e, k in ((0, 1), (-1, -2)):                                        # frędzle na końcach
        for q in range(0, 11, 1):
            v = K.unit(np.asarray(R[e][q]) - np.asarray(R[k][q])); K.tube(g, [R[e][q], R[e][q] + v * .05, R[e][q] + v * .095 + V(0, -.004, 0)], [.007, .006, .003], pal[q % 8], 5, 2)


def closet(g, P, w=.98, h=2.02, d=.46):
    """Szafa-lawina bez skrzydeł (te są ruchome): korpus z gzymsem, a w środku ściana klamotów upchniętych kolanem."""
    S = boxer(g, P); W, M = "drewno_ciemne", "drewno_jasne"; hw = w / 2; S(-hw, hw, 0, h, 0, .02, M, .004)
    for s in (-1, 1):
        S(*sorted((s * hw, s * (hw - .035))), 0, h, 0, d, W, .010)
    S(-hw - .03, hw + .03, 0, .10, 0, d + .02, W, .014); S(-hw - .02, hw + .02, h - .05, h, 0, d, W, .010); slab(lambda a, b, t: P(a, h - .01 + b, t), g, [(-hw - .06, 0), (hw + .06, 0), (hw + .05, .07), (.20, .10), (0, .16), (-.20, .10), (-hw - .05, .07)], 0, d + .05, W, 4, .016)
    r = random.Random(7); things = ("bl_roz", "bl_mieta", "zolty", "bl_niebieska", "tk_krem", "pomarancz", "tk_bordo", "tk_zielen", "karton", "bl_biala")
    for i in range(72):
        a, b = r.uniform(-hw + .10, hw - .10), .16 + (h - .30) * (i / 72) + r.uniform(-.03, .03); c = r.uniform(.12, d - .12); k = r.uniform(.055, .11); t = i % 5; sl = r.choice(things)
        if t == 0:
            g.ball(*P(a, b, c), k, k * .9, k, sl, 13, 9)
        elif t == 1:
            Q = frame(P(a, b, c), r.uniform(0, 180), 1, r.uniform(-40, 40)); boxer(g, Q)(-k, k, -k * .6, k * .6, -k * .7, k * .7, sl, .012)
        elif t == 2:
            K.lathe(g, P(a, b, c), [(0, -k), (k * .55, -k), (k * .60, -k * .8), (k * .55, k * .6), (k * .35, k), (0, k)], sl, 14, 2, K.unit(V(r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))))
        elif t == 3:
            yarn(g, P(a, b, c), k * .8, r.choice(WOOL), i, 1)
        else:
            D = K.unit(V(r.gauss(0, 1), r.gauss(0, .5), r.gauss(0, 1))); body(g, lambda p, q, u, D=D, a=a, b=b, c=c, k=k: P(a, b, c) + D * p + V(0, q, 0) + np.cross(D, V(0, 1, 0)) * u, [(-k * 1.4, 0, .02, .04), (-k * .6, .012, .035, .07), (k * .5, -.01, .035, .075), (k * 1.3, .01, .018, .04)], sl, 14, .9, 3)


def closet_door(g, w=.445, h=1.86):
    """Skrzydło szafy, zawias w (0, 0, 0), idzie w +X, takie samo z obu stron."""
    hexa(g, 0, w, 0, h, -.014, .014, "@drewno_mahon", .008)
    for s in (-1, 1):
        for a, b in ((.10, .82), (.92, h - .10)):
            hexa(g, .055, w - .055, a, b, *sorted((s * .012, s * .022)), "@drewno_ciemne", .010); hexa(g, .085, w - .085, a + .03, b - .03, *sorted((s * .018, s * .030)), "@drewno_mahon", .012)
        K.lathe(g, V(w - .030, .98, s * .014), [(.012, 0), (.010, .010), (.020, .018), (.017, .032), (0, .036)], "zloto", 14, 2, (0, 0, s))


def junk_boot(g):
    b = "sk_braz"; K.skin(g, K.rings([(V(0, -.05, -.01), V(.046, 0, 0), V(0, 0, .055)), (V(0, .0, -.015), V(.040, 0, 0), V(0, 0, .046)), (V(0, .07, -.02), V(.042, 0, 0), V(0, 0, .048)), (V(0, .115, -.02), V(.046, 0, 0), V(0, 0, .052))], 20, 3), b, True, None, True); body(g, lambda a, q, c: V(c, -.055 + q, a), [(-.065, 0, .022, .036), (-.03, .004, .032, .046), (.05, .0, .030, .048), (.10, -.004, .024, .044), (.13, -.01, .012, .026)], b, 18, .9, 4); body(g, lambda a, q, c: V(c, -.088 + q, a), [(-.070, 0, .008, .036), (-.03, 0, .011, .048), (.10, 0, .011, .048), (.134, 0, .007, .028)], "guma", 16, .7, 3); [K.tube(g, [V(-.022, .0 + i * .026, .030), V(.022, .012 + i * .026, .030)], .004, "tk_krem", 6, 1) for i in range(4)]; K.tube(g, [V(0, .06, .02), V(0, .125, .036), V(0, .135, .02)], [.026, .020, .010], "tk_bordo", 10, 3)


def junk_bear(g):
    f = "tk_braz"; g.ball(0, -.03, 0, .062, .066, .052, f, 18, 12); g.ball(0, .065, .004, .054, .050, .048, f, 18, 12); g.ball(0, .052, .044, .024, .020, .018, "tk_krem", 14, 9); g.ball(0, .060, .062, .009, .007, .006, "czarny", 9, 6); g.ball(0, -.03, .040, .036, .040, .018, "tk_krem", 14, 9)
    for s in (-1, 1):
        g.ball(s * .040, .105, 0, .021, .021, .012, f, 12, 8); K.tube(g, [V(s * .045, .0, .005), V(s * .085, -.015, .025), V(s * .098, -.04, .035)], [.022, .021, .017], f, 11, 3); K.tube(g, [V(s * .030, -.075, .010), V(s * .042, -.090, .045), V(s * .045, -.085, .075)], [.026, .026, .022], f, 11, 3)
    g.ball(-.020, .075, .046, .008, .008, .005, "czarny", 9, 6); [K.tube(g, [V(.020 + a, .075 + b, .049), V(.020 - a, .075 - b, .049)], .002, "czarny", 5, 1) for a, b in ((.007, .007), (.007, -.007))]; [K.tube(g, [V(.03, -.05 + i * .014, .057), V(.05, -.048 + i * .014, .049)], .0022, "bl_czerwona", 5, 1) for i in range(4)]


def junk_pot(g):
    K.lathe(g, V(0, -.055, 0), [(0, 0), (.075, 0), (.085, .010), (.086, .095), (.092, .100), (.088, .104), (.080, .098), (.078, .015), (0, .012)], "bl_czerwona", 26, 2); [g.ball(.0865 * math.cos(t), .0 + .02 * (i % 2), .0865 * math.sin(t), .009, .009, .009, "bl_biala", 8, 6) for i, t in enumerate(TAU * k / 9 for k in range(9))]; [K.tube(g, [V(s * .085, .030, -.020), V(s * .112, .034, -.012), V(s * .112, .034, .012), V(s * .085, .030, .020)], .007, "bl_czarna", 8, 4) for s in (-1, 1)]


def junk_roll(g):
    K.lathe(g, V(0, -.05, 0), [(.022, 0), (.055, 0), (.058, .004), (.058, .096), (.055, .10), (.022, .10), (.020, .096), (.020, .004), (.022, 0)], "bl_biala", 26, 1); K.skin(g, [[V(.0585 + .004 * k + .02 * k * k, .048 - .0 * k, .0) + V(0, -.096 * j, -.022 * k + .006 * math.sin(3 * k)) for j in (0, 1)] for k in np.linspace(0, 1, 5)], "bl_biala", False, V(-1, 0, 0))


def cat_whole(g, slot, belly, iris, extra, loaf=False):
    """Cały kot do głaskania, środek na podłodze, przód +Z: siedzi albo śpi zwinięty w bochenek."""
    if not loaf:
        P = frame((0, 0, 0), 0); cat_body(g, P, slot, belly, extra); q = frame((0, .238, .058), 6)
        shift(g, lambda t: cat_face(t, slot, iris, belly or slot), q); return
    n = 30; K.skin(g, [[V(.155 * q * math.cos(t), h, .125 * q * math.sin(t)) for t in (TAU * j / n for j in range(n))] for h, q in ((.004, .7), (.02, .95), (.05, 1.06), (.09, 1.0), (.125, .76), (.145, .40), (.15, .02))], lambda i, j: belly if belly and (j * 3 // n + i // 6) % 4 == 1 else slot, True, V(0, .06, 0)); K.tube(g, [V(-.13, .035, -.06), V(-.165, .030, .04), V(-.10, .032, .125), (V(.02, .035, .150)), V(.09, .045, .130)], [.026, .027, .026, .023, .012], slot, 13, 7); q = frame((.085, .035, .075), 62); shift(g, lambda t: cat_face(t, slot, iris, belly or slot, "spi"), q)
    [body(g, lambda a, b, c, k=k: V(.10 + a * .5 + k * .035, .016 + b, .11 + a * .3 + c), [(-.03, 0, .012, .016), (.01, .002, .015, .020), (.035, 0, .008, .014)], belly or slot, 12, .95, 3) for k in (-1, 0)]


def shift(g, draw, P):
    """Rysuje draw(t) w pomocniczej siatce i wkłada ją do g przez układ P."""
    from rek import _build
    t = _build().M("tmp"); draw(t); o = P(0, 0, 0); X, Y, Z = (P(*e) - o for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
    for k, rows in t.mat.items():
        g.mat.setdefault(k, []).extend([(*(o + X * v[0] + Y * v[1] + Z * v[2]), *K.unit(X * v[3] + Y * v[4] + Z * v[5]), v[6], v[7]) for v in rows])


# --- salon i kuchnia -----------------------------------------------------------------------------------------

def tile_stove(g, P, w=.90, d=.62, h=2.06):
    """Piec kaflowy (przód +Z, tył w z = 0): wypukłe kafle z rozetą, gzyms, mosiężne drzwiczki, suszące się kalosze i poduszka dla kota na górze."""
    S = boxer(g, P); hw = w / 2; T_ = "bl_mieta"; S(-hw - .03, hw + .03, 0, .12, 0, d + .03, "drewno_mahon", .018); S(-hw, hw, .11, h - .12, 0, d, T_, .020); S(-hw - .05, hw + .05, h - .30, h - .22, 0, d + .05, T_, .024); S(-hw - .07, hw + .07, h - .13, h - .04, 0, d + .07, T_, .028); S(-hw + .03, hw - .03, h - .06, h, .03, d - .03, T_, .022); S(-hw - .035, hw + .035, .66, .72, 0, d + .035, T_, .020)
    def tile(o, u, n, k):                                                  # kafel z rozetą
        Q = lambda a, b, c: o + u * a + V(0, b, 0) + n * c; g.soft_hexa([[[Q(a, b, c) for c in (-.004, .016)] for b in (-k, k)] for a in (-k, k)], "@" + T_, b=.012); g.soft_hexa([[[Q(a, b, c) for c in (.010, .024)] for b in (-k * .72, k * .72)] for a in (-k * .72, k * .72)], "@bl_mieta", b=.010); K.lathe(g, Q(0, 0, .020), [(k * .34, 0), (k * .30, .008), (k * .16, .006), (k * .12, .012), (0, .013)], "tk_krem", 16, 2, n); [K.lathe(g, Q(k * .48 * math.cos(t), k * .48 * math.sin(t), .021), [(k * .16, 0), (k * .10, .006), (0, .007)], "tk_krem", 8, 1, n) for t in (TAU * i / 6 for i in range(6))]
    X, Z = P(1, 0, 0) - P(0, 0, 0), dirz(P); k = .118
    for j, v in enumerate((.25, .51, .87, 1.13, 1.39, 1.65)):
        for i in range(3):
            if not (i == 1 and j < 2):
                tile(P((i - 1) * .272, v, d), X, Z, k)
        for s in (-1, 1):
            [tile(P(s * hw, v, .16 + q * .28), Z * -s, X * s, k) for q in (0, 1)]
    S(-.135, .135, .16, .62, d - .01, d + .028, "zeliwo", .012)
    for v0, v1 in ((.19, .34), (.375, .59)):
        S(-.105, .105, v0, v1, d + .022, d + .042, "zloto", .010); K.lathe(g, P(.075, (v0 + v1) / 2, d + .042), [(.010, 0), (.010, .014), (.017, .020), (0, .030)], "bl_czarna", 12, 2, Z); [S(-.06, .02, v0 + .035 + i * .022, v0 + .043 + i * .022, d + .040, d + .0445, "czarny", .0005) for i in range(3)]
    [body(g, lambda a, b, c: P(-.16 + c, h + .035 + b, d * .5 + a), [(-.20, 0, .010, .12), (-.16, 0, .032, .17), (0, .002, .036, .18), (.16, 0, .032, .17), (.20, 0, .010, .12)], "tk_bordo", 22, .6, 4)]
    for s in (-1, 1):
        o = P(.30 + s * .06, 0, d + .13); K.skin(g, K.rings([(o + V(0, .05, 0), X * .040, Z * .048), (o + V(0, .16, 0), X * .040, Z * .044), (o + V(0, .27, 0), X * .047, Z * .052)], 20, 3), "tk_zielen", True, None, True); body(g, lambda a, b, c, o=o: o + V(0, .038 + b, 0) + Z * a + X * c, [(-.045, .004, .030, .034), (.02, .0, .036, .042), (.09, -.006, .028, .040), (.125, -.012, .014, .026)], "tk_zielen", 16, .9, 4)


def pierogi(g, P, n=9, seed=1, k=1.0):
    """Pierogi w stosiku na talerzu / tacy: P = środek talerza."""
    r = random.Random(seed)
    for i in range(n):
        a, q = i * 2.4, .055 * math.sqrt(i / max(n, 1)) * 1.1; o = P(q * math.cos(a) * k, .010 + .016 * (i // 5) * k, q * math.sin(a) * k); t = r.uniform(0, TAU); D, N = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t)); m = 9; arc = [math.pi * j / m for j in range(m + 1)]; R = []
        for e, h in ((.05, .012), (.55, .016), (.85, .008), (1.12, .002), (1.12, -.001), (.05, -.002)):
            R.append([o + (D * math.cos(x) * .038 * e * (1 + (.05 * math.sin(9 * x) if e > 1 else 0)) + N * (math.sin(x) * .030 * e - .010) + V(0, h, 0)) * k for x in arc])
        K.skin(g, R, "tk_krem", False, o - V(0, 1, 0))


def stove_top(g, P):
    """Na kuchence: gar na pułk wojska z falującą wodą i łyżką, obok tace pierogów pod ściereczką. P: x wzdłuż blatu, blat w y = 0, przód +Z."""
    K.lathe(g, P(0, .015, 0), [(0, 0), (.155, 0), (.170, .012), (.172, .230), (.180, .236), (.176, .244), (.163, .236), (.160, .020), (0, .016)], "bl_niebieska", 36, 2); K.lathe(g, P(0, .015, 0), [(0, .195), (.162, .195)], "tk_krem", 30, 1); [g.ball(*P(.13 * math.cos(i * 2.4) * math.sqrt(i / 14), .213, .13 * math.sin(i * 2.4) * math.sqrt(i / 14)), .034, .012, .024, "tk_krem", 11, 7) for i in range(14)]
    for s in (-1, 1):
        K.tube(g, [P(s * .170, .19, -.04), P(s * .215, .20, -.025), P(s * .215, .20, .025), P(s * .170, .19, .04)], .011, "bl_czarna", 9, 4)
    [g.ball(*P(.172 * math.cos(t), .12, .172 * math.sin(t)), .020, .020, .008, "bl_biala", 11, 8) for t in (TAU * i / 8 + .2 for i in range(8))]; K.tube(g, [P(.03, .20, .02), P(.10, .34, .05), P(.17, .47, .08)], [.013, .011, .013], "drewno_jasne", 10, 3)
    [K.tube(g, [P(.55 + a, .0, b), P(.55 + a, .20, b)], .007, "stal", 8, 1) for a in (-.19, .19) for b in (-.16, .14)]
    for i, l in enumerate((0, .185)):                                      # dwupiętrowy stojak z tacami
        c = .55; S = boxer(g, lambda a, b, d, l=l: P(.55 + a, l + b, d)); S(-.20, .20, 0, .014, -.17, .15, "stal", .008); [S(a, b, .012, .030, e, f, "stal", .005) for a, b, e, f in ((-.20, .20, -.17, -.158), (-.20, .20, .138, .15), (-.20, -.188, -.17, .15), (.188, .20, -.17, .15))]
        for q in range(4):
            for w in range(3):
                pierogi(g, lambda a, b, d, q=q, w=w, c=c, l=l: P(c - .138 + q * .092 + a, l + .012 + b, -.105 + w * .095 + d), 1, q * 3 + w + i, 1.02)


def bag_of_bags(g, f):
    """Reklamówka z reklamówkami na haku: pęka w szwach, z góry wystają uszy innych."""
    P = lambda a, b, c: f.P(a, b, c); K.lathe(g, P(0, 1.62, 0), [(.030, 0), (.032, .006), (.014, .014), (.012, .05), (.022, .058), (0, .062)], "zloto", 16, 2, f.n); n = 34; r = random.Random(5); R = []
    for h, q, z in ((1.02, .06, .06), (1.04, .17, .11), (1.12, .235, .15), (1.24, .240, .155), (1.35, .20, .13), (1.43, .155, .10), (1.46, .16, .105)):
        R.append([P(q * (1 + .05 * math.sin(7 * t + h * 20)) * math.cos(t), h + .008 * math.sin(5 * t), .175 + z * (1 + .06 * math.sin(6 * t + h * 31)) * math.sin(t)) for t in (TAU * j / n for j in range(n))])
    K.skin(g, R, lambda i, j: "bl_biala" if 9 < i < 15 else "bl_niebieska", True, P(0, 1.25, .17)); [K.tube(g, [P(s * .10, 1.44, .17), P(s * .07, 1.56, .12), P(0, 1.645, .055)], [.016, .010, .008], "bl_niebieska", 8, 4) for s in (-1, 1)]
    for i, sl in enumerate(("bl_roz", "zolty", "bl_mieta", "bl_czerwona", "tk_biel", "pomarancz")):
        a = -.11 + i * .044; q = r.uniform(-.03, .05); K.skin(g, [[P(a + .035 * u + .01 * math.sin(4 * t + i), 1.42 + .15 * t + .02 * math.sin(5 * u + i), .15 + q + .03 * math.sin(3 * t + u * 2)) for u in np.linspace(-1, 1, 6)] for t in np.linspace(0, 1, 6)], sl, False, P(a, 1.5, -3)); K.tube(g, [P(a - .02, 1.56, .16 + q), P(a, 1.60 + .02 * (i % 2), .17 + q), P(a + .02, 1.56, .16 + q)], .006, sl, 7, 4)


def wool_tub(g, x, z, y):
    """Wanna na lwich łapach: od 1983 nikt się w niej nie kąpał, bo trzyma się w niej wełnę. Środek z lewej wolny dla kota."""
    from zookit import tub
    tub(g, x, z, y, "welna"); r = random.Random(4); put = []
    for i in range(400):
        t, q, k = r.uniform(0, TAU), math.sqrt(r.random()), r.uniform(.075, .125); a, b = .60 * q * math.cos(t), .27 * q * math.sin(t)
        if all(math.hypot(a - c, b - d) > (k + e) * .86 for c, d, e in put) and len(put) < 22:
            put.append((a, b, k)); yarn(g, (x + a, y + .575 + k * .25 - (.05 if a < -.12 else 0), z + b), k, WOOL[len(put) % 8], len(put), 3)
    K.tube(g, [V(x + .55, y + .66, z - .20), V(x + .78, y + .74, z - .42), V(x + .85, y + .55, z - .50), V(x + .84, y + .30, z - .47), V(x + .80, y + .03, z - .44), V(x + .55, y + .014, z - .30 + .95), V(x + .1, y + .014, z + .80)], .009, "bl_roz", 7, 8)
    for s in (-1, 1):                                                      # druty wbite w największy kłębek
        K.tube(g, [V(x + .40 + s * .05, y + .62, z + .02), V(x + .40 + s * .16, y + .98, z - .04)], .006, "zloto", 7, 1); g.ball(x + .40 + s * .162, y + .985, z - .041, .013, .013, .013, "bl_czerwona", 9, 6)


PARTS = {"bujak": rocker, "szafa_drzwi": closet_door, "klamot_but": junk_boot, "klamot_mis": junk_bear, "klamot_gar": junk_pot, "klamot_rolka": junk_roll, "klamot_klebek": lambda g: yarn(g, (0, 0, 0), .075, "bl_roz", 3),
         "kot_a": lambda g: cat_whole(g, "tk_pomarancz", "bl_biala", "tk_zielen", "dzwonek"), "kot_b": lambda g: cat_whole(g, "bl_czarna", "bl_biala", "zolty", "muszka"), "kot_c": lambda g: cat_whole(g, "tk_szary", None, "zolty", None, True), "kot_d": lambda g: cat_whole(g, "bl_biala", "tk_pomarancz", "tk_zielen", None, True)}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
