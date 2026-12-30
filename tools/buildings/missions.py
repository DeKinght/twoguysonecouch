"""Budynki ze zleceń, do których da się wejść (PLAN_ZLECEN.md) -> assets/models/zlecenia/*.glb + scenes/houses/*.tscn.

    python tools/buildings/missions.py [nazwa ...]      potem import w Godocie
    python tools/buildings/missions.py --dachy          same kolizje dachów (scripts/houses/house_roofs.gd), modele i sceny zostają
Podgląd: tools/preview/house_preview.tscn. Klocki: walkin.py, materiały: tools/textures/interiors.py, obrazki: decals.py.
"""
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fittings as F
import club as KL
import gymkit as KG
import villa as VL
import splitkit as SP
import hoard as HO
import mil as MI
from geo import Facade, V
from rek import rek
from stapl import frame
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


def panelled(g, a, b, w, h, rows, slot, glass=None, t=.021):
    """Skrzydło ramowe z wpuszczonymi płycinami. Stopnie są szerokie i skośne: węższe od piksela migotały jak przerywane kreski.
    glass = rząd z mleczną szybą i szprosami."""
    st, mu = .110, .045
    holes = [(v0, v1, z0, z1, i == glass) for i, (v0, v1) in enumerate(rows) for z0, z1 in (((-w / 2 + st, w / 2 - st),) if i == glass else ((-w / 2 + st, -mu), (mu, w / 2 - st)))]
    for x0, x1, y0, y1, z0, z1, n in ((-t, t, 0, h, -w / 2, -w / 2, V(0, 0, -1)), (-t, t, 0, h, w / 2, w / 2, V(0, 0, 1)), (-t, t, 0, 0, -w / 2, w / 2, V(0, -1, 0)), (-t, t, h, h, -w / 2, w / 2, V(0, 1, 0))):      # krawędzie
        g.poly([V(x0, y0, z0), V(x1, y0, z0), V(x1, y1, z1), V(x0, y1, z1)] if z0 == z1 else [V(x0, y0, z0), V(x1, y0, z0), V(x1, y0, z1), V(x0, y0, z1)], slot, n)
    for s in (-1, 1):
        n = V(s, 0, 0); ys = sorted({0, h} | {v for q in holes for v in q[:2]}); zs = sorted({-w / 2, w / 2} | {v for q in holes for v in q[2:4]})
        for y0, y1 in zip(ys, ys[1:]):
            run = None
            for z0, z1 in list(zip(zs, zs[1:])) + [(None, None)]:
                if z0 is not None and not any(q[0] < (y0 + y1) / 2 < q[1] and q[2] < (z0 + z1) / 2 < q[3] for q in holes):
                    run = [run[0], z1] if run else [z0, z1]
                elif run:
                    g.poly([V(s * t, y0, run[0]), V(s * t, y0, run[1]), V(s * t, y1, run[1]), V(s * t, y1, run[0])], slot, n); run = None
        for v0, v1, z0, z1, gl in holes:
            prof = ((0, t), (.018, .004)) if gl else ((0, t), (.024, .006), (.050, .006), (.092, .0165))
            for (i0, d0), (i1, d1) in zip(prof, prof[1:]):
                A = [(v0 + i0, z0 + i0), (v0 + i0, z1 - i0), (v1 - i0, z1 - i0), (v1 - i0, z0 + i0)]; B = [(v0 + i1, z0 + i1), (v0 + i1, z1 - i1), (v1 - i1, z1 - i1), (v1 - i1, z0 + i1)]
                for k in range(4):
                    j = (k + 1) % 4; g.poly([V(s * d0, *A[k]), V(s * d0, *A[j]), V(s * d1, *B[j]), V(s * d1, *B[k])], slot, n)
            i, d = prof[-1]; q = [V(s * d, v0 + i, z0 + i), V(s * d, v0 + i, z1 - i), V(s * d, v1 - i, z1 - i), V(s * d, v1 - i, z0 + i)]
            g.poly(q, "@szyba_mleczna" if gl else slot, n)
            if gl:
                m, c = (z0 + z1) / 2, (v0 + v1) / 2; x0, x1 = sorted((s * .003, s * .014)); g.box(x0, x1, v0 + i, v1 - i, m - .014, m + .014, slot); g.box(x0, x1, c - .014, c + .014, z0 + i, z1 - i, slot)


def panels(f, w, h, rows, slot, d=.006):
    """Płyciny: wpuszczone pole i ćwierćwałek dookoła."""
    for v0, v1 in rows:
        for u0, u1 in ((-w / 2 + .11, -.035), (.035, w / 2 - .11)):
            for a, b, c, e in ((u0, u1, v0, v0 + .018), (u0, u1, v1 - .018, v1), (u0, u0 + .018, v0, v1), (u1 - .018, u1, v0, v1)):
                F.rb(f, a, b, c, e, 0, .017, slot, .007)
            F.rb(f, u0 + .045, u1 - .045, v0 + .045, v1 - .045, 0, max(d + .003, .014), slot, .012)


def patio(name, slot):
    g, a, b = leaf_base(name)
    w, h, t = 1.0, 2.13, .10
    for x0, x1, y0, y1 in ((-w / 2, -w / 2 + t, 0, h), (w / 2 - t, w / 2, 0, h), (-w / 2 + t, w / 2 - t, 0, .16), (-w / 2 + t, w / 2 - t, h - t, h)):
        g.box(-.03, .03, y0, y1, x0, x1, slot)
    g.poly([V(0, .16, -w / 2 + t), V(0, .16, w / 2 - t), V(0, h - t, w / 2 - t), V(0, h - t, -w / 2 + t)], "@szyba")
    for f in (a, b):
        f.o = f.o + f.n * .01
        lever(f, f.u[2] * (w / 2 - .05), 1.02, -f.u[2])
    g.write(f"{OUT}/{name}.glb")


def leaves():
    # pokojowe
    for name, glass in (("drzwi_pokojowe", False), ("drzwi_lazienka", True)):
        g, a, b = leaf_base(name)
        w, h = .9, 2.05
        panelled(g, a, b, w, h, [(.14, .86), (1.12, 1.93)], "@stolarka_biala", 1 if glass else None)
        for f in (a, b):
            s = f.u[2]          # +Z = wolny brzeg
            lever(f, s * (w / 2 - .052), 1.02, -s, "@zloto" if False else "@chrom")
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
    g, a, b = leaf_base("drzwi_nowoczesne")       # pionowe klepki, wąska szyba i długi pochwyt
    w, h = 1.05, 2.13
    g.box(-.022, .022, 0, h, -w / 2, w / 2, "@drewno_ciemne")
    for f in (a, b):
        s = f.u[2]
        for i in range(7):
            u = -w / 2 + .012 + i * .1465
            if i == (5 if s > 0 else 1):
                f.quad(u + .02, u + .125, .30, h - .30, .004, "@szyba", "d"); f.box(u + .01, u + .135, .29, .31, 0, .012, "@rama_czarna"); f.box(u + .01, u + .135, h - .31, h - .29, 0, .012, "@rama_czarna")
                f.box(u + .018, u + .127, .31, h - .31, 0, .003, "@rama_czarna")
            else:
                F.rb(f, u, u + .138, .02, h - .02, 0, .016, "@drewno_ciemne", .006)
        q = s * (w / 2 - .09)
        for v in (.75, 1.55):
            F.lathe(g, f.P(q, v, .01), f.n, [(.012, 0), (.012, .055)], "@chrom", 10)
        F.sweep(g, [f.P(q, .60, .065), f.P(q, 1.70, .065)], .016, "@chrom", 12)
    g.write(f"{OUT}/drzwi_nowoczesne.glb")
    for tn, ts in (("drzwi_taras", "@stolarka_biala"), ("drzwi_taras_czarne", "@rama_czarna")):
        patio(tn, ts)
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
            if kind in ("szafka", "zlew"):
                F.hollow(f, -w / 2, w / 2, .10, H - .04, d - .01, front, "@drewno_jasne", () if kind == "zlew" else (.46,), "garnki" if kind == "zlew" else "talerze", seed=int(w * 100))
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
                    c = (u0 + u1) / 2 if kind == "szuflady" else (u1 - .035 if i == 0 and n == 2 else u0 + .035)
                    with F.drawer(g, f, u0, u1, a, b, d - .08, "@drewno_jasne", "sztucce" if b > .7 else "talerze") if kind == "szuflady" else F.leaf(g, f, u0, u1, a, b, c > (u0 + u1) / 2, ((u0 + u1) / 2, .118 if kind == "zlew" else .46, -.15)):
                        F.rb(f, u0, u1, a, b, 0, .020, front, .005)
                        for p in ((u0 + .05, u1 - .05, a + .05, a + .06), (u0 + .05, u1 - .05, b - .06, b - .05), (u0 + .05, u0 + .06, a + .05, b - .05), (u1 - .06, u1 - .05, a + .05, b - .05)):
                            f.box(*p, .020, .024, front)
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
    g.toy("spluczka", x, y + .42, z, yaw, (.42, .75, .62))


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
                q, w = b - .04 if side > 0 else a + .02, v - r.uniform(.1, .3)
                if not any(a_ < v and b_ > w for a_, b_ in skip):
                    f.quad(q, q + .015, w, v, .004, slot, "d")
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
    strokes(g, b, -cx, .4, 5.65, gra, -1, [(1.36, 2.46)])      # bez okienka łazienki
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
    extra = rozwod_inside(g, x0, xm, x1, z0, z1, gz0, gz1, y0, y1, c0, c1)
    g.foot = [x0, x1, z0 - .45, z1]
    g.style = "sub"
    g.finish()
    g.write(f"{OUT}/rozwod.glb")
    g.mission = {"mission_title": "Express Divorce", "mission_pay": 1.15,
                 "mission_text": "A divorce. What's on each side of the tape is hers or his, and goes to a different address. The mediator can tell you whose is whose. There are plates flying in front of the house. Ask for a truce, or run between throws.",
                 # reszta rzeczy jest jej
                 "his_slots": "Rtv,Telewizor,FotelJego,Regal,KomodaHol,Akwarium,Lodowka,Mikrofala,Krzeslo3,Krzeslo4,NocnaJego,"
                              "KanapaJego,NocnaPuchar,Puchar,Gitara,Biurko,Komputer,FotelBiurowy,KomodaJego,Gramofon,Hantle,"
                              "KartonJego1,KartonJego2,ZdjecieJego,Skrzynia,Rower,Grill,Wozek,Drabina"}
    g.scene(f"{SCN}/rozwod.tscn", RES + "rozwod.glb", "house mid-divorce", (0, 4, 0, 3), 7.9, weight=1.0, dest=False, walk=(-1.0, 1.0, -5.6, pz), extra=extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("guest", "house_guest"), ("mediator", "mediator"), ("head", "turning_head"), ("voodoo", "voodoo_doll"), ("fight", "plate_fight"))}
            | {k: f"{RES}zab_{v}.glb" for k, v in (("tabl_jej", "tabl_jej"), ("tabl_jego", "tabl_jego"), ("mlotek", "mlotek_sad"), ("talerz", "talerz"), ("laleczka", "laleczka"), ("psiak", "psiak_glowa"))})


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
    toilet(g, "SedesPietro", 2.60, y1, Z0 + .37, 0)
    g.prop("UmywalkaPietro", sk, 1.76, y1, sz0 - .18 - .28, 180, .95)
    mirror(g, "z", sz0 - .18, -1, 1.76, y1 + 1.32, .50, .62)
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
    d("z", 1.0, -1, -5.3, y1 + 1.3, .30, .30, 2, .06)
    g.ghost("z", 1.0, -1, -3.8, y1 + 1.15, 1.1, .7)
    d("x", X0, 1, 3.65, y1 + 1.05, .85, .85, 8)
    d("z", 1.12, 1, -3.0, y1 + 1.25, .50, .50, 11)
    d("x", H0, 1, 3.3, y1 + 1.1, .55, .55, 10, .03)
    d("x", x1 - T, -1, -1.3, gy + 1.3, .8, .8, 8)
    d("x", H0, 1, -.95, y1 + 1.4, .24, .24, 2, .05); d("x", H0, 1, 2.75, y1 + 1.4, .24, .24, 3, -.05)
    # mediator na taśmie, pies po środku, tort na pół, ołtarzyk voodoo, motocykl w połowie różowy (splitkit.py)
    B = lambda ax, c, sd, a, v, w, cell, t=0.0, dd=.010: g.decal(ax, c, sd, a, v, w, w, cell, t, dd, "rozwod2"); out = []; ux = -2.45; U = frame((ux, y0, zt), 90)
    with rek(g, "roz_mediator") as q:
        SP.umpire(q, U, 1)
    g.boxes.append(("Mediator", ux - .42, ux + .42, y0, y0 + 1.15, zt - .36, zt + .36)); out += [node("MediatorPostac", "Node3D", 71680010, "guest", ux + .02, y0 + 1.19, zt, -90, 'kinds = PackedInt32Array(9)\nclips = PackedStringArray("Idle_3", "Listening_Gesture", "Talk_with_Hands_Open")\nsit = true\nkey = 2\n'),
            node("Mediator", "Area3D", 71680011, "mediator", ux + .02, y0 + 1.19, zt, -90, 'her = ExtResource("tabl_jej")\nhis = ExtResource("tabl_jego")\ngavel = ExtResource("mlotek")\n')]
    fu = Facade(g, U(0, 0, .335), V(1, 0, 0), 1, 0, 1, "white"); g.decal_on(fu, 0, .30, .46, .46, 2, 0, .0, "rozwod2")
    px, D_ = -3.12, frame((-3.12, y0, zt), 90)
    with rek(g, "roz_pies") as q:
        SP.dog_bed(q, D_, 1); SP.pup_body(q, frame(D_(0, .075, 0), 90), 1)
    g.boxes.append(("Pies", px - .32, px + .30, y0, y0 + .42, zt - .22, zt + .30)); out.append(node("Ugoda", "Area3D", 71680012, "head", *D_(0, .395, .06), 90, head_of("psiak", None, "Pet Settlement", ["Settlement licked your hand. Neutrally.", "The dog's name is Settlement. It's the only one they ever reached.", "From Monday to Wednesday the dog barks on her behalf.", "Both leashes are tight. The tail gets a vote too.", "The dog's requesting asylum in your van."], 'sound = "ambient/dog_a"\npitch = 1.5\nbox = Vector3(0.44, 0.52, 0.44)\nbox_at = Vector3(0, -0.02, 0.02)\nidle = Vector2(0.5, 0.05)\n')))
    with rek(g, "roz_tort") as q:
        SP.cake(q, -2.42, 1.54, y0)
    g.toy("tort", -2.42, y0 + .95, 1.54, 0, (.62, .62, .62)); B("z", 1.12, 1, -2.02, y0 + 1.42, .52, 6, -.03)
    vz = -2.58
    with rek(g, "roz_voodoo", shadow=False) as q:
        SP.voodoo(q, Facade(q, V(H1, y1, vz), V(-1, 0, 0), 1, 0, 3, "white"))
    out.append(node("Laleczka", "Area3D", 71680013, "voodoo", H1 - .125, y1 + 1.135, vz, -90, 'doll = ExtResource("laleczka")\n')); B("x", H1, -1, vz + .56, y1 + 1.30, .44, 4, .04)
    M_ = frame((5.0, gy, .30), 180)
    with rek(g, "roz_motor") as q:
        SP.moto(q, M_)
    g.toy("motor", 5.0, gy + .85, .35, 90, (1.50, .62, .60)); B("x", x1 - T, -1, .30, gy + 1.55, .80, 5, .02)
    B("z", Z0, 1, -5.72, y0 + 1.42, .58, 0, -.03); B("x", X0, 1, .72, y0 + 1.62, .50, 1, .04); B("x", H0, 1, -2.72, y0 + 1.72, .56, 8, .02)
    B("x", H0, 1, 1.78, y0 + 1.36, .50, 9, -.03); B("x", H1, -1, 2.72, y1 + 1.30, .54, 14, .03); B("z", 1.0, -1, -5.45, y1 + 1.36, .54, 15, -.03); B("x", H0, 1, .10, y1 + 1.32, .50, 12, .03); B("z", 2.48, 1, .30, y0 + 1.42, .46, 7, -.02)
    ya = z0 - .72; hx, mx_ = -2.95, 2.55                                    # ona i on przed domem, talerze latają przez ganek (dalej od domu stoi już płot działki)
    out += [node("Ona", "Node3D", 71680014, "guest", hx, 0, ya, -90, 'kinds = PackedInt32Array(5)\nclips = PackedStringArray("Talk_Passionately", "Angry_Stomp", "Stand_Talking_Angry", "Talk_with_Left_Hand_on_Hip")\nhold = 2.6\nkey = 1\n'),
            node("On", "Node3D", 71680015, "guest", mx_, 0, ya, 90, 'kinds = PackedInt32Array(3)\nclips = PackedStringArray("Stand_Talking_Angry", "Talk_Passionately", "Angry_Stomp")\nhold = 2.8\nkey = 4\n'),
            node("Klotnia", "Node3D", 71680016, "fight", 0, 0, 0, 0, f'plate = ExtResource("talerz")\nthrower = PackedVector3Array({hx}, 0, {ya:g}, {mx_}, 0, {ya:g})\n')]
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
    for i, (x, z, a) in enumerate(((-5.55, 1.62, 0), (-4.75, 1.62, 0), (-5.55, 3.08, 180), (-4.75, 3.08, 180))):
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
    return out


