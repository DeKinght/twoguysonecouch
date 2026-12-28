"""Klocki fabryki „Postęp” (missions_port.fabryka): maszyna parowa Helena, linia trybików z prasą, podnośnik towarowy, stołówka ze strajkiem,
śpioch w szatni, popiersie prezesa."""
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
from haunt import dirz, flame, hexa_
from micro import hexa
from stapl import body, frame

TAU = math.tau


def wheel(g, r=.5, t=.09, n=14, slot="zloto", spokes=6, hub="bl_czerwona", smile=False):
    """Koło zębate: oś = Z, środek w (0, 0, 0). Zęby trapezowe, wygięte szprychy, piasta ze śrubami; smile = buźka na piaście."""
    P = lambda a, b, c: V(a, b, c); tooth = [(-.34, .88), (-.22, 1.0), (.22, 1.0), (.34, .88)]; outer = lambda c: [P(r * k * math.cos(TAU * (i + o) / n), r * k * math.sin(TAU * (i + o) / n), c) for i in range(n) for o, k in tooth]; m = len(outer(0)); inner = lambda c, k=.70: [P(r * k * math.cos(TAU * (j / 4 - .34 + .25 * 0) / n * 1.0), r * k * math.sin(TAU * (j / 4 - .34) / n), c) for j in range(m)]
    b = min(.012, t * .16); O = [[p * V(1 - b / r, 1 - b / r, 1) for p in outer(-t / 2)], outer(-t / 2 + b), outer(t / 2 - b), [p * V(1 - b / r, 1 - b / r, 1) for p in outer(t / 2)]]; I = [inner(t / 2), inner(t / 2 - b, .69), inner(-t / 2 + b, .69), inner(-t / 2)]; ring = O + I + [O[0]]; ctr = V(0, 0, 0)
    for A, B in zip(ring, ring[1:]):
        for j in range(m):
            k = (j + 1) % m; q = [A[j], A[k], B[k], B[j]]; nn = np.cross(q[1] - q[0], q[3] - q[0]); l = np.linalg.norm(nn)
            if l > 1e-9:
                g.poly(q, "@" + slot, nn / l)
    for i in range(spokes):
        a = TAU * i / spokes; K.skin(g, K.rings([(P(r * k * math.cos(a + .22 * math.sin(k * 3)), r * k * math.sin(a + .22 * math.sin(k * 3)), 0), V(-math.sin(a), math.cos(a), 0) * r * w, V(0, 0, t * .36)) for k, w in ((.14, .075), (.40, .050), (.72, .070))], 10, 3, .7), slot, True)
    for s in (-1, 1):
        K.lathe(g, P(0, 0, s * t * .2), [(r * .26, 0), (r * .27, t * .3), (r * .22, t * .48), (r * .10, t * .52), (r * .08, t * .80), (0, t * .82)], hub, 28, 2, V(0, 0, s)); [K.lathe(g, P(r * .175 * math.cos(a), r * .175 * math.sin(a), s * t * .66), [(r * .032, 0), (r * .030, .010), (0, .012)], "stal", 8, 1, V(0, 0, s)) for a in (TAU * i / 5 for i in range(5))] if not smile else None
    if smile:
        for s in (-1, 1):
            g.ball(s * r * .30, r * .20, t * .52, r * .085, r * .11, r * .05, "czarny", 12, 8)
        K.tube(g, [P(r * .40 * math.sin(a), -r * .06 - r * .32 * math.cos(a), t * .55) for a in np.linspace(-1.1, 1.1, 11)], r * .04, "czarny", 8, 2)


def blank(g):
    """Surowy krążek jeszcze bez zębów; oś = Y, leży na y = 0."""
    K.lathe(g, V(0, 0, 0), [(.05, 0), (.13, 0), (.14, .008), (.14, .030), (.13, .038), (.05, .038), (.045, .030), (.045, .008), (.05, 0)], "stal", 30, 1)


def cog(g):
    """Wytłoczony trybik z uśmiechem; oś = Y, leży na y = 0."""
    from hoard import shift
    shift(g, lambda t: wheel(t, .16, .040, 9, "zloto", 4, "bl_czerwona", True), lambda a, b, c: V(a, c + .020, -b))


def pulley(g, r=.40):
    """Koło pasowe na wał: oś = Z."""
    K.lathe(g, V(0, 0, -.06), [(r * .82, 0), (r, 0), (r * 1.02, .02), (r * .97, .06), (r * 1.02, .10), (r, .12), (r * .82, .12), (r * .80, .06), (r * .82, 0)], "bl_czerwona", 40, 2, V(0, 0, 1)); [K.tube(g, [V(r * .1 * math.cos(a), r * .1 * math.sin(a), 0), V(r * .85 * math.cos(a), r * .85 * math.sin(a), 0)], r * .055, "bl_czerwona", 9, 1) for a in (TAU * i / 5 for i in range(5))]; K.lathe(g, V(0, 0, -.08), [(0, 0), (r * .16, 0), (r * .17, .02), (r * .17, .14), (r * .10, .16), (0, .16)], "zloto", 22, 1, V(0, 0, 1))


# --- Helena, maszyna parowa -----------------------------------------------------------------------------------

