"""Port: suwnica nabrzeżowa (bez wózka), wózek z kabiną i chwytakiem, poler, odbojnica.

Suwnica: początek układu na krawędzi nabrzeża, +Z = nad wodę. Nogi stoją tam, gdzie kolizje w CityEdge._crane:
x = +-3.8, z = -1.0 i -7.8. Wózek (osobny model) gra przesuwa wzdłuż Z, więc liny na wysięgniku biegną przez całą długość.
"""
import math

import numpy as np

import fittings as F
from fittings import LABELS
from kit import Decor, V, unit

H = 24.0             # wierzch nóg
B = 26.0             # oś dolnych pasów wysięgnika
Z0, Z1 = -16.0, 34.0
S = "paint"
D, L = "metal_dark", "metal_light"


def lab(g, p, w, h, name, n=(0, 0, 1)):
    g.quad(p, w, h, "label", (LABELS.index(name) + .5) / 16, n)


def beam(g, a, b, w, h, slot=S, bev=.05):
    """Skrzynkowy dźwigar a-b: w = szerokość w poziomie, h = wysokość."""
    a, b = V(*a), V(*b)
    d = unit(b - a)
    s = unit(np.cross(d, V(0, 1, 0) if abs(d[1]) < .95 else V(0, 0, 1)))
    u = np.cross(s, d)
    g.hexa([[[p + s * (i - .5) * w + u * (j - .5) * h for p in (a, b)] for j in (0, 1)] for i in (0, 1)], slot, bevel=bev)


def plate(g, x, y, z, w, h, d, slot=S):
    g.bx(x, y - h / 2, z, w, h, d, slot)


def rail(g, pts, h=1.05, step=2.4, slot="yellow"):
    """Barierka: słupki, dwie poręcze i bortnica wzdłuż łamanej."""
    up = V(0, 1, 0)
    for a, b in zip(pts, pts[1:]):
        a, b = V(*a), V(*b)
        for k in (h, h * .52):
            g.rod(a + up * k, b + up * k, .025, slot, 4)
        g.bar(a + up * .06, b + up * .06, .05, slot)
        n = max(1, round(np.linalg.norm(b - a) / step))
        for i in range(n + 1):
            p = a + (b - a) * i / n
            g.rod(p, p + up * h, .025, slot, 4)


def ladder(g, x, z, y0, y1, out=-1):
    """Drabina z koszem, przodem do -Z (out = -1) lub +Z."""
    for s in (-.23, .23):
        g.rod((x + s, y0, z), (x + s, y1 + 1.0, z), .028, "yellow", 4)
    for y in np.arange(y0 + .3, y1, .33):
        g.rod((x - .23, y, z), (x + .23, y, z), .016, "yellow", 4)
    A = [(-.23, 0), (-.38, .32), (-.24, .68), (.24, .68), (.38, .32), (.23, 0)]
    for y in np.arange(y0 + 2.3, y1 + 1.0, 1.05):
        for p, q in zip(A, A[1:]):
            g.bar((x + p[0], y, z + out * p[1]), (x + q[0], y, z + out * q[1]), .035, "yellow")
    for p in A[1:-1]:
        g.bar((x + p[0], y0 + 2.3, z + out * p[1]), (x + p[0], y1 + 1.0, z + out * p[1]), .025, "yellow")


def sheave(g, c, r, w=.12, axis="x"):
    """Krążek linowy z rowkiem."""
    ax = {"x": V(1, 0, 0), "z": V(0, 0, 1)}[axis]
    F.lathe(g, V(*c) - ax * w / 2, ax, [(0, 0), (r * .3, 0), (r * .3, w * .2), (r * .8, w * .2), (r, 0), (r * .88, w * .5), (r, w), (r * .8, w * .8), (r * .3, w * .8), (r * .3, w), (0, w)], D, 20)


