"""Gry kasyna, część druga: Gonitwa, Zsyp, Winda i piwnica. Uruchamia ją kasyno.py."""
import math
import random

import numpy as np

from build import F, I, V
from gear import TAU
from kasyno import between, bulbs, item, table_leg


# --- 4. gonitwa --------------------------------------------------------------------------------------------

# Tor 3,40 x 1,18 na wysokości 0,46, środek w (0, 0,46, -0,10); lada z polami przed nim (race_game.gd).
@item
def gonitwa(g):
    y = .46
    g.rbox(-1.80, 1.80, 0, .07, -.78, .58, "ks_wino_c", .016); g.rbox(-1.76, 1.76, .06, y - .02, -.74, .54, "ks_wino", .012)
    for i in range(9):
        x = -1.56 + i * .39; F.rb(g.front(.54), x - .165, x + .165, .11, .39, 0, .010, "@ks_wino_c", .006); g.turn(x, .25, .550, [(0, 0), (.022, 0), (.020, .008), (0, .011)], "ks_mosiadz", 16, (0, 0, 1))
    g.rbox(-1.78, 1.78, y - .03, y - .004, -.76, .56, "ks_mahon", .008)
    # biały płotek wokół
    P = "ks_krem"
    for z in (-.72, .515):
        g.tube([(-1.74, y + .10, z), (1.74, y + .10, z)], .009, P, 10); g.tube([(-1.74, y + .055, z), (1.74, y + .055, z)], .006, P, 8)
        for i in range(15):
            g.bar(-1.745 + i * .249 - .008, -1.745 + i * .249 + .008, y - .01, y + .115, z - .008, z + .008, P, .002)
    # tablica z tyłu (szyld kładzie gra: 2,9 x 0,58, środek y = 1,02, z = -0,735)
    for x in (-1.52, 1.52):
        g.tube([(x, .40, -.77), (x, 1.36, -.77)], .022, "ks_mosiadz", 14); g.ball(x, 1.39, -.77, .036, .036, .036, "ks_mosiadz", 18, 12)
    g.rbox(-1.50, 1.50, .70, 1.34, -.79, -.742, "ks_noc", .012); bulbs(g, between((-1.47, 1.325, -.738), (1.47, 1.325, -.738), 30) + between((1.47, .715, -.738), (-1.47, .715, -.738), 30), .010)
    # brama mety i chorągiewki startu
    for z in (-.66, .455):
        g.tube([(1.445, y, z), (1.445, y + .46, z)], .010, "ks_krem", 10); g.tube([(-1.445, y, z), (-1.445, y + .24, z)], .007, "ks_krem", 8)
    f = lambda u, v: V(1.445, y + .36 + v, -.66 + u)
    for i in range(16):
        for j in range(2):
            u, v = i * .0697, j * .05; c = "ks_krem" if (i + j) % 2 else "czarny"
            for s in (-1, 1):
                o = V(s * .004, 0, 0); g.poly([f(u, v) + o, f(u + .0697, v) + o, f(u + .0697, v + .05) + o, f(u, v + .05) + o], "@" + c, V(s, 0, 0))
    for z, s in ((-.66, 1), (.455, 1)):
        for k in (-1, 1):
            g.poly([V(-1.445, y + .24, z + k * .002), V(-1.445, y + .15, z + k * .002), V(-1.33, y + .195, z + k * .002)], "@bl_czerwona", V(0, 0, k))
    # lada
    g.rbox(-1.02, 1.02, .0, .07, .72, .94, "ks_wino_c", .012); g.rbox(-.98, .98, .06, .735, .75, .91, "ks_wino", .012); g.rbox(-1.04, 1.04, .732, .776, .66, 1.00, "ks_mahon", .012); g.tube([(-1.02, .742, 1.004), (1.02, .742, 1.004)], .010, "ks_mosiadz", 10)


# --- 5. zsyp -----------------------------------------------------------------------------------------------

DX, DY, TOPY, ROWS = .092, .098, 2.00, 12        # te same liczby ma chute_game.gd


