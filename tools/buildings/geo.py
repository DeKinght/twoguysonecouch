"""Narzędzia geometrii budynków: ściany z otworami, okna, drzwi, dachy, balkony, zapis GLB.

UKŁAD jak w grze: x, y = góra, z; FRONT budynku = -Z, 1 j. = 1 m, ziemia y = 0.
Elewacja (Facade) ma własny układ: u (w bok, 0 = środek), v (wysokość), d (na zewnątrz ściany).

Siatka nie ma tekstur: UV.x = slot materiału (kolejność SLOTS = shaders/building.gdshader),
UV.y = liczba losowa (zasłony, światło w oknie...), UV2 = współrzędne szyby / szyldu.
Dwie siatki: "body" (bryła, widoczna zawsze) i "detail" (drobiazgi, znikają z daleka).
"""
import json
import math
import os
import random
import struct
import sys

import numpy as np

import fittings as F

SLOTS = ["plaster", "plaster2", "brick", "siding", "wood", "wood_dark", "concrete", "stone", "trim", "tile",
         "seam", "shingle", "bitumen", "corr", "corr_grey", "frame_white", "frame_dark", "frame_brown", "glass",
         "glass_shop", "glass_curtain", "glass_block", "door", "door_wood", "garage", "metal_dark", "metal_light",
         "zinc", "copper", "awning", "lamp", "plant", "terracotta", "sign", "sign_ind", "poster", "neon", "white",
         "red", "yellow", "blue", "black", "cloth", "panel", "rust", "log",
         # dekoracje (tools/decor)
         "leaf", "needle", "bark", "birch", "flower", "soil", "rubber", "rock", "water", "cardboard", "ad", "icon",
         "paint", "sand", "grass", "solar", "blossom", "label"]
SID = {s: i for i, s in enumerate(SLOTS)}


def V(*a):
    return np.array(a, float)


