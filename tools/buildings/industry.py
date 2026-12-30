"""Zakłady przemysłowe: hale na działki z ogrodzeniem (szer. do 8,4 / 17,5 m) i warsztaty przy ulicy."""
import math

from geo import Geo, V

METAL = [11, 12, 13, 14, 15, 0]
OLD = list(range(8))


def dock(m, u, y=1.1, h=2.9):
    """Rampa przeładunkowa: podwyższona brama, gumowe odboje, daszek."""
    f = m.n
    f.hole(u - 1.35, u + 1.35, y, y + h, .25, "black")
    f.quad(u - 1.35, u + 1.35, y, y + h, -.25, "garage")
    for a, b, c, d in ((-1.7, -1.35, y - .1, y + h + .35), (1.35, 1.7, y - .1, y + h + .35), (-1.35, 1.35, y + h, y + h + .35)):
        f.box(u + a, u + b, c, d, 0, .3, "black")
    f.box(u - 1.7, u + 1.7, y - .25, y - .1, 0, .45, "yellow")
    for s in (-1.1, 1.1):
        f.box(u + s - .15, u + s + .15, .45, .85, 0, .2, "black", "d")
    f.box(u - 1.9, u + 1.9, y + h + .36, y + h + .44, 0, .62, "metal_dark", back=True)
    f.box(u + 1.9, u + 2.15, 1.6, 2.1, 0, .12, "yellow", "d")