def flood(g, x, y, z, n=(0, -.8, .6)):
    """Naświetlacz na wsporniku."""
    n = unit(V(*n))
    s = unit(np.cross(V(0, 1, 0), n))
    u = np.cross(n, s)
    c = V(x, y, z)
    g.rod(c - n * .12 + V(0, .32, 0), c - n * .06, .03, D, 4)
    g.hexa([[[c + s * i * .28 + u * j * .19 + n * k for k in (-.09, .07)] for j in (-1, 1)] for i in (-1, 1)], D)
    g.quad(c + n * .073, .46, .29, "lamp", n=n)


def bogie(g, x, z):
    """Wózek jezdny pod nogą: belka wahliwa, cztery koła, silniki, zderzaki."""
    g.box(x - .62, x + .62, .92, 1.22, z - .3, z + .3, S)
    g.rod((x, 1.32, z - .42), (x, 1.32, z + .42), .13, D, 14)
    for s in (-1, 1):
        plate(g, x, 1.35, z + s * .33, .6, .5, .06)
    for q in (-.44, .44):
        for s in (-1, 1):
            g.box(x + q - .36, x + q + .36, .3, .86, *sorted((z + s * .13, z + s * .22)), S)
        g.rod((x + q, .9, z - .25), (x + q, .9, z + .25), .07, D, 10)
        for e in (-.17, .17):
            F.lathe(g, (x + q + e, .30, z - .11), V(0, 0, 1), [(0, 0), (.2, 0), (.2, .035), (.165, .045), (.165, .175), (.2, .185), (.2, .22), (0, .22)], L, 18)
            for s in (-1, 1):
                g.cyl(x + q + e, .30, z + s * .22, z + s * .27, .07, D, 10, axis="z")
        g.rod((x + q, .62, z - .24), (x + q, .62, z - .66), .13, "blue", 14)      # silnik z żebrami
        for k in range(4):
            g.rod((x + q, .62, z - .32 - k * .08), (x + q, .62, z - .345 - k * .08), .15, "blue", 14)
        g.bx(x + q, .74, z - .45, .14, .1, .16, D)
    for s in (-1, 1):
        g.rod((x + s * .78, .55, z), (x + s * .92, .55, z), .1, "rubber", 12)
        g.box(*sorted((x + s * .72, x + s * .8)), .4, .7, z - .16, z + .16, "yellow")


def leg(g, x, z):
    beam(g, (x, 1.55, z), (x, H - .5, z), .84, .84, bev=.07)
    g.bx(x, 1.42, z, 1.1, .1, 1.0, S)
    for y in (6.0, 12.0, 18.0):         # styk montażowy: kołnierze i śruby
        for q in (-.05, .05):
            g.bx(x, y + 1.3 + q - .04, z, 1.02, .08, 1.02, S)
        for s in (-1, 1):
            for k in (-.36, -.12, .12, .36):
                for p in ((x + k, z + s * .465), (x + s * .465, z + k)):
                    g.rod((p[0], y + 1.17, p[1]), (p[0], y + 1.43, p[1]), .026, L, 5)
    g.box(x - .43, x + .43, 1.7, 2.05, z - .43, z + .43, "yellow")   # pas ostrzegawczy
    g.box(x - .432, x + .432, 2.05, 2.4, z - .432, z + .432, "black")
    g.box(x - .43, x + .43, 2.4, 2.75, z - .43, z + .43, "yellow")


def brace(g, a, b, r=.17):
    """Rura stężenia z blachami węzłowymi na końcach."""
    a, b = V(*a), V(*b)
    d = unit(b - a)
    g.rod(a, b, r, S, 12)
    for p, s in ((a, 1), (b, -1)):
        c = p + d * s * .55
        n = V(1, 0, 0) if abs(d[0]) < .1 else V(0, 0, 1)
        t = np.cross(d, n)
        g.hexa([[[p + d * s * i * .95 + t * j * (.42 - .2 * i) + n * k * .035 for k in (-1, 1)] for j in (-1, 1)] for i in (0, 1)], S)
        for i in (-.18, .18):
            for k in (-1, 1):
                q = c + d * i + t * .25
                g.rod(q + n * k * .03, q + n * k * .065, .035, L, 6)


