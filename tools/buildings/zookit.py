"""Klocki sklepu zoologicznego PAWS & CLAWS (missions_special.zoologiczny): żywe akwaria, narada kotów, krokodyl w wannie, pies na kasie,
wyścig żółwi, automat z losowym zwierzakiem."""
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
from haunt import candle, dirz, hexa_  # noqa: F401
from micro import hexa
from stapl import body, frame

TAU = math.tau


def eye(g, p, n, r, iris="czarny", white="bl_biala", look=.0):
    """Wielkie kreskówkowe oko: białko, źrenica, błysk; n = dokąd patrzy."""
    p, n = np.asarray(p, float), K.unit(n); g.ball(*p, r, r, r, white, 18, 12)
    if iris != "czarny":
        K.lathe(g, p, [(r * .62, r * .80), (r * .50, r * .92), (0, r * 1.02)], iris, 18, 2, n)
    K.lathe(g, p, [(r * .40, r * .94), (r * .30, r * 1.01), (0, r * 1.06)], "czarny", 16, 2, n); s = K.unit(np.cross(V(0, 1, 0), n)); g.ball(*(p + n * r * 1.02 + (V(0, 1, 0) * .22 + s * .16) * r), r * .13, r * .13, r * .08, "swiatlo", 9, 6)


# --- ryby (nos w +Z, środek w (0, 0, 0), długość ok. .2) --------------------------------------------------------

def fin(g, P, pts, slot, t=.004):
    """Płetwa: cienki, falisty wachlarz; pts = [(z, y)] po obrysie w płaszczyźnie x = 0."""
    q = K.cat([(*p, 0) for p in pts], 4, True)[:, :2]; c = q.mean(0); K.skin(g, [[P(s * t * (1 - k), *(c + (p - c) * k)[::-1]) for p in q] for s, k in ((-1, .02), (-1, .7), (0, 1), (1, .7), (1, .02))], slot, True, P(0, *c[::-1]))


def fish(g, body_="pomarancz", stripe="bl_biala", fins="pomarancz", kind="blazen"):
    P = lambda a, b, c: V(a, b, c)
    if kind == "kula":                                                     # najeżka: kula z kolcami i miną
        g.ball(0, 0, 0, .070, .066, .074, body_, 26, 17); K.lathe(g, V(0, -.012, 0), [(.0655, -.03), (.071, -.012), (.0705, .002)], stripe, 26, 2, (0, 1, 0))
        for i in range(34):
            h = 1 - 2 * (i + .5) / 34; a = i * 2.39996; d = V(math.sqrt(1 - h * h) * math.cos(a), h, math.sqrt(1 - h * h) * math.sin(a))
            if d[2] < .72:
                K.lathe(g, d * .066, [(.007, 0), (.003, .014), (0, .024)], fins, 7, 1, d)
        for s in (-1, 1):
            eye(g, (s * .034, .022, .058), (s * .5, .1, 1), .021); fin(g, lambda a, b, c, s=s: V(s * (.066 + b * .4 + .02), -.004 + b * .8, c - .01), [(-.02, 0), (.005, -.012), (.026, .0), (.018, .020), (-.01, .016)], fins)
        K.tube(g, [V(-.014, -.018, .071), V(0, -.012, .076), V(.014, -.018, .071)], .0045, "sk_bordo", 8, 4); fin(g, P, [(-.066, 0), (-.095, .024), (-.112, .010), (-.108, -.014), (-.090, -.022)], fins); return
    tall = {"blazen": 1.0, "skalar": 1.75, "garnitur": 1.0, "latarnik": 1.25}[kind]; prof = [(-.095, .010, .006), (-.075, .017, .010), (-.045, .034, .021), (0, .046, .030), (.045, .042, .029), (.078, .026, .020), (.094, .010, .010), (.098, .001, .001)]
    R = K.rings([(V(0, 0, z), V(w, 0, 0), V(0, h * tall, 0)) for z, h, w in prof], 24, 5); m = len(R) - 1; band = (lambda i, j: stripe if (.30 < i / m < .40 or .60 < i / m < .72) else body_) if kind in ("blazen", "skalar") else (lambda i, j: "tk_granat" if i / m < .62 else body_) if kind == "garnitur" else (lambda i, j: body_)
    K.skin(g, R, band, True)
    fin(g, P, [(-.088, 0), (-.118, .040 * tall), (-.142, .044 * tall), (-.128, .0), (-.142, -.044 * tall), (-.118, -.040 * tall)], fins); fin(g, P, [(.030, .038 * tall), (.0, .070 * tall), (-.045, .066 * tall), (-.060, .030 * tall), (-.02, .030 * tall)], fins); fin(g, P, [(.0, -.040 * tall), (-.018, -.064 * tall), (-.050, -.052 * tall), (-.045, -.026 * tall)], fins)
    for s in (-1, 1):
        fin(g, lambda a, b, c, s=s: V(s * (.026 + (.012 - c) * .5 + a), b - .010, c), [(.022, 0), (-.002, .016), (-.030, .006), (-.026, -.018), (.0, -.014)], fins); eye(g, (s * .020, .012, .066), (s * .8, .1, .9), .015 if kind != "latarnik" else .019)
    K.tube(g, [V(-.011, -.012, .090), V(0, -.010 if kind != "garnitur" else -.016, .096), V(.011, -.012, .090)], .0035, "sk_bordo", 8, 4)
    if kind == "garnitur":                                                 # prezes akwarium: koszula, krawat, teczka
        fin(g, lambda a, b, c: V(a, b, c), [(.034, -.040), (.045, -.030), (.052, -.036), (.044, -.052)], "bl_biala"); K.tube(g, [V(0, -.040, .046), V(0, -.052, .034), V(0, -.066, .016)], [.005, .009, .004], "bl_czerwona", 9, 3); hexa(g, .036, .060, -.066, -.036, -.022, .018, "@sk_braz", .004); K.tube(g, [V(.048, -.037, -.010), V(.048, -.028, -.002), V(.048, -.037, .006)], .0025, "bl_czarna", 6, 3)
    if kind == "latarnik":                                                 # żabnica z żarówką i zębami
        K.tube(g, [V(0, .050, .050), V(0, .105, .070), V(0, .112, .110), V(0, .086, .128)], [.005, .004, .003, .003], body_, 8, 6); g.ball(0, .080, .130, .012, .014, .012, "swiatlo", 12, 8)
        for i in range(6):
            K.lathe(g, V(-.020 + i * .008, -.014, .090 - abs(i - 2.5) * .003), [(.0035, 0), (0, .014)], "bl_biala", 6, 1, V(0, 1, .15))


# --- wnętrza akwariów ----------------------------------------------------------------------------------------

def coral(g, o, h, slot, seed=1, n=4, r0=.016):
    r = random.Random(seed); o = np.asarray(o, float)
    def grow(p, d, l, k, depth):
        q = p + d * l; m = (p + q) / 2 + V(r.uniform(-.2, .2), 0, r.uniform(-.1, .1)) * l; K.tube(g, [p, m, q], [k, k * .86, k * .70 if depth else k * .9], slot, 9, 3)
        if depth == 0:
            g.ball(*q, k * 1.15, k * 1.15, k * 1.15, slot, 9, 6); return
        for i in range(2 + (depth == n - 2)):
            a = r.uniform(-.75, .75); grow(q, K.unit(d + V(math.sin(a) * .9, .25, r.uniform(-.35, .35))), l * r.uniform(.62, .82), k * .72, depth - 1)
    grow(o, V(0, 1, 0), h * .34, r0, n - 1)


def kelp(g, o, h, slot, seed=1, lean=1.0):
    """Wstęga wodorostu, skręca się ku górze."""
    r = random.Random(seed); a = r.uniform(0, TAU); o = np.asarray(o, float); R = []
    for i in range(15):
        t = i / 14; c = o + V(math.sin(t * 5 + a) * .035 * lean, h * t, math.cos(t * 4 + a) * .014); w = .020 * math.sin(math.pi * min(1, t * .9 + .12)) ** .7 + .001; q = a + t * 3; u = V(math.cos(q), 0, math.sin(q) * .5) * w; n = V(-math.sin(q) * .5, 0, math.cos(q)) * w * .16; R.append([c + u, c + n, c - u, c - n])
    K.skin(g, R, slot, True)


