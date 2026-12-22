"""Statki w porcie i na redzie, holownik, boje. Linia wody y = 0, dziób = +Z, metry."""
import math

import numpy as np

import fittings as F
from kit import Decor, V, unit
from port import D, L, beam, flood, lab, rail

STACK = ["paint", "red", "blue", "yellow", "white", "copper", "rust", "zinc", "terracotta"]


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


class Hull:
    """Kadłub z przekrojów: szerokość pokładu, wodnicy i dna łączona po wysokości, dziób wychylony do przodu."""

    def __init__(self, g, length, b, deck, fore=1.8, wall=1.0, draft=3.0, n=36, slot="paint", rake=3.2, blunt=.22):
        self.g, self.L, self.b, self.deck, self.fore, self.blunt, self.rake, self.draft = g, length, b, deck, fore, blunt, rake, draft
        ts = [i / n for i in range(n + 1)]
        ts = sorted(set(ts + [1 - .004, 1 - .012, 1 - .02]))
        rows = [(-draft, None), (-draft * .5, "red"), (0, "red"), (.3, "red"), (.5, "white"), (.35, slot), (.7, slot), (1.0, slot), (2.0, slot)]

        def y_at(k, t):
            y = rows[k][0]
            top = self.top(t)
            return y if k < 5 else (top + wall if k == 8 else .5 + (top - .5) * y)
        P = np.array([[V(self.half(t, y_at(k, t)), y_at(k, t), self.z(t, y_at(k, t))) for k in range(len(rows))] for t in ts])
        N = np.zeros_like(P)
        for i in range(len(ts)):
            for k in range(len(rows)):
                a, c = P[min(i + 1, len(ts) - 1), k] - P[max(i - 1, 0), k], P[i, min(k + 1, len(rows) - 1)] - P[i, max(k - 1, 0)]
                q = np.cross(c, a)
                q = q if q[0] >= 0 else -q
                N[i, k] = unit(q + V(1e-6, 0, 0))
        for s in (-1, 1):
            m = V(s, 1, 1)
            for i in range(len(ts) - 1):
                for k in range(len(rows) - 1):
                    ids = [(i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)]
                    nn = [N[a] * m for a in ids]
                    g.poly([P[a] * m for a in ids], rows[k + 1][1], sum(nn), normals=nn)
                    if k == 7:       # wewnętrzna strona nadburcia
                        inn = V(-.12 * s, 0, 0)
                        g.poly([P[a] * m + inn for a in ids], "white", -sum(nn), normals=[-q for q in nn])
                        g.poly([P[i, 8] * m, P[i + 1, 8] * m, P[i + 1, 8] * m + inn, P[i, 8] * m + inn], D, V(0, 1, 0))
        f = V(-1, 1, 1)
        for i in range(len(ts) - 1):
            g.poly([P[i, 7], P[i + 1, 7], P[i + 1, 7] * f, P[i, 7] * f], D, V(0, 1, 0))
        for k in range(len(rows) - 1):       # pawęż
            g.poly([P[0, k], P[0, k + 1], P[0, k + 1] * f, P[0, k] * f], rows[k + 1][1], V(0, 0, -1))
        for s in (-1, 1):                    # listwa odbojowa
            for i in range(0, len(ts) - 4, 1):
                a, c = P[i, 7] * V(s, 1, 1), P[i + 1, 7] * V(s, 1, 1)
                g.bar(a, c, .22, D)

    def top(self, t):
        return self.deck + self.fore * smooth(.83, .89, t)

    def half(self, t, y):
        u = max(0.0, (t - (1 - self.blunt)) / self.blunt)
        deck = self.b * (.84 + .16 * smooth(0, .08, t)) * max(0.0, 1 - u ** 2.3) ** .5
        u = max(0.0, (t - (1 - self.blunt * 1.5)) / (self.blunt * 1.5))
        water = self.b * (.5 + .5 * smooth(0, .2, t)) * max(0.0, 1 - u ** 1.7)
        keel = self.b * (.12 + .8 * smooth(.03, .3, t)) * max(0.0, 1 - u ** 1.3)
        if y < 0:
            return keel + (water - keel) * max(0.0, 1 + y / self.draft) ** .6
        return water + (deck - water) * min(1.0, y / self.top(t)) ** 1.3

    def z(self, t, y):
        return (t - .5) * self.L + self.rake * smooth(.8, 1, t) * max(0.0, y) / self.deck - .8 * smooth(.1, 0, t) * max(0, -y) * -1