# --- wspólne dla domów parterowych ---------------------------------------------------------------
R4 = lambda a, b, c, d: [(a, c), (b, c), (b, d), (a, d)]       # ściany pokoju: 0 przód, 1 prawa (+X), 2 tył, 3 lewa


def thresholds(g, slot="@drewno_ciemne"):
    """Progi w przejściach w ściankach działowych (między podłogami dwóch pokoi)."""
    for o in g.openings:
        if o.kind in ("door", "arch") and o.t < T - .01:
            a, b, y = o.c - o.t / 2 - .01, o.c + o.t / 2 + .01, o.y0
            q = (a, b, y - .02, y + .006, o.a0, o.a1) if o.axis == "x" else (o.a0, o.a1, y - .02, y + .006, a, b)
            g.box(*q, slot, skip=("y0",))


def front_steps(g, x, z, w, y, n=1, slot="concrete", dep=.9, up=-1):
    """Podest przed drzwiami z n stopniami (i rampą kolizji). up = strona świata: -1 przed domem, 1 za domem."""
    zs = sorted((z, z + up * dep))
    g.box(x - w / 2, x + w / 2, 0, y, *zs, slot, skip=("y0",))
    g.boxes.append(("Podest", x - w / 2, x + w / 2, 0, y, *zs))
    e = z + up * dep
    for i in range(n):
        a = sorted((e + up * i * .3, e + up * (i + 1) * .3))
        g.box(x - w / 2 + .1, x + w / 2 - .1, 0, y * (n - i) / (n + 1), *a, slot, skip=("y0",))
    L = n * .3 + .12
    ang = math.atan2(y, L)
    c = V(x, y / 2 - .05 * math.cos(ang), e + up * (L / 2 - .05 * math.sin(ang)))
    g.ramps.append(("Podjazd", c, (w - .1, .1, math.hypot(L, y)), ang if up < 0 else -ang, 0))


def door_ramp(g, x, z, w, y, up=-1, slot="concrete", mat=True, L=None):
    """Podjazd od chodnika do progu na wysokości y, żeby wejście nie było stopniem do przeskakiwania: widoczny klin
    (z wycieraczką) i kolizja. z = krawędź progu, up = strona świata: -1 przed domem, 1 za domem."""
    L = L or max(.50, y * 4.2)
    at = lambda d: z + up * d
    a, b = x - w / 2, x + w / 2
    top = [V(a, y, at(-.02)), V(b, y, at(-.02)), V(b, .006, at(L)), V(a, .006, at(L))]
    g.poly(top, slot, V(0, 1, 0)); g.poly([V(a, .006, at(L)), V(b, .006, at(L)), V(b, 0, at(L)), V(a, 0, at(L))], slot, V(0, 0, up))
    for q, n in ((a, -1), (b, 1)):
        g.poly([V(q, y, at(-.02)), V(q, .006, at(L)), V(q, 0, at(L)), V(q, 0, at(-.02))], slot, V(n, 0, 0))
    if mat:
        h = lambda d: y * (1 - d / L) + .010
        g.poly([V(a + .16, h(.07), at(.07)), V(b - .16, h(.07), at(.07)), V(b - .16, h(L - .08), at(L - .08)), V(a + .16, h(L - .08), at(L - .08))], "rubber", V(0, 1, 0), "d")
    ang = math.atan2(y, L)
    c = V(x, y / 2 - .05 * math.cos(ang), at(L / 2 - .05 * math.sin(ang)))
    g.ramps.append(("Podjazd", c, (w, .1, math.hypot(L, y)), ang if up < 0 else -ang, 0))


def stack(g, name, items, x, z, y, yaw=0.0, r=None):
    """Chwiejny stos: items = [(rodzaj, model)], każda rzecz stoi na poprzedniej (ItemSlot.support)."""
    from catalog import height
    prev, r = None, r or random.Random(name)
    for i, (kind, model) in enumerate(items):
        k = f"{name}{i + 1}"
        d = .0 if i == 0 else .018
        g.slot(k, kind, x + r.uniform(-d, d), y, z + r.uniform(-d, d), yaw + r.uniform(-7, 7), prev, (model,))
        y += height(model) + .004
        prev = k


JUNK = ("but", "mis", "gar", "rolka", "klebek")


# --- Babcia Nie Wyrzuca ------------------------------------------------------------------------
def babcia():
    """Niski dom z desek po dziadku: przez środek korytarz od drzwi do drzwi, po bokach pokoje, wszystko zastawione.
    Stosy to osobne przedmioty: można je rozebrać albo potrącić i patrzeć, jak lecą."""
    from geo import Facade
    g = Walk("babcia")
    x0, x1, z0, z1, h = -6.4, 6.4, -3.6, 4.1, 3.0
    y, c = .32, 2.90
    m = g.mass(x0, x1, z0, z1, 0, h, "siding")
    g.gable(x0, x1, z0, z1, h, 2.7, "x", .55, .45, "tile")
    m.gable_ends(2.7)
    n, b, zc = m.n, m.s, (z0 + z1) / 2
    n.door(0, 1.0, 2.13, y, "door_wood", sur="white", hinge=1, lamp=True)
    for u in (4.6, 2.55, -2.55, -4.6):
        n.win(u, 1.12, 1.1, 1.35, ny=[.62], sur="white", shut="door", extra="box" if abs(u) > 3 else None)
    b.door(0, 1.0, 2.13, y, "door_wood", sur="white", leaf="drzwi_wejsciowe", name="DrzwiTylne", hinge=-1, bell=False, reg=False)
    b.win(-4.3, 1.42, 1.2, 1.05, sur="white")
    b.win(2.1, 1.85, .6, .7, nx=1, sur="white")
    b.win(4.6, 1.12, 1.2, 1.35, ny=[.62], sur="white")
    m.w.win(-1.9, 1.12, 1.2, 1.35, ny=[.62], sur="white")
    m.w.win(1.9, 1.32, 1.1, 1.15, ny=[.62], sur="white")
    m.e.win(1.9, 1.12, 1.2, 1.35, ny=[.62], sur="white")
    for f in (m.w, m.e):         # okienko na strychu, deska wiatrowa
        f.box(-.42, .42, h + .55, h + 1.45, 0, .05, "white")
        f.quad(-.34, .34, h + .63, h + 1.37, .052, "glass_block")
        for q in ((-.03, .03, h + .63, h + 1.37), (-.34, .34, h + .97, h + 1.03)):
            f.box(*q, .05, .065, "white", "d")
    n.plinth(.30, gaps=[(-.75, .75)]); b.plinth(.30, gaps=[(-.75, .75)]); m.w.plinth(.30); m.e.plinth(.30)
    for f in m.f.values():
        f.band(h - .16, .16, .04, "white", ext=False)
    # ganek na słupkach
    pz = z0 - 1.45
    g.box(-1.7, 1.7, 0, y, pz, z0, "wood_dark", skip=("y0",))
    g.boxes.append(("Ganek", -1.7, 1.7, 0, y, pz, z0))
    g.box(-.7, .7, 0, y / 2, pz - .32, pz, "wood_dark", skip=("y0",))
    ang = math.atan2(y, .62)
    g.ramps.append(("Podjazd", V(0, y / 2 - .05 * math.cos(ang), pz - .31 - .05 * math.sin(ang)), (1.4, .1, math.hypot(.62, y)), ang, 0))
    for x in (-1.6, 1.6):
        g.box(x - .06, x + .06, y, 2.62, pz + .06, pz + .18, "white")
        for q in (-1, 1):
            g.beam(V(x, 2.25, pz + .12), V(x + q * .30 if x * q < 0 else x, 2.60, pz + (.12 if x * q < 0 else .45)), .05, "white")
        g.boxes.append(("Slup", x - .08, x + .08, y, 2.6, pz + .04, pz + .2))
        g.rail((x, y, pz + .12), (x, y, z0), .85, slot="white")
        g.boxes.append(("Barierka", x - .04, x + .04, y, y + .85, pz, z0))
        a = sorted((x, x - np.sign(x) * .85))
        g.rail((a[0], y, pz + .12), (a[1], y, pz + .12), .85, slot="white")
        g.boxes.append(("Barierka", a[0], a[1], y, y + .85, pz + .08, pz + .16))
    g.box(-1.75, 1.75, 2.60, 2.74, pz, z0, "white")
    g.gable(-1.7, 1.7, pz + .05, z0 + 1.2, 2.74, .95, "z", .15, .18, "tile", gutter=False)
    g.poly([V(-1.7, 2.74, pz + .06), V(1.7, 2.74, pz + .06), V(0, 3.69, pz + .06)], "wood", V(0, 0, -1))
    front_steps(g, 0, z1, 1.5, y, 1, "concrete", .5, 1)
    n.pipe(-n.w / 2 + .15, .4, h - .1, neck=.5)
    F.barrel(n, n.w / 2 - .55, n.w / 2 - .15)
    g.chimney(3.4, 1.4, h + .8, h + 3.4, .8)
    g.dish((-2.0, 3.9, z0 + .1), (.2, .5, -.9))
    # graty już się nie mieszczą w domu
    junk(g, z0, y, pz)
    extra = babcia_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0 - .5, z1]
    g.style = "sub"
    g.finish()
    g.write(f"{OUT}/babcia.glb")
    g.mission = {"mission_title": "Grandma Keeps Everything", "mission_time": 1.35, "mission_pay": 1.25,
                 "mission_text": "Forty years of collecting in one house. The piles are toppling, the hallway closet's waiting for a victim, and Grandma's dumplings give you strength (literally, +strength). Count her seven cats and she'll throw in a bonus."}
    g.scene(f"{SCN}/babcia.tscn", RES + "babcia.glb", "hoarder grandma's house", (6, 3, 3, 9), 6.4, weight=1.0, walk=(-.7, .7, -5.6, pz - .3), extra=extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("granny", "granny_chair"), ("avalanche", "avalanche_closet"), ("cats", "cat_hunt"))}
            | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in [("bujak", "bujak"), ("skrzydlo", "szafa_drzwi")] + [(f"k_{q}", f"klamot_{q}") for q in JUNK] + [(f"kot_{q}", f"kot_{q}") for q in "abcd"]})


def junk(g, z0, y, pz):
    """Podwórko babci: opony, wanna z kwiatami, rower bez koła, skrzynki."""
    r = random.Random(12)
    for i in range(3):
        F.lathe(g, (3.55 + r.uniform(-.04, .04), i * .19, z0 - .62), (0, 1, 0), [(.20, .02), (.27, 0), (.33, .05), (.33, .14), (.27, .19), (.20, .17)], "@guma", 20)
    g.boxes.append(("Opony", 3.25, 3.85, 0, .57, z0 - .92, z0 - .32))
    x, z = -4.0, z0 - .60          # wanna jako kwietnik
    f = Fac(g, V(x, 0, z - .28), V(0, 0, -1))
    F.rb(f, -.70, .70, .12, .52, -.56, 0, "white", .10, True)
    F.rb(f, -.74, .74, .50, .56, -.60, .04, "white", .025, True)
    g.box(x - .64, x + .64, .52, .565, z - .24, z + .24, "soil")
    f.greens(-.60, .60, .56, -.26, .30, 1.0)
    for a in (-.5, .5):
        for b in (-.18, .18):
            F.lathe(g, (x + a, 0, z + b), (0, 1, 0), [(.02, 0), (.045, .03), (.03, .14)], "metal_dark", 10)
    g.boxes.append(("Wanna", x - .74, x + .74, 0, .56, z - .32, z + .32))
    for i, (a, b, k) in enumerate(((1.98, .0, 0), (2.42, .0, 1), (2.02, .30, 2))):      # skrzynki po jabłkach przy ganku
        q = Fac(g, V(a, 0, z0 - .55), V(0, 0, -1))
        for v in (.02, .11, .20):
            q.box(-.20, .20, b + v, b + v + .07, -.30, 0, "wood")
    g.boxes.append(("Skrzynki", 1.78, 2.62, 0, .58, z0 - .56, z0 - .25))


