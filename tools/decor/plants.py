"""Zieleń: drzewa, młode drzewka, krzewy, trawy, kwiaty, głazy."""
import math

from kit import TILES, Decor, V, unit

TRUNK = [-.28, .28, 0, 3.0, -.28, .28]


def lisciaste(name, h, y0, shape, tile, **k):
    g = Decor(name)
    g.tree(h, y0, shape, tile, **k)
    g.hit = TRUNK
    return g


def okragla(r, k=.8, low=.55):
    """Profil korony: najszersza na wysokości ok. 45%, u dołu `low` promienia."""
    return lambda t: r * (low + (1 - low) * math.sin(math.pi * min(1, t / .9) ** k * .5) if t < .45 else math.cos((t - .45) / .55 * 1.32) ** .7)


def dab(n):
    return lisciaste(n, 7.0, 2.1, okragla(2.55, .8, .8), "lisc_b", r=.27, limbs=11, size=1.15, puff=.78, rise=.35)


def klon(n):
    return lisciaste(n, 7.3, 1.9, okragla(2.3, .8, .7), "klon", r=.21, limbs=12, size=1.0, puff=.68, rise=.8)


def lipa(n):
    return lisciaste(n, 6.0, 1.6, okragla(2.1, .8, .75), "lisc_a", r=.19, limbs=11, size=.92, puff=.62, rise=.6, lean=(.12, 0))


def brzoza(n):
    return lisciaste(n, 7.6, 2.1, okragla(1.35, .8, .5), "brzoza", bark="birch", r=.125, limbs=14, size=.85, puff=.46, rise=1.1, lean=(.3, .1), sag=.75, cards=9, roots=0)


def topola(n):
    g = lisciaste(n, 8.6, .8, lambda t: .5, "lisc_c", r=.17, limbs=6, size=.7, puff=.3, rise=1.6, cards=2, fork=0)
    R = g.rng
    prof = lambda t: .92 * (.55 + 1.0 * t if t < .45 else (1 - (t - .45) / .56) ** .55)
    for i in range(230):     # strzeliste pędy tuż przy pniu
        t = (i + .5) / 230
        a, w = i * 2.39996 + R.uniform(-.3, .3), prof(t) * R.choice((.98, .85, .6)) * R.uniform(.88, 1.12)
        d = V(math.cos(a), 0, math.sin(a))
        g.card(d * w * .85 + V(0, .95 + 7.4 * t, 0), V(0, 1, 0) + d * R.uniform(.1, .55), d + V(-d[2], 0, d[0]) * R.uniform(-.8, .8), .88 * R.uniform(.8, 1.2),
               "lisc_c", (.30 + .45 * w / prof(t) + .25 * t) * R.uniform(.82, 1.1), nn=unit(d + V(0, .35, 0)))
    return g


def wierzba(n):
    g = lisciaste(n, 5.9, 2.7, okragla(2.1, .7, .9), "lisc_c", r=.29, limbs=9, size=.95, puff=.62, rise=.5, lean=(.25, .1), sag=.4, cards=8)
    R = g.rng
    for i in range(64):   # zasłona zwisających witek
        a = math.tau * i / 64 * 3 + R.uniform(-.1, .1)
        w = (2.35, 1.95, 1.45)[i % 3] * R.uniform(.92, 1.06)
        L = R.uniform(1.7, 2.6)
        y = (4.0, 4.6, 4.9)[i % 3] + R.uniform(-.2, .2)
        d = V(math.cos(a), 0, math.sin(a))
        g.card(d * w + V(.2, y - L / 2, .1), V(0, -1, 0) + d * .12, d + V(-d[2], 0, d[0]) * R.uniform(-.7, .7), L, "wierzba", (.95, .75, .6)[i % 3] * R.uniform(.85, 1.1), nn=V(d[0] * .85, .5, d[2] * .85), wide=.55)
    return g


def swierk(n, h=7.6, r=1.75):
    g = Decor(n)
    g.rod((0, -.15, 0), (0, h * .55, 0), .17 * h / 7.6 + .02, "bark", 8, .07)
    g.rod((0, h * .55, 0), (0, h - .25, 0), .07, "bark", 5, .015)
    g.fir(.75 * h / 7.6 + .25, h, r, 13 if h > 5 else 9, 10 if h > 5 else 8)
    g.hit = TRUNK
    return g


