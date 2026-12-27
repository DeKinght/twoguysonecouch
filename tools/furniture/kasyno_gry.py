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


# --- znak firmowy i graty z bębnów (też do ilustracji na szyldach: tools/preview/poster_art.gd, sceny ks_*) ----

@item
def zlota_kanapa(g):
    """Złota Kanapa: chesterfield w czerwonym welurze ze złotą ramą i nóżkami."""
    import build
    from gear import G
    tmp = G("x"); build.ALL["sofa_chesterfield"](tmp); swap = {}
    for slot in tmp.mat:
        swap[slot] = "ks_welur" if slot.startswith(("sk_", "tk_")) else "ks_mosiadz"
    for slot, v in tmp.mat.items():
        g.mat.setdefault(swap[slot], []).extend(v)


@item
def paczek(g):
    """Pączek z lukrem i posypką, stoi na boku przodem do +Z."""
    r = random.Random(5); R, q = .092, .046
    with g.at((0, R + q, 0)):
        g.ring((0, 0, 0), (0, 0, 1), R, q, "ciasto", 40, 18)
        n, m = 48, 9                                                    # lukier: połówka torusa z falującym brzegiem
        P = lambda i, j: (lambda a, k: ((R + (q + .004) * math.cos(k)) * math.cos(a), (R + (q + .004) * math.cos(k)) * math.sin(a), (q + .004) * math.sin(k)))(TAU * i / n, (-.18 + .16 * math.sin(6 * TAU * i / n)) + (math.pi + .36 - .32 * math.sin(6 * TAU * i / n)) * j / m)
        N = lambda i, j: F.unit(V(*P(i, j)) - V(R * math.cos(TAU * i / n), R * math.sin(TAU * i / n), 0))
        for i in range(n):
            for j in range(m):
                k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; g.poly([V(*P(*x)) for x in k], "@lukier", sum(N(*x) for x in k), normals=[N(*x) for x in k])
        for i in range(34):
            a, k = r.uniform(0, TAU), r.uniform(.7, 2.4); c = V((R + (q + .006) * math.cos(k)) * math.cos(a), (R + (q + .006) * math.cos(k)) * math.sin(a), (q + .006) * math.sin(k)); d = V(r.uniform(-1, 1), r.uniform(-1, 1), 0); nn = N(TAU and a / TAU * n, (k) / math.pi * m); d = F.unit(d - nn * np.dot(d, nn)) * .0075
            g.tube([tuple(c - d), tuple(c + d)], .0022, ("zolty", "bl_niebieska", "bl_biala", "bl_zielona")[i % 4], 6)


@item
def kask(g):
    """Kask budowlany, zero pod rondem."""
    g.loft([((0, .004, .012), (.150, 0, 0), (0, 0, .185)), ((0, .020, .012), (.152, 0, 0), (0, 0, .187)), ((0, .026, .006), (.132, 0, 0), (0, 0, .160)), ((0, .040, -.004), (.122, 0, 0), (0, 0, .145)), ((0, .090, -.006), (.112, 0, 0), (0, 0, .132)), ((0, .130, -.006), (.084, 0, 0), (0, 0, .100)), ((0, .152, -.006), (.046, 0, 0), (0, 0, .056)), ((0, .158, -.006), (.004, 0, 0), (0, 0, .004))], "zolty", 40)
    for x, w, h in ((0, .020, .012), (-.050, .010, .004), (.050, .010, .004)):
        pts = [(x, .046 + (.118 - abs(x) * .5) * math.sin(a) + h, -.006 + .146 * math.cos(a) * (1 - abs(x))) for a in np.linspace(.12, math.pi - .12, 13)]; g.ribbon(pts, (w * 2, 0, 0), .010, "zolty")
    F.rb(g.front(.146), -.030, .030, .050, .074, -.004, .006, "@ks_wino", .004)


# --- 7. kości ----------------------------------------------------------------------------------------------

