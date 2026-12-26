"""Klocki domu pogrzebowego LAST STOP (missions_special.pogrzebowy): ławy, mównica z guzikiem, organy, stojąca trumna, sklepik z żałobą, bufet, cmentarzyk pokazowy, osprzęt karawanu."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
import villa as VL
from club import boxer
from micro import garment, hexa
from stapl import body, frame

TAU = math.tau


def slab(P, g, outline, t0, t1, slot, k=4, bevel=.012):
    """Deska wycięta wyrzynarką: obły obrys (a, b) o grubości t0..t1; P(a, b, t)."""
    q = K.cat([(*p, 0) for p in outline], k, True)[:, :2]; c = q.mean(0); r = np.linalg.norm(q - c, axis=1).mean(); e = 1 - bevel / r
    K.skin(g, [[P(*(c + (p - c) * s), t) for p in q] for s, t in ((.01, t0), (e, t0), (1, t0 + bevel), (1, t1 - bevel), (e, t1), (.01, t1))], slot, True, P(*c, (t0 + t1) / 2))


# --- sala ----------------------------------------------------------------------------------------------------

def pew(g, x, z0, z1, y, seed=0):
    """Ława przodem do zachodu: boki wycięte w falę, pikowane poduchy, półka ze śpiewnikami i tym, co kto zostawił."""
    r = random.Random(seed); wood = "drewno_mahon"
    for z in (z0, z1):
        P = lambda a, b, t, z=z: V(x + a, y + b, z + t); slab(P, g, [(-.27, 0), (.24, 0), (.27, .12), (.20, .42), (.24, .72), (.33, .92), (.30, 1.00), (.20, 1.01), (.13, .92), (.10, .74), (.02, .66), (-.16, .66), (-.25, .60), (-.24, .48), (-.17, .36), (-.24, .14)], -.032, .032, wood)
        for s in (-1, 1):
            K.lathe(g, V(x + .235, y + .945, z + s * .030), [(.050, 0), (.050, .010), (.034, .016), (.030, .010), (0, .014)], "zloto", 20, 2, (0, 0, s)); K.lathe(g, V(x - .02, y + .33, z + s * .030), [(.085, 0), (.085, .007), (.066, .012), (.060, .006), (0, .008)], "drewno_ciemne", 24, 2, (0, 0, s))
    L0, L1 = z0 + .03, z1 - .03; n = max(2, round((L1 - L0) / .62)); w = (L1 - L0) / n
    hexa(g, x - .23, x + .19, y + .37, y + .42, L0, L1, "@" + wood, .010); hexa(g, x - .215, x - .185, y + .27, y + .38, L0, L1, "@" + wood, .006)
    for i in range(n):                                                     # poduchy: każda trochę inaczej wygnieciona
        c = L0 + w * (i + .5); d = r.uniform(-.006, .006); body(g, lambda a, b, t: V(x - .02 + t, y + .465 + b + d, c + a), [(-w / 2 + .010, 0, .018, .150), (-w / 2 + .040, .002, .046, .185), (0, -.006 + d, .044, .190), (w / 2 - .040, .002, .046, .185), (w / 2 - .010, 0, .018, .150)], "sk_bordo", 22, .5, 3)
        for a in (-.25, .25):
            g.ball(x - .02, y + .505 + d, c + a * w, .011, .006, .011, "zloto", 9, 6)
        Q = lambda u, v, t: V(x + .125 + .105 * (v - .50) / .42 + t, y + v, c + u); g.soft_hexa([[[Q(u, v, t) for t in (-.012, .022)] for v in (.44, .92)] for u in (-w / 2 + .004, w / 2 - .004)], "@" + wood, b=.010); g.soft_hexa([[[Q(u, v, t) for t in (-.026, -.008)] for v in (.52, .84)] for u in (-w / 2 + .055, w / 2 - .055)], "@drewno_ciemne", b=.012)
        g.soft_hexa([[[Q(u, v, t) for t in (.018, .036)] for v in (.52, .84)] for u in (-w / 2 + .055, w / 2 - .055)], "@drewno_ciemne", b=.012)
    K.tube(g, [V(x + .245, y + .945, L0), V(x + .245, y + .955, (L0 + L1) / 2), V(x + .245, y + .945, L1)], .030, wood, 14, 4); hexa(g, x + .225, x + .335, y + .60, y + .618, L0, L1, "@drewno_ciemne", .005); hexa(g, x + .322, x + .336, y + .61, y + .665, L0, L1, "@drewno_ciemne", .004)
    for i in range(4 + seed % 2):                                          # śpiewniki
        z = L0 + .12 + i * (L1 - L0 - .24) / 4 + r.uniform(-.03, .03); t = r.uniform(-.25, .25); P = frame((x + .275, y + .62, z), 90, 1, math.degrees(t) * .4); S = boxer(g, P); c = r.choice(("tk_granat", "tk_bordo", "tk_zielen", "tk_fiolet")); S(-.055, .055, 0, .145, -.018, .018, c, .004); S(-.050, .050, .004, .141, -.013, .013, "papier", .001); S(-.018, .018, .070, .110, -.0195, .0195, "zloto", .001)
    z = L0 + (L1 - L0) * (.32 + .1 * (seed % 3)); k = seed % 4; o = V(x + .02, y + .515, z)
    if k == 0:                                                             # chusteczki
        S = boxer(g, frame(o, 20)); S(-.11, .11, 0, .07, -.055, .055, "bl_blekit", .008); S(-.05, .05, .067, .073, -.018, .018, "bl_biala", .002); K.skin(g, [[o + V(q * math.cos(t) * (1 + .3 * math.sin(3 * t)), .07 + h, q * .7 * math.sin(t)) for t in (TAU * j / 14 for j in range(14))] for q, h in ((.030, 0), (.042, .035), (.050, .070), (.020, .060), (.002, .050))], "bl_biala", True, o)
    elif k == 1:                                                           # popcorn
        K.lathe(g, o, [(0, 0), (.045, 0), (.062, .13), (.058, .13), (0, .10)], "bl_czerwona", 24, 1); [g.soft_hexa([[[o + V((rr := .046 + .0165 * (.02 + .10 * b) / .13 * 1.0 + .0025 * c) * math.cos(t + .11 * a), .02 + .10 * b, rr * math.sin(t + .11 * a)) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@bl_biala", b=.001) for t in (TAU * i / 7 for i in range(7))]
        for i in range(26):
            a, q = r.uniform(0, TAU), .052 * math.sqrt(r.random()); g.ball(*(o + V(q * math.cos(a), .125 + r.uniform(0, .025), q * math.sin(a))), .012, .010, .012, r.choice(("tk_krem", "bl_biala", "zolty")), 7, 5)
    elif k == 2:                                                           # kapelusz
        K.skin(g, [[o + V(q * math.cos(t), h + (.012 * math.sin(2 * t) if q > .12 else 0), q * 1.12 * math.sin(t)) for t in (TAU * j / 30 for j in range(30))] for q, h in ((.150, .004), (.153, .010), (.110, .016), (.088, .020), (.084, .085), (.055, .098), (.020, .086), (.002, .085))], "bl_czarna", True, o); K.lathe(g, o + V(0, .022, 0), [(.089, 0), (.087, .022)], "tk_fiolet", 30, 1, (0, 1, 0), False)
    else:                                                                  # telefon i lizak
        S = boxer(g, frame(o, 35)); S(-.036, .036, 0, .010, -.072, .072, "bl_czarna", .004); S(-.031, .031, .0095, .011, -.064, .064, "neon_cyjan", .001)
    g.boxes += [("Lawa", x - .24, x + .20, y, y + .50, z0 - .03, z1 + .03), ("LawaOparcie", x + .10, x + .33, y, y + .96, z0 - .03, z1 + .03)]


def lectern(g, P):
    """Mównica: rzeźbiony słup, pochylony pulpit, bukiet mikrofonów i wielki guzik CUE. Mówca stoi po stronie -Z, publiczność po +Z."""
    S = boxer(g, P); S(-.30, .30, 0, .07, -.24, .24, "drewno_ciemne", .018); S(-.25, .25, .06, .12, -.20, .20, "drewno_mahon", .014)
    for s in (-1, 1):
        slab(lambda a, b, t, s=s: P(s * .20 + t, b, a), g, [(-.15, .11), (.15, .11), (.17, .40), (.11, .66), (.19, .94), (.20, 1.02), (-.18, 1.02), (-.17, .90), (-.10, .60), (-.17, .34)], -.022, .022, "drewno_mahon")
    S(-.19, .19, .11, 1.00, .06, .13, "drewno_mahon", .012); S(-.15, .15, .20, .56, .125, .140, "drewno_ciemne", .010); S(-.15, .15, .62, .92, .125, .140, "drewno_ciemne", .010); K.lathe(g, P(0, .77, .138), [(.105, 0), (.110, .010), (.085, .018), (.080, .010), (0, .013)], "zloto", 30, 2, P(0, 0, 1) - P(0, 0, 0)); K.tube(g, [P(-.045, .75, .154), P(0, .725, .156), P(.045, .75, .154)], .008, "drewno_ciemne", 8, 4); [g.ball(*P(s * .030, .800, .153), .010, .013, .006, "drewno_ciemne", 8, 6) for s in (-1, 1)]          # smutna buźka? nie: uśmiecha się
    T = lambda a, b, d: P(a, 1.03 + (b + .22) * .36 + d * .94, b * .94 - d * .33 + .0); Q = boxer(g, T); Q(-.34, .34, -.24, .24, -.016, .022, "drewno_ciemne", .012); Q(-.33, .33, -.245, -.205, .015, .046, "drewno_mahon", .008); Q(-.22, .06, -.17, .19, .022, .026, "papier", .002); Q(-.20, .08, -.16, .18, .026, .029, "papier", .002); [Q(-.17, .05 - .05 * (i % 3 == 2), .13 - i * .036, .136 - i * .036, .0288, .0296, "czarny", .0002) for i in range(8)]
    c = T(.20, -.02, .022); N = T(0, 0, 1) - T(0, 0, 0); K.lathe(g, c, [(.088, 0), (.090, .012), (.074, .020), (.070, .014)], "stal", 30, 2, N); K.lathe(g, c, [(.062, .010), (.062, .040), (.050, .052), (0, .056)], "bl_czerwona", 28, 3, N)          # guzik
    for i, (a, b, h, sl) in enumerate(((-.06, .20, .30, "bl_czarna"), (.06, .21, .25, "bl_czarna"), (.0, .20, .37, "zloto"))):
        o = T(a, b, .02); e = P(a * .5, 1.17 + h, .02 + .03 * i); K.tube(g, [o, o + V(0, h * .4, 0), (o + e) / 2 + V(0, h * .22, 0), e], .008, "bl_czarna", 8, 5); D = K.unit(P(0, .15, -1) - P(0, 0, 0)); K.lathe(g, e - D * .03, [(.012, 0), (.020, .02), (.026, .05), (.030, .075), (.026, .10), (0, .112)], "stal", 16, 3, D); K.lathe(g, e - D * .03, [(.021, .02), (.031, .068), (.024, .072)], ("bl_czerwona", "bl_niebieska", "zolty")[i], 16, 2, D)
    K.lathe(g, P(-.27, 1.10, .13), [(0, 0), (.026, 0), (.032, .10), (.029, .10), (.024, .008), (0, .006)], "sloik", 16, 1); K.lathe(g, P(-.27, 1.10, .13), [(0, .010), (.0245, .010), (.028, .062), (0, .063)], "woda", 14, 1)


def cue_frame(g, x, y, z, w=1.62, h=.42, c=3.75):
    """Skrzynka tablicy dla publiczności: czarne pudło, złota rama z żarówkami, dwa łańcuchy do sufitu. Tablica twarzą na wschód."""
    hexa(g, x - .065, x + .065, y - h / 2, y + h / 2, z - w / 2, z + w / 2, "@bl_czarna", .016)
    for s in (-1, 1):
        for a, b, u, v in ((z - w / 2 - .02, z + w / 2 + .02, y + h / 2 - .03, y + h / 2 + .02), (z - w / 2 - .02, z + w / 2 + .02, y - h / 2 - .02, y - h / 2 + .03), (z - w / 2 - .02, z - w / 2 + .03, y - h / 2, y + h / 2), (z + w / 2 - .03, z + w / 2 + .02, y - h / 2, y + h / 2)):
            hexa(g, *sorted((x + s * .045, x + s * .080)), u, v, a, b, "@zloto", .008)
        for i in range(11):
            for v in (-1, 1):
                g.ball(x + s * .084, y + v * (h / 2 - .004), z - w / 2 + .05 + (w - .10) * i / 10, .012, .015, .015, "swiatlo", 9, 6)
        P = [V(x, y + h / 2 + .01 + i * .045, z + s * w * .36) for i in range(int((c - y - h / 2) / .045) + 1)]
        for i, p in enumerate(P[:-1]):
            K.tube(g, [p + (V(.011 * math.cos(t), .022 + .028 * math.sin(t), 0) if i % 2 else V(0, .022 + .028 * math.sin(t), .011 * math.cos(t))) for t in (TAU * j / 10 for j in range(12))], .0035, "zloto", 5, 1, None, False)


def organ_console(g, P):
    """Kontuar organów: trzy klawiatury schodkami, registry jak korki od wanny, pedały, świecznik, nuty i ława."""
    S = boxer(g, P); S(-.62, .62, 0, .66, -.30, .02, "drewno_mahon", .018); S(-.66, .66, 0, .06, -.33, .06, "drewno_ciemne", .012)
    for s in (-1, 1):
        slab(lambda a, b, t, s=s: P(s * .64 + t, b, a), g, [(-.32, 0), (.10, 0), (.12, .10), (.06, .50), (.26, .74), (.30, .84), (.20, .92), (.0, 1.02), (-.08, 1.30), (-.30, 1.34)], -.026, .026, "drewno_mahon")
    S(-.62, .62, .64, 1.30, -.30, -.16, "drewno_mahon", .012); S(-.66, .66, 1.29, 1.35, -.33, -.10, "drewno_ciemne", .014)
    for r_ in range(3):
        v, d = .74 + r_ * .085, .22 - r_ * .125; S(-.61, .61, v - .06, v, d - .16, d + .02, "drewno_ciemne", .006); n = 21; w = 1.04 / n
        for i in range(n):
            u = -.52 + w * i; S(u + .0015, u + w - .0015, v, v + .020, d - .125, d + .010, "bl_biala", .004)
            if i % 7 not in (2, 6):
                S(u + w * .70, u + w * 1.30, v + .018, v + .036, d - .125, d - .045, "bl_czarna", .004)
    for s in (-1, 1):                                                      # registry
        for i in range(3):
            for j in range(3):
                o = P(s * (.30 + i * .105), 1.03 + j * .085, -.158); D = P(0, 0, 1) - P(0, 0, 0); K.lathe(g, o, [(.008, 0), (.008, .030), (.024, .036), (.026, .046), (.020, .052), (0, .053)], "bl_biala" if (i + j) % 3 else "bl_czerwona", 14, 2, D)
    S(-.20, .20, 1.02, 1.05, -.16, -.10, "drewno_ciemne", .006); g.soft_hexa([[[P(a, 1.05 + b * .25, -.12 - b * .04 + c * .006) for c in (0, 1)] for b in (0, 1)] for a in (-.17, .17)], "@papier", b=.002)
    for i in range(5):
        S(-.15, .15, 1.09 + i * .042, 1.0915 + i * .042, -.118 - i * .0066, -.1105 - i * .0066, "czarny", .0002)
        for k in range(4):
            g.ball(*P(-.12 + k * .075 + .01 * (i % 2), 1.096 + i * .042 + .008 * ((i + k) % 3), -.111 - i * .0066), .008, .006, .003, "czarny", 7, 5)
    for i in range(9):                                                     # pedały
        S(-.42 + i * .105 - .030, -.42 + i * .105 + .030, .07, .095, -.02, .34, "drewno_jasne" if i % 3 else "drewno_ciemne", .008)
    for s in (-1, 1):                                                      # świece na skrzyni
        o = P(s * .50, 1.35, -.20); K.lathe(g, o, [(0, 0), (.055, 0), (.058, .008), (.018, .016), (.014, .05), (.030, .056), (.026, .062), (0, .060)], "zloto", 20, 2); K.lathe(g, o, [(.020, .058), (.021, .17), (.017, .175), (0, .172)], "wosk", 14, 1); K.lathe(g, o + V(0, .178, 0), [(.004, 0), (.013, .016), (.008, .036), (0, .052)], "swiatlo", 10, 3)
    L = boxer(g, lambda a, b, c: P(a, b, .62 + c)); L(-.40, .40, .40, .45, -.15, .15, "drewno_mahon", .012); body(g, lambda a, b, c: P(a, .475 + b, .62 + c), [(-.39, 0, .012, .11), (-.35, 0, .034, .145), (.35, 0, .034, .145), (.39, 0, .012, .11)], "sk_bordo", 20, .5, 3); [slab(lambda a, b, t, s=s: P(s * .34 + t, b, .62 + a), g, [(-.15, 0), (.15, 0), (.11, .16), (.14, .41), (-.14, .41), (-.11, .16)], -.018, .018, "drewno_mahon", 3, .008) for s in (-1, 1)]


def pipe(g, slot):
    """Piszczałka wysokości 1 (skalowana w pionie): stożkowa stopa, warga, korpus, wywinięty brzeg."""
    K.lathe(g, V(0, 0, 0), [(0, 0), (.016, 0), (.020, .010), (.060, .115), (.062, .130), (.060, .145), (.060, .960), (.066, .975), (.069, .990), (.066, 1.0), (.055, .998), (.053, .96), (0, .955)], slot, 26, 2); f = Facade(g, V(0, 0, .0585), V(0, 0, 1), 1, 0, 1, "@czarny"); F.rb(f, -.030, .030, .150, .172, -.002, .004, "@czarny", .002); F.rb(f, -.036, .036, .172, .184, -.004, .010, "@" + slot, .003)
    for v in (.32, .72):
        K.lathe(g, V(0, v, 0), [(.0602, 0), (.0630, .003), (.0630, .009), (.0602, .012)], slot, 26, 1)


def easel(g, P, w=.62, h=.74):
    """Sztaluga z portretem w grubej złotej ramie, czarna szarfa; obraz dokłada dom na wysokości .62."""
    for s in (-1, 1):
        K.tube(g, [P(s * .30, 0, .14), P(s * .05, 1.62, -.06)], .018, "drewno_mahon", 10, 1)
    K.tube(g, [P(0, 0, -.42), P(0, 1.50, -.08)], .016, "drewno_mahon", 10, 1); S = boxer(g, P); S(-.36, .36, .53, .57, .01, .13, "drewno_mahon", .010); Q = boxer(g, lambda a, b, c: P(a, .57 + b, .055 - b * .07 + c)); Q(-w / 2, w / 2, 0, h, -.005, .015, "drewno_ciemne", .004)
    for a, b, c, d in ((-w / 2 - .06, w / 2 + .06, h - .01, h + .055), (-w / 2 - .06, w / 2 + .06, -.0, .055), (-w / 2 - .06, -w / 2 + .005, 0, h + .05), (w / 2 - .005, w / 2 + .06, 0, h + .05)):
        Q(a, b, c, d, .0, .045, "zloto", .016)
    for a, b in ((-1, 0), (1, 0), (-1, 1), (1, 1)):
        o = P(a * (w / 2 + .03), .57 + .025 + b * h, .055 - b * h * .07 + .045); g.ball(*o, .036, .036, .018, "zloto", 14, 9)
    return lambda u, v, d: P(u, .57 + v, .055 - v * .07 + .016 + d)


def bouquet(g, x, z, y, k=1.0, seed=1):
    """Kosz lilii i róż na złotej nodze (zwykłe materiały, jak rośliny w willi)."""
    r = random.Random(seed); K.lathe(g, V(x, y, z), [(0, 0), (.13 * k, 0), (.14 * k, .015), (.03 * k, .035), (.022 * k, .30 * k), (.05 * k, .34 * k), (.14 * k, .46 * k), (.17 * k, .56 * k), (.18 * k, .575 * k), (.16 * k, .575 * k), (0, .52 * k)], "zloto", 28, 3); t = y + .56 * k
    for i in range(34):
        a, e = r.uniform(0, TAU), r.uniform(.25, 1.3); D = V(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)); VL.leaf(g, V(x, t, z) + D * .04, D, r.uniform(.26, .42) * k, .040 * k, "tk_zielen" if i % 3 else "tk_oliwka", .35)
    for i in range(20):
        a = i * 2.39996; h = 1 - (i + .5) / 20 * .86; q = math.sqrt(1 - h * h); D = V(q * math.cos(a), h, q * math.sin(a)); p = V(x, t + .02, z) + D * V(.25, .30, .25) * k
        if i % 3 == 0:                                                     # lilia
            A = K.unit(np.cross(D, (.3, 1, .2))); B = np.cross(D, A)
            for j in range(6):
                u = TAU * j / 6; K.strand(g, p, D * .9 + A * math.cos(u) + B * math.sin(u), .13 * k, .032 * k, "bl_biala", -.10, None, 3, .25)
            [K.tube(g, [p, p + (D + (A * math.cos(u) + B * math.sin(u)) * .25) * .09 * k], .003, "zolty", 4, 1) for u in (0, 2.1, 4.2)]
        else:
            VL.rose(g, p, D, r.uniform(.060, .078) * k, r.choice(("tk_fiolet", "bl_biala", "tk_bordo", "tk_lila")))


def gift_shop(g, f, w=1.95):
    """Sklepik z żałobą: ścianka z haczykami, koszulki, kubki, piankowy palec, Gary z kiwającą głową, kule ze śniegiem i kasa."""
    F.rb(f, -w / 2, w / 2, .02, 2.20, 0, .035, "@tk_fiolet", .010)
    for a, b, c, d in ((-w / 2 - .05, w / 2 + .05, 2.18, 2.26), (-w / 2 - .05, -w / 2 + .01, 0, 2.2), (w / 2 - .01, w / 2 + .05, 0, 2.2)):
        F.rb(f, a, b, c, d, 0, .08, "@drewno_mahon", .012)
    for v in (.42, .84, 1.22):
        F.rb(f, -w / 2, w / 2, v - .035, v, .02, .36, "@drewno_mahon", .010); F.rb(f, -w / 2, w / 2, v, v + .035, .345, .362, "@zloto", .005)
    F.rb(f, -w / 2, w / 2, .02, .10, .0, .34, "@drewno_ciemne", .010); r = random.Random(5)
    for i, sl in enumerate(("bl_czarna", "bl_biala", "tk_bordo")):              # koszulki
        o = f.P(-.62 + i * .44, 2.05, .10); garment(g, o, f.u, f.n, "koszulka", sl, .95); K.tube(g, [f.P(-.62 + i * .44, 2.08, .03), f.P(-.62 + i * .44, 2.09, .12)], .006, "chrom", 7, 1)
    c = f.P(.70, 1.24, .19); B = lambda a, b, d: c + f.u * a + V(0, b, 0) + f.n * d                      # piankowy palec
    body(g, lambda a, b, d: B(d, a, b), [(0, 0, .035, .065), (.03, 0, .055, .085), (.16, 0, .058, .105), (.24, 0, .054, .100), (.29, 0, .035, .070)], "bl_roz", 22, .7, 4); body(g, lambda a, b, d: B(-.030 + d, .26 + a, b), [(0, 0, .046, .040), (.18, 0, .042, .038), (.25, 0, .034, .032), (.29, 0, .014, .014)], "bl_roz", 18, .8, 3); [g.ball(*B(.030 + i * .040, .262, .030), .026, .030, .034, "bl_roz", 12, 8) for i in range(2)]; K.tube(g, [B(-.02, .11, .064), B(.0, .13, .066), B(.0, .05, .064)], .009, "bl_czarna", 7, 1); K.tube(g, [B(-.025, .05, .064), B(.028, .05, .064)], .009, "bl_czarna", 7, 1)
    for i in range(5):                                                     # kubki
        o = f.P(-.86 + i * .20, .84, .20 + .03 * (i % 2)); sl = ("bl_biala", "bl_czarna", "tk_fiolet", "bl_biala", "bl_roz")[i]; K.lathe(g, o, [(0, 0), (.040, 0), (.046, .008), (.046, .105), (.041, .105), (.040, .012), (0, .010)], sl, 22, 2); K.tube(g, [o + f.u * .044 + V(0, .085, 0), o + f.u * .080 + V(0, .080, 0), o + f.u * .080 + V(0, .032, 0), o + f.u * .044 + V(0, .026, 0)], .008, sl, 8, 4); s = -1 if i % 2 else 1; q = o + f.n * .046 + V(0, .055, 0); K.tube(g, [q - f.u * .016 - V(0, .004 * s, 0), q - V(0, .012 * s, 0), q + f.u * .016 - V(0, .004 * s, 0)], .003, "czarny" if sl != "bl_czarna" else "bl_biala", 5, 3); [g.ball(*(q + f.u * e * .012 + V(0, .018, 0)), .004, .005, .003, "czarny" if sl != "bl_czarna" else "bl_biala", 6, 4) for e in (-1, 1)]
    for i in range(4):                                                     # Gary z kiwającą głową
        o = f.P(.24 + i * .185, .84, .20); K.lathe(g, o, [(0, 0), (.050, 0), (.052, .014), (0, .016)], "bl_czarna", 20, 1); body(g, lambda a, b, d: o + V(0, .016 + a, 0) + f.n * b + f.u * d, [(0, 0, .024, .030), (.03, 0, .036, .042), (.075, 0, .030, .038), (.09, 0, .012, .016)], "bl_biala", 16, .9, 3); h = o + V(.004 * math.sin(i * 2), .150, 0); g.ball(*h, .046, .050, .044, "skora_twarz", 18, 12); K.lathe(g, o + V(0, .100, 0), [(.010, 0), (.007, .010), (.010, .020)], "chrom", 8, 1)
        K.tube(g, [h + f.n * .044 - f.u * .024 - V(0, .014, 0), h + f.n * .050 - V(0, .006, 0), h + f.n * .044 + f.u * .024 - V(0, .014, 0)], .009, "bl_czarna", 8, 4); g.ball(*(h + f.n * .046 + V(0, .004, 0)), .010, .011, .012, "skora_twarz", 9, 7); [g.ball(*(h + f.n * .041 + f.u * e * .016 + V(0, .014, 0)), .007, .008, .005, "bl_biala", 8, 6) for e in (-1, 1)]; [g.ball(*(h + f.n * .0455 + f.u * e * .016 + V(0, .013, 0)), .003, .004, .003, "czarny", 6, 4) for e in (-1, 1)]; [K.strand(g, h + V(0, .040, 0) + f.u * e * .024, V(0, .3, 0) + f.u * e, .036, .014, "bl_czarna", .5, None, 4, .5) for e in (-1, 1)]
    for i in range(6):                                                     # kule ze śniegiem i nagrobkiem
        o = f.P(-.80 + i * .30, .42, .19); K.lathe(g, o, [(0, 0), (.050, 0), (.054, .010), (.046, .030), (0, .032)], "drewno_mahon", 22, 2); K.lathe(g, o + V(0, .030, 0), [(.036, 0), (.050, .022), (.054, .050), (.040, .086), (.016, .100), (0, .102)], "sloik", 22, 3); K.lathe(g, o + V(0, .030, 0), [(.040, .004), (.030, .012), (0, .016)], "bl_biala", 16, 2); slab(lambda a, b, t: o + f.u * a + V(0, .040 + b, 0) + f.n * t, g, [(-.018, 0), (.018, 0), (.018, .030), (0, .044), (-.018, .030)], -.005, .005, "kamien", 3, .003); [g.ball(*(o + V(r.uniform(-.03, .03), r.uniform(.06, .11), r.uniform(-.02, .02))), .003, .003, .003, "bl_biala", 5, 4) for _ in range(9)]
    for i in range(7):                                                     # pluszaki: małe trumienki z oczami
        o = f.P(-.84 + i * .27, .11, .20); sl = ("bl_roz", "bl_mieta", "tk_musztarda", "tk_lila")[i % 4]; slab(lambda a, b, t: o + f.u * a + V(0, b, 0) + f.n * t, g, [(-.040, .0), (.040, 0), (.075, .15), (.045, .215), (-.045, .215), (-.075, .15)], -.040, .040, sl, 4, .024); [g.ball(*(o + f.u * e * .022 + V(0, .145, 0) + f.n * .040), .010, .012, .006, "czarny", 9, 6) for e in (-1, 1)]; K.tube(g, [o + f.u * a + V(0, b, 0) + f.n * .041 for a, b in ((-.014, .115), (0, .108), (.014, .115))], .003, "czarny", 5, 3)


def buffet(g, x0, x1, z0, z1, y, h=.78):
    """Bufet: obrus w fałdach, tort-trumna, wieża kanapek, krewetki, poncz z czaszką, babeczki-nagrobki, skarbonka."""
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2; n = 96; se = lambda t: math.copysign(abs(t) ** .22, t)
    K.skin(g, [[V(cx + (w * q + a * math.sin(t * 15 + .4)) * se(math.cos(t)), y + v, cz + (d * q + a * math.sin(t * 15 + .4)) * se(math.sin(t))) for t in (TAU * j / n for j in range(n))] for q, v, a in ((1.05, .02, .022), (1.04, .30, .018), (1.02, h - .08, .007), (1.005, h - .012, .0), (.985, h, 0), (.5, h, 0), (.01, h, 0))], "bl_biala", True, V(cx, y + .4, cz)); K.skin(g, [[V(cx + (w * q + a * math.sin(t * 15 + .4)) * se(math.cos(t)), y + v, cz + (d * q + a * math.sin(t * 15 + .4)) * se(math.sin(t))) for t in (TAU * j / n for j in range(n))] for q, v, a in ((1.052, .05, .022), (1.056, .065, .022), (1.052, .085, .022))], "zloto", True, V(cx, y + .07, cz))
    T = y + h; o = V(cx - .05, T, cz + .02); K.lathe(g, o, [(0, 0), (.09, 0), (.03, .02), (.03, .07), (.24, .085), (.245, .10), (0, .098)], "chrom", 36, 2)            # tort
    P = frame(o + V(0, .098, 0), 0); C = [(-.21, -.055), (.13, -.095), (.21, -.055), (.21, .055), (.13, .095), (-.21, .055)]; slab(lambda a, b, t: P(a, t, b), g, C, 0, .075, "czekolada", 1, .010); slab(lambda a, b, t: P(a, t, b), g, [(a * .97, b * .95) for a, b in C], .072, .112, "bl_biala", 1, .014); K.tube(g, [P(a * .97, .078, b * .97) for a, b in C + C[:2]], .009, "bl_roz", 8, 5); [K.tube(g, [P(-.11, .114, 0), P(.13, .114, 0)], .008, "czekolada", 7, 1), K.tube(g, [P(.06, .114, -.045), P(.06, .114, .045)], .008, "czekolada", 7, 1)]; [K.lathe(g, P(-.17 + i * .085, .110, .062 * (-1) ** i), [(.006, 0), (.006, .050)], ("bl_czerwona", "bl_niebieska", "zolty")[i % 3], 7, 1) for i in range(5)]; [K.lathe(g, P(-.17 + i * .085, .162, .062 * (-1) ** i), [(.003, 0), (.007, .010), (0, .026)], "swiatlo", 7, 2) for i in range(5)]
    o = V(x0 + .24, T, cz - .06); r = random.Random(3)                    # wieża kanapek
    for k, (q, v) in enumerate(((.17, 0), (.125, .13), (.08, .25))):
        K.lathe(g, o + V(0, v, 0), [(0, .006), (q, .004), (q * 1.03, .014), (q, .016), (0, .012)], "chrom", 30, 1); m = (9, 6, 4)[k]
        for i in range(m):
            a = TAU * i / m; c = o + V(q * .68 * math.cos(a), v + .014, q * .68 * math.sin(a)); R = frame(c, -math.degrees(a)); B = boxer(g, R); B(-.034, .034, 0, .014, -.026, .026, "drewno_jasne", .005); B(-.037, .037, .013, .020, -.029, .029, ("tk_zielen", "bl_roz", "zolty")[i % 3], .003); B(-.034, .034, .019, .033, -.026, .026, "drewno_jasne", .005); K.tube(g, [R(0, .03, 0), R(0, .075, 0)], .0022, "drewno_jasne", 5, 1); g.ball(*R(0, .052, 0), .010, .010, .010, "tk_oliwka", 8, 6)
    K.tube(g, [o + V(0, .01, 0), o + V(0, .37, 0)], .008, "chrom", 9, 1); K.tube(g, [o + V(.022 * math.cos(t), .39 + .022 * math.sin(t), 0) for t in (TAU * j / 12 for j in range(14))], .005, "chrom", 7, 1, None, False)
    o = V(x1 - .30, T, cz - .08); K.lathe(g, o, [(0, 0), (.08, 0), (.085, .008), (.03, .025), (.11, .045), (.175, .10), (.19, .165), (.180, .165), (.165, .105), (.10, .055), (0, .045)], "sloik", 36, 3); K.lathe(g, o, [(0, .050), (.10, .060), (.160, .105), (.172, .138), (0, .140)], "tk_bordo", 32, 2); g.ball(*(o + V(.02, .150, .01)), .046, .040, .050, "kosc", 16, 11); [g.ball(*(o + V(.02 + e * .017, .156, .055)), .011, .012, .008, "czarny", 8, 6) for e in (-1, 1)]; [g.ball(*(o + V(.12 * math.cos(a), .143, .11 * math.sin(a))), .026, .009, .026, "pomarancz", 12, 6) for a in (1.4, 3.2, 4.9)]; K.tube(g, [o + V(.10, .10, .04), o + V(.19, .22, .08), o + V(.235, .235, .10)], .006, "chrom", 7, 3)          # poncz z czaszką
    o = V(cx + .33, T, cz + .17); K.lathe(g, o, [(0, .004), (.13, .002), (.14, .016), (.13, .018), (0, .012)], "bl_mieta", 30, 1)            # krewetki
    for i in range(12):
        a = TAU * i / 12; c = o + V(.098 * math.cos(a), .030, .098 * math.sin(a)); D = V(math.cos(a), 0, math.sin(a)); E = V(-D[2], 0, D[0]); K.tube(g, [c + E * (.030 * math.cos(t)) + D * (.022 * math.sin(t)) + V(0, .006 * math.sin(t * 2), 0) for t in (k * .6 for k in range(7))], [.005, .011, .013, .012, .010, .007, .003], "tk_pomarancz", 9, 3, lambda i: 1 + .10 * (i % 2))
    K.lathe(g, o + V(0, .012, 0), [(0, 0), (.035, 0), (.045, .035), (.041, .035), (0, .022)], "bl_biala", 18, 1); K.lathe(g, o + V(0, .036, 0), [(.038, 0), (0, .002)], "bl_czerwona", 16, 1)
    for i in range(6):                                                     # babeczki z nagrobkiem
        c = V(cx - .42 + (i % 3) * .115, T, cz + .20 - (i // 3) * .12 + .02); K.lathe(g, c, [(0, 0), (.026, 0), (.038, .042), (0, .042)], ("tk_fiolet", "bl_czarna")[i % 2], 18, 1); K.lathe(g, c + V(0, .040, 0), [(.042, 0), (.044, .012), (.032, .026), (.034, .034), (.018, .048), (0, .054)], "czekolada" if i % 2 else "tk_zielen", 18, 3); slab(lambda a, b, t: c + V(a, .078 + b, t), g, [(-.016, 0), (.016, 0), (.016, .030), (0, .044), (-.016, .030)], -.005, .005, "bl_biala", 3, .003)
    S = boxer(g, frame((x1 - .13, T, cz + .20), -25)); S(-.07, .07, 0, .13, -.05, .05, "sloik", .008); S(-.074, .074, .125, .145, -.054, .054, "bl_czarna", .006); [S(-.05 + .02 * i, -.01 + .02 * i, .006 + .012 * i, .012 + .012 * i, -.035, .035, "tk_zielen", .002) for i in range(3)]; g.boxes.append(("Bufet", x0, x1, y, T, z0, z1))


# --- salon i biuro -------------------------------------------------------------------------------------------

OUT_ = [(-.33, 0), (.33, 0), (.48, 1.18), (.29, 1.78), (-.29, 1.78), (-.48, 1.18)]


def standing_coffin(g, P):
    """Trumna na stojąco: skrzynia sześciokątna, pikowana wyściółka, poduszka, podest z reflektorami. Przód +Z, wieko osobno (wieko)."""
    S = boxer(g, P); S(-.52, .52, -.0, .06, -.32, .36, "bl_czarna", .014); k = lambda s, o=0.0: [(a * s, .06 + (b - .89) * s + .89 + o) for a, b in OUT_]
    q = [np.array(p) for p in k(1.0)]; m = [np.array(p) for p in k(.90)]; n = len(q)
    for i in range(n):                                                     # ścianki z grubych desek
        a, b, c, d = q[i], q[(i + 1) % n], m[(i + 1) % n], m[i]; g.soft_hexa([[[P(p[0], p[1], t) for t in (-.29, .20)] for p in (e0, e1)] for e0, e1 in (((a), (d)), ((b), (c)))], "@drewno_mahon", b=.008)
    slab(lambda a, b, t: P(a, b, t), g, k(.97), -.305, -.275, "drewno_mahon", 1, .008); r = random.Random(2)
    for j in range(8):                                                     # pikowanie
        for i in range(4):
            v = .16 + j * .215; hw = np.interp(v - .06, [0, 1.18, 1.78], [.33, .48, .29]) * .88; u = -hw + 2 * hw * (i + .5) / 4; body(g, lambda a, b, c: P(u + a, v + c, -.262 + b), [(-hw / 4 + .004, 0, .008, .080), (-hw / 4 + .025, 0, .028, .104), (hw / 4 - .025, 0, .028, .104), (hw / 4 - .004, 0, .008, .080)], "tk_krem", 14, .6, 2)
    body(g, lambda a, b, c: P(a, 1.56 + c, -.215 + b), [(-.19, 0, .02, .06), (-.14, 0, .05, .095), (.14, 0, .05, .095), (.19, 0, .02, .06)], "bl_biala", 18, .6, 3)
    K.tube(g, [P(*p, .205) for p in q + q[:1]], .012, "zloto", 8, 1, None, False)
    for s in (-1, 1):                                                      # uchwyty i reflektory
        for v in (.55, 1.05):
            hw = np.interp(v, [0, 1.18, 1.78], [.33, .48, .29]); o = P(s * (hw + .005), v + .06, 0); D = P(s, 0, 0) - P(0, 0, 0); U = P(0, 0, 1) - P(0, 0, 0); K.tube(g, [o - U * .09, o - U * .09 + D * .05, o + U * .09 + D * .05, o + U * .09], .011, "zloto", 9, 3)
        o = P(s * .44, .06, .30); K.lathe(g, o, [(0, 0), (.035, 0), (.045, .05), (.040, .055), (0, .045)], "zloto", 16, 1, P(-s * .25, 1, -.35) - P(0, 0, 0)); K.lathe(g, o, [(.036, .050), (0, .056)], "swiatlo", 14, 1, P(-s * .25, 1, -.35) - P(0, 0, 0))


def lid(g):
    """Wieko stojącej trumny: zawias przy krawędzi w (0, 0, 0), wieko idzie w +X; ramka, złoty krzyżyk-uśmiech i judasz."""
    P = lambda a, b, d: V(a + .49, b + .06, d); q = lambda s: [(a * s, (b - .89) * s + .89) for a, b in OUT_]
    slab(P, g, q(1.02), 0, .030, "drewno_mahon", 1, .008); slab(P, g, q(.90), .026, .062, "drewno_mahon", 1, .012); slab(P, g, q(.72), .058, .080, "drewno_ciemne", 1, .010); slab(P, g, q(.90), -.018, .004, "tk_krem", 1, .008)
    K.tube(g, [P(*p, .066) for p in q(.80) + q(.80)[:1]], .007, "zloto", 7, 1, None, False); o = P(0, 1.42, .080); K.lathe(g, o, [(.055, 0), (.058, .008), (.040, .016), (.036, .008), (0, .012)], "zloto", 24, 2, (0, 0, 1)); K.lathe(g, o, [(.030, .010), (0, .016)], "bl_blekit", 18, 2, (0, 0, 1))
    K.tube(g, [P(-.10, .95, .084), P(-.05, .915, .088), (P(.05, .915, .088)), P(.10, .95, .084)], .010, "zloto", 9, 4); [K.lathe(g, P(s * .055, 1.05, .080), [(.020, 0), (.018, .008), (0, .010)], "zloto", 14, 1, (0, 0, 1)) for s in (-1, 1)]
    K.tube(g, [P(.36, .86, .035), P(.36, .87, .075), P(.36, 1.03, .075), P(.36, 1.04, .035)], .011, "zloto", 9, 3)


def coffin_shelf(g, f, h=2.05):
    """Regał w kształcie trumny: segregatory, czaszka, dwie identyczne puszki (kawa i Harold), ekspres i kubki."""
    S = lambda a, b, c, d, e, q, sl, k=.008: F.rb(f, a, b, c, d, e, q, "@" + sl, k); s = h / 1.84; q = [np.array((a * 1.02, b * s + .03)) for a, b in OUT_]; m = [np.array((a * 1.02 * .90, (b - .89) * s * .955 + .89 * s + .03)) for a, b in OUT_]; n = len(q); hw = lambda v: np.interp((v - .03) / s, [0, 1.18, 1.78], [.33, .48, .29]) * 1.02 * .91
    for i in range(n):
        a, b, c, d = q[i], q[(i + 1) % n], m[(i + 1) % n], m[i]; g.soft_hexa([[[f.P(*p, t) for t in (0, .30)] for p in e] for e in ((a, d), (b, c))], "@drewno_ciemne", b=.010)
    slab(lambda a, b, t: f.P(a, b, t), g, [tuple(p) for p in q], .002, .022, "drewno_mahon", 1, .006); r = random.Random(4)
    for v in (.42, .80, 1.18, 1.56):
        w = hw(v); S(-w, w, v - .028, v, .01, .285, "drewno_ciemne", .006)
    for v, m_ in ((.075, 5), (.42, 7)):                                    # segregatory
        w = hw(v) - .03
        for i in range(m_):
            u = -w + 2 * w * (i + .5) / m_; S(u - w / m_ + .003, u + w / m_ - .003, v, v + .285 - .01 * (i % 2), .04, .25, ("tk_bordo", "tk_granat", "bl_czarna", "tk_zielen")[r.randrange(4)], .008); S(u - w / m_ * .5, u + w / m_ * .5, v + .15, v + .225, .249, .253, "papier", .001)
    o = f.P(-.24, .80, .16); K.lathe(g, o, [(0, 0), (.055, 0), (.060, .01), (.060, .15), (.052, .165), (.052, .185), (.058, .188), (.058, .205), (.02, .215), (.018, .235), (0, .24)], "zloto", 24, 2); o = f.P(.24, .80, .16); K.lathe(g, o, [(0, 0), (.055, 0), (.060, .01), (.060, .15), (.052, .165), (.052, .185), (.058, .188), (.058, .205), (.02, .215), (.018, .235), (0, .24)], "zloto", 24, 2)
    S(-.12, .12, .80, .84, .07, .27, "bl_czarna", .010); S(-.12, .12, .84, 1.10, .07, .15, "bl_czerwona", .016); S(-.12, .12, 1.03, 1.11, .07, .26, "bl_czerwona", .016); K.lathe(g, f.P(0, .842, .205), [(0, 0), (.045, 0), (.052, .06), (.044, .105), (.040, .105), (.046, .058), (0, .010)], "sloik", 22, 2); K.lathe(g, f.P(0, .842, .205), [(0, .012), (.043, .012), (.046, .055), (0, .057)], "czekolada", 20, 1); K.lathe(g, f.P(0, 1.03, .205), [(.030, 0), (.024, -.03), (0, -.03)], "bl_czarna", 16, 1); g.ball(*f.P(.07, 1.07, .262), .011, .011, .006, "neon", 9, 6)
    c = f.P(-.12, 1.18, .16); g.ball(*(c + V(0, .085, 0)), .075, .080, .090, "kosc", 20, 14); g.soft_hexa([[[c + f.u * a + V(0, b, 0) + f.n * d for d in (.02, .085)] for b in (.0, .055)] for a in (-.045, .045)], "@kosc", b=.014); [g.ball(*(c + f.u * e * .030 + V(0, .080, 0) + f.n * .080), .020, .022, .014, "czarny", 12, 8) for e in (-1, 1)]; [F.rb(Facade(g, c, f.n, 1, 0, 1, "@czarny"), -.032 + i * .016, -.030 + i * .016, .008, .034, .084, .088, "@czarny", .0004) for i in range(5)]
    for i, sl in enumerate(("bl_biala", "bl_mieta", "bl_roz")):
        o = f.P(.09 + i * .115, 1.18, .15 + .03 * (i % 2)); K.lathe(g, o, [(0, 0), (.036, 0), (.041, .008), (.041, .092), (.037, .092), (.036, .010), (0, .008)], sl, 20, 2); K.tube(g, [o + f.n * .040 + V(0, .075, 0), o + f.n * .072 + V(0, .070, 0), o + f.n * .072 + V(0, .028, 0), o + f.n * .040 + V(0, .022, 0)], .007, sl, 8, 3)
    VL.agave(g, *f.P(0, 0, .16)[[0, 2]], f.P(0, 1.685, 0)[1], .125, 5, "tk_zielen"); K.lathe(g, f.P(0, 1.56, .15), [(0, 0), (.055, 0), (.075, .14), (.080, .145), (.070, .145), (0, .125)], "tk_fiolet", 22, 1)


# --- przed domem ---------------------------------------------------------------------------------------------

def tombstone(g, P, kind, w=.30, h=.78, slot="kamien"):
    """Nagrobek na cokole; zwraca układ do napisu. kind: 0 łuk, 1 krzywa tablica, 2 telefon, 3 kciuk w górę, 4 obelisk."""
    S = boxer(g, P); S(-w - .07, w + .07, 0, .12, -.15, .15, slot, .020); T = lambda a, b, t: P(a, .11 + b, t)
    if kind == 0:
        slab(T, g, [(-w, 0), (w, 0), (w, h * .62), (w * .72, h * .92), (0, h * 1.02), (-w * .72, h * .92), (-w, h * .62)], -.075, .075, slot, 4, .022)
    elif kind == 1:
        slab(T, g, [(-w, 0), (w, 0), (w, h * .78), (w * .74, h * .80), (w * .70, h * .95), (-w * .70, h * .95), (-w * .74, h * .80), (-w, h * .78)], -.070, .070, slot, 2, .018)
    elif kind == 2:                                                        # wielki smartfon z pękniętym ekranem
        slab(T, g, [(-w, .02), (-w + .04, 0), (w - .04, 0), (w, .02), (w, h * 1.08), (w - .04, h * 1.12), (-w + .04, h * 1.12), (-w, h * 1.08)], -.055, .055, "bl_czarna", 3, .018); S(-w + .035, w - .035, .20, .11 + h * 1.02, .050, .058, "bl_blekit", .006)
        for a, b, c, d in ((.05, .62, .26, .90), (.05, .62, -.14, .84), (.05, .62, .20, .48), (.05, .62, -.02, .44)):
            K.tube(g, [T(a, b, .058), T((a + c) / 2 + .02, (b + d) / 2, .058), T(c, d, .058)], .0022, "bl_biala", 4, 2)
    elif kind == 3:                                                        # kciuk
        slab(T, g, [(-w, 0), (w, 0), (w, h * .56), (-w, h * .56)], -.070, .070, slot, 2, .018); body(g, lambda a, b, c: T(c, h * .56 + a, b), [(0, 0, .06, .10), (.05, 0, .085, .14), (.20, 0, .080, .135), (.25, 0, .04, .08)], slot, 20, .7, 3); body(g, lambda a, b, c: T(-.075 + c + a * .10, h * .56 + .20 + a, b), [(0, 0, .055, .050), (.10, 0, .052, .046), (.18, 0, .050, .046), (.23, 0, .022, .022)], slot, 16, .9, 3); [body(g, lambda a, b, c, i=i: T(.06 + a, h * .56 + .045 + i * .050 + c, .055 + b), [(-.05, 0, .018, .016), (0, 0, .034, .023), (.07, 0, .032, .022), (.085, 0, .014, .012)], slot, 12, .9, 2) for i in range(4)]
    else:
        slab(T, g, [(-w * .9, 0), (w * .9, 0), (w * .62, h * 1.25), (0, h * 1.48), (-w * .62, h * 1.25)], -.10, .10, slot, 1, .020)
    r = random.Random(kind * 7 + int(w * 100))
    for i in range(7):                                                     # mech i kwiatek
        g.ball(*P(r.uniform(-w, w), .12 + r.random() * .03, r.choice((-1, 1)) * .11), .050, .022, .035, r.choice(("tk_zielen", "tk_oliwka")), 9, 6)
    return lambda u, v, d: T(u, v, d)


def plot(g, x, z, y=0.0, w=.42, l=.95, seed=1, fresh=False):
    """Grządka przed nagrobkiem: kopczyk ziemi w kamiennej obwódce, kwiatki albo znicz."""
    r = random.Random(seed)
    for a, b, c, d in ((x - w - .05, x + w + .05, z - .05, z + .02), (x - w - .05, x + w + .05, z - l - .02, z - l + .05), (x - w - .05, x - w + .02, z - l, z), (x + w - .02, x + w + .05, z - l, z)):
        hexa(g, a, b, y, y + .075, c, d, "@kamien", .012)
    K.pile(g, x - w, x + w, z - l, z, lambda u, v: y + .03 + (.16 if fresh else .07) * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .6 + .012 * math.sin(u * 23) * math.sin(v * 19), "czekolada" if fresh else "tk_zielen", 14, 18)
    for i in range(0 if fresh else 9):
        p = V(x + r.uniform(-w * .7, w * .7), y + .09, z + r.uniform(-l * .85, -.12)); K.tube(g, [p, p + V(.01, .07, 0)], .005, "tk_oliwka", 5, 1); VL.blossom(g, p + V(.01, .08, 0), V(r.uniform(-.3, .3), 1, r.uniform(-.5, .2)), .042, r.choice(("bl_roz", "bl_biala", "zolty", "tk_lila")))
    o = V(x + w * .62, y + .085, z - l * .86); K.lathe(g, o, [(0, 0), (.040, 0), (.046, .012), (.050, .10), (.040, .12), (0, .12)], ("bl_czerwona", "zolty")[seed % 2], 18, 2); K.lathe(g, o + V(0, .12, 0), [(.046, 0), (.048, .010), (.020, .030), (.010, .040), (0, .045)], "zloto", 18, 2)


def spade(g, P):
    K.tube(g, [P(0, .24, 0), P(.01, .70, .01), P(0, 1.12, 0)], .016, "drewno_jasne", 10, 3); K.tube(g, [P(-.06, 1.13, 0), P(0, 1.15, 0), P(.06, 1.13, 0)], .016, "bl_czerwona", 9, 2); slab(lambda a, b, t: P(a, b, t), g, [(-.10, .28), (.10, .28), (.10, .08), (0, -.03), (-.10, .08)], -.008, .008, "stal", 3, .004); K.tube(g, [P(0, .16, .006), P(0, .32, 0)], .022, "stal", 10, 2)


def ghoul_hand(g):
    """Ręka z grobu w podartym rękawie, wierzch dłoni przy (0, 0, 0): wynurza się o .46. Nad ziemią nic nie wystaje."""
    P = lambda a, b, c: V(a, b - .47, c); K.tube(g, [P(0, -.30, 0), P(0, -.05, 0), P(.005, .10, 0), P(0, .22, 0)], [.058, .056, .048, .042], "bl_mieta", 16, 5)
    n = 22; K.skin(g, [[P(q * math.cos(t), v + (.030 * math.sin(5 * t) if v > .05 else 0), q * math.sin(t)) for t in (TAU * j / n for j in range(n))] for q, v in ((.075, -.30), (.078, -.05), (.086, .08), (.080, .078), (.066, -.02))], "tk_granat", True, P(0, -.1, 0)); K.lathe(g, P(0, .02, 0), [(.083, 0), (.085, .02)], "bl_biala", 22, 1, (0, 1, 0), False)
    body(g, lambda a, b, c: P(c, .22 + a, b), [(-.01, 0, .034, .040), (.03, 0, .040, .062), (.10, 0, .038, .068), (.135, 0, .026, .055)], "bl_mieta", 20, .8, 3)
    for i, (u, l, t) in enumerate(((-.048, .095, -.16), (-.016, .115, -.04), (.018, .108, .07), (.048, .085, .20))):
        a = P(u, .335, 0); e = a + V(math.sin(t) * l, math.cos(t) * l, .018); m = (a + e) / 2 + V(0, 0, -.008); K.tube(g, [a, m, e], [.020, .019, .015], "bl_mieta", 11, 4); g.ball(*(e + V(0, .004, .012)), .010, .012, .005, "tk_fiolet", 8, 6)
    a = P(-.060, .255, .004); K.tube(g, [a, a + V(-.045, .030, .010), a + V(-.070, .080, .016)], [.022, .021, .016], "bl_mieta", 11, 4); K.lathe(g, P(.005, .185, 0), [(.049, 0), (.052, .004), (.052, .016), (.049, .020)], "zloto", 20, 1); g.ball(*P(.005, .195, .052), .018, .018, .008, "bl_biala", 12, 8)


def fence(g, x0, x1, z, y=0.0, h=.62):
    """Kuty płotek z grotami i jedną sztachetą wygiętą przez kogoś, kto wychodził."""
    n = int((x1 - x0) / .115); b = int(n * .62)
    for v in (.12, h - .12):
        K.tube(g, [V(x0, y + v, z), V(x1, y + v, z)], .011, "bl_czarna", 8, 1)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n; k = .075 if i == b else -.075 if i == b + 1 else 0; K.tube(g, [V(x, y, z), V(x + k * .3, y + .20, z), V(x + k, y + h * .55, z), V(x + k * .4, y + h * .84, z), V(x, y + h, z)] if k else [V(x, y, z), V(x, y + h, z)], .0075, "bl_czarna", 6, 3 if k else 1); K.lathe(g, V(x, y + h - .01, z), [(.007, 0), (.018, .025), (.010, .050), (0, .085)], "bl_czarna", 8, 2)
    for x in (x0, x1):
        hexa(g, x - .045, x + .045, y, y + h + .06, z - .045, z + .045, "@bl_czarna", .008); g.ball(x, y + h + .10, z, .045, .045, .045, "zloto", 14, 9)


def hearse_kit(g):
    """Osprzęt karawanu na minivana (przód +Z, dach na 1.47): trumna na bagażniku, dwa megafony, złote esy na bokach, fioletowy neon pod progami, czaszka na masce, tablica."""
    y = 1.50
    for z in (-.95, .02):                                                  # belki
        K.tube(g, [V(-.475, y - .115, z), V(-.505, y + .05, z), V(.505, y + .05, z), V(.475, y - .115, z)], .020, "chrom", 10, 4)
    C = [(-1.02, -.20), (-1.02, .20), (-.05, .34), (.52, .20), (.52, -.20), (-.05, -.34)]; Q = lambda a, b, t: V(b, y + .06 + t, a - .22); slab(Q, g, [(a, b * .92) for a, b in C], 0, .24, "drewno_mahon", 1, .014); slab(Q, g, C, .235, .275, "drewno_mahon", 1, .012); slab(Q, g, [(a * .90 - .02, b * .82) for a, b in C], .27, .335, "drewno_mahon", 1, .022); K.tube(g, [Q(a * .97, b * .97, .255) for a, b in C + C[:1]], .010, "zloto", 7, 1, None, False)
    for s in (-1, 1):
        for a in (-.80, -.30, .22):
            hw = np.interp(a, [-1.02, -.05, .52], [.19, .32, .19]); K.tube(g, [Q(a - .08, s * hw, .13), Q(a - .08, s * (hw + .045), .13), Q(a + .08, s * (hw + .045), .13), Q(a + .08, s * hw, .13)], .010, "zloto", 8, 3)
        K.tube(g, [V(s * .475, y - .110, -.76), V(s * .36, y + .30, -.76), V(0, y + .405, -.76)], .014, "bl_czerwona", 7, 3); K.tube(g, [V(s * .475, y - .115, .06), V(s * .34, y + .30, .06), V(0, y + .405, .06)], .014, "bl_czerwona", 7, 3)            # pasy
        o = V(s * .30, y + .06, .50); K.lathe(g, o, [(0, 0), (.035, 0), (.040, .05), (.060, .10), (.115, .17), (.120, .175), (.100, .165), (.045, .09), (0, .06)], "bl_biala", 22, 2, (s * .15, .06, 1))           # megafony
        W = lambda z, v: V(s * .765, v, z); curl = lambda z, v, d: [W(z + d * (.105 - .0105 * k) * math.sin(k * .62), v + .062 - (.062 - .0045 * k) * math.cos(k * .62)) for k in range(12)]
        K.tube(g, [W(-1.12, .735), W(-.40, .755), W(.30, .755)] + curl(.62, .735, 1), .010, "zloto", 7, 3); K.tube(g, [W(.42, .700), W(-.30, .700), W(-.72, .695)] + curl(-.95, .680, -1), .007, "zloto", 6, 3)
        K.tube(g, [V(s * .60, .16, -.52), V(s * .60, .16, .52)], .022, "neon_fiolet", 9, 1); K.lathe(g, V(s * .42, .27, -1.38), [(0, 0), (.040, 0), (.046, .17), (.038, .17), (0, .03)], "chrom", 14, 1, (0, 0, -1))
    c = V(0, .825, 1.16); g.ball(*c, .060, .066, .075, "chrom", 18, 12); g.soft_hexa([[[c + V(a, b, d) for d in (.02, .075)] for b in (-.085, -.035)] for a in (-.036, .036)], "@chrom", b=.012); [g.ball(*(c + V(s * .024, .004, .066)), .016, .018, .012, "czarny", 10, 7) for s in (-1, 1)]; [K.tube(g, [c + V(s * .05, .02, -.02), c + V(s * .15, .07, -.06), c + V(s * .22, .05, -.12)], [.022, .016, .004], "chrom", 9, 4) for s in (-1, 1)]
    hexa(g, -.44, .44, y + .42, y + .94, -.30, -.24, "@bl_czarna", .010)
    for s in (-1, 1):                                                      # szyld THE LAST RIDE z obu stron
        z = -.27 + s * .034; g.poly([V(s * a * .42, b, z) for a, b in ((-1, y + .44), (1, y + .44), (1, y + .92), (-1, y + .92))], "@pogrzeb", V(0, 0, s), uv2=[(.26, .955), (.49, .955), (.49, .785), (.26, .785)])
    [K.tube(g, [V(s * .30, y + .38, -.27), V(s * .30, y + .46, -.27)], .014, "chrom", 8, 1) for s in (-1, 1)]