@item
def zsyp(g):
    """Tablica z kołkami: obrazek 1,24 x 1,62 (środek y = 1,42, z = 0,002) kładzie gra; kosze u dołu, lej u góry."""
    X = .66
    g.rbox(-X, X, .0, .56, -.16, .16, "ks_wino", .014); g.rbox(-X - .02, X + .02, .53, .575, -.18, .20, "ks_mahon", .010)
    for s in (-1, 1):
        F.rb(g.front(.16), min(s * .04, s * .60), max(s * .04, s * .60), .08, .48, 0, .012, "@ks_wino_c", .007)
        g.turn(s * .10, .28, .172, [(0, 0), (.022, 0), (.020, .008), (0, .011)], "ks_mosiadz", 18, (0, 0, 1))
    g.rbox(-X, X, .56, 2.30, -.10, -.004, "ks_noc", .010)
    for s in (-1, 1):
        g.rbox(min(s * .622, s * .672), max(s * .622, s * .672), .56, 2.32, -.10, .13, "ks_mahon", .010)
    # kołki
    for r in range(ROWS):
        y = TOPY - r * DY
        for j in range(-8, 9):
            x = (j + (.5 if r % 2 else 0)) * DX
            if abs(x) > .60:
                continue
            g.turn(x, y, -.002, [(.0085, 0), (.0085, .066), (.0060, .074), (0, .076)], "ks_mosiadz", 12, (0, 0, 1))
    # przegródki koszy
    for i in range(14):
        x = (i - 6.5) * DX; g.bar(x - .005, x + .005, .575, .845, -.002, .105, "ks_mahon", .002)
    g.rbox(-.622, .622, .575, .600, .100, .118, "ks_mahon", .004)
    # lej i rura u góry
    g.rbox(-X - .03, X + .03, 2.30, 2.36, -.13, .16, "ks_mahon", .012)
    for s in (-1, 1):
        g.poly([V(s * .05, 2.10, 0), V(s * .20, 2.30, 0), V(s * .20, 2.30, .11), V(s * .05, 2.10, .11)], "@stal", V(-s, .6, 0)); g.poly([V(s * .05, 2.10, 0), V(s * .20, 2.30, 0), V(s * .20, 2.30, .11), V(s * .05, 2.10, .11)], "@stal", V(s, -.6, 0))
    for x in (-.62, .62):
        g.ball(x, 2.40, .015, .038, .038, .038, "ks_mosiadz", 18, 12)
    # szybka tylko zaznaczona ramą; sznurek z gałką dla grających
    for s in (-1, 1):
        g.tube([(s * .60, 2.30, .15), (s * .60, 1.30, .15)], .004, "sznur", 6); g.ball(s * .60, 1.27, .15, .022, .026, .022, "bl_czerwona", 16, 10)


# --- 6. winda ----------------------------------------------------------------------------------------------

