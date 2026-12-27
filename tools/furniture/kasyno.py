"""Gry kasyna -> assets/models/kasyno/<nazwa>.glb

    python tools/furniture/kasyno.py [nazwa ...]      potem import w Godocie

Te same klocki i zasady co gear.py i minigry.py: metry, środek podstawy w (0, 0, 0), przód (gracz) w stronę +Z. Części ruchome mają zero w osi obrotu.
Obrazki (szyldy, sukno, bębny) kładzie gra: tools/textures/kasyno.py. Wymiary, od których zależy gra, są też w scripts/casino/games/*.gd.
"""
import math
import os
import random
import sys

import numpy as np

import build as B
import hq  # noqa: F401  materiały sd_*
import minigry  # noqa: F401  materiały mg_*
from build import F, I, V
from gear import G, TAU

OUT = "assets/models/kasyno"
ALL = {}

for _k, _t, _c, _r in (("ks_wino", "farba", (.50, .11, .16), .55), ("ks_wino_c", "farba", (.33, .07, .12), .6), ("ks_sukno", "tkanina", (.13, .38, .29), .95), ("ks_mosiadz", "farba", (.95, .72, .30), .35),
                       ("ks_mahon", "drewno_gladkie", (.47, .19, .125), .55), ("drewno_ciemne", "drewno_gladkie", (.42, .255, .165), .68), ("drewno_jasne", "drewno_gladkie", (.82, .58, .35), .72), ("ks_noc", "farba", (.16, .13, .24), .7), ("ks_krem", "farba", (.98, .92, .78), .6), ("ks_roz", "farba", (.94, .42, .56), .5),
                       ("ks_welur", "tkanina", (.72, .10, .16), .8), ("ks_cegla", "tynk_zewn", (.62, .32, .25), .95), ("ks_beton", "tynk_gladki", (.55, .55, .58), .95)):
    I.MATS[_k] = (_t, _c, _r, 0)


def item(fn):
    ALL[fn.__name__] = fn
    return fn


def bulbs(g, pts, r=.013, slots=("neon_zolty", "swiatlo"), n=(10, 6)):
    """Żarówki jak na karuzeli, na zmianę w dwóch kolorach."""
    for i, p in enumerate(pts):
        g.ball(*p, r, r, r * .85, slots[i % len(slots)], *n)


def between(a, b, n):
    a, b = V(*a), V(*b)
    return [tuple(a + (b - a) * (i / (n - 1))) for i in range(n)]


# --- żetony ------------------------------------------------------------------------------------------------

def zeton(g, c):
    r, h = .0205, .0100
    g.turn(0, 0, 0, [(0, 0), (r - .0015, 0), (r, .0015), (r, h - .0015), (r - .0015, h), (r * .70, h), (r * .68, h - .0008), (0, h - .0008)], c, 24)
    for i in range(6):
        a = TAU * i / 6; d = V(math.cos(a), 0, math.sin(a)); s = V(-math.sin(a), 0, math.cos(a)); w = .0042
        P = lambda u, v, y: d * u + s * v + V(0, y, 0)
        e = r + .0004
        g.poly([P(e, -w, .0008), P(e, w, .0008), P(e, w, h - .0008), P(e, -w, h - .0008)], "@ks_krem", d)
        g.poly([P(r * .74, -w * .8, h + .0003), P(r * .97, -w, h + .0003), P(r * .97, w, h + .0003), P(r * .74, w * .8, h + .0003)], "@ks_krem", V(0, 1, 0))


@item
def zeton_a(g):
    zeton(g, "bl_czerwona")


@item
def zeton_b(g):
    zeton(g, "bl_niebieska")


@item
def zeton_c(g):
    zeton(g, "zolty")


# --- 1. bandyta --------------------------------------------------------------------------------------------

