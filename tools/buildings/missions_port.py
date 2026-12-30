"""Budynki ze zleceń w przemyśle i porcie (PLAN_ZLECEN.md). Uruchamiane przez missions.py - tam opis i wspólne klocki."""
import math
import random

import numpy as np

import cold as C
import fittings as F
import scrapkit as SK
import millkit as MK
from rek import rek
from geo import Facade, V
from missions import OUT, RES, SCN, R4, leaf_base, lever, mirror, thresholds, toilet
from missions import head_of as HEAD, node as NODE
from stapl import frame
from missions_city import bottle, counter, puddle, sculptor, slip_node
from walkin import T, Walk


def steel_leaf(name, w, h, slot, cell, atlas, window=False):
    """Stalowe drzwi z odbojnikiem, zawiasami i tabliczką."""
    g, a, b = leaf_base(name)
    g.box(-.026, .026, 0, h, -w / 2, w / 2, slot)
    for f in (a, b):
        f.o = f.o + f.n * .006
        s = f.u[2]
        F.rb(f, -w / 2 + .03, w / 2 - .03, .03, .34, 0, .004, "@stal", .003)
        F.rb(f, -w / 2 + .07, w / 2 - .07, .42, h - .08, -.002, .008, slot, .008)
        lever(f, s * (w / 2 - .07), 1.04, -s, "@bl_czarna")
        for v in (.25, h - .25):
            F.lathe(g, f.P(-s * (w / 2 - .015), v - .06, .008), (0, 1, 0), [(0, 0), (.014, 0), (.014, .12), (0, .12)], "@stal", 10)
        if window:
            F.rb(f, -.17, .17, 1.35, 1.83, .006, .018, "@bl_czarna", .006)
            f.quad(-.14, .14, 1.38, 1.80, .019, "glass_block", "d")
        g.decal_on(f, 0, (.62 if window else 1.32), min(.62, w * .62), min(.62, w * .62), cell, 0, .012, atlas)
    g.write(f"{OUT}/{name}.glb")


def leaves():
    steel_leaf("drzwi_nabrzeze", 1.10, 2.20, "@bl_niebieska", 12, "port", True)
    steel_leaf("drzwi_biuro_port", 1.00, 2.10, "@tk_szary", 7, "port")
    steel_leaf("drzwi_fabryka", 1.40, 2.35, "@tk_zielen", 10, "fabryka", True)
    steel_leaf("drzwi_szatnia", 0.95, 2.10, "@tk_zielen", 7, "fabryka")
    steel_leaf("drzwi_dyspozytor", 1.00, 2.10, "@tk_szary", 10, "chlodnia")
    steel_leaf("drzwi_chlodnia", 1.10, 2.20, "@bl_niebieska", 14, "chlodnia", True)
    freezer_leaf()
    steel_leaf("drzwi_zlom", 0.95, 2.05, "@bl_niebieska", 4, "zlom", True)
    press_jaw()
    steel_leaf("drzwi_prezes", 1.15, 2.10, "@drewno_mahon", 3, "fabryka")


def freezer_leaf():
    """Drzwi komory: gruba izolowana płyta, zawiasy na pół metra i dźwignia jak w sejfie."""
    w, h = 1.70, 2.35
    g, a, b = leaf_base("drzwi_komora")
    g.soft_hexa([[[V(x, y, z) for z in (-w / 2, w / 2)] for y in (0, h)] for x in (-.055, .055)], "@bl_biala", b=.020)
    for f, front in ((a, True), (b, False)):
        f.o = f.o + f.n * .035
        s = f.u[2]
        F.rb(f, -w / 2 + .05, w / 2 - .05, .04, .46, -.002, .008, "@stal", .004)
        F.rb(f, -w / 2 + .10, w / 2 - .10, .60, h - .12, -.002, .012, "@bl_blekit", .014)
        u = s * (w / 2 - .16)
        F.rb(f, u - .05, u + .05, .92, 1.22, .010, .030, "@bl_czarna", .010); F.sweep(g, [f.P(u, 1.12, .03), f.P(u, 1.12, .10), f.P(u - s * .24, 1.05, .11)], .020, "@bl_czerwona", 12)
        for v in (.36, h - .36):
            F.rb(f, min(-s * (w / 2 - .02), -s * (w / 2 - .52)), max(-s * (w / 2 - .02), -s * (w / 2 - .52)), v - .045, v + .045, .008, .024, "@stal", .008)
            for q in (.10, .26, .42):
                F.lathe(g, f.P(-s * (w / 2 - q), v, .024), f.n, [(.014, 0), (.012, .008), (0, .009)], "@chrom", 10)
        g.decal_on(f, 0, 1.28, .80, .80, 2 if front else 4, 0, .016, "chlodnia")
        r = random.Random(4)
        for i in range(11):                                              # szron przy progu
            q = -w / 2 + .12 + i * (w - .24) / 10
            F.lathe(g, f.P(q, .06 + r.uniform(0, .05), .006), f.n, [(r.uniform(.05, .09), 0), (.03, .008), (0, .010)], "@szron", 12)
    g.write(f"{OUT}/drzwi_komora.glb")


def press_jaw():
    """Szczęka zgniatarki: gruba płyta z zębami, siłownikami z tyłu i pasami ostrzegawczymi. Zęby w stronę +Z."""
    from walkin import Walk as W
    g = W("zgniatarka_szczeka")
    w, h = .86, 1.70
    g.soft_hexa([[[V(x, y, z) for z in (-.16, -.02)] for y in (.03, h)] for x in (-w, w)], "@tk_szary", b=.020)
    f = Facade(g, V(0, 0, -.02), V(0, 0, 1), 1, 0, 2, "@stal")
    for i in range(6):
        for j in range(6):
            u, v = -w + .17 + i * .276, .20 + j * .265
            F.lathe(g, f.P(u, v, 0), f.n, [(.075, 0), (.070, .012), (.012, .085), (0, .088)], "@stal", 4)
    for i in range(12):
        F.rb(f, -w + .01 + i * .1415, -w + .01 + (i + 1) * .1415, h - .115, h - .015, -.002, .010, "@zolty" if i % 2 else "@bl_czarna", .002)
    g.write(f"{OUT}/zgniatarka_szczeka.glb")


def ribs(g, ax, c, side, a0, a1, y0, y1, slot, holes=(), step=.30, d=.05, bands=()):
    """Wewnętrzna strona blachy trapezowej: pionowe garby; holes = (a0, a1, y0, y1) z pominiętymi żebrami."""
    a = a0 + step / 2
    while a < a1 - .05:
        lo, hi = y0, y1
        for h0, h1, v0, v1 in holes:
            if h0 - .10 < a < h1 + .10:
                if v0 > y0 + .3:
                    f = g.on_wall(ax, c, side, a); f.box(-.055, .055, y0, v0 - .06, 0, d, slot)
                lo = max(lo, v1 + .10)
        if lo < hi - .1:
            f = g.on_wall(ax, c, side, a)
            for v0, v1, sl in bands or ((y0, y1, slot),):                    # pasy malowane w poprzek żeber
                if min(hi, v1) - max(lo, v0) > .02:
                    f.box(-.055, .055, max(lo, v0), min(hi, v1), 0, d, sl)
        a += step


def truss(g, x, z0, z1, y, h=.55, slot="@stal"):
    """Kratownica dachowa w poprzek hali."""
    for v in (0, h):
        g.box(x - .05, x + .05, y + v - .04, y + v + .04, z0, z1, slot)
    n = 8
    for i in range(n):
        a, b = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
        F.sweep(g, [V(x, y, a), V(x, y + h, b)] if i % 2 else [V(x, y + h, a), V(x, y, b)], .022, slot, 8)
    for z in (z0 + .06, z1 - .06):
        g.box(x - .09, x + .09, y - .10, y + h + .06, z - .06, z + .06, slot)


def hall_lamp(g, name, x, z, c, y, e=2.2, r=7.5, col=(1, .90, .74)):
    """Przemysłowy klosz na pręcie."""
    F.sweep(g, [V(x, c, z), V(x, y + .22, z)], .012, "@stal", 8)
    F.lathe(g, (x, y, z), (0, 1, 0), [(.26, 0), (.265, .012), (.17, .13), (.07, .19), (.06, .26), (0, .27)], "@emalia", 26)
    F.lathe(g, (x, y + .012, z), (0, 1, 0), [(0, .065), (.12, .06), (.245, 0)], "@klosz", 26)      # wnętrze klosza patrzy w dół
    F.lathe(g, (x, y - .02, z), (0, 1, 0), [(0, 0), (.055, .01), (.065, .06), (0, .08)], "@swiatlo", 16)
    g.lamps.append((name, x, y - .25, z, e, r, col))


def rack(g, x0, x1, z0, z1, y, levels, bays, name, slot="@bl_niebieska", beam="@pomarancz"):
    """Regał paletowy wzdłuż Z: słupy z krzyżulcami, pomarańczowe belki, kratowe półki."""
    for i in range(bays + 1):
        z = z0 + .05 + (z1 - z0 - .10) * i / bays
        for x in (x0 + .045, x1 - .045):
            g.box(x - .045, x + .045, y, y + levels[-1] + .35, z - .045, z + .045, slot); g.box(x - .08, x + .08, y, y + .015, z - .08, z + .08, "@stal")
        for k in range(4):
            v0, v1 = y + .2 + (levels[-1] - .1) * k / 4, y + .2 + (levels[-1] - .1) * (k + 1) / 4
            F.sweep(g, [V(x0 + .045, v0 if k % 2 else v1, z), V(x1 - .045, v1 if k % 2 else v0, z)], .016, slot, 7)
        g.boxes.append((name, x0, x1, y, y + levels[-1] + .35, z - .05, z + .05))
    for v in levels:
        for x in (x0 + .045, x1 - .045):
            g.box(x - .03, x + .03, y + v - .12, y + v - .01, z0 + .05, z1 - .05, beam)
        g.box(x0 + .02, x1 - .02, y + v - .01, y + v, z0 + .05, z1 - .05, "@drewno_jasne")
        g.boxes.append((name + "Polka", x0, x1, y + v - .12, y + v, z0, z1))


def pallet(g, x, z, y, w=.60, d=.40, slot="@drewno_jasne"):
    for i in range(5):
        a = x - w + 2 * w * (i + .5) / 5; q = min(.10, w / 5 * .80)
        g.box(a - q, a + q, y + .10, y + .125, z - d, z + d, slot)
    for q in (-1, 0, 1):
        g.box(x - w, x + w, y, y + .02, z + q * (d - .06) - .05, z + q * (d - .06) + .05, slot)
        for p in (-1, 0, 1):
            g.box(x + p * (w - .07) - .07, x + p * (w - .07) + .07, y + .02, y + .10, z + q * (d - .06) - .05, z + q * (d - .06) + .05, "@drewno_ciemne")


def carton(g, x0, x1, y0, y1, z0, z1, tape=True):
    g.soft_hexa([[[V(a, b, d) for d in (z0, z1)] for b in (y0, y1)] for a in (x0, x1)], "@karton", b=.010)
    if tape:
        m = (z0 + z1) / 2
        g.box(x0 + .01, x1 - .01, y1 - .001, y1 + .003, m - .03, m + .03, "@tasma", "d")
        for x, s in ((x0, -1), (x1, 1)):
            g.box(*sorted((x, x + s * .003)), y1 - .12, y1, m - .03, m + .03, "@tasma", "d")


def container(g, x0, x1, z0, z1, y, h, slot, cell):
    """Kontener morski otwarty od wschodu (+X): blacha w fale, narożniki, drzwi na oścież."""
    t = .05
    for z, s in ((z0, 1), (z1, -1)):
        a, b = sorted((z, z + s * t))
        g.box(x0, x1, y, y + h, a, b, slot); g.boxes.append(("Kontener", x0, x1, y, y + h, a, b))
        n = round((x1 - x0) / .28)
        for i in range(n):
            u = x0 + (x1 - x0) * (i + .5) / n
            for q, w in ((z - s * .03, z), (z + s * t, z + s * (t + .025))):
                g.box(u - .07, u + .07, y + .12, y + h - .12, *sorted((q, w)), slot)
    g.box(x0, x0 + t, y, y + h, z0, z1, slot); g.boxes.append(("Kontener", x0, x0 + t, y, y + h, z0, z1))
    g.box(x0, x1, y + h - t, y + h, z0, z1, slot); g.boxes.append(("KontenerDach", x0, x1, y + h - t, y + h, z0, z1))
    g.box(x0 + t, x1, y + .002, y + .014, z0 + t, z1 - t, "@drewno_ciemne")
    for z in (z0, z1):
        g.box(x0 - .02, x1 + .02, y + h - .09, y + h + .02, z - .05, z + .05, slot); g.box(x0 - .02, x1 + .02, y, y + .10, z - .05, z + .05, slot)
        for x in (x0, x1):
            g.box(x - .06, x + .06, y, y + h, z - .06, z + .06, slot)
            for v in (0, h - .11):
                g.box(x - .08, x + .08, y + v, y + v + .13, z - .08, z + .08, "@stal")
    g.box(x1 - .06, x1 + .05, y + h - .12, y + h + .02, z0, z1, slot)
    f = Facade(g, V((x0 + x1) / 2 + .9, y, z0 - .032), V(0, 0, -1), 1, 0, 2, slot)
    g.decal_on(f, 0, .55, 1.55, 1.55, cell, 0, .004, "port")
    w = (z1 - z0) / 2 - .02                                              # skrzydła odchylone na zewnątrz
    for z, s in ((z0 - .06, -1),):
        a = math.radians(158)
        u, nn = V(-math.cos(math.radians(22)), 0, s * math.sin(math.radians(22))), V(s * -math.sin(math.radians(22)), 0, -math.cos(math.radians(22)))
        o = V(x1 + .02, y, z)
        g.hexa([[[o + u * a_ + V(0, b, 0) + nn * c for c in (-.03, .03)] for b in (.06, h - .08)] for a_ in (.02, w)], slot)
        for i in range(3):          # skos skrzydła z trzech klocków, żeby nie dało się przez nie przejść
            p, q = o + u * (.02 + (w - .02) * i / 3), o + u * (.02 + (w - .02) * (i + 1) / 3)
            g.boxes.append(("KontenerDrzwi", min(p[0], q[0]), max(p[0], q[0]), y + .06, y + h - .08, min(p[2], q[2]) - .02, max(p[2], q[2]) + .02))
        for v in (.30, .62):
            for q in (-.05, .05):
                F.sweep(g, [o + u * w * v + nn * q + V(0, .12, 0), o + u * w * v + nn * q + V(0, h - .14, 0)], .015, "@stal", 8)
            p = o + u * w * v + nn * .06 + V(0, 1.05, 0)
            F.sweep(g, [p, p + u * .20], .012, "@stal", 8)
            for b in (.16, h * .5, h - .22):                              # obejmy drągów
                g.soft_hexa([[[o + u * (w * v + e * .05) + V(0, b + q * .035, 0) + nn * k for k in (.028, .078)] for q in (-1, 1)] for e in (-1, 1)], "@stal", b=.005)
        for k in (.028, -.052):                                           # wytłoczone pola skrzydła, z obu stron
            for i in range(4):
                a, b = .10 + (w - .12) * i / 4, .10 + (w - .12) * (i + 1) / 4 - .05; g.soft_hexa([[[o + u * e + V(0, q, 0) + nn * (k + j * .024) for j in (0, 1)] for q in (.22, h - .26)] for e in (a, b)], slot, b=.008)
            g.soft_hexa([[[o + u * e + V(0, q, 0) + nn * (k + j * .024) for j in (0, 1)] for q in (.09, .18)] for e in (.06, w - .03)], slot, b=.008)