def suwnica(name):
    g = Decor(name)
    for z in (-1.0, -7.8):       # szyny z odbojami na końcach
        g.box(-4.5, 4.5, .02, .05, z - .16, z + .16, D)
        g.box(-4.5, 4.5, .05, .13, z - .04, z + .04, L)
        for x in np.arange(-4.2, 4.3, .7):
            for s in (-1, 1):
                g.bx(x, .05, z + s * .1, .1, .04, .07, D)
        for x in (-3.8, 3.8):
            bogie(g, x, z)
            leg(g, x, z)
    for x in (-3.8, 3.8):        # ramy boczne
        beam(g, (x, 6.0, -1.3), (x, 6.0, -7.5), .6, .8)
        beam(g, (x, H, -.55), (x, H, -8.25), .9, 1.1, bev=.07)
        brace(g, (x, 6.4, -7.3), (x, 14.6, -1.4))
        brace(g, (x, 15.4, -1.4), (x, H - .6, -7.3))
        beam(g, (x, 15.0, -1.3), (x, 15.0, -7.5), .4, .5)
    for z in (-1.0, -7.8):       # ramy wzdłuż nabrzeża
        beam(g, (-3.4, H, z), (3.4, H, z), .9, 1.1, bev=.07)
        beam(g, (-3.4, 6.0, z), (3.4, 6.0, z), .6, .8)
        for s in (-1, 1):
            brace(g, (s * 3.4, 17.4, z), (0, H - .6, z), .14)
    for z in (-1.0, -7.8):       # siodła pod wysięgnik
        for x in (-1.6, 1.6):
            g.box(x - .3, x + .3, H + .5, B - .2, z - .35, z + .35, S)
            for s in (-1, 1):
                g.poly([V(x + s * .3, H + .55, z), V(x + s * .95, H + .55, z), V(x + s * .3, B - .35, z)], S, V(0, 0, 1))
                g.poly([V(x + s * .3, H + .55, z), V(x + s * .95, H + .55, z), V(x + s * .3, B - .35, z)], S, V(0, 0, -1))

    # --- wysięgnik: kratownica trójkątna, dolne pasy z półką jezdną dla wózka ---
    T0, T1, n = -8.0, Z1 - 2.0, 16
    top = lambda z: V(0, B + 2.3 - max(0.0, (z - 20) / (T1 - 20)) * 1.1, z)
    for s in (-1, 1):
        beam(g, (s * 1.6, B, Z0), (s * 1.6, B, Z1), .34, .46)
        g.box(*sorted((s * 1.14, s * 1.6)), B - .28, B - .22, Z0 + 5, Z1 - .3, L)
    dz = (T1 - T0) / n
    for i in range(n + 1):
        z = T0 + dz * i
        g.rod((-1.5, B, z), (1.5, B, z), .09, S, 8)
        if i == n:
            break
        g.rod(top(z), top(z + dz), .16, S, 10)
        g.rod((-1.5 if i % 2 else 1.5, B, z), (1.5 if i % 2 else -1.5, B, z + dz), .06, S, 6)
        for s in (-1, 1):
            g.rod((s * 1.6, B + .2, z), top(z + dz / 2), .085, S, 8)
            g.rod(top(z + dz / 2), (s * 1.6, B + .2, z + dz), .085, S, 8)
            g.bx(s * 1.6, B + .2, z, .06, .3, .5, S)
        g.bx(0, float(top(z + dz / 2)[1]) - .3, z + dz / 2, .07, .36, .7, S)
    for s in (-1, 1):
        g.rod((s * 1.6, B + .2, T1), top(T1), .1, S, 8)
        g.rod((s * 1.6, B + .2, T0), top(T0), .1, S, 8)
    beam(g, (-1.8, B, Z1), (1.8, B, Z1), .4, .5)
    for x in (-1.3, 1.3):         # odboje wózka
        g.rod((x, B - .5, Z1 - .2), (x, B - .5, Z1 - .75), .1, "rubber", 10)
        g.bx(x, B - .7, Z1 - .15, .3, .5, .12, "yellow")
    # pomost z barierką po prawej stronie wysięgnika
    g.box(1.85, 2.65, B + .1, B + .15, T0, Z1 - .2, D)
    for z in np.arange(T0 + .6, Z1, 2.4):
        g.bar((1.7, B - .1, z), (2.6, B + .07, z), .08, S)
    rail(g, [(2.62, B + .15, T0), (2.62, B + .15, Z1 - .25), (1.85, B + .15, Z1 - .25)])
    # liny wciągarki: maszynownia -> krążki na końcu wysięgnika, wózek jest do nich przypięty
    for x in (-.55, -.3, .3, .55):
        g.rod((x, B - .72, Z0 + 6.6), (x, B - .72, Z1 - .9), .022, "black", 4)
        g.rod((x, B + .75, -9.4), (x, B - .72, Z0 + 6.6), .022, "black", 4)
        sheave(g, (x, B - .5, Z1 - .9), .24, .1)
    g.box(-.75, .75, B - .56, B - .44, Z1 - .95, Z1 - .85, D)
    for s in (-1, 1):
        g.box(*sorted((s * .7, s * .76)), B - .6, B - .1, Z1 - 1.1, Z1 - .15, D)

    # --- pylon i odciągi ---
    A = 38.0
    for s in (-1, 1):
        beam(g, (s * 3.0, H + .5, -1.2), (s * .95, A, -3.2), .55, .6)
        brace(g, (s * 2.6, H + .5, -7.7), (s * .95, A - .4, -3.4), .2)
        for z, y in ((13.0, B + .2), (30.0, B + .2)):
            p, q = V(s * .95, A - .1, -3.0), V(s * 1.6, y, z)
            g.rod(p, q, .055, D, 6)
            d = unit(q - p)
            g.rod(q - d * 2.2, q - d * 1.2, .1, L, 8)            # napinacz
            g.box(s * 1.6 - .05, s * 1.6 + .05, B + .15, B + .55, z - .25, z + .25, S)
        g.rod((s * .95, A - .1, -3.4), (s * 1.6, B + .2, -15.4), .055, D, 6)
        g.box(s * 1.6 - .05, s * 1.6 + .05, B + .15, B + .5, -15.65, -15.15, S)
    beam(g, (-1.5, A, -3.2), (1.5, A, -3.2), .6, .6)
    for y in (28.6, 32.6):
        w = 3.0 - 2.05 * (y - H - .5) / (A - H - .5)
        beam(g, (-w, y, -1.2 - 2 * (y - H - .5) / (A - H - .5)), (w, y, -1.2 - 2 * (y - H - .5) / (A - H - .5)), .3, .3)
    g.box(-1.6, 1.6, A + .3, A + .35, -4.1, -2.4, D)
    rail(g, [(-1.55, A + .35, -4.05), (1.55, A + .35, -4.05), (1.55, A + .35, -2.45), (-1.55, A + .35, -2.45), (-1.55, A + .35, -4.05)], step=1.6)
    for p in ((0, A + .35, -3.2), (0, B + .25, Z1)):              # światła przeszkodowe
        g.rod(p, V(*p) + V(0, 1.5, 0), .035, D, 5)
        F.lathe(g, V(*p) + V(0, 1.5, 0), V(0, 1, 0), [(.12, 0), (.12, .05), (.1, .05), (.1, .22), (.05, .29), (0, .3)], "red", 12)

    # --- maszynownia ---
    y0, y1 = B + .3, B + 3.7
    x, za, zb = 3.0, -15.3, -9.6
    for z in np.arange(za + .2, zb, 1.05):
        g.bar((-3.7, y0 - .12, z), (3.7, y0 - .12, z), .16, S)
    g.box(-3.75, 3.75, y0 - .04, y0 + .02, za - .75, zb + .75, D)
    rail(g, [(-3.7, y0, zb + .7), (-3.7, y0, za - .7), (3.7, y0, za - .7), (3.7, y0, zb + .7)], step=1.7)
    g.box(-x, x, y0, y1, za, zb, "metal_light")
    for q in np.arange(-x + .25, x, .5):          # żebra blachy
        for z, s in ((za, -1), (zb, 1)):
            if abs(q) > .8 or s < 0:
                g.box(q - .06, q + .06, y0 + .1, y1 - .1, *sorted((z, z + s * .05)), "metal_light")
    for q in np.arange(za + .25, zb, .5):
        for s in (-1, 1):
            if not (s > 0 and -11.4 < q < -10.2):
                g.box(*sorted((s * x, s * (x + .05))), y0 + .1, y1 - .1, q - .06, q + .06, "metal_light")
    g.box(-x - .2, x + .2, y1, y1 + .12, za - .2, zb + .2, D)
    g.box(-x - .1, x + .1, y1 + .12, y1 + .22, za - .1, zb + .1, "zinc")
    g.quad((0, y1 - .85, za - .07), 5.4, .675, "sign_ind", .3, (0, 0, -1))
    for s in (-1, 1):
        g.quad((s * (x + .07), y1 - .7, -13.4), 3.2, .4, "sign_ind", .3, (s, 0, 0))
    g.box(x, x + .06, y0 + .05, y0 + 2.15, -11.3, -10.35, D)      # drzwi
    g.box(x + .05, x + .09, y0 + .12, y0 + 2.08, -11.22, -10.43, "blue")
    g.rod((x + .16, y0 + 1.0, -10.6), (x + .16, y0 + 1.25, -10.6), .018, L, 5)
    lab(g, (x + .1, y0 + 1.6, -10.83), .34, .34, "voltage", (1, 0, 0))
    for z in (-14.6, -12.6):                                      # czerpnie
        g.box(-x - .1, -x, y0 + .7, y0 + 1.7, z, z + 1.3, D)
        for k in range(6):
            g.box(-x - .15, -x - .08, y0 + .8 + k * .15, y0 + .86 + k * .15, z + .08, z + 1.22, L)
    g.box(-.8, .8, B + .4, B + 1.15, zb - .01, zb + .06, "black")   # wylot lin
    for q in (-1.6, 1.6):                                         # wentylatory dachowe
        F.lathe(g, (q, y1 + .2, -12.6), V(0, 1, 0), [(.42, 0), (.42, .3), (.62, .34), (.62, .42), (.2, .6), (0, .62)], "zinc", 18)

    # --- wejście: drabiny z koszem i podesty przy tylnej nodze ---
    lx = -3.0
    stops = [(1.2, 6.4), (6.45, 15.2), (15.25, H + .5)]
    g.box(lx - .45, lx + .45, 1.16, 1.2, -8.75, -7.95, D)
    for y in (.45, .8):
        g.box(lx - .35, lx + .35, y - .03, y, -8.95, -8.7, D)
    for s in (-.4, .4):
        g.bar((lx + s, .04, -8.9), (lx + s, 1.18, -8.72), .05, "yellow")
    g.bar((lx - .4, 1.12, -8.0), (-3.5, 1.6, -7.9), .08, S)
    for i, (a, b) in enumerate(stops):
        q = lx + (.0 if i % 2 == 0 else 1.25)
        ladder(g, q, -8.32, a, b)
        for y in np.arange(a + 1.6, b, 3.4):      # mocowanie drabiny do nogi
            g.bar((q, y, -8.32), (-3.45, y, -8.1), .05, S)
        if i < 2:
            g.box(lx - .6, lx + 1.9, b - .02, b + .04, -9.35, -8.1, D)
            for k in (lx - .5, lx + 1.8):
                g.bar((k, b - .05, -9.25), (k, b - .9, -8.0), .07, S)
            rail(g, [(lx - .57, b + .04, -8.15), (lx - .57, b + .04, -9.32), (lx + 1.87, b + .04, -9.32), (lx + 1.87, b + .04, -8.15)], step=1.3)
    # galeria na wierzchu ramy i drabina na wysięgnik
    g.box(-4.4, 4.4, H + .55, H + .6, -9.2, -8.25, D)
    for k in (-4.2, -1.4, 1.4, 4.2):
        g.bar((k, H + .5, -9.1), (k, H - .3, -8.2), .09, S)
    rail(g, [(-4.35, H + .6, -8.3), (-4.35, H + .6, -9.15), (lx - .5, H + .6, -9.15)])
    rail(g, [(lx + .5, H + .6, -9.15), (4.35, H + .6, -9.15), (4.35, H + .6, -8.3)])
    for s in (-.23, .23):
        g.rod((2.95 + s, H + .6, -8.5), (2.95 + s, y0 + 1.0, -8.5), .028, "yellow", 4)
    for y in np.arange(H + .9, y0, .33):
        g.rod((2.72, y, -8.5), (3.18, y, -8.5), .016, "yellow", 4)

    # --- zasilanie: bęben kablowy przy nodze nad wodą, kabel do gniazda w nabrzeżu ---
    c = V(3.8, 3.6, -.08)
    F.lathe(g, c + V(0, 0, -.14), V(0, 0, 1), [(0, 0), (.95, 0), (.95, .04), (.4, .04), (.4, .30), (.95, .30), (.95, .34), (0, .34)], S, 26)
    F.lathe(g, c + V(0, 0, -.09), V(0, 0, 1), [(.4, 0), (.78, .02), (.8, .12), (.78, .22), (.4, .24)], "black", 24)
    for i in range(8):
        a = math.tau * i / 8
        g.rod(c + V(0, 0, .22), c + V(math.cos(a) * .92, math.sin(a) * .92, .22), .03, D, 4)
    g.box(3.6, 4.0, 3.4, 3.8, -.62, -.2, D)
    F.sweep(g, [c + V(-.79, 0, .03), c + V(-.79, -3.2, .03), V(2.2, .1, -.11)], .045, "black", 7, .3)
    g.box(1.85, 2.35, .02, .3, -.3, .08, "yellow")
    # rozdzielnia na nodze z rurą kablową aż do maszynowni
    g.bx(3.8, 1.6, -8.42, .7, 1.2, .36, L)
    g.box(3.47, 4.13, 1.66, 2.74, -8.64, -8.6, L)
    g.bx(3.8, 2.8, -8.44, .8, .05, .46, D)
    g.rod((4.05, 2.1, -8.68), (4.05, 2.35, -8.68), .02, D, 5)
    lab(g, (3.72, 2.35, -8.645), .32, .32, "voltage", (0, 0, -1))
    lab(g, (3.72, 1.95, -8.645), .32, .2, "plate", (0, 0, -1))
    F.sweep(g, [V(3.8, 2.8, -8.4), V(3.8, H - .3, -8.4), V(3.8, H - .3, -9.35), V(3.8, y0 - .02, -9.35)], .06, L, 8, .18)
    for y in np.arange(4.0, H - 1, 2.5):
        g.box(3.68, 3.92, y, y + .07, -8.47, -8.2, D)
    for xx, nm in ((-3.8, "clear"), (3.8, "nofun")):
        lab(g, (xx, 3.6, -8.225), .6, .6, nm, (0, 0, -1))
    for xx in (-2.4, 0, 2.4):          # naświetlacze placu i nabrzeża
        flood(g, xx, 5.3, -8.2, (0, -.8, -.6))
        flood(g, xx, 5.3, -.6, (0, -.8, .6))
    for z in (4.0, 12.0, 20.0, 28.0):
        flood(g, -1.95, B - .5, z, (0, -1, .15))
    g.hit = [-4.5, 4.5, 0, 24, -9, 0]
    return g


