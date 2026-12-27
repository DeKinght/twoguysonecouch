"""Wystrój kasyna „Złota Kanapa” -> assets/models/meble/rek_kas_<nazwa>.glb

    python tools/furniture/kasyno_meble.py [nazwa ...]      potem malowanie: python tools/furniture/paint.py --czekajace, import w Godocie

Te same klocki co kasyno.py: metry, środek podstawy w (0, 0, 0), przód w stronę +Z. Rzeczy na ścianę mają plecy na z = 0, wiszące zero przy suficie.
Napisy i obrazy: arkusz kasyno_wystroj (tools/textures/kasyno_wystroj.py, pola po nazwach). Rozstawia je tools/buildings/casino_decor.py.
Zmieniony kształt zapisuje się na surowo i czeka na malowanie, niezmieniony zostaje pomalowany (jak rek.py).
"""
import math
import os
import random
import sys

import numpy as np

import kasyno  # noqa: F401  materiały ks_*
from build import F, I, V, Facade
from gear import G, TAU
from kasyno import between, bulbs

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures"))
sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "buildings"))
import kasyno_wystroj as ART  # noqa: E402

OUT = "assets/models/meble"
ALL = {}
sys.modules.setdefault("kasyno_meble", sys.modules[__name__])
# drewno, mosiądz i tkaniny w kolorach budynku (materiały mahon_*, zloto_kasyno)
W, WL, GOLD = "drewno_kas", "drewno_kas_j", "kas_mosiadz"
RED, GREEN, WINE = "tk_kas_czerwien", "tk_kas_zielen", "tk_kas_wino"
for _k, _t, _c, _r in ((W, "drewno_gladkie", (.42, .235, .150), .68), (WL, "drewno_gladkie", (.54, .32, .205), .68), (GOLD, "farba", (.86, .62, .29), .45), (RED, "tkanina", (.60, .13, .16), .9), (GREEN, "tkanina", (.13, .30, .21), .95),
                       (WINE, "tkanina", (.36, .07, .11), .95), ("kas_lisc", "farba", (.27, .45, .22), .75), ("kas_lisc_c", "farba", (.19, .35, .19), .8), ("kas_ziemia", "farba", (.24, .16, .11), .95), ("kas_klosz_z", "farba", (.10, .34, .23), .4),
                       ("kas_beton", "farba", (.55, .53, .50), .95), ("kas_rura", "farba", (.52, .30, .20), .6), ("kas_cynk", "farba", (.58, .60, .60), .55), ("kas_szczur", "farba", (.42, .38, .37), .95), ("kas_kreda", "farba", (.92, .92, .86), .95)):
    I.MATS[_k] = (_t, _c, _r, 0)
A = "@kasyno_wystroj"


def item(fn):
    ALL[fn.__name__] = fn
    return fn


def art(g, f, u, v, w, h, name, d=.002):
    """Pole arkusza na ściance f: (u, v) = środek dolnej krawędzi."""
    g.poly([f.P(u - w / 2, v, d), f.P(u + w / 2, v, d), f.P(u + w / 2, v + h, d), f.P(u - w / 2, v + h, d)], A, f.n, uv2=ART.uv(name))


def bend(g, r0, r1, y0, y1, a0, a1, slot, n=24, top=True, ends=True):
    """Wygięta deska (wycinek walca): kąty od przodu (+Z) w stopniach, w stronę +X."""
    P = lambda a, r, y: V(r * math.sin(a), y, r * math.cos(a)); N = lambda a: V(math.sin(a), 0, math.cos(a)); s = "@" + slot
    q = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
    for a, b in zip(q, q[1:]):
        g.poly([P(a, r1, y0), P(b, r1, y0), P(b, r1, y1), P(a, r1, y1)], s, N(a) + N(b), normals=[N(a), N(b), N(b), N(a)])
        g.poly([P(a, r0, y0), P(b, r0, y0), P(b, r0, y1), P(a, r0, y1)], s, -N(a) - N(b), normals=[-N(a), -N(b), -N(b), -N(a)])
        if top:
            g.poly([P(a, r0, y1), P(b, r0, y1), P(b, r1, y1), P(a, r1, y1)], s, V(0, 1, 0)); g.poly([P(a, r0, y0), P(b, r0, y0), P(b, r1, y0), P(a, r1, y0)], s, V(0, -1, 0))
    if ends:
        for a, k in ((q[0], -1), (q[-1], 1)):
            g.poly([P(a, r0, y0), P(a, r1, y0), P(a, r1, y1), P(a, r0, y1)], s, V(math.cos(a), 0, -math.sin(a)) * k)


