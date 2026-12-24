"""Nad rzeką: kamienne mosty z łukiem, rampa do skoku, pomost, łódki, trzciny, lilie wodne i kaczki.

Most: x = w poprzek rzeki, z = wzdłuż; jezdnię (kafel ulica_pas) kładzie gra na garbie hump(). Liczby takie same jak
HUMP, ARCH i DECK w scripts/levels/city_river.gd. Rampa: najazd od +X (x = L, ziemia) do krawędzi x = 0, wysokość H.
"""
import math

import numpy as np

import fittings as F
from kit import Decor, V, unit
from port import beam

HUMP, ARCH, WIDE = 1.55, 8.2, 7.5


def hump(u, half):
    return HUMP * .5 * (1 + math.cos(math.pi * max(-1, min(1, u / half))))


def arch(u, half):
    """Podniebienie łuku nad wodą."""
    return -1.5 + (hump(0, half) - .72 + 1.5) * math.sqrt(max(0, 1 - (u / ARCH) ** 2))


def most(n, length):
    g = Decor(n)
    half = length / 2
    N = 44
    us = [half * (-1 + 2 * i / N) for i in range(N + 1)]
    for sd in (-1, 1):
        z = sd * WIDE
        out = V(0, 0, sd)
        # Ściana czołowa: kamienne lico od łuku (albo dna) po gzyms, z normalną na zewnątrz i od strony chodnika.
        xs = sorted(set(us + [-ARCH, ARCH] + [ARCH * math.sin(a) for a in np.linspace(-math.pi / 2, math.pi / 2, 33)]))
        for a, b in zip(xs, xs[1:]):
            m = (a + b) / 2
            lo = (lambda u: arch(u, half) + .02) if abs(m) < ARCH else (lambda u: -2.5)
            g.poly([V(a, lo(a), z), V(b, lo(b), z), V(b, hump(b, half) - .02, z), V(a, hump(a, half) - .02, z)], "stone", out)
        # Klińce: ukośnie cięte kamienie wzdłuż łuku, zwornik większy.
        K = 23
        for i in range(K):
            t0, t1 = [math.pi * (1 - (i + k) / K) for k in (.03, .97)]
            key = i == K // 2
            r = .62 if key else .46 if i % 2 else .40
            P = lambda t, e: V(math.cos(t) * (ARCH + e), -1.5 + math.sin(t) * (arch(0, half) + 1.5 + e), 0)
            c = [[[P(t, e) + V(0, 0, z + sd * d) for d in ((-.05, .17 if key else .11) if sd > 0 else (.17 if key else .11, -.05))]
                  for e in (0, r)] for t in (t0, t1)]
            g.hexa(c, "stone", bevel=.03)
        # Gzyms i cokół balustrady idą za garbem.
        for a, b in zip(us, us[1:]):
            ya, yb = hump(a, half), hump(b, half)
            beam(g, (a, ya + .02, z + sd * .07), (b, yb + .02, z + sd * .07), .52, .16, "trim", .03)
            beam(g, (a, ya + .98, z), (b, yb + .98, z), .34, .13, "trim", .035)
        # Tralki: toczone słupki między filarkami.
        posts = [-half + .3, -ARCH - .55, 0, ARCH + .55, half - .3]
        u = -half + .3
        while u < half - .2:
            if all(abs(u - p) > .42 for p in posts):
                y = hump(u, half) + .10
                F.lathe(g, V(u, y, z), V(0, 1, 0), [(.10, 0), (.10, .07), (.055, .10), (.06, .18), (.105, .33), (.085, .46), (.05, .60), (.055, .70), (.095, .74), (.095, .82)], "trim", 6)
            u += .34
        for p in posts:
            y, big = hump(p, half), .36 if p == 0 else .44
            g.bx(p, y - .05, z, big * 1.25, .22, big * 1.25, "trim")
            g.bx(p, y + .15, z, big, 1.0, big, "stone")
            g.bx(p, y + 1.13, z, big * 1.35, .11, big * 1.35, "trim")
            if p not in (0,):
                g.ball((p, y + 1.42, z), .19, "trim", 2)
                g.cyl(p, z, y + 1.22, y + 1.30, .10, "trim")
        # Pilastry po bokach łuku i żelazne kółka do cumowania.
        for p in (-ARCH - .55, ARCH + .55):
            g.box(p - .42, p + .42, -2.5, hump(p, half) - .05, min(z, z + sd * .26), max(z, z + sd * .26), "stone")
            g.ring((p, -.1, z + sd * .34), .13, .022, "metal_dark", 14, "z")
        # Mech i pnącza przy wodzie.
        for i in range(10):
            p = g.rng.choice([-1, 1]) * g.rng.uniform(ARCH - .4, half - .8)
            g.card(V(p, g.rng.uniform(-.55, .15), z + sd * .16), V(0, -1, 0), out, g.rng.uniform(.5, .9), "wierzba", .62)
    # Sklepienie od spodu.
    A = np.linspace(math.pi, 0, 25)
    for a, b in zip(A, A[1:]):
        p, q = [V(math.cos(t) * ARCH, -1.5 + math.sin(t) * (arch(0, half) + 1.5), 0) for t in (a, b)]
        g.poly([p + V(0, 0, -WIDE), p + V(0, 0, WIDE), q + V(0, 0, WIDE), q + V(0, 0, -WIDE)], "stone", -(p + q) / 2 + V(0, -1, 0))
    for sx in (-1, 1):      # przyczółki pod wodą
        g.poly([V(sx * ARCH, -2.5, -WIDE), V(sx * ARCH, -2.5, WIDE), V(sx * ARCH, -1.5, WIDE), V(sx * ARCH, -1.5, -WIDE)], "stone", V(-sx, 0, 0))
    # Chodniki z płyt po obu stronach jezdni.
    for sd in (-1, 1):
        z0, z1 = 4.5, WIDE - .17
        P = 24
        for i in range(P):
            a, b = [half * (-1 + 2 * (i + k) / P) for k in (.012, .988)]
            for k in range(2):
                w0, w1 = [z0 + (z1 - z0) * (k + q) / 2 for q in (.012, .988)]
                h = .034 + g.rng.uniform(-.004, .006)
                c = [[[V(x, hump(x, half) + y, sd * w) for w in ((w0, w1) if sd > 0 else (w1, w0))] for y in (-.05, h)] for x in (a, b)]
                g.hexa(c, "trim" if (i + k) % 3 else "concrete", bevel=.012)
    return g