def magazyn():
    """"Nabrzeże 13": blaszana hala z bramą, kontenerem, regałem paletowym i biurem, w którym nikt nic nie wie."""
    g = sculptor(Walk("magazyn"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, B = .04, 5.20, 5.55
    m = g.mass(x0, x1, z0, z1, 0, B, "corr")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "concrete"); f.zone(.75, "corr")
    n.garage(-.60, 2.6, 2.30, "garage", sur="yellow", name="BramaHali")
    n.door(4.10, 1.10, 2.20, y, light=0, fr="yellow", rev="metal_dark", leaf="drzwi_nabrzeze", hinge=1, lamp=False, name="Wejscie")
    Facade.garage(n, -5.4, 3.1, 3.1, "garage", reg=False, sur="yellow")
    n.win(7.05, y + 1.05, 1.5, 1.05, nx=2, fr="frame_dark", sill="metal_dark", rev="metal_dark")
    for i in range(8):                                                    # krata w oknie biura
        n.box(6.25 + i * .22, 6.28 + i * .22, 1.02, 2.20, .10, .13, "metal_dark", "d")
    for v in (1.05, 1.60, 2.14):
        n.box(6.21, 7.89, v, v + .03, .10, .13, "metal_dark", "d")
    for u in (-6.9, -3.9, -.6, 2.6, 6.1):                                   # brudne pasy świetlne pod okapem
        n.quad(u - 1.05, u + 1.05, 4.35, 5.0, .012, "glass_block"); n.box(u - 1.12, u + 1.12, 4.28, 4.35, 0, .06, "metal_dark"); n.box(u - 1.12, u + 1.12, 5.0, 5.07, 0, .06, "metal_dark")
    for u in (-6.3, -2.1, 2.1, 6.3):
        s.quad(u - 1.3, u + 1.3, 4.35, 5.0, .012, "glass_block"); s.box(u - 1.38, u + 1.38, 4.28, 4.35, 0, .06, "metal_dark"); s.box(u - 1.38, u + 1.38, 5.0, 5.07, 0, .06, "metal_dark")
    s.box(-.5, .5, .04, 2.1, 0, .05, "metal_dark")
    for u in (-2.12, .92):                                                # odbojniki w paski przy bramie
        for i in range(5):
            n.box(u - .09, u + .09, .02 + i * .19, .21 + i * .19, .05, .24, "yellow" if i % 2 else "black", "d")
    # szyld, kotwica, koło ratunkowe
    g.decal_on(n, .45, 2.62, 2.35, 2.35, 0, 0, .10, "port")
    n.box(-.72, 1.62, 3.03, 4.64, .02, .09, "metal_dark")
    n.box(-9.0, 9.0, B - .30, B - .02, 0, .10, "metal_dark")
    A = lambda u, v: n.P(5.55 + u, 3.15 + v, .10)
    F.sweep(g, [A(0, -.55), A(0, .62)], .055, "@zeliwo", 10); F.sweep(g, [A(-.32, .36), A(.32, .36)], .045, "@zeliwo", 10)
    F.sweep(g, [A(-.52 * math.cos(t), -.12 - .46 * math.sin(t)) for t in (math.pi * i / 16 for i in range(17))], .055, "@zeliwo", 10)
    F.sweep(g, [A(.12 * math.cos(math.tau * i / 18), .73 + .12 * math.sin(math.tau * i / 18)) for i in range(19)], .032, "@zeliwo", 8)
    for q in (-1, 1):
        g.poly([A(q * .36, .02), A(q * .66, .02), A(q * .52, .22)], "@zeliwo", n.n)
    c0 = n.P(2.85, 1.55, .09)
    for i in range(8):
        k = [c0 + n.u * .30 * math.cos(t) + V(0, .30 * math.sin(t), 0) for t in (math.tau * (i + j / 5) / 8 for j in range(6))]
        F.sweep(g, k, .075, "@bl_czerwona" if i % 2 else "@bl_biala", 12)
    # dach: niska połać z wywietrznikami
    m.gable_ends(1.15, "x")
    g.gable(x0, x1, z0, z1, B, 1.15, "x", eave=.35, verge=.25, slot="corr_grey", soffit="metal_dark")
    for x in (-5.5, 0, 5.5):
        F.lathe(g, (x, B + 1.05, .8), (0, 1, 0), [(.26, 0), (.26, .30), (.40, .36), (.42, .62), (.20, .80), (0, .82)], "@stal", 20)
    port_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "ind"
    g.finish()
    g.write(f"{OUT}/magazyn.glb")
    g.mission = {"mission_title": "Don't Ask What's Inside", "mission_pay": 1.25, "mission_time": 1.0, "district": 2, "contraband": True,
                 "mission_text": "Unmarked crates. One leaks, one ticks, one barks. The client pays well and doesn't like questions. We don't like answers either. Stay well away from patrol cars, and if they're looking, stop and pretend you're parked."}
    g.scene(f"{SCN}/magazyn.tscn", RES + "magazyn.glb", "port warehouse", (0, 3, 2, 13), B + 2.4, weight=1.0)


def port_inside(g, x0, x1, z0, z1, y, c):
    import cold as C
    import port as O
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xo, zo = -5.30, .30                                                   # biuro w rogu od ulicy
    BL, W_ = "@bl_czarna", "@tk_szary"
    g.inner_door("DrzwiBiuro", "x", xo, -.60, y, w=1.0, h=2.1, hinge=-1, swing=-1, leaf="drzwi_biuro_port", slot="@zolty")
    g.room([(X0, Z1), (X0, zo + h), (xo + h, zo + h), (xo + h, Z0), (X1, Z0), (X1, Z1)], y, c, "@bl_biala", "@beton_garaz", ceil="@sciana_grafit", skirt=None)
    g.room(R4(X0, xo - h, Z0, zo - h), y, 2.75, "@sciana_krem", "@linoleum", skirt=BL)
    thresholds(g, "@stal")
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .056, "port")
    r = random.Random(13)
    # blacha w fale od środka, słupy i kratownice
    B_ = ((y, y + 1.10, "@tk_granat"), (y + 1.10, y + 1.24, "@bl_czerwona"), (y + 1.24, c, "@bl_biala"))
    ribs(g, "z", Z0, 1, xo + h, X1, y, c, W_, ((-.75, 1.95, 0, 2.5), (-4.70, -3.50, 0, 2.35)), bands=B_); ribs(g, "z", Z1, -1, X0, X1, y, c, W_, bands=B_); ribs(g, "x", X1, -1, Z0, Z1, y, c, W_, bands=B_); ribs(g, "x", X0, 1, zo + h, Z1, y, c, W_, bands=B_)
    for x in (-2.75, 2.75, 5.9):
        truss(g, x, Z0 + .02, Z1 - .02, c - .66)
        for z in (Z0 + .07, Z1 - .07):
            if not (x < 0 and z > 0):
                g.box(x - .10, x + .10, y, c - .1, z - .07, z + .07, "@stal"); g.boxes.append(("Slup", x - .10, x + .10, y, c, z - .07, z + .07))
    for x, z, nm in ((-.9, .8, "A"), (4.4, .8, "B")):
        hall_lamp(g, f"LampaHala{nm}", x, z, c - .1, 3.65)
    g.light("LampaBiuro", -7.0, 2.75, -1.1, 1.1, 4.2, (1, .90, .72), style="rura")
    g.lamps.append(("LampaKontener", -5.2, y + 2.15, 2.9, .7, 3.6, (1, .72, .42)))
    F.lathe(g, (-5.2, y + 2.50, 2.9), (0, -1, 0), [(0, 0), (.05, 0), (.05, .03), (.03, .05), (.045, .12), (0, .16)], "@klosz", 14)
    # żółte linie na posadzce, numery stanowisk
    for a, b, d, e in ((-2.35, 5.0, -.42, -.34), (-2.35, 5.0, 2.72, 2.80), (-2.35, -2.27, -.42, 2.80), (4.92, 5.0, -.42, 2.80)):
        g.box(a, b, y, y + .003, d, e, "@zolty", "d")
    for i in range(16):
        a = -.60 + i * .15                                               # pasy ostrzegawcze za bramą
        g.box(a, a + .15, y, y + .003, -2.40, -2.22, "@zolty" if i % 2 else "@bl_czarna", "d")
    # kontener "OWOCE", regał paletowy z ładunkiem
    with rek(g, "kontener_owoce") as q:
        container(q, -8.50, -2.95, 1.72, 4.02, y, 2.62, "@bl_czerwona", 11)
    with rek(g, "kontener_misie") as q:
        O.closed_container(q, -8.50, -2.95, 1.72, 4.02, y + 2.66, 2.20, "@bl_mieta", 9)
    with rek(g, "stolik_karty") as q:
        O.card_table(q, -4.02, .86, y)
    with rek(g, "nie_tygrys") as q:
        O.not_a_tiger(q, -1.98, -2.08, y)
    with rek(g, "mewy") as q:
        O.gull(q, -3.10, y + 4.875, 2.35, 20, 1.25); O.gull(q, -1.75, y + .432, 3.52, 60, 1.1); O.gull(q, 7.86, y + 1.852, .25, 200, 1.1)
    with rek(g, "kaczka_port") as q:
        O.duck(q, 5.50, y + .006, .60, 150, 1.5)
    # rzeczy z nowe_assety: wózek widłowy, opony, pachołki, wózek ręczny, palety
    N_ = "res://nowe_assety/"
    g.prop("WozekWidlowy", N_ + "forklift_yellow.glb", 3.90, y + .200, -1.90, 0, 2.5, False); g.boxes += [("WozekWidlowyBryla", 3.35, 5.15, y, y + .95, -2.46, -1.34), ("WozekWidlowyDach", 3.35, 4.6, y + 1.45, y + 1.6, -2.40, -1.40), ("WozekWidly", 2.65, 3.35, y, y + .20, -2.25, -1.55)]
    g.prop("OponySiedzisko", N_ + "tires_stack.glb", -4.82, y, .64, 20, .42, False)
    for i, (a, b, w) in enumerate(((2.35, -1.15, 10), (5.45, -1.10, 40), (6.95, -2.35, 0))):
        g.prop(f"Pacholek{i}", N_ + "traffic_cone.glb", a, y, b, w, .52, True)
    g.prop("WozekReczny", N_ + "hand_truck.glb", 6.35, y, -2.10, 180, 1.12, True); g.prop("PaletyPort", N_ + "pallet_wooden.glb", -2.05, y, 3.58, 0, 1.02, True)
    O.puddle(g, 5.55, .62, y, .55, 3); O.puddle(g, .25, -1.35, y, .42, 8)
    for a, b, n, sd in ((-.55, 2.75, 26, 1), (5.2, 2.95, 30, 2), (-2.0, -1.25, 22, 3), (7.2, .9, 22, 4)):
        O.worms(g, a, b, y, n, sd)
    with rek(g, "regal_port") as q:
        rack(q, 7.62, 8.60, -2.40, 4.02, y, (1.85, 3.15), 3, "Regal")
        for v, z, k in ((1.85, -1.75, 0), (1.85, .80, 1), (1.85, 2.9, 2), (3.15, -1.1, 2), (3.15, 1.4, 0), (3.15, 3.2, 1)):
            pallet(q, 8.11, z, y + v, .44, .50)
            b = y + v + .125
            if k == 0:
                for i in range(2):
                    for j in range(2):
                        C.box(q, 7.72 + i * .40, 8.08 + i * .40, b, b + .34, z - .44 + j * .44, z - .04 + j * .44, (2, 14, 11, 15)[(i + j * 2 + int(v * 3)) % 4], "-x", r, atlas="port2")
                C.box(q, 7.80, 8.24, b + .34, b + .66, z - .28, z + .16, 10, "-x", r, atlas="port2")
            elif k == 1:                                                     # worki
                for j in range(3):
                    for i in range(2):
                        q_ = V(8.11, b + .075 + j * .135, z - .22 + i * .44)
                        q.loft([(q_ - V(.38, 0, 0), V(0, .03, 0), V(0, 0, .10)), (q_ - V(.34, 0, 0), V(0, .072, 0), V(0, 0, .19)), (q_, V(0, .080, 0), V(0, 0, .215)), (q_ + V(.34, 0, 0), V(0, .072, 0), V(0, 0, .19)), (q_ + V(.38, 0, 0), V(0, .03, 0), V(0, 0, .10))], "tk_krem" if j % 2 else "sznur", 18)
            else:
                for i in range(2):
                    for j in range(2):
                        F.lathe(q, (7.90 + i * .42, b, z - .22 + j * .44), (0, 1, 0), [(0, 0), (.185, 0), (.19, .02), (.18, .03), (.18, .24), (.19, .25), (.18, .26), (.18, .46), (.19, .48), (.17, .50), (.16, .485), (0, .485)], ("@bl_niebieska", "@zolty", "@tk_zielen", "@bl_niebieska")[i * 2 + j], 22)
    for j, x in enumerate((5.35, 5.68)):                                   # zwoje liny na hakach
        f = g.on_wall("z", Z0, 1, x)
        F.rb(f, -.03, .03, 1.78, 1.90, .05, .075, "@stal", .004); F.sweep(g, [f.P(0, 1.84, .07), f.P(0, 1.80, .15), f.P(0, 1.86, .17)], .010, "@stal", 8)
        for q in range(3):
            F.sweep(g, [f.P((.13 + q * .008) * math.sin(t), 1.52 - .30 * math.cos(t) * (1 + q * .03) * -1 - .0, .10 + q * .022) for t in (math.tau * i / 22 for i in range(23))], .013, ("@sznur", "@bl_niebieska")[j], 8)
    D("z", Z0, 1, 2.29, 1.40, .56, 5, .02); D("x", xo + h, 1, -1.75, 1.45, .55, 6, -.03); D("x", xo + h, 1, -2.25, .95, .50, 14, .02); D("z", Z1, -1, 1.88, 1.55, .85, 1); D("z", Z1, -1, 5.15, 1.40, .85, 12); g.decal("z", Z0, 1, -2.0, y + 1.62, .95, .95, 13, .03, .056, "port2"); g.decal("x", xo + h, 1, -.0 - 2.05, y + 2.45, 1.15, 1.15, 1, 0, .056, "port2")
    # biuro: niszczarka i pudła po kontroli
    with rek(g, "niszczarka") as q:
        O.shredder(q, -8.20, -.02, y)
    with rek(g, "pudla_akta") as q:
        for a, v, cell in ((-7.32, 0, 5), (-6.78, 0, 8), (-7.10, .33, 15)):
            C.box(q, a - .25, a + .25, y + v, y + v + .32, zo - h - .40, zo - h - .02, cell, "-z", r, atlas="port2")
    g.boxes.append(("PudlaAkta", -7.58, -6.52, y, y + .66, zo - h - .42, zo - h))
    # biuro: tablica kluczy, kalendarz, czajnik na parapecie
    d2 = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .006, "port")
    d2("z", zo - h, -1, -6.10, 1.25, .50, 8, .02); d2("x", X0, 1, -.35, 1.25, .45, 14, -.03); d2("x", xo - h, -1, -2.05, 1.35, .42, 6, .03)
    f = g.on_wall("z", zo - h, -1, -7.45)
    F.rb(f, -.32, .32, 1.35, 1.85, 0, .025, "@drewno_jasne", .006)
    for i in range(6):
        for j in range(2):
            u, v = -.25 + i * .10, 1.74 - j * .22
            F.lathe(g, f.P(u, v, .025), f.n, [(.005, 0), (.005, .022), (0, .024)], "@stal", 8)
            if (i * 3 + j) % 4:
                k = ("@zloto", "@stal", "@bl_czerwona")[(i + j) % 3]
                F.lathe(g, f.P(u, v - .035, .030), f.n, [(.018, 0), (.018, .004), (0, .005)], k, 12); f.box(u - .004, u + .004, v - .105, v - .045, .030, .034, k, "d")
    g.switch("x", xo - h, -1, .08, y); g.switch("x", xo + h, 1, .10, y); g.socket("x", X0, 1, -2.1, y)
    q = g.slot
    # w kontenerze
    q("Cicha", "m_skrzynia_cicha", -7.35, y, 3.52, 180); q("Chlodziarka", "m_chlodziarka", -7.98, y, 2.38, 90); q("Dywan", "m_dywan_rulon", -5.15, y, 3.66, 180); q("Cicha2", "m_skrzynia_cicha", -5.55, y, 2.22, 0)
    # hala
    q("Cieknie", "m_skrzynia_cieknie", -.62, y, 3.62, 180); q("Szczeka", "m_skrzynia_szczeka", .58, y, 3.60, 180); q("Tyka", "m_skrzynia_tyka", 1.72, y, 3.66, 180)
    q("Zupa1", "m_beczka_zupy", 3.36, y, 3.74, 180); q("Zupa2", "m_beczka_zupy", 4.08, y, 3.72, 180)
    q("SkrzyniaSztuka", "m_skrzynia_sztuki", 5.10, y, 3.78, 180)
    q("Dywan2", "m_dywan_rulon", 8.10, y, 2.95, 270); q("Cieknie2", "m_skrzynia_cieknie", 8.10, y, .80, 270); q("Tyka2", "m_skrzynia_tyka", 8.10, y, -.88, 270); q("Karton", "pudlo", 8.10, y, -1.92, 0, only=("box_taped",))
    # biuro
    q("BiurkoPort", "biurko_drewniane", X0 + .45, y, -1.55, 90); q("MaszynaPort", "m_maszyna_pisania", X0 + .45, y, -1.55, 90, "BiurkoPort"); q("FotelPort", "fotel_biurowy", -7.25, y, -1.45, 270)
    q("AktaPort", "szafka_na_dokumenty", -5.85, y, Z0 + .52, 0); q("Gasnica", "gasnica", 1.95, y, Z0 + .28)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


