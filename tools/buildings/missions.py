"""Budynki ze zleceń, do których da się wejść (PLAN_ZLECEN.md) -> assets/models/zlecenia/*.glb + scenes/houses/*.tscn.

    python tools/buildings/missions.py [nazwa ...]      potem import w Godocie
Podgląd: tools/preview/house_preview.tscn. Klocki: walkin.py, materiały: tools/textures/interiors.py, obrazki: decals.py.
"""
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fittings as F
from geo import V
from walkin import P, T, Walk

OUT = "assets/models/zlecenia"
SCN = "scenes/houses"
RES = "res://assets/models/zlecenia/"


# --- skrzydła drzwi: szerokość wzdłuż Z (zawias po stronie -Z), grubość X ---
def leaf_base(name):
    g = Walk(name)
    from geo import Facade
    return g, Facade(g, V(.02, 0, 0), V(1, 0, 0), 1, 0, 3, "@stolarka_biala"), Facade(g, V(-.02, 0, 0), V(-1, 0, 0), 1, 0, 3, "@stolarka_biala")


def lever(f, u, v, s, slot="@chrom"):
    """Klamka z długim szyldem; s = strona, w którą idzie rękojeść."""
    F.rb(f, u - .022, u + .022, v - .13, v + .09, 0, .007, slot, .004)
    F.lathe(f.g, f.P(u, v, .007), f.n, [(.012, 0), (.012, .038)], slot, 10)
    F.sweep(f.g, [f.P(u, v, .040), f.P(u + s * .03, v, .048), f.P(u + s * .125, v - .004, .048)], .010, slot, 8)
    F.lathe(f.g, f.P(u, v - .085, .007), f.n, [(.008, 0), (.008, .004), (0, .004)], "@czarny", 8)


def panels(f, w, h, rows, slot, d=.006):
    """Płyciny: wpuszczone pole i ćwierćwałek dookoła."""
    for v0, v1 in rows:
        for u0, u1 in ((-w / 2 + .11, -.035), (.035, w / 2 - .11)):
            for a, b, c, e in ((u0, u1, v0, v0 + .018), (u0, u1, v1 - .018, v1), (u0, u0 + .018, v0, v1), (u1 - .018, u1, v0, v1)):
                f.box(a, b, c, e, 0, .012, slot)
            F.rb(f, u0 + .04, u1 - .04, v0 + .04, v1 - .04, 0, d + .003, slot, .008)


def leaves():
    # pokojowe
    for name, glass in (("drzwi_pokojowe", False), ("drzwi_lazienka", True)):
        g, a, b = leaf_base(name)
        w, h = .9, 2.05
        g.box(-.02, .02, 0, h, -w / 2, w / 2, "@stolarka_biala")
        for f in (a, b):
            s = f.u[2]          # +Z = wolny brzeg
            panels(f, w, h, [(.14, .86), (1.12, 1.93)] if not glass else [(.14, .86)], "@stolarka_biala")
            if glass:
                F.rb(f, -.26, .26, 1.14, 1.90, 0, .012, "@stolarka_biala", .008)
                f.quad(-.22, .22, 1.18, 1.86, .013, "glass_block", "d")
            lever(f, s * (w / 2 - .065), 1.02, -s)
            for v in (.25, 1.75):
                f.box(-s * w / 2 - .008, -s * w / 2 + .008, v, v + .09, -.02, .004, "@chrom", "d", back=True)
        g.write(f"{OUT}/{name}.glb")
    g, a, b = leaf_base("drzwi_wejsciowe")
    w, h = 1.0, 2.13
    g.box(-.025, .025, 0, h, -w / 2, w / 2, "door")
    for f in (a, b):
        f.o = f.o + f.n * .005
        s = f.u[2]
        panels(f, w, h, [(.24, .80), (1.02, 1.36)], "door")
        F.rb(f, -.36, .36, 1.46, 2.0, 0, .016, "door", .008)
        f.quad(-.31, .31, 1.51, 1.95, .017, "glass_block", "d")
        for u in (-.10, .10):
            f.box(u - .01, u + .01, 1.51, 1.95, .016, .026, "door", "d")
        f.box(-w / 2 + .05, w / 2 - .05, .03, .19, 0, .003, "@chrom", "d")
        lever(f, s * (w / 2 - .07), 1.04, -s)
    F.lathe(g, a.P(0, 1.43, 0), a.n, [(.016, 0), (.016, .010), (.009, .016), (.009, .024), (0, .024)], "@chrom", 12)       # wizjer
    F.rb(a, -.13, .13, .885, .945, 0, .008, "@chrom", .004)                                                              # wrzutka na listy
    g.write(f"{OUT}/drzwi_wejsciowe.glb")
    g, a, b = leaf_base("drzwi_taras")
    w, h, t = 1.0, 2.13, .10
    for x0, x1, y0, y1 in ((-w / 2, -w / 2 + t, 0, h), (w / 2 - t, w / 2, 0, h), (-w / 2 + t, w / 2 - t, 0, .16), (-w / 2 + t, w / 2 - t, h - t, h)):
        g.box(-.03, .03, y0, y1, x0, x1, "@stolarka_biala")
    g.poly([V(0, .16, -w / 2 + t), V(0, .16, w / 2 - t), V(0, h - t, w / 2 - t), V(0, h - t, -w / 2 + t)], "@szyba")
    for f in (a, b):
        f.o = f.o + f.n * .01
        lever(f, f.u[2] * (w / 2 - .05), 1.02, -f.u[2])
    g.write(f"{OUT}/drzwi_taras.glb")
    g = Walk("brama_uchylna")
    w, h = 2.54, 2.23
    g.box(-.02, .02, 0, h, -w / 2, w / 2, "garage")
    from geo import Facade
    f, b = Facade(g, V(.02, 0, 0), V(1, 0, 0), w, 0, h, "garage"), Facade(g, V(-.02, 0, 0), V(-1, 0, 0), w, 0, h, "garage")
    for q in (f, b):
        for i in range(4):
            for j in range(4):
                u, v = -w / 2 + w * (i + .5) / 4, h * (j + .5) / 4
                F.rb(q, u - w * .105, u + w * .105, v - h * .095, v + h * .095, 0, .005, "garage", .007)
        F.rb(q, -.09, .09, .86, .90, 0, .005, "@stal", .004)
    g.write(f"{OUT}/brama_uchylna.glb")