def rampa(n, L=8.2):
    """Skocznia z bali i desek: kratownice, opony na bokach, girlanda, tablica z żarówkami."""
    g = Decor(n)
    H, W = L * .295, 1.95
    y = lambda x: H * (1 - x / L)
    r = g.rng
    k = int(L / .235)
    for i in range(k):          # deski w poprzek, każda trochę inna
        x0, x1 = L * i / k + .008, L * (i + 1) / k - .008
        z0, z1 = -W - r.uniform(0, .10), W + r.uniform(0, .10)
        d = r.uniform(0, .008)
        g.hexa([[[V(x, y(x) - .055 + q * .06 + d, z) for z in (z0, z1)] for q in (0, 1)] for x in (x0, x1)], r.choice(["wood", "wood", "log", "wood_dark"]), rnd=r.random())
    for z in (-1.45, 0, 1.45):  # legary
        beam(g, (0, y(0) - .15, z), (L, y(L) - .12, z), .13, .19, "wood_dark", .02)
    bays = [.12, L * .25, L * .5, L * .74]
    for i, x in enumerate(bays):
        t = y(x) - .22
        for z in (-1.6, 1.6):
            g.rod((x, -1.9 if i < 2 else -.6, z * 1.08), (x, t, z), .085, "log", 10)
        g.rod((x, t - .02, -1.75), (x, t - .02, 1.75), .075, "log", 10)
        if t > .8:              # krzyżulce
            for s in (-1, 1):
                beam(g, (x + .07 * s, .05, -1.6 * s), (x + .07 * s, t - .1, 1.6 * s), .05, .12, "wood", .012)
        if i:
            q = bays[i - 1]
            for z in (-1.68, 1.68):
                beam(g, (q, y(q) - .3, z), (x, .0, z), .05, .11, "wood", .012)
    for s in (-1, 1):           # niskie burty w paski i odblaski
        m = 11
        for i in range(m):
            a, b = L * i / m, L * (i + 1) / m
            beam(g, (a, y(a) + .11, s * (W + .1)), (b, y(b) + .11, s * (W + .1)), .07, .17, "red" if i % 2 else "white", .012)
    for i in range(5):          # opony jako odboje na krawędzi
        g.ring((-.10, H - .36, -1.5 + i * .75), .21, .085, "rubber", 18, "x", m=8)
    # Maszty z girlandą chorągiewek nad krawędzią skoku.
    for s in (-1, 1):
        g.rod((.15, H - .3, s * (W + .28)), (.15, H + 2.35, s * (W + .34)), .05, "white", 10)
        g.ball((.15, H + 2.42, s * (W + .34)), .085, "red", 1)
    P = [V(.15, H + 2.25 - .55 * (1 - (2 * t - 1) ** 2), (W + .34) * (2 * t - 1)) for t in np.linspace(0, 1, 13)]
    for i, (a, b) in enumerate(zip(P, P[1:])):
        g.rod(a, b, .009, "black", 4)
        c = (a + b) / 2
        for h in (1, -1):
            g.poly([a * .85 + b * .15, a * .15 + b * .85, c + V(0, -.27, 0)], ["red", "yellow", "blue", "white"][i % 4], V(h, 0, 0))
    return g