def arc(r, y, a0, a1, n=20):
    return [(r * math.sin(math.radians(a0 + (a1 - a0) * i / n)), y, r * math.cos(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def chips(g, x, y, z, n, slot, r=.030):
    """Stosik żetonów: jeden słupek z jasnymi paskami."""
    g.turn(x, y, z, [(0, 0), (r, 0), (r, .010 * n), (0, .010 * n)], slot, 18)
    for i in range(0, n, 2):
        g.turn(x, y + .010 * i + .003, z, [(r + .0008, 0), (r + .0008, .004)], "ks_krem", 18)


def tulip(g, x, y, z, k=1.0, up=1):
    """Mleczny klosz jak tulipan na mosiężnym gniazdku."""
    g.turn(x, y, z, [(0, 0), (.026 * k, 0), (.030 * k, .012 * k), (.022 * k, .034 * k), (0, .034 * k)], GOLD, 16, (0, up, 0))
    g.turn(x, y + up * .030 * k, z, [(.020 * k, 0), (.048 * k, .022 * k), (.058 * k, .060 * k), (.050 * k, .100 * k), (.064 * k, .128 * k), (.056 * k, .126 * k), (.040 * k, .100 * k), (.0, .098 * k)], "klosz", 20, (0, up, 0), soft=True)


# --- parter --------------------------------------------------------------------------------------------------------

@item
def klatka(g):
    """Kasa: półokrągła lada z mahoniu, mosiężna klatka z okienkiem, gzyms ze szyldem. Plecy na z = 0; kasjerka stoi w środku.
    Okienko i szyld są obrócone o A stopni w stronę -X, czyli do drzwi."""
    A = -36
    bend(g, .20, 1.20, 0, .12, -90, 90, W, 30); bend(g, 1.02, 1.12, .10, 1.00, -90, 90, W, 30)
    for i in range(7):
        a = -90 + 180 * i / 7; b = a + 180 / 7; bend(g, 1.11, 1.150, .24, .86, a + 3.4, b - 3.4, WL, 6)
        q = arc(1.158, .20, a + 2.6, b - 2.6, 6) + arc(1.158, .90, b - 2.6, a + 2.6, 6); g.tube(q + q[:1], .008, GOLD, 8)
    bend(g, .84, 1.27, 1.00, 1.06, -90, 90, WL, 34); g.tube(arc(1.27, 1.03, -90, 90, 34), .022, GOLD, 12); g.tube(arc(1.20, .125, -90, 90, 34), .012, GOLD, 8)
    R = 1.10
    for i in range(23):                                         # pręty; z przodu okienko z łukiem
        a = -88 + 176 * i / 22; t = math.radians(a); y0 = 1.06
        if abs(a - A) < 22:
            y0 = 1.60 + .16 * math.sqrt(max(0, 1 - ((a - A) / 22) ** 2))
        g.tube([(R * math.sin(t), y0, R * math.cos(t)), (R * math.sin(t), 2.12, R * math.cos(t))], .0095, GOLD, 10)
        if abs(a - A) >= 22:
            g.ball(R * math.sin(t), 1.58, R * math.cos(t), .020, .026, .020, GOLD, 12, 8)
    ring = [(math.radians(A) + math.radians(22) * math.cos(math.pi * k / 18), 1.60 + .16 * math.sin(math.pi * k / 18)) for k in range(19)]
    P = lambda a, y: (R * math.sin(a), y, R * math.cos(a)); g.tube([P(math.radians(A + 22), 1.06)] + [P(a, y) for a, y in ring] + [P(math.radians(A - 22), 1.06)], .020, GOLD, 12)
    g.tube(arc(R, 1.58, A + 24, 90, 20), .010, GOLD, 8); g.tube(arc(R, 1.58, -90, A - 24, 8), .010, GOLD, 8)
    for y in (2.12, 2.34):
        g.tube(arc(R, y, -90, 90, 34), .016, GOLD, 10)
    for i in range(22):                                         # zawijasy pod gzymsem
        t = math.radians(-84 + 168 * i / 21); d = V(math.sin(t), 0, math.cos(t)); s = V(d[2], 0, -d[0]); c = d * R + V(0, 2.23, 0)
        g.curve([tuple(c + s * .046 * math.cos(q) * k + V(0, .078 * math.sin(q) * k, 0)) for q, k in ((-1.4, 1), (-.3, 1), (.8, .92), (1.9, .80), (3.0, .62), (4.1, .42), (5.2, .20))], .0055, GOLD, 8, 3)
    bend(g, .02, 1.16, 2.34, 2.40, -90, 90, W, 30); bend(g, 1.02, 1.18, 2.40, 2.74, -90, 90, W, 30); bend(g, .02, 1.26, 2.74, 2.80, -90, 90, W, 30); bend(g, .02, 1.33, 2.80, 2.88, -90, 90, W, 30)
    for y, r in ((2.42, 1.185), (2.735, 1.20), (2.80, 1.28)):
        g.tube(arc(r, y, -90, 90, 34), .012, GOLD, 8)
    with g.at((0, 0, 0), ry=A):
        g.rbox(-.58, .58, 2.40, 2.75, 1.00, 1.235, W, .020); f = g.front(1.236); art(g, f, 0, 2.42, 1.12, .30, "kasa", .001)
    bulbs(g, [p for p in arc(1.30, 2.755, -88, 88, 26)], .020)
    # w środku: regał z żetonami i banknotami, lampka, kasa sklepowa, papiery
    g.rbox(-.92, .92, 1.0, 2.20, .00, .035, WL, .006)
    for y in (1.12, 1.46, 1.80):
        g.rbox(-.90, .90, y, y + .030, .03, .25, W, .008); r = random.Random(int(y * 100))
        for i in range(17):
            x = -.80 + i * .10
            if i % 6 == 5:
                for j in range(4):
                    g.rbox(x - .045, x + .045, y + .032 + j * .026, y + .055 + j * .026, .07, .20, "ks_krem" if j % 2 else "kas_lisc", .004)
            else:
                chips(g, x, y + .030, .13 + r.uniform(-.02, .02), r.randint(6, 17), r.choice(("bl_czerwona", "bl_niebieska", "ks_noc", GOLD, "kas_lisc")), .036)
    with g.at((.70, 1.06, .72), ry=50):
        g.turn(0, 0, 0, [(0, 0), (.070, 0), (.074, .012), (.030, .030), (.016, .050), (.024, .090), (.030, .120), (.014, .150), (.012, .260), (0, .260)], GOLD, 24, soft=False)
        g.turn(0, .215, 0, [(.125, 0), (.122, .004), (.070, .155), (.066, .155), (.118, 0)], "abazur", 28); g.ball(0, .27, 0, .030, .036, .030, "swiatlo", 12, 8)
    with g.at((.10, 1.06, 1.00), ry=8):
        g.pad(-.19, .19, 0, .14, -.17, .17, "ks_wino", .035); g.pad(-.17, .17, .12, .33, -.17, -.02, "ks_wino", .035); f = g.front(.0); g.rbox(-.13, .13, .20, .30, -.03, .002, "ks_noc", .008)
        for i in range(4):
            for j in range(3):
                with g.at((-.105 + i * .070, .148 + j * .022, .125 - j * .055)):
                    g.turn(0, 0, 0, [(0, 0), (.022, 0), (.020, .012), (0, .014)], "ks_krem" if (i + j) % 3 else GOLD, 14)
        g.tube([(.19, .20, -.06), (.235, .20, -.06), (.235, .27, .03)], .010, GOLD, 10); g.ball(.235, .28, .04, .022, .022, .022, "bl_czerwona", 12, 8)
    for x, z, n, c in ((-.80, .72, 9, "bl_czerwona"), (-.86, .64, 5, "bl_niebieska"), (-.34, .98, 12, GOLD), (-.25, 1.01, 7, "ks_noc")):
        chips(g, x, 1.06, z, n, c, .034)
    with g.at((-.60, 1.063, .90), ry=-30):
        g.rbox(-.07, .07, 0, .003, -.10, .10, "papier", .001)


@item
def podest(g):
    """Okrągły podest pod Złotą Kanapę: dwa stopnie, pikowany bok, żarówki dookoła."""
    g.turn(0, 0, 0, [(0, 0), (1.42, 0), (1.44, .02), (1.44, .12), (1.41, .15), (0, .15)], W, 56); g.turn(0, .15, 0, [(1.20, 0), (1.20, .18), (1.17, .21), (0, .21)], WINE, 56)
    g.turn(0, .355, 0, [(1.21, 0), (1.22, .010), (1.21, .022), (1.14, .022), (1.14, 0)], GOLD, 56); g.turn(0, .150, 0, [(1.42, 0), (1.43, .008), (1.41, .018), (1.33, .018), (1.33, 0)], GOLD, 56)
    for i in range(28):
        a = TAU * i / 28; g.ball(1.445 * math.sin(a), .075, 1.445 * math.cos(a), .026, .026, .026, ("neon_zolty", "swiatlo")[i % 2], 12, 8)
        g.ball(1.205 * math.sin(a), .25, 1.205 * math.cos(a), .014, .014, .014, GOLD, 10, 6)


@item
def sznur(g):
    """Mosiężny słupek i kawałek sznura do następnego, 1,30 m w stronę +X."""
    slupek(g)
    g.snake([(.04, .87, 0), (.25, .72, 0), (.65, .60, 0), (1.05, .72, 0), (1.26, .87, 0)], [.024, .030, .032, .030, .024], RED, 14, 6)
    for x in (.045, 1.255):
        g.ball(x, .87, 0, .030, .034, .030, GOLD, 14, 8)


@item
def slupek(g):
    """Sam słupek (koniec sznura)."""
    g.turn(0, 0, 0, [(0, 0), (.155, 0), (.160, .010), (.150, .028), (.070, .046), (.036, .070), (.026, .10), (.026, .84), (.040, .855), (.040, .895), (.026, .91), (.024, .94), (0, .94)], GOLD, 32)
    g.ball(0, .985, 0, .052, .052, .052, GOLD, 22, 14)


def chandelier(g, arms, R, drop, k=1.0, low=0):
    """Żyrandol: zero przy suficie, łańcuch, toczony trzon i ramiona w kształcie S. low = ramiona drugiego, niższego piętra."""
    g.turn(0, -.05, 0, [(0, 0), (.05, 0), (.10 * k, .028), (.11 * k, .05), (0, .05)], GOLD, 28)
    n = max(2, int((drop - .30 * k) / .058))
    for i in range(n):
        g.ring((0, -.075 - i * (drop - .30 * k) / n, 0), (1, 0, 0) if i % 2 else (0, 0, 1), .020, .0060, GOLD, 12, 6)
    y = -drop
    g.turn(0, y - .30 * k, 0, [(0, 0), (.018 * k, .006), (.030 * k, .028 * k), (.016 * k, .050 * k), (.050 * k, .085 * k), (.086 * k, .135 * k), (.066 * k, .19 * k), (.026 * k, .23 * k), (.040 * k, .28 * k), (.058 * k, .34 * k), (.034 * k, .40 * k), (.020 * k, .47 * k), (.034 * k, .51 * k), (.016 * k, .55 * k), (0, .56 * k)], GOLD, 30, soft=True)
    for lv, (num, r_, yy, kk) in enumerate([(arms, R, y, 1.0)] + ([(low, R * .60, y - .22 * k, .9)] if low else [])):
        for i in range(num):
            a = TAU * (i + .5 * lv) / num; d = V(math.sin(a), 0, math.cos(a)); q = lambda u, v: tuple(d * u + V(0, yy + v, 0))
            g.snake([q(.05 * k, -.13 * k), q(r_ * .38, -.22 * k), q(r_ * .72, -.17 * k), q(r_ * .96, -.05 * k), q(r_, .03 * k)], [.016 * k, .015 * k, .014 * k, .013 * k, .013 * k], GOLD, 12, 5)
            g.curve([q(r_ * .52, -.20 * k), q(r_ * .60, -.11 * k), q(r_ * .50, -.065 * k), q(r_ * .42, -.10 * k), q(r_ * .47, -.14 * k)], .007 * k, GOLD, 8, 4)
            g.turn(*q(r_, .025 * k), [(0, 0), (.038 * k, .004), (.046 * k, .016 * k), (.018 * k, .022 * k), (0, .022 * k)], GOLD, 18); tulip(g, *q(r_, .045 * k), k * 1.12 * kk)
    for i in range(arms):                                        # sznury kryształków między ramionami
        a, b = TAU * i / arms, TAU * (i + 1) / arms
        for j in range(1, 7):
            t = j / 7; p = V(math.sin(a), 0, math.cos(a)) * (1 - t) + V(math.sin(b), 0, math.cos(b)) * t; g.ball(*(p * R * .96 + V(0, y - .02 * k - .10 * k * math.sin(math.pi * t), 0)), .010 * k, .013 * k, .010 * k, "bursztyn", 8, 5)


@item
def zyrandol_hol(g):
    chandelier(g, 10, .82, 1.25, 1.55, 5)


@item
def zyrandol(g):
    chandelier(g, 6, .40, .42, .92)


@item
def kinkiet(g):
    """Kinkiet na dwa klosze, plecy na z = 0."""
    g.turn(0, 0, 0, [(0, 0), (.055, 0), (.060, .008), (.046, .020), (.026, .030), (0, .034)], GOLD, 24, (0, 0, 1)); g.snake([(0, -.16, .012), (0, -.08, .022), (0, .10, .022), (0, .19, .012)], [.010, .020, .020, .010], GOLD, 12, 5)
    for s in (-1, 1):
        g.snake([(0, -.02, .03), (s * .05, -.07, .07), (s * .115, -.05, .105), (s * .135, .01, .11)], [.012, .011, .011, .010], GOLD, 10, 5); tulip(g, s * .135, .01, .11, .82)


@item
def palma(g):
    """Palma w mosiężnej donicy, ok. 1,9 m."""
    g.turn(0, 0, 0, [(0, 0), (.13, 0), (.15, .012), (.12, .045), (.10, .07), (.17, .15), (.215, .27), (.215, .33), (.235, .345), (.235, .375), (.20, .375), (.20, .34), (0, .34)], GOLD, 36); g.turn(0, .335, 0, [(.198, 0), (.10, .014), (0, .018)], "kas_ziemia", 24)
    r = random.Random(6)
    for x, z, h, lean in ((0, 0, .72, .05), (.07, .05, .50, .16), (-.07, .02, .42, -.14)):
        t = V(x + lean, .34 + h, z); g.snake([(x, .33, z), (x + lean * .3, .34 + h * .5, z), tuple(t)], [.030, .025, .021], "kas_rura", 10, 5); m = 9
        for i in range(m):
            a = TAU * i / m + r.uniform(-.2, .2) + x * 9; L = r.uniform(.46, .66) * (.75 + h * .4); d = V(math.cos(a), 0, math.sin(a)); s = V(-d[2], 0, d[0]); up = r.uniform(.34, .62)
            q = lambda u: t + d * L * u + V(0, L * (up * 1.7 * u - 1.35 * u * u), 0)
            g.tube([tuple(q(u)) for u in np.linspace(0, .97, 8)], .0035, "kas_lisc_c", 6)
            for e in (-1, 1):
                for j in range(9):                               # listki: grube, zaokrąglone, po obu stronach nerwu
                    u = .14 + j * .098; w = .150 * math.sin(math.pi * min(1, .20 + u * .84)) ** .8 * L / .55; p = q(u); tip = q(min(u + .16, 1.03)) + s * e * w - V(0, w * .32, 0); mid = (p + tip) / 2 + V(0, .018, 0); b = (q(min(u + .085, 1)) - p) * .55
                    g.poly([p, mid - b * .2, tip, mid + b], "@" + ("kas_lisc" if (i + j) % 3 else "kas_lisc_c"), V(0, 1, 0)); g.poly([p, mid - b * .2, tip, mid + b], "@kas_lisc_c", V(0, -1, 0))


def frame_(g, w, h, name, k=1.0, lit=False):
    """Bogata złota rama z obrazem; plecy na z = 0, zero w środku obrazu."""
    g.rbox(-w / 2 - .02, w / 2 + .02, -h / 2 - .02, h / 2 + .02, 0, .020, W, .004); f = Facade(g, V(0, 0, .021), V(0, 0, 1), 1, 0, 1, "@stal"); art(g, f, 0, -h / 2, w, h, name, .001); b = .055 * k
    for s in (-1, 1):
        g.pad(s * (w / 2 + b) - b, s * (w / 2 + b) + b, -h / 2 - b * 1.2, h / 2 + b * 1.2, 0, .055 * k, GOLD, .026 * k); g.pad(-w / 2 - b * 1.2, w / 2 + b * 1.2, s * (h / 2 + b) - b, s * (h / 2 + b) + b, 0, .055 * k, GOLD, .026 * k)
        for x0, x1, y0, y1 in ((s * (w / 2 - .004), s * (w / 2 + .012), -h / 2, h / 2),):
            g.rbox(min(x0, x1), max(x0, x1), y0, y1, .02, .034 * k, W, .003)
        for e in (-1, 1):                                        # narożne muszle
            c = (s * (w / 2 + b), e * (h / 2 + b)); g.ball(*c, .050 * k, b * 1.35, b * 1.35, .030 * k, GOLD, 20, 12)
            for i in range(5):
                a = math.atan2(e, s) + (i - 2) * .52; g.ball(c[0] + math.cos(a) * b * 1.25, c[1] + math.sin(a) * b * 1.25, .045 * k, b * .40, b * .40, .020 * k, GOLD, 10, 7)
    n = max(3, int(w / .16))
    for i in range(n):
        for e in (-1, 1):
            x = -w / 2 + w * (i + .5) / n; (g.ball(x, e * (h / 2 + b), .055 * k, .020, .020, .018, ("neon_zolty", "swiatlo")[i % 2], 12, 8) if lit else g.ball(x, e * (h / 2 + b), .054 * k, .022 * k, .013 * k, .010 * k, GOLD, 10, 6))
    if lit:
        m = max(3, int(h / .16))
        for i in range(m):
            for e in (-1, 1):
                g.ball(e * (w / 2 + b), -h / 2 + h * (i + .5) / m, .055 * k, .020, .020, .018, ("neon_zolty", "swiatlo")[i % 2], 12, 8)


@item
def obraz_kanapa(g):
    frame_(g, 1.92, 1.20, "kanapa", 1.5, True)


for _n in ("zalozyciel", "ochrona", "legenda", "krol", "kaczka"):
    def _p(g, n=_n):
        frame_(g, .50, .664, n, .78)
    _p.__name__ = "portret_" + _n; item(_p)


@item
def tablica_wieczoru(g):
    """Sztaluga przy wejściu: nagłówek i puste pole 0,62 x 0,62 na obrazek gry (środek y = 1,02, z = 0,055)."""
    for s in (-1, 1):
        g.tube([(s * .36, 0, .10), (s * .22, 1.72, -.05)], .015, W, 12)
    g.tube([(0, 0, -.42), (0, 1.60, -.07)], .013, W, 12); g.tube([(-.30, .60, .06), (.30, .60, .06)], .013, GOLD, 10)
    g.rbox(-.40, .40, .64, 1.60, .0, .040, W, .014); g.rbox(-.325, .325, .695, 1.345, .034, .046, WINE, .004)
    for q in ((-.335, .685, .335, .685), (.335, .685, .335, 1.355), (.335, 1.355, -.335, 1.355), (-.335, 1.355, -.335, .685)):
        g.tube([(q[0], q[1], .048), (q[2], q[3], .048)], .010, GOLD, 10)
    art(g, g.front(.041), 0, 1.385, .72, .18, "wieczor", .001); bulbs(g, between((-.37, 1.59, .045), (.37, 1.59, .045), 11) + between((-.37, .665, .045), (.37, .665, .045), 11), .015)


@item
def tablica_jackpot(g):
    """Tablica nad automatami: szyld i czarne pole na cyfry (środek y = 0,125, z = 0,095); plecy na z = 0, zero na dole."""
    g.pad(-1.30, 1.30, 0, .66, 0, .080, "ks_wino_c", .040); g.rbox(-1.10, 1.10, .035, .275, .05, .088, "ks_noc", .010); g.tube([(-1.11, .030, .088), (1.11, .030, .088), (1.11, .280, .088), (-1.11, .280, .088), (-1.11, .030, .088)], .010, GOLD, 10, .015)
    art(g, g.front(.081), 0, .315, 1.24, .31, "jackpot", .001); bulbs(g, between((-1.24, .645, .07), (1.24, .645, .07), 26) + between((-1.24, .015, .07), (1.24, .015, .07), 26) + between((-1.275, .08, .07), (-1.275, .58, .07), 6) + between((1.275, .08, .07), (1.275, .58, .07), 6), .021)
    for s in (-1, 1):
        g.turn(s * .88, .46, .078, [(0, 0), (.105, 0), (.11, .012), (.08, .022), (0, .022)], GOLD, 30, (0, 0, 1)); g.turn(s * .88, .46, .098, [(0, 0), (.070, 0), (.060, .008), (0, .010)], "zolty", 26, (0, 0, 1))


@item
def monety(g):
    """Słupki wielkich monet."""
    r = random.Random(8)
    for x, z, n, R in ((0, 0, 15, .13), (.27, .05, 9, .13), (.12, .24, 5, .13), (-.22, .17, 3, .13)):
        for i in range(n):
            g.turn(x + r.uniform(-.012, .012), i * .042, z + r.uniform(-.012, .012), [(0, 0), (R - .010, 0), (R, .009), (R, .031), (R - .010, .040), (R * .72, .040), (R * .70, .036), (0, .036)], GOLD if i % 3 else "zolty", 28)


@item
def tabliczka_gora(g):
    tabliczka(g, "gora")


@item
def tabliczka_dol(g):
    tabliczka(g, "dol")


def tabliczka(g, name):
    """Szyld na łańcuszkach: zero przy suficie, 0,56 x 0,28."""
    g.pad(-.32, .32, -.52, -.20, -.022, .022, W, .018)
    for b in (False, True):
        art(g, g.front(-.023 if b else .023, 0, b), 0, -.50, .56, .28, name, .001)
    for s in (-1, 1):
        for i in range(5):
            g.ring((s * .24, -.02 - i * .040, 0), (1, 0, 0) if i % 2 else (0, 0, 1), .015, .0045, GOLD, 10, 6)


# --- salon kart ----------------------------------------------------------------------------------------------------

@item
def bar(g):
    """Bar: 3,6 m mahoniu, zaokrąglony róg blatu, reling, nalewaki, szklanki. Barman stoi za nim (z < -0,35)."""
    L = 1.80
    g.rbox(-L, L, 0, .10, -.26, .24, W, .012); g.rbox(-L, L, .08, 1.02, -.24, .22, W, .012)
    for i in range(5):
        x = -L + .36 + i * .72; f = g.front(.22); F.rb(f, x - .29, x + .29, .22, .88, 0, .030, "@" + WL, .022); q = [(x - .32, .19), (x + .32, .19), (x + .32, .91), (x - .32, .91), (x - .32, .19)]; g.tube([(u, v, .226) for u, v in q], .008, GOLD, 8)
        g.turn(x, .55, .245, [(0, 0), (.060, 0), (.055, .012), (.030, .020), (0, .022)], GOLD, 26, (0, 0, 1))
    g.pad(-L - .10, L + .10, 1.02, 1.10, -.32, .36, WL, .036); g.tube([(-L - .06, 1.035, .335), (L + .06, 1.035, .335)], .012, GOLD, 10)
    g.tube([(-L, .20, .40), (L, .20, .40)], .020, GOLD, 14)
    for i in range(5):
        x = -L + .10 + i * (2 * L - .20) / 4; g.tube([(x, .20, .40), (x, .20, .30), (x, .14, .23)], .012, GOLD, 10, .03)
    for s in (-1, 1):
        g.ball(s * L, .20, .40, .040, .040, .040, GOLD, 16, 10)
    T = 1.10
    g.turn(.30, T, -.05, [(0, 0), (.070, 0), (.074, .010), (.034, .030), (.030, .26), (0, .26)], GOLD, 24); g.snake([(-.02, T + .29, -.05), (.10, T + .30, -.05), (.50, T + .30, -.05), (.62, T + .29, -.05)], [.034, .040, .040, .034], GOLD, 16, 5)
    for i, c in enumerate(("bl_czerwona", "ks_noc", "kas_lisc")):                          # nalewaki
        x = .10 + i * .20; g.tube([(x, T + .30, -.02), (x, T + .30, .055), (x, T + .23, .075)], .012, GOLD, 10, .02); g.turn(x, T + .33, -.05, [(.010, 0), (.014, .02), (.026, .07), (.024, .15), (.012, .18), (0, .185)], c, 16, soft=True)
    g.rbox(-.02, .62, T, T + .012, .02, .16, "kas_cynk", .004)
    for x, z, h, c in ((-1.35, .10, .7, "bursztyn"), (-1.22, .16, .4, "bursztyn"), (1.10, .12, .6, "pomaranczowy"), (1.45, .04, .8, "bursztyn"), (-.55, .14, .5, "kas_lisc")):
        g.turn(x, T, z, [(0, 0), (.036, 0), (.038, .008), (.044, .12), (.040, .12), (.034, .014), (0, .014)], "sloik", 20); g.turn(x, T, z, [(0, .015), (.033, .015), (.034 + .005 * h, .015 + .09 * h), (0, .015 + .09 * h)], c, 18)
    for i in range(6):
        g.turn(-1.00 + (i % 3) * .095, T, -.16 - (i // 3) * .095, [(0, 0), (.034, 0), (.040, .11), (.037, .11), (.031, .010), (0, .010)], "sloik", 16)
    g.turn(.95, T, -.12, [(0, 0), (.036, 0), (.040, .010), (.046, .12), (.046, .15), (.036, .18), (.022, .205), (.020, .23), (0, .235)], "kas_cynk", 22)                                 # shaker
    with g.at((-1.62, T, .02)):
        g.turn(0, 0, 0, [(0, 0), (.070, 0), (.074, .012), (.028, .030), (.014, .06), (.026, .11), (.012, .16), (.012, .26), (0, .26)], GOLD, 22); g.turn(0, .215, 0, [(.125, 0), (.122, .004), (.070, .150), (.066, .150), (.118, 0)], "abazur", 28); g.ball(0, .26, 0, .028, .034, .028, "swiatlo", 12, 8)


BOTTLES = ([(0, 0), (.036, 0), (.040, .008), (.040, .15), (.030, .18), (.014, .21), (.014, .27), (0, .27)], [(0, 0), (.044, 0), (.052, .014), (.052, .07), (.036, .13), (.015, .16), (.015, .22), (0, .22)],
           [(0, 0), (.042, 0), (.046, .008), (.046, .13), (.036, .15), (.015, .165), (.015, .225), (0, .225)], [(0, 0), (.034, 0), (.036, .01), (.036, .19), (.014, .235), (.014, .30), (0, .30)])


@item
def regal_bar(g):
    """Ściana butelek za barem: trzy łuki, plecy na z = 0, 3,3 x 2,35 m, z szyldem."""
    X, H = 1.65, 2.20; g.rbox(-X, X, 0, H, 0, .030, WL, .004); g.rbox(-X, X, 0, .86, 0, .40, W, .014)
    for i in range(6):
        x = -X + .275 + i * .55; f = g.front(.40); F.rb(f, x - .23, x + .23, .10, .78, 0, .022, "@" + WL, .018); g.knob(f, x + (.16 if i % 2 == 0 else -.16), .46, .022, GOLD, .014)
    g.pad(-X - .05, X + .05, .86, .92, 0, .45, W, .026)
    for x in (-X, -X / 3, X / 3, X):
        a, b = x - .06, x + .06; g.rbox(a, b, .90, H, .0, .26, W, .012); g.tube([(x, .98, .265), (x, H - .42, .265)], .010, GOLD, 8); g.turn(x, H - .42, .24, [(0, 0), (.05, 0), (.07, .05), (.07, .08), (0, .08)], GOLD, 20)
    for k in range(3):
        c = -X + X / 3 + k * 2 * X / 3; w = X / 3 - .06
        for y in (1.22, 1.52, 1.82):
            g.rbox(c - w, c + w, y, y + .022, .02, .22, W, .005)
        r = random.Random(k + 1)
        for lv, y in enumerate((.92, 1.242, 1.542)):
            n = 8
            for i in range(n):
                x = c - w + .07 + i * (2 * w - .14) / (n - 1); p = BOTTLES[(i + lv * 3 + k) % 4]; s = .92 if y > 1.2 else 1.0; col = ("kas_lisc", "bursztyn", "bl_czerwona", "ks_noc", "bursztyn", "bl_niebieska", GOLD)[r.randrange(7)]
                q = [(a * s, b * s) for a, b in p]; g.turn(x, y, .12 + r.uniform(-.01, .02), q, col, 14); m = max(a for a, _ in q); g.turn(x, y + .035, .12, [(m + .002, 0), (m + .002, .065 * s)], "ks_krem", 14); g.turn(x, y + q[-1][1] - .004, .12, [(0, 0), (.017, 0), (.017, .022), (0, .024)], GOLD, 10)
        arch = [(c + w * math.cos(math.pi * i / 16), 1.90 + .20 * math.sin(math.pi * i / 16)) for i in range(17)]                       # łuk nad półkami
        for a, b in zip(arch, arch[1:]):
            g.poly([V(a[0], a[1], .24), V(b[0], b[1], .24), V(b[0], H, .24), V(a[0], H, .24)], "@" + W, V(0, 0, 1)); g.poly([V(a[0], a[1], .24), V(b[0], b[1], .24), V(b[0], b[1], .02), V(a[0], a[1], .02)], "@" + W, V(0, -1, 0))
        g.tube([(u, v, .245) for u, v in arch], .010, GOLD, 8); g.tube([(c - w + .05, 1.86, .06), (c + w - .05, 1.86, .06)], .010, "swiatlo", 8)
    g.pad(-X - .08, X + .08, H, H + .09, 0, .34, W, .030); g.tube([(-X - .06, H + .01, .335), (X + .06, H + .01, .335)], .011, GOLD, 8)
    g.pad(-.66, .66, H + .06, H + .40, .06, .16, W, .030); art(g, g.front(.161), 0, H + .09, 1.16, .29, "bar", .001)


@item
def hoker(g):
    """Czerwony hoker z mosiężnym podnóżkiem."""
    g.turn(0, 0, 0, [(0, 0), (.19, 0), (.20, .012), (.17, .030), (.05, .05), (.034, .08), (.030, .66), (.06, .69), (0, .69)], GOLD, 32); g.ring((0, .26, 0), (0, 1, 0), .155, .014, GOLD, 30, 8)
    for i in range(3):
        a = TAU * i / 3; g.tube([(.03 * math.sin(a), .26, .03 * math.cos(a)), (.155 * math.sin(a), .26, .155 * math.cos(a))], .008, GOLD, 8)
    g.turn(0, .69, 0, [(0, 0), (.18, 0), (.195, .012), (.195, .028), (0, .028)], W, 32); g.turn(0, .715, 0, [(0, 0), (.185, 0), (.205, .030), (.195, .070), (.13, .092), (0, .098)], RED, 32, soft=True); g.ring((0, .722, 0), (0, 1, 0), .193, .009, GOLD, 34, 8)


@item
def krzeslo(g):
    """Krzesło z owalnym oparciem w czerwonym welurze."""
    for x, z in ((-.18, .17), (.18, .17), (-.16, -.18), (.16, -.18)):
        g.leg(x, z, .42, W, .013, .022, (x * .12, z * .16))
    g.pad(-.23, .23, .39, .455, -.215, .225, W, .024); g.pad(-.215, .215, .44, .535, -.20, .215, RED, .045, .018); g.loop(-.212, .212, -.196, .212, .452, GOLD, .005, "y", .05)
    for s in (-1, 1):
        g.snake([(s * .15, .42, -.19), (s * .135, .56, -.215), (s * .12, .66, -.235)], [.020, .018, .018], W, 10, 4)
    with g.at((0, .86, -.262), rx=-9):
        g.loft([((0, 0, z), (.205 * k, 0, 0), (0, .255 * k, 0)) for z, k in ((-.022, .94), (-.010, 1), (.010, 1), (.020, .95))], W, 36); g.loft([((0, 0, z), (.160 * k, 0, 0), (0, .208 * k, 0)) for z, k in ((.012, 1), (.032, 1), (.050, .86), (.058, .5), (.060, .02))], RED, 34)
        q = [(.205 * math.cos(TAU * i / 40), .255 * math.sin(TAU * i / 40), .020) for i in range(41)]; g.tube(q, .006, GOLD, 8)


@item
def stolik(g):
    """Okrągły stolik z lampką, dwie szklanki i stosik żetonów."""
    g.turn(0, 0, 0, [(0, 0), (.21, 0), (.22, .014), (.18, .034), (.06, .06), (.034, .10), (.040, .30), (.052, .42), (.034, .56), (.10, .66), (.12, .69), (0, .69)], W, 32, soft=False); g.turn(0, .69, 0, [(0, 0), (.31, 0), (.335, .014), (.335, .034), (.315, .048), (0, .048)], WL, 40); g.ring((0, .714, 0), (0, 1, 0), .335, .009, GOLD, 44, 8)
    T = .738; g.turn(0, T, 0, [(0, 0), (.055, 0), (.058, .010), (.022, .026), (.011, .05), (.020, .09), (.010, .13), (.010, .20), (0, .20)], GOLD, 20); g.turn(0, T + .165, 0, [(.105, 0), (.102, .004), (.058, .125), (.054, .125), (.098, 0)], "abazur", 26); g.ball(0, T + .20, 0, .022, .028, .022, "swiatlo", 12, 8)
    for x, z in ((.18, .10), (-.16, -.13)):
        g.turn(x, T, z, [(0, 0), (.032, 0), (.034, .008), (.039, .10), (.036, .10), (.030, .012), (0, .012)], "sloik", 18); g.turn(x, T, z, [(0, .013), (.029, .013), (.033, .066), (0, .066)], "bursztyn", 16)
    chips(g, -.15, T, .14, 6, "bl_czerwona"); chips(g, -.21, T, .07, 3, "bl_niebieska")


@item
def lampa_stol(g):
    """Zielona lampa nad stół do kart: zero przy suficie, klosz 1,25 m niżej."""
    g.turn(0, -.045, 0, [(0, 0), (.05, 0), (.075, .02), (.080, .045), (0, .045)], GOLD, 24); g.tube([(0, -.04, 0), (0, -1.00, 0)], .008, GOLD, 10)
    g.turn(0, -1.26, 0, [(.275, 0), (.285, .008), (.262, .060), (.205, .130), (.120, .180), (.055, .205), (.045, .245), (.025, .26), (0, .262)], "kas_klosz_z", 44); g.turn(0, -1.256, 0, [(.270, 0), (.250, .055), (.195, .120), (.110, .168), (0, .180)], "ks_krem", 44); g.ring((0, -1.256, 0), (0, 1, 0), .280, .009, GOLD, 46, 8)
    g.turn(0, -1.20, 0, [(0, 0), (.036, .010), (.044, .040), (.030, .085), (0, .10)], "swiatlo", 18, soft=True); g.turn(0, -1.035, 0, [(0, 0), (.040, 0), (.046, .020), (.022, .045), (0, .045)], GOLD, 20)


def cloth(g, pts, y0, y1, slot, folds, amp, sweep=0.0, waist=None):
    """Upięta tkanina: pts = (x lewy, x prawy) u góry; waist = (wysokość, x środka, szerokość) - tu ściąga ją chwost."""
    m, n = folds * 8, 14; x0, x1 = pts
    def P(i, j):
        t, s = i / m, j / n; y = y1 + (y0 - y1) * s; a, b = x0, x1
        if waist:
            wy, wx, ww = waist; k = (y1 - y) / (y1 - wy) if y > wy else 1 - .55 * (wy - y) / max(wy - y0, 1e-3); k = max(0, min(1, k)); k = k * k * (3 - 2 * k); a, b = x0 + (wx - ww / 2 - x0) * k, x1 + (wx + ww / 2 - x1) * k
        d = amp * (.45 + .55 * math.sin(math.pi * min(1, s * 1.2 + .15))); return V(a + (b - a) * t, y, .055 + d * math.sin(TAU * folds * t) + d * .3 * math.sin(TAU * folds * 2.3 * t + 1))
    G_ = [[P(i, j) for j in range(n + 1)] for i in range(m + 1)]
    def N(i, j):
        q = np.cross(G_[min(i + 1, m)][j] - G_[max(i - 1, 0)][j], G_[i][min(j + 1, n)] - G_[i][max(j - 1, 0)]); q = q if q[2] > 0 else -q; return F.unit(q)
    for i in range(m):
        for j in range(n):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; ns = [N(*q) for q in k]; g.poly([G_[a][b] for a, b in k], "@" + slot, sum(ns), normals=ns)


def drape(g, w, h, slot, folds=4):
    """Zasłony na okno szerokości w: karnisz z kulami, dwie upięte połowy, lambrekin z frędzlami. Zero w środku dołu okna, plecy na z = 0."""
    e = .34; X = w / 2 + e; top = h + .30
    for s in (-1, 1):
        a, b = sorted((s * X, s * (w / 2 - w * .22))); cloth(g, (a, b), -.62, top - .05, slot, folds, .030, waist=(h * .22, s * (w / 2 + e * .55), .20)); y = h * .22; c = s * (w / 2 + e * .55)
        g.snake([(c - .11, y + .02, .06), (c - .06, y - .015, .115), (c + .06, y - .015, .115), (c + .11, y + .02, .06)], [.013] * 4, GOLD, 10, 5); g.ball(c, y - .02, .125, .024, .024, .022, GOLD, 12, 8); g.turn(c, y - .17, .125, [(0, 0), (.026, 0), (.014, .12), (.010, .15), (0, .15)], GOLD, 12)
        g.ball(s * (X + .07), top, .075, .046, .046, .046, GOLD, 18, 12); g.rbox(s * (X - .02) - .012, s * (X - .02) + .012, top - .03, top + .03, 0, .075, GOLD, .006)
    g.tube([(-X - .05, top, .075), (X + .05, top, .075)], .017, GOLD, 14)
    n = max(2, round(2 * X / .62)); q = 2 * X / n
    for i in range(n):                                          # lambrekin: półkola z fałdami
        c = -X + q * (i + .5); m = 16
        for j in range(5):
            y0, y1 = j / 5, (j + 1) / 5; P = lambda t, v: V(c + q * .53 * math.cos(math.pi * t) * (1 - .10 * v), top - .02 - v * .34 * math.sin(math.pi * t) ** .8 - v * .05, .105 + .040 * math.sin(math.pi * t) * math.sin(math.pi * (.2 + v * .75)) + .012 * math.sin(v * 15))
            for k in range(m):
                a, b = k / m, (k + 1) / m; g.poly([P(a, y0), P(b, y0), P(b, y1), P(a, y1)], "@" + slot, V(0, 0, 1))
        g.tube([tuple(P(t, 1.0) + V(0, 0, .004)) for t in np.linspace(0, 1, 18)], .009, GOLD, 8); g.ball(c + q / 2 if i < n - 1 else c - q / 2, top - .05, .125, .026, .032, .022, GOLD, 12, 8)
    return X


@item
def zaslona(g):
    drape(g, 1.25, 1.66, GREEN)


@item
def zaslona_hol(g):
    drape(g, 3.40, 2.35, RED, 6)


@item
def wieszak(g):
    """Wieszak na płaszcze: gięte drewno, dwa płaszcze, kapelusz i parasol."""
    g.turn(0, 0, 0, [(0, 0), (.05, 0), (.05, .10), (.024, .16), (.024, 1.62), (.036, 1.66), (.020, 1.74), (0, 1.75)], W, 20); g.ball(0, 1.775, 0, .034, .034, .034, GOLD, 14, 10)
    for i in range(4):
        a = TAU * i / 4 + .4; d = V(math.sin(a), 0, math.cos(a)); q = lambda u, v: tuple(d * u + V(0, v, 0)); g.snake([q(.03, .34), q(.14, .22), q(.20, .06), q(.27, .018)], [.016, .016, .016, .018], W, 10, 5); g.snake([q(.02, 1.42), q(.10, 1.48), q(.17, 1.58), q(.15, 1.68), q(.19, 1.74)], [.013, .013, .012, .011, .014], W, 10, 5)
    for a, c, L in ((.4, "ks_noc", .92), (.4 + math.pi, "sk_braz", .80)):
        with g.at((.17 * math.sin(a), 1.56, .17 * math.cos(a)), ry=math.degrees(a)):
            g.loft([((0, 0, 0), (.03, 0, 0), (0, 0, .03)), ((0, -.05, .02), (.12, 0, 0), (0, 0, .055)), ((0, -.14, .03), (.19, 0, 0), (0, 0, .070)), ((0, -.45, .03), (.17, 0, 0), (0, 0, .075)), ((0, -L * .8, .03), (.20, 0, 0), (0, 0, .085)), ((0, -L, .03), (.215, 0, 0), (0, 0, .085))], c, 26)
            for s in (-1, 1):
                g.snake([(s * .16, -.10, .03), (s * .215, -.30, .05), (s * .20, -.56, .07)], [.055, .050, .046], c, 14, 5)
            for k in range(3):
                g.ball(0, -.25 - k * .15, .107, .013, .013, .008, GOLD, 10, 6)
    with g.at((.15 * math.sin(1.97), 1.72, .15 * math.cos(1.97)), rz=-14):
        g.turn(0, 0, 0, [(0, 0), (.15, 0), (.158, .008), (.10, .020), (.088, .09), (.070, .115), (0, .108)], "ks_noc", 30, soft=False); g.turn(0, .022, 0, [(.0995, 0), (.0935, .030)], RED, 30)


import kasyno_meble2  # noqa: E402,F401  piwnica, neony i elewacja


def main():
    from paint import painted_raw, stamp
    names = sys.argv[1:] or ALL
    for n in names:
        g = G("rek_kas_" + n); ALL[n](g)
        for key in ("b", "d"):
            assert not g.tri[key], f"{n}: ścianki bez materiału"
        g.scale_uv(); path = f"{OUT}/rek_kas_{n}.glb"; tmp = f"{OUT}/_rek_kas_{n}.glb"; g.write(tmp)
        if os.path.exists(path) and stamp(open(tmp, "rb").read()) == painted_raw(path):
            os.remove(tmp); print("  bez zmian", n)
        else:
            os.replace(tmp, path)


if __name__ == "__main__":
    main()