# --- wspólne kawałki wnętrz ---
def kitchen(g, x0, z, y, plan, front="@front_kremowy", top="@blat_kamien", splash="@plytki_wzor", win=None):
    """Zabudowa przy tylnej ścianie (z = lico ściany, front do -Z), od x0 w stronę +X.
    plan = [(rodzaj, szerokość)]: szafka, szuflady, zlew, plyta, luka (miejsce na sprzęt)."""
    from geo import Facade
    x = x0
    total = sum(w for _, w in plan)
    d, H = .58, .90
    f0 = Facade(g, V(0, y, z - d), V(0, 0, -1), 1, 0, 1, front)
    at = lambda xx: -xx
    runs, start = [], x
    for kind, w in plan:
        f = Facade(g, V(x + w / 2, y, z - d), V(0, 0, -1), w, 0, 1, front)
        if kind == "luka":
            if x > start:
                runs.append((start, x))
            start = x + w
        else:
            g.box(x, x + w, y + .10, y + H - .04, z - d, z, front)
            g.box(x, x + w, y, y + .10, z - d + .05, z, "@czarny")
            fr = [(.115, H - .055)]
            if kind == "szuflady":
                fr = [(.115, .38), (.385, .62), (.625, H - .055)]
            if kind == "plyta":
                fr = []
                F.rb(f, -w / 2 + .01, w / 2 - .01, .16, H - .055, 0, .022, "@czarny", .005)        # piekarnik
                F.rb(f, -w / 2 + .01, w / 2 - .01, H - .165, H - .055, .022, .026, "@stal", .003)
                f.quad(-w / 2 + .07, w / 2 - .07, .24, H - .24, .023, "@szyba", "d")
                F.sweep(g, [f.P(-w / 2 + .06, H - .20, .022), f.P(-w / 2 + .06, H - .20, .06), f.P(w / 2 - .06, H - .20, .06), f.P(w / 2 - .06, H - .20, .022)], .009, "@chrom", 8)
                for i in range(5):
                    F.lathe(g, f.P(-w * .32 + w * .16 * i, H - .11, .026), f.n, [(.018, 0), (.016, .02), (0, .02)], "@czarny", 12)
                g.box(x + .02, x + w - .02, y + H, y + H + .008, z - d + .04, z - .06, "@czarny")
                for dx, dz, r in ((-.14, -.12, .075), (.14, -.12, .09), (-.14, .13, .09), (.14, .13, .075)):
                    F.lathe(g, (x + w / 2 + dx, y + H + .008, z - d / 2 + dz), (0, 1, 0), [(r, 0), (r, .0008), (r - .006, .0008)], "@stal", 24)
            for a, b in fr:
                n = 2 if w > .75 and kind != "szuflady" else 1
                for i in range(n):
                    u0, u1 = -w / 2 + w * i / n + .003, -w / 2 + w * (i + 1) / n - .003
                    F.rb(f, u0, u1, a, b, 0, .020, front, .005)
                    for p in ((u0 + .05, u1 - .05, a + .05, a + .06), (u0 + .05, u1 - .05, b - .06, b - .05), (u0 + .05, u0 + .06, a + .05, b - .05), (u1 - .06, u1 - .05, a + .05, b - .05)):
                        f.box(*p, .020, .024, front)
                    c = (u0 + u1) / 2 if kind == "szuflady" else (u1 - .035 if i == 0 and n == 2 else u0 + .035)
                    if kind == "szuflady":
                        F.sweep(g, [f.P(c - .06, b - .03, .02), f.P(c - .06, b - .03, .045), f.P(c + .06, b - .03, .045), f.P(c + .06, b - .03, .02)], .006, "@chrom", 6)
                    else:
                        F.sweep(g, [f.P(c, b - .20, .02), f.P(c, b - .20, .045), f.P(c, b - .07, .045), f.P(c, b - .07, .02)], .006, "@chrom", 6)
            if kind == "zlew":
                c = x + w / 2
                g.box(c - .25, c + .25, y + H, y + H + .006, z - d + .07, z - .10, "@stal")
                g.box(c - .22, c + .22, y + H + .006, y + H + .0065, z - d + .10, z - .14, "@czarny")
                F.lathe(g, (c + .12, y + H + .006, z - d / 2), (0, 1, 0), [(.03, 0), (.03, .003), (.02, .003)], "@chrom", 12)
                F.lathe(g, (c, y + H + .006, z - .07), (0, 1, 0), [(.026, 0), (.024, .03), (.014, .035), (.014, .1)], "@chrom", 12)
                F.sweep(g, [V(c, y + H + .1, z - .07), V(c, y + H + .30, z - .07), V(c, y + H + .32, z - .16), V(c, y + H + .22, z - .24)], .011, "@chrom", 8, .07)
                F.sweep(g, [V(c + .014, y + H + .07, z - .07), V(c + .08, y + H + .10, z - .07)], .007, "@chrom", 6)
        x += w
    if x > start:
        runs.append((start, x))
    for a, b in runs:
        g.box(a - .005, b + .005, y + H - .04, y + H, z - d - .03, z, top)
        g.boxes.append(("Kuchnia", a, b, y, y + H, z - d - .02, z))
    f = Facade(g, V(x0 + total / 2, y, z), V(0, 0, -1), total, 0, 1, splash)
    cols = [(x0, x0 + total)] if not win else [(x0, win[0]), (win[1], x0 + total)]
    for a, b in cols:
        g.poly([V(a, y + H, z - .008), V(b, y + H, z - .008), V(b, y + H + .55, z - .008), V(a, y + H + .55, z - .008)], splash, V(0, 0, -1))
    if win:
        g.poly([V(win[0], y + H, z - .008), V(win[1], y + H, z - .008), V(win[1], win[2], z - .008), V(win[0], win[2], z - .008)], splash, V(0, 0, -1))