def sosna(n):
    g = Decor(n)
    R = g.rng
    P = [V(0, -.15, 0), V(.02, 1.6, 0), V(.15, 3.4, .04), V(.22, 4.9, .1), V(.42, 6.2, .1)]
    for i in range(4):
        g.rod(P[i], P[i + 1], (.24, .18, .145, .10)[i], "bark", 8, (.18, .145, .10, .04)[i])
    for a, y, L in ((.8, 2.5, .5), (3.6, 3.0, .4)):     # suche kikuty
        g.limb(V(.1, y, .02), V(.1 + math.cos(a) * L, y + .12, math.sin(a) * L), .03, .012, "bark", 4)
    for i in range(10):
        t = i / 10
        a, w, y = i * 2.4 + .4, (1.75 - 1.15 * t) * R.uniform(.8, 1.1), 4.1 + 2.2 * t
        d = V(math.cos(a), 0, math.sin(a))
        c = V(.25, y, .08) + d * w
        g.limb(V(.2 + t * .2, y - .35, .08), c, .06 - .03 * t, .015, "bark", 5)
        for q in range(13):
            b = q * 2.4 + R.random()
            e = V(math.cos(b) * .55, R.uniform(-.12, .24), math.sin(b) * .55) * R.uniform(.35, 1.0)
            p = c + e
            g.card(p, V(e[0], .75, e[2]) + d * .2, V(R.gauss(0, 1), .35, R.gauss(0, 1)), .78 * R.uniform(.8, 1.15), "sosna",
                   (.55 + .45 * t) * (.8 + .8 * max(0, e[1])), "needle", unit(d * .5 + e * .8 + V(0, .6, 0)))
    g.hit = TRUNK
    return g


# --- młode drzewka (uginają się pod autem) ---
def drzewko(n):
    g = lisciaste(n, 3.5, 1.15, okragla(.98, .8, .6), "lisc_a", r=.055, limbs=8, size=.62, puff=.38, rise=.9, cards=8, fork=1, roots=0)
    for s in (-1, 1):    # paliki i taśma
        g.rod((s * .32, -.1, 0), (s * .32, 1.15, 0), .03, "wood", 6)
    g.bar((-.32, 1.0, 0), (.32, 1.0, 0), .035, "wood")
    g.cyl(0, 0, .97, 1.04, .075, "black", 8, cap=False)
    return g


def owocowe(n):
    g = lisciaste(n, 3.1, .95, okragla(1.3, .8, .75), "lisc_c", r=.10, limbs=8, size=.66, puff=.42, rise=.4, cards=10, roots=0)
    for i in range(22):   # jabłka zwisające w zewnętrznej warstwie korony
        a, q = i * 2.4, .12 + .66 * (i / 22)
        w = okragla(1.3, .8, .75)(q) * .97
        p = V(math.cos(a) * w, 1.0 + 2.1 * q, math.sin(a) * w)
        g.ball(p, .07, "red", 0)
        g.bar(p + V(0, .06, 0), p + V(0, .13, 0), .012, "bark")
    return g


def wisnia(n):
    return lisciaste(n, 3.3, 1.2, okragla(1.35, .8, .7), "kwiat", slot="blossom", r=.10, limbs=9, size=.62, puff=.42, rise=.7, lean=(.15, .05), cards=11, roots=0)


def cyprys(n):
    g = Decor(n)
    R = g.rng
    g.rod((0, -.1, 0), (0, .5, 0), .06, "bark", 6)
    prof = lambda t: .40 * (.75 + .6 * t if t < .4 else (1 - (t - .4) / .6) ** .7)
    g.crown([(0, .85, 0, .33, .70, .33), (0, 1.7, 0, .32, .85, .32), (0, 2.45, 0, .18, .6, .18)], "needle", dens=0.0, dark=.4)
    g.tri["b"] = [v for v in g.tri["b"]]
    for i in range(120):
        t = i / 120
        a, w = i * 2.39996, prof(t)
        d = V(math.cos(a), 0, math.sin(a))
        g.card(d * w * .82 + V(0, .3 + 2.75 * t, 0), V(0, 1, 0) + d * .16, d + V(-d[2], 0, d[0]) * R.uniform(-.4, .4), .56 * R.uniform(.85, 1.15), "cyprys",
               (.55 + .45 * t) * R.uniform(.85, 1.1), "needle", unit(d + V(0, .35, 0)))
    g.hit = TRUNK
    return g


