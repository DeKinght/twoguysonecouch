"""Małe budynki: altanki, szopy, portiernia, komin przy hali."""
from geo import Geo, V


def altanka(name, slot, roof, porch):
    g = Geo(name)
    m = g.mass(-1.15, 1.15, -.5 if porch else -.95, .95, 0, 2.05, slot)
    z0 = -1.1 if porch else -.95
    m.gable_ends(.7, "z")
    g.gable(-1.15, 1.15, z0, .95, 2.05, .7, "z", .18, .15, roof, th=.07, gutter=False, soffit="wood_dark")
    n = m.n
    n.door(-.45, .75, 1.85, .02, "door_wood", lamp=False, reg=False, dep=.08, fr="trim")
    n.win(.55, .95, .6, .6, dep=.08, extra="box")
    m.e.win(0, .95, .7, .6, dep=.08)
    if porch:
        for s in (-1.05, 1.05):
            g.box(s - .05, s + .05, 0, 2.05, z0 + .02, z0 + .12, "wood_dark")
        g.box(-1.15, 1.15, 0, .08, z0, -.5, "wood", skip=("y0",))
    g.vent(.5, .4, 2.35, .5, .07)
    return g


def portiernia(name):
    g = Geo(name)
    m = g.mass(-1.0, 1.0, -1.2, 1.2, 0, 2.5, "panel")
    for f in m.all():
        f.zone(.0, "plaster2")
        f.zone(.85, "plaster")
    m.n.win(0, .95, 1.7, 1.15, "frame_dark", 2)
    m.w.win(-.4, .95, 1.2, 1.15, "frame_dark", 2)
    m.e.door(.6, .8, 2.0, .02, lamp=True, reg=False, dep=.08)
    m.e.win(-.4, .95, .9, 1.15, "frame_dark", 1)
    m.s.win(0, 1.4, .8, .6, "frame_dark", 1)
    g.box(-1.25, 1.25, 2.5, 2.66, -1.6, 1.4, "metal_dark")
    g.hvac(.3, .5, 2.66, .9, .6, .6)
    m.n.sign(0, 2.68, .22, "sign_ind")
    g.antenna(-.6, .8, 2.66, 1.8)
    return g


def komin(name, h):
    g = Geo(name)
    g.stack(0, 0, 0, h, .62)
    g.solid(-.75, .75, -.75, .75, h)
    return g


A = dict(kind="shed", walls=[0, 1, 2, 3, 4, 5], roofs=[0, 1, 2, 4, 5, 7])
MODELS = [("altanka_a", lambda n: altanka(n, "siding", "shingle", False), A), ("altanka_b", lambda n: altanka(n, "wood", "shingle", True), A),
          ("altanka_c", lambda n: altanka(n, "log", "seam", False), A),
          ("portiernia", portiernia, dict(kind="gate", walls=[0, 1, 8], roofs=[4])),
          ("komin_a", lambda n: komin(n, 13), dict(kind="stack", walls=[0], roofs=[0])),
          ("komin_b", lambda n: komin(n, 9.5), dict(kind="stack", walls=[0], roofs=[0]))]