def helena(g, P, c=5.4):
    """Maszyna parowa, tył przy ścianie (z = 0), przód +Z, długość wzdłuż X (-1.25 .. 1.25): nitowany kocioł na nóżkach, palenisko z drzwiczkami jak usta,
    dwa manometry jak oczy, komin do sufitu, cylinder z prowadnicą tłoka, skrzynia węgla z szuflą. Koło zamachowe i tłok rusza gra."""
    S = boxer(g, P); X = P(1, 0, 0) - P(0, 0, 0); Z = dirz(P); G = "tk_zielen"; S(-1.30, 1.30, 0, .10, .06, 1.06, "tk_szary", .02); zc, yc, R = .54, .98, .40
    prof = [(0, 0), (R * .7, .02), (R, .10), (R, .16), (R + .012, .17), (R + .012, .22), (R, .23), (R, .74), (R + .012, .75), (R + .012, .80), (R, .81), (R, 1.32), (R + .012, 1.33), (R + .012, 1.38), (R, 1.39), (R, 1.44), (R * .7, 1.52), (0, 1.54)]; K.lathe(g, P(-1.18, yc, zc), prof, lambda i, j: "zloto" if i in (4, 8, 12) else G, 44, 1, X, False)
    for h in (.195, .775, 1.355):
        for i in range(20):
            a = TAU * i / 20; d = P(0, math.cos(a), math.sin(a)) - P(0, 0, 0); K.lathe(g, P(-1.18 + h, yc, zc) + d * (R + .010), [(.013, 0), (.010, .009), (0, .012)], "stal", 8, 1, d)
    for a in (-.92, -.08):                                                 # kabłąki pod kotłem
        S(a - .06, a + .06, .10, .64, zc - .30, zc + .30, "bl_czarna", .015)
    # palenisko: usta w gniewnym uśmiechu, drzwiczki uchylone, żar w środku
    f0 = zc + R; S(-.98, -.18, .16, .78, zc + .02, f0 + .10, "zeliwo", .025); S(-.86, -.30, .26, .62, f0 + .085, f0 + .104, "swiatlo", .004); [S(-.86, -.30, v - .012, v + .012, f0 + .100, f0 + .118, "zeliwo", .004) for v in (.35, .44, .53)]; [S(a - .010, a + .010, .26, .62, f0 + .100, f0 + .118, "zeliwo", .004) for a in (-.72, -.58, -.44)]
    K.tube(g, [P(-.90, .60, f0 + .12), P(-.80, .67, f0 + .13), P(-.58, .69, f0 + .13), P(-.36, .67, f0 + .13), P(-.26, .60, f0 + .12)], .022, "zloto", 10, 5); hexa_(g, lambda a, b, d_: P(-.27 + a * .42, .44 + b, f0 + .12 + a * .90 + d_ * .4), 0, .30, -.19, .19, -.02, .02, "bl_czerwona", .010); K.tube(g, [P(-.17, .40, f0 + .36), P(-.15, .44, f0 + .42), P(-.17, .48, f0 + .36)], .011, "zloto", 8, 4)
    for s in (-1, 1):                                                      # manometry-oczy z brwiami; wskazówkę prawego rusza gra
        o = P(-.58 + s * .20, 1.12, f0 - .03); K.lathe(g, o, [(.125, -.05), (.140, .03), (.130, .055), (.115, .045), (0, .040)], "zloto", 34, 2, Z); K.lathe(g, o, [(.114, .046), (0, .048)], "bl_biala", 30, 1, Z); [hexa_(g, lambda a, b, d_, t=t, s=s: P(-.58 + s * .20 + a * math.cos(t) - b * math.sin(t), 1.12 + a * math.sin(t) + b * math.cos(t), f0 + .020 + d_), .080, .104, -.006, .006, 0, .004, "bl_czerwona" if k > 6 else "bl_czarna", .001) for k, t in enumerate(math.pi * (1.25 - 1.5 * i / 8) for i in range(9))]
        K.tube(g, [P(-.58 + s * .07, 1.275 , f0 - .02), P(-.58 + s * .20, 1.31, f0 + .02), P(-.58 + s * .34, 1.33, f0 - .04)], [.014, .022, .012], "bl_czarna", 9, 4)
        if s < 0:
            K.tube(g, [o + Z * .055, o + Z * .055 + (X * .6 + V(0, .8, 0)) * .075], .006, "bl_czerwona", 6, 1); K.lathe(g, o + Z * .05, [(.016, 0), (.014, .012), (0, .014)], "bl_czarna", 12, 1, Z)
    # komin, zawór z gwizdkiem, rury
    K.lathe(g, P(-.88, yc + R - .04, zc), [(.20, 0), (.19, .05), (.135, .10), (.130, .60), (.150, .62), (.150, .68), (.130, .70), (.130, c - yc - R + .06)], "bl_czarna", 30, 1, (0, 1, 0), False); K.lathe(g, P(-.40, yc + R - .03, zc), [(.15, 0), (.15, .04), (.13, .10), (.10, .16), (0, .19)], "zloto", 28, 3); K.tube(g, [P(-.40, yc + R + .14, zc), P(-.40, yc + R + .30, zc)], .022, "zloto", 10, 1); K.lathe(g, P(-.40, yc + R + .30, zc), [(.030, 0), (.046, .02), (.046, .14), (.030, .17), (0, .18)], "chrom", 20, 2); K.tube(g, [P(-.40, yc + R + .36, zc + .04), P(-.36, yc + R + .34, zc + .30), P(-.36, yc + .1, zc + .52)], .006, "sznur", 6, 5); K.lathe(g, P(-.36, yc + .04, zc + .52), [(0, 0), (.022, .01), (.020, .06), (0, .07)], "drewno_mahon", 12, 2)
    K.tube(g, [P(-.05, yc + R - .02, zc), P(-.05, yc + R + .16, zc), P(.42, yc + R + .16, zc), P(.52, yc + .16, zc + .02), P(.52, .74, zc + .10)], .040, "zloto", 14, 7); K.tube(g, [P(-1.14, .60, zc - .1), P(-1.24, .60, zc - .2), P(-1.24, .30, .10), P(-1.24, .30, .0)], .030, "bl_czerwona", 11, 4)
    # cylinder i prowadnica: tłoczysko wychodzi w +X na wys. .62
    S(.30, .44, .10, .46, zc - .08, zc + .28, "bl_czarna", .015); K.lathe(g, P(.20, .62, zc + .10), [(0, 0), (.17, 0), (.18, .02), (.18, .05), (.155, .06), (.155, .34), (.18, .35), (.18, .39), (.17, .40), (.05, .41), (.045, .46), (0, .46)], G, 32, 1, X, False); [K.lathe(g, P(.60, .62 + .15 * math.cos(a), zc + .10 + .15 * math.sin(a)), [(.016, 0), (.016, .016), (0, .018)], "stal", 8, 1, X) for a in (TAU * i / 8 for i in range(8))]; [S(.60, 1.02, v - .014, v + .014, zc + .04, zc + .16, "stal", .005) for v in (.53, .71)]
    S(1.10, 1.24, .10, .56, zc - .22, zc - .08, "bl_czarna", .015); S(1.10, 1.24, .10, .56, zc + .26, zc + .38, "bl_czarna", .015); K.lathe(g, P(1.17, .62, zc - .24), [(.07, 0), (.075, .02), (.075, .12), (.07, .14), (0, .14)], "zloto", 20, 1, Z)
    # węgiel z szuflą
    S(-1.24, -1.20, .10, .42, 1.08, 1.60, "drewno_ciemne", .008); S(-.78, -.74, .10, .42, 1.08, 1.60, "drewno_ciemne", .008); S(-1.24, -.74, .10, .34, 1.58, 1.62, "drewno_ciemne", .008); S(-1.24, -.74, .0, .10, 1.06, 1.62, "drewno_ciemne", .008); r = random.Random(6)
    for i in range(46):
        a, d_ = r.uniform(-1.16, -.82), r.uniform(1.12, 1.54); k = r.uniform(.035, .062); t = r.uniform(0, TAU); hexa_(g, lambda u, v, w, a=a, d_=d_, t=t, i=i: P(a + u * math.cos(t) - w * math.sin(t), .12 + .20 * (i / 46) + v + u * .3, d_ + u * math.sin(t) + w * math.cos(t)), -k, k, -k * .7, k * .8, -k * .9, k * .9, "bl_czarna", k * .3)
    K.tube(g, [P(-.92, .42, 1.34), P(-.70, .78, 1.28), P(-.52, 1.06, 1.22)], .013, "drewno_jasne", 9, 1); hexa_(g, lambda a, b, d_: P(-.99 + a * .60 - b * .5, .33 + a * .85 + b * .5 + .35 * d_ * d_ * 8, 1.36 + d_), -.10, .10, -.006, .006, -.09, .09, "stal", .004)


