"""Place przemysłowe, port, billboardy."""
import math

import numpy as np
from kit import Decor, V, unit


def kontener(n, typ):
    """2,3 x 2,1 x 4,95 m (długość wzdłuż Z), kolor z palety gry."""
    g = Decor(n)
    w, h, d = 1.13, 2.08, 2.46
    s = "paint"
    for x in (-1, 1):
        for z in (-1, 1):
            g.bx(x * (w - .05), .0, z * (d - .05), .13, h, .13, s)
            for y in (0, h - .13):
                g.bx(x * (w - .05), y, z * (d - .05), .16, .13, .18, "metal_dark")
        g.box(*sorted((x * w, x * (w - .1))), .02, .16, -d, d, s)
        g.box(*sorted((x * w, x * (w - .1))), h - .12, h, -d, d, s)
        k = 16            # przetłoczenia ścian
        for i in range(k):
            a, b = -d + .11 + (2 * d - .22) * i / k, -d + .11 + (2 * d - .22) * (i + 1) / k
            m, u = (a + b) / 2, x * (w - .015)
            v = x * (w - .06)
            c = (b - a) * .14
            for p, q in (((a, v), (a + c, u)), ((a + c, u), (m - c / 2, u)), ((m - c / 2, u), (m + c / 2, v)), ((m + c / 2, v), (b, v))):
                nn = V(q[0] - p[0], 0, 0) * x + V(0, 0, -(q[1] - p[1])) * 1.0
                g.poly([V(p[1], .16, p[0]), V(q[1], .16, q[0]), V(q[1], h - .12, q[0]), V(p[1], h - .12, p[0])], s, V(x, 0, 0) + nn * .01)
    g.box(-w + .04, w - .04, h - .06, h - .02, -d + .05, d - .05, s)
    g.box(-w + .05, w - .05, .06, .1, -d + .05, d - .05, "metal_dark")
    g.box(-w + .1, w - .1, .1, h - .05, -d + .04, -d + .07, s)
    for i in range(7):
        g.box(-w + .2 + i * .3, -w + .32 + i * .3, .16, h - .12, -d + .015, -d + .04, s)
    for x in (-1, 1):     # drzwi z ryglami
        a, b = sorted((x * .02, x * (w - .12)))
        g.box(a, b, .15, h - .13, d - .07, d - .03, s)
        for q in (.3, .75):
            g.rod((x * q, .1, d - .005), (x * q, h - .08, d - .005), .02, "metal_light", 5)
            g.bx(x * q, .85, d + .0, .05, .06, .05, "metal_light")
            g.bar((x * q, .88, d + .015), (x * (q - .25), .88, d + .015), .03, "metal_light")
        g.bx(x * .53, 1.35, d - .025, .42, .4, .01, "white")
    if typ:
        for x in (-1, 1):
            g.quad((x * (w + .002), 1.15, 0), 3.4, .425, "sign_ind", .3, (x, 0, 0))
    return g


def paleta(g, y=0.0, x=0.0, z=0.0):
    for i in range(5):
        g.bx(x - .54 + i * .27, y + .122, z, .14, .022, 1.0, "wood")
    for a in (-.43, 0, .43):
        g.bx(x, y + .1, z + a, 1.2, .022, .1, "wood")
        for b in (-.53, 0, .53):
            g.bx(x + b, y + .022, z + a, .13, .078, .1, "wood")
        g.bx(x, y, z + a, 1.2, .022, .1, "wood")


def palety(n, typ):
    g = Decor(n)
    if typ == 0:
        for i in range(6):
            paleta(g, i * .145, g.rng.uniform(-.04, .04), g.rng.uniform(-.04, .04))
    elif typ == 1:   # kartony w folii
        paleta(g)
        for i in range(3):
            for x in (-.29, .29):
                for z in (-.24, .24):
                    g.bx(x, .145 + i * .33, z, .565, .32, .465, "cardboard", g.rng.random())
                    g.bx(x, .145 + i * .33 + .318, z, .565, .006, .06, "yellow")
        g.box(-.59, .59, .3, .36, -.49, .49, "white")
        g.box(-.59, .59, .85, .9, -.49, .49, "white")
    else:            # worki z cementem
        paleta(g)
        for k in range(5):
            for i in range(3):
                x, z = (-.38 + i * .38, 0) if k % 2 else (0, -.32 + i * .32)
                r = (.2, .075, .46) if k % 2 else (.55, .075, .17)
                g.ball((x, .145 + .065 + k * .125, z), r, "concrete", 1)
    return g


