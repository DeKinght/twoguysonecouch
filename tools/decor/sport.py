"""Boisko: bramka z siatką, kosz na słupie, trybuna, ławka rezerwowych, tablica wyników, piłkochwyt, piłka nożna.

Kolizje (słupki, obręcz, rzędy trybun) stawia gra - scripts/levels/sports_pitch.gd; wymiary poniżej są z nią uzgodnione.
"""
import math

import numpy as np

from geo import V
from kit import ICO, Decor, unit

L, D, W = "metal_light", "metal_dark", "white"
NET = "neon"          # w materiale roślin (decor_leaf.gdshader) ten slot to siatka: UV2 w oczkach
MESH = .11            # oczko siatki [m]


def net(g, a, b, c, d, nu=1, nv=1, sag=0.0, cell=MESH, slot=NET, out=None, rnd=0.0):
    """Siatka rozpięta na czworoboku a-b-c-d (a->b wszerz, a->d w dół); sag = zwis w stronę `out`."""
    a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
    g.leafy = True
    n = unit(np.cross(b - a, d - a))
    out = n if out is None else unit(np.asarray(out, float))
    U, H = np.linalg.norm(b - a) / cell, np.linalg.norm(d - a) / cell
    P = lambda i, j: (a + (b - a) * i / nu) * (1 - j / nv) + (d + (c - d) * i / nu) * (j / nv) + out * sag * math.sin(math.pi * i / nu) * math.sin(math.pi * j / nv)
    for i in range(nu):
        for j in range(nv):
            g.poly([P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], slot, n, rnd=rnd,
                   uv2=[(U * i / nu, H * j / nv), (U * (i + 1) / nu, H * j / nv), (U * (i + 1) / nu, H * (j + 1) / nv), (U * i / nu, H * (j + 1) / nv)])


def bramka(n):
    """Bramka 3 x 2 m w biało-czerwone pasy; linia bramkowa z = 0, siatka idzie w tył (-Z)."""
    g = Decor(n)
    t, w, h = .08, 1.54, 2.04
    g.crisp = True                             # pasy bez faz między sobą
    for s in (-1, 1):
        for i in range(10):
            g.box(s * w - t / 2, s * w + t / 2, i * .2, (i + 1) * .2, -t / 2, t / 2, "red" if i % 2 else W, skip=("y0", "y1"))
        g.bx(s * w, 0, 0, .2, .015, .2, D)
    g.box(-w - t / 2, -w + .1, 2.0, 2.0 + t, -t / 2, t / 2, W)
    g.box(w - .1, w + t / 2, 2.0, 2.0 + t, -t / 2, t / 2, W)
    k = 14
    for i in range(k):
        x0 = -w + .1 + (2 * w - .2) * i / k
        g.box(x0, x0 + (2 * w - .2) / k, 2.0, 2.0 + t, -t / 2, t / 2, W if i % 2 else "red", skip=("x0", "x1"))
    g.crisp = False
    prof = [V(0, h, -.04), V(0, h - .02, -.62), V(0, h - .16, -.80), V(0, .03, -1.06)]       # boczny pałąk
    for s in (-1, 1):
        o = V(s * w, 0, 0)
        g.path([o + p for p in prof], .022, L, 8)
        g.rod(o + V(0, .03, 0), o + V(0, .03, -1.06), .022, L, 8)
        g.rod(o + V(0, 1.05, -.03), o + V(0, 1.05, -.93), .014, L, 6)
    g.rod((-w, .03, -1.06), (w, .03, -1.06), .022, L, 8)
    g.rod((-w, h - .16, -.80), (w, h - .16, -.80), .016, L, 6)
    q = w - .025
    net(g, (-q, h - .02, -.05), (q, h - .02, -.05), (q, h - .03, -.64), (-q, h - .03, -.64), 8, 2, .05, out=(0, -1, 0))
    net(g, (-q, h - .03, -.64), (q, h - .03, -.64), (q, h - .17, -.785), (-q, h - .17, -.785), 4, 1)
    net(g, (-q, h - .17, -.785), (q, h - .17, -.785), (q, .04, -1.035), (-q, .04, -1.035), 8, 6, .10, out=(0, 0, -1))
    for s in (-1, 1):
        x = s * q
        net(g, (x, h - .02, -.05), (x, h - .03, -.64), (x, 1.05, -.90), (x, 1.05, -.05), 3, 3, .03, out=(s, 0, 0))
        net(g, (x, 1.05, -.05), (x, 1.05, -.90), (x, .04, -1.035), (x, .04, -.05), 3, 3, .03, out=(s, 0, 0))
        for y in (.03, 1.05):
            for i in range(6):         # opaski, na których wisi siatka
                g.rod((x + s * .003, y - .012, -.12 - i * .16), (x + s * .003, y + .03, -.12 - i * .16), .026 if y < .1 else .018, W, 6)
    return g