def upper(g, x0, x1, z, y, front, n=2, h=.62, d=.32):
    """Szafki wiszące z otwartą półką przy końcu."""
    from geo import Facade
    f = Facade(g, V((x0 + x1) / 2, y, z - d), V(0, 0, -1), x1 - x0, 0, 1, front)
    g.box(x0, x1, y, y + h, z - d, z, front)
    w = x1 - x0
    for i in range(n):
        u0, u1 = -w / 2 + w * i / n + .003, -w / 2 + w * (i + 1) / n - .003
        F.rb(f, u0, u1, .004, h - .004, 0, .020, front, .005)
        for p in ((u0 + .05, u1 - .05, .055, .065), (u0 + .05, u1 - .05, h - .065, h - .055), (u0 + .05, u0 + .06, .055, h - .055), (u1 - .06, u1 - .05, .055, h - .055)):
            f.box(*p, .020, .024, front)
        c = u1 - .035 if i % 2 == 0 else u0 + .035
        F.sweep(g, [f.P(c, .06, .02), f.P(c, .06, .045), f.P(c, .19, .045), f.P(c, .19, .02)], .006, "@chrom", 6)
    g.box(x0 - .01, x1 + .01, y + h, y + h + .03, z - d - .03, z, front)
    g.boxes.append(("Szafki", x0, x1, y, y + h, z - d, z))