def Fac(g, o, n):
    from geo import Facade
    return Facade(g, o, n, 1, 0, 1, "white")


def babcia_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T       # -6.12..6.12, -3.32..3.82
    K = .96                                               # ścianki korytarza
    g.arch("x", -K, -2.35, -.95, y, y + 2.12, slot="@drewno_ciemne")
    kw = dict(slot="@drewno_ciemne")
    g.inner_door("DrzwiKuchnia", "x", -K, 2.15, y, hinge=1, swing=-1, **kw)
    g.inner_door("DrzwiSypialnia", "x", K, -1.75, y, hinge=-1, swing=1, **kw)
    g.inner_door("DrzwiLazienka", "x", K, 2.45, y, w=.8, hinge=1, swing=1, leaf="drzwi_lazienka", **kw)
    g.inner_door("DrzwiGraciarnia", "z", -.24, 4.7, y, hinge=1, swing=1, **kw)
    fl, retro = "@podloga_stara", "@tapeta_retro"
    a, b = K - P / 2, K + P / 2
    sk = dict(skirt="@drewno_ciemne")
    g.room(R4(-a, a, Z0, Z1), y, c, "@sciana_krem", fl, rot=True, **sk)
    g.room(R4(X0, -b, Z0, .30), y, c, retro, fl, **sk)
    g.room(R4(X0, -b, .42, Z1), y, c, "@sciana_mieta", "@linoleum", **sk)
    g.room(R4(b, X1, Z0, -.30), y, c, "@tapeta_ona", fl, **sk)
    g.room(R4(b, 2.90, -.18, Z1), y, c, "@sciana_biala", "@plytki_szare", lower=(1.5, "@plytki_metro"))
    g.room(R4(3.02, X1, -.18, Z1), y, c, "@sciana_morela", fl, **sk)
    thresholds(g)
    g.slab(x0 + .05, x1 - .05, -.05, y, z0 + .05, z1 - .05, name="Podloga")
    g.slab(x0 + T, x1 - T, c, c + .1, z0 + T, z1 - T, name="Sufit")
    # kuchnia
    kitchen(g, X0, Z1, y, [("szafka", .6), ("zlew", .8), ("szuflady", .5), ("plyta", .6), ("luka", .7)], front="@front_kremowy", splash="@plytki_wzor", win=(-4.95, -3.65, 1.42 - .04))
    upper(g, X0, X0 + 1.1, Z1, y + 1.45, "@front_kremowy")
    # klamoty babci (hoard.py): piec kaflowy, bujany fotel z koszem, szalik przez pół domu, szafa-lawina, gar pierogów, wanna wełny
    with rek(g, "bab_piec") as q:
        HO.tile_stove(q, frame((-1.55, y, .29), 180))
    g.boxes.append(("Piec", -1.99, -1.11, y, y + 2.1, -.35, .30))
    gx, gz = -1.68, -2.66
    with rek(g, "bab_kosz") as q:
        HO.basket(q, frame((-1.24, y, -2.94), 20))
    g.boxes += [("Kosz", -1.44, -1.05, y, y + .30, -3.14, -2.75), ("Bujak", gx - .34, gx + .34, y, y + 1.0, gz - .36, gz + .36)]
    with rek(g, "bab_szalik", shadow=False) as q:
        HO.scarf(q, [(gx - .26, y + .50, gz + .30), (gx - .30, y + .30, gz + .44), (gx - .34, y + .012, gz + .62), (-1.75, y + .012, -1.72), (-1.25, y + .014, -1.42), (-.80, y + .014, -1.70), (-.18, y + .014, -1.78), (.10, y + .014, -2.20), (.02, y + .020, -2.80), (.10, y + .020, -3.30), (.06, y + .020, z0 - .10), (-.10, y + .012, z0 - .60), (.14, y + .012, z0 - 1.10), (.10, y + .006, z0 - 1.42)])
    cz = -.50
    with rek(g, "bab_szafa") as q:
        HO.closet(q, frame((a, y, cz), -90))
    g.boxes.append(("SzafaLawina", a - .46, a, y, y + 2.05, cz - .50, cz + .50))
    with rek(g, "bab_kuchnia") as q:
        HO.stove_top(q, frame((-3.92, y + .90, Z1 - .32), 180))
    with rek(g, "bab_reklamowki") as q:
        HO.bag_of_bags(q, Facade(q, V(-b, y, 3.08), V(-1, 0, 0), 1, 0, 3, "white"))
    with rek(g, "bab_wanna") as q:
        HO.wool_tub(q, 1.97, .37, y)
    g.toy("garnek", -3.92, y + 1.08, Z1 - .36, 180, (.62, .44, .50)); g.toy("reklamowki", -b - .17, y + 1.30, 3.08, -90, (.52, .72, .40))
    B = lambda ax, c_, sd, a_, v, w, cell, t=0.0: g.decal(ax, c_, sd, a_, y + v - w / 2, w, w, cell, t, .010, "babcia2")
    B("x", -a, 1, -2.86, 1.62, .54, 0, -.02); B("x", a, -1, .30, 1.52, .46, 1, .03); B("z", -.30, -1, 1.60, 1.55, .54, 2, -.03); B("x", a, -1, 1.45, 1.58, .52, 3, .02); B("x", -b, -1, 3.08, 2.06, .46, 4, -.02); B("x", X0, 1, 1.02, 1.55, .54, 5, .03)
    B("z", Z0, 1, -1.46, 1.95, .54, 6, -.03); B("x", -a, 1, -.42, 1.52, .54, 7, .02); B("z", -.18, 1, 5.66, 1.66, .56, 8, -.03); B("z", .42, 1, -2.95, 1.52, .56, 9, .03); B("z", .42, 1, -4.50, 1.62, .54, 10, -.02); B("x", -a, 1, 3.10, 1.60, .54, 11, .03)
    B("z", .30, -1, -3.05, 1.50, .52, 12, -.03); B("x", 3.02, 1, 1.25, 1.55, .52, 13, .02); B("x", -b, -1, 1.02, 1.62, .50, 14, -.03); g.decal("z", z0, -1, 1.06, y + 1.32, .60, .60, 15, .02, .012, "babcia2")
    cats = [(-1.55, y + 2.10, -.12, 180), (1.70, y + .66, .37, 20), (X0 + .62, y + 2.07, Z1 - .18, 180), (-3.72, y, 1.78, 200), (-3.62, .565, z0 - .60, 180), (5.62, y, 3.10, 230), (2.98, y, -3.02, -30)]
    P3 = lambda rows: "PackedVector3Array(" + ", ".join(f"{q:g}" for r_ in rows for q in r_[:3]) + ")"
    out = [node("BabciaFotel", "Area3D", 71690010, "granny", gx, y, gz, -38, 'chair = ExtResource("bujak")\n'),
           node("SzafaLawina", "Area3D", 71690011, "avalanche", a, y, cz, -90, 'door = ExtResource("skrzydlo")\njunk = Array[PackedScene]([' + ", ".join(f'ExtResource("k_{q}")' for q in JUNK) + "])\n"),
           node("Koty", "Node3D", 71690012, "cats", 0, 0, 0, 0, 'models = Array[PackedScene]([' + ", ".join(f'ExtResource("kot_{q}")' for q in "cdcabad") + f"])\nspots = {P3(cats)}\nyaws = PackedFloat32Array({', '.join(f'{r_[3]:g}' for r_ in cats)})\n")]
    # łazienka
    toilet(g, "Sedes", 1.45, y, Z1 - .37, 180)
    g.prop("Umywalka", "res://nowe_assety/sink_pedestal.glb", 2.90 - .27, y, 2.55, 270, .95)
    mirror(g, "x", 2.90, -1, 2.55, y + 1.62, .42, .55)
    for q in (("z", Z0, 1, -4.6, y, 1.0), ("z", Z0, 1, 2.55, y, .9), ("x", X1, -1, -1.42, y, .9), ("z", Z1, -1, 4.6, y, 1.0), ("x", X0, 1, 2.15, y, .9)):
        g.radiator(*q)
    g.light("LampaKorytarz", 0, c, -1.2, 1.1, 5.0, style="zarowka")
    g.light("LampaKorytarz2", 0, c, 2.3, .9, 4.5)
    g.light("LampaSalon", -3.6, c, -1.5, 1.4, 5.5, style="wisz")
    g.light("LampaKuchnia", -3.6, c, 2.0, 1.4, 5.0)
    g.light("LampaSypialnia", 3.6, c, -1.8, 1.4, 5.5, style="wisz")
    g.light("LampaGraciarnia", 4.6, c, 1.8, 1.0, 5.0, style="zarowka")
    g.light("LampaLazienka", 1.95, c, 1.8, 1.0, 3.6)
    d = g.decal
    d("x", -a, 1, .2, y + 1.35, .5, .5, 10, .03); d("x", a, -1, .92, y + 1.45, .42, .42, 6)
    d("x", -a, 1, .85, y + 1.45, .34, .34, 13)
    g.ghost("z", .30, -1, -4.4, y + 1.35, .7, .5); g.ghost("z", -.30, -1, 2.6, y + 1.3, .5, .65)
    for q in (("x", -a, 1, -2.75, y), ("x", -b, -1, -2.75, y), ("x", b, 1, -1.05, y), ("x", b, 1, 1.75, y), ("x", -b, -1, 1.45, y), ("z", -.18, 1, 4.0, y)):
        g.switch(*q)
    for q in (("x", X0, 1, -2.9, y), ("z", .30, -1, -5.4, y), ("z", -.30, -1, 5.7, y), ("x", a, -1, .3, y), ("z", Z1, -1, 5.7, y)):
        g.socket(*q)
    for q in (("z", Z0, 1, -4.6, y + 2.28, 1.6), ("z", Z0, 1, -2.55, y + 2.28, 1.5), ("z", Z0, 1, 2.55, y + 2.28, 1.5), ("z", Z0, 1, 4.6, y + 2.28, 1.6)):
        curtain_rod(g, *q)
    # meble
    q = g.slot
    q("Kanapa", "m_kanapa", -4.7, y, -.22, 180, only=("sofa_brown",))
    q("Fotel", "m_fotel", -5.36, y, -1.95, 60, only=("fotel_uszak",))
    q("Stolik", "m_stolik_kawowy", -4.45, y, -1.35, 0)
    q("Komoda", "m_komoda", -3.50, y, Z0 + .29, 0)
    q("Telewizor", "telewizor_stary", -3.50, y, Z0 + .29, 0, "Komoda")
    q("Zegar", "m_zegar", -2.45, y, .10, 180)
    q("Lampa", "m_lampa", -5.80, y, -2.98)
    q("Stol", "m_stol", -3.55, y, 1.70, 0)
    q("Wazon", "m_wazon", -3.55, y, 1.70, 0, "Stol")
    for i, (x, z, w) in enumerate(((-3.95, .97, 0), (-3.15, .97, 0), (-3.95, 2.43, 180), (-3.15, 2.43, 180))):
        q(f"Krzeslo{i + 1}", "m_krzeslo", x, y, z, w)
    q("Lodowka", "m_lodowka", X0 + 2.86, y, Z1 - .42, 180)
    q("Mikrofala", "m_mikrofalowka", X0 + .32, y + .90, Z1 - .24, 180)
    q("Lozko", "m_lozko", 3.36, y, -1.40, 180)
    q("NocnaL", "m_szafka_nocna", 2.16, y, -.52, 180)
    q("Lampka", "lampka_biurkowa", 2.16, y, -.52, 180, "NocnaL")
    q("Szafa", "m_szafa", X1 - .38, y, -2.62, 270)
    q("Skrzynia", "m_skrzynia", 1.55, y, -3.00, 0)
    q("Pianino", "m_pianino", 3.40, y, 2.60, 90)
    q("Maszyna", "m_maszyna", 4.6, y, 3.50, 180)
    q("Manekin", "m_manekin", 5.80, y, 3.45, 215)
    q("Witryna", "m_witryna", 3.60, y, .12, 0)
    q("Regal", "m_regal", X1 - .18, y, .95, 270)
    q("Gramofon", "m_gramofon", 4.95, y, 1.7, 20)
    q("Parasole", "m_parasole", .68, y, Z0 + .22)
    # stosy: korytarz jest zawalony, w pokojach zostały ścieżki
    gz, sl, bx, bo, wa = ("m_gazety", "gazety"), ("m_sloiki", "sloiki"), ("pudlo", "box_taped"), ("pudlo", "tote_yellow"), ("m_walizka", "walizka")
    kr, mp = ("m_krasnal", "krasnal"), ("m_maszyna_pisania", "maszyna_do_pisania")
    S = [(-.62, -.30, 90, [bx, bx, gz, bo]), (5.72, -1.22, 0, [gz, gz, gz, gz]), (.12, .15, 0, [bx, gz, bx, gz]), (-.55, .75, 90, [gz, gz, bx, gz]),
         (.62, .95, 90, [bx, bx, bx]), (.05, 1.15, 0, [gz, gz, gz]), (.62, 1.60, 90, [sl, sl, bx]), (-.62, 3.35, 90, [gz, gz, gz, mp]),
         (-5.85, -.55 + .0, 90, [gz, gz, gz, kr]), (-2.70, -2.98, 0, [bx, gz, bx]), (-2.72, -2.52, 0, [gz, gz, gz, gz]), (-2.75, -1.10, 20, [bx, gz]),
         (-5.75, .82, 0, [sl, sl, sl]), (-5.15, .82, 0, [gz, gz, bx, gz]), (-1.40, .80, 0, [bx, bx, gz]), (-1.38, 3.45, 90, [sl, sl]), (-1.95, .78, 0, [gz, gz, gz]),
         (5.75, -.62, 0, [bx, gz, bx, gz]), (5.0, -3.0, 0, [gz, gz, gz]), (4.0, -3.02, 0, [bx, bx]), (5.25, 2.55, 0, [bx, bx, gz]), (4.55, 2.72, 0, [gz, gz, gz, kr]), (5.70, 2.05, 0, [sl, sl]), (5.72, .22, 0, [bx, gz])]
    for i, (x, z, w, it) in enumerate(S):
        stack(g, f"Stos{chr(65 + i)}", it, x, z, y, w)
    q("Dywan", "dywan", 2.0, y, 1.86, 90)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]
    return out