def gear(g, c, n, r, d, teeth, slot, spokes=5, hub="@bl_czarna"):
    """Koło zębate: wieniec z zębami, szprychy, piasta. c = środek tyłu, n = oś."""
    c, n = V(*c), F.unit(V(*n))
    a = F.unit(np.cross(V(0, 1, 0) if abs(n[1]) < .9 else V(1, 0, 0), n)); b = np.cross(n, a)
    F.lathe(g, c, n, [(r * .74, 0), (r * .92, 0), (r * .92, d), (r * .74, d), (r * .74, 0)], slot, 40)
    for i in range(teeth):
        t = math.tau * i / teeth
        e, m = a * math.cos(t) + b * math.sin(t), -a * math.sin(t) + b * math.cos(t)
        w = math.pi * r / teeth * .52
        g.hexa([[[c + e * u + m * v * (w if u < r * .95 else w * .62) + n * q for q in (0, d)] for v in (-1, 1)] for u in (r * .90, r * 1.05)], slot)
    for i in range(spokes):
        t = math.tau * i / spokes + .2
        e = a * math.cos(t) + b * math.sin(t)
        F.sweep(g, [c + n * d / 2 + e * r * .10, c + n * d / 2 + e * r * .78], r * .07, slot, 8)
    F.lathe(g, c - n * .02, n, [(0, 0), (r * .18, 0), (r * .20, .01), (r * .20, d + .03), (r * .12, d + .05), (0, d + .05)], hub, 20)


def saw_roof(g, x0, x1, z0, z1, y, n, rise=1.35):
    """Dach pilasty: połacie z blachy i pionowe przeszklenia od wschodu."""
    w = (x1 - x0) / n
    for i in range(n):
        a, b = x0 + w * i, x0 + w * (i + 1)
        o = .12
        nn = F.unit(V(-rise, w, 0))
        g.hexa([[[V(a, y, z) + nn * q if k == 0 else V(b + .08, y + rise + .03, z) + nn * q for q in (0, .10)] for k in (0, 1)] for z in (z0 - o, z1 + o)], "corr_grey")
        g.hulls.append([V(p, q, z) for z in (z0 - o, z1 + o) for p, q in ((a, y), (b, y), (b, y + rise + .13), (a, y + .1))])
        g.poly([V(b, y, z0), V(b, y, z1), V(b, y + rise, z1), V(b, y + rise, z0)], "glass_block", V(1, 0, 0))
        for j in range(8):
            z = z0 + (z1 - z0) * j / 7
            g.box(b, b + .05, y, y + rise, z - .03, z + .03, "metal_dark", "d")
        g.box(b, b + .06, y + rise * .5 - .025, y + rise * .5 + .025, z0, z1, "metal_dark", "d")
        for z, sg in ((z0, -1), (z1, 1)):
            g.poly([V(a, y, z), V(b, y, z), V(b, y + rise, z)], "brick", V(0, 0, sg))


def fabryka():
    """"Postęp": ceglana fabryka trybików z szedami i kominem. Gabinet prezesa na piętrze, schody prosto w drzwi."""
    g = sculptor(Walk("fabryka_postep"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, B = .04, 6.05
    m = g.mass(x0, x1, z0, z1, 0, B, "brick")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "stone"); f.zone(.62, "brick")
        f.band(B - .34, .30, .12, "concrete"); f.band(3.02 if f in (n, s) else 2.9, .001, .001, "concrete")
    k = dict(fr="frame_dark", sill="concrete", lint="concrete", rev="brick")
    n.door(0, 1.40, 2.35, y, light=0, fr="frame_dark", rev="metal_dark", leaf="drzwi_fabryka", hinge=1, lamp=True, name="Wejscie")
    for x in (-7.1, -4.4, -2.35):
        w = 1.9 if x < -3 else 1.3
        n.win(-x, y + 1.0, w, 1.35, nx=3 if w > 1.5 else 2, ny=2, **k); n.win(-x, y + 3.62, w, 1.55, nx=3 if w > 1.5 else 2, ny=2, arch=False, **k)
    for x in (2.75, 5.05, 7.35):
        n.win(-x, y + 1.15, 1.75, 3.85, nx=3, ny=5, **k)
    for x in (2.75, 5.05, 7.35):
        s.win(x, y + 1.9, 1.75, 3.1, nx=3, ny=4, **k)
    for x in (-7.1, -3.2):
        s.win(x, y + 3.62, 1.7, 1.55, nx=3, ny=2, **k)
    s.win(-7.1, y + 1.45, 1.3, .75, nx=2, **k)
    # pilastry i ceglane gzymsiki
    for f, us in ((n, (-8.72, -6.2, -3.9, -1.55, 1.40, 3.38, 5.75, 8.72)), (s, (-8.72, -4.9, 0, 3.9, 8.72))):
        for u in us:
            f.box(u - .19, u + .19, .62, B - .34, 0, .10, "brick"); f.box(u - .23, u + .23, B - .56, B - .34, 0, .15, "concrete"); f.box(u - .23, u + .23, .52, .70, 0, .15, "concrete")
    n.box(-1.05, 1.05, 2.55, 2.70, 0, .95, "concrete"); n.box(-.85, .85, 2.51, 2.55, .15, .80, "lamp", "d")
    for u in (-.95, .95):
        F.sweep(g, [n.P(u, 2.70, .88), n.P(u, 3.45, .06)], .016, "@zeliwo", 8)
    # wielki trybik i szyld nad wejściem, płachta "sprzedane"
    gear(g, n.P(0, 5.05, .06), n.n, .98, .16, 14, "@zloto", 6)
    n.box(-1.02, 1.02, 2.72, 3.86, .90, .96, "metal_dark"); g.decal_on(n, 0, 2.38, 1.92, 1.92, 0, 0, .965, "fabryka")
    n.box(3.55, 5.55, 2.42, 3.52, .16, .18, "yellow"); g.decal_on(n, 4.55, 1.97, 2.0, 2.0, 15, .03, .184, "fabryka")
    for u in (3.6, 5.5):
        F.sweep(g, [n.P(u, 3.5, .17), n.P(u + (.1 if u > 4 else -.1), 3.66, .02)], .008, "@sznur", 6)
    g.decal_on(n, 1.18, 1.30, .50, .50, 6, .04, .012, "fabryka")
    g.poly([V(x0, B, z0), V(x1, B, z0), V(x1, B, z1), V(x0, B, z1)], "bitumen", V(0, 1, 0)); g.decks.append((x0, x1, z0, z1, B, .28, .10))
    saw_roof(g, x0, x1, z0, z1, B, 5)
    g.stack(-6.9, 3.35, B - .2, 13.8, .62)
    extra = factory_inside(g, x0, x1, z0, z1, y, B)
    g.foot = [x0, x1, z0, z1]
    g.style = "ind"
    g.finish()
    g.write(f"{OUT}/fabryka_postep.glb")
    g.mission = {"mission_title": "Sejf Prezesa", "mission_pay": 1.15, "mission_time": 1.2, "district": 2,
                 "mission_text": "The safe's upstairs, and it's on wheels. The stairs end at a door, and the door ends at a street. There's a smarter way. Shovel some coal into Helen, and with steam the hoist brings it down by itself. Without steam the brake lets go, and then it's KABOOM."}
    g.scene(f"{SCN}/fabryka_postep.tscn", RES + "fabryka_postep.glb", "old factory", (0, 1, 2, 7), 14.5, weight=1.0, extra=extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("steam", "steam_works"), ("hoist", "freight_hoist"), ("head", "turning_head"), ("guest", "house_guest"))}
            | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in [(q, q) for q in ("tryb_duzy", "tryb_sredni", "tryb_maly", "zamach", "kolo_pasowe", "manometr", "tlok", "stempel", "surowka", "platforma", "korba", "szlaban")] + [("trybik", "trybik_buzia"), ("prezes", "prezes_glowa"), ("prezes_br", "prezes_broda")]})