def glazing(g, a, b, y0, y1, n, count):
    """Rząd okien między (x, z) a i b, n = kierunek na zewnątrz."""
    n = V(*n)
    a, b = V(a[0], 0, a[1]) + n * .03, V(b[0], 0, b[1]) + n * .03
    for i in range(count):
        p, q = a + (b - a) * (i + .16) / count, a + (b - a) * (i + .84) / count
        up = V(0, 1, 0)
        g.poly([p + up * y0, q + up * y0, q + up * y1, p + up * y1], "glass_curtain", n, rnd=(i * .37) % 1, uv2=[(0, 0), (1, 0), (1, 1), (0, 1)])
        for u, v in ((p, q),):
            g.bar(u + up * (y0 - .04), v + up * (y0 - .04), .07, D)
            g.bar(u + up * (y1 + .04), v + up * (y1 + .04), .07, D)


def tier(g, x, z0, z1, y, h, windows=True, over=.7, step=2.0, slot="white"):
    """Kondygnacja nadbudówki: ściany, okna dookoła, pokład z okapem i barierką."""
    g.box(-x, x, y, y + h, z0, z1, slot)
    g.box(-x - over, x + over, y + h, y + h + .14, z0 - over, z1 + over, D)
    if windows:
        a, b = y + h * .42, y + h * .78
        k = max(2, round(2 * x / step))
        glazing(g, (-x + .3, z1), (x - .3, z1), a, b, (0, 0, 1), k)
        glazing(g, (-x + .3, z0), (x - .3, z0), a, b, (0, 0, -1), k)
        k = max(1, round((z1 - z0) / step))
        for s in (-1, 1):
            glazing(g, (s * x, z0 + .3), (s * x, z1 - .3), a, b, (s, 0, 0), k)
    q, r = x + over - .08, over - .08
    rail(g, [(-q, y + h + .14, z0 - r), (q, y + h + .14, z0 - r), (q, y + h + .14, z1 + r), (-q, y + h + .14, z1 + r), (-q, y + h + .14, z0 - r)], step=3.2, slot="white")


def boat(g, x, y, z, s):
    """Szalupa na żurawikach."""
    g.ball((x, y, z), (.95, .8, 2.6), "yellow", 2)
    g.ball((x, y + .45, z - .3), (.72, .7, 1.9), "yellow", 2)
    g.box(x - .97, x + .97, y - .06, y + .06, z - 1.9, z + 1.9, "white")
    for q in (-1.7, 1.7):
        F.sweep(g, [V(x - s * 1.6, y - 1.2, z + q), V(x - s * 1.6, y + 1.4, z + q), V(x, y + 1.75, z + q)], .09, "white", 7, .5)
        g.rod((x, y + 1.7, z + q), (x, y + .8, z + q), .025, "black", 4)


def funnel(g, x, y, z, w, h, d):
    for a, b, s in ((0, .55, "paint"), (.55, .72, "white"), (.72, .92, "paint"), (.92, 1, "black")):
        g.box(x - w / 2, x + w / 2, y + h * a, y + h * b, z - d / 2, z + d / 2, s)
    for i in (-1, 0, 1):
        g.rod((x + i * w * .25, y + h, z), (x + i * w * .25, y + h + .9, z - .25), .2, "black", 10)
    for k in range(5):
        g.box(x - w * .4, x + w * .4, y + .5 + k * .28, y + .62 + k * .28, z - d / 2 - .05, z - d / 2, D)


def mast(g, x, y, z, h):
    for s in (-1, 1):
        g.rod((x + s * .6, y, z), (x + s * .12, y + h, z), .09, "white", 7)
        g.rod((x, y, z - .9), (x, y + h * .9, z - .1), .07, "white", 7)
    for t in (.35, .65, .92):
        g.rod((x - 1.5 * (1.2 - t), y + h * t, z), (x + 1.5 * (1.2 - t), y + h * t, z), .05, "white", 6)
    g.bx(x, y + h * .66, z + .4, 2.4, .16, .2, "white")          # radar
    g.rod((x, y + h * .6, z + .1), (x, y + h * .66, z + .4), .09, D, 7)
    F.lathe(g, (x, y + h, z), V(0, 1, 0), [(.12, 0), (.12, .25), (.05, .32), (0, .33)], "red", 10)
    g.rod((x + .5, y + h * .9, z), (x + .5, y + h * 1.5, z), .02, D, 4)