def tub(g, x0, x1, z0, z1, y):
    """Wanna przy ścianie z baterią."""
    r, t = .56, .06
    for a in ((x0, x1, y, y + r, z1 - .03, z1), (x0, x0 + t, y, y + r, z0, z1), (x1 - t, x1, y, y + r, z0, z1), (x0, x1, y, y + r, z0, z0 + t)):
        g.box(*a, "@ceramika")
    g.box(x0, x1, y + .14, y + .16, z0, z1, "@ceramika")
    F.rb(Fac(g, V((x0 + x1) / 2, 0, z1), V(0, 0, 1)), -(x1 - x0) / 2, (x1 - x0) / 2, y + r - .02, y + r + .02, -t - .02, .02, "@ceramika", .012, True)
    F.lathe(g, (x1 - .28, y + .162, (z0 + z1) / 2), (0, 1, 0), [(.03, 0), (.03, .003), (0, .003)], "@chrom", 14)
    cz = (z0 + z1) / 2
    F.sweep(g, [V(x1, y + .78, cz), V(x1 - .12, y + .78, cz), V(x1 - .16, y + .72, cz)], .016, "@chrom", 10, .03)
    for q in (-.09, .09):
        F.lathe(g, (x1, y + .78, cz + q), (-1, 0, 0), [(.022, 0), (.020, .05), (0, .052)], "@chrom", 12)
    g.boxes.append(("Wanna", x0, x1, y, y + r, z0, z1))


# --- Teściowa Wraca o 18 -----------------------------------------------------------------------
def tesciowa():
    """Zwykły, wzorowo utrzymany domek: hol pośrodku, salon z jadalnią, kuchnia, dwie sypialnie, łazienka."""
    g = Walk("tesciowa")
    x0, x1, z0, z1, h = -6.2, 6.2, -3.5, 4.2, 2.95
    y, c = .17, 2.72
    m = g.mass(x0, x1, z0, z1, 0, h, "@elewacja_krem")
    g.hip(x0, x1, z0, z1, h, 2.3, .5, "tile")
    n, b, zc = m.n, m.s, (z0 + z1) / 2
    n.door(-.1, 1.0, 2.13, y, "door", side=.35, sur="trim", hinge=1)
    n.win(3.5, .95, 2.4, 1.5, nx=3, sur="trim", extra="box", shut="door")
    n.win(-3.6, .95, 1.8, 1.5, nx=2, sur="trim", extra="box", shut="door")
    m.w.win(-1.5, .95, 1.5, 1.4, sur="trim"); m.w.win(2.0, 1.25, 1.2, 1.1, sur="trim")
    m.e.win(2.0, .95, 1.4, 1.4, sur="trim"); m.e.win(-2.2, .95, 1.4, 1.4, sur="trim")
    b.win(-5.0, 1.27, 1.4, 1.1, sur="trim")
    b.door(-1.9, 1.0, 2.13, y, sur="trim", leaf="drzwi_taras", name="DrzwiTaras", hinge=1, bell=False, reg=False)
    b.win(.1, 1.55, .7, .75, nx=1, sur="trim")
    b.win(3.7, .95, 1.8, 1.4, sur="trim")
    n.plinth(gaps=[(-.8, 1.0)]); m.w.plinth(); m.e.plinth(); b.plinth(gaps=[(-2.65, -1.15)])
    # ganek pod daszkiem, taras
    pz = z0 - 1.2
    g.box(-1.5, 1.3, 0, .15, pz, z0, "concrete", skip=("y0",)); g.box(-1.4, 1.2, .15, .16, pz + .1, z0, "terracotta", "d")
    g.boxes.append(("Ganek", -1.5, 1.3, 0, .15, pz, z0))
    g.box(-1.1, .9, 0, .075, pz - .3, pz, "concrete", skip=("y0",))
    g.ramps.append(("Podjazd", V(-.1, .025, pz - .2), (2.6, .1, .46), math.atan2(.15, .42), 0))
    for x in (-1.35, 1.15):
        g.cyl(x, pz + .16, .15, 2.62, .075, "white", 14, r1=.065, cap=False)
        g.box(x - .12, x + .12, .15, .27, pz + .04, pz + .28, "white"); g.box(x - .11, x + .11, 2.52, 2.64, pz + .05, pz + .27, "white")
        g.boxes.append(("Slup", x - .09, x + .09, .15, 2.6, pz + .07, pz + .25))
    g.box(-1.55, 1.35, 2.62, 2.80, pz - .02, z0, "white")
    g.gable(-1.5, 1.3, pz, z0 + 1.0, 2.80, .85, "z", .15, .15, "tile", gutter=False)
    g.poly([V(-1.5, 2.80, pz + .02), V(1.3, 2.80, pz + .02), V(-.1, 3.65, pz + .02)], "white", V(0, 0, -1))
    g.box(-4.3, .2, 0, .12, z1, z1 + .85, "concrete", skip=("y0",))
    g.boxes.append(("Taras", -4.3, .2, 0, .12, z1, z1 + .85)); door_ramp(g, -2.05, z1 + .85, 4.5, .12, 1, mat=False)
    n.pipe(-n.w / 2 + .15, .1, h - .1, neck=.5); n.pipe(n.w / 2 - .15, .1, h - .1, neck=.5)
    g.chimney(-2.0, 1.2, h + 1.2, h + 3.0, .8)
    extra = tesciowa_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0 - .5, z1]
    g.style = "sub"
    g.finish()
    g.write(f"{OUT}/tesciowa.glb")
    g.mission = {"mission_title": "Mother-in-Law's Back at Six", "mission_time": .6, "mission_pay": 1.3,
                 "mission_text": "The clock in the hall doesn't lie. The mother-in-law's back at six. Wipe your shoes (or wear the felt slippers), answer her calls before she gets suspicious, and don't look at the portrait. It gets closer."}
    g.scene(f"{SCN}/tesciowa.tscn", RES + "tesciowa.glb", "mother-in-law's cottage", (2, 0, 1, 4), 5.4, weight=1.0, walk=(-1.1, .9, -5.6, pz - .3), extra=extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("doom", "doom_clock"), ("phone", "phone_panic"), ("mud", "muddy_floor"), ("portrait", "mood_portrait"), ("head", "turning_head"), ("lump", "rug_lump"), ("guest", "house_guest"))}
            | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in (("wsk_min", "wsk_min"), ("wsk_godz", "wsk_godz"), ("aparat", "telefon"), ("sluchawka", "sluchawka"), ("slad", "slad"), ("mop", "mop"), ("kotek", "kot_porcelana"), ("dywanik", "dywanik"))}
            | {"atlas": "res://assets/textures/wnetrza/tesciowa2.png"})


def tesciowa_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T       # -5.92..5.92, -3.22..3.92
    H0, H1, M = -1.12, 1.20, .96                          # hol x, ścianka salon / kuchnia
    g.arch("x", H0 - P / 2, -2.45, -.95, y, y + 2.15)
    g.arch("z", M, -4.35, -2.45, y, y + 2.15)
    g.inner_door("DrzwiKuchnia", "x", H0 - P / 2, 1.75, y, hinge=1, swing=-1)
    g.inner_door("DrzwiLazienka", "z", 2.42, .1, y, w=.8, hinge=1, swing=1, leaf="drzwi_lazienka")
    g.inner_door("DrzwiSypialnia", "x", H1 + P / 2, -1.55, y, hinge=-1, swing=1)
    g.inner_door("DrzwiGoscinny", "x", H1 + P / 2, 1.35, y, hinge=1, swing=1)
    a, b = H0 - P, H1 + P
    fl = "@podloga_panele"
    g.room(R4(X0, a, Z0, M - .06), y, c, "@sciana_morela", fl, crown="@listwa_biala")
    g.room(R4(X0, a, M + .06, Z1), y, c, "@sciana_biala", "@plytki_szachownica")
    g.room(R4(H0, H1, Z0, 2.36), y, c, "@sciana_krem", fl)
    g.room(R4(H0, H1, 2.48, Z1), y, c, "@sciana_mieta", "@plytki_szare", lower=(1.5, "@plytki_metro"))
    g.room(R4(b, X1, Z0, .30), y, c, "@tapeta_ona", "@wykladzina", crown="@listwa_biala")
    g.room(R4(b, X1, .42, Z1), y, c, "@sciana_zielen", fl)
    thresholds(g)
    g.slab(x0 + .05, x1 - .05, -.05, y, z0 + .05, z1 - .05, name="Podloga")
    g.slab(x0 + T, x1 - T, c, c + .1, z0 + T, z1 - T, name="Sufit")
    kitchen(g, X0, Z1, y, [("szuflady", .4), ("zlew", .9), ("luka", .62), ("plyta", .6), ("szafka", .4)], front="@front_granat", splash="@plytki_metro", win=(-5.75, -4.25, 1.23))
    hood(g, X0 + 2.22, Z1, y + 1.62)
    g.radiator("z", Z0, 1, -3.5, y, 1.6); g.radiator("z", Z0, 1, 3.6, y, 1.3); g.radiator("x", X1, -1, -1.65, y, 1.0)
    g.radiator("x", X1, -1, 2.55, y, 1.0); g.radiator("x", X0, 1, -1.15, y, 1.1); g.radiator("z", Z1, -1, 3.7, y, 1.4)
    toilet(g, "Sedes", -.75, y, Z1 - .37, 180)
    g.prop("Umywalka", "res://nowe_assety/sink_pedestal.glb", .10, y, Z1 - .27, 180, .95)
    mirror(g, "z", Z1, -1, .10, y + 1.02, .44, .30)
    shower(g, H1 - .60, H1, 2.95, Z1, y)
    g.light("LampaSalon", -3.5, c, -1.2, 1.5, 5.8, style="wisz"); g.light("LampaKuchnia", -3.5, c, 2.4, 1.6, 5.2)
    g.light("LampaHol", .05, c, -1.3, 1.2, 4.5); g.light("LampaHol2", .05, c, 1.2, 1.0, 4.0)
    g.light("LampaLazienka", 0, c, 3.2, 1.0, 3.2); g.light("LampaSypialnia", 3.6, c, -1.5, 1.4, 5.5, style="wisz")
    g.light("LampaGoscinny", 3.6, c, 2.2, 1.4, 5.5)
    g.decal("x", H0, 1, .35, y + 1.40, .34, .34, 13)
    for q in (("x", H0, 1, -2.95, y), ("x", a, -1, -.70, y), ("x", a, -1, 1.15, y), ("x", b, 1, -.90, y), ("x", b, 1, .72, y), ("z", 2.36, -1, .75, y)):
        g.switch(*q)
    for q in (("x", X0, 1, .3, y), ("z", M - .06, -1, -5.2, y), ("z", .30, -1, 4.8, y), ("z", .42, 1, 4.8, y), ("x", H1, -1, .4, y)):
        g.socket(*q)
    for q in (("z", Z0, 1, -3.5, y + 2.30, 3.0), ("z", Z0, 1, 3.6, y + 2.30, 2.4), ("x", X1, -1, -1.65, y + 2.24, 2.0), ("x", X1, -1, 2.55, y + 2.24, 2.0), ("x", X0, 1, -1.15, y + 2.24, 2.1)):
        curtain_rod(g, *q)
    # nadzór (mil.py): zegar do 18:00 z telefonem pod spodem, portrety, porcelanowe koty, kapcie i mop przy drzwiach, dywanik, kotlety na kredensie
    B = lambda ax, c_, sd, a_, v, w, cell, t=0.0: g.decal(ax, c_, sd, a_, y + v - w / 2, w, w, cell, t, .010, "tesciowa2"); out = []; res = lambda k: f'ExtResource("{k}")'
    zc, cy = -.02, y + 1.68
    with rek(g, "tes_zegar") as q:
        MI.doom_frame(q, frame((H1, cy, zc), -90))
    g.decal("x", H1, -1, zc, cy - .45, .90, .90, 0, 0, .036, "tesciowa2")
    out.append(node("ZegarZaglady", "Node3D", 71700010, "doom", H1 - .050, cy, zc, -90, f'minute = {res("wsk_min")}\nhour = {res("wsk_godz")}\nboss_at = Vector3(0.1, {y:g}, -2.35)\n'))
    with rek(g, "tes_telefon") as q:
        MI.phone_table(q, frame((H1 - .245, y, zc), -90))
    g.boxes.append(("StolikTelefon", H1 - .47, H1, y, y + .72, zc - .28, zc + .28)); out.append(node("Telefon", "Area3D", 71700011, "phone", H1 - .245, y + .724, zc + .02, -90, f'base = {res("aparat")}\nhandset = {res("sluchawka")}\n'))
    with rek(g, "tes_kapcie") as q:
        MI.slippers_box(q, frame((H1 - .20, y, -2.50), -90)); MI.bucket(q, frame((H0 + .20, y, -2.90), 90))
    g.boxes += [("KoszKapci", H1 - .39, H1 - .01, y, y + .34, -2.81, -2.19), ("Wiadro", H0 + .04, H0 + .37, y, y + .30, -3.06, -2.74)]
    out.append(node("Slady", "Node3D", 71700012, "mud", 0, 0, 0, 0, f'ground = {y:g}\nmats = PackedVector3Array(0.05, {y:g}, -2.75, -1.9, {y:g}, 3.4)\nprint_mesh = {res("slad")}\nmop = {res("mop")}\nbasket_at = Vector3({H1 - .20:g}, {y:g}, -2.5)\nbucket_at = Vector3({H0 + .20:g}, {y:g}, -2.9)\nsign_at = Vector3({H0 + .024:g}, {y + 1.56:g}, -0.6)\nsign_yaw = 90.0\n'))
    B("x", H0, 1, -.60, 1.56, .60, 9)
    for nm, uid, (px_, py_, pz_), yaw, size in (("PortretHol", 71700013, (-.74, y + 1.66, 2.36), 180, .54), ("PortretSalon", 71700014, (a, y + 1.66, -.20), -90, .86)):
        Q = frame((px_, py_, pz_), yaw); k = size / 2
        with rek(g, "tes_" + nm.lower()) as q:
            MI.gilt(q, Q, k)
        out.append(node(nm, "Node3D", uid, "portrait", *Q(0, 0, .034), yaw, f'atlas = {res("atlas")}\nsize = {size:g}\n'))
    fs = Facade(g, V(3.55, y + 1.55, .42), V(0, 0, 1), 1, 0, 3, "white"); n_ = 5; w_ = 2.05
    with rek(g, "tes_polka") as q:
        f_ = Facade(q, V(3.55, y + 1.55, .42), V(0, 0, 1), 1, 0, 3, "white"); MI.shelf_cats(q, f_, n_, w_)
        for i in range(n_):
            MI.china_cat(q, frame(f_.P(-w_ / 2 + w_ * (i + .5) / n_, .004, .135), 0, .80))
    cats = (("Lukrecja", ["The porcelain turned its neck. Quietly. Too quietly.", "It blinked. The LED, not the cat. Probably."]), ("Pani Major", ["It's been recording since 1987. It hasn't run out of tape.", "\"Meow,\" said the speaker. In the mother-in-law's voice."]), ("Cukiernica", ["There's a sticker underneath. \"Son-in-law, do not touch.\"", "The cat wrote down your license plate."]), ("Lord Filiżanka", ["It's looking at the couch. It knows how long she sat on it.", "It made a zooming noise."]), ("Ta z Pęknięciem", ["The crack is from 1994. Son-in-law, ball. Not forgotten.", "It's smiling. That's worse than if it weren't."]))
    for i, (nm, say) in enumerate(cats):
        o = fs.P(-w_ / 2 + w_ * (i + .5) / n_, .004 + .238 * .80, .135 + .058 * .80); out.append(node("Kot" + str(i + 1), "Area3D", 71700020 + i, "head", *o, 0, head_of("kotek", None, f"Popatrz w oczy: {nm}", say, 'sound = "ui/komp_bip"\npitch = 1.3\nbox = Vector3(0.32, 0.46, 0.30)\nbox_at = Vector3(0, -0.06, 0)\nnear = 5.5\nidle = Vector2(0.02, 0.0)\n')))
    g.boxes.append(("PolkaKotow", 3.55 - w_ / 2, 3.55 + w_ / 2, y + 1.49, y + 1.90, .42, .69))
    lx, lz = -1.93, -.30; out.append(node("Dywanik", "Area3D", 71700015, "lump", lx, y + .004, lz, 0, f'rug = {res("dywanik")}\n'))
    kz = 2.60; K_ = frame((X0, y, kz), 90)
    with rek(g, "tes_kotlety") as q:
        MI.sideboard(q, K_); MI.cutlets(q, frame(K_(-.20, .866, .22), 90))
    g.boxes.append(("Kredens", X0, X0 + .46, y, y + .86, kz - .70, kz + .70)); g.toy("kotlet", X0 + .24, y + 1.02, kz, 90, (1.2, .34, .44))
    out.append(node("Ziec", "Node3D", 71700016, "guest", -2.02, y, -2.72, 12, 'kinds = PackedInt32Array(4)\nclips = PackedStringArray("Idle_3", "Phone_Conversation", "Listening_Gesture", "Talk_with_Hands_Open")\nkey = 3\n')); g.toy("ziec", -2.02, y + 1.0, -2.72, 180, (.55, 1.7, .5))
    B("x", H0, 1, -2.86, 1.62, .52, 4, -.03); B("x", H1, -1, -2.50, 1.55, .56, 5, .02); B("z", .42, 1, 3.55, 2.24, .54, 6, -.02); B("x", H0, 1, 1.03, 1.60, .46, 7, .03); B("x", b, 1, 2.20, 1.55, .54, 8, -.03); B("x", H1, -1, -.76, 1.50, .44, 10, .03)
    B("x", X0, 1, 3.16, 1.62, .50, 11, .02); B("z", 2.36, -1, .87, 1.72, .46, 12, -.02); B("x", a, -1, -.20, .86, .50, 13, .02); B("x", a, -1, 2.78, 1.52, .54, 14, -.03); B("x", b, 1, -2.72, 1.72, .54, 15, .02)
    q = g.slot
    q("Kanapa", "m_kanapa", -3.5, y, Z0 + .60, 0)
    q("Stolik", "m_stolik_kawowy", -3.5, y, -1.45, 0)
    q("Fotel", "m_fotel", -5.10, y, -1.75, 75)
    q("Lampa", "m_lampa", -5.62, y, -2.90)
    q("Witryna", "m_witryna", -5.18, y, M - .33, 180)
    q("Regal", "m_regal", -1.80, y, M - .24, 180)
    q("Zegar", "m_zegar", -1.57, y, Z0 + .20, 0)
    q("KomodaHol", "m_komoda", H0 + .26, y, .30, 90)
    q("Akwarium", "m_akwarium", H0 + .26, y, .30, 90, "KomodaHol")
    q("Lustro", "m_lustro", H1 + P + .30, y, -.52, 90)
    q("Parasole", "m_parasole", H1 - .22, y, Z0 + .22)
    q("Stol", "m_stol", -3.55, y, 2.15, 0)
    q("Wazon", "m_wazon", -3.55, y, 2.15, 0, "Stol")
    for i, (x, z, w) in enumerate(((-3.95, 1.42, 0), (-3.15, 1.42, 0), (-3.95, 2.88, 180), (-3.15, 2.88, 180))):
        q(f"Krzeslo{i + 1}", "m_krzeslo", x, y, z, w)
    q("Pralka", "m_pralka", X0 + 1.61, y, Z1 - .37, 180)
    q("Lodowka", "m_lodowka", X0 + .45, y, 1.52, 90)
    q("Mikrofala", "m_mikrofalowka", X0 + 2.70, y + .90, Z1 - .24, 180)
    q("Lozko", "m_lozko", 3.6, y, -.77, 180)
    q("NocnaL", "m_szafka_nocna", 2.42, y, .08, 180); q("NocnaP", "m_szafka_nocna", 4.78, y, .08, 180)
    q("Lampka", "lampka_biurkowa", 4.78, y, .08, 180, "NocnaP")
    q("Toaletka", "m_toaletka", 1.98, y, Z0 + .24, 0)
    q("Szafa", "m_szafa", 5.25, y, Z0 + .35, 0)
    q("Kanapa2", "m_kanapa", 3.55, y, .88, 0)
    q("Rtv", "m_szafka_rtv", 3.70, y, Z1 - .34, 180)
    q("Telewizor", "m_telewizor", 3.70, y, Z1 - .34, 180, "Rtv")
    q("Komoda", "m_komoda", 1.95, y, Z1 - .26, 180)
    q("Maszyna", "m_maszyna", 1.95, y, Z1 - .26, 180, "Komoda")
    q("Fotel2", "m_fotel", 5.30, y, 1.15, 300)
    q("Gitara", "m_gitara", 5.60, y, 3.55, 215)
    q("Obraz", "m_obraz", 4.88, y, .52, 8)
    q("Skrzynia", "m_skrzynia", 3.6, y, -2.55, 0)
    q("Paproc", "roslina_doniczkowa", -5.55, y, -.28)
    q("Paproc2", "roslina_doniczkowa", 2.30, y, .72)
    q("Grill", "m_grill", -3.6, .12, z1 + .42, 180)
    q("Krasnal", "m_krasnal", -.25, .12, z1 + .45, 180)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1), (-4.3, .2, .05, 2.2, z1, z1 + .85)]
    return out


