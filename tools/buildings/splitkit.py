"""Klocki domu w trakcie rozwodu (missions.rozwod): wysokie krzesło mediatora, tort przepiłowany na pół, ołtarzyk voodoo, motocykl w połowie różowy,
legowisko psa ze wspólną opieką, talerze, którymi rzucają."""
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
from haunt import candle, cloth, dirz, hexa_
from micro import hexa
from stapl import body, frame
from zookit import eye, paw

TAU = math.tau
HER, HIS = "bl_roz", "bl_niebieska"


def umpire(g, P, her=-1):
    """Krzesło sędziego tenisowego dla mediatora: siedzisko na 1,15 m, drabinka, parasol z reklamówki, pulpit z młotkiem. Taśma idzie wzdłuż z; `her` = po której stronie x jest jej połowa."""
    S = boxer(g, P); w = "drewno_biale"; HR, HS = (HER, HIS) if her < 0 else (HIS, HER)
    for a in (-1, 1):
        for c, z0, z1 in ((1, .40, .20), (-1, -.40, -.18)):
            K.tube(g, [P(a * .34, 0, z0), P(a * .25, 1.12, z1)], [.030, .024], w, 12, 1); K.lathe(g, P(a * .34, 0, z0), [(.040, 0), (.042, .010), (.036, .05), (.030, .055)], HR if a < 0 else HS, 16, 2)
        K.tube(g, [P(a * .255, 1.10, -.18), P(a * .265, 1.50, -.21), P(a * .26, 1.82, -.25)], .020, w, 12, 3); K.tube(g, [P(a * .27, 1.44, -.20), P(a * .285, 1.43, .02), P(a * .275, 1.39, .20), P(a * .25, 1.14, .20)], .018, w, 11, 4); body(g, lambda q, b, c, a=a: P(a * .278 + c, 1.455 + b, q), [(-.17, 0, .008, .020), (-.14, 0, .018, .032), (.12, -.004, .018, .032), (.16, -.01, .008, .020)], HR if a < 0 else HS, 14, .7, 3)
    for i in range(4):
        v = .22 + i * .25; q = .40 - .20 * v / 1.12; S(-.34 + .09 * v / 1.12 - .01, .34 - .09 * v / 1.12 + .01, v - .016, v + .016, q - .035, q + .03, w, .010)
    for v in (.45, .85):
        K.tube(g, [P(-.30, v, -.40 + .22 * v / 1.12), P(.30, v, -.40 + .22 * v / 1.12)], .014, w, 9, 1)
    S(-.29, .29, 1.10, 1.145, -.22, .23, w, .014); body(g, lambda q, b, c: P(q, 1.165 + b, .0 + c), [(-.25, 0, .012, .15), (-.21, 0, .028, .195), (.21, 0, .028, .195), (.25, 0, .012, .15)], "tk_szary", 22, .5, 3)
    for i in range(4):
        S(-.25, .25, 1.36 + i * .125, 1.44 + i * .125, -.225 - i * .010, -.200 - i * .010, w, .008)
    S(.24, .52, 1.475, 1.500, -.06, .24, "drewno_ciemne", .010); K.lathe(g, P(.38, 1.50, .06), [(0, 0), (.045, 0), (.048, .006), (.040, .014), (0, .015)], "drewno_mahon", 20, 2)
    K.tube(g, [P(-.27, 1.10, -.20), P(-.30, 2.35, -.24)], .013, "stal", 9, 1); c = P(-.30, 2.36, -.24); n = 48                                         # parasol: jej i jego połówka
    K.skin(g, [[c + (P(math.cos(t), 0, math.sin(t)) - P(0, 0, 0)) * r + V(0, h - (.030 * (abs(math.sin(4 * t)) ** .5) if r > .5 else 0) * -1, 0) for t in (TAU * (j + .5) / n for j in range(n))] for r, h in ((.01, .10), (.16, .085), (.34, .035), (.50, -.045), (.56, -.10))], lambda i, j: HR if n * .25 <= j < n * .75 else HS, True, c - V(0, .5, 0)); K.tube(g, [c + V(0, .08, 0), c + V(0, .15, 0)], [.012, .004], "zloto", 9, 1)
    for i in range(8):
        t = TAU * i / 8; K.tube(g, [c + V(0, .02, 0), c + (P(math.cos(t), 0, math.sin(t)) - P(0, 0, 0)) * .54 + V(0, -.095, 0)], .004, "stal", 5, 1)