# Mur: obrazek 2,40 x 1,50 na z = -0,995, dół y = 0,05; mata 1,90 x 1,30 na ziemi, środek z = 0 (dice_game.gd).
@item
def zaulek(g):
    g.rbox(-1.24, 1.24, 0, 1.58, -1.16, -1.0, "ks_cegla", .010); g.rbox(-1.28, 1.28, 1.56, 1.66, -1.18, -.96, "ks_beton", .012)
    # skrzynki, opona, kubeł i lampa na wysięgniku
    for x, y, z, w in ((-1.08, 0, -.70, 0), (-1.10, .30, -.72, 9)):
        with g.at((x, y, z), ry=w):
            for u in (-.17, .17):
                for v in (-.13, .13):
                    g.bar(u - .018, u + .018, 0, .28, v - .018, v + .018, "drewno_ciemne", .002)
            for k in range(3):
                for s in (-1, 1):
                    g.bar(-.19, .19, .02 + k * .09, .09 + k * .09, s * .150 - .008, s * .150 + .008, "drewno_jasne", .003); g.bar(s * .19 - .008, s * .19 + .008, .02 + k * .09, .09 + k * .09, -.15, .15, "drewno_jasne", .003)
            g.bar(-.19, .19, .015, .03, -.15, .15, "drewno_ciemne", .002)
    for i, a in enumerate((-.09, -.02, .06)):
        g.turn(-1.10 + a, .32, -.72 + .04 * (i % 2), [(0, 0), (.028, 0), (.030, .010), (.030, .15), (.012, .19), (.012, .25), (.014, .26), (0, .26)], ("bl_zielona", "bursztyn", "bl_zielona")[i], 14)
    g.turn(1.06, 0, -.72, [(0, 0), (.16, 0), (.19, .46), (.20, .47), (.20, .49), (0, .49)], "stal", 26); g.turn(1.06, .49, -.72, [(.215, 0), (.21, .03), (.10, .07), (.03, .08), (.03, .10), (0, .10)], "stal", 26)
    for y in (.12, .24, .36):
        g.turn(1.06, y, -.72, [(.176 + y * .06, 0), (.182 + y * .06, .008), (.176 + y * .06, .016)], "stal", 26)
    g.tube([(0, 1.60, -1.06), (0, 2.02, -1.06), (0, 2.08, -.80), (0, 1.98, -.62)], .016, "czarny", 10, .06); g.turn(0, 1.86, -.60, [(.17, 0), (.165, .012), (.05, .11), (.03, .14), (0, .14)], "ks_wino", 28); g.ball(0, 1.865, -.60, .045, .045, .045, "swiatlo", 16, 10)


@item
def kostka(g):
    """Kostka 0,09 m, środek w zerze. Oczka: +Y 1, -Y 6, +Z 2, -Z 5, +X 3, -X 4."""
    a = .045; g.pad(-a, a, -a, a, -a, a, "bl_czerwona", .014)
    P = {1: [(0, 0)], 2: [(-1, 1), (1, -1)], 3: [(-1, 1), (0, 0), (1, -1)], 4: [(-1, 1), (1, 1), (-1, -1), (1, -1)], 5: [(-1, 1), (1, 1), (0, 0), (-1, -1), (1, -1)], 6: [(-1, 1), (1, 1), (-1, 0), (1, 0), (-1, -1), (1, -1)]}
    for n, d in ((1, (0, 1, 0)), (6, (0, -1, 0)), (2, (0, 0, 1)), (5, (0, 0, -1)), (3, (1, 0, 0)), (4, (-1, 0, 0))):
        d = V(*d); u = V(1, 0, 0) if abs(d[0]) < .5 else V(0, 0, 1); v = np.cross(d, u); r = .0085 if n > 1 else .013
        for p, q in P[n]:
            g.turn(*(d * (a - .0002) + u * p * .022 + v * q * .022), [(r, 0), (r * .9, .0012), (0, .0014)], "ks_krem", 14, tuple(d))


# --- 8. trzy kubki -----------------------------------------------------------------------------------------

@item
def kubki_stol(g):
    """Stolik cwaniaka: dwa kartony i dykta z suknem, blat y = 0,74; tabliczkę (0,54 x 0,37) kładzie gra na z = 0,262."""
    g.rbox(-.40, .40, 0, .40, -.22, .22, "karton", .010); g.rbox(-.36, .36, .40, .71, -.20, .20, "karton", .010)
    for y, w in ((.0, .22), (.40, .20)):
        g.poly([V(-.03, y + .01, w + .001), V(.03, y + .01, w + .001), V(.03, y + .30, w + .001), V(-.03, y + .30, w + .001)], "@tasma", V(0, 0, 1))
    g.rbox(-.66, .66, .705, .728, -.28, .28, "drewno_jasne", .004); g.rbox(-.63, .63, .724, .740, -.25, .25, "ks_sukno", .005)
    for x, z in ((-.56, -.16), (-.52, -.18)):
        g.turn(x, .74, z, [(0, 0), (.02, 0), (.02, .012), (0, .012)], "zloto", 16)