def willa():
    """Biała willa z dwóch brył na podeście: piętro wysunięte nad wejście, taras na dachu parteru nad samym basenem.
    Parter: otwarty salon z kuchnią, hol ze schodami, studio zdjęć, WC. Piętro: sypialnia, garderoba, łazienka."""
    from missions_city import sculptor
    g = sculptor(Walk("willa"))
    x0, x1, z0, z1 = -8.4, 2.4, -3.0, 4.2          # parter
    ux, uz = -.4, -3.9                             # piętro: prawa ściana i front
    y0, c0, y1, c1, top = .60, 3.10, 3.45, 5.95, 6.2
    pz, dx = -4.1, 8.6                             # krawędź podestu od ulicy, prawa krawędź tarasu
    sl = "@elewacja_biala"
    m = g.mass(x0, x1, z0, z1, 0, 3.25, sl)
    p = g.mass(x0, ux, uz, z1, 3.25, top, sl)
    fr = "frame_dark"
    W = dict(sill="metal_dark", rev=fr)
    cx, zc, cu, zu = (x0 + x1) / 2, (z0 + z1) / 2, (x0 + ux) / 2, (uz + z1) / 2
    n, b = m.n, m.s
    n.door(cx + 2.35, 1.05, 2.15, y0, "door_wood", side=.5, fr=fr, rev=fr, hinge=1, leaf="drzwi_nowoczesne")
    n.win(cx + 6.0, .95, 3.4, 2.0, fr, 3, **W)
    n.win(cx - .85, .95, 2.0, 2.0, fr, 2, **W)
    m.e.door(-(-.40 - zc), 1.0, 2.13, y0, fr=fr, rev=fr, lamp=False, reg=False, bell=False, leaf="drzwi_taras_czarne", name="DrzwiBasen", hinge=1)
    m.e.win(-(-1.95 - zc), .95, 1.3, 2.0, fr, 1, **W); m.e.win(-(1.15 - zc), .95, 1.3, 2.0, fr, 1, **W); m.e.win(-(3.15 - zc), 2.05, .7, .6, fr, 1, **W)
    m.w.win(-1.2 - zc, 1.55, 1.8, 1.3, fr, 2, **W); m.w.win(2.0 - zc, 1.75, 1.3, 1.0, fr, 2, **W)
    b.win(-6.2 - cx, 1.72, 2.2, 1.1, fr, 2, **W); b.win(-2.45 - cx, 1.2, .9, 1.7, fr, 1, **W)
    p.n.win(cu + 5.8, 3.95, 3.4, 1.8, fr, 3, **W); p.n.win(cu + 1.9, 4.85, .9, .8, fr, 1, **W)
    p.w.win(-.55 - zu, 4.35, 1.1, 1.4, fr, 1, **W); p.w.win(2.2 - zu, 4.35, 1.3, 1.4, fr, 2, **W)
    p.s.win(-5.7 - cu, 4.35, 2.2, 1.4, fr, 2, **W); p.s.win(-2.4 - cu, 4.35, .9, 1.4, fr, 1, **W)
    p.e.win(-(.2 - zu), 4.35, 2.4, 1.4, fr, 2, **W)
    p.e.door(-(3.15 - zu), 1.0, 2.13, y1 + .02, fr=fr, rev=fr, lamp=False, reg=False, bell=False, leaf="drzwi_taras_czarne", name="DrzwiTarasGora", hinge=1)
    m.e.clean = True                              # przy tarasie bez liczników i grabi
    # elewacja: drewno pod wysuniętym piętrem, lamele, czarne obramowania
    g.box(x0, ux, 3.13, 3.25, uz, z0, "wood")
    for i in range(9):                              # listwy podsufitki nad wejściem
        g.box(x0 + .02, ux - .02, 3.115, 3.131, uz + .04 + i * .1, uz + .11 + i * .1, "wood", "d")
    f = p.n
    for i in range(12):
        u = cu + 3.55 - i * .085
        f.box(u - .025, u + .025, 3.45, 5.95, 0, .07, "wood", "d", back=True)
    u0, u1 = cu + 5.8 - 1.7, cu + 5.8 + 1.7
    for a, e, v, w in ((u0 - .16, u0 - .04, 3.75, 5.91), (u1 + .04, u1 + .16, 3.75, 5.91), (u0 - .16, u1 + .16, 5.79, 5.91), (u0 - .16, u1 + .16, 3.75, 3.86)):
        f.box(a, e, v, w, 0, .22, "metal_dark", back=True)
    for i in range(14):                             # lamele przy drzwiach
        u = cx + 3.45 + i * .085
        if u < cx + 4.2:
            n.box(u - .025, u + .025, y0, 3.11, 0, .06, "wood", "d", back=True)
    g.flat(x0, ux, uz, z1, top, .32, "white", "metal_dark", t=.22)
    for q in p.all():
        q.y1 = q.top = top + .32
    g.vent(-6.6, 2.2, top); g.skylight(-4.4, .6, top)
    g.box(-2.6, -1.7, top, top + .75, 1.6, 2.3, "metal_dark", skip=("y0",))
    # taras na dachu parteru, wysunięty nad brzeg basenu
    bx = 3.4
    g.box(ux, bx, 3.25, y1 - .02, z0, z1, "white"); g.box(ux, bx - .05, y1 - .02, y1, z0 + .05, z1 - .05, "@taras")
    g.box(x1, bx - .04, 3.235, 3.25, z0 + .04, z1 - .04, "wood", "d")
    g.boxes.append(("TarasGora", ux, bx, 3.2, y1, z0, z1))
    e = bx - .06                                    # przerwa we wschodniej balustradzie = trampolina
    for a, c in (((ux, z0 + .06), (e, z0 + .06)), ((e, z0 + .06), (e, .66)), ((e, 1.54), (e, z1 - .06)), ((e, z1 - .06), (ux, z1 - .06))):
        glass_rail(g, a, c, y1)
    willa_deck(g, x0, x1, z0, z1, pz, dx, y0)
    willa_inside(g, x0, x1, z0, z1, ux, uz, y0, c0, y1, c1)
    extra = willa_roof(g, ux, bx, z0, z1, y1) + willa_garden(g, x0, x1, z0, z1, pz, dx, y0) + willa_props(g, x0, x1, z0, z1, ux, uz, y0, y1)
    with rek(g, "willa_litery") as q:
        VL.letters(q, Facade(q, V((x0 + ux) / 2, top + .32, uz + .11), V(0, 0, -1), 1, 0, 3, "@bl_roz"), "#BLESSED")
    g.foot = [x0, dx, uz, z1]
    g.style = "sub"
    g.finish()
    g.write(f"{OUT}/willa.glb")
    g.mission = {"mission_title": "Influencer Mansion", "mission_pay": 1.0, "mission_client": "influ", "mission_client_name": "Klaudia Glow",
                 "mission_text": "Everything's white, everything's fragile, and everything's already been photographed. Watch out for the pool. The house rules don't say anything about drying off."}
    px0, px1, pz0, pz1 = POOL
    pool = (f'[node name="Basen" type="Area3D" parent="Shell" unique_id=71530021]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {(px0 + px1) / 2:g}, 0.5, {(pz0 + pz1) / 2:g})\n'
            f'script = ExtResource("pool")\nsize = Vector3({px1 - px0:g}, 0.45, {pz1 - pz0:g})\n')
    g.scene(f"{SCN}/willa.tscn", RES + "willa.glb", "influencer mansion", (0, 5, 0, 6), 7.4, weight=1.0, walk=(-3.6, -1.2, -5.7, pz - .95), extra=[pool] + extra,
            scripts={"pool": "res://scripts/houses/pool.gd", "guest": "res://scripts/houses/house_guest.gd", "live": "res://scripts/houses/live_stream.gd", "bush": "res://scripts/houses/fan_bush.gd",
                     "robot": "res://scripts/houses/robo_vacuum.gd", "board": "res://scripts/houses/diving_board.gd", "drift": "res://scripts/houses/drift.gd", "cereal": RES + "zab_platki.glb", "karton": RES + "zab_karton_influ.glb"})