def piston(g):
    """Krzyżulec z tłoczyskiem i korbowodem: jeździ wzdłuż X, środek krzyżulca w (0, 0, 0), korbowód w +X."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); K.tube(g, [P(-.34, 0, 0), P(0, 0, 0)], .020, "chrom", 12, 1); S(-.06, .06, -.075, .075, -.055, .055, "zloto", .014); K.tube(g, [P(0, 0, .02), P(.20, .015, .02), P(.40, 0, .02)], [.026, .018, .026], "stal", 11, 3); K.lathe(g, P(.40, 0, -.02), [(0, 0), (.045, 0), (.045, .07), (0, .07)], "zloto", 18, 1, V(0, 0, 1))


def needle(g):
    """Wskazówka manometru: oś = Z, w górę."""
    K.tube(g, [V(0, -.025, 0), V(0, .078, 0)], [.007, .004], "bl_czerwona", 7, 1); K.lathe(g, V(0, 0, -.004), [(.017, 0), (.015, .012), (0, .014)], "bl_czarna", 14, 1, V(0, 0, 1))


# --- linia ----------------------------------------------------------------------------------------------------

def conveyor(g, a, b, zc, y):
    """Taśma na trybiki wzdłuż X: rama z ceowników, rolki, napęd z łańcuchem, lampka."""
    S = boxer(g, lambda x, h, z: V(x, y + h, zc + z)); n = 5
    for i in range(n):
        x = a + .16 + (b - a - .32) * i / (n - 1); [S(x - .035, x + .035, 0, .70, s * .26 - .03, s * .26 + .03, "stal", .008) for s in (-1, 1)]; [S(x - .06, x + .06, 0, .025, s * .26 - .06, s * .26 + .06, "bl_czarna", .005) for s in (-1, 1)]; S(x - .025, x + .025, .18, .23, -.26, .26, "stal", .006)
    for s in (-1, 1):
        S(a, b, .66, .84, s * .325 - .022, s * .325 + .022, "tk_zielen", .010); S(a, b, .72, .78, s * .352 - .004, s * .352 + .004, "zolty", .002); [K.lathe(g, V(a + .12 + (b - a - .24) * i / 11, y + .72, zc + s * .345), [(.028, 0), (.026, .012), (.010, .014), (.010, .022), (0, .022)], "stal", 12, 1, V(0, 0, s)) for i in range(12)]
    m = 40; loop = [(a + .08, .72 + .068), (b - .08, .72 + .068)] + [(b - .08 + .068 * math.sin(t), .72 + .068 * math.cos(t)) for t in np.linspace(.3, math.pi - .3, 7)] + [(b - .08, .72 - .068), (a + .08, .72 - .068)] + [(a + .08 - .068 * math.sin(t), .72 + .068 * math.cos(t)) for t in np.linspace(math.pi - .3, .3, 7)]
    K.skin(g, [[V(x, y + h, zc + z) for x, h in loop] for z in (-.29, .29)], "guma", True, V((a + b) / 2, y + .72, zc)); [K.lathe(g, V(x, y + .72, zc - .31), [(0, 0), (.060, 0), (.060, .62), (0, .62)], "stal", 20, 1, V(0, 0, 1)) for x in (a + .08, b - .08)]
    S(a + .30, a + .70, .28, .56, -.16, .16, "bl_czerwona", .035); [S(a + .36 + i * .07, a + .385 + i * .07, .555, .575, -.14, .14, "zeliwo", .004) for i in range(5)]; K.lathe(g, V(a + .30, y + .42, zc), [(.085, 0), (.085, -.03), (0, -.03)], "zeliwo", 20, 1, V(1, 0, 0)); K.tube(g, [V(a + .26, y + .42 + .06, zc - .1), V(a + .10, y + .70, zc - .1)], .012, "stal", 7, 1); K.tube(g, [V(b - .3, y + .84, zc - .33), V(b - .3, y + 1.10, zc - .33)], .012, "stal", 8, 1); K.lathe(g, V(b - .3, y + 1.10, zc - .33), [(.035, 0), (.035, .02), (.045, .025), (.045, .09), (.02, .12), (0, .12)], "neon", 18, 2)


def press(g, px, zc, y):
    """Prasa okrakiem nad taśmą (taśma jedzie wzdłuż X pod bijakiem): dwa słupy, głowica z zegarem, siłownik; bijak rusza gra."""
    S = boxer(g, lambda x, h, z: V(px + x, y + h, zc + z)); G = "tk_zielen"
    for s in (-1, 1):
        S(-.42, .42, 0, .42, s * .60 - .16, s * .60 + .16, G, .04); S(-.24, .24, .40, 2.35, s * .60 - .13, s * .60 + .13, G, .04); S(-.10, .10, .55, 2.15, s * .735 - .012, s * .735 + .012, "zolty", .010); [K.lathe(g, V(px + a, y + .30, zc + s * .76), [(.030, 0), (.030, .016), (.018, .018), (0, .018)], "stal", 6, 1, V(0, 0, s)) for a in (-.30, .30)]
        [K.tube(g, [V(px + a, y + 1.0, zc + s * .42), V(px + a, y + 2.4, zc + s * .42)], .028, "chrom", 12, 1) for a in (-.12, .12)]; K.tube(g, [V(px + .26, y + 2.5, zc + s * .5), V(px + .36, y + 2.2, zc + s * .62), V(px + .34, y + 1.2, zc + s * .66), V(px + .26, y + .9, zc + s * .62)], .020, "bl_czarna", 9, 6)
    S(-.40, .40, 2.28, 2.92, -.80, .80, G, .05); S(-.44, .44, 2.86, 2.98, -.84, .84, "zolty", .025); K.lathe(g, V(px, y + 2.96, zc), [(.26, 0), (.26, .06), (.20, .08), (.20, .34), (.24, .36), (.24, .42), (.10, .46), (0, .46)], "zeliwo", 32, 1); [K.lathe(g, V(px + .17 * math.cos(a), y + 3.40, zc + .17 * math.sin(a)), [(.022, 0), (.022, .03), (0, .034)], "stal", 8, 1) for a in (TAU * i / 6 for i in range(6))]
    S(-.24, .24, .60, .70, -.40, .40, "stal", .012)
    for s in (-1, 1):                                                      # oczy na obu bokach: prasa też patrzy
        n = V(0, 0, -1); o = V(px + s * .20, y + 2.62, zc - .80); K.lathe(g, o, [(.115, 0), (.120, .02), (.105, .03), (.095, .02), (0, .02)], "chrom", 28, 2, n); K.lathe(g, o, [(.095, .022), (0, .030)], "bl_biala", 24, 2, n); g.ball(o[0] + .02, o[1] - .03, o[2] - .032, .036, .040, .012, "czarny", 14, 9); K.tube(g, [o + V(-s * .10, .10, -.03), o + V(0, .15, -.035), o + V(s * .13, .17, -.02)], [.012, .020, .010], "bl_czarna", 9, 4)


def ram(g):
    """Bijak: spód w (0, 0, 0), tłoczysko w górę."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); K.lathe(g, V(0, 0, 0), [(0, 0), (.150, 0), (.160, .012), (.160, .07), (.10, .09), (.10, .12), (0, .12)], "stal", 32, 1); S(-.22, .22, .11, .34, -.44, .44, "zolty", .03); [S(-.224, .224, .15, .30, c, c + .05, "bl_czarna", .004) for c in (-.38, -.24, .19, .33)]; K.lathe(g, V(0, .33, 0), [(.09, 0), (.09, 1.30), (0, 1.30)], "chrom", 26, 1); [K.lathe(g, V(a, .10, s * .42), [(.046, 0), (.046, .25), (.030, .26), (.030, 0)], "zloto", 16, 1) for a in (-.12, .12) for s in (-1, 1)]


