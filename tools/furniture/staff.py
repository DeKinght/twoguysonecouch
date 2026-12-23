"""Pokój pracowniczy (piętro Siedziby) -> assets/models/ekipa/<nazwa>.glb

    python tools/furniture/staff.py [nazwa ...]      potem import w Godocie

Te same klocki i zasady co gear.py i shop.py: metry, środek podstawy w (0, 0, 0), przód w stronę +Z; rzeczy na ścianę
mają ścianę w z = 0. Napisy: atlas "ekipa" i "plakaty" (tools/textures/posters.py). Miejsca w pokoju: scripts/levels/staff_room.gd.
"""
import math
import os
import random
import sys

import numpy as np

import build as B
from build import F, I, V, Facade
from gear import CROP, G, TAU, bill

OUT = "assets/models/ekipa"
A = "ekipa"
ALL = {}

for _k, _c in (("ek_zielen", (.40, .52, .40)), ("ek_krem", (.93, .85, .68)), ("ek_turkus", (.33, .56, .58))):
    I.MATS[_k] = ("farba", _c, .8, 0)


def item(fn):
    ALL[fn.__name__] = fn
    return fn


# --- wspólne klocki ----------------------------------------------------------------------------------------

def cloth(g, P, nu, nv, slot, t=.010):
    """Tkanina: P(u, v) -> punkt, u i v od 0 do 1; dwustronna, z grubością."""
    q = [[V(*P(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    n = [[F.unit(np.cross(q[min(i + 1, nu)][j] - q[max(i - 1, 0)][j], q[i][min(j + 1, nv)] - q[i][max(j - 1, 0)])) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            m = [n[a][b] for a, b in k]
            for s in (1, -1):
                g.poly([q[a][b] + n[a][b] * s * t / 2 for a, b in k], "@" + slot, sum(m) * s, normals=[x * s for x in m])
    rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    mid = sum(q[a][b] for a, b in rim) / len(rim)
    for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
        o = (q[a][b] + q[c][d]) / 2 - mid
        g.poly([q[a][b] + n[a][b] * t / 2, q[a][b] - n[a][b] * t / 2, q[c][d] - n[c][d] * t / 2, q[c][d] + n[c][d] * t / 2], "@" + slot, o)


def tape(g, x, y, z, w=.07, r=.030, axis=(0, 1, 0)):
    """Rura naprawiona taśmą."""
    a = F.unit(V(*axis))
    g.turn(*(V(x, y, z) - a * w / 2), [(r * .9, 0), (r, .004), (r * 1.06, w * .4), (r, w * .45), (r * 1.08, w * .8), (r, w - .004), (r * .9, w)], "tasma", 16, tuple(a))


def patch(g, f, u, v, w, h, slot, rz=8.0, stitch="tk_krem"):
    """Łata przyszyta grubą nitką."""
    c, s = math.cos(math.radians(rz)), math.sin(math.radians(rz))
    P = lambda a, b, d: f.P(u + a * c - b * s, v + a * s + b * c, d)
    g.poly([P(-w, -h, .004), P(w, -h, .004), P(w, h, .004), P(-w, h, .004)], "@" + slot, f.n)
    for a0, b0, a1, b1, n in ((-w, -h, w, -h, 6), (w, -h, w, h, 5), (w, h, -w, h, 6), (-w, h, -w, -h, 5)):
        for i in range(n):
            t = (i + .5) / n
            a, b = a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
            da, db = (.0035, .012) if b0 == b1 else (.012, .0035)
            g.poly([P(a - da, b - db, .0055), P(a + da, b - db, .0055), P(a + da, b + db, .0055), P(a - da, b + db, .0055)], "@" + stitch, f.n)


def pillow(g, x, y, z, w, d, slot, ry=0.0, rx=0.0):
    with g.at((x, y, z), rx=rx, ry=ry):
        g.pad(-w, w, 0, .10, -d, d, slot, .050, .030)
        g.loop(-w + .012, w - .012, -d + .012, d - .012, .05, "tk_krem", bend=.06)
        g.pad(-w * .35, w * .20, .118, .130, -d * .3, d * .3, slot, .006)


def mattress(g, x0, x1, y, z0, z1, h=.13, stripe="tk_granat", sag=.035, slot="tk_krem"):
    """Wysiedziany materac w paski: wierzch wklęsły, boki pękate."""
    g.pad(x0, x1, y, y + h, z0, z1, slot, .040, .010, "xXyzZ")
    r = .040

    def top(u, v):
        a, b = 2 * u - 1, 2 * v - 1
        k = (1 - a * a) * (1 - b * b)
        return (x0 + r * .4 + (x1 - x0 - r * .8) * u, y + h - .010 * max(abs(a), abs(b)) ** 8 - sag * k + .006 * math.sin(u * 23) * math.cos(v * 9) * (1 - a ** 4) * (1 - b ** 4), z1 - r * .4 - (z1 - z0 - r * .8) * v)
    cloth(g, top, 28, 12, slot, .006)
    n = int((x1 - x0) / .115)
    for i in range(n):
        u = (i + .5) / n
        if u < .04 or u > .96:
            continue
        a = 2 * u - 1
        q = [V(*top(u, .02 + .96 * j / 10)) + V(0, .005, 0) for j in range(11)]
        for p, s in zip(q, q[1:]):
            g.poly([p - V(.011, 0, 0), p + V(.011, 0, 0), s + V(.011, 0, 0), s - V(.011, 0, 0)], "@" + stripe, V(0, 1, 0))
        g.bar(q[0][0] - .011, q[0][0] + .011, y + .030, y + h - .030, z1 + .003, z1 + .011, stripe, .002)
    for v in (.012, h - .012):
        g.loop(x0 + .008, x1 - .008, z0 + .008, z1 - .008, y + v, stripe, .006, bend=.04)


def blanket(g, x0, x1, y, z0, z1, drop, slot, seed=1, stripe=None):
    """Skotłowany koc: leży na łóżku i zwisa z przodu."""
    r = random.Random(seed)
    w = [(r.uniform(5, 14), r.uniform(4, 13), r.uniform(0, 6)) for _ in range(4)]
    L = (z1 - z0) + drop

    def P(u, v, d=0.0):
        s = v * L
        fold = sum(math.sin(a * u + b * v + c) for a, b, c in w) * .013
        x = x0 + (x1 - x0) * u + .035 * math.sin(v * 5 + seed) + .02 * math.sin(v * 13)
        flat = z1 - z0
        if s < flat - .05:
            return (x, y + .030 + abs(fold) * 1.3 + .03 * math.sin(u * math.pi) + d, z0 + s)
        t = min((s - flat + .05) / .10, 1.0)
        a = t * math.pi / 2
        yy = y + .030 + abs(fold) * (1 - t) * 1.3 + .03 * math.sin(u * math.pi) * (1 - t) - .05 * (1 - math.cos(a)) - max(s - flat - .05, 0) * (1 + .12 * math.sin(u * 7 + seed))
        return (x, yy, z1 - .05 + .065 * math.sin(a) + .020 + (abs(fold) * 1.2 + d) * t)
    cloth(g, P, 26, 26, slot, .016)
    if stripe:
        for v0 in (.10, .18, .84, .92):
            q = [(P(i / 26, v0, .010), P(i / 26, v0 + .035, .010)) for i in range(27)]
            for (a, b), (c, d) in zip(q, q[1:]):
                n = np.cross(V(*b) - V(*a), V(*c) - V(*a))
                g.poly([a, c, d, b], "@" + stripe, n)


def boot(g, x, z, ry, slot, y=0.0, lie=0.0, k=1.0):
    """But roboczy z podeszwą, sznurówkami i odgiętym językiem."""
    with g.at((x, y, z), ry=ry, rz=lie, k=k):
        g.loft([(V(0, 0, .03), V(.050, 0, 0), V(0, 0, .140)), (V(0, .026, .03), V(.053, 0, 0), V(0, 0, .145))], "guma", 26)
        g.loft([(V(0, .024, .03), V(.047, 0, 0), V(0, 0, .135)), (V(0, .062, .025), V(.050, 0, 0), V(0, 0, .130)), (V(0, .095, -.015), V(.046, 0, 0), V(0, .012, .085)), (V(0, .125, -.045), V(.043, 0, 0), V(0, 0, .058)), (V(0, .210, -.050), V(.047, 0, 0), V(0, 0, .060)), (V(0, .212, -.050), V(.038, 0, 0), V(0, 0, .050)), (V(0, .150, -.048), V(.034, 0, 0), V(0, 0, .044))], slot, 26, False)
        g.loft([(V(0, .150, -.048), V(.036, 0, 0), V(0, 0, .046)), (V(0, .151, -.048), V(.001, 0, 0), V(0, 0, .001))], "czarny", 14)
        g.ring((0, .208, -.050), (0, 1, 0), .052, .009, "tk_braz", 22, 8)
        for i in range(4):
            yy, zz = .098 + i * .026, .058 - i * .018
            g.tube([(-.026, yy, zz), (.026, yy + .010, zz + .002)], .0035, "tk_krem", 6); g.tube([(.026, yy, zz), (-.026, yy + .010, zz + .002)], .0035, "tk_krem", 6)
        for s in (-1, 1):
            g.curve([(s * .02, .19, .008), (s * .05, .17, .035), (s * .058, .09, .06), (s * .066, .03, .09)], .003, "tk_krem", 6)


def sock(g, x, y, z, slot, ry=0.0, stripe="tk_krem", hole=False):
    """Skarpeta wisząca za ściągacz: (x, y, z) = miejsce klamerki."""
    with g.at((x, y, z), ry=ry):
        g.loft([(V(0, 0, 0), V(.045, 0, 0), V(0, 0, .010)), (V(0, -.05, 0), V(.043, 0, 0), V(0, 0, .016)), (V(0, -.17, .002), V(.040, 0, 0), V(0, 0, .020)), (V(.010, -.235, .002), V(.046, .020, 0), V(0, 0, .024)), (V(.055, -.265, .002), V(.012, .042, 0), V(0, 0, .024)), (V(.115, -.268, .002), V(.004, .038, 0), V(0, 0, .021)), (V(.142, -.268, .002), V(.001, .016, 0), V(0, 0, .010))], slot, 18)
        for v in (-.03, -.065):
            g.loft([(V(0, v, 0), V(.0465, 0, 0), V(0, 0, .0185)), (V(0, v - .016, 0), V(.0465, 0, 0), V(0, 0, .0195))], stripe, 18)
        if hole:
            g.turn(.108, -.268, .022, [(.016, 0), (0, .001)], "skora_twarz", 14, (0, 0, 1)); g.ring((.108, -.268, .022), (0, 0, 1), .016, .0025, stripe, 14, 6)


def peg(g, x, y, z, slot="drewno_jasne"):
    for s in (-1, 1):
        g.pad(x - .007, x + .007, y - .035, y + .035, z + s * .007 - .005, z + s * .007 + .005, slot, .003)
    g.ring((x, y + .010, z), (1, 0, 0), .011, .0022, "stal", 10, 6)


def mug(g, x, y, z, slot, ry=0.0, k=1.0):
    with g.at((x, y, z), ry=ry, k=k):
        g.turn(0, 0, 0, [(0, 0), (.036, 0), (.040, .006), (.040, .088), (.036, .092), (.034, .086), (.034, .070)], slot, 22); g.turn(0, .068, 0, [(.034, 0), (0, .001)], "czeko", 20)
        g.curve([(.038, .072, 0), (.064, .070, 0), (.068, .044, 0), (.040, .020, 0)], .006, slot, 8)


def crate(g, w, h, d, slot="drewno_jasne", n=3, o=(0, 0, 0)):
    """Skrzynka po jabłkach otwarta z przodu (leży na boku)."""
    x, y, z = o
    for s in (-1, 1):
        for i in range(2):
            g.pad(*sorted((x + s * w, x + s * (w - .016))), y + .004, y + h - .004, z - d + i * d + .004, z + i * d - .004, slot, .006)
    for v in (y + .008, y + h - .008):
        for i in range(n):
            a = z - d + i * 2 * d / n
            g.pad(x - w - .008, x + w + .008, v - .008, v + .008, a + .004, a + 2 * d / n - .004, "sk_sosna" if i % 2 else slot, .006)
    for i in range(3):
        g.pad(x - w, x + w, y + .02 + i * (h - .03) / 3, y + .01 + (i + 1) * (h - .03) / 3, z - d, z - d + .012, slot, .005)


def helmet(g, x, y, z, slot, ry=0.0):
    with g.at((x, y, z), ry=ry):
        g.loft([(V(0, .0, 0), V(.115, 0, 0), V(0, 0, .140)), (V(0, .05, 0), V(.118, 0, 0), V(0, 0, .142)), (V(0, .10, 0), V(.100, 0, 0), V(0, 0, .122)), (V(0, .135, 0), V(.060, 0, 0), V(0, 0, .076)), (V(0, .146, 0), V(.002, 0, 0), V(0, 0, .002))], slot, 26, False)
        g.loft([(V(0, -.004, .025), V(.128, 0, 0), V(0, 0, .180)), (V(0, .010, .020), V(.120, 0, 0), V(0, 0, .160))], slot, 28)
        for s in (-1, 0, 1):
            g.curve([(s * .045, .085 + .015 * (s == 0), .115), (s * .040, .140 + .010 * (s == 0), .03), (s * .042, .118, -.09)], .008, slot, 8)


# --- spanie ------------------------------------------------------------------------------------------------

def bunk(g, col, m1, m2, k1, k2, st1, st2, variant):
    L, D, H = .98, .44, 1.74
    Y = (.36, 1.24)
    for x in (-L, L):
        for z in (-D, D):
            short = variant == 0 and x > 0 and z > 0
            y0 = .115 if short else 0
            g.turn(x, y0, z, [(0, 0), (.030, 0), (.030, .03), (.026, .035), (.026, H - y0 - .02), (.030, H - y0 - .02), (.030, H - y0), (.018, H - y0 + .018), (0, H - y0 + .020)], col, 16)
            if short:                                                  # jedna noga na cegłach
                for i in range(2):
                    with g.at((x, i * .057, z), ry=8 - 15 * i):
                        g.pad(-.075, .055, .001, .056, -.050, .040, "bl_czerwona" if i else "rdza", .006)
            else:
                g.turn(x, 0, z, [(0, 0), (.034, 0), (.034, .035), (0, .035)], "guma", 14)
        for y in (.30, .62, 1.18, 1.50):                               # szczyty
            g.tube([(x, y, -D), (x, y, D)], .015, col, 10)
        for z in (-.22, 0, .22):
            g.tube([(x, .30, z), (x, .62, z)], .009, col, 8); g.tube([(x, 1.18, z), (x, 1.50, z)], .009, col, 8)
    for y in Y:                                                        # rama i sprężyny
        for z in (-D, D):
            g.pad(-L, L, y - .035, y + .012, z - .014, z + .014, col, .006)
        for i in range(9):
            x = -.86 + i * .215
            g.pad(x - .035, x + .035, y - .012, y - .001, -D + .01, D - .01, "sk_sosna", .005)
    mattress(g, -L + .035, L - .035, Y[0], -D + .03, D - .03, .13, st1, .040, m1)
    mattress(g, -L + .035, L - .035, Y[1], -D + .03, D - .03, .13, st2, .030, m2)
    # barierka na górze; w drugim łóżku zastąpiona kijem i sznurkiem
    if variant == 0:
        g.tube([(-L, 1.60, D), (.36, 1.60, D), (.36, Y[1], D)], .014, col, 10, .05); g.tube([(-.35, 1.60, D), (-.35, Y[1], D)], .010, col, 8)
        tape(g, -.62, 1.60, D, .10, .026, (1, 0, 0))
    else:
        g.turn(-L - .05, 1.585, D + .012, [(0, 0), (.018, .004), (.018, 1.34), (.014, 1.35), (0, 1.35)], "drewno_jasne", 12, (1, .035, 0))
        for x in (-L, .30):
            for i in range(3):
                g.ring((x + (i - 1) * .014, 1.585 + (x + L) * .035, D + .010), (1, .05 * (i - 1), 0), .027, .006, "sznur", 14, 6)
        g.tube([(.30, 1.61, D), (.30, Y[1], D)], .010, col, 8)
    # drabinka z prawej
    for x in (.46, .80):
        g.tube([(x, .02, D + .115), (x, 1.44, D + .040), (x, 1.47, D + .010), (x, 1.40, D - .012)], .013, "stal", 10, .03)
    for i in range(4):
        y = .28 + i * .28
        z = D + .115 - .075 * y / 1.44
        if variant == 1 and i == 1:                                    # szczebel z klucza francuskiego
            g.pad(.44, .84, y - .012, y + .012, z - .006, z + .006, "chrom", .005); g.turn(.84, y, z - .010, [(.018, 0), (.034, 0), (.034, .020), (.018, .020)], "chrom", 16, (0, 0, 1))
            for x in (.46, .80):
                tape(g, x, y, z, .06, .026)
        else:
            g.pad(.46, .80, y - .012, y + .012, z - .022, z + .022, "sk_sosna", .006)
    # pościel
    pillow(g, -.76, Y[0] + .115, -.02, .17, .27, k1[0], 6, 0); pillow(g, -.74, Y[1] + .115, .03, .17, .27, k2[0], -12, 0)
    blanket(g, -.42, .72 if variant else .84, Y[0] + .115, -.36, .43, .22 if variant == 0 else .30, k1[1], 3 + variant, k1[2]); blanket(g, -.30, .34, Y[1] + .115, -.34, .43, .26, k2[1], 8 + variant, k2[2])
    f = g.front(D + .015)
    for q in range(12):                                                # odpryski farby z rdzą
        r = random.Random(q * 7 + variant)
        x = r.uniform(-.92, .42)
        g.poly([f.P(x + a, Y[q % 2] - .012 + b, .0008) for a, b in ((-.018, 0), (-.004, -.012), (.016, -.006), (.012, .010), (-.008, .011))], "@rdza", f.n)


@item
def lozko_pietrowe_a(g):
    """Wojskowa piętrówka na cegłach, z taśmą na barierce i skarpetą, która już stoi."""
    bunk(g, "ek_zielen", "tk_krem", "tk_biel", ("tk_biel", "tk_granat", "tk_krem"), ("tk_musztarda", "tk_bordo", "tk_musztarda"), "tk_granat", "tk_bordo", 0)
    D = .44
    with g.at((-.30, 1.62, D + .016)):
        sock(g, 0, 0, 0, "tk_szary", 0, "tk_bordo", True)
    with g.at((-1.012, .92, 0), ry=-90):
        _card(g, 15, .40, 0, 0, -3)
    # pod łóżkiem: karton, kapcie i piłka
    g.pad(-.86, -.38, .004, .24, -.30, .16, "karton", .010); g.pad(-.65, -.59, .238, .244, -.302, .162, "tasma", .001)
    boot(g, .02, .22, 25, "tk_braz"); boot(g, .17, .16, -8, "tk_braz", lie=0)
    g.ball(.62, .11, -.10, .11, .11, .11, "pomarancz", 22, 14); g.ring((.62, .11, -.10), (.2, 1, .1), .1105, .003, "czarny", 26, 6); g.ring((.62, .11, -.10), (1, .1, .3), .1105, .003, "czarny", 26, 6)


@item
def lozko_pietrowe_b(g):
    """Druga piętrówka: barierka z kija od szczotki, szczebel z klucza i sprężyna, która miała dość."""
    bunk(g, "ek_turkus", "tk_biel", "tk_krem", ("tk_pudr", "tk_oliwka", "tk_krem"), ("tk_biel", "tk_pomarancz", "tk_bordo"), "tk_zielen", "tk_granat", 1)
    pts = [(-.58 + .035 * math.cos(t), .478 + t * .0065, .22 + .035 * math.sin(t)) for t in (i * .55 for i in range(46))]
    g.curve(pts, .0042, "stal", 7, 2)
    # książka i latarka na górze, miś na dole
    with g.at((-.45, 1.372, .24), ry=24):
        g.pad(-.075, .075, 0, .028, -.10, .10, "bl_niebieska", .004); g.pad(-.066, .078, .004, .024, -.094, .094, "papier", .003); g.pad(.02, .03, .027, .030, -.10, .14, "bl_czerwona", .001)
    with g.at((-.50, .475, .10), ry=20, rx=-14):
        g.ball(0, .085, 0, .068, .085, .060, "futro", 18, 12); g.ball(0, .205, .005, .060, .056, .054, "futro", 18, 12); g.ball(0, .192, .052, .026, .020, .018, "tk_krem", 14, 8); g.ball(0, .198, .070, .009, .007, .006, "czarny", 8, 6)
        for s in (-1, 1):
            g.ball(s * .048, .250, 0, .022, .022, .013, "futro", 12, 8); g.ball(s * .078, .115, .018, .024, .050, .024, "futro", 12, 8); g.ball(s * .045, .022, .055, .028, .026, .052, "futro", 12, 8); g.ball(s * .022, .215, .052, .007, .008, .005, "czarny", 8, 6)
        patch(g, g.front(.060), .012, .085, .022, .020, "tk_bordo", 12)
    # pod łóżkiem: walizka i pudełka po pizzy
    g.pad(-.80, -.20, .010, .20, -.22, .16, "sk_braz", .030); g.pull(g.front(.160), -.50, .105, 0, .14, "czarny")
    for s in (-1, 1):
        g.pad(-.50 + s * .19 - .018, -.50 + s * .19 + .018, .012, .204, -.224, .164, "tk_braz", .004)
    for i in range(3):
        with g.at((.30, i * .041, .04), ry=(-6, 8, -2)[i]):
            g.pad(-.18, .18, 0, .040, -.18, .18, "karton", .005); g.pad(-.182, .182, .022, .026, -.182, .182, "tk_braz", .001)


def _card(g, cell, w, y, z=0.0, rz=0.0, crop=CROP):
    """Kartka przyklejona taśmą."""
    h = w * (crop[3] - crop[1]) / (crop[2] - crop[0])
    with g.at((0, y, z), rz=rz):
        g.bar(-w / 2, w / 2, -h / 2, h / 2, 0, .003, "papier", .001)
        g.tag(g.front(.003), 0, 0, w, cell, .0008, crop, A)
        for s in (-1, 1):
            with g.at((s * w * .46, h * .46, .0045), rz=-s * 45):
                g.bar(-.034, .034, -.011, .011, 0, .001, "tasma", .0004)


@item
def lozko_z_palet(g):
    """Łóżko z dwóch warstw palet: materac po przejściach, śpiwór i kubek na rogu."""
    L, D = 1.02, .50
    for k in range(2):
        y = k * .135
        with g.at((0, y, 0), ry=1.6 * (k * 2 - 1)):
            for z in (-D + .06, 0, D - .06):
                g.pad(-L, L, 0, .018, z - .05, z + .05, "drewno_jasne", .005)
                for x in (-L + .07, 0, L - .07):
                    g.pad(x - .07, x + .07, .018, .095, z - .05, z + .05, "drewno_ciemne" if (x > 0) == bool(k) else "sk_sosna", .008)
            for i in range(9):
                x = -L + .11 * .5 + i * (2 * L - .11) / 8
                g.pad(x - .052, x + .052, .096, .118, -D, D, ("sk_sosna", "drewno_jasne")[(i * 5 + k) % 3 % 2], .005)
    y = .254
    mattress(g, -.94, .92, y, -D + .04, D - .06, .15, "tk_szary", .050, "tk_krem")
    patch(g, Facade(g, V(.62, y + .134, .16), V(0, 1, 0), 1, 0, 1, "@stal"), 0, 0, .085, .065, "tk_pomarancz", 14)
    pillow(g, -.74, y + .130, -.03, .17, .28, "tk_lila", 10)
    with g.at((-.72, y + .225, .02), ry=-16):
        pillow(g, 0, 0, 0, .15, .23, "tk_pomarancz", 0)
    # śpiwór rozpięty w połowie
    z = -.02
    g.loft([(V(.82, y + .150, z), V(0, .030, 0), V(0, 0, .16)), (V(.70, y + .175, z), V(0, .075, 0), V(0, 0, .23)), (V(.35, y + .165, z), V(0, .085, 0), V(0, 0, .28)), (V(0, y + .155, z), V(0, .070, 0), V(0, 0, .31)), (V(-.28, y + .150, z), V(.02, .055, 0), V(0, 0, .32)), (V(-.40, y + .160, z), V(.05, .040, 0), V(0, 0, .31))], "bl_niebieska", 30)
    for i in range(6):
        x, k = .74 - i * .19, (.62, .80, .92, .98, 1.0, 1.0)[i]
        g.tube([(x, y + .165 + .083 * k * math.cos(a), z + .30 * k * math.sin(a)) for a in (-1.45 + j * .29 for j in range(11))], .0045, "tk_granat", 6, 1e-5)
    cloth(g, lambda u, v: (-.42 + .30 * u, y + .236 + .020 * math.sin(v * 9) + .020 * u * math.sin(v * 5 + 1) - .10 * abs(2 * v - 1) ** 3, -.30 + .58 * v), 8, 16, "tk_pomarancz", .018)
    mug(g, .96 - .06, .254, D - .055, "bl_mieta", 40, .9)
    for i in range(2):                                                 # skarpetki w szparach palet
        g.loft([(V(.30 + i * .4, .20 - .13 * i, D - .02), V(.05, 0, 0), V(0, .016, 0)), (V(.31 + i * .4, .185 - .13 * i, D + .03), V(.046, 0, 0), V(0, .014, .006)), (V(.32 + i * .4, .125 - .115 * i, D + .045), V(.042, 0, 0), V(0, .004, .014)), (V(.33 + i * .4, .085 - .08 * i, D + .050), V(.030, 0, 0), V(0, .002, .010))], ("tk_bordo", "tk_zielen")[i], 16)
    with g.at((-.45, .12, D + .001)):
        _card(g, 14, .30, 0, 0, 2)


@item
def hamak(g):
    """Hamak w paski między dwiema ścianami (haki w x = -1,3 i 1,3, y = 0): łóżko dla tego, kto przegrał losowanie."""
    X, L = 1.45, .92
    for s in (-1, 1):
        g.pad(*sorted((s * X, s * (X - .014))), -.06, .06, -.05, .05, "stal", .006); g.ring((s * (X - .045), 0, 0), (0, 0, 1), .034, .008, "chrom", 20, 8)
    n = 22
    y = lambda u: -.34 - .46 * (1 - (2 * u - 1) ** 2)
    w = lambda u: .36 + .10 * math.sin(math.pi * u)

    def P(u, v):
        b = 2 * v - 1
        return (-L + 2 * L * u, y(u) + .30 * abs(b) ** 2.2 * (.6 + .4 * math.sin(math.pi * u)) + .006 * math.sin(v * 30) * (abs(2 * u - 1) ** 2), b * w(u))
    cols = ("tk_bordo", "tk_krem", "tk_musztarda", "tk_granat", "tk_krem", "tk_zielen", "tk_musztarda", "tk_bordo")
    for i, c in enumerate(cols):
        cloth(g, lambda u, v, i=i: P(u, (i + v) / len(cols)), n, 3, c, .012)
    for s in (-1, 1):
        u = 0 if s < 0 else 1
        for i in range(9):
            g.tube([(s * (X - .075), 0, 0), P(u, (i + .5) / 9)], .0042, "sznur", 6)
        g.tube([P(u, i / 12) for i in range(13)], .013, "drewno_jasne", 8, 1e-5)
        for i in range(12):
            q = V(*P(u, (i + .5) / 12)) - V(s * .012, 0, 0)
            g.curve([q, q + V(s * .015, -.06, 0), q + V(s * .010, -.15 - .02 * (i % 3), 0)], .0045, ("tk_krem", "tk_bordo")[i % 2], 6, 3)
    p = V(*P(.17, .5))
    with g.at(p + V(0, .02, 0), rz=-26):
        pillow(g, 0, 0, 0, .15, .20, "tk_biel", 0)
    cloth(g, lambda u, v: tuple(V(*P(.36 + .50 * u, .20 + .72 * v)) + V(0, .055 + .022 * math.sin(u * 9 + v * 4) + .03 * math.sin(math.pi * v), 0)), 16, 14, "tk_oliwka", .018)


# --- garderoba ---------------------------------------------------------------------------------------------

def garment(g, x, y, kind, col, col2, tilt=0.0):
    """Ubranie na wieszaku; drążek idzie wzdłuż x, (x, y) = drążek. Ramiona wzdłuż z."""
    with g.at((x, y, 0), ry=tilt):
        g.curve([(0, .012, -.012), (0, .026, .006), (0, .008, .020), (0, -.020, .004), (0, -.050, 0)], .004, "chrom", 7)
        g.tube([(0, -.110, -.185), (0, -.050, 0), (0, -.110, .185)], .009, "drewno_jasne", 8, .02)
        t = .030
        if kind == "spodnie":
            for s in (-1, 1):
                g.pad(-t, t, -.98, -.36, *sorted((s * .006, s * .128)), col, .024, .006)
            g.pad(-t * 1.1, t * 1.1, -.46, -.30, -.130, .130, col, .024, .006); g.pad(-t * .7, t * .7, -.32, -.14, -.085, .085, col, .020, .004)
            for s in (-1, 1):
                g.ribbon([(.004, -.110, s * .085), (.018, -.125, s * .085), (t * .8, -.20, s * .070)], (0, 0, .030), .006, col2, 4); g.turn(t * .72, -.185, s * .062, [(.014, 0), (.012, .006), (0, .007)], "zloto", 12, (1, 0, 0))
            g.pad(t * .5, t * .9, -.27, -.18, -.045, .045, col2, .006)
            for s in (-1, 1):
                patch(g, Facade(g, V(t * 1.15 + .003, -.70, s * .066), V(1, 0, 0), 1, 0, 1, "@stal"), 0, 0, .036, .046, col2, 6 * s)
            return
        L = {"koszula": .70, "kamizelka": .60, "kurtka": .74, "plaszcz": .98}[kind]
        g.loft([(V(0, -.075, 0), V(t * .6, 0, 0), V(0, 0, .070)), (V(0, -.110, 0), V(t, 0, 0), V(0, 0, .180)), (V(0, -.17, 0), V(t * 1.25, 0, 0), V(0, 0, .215)), (V(0, -.34, 0), V(t * 1.25, 0, 0), V(0, 0, .200)), (V(0, -L + .02, 0), V(t * 1.4, 0, 0), V(0, 0, .215)), (V(0, -L, 0), V(t * 1.1, 0, 0), V(0, 0, .205))], col, 26)
        if kind != "kamizelka":
            for s in (-1, 1):
                g.loft([(V(0, -.120, s * .165), V(t * .9, 0, 0), V(0, .04, .02)), (V(0, -.20, s * .225), V(t * 1.05, 0, 0), V(0, .02, .050)), (V(0, -.42, s * .250), V(t, 0, 0), V(0, 0, .046)), (V(.008, -.60, s * .245), V(t * .9, 0, 0), V(0, 0, .042)), (V(.008, -.61, s * .245), V(t * .7, 0, 0), V(0, 0, .034))], col, 16)
                g.loft([(V(.008, -.575, s * .246), V(t * 1.0, 0, 0), V(0, 0, .046)), (V(.008, -.612, s * .245), V(t * 1.0, 0, 0), V(0, 0, .044))], col2, 16)
        for a, b in (((-.31, -.265), (-.50, -.455)) if kind in ("kamizelka", "kurtka") else ()):   # odblaski
            g.loft([(V(0, a, 0), V(t * 1.36, 0, 0), V(0, 0, .211)), (V(0, b, 0), V(t * 1.36, 0, 0), V(0, 0, .211))], "bl_biala", 26, False)
        if kind == "koszula":                                          # krata
            for v in (-.24, -.36, -.48, -.60):
                g.loft([(V(0, v, 0), V(t * 1.38, 0, 0), V(0, 0, .215)), (V(0, v - .022, 0), V(t * 1.40, 0, 0), V(0, 0, .216))], col2, 26, False)
        for i in range(4):
            g.turn(t * 1.25, -.20 - i * (L - .28) / 4, 0, [(.008, 0), (.007, .010), (0, .011)], "bl_biala" if kind != "kurtka" else "zloto", 10, (1, 0, 0))
        g.loft([(V(0, -.066, 0), V(t * .9, 0, 0), V(0, 0, .072)), (V(0, -.100, 0), V(t * 1.05, 0, 0), V(0, 0, .092))], col2, 20, False)


@item
def garderoba(g):
    """Garderoba ekipy zbita z desek: drążek z ciuchami, kaski na półce, buty na dole i lustro z żarówkami."""
    W, D, H = 1.05, .30, 2.05
    wood, dark = "sk_sosna", "drewno_ciemne"
    M = .34                                                            # od x = M w prawo: lustro
    n = 12
    for i in range(n):
        a = -W + i * 2 * W / n
        g.pad(a + .003, a + 2 * W / n - .003, .06, H - .015 * (i * 5 % 3), -D, -D + .022, ("drewno_jasne", wood, "drewno_jasne")[i % 3], .006)
    for x in (-W, M - .02, W):
        g.pad(x - .024, x + .024, 0, H + .02, -D, D, dark, .010)
    g.pad(-W - .04, W + .04, H, H + .045, -D - .01, D + .03, dark, .012)
    g.pad(-W, M, 1.74, 1.775, -D, D - .01, wood, .010); g.pad(-W, M, .30, .335, -D, D - .01, wood, .010); g.pad(-W, W, .045, .085, -D, D, dark, .010)
    # szuflady pod lustrem
    for i, (y0, c) in enumerate(((.10, "ek_turkus"), (.29, "zolty"))):
        o = .10 if i else 0
        g.pad(M + .016, W - .036, y0, y0 + .175, D - .04 + o, D - .010 + o, c, .008); g.pull(g.front(D - .010 + o, (M + W) / 2), 0, y0 + .09, 0, .13, "chrom")
        if o:
            for s in (M + .03, W - .05):
                g.pad(s - .008, s + .008, y0 + .01, y0 + .14, -.05, D - .03 + o, wood, .004)
            g.pad(M + .03, W - .05, y0 + .008, y0 + .02, -.05, D - .03 + o, wood, .004)
            for k, (x, c2) in enumerate(((.50, "tk_bordo"), (.68, "tk_granat"), (.86, "tk_musztarda"))):
                g.ball(x, y0 + .150, D - .02 + o - .10, .080, .055, .060, c2, 16, 10)
    g.pad(M, W, .485, .515, -D, D, dark, .010)
    # lustro
    x0, x1, y0, y1 = M + .085, W - .085, .60, 1.93
    f = g.front(-.10)
    g.pad(M + .012, W - .024, .53, H - .03, -.16, -.11, "ek_turkus", .008)
    for a, b, c, d in ((x0 - .045, x0, y0 - .045, y1 + .045), (x1, x1 + .045, y0 - .045, y1 + .045), (x0 - .045, x1 + .045, y0 - .045, y0), (x0 - .045, x1 + .045, y1, y1 + .045)):
        g.pad(a, b, c, d, -.125, -.075, "bl_biala", .010)
    f.quad(x0, x1, y0, y1, 0, "@lustro"); g.glare(f, x0, x1, y0, y1, .001)
    g.tube([f.P(x1 - .002, y0 + .22, .001), f.P(x1 - .07, y0 + .15, .001), f.P(x1 - .10, y0 + .07, .001), f.P(x1 - .16, y0 + .002, .001)], .0012, "bl_biala", 5)     # pęknięcie w rogu, zaklejone
    with g.at(tuple(f.P(x1 - .085, y0 + .105, .002)), rz=40):
        g.bar(-.05, .05, -.014, .014, 0, .002, "tasma", .0006)
    for i in range(6):
        v = y0 + .06 + i * (y1 - y0 - .12) / 5
        for x in (x0 - .022, x1 + .022):
            g.turn(x, v, -.076, [(.018, 0), (.018, .010), (.012, .014)], "chrom", 14, (0, 0, 1))
            g.ball(x, v, -.046, .021, .021, .021, "czarny" if (i, x < .6) == (4, False) else "swiatlo", 14, 9)
    # drążek z ciuchami
    g.tube([(-W, 1.62, 0), (M - .02, 1.62, 0)], .015, "chrom", 14)
    for x, k, c, c2, t in ((-.92, "kurtka", "pomarancz", "tk_granat", 6), (-.77, "koszula", "bl_czerwona", "tk_krem", -4), (-.63, "spodnie", "tk_granat", "tk_musztarda", 3), (-.48, "kamizelka", "zolty", "pomarancz", -9), (-.33, "koszula", "bl_niebieska", "tk_biel", 5), (-.17, "spodnie", "tk_oliwka", "tk_krem", -3), (-.02, "plaszcz", "zolty", "bl_niebieska", 8), (.14, "koszula", "tk_zielen", "tk_krem", -14)):
        garment(g, x, 1.62, k, c, c2, t)
    g.curve([(.26, 1.632, -.012), (.26, 1.648, .006), (.26, 1.628, .020), (.26, 1.60, .004), (.26, 1.57, 0)], .004, "chrom", 7); g.tube([(.26, 1.51, -.185), (.26, 1.57, 0), (.26, 1.51, .185), (.26, 1.51, -.185)], .005, "chrom", 8, .02)     # pusty wieszak
    # kaski, złożone swetry, buty
    helmet(g, -.86, 1.782, .02, "zolty", 12); helmet(g, -.52, 1.782, 0, "bl_biala", -20); helmet(g, -.53, 1.86, .005, "bl_czerwona", -8)
    for i, c in enumerate(("tk_granat", "tk_musztarda", "tk_bordo", "tk_zielen")):
        with g.at((-.02, 1.778 + i * .052, 0), ry=(3, -5, 2, 9)[i]):
            g.pad(-.16, .16, 0, .054, -.15, .17, c, .024, .004)
    for i, (x, c, r) in enumerate(((-.94, "tk_braz", 5), (-.81, "tk_braz", -6), (-.62, "sk_czarna", 3), (-.49, "sk_czarna", 10), (-.26, "tk_granat", -4), (-.13, "tk_granat", 20))):
        boot(g, x, .02, r, c, .340)
    for i, (x, c) in enumerate(((-.90, "zolty"), (-.76, "zolty"), (-.52, "bl_zielona"), (-.38, "bl_zielona"))):
        boot(g, x, .06, (4, -5, 0, 14)[i], c, .088, k=.86)
    g.pad(-.22, .22, .088, .27, -.22, .18, "karton", .008); g.pad(-.24, .24, .245, .285, -.24, .20, "karton", .006)
    # szyld
    with g.at((-.02, H + .045, D - .03)):
        _board(g, .78, 1)
    g.curve([(W + .024, 1.50, .05), (W + .06, 1.44, .05), (W + .09, 1.48, .05)], .008, "chrom", 10)                              # parasol na haku z boku
    g.tube([(W + .075, 1.46, .05), (W + .075, 1.52, .05), (W + .045, 1.54, .05)], .009, "drewno_ciemne", 10, .03); g.turn(W + .075, .70, .05, [(0, 0), (.006, .01), (.020, .10), (.032, .40), (.030, .62), (.012, .70), (.010, .76), (0, .76)], "bl_czerwona", 16)


def _board(g, w, cell, y=0.0, z=0.0, crop=CROP, rim="sk_sosna", t=.024, atlas=A):
    h = w * (crop[3] - crop[1]) / (crop[2] - crop[0])
    g.pad(-w / 2 - .02, w / 2 + .02, y, y + h + .04, z, z + t, rim, .009)
    g.tag(g.front(z + t), 0, y + .02 + h / 2, w, cell, .0015, crop, atlas)
    return h + .04


# --- aneks i jadalnia --------------------------------------------------------------------------------------

@item
def aneks(g):
    """Aneks kuchenny: zlew, w którym coś dojrzewa, palnik z garem, czajnik i drzwiczki na jednym zawiasie."""
    W, D, H = 1.0, .29, .86
    c = "ek_krem"
    g.pad(-W, W, 0, .09, -D, D - .06, "czarny", .008); g.pad(-W, W, .09, H, -D, D - .025, "drewno_jasne", .008)
    g.pad(-W - .02, W + .02, H, H + .045, -D, D + .03, "drewno_ciemne", .014)
    f = g.front(D - .024)
    for i, (a, b) in enumerate(((-W + .01, -.52), (-.50, -.02), (.50, W - .01))):
        if i == 1:                                                     # wiszące krzywo
            with g.at((-.50, .78, D - .010), rz=-7):
                g.pad(0, .48, -.66, 0, -.010, .012, c, .008); g.panel(g.front(.012), .03, .45, -.62, -.04, c); g.knob(g.front(.020), .41, -.26, .006, "drewno_ciemne", .014)
            g.pad(-.49, -.04, .12, .78, D - .032, D - .022, "czarny", .004); tape(g, -.485, .74, D + .004, .06, .018)
        else:
            g.pad(a, b, .12, .78, D - .026, D - .002, c, .008); g.panel(g.front(D - .002), a + .03, b - .03, .15, .75, c); g.knob(g.front(D + .008), b - .06 if i == 0 else a + .06, .55, .004, "drewno_ciemne", .014)
    for i in range(3):                                                 # szuflady, jedna bez frontu
        y0 = .12 + i * .225
        if i == 1:
            g.pad(0, .48, y0, y0 + .205, D - .032, D - .022, "czarny", .004); g.pad(.02, .46, y0 + .01, y0 + .05, -.1, D - .015, "drewno_jasne", .004)
            for k in range(4):
                g.pad(.07 + k * .09, .085 + k * .09, y0 + .05, y0 + .065, -.05, D - .02, "chrom", .003)
        else:
            g.pad(0, .48, y0, y0 + .205, D - .026, D - .002, c, .008); g.pull(g.front(D - .002, .24), 0, y0 + .11, 0, .14, "drewno_ciemne")
    # kafelki
    for i in range(16):
        for j in range(3):
            if (i, j) == (11, 2):
                continue
            x = -W + .0625 * 2 * i
            g.pad(x + .003, x + .122, H + .048 + j * .124, H + .168 + j * .124, -D, -D + .014, ("bl_mieta", "bl_biala")[(i + j) % 2] if (i * 7 + j) % 11 else "zolty", .005)
    y = H + .045
    # zlew z naczyniami
    g.pad(-.92, -.30, y - .004, y + .010, -.21, .20, "chrom", .006); g.pad(-.87, -.35, y + .009, y + .012, -.17, .16, "zeliwo", .002)
    for a, b, p, q in ((-.90, -.86, -.19, .18), (-.36, -.32, -.19, .18), (-.90, -.32, -.19, -.155), (-.90, -.32, .145, .18)):
        g.pad(a, b, y, y + .022, p, q, "chrom", .008)
    g.turn(-.61, y, -.225, [(0, 0), (.028, 0), (.028, .02), (.016, .03), (.016, .12), (0, .12)], "chrom", 16); g.curve([(-.61, y + .10, -.225), (-.61, y + .28, -.225), (-.61, y + .34, -.14), (-.61, y + .30, -.05), (-.61, y + .24, -.04)], .013, "chrom", 12)
    for s in (-1, 1):
        g.turn(-.61 + s * .075, y + .02, -.225, [(.012, 0), (.012, .035), (.026, .04), (.026, .055), (0, .058)], "chrom", 12); g.turn(-.61 + s * .075, y + .078, -.225, [(.012, 0), (0, .002)], "bl_czerwona" if s < 0 else "bl_niebieska", 10)
    for i, (x, z, r, s) in enumerate(((-.76, 0, .125, "bl_biala"), (-.755, .005, .12, "bl_mieta"), (-.765, -.005, .115, "bl_biala"), (-.75, .01, .12, "zolty"), (-.76, 0, .11, "bl_biala"))):
        with g.at((x, y + .012 + i * .022, z), rx=(4, -5, 3, 6, -8)[i], rz=(3, -4, 6, -3, 5)[i]):
            g.turn(0, 0, 0, [(0, 0), (r * .55, 0), (r * .62, .008), (r, .022), (r * .98, .027), (r * .6, .014), (0, .010)], s, 30)
    g.turn(-.48, y + .012, .03, [(0, 0), (.075, 0), (.085, .01), (.090, .10), (.094, .10), (.094, .108), (.082, .106), (.078, .03), (0, .025)], "bl_czerwona", 26); g.turn(-.48, y + .08, .03, [(.082, 0), (0, .004)], "czeko", 22); g.tube([(-.45, y + .06, .02), (-.36, y + .24, -.05)], .008, "drewno_jasne", 8)
    mug(g, -.56, y + .015, .10, "bl_niebieska", 200); g.pad(-.98, -.93, y, y + .045, .02, .10, "zolty", .008); g.pad(-.98, -.93, y + .044, y + .058, .02, .10, "bl_zielona", .004)
    # palnik z garem i zaschniętą zupą
    g.pad(-.20, .24, y, y + .055, -.17, .17, "bl_biala", .012); g.turn(.02, y + .054, -.01, [(0, 0), (.115, 0), (.115, .010), (0, .012)], "zeliwo", 28)
    for x in (-.12, .16):
        g.turn(x, y + .028, .168, [(.022, 0), (.020, .018), (0, .020)], "czarny", 14, (0, 0, 1))
    g.turn(.02, y + .066, -.01, [(0, 0), (.125, 0), (.130, .008), (.130, .17), (.138, .175), (.138, .183), (.126, .183), (.122, .13)], "ek_turkus", 32); g.turn(.02, y + .20, -.01, [(.123, 0), (.05, .006), (0, .004)], "pomarancz", 26)
    for a in (.4, 1.7, 3.1, 4.4, 5.4):
        g.ball(.02 + .07 * math.cos(a), y + .207, -.01 + .07 * math.sin(a), .018, .010, .014, ("bl_zielona", "zolty")[int(a) % 2], 10, 6)
        g.loft([(V(.02 + .1315 * math.cos(a), y + .235, -.01 + .1315 * math.sin(a)), V(.012 * math.sin(a), 0, -.012 * math.cos(a)), V(0, .006, 0)), (V(.02 + .134 * math.cos(a), y + .235, -.01 + .134 * math.sin(a)), V(.010 * math.sin(a), 0, -.010 * math.cos(a)), V(0, .030, 0))], "pomarancz", 10)
    for s in (-1, 1):
        g.tube([(.02 + s * .128, y + .18, -.045), (.02 + s * .175, y + .185, -.045), (.02 + s * .175, y + .185, .025), (.02 + s * .128, y + .18, .025)], .008, "czarny", 8, .02)
    g.tube([(.06, y + .19, .02), (.15, y + .40, .06)], .008, "chrom", 8)
    # czajnik, toster z grzanką, kubki na hakach
    g.turn(.42, y, -.05, [(0, 0), (.095, 0), (.105, .012), (.100, .08), (.070, .15), (.030, .168), (0, .170)], "bl_czerwona", 30); g.ball(.42, y + .182, -.05, .016, .016, .016, "czarny", 12, 8); g.curve([(.50, y + .06, -.05), (.555, y + .10, -.05), (.575, y + .145, -.05)], .015, "bl_czerwona", 10)
    g.curve([(.345, y + .11, -.05), (.33, y + .22, -.05), (.42, y + .265, -.05), (.51, y + .22, -.05), (.495, y + .11, -.05)], .009, "czarny", 10)
    with g.at((.76, y, -.02), ry=-12):
        g.pad(-.13, .13, .010, .175, -.075, .075, "chrom", .034); g.pad(-.135, .135, 0, .03, -.08, .08, "czarny", .008)
        for z in (-.028, .028):
            g.pad(-.09, .09, .168, .177, z - .013, z + .013, "czarny", .004)
        with g.at((0, .17, .028), rz=6):
            g.pad(-.065, .065, -.02, .085, -.009, .009, "czeko", .010); g.ball(-.032, .082, 0, .036, .022, .009, "czeko", 12, 8); g.ball(.032, .082, 0, .036, .022, .009, "czeko", 12, 8)
        g.pad(.130, .150, .09, .115, -.018, .018, "czarny", .005)
    mug(g, .93, y, .17, "zolty", 30); mug(g, .67, y, .18, "bl_mieta", 70); mug(g, .55, y, .16, "bl_biala", 140)
    # ścierka na drzwiczkach
    cloth(g, lambda u, v: (.60 + .20 * u + .01 * math.sin(v * 6), .60 - .34 * v, D + .040 + .012 * math.sin(u * 11 + v * 3)), 10, 12, "tk_biel", .008); cloth(g, lambda u, v: (.60 + .20 * u + .01 * math.sin((.6 + v * .12) * 6), .60 - .34 * (.62 + .12 * v), D + .047 + .012 * math.sin(u * 11 + (.62 + .12 * v) * 3)), 10, 3, "tk_bordo", .004)
    g.tube([(.57, .60, D), (.57, .60, D + .035), (.83, .60, D + .035), (.83, .60, D)], .007, "chrom", 8, .015)


@item
def stol_szpula(g):
    """Stół ze szpuli po kablu: karty, chipsy, kubki i kość niezgody (ostatni pączek)."""
    R_, H = .47, .74
    for y0, y1 in ((0, .045), (H - .045, H)):
        g.turn(0, y0, 0, [(0, 0), (R_ - .008, 0), (R_, .008), (R_, y1 - y0 - .008), (R_ - .008, y1 - y0), (0, y1 - y0)], "sk_sosna", 36)
        for i in range(1, 7):
            x = -R_ + i * 2 * R_ / 7
            w = math.sqrt(R_ ** 2 - x * x) - .01
            g.bar(x - .003, x + .003, y1 - .001, y1 + .0012, -w, w, "drewno_ciemne", .0005)
    for i in range(14):
        a = TAU * i / 14
        with g.at((.22 * math.sin(a), .04, .22 * math.cos(a)), ry=math.degrees(a)):
            g.pad(-.046, .046, 0, H - .08, -.012, .012, "drewno_jasne" if i % 3 else "sk_sosna", .006)
    for a in (0, 1.57, 3.14, 4.71):
        g.turn(.14 * math.cos(a), H, .14 * math.sin(a), [(.026, 0), (.024, .006), (.012, .008), (.012, .014), (0, .015)], "stal", 6)
    y = H + .001
    r = random.Random(4)
    for k, (a, n) in enumerate(((.5, 4), (2.4, 3), (4.5, 5))):         # karty trzech graczy
        for i in range(n):
            q = a + (i - n / 2) * .10
            with g.at((.35 * math.cos(q), y + i * .0015, .35 * math.sin(q)), ry=-math.degrees(q) + 90 + r.uniform(-9, 9)):
                g.pad(-.030, .030, 0, .002, -.044, .044, "bl_biala", .0008); g.pad(-.025, .025, .0018, .0026, -.039, .039, ("bl_czerwona", "bl_niebieska", "bl_czerwona")[k], .0003)
    for i, (s, c) in enumerate((("bl_biala", "bl_czerwona"), ("bl_biala", "czarny"), ("bl_biala", "bl_czerwona"))):
        with g.at((-.04 + i * .062, y, .02), ry=(8, -12, 20)[i]):
            g.pad(-.030, .030, 0, .002, -.044, .044, s, .0008); g.heart(Facade(g, V(0, .0022, 0), V(0, 1, 0), 1, 0, 1, "@stal"), 0, 0, .014, c, .0005)
    for i in range(9):                                                 # pula: śrubki i monety
        g.turn(.10 + .03 * math.cos(i * 2.4) * (i % 3), y + .004 * (i % 2), -.12 + .03 * math.sin(i * 2.4) * (i % 3), [(0, 0), (.012, 0), (.012, .004), (0, .004)], "zloto" if i % 3 else "stal", 12)
    mug(g, -.33, y, -.14, "bl_czerwona", 40); mug(g, .10, y, .39, "ek_turkus", 160); mug(g, .36, y, -.20, "zolty", 300)
    g.turn(-.14, y, -.27, [(0, 0), (.055, 0), (.095, .05), (.090, .052), (.052, .008), (0, .008)], "bl_mieta", 26)
    for i in range(16):
        a, q = i * 2.4, .02 + .045 * (i % 4) / 3
        with g.at((-.14 + q * math.cos(a), y + .040 + .010 * (i % 3), -.27 + q * math.sin(a)), rx=40 * math.sin(i * 3), rz=40 * math.cos(i * 5)):
            g.ball(0, 0, 0, .026, .004, .020, "lad", 10, 6)
    g.turn(.30, y, .20, [(0, 0), (.07, 0), (.088, .008), (.086, .012), (.066, .006), (0, .005)], "bl_biala", 26); g.ring((.30, y + .024, .20), (0, 1, 0), .034, .018, "ciasto", 24, 10); g.ring((.30, y + .031, .20), (0, 1, 0), .034, .0150, "lukier", 24, 10)
    with g.at((-.36, y, .14), ry=30):
        g.pad(-.036, .036, 0, .009, -.075, .075, "czarny", .004); g.pad(-.031, .031, .0088, .0098, -.066, .066, "ekran", .0005)


@item
def siedzisko(g):
    """Skrzynka po napojach z poduszką."""
    c = "bl_czerwona"
    W, H = .20, .36
    for s in (-1, 1):
        for a, b in ((.0, .10), (.15, .22), (H - .09, H)):
            g.pad(-W, W, a, b, *sorted((s * W, s * (W - .016))), c, .006); g.pad(*sorted((s * W, s * (W - .016))), a, b, -W, W, c, .006)
        for q in (-1, -.34, .34, 1):
            g.pad(q * (W - .022) - .020, q * (W - .022) + .020, 0, H, *sorted((s * W, s * (W - .012))), c, .005); g.pad(*sorted((s * W, s * (W - .012))), 0, H, q * (W - .022) - .020, q * (W - .022) + .020, c, .005)
    g.pad(-W, W, H - .02, H, -W, W, c, .006)
    g.pad(-W + .005, W - .005, H, H + .075, -W + .005, W - .005, "tk_musztarda", .034, .012); g.loop(-W + .018, W - .018, -W + .018, W - .018, H + .037, "tk_bordo", .006, bend=.05); g.turn(0, H + .076, 0, [(.018, 0), (.014, .010), (0, .012)], "tk_bordo", 14)
    patch(g, g.front(W - .003), .08, H + .04, .030, .022, "tk_granat", 10)


@item
def kanapa_weteran(g):
    """Kanapa, której nikt nie odebrał: łaty, taśma, sprężyna, cegły zamiast nogi i śpiwór na noc."""
    c, d = "tk_zielen", "tk_oliwka"
    W, D = .98, .42
    g.pad(-W + .06, W - .06, .14, .32, -D + .02, D - .03, c, .040)
    for i in range(3):                                                 # poduchy, środkowa zapadnięta
        a = -.79 + i * .528
        y1 = .47 if i != 1 else .44
        with g.at((a + .262, .30, .05), rz=(2, 0, -2)[i]):
            g.pad(-.258, .258, 0, y1 - .30, -.36, .34, c if i != 2 else "tk_braz", .055, .020 if i != 1 else -.012); g.loop(-.244, .244, -.345, .325, y1 - .325, d, .007)
    g.pad(-W + .10, W - .10, .30, .90, -D, -D + .17, c, .070, .010)
    for i in range(3):
        a = -.79 + i * .528
        with g.at((a + .262, .45, -D + .20), rx=-10, rz=(-2, 1, 3)[i]):
            g.pad(-.254, .254, 0, .46, -.07, .09, c, .060, .022); g.turn(0, .25, .112, [(.020, 0), (.016, .008), (0, .010)], d, 14, (0, 0, 1))
    for s in (-1, 1):
        g.pad(*sorted((s * (W - .20), s * W)), .12, .62, -D + .01, D, c, .085, .010); f = g.front(D + .002, s * (W - .10)); g.turn(*f.P(0, .52, 0), [(.062, 0), (.058, .010), (.020, .014), (0, .012)], d, 24, (0, 0, 1))
    for x, z in ((-W + .12, D - .08), (-W + .12, -D + .08), (W - .12, -D + .08)):
        g.leg(x, z, .15, "drewno_ciemne", .022, .030)
    for i in range(2):
        with g.at((W - .12, i * .068, D - .09), ry=12 - 20 * i):
            g.pad(-.10, .10, .001, .067, -.055, .055, "rdza" if i else "bl_czerwona", .007)
    f = g.front(D - .028)
    patch(g, f, -.52, .235, .075, .050, "tk_bordo", 6); patch(g, g.front(.392), -.62, .39, .050, .040, "tk_musztarda", -8)
    patch(g, Facade(g, V(-W + .10, .622, .08), V(0, 1, 0), 1, 0, 1, "@stal"), 0, 0, .055, .095, "tk_granat", 10)
    for v, r in ((.30, 28), (.36, -12)):                               # taśma na rozdartym podłokietniku
        with g.at((W - .10, v, D + .003), rz=r):
            g.bar(-.105, .105, -.022, .022, 0, .003, "tasma", .001)
    # dziura ze sprężyną i watą
    with g.at((.10, .445, .20)):
        for k in range(7):
            a = k * .9
            g.ball(.055 * math.cos(a), .002, .045 * math.sin(a), .030, .020, .026, "tk_biel", 12, 8)
        g.curve([(.026 * math.cos(t), .005 + t * .0062, .026 * math.sin(t)) for t in (i * .55 for i in range(44))], .0038, "stal", 7, 2)
    # koc na oparciu, poduszka i pilot między poduchami
    cloth(g, lambda u, v: (.32 + .42 * u, *(((.955 + .012 * math.sin(u * 8), -D - .015 + .30 * v / .45)) if v < .45 else (.955 - (v - .45) * .62, -D + .295 + .05 * math.sin((v - .45) * 3) + .012 * math.sin(u * 14 + v * 5)))), 14, 18, "tk_pomarancz", .018)
    with g.at((-.62, .50, .08), rx=-58, ry=22):
        pillow(g, 0, 0, 0, .19, .16, "tk_lila")
    with g.at((-.28, .475, .20), ry=30, rz=24):
        g.pad(-.022, .022, 0, .020, -.08, .08, "czarny", .007)
        for i in range(8):
            g.pad(-.013 + (i % 2) * .016, -.003 + (i % 2) * .016, .019, .023, -.05 + i // 2 * .025, -.038 + i // 2 * .025, "bl_czerwona" if i == 0 else "bl_biala", .002)


# --- drobiazgi ---------------------------------------------------------------------------------------------

@item
def tablica_korkowa(g):
    """Korkowa tablica: grafik, ranking, zdjęcie pierwszej kanapy i wojna o pierogi."""
    W, H = .72, .92
    g.pad(-W, W, 0, H, .004, .024, "futro", .004); g.pad(-W + .01, W - .01, .01, H - .01, .020, .028, "sznur", .002)
    for a, b, c, d in ((-W - .03, W + .03, -.03, .025), (-W - .03, W + .03, H - .025, H + .03), (-W - .03, -W + .025, -.03, H + .03), (W - .025, W + .03, -.03, H + .03)):
        g.pad(a, b, c, d, 0, .042, "drewno_ciemne", .010)
    for i, (u, v, w, cell, r) in enumerate(((-.50, .60, .34, 5, 2), (-.12, .64, .33, 4, -3), (.22, .63, .31, 7, 4), (.53, .62, .28, 6, -4))):
        h = w * 1.5
        with g.at((u, v, .0285), rz=r):
            g.bar(-w / 2, w / 2, -h / 2, h / 2, 0, .003, "papier", .001); g.tag(g.front(.003), 0, 0, w, 0, .0008, bill(cell), "plakaty")
            g.turn(0, h / 2 - .018, .003, [(.006, 0), (.006, .008), (.011, .012), (.011, .018), (0, .022)], ("bl_czerwona", "zolty", "bl_niebieska", "bl_zielona")[i], 14, (0, 0, 1))
    for u, v, w, cell, r in ((-.50, .17, .36, 9, -4), (.46, .19, .36, 3, 3)):
        with g.at((u, v, .0285), rz=r):
            h = w * .64 / .96
            g.bar(-w / 2, w / 2, -h / 2, h / 2, 0, .003, "papier", .001); g.tag(g.front(.003), 0, 0, w, cell, .0008, CROP, A)
            g.turn(0, h / 2 - .016, .003, [(.006, 0), (.006, .008), (.011, .012), (.011, .018), (0, .022)], "bl_czerwona", 14, (0, 0, 1))
    for u, v, c, r in ((-.16, .20, "zolty", 6), (-.02, .13, "bl_roz", -8), (.10, .23, "bl_mieta", 3), (.14, .09, "zolty", -4)):
        with g.at((u, v, .0285), rz=r):
            g.bar(-.052, .052, -.052, .052, 0, .003, c, .001)
            for k in range(3):
                g.bar(-.038, .030 - .02 * (k == 2), .024 - k * .022, .028 - k * .022, .0028, .0034, "czarny", .0002)
            g.turn(0, .040, .003, [(.005, 0), (.005, .006), (.009, .010), (0, .016)], "bl_niebieska", 12, (0, 0, 1))
    g.tube([(-.49, .83, .050), (-.12, .86, .052), (.23, .84, .050), (.53, .80, .050)], .0022, "bl_czerwona", 5)
    g.ring((.62, .07, .040), (0, 0, 1), .020, .003, "chrom", 16, 6); g.pad(.612, .628, .0, .052, .038, .044, "zloto", .002)


@item
def pranie(g):
    """Sznur z praniem w poprzek pokoju, 4,24 m (haki w x = -2,12 i 2,12, y = 0)."""
    X = 2.12
    y = lambda x: -.17 * (1 - (x / X) ** 2)
    for s in (-1, 1):
        g.pad(*sorted((s * X, s * (X - .012))), -.045, .045, -.035, .035, "stal", .005); g.ring((s * (X - .035), 0, 0), (0, 0, 1), .024, .006, "chrom", 16, 7)
    g.curve([(-X + .05 + i * (2 * X - .1) / 16, y(-X + .05 + i * (2 * X - .1) / 16), 0) for i in range(17)], .005, "bl_biala", 7)
    for x, c, c2, h in ((-1.78, "tk_bordo", "tk_krem", False), (-1.52, "tk_granat", "tk_musztarda", True), (.92, "tk_szary", "tk_bordo", False), (1.18, "tk_zielen", "tk_krem", True), (1.74, "tk_biel", "tk_granat", False)):
        sock(g, x, y(x) - .012, 0, c, 6, c2, h); peg(g, x, y(x) - .005, 0, "zolty" if h else "drewno_jasne")
    # bokserki w serca
    x = -.98
    g.pad(x - .20, x + .20, y(x) - .10, y(x) - .010, -.016, .016, "bl_biala", .014)
    for s in (-1, 1):
        with g.at((x + s * .105, y(x) - .08, 0), rz=s * 7):
            g.pad(-.112, .112, -.25, .02, -.018, .018, "bl_biala", .015, .004)
    for sg in (1, -1):
        f = g.front(sg * .0215, 0, sg < 0)
        for i, (u, v) in enumerate(((-.12, -.17), (-.05, -.28), (-.17, -.27), (.10, -.19), (.17, -.28), (.06, -.29), (0, -.13))):
            g.heart(f, (x + u) * sg, y(x) + v, .020, "bl_czerwona", .0015)
        f.box((x - .20) * sg if sg > 0 else -(x + .20), (x + .20) * sg if sg > 0 else -(x - .20), y(x) - .045, y(x) - .018, -.004, -.0025, "@bl_czerwona", "d")
    for s in (-1, 1):
        peg(g, x + s * .15, y(x) - .005, 0)
    # koszulka „EKIPA” do góry nogami i ręcznik
    x = -.28
    cloth(g, lambda u, v: (x - .24 + .48 * u, y(x) - .01 - .58 * v, .014 * math.sin(u * 8 + v * 3) * v), 14, 16, "tk_pomarancz", .012)
    for s in (-1, 1):
        cloth(g, lambda u, v, s=s: (x + s * (.225 + .13 * u), y(x) - .40 - .15 * v - .09 * u, .014 * math.sin(4 + v * 3) + .006), 6, 6, "tk_pomarancz", .012); peg(g, x + s * .20, y(x) - .005, 0, "bl_niebieska")
    x = .44
    cloth(g, lambda u, v: (x - .20 + .40 * u, y(x) - .008 - .74 * v, .018 + .020 * math.sin(u * 7 + v * 2) * v), 12, 18, "tk_biel", .014)
    for a in (.70, .80, .90):
        cloth(g, lambda u, v, a=a: (x - .20 + .40 * u, y(x) - .008 - .74 * (a + .05 * v), .018 + .020 * math.sin(u * 7 + (a + .05 * v) * 2) * (a + .05 * v)), 12, 2, "tk_granat", .020)
    for s in (-1, 1):
        peg(g, x + s * .16, y(x) - .005, 0, "bl_czerwona")
    peg(g, 1.46, y(1.46) - .005, 0); peg(g, 1.52, y(1.52) - .005, 0, "zolty")


@item
def kosz_prania(g):
    """Kosz, który od miesiąca „zaraz” będzie wyprany."""
    n = 20
    for j in range(9):
        r0 = .19 + j * .0075
        g.ring((0, .025 + j * .050, 0), (0, 1, 0), r0, .017, "rattan" if j % 2 else "sznur", 30, 8)
    for i in range(n):
        a = TAU * i / n
        g.tube([(.185 * math.cos(a), .01, .185 * math.sin(a)), (.258 * math.cos(a), .45, .258 * math.sin(a))], .007, "sznur", 6)
    g.turn(0, 0, 0, [(0, 0), (.185, 0), (.185, .02), (0, .02)], "rattan", 26); g.ring((0, .455, 0), (0, 1, 0), .258, .018, "rattan", 30, 8)
    for x, yy, z, a, b, c, s in ((0, .44, 0, .20, .10, .19, "tk_granat"), (-.10, .51, .06, .13, .08, .12, "tk_bordo"), (.11, .50, -.04, .12, .09, .13, "tk_musztarda"), (.02, .58, .03, .12, .07, .11, "tk_biel"), (-.03, .54, -.12, .11, .07, .09, "tk_zielen")):
        g.ball(x, yy, z, a, b, c, s, 22, 13)
    cloth(g, lambda u, v: (.05 + .16 * u, .50 + .07 * math.sin(v * 3) - .34 * max(v - .45, 0), .14 + .16 * min(v / .5, 1) + .010 * math.sin(u * 9)), 8, 12, "tk_pomarancz", .012)
    with g.at((-.17, .52, .20), rz=0):
        sock(g, 0, .02, .05, "tk_szary", 0, "tk_bordo", True)
    boot(g, .36, .20, 60, "tk_granat", .046, lie=88, k=.9)
    g.loft([(V(-.30, .006, .24), V(.07, 0, .02), V(-.01, .004, .04)), (V(-.30, .030, .24), V(.05, 0, .015), V(-.01, .004, .028)), (V(-.30, .036, .24), V(.004, 0, 0), V(0, 0, .004))], "tk_biel", 18)


@item
def polka_na_buty(g):
    """Ławeczka na buty z listewek: komplet, prawie."""
    W, D = .62, .17
    for x in (-W, W):
        g.pad(x - .020, x + .020, 0, .46, -D, D, "drewno_ciemne", .008)
    for y in (.10, .42):
        for i in range(4):
            z = -D + .012 + i * .084
            g.pad(-W, W, y, y + .026, z, z + .072, "sk_sosna" if i % 2 else "drewno_jasne", .007)
    for x, c, r in ((-.50, "tk_braz", 0), (-.37, "tk_braz", 6), (-.17, "sk_czarna", -5), (-.04, "sk_czarna", 3), (.18, "bl_zielona", 8), (.44, "tk_granat", -12)):
        boot(g, x, -.02, r, c, .127)
    boot(g, -.46, 0, -20, "zolty", .447); boot(g, -.32, .02, 12, "zolty", .447)
    g.pad(.02, .20, .447, .520, -.09, .09, "bl_niebieska", .008); g.pad(.015, .205, .500, .528, -.095, .095, "bl_biala", .006)
    g.turn(.38, .447, 0, [(0, 0), (.040, 0), (.042, .004), (.042, .028), (.038, .032), (0, .032)], "czarny", 22); g.turn(.38, .479, 0, [(.034, 0), (.030, .003), (0, .003)], "bl_czerwona", 20)
    with g.at((.52, .447, .01), ry=70):
        g.pad(-.075, .075, 0, .028, -.024, .024, "drewno_jasne", .010); g.pad(-.070, .070, -.0, .012, -.030, .030, "czarny", .004)


@item
def nocna_skrzynka(g):
    """Stolik nocny z dwóch skrzynek: budzik, szklanka ze sztuczną szczęką, stopery i książka."""
    crate(g, .24, .29, .17); crate(g, .23, .27, .165, o=(.012, .296, .005))
    y = .572
    with g.at((-.10, y, .02), ry=16):                                  # budzik
        g.turn(0, .085, -.030, [(0, 0), (.062, 0), (.068, .008), (.068, .052), (.060, .060)], "bl_czerwona", 28, (0, 0, 1)); g.turn(0, .085, .028, [(.060, 0), (0, .001)], "bl_biala", 26, (0, 0, 1)); f = g.front(.0305)
        for i in range(12):
            a = TAU * i / 12
            f.box(.048 * math.sin(a) - .003, .048 * math.sin(a) + .003, .085 + .048 * math.cos(a) - .003, .085 + .048 * math.cos(a) + .003, 0, .0008, "@czarny", "d")
        g.tube([(0, .085, .032), (.012, .112, .032)], .0025, "czarny", 6); g.tube([(0, .085, .033), (-.034, .078, .033)], .002, "czarny", 6)
        for s in (-1, 1):
            with g.at((s * .040, .148, 0), rz=-s * 28):
                g.turn(0, 0, 0, [(.030, 0), (.028, .012), (.014, .022), (0, .024)], "chrom", 20)
            g.tube([(s * .036, .030, 0), (s * .052, 0, 0)], .006, "chrom", 8)
        g.tube([(0, .150, 0), (0, .180, 0)], .004, "chrom", 6); g.ball(0, .182, 0, .010, .008, .008, "chrom", 10, 6)
    g.turn(.07, y, .08, [(0, 0), (.032, 0), (.038, .10), (.036, .10), (.030, .006), (0, .006)], "folia", 24); g.turn(.07, y + .006, .08, [(0, 0), (.030, 0), (.0345, .066), (0, .067)], "lod", 22)
    for s, v in ((1, .030), (-1, .046)):
        g.curve([(.07 + .020 * math.sin(a), y + v, .08 + .020 * math.cos(a)) for a in (-1.5 + k * .5 for k in range(7))], .0055, "bl_roz", 8)
        for k in range(6):
            a = -1.3 + k * .52
            g.pad(.07 + .021 * math.sin(a) - .0035, .07 + .021 * math.sin(a) + .0035, y + v + s * .009 - .005, y + v + s * .009 + .005, .08 + .021 * math.cos(a) - .003, .08 + .021 * math.cos(a) + .003, "bl_biala", .002)
    with g.at((.13, y, -.07), ry=-14):
        g.pad(-.065, .065, 0, .026, -.09, .09, "bl_zielona", .004); g.pad(-.056, .068, .004, .022, -.084, .084, "papier", .003)
        g.pad(-.060, .055, .026, .046, -.08, .08, "bl_niebieska", .004); g.pad(-.052, .058, .030, .042, -.075, .075, "papier", .003)
    g.pad(-.16, .08, .012, .060, -.12, .12, "tk_bordo", .020); g.pad(-.13, .11, .058, .100, -.11, .13, "tk_granat", .020)                                       # w środku ubrania i komiksy
    for i, c in enumerate(("bl_czerwona", "zolty", "bl_mieta", "bl_niebieska", "bl_roz")):
        with g.at((-.17 + i * .030, .312, .02), rz=-6 if i == 4 else 0):
            g.pad(-.011, .011, 0, .19 + .01 * (i % 3), -.10, .09, c, .003)


@item
def wiadro_przeciek(g):
    """Wiadro na wodę z dachu, z kałużą i kaczką."""
    r = lambda a: .34 + .05 * math.sin(3 * a + 1) + .03 * math.sin(5 * a)
    q = [V(r(TAU * i / 40) * math.cos(TAU * i / 40), .004, .85 * r(TAU * i / 40) * math.sin(TAU * i / 40)) for i in range(40)]
    for a, b in zip(q, q[1:] + q[:1]):
        g.poly([V(0, .006, 0), a, b], "@folia_cien", V(0, 1, 0)); g.poly([a, b, V(b[0] * 1.03, .001, b[2] * 1.03), V(a[0] * 1.03, .001, a[2] * 1.03)], "@folia", a + b + V(0, .3, 0))
    g.turn(0, .004, 0, [(0, 0), (.105, 0), (.110, .010), (.142, .235), (.152, .238), (.152, .250), (.138, .250), (.128, .18)], "alu", 34); g.ring((0, .15, 0), (0, 1, 0), .132, .005, "alu", 32, 7); g.turn(0, .190, 0, [(.130, 0), (0, .002)], "lod", 30)
    g.curve([(-.146, .235, 0), (-.150, .16, .10), (0, .10, .170), (.150, .16, .10), (.146, .235, 0)], .005, "stal", 8); g.turn(-.05, .098, .168, [(.011, 0), (.011, .10), (0, .10)], "drewno_jasne", 12, (1, 0, 0))
    g.ball(.02, .208, -.02, .036, .026, .046, "zolty", 18, 11); g.ball(.02, .245, .014, .022, .022, .022, "zolty", 16, 10); g.pad(.008, .032, .238, .245, .030, .050, "pomarancz", .003)
    for s in (-1, 1):
        g.ball(.02 + s * .013, .252, .031, .0035, .004, .003, "czarny", 8, 5)
    for i in range(3):                                                 # kręgi na wodzie
        g.ring((-.055, .1925, .035), (0, 1, 0), .012 + .014 * i, .0014, "bl_biala", 22, 5)
    g.ball(-.055, .30, .035, .007, .012, .007, "lod", 10, 8)


@item
def dywan(g):
    """Wytarty dywan 2,3 x 1,5 z podwiniętym rogiem, łatą i czymś zamiecionym pod spód."""
    X, Z = 1.15, .75

    def P(u, v):
        x, z = -X + 2 * X * u, -Z + 2 * Z * v
        bump = .030 * math.exp(-((x + .62) ** 2 + (z + .30) ** 2) / .020)
        c = max(0.0, (x - .80) + (z - .40) - .20)
        return (x - c * .30, .012 + bump + .004 * math.sin(x * 9) * math.sin(z * 7) + 1.3 * c * c, z - c * .30)
    bands = ("tk_bordo", "tk_musztarda", "tk_granat", "tk_krem", "tk_bordo", "tk_krem", "tk_granat", "tk_musztarda", "tk_bordo")
    w = (.10, .035, .08, .035, .50, .035, .08, .035, .10)
    v = 0
    for c, k in zip(bands, w):
        cloth(g, lambda a, b, v=v, k=k: P(a, v + k * b), 60, max(3, int(k * 40)), c, .014); v += k
    top = lambda x, z: V(*P((x + X) / 2 / X, (z + Z) / 2 / Z)) + V(0, .009, 0)
    for cx in (-.75, 0, .75):                                          # romby
        for s, c in ((.27, "tk_krem"), (.21, "tk_granat"), (.12, "tk_musztarda")):
            e = .001 * (.3 - s) * 20
            q = [top(cx + s, 0), top(cx, s), top(cx - s, 0), top(cx, -s)]
            m = top(cx, 0)
            for a, b in zip(q, q[1:] + q[:1]):
                g.poly([m + V(0, e, 0), a + V(0, e, 0), b + V(0, e, 0)], "@" + c, V(0, 1, 0))
    patch(g, Facade(g, V(.36, .024, -.40), V(0, 1, 0), 1, 0, 1, "@stal"), 0, 0, .10, .075, "tk_zielen", 12)
    for i in range(46):
        z = -Z + .015 + i * (2 * Z - .03) / 45
        for s in (-1, 1):
            if (s > 0 and z > .40) or (i * 7 + s) % 13 == 0:
                continue
            p = V(*P(0 if s < 0 else 1, (z + Z) / 2 / Z))
            g.tube([p, p + V(s * .055, -.006, .010 * math.sin(i * 2.3))], .003, "tk_krem", 5)


@item
def lampki(g):
    """Kolorowe lampki na kablu, 4,2 m; jedna oczywiście nie świeci."""
    X, n = 2.1, 18
    y = lambda x: -.13 * abs(math.sin((x + X) / X * TAU / 2 * 1.5))
    g.curve([(-X + i * 2 * X / 48, y(-X + i * 2 * X / 48), 0) for i in range(49)], .004, "czarny", 6, 2)
    glow = ("swiatlo", "neon", "neon_cyjan", "neon_zolty", "neon_fiolet")
    for i in range(n):
        x = -X + (i + .5) * 2 * X / n
        g.turn(x, y(x) + .004, 0, [(0, 0), (.011, 0), (.013, .028), (0, .030)], "czarny", 10, (0, -1, 0)); g.ball(x, y(x) - .050, 0, .019, .027, .019, "bl_czarna" if i == 11 else glow[i % 5], 12, 9)
    for i in range(4):
        g.pad(-X + i * 1.4 - .010, -X + i * 1.4 + .010, y(-X + i * 1.4) - .008, y(-X + i * 1.4) + .012, -.012, .006, "bl_biala", .003)


@item
def lotki(g):
    """Tarcza do lotek na kawałku kartonu; większość rzutów trafiła w ścianę."""
    g.pad(-.36, .36, -.38, .36, .002, .012, "karton", .003)
    for a, b, r in ((-.33, .33, 45), (.33, .33, -45), (-.33, -.35, -45), (.33, -.35, 45)):
        with g.at((a, b, .013), rz=r):
            g.bar(-.06, .06, -.018, .018, 0, .002, "tasma", .0005)
    g.turn(0, 0, .010, [(0, 0), (.225, 0), (.232, .006), (.232, .030), (.225, .036), (0, .036)], "czarny", 40, (0, 0, 1))
    f = g.front(.0465)
    for i in range(20):
        a0, a1 = TAU * (i - .5) / 20, TAU * (i + .5) / 20
        for r0, r1, c in ((.018, .100, ("bl_czarna", "tk_krem")[i % 2]), (.100, .114, ("bl_czerwona", "bl_zielona")[i % 2]), (.114, .172, ("bl_czarna", "tk_krem")[i % 2]), (.172, .186, ("bl_czerwona", "bl_zielona")[i % 2])):
            g.poly([f.P(r * math.sin(a), r * math.cos(a), 0) for r, a in ((r0, a0), (r1, a0), (r1, a1), (r0, a1))], "@" + c, f.n)
    for r, c in ((.018, "bl_zielona"), (.009, "bl_czerwona")):
        g.turn(*f.P(0, 0, .0003 if r > .01 else .0008), [(r, 0), (0, .0005)], c, 18, (0, 0, 1))
    for u, v, d, c in ((.05, .11, .046, "bl_czerwona"), (-.13, .04, .046, "bl_niebieska"), (.27, -.14, .012, "bl_czerwona"), (-.42, .20, 0, "zolty"), (.44, .28, 0, "zolty"), (.30, -.44, 0, "bl_niebieska")):
        with g.at((u, v, d), rx=-6 + 12 * (u > 0), ry=5):
            g.turn(0, 0, -.004, [(.0015, 0), (.0015, .03), (.006, .034), (.007, .075), (.003, .082), (.003, .125)], "zloto", 10, (0, 0, 1))
            for k in range(4):
                a = TAU * k / 4 + .6
                p = V(math.cos(a), math.sin(a), 0)
                for s in (1, -1):
                    g.poly([V(0, 0, .092), p * .026 + V(0, 0, .108), p * .026 + V(0, 0, .135), V(0, 0, .128)], "@" + c, np.cross(p, V(0, 0, 1)) * s)
    for u, v in ((-.46, .02), (.42, .04), (.10, .43), (-.30, -.46), (.47, -.20)):
        g.turn(u, v, .001, [(.007, 0), (0, .0005)], "czarny", 8, (0, 0, 1))


@item
def drzwi(g):
    """Skrzydło drzwi do sypialni 1,06 x 2,28: z paneli, z szyldem, dziurą zabitą deską i śladem po bucie."""
    W, H, D = .53, 2.28, .024
    g.pad(-W, W, .004, H, -D, D, "ek_turkus", .008)
    for sg in (1, -1):
        f = g.front(sg * D, 0, sg < 0)
        for v0, v1 in ((.16, .92), (1.02, 2.14)):
            for a, b in ((-W + .10, -.035), (.035, W - .10)):
                g.panel(f, a, b, v0, v1, "ek_turkus", .012)
        F.rb(f, -W + .02, W - .02, .02, .13, 0, .006, "@alu", .003)     # blacha na kopniaki
        for u in (-W + .05, 0, W - .05):
            g.screw(f, u, .075, .006, .008)
        k = -sg * (W - .07)                                             # klamka przy x = -W
        F.rb(f, k - .026, k + .026, .96, 1.16, 0, .008, "@zloto", .004); g.turn(*f.P(k, 1.09, .006), [(.012, 0), (.012, .045)], "zloto", 12, tuple(f.n)); g.tube([f.P(k, 1.09, .048), f.P(k + sg * .11, 1.085, .050)], .010, "zloto", 10); g.turn(*f.P(k, .995, .008), [(.007, 0), (0, .0005)], "czarny", 10, tuple(f.n))
        r = random.Random(3 + sg)
        for i in range(9):                                             # odpryski farby
            u, v, s = r.uniform(-W + .04, W - .04), r.choice((.15, .97, 2.19, .96)) + r.uniform(-.02, .02), r.uniform(.010, .024)
            g.poly([f.P(u + a * s, v + b * s * .7, .0008) for a, b in ((-1, .1), (-.3, -.8), (.8, -.5), (1, .3), (.1, .9))], "@drewno_jasne", f.n)
    f = g.front(D + .012)                                              # przód: szyld i zabita dziura
    with g.at((0, 1.62, D + .012), rz=-2.5):
        g.pad(-.32, .32, -.21, .21, 0, .014, "sk_sosna", .006); g.tag(g.front(.014), 0, 0, .60, 0, .001, CROP, A)
        for u in (-.29, .29):
            for v in (-.18, .18):
                g.screw(g.front(.014), u, v, 0, .008)
    with g.at((.16, .52, D + .012), rz=14):
        g.pad(-.24, .24, -.055, .055, 0, .018, "drewno_jasne", .006)
        for u in (-.21, .21):
            g.screw(g.front(.018), u, .02, 0, .008); g.screw(g.front(.018), u, -.025, 0, .008)
    with g.at((-.24, .60, D + .0125), rz=20):                          # odcisk buta
        q = g.front(0)
        for v, w in ((-.10, .036), (-.075, .040), (-.05, .038), (.005, .034), (.035, .044), (.065, .048), (.095, .044), (.122, .032)):
            q.box(-w, w, v - .009, v + .009, 0, .0008, "@bl_czarna", "d")
    b = Facade(g, V(0, 0, -D - .012), V(0, 0, -1), 1, 0, 1, "@stal")   # tył: cisza nocna i szlafrok na haku
    with g.at((0, 1.60, -D - .010), ry=180, rz=2):
        _board(g, .56, 5, 0, 0, CROP, "sk_granat", .016)
    g.curve([b.P(.20, 1.46, 0), b.P(.20, 1.44, .05), b.P(.20, 1.48, .07)], .007, "zloto", 8)


@item
def drzwi_rama(g):
    """Ościeżnica w otwór 1,2 x 2,405 w ścianie grubości 0,4 m; drewniana, z próbą dwóch kolorów."""
    W, H, D = .60, 2.40, .215
    for s in (-1, 1):
        g.pad(*sorted((s * W, s * (W - .062))), 0, H, -D, D, "drewno_ciemne", .008)
        for z in (-D, D):
            g.pad(*sorted((s * (W + .05), s * (W - .070))), 0, H + .05, z - .012, z + .012, "ek_krem", .008)
    g.pad(-W, W, H - .062, H, -D, D, "drewno_ciemne", .008)
    for z in (-D, D):
        g.pad(-W - .08, W + .08, H - .070, H + .055, z - .015, z + .015, "ek_krem", .010)
    g.pad(-W + .05, W - .05, 0, .008, -D, D, "alu", .003)
    f = g.front(D + .014)
    for i in range(5):                                                 # kreski wzrostu ekipy (i kanapy)
        v = 1.10 + i * .165
        f.box(W - .050, W - .012 - .012 * (i % 2), v, v + .005, 0, .0008, "@" + ("czarny", "bl_czerwona", "bl_niebieska")[i % 3], "d")


for _n, _w, _c, _p, _rim in (("plakat_pracownik", .56, 0, 1, "drewno_ciemne"), ("plakat_film", .60, 1, 1, None), ("plakat_urlop", .54, 2, 1, None), ("plakat_disco", .58, 3, 1, None), ("plakat_chrapanie", .52, 4, 1, None), ("plakat_taniec", .56, 14, 1, None),
                             ("tab_zmywanie", .74, 10, 0, "sk_sosna"), ("tab_cisza", .60, 5, 0, "sk_granat"), ("tab_wifi", .36, 9, 0, None), ("tab_lodowka", .30, 3, 0, None), ("tab_drzemka", .50, 14, 0, "drewno_ciemne"), ("tab_prycze", .42, 15, 0, None)):
    def _f(g, w=_w, c=_c, p=_p, rim=_rim):
        crop, atlas = (bill(c), "plakaty") if p else (CROP, A)
        cell = 0 if p else c
        h = w * (crop[3] - crop[1]) / (crop[2] - crop[0])
        if rim:
            _board(g, w, cell, 0, .002, crop, rim, atlas=atlas)
            return
        # papier na taśmę, jeden róg odklejony
        P = lambda u, v: V(-w / 2 + w * u, h * v, .006 + (.22 * max(0.0, u + v - 1.72) ** 1.1 if p else 0))
        k = 16
        for i in range(k):
            for j in range(k):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                g.poly([P(a / k, b / k) for a, b in q], "@" + atlas, V(0, 0, 1), uv2=[((cell % 4 + crop[0] + (crop[2] - crop[0]) * a / k) / 4, (cell // 4 + crop[3] + (crop[1] - crop[3]) * b / k) / 4) for a, b in q])
                g.poly([P(a / k, b / k) - V(0, 0, .002) for a, b in q], "@papier", V(0, 0, -1))
        for u, v, r in ((0, 1, 45), (0, 0, -45), (1, 0, 45)):
            with g.at((-w / 2 + w * u, h * v, .008), rz=r):
                g.bar(-.040, .040, -.013, .013, 0, .0015, "tasma", .0005)
    _f.__name__ = _n
    item(_f)


def main():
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
    main()