def wozek(name):
    """Wózek suwnicy: rama na rolkach, wciągarki, kabina operatora, cztery liny i chwytak kontenerowy."""
    g = Decor(name)
    f = B - 1.15
    for s in (-1, 1):
        beam(g, (s * 1.3, f, -2.1), (s * 1.3, f, 2.1), .22, .34, D)
        for z in (-1.8, 1.8):
            g.box(s * 1.3 - .05, s * 1.3 + .05, f + .1, B - .1, z - .2, z + .2, D)
            g.rod((s * 1.18, B - .08, z), (s * 1.38, B - .08, z), .14, L, 14)
    for z in (-2.0, -.7, .7, 2.0):
        beam(g, (-1.25, f, z), (1.25, f, z), .2, .28, D)
    for s in (-1, 1):
        g.box(s * .42 - .2, s * .42 + .2, B - .78, B - .66, -.14, .14, "yellow")     # zacisk lin wysięgnika
        g.bar((s * .42, f + .1, 0), (s * .42, B - .75, 0), .1, D)
    beam(g, (-1.25, f, 0), (1.25, f, 0), .16, .2, D)
    y = 14.0                                            # chwytak
    for x in (-.75, .75):
        for z in (-.7, .7):
            sheave(g, (x, f - .02, z), .26, .14)
            sheave(g, (x, y + 1.0, z * .5), .2, .12)
            for s in (-1, 1):
                g.rod((x + .02 * s, f - .02, z + s * .24), (x + .02 * s, y + 1.0, z * .5 + s * .18), .024, "black", 4)
    g.box(-1.15, 1.15, y + .72, y + .9, -.55, .55, "yellow")
    for x in (-.75, .75):
        for s in (-1, 1):
            g.box(x + s * .1 - .02, x + s * .1 + .02, y + .85, y + 1.12, -.5, .5, "yellow")
    for x in (-.95, .95):
        for z in (-.4, .4):
            g.rod((x, y + .4, z), (x, y + .75, z), .06, D, 8)
    g.box(-1.3, 1.3, y + .12, y + .42, -.5, .5, "yellow")
    for z in (-.3, .3):
        g.box(-2.4, 2.4, y + .16, y + .36, z - .1, z + .1, D)
    for s in (-1, 1):
        g.box(*sorted((s * 2.26, s * 2.48)), y + .08, y + .38, -1.13, 1.13, "yellow")
        for z in (-1.02, 1.02):
            g.bx(s * 2.36, y + .02, z, .2, .1, .2, D)
            g.rod((s * 2.36, y - .1, z), (s * 2.36, y + .04, z), .045, L, 8)
            g.hexa([[[V(s * (2.44 + .12 * (1 - j)) + i * .02 * s, y - .28 + j * .5, z + k * .12) for k in (-1, 1)] for j in (0, 1)] for i in (0, 1)], "red")
    g.rod((-.5, y + .42, 0), (-.5, y + .6, 0), .2, D, 14)
    F.sweep(g, [V(0, f - .1, .25), V(0, y + .9, .12)], .05, "black", 7)       # kabel sterowniczy
    # kabina operatora od strony lądu
    a, b, lo, hi = -4.0, -2.35, f - 2.6, f - .35
    for x in (-.7, .7):
        for z in (a + .3, b - .2):
            g.box(x - .05, x + .05, hi, f, z - .05, z + .05, D)
    beam(g, (-.7, f, -2.1), (-.7, f, a), .14, .2, D)
    beam(g, (.7, f, -2.1), (.7, f, a), .14, .2, D)
    g.box(-1.0, 1.0, hi - .1, hi, a, b, "white")
    g.box(-1.0, 1.0, lo, lo + .1, a, b, D)
    g.box(-1.0, 1.0, lo + .1, hi - .1, a, a + .06, "white")
    pane = [(0, 0), (1, 0), (1, 1), (0, 1)]
    g.poly([V(-.93, lo + .7, b - .03), V(.93, lo + .7, b - .03), V(.93, hi - .15, b - .03), V(-.93, hi - .15, b - .03)], "glass_curtain", V(0, 0, 1), rnd=.4, uv2=pane)
    for s in (-1, 1):
        g.poly([V(s * .97, lo + .7, a + .1), V(s * .97, lo + .7, b - .08), V(s * .97, hi - .15, b - .08), V(s * .97, hi - .15, a + .1)], "glass_curtain", V(s, 0, 0), rnd=.4, uv2=pane)
        g.box(*sorted((s * .94, s * 1.0)), lo + .1, lo + .72, a, b, "white")
        for z in (a + .05, b - .05):
            g.box(s * .97 - .05, s * .97 + .05, lo, hi, z - .05, z + .05, "white")
    g.box(-1.0, 1.0, lo + .1, lo + .72, b - .06, b, "white")
    lab(g, (0, lo + .4, b + .004), .4, .4, "dave")
    g.rod((.6, lo + .72, b + .04), (.1, hi - .5, b + .04), .014, "black", 4)
    g.bx(.3, hi, a + .7, .8, .26, .6, L)
    g.box(-1.75, -1.0, lo + .04, lo + .1, a, b, D)      # podest przy drzwiach
    rail(g, [(-1.05, lo + .1, a + .02), (-1.72, lo + .1, a + .02), (-1.72, lo + .1, b - .02), (-1.05, lo + .1, b - .02)], step=1.2)
    for s in (-.23, .23):
        g.rod((-1.5 + s, lo + .1, a + .12), (-1.5 + s, f + .15, a + .12), .025, "yellow", 4)
    for q in np.arange(lo + .4, f, .33):
        g.rod((-1.73, q, a + .12), (-1.27, q, a + .12), .015, "yellow", 4)
    beam(g, (-1.6, f, a + .12), (-.7, f, a + .12), .1, .12, D)
    for s in (-1, 1):
        flood(g, s * 1.3, f - .5, 1.6, (0, -1, .1))
    g.hit = [-1, 1, y, B, -1, 1]
    return g