def tablica(n):
    """Drewniana tablica przy najeździe (napis dokłada gra na z = +0.075), strzałka z żarówkami nad nią."""
    g = Decor(n)
    for s in (-1, 1):
        g.rod((s * 1.2, 0, 0), (s * 1.2, 2.75, 0), .07, "log", 10)
        g.rod((s * 1.2, 0, -.75), (s * 1.2, 1.6, -.03), .05, "log", 8)
    for i in range(5):
        d = g.rng.uniform(-.05, .05)
        g.box(-1.42 + d, 1.42 + d, 1.18 + i * .25, 1.415 + i * .25, .02, .075, "yellow" if i != 9 else "wood")
    for a, b in (((-1.5, 1.14), (1.5, 1.14)), ((-1.5, 2.46), (1.5, 2.46))):
        beam(g, (*a, .05), (*b, .05), .11, .07, "wood_dark", .015)
    A = [(-.95, 2.72), (.45, 2.72), (.45, 2.55), (1.05, 2.92), (.45, 3.29), (.45, 3.12), (-.95, 3.12)]
    for q, s in ((.09, 1), (.0, -1)):
        g.poly([V(x, v, q) for x, v in A], "red", V(0, 0, s))
    for (x0, v0), (x1, v1) in zip(A, A[1:] + A[:1]):
        beam(g, (x0, v0, .045), (x1, v1, .045), .12, .05, "white", .01)
        k = max(1, round(math.hypot(x1 - x0, v1 - v0) / .22))
        for i in range(k):
            t = i / k
            g.ball((x0 + (x1 - x0) * t, v0 + (v1 - v0) * t, .125), .038, "lamp", 0)
    return g


def pomost(n):
    """Pomost: od brzegu (z = 0) nad wodę (z = 5.2); y = 0 to wysokość desek nad ziemią przy brzegu."""
    g = Decor(n)
    r = g.rng
    for i in range(24):
        z = -.4 + i * .235
        w = .95 + r.uniform(-.05, .07)
        g.box(-w, w, .02, .075, z + .008, z + .222, r.choice(["wood", "wood", "log"]), rnd=r.random())
    for s in (-1, 1):
        beam(g, (s * .72, -.06, -.4), (s * .72, -.06, 5.2), .10, .15, "wood_dark", .015)
        for z in (.4, 2.7, 5.0):
            top = .55 if z > 2 else .12
            g.rod((s * .98, -2.6, z), (s * .98, top, z), .085, "log", 10)
            if z > 2:
                g.ring((s * .98, .34, z), .10, .02, "cloth", 14, "y")
    g.path([V(.98, .4, 2.7), V(.98, .2, 3.5), V(.98, .17, 4.2), V(.98, .4, 5.0)], .017, "cloth", 6)
    g.bx(-.45, .075, 4.4, .34, .3, .34, "wood")
    g.cyl(-.45, 4.4, .375, .40, .16, "metal_light")
    g.ring((.6, .10, 1.0), .24, .045, "red", 20, "y")
    return g


def lodka(n, col):
    """Łódka wiosłowa, dziób +Z, linia wody y = 0."""
    g = Decor(n)
    T = np.linspace(0, 1, 15)
    def rib(t):
        w = .64 * (1 - max(0, (t - .45) / .55) ** 2.2) * (.80 + .20 * min(1, t / .25))
        z = -1.55 + 3.2 * t
        lift = .16 * max(0, (t - .5) / .5) ** 2
        return [V(-w, .36 + lift, z), V(-w * .86, .12 + lift * .8, z), V(-w * .45, -.13 + lift * .8, z), V(0, -.17 + lift * .9, z),
                V(w * .45, -.13 + lift * .8, z), V(w * .86, .12 + lift * .8, z), V(w, .36 + lift, z)]
    R = [rib(t) for t in T]
    for a, b in zip(R, R[1:]):
        for i in range(6):
            q = [a[i], b[i], b[i + 1], a[i + 1]]
            c = sum(q) / 4
            nrm = unit(V(c[0], min(c[1] - .25, -.02), 0))
            g.poly(q, col if i in (0, 5) else "white", nrm)
            g.poly([p * V(.93, 1, .97) + V(0, .035, 0) for p in q], "wood", -nrm)
        for i in (0, 6):
            g.rod(a[i], b[i], .035, "wood_dark", 8)
    a = R[0]
    g.poly(a, col, V(0, 0, -1))
    g.poly([p + V(0, 0, .04) for p in a], "wood", V(0, 0, 1))
    g.rod(a[0], a[-1], .035, "wood_dark", 8)
    for z in (-.95, .1, .95):   # ławki
        g.box(-.55, .55, .20, .235, z - .13, z + .13, "wood")
    for s in (-1, 1):           # wiosła
        a, b = V(s * .25, .27, -.75), V(s * .50, .40, 1.25)
        g.rod(a, b, .02, "wood", 8)
        g.hexa([[[b + V(x, y, z) for z in (0, .42)] for y in (-.01, .01)] for x in (-.07, .07)], "wood", bevel=.006)
    return g