# Okno na bębny: x +-0,215, y od 0,925 do 1,255, szyba na z = 0,235 (slot_game.gd WINDOW).
@item
def bandyta(g):
    """Automat z trzema bębnami. Wajcha osobno (bandyta_wajcha), oś w (0,37, 0,98, 0,02)."""
    X, back = .33, -.30
    prof = [(0, .27), (.09, .29), (.60, .29), (.70, .36), (.755, .375), (.80, .34), (.90, .245), (1.28, .235), (1.33, .26), (1.36, .285), (1.70, .285), (1.76, .24), (1.80, .14)]
    for s in (-1, 1):
        x0, x1 = sorted((s * X, s * (X - .040)))
        for (y0, z0), (y1, z1) in zip(prof, prof[1:]):
            for x, n in ((x0, -1), (x1, 1)):
                g.poly([V(x, y0, back), V(x, y0, z0), V(x, y1, z1), V(x, y1, back)], "@ks_wino", V(n, 0, 0))
            g.poly([V(x0, y0, z0), V(x1, y0, z0), V(x1, y1, z1), V(x0, y1, z1)], "@ks_wino", V(0, z0 - z1, y1 - y0))
        g.poly([V(x0, 1.80, back), V(x1, 1.80, back), V(x1, 1.80, .14), V(x0, 1.80, .14)], "@ks_wino", V(0, 1, 0))
        g.tube([(s * (X - .020), y, z + .004) for y, z in prof], .012, "ks_mosiadz", 10)
    w = X - .040
    flat = lambda y0, z0, y1, z1, slot, u=w: g.poly([V(-u, y0, z0), V(u, y0, z0), V(u, y1, z1), V(-u, y1, z1)], "@" + slot, V(0, z0 - z1, y1 - y0))
    flat(0, .24, .60, .27, "ks_noc"); g.poly([V(-X, 0, back), V(X, 0, back), V(X, 1.80, back), V(-X, 1.80, back)], "@ks_wino_c", V(0, 0, -1))
    flat(1.76, .22, 1.801, .12, "ks_wino"); g.poly([V(-w, 1.80, back), V(w, 1.80, back), V(w, 1.80, .12), V(-w, 1.80, .12)], "@ks_wino", V(0, 1, 0))
    # taca na monety
    g.rbox(-.21, .21, .10, .135, .24, .40, "ks_mosiadz", .010); g.rbox(-.21, .21, .13, .20, .38, .405, "ks_mosiadz", .008)
    for s in (-1, 1):
        g.rbox(s * .205 - .012, s * .205 + .012, .13, .20, .25, .40, "ks_mosiadz", .006)
    r = random.Random(3)
    for _ in range(16):
        with g.at((r.uniform(-.16, .16), .140 + r.uniform(0, .02), r.uniform(.28, .36)), r.uniform(-25, 25), r.uniform(0, 180)):
            g.turn(0, 0, 0, [(0, 0), (.017, 0), (.018, .002), (.017, .004), (0, .004)], "zloto", 14)
    F.rb(g.front(.27), -.12, .12, .19, .215, 0, .004, "@czarny", .001)
    # pulpit z trzema guzikami
    flat(.60, .27, .70, .345, "ks_noc"); flat(.70, .345, .757, .366, "ks_mosiadz"); g.poly([V(-w, .757, .366), V(w, .757, .366), V(w, .905, .232), V(-w, .905, .232)], "@ks_noc", V(0, .134, .148))
    n = F.unit(V(0, .134, .148)); at = lambda x, t: V(x, .757 + .148 * t, .366 - .134 * t)
    for x, c, k in ((-.17, "bl_niebieska", .85), (0, "bl_czerwona", 1.35), (.17, "zolty", .85)):
        g.turn(*at(x, .42), [(.034 * k, 0), (.034 * k, .006), (.028 * k, .009)], "ks_mosiadz", 24, tuple(n)); g.turn(*at(x, .42), [(.027 * k, .005), (.027 * k, .014), (.020 * k, .021), (0, .023)], c, 24, tuple(n))
    # głębokie okno: czarna wnęka z mosiężną ramą i kreska wygranej
    y0, y1, u, z = .925, 1.255, .215, .235
    g.poly([V(-w, .905, .232), V(w, .905, .232), V(w, y0, z), V(-w, y0, z)], "@ks_noc", V(0, 0, 1)); g.poly([V(-w, y1, z), V(w, y1, z), V(w, 1.30, .235), V(-w, 1.30, .235)], "@ks_noc", V(0, 0, 1))
    for s in (-1, 1):
        a, b = sorted((s * u, s * w)); g.poly([V(a, y0, z), V(b, y0, z), V(b, y1, z), V(a, y1, z)], "@ks_noc", V(0, 0, 1))
        g.poly([V(s * u, y0, z), V(s * u, y1, z), V(s * u, y1, .06), V(s * u, y0, .06)], "@czarny", V(-s, 0, 0))
        g.tube([(s * .0725, y0, z + .002), (s * .0725, y1, z + .002)], .0035, "ks_mosiadz", 8)
        g.turn(s * .240, 1.09, z, [(.020, 0), (.020, .004), (0, .020)], "bl_czerwona", 3, (0, 0, 1))
    g.poly([V(-u, y0, z), V(u, y0, z), V(u, y0, .06), V(-u, y0, .06)], "@czarny", V(0, 1, 0)); g.poly([V(-u, y1, z), V(u, y1, z), V(u, y1, .06), V(-u, y1, .06)], "@czarny", V(0, -1, 0))
    g.poly([V(-u, y0, .06), V(u, y0, .06), V(u, y1, .06), V(-u, y1, .06)], "@czarny", V(0, 0, 1))
    g.tube([(-u, y0, z), (u, y0, z), (u, y1, z), (-u, y1, z), (-u, y0, z)], .009, "ks_mosiadz", 10, .012)
    # daszek z szyldem (obrazek kładzie gra na z = 0,288) i żarówki wokół
    flat(1.30, .235, 1.36, .283, "ks_noc"); flat(1.36, .283, 1.70, .283, "czarny"); flat(1.70, .283, 1.76, .22, "ks_noc")
    bulbs(g, between((-.275, 1.350, .288), (.275, 1.350, .288), 12) + between((.302, 1.385, .296), (.302, 1.675, .296), 7) + between((.275, 1.712, .284), (-.275, 1.712, .284), 12) + between((-.302, 1.675, .296), (-.302, 1.385, .296), 7), .011)
    # kogut na dachu
    g.turn(0, 1.80, -.04, [(0, 0), (.075, 0), (.075, .018), (.060, .024), (0, .024)], "ks_mosiadz", 28); g.turn(0, 1.822, -.04, [(.052, 0), (.054, .050), (.040, .082), (0, .096)], "neon", 28, soft=True)
    # gniazdo wajchy
    g.turn(X, .98, .02, [(.060, 0), (.060, .016), (.046, .026), (.030, .030), (0, .030)], "ks_mosiadz", 28, (1, 0, 0))