def drive_belt(g, x, a, b, r=.405, w=.085):
    """Skórzany pas między kołami o osi X: a, b = (y, z) środków."""
    A, B = V(x, *a), V(x, *b); d = K.unit(B - A); n = np.cross(V(1, 0, 0), d); m = math.atan2(d[1], d[2]); loop = []
    for c, s in ((A, -1), (B, 1)):
        base = math.atan2(d[1] * s, d[2] * s); loop += [c + V(0, math.sin(base + t), math.cos(base + t)) * r for t in np.linspace(-math.pi / 2, math.pi / 2, 14)]
    R = [[p + V(q, 0, 0) for p in loop] for q in (-w / 2, w / 2)]; K.skin(g, R, "sk_braz", True, (A + B) / 2); K.skin(g, [[p + ((A + B) / 2 - p) * .004 for p in row] for row in R], "sk_braz", True, (A + B) / 2 + V(0, 99, 0))


def cog_crate(g, P):
    """Skrzynia na gotowe trybiki, pełna uśmiechów."""
    S = boxer(g, P); w = "drewno_jasne"
    for s in (-1, 1):
        [S(-.40, .40, v, v + .12, s * .36 - .012, s * .36 + .012, w, .006) for v in (.04, .18, .32)]; [S(s * .40 - .012, s * .40 + .012, v, v + .12, -.37, .37, w, .006) for v in (.04, .18, .32)]; [S(s * .37 - .03, s * .37 + .03, 0, .46, c - .03, c + .03, "drewno_ciemne", .006) for c in (-.33, .33)]
    S(-.39, .39, .02, .05, -.35, .35, w, .004); r = random.Random(3)
    from hoard import shift
    S(-.38, .38, .05, .26, -.34, .34, "bl_czarna", .01)
    for i in range(9):
        o = P(r.uniform(-.26, .26), .27 + .022 * i, r.uniform(-.22, .22)); shift(g, lambda t: wheel(t, .125, .034, 9, ("zloto", "bl_mieta", "zloto", "bl_czerwona")[i % 4], 4, "bl_czerwona", True) , frame(o, r.uniform(0, 360), 1, r.uniform(-105, -70)))


