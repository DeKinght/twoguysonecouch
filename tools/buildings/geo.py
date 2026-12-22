"""Narzędzia geometrii budynków: ściany z otworami, okna, drzwi, dachy, balkony, zapis GLB.

UKŁAD jak w grze: x, y = góra, z; FRONT budynku = -Z, 1 j. = 1 m, ziemia y = 0.
Elewacja (Facade) ma własny układ: u (w bok, 0 = środek), v (wysokość), d (na zewnątrz ściany).

Siatka nie ma tekstur: UV.x = slot materiału (kolejność SLOTS = shaders/building.gdshader),
UV.y = liczba losowa (zasłony, światło w oknie...), UV2 = współrzędne szyby / szyldu.
Dwie siatki: "body" (bryła, widoczna zawsze) i "detail" (drobiazgi, znikają z daleka).
"""
import json
import math
import random
import struct

import numpy as np

SLOTS = ["plaster", "plaster2", "brick", "siding", "wood", "wood_dark", "concrete", "stone", "trim", "tile",
         "seam", "shingle", "bitumen", "corr", "corr_grey", "frame_white", "frame_dark", "frame_brown", "glass",
         "glass_shop", "glass_curtain", "glass_block", "door", "door_wood", "garage", "metal_dark", "metal_light",
         "zinc", "copper", "awning", "lamp", "plant", "terracotta", "sign", "sign_ind", "poster", "neon", "white",
         "red", "yellow", "blue", "black", "cloth", "panel", "rust", "log"]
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
        self.open = []     # drzwi i bramy od frontu [x, szer., garaż, z, wys.]
        self.foot = None   # obrys do ustawiania na działce (domyślnie: cała siatka)
        self.faces = []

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

    def hexa(self, c, slot, l="b", skip=(), rnd=0.0):
        """Bryła z 8 narożników c[i][j][k] (i,j,k = 0/1)."""
        mid = sum(c[i][j][k] for i in (0, 1) for j in (0, 1) for k in (0, 1)) / 8
        F = {"x0": [(0, 0, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1)], "x1": [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
             "y0": [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)], "y1": [(0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)],
             "z0": [(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)], "z1": [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]}
        for k, idx in F.items():
            if k not in skip:
                q = [c[a][b][e] for a, b, e in idx]
                self.poly(q, slot, sum(q) / 4 - mid, l, rnd)

    def box(self, x0, x1, y0, y1, z0, z1, slot, l="b", skip=(), rnd=0.0):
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
        m = Mass(self, x0, x1, z0, z1, y0, y1, slot, core)
        self.faces += m.f.values()
        if solid and y0 < 1.0:
            self.solid(x0, x1, z0, z1, y1)
        return m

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
        self.beam(P(A0, y + rise + th + .02, mid), P(A1, y + rise + th + .02, mid), .17, slot, "b")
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
            self.beam(B[i], T[i], .14, slot, "b")
        if flat > 0:
            self.poly(T, "bitumen", V(0, 1, 0))
        self.box(X0, X1, y - .16, y, Z0, Z1, soffit, skip=("y1",))
        if gutter:
            for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
                o = V(*[(0, 0, -.06), (.06, 0, 0), (0, 0, .06), (-.06, 0, 0)][a])
                self.beam(B[a] + o - V(0, .05, 0), B[b] + o - V(0, .05, 0), .12, "zinc", "b")

    def flat(self, x0, x1, z0, z1, y, par=.5, slot="plaster", cap="zinc", t=.25, top="bitumen", over=.05):
        """Dach płaski za attyką (ściany zewnętrzne sięgają y + par - robi je Mass)."""
        self.poly([V(x0, y, z0), V(x1, y, z0), V(x1, y, z1), V(x0, y, z1)], top, V(0, 1, 0))
        if par <= 0:
            return
        for a, b, c, d, s in ((x0, x1, z0, z0 + t, "z1"), (x0, x1, z1 - t, z1, "z0"), (x0, x0 + t, z0, z1, "x1"), (x1 - t, x1, z0, z1, "x0")):
            self.box(a, b, y, y + par, c, d, slot, skip={"x0", "x1", "y0", "y1", "z0", "z1"} - {s})
            self.box(a - over, b + over, y + par, y + par + .06, c - over, d + over, cap)

    # --- drobiazgi ---
    def chimney(self, x, z, y0, y1, w=.55, d=.42, slot="brick"):
        self.box(x - w / 2, x + w / 2, y0, y1, z - d / 2, z + d / 2, slot, skip=("y0",))
        self.box(x - w / 2 - .06, x + w / 2 + .06, y1, y1 + .09, z - d / 2 - .06, z + d / 2 + .06, "concrete")
        self.cyl(x, z, y1 + .09, y1 + .4, .11, "terracotta", 8, "d")

    def antenna(self, x, z, y, h=2.0):
        self.cyl(x, z, y, y + h, .025, "metal_light", 5, "d")
        for i in range(5):
            r = .55 - i * .07
            self.beam((x - r / 2, y + h - .1, z - .5 + i * .22), (x + r / 2, y + h - .1, z - .5 + i * .22), .02, "metal_light")
        self.beam((x, y + h - .1, z - .55), (x, y + h - .1, z + .45), .025, "metal_light")

    def dish(self, p, n, r=.38):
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
        self.beam(p, p - n * .3, .05, "metal_light")

    def hvac(self, x, z, y, w=1.6, d=1.1, h=1.0):
        self.box(x - w / 2, x + w / 2, y + .12, y + h, z - d / 2, z + d / 2, "metal_light", "d")
        self.box(x - w / 2 + .1, x + w / 2 - .1, y, y + .12, z - d / 2 + .1, z + d / 2 - .1, "metal_dark", "d")
        self.box(x - w / 2 - .01, x + w / 2 + .01, y + .3, y + h - .2, z - d / 2 + .12, z + d / 2 - .12, "metal_dark", "d")
        n = max(1, round(w / 1.0))
        for i in range(n):
            self.cyl(x - w / 2 + w * (i + .5) / n, z, y + h, y + h + .08, min(w / n, d) * .4, "metal_dark", 12, "d")

    def vent(self, x, z, y, h=.6, r=.14):
        self.cyl(x, z, y, y + h, r, "zinc", 8, "d")
        self.cyl(x, z, y + h, y + h + .16, r * 1.7, "zinc", 8, "d", r1=.02)

    def skylight(self, x, z, y, w=1.2, d=1.2):
        self.box(x - w / 2, x + w / 2, y, y + .25, z - d / 2, z + d / 2, "metal_light", "d")
        self.box(x - w / 2 + .06, x + w / 2 - .06, y + .25, y + .4, z - d / 2 + .06, z + d / 2 - .06, "glass_block", "d")

    def stairhead(self, x, z, y, w=2.6, d=2.4, h=2.4, slot="plaster"):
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
        for h in np.arange(y0 + 2.5, y1 - 1, .45):
            rr = r + (r * .68 - r) * (h - y0) / (y1 - y0)
            self.box(x - .2, x + .2, h, h + .03, z - rr - .16, z - rr + .02, "metal_dark", "d")

    def silo(self, x, z, y0, y1, r, slot="metal_light"):
        self.cyl(x, z, y0, y1, r, slot, 20, cap=False)
        self.cyl(x, z, y1, y1 + r * .55, r + .05, "zinc", 20, r1=.15)
        for h in np.arange(y0 + 1.0, y1, 1.0):
            self.cyl(x, z, h, h + .05, r + .03, "metal_dark", 20, "d", cap=False)
        self.solid(x - r * .8, x + r * .8, z - r * .8, z + r * .8, y1)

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
            f.emit()
        pts = np.array([v[:3] for v in self.tri["b"]])
        if self.foot is None:
            self.foot = [pts[:, 0].min(), pts[:, 0].max(), pts[:, 2].min(), pts[:, 2].max()]
        self.h = float(pts[:, 1].max())

    def write(self, path):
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
        for key, name in (("b", "body"), ("d", "detail")):
            if not self.tri[key]:
                continue
            data = np.round(np.array(self.tri[key], np.float64), 5).astype(np.float32)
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
        self.off = False   # True: bez ściany (przylega do innej bryły)

    def P(self, u, v, d=0.0):
        return self.o + self.u * u + V(0, v, 0) + self.n * d

    def quad(self, u0, u1, v0, v1, d, slot, l="b", rnd=0.0, uv=None):
        a, b, c, e = uv or (0, 1, 0, 1)
        self.g.poly([self.P(u0, v0, d), self.P(u1, v0, d), self.P(u1, v1, d), self.P(u0, v1, d)], slot, self.n, l, rnd,
                    [(a, c), (b, c), (b, e), (a, e)])

    def box(self, u0, u1, v0, v1, d0, d1, slot, l="b", back=False, rnd=0.0, skip=()):
        U, W, D = (u0, u1), (v0, v1), (d0, d1)
        c = [[[self.P(U[i], W[j], D[k]) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)]
        self.g.hexa(c, slot, l, tuple(skip) + (() if back else ("z0",)), rnd)

    def zone(self, v, slot):
        """Od wysokości v w górę ściana ma inny materiał."""
        self.bands.append((v, slot))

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
            dep = -.02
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
            for s in (-1, 1):
                a, b = sorted((u + s * (w / 2 + .05), u + s * (w / 2 + .05 + w * .45)))
                self.box(a, b, v - .02, v1 + .02, 0, .05, shut)
                for q in (.25, .5, .75):
                    self.box(a + .05, b - .05, v + h * q - .03, v + h * q + .03, .05, .07, shut, "d")
        if extra == "ac":
            self.box(u0 + .1, u0 + .95, v - .72, v - .12, .06, .42, "metal_light", "d", back=True)
            c = self.P(u0 + .45, v - .42, .43)
            self.box(u0 + .22, u0 + .68, v - .65, v - .19, .42, .43, "metal_dark", "d")
        elif extra == "box":    # skrzynka z kwiatami
            self.box(u0, u1, v - .02, v + .2, .1, .32, "terracotta", "d", back=True)
            for i in range(int(w / .22)):
                a = u0 + .1 + i * .22
                k = .1 + self.g.rng.random() * .12
                self.box(a - .09, a + .09, v + .16, v + .22 + k, .12, .33, ["plant", "plant", "red", "yellow"][self.g.rng.randrange(4)], "d", back=True)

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
            if self.g.rng.random() < .5:
                self.quad(a + w * .3, b - w * .3, v + h * .6, v + h * .86, -dep + .06, "glass", rnd=rnd)
        if side:
            self.box(b, b + .07, v, t, -dep, -dep + .06, fr)
        if light:
            self.box(u0, u1, t, t + .06, -dep, -dep + .06, fr)
        self.box(b - .16, b - .11, v + .95, v + 1.15, -dep + .04, -dep + .11, "metal_light", "d")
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
            self.box(u1 + .22, u1 + .36, v + 1.75, v + 2.0, 0, .14, "metal_dark", "d")
            self.box(u1 + .24, u1 + .34, v + 1.7, v + 1.9, .03, .15, "lamp", "d")
        if reg and v < .8:
            self.reg(u, w, False, h)

    def garage(self, u, w=2.6, h=2.25, slot="garage", reg=True, dep=.2, sur="trim", glaze=False):
        self.hole(u - w / 2, u + w / 2, 0, h, dep, sur, floor=False)
        self.quad(u - w / 2, u + w / 2, 0, h, -dep, slot)
        self.box(u - w / 2 - .1, u - w / 2, 0, h + .1, 0, .03, sur, "d")
        self.box(u + w / 2, u + w / 2 + .1, 0, h + .1, 0, .03, sur, "d")
        self.box(u - w / 2, u + w / 2, h, h + .1, 0, .03, sur, "d")
        self.box(u - .15, u + .15, .9, .95, -dep, -dep + .05, "metal_light", "d")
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

    def sign(self, u, v, h, slot="sign", maxw=99.0, rnd=None):
        """Szyld 8:1 z atlasu (napis losuje gra) z podświetleniem."""
        w = min(h * 8, maxw)
        h = w / 8
        self.box(u - w / 2 - .05, u + w / 2 + .05, v - .05, v + h + .05, 0, .1, "metal_dark")
        self.quad(u - w / 2, u + w / 2, v, v + h, .105, slot, rnd=self.g.rng.random() if rnd is None else rnd)
        for s in (-.3, .3):
            self.g.beam(self.P(u + w * s, v + h + .05, .05), self.P(u + w * s, v + h + .22, .4), .03, "metal_dark")
            self.box(u + w * s - .14, u + w * s + .14, v + h + .14, v + h + .2, .33, .47, "lamp", "d", back=True)

    def poster(self, u, v, h, rnd=None):
        w = h * 2 / 3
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
                    self.box(c - .17, c + .17, v + h + .15, v + h + .5, dep - .24, dep + .06, "plant", "d", back=True)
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

    def pipe(self, u, v0, v1, slot="zinc"):
        self.box(u - .05, u + .05, v0, v1, .04, .14, slot, skip=("y0",))
        for v in np.arange(v0 + 1, v1, 2):
            self.box(u - .08, u + .08, v, v + .05, 0, .16, "metal_dark", "d")

    def plinth(self, h=.45, d=.05, slot="stone", gaps=()):
        """Cokół z przerwami [(u0, u1)]."""
        a = -self.w / 2 - d
        for g0, g1 in sorted(gaps) + [(self.w / 2 + d, 0)]:
            if g0 - a > .05:
                self.box(a, g0, 0, h, 0, d, slot, skip=("y0",))
            a = g1

    def meter(self, u):
        """Skrzynka gazowa i elektryczna."""
        self.box(u - .3, u + .3, .5, 1.1, 0, .2, "yellow", "d")
        self.box(u + .4, u + .75, .8, 1.35, 0, .16, "metal_light", "d")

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