def beczki(n, typ):
    g = Decor(n)

    def drum(x, z, s, y=0.0):
        g.cyl(x, z, y, y + .88, .29, s, 14, cap=False)
        for h in (0, .29, .58, .85):
            g.cyl(x, z, y + h, y + h + .035, .305, s, 14)
        g.cyl(x, z, y + .84, y + .85, .28, s, 14)
        g.cyl(x + .15, z, y + .85, y + .9, .035, "metal_dark", 7)
    if typ == 0:
        drum(0, 0, "blue")
    elif typ == 1:
        drum(0, 0, "rust")
        g.quad((0, .5, .306), .26, .26, "icon", 7.5 / 8)
    else:            # beczka z ogniem - przecięta, z drewnem
        g.cyl(0, 0, 0, .85, .29, "rust", 14, cap=False)
        g.cyl(0, 0, 0, .03, .29, "rust", 14)
        g.cyl(0, 0, .865, .3, .28, "black", 14, cap=False)
        for i in range(24):       # brzeg
            a, b = math.tau * i / 24, math.tau * (i + 1) / 24
            g.poly([V(math.cos(q) * r, .865, math.sin(q) * r) for q, r in ((a, .279), (b, .279), (b, .305), (a, .305))], "rust", V(0, 1, 0))
        for h in (0, .29, .58, .83):
            g.cyl(0, 0, h, h + .035, .305, "rust", 14, cap=False)
        g.poly([V(math.cos(a) * .28, .66, math.sin(a) * .28) for a in [i * math.tau / 12 for i in range(12)]], "lamp", V(0, 1, 0))
        for a in (.3, 2.1, 4.0):
            g.bar((math.cos(a) * .1, .5, math.sin(a) * .1), (math.cos(a) * .3, 1.12, math.sin(a) * .3), .06, "bark")
    return g


def ibc(n):
    """Zbiornik IBC 1000 l w klatce."""
    g = Decor(n)
    paleta(g)
    g.box(-.54, .54, .17, 1.1, -.45, .45, "white")
    g.cyl(0, 0, 1.1, 1.17, .12, "red", 10)
    for h in (.3, .55, .8, 1.05):
        for s in (-1, 1):
            g.bar((-.58, h, s * .49), (.58, h, s * .49), .022, "metal_light")
            g.bar((s * .58, h, -.49), (s * .58, h, .49), .022, "metal_light")
    for i in range(6):
        for s in (-1, 1):
            g.bar((-.58 + i * .232, .15, s * .49), (-.58 + i * .232, 1.12, s * .49), .022, "metal_light")
    for i in range(1, 5):
        for s in (-1, 1):
            g.bar((s * .58, .15, -.49 + i * .196), (s * .58, 1.12, -.49 + i * .196), .022, "metal_light")
    g.bx(0, .6, .505, .4, .3, .01, "metal_light")
    g.cyl(0, .22, .45, .56, .05, "red", 8, axis="z")
    return g


def zbiornik(n):
    """Leżący zbiornik na podporach (długość wzdłuż Z)."""
    g = Decor(n)
    r, y = .85, 1.25
    g.cyl(0, y, -1.45, 1.45, r, "white", 18, axis="z", cap=False)
    for s in (-1, 1):
        for k in range(3):
            a, b = math.pi / 2 * k / 3, math.pi / 2 * (k + 1) / 3
            g.cyl(0, y, s * (1.45 + math.sin(a) * .4), s * (1.45 + math.sin(b) * .4), r * math.cos(a), "white", 18, axis="z", r1=max(r * math.cos(b), 1e-5), cap=False)
        g.cyl(0, y, s * 1.0 - .04, s * 1.0 + .04, r + .02, "red", 18, axis="z")
        g.bx(0, 0, s * .95, 1.3, .85, .25, "concrete")
    g.cyl(0, 0, y + r - .02, y + r + .15, .25, "metal_dark", 12)
    for x in (-.18, .18):
        g.bar((x, 0, 1.9), (x, 2.2, 1.6), .035, "metal_light")
    for i in range(7):
        g.bar((-.18, .3 + i * .28, 1.9 - (.3 + i * .28) * .136), (.18, .3 + i * .28, 1.9 - (.3 + i * .28) * .136), .025, "metal_light")
    g.path([(.4, y - .6, -1.7), (.4, .15, -1.75), (.9, .15, -1.75)], .05, "yellow")
    for s in (-1, 1):
        g.quad((s * (r + .012), y, 0), .7, .7, "icon", 7.5 / 8, (s, 0, 0))
    return g