def factory_inside(g, x0, x1, z0, z1, y, B):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xw, c1, y2, c2 = -1.06, 2.62, 2.80, 5.62
    xs, xp = -4.90, -4.70                                                 # szatnia|stołówka, prezes|sekretariat
    sz0, sz1 = -1.02, 2.90
    BL, CG, LA = "@bl_czarna", "@sciana_krem", "@lamperia"
    g.inner_door("DrzwiStolowka", "x", xw, -1.83, y, w=.95, h=2.1, hinge=-1, swing=-1, leaf="drzwi_szatnia", slot=BL)
    g.arch("x", xs, .30, 1.60, y, y + 2.15, slot=BL)
    g.arch("x", xw, 2.94, 4.12, y2, y2 + 2.25, slot="@drewno_mahon")
    g.inner_door("DrzwiPrezes", "x", xp, .60, y2, w=1.15, h=2.1, hinge=1, swing=-1, leaf="drzwi_prezes", slot="@drewno_mahon")
    g.room(R4(xw + h, X1, Z0, Z1), y, c2, CG, "@beton_garaz", ceil="@sciana_grafit", skirt=None, lower=(1.35, LA))
    g.room(R4(xs + h, xw - h, Z0, Z1), y, c1, CG, "@linoleum", skirt=BL, lower=(1.35, LA)); g.room(R4(X0, xs - h, Z0, Z1), y, c1, "@sciana_biala", "@plytki_szare", skirt=BL, lower=(1.5, "@plytki_metro"))
    g.room(R4(xp + h, xw - h, Z0, Z1), y2, c2, "@sciana_mieta", "@linoleum", skirt=BL); g.room(R4(X0, xp - h, Z0, Z1), y2, c2, "@boazeria", "@podloga_parkiet", ceil="@drewno_jasne", skirt="@drewno_ciemne")
    thresholds(g, "@drewno_ciemne")
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c2, c2 + .1, z0 + .05, z1 - .05, name="Sufit")
    g.slab(x0 + .05, xw + .05, c1, y2, z0 + .05, z1 - .05, name="Strop"); g.slab(xw, 1.0, y2 - .20, y2, sz1, Z1, name="Podest")
    # schody i podest
    g.stairs(-1.0, 1.0, sz0, sz1, y, y2, 15, tread="@drewno_ciemne", riser="@tk_szary", side="@lamperia", open_side="e")
    g.box(-1.0, 1.0, y2 - .20, y2, sz1 - .02, Z1, "@tk_szary"); g.poly([V(-1.0, y2 + .002, sz1), V(1.0, y2 + .002, sz1), V(1.0, y2 + .002, Z1), V(-1.0, y2 + .002, Z1)], "@drewno_ciemne", V(0, 1, 0))
    for v in (y2 - .01,):                                                 # żółta krawędź ostatniego stopnia
        g.box(-1.0, 1.0, v, v + .014, sz1 - .24, sz1 - .16, "@zolty", "d")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0, yy=y: g.decal(ax, cc, sd, a, yy + v, w, w, cell, t, .006, "fabryka")
    r = random.Random(52)
    for i in range(7):                                                   # rysy na ścianie po poprzednim sejfie
        z = 2.5 - i * .5
        yy = y + (z - sz0) / (sz1 - sz0) * (y2 - y) + r.uniform(.35, .7)
        f = g.on_wall("x", xw + h, 1, z)
        F.sweep(g, [f.P(-.20, yy, .002), f.P(.0, yy - .16, .002), f.P(.18, yy - .30, .002)], .010, "@gips", 6)
    # hala (millkit.py): Helena przy ścianie wschodniej napędza wał, koła nad schodami, taśmę z prasą i podnośnik przy podeście
    out = []; res = lambda k: f'ExtResource("{k}")'; B2 = lambda ax, cc, sd, a_, v, w, cell, t_=0.0, yy=y, dd=.010: g.decal(ax, cc, sd, a_, yy + v - w / 2, w, w, cell, t_, dd, "fabryka2")
    v3 = lambda rows: "PackedVector3Array(" + ", ".join(f"{q_:.4g}" for r_ in rows for q_ in r_[:3]) + ")"; fl = lambda rows: "PackedFloat32Array(" + ", ".join(f"{q_:.4g}" for q_ in rows) + ")"; v1 = lambda p_: "Vector3(" + ", ".join(f"{q_:.4g}" for q_ in p_) + ")"
    zt, yt, zc, px = Z1 - .24, 4.65, 2.35, 6.60; HP = frame((X1, y, -.10), -90)
    with rek(g, "fab_helena") as q:
        MK.helena(q, HP, c2 - y)
    g.boxes += [("Helena", X1 - 1.10, X1, y, y + 1.75, -1.42, 1.22), ("Wegiel", X1 - 1.64, X1 - 1.10, y, y + .42, -1.36, -.82), ("Zamach", X1 - .34, X1, y, y + 1.26, 1.22, 1.70)]
    with rek(g, "fab_linia") as q:
        MK.conveyor(q, 3.50, 7.72, zc, y); MK.press(q, px, zc, y); MK.cog_crate(q, frame((8.16, y, zc), 0))
    g.boxes += [("Tasma", 3.50, 7.72, y, y + .80, zc - .34, zc + .34), ("PrasaA", px - .42, px + .42, y, y + 2.3, zc - .78, zc - .44), ("PrasaB", px - .42, px + .42, y, y + 2.3, zc + .44, zc + .78), ("PrasaGora", px - .42, px + .42, y + 2.28, y + 3.0, zc - .82, zc + .82), ("SkrzyniaTrybikow", 7.74, 8.58, y, y + .55, zc - .38, zc + .38)]
    F.sweep(g, [V(2.95, yt, zt), V(X1 - .1, yt, zt)], .045, "@stal", 14)
    for x in (3.05, 4.05, 6.35, X1 - .12):
        g.box(x - .06, x + .06, yt - .12, yt + .12, zt - .08, Z1, BL); g.box(x - .10, x + .10, yt - .30, yt + .30, Z1 - .04, Z1, BL)
    ax_ = HP(1.17, .62, .56); MK.drive_belt(g, ax_[0], (ax_[1], ax_[2]), (yt, zt))
    train = [((-1.20, 4.55), 0, 1.0), ((-.34, 4.93), 1, -16 / 12), ((.30, 4.70), 2, 16 / 9), ((1.05, 5.03), 0, -1.0), ((1.93, 4.70), 1, 16 / 12)]
    spin = [(*HP(1.17, .62, .20), -90, 3, 1.0), (*ax_, -90, 4, 1.0), (ax_[0], yt, zt, -90, 4, 1.0), (3.52, yt, zt, 90, 4, -1.0), (5.20, yt, zt, 90, 4, -1.0)] + [(xw + h + .085, v_, z_, 90, k_, r_ * .5) for (z_, v_), k_, r_ in train]
    for (z_, v_), k_, r_ in train:
        F.lathe(g, (xw + h, v_, z_), (1, 0, 0), [(.09, 0), (.09, .012), (.035, .016), (.035, .06), (0, .06)], BL, 18)
    out.append(NODE("Helena", "Node3D", 71580010, "steam", 0, 0, 0, 0, f'wheels = Array[PackedScene]([{", ".join(res(k_) for k_ in ("tryb_duzy", "tryb_sredni", "tryb_maly", "zamach", "kolo_pasowe"))}])\nspin_at = {v3(spin)}\nspin_yaw = {fl(q_[3] for q_ in spin)}\nspin_kind = PackedInt32Array({", ".join(str(q_[4]) for q_ in spin)})\nspin_rate = {fl(q_[5] for q_ in spin)}\n'
               f'needle = {res("manometr")}\nneedle_at = {v1(HP(-.38, 1.12, .966))}\npiston = {res("tlok")}\npiston_at = {v1(HP(.80, .62, .64))}\nram = {res("stempel")}\nram_at = Vector3({px}, {y + .828:.4g}, {zc})\nblank = {res("surowka")}\ncog = {res("trybik")}\nbelt_from = Vector3({px - 3.0:.4g}, {y + .79:.4g}, {zc})\nbelt_to = Vector3({px + 1.01:.4g}, {y + .79:.4g}, {zc})\ndoor_at = {v1(HP(-.62, .62, 1.22))}\nwhistle_at = {v1(HP(-.40, 1.95, .54))}\n'))
    hx, hz = 1.80, 3.54; TP = frame((hx, y, hz), 180)
    with rek(g, "fab_podnosnik") as q:
        MK.hoist_frame(q, TP, top=2.70); MK.crank_post(q, frame(TP(-1.10, 0, .82), 180)); MK.crank_post(q, frame((.28, y2, Z1 - .10), 180), True)
    g.boxes += [("SlupPodnosnika", 2.58, 2.98, y, y + 5.0, Z1 - .10, Z1), ("SlupekKorby", 2.80, 3.00, y, y + 1.2, 2.62, 2.84)]; wl = TP(0, 0, 0)
    lo = lambda p_: ((hx - p_[0]), p_[1] - y, (hz - p_[2])); c0_, c1_ = frame(TP(-1.10, 0, .82), 180)(0, 1.0, .11), frame((.28, y2, Z1 - .10), 180)(0, 1.0, .11)
    out.append(NODE("Podnosnik", "Node3D", 71580011, "hoist", hx, y, hz, 180, f'platform = {res("platforma")}\ncrank = {res("korba")}\ngate = {res("szlaban")}\nposts = {v3([lo(c0_), lo(c1_)])}\n'))
    # popiersie, strajk, bar, śpioch, sekretarka
    bp = frame((xp - h - .30, y2, 2.36), -90)
    with rek(g, "fab_popiersie") as q:
        MK.bust(q, bp)
    g.boxes.append(("Popiersie", xp - h - .54, xp - h - .06, y2, y2 + 1.45, 2.12, 2.60)); out.append(NODE("Prezes", "Area3D", 71580012, "head", *bp(0, 1.44, 0), -90, HEAD("prezes", "prezes_br", "Ask the chairman for a promotion", ["\"A promotion? The safe got it. It earned it, it doesn't talk.\"", "\"I built this with my own hands. Other people's hands.\"", "\"Progress doesn't know the word 'no.' Or 'vacation.'\"", "\"Careful with the safe. My sandwich is in there.\"", "\"I'm only gold on the outside. Like the bonus.\""], 'jaw_at = Vector3(0, 0.075, 0.03)\nsound = "ui/tel_gada_szef"\npitch = 0.85\nbox = Vector3(0.6, 1.2, 0.6)\nbox_at = Vector3(0, -0.3, 0)\nchew = 0.4\n')))
    with rek(g, "fab_strajk") as q:
        MK.strike(q, -4.10, -1.45, y); MK.picket(q, frame((-3.10, y, -2.47), 6))
    g.boxes += [("Koksownik", -4.36, -3.84, y, y + .60, -1.71, -1.19), ("Beben", -3.66, -3.30, y, y + .24, -2.05, -1.69)]; g.lamps.append(("LampaKoksownik", -4.10, y + .85, -1.45, .9, 2.4, (1, .58, .24)))
    out += [NODE("StrajkA", "Node3D", 71580013, "guest", -4.42, y, -.62, 340, 'kinds = PackedInt32Array(1)\nclips = PackedStringArray("Idle_3", "Talk_Passionately", "Talk_with_Hands_Open")\nkey = 2\n'), NODE("StrajkB", "Node3D", 71580014, "guest", -3.05, y, -1.35, 95, 'kinds = PackedInt32Array(3)\nclips = PackedStringArray("Talk_with_Hands_Open", "Listening_Gesture", "Angry_Stomp")\nkey = 7\n')]
    g.toy("strajk", -4.10, y + .85, -1.40, 0, (1.0, .8, 1.0)); f_ = Facade(g, frame((-3.10, y, -2.47), 6)(0, 0, .030), V(math.sin(math.radians(6)), 0, math.cos(math.radians(6))), 1, 0, 3, "white"); g.decal_on(f_, 0, 1.55 - .31, .62, .62, 3, 0, .034, "fabryka2")
    with rek(g, "fab_bar") as q:
        MK.canteen(q, -4.80, -2.60, 2.92, 3.42, y); MK.crate_step(q, -3.75, 3.82, y)
    g.boxes += [("Bar", -4.82, -2.58, y, y + .95, 2.90, 3.44)]; out.append(NODE("Kucharka", "Node3D", 71580015, "guest", -3.75, y + .38, 3.82, 0, 'kinds = PackedInt32Array(2)\nclips = PackedStringArray("Idle_3", "Talk_with_Left_Hand_on_Hip", "Listening_Gesture")\nkey = 4\n')); g.toy("zupa", -3.75, y + 1.15, 3.20, 180, (2.0, .7, .7))
    with rek(g, "fab_spioch") as q:
        MK.napper(q, frame((-6.78, y + .42, 1.0), 180))
    g.boxes.append(("Spioch", -7.6, -5.9, y + .42, y + .68, .80, 1.20)); g.toy("spioch", -6.75, y + .62, 1.0, 0, (1.7, .5, .6))
    out.append(NODE("Sekretarka", "Node3D", 71580016, "guest", -1.62, y2, -1.62, 60, 'kinds = PackedInt32Array(5)\nclips = PackedStringArray("Phone_Conversation", "Idle_3", "Talk_with_Right_Hand_Open")\nkey = 6\n')); g.toy("sekretarka", -1.62, y2 + 1.0, -1.62, 180, (.5, 1.7, .5))
    B2("x", X1, -1, -.10, 2.30, 1.0, 0, .02); B2("x", xw + h, 1, 3.22, 1.60, .60, 2, -.02); B2("z", Z1, -1, 3.16, 1.55, .66, 1, .02); B2("z", Z1, -1, 6.55, 1.55, .66, 6, -.02); B2("x", X1, -1, 2.35, 1.45, .70, 8, .02); B2("x", X1, -1, 3.45, 1.55, .54, 9, -.03); B2("x", X1, -1, -1.82, 2.20, .52, 10, .03); B2("z", Z0, 1, 4.02, 1.62, .60, 13, -.03)
    B2("x", xw - h, -1, 3.35, 1.50, .52, 5, .03); B2("z", Z1, -1, -3.72, 1.98, .74, 4, -.02); B2("x", xs + h, 1, -1.15, 1.55, .54, 12, .03); B2("x", xs - h, -1, 2.30, 1.65, .54, 7, -.03)
    B2("x", xp - h, -1, 2.36, 1.95, .60, 11, .02, y2); B2("x", xp + h, 1, 1.72, 1.55, .52, 15, -.03, y2); B2("z", Z1, -1, -2.55, 1.62, .54, 14, .03, y2)
    for i in range(14):                                                  # pas ewakuacyjny na posadzce
        g.box(1.30 + i * .5, 1.55 + i * .5, y, y + .003, -.98, -.90, "@zolty", "d"); g.box(1.30 + i * .5, 1.55 + i * .5, y, y + .003, 1.42, 1.50, "@zolty", "d")
    for i, (x, z) in enumerate(((3.0, .8), (6.5, .8))):
        hall_lamp(g, f"LampaHala{i}", x, z, c2, 3.95, 2.0, 7.0)
    D("z", Z0, 1, 1.42, 1.35, .52, 6, -.03); D("x", X1, -1, .1, 3.0, 1.6, 5); D("x", X1, -1, -2.1, 1.45, .50, 1, .03)
    D("x", xw + h, 1, -2.43, 1.42, .28, 13)
    # stołówka: kuchnia wydaje przez okienko, stół z ceratą; szatnia: ławka, umywalka
    D("x", xw - h, -1, .8, 1.45, .50, 14, -.02); D("x", xs + h, 1, 2.35, 1.40, .48, 1, .03)
    g.prop("UmywalkaFabryka", "res://nowe_assety/sink_pedestal.glb", X0 + .27, y, 2.55, 90, .95); mirror(g, "x", X0, 1, 2.55, y + 1.32, .5, .6)
    toilet(g, "SedesFabryka", -5.75, y, Z1 - .37, 180); g.box(-6.42, -6.38, y + .12, y + 2.0, 3.05, Z1, "@tk_zielen"); g.boxes.append(("Kabina", -6.43, -6.37, y, y + 2.0, 3.05, Z1))
    for v, d in ((.42, .19),):
        g.soft_hexa([[[V(a_, y + b_, 1.0 + c_ * d) for c_ in (-1, 1)] for b_ in (v - .04, v)] for a_ in (-7.6, -5.9)], "@drewno_jasne", b=.010)
        for x in (-7.35, -6.15):
            g.box(x - .03, x + .03, y, y + v - .04, .85, 1.15, "@stal")
    g.boxes.append(("LawkaSzatnia", -7.6, -5.9, y, y + .42, .81, 1.19))
    # biuro na górze: tabliczki, plama po obrazie, lampy
    D("x", xw - h, -1, 2.45, 1.40, .52, 6, .03, y2); D("x", xp + h, 1, -.52, 1.40, .50, 4, 0, y2)
    D("x", xw - h, -1, -.4, 1.10, .85, 2, -.02, y2); D("x", xw - h, -1, -1.5, 1.35, .50, 12, .03, y2)
    D("z", Z1, -1, -1.70, 1.40, .50, 14, .02, y2); D("z", Z0, 1, -5.75, 1.45, .60, 2, 0, y2); D("x", X0, 1, 3.75, 1.35, .50, 9, .03, y2)
    f = g.on_wall("x", X0, 1, .80)                                         # wystające trofea: poroże z trybikiem
    gear(g, f.P(0, y2 + 2.05, .0), f.n, .24, .05, 10, "@zloto", 5)
    g.light("LampaStolowka", -3.0, c1, .6, 1.2, 4.6, (1, .92, .76), style="klosz"); g.light("LampaSzatnia", -6.8, c1, .9, 1.1, 4.6, (.92, .97, 1), style="rura")
    g.light("LampaSekretariat", -2.9, c2, .8, 1.2, 4.8, (1, .93, .80), style="rura"); g.light("LampaPrezes", -6.7, c2, .8, 1.4, 5.0, (1, .80, .56), style="zyrandol")
    g.lamps.append(("LampaSchody", 0, 4.7, 1.0, 1.2, 5.2, (1, .90, .74)))
    for sw in (("x", xw + h, 1, -1.18, y), ("x", xw - h, -1, -1.15, y), ("x", xw - h, -1, 2.75, y2), ("x", xp - h, -1, -.20, y2)):
        g.switch(*sw)
    q = g.slot
    # gabinet
    q("Sejf", "m_sejf", -8.05, y2, 2.35, 90)
    q("Globus", "m_globus", X0 + .50, y2, -2.02, 40); q("Kwietnik", "m_kwietnik", -5.15, y2, -2.15, 0); q("Portret", "m_portret", -5.75, y2, Z1 - .10, 180)
    q("BiurkoPrezesa", "m_biurko_prezesa", -6.75, y2, -.75, 0); q("KrzesloPrezesa", "fotel_biurowy", -6.75, y2, -1.72, 0)
    q("KrzesloGosc", "m_krzeslo", -6.65, y2, .62, 180)
    q("StolikTrybik", "m_szafka_nocna", -5.05, y2, 3.80, 270); q("Trybik", "m_trybik", -5.05, y2, 3.80, 270, "StolikTrybik")
    # sekretariat
    q("BiurkoSekretarki", "biurko_drewniane", -3.00, y2, -.55, 0); q("Maszyna", "m_maszyna_pisania", -3.00, y2, -.55, 0, "BiurkoSekretarki"); q("KrzesloSekretarki", "m_krzeslo", -3.00, y2, -1.35, 0)
    q("SzafkaBiuro", "m_szafka_nocna", -1.42, y2, 1.2, 270); q("Akta1", "szafka_na_dokumenty", -4.10, y2, Z1 - .60, 180); q("Akta2", "szafka_na_dokumenty", -3.42, y2, Z1 - .60, 180); q("Paprotka", "roslina_doniczkowa", -1.50, y2, Z0 + .40, 0)
    # dół
    q("ZegarKarty", "m_zegar_zakladowy", 1.72, y, -2.32, 0)
    for i, x in enumerate((-8.12, -7.18, -6.24)):
        q(f"SzafkaBHP{i}", "m_szafka_bhp", x, y, Z0 + .32, 0)
    q("StolStolowka", "m_stol", -3.00, y, 1.05, 0)
    q("KrzesloS1", "m_krzeslo", -3.35, y, .25, 0); q("KrzesloS2", "m_krzeslo", -2.65, y, 1.85, 180)
    q("Tokarka1", "m_tokarka", 3.60, y, Z0 + .42, 0); q("Tokarka2", "m_tokarka", 6.10, y, Z0 + .42, 0)
    q("Wozek", "wozek_narzedziowy", 7.75, y, -2.20, 0); q("StolWarsztat", "stol_warsztatowy", 5.05, y, Z1 - .58, 180); q("Beczka", "m_beczka_zupy", 3.62, y, 3.76, 180); q("Paleta", "paleta", 4.70, y, .30, 0); q("Gasnica", "gasnica", 1.22, y, 2.0)
    g.zones = [(X0, X1, y - .1, c2, Z0, Z1)]
    return out


