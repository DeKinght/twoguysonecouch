"""Świnka-skarbonka do aplikacji banku: jedna gładka bryła (SDF + marching cubes) z rzeźbioną miną.

Używa jej tools/ui/bank_art.py (wymaga bpy, numpy, scipy, scikit-image). Przód patrzy w -Y
Bryła niesie maski malowania (atrybuty wierzchołków), więc kopytka, wnętrze uszu, rumieńce i otwory mają równe brzegi.
"""
import math
import os

import bpy
import numpy as np
from mathutils import Vector
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes

VOXEL = float(os.environ.get("VOXEL", .012))
LO, HI = np.array([-1.12, -1.62, -.05]), np.array([1.12, 1.50, 2.35])
FOOT = .13                               # wysokość spodu kopytek
FAR = .30                                # dalej od cienkich części nie trzeba znać dokładnej odległości


# --- kształty (ujemne w środku) ------------------------------------------------------------------------------

def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def ellipsoid(c, r, rot=None):
    c, r = np.array(c, float), np.array(r, float)

    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        q = q / r
        k0, k1 = np.linalg.norm(q, axis=1), np.linalg.norm(q / r, axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
    return f


def capsule(a, b, ra, rb):
    a, b = np.array(a, float), np.array(b, float)
    ab = b - a

    def f(p):
        h = np.clip((p - a) @ ab / ab.dot(ab), 0, 1)
        return np.linalg.norm(p - a - h[:, None] * ab, axis=1) - (ra + (rb - ra) * h)
    return f


def cloud(points, radius):
    """Dowolny gięty kształt z gęstych próbek: płat (uszy) albo sznurek (ogonek, brwi, usta), radius = grubość w próbce."""
    points, radius = np.asarray(points, float), np.broadcast_to(np.asarray(radius, float), (len(points),))
    tree = cKDTree(points)
    lo, hi = points.min(0) - FAR, points.max(0) + FAR

    def f(p):
        out = np.full(len(p), FAR)
        near = np.where(((p > lo) & (p < hi)).all(1))[0]
        d, i = tree.query(p[near], distance_upper_bound=FAR)
        ok = np.isfinite(d)
        out[near[ok]] = d[ok] - radius[i[ok]]
        return out
    f.tree, f.points = tree, points
    return f


def curve(pts, n=160):
    """Gładka krzywa przez punkty (Catmull-Rom)."""
    p = np.array(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for t in np.linspace(0, len(pts) - 1 - 1e-6, n):
        i, u = int(t), t - int(t)
        a, b, c, d = p[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return np.array(out)


# --- mina ------------------------------------------------------------------------------------------------------

EARS = {  # linia środkowa prawego ucha: nasada (w głowie), środek, zagięcie, czubek
    "happy": [(.32, -.46, 1.40), (.46, -.47, 1.66), (.58, -.54, 1.86), (.68, -.68, 1.99)],
    "cool": [(.32, -.45, 1.40), (.47, -.46, 1.66), (.61, -.53, 1.84), (.74, -.67, 1.95)],
    "worried": [(.34, -.40, 1.40), (.50, -.45, 1.67), (.66, -.62, 1.76), (.79, -.80, 1.60)],
    "panic": [(.31, -.44, 1.40), (.41, -.42, 1.68), (.49, -.42, 1.90), (.56, -.46, 2.10)],
}
SNOUT = 1.06                             # wysokość ryjka


class Pig:
    def __init__(self, mood):
        self.mood = mood
        self.jaw = .07 if mood == "panic" else 0.0         # opuszczona szczęka
        self.ears = [self._ear(EARS[mood], s) for s in (-1, 1)]
        t = np.linspace(0, 1, 260)                        # ogonek: sprężynka
        a = t * math.tau * 1.55 - .9
        rad = .15 * np.clip(t * 5, 0, 1) * (1 - .25 * t)
        tail = np.stack([rad * np.sin(a) + .02, 1.0 + .34 * t, 1.20 + .20 * t + rad * np.cos(a)], 1)
        self.tail = cloud(tail, .062 - .026 * t)
        self.holes, self.ridges, self.lids = [], [], []
        self.base = self._base                             # goła bryła: na niej układają się rysy twarzy

    def _ear(self, line, side):
        c = curve([(x * side, y, z) for x, y, z in line], 60)
        tan = np.gradient(c, axis=0)
        tan /= np.linalg.norm(tan, axis=1)[:, None]
        s = np.linspace(0, 1, 60)
        tip = [.200, .110, .055, .012] if self.mood == "worried" else [.205, .125, .075, .045]
        half = np.interp(s, [0, .2, .42, .65, .85, .95, 1], [.17, .235, .25] + tip)
        half = np.convolve(np.pad(half, 4, "edge"), np.ones(9) / 9, "valid")
        wide, w = np.empty((60, 3)), np.array([.80 * side, .60, 0] if self.mood == "worried" else [.93 * side, .36, 0])
        for i in range(60):                                # szerokość niesiona wzdłuż ucha, żeby na zagięciu się nie skręcało
            w = w - w.dot(tan[i]) * tan[i]
            w /= np.linalg.norm(w)
            wide[i] = w
        out = np.cross(tan, wide)                          # przód ucha
        out *= np.sign(out[0].dot([0, -1, 0]))
        pts, info = [], []
        for v in np.linspace(-1, 1, 61):
            cup = (.05 if self.mood == "worried" else .10) * (v * v - .35) * np.sqrt(1 - s * .9)
            pts.append(c + wide * (half * v)[:, None] + out * (cup * np.minimum(1, half / .2))[:, None])
            info.append(np.stack([s, np.full(60, abs(v))], 1))
        f = cloud(np.vstack(pts), .034)
        f.info, f.out = np.vstack(info), np.tile(out, (61, 1))
        return f

    def _base(self, p):
        q = p * np.array([1, 1, 1])
        q[:, 0] = np.abs(q[:, 0])                           # świnka jest symetryczna
        d = ellipsoid((0, .16, 1.00), (.82, .92, .74))(q)
        d = smin(d, ellipsoid((.32, .56, .94), (.49, .48, .57))(q), .20)       # zad
        d = smin(d, ellipsoid((0, -.58, 1.13), (.65, .57, .58))(q), .22)       # głowa
        d = smin(d, ellipsoid((.35, -.86, .90), (.27, .25, .23))(q), .14)      # policzki
        d = smin(d, ellipsoid((0, -.92, .77 - self.jaw), (.31, .25, .19 + self.jaw * .8))(q), .14)        # broda
        d = smin(d, capsule((0, -.90, SNOUT), (0, -1.24, SNOUT), .29, .225)(q), .10)
        disc = np.stack([q[:, 0] / 1.22, q[:, 2] - SNOUT], 1)                   # tarcza ryjka: szersza niż wyższa
        r, y = np.linalg.norm(disc, axis=1), q[:, 1] + 1.31 + .10 * (q[:, 2] - SNOUT)
        d = smin(d, np.hypot(np.maximum(r - .185, 0), np.maximum(np.abs(y) - .035, 0)) - .05, .05)
        d = smax(d, -(ellipsoid((0, -1.465, SNOUT + .01), (.245, .115, .192))(q)), .035)
        q[:, 2] -= FOOT
        for x, y0, x1, y1, fat in ((.40, -.40, .45, -.45, 1.0), (.43, .58, .48, .64, 1.05)):  # nogi z kopytkami
            d = smin(d, capsule((x, y0, .50), (x1, y1, .16), .28 * fat, .19)(q), .12)
            rr = np.hypot(q[:, 0] - x1, q[:, 1] - y1)
            hoof = np.hypot(np.maximum(rr - (.168 - .10 * (q[:, 2] - .10)), 0), np.maximum(np.abs(q[:, 2] - .105) - .065, 0)) - .04
            d = smin(d, hoof, .035)
            d = smax(d, -capsule((x1, y1 - .235, -.02), (x1, y1 - .19, .15), .040, .014)(q), .025)
        return d

    def __call__(self, p):
        d = self._base(p)
        for e in self.ears:
            d = smin(d, e(p), .07)
        d = smin(d, self.tail(p), .04)
        for f, k in self.ridges:
            d = smin(d, f(p), k)
        for f in self.lids:
            d = smin(d, f(p), .02)
        lip = self._slot(p, .055, .21, .05)                 # wrzutnik na monety: wywinięty brzeg i szczelina
        d = smin(d, np.maximum(lip, np.abs(d) - .022), .025)
        d = smax(d, -self._slot(p, .028, .175, .02), .018)
        for x in (-1, 1):
            d = smax(d, -ellipsoid((.090 * x, -1.38, SNOUT + .01), (.042, .10, .064))(p), .02)
        for f, k in self.holes:
            d = smax(d, -f(p), k)
        return d

    @staticmethod
    def _slot(p, w, l, r):
        q = np.abs(p - np.array([0, .10, 1.72]))
        return np.sqrt(np.maximum(q[:, 0] - w + r, 0) ** 2 + np.maximum(q[:, 1] - l + r, 0) ** 2 + np.maximum(q[:, 2] - .16, 0) ** 2) - r

    # --- układanie rzeczy na skórze ---

    def grad(self, p, f=None, e=.004):
        f = f or self.base
        g = np.stack([f(p + np.eye(3)[i] * e) - f(p - np.eye(3)[i] * e) for i in range(3)], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]

    def front(self, xz, lift=0.0):
        """Punkty twarzy widziane z przodu w (x, z), odsunięte od skóry o lift."""
        xz = np.atleast_2d(np.array(xz, float))
        p = np.stack([xz[:, 0], np.full(len(xz), -1.6), xz[:, 1]], 1)
        for _ in range(160):
            p[:, 1] += np.clip(self.base(p), -.05, .05) * .7
        return p + self.grad(p) * lift

    def drape(self, p, lift=0.0):
        """Przykleja punkty do najbliższej skóry."""
        p = np.array(p, float)
        for _ in range(30):
            p -= self.grad(p) * (self.base(p) * .8)[:, None]
        return p + self.grad(p) * lift

    # --- siatka ---

    def mesh(self, material):
        B = 8                                             # najpierw zgrubnie, potem dokładnie tylko kostki przy powierzchni
        blocks = np.ceil((HI - LO) / (VOXEL * B)).astype(int)
        at = np.stack(np.meshgrid(*[np.arange(k) for k in blocks], indexing="ij"), -1).reshape(-1, 3)
        rough = np.concatenate([self(LO + (q + .5) * B * VOXEL) for q in np.array_split(at, 8)])
        vol = np.repeat(np.repeat(np.repeat(rough.reshape(blocks), B, 0), B, 1), B, 2).astype(np.float32)
        cell = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing="ij"), -1).reshape(-1, 3)
        live = at[np.abs(rough) < B * VOXEL * 1.5]
        for part in np.array_split(live, max(1, len(live) // 400)):
            idx = (part[:, None] * B + cell[None]).reshape(-1, 3)
            vol[idx[:, 0], idx[:, 1], idx[:, 2]] = self(LO + idx * VOXEL)
        v, faces, _, _ = marching_cubes(vol, 0.0, spacing=(VOXEL,) * 3)
        v = v + LO
        nrm = np.concatenate([self.grad(v[i:i + 60000], self, .006) for i in range(0, len(v), 60000)])
        me = bpy.data.meshes.new("swinka")
        me.from_pydata(v.tolist(), [], faces.tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(faces), bool))
        me.normals_split_custom_set_from_vertices(nrm.tolist())
        for name, value in self.paint(v, nrm).items():
            me.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", value.astype(np.float32))
        me.materials.append(material)
        o = bpy.data.objects.new("swinka", me)            # podłoga jest na wysokości FOOT, resztę opuszcza bank_art
        bpy.context.scene.collection.objects.link(o)
        return o

    def paint(self, v, nrm):
        """Maski: deep = ciemniejszy róż (kopytka, wnętrze uszu, dziurki), dark = szczelina i usta, blush = rumieńce."""
        edge = lambda x, w=.010: np.clip(.5 + x / w * .5, 0, 1)
        deep = edge(.135 + FOOT - v[:, 2])
        for e in self.ears:
            d, i = e.tree.query(v)
            s, t = e.info[i].T
            inside = ((v - e.points[i]) * e.out[i]).sum(1) > 0
            deep = np.maximum(deep, inside * (d < .05) * edge(.70 - .16 * s - t, .10) * edge(s - .22, .16) * edge(.93 - s, .06) * .75)
        for x in (-1, 1):
            deep = np.maximum(deep, edge(.0 - ellipsoid((.090 * x, -1.38, SNOUT + .01), (.045, .12, .067))(v), .012))
        for f, _ in self.ridges:                            # brwi
            deep = np.maximum(deep, edge(.014 - f(v), .02) * .85)
        dark = edge(-self._slot(v, .031, .178, .02) - .001) * edge(1.70 - v[:, 2], .02)
        for f, _ in self.holes:
            if getattr(f, "dark", False):
                dark = np.maximum(dark, edge(.004 - f(v)))
        blush = sum(np.exp(-((v - np.array([x * .47, -.98, .98])) ** 2).sum(1) / .026) for x in (-1, 1))
        low = np.clip((.85 - v[:, 2]) / .7, 0, 1)
        return {"deep": deep, "dark": dark, "blush": np.clip(blush, 0, 1), "low": low}