RIM_Y, RIM_R, REACH = 2.75, .30, 2.15       # obręcz: wysokość, promień, odległość od słupa


def kosz(n):
    """Kosz na wygiętym słupie (słup w środku układu, obręcz w (0, RIM_Y, REACH))."""
    g = Decor(n)
    face = REACH - RIM_R - .13                 # lico tablicy
    g.bx(0, 0, 0, .62, .03, .62, D)
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.cyl(sx * .24, sz * .24, .03, .065, .024, L, 8)
        g.poly([V(sx * .07, .03, 0), V(sx * .22, .03, 0), V(sx * .07, .3, 0)], D, V(0, 0, 1))
        g.poly([V(sx * .07, .03, 0), V(sx * .22, .03, 0), V(sx * .07, .3, 0)], D, V(0, 0, -1))
    curve = [V(0, .03, 0), V(0, 2.25, 0), V(0, 2.62, .10), V(0, 2.90, .34), V(0, 3.05, .68), V(0, 3.10, face - .12)]
    g.path(curve, .075, D, 14)
    g.rod((0, 2.25, .02), (0, 2.80, face - .12), .032, D, 9)
    g.rod((0, 2.98, .55), (0, 2.62, .82), .024, D, 8)
    # owijka na dole, żeby nikt nie wybił zębów
    g.cyl(0, 0, .12, 1.65, .165, "blue", 20)
    for y in (.32, .86, 1.40):
        g.ring((0, y, 0), .166, .012, "black", 20, m=5)
    # tablica
    w, y0, y1 = .82, RIM_Y - .16, RIM_Y + .86
    g.box(-w, w, y0, y1, face - .035, face, W)
    for s in (-1, 1):
        g.box(s * w - .03, s * w + .03, y0 - .03, y1 + .03, face - .055, face + .012, D)
    for y in (y0, y1):
        g.box(-w, w, y - .03, y + .03, face - .055, face + .012, D)
    e, f = face + .0015, face + .004
    for a, b, c, d in ((-.32, .32, RIM_Y + .46, RIM_Y + .52), (-.32, .32, RIM_Y + .02, RIM_Y + .07), (-.32, -.26, RIM_Y + .07, RIM_Y + .46), (.26, .32, RIM_Y + .07, RIM_Y + .46)):
        g.box(a, b, c, d, e - .001, f, "red")
    for s in (-1, 1):                          # rama z tyłu
        g.bar((s * .55, y0 + .1, face - .07), (0, 3.10, face - .13), .035, D)
        g.bar((s * .55, y1 - .1, face - .07), (0, 3.10, face - .13), .035, D)
    g.bx(0, 2.70, face - .11, .22, .5, .08, D)
    # obręcz z łapą i haczykami
    c = V(0, RIM_Y, REACH)
    g.ring(c, RIM_R, .016, "red", 28, m=8)
    g.bx(0, RIM_Y - .075, face + .03, .17, .13, .05, "red")
    for s in (-1, 1):
        g.bar((s * .06, RIM_Y - .01, face + .04), (s * .13, RIM_Y - .005, REACH - RIM_R + .035), .022, "red")
    # siatka: lejek z oczek skośnych
    k, rows = 12, 4
    ring = lambda j: (RIM_R * (1 - .42 * (j / rows) ** .8), RIM_Y - .012 - .44 * j / rows)
    for j in range(rows):
        (r0, y0_), (r1, y1_) = ring(j), ring(j + 1)
        for i in range(k):
            p = lambda q, r, y: c * V(1, 0, 1) + V(math.cos(q * math.tau / k) * r, y, math.sin(q * math.tau / k) * r)
            o = .5 * (j % 2)
            for d in (-.5, .5):
                g.rod(p(i + o, r0, y0_), p(i + o + d, r1, y1_), .0065, W, 4)
    g.hit = [-.17, .17, 0, 2.3, -.17, .17]
    return g