def penguin(g, x, y, z, k):
    """Pingwin z dachu: dwa i pół metra, szalik i czapka."""
    p = lambda a, b, c: V(x + a * k, y + b * k, z - c * k)
    B = lambda a, b, c, rx, ry, rz, s, n=24, m=15: g.ball(*p(a, b, c), rx * k, ry * k, rz * k, s, n, m)
    F.lathe(g, p(0, 0, 0), (0, 1, 0), [(0, 0), (.30 * k, 0), (.33 * k, .02 * k), (.31 * k, .07 * k), (0, .08 * k)], "@szron", 26)
    F.lathe(g, p(0, .08, 0), (0, 1, 0), [(0, 0), (.13 * k, 0), (.185 * k, .06 * k), (.20 * k, .17 * k), (.185 * k, .32 * k), (.145 * k, .44 * k), (.10 * k, .52 * k), (0, .54 * k)], "@bl_czarna", 34)
    B(0, .32, .065, .155, .225, .145, "papier"); B(0, .71, 0, .142, .136, .134, "bl_czarna")
    for q in (-1, 1):
        B(q * .052, .715, .076, .066, .078, .066, "papier"); B(q * .042, .728, .132, .020, .027, .014, "czarny", 14, 9)
        g.loft([(p(q * .08, .095, .03), V(.045 * k, 0, 0), V(0, .018 * k, 0)), (p(q * .10, .095, .15), V(.072 * k, 0, 0), V(0, .022 * k, 0)), (p(q * .10, .085, .20), V(.05 * k, 0, 0), V(0, .008 * k, 0))], "zolty", 18)
    g.loft([(p(0, .685, .115), V(.040 * k, 0, 0), V(0, .024 * k, 0)), (p(0, .672, .170), V(.030 * k, 0, 0), V(0, .017 * k, 0)), (p(0, .660, .225), V(.006 * k, 0, 0), V(0, .005 * k, 0))], "zolty", 18)
    g.snake([p(-.17, .50, 0), p(-.27, .56, .02), p(-.33, .70, .03)], [.036 * k, .048 * k, .022 * k], "bl_czarna", 16, flat=.6); g.snake([p(.17, .50, 0), p(.25, .40, .04), p(.27, .28, .06)], [.036 * k, .048 * k, .022 * k], "bl_czarna", 16, flat=.6)
    F.sweep(g, [p(.152 * math.cos(t), .565, .145 * math.sin(t)) for t in (math.tau * i / 30 for i in range(31))], .036 * k, "@bl_czerwona", 14)
    for i in range(5):
        F.rb(Facade(g, p(0, 0, .150 + .010 * min(i, 2)), V(0, 0, -1), 1, 0, 1, "@bl_czerwona"), -.115 * k, -.040 * k, (.50 - i * .05) * k, (.55 - i * .05) * k, 0, .024 * k, "@papier" if i % 2 else "@bl_czerwona", .010)
    F.lathe(g, p(0, .79, 0), (0, 1, 0), [(.136 * k, 0), (.146 * k, .012 * k), (.146 * k, .045 * k), (.128 * k, .055 * k), (.112 * k, .085 * k), (.070 * k, .135 * k), (0, .160 * k)], "@bl_niebieska", 28); B(0, .975, 0, .042, .042, .042, "papier", 16, 10)


def icicles(g, pts, y, seed, slot="@lod"):
    r = random.Random(seed)
    for x, z in pts:
        L, w = r.uniform(.10, .42), r.uniform(.018, .040)
        F.lathe(g, (x + r.uniform(-.05, .05), y, z), (0, -1, 0), [(w, -.01), (w * .8, L * .35), (w * .35, L * .8), (0, L)], slot, 9)


def snowman(g, x, z, y):
    for v, r in ((.22, .27), (.58, .20), (.86, .145)):
        g.ball(x, y + v, z, r, r * .92, r, "szron", 24, 15)
    q = V(-.75, 0, -.66); o = V(-q[2], 0, q[0])
    for sg in (-1, 1):
        g.ball(*(V(x, y + .90, z) + q * .128 + o * sg * .050), .017, .020, .017, "czarny", 10, 7)
        F.sweep(g, [V(x, y + .62, z) + o * sg * .17, V(x, y + .74, z) + o * sg * .36, V(x, y + .72, z) + o * sg * .46], .013, "@drewno_ciemne", 7); F.sweep(g, [V(x, y + .74, z) + o * sg * .36, V(x, y + .84, z) + o * sg * .41], .009, "@drewno_ciemne", 6)
    F.lathe(g, V(x, y + .85, z) + q * .13, q, [(.022, 0), (.016, .07), (0, .16)], "@pomarancz", 12)
    for v in (.50, .60, .70):
        g.ball(*(V(x, y + v, z) + q * (.195 if v < .65 else .165)), .016, .016, .016, "czarny", 10, 7)
    F.lathe(g, (x, y + .97, z), (0, 1, 0), [(.17, 0), (.175, .012), (.105, .020), (.095, .15), (0, .155)], "@zolty", 24)       # kask zamiast garnka
    F.sweep(g, [V(x + .165 * math.cos(t), y + .755, z + .165 * math.sin(t)) for t in (math.tau * i / 24 for i in range(25))], .028, "@bl_niebieska", 10)
    g.boxes.append(("Balwan", x - .22, x + .22, y, y + 1.1, z - .22, z + .22))


LOD = [(2.35, -1.05, 1.9, 1.3), (4.85, .75, 2.3, 1.5), (2.10, 2.75, 1.6, 1.2), (6.75, -1.30, 1.6, 1.2)]