def paddle(g, slot):
    """Tabliczka mediatora na kiju: zawias (dłoń) w (0, 0, 0), tarcza w górę; napis dokleja gra."""
    K.tube(g, [V(0, 0, 0), V(0, .20, 0)], .011, "drewno_jasne", 10, 1); slab(lambda a, b, t: V(a, .30 + b, t), g, [(.125 * math.cos(t), .125 * math.sin(t)) for t in (TAU * i / 14 for i in range(14))], -.010, .010, slot, 2, .004); slab(lambda a, b, t: V(a, .30 + b, t), g, [(.108 * math.cos(t), .108 * math.sin(t)) for t in (TAU * i / 14 for i in range(14))], -.0125, .0125, "bl_biala", 2, .002)


def gavel(g):
    """Młotek mediatora, trzonek od (0, 0, 0) w +Z."""
    K.tube(g, [V(0, 0, 0), V(0, .01, .17)], [.011, .008], "drewno_mahon", 10, 2); K.lathe(g, V(-.050, .012, .185), [(0, 0), (.026, 0), (.030, .008), (.026, .022), (.024, .05), (.026, .078), (.030, .092), (.026, .10), (0, .10)], "drewno_mahon", 20, 2, (1, 0, 0)); [K.lathe(g, V(x, .012, .185), [(.0275, 0), (.0285, .003), (.0275, .006)], "zloto", 20, 1, (1, 0, 0)) for x in (-.030, .024)]


def plate(g):
    """Talerz z serwisu ślubnego, środek w (0, 0, 0), oś Y."""
    K.lathe(g, V(0, -.008, 0), [(0, 0), (.050, 0), (.054, -.004), (.060, .0), (.082, .006), (.118, .020), (.120, .023), (.116, .024), (.082, .011), (.058, .006), (0, .006)], "bl_biala", 32, 2); K.lathe(g, V(0, -.008, 0), [(.110, .0225), (.114, .0240), (.117, .0248)], "zloto", 32, 1)
    for i in range(6):
        t = TAU * i / 6; o = V(.099 * math.cos(t), .0095, .099 * math.sin(t)); [g.ball(*(o + V(.0065 * math.cos(q), 0, .0065 * math.sin(q))), .0045, .002, .0045, HER, 7, 5) for q in (0, 1.57, 3.14, 4.71)]; g.ball(*(o + V(0, .001, 0)), .003, .002, .003, "zolty", 6, 5)


