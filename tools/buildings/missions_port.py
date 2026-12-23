"""Budynki ze zleceń w przemyśle i porcie (PLAN_ZLECEN.md). Uruchamiane przez missions.py - tam opis i wspólne klocki."""
import math
import random

import numpy as np

import fittings as F
from geo import Facade, V
from missions import OUT, RES, SCN, R4, leaf_base, lever, mirror, thresholds, toilet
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


def ribs(g, ax, c, side, a0, a1, y0, y1, slot, holes=(), step=.30, d=.05):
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
            f.box(-.055, .055, lo, hi, 0, d, slot)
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
    F.lathe(g, (x, y, z), (0, 1, 0), [(.26, 0), (.265, .012), (.17, .13), (.07, .19), (.06, .26), (0, .27)], "@tk_zielen", 26)
    F.lathe(g, (x, y + .012, z), (0, 1, 0), [(.245, 0), (.12, .06), (0, .065)], "@klosz", 26)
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
        a = x - w + 2 * w * (i + .5) / 5
        g.box(a - .10, a + .10, y + .10, y + .125, z - d, z + d, slot)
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
        for v in (.30, .62):
            for q in (-.05, .05):
                F.sweep(g, [o + u * w * v + nn * q + V(0, .12, 0), o + u * w * v + nn * q + V(0, h - .14, 0)], .015, "@stal", 8)
            p = o + u * w * v + nn * .06 + V(0, 1.05, 0)
            F.sweep(g, [p, p + u * .20], .012, "@stal", 8)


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
    g.mission = {"mission_title": "Nie Pytaj, Co W Środku", "mission_pay": 1.25, "mission_time": 1.0, "district": 2,
                 "mission_text": "Skrzynie bez opisu. Jedna cieknie, jedna tyka, jedna szczeka. Klient płaci dobrze i nie lubi pytań. My też nie lubimy odpowiedzi."}
    g.scene(f"{SCN}/magazyn.tscn", RES + "magazyn.glb", "magazyn w porcie", (0, 3, 2, 13), B + 2.4, weight=1.0)