def chlodnia():
    """"Biegun": chłodnia z pingwinem na dachu. Komora mrożona po prawej, śliska jak szklanka."""
    g = sculptor(Walk("chlodnia"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, B = .04, 3.75, 4.55
    m = g.mass(x0, x1, z0, z1, 0, B, "panel")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "concrete"); f.zone(.55, "panel"); f.zone(B - .85, "blue")
        f.box(-f.w / 2 - .02, f.w / 2 + .02, B - .10, B + .28, -.02, .09, "white"); f.box(-f.w / 2, f.w / 2, B - .92, B - .84, 0, .05, "white")
        for i in range(1, round(f.w / 1.2)):                              # łączenia płyt warstwowych
            u = -f.w / 2 + i * f.w / round(f.w / 1.2)
            if f is not n or not (-.1 < u < 3.3 or 3.5 < u < 5.0 or 5.8 < u < 8.1):
                f.box(u - .018, u + .018, .58, B - .92, 0, .012, "metal_light", "d")
    n.garage(1.55, 2.6, 2.45, "garage", sur="blue", name="BramaRampy")
    n.door(4.25, 1.10, 2.20, y, light=0, fr="white", rev="metal_dark", leaf="drzwi_chlodnia", hinge=1, lamp=True, name="Wejscie")
    n.win(6.95, y + 1.0, 1.9, 1.15, nx=3, fr="frame_white", sill="metal_dark", rev="metal_dark")
    s.box(-6.9, -5.9, .04, 2.1, 0, .05, "metal_dark"); s.box(-6.1, -6.0, 1.0, 1.1, .05, .10, "yellow")
    for q in (-1, 1):                                                     # gumowe odboje bramy i pasy
        a = 1.55 + q * 1.52
        n.box(a - .10, a + .10, .06, 2.60, .03, .16, "rubber")
        for i in range(4):
            n.box(a - .105, a + .105, .10 + i * .20, .30 + i * .20, .16, .165, "yellow" if i % 2 else "black", "d")
    n.box(.02, 3.08, 2.62, 2.82, .03, .20, "rubber")
    # ściana komory: wielkie płatki śniegu, szyld, pingwin
    for u, v, r in ((-2.0, 2.15, .62), (-7.35, 1.75, .50)):
        for i in range(6):
            t = math.tau * i / 6 + .2
            e = lambda q, d=0.0: n.P(u + math.cos(t) * q - math.sin(t) * d, v + math.sin(t) * q + math.cos(t) * d, .055)
            F.sweep(g, [e(0), e(r)], .036, "@bl_niebieska", 8)
            for q, L in ((.45, .20), (.72, .15)):
                for sg in (-1, 1):
                    F.sweep(g, [e(r * q), e(r * (q + L), sg * r * L)], .026, "@bl_niebieska", 8)
    n.box(-6.45, -2.95, 1.55, 3.50, .03, .10, "white")
    g.decal_on(n, -4.70, 1.02, 3.0, 3.0, 0, 0, .106, "chlodnia")
    g.decal_on(n, 3.42, 1.25, .46, .46, 13, .03, .05, "chlodnia")
    g.poly([V(x0, B, z0), V(x1, B, z0), V(x1, B, z1), V(x0, B, z1)], "bitumen", V(0, 1, 0)); g.decks.append((x0, x1, z0, z1, B, .28, .10))
    penguin(g, 4.70, B + .02, -1.90, 2.75)
    icicles(g, [(x0 + .3 + i * .34, z0 - .07) for i in range(53) if (i * 7) % 5 != 2], B - .10, 77)
    for i, x in enumerate((-6.8, -4.6, 1.2, 7.2)):                         # agregaty z wentylatorami
        z = 2.2
        g.box(x - .85, x + .85, B + .15, B + 1.05, z - .55, z + .55, "metal_light"); g.box(x - .88, x + .88, B + 1.05, B + 1.10, z - .58, z + .58, "metal_dark")
        for q in (-1, 1):
            g.box(x + q * .7 - .06, x + q * .7 + .06, B, B + .15, z - .5, z + .5, "metal_dark"); o = V(x + q * .42, B + 1.10, z)
            F.lathe(g, o, (0, 1, 0), [(.34, 0), (.36, .02), (.36, .12), (.33, .12), (.32, .03), (0, .03)], "@stal", 24)
            for j in range(5):
                t = math.tau * j / 5 + i
                F.sweep(g, [o + V(0, .08, 0), o + V(.29 * math.cos(t), .08, .29 * math.sin(t))], .030, "@bl_czarna", 6)
            for r in (.12, .22, .31):
                F.sweep(g, [o + V(r * math.cos(t), .125, r * math.sin(t)) for t in (math.tau * j / 24 for j in range(25))], .006, "@chrom", 5)
        ff = Facade(g, V(x, B, z - .55), V(0, 0, -1), 1, 0, 3, "metal_light")
        for j in range(9):
            ff.box(-.72, .72, .26 + j * .08, .30 + j * .08, 0, .012, "metal_dark", "d")
    for zz in (1.35, 1.50):
        F.sweep(g, [V(-7.6, B + .22, zz), V(8.0, B + .22, zz)], .045, "@szron", 10)
    cold_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "ind"
    g.finish()
    g.write(f"{OUT}/chlodnia.glb")
    cx, cz, sx, sz = (.26 + 8.67) / 2, .80, 8.41, 6.74
    extra = [f'[node name="Mroz" type="Node3D" parent="Shell" unique_id=71560001]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {cx:g}, {y:g}, {cz:g})\nscript = ExtResource("cold")\nsize = Vector3({sx:g}, 3.6, {sz:g})\n',
             slip_node("SzronKomory", 71560002, cx, cz, y, sx / .84, sz / .84, .34, .9)]
    extra += [slip_node(f"Lod{i + 1}", 71560010 + i, a, b, y, w, d, .10, 3.0) for i, (a, b, w, d) in enumerate(LOD)]
    extra.append(f'[node name="Zamrozony" type="Node3D" parent="Shell" unique_id=71560031]\ntransform = Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, 8.02, {y + .03:g}, -1.88)\nscript = ExtResource("frozen")\n')
    extra.append(f'[node name="Waga" type="Area3D" parent="Shell" unique_id=71560030]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -1.55, {y:g}, -1.05)\nscript = ExtResource("scale")\nscreen = Vector3(-3.3, {y + 1.55:g}, {z0 + T + .097:g})\n')
    g.mission = {"mission_title": "Perishable Goods", "mission_pay": 1.2, "mission_time": .95, "district": 2,
                 "mission_text": "It's zero degrees in there and as slippery as a wedding after midnight. The goods start melting as soon as they leave. Keep the frozen stuff together and it lasts longer. Do not wake the mammoth."}
    g.scene(f"{SCN}/chlodnia.tscn", RES + "chlodnia.glb", "chłodnia", (0, 3, 2, 17), B + 3.0, weight=1.0, extra=extra,
            scripts={"slip": "res://scripts/houses/slip_zone.gd", "scale": "res://scripts/houses/house_scale.gd", "frozen": "res://scripts/houses/frozen_worker.gd", "cold": "res://scripts/houses/cold_zone.gd"})


def cold_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xk, xo, zo = .20, -5.35, .70                                          # ściana komory, dyspozytornia w rogu
    BL, SZ, SR = "@bl_czarna", "@tk_szary", "@szron"
    g.inner_door("DrzwiKomora", "x", xk, 1.15, y, w=1.70, h=2.35, hinge=1, swing=-1, leaf="drzwi_komora", slot="@bl_niebieska")
    g.inner_door("DrzwiDyspozytor", "x", xo, -.35, y, w=1.0, h=2.1, hinge=-1, swing=-1, leaf="drzwi_dyspozytor", slot=BL)
    g.room([(X0, Z1), (X0, zo + h), (xo + h, zo + h), (xo + h, Z0), (xk - h, Z0), (xk - h, Z1)], y, c, "@sciana_biala", "@epoksyd", ceil="@sufit_hala", skirt="@stal", lower=(1.2, "@bl_blekit"))
    g.room(R4(X0, xo - h, Z0, zo - h), y, 2.75, "@sciana_krem", "@linoleum", skirt=BL)
    g.room(R4(xk + h, X1, Z0, Z1), y, 3.30, "@panel_lod", "@szron", ceil="@panel_lod", skirt="@stal")
    thresholds(g, "@stal")
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .010, "chlodnia")
    r = random.Random(18)
    # komora: łączenia płyt, szron w narożach, sople, lód na podłodze
    K0, K1 = xk + h, X1
    for x in np.arange(K0 + 1.05, K1 - .3, 1.05):
        for z, sd in ((Z0, 1), (Z1, -1)):
            f = g.on_wall("z", z, sd, x); f.box(-.010, .010, y + .1, y + 3.26, 0, .004, "@bl_blekit", "d")
    for z in np.arange(Z0 + 1.12, Z1 - .3, 1.12):
        f = g.on_wall("x", X1, -1, z); f.box(-.010, .010, y + .1, y + 3.26, 0, .004, "@bl_blekit", "d")
    for ax, cc, sd, a0, a1 in (("z", Z0, 1, K0, K1), ("z", Z1, -1, K0, K1), ("x", X1, -1, Z0, Z1)):
        a = a0 + .2
        while a < a1 - .15:
            f = g.on_wall(ax, cc, sd, a); w = r.uniform(.14, .32)
            F.lathe(g, f.P(0, y + r.uniform(.02, .10), 0), f.n, [(w, 0), (w * .8, .020), (w * .4, .040), (0, .048)], SR, 14)
            a += w * r.uniform(1.0, 1.9)
        a = a0 + .3
        while a < a1 - .2:
            f = g.on_wall(ax, cc, sd, a); w = r.uniform(.12, .26)
            F.lathe(g, f.P(0, 3.30 - r.uniform(-.02, .05), 0), f.n, [(w, 0), (w * .75, .016), (0, .034)], SR, 14); a += r.uniform(.5, 1.2)
    icicles(g, [(r.uniform(K0 + .2, K1 - .2), r.choice((Z0 + .05, Z1 - .05))) for _ in range(34)] + [(4.3 + i * .16, 3.02) for i in range(17)], 3.30, 9)
    for i, (x, z, w, d) in enumerate(LOD):
        puddle(g, x, z, w * 1.05, d * 1.07, y - .002, 60 + i, "@bl_blekit", False); puddle(g, x, z, w, d, y, 60 + i, "@lustro", False)
        for j in range(3):                                               # rysy po łyżwach
            a = r.uniform(0, 3); k = [V(x + (q - .5) * w * .6 * math.cos(a) + .05 * j, y + .0085, z + (q - .5) * d * .6 * math.sin(a) + .08 * j + .05 * math.sin(q * 6)) for q in np.linspace(0, 1, 8)]
            F.sweep(g, k, .0035, "@bl_biala", 5)
    # parownik pod sufitem z trzema wentylatorami
    g.box(4.10, 7.10, 2.62, 3.22, 3.05, 4.10, "@bl_biala"); g.box(4.06, 7.14, 2.56, 2.63, 3.00, 4.14, "@stal")
    for i in range(3):
        o = V(4.62 + i * .98, 2.93, 3.05)
        F.lathe(g, o, (0, 0, -1), [(.27, 0), (.28, .05), (.25, .05), (.24, .01), (0, .01)], "@stal", 26)
        for j in range(5):
            t = math.tau * j / 5 + i * .5
            F.sweep(g, [o + V(0, 0, -.03), o + V(.22 * math.cos(t), .22 * math.sin(t), -.03)], .026, "@bl_blekit", 7)
        for q in (.09, .17, .24):
            F.sweep(g, [o + V(q * math.cos(t), q * math.sin(t), -.052) for t in (math.tau * j / 22 for j in range(23))], .005, "@chrom", 5)
    for v, sl in ((2.75, "@szron"), (2.92, "@bl_czerwona")):
        F.sweep(g, [V(7.12, v, 3.7), V(8.2, v, 3.7), V(8.2, v, 4.05), V(8.2, 3.30, 4.05)], .035, sl, 10)
    # szyna z hakami na tuńczyki (same ryby są zabawkami: dressing.chlodnia)
    C.snowflake(g, g.on_wall("x", xk + h, 1, -1.05), y + 1.75, .62); C.snowflake(g, g.on_wall("x", xk + h, 1, 3.10), y + 2.35, .34); C.snowflake(g, g.on_wall("x", xk + h, 1, -2.15), y + 2.65, .24)
    C.meat_rail(g, K0 + .1, 3.55, 3.45, 2.86, 3.30, (.95, 1.80, 2.65))
    with rek(g, "czlowiek_lod") as q:
        C.ice_man(q, 8.02, -1.88, y)
    g.lamps.append(("LampaLod", 7.10, y + 1.55, -1.60, .75, 2.1, (.78, .93, 1)))          # zimne światło na zamrożonego
    C.drift(g, 8.45, -2.40, y, .42, 2); C.drift(g, K0 + .25, -2.45, y, .34, 3); C.drift(g, 8.45, 4.0, y, .40, 4); C.drift(g, K0 + .3, 4.0, y, .30, 5)
    with rek(g, "skrzynki_mroz") as q:
        for i, (x, z, n, yaw) in enumerate(((7.05, 3.82, 3, 4), (7.12, 3.32, 1, -8))):      # skrzynki z rybami przy rzeczach klienta
            for j in range(n):
                C.fish_crate(q, x + .02 * (j % 2), z, y + j * .215, yaw + j * 3, j == n - 1, i + 3, ("@bl_niebieska", "@bl_czerwona", "@bl_blekit")[(i + j) % 3])
            q.boxes.append((f"SkrzynkiRyb{i}", x - .32, x + .32, y, y + n * .215 + .03, z - .23, z + .23))
    # regał z zapasem pod ścianą szczytową
    with rek(g, "regal_mroz") as q:
        rack(q, 7.72, 8.62, -.55, 2.75, y, (.95, 1.95), 2, "RegalMroz", "@bl_niebieska", "@stal")
        for v in (.02, .955, 1.955):
            for a, b in ((-.46, 1.02), (1.18, 2.66)):
                C.cold_shelf_goods(q, 7.74, 8.60, a, b, y + v, r)
    with rek(g, "balwan") as q:
        snowman(q, 8.12, 3.62, y)
    # paski kurtyny w drzwiach komory: rozchylone, żeby było widać przejście
    F.sweep(g, [V(xk + .10, 2.36, .32), V(xk + .10, 2.36, 1.98)], .018, "@stal", 8)
    for i in range(9):
        z = .37 + i * .195
        L = (1.95, 1.55, 1.00, .62, .45, .50, .85, 1.45, 1.98)[i]
        g.poly([V(xk + .11 + .02 * (i % 2), 2.36, z - .10), V(xk + .11 + .02 * (i % 2), 2.36, z + .10), V(xk + .13 + .02 * (i % 2), 2.36 - L, z + .10), V(xk + .13 + .02 * (i % 2), 2.36 - L, z - .10)], "@lod", V(1, 0, 0))
    for i, (x, z) in enumerate(((2.6, .3), (6.0, .3))):
        g.light(f"LampaKomora{i}", x, 3.30, z, 2.5, 7.5, (.80, .92, 1), style="rura")
    # rampa: pasy, wieszak na kurtki, tablica, sprężarki
    C.dock(g, -1.55, Z0, y); C.scale_plate(g, -1.55, -1.05, y); C.scale_head(g, Facade(g, V(-3.30, y + 1.55, Z0), V(0, 0, 1), 1, 0, 1, SZ)); g.boxes.append(("WagaEkran", -3.62, -2.98, y + 1.36, y + 1.74, Z0, Z0 + .1))
    C.lane(g, [(-2.95, -2.05), (-2.95, 2.20), (xk - h, 2.20)], y); C.lane(g, [(-.35, .12), (xk - h, .12)], y); C.lane(g, [(-.35, -2.05), (-.35, .12)], y); C.drain(g, -3.75, .95, y)
    C.door_display(g, g.on_wall("x", xk - h, -1, 1.15), y + 2.72)
    with rek(g, "kat_herbata") as q:
        C.tea_corner(q, xk - h, 2.82, y, r)
    C.heater(g, Facade(g, V(xk - h, y + 2.15, 2.82), V(-1, 0, 0), 1, 0, 1, SZ))
    with rek(g, "szafki_bhp") as q:
        C.lockers(q, -7.18, Z1, y)
    with rek(g, "paleta_folia") as q:
        C.wrapped_pallet(q, -6.62, zo + h + .46, y, 1.45, 2)
    g.boxes.append(("SkrzynkiHala", -5.90, -5.38, y, y + 1.1, zo + h + .06, zo + h + .72))
    with rek(g, "skrzynki_hala") as q:
        for j in range(5):
            C.fish_crate(q, -5.62 + .015 * (j % 2), zo + h + .38, y + j * .215, 90 + j * 2, j == 4, 9, ("@bl_niebieska", "@bl_blekit")[j % 2])
    C.footprints(g, [(-.75, -.55), (-1.6, .35), (-.95, 1.15), (xk - h, 1.15)], y)
    for x, z, nm in ((-3.6, .4, "A"), (-1.6, 2.9, "B"), (-6.6, 2.6, "C")):
        hall_lamp(g, f"LampaRampa{nm}", x, z, c, 2.95, 2.5, 7.0, (1, .95, .86))
    for i, z in enumerate((1.55, 2.95)):                                  # sprężarki z manometrami
        with rek(g, f"sprezarka{i}") as q:
            C.compressor(q, -7.95, z, y, ("bl_niebieska", "bl_czerwona")[i], ("szron", "zloto")[i], X0, c, i)
    F.sweep(g, [V(-4.55, y + 1.72, Z1 - .05), V(-2.75, y + 1.72, Z1 - .05)], .020, "@drewno_jasne", 8)
    for i in range(5):
        x = -4.42 + i * .38
        F.sweep(g, [V(x, y + 1.72, Z1 - .05), V(x, y + 1.70, Z1 - .13), V(x, y + 1.75, Z1 - .15)], .009, "@chrom", 7)
        if i in (0, 1, 3):                                                # kufajki
            sl = ("bl_niebieska", "pomarancz", "bl_niebieska")[i % 3]
            g.loft([(V(x, y + 1.70, Z1 - .14), V(.05, 0, 0), V(0, 0, .04)), (V(x, y + 1.62, Z1 - .13), V(.165, 0, 0), V(0, 0, .08)), (V(x, y + 1.30, Z1 - .13), V(.16, 0, 0), V(0, 0, .10)), (V(x, y + 1.02, Z1 - .13), V(.175, 0, 0), V(0, 0, .10)), (V(x, y + 1.0, Z1 - .13), V(.14, 0, 0), V(0, 0, .08))], sl, 22)
            for q in (-1, 1):
                g.snake([(x + q * .14, y + 1.60, Z1 - .13), (x + q * .185, y + 1.35, Z1 - .15), (x + q * .175, y + 1.12, Z1 - .16)], [.050, .052, .046], sl, 12)
            F.sweep(g, [V(x + .07 * math.cos(t), y + 1.70 + .015 * math.sin(t), Z1 - .13 + .05 * math.sin(t)) for t in (math.tau * k / 16 for k in range(17))], .026, "@papier", 9)
    D("x", xk - h, -1, -.35, 1.42, .55, 3, .03); D("x", xk - h, -1, 3.72, 1.55, .55, 7, .03)
    D("z", Z1, -1, -1.85, 1.35, .60, 13, -.02); D("z", Z1, -1, -.95, 1.45, .55, 11, .03); D("x", xo + h, 1, -1.75, 1.45, .55, 15, -.02)
    D("z", Z0, 1, 2.85, 1.50, .62, 5, .02); D("z", Z0, 1, 5.4, 1.45, .85, 1)
    # dyspozytornia: kaloryfer, okno na rampę
    f = g.on_wall("x", X0, 1, -1.0)
    for i in range(9):
        F.rb(f, -.42 + i * .094, -.35 + i * .094, y + .16, y + .72, .04, .13, "@grzejnik", .018)
    g.light("LampaDyspozytor", -7.0, 2.75, -1.0, 1.5, 4.6, (1, .88, .68), style="klosz")
    with rek(g, "prycza") as q:
        C.cot(q, xo - h - .42, -1.70, y)
    C.monitors(g, Facade(g, V(-7.10, y + 1.72, zo - h), V(0, 0, -1), 1, 0, 1, SZ)); g.boxes.append(("Ekrany", -7.82, -6.38, y + 1.45, y + 1.98, zo - h - .12, zo - h))
    for sw in (("x", xk - h, -1, .05, y), ("x", xo - h, -1, .38, y)):
        g.switch(*sw)
    q = g.slot
    q("Mamut", "m_mamut", 6.15, y, 1.55, 180); q("Labedz", "m_labedz", 3.35, y, -1.95, 0)
    q("SzynkiA", "m_szynki", 4.85, y, Z0 + .50, 0); q("SzynkiB", "m_szynki", 1.15, y, Z0 + .50, 0)
    q("RybyA", "m_ryby", 5.15, y, 3.55, 180); q("RybyB", "m_ryby", 4.15, y, 3.55, 180); q("RybyC", "m_ryby", 6.20, y, 3.55, 180)
    q("TortStolik", "m_stolik_skladany", 6.05, y, Z0 + .48, 0); q("Tort", "m_tort_lodowy", 6.05, y, Z0 + .48, 0, "TortStolik")
    q("WiadroA", "m_wiadro_lodow", 6.85, y, -2.25, 0); q("WiadroB", "m_wiadro_lodow", 7.28, y, -2.28, 25); q("WiadroC", "m_wiadro_lodow", 7.05, y, -1.85, -20)
    q("Lodziarka", "m_zamrazarka_lody", -1.15, y, Z1 - .42, 180); q("Roman", "m_pingwin", -.42, y, -.95, 270)
    q("Beczka", "m_beczka", -4.75, y, -2.05, 0); q("Wozek", "wozek_narzedziowy", -5.45, y, Z1 - .45, 180); q("PaletaA", "paleta", -3.65, y, Z1 - .52, 0)
    q("BiurkoDysp", "biurko_drewniane", -7.10, y, .20, 180); q("Termos", "komputer", -7.10, y, .20, 180, "BiurkoDysp"); q("FotelDysp", "fotel_biurowy", -7.10, y, -.75, 0); q("Akta", "szafka_na_dokumenty", -8.20, y, Z0 + .60, 0); q("Kwiat", "roslina_doniczkowa", -8.30, y, .30, 0)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


def tyre(g, x, y, z, r=.31, ax=(0, 1, 0), t=.20):
    F.lathe(g, (x, y, z), ax, [(r * .55, .02), (r * .62, 0), (r * .92, .005), (r, .04), (r, t - .04), (r * .92, t - .005), (r * .62, t), (r * .55, t - .02), (r * .55, .02)], "@guma", 24)


