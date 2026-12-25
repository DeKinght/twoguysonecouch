"""Klocki siłowni IRON BRO (missions_special.silownia): siłomierz, bieżnia donikąd, ring, chwyty na ściance, szafki, sauna, beczka z lodem, bar z jajkami."""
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
from micro import hexa
from stapl import body, frame

TAU = math.tau


def at(q, f):
    """Ta sama ściana, ale dla innego odbiorcy (rek)."""
    return Facade(q, f.o, f.n, 1, 0, 3, "@bl_czarna")


def plate(g, o, ax, r, w, slot, n=36):
    """Talerz do sztangi: rant, wklęsła tarcza, stalowa tuleja."""
    K.lathe(g, o, [(0, 0), (r * .30, 0), (r * .34, .006), (r * .74, .010), (r * .80, 0), (r * .97, 0), (r, .008), (r, w - .008), (r * .97, w), (r * .80, w), (r * .74, w - .010), (r * .34, w - .006), (r * .30, w), (0, w)], slot, n, 2, ax); K.lathe(g, o, [(0, -.004), (.034, -.004), (.034, w + .004), (0, w + .005)], "chrom", 16, 1, ax)


# --- siłomierz -----------------------------------------------------------------------------------------------

def striker(g, P, h=4.55):
    """Wieża siłomierza: skrzynia z gumowym grzybem, tablica między żółtymi słupami, gwiazda z dzwonem. Przód +Z; tarczę i krążek dokłada dom."""
    S = boxer(g, P); S(-.46, .46, 0, .16, -.42, .56, "bl_czerwona", .03); S(-.40, .40, .155, .175, -.10, .50, "bl_czarna", .008)
    for s in (-1, 1):
        S(*sorted((s * .47, s * .30)), .0, .10, .52, .60, "zolty", .02)
    K.lathe(g, P(0, .17, .26), [(.13, 0), (.14, .015), (.10, .03), (.095, .06), (.150, .070), (.158, .095), (.13, .125), (.07, .140), (0, .143)], "guma", 34, 3)
    for i in range(8):
        a = TAU * i / 8; g.ball(*P(.13 * math.cos(a), .262, .26 + .13 * math.sin(a)), .010, .006, .010, "zloto", 8, 6)
    S(-.225, .225, .16, h - .10, -.33, -.25, "bl_czarna", .02)
    for s in (-1, 1):                                                      # słupy z żarówkami
        S(*sorted((s * .225, s * .30)), .14, h, -.35, -.20, "zolty", .022); S(*sorted((s * .235, s * .29)), .30, h - .12, -.205, -.193, "bl_czerwona", .005)
        for i in range(17):
            y = .42 + i * (h - .75) / 16; K.lathe(g, P(s * .2625, y, -.194), [(.020, 0), (.020, .008), (.017, .012)], "zloto", 12, 1, P(0, 0, 1) - P(0, 0, 0)); g.ball(*P(s * .2625, y, -.172), .017, .017, .019, "swiatlo", 10, 8)
        K.tube(g, [P(s * .28, .16, -.34), P(s * .34, .8, -.36), P(s * .29, 1.5, -.35)], .016, "stal", 9, 4)
    K.tube(g, [P(0, .30, -.215), P(0, h - .28, -.215)], .011, "chrom", 10, 2)                                              # szyna krążka
    q = [(.44 * r_ * math.cos(math.pi / 2 + math.pi * i / 6), .44 * r_ * math.sin(math.pi / 2 + math.pi * i / 6)) for i, r_ in ((i, 1 if i % 2 == 0 else .62) for i in range(12))]; c = h + .14
    for r_, z0, z1, sl in ((1.0, -.33, -.24, "bl_czerwona"), (.84, -.30, -.225, "zolty")):
        ring_ = [[P(a * r_ * k, c + b * r_ * k, z) for a, b in q] for k, z in ((.02, z0), (1, z0), (1.02, z0 + .02), (1.02, z1 - .02), (1, z1), (.02, z1 + .001))]; K.skin(g, ring_, sl, True, P(0, c, (z0 + z1) / 2))
    K.lathe(g, P(0, c - .105, -.135), [(.105, 0), (.108, .012), (.088, .05), (.070, .11), (.045, .145), (.015, .155), (.012, .17), (0, .172)], "zloto", 28, 4); g.ball(*P(0, c - .115, -.135), .022, .026, .022, "stal", 12, 8); K.tube(g, [P(0, c + .06, -.135), P(0, c + .10, -.15), P(0, c + .10, -.23)], .012, "stal", 9, 4)


def mallet(g):
    """Młot do siłomierza: koniec trzonka w (0, 0, 0), obuch w górze."""
    K.tube(g, [V(0, -.04, 0), V(0, .40, .004), V(0, .92, 0)], [.021, .017, .018], "drewno_jasne", 12, 4); K.tube(g, [V(0, -.03, 0), V(0, .16, .002)], .0225, "sk_bordo", 12, 4); mallet_head(g, V(0, .90, 0), V(1, 0, 0))


def mallet_head(g, o, ax):
    K.lathe(g, o - ax * .15, [(0, 0), (.070, .002), (.078, .012), (.082, .05), (.074, .07), (.074, .23), (.082, .25), (.078, .288), (.070, .298), (0, .30)], "drewno_mahon", 26, 3, ax)
    for t in (.052, .232):
        K.lathe(g, o + ax * (t - .15), [(.0835, 0), (.086, .004), (.086, .014), (.0835, .018)], "stal", 26, 1, ax)


