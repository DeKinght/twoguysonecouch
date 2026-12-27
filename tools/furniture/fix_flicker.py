"""Mrugające ściany: dwie części modelu mają ścianki dokładnie w tej samej płaszczyźnie, więc karta graficzna co klatkę
rysuje na wierzchu inną. Skrypt znajduje takie miejsca (tylko widoczne, w różnych barwach) i wysuwa ściankę mniejszej części
o ułamek milimetra do 1,5 mm. Ruszają się wszystkie wierzchołki tej części leżące w tej płaszczyźnie, więc bryła zostaje zamknięta.
Robi to build.py po zapisie modelu (budynki, dekoracje, meble); można też puścić po gotowych plikach.
python tools/furniture/fix_flicker.py [-n] <plik.glb albo katalog> ...     (-n: tylko pokaż)
Z biblioteką embreex (pip install embreex) pomija miejsca, których nie widać; bez niej wysuwa wszystkie.
"""
import glob
import json
import os
import struct
import sys

import numpy as np

try:
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
except ImportError:
    rtcore_scene = None

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
AREA = 1.2e-4       # mniejszych części wspólnych nie widać [m2]
ROUNDS = 5
_r = np.random.default_rng(1).normal(size=(96, 3))
DIRS = _r / np.linalg.norm(_r, axis=1)[:, None]


def matrix(nd):
    if "matrix" in nd:
        return np.array(nd["matrix"], float).reshape(4, 4).T
    m = np.eye(4)
    if "rotation" in nd:
        x, y, z, w = nd["rotation"]
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    if "scale" in nd:
        m[:3, :3] = m[:3, :3] * np.array(nd["scale"])
    if "translation" in nd:
        m[:3, 3] = nd["translation"]
    return m


