"""Klocki domku teściowej (missions.tesciowa): zegar odliczający do 18:00, telefon na serwetce, porcelanowe koty z monitoringu, kosz filcowych kapci,
mop, dywanik do zamiatania pod dywan, wieża kotletów."""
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
from hoard import shift
from micro import hexa
from stapl import body, frame
from zookit import cat_body, cat_face

TAU = math.tau


def doom_frame(g, P, R=.46):
    """Zegar jak na dworcu: złota rama z syreną na czubku, liście, dwa dzwony jak w budziku; tarczę dokleja dom, wskazówki rusza gra. Oś w (0, 0, 0)."""
    Z = dirz(P); K.lathe(g, P(0, 0, 0), [(0, 0), (R + .02, 0), (R + .05, .015), (R + .06, .045), (R + .035, .075), (R + .005, .070), (R - .010, .045), (R - .015, .030), (0, .030)], "zloto", 56, 3, Z); K.lathe(g, P(0, 0, 0), [(R + .062, .020), (R + .070, .032), (R + .062, .044)], "bl_czerwona", 56, 2, Z)
    for i in range(12):
        t = TAU * i / 12; g.ball(*P((R + .040) * math.cos(t), (R + .040) * math.sin(t), .070), .016, .016, .012, "drewno_mahon", 10, 7)
    for s in (-1, 1):                                                      # dzwony i młoteczki
        o = P(s * .27, R + .115, .03); D = K.unit(P(s * .55, 1, 0) - P(0, 0, 0)); K.lathe(g, o, [(.105, 0), (.110, .010), (.098, .055), (.060, .092), (.015, .104), (.012, .125), (.020, .135), (0, .146)], "zloto", 30, 3, D); K.tube(g, [P(s * .20, R + .02, .03), o], .014, "stal", 9, 1); K.tube(g, [P(0, R + .05, .03), P(s * .06, R + .14, .03), P(s * .12, R + .17, .03)], .008, "stal", 8, 3); g.ball(*P(s * .13, R + .175, .03), .020, .020, .020, "bl_czarna", 11, 8)
        K.tube(g, [P(s * .24, -R - .01, .03), P(s * .30, -R - .10, .05), P(s * .34, -R - .12, .07)], [.026, .024, .030], "zloto", 12, 4)
        for k in range(3):                                                 # liście po bokach
            a = -.25 + k * .25; p = P(s * (R + .05), a * .7, .03); d = K.unit(P(s, a + .3, 0) - P(0, 0, 0)); K.feather(g, p, d, Z, .13, .034, "zloto", .2)
    K.lathe(g, P(0, R + .045, .035), [(.055, 0), (.060, .012), (.052, .030)], "bl_czarna", 22, 2); K.lathe(g, P(0, R + .07, .035), [(.046, 0), (.046, .055), (.030, .080), (0, .085)], "neon", 22, 3)


def hand(g, l, w, slot="bl_czarna"):
    """Wskazówka: od (0, 0, 0) w górę, z serduszkiem przy końcu."""
    slab(lambda a, b, t: V(a, b, t), g, [(-w * .5, -.07), (w * .5, -.07), (w * .42, l * .62), (w * 1.5, l * .72), (w * 1.1, l * .82), (0, l), (-w * 1.1, l * .82), (-w * 1.5, l * .72), (-w * .42, l * .62)], 0, .008, slot, 3, .002); K.lathe(g, V(0, 0, 0), [(w * 1.5, -.002), (w * 1.5, .010), (w * .8, .014), (0, .015)], slot, 18, 1, (0, 0, 1))


def doily(g, P, r, y=0.0, slot="bl_biala"):
    """Szydełkowa serwetka: ząbki na brzegu, opada za krawędź."""
    n = 72; K.skin(g, [[P(q * r * (1 + (.05 * abs(math.sin(9 * t)) if q > .9 else 0)) * math.cos(t), y + h, q * r * (1 + (.05 * abs(math.sin(9 * t)) if q > .9 else 0)) * math.sin(t)) for t in (TAU * j / n for j in range(n))] for q, h in ((.02, .003), (.5, .0035), (.92, .003), (1.0, .001))], slot, True, P(0, y - 1, 0)); [K.lathe(g, P(r * q * math.cos(t), y + .0035, r * q * math.sin(t)), [(r * .05, 0), (r * .035, .0025), (0, .001)], slot, 9, 1) for q, m in ((.35, 8), (.68, 14)) for t in (TAU * i / m for i in range(m))]