def bed(g, x0, x1, z0, z1, y, slot, seed=1):
    """Pofalowane dno z kamykami."""
    r = random.Random(seed); f = lambda u, v: y + .030 + .018 * math.sin(7 * u + seed) * math.cos(5 * v) + .022 * v; K.skin(g, [[V(x0 + (x1 - x0) * i / 24, f(i / 24, j / 6), z0 + (z1 - z0) * j / 6) for i in range(25)] for j in range(7)] + [[V(x0 + (x1 - x0) * i / 24, y, z1) for i in range(25)]], slot, False, V((x0 + x1) / 2, y - 3, z0)); K.skin(g, [[V(x0 + (x1 - x0) * i / 24, v if k else f(i / 24, 0), z0) for i in range(25)] for k, v in ((0, 0), (1, y))], slot, False, V((x0 + x1) / 2, y, z1))
    for _ in range(26):
        k = r.uniform(.010, .026); u, v = r.random(), r.random(); g.ball(x0 + (x1 - x0) * (.03 + .94 * u), f(u, v) + k * .1, z0 + (z1 - z0) * (.10 + .8 * v), k, k * .65, k * .9, r.choice(("tk_szary", "tk_krem", "kamien", "tk_musztarda", "bl_mieta")), 9, 6)
    return f


def sunken_van(g, P):
    """Zatopiony żółty bus przeprowadzkowy z kanapą na dachu i ośmiornicą za kierownicą."""
    S = boxer(g, P); S(-.26, .16, .05, .25, -.085, .085, "zolty", .030); S(.14, .30, .05, .17, -.080, .080, "zolty", .030); g.soft_hexa([[[P(a - (.05 * b if a > .1 else 0), .16 + b * .085, c) for c in (-.074, .074)] for b in (0, 1)] for a in (.10, .25)], "@zolty", b=.016); S(-.20, .10, .105, .185, -.089, -.084, "bl_biala", .003); S(-.17, .07, .125, .140, -.0905, -.0885, "bl_czerwona", .001); S(-.14, .03, .150, .162, -.0905, -.0885, "bl_czerwona", .001)
    g.soft_hexa([[[P(a - (.045 * b if a > .15 else 0), .168 + b * .062, c) for c in (-.079, -.072)] for b in (0, 1)] for a in (.125, .215)], "@bl_blekit", b=.003)
    for a in (-.17, .20):
        for s in (-1, 1):
            K.lathe(g, P(a, .055, s * .070), [(.050, 0), (.052, .008), (.052, .024), (.034, .030), (.030, .022), (0, .024)], "guma", 22, 2, P(0, 0, s) - P(0, 0, 0)); K.lathe(g, P(a, .055, s * .095), [(.026, 0), (.020, .003), (0, .003)], "stal", 16, 2, P(0, 0, s) - P(0, 0, 0))
    for a, b, c, d, e, f in ((-.20, .04, .27, .31, -.06, .06), (-.20, .04, .30, .37, .03, .07), (-.225, -.19, .27, .345, -.07, .07), (.03, .065, .27, .345, -.07, .07)):
        S(a, b, c, d, e, f, "bl_czerwona", .016)
    o = P(.165, .205, -.03); g.ball(*o, .032, .036, .030, "tk_fiolet", 16, 11); [eye(g, P(.185, .215, -.03 + s * .013), P(1, 0, -.6 + s * .3) - P(0, 0, 0), .010) for s in (-1, 1)]
    for i, (a, b, c) in enumerate(((.27, .27, -.13), (.10, .30, -.12), (.30, .14, -.12), (.05, .20, -.13))):
        K.tube(g, [P(.165, .19, -.05), P((.165 + a) / 2, max(b, .2) + .02, -.10), P(a, b, c), P(a + .03, b - .03, c)], [.013, .011, .008, .003], "tk_fiolet", 9, 5)