def port_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xo, zo = -5.30, .30                                                   # biuro w rogu od ulicy
    BL, W_ = "@bl_czarna", "@tk_szary"
    g.inner_door("DrzwiBiuro", "x", xo, -.60, y, w=1.0, h=2.1, hinge=-1, swing=-1, leaf="drzwi_biuro_port", slot="@zolty")
    g.room([(X0, Z1), (X0, zo + h), (xo + h, zo + h), (xo + h, Z0), (X1, Z0), (X1, Z1)], y, c, "@tk_szary", "@beton_garaz", ceil="@sciana_grafit", skirt=None)
    g.room(R4(X0, xo - h, Z0, zo - h), y, 2.75, "@sciana_krem", "@linoleum", skirt=BL)
    thresholds(g, "@stal")
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .056, "port")
    r = random.Random(13)
    # blacha w fale od środka, słupy i kratownice
    ribs(g, "z", Z0, 1, xo + h, X1, y, c, W_, ((-.75, 1.95, 0, 2.5), (-4.70, -3.50, 0, 2.35))); ribs(g, "z", Z1, -1, X0, X1, y, c, W_); ribs(g, "x", X1, -1, Z0, Z1, y, c, W_); ribs(g, "x", X0, 1, zo + h, Z1, y, c, W_)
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
    container(g, -8.50, -2.95, 1.72, 4.02, y, 2.62, "@bl_czerwona", 11)
    rack(g, 7.62, 8.60, -2.40, 4.02, y, (1.85, 3.15), 3, "Regal")
    for v, z, k in ((1.85, -1.75, 0), (1.85, .80, 1), (1.85, 2.9, 2), (3.15, -1.1, 2), (3.15, 1.4, 0), (3.15, 3.2, 1)):
        pallet(g, 8.11, z, y + v, .44, .50)
        b = y + v + .125
        if k == 0:
            for i in range(2):
                for j in range(2):
                    carton(g, 7.72 + i * .40, 8.08 + i * .40, b, b + .34, z - .44 + j * .44, z - .04 + j * .44)
            carton(g, 7.86, 8.30, b + .34, b + .66, z - .28, z + .16)
        elif k == 1:                                                     # worki
            for j in range(3):
                for i in range(2):
                    q = V(8.11, b + .075 + j * .135, z - .22 + i * .44)
                    g.loft([(q - V(.38, 0, 0), V(0, .03, 0), V(0, 0, .10)), (q - V(.34, 0, 0), V(0, .072, 0), V(0, 0, .19)), (q, V(0, .080, 0), V(0, 0, .215)), (q + V(.34, 0, 0), V(0, .072, 0), V(0, 0, .19)), (q + V(.38, 0, 0), V(0, .03, 0), V(0, 0, .10))], "tk_krem" if j % 2 else "sznur", 18)
        else:
            for i in range(2):
                for j in range(2):
                    F.lathe(g, (7.90 + i * .42, b, z - .22 + j * .44), (0, 1, 0), [(0, 0), (.185, 0), (.19, .02), (.18, .03), (.18, .24), (.19, .25), (.18, .26), (.18, .46), (.19, .48), (.17, .50), (.16, .485), (0, .485)], ("@bl_niebieska", "@zolty", "@tk_zielen", "@bl_niebieska")[i * 2 + j], 22)
    # paleciak
    px, pz = 5.75, -1.20
    for q in (-.17, .17):
        g.soft_hexa([[[V(px + q + a * .075, y + b, pz + d) for d in (0, 1.10)] for b in (.045, .10)] for a in (-1, 1)], "@bl_czerwona", b=.012)
        F.lathe(g, (px + q - .05, y + .04, pz + .98), (1, 0, 0), [(0, 0), (.04, 0), (.04, .10), (0, .10)], "@guma", 14)
    g.soft_hexa([[[V(px + a, y + b, pz + d) for d in (-.16, .04)] for b in (.08, .42)] for a in (-.22, .22)], "@bl_czerwona", b=.02)
    for q in (-.08, .04):
        F.lathe(g, (px + q, y + .09, pz - .08), (1, 0, 0), [(0, 0), (.09, 0), (.09, .05), (0, .05)], "@guma", 18)
    F.lathe(g, (px, y + .42, pz - .06), (0, 1, 0), [(.05, 0), (.05, .16), (.03, .18), (0, .18)], "@chrom", 14); F.sweep(g, [V(px, y + .45, pz - .10), V(px, y + 1.12, pz - .42)], .022, "@bl_czarna", 10)
    F.sweep(g, [V(px, y + 1.10, pz - .41), V(px - .13, y + 1.17, pz - .45), V(px - .10, y + 1.31, pz - .51), V(px + .10, y + 1.31, pz - .51), V(px + .13, y + 1.17, pz - .45), V(px, y + 1.10, pz - .41)], .016, "@bl_czarna", 10)
    g.boxes.append(("Paleciak", px - .26, px + .26, y, y + 1.2, pz - .55, pz + .05))
    # palety pod ścianą, liny, haki
    for i in range(5):
        pallet(g, -2.05, 3.62, y + i * .13)
    g.boxes.append(("Palety", -2.66, -1.44, y, y + .65, 3.21, 4.03))
    for j, x in enumerate((3.10, 3.42)):                                   # zwoje liny na hakach
        f = g.on_wall("z", Z0, 1, x)
        F.rb(f, -.03, .03, 1.78, 1.90, .05, .075, "@stal", .004); F.sweep(g, [f.P(0, 1.84, .07), f.P(0, 1.80, .15), f.P(0, 1.86, .17)], .010, "@stal", 8)
        for q in range(3):
            F.sweep(g, [f.P((.13 + q * .008) * math.sin(t), 1.52 - .30 * math.cos(t) * (1 + q * .03) * -1 - .0, .10 + q * .022) for t in (math.tau * i / 22 for i in range(23))], .013, ("@sznur", "@bl_niebieska")[j], 8)
    D("z", Z0, 1, 2.45, 1.15, .60, 5, .02); D("x", xo + h, 1, -1.75, 1.45, .55, 6, -.03); D("x", xo + h, 1, -2.25, .95, .50, 14, .02); D("z", Z1, -1, 1.4, 1.55, 1.0, 1); D("z", Z1, -1, 4.35, 1.30, .85, 12)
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
    g.poly([V(x0, B, z0), V(x1, B, z0), V(x1, B, z1), V(x0, B, z1)], "bitumen", V(0, 1, 0))
    saw_roof(g, x0, x1, z0, z1, B, 5)
    g.stack(-6.9, 3.35, B - .2, 13.8, .62)
    factory_inside(g, x0, x1, z0, z1, y, B)
    g.foot = [x0, x1, z0, z1]
    g.style = "ind"
    g.finish()
    g.write(f"{OUT}/fabryka_postep.glb")
    g.mission = {"mission_title": "Sejf Prezesa", "mission_pay": 1.15, "mission_time": 1.2, "district": 2,
                 "mission_text": "Sejf stoi na piętrze, waży tyle co wy wszyscy i ma kółka. Schody kończą się drzwiami, drzwi kończą się ulicą. Dźwigajcie w trzech, czterech, a na dole niech nikt nie stoi."}
    g.scene(f"{SCN}/fabryka_postep.tscn", RES + "fabryka_postep.glb", "stara fabryka", (0, 1, 2, 7), 14.5, weight=1.0)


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
    g.banister([(.95, sz1 + .06), (.95, Z1 - .04)], y2, tread="@drewno_ciemne", white="@tk_szary")
    for v in (y2 - .01,):                                                 # żółta krawędź ostatniego stopnia
        g.box(-1.0, 1.0, v, v + .014, sz1 - .24, sz1 - .16, "@zolty", "d")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0, yy=y: g.decal(ax, cc, sd, a, yy + v, w, w, cell, t, .006, "fabryka")
    r = random.Random(52)
    for i in range(7):                                                   # rysy na ścianie po poprzednim sejfie
        z = 2.5 - i * .5
        yy = y + (z - sz0) / (sz1 - sz0) * (y2 - y) + r.uniform(.35, .7)
        f = g.on_wall("x", xw + h, 1, z)
        F.sweep(g, [f.P(-.20, yy, .002), f.P(.0, yy - .16, .002), f.P(.18, yy - .30, .002)], .010, "@gips", 6)
    # hala: wał transmisyjny z trybikami i pasami, prasa, taśma z produktem
    zt, yt = Z1 - .24, 4.65
    F.sweep(g, [V(1.35, yt, zt), V(X1 - .1, yt, zt)], .045, "@stal", 14)
    for x in (1.6, 3.9, 6.2, X1 - .2):
        g.box(x - .06, x + .06, yt - .12, yt + .12, zt - .08, Z1, BL); g.box(x - .10, x + .10, yt - .30, yt + .30, Z1 - .04, Z1, BL)
    for x, r_, sl in ((2.3, .40, "@bl_czerwona"), (3.05, .30, "@zloto"), (5.1, .46, "@tk_zielen"), (7.3, .34, "@bl_czerwona")):
        F.lathe(g, (x - .06, yt, zt), (1, 0, 0), [(0, .02), (r_ * .5, .02), (r_ * .8, .035), (r_ * .82, 0), (r_, 0), (r_, .12), (r_ * .82, .12), (r_ * .8, .085), (r_ * .5, .10), (0, .10)], sl, 30)
    f = Facade(g, V(0, 0, Z1), V(0, 0, -1), 1, 0, 3, BL)
    gs = [(-3.85, 3.05, .52, 12, "@zloto"), (-4.62, 2.52, .40, 10, "@bl_czerwona"), (-3.55, 2.10, .42, 10, "@tk_zielen")]
    for u, v, r_, t, sl in gs:                                              # zazębione koła na tylnej ścianie
        gear(g, f.P(u, v + y, .05), f.n, r_, .10, t, sl)
    # prasa
    px, pz = 7.55, 3.10
    g.soft_hexa([[[V(px + a * .62, y + b, pz + c * .50) for c in (-1, 1)] for b in (0, .55)] for a in (-1, 1)], "@tk_zielen", b=.04)
    for q in (-1, 1):
        g.soft_hexa([[[V(px + q * .50 + a * .12, y + b, pz + c * .36) for c in (-1, 1)] for b in (.50, 2.75)] for a in (-1, 1)], "@tk_zielen", b=.035)
    g.soft_hexa([[[V(px + a * .70, y + b, pz + c * .46) for c in (-1, 1)] for b in (2.55, 3.15)] for a in (-1, 1)], "@tk_zielen", b=.05)
    g.soft_hexa([[[V(px + a * .34, y + b, pz + c * .28) for c in (-1, 1)] for b in (1.55, 2.0)] for a in (-1, 1)], "@zolty", b=.03)
    F.lathe(g, (px, y + 1.98, pz), (0, 1, 0), [(.13, 0), (.13, .60)], "@chrom", 24); F.lathe(g, (px, y + 1.42, pz), (0, 1, 0), [(0, 0), (.16, 0), (.16, .14)], "@stal", 24)
    g.box(px - .34, px + .34, y + .55, y + .66, pz - .32, pz + .32, "@stal")
    ff = Facade(g, V(px, y, pz - .46), V(0, 0, -1), 1, 0, 3, "@zolty")
    F.rb(ff, -.46, .46, 2.68, 3.02, 0, .012, "@zloto", .006); g.decal_on(ff, 0, 2.52, .66, .66, 11, 0, .016, "fabryka")
    for i in range(10):
        F.rb(ff, -.62 + i * .124, -.62 + (i + 1) * .124, .40, .50, .035, .05, "@zolty" if i % 2 else BL, .002)
    for q, sl in ((-.30, "@bl_czerwona"), (-.14, "@tk_szary")):
        F.lathe(g, (px + q, y + .24, pz - .52), (0, 0, -1), [(.055, 0), (.055, .02), (.042, .024), (.042, .05), (0, .056)], sl, 18)
    g.boxes.append(("Prasa", px - .64, px + .64, y, y + 3.1, pz - .52, pz + .50))
    # taśma produkcyjna
    a, b, zc = 3.10, 6.70, 2.55
    for x in (a + .2, (a + b) / 2, b - .2):
        for z in (zc - .26, zc + .26):
            g.box(x - .035, x + .035, y, y + .72, z - .035, z + .035, "@stal")
        g.box(x - .03, x + .03, y + .22, y + .27, zc - .26, zc + .26, "@stal")
    for z in (zc - .30, zc + .30):
        g.box(a, b, y + .68, y + .82, z - .025, z + .025, "@tk_zielen")
    for x in (a + .06, b - .06):
        F.lathe(g, (x, y + .75, zc - .27), (0, 0, 1), [(0, 0), (.065, 0), (.065, .54), (0, .54)], "@guma", 20)
    g.box(a + .06, b - .06, y + .795, y + .818, zc - .27, zc + .27, "@guma"); g.box(a + .06, b - .06, y + .685, y + .70, zc - .27, zc + .27, "@guma")
    for i in range(7):
        x = a + .32 + i * .49
        if i != 4:
            gear(g, (x, y + .820, zc + r.uniform(-.10, .10)), (0, 1, 0), .13, .035, 9, ("@zloto", "@stal", "@bl_czerwona")[i % 3], 4)
        else:                                                            # czyjaś kanapka
            g.soft_hexa([[[V(x + p * .07, y + .822 + q, zc + o * .06) for o in (-1, 1)] for q in (0, .022)] for p in (-1, 1)], "@drewno_jasne", b=.008); g.soft_hexa([[[V(x + p * .074, y + .843 + q, zc + o * .064) for o in (-1, 1)] for q in (0, .010)] for p in (-1, 1)], "@tk_zielen", b=.003); g.soft_hexa([[[V(x + p * .07, y + .852 + q, zc + o * .06) for o in (-1, 1)] for q in (0, .022)] for p in (-1, 1)], "@drewno_jasne", b=.008)
    g.boxes.append(("Tasma", a, b, y, y + .84, zc - .33, zc + .33))
    for i in range(14):                                                  # pas ewakuacyjny na posadzce
        g.box(1.30 + i * .5, 1.55 + i * .5, y, y + .003, -.98, -.90, "@zolty", "d"); g.box(1.30 + i * .5, 1.55 + i * .5, y, y + .003, 1.42, 1.50, "@zolty", "d")
    for i, (x, z) in enumerate(((3.0, .8), (6.5, .8))):
        hall_lamp(g, f"LampaHala{i}", x, z, c2, 3.95, 2.0, 7.0)
    D("z", Z0, 1, 1.42, 1.35, .52, 6, -.03); D("x", X1, -1, .6, 1.70, 1.6, 5); D("x", X1, -1, -1.9, 1.55, .55, 1, .03)
    D("x", xw + h, 1, -2.43, 1.42, .28, 13); D("x", X1, -1, 1.95, 1.45, .55, 2, -.02)
    # stołówka: kuchnia wydaje przez okienko, stół z ceratą; szatnia: ławka, umywalka
    counter(g, -4.80, -2.60, 3.45, 3.92, y, .95, "@bl_mieta", "@bl_biala")
    for i, x in enumerate((-4.45, -3.95, -3.45)):                          # garnki z zupą
        F.lathe(g, (x, y + .95, 3.70), (0, 1, 0), [(0, 0), (.15, 0), (.16, .01), (.16, .20), (.17, .205), (.165, .215), (.15, .205), (.15, .17), (0, .17)], ("@stal", "@bl_czerwona", "@stal")[i], 26); F.lathe(g, (x, y + 1.12, 3.70), (0, 1, 0), [(.148, 0), (0, .002)], ("@tk_zielen", "@pomarancz", "@tk_zielen")[i], 22)
        for q in (-1, 1):
            F.sweep(g, [V(x + q * .155, y + 1.08, 3.66), V(x + q * .20, y + 1.09, 3.66), V(x + q * .20, y + 1.09, 3.74), V(x + q * .155, y + 1.08, 3.74)], .009, BL, 8)
    F.sweep(g, [V(-3.90, y + 1.12, 3.66), V(-3.80, y + 1.36, 3.56)], .008, "@chrom", 8)
    for i in range(6):
        F.lathe(g, (-2.90, y + .95 + i * .018, 3.70), (0, 1, 0), [(0, 0), (.06, 0), (.11, .020), (.105, .022), (.055, .006), (0, .006)], "@bl_biala", 24)
    D("z", Z1, -1, -3.75, 1.45, .55, 8, .02); D("x", xw - h, -1, .8, 1.45, .50, 14, -.02); D("x", xs + h, 1, 2.35, 1.40, .48, 1, .03)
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
    q("Wozek", "wozek_narzedziowy", 7.95, y, -1.55, 270); q("StolWarsztat", "stol_warsztatowy", 8.10, y, .55, 270); q("Beczka", "m_beczka_zupy", 1.75, y, 3.70, 180); q("Paleta", "paleta", 2.60, y, .35, 0); q("Gasnica", "gasnica", 1.30, y, 2.90)
    g.zones = [(X0, X1, y - .1, c2, Z0, Z1)]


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
    g.poly([V(x0, B, z0), V(x1, B, z0), V(x1, B, z1), V(x0, B, z1)], "bitumen", V(0, 1, 0))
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
    g.mission = {"mission_title": "Towar Wrażliwy", "mission_pay": 1.2, "mission_time": .95, "district": 2,
                 "mission_text": "W komorze minus osiemnaście i ślisko jak na weselu po północy. Towar topnieje, jak tylko wyjedzie. Trzymajcie mrożonki razem, to dłużej wytrzymają. Mamuta nie budzić."}
    g.scene(f"{SCN}/chlodnia.tscn", RES + "chlodnia.glb", "chłodnia", (0, 3, 2, 17), B + 3.0, weight=1.0, extra=extra,
            scripts={"slip": "res://scripts/houses/slip_zone.gd", "cold": "res://scripts/houses/cold_zone.gd"})


