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


BUILD = {"magazyn": magazyn}