def cake(g, x, z, y):
    """Tort weselny na stoliku, przepiłowany na pół: jej połowa stoi, jego się osunęła; pan młody leży twarzą w kremie, w środku piła."""
    P = frame((x, y, z), 0); cloth(g, frame((x, y + .70, z), 0), .27, .64, "bl_biala", 8, .045, 0, 72, 3, HER); r = random.Random(2)
    K.lathe(g, P(0, .702, 0), [(0, 0), (.21, 0), (.225, .008), (.222, .014), (0, .012)], "zloto", 34, 2)
    for s, sl in ((-1, HER), (1, HIS)):
        tilt = 0 if s < 0 else -.16; o = P(s * .022, .716, 0); E = (lambda a, b, c, s=s, tilt=tilt, o=o: o + V(a * math.cos(tilt) + b * math.sin(-tilt) * 1.0, b * math.cos(tilt) + a * math.sin(tilt), c) + V(.018 if s > 0 else 0, 0, 0))
        for k, (rad, h0, h1) in enumerate(((.175, 0, .12), (.128, .12, .23), (.082, .23, .32))):
            m = 22; arc = [(-math.pi / 2 + math.pi * j / m) for j in range(m + 1)]; ring = lambda q, h: [E(s * q * math.cos(t), h, q * math.sin(t)) for t in arc]
            K.skin(g, [ring(.001, h0), ring(rad, h0), ring(rad + .004, h0 + .01), ring(rad + .003, h1 - .012), ring(rad - .008, h1), ring(.001, h1 + .002)], "bl_biala", False, E(s * -.4, (h0 + h1) / 2, 0)); g.poly([E(0, h0, -rad), E(0, h0, rad), E(0, h1, rad - .008), E(0, h1, -rad + .008)], "@tk_krem", E(-s, 0, 0) - E(0, 0, 0))
            for v in (.33, .66):                                           # przekładki z dżemem
                a = h0 + (h1 - h0) * v; g.soft_hexa([[[E(-s * .002 * q_, a + b * .009, c * (rad - .006)) for c in (-1, 1)] for b in (-1, 1)] for q_ in (0, 1)], "@bl_czerwona", b=.001)
            for j in range(9 - 2 * k):                                     # kleksy kremu
                t = -math.pi / 2 + math.pi * (j + .5) / (9 - 2 * k); q = E(s * (rad + .004) * math.cos(t), h0 + .012, (rad + .004) * math.sin(t)); g.ball(*q, .018, .014, .018, sl, 11, 8); q = E(s * (rad - .012) * math.cos(t), h1 + .004, (rad - .012) * math.sin(t)); g.ball(*q, .012, .012, .012, sl if j % 2 else "bl_biala", 10, 7)
        if s < 0:                                                          # panna młoda triumfuje
            K.lathe(g, E(-.035, .325, 0), [(0, 0), (.030, 0), (.028, .02), (.012, .055), (.016, .075), (.008, .085), (0, .086)], "bl_biala", 18, 3); g.ball(*E(-.035, .421, 0), .014, .015, .014, "skora_twarz", 13, 9); g.ball(*E(-.035, .428, -.004), .016, .013, .015, "drewno_ciemne", 12, 8); [K.tube(g, [E(-.035 + q * .012, .397, 0), E(-.035 + q * .028, .415, .004), E(-.035 + q * .026, .445, .006)], [.005, .0045, .004], "skora_twarz", 7, 3) for q in (-1, 1)]
    q = P(.30, .735, .10); body(g, lambda a, b, c: q + V(a, b, c), [(-.045, 0, .006, .009), (-.02, .002, .012, .018), (.020, .002, .011, .016), (.036, 0, .006, .008)], "bl_czarna", 14, .9, 3); g.ball(*(q + V(.050, .004, 0)), .013, .013, .013, "skora_twarz", 11, 8); K.skin(g, [[q + V(.055 + .040 * math.cos(t) * k, -.014 + h, .034 * math.sin(t) * k) for t in (TAU * j / 16 for j in range(16))] for k, h in ((1, 0), (.9, .008), (.5, .013), (.02, .012))], "bl_biala", True)
    S = boxer(g, P); K.skin(g, [[P(.022 + s * .0015, 1.02 + b, c) for c, b in ((-.30, .035), (.26, .045), (.30, .02), (-.30, -.045 + .0))] for s in (-1, 1)], "stal", True, P(.022, 1.02, 0), True); [K.lathe(g, P(.022, .975, -.29 + i * .0265), [(.007, 0), (0, .016)], "stal", 5, 1, V(0, -1, 0)) for i in range(21)]; hexa(g, *(lambda a, b: (min(a[0], b[0]), max(a[0], b[0])))(P(.006, 0, 0), P(.038, 0, 0)), y + .955, y + 1.085, z - .42, z - .29, "@drewno_jasne", .016)
    g.boxes.append(("Tort", x - .26, x + .26, y, y + 1.0, z - .26, z + .26))