def silos_zbiornik(n):
    """Stojący duży zbiornik z drabinką."""
    g = Decor(n)
    g.cyl(0, 0, 0, .2, 2.05, "concrete", 22)
    g.cyl(0, 0, .2, 4.2, 1.85, "metal_light", 22, cap=False)
    g.cyl(0, 0, 4.2, 4.75, 1.9, "metal_light", 22, r1=.3)
    for h in (.2, 1.5, 2.85, 4.12):
        g.cyl(0, 0, h, h + .08, 1.89, "zinc", 22)
    g.cyl(0, 0, 4.7, 5.0, .22, "metal_dark", 10)
    for x in (-.22, .22):
        g.bar((x, .1, 1.98), (x, 4.9, 1.98), .04, "metal_dark")
    for i in range(14):
        g.bar((-.22, .4 + i * .32, 1.98), (.22, .4 + i * .32, 1.98), .025, "metal_dark")
    for i in range(20):
        a, b = i * math.tau / 20, (i + 1) * math.tau / 20
        p, q = V(math.cos(a) * 1.8, 4.25, math.sin(a) * 1.8), V(math.cos(b) * 1.8, 4.25, math.sin(b) * 1.8)
        g.bar(p + V(0, .8, 0), q + V(0, .8, 0), .035, "yellow")
        if i % 2 == 0:
            g.bar(p, p + V(0, .8, 0), .03, "yellow")
    g.quad((0, 2.6, 1.0), .01, .01, "white")
    g.path([(1.9, .5, 0), (2.25, .5, 0), (2.25, .1, 0), (2.25, .1, 1.2)], .08, "yellow")
    g.hit = [-1.9, 1.9, 0, 4.5, -1.9, 1.9]
    return g


def wieza(n):
    """Wieża ciśnień."""
    g = Decor(n)
    g.bx(0, 0, 0, 1.0, .15, 1.0, "concrete")
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        c, s = math.cos(a), math.sin(a)
        b = a + math.pi / 2
        g.bx(c * 1.75, 0, s * 1.75, .5, .2, .5, "concrete")
        g.rod((c * 1.75, .1, s * 1.75), (c * 1.3, 6.4, s * 1.3), .085, "metal_light", 6)
        for h in (.6, 3.5):
            r0, r1 = 1.75 - .45 * h / 6.3, 1.75 - .45 * (h + 2.8) / 6.3
            g.bar((c * r0, h, s * r0), (math.cos(b) * r1, h + 2.8, math.sin(b) * r1), .035, "metal_dark")
            g.bar((math.cos(b) * r0, h, math.sin(b) * r0), (c * r1, h + 2.8, s * r1), .035, "metal_dark")
            g.bar((c * r1, h + 2.85, s * r1), (math.cos(b) * r1, h + 2.85, math.sin(b) * r1), .06, "metal_light")
    g.cyl(0, 0, .1, 6.2, .12, "metal_light", 8)
    for k in range(3):
        a, b = math.pi / 2 * k / 3, math.pi / 2 * (k + 1) / 3
        g.cyl(0, 0, 6.9 - math.sin(b) * .8, 6.9 - math.sin(a) * .8, max(1.6 * math.cos(b), .1), "paint", 18, r1=1.6 * math.cos(a), cap=False)
    g.cyl(0, 0, 6.9, 8.4, 1.6, "paint", 18, cap=False)
    g.cyl(0, 0, 8.4, 9.1, 1.68, "metal_dark", 18, r1=.12)
    g.cyl(0, 0, 9.1, 9.4, .1, "metal_dark", 8)
    g.cyl(0, 0, 6.82, 6.9, 1.95, "metal_dark", 18, cap=True)
    for i in range(16):
        a, b = i * math.tau / 16, (i + 1) * math.tau / 16
        p, q = V(math.cos(a) * 1.92, 6.9, math.sin(a) * 1.92), V(math.cos(b) * 1.92, 6.9, math.sin(b) * 1.92)
        g.bar(p + V(0, .75, 0), q + V(0, .75, 0), .035, "metal_light")
        g.bar(p, p + V(0, .75, 0), .03, "metal_light")
    for x in (-.2, .2):
        g.bar((x, 0, 1.45), (x, 6.9, 1.45), .035, "metal_light")
    for i in range(20):
        g.bar((-.2, .3 + i * .33, 1.45), (.2, .3 + i * .33, 1.45), .025, "metal_light")
    g.hit = [-1.6, 1.6, 0, 9, -1.6, 1.6]
    return g