# --- podnośnik ------------------------------------------------------------------------------------------------

def hoist_frame(g, P, w=1.56, d=1.14, H=5.1, top=2.76):
    """Wieża podnośnika (środek platformy na ziemi w (0, 0, 0), otwarta na +Z, tył w -Z): dwa słupy z prowadnicami, belka z krążkami, przeciwwaga, kołnierz na piętrze."""
    S = boxer(g, P); Y = "zolty"; hw = w / 2 + .05; b = -d / 2 - .02
    for s in (-1, 1):
        S(s * hw - .05, s * hw + .05, 0, H, b - .05, b + .05, Y, .012); [S(s * hw - .055, s * hw + .055, v, v + .10, b - .055, b + .055, "bl_czarna", .004) for v in (.30, .50, .70, .90)]; S(s * hw - .10, s * hw + .10, 0, .03, b - .10, b + .10, "stal", .006); S(s * (hw - .07) - .015, s * (hw - .07) + .015, .05, H - .1, b + .02, b + .07, "stal", .004)
        K.tube(g, [P(s * hw, H - .9, b), P(s * (hw - .45), H - .06, b)], .026, Y, 9, 1); K.tube(g, [P(s * hw, H - .06, b), P(s * hw, H - .06, d / 2)], .034, Y, 9, 1); K.tube(g, [P(s * hw, H - .75, b), P(s * hw, H - .08, d / 2 - .25)], .022, Y, 8, 1)
    S(-hw - .06, hw + .06, H - .10, H, b - .06, b + .06, Y, .012); S(-hw, hw, H - .10, H - .02, -.06, .06, Y, .010)
    for a in (-.30, .30):
        K.lathe(g, P(a, H - .20, -.02), [(.02, -.03), (.12, -.03), (.13, -.02), (.105, 0), (.13, .02), (.12, .03), (.02, .03), (0, .03)], "bl_czerwona", 28, 1, dirz(P)); S(a - .02, a + .02, H - .22, H - .04, -.07, .05, "stal", .004)
    for i in range(6):                                                     # przeciwwaga: odważniki na sznurze
        K.lathe(g, P(-hw - .16, 1.05 + i * .075, b), [(0, 0), (.09, 0), (.10, .012), (.10, .058), (.09, .07), (0, .07)], "zeliwo", 22, 1)
    K.tube(g, [P(-hw - .16, 1.5, b), P(-hw - .16, H - .1, b), P(-hw + .1, H + .06, b)], .010, "sznur", 7, 3)


def platform(g, w=1.56, d=1.14):
    """Platforma podnośnika: deski w stalowej ramie, pasy ostrzegawcze, dwa zaczepy lin. Wierzch w y = 0."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); hw, hd = w / 2, d / 2
    for i in range(9):
        a = -hw + .03 + (w - .06) * i / 9; S(a + .004, a + (w - .06) / 9 - .004, -.040, 0, -hd + .03, hd - .03, "drewno_jasne", .005)
    for s in (-1, 1):
        S(-hw, hw, -.055, .004, s * (hd - .02) - .02, s * (hd - .02) + .02, "stal", .006); S(s * (hw - .02) - .02, s * (hw - .02) + .02, -.055, .004, -hd, hd, "stal", .006); [S(-hw + .06 + i * .20, -hw + .16 + i * .20, .002, .007, s * (hd - .02) - .018, s * (hd - .02) + .018, "zolty", .001) for i in range(8)]
    for a in (-.30, .30):
        K.tube(g, [V(a, -.02, -hd + .05), V(a, .05, -hd + .03), V(a, .10, -hd + .05)], .012, "stal", 8, 3)


def crank_post(g, P, wall=False):
    """Słupek z dźwignią podnośnika: skrzynka z zębatką, oś korby w (0, 1.0, .10), strzałki góra / dół."""
    S = boxer(g, P); wall or (S(-.06, .06, 0, .86, -.06, .06, "stal", .010), S(-.13, .13, 0, .03, -.13, .13, "bl_czarna", .008)); S(-.15, .15, .80, 1.20, -.09, .08, "bl_czerwona", .025); Z = dirz(P); K.lathe(g, P(0, 1.0, .08), [(.07, 0), (.07, .012), (.03, .016), (.03, .03), (0, .03)], "zloto", 20, 1, Z)
    for s in (-1, 1):
        g.poly([P(-.040, 1.0 + s * .115, .083), P(.040, 1.0 + s * .115, .083), P(0, 1.0 + s * .165, .083)], "@zolty", Z)


def crank(g):
    """Korba: oś = Z w (0, 0, 0), rączka na promieniu .20."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); S(-.022, .022, -.05, .21, .0, .022, "chrom", .006); K.lathe(g, V(0, 0, -.01), [(.035, 0), (.035, .04), (0, .044)], "stal", 14, 1, V(0, 0, 1)); K.lathe(g, V(0, .185, .02), [(.016, 0), (.024, .02), (.026, .07), (.018, .11), (0, .115)], "drewno_mahon", 16, 3, V(0, 0, 1))