def cold_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xk, xo, zo = .20, -5.35, .70                                          # ściana komory, dyspozytornia w rogu
    BL, SZ, SR = "@bl_czarna", "@tk_szary", "@szron"
    g.inner_door("DrzwiKomora", "x", xk, 1.15, y, w=1.70, h=2.35, hinge=1, swing=-1, leaf="drzwi_komora", slot="@bl_niebieska")
    g.inner_door("DrzwiDyspozytor", "x", xo, -.35, y, w=1.0, h=2.1, hinge=-1, swing=-1, leaf="drzwi_dyspozytor", slot=BL)
    g.room([(X0, Z1), (X0, zo + h), (xo + h, zo + h), (xo + h, Z0), (xk - h, Z0), (xk - h, Z1)], y, c, "@sciana_biala", "@beton_garaz", ceil=SZ, skirt=None, lower=(1.2, "@bl_blekit"))
    g.room(R4(X0, xo - h, Z0, zo - h), y, 2.75, "@sciana_krem", "@linoleum", skirt=BL)
    g.room(R4(xk + h, X1, Z0, Z1), y, 3.30, "@bl_biala", "@szron", ceil="@bl_biala", skirt="@stal")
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
    # szyna z hakami i półtusze przy tylnej ścianie
    F.sweep(g, [V(K0 + .1, 2.95, 3.35), V(3.75, 2.95, 3.35)], .028, "@chrom", 12)
    for x in (.7, 2.1, 3.5):
        F.sweep(g, [V(x, 2.95, 3.35), V(x, 3.30, 3.35)], .016, "@stal", 8)
    for i, x in enumerate((.95, 1.55, 2.75)):
        F.sweep(g, [V(x, 2.98, 3.35), V(x + .03, 2.90, 3.35), V(x, 2.72, 3.35)], .010, "@chrom", 8)
        L = lambda pts, sl: g.loft([(V(x + u, v, 3.35 + w), V(a_, 0, 0), V(0, 0, d_)) for u, v, w, a_, d_ in pts], sl, 24)
        L(((0, 2.78, 0, .020, .020), (0, 2.70, 0, .045, .040), (0, 2.58, 0, .040, .036)), "papier")                                       # kość nogi
        L(((0, 2.62, 0, .045, .042), (.02, 2.44, 0, .105, .085), (.04, 2.25, .01, .175, .120), (.03, 2.08, .01, .155, .110), (.01, 1.90, 0, .125, .085), (.02, 1.66, 0, .165, .100), (.03, 1.42, 0, .185, .115), (.01, 1.24, 0, .150, .100), (-.02, 1.12, 0, .085, .070), (-.03, 1.05, 0, .040, .035)), "mieso")
        L(((.10, 2.30, -.02, .020, .030), (.15, 2.12, 0, .060, .085), (.12, 1.90, 0, .045, .070), (.16, 1.62, 0, .050, .090), (.18, 1.40, 0, .050, .095), (.13, 1.22, 0, .040, .070), (.10, 1.16, 0, .010, .020)), "tk_krem")       # płat tłuszczu
        L(((-.12, 1.62, 0, .012, .012), (-.16, 1.48, -.02, .045, .040), (-.20, 1.26, -.03, .036, .034), (-.21, 1.10, -.03, .018, .018)), "mieso")      # łopatka
        ff = Facade(g, V(x, 0, 3.35 - .125), V(0, 0, -1), 1, 0, 3, "@papier")
        for j in range(5):                                               # żebra
            F.sweep(g, [ff.P(-.09, 1.74 - j * .085, -.045), ff.P(.02, 1.76 - j * .085, -.010), ff.P(.12, 1.70 - j * .085, -.040)], .013, "@papier", 7)
        F.rb(ff, -.01, .07, 2.14, 2.27, .0, .004, "@zolty", .001)
        g.boxes.append((f"Poltusza{i}", x - .16, x + .16, 1.06, 2.7, 3.25, 3.46))
    # regał z zapasem pod ścianą szczytową
    rack(g, 7.72, 8.62, -.55, 2.75, y, (.95, 1.95), 2, "RegalMroz", "@bl_niebieska", "@stal")
    for v in (.04, .97, 1.97):
        for z in (.27, 1.93):
            for j in range(2):
                if r.random() < .85:
                    carton(g, 7.84 + .02 * j, 8.44, y + v + .03, y + v + .03 + r.uniform(.34, .52), z - .66 + j * .70, z - .06 + j * .70)
                    g.soft_hexa([[[V(a, y + v + .03 + b, z - .62 + j * .70 + q) for q in (.12, .40)] for b in (.10, .26)] for a in (7.835, 7.85)], ("@bl_blekit", "@bl_roz")[(j + int(v)) % 2], b=.002)
    snowman(g, 8.12, 3.62, y)
    # paski kurtyny w drzwiach komory: rozchylone, żeby było widać przejście
    F.sweep(g, [V(xk + .10, 2.36, .32), V(xk + .10, 2.36, 1.98)], .018, "@stal", 8)
    for i in range(9):
        z = .37 + i * .195
        L = (1.95, 1.55, 1.00, .62, .45, .50, .85, 1.45, 1.98)[i]
        g.poly([V(xk + .11 + .02 * (i % 2), 2.36, z - .10), V(xk + .11 + .02 * (i % 2), 2.36, z + .10), V(xk + .13 + .02 * (i % 2), 2.36 - L, z + .10), V(xk + .13 + .02 * (i % 2), 2.36 - L, z - .10)], "@lod", V(1, 0, 0))
    for i, (x, z) in enumerate(((2.6, .3), (6.0, .3))):
        g.light(f"LampaKomora{i}", x, 3.30, z, 1.7, 6.5, (.70, .88, 1), style="rura")
    # rampa: pasy, wieszak na kurtki, tablica, sprężarki
    for i in range(16):
        a = -2.75 + i * .15
        g.box(a, a + .15, y, y + .003, -2.40, -2.22, "@zolty" if i % 2 else BL, "d")
    for x, z, nm in ((-3.6, .4, "A"), (-1.6, 2.9, "B"), (-6.6, 2.6, "C")):
        hall_lamp(g, f"LampaRampa{nm}", x, z, c, 2.85, 1.9, 6.0)
    for i, z in enumerate((1.55, 2.95)):                                  # sprężarki z manometrami
        x = -7.95
        g.box(x - .55, x + .55, y, y + .12, z - .42, z + .42, BL)
        F.lathe(g, (x - .50, y + .50, z), (1, 0, 0), [(0, 0), (.24, .01), (.31, .07), (.31, .80), (.24, .86), (0, .87)], ("@bl_niebieska", "@bl_czerwona")[i], 28)
        F.lathe(g, (x + .10, y + .78, z), (0, 1, 0), [(.12, 0), (.12, .22), (.15, .23), (.15, .30), (.08, .34), (0, .34)], "@stal", 20)
        F.sweep(g, [V(x + .10, y + 1.10, z), V(x + .10, y + 1.55, z), V(X0 + .06, y + 1.55, z), V(X0 + .06, c, z)], .030, ("@szron", "@zloto")[i], 10)
        o = V(x + .38, y + .55, z); F.lathe(g, o, (1, 0, 0), [(.09, 0), (.095, .03), (.085, .035), (.080, .025), (0, .025)], "@chrom", 22); F.lathe(g, o + V(.026, 0, 0), (1, 0, 0), [(.080, 0), (0, .001)], "@papier", 20); F.sweep(g, [o + V(.032, 0, 0), o + V(.032, .045, .035 - .07 * i)], .005, "@bl_czerwona", 6)
        g.boxes.append((f"Sprezarka{i}", x - .56, x + .56, y, y + 1.1, z - .43, z + .43))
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
    D("x", xk - h, -1, -.35, 1.42, .55, 3, .03); D("x", xk - h, -1, 2.55, 1.42, .55, 4, -.02); D("x", xk - h, -1, 3.25, 1.42, .55, 7, .03)
    D("z", Z1, -1, -1.85, 1.35, .60, 13, -.02); D("z", Z1, -1, -.95, 1.35, .55, 11, .03); D("x", xo + h, 1, -1.75, 1.45, .55, 15, -.02)
    D("z", Z0, 1, 2.85, 1.50, .62, 5, .02); D("z", Z0, 1, 5.4, 1.45, .85, 1)
    # dyspozytornia: kaloryfer, okno na rampę
    f = g.on_wall("x", X0, 1, -1.0)
    for i in range(9):
        F.rb(f, -.42 + i * .094, -.35 + i * .094, y + .16, y + .72, .04, .13, "@grzejnik", .018)
    g.light("LampaDyspozytor", -7.0, 2.75, -1.0, 1.2, 4.2, (1, .88, .68), style="klosz")
    for sw in (("x", xk - h, -1, .05, y), ("x", xo - h, -1, .38, y)):
        g.switch(*sw)
    q = g.slot
    q("Mamut", "m_mamut", 6.15, y, 1.55, 0); q("Labedz", "m_labedz", 3.35, y, -1.95, 0)
    q("SzynkiA", "m_szynki", 4.85, y, Z0 + .50, 0); q("SzynkiB", "m_szynki", 1.15, y, Z0 + .50, 0)
    q("RybyA", "m_ryby", 5.15, y, 3.55, 180); q("RybyB", "m_ryby", 4.15, y, 3.55, 180); q("RybyC", "m_ryby", 6.20, y, 3.55, 180)
    q("TortStolik", "m_stolik_skladany", 3.35, y, 1.10, 0); q("Tort", "m_tort_lodowy", 3.35, y, 1.10, 0, "TortStolik")
    q("WiadroA", "m_wiadro_lodow", 7.20, y, -2.15, 0); q("WiadroB", "m_wiadro_lodow", 7.75, y, -2.10, 25); q("WiadroC", "m_wiadro_lodow", 7.45, y, -1.65, -20)
    q("Lodziarka", "m_zamrazarka_lody", -1.15, y, Z1 - .42, 180); q("Roman", "m_pingwin", -.42, y, -.95, 270)
    q("Beczka", "m_beczka", -4.75, y, -2.05, 0); q("Wozek", "wozek_narzedziowy", -5.55, y, Z1 - .45, 180); q("PaletaA", "paleta", -3.65, y, 3.05, 0)
    q("BiurkoDysp", "biurko_drewniane", -7.10, y, .20, 180); q("Termos", "komputer", -7.10, y, .20, 180, "BiurkoDysp"); q("FotelDysp", "fotel_biurowy", -7.10, y, -.75, 0); q("Akta", "szafka_na_dokumenty", -8.20, y, Z0 + .60, 0); q("Kwiat", "roslina_doniczkowa", -5.90, y, Z0 + .40, 0)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


BUILD = {"chlodnia": chlodnia, "magazyn": magazyn, "fabryka_postep": fabryka}
