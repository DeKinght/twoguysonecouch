"""Klocki klatek schodowych (missions_city.czwarte i winda): drzwi sąsiadów na łańcuchu z przedpokojem za nimi, komórka pod schodami, skrzynki,
rzeczy na półpiętrach, kosz na linie za oknem czwartego piętra, kącik prezesa Zenona w windzie, papuga po cioci."""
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

TAU = math.tau
W, H = .98, 2.08


# --- drzwi sąsiadów (zawias w (0, 0, 0), skrzydło w +X, na klatkę patrzy +Z) ----------------------------------

def _fittings(S, g, P, plate="zloto"):
    Z = dirz(P); S(W - .115, W - .045, .92, 1.16, .022, .034, plate, .005); K.tube(g, [P(W - .08, 1.06, .034), P(W - .08, 1.06, .075), P(W - .13, 1.055, .085), P(W - .20, 1.06, .082)], [.011, .012, .012, .009], plate, 10, 4); K.lathe(g, P(W - .08, .97, .034), [(.013, 0), (0, .002)], "czarny", 10, 1, Z)
    K.lathe(g, P(W / 2, 1.50, .024), [(.026, 0), (.026, .014), (.016, .020), (.010, .012), (0, .012)], plate, 18, 2, Z); [K.lathe(g, P(.0, v, -.02), [(.014, -.05), (.014, .05)], "stal", 10, 1, (0, 1, 0), False) for v in (.25, 1.05, 1.85)]


def door_padded(g):
    """Drzwi obite bordową skórą w pikowane romby: gwoździki, numer z mosiądzu, siatka z mlekiem na klamce."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); S(0, W, 0, H, -.022, .010, "drewno_ciemne", .006); n, m = 40, 78; f = lambda a, b: .014 + .020 * abs(math.sin(math.pi * (a * 5 + b * 5 * H / W))) ** .55 * abs(math.sin(math.pi * (a * 5 - b * 5 * H / W))) ** .55
    K.skin(g, [[P(.05 + (W - .10) * a, .05 + (H - .10) * b, f(a, b) if 0 < i < m and 0 < j < n else .008) for j, a in enumerate(np.linspace(0, 1, n + 1))] for i, b in enumerate(np.linspace(0, 1, m + 1))], "sk_bordo", False, P(W / 2, H / 2, -1))
    for i in range(5):
        for j in range(11):
            for o in (0, .5):
                a, b = (i + o) / 5, (j + o) / 10.6
                if .02 < a < .98 and .02 < b < .98:
                    K.lathe(g, P(.05 + (W - .10) * a, .05 + (H - .10) * b, .012), [(.011, 0), (.009, .006), (0, .009)], "zloto", 8, 1, V(0, 0, 1))
    for v in (.035, H - .035):
        K.tube(g, [P(.04, v, .012), P(W - .04, v, .012)], .011, "sk_bordo", 8, 1)
    for a in (.035, W - .035):
        K.tube(g, [P(a, .04, .012), P(a, H - .04, .012)], .011, "sk_bordo", 8, 1)
    _fittings(S, g, P); K.lathe(g, P(W / 2, 1.68, .026), [(.060, 0), (.056, .008), (0, .010)], "zloto", 26, 1, V(0, 0, 1)); K.tube(g, [P(W - .17, 1.06, .085), P(W - .19, .92, .09), P(W - .17, .80, .09)], .004, "bl_biala", 6, 3); body(g, lambda a, b, c: P(W - .17 + b, .70 + a, .095 + c), [(-.11, 0, .045, .035), (0, 0, .060, .045), (.09, 0, .040, .030), (.12, 0, .010, .010)], "bl_biala", 16, .8, 3); hexa_(g, P, W - .205, W - .135, .66, .73, .138, .141, "bl_niebieska", .001)


def door_oak(g):
    """Rzeźbione dębowe: cztery kwatery, słońce nad judaszem, mosiężna kołatka-lew, wycieraczkowe „WITAJ” się starło."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); w = "drewno_ciemne"; j = "drewno_mahon"; S(0, W, 0, H, -.022, .014, w, .006); Z = V(0, 0, 1)
    for a, b, c, d in ((.10, .44, .16, .82), (.54, .88, .16, .82), (.10, .44, 1.62, 1.96), (.54, .88, 1.62, 1.96)):
        S(a, b, c, d, .010, .022, j, .008); S(a + .045, b - .045, c + .045, d - .045, .018, .034, w, .012); o = P((a + b) / 2, (c + d) / 2, .032); [K.feather(g, o, K.unit(V(math.cos(t), math.sin(t), 0)), Z, .085, .030, j, .15) for t in (TAU * i / 8 for i in range(8))]; K.lathe(g, o, [(.022, 0), (.018, .014), (0, .018)], j, 14, 2, Z)
    S(.12, .86, .90, 1.54, .010, .020, j, .008); o = P(W / 2, 1.24, .022); K.lathe(g, o, [(.085, 0), (.080, .014), (.050, .020), (0, .022)], "zloto", 26, 2, Z); g.ball(*(o + V(0, .012, .030)), .050, .052, .034, "zloto", 18, 12)
    for i in range(12):                                                    # grzywa lwa i kołatka w pysku
        t = TAU * i / 12; K.feather(g, o + V(0, 0, .016), K.unit(V(math.cos(t), math.sin(t), .2)), Z, .098, .034, "zloto", .25)
    [g.ball(*(o + V(s * .019, .026, .060)), .007, .007, .005, "czarny", 8, 6) for s in (-1, 1)]; g.ball(*(o + V(0, -.002, .064)), .016, .012, .012, "zloto", 10, 7); K.tube(g, [o + V(.046 * math.sin(t), -.060 - .046 * math.cos(t) + .02, .062) for t in np.linspace(-2.6, 2.6, 16)], .008, "zloto", 9, 1); _fittings(S, g, P)