def voodoo(g, f):
    """Ołtarzyk: półka z koronką, lalka męża naszpikowana szpilkami (osobno: doll), świeczki, słój z obrączką, zdjęcie z dorysowanymi rogami."""
    P = lambda a, b, c: f.P(a, b, c); S = boxer(g, P); S(-.32, .32, 1.10, 1.135, .0, .24, "drewno_biale", .010); [K.tube(g, [P(s * .24, 1.10, .02), P(s * .24, .98, .03), P(s * .24, 1.09, .19)], .010, "zloto", 9, 5) for s in (-1, 1)]
    for i in range(11):                                                    # koronka
        a = -.30 + i * .06; K.skin(g, [[P(a + .030 * math.cos(t) * q, 1.105 - .034 * math.sin(t) * q, .243) for t in (math.pi * j / 10 for j in range(11))] for q in (.05, 1)], HER, False, P(a, 1.1, -1))
    o = P(-.24, 1.135, .12); candle(g, o, .12, .022, 2); candle(g, P(.25, 1.135, .13), .07, .026, 5); candle(g, P(-.17, 1.135, .19), .05, .018, 7)
    K.lathe(g, P(.15, 1.135, .10), [(0, 0), (.032, 0), (.036, .008), (.034, .062), (.026, .072)], "sloik", 20, 2); K.tube(g, [P(.15 + .010 * math.cos(t), 1.150 + .010 * math.sin(t), .10) for t in (TAU * i / 14 for i in range(16))], .0026, "zloto", 7, 1, None, False); K.lathe(g, P(.15, 1.206, .10), [(.028, 0), (.030, .006), (.026, .014), (0, .016)], HER, 18, 2)
    S(-.115, .115, 1.42, 1.70, .004, .022, "zloto", .010); S(-.095, .095, 1.44, 1.68, .020, .024, "bl_blekit", .002); g.ball(*P(0, 1.545, .026), .042, .052, .006, "skora_twarz", 20, 13); g.ball(*P(0, 1.590, .027), .043, .020, .006, "drewno_ciemne", 16, 9); K.skin(g, [[P(a * q, 1.455 + b, .0265) for a, b in ((-.075, 0), (.075, 0), (.055, .045), (0, .055), (-.055, .045))] for q in (.02, 1)], HIS, True, P(0, 1.47, 0))
    for s in (-1, 1):
        K.tube(g, [P(s * .022, 1.598, .032), P(s * .034, 1.625, .032), P(s * .026, 1.650, .032)], [.008, .006, .001], "bl_czerwona", 8, 4); K.lathe(g, P(s * .016, 1.552, .031), [(.007, 0), (0, .002)], "czarny", 10, 1, dirz(P))
    K.tube(g, [P(-.028, 1.522, .0315), P(-.010, 1.530, .033), P(.010, 1.530, .033), P(.028, 1.522, .0315)], .0045, "bl_czerwona", 7, 3)