def swierczek(n):
    return swierk(n, 3.0, .95)


# --- krzewy ---
def krzak(name, blobs, slot="leaf", rough=.2, kwiat=0, sub=1, tile=None, **k):
    g = Decor(name)
    g.crown(blobs, slot, rough=rough, dark=.36, sub=sub, tile=tile, **k)
    for i in range(kwiat):       # kwiaty: pięć płatków i środek
        b = blobs[i % len(blobs)]
        a, e = i * 2.4 + g.rng.random(), g.rng.uniform(.1, 1.35)
        r = b[3:] if len(b) > 4 else [b[3]] * 3
        d = V(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e))
        g.bloom(V(*b[:3]) + d * V(*r) * 1.03, d, .075, g.rng.random())
    return g


def trawa(n, h, k):
    g = Decor(n)
    for i in range(k):
        g.tuft(g.rng.uniform(-.14, .14) * k ** .5, g.rng.uniform(-.14, .14) * k ** .5, h * g.rng.uniform(.75, 1), 6, h * .3, w=.022)
    return g


def laka(n):
    g = Decor(n)
    for i in range(6):
        g.tuft(g.rng.uniform(-.5, .5), g.rng.uniform(-.5, .5), .28, 6, .1)
    g.flowers(0, 0, 0, .6, 14, .28, .05)
    return g


def skala(n, parts):
    g = Decor(n)
    for p in parts:
        g.rock(*p)
    return g


def pien(n):
    g = Decor(n)
    g.cyl(0, 0, -.1, .38, .34, "bark", 11, r1=.28, cap=False)
    g.cyl(0, 0, .37, .38, .28, "wood", 11)
    for i in range(4):
        a = i * 1.6 + .3
        g.rod((math.cos(a) * .24, .14, math.sin(a) * .24), (math.cos(a) * .58, -.06, math.sin(a) * .58), .09, "bark", 5, .03)
    g.crown([(.25, .4, .1, .07, .03, .07), (-.24, .3, .16, .09, .03, .09)], "terracotta", sub=0)
    for q in (.09, .17, .24):   # słoje i pęknięcie
        g.ring((0, .382, 0), q, .004, "bark", 12, m=3)
    g.bar((0, .383, 0), (.2, .383, .15), .012, "black")
    return g


