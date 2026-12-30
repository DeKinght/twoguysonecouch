"""Budynki, do których da się wejść (domy ze zleceń): te same klocki co tła (geo.py), ale z prawdziwymi otworami.

Walk zachowuje się jak Geo, więc przyjmują go też generatory z houses.py / town.py. Różnice:
  - ściany mają grubość T, okna i drzwi to dziury na wylot, szyby są przezroczyste,
  - slot "@nazwa" = osobny materiał scenes/houses/materials/zlecenia/<nazwa>.tres (UV w metrach),
  - room() robi ściany od środka, podłogę, sufit i listwy; same omijają okna i drzwi,
  - inner_door(), arch(), stairs(), slab() i solid() dokładają wnętrze razem z kolizjami,
  - scene() zapisuje GLB i scenę JobHouse (.tscn): bryła, kolizje, drzwi, lampy, strefa dostawy, układ ze slotami.
Układ współrzędnych jak w grze: front = -Z, środek działki = początek układu, metry.
"""
import contextlib
import json
import math
import os
import struct
import sys
import zlib

import numpy as np

import fittings as F
from geo import SID, Facade, Geo, V

T = .28            # grubość ścian zewnętrznych
P = .12            # grubość ścianek działowych
MAT_DIR = "res://scenes/houses/materials/zlecenia/"
DOOR_DIR = "res://assets/models/zlecenia/"
OLD_HOMES = {"babcia", "tesciowa", "rozwod", "czwarte", "winda", "stary_dwor", "dom_pogrzebowy", "fabryka_postep"}      # żeliwne kaloryfery, lampy z frędzlami
LEAF_D = {"drzwi_mieszkanie": .16, "drzwi_kamienica": .16, "drzwi_wejsciowe": .15, "drzwi_taras": .14, "drzwi_pokojowe": .14, "drzwi_lazienka": .14}   # grubość z klamkami


PROPS = {"Karton", "Inwestor", "Sztaluga"}      # zatrzymują ludzi, ale nie noszone meble - inaczej tła fotograficznego nie da się wynieść z willi


class Open:
    """Otwór w ścianie. axis = oś normalnej ściany ("x"/"z"), c = środek grubości, a0..a1 wzdłuż ściany."""

    def __init__(self, axis, c, a0, a1, y0, y1, kind, t=T):
        self.axis, self.c, self.a0, self.a1, self.y0, self.y1, self.kind, self.t = axis, c, a0, a1, y0, y1, kind, t

    @property
    def walk(self):
        return self.kind != "win"