def deckhouse(g, x, z0, z1, y, floors, wing):
    """Nadbudówka z mostkiem na całą szerokość, kominem, szalupami i masztem."""
    h = 2.7
    for i in range(floors):
        q = i * .35
        tier(g, x - q * .5, z0 + q * .4, z1 - q * .6, y + i * (h + .14), h)
    t = y + floors * (h + .14)
    q = floors * .35
    bx, a, b = x - q * .5 + .4, z0 + q * .4 + 1.6, z1 - q * .6 + .5
    g.box(-bx, bx, t, t + .95, a, b, "white")                       # mostek: pas szyb pochylonych do przodu
    g.box(-bx + .15, bx - .15, t + .95, t + 2.05, a + .15, b - .25, "black")
    k = max(5, round(bx * 2 / 1.3))
    for i in range(k):
        u, v = -bx + .1 + (2 * bx - .2) * (i + .06) / k, -bx + .1 + (2 * bx - .2) * (i + .94) / k
        g.poly([V(u, t + .97, b - .06), V(v, t + .97, b - .06), V(v, t + 2.03, b + .22), V(u, t + 2.03, b + .22)], "glass_curtain", V(0, -.2, 1), rnd=.4, uv2=[(0, 0), (1, 0), (1, 1), (0, 1)])
    for i in range(k + 1):
        u = -bx + .1 + (2 * bx - .2) * i / k
        g.bar((u, t + .95, b - .05), (u, t + 2.05, b + .24), .09, "white")
    for s in (-1, 1):
        glazing(g, (s * bx, a + .2), (s * bx, b - .3), t + 1.0, t + 2.0, (s, 0, 0), max(2, round((b - a) / 1.4)))
        g.box(*sorted((s * bx, s * wing)), t - .12, t + .02, b - 2.2, b - .3, D)      # skrzydło mostka
        rail(g, [(s * bx, t, b - .35), (s * wing, t, b - .35), (s * wing, t, b - 2.15), (s * bx, t, b - 2.15)], step=1.8, slot="white")
        g.rod((s * wing, t - .1, b - 1.2), (s * bx, t - 1.6, b - 1.2), .08, "white", 7)
        flood(g, s * bx * .8, t + 2.0, b + .5, (0, -.7, .7))
    g.box(-bx - .3, bx + .3, t + 2.05, t + 2.25, a - .3, b + .5, D)
    mast(g, 0, t + 2.25, (a + b) / 2, 3.6)
    F.lathe(g, (bx * .6, t + 2.25, a + 1), V(0, 1, 0), [(.12, 0), (.12, .6), (.55, .8), (.62, 1.2), (.45, 1.65), (0, 1.8)], "white", 16)
    funnel(g, 0, t, z0 + .1, 2.6, 4.4, 2.4)
    for s in (-1, 1):
        boat(g, s * (x + 1.2), y + 2 * (h + .14) + 1.0, (z0 + z1) / 2 - .4, s)
    for i in range(floors):                                         # schody zewnętrzne zygzakiem na rufie
        y0 = y + i * (h + .14)
        s = 1 if i % 2 else -1
        n = 9
        for j in range(n):
            g.bx(s * (1.4 - 2.8 * (j + .5) / n), y0 + (h + .14) * (j + .7) / n, z0 - 1.05, .34, .05, .75, D)
        for w in (-.38, .38):
            g.bar((s * 1.5, y0 + .1, z0 - 1.05 + w), (-s * 1.5, y0 + h + .12, z0 - 1.05 + w), .08, D)
            g.bar((s * 1.5, y0 + 1.05, z0 - 1.05 + w), (-s * 1.5, y0 + h + 1.05, z0 - 1.05 + w), .045, "white")