def gate(g, L=1.10):
    """Szlaban na podeście: zawias w (0, 0, 0), ramię w +X."""
    K.tube(g, [V(0, 0, 0), V(L, 0, 0)], .028, "bl_biala", 12, 1); [K.tube(g, [V(.10 + i * .24, 0, 0), V(.22 + i * .24, 0, 0)], .0295, "bl_czerwona", 12, 1) for i in range(4)]; K.lathe(g, V(0, 0, -.05), [(0, 0), (.055, 0), (.055, .10), (0, .10)], "stal", 18, 1, V(0, 0, 1))


# --- ludzie i pokoje ------------------------------------------------------------------------------------------

def canteen(g, a0, a1, z0, z1, y):
    """Bar mleczny: lada z szybą, trzy bemary z zupą, chochla, talerze, waga, dzwonek, blacha drożdżówek. Front w -Z."""
    S = boxer(g, lambda x, h, z: V(x, y + h, z)); w = a1 - a0; S(a0, a1, .06, .90, z0 + .03, z1, "bl_mieta", .02); S(a0 + .03, a1 - .03, 0, .08, z0 + .08, z1 - .03, "bl_czarna", .006); S(a0 - .03, a1 + .03, .89, .94, z0 - .03, z1 + .03, "stal", .012); n = 5
    for i in range(n):
        x = a0 + w * (i + .5) / n; S(x - w / n / 2 + .03, x + w / n / 2 - .03, .14, .82, z0 + .012, z0 + .036, "bl_biala", .014); K.lathe(g, V(x, y + .48, z0 + .012), [(.12, 0), (.11, .010), (.05, .012), (0, .012)], ("bl_czerwona", "zolty")[i % 2], 24, 1, V(0, 0, -1)); [K.lathe(g, V(x + .05 * math.cos(t), y + .48 + .05 * math.sin(t), z0), [(.022, 0), (0, .004)], "bl_biala", 9, 1, V(0, 0, -1)) for t in (TAU * k / 5 for k in range(5))]
    for i, (sl, pot) in enumerate((("pomarancz", "stal"), ("tk_zielen", "bl_czerwona"), ("tk_bordo", "stal"))):
        x = a0 + .34 + i * .42; K.lathe(g, V(x, y + .93, z1 - .24), [(0, 0), (.16, 0), (.175, .012), (.175, .20), (.185, .206), (.180, .216), (.166, .206), (.165, .16), (0, .16)], pot, 32, 1); K.lathe(g, V(x, y + .93, z1 - .24), [(0, .172), (.10, .170), (.166, .168)], sl, 28, 2); [g.ball(x + .10 * math.cos(q), y + 1.104, z1 - .24 + .09 * math.sin(q), .018, .010, .018, ("tk_zielen", "bl_biala", "bl_biala")[i], 8, 5) for q in (TAU * k / 6 + i for k in range(6))]
    x = a0 + .34; K.tube(g, [V(x + .02, y + 1.09, z1 - .20), V(x + .08, y + 1.24, z1 - .12), V(x + .10, y + 1.40, z1 - .08), V(x + .08, y + 1.42, z1 - .06)], .008, "chrom", 8, 4)
    for i in range(9):
        K.lathe(g, V(a1 - .62, y + .94 + i * .014, z0 + .22), [(0, 0), (.06, 0), (.115, .016), (.112, .020), (.058, .006), (0, .006)], "bl_biala", 26, 1)
    S(a1 - .44, a1 - .06, .94, .952, z0 + .06, z1 - .08, "stal", .004); r = random.Random(5)
    for i in range(8):
        cx, cz = a1 - .36 + .11 * (i % 3), z0 + .14 + .10 * (i // 3); g.ball(cx, y + .975, cz, .052, .030, .048, "tk_musztarda", 14, 9); g.ball(cx, y + 1.000, cz, .022, .009, .020, ("tk_bordo", "bl_biala")[i % 2], 10, 6)
    K.lathe(g, V(a1 - .78, y + .94, z0 + .12), [(.050, 0), (.050, .008), (.044, .030), (.012, .044), (.012, .056), (0, .058)], "zloto", 22, 2)
    [K.tube(g, [V(x_, y + .94, z0 + .02), V(x_, y + 1.30, z0 + .02)], .012, "stal", 8, 1) for x_ in (a0 + .06, a0 + 1.36)]; S(a0 + .06, a0 + 1.36, 1.29, 1.32, z0 - .02, z0 + .26, "stal", .006)


def crate_step(g, x, z, y, h=.38):
    """Skrzynka po mleku, na której stoi kucharka."""
    S = boxer(g, lambda a, b, c: V(x + a, y + b, z + c)); [S(-.30, .30, v, v + .10, s * .22 - .012, s * .22 + .012, "bl_niebieska", .006) for v in (.02, .14, .26) for s in (-1, 1)]; [S(s * .30 - .012, s * .30 + .012, v, v + .10, -.22, .22, "bl_niebieska", .006) for v in (.02, .14, .26) for s in (-1, 1)]; S(-.31, .31, h - .025, h, -.235, .235, "bl_niebieska", .006)


def strike(g, x, z, y):
    """Obóz strajkowy: koksownik z beczki, kiełbaski na patykach, transparent oparty o ścianę, bębenek, termos."""
    r = random.Random(8); K.lathe(g, V(x, y, z), [(0, 0), (.24, 0), (.25, .02), (.24, .04), (.24, .26), (.255, .27), (.24, .28), (.24, .56), (.255, .58), (.23, .57), (.22, .46), (0, .46)], "rdza", 34, 1, (0, 1, 0), False)
    for i in range(7):
        a = TAU * i / 7; K.lathe(g, V(x + .243 * math.cos(a), y + .16, z + .243 * math.sin(a)), [(.034, 0), (.028, .004), (0, .002)], "swiatlo", 12, 1, V(math.cos(a), 0, math.sin(a)))
    [g.ball(x + r.uniform(-.15, .15), y + .47, z + r.uniform(-.15, .15), .05, .035, .05, "bl_czarna" if i % 3 else "pomarancz", 8, 6) for i in range(18)]; [flame(g, V(x + .10 * math.cos(a), y + .48, z + .10 * math.sin(a)), 1.7 + .5 * (i % 2)) for i, a in enumerate(TAU * k / 5 for k in range(5))]
    for a, sl in ((2.4, "tk_bordo"), (.8, "tk_bordo")):
        d = V(math.cos(a), 0, math.sin(a)); stick = lambda r, up=0.0: V(x, y + .006 + (.76 - r) * 1.15 + up, z) + d * r      # koniec na podłodze, środek oparty o brzeg beczki
        K.tube(g, [stick(.76), stick(.27), stick(-.06)], .007, "drewno_jasne", 7, 3); K.tube(g, [stick(-.04, -.008), stick(.03, .008), stick(.11, -.008)], [.018, .024, .018], sl, 12, 4)
    K.lathe(g, V(x + .62, y, z - .42), [(0, 0), (.15, 0), (.16, .01), (.16, .22), (.15, .23), (0, .23)], "bl_czerwona", 28, 1); [K.lathe(g, V(x + .62, y + h, z - .42), [(.158, 0), (.168, .008), (.158, .016)], "bl_biala", 28, 1) for h in (.004, .21)]; [K.tube(g, [V(x + .52, y + .25, z - .36 - .05 * s), V(x + .76, y + .25 + .02 * s, z - .46 - .05 * s)], .008, "drewno_jasne", 7, 1) for s in (0, 1)]


def picket(g, P, w=.62, h=.44):
    """Transparent na kiju (treść dokleja dom): środek tablicy w (0, 1.55, .03), oparty."""
    K.tube(g, [P(0, 0, 0), P(0, 1.75, 0)], .016, "drewno_jasne", 9, 1); S = boxer(g, P); S(-w / 2, w / 2, 1.55 - h / 2, 1.55 + h / 2, .012, .028, "bl_biala", .006)


def napper(g, P):
    """Śpioch na ławce: spodnie robocze, buty podeszwami do widza, gazeta na twarzy, czapka na brzuchu. Leży wzdłuż X, ławka w y = 0."""
    b, s_ = "tk_granat", "tk_oliwka"; body(g, lambda a, h, c: P(a, .12 + h, c), [(-.38, 0, .06, .10), (-.30, 0, .10, .17), (-.05, .01, .125, .19), (.18, 0, .11, .18), (.30, 0, .09, .16), (.36, 0, .05, .12)], b, 26, .75, 4)
    for s in (-1, 1):
        K.tube(g, [P(.30, .11, s * .08), P(.58, .115 + (.10 if s > 0 else 0), s * .10), P(.88, .09, s * .11)], [.085, .075, .060], b, 16, 5); body(g, lambda a, h, c, s=s: P(.93 + h * .9, .10 + a, s * .115 + c), [(-.06, 0, .045, .045), (0, .0, .055, .050), (.08, .01, .050, .048), (.15, .02, .030, .036)], "sk_braz", 16, .8, 3); K.tube(g, [P(-.26, .15, s * .17), P(-.10, .20, s * .24), P(.06, .25, s * .07)], [.055, .050, .040], s_, 14, 5); g.ball(*P(.09, .26, s * .05), .045, .032, .042, "skora", 14, 9)
    body(g, lambda a, h, c: P(-.30 + a, .13 + h, c), [(-.08, 0, .07, .13), (.02, 0, .115, .185), (.14, 0, .118, .18), (.20, 0, .10, .16)], s_, 24, .75, 3); g.ball(*P(-.54, .13, 0), .135, .115, .115, "skora", 22, 14); n = 12
    for v in (0, 1):                                                       # gazeta jak daszek nad nosem
        K.skin(g, [[P(-.70 + .30 * u, .262 - .55 * abs(c) ** 1.6 + .01 * math.sin(u * 9) + .004 * v, c) for c in np.linspace(-.22, .22, n)] for u in np.linspace(0, 1, 8)], "papier", False, P(-.55, -3 if v else 3, 0))
    [hexa_(g, lambda a, h, c, i=i: P(-.66 + a, .266 - .55 * abs(-.14 + i * .07) ** 1.6 + h, -.14 + i * .07 + c), 0, .20, 0, .002, -.012, .012, "bl_czarna", .0005) for i in range(5)]; K.lathe(g, P(.02, .245, .0), [(.085, .02), (.090, .03), (.075, .06), (.03, .075), (0, .077)], s_, 22, 2); body(g, lambda a, h, c: P(.12 + a, .262 + h, c), [(-.03, 0, .006, .07), (.02, 0, .008, .062), (.05, -.004, .004, .03)], "bl_czarna", 14, .8, 3)


def bust(g, P):
    """Kolumna popiersia: marmur, girlanda, tabliczka; ramiona z klapami i medalami. Szyja w (0, 1.44, 0), przód +Z."""
    K.lathe(g, P(0, 0, 0), [(.25, 0), (.25, .06), (.20, .08), (.185, .12), (.165, .16), (.155, .90), (.175, .93), (.21, .96), (.22, 1.0), (.22, 1.03), (0, 1.03)], "bl_biala", 36, 2); [K.tube(g, [P(.163 * math.cos(a), .18, .163 * math.sin(a)), P(.156 * math.cos(a), .89, .156 * math.sin(a))], .012, "bl_biala", 7, 1) for a in (TAU * i / 14 for i in range(14))]; z = "zloto"
    body(g, lambda a, h, c: P(c, 1.05 + a, h), [(-.02, .0, .10, .13), (.04, 0, .125, .19), (.18, 0, .150, .285), (.28, 0, .125, .25), (.35, 0, .085, .12), (.40, 0, .070, .078)], z, 30, .85, 4)
    for s in (-1, 1):
        hexa_(g, lambda a, h, c, s=s: P(s * (.075 + a) + h * -.12 * s, 1.27 + h, .135 + c - a * .25), -.05, .05, -.11, .11, 0, .018, z, .006); [K.lathe(g, P(s * .17, 1.24 - i * .055, .125 - i * .0), [(.022, 0), (.020, .010), (0, .012)], ("bl_czerwona", "chrom")[i % 2], 14, 1, dirz(P)) for i in range(2)] if s > 0 else None
    hexa_(g, P, -.016, .016, 1.14, 1.34, .145, .165, "bl_czerwona", .006)


def boss_head(g):
    """Złota głowa prezesa: wąs jak kierownica, monokl, zaczes. Szyja w (0, 0, 0), twarz +Z."""
    z = "zloto"; P = lambda a, b, c: V(a, b, c); K.skin(g, K.rings([(V(0, -.02, 0), V(.075, 0, 0), V(0, 0, .07)), (V(0, .05, .01), V(.095, 0, 0), V(0, 0, .095)), (V(0, .12, .02), V(.125, 0, 0), V(0, 0, .120)), (V(0, .22, .01), V(.128, 0, 0), V(0, 0, .125)), (V(0, .31, .0), V(.105, 0, 0), V(0, 0, .105)), (V(0, .355, -.005), V(.05, 0, 0), V(0, 0, .05)), (V(0, .362, -.005), V(.004, 0, 0), V(0, 0, .004))], 30, 4), z, True)
    for s in (-1, 1):
        g.ball(s * .128, .19, .005, .022, .038, .030, z, 14, 9); K.tube(g, [P(0, .118, .148), P(s * .05, .108, .150), P(s * .105, .118, .125), P(s * .150, .155, .100), P(s * .138, .178, .102)], [.017, .021, .017, .011, .005], "bl_czarna", 13, 6); g.ball(s * .050, .215, .112, .026, .022, .018, "bl_biala", 14, 9); g.ball(s * .050, .213, .128, .010, .011, .006, "czarny", 10, 7); K.tube(g, [P(s * .016, .252, .128), P(s * .055, .268, .124), P(s * .095, .252, .098)], [.010, .016, .008], "bl_czarna", 10, 4)
    body(g, lambda a, b, c: P(c, .165 + a, .130 + b), [(-.035, .012, .024, .030), (0, .016, .026, .026), (.045, .004, .016, .018), (.07, 0, .008, .012)], z, 16, .9, 3); K.tube(g, [P(.050 + .034 * math.cos(t), .214 + .034 * math.sin(t), .134) for t in (TAU * i / 18 for i in range(20))], .005, "chrom", 8, 1, None, False); K.tube(g, [P(.084, .205, .130), P(.115, .12, .10), P(.09, .02, .10)], .003, "chrom", 5, 5)
    for i in range(7):                                                     # zaczes na łysinę
        c = -.07 + i * .022; K.tube(g, [P(-.115, .262, c * .8), P(-.05, .345 - abs(c) * .1, c), P(.04, .362 - abs(c) * .12, c + .01), P(.10, .310, c + .02)], [.006, .010, .010, .004], z, 7, 5)


def boss_jaw(g):
    """Broda z dolną wargą; zawias w (0, 0, 0)."""
    body(g, lambda a, b, c: V(c, -.020 + b, a), [(0, 0, .020, .070), (.04, -.002, .026, .064), (.078, -.004, .022, .044), (.094, -.002, .010, .024)], "zloto", 20, .9, 4)


PARTS = {"tryb_duzy": lambda g: wheel(g, .56, .10, 16, "zloto", 6), "tryb_sredni": lambda g: wheel(g, .42, .10, 12, "bl_czerwona", 5, "zloto"), "tryb_maly": lambda g: wheel(g, .30, .10, 9, "tk_zielen", 4, "zloto"), "zamach": lambda g: wheel(g, .60, .13, 26, "bl_czerwona", 6, "zloto"),
         "surowka": blank, "trybik_buzia": cog, "kolo_pasowe": pulley, "tlok": piston, "manometr": needle, "stempel": ram, "platforma": platform, "korba": crank, "szlaban": gate, "prezes_glowa": boss_head, "prezes_broda": boss_jaw}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