class Model:
    """Plik .glb rozłożony na trójkąty; zmiany idą prosto w bajty pliku."""

    def __init__(self, path):
        self.path = path
        self.data = bytearray(open(path, "rb").read())
        n = struct.unpack_from("<I", self.data, 12)[0]
        self.g = json.loads(bytes(self.data[20:20 + n]))
        self.start = 28 + n
        self.parts = []      # [widok pozycji, macierz, numer pierwszego wierzchołka]
        self.locked = False
        seen = set()

        def walk(i, m, name):
            nd = self.g["nodes"][i]
            m = m @ matrix(nd)
            name = nd.get("name", name)
            if "mesh" in nd and "skin" not in nd:
                for p in self.g["meshes"][nd["mesh"]]["primitives"]:
                    if p.get("mode", 4) != 4 or "KHR_draco_mesh_compression" in p.get("extensions", {}):
                        continue
                    self.parts.append((p, m, name, p["attributes"]["POSITION"] in seen))
                    seen.add(p["attributes"]["POSITION"])
            for c in nd.get("children", []):
                walk(c, m, name)
        for r in self.g["scenes"][self.g.get("scene", 0)]["nodes"]:
            walk(r, np.eye(4), "")
        self.read()

    def view(self, i):
        a = self.g["accessors"][i]
        v = self.g["bufferViews"][a["bufferView"]]
        dt, c = CT[a["componentType"]], NC[a["type"]]
        step = v.get("byteStride", 0) or np.dtype(dt).itemsize * c
        off = self.start + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], c), dt, self.data, off, (step, np.dtype(dt).itemsize))

    def attr(self, p, name, n, count):
        if name not in p["attributes"]:
            return np.zeros((count, n))
        i = p["attributes"][name]
        r = self.view(i).astype(float)
        if self.g["accessors"][i].get("normalized"):
            r /= np.iinfo(CT[self.g["accessors"][i]["componentType"]]).max
        return r[:, :n]

    def read(self):
        V, F, K, W, self.span = [], [], [], [], []
        base, names = 0, {}
        self.names = []
        for pi, (p, m, name, again) in enumerate(self.parts):
            pos = self.view(p["attributes"]["POSITION"]).astype(float)
            idx = self.view(p["indices"]).astype(int).ravel() if "indices" in p else np.arange(len(pos))
            f = idx[:len(idx) // 3 * 3].reshape(-1, 3)
            if np.linalg.det(m[:3, :3]) < 0:
                f = f[:, ::-1]
            uv, uv2 = self.attr(p, "TEXCOORD_0", 2, len(pos)), self.attr(p, "TEXCOORD_1", 2, len(pos))
            # Barwa ścianki: materiał + slot albo miejsce na teksturze (ten sam odcień na tym samym materiale nie mruga).
            a, b = uv[f[:, 0]], uv2[f[:, 0]]
            grain = np.where(b[:, 0] >= 10, np.floor(b[:, 0]), 0)
            row = np.stack([np.full(len(f), p.get("material", -1)), np.round(a[:, 0], 2), np.round(a[:, 1], 2), grain], 1)
            K.append(np.array([names.setdefault(tuple(r), len(names)) for r in row], int))
            W.append(np.full(len(f), pi))
            V.append(pos @ m[:3, :3].T + m[:3, 3])
            F.append(f + base)
            self.span.append((base, base + len(pos)))
            base += len(pos)
        self.V, self.F = np.concatenate(V) if V else np.zeros((0, 3)), np.concatenate(F) if F else np.zeros((0, 3), int)
        self.K, self.W = np.concatenate(K) if K else np.zeros(0, int), np.concatenate(W) if W else np.zeros(0, int)

    def store(self):
        """Pozycje z pamięci z powrotem do pliku."""
        for (p, m, _n, again), (a, b) in zip(self.parts, self.span):
            if again:
                continue
            inv = np.linalg.inv(m)
            i = p["attributes"]["POSITION"]
            v = self.view(i)
            q = (self.V[a:b] @ inv[:3, :3].T + inv[:3, 3]).astype(np.float32)
            hit = np.abs(q - v).max(1) > 2e-6
            v[hit] = q[hit]
            self.g["accessors"][i]["min"], self.g["accessors"][i]["max"] = v.min(0).tolist(), v.max(0).tolist()

    def save(self, path=None):
        js = json.dumps(self.g, separators=(",", ":"), ensure_ascii=False).encode()
        js += b" " * (-len(js) % 4)
        body = bytes(self.data[self.start - 8:])
        with open(path or self.path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 20 + len(js) + len(body)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + body)


def cross(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def clip(A, B):
    """Część wspólna par trójkątów 2D (n, 3, 2): pole i środek."""
    n = len(A)
    s = cross(B[:, 1] - B[:, 0], B[:, 2] - B[:, 0])
    B = np.where((s < 0)[:, None, None], B[:, ::-1], B)
    poly = np.zeros((n, 10, 2))
    poly[:, :3] = A
    cnt = np.full(n, 3)
    rows = np.arange(n)
    for e in range(3):
        a, d = B[:, e], B[:, (e + 1) % 3] - B[:, e]
        out, m = np.zeros_like(poly), np.zeros(n, int)
        for k in range(cnt.max() if n else 0):
            on = k < cnt
            p, q = poly[:, k], poly[rows, np.where(k + 1 < cnt, k + 1, 0)]
            sp, sq = cross(d, p - a), cross(d, q - a)
            w = on & (sp >= 0)
            out[rows[w], m[w]] = p[w]
            m[w] += 1
            w = on & (((sp > 0) & (sq < 0)) | ((sp < 0) & (sq > 0)))
            t = sp[w] / (sp[w] - sq[w])
            out[rows[w], m[w]] = p[w] + (q[w] - p[w]) * t[:, None]
            m[w] += 1
        poly, cnt = out, m
    ar, c = np.zeros(n), np.zeros((n, 2))
    for k in range(1, 9):
        on = k + 1 < cnt
        w = np.where(on, cross(poly[:, k] - poly[:, 0], poly[:, k + 1] - poly[:, 0]) / 2, 0)
        ar += w
        c += w[:, None] * (poly[:, 0] + poly[:, k] + poly[:, k + 1]) / 3
    ok = np.abs(ar) > 1e-12
    c[ok] /= ar[ok][:, None]
    return np.abs(ar), c


def find(md, eps):
    """Pary ścianek w jednej płaszczyźnie: [(trójkąt a, trójkąt b, pole, środek, kierunek)]."""
    T = md.V[md.F]
    N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    ln = np.linalg.norm(N, axis=1)
    good = np.nonzero(ln > 1e-10)[0]
    T, N, K = T[good], N[good] / ln[good][:, None], md.K[good]
    D = (N * T[:, 0]).sum(1)
    I, J = [], []
    for sh in (0.0, .5):
        q = np.floor(N * 40 + .5 + sh).astype(np.int64)
        grp = (q[:, 0] + 100) * 1000000 + (q[:, 1] + 100) * 1000 + q[:, 2] + 100
        o = np.lexsort((D, grp))
        key = np.unique(grp[o], return_inverse=True)[1] * 1e5 + D[o]      # rosnąco: grupa, potem odległość płaszczyzny
        hi = np.searchsorted(key, key + eps, "right")
        num = hi - np.arange(len(o)) - 1
        for a in range(0, len(o), 4000):
            c = num[a:a + 4000]
            i = np.repeat(np.arange(a, a + len(c)), c)
            j = i + 1 + np.arange(len(i)) - np.repeat(np.concatenate([[0], np.cumsum(c)[:-1]]), c)
            i, j = o[i], o[j]
            w = K[i] != K[j]
            i, j = i[w], j[w]
            w = (N[i] * N[j]).sum(1) > .99995
            i, j = i[w], j[w]
            w = ((T[i].min(1) - eps <= T[j].max(1)) & (T[j].min(1) - eps <= T[i].max(1))).all(1)
            I.append(i[w])
            J.append(j[w])
    I, J = np.concatenate(I), np.concatenate(J)
    if not len(I):
        return []
    u = np.unique(np.stack([np.minimum(I, J), np.maximum(I, J)], 1), axis=0)
    I, J = u[:, 0], u[:, 1]
    ax = np.abs(N[I]).argmax(1)
    uv = np.stack([(ax + 1) % 3, (ax + 2) % 3], 1)
    pick = lambda t: np.take_along_axis(t, np.repeat(uv[:, None, :], 3, 1), 2)
    ar, c2 = clip(pick(T[I]), pick(T[J]))
    r = np.arange(len(I))
    ar = ar / np.abs(N[I][r, ax])
    C = np.zeros((len(I), 3))
    C[r, uv[:, 0]], C[r, uv[:, 1]] = c2[:, 0], c2[:, 1]
    C[r, ax] = (D[I] - N[I][r, uv[:, 0]] * c2[:, 0] - N[I][r, uv[:, 1]] * c2[:, 1]) / N[I][r, ax]
    w = (ar > AREA * md.unit ** 2) & (np.abs((C * N[J]).sum(1) - D[J]) <= eps)
    low = md.V[:, 1].min() + .04 * md.unit
    w &= ~((N[I][:, 1] < -.9) & (C[:, 1] < low))        # spody stojące na ziemi
    I, J, ar, C = I[w], J[w], ar[w], C[w]
    if len(I) and rtcore_scene is not None:
        sc = rtcore_scene.EmbreeScene()
        TriangleMesh(sc, T.astype(np.float32))
        seen = np.zeros(len(I))
        for d in DIRS:
            dd = np.where((N[I] @ d)[:, None] < 0, -d, d)
            seen += sc.run((C + N[I] * .002 * md.unit).astype(np.float32), dd.astype(np.float32), query="DISTANCE") > .5 * md.unit
        w = seen > .04 * len(DIRS)
        I, J, ar, C = I[w], J[w], ar[w], C[w]
    return [(good[i], good[j], a, c, N[i]) for i, j, a, c in zip(I, J, ar, C)]


def pieces(md):
    """Numer części dla każdego trójkąta: ścianki tej samej barwy stykające się wierzchołkami."""
    weld = np.unique(np.round(md.V / (md.unit * 1e-5)).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    ids = np.unique(np.stack([np.repeat(md.K * 0 + md.W, 3), np.repeat(md.K, 3), weld[md.F].ravel()], 1), axis=0, return_inverse=True)[1].ravel()
    up = np.arange(ids.max() + 1)

    def root(i):
        while up[i] != i:
            up[i] = up[up[i]]
            i = up[i]
        return i
    for a, b, c in ids.reshape(-1, 3):
        a, b, c = root(a), root(b), root(c)
        up[b] = up[a] = up[c] = min(a, b, c)
    return np.array([root(i) for i in ids.reshape(-1, 3)[:, 0]])


def fix(path, dry=False, out=None):
    """Zwraca (pole mrugających miejsc przed [m2], po, ile części wysunięto)."""
    md = Model(path)
    if not len(md.F):
        return 0.0, 0.0, 0
    size = float((md.V.max(0) - md.V.min(0)).max())
    md.unit = 1.0
    # Gra zapisuje wierzchołki na 16 bitach rozmiaru modelu, więc krok musi być kilka razy większy od tej podziałki.
    step = float(np.clip(size / 65535 * 5, .0005, .003))
    first, moved = None, 0
    for _ in range(ROUNDS):
        hits = find(md, step * .45)
        ar = sum(h[2] for h in hits)
        first = ar if first is None else first
        if dry or first == 0:
            return first, ar, moved
        if not hits:
            break
        comp = pieces(md)
        tri = md.V[md.F]
        area = np.bincount(comp, np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2)
        push = {}          # (część, kierunek, płaszczyzna) -> większe części, które zasłania
        for a, b, _ar, _c, n in hits:
            ca, cb = comp[a], comp[b]
            if ca == cb:      # jedna bryła nałożona sama na siebie: rusza się tylko mniejsza ścianka
                small, big = (a, b) if np.linalg.norm(np.cross(*(tri[a][1:] - tri[a][0]))) < np.linalg.norm(np.cross(*(tri[b][1:] - tri[b][0]))) else (b, a)
                push.setdefault(("t", small, tuple(np.round(n, 3)), 0), [n, small, set()])[2].add(("t", big, tuple(np.round(n, 3)), 0))
                continue
            small, big = (a, b) if (area[ca], ca) < (area[cb], cb) else (b, a)
            dist = round(float(tri[small][0] @ n) / step)
            push.setdefault((comp[small], tuple(np.round(n, 2)), dist), [n, small, set()])[2].add((comp[big], tuple(np.round(n, 2)), dist))
        level = {}

        def depth(k, trail=()):
            if k not in push or k in trail:
                return 0
            if k not in level:
                level[k] = 1 + max(depth(q, trail + (k,)) for q in push[k][2])
            return level[k]
        done = set()
        for k, (n, t, _big) in push.items():
            lv = min(depth(k), 4)
            d = float(tri[t][0] @ n)
            vs = md.F[t] if k[0] == "t" else np.unique(md.F[comp == k[0]])
            vs = vs[np.abs(md.V[vs] @ n - d) < step * .3]
            for v in vs:
                if (v, k[1]) not in done:
                    done.add((v, k[1]))
                    md.V[v] += n * step * lv
            moved += 1
        md.store()
        md.read()
    md.save(out)
    return first, sum(h[2] for h in find(md, step * .45)), moved


if __name__ == "__main__":
    files, args = [], sys.argv[1:]
    dry = "-n" in args
    for a in [q for q in args if q != "-n"]:
        files += sorted(glob.glob(a + "/**/*.glb", recursive=True)) if os.path.isdir(a) else [a]
    for f in files:
        before, after, n = fix(f, dry)
        if before:
            print("%-44s %7.1f dm2 -> %7.1f  (%d)" % (os.path.basename(f), before * 100, after * 100, n))
