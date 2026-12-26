"""Krawędź miasta (scripts/levels/city_edge.gd): furtka, płot z żerdzi i zamknięty tunel na granicy mapy oraz punkty orientacyjne
za miastem: latarnia morska, wiatrak i turbina wiatrowa. Śmigła to osobne modele (oś +Z, środek w piaście) - obraca je gra.
"""
import math

import numpy as np

import fittings as F
from kit import Decor, V
from port import D, L, lab, rail

R = "flat"
MILL_HUB = (0, 11.3, 3.5)       # piasta śmigieł wiatraka i turbiny: te same liczby ma CityEdge.HUBS
TURBINE_HUB = (0, 38.6, 3.3)


def circle(r, y, n):
    return [(math.cos(math.tau * i / n) * r, y, math.sin(math.tau * i / n) * r) for i in range(n + 1)]


def window(g, a, y, r, w=.5, h=.9, slope=0.0):
    """Okienko w okrągłej ścianie: opaska, ciemna szyba, szczeblina i parapet."""
    n, s = V(math.cos(a), slope, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
    c = V(0, y, 0) + V(math.cos(a), 0, math.sin(a)) * r
    box = lambda u0, u1, v0, v1, d0, d1, slot: g.hexa([[[c + s * u + V(0, v, 0) + n * d for d in (d0, d1)] for v in (v0, v1)] for u in (u0, u1)], slot)
    box(-w / 2 - .1, w / 2 + .1, -.1, h + .1, -.3, .07, "trim")
    box(-w / 2, w / 2, 0, h, -.2, .09, "black")
    box(-.025, .025, 0, h, 0, .11, "frame_white")
    box(-w / 2, w / 2, h * .5 - .025, h * .5 + .025, 0, .11, "frame_white")
    box(-w / 2 - .16, w / 2 + .16, -.16, -.08, -.2, .16, "stone")


def door(g, z, y, w=1.1, h=2.1):
    """Drzwi z desek od frontu (+Z) z kamienną opaską i schodkiem."""
    g.box(-w / 2 - .2, w / 2 + .2, y, y + h + .22, z - .7, z + .05, "stone")
    g.box(-w / 2, w / 2, y, y + h, z - .3, z + .09, "wood_dark")
    for i in range(5):
        x = -w / 2 + w * (i + .5) / 5
        g.box(x - w / 10 + .012, x + w / 10 - .012, y + .04, y + h - .04, z + .05, z + .12, "door_wood")
    for v in (.35, 1.6):
        g.box(-w / 2 + .04, w / 2 - .12, y + v, y + v + .07, z + .1, z + .14, D)
    g.ball((w / 2 - .14, y + 1.02, z + .16), .045, "copper")
    g.box(-w / 2 - .25, w / 2 + .25, y - .16, y, z, z + .55, "stone")


# --- zapory na granicy ---------------------------------------------------------------------------------
def furtka(name):
    """Furtka do ogrodu, 1,1 m wzdłuż +Z, w jednej linii z płotkiem (plotek)."""
    g = Decor(name)
    for z in (.05, 1.05):
        g.bx(0, -.35, z, .11, 1.60, .11, "wood_dark")
        g.hexa([[[V(i * .075 * (1 - j * .9), 1.25 + j * .1, z + k * .075 * (1 - j * .9)) for k in (-1, 1)] for j in (0, 1)] for i in (-1, 1)], "wood_dark", bevel=0)
    for y in (.24, .78):
        g.box(.02, .055, y, y + .09, .13, .97, "wood")
    g.bar((.037, .30, .18), (.037, .82, .92), .05, "wood")
    n = 7
    for i in range(n):                     # sztachety w łuk
        z = .17 + .76 * i / (n - 1)
        h = .96 + .15 * math.sin(math.pi * i / (n - 1))
        g.box(.055, .078, .1, h, z - .044, z + .044, "wood")
        g.hexa([[[V(x, h + j * .055, z + k * .044 * (1 - j * .85)) for k in (-1, 1)] for j in (0, 1)] for x in (.055, .078)], "wood", bevel=0)
    for y in (.27, .81):
        g.box(.078, .09, y, y + .035, .08, .42, D)
    g.box(.078, .10, .78, .90, .90, .98, D)
    g.rod((.10, .84, .94), (.15, .84, .94), .012, D, 5)
    g.ball((.155, .84, .94), .024, D, 0)
    return g


def zerdzie(name, rails=True):
    """Płot z okrągłych żerdzi na skraju łąki, 2,25 m wzdłuż +Z (bez `rails` - ostatni słupek)."""
    g = Decor(name)
    g.crisp = True
    r = g.rng
    g.rod((0, -.4, 0), (r.uniform(-.02, .02), 1.16, r.uniform(-.02, .02)), .075, "wood_dark", 7, .062)
    g.rod((0, 1.16, 0), (0, 1.20, 0), .062, "wood", 7, .03)
    for k, y in enumerate((.38, .70, 1.0) if rails else ()):
        x = .085 if k % 2 == 0 else -.085
        g.rod((x, y + r.uniform(-.025, .025), -.16), (x, y + r.uniform(-.025, .025), 2.41), r.uniform(.042, .052), "wood", 6, r.uniform(.034, .042))
        g.rod((x * -.3, y, 0), (x * 1.9, y, 0), .013, D, 4)
    return g


TUNNEL_X, TUNNEL_H, TUNNEL_D = 6.3, 7.4, 6.0     # pół szerokości, wysokość i głębokość bryły (te same liczby ma CityEdge)


def tunel(name, w=4.5, spring=2.5, rise=3.3):
    """Zamknięty tunel na końcu ulicy: kamienny portal, za kratą ciemny wlot. Początek układu na licu, +Z = w stronę miasta."""
    g = Decor(name)
    X, H, dep = TUNNEL_X, TUNNEL_H, TUNNEL_D
    Q = np.linspace(0, math.pi, 21)
    arch = [V(-w * math.cos(q), spring + rise * math.sin(q), 0) for q in Q]
    back = V(0, 0, -dep + .9)
    for s in (-1, 1):
        g.box(*sorted((s * w, s * X)), -.5, H, -dep, 0, "stone")
        g.box(*sorted((s * (w - .02), s * (w + .5))), 0, spring, .0, .14, "concrete")
        g.box(*sorted((s * (w - .1), s * (w + .62))), spring, spring + .28, -.1, .2, "concrete")
        g.box(*sorted((s * (X - .7), s * (X + .12))), -.2, H, -.5, .16, "stone")           # narożne pilastry
        g.box(*sorted((s * (X - .8), s * (X + .2))), H - .95, H - .7, -.5, .26, "concrete")
        g.box(*sorted((s * (w + .02), s * (w - .18))), 0, .16, -dep + .9, 0, "concrete")     # krawężnik w środku
    for a, b in zip(arch, arch[1:]):
        g.poly([a, b, V(b[0], H, 0), V(a[0], H, 0)], "stone", V(0, 0, 1))
        g.poly([a, b, b + back, a + back], "concrete", V(0, spring, 0) - (a + b) / 2)
    n = 15                                                                                 # łuk z klinów
    for i in range(n):
        q0, q1 = math.pi * (i + .03) / n, math.pi * (i + .97) / n
        big = .22 if i == n // 2 else 0
        c = [[[V(-(w + j * (.62 + big)) * math.cos(q), spring + (rise + j * (.62 + big)) * math.sin(q), z) for z in (-.12, .16 + big * .5)] for j in (0, 1)] for q in (q0, q1)]
        g.hexa(c, "concrete")
    g.box(-X, X, H - .3, H, -dep, 0, "stone")
    g.box(-X - .25, X + .25, H, H + .32, -.75, .34, "concrete")
    for i in range(7):                                                                     # attyka
        x = -X + .35 + (2 * X - .7) * i / 6
        g.box(x - .28, x + .28, H + .32, H + .95, -.55, .1, "stone")
        g.box(x - .36, x + .36, H + .95, H + 1.07, -.63, .18, "concrete")
        if i < 6:
            g.box(x + .28, x + (2 * X - .7) / 6 - .28, H + .32, H + .72, -.42, -.05, "stone")
    g.box(-w, w, -.4, .012, -dep + .8, .05, "bitumen")
    g.box(-w - .1, w + .1, -.4, H - .4, -dep + .7, -dep + .9, "black")
    # Krata: dwa skrzydła z prętów dopasowanych do łuku
    z = -.75
    top = lambda x: spring + rise * math.sqrt(max(0.0, 1 - (x / w) ** 2)) - .06
    for s in (-1, 1):
        for i in range(15):
            x = s * (.1 + i * .3)
            g.rod((x, .1, z), (x, top(x), z), .026 if i else .05, D, 7)
        for y in (.16, 1.35, 2.6):
            g.box(*sorted((s * .06, s * (w - .04))), y - .045, y + .045, z - .035, z + .035, D)
        for y in (.5, 2.3):
            g.box(*sorted((s * (w - .3), s * (w + .02))), y - .09, y + .09, z - .07, z + .09, L)
        for i in range(5):                                                                 # deska w pasy
            x0 = .16 + i * .82
            g.box(*sorted((s * x0, s * (x0 + .82))), .72, 1.02, z + .05, z + .09, "red" if i % 2 == 0 else "white")
        g.box(*sorted((s * (w + .75), s * (w + 1.15))), 3.75, 4.35, .0, .2, D)               # lampy na portalu, świeci tylko jedna
        g.ball((s * (w + .95), 4.05, .22), (.15, .2, .13), "lamp" if s > 0 else "glass", 1)
    for a, b in zip(arch, arch[1:]):
        g.bar(a * V(.985, .99, 1) + V(0, 0, z), b * V(.985, .99, 1) + V(0, 0, z), .07, D)
    F.lathe(g, (0, 3.35, z + .04), V(0, 0, 1), [(.62, 0), (.62, .03), (0, .03)], "white", 26)   # zakaz wjazdu
    F.lathe(g, (0, 3.35, z + .07), V(0, 0, 1), [(.57, 0), (.57, .02), (0, .02)], "red", 26)
    g.box(-.4, .4, 3.26, 3.44, z + .09, z + .105, "white")
    for i in range(7):                                                                     # łańcuch i kłódka
        q = math.pi * (i + .5) / 7
        g.ring((-.2 * math.cos(q), 1.62 - .2 * math.sin(q), z + .09), .045, .014, L, 8, "z" if i % 2 else "x")
    g.box(-.08, .08, 1.22, 1.38, z + .06, z + .13, "yellow")
    g.ring((0, 1.40, z + .095), .05, .014, L, 10, "z")
    for s, what in ((-1, "cctv"), (1, "clear")):
        lab(g, (s * 2.2, 1.85, z + .06), .7, .7, what)
    g.hit = [-X, X, 0, H, -dep, 0]
    return g


# --- punkty orientacyjne -------------------------------------------------------------------------------
def latarnia(name):
    """Latarnia morska w biało-czerwone pasy z galerią, laterną i domkiem latarnika."""
    g = Decor(name)
    up = V(0, 1, 0)
    F.lathe(g, (0, -1.5, 0), up, [(4.1, 0), (3.9, 1.9), (3.7, 2.1), (3.1, 2.1)], "stone", 28)
    y0, y1, r0, r1, n = .6, 18.6, 2.75, 1.65, 6
    rad = lambda y: r0 + (r1 - r0) * ((y - y0) / (y1 - y0)) ** .8
    for k in range(n):
        ys = np.linspace(y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n, 4)
        F.lathe(g, (0, 0, 0), up, [(rad(y), y) for y in ys], "red" if k % 2 else "white", 28)
    door(g, rad(1.4) + .02, .6)
    for a, y in ((math.pi / 2, 7.0), (math.pi / 2, 13.0), (0.0, 4.4), (0.0, 10.4), (math.pi, 9.0), (-math.pi / 2, 5.6), (-math.pi / 2, 12.0)):
        window(g, a, y, rad(y + .4) - .02)
    # Galeria na wspornikach
    F.lathe(g, (0, 18.6, 0), up, [(1.65, 0), (1.75, .15), (2.35, .75), (2.55, .8), (2.55, 1.0), (0, 1.0)], "white", 28)
    for i in range(12):
        a = math.tau * i / 12
        c, s = math.cos(a), math.sin(a)
        g.bar((c * 1.62, 18.2, s * 1.62), (c * 2.4, 19.3, s * 2.4), .13, "white")
    rail(g, circle(2.42, 19.6, 14), 1.0, 1.1, D)
    # Laterna: cokół, szyby ze światłem w środku, dach
    F.lathe(g, (0, 19.6, 0), up, [(1.35, 0), (1.35, .75), (1.45, .8), (1.45, .9), (0, .9)], "red", 20)
    F.lathe(g, (0, 20.5, 0), up, [(.5, 0), (.72, .35), (.78, .9), (.72, 1.45), (.5, 1.8)], "lamp", 18)
    for i in range(10):
        a = math.tau * i / 10
        c, s = math.cos(a) * 1.3, math.sin(a) * 1.3
        g.rod((c, 20.4, s), (c, 22.4, s), .04, D, 5)
    for y in (21.15, 21.8):
        g.ring((0, y, 0), 1.3, .028, D, 20)
    F.lathe(g, (0, 22.35, 0), up, [(0, 0), (1.75, 0), (1.75, .12), (1.35, .5), (.75, 1.05), (.22, 1.4), (.22, 1.62), (0, 1.62)], "red", 22)
    g.ball((0, 24.2, 0), .27, D)
    g.rod((0, 24.4, 0), (0, 26.0, 0), .035, D, 5)
    # Domek latarnika od -X: tynk, dachówka, komin
    x0, x1, z0, z1 = -9.6, -4.4, -2.1, 2.1
    g.box(x0 - .1, x1 + .1, -1.5, .45, z0 - .1, z1 + .1, "stone")
    g.box(x0, x1, .45, 3.1, z0, z1, "white")
    g.gable(x0, x1, z0, z1, 3.1, 1.7, axis="x", eave=.35, verge=.3, slot="tile", gutter=False)
    for x in (x0, x1):
        s = -1 if x == x0 else 1
        g.poly([V(x, 3.1, z0), V(x, 3.1, z1), V(x, 4.8, 0)], "white", V(s, 0, 0))
    g.box(-8.7, -8.1, 3.6, 5.6, -.9, -.4, "brick")
    for x in (-8.5, -5.6):
        g.box(x - .55, x + .55, 1.25, 2.45, z1 - .1, z1 + .05, "trim")
        g.box(x - .45, x + .45, 1.35, 2.35, z1 - .1, z1 + .07, "black")
        g.box(x - .03, x + .03, 1.35, 2.35, z1, z1 + .09, "frame_white")
    g.box(-7.5, -6.6, .45, 2.5, z1 - .1, z1 + .07, "blue")
    g.box(-7.7, -6.4, .2, .45, z1, z1 + .6, "stone")
    for i in range(16):                     # kamienie wokół cokołu
        a = math.tau * i / 16 + g.rng.uniform(-.15, .15)
        q = g.rng.uniform(.5, 1.05)
        g.rock(math.cos(a) * 4.3, .05, math.sin(a) * 4.3, q, q * .75, q)
    return g


def wiatrak(name):
    """Wiatrak holender: kamienny cokół z drewnianą galerią, bielona wieża, czapa z gontu."""
    g = Decor(name)
    up = V(0, 1, 0)
    F.lathe(g, (0, -1.5, 0), up, [(3.75, 0), (3.6, 1.6), (3.35, 4.1), (3.2, 4.1)], "stone", 24)
    y0, y1, r0, r1 = 2.6, 9.9, 3.2, 2.15
    rad = lambda y: r0 + (r1 - r0) * ((y - y0) / (y1 - y0)) ** .85
    F.lathe(g, (0, 0, 0), up, [(rad(y), y) for y in np.linspace(y0, y1, 6)], "white", 24)
    door(g, 3.52, .16, 1.2, 2.0)
    F.lathe(g, (0, 2.62, 0), up, [(3.2, 0), (4.25, 0), (4.25, .14), (3.1, .14)], "wood", 24)
    rail(g, circle(4.12, 2.76, 14), .85, 1.1, "wood_dark")
    for i in range(12):
        a = math.tau * (i + .5) / 12
        c, s = math.cos(a), math.sin(a)
        g.bar((c * 3.4, 1.5, s * 3.4), (c * 4.1, 2.62, s * 4.1), .13, "wood_dark")
    for a, y in ((math.pi / 2, 5.0), (math.pi / 2, 7.9), (0.0, 6.2), (math.pi, 6.2), (-math.pi / 2, 5.0), (-math.pi / 2, 7.9)):
        window(g, a, y, rad(y + .4) - .02, .6, .85)
    F.lathe(g, (0, 9.9, 0), up, [(2.15, 0), (2.5, .02), (2.5, .22), (2.42, .3), (2.35, .9), (2.0, 1.7), (1.4, 2.45), (.6, 2.95), (0, 3.05)], "shingle", 24)
    x, y, z = MILL_HUB
    g.box(-.75, .75, y - .75, y + .75, 1.2, 2.55, "wood_dark")
    g.rod((x, y, 1.5), (x, y, z), .24, "wood", 12)
    g.rod((0, 10.6, -2.0), (0, 3.4, -5.0), .09, "wood_dark", 6)       # dyszel do obracania czapy
    for s in (-1, 1):
        g.rod((s * 1.9, 10.2, -1.3), (0, 3.8, -4.85), .06, "wood_dark", 5)
    return g


def smigla_wiatraka(name):
    """Cztery skrzydła z listew i płótna, promień 7 m, oś +Z."""
    g = Decor(name)
    g.crisp = True
    g.rod((0, 0, -.35), (0, 0, .35), .34, "wood_dark", 12)
    g.rod((0, 0, .35), (0, 0, .55), .2, D, 10, .1)
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4
        u, s = V(math.cos(a), math.sin(a), 0), V(-math.sin(a), math.cos(a), 0)
        n = V(0, 0, 1)
        g.bar(u * .2, u * 7.0, .17, "wood_dark")
        for off, z in ((.22, .0), (1.45, .24)):
            g.bar(u * 1.5 + s * off + n * z, u * 6.9 + s * off + n * z, .07, "wood")
        for i in range(10):
            q = 1.5 + 5.4 * i / 9
            g.bar(u * q - s * .1, u * q + s * 1.5 + n * .25, .06, "wood")
        for z, hint in ((.05, n), (.035, -n)):
            g.poly([u * 1.6 + s * .24 + n * z, u * 6.8 + s * .24 + n * z, u * 6.8 + s * 1.42 + n * (z + .22), u * 1.6 + s * 1.42 + n * (z + .22)], "white", hint)
    return g


def turbina(name):
    """Turbina wiatrowa: stalowa wieża 37 m, gondola, drzwi serwisowe."""
    g = Decor(name)
    up = V(0, 1, 0)
    F.lathe(g, (0, -2.0, 0), up, [(2.6, 0), (2.6, 2.15), (2.4, 2.25), (0, 2.25)], "concrete", 24)
    F.lathe(g, (0, .2, 0), up, [(1.25, 0), (1.12, 9), (.98, 18), (.84, 27), (.72, 37.2)], "white", 22)
    for y in (9.2, 18.2, 27.2):
        g.ring((0, y, 0), 1.25 - .0143 * y, .03, L, 20)
    F.lathe(g, (0, .25, 0), up, [(1.27, 0), (1.24, 1.6)], "red", 22)
    g.box(-.45, .45, .5, 2.7, 1.0, 1.3, D)
    g.box(-.7, .7, .2, .5, 1.1, 2.1, "concrete")
    x, y, z = TURBINE_HUB
    g.box(-1.05, 1.05, y - 1.05, y + 1.05, -4.0, 2.2, "white")
    g.box(-1.07, 1.07, y - .25, y + .1, -3.9, 2.1, "red")
    g.rod((x, y, 2.1), (x, y, z), .5, L, 14)
    g.box(-.5, .5, y + 1.05, y + 1.35, -3.6, -2.4, L)
    g.rod((0, y + 1.3, -3.0), (0, y + 2.3, -3.0), .04, D, 5)
    g.ball((0, y + 1.6, -1.6), .16, "red")
    return g


def smigla_turbiny(name):
    """Trzy łopaty z czerwonymi końcami, promień 17 m, oś +Z."""
    g = Decor(name)
    g.crisp = True
    F.lathe(g, (0, 0, -.5), V(0, 0, 1), [(.95, 0), (.95, .8), (.75, 1.4), (.35, 1.8), (0, 1.9)], "white", 18)
    #        promień, przód, tył, grubość, skręt
    cuts = [(.6, .38, .38, .36, .0), (2.2, .42, .50, .32, .30), (4.0, .45, 1.05, .20, .34), (8.0, .38, .80, .13, .20), (12.6, .28, .52, .08, .10),
            (12.6, .28, .52, .08, .10), (15.2, .22, .36, .06, .06), (17.0, .08, .12, .02, .04)]
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        u, s, n = V(math.cos(a), math.sin(a), 0), V(-math.sin(a), math.cos(a), 0), V(0, 0, 1)

        def ringed(c):
            q, f, b, t, w = c
            d, e = s * math.cos(w) + n * math.sin(w), n * math.cos(w) - s * math.sin(w)
            return [u * q + d * f, u * q + e * t, u * q - d * b * .35 + e * t * .8, u * q - d * b, u * q - d * b * .35 - e * t * .5, u * q - e * t * .7]
        for i, (c0, c1) in enumerate(zip(cuts, cuts[1:])):
            if c1[0] - c0[0] < .01:
                continue
            p, q = ringed(c0), ringed(c1)
            mid = u * (c0[0] + c1[0]) / 2
            for j in range(6):
                m = (j + 1) % 6
                face = [p[j], p[m], q[m], q[j]]
                g.poly(face, "red" if c0[0] > 12 and i >= 5 else "white", sum(face) / 4 - mid)
    return g


MODELS = [("furtka", furtka, R), ("plot_zerdzie", zerdzie, R), ("plot_zerdzie_slup", lambda n: zerdzie(n, False), R), ("tunel_zamkniety", tunel, R),
          ("latarnia_morska", latarnia, R), ("wiatrak", wiatrak, R),
          ("wiatrak_smigla", smigla_wiatraka, R), ("turbina", turbina, R), ("turbina_smigla", smigla_turbiny, R)]