def doll(g):
    """Laleczka z juty w jego krawacie, oś w (0, 0, 0) u spodu, wysokość .22, przód +Z."""
    j = "juta"; K.skin(g, K.rings([(V(0, .02, 0), V(.030, 0, 0), V(0, 0, .022)), (V(0, .05, 0), V(.042, 0, 0), V(0, 0, .030)), (V(0, .10, 0), V(.036, 0, 0), V(0, 0, .026)), (V(0, .125, 0), V(.018, 0, 0), V(0, 0, .016))], 20, 4), j, True); g.ball(0, .165, 0, .044, .046, .038, j, 22, 14)
    for s in (-1, 1):
        K.tube(g, [V(s * .030, .108, 0), V(s * .062, .100, .004), V(s * .084, .112, .008)], [.014, .015, .013], j, 12, 4); K.tube(g, [V(s * .018, .035, 0), V(s * .024, .008, .012), V(s * .026, .002, .040)], [.017, .017, .013], j, 12, 4)
    for a in (-.4, .4):
        [K.tube(g, [V(-.016 + a2, .172 + b1, .037), V(-.016 + a2 + .012, .172 - b1 + .0, .037)], .0022, "czarny", 5, 1) for a2, b1 in ((-.006, .006), (-.006, -.006))] if a < 0 else K.lathe(g, V(.016, .172, .035), [(.009, 0), (.008, .004), (0, .005)], "bl_biala", 12, 2, (0, 0, 1))
    K.tube(g, [V(-.018, .146, .036), V(0, .141, .039), V(.018, .146, .036)], .002, "czarny", 6, 4); [K.tube(g, [V(a, .150, .0375), V(a, .138, .0375)], .0014, "czarny", 4, 1) for a in (-.012, -.004, .004, .012)]
    K.tube(g, [V(0, .122, .026), V(.002, .095, .034), V(0, .066, .034), V(0, .058, .032)], [.004, .007, .010, .002], HIS, 9, 4); [K.tube(g, [V(.018 * math.cos(t), .205 + .004 * math.sin(3 * t), .010 * math.sin(t)), V(.030 * math.cos(t), .222, .018 * math.sin(t))], .0035, "drewno_ciemne", 5, 1) for t in (.3, 1.1, 2.0, 2.8, 4.0, 5.2)]
    for i, (p, d) in enumerate((((.030, .085, .020), (.5, .3, 1)), ((-.028, .055, .024), (-.4, .1, 1)), ((.0, .200, .015), (.1, 1, .4)), ((-.070, .108, .010), (-.3, .8, .6)), ((.020, .030, .026), (.2, -.1, 1)))):
        p, d = V(*p), K.unit(V(*d)); K.tube(g, [p, p + d * .045], .0014, "stal", 5, 1); g.ball(*(p + d * .048), .0062, .0062, .0062, ("bl_czerwona", "zolty", "bl_mieta", HER, "bl_biala")[i], 10, 7)