@item
def bandyta_wajcha(g):
    """Wajcha w pionie: zero w osi, ramię w górę, gałka na 0,36."""
    g.turn(0, 0, 0, [(0, 0), (.026, 0), (.026, .036), (.018, .042), (0, .042)], "stal", 22, (1, 0, 0))
    g.tube([(.026, 0, 0), (.040, .10, 0), (.040, .33, 0)], .011, "chrom", 12, .04); g.ball(.040, .36, 0, .040, .040, .040, "bl_czerwona", 22, 14)


# --- 2. koło fortuny ---------------------------------------------------------------------------------------

# Oś koła w (0, 1,36, 0), promień 0,90; obrazek kładzie gra 0,012 przed tarczą (wheel_game.gd HUB, R).
@item
def kolo_stojak(g):
    g.rbox(-.62, .62, 0, .10, -.42, .22, "ks_wino_c", .020); g.rbox(-.56, .56, .10, .16, -.38, .16, "ks_wino", .016)
    for s in (-1, 1):
        g.tube([(s * .50, .14, -.28), (s * .10, 1.36, -.20)], .034, "ks_mosiadz", 16); g.tube([(s * .47, .16, .06), (s * .16, .78, -.18)], .022, "ks_mosiadz", 14)
        g.ball(s * .56, .17, .16, .034, .034, .034, "ks_mosiadz", 16, 10)
    g.turn(0, 1.36, -.26, [(0, 0), (.10, 0), (.11, .010), (.11, .12), (.07, .14), (.045, .15), (.045, .23), (0, .23)], "stal", 28, (0, 0, 1))
    # wspornik strzałki na górze
    g.tube([(0, 1.44, -.23), (0, 2.36, -.23), (0, 2.40, -.10), (0, 2.38, .03)], .020, "ks_mosiadz", 14, .06)
    F.rb(g.front(.16), -.30, .30, .115, .150, 0, .006, "@ks_mosiadz", .002)