def cargo(g, hull, z0, z1, cols, high, seed):
    """Kontenery w stosach (po 5 m, przerwa na przejście), żebra tylko na zewnętrznych."""
    g.crisp = True
    R = np.random.RandomState(seed)
    y = hull.deck + .55
    g.box(-cols * 1.2, cols * 1.2, hull.deck, y, z0, z1 - .4, D)
    rows = int((z1 - z0) / 5.4)
    for i in range(rows):
        a = z0 + i * 5.4 + .15
        top = [min(high, max(1, high - int(R.randint(0, 3)))) for _ in range(cols)]
        for c in range(cols):
            x = (c - (cols - 1) / 2) * 2.34
            for k in range(top[c]):
                s = STACK[R.randint(len(STACK))]
                v = y + k * 2.08
                g.box(x - 1.11, x + 1.11, v + .02, v + 2.05, a + .06, a + 4.88, s)
                for e in (a + .02, a + 4.76):
                    for q in (-1.08, 1.0):
                        g.box(x + q, x + q + .1, v, v + 2.08, e, e + .16, D)
                for q in (-1, 1):
                    if (c == 0 and q < 0) or (c == cols - 1 and q > 0) or (0 <= c + q < cols and top[c + q] <= k):
                        for j in range(9):
                            z = a + .45 + j * .5
                            g.box(*sorted((x + q * 1.11, x + q * 1.15)), v + .16, v + 1.92, z, z + .2, s)
                if k == top[c] - 1:
                    for j in range(5):
                        g.box(x - 1.0, x + 1.0, v + 2.05, v + 2.08, a + .5 + j * .9, a + .85 + j * .9, s)
        for s in (-1, 1):                    # odciągi mocujące
            x = s * (cols * 1.17 + .1)
            g.bar((x, y, a + .1), (x, y + 2.0, a + 4.6), .05, L)
            g.bar((x, y, a + 4.7), (x, y + 2.0, a + .2), .05, L)
    g.crisp = False


def bow_gear(g, hull):
    """Dziób: windy kotwiczne, polery, maszt, kotwice w kluzach."""
    y = hull.deck + hull.fore
    z = hull.L * .5 - 6.5
    for s in (-1, 1):
        g.bx(s * 1.6, y, z, 1.3, .5, 1.5, "copper")
        g.rod((s * 1.1, y + .85, z), (s * 2.3, y + .85, z), .42, D, 16)
        for q in (1.05, 2.3):
            g.rod((s * q, y + .85, z), (s * (q + .1), y + .85, z), .6, "copper", 16)
        g.rod((s * 1.6, y + .9, z + .4), (s * 1.3, y + .25, z + 3.0), .09, "black", 7)
        for q in (-2.4, -3.0):
            F.lathe(g, (s * 3.6, y, z + q), V(0, 1, 0), [(.22, 0), (.18, .5), (.28, .55), (.28, .65), (0, .7)], D, 12)
        t = .955
        yy = y - 2.0
        x = hull.half(t, yy)
        zz = hull.z(t, yy)
        g.bar((s * (x + .1), yy + .5, zz), (s * (x + .12), yy - .7, zz), .18, D)                 # kotwica
        g.bar((s * (x + .15), yy - .7, zz - .55), (s * (x + .15), yy - .7, zz + .55), .22, D)
    g.rod((0, y, z + 2.2), (0, y + 6.5, z + 2.2), .14, "white", 9, .06)
    g.box(-.5, .5, y + 5.2, y + 5.26, z + 1.9, z + 2.5, "white")
    F.lathe(g, (0, y + 5.26, z + 2.4), V(0, 1, 0), [(.12, 0), (.12, .22), (0, .3)], "lamp", 8)


def names(g, hull, y=2.9):
    for s in (-1, 1):
        g.quad((s * (hull.b + .02), y, 2.0), 17.6, 2.2, "sign_ind", .3, (s, 0, 0))