def turn(deg):
    t = math.radians(deg); return f"{math.cos(t):.4g}, 0, {math.sin(t):.4g}, 0, 1, 0, {-math.sin(t):.4g}, 0, {math.cos(t):.4g}"


def node(name, kind, uid, key, x, y, z, deg=0.0, more=""):
    return f'[node name="{name}" type="{kind}" parent="Shell" unique_id={uid}]\ntransform = Transform3D({turn(deg)}, {x:g}, {y:g}, {z:g})\nscript = ExtResource("{key}")\n{more}'


def head_of(model, jaw, text, say, more=""):
    """Pola węzła TurningHead: głowa, żuchwa (albo None), podpis i kwestie; `more` = dalsze linie."""
    import json
    return f'head = ExtResource("{model}")\n' + (f'jaw = ExtResource("{jaw}")\n' if jaw else "") + f'text = "{text}"\nsay = PackedStringArray({", ".join(json.dumps(q, ensure_ascii=False) for q in say)})\n' + more


def board_on(g, f, u, v, w, cell, t=0.0, d=.008):
    g.decal_on(f, u, v, w, w, cell, t, d, "willa")


def side(g, ax, c, sd, a, v=0.0):
    return Facade(g, V(c, v, a) if ax == "x" else V(a, v, c), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "@bl_biala")


def willa_roof(g, ux, bx, z0, z1, y):
    """Taras na dachu: ogród w donicach, pergola z bugenwillą, mleczne jacuzzi i trampolina prosto do basenu."""
    r = bx - .10; jx, jz = 1.95, -1.55
    with rek(g, "willa_jacuzzi") as q:
        VL.jacuzzi(q, jx, jz, y); VL.cereal_box(q, .42, -2.62, y, 18)
    P = frame((.42, y, -2.62), 18); f = Facade(g, P(0, 0, .12), P(0, 0, 1) - P(0, 0, 0), 1, 0, 1, "@bl_biala"); board_on(g, f, 0, .17, .62, 5, 0, .014); g.toy("mleko", jx, y + .78, jz, 0, (1.3, .55, 1.3))
    with rek(g, "willa_pergola") as q:
        VL.pergola(q, .78, 3.10, -2.62, -.48, y)
    h = y + 2.30
    with rek(g, "willa_bugenwilla", False) as q:
        t = VL.pot(q, .84, -.20, y, .20, .36, "bl_mieta"); VL.bougainvillea(q, [V(.84, t, -.20), V(.70, y + 1.0, -.36), V(.74, y + 1.9, -.42), V(.80, h + .20, -.55), V(1.5, h + .26, -.62), V(2.4, h + .24, -.55), V(3.15, h + .22, -.66)], 9, 3)
        VL.bougainvillea(q, [V(3.18, y + .42, -2.72), V(3.17, y + 1.2, -2.70), V(3.12, y + 2.1, -2.68), V(3.05, h + .22, -2.55), V(2.2, h + .27, -2.48), V(1.3, h + .24, -2.55)], 7, 5)
    with rek(g, "willa_donice_a", False) as q:                                    # wzdłuż północnej i wschodniej balustrady
        t = VL.trough(q, .92, 3.26, z0 + .12, z0 + .42, y); [VL.pampas(q, x, z0 + .27, t, k, i + 2, sl) for i, (x, k, sl) in enumerate(((1.12, 1.05, "tk_krem"), (1.86, .95, "tk_pudr"), (2.62, 1.05, "tk_krem")))]; VL.lavender(q, 1.35, 1.65, z0 + .27, t, 3); VL.lavender(q, 2.10, 2.42, z0 + .27, t, 4)
        t = VL.trough(q, r - .28, r, -.36, .56, y); VL.agave(q, r - .14, -.14, t, .24, 2); VL.lavender(q, r - .24, r - .04, .16, t, 6); VL.agave(q, r - .14, .38, t, .21, 5, "tk_zielen")
    with rek(g, "willa_donice_b", False) as q:                                    # za trampoliną i na południu
        t = VL.trough(q, r - .30, r, 1.68, 3.02, y); VL.pampas(q, r - .15, 1.90, t, .95, 11, "tk_pudr"); VL.clump(q, V(r - .15, t + .14, 2.36), .17, .16, .19, 90, 7, bloom=("bl_biala", "bl_roz"), share=.30); VL.pampas(q, r - .15, 2.80, t, 1.0, 12, "tk_krem")
        t = VL.trough(q, .62, 2.55, z1 - .42, z1 - .12, y); VL.lavender(q, .72, 2.46, z1 - .27, t, 8)
        for x, k in ((.98, 7), (1.62, 8), (2.24, 9)):
            VL.clump(q, V(x, t + .12, z1 - .27), .15, .14, .13, 60, k, bloom=("bl_biala", "zolty", "bl_roz"), share=.35)
        t = VL.pot(q, 3.00, 3.66, y, .28, .42); VL.areca(q, 3.00, 3.66, t, 1.35, 4, 10)
        t = VL.pot(q, .02, 2.12, y, .25, .40, "tk_pudr"); VL.areca(q, .02, 2.12, t, 1.05, 6, 8)
    with rek(g, "willa_zielona_sciana", False) as q:
        VL.green_wall(q, KG.at(q, side(g, "x", ux, 1, 2.02, y + .28)), .92, 1.85, 4)
    # trampolina: stojak, deska (skrypt), znak
    bz = 1.10
    with rek(g, "willa_trampolina") as q:
        VL.board_stand(q, frame((2.34, y, bz), 0)); VL.sign_post(q, frame((2.62, y, 1.66), -90))
    S_ = frame((2.62, y, 1.66), -90); board_on(g, Facade(g, S_(0, 0, .016), V(-1, 0, 0), 1, 0, 1, "@bl_biala"), 0, .90, .60, 4, 0, .004)
    g.slab(2.30, 4.78, y + .09, y + .16, bz - .24, bz + .24, name="Deska"); g.slab(2.24, 3.40, y, y + .10, bz - .30, bz + .30, name="Deska"); g.boxes.append(("Znak", 2.58, 2.66, y, y + 1.4, 1.62, 1.70))
    for s in (-1, 1):
        g.boxes.append(("Palak", 2.44, 3.30, y + .10, y + .74, bz + s * .33 - .02, bz + s * .33 + .02))
    jury = [(8.30, z) for z in (-.75, .05, .85)]
    with rek(g, "willa_jury") as q:
        for i, (x, z) in enumerate(jury):
            VL.judge(q, x, z, .60, -90, i)
    pts = ", ".join(f"{x - .246:g}, {.60 + .525:g}, {z:g}" for x, z in jury)
    return [node("Trampolina", "Node3D", 71530030, "board", 2.34, y, bz, 0, f"judges = PackedVector3Array({pts})\njudges_yaw = {-math.pi / 2:.5g}\n"),
            node("Platki", "Node3D", 71530031, "drift", jx, y + .604, jz, 0, 'model = ExtResource("cereal")\n'),
            node("GoscJacuzzi", "Node3D", 71530032, "guest", jx - .36, y - .12, jz + .30, -50, 'kinds = PackedInt32Array(0, 1, 3, 7)\nclips = PackedStringArray("Listening_Gesture", "Idle_3", "Talk_with_Hands_Open")\npace = 0.7\nkey = 5\n')]


def willa_garden(g, x0, x1, z0, z1, pz, dx, y):
    """Dookoła basenu i przed domem: palmy z lampkami, donice, żywopłot-flaming. Mąż trzyma blendę, fan udaje krzak."""
    with rek(g, "willa_palmy", False) as q:
        t = VL.pot(q, 8.16, pz + .42, y, .30, .46); VL.tall_palm(q, 8.16, pz + .42, t, 2.45, 3)
        t = VL.pot(q, 7.76, pz - .92, 0, .32, .50, "tk_pudr"); VL.tall_palm(q, 7.76, pz - .92, t, 2.70, 8)
    with rek(g, "willa_donice_basen", False) as q:
        t = VL.trough(q, 3.10, 6.44, z1 - .42, z1 - .12, y); [VL.pampas(q, x, z1 - .27, t, k, i + 21, sl) for i, (x, k, sl) in enumerate(((3.40, 1.0, "tk_krem"), (4.78, 1.1, "tk_pudr"), (6.18, 1.0, "tk_krem")))]; VL.lavender(q, 3.68, 4.50, z1 - .27, t, 22); VL.lavender(q, 5.06, 5.90, z1 - .27, t, 23)
        t = VL.pot(q, 2.80, 3.72, y, .24, .38, "bl_mieta"); VL.areca(q, 2.80, 3.72, t, 1.0, 25, 8); t = VL.pot(q, 2.72, pz + .36, y, .26, .40, "tk_pudr"); VL.agave(q, 2.72, pz + .36, t, .36, 26)
    with rek(g, "willa_donice_front", False) as q:
        t = VL.trough(q, -1.02, 4.02, pz - .44, pz - .10, 0, .44)
        for i in range(6):
            x = -.62 + i * .86; VL.agave(q, x, pz - .27, t, .26, 31 + i, "bl_mieta" if i % 2 else "tk_zielen") if i % 2 == 0 else VL.clump(q, V(x, t + .14, pz - .27), .22, .19, .16, 90, 41 + i, bloom=("bl_biala", "bl_roz"), share=.35); VL.lavender(q, x + .26, x + .60, pz - .27, t, 51 + i)
        t = VL.trough(q, 6.98, 8.52, pz - .44, pz - .10, 0, .44); VL.pampas(q, 7.30, pz - .27, t, .95, 61, "tk_pudr"); VL.lavender(q, 7.55, 8.05, pz - .27, t, 62); VL.pampas(q, 8.28, pz - .27, t, .95, 63, "tk_krem")
    with rek(g, "willa_flaming", False) as q:
        VL.flamingo_bush(q, 1.55, pz - 1.05, 0, 172, .92)
    g.boxes.append(("KrzakFlaming", 1.20, 1.85, 0, 1.3, pz - 1.25, pz - .85)); board_on(g, side(g, "z", z0, -1, -.92, y), 0, 1.28, .72, 9, .02, .02)
    board_on(g, side(g, "x", x1, 1, 2.42, y), 0, 1.25, .56, 15, -.03, .02)
    with rek(g, "willa_blenda") as q:
        VL.reflector(q, frame((3.02, y + .74, -1.69), 0, 1, 8), .42)
    g.toy("maz", 3.02, y + .95, -1.76, 0, (.80, 1.4, .60))
    spots = [(-5.6, 0, -6.1), (3.4, 0, -6.2), (9.5, 0, -1.4), (5.4, 0, 5.4), (-9.3, 0, 1.4), (-3.55, y, -3.45), (2.95, y, 1.05), (7.45, y, -3.62), (.30, 3.45, 3.62), (-2.92, y, 2.02), (-3.80, y, 3.52), (-7.72, 3.45, -3.24)]
    return [node("Maz", "Node3D", 71530033, "guest", 3.02, y, -1.92, 180, 'kinds = PackedInt32Array(4)\nclips = PackedStringArray("Idle_3")\nholds = PackedVector3Array(-0.415, 0.67, -0.23, 0.415, 0.67, -0.23)\nkey = 6\n'),
            node("Fan", "Area3D", 71530034, "bush", *spots[0], 0, "spots = PackedVector3Array(" + ", ".join(f"{a:g}, {b:g}, {c:g}" for a, b, c in spots) + ")\n")]