def solary(n):
    g = Decor(n)
    for z in (-1.7, .3):
        for x in (-1.6, 0, 1.6):
            q = [V(x - .76, .55, z + .95), V(x + .76, .55, z + .95), V(x + .76, 1.5, z - .35), V(x - .76, 1.5, z - .35)]
            nn = V(0, 1.3, .95)
            g.poly(q, "solar", nn, uv2=[(0, 0), (4, 0), (4, 6), (0, 6)])
            g.poly([p - V(0, .05, .03) for p in q], "metal_light", -nn)
            for a, b in zip(q, q[1:] + q[:1]):
                g.bar(a, b, .05, "metal_light")
            for s in (-.5, .5):
                g.bar((x + s, 0, z + .75), (x + s, .68, z + .75), .05, "metal_light")
                g.bar((x + s, 0, z - .25), (x + s, 1.4, z - .25), .05, "metal_light")
        g.bx(2.6, 0, z, .35, .8, .25, "metal_light")
    return g


def beben(n):
    """Bęben kablowy."""
    g = Decor(n)
    r = .75
    for s in (-1, 1):
        g.rod((s * .42 - .04, r, 0), (s * .42 + .04, r, 0), r, "wood", 18)
        g.rod((s * .47, r, 0), (s * .48, r, 0), .16, "metal_dark", 10)
        for i in range(4):
            a = i * math.pi / 2
            g.rod((s * .46, r + math.sin(a) * .5, math.cos(a) * .5), (s * .49, r + math.sin(a) * .5, math.cos(a) * .5), .03, "metal_light", 6)
    g.rod((-.4, r, 0), (.4, r, 0), .5, "rubber", 16)
    for i in range(6):
        g.ring((-.33 + i * .13, r, 0), .5, .06, "rubber" if i % 2 else "black", 16, "x", m=4)
    for s in (-1, 1):
        g.bx(0, 0, s * .5, .9, .1, .12, "wood_dark")
    return g


def rury(n):
    """Stos rur (wzdłuż Z)."""
    g = Decor(n)
    r = .2
    for k, m in enumerate((5, 4, 3)):
        for i in range(m):
            x, y = (i - (m - 1) / 2) * .41, .1 + r + k * .355
            z = g.rng.uniform(-.08, .08)
            g.cyl(x, y, -1.5 + z, 1.5 + z, r, "terracotta" if g.rng.random() < .35 else "zinc", 12, axis="z", cap=False)
            for s in (-1, 1):
                ez = s * 1.5 + z
                g.poly([V(x + math.cos(a) * r * .86, y + math.sin(a) * r * .86, ez - s * .02) for a in [q * math.tau / 12 for q in range(12)]], "black", V(0, 0, s))
                for q in range(12):
                    a, b = q * math.tau / 12, (q + 1) * math.tau / 12
                    g.poly([V(x + math.cos(t) * u * r, y + math.sin(t) * u * r, ez) for t, u in ((a, 1), (b, 1), (b, .84), (a, .84))], "metal_light", V(0, 0, s))
    for z in (-.95, .95):
        g.bx(0, 0, z, 2.3, .1, .12, "wood_dark")
        for s in (-1, 1):
            g.bx(s * 1.08, 0, z, .08, 1.0, .08, "wood_dark")
    return g


def opony(n):
    g = Decor(n)
    for x, z, k in ((0, 0, 5), (.68, .1, 3)):
        for i in range(k):
            o = g.rng.uniform(-.04, .04)
            g.ring((x + o, .11 + i * .205, z + o), .215, .1, "rubber", 16, m=8)
            for q in range(16):      # bieżnik
                a = math.tau * q / 16
                g.bx(x + o + math.cos(a) * .315, .05 + i * .205, z + o + math.sin(a) * .315, .03, .12, .03, "black")
    g.ring((.35, .32, .52), .215, .1, "rubber", 14, "z", m=6)
    return g