def phone_table(g, P):
    """Stoliczek pod telefon: gięte nóżki, serwetka, notes, szklanka po herbacie, zdjęcie zięcia przekreślone. Blat .72."""
    w = "drewno_mahon"
    for a in (-1, 1):
        for c in (-1, 1):
            K.tube(g, [P(a * .19, .70, c * .14), P(a * .22, .50, c * .165), P(a * .175, .22, c * .125), P(a * .215, .02, c * .160)], [.026, .022, .016, .020], w, 12, 6)
    S = boxer(g, P); S(-.23, .23, .60, .695, -.17, .17, w, .014); slab(lambda a, b, t: P(a, .69 + t, b), g, [(-.27, -.20), (0, -.22), (.27, -.20), (.28, 0), (.27, .20), (0, .22), (-.27, .20), (-.28, 0)], 0, .030, w, 5, .010); S(-.12, .12, .62, .68, .165, .178, "drewno_ciemne", .006); K.lathe(g, P(0, .65, .178), [(.010, 0), (.016, .012), (0, .020)], "zloto", 12, 2, dirz(P)); doily(g, P, .20, .720)
    K.lathe(g, P(-.20, .720, .13), [(0, 0), (.024, 0), (.028, .070), (.025, .070), (.021, .006), (0, .005)], "sloik", 16, 1); K.lathe(g, P(-.20, .720, .13), [(0, .006), (.021, .006), (.0225, .03), (0, .031)], "tk_braz", 14, 1); Q = boxer(g, frame(P(.19, .721, .11), 20)); Q(-.045, .045, 0, .010, -.06, .06, "papier", .002); K.tube(g, [P(.17, .736, .07), P(.23, .736, .14)], .004, "bl_czerwona", 6, 1)


def phone_base(g):
    """Czerwony telefon z tarczą, środek spodu w (0, 0, 0), przód +Z; słuchawka osobno."""
    c = "bl_czerwona"; g.soft_hexa([[[V(a * (1 - .32 * b), b * .085, (c_ * (.085 - .035 * b)) - .010 * b) for c_ in (-1, 1)] for b in (0, 1)] for a in (-.105, .105)], "@" + c, b=.022); hexa(g, -.112, .112, -.002, .012, -.092, .092, "@bl_czarna", .006); n = K.unit(V(0, .75, .62)); o = V(0, .058, .052); K.lathe(g, o, [(.056, -.004), (.056, .008), (.050, .012), (.016, .010), (.014, .013), (0, .013)], "bl_biala", 30, 2, n); u, v = V(1, 0, 0), np.cross(n, V(1, 0, 0))
    for i in range(10):
        t = TAU * i / 12 + .5; K.lathe(g, o + (u * math.cos(t) + v * math.sin(t)) * .034 + n * .0115, [(.0075, 0), (.006, .001), (0, .0005)], "czarny", 10, 1, n)
    for s in (-1, 1):
        K.tube(g, [V(s * .050, .080, -.018), V(s * .055, .108, -.018), V(s * .070, .114, -.018)], [.012, .010, .008], c, 11, 3); K.tube(g, [V(s * .050, .090, -.030), V(s * .055, .112, -.034)], .008, c, 9, 2)
    K.tube(g, [V(-.10, .02, -.03)] + [V(-.125 - .018 * math.cos(i * 1.3) - .002 * i, .012 + .012 * abs(math.sin(i * .65)), -.05 + .012 * i) for i in range(14)], .005, "bl_czarna", 6, 4)