def clip_poly(poly, clip):
    """Wielokąt przycięty do wypukłego `clip` (CCW), 2D."""
    out = list(poly)
    for i in range(len(clip)):
        a, b = clip[i], clip[(i + 1) % len(clip)]
        src, out = out, []
        for j in range(len(src)):
            p, q = src[j], src[(j + 1) % len(src)]
            sp = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
            sq = (b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])
            if sp >= -1e-9:
                out.append(p)
            if (sp > 1e-9 and sq < -1e-9) or (sp < -1e-9 and sq > 1e-9):
                t = sp / (sp - sq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
        if len(out) < 3:
            return []
    return out


class Geo:
    def __init__(self, name):
        self.name = name
        self.rng = random.Random(name)
        self.tri = {"b": [], "d": []}
        self.col = []      # kolizje [x0,x1,y0,y1,z0,z1]
        self.hulls = []    # dachy: bryły wypukłe [punkty] (kolizja)
        self.lids = []     # piętra i rzeczy na dachu [x0,x1,y0,y1,z0,z1] (kolizja)
        self.decks = []    # płaskie dachy (x0,x1,z0,z1,y,attyka,grubość attyki)
        self.open = []     # drzwi i bramy od frontu [x, szer., garaż, z, wys.]
        self.foot = None   # obrys do ustawiania na działce (domyślnie: cała siatka)
        self.cars = []     # auta na parkingu [model, lakier, x, y, z, obrót, w środku?] - stawia je scripts/levels/garage_cars.gd
        self.bag = []      # modele czekające na swoją kolej
        self.faces = []
        self.masses = []   # bryły (x0, x1, y0, y1, z0, z1) - drobiazgi nie wchodzą w sąsiednie skrzydło
        self.style = None  # zestaw drobiazgów na ściany boczne i tył: "sub" / "com" / "ind"

    # --- podstawy ---
    def poly(self, pts, slot, hint=None, l="b", rnd=0.0, uv2=None, normals=None):
        """Wielokąt wypukły; `hint` = kierunek na zewnątrz (odwraca, gdy trzeba)."""
        p = [np.asarray(q, float) for q in pts]
        n = np.zeros(3)
        for i in range(len(p)):
            n += np.cross(p[i] - p[0], p[(i + 1) % len(p)] - p[0])
        ln = np.linalg.norm(n)
        if ln < 1e-9:
            return
        n /= ln
        uv2 = uv2 or [(0, 0)] * len(p)
        if hint is not None and np.dot(n, hint) < 0:
            p, uv2, n = p[::-1], uv2[::-1], -n
            normals = normals[::-1] if normals else None
        uv = ((SID[slot] + .5) / 64.0, min(max(rnd, 0.0), .999))
        vs = [tuple(q) + tuple(normals[i] if normals else n) + uv + tuple(uv2[i]) for i, q in enumerate(p)]
        for i in range(1, len(p) - 1):
            self.tri[l] += [vs[0], vs[i], vs[i + 1]]

    def grain(self, start, c, slot, l):
        """Pojedyncza deska / belka: UV2 = (10 + wzdłuż słojów, w poprzek) - shader rysuje słoje zamiast ściany z desek."""
        if slot not in ("wood", "wood_dark", "door_wood"):
            return
        o = c[0][0][0]
        E = sorted((c[1][0][0] - o, c[0][1][0] - o, c[0][0][1] - o), key=lambda e: -np.linalg.norm(e))
        n = [np.linalg.norm(e) for e in E]
        if n[1] > .34 or n[0] < 1.8 * n[1]:
            return
        a, b, k = [F.unit(e) for e in E]
        off = (abs(math.sin(float(np.dot(o, (12.9, 78.2, 37.7)))) * 437.5) % 1) * 40
        T = self.tri[l]
        for i in range(start, len(T)):
            p = np.array(T[i][:3]) - o
            T[i] = T[i][:8] + (10 + off + float(np.dot(p, a)), float(np.dot(p, b) + np.dot(p, k)) + off * .37)

    def hexa(self, c, slot, l="b", skip=(), rnd=0.0):
        """Bryła z 8 narożników c[i][j][k] (i,j,k = 0/1)."""
        start = len(self.tri[l])
        mid = sum(c[i][j][k] for i in (0, 1) for j in (0, 1) for k in (0, 1)) / 8
        F = {"x0": [(0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1)], "x1": [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
             "y0": [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)], "y1": [(0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)],
             "z0": [(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)], "z1": [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]}
        for k, idx in F.items():
            if k not in skip:
                q = [c[a][b][e] for a, b, e in idx]
                self.poly(q, slot, sum(q) / 4 - mid, l, rnd)
        self.grain(start, c, slot, l)

    bevel_max = .3

    def soft_hexa(self, c, slot, l="b", skip=(), rnd=0.0, b=.012):
        """Jak hexa(), ale z krawędziami ściętymi na szerokość b i gładkim cieniowaniem."""
        b = min(b, self.bevel_max * min(np.linalg.norm(c[1][0][0] - c[0][0][0]), np.linalg.norm(c[0][1][0] - c[0][0][0]), np.linalg.norm(c[0][0][1] - c[0][0][0])))
        mid = sum(c[i][j][k] for i in (0, 1) for j in (0, 1) for k in (0, 1)) / 8
        start = len(self.tri[l])
        I = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
        at = lambda q: c[q[0]][q[1]][q[2]]
        flip = lambda q, a: tuple(1 - v if i == a else v for i, v in enumerate(q))
        N, P = {}, {}
        for a in range(3):
            for s in (0, 1):
                q = [x for x in I if x[a] == s]
                o = sum(at(x) for x in q) / 4
                n = np.cross(at(q[3]) - at(q[0]), at(q[2]) - at(q[1]))
                n = F.unit(n) if np.linalg.norm(n) > 1e-12 else F.unit(o - mid)
                N[a, s] = n if np.dot(n, o - mid) >= 0 else -n
                for x in q:      # narożnik odsunięty w płaszczyźnie ściany
                    P[a, x] = at(x) + sum(F.unit(at(flip(x, e)) - at(x)) * b for e in range(3) if e != a)
        for a in range(3):
            e, f = [x for x in range(3) if x != a]
            for s in (0, 1):
                if "xyz"[a] + str(s) in skip:
                    continue
                q = [None] * 4
                for i, (u, v) in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
                    x = [0, 0, 0]
                    x[a], x[e], x[f] = s, u, v
                    q[i] = P[a, tuple(x)]
                self.poly(q, slot, N[a, s], l, rnd)
        for a in range(3):       # krawędzie równoległe do osi a
            e, f = [x for x in range(3) if x != a]
            for u in (0, 1):
                for v in (0, 1):
                    x = [0, 0, 0]
                    x[e], x[f] = u, v
                    lo, hi = tuple(x), flip(tuple(x), a)
                    n1, n2 = N[e, u], N[f, v]
                    self.poly([P[e, lo], P[e, hi], P[f, hi], P[f, lo]], slot, n1 + n2, l, rnd, normals=[n1, n1, n2, n2])
        for x in I:
            n = [N[a, x[a]] for a in range(3)]
            self.poly([P[a, x] for a in range(3)], slot, sum(n), l, rnd, normals=n)
        self.grain(start, c, slot, l)

    def box(self, x0, x1, y0, y1, z0, z1, slot, l="b", skip=(), rnd=0.0):
        if l == "b" and y0 >= 2.2 and min(abs(x1 - x0), abs(z1 - z0)) >= .8:       # okapy, daszki i nadbudówki
            self.lid(x0, x1, y0, y1, z0, z1)
        X, Y, Z = (x0, x1), (y0, y1), (z0, z1)
        self.hexa([[[V(X[i], Y[j], Z[k]) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)], slot, l, skip, rnd)

    def beam(self, a, b, t, slot, l="d"):
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = b - a
        d /= np.linalg.norm(d)
        s = np.cross(d, V(0, 1, 0) if abs(d[1]) < .95 else V(1, 0, 0))
        s /= np.linalg.norm(s)
        t2 = np.cross(s, d)
        self.hexa([[[q + s * (i - .5) * t + t2 * (j - .5) * t for q in (a, b)] for j in (0, 1)] for i in (0, 1)], slot, l)

    def cyl(self, x, z, y0, y1, r, slot, n=12, l="b", r1=None, cap=True, axis="y"):
        r1 = r if r1 is None else r1

        def P(a, rr, h):
            c, s = math.cos(a) * rr, math.sin(a) * rr
            return {"y": V(x + c, h, z + s), "x": V(h, x + c, z + s), "z": V(x + c, z + s, h)}[axis]
        up = {"y": V(0, 1, 0), "x": V(1, 0, 0), "z": V(0, 0, 1)}[axis]
        for i in range(n):
            a, b = math.tau * i / n, math.tau * (i + 1) / n
            na, nb = P(a, 1, 0) - P(a, 0, 0), P(b, 1, 0) - P(b, 0, 0)
            q = [P(a, r, y0), P(b, r, y0), P(b, r1, y1), P(a, r1, y1)]
            s = (r - r1) / (y1 - y0) if abs(y1 - y0) > 1e-6 else 0.0   # stożek: normalne pochylone do osi
            ax = up * (1.0 if abs(r - r1) > .02 * max(r, r1) else 0.0) * s
            na, nb = [(q + ax) / np.linalg.norm(q + ax) for q in (na, nb)]
            nn = [na, nb, nb, na]
            if r1 < 1e-4:
                q, nn = q[:3], nn[:3]
            self.poly(q, slot, na + nb, l, normals=nn)
        if cap and r1 > 1e-4:
            self.poly([P(math.tau * i / n, r1, y1) for i in range(n)], slot, up if y1 >= y0 else -up, l)

    def solid(self, x0, x1, z0, z1, h, y0=0.0):
        self.col.append([x0, x1, y0, h, z0, z1])

    # --- bryła budynku ---
    def mass(self, x0, x1, z0, z1, y0, y1, slot, solid=True, core=.35):
        """core = odsunięcie ciemnego rdzenia od frontu (głębsze niż najgłębsza wnęka)."""
        k = len(self.lids)
        m = Mass(self, x0, x1, z0, z1, y0, y1, slot, core)
        del self.lids[k:]              # ciemny rdzeń w środku
        self.faces += m.f.values()
        self.masses.append((x0, x1, y0, y1, z0, z1))
        if solid and y0 < 1.0:
            self.solid(x0, x1, z0, z1, y1)
        elif y0 >= 1.0:
            self.lid(x0, x1, y0, y1, z0, z1)
        return m

    # --- kolizja dachu ---
    def lid(self, x0, x1, y0, y1, z0, z1):
        self.lids.append([min(x0, x1), max(x0, x1), y0, y1, min(z0, z1), max(z0, z1)])

    def gable_solid(self, P, A0, A1, mid, half, eave, y, rise, th, k):
        """Kolizja dachu dwuspadowego: jeden graniastosłup od okapu po kalenicę."""
        o, ye = half + eave, y - k * eave
        self.hulls.append([P(a, h, mid + b) for a in (A0, A1) for h, b in ((y + rise + th, 0), (ye + th, o), (ye, o), (ye, -o), (ye + th, -o))])

    def roof(self):
        """Kolizja dachu do katalogu: pudełka [x0,x1,y0,y1,z0,z1] i bryły wypukłe [x,y,z, x,y,z, ...].
        Ściany z attyką kończą się na poziomie dachu, a attyka to osobne murki - inaczej stało się w powietrzu nad dachem."""
        for x0, x1, z0, z1, y, par, t in self.decks:
            for c in self.col + self.lids:
                if c[0] < x0 + .1 and c[1] > x1 - .1 and c[4] < z0 + .1 and c[5] > z1 - .1 and y < c[3] <= y + par + .35 and c[2] < y - .5:
                    c[3] = y
            if par > .1:
                h = y + par + .06
                self.lids += [[x0, x1, y, h, z0, z0 + t], [x0, x1, y, h, z1 - t, z1], [x0, x0 + t, y, h, z0, z1], [x1 - t, x1, y, h, z0, z1]]
        inside = lambda a, b: all(a[i] >= b[i] - .02 and a[i + 1] <= b[i + 1] + .02 for i in (0, 2, 4))
        lids = []
        for b in sorted(self.lids, key=lambda b: -(b[1] - b[0]) * (b[3] - b[2]) * (b[5] - b[4])):
            if min(b[1] - b[0], b[3] - b[2], b[5] - b[4]) > .02 and not any(inside(b, c) for c in self.col + lids):
                lids.append(b)
        return [[round(float(q), 2) for q in b] for b in lids] \
            + [[round(float(q), 2) for p in h for q in p] for h in self.hulls]

    # --- dachy ---
    def gable(self, x0, x1, z0, z1, y, rise, axis="x", eave=.4, verge=.3, slot="tile", th=.16, gutter=True, soffit="trim"):
        """Dach dwuspadowy; kalenica wzdłuż `axis`. Połać przechodzi przez górną krawędź ściany."""
        a0, a1, b0, b1 = (x0, x1, z0, z1) if axis == "x" else (z0, z1, x0, x1)
        P = (lambda a, h, b: V(a, h, b)) if axis == "x" else (lambda a, h, b: V(b, h, a))
        mid, half = (b0 + b1) / 2, (b1 - b0) / 2
        k = rise / half
        A0, A1 = a0 - verge, a1 + verge
        for s in (-1, 1):
            be, ye = mid + s * (half + eave), y - k * eave
            up = P(0, 1, s * k)
            top = [P(A0, y + rise + th, mid), P(A1, y + rise + th, mid), P(A1, ye + th, be), P(A0, ye + th, be)]
            low = [P(A0, y + rise, mid), P(A1, y + rise, mid), P(A1, ye, be), P(A0, ye, be)]
            self.poly(top, slot, up)
            self.poly(low, soffit, -up)
            self.poly([top[2], top[3], low[3], low[2]], soffit, P(0, 0, s))
            self.poly([top[0], top[3], low[3], low[0]], soffit, P(-1, 0, 0))
            self.poly([top[1], top[2], low[2], low[1]], soffit, P(1, 0, 0))
            if gutter:
                self.beam(P(A0, ye + .06, be + s * .06), P(A1, ye + .06, be + s * .06), .12, "zinc", "b")
        self.ridge(P(A0, y + rise + th + .01, mid), P(A1, y + rise + th + .01, mid), slot)
        self.gable_solid(P, A0, A1, mid, half, eave, y, rise, th, k)
        L = A1 - A0
        if slot in ("tile", "shingle") and L > 4:      # płotki śniegowe nad rynną
            for s in (-1, 1):
                be, ye = mid + s * (half + eave - .55), y - k * (eave - .55) + th
                for o in (.09, .17):
                    self.beam(P(A0 + .4, ye + o, be), P(A1 - .4, ye + o, be), .025, "metal_dark")
                for i in range(int(L / 1.1)):
                    a = A0 + .5 + (L - 1) * i / max(1, int(L / 1.1) - 1)
                    self.beam(P(a, ye - .02, be), P(a, ye + .2, be), .03, "metal_dark")
        return k

    def hip(self, x0, x1, z0, z1, y, rise, eave=.45, slot="tile", soffit="trim", gutter=True, flat=0.0):
        """Dach czterospadowy (flat > 0: ścięty płaski wierzch o tej części wysokości - mansarda / koperta)."""
        X0, X1, Z0, Z1 = x0 - eave, x1 + eave, z0 - eave, z1 + eave
        w, d = X1 - X0, Z1 - Z0
        r = min(w, d) / 2 * (1 - flat)
        B = [V(X0, y, Z0), V(X1, y, Z0), V(X1, y, Z1), V(X0, y, Z1)]
        T = [V(X0 + r, y + rise, Z0 + r), V(X1 - r, y + rise, Z0 + r), V(X1 - r, y + rise, Z1 - r), V(X0 + r, y + rise, Z1 - r)]
        for i, h in enumerate([(0, .3, -1), (1, .3, 0), (0, .3, 1), (-1, .3, 0)]):
            j = (i + 1) % 4
            q = [B[i], B[j], T[j], T[i]]
            if np.linalg.norm(T[i] - T[j]) < 1e-6:
                q = q[:3]
            self.poly(q, slot, V(*h))
            self.ridge(B[i], T[i], slot)
        self.hulls.append([p - V(0, .16, 0) for p in B] + B + (T[:3:2] if np.linalg.norm(T[0] - T[1]) < 1e-6 or np.linalg.norm(T[1] - T[2]) < 1e-6 else T))
        if flat > 0:
            self.poly(T, "bitumen", V(0, 1, 0))
        n = len(self.lids)
        self.box(X0, X1, y - .16, y, Z0, Z1, soffit, skip=("y1",))
        del self.lids[n:]
        if gutter:
            for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
                o = V(*[(0, 0, -.06), (.06, 0, 0), (0, 0, .06), (-.06, 0, 0)][a])
                self.beam(B[a] + o - V(0, .05, 0), B[b] + o - V(0, .05, 0), .12, "zinc", "b")

    def ridge(self, a, b, slot):
        """Kalenica: gąsiory (dachówka, gont) albo gładka obróbka."""
        self.beam(a, b, .15, slot, "b")
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = float(np.linalg.norm(b - a))
        if slot == "tile" and L > 1:
            n = int(L / .42)
            for i in range(n):
                p = a + (b - a) * (i + .5) / n
                self.beam(p - (b - a) / L * .05, p + (b - a) / L * .05, .205, slot)

    def flat(self, x0, x1, z0, z1, y, par=.5, slot="plaster", cap="zinc", t=.25, top="bitumen", over=.05):
        """Dach płaski za attyką (ściany zewnętrzne sięgają y + par - robi je Mass)."""
        self.poly([V(x0, y, z0), V(x1, y, z0), V(x1, y, z1), V(x0, y, z1)], top, V(0, 1, 0))
        self.decks.append((x0, x1, z0, z1, y, max(par, 0), t))
        if par <= 0:
            return
        for a, b, c, d, s in ((x0, x1, z0, z0 + t, "z1"), (x0, x1, z1 - t, z1, "z0"), (x0, x0 + t, z0, z1, "x1"), (x1 - t, x1, z0, z1, "x0")):
            self.box(a, b, y, y + par, c, d, slot, skip={"x0", "x1", "y0", "y1", "z0", "z1"} - {s})
            self.box(a - over, b + over, y + par, y + par + .06, c - over, d + over, cap)

    # --- drobiazgi ---
    def chimney(self, x, z, y0, y1, w=.55, d=.42, slot="brick"):
        self.lid(x - w / 2, x + w / 2, y0, y1 + .09, z - d / 2, z + d / 2)
        self.box(x - w / 2, x + w / 2, y0, y1, z - d / 2, z + d / 2, slot, skip=("y0",))
        self.box(x - w / 2 - .06, x + w / 2 + .06, y1, y1 + .09, z - d / 2 - .06, z + d / 2 + .06, "concrete")
        k = max(1, round(w / .5))
        for i in range(k):       # wkłady kominowe
            u = x - w / 2 + w * (i + .5) / k
            self.cyl(u, z, y1 + .09, y1 + .4, .11, "terracotta", 8, "d")
            self.cyl(u, z, y1 + .4, y1 + .405, .085, "black", 8, "d")
        self.box(x - w / 2 - .035, x + w / 2 + .035, y1 - .32, y1 - .24, z - d / 2 - .035, z + d / 2 + .035, slot, "d")

    def antenna(self, x, z, y, h=2.0):
        self.cyl(x, z, y, y + h, .025, "metal_light", 5, "d")
        for i in range(5):
            r = .55 - i * .07
            self.beam((x - r / 2, y + h - .1, z - .5 + i * .22), (x + r / 2, y + h - .1, z - .5 + i * .22), .02, "metal_light")
        self.beam((x, y + h - .1, z - .55), (x, y + h - .1, z + .45), .025, "metal_light")

    def dish(self, p, n, r=.38, wall=None):
        """Antena satelitarna (talerz) przy punkcie p, zwrócona w stronę n."""
        p, n = np.asarray(p, float), np.asarray(n, float)
        n = n / np.linalg.norm(n)
        s = np.cross(n, V(0, 1, 0))
        s /= np.linalg.norm(s)
        t = np.cross(s, n)
        ring = [p + (s * math.cos(a) + t * math.sin(a)) * r + n * .1 for a in np.arange(12) * math.tau / 12]
        for i in range(12):
            self.poly([p, ring[i], ring[(i + 1) % 12]], "white", n, "d")
            self.poly([p, ring[i], ring[(i + 1) % 12]], "metal_light", -n, "d")
        self.beam(p - t * r * .8 + n * .1, p + n * .45, .025, "metal_dark")
        self.beam(p, p - n * .12, .07, "metal_dark")
        self.box(*sorted((p[0] - n[0] * .12 - .04, p[0] - n[0] * .12 + .04)), p[1] - .45, p[1] - .02, p[2] - n[2] * .12 - .04, p[2] - n[2] * .12 + .04, "metal_light", "d")
        if wall is not None:
            q = p - n * .12
            self.beam(q - V(0, .4, 0), wall, .045, "metal_light")
            self.beam(q - V(0, .1, 0), V(*wall) + V(0, .25, 0), .035, "metal_light")

    def hvac(self, x, z, y, w=1.6, d=1.1, h=1.0):
        self.lid(x - w / 2, x + w / 2, y, y + h, z - d / 2, z + d / 2)
        F.rooftop(self, Facade(self, V(x, y, z - d / 2), V(0, 0, -1), w, 0, h, "zinc"), Facade(self, V(x, y, z + d / 2), V(0, 0, 1), w, 0, h, "zinc"), x, z, y, w, d, h)

    def vent(self, x, z, y, h=.6, r=.14):
        """Wywietrznik: kołnierz na dachu, rura, daszek na nóżkach."""
        F.lathe(self, (x, y, z), (0, 1, 0), [(r * 1.9, 0), (r * 1.8, .03), (r * 1.15, .10), (r, .12), (r, h), (r * 1.12, h), (r * 1.12, h - .04)], "zinc", 14)
        for i in range(3):
            a = math.tau * i / 3
            q = V(x + math.cos(a) * r * .95, y + h - .04, z + math.sin(a) * r * .95)
            self.beam(q, q + V(0, .16, 0), .014, "metal_dark")
        F.lathe(self, (x, y + h + .10, z), (0, 1, 0), [(0, .01), (r * 1.7, 0), (r * 1.7, .015), (0, r * .9)], "zinc", 14)

    def skylight(self, x, z, y, w=1.2, d=1.2):
        self.lid(x - w / 2, x + w / 2, y, y + .4, z - d / 2, z + d / 2)
        self.box(x - w / 2, x + w / 2, y, y + .25, z - d / 2, z + d / 2, "metal_light", "d")
        self.box(x - w / 2 + .06, x + w / 2 - .06, y + .25, y + .4, z - d / 2 + .06, z + d / 2 - .06, "glass_block", "d")

    def stairhead(self, x, z, y, w=2.6, d=2.4, h=2.4, slot="plaster"):
        self.lid(x - w / 2, x + w / 2, y, y + h + .12, z - d / 2, z + d / 2)
        self.box(x - w / 2, x + w / 2, y, y + h, z - d / 2, z + d / 2, slot)
        self.box(x - w / 2 - .1, x + w / 2 + .1, y + h, y + h + .12, z - d / 2 - .1, z + d / 2 + .1, "zinc")
        self.box(x - .45, x + .45, y + .1, y + 2.1, z - d / 2 - .03, z - d / 2, "metal_dark", "d")

    def tank(self, x, z, y, r=1.1, h=2.2):
        """Drewniany zbiornik na wodę na nóżkach."""
        for a in range(4):
            c, s = math.cos(a * math.pi / 2 + .785) * r * .8, math.sin(a * math.pi / 2 + .785) * r * .8
            self.beam((x + c, y, z + s), (x + c, y + 1.6, z + s), .12, "metal_dark", "b")
        for a in range(4):
            p = [(math.cos(b * math.pi / 2 + .785) * r * .8, math.sin(b * math.pi / 2 + .785) * r * .8) for b in (a, a + 1)]
            self.beam((x + p[0][0], y + .2, z + p[0][1]), (x + p[1][0], y + 1.5, z + p[1][1]), .05, "metal_dark")
        self.lid(x - r * .9, x + r * .9, y + 1.55, y + 1.9 + h, z - r * .9, z + r * .9)
        self.box(x - r, x + r, y + 1.55, y + 1.68, z - r, z + r, "wood_dark")
        self.cyl(x, z, y + 1.68, y + 1.68 + h, r, "wood", 14, cap=False)
        for q in (.15, .5, .85):
            self.cyl(x, z, y + 1.68 + h * q, y + 1.72 + h * q, r + .02, "metal_dark", 14, "d")
        self.cyl(x, z, y + 1.68 + h, y + 1.68 + h + .8, r + .12, "shingle", 14, r1=0)

    def stack(self, x, z, y0, y1, r=.7, slot="brick"):
        """Komin fabryczny."""
        self.cyl(x, z, y0, y1, r, slot, 16, r1=r * .68)
        self.cyl(x, z, y1 - .5, y1 + .1, r * .8, "concrete", 16)
        self.box(x - r - .3, x + r + .3, y0, y0 + .9, z - r - .3, z + r + .3, "concrete")
        self.cyl(x, z, y1 - 2.2, y1 - 1.6, r * .74, "white", 16, "d", cap=False)
        self.cyl(x, z, y1 - 3.0, y1 - 2.2, r * .77, "red", 16, "d", cap=False)
        R = lambda h: r + (r * .68 - r) * (h - y0) / (y1 - y0)
        up = V(0, 1, 0)
        for h in np.arange(y0 + 1.6, y1 - 3.2, 1.9):      # stalowe obręcze ze ściągiem
            F.lathe(self, (x, h, z), up, [(R(h), 0), (R(h) + .02, .0), (R(h) + .02, .07), (R(h), .07)], "metal_dark", 20)
            self.box(x + R(h) - .02, x + R(h) + .07, h - .01, h + .08, z - .06, z + .06, "metal_dark", "d")
        F.lathe(self, (x, y1 + .1, z), up, [(r * .84, -.08), (r * .84, .03), (r * .5, .03), (r * .5, -.2), (0, -.2)], "metal_dark", 20)
        a, b = y0 + .9, y1 + .7                            # drabina z koszem od cokołu po koronę
        at = lambda h, u, d: V(x + u, h, z - R(min(h, y1)) - d)
        for s in (-.2, .2):
            F.sweep(self, [at(a, s, .2), at(b, s, .2)], .02, "metal_dark", 6)
            for h in np.arange(a + .4, y1, 1.5):
                self.beam(at(h, s, 0), at(h, s, .2), .03, "metal_dark")
        for h in np.arange(a + .15, b, .32):
            self.beam(at(h, -.2, .2), at(h, .2, .2), .024, "metal_dark")
        A = [(-.2, .2), (-.32, .45), (-.2, .72), (.2, .72), (.32, .45), (.2, .2)]
        for h in np.arange(a + 2.2, b, .95):
            for p, q in zip(A, A[1:]):
                self.beam(at(h, *p), at(h, *q), .024, "metal_dark")
        for p in A[1:-1]:
            self.beam(at(a + 2.2, *p), at(b - .1, *p), .02, "metal_dark")
        for s in (-1, 1):                                  # światła przeszkodowe
            self.box(x + s * r * .8 - .05, x + s * r * .8 + .05, y1 + .1, y1 + .16, z - .05, z + .05, "metal_dark", "d")
            F.lathe(self, (x + s * r * .8, y1 + .16, z), up, [(.05, 0), (.05, .08), (.03, .12), (0, .13)], "red", 10)
        f = Facade(self, V(x + r + .3, y0, z), V(1, 0, 0), 2 * r, 0, .9, "concrete")   # wyczystka
        F.rb(f, -.30, .30, .16, .78, 0, .03, "metal_dark", .008)
        F.door(f, -.26, .26, .20, .74, .03, "rust")

    def silo(self, x, z, y0, y1, r, slot="metal_light"):
        self.cyl(x, z, y0, y1, r, slot, 20, cap=False)
        self.cyl(x, z, y1, y1 + r * .55, r + .05, "zinc", 20, r1=.15)
        for h in np.arange(y0 + 1.0, y1, 1.0):
            self.cyl(x, z, h, h + .05, r + .03, "metal_dark", 20, "d", cap=False)
        self.solid(x - r * .8, x + r * .8, z - r * .8, z + r * .8, y1)
        self.hulls.append([V(x + math.cos(a) * r, h, z + math.sin(a) * r) for a in (math.tau * i / 8 for i in range(8)) for h in (y1 - .2, y1)] + [V(x, y1 + r * .55, z)])

    def steps(self, x, z, w, n, up=-1, slot="concrete", rise=.17, run=.3):
        """Schodki z ziemi do progu na wysokości n*rise; z = lico ściany, schodzą w stronę `up`."""
        for i in range(n):
            a, b = sorted((z, z + up * run * (n - i)))
            self.box(x - w / 2, x + w / 2, i * rise, (i + 1) * rise, a, b, slot, skip=("y0",))

    def rail(self, a, b, h=1.0, kind="bars", l="d", slot="metal_dark"):
        """Balustrada od a do b (punkty na poziomie podłogi)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        up = V(0, 1, 0)
        L = np.linalg.norm(b - a)
        if L < .05:
            return
        if kind == "solid":
            self.beam(a + up * h * .5, b + up * h * .5, .01, slot, "d")
        if kind in ("bars", "glass"):
            self.beam(a + up * h, b + up * h, .06, slot, "b")
        if kind == "bars":
            self.beam(a + up * .1, b + up * .1, .035, slot, l)
            n = max(2, int(L / .13))
            for i in range(n + 1):
                q = a + (b - a) * i / n
                self.beam(q + up * .1, q + up * h, .02 if 0 < i < n else .05, slot, l)
        elif kind == "glass":
            n = np.cross(b - a, up)
            for s in (-1, 1):
                self.poly([a + up * .05, b + up * .05, b + up * (h - .05), a + up * (h - .05)], "glass_block", n * s, "b")

    # --- zapis ---
    def finish(self):
        for f in self.faces:
            f.settle()
        for f in self.faces:
            f.emit()
        pts = np.array([v[:3] for v in self.tri["b"]])
        if self.foot is None:
            self.foot = [pts[:, 0].min(), pts[:, 0].max(), pts[:, 2].min(), pts[:, 2].max()]
        self.h = float(pts[:, 1].max())
        if self.style:
            rng = random.Random(self.name + "drobiazgi")
            for i, f in enumerate(self.faces):
                if not f.off and not getattr(f, "clean", False) and f.y0 < 1 and (f.n[2] > -.5 or f.late) and f.w > 2.2:
                    clutter(f, self.style, rng)

    def write(self, path):
        save(path, [(name, self.tri[key]) for key, name in (("b", "body"), ("d", "detail"))])
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
        import fix_flicker
        fix_flicker.fix(path)    # ścianki w jednej płaszczyźnie mrugają


def save(path, parts):
    """Zapis GLB; parts = [(nazwa siatki, wierzchołki trójkątów: pozycja, normalna, UV, UV2)]."""
    bin_, views, accs, meshes, nodes = b"", [], [], [], []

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
    for name, rows in parts:
        if not rows:
            continue
        data = np.round(np.array(rows, np.float64), 5).astype(np.float32)
        uq, inv = np.unique(data, axis=0, return_inverse=True)
        idx = inv.reshape(-1).astype(np.uint32)
        at = {"POSITION": acc(uq[:, 0:3].copy(), 5126, "VEC3", 34962, True), "NORMAL": acc(uq[:, 3:6].copy(), 5126, "VEC3", 34962),
              "TEXCOORD_0": acc(uq[:, 6:8].copy(), 5126, "VEC2", 34962), "TEXCOORD_1": acc(uq[:, 8:10].copy(), 5126, "VEC2", 34962)}
        meshes.append({"name": name, "primitives": [{"attributes": at, "indices": acc(idx, 5125, "SCALAR", 34963), "material": 0}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
    doc = {"asset": {"version": "2.0", "generator": "tools/buildings"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
           "nodes": nodes, "meshes": meshes, "materials": [{"name": "budynek", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .9}}],
           "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bin_)


class Mass:
    """Prostopadłościan z czterema elewacjami: .n (front, -Z), .s (tył), .e (+X), .w (-X)."""

    def __init__(self, g, x0, x1, z0, z1, y0, y1, slot, core=.35):
        self.g, self.x0, self.x1, self.z0, self.z1, self.y0, self.y1 = g, x0, x1, z0, z1, y0, y1
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        self.f = {"n": Facade(g, V(cx, 0, z0), V(0, 0, -1), x1 - x0, y0, y1, slot),
                  "s": Facade(g, V(cx, 0, z1), V(0, 0, 1), x1 - x0, y0, y1, slot),
                  "e": Facade(g, V(x1, 0, cz), V(1, 0, 0), z1 - z0, y0, y1, slot),
                  "w": Facade(g, V(x0, 0, cz), V(-1, 0, 0), z1 - z0, y0, y1, slot)}
        self.n, self.s, self.e, self.w = (self.f[k] for k in "nsew")
        i = .35  # ciemny rdzeń - nic nie prześwituje przez styki ścian
        if x1 - x0 > 1 and z1 - z0 > 1:
            g.box(x0 + i, x1 - i, y0, y1 - .05, z0 + core, z1 - i, "black", skip=("y0", "y1"))

    def all(self):
        return [self.n, self.s, self.e, self.w]

    def gable_ends(self, rise, axis="x"):
        """Ściany szczytowe pod dachem dwuspadowym."""
        for f in ((self.e, self.w) if axis == "x" else (self.n, self.s)):
            h = f.w / 2
            f.clip = [(-h, f.y0), (h, f.y0), (h, f.y1), (0, f.y1 + rise), (-h, f.y1)]
            f.top = f.y1 + rise


class Facade:
    def __init__(self, g, o, n, w, y0, y1, slot):
        self.g, self.o, self.n, self.w, self.y0, self.y1, self.slot = g, o, n, w, y0, y1, slot
        self.u = np.cross(V(0, 1, 0), n)
        self.top, self.clip, self.holes, self.bands = y1, None, [], []
        self.used = []     # zajęte prostokąty (u0, u1, v0, v1, wysunięcie) dla clutter()
        self.pipes = []    # rury spustowe (u, v góry)
        self.late = []     # instalacje dokładane, gdy znane są już wszystkie okna
        self.shuts = []    # okiennice, lampy i dzwonki: miejsce dobiera settle(), gdy znana jest już cała ściana
        self.byes = []
        self.off = False   # True: bez ściany (przylega do innej bryły)

    def P(self, u, v, d=0.0):
        return self.o + self.u * u + V(0, v, 0) + self.n * d

    def quad(self, u0, u1, v0, v1, d, slot, l="b", rnd=0.0, uv=None):
        a, b, c, e = uv or (0, 1, 0, 1)
        self.g.poly([self.P(u0, v0, d), self.P(u1, v0, d), self.P(u1, v1, d), self.P(u0, v1, d)], slot, self.n, l, rnd,
                    [(a, c), (b, c), (b, e), (a, e)])

    def box(self, u0, u1, v0, v1, d0, d1, slot, l="b", back=False, rnd=0.0, skip=()):
        self.used.append((u0, u1, v0, v1, d1))
        U, W, D = (u0, u1), (v0, v1), (d0, d1)
        c = [[[self.P(U[i], W[j], D[k]) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)]
        self.g.hexa(c, slot, l, tuple(skip) + (() if back else ("z0",)), rnd)

    def zone(self, v, slot):
        """Od wysokości v w górę ściana ma inny materiał."""
        self.bands.append((v, slot))

    def clear(self, u0, u1, v0, v1, d=.012):
        """Czy na ścianie nic w tym prostokącie nie wystaje ponad d (okna, listwy, słupy, sąsiednie skrzydło)."""
        if u0 < -self.w / 2 or u1 > self.w / 2:
            return False
        return not any(a < u1 and b > u0 and c < v1 and e > v0 for a, b, c, e in self.holes) \
            and not any(k > d and a < u1 and b > u0 and c < v1 and e > v0 for a, b, c, e, k in self.used) \
            and not any(m[0] < p[0] < m[1] and m[2] < p[1] < m[3] and m[4] < p[2] < m[5]
                        for m in self.g.masses for u in (u0, u1) for p in (self.P(u, (v0 + v1) / 2, .06),))

    def settle(self):
        """Okiennice przycięte do wolnego miejsca (obie tak samo; gdy zostaje mniej niż pół, okno jest bez nich), lampa i dzwonek
        obok drzwi z tej strony, gdzie nic nie zasłania ściany, a jak nigdzie - na listwie przy drzwiach."""
        for u, v, w, h, trim, want, slot in self.shuts:
            wide = want
            for q in self.shuts:                       # sąsiednie okna dzielą się miejscem po równo
                gap = (abs(q[0] - u) - (q[2] + w) / 2 - q[4] - trim) / 2 - .04
                if q[0] != u and q[1] < v + h and q[1] + q[3] > v and gap > want * .5:
                    wide = min(wide, gap)
            for s in (-1, 1):
                a = u + s * (w / 2 + trim + .075)      # za parapetem
                while wide > want * .5 and not self.clear(*sorted((a, a + s * (wide + .02))), v + .005, v + h):
                    wide -= .02
            if wide <= want * .5:
                continue
            for s in (-1, 1):
                a, b = sorted((u + s * (w / 2 + trim + .012), u + s * (w / 2 + trim + .012 + wide)))
                self.box(a, b, v + .005, v + h + .02, 0, .045, slot)
                for q in (.25, .5, .75):
                    self.box(a + .05, b - .05, v + h * q - .03, v + h * q + .03, .045, .065, slot, "d")
        for what, u0, u1, v, sur in self.byes:
            r, y0, y1, far = (.05, v + 1.13, v + 1.29, .27) if what == "dzwonek" else (.10, v + 1.68, v + 2.05, .29)
            spots = [(u1 + far, 0), (u0 - far, 0), (u1 + far + .3, 0), (u0 - far - .3, 0)]
            c, d = next((q for q in spots if self.clear(q[0] - r, q[0] + r, y0, y1)), (u1 + .08, .07) if sur else spots[0])
            if what == "dzwonek":
                self.box(c - .03, c + .03, v + 1.15, v + 1.27, d, d + .025, "metal_light", "d")
                self.box(c - .015, c + .015, v + 1.18, v + 1.21, d + .025, d + .032, "black", "d")
            else:
                self.box(c - .07, c + .07, v + 1.75, v + 2.0, d, d + .14, "metal_dark", "d")
                self.box(c - .05, c + .05, v + 1.7, v + 1.9, d + .03, d + .15, "lamp", "d")
                self.box(c - .09, c + .09, v + 2.0, v + 2.03, d, d + .18, "metal_dark", "d")
        self.shuts, self.byes = [], []

    def emit(self):
        if self.off:
            return
        h = self.w / 2
        us = sorted({-h, h} | {min(max(x, -h), h) for o in self.holes for x in o[:2]})
        vs = sorted({self.y0, self.top, self.y1} | {x for o in self.holes for x in o[2:4]} | {b[0] for b in self.bands})
        for v0, v1 in zip(vs, vs[1:]):
            if v1 - v0 < 1e-6:
                continue
            vm = (v0 + v1) / 2
            slot = self.slot
            for b in sorted(self.bands):
                slot = b[1] if vm > b[0] else slot
            run = None
            for u0, u1 in list(zip(us, us[1:])) + [(None, None)]:
                full = u0 is not None and not any(o[0] < (u0 + u1) / 2 < o[1] and o[2] < vm < o[3] for o in self.holes)
                if full:
                    run = [run[0], u1] if run else [u0, u1]
                elif run:
                    q = [(run[0], v0), (run[1], v0), (run[1], v1), (run[0], v1)]
                    if self.clip:
                        q = clip_poly(q, self.clip)
                    if len(q) > 2:
                        self.g.poly([self.P(a, b) for a, b in q], slot, self.n)
                    run = None

    # --- otwory ---
    def hole(self, u0, u1, v0, v1, dep, slot=None, floor=True):
        self.holes.append((u0, u1, v0, v1))
        s = slot or "trim"
        c = self.P((u0 + u1) / 2, (v0 + v1) / 2)
        for a, b in (((u0, v0), (u0, v1)), ((u1, v0), (u1, v1)), ((u0, v1), (u1, v1)), ((u0, v0), (u1, v0))):
            if not floor and a[1] == b[1] == v0:
                continue
            q = [self.P(*a), self.P(*b), self.P(*b, -dep), self.P(*a, -dep)]
            self.g.poly(q, s, c - (q[0] + q[1]) / 2)

    def frame(self, u0, u1, v0, v1, d, t, th, slot, nx=1, ny=1, l="b", bottom=True):
        """Rama ze szprosami: front + boki do środka."""
        self.box(u0, u0 + t, v0, v1, d, d + th, slot, l, skip=("x0", "y0", "y1"))
        self.box(u1 - t, u1, v0, v1, d, d + th, slot, l, skip=("x1", "y0", "y1"))
        self.box(u0 + t, u1 - t, v1 - t, v1, d, d + th, slot, l, skip=("x0", "x1", "y1"))
        if bottom:
            self.box(u0 + t, u1 - t, v0, v0 + t, d, d + th, slot, l, skip=("x0", "x1", "y0"))
        m = t * .75
        for i in range(1, nx):
            u = u0 + (u1 - u0) * i / nx
            self.box(u - m / 2, u + m / 2, v0 + t, v1 - t, d, d + th * .8, slot, l, skip=("y0", "y1"))
        ys = ny if isinstance(ny, (list, tuple)) else [i / ny for i in range(1, ny)]
        for q in ys:
            v = v0 + (v1 - v0) * q
            self.box(u0 + t, u1 - t, v - m / 2, v + m / 2, d, d + th * .8, slot, l, skip=("x0", "x1"))

    def win(self, u, v, w, h, fr="frame_white", nx=2, ny=1, sill="trim", sur=None, sw=.12, lint=None, arch=False,
            shut=None, glass="glass", dep=.16, t=.07, rev=None, extra=None, flush=False):
        u0, u1, v1 = u - w / 2, u + w / 2, v + h
        rnd = self.g.rng.random()
        if flush:   # okno nabite na ścianę (szczyty, małe okienka)
            dep = -.02 - max([k for a, b, c, e, k in self.used if k < .2 and a <= u0 and b >= u1 and c <= v + .01 and e >= v1 - .01], default=0)
        else:
            self.hole(u0, u1, v, v1, dep, rev or "trim")
        self.quad(u0, u1, v, v1, -dep, glass, rnd=rnd)
        self.frame(u0, u1, v, v1, -dep, t, .05, fr, nx, ny)
        if arch:   # łuk: wypełnienie narożników nad oknem
            r, n = w / 2, 8
            for s in (-1, 1):
                pts = [(u + s * r * math.cos(a), v1 - r * arch + r * arch * math.sin(a)) for a in np.linspace(0, math.pi / 2, n + 1)]
                for a, b in zip(pts, pts[1:]):
                    self.g.poly([self.P(u + s * r, v1), self.P(*a), self.P(*b)], self.slot, self.n)
                    self.g.poly([self.P(*a), self.P(*b), self.P(*b, -dep), self.P(*a, -dep)], rev or "trim", self.P(u, v) - self.P(*a))
                if sur:
                    for a, b in zip(pts, pts[1:]):
                        k = lambda p: (u + (p[0] - u) * (1 + sw / r), v1 - r * arch + (p[1] - v1 + r * arch) * (1 + sw / (r * arch)))
                        self.g.poly([self.P(*a, .05), self.P(*b, .05), self.P(*k(b), .05), self.P(*k(a), .05)], sur, self.n)
        if sill:
            self.box(u0 - .07, u1 + .07, v - .07, v, -dep if not flush else 0, .09, sill)
        if sur:
            top = v1 - (w / 2 * arch if arch else 0)
            self.box(u0 - sw, u0, v, top, 0, .05, sur, skip=("y0",))
            self.box(u1, u1 + sw, v, top, 0, .05, sur, skip=("y0",))
            if not arch:
                self.box(u0 - sw, u1 + sw, v1, v1 + sw, 0, .05, sur)
        if lint == "corn":      # gzymsik nadokienny
            self.box(u0 - .2, u1 + .2, v1 + .2, v1 + .3, 0, .18, "trim")
            self.box(u0 - .12, u1 + .12, v1 + .12, v1 + .2, 0, .1, "trim", "d")
        elif lint == "tri":     # trójkątny naczółek
            self.box(u0 - .2, u1 + .2, v1 + .16, v1 + .24, 0, .18, "trim")
            q = [(u0 - .2, v1 + .24), (u1 + .2, v1 + .24), (u, v1 + .62)]
            self.g.poly([self.P(a, b, .16) for a, b in q], "trim", self.n)
            for i in (1, 2):
                a, b = q[i], q[(i + 1) % 3]
                self.g.poly([self.P(*a), self.P(*b), self.P(*b, .16), self.P(*a, .16)], "trim", self.P(*a) + self.P(*b) - 2 * self.P(u, v1 + .3))
        elif lint:              # proste nadproże z materiału
            self.box(u0 - .12, u1 + .12, v1, v1 + .22, 0, .03, lint)
        if shut:
            self.shuts.append((u, v, w, h, sw if sur else 0, w * .45, shut))
        if extra == "ac":
            self.box(u0 + .1, u0 + .95, v - .72, v - .12, .06, .42, "metal_light", "d", back=True)
            c = self.P(u0 + .45, v - .42, .43)
            self.box(u0 + .22, u0 + .68, v - .65, v - .19, .42, .43, "metal_dark", "d")
        elif extra == "box":    # skrzynka z kwiatami
            self.box(u0, u1, v - .02, v + .2, .1, .32, "terracotta", "d", back=True)
            self.greens(u0 + .04, u1 - .04, v + .18, .21, .20, 1.0)
            for c in (u0 + .15, u1 - .15):
                self.g.beam(self.P(c, v - .22, .02), self.P(c, v - .02, .30), .025, "metal_dark")

    def greens(self, u0, u1, v, d, h, bloom=1.0):
        """Rośliny w skrzynce: pęk wygiętych liści i kwiaty (bez tekstury, kilkadziesiąt trójkątów)."""
        r = self.g.rng
        for i in range(int((u1 - u0) / .035)):
            p = self.P(r.uniform(u0, u1), v, d + r.uniform(-.07, .07))
            a = r.random() * math.tau
            o = (self.u * math.cos(a) + self.n * math.sin(a))
            k = h * r.uniform(.55, 1.1)
            s = np.cross(o, V(0, 1, 0)) * r.uniform(.025, .045)
            m, t = p + o * k * .35 + V(0, k * .65, 0), p + o * k * .85 + V(0, k * r.uniform(.45, .95), 0)
            for w in (1, -1):
                self.g.poly([p, m + s, t, m - s], "grass", o * w + V(0, .3 * w, 0), "d", r.random(), [(.35, 0), (.8, 0), (1, 0), (.8, 0)], normals=[V(0, .8, 0) + self.n * .6] * 4)
        for i in range(int((u1 - u0) / .13 * bloom)):
            p = self.P(r.uniform(u0, u1), v + h * r.uniform(.6, 1.05), d + r.uniform(-.05, .12))
            c, q = r.random(), .05
            f = self.n * .7 + V(0, .7, 0)
            s, a0 = np.cross(f, self.u), r.random()
            ring = [p + (self.u * math.cos(a) + s * math.sin(a)) * q * (1 if j % 2 else .55) + f * .015 for j, a in enumerate(np.arange(10) * math.tau / 10 + a0)]
            self.g.poly(ring, "flower", f, "d", c)
            self.g.poly([p + (self.u * math.cos(a) + s * math.sin(a)) * .016 + f * .022 for a in np.arange(4) * math.tau / 4], "yellow", f, "d")

    def row(self, n, v, w, h, m=0.0, u0=None, u1=None, skip=(), **k):
        """n okien równo rozłożonych; zwraca ich środki."""
        a = -self.w / 2 + m if u0 is None else u0
        b = self.w / 2 - m if u1 is None else u1
        c = [a + (b - a) * (i + .5) / n for i in range(n)]
        for i, u in enumerate(c):
            if i not in skip:
                self.win(u, v, w, h, **k)
        return c

    def reg(self, u, w, garage, h, d=0.0):
        if self.n[2] < -.5:
            p = self.P(u, 0, d)
            self.g.open.append([round(float(p[0]), 3), round(w, 3), garage, round(float(p[2]), 3), h])

    def door(self, u, w=1.0, h=2.15, v=.0, slot="door", light=0.0, side=0.0, dep=.18, fr="frame_white", glazed=False, lamp=True, reg=True, sur=None, canopy=None, rev=None):
        """Drzwi wejściowe; light = wysokość naświetla nad drzwiami, side = szerokość bocznej szyby."""
        u0, u1 = u - w / 2 - .06, u + w / 2 + .06 + side
        v1 = v + h + .06 + light
        rnd = self.g.rng.random()
        self.hole(u0, u1, v, v1, dep, rev or "trim")
        self.quad(u0, u1, v, v1, -dep, "glass", rnd=rnd)
        self.frame(u0, u1, v, v1, -dep, .06, .06, fr, bottom=False)
        a, b, t = u - w / 2, u + w / 2, v + h
        if glazed:
            self.frame(a, b, v, t, -dep, .1, .05, slot, 1, [.35])
        else:
            self.box(a, b, v, t, -dep, -dep + .04, slot, rnd=rnd)
            for q0, q1 in ((.08, .42), (.5, .92)):
                self.box(a + w * .17, b - w * .17, v + h * q0, v + h * q1, -dep + .04, -dep + .055, slot, "d")
            pane = self.g.rng.random() < .5
            if pane:
                self.quad(a + w * .3, b - w * .3, v + h * .6, v + h * .86, -dep + .06, "glass", rnd=rnd)
                self.frame(a + w * .3 - .03, b - w * .3 + .03, v + h * .6 - .03, v + h * .86 + .03, -dep + .055, .035, .02, slot)
        if side:
            self.box(b, b + .07, v, t, -dep, -dep + .06, fr)
        if light:
            self.box(u0, u1, t, t + .06, -dep, -dep + .06, fr)
        self.box(b - .16, b - .11, v + .95, v + 1.15, -dep + .04, -dep + .11, "metal_light", "d")
        self.box(b - .175, b - .095, v + .88, v + 1.2, -dep + .04, -dep + .052, "metal_dark", "d")     # szyld klamki
        if not glazed:
            self.box(a + .06, b - .06, v + .02, v + .2, -dep + .04, -dep + .05, "metal_light", "d")   # blacha dolna
            if slot != "metal_dark":
                self.box(u - .16, u + .16, v + 1.0, v + 1.07, -dep + .055, -dep + .066, "metal_light", "d")   # wrzutka na listy
                if not pane:     # wizjer; w szybce by wisiał w powietrzu
                    self.box(u - .02, u + .02, v + 1.52, v + 1.56, -dep + .055, -dep + .07, "metal_light", "d")
        for q in (.2, .5, .85):      # zawiasy
            self.box(a - .015, a + .02, v + h * q, v + h * q + .1, -dep + .04, -dep + .06, "metal_light", "d")
        if v < .4:       # wycieraczka, numer, dzwonek
            self.box(a, b, v + .0, v + .035 if v > .1 else .035, .10, .62, "rubber", "d")
        self.byes.append(("dzwonek", u0, u1, v, bool(sur)))
        self.box(u0 - .05, u1 + .05, v - .02, v + .02, -dep, .06, "concrete")
        if sur:
            self.box(u0 - .16, u0, v, v1, 0, .07, sur)
            self.box(u1, u1 + .16, v, v1, 0, .07, sur)
            self.box(u0 - .24, u1 + .24, v1, v1 + .2, 0, .14, sur)
        if canopy:
            self.box(u0 - .25, u1 + .25, v1 + .15, v1 + .27, 0, 1.0, canopy, back=True)
            for s in (u0 - .1, u1 + .1):
                self.g.beam(self.P(s, v1 + .9, .02), self.P(s, v1 + .27, .85), .035, "metal_dark")
        if lamp:
            self.byes.append(("lampa", u0, u1, v, bool(sur)))
        if reg and v < .8:
            self.reg(u, w, False, h)

    def garage(self, u, w=2.6, h=2.25, slot="garage", reg=True, dep=.2, sur="trim", glaze=False):
        self.hole(u - w / 2, u + w / 2, 0, h, dep, sur, floor=False)
        self.quad(u - w / 2, u + w / 2, 0, h, -dep, slot)
        self.box(u - w / 2 - .1, u - w / 2, 0, h + .1, 0, .03, sur, "d")
        self.box(u + w / 2, u + w / 2 + .1, 0, h + .1, 0, .03, sur, "d")
        self.box(u - w / 2, u + w / 2, h, h + .1, 0, .03, sur, "d")
        self.box(u - .15, u + .15, .9, .95, -dep, -dep + .05, "metal_light", "d")
        self.box(u - w / 2, u + w / 2, 0, .05, -dep, -dep + .03, "rubber", "d")
        self.box(u - w / 2 - .05, u + w / 2 + .05, 0, .025, -dep, .35, "concrete", "d")
        for s in (-1, 1):       # prowadnice i odboje
            self.box(*sorted((u + s * w / 2, u + s * (w / 2 - .05))), 0, h, -dep, -dep + .05, "metal_light", "d")
        self.box(u - .10, u + .10, h + .16, h + .28, 0, .10, "lamp", "d")
        self.box(u - .13, u + .13, h + .28, h + .31, 0, .15, "metal_dark", "d")
        if glaze:
            n = max(2, int(w / .7))
            for i in range(n):
                c = u - w / 2 + w * (i + .5) / n
                self.quad(c - w / n * .36, c + w / n * .36, h * .62, h * .74, -dep + .01, "glass", rnd=.3)
        if reg:
            self.reg(u, w, True, h)

    def shop(self, u0, u1, h=2.9, door=0.5, fr="frame_dark", awning=False, base="stone", sign=True, sign_slot="sign", sh=.62, dep=.25, tall=None):
        """Witryna: cokół, duże szyby, drzwi (door = położenie 0..1), szyld, markiza."""
        w = u1 - u0
        self.hole(u0, u1, .0, h, dep, fr)
        du = u0 + .7 + (w - 1.4) * door
        self.quad(u0, u1, .0, h, -dep, "glass_shop", rnd=self.g.rng.random(), uv=(0, w / 3.0, 0, 1))
        self.frame(u0, u1, .0, h, -dep, .09, .09, fr, bottom=False)
        for a, b in ((u0 + .09, du - .55), (du + .55, u1 - .09)):
            if b - a < .25:
                continue
            self.box(a, b, 0, .42, -dep, -dep + .12, base)
            n = max(1, round((b - a) / 1.9))
            for i in range(1, n):
                c = a + (b - a) * i / n
                self.box(c - .035, c + .035, .42, h - .09, -dep, -dep + .07, fr, skip=("y0", "y1"))
        for s in (-1, 1):
            self.box(du + s * .55 - .05, du + s * .55 + .05, 0, h, -dep, -dep + .1, fr, skip=("y0", "y1"))
        self.box(u0 + .09, u1 - .09, 2.2, 2.28, -dep, -dep + .08, fr)
        self.frame(du - .5, du + .5, .03, 2.2, -dep + .005, .1, .05, "door", 1, [.4])
        self.box(du + .3, du + .35, .8, 1.5, -dep + .05, -dep + .12, "metal_light", "d")
        self.box(du - .5, du + .5, .0, .03, -dep, .35, "rubber", "d")                              # wycieraczka
        self.box(du - .32, du - .06, 1.45, 1.62, -dep + .01, -dep + .02, ["red", "blue", "white"][self.g.rng.randrange(3)], "d")   # tabliczka godzin
        self.box(du - .30, du - .08, 1.50, 1.53, -dep + .02, -dep + .023, "white", "d")
        self.box(u0 + .09, u1 - .09, h - .30, h - .09, -dep, -dep + .06, fr, "d")                  # kaseta rolety
        for i in range(max(1, int(w / 1.6))):
            c = u0 + w * (i + .5) / max(1, int(w / 1.6))
            self.box(c - .25, c + .25, h - .27, h - .12, -dep + .06, -dep + .066, "metal_dark", "d")
        for s, (a, b) in zip((-1, 1), ((u0 + .12, du - .6), (du + .6, u1 - .12))):
            if b - a > .9:       # plakaty na szybie
                c = a + (b - a) * self.g.rng.uniform(.25, .75)
                self.quad(c - .23, c + .23, .62, 1.31, -dep + .02, "poster", "d", self.g.rng.random())
        self.reg(du, 1.0, False, 2.2)
        if sign:
            self.sign((u0 + u1) / 2, h + .12, sh, sign_slot, maxw=w)
        if awning:
            y, o = h + .06, 1.05
            a, b = u0 - .05, u1 + .05
            T = [self.P(a, y, .02), self.P(b, y, .02), self.P(b, y - .5, o), self.P(a, y - .5, o)]
            uv = [(a, 0), (b, 0), (b, 1), (a, 1)]
            self.g.poly(T, "awning", V(0, 1, 0), uv2=uv)
            self.g.poly(T, "awning", V(0, -1, 0), uv2=uv)
            for s in (-1, 1):
                self.g.poly([T[3], T[2], T[2] - V(0, .22, 0), T[3] - V(0, .22, 0)], "awning", self.n * s, uv2=[(a, 0), (b, 0), (b, 1), (a, 1)])
            for c in (a + .05, b - .05):
                self.g.beam(self.P(c, y - .75, .02), self.P(c, y - .52, o - .05), .03, "metal_dark")
            self.box(a, b, y - .04, y + .005, 0, .14, "metal_light", "d")

    def sign(self, u, v, h, slot="sign", maxw=99.0, rnd=None):
        """Szyld 8:1 z atlasu (napis losuje gra) z podświetleniem."""
        w = min(h * 8, maxw)
        h = w / 8
        self.box(u - w / 2 - .05, u + w / 2 + .05, v - .05, v + h + .05, 0, .1, "metal_dark")
        self.quad(u - w / 2, u + w / 2, v, v + h, .105, slot, rnd=self.g.rng.random() if rnd is None else rnd)
        self.used.append((u - w / 2 - .05, u + w / 2 + .05, v - .05, v + h + .22, .5))      # żadna lampa ani skrzynka nie zasłoni napisu
        for s in (-.3, .3):
            self.g.beam(self.P(u + w * s, v + h + .05, .05), self.P(u + w * s, v + h + .22, .4), .03, "metal_dark")
            self.box(u + w * s - .14, u + w * s + .14, v + h + .14, v + h + .2, .33, .47, "lamp", "d", back=True)

    def poster(self, u, v, h, rnd=None):
        w = h * 2 / 3
        q = (w / 2 + .08, v - .08, v + h + .08)      # jak w tym miejscu jest okno albo słup, wisi obok
        u = next((u + s * i * .1 for i in range(int(self.w * 10)) for s in (-1, 1) if self.clear(u + s * i * .1 - q[0], u + s * i * .1 + q[0], q[1], q[2])), u)
        self.box(u - w / 2 - .06, u + w / 2 + .06, v - .06, v + h + .06, 0, .06, "metal_dark")
        self.quad(u - w / 2, u + w / 2, v, v + h, .065, "poster", rnd=self.g.rng.random() if rnd is None else rnd)

    def balcony(self, u, v, w, dep=1.1, rail="bars", slab="concrete", panel="plaster2", door=True, fr="frame_white", junk=False, h=1.05, brackets=False, side=0.9):
        """Balkon z drzwiami balkonowymi; v = poziom podłogi."""
        a, b = u - w / 2, u + w / 2
        self.box(a, b, v - .16, v, 0, dep, slab)
        if rail == "solid":
            t = .07
            self.box(a, b, v, v + h, dep - t, dep, panel, back=True)
            self.box(a, a + t, v, v + h, 0, dep - t, panel, back=True)
            self.box(b - t, b, v, v + h, 0, dep - t, panel, back=True)
        else:
            q = [self.P(a + .04, v, 0), self.P(a + .04, v, dep - .05), self.P(b - .04, v, dep - .05), self.P(b - .04, v, 0)]
            for i in range(3):
                self.g.rail(q[i], q[i + 1], h, rail)
        if brackets:
            for c in (a + .2, b - .2):
                self.box(c - .07, c + .07, v - .5, v - .16, 0, .35, "trim")
                self.box(c - .07, c + .07, v - .3, v - .16, .35, .7, "trim")
        if door:
            self.win(u, v + .03, 1.5, 2.2, fr, 2, [.35], sill=None)
        if junk:
            r = self.g.rng
            k = r.randrange(4)
            if k == 0:      # pranie
                self.g.beam(self.P(a + .1, v + 1.9, dep - .2), self.P(b - .1, v + 1.9, dep - .2), .015, "white")
                for i in range(int((w - .4) / .5)):
                    c = a + .4 + i * .5
                    self.box(c - .19, c + .19, v + 1.9 - .4 - r.random() * .3, v + 1.9, dep - .21, dep - .19, "cloth", "d", back=True, rnd=r.random())
            elif k == 1:    # rośliny
                for i in range(3):
                    c = a + .3 + i * (w - .6) / 2
                    self.box(c - .13, c + .13, v + h, v + h + .2, dep - .2, dep + .02, "terracotta", "d", back=True)
                    self.greens(c - .12, c + .12, v + h + .18, dep - .09, .34, .5)
            elif k == 2:
                self.g.dish(self.P(b - .3, v + h + .3, dep + .1), self.n + self.u * .5 + V(0, .5, 0))
            else:           # rower / szafka
                self.box(a + .15, a + .85, v, v + 1.3, .05, .45, "wood", "d", back=True)

    def band(self, v, h, d, slot="trim", ext=True, u0=None, u1=None):
        """Gzyms / pas wzdłuż elewacji; ext - dłuższy o wysunięcie (domyka narożniki)."""
        e = d if ext else 0
        self.box((-self.w / 2 - e) if u0 is None else u0, (self.w / 2 + e) if u1 is None else u1, v, v + h, 0, d, slot)

    def dentils(self, v, n=None, d=.22, h=.16):
        n = n or int(self.w / .45)
        for i in range(n):
            u = -self.w / 2 + self.w * (i + .5) / n
            self.box(u - .08, u + .08, v, v + h, 0, d, "trim", "d")

    def pilasters(self, us, v0, v1, w=.4, d=.1, slot="trim", cap=True):
        for u in us:
            self.box(u - w / 2, u + w / 2, v0, v1, 0, d, slot, skip=("y0",))
            if cap:
                self.box(u - w / 2 - .07, u + w / 2 + .07, v1 - .22, v1, 0, d + .07, slot)
                self.box(u - w / 2 - .06, u + w / 2 + .06, v0, v0 + .3, 0, d + .05, slot, skip=("y0",))

    def pipe(self, u, v0, v1, slot="zinc", neck=0.0):
        F.rainpipe(self, u, v0, v1, slot, neck)

    def plinth(self, h=.45, d=.05, slot="stone", gaps=()):
        """Cokół z przerwami [(u0, u1)]."""
        a = -self.w / 2 - d
        for g0, g1 in sorted(gaps) + [(self.w / 2 + d, 0)]:
            if g0 - a > .05:
                self.box(a, g0, 0, h, 0, d, slot, skip=("y0",))
            a = g1

    def meter(self, u):
        """Skrzynka gazowa i licznik prądu."""
        self.late.append(u)

    def free(self, u0, u1, v0, v1, d=0.0):
        """Czy prostokąt nie zachodzi na okna, gzymsy, rury (wysunięte ponad d) ani sąsiednie skrzydło."""
        for a, b, c, e in self.holes:
            if a < u1 and b > u0 and c < v1 and e > v0:
                return False
        for a, b, c, e, k in self.used:
            if (k > d or b - a < 1.6 and k > .015) and a < u1 and b > u0 and c < v1 and e > v0:
                return False
        for a in (u0, (u0 + u1) / 2, u1):
            for b in (v0 + .1, (v0 + v1) / 2, v1):
                p = self.P(a, b, .3)
                if any(m[0] < p[0] < m[1] and m[2] < p[1] < m[3] and m[4] < p[2] < m[5] for m in self.g.masses):
                    return False
        return True

    def escape(self, u, floors, w=2.6, d=1.1):
        """Schody pożarowe zygzakiem; floors = poziomy podestów."""
        a, b = u - w / 2, u + w / 2
        for i, v in enumerate(floors):
            self.box(a, b, v - .06, v, .02, d, "metal_dark", "b", back=True)
            q = [self.P(a, v, .05), self.P(a, v, d), self.P(b, v, d), self.P(b, v, .05)]
            for j in range(3):
                self.g.rail(q[j], q[j + 1], 1.0)
            if i + 1 < len(floors):
                s = 1 if i % 2 else -1
                p0, p1 = self.P(u - s * w * .38, v, d * .55), self.P(u + s * w * .38, floors[i + 1], d * .55)
                for o in (-.28, .28):
                    self.g.beam(p0 + self.n * o, p1 + self.n * o, .07, "metal_dark", "b")
                n = 9
                for k in range(1, n):
                    c = p0 + (p1 - p0) * k / n
                    self.g.beam(c - self.n * .28, c + self.n * .28, .06, "metal_dark")
        self.g.beam(self.P(b - .3, floors[0], d - .1), self.P(b - .3, 2.4, d - .1), .05, "metal_dark")
        self.g.beam(self.P(b - .7, floors[0], d - .1), self.P(b - .7, 2.4, d - .1), .05, "metal_dark")
        for v in np.arange(2.5, floors[0], .3):
            self.g.beam(self.P(b - .7, v, d - .1), self.P(b - .3, v, d - .1), .03, "metal_dark")

    # --- drobiazgi na ścianach ---
    def ladder(self, u, v0, v1, d=.2, cage=True):
        F.ladder(self, u, v0, v1, d, cage)

    def grille(self, u, v, w, h, slot="metal_light"):
        F.grille(self, u, v, w, h, slot)

    def quoins(self, v0, v1, w=.42, d=.05, slot="trim"):
        """Boniowane narożniki."""
        n = max(2, round((v1 - v0) / .42))
        k = (v1 - v0) / n
        for i in range(n):
            b = w if i % 2 else w * .68
            for s in (-1, 1):
                a, c = sorted((s * self.w / 2 + s * d, s * (self.w / 2 - b)))
                self.box(a, c, v0 + k * i + .02, v0 + k * (i + 1) - .02, 0, d, slot)

    def mural(self, u, v, h):
        """Stara reklama malowana na ścianie."""
        w = h * 2 / 3
        self.quad(u - w / 2, u + w / 2, v, v + h, .012, "poster", rnd=self.g.rng.random())
        self.used.append((u - w / 2, u + w / 2, v, v + h, .1))

    def ac(self, u, v):
        F.ac(self, u, v)

    def wall_lamp(self, u, v):
        F.lamp(self, u, v)


# nazwa: (szerokość, wysokość całej instalacji razem z podejściami, najniżej, najwyżej); wysokość 0 = pod sam dach
ITEMS = {
    "ac": (1.15, 1.0, 2.1, 9.0), "kratka": (.5, .34, .5, 7.0), "zaluzja": (1.1, .8, 1.9, 6.0), "lampa": (.45, .5, 2.6, 3.6),
    "prad": (.62, 3.1, 0, 0), "gaz": (.62, 1.5, 0, 0), "kran": (.8, 1.05, 0, 0), "beczka": (.75, 1.5, 0, 0),
    "pompa": (1.3, 1.1, 0, 0), "drewno": (1.7, 1.25, 0, 0), "narzedzia": (.9, 1.75, 0, 0),
    "mural": (2.9, 4.2, 2.4, 5.5), "drabina": (.9, 0, 0, 0), "hydrant": (1.0, 1.7, 0, 0), "tablica": (.55, .5, 1.45, 1.6), "butle": (1.1, 2.15, 0, 0),
    "beczki": (1.3, .95, 0, 0), "krata": (.9, .5, .02, .02), "szafa": (1.05, 0, 0, 0), "wyrzut": (.55, 0, 0, 0), "lawka": (1.6, .95, 0, 0),
    "kosze": (1.35, 1.15, 0, 0), "kamera": (.95, .5, 2.6, 3.3), "alarm": (.4, .4, 2.7, 3.6),
}
SETS = {
    "sub": ["prad", "gaz", "beczka", "pompa", "kran", "kratka", "narzedzia", "drewno", "lawka", "alarm", "kratka"],
    "com": ["prad", "wyrzut", "ac", "kosze", "gaz", "mural", "kamera", "ac", "kratka", "krata", "tablica", "ac", "lampa"],
    "ind": ["szafa", "drabina", "hydrant", "wyrzut", "zaluzja", "butle", "tablica", "beczki", "kamera", "lampa", "zaluzja", "ac"],
}


def clutter(f, style, rng):
    """Dokłada instalacje w wolnych miejscach ściany; każda jest kompletna (skąd - dokąd)."""
    g = f.g
    keep, g.rng = g.rng, rng
    names = SETS[style][:]
    for u in f.late:             # liczniki z projektu budynku
        for a, name in ((u - .3, "gaz"), (u + .45, "prad")):
            w, h, _, _ = ITEMS[name]
            for q in (0, .3, -.3, .6, -.6, 1, -1, 1.5, -1.5, 2, -2):
                if abs(a + q) < f.w / 2 - w / 2 - .1 and f.free(a + q - w / 2, a + q + w / 2, 0, 1.9 if name == "prad" else h, .1):
                    _put(f, name, a + q, 0, w, h, rng)
                    f.used.append((a + q - w / 2, a + q + w / 2, 0, h, .5))
                    break
            names.remove(name) if name in names else None
    if rng.random() < .5:
        names = names[:2] + names[:1:-1]
    left = max(2, int(f.w / 2.1))
    for name in names:
        if left <= 0:
            break
        w, h, lo, hi = ITEMS[name]
        top = f.y1 - .25
        full = h == 0
        if full:
            h = top - .1
        if name == "ac" and style == "com":
            hi = top - h
        if name == "beczka" and not f.pipes or name == "wyrzut" and f.y1 < 3.4 or name == "szafa" and f.y1 < 3.2 or lo + h > top + (.3 if full else 0):
            continue
        for k in range(16):
            u = rng.uniform(-f.w / 2 + w / 2 + .15, f.w / 2 - w / 2 - .15)
            if name == "beczka":     # zawsze obok rury spustowej
                pu = f.pipes[k % len(f.pipes)][0]
                u = pu + (.56 if (k // 2) % 2 else -.56)
                if abs(u) > f.w / 2 - .4:
                    continue
            v = rng.uniform(lo, max(lo, min(hi, top - h)))
            a, b = u - w / 2 - .06, u + w / 2 + .06
            if name == "beczka":
                a, b = (a, pu - .1) if u < pu else (pu + .1, b)
            if name == "wyrzut":
                ok = f.free(a, b, 2.45, h, 0) and f.free(a, b, 0, 1.2, .3)
            elif name == "szafa":
                ok = f.free(a, b, 0, 1.95, .1) and f.free(u - .25, u + .25, 1.8, h, 0)
            else:
                ok = f.free(a, b, v, v + h, 0 if full else .1)
            if ok:
                _put(f, name, u, v, w, h, rng)
                f.used.append((a, b, v, v + h, .5))
                left -= 1
                break
    g.rng = keep


def _put(f, name, u, v, w, h, r):
    g, P = f.g, f.P
    if name == "ac":
        F.ac(f, u - .1, v + .36)
    elif name == "kratka":
        F.grille(f, u, v, .4, .28, "white")
    elif name == "zaluzja":
        F.grille(f, u, v, 1.0, .75, "metal_dark")
    elif name == "lampa":
        F.lamp(f, u, v + .2)
    elif name == "prad":           # lampa nad licznikiem tylko tam, gdzie nie zasłoni okna
        light = f.y1 > 3.3 and f.free(u - .2, u + .4, 1.7, 3.2, .1)
        F.power(f, u, .75 if f.late else .95, light)
    elif name == "gaz":
        F.gas(f, u)
    elif name == "wyrzut":
        F.duct(f, u, f.y1)
    elif name == "kran":
        F.hose(f, u, .85)
    elif name == "beczka":
        F.barrel(f, u, min(f.pipes, key=lambda p: abs(p[0] - u))[0])
    elif name == "pompa":
        F.heatpump(f, u - .1)
    elif name == "szafa":
        F.switchgear(f, u, f.y1)
    elif name == "hydrant":
        F.hydrant(f, u + .1)
    elif name == "butle":
        F.bottles(f, u)
    elif name == "beczki":
        F.drums(f, u)
    elif name == "kosze":
        F.bins(f, u, r)
    elif name == "krata":
        F.cellar(f, u, v)
    elif name == "kamera":
        F.camera(f, u - .2, v + .3)
    elif name == "alarm":
        F.alarm(f, u, v)
    elif name == "tablica":
        F.plate(f, u, v, r.choice(["voltage", "clear", "nofun", "couch", "dave"]))
    elif name == "drabina":
        F.ladder(f, u, .35, f.y1)
    elif name == "mural":
        f.mural(u, v, 4.1)
    elif name == "drewno":         # sąg drewna pod daszkiem
        for s in (-.8, .8):
            f.box(u + s - .04, u + s + .04, 0, 1.15, .1, .5, "wood_dark", "d", back=True)
        f.box(u - .92, u + .92, 1.15, 1.2, 0, .62, "wood_dark", "d", back=True)
        for i in range(8):
            for k in range(6):
                a, b, q = u - .68 + i * .19 + (k % 2) * .05, .09 + k * .17, r.uniform(.07, .09)
                g.poly([P(a + math.cos(t) * q, b + math.sin(t) * q, .46 + r.random() * .04) for t in np.arange(6) * math.tau / 6], "wood", f.n, "d", r.random())
        f.box(u - .76, u + .76, 0, 1.1, .1, .42, "wood_dark", "d", back=True)
    elif name == "narzedzia":      # łopata, grabie i miotła oparte o ścianę
        for i, (a, s) in enumerate(((-.3, "metal_light"), (.0, "metal_dark"), (.3, "yellow"))):
            g.beam(P(u + a, .05, .32), P(u + a * .8, 1.45 + .1 * i, .04), .03, "wood")
            if i == 0:
                f.box(u + a - .1, u + a + .1, 0, .3, .28, .31, s, "d", back=True)
            elif i == 1:
                f.box(u + a - .2, u + a + .2, .05, .08, .30, .34, s, "d", back=True)
                for k in range(6):
                    f.box(u + a - .19 + k * .07, u + a - .17 + k * .07, 0, .06, .30, .33, s, "d", back=True)
            else:
                f.box(u + a - .13, u + a + .13, 0, .2, .27, .35, s, "d", back=True)
    elif name == "lawka":
        for s in (-.65, .65):
            f.box(u + s - .04, u + s + .04, 0, .42, .15, .5, "wood_dark", "d", back=True)
        for k in range(3):
            f.box(u - .8, u + .8, .42, .46, .14 + k * .13, .25 + k * .13, "wood", "d", back=True)
        for k in range(2):
            f.box(u - .8, u + .8, .62 + k * .16, .74 + k * .16, .08, .11, "wood", "d", back=True)