def hala(name, w, d, h=5.6, docks=2, office=True, saw=False, slot="corr"):
    """Hala z blachy: biuro z przodu, rampy, świetliki albo dach pilasty."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z, z, 0, h + (.4 if not saw else 0), slot)
    for f in m.all():
        f.zone(0, "concrete")
        f.zone(1.0, slot)
    n = m.n
    a = -w / 2
    if office:       # biuro w narożniku
        ow = min(5.0, w * .36)
        cx = x - ow / 2
        o = g.mass(x - ow, x, -z - .9, -z + .1, 0, 3.4, "plaster")
        o.n.door(-ow * .28, 1.0, 2.15, .02, "metal_dark", fr="frame_dark", glazed=True, canopy="metal_dark")
        o.n.win(ow * .2, 1.0, ow * .45, 1.4, "frame_dark", 3, sill="metal_dark", rev="frame_dark", extra="ac")
        o.n.band(3.2, .3, .06, "door")
        g.box(x - ow - .05, x + .05, 3.4, 3.5, -z - .95, -z, "zinc")
        n.win(-w / 2 + ow / 2, 3.9, ow * .7, 1.0, "frame_dark", 4, sill="metal_dark", rev="frame_dark")
        a += ow
    W = w / 2 - a
    k = min(docks, int(W / 3.9)) if docks else 0
    for i in range(k):
        dock(m, a + W * (i + .5) / k)
        g.open.append([round(-(a + W * (i + .5) / k), 2), 2.7, True, -z, 2.9]) if False else None
    if not k:
        gw = min(4.2, W - .8)
        n.garage(a + W * .45, gw, min(4.0, h - 1.3), glaze=True, sur="yellow")
        if W - gw > 3.2:
            n.door(a + W * .45 + gw / 2 + 1.1, 1.0, 2.15, .02, "metal_dark", fr="frame_dark")
    if k:            # nad daszkami ramp, pod samym okapem
        n.sign(a + W * .5, h - (.5 if saw else .34), min(.56, W / 8.6), "sign_ind")
    else:
        n.sign(a + W * .5, h - .85, min(.72, W / 8.6), "sign_ind")
    for f in (m.e, m.w, m.s):
        c = max(2, round(f.w / 3.4))
        f.row(c, h - 1.9, f.w / c - 1.0, .95, .3, fr="frame_dark", nx=4, sill="metal_dark", rev="frame_dark")
        f.pilasters([-f.w / 2 + f.w * i / c for i in range(1, c)], 0, h, .18, .1, "metal_dark", False)
    m.e.door(d * .2, 1.0, 2.1, .02, "metal_dark", reg=False)
    for f in (m.e, m.w):
        f.pipe(-f.w / 2 + .2, .1, h - .1)
        f.pipe(f.w / 2 - .2, .1, h - .1)
    if saw:        # dach pilasty (szedy) z przeszkleniem
        k = max(2, round(w / 3.3))
        W2 = w / k
        for i in range(k):
            x0, x1 = -x + W2 * i, -x + W2 * (i + 1)
            t = h + 1.7
            g.poly([V(x0, h, -z), V(x1, t, -z), V(x1, t, z), V(x0, h, z)], "corr_grey", V(-.3, 1, 0))
            uv = [(0, 0), (0, 1), (round(d / 1.2), 1), (round(d / 1.2), 0)]
            g.poly([V(x1, h + .25, -z), V(x1, t - .1, -z), V(x1, t - .1, z), V(x1, h + .25, z)], "glass_curtain", V(1, 0, 0), rnd=.4, uv2=uv)
            g.hulls.append([V(a, b, s * z) for s in (-1, 1) for a, b in ((x0, h), (x1, h), (x1, t))])
            g.box(x1 - .02, x1 + .05, h, h + .25, -z, z, "zinc")
            g.box(x1 - .1, x1 + .12, t - .1, t + .06, -z - .1, z + .1, "zinc")
            for s in (-1, 1):
                g.poly([V(x0, h, s * z), V(x1, h, s * z), V(x1, t, s * z)], slot, V(0, 0, s))
    else:
        r = d * .09
        m.gable_ends(0)
        for f in (m.e, m.w):
            f.clip = [(-z, 0), (z, 0), (z, h + .4), (0, h + .4 + r), (-z, h + .4)]
            f.top = h + .4 + r
        g.gable(-x, x, -z, z, h + .4, r, "x", .25, .2, "corr_grey")
        c = max(2, round(w / 4))
        for i in range(c):
            u = -x + w * (i + .5) / c
            nn = V(0, z, -r) / math.hypot(z, r)
            q = [V(u - .6, h + .4 + r * .2 + .2, -z * .8), V(u + .6, h + .4 + r * .2 + .2, -z * .8), V(u + .6, h + .4 + r * .85 + .2, -z * .15), V(u - .6, h + .4 + r * .85 + .2, -z * .15)]
            g.poly(q, "glass_block", nn, "d")
            g.vent(u + 1.4, z * .1, h + .5 + r, .4, .28)
    g.foot = [-x, x, -z - (.9 if office else 0), z]
    return g


def fabryka(name, w, d, floors=2, stack=True):
    """Stara fabryka z cegły: łukowe okna w lizenach, dach z latarnią, komin."""
    g = Geo(name)
    x, z = w / 2, d / 2
    fh = 4.0
    H = fh * floors
    m = g.mass(-x, x, -z, z, 0, H + .3, "brick")
    k = max(2, round(w / 3.0))
    n = m.n
    W = w / k
    for i in range(k):
        u = -w / 2 + W * (i + .5)
        for f in range(floors):
            if f == 0 and i == k // 2:
                n.garage(u, min(2.8, W - .7), 2.9, "door_wood", sur="stone", glaze=True)
            elif f == 0 and i == 0:
                n.door(u, 1.1, 2.2, .02, "metal_dark", light=.6, sur="stone", canopy="metal_dark")
            else:
                n.win(u, fh * f + 1.0, W * .55, 2.4, "frame_dark", 4, 5, "stone", arch=.5, rev="brick", sur=None)
    for f, c in ((m.s, k), (m.e, max(1, round(d / 3.2))), (m.w, max(1, round(d / 3.2)))):
        for q in range(floors):
            f.row(c, fh * q + 1.0, 1.6, 2.3, .2, fr="frame_dark", nx=4, ny=5, sill="stone", arch=.5, rev="brick")
    for f, c in ((n, k), (m.s, k)):
        f.pilasters([-w / 2 + W * i for i in range(1, k)] + [-w / 2 + .22, w / 2 - .22], 0, H, .44, .12, "brick", False)
    for f in m.all():
        f.band(H, .3, .18, "brick")
        f.band(H + .3, .1, .24, "stone")
        f.plinth(.5, .14, gaps=[(-w, w)] if f is n else ())
        for q in range(1, floors):
            f.band(fh * q + .1, .2, .08, "stone")
    r = d * .28
    m.gable_ends(r)
    for f in (m.e, m.w):
        f.clip = [(-z, 0), (z, 0), (z, H + .3), (0, H + .3 + r), (-z, H + .3)]
        f.top = H + .3 + r
        f.win(0, H + .5, 1.0, 1.0, "frame_dark", 3, 3, "stone", arch=1, rev="brick")
    g.gable(-x, x, -z, z, H + .4, r, "x", .3, .15, "tile")
    y = H + .4 + r
    g.box(-x * .7, x * .7, y - .3, y + .9, -.9, .9, "wood_dark")     # latarnia
    g.poly([V(-x * .7, y, -.92), V(x * .7, y, -.92), V(x * .7, y + .8, -.92), V(-x * .7, y + .8, -.92)], "glass_curtain", V(0, 0, -1), rnd=.4, uv2=[(0, 0), (8, 0), (8, 1), (0, 1)])
    g.gable(-x * .7, x * .7, -.9, .9, y + .9, .45, "x", .2, .2, "tile", th=.1, gutter=False)
    if w > 9:        # szyld na gzymsie, ponad łukami okien
        q = min(2.9, w * .3)
        n.box(-q - .06, q + .06, H - .36, H - .24 + q / 4, 0, .27, "metal_dark")
        n.quad(-q, q, H - .30, H - .30 + q / 4, .275, "sign_ind", rnd=.6)
    if stack:
        g.stack(x * .72, z * .45, H - 1, H + 11, .75)
    n.escape(w / 2 - W / 2, [fh * i + .6 for i in range(1, floors)], 2.2, .9) if floors > 1 else None
    g.foot = [-x - .2, x + .2, -z - .2, z + .2]
    return g


def warsztat(name, w, d, bays=2, tyres=True):
    """Warsztat samochodowy: bramy, kantorek, opony, wyciąg, szyld na dachu."""
    g = Geo(name)
    x, z = w / 2, d / 2
    h = 4.2
    m = g.mass(-x, x, -z, z, 0, h + .4, "plaster")
    for f in m.all():
        f.zone(0, "plaster2")
        f.zone(1.1, "plaster")
        f.band(1.1, .08, .03, "door", ext=False)
        f.band(h + .1, .32, .06, "door")
    n = m.n
    gw = min(3.0, (w - 2.6) / bays - .5)
    for i in range(bays):
        n.garage(-w / 2 + .5 + gw / 2 + i * (gw + .5), gw, 3.0, glaze=True, sur="yellow")
    u = w / 2 - 1.1
    n.door(u, 1.0, 2.15, .02, "metal_dark", fr="frame_dark", glazed=True, light=.3)
    n.sign(-.6 if w > 7 else 0, h - .82, min(.62, (w - 1.6) / 8), "sign_ind")
    m.s.row(3, 2.2, 1.2, .8, .4, fr="frame_dark")
    m.e.win(0, 1.4, 1.6, 1.1, "frame_dark", 3, extra="ac")
    m.w.win(0, 2.4, 1.6, .8, "frame_dark", 3)
    g.flat(-x, x, -z, z, h, .4, "plaster")
    g.hvac(x * .4, z * .2, h, 1.5)
    g.vent(-x * .4, 0, h, 1.0, .2)
    g.vent(-x * .1, z * .4, h, 1.3, .14)
    if tyres:
        for i in range(4):
            g.cyl(-x + .45, -z - .4, .02 + i * .22, .22 + i * .22, .34, "black", 12, "d")
        for i in range(3):
            g.cyl(-x + 1.2, -z - .4, .02 + i * .22, .22 + i * .22, .34, "black", 12, "d")
        g.solid(-x + .1, -x + 1.5, -z - .75, -z, 1.0)
    g.foot = [-x, x, -z - (.75 if tyres else 0), z]
    return g


def silosy(name, w, d):
    """Mieszalnia pasz: silosy, wieża z przenośnikiem, niska hala."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x * .15, x, -z, z, 0, 5.0, "corr")
    for f in m.all():
        f.zone(0, "concrete"); f.zone(1.1, "corr")
    n = m.n
    n.garage(-n.w * .16, min(3.6, n.w * .5), 3.5, sur="yellow")
    n.door(n.w * .34, 1.0, 2.15, .02, "metal_dark", fr="frame_dark")
    n.sign(0, 4.05, min(.6, n.w / 8.8), "sign_ind")
    m.s.row(3, 3.2, 1.3, .9, .4, fr="frame_dark")
    m.e.row(2, 3.2, 1.3, .9, .4, fr="frame_dark")
    r_ = z * .22
    for f in (m.e, m.w):
        f.clip = [(-z, 0), (z, 0), (z, 5.0), (0, 5.0 + r_), (-z, 5.0)]
        f.top = 5.0 + r_
    g.gable(-x * .15, x, -z, z, 5.0, r_, "x", .25, .2, "corr_grey")
    r = min(x * .85 / 2, d / 4) * .96
    cx = -x + r + .05
    for i, zz in enumerate((-z + r, z - r)):
        g.silo(cx, zz, .8, 9.0, r)
        g.cyl(cx, zz, 0, .8, r * .92, "concrete", 20)
        g.poly([V(cx - r, 9.0 + i, zz)] * 3, "zinc")
    t = g.mass(-x * .2, x * .25, z - 2.2, z - .2, 5.0, 12.5, "corr", solid=False)
    t.n.row(1, 10.8, 1.0, .9, fr="frame_dark")
    t.n.win(0, 7.8, .8, .9, "frame_dark")
    t.w.win(0, 10.8, .8, .9, "frame_dark")
    g.gable(-x * .2, x * .25, z - 2.2, z - .2, 12.5, .7, "x", .2, .2, "corr_grey", gutter=False)
    for zz in (-z + r, z - r):
        g.beam((-x * .1, 12.0, z - 1.2), (cx, 9.0 + r * .55, zz), .35, "yellow", "b")
    g.foot = [-x, x, -z, z]
    return g