def zywoplot(n, H):
    """Przęsło żywopłotu 2 m wzdłuż Z (GardenFences): przycięta bryła z drobnych liści."""
    g = Decor(n)
    R = g.rng
    g.leafy = True
    i = TILES.index("gesty")
    x0, y0 = i % 4 / 4 + .004, i // 4 / 4 + .004
    for s in (-1, 1):       # ciemny środek
        for k in range(2):
            z = -1.0 + k
            g.poly([V(s * .26, 0, z), V(s * .26, 0, z + 1), V(s * .24, H - .06, z + 1), V(s * .24, H - .06, z)], "leaf", V(s, 0, 0), rnd=.14, normals=[unit(V(s, .3, 0))] * 4,
                   uv2=[(x0, y0 + .24), (x0 + .19, y0 + .24), (x0 + .19, y0), (x0, y0)])
        g.poly([V(-.26, 0, s * .99), V(.26, 0, s * .99), V(.24, H - .06, s * .99), V(-.24, H - .06, s * .99)], "leaf", V(0, 0, s), rnd=.14,
               uv2=[(x0, y0 + .24), (x0 + .1, y0 + .24), (x0 + .1, y0), (x0, y0)])
    g.poly([V(-.25, H - .06, -1), V(.25, H - .06, -1), V(.25, H - .06, 1), V(-.25, H - .06, 1)], "leaf", V(0, 1, 0), rnd=.3, uv2=[(x0, y0), (x0 + .06, y0), (x0 + .06, y0 + .24), (x0, y0 + .24)])
    cols, rows = 6, 4
    for s in (-1, 1):
        for a in range(cols):
            for b in range(rows):
                y = (b + .5 + R.uniform(-.25, .25)) / rows * (H - .08)
                g.card((s * R.uniform(.24, .31), y, -1 + 2 * (a + .5 + R.uniform(-.3, .3)) / cols), V(s * .15, R.uniform(-.2, 1), R.uniform(-1, 1)), V(s, R.uniform(-.3, .5), R.uniform(-.45, .45)),
                       .46 * R.uniform(.85, 1.2), "drobny", (.42 + .5 * y / H) * R.uniform(.85, 1.1), nn=unit(V(s, .35, 0)))
    for a in range(9):      # wierzch
        g.card((R.uniform(-.16, .16), H - .02, -1 + 2 * (a + .5) / 9), V(R.uniform(-1, 1), .15, R.uniform(-1, 1)), V(R.uniform(-.4, .4), 1, R.uniform(-.4, .4)), .5, "drobny", R.uniform(.85, 1), nn=V(0, 1, 0))
    for s in (-1, 1):       # końce: tyle samo liści co na bokach
        for k in range(8):
            y = .12 + 1.12 * (k // 2) / 3
            g.card(((-.13 if k % 2 else .13) + R.uniform(-.04, .04), y * H / 1.35, s * R.uniform(.97, 1.02)), V(R.uniform(-1, 1), .5, 0), V(R.uniform(-.3, .3), R.uniform(-.2, .3), s), .42, "drobny", .5 + .3 * y, nn=unit(V(0, .3, s)))
    return g


T, B, K = "tree", "young", "bush"
MODELS = [
    ("drzewo_dab", dab, T), ("drzewo_klon", klon, T), ("drzewo_lipa", lipa, T), ("drzewo_brzoza", brzoza, T), ("drzewo_topola", topola, T),
    ("drzewo_wierzba", wierzba, T), ("drzewo_swierk", swierk, T), ("drzewo_sosna", sosna, T),
    ("drzewko_male", drzewko, B), ("drzewko_owocowe", owocowe, B), ("drzewko_wisnia", wisnia, B), ("drzewko_cyprys", cyprys, B), ("drzewko_swierk", swierczek, B),
    ("krzak_kula", lambda n: krzak(n, [(0, .42, 0, .52, .5, .52), (.32, .3, .15, .34, .34, .34)]), K),
    ("krzak_szeroki", lambda n: krzak(n, [(-.4, .34, 0, .45, .42, .42), (.35, .4, .1, .48, .48, .45), (0, .5, -.12, .42, .46, .42)]), K),
    ("krzak_kwitnacy", lambda n: krzak(n, [(-.24, .4, .05, .45, .46, .43), (.3, .36, -.05, .4, .4, .42)], kwiat=30), K),
    ("krzak_wysoki", lambda n: krzak(n, [(0, .55, 0, .42, .6, .42), (.12, 1.05, .05, .34, .48, .34), (-.2, .85, -.1, .3, .42, .3)], tile="lisc_a"), K),
    ("krzak_jalowiec", lambda n: krzak(n, [(0, .22, 0, .62, .26, .6), (.45, .18, .3, .4, .2, .36), (-.42, .2, -.22, .42, .22, .4)], "needle", .3, tile="cyprys", size=.42), K),
    ("zywoplot_a", lambda n: zywoplot(n, 1.32), K), ("zywoplot_b", lambda n: zywoplot(n, 1.40), K),
    ("trawa_a", lambda n: trawa(n, .42, 3), "grass"), ("trawa_b", lambda n: trawa(n, .6, 5), "grass"), ("trawa_c", lambda n: trawa(n, .3, 2), "grass"),
    ("laka", laka, "grass"),
    ("skala_a", lambda n: skala(n, [(0, .22, 0, .5, .38, .42)]), "rock"),
    ("skala_b", lambda n: skala(n, [(0, .3, 0, .6, .5, .5), (.6, .12, .25, .3, .24, .26), (-.45, .1, .4, .2, .17, .2)]), "rock"),
    ("skala_c", lambda n: skala(n, [(0, .15, 0, .75, .26, .55), (.2, .36, -.05, .42, .22, .34)]), "rock"),
    ("skala_d", lambda n: skala(n, [(0, .55, 0, .5, .85, .45), (.45, .2, .2, .4, .36, .36)]), "rock"),
    ("pien", pien, "rock"),
]