class WalkFacade(Facade):
    split = None       # [(u, slot), ...]: od u w prawo ściana ma inny materiał

    def emit(self):
        if self.off:
            return
        h = self.w / 2
        sp = sorted(self.split or [])
        us = sorted({-h, h} | {min(max(x, -h), h) for o in self.holes for x in o[:2]} | {min(max(s[0], -h), h) for s in sp})
        vs = sorted({self.y0, self.top, self.y1} | {x for o in self.holes for x in o[2:4]} | {b[0] for b in self.bands})
        for v0, v1 in zip(vs, vs[1:]):
            if v1 - v0 < 1e-6:
                continue
            for u0, u1 in zip(us, us[1:]):
                um, vm = (u0 + u1) / 2, (v0 + v1) / 2
                if u1 - u0 < 1e-6 or any(o[0] < um < o[1] and o[2] < vm < o[3] for o in self.holes):
                    continue
                slot = self.slot
                for a, s in sp:
                    slot = s if um > a else slot
                for a, s in sorted(self.bands):
                    slot = s if vm > a else slot
                q = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
                if self.clip:
                    from geo import clip_poly
                    q = clip_poly(q, self.clip)
                if len(q) > 2:
                    self.g.poly([self.P(a, b) for a, b in q], slot, self.n)

    def reg_open(self, u0, u1, v0, v1, kind):
        p, q = self.P(u0, v0, -T / 2), self.P(u1, v1, -T / 2)
        ax = "x" if abs(self.n[0]) > .5 else "z"
        c = p[0] if ax == "x" else p[2]
        a = sorted((p[2], q[2]) if ax == "x" else (p[0], q[0]))
        o = Open(ax, float(c), a[0], a[1], v0, v1, kind)
        for q in self.g.openings:   # np. okno zachodzące na drzwi zastawia przejście
            if q.axis == ax and abs(q.c - o.c) < .05 and min(q.a1, o.a1) - max(q.a0, o.a0) > .01 and min(q.y1, o.y1) - max(q.y0, o.y0) > .01:
                print(f"UWAGA {self.g.name}: {kind} {a[0]:.2f}-{a[1]:.2f} zachodzi na {q.kind} {q.a0:.2f}-{q.a1:.2f} (ściana {ax} = {c:.2f})")
        self.g.openings.append(o)
        return o

    def through(self, u0, u1, v0, v1, dep, slot, inner="@sciana_biala", floor=True):
        """Dziura na wylot: do `dep` materiał z zewnątrz, dalej glif od środka."""
        self.holes.append((u0, u1, v0, v1))
        c = self.P((u0 + u1) / 2, (v0 + v1) / 2)
        for a, b in (((u0, v0), (u0, v1)), ((u1, v0), (u1, v1)), ((u0, v1), (u1, v1)), ((u0, v0), (u1, v0))):
            if not floor and a[1] == b[1] == v0:
                continue
            for d0, d1, s in ((0, dep, slot), (dep, T + .002, inner)):
                q = [self.P(*a, -d0), self.P(*b, -d0), self.P(*b, -d1), self.P(*a, -d1)]
                self.g.poly(q, s, c - (self.P(*a) + self.P(*b)) / 2)

    def ibox(self, u0, u1, v0, v1, d0, d1, slot, l="b"):
        """Bryła wewnątrz otworu albo na ścianie od środka - nie zajmuje miejsca drobiazgom na elewacji."""
        n = len(self.used)
        self.box(u0, u1, v0, v1, d0, d1, slot, l, back=True)
        del self.used[n:]

    def win(self, u, v, w, h, fr="frame_white", nx=2, ny=1, sill="trim", sur=None, sw=.12, lint=None, arch=False,
            shut=None, glass="glass", dep=.12, t=.07, rev=None, extra=None, flush=False, handle=True):
        if flush or glass != "glass" or arch:
            return super().win(u, v, w, h, fr, nx, ny, sill, sur, sw, lint, arch, shut, glass, dep, t, rev, extra, flush)
        u0, u1, v1 = u - w / 2, u + w / 2, v + h
        self.reg_open(u0, u1, v, v1, "win")
        self.through(u0, u1, v, v1, dep, rev or "trim")
        D = -dep - .06
        self.g.poly([self.P(a, b, D + .03) for a, b in ((u0, v), (u1, v), (u1, v1), (u0, v1))], "@szyba", self.n)
        k = lambda a, b, c, d, e=0.0: self.ibox(a, b, c, d, D - e, D + .06 + e, fr)
        k(u0, u0 + t, v, v1); k(u1 - t, u1, v, v1); k(u0 + t, u1 - t, v1 - t, v1); k(u0 + t, u1 - t, v, v + t)
        for i in range(1, nx):
            c = u0 + w * i / nx
            k(c - .045, c + .045, v + t, v1 - t, .004)
            if handle:       # klamka od środka
                self.ibox(c - .012, c + .012, v + h * .42, v + h * .42 + .13, D - .05, D - .03, "@chrom", "d")
                self.ibox(c - .010, c + .010, v + h * .42 + .10, v + h * .42 + .12, D - .05, D, "@chrom", "d")
        ys = ny if isinstance(ny, (list, tuple)) else [i / ny for i in range(1, ny)]
        for q in ys:
            c = v + h * q
            k(u0 + t, u1 - t, c - .02, c + .02)
        if sill:
            self.box(u0 - .07, u1 + .07, v - .07, v, -dep, .09, sill)
            self.ibox(u0 - .06, u1 + .06, v - .035, v + .004, -T - .16, -dep - .07, "@listwa_biala")       # parapet w środku
        if sur:
            self.box(u0 - sw, u0, v, v1, 0, .05, sur, skip=("y0",))
            self.box(u1, u1 + sw, v, v1, 0, .05, sur, skip=("y0",))
            self.box(u0 - sw, u1 + sw, v1, v1 + sw, 0, .05, sur)
        if lint:
            self.box(u0 - .12, u1 + .12, v1, v1 + .22, 0, .03, lint)
        if shut:
            self.shuts.append((u, v, w, h, sw if sur else 0, w * .42, shut))
        if extra == "box":
            self.box(u0, u1, v - .02, v + .2, .1, .32, "terracotta", "d", back=True)
            self.greens(u0 + .04, u1 - .04, v + .18, .21, .20, 1.0)
            for c in (u0 + .15, u1 - .15):
                self.g.beam(self.P(c, v - .22, .02), self.P(c, v - .02, .30), .025, "metal_dark")

    def door(self, u, w=1.0, h=2.15, v=.0, slot="door", light=0.0, side=0.0, dep=.12, fr="frame_white", glazed=False, lamp=True,
             reg=True, sur=None, canopy=None, rev=None, leaf="drzwi_wejsciowe", hinge=1, name="DrzwiWejsciowe", bell=True, mat=True):
        """Prawdziwe drzwi: otwór, ościeżnica i skrzydło (węzeł Door w scenie). side = doświetle z boku."""
        e = .05
        u0, u1, v1 = u - w / 2 - e, u + w / 2 + e + side, v + h + e + light
        self.reg_open(u0, u1, v, v1, "door")
        self.through(u0, u1, v, v1, dep, rev or "trim", floor=False)
        D0, D1 = -dep - .10, -dep
        a, b, t = u - w / 2, u + w / 2, v + h
        self.ibox(u0, a, v, v1, D0, D1, fr); self.ibox(b, b + e, v, v1, D0, D1, fr); self.ibox(u0, u1, t, t + e, D0, D1, fr)
        if side:
            self.ibox(u1 - e, u1, v, v1, D0, D1, fr)
            self.ibox(b + e, u1 - e, v, v + .3, D0, D1, fr)
            self.g.poly([self.P(p, q, -dep - .05) for p, q in ((b, v), (u1, v), (u1, t), (b, t))], "@szyba", self.n)
        if light:
            self.ibox(u0, u1, v1 - .05, v1, D0, D1, fr)
            self.g.poly([self.P(p, q, -dep - .05) for p, q in ((u0, t), (u1, t), (u1, v1), (u0, v1))], "@szyba", self.n)
        self.ibox(u0, u1, v - .03, v + .012, -T, .02, "@stal")      # próg
        self.g.add_door(name, self.P(b if hinge > 0 else a, v + .015, -dep - .05), -self.u * hinge, w, h - .02, leaf, -self.n)
        if bell:
            q = u1 if hinge < 0 else u0
            s = 1 if hinge < 0 else -1
            c = q + s * .28
            self.box(c - .04, c + .04, v + 1.13, v + 1.30, 0, .025, "metal_light", "d")
            self.box(c - .015, c + .015, v + 1.20, v + 1.23, .025, .034, "black", "d")
        if v < .4 and mat:
            self.box(a, b, v, v + .025, .12, .68, "rubber", "d", back=True)
        if sur:
            self.box(u0 - .16, u0, v, v1, 0, .07, sur)
            self.box(u1, u1 + .16, v, v1, 0, .07, sur)
            self.box(u0 - .24, u1 + .24, v1, v1 + .2, 0, .14, sur)
        if canopy:
            self.box(u0 - .25, u1 + .25, v1 + .15, v1 + .27, 0, 1.0, canopy, back=True)
        if lamp:
            self.byes.append(("lampa", u0, u1, v, bool(sur)))
        if reg and v < .8:
            self.reg(u, w, False, h)

    def garage(self, u, w=2.6, h=2.25, slot="garage", reg=True, dep=.06, sur="trim", glaze=False, name="BramaGarazu"):
        """Brama uchylna: skrzydło obraca się pod sufit."""
        self.reg_open(u - w / 2, u + w / 2, 0, h, "gate")
        self.through(u - w / 2, u + w / 2, 0, h, dep, sur, "@beton_garaz", floor=False)
        for a, b in ((u - w / 2 - .1, u - w / 2), (u + w / 2, u + w / 2 + .1)):
            self.box(a, b, 0, h + .1, 0, .03, sur, "d")
        self.box(u - w / 2, u + w / 2, h, h + .1, 0, .03, sur, "d")
        for s in (-1, 1):       # szyny pod sufitem i prowadnice
            a = u + s * (w / 2 - .03)
            self.ibox(a - .02, a + .02, 0, h, -dep - .16, -dep - .10, "@stal", "d")
            self.ibox(a - .02, a + .02, h + .06, h + .10, -dep - 2.3, -dep - .10, "@stal", "d")
            self.g.beam(self.P(a, h + .1, -dep - 2.2), self.P(a, h + .42, -dep - 2.2), .02, "@stal")
        self.box(u - .10, u + .10, h + .16, h + .28, 0, .10, "lamp", "d")
        self.box(u - .13, u + .13, h + .28, h + .31, 0, .15, "metal_dark", "d")
        self.g.gates.append((name, self.P(u, h - .01, -dep - .04), self.u, self.n, w - .06, h - .02))
        if reg:
            self.reg(u, w, True, h)