def toitoi(n):
    g = Decor(n)
    g.box(-.55, .55, .08, 2.15, -.55, .55, "blue")
    g.box(-.58, .58, 0, .1, -.58, .58, "metal_dark")
    for x in (-.55, .55):
        for z in (-.55, .55):
            g.bx(x, .1, z, .08, 2.08, .08, "white")
    g.box(-.6, .6, 2.15, 2.22, -.6, .6, "white")
    c = [[[V(x * (.35 if y else .55), 2.22 + y * .16, z * (.35 if y else .55)) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, "white")
    g.box(-.38, .38, .15, 2.05, .55, .575, "white")
    g.box(-.34, .34, .19, 2.01, .575, .582, "blue")
    g.bx(.25, 1.05, .59, .07, .14, .03, "metal_light")
    g.bx(.25, 1.22, .587, .08, .03, .02, "red")
    g.quad((-.02, 1.55, .585), .4, .4, "white")
    for i, x in enumerate((-.1, .06)):
        g.cyl(x, 1.64, .586, .592, .035, "black", 8, axis="z")
        g.bx(x, 1.42, .589, .07, .16, .005, "black")
    for s in (-1, 1):
        for i in range(4):
            g.box(s * .552 - .006, s * .552 + .006, 1.75 + i * .07, 1.78 + i * .07, -.35, .35, "black")
    g.cyl(-.4, -.45, 2.2, 2.65, .05, "metal_dark", 7)
    return g


def agregat(n):
    g = Decor(n)
    g.box(-.55, .55, .3, 1.15, -.9, .9, "yellow")
    g.box(-.58, .58, 1.15, 1.2, -.93, .93, "metal_dark")
    g.box(-.5, .5, .22, .3, -1.0, 1.0, "metal_dark")
    for s in (-1, 1):
        g.wheel(s * .6, -.1, .26, .14)
        for i in range(7):
            g.box(s * .555 - .008, s * .555 + .008, .5 + i * .08, .54 + i * .08, .25, .75, "black")
        g.box(s * .555 - .008, s * .555 + .008, .45, 1.05, -.75, .05, "metal_dark")
    g.bar((0, .28, 1.0), (0, .3, 1.75), .08, "metal_dark")
    g.ring((0, .3, 1.8), .06, .02, "metal_light", 8)
    g.cyl(-.3, -.6, 1.2, 1.5, .05, "metal_dark", 7)
    g.bx(.2, .7, -.905, .5, .3, .01, "metal_light")
    g.hit = [-.68, .68, 0, 1.3, -1.0, 1.1]
    return g


def zwir(n, slot):
    g = Decor(n)
    for cx, cz, r, h in ((-.05, -.05, 1.2, .95), (.55, .35, .75, .55)):   # stożki usypane z wywrotki
        n_a = 16
        P = [[np.array([cx + r * t * math.cos(6.2832 * i / n_a) * (1 + .1 * g.rng.uniform(-1, 1)), h * (1 - t) ** 1.15 * (1 + .06 * g.rng.uniform(-1, 1)) if t < 1 else -.02,
                        cz + r * t * math.sin(6.2832 * i / n_a) * (1 + .1 * g.rng.uniform(-1, 1))]) for i in range(n_a)] for t in (.1, .4, .7, 1.0)]
        top = np.array([cx, h * .92, cz])
        for i in range(n_a):
            j = (i + 1) % n_a
            for q in [[P[0][i], top, P[0][j]]] + [[P[k + 1][i], P[k][i], P[k][j], P[k + 1][j]] for k in range(3)]:
                m = sum(q) / len(q)
                g.poly(q, slot, (m[0] - cx, .9 * r, m[2] - cz), uv2=[(.8, 0)] * len(q), normals=[unit(V(p[0] - cx, .9 * r, p[2] - cz)) for p in q])
    g.bar((-.5, .5, .5), (-.75, 1.35, .95), .035, "wood")
    g.bx(-.44, .3, .4, .22, .3, .04, "metal_dark")
    g.hit = [-1, 1.1, 0, .75, -.95, .95]
    return g


def skrzynie(n):
    """Drewniane skrzynie transportowe."""
    g = Decor(n)

    def crate(x, y, z, w, h, d):
        g.box(x - w / 2, x + w / 2, y, y + h, z - d / 2, z + d / 2, "wood")
        for a in (-1, 1):
            for b in (-1, 1):
                g.bx(x + a * w / 2, y, z + b * d / 2, .08, h, .08, "wood_dark")
                g.bx(x, y + (0 if a < 0 else h - .08), z + b * d / 2, w, .08, .07, "wood_dark")
                g.bx(x + b * w / 2, y + (0 if a < 0 else h - .08), z, .07, .08, d, "wood_dark")
        for s in (-1, 1):
            g.bar((x - w / 2, y + .08, z + s * (d / 2 + .01)), (x + w / 2, y + h - .08, z + s * (d / 2 + .01)), .055, "wood_dark")
    crate(-.32, 0, 0, .95, .85, .95)
    crate(.62, 0, .1, .75, .6, .75)
    crate(-.25, .85, .02, .7, .55, .7)
    return g


def skrzynki(n):
    """Plastikowe skrzynki po butelkach."""
    g = Decor(n)
    for x, k, s in ((-.25, 4, "yellow"), (.27, 2, "red")):
        for i in range(k):
            y, o = i * .3, g.rng.uniform(-.03, .03)
            g.box(x - .22 + o, x + .22 + o, y, y + .28, -.17, .17, s)
            g.box(x - .1 + o, x + .1 + o, y + .18, y + .23, .17, .174, "black")
        for i in range(8):
            a, b = x - .15 + i % 4 * .1, -.07 + i // 4 * .14
            g.cyl(a, b, k * .3 - .02, k * .3 + .05, .02, "plant" if s == "yellow" else "rust", 6)
    return g


def tablica_reklamowa(g, y, z=0.0):
    """Tablica 6,4 x 2,75 m (obraz z atlasu reklam) z ramą, pomostem dla plakaciarza i lampami; y = dół obrazu."""
    top, mid = y + 2.75, y + 1.375
    g.box(-3.32, 3.32, y - .10, top + .10, z - .14, z + .05, "metal_dark")
    g.quad((0, mid, z + .055), 6.4, 2.75, "ad", 0.0)
    for a, b, c, d in ((-3.32, 3.32, top, top + .11), (-3.32, 3.32, y - .11, y), (-3.32, -3.2, y, top), (3.2, 3.32, y, top)):      # rama
        g.box(a, b, c, d, z + .05, z + .10, "metal_light")
    for q in (y + .35, mid, top - .35):                                                                                      # plecy: rygle i słupki
        g.bar((-3.25, q, z - .19), (3.25, q, z - .19), .08, "metal_light")
    for i in range(7):
        g.bar((-3.0 + i, y - .05, z - .25), (-3.0 + i, top + .05, z - .25), .06, "metal_dark")
    # Pomost i lampy wiszą pół metra niżej, żeby z ulicy nie zasłaniały dołu reklamy.
    f = y - .62
    for x in (-3.0, -1.0, 1.0, 3.0):
        g.bar((x, y - .05, z - .06), (x, f, z - .02), .06, "metal_dark")
    g.box(-3.3, 3.3, f - .05, f, z + .02, z + .78, "metal_light")
    for i in range(9):
        x = -3.24 + i * .81
        g.bar((x, f - .04, z + .02), (x, f - .04, z + .78), .04, "metal_dark")
        if i % 2 == 0:
            g.bar((x, f, z + .76), (x, f + .24, z + .76), .025, "metal_light")
    g.bar((-3.24, f + .24, z + .76), (3.24, f + .24, z + .76), .022, "metal_light")
    for x in (-2.4, -.8, .8, 2.4):                                                              # lampy na wysięgnikach świecą na tablicę od dołu
        g.bar((x, f, z + .5), (x, f - .02, z + 1.14), .035, "metal_dark")
        g.bx(x, f - .06, z + 1.16, .52, .11, .16, "metal_dark")
        g.box(x - .22, x + .22, f + .05, f + .065, z + 1.09, z + 1.22, "lamp")
    g.bx(0, f - .32, z + .02, 1.5, .24, .03, "metal_dark")                                       # tabliczka agencji
    g.poly([V(-.72, f - .30, z + .038), V(.72, f - .30, z + .038), V(.72, f - .10, z + .038), V(-.72, f - .10, z + .038)], "icon", V(0, 0, 1), rnd=7.9 / 8,
           uv2=[(0, .43), (1, .43), (1, .57), (0, .57)])


def billboard(n):
    """Przy drodze: tablica na dwóch dwuteownikach z zastrzałami, z drabiną."""
    g = Decor(n)
    for x in (-2.1, 2.1):
        g.bx(x, 0, -.1, .7, .28, .7, "concrete")
        g.bx(x, .26, -.1, .09, 4.1, .24, "metal_dark")
        for s in (-1, 1):
            g.bx(x + s * .1, .26, -.1, .025, 4.1, .28, "metal_dark")
        g.bx(x, .26, -.1, .42, .03, .42, "metal_light")
        g.bar((x, 2.2, -1.0), (x, 5.2, -.2), .1, "metal_dark")
        g.bar((x, 0, -1.4), (x, 2.2, -1.0), .1, "metal_dark")
        g.bx(x, 0, -1.4, .4, .16, .4, "concrete")
    g.bar((-2.1, .9, -.1), (2.1, 3.7, -.1), .05, "metal_light")
    g.bar((-2.1, 3.7, -.1), (2.1, .9, -.1), .05, "metal_light")
    tablica_reklamowa(g, 4.32)
    for x in (2.75, 3.05):
        g.bar((x, 1.6, -.15), (x, 4.2, -.15), .035, "metal_light")
    for i in range(9):
        g.bar((2.75, 1.7 + i * .3, -.15), (3.05, 1.7 + i * .3, -.15), .025, "metal_light")
    g.hit = [-2.4, 2.4, 0, 4.4, -.35, .2]
    return g


def billboard_dach(n):
    """Na dach niskiego sklepu: ta sama tablica na kratownicy z balastem."""
    g = Decor(n)
    for x in (-2.6, -.87, .87, 2.6):
        g.bx(x, 0, -.1, .34, .14, .5, "concrete")
        g.bx(x, 0, -1.7, .34, .14, .5, "concrete")
        g.bar((x, .1, -.12), (x, 1.30, -.12), .08, "metal_dark")
        g.bar((x, .1, -1.7), (x, 2.95, -.22), .07, "metal_dark")
        g.bar((x, .16, -.12), (x, .16, -1.7), .05, "metal_light")
        g.bar((x, .16, -1.0), (x, 1.2, -.16), .045, "metal_light")
    for i in range(3):
        a, b = -2.6 + i * 1.733, -2.6 + (i + 1) * 1.733
        g.bar((a, .2, -.12), (b, .8, -.12), .04, "metal_light")
        g.bar((a, .8, -.12), (b, .2, -.12), .04, "metal_light")
    tablica_reklamowa(g, 1.25)
    return g


S, H, F = "knock", "hard", "flat"
MODELS = [("kontener_a", lambda n: kontener(n, 0), H), ("kontener_b", lambda n: kontener(n, 1), H),
          ("palety", lambda n: palety(n, 0), H), ("paleta_kartony", lambda n: palety(n, 1), H), ("paleta_worki", lambda n: palety(n, 2), H),
          ("beczka_a", lambda n: beczki(n, 0), S, 25, "Beczka"), ("beczka_b", lambda n: beczki(n, 1), S, 25, "Zardzewiała beczka"), ("koksownik", lambda n: beczki(n, 2), S, 20, "Koksownik"),
          ("ibc", ibc, H), ("zbiornik", zbiornik, H), ("zbiornik_duzy", silos_zbiornik, H), ("wieza_cisnien", wieza, H), ("panele_sloneczne", solary, H),
          ("beben_kablowy", beben, S, 90, "Bęben z kablem"), ("rury", rury, H), ("opony", opony, S, 30, "Opony"), ("toi_toi", toitoi, S, 70, "Toi toi"), ("agregat", agregat, S, 120, "Agregat"),
          ("zwir", lambda n: zwir(n, "bitumen"), H), ("piasek", lambda n: zwir(n, "sand"), H), ("skrzynie", skrzynie, H), ("skrzynki", skrzynki, S, 12, "Skrzynki po piwie"),
          ("billboard", billboard, H), ("billboard_dach", billboard_dach, F)]