def phone_handset(g):
    """Słuchawka, środek w (0, 0, 0), wzdłuż X."""
    c = "bl_czerwona"; K.tube(g, [V(-.088, -.010, 0), V(-.055, .014, 0), V(0, .022, 0), V(.055, .014, 0), V(.088, -.010, 0)], [.022, .015, .0145, .015, .022], c, 15, 6)
    for s in (-1, 1):
        K.lathe(g, V(s * .092, .004, 0), [(.018, -.002), (.030, .010), (.032, .028), (.026, .034), (0, .034)], c, 20, 2, V(-s * .12, -1, 0)); [g.ball(s * .096 + .010 * math.cos(t), -.0305, .010 * math.sin(t), .0025, .002, .0025, "czarny", 6, 4) for t in (TAU * k / 5 for k in range(5))]


def china_cat(g, P):
    """Porcelanowy kot bez głowy: biały w niebieskie kwiatki, złote łapki."""
    cat_body(g, P, "bl_biala", None, "dzwonek")
    for a, b, c in ((.085, .10, -.02), (-.085, .09, -.03), (.060, .17, .02), (-.062, .165, .015), (.05, .06, .075), (-.045, .055, .078)):
        o = P(a, b, c); n = K.unit(o - P(0, b, -.01)); u = K.unit(np.cross(V(0, 1, 0), n)); v = np.cross(n, u); [g.ball(*(o + n * .012 + (u * math.cos(t) + v * math.sin(t)) * .012), .008, .008, .008, "bl_niebieska", 8, 6) for t in (TAU * k / 5 for k in range(5))]; g.ball(*(o + n * .016), .006, .006, .006, "zloto", 8, 6)


def china_face(g):
    cat_face(g, "bl_biala", "bl_niebieska", "bl_biala"); [g.ball(s * .058, .050, .052, .012, .009, .006, "bl_roz", 10, 7) for s in (-1, 1)]; K.tube(g, [V(-.03, .118, .035), V(0, .126, .036), V(.03, .118, .035)], [.003, .005, .003], "zloto", 8, 4)


def shelf_cats(g, f, n=5, w=2.0):
    """Półka z monitoringiem: korona z koronki, tabliczka, mrugające diody pod każdym kotem."""
    P = lambda a, b, c: f.P(a, b, c); S = boxer(g, P); S(-w / 2, w / 2, -.035, 0, .0, .27, "drewno_mahon", .012); S(-w / 2, w / 2, -.055, -.030, .0, .285, "drewno_ciemne", .008)
    for s in (-1, 0, 1):
        slab(lambda a, b, t, s=s: P(s * (w / 2 - .12) + t, b, a), g, [(0, -.04), (.22, -.04), (.20, -.08), (.09, -.12), (.05, -.24), (0, -.28)], -.014, .014, "drewno_mahon", 4, .006)
    for i in range(n):
        a = -w / 2 + w * (i + .5) / n; Q = lambda x, y, z, a=a: P(a + x, y, .135 + z); doily(g, Q, .115, .0); K.lathe(g, P(a, -.043, .285), [(.007, 0), (.007, .004), (0, .006)], "neon", 10, 1, f.n)


def slippers_box(g, P):
    """Kosz filcowych kapci jak w muzeum: skrzynia, sterta kapci na gumkach."""
    S = boxer(g, P); w = "drewno_jasne"
    for a, b, c, d in ((-.30, .30, .16, .185), (-.30, .30, -.185, -.16), (-.30, -.275, -.17, .17), (.275, .30, -.17, .17)):
        [S(a, b, v, v + .085, c, d, w, .006) for v in (.02, .12, .22)]
    S(-.28, .28, .02, .04, -.165, .165, w, .004); [S(s * .285 - .018, s * .285 + .018, 0, .32, c - .018, c + .018, "drewno_ciemne", .005) for s in (-1, 1) for c in (-.165, .165)]; r = random.Random(4)
    for i in range(11):
        o = P(r.uniform(-.19, .19), .20 + .022 * i, r.uniform(-.09, .09)); t = r.uniform(0, TAU); slipper(g, frame(o, math.degrees(t), 1, r.uniform(-18, 18)), ("tk_szary", "tk_braz", "tk_szary", "tk_granat")[i % 4])