ROW_D, ROW_H, ROW_Y, ROWS, HALF = .72, .36, .24, 3, 2.45     # trybuna: rząd, stopień, najniższy podest, rzędy, pół długości


def trybuna(n):
    """Trybuna: 3 rzędy po 8 krzesełek, schodki środkiem, z tyłu barierka. Przód (boisko) z = 0, rzędy idą w tył (-Z)."""
    g = Decor(n)
    rng = g.rng
    ais = .40
    for k in range(ROWS):
        y, z0, z1 = ROW_Y + k * ROW_H, -k * ROW_D, -(k + 1) * ROW_D
        for i in range(4):                     # podest z desek
            a = z0 - i * ROW_D / 4 - .008
            g.box(-HALF, HALF, y - .035, y, a - ROW_D / 4 + .016, a, "wood")
        g.box(-HALF, HALF, y - .10, y - .035, z0 - .045, z0 - .01, L)
        if k:                                  # deska podstopnicowa
            g.box(-HALF, HALF, y - ROW_H + .015, y - .10, z0 - .035, z0 - .015, "wood_dark")
        for s in (-1, 1):
            for i in range(4):
                x = s * (ais + .27 + i * .5)
                seat(g, x, y, z0 - .47, "yellow" if rng.random() < .10 else ("white" if (k == 1 and i in (1, 2)) else "blue"))
            g.rod((s * (ais + .05), y + .30, z0 - .46), (s * (HALF - .03), y + .30, z0 - .46), .02, D, 7)       # belka pod krzesełkami
            for x in (ais + .12, ais + 1.05, HALF - .1):
                g.rod((s * x, y, z0 - .46), (s * x, y + .30, z0 - .46), .018, D, 7)
        # pół stopnia w przejściu
        yy = y - (ROW_H / 2 if k else ROW_Y / 2)
        zz = z0
        if k:
            g.box(-ais, ais, yy - .035, yy, zz, zz + .27, "wood")
            for s in (-1, 1):
                g.box(s * ais - .02, s * ais + .02, y - ROW_H, yy, zz, zz + .25, D)
        else:
            g.box(-ais, ais, yy - .035, yy, .01, .28, "wood")
            for s in (-1, 1):
                g.box(s * ais - .02, s * ais + .02, 0, yy - .035, .02, .26, D)
    back, top = -ROWS * ROW_D, ROW_Y + (ROWS - 1) * ROW_H
    # stelaż
    for x in (-HALF + .06, -.85, .85, HALF - .06):
        for k in range(ROWS + 1):
            z = -k * ROW_D - (.03 if k == 0 else -.03 if k == ROWS else 0)
            y = ROW_Y + min(k, ROWS - 1) * ROW_H - .04
            g.rod((x, 0, z), (x, y, z), .024, L, 7)
            g.bx(x, 0, z, .12, .012, .12, D)
        g.rod((x, .06, -.05), (x, top - .06, back + .06), .018, L, 6)
        g.rod((x, .06, back + .05), (x, ROW_Y + ROW_H * .6, -ROW_D), .018, L, 6)
    for a, b in ((-HALF + .06, -.85), (-.85, .85), (.85, HALF - .06)):
        g.rod((a, .08, back + .03), (b, top - .1, back + .03), .016, L, 6)
        g.rod((a, top - .1, back + .03), (b, .08, back + .03), .016, L, 6)
    # barierki
    for i in range(7):
        x = -HALF + .04 + (2 * HALF - .08) * i / 6
        g.rod((x, top - .06, back + .02), (x, top + 1.0, back + .02), .02, D, 7)
    for h in (.12, 1.0):
        g.rod((-HALF + .04, top + h, back + .02), (HALF - .04, top + h, back + .02), .022, D, 8)
    for i in range(30):
        x = -HALF + .04 + (2 * HALF - .08) * (i + .5) / 30
        g.rod((x, top + .12, back + .02), (x, top + 1.0, back + .02), .009, D, 5)
    for s in (-1, 1):
        x = s * (HALF - .02)
        a, b = V(x, ROW_Y + .82, -.06), V(x, top + 1.0, back + .02)
        g.rod(a, b, .02, D, 7)
        g.rod(a, V(x, ROW_Y - .04, -.06), .02, D, 7)
        g.rod(a - V(0, .42, 0), b - V(0, .5, 0), .014, D, 6)
        g.rod(V(x, ROW_Y + ROW_H - .04, -ROW_D - .02), V(x, ROW_Y + ROW_H * 1.02 + .78, -ROW_D - .02), .016, D, 6)
    g.hit = [-HALF, HALF, 0, top, back, 0]
    return g