def crane(g, x, y, z, turn):
    """Pokładowy dźwig masowca."""
    F.lathe(g, (x, y, z), V(0, 1, 0), [(1.0, 0), (1.0, 5.0), (1.35, 5.3), (1.35, 5.7), (0, 5.7)], "yellow", 18)
    d = V(math.sin(turn), 0, math.cos(turn))
    s = V(d[2], 0, -d[0])
    c = V(x, y + 5.7, z)
    g.hexa([[[c + s * i * 1.0 + V(0, j * 2.6, 0) + d * k for k in (-1.3, 1.1)] for j in (0, 1)] for i in (-1, 1)], "yellow")
    g.quad(c + d * 1.12 + V(0, 1.7, 0) + s * .3, 1.0, .9, "black", n=d)
    tip = c + d * 13.5 + V(0, 4.2, 0)
    for q in (-.7, .7):
        g.rod(c + s * q + d * 1.0 + V(0, .4, 0), tip + s * q * .3, .14, "yellow", 8, .09)
    for i in range(9):
        a, b = [c + d * (1.0 + 12.5 * t) + V(0, .4 + 3.8 * t, 0) for t in ((i + .1) / 9, (i + 1) / 9)]
        w = .7 * (1 - .7 * i / 9)
        g.bar(a - s * w, b + s * w, .07, "yellow")
    g.rod(c + V(0, 2.6, 0), tip, .03, "black", 4)
    g.rod(tip, tip - V(0, 4.0, 0), .03, "black", 4)
    g.bx(*(tip - V(0, 4.5, 0)), .4, .5, .3, "red")


def kontenerowiec(name, mid):
    g = Decor(name)
    h = Hull(g, 74, 7.6, 4.6)
    if mid:
        deckhouse(g, 5.6, -8, 1, 4.6, 3, 7.4)
        cargo(g, h, -34, -11, 6, 3, 4)
        cargo(g, h, 4.5, 24, 6, 3, 9)
    else:
        deckhouse(g, 5.8, -33.5, -24, 4.6, 3, 7.4)
        cargo(g, h, -21, 24.5, 6, 3, 2)
    bow_gear(g, h)
    names(g, h)
    return g


def masowiec(name):
    g = Decor(name)
    h = Hull(g, 74, 7.4, 4.4, slot="paint")
    deckhouse(g, 5.6, -33.5, -24.5, 4.4, 3, 7.2)
    for i in range(4):
        z = -19 + i * 11.4
        g.box(-4.6, 4.6, 4.4, 5.5, z - 3.6, z + 3.6, "paint")
        g.box(-4.9, 4.9, 5.5, 5.85, z - 3.9, z + 3.9, "copper")
        for q in np.arange(-3.2, 3.3, 1.28):
            g.box(-4.8, 4.8, 5.85, 5.97, z + q - .09, z + q + .09, "copper")
        for s in (-1, 1):
            for q in (-3, 0, 3):
                g.box(*sorted((s * 4.6, s * 4.78)), 4.4, 5.5, z + q - .08, z + q + .08, "paint")
        if i < 3:
            crane(g, 0, 4.4, z + 5.7, .25 - math.pi * (i % 2) * .97)
    bow_gear(g, h)
    names(g, h, 2.7)
    return g