def zlomowisko():
    """"Złompol": plac za blaszanym płotem, stosy aut po prasie, żuraw z magnesem i zgniatarka z taśmą."""
    g = sculptor(Walk("zlomowisko"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, B = .04, 2.95
    bx, bz = -4.95, .95                                                    # róg biura
    m = g.mass(x0, bx, bz, z1, 0, B, "corr")
    n = m.n
    for f in m.all():
        f.zone(0, "rust"); f.zone(.45, "corr")
    n.door(1.15, .95, 2.05, y, light=0, fr="blue", rev="metal_dark", leaf="drzwi_zlom", hinge=1, lamp=True, name="Biuro")
    n.win(-.75, y + 1.0, 1.5, 1.0, nx=2, fr="frame_white", sill="metal_dark", rev="metal_dark")
    m.gable_ends(.55, "x")
    g.gable(x0, bx, bz, z1, B, .55, "x", eave=.25, verge=.18, slot="corr_grey", soffit="metal_dark")
    n.box(-1.65, 1.65, 2.34, 2.88, .02, .05, "metal_dark"); g.decal_on(n, -1.05, 2.20, .80, .80, 11, .02, .056, "zlom"); g.decal_on(n, .85, 2.24, .72, .72, 15, -.05, .056, "zlom")
    # plac
    g.box(x0, x1, 0, y, z0, z1, "concrete"); g.slab(x0 + .02, x1 - .02, y - .2, y, z0 + .02, z1 - .02, name="Plac")
    r = random.Random(77)
    for i, (px_, pz_) in enumerate(((-.55, -1.9), (.35, -.3), (-.9, .75), (-5.9, -.15), (-7.2, .35), (5.9, -.75), (8.1, .3), (-1.6, 1.9), (.7, 1.35))):      # plamy oleju i placki rdzy
        puddle(g, px_, pz_, r.uniform(.5, 1.3), r.uniform(.4, .9), y - .004 + i * .0006, 300 + i, ("@bl_czarna", "@rdza")[i % 2], False)
    # płot z czego popadnie
    def fence(ax, c, a0, a1, out):
        a, i = a0, 0
        while a < a1 - .05:
            w = min(r.uniform(.75, 1.25), a1 - a)
            w = a1 - a if a1 - a - w < .35 else w
            h, o = r.uniform(2.05, 2.55), r.uniform(0, .05)
            sl = r.choice(("corr", "corr_grey", "rust", "corr", "garage", "blue", "corr_grey", "door", "rust"))
            q = [a + .01, a + w - .01]
            lo, hi = (c + o - .025, c + o + .025)
            g.box(*((q[0], q[1], y, h, lo, hi) if ax == "z" else (lo, hi, y, h, q[0], q[1])), sl)
            if sl in ("blue", "door"):                                    # drzwi od lodówki też są płotem
                g.box(*((q[1] - .16, q[1] - .11, 1.1, 1.5, lo - .05, hi + .05) if ax == "z" else (lo - .05, hi + .05, 1.1, 1.5, q[1] - .16, q[1] - .11)), "metal_light")
            p = (a, c - out * .07) if ax == "z" else (c - out * .07, a)
            g.box(p[0] - .045, p[0] + .045, 0, 2.62, p[1] - .045, p[1] + .045, "metal_dark")
            a += w; i += 1
        for v in (.55, 1.85):
            g.box(*((a0, a1, v, v + .07, c - out * .10, c - out * .03) if ax == "z" else (c - out * .10, c - out * .03, v, v + .07, a0, a1)), "metal_dark")
        g.boxes.append(("Plot", *((a0, a1, 0, 2.5, c - .06, c + .06) if ax == "z" else (c - .06, c + .06, 0, 2.5, a0, a1))))
        k = [V(*((u, 2.70 + .05 * math.sin(u * 9), c) if ax == "z" else (c, 2.70 + .05 * math.sin(u * 9), u))) for u in np.arange(a0, a1, .12)]
        F.sweep(g, k, .008, "@stal", 5)
        for u in np.arange(a0 + .2, a1, .36):                              # drut kolczasty
            for t in (0, 1.05, 2.1):
                e = V(math.cos(t), math.sin(t), 0) if ax == "x" else V(0, math.sin(t), math.cos(t))
                o_ = V(*((u, 2.70 + .05 * math.sin(u * 9), c) if ax == "z" else (c, 2.70 + .05 * math.sin(u * 9), u)))
                F.sweep(g, [o_ - e * .045, o_ + e * .045], .004, "@stal", 4)
    gx0, gx1 = -3.60, .80
    fence("z", z0 + .07, x0, gx0, -1); fence("z", z0 + .07, gx1, x1, -1); fence("z", z1 - .07, bx + .05, x1, 1); fence("x", x1 - .07, z0 + .1, z1 - .1, 1); fence("x", x0 + .07, z0 + .1, bz, -1)
    # brama: słupy z felg i szyld na dwuteowniku
    for x in (gx0 - .02, gx1 + .02):
        for i in range(9):
            tyre(g, x, y + i * .20, z0 + .12, .27); F.lathe(g, (x, y + i * .20 + .03, z0 + .12), (0, 1, 0), [(0, 0), (.15, 0), (.15, .14), (0, .14)], "@stal", 16)
        g.box(x - .06, x + .06, y, 4.35, z0 + .06, z0 + .18, "metal_dark"); g.boxes.append(("SlupBramy", x - .27, x + .27, 0, 3.0, z0 - .15, z0 + .39))
    for v in (3.02, 4.28):
        g.box(gx0 - .25, gx1 + .25, v, v + .10, z0 + .04, z0 + .20, "rust")
    ff = Facade(g, V(0, 0, z0 + .05), V(0, 0, -1), 1, 0, 5, "metal_dark")
    ff.box(.30, 2.50, 3.12, 4.28, -.03, .02, "metal_dark"); g.decal_on(ff, 1.40, 2.55, 2.3, 2.3, 0, 0, .026, "zlom")
    for u in (-.45, 3.25):                                                 # kołpaki po bokach szyldu
        F.lathe(g, ff.P(u, 3.70, .0), ff.n, [(.40, 0), (.42, .03), (.36, .06), (.12, .05), (.10, .10), (0, .11)], "@chrom", 28)
        for i in range(6):
            t = math.tau * i / 6
            F.sweep(g, [ff.P(u + .13 * math.cos(t), 3.70 + .13 * math.sin(t), .07), ff.P(u + .33 * math.cos(t), 3.70 + .33 * math.sin(t), .07)], .024, "@stal", 7)
    g.decal_on(ff, -1.75, .95, .72, .72, 1, .03, .05, "zlom"); g.decal_on(ff, 4.55, 1.00, .66, .66, 7, -.04, .05, "zlom"); g.decal_on(ff, -5.4, .95, 1.05, 1.05, 8, .03, .05, "zlom")
    # wraki z prawdziwych aut (scrapkit.wreck): stos A stoi, stos B zdejmuje żuraw, gruz na cegłach czeka na kupca
    U = lambda n: f"res://assets/models/zlecenia/zab_wrak_{n}.glb"; r = random.Random(77); out = []; res = lambda k: f'ExtResource("{k}")'
    for i, n_ in enumerate("dbace"):
        g.prop(f"WrakA{i}", U(n_), 7.50 + r.uniform(-.08, .08), y + i * .575, -1.90 + r.uniform(-.06, .06), 90 + r.uniform(-6, 6) + 180 * (i % 2), 1.0, False)
    g.prop("WrakCegly", U("cegly"), -7.35, y, -1.80, 84, 1.0, False); stock = [(4.02 + r.uniform(-.07, .07), y + i * .575, -1.95 + r.uniform(-.05, .05), 90 + r.uniform(-7, 7) + 180 * (i % 2), k) for i, k in enumerate((2, 4, 1, 3, 0))]
    g.boxes += [("AutaA", 6.10, 8.75, y, y + 2.9, -2.68, -1.12), ("AutaC", -8.80, -5.90, y, y + 1.35, -2.60, -1.02)]
    D2 = lambda f, u, v, w, cell, t=0.0, d_=.012: g.decal_on(f, u, v - w / 2, w, w, cell, t, d_, "zlom2")
    # żuraw na gąsienicach, koło zrzutu, pulpit
    cx_, cz_ = -.40, 3.62
    with rek(g, "zlom_podwozie") as q:
        SK.tracks(q, frame((cx_, y, cz_), 78))
    g.boxes.append(("Zuraw", cx_ - .80, cx_ + .80, y, y + 2.1, cz_ - .80, cz_ + .72)); zx, zz, zr = -2.35, -.75, .95
    for a, b in ((zr, zr - .09), (zr - .22, zr - .26)):
        F.lathe(g, (zx, y, zz), (0, 1, 0), [(a, 0), (a, .006), (b, .006), (b, .0)], "@zolty", 48)
    for i in range(4):
        t = math.pi / 4 + i * math.pi / 2; e, n_ = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t)); o = V(zx, y + .0066, zz); g.poly([o + e * .60 + n_ * .16, o + e * .60 - n_ * .16, o + e * .28], "@zolty", V(0, 1, 0))
    px_, pz_ = -3.62, -.28; PQ = frame((px_, y, pz_), -90)
    with rek(g, "zlom_pulpit") as q:
        SK.console(q, PQ)
    g.boxes.append(("Pulpit", px_ - .25, px_ + .25, y, y + .85, pz_ - .28, pz_ + .28)); lv = PQ(0, .955, .02)
    f_ = Facade(g, PQ(0, 0, .245), PQ(0, 0, 1) - PQ(0, 0, 0), 1, 0, 1, "white"); D2(f_, 0, .36, .50, 0, .02, .030)
    v3 = lambda rows: "PackedVector3Array(" + ", ".join(f"{q_:.4g}" for r_ in rows for q_ in r_[:3]) + ")"
    out.append(NODE("Zuraw", "Node3D", 71570010, "crane", cx_, y, cz_, 0, f'rig = {res("zuraw")}\ntrolley = {res("wozek")}\nmagnet = {res("magnes")}\nlever = {res("dzwignia")}\nwrecks = Array[PackedScene]([{", ".join(res("wrak_" + k) for k in "abcde")}])\nstock = {v3(stock)}\nstock_yaw = PackedFloat32Array({", ".join(f"{q_[3]:.4g}" for q_ in stock)})\nstock_kind = PackedInt32Array({", ".join(str(q_[4]) for q_ in stock)})\nzone = Vector3({zx}, {y:g}, {zz})\nradius = {zr}\nlever_at = Vector3({lv[0]:.4g}, {lv[1]:.4g}, {lv[2]:.4g})\nlever_yaw = -90.0\ncrusher = NodePath("../Zgniatarka")\n'))
    # szef na tronie z opon i tablica combo
    T_ = frame((3.35, y, -.22), -38); B_ = frame((3.55, y, 3.50), 180)
    with rek(g, "zlom_tron") as q:
        SK.throne(q, T_)
    with rek(g, "zlom_tablica") as q:
        SK.scoreboard(q, B_)
    g.boxes += [("Tron", 2.72, 3.98, y, y + 1.2, -.86, .42), ("Tablica", 2.85, 4.25, y, y + 2.1, 3.42, 3.60)]; so, bo = T_(0, .575, .03), B_(0, 1.75, .05)
    out += [NODE("SzefPostac", "Node3D", 71570011, "guest", *so, 142, 'kinds = PackedInt32Array(3)\nclips = PackedStringArray("Idle_3", "Talk_with_Hands_Open", "Listening_Gesture")\nsit = true\nkey = 5\n'),
            NODE("Szef", "Node3D", 71570012, "judge", *so, -38, f'crusher = NodePath("../Zgniatarka")\npaddle = {res("lizak")}\nboard = Vector3({bo[0]:.4g}, {bo[1]:.4g}, {bo[2]:.4g})\nboard_yaw = 180.0\n')]
    D2(Facade(g, T_(0, 0, .245), T_(0, 0, 1) - T_(0, 0, 0), 1, 0, 1, "white"), 0, .29, .42, 1, .02, .034)
    # organy z klaksonów, robot, pies
    ox, oz = 1.86, -2.36; O_ = frame((ox, y, oz), 0); H_ = (.62, .74, .88, 1.0, .82, .68)
    with rek(g, "zlom_organy") as q:
        SK.horn_desk(q, O_, 6, .17)
    g.boxes += [("Organy", ox - .64, ox + .64, y, y + .95, oz - .26, oz + .22), ("StolekOrganow", ox - .27, ox + .27, y, y + .42, oz + .45, oz + .99)]
    out.append(NODE("Klaksony", "Node3D", 71570013, "horns", *O_(0, .925, -.12), 0, f'heights = PackedFloat32Array({", ".join(f"{h_:g}" for h_ in H_)})\ngap = 0.17\npipes = Array[PackedScene]([{res("klakson")}])\n')); g.toy("klaksony", ox, y + 1.05, oz + .10, 0, (1.2, .9, .5))
    rx, rz = -4.45, .36; R_ = frame((rx, y, rz), 158)
    with rek(g, "zlom_robot") as q:
        SK.robot_body(q, R_)
    g.boxes.append(("Zlomek", rx - .36, rx + .36, y, y + 1.5, rz - .32, rz + .32)); D2(Facade(g, R_(-.37, 0, .515), R_(0, 0, 1) - R_(0, 0, 0), 1, 0, 1, "white"), 0, 1.35, .50, 4, 0, .034)
    out.append(NODE("ZlomekGlowa", "Area3D", 71570014, "head", *R_(0, 1.52, 0), 158, HEAD("robot", "robot_sz", "Say hello to Scrappy", ["\"BEEP. Looking for work. I can wave.\"", "\"My heart's from a washing machine. It spins when I see you.\"", "\"A couch? I can't lift. These are my grandfather's shocks.\"", "\"The crusher's my mom. It's complicated.\"", "\"No ones, just zeros. In my bank account.\""], 'jaw_at = Vector3(0, 0.055, 0.155)\nsound = "ui/komp_bip"\npitch = 0.8\nbox = Vector3(0.66, 1.5, 0.6)\nbox_at = Vector3(0, -0.45, 0)\nchew = 0.5\n')))
    K_, M_ = frame((-5.30, y, -2.02), 12), frame((-4.42, y, -1.72), 24)
    with rek(g, "zlom_buda") as q:
        SK.kennel(q, K_); SK.mutt(q, M_)
    g.boxes += [("Buda", -5.82, -4.80, y, y + .95, -2.52, -1.56), ("Pies", -4.72, -4.14, y, y + .8, -2.08, -1.42)]
    out.append(NODE("Burek", "Area3D", 71570015, "head", *M_(0, .60, .10), 24, HEAD("burek", "burek_sz", "Pet the Very Bad Dog", ["The Very Bad Dog wagged his tail. Don't tell the boss.", "He barked. Quietly, so as not to offend anybody.", "He's been guarding the scrap since 2014. Stolen so far, the scrap.", "He likes you more than the client.", "He gave you his paw. There was a screw in it."], 'jaw_at = Vector3(0, 0.075, 0.10)\nsound = "ambient/dog_a"\npitch = 0.85\nbox = Vector3(0.6, 0.95, 0.7)\nbox_at = Vector3(0, -0.2, 0)\n')))
    D2(Facade(g, K_(0, 0, .395), K_(0, 0, 1) - K_(0, 0, 0), 1, 0, 1, "white"), .0, .60, .26, 5, .05, .04)
    # góry złomu i zielsko
    for i, (a, b, c_, h_, sd) in enumerate(((1.75, 4.90, 3.62, 1.05, 5), (-4.70, -2.35, 3.45, 1.15, 9))):
        with rek(g, f"zlom_gora_{'ab'[i]}") as q:
            SK.heap(q, a, b, c_, z1 - .10, y, h_, sd, 38 if i == 0 else 30)
        g.boxes.append((f"Gora{i}", a + .15, b - .15, y, y + h_ * .8, c_ + .20, z1 - .1))
    with rek(g, "zlom_zielsko", shadow=False) as q:
        for i, (x, z) in enumerate(((-8.62, -.72), (-3.98, -2.55), (1.02, -2.58), (5.72, -2.55), (8.68, -.92), (8.66, 3.98), (5.25, 4.18), (1.52, 4.20), (-1.55, 4.22), (-5.05, .20), (2.75, .72), (5.62, -.90), (-5.98, -.92), (-8.72, .70))):
            SK.weeds(q, x, z, y, i)
    D2(Facade(g, V(0, 0, z0 + .195), V(0, 0, 1), 1, 0, 1, "white"), 5.72, 1.52, .72, 6, .03, .02); D2(Facade(g, V(0, 0, z0 + .195), V(0, 0, 1), 1, 0, 1, "white"), 1.86, 2.28, .78, 3, -.03, .02)
    e_ = Facade(g, V(x1 - .195, 0, 0), V(-1, 0, 0), 1, 0, 1, "white"); D2(e_, -.20, 1.60, .78, 12, .02, .02); D2(e_, 3.62, 1.62, .70, 2, -.03, .02); w_ = Facade(g, V(x0 + .195, 0, 0), V(1, 0, 0), 1, 0, 1, "white"); D2(w_, .12, 1.62, .74, 9, .02, .02)
    b_ = Facade(g, V(0, 0, z1 - .195), V(0, 0, -1), 1, 0, 1, "white"); D2(b_, -1.30, 1.72, .78, 10, -.02, .02); D2(b_, -6.05, 1.60, .74, 13, .03, .02); D2(b_, 1.55, 1.66, .60, 14, .03, .02); D2(Facade(g, V(-7.35, 0, -1.02), V(0, 0, 1), 1, 0, 1, "white"), 0, .62, .56, 8, -.04, .0)
    D2(Facade(g, V(bx, 0, 0), V(1, 0, 0), 1, 0, 1, "white"), -1.55, 1.62, .66, 7, .02, .03)
    with rek(g, "zlom_zgniatarka") as q:
        q.decal_on = g.decal_on; crusher(q, y)
    g.prop("PralkaZlom", "res://assets/models/meble/pralka_ladowana.glb", -1.86, y, 3.88, 192, 1.0)
    office(g, x0, bx, bz, z1, y)
    for x, z, nm in ((-1.2, .6, "A"), (4.4, .2, "B")):                        # girlanda nad placem
        g.lamps.append((f"LampaPlac{nm}", x, 3.5, z, 1.5, 6.5, (1, .82, .56)))
    p0, p1 = V(bx, 2.85, 1.3), V(5.2, 3.50, 1.2)
    k = [p0 + (p1 - p0) * t + V(0, -.55 * math.sin(math.pi * t), 0) for t in np.linspace(0, 1, 26)]
    F.sweep(g, k, .010, "@bl_czarna", 6)
    for i in range(2, 25, 2):
        F.lathe(g, k[i], (0, -1, 0), [(.016, 0), (.016, .035), (0, .036)], "@bl_czarna", 8); g.ball(*(k[i] - V(0, .065, 0)), .030, .036, .030, "swiatlo", 12, 8)
    g.foot = [x0, x1, z0, z1]
    g.style = "ind"
    g.finish()
    g.write(f"{OUT}/zlomowisko.glb")
    g.mission = {"mission_title": "Scrap It All", "mission_pay": 1.0, "mission_time": .8, "district": 2, "scrapyard": True,
                 "mission_text": "The client's sick of this junk and wants to see it in cube form. At the scrapyard throw it all on the belt, or put it in the yellow circle and let the magnet do the carrying. The boss likes a combo, so the faster you throw them in, the better. Damage doesn't count. Yes, you read that right."}
    extra = [f'[node name="Zgniatarka" type="Node3D" parent="Shell" unique_id=71570001]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 5.0, {y:g}, 2.15)\nscript = ExtResource("crush")\n'] + out
    g.scene(f"{SCN}/zlomowisko.tscn", RES + "zlomowisko.glb", "złomowisko", (0, 3, 2, 9), 6.4, weight=1.3, pickup=False, extra=extra,
            scripts={k: f"res://scripts/houses/{v}.gd" for k, v in (("crush", "crusher"), ("crane", "magnet_crane"), ("judge", "cube_judge"), ("guest", "house_guest"), ("horns", "pipe_organ"), ("head", "turning_head"))}
            | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in [("zuraw", "zuraw"), ("wozek", "zuraw_wozek"), ("magnes", "magnes"), ("dzwignia", "magnes_dzwignia"), ("lizak", "lizak"), ("klakson", "klakson"), ("robot", "zlomek_glowa"), ("robot_sz", "zlomek_szczeka"), ("burek", "burek_glowa"), ("burek_sz", "burek_zuchwa")] + [(f"wrak_{q}", f"wrak_{q}") for q in "abcde"]})