def kotlownia(name, w, d):
    """Mała kotłownia / rozdzielnia: cegła, bramy żaluzjowe, komin z blachy, rury."""
    g = Geo(name)
    x, z = w / 2, d / 2
    m = g.mass(-x, x, -z, z, 0, 4.4, "brick")
    n = m.n
    n.garage(-w * .22, 2.4, 2.6, "metal_dark", sur="concrete", glaze=False)
    n.door(w * .12, 1.0, 2.15, .02, "metal_dark", fr="frame_dark")
    n.win(w * .34, 1.5, 1.3, 1.5, "frame_dark", 3, 3, "concrete", rev="brick", lint="concrete")
    n.box(w * .12 - .3, w * .12 + .3, 2.6, 3.1, 0, .05, "yellow", "d")
    m.s.row(2, 1.5, 1.3, 1.5, .4, fr="frame_dark", nx=3, ny=3, rev="brick")
    m.e.win(0, 1.5, 1.2, 1.5, "frame_dark", 3, 3, rev="brick")
    for f in m.all():
        f.band(3.85, .15, .08, "concrete")
        f.plinth(.4, .05, "concrete", gaps=[(-w * .22 - 1.3, -w * .22 + 1.3), (w * .12 - .6, w * .12 + .6)] if f is n else ())
    g.flat(-x, x, -z, z, 4.0, .4, "brick", "concrete")
    g.cyl(-x * .5, z * .3, 4.0, 11.5, .32, "metal_light", 12)
    g.cyl(-x * .5, z * .3, 11.5, 11.9, .42, "metal_dark", 12)
    for a in range(3):
        c = a * math.tau / 3
        g.beam((-x * .5, 9.0, z * .3), (-x * .5 + math.cos(c) * 1.6, 4.1, z * .3 + math.sin(c) * 1.4), .03, "metal_dark")
    g.cyl(x + .0, 3.2, -z * .6, z * .6, .18, "yellow", 10, axis="z", l="b")
    g.hvac(x * .45, 0, 4.0, 1.8, 1.2, 1.2)
    g.vent(0, -z * .4, 4.0, .9, .22)
    g.foot = [-x, x + .2, -z, z]
    return g