# Kabina: x +-0,92, podłoga y = 0,10, sufit 2,28, z od -1,56 do 0; ściana szybu za kratą na z = -1,72 (lift_game.gd).
@item
def winda(g):
    W, D, H = .92, 1.56, 2.28
    g.rbox(-W - .16, W + .16, 0, .06, -1.84, .16, "ks_beton", .010); g.rbox(-W, W, .05, .10, -D, .02, "stal", .008)
    for i in range(7):                                                  # ryflowana podłoga
        z = -D + .14 + i * .22; g.bar(-W + .06, W - .06, .100, .104, z - .008, z + .008, "alu", .001)
    # portal
    for s in (-1, 1):
        g.rbox(min(s * W, s * (W + .17)), max(s * W, s * (W + .17)), .0, 2.80, -.10, .16, "ks_wino", .014); g.tube([(s * (W + .012), .06, .165), (s * (W + .012), 2.32, .165)], .010, "ks_mosiadz", 10)
        g.tube([(s * (W + .158), .06, .165), (s * (W + .158), 2.76, .165)], .008, "ks_mosiadz", 10)
        # ściany kabiny: panele i poręcz
        g.rbox(min(s * W, s * (W + .05)), max(s * W, s * (W + .05)), .08, H, -D, -.08, "ks_mahon", .008)
        for i in range(3):
            z0 = -D + .08 + i * .48; g.poly([V(s * (W - .003), .30, z0), V(s * (W - .003), .30, z0 + .40), V(s * (W - .003), 1.0, z0 + .40), V(s * (W - .003), 1.0, z0)], "@ks_wino", V(-s, 0, 0))
            g.tube([(s * (W - .004), .30, z0), (s * (W - .004), 1.0, z0), (s * (W - .004), 1.0, z0 + .40), (s * (W - .004), .30, z0 + .40), (s * (W - .004), .30, z0)], .005, "ks_mosiadz", 6)
        g.tube([(s * (W - .06), 1.08, -D + .10), (s * (W - .06), 1.08, -.14)], .016, "chrom", 12)
        for z in (-D + .16, -.80, -.20):
            g.tube([(s * (W - .06), 1.08, z), (s * W, 1.08, z)], .009, "chrom", 8)
    g.rbox(-W - .17, W + .17, 2.32, 2.86, -.10, .16, "ks_wino", .016); g.rbox(-W - .05, W + .05, H, H + .05, -D, -.02, "ks_noc", .008)
    g.tube([(-W, 2.32, .165), (W, 2.32, .165)], .010, "ks_mosiadz", 10); g.rbox(-.42, .42, 2.36, 2.62, .15, .185, "czarny", .010)
    g.tube([(-.43, 2.36, .186), (.43, 2.36, .186), (.43, 2.62, .186), (-.43, 2.62, .186), (-.43, 2.36, .186)], .008, "ks_mosiadz", 8, .01)
    bulbs(g, between((-1.03, 2.30, .172), (-1.03, .30, .172), 16) + between((1.03, 2.30, .172), (1.03, .30, .172), 16), .013)
    for s in (-1, 1):
        for i in range(4):
            g.ball(s * (.56 + i * .13), 2.49, .165, .022, .022, .018, ("neon_zolty", "neon")[i % 2], 14, 9)
    # krata z tyłu: widać szyb
    for i in range(12):
        x = -W + .04 + i * (2 * W - .08) / 11; g.tube([(x, .10, -D), (x, H, -D)], .007, "ks_mosiadz", 8)
    for y in (.14, .80, 1.50, 2.20):
        g.tube([(-W, y, -D), (W, y, -D)], .009, "ks_mosiadz", 8)
    # sufit: lampa i tablica z guzikami
    g.turn(0, H - .035, -.78, [(0, 0), (.16, 0), (.17, .010), (.17, .035), (0, .035)], "ks_mosiadz", 32); g.turn(0, H - .055, -.78, [(0, 0), (.09, .004), (.145, .022), (0, .022)], "swiatlo", 32)
    f = [V(W - .005, .0, 0)]
    g.rbox(W - .022, W, 1.24, 1.74, -.46, -.24, "ks_mosiadz", .006)
    for i in range(10):
        g.turn(W - .022, 1.30 + (i // 2) * .085, -.40 + (i % 2) * .10, [(.026, 0), (.024, .008), (0, .010)], "swiatlo" if i in (3, 8) else "ks_krem", 16, (-1, 0, 0))
    # szyb: boki i liny
    for s in (-1, 1):
        g.poly([V(s * (W + .04), 0, -1.80), V(s * (W + .04), 2.86, -1.80), V(s * (W + .04), 2.86, -D), V(s * (W + .04), 0, -D)], "@ks_noc", V(-s, 0, 0)); g.tube([(s * .16, .1, -1.655), (s * .16, 2.86, -1.655)], .011, "czarny", 8)
        g.poly([V(s * (W + .05), .0, -1.84), V(s * (W + .05), 2.86, -1.84), V(s * (W + .05), 2.86, -.10), V(s * (W + .05), .0, -.10)], "@ks_wino_c", V(s, 0, 0))
    g.poly([V(-W - .05, 0, -1.84), V(W + .05, 0, -1.84), V(W + .05, 2.86, -1.84), V(-W - .05, 2.86, -1.84)], "@ks_wino_c", V(0, 0, -1)); g.poly([V(-W - .05, 2.86, -1.84), V(W + .05, 2.86, -1.84), V(W + .05, 2.86, -.10), V(-W - .05, 2.86, -.10)], "@ks_wino_c", V(0, 1, 0))


@item
def winda_strop(g):
    """Strop piętra, który mija kabinę od przodu; zero na środku dolnej krawędzi."""
    g.rbox(-.90, .90, 0, .26, -.07, -.01, "ks_beton", .008); g.bar(-.90, .90, .225, .255, -.008, .004, "ks_mosiadz", .002)
    for i in range(14):
        x = -.87 + i * .128; g.poly([V(x, .02, -.0095), V(x + .05, .02, -.0095), V(x + .075, .07, -.0095), V(x + .025, .07, -.0095)], "@zolty", V(0, 0, 1))