def slipper(g, P, slot):
    """Filcowy kapeć muzealny: płaska podeszwa, zawinięty nos, gumka. Dł. .30 wzdłuż X."""
    slab(lambda a, b, t: P(a, t, b), g, [(-.14, -.045), (-.02, -.050), (.10, -.062), (.15, -.030), (.155, .02), (.10, .058), (-.02, .048), (-.14, .045), (-.165, 0)], 0, .016, slot, 4, .005); K.skin(g, [[P(a, .014 + h * math.sin(math.pi * q), (q - .5) * w) for q in np.linspace(0, 1, 11)] for a, h, w in ((-.005, .046, .100), (.05, .050, .112), (.10, .040, .112), (.14, .018, .070), (.153, .004, .03))], slot, False, P(.06, -.2, 0)); K.tube(g, [P(-.09, .012, -.048), P(-.10, .055, -.030), P(-.10, .062, 0), P(-.10, .055, .030), P(-.09, .012, .048)], .005, "tk_krem", 7, 4)


def bucket(g, P):
    """Wiadro z wyciskaczem i żółtym trójkątem „mokro”; mop osobno."""
    K.lathe(g, P(0, 0, 0), [(0, 0), (.125, 0), (.135, .02), (.160, .27), (.170, .28), (.166, .292), (.152, .285), (.128, .03), (0, .025)], "bl_niebieska", 34, 2); K.lathe(g, P(0, 0, 0), [(0, .20), (.146, .20)], "woda", 28, 1); r = random.Random(2)
    for i in range(16):
        a, q, k = r.uniform(0, TAU), r.uniform(.05, .13), r.uniform(.015, .032); g.ball(*P(q * math.cos(a), .205, q * math.sin(a)), k, k * .7, k, "bl_biala", 9, 6)
    K.lathe(g, P(0, .285, -.075), [(.045, -.06), (.075, 0), (.080, .012), (.070, .014), (.040, -.055)], "zolty", 22, 2); K.tube(g, [P(-.166, .27, 0), P(-.13, .40, .02), P(0, .46, .03), P(.13, .40, .02), P(.166, .27, 0)], .007, "stal", 8, 6)


def mop(g):
    """Mop: trzonek w górę od (0, 0, 0), frędzle na podłodze."""
    K.tube(g, [V(0, .06, 0), V(0, .70, .0), V(0, 1.30, 0)], .013, "drewno_jasne", 10, 1); K.lathe(g, V(0, .055, 0), [(.040, 0), (.046, .012), (.030, .05), (.016, .085)], "bl_czerwona", 20, 2); r = random.Random(6)
    for i in range(34):
        a = TAU * i / 34 + r.uniform(-.1, .1); l = r.uniform(.12, .19); K.tube(g, [V(.030 * math.cos(a), .060, .030 * math.sin(a)), V(.075 * math.cos(a), .045, .075 * math.sin(a)), V(l * math.cos(a + .15), .012, l * math.sin(a + .15)), V((l + .035) * math.cos(a + .3), .008, (l + .035) * math.sin(a + .3))], [.009, .011, .012, .008], ("bl_biala", "tk_krem", "tk_szary")[i % 3], 7, 4)