def trzcina(n, k, h):
    """Trzciny i pałki wodne."""
    g = Decor(n)
    g.crisp = True
    r = g.rng
    for _ in range(k):
        a, d = r.random() * math.tau, r.random() ** .6 * .5
        x, z = math.cos(a) * d, math.sin(a) * d * .7
        q = h * r.uniform(.65, 1.1)
        g.tuft(x, z, q, 4, .10, "grass", .017)
        if r.random() < .5:
            t = V(x + r.uniform(-.1, .1), q * 1.08, z + r.uniform(-.1, .1))
            g.rod((x, 0, z), t, .008, "grass", 4)
            g.rod(t - V(0, .23, 0), t - V(0, .03, 0), .028, "door_wood", 7)
    return g


def lilie(n, k):
    """Liście lilii z wycięciem i kwiaty, y = 0 to tafla."""
    g = Decor(n)
    r = g.rng
    for i in range(k):
        a, d = r.random() * math.tau, r.random() ** .5 * 1.05
        c, R, s = V(math.cos(a) * d, .012 + .004 * i, math.sin(a) * d), r.uniform(.16, .30), r.random() * math.tau
        m = 13
        ring = [c + V(math.cos(s + .28 + (math.tau - .56) * j / m) * R, .006 * (j % 2), math.sin(s + .28 + (math.tau - .56) * j / m) * R) for j in range(m + 1)]
        for p, q in zip(ring, ring[1:]):
            g.poly([c, p, q], "grass", V(0, 1, 0), rnd=.25 + .3 * r.random(), uv2=[(.35, 0), (.6, 0), (.6, 0)])
        if i % 4 == 0:
            for t, rr in ((.0, .13), (.5, .09)):
                g.bloom(c + V(0, .05 + t * .06, 0), V(0, 1, 0), rr, .4 + .2 * (i % 3), 8)
    return g


def kaczka(n, drake):
    """Kaczka na wodzie, dziób +Z."""
    g = Decor(n)
    body, head = ("metal_light", "copper") if drake else ("door_wood", "wood")
    g.ball((0, .07, 0), (.13, .105, .22), body, 2)
    g.ball((0, .07, .10), (.11, .10, .12), "door_wood" if drake else body, 2)
    for s in (-1, 1):
        g.ball((s * .095, .10, -.03), (.045, .07, .15), "zinc" if drake else "wood_dark", 1)
    g.rod((0, .15, -.17), (0, .20, -.29), .05, "white" if drake else body, 8, .012)
    g.rod((0, .12, .15), (0, .27, .19), .05, head, 9, .042)
    g.ball((0, .30, .20), (.062, .06, .07), head, 2)
    if drake:
        g.ring((0, .20, .175), .044, .010, "white", 12, "y")
    g.hexa([[[V(x * (1 - .3 * q), .285 + y * .02, .255 + q * .075) for q in (0, 1)] for y in (0, 1)] for x in (-.026, .026)], "yellow", bevel=.005)
    for s in (-1, 1):
        g.ball((s * .05, .32, .225), .011, "black", 0)
    return g


MODELS = [
    ("most_27", lambda n: most(n, 27.0), "flat"), ("most_36", lambda n: most(n, 36.0), "flat"),
    ("rampa_skok", rampa, "flat"), ("rampa_tablica", tablica, "flat"), ("pomost", pomost, "flat"),
    ("lodka_a", lambda n: lodka(n, "red"), "flat"), ("lodka_b", lambda n: lodka(n, "blue"), "flat"),
    ("trzcina_a", lambda n: trzcina(n, 9, 1.05), "grass"), ("trzcina_b", lambda n: trzcina(n, 14, 1.4), "grass"),
    ("lilie_a", lambda n: lilie(n, 11), "flat"), ("lilie_b", lambda n: lilie(n, 6), "flat"),
    ("kaczka_a", lambda n: kaczka(n, True), "flat"), ("kaczka_b", lambda n: kaczka(n, False), "flat"),
]