def puck(g):
    """Krążek siłomierza: czerwona strzałka-bokser, środek na szynie (0, 0, 0), przód +Z."""
    K.lathe(g, V(0, 0, -.02), [(0, 0), (.060, 0), (.072, .010), (.072, .034), (.055, .046), (0, .050)], "bl_czerwona", 26, 3, (0, 0, 1)); K.lathe(g, V(0, 0, .024), [(.044, 0), (.042, .008), (0, .012)], "zolty", 20, 2, (0, 0, 1))
    for s in (-1, 1):
        g.soft_hexa([[[V(s * (.065 + .055 * a), (.030 * (1 - a) + .004) * (1 if b else -1), -.012 + c * .024) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@zolty", b=.004)


# --- bieżnia -------------------------------------------------------------------------------------------------

def treadmill(g, P, accent="zolty"):
    """Bieżnia TURBO bez hamulca: burty w pasy, konsola z wielkim guzikiem, uchwyt na kebab. Przód (konsola) +Z; pas rusza dance... treadmill.gd."""
    S = boxer(g, P); S(-.40, .40, 0, .075, -.88, .66, "bl_czarna", .02); K.tube(g, [P(-.30, .075, -.84), P(.30, .075, -.84)], .052, "guma", 18, 2); K.tube(g, [P(-.30, .075, .60), P(.30, .075, .60)], .052, "guma", 18, 2)
    for s in (-1, 1):
        S(*sorted((s * .295, s * .415)), .06, .150, -.86, .66, accent, .022)
        for i in range(9):                                                 # czarne pasy ostrzegawcze
            z = -.78 + i * .165; g.soft_hexa([[[P(s * (.300 + .110 * a), .1505 + .002 * b, z + .06 * c + .045 * a) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@bl_czarna", b=.001)
        S(*sorted((s * .31, s * .41)), 0, .16, -.92, -.84, "bl_czarna", .02)
        K.tube(g, [P(s * .355, .12, .58), P(s * .355, .60, .64), P(s * .345, 1.02, .70), P(s * .30, 1.12, .70)], [.040, .036, .032, .028], "bl_czarna", 16, 6)
        K.tube(g, [P(s * .355, .92, .67), P(s * .385, .93, .40), P(s * .385, .92, .08), P(s * .37, .80, .0), P(s * .36, .62, .04)], .022, "stal", 12, 6); K.tube(g, [P(s * .385, .93, .36), P(s * .385, .92, .12)], .031, "guma", 14, 3, lambda i: 1 + .05 * (i % 2))
    body(g, lambda a, b, c: P(c, .30 + b, .56 + a), [(-.10, -.06, .06, .28), (-.04, -.05, .13, .31), (.10, -.06, .13, .31), (.17, -.08, .07, .28)], "bl_czarna", 26, .5, 3); S(-.20, .20, .19, .22, .44, .47, accent, .01)                   # obudowa silnika
    T = lambda a, b, d: P(a, 1.10 + b * .92 + d * .36, .66 + b * .36 - d * .92)       # pochylony pulpit
    Q = boxer(g, T); Q(-.36, .36, -.05, .36, -.05, .03, "bl_czarna", .035); Q(-.24, .24, .10, .31, .024, .036, "czarny", .006); Q(-.33, .33, -.03, .06, .02, .042, accent, .012)
    K.lathe(g, T(0, .015, .040), [(.040, 0), (.042, .010), (.034, .022), (0, .026)], "bl_czerwona", 24, 3, T(0, 0, 1) - T(0, 0, 0))
    for i, c in enumerate(("bl_mieta", "bl_biala", "bl_biala", "bl_niebieska")):
        u = (-.27, -.17, .17, .27)[i]; K.lathe(g, T(u, .015, .040), [(.022, 0), (.022, .008), (.015, .013), (0, .014)], c, 16, 2, T(0, 0, 1) - T(0, 0, 0))
    K.lathe(g, T(.40, .10, .02), [(.044, -.10), (.048, .02), (.044, .02), (.040, -.09), (0, -.09)], "bl_czarna", 20, 2); body(g, lambda a, b, c: T(.40 + c, .15 + a, .02 + b), [(-.10, 0, .030, .030), (.0, 0, .036, .036), (.05, 0, .038, .038)], "papier", 16, .9, 2); g.ball(*T(.40, .205, .02), .036, .022, .036, "mieso", 14, 9); K.strand(g, T(.40, .21, .03), T(.2, 1, .4) - T(0, 0, 0), .07, .022, "tk_zielen", .6)


def nowhere_sign(g, P, h=2.0):
    S = boxer(g, P)
    for s in (-1, 1):
        K.tube(g, [P(s * .52, 0, 0), P(s * .52, h + .34, 0)], .020, "stal", 12, 2); K.lathe(g, P(s * .52, 0, 0), [(.10, 0), (.10, .012), (.03, .025), (0, .03)], "bl_czarna", 20, 2)
    S(-.62, .62, h - .32, h + .40, -.02, .02, "bl_czarna", .014)


# --- ring ----------------------------------------------------------------------------------------------------

def ring(g, x0, x1, z0, z1, y, h=.30):
    """Ring: mata na podeście, marszczona falbana, narożniki z poduch, obwisłe liny (przednią ktoś pożyczył na pranie i odłożył w kłębku)."""
    hexa(g, x0 + .06, x1 - .06, y, y + h - .03, z0 + .06, z1 - .06, "@bl_czarna", .01); hexa(g, x0 - .02, x1 + .02, y + h - .06, y + h, z0 - .02, z1 + .02, "@tk_krem", .022)
    c = ((x0 + x1) / 2, (z0 + z1) / 2)
    for (ax, az), (bx, bz) in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):                       # falbana
        L = math.hypot(bx - ax, bz - az); n = int(L / .045); d = V((bx - ax) / L, 0, (bz - az) / L); o = V(d[2], 0, -d[0]); o = o if np.dot(o, V(ax + bx, 0, az + bz) / 2 - V(c[0], 0, c[1])) > 0 else -o
        K.skin(g, [[V(ax, y + v, az) + d * (L * i / n) + o * (.012 + k * math.sin(i * 1.15)) for i in range(n + 1)] for v, k in ((h - .05, .002), (h * .5, .012), (.015, .020))], "bl_niebieska", False, V(c[0], y, c[1]))
    cs = [(x0 + .16, z0 + .16, "bl_czerwona"), (x1 - .16, z0 + .16, "bl_biala"), (x1 - .16, z1 - .16, "bl_niebieska"), (x0 + .16, z1 - .16, "bl_biala")]
    for x, z, sl in cs:
        K.lathe(g, V(x, y + h, z), [(.085, 0), (.085, .025), (.048, .05), (.046, 1.22), (.060, 1.235), (.064, 1.27), (.045, 1.30), (0, 1.31)], "bl_czarna", 22, 3); ix, iz = (1 if x < c[0] else -1), (1 if z < c[1] else -1); D = K.unit(V(ix, 0, iz)); U = V(D[2], 0, -D[0])
        for v in (.32, .66, 1.0):
            body(g, lambda a, b, c_, v=v: V(x, y + h + v, z) + V(0, a, 0) + D * (.095 + b) + U * c_, [(-.14, 0, .025, .045), (-.115, .004, .045, .075), (.115, .004, .045, .075), (.14, 0, .025, .045)], sl, 18, .55, 3)
            for s in (-1, 1):
                K.tube(g, [V(x, y + h + v, z) + D * .10 + U * s * .02, V(x, y + h + v, z) + D * .02], .010, "chrom", 7, 1)
    for i, v in enumerate((.32, .66, 1.0)):
        for a, b in ((1, 2), (2, 3), (3, 0)):
            A, B = V(cs[a][0], y + h + v, cs[a][1]), V(cs[b][0], y + h + v, cs[b][1]); K.tube(g, [A + (B - A) * t - V(0, .05 * math.sin(math.pi * t), 0) for t in (k / 8 for k in range(9))], .021, ("bl_czerwona", "bl_biala", "bl_niebieska")[i], 10, 2)
    r = random.Random(3); q = [V(x1 - .62 + (.17 + .03 * math.sin(i * 1.7)) * math.cos(i * .62), y + h + .022 + i * .0022, z0 + .55 + (.17 + .03 * math.cos(i * 1.3)) * math.sin(i * .62)) for i in range(34)]; K.tube(g, q + [V(x1 - .30, y + h + .03, z0 + .30), V(x1 - .10, y + h - .05, z0 - .03), V(x1 - .12, y + .12, z0 - .05)], .019, "bl_czerwona", 9, 2)
    hexa(g, x0 + .25, x1 - .25, y, y + h / 2, z0 - .34, z0 + .02, "@bl_czarna", .012)
    for i in range(7):
        hexa(g, x0 + .33 + i * .42, x0 + .63 + i * .42, y + h / 2 - .002, y + h / 2 + .004, z0 - .30, z0 - .08, "@guma", .002)
    X, Z = x0 + .52, z1 - .50                                             # stołek i wiaderko w narożniku
    for k in range(3):
        t = k * TAU / 3 + .4; K.tube(g, [V(X + .08 * math.cos(t), y + h + .36, Z + .08 * math.sin(t)), V(X + .15 * math.cos(t), y + h, Z + .15 * math.sin(t))], .014, "drewno_jasne", 9, 2)
    K.lathe(g, V(X, y + h + .35, Z), [(0, 0), (.14, 0), (.155, .012), (.155, .035), (.14, .048), (0, .05)], "drewno_mahon", 26, 2)
    o = V(X + .34, y + h, Z + .12); K.lathe(g, o, [(0, 0), (.080, 0), (.085, .01), (.108, .19), (.114, .195), (.108, .20), (.100, .19), (.082, .02), (0, .018)], "stal", 26, 2); K.lathe(g, o, [(0, .14), (.096, .142)], "woda", 22, 1); K.tube(g, [o + V(.108 * math.cos(t), .195 + .13 * math.sin(t), .03 * math.sin(t)) for t in (math.pi * k / 10 for k in range(11))], .005, "stal", 6, 1)
    towel(g, o + V(-.02, .205, 0), .11, "bl_biala", .5)


def towel(g, o, w, slot, yaw=0.0, drop=.13, l=.12):
    """Ręcznik przerzucony przez coś cienkiego w punkcie o."""
    P = frame(o, yaw * 57.3); n, m = 10, 14
    K.skin(g, [[P(-w + 2 * w * i / n, (lambda t: .012 - max(0, abs(t) - .25) * drop / .75 - .010 * math.sin(i * 1.4) * abs(t))(2 * j / m - 1), l * .5 * max(-.42, min(.42, (2 * j / m - 1))) * 2 + .006 * math.sin(i * 1.9 + j)) for i in range(n + 1)] for j in range(m + 1)], slot, False, P(0, -.3, 0))


def boss_base(g):
    """Podstawa manekina z ringu: czerwona kula z wodą (promień .40, na niej się kiwa), żółty pas, gumowy kołnierz, korek i łata z taśmy. Górę - Ważniaka - robi tools/furniture/boss_dummy.py."""
    R = .40; ball = lambda y: math.sqrt(R * R - (R - y) ** 2); prof = [(0, .002), (ball(.012), .012)] + [(ball(v), v) for v in (.04, .08, .13, .18, .23)] + [(.368, .262), (.350, .292), (.305, .318), (.245, .334), (.205, .345), (0, .346)]; o = V(0, 0, 0); K.lathe(g, o, [(.246, .33), (.240, .40), (.215, .43), (0, .435)], "bl_czarna", 40, 2)
    K.lathe(g, o, prof, "bl_czerwona", 48, 3); K.lathe(g, o, [(ball(.150) + .002, .150), (ball(.158) + .007, .158), (ball(.205) + .007, .205), (ball(.213) + .002, .213)], "zolty", 48, 2)
    ring_ = lambda r, y, n=40: [V(r * math.cos(TAU * k / n), y, r * math.sin(TAU * k / n)) for k in range(n + 2)]
    K.tube(g, ring_(.262, .334), .036, "guma", 14, 1, None, False); K.tube(g, ring_(.262, .371), .008, "bl_czarna", 8, 1, None, False)
    for k in range(16):                                                    # nity na pasie
        a = TAU * (k + .5) / 16; r = ball(.181) + .008; g.ball(r * math.cos(a), .181, r * math.sin(a), .010, .010, .010, "chrom", 10, 7)
    n = K.unit(V(.55, .12, .83)); c = V(0, .105, 0) + V(n[0], 0, n[2]) * ball(.105) / math.hypot(n[0], n[2]); K.lathe(g, c - n * .004, [(.034, 0), (.036, .010), (.028, .018), (.028, .030), (.022, .036), (0, .037)], "bl_czarna", 20, 2, K.unit(V(n[0], -.75, n[2])))
    for s in (-1, 1):                                                      # taśma na przecieku
        P = lambda u, w: (lambda y, a: V((ball(y) + .004) * math.sin(a), y, (ball(y) + .004) * math.cos(a)))(.090 + (s * u * .55 + w) * .75, -.55 + (u - s * w * .55) / .30); m = 10
        K.skin(g, [[P(-.075 + .15 * i / m, -.018 + .036 * j / 4) for i in range(m + 1)] for j in range(5)], "tasma_srebrna", False, V(0, .2, 0))


def speedball(g):
    """Gruszka bokserska, zawieszona w (0, 0, 0)."""
    K.lathe(g, V(0, -.03, 0), [(0, 0), (.020, 0), (.020, .03), (0, .03)], "chrom", 14, 1); K.lathe(g, V(0, -.36, 0), [(0, 0), (.045, .004), (.092, .05), (.105, .11), (.085, .20), (.045, .28), (.022, .325), (0, .33)], "sk_bordo", 28, 4)
    for i in range(6):
        a = TAU * i / 6; K.tube(g, [V((r + .001) * math.cos(a), -.36 + v, (r + .001) * math.sin(a)) for r, v in ((.045, .004), (.092, .05), (.105, .11), (.085, .20), (.045, .28))], .0035, "bl_biala", 5, 3)


def speed_stand(g, f):
    """Ścienny daszek pod gruszkę: okrągły klepkowy blat na wspornikach."""
    F.rb(f, -.20, .20, .10, .62, 0, .03, "@bl_czarna", .01); c = f.P(0, .50, .36); K.lathe(g, c, [(0, 0), (.27, 0), (.29, .010), (.29, .045), (.27, .055), (0, .055)], "drewno_jasne", 36, 2); K.lathe(g, c, [(.286, .008), (.294, .012), (.294, .043), (.286, .047)], "bl_czerwona", 36, 1)
    for s in (-1, 1):
        K.tube(g, [f.P(s * .15, .14, .03), f.P(s * .15, .42, .30), f.P(s * .13, .50, .38)], .018, "stal", 10, 4)
    K.lathe(g, c - V(0, .03, 0), [(0, 0), (.035, 0), (.045, .03), (0, .03)], "chrom", 18, 1)
    for s in (-1, 1):                                                      # rękawice na gwoździu
        P = lambda a, b, d, s=s: f.P(.30 + s * .055 + a, .30 + b, .07 + d); K.tube(g, [f.P(.30, .52, .02), P(0, .10, 0)], .004, "bl_biala", 5, 2); body(g, lambda a, b, c_: P(c_, -a, b), [(-.10, 0, .040, .040), (-.06, 0, .043, .044), (-.03, 0, .040, .040), (.04, .005, .060, .058), (.12, .01, .058, .054), (.165, .01, .030, .030)], "bl_czerwona", 18, .85, 3); g.ball(*P(s * .058, .0, .02), .022, .040, .026, "bl_czerwona", 12, 8)


# --- ścianka -------------------------------------------------------------------------------------------------

def holds(g, f, su, a0, a1, y0, y1, seed=4):
    """Chwyty: garby, klamki, rampy - a między nimi nos, ucho, stopa, sedes, banan i gumowa kaczka."""
    r = random.Random(seed); cols = ("bl_czerwona", "bl_niebieska", "zolty", "tk_zielen", "bl_roz", "tk_fiolet", "pomarancz"); odd = {5: "nos", 11: "ucho", 17: "stopa", 23: "sedes", 29: "banan", 33: "kaczka", 39: "nos"}; n = 42
    for i in range(n):
        a, v = a0 + .16 + (a1 - a0 - .32) * ((i * .618) % 1), y0 + .15 + (y1 - y0 - .30) * (i + .5) / n; c = cols[r.randrange(7)]; t = r.uniform(-.5, .5); k = r.uniform(.85, 1.2)
        P = lambda p, q, d, a=a, v=v, t=t, k=k: f.P(a * su + (p * math.cos(t) - q * math.sin(t)) * k, v + (p * math.sin(t) + q * math.cos(t)) * k, .036 + d * k)
        kind = odd.get(i, ("garb", "klamka", "rampa")[i % 3])
        if kind == "garb":                                                 # ziemniak z wgłębieniem
            m = 18; h = [r.uniform(-.10, .10) for _ in range(3)]; w = lambda s, h=h: 1 + h[0] * math.cos(2 * s) + h[1] * math.sin(3 * s) + h[2] * math.cos(s); K.skin(g, [[P(q * w(s) * math.cos(s), q * .78 * w(s) * math.sin(s), d - (.020 if q < .05 else 0)) for s in (TAU * j / m for j in range(m))] for q, d in ((.075, 0), (.086, .015), (.082, .045), (.060, .070), (.035, .068), (.012, .060))], c, True, P(0, 0, -.02), True)
        elif kind == "klamka":
            K.tube(g, [P(-.095, 0, .0), P(-.085, .005, .045), P(-.03, .02, .070), P(.03, .02, .070), P(.085, .005, .045), P(.095, 0, .0)], [.036, .034, .027, .027, .034, .036], c, 14, 5)
        elif kind == "rampa":
            body(g, lambda p, q, w, P=P: P(w, p, q), [(-.085, 0, .012, .085), (-.05, .01, .050, .110), (.02, .012, .062, .105), (.07, .006, .030, .075), (.085, 0, .010, .050)], c, 18, .8, 3)
        elif kind == "nos":
            body(g, lambda p, q, w, P=P: P(w, p, q), [(-.09, 0, .02, .05), (-.07, .02, .075, .075), (-.02, .02, .070, .055), (.06, .01, .035, .032), (.12, 0, .012, .022)], "skora_twarz", 18, .9, 4)
            for s in (-1, 1):
                g.ball(*P(s * .058, -.055, .045), .030, .030, .034, "skora_twarz", 12, 8); g.ball(*P(s * .030, -.088, .062), .012, .010, .014, "sk_bordo", 8, 6)
        elif kind == "ucho":
            K.tube(g, [P(-.02, -.10, .03), P(.035, -.07, .045), P(.055, .02, .05), (P(.02, .085, .05)), P(-.04, .07, .04), P(-.045, .0, .03)], [.026, .020, .018, .020, .018, .010], "skora_twarz", 12, 6); body(g, lambda p, q, w, P=P: P(w, p, q), [(-.10, 0, .02, .02), (-.05, 0, .03, .045), (.05, 0, .03, .05), (.08, 0, .012, .02)], "skora_twarz", 14, .9, 3)
        elif kind == "stopa":
            body(g, lambda p, q, w, P=P: P(w, p, q), [(-.13, 0, .02, .03), (-.11, .01, .045, .042), (-.02, .01, .040, .040), (.07, .008, .035, .060), (.10, 0, .02, .045)], "skora_twarz", 18, .85, 4); [g.ball(*P(-.048 + j * .024, .115 - .012 * j, .02), .017 - .002 * j, .022 - .002 * j, .018, "skora_twarz", 10, 7) for j in range(5)]
        elif kind == "sedes":
            K.tube(g, [P(.088 * math.cos(s), .115 * math.sin(s), .022) for s in (TAU * j / 24 for j in range(26))], .024, "bl_biala", 12, 1, None, False); [K.tube(g, [P(s * .035, .13, .0), P(s * .035, .135, .03)], .012, "chrom", 8, 1) for s in (-1, 1)]
        elif kind == "banan":
            K.tube(g, [P(-.12, .03, .01), P(-.07, -.02, .045), P(.0, -.035, .055), P(.07, -.015, .045), P(.115, .04, .015)], [.012, .026, .030, .026, .009], "zolty", 7, 6); g.ball(*P(.118, .045, .013), .010, .010, .010, "tk_braz", 8, 6)
        else:
            duck(g, lambda p, q, d, P=P: P(p, q - .05, d + .04), 1.05)


def duck(g, P, k=1.0):
    """Gumowa kaczka: P(x, y, z), dziób +Z, środek na dnie."""
    B = lambda p, a, b, c, sl, n=16: K.skin(g, [[P(*(k * V(p[0] + a * math.sin(u) * math.cos(t), p[1] + b * math.cos(u), p[2] + c * math.sin(u) * math.sin(t)))) for t in (TAU * j / n for j in range(n))] for u in (math.pi * i / 9 for i in range(10))], sl, True, P(*(k * V(*p))))
    B((0, .036, 0), .044, .036, .058, "zolty"); B((0, .092, .030), .031, .031, .031, "zolty"); B((0, .052, -.052), .018, .020, .020, "zolty", 10); B((0, .086, .064), .016, .006, .015, "pomarancz", 10)
    for s in (-1, 1):
        B((s * .015, .102, .055), .0055, .0065, .004, "czarny", 8); B((s * .042, .044, -.006), .010, .020, .032, "zolty", 10)


# --- szatnia -------------------------------------------------------------------------------------------------

LOCK = ("bl_czerwona", "tk_zielen", "zolty", "bl_niebieska")


def locker_door(g, P, w, h, slot, seed=0):
    """Drzwiczki szafki: tłoczenie, żaluzja, numerek, zamek, wgniecenie; P(u, v, d), lewy dolny róg w 0."""
    S = boxer(g, P); r = random.Random(seed); S(.004, w - .004, .004, h - .004, -.012, .014, slot, .010); S(.045, w - .045, .06, h - .24, .012, .020, slot, .008)
    for i in range(4):
        S(.085, w - .085, h - .16 + i * .030, h - .147 + i * .030, .012, .017, "czarny", .003)
    S(w * .5 - .036, w * .5 + .036, h - .225, h - .185, .013, .020, "zloto", .005); K.lathe(g, P(w - .050, h * .48, .012), [(.020, 0), (.020, .008), (.013, .014), (0, .015)], "chrom", 14, 1, P(0, 0, 1) - P(0, 0, 0))
    if r.random() < .5:                                                    # kłódka
        K.tube(g, [P(w - .062, h * .48 - .01, .022), P(w - .062, h * .48 + .016, .024), P(w - .038, h * .48 + .016, .024), P(w - .038, h * .48 - .01, .022)], .0045, "chrom", 7, 3); S(w - .072, w - .028, h * .48 - .048, h * .48 - .008, .014, .034, r.choice(("zloto", "bl_czarna", "bl_roz")), .007)


def lockers(g, P, cols, rows, w=.46, h=.93, d=.46, foot=.08, skip=(), seed=1, top=True, bare=()):
    """Szafki: korpus, cokół, drzwiczki; `skip` = numery otwartych na oścież (z pizzą, butami i wstydem)."""
    S = boxer(g, P); W = cols * w; H = foot + rows * h; S(.01, W - .01, 0, foot, -d + .03, -.04, "bl_czarna", .006)
    for i in range(cols + 1):
        S(max(0, i * w - .010), min(W, i * w + .010), foot, H, -d, -.012, "stal", .003)
    for j in range(rows + 1):
        S(0, W, foot + j * h - .010, foot + j * h + .010, -d, -.012, "stal", .003)
    S(0, W, foot, H, -d, -d + .012, "bl_czarna", .002)
    if top:
        S(-.02, W + .02, H - .005, H + .03, -d - .0, .02, "bl_czarna", .010)
    for i in range(cols):
        for j in range(rows):
            n = j * cols + i; Q = lambda u, v, q, i=i, j=j: P(i * w + u, foot + j * h + v, q); c = LOCK[(i + j + seed) % 4]
            if n in skip:
                a = math.radians(118 if n % 2 else 96); locker_door(g, lambda u, v, q, Q=Q, a=a: Q(w - .012 - (w - u) * math.cos(a) + q * math.sin(a), v, (w - u) * math.sin(a) + q * math.cos(a)), w, h, c, n + seed); locker_junk(g, Q, w, h, d, n)
            elif n in bare:                                                # tu wejdzie ruszające się drzwiczki (zab_szafka)
                hexa_at = boxer(g, Q); hexa_at(.012, w - .012, .012, h - .012, -.06, -.05, "czarny", .002)
            else:
                locker_door(g, Q, w, h, c, n + seed)


def rattle_door(g):
    """Drzwiczki szafki, w której ktoś siedzi: środek w (0, 0, 0), przód +Z."""
    locker_door(g, lambda u, v, q: V(u - .23, v - .465, q), .46, .93, "bl_niebieska", 1)
    for a in (-.6, .55):
        g.soft_hexa([[[V(-.225 + .45 * i, -.02 + a * .32 + (i - .5) * a * .30 + .045 * j, .0165 + .003 * k) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)], "@tasma", b=.001)


def locker_junk(g, Q, w, h, d, n):
    S = boxer(g, Q)
    if n % 2:                                                              # pizza "na masę"
        S(.05, w - .05, .56, .575, -d + .02, -.03, "stal", .003); [S(.07 + .008 * i, w - .07 + .004 * i, .58 + i * .046, .622 + i * .046, -d + .05, -.05 + .010 * (i % 2), "karton", .006) for i in range(3)]
        for s in (0, 1):
            body(g, lambda a, b, c, s=s: Q(.14 + s * .16 + c, .045 + b, -.24 + a), [(-.13, .02, .040, .036), (-.05, .02, .048, .042), (.06, .0, .032, .046), (.13, -.012, .022, .034)], ("bl_biala", "bl_biala")[s], 16, .7, 3); S(.105 + s * .16, .185 + s * .16, 0, .020, -.38, -.10, "bl_czerwona", .008)
    else:                                                                  # hantel, zdjęcie mamy, ręcznik
        K.lathe(g, Q(.10, .08, -.20), [(0, 0), (.07, 0), (.075, .01), (.075, .08), (.07, .09), (.018, .092), (.018, .168), (.07, .17), (.075, .18), (.075, .25), (.07, .26), (0, .26)], "guma", 22, 1, Q(1, 0, 0) - Q(0, 0, 0)); K.tube(g, [Q(.06, h - .10, -.20), Q(w - .06, h - .10, -.20)], .010, "chrom", 8, 1)
        n_, m = 8, 10; K.skin(g, [[Q(.10 + .22 * i / n_, h - .09 - abs(2 * k / m - 1) * .42 + .012 * math.sin(i * 1.7), -.20 + .035 * (1 if k > m / 2 else -1) * min(1, abs(2 * k / m - 1) * 3) + .008 * math.sin(i * 2.1)) for i in range(n_ + 1)] for k in range(m + 1)], "tk_roz", False, Q(.2, 0, -.2))


def bench(g, x0, x1, z, y, h=.45):
    for i in range(3):
        hexa(g, x0, x1, y + h - .045, y + h, z - .175 + i * .12, z - .065 + i * .12, "@drewno_jasne", .012)
    for x in (x0 + .22, x1 - .22):
        K.tube(g, [V(x, y, z - .15), V(x, y + h - .06, z - .12), V(x, y + h - .06, z + .12), V(x, y, z + .15)], .019, "bl_czarna", 12, 3); [K.lathe(g, V(x, y, z + s * .15), [(.030, 0), (.030, .010), (.020, .020)], "guma", 14, 1) for s in (-1, 1)]


def towel_cart(g, x, z, y):
    """Wózek na ręczniki: brezentowy worek w rurkowej ramie, góra prania."""
    w, d, h = .34, .26, .78
    for a in (-1, 1):
        for b in (-1, 1):
            K.tube(g, [V(x + a * w, y + .09, z + b * d), V(x + a * w, y + h, z + b * d)], .014, "stal", 10, 1); K.lathe(g, V(x + a * w - .014, y + .045, z + b * d), [(0, 0), (.045, 0), (.045, .028), (0, .028)], "guma", 18, 1, (1, 0, 0)); K.tube(g, [V(x + a * w, y + .10, z + b * d), V(x + a * w, y + .05, z + b * d)], .012, "chrom", 7, 1)
    K.tube(g, [V(x + a * w, y + h, z + b * d) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], .016, "stal", 10, 1, None, False)
    n = 40; se = lambda t: math.copysign(abs(t) ** .35, t); K.skin(g, [[V(x + (w - .012) * k * se(math.cos(t)), y + v + (.018 * math.sin(t * 5) if v > .7 else 0), z + (d - .012) * k * se(math.sin(t)) + .010 * math.sin(t * 9) * k) for t in (TAU * j / n for j in range(n))] for k, v in ((1.03, h + .012), (1.0, h - .10), (.99, .45), (.94, .24), (.80, .18), (.02, .17))], "tk_krem", True, V(x, y + .5, z))
    r = random.Random(7)
    for i in range(15):                                                    # zwinięte i rozmemłane
        a, b = r.uniform(-.22, .22), r.uniform(-.15, .15); o = V(x + a, y + h - .03 + .16 * (1 - (a / .28) ** 2) * (1 - (b / .22) ** 2) + r.uniform(-.02, .03), z + b); t = r.uniform(0, 6.28); D = V(math.cos(t), r.uniform(-.25, .25), math.sin(t)); K.tube(g, [o - D * .11, o - D * .04 + V(0, .018, 0), o + D * .05 + V(0, .012, 0), o + D * .12 - V(0, .02, 0)], [.030, .048, .046, .028], r.choice(("bl_biala", "bl_biala", "bl_mieta", "tk_roz", "tk_musztarda")), 12, 4, lambda k: 1 + .10 * math.sin(k * 1.9))
    towel(g, V(x + .05, y + h + .012, z - d), .13, "bl_mieta", 0, .34, .06); g.boxes.append(("Wozek", x - w - .03, x + w + .03, y, y + .92, z - d - .03, z + d + .03))


def vendo(g, P):
    """GAINZ-O-MAT: przeszklona szafa z jajkami, batonami i jedną szyją; panel z prawej (naklejka z domu). Przód +Z, środek na podłodze."""
    S = boxer(g, P); w, h, d = .47, 1.86, .36; S(-w, w, .06, h, -d, d - .06, "bl_niebieska", .035); S(-w + .04, w - .04, 0, .07, -d + .04, d - .08, "bl_czarna", .01); S(-w - .01, w + .01, h - .06, h + .05, -d - .005, d - .02, "bl_czerwona", .025)
    S(-w + .05, .16, .52, h - .10, d - .075, d - .055, "czarny", .004)
    for a, b, c, e in ((-w + .03, .18, .49, .53), (-w + .03, .18, h - .115, h - .075), (-w + .03, -w + .065, .49, h - .08), (.145, .18, .49, h - .08)):
        S(a, b, c, e, d - .07, d - .015, "chrom", .010)
    S(.20, w - .03, .50, h - .09, d - .07, d - .035, "bl_czarna", .012); S(-w + .07, .14, .16, .40, d - .065, d - .040, "bl_czarna", .014); S(-w + .10, .11, .19, .36, d - .042, d - .032, "chrom", .008); r = random.Random(9)
    for j in range(4):
        v = .56 + j * .295; S(-w + .06, .15, v - .016, v, d - .078, d - .030, "chrom", .003)
        for i in range(4):
            x = -.35 + i * .135; o = P(x, v, d - .052)
            if j == 0:
                g.ball(*P(x, v + .052, d - .046), .040, .052, .020, ("bl_biala", "bl_biala", "tk_pudr", "bl_mieta")[i], 14, 10)
            elif j == 1:
                S(x - .042, x + .042, v + .004, v + .17, d - .066, d - .036, ("bl_czerwona", "zolty", "pomarancz", "bl_czerwona")[i], .012); S(x - .030, x + .030, v + .08, v + .12, d - .037, d - .033, "bl_biala", .002)
            elif j == 2:
                K.lathe(g, P(x, v, d - .046), [(0, 0), (.032, 0), (.036, .01), (.036, .11), (.020, .14), (.018, .17), (0, .171)], ("bl_blekit", "bl_mieta", "bl_blekit", "bl_roz")[i], 14, 2)
            elif i in (1, 2):
                body(g, lambda a, b, c, x=x, v=v: P(x + c, v + .09 + a, d - .040 + b), [(-.088, 0, .018, .060), (-.05, 0, .022, .050), (.03, 0, .020, .034), (.075, 0, .016, .038)], "skora_twarz", 14, .8, 3)
    K.lathe(g, P(.32, .60, d - .036), [(.030, 0), (.030, .008), (.012, .014), (.012, .030), (0, .032)], "zloto", 16, 1, P(0, 0, 1) - P(0, 0, 0))


# --- mokra część ---------------------------------------------------------------------------------------------

def sauna(g, X0, x1, z0, Z1, y, h=1.74):
    """Budka z bali: drzwi z szybą, ława, piec z kamieniami, daszek; szyby i lokator są osobno."""
    n = 11; q = (h - .06) / n; dx = (X0 + .30, X0 + .98)                    # drzwi
    wx = (X0 + 1.10, x1 - .16)
    def log(a, b, v):
        K.tube(g, [V(*a) + V(0, v, 0), (V(*a) + V(*b)) / 2 + V(0, v, 0), V(*b) + V(0, v, 0)], q * .53, "drewno_jasne", 12, 2, lambda i: 1 + .03 * math.sin(i * 2.3 + v * 9))
    for i in range(n):
        v = y + .04 + q * (i + .5); lo = i * q + .04; hi = lo + q
        log((X0 + .02, 0, z0), (dx[0], 0, z0), v)
        if .62 < (lo + hi) / 2 < 1.42:
            log((dx[1], 0, z0), (wx[0], 0, z0), v); log((wx[1], 0, z0), (x1 + .08, 0, z0), v)
        else:
            log((dx[1], 0, z0), (x1 + .08, 0, z0), v)
        log((x1, 0, z0 - .08), (x1, 0, Z1 - .01), v + q * .3 if i < n - 1 else v)
    for a, b in ((dx[0] - .02, dx[0] + .05), (dx[1] - .05, dx[1] + .02)):
        hexa(g, a, b, y, y + h - .06, z0 - .07, z0 + .05, "@drewno_mahon", .010)
    hexa(g, dx[0], dx[1], y + h - .13, y + h - .05, z0 - .07, z0 + .05, "@drewno_mahon", .010); hexa(g, dx[0] + .05, dx[1] - .05, y + .02, y + .42, z0 - .025, z0 + .025, "@drewno_mahon", .010)
    for a, b, c, d in ((wx[0] - .03, wx[1] + .03, .60, .66), (wx[0] - .03, wx[1] + .03, 1.40, 1.46), (wx[0] - .03, wx[0] + .03, .60, 1.46), (wx[1] - .03, wx[1] + .03, .60, 1.46)):
        hexa(g, a, b, y + c, y + d, z0 - .06, z0 + .05, "@drewno_mahon", .008)
    K.tube(g, [V(dx[1] - .10, y + .86, z0 - .03), V(dx[1] - .10, y + .88, z0 - .09), V(dx[1] - .10, y + 1.12, z0 - .09), V(dx[1] - .10, y + 1.14, z0 - .03)], .017, "drewno_ciemne", 10, 4)
    for i in range(9):                                                     # daszek z desek
        a = X0 + (x1 + .14 - X0) * i / 9; hexa(g, a + .003, a + (x1 + .14 - X0) / 9 - .003, y + h - .03, y + h + .02, z0 - .14, Z1 - .005, "@drewno_jasne", .008)
    hexa(g, X0 + .01, x1 - .05, y, y + .02, z0 + .05, Z1 - .01, "@drewno_ciemne", .004); hexa(g, X0 + .02, x1 - .05, y + .02, y + h - .05, Z1 - .02, Z1 - .004, "@drewno_mahon", .004)
    for i in range(3):
        hexa(g, X0 + .02, x1 - .06, y + .43, y + .47, Z1 - .66 + i * .215, Z1 - .46 + i * .215, "@drewno_jasne", .010)
    for i in range(6):
        hexa(g, X0 + .02 + i * (x1 - X0 - .08) / 6 + .006, X0 + .02 + (i + 1) * (x1 - X0 - .08) / 6 - .006, y + .02, y + .43, Z1 - .67, Z1 - .645, "@drewno_jasne", .005)
    px, pz = x1 - .33, z0 + .38; hexa(g, px - .20, px + .20, y + .04, y + .50, pz - .17, pz + .17, "@bl_czarna", .02); r = random.Random(2)
    for i in range(26):
        g.ball(px + r.uniform(-.16, .16), y + .52 + r.uniform(0, .10), pz + r.uniform(-.13, .13), r.uniform(.04, .06), r.uniform(.03, .045), r.uniform(.04, .055), "neon" if i % 6 == 0 else "kamien", 10, 7)
    o = V(X0 + .22, y + .02, z0 + .42); K.lathe(g, o, [(0, 0), (.10, 0), (.12, .20), (.108, .20), (.09, .02), (0, .02)], "drewno_jasne", 22, 2); K.tube(g, [o + V(.02, .10, 0), o + V(.16, .40, .05)], .011, "drewno_mahon", 9, 2)
    f = Facade(g, V(x1 + .055, y + 1.10, z0 + .55), V(1, 0, 0), 1, 0, 1, "@bl_biala"); K.lathe(g, f.P(0, 0, 0), [(0, 0), (.10, 0), (.105, .012), (.095, .022), (0, .023)], "zloto", 28, 2, f.n); K.lathe(g, f.P(0, 0, .024), [(.085, 0), (0, .001)], "bl_biala", 26, 1, f.n); F.rb(f, .0, .062, -.004, .006, .025, .029, "@bl_czerwona", .001)
    return dx, wx


def ice_bath(g, x, z, y):
    """Balia z lodem: klepki, obręcze, kostki, kaczka i czyjeś kąpielówki na brzegu."""
    n = 28
    K.skin(g, [[V(x + (r * (1 + (.012 if j % 2 else 0))) * math.cos(TAU * j / n), y + v, z + r * (1 + (.012 if j % 2 else 0)) * math.sin(TAU * j / n)) for j in range(n)] for r, v in ((.02, 0), (.42, 0), (.445, .02), (.485, .35), (.50, .66), (.495, .68), (.455, .68), (.45, .64), (.43, .52))], "drewno_jasne", True, V(x, y + .3, z))
    for v, r in ((.10, .463), (.55, .505)):
        K.tube(g, [V(x + r * math.cos(TAU * j / 36), y + v, z + r * math.sin(TAU * j / 36)) for j in range(38)], .014, "stal", 8, 1, None, False)
    K.lathe(g, V(x, y + .585, z), [(.452, 0), (.2, .006), (0, .002)], "bl_blekit", 32, 1); r = random.Random(5)
    for i in range(24):
        a, q, s = r.uniform(0, TAU), .40 * math.sqrt(r.random()), r.uniform(.035, .055); P = frame((x + q * math.cos(a), y + .60, z + q * math.sin(a)), r.uniform(0, 90), 1, r.uniform(-20, 20)); g.soft_hexa([[[P(i_ * s, j_ * s, k_ * s) for k_ in (-1, 1)] for j_ in (-1, 1)] for i_ in (-1, 1)], "@bl_biala" if i % 3 else "@bl_blekit", b=.012)
    Q = frame((x - .06, y + .60, z - .16), 200, 1.35); duck(g, Q)
    f = frame((x + .30, y + .69, z - .375), 38); K.skin(g, [[f(-.13 + .26 * i / 10, .010 - (abs(2 * j / 12 - 1) ** 1.6) * (.20 if j < 6 else .06), (2 * j / 12 - 1) * -.055 + .008 * math.sin(i * 1.6)) for i in range(11)] for j in range(13)], "bl_czerwona", False, f(0, -.3, 0))
    hexa(g, x - .62, x - .30, y, y + .20, z - .62, z - .36, "@drewno_mahon", .012); g.boxes += [("Balia", x - .40, x + .40, y, y + .68, z - .40, z + .40), ("Balia", x - .62, x - .30, y, y + .20, z - .62, z - .36)]


def sinks(g, f, w=1.10):
    """Blat z dwiema umywalkami, kranami, dozownikiem i pianką do golenia. Środek dołu blatu w f.o."""
    F.rb(f, -w, w, .72, .80, 0, .50, "@bl_czarna", .014); F.rb(f, -w, w, .80, .90, 0, .022, "@bl_biala", .005)
    for s in (-1, 1):
        c = f.P(s * .50, .80, .26); K.lathe(g, c, [(0, .012), (.10, .014), (.165, .05), (.180, .095), (.200, .100), (.205, .085), (.185, .02), (.15, 0), (0, 0)], "bl_biala", 34, 3); K.lathe(g, c, [(.022, .0135), (0, .0145)], "chrom", 14, 1); o = f.P(s * .50, .80, .055); K.tube(g, [o, o + V(0, .20, 0), o + V(0, .26, 0) + f.n * .05, o + V(0, .235, 0) + f.n * .13], [.018, .015, .014, .012], "chrom", 12, 5)
        for t in (-1, 1):
            K.lathe(g, f.P(s * .50 + t * .085, .80, .055), [(.018, 0), (.014, .04), (.026, .046), (.026, .058), (0, .062)], "chrom", 14, 2)
        K.tube(g, [f.P(s * .50, .72, .22), f.P(s * .50, .56, .22), f.P(s * .50, .50, .16), f.P(s * .50, .52, .02)], .022, "chrom", 12, 5)
        K.tube(g, [f.P(s * (w - .10), .72, .06), f.P(s * (w - .10), .40, .03), f.P(s * (w - .10), .72, .44)], .014, "stal", 9, 1)
    K.lathe(g, f.P(0, .80, .16), [(0, 0), (.035, 0), (.038, .01), (.036, .12), (.014, .14), (.012, .165), (0, .167)], "bl_roz", 18, 2); K.tube(g, [f.P(0, .965, .16), f.P(0, .985, .16), f.P(0, .982, .21)], .006, "bl_biala", 7, 3); K.lathe(g, f.P(.16, .80, .14), [(0, 0), (.026, 0), (.026, .13), (.020, .15), (.012, .152), (.012, .175), (0, .176)], "bl_czerwona", 16, 1)


def mirror(g, f, u0, u1, v0, v1, bulbs=6, t=.045, slot="bl_czarna"):
    """Rama lustra z żarówkami (taflę kładzie dom)."""
    for a, b, c, d in ((u0 - t, u1 + t, v1, v1 + t), (u0 - t, u1 + t, v0 - t, v0), (u0 - t, u0, v0 - t, v1 + t), (u1, u1 + t, v0 - t, v1 + t)):
        F.rb(f, a, b, c, d, 0, .045, "@" + slot, .010)
    for i in range(bulbs):
        u = u0 + (u1 - u0) * (i + .5) / bulbs; g.ball(*f.P(u, v1 + t / 2, .058), .018, .018, .018, "swiatlo", 12, 8)


def glare(g, f, u0, u1, v0, v1, d, k=1.0):
    """Rysunkowy blask na lustrze: dwa skośne pasy od krawędzi do krawędzi."""
    w, h = u1 - u0, v1 - v0; sh = min(.45 * w, h * .4)
    for a, b in ((.14 * k, .10), (.14 * k + .15, .035)):
        g.poly([f.P(u0 + w * a, v0 + .02, d), f.P(u0 + w * (a + b), v0 + .02, d), f.P(u0 + w * (a + b) + sh, v1 - .02, d), f.P(u0 + w * a + sh, v1 - .02, d)], "@bl_blekit", f.n)


# --- hala i antresola ----------------------------------------------------------------------------------------

def bar(g, x0, x1, z0, z1, y, h=1.05):
    """GAINZ BAR: kontuar z desek na talerzach od sztang, jajka w koszu, blender z zielonym, szejkery, pączki pod kloszem i tablet."""
    hexa(g, x0 + .06, x1 - .06, y + .05, y + h - .05, z0 + .05, z1 - .04, "@bl_czarna", .012); hexa(g, x0 - .06, x1 + .06, y + h - .055, y + h, z0 - .07, z1 + .05, "@drewno_jasne", .022); f = Facade(g, V((x0 + x1) / 2, y, z0 + .05), V(0, 0, -1), 1, 0, 1, "@bl_czarna"); W = (x1 - x0) / 2; n = 16
    for i in range(n):
        u = -W + .04 + (2 * W - .08) * i / n; F.rb(f, u + .004, u + (2 * W - .08) / n - .004, .09, .97, 0, .030 + .006 * (i % 3 == 0), "@drewno_mahon" if i % 5 == 2 else "@drewno_jasne", .010)
    F.rb(f, -W, W, 0, .09, -.02, .02, "@bl_czarna", .008); K.tube(g, [f.P(-W - .02, .20, .10), f.P(W + .02, .20, .10)], .022, "chrom", 14, 6)
    for s, sl in ((-1, "bl_czerwona"), (1, "bl_niebieska")):
        plate(g, f.P(s * (W + .015), .20, .10) - f.u * s * .02, f.u * s, .17, .05, sl, 30); K.tube(g, [f.P(s * (W - .30), .20, .10), f.P(s * (W - .30), .20, .0)], .014, "chrom", 9, 1)
        plate(g, f.P(s * (W - .28), .56, .036), f.n, .24, .055, ("bl_czerwona", "bl_niebieska")[s > 0], 36)
    T = y + h; o = V(x0 + .28, T, z0 + .20); K.lathe(g, o, [(0, 0), (.15, 0), (.16, .012), (.145, .02), (0, .016)], "bl_biala", 30, 2)
    for i, sl in enumerate(("bl_roz", "czekolada", "bl_mieta")):
        t = i * 2.1; q = o + V(.066 * math.cos(t), .040, .066 * math.sin(t)); R = lambda k, v: [q + V(.036 * math.cos(u) * k, v, .036 * math.sin(u) * k) for u in (TAU * j / 18 for j in range(20))]; K.tube(g, R(1, 0), .022, "drewno_jasne", 12, 1, None, False); K.tube(g, R(1, .0055), .0195, sl, 12, 1, None, False)
    P = frame((x0 + .82, T, z0 + .27), 0); S = boxer(g, P)                      # kosz jajek
    K.lathe(g, P(0, 0, 0), [(0, 0), (.11, 0), (.15, .07), (.158, .10), (.146, .10), (.10, .02), (0, .02)], "juta", 28, 2); r = random.Random(3)
    for i in range(13):
        a, q = i * 2.4, .030 * math.sqrt(i) ; g.ball(*P(q * math.cos(a), .105 - .012 * i * .4 + .025, q * math.sin(a)), .028, .036, .028, ("bl_biala", "tk_pudr", "bl_biala", "bl_mieta")[i % 4 if i % 7 else 3], 14, 10)
    c = V(x0 + 1.22, T, z0 + .28); K.lathe(g, c, [(0, 0), (.085, 0), (.092, .012), (.080, .09), (.062, .12), (0, .12)], "bl_czerwona", 28, 3); K.lathe(g, c + V(0, .12, 0), [(.050, 0), (.055, .01), (.078, .20), (.080, .23), (.076, .23), (.050, .02), (0, .015)], "sloik", 28, 2); K.lathe(g, c + V(0, .12, 0), [(0, .017), (.049, .02), (.068, .15), (0, .158)], "bl_mieta", 24, 2); K.lathe(g, c + V(0, .35, 0), [(.082, 0), (.082, .018), (.05, .03), (.02, .034), (.02, .055), (0, .057)], "bl_czarna", 24, 2); K.lathe(g, c + f.n * .085 + V(0, .045, 0), [(.022, 0), (.020, .012), (0, .014)], "bl_biala", 16, 2, f.n)
    for i, sl in enumerate(("bl_niebieska", "zolty", "bl_czarna")):               # szejkery
        q = V(x0 + 1.46 + i * .115, T, z0 + .36 - (i % 2) * .07); K.lathe(g, q, [(0, 0), (.034, 0), (.037, .008), (.045, .15), (.045, .152)], sl, 20, 2); K.lathe(g, q + V(0, .15, 0), [(.048, 0), (.048, .025), (.030, .035), (0, .036)], "bl_biala" if i != 2 else "bl_czerwona", 20, 1); K.lathe(g, q + V(.018, .183, 0), [(.013, 0), (.011, .022), (0, .024)], "bl_czarna", 12, 1); K.tube(g, [q + V(-.02, .186, 0), q + V(-.035, .22, 0), q + V(.0, .232, 0)], .005, "bl_czarna", 6, 3)
    Q = frame((x1 - .14, T, z0 + .30), 180, 1, 0); S = boxer(g, Q); S(-.09, .09, 0, .02, -.08, .08, "bl_czarna", .006); g.soft_hexa([[[Q(a * .14, .03 + b * .20, .05 - b * .09 + c * .014) for c in (0, 1)] for b in (0, 1)] for a in (-1, 1)], "@bl_czarna", b=.006)


def stool(g, x, z, y):
    """Hoker na gryfie: talerz jako stopa, czerwona poducha."""
    plate(g, V(x, y, z), (0, 1, 0), .19, .045, "guma", 32); K.lathe(g, V(x, y + .04, z), [(.026, 0), (.022, .02), (.022, .58), (.05, .62), (0, .625)], "chrom", 18, 2); K.lathe(g, V(x, y + .64, z), [(0, 0), (.15, 0), (.172, .02), (.178, .05), (.160, .085), (.08, .100), (0, .102)], "bl_czerwona", 32, 3); K.lathe(g, V(x, y + .655, z), [(.176, 0), (.181, .006), (.176, .014)], "chrom", 32, 1)
    K.tube(g, [V(x + .135 * math.cos(t), y + .27, z + .135 * math.sin(t)) for t in (TAU * k / 24 for k in range(26))], .010, "chrom", 8, 1, None, False); [K.tube(g, [V(x, y + .27, z), V(x + .135 * math.cos(t), y + .27, z + .135 * math.sin(t))], .007, "chrom", 6, 1) for t in (0, 2.1, 4.2)]; g.boxes.append(("Hoker", x - .15, x + .15, y, y + .74, z - .15, z + .15))


def tire(g, x, z, y, yaw=0.0):
    """Opona od traktora oparta o ścianę, z kocykiem i kettlem w środku, bo trening to stan umysłu."""
    B = frame((x, y, z), yaw); ct, st = math.cos(.21), math.sin(.21); P = lambda a, b, d: B(a, b * ct + d * st + .03, d * ct - b * st); R, w = .46, .13
    prof = [(R * .56, -w * .8), (R * .62, -w), (R * .90, -w), (R * .985, -w * .8), (R, -w * .3), (R, w * .3), (R * .985, w * .8), (R * .90, w), (R * .62, w), (R * .56, w * .8), (R * .53, 0)]; n = 44; c = K.cat([(*p, 0) for p in prof], 2, True)
    K.skin(g, [[P(a * math.cos(t), R + a * math.sin(t), b) for t in (TAU * j / n for j in range(n))] for a, b, _ in list(c) + [c[0]]], "guma", True, None)
    for i in range(22):                                                     # klocki bieżnika
        t = TAU * i / 22
        for s in (-1, 1):
            g.soft_hexa([[[P((R - .02 + .045 * a) * math.cos(t + .10 * b + s * .07 + .06 * c), R + (R - .02 + .045 * a) * math.sin(t + .10 * b + s * .07 + .06 * c), s * (.012 + .105 * c)) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@guma", b=.007)


def med_balls(g, x0, x1, z, y):
    """Stojak na piłki lekarskie: dwie szyny, pięć piłek, jedna z buźką."""
    for x in (x0, x1):
        K.tube(g, [V(x, y, z - .17), V(x, y + .06, z - .17), V(x, y + .78, z + .06), V(x, y + .86, z + .10)], .020, "bl_czarna", 12, 3); K.tube(g, [V(x, y, z - .19), V(x, y + .015, z + .16)], .018, "bl_czarna", 10, 1)
    for v, dz in ((.22, -.10), (.60, .02)):
        for q in (-.075, .075):
            K.tube(g, [V(x0, y + v, z + dz + q), V(x1, y + v, z + dz + q)], .012, "chrom", 9, 1)
        for i in range(3 if v < .4 else 2):
            x = x0 + .16 + i * .25 + (.12 if v > .4 else 0); c = V(x, y + v + .098, z + dz); sl = ("tk_braz", "bl_czerwona", "bl_niebieska", "zolty", "tk_zielen")[i + (3 if v > .4 else 0)]; g.ball(*c, .118, .118, .118, sl, 24, 16)
            for ax in (0, 1):
                K.tube(g, [c + (V(.119 * math.cos(t), .119 * math.sin(t), 0) if ax else V(0, .119 * math.sin(t), .119 * math.cos(t))) for t in (TAU * k / 26 for k in range(28))], .0035, "bl_czarna", 5, 1, None, False)


def wall_bars(g, f, u0, u1, v0, v1):
    for u in (u0, u1):
        F.rb(f, u - .035, u + .035, v0, v1, 0, .14, "@drewno_jasne", .014)
    for i in range(13):
        v = v0 + .16 + i * (v1 - v0 - .30) / 12; K.tube(g, [f.P(u0, v, .10), f.P((u0 + u1) / 2, v - .004, .10), f.P(u1, v, .10)], .019, "drewno_mahon", 12, 2)


def dumbbell_rack(g, x0, x1, z0, z1, y):
    hexa(g, x0, x1, y + .38, y + .44, z0, z1, "@bl_czarna", .016); hexa(g, x0, x1 - .04, y + .14, y + .19, z0 + .06, z1 - .06, "@bl_czarna", .014)
    for z in (z0 + .14, (z0 + z1) / 2, z1 - .14):
        g.soft_hexa([[[V(p, y + q, z + o) for o in (-.045, .045)] for q in (0, .39)] for p in (x0 + .02, x1 - .04)], "@bl_czerwona", b=.018); K.lathe(g, V(x1 - .04, y + .28, z), [(.018, 0), (.016, .008), (0, .010)], "chrom", 12, 1, (1, 0, 0))
    for i in range(11):                                                     # drobnica na dole
        z = z0 + .32 + i * .235
        if abs(z - (z0 + z1) / 2) > .10 and z < z1 - .24:
            for s in (-1, 1):
                K.lathe(g, V((x0 + x1) / 2 - .01 + s * .055, y + .255, z), [(0, 0), (.055, 0), (.062, .008), (.062, .055), (.055, .063), (0, .063)], ("bl_roz", "bl_mieta", "bl_niebieska")[i % 3], 18, 1, (s, 0, 0))
            K.tube(g, [V((x0 + x1) / 2 - .07, y + .255, z), V((x0 + x1) / 2 + .05, y + .255, z)], .016, "chrom", 9, 1)


def plaster_dent(g, f, v, r=.17, seed=1):
    """Dziura po sztandze w tynku: poszarpany brzeg, cegła w środku, trzy klinowe pęknięcia - wszystko w płaszczyźnie ściany."""
    q = random.Random(seed); n = 13; e = [q.uniform(.78, 1.15) for _ in range(n)]; P = lambda k, i, d: f.P(r * k * e[i % n] * math.cos(TAU * i / n), v + r * k * e[i % n] * .85 * math.sin(TAU * i / n), d)
    for i in range(n):
        g.poly([f.P(0, v, .0035), P(1, i, .0035), P(1, i + 1, .0035)], "@gips", f.n); g.poly([f.P(0, v, .005), P(.68, i, .005), P(.68, i + 1, .005)], "@kamien", f.n)
    for j in range(5):
        t = j * TAU / 5 + q.uniform(-.4, .4); a = r * .85; w = .011; pts = [(a, t)]; ln = q.uniform(.16, .34)
        for k in range(1, 4):
            pts.append((a + ln * k / 3, t + q.uniform(-.16, .16)))
        for k in range(3):
            (r0, t0), (r1, t1) = pts[k], pts[k + 1]; w0, w1 = w * (1 - k / 3), w * (1 - (k + 1) / 3) + .0006; A, B = V(r0 * math.cos(t0), r0 * math.sin(t0), 0), V(r1 * math.cos(t1), r1 * math.sin(t1), 0); m = K.unit(V(-(B - A)[1], (B - A)[0], 0)); W = lambda p: f.P(p[0], v + p[1], .0028)
            g.poly([W(A - m * w0), W(B - m * w1), W(B + m * w1), W(A + m * w0)], "@kamien", f.n)