@item
def kubek(g):
    """Blaszany kubek dnem do góry; zero na środku otwartej krawędzi."""
    g.turn(0, 0, 0, [(.056, .004), (.060, 0), (.066, .003), (.066, .010), (.061, .014), (.056, .060), (.050, .122), (.046, .130), (.040, .132), (.036, .127), (0, .127)], "ks_mosiadz", 34); g.turn(0, 0, 0, [(.058, .002), (.048, .118), (0, .118)], "czarny", 26)
    for y in (.040, .092):
        g.turn(0, y, 0, [(.0595 - y * .07, 0), (.0620 - y * .07, .004), (.0595 - y * .07, .008)], "ks_wino", 34)


@item
def nos(g):
    """Czerwony nos klauna: tego szukacie."""
    g.ball(0, .030, 0, .031, .030, .031, "bl_czerwona", 24, 16)


# --- 9. kartony --------------------------------------------------------------------------------------------

@item
def kartony_stol(g):
    """Paleta na beczkach, blat y = 0,72, 1,02 x 1,02; tablica z tyłu (szyld 1,14 x 0,29, środek y = 1,32, z = -0,585)."""
    for x in (-.30, .30):
        for z in (-.30, .30):
            g.turn(x, 0, z, [(0, 0), (.17, 0), (.18, .01), (.17, .02), (.17, .20), (.18, .21), (.17, .22), (.17, .40), (.18, .41), (.17, .42), (.17, .60), (.18, .61), (0, .61)], ("bl_niebieska", "bl_czerwona")[(x > 0) ^ (z > 0)], 26)
    for i in range(3):
        g.bar(-.52, .52, .61, .66, -.50 + i * .45, -.40 + i * .45, "drewno_ciemne", .003)
    for i in range(8):
        g.bar(-.52 + i * .1315, -.40 + i * .1315, .66, .690, -.52, .52, "drewno_jasne", .003)
    g.rbox(-.51, .51, .688, .720, -.51, .51, "karton", .004)
    for s in (-1, 1):
        g.tube([(s * .50, .0, -.62), (s * .50, 1.52, -.62)], .018, "drewno_ciemne", 10)
    g.rbox(-.60, .60, 1.15, 1.49, -.61, -.590, "drewno_ciemne", .006)


def pudelko(g, opened):
    w, h = .076, .115; t = .004
    if not opened:
        g.rbox(-w, w, 0, h, -w, w, "karton", .004); return
    for s in (-1, 1):
        g.bar(min(s * w, s * (w - t)), max(s * w, s * (w - t)), 0, h, -w, w, "karton", .001); g.bar(-w, w, 0, h, min(s * w, s * (w - t)), max(s * w, s * (w - t)), "karton", .001)
        for q in (1, -1):
            n = V(.5 * s, .86, 0) * q; g.poly([V(s * w, h, -w), V(s * w, h, w), V(s * (w + .058), h - .030, w), V(s * (w + .058), h - .030, -w)], "@karton", n); n = V(0, .86, .5 * s) * q; g.poly([V(-w, h, s * w), V(w, h, s * w), V(w, h - .030, s * (w + .050)), V(-w, h - .030, s * (w + .050))], "@karton", n)
    g.bar(-w, w, 0, .004, -w, w, "drewno_ciemne", .001)


@item
def karton_maly(g):
    """Zamknięty kartonik 0,152 x 0,115; wierzch (obrazek) kładzie gra."""
    pudelko(g, False)


@item
def karton_otwarty(g):
    pudelko(g, True)


@item
def petarda(g):
    """Laska dynamitu z lontem, stoi w kartonie."""
    for x, z in ((-.022, 0), (.022, 0), (0, .034)):
        g.turn(x, .004, z, [(0, 0), (.019, 0), (.020, .003), (.020, .118), (.018, .121), (0, .121)], "bl_czerwona", 18)
    g.turn(0, .050, .011, [(.044, 0), (.045, .003), (.045, .019), (.044, .022)], "czarny", 22); g.curve([(0, .12, .02), (.006, .15, .03), (-.012, .165, .02), (.004, .185, .01)], .003, "sznur", 7); g.ball(.004, .188, .010, .009, .010, .009, "neon_zolty", 10, 7)