def poler(name):
    """Żeliwny poler cumowniczy na płycie z kotwami."""
    g = Decor(name)
    F.lathe(g, (0, 0, 0), V(0, 1, 0), [(.34, 0), (.34, .05), (.24, .06), (.17, .12), (.15, .22), (.15, .34), (.19, .40), (.27, .44), (.28, .50), (.24, .56), (.1, .59), (0, .6)], D, 20)
    for i in range(6):
        a = math.tau * (i + .5) / 6
        g.rod((math.cos(a) * .285, .04, math.sin(a) * .285), (math.cos(a) * .285, .085, math.sin(a) * .285), .028, L, 6)
    for s in (-1, 1):
        g.rod((s * .12, .49, 0), (s * .4, .52, 0), .055, D, 12)
        g.ball((s * .4, .52, 0), .07, D)
    F.lathe(g, (0, .0, 0), V(0, 1, 0), [(.152, .23), (.156, .23), (.156, .32), (.152, .32)], "yellow", 20)
    return g


def odbojnica(name):
    """Gumowa odbojnica na ścianie nabrzeża (początek na górnej krawędzi, +Z = woda)."""
    g = Decor(name)
    for x in (-.55, .55):
        F.lathe(g, (x, -.62, 0), V(0, 0, 1), [(.36, 0), (.36, .05), (.27, .1), (.25, .3), (.3, .36), (.3, .4), (0, .4)], "rubber", 18)
    g.box(-1.0, 1.0, -1.25, -.02, .4, .5, D)
    for x in (-.66, 0, .66):
        g.box(x - .3, x + .3, -1.2, -.07, .5, .55, "black")
        for y in (-1.05, -.22):
            g.rod((x, y, .53), (x, y, .57), .035, L, 6)
    for s in (-1, 1):          # łańcuchy do krawędzi
        a, b = V(s * .85, -.1, .42), V(s * 1.15, .03, .02)
        for i in range(6):
            p, q = a + (b - a) * i / 6, a + (b - a) * (i + 1) / 6
            g.bar(p, q, .05 if i % 2 else .028, D)
        g.box(s * 1.15 - .1, s * 1.15 + .1, .0, .05, -.18, .04, D)
    return g


MODELS = [("suwnica", suwnica, "flat"), ("suwnica_wozek", wozek, "flat"), ("poler", poler, "flat"), ("odbojnica", odbojnica, "flat")]