def seat(g, x, y, z, color):
    """Plastikowe krzesełko stadionowe: miska i oparcie."""
    w, d = .43, .40
    g.box(x - w / 2, x + w / 2, y + .315, y + .345, z - d / 2 + .02, z + d / 2, color)
    for s in (-1, 1):
        g.box(x + s * (w / 2 - .02) - .018, x + s * (w / 2 - .02) + .018, y + .345, y + .375, z - d / 2 + .03, z + d / 2 - .03, color)
    a, b = V(x, y + .335, z - d / 2 + .035), V(x, y + .66, z - d / 2 - .045)
    u, t = V(w / 2, 0, 0), unit(np.cross(V(1, 0, 0), b - a)) * .014
    c = [[[a - u - t, a - u + t], [b - u * .94 - t, b - u * .94 + t]], [[a + u - t, a + u + t], [b + u * .94 - t, b + u * .94 + t]]]
    g.hexa(c, color)


def rezerwowi(n):
    """Ławka rezerwowych pod daszkiem, 2,9 m; przód (boisko) +Z."""
    g = Decor(n)
    w = 1.45
    prof = [V(0, 0, -.52), V(0, 1.35, -.52), V(0, 1.72, -.40), V(0, 1.90, -.10), V(0, 1.93, .42)]
    for x in (-w, 0, w):
        g.path([p + V(x, 0, 0) for p in prof], .028, L, 8)
        if x:
            g.rod((x, .03, -.52), (x, .03, .42), .026, L, 8)
            g.rod((x, .03, .22), (x, 1.90, .22), .022, L, 8)
            for y0, y1 in ((.10, .92), (.98, 1.62)):
                g.box(x - .008, x + .008, y0, y1, -.47, .19, "blue")
    for a, b in zip(prof, prof[1:]):
        o = unit(np.cross(V(1, 0, 0), b - a))
        if o[1] < 0 or o[2] > .5:
            o = -o
        lo = .10 if a[1] < .1 else 0
        p, q = a + V(0, lo, 0) + o * .032, b + o * .032
        for e, slot in ((1, "blue"), (-1, "white")):
            g.poly([p - V(w + .05, 0, 0), p + V(w + .05, 0, 0), q + V(w + .05, 0, 0), q - V(w + .05, 0, 0)], slot, o * e)
    g.rod((-w - .05, 1.93, .42), (w + .05, 1.93, .42), .024, L, 8)
    g.rod((-w, .30, -.16), (w, .30, -.16), .022, D, 7)
    for x in (-1.2, 0, 1.2):
        g.rod((x, 0, -.16), (x, .30, -.16), .02, D, 7)
        g.bx(x, 0, -.16, .14, .012, .14, D)
    for i in range(5):
        seat(g, (i - 2) * .54, 0, -.16, "red" if i != 3 else "yellow")
    g.cyl(.95, .30, 0, .20, .034, "blue", 9)                                     # bidon i ręcznik, który został po meczu
    g.cyl(.95, .30, .20, .235, .018, W, 8)
    g.box(-1.33, -.95, .347, .362, -.32, .06, W)
    g.box(-1.33, -.95, .10, .35, .06, .075, W)
    return g


BOARD = (2.3, 1.05, 1.55)                  # tablica wyników: szer., wys., spód


def tablica(n):
    """Tablica wyników na dwóch słupach; cyfry i napisy dokłada gra."""
    g = Decor(n)
    w, h, y = BOARD[0] / 2, BOARD[1], BOARD[2]
    for s in (-1, 1):
        g.rod((s * .85, 0, -.06), (s * .85, y + h, -.06), .045, D, 10)
        g.bx(s * .85, 0, -.06, .26, .02, .26, D)
        g.bar((s * .85, .05, -.55), (s * .85, y, -.08), .05, D)
        g.box(s * w - .035, s * w + .035, y - .035, y + h + .035, -.04, .075, "yellow")
        g.box(*sorted((s * .20, s * (w - .16))), y + .14, y + .72, .047, .052, D)       # pola na cyfry
    for v in (y, y + h):
        g.box(-w, w, v - .035, v + .035, -.04, .075, "yellow")
    g.box(-w, w, y, y + h, -.03, .045, "black")
    for i in range(3):                                                          # daszek z lampkami
        g.bar(((i - 1) * .8, y + h + .03, .0), ((i - 1) * .8, y + h + .16, .26), .03, D)
        g.cyl((i - 1) * .8, .28, y + h + .12, y + h + .19, .06, D, 10, r1=.035)
        g.cyl((i - 1) * .8, .28, y + h + .112, y + h + .12, .05, "lamp", 10)
    g.hit = [-w, w, 0, y + h, -.12, .08]
    return g