def moto(g, P):
    """Chopper na nóżce: przód jego (granat, płomienie), tył jej (róż, kokardki, koszyk ze stokrotkami). Przód +Z, koła na ziemi w y = 0."""
    S = boxer(g, P); X = P(1, 0, 0) - P(0, 0, 0)
    for z, r, sl in ((.72, .33, HIS), (-.62, .30, HER)):
        K.tube(g, [P(0, r + (r - .065) * math.cos(t), z + (r - .065) * math.sin(t)) for t in (TAU * i / 40 for i in range(42))], .068, "guma", 16, 1, lambda i: 1 + .02 * (i % 2), False); K.tube(g, [P(0, r + (r - .125) * math.cos(t), z + (r - .125) * math.sin(t)) for t in (TAU * i / 40 for i in range(42))], .022, "chrom", 10, 1, None, False); K.lathe(g, P(-.07, r, z), [(0, 0), (.035, 0), (.042, .02), (.030, .05), (.030, .09), (.042, .12), (.035, .14), (0, .14)], "chrom", 20, 2, X)
        for i in range(9):
            t = TAU * i / 9; K.tube(g, [P(0, r + .035 * math.cos(t), z + .035 * math.sin(t)), P(0, r + (r - .13) * math.cos(t + .15), z + (r - .13) * math.sin(t + .15))], .006, "chrom", 6, 1)
        body(g, lambda a, b, c, r=r, z=z: P(c, r + (r + .035 + b) * math.cos(a), z + (r + .035 + b) * math.sin(a)), [(-1.15 if z < 0 else -.75, 0, .012, .075), (-.6, 0, .016, .090), (0, 0, .018, .095), (.55 if z < 0 else .7, 0, .016, .088), (.75 if z < 0 else .95, 0, .010, .070)], sl, 16, .7, 5)
    for s in (-1, 1):
        K.tube(g, [P(s * .085, .33, .72), P(s * .080, .62, .58), P(s * .070, .98, .40)], [.022, .026, .026], "chrom", 12, 4); K.tube(g, [P(s * .05, .30, -.62), P(s * .09, .36, -.30), P(s * .06, .40, .05)], .020, "bl_czarna", 10, 4)
        K.tube(g, [P(0, 1.00, .38), P(s * .16, 1.10, .36), P(s * .34, 1.16, .22), P(s * .40, 1.12, .08)], .015, "chrom", 11, 6); K.tube(g, [P(s * .385, 1.13, .12), P(s * .41, 1.105, -.02)], [.022, .021], HIS if s > 0 else HER, 14, 1)
        for i in range(5):                                                 # frędzle przy rączkach
            K.tube(g, [P(s * .41, 1.10, -.02), P(s * (.42 + .008 * i), 1.02, -.05 - .01 * i), P(s * (.415 + .012 * i), .90 - .01 * (i % 2), -.05)], [.004, .005, .002], ("bl_roz", "bl_biala", "zolty", "bl_mieta", "bl_roz")[i] if s < 0 else "bl_czarna", 5, 3)
        K.tube(g, [P(s * .16, .36, .02), P(s * .17, .24, -.10), P(s * .165, .20, -.45), P(s * .17, .22, -.92)], [.036, .040, .046, .052], "chrom", 16, 6); K.lathe(g, P(s * .17, .22, -.92), [(.046, 0), (.040, -.01), (0, -.012)], "czarny", 16, 1, -dirz(P))
    K.lathe(g, P(0, .98, .47), [(0, -.10), (.060, -.09), (.095, -.04), (.098, .02), (.090, .035), (.080, .030)], "chrom", 28, 3, dirz(P)); K.lathe(g, P(0, .98, .50), [(.082, 0), (.05, .014), (0, .018)], "swiatlo", 24, 2, dirz(P))
    body(g, lambda a, b, c: P(c, .80 + b, a), [(-.10, -.02, .05, .070), (-.02, .0, .105, .125), (.14, .022, .125, .145), (.28, .030, .095, .110), (.36, .030, .04, .050)], HIS, 26, .95, 5)
    for s in (-1, 1):                                                      # płomienie na baku
        slab(lambda a, b, t, s=s: P(s * (.112 + .030 * max(0, 1 - ((a - .14) / .22) ** 2) ** .5 + t), .82 + b, a), g, [(.31, .0), (.24, .052), (.14, .036), (.05, .068), (.10, .018), (-.02, .022), (.09, -.012), (.02, -.050), (.17, -.036), (.27, -.052)], -.012, .008, "pomarancz", 4, .003)
    S(-.115, .115, .34, .60, -.12, .20, "stal", .020); S(-.15, .15, .28, .40, -.24, .16, "bl_czarna", .030)
    for q, a in ((.10, .5), (-.02, -.5)):                                  # cylindry w V
        d = K.unit(P(0, 1, a) - P(0, 0, 0)); K.lathe(g, P(0, .52, q), [(.075, 0)] + [(r, .02 + i * .014 + k * .007) for i in range(9) for r, k in ((.090, 0), (.072, 1))] + [(.080, .16), (.070, .19), (0, .20)], "chrom", 22, 1, d, False)
    body(g, lambda a, b, c: P(c, .735 + b, a), [(-.66, .16, .030, .070), (-.56, .10, .055, .125), (-.40, .015, .055, .150), (-.22, .0, .050, .145), (-.10, .04, .034, .095), (-.06, .06, .015, .05)], HER, 24, .7, 5); [g.ball(*P(a, .800 + .012 * (z < -.45) + max(0, (-.40 - z)) * .55, z), .012, .009, .012, "zloto", 9, 6) for z in (-.50, -.38, -.26) for a in (-.07, 0, .07)]
    c = lambda a, b, d: P(a, 1.02 + b, .60 + d); K.skin(g, [[c(q * math.copysign(abs(math.cos(t)) ** .6, math.cos(t)) * .15, h, q * math.copysign(abs(math.sin(t)) ** .6, math.sin(t)) * .10) for t in (TAU * j / 24 for j in range(24))] for q, h in ((.02, 0), (.82, 0), (.86, .03), (1.0, .14), (1.06, .15), (1.0, .16), (.86, .10), (.02, .09))], "rattan", True, c(0, .08, 0)); r = random.Random(3)
    for i in range(11):                                                    # stokrotki
        o = c(r.uniform(-.11, .11), .15 + r.uniform(.03, .10), r.uniform(-.07, .07)); K.tube(g, [c(0, .10, 0), o], .004, "tk_zielen", 5, 1); [g.ball(*(o + V(.020 * math.cos(q), .003 * math.sin(3 * q), .020 * math.sin(q))), .012, .004, .008, "bl_biala", 7, 5) for q in (TAU * k / 7 for k in range(7))]; g.ball(*o, .010, .008, .010, "zolty", 9, 6)
    for a, b, z, k in ((.0, 1.05, -.78, 1.3), (.15, .60, -.42, .8), (-.15, .60, -.42, .8)):      # kokardy
        o = P(a, b, z); u = P(1, 0, 0) - P(0, 0, 0) if a == 0 else dirz(P); [body(g, lambda p, q, w, s=s, o=o, u=u, k=k: o + u * s * p * k + V(0, w * k, 0) + np.cross(u, V(0, 1, 0)) * q * k, [(.006, 0, .010, .010), (.045, 0, .018, .034), (.070, 0, .012, .030), (.078, 0, .004, .014)], "bl_biala", 14, .9, 3) for s in (-1, 1)]; g.ball(*o, .016 * k, .018 * k, .016 * k, "bl_biala", 11, 8)
    K.tube(g, [P(0, .82, -.68), P(0, 1.02, -.76)], .010, "chrom", 8, 1); K.tube(g, [P(-.06, .24, -.05), P(-.22, .02, .02)], .014, "chrom", 9, 1)
    g.boxes += [("Motor", *(lambda A, B: (min(A[0], B[0]), max(A[0], B[0]), A[1], A[1] + 1.0, min(A[2], B[2]), max(A[2], B[2])))(P(-.20, 0, -.95), P(.20, 0, 1.05)))]