@item
def kasa(g):
    """Zwitek banknotów z gumką."""
    for i in range(5):
        g.rbox(-.050 + .002 * (i % 2), .050 + .002 * (i % 2), .006 + i * .010, .015 + i * .010, -.026, .026, "bl_mieta", .001)
    g.bar(-.012, .012, .004, .058, -.028, .028, "ks_krem", .001)


# --- 10. czwarte bez windy ---------------------------------------------------------------------------------

@item
def czwarte(g):
    """Domek dla lalek: wnęka 1,20 x 1,88 od y = 0,42 (obrazek na z = -0,115), dach, cokół. Drzwi i drzwiczki wstawia gra (tower_game.gd)."""
    g.rbox(-.70, .70, 0, .36, -.24, .20, "ks_mahon", .014); g.rbox(-.74, .74, .35, .42, -.26, .24, "ks_beton", .010)
    for s in (-1, 1):
        F.rb(g.front(.20), min(s * .05, s * .64), max(s * .05, s * .64), .06, .30, 0, .012, "@ks_wino", .007); g.rbox(min(s * .60, s * .68), max(s * .60, s * .68), .42, 2.32, -.22, .10, "ks_cegla", .008)
    g.rbox(-.68, .68, .42, 2.32, -.24, -.12, "ks_cegla", .008)
    for i in range(1, 8):
        g.bar(-.60, .60, .42 + i * .235 - .009, .42 + i * .235 + .001, -.12, .06, "drewno_jasne", .002)
    g.rbox(-.72, .72, 2.30, 2.36, -.26, .14, "ks_mahon", .010)
    for q in (1, -1):                                                   # dach z dachówką
        for i in range(6):
            a, b = i / 6, (i + 1) / 6; P = lambda t, z: V(q * .76 * (1 - t), 2.36 + .34 * t, z); g.poly([P(a, -.28), P(a, .16), P(b, .16), P(b, -.28)], "@" + ("bl_czerwona", "ks_wino")[i % 2], V(q * .4, 1, 0))
        g.poly([V(q * .76, 2.36, .155 * 1), V(0, 2.36, .155), V(0, 2.70, .155)], "@ks_krem", V(0, 0, 1)); g.poly([V(q * .76, 2.36, -.275), V(0, 2.36, -.275), V(0, 2.70, -.275)], "@ks_krem", V(0, 0, -1))
    g.turn(0, 2.48, .156, [(0, 0), (.062, 0), (.062, .010), (.050, .014), (0, .014)], "ks_mosiadz", 26, (0, 0, 1)); g.rbox(.34, .46, 2.42, 2.74, -.14, -.02, "ks_cegla", .006)


@item
def drzwiczki(g):
    """Skrzydło 0,12 x 0,178: zawias w x = 0, otwiera się do gracza."""
    g.rbox(0, .120, 0, .178, -.005, .005, "ks_mosiadz", .002); g.rbox(.008, .112, .008, .170, .004, .010, "ks_wino", .002)
    for y0, y1 in ((.016, .080), (.092, .162)):
        F.rb(g.front(.010), .020, .100, y0, y1, 0, .004, "@ks_wino_c", .002)
    g.ball(.102, .088, .017, .0065, .0065, .0065, "zloto", 12, 8)


@item
def oscieznica(g):
    for x0, x1, y0, y1 in ((-.008, .002, 0, .186), (.118, .128, 0, .186), (-.008, .128, .178, .190)):
        g.bar(x0, x1, y0, y1, -.010, .012, "ks_krem", .002)
    g.poly([V(0, 0, -.006), V(.12, 0, -.006), V(.12, .178, -.006), V(0, .178, -.006)], "@czarny", V(0, 0, 1))


# --- 11. babcia --------------------------------------------------------------------------------------------