def rug_dome(g, R=.62):
    """Szmaciany dywanik w kręgi jako kopuła o wysokości 1 (gra spłaszcza ją do guzka): im więcej pod spodem, tym wyżej."""
    n = 56; pal = ("bl_czerwona", "tk_krem", "tk_granat", "tk_krem", "tk_zielen", "tk_krem", "bl_czerwona", "zolty", "tk_granat", "bl_czerwona"); q = np.linspace(0, 1, 21); f = lambda t: math.exp(-(t / .42) ** 2) * (1 - t ** 4)
    K.skin(g, [[V(max(t, .004) * R * math.cos(a), f(t), max(t, .004) * R * math.sin(a)) for a in (TAU * j / n for j in range(n))] for t in q], lambda i, j: pal[i // 2], True, V(0, -9, 0))


def rug_flat(g, x, z, y, R=.62):
    n = 56; pal = ("bl_czerwona", "tk_krem", "tk_granat", "tk_krem", "tk_zielen", "tk_krem", "bl_czerwona", "zolty", "tk_granat", "bl_czerwona")
    for i in range(10):
        r = R * (i + .5) / 10; K.tube(g, [V(x + r * math.cos(a), y + .008, z + r * math.sin(a)) for a in (TAU * k / n for k in range(n + 2))], R / 21, pal[i], 8, 1, lambda j: 1 + .06 * (j % 2), False) if i >= 9 else None
    for i in range(30):
        a = TAU * i / 30; K.tube(g, [V(x + R * 1.0 * math.cos(a), y + .006, z + R * math.sin(a)), V(x + (R + .06) * math.cos(a + .03), y + .004, z + (R + .06) * math.sin(a + .03))], [.007, .004], "tk_krem", 5, 1)


def cutlets(g, P):
    """Schabowe na niedzielę: trzy półmiski i wieża, w środku tłuczek i mąka na desce. P: blat w y = 0, przód +Z."""
    r = random.Random(8)
    def cut(o, k=1.0):
        t = r.uniform(0, TAU); n = 18; ph = r.uniform(0, TAU); K.skin(g, [[V(o[0] + q * k * (.062 + .010 * math.sin(2 * a + ph) + .004 * math.sin(7 * a)) * math.cos(a + t), o[1] + h + .003 * math.sin(3 * a + ph), o[2] + q * k * (.048 + .008 * math.sin(3 * a + ph)) * math.sin(a + t)) for a in (TAU * j / n for j in range(n))] for h, q in ((0, .6), (.002, .96), (.009, 1.03), (.016, .96), (.018, .5), (.017, .02))], ("pomarancz", "tk_musztarda", "drewno_jasne")[r.randrange(3)], True, V(*o))
    for a, m in ((-.34, 13), (.02, 21), (.36, 9)):
        K.lathe(g, P(a, 0, 0), [(0, 0), (.09, 0), (.135, .014), (.140, .018), (.130, .019), (.09, .008), (0, .008)], "bl_biala", 32, 2)
        for i in range(m):
            q = .038 * (1 - i / m) + .012; t = i * 2.2; cut(P(a + q * math.cos(t), .012 + .0155 * i, q * math.sin(t)))
    S = boxer(g, lambda a, b, c: P(.70 + a, b, c)); S(-.13, .13, 0, .022, -.10, .10, "drewno_jasne", .008); K.tube(g, [P(.62, .045, .05), P(.76, .050, -.02)], .012, "drewno_ciemne", 9, 1); hexa_(g, frame(P(.79, .052, -.035), 26), -.030, .030, -.026, .026, -.026, .026, "stal", .006); [g.ball(*P(.64 + r.uniform(-.06, .10), .024, r.uniform(-.07, .06)), r.uniform(.012, .035), .003, r.uniform(.012, .03), "bl_biala", 9, 5) for _ in range(8)]


def gilt(g, P, k):
    """Złocona rama portretu (środek w (0, 0, 0), płótno 2k x 2k na z = .030): falista listwa, muszla na górze, liście w narożnikach."""
    S = boxer(g, P); S(-k - .01, k + .01, -k - .01, k + .01, 0, .024, "czarny", .003); Z = dirz(P); w = .05 + .05 * k
    for i in range(4):
        t = i * math.pi / 2; Q = lambda a, b, c, t=t: P(a * math.cos(t) - b * math.sin(t), a * math.sin(t) + b * math.cos(t), c); prof = [(k - .008, .020), (k - .002, .040), (k + w * .3, .046), (k + w * .5, .062), (k + w * .85, .056), (k + w, .030), (k + w, 0)]
        K.skin(g, [[Q(e * r_, r_, c + (.006 * abs(math.sin(e * 9)) if 2 < j < 5 else 0)) for e in np.linspace(-1, 1, 25)] for j, (r_, c) in enumerate(prof)], "zloto", False, Q(0, k, -1)); o = Q(k + w * .4, k + w * .4, .050)
        for a in (-.5, 0, .5):
            q = t + math.pi / 4 + a; K.feather(g, o, K.unit(P(math.cos(q), math.sin(q), 0) - P(0, 0, 0)), Z, .10 * (.7 + k * .5), .026, "zloto", .2)
        g.ball(*o, .018, .018, .014, "zloto", 12, 8)
    for i in range(7):
        q = math.pi * (.14 + .72 * i / 6); K.feather(g, P(0, k + w * .5, .052), K.unit(P(math.cos(q), math.sin(q), 0) - P(0, 0, 0)), Z, .13 * (.7 + k * .5), .030, "zloto", .25)
    g.ball(*P(0, k + w * .6, .066), .024, .024, .018, "zloto", 14, 10)


def sideboard(g, P, w=1.36, d=.44, h=.86):
    """Kredens pod kotlety (przód +Z, tył w z = 0): gięte drzwiczki z rozetą, dwie szuflady, serweta zwisająca z blatu."""
    S = boxer(g, P); m, j = "drewno_mahon", "drewno_ciemne"; hw = w / 2; S(-hw, hw, .10, h - .03, 0, d - .02, m, .010); S(-hw - .03, hw + .03, h - .035, h, 0, d + .02, j, .012); S(-hw - .01, hw + .01, .08, .12, 0, d - .005, j, .010); Z = dirz(P)
    for a in (-1, 1):
        for c in (.05, d - .06):
            K.lathe(g, P(a * (hw - .06), 0, c), [(.018, 0), (.032, .02), (.022, .05), (.034, .08), (.034, .10)], j, 16, 3)
    for i in range(3):
        o = -hw + w * (i + .5) / 3; q = w / 6 - .025; S(o - q, o + q, h - .20, h - .06, d - .03, d - .002, m, .010); K.tube(g, [P(o - .05, h - .13, d), P(o - .03, h - .145, d + .022), P(o + .03, h - .145, d + .022), P(o + .05, h - .13, d)], .006, "zloto", 9, 5)
        S(o - q, o + q, .15, h - .23, d - .03, d - .002, m, .010); S(o - q + .05, o + q - .05, .20, h - .28, d - .010, d + .006, j, .012); K.lathe(g, P(o, .39, d + .004), [(.060, 0), (.055, .008), (.030, .006), (.022, .014), (0, .016)], "zloto", 24, 2, Z); [K.feather(g, P(o + .03 * math.cos(t), .39 + .03 * math.sin(t), d + .008), K.unit(P(math.cos(t), math.sin(t), 0) - P(0, 0, 0)), Z, .075, .022, "drewno_jasne", .1) for t in (TAU * k / 8 for k in range(8))]; K.lathe(g, P(o + q - .035, .44, d), [(.008, 0), (.008, .012), (.015, .018), (0, .028)], "zloto", 12, 2, Z)
    n = 40; K.skin(g, [[P(a * (hw - .10), h + .003 - v, c) for a in np.linspace(-1, 1, n + 1)] for c, v in ((.04, 0), (.20, 0), (d + .012, 0), (d + .030, .012), (d + .034, .07))] + [[P(a * (hw - .10), h - .085 - .030 * abs(math.sin(a * 9 * math.pi / 2)), d + .035) for a in np.linspace(-1, 1, n + 1)]], "bl_biala", False, P(0, h - .5, d - .2))


def shoeprint(g):
    """Błotnisty odcisk buta, środek w (0, 0, 0), czubek -Z."""
    slab(lambda a, b, t: V(a, t, b), g, [(-.040, .02), (-.046, -.06), (-.034, -.125), (0, -.142), (.034, -.125), (.046, -.06), (.036, .02)], 0, .0025, "tk_braz", 4, .001); slab(lambda a, b, t: V(a, t, b), g, [(-.034, .055), (.034, .055), (.036, .105), (0, .130), (-.036, .105)], 0, .0025, "tk_braz", 4, .001)
    for i in range(4):
        hexa(g, -.034, .034, .0022, .0034, -.105 + i * .032, -.092 + i * .032, "@czekolada", .0004)


PARTS = {"wsk_min": lambda g: hand(g, .37, .026), "wsk_godz": lambda g: hand(g, .25, .036), "telefon": phone_base, "sluchawka": phone_handset, "kot_porcelana": china_face, "mop": mop, "dywanik": rug_dome, "slad": shoeprint}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