def atlantis(g, P):
    """Świątynia z kolumnami, a w środku na tronie - kanapa."""
    S = boxer(g, P)
    for i in range(3):
        S(-.34 + i * .03, .34 - i * .03, i * .030, .030 + i * .030, -.13 + i * .02, .13 - i * .02, "gips", .006)
    for i, (a, h) in enumerate(((-.25, .42), (-.125, .42), (.125, .42), (.25, .27))):
        n = 28; K.skin(g, [[P(a + q * (1 - .10 * abs(math.sin(6 * t))) * math.cos(t), .09 + v, -.06 + q * (1 - .10 * abs(math.sin(6 * t))) * math.sin(t)) for t in (TAU * j / n for j in range(n))] for v, q in ((0, .034), (.010, .036), (.022, .029), (h * .5, .027), (h - .03, .024), (h - .018, .030), (h, .036))], "gips", True); S(a - .036, a + .036, .09 + h, .108 + h, -.096, -.024, "gips", .004) if h > .3 else None
    g.soft_hexa([[[P(a, .528 + b * .05, c) for c in (-.12, .0)] for b in (0, 1)] for a in (-.30, .17)], "@gips", b=.008); K.skin(g, [[P(x, v, z) for x, v in ((-.31, .58), (.16, .58), (-.075, .70))] for z in (-.12, .0)], "gips", True, P(-.07, .62, -.06), True)
    Q = lambda a, b, c: P(a * .9, .092 + b, .055 + c); T = boxer(g, Q); T(-.12, .12, .015, .055, -.05, .05, "bl_roz", .012); T(-.12, .12, .05, .125, .025, .055, "bl_roz", .014); [T(*sorted((s * .115, s * .150)), .015, .085, -.052, .055, "bl_roz", .014) for s in (-1, 1)]; [T(*sorted((s * .005, s * .105)), .052, .075, -.045, .03, "bl_roz", .010) for s in (-1, 1)]
    g.soft_hexa([[[P(.10 + a * .22 + b * .02, .095 + b * .055 + a * .03, .07 + c * .05) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@gips", b=.008)          # przewrócony kawał kolumny


def fish_office(g, P):
    """Biuro na dnie: ścianki boksów, biurka z monitorami, fikus, kserokopiarka i zegar."""
    S = boxer(g, P)
    for a in (-.31, -.02, .27):
        S(a - .006, a + .006, 0, .20, -.10, .12, "tk_szary", .004)
    S(-.31, .27, 0, .20, .112, .124, "tk_szary", .004)
    for i, a in enumerate((-.165, .125)):
        S(a - .10, a + .10, .105, .118, -.02, .10, "drewno_jasne", .004); [S(a + s * .09 - .006, a + s * .09 + .006, 0, .106, -.01, .09, "stal", .002) for s in (-1, 1)]; S(a - .045, a + .045, .135, .195, .05, .064, "bl_czarna", .006); S(a - .040, a + .040, .140, .190, .0485, .0505, ("neon_cyjan", "neon")[i], .001); S(a - .008, a + .008, .118, .138, .054, .064, "bl_czarna", .002); S(a - .04, a + .03, .118, .124, .0, .03, "bl_biala", .002); K.lathe(g, P(a + .065, .118, .02), [(0, 0), (.010, 0), (.012, .022), (.010, .022), (0, .004)], ("bl_czerwona", "bl_mieta")[i], 12, 1)
    K.lathe(g, P(.36, 0, .04), [(0, 0), (.026, 0), (.034, .05), (.028, .05), (0, .044)], "bl_biala", 18, 1); [K.tube(g, [P(.36, .045, .04), P(.36 + .03 * math.cos(t), .14, .04 + .02 * math.sin(t)), P(.36 + .075 * math.cos(t), .20 + .03 * (i % 2), .04 + .05 * math.sin(t))], [.004, .014, .002], "tk_zielen", 7, 4) for i, t in enumerate(TAU * k / 7 for k in range(7))]
    S(-.44, -.34, 0, .13, -.02, .08, "bl_biala", .010); S(-.445, -.335, .13, .15, -.025, .085, "bl_czarna", .006); S(-.42, -.36, .05, .056, -.05, -.02, "papier", .001)


def tank_case(g, a0, a1, zf, Z1, y, bare=()):
    """Obudowa ściany akwariów: niebieska szafa z zaokrąglonymi oknami, mosiężnymi śrubami i listwą z bąbelkami; szyby w świecie."""
    B = "bl_niebieska"; hexa(g, a0, a1, y, y + .72, zf, Z1, "@" + B, .025); hexa(g, a0 - .03, a1 + .03, y + 1.90, y + 2.55, zf - .03, Z1, "@" + B, .03); hexa(g, a0 - .02, a1 + .02, y, y + .10, zf - .02, Z1, "@tk_granat", .012); hexa(g, a0 - .04, a1 + .04, y + 1.86, y + 1.93, zf - .05, Z1, "@bl_mieta", .014); hexa(g, a0 - .04, a1 + .04, y + .69, y + .75, zf - .05, Z1, "@bl_mieta", .014)
    n = 3; w = (a1 - a0 - .07) / n
    for i in range(n + 1):
        p = a0 + i * w; hexa(g, p, p + .07, y + .72, y + 1.90, zf - .012, Z1, "@" + B, .012); [K.lathe(g, V(p + .035, y + v, zf - .012), [(.015, 0), (.012, .007), (0, .009)], "zloto", 12, 2, (0, 0, -1)) for v in (.86, 1.31, 1.76)]
    for i in range(n):                                                     # drzwiczki z łapą (bare = numery bez łapy, tam wisi tabliczka)
        for k in (0, 1):
            u0 = a0 + .07 + i * w + k * (w - .07) / 2; u1 = u0 + (w - .07) / 2; hexa(g, u0 + .02, u1 - .02, y + .14, y + .64, zf - .016, zf + .01, "@bl_mieta", .012); c = V(u1 - .07 if k == 0 else u0 + .07, y + .40, zf - .016); K.lathe(g, c, [(.012, 0), (.010, .012), (.020, .020), (.016, .032), (0, .036)], "zloto", 14, 2, (0, 0, -1)); paw(g, V((u0 + u1) / 2, y + .39, zf - .0165), V(0, 0, -1), 1.5, "bl_niebieska") if i * 2 + k not in bare else None
    r = random.Random(4)
    for i in range(22):
        k = r.uniform(.015, .055); K.lathe(g, V(r.choice((r.uniform(a0 + .08, a0 + 1.6), r.uniform(a1 - 1.6, a1 - .08))), y + r.uniform(2.00, 2.48), zf - .031), [(k, 0), (k * .92, .012), (k * .5, .018), (0, .020)], r.choice(("bl_blekit", "bl_mieta")), 18, 2, (0, 0, -1))


def paw(g, o, n, k=1.0, slot="tk_pomarancz", spin=0.0):
    """Wypukły odcisk łapy na płaszczyźnie o normalnej n."""
    n = K.unit(n); u = K.unit(np.cross(V(0, 1, 0) if abs(n[1]) < .9 else V(0, 0, 1), n)); v = np.cross(n, u); c, s = math.cos(spin), math.sin(spin); u, v = u * c + v * s, v * c - u * s
    pad = [(-.050, -.034), (0, -.044), (.050, -.034), (.052, -.004), (.024, .022), (0, .030), (-.024, .022), (-.052, -.004)]; q = K.cat([(*p, 0) for p in pad], 4, True)[:, :2]; K.skin(g, [[o + (u * p[0] + v * p[1]) * k * e + n * d for p in q] for e, d in ((1, 0), (.92, .008), (.6, .011), (.02, .011))], slot, True, o - n)
    for a, b, r in ((-.066, .034, .018), (-.026, .064, .021), (.026, .064, .021), (.066, .034, .018)):
        K.lathe(g, o + (u * a + v * b) * k, [(r * k, 0), (r * k * .85, .008), (0, .010)], slot, 14, 2, n)


# --- pies na kasie -------------------------------------------------------------------------------------------

def dog_body(g, P, h=.64):
    """Rex, kierownik zmiany: buldog w kamizelce i krawacie siedzi na stołku, łapy na ladzie. Siedzisko w y = 0 (stołek wysokości h), twarz +Z, szyja w (0, .47, .06)."""
    f, w = "drewno_jasne", "bl_biala"
    K.lathe(g, P(0, -h, 0), [(0, 0), (.20, 0), (.21, .02), (.05, .06), (.035, .10), (.035, h - .09), (.17, h - .05), (.19, h - .02), (.18, h + .01), (0, h + .01)], "bl_czerwona", 28, 2)
    X = lambda k: P(k, 0, 0) - P(0, 0, 0); Z = lambda k: P(0, 0, k) - P(0, 0, 0); R = K.rings([(P(0, -.01, 0), X(.13), Z(.13)), (P(0, .08, 0), X(.185), Z(.165)), (P(0, .22, .02), X(.185), Z(.160)), (P(0, .36, .04), X(.165), Z(.135)), (P(0, .45, .05), X(.11), Z(.095)), (P(0, .49, .05), X(.08), Z(.07))], 30, 4); m = len(R); K.skin(g, R, lambda i, j: "tk_zielen" if .16 < i / m < .86 and not (6 <= j % 30 <= 9) else w if 5 <= j % 30 <= 10 else f, True)
    for s in (-1, 1):
        K.tube(g, [P(s * .12, .37, .05), P(s * .185, .30, .13), P(s * .15, .335, .27), P(s * .12, .345, .34)], [.065, .062, .052, .050], f, 16, 6); g.ball(*P(s * .115, .345, .375), .058, .040, .055, w, 16, 11); [K.tube(g, [P(s * .115 + k * .022, .362, .415), P(s * .115 + k * .022, .345, .432)], .004, "czarny", 6, 2) for k in (-1, 0, 1)]
        K.tube(g, [P(s * .13, .06, .05), P(s * .20, .05, .15), P(s * .19, -.03, .22)], [.085, .075, .055], f, 16, 5); body(g, lambda a, b, c, s=s: P(s * .19 + c, -.07 + b, .22 + a), [(-.05, 0, .030, .040), (0, .004, .042, .052), (.06, 0, .034, .050), (.09, -.004, .016, .032)], w, 16, .9, 3)
        for k in range(3):
            g.ball(*P(s * .050, .16 + k * .085, .172 - abs(k - 1) * .006), .010, .010, .006, "zloto", 9, 6) if s > 0 else None
    K.tube(g, [P(0, .455, .135), P(0, .435, .165), P(0, .33, .190), P(0, .21, .186), P(0, .17, .178)], [.018, .024, .030, .040, .004], "bl_czerwona", 12, 5); K.lathe(g, P(0, .455, .055), [(.098, -.012), (.104, 0), (.098, .016)], w, 28, 2)
    hexa_(g, P, -.145, -.070, .30, .345, .150, .163, "zloto", .004); K.tube(g, [P(0, .06, -.14), P(.02, .10, -.21), P(.05, .15, -.23)], [.040, .032, .016], f, 12, 5)


def dog_head(g):
    """Głowa Rexa: szyja w (0, 0, 0), pysk +Z, daszek kasjera, obwisłe fafle, podgryzione ucho. Żuchwa osobno."""
    f, w = "drewno_jasne", "bl_biala"; P = lambda a, b, c: V(a, b, c); K.skin(g, K.rings([(V(0, -.02, -.02), V(.09, 0, 0), V(0, 0, .08)), (V(0, .06, -.005), V(.145, 0, 0), V(0, 0, .125)), (V(0, .15, 0), V(.155, 0, 0), V(0, 0, .130)), (V(0, .23, -.01), V(.125, 0, 0), V(0, 0, .110)), (V(0, .275, -.015), V(.06, 0, 0), V(0, 0, .055)), (V(0, .285, -.015), V(.004, 0, 0), V(0, 0, .004))], 32, 4), lambda i, j: w if 7 <= j <= 9 else f, True)
    for s in (-1, 1):
        body(g, lambda a, b, c, s=s: V(s * .055 + c * 1.0, .085 + b, .125 + a), [(-.06, .01, .045, .050), (0, .0, .062, .068), (.045, -.012, .058, .062), (.072, -.02, .030, .036)], w, 20, .95, 4); K.tube(g, [V(s * .02, .125, .185), V(s * .075, .10, .175), V(s * .118, .035, .125), V(s * .112, .0, .10)], [.020, .034, .038, .018], w, 14, 6)
        K.tube(g, [V(s * .085, .245, -.01), V(s * .135, .285, .0), V(s * .165, .245, .03), V(s * .155, .195 + (.02 if s > 0 else 0), .055)], [.042, .040, .034, .008], "drewno_ciemne", 14, 6); eye(g, V(s * .058, .175, .108), (s * .12, 0, 1), .030); K.skin(g, [[V(s * .058 + .036 * math.cos(t), .175 + h + .030 * math.sin(t) * k, .108 + d) for t in (math.pi * j / 12 for j in range(13))] for h, k, d in ((.004, .55, .030), (.008, 1.15, .012), (.0, 1.3, -.010))], f, False, V(s * .058, .10, .0)); [g.ball(s * .062 + k * .014, .080 - abs(k) * .006, .190 - abs(k) * .003, .003, .003, .002, "czarny", 6, 4) for k in (-1, 0, 1)]
    body(g, lambda a, b, c: V(c, .128 + b, .185 + a), [(-.02, 0, .014, .020), (0, .002, .022, .032), (.018, 0, .016, .024)], "czarny", 16, .9, 3); K.tube(g, [V(0, .112, .197), V(0, .075, .195)], .004, "czarny", 7, 2)
    K.lathe(g, V(0, .225, -.010), [(.128, -.012), (.134, 0), (.134, .030), (.128, .040)], "bl_czerwona", 32, 2); K.skin(g, [[V(.134 * k * math.sin(t), .230 + dy, -.010 + (.134 * k + ext) * math.cos(t) * 1.0) for t in np.linspace(-1.05, 1.05, 19)] for k, ext, dy in ((1, 0, .014), (1, .05, .008), (1.0, .10, -.004), (1, .105, -.010), (1, .05, -.002), (1, 0, .002))], "bl_mieta", False, V(0, .23, 0))


def dog_jaw(g):
    """Żuchwa z krzywym zgryzem i językiem; zawias w (0, 0, 0)."""
    body(g, lambda a, b, c: V(c, -.012 + b, a), [(-.01, .0, .020, .070), (.05, -.004, .026, .074), (.10, -.004, .022, .056), (.125, 0, .010, .030)], "bl_biala", 20, .9, 4); body(g, lambda a, b, c: V(.012 + c, .012 + b, a), [(.02, 0, .008, .030), (.09, .004, .009, .032), (.140, -.008, .008, .028), (.165, -.032, .007, .020)], "bl_roz", 14, .9, 4)
    for s in (-1, 1):
        K.lathe(g, V(s * .046, .006, .092), [(.012, 0), (.009, .018), (0, .034)], "kosc", 10, 2, V(0, 1, .1))


# --- koty ----------------------------------------------------------------------------------------------------

def cat_body(g, P, slot="bl_czarna", belly=None, extra="krawat"):
    """Siedzący kot bez głowy (szyja w (0, .235, .055)), przód +Z."""
    X = lambda k: P(k, 0, 0) - P(0, 0, 0); Z = lambda k: P(0, 0, k) - P(0, 0, 0); K.skin(g, K.rings([(P(0, .0, -.02), X(.085), Z(.10)), (P(0, .05, -.03), X(.108), Z(.125)), (P(0, .13, -.005), X(.085), Z(.095)), (P(0, .20, .035), X(.060), Z(.062)), (P(0, .245, .052), X(.042), Z(.044))], 26, 4), slot, True)
    if belly:
        body(g, lambda a, b, c: P(c, .135 + a, .070 + b - a * .30), [(-.07, 0, .016, .028), (-.02, .008, .022, .044), (.05, .006, .020, .036), (.09, .004, .010, .020)], belly, 16, .95, 3)
    for s in (-1, 1):
        K.tube(g, [P(s * .030, .175, .060), P(s * .038, .10, .098), P(s * .038, .03, .108)], [.024, .025, .019], slot, 13, 4); body(g, lambda a, b, c, s=s: P(s * .038 + c, .016 + b, .112 + a), [(-.02, 0, .012, .017), (.012, .002, .016, .023), (.034, 0, .009, .016)], belly or slot, 14, .95, 3); body(g, lambda a, b, c, s=s: P(s * .085 + c, .035 + b, -.01 + a), [(-.09, .01, .030, .020), (-.02, .022, .055, .036), (.05, 0, .034, .034), (.09, -.016, .014, .022)], slot, 16, 1.0, 4)
    K.tube(g, [P(.03, .03, -.14), P(.13, .025, -.15), P(.19, .03, -.06), P(.17, .045, .03), P(.12, .06, .07)], [.024, .022, .021, .019, .010], slot, 13, 7)
    if extra == "krawat":
        K.lathe(g, P(0, .232, .050), [(.046, -.004), (.049, .003), (.046, .010)], "bl_biala", 22, 2); K.tube(g, [P(0, .222, .098), P(0, .17, .125), P(0, .115, .140), P(0, .10, .138)], [.009, .015, .020, .003], "bl_czerwona", 11, 4)
    elif extra == "muszka":
        K.lathe(g, P(0, .232, .050), [(.046, -.004), (.049, .003), (.046, .010)], "bl_czerwona", 22, 2); [body(g, lambda a, b, c, s=s: P(s * a, .222 + c, .100 + b), [(.004, 0, .007, .006), (.030, 0, .010, .018), (.040, 0, .005, .016)], "bl_czerwona", 12, .8, 3) for s in (-1, 1)]
    elif extra == "dzwonek":
        K.lathe(g, P(0, .232, .050), [(.046, -.004), (.050, .003), (.046, .010)], "bl_niebieska", 22, 2); g.ball(*P(0, .215, .104), .014, .014, .014, "zloto", 12, 8)


def cat_face(g, slot="bl_czarna", iris="zolty", muzzle="bl_biala", extra=""):
    """Kocia głowa: szyja w (0, 0, 0), przód +Z."""
    K.skin(g, K.rings([(V(0, -.012, -.01), V(.035, 0, 0), V(0, 0, .035)), (V(0, .025, .008), V(.070, 0, 0), V(0, 0, .058)), (V(0, .062, .010), V(.080, 0, 0), V(0, 0, .064)), (V(0, .100, .004), V(.062, 0, 0), V(0, 0, .052)), (V(0, .122, 0), V(.028, 0, 0), V(0, 0, .025)), (V(0, .126, 0), V(.003, 0, 0), V(0, 0, .003))], 28, 4), slot, True)
    for s in (-1, 1):
        K.skin(g, [[V(s * (.048 + .026 * k * math.cos(t) + .012 * (1 - k)), .085 + h, .0 + .014 * k * math.sin(t)) for t in (TAU * j / 12 for j in range(12))] for h, k in ((0, 1), (.030, .72), (.058, .30), (.070, .03))], slot, True); K.skin(g, [[V(s * (.049 + .016 * k * u + .010 * (1 - k)), .098 + h, .015 - .012 * (1 - k)) for u in (-1, 0, 1)] for h, k in ((0, 1), (.022, .6), (.040, .05))], "bl_roz", False, V(s * .05, .1, -1))
        eye(g, (s * .032, .068, .056), (s * .10, 0, 1), .0195, None or iris, "bl_biala") if extra != "spi" else K.tube(g, [V(s * .014, .070, .068), V(s * .034, .061, .070), V(s * .054, .070, .056)], [.003, .005, .003], "czarny", 7, 4); g.ball(s * .016, .036, .070, .021, .016, .016, muzzle, 14, 9)
        for k in (-1, 0, 1):
            K.tube(g, [V(s * .024, .037 + k * .004, .080), V(s * .070, .040 + k * .012, .078), V(s * .112, .034 + k * .022, .058)], [.0013, .0011, .0004], "bl_biala", 4, 2)
        K.tube(g, [V(s * .014, .094, .062), V(s * .034, .099, .060), V(s * .054, .090, .048)], [.003, .0065, .002], slot if extra != "zly" else "czarny", 8, 3)
    g.ball(0, .047, .086, .0085, .006, .005, "bl_roz", 10, 7); K.tube(g, [V(-.012, .026, .083), V(0, .032, .086), V(.012, .026, .083)], .0018, "czarny", 6, 4)
    if extra == "okulary":
        [K.tube(g, [V(s * .033 + .024 * math.cos(t), .068 + .022 * math.sin(t), .080) for t in (TAU * i / 18 for i in range(20))], .0028, "bl_czarna", 7, 1, None, False) for s in (-1, 1)]; K.tube(g, [V(-.010, .070, .081), V(0, .074, .083), V(.010, .070, .081)], .0025, "bl_czarna", 6, 3)
    if extra == "zly":                                                     # szef: opaska i blizna
        K.lathe(g, V(-.032, .068, .066), [(.026, 0), (.024, .008), (0, .010)], "bl_czarna", 18, 2, (-.1, 0, 1)); K.tube(g, [V(.075, .080, .020), V(-.010, .085, .072), V(-.066, .072, .040), V(-.078, .066, .0)], .0035, "bl_czarna", 6, 4)


def war_table(g, P):
    """Stolik narady: karton zamiast blatu, mapa osiedla z rybkami, laptop, filiżanki mleka, wskaźnik laserowy."""
    S = boxer(g, P); S(-.36, .36, 0, .30, -.24, .24, "karton", .010); S(-.38, .38, .30, .312, -.26, .26, "karton", .004); S(-.03, .03, .311, .315, -.26, .26, "tasma", .001); S(-.24, .10, .3135, .3150, -.17, .13, "papier", .001)
    for i, (a, c) in enumerate(((-.18, -.10), (-.08, .05), (.02, -.08), (-.16, .06), (.05, .07))):
        K.tube(g, [P(a, .316, c), P(a, .345, c)], .0022, "stal", 5, 1); g.soft_hexa([[[P(a + x * .030, .330 + b * .018, c + z * .0015) for z in (-1, 1)] for b in (0, 1)] for x in (0, 1)], "@" + ("bl_czerwona", "zolty", "bl_czerwona", "bl_niebieska", "bl_czerwona")[i], b=.0005)
    K.tube(g, [P(-.18, .3165, -.10), P(-.13, .3165, -.02), P(-.08, .3165, .05), P(.0, .3165, .03), P(.02, .3165, -.08)], .0022, "bl_czerwona", 5, 5)
    Q = frame(P(.23, .313, .05), math.degrees(math.atan2(dirz(P)[0], dirz(P)[2])) + 200); T = boxer(g, Q); T(-.085, .085, 0, .009, -.055, .055, "stal", .004); g.soft_hexa([[[Q(a, .006 + b * .105, -.055 - b * .030 + d) for d in (-.006, 0)] for b in (0, 1)] for a in (-.085, .085)], "@stal", b=.004); g.soft_hexa([[[Q(a, .014 + b * .090, -.0535 - b * .026 + d) for d in (0, .0015)] for b in (0, 1)] for a in (-.077, .077)], "@neon_cyjan", b=.0005)
    for a, c in ((-.30, .18), (.13, -.20), (-.29, -.19)):                  # spodki z mlekiem
        K.lathe(g, P(a, .312, c), [(0, 0), (.026, 0), (.044, .012), (.041, .013), (.024, .006), (0, .006)], "bl_blekit", 20, 2); K.lathe(g, P(a, .312, c), [(0, .0095), (.033, .0095)], "bl_biala", 18, 1)
    g.boxes.append(("Karton", *(lambda A, B: (min(A[0], B[0]), max(A[0], B[0]), A[1], A[1] + .32, min(A[2], B[2]), max(A[2], B[2])))(P(-.36, 0, -.24), P(.36, 0, .24))))


def plan_board(g, P):
    """Tablica na kółkach: plan podboju świata w trzech etapach, czerwona nitka, zdjęcie psa z przekreśleniem."""
    S = boxer(g, P); S(-.52, .52, .62, 1.40, -.012, .012, "bl_biala", .008)
    for a, b, c, d in ((-.55, .55, 1.38, 1.42), (-.55, .55, .59, .64), (-.55, -.51, .60, 1.41), (.51, .55, .60, 1.41)):
        S(a, b, c, d, -.020, .020, "stal", .006)
    S(-.40, .40, .585, .600, .010, .055, "stal", .004)
    for s in (-1, 1):
        K.tube(g, [P(s * .50, .62, 0), P(s * .50, .06, 0)], .014, "stal", 10, 1); K.tube(g, [P(s * .50, .06, -.20), P(s * .50, .075, 0), P(s * .50, .06, .20)], .013, "stal", 10, 3); [K.lathe(g, P(s * .50 - .012, .03, c), [(.026, 0), (.030, .004), (.030, .020), (.026, .024)], "guma", 16, 1, P(1, 0, 0) - P(0, 0, 0)) for c in (-.20, .20)]


# --- krokodyl w wannie ---------------------------------------------------------------------------------------

def tub(g, x, z, y, fill=""):
    """Wanna na lwich łapach pełna piany (środek zostaje wolny dla krokodyla), kran, szczotka, wiadro. fill="welna": zamiast wody i piany kłębki, bez wiadra."""
    n = 44; ring = lambda a, b, h: [V(x + a * math.copysign(abs(math.cos(t)) ** .82, math.cos(t)), y + h + (.035 * abs(math.cos(t)) ** 6 if h > .6 else 0), z + b * math.copysign(abs(math.sin(t)) ** .82, math.sin(t))) for t in (TAU * j / n for j in range(n))]; K.skin(g, [ring(*q) for q in ((.42, .20, .17), (.60, .32, .20), (.72, .40, .42), (.78, .44, .62), (.84, .49, .655), (.85, .50, .675), (.82, .475, .69), (.75, .41, .665), (.70, .37, .55))], "ceramika", True, V(x, y + .42, z)); wet = not fill; wet and K.lathe(g, V(x, y, z), [(0, .54), (.30, .54)], "woda", 30, 1); hexa(g, x - .66, x + .66, y + .53, y + .555, z - .33, z + .33, "@bl_blekit" if wet else "@tk_krem", .02)
    for a in (-1, 1):
        for b in (-1, 1):
            K.tube(g, [V(x + a * .50, y + .26, z + b * .24), V(x + a * .62, y + .16, z + b * .31), V(x + a * .56, y + .05, z + b * .32)], [.050, .042, .030], "zloto", 13, 5); [g.ball(x + a * .575 + a * .012 * k, y + .022, z + b * (.335 + .010 * abs(k)) + b * .012, .017, .022, .022, "zloto", 10, 7) for k in (-1.6, 0, 1.6)]
    r = random.Random(9)
    for i in range(95 if wet else 0):                                                    # piana: gęsta przy brzegach, rzadsza w środku
        t = r.uniform(0, TAU); q = r.uniform(.55, 1) if i > 22 else r.uniform(.75, 1); k = r.uniform(.035, .095); g.ball(x + .66 * q * math.cos(t), y + .60 + r.uniform(0, .05) + (.05 if q > .8 else 0), z + .34 * q * math.sin(t), k, k * .86, k, "bl_biala", 12, 8)
    for i in range(9 if wet else 0):
        t = r.uniform(0, TAU); k = r.uniform(.03, .06); K.tube(g, [V(x + .84 * math.cos(t), y + .69, z + .49 * math.sin(t)), V(x + .87 * math.cos(t), y + .60, z + .52 * math.sin(t)), V(x + .86 * math.cos(t), y + .48 - k, z + .51 * math.sin(t))], [k * .7, k * .8, k * .4], "bl_biala", 10, 4)
    K.tube(g, [V(x - .10, y + .02, z + .60), V(x - .10, y + .82, z + .60), V(x - .10, y + .96, z + .52), V(x - .10, y + .90, z + .40)], .020, "zloto", 12, 5); [K.lathe(g, V(x - .10 + s * .10, y + .80, z + .58), [(.012, -.05), (.012, .0), (.034, .008), (.030, .030), (0, .036)], "zloto", 16, 2) for s in (-1, 1)]; K.tube(g, [V(x - .20, y + .80, z + .58), V(x, y + .80, z + .58)], .012, "zloto", 9, 1)
    g.boxes += [("Wanna", x - .82, x + .82, y, y + .69, z - .47, z + .47), ("Kran", x - .16, x - .04, y, y + .9, z + .47, z + .64)]
    if fill:
        return
    bx = x - 1.02; K.lathe(g, V(bx, y, z + .22), [(0, 0), (.115, 0), (.145, .24), (.150, .25), (.142, .25), (.112, .02), (0, .02)], "bl_niebieska", 28, 1); K.lathe(g, V(bx, y, z + .22), [(0, .19), (.134, .19)], "woda", 24, 1); K.tube(g, [V(bx - .145, y + .23, z + .22), V(bx - .10, y + .36, z + .20), V(bx + .10, y + .36, z + .20), V(bx + .145, y + .23, z + .22)], .006, "stal", 7, 6)
    K.tube(g, [V(bx + .03, y + .08, z + .22), V(bx + .10, y + .46, z + .30)], .014, "drewno_jasne", 9, 1); hexa(g, bx + .06, bx + .15, y + .44, y + .60, z + .27, z + .33, "@drewno_jasne", .012)
    for i in range(24):
        a, b = i % 4, i // 4; K.tube(g, [V(bx + .078 + a * .020, y + .455 + b * .024, z + .27), V(bx + .076 + a * .021, y + .455 + b * .025, z + .235)], .006, "bl_biala", 5, 1)


def croc_head(g):
    """Górna część głowy krokodyla (zawias szczęk w (0, 0, 0), pysk w +Z, długość .52), z kaczuszką na nosie."""
    s_ = "tk_zielen"; body(g, lambda a, b, c: V(c, .045 + b, a), [(-.22, -.03, .055, .080), (-.12, .0, .085, .115), (-.02, .012, .085, .120), (.08, -.002, .052, .098), (.24, -.014, .034, .072), (.38, -.012, .034, .070), (.455, -.010, .032, .066), (.495, -.016, .016, .046)], s_, 28, .8, 5)
    for s in (-1, 1):
        g.ball(s * .066, .130, .020, .052, .050, .056, s_, 20, 13); eye(g, V(s * .068, .142, .050), (s * .15, .05, 1), .036, "zolty"); g.ball(s * .032, .070, .455, .024, .020, .026, s_, 14, 9); g.ball(s * .032, .078, .474, .009, .008, .007, "czarny", 9, 6)
        for i in range(8):
            k = (1, .7, .8, 1.25, .7, .8, 1.1, .8)[i]; z = .46 - i * .050; K.lathe(g, V(s * (.052 + .007 * min(i, 4) + (.004 if i > 4 else 0)), .022, z), [(.011 * k, 0), (.007 * k, .018 * k), (0, .038 * k)], "kosc", 10, 2, V(s * .12, -1, 0))
    for i in range(7):
        for s in (-1, 1):
            z = -.02 - i * .032; K.lathe(g, V(s * .034, .118 - max(0, i - 2) * .010, z), [(.016, 0), (.010, .012), (0, .022)], "tk_oliwka", 8, 2, V(s * .2, 1, -.3))
    for i in range(6):
        g.ball((-1) ** i * .018, .040 + .002 * i, .16 + i * .045, .014, .008, .014, "tk_oliwka", 9, 6)
    P = lambda a, b, c: V(a, .058 + b, .375 + c); body(g, lambda a, b, c: P(c, .028 + b, a), [(-.050, .012, .010, .012), (-.032, .004, .026, .030), (.006, .0, .030, .036), (.034, .0, .020, .026)], "zolty", 18, .95, 4); g.ball(*P(0, .070, .018), .025, .024, .024, "zolty", 16, 11); body(g, lambda a, b, c: P(c, .066 + b, .040 + a), [(-.006, 0, .006, .014), (.012, 0, .005, .015), (.022, .001, .002, .010)], "pomarancz", 12, .9, 3); [g.ball(*P(s * .011, .077, .036), .0045, .0055, .004, "czarny", 8, 6) for s in (-1, 1)]


def croc_jaw(g):
    """Dolna szczęka: zawias w (0, 0, 0), język jak dywanik."""
    body(g, lambda a, b, c: V(c, -.030 + b, a), [(-.10, .0, .038, .090), (.0, .0, .034, .108), (.12, .0, .028, .092), (.28, .0, .026, .070), (.42, .0, .024, .060), (.465, .004, .012, .038)], "tk_oliwka", 24, .7, 4); body(g, lambda a, b, c: V(c, .002 + b, a), [(-.04, 0, .012, .060), (.08, .004, .014, .064), (.24, .0, .012, .048), (.35, .004, .008, .030)], "bl_roz", 18, .9, 4)
    for s in (-1, 1):
        for i in range(6):
            z = .43 - i * .056; K.lathe(g, V(s * (.046 + .008 * min(i, 4)), -.010, z), [(.010, 0), (.006, .016), (0, .032)], "kosc", 10, 2, V(s * .1, 1, 0))


# --- drobiazgi do zabawy -------------------------------------------------------------------------------------

def turtle(g, number=1, shell="tk_zielen", helmet=True):
    """Żółw wyścigowy, przód +Z, środek na podłodze: skorupa z tarczkami, naklejka z numerem, kask."""
    n = 32; dome = lambda t, h: V(.118 * math.cos(h) * math.cos(t), .036 + .088 * math.sin(h), .140 * math.cos(h) * math.sin(t)); K.skin(g, [[dome(TAU * j / n, h) for j in range(n)] for h in np.linspace(0, math.pi / 2 - .01, 9)], shell, True, V(0, 0, 0)); body(g, lambda a, b, c: V(c, .036 + b, a), [(-.150, .0, .008, .050), (-.12, 0, .017, .100), (0, 0, .020, .132), (.12, 0, .017, .100), (.150, 0, .008, .050)], "drewno_jasne", 26, 1.0, 5)
    for i in range(7):                                                     # tarczki
        t = TAU * i / 6; h = .62 if i < 6 else math.pi / 2 - .01; o = dome(t, h); N = K.unit(o - V(0, .0, 0)) if i < 6 else V(0, 1, 0); K.lathe(g, o - N * .003, [(.036, 0), (.031, .009), (.018, .013), (0, .014)], "tk_oliwka" if i < 6 else "bl_biala", 6, 1, N)
    for s in (-1, 1):
        for z, a in ((.095, .5), (-.095, -.4)):
            K.tube(g, [V(s * .075, .036, z), V(s * .125, .032, z + a * .04), V(s * .140, .012, z + a * .06)], [.030, .028, .022], "bl_mieta", 13, 4)
    K.tube(g, [V(0, .036, -.13), V(0, .026, -.165), V(.008, .02, -.185)], [.014, .010, .002], "bl_mieta", 9, 3); K.tube(g, [V(0, .045, .11), V(0, .060, .155), V(0, .085, .180)], [.030, .028, .028], "bl_mieta", 14, 4); g.ball(0, .100, .196, .040, .038, .044, "bl_mieta", 20, 13); [eye(g, V(s * .021, .110, .226), (s * .2, .05, 1), .0135) for s in (-1, 1)]; K.tube(g, [V(-.018, .086, .234), V(0, .082, .239), V(.018, .086, .234)], .0025, "czarny", 7, 4)
    if helmet:
        K.skin(g, [[V(.045 * math.cos(h) * math.cos(t), .108 + .046 * math.sin(h), .190 + .049 * math.cos(h) * math.sin(t)) for t in (TAU * j / 24 for j in range(24))] for h in np.linspace(.12, math.pi / 2 - .01, 7)], lambda i, j: "bl_biala" if j in (5, 6, 17, 18) else ("bl_czerwona", "bl_niebieska")[number % 2], True, V(0, .10, .19)); K.tube(g, [V(-.043, .112, .20), V(0, .108, .240), V(.043, .112, .20)], .006, "bl_czarna", 8, 5)


def race_track(g, P, L=1.8):
    """Tor SPEEDY 500: zielona deska z pasami, start i meta w szachownicę, trybuna z puszek."""
    S = boxer(g, P); S(-L / 2 - .10, L / 2 + .10, 0, .035, -.24, .24, "drewno_jasne", .010); S(-L / 2 - .06, L / 2 + .06, .034, .040, -.20, .20, "tk_zielen", .003); [S(-L / 2 - .05, L / 2 + .05, .040, .0415, c - .004, c + .004, "bl_biala", .0005) for c in (-.19, 0, .19)]
    for a0 in (-L / 2 + .04, L / 2 - .10):
        for i in range(12):
            for j in range(2):
                S(a0 + j * .03, a0 + .03 + j * .03, .0402, .0418, -.18 + i * .03, -.15 + i * .03, ("bl_biala", "bl_czarna")[(i + j) % 2], .0002)
    for s in (-1, 1):
        K.tube(g, [P(L / 2 - .07, .03, s * .22), P(L / 2 - .07, .56, s * .22)], .010, "bl_czerwona", 9, 1); g.ball(*P(L / 2 - .07, .57, s * .22), .018, .018, .018, "zloto", 11, 8)
    S(L / 2 - .080, L / 2 - .060, .40, .54, -.22, .22, "bl_czerwona", .004); [S(L / 2 - .083, L / 2 - .057, .485 - .03 * ((i + j) % 2) - j * .0 + .0, .515 - .03 * ((i + j) % 2), -.21 + i * .030, -.18 + i * .030, "bl_biala", .0005) for i in range(14) for j in (0,)]


def gacha(g, f):
    """Automat MYSTERY PET $5: czerwona skrzynka, kula z kapsułkami, pokrętło (osobno) i klapka."""
    P = lambda a, b, c: f.P(a, b, .20 + c); S = boxer(g, P); K.lathe(g, P(0, 0, 0), [(0, 0), (.17, 0), (.18, .02), (.05, .06), (.045, .10), (.045, .52), (.10, .56), (0, .57)], "bl_czarna", 28, 2); S(-.19, .19, .55, .92, -.17, .17, "bl_czerwona", .030); S(-.10, .10, .60, .70, .165, .185, "stal", .008); S(-.075, .075, .615, .685, .180, .188, "czarny", .003)
    K.lathe(g, P(0, .92, 0), [(.17, 0), (.185, .015), (.17, .035), (.12, .045)], "stal", 32, 2); K.lathe(g, P(0, .955, 0), [(.12, 0), (.185, .05), (.215, .13), (.205, .22), (.15, .29), (.10, .315)], "sloik", 34, 4); K.lathe(g, P(0, 1.265, 0), [(.12, 0), (.125, .02), (.09, .05), (.03, .06), (.026, .08), (.036, .095), (0, .115)], "bl_czerwona", 30, 3); r = random.Random(6)
    for i in range(34):
        a = r.uniform(0, TAU); h = r.uniform(.02, .21); q = r.uniform(.0, .15 if h > .05 else .10); o = P(q * math.cos(a), .985 + h, q * math.sin(a)); D = K.unit(V(r.gauss(0, 1), r.gauss(0, 1) + .6, r.gauss(0, 1))); c = r.choice(("bl_czerwona", "zolty", "bl_mieta", "bl_roz", "bl_niebieska", "tk_fiolet")); K.lathe(g, o, [(.034, 0), (.028, .020), (.016, .031), (0, .035)], c, 14, 2, D); K.lathe(g, o, [(.034, 0), (.028, .020), (.016, .031), (0, .035)], "bl_biala", 14, 2, -D)


def gacha_knob(g):
    """Pokrętło automatu, oś Z w (0, 0, 0)."""
    K.lathe(g, V(0, 0, 0), [(.066, 0), (.070, .008), (.060, .018), (.018, .020)], "stal", 28, 2, (0, 0, 1)); hexa(g, -.058, .058, -.016, .016, .014, .050, "@zloto", .012); hexa(g, -.004, .004, .010, .022, .046, .052, "@bl_czerwona", .002)


def hamster(g):
    """Chomik-kurier: kask z lampką, pelerynka, policzki pełne przesyłek. Biegnie w +Z, spód w y = 0."""
    b, w = "tk_pomarancz", "bl_biala"; body(g, lambda a, bb, c: V(c, .060 + bb, a), [(-.072, .0, .024, .026), (-.045, .004, .052, .054), (0, .004, .056, .056), (.040, .010, .046, .048), (.062, .012, .030, .032)], b, 22, 1.0, 4); g.ball(0, .080, .062, .046, .042, .044, b, 20, 13); g.ball(0, .040, .0, .040, .034, .058, w, 16, 10)
    for s in (-1, 1):
        g.ball(s * .030, .066, .086, .026, .023, .022, w, 14, 9); g.ball(s * .036, .118, .050, .015, .016, .008, "bl_roz", 12, 8); eye(g, V(s * .021, .090, .095), (s * .25, 0, 1), .0105); [K.tube(g, [V(s * .028, .035, z), V(s * .034, .014, z + .012), V(s * .034, .005, z + .024)], [.013, .011, .008], "bl_roz", 9, 3) for z in (.030, -.040)]
    g.ball(0, .076, .106, .008, .006, .005, "bl_roz", 9, 6); hexa(g, -.007, .007, .050, .063, .100, .105, "@bl_biala", .002)
    K.skin(g, [[V(.042 * math.cos(h) * math.cos(t), .096 + .036 * math.sin(h), .058 + .043 * math.cos(h) * math.sin(t)) for t in (TAU * j / 22 for j in range(22))] for h in np.linspace(.10, math.pi / 2 - .01, 6)], "bl_czerwona", True, V(0, .09, .058)); K.lathe(g, V(0, .118, .088), [(.011, 0), (.010, .010), (0, .012)], "swiatlo", 12, 2, V(0, .2, 1))
    K.skin(g, [[V(u * (.030 + .030 * t), .104 - .030 * t + .008 * math.sin(t * 7), .030 - .125 * t + .006 * math.cos(u * 6)) for u in np.linspace(-1, 1, 9)] for t in np.linspace(0, 1, 8)], "bl_niebieska", False, V(0, 0, 0))


def treat_jar(g):
    """Słój smakołyków z łapą (potrząśnięty zwołuje uciekinierów), spód w (0, 0, 0)."""
    K.lathe(g, V(0, 0, 0), [(0, 0), (.075, 0), (.085, .010), (.090, .10), (.080, .165), (.062, .185), (.062, .195)], "sloik", 28, 3); r = random.Random(3)
    for i in range(24):
        a = r.uniform(0, TAU); q = .068 * math.sqrt(r.random()); o = V(q * math.cos(a), .016 + r.uniform(0, .105), q * math.sin(a)); d = K.unit(V(r.gauss(0, 1), r.gauss(0, .5), r.gauss(0, 1))); K.tube(g, [o - d * .016, o + d * .016], .0055, "tk_braz", 7, 1); [g.ball(*(o + d * .017 * s + np.cross(d, V(0, 1, 0)) * .005 * k), .007, .007, .007, "tk_braz", 7, 5) for s in (-1, 1) for k in (-1, 1)]
    K.lathe(g, V(0, .195, 0), [(.070, 0), (.074, .006), (.074, .026), (.050, .034), (.020, .036), (.018, .046), (.028, .056), (0, .066)], "bl_czerwona", 28, 2); paw(g, V(0, .085, .0865), V(0, 0, 1), .62, "bl_czerwona")


def register(g, P):
    """Stara kasa: korba, klawisze jak cukierki, okienko z kwotą, szuflada z kością."""
    S = boxer(g, P); S(-.20, .20, 0, .10, -.17, .17, "bl_czerwona", .018); S(-.19, .19, .012, .075, .165, .185, "drewno_jasne", .006); K.lathe(g, P(0, .044, .185), [(.010, 0), (.016, .010), (0, .016)], "zloto", 12, 2, dirz(P)); g.soft_hexa([[[P(a, .10 + b * (.20 if c < 0 else .03), c) for c in (-.16, .15)] for b in (0, 1)] for a in (-.185, .185)], "@bl_czerwona", b=.020); S(-.15, .15, .28, .39, -.155, -.10, "bl_czerwona", .016); S(-.125, .125, .305, .37, -.102, -.096, "ekran", .003); S(-.10, .06, .322, .353, -.0965, -.0945, "neon_zolty", .001); S(-.17, .17, .385, .405, -.17, -.09, "zloto", .008)
    for i in range(15):
        a, b = i % 5, i // 5; z = .11 - b * .075; K.lathe(g, P(-.12 + a * .060, .135 + (.15 - z) * .55, z), [(.019, -.006), (.021, .010), (.016, .018), (0, .020)], ("bl_biala", "zolty", "bl_mieta")[b], 14, 2, P(0, 1, .5) - P(0, 0, 0))
    K.tube(g, [P(.20, .16, -.03), P(.245, .16, -.03), P(.250, .27, .02)], .009, "stal", 9, 4); g.ball(*P(.250, .285, .025), .020, .022, .020, "bl_czarna", 13, 9); K.tube(g, [P(-.03, .10, .165), P(.03, .098, .200)], .007, "kosc", 8, 1); [g.ball(*P(a, .10, c), .009, .009, .009, "kosc", 8, 6) for a, c in ((-.034, .158), (-.026, .166), (.034, .195), (.030, .206))]


def counter(g, x0, x1, z0, z1, y, h, front="bl_mieta", top="drewno_jasne", ax="z", sd=-1, panels=4, paws="bl_biala"):
    """Lada z płycinami i łapkami; front od strony sd osi ax."""
    hexa(g, x0 + .01, x1 - .01, y, y + .08, z0 + .03, z1 - .03, "@bl_czarna", .006); hexa(g, x0, x1, y + .07, y + h - .05, z0, z1, "@" + front, .020); hexa(g, x0 - .04, x1 + .04, y + h - .055, y + h, z0 - .045, z1 + .02, "@" + top, .018); a0, a1 = (x0, x1) if ax == "z" else (z0, z1); c = (z0 if sd < 0 else z1) if ax == "z" else (x0 if sd < 0 else x1); w = (a1 - a0) / panels
    for i in range(panels):
        u0, u1 = a0 + w * i + .035, a0 + w * (i + 1) - .035; B = (lambda p, q, v0, v1, d0, d1, sl, k: hexa(g, p, q, v0, v1, *sorted((c + sd * d0, c + sd * d1)), "@" + sl, k)) if ax == "z" else (lambda p, q, v0, v1, d0, d1, sl, k: hexa(g, *sorted((c + sd * d0, c + sd * d1)), v0, v1, p, q, "@" + sl, k)); B(u0, u1, y + .13, y + h - .10, -.004, .014, top, .010); B(u0 + .035, u1 - .035, y + .165, y + h - .135, .008, .020, front, .010); o = V((u0 + u1) / 2, y + h * .48, c + sd * .020) if ax == "z" else V(c + sd * .020, y + h * .48, (u0 + u1) / 2); paw(g, o, V(0, 0, sd) if ax == "z" else V(sd, 0, 0), min(1.5, (u1 - u0) * 3), paws) if paws else None


def groom_table(g, P):
    """Różowy stół fryzjerski na hydraulice, suszarka-hełm na wysięgniku, wózek z wałkami i nożyczkami."""
    S = boxer(g, P); K.lathe(g, P(0, 0, 0), [(0, 0), (.30, 0), (.32, .02), (.26, .05), (.12, .075), (.075, .11), (.075, .40), (.055, .42), (.055, .70), (0, .70)], "chrom", 34, 2); body(g, lambda a, b, c: P(a, .755 + b, c), [(-.52, 0, .018, .22), (-.48, 0, .045, .29), (0, .004, .050, .30), (.48, 0, .045, .29), (.52, 0, .018, .22)], "bl_roz", 26, .4, 4); [K.tube(g, [P(.10 * s, .16, .10), P(.16 * s, .13, .24), P(.22 * s, .13, .30)], .012, "chrom", 9, 4) for s in (-1, 1)]
    K.tube(g, [P(.46, .74, -.22), P(.47, 1.40, -.24), P(.40, 1.98, -.20), P(.16, 2.06, -.06), P(.02, 1.96, .0)], .020, "chrom", 12, 7); K.lathe(g, P(0, 1.56, .0), [(.175, .0), (.190, .02), (.200, .12), (.165, .26), (.09, .345), (.05, .36), (.05, .40), (0, .41)], "bl_mieta", 36, 4); K.lathe(g, P(0, 1.565, .0), [(.172, .0), (.165, .12), (.12, .24), (0, .27)], "bl_biala", 30, 3)
    for i in range(9):
        t = TAU * i / 9; K.lathe(g, P(.199 * math.cos(t), 1.66, .199 * math.sin(t)), [(.016, 0), (.012, .006), (0, .007)], "bl_roz", 12, 2, P(math.cos(t), 0, math.sin(t)) - P(0, 0, 0))
    Q = lambda a, b, c: P(-.78 + a, b, .04 + c); T = boxer(g, Q); [T(-.17, .17, v, v + .025, -.14, .14, "bl_roz", .008) for v in (.16, .46, .76)]; [K.tube(g, [Q(a, .04, c), Q(a, .84, c)], .011, "chrom", 9, 1) for a in (-.155, .155) for c in (-.125, .125)]; [g.ball(*Q(a, .035, c), .030, .035, .030, "guma", 12, 8) for a in (-.155, .155) for c in (-.125, .125)]
    for i in range(7):
        K.lathe(g, Q(-.11 + .055 * (i % 4), .795 + .026 * (i // 4), -.07 + .05 * (i // 4)), [(.022, 0), (.024, .004), (.024, .056), (.022, .06)], ("bl_roz", "bl_mieta", "zolty")[i % 3], 14, 1, dirz(P))
    K.tube(g, [Q(.02, .79, .05), Q(.13, .79, .11)], .006, "stal", 7, 1); K.tube(g, [Q(.02, .795, .10), Q(.13, .79, .06)], .006, "stal", 7, 1); [K.tube(g, [Q(.02 + .018 * math.cos(t), .792, z + .018 * math.sin(t)) for t in (TAU * i / 12 for i in range(14))], .005, "bl_czerwona", 7, 1, None, False) for z in (.038, .112)]
    for i, (sl, h) in enumerate((("bl_blekit", .17), ("bl_roz", .20), ("zolty", .14))):
        K.lathe(g, Q(-.10 + i * .10, .485, 0), [(0, 0), (.034, 0), (.036, .01), (.034, h * .7), (.016, h * .82), (.016, h * .92), (.024, h * .93), (.022, h), (0, h)], sl, 18, 2)


PARTS = {"ryba_a": lambda g: fish(g), "ryba_b": lambda g: fish(g, "bl_niebieska", "zolty", "zolty", "skalar"), "ryba_c": lambda g: fish(g, "zolty", "bl_biala", "pomarancz", "kula"), "ryba_d": lambda g: fish(g, "bl_roz", "bl_biala", "bl_roz", "garnitur"), "ryba_e": lambda g: fish(g, "tk_fiolet", "tk_fiolet", "bl_mieta", "latarnik"),
         "pies_glowa": dog_head, "pies_zuchwa": dog_jaw, "kot_szef": lambda g: cat_face(g, "tk_szary", "zolty", "bl_biala", "zly"), "kot_rudy": lambda g: cat_face(g, "tk_pomarancz", "tk_zielen", "bl_biala", "okulary"), "kot_czarny": lambda g: cat_face(g, "bl_czarna", "zolty", "bl_czarna"),
         "krokodyl": croc_head, "krok_szczeka": croc_jaw, "zolw_a": lambda g: turtle(g, 1), "zolw_b": lambda g: turtle(g, 2, "tk_braz"), "galka": gacha_knob, "chomik_kurier": hamster, "smakolyki": treat_jar}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
