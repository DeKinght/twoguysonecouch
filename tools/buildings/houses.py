"""Domy na przedmieścia. Szerokości i głębokości (z okapami) pasują do działek SuburbBuilder:
wąska 6,4 / 8,2 m, szeroka 11,6 / 12,9 m; głębokość 6,3 / 9,0 / 11,2 m."""
import math

import numpy as np

from geo import Geo, V

PASTEL = [0, 1, 2, 3, 4, 5, 6, 7]
MODERN = [0, 8, 9, 10]
RED = [0, 1, 2, 3]       # dachówki
DARK = [4, 5, 6]


def chata(name, w, d, h=2.9, rise=2.6, slot="plaster", roof="tile", porch=False, dormer=False):
    """Mały dom z użytkowym poddaszem, kalenica wzdłuż ulicy."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z, z, 0, h, slot)
    m.gable_ends(rise)
    g.gable(-x, x, -z, z, h, rise, eave=.35, verge=.25, slot=roof)
    n = m.n
    n.door(-w * .02, 1.0, 2.15, .17 if porch else .02, light=.3, sur="trim" if not porch else None)
    for s in (-1, 1):       # z okiennicami: okno w połowie drogi między listwą drzwi a rurą
        u = s * w * .32 if porch else (-w * .02 + s * .72 + s * (x - .30)) / 2
        n.win(u, .95, w * (.2 if porch else .175), 1.35, ny=[.65], shut="door" if not porch else None, extra="box" if s < 0 else None)
    m.s.row(2, .95, 1.3, 1.3, .4)
    for f in (m.e, m.w):
        f.row(2, .95, 1.0, 1.3, .5, sur="trim")
        f.win(0, h + .35, 1.0, 1.2, sur="trim")
        f.plinth()
        f.band(h - .06, .12, .04, "trim", ext=False)
    m.e.meter(-d * .32)
    m.s.plinth()
    n.plinth(gaps=[(-w * .02 - .6, -w * .02 + .6)])
    for s in (-1, 1):
        n.pipe(s * (x - .12), .1, h - .25, neck=.4)
    g.chimney(w * .22, z * .25, h + rise * .4, h + rise + .75)
    if porch:
        g.steps(w * .02, -z - 1.15, 1.8, 1)
        g.box(w * .02 - 1.0, w * .02 + 1.0, 0, .17, -z - 1.15, -z, "concrete")
        for s in (-.9, .9):
            g.box(w * .02 + s - .07, w * .02 + s + .07, .17, 2.5, -z - 1.1, -z - .96, "wood")
        g.gable(w * .02 - 1.0, w * .02 + 1.0, -z - 1.1, -z + .3, 2.5, .6, axis="z", eave=.15, verge=.12, slot=roof, th=.1, gutter=False)
        g.poly([V(w * .02 - 1, 2.5, -z - 1.08), V(w * .02 + 1, 2.5, -z - 1.08), V(w * .02, 3.1, -z - 1.08)], "wood", V(0, 0, -1))
    if dormer:
        k = g.mass(-1.0, 1.0, -z + .55, 0, h, h + 1.75, slot, solid=False)
        k.gable_ends(.7, "z")
        k.n.win(0, h + .7, 1.2, 1.0, sur="trim")
        g.gable(-1.0, 1.0, -z + .55, 0, h + 1.75, .7, axis="z", eave=.18, verge=.2, slot=roof, th=.12, gutter=False)
    else:
        rs = math.atan2(rise, z)
        for s in (-1, 1):   # okna połaciowe
            q = .45
            y, zz = h + rise * q + .17, -z + z * q
            t = V(0, math.sin(rs), math.cos(rs))
            nn = V(0, math.cos(rs), -math.sin(rs))
            c = V(s * w * .24, y, zz)
            a = [c + V(i * .4, 0, 0) + t * j * .6 + nn * .05 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            g.poly(a, "glass", nn, rnd=.3 + s * .1, uv2=[(0, 0), (1, 0), (1, 1), (0, 1)])
            for i in range(4):
                g.beam(a[i], a[(i + 1) % 4], .1, "metal_dark")
    if g.rng.random() < .6:
        q = -z + .95        # maszt stoi na połaci, talerz patrzy znad okapu
        g.dish((x - .45, h + rise * (z + q + .1) / z + .60, q), (.5, .5, -.8))
    return g


def kostka(name, w, d, floors=2, stairs=True):
    """Polska "kostka": piwnica-parter, wysokie schody, balkon, płaski dach z lekkim okapem."""
    g = Geo(name)
    x, z = w / 2, d / 2
    base, fh = .85 if stairs else .3, 2.85
    top = base + fh * floors
    m = g.mass(-x, x, -z, z, 0, top + .25, "plaster")
    for f in m.all():
        f.zone(base, "plaster")
        f.band(0, base, .04, "plaster2", ext=True, u0=None) if not f is m.n else None
        f.band(base + fh - .1, .2, .03, "plaster2", ext=False)
    n = m.n
    ud = -w * .27
    dw = 1.0
    if stairs:
        n.box(-w / 2, ud - .62, 0, base, 0, .04, "plaster2", skip=("y0",))
        n.box(ud + .62, w / 2, 0, base, 0, .04, "plaster2", skip=("y0",))
        g.box(-ud - .85, -ud + .85, 0, base, -z - 1.1, -z, "concrete", skip=("y0",))
        ns = 4
        for i in range(ns):
            zz = -z - 1.1
            g.box(-ud - .75, -ud + .75, 0, base * (ns - i) / (ns + 1), zz - .27 * (i + 1), zz - .27 * i, "concrete", skip=("y0",))
        g.solid(-ud - .85, -ud + .85, -z - 2.1, -z, 1.15)
        n.door(ud, dw, 2.1, base, light=.3, canopy="concrete", reg=False)
        g.open.append([round(-ud, 3), 1.0, False, round(-z - 2.2, 3), 2.1])
        for s in (-1, 1):
            g.rail((-ud + s * .8, base, -z), (-ud + s * .8, base, -z - 1.1), .9)
    else:
        n.door(ud, dw, 2.1, .02, light=.5, canopy="concrete")
        n.plinth(base, .04, "plaster2", [(ud - .6, ud + .6)])
    n.win(w * .17, base + .9, min(2.1, w * .33), 1.4, nx=3)
    # klatka schodowa z luksferów i balkon
    v2 = base + fh
    if stairs:
        n.win(ud, base + fh + .55, .9, 1.9, "frame_white", 1, 1, glass="glass_block", sill=None)
    else:
        n.win(ud, v2 + .85, 1.1, 1.35)
    n.balcony(w * .17, v2 + .05, w * .5, 1.15, g.rng.choice(["bars", "solid"]), junk=True)
    if w > 9:        # szeroka kostka: okno kuchni, okienko przy narożniku i pionowe pasy przy klatce
        n.win(-w * .075, base + .9, .8, 1.35, nx=1)
        n.win(w * .4, base + .9, .75, 1.35, nx=1)
        for s in (-1, 1):
            n.box(ud + s * .72 - .11, ud + s * .72 + .11, base + 2.75, top + .1, 0, .04, "plaster2")
        for v in np.arange(base + 3.0, top, .42):
            for s in (-1, 1):
                n.box(ud + s * .72 - .07, ud + s * .72 + .07, v, v + .14, .04, .055, "trim", "d")
    if w > 7.5 and floors > 1:
        n.win(w * .4, v2 + .85, .75, 1.35, nx=1)
    for fl in range(floors):
        y = base + fh * fl + .9
        m.s.row(3 if w > 7 else 2, y, 1.4, 1.35, .3)
        m.e.row(2, y, 1.2, 1.35, .6)
        m.w.win(0, y, .7, 1.35, nx=1)
        m.w.win(d * .28, y, 1.2, 1.35)
    if stairs:   # okienka piwnicy
        for f in (m.e, m.w, m.s):
            for s in (-1, 1):
                f.win(s * f.w * .25, .25, .7, .4, nx=1, flush=True, sill=None)
    m.e.meter(0)
    ov = .4
    g.box(-x - ov, x + ov, top + .25, top + .45, -z - ov, z + ov, "trim")
    g.box(-x - ov + .1, x + ov - .1, top + .45, top + .5, -z - ov + .1, z + ov - .1, "bitumen", skip=("y0",))
    g.chimney(x * .3, z * .3, top + .45, top + 1.5, .9, .45)
    g.antenna(-x * .4, z * .4, top + .5, 2.2)
    m.w.pipe(-d / 2 + .2, .1, top + .25, neck=.4)
    m.e.pipe(d / 2 - .2, .1, top + .25, neck=.4)
    return g


def stodola(name, w, d, h=3.2, rise=3.4, garage=False):
    """Nowoczesna "stodoła": szczyt do ulicy, bezokapowy dach na rąbek, wielkie przeszklenie, drewno."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z, z, 0, h, "plaster")
    m.gable_ends(rise, "z")
    n = m.n
    n.slot = "wood"
    if garage:
        n.garage(w * .2, 2.6, 2.3, "metal_dark", sur="frame_dark")
        n.door(-w * .3, 1.0, 2.2, .02, fr="frame_dark", slot="metal_dark", light=.2, rev="frame_dark", canopy="metal_dark")
    else:
        n.win(w * .16, .1, w * .5, 2.5, "frame_dark", 3, 1, sill=None, rev="frame_dark", dep=.25)
        n.door(-w * .3, 1.0, 2.2, .02, fr="frame_dark", slot="metal_dark", light=.2, rev="frame_dark", canopy="metal_dark")
    n.win(0, h + .15, w * .42, 1.9, "frame_dark", 3, 1, sill=None, rev="frame_dark", dep=.25)
    m.s.win(0, .1, w * .6, 2.4, "frame_dark", 3, sill=None, rev="frame_dark")
    m.s.win(0, h + .3, 1.6, 1.4, "frame_dark", rev="frame_dark")
    for f, c in ((m.e, 2), (m.w, 3)):
        for u in f.row(c, .3 if c == 2 else 1.4, .8, 2.2 if c == 2 else .8, .6, fr="frame_dark", nx=1, sill="metal_dark", rev="frame_dark"):
            pass
        f.plinth(.25, .02, "concrete")
    g.gable(-x, x, -z, z, h, rise, axis="z", eave=.12, verge=.12, slot="seam", soffit="metal_dark", th=.2)
    g.box(x * .3, x * .3 + .7, h + rise * .3, h + rise + .7, z * .2, z * .2 + .7, "metal_dark", skip=("y0",))
    for s in (-1, 1):     # panele słoneczne na jednej połaci
        pass
    k = rise / x
    nn = V(-k, 1, 0) / math.hypot(k, 1)
    t = V(1, k, 0) / math.hypot(k, 1)
    for i in range(3 if d > 7.5 else 2):
        c = V(-x * .5, h + rise * .5 + .2, -z * .45 + i * 1.75) + nn * .1
        q = [c + V(0, 0, a * .82) + t * b * 1.0 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        g.poly(q, "glass_curtain", nn, "d", .1, [(0, 0), (4, 0), (4, 4), (0, 4)])
        for j in range(4):
            g.beam(q[j], q[(j + 1) % 4], .06, "metal_light")
    return g


def kubik(name, w, d, gar=True):
    """Nowoczesna willa z dwóch przesuniętych brył: jasny tynk + drewno, płaskie dachy, szkło."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z + .9, z, 0, 3.0, "plaster2")
    up = g.mass(-x, x * .45 if w > 10 else x * .8, -z, z - 1.2, 3.0, 6.3, "plaster", solid=False)
    g.box(-x, x * .45 if w > 10 else x * .8, 2.88, 3.0, -z, -z + .9, "wood")
    g.flat(-x, x, -z + .9, z, 3.0, .25, "plaster2", t=.2)
    for f in m.all():
        f.y1 = f.top = 3.25
    ux1 = x * .45 if w > 10 else x * .8
    g.flat(-x, ux1, -z, z - 1.2, 6.0, .3, "plaster", "metal_dark", t=.2)
    n = m.n
    if gar:
        gw = 2.7 if w < 10 else 4.8
        ug = -(x - gw / 2 - .35)
        n.garage(ug, gw, 2.35, "garage", sur="frame_dark")
        ud = ug + gw / 2 + 1.0
    else:
        ud = -x + 1.3
    n.door(ud, 1.05, 2.25, .02, fr="frame_dark", slot="door_wood", side=.4, rev="frame_dark", dep=.12)
    a = ud + 1.5
    if x - .3 - a > .8:
        n.win((a + x - .3) / 2, .35, x - .3 - a, 2.1, "frame_dark", max(1, int((x - a) / 1.2)), sill="metal_dark", rev="frame_dark")
    u = up.n
    uw = u.w
    u.win(uw * .22, 3.5, uw * .4, 2.0, "frame_dark", 3, sill="metal_dark", rev="frame_dark")
    u.win(-uw * .28, 4.4, uw * .26, 1.0, "frame_dark", 2, sill="metal_dark", rev="frame_dark")
    u.box(-uw * .02, uw * .46, 3.2, 3.42, 0, .06, "wood")
    u.box(uw * .43, uw * .46, 3.2, 5.8, 0, .06, "wood")
    for i in range(int(uw * .3 / .16)):      # lamele
        c = -uw * .44 + i * .16
        if c < -uw * .16:
            u.box(c - .03, c + .03, 3.15, 4.3, 0, .07, "wood", "d")
    for f in (up.e, up.w):
        f.row(2, 3.9, 1.1, 1.5, .5, fr="frame_dark", sill="metal_dark", rev="frame_dark")
    up.s.row(2, 3.2, 2.2, 2.4, .5, fr="frame_dark", sill=None, rev="frame_dark", nx=3)
    m.s.win(0, .1, w * .55, 2.5, "frame_dark", 4, sill=None, rev="frame_dark")
    for f in (m.e, m.w):
        f.win(0, 1.6, 2.4, .7, "frame_dark", 3, sill="metal_dark", rev="frame_dark")
    q = [(-x + .1, 3.25, z - 1.2), (-x + .1, 3.25, z - .1), (ux1 - .1, 3.25, z - .1), (ux1 - .1, 3.25, z - 1.2)]
    for i in range(3):
        g.rail(q[i], q[i + 1], .9, "glass")
    g.vent(-x * .5, z * .1, 6.0)
    g.box(-x * .2, -x * .2 + .8, 6.0, 7.1, 0, .6, "metal_dark", skip=("y0",))
    g.skylight(-x * .55, -z * .3, 6.0)
    return g


def rodzinny(name, w, d, slot="plaster", roof="tile", bay=False):
    """Duży dom piętrowy z garażem w niższym skrzydle i dachem kopertowym."""
    g = Geo(name)
    x, z = w / 2, d / 2
    gx = x - 3.5       # skrzydło garażu po stronie +X
    m = g.mass(-x, gx, -z, z, 0, 5.7, slot)
    s = g.mass(gx, x, -z + 1.1, z - .4, 0, 2.8, slot)
    s.w.off = True
    g.hip(-x, gx, -z, z, 5.7, 2.0, .45, roof)
    g.gable(gx + .1, x, -z + 1.1, z - .4, 2.8, 1.5, "x", .3, .25, roof)
    s.gable_ends(1.5)
    s.n.garage(0, 2.6, 2.25, sur="trim", glaze=True)
    s.e.win(0, 1.0, 1.0, 1.1)
    s.s.win(0, 1.0, 1.2, 1.1)
    n, W = m.n, gx + x
    ud = -W * .18
    n.door(ud, 1.05, 2.15, .17, light=.35, side=.0, sur="trim")
    g.steps(-ud + (gx - x) / 2, -z, 2.2, 1, run=1.1)
    cx = -ud + (gx - x) / 2
    for q in (-1.05, 1.05):        # ganek z kolumienkami
        g.cyl(cx + q, -z - 1.05, .17, 2.75, .11, "trim", 10)
    g.box(cx - 1.35, cx + 1.35, 2.75, 2.95, -z - 1.3, -z, "trim")
    g.box(cx - 1.3, cx + 1.3, 2.95, 3.0, -z - 1.25, -z, "bitumen", skip=("y0",))
    g.rail((cx - 1.25, 2.98, -z), (cx - 1.25, 2.98, -z - 1.2), .85, slot="white")
    g.rail((cx - 1.25, 2.98, -z - 1.2), (cx + 1.25, 2.98, -z - 1.2), .85, slot="white")
    g.rail((cx + 1.25, 2.98, -z - 1.2), (cx + 1.25, 2.98, -z), .85, slot="white")
    n.win(ud, 3.05, 1.3, 2.2, ny=[.35], sill=None)
    if bay:                          # wykusz
        bx = -W * .3 + (gx - x) / 2
        b = g.mass(bx - 1.2, bx + 1.2, -z - .7, -z + .1, 0, 5.5, slot)
        b.n.win(0, .75, 1.8, 1.6, nx=3, sur="trim")
        b.n.win(0, 3.7, 1.8, 1.5, nx=3, sur="trim")
        b.n.band(2.9, .15, .05)
        g.hip(bx - 1.2, bx + 1.2, -z - .7, -z + .8, 5.5, .8, .2, roof, gutter=False)
    else:
        for y in (.95, 3.75):
            n.win(W * .25, y, 2.0, 1.45, nx=3, sur="trim", shut="door", extra="box" if y > 2 else None)
    n.win(-W * .4, 3.75, .9, 1.45, nx=1, sur="trim")
    n.win(-W * .4, .95, .9, 1.45, nx=1, sur="trim")
    for f in (m.w, m.s):
        for y in (.95, 3.75):
            f.row(3, y, 1.2, 1.4, .4, sur="trim")
    m.e.row(2, 3.9, 1.1, 1.3, .8, sur="trim")
    for f in (m.n, m.w, m.s):
        f.band(2.95, .14, .05, ext=False)
    m.w.plinth(); m.s.plinth(); s.e.plinth()
    n.plinth(gaps=[(ud - .75, ud + .75)])
    n.pipe(-W / 2 + .15, .1, 5.5, neck=.4)
    n.pipe(W / 2 - .15, .1, 5.5, neck=.4)
    g.chimney(-x * .45, z * .3, 6.6, 8.6, .8)
    g.dish((gx + .32, 4.9, -z + 1.2), (.7, .5, -.6), wall=V(gx, 4.7, -z + 1.3))
    s.e.meter(-2.2)
    return g


def parterowy(name, w, d, slot="plaster", roof="tile", gar=True, cols=False):
    """Szeroki dom parterowy; kopertowy dach, garaż pod wspólnym dachem albo dworek z kolumnami."""
    g = Geo(name)
    x, z = w / 2, d / 2
    h = 3.0
    m = g.mass(-x, x, -z, z, 0, h, slot)
    rise = min(d * .32, 2.7)
    g.hip(-x, x, -z, z, h, rise, .5, roof)
    n = m.n
    if cols:       # dworek: ganek z czterema kolumnami i trójkątnym szczytem
        g.box(-2.3, 2.3, 0, .17, -z - 1.5, -z, "stone", skip=("y0",))
        for u in (-1.95, -.95, .95, 1.95):
            g.cyl(u, -z - 1.2, .17, 3.15, .17, "white", 14, r1=.14, cap=False)
            g.box(u - .24, u + .24, .17, .32, -z - 1.44, -z - .96, "white")
            g.box(u - .22, u + .22, 3.0, 3.15, -z - 1.42, -z - .98, "white")
            g.solid(u - .15, u + .15, -z - 1.35, -z - 1.05, 3.0)
        g.box(-2.3, 2.3, 3.15, 3.5, -z - 1.5, -z, "trim")
        g.poly([V(-2.3, 3.5, -z - 1.35), V(2.3, 3.5, -z - 1.35), V(0, 4.95, -z - 1.35)], "plaster", V(0, 0, -1))
        g.gable(-2.3, 2.3, -z - 1.35, 0, 3.5, 1.45, "z", .1, .2, roof, gutter=False)
        g.cyl(0, 4.05, -z - 1.35, -z - 1.42, .32, "trim", 16, axis="z")
        n.door(0, 1.5, 2.3, .17, "door_wood", light=.4, sur="trim")
        k = (-.38, -.23, .23, .38)
        for q in k:
            n.win(q * w, .75, 1.05, 1.75, ny=[.6], sur="trim", lint="corn")
        n.plinth(gaps=[(-1, 1)])
    else:
        ug = -(x - 1.75) if gar else 0
        if gar:
            n.garage(ug, 2.7, 2.3, glaze=True)
        ud = ug + 2.5 if gar else -w * .12
        n.door(ud, 1.05, 2.15, .02, side=.35, sur="trim")
        a = ud + 1.3
        c = 2 if x - a > 4 else 1
        n.row(c, .6 if c == 2 else .9, 1.9, 1.75, u0=a, u1=x - .2, nx=3, sur="trim", extra="box")
        if not gar:
            n.win(-x + 1.4, .9, 1.5, 1.4, sur="trim")
        n.plinth(gaps=([(ug - 1.45, ug + 1.45)] if gar else []) + [(ud - .7, ud + 1.0)])
    m.s.row(4, .9, 1.4, 1.4, .3)
    m.s.plinth()
    for f in (m.e, m.w):
        f.row(2, .9, 1.1, 1.4, .6)
        f.plinth()
    for s in (-1, 1):
        n.pipe(s * (x - .12), .1, h - .1, neck=.4)
    m.e.meter(0)
    g.chimney(x * .35, z * .35, h + rise * .3, h + rise + .5, .8)
    if not cols:
        g.antenna(-x * .3, 0, h + rise, 1.6)
    return g


def krzyzowy(name, w, d, slot="siding", roof="shingle"):
    """Amerykański dom z deski: dwa piętra, wysunięty szczyt, weranda na całą szerokość."""
    g = Geo(name)
    x, z = w / 2, d / 2
    zf = -z + 1.6
    m = g.mass(-x, x, zf, z, 0, 5.6, slot)
    rz = (z - zf) / 2
    m.gable_ends(rz * .85)
    g.gable(-x, x, zf, z, 5.6, rz * .85, "x", .35, .3, roof)
    gw = w * .24
    c = -x + gw + .4
    b = g.mass(c - gw, c + gw, zf - .5, zf + 2, 3.0, 5.9, slot, solid=False)
    b.gable_ends(gw * .95, "z")
    g.gable(c - gw, c + gw, zf - .5, zf + rz, 5.9, gw * .95, "z", .3, .3, roof, gutter=False)
    b.n.win(0, 3.75, 1.6, 1.5, nx=2, ny=2, sur="trim", shut="door")
    b.n.win(0, 6.3, .7, .8, nx=1, sur="trim", arch=1)
    # weranda
    g.box(-x, x, 0, .3, -z, zf, "wood_dark", skip=("y0",))
    g.box(-x - .15, x + .15, 2.75, 2.95, -z - .15, zf, "trim")
    q = [V(-x - .25, 2.95, -z - .25), V(x + .25, 2.95, -z - .25), V(x + .25, 3.45, zf), V(-x - .25, 3.45, zf)]
    g.poly(q, roof, V(0, 1, -.3))
    g.hulls.append(q + [V(a[0], 2.75, a[2]) for a in q])
    np_ = 5 if w > 9 else 4
    ud = -w * .08
    for i in range(np_):
        u = -x + .15 + (w - .3) * i / (np_ - 1)
        g.box(u - .08, u + .08, .3, 2.75, -z + .06, -z + .22, "trim")
        g.solid(u - .1, u + .1, -z, -z + .25, 2.7)
        if i and not (u - (w - .3) / (np_ - 1) < -ud < u):
            g.rail((u, .3, -z + .14), (u - (w - .3) / (np_ - 1), .3, -z + .14), .85, slot="white")
    g.steps(-ud, -z, 1.6, 2, rise=.15)
    n = m.n
    n.door(ud, 1.0, 2.15, .3, light=.25, sur="trim", lamp=True, reg=False)
    g.open.append([round(-ud, 3), 1.0, False, round(-z, 3), 2.15])
    for u in ([-w * .33, w * .16, w * .36] if w > 9 else [-w * .34, w * .27]):
        n.win(u, 1.0, 1.15, 1.5, ny=2, sur="trim", shut="door")
    for u in ([-.7, -w * .3] if w > 9 else [-w * .25]):
        n.win(u, 3.8, 1.05, 1.4, ny=2, sur="trim", shut="door")
    for f in (m.e, m.w):
        for y in (1.0, 3.8):
            f.row(2, y, 1.0, 1.4, .3, ny=2, sur="trim")
        f.win(0, 6.1, .8, .9, sur="trim", nx=2)
    for y in (1.0, 3.8):
        m.s.row(3, y, 1.1, 1.4, .3, ny=2, sur="trim")
    for f in m.all():
        for s in (-1, 1):
            f.box(s * f.w / 2 - .09, s * f.w / 2 + .09, 0, 5.6, 0, .04, "trim")
    # huśtawka i fotel na werandzie
    g.box(x * .5, x * .5 + 1.3, .75, .82, zf - .75, zf - .3, "wood", "d")
    g.box(x * .5, x * .5 + 1.3, .82, 1.3, zf - .34, zf - .28, "wood", "d")
    for u in (0, 1.3):
        g.beam((x * .5 + u, .8, zf - .5), (x * .5 + u, 2.75, zf - .5), .02, "metal_light")
    g.chimney(-x * .55, z - .6, 5.0, 5.6 + rz * .85 + .8, .9, .5)
    return g


def goralski(name, w, d):
    """Dom z bali: kamienna podmurówka, stromy dach z szerokim okapem, rzeźbiony balkon."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z, z, 0, 3.3, "stone")
    rise = x * 1.35
    m.gable_ends(rise, "z")
    for f in m.all():
        f.zone(.8, "log")
        f.zone(3.3, "wood")
    g.gable(-x, x, -z, z, 3.3, rise, "z", .45, .75, "shingle", soffit="wood_dark")
    n = m.n
    n.door(w * .05, 1.0, 2.15, .02, "door_wood", light=.0, sur="wood_dark", fr="frame_brown")
    for s in (-1, 1):
        n.win(s * w * .33, 1.1, 1.2, 1.25, "frame_white", 2, 2, "wood_dark", sur="wood_dark", shut="door", extra="box", rev="wood_dark")
    n.balcony(0, 3.45, w * .62, .7, "bars", "wood_dark", door=False)
    n.win(0, 3.5, 1.6, 2.1, "frame_white", 2, [.35], sill=None, sur="wood_dark", rev="wood_dark")
    n.win(0, 3.3 + rise * .68, .7, .7, nx=2, ny=2, sur="wood_dark", rev="wood_dark")
    m.s.row(2, 1.1, 1.2, 1.25, .4, ny=2, sur="wood_dark", rev="wood_dark")
    m.s.win(0, 4.0, 1.3, 1.3, ny=2, sur="wood_dark", rev="wood_dark")
    for f in (m.e, m.w):
        f.row(3, 1.1, 1.0, 1.25, .3, ny=2, sur="wood_dark", rev="wood_dark")
    for f in (m.n, m.s):
        f.box(-w / 2 - .2, w / 2 + .2, 3.2, 3.42, 0, .1, "wood_dark")
    g.chimney(x * .25, z * .3, 3.3 + rise * .5, 3.3 + rise + .7, .9, .6, "stone")
    g.box(-x + .1, -x + 1.7, 0, 1.0, z, z + .05, "wood", "d")
    return g


def blizniak(name, w, d):
    """Bliźniak: dwa lustrzane mieszkania, każde w innym guście właściciela."""
    g = Geo(name)
    x, z = w / 2, d / 2
    A = g.mass(-x, 0, -z, z, 0, 5.6, "plaster")
    B = g.mass(0, x, -z, z, 0, 5.6, "brick")
    A.e.off = B.w.off = True
    A.w.clip = [(-z, 0), (z, 0), (z, 5.6), (0, 7.9), (-z, 5.6)]
    A.w.top = 7.9
    B.e.clip, B.e.top = A.w.clip, 7.9
    g.gable(-x, 0, -z, z, 5.6, 2.3, "x", .4, .0, "tile")
    g.gable(0, x, -z, z, 5.6, 2.3, "x", .4, .0, "shingle")
    g.box(-.12, .12, 0, 5.6, -z - .06, -z, "trim")
    for m, s, sh in ((A, 1, "door"), (B, -1, None)):
        n = m.n
        W = n.w
        n.garage(s * W * .22 * -1, 2.5, 2.2, glaze=s > 0)
        n.door(s * W * .3, 1.0, 2.15, .02, light=.3, canopy="concrete" if s > 0 else "metal_dark")
        n.balcony(-s * W * .2, 2.95, 2.8, 1.0, "bars" if s > 0 else "glass", junk=s > 0)
        n.win(s * W * .3, 3.7, 1.2, 1.35, shut=sh)
        m.s.row(2, .9, 1.6, 1.4, .3)
        m.s.row(2, 3.7, 1.6, 1.4, .3)
        f = m.w if s > 0 else m.e
        f.row(2, 3.7, 1.0, 1.35, .7)
        f.win(0, .95, 1.0, 1.35)
        f.win(0, 6.1, .9, .9)
        f.plinth()
        f.meter(-2.5)
    g.chimney(0, z * .25, 7.0, 8.9, 1.3, .5)
    q = -z + .95
    g.dish((-x + .6, 5.6 + 2.3 * (z + q + .1) / z + .60, q), (-.3, .5, -.9))
    A.n.pipe(-A.n.w / 2 + .15, .1, 5.4, neck=.4)
    B.n.pipe(B.n.w / 2 - .15, .1, 5.4, neck=.4)
    return g


def mansarda(name, w, d, slot="brick"):
    """Wąska kamieniczka podmiejska: cegła, mansarda, wysokie okna."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z, z, 0, 5.8, slot)
    B = [(-x - .15, -z - .15), (x + .15, -z - .15), (x + .15, z + .15), (-x - .15, z + .15)]
    T = [(a * .82, b * .82) for a, b in B]
    for i, h in enumerate(((0, .3, -1), (1, .3, 0), (0, .3, 1), (-1, .3, 0))):
        j = (i + 1) % 4
        g.poly([V(B[i][0], 5.9, B[i][1]), V(B[j][0], 5.9, B[j][1]), V(T[j][0], 8.1, T[j][1]), V(T[i][0], 8.1, T[i][1])], "shingle", V(*h))
    g.box(T[0][0] - .1, T[1][0] + .1, 8.1, 8.25, T[0][1] - .1, T[2][1] + .1, "zinc")
    g.hulls.append([V(a, 5.8, b) for a, b in B] + [V(a, 8.25, b) for a, b in T])
    for f in m.all():
        f.band(5.65, .25, .15, ext=True)
        f.band(2.95, .15, .05, ext=False)
    n = m.n
    n.door(w * .28, 1.0, 2.2, .17, light=.4, sur="trim")
    g.steps(-w * .28, -z, 1.5, 1, run=.6)
    n.win(-w * .16, .9, 1.9, 1.7, nx=3, sur="trim", lint="corn")
    for u in (-w * .3, 0, w * .3):
        n.win(u, 3.65, .95, 1.6, nx=1, ny=2, arch=.6, sur="trim")
    for u in (-w * .24, w * .24):    # lukarny
        k = g.mass(-u - .65, -u + .65, -z - .2, -z + 1.3, 5.9, 7.4, "trim", solid=False)
        k.n.win(0, 6.15, .85, 1.1, dep=.06, sur="trim")
        g.box(-u - .78, -u + .78, 7.4, 7.52, -z - .33, -z + 1.4, "zinc")
    for f in (m.e, m.w, m.s):
        f.row(2, .9, 1.0, 1.6, .5, ny=2, lint="trim")
        f.row(2, 3.65, 1.0, 1.6, .5, ny=2, lint="trim")
        f.plinth()
    n.plinth(gaps=[(w * .28 - .75, w * .28 + .75)])
    g.chimney(-x * .5, z * .3, 7.8, 9.4, .9, .45)
    n.pipe(-w / 2 + .12, .1, 5.6, neck=.4)
    return g


S = dict(kind="sub")
HOUSES = [
    (lambda n: chata(n, 5.8, 5.4, 2.8, 2.4), dict(S, walls=PASTEL, roofs=RED + DARK)),
    (lambda n: chata(n, 5.8, 5.4, 2.8, 2.6, "siding", "shingle"), dict(S, walls=PASTEL, roofs=DARK + RED)),
    (lambda n: chata(n, 7.4, 6.6, 3.0, 3.0, porch=True), dict(S, walls=PASTEL, roofs=RED)),
    (lambda n: chata(n, 7.5, 7.6, 3.0, 3.6, "brick", dormer=True), dict(S, walls=PASTEL, roofs=DARK + RED)),
    (lambda n: chata(n, 11.0, 5.5, 3.0, 2.7, dormer=True), dict(S, walls=PASTEL, roofs=RED + DARK)),
    (lambda n: kostka(n, 5.5, 5.1, 2, False), dict(S, walls=PASTEL, roofs=RED)),
    (lambda n: kostka(n, 7.3, 6.0, 2, True), dict(S, walls=PASTEL, roofs=RED)),
    (lambda n: kostka(n, 10.6, 7.6, 2, True), dict(S, walls=PASTEL, roofs=RED)),
    (lambda n: stodola(n, 6.0, 8.4), dict(S, walls=MODERN, roofs=DARK)),
    (lambda n: stodola(n, 7.7, 8.6, 3.2, 3.9, True), dict(S, walls=MODERN, roofs=DARK)),
    (lambda n: kubik(n, 7.9, 8.6), dict(S, walls=MODERN, roofs=DARK)),
    (lambda n: kubik(n, 12.6, 8.8), dict(S, walls=MODERN, roofs=DARK)),
    (lambda n: kubik(n, 11.3, 8.6), dict(S, walls=MODERN, roofs=DARK)),
    (lambda n: rodzinny(n, 12.0, 7.4), dict(S, walls=PASTEL, roofs=RED + DARK)),
    (lambda n: rodzinny(n, 10.9, 7.2, "brick", "tile", True), dict(S, walls=PASTEL, roofs=RED + DARK)),
    (lambda n: parterowy(n, 11.8, 7.9), dict(S, walls=PASTEL, roofs=RED + DARK)),
    (lambda n: parterowy(n, 10.4, 5.2, "siding", "shingle", False), dict(S, walls=PASTEL, roofs=DARK + RED)),
    (lambda n: parterowy(n, 11.8, 7.9, "plaster", "tile", False, True), dict(S, walls=[0, 1, 2, 3], roofs=RED)),
    (lambda n: krzyzowy(n, 7.4, 8.2), dict(S, walls=PASTEL, roofs=DARK)),
    (lambda n: krzyzowy(n, 10.8, 8.4), dict(S, walls=PASTEL, roofs=DARK)),
    (lambda n: goralski(n, 7.0, 7.2), dict(S, walls=PASTEL, roofs=[4, 7])),
    (lambda n: goralski(n, 9.6, 7.4), dict(S, walls=PASTEL, roofs=[4, 7])),
    (lambda n: blizniak(n, 11.6, 7.8), dict(S, walls=PASTEL, roofs=RED)),
    (lambda n: mansarda(n, 6.0, 5.7), dict(S, walls=PASTEL, roofs=DARK)),
    (lambda n: mansarda(n, 7.8, 7.4, "plaster"), dict(S, walls=PASTEL, roofs=DARK)),
]
NAMES = ["domek_maly", "domek_deska", "domek_ganek", "domek_cegla", "domek_dlugi", "kostka_mala", "kostka", "kostka_duza",
         "stodola", "stodola_garaz", "willa_waska", "willa", "willa_srednia", "rodzinny", "rodzinny_cegla", "parterowy",
         "parterowy_deska", "dworek", "weranda", "weranda_duza", "goralski", "goralski_duzy", "blizniak", "mansarda", "mansarda_duza"]
MODELS = [(n, b, m) for n, (b, m) in zip(NAMES, HOUSES)]