# Jezdnia 3,20 x 5,60 (10 pasów po 0,56) od z = 0 w głąb (-Z); krawężniki przed i za nią, tunele po bokach (cross_game.gd).
@item
def babcia_ulica(g):
    L = 5.60
    g.rbox(-2.05, 2.05, 0, .10, .0, .80, "ks_beton", .012); g.rbox(-2.05, 2.05, 0, .10, -L - .80, -L, "ks_beton", .012); g.rbox(-1.70, 1.70, 0, .035, -L, .0, "czarny", .004)
    for z in (-.03, -L + .0):
        for i in range(9):
            g.bar(-1.98 + i * .44, -1.76 + i * .44, .030, .104, z + .028 - .02, z + .028 + .008, ("ks_krem", "bl_czerwona")[i % 2], .003)
    for s in (-1, 1):                                                   # ściany z bramami, skąd wyjeżdżają auta
        x0, x1 = sorted((s * 1.62, s * 2.04)); g.rbox(x0, x1, .62, .92, -L, 0, "ks_cegla", .010); g.rbox(x0 - .02, x1 + .02, .90, .96, -L - .02, .02, "ks_beton", .008)
        for i in range(11):
            z = -i * .56; g.rbox(x0, x1, 0, .64, z - .045, z + .045, "ks_cegla", .006)
        g.poly([V(s * 2.03, 0, -L), V(s * 2.03, 0, 0), V(s * 2.03, .62, 0), V(s * 2.03, .62, -L)], "@czarny", V(-s, 0, 0)); g.poly([V(s * 2.05, 0, -L), V(s * 2.05, 0, 0), V(s * 2.05, .92, 0), V(s * 2.05, .92, -L)], "@ks_cegla", V(s, 0, 0))
        bulbs(g, [(s * 1.615, .76, -.28 - i * .56) for i in range(10)], .022)
        g.tube([(s * 1.55, .10, .58), (s * 1.55, 1.75, .58)], .022, "alu", 12); g.tube([(s * 1.55, .10, -L - .5), (s * 1.55, 1.9, -L - .5)], .022, "alu", 12)
    g.rbox(-1.62, 1.62, 1.55, 1.95, -L - .54, -L - .48, "ks_noc", .008); bulbs(g, between((-1.58, 1.93, -L - .47), (1.58, 1.93, -L - .47), 24) + between((1.58, 1.57, -L - .47), (-1.58, 1.57, -L - .47), 24), .013)


@item
def chustka(g):
    """Chustka babci na kask, zero w środku głowy; przód -Z."""
    g.loft([((0, -.12, .02), (.20, 0, 0), (0, 0, .20)), ((0, .02, .03), (.232, 0, 0), (0, 0, .235)), ((0, .14, .03), (.215, 0, 0), (0, 0, .225)), ((0, .24, .03), (.150, 0, 0), (0, 0, .160)), ((0, .285, .03), (.05, 0, 0), (0, 0, .055)), ((0, .29, .03), (.003, 0, 0), (0, 0, .003))], "tk_bordo", 32)
    r = random.Random(2)
    for i in range(26):
        a, y = r.uniform(.3, math.pi - .3), r.uniform(-.04, .20); k = math.sqrt(max(0, 1 - max(0, (y - .02) / .28) ** 2)); g.ball(math.cos(a) * .236 * k, y, .03 + math.sin(a) * .24 * k, .016, .016, .010, "ks_krem", 8, 5)
    for slot, v in g.mat.items():                                       # twarz odsłonięta
        g.mat[slot] = [q for i in range(0, len(v), 3) for q in v[i:i + 3] if not (sum(p[2] for p in v[i:i + 3]) / 3 < -.07 and sum(p[1] for p in v[i:i + 3]) / 3 < .13)]
    for slot, v in g.mat.items():                                       # na kask: o tyle większa
        g.mat[slot] = [(p[0] * 1.32, p[1] * 1.12, p[2] * 1.32) + tuple(p[3:]) for p in v]
    for s in (-1, 1):
        g.pad(min(s * .02, s * .11), max(s * .02, s * .11), -.245, -.185, -.20, -.17, "tk_bordo", .014)
    g.ball(0, -.215, -.185, .026, .026, .020, "tk_bordo", 14, 9)


@item
def torebka(g):
    g.pad(-.11, .11, -.20, -.04, -.045, .045, "sk_czarna", .025); g.tube([(-.07, -.05, 0), (-.05, .03, 0), (.05, .03, 0), (.07, -.05, 0)], .007, "sk_czarna", 8, .03); g.ball(0, -.05, .045, .014, .010, .008, "zloto", 12, 8)


# --- 12. lotto ---------------------------------------------------------------------------------------------