def dog_bed(g, P, her=-1):
    """Legowisko przecięte taśmą: połowa różowa, połowa granatowa, dwie miski HERS i HIS."""
    HR, HS = (HER, HIS) if her < 0 else (HIS, HER); [K.tube(g, [P(.35 * math.cos(t), .085 - (.035 if abs(t - math.pi / 2 - q) < .4 else 0), .28 * math.sin(t)) for t in np.linspace(a0, a0 + math.pi, 15)], .078, sl, 16, 3) for a0, sl, q in ((math.pi / 2, HR, 9), (-math.pi / 2, HS, 0))]
    body(g, lambda a, b, c: P(a, .045 + b, c), [(-.32, 0, .01, .12), (-.26, 0, .030, .22), (0, .004, .036, .26), (.26, 0, .030, .22), (.32, 0, .01, .12)], "tk_krem", 24, .9, 4)
    for s, sl in ((-1, HR), (1, HS)):
        o = P(s * .58, 0, .06); K.lathe(g, o, [(0, 0), (.105, 0), (.110, .008), (.085, .055), (.075, .055), (.065, .020), (0, .018)], sl, 26, 2); [g.ball(*(o + V(.045 * math.cos(i * 2.4) * math.sqrt(i / 9), .028 + .004 * (i % 3), .045 * math.sin(i * 2.4) * math.sqrt(i / 9))), .013, .010, .013, "tk_braz", 8, 6) for i in range(9)] if s < 0 else K.lathe(g, o, [(0, .040), (.076, .040)], "woda", 20, 1)