@item
def kolo_tarcza(g):
    """Tarcza z kołkami, zero w osi, przód +Z. 50 kołków na granicach pól (pole 0 jest na górze)."""
    R = .90
    g.turn(0, 0, -.045, [(0, 0), (R - .02, 0), (R, .012), (R, .040), (R - .015, .050), (0, .050)], "ks_wino_c", 36, (0, 0, 1))
    n = 72                                                              # obręcz
    g.ring((0, 0, .006), (0, 0, 1), R - .006, .016, "ks_mosiadz", n, 8)
    for i in range(50):
        a = TAU * (i + .5) / 50
        g.turn(math.sin(a) * (R - .026), math.cos(a) * (R - .026), .005, [(.0065, 0), (.0065, .030), (.004, .036), (0, .037)], "ks_mosiadz", 8, (0, 0, 1))
    g.turn(0, 0, .008, [(0, 0), (.150, 0), (.152, .010), (.120, .030), (.060, .036), (.052, .060), (.030, .074), (0, .076)], "ks_mosiadz", 36, (0, 0, 1))
    for i in range(6):
        a = TAU * i / 6; g.ball(math.cos(a) * .105, math.sin(a) * .105, .032, .013, .013, .013, "bl_czerwona", 12, 8)


@item
def kolo_strzalka(g):
    """Języczek na górze: oś w zerze, koniec w dół."""
    g.turn(0, 0, -.012, [(0, 0), (.030, 0), (.030, .034), (0, .034)], "stal", 20, (0, 0, 1))
    g.pad(-.016, .016, -.110, .010, .0, .016, "bl_czerwona", .007); g.loft([((0, -.105, .008), (.016, 0, 0), (0, 0, .008)), ((0, -.150, .008), (.003, 0, 0), (0, 0, .003))], "bl_czerwona", 12)


@item
def kolo_lada(g):
    """Lada na zakłady: blat 1,56 x 0,36 na wysokości 0,80 (pola kładzie gra), przodem do graczy."""
    g.rbox(-.80, .80, 0, .08, -.16, .16, "ks_wino_c", .014); g.rbox(-.76, .76, .06, .76, -.13, .13, "ks_wino", .012)
    for i in range(5):
        x = -.60 + i * .30; F.rb(g.front(.13), x - .12, x + .12, .16, .66, 0, .010, "@ks_wino_c", .006); F.rb(g.front(.14), x - .10, x + .10, .18, .64, 0, .004, "@ks_wino", .004)
        g.turn(x, .41, .144, [(0, 0), (.026, 0), (.024, .008), (0, .012)], "ks_mosiadz", 20, (0, 0, 1))
    g.rbox(-.82, .82, .755, .798, -.20, .20, "ks_mahon", .012); g.tube([(-.80, .765, .204), (.80, .765, .204)], .010, "ks_mosiadz", 10)


# --- 3. ruletka --------------------------------------------------------------------------------------------

def table_leg(g, x, z, h, slot="ks_mahon"):
    g.turn(x, 0, z, [(0, 0), (.052, 0), (.056, .014), (.040, .040), (.030, .070), (.046, .13), (.056, .20), (.044, .28), (.030, .33), (.034, .37), (.050, .40), (.052, h - .06), (.060, h - .04), (.060, h), (0, h)], slot, 26)