@item
def betoniarka(g):
    """Podstawa: stelaż na kołach, rynna i stojak na pięć kul. Bęben osobno (betoniarka_beben), oś w (-0,42, 1,02, -0,20)."""
    for s in (-1, 1):
        g.tube([(-.42 + s * .30, .02, .10), (-.42 + s * .24, 1.02, -.20)], .020, "pomaranczowy", 12); g.tube([(-.42 + s * .30, .16, -.52), (-.42 + s * .24, 1.02, -.20)], .020, "pomaranczowy", 12); g.wheel(-.42 + s * .35, .16, -.52, .16, .07); g.turn(-.42 + s * .24, 1.02, -.20, [(0, -.03), (.05, -.03), (.05, .03), (0, .03)], "stal", 20, (1, 0, 0))
    g.tube([(-.77, .16, -.52), (-.07, .16, -.52)], .014, "stal", 10); g.tube([(-.72, .04, .10), (-.12, .04, .10)], .016, "pomaranczowy", 10); g.rbox(-.92, -.76, .62, .94, -.34, -.06, "zolty", .014); g.turn(-.84, .78, -.055, [(0, 0), (.04, 0), (.036, .012), (0, .014)], "bl_czerwona", 20, (0, 0, 1))
    # rynna w prawo i stojak
    a, b = V(-.24, .92, .30), V(.30, .74, .30)
    for z in (-.055, .055):
        g.tube([tuple(a + V(0, .03, z)), tuple(b + V(0, .03, z))], .008, "stal", 8)
    g.poly([a + V(0, 0, -.055), a + V(0, 0, .055), b + V(0, 0, .055), b + V(0, 0, -.055)], "@alu", V(.3, 1, 0)); g.poly([a + V(0, -.002, -.055), a + V(0, -.002, .055), b + V(0, -.002, .055), b + V(0, -.002, -.055)], "@alu", V(-.3, -1, 0)); g.tube([(.0, .0, .30), (.0, .82, .30)], .014, "stal", 8)
    g.rbox(.28, 1.00, .0, .64, .16, .44, "ks_mahon", .012); g.rbox(.26, 1.02, .63, .665, .14, .46, "ks_mosiadz", .006)
    for i in range(5):
        g.turn(.36 + i * .14, .664, .30, [(.040, 0), (.056, 0), (.058, .012), (.046, .014), (.040, .004)], "ks_mosiadz", 24)


@item
def betoniarka_beben(g):
    """Bęben: oś obrotu = +Z (otwór), zero w osi przechyłu."""
    g.turn(0, 0, -.30, [(0, 0), (.14, .0), (.26, .10), (.33, .24), (.34, .34), (.30, .46), (.21, .60), (.215, .62), (.19, .62)], "pomaranczowy", 40, (0, 0, 1)); g.turn(0, 0, -.28, [(0, 0), (.13, .01), (.25, .11), (.32, .25), (.32, .34), (.28, .45), (.19, .60)], "ks_beton", 36, (0, 0, 1))
    g.ring((0, 0, -.02), (0, 0, 1), .345, .014, "stal", 44, 8)
    for i in range(18):
        a = TAU * i / 18; g.bar(math.cos(a) * .352 - .012, math.cos(a) * .352 + .012, math.sin(a) * .352 - .012, math.sin(a) * .352 + .012, -.045, .005, "stal", .002)
    for i in range(3):
        a = TAU * i / 3; u = V(math.cos(a), math.sin(a), 0); w = V(-math.sin(a), math.cos(a), 0)
        for q in (1, -1):
            g.poly([u * .30 + V(0, 0, -.10), u * .19 + w * .05 + V(0, 0, -.06), u * .16 + w * .07 + V(0, 0, .20), u * .26 + V(0, 0, .20)], "@stal", w * q)


@item
def lotto_lada(g):
    """Pochyły pulpit z kuponem 0,80 x 0,56: środek (0, 0,86, 1,06), pochył 28 stopni."""
    g.rbox(-.42, .42, 0, .07, .88, 1.24, "ks_wino_c", .012); g.rbox(-.38, .38, .06, .74, .92, 1.20, "ks_wino", .012)
    with g.at((0, .845, 1.06), rx=28):
        g.rbox(-.45, .45, -.030, .010, -.33, .33, "ks_mahon", .010); g.tube([(-.43, .012, .325), (.43, .012, .325)], .009, "ks_mosiadz", 8)