class Walk(Geo):
    def __init__(self, name):
        super().__init__(name)
        self.mat = {}          # materiał -> [wierzchołki (pozycja, normalna, uv)]
        self.openings = []
        self.boxes = []        # kolizje: (nazwa, x0, x1, y0, y1, z0, z1)
        self.ramps = []        # (nazwa, środek, rozmiar, pochylenie, obrót y)
        self.doors, self.gates, self.lamps, self.props, self.slots = [], [], [], [], []
        self.zones = []
        self.shells = []       # bryły zewnętrzne do kolizji
        self.uvrot = False
        self.mission = {}      # pola JobHouse z grupy Zlecenie
        self.rooms = []        # (narys, podłoga, sufit) - dla wystroju (dressing.py)
        self.open_sides = []
        self.toys = []         # rzeczy na E (scripts/houses/house_toy.gd)
        self.parts = []        # ruchome części: (nazwa, siatka jak self.mat) - fittings.drawer / leaf
        self.spots = []        # (nazwa części, punkt) - gdzie w środku leży znalezisko
        self.plain = set()     # nazwy rekwizytów, które nie rzucają cienia (rek(..., shadow=False))
        self.switches = []     # włączniki światła: (oś, c, strona, a, y)

    @contextlib.contextmanager
    def part(self, name):
        """Wszystko z bloku trafia do osobnej siatki o tej nazwie (szuflada, drzwiczki)."""
        old, tri = self.mat, self.tri
        self.mat, self.tri = {}, {k: [] for k in tri}
        yield
        assert not any(self.tri.values()), f"{self.name}: {name} bez materiału"
        self.parts.append((name, self.mat))
        self.mat, self.tri = old, tri

    # --- siatka ---
    def poly(self, pts, slot, hint=None, l="b", rnd=0.0, uv2=None, normals=None):
        if slot[0] != "@":
            return super().poly(pts, slot, hint, l, rnd, uv2, normals)
        p = [np.asarray(q, float) for q in pts]
        n = np.zeros(3)
        for i in range(len(p)):
            n += np.cross(p[i] - p[0], p[(i + 1) % len(p)] - p[0])
        ln = np.linalg.norm(n)
        if ln < 1e-9:
            return
        n /= ln
        if hint is not None and np.dot(n, hint) < 0:
            p, n = p[::-1], -n
            normals = normals[::-1] if normals else None
            uv2 = uv2[::-1] if uv2 else None
        if uv2 is None:
            if abs(n[1]) > .7:
                uv2 = [(q[2], q[0]) if self.uvrot else (q[0], q[2]) for q in p]
            else:
                a = np.cross(V(0, 1, 0), n)
                a /= np.linalg.norm(a)
                uv2 = [(float(np.dot(q, a)), -q[1]) for q in p]
        vs = [tuple(q) + tuple(normals[i] if normals else n) + tuple(uv2[i]) for i, q in enumerate(p)]
        dst = self.mat.setdefault(slot[1:], [])
        for i in range(1, len(p) - 1):
            dst += [vs[0], vs[i], vs[i + 1]]

    def grain(self, start, c, slot, l):
        if slot[0] != "@":
            super().grain(start, c, slot, l)

    def mass(self, x0, x1, z0, z1, y0, y1, slot, solid=True, core=.35):
        import geo
        old, geo.Facade = geo.Facade, WalkFacade
        tri = len(self.tri["b"])
        m = geo.Mass(self, x0, x1, z0, z1, y0, y1, slot, core)
        geo.Facade = old
        del self.tri["b"][tri:]        # bez ciemnego rdzenia
        self.faces += m.f.values()
        self.masses.append((x0, x1, y0, y1, z0, z1))
        if solid:
            self.shells.append(m)
        return m

    def hip(self, x0, x1, z0, z1, y, rise, eave=.45, slot="tile", soffit="trim", gutter=True, flat=0.0):
        super().hip(x0, x1, z0, z1, y, rise, eave, slot, soffit, gutter, flat)
        w, d = x1 - x0 + 2 * eave, z1 - z0 + 2 * eave
        if not flat and abs(w - d) > .1:       # kalenica na szczycie
            r, cx, cz = min(w, d) / 2, (x0 + x1) / 2, (z0 + z1) / 2
            q = V(w / 2 - r, 0, 0) if w > d else V(0, 0, d / 2 - r)
            self.ridge(V(cx, y + rise, cz) - q, V(cx, y + rise, cz) + q, slot)

    def box(self, *a, **k):
        n = len(self.lids)
        super().box(*a, **k)
        del self.lids[n:]              # w środku to meble i listwy; ich kolizje robi solid()

    def roof(self):
        for x0, x1, z0, z1, y, _, _ in self.decks:      # pod płaskim dachem jest strop niżej, a nad nim było pusto
            self.lid(x0, x1, y - .12, y, z0, z1)
        return super().roof()

    def gable_solid(self, P, A0, A1, mid, half, eave, y, rise, th, k):
        """Pod dachem są pokoje: bryła kończy się na poziomie ścian, a okapy to osobne kliny za ścianami."""
        o, ye, e = half + eave, y - k * eave, half + min(eave, th / k)
        self.hulls.append([P(a, h, mid + b) for a in (A0, A1) for h, b in ((y + rise + th, 0), (y + rise + th - k * e, e), (y, e), (y, -e), (y + rise + th - k * e, -e))])
        for s in (-1, 1):
            self.hulls.append([P(a, h, mid + s * b) for a in (A0, A1) for h, b in ((y + th, half), (y, half), (ye, o), (ye + th, o))])

    def solid(self, x0, x1, z0, z1, h, y0=0.0, name="Bryla"):
        self.boxes.append((name, x0, x1, y0, h, z0, z1))

    # --- wnętrze ---
    def holes_on(self, axis, c, a0, a1, y0, y1, reach=.36):
        out = []
        for o in self.openings:
            if o.axis == axis and abs(o.c - c) < reach and o.a1 > a0 + .01 and o.a0 < a1 - .01 and o.y1 > y0 + .01 and o.y0 < y1 - .01:
                out.append(o)
        return out

    def plane(self, axis, c, a0, a1, y0, y1, side, bands, holes):
        """Ściana od środka z dziurami. side = znak normalnej, bands = [(y, slot)]."""
        us = sorted({a0, a1} | {min(max(x, a0), a1) for o in holes for x in (o.a0, o.a1)})
        vs = sorted({y0, y1} | {min(max(x, y0), y1) for o in holes for x in (o.y0, o.y1)} | {b[0] for b in bands if y0 < b[0] < y1})
        n = V(side, 0, 0) if axis == "x" else V(0, 0, side)
        q = (lambda a, y: V(c, y, a)) if axis == "x" else (lambda a, y: V(a, y, c))
        for v0, v1 in zip(vs, vs[1:]):
            slot = None
            for b in bands:
                slot = b[1] if (v0 + v1) / 2 > b[0] else slot
            run = None
            for u0, u1 in list(zip(us, us[1:])) + [(None, None)]:
                ok = u0 is not None and not any(o.a0 < (u0 + u1) / 2 < o.a1 and o.y0 < (v0 + v1) / 2 < o.y1 for o in holes)
                if ok:
                    run = [run[0], u1] if run else [u0, u1]
                elif run:
                    self.poly([q(run[0], v0), q(run[1], v0), q(run[1], v1), q(run[0], v1)], slot, n)
                    run = None

    def room(self, pts, y0, y1, wall, floor, ceil="@sufit", skirt="@listwa_biala", walls=None, holes=(), rot=False, lower=None, solid=True, crown=None):
        """Pokój o prostokątnym narysie `pts` (kolejne rogi). walls = {nr ściany: slot albo None (bez ściany)},
        holes = prostokąty (x0, x1, z0, z1, "f"/"c") wycięte z podłogi / sufitu, lower = (wysokość, slot) płytek od dołu."""
        area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
        P_ = pts if area > 0 else pts[::-1]
        self.rooms.append(([tuple(p) for p in pts], y0, y1))
        walls = walls or {}
        self.open_sides.append({i for i, q in walls.items() if q is None})       # bok bez ściany: nic na nim nie wisi
        for i in range(len(P_)):
            a, b = P_[i], P_[(i + 1) % len(P_)]
            w = walls.get(i, wall)
            if w is None:
                continue
            ax = "x" if abs(a[0] - b[0]) < 1e-6 else "z"
            c = a[0] if ax == "x" else a[1]
            u0, u1 = sorted((a[1], b[1]) if ax == "x" else (a[0], b[0]))
            d = (b[0] - a[0], b[1] - a[1])
            side = (-1 if d[1] > 0 else 1) if ax == "x" else (1 if d[0] > 0 else -1)   # do środka pokoju
            hs = self.holes_on(ax, c, u0, u1, y0, y1)
            bands = [(y0 - 1, lower[1]), (y0 + lower[0], w)] if lower else [(y0 - 1, w)]
            self.plane(ax, c, u0, u1, y0, y1, side, bands, hs)
            if lower:
                self.strip(ax, c, u0, u1, y0 + lower[0], y0 + lower[0] + .03, side, .012, "@listwa_biala", hs)
            if skirt and not lower:
                self.strip(ax, c, u0, u1, y0, y0 + .10, side, .016, skirt, [o for o in hs if o.y0 < y0 + .06], .07)
            if crown:
                self.strip(ax, c, u0, u1, y1 - .09, y1, side, .05, crown, [])
            if solid:
                self.wall_col(ax, c - side * .03, u0, u1, y0, y1, .06, hs)
        self.uvrot = rot
        for x0, x1, z0, z1 in rects(P_, [h for h in holes if "f" in h[4]]):
            if floor:
                self.poly([V(x0, y0, z0), V(x1, y0, z0), V(x1, y0, z1), V(x0, y0, z1)], floor, V(0, 1, 0))
        self.uvrot = False
        for x0, x1, z0, z1 in rects(P_, [h for h in holes if "c" in h[4]]):
            if ceil:
                self.poly([V(x0, y1, z0), V(x1, y1, z0), V(x1, y1, z1), V(x0, y1, z1)], ceil, V(0, -1, 0))

    def strip(self, ax, c, u0, u1, y0, y1, side, d, slot, holes, pad=0.0):
        cut = sorted((o.a0 - pad, o.a1 + pad) for o in holes if o.y0 < y1 and o.y1 > y0)
        a = u0
        for s, e in cut + [(u1, u1)]:
            if s - a > .02:
                p, q = sorted((c, c + side * d))
                if ax == "x":
                    self.box(p, q, y0, y1, a, s, slot)
                else:
                    self.box(a, s, y0, y1, p, q, slot)
            a = max(a, e)

    def wall_col(self, ax, c, a0, a1, y0, y1, t, holes, name="Sciana"):
        """Kolizja ściany; dziury tylko tam, gdzie się przechodzi (szyby zatrzymują)."""
        def put(p, q, v0, v1):
            if q - p > .01 and v1 - v0 > .01:
                self.boxes.append((name, c - t / 2, c + t / 2, v0, v1, p, q) if ax == "x" else (name, p, q, v0, v1, c - t / 2, c + t / 2))
        hs = [o for o in holes if o.walk]
        us = sorted({a0, a1} | {min(max(x, a0), a1) for o in hs for x in (o.a0, o.a1)})
        cols = []           # [od, do, przerwy w pionie] - otwory mogą być jeden nad drugim (drzwi i balkon)
        for p, q in zip(us, us[1:]):
            gaps = sorted((o.y0, o.y1) for o in hs if o.a0 < (p + q) / 2 < o.a1)
            if cols and cols[-1][2] == gaps:
                cols[-1][1] = q
            else:
                cols.append([p, q, gaps])
        for p, q, gaps in cols:
            v = y0
            for b, e in gaps:
                put(p, q, v, min(b, y1))
                v = max(v, e)
            put(p, q, v, y1)

    def shell_cols(self):
        for m in self.shells:
            for k, ax, c, a0, a1 in (("n", "z", m.z0 + T / 2, m.x0, m.x1), ("s", "z", m.z1 - T / 2, m.x0, m.x1),
                                     ("w", "x", m.x0 + T / 2, m.z0, m.z1), ("e", "x", m.x1 - T / 2, m.z0, m.z1)):
                if not m.f[k].off:
                    self.wall_col(ax, c, a0, a1, m.y0, m.y1, T, self.holes_on(ax, c, a0, a1, m.y0, m.y1, .1), "Mur")

    def slab(self, x0, x1, y0, y1, z0, z1, hole=None, name="Strop"):
        pts = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
        for r in rects(pts, [hole + ("f",)] if hole else []):
            self.boxes.append((name, r[0], r[1], y0, y1, r[2], r[3]))

    def casing(self, ax, c, t, a0, a1, y0, y1, slot, w=.07, d=.014):
        """Opaska wokół przejścia z obu stron i okładzina w grubości ściany."""
        B = (lambda p, q, v0, v1, e, f: self.box(e, f, v0, v1, p, q, slot)) if ax == "x" else (lambda p, q, v0, v1, e, f: self.box(p, q, v0, v1, e, f, slot))
        lo, hi = c - t / 2 - d, c + t / 2 + d
        B(a0 - .001, a0 + .022, y0, y1, lo, hi); B(a1 - .022, a1 + .001, y0, y1, lo, hi); B(a0, a1, y1 - .022, y1 + .001, lo, hi)
        for e, f in ((lo, c - t / 2), (c + t / 2, hi)):
            B(a0 - w, a0, y0, y1 + w, e, f); B(a1, a1 + w, y0, y1 + w, e, f); B(a0, a1, y1, y1 + w, e, f)
            o, q = (e - .011, e) if e < c else (f, f + .011)          # wypukły brzeg opaski i kostki u dołu
            B(a0 - w, a0 - w + .020, y0 + .14, y1 + w, o, q); B(a1 + w - .020, a1 + w, y0 + .14, y1 + w, o, q); B(a0 - w, a1 + w, y1 + w - .020, y1 + w, o, q)
            B(a0 - w, a0 + .001, y0, y0 + .14, o, q); B(a1 - .001, a1 + w, y0, y0 + .14, o, q)

    def inner_door(self, name, ax, c, a, y, w=.9, h=2.05, t=P, leaf="drzwi_pokojowe", hinge=1, swing=1, slot="@stolarka_biala"):
        """Drzwi w ściance: a = środek, hinge = po której stronie zawias (+1 = dalej na osi), swing = w którą stronę ściany się otwierają."""
        a0, a1 = a - w / 2 - .03, a + w / 2 + .03
        self.openings.append(Open(ax, c, a0, a1, y, y + h + .03, "door", t))
        self.casing(ax, c, t, a0, a1, y, y + h + .03, slot)
        q0, q1 = sorted((c - swing * .024, c - swing * .038))         # przylga: listwa, do której dobija skrzydło, zasłania szparę
        for p0, p1, v0, v1 in ((a0 + .020, a0 + .046, y, y + h + .01), (a1 - .046, a1 - .020, y, y + h + .01), (a0 + .020, a1 - .020, y + h - .016, y + h + .01)):
            self.box(*((q0, q1, v0, v1, p0, p1) if ax == "x" else (p0, p1, v0, v1, q0, q1)), slot)
        if leaf:
            p = a + hinge * w / 2
            at = V(c, y + .008, p) if ax == "x" else V(p, y + .008, c)
            d = V(0, 0, -hinge) if ax == "x" else V(-hinge, 0, 0)
            n = V(swing, 0, 0) if ax == "x" else V(0, 0, swing)
            self.add_door(name, at, d, w - .006, h - .012, leaf, n)

    def arch(self, ax, c, a0, a1, y0, y1, t=P, slot="@stolarka_biala"):
        self.openings.append(Open(ax, c, a0, a1, y0, y1, "arch", t))
        if slot:
            self.casing(ax, c, t, a0, a1, y0, y1, slot, .09, .018)

    def add_door(self, name, hinge, along, w, h, leaf, into):
        """along = kierunek od zawiasu wzdłuż skrzydła, into = strona, na którą się otwiera."""
        yaw = math.atan2(along[0], along[2])
        turn = float(np.cross(along, into)[1])       # dodatni obrót wokół Y: along -> into
        self.doors.append((name, hinge, yaw, 1 if turn > 0 else -1, w, h, leaf))

    def stairs(self, x0, x1, z0, z1, y0, y1, n, tread="@drewno_ciemne", riser="@listwa_biala", side="@sciana_krem", open_side="w", rail=True, closed=True):
        """Bieg schodów w stronę +Z od (z0, y0) do (z1, y1), n stopni; open_side = strona z balustradą."""
        r, d = (y1 - y0) / n, (z1 - z0) / n
        xo, xw = (x0, x1) if open_side == "w" else (x1, x0)
        s = 1 if open_side == "w" else -1
        for i in range(n):
            za, top = z0 + i * d, y0 + (i + 1) * r
            self.uvrot = True
            self.soft_hexa([[[V(a, b, e) for e in (za - .03, za + d)] for b in (top - .035, top)] for a in (x0 - (.03 if s > 0 else 0), x1 + (.03 if s < 0 else 0))], tread, b=.010)
            self.uvrot = False
            self.poly([V(x0, top - r, za), V(x1, top - r, za), V(x1, top - .035, za), V(x0, top - .035, za)], riser, V(0, 0, -1))
            if closed:       # ścianka pod biegiem
                self.poly([V(xo, y0, za), V(xo, y0, za + d), V(xo, top - .035, za + d), V(xo, top - .035, za)], side, V(-s, 0, 0))
        if closed:           # tył zabudowy pod schodami
            self.poly([V(x0, y0, z1), V(x1, y0, z1), V(x1, y1 - .25, z1), V(x0, y1 - .25, z1)], side, V(0, 0, 1))
        k = (y1 - y0) / (z1 - z0)     # policzek na skos
        for o, sl in ((xo - s * .02, riser), (xw - s * .0, riser)):
            a = [V(o, y0, z0 - .03), V(o, y0 + r * .4, z0 - .03), V(o, y1 + r * .4 - r, z1), V(o, y1 - r - .16, z1)]
        L = math.hypot(z1 - z0, y1 - y0)
        ang = math.atan2(y1 - y0, z1 - z0)
        a, b = V((x0 + x1) / 2, y0, z0 - d / 2), V((x0 + x1) / 2, y1, z1 - d / 2)
        ln = float(np.linalg.norm(b - a))
        c = (a + b) / 2 - V(0, math.cos(ang), -math.sin(ang)) * .15
        self.ramps.append(("Schody", c, (x1 - x0, .3, ln), ang, 0.0))
        self.boxes.append(("SchodyGora", x0, x1, y1 - .2, y1, z1 - d / 2, z1 + .02))
        if closed:
            m = 10           # klocki sięgają w głąb pochylni: w ściance nie zostaje szpara, w którą wpadłaby rzucona rzecz
            for i in range(m):
                za = z0 + (z1 - z0) * i / m
                h = k * (za - z0 + d / 2) - .04
                if h > .04:
                    self.boxes.append(("PodSchodami", x0, x1, y0, y0 + h, za, z0 + (z1 - z0) * (i + 1) / m))
        if rail:
            x = xo + s * .05
            hand = lambda z: y0 + r + k * (z - z0) + .88
            F.sweep(self, [V(x, hand(z0 + .02), z0 + .02), V(x, hand(z1 - .02), z1 - .02)], .026, tread, 10)
            for i in range(n):
                for q in ((.25, .75)):
                    z = z0 + (i + q) * d
                    self.baluster(x, z, y0 + (i + 1) * r, hand(z), riser)
            self.newel(x, z0 + .04, y0, y0 + r + .95, tread)
        return k

    def baluster(self, x, z, y0, y1, slot, r=.013):
        h = y1 - y0
        F.lathe(self, (x, y0, z), (0, 1, 0), [(r, 0), (r, h * .30), (r * 1.6, h * .36), (r * 1.1, h * .42), (r * 1.35, h * .5), (r * .9, h * .62), (r, h)], slot, 7)

    def newel(self, x, z, y0, y1, slot):
        self.box(x - .045, x + .045, y0, y1, z - .045, z + .045, slot)
        self.box(x - .06, x + .06, y1, y1 + .03, z - .06, z + .06, slot)
        F.lathe(self, (x, y1 + .03, z), (0, 1, 0), [(.025, 0), (.045, .03), (.045, .06), (.02, .09), (0, .095)], slot, 12)

    def banister(self, pts, y, h=.95, tread="@drewno_ciemne", white="@listwa_biala", ends=(True, True)):
        """Balustrada na piętrze po punktach (x, z), z kolizją."""
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            a3, b3 = V(a[0], y + h, a[1]), V(b[0], y + h, b[1])
            F.sweep(self, [a3, b3], .026, tread, 10)
            L = float(np.linalg.norm(b3 - a3))
            n = max(2, int(L / .14))
            for j in range(1, n):
                q = a3 + (b3 - a3) * j / n
                self.baluster(q[0], q[2], y, y + h, white)
            x0, x1 = sorted((a[0], b[0])); z0, z1 = sorted((a[1], b[1]))
            self.boxes.append(("Balustrada", x0 - .03, x1 + .03, y, y + h, z0 - .03, z1 + .03))
        for i, p in enumerate(pts):
            if (i > 0 or ends[0]) and (i < len(pts) - 1 or ends[1]):
                self.newel(p[0], p[1], y, y + h + .04, tread)

    # --- wyposażenie stałe ---
    def light(self, name, x, y, z, energy=1.6, rng=6.0, color=(1, .86, .68), style="klosz"):
        """Lampa pod sufitem na wysokości y (z OmniLight3D w scenie)."""
        up = (0, 1, 0)
        if style == "klosz":          # plafon
            F.lathe(self, (x, y - .10, z), up, [(0, 0), (.10, .008), (.155, .04), (.165, .075)], "@klosz", 20)
            F.lathe(self, (x, y - .03, z), up, [(.165, 0), (.178, .005), (.178, .028), (.165, .03)], "@chrom", 20)
            d = .28
        elif style == "wisz":         # abażur na kablu
            F.sweep(self, [V(x, y, z), V(x, y - .55, z)], .006, "@czarny", 5)
            F.lathe(self, (x, y - .04, z), up, [(0, 0), (.044, 0), (.05, .006), (.05, .04)], "@chrom", 12)
            F.lathe(self, (x, y - .82, z), up, [(.21, 0), (.215, .01), (.10, .25), (.03, .27)], "@abazur", 28)
            if self.name in OLD_HOMES:       # lamówka, frędzle i rozeta
                for r_, v0 in ((.216, .0), (.104, .245)):
                    F.lathe(self, (x, y - .82 + v0, z), up, [(r_ - .002, -.006), (r_ + .004, 0), (r_ + .001, .012)], "@fredzle", 28)
                for i in range(44):
                    t = math.tau * i / 44; F.sweep(self, [V(x + .213 * math.cos(t), y - .822, z + .213 * math.sin(t)), V(x + .214 * math.cos(t), y - .858, z + .214 * math.sin(t))], .0042, "@fredzle", 4)
                F.lathe(self, (x, y - .034, z), up, [(0, 0), (.05, 0), (.08, .004), (.115, .020), (.13, .010), (.165, .014), (.17, .034)], "@gips", 32)
            F.lathe(self, (x, y - .80, z), up, [(0, -.0), (.04, .02), (.05, .06), (.025, .12)], "@klosz", 12)
            d = .95
        elif style == "zarowka":      # goła żarówka na kablu
            F.sweep(self, [V(x, y, z), V(x + .01, y - .2, z), V(x, y - .42, z)], .006, "@czarny", 5)
            F.lathe(self, (x, y - .47, z), up, [(.018, 0), (.018, .06)], "@czarny", 10)
            F.lathe(self, (x, y - .56, z), up, [(0, 0), (.025, .012), (.033, .04), (.018, .09)], "@klosz", 12)
            d = .62
        else:                         # świetlówka
            self.box(x - .62, x + .62, y - .07, y, z - .06, z + .06, "@grzejnik")
            F.lathe(self, (x - .58, y - .09, z), (1, 0, 0), [(.018, 0), (.018, 1.16)], "@klosz", 8)
            d = .3
        self.lamps.append((name, x, y - d, z, energy, rng, color))

    def radiator(self, ax, c, side, a, y, w=1.0, h=.55):
        """Grzejnik panelowy pod oknem: przy ścianie ax/c od strony side."""
        f = Facade(self, V(c, 0, a) if ax == "x" else V(a, 0, c), V(side, 0, 0) if ax == "x" else V(0, 0, side), w, 0, 1, "@grzejnik")
        v = y + .13
        if self.name in OLD_HOMES:       # żeliwne żeberka
            n = max(4, round(w / .062))
            for i in range(n):
                u = -w / 2 + w * (i + .5) / n
                for d in (.052, .104):
                    F.lathe(self, f.P(u, v + .012, d), (0, 1, 0), [(0, 0), (.020, .006), (.026, .035), (.0165, .075), (.0165, h - .10), (.026, h - .060), (.020, h - .030), (0, h - .024)], "@grzejnik", 7)
                f.box(u - .009, u + .009, v + .05, v + h - .07, .055, .100, "@grzejnik")
            for q in (v + .045, v + h - .072):
                F.lathe(self, f.P(-w / 2 + .01, q, .078), f.u, [(0, 0), (.022, .002), (.022, w - .022), (0, w - .02)], "@grzejnik", 9)
            for s_ in (-1, 1):
                F.rb(f, s_ * (w / 2 - .05) - .018, s_ * (w / 2 - .05) + .018, y, v + .03, .045, .11, "@grzejnik", .008)
        else:
            F.rb(f, -w / 2, w / 2, v, v + h, .045, .092, "@grzejnik", .01, True)
            n = int(w / .046)
            for i in range(n):
                u = -w / 2 + .035 + (w - .07) * i / (n - 1)
                F.rb(f, u - .0145, u + .0145, v + .035, v + h - .035, .088, .106, "@grzejnik", .008)
            F.rb(f, -w / 2 - .002, w / 2 + .002, v + h - .012, v + h + .012, .040, .108, "@grzejnik", .006, True)
        for u in (-w / 2 + .15, w / 2 - .15):
            f.box(u - .02, u + .02, v + .1, v + h - .1, 0, .05, "@stal")
        F.lathe(self, f.P(w / 2 + .0, v + h - .06, .075), f.u, [(.014, 0), (.014, .03), (.024, .035), (.026, .09), (.018, .10), (0, .10)], "@listwa_biala", 12)
        for q, z in ((v + .05, .06), (v + .05, .09)):
            F.sweep(self, [f.P(w / 2 - .03 - z, v + .01, .075), f.P(w / 2 - .03 - z, y, .075)], .009, "@grzejnik", 6)
        p = [f.P(-w / 2, v, 0), f.P(w / 2, v + h, .11)]
        lo, hi = np.minimum(*p), np.maximum(*p)
        self.boxes.append(("Grzejnik", lo[0], hi[0], y, hi[1], lo[2], hi[2]))

    def on_wall(self, ax, c, side, a):
        """Elewacja pomocnicza na ścianie wewnętrznej (u = 0 w punkcie a)."""
        return Facade(self, V(c, 0, a) if ax == "x" else V(a, 0, c), V(side, 0, 0) if ax == "x" else V(0, 0, side), 1, 0, 1, "@listwa_biala")

    def switch(self, ax, c, side, a, y, n=1):
        self.switches.append((ax, c, side, a, y))
        f = self.on_wall(ax, c, side, a)
        F.rb(f, -.04 * n, .04 * n, y + 1.06, y + 1.14, 0, .010, "@listwa_biala", .004)
        for i in range(n):
            u = -.04 * n + .08 * (i + .5)
            f.box(u - .024, u + .024, y + 1.075, y + 1.125, .010, .015, "@listwa_biala")

    def socket(self, ax, c, side, a, y, n=2):
        f = self.on_wall(ax, c, side, a)
        F.rb(f, -.04 * n, .04 * n, y + .26, y + .34, 0, .010, "@listwa_biala", .004)
        for i in range(n):
            u = -.04 * n + .08 * (i + .5)
            F.lathe(self, f.P(u, y + .30, .010), f.n, [(.028, 0), (.028, .003), (.021, .003), (.021, -.004), (0, -.004)], "@listwa_biala", 14)
            for s in (-.009, .009):
                f.box(u + s - .0025, u + s + .0025, y + .2975, y + .3025, .006, .0075, "@czarny")

    def ghost(self, ax, c, side, a, y, w, h, hook=True):
        """Jaśniejszy ślad po zdjętym obrazie i gwóźdź."""
        f = self.on_wall(ax, c, side, a)
        f.quad(-w / 2, w / 2, y, y + h, .003, "@slad_po_obrazie")
        if hook:
            F.lathe(self, f.P(0, y + h - .05, 0), f.n, [(.004, 0), (.004, .02), (.007, .022), (0, .024)], "@stal", 7)

    def decal(self, ax, c, side, a, y, w, h, cell, tilt=0.0, d=.006, atlas="naklejki"):
        """Obrazek z atlasu 4 x 4 (tools/textures/decals.py) na ścianie."""
        f = self.on_wall(ax, c, side, a)
        self.decal_on(f, 0, y, w, h, cell, tilt, d, atlas)

    def decal_on(self, f, u, y, w, h, cell, tilt=0.0, d=.006, atlas="naklejki"):
        cx, cy = cell % 4, cell // 4
        uv = [(cx / 4, (cy + 1) / 4), ((cx + 1) / 4, (cy + 1) / 4), ((cx + 1) / 4, cy / 4), (cx / 4, cy / 4)]
        s, k = math.sin(tilt), math.cos(tilt)
        q = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
        self.poly([f.P(u + a * k - b * s, y + h / 2 + a * s + b * k, d) for a, b in q], "@" + atlas, f.n, uv2=uv)

    def prop(self, name, scene, x, y, z, yaw=0.0, scale=1.0, collide=True):
        """Nieruchomy model stojący na wysokości y (modele z nowe_assety mają środek w połowie wysokości)."""
        y -= glb_bottom(scene) * scale
        self.props.append((name, scene, x, y, z, yaw, scale, collide))

    def slot(self, name, kind, x, y, z, yaw=0.0, support=None, only=()):
        """Miejsce na mebel (ItemSlot): yaw w stopniach, 0 = przodem do +Z (tył domu)."""
        self.slots.append((name, kind, x, y, z, yaw, support, only))

    def toy(self, kind, x, y, z, yaw=0.0, size=(.3, .3, .3), model=None, lamps=(), say=None):
        """Rzecz do zabawy na E: środek pola do celowania w (x, y, z), przód = +Z po obrocie yaw [stopnie]."""
        self.toys.append((kind, x, y, z, yaw, size, model, lamps, say))

    # --- zapis ---
    def write(self, path):
        if self.rooms:
            import dressing
            dressing.apply(self)
        bin_, views, accs, meshes, nodes, mats = b"", [], [], [], [], []

        def acc(arr, ctype, typ, target, mm=False):
            nonlocal bin_
            raw = arr.tobytes()
            views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(raw), "target": target})
            bin_ += raw + b"\0" * (-len(raw) % 4)
            a = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr), "type": typ}
            if mm:
                a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
            accs.append(a)
            return len(accs) - 1

        def prim(rows, two):
            data = np.round(np.array(rows, np.float64), 5).astype(np.float32)
            uq, inv = np.unique(data, axis=0, return_inverse=True)
            at = {"POSITION": acc(uq[:, 0:3].copy(), 5126, "VEC3", 34962, True), "NORMAL": acc(uq[:, 3:6].copy(), 5126, "VEC3", 34962),
                  "TEXCOORD_0": acc(uq[:, 6:8].copy(), 5126, "VEC2", 34962)}
            if two:
                at["TEXCOORD_1"] = acc(uq[:, 8:10].copy(), 5126, "VEC2", 34962)
            return {"attributes": at, "indices": acc(inv.reshape(-1).astype(np.uint32), 5125, "SCALAR", 34963)}

        known = {}

        def mat(name):
            if name in known:
                return known[name]
            known[name] = len(mats)
            mats.append({"name": name, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .9}})
            return len(mats) - 1
        for key, name in (("b", "body"), ("d", "detail")):
            if self.tri[key]:
                meshes.append({"name": name, "primitives": [dict(prim(self.tri[key], True), material=mat("budynek"))]})
                nodes.append({"name": name, "mesh": len(meshes) - 1})
        for name, keys in (("wnetrze", [k for k in sorted(self.mat) if k != "szyba"]), ("szyby", [k for k in self.mat if k == "szyba"])):
            if keys:
                meshes.append({"name": name, "primitives": [dict(prim(self.mat[k], False), material=mat(k)) for k in keys]})
                nodes.append({"name": name, "mesh": len(meshes) - 1})
        for name, own in self.parts:
            meshes.append({"name": name, "primitives": [dict(prim(own[k], False), material=mat(k)) for k in sorted(own)]})
            nodes.append({"name": name, "mesh": len(meshes) - 1})
        for name, p in self.spots:
            nodes.append({"name": "Miejsce_" + name, "translation": [round(float(c), 4) for c in p]})
        doc = {"asset": {"version": "2.0", "generator": "tools/buildings/walkin.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
               "nodes": nodes, "meshes": meshes, "materials": mats, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
        js = json.dumps(doc, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bin_)
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
        import fix_faces
        import fix_flicker
        fix_faces.fix(path)      # bez ścianek, przez które widać na wylot
        fix_flicker.fix(path)    # ścianki w jednej płaszczyźnie mrugają
        tr = sum(len(v) for v in self.tri.values()) // 3 + sum(len(v) for v in self.mat.values()) // 3
        print(f"{self.name}: {tr} trójkątów, {len(mats)} materiałów, {len(self.boxes)} kolizji")

    def scene(self, path, glb, display, look, roof, weight=1.0, pickup=True, dest=True, walk=None, extra=(), scripts=None):
        """Scena JobHouse. look = (ściana, dach, akcent, ziarno), walk = (x0, x1, z0, z1) ścieżka do drzwi."""
        self.shell_cols()
        ext, sub, nodes = {}, [], []

        def res(kind, p):
            return f'ExtResource("{ext.setdefault((kind, p), str(len(ext) + 1))}")'

        def box(size):
            i = f"b{len(sub)}"
            sub.append(f'[sub_resource type="BoxShape3D" id="{i}"]\nsize = Vector3({size[0]:.4g}, {size[1]:.4g}, {size[2]:.4g})\n')
            return f'SubResource("{i}")'

        def node(name, typ, parent, body=""):
            uid = zlib.crc32(f"{self.name}/{parent}/{name}".encode()) & 0x7FFFFFFF
            p = "" if parent is None else f' parent="{parent}"'
            nodes.append(f'[node name="{name}" type="{typ}"{p} unique_id={uid}]\n{body}')

        def xf(x, y, z, yaw=0.0, pitch=0.0):
            c, s, a, b = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
            m = [c, s * b, s * a, 0, a, -b, -s, c * b, c * a]
            return "transform = Transform3D(" + ", ".join(f"{round(v, 5) + 0:g}" for v in m + [x, y, z]) + ")\n"
        S = lambda p: res("Script", p)
        node(self.name.capitalize(), "Node3D", None, f'script = {S("res://scripts/houses/job_house.gd")}\ndisplay_name = "{display}"\nweight = {weight}\n'
             + ("" if pickup else "can_be_pickup = false\n") + ("" if dest else "can_be_destination = false\n") + f"roof_height = {roof}\nitems_asleep = true\n"
             + "".join(f"{k} = {json.dumps(v, ensure_ascii=False)}\n" for k, v in self.mission.items()))
        node("Shell", "Node3D", ".")
        node("Budynek", "Node3D", "Shell", f'script = {S("res://scripts/houses/walkin_shell.gd")}\nmodel = {res("PackedScene", glb)}\nlook = Vector4({", ".join(map(str, look))})\n')
        node("Sciany", "StaticBody3D", "Shell")
        if any(b[0] in PROPS for b in self.boxes):
            node("Rekwizyty", "StaticBody3D", "Shell", "collision_layer = 4096\ncollision_mask = 0\n")      # GardenProps.PROP_LAYER
        count = {}
        for n, x0, x1, y0, y1, z0, z1 in self.boxes:
            count[n] = count.get(n, 0) + 1
            node(f"{n}{count[n]}", "CollisionShape3D", "Shell/Rekwizyty" if n in PROPS else "Shell/Sciany", xf((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) + f"shape = {box((x1 - x0, y1 - y0, z1 - z0))}\n")
        for i, (n, c, size, pitch, yaw) in enumerate(self.ramps):
            node(f"{n}Rampa{i + 1}", "CollisionShape3D", "Shell/Sciany", xf(*c, yaw, -pitch) + f"shape = {box(size)}\n")
        if walk:
            i = f"m{len(sub)}"
            sub.append(f'[sub_resource type="BoxMesh" id="{i}"]\nsize = Vector3({walk[1] - walk[0] - .006:.4g}, 0.03, {walk[3] - walk[2] - .008:.4g})\n')      # ciut węższa od schodka, bo boki w jednej płaszczyźnie mrugają
            node("Sciezka", "MeshInstance3D", "Shell", xf((walk[0] + walk[1]) / 2, .012, (walk[2] + walk[3]) / 2)
                 + f'material_override = {res("Material", "res://scenes/houses/materials/chodnik.tres")}\nmesh = SubResource("{i}")\n')
        for n, at, yaw, turn, w, h, leaf in self.doors:
            node(n, "Node3D", "Shell", xf(*at, yaw) + f'script = {S("res://scripts/interact/door.gd")}\nopen_rotation = Vector3(0, {turn * math.radians(98):.4f}, 0)\n'
                 f'panel_size = Vector3({LEAF_D.get(leaf, .14)}, {h:.4g}, {w:.4g})\npanel_offset = Vector3(0, {h / 2:.4g}, {w / 2:.4g})\npanel_model = "{DOOR_DIR}{leaf}.glb"\n')
        for n, at, u, nn, w, h in self.gates:     # zawias u góry: oś X zawiasu w głąb, Z wzdłuż bramy
            yaw = math.atan2(u[0], u[2])
            inward = float(np.dot(np.cross(V(0, 1, 0), u), -nn))
            node(n, "Node3D", "Shell", xf(*at, yaw) + f'script = {S("res://scripts/interact/door.gd")}\nopen_rotation = Vector3(0, 0, {-inward * math.radians(-88):.4f})\nduration = 1.6\ntransition = 0\n'
                 f'sound = {res("AudioStream", self.gate_sound)}\nlabel_closed = "Otwórz bramę"\nlabel_open = "Close the gate"\n'
                 f'panel_size = Vector3(0.05, {h:.4g}, {w:.4g})\npanel_offset = Vector3(0, {-h / 2:.4g}, 0)\npanel_model = "{DOOR_DIR}brama_uchylna.glb"\n')
        for n, x, y, z, e, r, c in self.lamps:
            node(n, "OmniLight3D", "Shell", xf(x, y, z) + f"light_color = Color({c[0]}, {c[1]}, {c[2]}, 1)\nlight_energy = {e}\nomni_range = {r}\nomni_attenuation = 1.1\n")
        for n, sc, x, y, z, yaw, k, col in self.props:
            node(n, "StaticBody3D", "Shell", xf(x, y, z, math.radians(yaw)) + f'script = {S("res://scripts/levels/static_prop.gd")}\nmodel = {res("PackedScene", sc)}\nmodel_scale = {k}\n' + ("" if col else "collide = false\n") + ("cast = false\n" if n in self.plain else ""))
        for i, (kind, x, y, z, yaw, size, model, lamps, say) in enumerate(self.toys):
            node(f"Zabawka{i + 1}", "StaticBody3D", "Shell", xf(x, y, z, math.radians(yaw)) + f'script = {S("res://scripts/houses/house_toy.gd")}\nkind = "{kind}"\nsize = Vector3({", ".join(f"{v:.3g}" for v in size)})\n'
                 + (f'model = {res("PackedScene", f"{DOOR_DIR}{model}.glb")}\n' if model else "") + (f'lamps = PackedStringArray({", ".join(json.dumps(q) for q in lamps)})\n' if lamps else "")
                 + (f'say = PackedStringArray({", ".join(json.dumps(q, ensure_ascii=False) for q in say)})\n' if say else ""))
        nodes += extra
        node("DeliveryZone", "Area3D", ".")
        for i, (x0, x1, y0, y1, z0, z1) in enumerate(self.zones):
            node(f"Ksztalt{i + 1}", "CollisionShape3D", "DeliveryZone", xf((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) + f"shape = {box((x1 - x0, y1 - y0, z1 - z0))}\n")
        node("Layouts", "Node3D", ".")
        node("Uklad1", "Node3D", "Layouts")
        node("Meble", "Node3D", "Layouts/Uklad1")
        for n, kind, x, y, z, yaw, sup, only in self.slots:
            node(n, "Marker3D", "Layouts/Uklad1/Meble", xf(x, y, z, math.radians(yaw)) + f'script = {S("res://scripts/houses/item_slot.gd")}\nkind = "{kind}"\n'
                 + (f'support = NodePath("../{sup}")\n' if sup else "") + (f'only_models = PackedStringArray({", ".join(chr(34) + o + chr(34) for o in only)})\n' if only else ""))
        ext.update({("PackedScene" if v.endswith(".glb") else "Script", v): k for k, v in (scripts or {}).items()})
        head = "[gd_scene format=3]\n\n" + "".join(f'[ext_resource type="{k}" path="{p}" id="{i}"]\n' for (k, p), i in ext.items())
        with open(path, "w", encoding="utf8", newline="\n") as f:
            f.write(head + "\n" + "\n".join(sub) + "\n" + "\n".join(nodes))

    gate_sound = "res://assets/audio/gate/garage_door.wav"


def glb_bottom(res):
    with open(res.replace("res://", ""), "rb") as f:
        raw = f.read()
    doc = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
    return min(doc["accessors"][p["attributes"]["POSITION"]]["min"][1] for m in doc["meshes"] for p in m["primitives"])


def rects(pts, holes):
    """Prostokątny wielokąt minus prostokąty -> rozłączne prostokąty (x0, x1, z0, z1)."""
    xs = sorted({p[0] for p in pts} | {x for h in holes for x in h[:2]})
    zs = sorted({p[1] for p in pts} | {z for h in holes for z in h[2:4]})

    def inside(x, z):
        c = False
        for i in range(len(pts)):
            (x0, z0), (x1, z1) = pts[i], pts[(i + 1) % len(pts)]
            if (z0 > z) != (z1 > z) and x < x0 + (z - z0) * (x1 - x0) / (z1 - z0):
                c = not c
        return c and not any(h[0] < x < h[1] and h[2] < z < h[3] for h in holes)
    out = []
    for z0, z1 in zip(zs, zs[1:]):
        run = None
        for x0, x1 in list(zip(xs, xs[1:])) + [(None, None)]:
            if x0 is not None and inside((x0 + x1) / 2, (z0 + z1) / 2):
                run = [run[0], x1] if run else [x0, x1]
            elif run:
                if out and out[-1][:2] == tuple(run) and out[-1][3] == z0:
                    out[-1] = (run[0], run[1], out[-1][2], z1)
                else:
                    out.append((run[0], run[1], z0, z1))
                run = None
    return out