def door_kids(g):
    """Białe drzwi, za którymi mieszkają dzieci: rysunki na taśmie, naklejki, wieniec, za nisko przybita druga klamka z włóczki."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); Z = V(0, 0, 1); S(0, W, 0, H, -.022, .014, "bl_biala", .006); [(S(.10, W - .10, a, b, .010, .022, "bl_biala", .010), S(.15, W - .15, a + .05, b - .05, .016, .026, "bl_blekit", .008)) for a, b in ((.14, .86), (1.06, 1.94))]
    r = random.Random(5)
    for a, b, w, h, t, sl in ((.30, .62, .20, .15, .10, "papier"), (.60, .42, .18, .22, -.12, "zolty"), (.34, .30, .16, .13, -.05, "papier")):
        Q = lambda u, v, c, a=a, b=b, t=t: P(a + u * math.cos(t) - v * math.sin(t), b + u * math.sin(t) + v * math.cos(t), .028 + c); hexa_(g, Q, -w / 2, w / 2, -h / 2, h / 2, 0, .002, sl, .0005); [hexa_(g, Q, x - .02, x + .02, y - .012, y + .012, .002, .003, "tasma", .0002) for x, y in ((-w / 2 + .01, h / 2 - .005), (w / 2 - .01, h / 2 - .005))]
        K.lathe(g, Q(-.02, .01, .002), [(.030, 0), (0, .002)], ("bl_czerwona", "bl_niebieska", "tk_zielen")[r.randrange(3)], 14, 1, Z); [K.tube(g, [Q(x, -h * .32, .003), Q(x + .01, -h * .10, .004)], .004, "bl_czarna", 5, 1) for x in (-.04, .0, .04)]
    for i in range(7):
        K.lathe(g, P(r.uniform(.14, .84), r.uniform(.92, 1.03), .015), [(.020, 0), (.019, .002), (0, .003)], ("bl_czerwona", "zolty", "bl_mieta", "bl_roz")[i % 4], 5 + i % 2 * 9, 1, Z)
    o = P(W / 2, 1.50, .05); K.tube(g, [o + V(.15 * math.cos(t), .15 * math.sin(t), 0) for t in (TAU * i / 28 for i in range(30))], .026, "tk_zielen", 12, 1, lambda i: 1 + .2 * (i % 2), False)
    for i in range(22):
        t = TAU * i / 22; K.feather(g, o + V(.15 * math.cos(t), .15 * math.sin(t), .012), K.unit(V(math.cos(t + .8), math.sin(t + .8), .5)), Z, .075, .026, "tk_zielen", .2)
    [g.ball(*(o + V(.15 * math.cos(t), .15 * math.sin(t), .036)), .017, .017, .017, "bl_czerwona", 10, 7) for t in (.4, 1.7, 2.9, 4.3, 5.4)]; [K.feather(g, o + V(0, -.15, .035), K.unit(V(s, -.7, .2)), Z, .12, .045, "bl_czerwona", .3) for s in (-1, 1)]; _fittings(S, g, P, "chrom"); K.tube(g, [P(W - .10, .60, .03), P(W - .10, .60, .07), P(W - .22, .59, .07)], .013, "bl_roz", 9, 3)


def chain(g):
    """Łańcuch drzwiowy: od (0, 0, 0) wzdłuż +X, 0,42 m."""
    n = 13
    for i in range(n):
        x = .42 * (i + .5) / n; c = V(x, -.06 * math.sin(math.pi * (i + .5) / n), 0); u = V(1, 0, 0); v = V(0, 0, 1) if i % 2 else V(0, 1, 0); K.tube(g, [c + u * .021 * math.cos(t) + v * .011 * math.sin(t) for t in (TAU * k / 10 for k in range(12))], .0042, "zloto", 6, 1, None, False)


def slipper(g):
    """Latający kapeć w kratę, środek w (0, 0, 0), nos w +Z."""
    from mil import slipper as felt
    shift(g, lambda t: felt(t, lambda a, b, c: V(a, b, c), "tk_bordo"), lambda a, b, c: V(-c, b - .02, a)); K.tube(g, [V(-.03, .055, .05), V(0, .068, .06), V(.03, .055, .05)], [.012, .022, .012], "tk_krem", 9, 3)


def vestibule(g):
    """Przedpokój za drzwiami sąsiada (środek progu w (0, 0, 0), w głąb -Z, do -1,14): wieszak z płaszczami, lustro, szafka z telefonem, kapcie, lampka z abażurem."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); z = -1.14; S(-.70, .70, 1.62, 1.72, z, z + .025, "drewno_mahon", .006)
    for i, (a, sl) in enumerate(((-.52, "tk_granat"), (-.22, "tk_oliwka"), (.10, "tk_bordo"))):
        K.tube(g, [P(a, 1.66, z + .02), P(a, 1.64, z + .08), P(a, 1.69, z + .10)], .009, "zloto", 8, 3); body(g, lambda u, v, c, a=a: P(a + c, 1.62 - u, z + .10 + v), [(0, 0, .03, .05), (.06, 0, .06, .15), (.40, .0, .07, .15), (.78, .0, .08, .17), (.84, 0, .05, .16)], sl, 22, .7, 4); K.tube(g, [P(a + .13, 1.52, z + .12), P(a + .175, 1.25, z + .14), P(a + .165, .98, z + .15)], [.045, .042, .036], sl, 11, 4)
    S(.34, .70, .0, .78, z + .01, z + .34, "drewno_mahon", .012); S(.37, .67, .42, .70, z + .335, z + .352, "drewno_ciemne", .008); K.lathe(g, P(.52, .56, z + .352), [(.014, 0), (.014, .014), (0, .02)], "zloto", 12, 1, V(0, 0, 1)); K.lathe(g, P(.52, .78, z + .18), [(0, 0), (.055, 0), (.055, .012), (.012, .02), (.012, .20), (0, .2)], "zloto", 20, 2); K.lathe(g, P(.52, .94, z + .18), [(.105, 0), (.060, .13), (.055, .13), (.10, 0)], "abazur", 24, 1); K.lathe(g, P(.52, 1.30, z + .012), [(.17, 0), (.18, .012), (.16, .022), (.15, .014)], "zloto", 30, 2, V(0, 0, 1)); K.lathe(g, P(.52, 1.30, z + .012), [(.152, .012), (0, .012)], "lustro", 26, 1, V(0, 0, 1))
    for s in (-1, 1):
        body(g, lambda a, b, c, s=s: P(-.45 + s * .06 + c, .03 + b, z + .34 + a), [(-.11, 0, .02, .035), (.02, .008, .035, .045), (.09, .0, .025, .038), (.12, 0, .01, .02)], "tk_bordo", 14, .8, 3)
    S(-.72, .72, .0, .012, z, -.02, "tk_musztarda", .003); [S(-.72, .72, .012, .0135, c, c + .03, "tk_bordo", .0003) for c in (z + .06, -.12)]