def hood(g, x, z, y):
    c = [[[V(x + (i * 2 - 1) * (.30 if j == 0 else .12), y + .22 * j, z - (.0 if k else (.46 if j == 0 else .24))) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)]
    g.hexa(c, "@stal", "d")
    g.box(x - .30, x + .30, y - .04, y, z - .46, z, "@stal")
    g.box(x - .11, x + .11, y + .22, y + .95, z - .23, z, "@stal")


def shower(g, x0, x1, z0, z1, y, wall="x1"):
    """Kabina w rogu: brodzik, dwie szyby na profilach, słuchawka."""
    g.box(x0, x1, y, y + .09, z0, z1, "@ceramika")
    g.box(x0 + .05, x1 - .05, y + .09, y + .092, z0 + .05, z1 - .05, "@plytki_szare")
    F.lathe(g, ((x0 + x1) / 2, y + .092, (z0 + z1) / 2), (0, 1, 0), [(.05, 0), (.05, .004), (0, .004)], "@chrom", 16)
    a, b = (x0, x1) if wall == "x1" else (x1, x0)       # a = strona szyby bocznej
    for p in (V(a, 0, z0), V(a, 0, z1), V(b, 0, z0)):
        g.box(p[0] - .014, p[0] + .014, y + .09, y + 2.0, p[2] - .014, p[2] + .014, "@chrom")
    g.poly([V(a, y + .1, z0), V(a, y + .1, z1), V(a, y + 1.98, z1), V(a, y + 1.98, z0)], "@szyba")
    m = a + (b - a) * .5
    g.poly([V(m, y + .1, z0), V(b, y + .1, z0), V(b, y + 1.98, z0), V(m, y + 1.98, z0)], "@szyba")
    g.box(min(a, b), max(a, b), y + 1.98, y + 2.01, z0 - .014, z0 + .014, "@chrom")
    g.box(a - .014, a + .014, y + 1.98, y + 2.01, z0, z1, "@chrom")
    s = 1 if b > a else -1
    bx, cz = b - s * .04, (z0 + z1) / 2
    F.sweep(g, [V(bx, y + 1.0, cz), V(bx, y + 1.95, cz)], .010, "@chrom", 8)
    F.lathe(g, (bx - s * .05, y + 1.88, cz), (-s * .5, -1, 0), [(.02, -.05), (.055, 0), (.055, .012), (0, .012)], "@chrom", 16)
    F.sweep(g, [V(bx, y + 1.0, cz - .10), V(bx, y + 1.0, cz + .10)], .022, "@chrom", 10)
    g.boxes.append(("Prysznic", min(a, b), max(a, b), y, y + 2.0, z0, z1))


def toilet(g, name, x, y, z, yaw):
    """Sedes z nowe_assety + woda w muszli."""
    g.prop(name, "res://nowe_assety/toilet.glb", x, y, z, yaw, .85)
    a = math.radians(yaw)
    cx, cz = x + math.sin(a) * .10, z + math.cos(a) * .10
    F.lathe(g, (cx, y + .245, cz), (0, 1, 0), [(.125, 0), (0, .001)], "@lustro", 18)


def mirror(g, ax, c, side, a, y, w, h):
    f = g.on_wall(ax, c, side, a)
    F.rb(f, -w / 2 - .02, w / 2 + .02, y - .02, y + h + .02, 0, .018, "@drewno_jasne", .006)
    f.quad(-w / 2, w / 2, y, y + h, .019, "@lustro")


def strokes(g, f, u, v0, v1, slot, side, skip=()):
    """Nierówna krawędź farby: pociągnięcia wałka wychodzące poza granicę."""
    r = random.Random(g.name + str(u))
    v = v0
    while v < v1 - .05:
        h = min(r.uniform(.12, .26), v1 - v)
        k = r.uniform(.02, .34)
        if not any(a < v + h and b > v for a, b in skip):
            a, b = sorted((u, u + side * k))
            f.quad(a, b, v, v + h, .004, slot, "d")
            if r.random() < .35:        # zaciek
                q = b - .04 if side > 0 else a + .02
                f.quad(q, q + .015, v - r.uniform(.1, .3), v, .004, slot, "d")
        v += h


def curtain_rod(g, ax, c, side, a, y, w):
    f = g.on_wall(ax, c, side, a)
    F.sweep(g, [f.P(-w / 2, y, .08), f.P(w / 2, y, .08)], .012, "@drewno_ciemne", 8)
    for s in (-1, 1):
        F.lathe(g, f.P(s * w / 2, y, .08), f.u * s, [(.012, 0), (.026, .015), (.026, .04), (0, .055)], "@drewno_ciemne", 12)
        F.sweep(g, [f.P(s * (w / 2 - .12), y, 0), f.P(s * (w / 2 - .12), y, .08)], .009, "@chrom", 6)


# --- Rozwód Ekspresowy -------------------------------------------------------------------------
def rozwod():
    """Dom rodzinny z garażem (sylwetka jak `rodzinny`), pomalowany na pół: jej strona różowa, jego granatowa.
    Parter: salon przecięty taśmą, kuchnia, hol ze schodami, WC, garaż. Piętro: jej sypialnia, jego pokój, łazienka, hol."""
    g = Walk("rozwod")
    x0, xm, x1, z0, z1 = -6.8, 3.3, 6.8, -3.6, 4.4        # xm = ściana między domem a garażem
    gz0, gz1 = -2.5, 4.0
    y0, y1, c0, c1, top = .17, 2.95, 2.70, 5.45, 5.7       # podłogi, sufity, wieniec
    roz, gra = "@elewacja_roz", "@elewacja_granat"
    m = g.mass(x0, xm, z0, z1, 0, top, roz)
    s = g.mass(xm, x1, gz0, gz1, 0, 2.8, gra)
    s.w.off = True
    s.masks = None
    g.hip(x0, xm, z0, z1, top, 2.05, .45, "tile")
    g.gable(xm + .1, x1, gz0, gz1, 2.8, 1.45, "x", .3, .25, "tile")
    s.gable_ends(1.45)
    n = m.n
    cx = (x0 + xm) / 2
    U = lambda x: cx - x          # współrzędna u na froncie
    n.slot, n.split = gra, [(U(0), roz)]
    m.s.slot, m.s.split = roz, [(0 - cx, gra)]
    m.e.slot = gra
    g.masses_e = m.e
    # front
    n.door(U(0), 1.0, 2.15, y0, "door", light=.0, sur="trim", hinge=1)
    n.win(U(-3.8), 1.0, 2.2, 1.45, nx=3, sur="trim", shut="door", extra="box")
    n.win(U(2.3), 1.0, .8, 1.45, nx=1, sur="trim")
    n.win(U(-3.8), y1 + .85, 2.2, 1.4, nx=3, sur="trim", shut="door")
    n.win(U(2.05), y1 + 1.15, .8, 1.0, nx=1, sur="trim")
    n.door(U(0), 1.0, 2.13, y1 + .03, fr="frame_white", sur="trim", lamp=False, reg=False, bell=False, leaf="drzwi_taras", name="DrzwiBalkon", hinge=1)
    # boki i tył
    zc = (z0 + z1) / 2
    w = m.w
    for z, v, ww in ((-.55, 1.0, 1.3), (2.6, 1.2, 1.2), (-1.2, y1 + .85, 1.3), (2.6, y1 + .85, 1.3)):
        w.win(z - zc, v, ww, 1.4 if v != 1.2 else 1.15, sur="trim")
    b = m.s
    b.win(-4.9 - cx, 1.27, 1.4, 1.1, sur="trim")
    b.door(-2.2 - cx, 1.0, 2.13, y0, sur="trim", leaf="drzwi_taras", name="DrzwiTaras", hinge=-1, bell=False, reg=False)
    b.win(-.45 - cx, 1.55, .6, .75, nx=1, sur="trim")
    b.win(1.9 - cx, 1.0, 1.0, 1.4, sur="trim")
    b.win(-5.0 - cx, y1 + .85, 1.3, 1.4, sur="trim")
    b.win(-2.5 - cx, y1 + .85, 1.3, 1.4, sur="trim")
    b.win(1.2 - cx, y1 + .85, 1.5, 1.4, sur="trim")
    s.n.garage(0, 2.6, 2.25, sur="trim")
    s.e.win(-.8, 1.25, 1.0, .85, sur="trim")
    s.s.win(.2, 1.25, 1.2, .85, sur="trim")
    for f in (m.n, m.w, m.s):
        f.band(2.78, .14, .05, ext=False, u0=-f.w / 2 + (0 if f is not m.n else 0), u1=f.w / 2)
    m.w.plinth(); s.e.plinth(); s.s.plinth()
    m.s.plinth(gaps=[(-2.2 - cx - .75, -2.2 - cx + .75)])
    n.plinth(gaps=[(U(0) - .8, U(0) + .8)])
    strokes(g, n, U(0), .4, 5.65, roz, -1, [(0, 2.95), (2.98, 5.35)])
    strokes(g, b, -cx, .4, 5.65, gra, -1)
    # ganek z balkonem, schodek
    pz = z0 - 1.3
    g.box(-1.4, 1.4, 0, .15, pz, z0, "concrete", skip=("y0",))
    g.box(-1.0, 1.0, .15, .16, pz + .12, z0 - .02, "terracotta", "d")
    for q in (-1.2, 1.2):
        F.rb(__import__("geo").Facade(g, V(q, 0, pz + .33), V(0, 0, -1), 1, 0, 3, "trim"), -.16, .16, .15, .34, 0, .32, "trim", .015, True)
        g.cyl(q, pz + .17, .34, 2.62, .095, "trim", 16, r1=.082, cap=False)
        F.rb(__import__("geo").Facade(g, V(q, 0, pz + .31), V(0, 0, -1), 1, 0, 3, "trim"), -.14, .14, 2.60, 2.75, 0, .28, "trim", .012, True)
        g.boxes.append(("Slup", q - .1, q + .1, .15, 2.75, pz + .07, pz + .27))
    g.box(-1.42, 1.42, 2.75, 2.93, pz - .02, z0, "trim")
    g.box(-1.35, 1.35, 2.93, 2.96, pz + .05, z0, "concrete", skip=("y0",))
    q = [(-1.3, 2.95, z0), (-1.3, 2.95, pz + .08), (1.3, 2.95, pz + .08), (1.3, 2.95, z0)]
    for a, c in zip(q, q[1:]):
        g.rail(a, c, .95, slot="white")
    g.boxes += [("Ganek", -1.4, 1.4, 0, .15, pz, z0), ("Balkon", -1.42, 1.42, 2.75, 2.95, pz - .02, z0),
                ("Barierka", -1.34, -1.26, 2.95, 3.9, pz, z0), ("Barierka", 1.26, 1.34, 2.95, 3.9, pz, z0), ("Barierka", -1.34, 1.34, 2.95, 3.9, pz + .04, pz + .12)]
    g.ramps.append(("Podjazd", V(0, .075 - .05, pz - .22) - V(0, 0, 0), (2.8, .1, .50), math.atan2(.15, .45), 0))
    g.box(-1.0, 1.0, 0, .075, pz - .32, pz, "concrete", skip=("y0",))
    g.box(-2.95, -1.45, 0, .12, z1, z1 + .55, "concrete", skip=("y0",))      # stopień do ogrodu
    g.ramps.append(("Podjazd", V(-2.2, .06 - .05, z1 + .72), (1.5, .1, .46), -math.atan2(.12, .36), 0))
    g.boxes.append(("Stopien", -2.95, -1.45, 0, .12, z1, z1 + .55))
    n.pipe(-n.w / 2 + .15, .1, 5.5, neck=.4)
    n.pipe(n.w / 2 - .15, .1, 5.5, neck=.4)
    g.chimney(-5.0, 1.9, 6.2, 8.3, .8)
    # dwie anteny, dwie skrzynki na listy - osobno, z zasady
    g.dish((-1.7, 5.1, z0 - .18), (.25, .5, -.9), wall=V(-1.7, 4.9, z0))
    g.dish((1.35, 5.1, z0 - .18), (-.25, .5, -.9), wall=V(1.35, 4.9, z0))
    for xx, slot, cell in ((-1.06, "white", 2), (1.06, "blue", 3)):
        f = __import__("geo").Facade(g, V(xx, 0, z0), V(0, 0, -1), 1, 0, 1, slot)
        F.rb(f, -.15, .15, 1.25, 1.55, 0, .11, slot, .02)
        f.box(-.11, .11, 1.47, 1.49, .11, .114, "black", "d")
        g.decal_on(f, 0, 1.27, .17, .17, cell, 0, .113)
    rozwod_yard(g, z0)
    rozwod_inside(g, x0, xm, x1, z0, z1, gz0, gz1, y0, y1, c0, c1)
    g.foot = [x0, x1, z0 - .45, z1]
    g.style = "sub"
    g.finish()
    g.write(f"{OUT}/rozwod.glb")
    g.scene(f"{SCN}/rozwod.tscn", RES + "rozwod.glb", "dom w trakcie rozwodu", (0, 4, 0, 3), 7.9, weight=1.0, dest=False, walk=(-1.0, 1.0, -5.6, pz))


def rozwod_yard(g, z0):
    """Trawnik przed domem: tablica sprzedaży i to, co wyleciało przez okno."""
    from geo import Facade
    x, z = -5.3, z0 - .85
    for s in (-.36, .36):
        g.box(x + s - .03, x + s + .03, 0, 1.35, z, z + .06, "wood", "d")
    f = Facade(g, V(x, 0, z), V(0, 0, -1), 1, 0, 2, "white")
    F.rb(f, -.47, .47, .68, 1.32, 0, .018, "white", .004, True)
    g.decal_on(f, 0, .56, .88, .88, 4, 0, .020)
    g.boxes.append(("Tablica", x - .47, x + .47, 0, 1.35, z - .02, z + .06))
    r = random.Random(4)
    for i in range(9):       # koszule i skarpety pod oknem sypialni
        a, b = r.uniform(-4.9, -2.3), z0 - r.uniform(.25, .95)
        cloth(g, a, b, .012, r.uniform(.22, .42), r, r.random())
    cloth(g, .75, z0 - 1.28, 3.92, .40, r, .55, drape=.45)      # spodnie na barierce balkonu


def cloth(g, x, z, y, s, r, c, drape=0.0):
    """Rzucona szmatka: pofalowana siatka z grubością."""
    n = 7
    ang = r.random() * math.tau
    ca, sa = math.cos(ang), math.sin(ang)
    ph = [r.random() * 6 for _ in range(4)]
    pt = {}
    for i in range(n + 1):
        for j in range(n + 1):
            u, v = i / n - .5, j / n - .5
            e = 1 - .25 * abs(math.sin(u * 5 + ph[0])) * abs(v) * 2
            h = .018 + .030 * (math.sin(u * 9 + ph[1]) * math.cos(v * 8 + ph[2]) + 1) * (1 - 1.6 * max(abs(u), abs(v))) + .02 * math.sin((u + v) * 12 + ph[3]) ** 2
            if drape:
                pt[i, j] = V(x + u * s, y - abs(v) * 2 * drape + .012 * math.sin(u * 14) + .03 * (1 - abs(v) * 2), z + (.045 if v > 0 else -.045) * min(1, abs(v) * 8) + .012 * math.sin(u * 20))
            else:
                a, b = u * s * e, v * s * 1.25 * e
                pt[i, j] = V(x + a * ca - b * sa, y + max(.004, h), z + a * sa + b * ca)
    nr = {}
    for i, j in pt:
        a = pt[min(i + 1, n), j] - pt[max(i - 1, 0), j]
        b = pt[i, min(j + 1, n)] - pt[i, max(j - 1, 0)]
        k = np.cross(b, a)
        nr[i, j] = k / max(np.linalg.norm(k), 1e-9) * (1 if drape or k[1] >= 0 else -1)
    for i in range(n):
        for j in range(n):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            m = sum(nr[k] for k in q)
            g.poly([pt[k] for k in q], "cloth", m, "d", c, normals=[nr[k] for k in q])
            g.poly([pt[k] for k in q], "cloth", -m, "d", c, normals=[-nr[k] for k in q])


def rozwod_inside(g, x0, xm, x1, z0, z1, gz0, gz1, y0, y1, c0, c1):
    X0, X1, Z0, Z1 = x0 + T, xm - T, z0 + T, z1 - T       # wnętrze domu: -6.52..3.02, -3.32..4.12
    H0, H1 = -.96, -1.08       # ścianka hol / pokoje
    zt = -1.10                 # taśma: granica jej / jego w salonie
    ona, on = "@tapeta_ona", "@tapeta_on"
    sx0, sx1, sz0, sz1 = 1.72, X1, -1.45, 2.45            # schody
    hole = (sx0, sx1, sz0, sz1)
    # przejścia
    g.arch("x", -1.02, zt - .95, zt + .95, y0, y0 + 2.15)
    g.arch("z", 1.06, -4.72, -2.74, y0, y0 + 2.15)
    g.inner_door("DrzwiKuchnia", "x", -1.02, 1.78, y0, hinge=1, swing=-1)
    g.inner_door("DrzwiWC", "z", 2.42, -.15, y0, w=.8, hinge=-1, swing=1, leaf="drzwi_lazienka")
    g.inner_door("DrzwiGaraz", "x", 3.19, 3.35, y0, w=.9, hinge=1, swing=1, t=.34)
    g.openings[-1].t = .28
    o = g.openings[-1]
    g.masses_e.holes.append((-(o.a1 - (z0 + z1) / 2), -(o.a0 - (z0 + z1) / 2), o.y0 - .2, o.y1))
    g.inner_door("DrzwiJej", "x", -1.02, -.15, y1, hinge=1, swing=-1)
    g.inner_door("DrzwiJego", "x", -1.02, 2.0, y1, hinge=-1, swing=-1)
    g.inner_door("DrzwiLazienka", "x", .98, -2.45, y1, w=.8, hinge=-1, swing=1, leaf="drzwi_lazienka")
    R4 = lambda a, b, c, d: [(a, c), (b, c), (b, d), (a, d)]       # ściany: 0 przód, 1 prawa (+X), 2 tył, 3 lewa
    # parter
    fl = "@podloga_parkiet"
    g.room(R4(X0, H1, Z0, zt), y0, c0, ona, fl, walls={2: None}, crown="@listwa_biala")
    g.room(R4(X0, H1, zt, 1.0), y0, c0, on, fl, walls={0: None}, crown="@listwa_biala")
    g.room(R4(X0, H1, 1.12, Z1), y0, c0, "@sciana_krem", "@plytki_szachownica")
    g.room([(H0, Z0), (X1, Z0), (X1, Z1), (.90, Z1), (.90, 2.36), (H0, 2.36)], y0, c0, "@sciana_krem", fl, holes=[hole + ("c",)])
    g.room(R4(H0, .78, 2.48, Z1), y0, c0, "@sciana_zielen", "@plytki_szare", lower=(1.25, "@plytki_metro"))
    # garaż: podłoga niżej, próg do domu
    gy = .03
    g.room(R4(xm + .06, x1 - T, gz0 + T, gz1 - T), gy, 2.55, "@sciana_biala", "@beton_garaz", ceil="@sufit", skirt=None)
    # piętro
    g.room(R4(X0, H1, Z0, 1.0), y1, c1, ona, "@wykladzina", crown="@listwa_biala")
    g.room(R4(X0, H1, 1.12, Z1), y1, c1, on, "@podloga_panele", crown=None)
    g.room([(H0, Z0), (.92, Z0), (.92, sz0 - .06), (X1, sz0 - .06), (X1, Z1), (H0, Z1)], y1, c1, "@sciana_krem", "@podloga_panele", holes=[hole + ("f",)])
    g.room(R4(1.04, X1, Z0, sz0 - .18), y1, c1, "@sciana_biala", "@plytki_szare", lower=(1.95, "@plytki_metro"))
    # glify przejść w podłodze (próg między pokojami)
    for o in g.openings:
        if o.kind in ("door", "arch") and o.t <= .3 and not (o.axis == "z" and (abs(o.c - z0) < .4 or abs(o.c - z1) < .4)):
            a, b = o.c - o.t / 2 - .01, o.c + o.t / 2 + .01
            y = o.y0
            if o.axis == "x":
                g.box(a, b, y - .02, y + .006, o.a0, o.a1, "@drewno_ciemne", skip=("y0",))
            else:
                g.box(o.a0, o.a1, y - .02, y + .006, a, b, "@drewno_ciemne", skip=("y0",))
    # stropy (kolizje) i krawędź otworu
    g.slab(x0 + T, xm - .02, -.05, y0, z0 + .05, z1 - .05, name="Podloga")
    g.slab(xm - .02, x1 - .05, -.05, gy, gz0 + .02, gz1 - .05, name="PodlogaGaraz")
    g.slab(x0 + T, xm - T, c0, y1, z0 + T, z1 - T, hole, "Strop")
    g.slab(x0 + T, xm - T, c1, c1 + .1, z0 + T, z1 - T, name="Sufit")
    g.slab(xm, x1 - T, 2.55, 2.65, gz0 + T, gz1 - T, name="SufitGaraz")
    g.boxes.append(("Prog", -.55, .55, c0, y1 + .03, z0, z0 + T))
    g.boxes.append(("Prog", 3.02, 3.36, 0, y0, 2.86, 3.84))
    g.ramps.append(("Prog", V(3.60, .05, 3.35), (.95, .1, .50), -math.atan2(.14, .45), math.pi / 2))
    g.box(3.30, 3.66, gy, y0 - .06, 2.85, 3.85, "@beton_garaz")
    for (a, b), n in (((V(sx0, 0, sz0), V(sx0, 0, sz1)), V(1, 0, 0)), ((V(sx0, 0, sz0), V(sx1, 0, sz0)), V(0, 0, 1)), ((V(sx0, 0, sz1), V(sx1, 0, sz1)), V(0, 0, -1))):
        g.poly([a + V(0, c0, 0), b + V(0, c0, 0), b + V(0, y1, 0), a + V(0, y1, 0)], "@listwa_biala", n)
    g.stairs(sx0, sx1, sz0, sz1, y0, y1, 15)
    g.wall_col("x", X1 + .03, sz0, sz1, c0, y1, .06, [])
    g.poly([V(X1, c0, sz0), V(X1, c0, sz1), V(X1, y1, sz1), V(X1, y1, sz0)], "@sciana_krem", V(-1, 0, 0))
    g.banister([(sx0 - .05, sz1 + .04), (sx0 - .05, sz0 + .02)], y1, ends=(True, True))
    # kuchnia: zabudowa pod oknem, miejsce na lodówkę i zmywarkę
    kitchen(g, X0, Z1, y0, [("szafka", .5), ("szuflady", .45), ("zlew", .8), ("luka", .6), ("plyta", .6)], win=(-5.6, -4.2, 1.27 - .04))
    upper(g, X0, X0 + .84, Z1, y0 + 1.45, "@front_kremowy")
    hood(g, X0 + 2.65, Z1, y0 + 1.62)
    # łazienki
    sk = "res://nowe_assety/sink_pedestal.glb"
    toilet(g, "SedesParter", .38, y0, Z1 - .37, 180)
    g.prop("UmywalkaParter", sk, H0 + .27, y0, 3.35, 90, .85)
    mirror(g, "x", H0, 1, 3.35, y0 + 1.30, .42, .62)
    toilet(g, "SedesPietro", 1.42, y1, Z0 + .37, 0)
    g.prop("UmywalkaPietro", sk, 1.45, y1, sz0 - .18 - .28, 180, .95)
    mirror(g, "z", sz0 - .18, -1, 1.45, y1 + 1.32, .50, .62)
    shower(g, X1 - .92, X1, sz0 - .18 - .92, sz0 - .18, y1)
    # grzejniki pod oknami
    g.radiator("z", Z0, 1, -3.8, y0, 1.6)
    g.radiator("x", X0, 1, -.55, y0, 1.0)
    g.radiator("x", X0, 1, 2.6, y0, .8, .6)
    g.radiator("z", Z0, 1, 2.3, y0, .7)
    g.radiator("z", Z0, 1, -3.8, y1, 1.6)
    g.radiator("x", X0, 1, 2.6, y1, 1.0)
    g.radiator("z", Z1, -1, 1.2, y1, 1.2)
    # taśma: środek salonu, przez próg, w górę po ścianie i przez blat
    r = random.Random(1)
    x = X0 + .02
    while x < H0:
        w = min(r.uniform(.5, 1.1), H0 + .06 - x)
        k = r.uniform(-.012, .012)
        yy = y0 + (.010 if x + w > H1 - .06 else .003)
        g.poly([V(x, yy, zt - .03 + k), V(x + w + .03, yy + .0004, zt - .03 - k), V(x + w + .03, yy + .0004, zt + .03 - k), V(x, yy, zt + .03 + k)], "@tasma", V(0, 1, 0))
        x += w
    g.poly([V(X0 + .004, y0 + .02, zt - .03), V(X0 + .004, y0 + .02, zt + .03), V(X0 + .004, c0 - .08, zt + .024), V(X0 + .004, c0 - .08, zt - .02)], "@tasma", V(1, 0, 0))
    # światła
    g.light("LampaSalonJej", -3.8, c0, -2.3, 1.5, 5.5, style="wisz")
    g.light("LampaSalonJego", -3.8, c0, -.05, 1.1, 5.0, style="zarowka")
    g.light("LampaKuchnia", -3.9, c0, 2.5, 1.7, 5.5)
    g.light("LampaHol", .35, c0, -1.0, 1.5, 6.0)
    g.light("LampaKorytarz", 1.95, c0, 3.2, 1.0, 4.0)
    g.light("LampaWC", -.1, c0, 3.35, 1.0, 3.2)
    g.light("LampaGaraz", 5.0, 2.55, .8, 1.6, 6.5, (1, .95, .86), "swietlowka")
    g.light("LampaJej", -3.8, c1, -1.2, 1.5, 6.0, style="wisz")
    g.light("LampaJego", -3.8, c1, 2.6, 1.3, 5.5, style="zarowka")
    g.light("LampaPietro", .35, c1, .9, 1.6, 6.5)
    g.light("LampaLazienka", 2.0, c1, -2.5, 1.2, 3.6)
    # ślady po małżeństwie
    d = g.decal
    d("x", X0, 1, -2.35, y0 + 1.25, .72, .72, 0, .05)                       # jej połówka zdjęcia
    d("x", H1, -1, .45, y0 + 1.22, .72, .72, 1, -.09)                       # jego połówka
    g.ghost("z", 1.0, -1, -1.9, y0 + 1.15, .95, .65)
    g.ghost("z", Z0, 1, -5.7, y0 + 1.2, .6, .8)
    g.ghost("x", H0, 1, 1.0, y0 + 1.3, .34, .44)
    g.ghost("x", H0, 1, .55, y0 + 1.42, .28, .28)
    d("x", H1, -1, -2.55, y0 + 1.35, .30, .30, 2, .04); d("x", H1, -1, .10 - .65 + .02 + .62, y0 + 1.95, .26, .26, 3, -.05)
    d("x", H0, 1, -2.75, y0 + 1.35, .34, .34, 13)
    d("x", H0, 1, -2.35, y0 + 1.42, .24, .24, 5, .03)
    d("z", 1.12, 1, -5.6, y0 + 1.15, .55, .55, 6)
    d("z", 1.12, 1, -2.2, y0 + 1.35, .34, .34, 14, -.05)
    d("x", H1, -1, 3.2, y0 + 1.30, .30, .30, 15, .04)
    d("x", X1, -1, 2.72, y0 + .55, .85, .85, 12)
    d("x", H1, -1, -2.2, y1 + 1.05, .85, .85, 9)
    d("z", 1.0, -1, -5.3, y1 + 1.3, .30, .30, 2, .06)
    g.ghost("z", 1.0, -1, -3.8, y1 + 1.15, 1.1, .7)
    d("x", X0, 1, 3.65, y1 + 1.05, .85, .85, 8)
    d("z", 1.12, 1, -3.0, y1 + 1.25, .50, .50, 11)
    d("x", H0, 1, 3.3, y1 + 1.1, .55, .55, 10, .03)
    d("x", x1 - T, -1, -1.3, gy + 1.3, .8, .8, 8)
    d("x", H0, 1, -.95, y1 + 1.4, .24, .24, 2, .05); d("x", H0, 1, 2.75, y1 + 1.4, .24, .24, 3, -.05)
    # włączniki i gniazdka
    for a in (("x", H0, 1, -2.2 + .0, y0, 2), ("x", H1, -1, zt - 1.15, y0), ("x", H1, -1, zt + 1.15, y0), ("x", H1, -1, 2.45, y0), ("x", H0, 1, -.85, y1), ("x", H1, -1, .55, y1), ("x", H1, -1, 1.4, y1), ("x", .92, -1, -1.85, y1)):
        g.switch(*a[:4], a[4], *(a[5:] or (1,)))
    for a in (("x", X0, 1, -2.9, y0), ("x", X0, 1, .55, y0), ("z", 1.0, -1, -5.6, y0), ("x", X0, 1, -2.6, y1), ("z", 1.0, -1, -2.0, y1), ("x", X0, 1, 1.5, y1), ("z", Z1, -1, -3.8, y1), ("x", H0, 1, .3, y0), ("z", Z1, -1, 2.6, y1)):
        g.socket(*a)
    for a in (("z", Z0, 1, -3.8, y0 + 2.36, 2.9), ("z", Z0, 1, -3.8, y1 + 2.33, 2.9), ("x", X0, 1, -1.2, y1 + 2.33, 1.9)):
        curtain_rod(g, *a)
    # garaż: wieszak na narzędzia z obrysami, rura, skrzynka
    f = g.on_wall("z", gz1 - T, -1, 5.0 - 1.0)
    F.rb(f, -.40, .40, 1.25, 2.05, 0, .018, "@drewno_jasne", .004)
    for u, v, w, h in ((-.26, 1.42, .06, .34), (-.10, 1.42, .05, .42), (.08, 1.50, .10, .30), (.26, 1.40, .04, .46)):
        f.box(u - w / 2, u + w / 2, v, v + h, .018, .019, "@czarny")
        F.lathe(g, f.P(u, v + h + .03, .018), f.n, [(.004, 0), (.004, .03), (0, .03)], "@stal", 6)
    f = g.on_wall("x", xm + .06, 1, -1.4)
    F.rb(f, -.18, .18, 1.35, 1.85, 0, .09, "@grzejnik", .01)
    f.box(-.15, .15, 1.40, 1.80, .09, .094, "@listwa_biala")
    F.sweep(g, [f.P(0, 1.85, .04), f.P(0, 2.55, .04)], .014, "@grzejnik", 6)
    F.sweep(g, [V(x1 - T - .06, gy, gz1 - T - .10), V(x1 - T - .06, 2.55, gz1 - T - .10)], .055, "@grzejnik", 14)
    # meble
    q = g.slot
    q("Kanapa", "m_kanapa", -3.8, y0, -2.68, 0, only=("sofa_pastelowa",))
    q("Stolik", "m_stolik_kawowy", -3.8, y0, -1.68, 0)
    q("FotelJej", "m_fotel", -5.72, y0, -1.95, 65, only=("fotel_uszak",))
    q("Lampa", "m_lampa", -6.18, y0, -2.98)
    q("ZdjecieJej", "m_obraz", -1.17, y0, -2.62, 262, only=("obraz_ona",))
    q("Rtv", "m_szafka_rtv", -5.68, y0, .76, 180)
    q("Telewizor", "m_telewizor", -5.68, y0, .76, 180, "Rtv")
    q("FotelJego", "m_fotel", -5.55, y0, -.50, 0, only=("fotel_rozkladany",))
    q("Regal", "m_regal", -1.92, y0, .82, 180)
    q("KomodaHol", "m_komoda", H0 + .26, y0, .60, 90)
    q("Akwarium", "m_akwarium", H0 + .26, y0, .60, 90, "KomodaHol")
    q("Zegar", "m_zegar", 1.30, y0, Z0 + .20, 0)
    q("Pralka", "m_pralka", X0 + 2.05, y0, Z1 - .37, 180)
    q("Lodowka", "m_lodowka", -1.44, y0, Z1 - .42, 180)
    q("Mikrofala", "m_mikrofalowka", X0 + .32, y0 + .90, Z1 - .24, 180)
    q("Stol", "m_stol", -5.15, y0, 2.35, 0)
    q("Wazon", "m_wazon", -5.15, y0, 2.35, 0, "Stol")
    for i, (x, z, a) in enumerate(((-5.55, 1.72, 0), (-4.75, 1.72, 0), (-5.55, 2.97, 180), (-4.75, 2.97, 180))):
        q(f"Krzeslo{i + 1}", "m_krzeslo", x, y0, z, a)
    q("Walizka", "m_walizka", 1.40, y0, Z1 - .16, 180)
    q("Lozko", "m_lozko", -3.8, y1, -.07, 180)
    q("NocnaJej", "m_szafka_nocna", -5.0, y1, .77, 180)
    q("NocnaJego", "m_szafka_nocna", -2.6, y1, .77, 180)
    q("Lampka", "lampka_biurkowa", -5.0, y1, .77, 180, "NocnaJej")
    q("Szafa", "m_szafa", X0 + .35, y1, .28, 90)
    q("Toaletka", "m_toaletka", -1.85, y1, Z0 + .24, 0)
    q("KomodaJej", "m_komoda", H1 - .26, y1, -1.55, 270)
    q("Maszyna", "m_maszyna", H1 - .26, y1, -1.55, 270, "KomodaJej")
    q("Manekin", "m_manekin", -6.12, y1, -2.90, 30)
    q("Lustro", "m_lustro", X0 + .30, y1, -2.15, 90)
    q("KartonJej1", "m_pudlo", -5.30, y1, -3.02, 0, only=("pudlo_jej",))
    q("KartonJej2", "m_pudlo", -5.30, y1, -2.55, 12, only=("pudlo_jej",))
    q("KanapaJego", "m_kanapa", -4.45, y1, 1.60, 0, only=("sofa_brown",))
    q("NocnaPuchar", "m_szafka_nocna", -3.15, y1, 1.36, 0)
    q("Puchar", "m_puchar", -3.15, y1, 1.36, 0, "NocnaPuchar")
    q("Gitara", "m_gitara", -6.02, y1, 1.60, 40)
    q("Biurko", "biurko_drewniane", -5.10, y1, Z1 - .42, 180)
    q("Komputer", "komputer", -5.10, y1, Z1 - .42, 180, "Biurko", only=("computer_vintage_set",))
    q("FotelBiurowy", "fotel_biurowy", -5.10, y1, 2.95, 0)
    q("KomodaJego", "m_komoda", -3.68, y1, Z1 - .26, 180)
    q("Gramofon", "m_gramofon", -3.68, y1, Z1 - .26, 180, "KomodaJego")
    q("Hantle", "m_hantle", -2.50, y1, Z1 - .34, 180)
    q("KartonJego1", "m_pudlo", -1.42, y1, 3.80, 180, only=("pudlo_jego",))
    q("KartonJego2", "m_pudlo", -1.42, y1, 3.36, 170, only=("pudlo_jego",))
    q("ZdjecieJego", "m_obraz", -1.17, y1, 2.80, 262, only=("obraz_on",))
    q("Pianino", "m_pianino", X1 - .36, y1, 3.30, 270)
    q("Skrzynia", "m_skrzynia", H0 + .30, y1, 3.30, 90)
    q("Paproc", "roslina_doniczkowa", .35, y1, Z1 - .35)
    q("Rower", "m_rower", 6.10, gy, 1.55, 0)
    q("Grill", "m_grill", 6.05, gy, 3.10, 200)
    q("Wozek", "wozek_narzedziowy", 3.80, gy, .85, 90)
    q("Drabina", "drabina", 3.80, gy, 2.00, 90)
    # strefa dostawy
    g.zones = [(X0, X1, .1, 5.4, Z0, Z1), (xm, x1 - T, 0, 2.5, gz0 + T, gz1 - T)]


BUILD = {"rozwod": rozwod}


def main():
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or ["drzwi", *BUILD]
    for n in names:
        leaves() if n == "drzwi" else BUILD[n]()


if __name__ == "__main__":
    main()