def willa_props(g, x0, x1, z0, z1, ux, uz, y, y1):
    """W środku: telefon z transmisją, robot, brunch z kleju, odrzutowiec z dykty, farma botów, garderoba ze zwrotami."""
    X0, X1, Z0, Z1, U1, V0 = x0 + T, x1 - T, z0 + T, z1 - T, ux - T, uz + T; a, H0, b, B = -3.30 - P, -3.30, U1 + P, -3.20; q0 = B + P / 2; BW = "@bl_biala"
    # salon i kuchnia
    fp = side(g, "x", a, -1, 2.24, y + .62)
    with rek(g, "willa_telefon") as q:
        VL.big_phone(q, KG.at(q, fp))
    g.decal_on(fp, 0, 0, .80, 1.52, 0, 0, .085, "willa")
    with rek(g, "willa_brunch") as q:
        VL.brunch(q, -7.10, 1.86, y + .94); VL.alexis(q, -5.92, 2.08, y + .94)
    g.toy("brunch", -6.60, y + 1.02, 1.86, 180, (1.20, .26, .56)); g.toy("asystentka", -5.92, y + 1.01, 2.08, 180, (.20, .22, .20)); board_on(g, side(g, "z", 1.70, -1, -6.90, y), 0, .24, .56, 8, -.02, .02); board_on(g, side(g, "z", Z1, -1, -3.74, y), 0, 1.40, .52, 14, .03)
    # hol: tabliczki za sto obserwujących, okładka, wifi
    f = side(g, "x", -1.78, -1, 0, y)
    for z, v in ((.62, .92), (1.24, 1.12), (1.86, 1.34)):
        u = z * f.u[2]; F.rb(f, u - .27, u + .27, v - .02, v + .52, 0, .020, "@bl_czarna", .008); board_on(g, f, u, v, .50, 2, 0, .024)
    board_on(g, side(g, "x", H0, 1, 3.28, y), 0, 1.30, .84, 11, -.015); board_on(g, side(g, "x", H0, 1, 2.34, y), 0, 1.42, .50, 10, .03)
    # studio: odrzutowiec na godziny
    fj = side(g, "x", b, 1, -.56, y)
    with rek(g, "willa_odrzutowiec") as q:
        VL.jet(q, KG.at(q, fj))
    for s in (-1, 1):
        g.decal_on(fj, s * .36, .865, .34, .51, 13, 0, .118, "willa")
    g.boxes += [("Odrzutowiec", b, b + .14, y, y + 2.1, -1.39, .27), ("FotelJet", b + .14, b + .84, y, y + .90, -.60, .06), ("StolikJet", b + .18, b + .62, y, y + .72, -1.24, -.76)]; g.toy("jet", b + .52, y + .98, -.30, 90, (.80, .95, .75)); board_on(g, side(g, "x", b, 1, 1.02, y), 0, 1.28, .84, 3, .02); g.toy("karton", .82, y + .72, .97, 180, (.66, 1.4, .22)); g.boxes.append(("Karton", .56, 1.08, y, y + 1.42, .93, 1.01))
    # łazienki
    for nm, fv, w in (("parter", side(g, "z", Z1, -1, .50, y), .46), ("pietro", side(g, "z", V0, 1, -2.60, y1), .46)):
        with rek(g, "willa_umywalka_" + nm) as q:
            VL.vanity(q, KG.at(q, fv), w); KG.mirror(q, KG.at(q, fv), -.38, .38, 1.16, 1.94, 4, .040, "zloto")
        F.rb(fv, -.38, .38, 1.16, 1.94, 0, .016, "@lustro", .002); KG.glare(g, fv, -.38, .38, 1.16, 1.94, .018); c = fv.P(0, 0, .22); g.boxes.append(("Umywalka", c[0] - w, c[0] + w, c[1] + .44, c[1] + .84, c[2] - .22, c[2] + .22))
    # piętro: ściana róż, farma botów, garderoba, stos zwrotów
    fr = side(g, "x", B - P / 2, -1, -2.36, y1 + .10)
    with rek(g, "willa_roze", False) as q:
        VL.flower_wall(q, KG.at(q, fr))
    g.toy("roza", *fr.P(0, 1.25, .10), -90, (1.1, .9, .24)); board_on(g, side(g, "z", V0, 1, -3.84, y1), 0, 1.35, .60, 6, .02)
    fb = side(g, "x", q0, 1, .60, y1 + .92)
    with rek(g, "willa_boty") as q:
        scr = VL.bot_farm(q, KG.at(q, fb))
    for i, (u, v) in enumerate(scr):
        k = (i * 5 + i // 6) % 16; cx, cy = .25 + (k % 4 + .06) / 16, (k // 4 + .04) / 16; w_, h_ = .88 / 16, .92 / 16; g.poly([fb.P(u + s * .046, v + t * .081, .066) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "@willa", fb.n, uv2=[(cx, cy + h_), (cx + w_, cy + h_), (cx + w_, cy), (cx, cy)])
    g.toy("boty", *fb.P(0, .70, .08), 90, (.90, 1.10, .20))
    with rek(g, "willa_garderoba") as q:
        VL.closet_island(q, -6.38, -4.92, 1.92, 2.50, y1)
    g.poly([V(p, y1 + .912, z) for p, z in ((-6.35, 1.95), (-4.95, 1.95), (-4.95, 2.47), (-6.35, 2.47))], "@szyba", V(0, 1, 0))
    with rek(g, "willa_zwroty") as q:
        VL.return_pile(q, -2.72, 3.66, y1); t = VL.pot(q, -2.86, 2.76, y1, .20, .34, "tk_pudr"); VL.areca(q, -2.86, 2.76, t, .95, 71, 8)
    board_on(g, side(g, "x", q0, 1, 3.52, y1), 0, .92, .60, 7, .02); board_on(g, side(g, "x", q0, 1, 2.78, y1), 0, 1.62, .52, 12, -.02)
    return [node("Transmisja", "Node3D", 71530035, "live", *fp.P(0, 0, .088), -90), node("Robot", "Area3D", 71530036, "robot", -4.9, y + .002, .45, 70, "area = Vector2(1.6, 1.1)\n"),
            # Influencerka jest klientką zlecenia i chodzi po domu; w studiu zastępuje ją karton (tools/furniture/standee.py).
            f'[node name="Karton" parent="Shell" unique_id=71530037 instance=ExtResource("karton")]\ntransform = Transform3D({turn(-7)}, 0.82, {y:g}, 1.02)\n',
            f'[node name="MiejsceKlienta" type="Marker3D" parent="Shell" unique_id=71530038]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -4.70, {y:g}, 2.20)\n']


POOL = (3.7, 7.9, -3.0, 2.6)


def glass_rail(g, a, b, y, h=1.0, col=True):
    """Szklana balustrada w stalowych uchwytach, poręcz z ciemnego metalu."""
    A, B = V(a[0], y, a[1]), V(b[0], y, b[1])
    L = float(np.linalg.norm(B - A)); d = (B - A) / L
    k = max(1, round(L / 1.25))
    for i in range(k):
        p, q = A + d * (L * i / k + .03), A + d * (L * (i + 1) / k - .03)
        g.poly([p + V(0, .06, 0), q + V(0, .06, 0), q + V(0, h - .03, 0), p + V(0, h - .03, 0)], "@szyba")
        for e in (p + d * .16, q - d * .16):
            g.box(e[0] - .035, e[0] + .035, y, y + .13, e[2] - .035, e[2] + .035, "@rama_czarna")
    F.sweep(g, [A + V(0, h, 0), B + V(0, h, 0)], .024, "@rama_czarna", 10)
    if col:
        x0, x1 = sorted((a[0], b[0])); z0, z1 = sorted((a[1], b[1]))
        g.boxes.append(("Szklo", x0 - .03, x1 + .03, y, y + h, z0 - .03, z1 + .03))


def flight(g, x0, x1, z, y, n=4, run=.27, slot="concrete"):
    """Schody z podestu w stronę ulicy (-Z) z pochylnią do kolizji."""
    r = y / n
    for i in range(1, n):
        g.box(x0, x1, 0, y - r * i, z - run * i, z - run * (i - 1), slot, skip=("y0",))
        g.box(x0, x1, y - r * i - .03, y - r * i + .004, z - run * i - .02, z - run * (i - 1), "white", "d")
    L = run * (n - .4)
    a = math.atan2(y, L)
    ln = math.hypot(y, L)
    c = V((x0 + x1) / 2, y / 2, z - L / 2) - V(0, math.cos(a), -math.sin(a)) * .05
    g.ramps.append(("Schody", c, (x1 - x0, .1, ln), a, 0))


def willa_deck(g, x0, x1, z0, z1, pz, dx, y):
    """Podest z desek dookoła basenu, basen z mozaiki ze stopniami, donice przy froncie."""
    a, b, c, d = POOL
    px = -3.9                                       # lewa krawędź podestu
    bot, wl = .05, .5
    # czoło podestu i deski
    for r in ((px, x1, pz, z0), (x1, a, pz, z1), (b, dx, pz, z1), (a, b, pz, c), (a, b, d, z1)):
        g.poly([V(r[0], y, r[2]), V(r[1], y, r[2]), V(r[1], y, r[3]), V(r[0], y, r[3])], "@taras", V(0, 1, 0))
        g.boxes.append(("Podest", r[0], r[1], 0, y, r[2], r[3]))
    for p, q, n in ((V(px, 0, pz), V(dx, 0, pz), V(0, 0, -1)), (V(dx, 0, pz), V(dx, 0, z1), V(1, 0, 0)), (V(x1, 0, z1), V(dx, 0, z1), V(0, 0, 1)), (V(px, 0, pz), V(px, 0, z0), V(-1, 0, 0))):
        g.poly([p, q, q + V(0, y - .06, 0), p + V(0, y - .06, 0)], "@elewacja_biala", n)
        e, f = p + V(0, y - .06, 0), q + V(0, y, 0)
        g.box(min(e[0], f[0]) - .02, max(e[0], f[0]) + .02, y - .06, y + .003, min(e[2], f[2]) - .02, max(e[2], f[2]) + .02, "@taras")
    # niecka
    m = "@mozaika"
    g.poly([V(a, bot, c), V(b, bot, c), V(b, bot, d), V(a, bot, d)], m, V(0, 1, 0))
    for p, q, n in ((V(a, 0, c), V(b, 0, c), V(0, 0, 1)), (V(a, 0, d), V(b, 0, d), V(0, 0, -1)), (V(a, 0, c), V(a, 0, d), V(1, 0, 0)), (V(b, 0, c), V(b, 0, d), V(-1, 0, 0))):
        g.poly([p + V(0, bot, 0), q + V(0, bot, 0), q + V(0, y, 0), p + V(0, y, 0)], m, n)
    g.boxes.append(("Dno", a, b, -.1, bot, c, d))
    w = .16                                         # kamienny brzeg
    for r in ((a - w, b + w, c - w, c + .03), (a - w, b + w, d - .03, d + w), (a - w, a + .03, c + .03, d - .03), (b - .03, b + w, c + .03, d - .03)):
        g.soft_hexa([[[V(xx, yy, zz) for zz in r[2:]] for yy in (y - .03, y + .035)] for xx in r[:2]], "@podloga_marmur" if False else "@gips", b=.012)
    for i, h in enumerate((.42, .24)):              # stopnie w wodzie od strony ulicy
        g.box(a, a + 1.7, bot, h, c + .32 * i, c + .32 * (i + 1), m); g.box(a, a + 1.7, h - .035, h + .004, c + .32 * (i + 1) - .035, c + .32 * (i + 1) + .012, "@gips")
    L = .92
    an = math.atan2(y - bot, L)
    g.ramps.append(("Zejscie", V(a + .85, (y + bot) / 2, c + L / 2) - V(0, math.cos(an), math.sin(an)) * .05, (1.7, .1, math.hypot(L, y - bot)), -an, 0))
    for zz in (c + .25, c + .95):                   # drabinka z drugiej strony
        pass
    for zz in (1.3, 1.75):
        g_ = [V(b + .30, y, zz), V(b + .30, y + .62, zz), V(b + .10, y + .78, zz), V(b - .12, y + .62, zz), V(b - .12, .12, zz)]
        F.sweep(g, g_, .021, "@chrom", 10, .10)
    for v in (.20, .38):
        g.box(b - .16, b - .08, v, v + .03, 1.3, 1.75, "@chrom")
    for zz in (-1.6, .9):                           # lampy podwodne
        F.lathe(g, (b, .28, zz), (-1, 0, 0), [(.10, 0), (.095, .015), (.075, .02), (0, .02)], "@swiatlo", 20)
    g.lamps.append(("LampaBasen", (a + b) / 2, .95, (c + d) / 2, .45, 4.5, (.45, .92, 1.0)))
    # balustrady i schody: przy drzwiach i szerokie prosto z basenu
    s0, s1 = (-3.6, -1.2), (4.2, 6.8)
    flight(g, *s0, pz, y); flight(g, *s1, pz, y)
    e = pz + .06
    for p, q in (((px + .06, z0), (px + .06, e)), ((px + .06, e), (s0[0], e)), ((s0[1], e), (s1[0], e)), ((s1[1], e), (dx - .06, e)), ((dx - .06, e), (dx - .06, z1 - .06)), ((dx - .06, z1 - .06), (x1 + .02, z1 - .06))):
        glass_rail(g, p, q, y)
    # donice z kulami bukszpanu
    from geo import Facade
    r = random.Random(9)
    for x in (-7.8, -6.75, -5.7, -4.65):
        g.box(x - .42, x + .42, 0, .55, z0 - .95, z0 - .25, "metal_dark"); g.box(x - .37, x + .37, .50, .555, z0 - .90, z0 - .30, "black", "d")
        f = Facade(g, V(x, 0, z0 - .60), V(0, 0, -1), 1, 0, 1, "green")
        f.greens(-.34, .34, .52, -.16, .16, 1.9)
    g.boxes.append(("Donice", -8.22, -4.23, 0, .55, z0 - .95, z0 - .25))


def willa_inside(g, x0, x1, z0, z1, ux, uz, y, c0, y1, c1):
    X0, X1, Z0, Z1 = x0 + T, x1 - T, z0 + T, z1 - T       # -8.12..2.12, -2.72..3.92
    U1, V0 = ux - T, uz + T                               # piętro: -.68, -3.62
    H0, H1 = -3.30, U1                                    # hol
    sx0, sx1, sz0, sz1 = -1.78, U1, -1.60, 2.30
    hole = (sx0, sx1, sz0, sz1)
    fl, wh = "@podloga_marmur", "@sciana_biala"
    # przejścia
    g.arch("x", H0 - P / 2, -.90, 1.60, y, y + 2.25)
    g.inner_door("DrzwiStudio", "x", H1 + P / 2, -2.16, y, hinge=-1, swing=1)
    g.inner_door("DrzwiWC", "x", H1 + P / 2, 3.05, y, w=.8, hinge=1, swing=1, leaf="drzwi_lazienka")
    B = -3.20
    g.inner_door("DrzwiSypialnia", "x", B, -.60, y1, w=1.15, hinge=1, swing=-1)
    g.inner_door("DrzwiGarderoba", "x", B, 1.80, y1, w=1.15, hinge=-1, swing=-1)
    g.inner_door("DrzwiLazienka", "z", -1.78, -2.45, y1, w=.8, hinge=-1, swing=-1, leaf="drzwi_lazienka")
    # parter
    a, b = H0 - P, H1 + P
    g.room(R4(X0, a, Z0, Z1), y, c0, wh, fl, walls={3: "@sciana_pudr"})
    g.room(R4(H0, H1, Z0, Z1), y, c0, wh, fl, holes=[hole + ("c",)])
    g.room(R4(b, X1, Z0, 2.08), y, c0, "@sciana_pudr", "@podloga_panele")
    g.room(R4(b, X1, 2.20, Z1), y, c0, wh, "@plytki_szare", lower=(1.3, "@plytki_metro"))
    # piętro
    p, q = B - P / 2, B + P / 2
    g.room(R4(X0, p, V0, .40), y1, c1, wh, "@wykladzina_jasna", walls={2: "@sciana_pudr"}, crown="@listwa_biala")
    g.room(R4(X0, p, .52, Z1), y1, c1, wh, "@podloga_panele")
    g.room(R4(q, U1, V0, -1.84), y1, c1, wh, "@podloga_marmur", lower=(1.6, "@plytki_metro"))
    g.room(R4(q, U1, -1.72, Z1), y1, c1, wh, "@podloga_panele", holes=[hole + ("f",)])
    thresholds(g, "@podloga_marmur")
    g.slab(x0 + .05, x1 - .05, -.05, y, z0 + .05, z1 - .05, name="Podloga")
    g.slab(x0 + T, x1 - T, c0, c0 + .1, z0 + T, z1 - T, hole, "SufitParter")
    g.slab(x0 + .05, ux - .05, c0 + .03, y1, uz + .05, z1 - .05, hole, "Strop")
    g.slab(x0 + T, ux - T, c1, c1 + .1, uz + T, z1 - T, name="Sufit")
    for (e, f), n in (((V(sx0, 0, sz0), V(sx0, 0, sz1)), V(1, 0, 0)), ((V(sx0, 0, sz0), V(sx1, 0, sz0)), V(0, 0, 1)), ((V(sx0, 0, sz1), V(sx1, 0, sz1)), V(0, 0, -1))):
        g.poly([e + V(0, c0, 0), f + V(0, c0, 0), f + V(0, y1, 0), e + V(0, y1, 0)], "@listwa_biala", n)
    g.stairs(sx0, sx1, sz0, sz1, y, y1, 15, tread="@drewno_jasne", riser="@front_bialy", side=wh, rail=False)
    g.wall_col("x", U1 + .03, sz0, sz1, c0, y1, .06, [])
    g.poly([V(U1, c0, sz0), V(U1, c0, sz1), V(U1, y1, sz1), V(U1, y1, sz0)], wh, V(-1, 0, 0))
    # szklana balustrada biegu i piętra
    k = (y1 - y) / (sz1 - sz0)
    up = lambda z: y + .19 + k * (z - sz0)
    x = sx0 + .04
    for i in range(4):
        e, f = sz0 + .06 + i * (sz1 - sz0 - .1) / 4, sz0 + .02 + (i + 1) * (sz1 - sz0 - .1) / 4
        g.poly([V(x, up(e) + .06, e), V(x, up(f) + .06, f), V(x, up(f) + .86, f), V(x, up(e) + .86, e)], "@szyba")
        for h in (e + .12, f - .12):
            g.box(x - .025, x + .025, up(h) - .12, up(h) + .16, h - .03, h + .03, "@rama_czarna")
    F.sweep(g, [V(x, up(sz0) + .88, sz0), V(x, up(sz1 - .05) + .88, sz1 - .05)], .024, "@rama_czarna", 10)
    glass_rail(g, (sx0 - .06, sz1 + .02), (sx0 - .06, sz0 - .06), y1, .98)
    # kuchnia z wyspą
    kitchen(g, X0, Z1, y, [("szafka", .5), ("zlew", 1.0), ("szuflady", .6), ("plyta", .6), ("szafka", .55), ("luka", .8)], front="@front_bialy", top="@blat_marmur", splash="@plytki_metro", win=(-7.3, -5.1, 1.68))
    hood(g, X0 + 2.40 + .0, Z1, y + 1.62) if False else None
    ix0, ix1, iz0, iz1 = -7.35, -5.05, 1.58, 2.26
    g.box(ix0 + .05, ix1 - .05, y, y + .90, iz0 + .16, iz1 - .04, "@front_bialy")
    for i in range(24):                              # ryflowany front wyspy
        xx = ix0 + .10 + i * (ix1 - ix0 - .20) / 23
        g.cyl(xx, iz0 + .16, y, y + .88, .042, "@front_bialy", 10, cap=False)
    g.soft_hexa([[[V(e, h, f) for f in (iz0, iz1)] for h in (y + .88, y + .94)] for e in (ix0, ix1)], "@blat_marmur", b=.012)
    for e in (ix0, ix1 - .05):
        g.box(e, e + .05, y, y + .88, iz0, iz1, "@blat_marmur")
    g.boxes.append(("Wyspa", ix0, ix1, y, y + .94, iz0, iz1))
    # łazienki
    sk = "res://nowe_assety/sink_pedestal.glb"
    toilet(g, "SedesParter", 1.55, y, Z1 - .37, 180)
    
    toilet(g, "SedesPietro", -1.75, y1, V0 + .37, 0)
    
    shower(g, U1 - .80, U1, -1.84 - .80, -1.84, y1)
    # lampy, włączniki, gniazda, kaloryfery, zasłony
    for n, lx, lz, e, r in (("Salon", -5.8, -1.3, 1.5, 5.6), ("Kuchnia", -6.2, 1.9, 1.3, 5.0), ("Hol", -2.5, -1.8, 1.0, 4.4), ("Hol2", -2.5, 2.9, .9, 4.0), ("Studio", .8, -.4, 1.5, 5.0), ("WC", .8, 3.0, .9, 3.0)):
        g.light("Lampa" + n, lx, c0, lz, e, r, (1, .92, .80), style="wisz" if n in ("Salon", "Kuchnia") else "klosz")
    for n, lx, lz, e, r in (("Sypialnia", -5.8, -1.6, 1.4, 5.4), ("Garderoba", -5.7, 2.2, 1.4, 5.2), ("Lazienka", -2.0, -2.7, 1.0, 3.2), ("Pietro", -2.4, 1.0, 1.1, 4.6)):
        g.light("Lampa" + n, lx, c1, lz, e, r, (1, .92, .80), style="wisz" if n == "Sypialnia" else "klosz")
    for q_ in (("x", H0, 1, -1.35, y), ("x", H1, -1, -2.68, y) if False else ("x", b, 1, -1.52, y), ("x", B - P / 2, -1, .10, y1), ("x", B - P / 2, -1, 1.10, y1), ("x", B + P / 2, 1, -1.42, y1)):
        g.switch(*q_)
    for q_ in (("x", a, -1, -1.2, y), ("z", 2.08, -1, 1.6, y), ("x", b, 1, .9, y), ("z", .40, -1, -4.2, y1), ("x", X0, 1, .9, y)):
        g.socket(*q_)
    for q_ in (("z", Z0, 1, -6.0, y + 2.40, 3.9), ("z", V0, 1, -5.8, y1 + 2.38, 3.9), ("z", Z1, -1, -5.7, y1 + 2.36, 2.6)):
        curtain_rod(g, *q_)
    s = g.slot
    # salon i kuchnia
    s("Sofa", "m_sofa_biala", X0 + .60, y, -1.30, 90)
    s("Stolik", "m_stolik_marmur", -5.95, y, -1.30)
    s("Rtv", "m_szafka_rtv", a - .30, y, -1.86, 270); s("Telewizor", "m_telewizor", a - .30, y, -1.86, 270, "Rtv")
    s("Jajo", "m_fotel_jajo", -7.56, y, .42, 90)
    s("Roslina1", "roslina_doniczkowa", -7.70, y, -2.58 + .12) if False else None
    for i, e in enumerate((-6.72, -6.02, -5.32)):
        s(f"Hoker{i + 1}", "m_hoker", e, y, 1.24, 0)
    s("Ekspres", "m_ekspres", -5.45, y + .94, 1.95, 180)
    s("Lodowka", "m_lodowka", X0 + 3.65, y, Z1 - .42, 180)
    s("Popiersie", "m_popiersie", a - .36, y, 3.06, 270)
    s("Mikrofala", "m_mikrofalowka", X0 + .32, y + .90, Z1 - .24, 180)
    # hol
    s("Paczki1", "m_paczki", H0 + .36, y, 3.50, 90); s("Paczki2", "m_paczki", H0 + .34, y, 2.80, 90)
    s("LustroHol", "m_lustro", H0 + .30, y, -2.05, 90)
    # studio
    s("Tlo", "m_tlo", .82, y, 1.62, 180)
    s("Ring1", "m_lampa_ring", .66, y, .30, 10); s("Ring2", "m_lampa_ring", 1.38, y, .0, -12)
    s("Komoda", "m_komoda", b + .28, y, .55, 90) if False else s("Komoda", "m_komoda", 1.45, y, Z0 + .29, 0)
    s("Neon", "m_neon", 1.45, y, Z0 + .29, 0, "Komoda")
    s("Paczki3", "m_paczki", 1.84, y, .64, 270)
    # sypialnia
    s("Lozko", "m_lozko_glamour", -5.95, y1, .40 - 1.12, 180)
    s("NocnaL", "m_szafka_nocna", -7.20, y1, .15, 180); s("NocnaP", "m_szafka_nocna", -4.70, y1, .15, 180)
    s("Lampka", "lampka_biurkowa", -4.70, y1, .15, 180, "NocnaP")
    s("Toaletka", "m_toaletka_led", X0 + .28, y1, -2.35, 90)
    s("Lustro", "m_lustro", -3.72, y1, -3.10, 305)
    s("Roslina2", "roslina_doniczkowa", -3.68, y1, -1.60)
    # garderoba
    s("Ubrania1", "m_ubrania", -7.35, y1, .86, 0); s("Ubrania2", "m_ubrania", -5.85, y1, .86, 0)
    s("Ubrania3", "m_ubrania", X0 + .34, y1, 2.45, 90)
    s("Szafa", "m_szafa", -4.00, y1, Z1 - .40, 180)
    s("Paczki4", "m_paczki", -6.90, y1, 3.55, 180); s("Paczki5", "m_paczki", -6.15, y1, 3.55, 180); s("Paczki6", "m_paczki", -5.40, y1, 3.55, 180)
    s("Walizka", "m_walizka", -4.35, y1, .72, 0)
    s("Manekin", "m_manekin", -7.58, y1, 3.46, 140)
    # taras na dachu i basen
    s("LezakGora", "m_lezak", 1.38, y1, .42, 90); s("RoslinaTaras", "roslina_doniczkowa", 2.35, y1, 3.10); s("Jajo2", "m_fotel_jajo", .28, y1, -1.72, 60)
    s("Lezak1", "m_lezak", 4.75, y, 3.32, 90); s("Lezak2", "m_lezak", 2.98, y, 2.55, 0)
    s("Parasol", "m_parasol", 7.52, y, 3.08)
    s("Flaming", "m_flaming", 6.10, .44, -.40, 210)
    s("RoslinaBasen", "roslina_doniczkowa", 7.30, y, -3.76); s("RoslinaWejscie", "roslina_doniczkowa", -.85, y, -3.35)
    g.zones = [(X0, X1, y - .1, c0, Z0, Z1), (X0, U1, y1 - .1, c1, V0, Z1)]


BUILD = {"willa": willa, "rozwod": rozwod, "babcia": babcia, "tesciowa": tesciowa}


def prism(axis, a0, a1, ridge, *eaves):
    """Dach dwuspadowy z wymiarów: kalenica (b, y), okapy i spód (b, y) - dla domów z gotowych modeli."""
    return [q for a in (a0, a1) for b, y in (ridge, *eaves) for q in ((a, y, b) if axis == "x" else (b, y, a))]


# domki z assets/models/suburban (wymiary połaci zmierzone w modelu, skala 8,5)
SUBURBAN = {
    "building-type-h": [prism("x", -5.52, 5.52, (0, 6.27), (-3.89, 3.35), (3.89, 3.35), (-3.89, 3.1), (3.89, 3.1))],
    "building-type-a": [prism("x", -5.52, 5.52, (.48, 5.39), (-3.42, 3.44), (4.37, 3.44), (-3.42, 3.1), (4.37, 3.1)),
                        prism("x", -2.12, 2.12, (.48, 7.09), (-3.42, 5.14), (4.37, 5.14), (-3.09, 3.3), (4.05, 3.3))],
    "building-type-d": [prism("x", -4.18, 6.87, (.48, 9.67), (-3.42, 6.75), (4.37, 6.75), (-3.42, 6.6), (4.37, 6.6)),
                        prism("z", -3.16, -.2, (1.34, 9.16), (.07, 8.21), (2.62, 8.21), (.2, 7.0), (2.5, 7.0)),
                        prism("z", -3.18, 4.13, (-3.76, 4.51), (-7.46, 3.59), (-7.46, 3.47), (-3.76, 3.62)),
                        prism("x", -.36, 3.04, (-2.92, 3.40), (-4.18, 3.02), (-4.18, 2.9), (-2.92, 3.28))],
}


def one_roof(n):
    """Kolizja dachu jednego domu, bez zapisywania modelu i sceny."""
    import rek as R
    R.DRY = True
    made, init = [], Walk.__init__
    Walk.__init__ = lambda self, *a, **k: (init(self, *a, **k), made.append(self))[0]
    Walk.write = lambda self, path: None
    Walk.scene = lambda self, *a, **k: None
    try:
        BUILD[n]()
    except Exception as e:          # wnętrze dachu nie zmienia
        print("UWAGA", n, "wnętrze się nie zbudowało:", repr(e))
    g = [q for q in made if q.name == n][-1]
    pieces = g.roof()
    for h in pieces:                # w pokoju nie może być bryły dachu (daszek nad wejściem wchodzi w dach domu)
        box = len(h) == 6
        for pts, y0, y1 in g.rooms:
            x, z = [p[0] for p in pts], [p[1] for p in pts]
            for i in ([] if box else range(0, len(h), 3)):
                if min(x) < h[i] < max(x) and min(z) < h[i + 2] < max(z) and y0 < h[i + 1] < y1 + .02:
                    h[i + 1] = round(y1 + .02, 2)
            xs, ys, zs = (h[0:2], h[2:4], h[4:6]) if box else (h[0::3], h[1::3], h[2::3])
            if min(max(xs), max(x)) - max(min(xs), min(x)) > .2 and min(max(zs), max(z)) - max(min(zs), min(z)) > .2 and min(max(ys), y1) - max(min(ys), y0) > .06:
                print("UWAGA", n, "dach w pokoju", [round(v, 2) for v in (min(ys), max(ys), y0, y1)], h[:6])
    return n, pieces


def roofs(only=()):
    """Bez nazw liczy wszystkie domy (ok. 2 min), z nazwami tylko podane, reszta zostaje z pliku."""
    import json
    from multiprocessing import Pool
    path = "scripts/houses/house_roofs.gd"
    rows = {}
    if only:
        for line in open(path, encoding="utf-8"):
            if line.startswith('\t"'):
                rows.update(json.loads("{" + line.strip().rstrip(",") + "}"))
    with Pool(3) as pool:
        rows.update(pool.map(one_roof, list(only or BUILD), chunksize=1))
    rows.update(SUBURBAN)
    rows = [(n, p) for n, p in rows.items() if p]
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("class_name HouseRoofs\nextends RefCounted\n## PLIK GENEROWANY przez tools/buildings/missions.py --dachy - nie poprawiaj ręcznie.\n"
                "## Kolizje dachów domów ze zleceń (zapis jak \"roof\" w BuildingCatalog), zakłada je WalkinShell (i ModelShell).\n\nconst DATA: Dictionary = {\n"
                + "".join(f'\t"{n}": {p},\n' for n, p in rows) + "}\n")
    print("dachy:", ", ".join(n for n, _ in rows))


def main():
    import missions_city
    import missions_port
    import missions_special
    for q in (missions_city, missions_port, missions_special):
        BUILD.update(q.BUILD)
    if "--dachy" in sys.argv:
        return roofs([a for a in sys.argv[1:] if a != "--dachy"])
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or ["drzwi", *BUILD]
    for n in names:
        if n == "drzwi":
            leaves(); missions_city.leaves(); missions_port.leaves(); missions_special.leaves()
        else:
            BUILD[n]()


if __name__ == "__main__":
    main()