def biuro_prl(name, w, d, floors=3):
    """Zakładowy biurowiec z lat 70.: pasy okien, lastryko, neon, zegar."""
    g = Geo(name)
    x, z = w / 2, d / 2
    fh = 3.1
    H = .3 + fh * floors
    m = g.mass(-x, x, -z, z, 0, H + .5, "plaster")
    n = m.n
    k = max(3, round(w / 2.0))
    for i in range(floors):
        y = .3 + fh * i
        for f, c in ((n, k), (m.s, k)):
            f.box(-f.w / 2, f.w / 2, y + .1, y + .85, 0, .05, "plaster2", skip=("x0", "x1")) if i or f is m.s else None
            f.row(c, y + .9, f.w / c - .12, 1.6, .15, nx=2, sill=None, dep=.1, skip=[c // 2] if (i == 0 and f is n) else ())
        for f in (m.e, m.w):
            f.win(0, y + .9, 1.2, 1.6)
    c = -w / 2 + .15 + (w - .3) * (k // 2 + .5) / k
    n.door(c, 1.6, 2.3, .02, "metal_light", fr="frame_dark", glazed=True, light=.2, reg=True)
    n.box(c - 1.8, c + 1.8, 2.75, 2.95, 0, 1.4, "concrete", back=True)
    for s in (-1.6, 1.6):
        n.box(c + s - .06, c + s + .06, 0, 2.75, 1.2, 1.32, "metal_dark", skip=("y0",))
    n.quad(-min(w * .4, 3), min(w * .4, 3), H - .05, H + .7 if w > 7.5 else H + .55, .3, "sign_ind", rnd=.1)
    n.box(-min(w * .4, 3) - .05, min(w * .4, 3) + .05, H - .1, H + .75, .1, .28, "metal_dark", back=True)
    g.flat(-x, x, -z, z, H, .5, "plaster")
    g.stairhead(x * .4, z * .3, H, 2.2, 2.0, 2.2, "plaster2")
    g.hvac(-x * .4, 0, H)
    g.antenna(-x * .7, z * .5, H, 3)
    m.e.pipe(-d / 2 + .2, .1, H)
    g.foot = [-x, x, -z, z]
    return g


M = dict(kind="ind", walls=METAL, roofs=[4, 5])
B = dict(kind="ind", walls=OLD, roofs=[0, 1, 4])
MODELS = [
    ("hala_duza", lambda n: hala(n, 16.0, 9.6, 6.4, 3), M),
    ("hala_szedowa", lambda n: hala(n, 16.2, 8.8, 5.2, 2, True, True), M),
    ("hala_szedowa_cegla", lambda n: hala(n, 13.2, 9.0, 5.0, 0, True, True, "brick"), B),
    ("magazyn", lambda n: hala(n, 12.0, 8.0, 5.8, 2, False), M),
    ("magazyn_plytki", lambda n: hala(n, 15.8, 5.4, 5.0, 3, False), M),
    ("hala_mala", lambda n: hala(n, 7.7, 5.6, 4.8, 0, False), M),
    ("hala_mala_biuro", lambda n: hala(n, 8.0, 8.4, 5.2, 0, True), M),
    ("fabryka", lambda n: fabryka(n, 14.6, 8.6, 2), B),
    ("fabryka_mala", lambda n: fabryka(n, 7.6, 6.4, 2), B),
    ("fabryka_niska", lambda n: fabryka(n, 12.0, 5.6, 1), B),
    ("warsztat", lambda n: warsztat(n, 11.5, 6.4, 3), B),
    ("warsztat_maly", lambda n: warsztat(n, 7.4, 4.9, 1), B),
    ("silosy", lambda n: silosy(n, 12.4, 7.6), M),
    ("silosy_male", lambda n: silosy(n, 8.0, 6.8), M),
    ("kotlownia", lambda n: kotlownia(n, 7.4, 5.2), B),
    ("biuro_zakladowe", lambda n: biuro_prl(n, 11.4, 6.6, 3), B),
    ("biuro_zakladowe_male", lambda n: biuro_prl(n, 7.4, 5.6, 2), B),
]