# Stół: blat na y = 0,80; misa koła w (-0,80, 0,80, 0), promień 0,36 (roulette_game.gd BOWL).
@item
def ruletka(g):
    A, D = 1.24, .50
    for x in (-1.0, 0, 1.0):
        for z in (-.34, .34):
            table_leg(g, x, z, .68)
    g.rbox(-A + .06, A - .06, .62, .73, -D + .06, D - .06, "ks_mahon", .012)
    # blat z dziurą na misę: cztery pola wokół kwadratu + pierścień
    cx, r = -.80, .375
    g.rbox(cx + r, A - .02, .73, .797, -D + .02, D - .02, "ks_sukno", .006)
    g.rbox(-A + .02, cx - r, .73, .797, -D + .02, D - .02, "ks_sukno", .006)
    for z0, z1 in ((-D + .02, -r), (r, D - .02)):
        g.rbox(cx - r - .004, cx + r + .004, .73, .797, z0, z1, "ks_sukno", .006)
    n = 48                                                              # rogi kwadratu do koła
    for i in range(n):
        a, b = TAU * i / n, TAU * (i + 1) / n
        sq = lambda q: V(math.cos(q), 0, math.sin(q)) * (r / max(abs(math.cos(q)), abs(math.sin(q))))
        ci = lambda q: V(math.cos(q), 0, math.sin(q)) * (r - .004)
        o = V(cx, .7972, 0); g.poly([o + ci(a), o + sq(a), o + sq(b), o + ci(b)], "@ks_sukno", V(0, 1, 0))
    for x0, x1, z0, z1 in ((cx + r, A - .02, -D + .02, D - .02), (-A + .02, cx - r, -D + .02, D - .02), (cx - r, cx + r, -D + .02, -r), (cx - r, cx + r, r, D - .02)):
        g.poly([V(x0, .7972, z0), V(x1, .7972, z0), V(x1, .7972, z1), V(x0, .7972, z1)], "@ks_sukno", V(0, 1, 0))     # gładki wierzch bez szpar między płytami
    # banda: pikowana poręcz
    for s in (-1, 1):
        g.pad(-A - .03, A + .03, .770, .845, s * (D + .012) - .040, s * (D + .012) + .040, "ks_wino", .034); g.pad(s * (A + .012) - .040, s * (A + .012) + .040, .770, .845, -D - .03, D + .03, "ks_wino", .034)
        g.tube([(-A, .764, s * (D + .046)), (A, .764, s * (D + .046))], .007, "ks_mosiadz", 8)
        for i in range(17):
            g.ball(-A + .10 + i * (2 * A - .2) / 16, .808, s * (D + .052), .007, .007, .005, "ks_mosiadz", 10, 6)
    # misa: bieżnia kulki i drewniany brzeg
    g.turn(cx, .800, 0, [(.398, -.004), (.400, .020), (.392, .040), (.372, .046), (.356, .036), (.340, .010), (.306, -.012), (.296, -.020), (.296, -.060), (0, -.060)], "ks_mahon", 48)
    g.ring((cx, .842, 0), (0, 1, 0), .374, .007, "ks_mosiadz", 48, 8)
    for i in range(8):                                                  # romby, o które odbija się kulka
        a = TAU * i / 8; d = V(math.cos(a), 0, math.sin(a)); g.ball(cx + d[0] * .322, .800, d[2] * .322, .012, .006, .012, "ks_mosiadz", 10, 6)


@item
def ruletka_wirnik(g):
    """Środek koła: zero w osi, na poziomie pierścienia z numerami (promień 0,29). Pierścień kładzie gra."""
    g.turn(0, -.030, 0, [(0, 0), (.290, 0), (.292, .028), (.286, .030), (0, .030)], "ks_mahon", 48)
    g.turn(0, .002, 0, [(.166, 0), (.160, .008), (.100, .030), (.050, .044), (.030, .060), (.026, .075), (.034, .084), (.026, .098), (.012, .108), (0, .112)], "ks_mosiadz", 40)
    for i in range(4):
        a = TAU * i / 4 + .4; d = V(math.cos(a), 0, math.sin(a))
        g.tube([d * .02 + V(0, .078, 0), d * .088 + V(0, .070, 0)], .006, "ks_mosiadz", 10); g.ball(*(d * .092 + V(0, .070, 0)), .013, .013, .013, "ks_mosiadz", 14, 9)


def register(fn):
    return item(fn)


def main():
    import kasyno_gry  # noqa: F401  reszta gier
    import kasyno_karty  # noqa: F401
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        g = G(n)
        ALL[n](g)
        for key in ("b", "d"):
            assert not g.tri[key], f"{n}: ścianki bez materiału"
        g.scale_uv()
        g.write(f"{OUT}/{n}.glb")
        print(n, sum(len(v) for v in g.mat.values()) // 3, "trójkątów")


if __name__ == "__main__":
    sys.modules["kasyno"] = sys.modules["__main__"]
    main()