def crusher(g, y):
    """Korpus zgniatarki wokół węzła Crusher (x = 5,0, z = 2,15): boki taśmy, komora, siłowniki, zsyp na kostki."""
    cx, cz = 5.0, 2.15
    Y, BL, SL = "@zolty", "@bl_czarna", "@stal"
    a, b = V(cx - 3.6, y + .30, cz), V(cx, y + 1.12, cz)
    for q in (-1, 1):                                                     # burty taśmy, rolki, nogi
        z = cz + q * 1.17
        g.hexa([[[V(p[0], p[1] + v, z + s) for s in (-.045, .045)] for v in (-.20, .17)] for p in (a, b)], Y)
        for i in range(9):
            t = (i + .5) / 9; p = a + (b - a) * t
            F.lathe(g, (p[0], p[1] - .06, z + q * .045), (0, 0, q), [(.055, 0), (.055, .012), (.022, .016), (0, .026)], SL, 14)
        for t in (.30, .62, .92):
            p = a + (b - a) * t
            g.box(p[0] - .05, p[0] + .05, y, p[1] - .15, z - .045, z + .045, BL); g.box(p[0] - .10, p[0] + .10, y, y + .03, z - .10, z + .10, SL)
        for i in range(12):                                                # pasy ostrzegawcze na burcie
            t0, t1 = i / 12, (i + 1) / 12
            p, w = a + (b - a) * t0, a + (b - a) * t1
            if i % 2:
                g.hexa([[[V(k[0], k[1] + v, z + q * .045 + s * q) for s in (0, .004)] for v in (.08, .165)] for k in (p, w)], BL)
        for i in range(6):                                                # kolizja burty schodkami
            p, w = a + (b - a) * (i / 6), a + (b - a) * ((i + 1) / 6)
            g.boxes.append(("Burta", p[0], w[0], y, p[1] + .20, z - .045, z + .045))
    F.lathe(g, (a[0], a[1] - .06, cz - 1.12), (0, 0, 1), [(0, 0), (.085, 0), (.085, 2.24), (0, 2.24)], SL, 20)
    X0, X1, h0, h1 = cx + .02, cx + 2.12, y + 1.10, y + 3.10
    for q in (-1, 1):                                                     # ściany komory z siłownikami
        z = cz + q * 1.42
        g.soft_hexa([[[V(x, v, z + s * .12) for s in (-1, 1)] for v in (y, h1 + .12)] for x in (X0, X1)], Y, b=.03)
        g.boxes.append(("Komora", X0, X1, y, h1 + .12, z - .12, z + .12))
        f = Facade(g, V((X0 + X1) / 2, y, z + q * .12), V(0, 0, q), 1, 0, 3, Y)
        for u in (-.98, -.33, .33, .98):
            F.rb(f, u - .055, u + .055, .05, 3.10, -.002, .07, Y, .012)
        for v in (1.55, 2.55):
            F.lathe(g, f.P(0, v, .0), f.n, [(.20, 0), (.20, .05), (.14, .06), (.14, .42), (.16, .43), (.16, .50), (0, .51)], SL, 26)
            F.sweep(g, [f.P(.14, v + .05, .40), f.P(.42, v + .15, .36), f.P(.66, v - .20, .18), f.P(.66, .7, .10)], .026, BL, 9)
        for i in range(10):
            F.rb(f, -1.03 + i * .206, -1.03 + (i + 1) * .206, 2.96, 3.12, .068, .078, BL if i % 2 else "@bl_biala", .002)
        g.decal_on(f, -.66 if q < 0 else .66, 1.10, .60, .60, 2 if q < 0 else 12, .02, .085, "zlom")
    g.box(X0, X1, y, h0 - .02, cz - 1.30, cz + 1.30, "@tk_szary"); g.boxes.append(("DnoKomory", X0, X1, y, h0 - .01, cz - 1.30, cz + 1.30))
    g.box(X0, X1, h0 - .02, h0, cz - 1.30, cz + 1.30, SL)
    g.soft_hexa([[[V(x, v, cz + s * 1.54) for s in (-1, 1)] for v in (h1 + .08, h1 + .30)] for x in (X0 - .06, X1 + .06)], Y, b=.03); g.boxes.append(("DachKomory", X0, X1, h1 + .10, h1 + .30, cz - 1.54, cz + 1.54))
    g.box(X1 - .10, X1, h0 + .85, h1 + .1, cz - 1.30, cz + 1.30, "@tk_szary"); g.boxes.append(("TylKomory", X1 - .10, X1, h0, h1 + .1, cz - 1.30, cz + 1.30))
    for i in range(9):                                                    # gumowe paski na wylocie
        z = cz - 1.14 + i * .285
        g.box(X1 - .06, X1 - .04, h0 + .03, h0 + .88, z - .13, z + .13, "@guma")
    g.hexa([[[V(x, v, cz + s * 1.0) for s in (-1, 1)] for v in ((h0 - .06, h0) if x < X1 + .1 else (h0 - .42, h0 - .36))] for x in (X1, X1 + .45)], SL)
    f = Facade(g, V(X0, 0, cz), V(-1, 0, 0), 1, 0, 4, Y)                       # czoło: szyld, oczy i zęby (bo to paszcza)
    F.rb(f, -1.54, 1.54, y + 3.02, y + 4.12, -.10, .02, Y, .04); g.decal_on(f, 0, y + 2.97, 1.25, 1.25, 3, 0, .026, "zlom")
    for q in (-1, 1):
        o = f.P(q * 1.08, y + 3.52, .02)
        F.lathe(g, o, f.n, [(.25, 0), (.26, .03), (.22, .05), (0, .06)], "@bl_biala", 28); F.lathe(g, o + f.n * .055 + V(0, -.05, -q * .05), f.n, [(.10, 0), (.09, .012), (0, .014)], "@czarny", 20)
        F.sweep(g, [f.P(q * 1.34, y + 3.84, .07), f.P(q * .84, y + 3.68, .07)], .035, BL, 9)
    for i in range(8):
        u = -1.05 + i * .30
        g.poly([f.P(u - .14, y + 3.04, .03), f.P(u + .14, y + 3.04, .03), f.P(u, y + 2.80, .03)], "@bl_biala", f.n); g.poly([f.P(u - .14, y + 3.04, .0), f.P(u + .14, y + 3.04, .0), f.P(u, y + 2.80, .0)], "@bl_biala", -f.n)
    # pulpit z grzybkiem
    px, pz = 1.32, 3.46
    g.box(px - .05, px + .05, y, y + .95, pz - .05, pz + .05, BL); g.soft_hexa([[[V(px + u, y + v + (.10 if s > 0 else 0), pz + s * .12) for s in (-1, 1)] for v in (.92, 1.05)] for u in (-.20, .20)], Y, b=.015)
    F.lathe(g, (px - .08, y + 1.10, pz), (0, 1, -.4), [(.035, 0), (.035, .02), (.055, .03), (.05, .05), (0, .058)], "@bl_czerwona", 20); F.lathe(g, (px + .08, y + 1.10, pz), (0, 1, -.4), [(.030, 0), (.030, .015), (0, .018)], "@tk_zielen", 16)
    g.boxes.append(("Pulpit", px - .2, px + .2, y, y + 1.1, pz - .12, pz + .12))
    F.lathe(g, (X0 + .3, h1 + .30, cz), (0, 1, 0), [(.11, 0), (.11, .04), (.08, .05), (.08, .16), (.05, .20), (0, .21)], "@pomarancz", 20)      # kogut
    # kostki z poprzedniej zmiany
    r = random.Random(12)
    for i, (x, z, v) in enumerate(((8.42, .95, 0), (8.42, 1.55, 0), (8.42, 1.25, .5), (8.42, 3.35, 0), (8.42, 3.90, 0), (8.42, 3.62, .5))):
        s = ("@bl_czerwona", "@tk_zielen", "@bl_niebieska", "@rdza", "@zolty", "@bl_mieta")[i]
        for k in range(4):
            q = .24 + r.uniform(-.02, .02)
            g.soft_hexa([[[V(x + e * (q + r.uniform(-.02, .02)), y + v + .125 * (k + w) - .004 * w, z + t * (q + r.uniform(-.02, .02))) for t in (-1, 1)] for w in (0, 1)] for e in (-1, 1)], s if k % 3 else "@stal", b=.018)
        g.boxes.append((f"Kostka{i}", x - .25, x + .25, y + v, y + v + .5, z - .25, z + .25))


def office(g, x0, x1, z0, z1, y):
    X0, X1, Z0, Z1, c = x0 + T, x1 - T, z0 + T, z1 - T, 2.60
    g.room(R4(X0, X1, Z0, Z1), y, c, "@sciana_krem", "@linoleum", skirt="@bl_czarna", lower=(1.1, "@boazeria"))
    thresholds(g, "@stal")
    g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .008, "zlom")
    D("x", X0, 1, 3.0, 1.30, .55, 13, .03); D("z", Z1, -1, -6.0, 1.30, .55, 9, -.03); D("x", X1, -1, 2.55, 1.35, .60, 1, .02)
    for i in range(5):                                                    # kolekcja kołpaków i tablic
        f = g.on_wall("z", Z1, -1, -8.05 + i * .38); v = y + 1.75 + .16 * (i % 2)
        F.lathe(g, f.P(0, v, 0), f.n, [(.16, 0), (.17, .015), (.14, .03), (.05, .025), (.04, .05), (0, .055)], ("@chrom", "@stal", "@zloto", "@chrom", "@stal")[i], 24)
        for j in range(5 + i % 3):
            t = math.tau * j / (5 + i % 3); F.sweep(g, [f.P(.05 * math.cos(t), v + .05 * math.sin(t), .03), f.P(.135 * math.cos(t), v + .135 * math.sin(t), .03)], .012, "@bl_czarna", 6)
    g.light("LampaBiuroZlom", (X0 + X1) / 2, c, (Z0 + Z1) / 2, 1.2, 4.6, (1, .86, .62), style="klosz"); g.switch("z", Z0, 1, -5.42, y)
    q = g.slot
    q("Biurko", "biurko_drewniane", -7.55, y, 2.35, 0); q("KrzesloSzefa", "fotel_biurowy", -7.55, y, 1.62, 0); q("Kasa", "m_maszyna_pisania", -7.55, y, 2.35, 0, "Biurko")
    q("Kanapa", "m_chesterfield", -6.95, y, Z1 - .52, 180); q("Akta", "szafka_na_dokumenty", -5.74, y, 2.62, 270); q("Kwiat", "roslina_doniczkowa", -8.30, y, 1.55, 0)
    q("Gasnica", "gasnica", -5.42, y, 3.45)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


BUILD = {"zlomowisko": zlomowisko, "chlodnia": chlodnia, "magazyn": magazyn, "fabryka_postep": fabryka}