def pup_body(g, P, her=-1):
    """Kundelek po środku: siedzi na taśmie, dwie smycze - różowa w lewo, granatowa w prawo. Przód +Z, szyja w (0, .30, .06)."""
    f, w = "tk_krem", "drewno_ciemne"; X = lambda k: P(k, 0, 0) - P(0, 0, 0); Z = dirz(P); K.skin(g, K.rings([(P(0, 0, -.03), X(.10), Z * .12), (P(0, .06, -.04), X(.125), Z * .145), (P(0, .16, .0), X(.10), Z * .11), (P(0, .26, .045), X(.070), Z * .072), (P(0, .31, .060), X(.050), Z * .052)], 26, 4), lambda i, j: w if (i in range(3, 9) and 15 <= j <= 21) else f, True)
    for s in (-1, 1):
        K.tube(g, [P(s * .040, .22, .075), P(s * .050, .12, .118), P(s * .050, .03, .128)], [.030, .029, .024], f, 13, 4); body(g, lambda a, b, c, s=s: P(s * .050 + c, .018 + b, .135 + a), [(-.025, 0, .013, .020), (.015, .002, .018, .027), (.042, 0, .010, .018)], "bl_biala", 14, .95, 3); body(g, lambda a, b, c, s=s: P(s * .105 + c, .042 + b, -.01 + a), [(-.10, .012, .036, .025), (-.02, .026, .062, .042), (.06, 0, .038, .040), (.105, -.018, .016, .026)], f, 16, 1.0, 4)
        K.lathe(g, P(0, .295 + .012 * s, .055), [(.062, -.007), (.066, 0), (.062, .007)], HER if s == her else HIS, 26, 2); K.tube(g, [P(s * .062, .295 + .012 * s, .055), P(s * .20, .16, .07), P(s * .40, .03, .10), P(s * .70, .014, .02), P(s * .95, .012, .10)], .0065, HER if s == her else HIS, 8, 6)
    K.tube(g, [P(0, .05, -.17), P(.03, .13, -.22), P(.05, .20, -.19)], [.026, .024, .008], w, 12, 5)


def pup_head(g):
    """Głowa kundelka (szyja w (0, 0, 0), przód +Z): łata na oku, jedno ucho stoi, drugie nie, wielkie smutne oczy."""
    f, w = "tk_krem", "drewno_ciemne"; K.skin(g, K.rings([(V(0, -.01, -.005), V(.045, 0, 0), V(0, 0, .045)), (V(0, .035, .005), V(.078, 0, 0), V(0, 0, .072)), (V(0, .085, .005), V(.088, 0, 0), V(0, 0, .078)), (V(0, .130, -.004), V(.066, 0, 0), V(0, 0, .060)), (V(0, .153, -.008), V(.004, 0, 0), V(0, 0, .004))], 28, 4), lambda i, j: w if 1 <= j <= 6 and 5 <= i <= 12 else f, True)
    body(g, lambda a, b, c: V(c, .050 + b, .055 + a), [(-.03, .004, .030, .042), (.02, .0, .034, .040), (.055, -.002, .028, .032), (.075, 0, .012, .018)], "bl_biala", 20, .95, 4); g.ball(0, .072, .128, .017, .013, .011, "czarny", 14, 9); K.tube(g, [V(-.022, .032, .118), V(0, .026, .126), V(.022, .032, .118)], .0028, "czarny", 7, 4)
    for s in (-1, 1):
        eye(g, V(s * .036, .092, .066), (s * .15, .25, 1), .0225); K.tube(g, [V(s * .014, .128, .064), V(s * .036, .126, .072), V(s * .058, .112, .062)], [.003, .0065, .003], w if s > 0 else "tk_braz", 8, 4)
    K.tube(g, [V(.050, .130, -.01), V(.082, .175, -.005), V(.090, .225, .0)], [.030, .024, .004], w, 13, 5); K.tube(g, [V(-.050, .135, -.01), V(-.092, .155, .0), V(-.115, .115, .012), V(-.112, .070, .018)], [.026, .028, .026, .006], "tk_braz", 13, 6)


PARTS = {"tabl_jej": lambda g: paddle(g, HER), "tabl_jego": lambda g: paddle(g, HIS), "mlotek_sad": gavel, "talerz": plate, "laleczka": doll, "psiak_glowa": pup_head}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