# --- kosz na linie --------------------------------------------------------------------------------------------

def basket(g, w=1.36, d=1.10, h=.55):
    """Kosz do spuszczania rzeczy z okna: podłoga z desek, boki z siatki w ramie, cztery kółka-odboje. Wierzch podłogi w y = 0, przód (klapa) +Z, tył do ściany."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); hw, hd = w / 2, d / 2; Y = "bl_niebieska"
    for i in range(8):
        a = -hw + .03 + (w - .06) * i / 8; S(a + .004, a + (w - .06) / 8 - .004, -.040, 0, -hd + .03, hd - .03, "drewno_jasne", .005)
    for s in (-1, 1):
        S(-hw, hw, -.055, .004, s * (hd - .02) - .02, s * (hd - .02) + .02, "stal", .006); S(s * (hw - .02) - .02, s * (hw - .02) + .02, -.055, .004, -hd, hd, "stal", .006)
        K.tube(g, [P(s * hw, 0, -hd + .02), P(s * hw, h, -hd + .02), P(s * hw, h, hd - .02), P(s * hw, 0, hd - .02)], .022, Y, 11, 1); [K.tube(g, [P(s * hw, 0, c), P(s * hw, h, c)], .010, Y, 7, 1) for c in np.linspace(-hd + .16, hd - .16, 6)]; K.tube(g, [P(s * hw, h / 2, -hd + .02), P(s * hw, h / 2, hd - .02)], .012, Y, 8, 1); hexa_(g, P, s * hw - .008, s * hw + .008, .14, .42, -.22, .22, "zolty", .003)
        K.lathe(g, P(s * (hw - .12), .02, -hd - .02), [(0, -.03), (.055, -.03), (.06, 0), (.055, .03), (0, .03)], "guma", 18, 1, V(1, 0, 0))
        K.tube(g, [P(s * .30, .0, -hd + .05), P(s * .30, 1.55, -hd + .05), P(0, 1.95, 0)], .012, "sznur", 7, 1); K.tube(g, [P(s * (hw - .02), h, hd - .05), P(0, 1.95, 0)], .010, "sznur", 7, 1)
    K.tube(g, [P(.05 * math.cos(t), 2.0 + .05 * math.sin(t), 0) for t in (TAU * i / 14 for i in range(16))], .014, "stal", 9, 1, None, False)


def flap(g, w=1.30, h=.52):
    """Przednia klapa kosza: zawias w (0, 0, 0) wzdłuż X, stoi w górę."""
    P = lambda a, b, c: V(a, b, c); K.tube(g, [P(-w / 2, .02, 0), P(-w / 2, h, 0), P(w / 2, h, 0), P(w / 2, .02, 0)], .020, "bl_niebieska", 10, 1); [K.tube(g, [P(a, .02, 0), P(a, h, 0)], .009, "bl_niebieska", 7, 1) for a in np.linspace(-w / 2 + .14, w / 2 - .14, 8)]; hexa_(g, P, -.34, .34, .12, .40, -.006, .012, "bl_biala", .003)


def outrigger(g, P, L=1.35, drop=2.7):
    """Wysięgnik nad drzwiami (środek mocowania na murze w (0, 0, 0), na ulicę +Z): dwuteownik z krążkiem, zastrzały, silnik z bębnem, żarówka ostrzegawcza."""
    S = boxer(g, P); Y = "zolty"; S(-.07, .07, -.02, .0, .0, L, Y, .004); S(-.07, .07, .12, .14, .0, L, Y, .004); S(-.012, .012, .0, .12, .0, L, Y, .002); S(-.20, .20, -.26, .34, -.01, .03, "stal", .008); [K.lathe(g, P(a, b, .03), [(.022, 0), (.022, .014), (0, .016)], "zeliwo", 6, 1, dirz(P)) for a in (-.15, .15) for b in (-.20, .28)]
    [K.tube(g, [P(s * .16, -.22, .03), P(s * .02, -.03, L * .62)], .020, Y, 9, 1) for s in (-1, 1)]; [hexa_(g, P, -.071, .071, .0, .12, .10 + i * .22, .16 + i * .22, "bl_czarna", .001) for i in range(5)]
    c = L - .72; K.lathe(g, P(-.03, -.12, c), [(.02, 0), (.095, 0), (.10, .008), (.075, .03), (.10, .052), (.095, .06), (.02, .06)], "bl_czerwona", 26, 1, P(1, 0, 0) - P(0, 0, 0)); S(-.035, .035, -.14, .0, c - .02, c + .02, "stal", .004)
    S(-.16, .16, .14, .42, .10, .52, "bl_czerwona", .035); K.lathe(g, P(-.24, .28, .31), [(0, 0), (.11, 0), (.11, .02), (.07, .025), (.07, .075), (0, .08)], "stal", 24, 1, P(1, 0, 0) - P(0, 0, 0)); [S(-.10 + i * .05, -.075 + i * .05, .418, .432, .16, .46, "zeliwo", .003) for i in range(5)]; K.lathe(g, P(0, .14, L - .06), [(.04, 0), (.04, .02), (.052, .03), (.050, .09), (.02, .12), (0, .125)], "neon", 18, 2)


def ledge(g, P, w=1.36, d=.30):
    """Próg za drzwiami na linie kosza: płyta na wspornikach, dwa krótkie słupki. Wierzch y = 0, od muru +Z."""
    S = boxer(g, P); S(-w / 2, w / 2, -.12, .0, .0, d, "bl_biala", .012); S(-w / 2 + .02, w / 2 - .02, -.001, .004, d - .07, d - .02, "zolty", .001)
    for s in (-1, 1):
        K.tube(g, [P(s * (w / 2 - .05), 0, d - .05), P(s * (w / 2 - .05), .98, d - .05), P(s * (w / 2 - .05), .98, .0)], .020, "zeliwo", 10, 1); [K.tube(g, [P(s * (w / 2 - .05), 0, c), P(s * (w / 2 - .05), .98, c)], .009, "zeliwo", 7, 1) for c in (.06, .15)]; slab(lambda a, b, t, s=s: P(s * (w / 2 - .18) + t, b - .12, a), g, [(0, 0), (d - .03, 0), (d - .06, -.05), (.08, -.16), (.03, -.30), (0, -.32)], -.05, .05, "bl_biala", 4, .008)


def control(g, P):
    """Kaseta sterująca na murze: przycisk góra / dół, waga ze wskazówką. Środek w (0, 0, 0), przód +Z."""
    S = boxer(g, P); Z = dirz(P); S(-.11, .11, -.20, .20, .0, .10, "zolty", .02); K.lathe(g, P(0, .10, .10), [(.070, 0), (.074, .012), (.064, .014), (.060, .006), (0, .006)], "chrom", 26, 1, Z); K.lathe(g, P(0, .10, .10), [(.060, .007), (0, .008)], "bl_biala", 22, 1, Z); K.tube(g, [P(0, .10, .112), P(.030, .135, .112)], .004, "bl_czerwona", 6, 1); [K.lathe(g, P(0, v, .10), [(.030, 0), (.028, .016), (0, .018)], sl, 18, 1, Z) for v, sl in ((-.02, "tk_zielen"), (-.12, "bl_czerwona"))]; K.tube(g, [P(0, -.20, .05), P(.02, -.50, .04), P(0, -.90, .02)], .012, "bl_czarna", 7, 4)


# --- parter i półpiętra ---------------------------------------------------------------------------------------

def mailboxes(g, f, a_="tk_zielen", b_="bl_biala"):
    """Skrzynki na listy: dwanaście skrytek, trzy pękają od ulotek, jedna wyważona, na wierzchu paczka i zapomniana czapka."""
    P = f.P; S = boxer(g, P); r = random.Random(4); S(-.68, .68, 1.00, 1.87, 0, .17, "zeliwo", .015); Z = f.n
    for i in range(4):
        for j in range(3):
            u, v = -.485 + i * .323, 1.155 + j * .275; bad = (i, j) == (2, 0); Q = (lambda a, b, c, u=u, v=v: P(u - .150 + (a + .150) * math.cos(.9) + c * math.sin(.9), v + b, .176 + (a + .150) * math.sin(.9) - c * .2)) if bad else (lambda a, b, c, u=u, v=v: P(u + a, v + b, .165 + c)); sl = (a_, b_)[(i + j) % 2]
            if bad:
                S(u - .145, u + .145, v - .12, v + .12, .165, .172, "czarny", .001)
            hexa_(g, Q, -.148, .148, -.124, .124, 0, .016, sl, .007); hexa_(g, Q, -.105, .105, .058, .080, .014, .022, "zloto", .003); hexa_(g, Q, -.085, .085, .064, .074, .0215, .0225, "czarny", .0002); hexa_(g, Q, -.055, .055, -.010, .024, .0155, .018, "papier", .0006); K.lathe(g, Q(0, -.066, .016), [(.013, 0), (.012, .007), (0, .008)], "zloto", 12, 1, Z)
            if (i * 3 + j) % 4 == 1:
                for k in range(4):
                    t = r.uniform(-.25, .25); hexa_(g, lambda a, b, c, k=k, t=t: Q(a + b * t, .070 + b * .55 + k * .004, .02 + b * .8 + c), -.085 + k * .012, .075 + k * .004, 0, .10 + .02 * k, -.0008, .0008, ("papier", "bl_roz", "zolty", "bl_mieta")[k], .0002)
    S(-.50, -.18, 1.87, 2.05, .02, .16, "karton", .008); S(-.36, -.32, 1.868, 2.052, .018, .162, "tasma", .001); K.lathe(g, P(.36, 1.87, .09), [(.095, 0), (.10, .03), (.08, .08), (.03, .10), (0, .10)], "tk_bordo", 24, 3); g.ball(*P(.36, 1.985, .09), .030, .030, .030, "tk_krem", 12, 8)


def pram(g, P):
    """Głęboki wózek po trzech pokoleniach, dziś wozi ziemniaki. Długość wzdłuż X."""
    for s in (-1, 1):
        for a in (-.28, .28):
            K.tube(g, [P(a + .15 * math.cos(t), .155 + .15 * math.sin(t), s * .24) for t in (TAU * i / 26 for i in range(28))], .014, "bl_biala", 9, 1, None, False); [K.tube(g, [P(a, .155, s * .24), P(a + .145 * math.cos(t), .155 + .145 * math.sin(t), s * .24)], .004, "chrom", 5, 1) for t in (TAU * i / 10 for i in range(10))]; K.lathe(g, P(a, .155, s * .255), [(.030, -.02), (.030, .01), (0, .014)], "chrom", 14, 1, (P(0, 0, 1) - P(0, 0, 0)) * s)
        K.tube(g, [P(-.28, .155, s * .21), P(-.10, .34, s * .20), P(.10, .34, s * .20), P(.28, .155, s * .21)], .013, "chrom", 9, 5); K.tube(g, [P(.40, .56, s * .20), P(.60, .82, s * .20), P(.62, .88, s * .18)], .012, "chrom", 9, 4)
    K.tube(g, [P(.62, .88, -.18), P(.64, .90, 0), P(.62, .88, .18)], .017, "bl_biala", 10, 4); R = [(P(0, h, 0), P(a, 0, 0) - P(0, 0, 0), P(0, 0, b) - P(0, 0, 0)) for h, a, b in ((.34, .26, .12), (.40, .38, .20), (.52, .44, .235), (.62, .45, .24), (.635, .43, .225), (.58, .40, .20))]; K.skin(g, K.rings(R, 40, 3, .75), "tk_granat", True, P(0, .45, 0)); K.tube(g, [P(.45 * math.copysign(abs(math.cos(t)) ** .75, math.cos(t)), .628, .24 * math.copysign(abs(math.sin(t)) ** .75, math.sin(t))) for t in (TAU * i / 40 for i in range(42))], .012, "bl_biala", 8, 1, None, False)
    for i in range(5):                                                     # budka w żebra
        t0, t1 = math.radians(4 + i * 26), math.radians(4 + (i + 1) * 26); K.skin(g, [[P(-.22 - .24 * math.cos(t) * (1 - .05 * k), .62 + .34 * math.sin(t), .235 * q) for q in np.linspace(-1, 1, 9)] for k, t in enumerate(np.linspace(t0, t1, 4))], "tk_granat", False, P(-.22, .60, 0)); K.skin(g, [[P(-.22 - .235 * math.cos(t), .62 + .335 * math.sin(t), .23 * q) for q in np.linspace(-1, 1, 9)] for t in np.linspace(t0, t1, 4)], "tk_krem", False, P(-.22, 3, 0)); K.tube(g, [P(-.22 - .245 * math.cos(t1), .62 + .345 * math.sin(t1), .238 * q) for q in np.linspace(-1, 1, 7)], .009, "bl_biala", 7, 1)
    r = random.Random(2); [g.ball(*P(r.uniform(-.05, .32), .60 + r.uniform(0, .06), r.uniform(-.14, .14)), .05, .038, .042, "tk_musztarda", 12, 8) for _ in range(16)]


def sledge(g, P):
    """Sanki, wiszą na ścianie: płaszczyzna XY, płozy w +Z."""
    P0 = P; P = lambda a, b, c: P0(a, b, c + .05)                          # malowanie lekko wygina bryłę: od ściany musi być zapas
    for s in (-1, 1):
        K.tube(g, [P(-.42, s * .15, .10), P(.30, s * .15, .10), P(.45, s * .15, .07), P(.50, s * .15, .0)], .013, "stal", 9, 5); [K.tube(g, [P(a, s * .15, .10), P(a, s * .13, .0)], .013, "drewno_jasne", 8, 1) for a in (-.32, .0, .30)]
    for i in range(4):
        hexa_(g, P, -.40, .44, -.15 + i * .078, -.085 + i * .078, -.012, .008, "bl_czerwona" if i % 2 else "drewno_jasne", .005)
    K.tube(g, [P(.50, -.15, 0), P(.60, 0, .02), P(.50, .15, 0)], .006, "sznur", 6, 5)


def bicycle(g, P, frame_="bl_roz"):
    """Rower na haku, płasko przy ścianie: płaszczyzna XY, środek ramy w (0, 0, .10)."""
    for a in (-.52, .52):
        K.tube(g, [P(a + .32 * math.cos(t), .32 * math.sin(t) - .05, .10) for t in (TAU * i / 40 for i in range(42))], .016, "guma", 9, 1, None, False); K.tube(g, [P(a + .295 * math.cos(t), .295 * math.sin(t) - .05, .10) for t in (TAU * i / 40 for i in range(42))], .009, "chrom", 7, 1, None, False); [K.tube(g, [P(a, -.05, .10), P(a + .29 * math.cos(t), .29 * math.sin(t) - .05, .10)], .0025, "chrom", 4, 1) for t in (TAU * i / 14 for i in range(14))]; K.lathe(g, P(a, -.05, .06), [(0, 0), (.025, 0), (.025, .08), (0, .08)], "chrom", 12, 1, dirz(P))
    A, B, C, D, E_ = (-.52, -.05), (-.10, -.08), (-.18, .34), (.36, .36), (.52, -.05); T = lambda p, q, r=.016, sl=frame_: K.tube(g, [P(*p, .10), P(*q, .10)], r, sl, 10, 1); T(A, B, .011); T(A, C, .011); T(B, C); T(B, D); T(C, D); K.tube(g, [P(.34, .44, .10), P(.38, .30, .10), P(.46, .05, .10), P(.52, -.05, .10)], .014, frame_, 10, 5); T(C, (-.20, .44), .012, "chrom"); T((.34, .44), (.32, .50), .012, "chrom")
    body(g, lambda a, b, c: P(-.20 + a, .46 + b, .10 + c), [(-.12, .01, .02, .07), (-.04, .005, .03, .065), (.06, 0, .02, .03), (.13, -.004, .012, .015)], "sk_braz", 16, .8, 3); K.tube(g, [P(.22, .50, .02), P(.32, .51, .06), P(.32, .51, .14), P(.22, .50, .18)], .011, "chrom", 9, 4); K.lathe(g, P(-.10, -.08, .07), [(.05, 0), (.085, .0), (.085, .008), (.05, .008)], "chrom", 22, 1, dirz(P)); K.tube(g, [P(-.10, -.08, .13), P(-.02, -.22, .13), P(.03, -.22, .16)], .009, "stal", 8, 1)
    for i in range(3):                                                     # kosz na kierownicy
        K.tube(g, [P(.40 + .11 * math.cos(t) * (1 - .1 * i), .42 - i * .07, .12 + .09 * math.sin(t) * (1 - .1 * i)) for t in (TAU * k / 20 for k in range(22))], .007, "rattan", 6, 1, None, False)
    K.tube(g, [P(-.06, .36, .0), P(-.06, .36, .14), P(-.06, .42, .15)], .013, "stal", 9, 3)


def cellar(g, x0, x1, z0, z1, y):
    """Kąt pod schodami: wózek, beczka kiszonej kapusty z kamieniem, sterta skrzynek, stara opona, miotły. Tył przy z1."""
    pram(g, frame((x0 + .62, y, z1 - .36), 8)); o = V(x1 - .30, y, z1 - .34)
    n = 30; K.skin(g, [[o + V(r * math.cos(t), h, r * math.sin(t)) for t in (TAU * j / n for j in range(n))] for h, r in ((0, .20), (.18, .235), (.33, .245), (.48, .235), (.66, .20), (.66, .175), (.58, .175))], lambda i, j: "drewno_jasne" if j % 3 else "drewno_ciemne", True, o + V(0, .3, 0)); [K.lathe(g, o + V(0, h, 0), [(r, 0), (r + .008, .01), (r + .008, .035), (r, .045)], "rdza", 30, 1) for h, r in ((.10, .222), (.50, .234))]; K.lathe(g, o + V(0, .585, 0), [(0, 0), (.175, 0)], "tk_zielen", 24, 1); K.lathe(g, o + V(0, .60, 0), [(0, 0), (.15, 0), (.15, .025), (0, .025)], "drewno_jasne", 24, 1); g.ball(*(o + V(.01, .665, .0)), .085, .055, .075, "tk_szary", 14, 9)
    S = boxer(g, lambda a, b, c: V(x1 - .33 + a, y + b, z0 + .24 + c))
    for i in range(3):
        [S(-.24, .24, i * .26 + v, i * .26 + v + .07, c - .010, c + .010, "drewno_jasne", .004) for v in (.02, .13) for c in (-.16, .16)]; [S(a - .010, a + .010, i * .26 + v, i * .26 + v + .07, -.16, .16, "drewno_jasne", .004) for v in (.02, .13) for a in (-.24, .24)]; S(-.23, .23, i * .26 + .01, i * .26 + .02, -.15, .15, "drewno_ciemne", .002)
    r = random.Random(8); [g.ball(x1 - .33 + r.uniform(-.17, .17), y + .66 + r.uniform(0, .05), z0 + .24 + r.uniform(-.10, .10), .042, .040, .042, ("bl_czerwona", "tk_zielen", "bl_czerwona")[i % 3], 12, 8) for i in range(14)]
    for a, t in ((.02, .10), (.10, .16)):
        K.tube(g, [V(x1 - .03, y + .10, z1 - .85 + a), V(x1 - .06 - t * .2, y + 1.45, z1 - .85 + a)], .012, "drewno_jasne", 8, 1); K.lathe(g, V(x1 - .05, y, z1 - .85 + a), [(.07, 0), (.045, .14), (.02, .18), (0, .18)], "zolty", 14, 1)


def sill(g, x, z, y, seed=1, w=1.0):
    """Parapet na półpiętrze (środek deski, okno w +Z): doniczki, puszka po farbie na niedopałki, kot z porcelany albo termos."""
    r = random.Random(seed); S = boxer(g, lambda a, b, c: V(x + a, y + b, z + c)); S(-w / 2 - .06, w / 2 + .06, -.035, .0, -.16, .04, "bl_biala", .010)
    for i, a in enumerate((-.34, -.08, .30)):
        k = (seed + i) % 4
        if k == 0:                                                         # pelargonia
            K.lathe(g, V(x + a, y, z - .06), [(0, 0), (.050, 0), (.066, .085), (.074, .085), (.074, .105), (.062, .105), (.055, .085), (0, .085)], "drewno_mahon", 22, 1); [K.feather(g, V(x + a, y + .09, z - .06), K.unit(V(math.cos(t), .8 + .4 * (j % 2), math.sin(t) * .7)), V(0, 1, 0), .15, .06, "tk_zielen", .4) for j, t in enumerate(TAU * q / 11 for q in range(11))]; [g.ball(x + a + .06 * math.cos(q * 2.1), y + .22 + .02 * (q % 3), z - .06 + .04 * math.sin(q * 2.1), .026, .024, .026, "bl_czerwona" if seed % 2 else "bl_roz", 9, 6) for q in range(6)]
        elif k == 1:                                                       # kaktus z miną
            K.lathe(g, V(x + a, y, z - .06), [(0, 0), (.045, 0), (.058, .075), (.052, .075), (0, .07)], "bl_mieta", 20, 1); K.lathe(g, V(x + a, y + .07, z - .06), [(.035, 0), (.046, .06), (.044, .13), (.028, .18), (0, .19)], "tk_zielen", 18, 3); K.tube(g, [V(x + a + .04, y + .14, z - .06), V(x + a + .085, y + .15, z - .06), V(x + a + .09, y + .21, z - .06)], [.018, .018, .014], "tk_zielen", 9, 3); g.ball(x + a, y + .27, z - .06, .022, .016, .022, "bl_roz", 10, 6)
        elif k == 2:                                                       # puszka na niedopałki
            K.lathe(g, V(x + a, y, z - .06), [(0, 0), (.048, 0), (.050, .10), (.046, .10), (.044, .06), (0, .06)], "stal", 20, 1); [K.tube(g, [V(x + a + .02 * math.cos(q), y + .06, z - .06 + .02 * math.sin(q)), V(x + a + .04 * math.cos(q), y + .115, z - .06 + .04 * math.sin(q))], .006, "papier", 7, 1) for q in (0, 1.4, 2.9, 4.4)]
        else:                                                              # szachy bez hetmana: gra w toku od lat
            Q = boxer(g, lambda p, b, c: V(x + a + p, y + b, z - .06 + c)); Q(-.085, .085, 0, .012, -.085, .085, "drewno_ciemne", .003); [Q(-.076 + i_ * .038, -.038 + i_ * .038, .012, .013, -.076 + j_ * .038, -.038 + j_ * .038, "drewno_jasne", .0002) for i_ in range(4) for j_ in range(4) if (i_ + j_) % 2]; [K.lathe(g, V(x + a - .057 + .038 * (q % 4), y + .013, z - .06 - .057 + .038 * (q // 2 % 4)), [(.012, 0), (.006, .012), (.010, .030), (0, .038)], ("bl_biala", "bl_czarna")[q % 2], 10, 2) for q in (0, 3, 5, 6)]


def landing(g, x0, x1, zw, y, i):
    """Półpiętro nr i: parapet pod oknem i to, co lokatorzy powiesili na ścianach (x0 lewa, x1 prawa, zw = okno)."""
    sill(g, (x0 + x1) / 2, zw, y + .95, i * 3 + 1); L, R = frame((x0, y, 3.32), 90), frame((x1, y, 3.32), -90); W_ = lambda Q, v, k=0.0: (lambda a, b, c: Q(a * math.cos(k) - b * math.sin(k), v + a * math.sin(k) + b * math.cos(k), c))
    if i == 0:
        bicycle(g, W_(R, 1.92, -.10), "bl_mieta")
    elif i == 1:
        sledge(g, W_(L, 1.78, .22)); [K.tube(g, [R(-.30 + s * .09, 1.10, .05), R(-.30 + s * .09, 2.40, .05), R(-.30 + s * .09, 2.62, .12)], .016, "bl_czerwona", 9, 3) for s in (-1, 1)]; [K.tube(g, [R(-.30 + s * .30, 1.15, .06), R(-.30 + s * .30, 2.30, .06)], .009, "stal", 7, 1) for s in (-1, 1)]
    elif i == 2:
        for k in range(5):                                                 # czosnek i cebula w warkoczach
            a = -.40 + k * .16; K.tube(g, [R(a, 2.30, .03), R(a, 1.60, .05)], .010, "sznur", 7, 1); [g.ball(*R(a + .03 * (-1) ** q, 2.20 - q * .085, .055), .036, .034, .034, "bl_biala" if k % 2 else "tk_musztarda", 11, 8) for q in range(7)]
        K.tube(g, [R(-.55, 2.32, .03), R(.40, 2.32, .03)], .014, "drewno_jasne", 9, 1); K.lathe(g, L(.10, 1.75, .02), [(.27, 0), (.28, .02), (.25, .16), (.22, .18), (.21, .16), (.24, .03), (0, .03)], "stal", 34, 2, dirz(L))
    else:
        bicycle(g, W_(L, 1.95, .08), "bl_czerwona"); K.tube(g, [R(-.45, 2.30, .05), R(.42, 2.30, .05)], .006, "sznur", 6, 1)
        for k, (a, sl) in enumerate(((-.32, "bl_roz"), (-.10, "tk_krem"), (.12, "tk_szary"), (.30, "bl_roz"))):          # skarpety na sznurku
            body(g, lambda u, v, c, a=a: R(a + c, 2.28 - u, .05 + v), [(0, 0, .012, .034), (.14, 0, .014, .036), (.20, .01, .020, .040)], sl, 12, .8, 3); body(g, lambda u, v, c, a=a: R(a + u, 2.07 + v, .06 + c), [(-.03, 0, .026, .016), (.04, 0, .024, .016), (.09, 0, .012, .010)], sl, 11, .8, 3)


# --- winda: prezes Zenon i papuga -----------------------------------------------------------------------------

def lift_corner(g):
    """Kącik prezesa Zenona w kabinie (narożnik w (0, 0, 0), wzdłuż -X i -Z do wnętrza): dywanik, taboret-teczka z planem, lampka, zdjęcie rodziny, kalendarz z 2011, czajnik na hydraulice."""
    P = lambda a, b, c: V(-a, b, -c); S = boxer(g, P); S(.02, .62, .0, .012, .02, .62, "tk_bordo", .003); [S(.02 + i * .12, .08 + i * .12, .012, .0135, .02, .62, "tk_musztarda", .0003) for i in (0, 4)]
    K.tube(g, [P(.06, 0, .06), P(.06, 1.30, .06), P(.12, 1.45, .12), P(.22, 1.42, .22)], .012, "zloto", 9, 5); K.lathe(g, P(.06, .012, .06), [(0, 0), (.09, 0), (.08, .02), (.02, .03)], "zloto", 22, 1); K.lathe(g, P(.24, 1.42, .24), [(.03, 0), (.10, -.12), (.095, -.12), (.025, -.005)], "abazur", 24, 1)
    S(.004, .016, 1.52, 1.84, .24, .50, "bl_czerwona", .004); S(.016, .018, 1.54, 1.76, .25, .49, "papier", .001); [S(.018, .019, 1.56 + j * .045, 1.585 + j * .045, .265 + i * .044, .29 + i * .044, "bl_czarna" if (i + j) % 5 else "bl_czerwona", .0002) for i in range(5) for j in range(4)]
    S(.26, .46, 1.55, 1.80, .004, .016, "zloto", .006); S(.28, .44, 1.57, 1.78, .016, .019, "tk_krem", .001); [g.ball(*P(a, b, .020), .022, .028, .004, "skora", 12, 8) for a, b in ((.32, 1.69), (.40, 1.68), (.36, 1.63))]
    S(.04, .30, .0, .34, .36, .60, "sk_braz", .02); S(.14, .20, .34, .37, .46, .50, "sk_braz", .006); S(.05, .29, .345, .357, .37, .59, "bl_mieta", .003); K.lathe(g, P(.12, .357, .50), [(0, 0), (.040, 0), (.046, .05), (.036, .085), (.014, .092), (.014, .10), (0, .104)], "bl_czerwona", 20, 2); K.tube(g, [P(.12, .40, .545), P(.12, .43, .575), P(.12, .445, .57)], [.010, .008, .006], "bl_czerwona", 8, 3); K.lathe(g, P(.22, .357, .46), [(0, 0), (.022, 0), (.028, .05), (.024, .05), (.020, .008), (0, .006)], "bl_biala", 16, 1)


def cage(g, P):
    """Mosiężna klatka na stojaku, drzwiczki otwarte od lat; żerdź na wys. 1,28."""
    K.lathe(g, P(0, 0, 0), [(0, 0), (.21, 0), (.20, .03), (.05, .06), (.022, .12), (.022, .92), (.05, .95), (.20, .97), (.24, 1.0), (.24, 1.05), (.225, 1.05), (.22, 1.0), (0, 1.0)], "zloto", 34, 2); K.lathe(g, P(0, 1.004, 0), [(0, 0), (.218, 0)], "papier", 26, 1); n = 22
    for i in range(n):
        t = TAU * i / n
        if 3 <= i <= 7:
            continue
        K.tube(g, [P(.230 * math.cos(t), 1.04, .230 * math.sin(t)), P(.230 * math.cos(t), 1.42, .230 * math.sin(t)), P(.17 * math.cos(t), 1.60, .17 * math.sin(t)), P(.02 * math.cos(t), 1.69, .02 * math.sin(t))], .0045, "zloto", 5, 4)
    [K.tube(g, [P(r * math.cos(t), h, r * math.sin(t)) for t in (TAU * i / 36 for i in range(38))], .007, "zloto", 7, 1, None, False) for h, r in ((1.42, .231),)]; K.lathe(g, P(0, 1.68, 0), [(.03, 0), (.04, .015), (.015, .03), (.02, .05), (0, .06)], "zloto", 16, 2); K.tube(g, [P(-.20, 1.27, 0), P(.20, 1.27, 0)], .011, "drewno_jasne", 9, 1); K.lathe(g, P(.12, 1.05, -.08), [(0, 0), (.035, 0), (.042, .035), (.036, .035), (.03, .008), (0, .006)], "bl_niebieska", 16, 1)


def parrot(g):
    """Papuga Pani Krysia (łapy w (0, 0, 0), dziób +Z, żuchwa osobno): zielona, czerwony czub, okulary po cioci na łańcuszku."""
    f = "tk_zielen"; K.skin(g, K.rings([(V(0, .0, -.01), V(.035, 0, 0), V(0, 0, .035)), (V(0, .05, 0), V(.062, 0, 0), V(0, 0, .058)), (V(0, .12, .008), V(.066, 0, 0), V(0, 0, .062)), (V(0, .19, .014), V(.050, 0, 0), V(0, 0, .050)), (V(0, .25, .018), V(.054, 0, 0), V(0, 0, .056)), (V(0, .30, .014), V(.036, 0, 0), V(0, 0, .040)), (V(0, .318, .010), V(.004, 0, 0), V(0, 0, .004))], 26, 4), lambda i, j: "zolty" if 4 <= j <= 9 and i < 15 else f, True)
    for s in (-1, 1):
        for k, (sl, l, w) in enumerate((("bl_niebieska", .20, .060), (f, .16, .058), ("bl_czerwona", .10, .050))):
            K.feather(g, V(s * .060, .185 - k * .004, -.005 + k * .012), K.unit(V(s * .10, -1, -.35)), V(s, .1, .0), l, w, sl, .12)
        g.ball(s * .034, .262, .058, .022, .024, .012, "bl_biala", 14, 9); g.ball(s * .035, .262, .068, .010, .011, .006, "czarny", 10, 7); K.tube(g, [V(s * .035 + .027 * math.cos(t), .262 + .027 * math.sin(t), .072) for t in (TAU * i / 16 for i in range(18))], .0035, "zloto", 6, 1, None, False); [K.tube(g, [V(s * .024, .008, .0), V(s * .024 + d, -.008, .022)], .006, "tk_szary", 7, 1) for d in (-.010, .010)]; K.tube(g, [V(s * .062, .262, .070), V(s * .070, .20, .03), V(s * .03, .165, .068)], .0022, "zloto", 5, 5)
    K.tube(g, [V(-.008, .262, .078), V(.008, .262, .078)], .003, "zloto", 6, 1); K.tube(g, [V(0, .262, .062), V(0, .262, .098), V(0, .238, .112), V(0, .216, .104)], [.026, .022, .013, .003], "tk_musztarda", 14, 5); [K.feather(g, V(0, .305, .010 - i * .010), K.unit(V((i - 1) * .12, 1, -.35 - i * .25)), V(0, 0, 1), .10 - i * .012, .032, "bl_czerwona", .35) for i in range(4)]; [K.feather(g, V((i - 1) * .012, .03, -.04), K.unit(V((i - 1) * .10, -1, -.55)), V(0, .4, -1), .24, .040, ("bl_niebieska", "bl_czerwona", "zolty")[i], .06) for i in range(3)]


def beak(g):
    """Dolna połówka dzioba; zawias w (0, 0, 0)."""
    body(g, lambda a, b, c: V(c, -.006 + b, a), [(-.006, 0, .009, .018), (.012, 0, .010, .016), (.026, .002, .005, .008)], "tk_musztarda", 12, .9, 3)


PARTS = {"sasiad_skora": door_padded, "sasiad_dab": door_oak, "sasiad_dzieci": door_kids, "lancuch": chain, "kapec": slipper, "sasiad_przedpokoj": vestibule, "kosz_linowy": basket, "kosz_klapa": flap, "winda_kacik": lift_corner, "papuga": parrot, "papuga_dziob": beak}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