CATCH = (9.6, 3.6)                         # piłkochwyt: szerokość, wysokość


def pilkochwyt(n):
    """Wysoka siatka za bramką: cztery słupy, linki i siatka; płaszczyzna z = 0."""
    g = Decor(n)
    w, h = CATCH[0] / 2, CATCH[1]
    for i in range(4):
        x = -w + CATCH[0] * i / 3
        g.rod((x, 0, 0), (x, h, 0), .04, D, 10)
        g.cyl(x, 0, h, h + .03, .05, D, 10)
        g.cyl(x, 0, 0, .10, .13, "concrete", 12)
    for s in (-1, 1):
        g.rod((s * w, 0, -.9), (s * w, h * .72, -.02), .024, D, 8)
        g.cyl(s * w, -.9, 0, .08, .10, "concrete", 10)
    for y in (.12, h * .5, h - .04):
        g.rod((-w, y, .0), (w, y, .0), .007, L, 4)
    for i in range(3):
        a, b = -w + CATCH[0] * i / 3, -w + CATCH[0] * (i + 1) / 3
        net(g, (a, h - .04, .012), (b, h - .04, .012), (b, .12, .012), (a, .12, .012), 6, 4, .07, .12, out=(0, 0, -1), rnd=.9)
    g.hit = [-w, w, 0, h, -.06, .06]
    return g


BALL_R = .14


def pilka(n):
    """Piłka nożna (ścięty dwudziestościan: 12 czarnych pięciokątów, 20 białych sześciokątów), środek w (0, 0, 0)."""
    g = Decor(n)
    v, f = ICO[0]
    t0 = .345

    def tri(a, b, c, slot, deep=1):
        if deep:
            m = [unit(p + q) for p, q in ((a, b), (b, c), (c, a))]
            for q in ((a, m[0], m[2]), (b, m[1], m[0]), (c, m[2], m[1]), tuple(m)):
                tri(*q, slot, deep - 1)
            return
        g.poly([p * BALL_R for p in (a, b, c)], slot, a + b + c, normals=[a, b, c])
    for face in f:
        A = [v[i] for i in face]
        cut = {}
        for i in range(3):
            for j in range(3):
                if i != j:
                    cut[i, j] = unit(A[i] + (A[j] - A[i]) * t0)
        for i in range(3):
            j, k = (i + 1) % 3, (i + 2) % 3
            tri(A[i], cut[i, j], cut[i, k], "black")
            c = unit(A[0] + A[1] + A[2])
            tri(c, cut[i, j], cut[j, i], W)
            tri(c, cut[i, k], cut[i, j], W)
    done = set()
    for face in f:                              # szwy między białymi łatami
        for i in range(3):
            a, b = sorted((face[i], face[(i + 1) % 3]))
            if (a, b) in done:
                continue
            done.add((a, b))
            p, q = unit(v[a] + (v[b] - v[a]) * t0), unit(v[b] + (v[a] - v[b]) * t0)
            m = unit(p + q)
            side = unit(np.cross(m, q - p)) * .011
            for s0, s1 in ((p, m), (m, q)):
                e = BALL_R * 1.002
                g.poly([(s0 - side) * e, (s0 + side) * e, (s1 + side) * e, (s1 - side) * e], D, m, normals=[s0, s0, s1, s1])
    return g


H, F = "hard", "flat"
MODELS = [
    ("bramka", bramka, F), ("kosz_boisko", kosz, H), ("trybuna", trybuna, F), ("rezerwowi", rezerwowi, F), ("tablica_boisko", tablica, F),
    ("pilkochwyt", pilkochwyt, F), ("pilka_nozna", pilka, F),
]