def holownik(name):
    g = Decor(name)
    h = Hull(g, 15.5, 2.75, 1.55, fore=.75, wall=.55, draft=1.4, n=26, rake=.5, blunt=.34)
    for i in range(20):          # opony wzdłuż burt i na dziobie
        t = .06 + .05 * i
        if t > .99:
            break
        y = h.top(t) - .45
        for s in (-1, 1):
            g.ring((s * (h.half(t, y) + .1), y, h.z(t, y)), .27, .12, "rubber", 14, "x")
            g.rod((s * (h.half(t, y) + .06), y + .25, h.z(t, y)), (s * h.half(t, y + .9), y + .95, h.z(t, y)), .02, "black", 4)
    F.sweep(g, [V(s * (h.half(t, 1.9) + .12), 2.0, h.z(t, 1.9) + .12) for s, t in [(-1, .8), (-1, .92), (-1, .985), (1, .985), (1, .92), (1, .8)]], .2, "rubber", 10, .3)
    tier(g, 1.75, -2.6, 3.0, 1.55, 2.2, over=.25, step=1.3)
    g.box(-1.35, 1.35, 3.9, 4.6, -.4, 2.5, "white")
    g.box(-1.25, 1.25, 4.6, 5.6, -.3, 2.4, "black")
    glazing(g, (-1.3, 2.47), (1.3, 2.47), 4.65, 5.55, (0, 0, 1), 3)
    glazing(g, (-1.3, -.38), (1.3, -.38), 4.65, 5.55, (0, 0, -1), 3)
    for s in (-1, 1):
        glazing(g, (s * 1.32, -.3), (s * 1.32, 2.4), 4.65, 5.55, (s, 0, 0), 3)
    g.box(-1.6, 1.6, 5.6, 5.76, -.7, 2.9, "red")
    mast(g, 0, 5.76, .4, 3.2)
    for s in (-1, 1):
        funnel(g, s * 1.1, 3.9, -1.7, .7, 1.9, .9)
        flood(g, s * 1.1, 5.9, 2.7, (0, -.4, .9))
        F.lathe(g, (s * 1.95, 2.9, -.4), V(s, 0, 0), [(.36, -.05), (.42, 0), (.36, .08), (.26, 0), (.36, -.05)], "red", 18)   # koło ratunkowe
    g.bx(0, 1.55, -4.4, 1.5, .4, 1.3, D)                       # wciągarka i hak holowniczy
    g.rod((-.6, 2.2, -4.4), (.6, 2.2, -4.4), .42, "black", 16)
    for q in (-.68, .68):
        g.rod((q - .04, 2.2, -4.4), (q + .04, 2.2, -4.4), .62, "yellow", 18)
    F.sweep(g, [V(-1.9, 1.55, -5.6), V(-1.9, 2.75, -5.6), V(1.9, 2.75, -5.6), V(1.9, 1.55, -5.6)], .11, "yellow", 9, .4)
    for s in (-1, 1):
        for z in (-6.6, 5.2):
            F.lathe(g, (s * 1.3, 1.55 + (.75 if z > 0 else 0), z), V(0, 1, 0), [(.14, 0), (.12, .4), (.2, .45), (.2, .52), (0, .55)], D, 12)
    g.quad((0, 2.55, 3.04), 2.4, .3, "sign_ind", .3)
    return g


def boja(name, c):
    g = Decor(name)
    F.lathe(g, (0, -.9, 0), V(0, 1, 0), [(0, 0), (.9, .05), (1.15, .4), (1.2, .9), (1.2, 1.35), (1.05, 1.6), (.3, 1.7), (0, 1.7)], c, 24)
    F.lathe(g, (0, .16, 0), V(0, 1, 0), [(1.2, 0), (1.3, .03), (1.3, .15), (1.2, .18)], "rubber", 24)
    for i in range(4):
        a = math.tau * (i + .5) / 4
        d = V(math.cos(a), 0, math.sin(a))
        g.rod(d * .85 + V(0, .75, 0), d * .28 + V(0, 3.2, 0), .045, c, 7)
        F.lathe(g, d * .95 + V(0, .72, 0), V(0, 1, 0), [(.05, 0), (.05, .12), (.12, .16), (0, .2)], D, 8)
        e = V(math.cos(a + math.pi / 2), 0, math.sin(a + math.pi / 2))
        for y, r in ((1.6, .66), (2.4, .47)):
            g.rod(d * r + V(0, y, 0), e * r + V(0, y, 0), .03, c, 6)
            g.rod(d * r + V(0, y, 0), e * (r - .19) + V(0, y + .8, 0), .02, c, 5)
    g.cyl(0, 0, 3.2, 3.26, .36, D)
    F.lathe(g, (0, 3.26, 0), V(0, 1, 0), [(.14, 0), (.14, .08), (.11, .1), (.11, .3), (.05, .38), (0, .39)], "lamp", 12)
    for q in (0, math.pi / 2):             # reflektor radarowy
        s = V(math.cos(q), 0, math.sin(q)) * .3
        g.poly([-s + V(0, 1.75, 0), s + V(0, 1.75, 0), s + V(0, 2.35, 0), -s + V(0, 2.35, 0)], L, V(s[2], 0, -s[0]))
        g.poly([-s + V(0, 1.75, 0), s + V(0, 1.75, 0), s + V(0, 2.35, 0), -s + V(0, 2.35, 0)], L, V(-s[2], 0, s[0]))
    return g


MODELS = [("statek_a", lambda n: kontenerowiec(n, 0), "flat"), ("statek_b", masowiec, "flat"), ("statek_c", lambda n: kontenerowiec(n, 1), "flat"),
          ("holownik", holownik, "flat"), ("boja_a", lambda n: boja(n, "red"), "flat"), ("boja_b", lambda n: boja(n, "copper"), "flat")]
