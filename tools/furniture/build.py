"""Meble i rzeczy do przeprowadzek (ItemCatalog, sekcja "zlecenia") -> assets/models/meble/<nazwa>.glb

    python tools/furniture/build.py [nazwa ...]      potem import w Godocie

Metry, środek podstawy w (0, 0, 0), przód w stronę +Z, tak jak wymaga ItemSlot. Materiały mają nazwy z
tools/textures/interiors.py; tekstury (assets/textures/wnetrza) są podpięte w pliku .glb przez ścieżkę względną,
więc podmiana obrazka działa od razu we wszystkich meblach.
"""
import contextlib
import json
import math
import os
import random
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "buildings"), os.path.join(HERE, "..", "textures")]
import fittings as F
import fix_faces
import skin as K
import interiors as I
from geo import Facade, V
from walkin import Walk

OUT = "assets/models/meble"
TEXDIR = "../../textures/wnetrza/"
GLOW = {"neon": ((1, .22, .40), (.62, .05, .18)), "swiatlo": ((1, .93, .80), (.55, .46, .32)),
        "neon_cyjan": ((.40, .85, 1), (.05, .38, .60)), "neon_fiolet": ((.62, .38, 1), (.26, .10, .60)), "neon_zolty": ((1, .80, .30), (.60, .36, .05))}      # świecące: kolor, emisja
GLASS = {"bursztyn": (.62, .22, .03, .86), "bl_blekitna_woda": (.45, .78, .90, .35), "sloik": (.72, .88, .84, .09), "lod": (.60, .85, .97, .46), "bryla": (.60, .86, .98, .13), "szyba": (.72, .84, .90, .10), "woda": (.12, .50, .66, .10), "odblask": (1, 1, 1, .10), "bryla_lodu": (.70, .92, 1, .11), "folia_stretch": (.86, .94, 1, .14)}


class M(Walk):
    # --- klocki ---
    # Styl nowe_assety: pękate bryły, grube blaty i nóżki, duże zaokrąglenia, wszystko matowe.
    bevel_max, bevel_min = .42, .0035

    def soft_hexa(self, c, slot, l="b", skip=(), rnd=0.0, b=.012):
        super().soft_hexa(c, slot, l, skip, rnd, b * 1.8 + .004)

    def rbox(self, x0, x1, y0, y1, z0, z1, slot, b=.008):
        """Skrzynka z miękkimi krawędziami; blaty i półki dostają grubość."""
        if slot.startswith("drewno") and .012 < y1 - y0 < .05 and min(x1 - x0, z1 - z0) > .25 and y0 > .25:
            y0 -= (y1 - y0) * .55
        d = min(x1 - x0, y1 - y0, z1 - z0)
        if d > .03 and b >= .004:
            self.pad(x0, x1, y0, y1, z0, z1, slot, min(b * 2.2 + .008, d * .42))
        else:
            self.soft_hexa([[[V(x, y, z) for z in (z0, z1)] for y in (y0, y1)] for x in (x0, x1)], "@" + slot, b=b)

    def pad(self, x0, x1, y0, y1, z0, z1, slot, r=.05, puff=0.0, faces="xXyYzZ", mid=3):
        """Poducha: zaokrąglone krawędzie i lekko wypukłe ścianki, gładkie cieniowanie."""
        lo, hi = V(x0, y0, z0), V(x1, y1, z1)
        r = min(r, *(.49 * (hi - lo)))
        mid = mid if puff else 0
        il, ih = lo + r, hi - r

        def line(a):
            e = [lo[a] + r * k for k in (0, .12, .42, 1)]
            f = [hi[a] - r * k for k in (1, .42, .12, 0)]
            m = [e[-1] + (f[0] - e[-1]) * i / (mid + 1) for i in range(1, mid + 1)]
            return e + m + f
        for a in range(3):
            b, c = (a + 1) % 3, (a + 2) % 3
            L, K = line(b), line(c)
            for s in (0, 1):
                if "xyz"[a].upper() if s else "xyz"[a]:
                    if ("XYZ" if s else "xyz")[a] not in faces:
                        continue
                sg = 1 if s else -1
                P, Q = {}, {}
                for i, u in enumerate(L):
                    for j, v in enumerate(K):
                        p = V(0, 0, 0)
                        p[a], p[b], p[c] = (hi if s else lo)[a], u, v
                        q = np.minimum(np.maximum(p, il), ih)
                        n = F.unit(p - q)
                        w = q + n * r
                        tu = (u - (lo[b] + hi[b]) / 2) / ((hi[b] - lo[b]) / 2)
                        tv = (v - (lo[c] + hi[c]) / 2) / ((hi[c] - lo[c]) / 2)
                        w[a] += sg * puff * (1 - tu * tu) * (1 - tv * tv)
                        n = n.copy()
                        n[b] += 2 * tu * (1 - tv * tv) * puff / ((hi[b] - lo[b]) / 2)
                        n[c] += 2 * tv * (1 - tu * tu) * puff / ((hi[c] - lo[c]) / 2)
                        P[i, j], Q[i, j] = w, F.unit(n)
                for i in range(len(L) - 1):
                    for j in range(len(K) - 1):
                        k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                        self.poly([P[x] for x in k], "@" + slot, sum(Q[x] for x in k), normals=[Q[x] for x in k])

    def turn(self, x, y, z, prof, slot, n=18, axis=(0, 1, 0), soft=False):
        n = max(n, min(36, int(14 + 130 * max(p[0] for p in prof)))) if max(p[0] for p in prof) > .012 and n > 8 else n
        """Bryła toczona; łagodne załamania profilu są cieniowane gładko, soft = profil wygładzony krzywą."""
        if soft:
            q = [V(*a, 0) for a in prof]
            q = [q[0]] + q + [q[-1]]
            prof = []
            for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
                for i in range(4):
                    t = i / 4
                    k = .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                    prof.append((max(0.0, float(k[0])), float(k[1])))
            prof.append(tuple(q[-1][:2]))
        prof = [p for i, p in enumerate(prof) if i == 0 or math.dist(p, prof[i - 1]) > 1e-6]
        o, w = V(x, y, z), F.unit(V(*axis))
        s = F.unit(np.cross(w, V(0, 1, 0) if abs(w[1]) < .9 else V(1, 0, 0)))
        t = np.cross(w, s)
        nn = [F.unit(V(b[1] - a[1], a[0] - b[0], 0)) for a, b in zip(prof, prof[1:])]
        mean = lambda a, b: F.unit(a + b) if np.dot(a, b) > .72 else None
        dirs = [s * math.cos(math.tau * i / n) + t * math.sin(math.tau * i / n) for i in range(n + 1)]
        for k, ((r0, h0), (r1, h1)) in enumerate(zip(prof, prof[1:])):
            n0 = mean(nn[k - 1], nn[k]) if k else None
            n1 = mean(nn[k], nn[k + 1]) if k + 1 < len(nn) else None
            n0, n1 = (nn[k] if v is None else v for v in (n0, n1))
            for a, b in zip(dirs, dirs[1:]):
                q = [o + a * r0 + w * h0, o + b * r0 + w * h0, o + b * r1 + w * h1, o + a * r1 + w * h1]
                m = [a * n0[0] + w * n0[1], b * n0[0] + w * n0[1], b * n1[0] + w * n1[1], a * n1[0] + w * n1[1]]
                if r0 < 1e-6:
                    q, m = [q[0], q[2], q[3]], [m[0], m[2], m[3]]
                elif r1 < 1e-6:
                    q, m = q[:3], m[:3]
                self.poly(q, "@" + slot, sum(m), normals=m)

    def tube(self, pts, r, slot, n=8, bend=None):
        F.sweep(self, [V(*p) for p in pts], r * 1.4 + .001 if r > .003 else r, "@" + slot, max(n, 8 if r > .005 else n), bend)

    def front(self, z, x=0.0, back=False):
        return Facade(self, V(x, 0, z), V(0, 0, -1 if back else 1), 1, 0, 1, "@stal")

    def loft(self, rings, slot, n=20, caps=True):
        """Miękka bryła przez elipsy: ring = (środek, półoś u, półoś v)."""
        R = [(V(*c), V(*u), V(*v)) for c, u, v in rings]
        pt = lambda i, j: R[i][0] + R[i][1] * math.cos(math.tau * j / n) + R[i][2] * math.sin(math.tau * j / n)
        G = [[pt(i, j) for j in range(n)] for i in range(len(R))]
        nm = []
        for i in range(len(R)):
            row = []
            for j in range(n):
                a = G[i][(j + 1) % n] - G[i][j - 1]
                b = G[min(i + 1, len(R) - 1)][j] - G[max(i - 1, 0)][j]
                q = np.cross(a, b)
                o = G[i][j] - R[i][0]
                if np.linalg.norm(q) < 1e-12:
                    q = o if np.linalg.norm(o) > 1e-9 else R[i][0] - R[i - 1 if i else 1][0]
                row.append(F.unit(q if np.dot(q, o) >= 0 or np.linalg.norm(o) < 1e-9 else -q))
            nm.append(row)
        for i in range(len(R) - 1):
            for j in range(n):
                k = (j + 1) % n
                q, m = [G[i][j], G[i][k], G[i + 1][k], G[i + 1][j]], [nm[i][j], nm[i][k], nm[i + 1][k], nm[i + 1][j]]
                self.poly(q, "@" + slot, sum(m), normals=m)
        if caps:
            for i, k in ((0, 1), (-1, -2)):
                if np.linalg.norm(R[i][1]) > 1e-4:
                    self.poly(G[i], "@" + slot, R[i][0] - R[k][0])

    def heart(self, f, u, v, r, slot, d=.001):
        """Płaskie serduszko na ściance."""
        q = [(u + r / 16 * 16 * math.sin(t) ** 3, v + r / 16 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in (math.tau * i / 28 for i in range(28))]
        for a, b in zip(q, q[1:] + q[:1]):
            self.poly([f.P(u, v, d), f.P(*a, d), f.P(*b, d)], "@" + slot, f.n)

    def ball(self, x, y, z, rx, ry, rz, slot, n=16, m=9):
        """Elipsoida."""
        self.loft([((x, y - ry * math.cos(math.pi * i / m), z), (rx * max(math.sin(math.pi * i / m), 1e-4), 0, 0), (0, 0, rz * max(math.sin(math.pi * i / m), 1e-4))) for i in range(m + 1)], slot, n, False)

    def snake(self, pts, rad, slot, n=16, k=5, flat=1.0):
        """Rura o zmiennym promieniu po gładkiej krzywej, z zaokrąglonymi końcami."""
        q = [np.array([*p, r], float) for p, r in zip(pts, rad)]
        q = [q[0]] + q + [q[-1]]
        C = []
        for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
            for i in range(k):
                t = i / k
                C.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        C.append(q[-2])
        P3 = [c[:3] for c in C]
        T_ = [F.unit(P3[min(i + 1, len(P3) - 1)] - P3[max(i - 1, 0)]) for i in range(len(P3))]
        u = F.unit(np.cross(T_[0], V(1, 0, 0) if abs(T_[0][0]) < .8 else V(0, 0, 1)))
        fr = []
        for t in T_:
            u = F.unit(u - t * np.dot(u, t))
            fr.append((u, np.cross(t, u)))
        rg = [(P3[0] - T_[0] * C[0][3] * math.sin(a), fr[0][0] * C[0][3] * max(math.cos(a), .002), fr[0][1] * C[0][3] * max(math.cos(a), .002) * flat) for a in (1.57, 1.2, .8, .4)]
        rg += [(p, f[0] * c[3], f[1] * c[3] * flat) for p, f, c in zip(P3, fr, C)]
        rg += [(P3[-1] + T_[-1] * C[-1][3] * math.sin(a), fr[-1][0] * C[-1][3] * max(math.cos(a), .002), fr[-1][1] * C[-1][3] * max(math.cos(a), .002) * flat) for a in (.4, .8, 1.2, 1.57)]
        self.loft(rg, slot, n, False)

    def panel(self, f, u0, u1, v0, v1, slot, t=.018, frame=.05, raised=True):
        """Front szafki: płyta, ramka i pole."""
        s = "@" + slot
        F.rb(f, u0, u1, v0, v1, 0, t, s, .010)
        if raised and min(u1 - u0, v1 - v0) > .15:
            for a, b, c, d, h in ((u0 + .01, u1 - .01, v0, v0 + frame, .0105), (u0 + .01, u1 - .01, v1 - frame, v1, .0105), (u0, u0 + frame, v0, v1, .012), (u1 - frame, u1, v0, v1, .012)):
                F.rb(f, a, b, c, d, t - .002, t + h, s, .005)

    def knob(self, f, u, v, d, slot="chrom", r=.014):
        r *= 1.5
        F.lathe(self, f.P(u, v, d), f.n, [(r * 1.05, 0), (r * 1.0, r * .18), (r * .62, r * .25), (r * .58, r * .5), (r * .9, r * .72), (r, r * 1.0), (r * .86, r * 1.35), (r * .5, r * 1.55), (0, r * 1.6)], "@" + slot, 18)

    def pull(self, f, u, v, d, w=.12, slot="chrom", up=False):
        a, b = ((0, -w / 2), (0, w / 2)) if up else ((-w / 2, 0), (w / 2, 0))
        F.sweep(self, [f.P(u + a[0], v + a[1], d), f.P(u + a[0], v + a[1], d + .03), f.P(u + b[0], v + b[1], d + .03), f.P(u + b[0], v + b[1], d)], .011, "@" + slot, 8, .018)

    def leg(self, x, z, h, slot="drewno_ciemne", r0=.016, r1=.026, lean=(0, 0)):
        """Toczona nóżka zwężana ku dołowi; lean = wychylenie stopy."""
        r0, r1 = r0 * 1.55 + .003, r1 * 1.45
        o, t = V(x + lean[0], 0, z + lean[1]), V(x, h, z)
        F.lathe(self, o, t - o, [(0, 0), (r0 * 1.05, 0), (r0, .01), (r1, np.linalg.norm(t - o))], "@" + slot, 12)

    def cell(self, f, u, y, w, h, c, d=.004):
        self.decal_on(f, u, y, w, h, *((c[1], 0, d, c[0]) if isinstance(c, tuple) else (c, 0, d)))

    def curve(self, pts, r, slot, n=10, k=5, closed=False):
        """Rura po gładkiej krzywej przechodzącej przez punkty."""
        q = [V(*p) for p in pts]
        q = [q[-1]] + q + [q[0], q[1]] if closed else [q[0]] + q + [q[-1]]
        P = []
        for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
            for i in range(k):
                t = i / k
                P.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        P.append(q[-2])
        F.sweep(self, P, r * 1.4 + .001, "@" + slot, n, 1e-5)

    def loop(self, a, b, c, d, w, slot, r=.0045, axis="y", bend=.05):
        """Lamówka (kedra) wzdłuż krawędzi poduchy: prostokąt a..b x c..d na wysokości w osi `axis`."""
        m = (a + b) / 2
        q = [(m, c), (b, c), (b, d), (a, d), (a, c), (m, c)]
        P = [{"y": (u, w, v), "z": (u, v, w), "x": (w, u, v)}[axis] for u, v in q]
        self.tube(P, r, slot, 8, bend)

    def glare(self, f, u0, u1, v0, v1, d=.001, slot="odblask"):
        """Ukośne smugi światła na szkle, jak w rysunkowych grach."""
        if v1 - v0 > 1.8 * (u1 - u0):       # wysoka szyba: smuga tylko w górnej części
            v0 = v1 - 1.8 * (u1 - u0)
        k = min((v1 - v0) * .45, (u1 - u0) * .5)
        for a, w in ((.16, .13), (.36, .05)):
            a, w = u0 + (u1 - u0) * a, (u1 - u0) * w
            c = [(a, v0), (a + w, v0), (a + w + k, v1), (a + k, v1)]
            c = [(min(u, u1), v) for u, v in c]
            self.poly([f.P(u, v, d) for u, v in c], "@" + slot, f.n)

    def vents(self, f, u0, u1, v0, v1, n, d=0.0, slot="czarny"):
        """Rząd szczelin wentylacyjnych."""
        for i in range(n):
            v = v0 + (v1 - v0) * i / max(n - 1, 1)
            F.rb(f, u0, u1, v - .003, v + .003, d, d + .001, "@" + slot, .001)

    def cord(self, f, u, v, slot="czarny", drop=.10):
        """Zwinięty przewód z wtyczką przy tylnej ściance."""
        F.lathe(self, f.P(u, v, 0), f.n, [(.012, 0), (.011, .010), (.006, .014)], "@" + slot, 12)
        c = v - drop
        for i, q in enumerate((.034, .029)):         # dwa zwoje
            self.curve([f.P(u + q * math.sin(a), c + q * 1.25 * math.cos(a), .009 + i * .007) for a in (math.tau * j / 8 for j in range(8))], .0026, slot, 6, 3, True)
        self.curve([f.P(u, v, .012), f.P(u + .004, v - .03, .018), f.P(u, c + .040, .012)], .0026, slot, 6, 4)
        self.curve([f.P(u - .01, c - .034, .012), f.P(u - .016, c - .055, .014), f.P(u - .012, c - .07, .012)], .0026, slot, 6, 4)
        F.rb(f, u - .021, u - .003, c - .098, c - .068, .003, .021, "@" + slot, .004)
        for k in (-.016, -.008):
            F.rb(f, u + k - .0015, u + k + .0015, c - .112, c - .098, .010, .014, "@stal", .001)
        F.rb(f, u - .042, u - .022, c - .006, c + .006, .001, .022, "@tk_bordo", .003)       # opaska

    # --- zapis ---
    def write(self, path):
        super().write(path)
        raw = open(path, "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        doc, bin_ = json.loads(raw[20:20 + n]), raw[28 + n:]
        img, texs = {}, []

        def tex(f):
            if f not in img:
                img[f] = len(img)
                texs.append({"source": img[f], "sampler": 0})
            return {"index": img[f]}
        for m in doc["materials"]:
            k = m["name"]
            if k in GLASS:
                m.update(alphaMode="BLEND", doubleSided=True, pbrMetallicRoughness={"baseColorFactor": GLASS[k], "metallicFactor": 0, "roughnessFactor": .06})
                if k in ("bryla", "bryla_lodu"):                        # lód lekko świeci od środka, w cieniu nie szarzeje
                    m["emissiveFactor"] = [.10, .17, .22]
            elif k in I.ATLASES:
                m.update(alphaMode="MASK", alphaCutoff=.5, pbrMetallicRoughness={"baseColorTexture": tex(k + ".png"), "metallicFactor": 0, "roughnessFactor": .8})
            elif k in GLOW:
                m.update(emissiveFactor=GLOW[k][1], pbrMetallicRoughness={"baseColorFactor": [*GLOW[k][0], 1], "metallicFactor": 0, "roughnessFactor": .6})
            elif k == "lustro":
                m["pbrMetallicRoughness"] = {"baseColorFactor": [.55, .66, .72, 1], "metallicFactor": .2, "roughnessFactor": .2}
            elif k in ("abazur", "klosz"):
                m.update(doubleSided=True, pbrMetallicRoughness={"baseColorFactor": [.90, .80, .64, 1], "metallicFactor": 0, "roughnessFactor": .9})
            else:
                t, c, r, me = I.MATS[k]
                lin = [round(x ** 2.2, 4) for x in c] + [1]
                p = m["pbrMetallicRoughness"] = {"baseColorFactor": lin, "metallicFactor": me, "roughnessFactor": r if r is not None else I.TEX[t][3]}
                if t:
                    p["baseColorTexture"] = tex(t + ".jpg")
                    m["normalTexture"] = tex(t + "_n.png")
        if img:
            doc["images"] = [{"uri": TEXDIR + f} for f in img]
            doc["textures"], doc["samplers"] = texs, [{"magFilter": 9729, "minFilter": 9987}]
        js = json.dumps(doc, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bin_)
        fix_faces.fix(path)      # bez ścianek, przez które widać na wylot
        fix_faces.double(path)

    def scale_uv(self):
        """UV w metrach -> powtórzenia tekstury (w grze robi to materiał, tu musi siatka)."""
        for mat in [self.mat] + [m for _, m in self.parts]:
            for k, vs in mat.items():
                t = I.MATS.get(k, (None,))[0]
                if t:
                    s = 1 / I.TEX[t][0]
                    mat[k] = [v[:6] + (v[6] * s, v[7] * s) for v in vs]


    def lower(self, knots):
        """Spłaszcza mebel w pionie: [(wysokość, nowa wysokość), ...] - żeby przeszedł bokiem przez drzwi."""
        old, new = zip(*knots)
        for k, vs in self.mat.items():
            out = []
            for v in vs:
                i = min(max(int(np.searchsorted(old, v[1])), 1), len(old) - 1)
                f = (new[i] - new[i - 1]) / (old[i] - old[i - 1])
                n = V(v[3], v[4] / f, v[5])
                out.append((v[0], float(np.interp(v[1], old, new)), v[2], *(n / max(np.linalg.norm(n), 1e-9)), *v[6:]))
            self.mat[k] = out


# Drzwi pokojowe mają 0,86 m w świetle (tools/furniture/doors.py)
LOW = {"lozko_malzenskie": [(0, 0), (.50, .42), (1.06, .80)], "lozko_glamour": [(0, 0), (.58, .44), (1.20, .80)]}

ALL = {}


def item(fn):
    ALL[fn.__name__] = fn
    return fn


# --- salon ---
@item
def sofa_pastelowa(g):
    """Jej: aksamitna sofa z wałkami i toczonymi nóżkami."""
    s = "tk_roz"
    g.pad(-.98, .98, .16, .34, -.40, .40, s, .05)
    for a, b in ((-.80, -.005), (.005, .80)):
        g.pad(a, b, .33, .49, -.20, .43, s, .06, .025)
        g.pad(a + .01, b - .01, .47, .86, -.31, -.11, s, .08, .03)
    g.pad(-.90, .90, .30, .84, -.42, -.26, s, .07)
    for a, b in ((-.80, -.005), (.005, .80)):       # lamówki siedzisk i oparć
        g.loop(a + .016, b - .016, -.17, .412, .476, s)
        g.loop(a + .032, b - .032, .52, .836, -.134, s, axis="z", bend=.07)
    g.loop(-.88, .88, .33, .82, -.40, s, axis="z")
    for x in (-1, 1):
        a, b = sorted((x * .78, x * .98))
        g.pad(a, b, .20, .56, -.41, .41, s, .05)
        g.turn(x * .89, .57, -.42, [(0, -.004), (.085, 0), (.105, .02), (.105, .81), (.085, .835), (0, .84)], s, 22, (0, 0, 1))
        g.turn(x * .89, .57, .412, [(.030, 0), (.028, .008), (.012, .012), (0, .011)], s, 18, (0, 0, 1))     # guzik w wałku
        g.loop(*sorted((x * .795, x * .965)), .215, .50, .407, s, axis="z", bend=.03)
        for z in (-.32, .32):
            g.leg(x * .86, z, .17, "drewno_jasne", lean=(x * .03, .03 * np.sign(z)))
    g.pad(-.76, -.40, .50, .84, -.10, .06, "tk_krem", .06, .035)
    g.pad(.46, .78, .50, .80, -.10, .05, "tk_musztarda", .06, .035)
    g.loop(-.757, -.403, .503, .837, -.02, "tk_roz", axis="z", bend=.09); g.loop(.463, .777, .503, .797, -.025, "tk_krem", axis="z", bend=.09)
    r = random.Random(1)
    for a, b in ((-.80, -.005), (.005, .80)):       # guziki w oparciu
        for i in range(3):
            g.turn(a + (b - a) * (i + 1) / 4, .70, -.088, [(.014, 0), (.012, .008), (0, .010)], s, 10, (0, 0, 1))


@item
def fotel_uszak(g):
    s = "tk_zielen"
    g.pad(-.36, .36, .20, .38, -.34, .34, s, .05)
    g.pad(-.27, .27, .36, .50, -.18, .37, s, .06, .02)
    c = [[[V(x * (.36 if y == 0 else .31), .30 + y * .80, z - y * .14) for z in (-.34, -.18)] for y in (0, 1)] for x in (-1, 1)]
    g.soft_hexa(c, "@" + s, b=.05)
    g.pad(-.25, .25, .48, 1.02, -.27, -.13, s, .06, .03)
    g.loop(-.255, .255, -.165, .355, .487, s); g.loop(-.232, .232, .51, 1.0, -.147, s, axis="z", bend=.07)
    for i in range(3):                      # pikowanie
        for k in range(2 + i % 2):
            g.turn(-.09 * (1 + i % 2) + k * .18 if i % 2 else -.09 + k * .18, .66 + i * .11, -.106, [(.013, 0), (.011, .007), (0, .009)], s, 12, (0, 0, 1))
    g.loop(-.335, .335, .235, .36, .338, s, axis="z", bend=.03)
    for x in (-1, 1):
        a, b = sorted((x * .26, x * .38))
        g.pad(a, b, .22, .60, -.32, .33, s, .05)
        g.pad(*sorted((x * .27, x * .42)), .56, .66, -.28, .36, s, .045)
        c = [[[V(q, .55 + y * .51, z) for z in ((-.36 - y * .10), (.02 - y * .14))] for y in (0, 1)] for q in sorted((x * .27, x * .37))]
        g.soft_hexa(c, "@" + s, b=.04)
        for z in (-.27, .27):
            g.leg(x * .30, z, .21, lean=(x * .02, .03 * np.sign(z)))


@item
def fotel_rozkladany(g):
    """Jego: skórzany fotel z podnóżkiem i dźwignią."""
    s = "sk_czarna"
    g.pad(-.34, .34, .10, .32, -.36, .36, s, .04)
    g.pad(-.28, .28, .30, .50, -.22, .42, s, .08, .03)
    for i in range(3):
        g.pad(-.29, .29, .46 + i * .21, .69 + i * .21, -.36 - i * .05, -.13 - i * .05, s, .085, .03)
    g.pad(-.31, .31, .30, 1.04, -.48, -.33, s, .06)
    g.loop(-.262, .262, -.20, .402, .482, s); g.loop(-.252, .252, .138, .322, .463, s, axis="z", bend=.04)
    g.loop(-.285, .285, .33, 1.0, -.474, s, axis="z", bend=.05)
    for i in range(3):
        for x in (-.10, .10):
            g.turn(x, .575 + i * .21, -.108 - i * .05, [(.014, 0), (.011, .008), (0, .010)], s, 12, (0, .1, 1))
    for x in (-1, 1):
        g.pad(*sorted((x * .27, x * .47)), .08, .60, -.40, .38, s, .06)
        g.pad(*sorted((x * .25, x * .49)), .54, .68, -.34, .41, s, .065, .015)
    g.turn(-.46, .57, .12, [(.045, 0), (.045, .038), (.038, .038), (.036, -.0)], "czarny", 16)
    g.pad(-.27, .27, .12, .34, .36, .47, s, .05, .02)
    g.tube([(.475, .28, .10), (.51, .28, .10), (.53, .38, .13)], .011, "chrom")
    g.turn(.532, .38, .13, [(.014, 0), (.018, .04), (.012, .09), (0, .095)], "drewno_ciemne", 12, (.05, 1, .25))
    for x in (-.30, .30):
        for z in (-.30, .30):
            g.turn(x, 0, z, [(.03, 0), (.03, .10)], "czarny", 12)


@item
def stolik_kawowy(g):
    g.rbox(-.55, .55, .405, .44, -.32, .32, "drewno_jasne", .012)
    g.rbox(-.48, .48, .285, .395, -.26, .26, "drewno_biale", .006)
    f = g.front(.26)
    for x in (-.235, .235):
        g.panel(f, x - .222, x + .222, .295, .374, "drewno_biale", .014, raised=False)
        g.knob(f, x, .335, .014, "zloto", .010)
    g.rbox(-.46, .46, .115, .15, -.25, .25, "drewno_jasne", .006)
    for x in (-1, 1):
        for z in (-1, 1):
            g.leg(x * .46, z * .24, .395, "drewno_biale", .015, .026, (x * .02, z * .02))
    r = random.Random(3)
    y = .15                       # gazety na dolnej półce
    for i, s in enumerate(("tk_bordo", "papier", "bl_niebieska", "papier")):
        d = r.uniform(-.02, .02)
        g.rbox(-.30 + d, -.08 + d, y, y + .009, -.13 + d, .15 + d, s, .002)
        y += .0095


@item
def szafka_rtv_debowa(g):
    s = "drewno_jasne"
    g.rbox(-.80, .80, .46, .49, -.20, .21, s, .008)
    g.rbox(-.80, .80, .14, .165, -.20, .20, s, .005)
    for x in (-.80, -.27, .245, .775):
        g.rbox(x, x + .025, .165, .46, -.186, .20, s, .004)
    g.rbox(-.785, .785, .15, .475, -.198, -.184, "drewno_ciemne", .002)
    b = g.front(-.198, 0, True)
    for u in (-.45, 0, .45):
        F.lathe(g, b.P(u, .36, 0), b.n, [(.034, 0), (.032, .004), (.024, .004), (.024, .001), (0, .001)], "@czarny", 20)
    f = g.front(.195)
    for a, b in ((-.785, -.265), (.265, .785)):
        F.stuff(f, a + .03, b - .03, .168, .43, -.36, -.18, "papiery" if a < 0 else "garnki", 3)
        with F.leaf(g, f, a, b, .155, .455, a < 0, ((a + b) / 2, .168, -.12)):
            F.rb(f, a, b, .155, .455, 0, .018, "@drewno_biale", .005)
            n = 12
            for i in range(n):
                u = a + .02 + (b - a - .04) * (i + .5) / n
                f.box(u - .014, u + .014, .175, .435, .018, .026, "@drewno_biale", "d")
            g.knob(f, (b - .05) if a < 0 else (a + .05), .31, .026, "czarny", .012)
    g.rbox(-.245, .245, .30, .315, -.19, .19, s, .003)
    g.rbox(-.18, .16, .316, .36, -.12, .15, "bl_czarna", .006)       # dekoder
    g.turn(.12, .34, .151, [(.006, 0), (.006, .002), (0, .002)], "bl_czerwona", 8, (0, 0, 1))
    for x in (-.70, .70):
        for z in (-.13, .13):
            g.leg(x, z, .14, "drewno_ciemne", lean=(np.sign(x) * .025, np.sign(z) * .02))


@item
def telewizor_plaski(g):
    """65 cali - najdroższy przedmiot sporu."""
    g.rbox(-.62, .62, .10, .82, -.012, .018, "bl_czarna", .006)
    f = g.front(.0185)
    f.quad(-.612, .612, .125, .812, 0, "@ekran")
    g.glare(f, -.612, .612, .125, .812)
    f.box(.55, .556, .108, .113, 0, .001, "@bl_czerwona", "d")
    g.pad(-.42, .42, .16, .60, -.045, .0, "bl_czarna", .03)
    f.box(-.03, .03, .106, .114, 0, .001, "@stal", "d")
    for x in (-.40, .40):
        for z in (-.13, .13):
            g.tube([(x, .12, 0), (x + .02 * np.sign(x), .008, z)], .009, "czarny")
        g.rbox(x - .03, x + .03, .08, .13, -.02, .02, "bl_czarna", .004)
    b = g.front(-.045, 0, True)
    for i in range(9):
        b.box(-.25, .25, .38 + i * .018, .386 + i * .018, 0, .001, "@czarny", "d")
    for i in range(4):              # gniazda i naklejka znamionowa
        F.rb(b, -.30 + i * .045, -.27 + i * .045, .23, .244, 0, .002, "@chrom", .001)
        b.box(-.296 + i * .045, -.274 + i * .045, .234, .240, .002, .003, "@czarny", "d")
    F.rb(b, .12, .28, .21, .28, 0, .002, "@papier", .001)
    for i in range(4):
        b.box(.13, .25 - .03 * (i % 2), .268 - i * .014, .272 - i * .014, .002, .0025, "@tk_szary", "d")
    for u in (-.34, .34):
        for v in (.24, .53):
            F.lathe(g, b.P(u, v, 0), b.n, [(.010, 0), (.009, .003), (.004, .001), (0, .001)], "@stal", 10)


def books(g, x0, x1, y, h, z0, z1, r, lean=True):
    """Rząd książek różnej grubości i wysokości."""
    cols = ("tk_bordo", "tk_granat", "tk_zielen", "tk_musztarda", "tk_krem", "sk_braz", "tk_szary", "tk_roz")
    x = x0
    while x < x1 - .02:
        w, k = r.uniform(.018, .05), r.uniform(.70, .95) * h
        if x + w > x1 or r.random() < .03:
            break
        s, d = r.choice(cols), r.uniform(0, .03)
        g.rbox(x + .001, x + w - .001, y, y + k, z0, z1 - d, s, .004)
        g.box(x + .003, x + w - .003, y + k - .004, y + k + .0005, z0 + .004, z1 - d - .006, "@papier")
        f = g.front(z1 - d)
        for v in (.18, .80):
            f.box(x + .002, x + w - .002, y + k * v, y + k * v + .008, 0, .0008, "@zloto", "d")
        x += w
    if lean and x < x1 - .10:        # ostatnia oparta na skos
        c = [[[V(x + .012 + p * .02 + q * .06, y + q * h * .72, z) for z in (z0, z1 - .02)] for q in (0, 1)] for p in (0, 1)]
        g.soft_hexa(c, "@" + r.choice(cols), b=.004)


@item
def regal_ksiazki(g):
    s, r = "drewno_ciemne", random.Random(11)
    for x in (-.45, .425):
        g.rbox(x, x + .025, 0, 1.90, -.15, .15, s, .004)
    g.rbox(-.47, .47, 1.90, 1.93, -.16, .165, s, .008)
    g.rbox(-.43, .43, .0, .07, -.14, .135, s, .004)
    g.rbox(-.44, .44, .05, 1.90, -.15, -.14, s, .002)
    ys = [.07, .44, .80, 1.13, 1.46]
    for y in ys:
        g.rbox(-.426, .426, y, y + .022, -.14, .145, s, .003)
    tops = ys[1:] + [1.90]
    for i, (y, t) in enumerate(zip(ys, tops)):
        h = t - y - .05
        if i == 2:
            books(g, -.42, .02, y + .022, h, -.10, .11, r)
            g.turn(.22, y + .022, 0, [(0, 0), (.045, 0), (.07, .05), (.075, .10), (.045, .17), (.028, .20), (.034, .225), (.028, .225), (.02, .2)], "bl_niebieska", 20)
        elif i == 4:
            books(g, -.05, .42, y + .022, h, -.10, .11, r)
            g.rbox(-.36, -.14, y + .022, y + .30, -.03, -.01, "zloto", .006)
            q = g.front(-.0095, -.25)
            q.quad(-.09, .09, y + .045, y + .28, 0, "@papier")
        else:
            books(g, -.42, .42, y + .022, h, -.10, .11, r)


@item
def witryna(g):
    """Przeszklona witryna z porcelaną po teściowej."""
    s = "drewno_mahon"
    F.hollow(g.front(.20), -.48, .48, .08, .62, .41, "@" + s, "@drewno_ciemne", (.36,), "talerze")
    g.rbox(-.50, .50, .62, .65, -.22, .225, s, .01)
    for x in (-.46, .43):
        g.rbox(x, x + .03, .65, 1.78, -.20, .158, s, .002)
    g.rbox(-.46, .46, .65, 1.78, -.21, -.195, "drewno_ciemne", .002)
    g.rbox(-.49, .49, 1.78, 1.82, -.22, .19, s, .01)
    g.rbox(-.52, .52, 1.82, 1.87, -.23, .22, s, .018)
    f = g.front(.20)
    for x in (-.235, .235):
        with F.leaf(g, f, x - .225, x + .225, .11, .60, x < 0, (x, .36, -.13)):
            g.panel(f, x - .225, x + .225, .11, .60, s, .014); g.knob(f, x - np.sign(x) * .19, .38, .022, "zloto")
    f = g.front(.155)
    for x in (-.215, .215):
        a, b = x - .213, x + .213
        for p in ((a - (.03 if x < 0 else 0), a + .035, .66, 1.77), (b - .035, b + (.03 if x > 0 else 0), .66, 1.77), (a, b, .66, .70), (a, b, 1.72, 1.77), (a, b, 1.18, 1.20)):
            F.rb(f, *p, 0, .022, "@" + s, .004)
        f.quad(a + .03, b - .03, .69, 1.73, .010, "@szyba")
        g.knob(f, x - np.sign(x) * .19, 1.10, .022, "zloto")
    for y in (.98, 1.34):
        g.poly([V(-.43, y, -.19), V(.43, y, -.19), V(.43, y, .13), V(-.43, y, .13)], "@szyba")
        g.rbox(-.43, .43, y - .006, y, .125, .131, "szyba", .001)
    cup = [(0, 0), (.022, 0), (.022, .006), (.036, .03), (.042, .06), (.039, .06), (.032, .03), (0, .012)]
    plate = [(0, .0), (.05, .0), (.095, .016), (.095, .020), (.05, .006), (0, .006)]
    for x in (-.30, -.10, .10, .30):
        g.turn(x, .65, -.04, plate, "ceramika", 20); g.turn(x, .656, -.04, cup, "ceramika", 16)
        g.turn(x, 1.10, -.155, [(0, 0), (.06, 0), (.10, .016), (.10, .020), (.06, .006), (0, .006)], "ceramika", 22, (0, .18, 1))
        g.turn(x, 1.10, -.150, [(.075, .012), (.078, .014), (.070, .012)], "zloto", 22, (0, .18, 1))
    g.turn(-.22, 1.34, -.04, [(0, 0), (.05, 0), (.085, .04), (.09, .09), (.06, .14), (.03, .15), (.032, .16), (.012, .175), (.014, .19), (0, .20)], "ceramika", 20)
    g.tube([(-.14, 1.40, -.04), (-.10, 1.43, -.04), (-.075, 1.50, -.04)], .012, "ceramika")
    g.turn(.05, 1.34, -.04, [(0, 0), (.035, 0), (.04, .02), (.02, .06), (.055, .14), (.05, .20), (.055, .22), (.046, .2), (.01, .07)], "bl_niebieska", 18)
    g.turn(.26, 1.34, -.04, [(0, 0), (.03, 0), (.006, .012), (.006, .08), (.034, .12), (.036, .18), (.032, .18), (.03, .125), (0, .085)], "szyba", 16)
    for x in (-.42, .42):
        for z in (-.16, .15):
            g.turn(x, 0, z, [(0, 0), (.03, 0), (.042, .035), (.03, .07), (.03, .085)], s, 14)


@item
def lampa_stojaca(g):
    g.turn(0, 0, 0, [(0, 0), (.15, 0), (.15, .018), (.13, .03), (.02, .038)], "czarny", 28)
    g.tube([(0, .03, 0), (0, 1.40, 0)], .012, "zloto", 10)
    for y in (.45, .9):
        g.turn(0, y, 0, [(.012, 0), (.019, .008), (.019, .022), (.012, .03)], "zloto", 12)
    g.turn(0, 1.20, 0, [(.225, 0), (.13, .32), (.127, .32), (.221, 0)], "abazur", 32)
    for y, r in ((1.20, .225), (1.505, .135)):
        g.turn(0, y, 0, [(r, 0), (r + .004, .004), (r + .004, .012), (r - .004, .016)], "tk_bordo", 32)
    g.turn(0, 1.33, 0, [(.02, 0), (.04, .05), (.03, .09), (0, .10)], "ceramika", 14)
    for i in range(3):
        a = math.tau * i / 3
        g.tube([(0, 1.36, 0), (math.sin(a) * .165, 1.40, math.cos(a) * .165)], .0032, "zloto", 6)
    g.tube([(0, .02, -.14), (.02, .006, -.19), (.10, .006, -.16), (.17, .006, -.06), (.185, .006, .02)], .0035, "czarny", 6, .05)
    g.rbox(.172, .20, .0, .018, .015, .055, "czarny", .004)
    g.tube([(.10, 1.22, 0), (.10, 1.06, 0)], .0025, "zloto", 5)
    g.turn(.10, 1.04, 0, [(0, 0), (.009, .008), (.005, .024)], "zloto", 10)


@item
def zegar_stojacy(g):
    """Zegar po dziadku. Bije co kwadrans, także w furgonetce."""
    s = "drewno_mahon"
    g.rbox(-.27, .27, 0, .10, -.17, .17, s, .012)
    g.rbox(-.24, .24, .10, .48, -.15, .15, s, .008)
    g.panel(g.front(.15), -.19, .19, .15, .44, s, .008, .04)
    g.rbox(-.26, .26, .48, .52, -.165, .165, s, .012)
    for x in (-.19, .16):
        g.rbox(x, x + .03, .52, 1.42, -.12, .12, s, .005)
    g.rbox(-.185, .185, .52, 1.42, -.128, -.108, "drewno_ciemne", .003)
    f = g.front(.115)
    for p in ((-.188, -.12, .53, 1.41), (.12, .188, .53, 1.41), (-.12, .12, .53, .58), (-.12, .12, 1.36, 1.41)):
        F.rb(f, *p, 0, .012, "@" + s, .004)
    f.quad(-.12, .12, .58, 1.36, .004, "@szyba")
    g.tube([(0, 1.40, -.02), (0, .78, -.02)], .005, "zloto", 6)
    g.turn(0, .74, -.03, [(0, -.004), (.062, 0), (.066, .008), (.05, .016), (0, .02)], "zloto", 26, (0, 0, 1))
    for x, y in ((-.075, .95), (.075, .86)):
        g.tube([(x, 1.40, -.05), (x, y + .16, -.05)], .002, "zloto", 5)
        g.turn(x, y, -.05, [(0, -.01), (.018, 0), (.021, .01), (.021, .15), (.018, .16), (0, .168)], "zloto", 14)
    g.rbox(-.25, .25, 1.42, 1.45, -.16, .16, s, .01)
    g.rbox(-.23, .23, 1.45, 1.88, -.15, .14, s, .008)
    f = g.front(.14)
    F.rb(f, -.19, .19, 1.48, 1.86, 0, .012, "@zloto", .004)
    f.quad(-.175, .175, 1.495, 1.845, .0125, "@papier")
    c = 1.67
    for i in range(60):
        a = math.tau * i / 60
        l = .022 if i % 5 == 0 else .008
        w = .0035 if i % 5 == 0 else .0012
        o, n, t = V(math.sin(a), math.cos(a), 0), V(0, 0, 1), V(math.cos(a), -math.sin(a), 0)
        p = lambda r, k: V(0, c, .153) + o * r + t * k
        g.poly([p(.150, -w), p(.150, w), p(.150 - l, w), p(.150 - l, -w)], "@czarny", n)
    for a, l, w in ((math.radians(305), .085, .006), (math.radians(48), .125, .004)):
        o, t = V(math.sin(a), math.cos(a), 0), V(math.cos(a), -math.sin(a), 0)
        b = V(0, c, .156)
        g.poly([b - o * .02, b + t * w * 1.6 + o * l * .35, b + o * l, b - t * w * 1.6 + o * l * .35], "@czarny", V(0, 0, 1))
    g.turn(0, c, .153, [(.010, 0), (.008, .006), (0, .007)], "zloto", 12, (0, 0, 1))
    g.rbox(-.26, .26, 1.88, 1.92, -.17, .17, s, .012)
    n = 12
    for i in range(n):       # łukowy szczyt
        a, b = math.pi * i / n, math.pi * (i + 1) / n
        x0, x1 = -.24 * math.cos(a), -.24 * math.cos(b)
        y0, y1 = 1.92 + .13 * math.sin(a), 1.92 + .13 * math.sin(b)
        g.poly([V(x0, 1.92, .13), V(x1, 1.92, .13), V(x1, y1, .13), V(x0, y0, .13)], "@" + s, V(0, 0, 1))
        g.poly([V(x0, 1.92, -.13), V(x1, 1.92, -.13), V(x1, y1, -.13), V(x0, y0, -.13)], "@" + s, V(0, 0, -1))
        nn = [V(-math.cos(q), math.sin(q), 0) for q in (a, b)]
        g.poly([V(x0, y0, -.13), V(x1, y1, -.13), V(x1, y1, .13), V(x0, y0, .13)], "@" + s, nn[0] + nn[1], normals=[nn[0], nn[1], nn[1], nn[0]])
    g.turn(0, 2.04, .0, [(.02, 0), (.034, .02), (.03, .05), (.01, .07), (.006, .09), (0, .10)], "zloto", 14)


@item
def pianino(g):
    s = "drewno_mahon"
    for x in (-.74, .70):
        g.rbox(x, x + .04, .06, 1.20, -.30, .02, s, .008)
        g.rbox(x, x + .04, .56, .76, .0, .30, s, .012)
        c = x + .02
        g.rbox(c - .035, c + .035, 0, .06, -.30, .31, s, .01)
        g.turn(c, .06, .26, [(.028, 0), (.018, .03), (.03, .12), (.022, .30), (.03, .44), (.03, .50)], s, 14)
    g.rbox(-.70, .70, .08, 1.18, -.30, -.10, s, .004)
    g.rbox(-.76, .76, 1.20, 1.235, -.32, .05, s, .012)
    g.rbox(-.70, .70, .58, .635, -.10, .29, s, .006)
    f = g.front(-.10)
    for a, b in ((-.68, -.02), (.02, .68)):
        g.panel(f, a, b, .14, .54, s, .012, .05)
    g.rbox(-.70, .70, .78, 1.16, -.12, -.06, s, .008)
    F.rb(g.front(-.06), -.40, .40, .84, 1.10, 0, .012, "@" + s, .008)
    g.rbox(-.42, .42, .86, .875, -.055, .0, s, .005)       # pulpit na nuty
    for x in (-.11, .115):
        c = [[[V(x + p * .105, .876 + q * .22, z - q * .05) for z in (-.012, -.009)] for q in (0, 1)] for p in (-1, 1)]
        g.hexa(c, "@papier")
        for i in range(5):
            y = .90 + i * .035
            z = -.0085 - (y - .876) / .22 * .05
            g.poly([V(x - .085, y, z), V(x + .085, y, z), V(x + .085, y + .012, z - .0028), V(x - .085, y + .012, z - .0028)], "@tk_szary", V(0, .2, 1))
    n = 36
    w = 1.36 / n
    for i in range(n):
        x = -.68 + i * w
        g.rbox(x + .0007, x + w - .0007, .635, .662, .06, .27, "ceramika", .003)
        if i % 7 not in (2, 6) and i < n - 1:
            g.rbox(x + w - .010, x + w + .010, .655, .678, .06, .19, "czarny", .003)
    g.rbox(-.70, .70, .635, .69, .03, .06, "tk_bordo", .004)
    g.rbox(-.70, .70, .69, .72, -.06, .06, s, .006)
    for x in (-.06, .06):
        g.rbox(x - .022, x + .022, .035, .05, -.10, .03, "zloto", .006)
    for x in (-.52, .52):          # świeczniki
        g.tube([(x, 1.0, -.06), (x, 1.0, .02), (x, 1.05, .035)], .006, "zloto")
        g.turn(x, 1.05, .035, [(0, 0), (.028, .0), (.032, .01), (.012, .012), (.012, .03)], "zloto", 14)
        g.turn(x, 1.07, .035, [(.009, 0), (.009, .07), (0, .072)], "papier", 10)


@item
def akwarium(g):
    """Pełne. Z rybkami. Nikt nie pytał, jak to przewieźć."""
    g.rbox(-.42, .42, 0, .025, -.20, .20, "czarny", .005)
    g.box(-.40, .40, .025, .07, -.18, .18, "@papier")
    r = random.Random(5)
    for i in range(46):
        x, z, k = r.uniform(-.38, .38), r.uniform(-.165, .165), r.uniform(.008, .02)
        g.turn(x, .066, z, [(k, 0), (k * .8, k * .5), (0, k * .75)], r.choice(("tk_szary", "tk_krem", "pomarancz", "bl_niebieska")), 7)
    g.pad(.16, .33, .06, .21, -.09, .07, "tk_szary", .05, .02)
    g.pad(.05, .20, .06, .14, -.06, .09, "tk_szary", .04, .02)
    for _ in range(9):              # rośliny
        x, z, h = r.uniform(-.36, -.02), r.uniform(-.13, .11), r.uniform(.14, .30)
        for k in range(4):
            a, l = r.random() * 6.28, r.uniform(.02, .05)
            p = [(x, .065, z), (x + math.cos(a) * l * .4, .065 + h * .5, z + math.sin(a) * l * .4), (x + math.cos(a) * l, .065 + h * r.uniform(.8, 1), z + math.sin(a) * l)]
            g.tube(p, .004, "tk_zielen", 5)
    for x, y, z, s, d in ((-.18, .30, .06, "pomarancz", 1), (.02, .24, .09, "pomarancz", -1), (.15, .33, -.02, "zolty", 1), (-.05, .36, -.08, "bl_niebieska", -1)):
        g.turn(x, y, z, [(0, -.034), (.010, -.026), (.017, -.008), (.016, .006), (.006, .028), (0, .03)], s, 10, (-d, 0, 0))
        g.poly([V(x - d * .024, y, z), V(x - d * .050, y + .018, z), V(x - d * .050, y - .018, z)], "@" + s, V(0, 0, 1))
        g.poly([V(x - d * .024, y, z), V(x - d * .050, y + .018, z), V(x - d * .050, y - .018, z)], "@" + s, V(0, 0, -1))
        for q in (-1, 1):
            g.turn(x + d * .022, y + .004, z + q * .010, [(.003, 0), (0, .002)], "czarny", 6, (0, 0, q))
    g.rbox(-.33, -.25, .22, .42, -.178, -.135, "czarny", .006)        # filtr z rurką
    g.tube([(-.25, .40, -.155), (-.16, .40, -.155), (-.16, .37, -.14)], .006, "czarny", 8, .02)
    for i in range(7):
        g.turn(-.16 + .008 * math.sin(i * 2), .33 - i * .032, -.13 + .006 * math.cos(i * 3), [(0, -.005), (.005, 0), (0, .005)], "ceramika", 8)
    g.turn(.05, .068, .10, [(0, 0), (.034, 0), (.036, .01), (.030, .05), (.024, .055), (.024, .075), (.030, .078), (0, .079)], "drewno_ciemne", 14, (.6, 1, .3))      # zatopiona amfora
    g.box(-.40, .40, .07, .43, -.18, .18, "@woda")
    for a, b, c, d in ((-.41, .41, .19, .19), (-.41, .41, -.19, -.19), (-.41, -.41, -.19, .19), (.41, .41, -.19, .19)):
        g.poly([V(a, .025, c), V(b, .025, d), V(b, .47, d), V(a, .47, c)], "@szyba")
    for x in (-.408, .408):
        for z in (-.188, .188):
            g.rbox(x - .007, x + .007, .02, .475, z - .007, z + .007, "tk_szary", .002)
    g.glare(g.front(.1905), -.40, .40, .08, .46)
    g.rbox(-.42, .42, .47, .53, -.20, .20, "czarny", .008)
    g.rbox(-.15, .15, .53, .535, -.05, .05, "bl_czarna", .002)


# --- kuchnia ---
@item
def lodowka_retro(g):
    s = "bl_mieta"; f = g.front(.27)
    for p in ((-.32, -.285, .05, 1.72), (.285, .32, .05, 1.72), (-.32, .32, 1.665, 1.72), (-.32, .32, .05, .115), (-.30, .30, 1.085, 1.130)):
        g.pad(*p, -.32, .27, s, .017)
    g.pad(-.31, .31, .06, 1.71, -.32, -.27, s, .02); F.rb(f, -.285, .285, .115, 1.665, -.545, -.538, "@bl_biala", .001)
    for x in (-.286, .278):
        F.rb(f, x, x + .008, .115, 1.665, -.54, -.004, "@bl_biala", .001, True)
    for y in (.118, .42, .74, 1.132):
        F.rb(f, -.278, .278, y - .008, y, -.54, -.05, "@bl_biala", .002, True); F.stuff(f, -.25, .25, y, y + .28, -.50, -.26, "lodowka", int(y * 10))
    f = g.front(.345)
    for a, b, v, at in ((.10, 1.10, .93, .742), (1.115, 1.69, 1.24, 1.134)):
        with F.leaf(g, f, -.315, .315, a, b, False, (0, at, -.24)):
            g.pad(-.315, .315, a, b, .272, .345, s, .035, .006); F.rb(g.front(.272, 0, True), -.27, .27, a + .05, b - .05, 0, .006, "@bl_biala", .003)
            F.rb(f, -.265, -.235, v - .09, v + .09, 0, .012, "@chrom", .004)
            g.tube([f.P(-.25, v - .07, .01), f.P(-.25, v - .06, .05), f.P(-.25, v + .06, .05), f.P(-.25, v + .07, .01)], .012, "chrom", 10, .02)
            if a > 1:
                F.rb(f, .04, .24, 1.52, 1.565, 0, .010, "@chrom", .004)
            else:
                for x, y, c in ((.10, .84, 14), (-.02, .55, 15)):
                    g.cell(f, x, y, .20, .20, c, .012); g.turn(x, y + .18, .355, [(.014, 0), (.014, .008), (0, .010)], "bl_czerwona", 12, (0, 0, 1))
    for v in (1.108, 1.655, .14):             # zawiasy
        F.rb(f, .27, .318, v - .012, v + .012, -.03, .008, "@chrom", .004)
    F.rb(f, -.20, .20, .015, .085, -.09, -.035, "@bl_czarna", .006)
    g.vents(f, -.17, .17, .035, .070, 3, -.035, "stal")
    g.rbox(-.29, .29, .015, .06, -.28, .24, "czarny", .006)
    for x in (-.25, .25):
        for z in (-.24, .24):
            g.turn(x, 0, z, [(0, 0), (.026, 0), (.028, .008), (.020, .012), (.018, .05)], "chrom", 14)
    b = g.front(-.32, 0, True)
    g.cord(b, .20, 1.45, drop=.12)
    for i in range(14):
        g.tube([b.P(-.24, .25 + i * .075, .02), b.P(.24, .25 + i * .075, .02)], .005, "czarny", 5)
    for u in (-.24, .24):
        F.rb(b, u - .01, u + .01, .20, 1.28, 0, .025, "@czarny", .003)
    g.pad(-.24, .24, .06, .20, -.38, -.28, "czarny", .02)


@item
def pralka_ladowana(g):
    s = "bl_biala"
    g.rbox(-.30, .30, .025, .845, -.29, .27, s, .014)
    f = g.front(.27)
    F.rb(f, -.295, .295, .70, .835, 0, .014, "@" + s, .006)
    F.rb(f, -.28, -.08, .72, .815, .014, .020, "@bl_biala", .005)
    f.box(.06, .20, .745, .805, .014, .016, "@ekran", "d")
    F.lathe(g, f.P(-.01, .768, .014), f.n, [(.038, 0), (.038, .006), (.030, .010), (.028, .028), (0, .030)], "@chrom", 22)
    f.box(-.012, -.008, .772, .795, .044, .046, "@czarny", "d")
    for i in range(3):
        F.lathe(g, f.P(.225 + .0 * i, .752 + i * .024, .014), f.n, [(.008, 0), (.007, .005), (0, .006)], "@stal", 10)
    c = f.P(0, .40, 0)
    F.lathe(g, c, f.n, [(.215, 0), (.215, .012), (.200, .022), (.165, .028), (.155, .018)], "@chrom", 36)
    F.lathe(g, c, f.n, [(.155, .018), (.12, .040), (.06, .054), (0, .058)], "@ekran", 32)
    F.rb(f, .165, .20, .36, .44, .020, .040, "@bl_czarna", .006)
    F.rb(f, .14, .27, .05, .13, 0, .008, "@" + s, .004)
    F.lathe(g, f.P(.205, .09, .008), f.n, [(.016, 0), (.015, .003), (0, .003)], "@tk_szary", 14)
    F.rb(f, -.24, -.12, .735, .752, .018, .026, "@tk_szary", .004)       # uchwyt szufladki na proszek
    F.rb(f, -.27, -.13, .06, .10, 0, .002, "@bl_niebieska", .001)
    g.loop(-.285, .285, -.275, .255, .846, "tk_szary", .002)
    for x in (-.24, .24):
        for z in (-.23, .22):
            g.turn(x, 0, z, [(.022, 0), (.022, .012), (.008, .014), (.008, .03)], "czarny", 10)
    b = g.front(-.29, 0, True)
    g.tube([b.P(.18, .70, 0), b.P(.18, .70, .035), b.P(.18, .16, .035), b.P(.02, .12, .035), b.P(.02, .30, .035), b.P(.02, .34, .0)], .014, "tk_szary", 10, .06)
    g.tube([b.P(-.18, .76, 0), b.P(-.18, .76, .03), b.P(-.18, .40, .03), b.P(-.08, .40, .03), b.P(-.08, .62, .03), b.P(-.08, .66, 0)], .009, "bl_niebieska", 8, .05)
    F.lathe(g, b.P(-.18, .76, 0), b.n, [(.020, 0), (.020, .02), (.012, .022)], "@chrom", 14)
    F.rb(b, -.20, .20, .50, .67, 0, .002, "@bl_biala", .001)
    for u, v in ((-.25, .80), (.25, .80), (-.25, .08), (.25, .08)):
        F.lathe(g, b.P(u, v, 0), b.n, [(.010, 0), (.009, .004), (.004, .002), (0, .002)], "@stal", 10)
    g.cord(b, -.20, .28)


@item
def mikrofala_retro(g):
    g.pad(-.25, .25, .015, .30, -.18, .165, "bl_czerwona", .03)
    f = g.front(.165)
    F.rb(f, -.235, .10, .035, .28, 0, .022, "@bl_czerwona", .010)
    F.rb(f, -.205, .07, .065, .25, .022, .025, "@ekran", .004)
    g.tube([f.P(.085, .07, .02), f.P(.085, .08, .05), f.P(.085, .235, .05), f.P(.085, .245, .02)], .008, "chrom", 8, .012)
    F.rb(f, .125, .225, .225, .265, 0, .003, "@ekran", .001)
    b = g.front(-.18, 0, True)
    g.curve([b.P(.13, .09, .012), b.P(.13, .07, .022), b.P(.10, .045, .020), b.P(.04, .040, .018), b.P(.0, .055, .016)], .003, "czarny", 8)
    F.rb(b, -.035, .0, .044, .066, .004, .024, "@czarny", .004)
    for u, k in ((.144, "bc"), (.159, "abged"), (.183, "abcdef"), (.199, "abcdef")):      # zegar: 12:00, od zawsze
        for q in k:
            x0, x1, y0, y1 = {"a": (-.005, .005, .254, .256), "g": (-.005, .005, .244, .246), "d": (-.005, .005, .234, .236), "b": (.003, .005, .245, .256),
                              "c": (.003, .005, .234, .245), "f": (-.005, -.003, .245, .256), "e": (-.005, -.003, .234, .245)}[q]
            f.box(u + x0, u + x1, y0, y1, .003, .0036, "@pomarancz", "d")
    for v in (.240, .249):
        f.box(.170, .172, v, v + .002, .003, .0036, "@pomarancz", "d")
    g.glare(f, -.200, .065, .070, .245, .0256)
    b = g.front(-.18, 0, True)
    g.vents(b, -.18, .02, .10, .22, 7)
    F.rb(b, .07, .19, .14, .22, 0, .002, "@papier", .001)
    for i in range(4):
        b.box(.08, .17 - .02 * (i % 2), .206 - i * .016, .211 - i * .016, .002, .0025, "@tk_szary", "d")
    F.lathe(g, b.P(.13, .09, 0), b.n, [(.012, 0), (.011, .010), (.006, .014)], "@czarny", 12)
    for q in (-1, 1):
        e = Facade(g, V(q * .25, 0, 0), V(q, 0, 0), 1, 0, 1, "@stal")
        g.vents(e, -.08, .08, .06, .11, 4)
    for v in (.17, .09):
        F.lathe(g, f.P(.175, v, 0), f.n, [(.030, 0), (.028, .008), (.022, .010), (.020, .026), (0, .027)], "@chrom", 20)
        f.box(.173, .177, v, v + .018, .026, .028, "@czarny", "d")
    for x in (-.20, .20):
        for z in (-.13, .12):
            g.turn(x, 0, z, [(.014, 0), (.014, .02)], "czarny", 10)


@item
def stol_jadalny(g):
    for i in range(4):               # blat z czterech desek
        z = -.43 + .215 * i
        g.pad(-.80, .80, .705, .755, z + .0006, z + .2144, "drewno_jasne", .010)
    for x in (-.55, .55):
        g.rbox(x - .04, x + .04, .69, .706, -.38, .38, "drewno_jasne", .003)
    for z in (-.36, .335):
        g.rbox(-.70, .70, .63, .72, z, z + .025, "drewno_biale", .004)
    for x in (-.725, .70):
        g.rbox(x, x + .025, .63, .72, -.33, .33, "drewno_biale", .004)
    for x in (-.70, .70):
        for z in (-.34, .34):
            g.rbox(x - .048, x + .048, .60, .72, z - .048, z + .048, "drewno_biale", .008)
            g.turn(x, 0, z, [(0, 0), (.030, 0), (.038, .05), (.028, .09), (.030, .10), (.046, .18), (.052, .32), (.044, .46), (.032, .53), (.033, .54), (.046, .57), (.046, .60)], "drewno_biale", 20, soft=True)


@item
def krzeslo_drewniane(g):
    s = "drewno_jasne"
    g.pad(-.21, .21, .43, .465, -.20, .22, s, .016)
    g.pad(-.19, .19, .46, .50, -.17, .20, "tk_krem", .02, .010)
    g.loop(-.188, .188, -.168, .198, .480, "tk_bordo", .0035)
    for x in (-1, 1):                # troczki poduszki
        g.tube([(x * .17, .478, -.16), (x * .20, .485, -.185), (x * .205, .47, -.205), (x * .17, .468, -.21), (x * .15, .43, -.215)], .004, "tk_bordo", 6, .02)
    for x in (-1, 1):
        g.leg(x * .17, .17, .44, s, .014, .021, (x * .03, .03))
        g.leg(x * .17, -.16, .44, s, .014, .021, (x * .03, -.05))
        g.tube([(x * .185, .22, -.175), (x * .185, .22, .175)], .009, s)
        g.tube([(x * .175, .45, -.18), (x * .185, .88, -.245)], .014, s, 10)
    g.tube([(-.185, .22, 0), (.185, .22, 0)], .009, s)
    c = [[[V(x * .205, .80 + y * .10, z - y * .015) for z in (-.255, -.230)] for y in (0, 1)] for x in (-1, 1)]
    g.soft_hexa(c, "@" + s, b=.010)
    for i in range(4):
        x = -.11 + i * .073
        g.tube([(x, .45, -.18), (x, .82, -.238)], .008, s)


# --- sypialnia ---
@item
def lozko_malzenskie(g):
    """Dwuosobowe łóżko. Rozwód: kto bierze którą połowę?"""
    s = "drewno_jasne"
    g.rbox(-.84, .84, .16, .30, -.98, 1.0, s, .012)
    g.pad(-.80, .80, .27, .50, -.95, .97, "tk_biel", .06)
    g.rbox(-.87, .87, .10, 1.06, -1.05, -.98, s, .018)
    for i in range(4):
        a = -.80 + i * .40
        g.pad(a + .005, a + .395, .52, 1.02, -1.0, -.945, "tk_szary", .025, .018)
    g.pad(-.835, .835, .30, .56, -.40, 1.015, "tk_granat", .05, .02)
    g.pad(-.838, .838, .50, .585, -.56, -.28, "tk_biel", .04, .008)
    for x, t in ((-.42, "tk_roz"), (.42, "tk_granat")):
        g.pad(x - .33, x + .33, .50, .67, -.93, -.58, "tk_biel", .08, .03)
        g.pad(x - .20, x + .20, .60, .90, -.78, -.64, t, .06, .03)
    g.pad(-.70, .855, .56, .61, .50, .92, "tk_roz", .02, .008)
    g.pad(.80, .862, .40, .60, .50, .92, "tk_roz", .02)
    for i in range(14):              # frędzle narzuty
        z = .515 + i * .030
        g.rbox(.846, .858, .365, .41, z, z + .014, "tk_krem", .003)
    for x, t in ((-.42, "tk_biel"), (.42, "tk_biel")):
        g.loop(x - .325, x + .325, -.925, -.585, .585, t, .004, bend=.09)
    g.loop(-.815, .815, -.38, .995, .548, "tk_granat", .005, bend=.05)
    for i in range(3):               # pikowanie kołdry
        for k in range(2):
            g.turn(-.45 + i * .45, .574, -.05 + k * .36, [(.018, 0), (.014, .005), (0, .006)], "tk_granat", 12)
    for x in (-.76, .76):
        for z in (-.90, .90):
            g.rbox(x - .035, x + .035, 0, .17, z - .035, z + .035, "drewno_ciemne", .008)


@item
def szafa_dwudrzwiowa(g):
    s = "drewno_biale"
    F.hollow(g.front(.28), -.60, .60, .40, 1.98, .58, "@" + s, "@drewno_jasne", (), "wieszaki", .024); g.rbox(-.60, .60, .08, .41, -.30, .28, s, .008)
    g.rbox(-.57, .57, 0, .08, -.28, .25, s, .004)
    g.rbox(-.63, .63, 1.98, 2.02, -.31, .31, s, .012)
    g.rbox(-.65, .65, 2.02, 2.05, -.32, .33, s, .014)
    f = g.front(.28)
    for x in (-.297, .297):
        k = -np.sign(x)
        with F.leaf(g, f, x - .29, x + .29, .40, 1.96, x < 0, (x, .425, -.16)):
            g.panel(f, x - .29, x + .29, .40, 1.96, s, .018, .07)
            if x > 0:
                f.quad(x - .22, x + .22, .47, 1.89, .0195, "@lustro")
                g.glare(f, x - .22, x + .22, .47, 1.89, .020)
            else:
                for v in (.93, 1.42):
                    F.rb(f, x - .225, x + .225, v - .03, v + .03, .016, .0285, "@" + s, .005)
            g.pull(f, x + k * .25, 1.15, .026, .16, "zloto", True)
        for v in (.55, 1.75):
            f.box(x - k * .292 - .008, x - k * .292 + .008, v, v + .07, .0, .022, "@zloto", "d")
    with F.drawer(g, f, -.587, .587, .11, .385, .50, "@drewno_jasne", "ubrania"):
        g.panel(f, -.587, .587, .11, .385, s, .018, .05)
        for x in (-.30, .30):
            g.pull(f, x, .25, .026, .14, "zloto")
    b = g.front(-.30, 0, True)
    for u in (-.295, .295):
        g.panel(b, u - .285, u + .285, .12, 1.94, "drewno_jasne", .004, raised=False)
    F.rb(b, -.03, .03, .10, 1.96, 0, .012, "@" + s, .004)


@item
def komoda_szuflady(g):
    s = "drewno_jasne"
    g.rbox(-.50, .50, .12, .84, -.22, .194, s, .008)
    g.rbox(-.485, .485, .135, .828, .15, .199, "drewno_ciemne", .002)       # cień w szczelinach między szufladami
    g.rbox(-.53, .53, .84, .87, -.235, .235, s, .010)
    f = g.front(.20)
    for i, (a, b) in enumerate(((.14, .38), (.39, .62), (.63, .825))):
        for u in ([(-.49, .49)] if i < 2 else [(-.49, -.005), (.005, .49)]):
            with F.drawer(g, f, u[0], u[1], a, b, .36, "@drewno_jasne", "ubrania"):
                F.rb(f, u[0] + .004, u[1] - .004, a + .004, b - .004, -.005, .024, "@" + s, .007)
                for x in ((-.26, .26) if i < 2 else ((u[0] + u[1]) / 2,)):
                    g.knob(f, x, (a + b) / 2, .024, "ceramika", .017)
                if i == 0:                                              # skarpetka przytrzaśnięta szufladą
                    g.pad(.07, .135, .315, .395, .215, .240, "tk_roz", .011, .003); g.pad(.072, .133, .372, .392, .213, .243, "tk_krem", .009)
                    g.pad(.07, .185, .270, .328, .216, .242, "tk_roz", .012, .004); g.pad(.150, .188, .272, .326, .2155, .2435, "tk_krem", .012, .003)
    for x in (-.45, .45):
        for z in (-.17, .15):
            g.leg(x, z, .13, "drewno_ciemne", .016, .026, (np.sign(x) * .02, np.sign(z) * .02))
    b = g.front(-.22, 0, True)
    F.rb(b, -.47, .47, .15, .81, 0, .004, "@drewno_ciemne", .002)
    for u in (-.45, 0, .45):
        for v in (.17, .48, .79):
            F.lathe(g, b.P(u, v, .004), b.n, [(.007, 0), (.006, .002), (0, .003)], "@stal", 8)


@item
def szafka_nocna(g):
    s = "drewno_jasne"
    g.rbox(-.22, .22, .15, .50, -.19, .165, s, .008)
    g.rbox(-.205, .205, .165, .488, .13, .1695, "drewno_ciemne", .002)
    F.rb(g.front(-.19, 0, True), -.195, .195, .175, .475, 0, .004, "@drewno_ciemne", .002)
    g.rbox(-.24, .24, .50, .525, -.20, .20, s, .010)
    f = g.front(.17)
    for v0, v1, k in ((.345, .485, "papiery"), (.165, .335, "ubrania")):
        with F.drawer(g, f, -.21, .21, v0, v1, .31, "@drewno_jasne", k):
            F.rb(f, -.21, .21, v0, v1, 0, .018, "@drewno_biale", .006); g.knob(f, 0, (v0 + v1) / 2, .018, "zloto", .014)
    for x in (-.18, .18):
        for z in (-.15, .13):
            g.leg(x, z, .16, "drewno_ciemne", .012, .020, (np.sign(x) * .02, np.sign(z) * .02))


@item
def toaletka(g):
    s = "drewno_biale"
    g.rbox(-.50, .50, .70, .73, -.21, .22, s, .010)
    g.rbox(-.47, .47, .56, .70, -.19, .19, s, .006)
    f = g.front(.19)
    for x in (-.31, 0, .31):
        with F.drawer(g, f, x - .148, x + .148, .575, .69, .33, "@drewno_jasne", "papiery" if x else "sztucce"):
            g.panel(f, x - .148, x + .148, .575, .69, s, .014, .02); g.knob(f, x, .632, .016, "zloto", .012)
    for x in (-.43, .43):
        for z in (-.15, .15):
            g.turn(x, 0, z, [(0, 0), (.020, 0), (.025, .03), (.019, .06), (.032, .30), (.037, .46), (.028, .52), (.038, .56)], s, 18, soft=True)
    F.lathe(g, (0, 1.10, -.17), (0, 0, 1), [(.30, -.012), (.315, 0), (.310, .018), (.285, .024), (.275, .012)], "@zloto", 40)
    F.lathe(g, (0, 1.10, -.17), (0, 0, 1), [(.278, .012), (0, .0125)], "@lustro", 40)
    F.lathe(g, (0, 1.10, -.17), (0, 0, -1), [(.305, .010), (0, .0105)], "@" + s, 40)
    g.glare(g.front(-.156), -.17, .17, .93, 1.27)
    for x in (-.20, .20):
        g.tube([(x, .73, -.18), (x, .90, -.18)], .012, "zloto")
    for i in range(12):       # żarówki dookoła lustra
        a = math.tau * (i + .5) / 12
        g.turn(math.sin(a) * .297, 1.10 + math.cos(a) * .297, -.150, [(.014, 0), (.018, .010), (.013, .024), (0, .029)], "klosz", 10, (0, 0, 1))
    g.turn(-.34, .73, .02, [(0, 0), (.026, 0), (.030, .02), (.026, .06), (.010, .07), (.010, .085), (.018, .087), (.018, .11), (0, .112)], "tk_roz", 14)
    g.turn(-.25, .73, .08, [(0, 0), (.032, 0), (.032, .028), (.034, .03), (.034, .045), (0, .048)], "zloto", 18)
    for i, c in enumerate(("bl_czerwona", "tk_roz", "tk_bordo")):
        g.turn(.27 + i * .04, .73, .04 + .02 * (i % 2), [(0, 0), (.009, 0), (.009, .035), (.007, .036), (.007, .055), (0, .062)], c, 10)


@item
def lustro_stojace(g):
    s = "drewno_ciemne"
    c = lambda x0, x1, y0, y1, a, b: [[[V(x, y, z - (y - .10) * .10) for z in (a, b)] for y in (y0, y1)] for x in (x0, x1)]
    for p in ((-.26, -.21, .10, 1.68), (.21, .26, .10, 1.68), (-.21, .21, .10, .16), (-.21, .21, 1.62, 1.68)):
        g.soft_hexa(c(*p, .03, .065), "@" + s, b=.008)
    q = c(-.215, .215, .155, 1.625, .035, .050)
    g.poly([q[0][0][1], q[1][0][1], q[1][1][1], q[0][1][1]], "@lustro", V(0, 0, 1))
    g.poly([q[0][0][0], q[1][0][0], q[1][1][0], q[0][1][0]], "@drewno_jasne", V(0, 0, -1))
    k = c(-.20, .20, .17, 1.61, .035, .0508)
    for a, w in ((.05, .07), (.15, .03)):
        P = lambda u, t: k[0][0][1] + V(u, 0, 0) + (k[0][1][1] - k[0][0][1]) * t
        g.poly([P(a, .25), P(a + w, .25), P(a + w + .18, .62), P(a + .18, .62)], "@odblask", V(0, 0, 1))
    for t in (.33, .66):
        z = lambda y: -(y - .10) * .10
        y = .10 + 1.58 * t
        g.rbox(-.215, .215, y - .025, y + .025, .022 + z(y), .036 + z(y), s, .003)
    for x in (-.29, .29):
        g.rbox(x - .021, x + .021, .04, 1.05, -.042, .006, s, .008)
        g.rbox(x - .026, x + .026, .0, .058, -.24, .22, s, .012)
        g.turn(x + np.sign(x) * .015, .92, -.03, [(.020, 0), (.016, .02), (0, .024)], "zloto", 14, (np.sign(x), 0, 0))
    g.tube([(-.29, .12, -.02), (.29, .12, -.02)], .012, s)


# --- hobby jego / jej ---
@item
def gitara(g):
    """Gitara akustyczna na stojaku."""
    pts = []
    n = 44
    for i in range(n):
        a = math.tau * i / n
        y = -math.cos(a)
        w = .148 + .045 * (-y) - .040 * math.exp(-((y - .12) / .30) ** 2)
        pts.append((math.sin(a) * w, .36 + y * .235))
    tilt = lambda x, y, z: V(x, y, z - (y - .1) * .22)
    for z, s, h in ((.055, "drewno_jasne", 1), (-.045, "drewno_mahon", -1)):
        g.poly([tilt(x, y, z) for x, y in pts], "@" + s, V(0, .2 * h, h))
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
        nr = [F.unit(V(x, (y - .36) * .7, 0)) for x, y in ((x0, y0), (x1, y1))]
        g.poly([tilt(x0, y0, -.045), tilt(x1, y1, -.045), tilt(x1, y1, .055), tilt(x0, y0, .055)], "@drewno_mahon", nr[0] + nr[1], normals=[nr[0], nr[1], nr[1], nr[0]])
        k = [(x * 1.02, .36 + (y - .36) * 1.02) for x, y in ((x0, y0), (x1, y1))]
        g.poly([tilt(x0 * .96, .36 + (y0 - .36) * .97, .0555), tilt(x1 * .96, .36 + (y1 - .36) * .97, .0555), tilt(*k[1], .0555), tilt(*k[0], .0555)], "@tk_krem", V(0, .2, 1))
    ax = F.unit(V(0, .22, 1))
    g.turn(*tilt(0, .43, .056), [(.052, 0), (.052, .001), (.044, .001)], "tk_krem", 28, ax)
    g.turn(*tilt(0, .43, .056), [(.045, .001), (0, .0012)], "czarny", 28, ax)
    c = lambda x0, x1, y0, y1, a, b: [[[tilt(x * (1 if y == y0 else .85), y, z) for z in (a, b)] for y in (y0, y1)] for x in (x0, x1)]
    g.soft_hexa(c(-.028, .028, .50, .93, .040, .070), "@drewno_ciemne", b=.006)
    g.soft_hexa(c(-.036, .036, .93, 1.05, .036, .054), "@drewno_mahon", b=.006)
    for i in range(12):
        y = .915 - .022 * i - .0002 * i
        g.poly([tilt(-.026, y, .0705), tilt(.026, y, .0705), tilt(.026, y + .003, .0708), tilt(-.026, y + .003, .0708)], "@chrom", V(0, .2, 1))
    g.soft_hexa(c(-.055, .055, .245, .27, .055, .066), "@drewno_ciemne", b=.004)
    for i in range(6):
        x = -.020 + .008 * i
        g.tube([tilt(x * 1.2, .258, .068), tilt(x * .8, .93, .073)], .0009, "chrom", 5)
        sg, k = (-1 if i < 3 else 1), i % 3
        g.tube([tilt(sg * .030, .955 + k * .032, .045), tilt(sg * .058, .955 + k * .032, .045)], .005, "chrom", 6)
    for x in (-1, 1):
        g.tube([(x * .02, .62, -.18), (x * .17, .0, -.20)], .009, "czarny")
        g.tube([(x * .02, .62, -.18), (x * .07, .16, .02), (x * .07, .10, .13), (x * .07, .13, .14)], .008, "czarny", 6, .03)
        g.tube([(x * .07, .14, .02), (x * .15, .0, .13)], .009, "czarny")


@item
def puchar(g):
    """Mistrz osiedla w dartach 2009."""
    g.turn(0, 0, 0, [(0, 0), (.075, 0), (.075, .012), (.062, .02), (.062, .075), (.05, .085), (0, .085)], "drewno_ciemne", 24)
    f = g.front(.0625)
    F.rb(f, -.024, .024, .030, .064, -.008, .003, "@zloto", .003)
    g.turn(0, .085, 0, [(.038, 0), (.030, .012), (.012, .025), (.010, .05), (.022, .062), (.012, .075), (.030, .10), (.068, .15), (.080, .22), (.082, .265), (.088, .272), (.080, .272), (.072, .22), (.055, .15), (0, .12)], "zloto", 30, soft=True)
    for x in (-1, 1):
        g.curve([(x * .072, .325, 0), (x * .108, .340, 0), (x * .130, .305, 0), (x * .108, .245, 0), (x * .056, .222, 0)], .006, "zloto")


@item
def hantle_stojak(g):
    """Zestaw do ćwiczeń, używany raz. Waży tyle, co wygląda."""
    for x in (-.42, .42):
        g.tube([(x, .02, .24), (x, .62, -.14), (x, .02, -.24)], .020, "bl_czerwona", 10, .05)
        g.rbox(x - .03, x + .03, 0, .02, -.27, .27, "guma", .006)
    for y, z in ((.24, .145), (.50, -.02)):
        for d in (-.055, .055):
            g.rbox(-.44, .44, y - .012 + d * .5, y + .012 + d * .5, z - d - .012, z - d + .012, "bl_czarna", .005)
    for y, z, rr, m in ((.31, .15, .055, 4), (.565, -.015, .042, 5)):
        for i in range(m):
            x = -.40 + .80 * (i + .5) / m
            w = .80 / m * .40
            g.turn(x, y, z - w, [(.014, 0), (.014, w * 2)], "chrom", 10, (0, 0, 1))
            for q in (-1, 1):
                a = z + q * w - .022
                g.turn(x, y, a, [(0, -.001), (rr * .85, 0), (rr, .008), (rr, .036), (rr * .85, .044), (0, .045)], "guma", 8, (0, 0, 1))
                g.turn(x, y, z + q * (w + .0235), [(rr * .55, 0), (rr * .5, .002), (0, .002)], "chrom", 14, (0, 0, q))


@item
def rower(g):
    s = "bl_niebieska"
    R, a, b = .33, V(0, .33, .50), V(0, .33, -.50)       # przód w stronę +Z
    ax = V(1, 0, 0)
    for c in (a, b):
        n = 32
        ring = [V(0, math.cos(math.tau * i / n), math.sin(math.tau * i / n)) for i in range(n + 1)]
        for r0, t, sl in ((R - .018, .018, "guma"), (R - .042, .010, "chrom")):
            for i in range(n):
                for j in range(6):
                    q = []
                    m = []
                    for ii, jj in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        p = math.tau * jj / 6
                        nn = ring[ii] * math.cos(p) + ax * math.sin(p)
                        q.append(c + ring[ii] * r0 + nn * t); m.append(nn)
                    g.poly(q, "@" + sl, sum(m), normals=m)
        F.lathe(g, c - ax * .045, ax, [(0, 0), (.018, 0), (.022, .02), (.022, .07), (.018, .09), (0, .09)], "@chrom", 12)
        for i in range(16):
            t = math.tau * i / 16
            g.beam(c + ax * (.02 if i % 2 else -.02), c + V(0, math.cos(t), math.sin(t)) * (R - .05), .003, "@chrom")
    bb, st, hd, ht = V(0, .30, -.08), V(0, .74, -.24), V(0, .62, .30), V(0, .80, .23)
    for p, q, r in ((bb, st, .016), (bb, hd, .019), (st - V(0, .05, -.018), ht - V(0, .06, -.02), .016), (hd, ht, .020)):
        g.tube([p, q], r, s, 10)
    for x in (-.06, .06):
        o = V(x, 0, 0)
        g.tube([bb + o * .5, b + o], .009, s); g.tube([st - V(0, .06, 0) + o * .3, b + o], .008, s)
        g.tube([hd + V(x * .6, -.02, 0), a + V(x, .10, -.04), a + o], .010, s, 8, .04)
    g.tube([st, V(0, .90, -.30)], .012, "chrom")
    g.pad(-.075, .075, .89, .95, -.43, -.27, "sk_braz", .03, .008)
    g.pad(-.035, .035, .895, .945, -.30, -.12, "sk_braz", .025)
    g.tube([ht, V(0, .92, .20)], .013, "chrom")
    g.tube([V(-.27, .98, .06), V(-.25, .98, .16), V(-.06, .93, .22), V(.06, .93, .22), V(.25, .98, .16), V(.27, .98, .06)], .011, "chrom", 10, .05)
    for c, a0, a1 in ((a, -100, 62), (b, -80, 105)):
        m = 16
        W = lambda i, u: c + V(0, math.cos(t0(i)), -math.sin(t0(i))) * (R + .022 - abs(u) * .35) + ax * u
        t0 = lambda i: math.radians(a0 + (a1 - a0) * i / m)
        for i in range(m):
            for u0, u1 in ((-.036, -.014), (-.014, .014), (.014, .036)):
                q = [W(i, u0), W(i + 1, u0), W(i + 1, u1), W(i, u1)]
                o = q[0] - c
                g.poly(q, "@" + s, V(0, o[1], o[2])); g.poly(q, "@" + s, -V(0, o[1], o[2]))
    F.rb(Facade(g, V(.048, 0, 0), V(1, 0, 0), 1, 0, 1, "@stal"), .10, .47, .285, .375, -.008, .006, "@" + s, .006)
    for x in (-.06, .06):            # bagażnik z siatką
        g.tube([(x, .735, -.30), (x, .735, -.70), (x * .9, .36, -.50)], .006, "chrom", 8, .03)
    for i in range(5):
        g.tube([(-.06, .735, -.36 - i * .075), (.06, .735, -.36 - i * .075)], .0045, "chrom", 6)
    g.turn(0, .74, -.715, [(.024, 0), (.024, .008), (.014, .016), (0, .018)], "bl_czerwona", 16, (0, 0, -1))
    for x in (-1, 1):
        g.tube([V(x * .272, .98, .05), V(x * .275, .975, -.06)], .017, "sk_braz", 10)
        g.tube([bb + V(x * .03, 0, 0), bb + V(x * .06, -.13 * x, .10 * x)], .010, "chrom")
        p = bb + V(x * .10, -.13 * x, .10 * x)
        g.rbox(p[0] - .045, p[0] + .045, p[1] - .012, p[1] + .012, p[2] - .035, p[2] + .035, "guma", .005)
    F.lathe(g, bb + V(.050, 0, 0), ax, [(0, 0), (.085, 0), (.088, .003), (.085, .006), (0, .006)], "@chrom", 26)
    F.lathe(g, b + V(.028, 0, 0), ax, [(0, 0), (.035, 0), (.035, .008), (0, .008)], "@stal", 16)
    for y in (.084, -.084):
        g.beam(bb + V(.031, y, 0), b + V(.031, y * .42, 0), .006, "@czarny")
    g.tube([V(.0, .28, -.05), V(-.10, .02, -.12)], .009, "chrom")
    g.turn(0, .80, .27, [(0, 0), (.026, .005), (.042, .04), (.042, .055), (0, .058)], "chrom", 18, (0, 0, 1))
    g.turn(.10, .955, .205, [(.022, 0), (.022, .01), (.014, .022), (0, .026)], "chrom", 14)


@item
def maszyna_do_szycia(g):
    s = "bl_czarna"
    g.rbox(-.24, .24, 0, .055, -.11, .11, "drewno_mahon", .010)
    g.rbox(-.22, .22, .055, .075, -.09, .09, s, .006)
    g.pad(.09, .19, .07, .30, -.055, .055, s, .03)
    g.pad(-.19, .19, .235, .325, -.045, .045, s, .035)
    g.pad(-.205, -.115, .15, .325, -.045, .045, s, .03)
    g.tube([(-.16, .15, 0), (-.16, .085, 0)], .005, "chrom", 8)
    g.rbox(-.175, -.145, .078, .084, -.02, .03, "chrom", .002)
    g.rbox(-.20, -.09, .075, .078, -.07, .07, "chrom", .001)
    g.turn(.19, .27, 0, [(.018, 0), (.018, .012), (.062, .014), (.066, .02), (.066, .03), (.058, .034), (.02, .034), (.016, .042), (0, .044)], "chrom", 28, (1, 0, 0))
    g.tube([(.225, .315, .0), (.262, .315, .0)], .008, "drewno_jasne", 8)
    g.turn(.05, .325, 0, [(.004, 0), (.004, .012), (.019, .013), (.019, .018), (.013, .02), (.013, .055), (.019, .057), (.019, .062), (.004, .062), (.004, .075), (0, .076)], "bl_czerwona", 14)
    g.tube([(.05, .37, .012), (-.10, .34, .03), (-.16, .30, .048), (-.16, .16, .006)], .0011, "bl_czerwona", 5)
    f = g.front(.0455)
    F.rb(f, -.08, .08, .262, .298, 0, .001, "@zloto", .001)
    f.box(-.15, .15, .255, .257, 0, .001, "@zloto", "d")
    g.turn(-.16, .30, .044, [(.018, 0), (.016, .008), (.006, .010), (.006, .018), (0, .019)], "chrom", 14, (0, 0, 1))
    g.poly([V(-.24, .0795, -.02), V(-.02, .0795, -.02), V(-.02, .0795, .14), V(-.24, .0795, .14)], "@tk_roz", V(0, 1, 0))
    g.pad(-.24, -.02, .02, .082, .108, .122, "tk_roz", .007, .004)


@item
def manekin(g):
    """Manekin krawiecki - w ciemnym korytarzu wygląda jak ktoś."""
    rings = [(.62, .118, .080), (.66, .150, .100), (.74, .162, .112), (.84, .150, .104), (.95, .115, .088), (1.04, .128, .098), (1.13, .150, .118), (1.20, .152, .114), (1.28, .160, .092), (1.33, .135, .078), (1.37, .072, .062), (1.41, .050, .050), (1.46, .046, .046)]
    n = 28
    P = [[V(math.sin(math.tau * i / n) * rx, y, math.cos(math.tau * i / n) * rz) for i in range(n + 1)] for y, rx, rz in rings]

    def nrm(k, i):
        a, b = P[max(k - 1, 0)][i], P[min(k + 1, len(P) - 1)][i]
        c, d = P[k][(i - 1) % n], P[k][(i + 1) % n]
        return F.unit(np.cross(d - c, b - a)) * (1 if np.dot(np.cross(d - c, b - a), P[k][i] - V(0, P[k][i][1], 0)) > 0 else -1)
    for k in range(len(P) - 1):
        for i in range(n):
            q = [(k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i)]
            m = [nrm(a, b) for a, b in q]
            g.poly([P[a][b] for a, b in q], "@tk_krem", sum(m), normals=m)
    g.poly(P[0][:-1], "@drewno_ciemne", V(0, -1, 0))
    g.turn(0, 1.46, 0, [(.050, 0), (.052, .01), (.03, .025), (.012, .035), (.02, .055), (0, .07)], "drewno_ciemne", 18)
    for x in (-1, 1):
        g.turn(x * .148, 1.262, 0, [(.050, 0), (.046, .012), (0, .014)], "drewno_ciemne", 18, (x, .25, 0))
    g.tube([(0, .10, 0), (0, .63, 0)], .016, "drewno_ciemne", 10)
    g.turn(0, .30, 0, [(.016, 0), (.032, .02), (.030, .06), (.016, .08)], "drewno_ciemne", 14)
    for i in range(3):
        a = math.tau * i / 3 + .52
        g.tube([(0, .16, 0), (math.sin(a) * .12, .13, math.cos(a) * .12), (math.sin(a) * .23, .02, math.cos(a) * .23)], .014, "drewno_ciemne", 8, .05)
    T = [(-.062, .98, .118), (-.066, 1.13, .138), (-.074, 1.24, .122), (-.072, 1.325, .088), (-.076, 1.375, .040), (-.066, 1.402, -.012), (-.030, 1.412, -.060), (.030, 1.412, -.060), (.066, 1.402, -.012), (.076, 1.375, .040), (.072, 1.325, .088), (.074, 1.24, .122), (.066, 1.13, .138), (.060, 1.05, .124)]
    T = [V(*q) for q in T]
    Q = []
    for a, b, c, d in zip([T[0]] + T, T, T[1:], T[2:] + [T[-1]]):        # gładka taśma miernicza
        for i in range(5):
            t = i / 5
            Q.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    Q.append(T[-1])
    for i, (a, b) in enumerate(zip(Q, Q[1:])):
        o = F.unit(V(a[0], .06 if a[1] > 1.3 else 0, a[2]))
        side = F.unit(np.cross(b - a, o)) * .011
        o = o * .004
        g.poly([a - side + o, a + side + o, b + side + o, b - side + o], "@zolty", o); g.poly([a - side, a + side, b + side, b - side], "@zolty", -o)
        for q in (-1, 1):
            g.poly([a + side * q, a + side * q + o, b + side * q + o, b + side * q], "@zolty", side * q)
        k = a + o * 1.15
        w = F.unit(b - a) * .0016
        g.poly([k + side, k + side * (.1 if i % 5 == 0 else .5), k + side * (.1 if i % 5 == 0 else .5) + w, k + side + w], "@czarny", o)
    f = g.front(.0)
    for y, z in ((1.10, .112), (1.0, .094), (.90, .0975), (.80, .1085)):           # szew na środku
        g.turn(0, y, z, [(.007, 0), (.005, .004), (0, .005)], "tk_bordo", 8, (0, 0, 1))


# --- drobnica i pakunki ---
@item
def walizka(g):
    s = "sk_braz"
    g.pad(-.34, .34, .02, .47, -.105, .105, s, .035)
    for z in (-.006,):
        g.pad(-.344, .344, .016, .474, z - .004, z + .016, "czarny", .008)
    for x in (-.34, .34):
        for y in (.02, .47):
            for z in (-.1, .1):
                a, b = sorted((x, x - np.sign(x) * .06)); c, d = sorted((y, y + (.06 if y < .2 else -.06))); e, f = sorted((z, z - np.sign(z) * .04))
                g.pad(a - (.004 if x < 0 else 0), b + (.004 if x > 0 else 0), c - (.004 if y < .2 else 0), d + (.004 if y > .2 else 0), e - (.007 if z < 0 else 0), f + (.007 if z > 0 else 0), "sk_czarna", .02, mid=1)
    f = g.front(.105)
    for x in (-.20, .20):
        for bk in (f, g.front(-.105, 0, True)):
            F.rb(bk, x - .019, x + .019, .045, .445, -.002, .006, "@sk_czarna", .002)
        for y in (.0165, .4675):
            g.rbox(x - .019, x + .019, y, y + .007, -.078, .078, "sk_czarna", .002)
        for z in (-1, 1):
            for y in (.031, .459):
                c = [[[V(x + p, y + (q if y > .2 else -q) * .0115 + (r - .5) * .012 * (1 if y > .2 else -1), z * (.0945 - (q - .0) * .013 + (r - .5) * .012)) for r in (0, 1)] for q in (-1, 1)] for p in (-.019, .019)]
                g.soft_hexa(c, "@sk_czarna", b=.002)
        F.rb(f, x - .026, x + .026, .385, .425, .004, .012, "@zloto", .003)
    g.tube([(-.09, .465, 0), (-.08, .515, 0), (.08, .515, 0), (.09, .465, 0)], .012, "sk_czarna", 10, .03)
    g.cell(f, .03, .14, .19, .19, 8, .004)
    g.cell(f, -.09, .06, .12, .12, 5, .005)
    for x in (-.055, .055):          # zamki przy rączce
        F.rb(f, x - .022, x + .022, .415, .452, -.004, .010, "@zloto", .003)
        F.lathe(g, f.P(x, .427, .010), f.n, [(.007, 0), (.006, .004), (0, .005)], "@czarny", 10)


@item
def skrzynia_wiano(g):
    s = "drewno_ciemne"
    for i in range(4):
        y = .04 + i * .085
        g.rbox(-.48, .48, y, y + .083, -.25, .25, s, .006)
    n = 9
    for i in range(n):
        a, b = math.pi * i / n, math.pi * (i + 1) / n
        c = [[[V(x, .38 + .13 * r * math.sin(q), -.255 * r * math.cos(q)) for r in (.90, 1.0)] for q in (a, b)] for x in (-.485, .485)]
        g.soft_hexa(c, "@" + s, b=.004)
    for x in (-.482, .482):
        pts = [V(x * .995, .38 + .12 * math.sin(math.pi * i / n), -.235 * math.cos(math.pi * i / n)) for i in range(n + 1)]
        g.poly(pts, "@" + s, V(x, 0, 0))
    for x in (-.36, .36):
        F.rb(g.front(.25), x - .022, x + .022, .04, .38, 0, .006, "@bl_czarna", .002)
        F.rb(g.front(-.25, 0, True), x - .022, x + .022, .04, .38, 0, .006, "@bl_czarna", .002)
        for i in range(n):
            a, b = math.pi * i / n, math.pi * (i + 1) / n
            c = [[[V(x + q0, .38 + .13 * r * math.sin(q), -.255 * r * math.cos(q)) for r in (1.0, 1.03)] for q in (a, b)] for q0 in (-.022, .022)]
            g.hexa(c, "@bl_czarna")
        for y in (.08, .21, .33):
            g.turn(x, y, .256, [(.008, 0), (.006, .005), (0, .006)], "zloto", 8, (0, 0, 1))
    f = g.front(.25)
    F.rb(f, -.05, .05, .27, .40, 0, .012, "@zloto", .005)
    f.box(-.006, .006, .30, .33, .012, .013, "@czarny", "d")
    for x in (-1, 1):
        g.tube([(x * .48, .27, -.07), (x * .515, .25, -.06), (x * .515, .22, 0), (x * .515, .25, .06), (x * .48, .27, .07)], .008, "bl_czarna", 8, .02)
    for x in (-.42, .42):
        g.rbox(x - .04, x + .04, 0, .04, -.22, .22, s, .008)
    b = g.front(-.25, 0, True)
    for u in (-.20, .20):
        for v in (.31, .385):
            F.rb(b, u - .035, u + .035, v, v + .06, 0, .010, "@zloto", .003)
        g.tube([b.P(u - .036, .378, .010), b.P(u + .036, .378, .010)], .007, "zloto", 10)
    for x in (-1, 1):                # okute narożniki
        for z in (-1, 1):
            g.pad(*sorted((x * .44, x * .488)), .036, .10, *sorted((z * .21, z * .258)), "bl_czarna", .012)
            g.turn(x * .465, .068, z * .258, [(.007, 0), (.005, .004), (0, .005)], "zloto", 8, (0, 0, z))


def wedding(g, cell):
    w, h, t = .27, .60, .048
    for y0, y1, x0, x1 in ((0, t, -w, w), (h - t, h, -w, w), (0, h, -w, -w + t), (0, h, w - t, w)):       # rama z profilem
        k = .0 if x1 - x0 > .3 else .0015
        g.pad(x0, x1, y0, y1, -.020, .020 + k, "zloto", .012)
        d = .013
        if x1 - x0 > .3:
            g.rbox(x0 + t, x1 - t, (y1 - d) if y0 == 0 else y0, y1 if y0 == 0 else y0 + d, .012, .027, "zloto", .003)
        else:
            g.rbox((x1 - d) if x0 < 0 else x0, x1 if x0 < 0 else x0 + d, y0 + t - d, y1 - t + d, .012, .027, "zloto", .003)
    for x in (-w + t / 2, w - t / 2):
        for y in (t / 2, h - t / 2):
            g.turn(x, y, .020, [(.021, 0), (.020, .005), (.012, .007), (.010, .012), (0, .014)], "zloto", 18, (0, 0, 1))
    b = g.front(-.016, 0, True)
    for u in (-.17, .17):
        F.lathe(g, b.P(u, .44, 0), b.n, [(.011, 0), (.009, .006), (0, .007)], "@stal", 12)
    g.tube([b.P(-.17, .44, .006), b.P(0, .485, .006), b.P(.17, .44, .006)], .002, "stal", 6, .02)
    F.rb(b, -.10, .10, .12, .20, 0, .001, "@papier", .001)
    for i in range(3):
        b.box(-.08, .06 - .03 * (i % 2), .178 - i * .02, .182 - i * .02, .001, .0015, "@tk_granat", "d")
    g.rbox(-.235, .235, .035, .565, -.016, .002, "karton", .002)
    f = g.front(.003)
    f.quad(-.226, .226, .034, .566, 0, "@drewno_ciemne")
    g.cell(f, 0, .06, .44, .48, cell, .002)
    f.quad(-.226, .226, .034, .566, .008, "@szyba")
    g.glare(f, -.22, .22, .05, .55, .009)


@item
def obraz_ona(g):
    """Zdjęcie ślubne, jej połowa."""
    wedding(g, 0)


@item
def obraz_on(g):
    wedding(g, 1)


@item
def grill(g):
    """Kociołek na trzech nogach - jedyna rzecz, o którą nikt się nie kłóci."""
    g.turn(0, .55, 0, [(0, 0), (.10, .01), (.20, .07), (.255, .16), (.262, .20), (.250, .20), (.0, .19)], "bl_czarna", 34, soft=True)
    g.turn(0, .757, 0, [(.264, 0), (.262, .015), (.235, .10), (.15, .175), (.05, .205), (0, .208)], "bl_czerwona", 34, soft=True)
    g.turn(0, .742, 0, [(.258, 0), (.272, .002), (.276, .010), (.274, .020), (.256, .024)], "chrom", 36)
    for x in (-.04, .04):
        g.tube([(x, .955, 0), (x, 1.0, 0)], .005, "chrom", 6)
    g.tube([(-.06, 1.0, 0), (.06, 1.0, 0)], .013, "drewno_jasne", 10)
    g.turn(.12, .925, .06, [(.028, 0), (.028, .005), (0, .006)], "chrom", 14, (.5, 1, .25))
    for i in range(3):
        a = math.tau * i / 3 + math.pi / 6
        g.tube([(math.sin(a) * .17, .62, math.cos(a) * .17), (math.sin(a) * .27, .06 if i else .02, math.cos(a) * .27)], .012, "chrom", 8)
        if i:
            c = V(math.sin(a) * .27, .06, math.cos(a) * .27)
            g.turn(c[0] - .02, .06, c[2], [(0, 0), (.055, 0), (.06, .006), (.06, .034), (.055, .04), (0, .04)], "guma", 18, (1, 0, 0))
    g.turn(0, .845, .243, [(.036, 0), (.036, .010), (.030, .012), (.030, .009), (0, .009)], "chrom", 22, (0, .38, 1))        # termometr
    g.turn(0, .848, .2525, [(.029, 0), (0, .0005)], "papier", 20, (0, .38, 1))
    g.turn(0, .848, .2527, [(.0045, 0), (.003, .004), (0, .005)], "bl_czerwona", 8, (0, .38, 1))
    g.turn(0, .22, 0, [(0, 0), (.15, 0), (.17, .012), (.165, .012), (.15, .004), (0, .004)], "chrom", 26)
    for s in (-1, 1):
        g.tube([(s * .255, .70, -.06), (s * .315, .71, -.06), (s * .315, .71, .06), (s * .255, .70, .06)], .010, "drewno_jasne", 8, .02)


def carton(g, cell, tape):
    g.rbox(-.24, .24, 0, .352, -.18, .18, "karton", .004)
    for z in (-1, 1):                 # klapy z grubością tektury
        c = [[[V(x, y + .0035 * t, z * (.0025 + t * .176)) for t in (0, 1)] for y in (.345, .3605)] for x in (-.239, .239)]
        g.soft_hexa(c, "@karton", b=.001)
    g.box(-.235, .235, .348, .3545, -.004, .004, "@drewno_ciemne")
    g.rbox(-.2425, .2425, .3595, .3625, -.030, .030, tape, .0008)
    for x in (-1, 1):                 # postrzępione końce taśmy
        for k in range(5):
            g.box(*sorted((x * .2404, x * .2425)), .272 + .006 * (k % 2), .362, -.030 + k * .012, -.018 + k * .012, "@" + tape)
    f = g.front(.18)
    for u in (.15, .185):             # tą stroną do góry
        f.box(u - .004, u + .004, .035, .062, 0, .0008, "@drewno_ciemne", "d")
        g.poly([f.P(u - .013, .060, .0008), f.P(u + .013, .060, .0008), f.P(u, .080, .0008)], "@drewno_ciemne", f.n)
    f.box(.132, .203, .024, .029, 0, .0008, "@drewno_ciemne", "d")
    for s in (-1, 1):
        f = g.front(s * .18, 0, s < 0)
        g.cell(f, .0, .08, .22, .22, cell, .002)
        q = Facade(g, V(s * .24, 0, 0), V(s, 0, 0), 1, 0, 1, "@karton")
        F.rb(q, -.052, .052, .193, .232, 0, .0012, "@drewno_ciemne", .002)
        F.rb(q, -.045, .045, .199, .226, .0008, .0016, "@czarny", .002)


@item
def pudlo_jej(g):
    carton(g, 2, "tk_roz")


@item
def pudlo_jego(g):
    carton(g, 3, "tasma")


@item
def gramofon(g):
    g.rbox(-.23, .23, .02, .12, -.18, .18, "drewno_mahon", .010)
    g.pad(-.205, .205, .110, .124, -.155, .155, "bl_czarna", .005)
    g.turn(-.045, .124, 0, [(.150, 0), (.152, .004), (.150, .014), (0, .014)], "chrom", 40)
    g.turn(-.045, .138, 0, [(.146, 0), (.146, .003), (.140, .0035), (.055, .0035)], "czarny", 40)
    for r in (.075, .095, .115, .13):
        g.turn(-.045, .1415, 0, [(r, 0), (r + .0015, .0006), (r + .003, 0)], "sk_czarna", 40)
    g.turn(-.045, .1414, 0, [(.052, 0), (0, .0004)], "bl_czerwona", 28)
    g.turn(-.045, .1414, 0, [(.004, 0), (.003, .010), (0, .011)], "chrom", 8)
    g.turn(.165, .124, -.11, [(.028, 0), (.028, .018), (.016, .022), (.016, .040), (0, .042)], "chrom", 20)
    g.tube([(.165, .158, -.15), (.165, .158, -.02), (.09, .150, .075)], .005, "chrom", 8, .04)
    g.rbox(.065, .10, .143, .156, .070, .095, "czarny", .003)
    for x in (.14, .19):
        g.turn(x, .124, .13, [(.012, 0), (.011, .012), (0, .013)], "chrom", 12)
    for x in (-.19, .19):
        for z in (-.14, .14):
            g.turn(x, 0, z, [(.018, 0), (.018, .02)], "guma", 12)
    c = [[[V(x, .12 + (y * .33), -.18 - y * .10 + z) for z in (0, .004)] for y in (0, 1)] for x in (-.23, .23)]
    g.hexa(c, "@szyba")
    B = lambda x, y, d=0: V(x, .12 + y * .33, -.178 - y * .10 + d)      # rama pokrywy, zawiasy, smuga
    g.tube([B(-.23, .02), B(-.23, 1), B(.23, 1), B(.23, .02), B(-.23, .02)], .004, "tk_szary", 8, .02)
    for a, w in ((-.15, .08), (-.03, .03)):
        g.poly([B(a, .06, .005), B(a + w, .06, .005), B(a + w + .13, .94, .005), B(a + .13, .94, .005)], "@odblask", V(0, .3, 1))
    for x in (-.15, .15):
        g.rbox(x - .022, x + .022, .098, .135, -.192, -.172, "czarny", .004)
    b = g.front(-.18, 0, True)
    g.vents(b, -.08, .08, .05, .08, 4)
    for u, k in ((.12, "bl_czerwona"), (.145, "papier")):
        F.lathe(g, b.P(u, .065, 0), b.n, [(.008, 0), (.008, .008), (.004, .008), (0, .004)], "@" + k, 12)


@item
def wazon(g):
    """Prezent ślubny, którego nikt nie lubi, a oboje chcą."""
    g.turn(0, 0, 0, [(0, 0), (.07, 0), (.075, .012), (.055, .03), (.11, .13), (.125, .21), (.10, .30), (.055, .36), (.048, .40), (.075, .44), (.080, .445), (.070, .445), (.042, .40), (.045, .36), (0, .30)], "bl_niebieska", 32, soft=True)
    for y, r in ((.13, .1105), (.21, .1255), (.30, .1010)):
        g.turn(0, y - .004, 0, [(r - .002, 0), (r + .0015, .002), (r + .0015, .007), (r - .002, .009)], "zloto", 32)
    for x in (-1, 1):
        g.curve([(x * .035, .385, 0), (x * .100, .398, 0), (x * .148, .350, 0), (x * .142, .285, 0), (x * .095, .255, 0)], .008, "zloto")
        g.turn(x * .108, .262, 0, [(.016, 0), (.014, .006), (0, .009)], "zloto", 14, (x, .25, 0))
    for i in range(10):              # malowany wzór między obręczami
        a = math.tau * i / 10
        n = V(math.sin(a), .22, math.cos(a))
        g.turn(math.sin(a) * .1225, .172, math.cos(a) * .1225, [(.016, 0), (.013, .0025), (0, .003)], "tk_krem", 12, (n[0], -.19, n[2]))
        g.turn(math.sin(a) * .1245, .1715, math.cos(a) * .1245, [(.006, 0), (0, .003)], "bl_czerwona", 8, (n[0], -.19, n[2]))


# --- graty babci (stają jeden na drugim) ---
@item
def gazety(g):
    """Związana sterta gazet od 1974 roku."""
    r = random.Random(21)
    y = 0
    while y < .36:
        t = r.uniform(.012, .030)
        dx, dz = r.uniform(-.012, .012), r.uniform(-.012, .012)
        g.rbox(-.20 + dx, .20 + dx, y, y + t - .001, -.145 + dz, .145 + dz, r.choice(("papier", "papier", "tk_krem", "tk_szary", "papier", "tk_musztarda")), .003)
        y += t
    top = y
    for i, (z, w) in enumerate(((.10, .30), (.06, .24), (.03, .24), (0, .24), (-.03, .24))):     # nagłówek i tekst
        g.box(-.16, -.16 + w, top - .001, top + .0004, z - (.012 if i == 0 else .004), z + (.012 if i == 0 else .004), "@czarny" if i == 0 else "@tk_szary")
    for a in (-.09, .09):
        g.tube([(a, -.0 + .004, .160), (a, top + .004, .158), (a, top + .004, -.158), (a, .004, -.160)], .0029, "drewno_jasne", 6)
    g.tube([(-.216, .02, 0), (-.214, top + .004, 0), (.214, top + .004, 0), (.216, .02, 0)], .0029, "drewno_jasne", 6)
    g.box(.085, .165, top - .001, top + .0006, -.075, .035, "@tk_szary")          # zdjęcie na pierwszej stronie
    g.box(.092, .158, top, top + .0009, -.030, .028, "@tk_granat")
    g.turn(.125, top, -.032, [(.018, .0010), (0, .0012)], "papier", 14)
    for x in (-.09, .09):             # supełki
        g.turn(x, top + .004, 0, [(0, -.004), (.010, 0), (.009, .004), (0, .005)], "drewno_jasne", 10)
        for q in (-1, 1):
            g.tube([(x, top + .004, 0), (x + q * .018, top + .005, .012), (x + q * .035, top + .003, .02)], .0028, "drewno_jasne", 6, .01)


@item
def sloiki(g):
    """Skrzynka przetworów: ogórki, śliwki, dżem i kapusta. Część z nich pamięta PRL."""
    s = "drewno_jasne"
    for z in (-.158, .146):
        for y in (.018, .096):
            g.rbox(-.236, .236, y, y + .058, z, z + .012, s, .003)
    for x in (-.236, .224):
        for y in (.018, .096):
            g.rbox(x, x + .012, y, y + .058, -.146, .146, s, .003)
    for x in (-.219, .207):
        for z in (-.146, .134):
            g.rbox(x, x + .012, .0, .150, z, z + .012, "drewno_ciemne", .002)
    for i in range(4):
        z = -.140 + i * .074; g.rbox(-.226, .226, .004, .016, z, z + .060, s, .002)
    for x in (-.213, .213):
        for y in (.047, .125):
            for q in (-1, 1):
                g.turn(x, y, q * .1585, [(.005, 0), (.004, .002), (0, .003)], "stal", 8, (0, 0, q))
    r = random.Random(5); kinds = ["ogorki", "sliwki", "dzem", "kapusta", "ogorki", "brzoskwinie", "buraki", "ogorki", "dzem", "brzoskwinie", "sliwki", "ogorki"]
    for i in range(4):
        for j in range(3):
            k = kinds[i * 3 + j]; t = r.uniform(-.5, .5); n = V(math.sin(t), 0, math.cos(t)); F.jar(g, V(-.162 + i * .108, .017, -.094 + j * .094), n, k, .041, .150, r.random() < .55, r.choice(("krata_czerwona", "krata_niebieska")), i * 3 + j, 11, True)


@item
def glosnik_hifi(g):
    """Kolumna hi-fi z osiemdziesiątego ósmego: fornir, czarny front, dwa głośniki i maskownica, którą zgubiono."""
    w, h, d = .155, .52, .145
    g.pad(-w, w, .022, h, -d, d - .018, "drewno_mahon", .010); g.pad(-w + .010, w - .010, .032, h - .010, d - .030, d, "bl_czarna", .008)
    for x in (-w + .035, w - .035):
        for z in (-d + .035, d - .045):
            g.turn(x, 0, z, [(0, 0), (.018, 0), (.020, .004), (.017, .024), (0, .024)], "guma", 14); g.turn(x, .010, z, [(.0201, 0), (.0205, .002), (.0201, .004)], "chrom", 14)
    f = g.front(d)
    def driver(y, r, cone, cap, bolts):
        k = r * .20; F.lathe(g, f.P(0, y, 0), f.n, [(r + .004, 0), (r + .001, k)], "@chrom", 44); c = f.P(0, y, k)          # wystający kosz robi miejsce na głębię membrany
        F.lathe(g, c, f.n, [(r, 0), (r, .007), (r - .004, .010), (r * .90, .010), (r * .885, .004)], "@chrom", 44)                         # kosz
        F.lathe(g, c, f.n, [(r * .885, .004), (r * .85, .012), (r * .80, .0135), (r * .75, .011), (r * .72, .002)], "@guma", 44)             # gumowe zawieszenie
        F.lathe(g, c, f.n, [(r * .72, .002), (r * .50, -k * .5), (r * .30, -k * .95)], "@" + cone, 44); [F.lathe(g, c, f.n, [(r * q, -k * (.70 - q) / .42 + .0016), (r * (q - .022), -k * (.722 - q) / .42 + .0016)], "@czarny", 40) for q in (.62, .52, .42)]
        F.lathe(g, c, f.n, [(r * .32, -k * .95), (r * .30, -k * .50), (r * .22, -k * .18), (r * .10, -k * .04), (0, 0)], "@" + cap, 30)
        for i in range(bolts):
            t = math.tau * (i + .5) / bolts; F.lathe(g, f.P(r * .945 * math.cos(t), y + r * .945 * math.sin(t), k + .010), f.n, [(.0055, 0), (.0050, .0025), (.0025, .003), (.0022, .001), (0, .001)], "@czarny", 10)
    driver(.170, .112, "tk_szary", "bl_czarna", 8); driver(.352, .060, "zolty", "bl_czarna", 6)
    c = f.P(0, .452, 0); F.lathe(g, c, f.n, [(.038, 0), (.038, .005), (.034, .007), (.018, .001)], "@bl_czarna", 30); F.lathe(g, c, f.n, [(.018, .001), (.017, .007), (.010, .012), (0, .014)], "@zloto", 24)        # kopułka wysokotonowa
    for q in (-1, 1):                                                    # tunele bas-refleks i pokrętło
        o = f.P(q * .108, .388, 0); F.lathe(g, o, f.n, [(.022, 0), (.022, .010), (.018, .012), (.014, .002)], "@chrom", 22); F.lathe(g, o, f.n, [(.0145, .002), (0, .002)], "@czarny", 18)
    o = f.P(.108, .452, 0); F.lathe(g, o, f.n, [(.016, 0), (.015, .012), (.012, .014), (0, .014)], "@chrom", 20); F.rb(f, .1065, .1095, .455, .467, .014, .0155, "@bl_czerwona", .0006); [F.lathe(g, f.P(.108 + .023 * math.cos(t), .452 + .023 * math.sin(t), 0), f.n, [(.0018, .0008), (0, .001)], "@bl_biala", 6) for t in (math.pi * (1.25 - 1.5 * i / 8) for i in range(9))]
    F.rb(f, -.140, -.078, .440, .464, 0, .004, "@zloto", .0015); F.rb(f, -.136, -.082, .444, .460, .0035, .0048, "@bl_czarna", .0008)          # tabliczka
    for i in range(4):
        F.rb(f, -.131 + i * .0118, -.123 + i * .0118, .4485, .4555, .0045, .0056, "@zloto", .0005)
    b = g.front(-d, 0, True); F.rb(b, -.045, .045, .10, .17, 0, .005, "@bl_czarna", .003)
    for i, k in enumerate(("bl_czerwona", "bl_czarna")):
        F.lathe(g, b.P(-.020 + i * .040, .135, .005), b.n, [(.010, 0), (.010, .012), (.007, .016), (0, .016)], "@" + k, 14)
    g.curve([b.P(-.020, .135, .020), b.P(-.030, .09, .045), b.P(-.060, .03, .030), b.P(-.110, .008, .035), b.P(-.080, .006, .075)], .004, "czarny", 8)


@item
def krasnal(g):
    """Krasnal ogrodowy. Babcia mówi do niego Zdzisiu."""
    g.turn(0, 0, 0, [(0, 0), (.13, 0), (.14, .015), (.13, .03), (0, .032)], "tk_zielen", 22)
    for x in (-.05, .05):
        g.pad(x - .042, x + .042, .025, .085, -.05, .09, "sk_braz", .028)
    g.turn(0, .07, 0, [(.085, 0), (.115, .06), (.112, .14), (.085, .22), (.055, .25), (0, .26)], "bl_niebieska", 24, soft=True)
    g.turn(0, .145, 0, [(.112, 0), (.118, .004), (.118, .022), (.112, .026)], "sk_czarna", 24)
    F.rb(g.front(.114), -.018, .018, .143, .175, 0, .008, "@zloto", .003)
    g.turn(0, .30, .0, [(0, 0), (.05, .008), (.074, .05), (.07, .10), (.04, .13), (0, .135)], "skora_twarz", 20, soft=True)
    g.pad(-.055, .055, .225, .345, .02, .085, "tk_biel", .03, .008)
    g.pad(-.05, .05, .335, .36, .055, .088, "tk_biel", .012)
    g.turn(0, .37, .066, [(.0, 0), (.016, .004), (.02, .014), (.014, .026), (0, .03)], "skora_twarz", 12, (0, 0, 1), True)
    for x in (-.026, .026):
        g.turn(x, .388, .066, [(.008, 0), (.006, .005), (0, .006)], "czarny", 10, (0, .1, 1))
    g.turn(0, .395, 0, [(.080, 0), (.084, .01), (.072, .03), (.05, .10), (.026, .17), (.004, .24), (0, .242)], "bl_czerwona", 22, (0, 1, -.10), True)
    for s in (-1, 1):
        g.tube([(s * .095, .285, 0), (s * .150, .22, .03), (s * .135, .19, .095)], .026, "bl_niebieska", 10, .04)
        g.turn(s * .140, .19, .108, [(0, -.02), (.022, -.008), (.024, .008), (0, .026)], "skora_twarz", 10, (-s * .3, -.2, 1), True)
    g.tube([(.155, .035, .105), (.155, .42, .105)], .008, "drewno_ciemne", 10)
    g.pad(.117, .193, .025, .115, .095, .118, "stal", .012)       # szpadel wbity w trawę
    g.pad(.120, .190, .405, .427, .094, .116, "drewno_ciemne", .010)
    g.pad(-.072, .072, .262, .385, -.082, -.03, "tk_biel", .035, .006)      # włosy z tyłu
    for s_ in (-1, 1):
        g.pad(*sorted((s_ * .052, s_ * .082)), .30, .39, -.05, .03, "tk_biel", .015)
        g.pad(*sorted((s_ * .006, s_ * .058)), .328, .352, .064, .096, "tk_biel", .012)      # wąsy
        g.pad(*sorted((s_ * .012, s_ * .040)), .402, .410, .060, .074, "tk_biel", .004)
    for y in (.195, .225):
        g.turn(0, y, .100, [(.008, 0), (.007, .004), (0, .005)], "zloto", 10, (0, .2, 1))


@item
def maszyna_do_pisania(g):
    s = "tk_zielen"
    s = "bl_mieta"
    g.pad(-.19, .19, .012, .10, -.17, .17, s, .025)
    c = [[[V(x, .09 + y * .06, (-.15 if z == 0 else .02 - y * .05)) for z in (0, 1)] for y in (0, 1)] for x in (-.18, .18)]
    g.soft_hexa(c, "@" + s, b=.012)
    g.turn(-.235, .165, -.07, [(0, 0), (.016, 0), (.018, .006), (.018, .025), (.010, .028), (.010, .04), (.021, .042), (.021, .43), (.010, .432), (.010, .442), (.018, .445), (.018, .465), (0, .47)], "czarny", 16, (1, 0, 0))
    g.poly([V(-.12, .17, -.095), V(.12, .17, -.095), V(.12, .36, -.125), V(-.12, .36, -.125)], "@papier", V(0, 0, 1))
    g.poly([V(-.12, .17, -.095), V(.12, .17, -.095), V(.12, .36, -.125), V(-.12, .36, -.125)], "@papier", V(0, 0, -1))
    for i in range(3):
        y = .33 - i * .022
        z = -.095 - (y - .17) / .19 * .03 + .001
        g.poly([V(-.09, y, z), V(.09 - .05 * (i == 2), y, z), V(.09 - .05 * (i == 2), y + .005, z), V(-.09, y + .005, z)], "@czarny", V(0, 0, 1))
    for j in range(4):
        z, y = .040 + j * .031, .138 - j * .011
        g.rbox(-.170, .170, .085, y - .012, z - .015, z + .015, "bl_czarna", .003)
        if j == 3:
            g.rbox(-.09, .09, y - .012, y + .002, z - .009, z + .009, "tk_krem", .005)
            continue
        for i in range(10):
            x = -.150 + i * .032 + j * .006
            g.turn(x, y - .014, z, [(.004, 0), (.004, .010), (.0115, .011), (.0125, .015), (.0115, .018), (0, .0185)], "bl_czerwona" if j == 0 and i == 9 else "tk_krem", 12)
    F.rb(g.front(.17), -.055, .055, .040, .066, 0, .003, "@zloto", .002)
    for x in (-.13, .13):              # szpule taśmy
        g.turn(x, .148, -.075, [(.030, 0), (.030, .008), (.010, .010), (.010, .014), (0, .015)], "czarny", 18)
    g.tube([(-.235, .165, -.06), (-.27, .185, -.02), (-.275, .19, .03)], .006, "chrom", 8, .02)
    for x in (-.15, .15):
        for z in (-.13, .13):
            g.turn(x, 0, z, [(.016, 0), (.016, .015)], "guma", 10)


@item
def parasole(g):
    """Stojak z parasolami, żaden się nie otwiera."""
    g.turn(0, 0, 0, [(0, 0), (.12, 0), (.125, .01), (.13, .46), (.136, .47), (.126, .48), (.118, .46), (.112, .02), (0, .02)], "zloto", 26)
    for y in (.06, .40):
        g.turn(0, y, 0, [(.122, 0), (.133, .003), (.133, .015), (.122, .018)], "drewno_ciemne", 28)
    for i, (a, s, k) in enumerate(((.3, "bl_czerwona", .070), (2.2, "tk_granat", .078), (4.0, "tk_musztarda", .066), (5.3, "tk_zielen", .074))):
        o, t = V(math.sin(a) * .035, .03, math.cos(a) * .035), V(math.sin(a) * k, .62, math.cos(a) * k)
        d = F.unit(t - o)
        g.turn(*o, [(0, 0), (.006, 0), (.012, .06), (.034, .40), (.028, .55), (.010, .60)], s, 9, tuple(d))
        e = o + d * .60
        g.turn(*(o + d * .47), [(.036, 0), (.037, .004), (.036, .016), (.033, .018)], "tk_krem", 12, tuple(d))
        g.curve([e, e + d * .13, e + d * .185 + V(.012, 0, 0), e + d * .20 + V(.034, 0, 0), e + d * .18 + V(.056, 0, 0), e + d * .13 + V(.060, 0, 0)], .0085, "drewno_ciemne", 10, 4)


# --- Willa Influencerki ---
@item
def sofa_modulowa(g):
    """Biała sofa z trzech wielkich poduch; nikt na niej nie siada, bo się brudzi."""
    s = "tk_biel"
    for x in (-1.02, 1.02):
        for z in (-.36, .36):
            g.turn(x, 0, z, [(0, 0), (.030, 0), (.034, .02), (.034, .06)], "zloto", 14)
    g.rbox(-1.10, 1.10, .055, .12, -.44, .44, "drewno_jasne", .012)
    for i in range(3):
        a = -1.13 + i * .7533
        b = a + .7533
        g.pad(a + .003, b - .003, .11, .29, -.46, .47, s, .07, .012)
        g.pad(a + .006, b - .006, .28, .45, -.24, .49, s, .08, .022)
        g.pad(a + .003, b - .003, .24, .80, -.48, -.19, s, .12, .025)
        g.loop(a + .05, b - .05, -.20, .455, .285, "tk_krem", .005, "y", .06)
        for k in range(3):                    # pikowanie oparcia
            x = a + .19 + k * .187
            F.lathe(g, (x, .60, -.170), (0, 0, 1), [(.017, 0), (.015, .008), (.006, .012), (0, .012)], "@tk_krem", 14)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 1.13, sx * .91))
        g.pad(x0, x1, .26, .60, -.40, .46, s, .10, .015)
    # poduszki: serce i dwa wałki
    g.pad(-.84, -.44, .44, .82, -.17, .00, "tk_pudr", .075, .04)
    g.loop(-.82, -.46, .46, .80, -.085, "bl_roz", .005, "z", .07)
    g.pad(.36, .70, .44, .76, -.16, -.01, "tk_lila", .07, .035)
    F.lathe(g, (.66, .53, .14), (.86, 0, -.5), [(0, -.02), (.05, -.02), (.078, .0), (.082, .03), (.082, .29), (.078, .32), (.05, .34), (0, .34)], "@tk_krem", 24)
    # koc rzucony na podłokietnik, z frędzlami
    g.pad(-1.155, -.885, .585, .625, -.22, .20, "tk_pudr", .018)
    g.pad(-1.165, -1.125, .30, .615, -.22, .20, "tk_pudr", .018)
    for i in range(11):
        z = -.205 + i * .039
        g.tube([(-1.150, .305, z), (-1.154, .245, z + .004)], .0045, "tk_pudr", 6)
    b = g.front(-.482, 0, True)
    for u in (-.753, 0, .753):
        g.cell if False else F.rb(b, u - .05, u + .05, .33, .37, -.004, .002, "@tk_krem", .002)


@item
def stolik_marmurowy(g):
    """Okrągły stolik: marmurowy blat na ryflowanym bębnie, na nim taca do zdjęć."""
    g.turn(0, 0, 0, [(0, 0), (.27, 0), (.285, .012), (.285, .035), (.27, .045)], "zloto", 40)
    for i in range(28):
        a = math.tau * i / 28
        g.turn(.255 * math.cos(a), .04, .255 * math.sin(a), [(.030, 0), (.030, .30)], "gips", 9)
    g.turn(0, .04, 0, [(.25, 0), (.25, .30)], "gips", 30)
    g.turn(0, .325, 0, [(.27, 0), (.285, .008), (.285, .022), (.27, .03)], "zloto", 40)
    g.turn(0, .35, 0, [(0, 0), (.41, 0), (.435, .010), (.445, .028), (.440, .048), (.42, .060), (0, .062)], "marmur", 48)
    # złota taca, świeca, książka "na pokaz"
    t = .411
    g.turn(-.10, t, .05, [(0, 0), (.165, 0), (.175, .006), (.178, .022), (.168, .022), (.164, .008), (0, .008)], "zloto", 32)
    g.turn(-.16, t + .008, .06, [(0, 0), (.044, 0), (.048, .008), (.048, .085), (.043, .090), (.040, .078), (0, .076)], "bl_roz", 24)
    g.tube([(-.16, t + .080, .06), (-.158, t + .100, .06)], .0025, "czarny", 6)
    F.lathe(g, (-.16, t + .045, .108), (0, 0, 1), [(.022, 0), (.021, .002), (0, .002)], "@papier", 20)
    g.ball(-.045, t + .034, .10, .026, .026, .026, "gips"); g.ball(-.045, t + .078, .10, .021, .021, .021, "gips")      # figurka z kulek
    g.ball(-.045, t + .112, .10, .015, .015, .015, "zloto")
    g.rbox(.10, .33, t, t + .034, -.17, .13, "papier", .004)
    g.rbox(.094, .334, t + .030, t + .042, -.176, .136, "tk_pudr", .003); g.rbox(.094, .334, t - .001, t + .008, -.176, .136, "tk_pudr", .003)
    g.rbox(.12, .31, t + .040, t + .064, -.14, .10, "papier", .004); g.rbox(.114, .314, t + .060, t + .070, -.146, .106, "bl_czarna", .003)
    g.box(.15, .28, t + .0695, t + .0705, -.06, -.04, "@zloto"); g.box(.15, .24, t + .0695, t + .0705, -.03, -.02, "@zloto")


@item
def fotel_jajo(g):
    """Wiszący fotel z rattanu: połowa zdjęć na profilu powstała właśnie tu."""
    m = "bl_biala"
    ring = [(.44 * math.cos(a), .022, .40 * math.sin(a) + .02) for a in (math.tau * i / 16 for i in range(16))]
    g.curve(ring, .019, m, 12, 3, True)
    g.tube([(-.40, .022, -.10), (.40, .022, -.10)], .015, m, 10)
    g.curve([(0, .022, -.38), (0, .30, -.50), (0, 1.00, -.56), (0, 1.62, -.46), (0, 1.90, -.20), (0, 1.90, .02), (0, 1.84, .05)], .024, m, 14, 7)
    for i in range(5):                   # łańcuch i sprężyna
        g.curve([(.012 * math.cos(a), 1.80 - i * .030 + .020 * math.sin(a), .05 + (.012 * math.cos(a) if i % 2 else 0)) if i % 2 == 0 else (0, 1.80 - i * .030 + .020 * math.sin(a), .05 + .012 * math.cos(a)) for a in (math.tau * k / 8 for k in range(8))], .0035, "stal", 6, 2, True)
    # kosz: elipsoida z otworem z przodu
    cy, rx, ry, rz, cz = 1.02, .47, .66, .40, .05
    top = cy + ry
    P_ = lambda th, ph: (rx * math.sin(th) * math.sin(ph), cy + ry * math.cos(th), cz - rz * math.sin(th) * math.cos(ph))     # ph = 0 z tyłu
    op = lambda th: math.pi - max(0.0, (math.sin(min(max((th - .38) / 1.80, 0), 1) * math.pi)) ** .55) * 1.35           # do jakiego kąta sięga plecionka
    for i in range(-9, 10):              # pręty pionowe
        k = i / 9
        q = [P_(th, k * op(th)) for th in (.10 + 2.92 * j / 14 for j in range(15))]
        g.snake(q, [.0105] * len(q), "rattan", 5, 2)
    for j in range(1, 17):               # splot poziomy
        th = .12 + 2.88 * j / 17
        q = [P_(th, k * op(th)) for k in (-1 + 2 * q / 12 for q in range(13))]
        g.snake(q, [.0095] * len(q), "rattan", 5, 2)
    rim = [P_(th, op(th)) for th in (.38 + 1.80 * j / 12 for j in range(13))]
    g.curve(rim, .017, "rattan", 12, 4); g.curve([(-x, y, z) for x, y, z in rim], .017, "rattan", 12, 4)
    g.turn(0, top - .03, .05, [(.050, 0), (.052, .02), (.030, .045), (.014, .06), (0, .06)], "rattan", 20)
    # poducha siedziska i oparcia
    g.ball(0, .56, .10, .335, .115, .285, "tk_biel", 24, 9)
    g.pad(-.26, .26, .60, 1.12, -.235, -.05, "tk_biel", .085, .035)
    g.loop(-.23, .23, .63, 1.09, -.055, "tk_krem", .005, "z", .09)
    for u, v in ((-.10, .78), (.10, .78), (-.10, .96), (.10, .96)):
        F.lathe(g, (u, v, -.024), (0, 0, 1), [(.015, 0), (.013, .008), (0, .011)], "@tk_krem", 12)
    g.pad(.02, .26, .66, .88, -.02, .11, "tk_pudr", .055, .03)


def tripod(g, x, z, h, slot, r=.21, y1=.42):
    """Statyw: rura i trzy rozstawione nogi z gumkami."""
    g.tube([(x, .17, z), (x, h, z)], .0115, slot, 12)
    g.turn(x, y1 - .035, z, [(.018, 0), (.026, .006), (.026, .05), (.018, .056)], "czarny", 16)
    g.turn(x, .20, z, [(.016, 0), (.024, .006), (.024, .036), (.016, .042)], "czarny", 16)
    for i in range(3):
        a = math.tau * i / 3 + math.pi / 2
        c, s = math.cos(a), math.sin(a)
        g.tube([(x + .018 * c, y1 - .01, z + .018 * s), (x + r * c, .014, z + r * s)], .0085, slot, 10)
        g.tube([(x + .018 * c, .22, z + .018 * s), (x + r * .60 * c, .014 + (y1 - .024) * .42, z + r * .60 * s)], .006, slot, 8)
        g.ball(x + r * c, .016, z + r * s, .020, .016, .020, "guma", 12, 7)


@item
def lampa_pierscieniowa(g):
    """Ring light: światło, bez którego nie ma śniadania."""
    tripod(g, 0, 0, 1.36, "bl_czarna", .30, .50)
    for y in (.80, 1.10):
        g.turn(0, y, 0, [(.014, 0), (.022, .006), (.022, .045), (.014, .05)], "czarny", 16)
        g.tube([(.02, y + .025, 0), (.058, y + .025, 0)], .005, "stal"); g.ball(.066, y + .025, 0, .014, .018, .010, "czarny", 12, 7)
    c, R = 1.60, .225
    pt = lambda r, z, k=24: [(r * math.sin(math.tau * i / k), c + r * math.cos(math.tau * i / k), z) for i in range(k)]
    F.lathe(g, (0, c, -.026), (0, 0, 1), [(R - .040, 0), (R + .040, 0), (R + .048, .008), (R + .048, .040), (R + .040, .046), (R + .034, .046)], "@bl_biala", 56)
    F.lathe(g, (0, c, -.026), (0, 0, 1), [(R - .034, .046), (R - .040, .046), (R - .048, .040), (R - .048, .008), (R - .040, 0)], "@bl_biala", 56)
    F.lathe(g, (0, c, .010), (0, 0, 1), [(R + .036, 0), (R + .028, .010), (R, .015), (R - .028, .010), (R - .036, 0)], "@swiatlo", 56)
    g.rbox(-.030, .030, c - R - .095, c - R - .020, -.030, .020, "czarny", .006)
    # uchwyt i telefon pośrodku
    g.curve([(0, c - R + .03, -.03), (0, c - .13, -.055), (0, c - .06, -.030)], .007, "czarny", 10)
    g.rbox(-.024, .024, c - .085, c + .085, -.028, -.008, "czarny", .005)
    g.pad(-.046, .046, c - .092, c + .092, -.010, .008, "bl_roz", .010)
    f = g.front(.0085)
    g.poly([f.P(u, c + v, 0) for u, v in ((-.040, -.084), (.040, -.084), (.040, .084), (-.040, .084))], "@ekran", f.n)
    f.box(-.012, .012, c + .068, c + .076, 0, .0008, "@czarny", "d")
    g.turn(0, c - .060, .0088, [(.013, 0), (.012, .001), (0, .001)], "bl_czerwona", 16, (0, 0, 1))         # nagrywanie
    g.heart(f, 0, c + .015, .020, "tk_pudr", .001)
    b = g.front(-.026, 0, True)
    F.rb(b, -.06, .06, c + R - .030, c + R + .030, 0, .020, "@czarny", .006)
    g.vents(b, -.04, .04, c + R - .015, c + R + .015, 4, .020, "stal")
    # pilot na kablu
    g.curve([(.02, 1.36, -.03), (.07, 1.20, -.02), (.05, 1.02, .02), (.045, .92, .025)], .0035, "czarny", 8)
    g.rbox(.030, .060, .84, .92, .012, .030, "czarny", .004); g.turn(.045, .895, .030, [(.006, 0), (0, .002)], "bl_czerwona", 10, (0, 0, 1)); g.turn(.045, .870, .030, [(.006, 0), (0, .002)], "bl_biala", 10, (0, 0, 1))


@item
def tlo_foto(g):
    """Tło do zdjęć na dwóch statywach: róż pastelowy, rolka papieru, klamerki."""
    H, w = 2.02, .70
    for s in (-1, 1):
        tripod(g, s * .82, -.18, H, "bl_czarna", .19, .40)
        g.turn(s * .82, 1.20, -.18, [(.014, 0), (.022, .006), (.022, .045), (.014, .05)], "czarny", 16)
        g.rbox(s * .82 - .020, s * .82 + .020, H - .01, H + .05, -.205, -.155, "czarny", .005)
        g.ball(s * .82, .05, .015, .055, .050, .050, "guma", 14, 8)                 # worek z piaskiem na nodze
        g.ball(s * .82, .05, -.05, .055, .050, .050, "guma", 14, 8)
        g.tube([(s * .82, .095, -.05), (s * .82, .115, -.018), (s * .82, .095, .015)], .006, "tk_szary")
    g.tube([(-.86, H + .02, -.18), (.86, H + .02, -.18)], .013, "stal", 12)
    F.lathe(g, (-w - .03, H + .02, -.18), (1, 0, 0), [(.014, 0), (.036, 0), (.036, .03), (.052, .03), (.052, 2 * w + .03), (.036, 2 * w + .03), (.036, 2 * w + .06), (.014, 2 * w + .06)], "@bl_roz", 24)
    # papier: zwis i łagodny podjazd na podłogę
    q = [(H + .02, -.128), (1.6, -.128), (1.0, -.126), (.52, -.122), (.33, -.110), (.19, -.075), (.09, -.010), (.035, .085), (.012, .20), (.008, .34), (.008, .50)]
    for (y0, z0), (y1, z1) in zip(q, q[1:]):
        n = F.unit(V(0, z1 - z0, y0 - y1)); n = n if n[2] + n[1] > 0 else -n
        for d, sl in ((0, "tk_pudr"), (-.004, "papier")):
            e = n * d
            g.poly([V(-w, y0, z0) + e, V(w, y0, z0) + e, V(w, y1, z1) + e, V(-w, y1, z1) + e], "@" + sl, n if d == 0 else -n)
    for s in (-1, 1):                    # klamerki i taśma na podłodze
        g.rbox(s * .60 - .018, s * .60 + .018, H - .10, H - .035, -.132, -.110, "zolty", .004)
        g.rbox(s * .60 - .012, s * .60 + .012, H - .045, H - .005, -.128, -.106, "czarny", .003)
        g.rbox(s * .60 - .07, s * .60 + .07, .008, .0105, .44, .515, "tasma", .001)
    f = g.front(-.124)
    for u, v, r, c in ((-.38, 1.52, .13, "tk_biel"), (.34, 1.25, .17, "tk_lila"), (-.22, .92, .09, "tk_lila"), (.10, 1.66, .07, "tk_biel"), (.42, .80, .07, "tk_biel")):
        F.lathe(g, f.P(u, v, .001), f.n, [(r, 0), (r - .004, .002), (0, .002)], "@" + c, 36)


def stroke(g, pts, r, slot):
    g.curve(pts, r, slot, 10, 4)


@item
def neon_lajk(g):
    """Neon na płycie z pleksi: LAJK i serce, na złotych nóżkach."""
    for x in (-.36, .36):
        g.rbox(x - .022, x + .022, 0, .034, -.09, .09, "zloto", .006)
        g.rbox(x - .022, x + .022, .02, .12, -.016, .016, "zloto", .005)
    for z in (-.007, .007):
        g.poly([V(-.47, .06, z), V(.47, .06, z), V(.47, .50, z), V(-.47, .50, z)], "@szyba", V(0, 0, z))
    for a, b in (((-.47, .06), (.47, .06)), ((.47, .06), (.47, .50)), ((.47, .50), (-.47, .50)), ((-.47, .50), (-.47, .06))):
        g.tube([(*a, 0), (*b, 0)], .007, "bl_biala", 10)
    for x in (-.44, .44):
        for y in (.09, .47):
            F.lathe(g, (x, y, .007), (0, 0, 1), [(.012, 0), (.012, .006), (.008, .009), (0, .009)], "@zloto", 14)
    z, r = .026, .0095
    T_ = lambda *p: g.tube([(x, y, z) for x, y in p], r, "neon", 12, .02)
    T_((-.38, .43), (-.38, .15), (-.24, .15))
    T_((-.20, .15), (-.115, .43), (-.03, .15)); T_((-.165, .25), (-.065, .25))
    T_((.02, .43), (.13, .43)); g.curve([(.085, .43, z), (.085, .30, z), (.085, .20, z), (.055, .155, z), (.015, .165, z), (.002, .20, z)], r, "neon", 12, 5)
    T_((.18, .43), (.18, .15)); T_((.30, .43), (.185, .285), (.31, .15))
    h = [(.375 + .0036 * 16 * math.sin(t) ** 3, .275 + .0036 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)), z) for t in (math.tau * i / 24 for i in range(24))]
    g.curve(h, .0075, "swiatlo", 10, 3, True)
    for x, y in ((-.38, .40), (-.27, .15), (-.115, .41), (-.04, .18), (.085, .33), (.18, .40), (.28, .18), (.375, .235)):       # dystanse
        F.lathe(g, (x, y, .007), (0, 0, 1), [(.006, 0), (.006, .014)], "@stal", 8)
    b = g.front(-.007, 0, True)
    F.rb(b, -.09, .09, .09, .15, 0, .026, "@bl_biala", .006)
    F.rb(b, -.02, .02, .112, .128, .026, .029, "@bl_czerwona", .002)
    g.curve([(.09, .12, -.018), (.20, .10, -.030), (.33, .05, -.035), (.36, .012, -.06)], .0035, "czarny", 8)
    g.curve([(.0, .15, -.012), (.0, .30, -.014), (.0, .44, -.012)], .0025, "czarny", 6)


@item
def popiersie(g):
    """Gipsowy klasyk w okularach i z gumą balonową, na marmurowej kolumnie."""
    g.rbox(-.19, .19, 0, .055, -.19, .19, "marmur", .010); g.turn(0, .05, 0, [(.165, 0), (.172, .015), (.165, .032), (.140, .040)], "marmur", 32)
    for i in range(16):
        a = math.tau * i / 16
        g.turn(.118 * math.cos(a), .085, .118 * math.sin(a), [(.022, 0), (.020, .60)], "gips", 9)
    g.turn(0, .085, 0, [(.118, 0), (.112, .60)], "gips", 24)
    g.turn(0, .68, 0, [(.125, 0), (.160, .012), (.166, .03), (.150, .045)], "marmur", 32); g.rbox(-.18, .18, .72, .775, -.18, .18, "marmur", .010)
    y = .775
    g.turn(0, y, .0, [(0, 0), (.085, 0), (.090, .012), (.062, .035), (.052, .06), (.066, .085)], "gips", 28)
    c = "gips"
    g.loft([((0, y + .080, 0), (.055, 0, 0), (0, 0, .045)), ((0, y + .105, .004), (.115, 0, 0), (0, 0, .072)), ((0, y + .150, .004), (.150, 0, 0), (0, 0, .088)),
            ((0, y + .190, .0), (.146, 0, 0), (0, 0, .080)), ((0, y + .215, -.004), (.100, 0, 0), (0, 0, .064)), ((0, y + .235, -.004), (.062, 0, 0), (0, 0, .056)),
            ((0, y + .265, .002), (.052, 0, 0), (0, 0, .052)), ((0, y + .30, .006), (.056, 0, 0), (0, 0, .054))], c, 28)
    hy = y + .395
    g.loft([((0, hy - .125, .042), (.030, 0, 0), (0, 0, .034)), ((0, hy - .110, .030), (.052, 0, 0), (0, 0, .060)), ((0, hy - .070, .016), (.076, 0, 0), (0, 0, .084)), ((0, hy - .020, .008), (.088, 0, 0), (0, 0, .098)),
            ((0, hy + .040, .0), (.090, 0, 0), (0, 0, .102)), ((0, hy + .085, -.006), (.076, 0, 0), (0, 0, .086)), ((0, hy + .112, -.010), (.046, 0, 0), (0, 0, .052)), ((0, hy + .122, -.012), (.004, 0, 0), (0, 0, .004))], c, 28)
    g.snake([(0, hy + .015, .100), (0, hy - .010, .116), (0, hy - .035, .124)], [.010, .013, .017], c, 12)          # nos
    for s in (-1, 1):
        g.ball(s * .012, hy - .037, .112, .010, .008, .011, c, 10, 6)
        g.snake([(s * .092, hy + .012, .0), (s * .101, hy - .005, -.008), (s * .094, hy - .028, .002)], [.012, .014, .009], c, 10)     # uszy
    r = random.Random(5)
    for lat in range(5):                 # loki
        th = .22 + lat * .30
        n = max(5, int(15 * math.sin(th) + 2))
        for i in range(n):
            a = math.tau * (i + .5 * (lat % 2)) / n
            zf = math.sin(th) * math.cos(a)
            if zf > .55 and lat > 2:
                continue
            q = .021 + r.uniform(-.002, .003)
            g.ball(.090 * math.sin(th) * math.sin(a), hy + .030 + .092 * math.cos(th), -.004 + .102 * zf, q, q, q, c, 9, 6)
    g.snake([(-.062, hy + .072, .070), (0, hy + .088, .092), (.062, hy + .072, .070)], [.007, .007, .007], "zloto", 10)      # wieniec
    # okulary, guma
    for s in (-1, 1):
        g.pad(s * .041 - .034, s * .041 + .034, hy - .014, hy + .034, .094, .108, "bl_roz", .012)
        f = g.front(.1082, s * .041)
        F.rb(f, -.026, .026, hy - .007, hy + .027, 0, .001, "@bl_czarna", .006)
        g.glare(f, -.026, .026, hy - .007, hy + .027, .0016)
        g.tube([(s * .074, hy + .018, .100), (s * .094, hy + .018, .050), (s * .099, hy + .008, -.010)], .0045, "bl_roz", 8)
    g.tube([(-.010, hy + .016, .108), (.010, hy + .016, .108)], .0045, "bl_roz", 8)
    g.ball(0, hy - .070, .098, .024, .010, .010, c, 12, 6)
    g.ball(0, hy - .072, .138, .036, .036, .036, "tk_pudr", 18, 10); F.lathe(g, (-.016, hy - .056, .166), (-.4, .4, .8), [(.008, 0), (0, .001)], "@bl_biala", 10)
    f = g.front(.1815)
    F.rb(f, -.06, .06, .735, .760, 0, .003, "@zloto", .002)


@item
def stojak_ubran(g):
    """Wieszak na kółkach: wszystko raz założone, metki schowane."""
    r = random.Random(12)
    z0 = "zloto"
    for s in (-1, 1):
        g.tube([(s * .60, .075, -.20), (s * .60, .075, .20)], .013, z0, 12)
        g.tube([(s * .60, .075, 0), (s * .60, 1.55, 0)], .013, z0, 12)
        g.ball(s * .60, 1.56, 0, .024, .024, .024, z0)
        for z in (-.20, .20):
            g.turn(s * .60, .045, z, [(.012, 0), (.014, .02), (.012, .035)], "stal", 12)
            F.lathe(g, (s * .60 - .012, .031, z), (1, 0, 0), [(0, 0), (.028, 0), (.031, .004), (.031, .020), (.028, .024), (0, .024)], "@guma", 20)
    g.tube([(-.60, 1.50, 0), (.60, 1.50, 0)], .013, z0, 12)
    for z in (-.15, .15):
        g.tube([(-.60, .15, z), (.60, .15, z)], .010, z0, 10)
        for s in (-1, 1):
            g.tube([(s * .60, .15, 0), (s * .60, .15, z)], .010, z0, 10)
    wear = [("tk_pudr", 1.00, .20), ("tk_biel", .62, .21), ("tk_lila", .98, .19), ("bl_czarna", .66, .22), ("tk_musztarda", .60, .20), ("tk_biel", 1.05, .19), ("bl_roz", .58, .21), ("tk_granat", .95, .20), ("tk_krem", .64, .22), ("tk_bordo", .92, .19)]
    for i, (c, ln, w) in enumerate(wear):
        x = -.47 + i * .104 + r.uniform(-.008, .008)
        g.curve([(x, 1.44, 0), (x, 1.475, .004), (x, 1.515, .018), (x, 1.528, 0), (x, 1.515, -.018)], .0030, "stal", 8, 4)
        g.snake([(x, 1.385, -w * .82), (x, 1.425, -w * .4), (x, 1.445, 0), (x, 1.425, w * .4), (x, 1.385, w * .82)], [.009, .011, .012, .011, .009], "drewno_jasne", 8, 3)
        y1, flare = 1.405, .02 + .10 * max(0, ln - .7)
        t = .030 if c != "tk_biel" or ln > .7 else .040
        rg = [((x, y1 + .012, 0), (t * .5, 0, 0), (0, 0, w * .30)), ((x, y1 - .012, 0), (t * .9, 0, 0), (0, 0, w * .72)), ((x, y1 - .05, 0), (t, 0, 0), (0, 0, w * .92)),
              ((x, y1 - .14, 0), (t, 0, 0), (0, 0, w * .84)), ((x, y1 - ln * .42, 0), (t * .92, 0, 0), (0, 0, w * .70)), ((x, y1 - ln * .75, 0), (t * 1.05, 0, 0), (0, 0, w * .80 + flare * .5)),
              ((x, y1 - ln, 0), (t * 1.15, 0, 0), (0, 0, w * .84 + flare)), ((x, y1 - ln - .006, 0), (t * .9, 0, 0), (0, 0, w * .80 + flare))]
        g.loft(rg, c, 18)
        if ln < .7:                      # rękawy
            for s in (-1, 1):
                g.snake([(x, y1 - .055, s * w * .84), (x + .004, y1 - .22, s * w * 1.00), (x + .006, y1 - .45, s * w * 1.02)], [.032, .029, .025], c, 10, 3)
        else:                            # pasek sukienki
            g.loft([((x, y1 - ln * .42 + .014, 0), (t * .98, 0, 0), (0, 0, w * .715)), ((x, y1 - ln * .42 - .014, 0), (t * .98, 0, 0), (0, 0, w * .715))], "zloto" if i % 2 else "tk_krem", 18, False)
        if i in (1, 4, 8):               # metka ze sznurkiem
            g.tube([(x + .03, y1 - .10, w * .55), (x + .045, y1 - .16, w * .60)], .0015, "papier", 6)
            g.rbox(x + .042, x + .046, y1 - .215, y1 - .155, w * .60 - .017, w * .60 + .017, "papier", .001)
    # buty na dolnej półce
    for x, c in ((-.44, "bl_roz"), (-.16, "bl_czarna"), (.12, "bl_biala"), (.40, "zloto")):
        for q in (-.048, .048):
            a = x + q
            g.snake([(a, .195, .125), (a, .190, .07), (a, .215, .0), (a, .255, -.06), (a, .262, -.085)], [.026, .031, .025, .026, .022], c, 10, 3)
            g.snake([(a, .245, -.092), (a, .20, -.100), (a, .172, -.102)], [.014, .009, .008], c, 7, 2)


@item
def lozko_glamour(g):
    """Łóżko z pikowanym zagłówkiem w pudrowym różu, dużo poduszek, żadnej do spania."""
    s = "tk_pudr"
    for x in (-.76, .76):
        for z in (-.88, .92):
            g.turn(x, 0, z, [(0, 0), (.026, 0), (.034, .03), (.040, .10)], "zloto", 16)
    g.pad(-.88, .88, .09, .32, -.98, 1.05, s, .05, .006)
    g.loop(-.83, .83, .115, .295, 1.054, "tk_krem", .005, "z", .05)
    g.pad(-.91, .91, .06, 1.18, -1.08, -.94, s, .06)
    for sx in (-1, 1):                   # skrzydła zagłówka
        a, b = sorted((sx * .91, sx * .80))
        g.pad(a, b, .06, 1.16, -1.06, -.78, s, .05)
    n, m = 6, 3
    for i in range(n):                   # pikowanie: wypukłe romby z guzikami
        for j in range(m):
            u0, u1, v0, v1 = -.78 + 1.56 * i / n, -.78 + 1.56 * (i + 1) / n, .52 + .60 * j / m, .52 + .60 * (j + 1) / m
            g.pad(u0 + .002, u1 - .002, v0 + .002, v1 - .002, -.985, -.905, s, .035, .022, "XYxyZ", 1)
    for i in range(1, n):
        for j in range(m + 1):
            F.lathe(g, (-.78 + 1.56 * i / n, .52 + .60 * j / m if 0 < j < m else (.54 if j == 0 else 1.10), -.925), (0, 0, 1), [(.018, 0), (.017, .010), (.010, .018), (0, .020)], "@zloto", 14)
    g.pad(-.83, .83, .30, .50, -.92, 1.02, "tk_biel", .07, .015)
    g.loop(-.80, .80, -.88, .985, .405, "tk_krem", .005, "y", .07)
    g.pad(-.86, .86, .34, .555, -.32, 1.045, "tk_biel", .08, .022)            # kołdra
    g.pad(-.865, .865, .36, .580, -.42, -.18, "tk_krem", .07, .012)           # wywinięty brzeg
    g.pad(-.868, .868, .33, .572, .42, .86, "tk_lila", .06, .012)             # narzuta w nogach
    for i in range(23):
        x = -.84 + i * .0764
        g.ball(x, .345 if abs(x) > 5 else .560, .872, .012, .012, .012, "tk_krem", 8, 5)
    for x in (-.42, .42):
        g.pad(x - .34, x + .34, .48, .86, -.90, -.68, "tk_biel", .10, .035)
        g.loop(x - .30, x + .30, .52, .82, -.665, "tk_krem", .004, "z", .08)
    for x, c in ((-.36, "tk_lila"), (.36, "tk_lila")):
        g.pad(x - .23, x + .23, .50, .82, -.72, -.55, c, .08, .035)
    F.lathe(g, (-.26, .635, -.44), (1, 0, 0), [(0, 0), (.045, .0), (.075, .02), (.078, .05), (.078, .47), (.075, .50), (.045, .52), (0, .52)], "@bl_roz", 24)
    for x in (-.26, .26):
        F.lathe(g, (x, .635, -.44), (np.sign(x), 0, 0), [(.022, 0), (.020, .008), (0, .012)], "@zloto", 14)
    b = g.front(-1.081, 0, True)         # tył: płótno, zszywki, metka
    F.rb(b, -.84, .84, .12, 1.10, 0, .004, "@tk_szary", .003)
    for i in range(12):
        for v in (.135, 1.085):
            b.box(-.80 + i * .1455 - .010, -.80 + i * .1455 + .010, v - .0015, v + .0015, .004, .0055, "@stal", "d")
    F.rb(b, .50, .66, .22, .32, .004, .006, "@papier", .002)


@item
def toaletka_gwiazdy(g):
    """Toaletka z żarówkami dookoła lustra i całą drogerią na blacie."""
    w = "drewno_biale"
    for x in (-.53, .53):
        for z in (-.18, .18):
            g.leg(x, z, .42, "zloto", .012, .018)
    for s in (-1, 1):
        a, b = sorted((s * .58, s * .24))
        g.rbox(a, b, .40, .72, -.22, .20, w, .010)
        f = g.front(.201, (a + b) / 2)
        for v0, v1 in ((.415, .555), (.565, .705)):
            with F.drawer(g, f, -.155, .155, v0, v1, .36, "@drewno_jasne", "papiery" if s < 0 else "ubrania"):
                g.panel(f, -.155, .155, v0, v1, w, .016, .030); g.knob(f, 0, (v0 + v1) / 2, .018, "zloto", .012)
    g.rbox(-.25, .25, .60, .72, -.22, .19, w, .008)
    f = g.front(.191)
    g.panel(f, -.225, .225, .615, .705, w, .016, .025); g.pull(f, 0, .66, .016, .10, "zloto")
    g.rbox(-.61, .61, .715, .755, -.24, .24, "marmur", .010)
    # lustro z ramą i żarówkami
    g.pad(-.50, .50, .76, 1.50, -.215, -.150, w, .028)
    f = g.front(-.149)
    F.rb(f, -.385, .385, .865, 1.40, -.002, .003, "@zloto", .003)
    f.quad(-.375, .375, .875, 1.39, .0045, "@lustro")
    g.glare(f, -.375, .375, .875, 1.39, .006)
    bulbs = [(x, 1.448) for x in (-.33, -.165, 0, .165, .33)] + [(s * .443, y) for s in (-1, 1) for y in (.90, 1.035, 1.17, 1.305, 1.44)]
    for u, v in bulbs:
        F.lathe(g, f.P(u, v, 0), f.n, [(.026, 0), (.026, .008), (.020, .014)], "@zloto", 18)
        g.ball(u, v, -.149 + .032, .025, .025, .025, "swiatlo", 14, 8)
    # kosmetyki
    t = .755
    for x, z, r, h, c, k in ((-.50, .10, .024, .10, "bl_roz", "zloto"), (-.43, .13, .020, .07, "tk_lila", "bl_biala"), (-.50, .01, .030, .055, "bl_biala", "zloto"), (-.41, .03, .018, .13, "bl_mieta", "zloto"), (.50, .02, .026, .09, "zloto", "bl_czarna"), (.43, .11, .032, .045, "tk_pudr", "bl_biala")):
        g.turn(x, t, z, [(0, 0), (r, 0), (r * 1.06, .006), (r * 1.06, h * .82), (r * .55, h * .92), (r * .55, h)], c, 18)
        g.turn(x, t + h - .002, z, [(r * .72, 0), (r * .76, .004), (r * .76, .026), (r * .6, .032), (0, .033)], k, 16)
    g.turn(.30, t, .06, [(0, 0), (.040, 0), (.046, .01), (.050, .09), (.045, .09), (.041, .012), (0, .012)], "bl_roz", 20)          # kubek z pędzlami
    for i, (dx, dz) in enumerate(((-.02, 0), (.0, .018), (.022, -.004), (.004, -.02))):
        a, b = V(.30 + dx * .5, t + .02, .06 + dz * .5), V(.30 + dx * 1.7, t + .165 + .01 * i, .06 + dz * 1.7)
        g.tube([tuple(a), tuple(b)], .0040, "bl_czarna", 7)
        F.lathe(g, b, b - a, [(.007, 0), (.008, .010), (.016, .032), (.014, .048), (0, .058)], "@" + ("tk_pudr", "tk_krem", "tk_lila", "tk_pudr")[i], 12)
    g.rbox(-.10, .10, t, t + .012, .07, .19, "bl_czarna", .004)                 # paleta cieni
    for i in range(4):
        for j in range(2):
            g.turn(-.072 + i * .048, t + .012, .102 + j * .052, [(.018, 0), (.017, .003), (0, .003)], ("tk_pudr", "tk_bordo", "tk_musztarda", "tk_lila", "tk_krem", "bl_roz", "sk_braz", "zloto")[i + 4 * j], 14)
    g.turn(-.24, t, .13, [(0, 0), (.011, 0), (.011, .035), (.009, .036), (.009, .055)], "bl_czarna", 12); g.turn(-.24, t + .05, .13, [(.0085, 0), (.0085, .018), (0, .030)], "bl_czerwona", 12)
    b = g.front(-.216, 0, True)
    F.rb(b, -.46, .46, .80, 1.46, 0, .003, "@karton", .002); F.rb(b, -.10, .10, 1.02, 1.10, .003, .026, "@bl_biala", .006)
    g.vents(b, -.07, .07, 1.045, 1.075, 4, .026)
    g.cord(b, .22, 1.06)


@item
def ekspres_kawy(g):
    """Różowy ekspres kolbowy; kawa jest zimna, bo najpierw zdjęcie."""
    c = "bl_roz"
    g.pad(-.17, .17, .012, .075, -.19, .20, c, .022)
    for x in (-.13, .13):
        for z in (-.15, .15):
            g.turn(x, 0, z, [(0, 0), (.018, 0), (.020, .008), (.018, .016)], "guma", 14)
    g.pad(-.17, .17, .055, .40, -.19, -.02, c, .035)
    g.pad(-.17, .17, .26, .41, -.19, .155, c, .040)
    g.rbox(-.150, .150, .405, .418, -.165, .125, "chrom", .004)
    for s in (-1, 1):
        g.tube([(s * .150, .435, -.165), (s * .150, .435, .125)], .005, "chrom", 8); g.tube([(-.150, .435, -.165 if s < 0 else .125), (.150, .435, -.165 if s < 0 else .125)], .005, "chrom", 8)
        for z in (-.165, .125):
            g.tube([(s * .150, .412, z), (s * .150, .435, z)], .005, "chrom", 8)
    for x, z in ((-.09, .05), (0, .05), (.09, .05), (-.045, -.06), (.05, -.06)):             # filiżanki na podgrzewaczu
        g.turn(x, .418, z, [(0, 0), (.022, 0), (.036, .020), (.040, .046), (.037, .046), (.032, .020), (0, .008)], "bl_biala", 18)
        g.curve([(x + .036, .452, z), (x + .056, .448, z), (x + .052, .430, z), (x + .033, .432, z)], .0032, "bl_biala", 7)
    f = g.front(.1555)
    F.lathe(g, f.P(0, .352, 0), f.n, [(.036, 0), (.036, .008), (.031, .012), (.030, .006), (0, .006)], "@chrom", 28)        # manometr
    F.lathe(g, f.P(0, .352, .0062), f.n, [(.029, 0), (0, .0002)], "@bl_biala", 24)
    g.tube([tuple(f.P(0, .352, .008)), tuple(f.P(.014, .370, .008))], .0018, "bl_czerwona", 6)
    for u in (-.105, .105):
        F.lathe(g, f.P(u, .345, 0), f.n, [(.026, 0), (.024, .018), (.020, .022), (0, .022)], "@drewno_jasne", 22)
        f.box(u - .002, u + .002, .350, .366, .022, .0232, "@czarny", "d")
    for i, col in enumerate(("bl_mieta", "zolty")):
        F.lathe(g, f.P(-.055 + .11 * i, .300, 0), f.n, [(.006, 0), (.005, .003), (0, .004)], "@" + col, 10)
    # grupa, kolba, dysza, filiżanka, tacka
    g.turn(0, .205, .085, [(0, 0), (.036, 0), (.040, .008), (.040, .048), (.036, .060)], "chrom", 28)
    g.turn(0, .180, .085, [(.012, 0), (.030, .008), (.036, .014), (.036, .030)], "stal", 24)
    g.snake([(0, .200, .120), (0, .196, .17), (0, .188, .235)], [.010, .014, .018], "drewno_ciemne", 14)
    for s in (-1, 1):
        g.tube([(s * .010, .185, .085), (s * .014, .160, .085)], .005, "stal", 8)
    g.curve([(.125, .27, .12), (.128, .20, .135), (.132, .12, .155)], .0055, "chrom", 10); g.ball(.133, .116, .157, .009, .009, .009, "czarny", 10, 6)
    g.rbox(-.12, .12, .072, .082, -.005, .175, "stal", .003)
    for i in range(9):
        g.box(-.105, .105, .0815, .0825, .010 + i * .018, .018 + i * .018, "@czarny")
    g.turn(0, .082, .085, [(0, 0), (.022, 0), (.036, .020), (.040, .048), (.037, .048), (.034, .034), (0, .034)], "tk_biel", 20)
    g.turn(0, .1165, .085, [(.034, 0), (0, .0005)], "sk_braz", 18)
    g.curve([(.036, .122, .085), (.056, .118, .085), (.052, .098, .085), (.033, .100, .085)], .0032, "tk_biel", 7)
    b = g.front(-.191, 0, True)
    g.vents(b, -.09, .09, .24, .33, 7, .0005); g.cord(b, .10, .19)
    F.rb(b, -.12, -.03, .10, .15, 0, .002, "@papier", .001)


@item
def paczki_pr(g):
    """Prezenty od marek, których nikt nie rozpakował (poza jednym, na filmie)."""
    def box(x0, x1, y0, y1, z0, z1, c, rib, bow=True):
        lid = min(.05, (y1 - y0) * .3)
        g.rbox(x0 + .004, x1 - .004, y0, y1 - .01, z0 + .004, z1 - .004, c, .005); g.rbox(x0, x1, y1 - lid, y1, z0, z1, c, .006)
        xm, zm, e = (x0 + x1) / 2, (z0 + z1) / 2, .003
        for a, b, d, f in ((xm - .017, xm + .017, z0 - e, z1 + e), (x0 - e, x1 + e, zm - .017, zm + .017)):
            g.rbox(a, b, y0 + .002, y1 + e, d, f, rib, .001)
        if bow:
            for s in (-1, 1):
                g.curve([(xm, y1 + .008, zm), (xm + s * .045, y1 + .050, zm + .012), (xm + s * .085, y1 + .034, zm), (xm + s * .050, y1 + .010, zm - .010), (xm, y1 + .008, zm)], .0075, rib, 8, 4)
                g.curve([(xm, y1 + .010, zm), (xm + s * .030, y1 + .012, zm + .045), (xm + s * .055, y1 + .007, zm + .080)], .0060, rib, 8, 4)
            g.ball(xm, y1 + .012, zm, .015, .013, .015, rib, 12, 7)
    box(-.29, .27, 0, .22, -.21, .21, "tk_pudr", "zloto", False)
    box(-.22, .16, .223, .39, -.16, .16, "bl_czarna", "bl_roz", False)
    box(-.12, .14, .393, .51, -.11, .12, "bl_biala", "tk_lila")
    g.rbox(.175, .265, .223, .33, -.12, .02, "bl_mieta", .005); g.rbox(.172, .268, .30, .335, -.123, .023, "bl_biala", .004)
    f = g.front(.2145)
    F.rb(f, .10, .24, .035, .105, 0, .002, "@papier", .001); g.heart(f, .20, .070, .018, "bl_czerwona", .0025)
    for i in range(3):
        f.box(.112, .165 - .012 * i, .084 - i * .016, .088 - i * .016, .002, .0026, "@czarny", "d")
    f = g.front(.1645)
    g.heart(f, -.12, .305, .030, "zloto", .001)
    b = g.front(-.2145, 0, True)
    F.rb(b, -.24, -.08, .03, .15, 0, .002, "@papier", .001)
    for i in range(14):                  # kod kreskowy
        b.box(-.225 + i * .009, -.225 + i * .009 + (.005 if i % 3 else .003), .045, .085, .002, .0026, "@czarny", "d")
    b.box(-.225, -.13, .120, .126, .002, .0026, "@czarny", "d"); b.box(-.225, -.16, .104, .110, .002, .0026, "@czarny", "d")


@item
def lezak(g):
    """Leżak nad basen: drewniana rama, gruby materac, wałek pod głowę."""
    w = "drewno_jasne"
    for s in (-1, 1):
        g.rbox(s * .31 - .022, s * .31 + .022, .21, .285, -.62, .90, w, .008)
        for z in (-.42, .74):
            g.rbox(s * .31 - .025, s * .31 + .025, 0 if z > 0 else .03, .22, z - .035, z + .035, w, .008)
    for z in (.74,):
        g.rbox(-.29, .29, .09, .125, z - .018, z + .018, w, .005)
    F.lathe(g, (-.36, .075, -.42), (1, 0, 0), [(.012, 0), (.012, .72)], "@stal", 12)
    for s in (-1, 1):                    # kółka przy głowie
        F.lathe(g, (s * .35 - .022, .075, -.42), (1, 0, 0), [(0, 0), (.050, 0), (.060, .003), (.075, .005), (.075, .039), (.060, .041), (.050, .044), (0, .044)], "@guma", 26)
        F.lathe(g, (s * .373, .075, -.42), (s, 0, 0), [(.030, 0), (.028, .005), (0, .006)], "@bl_biala", 18)
    for i in range(12):
        g.rbox(-.285, .285, .268, .292, -.09 + i * .082, -.09 + i * .082 + .062, w, .005)
    # podniesione oparcie
    A, B = V(0, .285, -.13), V(0, .72, -.62)
    d = F.unit(B - A); n = V(0, -d[2], d[1]); n = n if n[1] > 0 else -n
    L = float(np.linalg.norm(B - A))
    slab = lambda x0, x1, a, b, e, f, sl, k=.006: g.soft_hexa([[[V(x, 0, 0) + A + d * t + n * h for t in (a, b)] for h in (e, f)] for x in (x0, x1)], "@" + sl, b=k)
    for s in (-1, 1):
        slab(s * .265 - .018, s * .265 + .018, -.02, L, -.03, .012, w)
    for i in range(7):
        slab(-.285, .285, .02 + i * .092, .02 + i * .092 + .066, .010, .030, w, .004)
    for s in (-1, 1):
        g.tube([(s * .23, .24, -.55), tuple(A + d * .42 - n * .03 + V(s * .23, 0, 0))], .009, "stal", 10)
    # materac: leżysko i oparcie w wałkach
    m = "tk_biel"
    for i in range(5):
        z = -.07 + i * .195
        g.pad(-.285, .285, .288, .372, z, z + .192, m, .038, .010)
    for i in range(4):
        a = .035 + i * .152
        rg = []
        k = 8
        c, r0 = A + d * (a + .075) + n * .070, .040
        for x, q in ((-.285, .35), (-.272, .80), (-.250, 1), (.250, 1), (.272, .80), (.285, .35)):
            rg.append((tuple(c + V(x, 0, 0)), tuple(d * .078 * (.75 + .25 * q)), tuple(n * r0 * q)))
        g.loft(rg, m, 20)
    F.lathe(g, A + d * (L - .055) + n * .135 + V(-.21, 0, 0), (1, 0, 0), [(0, 0), (.035, 0), (.058, .015), (.062, .04), (.062, .38), (.058, .405), (.035, .42), (0, .42)], "@tk_pudr", 22)
    for i in range(3):                   # paski na ręczniku w nogach
        pass
    g.pad(-.292, .292, .345, .386, .56, .84, "tk_pudr", .016)
    for i in range(3):
        g.pad(-.294, .294, .347, .3875, .60 + i * .075, .625 + i * .075, "tk_biel", .012)
    for s in (-1, 1):
        g.pad(s * .300 - .012, s * .300 + .012, .20, .380, .57, .83, "tk_pudr", .010)


@item
def flaming(g):
    """Dmuchany flaming: jedyna rzecz w tym domu, która lubi wodę."""
    c = "bl_roz"
    k = 20
    R, zc = (.42, .50), -.02
    ring = [((R[0] * math.cos(a), .19, zc + R[1] * math.sin(a)), (math.cos(a) * .165, 0, math.sin(a) * .165), (0, .175, 0)) for a in (math.tau * i / k for i in range(k + 1))]
    g.loft(ring, c, 18, False)
    g.curve([(R[0] * 1.38 * math.cos(a), .19, zc + R[1] * 1.32 * math.sin(a)) for a in (math.tau * i / 16 for i in range(16))], .0045, "tk_pudr", 8, 3, True)       # zgrzew
    g.loft([((0, .10, zc), (.30, 0, 0), (0, 0, .38)), ((0, .115, zc), (.30, 0, 0), (0, 0, .38))], "tk_pudr", 24)              # dno
    # szyja i głowa
    g.snake([(0, .25, .50), (0, .42, .62), (0, .62, .62), (0, .80, .50), (0, .97, .46), (0, 1.08, .55), (0, 1.07, .67)], [.115, .100, .085, .078, .080, .100, .095], c, 20, 6)
    g.snake([(0, 1.06, .74), (0, 1.03, .81), (0, .97, .855)], [.064, .055, .042], "bl_biala", 16, 5)
    g.snake([(0, .965, .858), (0, .925, .860), (0, .890, .845)], [.043, .036, .018], "bl_czarna", 16, 5)
    for s in (-1, 1):
        F.lathe(g, (s * .082, 1.115, .645), (s, .25, .35), [(.034, -.004), (.032, .008), (0, .012)], "@bl_biala", 18)
        F.lathe(g, (s * .091, 1.119, .651), (s, .25, .35), [(.021, 0), (.019, .005), (0, .007)], "@bl_czarna", 16)
        F.lathe(g, (s * .093, 1.128, .656), (s, .25, .35), [(.007, .004), (0, .007)], "@bl_biala", 10)
        for i in range(3):               # skrzydła w trzech piórach
            a = V(s * (.50 + .035 * i), .30 - .035 * i, .12 - .10 * i)
            g.snake([tuple(a), tuple(a + V(s * .03, .085 - .02 * i, -.14)), tuple(a + V(s * .02, .10 - .03 * i, -.30))], [.060, .066, .030], "tk_pudr" if i == 1 else c, 14, 5, .62)
        g.tube([(s * .30, .345, .20), (s * .30, .385, .15), (s * .30, .385, .05), (s * .30, .345, .0)], .010, "bl_biala", 10, .02)        # uchwyty
    for i, x in enumerate((-.09, 0, .09)):
        g.snake([(x * .5, .28, -.52), (x, .40, -.62), (x * 1.3, .52 - abs(x) * .6, -.64)], [.055, .058, .022], "tk_pudr" if x else c, 12, 5, .7)      # ogon
    g.turn(.30, .345, -.30, [(.018, 0), (.018, .010), (.010, .014), (.010, .030), (.013, .034), (0, .038)], "bl_biala", 14)                       # zawór
    f = g.front(0)
    return f


@item
def parasol_plazowy(g):
    """Parasol z frędzlami w pudrowe pasy na betonowej stopie."""
    g.turn(0, 0, 0, [(0, 0), (.24, 0), (.262, .012), (.265, .055), (.24, .080), (.08, .092), (.045, .10), (.042, .24), (.030, .25)], "gips", 36)
    g.tube([(.04, .19, 0), (.085, .19, 0)], .006, "stal"); g.ball(.095, .19, 0, .017, .022, .012, "czarny", 12, 7)
    g.turn(0, .10, 0, [(.0225, 0), (.0225, 1.98)], "drewno_jasne", 18)
    g.turn(0, 1.16, 0, [(.0235, 0), (.031, .006), (.031, .06), (.0235, .066)], "zloto", 18)
    n, R, y0, y1 = 10, .98, 1.78, 2.12
    apex = V(0, y1, 0)
    for i in range(n):
        a0, a1 = math.tau * i / n, math.tau * (i + 1) / n
        col = "tk_biel" if i % 2 else "tk_pudr"
        prev = None
        for t in (0.0, .10, .35, .68, 1.0):               # wypukłe kliny
            y = y1 - (y1 - y0) * (t ** 1.55)
            sag = .030 * t
            row = [V(R * t * math.cos(a), y - sag * (1 - (2 * q - 1) ** 2), R * t * math.sin(a)) for q, a in ((q, a0 + (a1 - a0) * q) for q in (0, .33, .67, 1))]
            if prev:
                for p, q, r, s in zip(prev, prev[1:], row[1:], row):
                    for e, sl in ((V(0, .004, 0), col), (V(0, -.002, 0), "tk_krem")):
                        pts = [p + e, q + e, r + e, s + e] if t > .10 else [p + e, r + e, s + e]
                        g.poly(pts, "@" + sl, V(math.cos(a0) * .4, 1, math.sin(a0) * .4) * (1 if e[1] > 0 else -1))
            prev = row
        for q in range(7):               # falbana z frędzli
            k = (q + .5) / 7
            p = prev[0] * (1 - k) + prev[3] * k
            y = p[1] - .030 * (1 - (2 * k - 1) ** 2) * .9
            g.snake([(p[0], y + .002, p[2]), (p[0] * 1.004, y - .05, p[2] * 1.004), (p[0] * 1.004, y - .085, p[2] * 1.004)], [.011, .013, .008], "tk_biel" if q % 2 else col, 7, 2)
        g.tube([(.02 * math.cos(a0), y1 - .02, .02 * math.sin(a0)), (R * .5 * math.cos(a0), y1 - (y1 - y0) * .5 ** 1.55 - .010, R * .5 * math.sin(a0)), (R * .97 * math.cos(a0), y0 + .006, R * .97 * math.sin(a0))], .0045, "drewno_jasne", 7)
        g.tube([(.025 * math.cos(a0), 1.62, .025 * math.sin(a0)), (R * .5 * math.cos(a0), y1 - (y1 - y0) * .5 ** 1.55 - .018, R * .5 * math.sin(a0))], .0040, "drewno_jasne", 7)
    g.turn(0, 1.60, 0, [(.0235, 0), (.036, .006), (.036, .04), (.0235, .046)], "drewno_ciemne", 18)
    g.turn(0, y1 - .01, 0, [(.045, 0), (.048, .012), (.020, .028), (.016, .04), (.028, .055), (.026, .078), (0, .090)], "zloto", 20)


@item
def hoker_zloty(g):
    """Hoker z różowego weluru na złotych nogach."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.tube([(sx * .195, .008, sz * .18), (sx * .13, .66, sz * .12)], .0095, "zloto", 12)
            g.ball(sx * .195, .010, sz * .18, .016, .010, .016, "guma", 10, 6)
    q = [(sx * .172, .24, sz * .159) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for a, b in zip(q, q[1:] + q[:1]):
        g.tube([a, b], .008, "zloto", 10)
    g.turn(0, .635, 0, [(0, 0), (.17, 0), (.185, .010), (.185, .028)], "zloto", 32)
    g.turn(0, .66, 0, [(0, 0), (.19, 0), (.212, .018), (.216, .045), (.205, .075), (.16, .092), (0, .096)], "bl_roz" if False else "tk_pudr", 36, soft=False)
    g.curve([(.213 * math.cos(a), .700, .213 * math.sin(a)) for a in (math.tau * i / 16 for i in range(16))], .0045, "bl_roz", 8, 3, True)
    for i in range(9):                   # muszla oparcia w segmentach
        a = math.radians(198 + i * 18)
        b = math.radians(198 + (i + .5) * 18)
        h = .985 - .010 * abs(i - 4) ** 1.5
        c, s = math.cos(a), math.sin(a)
        g.loft([((.190 * c, .70, .190 * s), (.022 * c, 0, .022 * s), (-.034 * s, 0, .034 * c)), ((.200 * c, .74, .200 * s), (.030 * c, 0, .030 * s), (-.036 * s, 0, .036 * c)),
                ((.212 * c, h - .06, .212 * s), (.030 * c, 0, .030 * s), (-.0385 * s, 0, .0385 * c)), ((.214 * c, h - .02, .214 * s), (.025 * c, 0, .025 * s), (-.033 * s, 0, .033 * c)), ((.214 * c, h, .214 * s), (.010 * c, 0, .010 * s), (-.016 * s, 0, .016 * c))], "tk_pudr", 14)
    F.lathe(g, (0, .755, .02), (0, 1, 0), [(.014, 0), (.012, .006), (0, .009)], "@bl_roz", 14)


# --- kamienica ---
@item
def sofa_chesterfield(g):
    """Skórzana kanapa po pradziadku: pikowane oparcie, wałki z nabijanym czołem. Najszersza rzecz w domu."""
    s = "sk_bordo"
    g.pad(-1.06, 1.06, .13, .33, -.44, .42, s, .05)
    for a, b in ((-.80, -.27), (-.265, .265), (.27, .80)):
        g.pad(a, b, .31, .47, -.22, .45, s, .06, .022)
        g.loop(a + .015, b - .015, -.19, .432, .455, s)
    g.pad(-1.0, 1.0, .28, .70, -.44, -.22, s, .06)
    roll = [(0, -.006), (.085, 0), (.112, .025), (.112, 2.095), (.085, 2.12), (0, 2.126)]
    g.turn(-1.06, .72, -.34, roll, s, 24, (1, 0, 0))
    for x in (-1, 1):
        a, b = sorted((x * .80, x * 1.04))
        g.pad(a, b, .20, .70, -.42, .42, s, .05)
        g.turn(x * .945, .72, -.36, [(0, 0), (.112, 0), (.112, .78), (.090, .805), (0, .81)], s, 24, (0, 0, 1))
        for i in range(16):          # ćwieki na czole poręczy
            t = math.tau * i / 16
            g.turn(x * .945 + .092 * math.cos(t), .72 + .092 * math.sin(t), .447, [(.009, 0), (.007, .005), (0, .007)], "zloto", 8, (0, 0, 1))
        for i in range(8):
            for u in (.825, 1.018):
                g.turn(x * u, .24 + i * .052, .418, [(.009, 0), (.007, .005), (0, .007)], "zloto", 8, (0, 0, 1))
        for z in (-.34, .34):
            g.turn(x * .92, 0, z, [(0, 0), (.026, 0), (.034, .02), (.030, .05), (.046, .09), (.050, .14)], "drewno_ciemne", 16, soft=True)
    for r in range(2):               # pikowanie oparcia: romby z guzikami
        n = 8 - r
        for i in range(n):
            x = (i - (n - 1) / 2) * .205
            y = .665 - r * .115
            g.pad(x - .098, x + .098, y - .060, y + .060, -.245, -.185, s, .028, .012)
            if i < n - 1:
                g.turn(x + .1025, y - .057, -.206, [(.017, 0), (.014, .010), (0, .013)], "drewno_ciemne", 12, (0, 0, 1))
    for i in range(20):              # ćwieki pod siedziskiem
        g.turn(-1.0 + i * 2.0 / 19, .17, .418, [(.009, 0), (.007, .005), (0, .007)], "zloto", 8, (0, 0, 1))
    b = g.front(-.44, 0, True)
    for u in (-.66, 0, .66):         # szwy z tyłu
        F.rb(b, u - .006, u + .006, .16, .66, 0, .006, "@" + s, .003)
    g.pad(-.76, -.42, .47, .78, -.12, .04, "tk_zielen", .06, .035)


@item
def wanna_lwia(g):
    """Żeliwna wanna na lwich łapach z mosiężną baterią."""
    n = 40
    def ring(k, y, inset=0.0, thick=0.0):
        """Obrys na wysokości y: owal o prostych bokach, wyższy za plecami."""
        out = []
        for i in range(n):
            t = math.tau * i / n
            cx, sz = math.cos(t), math.sin(t)
            x = math.copysign(abs(cx) ** .62, cx) * (.80 * k - inset)
            z = math.copysign(abs(sz) ** .72, sz) * (.37 * k ** 1.2 - inset)
            lift = .10 * max(0, -cx) ** 2 * max(0, (y - .15) / .43)
            out.append(V(x, y + lift, z))
        return out
    def skin(rings, slot, out):
        c = lambda r: sum(r) / n
        N = []
        for j, r in enumerate(rings):
            row = []
            for i in range(n):
                a = r[(i + 1) % n] - r[i - 1]
                b = rings[min(j + 1, len(rings) - 1)][i] - rings[max(j - 1, 0)][i]
                q = np.cross(a, b)
                o = r[i] - c(r)
                q = q if np.dot(q, o + V(0, -.05, 0)) > 0 else -q
                row.append(F.unit(q) * (1 if out else -1))
            N.append(row)
        for j in range(len(rings) - 1):
            for i in range(n):
                k = (i + 1) % n
                m = [N[j][i], N[j][k], N[j + 1][k], N[j + 1][i]]
                g.poly([rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]], "@" + slot, sum(m), normals=m)
    outer = [ring(.62, .125), ring(.74, .135), ring(.84, .18), ring(.90, .28), ring(.95, .42), ring(1.0, .565)]
    inner = [ring(1.0, .565, .012), ring(.95, .42, .035), ring(.88, .28, .04), ring(.78, .20, .04), ring(.62, .175, .04)]
    skin(outer, "bl_biala", True); skin(inner, "ceramika", False)
    g.poly(outer[0][::-1], "@bl_biala", V(0, -1, 0)); g.poly(inner[-1], "@ceramika", V(0, 1, 0))
    g.curve([p + V(0, .004, 0) for p in ring(1.012, .570)], .019, "bl_biala", 12, 1, True)
    g.turn(.44, .176, 0, [(.034, 0), (.034, .004), (.022, .005), (0, .003)], "zloto", 20)
    for x in (-1, 1):                # lwie łapy
        for z in (-1, 1):
            p = V(x * .50, 0, z * .255)
            g.snake([(p[0] * .94, .21, p[2] * .92), (p[0] * 1.03, .15, p[2] * 1.06), (p[0] * .99, .085, p[2] * 1.02), (p[0] * 1.03, .040, p[2] * 1.10)], [.050, .046, .028, .034], "zloto", 14)
            for t in (-.022, 0, .022):
                g.ball(p[0] * 1.03 + t, .022, p[2] * 1.10 + z * .034, .015, .022, .024, "zloto", 10, 6)
    for z in (-.075, .075):          # bateria od strony odpływu
        g.tube([(.845, .0, z), (.845, .62, z)], .010, "zloto", 10)
        g.turn(.845, 0, z, [(.032, 0), (.030, .010), (.014, .016)], "zloto", 16)
        g.turn(.845, .64, z, [(.020, 0), (.022, .02), (.014, .035), (.010, .05)], "zloto", 14)
        for t in (0, math.pi / 2):
            d = V(math.cos(t), 0, math.sin(t)) * .036
            g.tube([V(.845, .70, z) - d, V(.845, .70, z) + d], .007, "zloto", 8)
            for q in (-1, 1):
                g.ball(.845 + d[0] * q, .70, z + d[2] * q, .011, .011, .011, "ceramika", 10, 6)
        g.turn(.845, .705, z, [(.013, 0), (.011, .008), (0, .010)], "ceramika", 12)
    g.tube([(.845, .64, -.075), (.845, .64, .075)], .013, "zloto", 12)
    g.curve([(.845, .64, 0), (.835, .76, 0), (.77, .80, 0), (.71, .765, 0), (.705, .70, 0)], .013, "zloto", 12)
    g.turn(-.35, .60, .335, [(0, 0), (.030, 0), (.034, .012), (.034, .03), (0, .034)], "bl_zolta" if "bl_zolta" in I.MATS else "tk_musztarda", 16)
    for t, sz in ((-.12, .034), (.0, .04), (.10, .03)):     # kaczka i pęcherzyki mydła na dnie
        g.ball(-.10 + t, .19, .06 * (1 if t > 0 else -1), sz, sz * .6, sz, "ceramika", 12, 6)
    g.ball(-.30, .215, 0, .062, .045, .046, "zolty", 14, 8); g.ball(-.262, .275, 0, .034, .034, .032, "zolty", 14, 8)
    g.loft([((-.232, .272, 0), (0, .008, 0), (0, 0, .014)), ((-.205, .268, 0), (0, .004, 0), (0, 0, .009))], "pomarancz", 10)
    for z in (-.026, .026):
        g.ball(-.240, .284, z * .8, .005, .006, .004, "czarny", 8, 5)
    g.curve([(-.352, .22, 0), (-.378, .25, 0), (-.385, .272, 0)], .010, "zolty", 8)


@item
def kredens(g):
    """Przedwojenny kredens: dół z szufladami, góra ze szkłem, talerze i filiżanki w środku."""
    s = "drewno_mahon"
    F.hollow(g.front(.22), -.64, .64, .10, .69, .47, "@" + s, "@drewno_ciemne", (.40,), "garnki", .03); g.rbox(-.64, .64, .665, .86, -.25, .22, s, .010)
    for x in (-.21, .21):
        g.rbox(x - .012, x + .012, .12, .68, -.24, .215, s, .003)
    g.rbox(-.68, .68, .86, .91, -.26, .27, s, .014)
    g.rbox(-.66, .66, .05, .12, -.25, .24, s, .012)
    for x in (-.56, .56):
        for z in (-.18, .18):
            g.turn(x, 0, z, [(0, 0), (.030, 0), (.044, .025), (.040, .06), (.030, .08)], s, 16, soft=True)
    f = g.front(.22)
    for i in range(3):
        u = -.42 + i * .42
        with F.drawer(g, f, u - .20, u + .20, .69, .845, .42, "@drewno_jasne", "sztucce"):
            g.panel(f, u - .20, u + .20, .69, .845, s, .018, .026)
            F.rb(f, u - .05, u + .05, .755, .785, .026, .032, "@zloto", .006); g.curve([f.P(u - .036, .765, .034), f.P(u - .024, .735, .046), f.P(u + .024, .735, .046), f.P(u + .036, .765, .034)], .004, "zloto", 8)
        with F.leaf(g, f, u - .20, u + .20, .145, .665, i != 2, (u, .40, -.14)):
            g.panel(f, u - .20, u + .20, .145, .665, s, .018, .05)
            F.rb(f, u - .085, u + .085, .30, .51, .024, .036, "@drewno_ciemne", .022)
            g.turn(*f.P(u, .405, .034), [(.055, 0), (.050, .010), (.030, .014), (.022, .022), (0, .026)], s, 20, (0, 0, 1))
            g.knob(f, u + (.155 if i != 2 else -.155), .42, .028, "zloto", .010)
    # nadstawka
    for x in (-.60, .56):
        g.rbox(x, x + .04, .91, 1.86, -.25, .06, s, .008)
    g.rbox(-.60, .60, .91, 1.86, -.25, -.225, s, .004)
    for y in (1.22, 1.52):
        g.rbox(-.57, .57, y, y + .022, -.23, .03, s, .004)
    g.rbox(-.62, .62, 1.84, 1.88, -.25, .08, s, .010); g.rbox(-.67, .67, 1.88, 1.94, -.26, .12, s, .016)
    q = [(-.40, 1.94), (-.36, 1.99), (-.18, 2.02), (-.10, 2.09), (0, 2.12), (.10, 2.09), (.18, 2.02), (.36, 1.99), (.40, 1.94)]
    for z, h in ((.09, 1), (.045, -1)):
        g.poly([V(x, y, z) for x, y in q], "@" + s, V(0, 0, h))
    for a, b in zip(q, q[1:]):
        g.poly([V(*a, .045), V(*b, .045), V(*b, .09), V(*a, .09)], "@" + s, V(a[1] - b[1], b[0] - a[0], 0))
    g.turn(0, 2.02, .088, [(.046, 0), (.040, .012), (.018, .016), (0, .024)], "zloto", 20, (0, 0, 1))
    k = g.front(.06)
    for i in range(3):               # drzwiczki ze szprosami
        u = -.385 + i * .385
        for a, b, c, d in ((u - .188, u - .148, .94, 1.83), (u + .148, u + .188, .94, 1.83), (u - .15, u + .15, .94, .99), (u - .15, u + .15, 1.78, 1.83), (u - .15, u + .15, 1.375, 1.395)):
            F.rb(k, a, b, c, d, -.01, .022, "@" + s, .007)
        F.rb(k, u - .008, u + .008, .99, 1.78, -.006, .014, "@" + s, .004)
        k.quad(u - .15, u + .15, .99, 1.78, .002, "@szyba")
        g.glare(k, u - .15, u + .15, .99, 1.78, .004)
        g.knob(k, u + (.168 if i != 2 else -.168), 1.36, .022, "zloto", .008)
    for i, x in enumerate((-.44, -.15, .15, .44)):       # talerze oparte o plecy
        for y, r, c in ((1.242, .105, "ceramika"), (1.542, .110, "ceramika")):
            ax = F.unit(V(0, .22, 1))
            g.turn(x, y + r, -.185, [(r, .012), (r * .97, .016), (r * .66, .004), (0, .003)], c, 26, ax)
            g.turn(x, y + r, -.183, [(r * .90, .0145), (r * .80, .0105)], ("bl_niebieska", "zloto")[i % 2], 26, ax)
            g.turn(x, y + r, -.183, [(r * .30, .004), (0, .0045)], ("tk_roz", "bl_niebieska")[i % 2], 16, ax)
    for i, x in enumerate((-.48, -.33, -.05, .10, .33, .48)):       # filiżanki na dole
        g.turn(x, .912, -.07, [(0, 0), (.050, .002), (.056, .010), (.020, .010), (.022, .020), (.040, .052), (.042, .062), (.036, .060), (0, .030)], "ceramika", 18)
        g.curve([(x + .038, .960, -.07), (x + .062, .955, -.07), (x + .056, .935, -.07), (x + .032, .935, -.07)], .004, "ceramika", 8)
        g.turn(x, .958, -.07, [(.0425, 0), (.0425, .006)], ("tk_roz", "zloto", "bl_niebieska")[i % 3], 18)
    g.turn(-.19, .912, -.10, [(0, 0), (.045, 0), (.062, .04), (.066, .08), (.046, .125), (.040, .13), (.020, .15), (.012, .158), (.014, .17), (0, .178)], "ceramika", 22, soft=True)
    g.curve([(-.135, .97, -.10), (-.10, 1.0, -.10), (-.085, 1.04, -.10)], .009, "ceramika", 10); g.curve([(-.245, 1.02, -.10), (-.285, 1.02, -.10), (-.285, .965, -.10), (-.245, .955, -.10)], .007, "ceramika", 10)
    b = g.front(-.25, 0, True)
    for v0, v1 in ((.14, .82), (.95, 1.82)):         # plecy z desek
        for i in range(5):
            u = -.56 + i * .225
            F.rb(b, u, u + .218, v0, v1, 0, .008, "@drewno_jasne", .003)


@item
def sekretarzyk(g):
    """Sekretarzyk z żaluzją, przegródkami i listem, którego nikt nie wysłał."""
    s, c = "drewno_mahon", "drewno_ciemne"
    g.rbox(-.50, .50, .70, .745, -.29, .30, s, .012)
    for x in (-1, 1):
        a, b = sorted((x * .47, x * .21))
        g.rbox(a, b, .10, .70, -.26, .25, s, .010)
        f = g.front(.25, (a + b) / 2)
        for i, (v0, v1) in enumerate(((.12, .30), (.31, .49), (.50, .68))):
          with F.drawer(g, f, -.118, .118, v0, v1, .42, "@drewno_jasne", "papiery"):
            g.panel(f, -.118, .118, v0, v1, s, .016, .022)
            F.rb(f, -.036, .036, (v0 + v1) / 2 - .008, (v0 + v1) / 2 + .012, .024, .030, "@zloto", .004)
            g.curve([f.P(-.026, (v0 + v1) / 2, .032), f.P(-.016, (v0 + v1) / 2 - .024, .042), f.P(.016, (v0 + v1) / 2 - .024, .042), f.P(.026, (v0 + v1) / 2, .032)], .0035, "zloto", 8)
        for z in (-.21, .20):
            for u in (a + .035, b - .035):
                g.turn(u, 0, z, [(0, 0), (.022, 0), (.032, .02), (.028, .07), (.036, .10)], c, 14, soft=True)
    F.rb(g.front(-.20), -.21, .21, .14, .69, 0, .012, "@" + s, .004)
    # nadstawka: boki po łuku
    prof = [(-.27, .745), (.22, .745), (.22, .80), (.16, .92), (.06, 1.01), (-.05, 1.05), (-.27, 1.05)]
    for x in (-1, 1):
        for q, h in ((x * .49, x), (x * .455, -x)):
            g.poly([V(q, y, z) for z, y in prof], "@" + s, V(h, 0, 0))
        for (z0, y0), (z1, y1) in zip(prof, prof[1:] + prof[:1]):
            g.poly([V(x * .455, y0, z0), V(x * .49, y0, z0), V(x * .49, y1, z1), V(x * .455, y1, z1)], "@" + s, V(0, z0 - z1, y1 - y0) if False else V(0, y0 + y1 - 1.75, z0 + z1 + .1))
    g.rbox(-.455, .455, .75, 1.05, -.27, -.245, s, .004); g.rbox(-.52, .52, 1.045, 1.085, -.285, -.02, s, .012)
    arc = [(-.035, 1.045), (.03, 1.018), (.085, .985), (.125, .945)]       # żaluzja, podniesiona do połowy
    for (z0, y0), (z1, y1) in zip(arc, arc[1:]):
        for t0, t1 in ((0, .5), (.5, 1)):
            a, b = V(0, y0 + (y1 - y0) * t0, z0 + (z1 - z0) * t0), V(0, y0 + (y1 - y0) * t1, z0 + (z1 - z0) * t1)
            g.tube([(a + b) / 2 + V(-.45, 0, 0), (a + b) / 2 + V(.45, 0, 0)], .012, c, 10)
    for x in (-.12, .12):
        g.knob(g.front(.145), x, .935, 0, "zloto", .009)
    # przegródki
    for x in (-.24, -.08, .08, .24):
        g.rbox(x - .006, x + .006, .75, .935, -.245, -.08, c, .002)
    g.rbox(-.455, .455, .932, .945, -.245, -.08, c, .002); g.rbox(-.455, .455, .84, .850, -.245, -.09, c, .002)
    r = random.Random(4)
    for i in range(5):
        u = -.345 + i * .16
        for j in range(4):
            g.rbox(u - .05 + j * .022, u - .044 + j * .022, .852, .905 + r.uniform(0, .02), -.23, -.10 + r.uniform(-.02, .01), ("papier", "tk_krem", "tk_roz")[(i + j) % 3], .001)
        if i % 2 == 0:
            f = g.front(-.082, u); F.rb(f, -.066, .066, .757, .835, 0, .014, "@" + s, .004); g.knob(f, 0, .796, .014, "zloto", .006)
    # blat: suknо, list, kałamarz, pióro
    g.rbox(-.36, .36, .745, .748, -.05, .22, "tk_zielen", .001)
    g.soft_hexa([[[V(x + (z - .08) * .18, y, z) for z in (-.02, .17)] for y in (.749, .752)] for x in (-.16, .0)], "@papier", b=.001)
    for i in range(6):
        z = .01 + i * .021
        g.poly([V(-.145 + (z - .08) * .18, .7535, z), V(-.03 - .03 * (i % 2) + (z - .08) * .18, .7535, z), V(-.03 - .03 * (i % 2) + (z - .08) * .18, .7535, z + .004), V(-.145 + (z - .08) * .18, .7535, z + .004)], "@bl_niebieska", V(0, 1, 0))
    g.turn(.20, .748, .03, [(0, 0), (.036, 0), (.038, .012), (.034, .040), (.018, .046), (.020, .056), (.012, .056), (0, .040)], "bl_niebieska", 18)
    g.curve([(.205, .775, .03), (.225, .86, .015), (.26, .95, .02)], .004, "papier", 8); g.loft([((.222, .85, .016), (.004, 0, 0), (0, 0, .003)), ((.245, .90, .016), (.020, 0, 0), (0, 0, .004)), ((.268, .965, .02), (.003, 0, 0), (0, 0, .002))], "papier", 12)
    b = g.front(-.26, 0, True)
    F.rb(b, -.46, .46, .14, .68, 0, .010, "@" + s, .004)
    F.rb(g.front(-.27, 0, True), -.42, .42, .78, 1.02, 0, .010, "@" + s, .004)


@item
def wiolonczela(g):
    """Wiolonczela na stojaku: talia, efy, ślimak, smyczek na haczyku."""
    n = 64
    pts = []
    for i in range(n):
        a = math.tau * i / n
        t = -math.cos(a)                     # -1 dół, 1 góra
        w = .205 - .038 * t - .085 * math.exp(-((t - .12) / .20) ** 2) + .012 * math.exp(-((t - .42) / .10) ** 2) + .012 * math.exp(-((t + .20) / .10) ** 2)
        pts.append((math.copysign(abs(math.sin(a)) ** .72, math.sin(a)) * w, .50 + t * .34))
    tl = lambda x, y, z: V(x, y, z - (y - .15) * .20)
    ax = F.unit(V(0, .2, 1))
    s = "drewno_mahon"
    for sg, z0 in ((1, .06), (-1, -.05)):    # wypukłe płyty
        for k0, k1, h0, h1 in ((0, .45, .030, .024), (.45, .82, .024, .008), (.82, 1.035, .008, 0)):
            for i in range(n):
                (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % n]
                q = [tl(xa * k0, .5 + (ya - .5) * k0, z0 + sg * h0), tl(xb * k0, .5 + (yb - .5) * k0, z0 + sg * h0), tl(xb * k1, .5 + (yb - .5) * k1, z0 + sg * h1), tl(xa * k1, .5 + (ya - .5) * k1, z0 + sg * h1)]
                if k0 == 0:
                    q = [q[0], q[2], q[3]]
                N = [F.unit(V(x * m, (y - .5) * m * .5 + .2 * sg, sg)) for x, y, m in ((xa, ya, k0), (xb, yb, k0), (xb, yb, k1), (xa, ya, k1))]
                if k0 == 0:
                    N = [N[0], N[2], N[3]]
                g.poly(q, "@" + s, sg * ax, normals=N)
    for i in range(n):
        (xa, ya), (xb, yb) = pts[i], pts[(i + 1) % n]
        o = V(yb - ya, xa - xb, 0)
        o = o if np.dot(o, V((xa + xb) / 2, ((ya + yb) / 2 - .5) * .6, 0)) > 0 else -o
        g.poly([tl(xa, ya, -.05), tl(xb, yb, -.05), tl(xb, yb, .06), tl(xa, ya, .06)], "@drewno_ciemne", o)
    g.curve([tl(x * 1.02, .5 + (y - .5) * 1.02, .060) for x, y in pts[::2]], .0035, "drewno_ciemne", 8, 2, True)
    c = lambda x0, x1, y0, y1, a, b, k=1.0: [[[tl(x * (1 if y == y0 else k), y, z) for z in (a, b)] for y in (y0, y1)] for x in (x0, x1)]
    g.soft_hexa(c(-.024, .024, .80, 1.18, .045, .085, .8), "@" + s, b=.008)
    g.soft_hexa(c(-.026, .026, .62, 1.18, .092, .110, .75), "@czarny", b=.005)
    g.soft_hexa(c(-.027, .027, .22, .37, .088, .104, 1.25), "@czarny", b=.006)          # strunociąg
    g.soft_hexa(c(-.045, .045, .455, .463, .085, .118, .8), "@drewno_jasne", b=.003)     # mostek
    for x in (-.036, .036):
        g.soft_hexa([[[tl(x + d, y, z) for z in (.080, .094)] for y in (.440, .458)] for d in (-.010, .010)], "@drewno_jasne", b=.003)
    for i in range(4):
        x = -.015 + i * .010
        g.tube([tl(x * 1.2, .37, .106), tl(x * 1.8, .464, .121), tl(x, 1.17, .113)], .0013, "chrom", 5)
    for x in (-1, 1):                        # efy
        g.curve([tl(x * .058, .535, .0835), tl(x * .068, .520, .083), tl(x * .072, .47, .082), tl(x * .092, .415, .076), tl(x * .100, .398, .073)], .0045, "czarny", 6)
        for q in ((x * .057, .538, .084), (x * .101, .395, .073)):
            g.turn(*tl(*q), [(.010, 0), (.008, .003), (0, .003)], "czarny", 10, ax)
    g.soft_hexa(c(-.020, .020, 1.18, 1.29, .040, .078, .9), "@" + s, b=.006)              # główka
    for i in range(4):
        sg = 1 if i % 2 else -1
        y = 1.195 + i * .022
        g.tube([tl(sg * .012, y, .058), tl(sg * .062, y, .058)], .005, "czarny", 8); g.ball(*tl(sg * .072, y, .058), .014, .010, .006, "czarny", 10, 6)
    sp = [tl(0, 1.29 + .034 + math.sin(t) * (.040 - t * .0042), .058 - math.cos(t) * (.040 - t * .0042)) for t in (i * .5 for i in range(16))]
    g.curve(sp, .011, s, 10, 2); g.tube([tl(-.026, 1.324, .058), tl(.026, 1.324, .058)], .010, s, 12)
    g.tube([tl(0, .17, .0), tl(0, .06, .0)], .006, "chrom", 8)
    # stojak
    for x in (-1, 1):
        g.tube([(0, .74, -.24), (x * .20, .012, -.26)], .010, "czarny")
        g.tube([(x * .035, .13, -.20), (x * .10, .13, -.02), (x * .10, .12, .10), (x * .10, .155, .115)], .009, "czarny", 8, .03)
        g.tube([(x * .10, .125, -.02), (x * .19, .012, .14)], .010, "czarny")
        for p in ((x * .20, .008, -.26), (x * .19, .008, .14)):
            g.ball(p[0], .010, p[2], .017, .010, .017, "guma", 10, 6)
    g.tube([(0, .74, -.24), (0, .70, -.155)], .010, "czarny"); g.tube([(-.05, .125, -.18), (.05, .125, -.18)], .009, "czarny")
    # smyczek
    g.curve([(.215, .16, .07), (.232, .55, .02), (.215, .92, -.05)], .0055, "drewno_ciemne", 8)
    g.tube([(.200, .175, .075), (.203, .91, -.045)], .003, "papier", 6)
    g.pad(.197, .222, .165, .215, .055, .078, "czarny", .004); g.pad(.200, .218, .90, .925, -.058, -.040, "papier", .003)
    g.tube([(.10, .13, .06), (.17, .15, .07), (.215, .155, .075)], .005, "czarny", 8)


LANDS = [        # uproszczone kontynenty: (długość, szerokość geograficzna)
    [(-165, 66), (-125, 70), (-80, 73), (-60, 52), (-70, 44), (-81, 28), (-97, 26), (-90, 16), (-83, 9), (-105, 20), (-122, 37), (-130, 55)],
    [(-78, 8), (-60, 10), (-36, -6), (-40, -22), (-58, -36), (-68, -54), (-74, -44), (-71, -18), (-81, -4)],
    [(-16, 15), (-8, 34), (11, 36), (32, 31), (43, 12), (51, 11), (40, -14), (33, -27), (19, -34), (11, -12), (8, 4), (-8, 5)],
    [(-9, 38), (-4, 48), (8, 56), (24, 70), (60, 69), (105, 76), (170, 68), (160, 58), (138, 50), (122, 38), (120, 24), (106, 10), (98, 18), (88, 22), (78, 8), (70, 22), (52, 26), (44, 14), (35, 32), (28, 38), (14, 40)],
    [(115, -22), (130, -12), (142, -11), (152, -26), (146, -38), (132, -32), (116, -34)],
    [(-52, 62), (-24, 70), (-22, 81), (-58, 81)],
]


@item
def globus(g):
    """Duży globus podłogowy w drewnianym stojaku."""
    s = "drewno_mahon"
    C, R = V(0, .66, 0), .235
    q = math.radians(23)
    ax, e1 = V(math.sin(q), math.cos(q), 0), V(math.cos(q), -math.sin(q), 0)
    e2 = np.cross(e1, ax)
    at = lambda lo, la, r=R: C + (e1 * math.cos(math.radians(la)) * math.cos(math.radians(lo)) + e2 * math.cos(math.radians(la)) * math.sin(math.radians(lo)) + ax * math.sin(math.radians(la))) * r
    n, m = 40, 20
    for i in range(m):
        for j in range(n):
            a = [(j * 360 / n, -90 + i * 180 / m), ((j + 1) * 360 / n, -90 + i * 180 / m), ((j + 1) * 360 / n, -90 + (i + 1) * 180 / m), (j * 360 / n, -90 + (i + 1) * 180 / m)]
            a = a[1:] if i == 0 else (a[:3] if i == m - 1 else a)
            p = [at(*x) for x in a]
            N = [F.unit(x - C) for x in p]
            g.poly(p, "@morze", sum(N), normals=N)
    for k, poly in enumerate(LANDS):
        c = np.mean(np.array(poly, float), 0)
        fine = []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            for t in (0, .34, .67):
                fine.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        L = 5
        for a, b in zip(fine, fine[1:] + fine[:1]):
            for i in range(L):
                t0, t1 = i / L, (i + 1) / L
                w = lambda x, t: at(c[0] + (x[0] - c[0]) * t, c[1] + (x[1] - c[1]) * t, R * 1.012)
                p = [w(a, t0), w(b, t0), w(b, t1), w(a, t1)] if i else [w(a, 0), w(b, t1), w(a, t1)]
                N = [F.unit(x - C) for x in p]
                g.poly(p, "@" + ("lad", "tk_zielen", "zolty", "lad", "pomarancz", "ceramika")[k], sum(N), normals=N)
            g.tube([at(*a, R * 1.008), at(*b, R * 1.008)], .0022, "drewno_ciemne", 5)
    g.curve([at(j * 15, 0, R * 1.004) for j in range(24)], .0016, "bl_czerwona", 6, 2, True)
    mer = [C + (ax * math.cos(t) + e1 * math.sin(t)) * (R + .026) for t in (math.pi * i / 20 for i in range(21))]
    g.tube(mer, .009, "zloto", 10, 1e-5)
    for sg in (-1, 1):
        g.turn(*(C + ax * sg * (R - .004)), [(.012, 0), (.012, .032), (.020, .036), (.018, .046), (0, .052)], "zloto", 14, ax * sg)
    # obręcz z horyzontem i cztery nogi
    F.lathe(g, C - V(0, .012, 0), (0, 1, 0), [(R + .045, 0), (R + .105, 0), (R + .110, .010), (R + .105, .026), (R + .045, .026), (R + .045, 0)], "@" + s, 44)
    F.lathe(g, C + V(0, .0145, 0), (0, 1, 0), [(R + .052, 0), (R + .092, .0003)], "@papier", 44)
    for i in range(24):
        t = math.tau * i / 24
        d = V(math.cos(t), 0, math.sin(t))
        w = V(-d[2], 0, d[0]) * .003
        a, b = C + d * (R + .056) + V(0, .0155, 0), C + d * (R + (.082 if i % 2 else .072)) + V(0, .0155, 0)
        g.poly([a - w, b - w, b + w, a + w], "@bl_czerwona", V(0, 1, 0))
    for i in range(4):
        t = math.tau * (i + .5) / 4
        d = V(math.cos(t), 0, math.sin(t))
        p, o = C + d * (R + .075) - V(0, .012, 0), d * .30
        F.lathe(g, o, p - o, [(0, 0), (.020, 0), (.028, .02), (.022, .05), (.032, .16), (.024, .20), (.030, .23), (.022, .34), (.034, .50), (.026, .56), (.034, float(np.linalg.norm(p - o)))], "@" + s, 16)
        g.tube([d * .285 + V(0, .17, 0), V(0, .15, 0)], .012, s, 10)
    g.turn(0, .10, 0, [(0, 0), (.028, .01), (.050, .04), (.046, .07), (.024, .09), (.030, .11), (.014, .14), (0, .145)], s, 20, soft=True)
    g.tube([C - ax * (R + .026), V(0, .24, 0)], .010, "zloto", 10)


@item
def fortepian(g):
    """Fortepian salonowy: pudło z esowatym bokiem, trzy toczone nogi na rolkach, lira z pedałami."""
    s, F0 = "fortepian", .44
    def zb(x):                       # tylna krawędź pudła: ogon z lewej, esowaty bok z prawej
        t = (x + .70) / 1.40
        if t < .06:
            return -.94 + .10 * (1 - math.sqrt(max(0, 1 - (1 - t / .06) ** 2)))
        k = min(max((t - .20) / .80, 0), 1)
        return -.94 + .86 * (k * k * (3 - 2 * k)) + .02 * (t - .06)
    n = 44
    def slab(y0, y1, e, front, slot, top=True, bottom=False):
        X = [(-.70 - e) + (1.40 + 2 * e) * i / n for i in range(n + 1)]
        Z = [zb(min(max(x, -.70), .70)) - e for x in X]
        N_ = [F.unit(V(Z[min(i + 1, n)] - Z[max(i - 1, 0)], 0, -(X[min(i + 1, n)] - X[max(i - 1, 0)]))) for i in range(n + 1)]
        for i in range(n):
            a, b = i, i + 1
            g.poly([V(X[a], y0, Z[a]), V(X[b], y0, Z[b]), V(X[b], y1, Z[b]), V(X[a], y1, Z[a])], "@" + slot, N_[a] + N_[b], normals=[N_[a], N_[b], N_[b], N_[a]])
            for on, y, d in ((top, y1, 1), (bottom, y0, -1)):
                if on:
                    g.poly([V(X[a], y, Z[a]), V(X[b], y, Z[b]), V(X[b], y, front), V(X[a], y, front)], "@" + slot, V(0, d, 0))
        for x, z, d in ((X[0], Z[0], -1), (X[-1], Z[-1], 1)):
            g.poly([V(x, y0, z), V(x, y0, front), V(x, y1, front), V(x, y1, z)], "@" + slot, V(d, 0, 0))
        g.poly([V(X[0], y0, front), V(X[-1], y0, front), V(X[-1], y1, front), V(X[0], y1, front)], "@" + slot, V(0, 0, 1))
    slab(.50, .53, .012, .18, s, bottom=True)
    slab(.53, .80, 0, .20, s)
    slab(.555, .567, .003, .20, "zloto", False)                 # złota żyłka dookoła
    slab(.80, .822, .016, -.14, s); slab(.822, .830, .006, -.14, s)
    g.rbox(-.716, .716, .80, .824, -.135, .21, s, .008)        # przednia klapa na zawiasie
    g.tube([(-.68, .828, -.138), (.68, .828, -.138)], .005, "zloto", 8)
    # klawiatura
    g.rbox(-.70, .70, .50, .575, .19, F0, s, .010)
    for x in (-1, 1):
        a, b = sorted((x * .70, x * .625))
        g.pad(a, b, .54, .735, .16, F0 + .005, s, .030)
        g.rbox(*sorted((x * .625, x * .59)), .57, .632, .22, F0 - .01, "drewno_mahon", .006)
    w = 1.18 / 36
    for i in range(36):
        x = -.59 + i * w
        g.rbox(x + .0007, x + w - .0007, .575, .618, .235, F0 - .012, "ceramika", .003)
        if i % 7 not in (2, 6) and i < 35:
            g.rbox(x + w - .009, x + w + .009, .612, .634, .235, .35, "czarny", .003)
    g.rbox(-.60, .60, .60, .624, .215, .237, "tk_bordo", .003)
    g.soft_hexa([[[V(x, .62 + b * .165, .222 - b * .035 + a) for a in (0, .016)] for b in (0, 1)] for x in (-.60, .60)], "@" + s, b=.005)
    f = Facade(g, V(0, .705, .2205), F.unit(V(0, .21, 1)), 1, 0, 1, "@zloto")
    for u, r in ((-.05, .012), (0, .018), (.05, .012)):
        g.turn(*f.P(u, 0, -.002), [(r, 0), (r * .8, .004), (0, .005)], "zloto", 14, tuple(f.n))
    # pulpit z nutami
    g.soft_hexa([[[V(x, .826 + b * .10, .06 - b * .07 + a) for a in (0, .014)] for b in (0, 1)] for x in (-.36, .36)], "@" + s, b=.004)
    g.rbox(-.36, .36, .824, .838, .055, .095, s, .004)
    for x in (-.115, .115):
        q = lambda u, v, d: V(x + u, .840 + v * .085, .083 - v * .058 + d)
        g.soft_hexa([[[q(u, v, d) for d in (-.004, .002)] for v in (0, 1)] for u in (-.108, .108)], "@papier", b=.001)
        for i in range(4):
            v = .16 + i * .20
            g.poly([q(-.088, v, .0035), q(.088, v, .0035), q(.088, v + .05, .0035), q(-.088, v + .05, .0035)], "@tk_szary", V(0, .5, 1))
    # nogi na rolkach
    for x, z in ((-.56, .27), (.56, .27), (-.40, -.68)):
        g.rbox(x - .062, x + .062, .43, .50, z - .062, z + .062, s, .012)
        g.turn(x, .06, z, [(.026, 0), (.032, .02), (.026, .05), (.040, .10), (.054, .24), (.050, .31), (.036, .345), (.056, .37)], s, 20, soft=True)
        g.turn(x, .045, z, [(.030, 0), (.034, .012), (.026, .026)], "zloto", 16)
        g.turn(x - .014, .028, z + .012, [(0, 0), (.022, 0), (.028, .006), (.028, .022), (.022, .028), (0, .028)], "zloto", 16, (1, 0, 0))
    # lira
    for x in (-1, 1):
        g.curve([(x * .045, .50, .05), (x * .085, .40, .055), (x * .05, .28, .06), (x * .075, .17, .065)], .011, s, 10)
    for x in (-.02, .02):
        g.tube([(x, .50, .055), (x, .18, .065)], .0035, "zloto", 8)
    g.rbox(-.13, .13, .115, .175, .02, .11, s, .012)
    for x in (-.07, 0, .07):
        g.pad(x - .020, x + .020, .118, .134, .09, .20, "zloto", .007)
    g.tube([(0, .14, .02), (0, .50, -.22)], .006, "zloto", 8)


@item
def mebloscianka(g):
    """Segment na wysoki połysk: barek, witryna z kryształami, książki i szuflady."""
    s, c, D = "polysk", "drewno_ciemne", .21
    W = (-1.05, -.35, .35, 1.05)
    g.rbox(-1.05, 1.05, 0, .07, -.18, .17, c, .006)
    g.rbox(-1.05, 1.05, .07, .10, -.21, D, s, .006); g.rbox(-1.07, 1.07, 2.02, 2.06, -.22, D + .015, s, .010)
    for x in W:
        g.rbox(x - .014, x + .014, .10, 2.02, -.21, D, s, .005)
    g.rbox(-1.04, 1.04, .10, 2.02, -.215, -.195, c, .003)
    g.rbox(-1.05, 1.05, .76, .79, -.21, D, s, .006)
    def pull(f, u, v, vert=True):
        a, b = (.010, .055) if vert else (.055, .010)
        F.rb(f, u - a, u + a, v - b, v + b, .010, .024, "@zloto", .005)
    def door(x0, x1, y0, y1, h=0):
        f = g.front(D - .004, (x0 + x1) / 2)
        w = (x1 - x0) / 2 - .004
        with F.leaf(g, f, -w, w, y0, y1, h > 0, (0, .435, -.13)) if h else contextlib.nullcontext():
            F.rb(f, -w, w, y0 + .004, y1 - .004, 0, .022, "@" + s, .006)
            if h:
                pull(f, h * (w - .035), (y0 + y1) / 2)
        return f
    for a, b in ((-1.036, -.364), (.364, 1.036)):
        g.rbox(a, b, .41, .43, -.20, D - .03, c, .003); f = g.front(D)
        for y, k in ((.10, "garnki" if a < 0 else "ubrania"), (.435, "talerze" if a < 0 else "papiery")):
            F.stuff(f, a + .03, b - .03, y, y + .27, -.39, -.21, k, 4)
    # dół: drzwiczki, szuflady, drzwiczki
    for a, b in ((-1.036, -.70), (-.70, -.364)):
        door(a, b, .10, .76, 1 if a < -1 else -1)
    for a, b in ((.364, .70), (.70, 1.036)):
        door(a, b, .10, .76, 1 if a < .5 else -1)
    for i in range(3):
        with F.drawer(g, g.front(D - .004), -.336, .336, .10 + i * .22, .32 + i * .22, .36, "@drewno_jasne", ("ubrania", "ubrania", "sztucce")[i], False):
            f = door(-.336, .336, .10 + i * .22, .32 + i * .22); pull(f, 0, .21 + i * .22, False)
    # lewa kolumna: książki na trzech półkach
    r = random.Random(9)
    cols = ("tk_bordo", "tk_granat", "tk_zielen", "tk_musztarda", "tk_braz", "papier", "bl_niebieska")
    for j, y in enumerate((.79, 1.20, 1.61)):
        if j:
            g.rbox(-1.036, -.364, y - .024, y, -.20, D - .02, s, .004)
        x = -1.02
        while x < -.48 - j * .06:
            w, h = r.uniform(.024, .046), r.uniform(.23, .32)
            k = r.choice(cols)
            g.rbox(x, x + w - .002, y, y + h, -.15, .06 + r.uniform(-.015, .01), k, .004)
            for v in (.05, h - .05):
                g.box(x + .003, x + w - .005, y + v, y + v + .008, .06, .073, "@zloto") if k != "papier" else None
            x += w
    g.turn(-.43, 1.61, .02, [(0, 0), (.028, 0), (.040, .03), (.046, .07), (.030, .13), (.018, .17), (.026, .20), (.018, .20), (0, .06)], "bl_mieta", 20, soft=True)
    # środek: otwarty barek z lusterkiem i telewizorowa półka z serwetą
    g.rbox(-.336, .336, 1.34, 1.366, -.20, D - .01, s, .004)
    f = g.front(-.194); F.rb(f, -.32, .32, .80, 1.33, 0, .004, "@chrom", .002)
    for x, k, h in ((-.24, "tk_zielen", .27), (-.14, "sk_braz", .24), (-.05, "bl_czerwona", .29)):
        g.turn(x, .79, -.04, [(0, 0), (.034, 0), (.036, .02), (.036, h * .55), (.014, h * .74), (.012, h * .92), (.016, h * .93), (.016, h), (0, h)], k, 18)
        g.turn(x, .79 + h * .18, -.04, [(.0372, 0), (.0372, h * .25)], "papier", 18)
        g.turn(x, .79 + h, -.04, [(.013, 0), (.013, .014), (0, .016)], "zloto", 12)
    for i in range(4):
        x, z = .08 + (i % 2) * .085, -.08 + (i // 2) * .09
        g.turn(x, .79, z, [(0, 0), (.024, 0), (.022, .004), (.004, .010), (.004, .055), (.020, .075), (.024, .115), (.021, .115), (0, .07)], "szyba", 14)
    g.rbox(-.336, .336, .775, .79, D, D + .012, "zloto", .003)
    g.rbox(-.16, .16, 1.366, 1.370, -.10, .17, "tk_biel", .001)      # serwetka i radio
    g.pad(-.17, .17, 1.37, 1.55, -.10, .06, "drewno_mahon", .020)
    f = g.front(.06); F.rb(f, -.155, .04, 1.39, 1.53, 0, .006, "@tk_krem", .004)
    for i in range(7):
        f.box(-.14 + i * .025, -.132 + i * .025, 1.40, 1.52, .006, .009, "@tk_braz")
    for v in (1.425, 1.495):
        g.knob(f, .10, v, 0, "zloto", .020)
    g.tube([(.12, 1.55, -.05), (.24, 1.84, -.07)], .002, "stal", 6)
    # prawa kolumna: witryna z kryształami
    g.rbox(.364, 1.036, 1.40, 1.412, -.19, .15, "szyba", .002)
    for y, lst in ((.79, (.47, .62, .78, .93)), (1.412, (.46, .60, .75, .93))):
        for i, x in enumerate(lst):
            if (i + (y > 1)) % 2:
                g.turn(x, y, -.03, [(0, 0), (.040, 0), (.044, .012), (.020, .03), (.052, .08), (.072, .135), (.064, .135), (0, .06)], "szyba", 14)
            else:
                g.turn(x, y, -.03, [(0, 0), (.036, 0), (.038, .02), (.046, .10), (.030, .17), (.050, .235), (.044, .235), (0, .10)], ("szyba", "bl_niebieska")[y > 1 and i == 1], 12)
    for a, b, h in ((.364, .698, 1), (.702, 1.036, -1)):
        f = g.front(D - .02, (a + b) / 2); w = (b - a) / 2
        for u0, u1, v0, v1 in ((-w, -w + .035, .795, 2.015), (w - .035, w, .795, 2.015), (-w + .035, w - .035, .795, .835), (-w + .035, w - .035, 1.975, 2.015)):
            F.rb(f, u0, u1, v0, v1, 0, .020, "@" + s, .004)
        g.poly([f.P(-w + .03, .83, .010), f.P(w - .03, .83, .010), f.P(w - .03, 1.98, .010), f.P(-w + .03, 1.98, .010)], "@szyba", f.n)
        pull(f, h * (w - .018), 1.38)
    # skarby na górze środka: pudełko po butach i globus z wakacji
    door(-.336, .336, 1.70, 2.02); pull(g.front(D - .004), 0, 1.74, False); g.rbox(-.336, .336, 1.676, 1.70, -.20, D - .006, s, .004)
    b = g.front(-.215, 0, True)
    for u in (-.70, 0, .70):
        F.rb(b, u - .33, u + .33, .12, 2.0, 0, .005, "@karton", .003)


@item
def wersalka(g):
    """Wersalka z pojemnikiem na pościel: siedzisko, oparcie z wałkami, drewniane boki i narzuta."""
    s, c = "tk_pomarancz", "tk_braz"
    g.rbox(-.93, .93, .11, .27, -.38, .40, "polysk", .012)
    for x in (-1, 1):
        for z in (-.30, .32):
            g.turn(x * .80, 0, z, [(0, 0), (.018, 0), (.024, .015), (.032, .115)], "drewno_ciemne", 14)
        a, b = sorted((x * .93, x * .985))
        q = [(-.42, .10), (.42, .10), (.44, .50), (.40, .56), (-.18, .60), (-.34, .84), (-.44, .84)]
        for xx, h in ((a, -1), (b, 1)):
            g.poly([V(xx, .10, z) if False else V(xx, y, z) for z, y in q[:5]] , "@polysk", V(h, 0, 0)); g.poly([V(xx, y, z) for z, y in (q[0], q[4], q[5], q[6])], "@polysk", V(h, 0, 0))
        cz, cy = 0, .45
        for (z0, y0), (z1, y1) in zip(q, q[1:] + q[:1]):
            nn = V(0, -(z1 - z0), y1 - y0) * (1 if (z0 * y1 - z1 * y0) < 1e9 else 1)
            m = V(0, (y0 + y1) / 2 - cy, (z0 + z1) / 2 - cz)
            g.poly([V(a, y0, z0), V(b, y0, z0), V(b, y1, z1), V(a, y1, z1)], "@polysk", nn if np.dot(nn, m) > 0 else -nn)
    for a, b in ((-.92, -.005), (.005, .92)):
        g.pad(a, b, .27, .46, -.20, .43, s, .06, .018)
        g.pad(a, b, .42, .88, -.40, -.17, s, .07, .020)
        g.loop(a + .02, b - .02, -.16, .40, .447, c)
    for i in range(3):
        for a in (-.46, .46):            # guziki na oparciu
            g.turn(a + (i - 1) * .26, .66, -.158, [(.018, 0), (.014, .010), (0, .013)], c, 12, (0, 0, 1))
    # narzuta w pasy i wałek
    for i, k in enumerate(("tk_krem", c, "tk_krem", "tk_zielen", "tk_krem")):
        x = .34 + i * .075
        g.pad(x, x + .078, .462, .490, -.18, .450, k, .008); g.pad(x, x + .078, .30, .485, .432, .456, k, .008)
        for j in range(3):
            g.tube([(x + .014 + j * .025, .305, .446), (x + .014 + j * .025, .262, .448)], .0025, k, 6)
    g.turn(-.90, .535, -.06, [(0, 0), (.055, 0), (.078, .015), (.078, .565), (.055, .58), (0, .58)], c, 22, (1, 0, 0))
    for x in (-.904, -.316):
        g.turn(x, .535, -.06, [(.016, 0), (.013, .006), (0, .008)] if x > -.5 else [(0, -.004), (.016, 0), (.016, .004)], s, 12, (1, 0, 0))
    b = g.front(-.38, 0, True); F.rb(b, -.92, .92, .12, .82, 0, .050, "@" + c, .008)
    for x in (-.45, .45):
        g.pad(x - .05, x + .05, .20, .235, .395, .412, "zloto", .008)


@item
def kwietnik(g):
    """Metalowy kwietnik z PRL-u: trzy kółka, trzy doniczki, paprotka, która przeżyła wszystkich."""
    k = "bl_biala"
    g.tube([(0, .02, 0), (0, 1.24, 0)], .010, k, 12)
    g.ball(0, 1.255, 0, .022, .022, .022, "zloto", 14, 8)
    for i in range(3):
        t = math.tau * i / 3 + .5
        x, z = math.cos(t), math.sin(t)
        g.curve([(0, .20, 0), (x * .10, .16, z * .10), (x * .20, .05, z * .20), (x * .24, .012, z * .24)], .009, k, 10)
        g.ball(x * .24, .014, z * .24, .017, .014, .017, "guma", 12, 6)
    r = random.Random(3)
    for lv, (y, t, pot) in enumerate(((.42, .6, "bl_czerwona"), (.74, 2.7, "bl_niebieska"), (1.04, 4.8, "zolty"))):
        cx, cz = .165 * math.cos(t), .165 * math.sin(t)
        g.curve([(0, y - .10, 0), (cx * .30, y - .055, cz * .30), (cx * .45, y - .01, cz * .45)], .007, k, 8)
        ring = [(cx + .092 * math.cos(math.tau * i / 24), y, cz + .092 * math.sin(math.tau * i / 24)) for i in range(25)]
        g.tube(ring, .006, k, 8)
        g.turn(cx, y - .09, cz, [(0, 0), (.058, 0), (.064, .01), (.080, .13), (.090, .132), (.092, .165), (.080, .165), (.074, .148), (0, .148)], pot, 24)
        g.turn(cx, y - .02, cz, [(.0765, 0), (.0800, .022)], "papier", 24)
        g.turn(cx, y + .052, cz, [(.074, 0), (0, .008)], "ziemia" if False else "drewno_ciemne", 20)
        top = y + .06
        if lv == 0:                        # sansewieria
            for i in range(9):
                a, q = r.uniform(0, math.tau), r.uniform(.008, .040)
                h = r.uniform(.15, .24); x0, z0 = cx + q * math.cos(a), cz + q * math.sin(a)
                lx, lz = .35 * q * math.cos(a) * 3, .35 * q * math.sin(a) * 3
                u = V(-math.sin(a), 0, math.cos(a))
                g.loft([((x0 + lx * v, top + h * v, z0 + lz * v), tuple(u * w), tuple(V(math.cos(a), 0, math.sin(a)) * .005)) for v, w in ((-.05, .010), (.35, .018), (.75, .014), (1, .001))], "tk_zielen", 10, False)
        else:                              # paproć / trzykrotka zwisająca
            m = 16 if lv == 2 else 12
            for i in range(m):
                a = math.tau * i / m + r.uniform(-.15, .15)
                R_, dn = r.uniform(.12, .20), r.uniform(.04, .20)
                d = V(math.cos(a), 0, math.sin(a)); o = V(cx, top, cz); side = V(-d[2], 0, d[0])
                path = [o + d * .015, o + d * R_ * .4 + V(0, .085, 0), o + d * R_ * .8 + V(0, .06, 0), o + d * R_ + V(0, .02 - dn, 0)]
                g.curve(path, .003, "tk_zielen", 6)
                for j in range(9):
                    v = (j + 1.5) / 10.5
                    q = (1 - v) ** 2 * path[0] + 2 * v * (1 - v) * (path[1] + V(0, .04, 0)) + v * v * path[3]
                    for e in (-1, 1):
                        L = .040 * (1 - .55 * v)
                        c = q + side * e * L * .55
                        g.loft([(tuple(c - side * e * L * .5), tuple(d * .001), (0, .001, 0)), (tuple(c), tuple(d * .009), (0, .003, 0)), (tuple(c + side * e * L * .5 - V(0, .008, 0)), tuple(d * .001), (0, .001, 0))], "tk_zielen", 6, False)


@item
def akordeon(g):
    """Akordeon wujka Zenka: perłowe boki, miech w harmonijkę, klawisze i guziki basów."""
    s = "bl_czerwona"
    n = 13
    for i in range(n):                     # miech
        x = -.085 + i * .165 / (n - 1)
        k = .012 if i % 2 else 0
        g.pad(x - .0075, x + .0075, .045 - k, .405 + k, -.095 - k, .095 + k, "tk_bordo" if i % 2 else "czarny", .006)
        for y in (.045 - k, .405 + k):
            for z in (-.095 - k, .095 + k):
                if i % 2:
                    g.ball(x, y, z, .010, .010, .010, "zloto", 10, 6)
    g.pad(.088, .190, .015, .435, -.11, .11, s, .035); g.pad(-.185, -.092, .015, .435, -.11, .11, s, .035)
    for x0, x1 in ((.092, .100), (-.104, -.096)):
        g.rbox(x0, x1, .012, .438, -.113, .113, "zloto", .003)
    # kratka z ornamentem
    f = Facade(g, V(.139, .225, .11), V(0, 0, 1), 1, 0, 1, "@zloto")
    F.rb(f, -.032, .032, -.17, .17, 0, .008, "@ceramika", .008)
    for i in range(11):
        F.rb(f, -.024, .024, -.155 + i * .029, -.141 + i * .029, .006, .011, "@zloto", .003)
    # klawiatura
    g.rbox(.188, .285, .035, .415, .020, .085, "czarny", .008)
    m = 17
    h = .36 / m
    for i in range(m):
        y = .045 + i * h
        g.rbox(.196, .292, y + .0008, y + h - .0008, .078, .096, "ceramika", .003)
        if i % 7 not in (2, 6) and i < m - 1:
            g.rbox(.196, .248, y + h - .0055, y + h + .0055, .092, .106, "czarny", .002)
    for i in range(5):                     # rejestry
        g.rbox(.108 + (i % 2) * 0, .172, .085 + i * .06, .103 + i * .06, .116, .124, ("ceramika", "czarny")[i % 2], .004)
    # basy
    for i in range(12):
        for j in range(5):
            g.turn(-.186, .075 + i * .027 + j * .004, -.055 + j * .024, [(.0075, 0), (.0070, .008), (0, .011)], ("ceramika", "zloto")[(i + j) % 6 == 0], 10, (-1, 0, 0))
    g.snake([(-.17, .06, .118), (-.215, .14, .128), (-.222, .225, .13), (-.215, .31, .128), (-.17, .39, .118)], [.010] * 5, "sk_braz", 10, 4, 1.6)
    # pasy na ramiona
    for x in (-.135, .135):
        g.snake([(x, .40, -.105), (x, .36, -.175), (x * .95, .225, -.205), (x, .09, -.175), (x, .05, -.105)], [.012] * 5, "sk_braz", 10, 5, 1.8)
        for y in (.05, .40):
            g.pad(x - .018, x + .018, y - .014, y + .014, -.120, -.105, "zloto", .005)
    f = Facade(g, V(-.139, .225, .11), V(0, 0, 1), 1, 0, 1, "@zloto")
    g.heart(f, 0, .06, .024, "zloto", .002)
    for i in range(3):
        g.turn(*f.P(0, -.03 - i * .045, -.002), [(.011, 0), (.008, .005), (0, .006)], "ceramika", 12, (0, 0, 1))


@item
def frania(g):
    """Pralka Frania: emaliowany kubeł na trzech nogach, wyżymaczka z korbą i wąż."""
    e = "bl_biala"
    g.turn(0, .20, 0, [(0, 0), (.20, 0), (.235, .02), (.245, .05), (.245, .49), (.250, .505), (.258, .515), (.250, .528), (.236, .528), (.230, .50), (.226, .30), (0, .30)], e, 36)
    for y in (.26, .62):
        g.turn(0, y, 0, [(.247, 0), (.2505, .004), (.2505, .014), (.247, .018)], "bl_niebieska", 36)
    g.turn(0, .60, 0, [(0, 0), (.228, 0)], "woda", 30)
    r = random.Random(5)
    for i in range(16):                    # piana
        a, q = r.uniform(0, math.tau), r.uniform(.02, .17)
        k = r.uniform(.022, .042); g.ball(q * math.cos(a), .605, q * math.sin(a), k, k * .7, k, "ceramika", 12, 7)
    g.loft([((.06, .605, .05), (.06, 0, 0), (0, 0, .03)), ((.10, .66, .08), (.045, 0, .01), (0, .01, .03)), ((.140, .755, .125), (.045, 0, -.03), (0, .014, .010)), ((.192, .755, .185), (.055, 0, -.05), (0, .014, .010)), ((.206, .70, .202), (.058, 0, -.05), (.008, 0, .008)), ((.206, .60, .202), (.062, 0, -.055), (.008, 0, .008))], "tk_roz", 14)
    for i in range(3):
        t = math.tau * i / 3 + math.pi / 6
        x, z = math.cos(t), math.sin(t)
        g.tube([(x * .20, .26, z * .20), (x * .245, .03, z * .245)], .012, e, 12)
        g.turn(x * .247, 0, z * .247, [(0, 0), (.024, 0), (.026, .012), (.020, .036), (0, .038)], "guma", 16)
    # silnik pod spodem i wyłącznik
    g.turn(0, .09, 0, [(0, 0), (.07, 0), (.082, .015), (.082, .10), (.06, .12)], "stal", 24)
    f = g.front(.243); F.rb(f, -.055, .055, .30, .42, -.01, .020, "@czarny", .010); g.knob(f, 0, .36, .018, "bl_czerwona", .022)
    F.rb(f, -.09, .09, .50, .565, -.012, .010, "@zloto", .008)
    for i, w in enumerate((.018, .012, .020, .010, .016)):
        f.box(-.07 + i * .030, -.07 + i * .030 + w, .518, .547, .010, .013, "@bl_czerwona")
    # wyżymaczka
    for x in (-1, 1):
        g.rbox(x * .165 - .016, x * .165 + .016, .70, .97, -.225, -.165, "stal", .008)
        g.rbox(x * .165 - .022, x * .165 + .022, .66, .73, -.262, -.150, "zeliwo", .008)
        g.turn(x * .165, .97, -.195, [(.010, 0), (.010, .04), (.022, .044), (.022, .056), (0, .060)], "zloto", 12)
    for y in (.80, .868):
        g.turn(-.150, y, -.195, [(0, 0), (.028, 0), (.033, .008), (.033, .292), (.028, .30), (0, .30)], "ceramika", 20, (1, 0, 0))
    g.rbox(-.17, .17, .935, .955, -.215, -.175, "stal", .006)
    g.tube([(.15, .80, -.195), (.225, .80, -.195), (.225, .92, -.195)], .009, "zeliwo", 10)
    g.turn(.222, .92, -.195, [(0, 0), (.014, 0), (.018, .02), (.016, .07), (0, .078)], "drewno_mahon", 14, (1, 0, 0))
    # wąż i kabel
    g.snake([(-.22, .27, .05), (-.29, .25, .07), (-.302, .36, .08), (-.29, .56, .07), (-.262, .72, .04), (-.235, .69, .01)], [.014, .016, .016, .016, .016, .014], "guma", 12, 5)
    g.curve([(.0, .12, -.08), (.10, .06, -.20), (.18, .015, -.25), (.05, .010, -.29), (-.08, .010, -.27), (-.02, .012, -.22)], .004, "czarny", 8)


@item
def futon(g):
    """Rozkładany futon na sosnowym stelażu: materac w pół, dwie poduchy i koc."""
    w, t = "drewno_jasne", "tk_granat"
    for x in (-1, 1):
        a, b = sorted((x * .70, x * .765))
        for z in (-.30, .34):
            g.pad(a, b, 0, .56 if z > 0 else .50, z - .035, z + .035, w, .012)
        g.pad(a - .012, b + .012, .53, .575, -.36, .40, w, .014)
        g.pad(a + .012, b - .012, .16, .22, -.30, .34, w, .010)
        for i in range(4):
            g.rbox(a + .022, b - .022, .21, .54, -.19 + i * .12, -.165 + i * .12, w, .004)
    g.pad(-.71, .71, .17, .235, .30, .345, w, .010); g.pad(-.71, .71, .17, .235, -.32, -.275, w, .010)
    for i in range(9):
        z = -.23 + i * .062
        g.rbox(-.70, .70, .222, .240, z - .020, z + .020, w, .004)
    q = lambda y: -.245 - (y - .26) * .28                       # pochylone oparcie
    for i in range(7):
        x = -.60 + i * .20
        g.soft_hexa([[[V(x + e * .028, y, q(y) + d) for d in (-.022, 0)] for y in (.24, .84)] for e in (-1, 1)], "@" + w, b=.004)
    g.pad(-.70, .70, .82, .875, q(.84) - .032, q(.84) + .020, w, .012)
    for a, b in ((-.685, -.232), (-.228, .228), (.232, .685)):
        g.pad(a, b, .238, .405, -.20, .385, t, .060, .014)
        y0, y1 = .36, .86
        R = [((a + b) / 2, y0 + (y1 - y0) * k, q(y0 + (y1 - y0) * k) + .075) for k in (0, .06, .2, .5, .8, .94, 1)]
        g.loft([(c, ((b - a) / 2 * m, 0, 0), (0, 0, .072 * n)) for c, m, n in zip(R, (.90, .985, 1, 1, 1, .985, .90), (.35, .8, 1, 1.04, 1, .8, .35))], t, 28)
        for x in (a + .11, b - .11):
            for z in (-.02, .22):
                g.turn(x, .414, z, [(.014, 0), (.011, .008), (0, .010)], "tk_krem", 12)
    g.pad(-.64, -.30, .41, .73, -.09, .05, "tk_musztarda", .06, .035); g.pad(.30, .62, .41, .71, -.08, .05, "tk_krem", .06, .035)
    for i, k in enumerate(("tk_roz", "tk_krem", "tk_roz")):      # koc przerzucony przez poręcz
        z = -.05 + i * .085
        g.pad(.660, .800, .566, .592, z, z + .088, k, .008); g.pad(.776, .802, .28, .585, z, z + .088, k, .008); g.pad(.655, .684, .42, .585, z, z + .088, k, .008)
        for j in range(4):
            g.tube([(.789, .285, z + .012 + j * .021), (.790, .245, z + .012 + j * .021)], .0022, k, 6)


@item
def pralkosuszarka(g):
    """Wieża z pralki i suszarki: jedyny sposób na pranie w klitce."""
    s = "bl_biala"
    for k, y in enumerate((.0, .86)):
        g.rbox(-.30, .30, y + .025, y + .845, -.27, .26, s, .014)
        f = g.front(.26)
        F.rb(f, -.294, .294, y + .70, y + .835, 0, .014, "@" + ("bl_czarna" if k else s), .006)
        F.rb(f, -.06, .10, y + .735, y + .805, .012, .017, "@ekran", .004)
        for i in range(3 + k):
            f.box(-.045 + i * .034, -.022 + i * .034, y + .755, y + .785, .017, .019, "@swiatlo" if (i + k) % 2 else "@bl_mieta", "d")
        g.knob(f, .20, y + .768, .012, "chrom", .034)
        f.box(.198, .202, y + .775, y + .798, .052, .054, "@czarny", "d")
        c = f.P(0, y + .385, 0)
        F.lathe(g, c, f.n, [(.225, 0), (.225, .012), (.210, .024), (.172, .030), (.160, .018)], "@bl_czarna" if not k else "@chrom", 36)
        F.lathe(g, c, f.n, [(.160, .018), (.12, .040), (.06, .054), (0, .058)], "@ekran", 32)
        F.rb(f, -.214, -.176, y + .34, y + .43, .020, .042, "@chrom", .006)
        if not k:
            F.rb(f, -.27, -.10, y + .725, y + .815, .012, .022, "@" + s, .006); F.rb(f, -.23, -.14, y + .738, y + .752, .020, .028, "@tk_szary", .004)
            F.rb(f, .14, .27, .05, .13, 0, .008, "@" + s, .004); g.turn(*f.P(.205, .09, .008), [(.016, 0), (.012, .004), (0, .004)], "tk_szary", 14, (0, 0, 1))
        else:
            for i in range(8):
                f.box(-.25 + i * .022, -.238 + i * .022, y + .05, y + .11, .0, .003, "@tk_szary", "d")
    g.rbox(-.303, .303, .842, .888, -.272, .264, "stal", .006)
    for x in (-.24, .24):
        for z in (-.21, .21):
            g.turn(x, 0, z, [(.022, 0), (.022, .012), (.010, .014), (.010, .03)], "czarny", 12)
    b = g.front(-.27, 0, True)
    for y in (0, .86):
        F.rb(b, -.25, .25, y + .10, y + .62, 0, .006, "@stal", .004)
        for u, v in ((-.23, .13), (.23, .13), (-.23, .59), (.23, .59)):
            g.turn(*b.P(u, y + v, .006), [(.009, 0), (.006, .004), (0, .004)], "zeliwo", 10, (0, 0, -1))
    g.tube([b.P(.20, .70, 0), b.P(.20, .70, .04), b.P(.20, .16, .04), b.P(.04, .12, .04), b.P(.04, .34, 0)], .014, "tk_szary", 10, .06)
    g.turn(*b.P(-.12, 1.28, .006), [(.055, 0), (.055, .03), (.048, .034), (.048, .006)], "chrom", 22, (0, 0, -1))
    g.cord(b, -.20, .28)
    g.pad(-.20, .06, 1.705, 1.735, -.10, .16, "tk_biel", .012); g.pad(-.195, .055, 1.733, 1.763, -.095, .155, "tk_roz", .012); g.pad(-.20, .05, 1.761, 1.790, -.10, .15, "tk_biel", .012)
    g.turn(.18, 1.705, .02, [(0, 0), (.048, 0), (.050, .01), (.050, .14), (.030, .165), (.030, .19), (.022, .20), (0, .20)], "bl_niebieska", 20)


@item
def stolik_skladany(g):
    """Składany stolik na krzyżakach z kawą i laptopowym śladem po kubku."""
    g.pad(-.45, .45, .715, .745, -.29, .29, "drewno_jasne", .012)
    g.rbox(-.42, .42, .690, .717, -.24, -.21, "stal", .004); g.rbox(-.42, .42, .690, .717, .21, .24, "stal", .004)
    for x in (-1, 1):
        for d, e in ((1, 0), (-1, .030)):
            X = x * (.36 - e)
            g.tube([(X, .695, -.23 * d), (X, .03, .25 * d)], .010, "bl_mieta", 12)
            g.turn(X, 0, .255 * d, [(0, 0), (.018, 0), (.020, .012), (.016, .045), (0, .046)], "guma", 14)
        g.turn(x * .375, .362, 0, [(.018, 0), (.018, .012), (.010, .016), (0, .016)], "zloto", 14, (x, 0, 0))
    for z in (-.21, .21):
        g.tube([(-.36, .12, z), (.36, .12, z)], .007, "bl_mieta", 10)
    for x in (-.446, .446):
        F.rb(Facade(g, V(x, .73, 0), V(1 if x > 0 else -1, 0, 0), 1, 0, 1, "@stal"), -.05, .05, -.012, .006, -.002, .008, "@zloto", .003)
    g.turn(-.24, .745, .05, [(0, 0), (.030, 0), (.034, .006), (.038, .085), (.033, .085), (.031, .072), (0, .070)], "bl_czerwona", 20)
    g.curve([(-.277, .815, .05), (-.312, .815, .05), (-.308, .772, .05), (-.276, .768, .05)], .0045, "bl_czerwona", 8)
    g.turn(-.24, .8155, .05, [(.031, 0), (0, .001)], "drewno_ciemne", 18)
    ring = [(.12 + .036 * math.cos(math.tau * i / 26), .7455, -.13 + .036 * math.sin(math.tau * i / 26)) for i in range(24)]
    g.tube(ring, .0012, "drewno_ciemne", 6)
    g.rbox(.08, .30, .745, .749, .02, .20, "papier", .001)
    g.rbox(.085, .295, .749, .765, .025, .195, "bl_niebieska", .004); g.rbox(.09, .30, .765, .780, .03, .19, "tk_musztarda", .004)
    g.tube([(.10, .787, .17), (.25, .787, .06)], .0035, "czarny", 8)


@item
def krzeslo_skladane(g):
    """Składane krzesło ze sklejki i rurki, z naklejką po poprzednim lokatorze."""
    m, w = "bl_czarna", "drewno_jasne"
    for x in (-1, 1):
        g.tube([(x * .195, .02, .235), (x * .195, .46, -.045), (x * .19, .82, -.225)], .0095, m, 12, .05)
        g.tube([(x * .170, .02, -.235), (x * .170, .435, .175)], .0095, m, 12)
        g.turn(x * .207, .335, .035, [(.016, 0), (.014, .006), (0, .008)], "chrom", 14, (x, 0, 0))
        for z, q in ((.240, .195), (-.240, .170)):
            g.turn(x * q, 0, z, [(0, 0), (.018, 0), (.019, .012), (.014, .040), (0, .041)], "guma", 14)
    for y, z in ((.14, .155),):
        g.tube([(-.195, y, z), (.195, y, z)], .007, m, 10)
    g.tube([(-.170, .14, -.118), (.170, .14, -.118)], .007, m, 10)
    g.soft_hexa([[[V(x * (.180 - .012 * (z < 0)), .447 + k * .020 + (.008 if z > 0 else 0), z) for z in (-.16, .20)] for k in (0, 1)] for x in (-1, 1)], "@" + w, b=.009)
    for y0, y1 in ((.60, .67), (.71, .79)):
        z = lambda y: -.045 - (y - .46) * .5
        g.loft([((x, (y0 + y1) / 2, z((y0 + y1) / 2) - .020 * (1 - (x / .19) ** 2) + .012), (0, (y1 - y0) / 2, -(y1 - y0) / 4), (0, .004, .010)) for x in (-.19, -.12, -.05, .05, .12, .19)], w, 16)
        for x in (-.185, .185):
            g.turn(x, (y0 + y1) / 2, z((y0 + y1) / 2) + .022, [(.008, 0), (.006, .004), (0, .005)], "zloto", 10, (0, 0, 1))
    f = Facade(g, V(.06, .478, .06), V(0, 1, 0), 1, 0, 1, "@bl_roz")
    g.heart(f, 0, 0, .030, "bl_roz", .003)


@item
def rower_skladany(g):
    """Składak na małych kołach: jedyny pojazd, który mieszka razem z tobą."""
    s, R = "zolty", .20
    a, b, ax = V(0, R, .46), V(0, R, -.40), V(1, 0, 0)
    for c in (a, b):
        g.turn(-.024, c[1], c[2], [(R - .034, 0), (R - .010, .002), (R, .014), (R, .034), (R - .010, .046), (R - .034, .048), (R - .034, 0)], "guma", 32, (1, 0, 0))
        g.turn(-.015, c[1], c[2], [(R - .046, 0), (R - .030, 0), (R - .030, .030), (R - .046, .030), (R - .046, 0)], "chrom", 32, (1, 0, 0))
        g.turn(-.045, c[1], c[2], [(0, 0), (.016, 0), (.022, .02), (.022, .07), (.016, .09), (0, .09)], "chrom", 14, (1, 0, 0))
        for i in range(12):
            t = math.tau * i / 12
            g.beam(c + ax * (.016 if i % 2 else -.016), c + V(0, math.cos(t), math.sin(t)) * (R - .036), .003, "@chrom")
    g.snake([(0, .33, .34), (0, .31, .14), (0, .29, -.06), (0, .27, -.20)], [.026, .030, .030, .024], s, 16, 5)
    g.turn(0, .272, .105, [(.036, 0), (.040, .004), (.040, .030), (.036, .034)], "chrom", 20, tuple(F.unit(V(0, .1, 1))))         # zawias
    g.pad(-.062, -.030, .29, .325, .09, .15, "chrom", .008)
    for x in (-.055, .055):
        g.tube([(x * .4, .27, -.18), (x, b[1], b[2])], .011, s, 10); g.tube([(x * .3, .52, -.235), (x, b[1], b[2])], .009, s, 10)
        g.tube([(x * .4, .40, .365), (x, .36, .39), (x, a[1], a[2])], .012, s, 10, .03)
    g.tube([(0, .24, -.155), (0, .58, -.245)], .021, s, 14); g.tube([(0, .56, -.24), (0, .86, -.32)], .013, "chrom", 12)
    g.pad(-.020, .034, .555, .585, -.275, -.215, "czarny", .008)
    g.pad(-.075, .075, .855, .915, -.445, -.300, "sk_braz", .028, .008); g.pad(-.032, .032, .860, .908, -.320, -.170, "sk_braz", .024)
    g.tube([(0, .30, .395), (0, .50, .345)], .021, s, 14); g.tube([(0, .48, .350), (0, .94, .235)], .014, "chrom", 12)
    g.tube([(-.25, .955, .165), (-.10, .95, .225), (.10, .95, .225), (.25, .955, .165)], .010, "chrom", 12, .05)
    for x in (-1, 1):
        g.tube([(x * .17, .954, .198), (x * .262, .956, .160)], .016, "sk_braz", 12)
        g.tube([(x * .15, .935, .235), (x * .235, .925, .215)], .005, "chrom", 8)
        o, q = V(x * .04, .25, -.12), V(x * .065, .25 - .11 * x, -.12 + .09 * x)
        g.tube([o, q], .009, "chrom", 10); g.pad(q[0] + (.0 if x > 0 else -.085), q[0] + (.085 if x > 0 else 0), q[1] - .013, q[1] + .013, q[2] - .032, q[2] + .032, "guma", .008)
    g.turn(.040, .25, -.12, [(0, 0), (.070, 0), (.074, .003), (.070, .007), (0, .007)], "chrom", 28, (1, 0, 0))
    F.rb(Facade(g, V(.050, .245, -.24), V(1, 0, 0), 1, 0, 1, "@stal"), -.15, .15, .0, .055, -.004, .008, "@" + s, .008)
    g.turn(0, .60, .345, [(0, 0), (.022, .004), (.038, .034), (.038, .048), (0, .052)], "chrom", 18, (0, 0, 1))
    g.curve([(.12, .945, .235), (.10, .80, .33), (.03, .55, .38), (.03, .38, .40)], .0035, "czarny", 8)
    for c, a0, a1 in ((a, -70, 75), (b, -80, 95)):                                 # błotniki
        pts = [c + V(0, math.cos(math.radians(a0 + (a1 - a0) * i / 14)), -math.sin(math.radians(a0 + (a1 - a0) * i / 14))) * (R + .024) for i in range(15)]
        for p, q in zip(pts, pts[1:]):
            u = F.unit((p + q) / 2 - c)
            g.poly([p - ax * .034, p + ax * .034, q + ax * .034, q - ax * .034], "@" + s, u); g.poly([p - ax * .034, p + ax * .034, q + ax * .034, q - ax * .034], "@" + s, -u)
    g.turn(0, .43, -.655 + .02, [(.020, 0), (.020, .008), (.012, .014), (0, .016)], "bl_czerwona", 14, (0, 0, -1))
    for x in (-.05, .05):
        g.tube([(x * .5, .50, -.235), (x, .465, -.36), (x, .465, -.62)], .006, "chrom", 8, .03); g.tube([(x, .465, -.56), (x, b[1], b[2])], .005, "chrom", 8)
    for i in range(4):
        g.tube([(-.05, .467, -.40 - i * .07), (.05, .467, -.40 - i * .07)], .0045, "chrom", 6)
    g.tube([(.0, .235, -.13), (-.09, .012, -.05)], .008, "chrom", 10)


@item
def monstera(g):
    """Monstera większa niż salon, w plecionej osłonce."""
    g.turn(0, 0, 0, [(0, 0), (.150, 0), (.172, .02), (.196, .16), (.200, .28), (.190, .32), (.176, .32), (.176, .29), (0, .29)], "rattan", 30, soft=False)
    for j in range(8):                         # splot
        y = .022 + j * .037
        r = .172 + .030 * min(1, y / .20)
        n = 26
        for i in range(n):
            t = math.tau * (i + .5 * (j % 2)) / n
            g.ball(math.cos(t) * r, y, math.sin(t) * r, .021, .013, .021, "rattan", 8, 5)
    g.turn(0, .29, 0, [(.176, 0), (.10, .012), (0, .015)], "drewno_ciemne", 24)
    r = random.Random(12)
    def leaf(c, d, L, tilt):
        """Liść w kształcie serca z wycięciami po bokach."""
        d = F.unit(V(math.cos(d), 0, math.sin(d))); up = F.unit(V(0, 1, 0) * math.cos(tilt) + d * math.sin(tilt)); fw = F.unit(np.cross(np.cross(up, d), up)); sd = np.cross(up, fw)
        W = lambda t: L * .52 * math.sin(math.pi * min(1, (t + .16) / 1.16) ** .72) ** .8
        c = V(*c)
        def P(t, u):
            return c + fw * (t - .12) * L + sd * u - up * (.10 * L * (t - .3) ** 2 * 3 + .35 * u * u / L) + up * .03 * L
        n = 7
        for e in (-1, 1):
            for i in range(n):
                t0, t1 = i / n, (i + 1) / n
                g1 = t1 - (.028 if 1 <= i < n - 1 else 0)            # przerwa między płatami
                q = [P(t0, 0), P(t0, e * W(t0) * .35), P(min(t0 + .05, 1), e * W(t0 + .04)), P(min(g1 + .04, 1), e * W(min(g1 + .02, 1)) * .97), P(g1 if i < n - 1 else 1, e * W(g1) * .35), P(t1, 0)]
                for h in (1, -1):
                    g.poly([p + up * .0022 * h for p in q], "@tk_zielen", up * h)
        g.tube([P(0, 0) + up * .003, P(.5, 0) + up * .004, P(.97, 0) + up * .002], .0035, "bl_mieta", 6)
    for i in range(11):
        t = i * 2.4 + r.uniform(-.2, .2)
        k = i / 10
        R_, h = .10 + .24 * (1 - k * .75) + r.uniform(0, .03), .50 + .68 * k + r.uniform(-.03, .03)
        tip = (math.cos(t) * R_, h, math.sin(t) * R_)
        g.curve([(math.cos(t) * .03, .29, math.sin(t) * .03), (math.cos(t) * .05, .29 + (h - .29) * .6, math.sin(t) * .05), tip], .0075, "tk_zielen", 10)
        leaf(tip, t, r.uniform(.25, .33) * (1.05 - .25 * k), .55 + .5 * (1 - k))
    g.tube([(0, .28, 0), (0, 1.02, 0)], .016, "drewno_ciemne", 12)


@item
def automat(g):
    """Automat z przekąskami: szyba, sprężyny, klawiatura i batonik, który się zawiesił."""
    s = "bl_czerwona"
    g.pad(-.45, -.40, .10, 1.86, -.38, .36, s, .02); g.pad(.17, .45, .10, 1.86, -.38, .36, s, .03)
    g.pad(-.45, .45, .10, .52, -.38, .36, s, .03); g.pad(-.45, .45, 1.66, 1.88, -.38, .36, s, .04)
    g.rbox(-.42, .20, .48, 1.70, -.37, -.32, "bl_biala", .004); g.rbox(-.402, -.395, .5, 1.68, -.33, .33, "bl_biala", .002); g.rbox(.165, .172, .5, 1.68, -.33, .33, "bl_biala", .002)
    for x in (-.38, .38):
        for z in (-.30, .29):
            g.turn(x, 0, z, [(0, 0), (.032, 0), (.032, .02), (.014, .025), (.014, .11)], "czarny", 14)
    f = g.front(.36)
    cols = ["bl_niebieska", "zolty", "bl_mieta", "pomarancz", "bl_roz", "tk_zielen", "papier", "bl_czerwona"]
    for r in range(5):
        y = .555 + r * .222
        g.rbox(-.395, .165, y - .012, y, -.32, .27, "stal", .003)
        F.rb(g.front(.27), -.395, .165, y - .030, y + .004, 0, .008, "@bl_biala", .003)
        for i in range(5):
            x = -.340 + i * .112
            c = cols[(r * 3 + i * 5) % 8]
            F.rb(g.front(.278), x - .022, x + .022, y - .024, y - .004, 0, .003, "@zolty" if (r + i) % 3 else "@papier", .001)
            for d in range(2):                                         # dwie sztuki w głąb
                z = .20 - d * .15
                if r == 0:                                             # puszki na dole
                    g.turn(x, y, z, [(0, 0), (.028, 0), (.034, .010), (.034, .100), (.026, .115), (.026, .120), (0, .120)], c, 16)
                    if not d:
                        g.turn(x, y + .035, z, [(.0346, 0), (.0346, .035)], "papier", 16)
                elif r in (2, 4):                                      # chipsy
                    g.loft([((x, y + .003 + k * .15, z), (.042 * a, 0, 0), (0, 0, .024 * b)) for k, a, b in ((0, 1, .10), (.12, 1.04, .5), (.5, 1, 1), (.88, 1.04, .5), (1, 1, .10))], c, 14)
                    if not d:
                        g.turn(x, y + .078, z + .0215, [(.022, 0), (.018, .004), (0, .005)], "papier", 14, (0, 0, 1))
                else:                                                  # batony i ciastka
                    g.pad(x - .036, x + .036, y + .002, y + (.085 if r == 1 else .115), z - .018, z + .018, c, .010)
                    if not d:
                        F.rb(g.front(z + .018), x - .030, x + .030, y + .030, y + .055, -.001, .002, "@papier", .001)
            sp = [(x + .034 * math.cos(t), y + .034 + .030 * math.sin(t), .10 + .150 * t / (math.tau * 3)) for t in (math.tau * k / 8 for k in range(25))]
            g.tube(sp, .0026, "chrom", 5, 1e-5)
    g.loft([((-.34 + .112 * 3 + .012, .70 + k * .11, .300), (.030 * a, .010, 0), (0, 0, .012)) for k, a in ((0, .9), (.5, 1), (1, .9))], "zolty", 12)   # zawieszony batonik
    g.poly([V(-.40, .505, .352), V(.17, .505, .352), V(.17, 1.665, .352), V(-.40, 1.665, .352)], "@szyba", V(0, 0, 1))
    g.glare(f, -.40, .17, .505, 1.665, -.004)
    for a, b, c, d in ((-.415, -.388, .49, 1.68), (.158, .185, .49, 1.68), (-.415, .185, .485, .512), (-.415, .185, 1.658, 1.685)):
        F.rb(f, a, b, c, d, -.012, .010, "@chrom", .005)
    F.rb(f, -.395, .165, 1.636, 1.655, -.05, -.02, "@swiatlo", .004)
    # panel: ekran, klawisze, wrzut monet, czytnik kart, zwrot
    F.rb(f, .20, .415, .92, 1.62, 0, .012, "@bl_czarna", .010); F.rb(f, .225, .39, 1.47, 1.575, .010, .018, "@ekran", .004)
    F.rb(f, .24, .33, 1.50, 1.535, .018, .020, "@swiatlo", .001)
    for i in range(4):
        for j in range(3):
            F.rb(f, .232 + j * .054, .276 + j * .054, 1.215 + i * .054, 1.257 + i * .054, .010, .022, "@bl_biala" if i else ("@bl_czerwona", "@bl_biala", "@tk_zielen")[j], .006)
    F.rb(f, .235, .38, 1.10, 1.17, .010, .030, "@tk_szary", .008); f.box(.255, .36, 1.128, 1.136, .029, .032, "@czarny", "d")
    F.rb(f, .235, .30, .985, 1.065, .010, .020, "@chrom", .005); f.box(.262, .268, 1.00, 1.05, .019, .022, "@czarny", "d"); g.knob(f, .35, 1.025, .012, "chrom", .012)
    F.rb(f, .235, .38, .62, .74, 0, .014, "@chrom", .008); F.rb(f, .25, .365, .632, .712, .010, .017, "@czarny", .004)
    F.rb(f, -.37, .14, .22, .42, 0, .014, "@chrom", .010); F.rb(f, -.35, .12, .24, .40, .008, .018, "@czarny", .006); F.rb(f, -.28, .05, .352, .388, .016, .030, "@tk_szary", .006)
    F.rb(f, -.40, .40, 1.715, 1.845, 0, .012, "@zolty", .012)
    for i, h in enumerate((.05, .075, .055, .08, .05)):                # szyld: chrupki rozsypane po żółtym pasku
        g.turn(*f.P(-.28 + i * .14, 1.78 + (.012 if i % 2 else -.012), .012), [(h * .42, 0), (h * .38, .008), (0, .012)], ("bl_czerwona", "papier", "pomarancz")[i % 3], 18, (0, 0, 1))
    for x in (-1, 1):                                                   # pasy z boku
        k = Facade(g, V(x * .45, 0, 0), V(x, 0, 0), 1, 0, 2, "@" + s)
        F.rb(k, -.30, .28, 1.30, 1.42, -.004, .004, "@zolty", .003); F.rb(k, -.30, .28, 1.22, 1.27, -.004, .004, "@papier", .003)
    b = g.front(-.38, 0, True)
    F.rb(b, -.36, .36, .16, .60, 0, .010, "@stal", .006); g.vents(b, -.30, .30, .22, .52, 9, .010)
    F.rb(b, .10, .34, 1.32, 1.50, 0, .003, "@papier", .001)
    for i in range(4):
        b.box(.13, .30 - .03 * (i % 2), 1.46 - i * .033, 1.465 - i * .033, .003, .004, "@tk_szary", "d")
    g.cord(b, -.36, .72)


@item
def biurko_regulowane(g):
    """Biurko z silnikiem: monitor na ramieniu, klawiatura, organizer i kabel, który nikt nie ukrył."""
    g.pad(-.75, .75, .725, .758, -.36, .36, "drewno_jasne", .012)
    g.rbox(-.62, .62, .690, .727, -.05, .05, "bl_czarna", .005)
    for x in (-1, 1):
        g.pad(x * .52 - .045, x * .52 + .045, .02, .40, -.035, .035, "bl_czarna", .010); g.pad(x * .52 - .034, x * .52 + .034, .38, .70, -.026, .026, "chrom", .008)
        g.pad(x * .52 - .042, x * .52 + .042, 0, .035, -.33, .33, "bl_czarna", .014); g.rbox(x * .52 - .05, x * .52 + .05, .672, .695, -.28, .28, "bl_czarna", .005)
        for z in (-.31, .31):
            g.turn(x * .52, 0, z, [(0, 0), (.026, 0), (.028, .006), (.020, .010)], "guma", 14)
    f = g.front(.36)
    F.rb(f, .50, .66, .690, .722, -.05, .004, "@bl_czarna", .006)
    for i in range(3):
        F.rb(f, .515 + i * .036, .541 + i * .036, .699, .714, .002, .007, "@bl_biala" if i < 2 else "@bl_czerwona", .003)
    F.rb(f, .625, .650, .699, .714, .002, .006, "@swiatlo", .002)
    # monitor na ramieniu
    g.turn(0, .757, -.27, [(0, 0), (.055, 0), (.055, .012), (.022, .018), (.018, .02), (.018, .20), (0, .205)], "bl_czarna", 22)
    g.tube([(0, .93, -.27), (.10, .96, -.20), (0, 1.01, -.135)], .014, "bl_czarna", 12, .02)
    g.pad(-.40, .40, .83, 1.28, -.13, -.095, "bl_czarna", .012)
    m = g.front(-.0945)
    F.rb(m, -.385, .385, .850, 1.265, -.002, .001, "@ekran", .002)
    for i, (w, c) in enumerate(((.30, "bl_mieta"), (.22, "bl_roz"), (.36, "zolty"), (.16, "bl_mieta"), (.27, "bl_niebieska"), (.20, "bl_roz"))):   # linijki "kodu"
        m.box(-.35 + .03 * (i % 3), -.35 + .03 * (i % 3) + w, 1.205 - i * .050, 1.220 - i * .050, .001, .002, "@" + c, "d")
    m.box(.12, .35, .90, 1.02, .001, .002, "@bl_biala", "d"); m.box(.12, .35, 1.005, 1.02, .002, .003, "@bl_czerwona", "d")
    g.glare(m, -.385, .385, .85, 1.265, .004)
    for i, c in enumerate(("zolty", "bl_roz")):
        F.rb(m, .27 + i * .055, .32 + i * .055, .800 + i * .008, .848, .001, .003, "@" + c, .001)
    # klawiatura, mysz, podkładka
    g.pad(-.34, .38, .757, .762, .05, .33, "tk_szary", .002)
    g.pad(-.29, .13, .761, .778, .12, .26, "bl_biala", .006)
    for r_ in range(4):
        for i in range(12):
            x, z = -.277 + i * .0335, .134 + r_ * .031
            if r_ == 3 and 3 <= i <= 7:
                if i == 3:
                    g.rbox(x, x + .162, .776, .784, z, z + .024, "bl_biala", .002)
                continue
            g.rbox(x, x + .027, .776, .784, z, z + .024, "bl_mieta" if (r_ + i) % 9 == 0 else "bl_roz" if (r_ * 2 + i) % 13 == 5 else "tk_krem", .002)
    g.ball(.24, .768, .19, .030, .020, .048, "bl_biala", 18, 10); g.turn(.24, .784, .165, [(.006, 0), (.006, .006), (0, .007)], "czarny", 10)
    # kubek, kaktusik i karteczki
    g.turn(-.60, .757, .10, [(0, 0), (.034, 0), (.040, .01), (.042, .095), (.036, .095), (.034, .08), (0, .078)], "bl_niebieska", 22)
    g.curve([(-.640, .835, .10), (-.678, .83, .10), (-.674, .785, .10), (-.640, .78, .10)], .005, "bl_niebieska", 8)
    g.turn(.60, .757, -.18, [(0, 0), (.040, 0), (.052, .07), (.046, .07), (.044, .060), (0, .060)], "pomarancz", 20)
    g.turn(.60, .812, -.18, [(0, 0), (.030, .0), (.036, .03), (.034, .075), (.018, .10), (0, .105)], "tk_zielen", 16); g.ball(.60, .922, -.18, .014, .010, .014, "bl_roz", 10, 6)
    g.pad(.52, .60, .757, .775, .08, .16, "zolty", .003); g.pad(.525, .605, .773, .786, .085, .165, "bl_roz", .003)
    g.curve([(-.10, .70, -.10), (-.14, .45, -.14), (-.05, .30, -.10), (.08, .42, -.12), (.10, .70, -.06)], .005, "czarny", 8)
    g.rbox(-.35, .35, .60, .64, -.16, -.06, "bl_czarna", .006)


@item
def pilkarzyki(g):
    """Stół do piłkarzyków: osiem drążków, dwie drużyny, liczydła i murawa."""
    w = "drewno_ciemne"
    X, Z = .68, .37
    for x in (-1, 1):
        for z in (-1, 1):
            a, b = sorted((x * (X - .11), x * (X - .01)))
            c, d = sorted((z * (Z - .11), z * (Z - .01)))
            g.pad(a, b, .035, .62, c, d, w, .014); g.turn((a + b) / 2, 0, (c + d) / 2, [(0, 0), (.036, 0), (.038, .01), (.028, .036), (0, .037)], "guma", 16)
    g.pad(-X, X, .60, .885, -Z, -Z + .045, w, .014); g.pad(-X, X, .60, .885, Z - .045, Z, w, .014)
    g.pad(-X, -X + .045, .60, .885, -Z + .01, Z - .01, w, .014); g.pad(X - .045, X, .60, .885, -Z + .01, Z - .01, w, .014)
    g.rbox(-X + .02, X - .02, .60, .745, -Z + .02, Z - .02, "tk_zielen", .002)
    g.pad(-X - .006, X + .006, .876, .900, -Z - .006, -Z + .055, "drewno_jasne", .008); g.pad(-X - .006, X + .006, .876, .900, Z - .055, Z + .006, "drewno_jasne", .008)
    for x in (-1, 1):
        a, b = sorted((x * (X + .006), x * (X - .055)))
        g.pad(a, b, .876, .900, -Z + .05, Z - .05, "drewno_jasne", .008)
    L = lambda a, b, c, d: g.box(a, b, .744, .7462, c, d, "@papier", "d")
    L(-.003, .003, -.32, .32); L(-.62, .62, -.322, -.316); L(-.62, .62, .316, .322)
    g.tube([(.10 * math.cos(math.tau * i / 28), .7455, .10 * math.sin(math.tau * i / 28)) for i in range(29)], .003, "papier", 5)
    for x in (-1, 1):
        for a, b, c, d in ((.62, .614, -.32, .32), (.46, .466, -.16, .16)):
            L(*sorted((x * a, x * b)), c, d)
        L(*sorted((x * .46, x * .62)), -.163, -.157); L(*sorted((x * .46, x * .62)), .157, .163)
        k = Facade(g, V(x * (X - .045), 0, 0), V(-x, 0, 0), 1, 0, 1, "@czarny")      # bramka
        F.rb(k, -.09, .09, .750, .835, 0, .003, "@czarny", .001)
        for a, b, c, d in ((-.10, -.088, .748, .845), (.088, .10, .748, .845), (-.10, .10, .834, .846)):
            F.rb(k, a, b, c, d, 0, .008, "@papier", .002)
        g.tube([(x * (X - .05), .925, -.20), (x * (X - .05), .925, .20)], .005, "chrom", 8)     # liczydło
        for z in (-.20, .20):
            g.tube([(x * (X - .05), .89, z), (x * (X - .05), .925, z)], .006, "chrom", 8)
        for i in range(8):
            g.turn(x * (X - .05), .925, -.185 + i * .024 + (.16 if i > 4 else 0), [(.006, 0), (.017, 0), (.017, .019), (.006, .019)], "bl_czerwona" if x < 0 else "bl_niebieska", 14, (0, 0, 1))
    y = .835
    for i, (n, t) in enumerate(((1, 0), (2, 0), (3, 1), (4, 0), (4, 1), (3, 0), (2, 1), (1, 1))):
        x = -.56 + i * .16
        c = ("bl_czerwona", "bl_niebieska")[t]
        e = 1 if t else -1                                              # uchwyty po stronie drużyny
        sh = e * .05 * ((i * 7) % 3 - 1)
        g.tube([(x, y, -.43 + sh), (x, y, .43 + sh)], .0075, "chrom", 12)
        g.snake([(x, y, e * (.43) + sh), (x, y, e * .47 + sh), (x, y, e * .52 + sh)], [.014, .019, .017], "czarny", 14, 3)
        g.turn(x, y, -e * .43 + sh - (.0 if e > 0 else 0), [(.012, -.01), (.012, .012), (0, .012)], "guma", 12, (0, 0, -e))
        for q in (-1, 1):
            g.turn(x, y, q * Z, [(.018, 0), (.016, .007), (.008, .008)], "chrom", 14, (0, 0, q))
        for j in range(n):
            z = (j - (n - 1) / 2) * (.60 / n) + sh * .8
            a = math.radians(((i * 37 + j * 0) % 50) - 25)             # wychylenie drążka
            U, W_ = V(math.sin(a), -math.cos(a), 0), V(math.cos(a), math.sin(a), 0)
            p = V(x, y, z)
            g.loft([(p - U * .030, W_ * .010, (0, 0, .018)), (p - U * .012, W_ * .015, (0, 0, .023)), (p + U * .020, W_ * .013, (0, 0, .019)), (p + U * .034, W_ * .012, (0, 0, .017))], c, 14)
            g.loft([(p + U * .032, W_ * .013, (0, 0, .018)), (p + U * .050, W_ * .012, (0, 0, .017))], "papier", 12)
            g.loft([(p + U * .048, W_ * .009, (0, 0, .013)), (p + U * .068, W_ * .009, (0, 0, .013)), (p + U * .078, W_ * .020, (0, 0, .014)), (p + U * .084, W_ * .019, (0, 0, .013))], "czarny", 12)
            h = p - U * .045
            g.ball(*h, .015, .016, .015, "drewno_jasne", 14, 8); g.ball(*(h - U * .006), .0155, .012, .0155, "drewno_ciemne", 12, 6)
    g.ball(.06, .760, .05, .014, .014, .014, "papier", 14, 8)
    f = g.front(Z)
    F.rb(f, -.10, .10, .655, .745, 0, .006, "@chrom", .005); F.rb(f, -.07, .07, .670, .728, .004, .008, "@czarny", .003)
    for x in (-.42, .42):
        F.rb(f, x - .16, x + .16, .665, .735, -.002, .004, "@bl_czerwona" if x < 0 else "@bl_niebieska", .004)
        F.rb(f, x - .16, x + .16, .694, .706, .003, .0055, "@papier", .001)


@item
def pufa(g):
    """Worek do siedzenia z odciskiem prezesa."""
    s = "tk_pomarancz"
    n, R = 40, []
    pr = [(.02, .30), (0, .40), (.05, .465), (.13, .485), (.24, .455), (.35, .385), (.46, .30), (.56, .215), (.65, .145), (.71, .095), (.745, .065)]
    for y, r in pr:
        k = max(0, min(1, (y - .12) / .5))
        R.append(((0, y, -.17 * k * k), (r, 0, 0), (0, 0, r * (1.0 - .10 * k))))
    g.loft(R, s, n, True)
    def at(t, i):
        c, u, v = [V(*q) for q in R[i]]
        return c + u * math.cos(t) * 1.006 + v * math.sin(t) * 1.006
    for k in range(6):                                                  # szwy z lamówką
        t = math.tau * k / 6 + .26
        g.tube([at(t, i) for i in range(1, len(R))], .006, "tk_krem", 6, .02)
    top = V(*R[-1][0])
    g.turn(*top, [(.066, -.004), (.058, .010), (.03, .020), (0, .024)], "tk_krem", 20)
    g.curve([top + V(-.03, .015, 0), top + V(-.035, .07, 0), top + V(.035, .07, 0), top + V(.03, .015, 0)], .008, "tk_krem", 10)
    q = lambda t, i: at(t, i) + V(math.cos(t), .2, math.sin(t)) * .001
    for t0, t1, i in ((1.10, 2.05, 6), (.95, 1.75, 4), (1.55, 2.35, 3), (3.6, 4.3, 5), (5.2, 5.9, 4)):      # miękkie fałdy
        g.snake([q(t0 + (t1 - t0) * k, i) - V(0, .025 * math.sin(math.pi * k), 0) for k in (0, .25, .5, .75, 1)], [.004, .016, .020, .016, .004], s, 12, 4)
    F.rb(Facade(g, V(.395, .20, .285), F.unit(V(.80, .05, .60)), 1, 0, 1, "@papier"), -.045, .045, -.03, .03, -.004, .004, "@tk_krem", .003)


@item
def serwer(g):
    """Szafa serwerowa: diody, kable i wentylator biurowy przywiązany opaskami."""
    s = "bl_czarna"
    W_, D = .30, .36
    for x in (-1, 1):
        for z in (-1, 1):
            a, b = sorted((x * W_, x * (W_ - .045))); c, d = sorted((z * D, z * (D - .045)))
            g.rbox(a, b, .07, 1.72, c, d, s, .006)
            g.turn(x * (W_ - .05), 0, z * (D - .05), [(0, 0), (.030, 0), (.034, .012), (.034, .040), (.012, .046), (.012, .08)], "guma", 14)
    g.rbox(-W_, W_, .065, .11, -D, D, s, .008); g.rbox(-W_, W_, 1.69, 1.74, -D, D, s, .008)
    for x in (-1, 1):
        k = Facade(g, V(x * (W_ - .012), 0, 0), V(x, 0, 0), 1, 0, 2, "@" + s)
        F.rb(k, -D + .03, D - .03, .11, 1.69, 0, .006, "@tk_szary", .004)
        for q in range(2):
            for i in range(7):
                k.box(-.22, .22, .30 + q * .85 + i * .035, .312 + q * .85 + i * .035, .006, .008, "@czarny", "d")
    f = g.front(D - .035)
    y = .13
    kinds = "usssnpsdssunp"
    r = random.Random(5)
    for i, k in enumerate(kinds):
        h = {"u": .22, "s": .095, "n": .075, "p": .06, "d": .16}[k]
        c = {"u": "@czarny", "s": "@tk_szary" if i % 2 else "@bl_biala", "n": "@bl_niebieska", "p": "@bl_biala", "d": "@czarny"}[k]
        if y + h > 1.68:
            break
        F.rb(f, -.250, .250, y, y + h - .006, -.45, .010, c, .004)
        for u in (-.236, .236):
            g.turn(*f.P(u, y + h / 2, .010), [(.007, 0), (.005, .003), (0, .003)], "chrom", 8, (0, 0, 1))
        if k == "s":
            for j in range(6):
                F.rb(f, -.215 + j * .058, -.163 + j * .058, y + .014, y + h - .020, .008, .015, "@czarny", .003)
                f.box(-.205 + j * .058, -.198 + j * .058, y + .022, y + .028, .015, .017, "@swiatlo" if r.random() < .7 else "@neon", "d")
            for j in range(2):
                f.box(.155 + j * .025, .165 + j * .025, y + .04, y + .05, .010, .013, "@swiatlo" if j else "@bl_mieta", "d")
            g.pull(f, .19, y + .018, .008, .05, "chrom")
        elif k == "n":                                                  # przełącznik z kablami
            for j in range(10):
                f.box(-.21 + j * .036, -.185 + j * .036, y + .018, y + .045, .010, .013, "@czarny", "d")
                f.box(-.205 + j * .036, -.198 + j * .036, y + .050, y + .055, .010, .012, "@swiatlo", "d")
                if j % 5 != 3:
                    a = V(*f.P(-.198 + j * .036, y + .030, .012)); e = V(-.262 if j < 5 else .262, y - .10 - .012 * j, a[2] + .012)
                    g.curve([a, a + V(0, -.004, .030), (a + e) / 2 + V(0, -.05, .035), e], .0038, ("bl_czerwona", "zolty", "bl_mieta", "bl_roz")[j % 4], 7, 4)
        elif k == "p":
            for j in range(12):
                g.turn(*f.P(-.20 + j * .036, y + .026, .010), [(.009, 0), (.009, .002), (.005, .002), (.005, 0)], "zloto", 10, (0, 0, 1))
        elif k == "d":
            for j in range(4):
                for q in range(2):
                    F.rb(f, -.21 + j * .108, -.112 + j * .108, y + .012 + q * .070, y + .072 + q * .070, .008, .016, "@stal", .004); f.box(-.20 + j * .108, -.192 + j * .108, y + .02 + q * .07, y + .028 + q * .07, .016, .018, "@swiatlo" if (j + q) % 3 else "@neon", "d")
        else:                                                           # zasilacz z wyświetlaczem
            F.rb(f, -.06, .06, y + .10, y + .17, .010, .014, "@ekran", .003); f.box(-.045, .02, y + .125, y + .142, .014, .016, "@swiatlo", "d")
            for q in range(8):
                f.box(-.21, -.09, y + .03 + q * .018, y + .038 + q * .018, .010, .012, "@tk_szary", "d"); f.box(.09, .21, y + .03 + q * .018, y + .038 + q * .018, .010, .012, "@tk_szary", "d")
        y += h
    # mały wentylator na górze
    g.turn(.08, 1.74, .10, [(0, 0), (.085, 0), (.088, .010), (.050, .024), (.012, .03), (.012, .10), (0, .10)], "bl_biala", 24)
    c = V(.08, 1.915, .12)
    for q in (.02, -.015):
        g.tube([c + V(.105 * math.cos(math.tau * i / 26), .105 * math.sin(math.tau * i / 26), q) for i in range(27)], .0045, "chrom", 7)
    for i in range(14):
        t = math.tau * i / 14
        g.tube([c + V(.015 * math.cos(t), .015 * math.sin(t), .034), c + V(.105 * math.cos(t), .105 * math.sin(t), .02)], .0022, "chrom", 5)
    g.turn(*(c + V(0, 0, -.05)), [(0, 0), (.032, .004), (.036, .04), (.012, .05), (.012, .066), (0, .07)], "bl_biala", 18, (0, 0, 1))
    for i in range(3):
        t = math.tau * i / 3
        u, v = V(math.cos(t), math.sin(t), 0), V(-math.sin(t), math.cos(t), 0)
        g.loft([(c + u * (.012 + .080 * k) + V(0, 0, .002), v * (.022 + .018 * math.sin(math.pi * k)) + V(0, 0, .010), (0, 0, .0025)) for k in (0, .3, .6, .9, 1)], "bl_mieta", 10)
    b = g.front(-D + .02, 0, True)
    F.rb(b, -.25, .25, .13, 1.67, -.004, .004, "@tk_szary", .004)
    for i in range(6):
        g.curve([b.P(-.18 + i * .055, 1.50 - i * .05, .004), b.P(-.17 + i * .05, 1.1, .045), b.P(-.04 + i * .012, .7, .035), b.P(-.02 + i * .012, .16, .020)], .007, ("bl_czerwona", "zolty", "bl_niebieska", "czarny", "bl_mieta", "czarny")[i], 7)
    g.vents(b, -.22, .22, 1.55, 1.64, 4, .004)


@item
def drukarka(g):
    """Kombajn biurowy z zacięciem papieru od 2019 roku."""
    s = "bl_biala"
    g.pad(-.32, .32, .06, .72, -.31, .29, s, .025)
    for x in (-.26, .26):
        for z in (-.25, .23):
            g.turn(x, .030, z - .012, [(0, 0), (.030, 0), (.030, .024), (0, .024)], "guma", 16, (0, 0, 1)); g.rbox(x - .02, x + .02, .045, .07, z - .02, z + .02, "stal", .003)
    f = g.front(.29)
    for i in range(3):
        y = .10 + i * .165
        F.rb(f, -.295, .295, y, y + .155, -.002, .012, "@" + ("tk_szary" if i == 2 else s), .008)
        F.rb(f, -.09, .09, y + .105, y + .132, .008, .014, "@czarny", .005); F.rb(f, .20, .27, y + .055, y + .095, .010, .014, "@bl_niebieska", .003)
        for q in range(i + 1):
            f.box(.212 + q * .016, .220 + q * .016, y + .065, y + .085, .014, .0155, "@papier", "d")
    F.rb(f, -.295, .295, .60, .71, -.002, .010, "@tk_szary", .008)
    # wnęka z wydrukami i moduł skanera
    g.pad(-.32, -.20, .70, .92, -.31, .27, s, .018); g.pad(.24, .32, .70, .92, -.31, .27, s, .018); g.rbox(-.22, .26, .70, .92, -.31, -.24, s, .006)
    g.rbox(-.21, .25, .715, .730, -.24, .26, "tk_szary", .004)
    for i in range(4):
        g.pad(-.15 + i * .004, .15 + i * .007, .731 + i * .003, .734 + i * .003, -.18 + i * .004, .23 + i * .014, "papier", .001)
    g.pad(-.335, .335, .90, 1.02, -.32, .30, s, .022)
    g.pad(-.32, .32, 1.018, 1.075, -.31, .22, "tk_szary", .018); g.pad(-.30, .06, 1.07, 1.155, -.27, .19, s, .025)
    g.soft_hexa([[[V(x, (1.115 + (.10 if x < -.20 else 0)) + k * .012, z) for z in (-.22, .13)] for k in (0, 1)] for x in (-.46, -.12)], "@tk_szary", b=.004)
    for i in range(3):
        g.soft_hexa([[[V(x, (1.130 + (.09 if x < -.20 else 0)) + i * .005 + k * .003, z + i * .006) for z in (-.17, .09)] for k in (0, 1)] for x in (-.41 - i * .01, -.12)], "@papier", b=.001)
    # panel dotykowy
    g.soft_hexa([[[V(x, (.985 if z > .30 else 1.045) + k * .022, z) for z in (.27, .43)] for k in (0, 1)] for x in (.02, .32)], "@bl_czarna", b=.008)
    n = F.unit(V(0, .16, .06)); up = F.unit(V(0, .06, -.16))
    P_ = lambda u, v, d: V(.17, 1.037, .35) + V(1, 0, 0) * u + up * v + n * d
    def tag(u0, u1, v0, v1, d, c):
        g.poly([P_(u0, v0, d), P_(u1, v0, d), P_(u1, v1, d), P_(u0, v1, d)], "@" + c, n)
    tag(-.13, .05, -.055, .055, .003, "ekran"); tag(-.115, .03, .005, .040, .004, "bl_czerwona")
    for i in range(3):
        tag(-.115 + i * .05, -.075 + i * .05, -.040, -.012, .004, ("bl_mieta", "zolty", "bl_biala")[i])
    for i in range(3):
        for j in range(3):
            p = P_(.072 + j * .024, -.035 + i * .030, .001)
            g.turn(*p, [(.009, 0), (.008, .004), (0, .005)], "bl_biala" if i or j != 1 else "tk_zielen", 10, tuple(n))
    # zacięta, pogięta kartka z boku
    c = [(.318, .60, .08), (.36, .615, .09), (.385, .585, .07), (.42, .60, .10), (.45, .55, .09)]
    for (a, b) in zip(c, c[1:]):
        a, b = V(*a), V(*b)
        e = V(0, .01, .17)
        for q in (1, -1):
            g.poly([a, b, b + e, a + e], "@papier", V(0, q, 0))
    F.rb(Facade(g, V(.32, 0, 0), V(1, 0, 0), 1, 0, 2, "@" + s), -.27, .20, .30, .68, -.004, .008, "@" + s, .008)
    F.rb(Facade(g, V(.32, 0, 0), V(1, 0, 0), 1, 0, 2, "@" + s), -.06, .03, .62, .65, .006, .014, "@bl_niebieska", .004)
    F.rb(f, -.27, -.09, .625, .690, .010, .012, "@zolty", .001)          # karteczka "nie działa"
    for i in range(2):
        f.box(-.25, -.11 - i * .03, .667 - i * .020, .672 - i * .020, .012, .013, "@czarny", "d")
    b = g.front(-.31, 0, True)
    g.vents(b, -.24, .02, .40, .60, 7); F.rb(b, .08, .25, .45, .58, 0, .003, "@papier", .001); g.cord(b, .20, .20)


@item
def jednorozec(g):
    """Maskotka firmy: jednorożec z papier-mâché na kółkach."""
    s = "bl_biala"
    g.pad(-.24, .24, .085, .125, -.46, .46, "drewno_jasne", .014)
    for x in (-1, 1):
        for z in (-.36, .36):
            g.turn(x * .19, .043, z, [(0, 0), (.040, 0), (.043, .008), (.043, .026), (.040, .034), (0, .034)], "bl_czerwona", 22, (x, 0, 0)); g.rbox(x * .19 - .012, x * .19 + .012, .04, .09, z - .016, z + .016, "stal", .003)
            g.turn(x * .225, .043, z, [(.012, 0), (.010, .006), (0, .008)], "zloto", 12, (x, 0, 0))
    for x in (-1, 1):                                                   # nogi i kopytka
        for z, zt in ((-.27, -.24), (.25, .22)):
            g.snake([(x * .12, .20, z), (x * .115, .38, z + .008), (x * .10, .56, zt), (x * .09, .66, zt)], [.046, .043, .062, .085], s, 18, 4)
            g.turn(x * .12, .122, z, [(0, 0), (.062, 0), (.064, .012), (.050, .075), (0, .078)], "bl_roz", 20)
    g.snake([(0, .74, -.32), (0, .755, -.18), (0, .73, .02), (0, .75, .20), (0, .80, .28)], [.165, .195, .185, .190, .150], s, 28, 6)
    g.snake([(0, .82, .24), (0, .98, .33), (0, 1.13, .385), (0, 1.22, .40)], [.150, .112, .092, .090], s, 24, 6)
    g.snake([(0, 1.225, .37), (0, 1.235, .46), (0, 1.185, .56), (0, 1.155, .605)], [.098, .100, .074, .068], s, 24, 5)
    g.snake([(0, 1.155, .605), (0, 1.142, .640)], [.069, .064], "bl_roz", 22, 3)
    for x in (-1, 1):
        g.ball(x * .030, 1.160, .702, .009, .013, .006, "tk_bordo", 10, 6)
        g.ball(x * .080, 1.262, .490, .018, .030, .024, "czarny", 16, 10); g.ball(x * .092, 1.273, .500, .007, .010, .009, "papier", 10, 6)
        for q in range(3):                                              # rzęsy
            g.tube([(x * .088, 1.288, .475 + q * .016), (x * (.112 + .002 * q), 1.312, .468 + q * .022)], .0032, "czarny", 6)
        g.loft([((x * (.055 + .020 * k), 1.30 + .11 * k, .375 - .02 * k), (.030 * a, 0, 0), (0, 0, .017 * a)) for k, a in ((0, .9), (.35, 1), (.7, .62), (1, .06))], s, 14)
        g.loft([((x * (.056 + .020 * k), 1.31 + .08 * k, .389 - .02 * k), (.017 * a, 0, 0), (0, 0, .006 * a)) for k, a in ((0, .9), (.35, 1), (.7, .62), (1, .06))], "bl_roz", 10)
        g.ball(x * .078, 1.195, .53, .012, .020, .022, "bl_roz", 14, 8)
        k = Facade(g, V(x * .186, .77, -.16), V(x, .08, 0), 1, 0, 1, "@bl_roz")
        g.heart(k, 0, 0, .055, "bl_roz", .010); g.heart(k, 0, .002, .033, "zolty", .0115)
    g.curve([(-.034, 1.122, .682), (0, 1.108, .692), (.034, 1.122, .682)], .0035, "tk_bordo", 8)
    a, d = V(0, 1.315, .455), F.unit(V(0, .86, .42))                    # skręcony róg
    g.loft([(a + d * .23 * k, F.unit(V(1, 0, 0)) * .034 * (1 - k * .94), F.unit(np.cross(d, V(1, 0, 0))) * .034 * (1 - k * .94)) for k in (0, .25, .5, .75, 1)], "zloto", 18)
    e = F.unit(np.cross(d, V(1, 0, 0)))
    g.tube([a + d * .22 * t / 5 + (V(1, 0, 0) * math.cos(math.tau * t * .9) + e * math.sin(math.tau * t * .9)) * (.034 * (1 - .92 * t / 5) + .001) for t in (i / 8 for i in range(41))], .0048, "zolty", 6, 1e-5)
    rb = ["bl_czerwona", "pomarancz", "zolty", "bl_mieta", "bl_niebieska", "tk_lila"]
    for i in range(9):                                                  # tęczowa grzywa: loki po obu stronach
        t = i / 8
        o = V(0, 1.325 - .47 * t, .385 - .235 * t + .02 * math.sin(3 * t))
        for x in (-1, 1):
            g.snake([o + V(0, 0, 0), o + V(x * .075, .012, -.045), o + V(x * .120, -.075, -.045), o + V(x * .118, -.150, -.015), o + V(x * .140, -.180, .005)], [.030, .036, .034, .022, .006], rb[(i + (x > 0)) % 6], 12, 4)
    for i, x in enumerate((-.03, .0, .03)):
        g.snake([(x * .5, 1.335, .40), (x, 1.375, .45), (x * 1.3, 1.350, .515), (x * 1.6, 1.315, .54)], [.022, .026, .020, .005], rb[i * 2], 12, 4)
    for i in range(6):                                                  # ogon
        x = (i - 2.5) * .024
        g.snake([(x * .3, .84, -.45), (x, .90, -.535), (x * 1.6, .78, -.60), (x * 1.9, .58, -.585), (x * 2.2, .44, -.63), (x * 2.0, .40, -.665)], [.020, .028, .032, .030, .020, .005], rb[i], 12, 5)
    g.tube([(0, .905, -.10), (0, 1.02, -.10)], .010, "chrom", 10)       # skarbonka: moneta w grzbiecie
    g.turn(-.006, 1.055, -.10, [(0, 0), (.045, 0), (.047, .003), (.047, .010), (.045, .013), (0, .013)], "zloto", 26, (1, 0, 0))


@item
def fotel_gracza(g):
    """Fotel dyrektora do spraw gier: kubełek, poduszki, podłokietniki i pięć kółek."""
    a, b = "sk_czarna", "bl_czerwona"
    for i in range(5):
        t = math.tau * i / 5 + math.pi / 2
        d = V(math.cos(t), 0, math.sin(t))
        g.snake([d * .03 + V(0, .115, 0), d * .16 + V(0, .105, 0), d * .30 + V(0, .080, 0)], [.028, .024, .019], "bl_czarna", 14, 3)
        c = d * .30
        sd = V(-d[2], 0, d[0])
        for q in (-1, 1):
            g.turn(*(c + sd * q * .008 + V(0, .030, 0)), [(0, 0), (.028, 0), (.030, .004), (.030, .014), (.026, .018), (0, .018)], b, 18, tuple(sd * q))
        g.tube([c + V(0, .03, 0), c + V(0, .078, 0)], .009, "czarny", 8)
    g.turn(0, .10, 0, [(0, 0), (.042, 0), (.042, .06), (.028, .07), (.028, .20), (.018, .205), (.018, .33), (0, .33)], "chrom", 20)
    g.rbox(-.13, .13, .405, .435, -.14, .14, "bl_czarna", .008); g.tube([(.10, .418, .02), (.27, .405, .03)], .008, "chrom", 8); g.pad(.25, .30, .392, .418, .012, .048, "czarny", .008)
    g.pad(-.20, .20, .430, .530, -.23, .27, a, .045, .014)
    for x in (-1, 1):
        p, q = sorted((x * .185, x * .275)); g.pad(p, q, .435, .575, -.22, .25, b, .042, .006)
        g.tube([(x * .186, .528, -.18), (x * .186, .534, .0), (x * .186, .526, .24)], .0045, "tk_krem", 7)
        g.pad(*sorted((x * .285, x * .325)), .42, .70, -.06, .02, "bl_czarna", .012); g.pad(*sorted((x * .262, x * .348)), .695, .735, -.15, .14, "guma", .018)
        g.rbox(*sorted((x * .12, x * .32)), .415, .440, -.05, .01, "bl_czarna", .005)
    ln = lambda y: -.225 - (y - .5) * .20                               # pochylenie oparcia
    R = [(.50, .185), (.56, .200), (.75, .195), (.92, .215), (1.05, .205), (1.14, .150), (1.24, .140), (1.31, .110), (1.33, .070)]
    g.loft([((0, y, ln(y)), (w, 0, 0), (0, .008, .048)) for y, w in R], a, 26)
    for x in (-1, 1):
        g.snake([(x * .190, .52, ln(.52) + .012), (x * .215, .66, ln(.66) + .035), (x * .220, .80, ln(.8) + .030), (x * .245, .95, ln(.95) + .038), (x * .225, 1.07, ln(1.07) + .020), (x * .165, 1.16, ln(1.16) + .010), (x * .140, 1.26, ln(1.26) + .008), (x * .085, 1.325, ln(1.32))], [.034, .046, .044, .054, .044, .034, .030, .022], b, 16, 5)
        F.rb(Facade(g, V(x * .100, 1.110, ln(1.11) + .044), V(0, .19, 1), 1, 0, 1, "@czarny"), -.030, .030, -.018, .018, -.006, .003, "@czarny", .006)
    g.pad(-.115, .115, 1.17, 1.28, ln(1.22) + .030, ln(1.22) + .095, "tk_krem", .032, .008); g.pad(-.150, .150, .575, .74, ln(.65) + .030, ln(.65) + .110, "tk_krem", .038, .010)
    f = Facade(g, V(0, 1.225, ln(1.22) + .099), V(0, .10, 1), 1, 0, 1, "@bl_czerwona")
    g.heart(f, 0, 0, .026, "bl_czerwona", .010)
    for y in (.592, .725):
        g.tube([(-.145, y, ln(.65) + .070), (.145, y, ln(.65) + .070)], .004, b, 6)
    bk = [V(0, y, ln(y) - .050) for y in (.62, .80, .98)]
    for x in (-.05, 0, .05):
        g.tube([p + V(x, 0, 0) for p in bk], .008, b, 8)
    for x in (-1, 1):
        g.tube([(x * .20, .43, -.18), (x * .225, .47, -.235), (x * .21, .58, ln(.58) - .02)], .016, "bl_czarna", 12, .03)


# --- galeria ---
def plinth(g, w, d, h, slot="bl_biala"):
    g.pad(-w, w, 0, h, -d, d, slot, .010)
    g.rbox(-w - .004, w + .004, .0, .030, -d - .004, d + .004, "bl_czarna", .003)


def bez_tytulu(g):
    """Kosz na śmieci. Albo rzeźba kosza na śmieci. Z zewnątrz nie do odróżnienia."""
    s = "stal"
    n = 26
    g.turn(0, 0, 0, [(0, 0), (.128, 0), (.134, .006), (.134, .020), (0, .020)], "zeliwo", 28)
    for i in range(n):                                                  # ścianka z drucianej siatki, skręcona w dwie strony
        for e in (-1, 1):
            t = math.tau * i / n
            g.tube([((.130 + .050 * k) * math.cos(t + e * .55 * k), .012 + .385 * k, (.130 + .050 * k) * math.sin(t + e * .55 * k)) for k in (0, .25, .5, .75, 1)], .0026, s, 5, 1e-5)
    for y, r in ((.030, .1335), (.398, .182)):
        g.tube([(r * math.cos(math.tau * i / 36), y, r * math.sin(math.tau * i / 36)) for i in range(37)], .008 if y > .1 else .005, s, 8, 1e-5)
    r = random.Random(9)
    def wad(c, q, slot, seed):                                          # zgnieciona kartka
        z = random.Random(seed)
        m, k = 7, 5
        P = [[V(*c) + V(math.sin(math.pi * a / k) * math.cos(math.tau * b / m), -math.cos(math.pi * a / k), math.sin(math.pi * a / k) * math.sin(math.tau * b / m)) * q * z.uniform(.78, 1.16) for b in range(m)] for a in range(k + 1)]
        P[0] = [P[0][0]] * m; P[-1] = [P[-1][0]] * m
        for a in range(k):
            for b in range(m):
                f = [P[a][b], P[a][(b + 1) % m], P[a + 1][(b + 1) % m], P[a + 1][b]]
                for t in ((f[0], f[1], f[2]), (f[0], f[2], f[3])):
                    if np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) > 1e-8:
                        g.poly(list(t), "@" + slot, sum(t) / 3 - V(*c))
    for i in range(17):
        t, a = i * 2.4, (i % 5) / 5 * .080 + .035 + i * .0012
        wad((math.cos(t) * a, .085 + i * .0185, math.sin(t) * a), r.uniform(.042, .058), ("papier", "papier", "tk_krem", "zolty", "bl_roz")[i % 5], i)
    g.turn(.050, .385, .055, [(0, 0), (.028, 0), (.036, .085), (.038, .088), (.034, .090), (0, .088)], "papier", 18, tuple(F.unit(V(.35, 1, .3))))     # kubek po kawie
    c = V(-.065, .418, .040)                                             # skórka banana przewieszona przez brzeg
    for k in range(4):
        t = -2.6 + k * .75
        d = V(math.cos(t), 0, math.sin(t))
        g.loft([(c + d * a + V(0, b, 0), V(-d[2], 0, d[0]) * w, V(0, .006, 0) + d * .004) for a, b, w in ((0, .010, .010), (.035, .022, .017), (.080, .010, .019), (.115, -.035, .015), (.135, -.075, .004))], "zolty", 10)
    g.turn(*(c + V(0, .012, 0)), [(.012, 0), (.009, .012), (.007, .030), (0, .032)], "drewno_ciemne", 10)


@item
def kosz_a(g):
    bez_tytulu(g)


@item
def jamnik_balonowy(g):
    """Balonowy jamnik z polerowanej stali, na białym postumencie."""
    plinth(g, .46, .24, .34)
    s = "bl_roz"
    y = .34
    def bal(a, b, r):                                                    # podłużny balonik ze zwężonymi końcami
        a, b = V(*a), V(*b)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        u = F.unit(np.cross(d, V(0, 0, 1) if abs(d[2]) < .8 else V(1, 0, 0))); v = np.cross(d, u)
        g.loft([(a + d * L * k, u * r * m, v * r * m) for k, m in ((0, .10), (.03, .42), (.09, .74), (.20, .95), (.38, 1), (.62, 1), (.80, .95), (.91, .74), (.97, .42), (1, .10))], s, 24, False)
        for p in (a, b):
            g.ball(*p, r * .22, r * .22, r * .22, s, 12, 6)
        w = V(0, .72, .55)                                               # odblask na stali
        w = F.unit(w - d * np.dot(w, d)); q = np.cross(d, w)
        g.loft([(a + d * L * k + w * r * (.985 * m0 + .004), q * r * .17 * m, w * r * .015) for k, m0, m in ((.16, .88, .1), (.24, .965, .8), (.40, 1, 1), (.52, 1, .7), (.58, 1, .1))], "bl_biala", 10)
    bal((-.25, y + .235, 0), (.20, y + .235, 0), .085)                     # tułów
    for x in (-.27, .20):
        for z in (-1, 1):
            bal((x, y + .225, z * .015), (x + (.02 if x > 0 else -.02), y + .035, z * .085), .048)
    bal((.21, y + .24, 0), (.285, y + .43, 0), .058)                       # szyja
    bal((.275, y + .435, 0), (.46, y + .415, 0), .055); g.ball(.475, y + .415, 0, .022, .022, .022, "bl_czarna", 14, 8)
    for z in (-1, 1):
        bal((.27, y + .445, z * .015), (.215, y + .575, z * .070), .040)
    g.snake([(-.26, y + .25, 0), (-.33, y + .32, 0), (-.37, y + .43, 0), (-.345, y + .50, 0)], [.020, .024, .022, .012], s, 14, 5)
    g.turn(-.342, y + .505, 0, [(.008, 0), (.020, .014), (.021, .020), (.004, .012)], s, 12, (.3, 1, 0))
    f = g.front(.241)
    g.decal_on(f, .24, .10, .24, .24, 1, 0, .001, "galeria")


@item
def banan_na_tasmie(g):
    """Najdroższy banan w mieście, przyklejony do panelu. Dojrzewa."""
    g.pad(-.36, .36, 0, .035, -.20, .20, "bl_czarna", .012)
    for x in (-.24, .24):
        g.tube([(x, .03, -.03), (x, .60, -.03)], .013, "bl_czarna", 12)
    g.pad(-.36, .36, .46, 1.40, -.030, .015, "bl_biala", .010)
    f = g.front(.0155)
    p = [(-.155, .98, .040), (-.115, .925, .050), (-.03, .885, .052), (.06, .895, .052), (.13, .945, .048), (.165, 1.005, .042)]
    g.snake(p, [.013, .032, .040, .040, .030, .012], "zolty", 7, 6)
    g.snake([(.160, 1.00, .043), (.176, 1.035, .040), (.184, 1.065, .040)], [.012, .009, .010], "tk_zielen", 9, 3)
    g.ball(-.158, .985, .040, .011, .011, .011, "drewno_ciemne", 10, 6)
    for x, y, w in ((-.05, .905, .010), (.045, .925, .007), (-.085, .925, .006), (.09, .93, .008), (.01, .885, .006)):       # brązowe kropki
        g.ball(x, y, .088 if abs(x) < .06 else .082, w, w * .6, .004, "drewno_ciemne", 10, 5)
    c, d = V(.01, .90, 0), F.unit(V(.62, .78, 0))                         # srebrna taśma na ukos, układa się na bananie
    o = V(-d[1], d[0], 0)
    L = [(-.21, .016), (-.075, .018), (-.052, .060), (-.02, .096), (.02, .096), (.052, .060), (.075, .018), (.21, .016)]
    for (a, z0), (b, z1) in zip(L, L[1:]):
        q = [c + d * a + o * .036 + V(0, 0, z0), c + d * b + o * .036 + V(0, 0, z1), c + d * b - o * .036 + V(0, 0, z1), c + d * a - o * .036 + V(0, 0, z0)]
        n = F.unit(np.cross(d * (b - a) + V(0, 0, z1 - z0), o)); n = n if n[2] > 0 else -n
        g.poly(q, "@stal", n); g.poly([v + n * .0015 for v in q], "@stal", n)
    g.decal_on(f, .20, .50, .24, .24, 2, 0, .001, "galeria")
    F.rb(f, -.30, -.06, .56, .60, 0, .002, "@papier", .001)
    b = g.front(-.030, 0, True)
    for u in (-.24, .24):
        F.rb(b, u - .035, u + .035, .52, .58, 0, .020, "@stal", .004); g.turn(*b.P(u, .55, .020), [(.010, 0), (.007, .005), (0, .005)], "zeliwo", 10, (0, 0, -1))
    for (x0, x1, y0, y1) in ((-.33, .33, 1.33, 1.37), (-.33, .33, .49, .51), (-.33, -.29, .49, 1.37), (.29, .33, .49, 1.37), (-.30, .30, .92, .95)):
        F.rb(b, x0, x1, y0, y1, 0, .012, "@drewno_jasne", .004)


@item
def pisuar_zrodlo(g):
    """Źródło, hydraulik: pisuar oparty na klinie, przodem do widza, podpisany markerem."""
    plinth(g, .27, .27, .78, "bl_czarna")
    c = "ceramika"
    a0 = math.radians(52)                                               # odchylenie: góra leży na klinie z tyłu
    up, nn, ox, O = V(0, math.cos(a0) * 0 + math.sin(math.radians(38)), -math.cos(math.radians(38))), V(0, math.cos(math.radians(38)), math.sin(math.radians(38))), V(1, 0, 0), V(0, .815, .175)
    M_ = lambda u, v, d: O + ox * u + up * v + nn * d                    # u wszerz, v wzdłuż pleców, d do widza
    g.soft_hexa([[[V(x, .78 + (y * (.225 if z < 0 else .03)), z) for z in (-.235, .10)] for y in (0, 1)] for x in (-.12, .12)], "@drewno_jasne", b=.006)
    def ring(k, v0, v1, w0, w1, d):
        """Obrys: łezka, wąska u dołu, z zaokrągloną górą."""
        q = []
        for i in range(40):
            t = math.tau * i / 40
            v = .5 - .5 * math.cos(t)
            w = (w0 + (w1 - w0) * min(1, v * 1.25)) * abs(math.sin(t)) ** .72 * (1 if math.sin(t) >= 0 else -1)
            q.append(M_(w * k, v0 + (v1 - v0) * v, d))
        return q
    lv = [ring(.80, .03, .46, .10, .15, -.005), ring(1, .0, .49, .12, .17, .02), ring(1, -.01, .50, .13, .18, .075), ring(1.12, -.035, .515, .15, .195, .115), ring(1.16, -.045, .520, .155, .200, .130), ring(1.13, -.040, .515, .15, .198, .144), ring(1.0, -.015, .485, .135, .175, .142),
          ring(.90, .01, .455, .12, .155, .115), ring(.80, .03, .43, .11, .145, .070), ring(.55, .06, .38, .11, .14, .035), ring(.20, .10, .30, .11, .14, .028)]
    n = 40
    m0 = [sum(r) / n for r in lv]
    nm = []
    for i in range(len(lv)):
        row = []
        for j in range(n):
            q = np.cross(lv[i][(j + 1) % n] - lv[i][j - 1], lv[min(i + 1, len(lv) - 1)][j] - lv[max(i - 1, 0)][j])
            row.append(F.unit(q) if np.linalg.norm(q) > 1e-10 else nn)
        nm.append(row)
    if np.dot(nm[2][5], lv[2][5] - m0[2]) < 0:
        nm = [[-q for q in r] for r in nm]
    for i in range(len(lv) - 1):
        for j in range(n):
            k = (j + 1) % n
            m = [nm[i][j], nm[i][k], nm[i + 1][k], nm[i + 1][j]]
            f = [lv[i][j], lv[i][k], lv[i + 1][k], lv[i + 1][j]]
            if np.linalg.norm(np.cross(f[2] - f[0], f[3] - f[1])) > 1e-9:
                g.poly(f, "@" + c, sum(m), normals=m)
    g.poly(lv[-1], "@" + c, nn); g.poly(lv[0], "@" + c, -nn)
    for x in (-1, 1):                                                   # uszy do przykręcenia
        for v in (.14, .36):
            p = M_(x * (.165 + .035 * (v > .2)), v, .125)
            g.turn(*p, [(0, 0), (.030, 0), (.032, .006), (.028, .014), (0, .016)], c, 20, tuple(nn)); g.turn(*(p + nn * .015), [(.012, 0), (.009, .005), (0, .006)], "chrom", 12, tuple(nn))
    for r_, k_ in ((0, 1), (.018, 6), (.034, 11)):                         # sitko odpływu
        for i in range(k_):
            t = math.tau * i / k_
            g.turn(*M_(r_ * math.cos(t), .115 + r_ * math.sin(t), .0385), [(.0055, 0), (0, .001)], "czarny", 8, tuple(nn))
    g.turn(*M_(0, .115, .030), [(0, .004), (.046, .004), (.046, .008), (.050, .008), (.052, 0)], "chrom", 26, tuple(nn))
    for i in range(9):                                                  # otworki spłuczki
        g.turn(*M_(-.08 + i * .020, .425 + .010 * math.cos((i - 4) * .4), .098), [(.0045, 0), (0, .001)], "czarny", 8, tuple(nn))
    a = M_(0, .515, .06)                                                # dopływ
    g.turn(*a, [(0, 0), (.036, 0), (.038, .010), (.024, .016), (.024, .055), (.032, .060), (.032, .078), (.018, .080), (.018, .02)], "chrom", 22, tuple(up))
    w = [(-.075, .02), (-.065, -.02), (-.048, .02), (-.030, -.02), (-.018, .015), (-.005, -.015), (.010, .012), (.022, -.012), (.040, .014), (.052, -.010), (.085, .004)]
    g.curve([M_(p, .250 + q * 1.1, .0395) for p, q in w], .0022, "czarny", 6, 4)      # podpis
    k = g.front(.271)
    g.decal_on(k, 0, .42, .30, .30, 4, 0, .001, "galeria")


@item
def mobil(g):
    """Równowaga: ruchoma rzeźba z blaszek na drutach."""
    g.turn(0, 0, 0, [(0, 0), (.24, 0), (.25, .012), (.24, .03), (.05, .055), (.022, .10), (.014, .5), (.012, 1.35), (0, 1.36)], "bl_czarna", 30)
    top = V(0, 1.36, 0)
    g.ball(*top, .024, .024, .024, "bl_czerwona", 16, 8)
    def leaf(c, d, r, slot, k=1.35):
        """Blaszka w kształcie kropli."""
        d = F.unit(V(*d)); up = F.unit(V(0, 1, 0) - d * d[1]); sd = np.cross(d, up)
        rg = [(V(*c) + d * r * k * t, sd * r * w, up * .006) for t, w in ((0, .10), (.12, .42), (.35, .82), (.62, 1.0), (.85, .80), (.97, .40), (1.0, .06))]
        g.loft(rg, slot, 14)
    def arm(p, q, sag=.05):
        p, q = V(*p), V(*q)
        g.curve([p, (p + q) / 2 + V(0, sag, 0), q], .0045, "bl_czarna", 8, 6)
    # ramię 1: od szczytu w prawo z trzema czerwonymi, w lewo przeciwwaga i kolejne poziomy
    a, b = V(-.40, 1.50, .05), V(.46, 1.40, -.05)
    g.curve([a, V(-.18, 1.47, .02), top + V(0, .025, 0), V(.24, 1.40, -.02), b], .0055, "bl_czarna", 8, 6)
    leaf(b, (1, -.12, -.10), .13, "bl_czerwona")
    leaf(a, (-1, .10, .1), .085, "zolty")
    lv = [(V(-.20, 1.475, .024), 1.22, .25, ("bl_niebieska", "bl_czerwona"), .5), (V(.26, 1.402, -.024), 1.12, .24, ("zolty", "bl_biala"), -1.0)]
    for p, y, L, cs, t in lv:
        g.tube([p, V(p[0], y, p[2])], .0025, "bl_czarna", 6)
        d = V(math.cos(t), 0, math.sin(t))
        c = V(p[0], y, p[2])
        arm(c - d * L * .7 + V(0, .015, 0), c + d * L * .7 - V(0, .015, 0), .02)
        leaf(c - d * L * .7 + V(0, .015, 0), -d + V(0, .15, 0), .070, cs[0]); leaf(c + d * L * .7 - V(0, .015, 0), d + V(0, -.15, 0), .085, cs[1])
        e = c - d * L * .3
        g.tube([e, e - V(0, .20, 0)], .0025, "bl_czarna", 6)
        h, q = e - V(0, .20, 0), V(-d[2], 0, d[0])
        arm(h - q * .13, h + q * .15, .012); leaf(h - q * .13, -q, .052, "bl_czerwona" if cs[0] != "bl_czerwona" else "zolty"); leaf(h + q * .15, q, .060, cs[0])
    g.turn(0, .045, .16, [(.020, 0), (.018, .004), (0, .005)], "zloto", 14)


@item
def szklany_lek(g):
    """Lęk nr 4: kłębowisko szklanych pędów na podświetlonym cokole."""
    plinth(g, .24, .24, .50, "bl_czarna")
    F.rb(g.front(.24), -.22, .22, .455, .475, 0, .004, "@swiatlo", .002)
    g.turn(0, .50, 0, [(0, 0), (.20, 0), (.205, .010), (.19, .022), (0, .024)], "swiatlo", 30)
    r = random.Random(4)
    cs = ["pomarancz", "bl_roz", "zolty", "bl_mieta", "bl_niebieska", "bl_czerwona"]
    for i in range(26):                                                  # skręcone, zwężane pędy z kulką na końcu
        t, k = i * 2.39996, i / 25
        R_ = .19 * (1 - k * .75)
        h = .20 + .52 * k + r.uniform(-.04, .06)
        a, b = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t))
        s = cs[i % 6]
        p = [V(0, .515, 0) + a * .05 * (1 - k * .5), a * R_ * .7 + V(0, .52 + h * .35, 0) + b * .03, a * R_ * 1.25 + V(0, .52 + h * .72, 0) - b * .035, a * R_ * (1.05 + .25 * (i % 2)) + V(0, .52 + h, 0) + b * .035,
             a * R_ * (.80 + .2 * (i % 2)) + V(0, .52 + h + .02, 0) + b * .075]
        g.snake(p, [.017, .022, .018, .012, .006], s, 12, 4)
        g.ball(*p[-1], .019, .019, .019, s if i % 3 else "bl_biala", 14, 8)
        m = (p[1] + p[2]) / 2 + a * .0195                                # odblask
        g.ball(*m, .004, .020, .004, "bl_biala", 8, 6)
    f = g.front(.2405)
    g.decal_on(f, 0, .16, .28, .28, 6, 0, .001, "galeria")


def obraz(g, cell):
    """Wielkie płótno w cienkiej ramie, na klockach do przenoszenia."""
    W_, y0, y1 = .92, .06, 1.60
    for x in (-.58, .58):
        g.pad(x - .06, x + .06, 0, .075, -.17, .17, "drewno_jasne", .010); g.pad(x - .06, x + .06, .06, .16, -.075, -.045, "drewno_jasne", .008); g.pad(x - .06, x + .06, .06, .13, .045, .072, "drewno_jasne", .008)
        g.tube([(x, .10, -.15), (x, .92, -.040)], .012, "drewno_jasne", 10)
    g.rbox(-W_ + .02, W_ - .02, y0 + .02, y1 - .02, -.020, .020, "tk_biel", .004)
    for a, b, c, d in ((-W_, W_, y0, y0 + .034), (-W_, W_, y1 - .034, y1), (-W_, -W_ + .034, y0, y1), (W_ - .034, W_, y0, y1)):
        g.pad(a, b, c, d, -.030, .036, "drewno_jasne", .007)
    f = g.front(.0215)
    g.decal_on(f, 0, y0 + .03, 2 * W_ - .06, y1 - y0 - .06, cell, 0, 0, "galeria")
    b = g.front(-.020, 0, True)
    F.rb(b, -W_ + .06, W_ - .06, .80, .85, 0, .014, "@drewno_jasne", .004); F.rb(b, -.03, .03, y0 + .04, y1 - .04, 0, .012, "@drewno_jasne", .004)
    for u in (-W_ + .06, W_ - .06):
        F.rb(b, u - .03, u + .03, y0 + .04, y1 - .04, 0, .012, "@drewno_jasne", .004)
    for i in range(14):                                                 # zszywki na krośnie
        u = -.80 + i * .123
        F.rb(b, u - .010, u + .010, 1.525, 1.530, 0, .003, "@stal", .001); F.rb(b, u - .010, u + .010, .125, .130, 0, .003, "@stal", .001)
    F.rb(b, .20, .46, 1.10, 1.26, 0, .002, "@papier", .001)
    for i in range(3):
        b.box(.23, .42 - .05 * (i % 2), 1.215 - i * .035, 1.221 - i * .035, .002, .003, "@czarny", "d")


@item
def obraz_plamy(g):
    obraz(g, 12)


@item
def obraz_kratka(g):
    obraz(g, 13)


@item
def obraz_bialy(g):
    obraz(g, 14)


@item
def kanapa_usta(g):
    """Kanapa w kształcie ust, na złotych nóżkach."""
    s = "bl_czerwona"
    for x in (-.52, 0, .52):
        for z in (-.20, .17):
            g.turn(x, 0, z, [(0, 0), (.016, 0), (.018, .01), (.030, .25), (0, .25)], "zloto", 16)
    # dolna warga = siedzisko
    Y = lambda u: .30 - .02 * math.cos(math.pi * u) + .10 * abs(u) ** 3
    K_ = (0, .04, .12, .25, .40, .50, .60, .75, .88, .96, 1)
    def lip(ctr, ry, rz, yf, zf):
        rg = []
        for k in [i / 26 for i in range(27)]:
            u = 2 * k - 1
            w = max(1 - abs(u) ** 2.6, .0004) ** .5
            rg.append((V(.98 * u, yf(u), zf(u)), V(0, ry(u) * w + .002, 0), V(0, 0, rz(u) * w + .002)))
        g.loft(rg, s, 28, False)
    lip(0, lambda u: .150 + .02 * math.cos(math.pi * u), lambda u: .36, lambda u: .295 + .13 * abs(u) ** 2.4, lambda u: .03 - .16 * abs(u) ** 2)
    # górna warga = oparcie z łukiem Kupidyna
    cup = lambda u: .085 * math.exp(-((abs(u) - .26) / .17) ** 2) - .035 * math.exp(-(u / .10) ** 2)
    lip(0, lambda u: .185 + .6 * cup(u), lambda u: .155 + .02 * math.cos(u * 3), lambda u: .605 + .5 * cup(u) - .15 * abs(u) ** 2.2, lambda u: -.225 + .10 * abs(u) ** 2)
    g.curve([(x, .433 + .10 * abs(x) ** 2.4, .115 - .10 * abs(x) ** 2) for x in [-.80 + i * .16 for i in range(11)]], .004, "tk_bordo", 8, 4)
    for x0, x1, y, z in ((-.50, -.22, .405, .305), (.32, .44, .415, .300)):                    # błysk pomadki
        g.snake([(x0, y - .015, z), ((x0 + x1) / 2, y, z - .004), (x1, y - .003, z - .004)], [.006, .013, .006], "bl_roz", 12, 5)
    for x0, x1 in ((-.34, -.16), (.18, .30)):
        g.snake([(x0, .745, -.105), ((x0 + x1) / 2, .765, -.108), (x1, .750, -.108)], [.005, .011, .005], "bl_roz", 12, 5)


@item
def skrzynia_na_sztuke(g):
    """Skrzynia transportowa: sklejka, listwy, zamki i naklejka, której nikt nie czyta."""
    w, h0, h1, d = .56, .10, 1.18, .24
    p, l = "tk_krem", "drewno_jasne"
    g.pad(-w, w, h0, h1, -d, d, "karton", .008)
    for z in (-1, 1):
        k = g.front(z * d, 0, z < 0)
        for a, b, c, e in ((-w - .01, w + .01, h0 - .005, h0 + .09), (-w - .01, w + .01, h1 - .09, h1 + .005), (-w - .01, -w + .08, h0 + .09, h1 - .09), (w - .08, w + .01, h0 + .09, h1 - .09)):
            F.rb(k, a, b, c, e, -.004, .024, "@" + l, .006)
        L = math.hypot(2 * w - .16, h1 - h0 - .18)                         # zastrzał po skosie
        t = math.atan2(h1 - h0 - .18, 2 * w - .16)
        m, u, v = k.P(0, (h0 + h1) / 2, 0), k.u * math.cos(t) + V(0, math.sin(t), 0), -k.u * math.sin(t) + V(0, math.cos(t), 0)
        if z < 0:
            g.soft_hexa([[[m + u * a * (L / 2 - .02) + v * b * .040 + k.n * c for c in (-.002, .020)] for b in (-1, 1)] for a in (-1, 1)], "@" + l, b=.004)
        for a in (-w + .035, w - .035):
            for b in (h0 + .04, h1 - .04):
                for q in (-.016, .016):
                    g.turn(*k.P(a + q, b + q, .024), [(.006, 0), (.005, .002), (0, .003)], "stal", 8, tuple(k.n))
    for x in (-1, 1):
        k = Facade(g, V(x * w, 0, 0), V(x, 0, 0), 1, 0, 2, "@" + l)
        F.rb(k, -d - .02, d + .02, h0, h0 + .09, -.004, .020, "@" + l, .006); F.rb(k, -d - .02, d + .02, h1 - .09, h1, -.004, .020, "@" + l, .006)
        F.rb(k, -.10, .10, .72, .80, 0, .010, "@stal", .004)
        g.curve([k.P(-.075, .77, .012), k.P(-.06, .725, .050), k.P(.06, .725, .050), k.P(.075, .77, .012)], .010, "czarny", 10)
    g.rbox(-w - .012, w + .012, h1, h1 + .035, -d - .024, d + .024, l, .006)
    f = g.front(d + .024)
    for x in (-.30, .30):                                               # zatrzaski
        F.rb(f, x - .035, x + .035, h1 - .08, h1 + .02, 0, .008, "@stal", .003); F.rb(f, x - .020, x + .020, h1 - .06, h1 - .01, .008, .018, "@chrom", .004)
    k = g.front(d)
    g.decal_on(k, -.17, .40, .54, .54, 15, .03, .003, "galeria")
    for i, x in enumerate((-.38, .38)):                                   # strzałki i kieliszek
        for e in (0, .055):
            c = k.P(x + e - .028, .32, .002)
            F.rb(k, x + e - .034, x + e - .022, .25, .33, 0, .002, "@bl_czerwona", .001)
            g.poly([k.P(x + e - .050, .325, .002), k.P(x + e - .006, .325, .002), k.P(x + e - .028, .365, .002)], "@bl_czerwona", k.n)
    for x in (-.40, .40):
        g.pad(x - .06, x + .06, 0, .105, -d, d, l, .008)
    r = random.Random(8); hole = [k.P(.275 + (.135 + r.uniform(-.026, .020)) * math.cos(t), .72 + (.215 + r.uniform(-.040, .025)) * math.sin(t), .0035) for t in (math.tau * i / 17 for i in range(17))]; c = k.P(.275, .72, .0035)            # dziura po wózku widłowym
    for p, q in zip(hole, hole[1:] + hole[:1]):
        g.poly([c, p, q], "@czarny", k.n)
        if r.random() < .75:
            o = (p + q) / 2; dr = K.unit(o - c); g.loft([(o + dr * .020 + k.n * .002, (q - p) * .42, k.n * .004), (o - dr * r.uniform(.03, .06) + k.n * r.uniform(.006, .024), (q - p) * .04, k.n * .002)], "drewno_jasne", 8)
    F.rb(k, .190, .205, .575, .875, .004, .016, "@zloto", .004); F.rb(k, .345, .360, .575, .875, .004, .016, "@zloto", .004); F.rb(k, .190, .360, .860, .875, .004, .016, "@zloto", .004); F.rb(k, .190, .360, .575, .590, .004, .016, "@zloto", .004); F.rb(k, .204, .346, .589, .861, .004, .008, "@tk_zielen", .001)     # portret patrzy
    P_ = lambda u, v, d=.010: tuple(k.P(.275 + u, .725 + v, d)); g.ball(*P_(0, .010), .052, .070, .010, "tk_pudr", 22, 12); g.ball(*P_(0, .066), .058, .034, .011, "drewno_ciemne", 18, 10); g.ball(*P_(0, -.100), .066, .040, .008, "czarny", 18, 10)
    for q in (-1, 1):
        g.ball(*P_(q * .021, .020, .019), .014, .011, .005, "bl_biala", 14, 8); g.ball(*P_(q * .021 + .004, .019, .023), .006, .007, .003, "czarny", 10, 7); g.curve([P_(q * .008, .041, .021), P_(q * .022, .047, .021), P_(q * .036, .038, .020)], .0032, "drewno_ciemne", 6); K.tube(g, [P_(0, -.022, .022), P_(q * .020, -.028, .023), P_(q * .040, -.020, .020), P_(q * .046, -.004, .018)], [.006, .007, .005, .002], "drewno_ciemne", 8)
    g.ball(*P_(0, -.004, .024), .008, .015, .009, "tk_pudr", 12, 8)
    for i in range(16):                                                 # słoma
        t = r.uniform(math.pi, math.tau); o = k.P(.275 + .125 * math.cos(t), .72 + .20 * math.sin(t), .004); K.tube(g, [o, o + k.u * r.uniform(-.03, .03) + V(0, -.02, 0) + k.n * .030, o + k.u * r.uniform(-.07, .07) + V(0, -r.uniform(.05, .10), 0) + k.n * .034], [.0040, .0036, .0020], "sznur", 5, 3)


# --- klub nocny ---
@item
def kula_disco(g):
    """Kula dyskotekowa na statywie z kratownicy, jeszcze z kawałkiem łańcucha."""
    for i in range(3):
        t = math.tau * i / 3 + .3
        d = V(math.cos(t), 0, math.sin(t))
        g.tube([d * .05 + V(0, .30, 0), d * .30 + V(0, .03, 0)], .013, "bl_czarna", 12); g.tube([d * .04 + V(0, .14, 0), d * .17 + V(0, .155, 0)], .007, "chrom", 10)
        g.turn(*(d * .305), [(0, 0), (.026, 0), (.028, .012), (.018, .042), (0, .045)], "guma", 14)
    g.turn(0, .10, 0, [(0, 0), (.024, 0), (.024, .52), (.034, .525), (.034, .56), (.018, .565), (.018, .74), (0, .74)], "bl_czarna", 18)
    g.turn(0, .83, 0, [(0, 0), (.06, 0), (.15, .025), (.16, .035), (.15, .04), (.05, .02), (0, .018)], "chrom", 28)
    c, R = V(0, 1.10, 0), .245
    m = 15
    r = random.Random(7)
    g.ball(*c, R - .006, R - .006, R - .006, "bl_czarna", 28, 16)
    for a in range(m):                                                  # lusterka: rzędy płytek
        t0, t1 = math.pi * (a + .04) / m, math.pi * (a + .96) / m
        n = max(4, round(2 * m * math.sin((t0 + t1) / 2)))
        for b in range(n):
            p0, p1 = math.tau * (b + .04) / n, math.tau * (b + .96) / n
            P_ = lambda t, p: c + V(math.sin(t) * math.cos(p), math.cos(t), math.sin(t) * math.sin(p)) * R
            q = [P_(t0, p0), P_(t0, p1), P_(t1, p1), P_(t1, p0)]
            k = r.random()
            s = "bl_biala" if k < .16 else "lustro" if k < .70 else "neon_cyjan" if k < .76 else "bl_roz" if k < .82 else "neon_zolty" if k < .87 else "chrom"
            if t0 < .06:
                q = [q[2], q[3], c + V(0, R, 0)]
            g.poly(q, "@" + s, sum(q) / len(q) - c)
    g.turn(0, 1.335, 0, [(.050, 0), (.050, .02), (.022, .03), (.022, .06), (0, .06)], "chrom", 20)
    for i in range(4):                                                  # łańcuch zwinięty na czubku
        y, e = 1.405 + i * .028, i % 2
        g.tube([V((.013 if not e else 0) * math.cos(t), y + .020 * math.sin(t), (.013 if e else 0) * math.cos(t)) for t in (math.tau * k / 12 for k in range(13))], .0042, "stal", 7, 1e-5)


@item
def szafa_grajaca(g):
    """Szafa grająca: łuk z neonów, płyty, klawisze i kratka głośnika."""
    w, d = .40, .28
    arc = lambda k, r, y0: [(r * math.cos(t), y0 + r * math.sin(t)) for t in (math.pi * i / k for i in range(k + 1))]
    out = [(.42, .06), (.42, 1.02)] + arc(18, .42, 1.02)[1:-1] + [(-.42, 1.02), (-.42, .06)]
    for sg in (1, -1):                                                  # korpus o obrysie łuku
        g.poly([V(x, y, sg * d) for x, y in out], "@drewno_mahon", V(0, 0, sg))
    for (a, b), (c, e) in zip(out, out[1:] + out[:1]):
        n = V(e - b, a - c, 0)
        g.poly([V(a, b, -d), V(c, e, -d), V(c, e, d), V(a, b, d)], "@drewno_mahon", V((a + c) / 2, (b + e) / 2 - .7, 0))
    g.pad(-.45, .45, 0, .09, -.30, .32, "bl_czarna", .02)
    f = g.front(d)
    for r, s, q in ((.385, "neon", .024), (.330, "neon_zolty", .020), (.278, "neon_cyjan", .018)):
        x = [V(r, .16, d + .012), V(r, 1.02, d + .012)] + [V(a, b, d + .012) for a, b in arc(18, r, 1.02)[1:-1]] + [V(-r, 1.02, d + .012), V(-r, .16, d + .012)]
        g.tube(x, q, s, 12, .01)
        for u in (-r, r):
            g.turn(u, .135, d + .012, [(q + .004, 0), (q + .006, .03), (q + .002, .04)], "chrom", 16)
    # okno z płytami
    F.rb(f, -.245, .245, .86, 1.03, 0, .008, "@bl_czarna", .004)
    g.poly([V(a, b, d + .004) for a, b in arc(16, .245, 1.03)], "@bl_czarna", V(0, 0, 1))
    for i in range(7):
        x = -.18 + i * .060
        g.turn(x, 1.00, d + .010, [(.075, 0), (.075, .004), (.028, .005)], "czarny", 26, tuple(F.unit(V(.55, 0, 1)))); g.turn(x + .004, 1.00, d + .016, [(.028, 0), (0, .001)], ("bl_czerwona", "zolty", "bl_mieta", "bl_roz")[i % 4], 16, tuple(F.unit(V(.55, 0, 1))))
    g.tube([V(.17, 1.17, d + .02), V(.05, 1.14, d + .03), V(-.02, 1.08, d + .03)], .007, "chrom", 10, .02)
    # panel wyboru: kartoniki z tytułami i klawisze
    for i in range(2):
        for j in range(6):
            F.rb(f, -.235 + j * .080, -.163 + j * .080, .765 + i * .042, .800 + i * .042, 0, .006, "@papier", .002)
            f.box(-.228 + j * .080, -.185 + j * .080, .786 + i * .042, .790 + i * .042, .006, .0066, "@bl_czerwona", "d"); f.box(-.228 + j * .080, -.176 + j * .080, .775 + i * .042, .778 + i * .042, .006, .0066, "@czarny", "d")
    g.soft_hexa([[[V(x, .665 + y * .06, d + (.075 if y == 0 else .040) * z) for z in (0, 1)] for y in (0, 1)] for x in (-.25, .25)], "@chrom", b=.006)
    for i in range(10):
        g.pad(-.222 + i * .045, -.186 + i * .045, .690, .726, d + .040, d + .072, "bl_biala" if i % 5 else "bl_czerwona", .007)
    # kratka głośnika w słońce, znak pośrodku
    F.rb(f, -.245, .245, .15, .63, 0, .006, "@tk_bordo", .003)
    for i in range(13):
        t = math.pi * (i + .5) / 13
        p, q = V(0, .17, d + .014), V(.60 * math.cos(t), .17 + .60 * math.sin(t), d + .014)
        k = min(1, .235 / max(abs(q[0]), 1e-6), .45 / (q[1] - .17))
        g.tube([p + (q - p) * .16, p + (q - p) * k], .008, "zloto", 8)
    g.turn(0, .17, d + .006, [(.10, 0), (.10, .016), (.07, .024), (0, .026)], "zloto", 28, (0, 0, 1)); g.heart(g.front(d + .033), 0, .17, .035, "bl_czerwona", .001)
    F.rb(f, .285 - .02, .285 + .02, .60, .66, .03, .036, "@chrom", .003)
    for x in (-1, 1):                                                   # boki: listwy i świecące kolumienki
        for y in (.25, .55, .85):
            k = Facade(g, V(x * .42, 0, 0), V(x, 0, 0), 1, 0, 2, "@chrom")
            F.rb(k, -.20, .20, y, y + .02, -.002, .010, "@zloto", .004)
    b = g.front(-d, 0, True)
    F.rb(b, -.32, .32, .15, .95, 0, .008, "@tk_szary", .004); g.vents(b, -.24, .24, .55, .85, 8, .008); g.cord(b, -.25, .35)


@item
def stol_bilardowy(g):
    """Stół bilardowy: zielone sukno, łuzy z siatką, bile w połowie partii i kij."""
    X, Z, w = 1.02, .56, "drewno_mahon"
    for x in (-.78, .78):
        for z in (-.36, .36):
            g.turn(x, 0, z, [(0, 0), (.060, 0), (.066, .02), (.050, .05), (.046, .12), (.066, .30), (.074, .42), (.056, .46), (.066, .50), (.070, .60), (0, .60)], w, 24)
    g.pad(-X + .06, X - .06, .56, .72, -Z + .06, Z - .06, w, .02)
    F.rb(g.front(Z - .06), -.86, .86, .60, .68, -.004, .008, "@drewno_ciemne", .006)
    g.rbox(-X + .05, X - .05, .72, .795, -Z + .05, Z - .05, "tk_zielen", .002)
    P_ = [(-X + .075, -Z + .075), (0, -Z + .055), (X - .075, -Z + .075), (-X + .075, Z - .075), (0, Z - .055), (X - .075, Z - .075)]
    for z in (-1, 1):                                                   # bandy z przerwami na łuzy
        for a, b in ((-X + .15, -.075), (.075, X - .15)):
            c, d = sorted((z * (Z - .085), z * Z)); g.pad(a, b, .745, .855, c, d, w, .016)
            c, d = sorted((z * (Z - .125), z * (Z - .080))); g.pad(a + .012, b - .012, .785, .838, c, d, "tk_zielen", .012)
            for k in range(3):
                x = a + (b - a) * (k + 1) / 4
                g.turn(x, .855, z * (Z - .042), [(.009, 0), (0, .001)], "papier", 4)
    for x in (-1, 1):
        a, b = sorted((x * (X - .085), x * X)); g.pad(a, b, .745, .855, -Z + .15, Z - .15, w, .016)
        a, b = sorted((x * (X - .125), x * (X - .080))); g.pad(a, b, .785, .838, -Z + .162, Z - .162, "tk_zielen", .012)
        g.turn(x * (X - .042), .855, 0, [(.009, 0), (0, .001)], "papier", 4)
    for x, z in P_:                                                     # łuzy: skórzany kołnierz, czarna dziura, siatka
        o = V(np.sign(x), 0, np.sign(z)) * .016 if x else V(0, 0, np.sign(z) * .022)
        q = V(x, 0, z) + o
        g.turn(q[0], .735, q[2], [(.082, 0), (.086, .06), (.084, .118), (.070, .126), (.058, .120), (.056, .066)], "sk_braz", 24)
        g.turn(q[0], .7965, q[2], [(.057, 0), (0, .001)], "czarny", 22)
        for i in range(8):
            t = math.tau * i / 8
            g.tube([V(q[0] + .070 * math.cos(t), .735, q[2] + .070 * math.sin(t)), V(q[0] + .060 * math.cos(t + .4), .68, q[2] + .060 * math.sin(t + .4)), V(q[0] + .025 * math.cos(t + .7), .635, q[2] + .025 * math.sin(t + .7))], .0035, "papier", 6)
        g.ball(q[0], .632, q[2], .028, .014, .028, "papier", 10, 6)
    bl = ["zolty", "bl_niebieska", "bl_czerwona", "tk_lila", "pomarancz", "tk_zielen", "tk_bordo", "czarny"]
    for i, (x, z) in enumerate([(.42, .02), (.50, .08), (.47, -.07), (.60, .15), (.63, -.02), (.55, -.17), (.70, .06), (.36, .17), (.10, -.21), (-.18, .24)]):      # bile, połówki z paskiem
        s = bl[i % 8]
        if i >= 8:
            g.ball(x, .8245, z, .0285, .0285, .0285, "papier", 18, 12); g.turn(x - .0125, .8245, z, [(.0262, 0), (.0290, .0125), (.0262, .025)], s, 18, (1, 0, 0))
        else:
            g.ball(x, .8245, z, .0285, .0285, .0285, s, 18, 12)
        g.turn(x, .8515, z + .004, [(.011, 0), (.007, .0012), (0, .0016)], "papier", 12)
    g.ball(-.45, .8245, -.03, .0285, .0285, .0285, "papier", 18, 12)
    a, b = V(-.98, .905, -.30), V(.24, .868, .33)                         # kij oparty na bandach
    d = b - a
    g.loft([(a + d * t, V(0, r, 0), F.unit(np.cross(d, V(0, 1, 0))) * r) for t, r in ((0, .014), (.32, .012), (.321, .0125), (.36, .0125), (.361, .011), (.97, .0065), (.971, .0068), (1, .0062))], "drewno_jasne", 12)
    g.tube([a + d * .02, a + d * .30], .0148, "czarny", 12); g.tube([a + d * .985, b + d * .002], .0072, "bl_niebieska", 10)
    g.pad(-.62, -.59, .855, .882, .505, .535, "bl_niebieska", .004)        # kreda


@item
def beczka_piwa(g):
    """Stalowy keg z głowicą, kranem i mokrą etykietą."""
    s = "chrom"
    g.turn(0, 0, 0, [(.150, 0), (.172, .004), (.176, .05), (.168, .056), (.168, .075), (.196, .10), (.202, .14), (.194, .15), (.194, .165), (.204, .175), (.204, .30), (.194, .31), (.194, .325), (.204, .335), (.202, .42), (.190, .455), (.150, .485), (.06, .495), (0, .496)], "stal", 40)
    g.turn(0, .455, 0, [(.176, 0), (.178, .10), (.184, .105), (.184, .118), (.176, .122), (.168, .118), (.168, .0)], s, 40)
    for i in range(3):                                                  # uchwyty wycięte w kołnierzu
        t = math.tau * i / 3 + math.pi / 2
        k = Facade(g, V(math.cos(t) * .178, .515, math.sin(t) * .178), V(math.cos(t), 0, math.sin(t)), 1, 0, 1, "@czarny")
        F.rb(k, -.052, .052, -.018, .018, -.004, .004, "@czarny", .010)
    g.turn(0, .49, 0, [(.045, 0), (.045, .012), (.030, .018), (.030, .07), (.040, .074), (.040, .10), (.022, .105), (0, .106)], "zloto", 24)
    g.tube([(.03, .575, 0), (.10, .60, .02), (.155, .60, .04)], .011, "bl_czarna", 10, .02); g.ball(.165, .60, .042, .020, .020, .020, "bl_czerwona", 14, 8)
    g.tube([(0, .555, .035), (0, .555, .16), (0, .52, .205)], .010, s, 12, .02); g.turn(0, .505, .205, [(.013, 0), (.013, .03), (.009, .034), (0, .034)], s, 14)
    g.tube([(0, .56, .11), (0, .62, .12)], .007, s, 10); g.turn(0, .612, .12, [(.012, 0), (.020, .02), (.022, .07), (.014, .082), (0, .084)], "bl_czarna", 16)
    f = g.front(.205)
    n = 9                                                               # etykieta zawinięta na beczce
    for i in range(n):
        a, b = [math.radians(-38 + 76 * k / n) for k in (i, i + 1)]
        q = [V(math.sin(t) * .2055, y, math.cos(t) * .2055) for t, y in ((a, .185), (b, .185), (b, .290), (a, .290))]
        g.poly(q, "@zolty", V(math.sin((a + b) / 2), 0, math.cos((a + b) / 2)))
        for y0, y1, c in ((.190, .198, "bl_czerwona"), (.277, .285, "bl_czerwona")):
            g.poly([V(math.sin(t) * .2062, y, math.cos(t) * .2062) for t, y in ((a, y0), (b, y0), (b, y1), (a, y1))], "@" + c, V(math.sin((a + b) / 2), 0, math.cos((a + b) / 2)))
    k = g.front(.2065)                                                  # kufel na etykiecie
    F.rb(k, -.026, .018, .210, .252, -.002, .003, "@pomarancz", .004); F.rb(k, -.031, .023, .247, .266, -.002, .004, "@papier", .006); g.tube([(.018, .245, .2085), (.036, .240, .205), (.034, .220, .205), (.018, .217, .2085)], .003, "pomarancz", 7)


@item
def hoker_barowy(g):
    """Barowy stołek: chrom, czarna skóra i pęknięcie zaklejone taśmą."""
    g.turn(0, 0, 0, [(0, 0), (.21, 0), (.222, .008), (.214, .022), (.10, .042), (.034, .06), (.026, .09), (.026, .42), (.034, .425), (.034, .45), (.020, .455), (.020, .70), (0, .70)], "chrom", 34)
    g.tube([(.155 * math.cos(math.tau * i / 28), .29, .155 * math.sin(math.tau * i / 28)) for i in range(29)], .010, "chrom", 10, 1e-5)
    for i in range(3):
        t = math.tau * i / 3 + .5
        g.tube([(.024 * math.cos(t), .30, .024 * math.sin(t)), (.155 * math.cos(t), .29, .155 * math.sin(t))], .008, "chrom", 8)
    g.turn(0, .685, 0, [(0, 0), (.15, 0), (.186, .012), (.190, .026), (.186, .036)], "chrom", 32)
    g.turn(0, .715, 0, [(.180, 0), (.194, .014), (.196, .045), (.182, .072), (.14, .086), (.05, .082), (0, .080)], "sk_czarna", 36)
    g.tube([(.187 * math.cos(math.tau * i / 30), .784, .187 * math.sin(math.tau * i / 30)) for i in range(31)], .0045, "bl_czerwona", 7, 1e-5)
    g.turn(0, .794, 0, [(.014, 0), (.012, .007), (0, .010)], "bl_czerwona", 14)
    for i in range(6):                                                  # pikowanie
        t = math.tau * i / 6
        g.tube([(.02 * math.cos(t), .798, .02 * math.sin(t)), (.10 * math.cos(t), .8025, .10 * math.sin(t)), (.165 * math.cos(t), .793, .165 * math.sin(t))], .0028, "bl_czerwona", 6)
    a = .9
    for t, r in ((a, 0), (a + 1.5, .004)):
        u, v = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t))
        c = V(.075, .8055 + r * .4, .06)
        g.soft_hexa([[[c + u * x * .055 + v * z * .016 + V(0, y * .003, 0) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)], "@stal", b=.001)
    g.tube([(.02, .672, .0), (.13, .664, .10)], .006, "chrom", 8); g.ball(.135, .664, .104, .013, .010, .013, "czarny", 10, 6)


@item
def konsola_dj(g):
    """Stanowisko didżeja: dwa gramofony, mikser, słuchawki i laptop z naklejkami."""
    X, Z, y = .78, .32, .92
    for a, b, c, d in ((-X, -X + .05, -Z, Z), (X - .05, X, -Z, Z)):
        g.pad(a, b, 0, y - .03, c, d, "bl_czarna", .012)
    g.rbox(-X + .04, X - .04, .10, y - .04, Z - .05, Z - .02, "bl_czarna", .006); g.rbox(-X + .04, X - .04, .42, .45, -Z + .03, Z - .05, "bl_czarna", .005)
    f = g.front(Z - .02)
    for i in range(16):                                                 # świecący korektor na froncie
        h = [3, 5, 7, 6, 8, 5, 4, 6, 8, 7, 5, 6, 4, 5, 3, 2][i]
        for j in range(h):
            F.rb(f, -.665 + i * .084, -.605 + i * .084, .17 + j * .078, .228 + j * .078, 0, .010, "@" + ("neon_cyjan" if j < 4 else "neon_fiolet" if j < 6 else "neon"), .004)
    g.pad(-X - .02, X + .02, y - .045, y, -Z - .02, Z + .02, "bl_czarna", .014)
    for x in (-.50, .50):                                               # gramofony, przodem do didżeja (-Z)
        g.pad(x - .225, x + .225, y, y + .075, -.20, .19, "stal", .016)
        c = V(x - .03, y + .075, .0)
        g.turn(*c, [(.165, 0), (.166, .012), (.160, .018), (0, .018)], "chrom", 40); g.turn(c[0], c[1] + .018, c[2], [(.155, 0), (.155, .003), (.056, .0035)], "czarny", 40)
        for r in (.078, .10, .122, .142):
            g.turn(c[0], c[1] + .0215, c[2], [(r, 0), (r + .0012, .0006), (r + .0024, 0)], "sk_czarna", 40)
        g.turn(c[0], c[1] + .0214, c[2], [(.056, 0), (0, .0005)], "bl_czerwona" if x < 0 else "zolty", 26); g.turn(c[0], c[1] + .021, c[2], [(.004, 0), (.004, .012), (0, .013)], "chrom", 8)
        g.turn(x + .175, y + .075, .13, [(.030, 0), (.030, .016), (.018, .020), (.018, .036), (0, .037)], "chrom", 20); g.tube([(x + .175, y + .108, .15), (x + .175, y + .108, -.02), (x + .09, y + .102, -.085)], .0055, "chrom", 8, .03); g.rbox(x + .066, x + .100, y + .096, y + .108, -.105, -.080, "czarny", .003)
        F.rb(Facade(g, V(x + .185, y + .075, -.10), V(0, 1, 0), 1, 0, 1, "@czarny"), -.012, .012, -.055, .055, 0, .002, "@czarny", .001); g.pad(x + .171, x + .199, y + .077, y + .090, -.115, -.098, "bl_biala", .003)
        g.turn(x - .195, y + .075, -.165, [(.020, 0), (.019, .010), (0, .012)], "neon_zolty", 14)
    g.pad(-.20, .20, y, y + .085, -.20, .19, "bl_czarna", .012)            # mikser
    top = y + .085
    for i in range(4):
        x = -.15 + i * .10
        for j in range(3):
            g.turn(x, top, .14 - j * .055, [(.013, 0), (.012, .016), (.008, .018), (0, .018)], ("bl_biala", "bl_mieta", "bl_roz", "zolty")[i], 14); g.rbox(x - .0012, x + .0012, top + .017, top + .020, .14 - j * .055 - .012, .14 - j * .055, "czarny", .0004)
        g.rbox(x - .003, x + .003, top, top + .002, -.13, -.005, "czarny", .0005); z = -.10 + (i * 37 % 7) * .012; g.pad(x - .014, x + .014, top + .001, top + .016, z - .008, z + .008, "bl_biala", .003)
        for j in range(5):
            g.rbox(x + .026, x + .034, top, top + .003, -.12 + j * .022, -.106 + j * .022, "tk_zielen" if j < 3 else "neon_zolty" if j < 4 else "neon", .001)
    g.rbox(-.06, .06, top, top + .002, -.172, -.166, "tk_szary", .0005); g.pad(-.012, .012, top + .001, top + .016, -.178, -.160, "bl_czerwona", .003)
    # laptop na stojaku
    for x in (-.12, .12):
        g.tube([(x, y + .02, .235), (x, y + .23, .235), (x, y + .25, .13)], .007, "chrom", 8, .02)
    g.pad(-.17, .17, y + .245, y + .262, .06, .28, "stal", .006); g.soft_hexa([[[V(x, y + .262 + v * .215, .275 + v * .055 + d) for d in (0, .010)] for v in (0, 1)] for x in (-.17, .17)], "@stal", b=.004)
    n = F.unit(V(0, .055, -.215)); 
    g.poly([V(x, y + .262 + v * .215, .275 + v * .055 - .0015) for x, v in ((-.158, .07), (.158, .07), (.158, .94), (-.158, .94))], "@ekran", n)
    for i in range(12):
        h = .03 + .05 * abs(math.sin(i * 1.7))
        g.poly([V(x, y + .262 + v * .215, .275 + v * .055 - .003) for x, v in ((-.140 + i * .024, .45 - h * 3), (-.124 + i * .024, .45 - h * 3), (-.124 + i * .024, .45 + h * 3), (-.140 + i * .024, .45 + h * 3))], "@neon_cyjan", n)
    k = Facade(g, V(0, y + .37, .3135), V(0, -.25, 1), 1, 0, 1, "@bl_roz")
    g.heart(k, -.06, .01, .030, "bl_roz", .0015); F.rb(k, .03, .11, -.03, .02, 0, .002, "@zolty", .004); g.turn(*k.P(.02, .05, 0), [(.018, 0), (0, .002)], "bl_mieta", 14, tuple(k.n))
    # słuchawki przewieszone przez róg
    h = V(-.72, y + .01, -.10)
    g.curve([h + V(.0, .03, -.075), h + V(.0, .13, -.055), h + V(0, .165, 0), h + V(0, .13, .055), h + V(0, .03, .075)], .009, "bl_czarna", 10, 6)
    for z in (-1, 1):
        g.turn(*(h + V(0, .035, z * .072)), [(0, 0), (.036, 0), (.040, .010), (.036, .028), (0, .030)], "bl_czerwona", 20, (0, 0, z)); g.turn(*(h + V(0, .035, z * .070)), [(.036, 0), (.038, .012), (.022, .016), (0, .012)], "sk_czarna", 20, (0, 0, -z))
    g.curve([h + V(.01, .02, .10), h + V(.08, .005, .06), h + V(.05, .006, -.06), h + V(.18, .006, -.12)], .003, "czarny", 6)


@item
def kolumna_klubowa(g):
    """Kolumna wielkości lodówki. Sąsiedzi znają ją po imieniu."""
    g.pad(-.32, .32, .05, 1.50, -.27, .25, "bl_czarna", .018)
    for x in (-.26, .26):
        for z in (-.21, .19):
            g.turn(x - .014, .030, z, [(0, 0), (.030, 0), (.030, .026), (0, .026)], "guma", 14, (1, 0, 0)); g.rbox(x - .022, x + .022, .04, .06, z - .022, z + .022, "stal", .003)
    f = g.front(.25)
    F.rb(f, -.29, .29, .08, 1.47, -.004, .006, "@guma", .006)
    for y, r, glow, cone in ((.40, .255, "neon_fiolet", "tk_szary"), (.945, .195, "neon", "zolty")):      # wystający kosz, świecący pierścień, zawieszenie, głęboka membrana, kopułka
        k = r * .20; c = f.P(0, y, .006 + k)
        F.lathe(g, f.P(0, y, .006), f.n, [(r + .020, 0), (r + .018, .010), (r + .004, .012)], "@" + glow, 48); F.lathe(g, f.P(0, y, .006), f.n, [(r + .004, .004), (r, k)], "@chrom", 48)
        F.lathe(g, c, f.n, [(r, 0), (r, .010), (r - .008, .016), (r * .90, .016), (r * .885, .004)], "@chrom", 48)
        F.lathe(g, c, f.n, [(r * .885, .004), (r * .85, .020), (r * .79, .024), (r * .73, .018), (r * .70, .002)], "@bl_czarna", 48)
        F.lathe(g, c, f.n, [(r * .70, .002), (r * .48, -k * .5), (r * .28, -k * .95)], "@" + cone, 48)
        for q in (.60, .50, .40):
            F.lathe(g, c, f.n, [(r * q, -k * (.70 - q) / .42 + .003), (r * (q - .016), -k * (.716 - q) / .42 + .003)], "@bl_czarna", 40)
        F.lathe(g, c, f.n, [(r * .30, -k * .95), (r * .28, -k * .5), (r * .20, -k * .12), (r * .09, 0), (0, .002)], "@chrom" if y > .6 else "@bl_czarna", 32)
        for i in range(8):
            t = math.tau * i / 8 + .2
            F.lathe(g, f.P(r * .945 * math.cos(t), y + r * .945 * math.sin(t), .006 + k + .016), f.n, [(.011, 0), (.010, .005), (.005, .006), (.004, .002), (0, .002)], "@czarny", 10)
    for q in ((-.255, .255, 1.402, 1.425), (-.255, .255, 1.185, 1.208), (-.255, -.232, 1.208, 1.402), (.232, .255, 1.208, 1.402)):         # tuba wysokotonowa: rama i trzy stopnie w głąb
        F.rb(f, *q, .004, .060, "@chrom", .006)
    T_ = [(.232, .097, .054), (.155, .062, .036), (.085, .038, .018), (.050, .026, .007)]
    for (x0, y0, d0), (x1, y1, d1), sl in zip(T_, T_[1:], ("tk_szary", "bl_czarna", "czarny")):
        P0, P1 = ([(-x, 1.305 - y), (x, 1.305 - y), (x, 1.305 + y), (-x, 1.305 + y)] for x, y in ((x0, y0), (x1, y1)))
        for i in range(4):
            k = (i + 1) % 4; g.poly([f.P(*P0[i], d0), f.P(*P0[k], d0), f.P(*P1[k], d1), f.P(*P1[i], d1)], "@" + sl, f.n)
    f.quad(-.050, .050, 1.279, 1.331, .0075, "@neon")
    F.rb(f, -.075, .075, .650, .690, .010, .020, "@bl_czerwona", .004); [F.rb(f, -.055 + i * .024, -.041 + i * .024, .660, .680, .019, .022, "@bl_biala", .001) for i in range(5)]
    for x in (-1, 1):
        k = Facade(g, V(x * .32, 0, 0), V(x, 0, 0), 1, 0, 2, "@czarny")
        F.rb(k, -.09, .09, 1.02, 1.12, -.002, .004, "@czarny", .010); g.tube([k.P(-.075, 1.07, .010), k.P(.075, 1.07, .010)], .012, "stal", 10)
    for x in (-.31, .31):                                                # stalowe narożniki
        for z in (-.26, .24):
            for y in (.06, 1.45):
                g.pad(x - .022, x + .022, y - .004, y + .054, z - .022, z + .022, "stal", .008)
    b = g.front(-.27, 0, True)
    F.rb(b, -.12, .12, .30, .50, 0, .006, "@stal", .004)
    for i in range(2):
        g.turn(*b.P(-.05 + i * .10, .42, .006), [(.022, 0), (.022, .008), (.014, .008), (.014, .002)], "czarny", 16, (0, 0, -1)); g.knob(b, -.05 + i * .10, .34, .006, "bl_czerwona", .010)
    g.curve([b.P(-.05, .42, .01), b.P(-.06, .36, .06), b.P(-.12, .18, .05), b.P(-.22, .10, .03), b.P(-.12, .07, .03)], .006, "czarny", 8)
    g.turn(.14, 1.50, .05, [(0, 0), (.030, 0), (.036, .008), (.040, .12), (.036, .12), (.034, .02), (0, .018)], "szyba", 20); g.turn(.14, 1.512, .05, [(0, 0), (.031, 0), (.034, .055), (0, .057)], "neon_zolty", 18)      # zostawione piwo


@item
def fliper(g):
    """Fliper "Turbo Kanapa": pochyły stół pod szkłem, odbijacze, łapki i wyświetlacz."""
    w = .30
    for x in (-w + .045, w - .045):
        for z, h in ((-.52, .74), (.56, .62)):
            g.tube([(x, .05, z), (x, h, z)], .017, "chrom", 12); g.turn(x, 0, z, [(0, 0), (.030, 0), (.032, .01), (.012, .02), (.012, .06)], "guma", 14)
    Y = lambda z: .93 - (z + .62) / 1.28 * .14                            # góra skrzyni opada do gracza (+Z)
    def slab(x0, x1, z0, z1, a, b, s, r=.010):
        g.soft_hexa([[[V(x, (Y(z) + (b if k else 0)) if k else (Y(z) + a), z) for z in (z0, z1)] for k in (0, 1)] for x in (x0, x1)], "@" + s, b=r)
    slab(-w, w, -.62, .66, -.27, -.045, "bl_niebieska")
    for x in (-1, 1):
        a, b = sorted((x * w, x * (w - .035))); slab(a, b, -.62, .66, -.06, .012, "bl_niebieska", .006); slab(a - .003, b + .003, -.62, .66, .010, .020, "chrom", .003)
    slab(-w, w, .625, .675, -.06, .022, "chrom", .008)
    slab(-w + .035, w - .035, -.60, .63, -.046, -.040, "tk_granat", .001)
    q = lambda x, z, d=0: V(x, Y(z) - .040 + d, z)
    nn = F.unit(V(0, 1, .14 / 1.28))
    def disc(x, z, r, h, s, cap=None):
        g.turn(*q(x, z), [(r, 0), (r, h * .55), (r * 1.18, h * .6), (r * 1.18, h), (r * .8, h * 1.12), (0, h * 1.14)], s, 22, tuple(nn))
        if cap:
            g.turn(*(q(x, z) + nn * h * 1.15), [(r * .62, 0), (0, .001)], cap, 18, tuple(nn))
    disc(-.09, -.30, .042, .036, "bl_czerwona", "zolty"); disc(.08, -.36, .042, .036, "zolty", "bl_czerwona"); disc(.02, -.20, .042, .036, "bl_mieta", "papier")
    for i in range(9):                                                  # tor świateł i trójkąty
        t = i / 8
        g.turn(*q(-.13 + .26 * t, .12 + .05 * math.sin(math.pi * t), .0005), [(.011, 0), (0, .0008)], ("neon", "neon_zolty", "neon_cyjan")[i % 3], 12, tuple(nn))
    for x in (-1, 1):
        g.poly([q(x * .20, .10, .001), q(x * .20, .30, .001), q(x * .13, .34, .001)], "@pomarancz", nn)
        g.tube([q(x * .205, .08, .012), q(x * .205, .30, .012), q(x * .125, .37, .012)], .006, "papier", 8, .01)
        g.loft([(q(x * .125, .385, .012), V(0, .010, 0), V(0, 0, .014)), (q(x * .035, .432, .012), V(0, .009, 0), V(0, 0, .008))], "bl_czerwona", 12)       # łapki
        for z in (-.05, .02):
            g.turn(*q(x * .19, z), [(.010, 0), (.010, .022), (.013, .024), (0, .028)], "bl_roz", 12, tuple(nn))
    g.curve([q(-.21, .02, .012), q(-.215, -.30, .02), q(-.10, -.53, .035), (q(.10, -.53, .035)), q(.18, -.40, .030), q(.16, -.10, .018)], .007, "chrom", 8, 6); g.curve([q(-.185, .02, .012), q(-.19, -.30, .02), q(-.09, -.50, .035), (q(.09, -.50, .035)), q(.155, -.40, .030), q(.135, -.10, .018)], .005, "chrom", 8, 6)
    # mała kanapa jako nagroda w środku stołu
    c = q(0, -.05)
    g.pad(-.055, .055, c[1], c[1] + .020, c[2] - .022, c[2] + .026, "tk_roz", .008); g.pad(-.055, .055, c[1] + .010, c[1] + .046, c[2] - .030, c[2] - .012, "tk_roz", .007)
    for x in (-1, 1):
        g.pad(*sorted((x * .050, x * .068)), c[1], c[1] + .030, c[2] - .026, c[2] + .026, "tk_roz", .006)
    g.ball(*q(.215, .42, .012), .012, .012, .012, "chrom", 14, 8); g.rbox(.195, .199, Y(.2) - .045, Y(.2) - .02, -.10, .56, "chrom", .001)
    g.poly([V(-w + .036, Y(-.6) + .012, -.60), V(w - .036, Y(-.6) + .012, -.60), V(w - .036, Y(.62) + .012, .62), V(-w + .036, Y(.62) + .012, .62)], "@szyba", nn)
    # front: moneta, sprężyna, guziki po bokach
    f = g.front(.66)
    F.rb(f, -.13, .13, .54, .70, -.004, .010, "@bl_czarna", .006)
    for x in (-.06, .06):
        F.rb(f, x - .035, x + .035, .57, .67, .008, .016, "@chrom", .004); f.box(x - .003, x + .003, .62, .655, .016, .018, "@czarny", "d"); F.rb(f, x - .016, x + .016, .582, .606, .014, .022, "@neon", .003)
    g.turn(.225, .70, .672, [(.020, 0), (.018, .010), (.007, .014), (.007, .055), (.018, .060), (.020, .075), (0, .080)], "chrom", 16, (0, 0, 1))
    for x in (-1, 1):
        g.turn(x * w, .735, .55, [(.020, 0), (.020, .006), (.013, .010), (.013, .020), (0, .022)], "bl_czerwona", 16, (x, 0, 0))
        k = Facade(g, V(x * w, 0, 0), V(x, 0, 0), 1, 0, 2, "@zolty")
        s_ = k.u[2]
        for i, c_ in enumerate(("zolty", "bl_czerwona", "papier")):             # pasy pędu na boku
            z0, z1 = -.50 + i * .05, .42 - i * .10
            g.poly([k.P(s_ * z0, .80 - i * .045, .002), k.P(s_ * z1, .755 - i * .045, .002), k.P(s_ * z1, .725 - i * .045, .002), k.P(s_ * z0, .77 - i * .045, .002)], "@" + c_, k.n)
    # głowica
    g.pad(-w - .03, w + .03, .90, 1.62, -.68, -.46, "bl_niebieska", .02)
    h = g.front(-.46)
    F.rb(h, -.29, .29, .96, 1.58, 0, .010, "@chrom", .006); F.rb(h, -.27, .27, 1.15, 1.56, .006, .012, "@neon_fiolet", .004)
    for i in range(9):                                                  # promienie i wielka kanapa z ogniem
        t = math.pi * (i + .5) / 9
        a, b = .055, .27
        g.poly([h.P(.02 * math.cos(t), 1.20, .013), h.P(min(max(.42 * math.cos(t - .09), -.265), .265), min(1.20 + .42 * math.sin(t - .09), 1.555), .013), h.P(min(max(.42 * math.cos(t + .09), -.265), .265), min(1.20 + .42 * math.sin(t + .09), 1.555), .013)], "@neon_zolty", h.n)
    F.rb(h, -.15, .15, 1.22, 1.30, .013, .026, "@bl_czerwona", .010); F.rb(h, -.14, .14, 1.28, 1.40, .013, .020, "@bl_czerwona", .014)
    for x in (-1, 1):
        F.rb(h, *sorted((x * .13, x * .185)), 1.21, 1.35, .013, .030, "@bl_czerwona", .012); F.rb(h, *sorted((x * .10, x * .13)), 1.18, 1.22, .013, .022, "@zolty", .004)
    F.rb(h, -.27, .27, .985, 1.13, .006, .012, "@ekran", .004)
    seg = {"9": "abcfgd", "2": "abged", "0": "abcdef"}
    for i, n in enumerate("99990"):                                      # wynik na segmentach
        o = -.205 + i * .086
        for s_, (a, b, c, d) in {"a": (.004, .046, 1.098, 1.106), "g": (.004, .046, 1.056, 1.064), "d": (.004, .046, 1.014, 1.022), "f": (0, .008, 1.062, 1.104), "b": (.042, .050, 1.062, 1.104), "e": (0, .008, 1.016, 1.058), "c": (.042, .050, 1.016, 1.058)}.items():
            if s_ in seg[n]:
                h.box(o + a, o + b, c, d, .012, .014, "@neon", "d")
    g.turn(0, 1.62, -.57, [(.05, 0), (.05, .012), (.042, .016), (.044, .05), (.030, .085), (0, .10)], "neon", 20)
    b = g.front(-.68, 0, True)
    g.vents(b, -.2, .2, 1.30, 1.50, 6); g.cord(b, -.15, 1.05)


@item
def loza_vip(g):
    """Półokrągła loża z fioletowego weluru, głęboko pikowana, z wiaderkiem na szampana."""
    s = "tk_fiolet"
    R0, R1 = .44, .98
    A0, A1, n = math.radians(200), math.radians(340), 9                      # łuk za plecami, otwarcie do +Z
    C = V(0, 0, .52)
    P_ = lambda r, t, y: C + V(r * math.cos(t), y, r * math.sin(t))
    for i in range(n):
        a, b = [A0 + (A1 - A0) * (i + k) / n for k in (.012, .988)]
        g.soft_hexa([[[P_(r, t, y) for r in (R0 + .015, R1 - .02)] for y in (.05, .27)] for t in (a, b)], "@bl_czarna", b=.004)
        m = (a + b) / 2                                                  # siedzisko i oparcie: osobne poduszki
        rg = []
        for k, q in ((0, .55), (.06, .85), (.18, .98), (.5, 1), (.82, .98), (.94, .85), (1, .55)):
            t = a + (b - a) * k
            d = V(math.cos(t), 0, math.sin(t))
            rg.append((P_((R0 + R1) / 2 - .05, t, .345), d * (R1 - R0 - .06) / 2 * q, V(0, .095 * q, 0)))
        g.loft(rg, s, 22)
        rg = []
        for k, q in ((0, .6), (.08, .88), (.25, 1), (.5, 1.03), (.75, 1), (.92, .88), (1, .6)):
            t = a + (b - a) * k
            d = V(math.cos(t), 0, math.sin(t))
            rg.append((P_(R1 - .065, t, .655) + d * .0, d * .085 * q, V(0, .30 * q ** .5, 0) + d * .035))
        g.loft(rg, s, 22)
        for y in (.55, .74):
            d = V(math.cos(m), 0, math.sin(m))
            g.turn(*(P_(R1 - .160, m, y) + d * (.012 if y > .6 else 0)), [(.016, 0), (.012, .008), (0, .010)], "zloto", 12, tuple(-d))
    for y, r, q in ((.045, R0 + .02, .010), (.045, R1 - .01, .010), (.93, R1 - .03, .013)):
        g.tube([P_(r, A0 + (A1 - A0) * i / 24, y) for i in range(25)], q, "zloto", 10, 1e-5)
    for t in [A0 + (A1 - A0) * k for k in (.04, .35, .65, .96)]:
        for r in (R0 + .06, R1 - .07):
            p = P_(r, t, 0); g.turn(p[0], 0, p[2], [(0, 0), (.018, 0), (.024, .06), (0, .06)], "zloto", 14)
    g.pad(-.60, -.34, .43, .66, .02, .13, "tk_musztarda", .05, .03); g.pad(.40, .63, .43, .64, .05, .15, "bl_roz", .05, .03)
    p = P_(.68, math.radians(275), .43)                                    # wiaderko z butelką
    g.turn(p[0], p[1], p[2], [(0, 0), (.065, 0), (.070, .01), (.088, .16), (.094, .165), (.088, .17), (.080, .155), (.064, .02)], "chrom", 26)
    for i in range(7):
        t = math.tau * i / 7
        g.pad(p[0] + .045 * math.cos(t) - .017, p[0] + .045 * math.cos(t) + .017, p[1] + .130, p[1] + .162, p[2] + .045 * math.sin(t) - .017, p[2] + .045 * math.sin(t) + .017, "bl_biala", .006)
    g.turn(p[0] + .015, p[1] + .05, p[2], [(0, 0), (.034, .0), (.036, .15), (.014, .22), (.013, .27), (0, .27)], "tk_zielen", 18, (.18, 1, .05)); g.turn(p[0] + .055, p[1] + .275, p[2] + .012, [(.0165, 0), (.0165, .045), (0, .052)], "zloto", 14, (.18, 1, .05))


# --- magazyn w porcie ---
def crate(g, w, h, d, wood="drewno_jasne", frame="drewno_ciemne", n=5, y0=.09, brace=True, skip=()):
    """Skrzynia z desek ze szparami: w, d - połówki, na płozach. Zwraca fronty ścian (przód, tył, prawy, lewy)."""
    r = random.Random(int(w * 1000 + h * 77))
    g.rbox(-w + .02, w - .02, y0 + .01, h - .012, -d + .02, d - .02, "czarny", .004)
    for z in (-d * .62, d * .62):
        g.pad(-w, w, 0, y0 + .005, z - .045, z + .045, frame, .010)
    fs = [g.front(d - .02), g.front(-d + .02, 0, True), Facade(g, V(w - .02, 0, 0), V(1, 0, 0), 1, 0, 2, "@" + wood), Facade(g, V(-w + .02, 0, 0), V(-1, 0, 0), 1, 0, 2, "@" + wood)]
    ph = (h - y0) / n
    for q, f in enumerate(fs):
        W = (w if q < 2 else d - .021)
        for i in range(n):
            if (q, i) in skip:
                continue
            e = r.uniform(-.004, .004)
            F.rb(f, -W, W, y0 + ph * i + .005, y0 + ph * (i + 1) - .005, 0, .022 + e * .5, "@" + wood, .007)
        for a in (-W + .045, W - .045):
            F.rb(f, a - .045, a + .045, y0, h - .004, .018, .042, "@" + frame, .008)
            for i in range(n):
                for o in (-.018, .018):
                    F.lathe(g, f.P(a + o, y0 + ph * (i + .5), .042), f.n, [(.007, 0), (.005, .002), (0, .003)], "@stal", 8)
        if brace and q < 2:
            u0, u1, v0, v1 = -W + .10, W - .10, y0 + .03, h - .04
            t = math.atan2(v1 - v0, u1 - u0) * (1 if q else -1)
            m, a, b = f.P(0, (v0 + v1) / 2, .018), f.u * math.cos(t) + V(0, math.sin(t), 0), -f.u * math.sin(t) + V(0, math.cos(t), 0)
            L = math.hypot(u1 - u0, v1 - v0) / 2 - .03
            g.soft_hexa([[[m + a * i * L + b * j * .042 + f.n * c for c in (0, .018)] for j in (-1, 1)] for i in (-1, 1)], "@" + frame, b=.005)
    m = max(3, round(2 * w / .17))
    for i in range(m):                                                  # wieko
        x = -w + 2 * w * i / m
        g.rbox(x + .004, x + 2 * w / m - .004, h - .014, h + .010, -d - .012, d + .012, wood, .006)
    for z in (-d + .06, d - .06):
        g.pad(-w - .006, w + .006, h + .006, h + .030, z - .042, z + .042, frame, .008)
    return fs


@item
def skrzynia_ciekaca(g):
    """Skrzynia, z której coś kapie. Zielone. Podobno wilgoć."""
    f = crate(g, .46, .78, .36, brace=False)
    r = random.Random(5)
    for q, us in ((0, (-.31, -.255, .315)), (2, (-.18, .02, .20)), (3, (-.10, .14)), (1, (-.2, .22))):
        for u in us:                                                    # zacieki: nabrzmiała kropla u dołu
            y, L = r.choice((.36, .50, .64)), r.uniform(.12, .30)
            d = .026
            K.tube(g, [f[q].P(u, y + .012, d - .006), f[q].P(u, y - .012, d + .004), f[q].P(u + .003, y - L * .35, d + .002), f[q].P(u + .004, y - L * .8, d + .002), f[q].P(u + .004, y - L, d + .006), f[q].P(u + .004, y - L - .026, d + .002)], [.010, .034, .019, .013, .022, .004], "sluz", 12, 4)
    k = f[0]; F.rb(k, -.21, .21, .640, .735, .020, .030, "@czarny", .010)               # szpara, przez którą coś patrzy
    for u, r in ((-.085, .036), (.010, .030), (.098, .040)):
        c = k.P(u, .688, .030); g.ball(*c, r, r, .016, "bl_biala", 18, 10); g.ball(*(c + k.u * .008 + V(0, -.004, 0) + k.n * .012), r * .48, r * .52, .008, "czarny", 14, 8); g.ball(*(c + k.u * .016 + V(0, .008, 0) + k.n * .019), .005, .005, .003, "bl_biala", 8, 6)
    K.tube(g, [k.P(.17, .665, .02), k.P(.215, .640, .075), k.P(.260, .560, .085), k.P(.270, .450, .070), k.P(.300, .370, .075), k.P(.345, .375, .085), k.P(.340, .420, .085), k.P(.315, .412, .083)], [.030, .032, .029, .025, .021, .016, .011, .006], "sluz", 14, 6)     # macka
    for i in range(7):
        g.ball(*k.P(.248 + .004 * i, .600 - i * .034, .108 - .003 * i), .011 - .0006 * i, .013 - .0008 * i, .008, "pistacja", 9, 6)
    for x, z, a in ((-.10, .10, .11), (.16, -.12, .08)):                  # przecieka też przez wieko
        g.turn(x, .788, z, [(0, 0), (a, 0), (a * .95, .009), (a * .55, .015), (0, .017)], "sluz", 24)
        g.ball(x + .02, .806, z, .016, .010, .016, "bl_mieta", 12, 6)
    g.tube([(-.485, .60, -.30), (-.485, .60, .30)], .012, "sznur", 10); F.rb(f[0], -.20, .20, .272, .548, .020, .044, "@drewno_jasne", .004); g.decal_on(f[0], 0, .195, .43, .43, 2, .04, .047, "port")


@item
def skrzynia_tykajaca(g):
    """Metalowe okucia, plomba i cykanie. To na pewno zegar."""
    f = crate(g, .40, .58, .30, "tk_oliwka", "tk_szary", 4, brace=False)
    for x in (-.20, .20):                                               # stalowe taśmy dookoła
        for q in ((0, 1), (1, -1)):
            F.rb(f[q[0]], x - .022, x + .022, .085, .585, .020, .030, "@stal", .003)
        g.rbox(x - .022, x + .022, .610 - .006, .616, -.345, .345, "stal", .003)
        g.pad(x - .034, x + .034, .608, .628, .10, .17, "chrom", .006)
    for sg, q in ((1, 2), (-1, 3)):                                     # uchwyty z liny
        k = f[q]
        for a in (-.09, .09):
            F.rb(k, a - .025, a + .025, .36, .42, .018, .036, "@tk_szary", .006)
        g.curve([k.P(-.09, .39, .036), k.P(-.075, .33, .075), k.P(.075, .33, .075), k.P(.09, .39, .036)], .012, "sznur", 10)
    # budzik wystający z dziury w wieku
    g.turn(.05, .612, .0, [(0, 0), (.115, 0), (.120, .008), (.110, .012), (0, .012)], "czarny", 28)
    c = V(.05, .665, .0)
    g.turn(c[0], c[1], c[2] - .035, [(0, 0), (.080, 0), (.088, .010), (.088, .060), (.080, .070), (.076, .064), (0, .064)], "bl_czerwona", 32, (0, 0, 1))
    g.turn(c[0], c[1], c[2] + .030, [(.075, 0), (0, .001)], "papier", 28, (0, 0, 1))
    k = g.front(c[2] + .032)
    for i in range(12):
        t = math.tau * i / 12
        k.box(c[0] + .064 * math.sin(t) - .003, c[0] + .064 * math.sin(t) + .003, c[1] + .064 * math.cos(t) - .003, c[1] + .064 * math.cos(t) + .003, 0, .002, "@czarny", "d")
    g.tube([(c[0], c[1], c[2] + .036), (c[0] - .030, c[1] + .028, c[2] + .036)], .0045, "czarny", 8); g.tube([(c[0], c[1], c[2] + .037), (c[0] + .012, c[1] + .054, c[2] + .037)], .0035, "czarny", 8)
    for sx in (-1, 1):                                                  # dzwonki, młoteczek
        g.turn(c[0] + sx * .052, c[1] + .080, c[2], [(.036, 0), (.034, .016), (.018, .030), (0, .034)], "zloto", 20, (sx * .55, 1, 0))
        g.curve([(c[0] + sx * .06, .612, -.05), (c[0] + sx * .12, .66, -.12), (c[0] + sx * .20, .618, -.16), (c[0] + sx * .30, .616, -.10)], .006, "bl_czerwona" if sx < 0 else "bl_niebieska", 8)
    g.tube([(c[0], c[1] + .08, c[2]), (c[0], c[1] + .125, c[2])], .005, "stal", 8); g.ball(c[0], c[1] + .128, c[2], .014, .010, .010, "stal", 12, 6)
    g.decal_on(f[0], 0, .15, .36, .36, 3, -.04, .045, "port")
    for i, (y, z) in enumerate(((.640, -.13), (.640, -.186), (.686, -.158))):              # „świeczki urodzinowe”
        g.turn(-.13, y, z, [(0, 0), (.027, 0), (.029, .004), (.029, .276), (.027, .280), (0, .280)], "bl_czerwona", 20, (1, 0, 0)); g.turn(-.128 + .278, y, z, [(.022, 0), (0, .001)], "tk_krem", 16, (1, 0, 0)); K.tube(g, [(.148, y, z), (.185, y + .012, z + .01), (.205, y + .05, z), (.185, y + .085 + .012 * i, z + .02)], .0042, "sznur", 7)
    for x in (-.07, .08):
        K.tube(g, [(x, .660 + .062 * math.sin(t), -.158 + .066 * math.cos(t)) for t in (math.tau * i / 14 for i in range(15))], .0085, "bl_czarna", 7, 1, None, False)


@item
def skrzynia_szczekajaca(g):
    """Skrzynia z otworami. Z jednego wystaje ogon, a w misce jest woda. Nie szczeka."""
    f = crate(g, .50, .72, .38, "tk_musztarda", "drewno_jasne", 5, brace=False)
    for q, pts in ((0, ((-.30, .60), (-.18, .60), (-.06, .60), (.06, .60), (.18, .60), (.30, .60))), (1, ((-.24, .60), (-.12, .60), (0, .60), (.12, .60), (.24, .60))), (3, ((-.14, .60), (0, .60), (.14, .60)))):
        for u, v in pts:                                                # otwory do oddychania
            F.lathe(g, f[q].P(u, v, .021), f[q].n, [(.030, 0), (.030, .004), (.022, .004), (.022, .001)], "@drewno_ciemne", 18); F.lathe(g, f[q].P(u, v, .022), f[q].n, [(.022, 0), (0, .0005)], "@czarny", 16)
    k = f[0]; F.lathe(g, k.P(-.245, .355, .020), k.n, [(.118, 0), (.118, .012), (.096, .014), (.096, .002)], "@drewno_ciemne", 30); F.lathe(g, k.P(-.245, .355, .022), k.n, [(.096, 0), (0, .0005)], "@czarny", 26)        # na pewno nie pysk
    M_ = lambda u, v, d: k.P(-.245 + u, .355 + v, d)
    K.skin(g, K.rings([(M_(0, .010, -.02), k.u * .080, V(0, .074, 0)), (M_(0, .008, .040), k.u * .076, V(0, .068, 0)), (M_(0, .004, .085), k.u * .064, V(0, .052, 0)), (M_(0, .002, .110), k.u * .040, V(0, .034, 0)), (M_(0, 0, .118), k.u * .006, V(0, .006, 0))], 22, 4), "sk_braz")
    for q in (-1, 1):
        g.ball(*M_(q * .030, -.014, .092), .038, .034, .032, "tk_krem", 16, 10)
        for i in range(3):
            g.ball(*M_(q * (.030 + .010 * i), -.014 + .009 * (i - 1), .121 - .004 * i), .0032, .0032, .003, "drewno_ciemne", 6, 5)
        g.ball(*k.P(-.245 + q * .061, .600, .022), .019, .019, .007, "bl_biala", 14, 8); g.ball(*k.P(-.240 + q * .059, .598, .028), .009, .011, .004, "czarny", 12, 7)                    # oczy w otworach wyżej
    g.ball(*M_(0, .022, .120), .027, .019, .018, "czarny", 16, 10); g.ball(*M_(.008, .031, .132), .006, .004, .003, "bl_biala", 8, 6)
    K.skin(g, K.rings([(M_(0, -.034, .070), k.u * .024, k.n * .006), (M_(.002, -.050, .108), k.u * .027, k.n * .007), (M_(.006, -.090, .112), k.u * .029, k.n * .008), (M_(.010, -.122, .106), k.u * .022, k.n * .007), (M_(.011, -.136, .103), k.u * .004, k.n * .002)], 14, 4), "bl_roz")
    k = f[2]
    F.lathe(g, k.P(0, .44, .020), k.n, [(.105, 0), (.105, .008), (.085, .010), (.085, .001)], "@drewno_ciemne", 28); F.lathe(g, k.P(0, .44, .022), k.n, [(.085, 0), (0, .0005)], "@czarny", 24)
    tail = [k.P(0, .43, -.02), k.P(.0, .45, .07), k.P(.02, .52, .14), k.P(.03, .61, .16), k.P(.02, .67, .13)]      # ogon
    g.snake([tuple(p) for p in tail], [.036, .040, .040, .034, .016], "sk_braz", 14, 6); g.ball(*k.P(.018, .685, .125), .024, .030, .024, "tk_krem", 14, 8)
    for a in (-.10, -.05, 0):                                         # ślady pazurów z przodu
        g.curve([f[0].P(a, .33, .0265), f[0].P(a + .02, .26, .0265), f[0].P(a + .015, .19, .0265)], .0035, "drewno_ciemne", 6)
    for sg, q in ((1, 0),):                                             # nadgryziony róg
        for i in range(4):
            g.ball(.46 - i * .035, .742, .385, .020, .018, .020, "drewno_jasne", 10, 6)
    # miska z wodą i kość na wieku
    g.turn(-.24, .738, .04, [(0, 0), (.115, 0), (.125, .006), (.105, .065), (.098, .070), (.090, .064), (.092, .040), (0, .040)], "bl_czerwona", 32); g.turn(-.24, .782, .04, [(.094, 0), (0, .001)], "lustro", 26)
    a, b = V(.10, .762, -.10), V(.30, .762, .04)
    g.tube([a, b], .017, "papier", 12)
    u = F.unit(b - a); v = V(-u[2], 0, u[0])
    for p, sg in ((a, -1), (b, 1)):
        for e in (-1, 1):
            g.ball(*(p + v * e * .021 + u * sg * .008), .026, .021, .026, "papier", 14, 8)
    g.decal_on(f[0], .19, .13, .40, .40, 4, .04, .045, "port")


@item
def skrzynia_cicha(g):
    """Długa, ciężka, zalakowana. Najgorsza, bo cicha."""
    f = crate(g, .82, .50, .30, "drewno_mahon", "drewno_ciemne", 3, brace=False)
    for x in (-.42, .42):
        g.tube([(x, .040, .30), (x, .300, .352), (x, .520, .330), (x, .545, 0), (x, .520, -.330), (x, .300, -.352), (x, .040, -.30)], .013, "sznur", 10, .04)
        for i in range(2):
            g.ball(x + .012 * (i * 2 - 1), .556, .0, .026, .018, .020, "sznur", 12, 8)
        g.curve([(x, .56, 0), (x + .05, .56, .05), (x + .09, .545, .04)], .010, "sznur", 8); g.curve([(x, .56, 0), (x - .04, .56, -.05), (x - .09, .545, -.05)], .010, "sznur", 8)
    for x, z in ((-.10, .20), (.14, -.16)):                              # pieczęcie z laku
        g.turn(x, .536, z, [(0, 0), (.046, 0), (.050, .006), (.040, .013), (.030, .010), (0, .009)], "bl_czerwona", 20); g.heart(Facade(g, V(x, .5455, z), V(0, 1, 0), 1, 0, 1, "@tk_bordo"), 0, 0, .016, "tk_bordo", .001)
    k = f[0]
    F.rb(k, -.075, .075, .24, .44, .020, .034, "@zloto", .008); g.turn(*k.P(0, .37, .034), [(.020, 0), (0, .001)], "czarny", 16, tuple(k.n)); k.box(-.007, .007, .28, .37, .034, .035, "@czarny", "d")
    g.decal_on(k, -.235, .15, .28, .28, 1, -.03, .024, "port"); g.decal_on(k, .235, .15, .28, .28, 13, 3.14, .024, "port")
    for q in (2, 3):
        F.rb(f[q], -.10, .10, .30, .36, .018, .032, "@stal", .006); g.curve([f[q].P(-.075, .33, .034), f[q].P(-.06, .27, .075), f[q].P(.06, .27, .075), f[q].P(.075, .33, .034)], .012, "stal", 10)
    T_ = lambda v, w, d: (k.P(.605, v, d), k.u * w, k.n * .006)                    # krawat przytrzaśnięty wiekiem
    K.skin(g, K.rings([T_(.505, .020, .030), T_(.480, .024, .050), T_(.40, .030, .050), T_(.27, .040, .048), T_(.215, .046, .048), T_(.170, .006, .048)], 14, 5), lambda i, j: "tk_krem" if i % 6 == 2 else "bl_niebieska")
    o = V(.60, .532, -.02); K.skin(g, [[o + V(.150 * f_ * math.cos(t), .012 + .022 * (abs(math.sin(t)) ** 2) * (f_ > .8) + dy, .175 * f_ * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))] for f_, dy in ((.55, -.004), (.97, -.004), (1.0, .002), (.97, .008), (.55, .008))], "tk_szary", True, o)            # kapelusz
    H_ = lambda y, a, b, dent=0.0: [o + V(a * math.cos(t), y - dent * math.cos(t) ** 2 * 0 - dent * math.exp(-(math.sin(t) / .5) ** 2), b * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))]
    K.skin(g, [H_(.010, .092, .112), H_(.050, .090, .110), H_(.095, .084, .104), H_(.118, .072, .092, .006), H_(.122, .050, .066, .018), H_(.106, .022, .030, .012), H_(.098, .001, .001)], "tk_szary", True, o + V(0, .04, 0)); K.skin(g, [H_(.014, .0935, .1135), H_(.017, .0950, .1150), H_(.036, .0945, .1145), H_(.040, .0925, .1120)], "bl_czarna", True, o + V(0, .02, 0))


@item
def chlodziarka_klodka(g):
    """Zamrażarka skrzyniowa obwiązana łańcuchem, z kłódką wielkości pięści."""
    w, d, h = .52, .33, .80
    g.pad(-w, w, .05, h, -d, d, "bl_biala", .028)
    for x in (-w + .08, w - .08):
        for z in (-d + .08, d - .08):
            g.turn(x, 0, z, [(0, 0), (.026, 0), (.028, .01), (.022, .06), (0, .06)], "guma", 14)
    g.pad(-w - .008, w + .008, h + .006, h + .095, -d - .008, d + .010, "bl_biala", .030); g.rbox(-w + .012, w - .012, h - .006, h + .012, -d + .012, d - .010, "guma", .004)
    f = g.front(d)
    F.rb(f, -w + .07, w - .07, .12, .16, -.002, .008, "@bl_niebieska", .003); F.rb(f, -w + .07, w - .07, .175, .19, -.002, .008, "@bl_niebieska", .003)
    g.vents(f, .26, .44, .24, .34, 5); g.turn(*f.P(.34, .42, 0), [(.026, 0), (.024, .014), (0, .016)], "bl_czarna", 18, (0, 0, 1)); g.turn(*f.P(.42, .42, 0), [(.010, 0), (.009, .006), (0, .008)], "neon", 12, (0, 0, 1)); g.turn(*f.P(.455, .42, 0), [(.010, 0), (.009, .006), (0, .008)], "bl_mieta", 12, (0, 0, 1))
    def links(pts, sp=.056):                                             # łańcuch: ogniwa na przemian płasko i na sztorc
        q = [V(*p) for p in pts]
        seg = [np.linalg.norm(b - a) for a, b in zip(q, q[1:])]
        L = sum(seg); n = max(2, round(L / sp))
        for i in range(n):
            t = L * (i + .5) / n
            j = 0
            while j < len(seg) - 1 and t > seg[j]:
                t -= seg[j]; j += 1
            a = q[j] + (q[j + 1] - q[j]) * min(1, t / seg[j]); dr = F.unit(q[j + 1] - q[j])
            up = F.unit(np.cross(dr, V(0, 0, 1)) if abs(dr[2]) < .8 else np.cross(dr, V(1, 0, 0)))
            sd = up if i % 2 else F.unit(np.cross(dr, up))
            e = L / n * .66
            g.tube([a + dr * e * math.cos(k) + sd * .019 * math.sin(k) for k in (math.tau * z / 12 for z in range(13))], .0068, "stal", 7, 1e-5)
    o = .018
    for x in (-.20, .20):
        links([(x, .10, d + o), (x, h + .10 + o, d + o + .006), (x, h + .10 + o, -d - o), (x, .10, -d - o)])
    links([(-.20, .55, d + o + .012), (.20, .55, d + o + .012)])
    g.pad(-.065, .065, .42, .54, d + .020, d + .068, "zloto", .014); g.tube([(-.040, .53, d + .044), (-.040, .585, d + .044), (.040, .585, d + .044), (.040, .53, d + .044)], .011, "chrom", 12, .035)
    g.turn(0, .490, d + .068, [(.013, 0), (0, .001)], "czarny", 14, (0, 0, 1)); g.front(d + .0685).box(-.004, .004, .455, .488, 0, .001, "@czarny", "d")
    g.decal_on(f, -.33, .28, .26, .26, 10, .06, .003, "port")
    for i, (x, z) in enumerate(((-.42, .20), (.38, -.18), (.0, .10), (-.05, -.22))):       # szron spod pokrywy i na wieku
        g.turn(x, h + .094, z, [(0, 0), (.06 + .01 * i, 0), (.045 + .008 * i, .006), (0, .008)], "papier", 18)
    for x in (-.45, -.36, -.08, .05, .30, .47):
        g.turn(x, h + .004, d + .008, [(.012, 0), (.007, .03 + .02 * abs(math.sin(x * 9))), (0, .05 + .03 * abs(math.sin(x * 9)))], "bl_biala", 10, (0, -1, 0))
    b = g.front(-d, 0, True)
    g.vents(b, -.35, .35, .15, .35, 7); g.cord(b, .40, .20)


@item
def dywan_rulon(g):
    """Zwinięty dywan. Tylko dywan. Bardzo ciężki dywan."""
    R, L = .20, .88
    def ring(x, k=1.0):
        return [V(x, R * 1.0 + R * k * math.sin(t) * (.96 if math.sin(t) < 0 else 1.0), R * 1.06 * k * math.cos(t)) for t in (math.tau * i / 44 for i in range(44))]
    bands = [(-L, "tk_krem"), (-L + .07, "tk_bordo"), (-L + .20, "tk_musztarda"), (-L + .26, "tk_bordo"), (L - .26, "tk_musztarda"), (L - .20, "tk_bordo"), (L - .07, "tk_krem"), (L, None)]
    for (a, s), (b, _) in zip(bands, bands[1:]):
        m = max(1, round((b - a) / .16))
        for j in range(m):
            x0, x1 = a + (b - a) * j / m, a + (b - a) * (j + 1) / m
            bu = lambda x: 1 + .035 * math.cos(x * 3.1) - (.10 * math.exp(-((abs(x) - .52) / .05) ** 2))          # ściśnięty sznurkiem
            p, q = ring(x0, bu(x0)), ring(x1, bu(x1))
            c0, c1 = V(x0, R, 0), V(x1, R, 0)
            for i in range(44):
                k = (i + 1) % 44
                f = [p[i], p[k], q[k], q[i]]
                nn = [F.unit(p[i] - c0), F.unit(p[k] - c0), F.unit(q[k] - c1), F.unit(q[i] - c1)]
                g.poly(f, "@" + s, sum(nn), normals=nn)
    for sg in (-1, 1):                                                  # czoła: spirala zwoju
        k = 1 + .035 * math.cos(L * 3.1)
        g.poly(ring(sg * L, k), "@tk_krem", V(sg, 0, 0))
        sp = []
        for i in range(90):
            t = i / 89 * math.tau * 4.6
            r = .022 + (R - .034) * i / 89
            sp.append((sg * (L + .002), R + r * math.sin(t), r * 1.05 * math.cos(t) * sg))
        g.tube(sp, .0062, "tk_bordo", 6, 1e-5)
    e = V(0, R, 0)                                                       # wolny brzeg dywanu
    g.soft_hexa([[[V(x, .012 + y * .022, R * .62 + z * .20) for z in (0, 1)] for y in (0, 1)] for x in (-L + .004, L - .004)], "@tk_bordo", b=.008)
    for i in range(26):
        x = -L + .03 + i * (2 * L - .06) / 25
        g.tube([(x, .024, R * .62 + .195), (x + .004 * (-1) ** i, .012, R * .62 + .245)], .005, "tk_krem", 6)
    for x in (-.52, .52):                                               # sznurek z węzłem
        for o in (-.014, .014):
            g.tube([(x + o, R + R * .945 * math.sin(t) , R * 1.0 * math.cos(t)) for t in (math.tau * i / 30 for i in range(31))], .0095, "sznur", 8, 1e-5)
        g.ball(x, 2 * R - .004, 0, .026, .018, .022, "sznur", 12, 8)
        for s in (-1, 1):
            g.curve([(x, 2 * R, 0), (x + .05, 2 * R + .02, s * .05), (x + .02, 2 * R - .012, s * .08), (x, 2 * R + .002, s * .01)], .007, "sznur", 7)
    c = V(.18, 2 * R + .012, .0)                                         # zawieszka
    g.curve([(.52, 2 * R - .002, .02), (.40, 2 * R + .012, .06), (.30, 2 * R + .015, .02)], .004, "sznur", 6)
    f = Facade(g, V(.12, R + R * .90, R * .62), F.unit(V(0, .80, .60)), 1, 0, 1, "@papier")
    F.rb(f, -.13, .13, -.055, .115, .000, .010, "@tk_krem", .004); g.decal_on(f, 0, -.105, .27, .27, 9, .03, .012, "port")
    for q, (dz, tl) in enumerate(((-.072, -.10), (.070, .16))):               # tylko dywan. W butach.
        for i in range(4):
            K.tube(g, [(L - .03 + i * .020, .175, dz), (L - .008 + i * .020, .175, dz)], .044, ("tk_krem", "bl_czerwona")[i % 2], 16, 1)
        u_, w_ = V(0, math.cos(tl), math.sin(tl)), V(0, -math.sin(tl), math.cos(tl)); o = V(L + .048, .170, dz); S_ = lambda h, a, b, x=0.0: (o + u_ * h + V(x, 0, 0), V(a, 0, 0), w_ * b)
        K.skin(g, K.rings([S_(-.066, .012, .012), S_(-.058, .046, .040), S_(-.010, .058, .044), S_(.050, .048, .046, .012), (S_(.110, .036, .050, .022)), S_(.150, .026, .038, .030), S_(.166, .006, .010, .032)], 20, 4), "drewno_mahon")
        sole = [o + u_ * (.050 + .126 * math.cos(t)) + w_ * (.050 * math.sin(t) * (.86 + .14 * math.cos(t))) for t in (math.tau * j / 26 for j in range(26))]; K.skin(g, [[p + V(.052, 0, 0) for p in sole], [p + V(.054, 0, 0) for p in sole], [p + V(.074, 0, 0) for p in sole], [o + u_ * .050 + (p - o - u_ * .050) * .97 + V(.077, 0, 0) for p in sole], [o + u_ * .050 + (p - o - u_ * .050) * .02 + V(.077, 0, 0) for p in sole]], "bl_czarna", caps=True)
        g.ball(*(o + u_ * .085 + V(.078, 0, 0)), .003, .015, .015, "szron", 12, 8)                                   # dziura w podeszwie


@item
def beczka_zupa(g):
    """Beczka "zupy": żółta, wgnieciona, z pokrywą na obręczy i zieloną obwódką."""
    s = "zolty"
    g.turn(0, 0, 0, [(0, .012), (.255, .012), (.262, 0), (.276, .004), (.276, .022), (.266, .030), (.264, .26), (.276, .275), (.276, .295), (.264, .31), (.264, .55), (.276, .565), (.276, .585), (.264, .60), (.262, .80), (.0, .80)], s, 44)
    A_ = K.unit(V(.10, 1, -.24)); O_ = V(-.012, .838, -.02); g.turn(*O_, [(.262, 0), (.284, .004), (.288, .024), (.278, .040), (.262, .042), (.250, .028), (0, .024)], "bl_czarna", 44, tuple(A_)); g.turn(*O_, [(0, .002), (.262, 0)], "bl_czarna", 44, tuple(A_))       # pokrywa uniesiona od środka
    e1 = K.unit(np.cross(A_, V(0, 0, 1))); e2 = np.cross(e1, A_)
    for a, b, r in ((-.10, -.06, .036), (.12, .05, .020)):
        g.turn(*(O_ + A_ * .024 + e1 * a + e2 * b), [(r + .010, 0), (r + .010, .006), (r, .010), (r, .022), (0, .024)], "chrom", 20, tuple(A_))
    K.lathe(g, (0, .79, 0), [(.268, 0), (.272, .016), (.255, .034), (.16, .046), (0, .050)], "sluz", 36, 3)          # zupa stoi po brzeg
    for q, r in ((-1, .046), (1, .038)):                                   # i patrzy
        c = V(q * .070, .850, .235); g.ball(*c, r, r, r, "bl_biala", 20, 12); g.ball(*(c + V(-q * .006, -.002, r * .80)), r * .46, r * .52, r * .34, "czarny", 14, 9); g.ball(*(c + V(.010, .014, r * 1.06)), .006, .006, .004, "bl_biala", 8, 6); g.ball(c[0], c[1] + r * .42, c[2] - .004, r * 1.10, r * .72, r * 1.04, "sluz", 16, 9)
    K.tube(g, [(.19, .80, .13), (.245, .835, .165), (.300, .800, .185), (.305, .715, .180), (.330, .655, .185), (.372, .660, .190), (.368, .705, .190), (.342, .702, .188)], [.030, .032, .030, .026, .021, .017, .012, .007], "sluz", 14, 6)          # macka sprawdza, czy ktoś patrzy
    for i in range(4):
        g.ball(*(V(.333, .775, .180) + V(.004 * i, -.036 * i, .010)), .010, .012, .012, "pistacja", 9, 6)
    for i, t in enumerate((.95, 1.55, 2.2, 3.0, 3.9, 4.9, 5.7)):               # zacieki: szeroko u góry, kropla na dole
        d = V(math.cos(t), 0, math.sin(t)); L = (.16, .09, .25, .12, .20, .10, .23)[i]; w = (.030, .022, .034, .026, .032, .024, .030)[i]; P_ = lambda v, o=.268: d * o + V(0, v, 0)
        K.tube(g, [P_(.812, .262), P_(.795, .272), P_(.795 - L * .30, .270), P_(.795 - L * .75, .270), P_(.795 - L, .272), P_(.782 - L, .268)], [w * 1.3, w * 1.15, w * .62, w * .42, w * .66, w * .15], "sluz", 12, 4)
    n = 10                                                              # czarny pas i etykieta po łuku
    for i in range(44):
        a, b = math.tau * i / 44, math.tau * (i + 1) / 44
        for y0, y1, r in ((.325, .535, .2655),):
            m = V(math.cos((a + b) / 2), 0, math.sin((a + b) / 2))
            if not (.95 < (a + b) / 2 < 2.19):
                g.poly([V(r * math.cos(t), y, r * math.sin(t)) for t, y in ((a, y0), (b, y0), (b, y1), (a, y1))], "@bl_czarna", m, normals=[V(math.cos(t), 0, math.sin(t)) for t in (a, b, b, a)])
    lab = lambda a, v, r: V(r * math.sin(a), v, r * math.cos(a)); cx, cy, W_ = 3, 3, .62                                  # etykieta naklejona po łuku
    for i in range(12):
        a0, a1 = -W_ + 2 * W_ * i / 12, -W_ + 2 * W_ * (i + 1) / 12; nn = [V(math.sin(a), 0, math.cos(a)) for a in (a0, a1, a1, a0)]
        for q, (r, sl) in enumerate(((.2662, "@zolty"), (.2685, "@port"))):
            u0, u1 = (cx + i / 12) / 4, (cx + (i + 1) / 12) / 4; vv = ((cy + 1) / 4, cy / 4); lo, hi = (.312, .548) if q == 0 else (.262, .592); g.poly([lab(a0, lo, r), lab(a1, lo, r), lab(a1, hi, r), lab(a0, hi, r)], sl, sum(nn), normals=nn, **({"uv2": [(u0, vv[0]), (u1, vv[0]), (u1, vv[1]), (u0, vv[1])]} if q else {}))
    g.ball(.262, .43, -.02, .018, .06, .05, "bl_czarna", 12, 8)


# --- stara fabryka ---
@item
def sejf_prezesa(g):
    """Sejf na kółkach: gruby pancerz, koło jak w okręcie, tarcza i złote brzegi."""
    w, d, y0, y1 = .43, .38, .13, 1.22
    c = "bl_czarna"
    g.pad(-w, w, y0, y1, -d, d, c, .035)
    g.pad(-w - .012, w + .012, y0 - .02, y0 + .05, -d - .012, d + .012, "zloto", .012); g.pad(-w - .012, w + .012, y1 - .05, y1 + .015, -d - .012, d + .012, "zloto", .012)
    for x in (-w + .10, w - .10):                                       # skrętne kółka
        for z in (-d + .10, d - .10):
            g.turn(x, .085, z, [(0, 0), (.055, 0), (.055, .012), (.030, .030), (0, .030)], "stal", 18)
            for q in (-.034, .026):
                g.soft_hexa([[[V(x + q + a * .008, b, z + e) for e in (-.030 if b > .08 else -.014, .030 if b > .08 else .014)] for b in (.040, .096)] for a in (0, 1)], "@stal", b=.002)
            g.turn(x - .024, .050, z, [(0, 0), (.040, 0), (.050, .006), (.050, .042), (.040, .048), (0, .048)], "guma", 22, (1, 0, 0)); g.turn(x - .038, .050, z, [(0, 0), (.012, 0), (.012, .076), (0, .076)], "zloto", 10, (1, 0, 0))
    f = g.front(d)
    F.rb(f, -w + .055, w - .055, y0 + .085, y1 - .085, -.004, .012, "@stal", .010)
    F.rb(f, -w + .075, w - .075, y0 + .105, y1 - .105, .004, .046, "@" + c, .020)
    k = g.front(d + .046)
    u0, u1, v0, v1 = -w + .115, w - .115, y0 + .145, y1 - .145             # złota żyłka z wciętymi narożnikami
    r_ = .055
    q = [(u0 + r_, v0), (u1 - r_, v0), (u1 - r_, v0 + r_), (u1, v0 + r_), (u1, v1 - r_), (u1 - r_, v1 - r_), (u1 - r_, v1), (u0 + r_, v1), (u0 + r_, v1 - r_), (u0, v1 - r_), (u0, v0 + r_), (u0 + r_, v0 + r_), (u0 + r_, v0)]
    g.tube([k.P(a, b, .001) for a, b in q], .0055, "zloto", 8, .004)
    for v in (.36, .98):                                                # zawiasy
        g.turn(-w + .060, v - .075, d + .036, [(0, 0), (.022, 0), (.026, .01), (.026, .14), (.022, .15), (0, .15)], "zloto", 18); g.ball(-w + .060, v + .085, d + .036, .015, .015, .015, "zloto", 12, 7)
    c0 = k.P(-.02, .60, 0)                                               # koło sterowe
    g.turn(*c0, [(.060, 0), (.064, .008), (.040, .020), (.030, .050), (.036, .066), (.030, .078), (0, .082)], "zloto", 28, (0, 0, 1))
    for i in range(5):
        t = math.tau * i / 5 + .3
        e = V(math.cos(t), math.sin(t), 0)
        g.tube([c0 + e * .02 + V(0, 0, .062), c0 + e * .165 + V(0, 0, .062)], .010, "zloto", 12); g.ball(*(c0 + e * .180 + V(0, 0, .062)), .021, .021, .021, "bl_czerwona", 14, 9)
    g.tube([c0 + V(.118 * math.cos(t), .118 * math.sin(t), .062) for t in (math.tau * i / 36 for i in range(37))], .0085, "zloto", 10, 1e-5)
    c1 = k.P(-.02, .89, 0)                                               # tarcza szyfru
    g.turn(*c1, [(.074, 0), (.078, .006), (.072, .012), (.066, .012)], "zloto", 32, (0, 0, 1)); g.turn(*c1, [(.066, 0), (.064, .020), (.058, .024), (.036, .026), (.034, .044), (.028, .050), (0, .050)], "bl_biala", 32, (0, 0, 1))
    for i in range(20):
        t = math.tau * i / 20
        a, b = (.046, .058) if i % 5 else (.040, .060)
        n = V(math.cos(t), math.sin(t), 0); m = V(-n[1], n[0], 0) * .0014
        g.poly([c1 + n * a - m + V(0, 0, .0258), c1 + n * b - m + V(0, 0, .0246), c1 + n * b + m + V(0, 0, .0246), c1 + n * a + m + V(0, 0, .0258)], "@czarny", V(0, 0, 1))
    F.rb(k, -.024, -.016, .914, .934, .050, .052, "@bl_czerwona", .001); F.rb(k, -.055, .015, .990, 1.0112, 0, .006, "@zloto", .003)
    g.turn(*k.P(.17, .60, 0), [(.026, 0), (.028, .008), (.018, .014), (0, .014)], "zloto", 20, (0, 0, 1)); k.box(.166, .174, .580, .602, .014, .0145, "@czarny", "d"); g.turn(*k.P(.17, .606, .0142), [(.007, 0), (0, .0004)], "czarny", 12, (0, 0, 1))
    g.decal_on(k, .175, .885, .20, .20, 9, -.10, .003, "fabryka")            # kartka z szyfrem
    F.rb(k, .155, .195, 1.035, 1.055, .002, .006, "@tasma", .001)
    for sg in (-1, 1):                                                  # boki: uchwyty i rysy po schodach
        b = Facade(g, V(sg * w, 0, 0), V(sg, 0, 0), 1, 0, 2, "@" + c)
        for a in (-.13, .13):
            F.lathe(g, b.P(a, .80, -.004), b.n, [(.030, 0), (.032, .010), (.018, .016), (.015, .050), (0, .052)], "@zloto", 18)
        g.tube([b.P(-.17, .80, .046), b.P(.17, .80, .046)], .014, "zloto", 14); g.ball(*b.P(-.175, .80, .046), .019, .019, .019, "zloto", 12, 8); g.ball(*b.P(.175, .80, .046), .019, .019, .019, "zloto", 12, 8)
        for a, v, L in ((-.20, .34, .16), (-.16, .31, .10), (.10, .45, .12)):
            F.rb(b, a, a + L, v, v + .006, -.001, .002, "@stal", .001)
    p = V(.20, y1 + .016, -.08)                                          # kwiatek, bo to jednak biuro
    g.turn(*p, [(0, 0), (.055, 0), (.075, .09), (.082, .092), (.082, .108), (.070, .108), (.064, .095), (0, .095)], "bl_czerwona", 24); g.turn(p[0], p[1] + .096, p[2], [(.064, 0), (0, .006)], "drewno_ciemne", 18)
    g.pad(p[0] - .040, p[0] + .040, p[1] + .095, p[1] + .215, p[2] - .034, p[2] + .034, "tk_zielen", .034); g.pad(p[0] + .030, p[0] + .078, p[1] + .150, p[1] + .195, p[2] - .018, p[2] + .018, "tk_zielen", .017); g.pad(p[0] + .055, p[0] + .085, p[1] + .16, p[1] + .235, p[2] - .015, p[2] + .015, "tk_zielen", .014)
    g.turn(p[0], p[1] + .212, p[2], [(.018, 0), (.026, .012), (.012, .018), (0, .016)], "bl_roz", 14)
    for i in range(14):
        t = i * 2.4; y = .11 + .007 * i
        g.turn(p[0] + .038 * math.cos(t), p[1] + y, p[2] + .032 * math.sin(t), [(.0022, 0), (0, .014)], "papier", 5, (math.cos(t), .3, math.sin(t)))


@item
def biurko_prezesa(g):
    """Biurko prezesa: orzechowe, ze skórzanym blatem, lampą, czerwonym telefonem i pieczątkami."""
    w, d, h = .86, .42, .78
    k = "drewno_mahon"
    for sg in (-1, 1):                                                  # dwie szafki z szufladami od strony prezesa (-Z)
        a, b = sorted((sg * w * .97, sg * (w * .97 - .44)))
        g.pad(a, b, .07, h - .05, -d + .02, d - .03, k, .010); g.pad(a - .012, b + .012, 0, .08, -d + .008, d - .018, "drewno_ciemne", .012)
        f = g.front(-d + .02, 0, True)
        m = -(a + b) / 2
        for i, (v0, v1) in enumerate(((.11, .33), (.35, .52), (.54, .70))):
          with F.drawer(g, f, m - .19, m + .19, v0, v1, .60, "@drewno_jasne", "papiery"):
            F.rb(f, m - .19, m + .19, v0, v1, -.002, .016, "@" + k, .008); F.rb(f, m - .15, m + .15, v0 + .03, v1 - .03, .012, .020, "@drewno_ciemne", .006); g.knob(f, m, (v0 + v1) / 2, .020, "zloto", .016)
    f = g.front(d - .03)
    F.rb(f, -w * .97 + .42, w * .97 - .42, .16, h - .05, -.03, -.002, "@" + k, .008)
    g.rbox(-w * .97 + .42, w * .97 - .42, .14, h - .05, d - .052, d - .030, k, .004)
    for i in range(5):                                                  # płyciny od frontu, w środkowej trybik
        a = -w * .94 + i * (2 * w * .94) / 5
        b = a + 2 * w * .94 / 5
        F.rb(f, a + .02, b - .02, .14, .66, -.002, .016, "@drewno_ciemne", .010); F.rb(f, a + .045, b - .045, .165, .635, .008, .024, "@" + k, .012)
    t0 = f.P(0, .40, .024)
    g.turn(*t0, [(.080, 0), (.080, .012), (.040, .014), (.036, .006), (0, .006)], "zloto", 28, (0, 0, 1))
    for i in range(10):
        t = math.tau * i / 10; e = V(math.cos(t), math.sin(t), 0); m = V(-e[1], e[0], 0)
        g.soft_hexa([[[t0 + e * a + m * b * (.016 if a < .09 else .011) + V(0, 0, c) for c in (0, .012)] for b in (-1, 1)] for a in (.074, .104)], "@zloto", b=.002)
    g.pad(-w - .03, w + .03, h - .055, h, -d - .03, d + .03, k, .018); g.pad(-w - .012, w + .012, h - .075, h - .050, -d - .012, d + .012, "drewno_ciemne", .008)
    g.rbox(-w + .10, w - .10, h - .002, h + .004, -d + .06, d - .06, "sk_bordo", .002)
    for a, b, c, e in ((-w + .10, w - .10, -d + .06, -d + .068), (-w + .10, w - .10, d - .068, d - .06), (-w + .10, -w + .108, -d + .06, d - .06), (w - .108, w - .10, -d + .06, d - .06)):
        g.rbox(a, b, h + .003, h + .0055, c, e, "zloto", .0008)
    y = h + .004
    # lampa bankierska
    x, z = -.58, .12
    g.turn(x, y, z, [(0, 0), (.085, 0), (.090, .010), (.060, .022), (.018, .034), (.012, .06), (.016, .10), (.010, .12), (.010, .30), (0, .30)], "zloto", 28)
    g.loft([((x - .15, y + .335, z), (0, .004, 0), (0, 0, .045)), ((x - .145, y + .330, z), (0, .040, 0), (0, 0, .072)), ((x + .145, y + .330, z), (0, .040, 0), (0, 0, .072)), ((x + .15, y + .335, z), (0, .004, 0), (0, 0, .045))], "tk_zielen", 24)
    g.rbox(x - .13, x + .13, y + .287, y + .293, z - .055, z + .055, "swiatlo", .002); g.tube([(x + .06, y + .29, z - .05), (x + .06, y + .20, z - .05)], .0018, "zloto", 6); g.ball(x + .06, y + .195, z - .05, .007, .007, .007, "zloto", 10, 6)
    # czerwony telefon
    x, z = .60, .02
    g.soft_hexa([[[V(x + a * (.105 if b == 0 else .070), y + b * .075, z + c * (.090 if b == 0 else .055)) for c in (-1, 1)] for b in (0, 1)] for a in (-1, 1)], "@bl_czerwona", b=.014)
    c0 = V(x, y + .046, z - .078); nn = F.unit(V(0, .45, -1))
    g.turn(*c0, [(.046, 0), (.046, .006), (0, .006)], "papier", 26, tuple(nn))
    ux, uy = V(1, 0, 0), F.unit(np.cross(nn, V(1, 0, 0)))
    for i in range(10):
        t = math.tau * (i + .5) / 12
        g.turn(*(c0 + (ux * math.cos(t) + uy * math.sin(t)) * .032 + nn * .006), [(.0068, 0), (0, .0006)], "czarny", 10, tuple(nn))
    g.turn(*(c0 + nn * .006), [(.014, 0), (0, .002)], "bl_czerwona", 14, tuple(nn))
    g.tube([(x - .10, y + .098, z), (x - .08, y + .112, z), (x + .08, y + .112, z), (x + .10, y + .098, z)], .016, "bl_czerwona", 14, .02)
    for q in (-1, 1):
        g.turn(x + q * .100, y + .070, z, [(0, 0), (.032, .002), (.034, .016), (.018, .034), (0, .036)], "bl_czerwona", 20)
        g.pad(x + q * .055 - .012, x + q * .055 + .012, y + .07, y + .098, z - .022, z + .022, "bl_czerwona", .006)
    g.curve([(x - .10, y + .07, z), (x - .15, y + .02, z + .03), (x - .16, y + .008, z + .08), (x - .10, y + .008, z + .13), (x - .04, y + .02, z + .08)], .005, "bl_czerwona", 8)
    # papiery, pieczątki, pióro, popielniczka na cukierki
    for i in range(7):
        g.rbox(-.17 + .004 * (i % 3), .06 + .004 * (i % 3), y + i * .003, y + i * .003 + .0026, -.24 + .003 * (i % 2), .08 + .003 * (i % 2), "papier", .0008)
    for i in range(6):
        g.rbox(-.14, .02 - .03 * (i % 3), y + .0215, y + .022, -.20 + i * .034, -.194 + i * .034, "czarny", .0002)
    g.loft([((.02, y + .030, -.20), (.001, .001, 0), (0, .001, .001)), ((-.01, y + .032, -.17), (.004, 0, .003), (0, .005, 0)), ((-.09, y + .034, -.09), (.005, 0, .004), (0, .006, 0)), ((-.12, y + .034, -.06), (.004, 0, .003), (0, .005, 0))], "bl_niebieska", 12)
    g.pad(.18, .38, y, y + .018, .08, .20, "drewno_ciemne", .005)
    for i in range(3):
        g.turn(.22 + i * .06, y + .016, .14, [(0, 0), (.018, 0), (.018, .014), (.009, .022), (.008, .040), (.016, .055), (.012, .070), (0, .073)], ("bl_czarna", "bl_czerwona", "drewno_jasne")[i], 18)
    g.turn(.28, y, -.12, [(0, 0), (.055, 0), (.072, .030), (.066, .032), (.050, .010), (0, .010)], "szyba", 24)
    for i in range(5):
        t = i * 1.3
        g.ball(.28 + .028 * math.cos(t), y + .020 + .006 * (i % 2), -.12 + .028 * math.sin(t), .014, .010, .012, ("bl_roz", "bl_mieta", "zolty", "bl_czerwona", "bl_niebieska")[i], 12, 7)
    F.rb(g.front(d - .03), -.16, .16, h + .004, h + .004, 0, .001, "@zloto", .0005)
    g.soft_hexa([[[V(a, y + b * .055, .28 + c * .03 - b * .012 * (1 if c > 0 else -1)) for c in (-1, 1)] for b in (0, 1)] for a in (-.13, .13)], "@zloto", b=.003)       # wizytówka


@item
def portret_prezesa(g):
    """Portret prezesa z trybikiem w klapie. Oczy patrzą na premię."""
    w, h = .46, 1.18
    k = g.front(-.012)
    g.rbox(-w + .03, w - .03, .04, h - .03, -.032, -.008, "drewno_jasne", .004)
    for i, (a, d, e) in enumerate(((0, .046, "zloto"), (.030, .062, "zloto"), (.062, .040, "drewno_mahon"), (.084, .050, "zloto"))):       # rama schodkowa
        b = a + (.032 if i < 3 else .016)
        for u0, u1, v0, v1 in ((-w + a, w - a, a, b), (-w + a, w - a, h - b, h - a), (-w + a, -w + b, b, h - b), (w - b, w - a, b, h - b)):
            F.rb(k, u0, u1, v0, v1, -.02, d, "@" + e, .007)
    for u in (-1, 1):
        for v in (.055, h - .055):
            g.turn(*k.P(u * (w - .055), v, .055), [(.050, 0), (.052, .010), (.034, .018), (.022, .014), (0, .020)], "zloto", 22, (0, 0, 1))
    f = g.front(-.004)
    W, H0, H1 = w - .098, .098, h - .098
    F.rb(f, -W, W, H0, H1, 0, .004, "@tk_oliwka", .001)
    P = lambda u, v, d=.0: f.P(u, v, d)
    def blob(u, v, a, b, c, s, d=.0, seg=26):                             # płaskorzeźba: spłaszczone elipsoidy
        g.ball(*P(u, v, .006 + d), a, b, c, s, seg, 12)
    g.poly([P(u, v, .0055) for u, v in ((-W, .75), (-W, H1), (-.10, H1))], "@tk_bordo", f.n); g.poly([P(u, v, .0055) for u, v in ((W, .70), (.14, H1), (W, H1))], "@tk_bordo", f.n)       # kotara
    for u, a in ((-.27, .10), (.29, .08)):
        g.tube([P(u, H1 - .01, .006), P(u * 1.12, .86, .008)], .008, "tk_bordo", 8)
    g.loft([(P(0, H0 + .004, .006), V(.300, 0, 0), V(0, 0, .030)), (P(0, .28, .006), V(.315, 0, 0), V(0, 0, .040)), (P(0, .44, .006), V(.270, 0, 0), V(0, 0, .040)), (P(0, .50, .006), V(.13, 0, 0), V(0, 0, .034)), (P(0, .53, .006), V(.075, 0, 0), V(0, 0, .030))], "tk_granat", 30)
    g.poly([P(-.085, .52, .048), P(0, .27, .050), P(.085, .52, .048)], "@papier", f.n); g.poly([P(-.022, .50, .053), P(.022, .50, .053), P(.030, .33, .053), P(0, .29, .053), P(-.030, .33, .053)], "@bl_czerwona", f.n)
    for q in (-1, 1):
        g.poly([P(q * .080, .52, .051), P(q * .150, .46, .046), P(q * .085, .41, .051), P(q * .008, .26, .052)], "@tk_granat", f.n)
        g.tube([P(q * .080, .52, .052), P(q * .008, .26, .053)], .0035, "bl_czarna", 6)
    blob(0, .55, .062, .060, .034, "tk_pudr"); blob(0, .69, .118, .148, .050, "tk_pudr", .006); blob(0, .59, .098, .060, .046, "tk_pudr", .006)
    for q in (-1, 1):
        blob(q * .118, .68, .020, .032, .016, "tk_pudr"); blob(q * .042, .715, .019, .014, .008, "papier", .050); blob(q * .036, .713, .008, .009, .005, "czarny", .058)
        g.tube([P(q * .020, .748, .058), P(q * .046, .760, .057), P(q * .074, .748, .052)], .008, "drewno_ciemne", 8, .01)
        g.loft([(P(q * .004, .634, .066), V(0, .010, 0), V(0, 0, .010)), (P(q * .040, .632, .066), V(0, .018, 0), V(0, 0, .012)), (P(q * .080, .618, .058), V(0, .012, 0), V(0, 0, .009)), (P(q * .102, .638, .050), V(0, .004, 0), V(0, 0, .004))], "drewno_ciemne", 12)       # wąsy
    blob(0, .672, .020, .032, .024, "tk_pudr", .052); g.curve([P(-.034, .592, .052), P(0, .584, .055), P(.038, .596, .052)], .004, "tk_bordo", 7)
    blob(-.055, .812, .080, .036, .034, "drewno_ciemne", .010); blob(.045, .818, .085, .030, .034, "drewno_ciemne", .010); blob(-.106, .755, .018, .050, .026, "drewno_ciemne"); blob(.106, .755, .018, .050, .026, "drewno_ciemne")
    g.turn(*P(-.135, .425, .044), [(.018, 0), (.018, .005), (.008, .006), (0, .004)], "zloto", 12, (0, 0, 1))
    F.rb(k, -.13, .13, .018, .062, .055, .066, "@zloto", .004)
    b = g.front(-.032, 0, True)                                           # tył: krosno, sznurek, "nie wieszać"
    F.rb(b, -w + .05, w - .05, .56, .60, 0, .012, "@drewno_jasne", .003); g.curve([b.P(-.34, .92, .006), b.P(0, 1.02, .012), b.P(.34, .92, .006)], .004, "sznur", 7)
    for u in (-.34, .34):
        g.turn(*b.P(u, .92, 0), [(.012, 0), (.010, .008), (0, .010)], "zloto", 12, (0, 0, -1))


@item
def zloty_trybik(g):
    """Nagroda "Złoty Trybik": koło zębate na marmurowej podstawie, trochę krzywe."""
    g.pad(-.17, .17, 0, .055, -.12, .12, "marmur", .012); g.pad(-.135, .135, .050, .105, -.095, .095, "bl_czarna", .010)
    k = g.front(.095)
    F.rb(k, -.095, .095, .062, .095, 0, .005, "@zloto", .003); [k.box(-.075, .075 - .03 * i, .083 - .012 * i, .0855 - .012 * i, .005, .0055, "@czarny", "d") for i in range(2)]
    g.turn(0, .100, 0, [(.050, 0), (.052, .012), (.028, .024), (.022, .05), (.030, .062), (0, .066)], "zloto", 24)
    c, n = V(0, .335, 0), F.unit(V(.10, .06, 1))
    a = F.unit(np.cross(V(0, 1, 0), n)); b = np.cross(n, a)
    ring = lambda r, m=64: [c + (a * math.cos(t) + b * math.sin(t)) * r for t in (math.tau * i / m for i in range(m))]
    d = .026
    for s, (r0, r1) in (("zloto", (.105, .148)), ("zloto", (.040, .062))):
        for sg in (1, -1):
            p, q = ring(r0), ring(r1)
            for i in range(64):
                j = (i + 1) % 64
                g.poly([p[i] + n * sg * d, q[i] + n * sg * d, q[j] + n * sg * d, p[j] + n * sg * d], "@" + s, n * sg)
        for r, o in ((r0, -1), (r1, 1)):
            p = ring(r)
            for i in range(64):
                j = (i + 1) % 64
                nn = [(p[i] - c) * o, (p[j] - c) * o]
                g.poly([p[i] - n * d, p[j] - n * d, p[j] + n * d, p[i] + n * d], "@" + s, nn[0] + nn[1], normals=[F.unit(nn[0]), F.unit(nn[1]), F.unit(nn[1]), F.unit(nn[0])])
    for i in range(12):                                                 # zęby
        t = math.tau * i / 12
        e, m = a * math.cos(t) + b * math.sin(t), -a * math.sin(t) + b * math.cos(t)
        g.soft_hexa([[[c + e * u + m * v * (.026 if u < .15 else .017) + n * w_ for w_ in (-d, d)] for v in (-1, 1)] for u in (.140, .186)], "@zloto", b=.005)
    for i in range(5):
        t = math.tau * i / 5 + .3; e = a * math.cos(t) + b * math.sin(t)
        g.tube([c + e * .055, c + e * .112], .013, "zloto", 12)
    g.turn(*(c - n * .034), [(0, 0), (.036, 0), (.042, .006), (.042, .062), (.034, .068), (0, .072)], "bl_czerwona", 24, tuple(n))
    for a, b in ((-.125, -.105), (-.098, -.078)):                         # kotylion
        F.rb(g.front(.097), a, b, .012, .078, 0, .004, "@" + ("bl_czerwona" if a < -.1 else "bl_biala"), .002)
    g.turn(-.10, .078, .094, [(.022, 0), (.024, .006), (.016, .012), (0, .012)], "bl_czerwona", 16, (0, 0, 1))


@item
def zegar_zakladowy(g):
    """Zegar kontrolny na karty: wielka tarcza, dźwignia, szczelina i przegródki z kartami."""
    g.pad(-.24, .24, 0, .05, -.17, .17, "drewno_ciemne", .012)
    g.pad(-.20, .20, .045, .86, -.13, .13, "drewno_mahon", .016)
    g.pad(-.235, .235, .84, 1.22, -.15, .15, "drewno_mahon", .05); g.pad(-.255, .255, .815, .86, -.165, .165, "drewno_ciemne", .012)
    c = V(0, 1.04, .150)
    g.turn(*c, [(.165, 0), (.172, .010), (.164, .024), (.150, .026), (.146, .012)], "zloto", 40, (0, 0, 1)); g.turn(*c, [(.148, .008), (0, .009)], "papier", 40, (0, 0, 1))
    f = g.front(.1592)
    for i in range(12):
        t = math.tau * i / 12
        u, v = .126 * math.sin(t), 1.04 + .126 * math.cos(t)
        r = .009 if i % 3 == 0 else .005
        g.turn(*f.P(u, v, 0), [(r, 0), (0, .001)], "czarny", 12, (0, 0, 1))
    for t, L, w in ((math.radians(-122), .072, .0065), (math.radians(0), .110, .0045)):
        e = V(math.sin(t), math.cos(t), 0)
        g.tube([f.P(-e[0] * .018, 1.04 - e[1] * .018, .006), f.P(e[0] * L, 1.04 + e[1] * L, .006)], w, "czarny", 8)
    g.turn(*f.P(0, 1.04, .008), [(.013, 0), (.010, .006), (0, .007)], "zloto", 14, (0, 0, 1)); g.turn(*c, [(.146, .018), (0, .030)], "szyba", 36, (0, 0, 1))
    k = g.front(.13)
    F.rb(k, -.15, .15, .62, .79, -.002, .030, "@bl_czarna", .010); F.rb(k, -.075, .075, .735, .752, .026, .034, "@zloto", .003); k.box(-.062, .062, .740, .747, .034, .0345, "@czarny", "d")
    g.soft_hexa([[[V(x, .742 + y, .150 + y * .15 + z) for z in (0, .003)] for y in (0, .075)] for x in (-.045, .045)], "@papier", b=.0008)       # wsunięta karta
    F.rb(k, -.10, .10, .645, .700, .028, .036, "@ekran", .004)
    for i in range(4):
        F.rb(k, -.085 + i * .044, -.050 + i * .044, .653, .692, .036, .038, "@papier", .002); k.box(-.070 + i * .044, -.065 + i * .044, .658, .688, .038, .0385, "@czarny", "d")
    g.turn(.20, .70, .02, [(.030, 0), (.030, .014), (.018, .020), (0, .020)], "zloto", 18, (1, 0, 0)); g.tube([(.224, .70, .02), (.235, .70, .10), (.235, .60, .17)], .011, "chrom", 12, .03); g.ball(.235, .588, .176, .024, .024, .024, "bl_czerwona", 16, 10)
    for i in range(3):                                                  # przegródki na karty
        v = .13 + i * .155
        F.rb(k, -.165, .165, v, v + .075, -.002, .034, "@drewno_ciemne", .006)
        for j in range(5):
            if (i * 5 + j) % 7 == 3:
                continue
            u = -.130 + j * .065
            F.rb(k, u - .026, u + .026, v + .02, v + .118 + .008 * ((i + j) % 2), .008, .014, "@" + ("papier", "tk_krem", "papier", "tk_pudr")[(i + j) % 4], .002); k.box(u - .018, u + .010, v + .098, v + .102, .014, .0143, "@czarny", "d")
        F.rb(k, -.165, .165, v, v + .070, .022, .036, "@drewno_mahon", .005)
    g.turn(0, 1.215, 0, [(.030, 0), (.034, .01), (.066, .022), (.062, .050), (.036, .072), (0, .078)], "zloto", 26); g.ball(.0, 1.298, 0, .010, .010, .010, "zloto", 10, 6)      # dzwonek
    b = g.front(-.13, 0, True)
    F.rb(b, -.15, .15, .15, .75, 0, .006, "@drewno_ciemne", .004)


@item
def szafka_bhp(g):
    """Podwójna szafka ubraniowa: wgniecenia, kłódka, naklejki i wystający but."""
    w, d, h = .42, .26, 1.78
    g.pad(-w, w, .12, h, -d, d, "tk_zielen", .012)
    for x in (-w + .05, w - .05):
        for z in (-d + .05, d - .05):
            g.pad(x - .028, x + .028, 0, .13, z - .028, z + .028, "stal", .006)
    g.soft_hexa([[[V(x, h - .005 + y * (.10 if z < 0 else .015), z) for z in (-d, d)] for y in (0, 1)] for x in (-w, w)], "@tk_zielen", b=.006)
    f = g.front(d)
    for q, (a, b) in enumerate(((-w + .022, -.006), (.006, w - .022))):
        F.rb(f, a, b, .15, h - .035, -.004, .016, "@tk_zielen", .008)
        g.vents(g.front(d + .016), a + .08, b - .08, 1.46, 1.62, 5, .010); g.vents(g.front(d + .016), a + .08, b - .08, .24, .34, 4, .010)
        m = (a + b) / 2
        s = -1 if q == 0 else 1
        u = b - .055 if q == 0 else a + .055
        F.rb(f, u - .022, u + .022, .90, 1.05, .014, .022, "@stal", .003); g.tube([f.P(u, .925, .022), f.P(u, .945, .045), f.P(u, 1.005, .045), f.P(u, 1.025, .022)], .008, "chrom", 10, .012)
        for v in (.35, 1.40):
            g.turn(*(f.P((a + .006) if q == 0 else (b - .006), v, .012)), [(0, 0), (.009, 0), (.009, .07), (0, .07)], "stal", 10)
        F.rb(f, m - .055, m + .055, 1.28, 1.335, .014, .020, "@zloto" if q else "@papier", .003); f.box(m - .038, m + .030, 1.305, 1.311, .020, .0205, "@czarny", "d")
    u = -.061                                                            # kłódka tylko na jednej
    g.pad(-.090, -.034, .835, .895, d + .024, d + .050, "zloto", .008); g.tube([(-.080, .89, d + .037), (-.080, .925, d + .037), (-.044, .925, d + .037), (-.044, .89, d + .037)], .006, "chrom", 10, .016)
    # naklejki, kartka BHP, wystający rękaw i but na górze
    k = g.front(d + .016)
    g.decal_on(k, .21, .58, .30, .30, 1, .05, .002, "fabryka"); g.heart(k, -.29, 1.18, .030, "bl_czerwona", .0015); F.rb(k, -.20, -.12, 1.13, 1.18, 0, .002, "@zolty", .004); g.turn(*k.P(-.16, .72, 0), [(.040, 0), (0, .002)], "bl_niebieska", 20, (0, 0, 1)); g.turn(*k.P(-.16, .72, .002), [(.020, 0), (0, .002)], "papier", 16, (0, 0, 1))
    g.loft([(f.P(.005, .60, .010), V(.004, 0, 0), V(0, .060, 0)), (f.P(.015, .57, .045), V(.012, .004, .010), V(0, .056, 0)), (f.P(.022, .49, .058), V(.030, 0, 0), V(0, .010, .022)), (f.P(.024, .40, .056), V(.036, 0, 0), V(0, 0, .024)), (f.P(.024, .385, .055), V(.032, 0, 0), V(0, 0, .020))], "bl_niebieska", 16)       # rękaw przytrzaśnięty drzwiami
    y = h + .070
    for sg, x, r_ in ((1, -.20, .15), (1, -.06, -.25)):                      # kalosze na dachu szafki
        o = V(x, y - .02, -.03); a, b = V(math.sin(r_), 0, math.cos(r_)), V(math.cos(r_), 0, -math.sin(r_))
        g.loft([(o + a * .115 + V(0, .030, 0), b * .014, V(0, .012, 0)), (o + a * .100 + V(0, .036, 0), b * .040, V(0, .030, 0)), (o + a * .03 + V(0, .045, 0), b * .044, V(0, .042, 0)), (o - a * .03 + V(0, .060, 0), b * .040, V(0, .050, 0) + a * .02)], "zolty", 18)
        g.loft([(o - a * .045 + V(0, .012, 0), b * .040, a * .046), (o - a * .040 + V(0, .10, 0), b * .042, a * .046), (o - a * .040 + V(0, .21, 0), b * .050, a * .054), (o - a * .040 + V(0, .215, 0), b * .040, a * .044)], "zolty", 20); g.tube([o - a * .040 + V(0, .208, 0) + b * .051 * math.cos(t) + a * .055 * math.sin(t) for t in (math.tau * i / 20 for i in range(21))], .006, "bl_czerwona", 8, 1e-5)
        g.loft([(o + a * .118 + V(0, .008, 0), b * .024, V(0, .008, 0)), (o + a * .09 + V(0, .008, 0), b * .044, V(0, .010, 0)), (o - a * .07 + V(0, .008, 0), b * .042, V(0, .010, 0)), (o - a * .095 + V(0, .008, 0), b * .022, V(0, .008, 0))], "drewno_ciemne", 14)
    b = g.front(-d, 0, True)
    for x in (-.2, .2):
        F.rb(b, x - .16, x + .16, .20, h - .10, 0, .006, "@tk_zielen", .005)


@item
def tokarka_stolowa(g):
    """Tokarka na szafce: wrzeciennik, uchwyt, nóż, wióry i korby."""
    c, k = "bl_mieta", "stal"
    g.pad(-.52, .52, 0, .06, -.23, .23, "bl_czarna", .012)
    for a, b in ((-.50, -.20), (.18, .50)):                               # szafki nóg
        g.pad(a, b, .05, .56, -.20, .20, c, .018); F.rb(g.front(.20), a + .035, b - .035, .11, .51, -.002, .010, "@" + c, .010); g.knob(g.front(.20), b - .06, .33, .010, "bl_czarna", .015)
    F.rb(g.front(.20), -.20, .18, .18, .52, -.05, -.03, "@bl_czarna", .006)
    g.pad(-.55, .55, .545, .585, -.25, .27, "bl_czarna", .012); g.rbox(-.53, .53, .580, .592, .245, .268, "bl_czarna", .003)      # wanna na wióry
    for z in (-.065, .065):                                              # łoże z prowadnicami
        g.pad(-.48, .52, .58, .69, z - .035, z + .035, c, .008); g.rbox(-.48, .52, .688, .702, z - .030, z + .030, k, .003)
    for x in (-.05, .15, .35):
        g.rbox(x, x + .03, .60, .67, -.05, .05, c, .004)
    g.pad(-.53, -.17, .68, 1.03, -.17, .17, c, .035); g.pad(-.545, -.44, .60, 1.045, -.18, .18, c, .030)                                      # wrzeciennik
    f = g.front(.17)
    for u, v, r in ((-.40, .93, .034), (-.28, .93, .034)):                    # pokrętła biegów
        F.lathe(g, f.P(u, v, 0), f.n, [(r + .008, 0), (r + .008, .004), (r, .006), (r, .020), (r - .006, .024), (0, .024)], "@bl_czarna", 20); f.box(u - .003, u + .003, v, v + .030, .024, .026, "@bl_biala", "d")
    F.rb(f, -.43, -.25, .79, .86, 0, .005, "@zolty", .003); [f.box(-.415, -.27 - .02 * i, .840 - i * .016, .844 - i * .016, .005, .0055, "@czarny", "d") for i in range(3)]
    for i, s in enumerate(("bl_czerwona", "tk_zielen")):
        F.lathe(g, f.P(-.40 + i * .055, .735, 0), f.n, [(.020, 0), (.020, .006), (.015, .008), (.015, .018), (0, .020)], "@" + s, 16)
    y = .885                                                            # uchwyt z trzema szczękami i wałek w obróbce
    g.turn(-.17, y, 0, [(.055, 0), (.055, .02), (.112, .022), (.116, .030), (.116, .085), (.110, .092), (.030, .092)], k, 40, (1, 0, 0))
    for i in range(3):
        t = math.tau * i / 3 + .5
        e, m = V(0, math.cos(t), math.sin(t)), V(0, -math.sin(t), math.cos(t))
        g.soft_hexa([[[V(-.078 + x, y, 0) + e * a + m * b for b in (-.014, .014)] for a in (.026, .095)] for x in (0, .034)], "@bl_czarna", b=.004)
    g.turn(-.09, y, 0, [(.024, 0), (.024, .16), (.017, .165), (.017, .22), (.026, .25), (.030, .275), (.022, .30), (.013, .305), (.013, .345), (0, .345)], "zloto", 28, (1, 0, 0))
    g.pad(.30, .50, .695, .945, -.075, .075, c, .022); g.turn(.255, y, 0, [(0, 0), (.004, 0), (.022, .040), (.030, .042), (.030, .25), (0, .25)], k, 24, (1, 0, 0))      # konik
    g.turn(.50, y, 0, [(.060, 0), (.066, .008), (.060, .016), (0, .018)], "chrom", 26, (1, 0, 0)); g.tube([(.515, y + .045, 0), (.565, y + .050, 0)], .008, "bl_czarna", 10)
    g.pad(-.03, .19, .690, .755, -.13, .16, "bl_czarna", .014); g.pad(.02, .14, .75, .815, -.09, .11, c, .012); g.pad(.045, .115, .81, .862, .015, .085, k, .006); g.soft_hexa([[[V(.072 + x, .862 + yy, z) for z in (-.045 + .02 * (yy > 0), .075)] for yy in (0, .020)] for x in (0, .020)], "@bl_czarna", b=.002)      # suport z nożem
    f2 = g.front(.16)
    for x, r in ((.03, .052), (.135, .034)):                                # koła korbowe
        c0 = f2.P(x, .650 if r > .04 else .715, .004)
        g.tube([c0, c0 + V(0, 0, .035)], .009, k, 10)
        g.tube([c0 + V(r * math.cos(t), r * math.sin(t), .035) for t in (math.tau * i / 24 for i in range(25))], .0068, "chrom", 9, 1e-5)
        for i in range(3):
            t = math.tau * i / 3 + x * 9
            g.tube([c0 + V(0, 0, .035), c0 + V(r * math.cos(t), r * math.sin(t), .035)], .005, "chrom", 8)
        g.tube([c0 + V(r * .95, 0, .035), c0 + V(r * .95, 0, .072)], .0085, "bl_czerwona", 10)
    g.curve([(.10, .76, -.12), (.10, .95, -.16), (.07, 1.02, -.08), (.03, .975, -.01)], .0075, "pomarancz", 9)                                      # chłodziwo
    g.tube([(-.35, 1.03, -.12), (-.33, 1.20, -.12), (-.18, 1.30, -.08), (-.10, 1.24, -.03)], .008, "bl_czarna", 10, .04); g.turn(-.10, 1.255, -.03, [(.014, 0), (.018, .02), (.052, .07), (.048, .07), (0, .040)], "bl_czerwona", 22, (.35, -1, .35)); g.turn(-.078, 1.192, -.008, [(.030, 0), (0, .010)], "swiatlo", 16, (.35, -1, .35))
    r = random.Random(9)
    for i in range(16):                                                 # wióry
        x, z, t = r.uniform(-.15, .42), r.uniform(.10, .22), r.uniform(0, 6)
        q = [V(x + .012 * math.cos(t + a) + .004 * a * math.cos(t), .588 + .010 + .008 * math.sin(a * 1.0), z + .012 * math.sin(t + a)) for a in (j * .9 for j in range(9))]
        g.tube(q, .0026, ("zloto", "chrom")[i % 2], 5, .001)
    b = g.front(-.18, 0, True)
    g.vents(b, .28, .50, .72, .92, 5); g.cord(b, .46, .30)



# --- chłodnia ---
def unit3(a):
    return K.unit(a)


def ice_cubes(g, x0, x1, z0, z1, y, n, seed, s=.030):
    """Kruszony lód: przekrzywione kostki."""
    r = random.Random(seed)
    for _ in range(n):
        c = V(r.uniform(x0, x1), y + r.uniform(-.006, .014), r.uniform(z0, z1)); k = s * r.uniform(.7, 1.2)
        a = F.unit(V(r.uniform(-1, 1), r.uniform(-.4, .4), r.uniform(-1, 1))); b = F.unit(np.cross(a, V(.2, 1, .1))); e = np.cross(a, b)
        g.soft_hexa([[[c + (a * p + b * q + e * t) * k for t in (-1, 1)] for q in (-1, 1)] for p in (-1, 1)], "@szron" if r.random() < .6 else "@bl_blekit", b=.006)


@item
def labedz_z_lodu(g):
    """Rzeźba weselna: łabędź z lodu na tacy, z kałużą, która już się zaczęła."""
    g.pad(-.34, .34, 0, .05, -.27, .27, "drewno_ciemne", .014)
    for x in (-.26, .26):
        g.pad(x - .035, x + .035, -.0, .05, -.285, .285, "drewno_jasne", .008)
    g.pad(-.33, .33, .045, .085, -.26, .26, "chrom", .016); g.pad(-.29, .29, .075, .10, -.22, .22, "szron", .012)
    g.pad(-.20, .20, .095, .20, -.14, .14, "lod", .03)                     # cokół
    b = .20
    rings = []
    for x, r, h, y in ((-.27, .012, .012, .20), (-.24, .060, .055, .175), (-.14, .118, .105, .145), (0, .138, .128, .135), (.12, .112, .110, .145), (.19, .066, .078, .170), (.22, .020, .030, .185)):
        rings.append((V(x, b + y - .010, 0), V(0, 0, r), V(0, h, 0)))
    g.loft(rings, "lod", 26)
    g.snake([(.12, b + .17, 0), (.225, b + .25, 0), (.255, b + .36, 0), (.205, b + .455, 0), (.150, b + .545, 0), (.165, b + .635, 0), (.235, b + .660, 0)], [.062, .050, .040, .035, .033, .036, .040], "lod", 18)
    g.ball(.252, b + .652, 0, .056, .046, .043, "lod", 18, 11)
    g.loft([(V(.290, b + .648, 0), V(0, .024, 0), V(0, 0, .026)), (V(.335, b + .632, 0), V(0, .013, 0), V(0, 0, .018)), (V(.372, b + .616, 0), V(0, .005, 0), V(0, 0, .009))], "pomarancz", 14)
    for q in (-1, 1):
        g.ball(.272, b + .666, q * .036, .009, .010, .007, "czarny", 12, 8)
        root = V(.085, b + .185, q * .118)                                # skrzydło: lotki w wachlarzu, na nich dwie warstwy krótszych piór i bark
        for n_, l0, l1, w_, a0, a1, off, sl in ((9, .315, .235, .026, 158, 108, .000, "lod"), (8, .215, .165, .028, 162, 104, .016, "szron"), (6, .125, .110, .027, 166, 100, .030, "lod")):
            for i in range(n_):
                t = i / (n_ - 1); an = math.radians(a0 + (a1 - a0) * t); dr = V(math.cos(an), math.sin(an) * .92, q * (.10 + .30 * t)); K.feather(g, root + V(-.050 * (1 - t) + .010 * t, -.045 * (1 - t) + .030 * t, q * (off + .012 * t)), dr, V(0, -.25, q), l0 + (l1 - l0) * t + .012 * math.sin(i * 2.3), w_, sl, .10)
        g.ball(.090, b + .180, q * .128, .066, .058, .034, "lod", 20, 12)
    for i in range(4):                                                  # ogon
        g.loft([(V(-.23, b + .17, (i - 1.5) * .030), V(0, .018, 0), V(0, 0, .018)), (V(-.31, b + .225 + .012 * i, (i - 1.5) * .040), V(0, .012, 0), V(0, 0, .015)), (V(-.36, b + .275 + .014 * i, (i - 1.5) * .046), V(0, .003, 0), V(0, 0, .004))], "szron", 10)
    f = g.front(.14)
    g.heart(f, 0, .148, .036, "bl_czerwona", .002)
    for q in (-1, 1):                                                   # wstążka i róże
        g.pad(q * .24 - .030, q * .24 + .030, .095, .150, .150, .205, "bl_roz" if q > 0 else "bl_czerwona", .024); g.pad(q * .24 - .050, q * .24 - .010, .093, .108, .180, .225, "tk_zielen", .008); g.pad(q * .24 + .010, q * .24 + .050, .093, .108, .175, .215, "tk_zielen", .008)
    ice_cubes(g, -.26, .26, .16, .19, .108, 7, 3, .013); ice_cubes(g, -.26, .26, -.20, -.16, .108, 12, 4, .015)
    for x, z, r in ((-.30, .235, .030), (.22, .245, .022)):                # krople
        g.turn(x, .085, z, [(r, 0), (r * .8, .004), (0, .006)], "lod", 14)


@item
def mamut_w_lodzie(g):
    """Kudłaty mamut w bryle lodu na drewnianych płozach. Zamarzł w trakcie jedzenia loda, więc dalej jest zadowolony."""
    for z in (-.25, .25):
        g.pad(-.52, .52, 0, .075, z - .055, z + .055, "drewno_jasne", .012)
    for i in range(6):
        x = -.46 + i * .184
        g.pad(x - .075, x + .075, .070, .110, -.36, .36, "drewno_jasne", .008)
    y, r = .112, random.Random(11); hair = ("mamut", "mamut_ciemny", "mamut", "mamut_jasny")
    E = lambda x, v, ry, rz: (V(x, y + v, 0), V(0, ry, 0), V(0, 0, rz)); body = K.rings([E(-.345, .43, .015, .015), E(-.33, .42, .10, .085), E(-.26, .41, .185, .150), E(-.14, .42, .220, .180), E(0, .455, .235, .188), E(.12, .50, .215, .175), E(.21, .54, .150, .130), E(.26, .56, .06, .055)], 28, 4); K.skin(g, body, "mamut")
    for i, (x, z, sg) in enumerate(((-.21, .105, 0), (-.21, -.105, 0), (.10, .110, 0), (.10, -.110, 0))):                # nogi jak pnie, z pazurami
        L = lambda v, a, dx=0.0: (V(x + dx, y + v, z), V(a, 0, 0), V(0, 0, a * .96)); K.skin(g, K.rings([L(.004, .070), L(.02, .088), L(.07, .084), L(.16, .072, .005), L(.27, .080), L(.38, .090)], 20, 3), "mamut_ciemny", caps=True)
        for q in (-.55, 0, .55):
            g.ball(x + .078 * math.cos(q), y + .028, z + .078 * math.sin(q), .018, .022, .020, "kosc", 10, 7)
        for k in range(17):                                             # kudłate nogawki
            t = math.tau * k / 17 + i; K.strand(g, V(x + .070 * math.cos(t), y + .27, z + .070 * math.sin(t)), V(.25 * math.cos(t), -1, .25 * math.sin(t)), .14 + r.uniform(0, .06), .015, hair[(k * 3) % 4], .1)
    for row, (a, l, w) in enumerate(((84, .13, .017), (66, .15, .018), (48, .16, .019), (30, .17, .019), (12, .18, .019), (-6, .20, .018), (-20, .19, .016))):                  # futro w czterech rzędach, dolny jak frędzle dywanu
        for q in (-1, 1):
            for i in range(19):
                x = -.295 + i * .0285 + (row % 2) * .014 + r.uniform(-.009, .009); t = math.radians(a + r.uniform(-5, 5)); j = int(np.argmin(np.abs(body[:, 0, 0] - x))); c = body[j].mean(0); ry, rz = abs(body[j][0][1] - c[1]), abs(body[j][7][2] - c[2]); p = c + V(0, ry * math.sin(t) * .97, q * rz * math.cos(t) * .97); K.strand(g, p, V(-.30 + r.uniform(-.1, .1), -.60 - .16 * row, q * (.70 - .12 * row)), l + r.uniform(-.03, .035), w * r.uniform(.8, 1.2), hair[(i * 3 + row * 2 + i // 5) % 4], .55 - .05 * row)
    H = lambda x, v, ry, rz: (V(x, y + v, 0), V(-.02, ry, 0), V(0, 0, rz)); K.skin(g, K.rings([H(.12, .62, .02, .02), H(.14, .63, .115, .10), H(.21, .645, .165, .142), H(.29, .64, .155, .138), H(.35, .61, .095, .100), H(.385, .59, .03, .04)], 26, 4), "mamut")        # głowa z garbem
    for i in range(54):                                                 # czupryna
        t = math.tau * i / 54 * 3.4; k = .01 + .090 * (i / 54); K.strand(g, V(.215 + k * .8 * math.cos(t), y + .80 - k * .35, k * math.sin(t)), V(.55 * math.cos(t) + .1, .80 - i * .011, .75 * math.sin(t)), .10 + .022 * (i % 4), .013, ("mamut_ciemny", "mamut_ciemny", "mamut")[i % 3], .75)
    for q in (-1, 1):
        ear = [(V(.155, y + .70, q * .120), V(.030, .010, 0), V(0, .030, q * .005)), (V(.120, y + .695, q * .175), V(.062, .012, q * .02), V(0, .078, 0)), (V(.095, y + .670, q * .225), V(.066, .012, q * .02), V(0, .092, 0)), (V(.085, y + .640, q * .262), V(.030, 0, q * .01), V(0, .050, 0))]; K.skin(g, K.rings(ear, 18, 4), "mamut_ciemny", caps=True)
        g.ball(.135, y + .670, q * .222, .034, .058, .020, "mamut_roz", 14, 9)
        for i in range(5):
            K.strand(g, V(.10 + i * .012, y + .605 + .01 * i, q * (.235 - .012 * i)), V(-.1, -1, q * .3), .085, .016, hair[i % 4], .2)
        g.ball(.345, y + .690, q * .070, .030, .040, .032, "bl_biala", 20, 12); g.ball(.368, y + .688, q * .062, .013, .021, .017, "czarny", 14, 9); g.ball(.378, y + .698, q * .058, .004, .006, .005, "bl_biala", 8, 6)          # oczy z powiekami
        g.ball(.340, y + .707, q * .072, .034, .032, .036, "mamut_ciemny", 18, 10); K.tube(g, [(.352, y + .752, q * .030), (.352, y + .768, q * .070), (.325, y + .755, q * .110)], [.010, .014, .008], "mamut_ciemny", 8)
        g.ball(.355, y + .608, q * .088, .020, .018, .026, "mamut_roz", 12, 8)
        K.tube(g, [(.330, y + .560, q * .075), (.375, y + .480, q * .115), (.440, y + .455, q * .135), (.490, y + .505, q * .120), (.500, y + .580, q * .080)], [.030, .029, .025, .018, .005], "kosc", 14, 6)                   # ciosy
        g.turn(.330, y + .560, q * .075, [(.034, 0), (.036, .010), (.030, .022)], "mamut_ciemny", 14, (.45, -.8, q * .4))
    K.tube(g, [(.345, y + .620, 0), (.400, y + .560, 0), (.435, y + .600, 0), (.425, y + .680, 0), (.440, y + .745, 0), (.470, y + .762, 0)], [.062, .050, .041, .034, .029, .030], "mamut", 16, 7, lambda i: 1 + .055 * math.sin(i * 1.9))         # trąba z fałdami
    K.skin(g, K.rings([(V(.470, y + .700, 0), V(.003, 0, 0), V(0, 0, .003)), (V(.470, y + .790, 0), V(.030, 0, 0), V(0, 0, .030))], 16, 2), "drewno_jasne", caps=True)                     # rożek w trąbie
    for dx, dv, s_ in ((-.014, .806, "bl_roz"), (.012, .812, "pistacja"), (0, .842, "tk_krem")):
        g.ball(.470 + dx, y + dv, 0, .030, .028, .030, s_, 16, 10)
    K.tube(g, [(-.340, y + .47, 0), (-.375, y + .42, 0), (-.372, y + .33, .010)], [.022, .015, .010], "mamut_ciemny", 10)
    for i in range(6):
        t = math.tau * i / 6; K.strand(g, V(-.372, y + .335, .010), V(.4 * math.cos(t), -1, .4 * math.sin(t)), .075, .012, hair[i % 4], .1)
    K.ice_block(g, -.50, .535, y - .002, y + .925, -.335, .335, "bryla", 5, .045)
    f = g.front(.334)
    for pts in ([(-.44, .62), (-.38, .55), (-.40, .47), (-.31, .40)], [(-.38, .55), (-.30, .56)], [(.40, .90), (.37, .82), (.42, .74)], [(.10, .10), (.18, .16), (.16, .24)]):           # pęknięcia
        g.curve([f.P(a, y + b, -.012) for a, b in pts], .0028, "szron", 5, 4)
    for i in range(22):                                                 # pęcherzyki
        g.ball(r.uniform(-.42, .46), y + r.uniform(.05, .85), r.choice((-1, 1)) * r.uniform(.27, .31), *(r.uniform(.006, .014),) * 3, "szron", 8, 6)
    ice_cubes(g, -.48, .50, .325, .345, y + .010, 14, 7, .022); ice_cubes(g, -.48, .50, -.345, -.325, y + .010, 12, 8, .022)
    for x in (-.36, .075):                                                 # pasy transportowe
        F.rb(f, x - .022, x + .022, y - .035, y + .915, .004, .010, "@zolty", .002); F.rb(g.front(-.335, 0, True), -x - .022, -x + .022, y - .035, y + .915, .004, .010, "@zolty", .002); g.rbox(x - .022, x + .022, y + .930, y + .937, -.342, .342, "zolty", .002)
    F.rb(f, .030, .120, y + .33, y + .40, .008, .030, "@stal", .006); F.rb(f, .050, .100, y + .345, y + .385, .030, .036, "@bl_czerwona", .003)
    g.decal_on(f, -.17, y + .02, .22, .22, 5, -.06, .006, "chlodnia")


@item
def tort_lodowy(g):
    """Trzypiętrowy tort lodowy: polewa ścieka, na górze gałki i wafelek."""
    g.turn(0, 0, 0, [(0, 0), (.13, 0), (.13, .012), (.05, .025), (.035, .06), (.05, .075), (.25, .085), (.262, .092), (.262, .102), (0, .102)], "chrom", 36)
    y = .100
    for i, (r, h, s, t) in enumerate(((.215, .15, "bl_roz", "czekolada"), (.155, .13, "pistacja", "tk_krem"), (.100, .11, "tk_krem", "czekolada"))):
        g.turn(0, y, 0, [(0, 0), (r - .010, 0), (r, .010), (r, h - .016), (r - .016, h), (0, h)], s, 40)
        g.turn(0, y + h - .022, 0, [(r + .004, 0), (r + .007, .012), (r - .012, .030), (0, .031)], t, 40)      # polewa
        n = 11 - 2 * i
        for k in range(n):
            a = math.tau * k / n + i * .4
            L = (.045, .085, .030, .065, .050)[k % 5]
            p = V(math.cos(a), 0, math.sin(a)) * (r + .002)
            g.snake([p + V(0, y + h - .010, 0), p * 1.02 + V(0, y + h - .022 - L * .5, 0), p * 1.02 + V(0, y + h - .022 - L, 0)], [.014, .011, .014], t, 10)
        for k in range(16 - 3 * i):                                       # kleksy kremu u podstawy
            a = math.tau * (k + .5) / (16 - 3 * i)
            g.turn((r + .006) * math.cos(a), y - .002, (r + .006) * math.sin(a), [(0, 0), (.022, 0), (.024, .010), (.012, .022), (0, .032)], "papier", 12)
        rr = random.Random(i)
        for k in range(26 - 6 * i):                                       # posypka
            a, v = rr.uniform(0, math.tau), rr.uniform(.030, h * .55)
            p = V(math.cos(a) * (r + .001), y + v, math.sin(a) * (r + .001)); q = V(-math.sin(a), rr.uniform(-1, 1), math.cos(a)) * .007
            g.tube([p - q, p + q], .0028, rr.choice(["bl_czerwona", "zolty", "bl_mieta", "bl_niebieska"]), 6)
        y += h
    y += .008
    for x, z, s in ((-.042, .018, "bl_roz"), (.042, .020, "pistacja"), (0, -.040, "czekolada")):       # gałki
        g.ball(x, y + .034, z, .044, .042, .044, s, 18, 12); g.turn(x, y, z, [(.050, 0), (.052, .008), (.040, .016), (0, .016)], s, 16)
    g.ball(0, y + .085, .004, .042, .040, .042, "tk_krem", 18, 12)
    g.turn(.012, y + .108, 0, [(.040, 0), (.043, .006), (.038, .012), (.004, .105), (0, .107)], "drewno_jasne", 18, (.25, 1, .1))         # wafelek do góry nogami
    g.ball(-.040, y + .125, .024, .017, .017, .017, "bl_czerwona", 14, 9); g.curve([(-.040, y + .140, .024), (-.050, y + .165, .022), (-.068, y + .178, .026)], .002, "tk_zielen", 6)
    for a in (.9, 2.3, 4.0):                                              # parasolki koktajlowe
        p = V(math.cos(a) * .125, .100 + .15 + .13 + .002, math.sin(a) * .125)
        g.tube([p, p + V(.006, .085, 0)], .0022, "drewno_jasne", 6); g.turn(p[0] + .006, p[1] + .068, p[2], [(.034, 0), (.034, .002), (0, .022)], ("bl_czerwona", "zolty", "bl_niebieska")[int(a) % 3], 10)


@item
def skrzynka_ryb(g):
    """Skrzynka z lodem, a w niej ryby z różnymi minami i jeden homar."""
    w, d, h = .37, .25, .26
    g.pad(-w + .02, w - .02, 0, .05, -d + .02, d - .02, "bl_niebieska", .010)
    for a, b, c, e in ((-w, w, d - .028, d), (-w, w, -d, -d + .028), (-w, -w + .028, -d, d), (w - .028, w, -d, d)):
        g.pad(a, b, .02, h, c, e, "bl_niebieska", .010)
    for a, b, c, e in ((-w - .014, w + .014, d - .020, d + .014), (-w - .014, w + .014, -d - .014, -d + .020), (-w - .014, -w + .020, -d, d), (w - .020, w + .014, -d, d)):
        g.pad(a, b, h - .028, h + .006, c, e, "bl_niebieska", .009)
    for sg in (-1, 1):                                                  # uchwyty i żebra
        f = Facade(g, V(sg * w, 0, 0), V(sg, 0, 0), 1, 0, 1, "@bl_niebieska")
        F.rb(f, -.070, .070, .150, .195, -.004, .003, "@czarny", .010); F.rb(f, -.085, .085, .198, .215, -.002, .014, "@bl_niebieska", .005)
        k = g.front(sg * d, 0, sg < 0)
        for u in (-.27, .27):
            F.rb(k, u - .012, u + .012, .04, .22, -.002, .010, "@bl_niebieska", .004)
    g.decal_on(g.front(d), 0, .035, .20, .20, 12, .02, .003, "chlodnia")
    g.rbox(-w + .025, w - .025, .05, h - .045, -d + .025, d - .025, "szron", .01)
    ice_cubes(g, -w + .055, w - .055, -d + .055, d - .055, h - .040, 95, 21, .022)
    def fish(x, z, yaw, L, s, belly, look):
        c, n = V(math.cos(yaw), 0, math.sin(yaw)), V(-math.sin(yaw), 0, math.cos(yaw))
        o = V(x, h + .018, z)
        P = lambda a, b=0.0, q=0.0: o + c * a * L + V(0, b, 0) + n * q
        g.loft([(P(.50, .004), n * .010, V(0, .010, 0)), (P(.42, .004), n * .036, V(0, .034, 0)), (P(.20, .004), n * .056, V(0, .048, 0)), (P(-.08, 0), n * .050, V(0, .044, 0)), (P(-.32, 0), n * .024, V(0, .026, 0)), (P(-.42, 0), n * .010, V(0, .016, 0))], s, 20)
        for q in (-1, 1):                                                 # ogon, oczy, płetwy
            g.loft([(P(-.40, .002), n * .009, V(0, .010, 0)), (P(-.50, q * .030), n * .007, V(0, .020, 0) + c * .006), (P(-.58, q * .058), n * .002, V(0, .006, 0))], s, 10)
            e = P(.36, .026, q * .026); g.ball(*e, .015, .016, .015, "papier", 14, 9); g.ball(*(e + n * q * .009 + V(0, .006 * look, 0) + c * .004), .007, .008, .007, "czarny", 10, 7)
            g.loft([(P(.14, .0, q * .050), c * .022, V(0, .006, 0)), (P(.06, .002, q * .076), c * .024, V(0, .004, 0)), (P(-.02, .0, q * .094), c * .006, V(0, .002, 0))], belly, 10)
        g.loft([(P(.20, .044), c * .040, n * .005), (P(.06, .070), c * .036, n * .004), (P(-.06, .076), c * .006, n * .002)], belly, 10)
        g.curve([P(.49, -.006, .012), P(.505, .000 if look > 0 else -.014, 0), P(.49, -.006, -.012)], .0045, "bl_roz", 6)
    fish(-.14, -.115, .15, .36, "bl_blekit", "bl_niebieska", 1); fish(.13, -.045, math.pi - .2, .38, "bl_roz", "bl_czerwona", -1); fish(-.13, .035, -.12, .34, "pistacja", "tk_zielen", 1)
    x, z, q = .10, .125, "bl_czerwona"                                     # homar
    y = h + .022
    for i in range(6):
        g.ball(x - .045 - i * .026, y + .002, z - .002 * i, .024, .026 - .002 * i, .036 - .003 * i, q, 14, 9)
    g.ball(x, y + .006, z, .055, .034, .042, q, 18, 11)
    for s in (-1, 1):
        g.snake([(x + .035, y, z + s * .034), (x + .085, y + .012, z + s * .062), (x + .130, y + .030, z + s * .050)], [.012, .011, .012], q, 10); g.ball(x + .158, y + .040, z + s * .050, .034, .018, .026, q, 14, 9); g.ball(x + .190, y + .058, z + s * .043, .022, .010, .011, q, 12, 7)
        g.tube([(x + .040, y + .025, z + s * .014), (x + .052, y + .052, z + s * .018)], .004, q, 6); g.ball(x + .053, y + .057, z + s * .018, .010, .010, .010, "papier", 10, 7); g.ball(x + .061, y + .058, z + s * .018, .005, .005, .005, "czarny", 8, 6)
        g.curve([(x + .050, y + .016, z + s * .010), (x + .12, y + .095, z + s * .030), (x + .17, y + .115, z + s * .070)], .0025, q, 7)
        for i in range(3):
            g.curve([(x + .015 - i * .028, y, z + s * .036), (x + .015 - i * .032, y + .022, z + s * .064), (x + .010 - i * .034, y - .012, z + s * .086)], .005, q, 5)
    g.pad(-.32, -.27, h + .004, h + .034, .13, .18, "zolty", .014); g.pad(-.27, -.23, h + .002, h + .030, .16, .20, "zolty", .012)      # cytryny


@item
def wozek_szynek(g):
    """Wieszak masarski na kółkach: szynki w siatce, połeć boczku, salami i pęta kiełbas; na dole tace ze stekami."""
    w, d, h = .52, .27, 1.52; r = random.Random(3)
    for x in (-w, w):
        for z in (-d, d):
            g.turn(x, .050, z - .016, [(0, 0), (.044, 0), (.050, .006), (.050, .026), (.044, .032), (0, .032)], "guma", 20, (0, 0, 1)); g.turn(x, .050, z - .018, [(0, 0), (.022, 0), (.022, .036), (0, .036)], "bl_czerwona", 14, (0, 0, 1)); g.turn(x, .085, z, [(0, 0), (.030, 0), (.024, .025), (0, .025)], "stal", 14); g.pad(x - .010, x + .010, .045, .092, z - .026, z - .020, "stal", .002); g.pad(x - .010, x + .010, .045, .092, z + .020, z + .026, "stal", .002)
        g.tube([(x, .105, -d - .02), (x, .105, d + .02)], .020, "chrom", 14); g.tube([(x, .105, 0), (x, h, 0)], .021, "chrom", 16); g.ball(x, h + .002, 0, .028, .028, .028, "bl_czerwona", 16, 10)
        for s in (-1, 1):
            g.tube([(x, .115, s * d * .85), (x, .42, s * .012)], .012, "chrom", 10)
    g.tube([(-w, h - .03, 0), (w, h - .03, 0)], .021, "chrom", 16); g.tube([(-w, .105, 0), (w, .105, 0)], .018, "chrom", 12)
    g.pad(-w + .02, w - .02, .118, .136, -d, d, "stal", .006); g.pad(-w + .04, w - .04, .134, .150, -d + .03, d - .03, "bl_biala", .006)
    def hook(x, L=.10):
        g.curve([(x, h - .005, -.024), (x, h + .012, 0), (x, h - .015, .026), (x, h - .055, .008), (x, h - L, 0)], .005, "stal", 7)
    def tag(x, y, z, cell):
        g.curve([(x, y + .10, z - .03), (x + .015, y + .06, z), (x + .02, y + .03, z)], .0018, "sznur", 5); g.pad(x - .028, x + .068, y - .070, y + .035, z - .001, z + .003, "papier", .001); g.decal_on(g.front(z + .003), x + .02, y - .066, .088, .088, cell, 0, .001, "chlodnia")
    def ham(x, k, crust, cell, turn):
        hook(x); y = h - .09; c, s_ = math.cos(turn), math.sin(turn); P = lambda a, v, b: V(x + (a * c + b * s_) * k, y + v * k, (-a * s_ + b * c) * k); A = lambda a, v, b, ra, rb, tl=0.0: (P(a, v, b), V(ra * c, tl, -ra * s_) * k, V(rb * s_, 0, rb * c) * k)
        g.turn(*P(0, -.075, 0), [(0, 0), (.022, 0), (.026, .02), (.018, .05), (.024, .085), (.012, .097), (0, .098)], "kosc", 18)
        leg = K.rings([A(0, -.06, 0, .026, .024), A(0, -.10, 0, .036, .034), A(.004, -.18, 0, .058, .052), A(.012, -.27, .006, .096, .080), A(.018, -.36, .010, .118, .094), A(.014, -.44, .010, .112, .090), A(.006, -.505, .008, .078, .066), A(0, -.535, .006, .020, .018)], 30, 5); K.skin(g, leg, crust)
        q = P(.020, -.385, .066); n = unit3(V(s_, -.10, c)); u = unit3(np.cross((0, 1, 0), n)); v = np.cross(n, u); disc = lambda rx, ry, dd, i0=0: [q + u * rx * k * math.cos(t) * (1 + .05 * math.sin(3 * t)) + v * ry * k * math.sin(t) + n * dd * k for t in (math.tau * i / 28 for i in range(28))]
        K.skin(g, [disc(.086, .104, .000), disc(.088, .106, .018), disc(.080, .098, .030), disc(.074, .092, .032)], "tk_krem"); K.skin(g, [disc(.074, .092, .032), disc(.070, .087, .036), disc(.030, .036, .037)], "mieso"); K.skin(g, [disc(.030, .036, .037), disc(.027, .032, .044), disc(.020, .024, .046), disc(.012, .015, .040), disc(.001, .001, .036)], "kosc")          # przekrój: tłuszcz, mięso, kość
        for i in range(5):                                                # marmurek
            t = i * 1.3; a, b = .050 * math.cos(t), .062 * math.sin(t); g.curve([q + (u * a + v * b + n * .0375) * k, q + (u * (a * 1.15 + .010) + v * (b + .014) + n * .0375) * k, q + (u * a * .8 + v * (b + .026) + n * .0375) * k], .0022 * k, "tk_krem", 5, 3)
        m = len(leg)
        for o_ in range(8):                                               # siatka ze sznurka po skosie
            for sg in (-1, 1):
                pts = []
                for i in range(3, m - 1, 2):
                    j = (o_ * 30 / 8 + sg * (i - 3) * .75) % 30; a = int(j); pp = leg[i][a] * (1 - (j - a)) + leg[i][(a + 1) % 30] * (j - a); mid = leg[i].mean(0); pts.append(pp + unit3(pp - mid) * .003)
                keep = [p for p in pts if np.dot(p - q, n) < .012 * k or np.linalg.norm(p - q) > .105 * k]; K.tube(g, keep, .0040, "sznur", 4, 1, None, False)
        tag(x + .055 * k, y - .20 * k, .075 * k, cell)
    ham(-.345, 1.0, "szynka", 12, .25); ham(-.075, .92, "szynka_dymiona", 6, -.20)
    x = .145; hook(x, .08)                                                # połeć boczku w warstwach
    for i, (s_, t) in enumerate((("szynka_dymiona", .012), ("tk_krem", .016), ("mieso", .020), ("tk_krem", .012), ("mieso", .016), ("tk_krem", .010))):
        z = -.046 + sum((.012, .016, .020, .012, .016, .010)[:i]); g.pad(x - .070, x + .070, h - .56, h - .10, z, z + t, s_, .006, .002)
    g.curve([(x, h - .075, 0), (x - .03, h - .10, 0), (x, h - .13, .045), (x + .03, h - .10, 0), (x, h - .075, 0)], .0035, "sznur", 6)
    for x, k, sl in ((.285, 0, "salami"), (.350, 1, "szynka"), (.425, 1, "mieso")):
        hook(x, .07)
        if k == 0:                                                       # salami z pleśnią i sznurkiem
            K.lathe(g, (x, h - .60, 0), [(0, 0), (.020, .004), (.036, .03), (.040, .12), (.041, .30), (.038, .44), (.020, .485), (.006, .50)], "salami", 22, 4)
            for i in range(6):
                g.curve([V(x + .0425 * math.cos(t), h - .54 + i * .070 + .010 * math.sin(t), .0425 * math.sin(t)) for t in (math.tau * j / 10 for j in range(11))], .0022, "sznur", 4, 1)
            continue
        for s in (-1, 1):                                                # pęto: kiełbaski połączone supełkami, lekko splecione
            for i in range(5 if s > 0 else 4):
                y = h - .085 - i * .118; a = V(x + s * (.016 + .008 * math.sin(i * 2.1)), y, s * .030); K.tube(g, [a, a + V(s * .010, -.018, 0), a + V(s * .018, -.055, 0), a + V(s * .010, -.092, 0), a + V(0, -.108, 0)], [.007, .021, .025, .021, .007], sl, 14, 4); g.ball(*(a + V(0, -.113, 0)), .009, .008, .009, "sznur", 8, 6)
    for x0, seed in ((-.29, 1), (.09, 2)):                                 # tace ze stekami
        g.pad(x0 - .15, x0 + .15, .150, .162, -.17, .17, "bl_biala", .005)
        for a, b, c, e in ((-.15, .15, .155, .17), (-.15, .15, -.17, -.155), (-.15, -.135, -.17, .17), (.135, .15, -.17, .17)):
            g.pad(x0 + a, x0 + b, .152, .182, c, e, "bl_biala", .006)
        for i in range(4):
            z = -.105 + i * .068; o = V(x0 + (-1) ** i * .012, .172 + .006 * i, z); S_ = lambda f, v: [o + V(f * (.098 + .018 * math.cos(2 * t)) * math.cos(t), v + .020 * math.sin(t) * .5, f * (.052 + .010 * math.cos(t)) * math.sin(t)) for t in (math.tau * j / 24 for j in range(24))]
            K.skin(g, [S_(.94, 0), S_(1, .008), S_(1, .020), S_(.93, .027)], "tk_krem", caps=False); K.skin(g, [S_(.93, .027), S_(.88, .030), S_(.02, .031)], "mieso"); g.pad(*sorted((o[0] - .008, o[0] + .010)), o[1] + .028, o[1] + .036, z - .030, z + .012, "kosc", .004)
    g.pad(.30, .46, .150, .235, -.14, .10, "bl_niebieska", .016); g.pad(.295, .465, .228, .250, -.145, .105, "bl_biala", .010); g.curve([(.33, .245, .108), (.33, .205, .125), (.43, .205, .125), (.43, .245, .108)], .006, "bl_biala", 7)      # lodówka turystyczna masarza


@item
def wiadro_lodow(g):
    """Pięciolitrowe wiadro lodów pistacjowych z wbitą łyżką."""
    g.turn(0, 0, 0, [(0, 0), (.135, 0), (.142, .008), (.165, .27), (.176, .275), (.178, .300), (.166, .304), (.160, .285), (.154, .24), (0, .24)], "bl_biala", 40)
    f = g.front(0)
    for a0, a1, v0, v1, s in ((-1.05, 1.05, .055, .225, "pistacja"), (-1.05, 1.05, .215, .225, "bl_czerwona"), (-1.05, 1.05, .055, .065, "bl_czerwona")):         # etykieta owinięta wokół
        n = 18
        for i in range(n):
            t0, t1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
            R_ = lambda v: .1445 + (.1665 - .1445) * (v - .008) / .262 + (.0012 if s != "pistacja" else .0006)
            q = [V(R_(v) * math.sin(t), v, R_(v) * math.cos(t)) for t, v in ((t0, v0), (t1, v0), (t1, v1), (t0, v1))]
            g.poly(q, "@" + s, V(math.sin((t0 + t1) / 2), 0, math.cos((t0 + t1) / 2)))
    g.decal_on(g.front(.170), 0, .062, .155, .155, 8, 0, .002, "chlodnia")
    r = random.Random(2)
    g.turn(0, .235, 0, [(.158, 0), (.150, .035), (.10, .058), (0, .066)], "pistacja", 32)
    for i in range(7):                                                    # nabrane gałki i fale
        a = i * .9; g.ball(.085 * math.cos(a), .282, .085 * math.sin(a), .046, .030, .042, "pistacja", 14, 9)
    for i in range(12):
        a, q = r.uniform(0, 6.28), r.uniform(.02, .12)
        g.ball(q * math.cos(a), .312 - q * .15, q * math.sin(a), .011, .007, .008, "tk_oliwka" if i % 3 else "czekolada", 9, 6)
    a, b = V(.03, .285, .01), V(.115, .455, -.02)                             # gałkownica
    g.ball(*(a + V(0, .018, 0)), .040, .034, .040, "chrom", 18, 11); g.tube([a + V(.012, .034, 0), a * .35 + b * .65], .009, "chrom", 12); g.tube([a * .45 + b * .55, b], .016, "bl_czerwona", 14); g.ball(*b, .017, .017, .017, "bl_czerwona", 12, 8)
    for q in (-1, 1):                                                     # pałąk
        g.turn(q * .172, .250, 0, [(.020, 0), (.020, .008), (.010, .014), (0, .014)], "bl_czerwona", 14, (q, 0, 0))
    g.curve([(-.180, .250, 0), (-.176, .16, .11), (-.08, .115, .172), (.08, .115, .172), (.176, .16, .11), (.180, .250, 0)], .0045, "stal", 8); g.tube([(-.045, .108, .176), (.045, .108, .176)], .010, "drewno_jasne", 10)
    for a, L in ((.5, .07), (1.9, .045), (3.6, .09), (5.0, .05)):                # zacieki
        p = V(math.cos(a), 0, math.sin(a))
        g.snake([p * .172 + V(0, .302, 0), p * .182 + V(0, .285, 0), p * (.176 - L * .06) + V(0, .28 - L, 0)], [.012, .011, .014], "pistacja", 10)


@item
def lodziarka(g):
    """Zamrażarka z lodami: wygięta szyba, kuwety ze smakami i daszek w paski."""
    w, d = .62, .33
    for x in (-w + .09, w - .09):
        for z in (-d + .08, d - .08):
            g.turn(x, 0, z, [(0, 0), (.028, 0), (.030, .01), (.022, .06), (0, .06)], "guma", 14)
    g.pad(-w, w, .05, .78, -d, d, "bl_biala", .040); g.pad(-w - .010, w + .010, .05, .13, -d - .008, d + .010, "bl_mieta", .014)
    f = g.front(d)
    F.rb(f, -w + .05, w - .05, .17, .66, -.002, .010, "@bl_roz", .012)
    g.decal_on(f, .20, .185, .46, .46, 9, 0, .013, "chlodnia")
    u = -.33                                                              # rożek na boku
    g.loft([(f.P(u, .20, .016), V(.004, 0, 0), V(0, 0, .003)), (f.P(u, .40, .026), V(.066, 0, 0), V(0, 0, .020))], "drewno_jasne", 20)
    for q in (-1, 1):
        for i in range(3):
            g.tube([f.P(u + q * (.050 - i * .034), .36 + i * .012, .040), f.P(u + q * (.012 - i * .034) * .8, .29 - i * .010, .036)], .003, "drewno_ciemne", 5)
    for du, dv, s in ((-.036, .44, "bl_mieta"), (.036, .44, "tk_krem"), (0, .515, "czekolada")):
        g.ball(*f.P(u + du, dv, .022), .058, .056, .032, s, 20, 12)
    g.ball(*f.P(u + .01, .580, .026), .018, .018, .018, "bl_czerwona", 12, 8)
    g.pad(-w - .012, w + .012, .76, .815, -d - .010, d + .014, "chrom", .018)
    g.rbox(-w + .04, w - .04, .800, .822, -d + .05, d - .035, "szron", .004)
    for i, s in enumerate(("bl_roz", "pistacja", "tk_krem", "czekolada", "bl_blekit")):       # kuwety
        x = -.44 + i * .22
        for a, b, c, e in ((x - .098, x + .098, .235, .247), (x - .098, x + .098, -.20, -.188), (x - .098, x - .088, -.20, .247), (x + .088, x + .098, -.20, .247)):
            g.rbox(a, b, .818, .868, c, e, "chrom", .003)
        K.pile(g, x - .090, x + .090, -.190, .238, lambda u, v, i=i: .842 + (.052 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .45 + .012 * math.sin(v * 19 + 2.2 * math.sin(u * math.pi) + i) * math.sin(math.pi * u)), s, 14, 26)            # falowana masa
        rr = random.Random(i + 3)
        for k in range(9):                                                # dodatki: truskawki, pistacje, wafelki, wiórki, pianki
            px, pz = x + rr.uniform(-.062, .062), -.16 + k * .045 + rr.uniform(-.01, .01); py = .906
            if i == 0:
                g.ball(px, py, pz, .013, .012, .015, "bl_czerwona", 10, 7); g.ball(px, py + .010, pz - .008, .008, .004, .008, "tk_zielen", 7, 5)
            elif i == 1:
                g.ball(px, py, pz, .008, .007, .012, ("mamut", "tk_zielen")[k % 2], 9, 6)
            elif i == 2:
                g.rbox(px - .013, px + .013, py - .004, py + .004, pz - .013, pz + .013, "drewno_jasne", .002)
            elif i == 3:
                K.tube(g, [(px - .014, py, pz), (px, py + .006, pz + .008), (px + .014, py, pz + .004)], .0045, "drewno_ciemne", 6, 3)
            else:
                g.pad(px - .009, px + .009, py - .006, py + .010, pz - .009, pz + .009, ("bl_biala", "bl_roz")[k % 2], .005)
        g.pad(x - .040, x + .040, .868, .930, -.196, -.190, "bl_biala", .002); g.decal_on(g.front(-.190), x, .872, .054, .054, (6, 8, 12, 3, 0)[i], 0, .001, "chlodnia")
    for i in range(5):                                                    # łyżki w kuwetach
        x = -.44 + i * .22
        g.tube([(x + .03, .875, .02), (x + .045, .935, .10)], .007, "chrom", 9); g.ball(x + .046, .940, .104, .012, .012, .012, "bl_czerwona", 10, 7)
    n = 10                                                                # wygięta szyba
    prof = [V(0, .815, d - .010)] + [V(0, .84 + .235 * math.sin(t), -.05 + (d + .030) * math.cos(t)) for t in (math.pi / 2 * i / n for i in range(n + 1))]
    for a, b in zip(prof, prof[1:]):
        nn = F.unit(np.cross(b - a, V(-1, 0, 0)))
        g.poly([a + V(-w + .03, 0, 0), a + V(w - .03, 0, 0), b + V(w - .03, 0, 0), b + V(-w + .03, 0, 0)], "@szyba", nn if nn[2] + nn[1] > 0 else -nn)
    for q in (-1, 1):
        g.tube([p + V(q * (w - .03), 0, 0) for p in prof] + [V(q * (w - .03), 1.075, -d + .03)], .011, "chrom", 10); g.tube([(q * (w - .03), .80, -d + .03), (q * (w - .03), 1.42, -d + .03)], .016, "bl_biala", 12)
    g.pad(-w + .02, w - .02, 1.062, 1.085, -d + .01, -.03, "bl_biala", .008)
    m = 9                                                                 # daszek w paski
    for i in range(m):
        a, b = -w - .02 + (2 * w + .04) * i / m, -w - .02 + (2 * w + .04) * (i + 1) / m
        s = "bl_czerwona" if i % 2 == 0 else "papier"
        g.soft_hexa([[[V(x, 1.47 - .15 * t + q, -d + .01 + .50 * t) for t in (0, 1)] for q in (0, .016)] for x in (a, b)], "@" + s, b=.002)
        g.loft([(V((a + b) / 2, 1.330, -d + .512), V((b - a) / 2, 0, 0), V(0, 0, .008)), (V((a + b) / 2, 1.280, -d + .516), V((b - a) / 2 * .92, 0, 0), V(0, 0, .008)), (V((a + b) / 2, 1.262, -d + .516), V((b - a) / 2 * .5, 0, 0), V(0, 0, .006))], s, 14)
    for q in (-1, 1):
        g.tube([(q * (w - .03), 1.22, -d + .03), (q * (w - .03), 1.345, .13)], .009, "chrom", 9)
    b = g.front(-d, 0, True)
    g.vents(b, .10, .50, .16, .40, 7); g.cord(b, -.45, .22)


@item
def pingwin_roman(g):
    """Roman, pracownik miesiąca: pingwin w szaliku i czapce, z podkładką."""
    g.pad(-.24, .24, 0, .045, -.20, .20, "bl_blekit", .014); g.pad(-.215, .215, .04, .075, -.175, .175, "szron", .014)
    y = .072
    g.turn(0, y + .015, 0, [(0, 0), (.11, 0), (.165, .05), (.188, .17), (.178, .32), (.142, .45), (.10, .52), (0, .54)], "bl_czarna", 34, soft=True)
    g.ball(0, y + .255, .058, .148, .225, .142, "papier", 28, 18)
    g.ball(0, y + .635, 0, .138, .132, .130, "bl_czarna", 28, 18)
    for q in (-1, 1):
        g.ball(q * .052, y + .640, .072, .066, .078, .066, "papier", 20, 13); g.ball(q * .046, y + .655, .128, .019, .025, .014, "czarny", 14, 9); g.ball(q * .040, y + .664, .140, .006, .007, .004, "papier", 8, 6)
        g.loft([(V(q * .070, y + .012, .02), V(.040, 0, 0), V(0, .016, 0)), (V(q * .085, y + .014, .09), V(.060, 0, 0), V(0, .020, 0)), (V(q * .092, y + .010, .150), V(.066, 0, 0), V(0, .013, 0)), (V(q * .094, y + .006, .170), V(.050, 0, 0), V(0, .006, 0))], "zolty", 18)       # stopy
        g.tube([(q * .046 - .024, y + .708 + .004 * q, .118), (q * .046 + .024, y + .708 - .004 * q, .118)], .006, "bl_czarna", 8)
    g.loft([(V(0, y + .610, .115), V(.036, 0, 0), V(0, .022, 0)), (V(0, y + .600, .160), V(.028, 0, 0), V(0, .016, 0)), (V(0, y + .590, .205), V(.006, 0, 0), V(0, .005, 0))], "zolty", 18)
    g.snake([(-.165, y + .43, .0), (-.225, y + .33, .05), (-.205, y + .24, .13)], [.034, .046, .030], "bl_czarna", 16, flat=.6); g.snake([(.165, y + .43, 0), (.255, y + .46, .01), (.300, y + .56, .02)], [.034, .044, .020], "bl_czarna", 16, flat=.6)      # jedna macha
    g.tube([V(.146 * math.cos(t), y + .500 + .008 * math.sin(2 * t), .138 * math.sin(t)) for t in (math.tau * i / 32 for i in range(33))], .033, "bl_czerwona", 14, 1e-5)          # szalik
    for i in range(5):
        g.soft_hexa([[[V(.062 + .012 * i * .3 + a, y + .485 - i * .042 - b, .148 + .008 * min(i, 2) + c) for c in (0, .022)] for b in (0, .042)] for a in (0, .066)], "@papier" if i == 3 else "@bl_czerwona", b=.006)
    for i in range(5):
        g.tube([(.070 + i * .0135, y + .278, .176), (.071 + i * .0145, y + .246, .176)], .0045, "bl_czerwona", 6)
    g.turn(0, y + .715, -.006, [(.128, 0), (.134, .012), (.134, .038), (.124, .048), (.112, .075), (.070, .125), (0, .150)], "bl_niebieska", 30); g.turn(0, y + .712, -.006, [(.130, 0), (.141, .010), (.141, .040), (.130, .050)], "papier", 30); g.ball(0, y + .880, -.006, .038, .038, .038, "papier", 16, 11)      # czapka z pomponem
    c, n = V(-.150, y + .275, .185), F.unit(V(-.10, .35, 1)); a = F.unit(np.cross(V(0, 1, 0), n)); b = np.cross(n, a)      # podkładka z grafikiem
    g.soft_hexa([[[c + a * u + b * v + n * q for q in (0, .010)] for v in (-.080, .080)] for u in (-.058, .058)], "@drewno_jasne", b=.004); g.soft_hexa([[[c + a * u + b * v + n * q for q in (.009, .012)] for v in (-.070, .062)] for u in (-.049, .049)], "@papier", b=.001); g.soft_hexa([[[c + a * u + b * v + n * q for q in (.008, .020)] for v in (.060, .086)] for u in (-.022, .022)], "@stal", b=.003)
    for i in range(4):
        g.soft_hexa([[[c + a * u + b * (v + .036 - i * .024) + n * q for q in (.0118, .0125)] for v in (0, .005)] for u in (-.036, .030 - .012 * (i % 2))], "@czarny", b=.0003)
    ice_cubes(g, -.18, -.14, .10, .14, y + .008, 3, 5, .015); ice_cubes(g, .16, .19, -.12, -.05, y + .008, 4, 6, .015)
    f = g.front(.200)
    F.rb(f, -.095, .095, .008, .040, -.002, .006, "@zloto", .003); f.box(-.075, .075, .026, .029, .006, .0065, "@czarny", "d"); f.box(-.050, .050, .017, .0195, .006, .0065, "@czarny", "d")



def coffin_outline(q=0.0):
    """Klasyczny obrys trumny (wąskie nogi, szerokie ramiona), narożniki zaokrąglone; q = cofnięcie do środka."""
    c = [V(-.98, 0, -.20), V(.45, 0, -.315), V(.98, 0, -.225), V(.98, 0, .225), V(.45, 0, .315), V(-.98, 0, .20)]
    out, n = [], len(c)
    e = []                                                              # krawędzie odsunięte do środka i ich przecięcia
    for a, b in zip(c, c[1:] + c[:1]):
        t = F.unit(b - a); e.append((a - V(t[2], 0, -t[0]) * q, t))
    k = []
    for (a, t), (b, u) in zip(e[-1:] + e[:-1], e):
        det = t[0] * -u[2] + u[0] * t[2]; w = b - a; k.append(a + t * ((w[0] * -u[2] + u[0] * w[2]) / det))
    c = k
    for i in range(n):
        a, b, d = c[i - 1], c[i], c[(i + 1) % n]
        r = .16 if i in (1, 4) else .035
        p, s_ = b + F.unit(a - b) * r, b + F.unit(d - b) * r
        for t in (0, .25, .5, .75, 1.0):
            out.append(p * (1 - t) ** 2 + b * 2 * t * (1 - t) + s_ * t * t)
    N = []
    for i in range(len(out)):
        t = F.unit(out[(i + 1) % len(out)] - out[i - 1]); N.append(V(t[2], 0, -t[0]))
    return out, N


def prism(g, levels, slot, top=True, bottom=True, inside=False):
    """Bryła o obrysie trumny: levels = [(y, cofnięcie)]. inside = ścianki widoczne od środka."""
    R = [coffin_outline(q) for _, q in levels]
    sg = -1 if inside else 1
    for k in range(len(levels) - 1):
        (y0, q0), (y1, q1) = levels[k], levels[k + 1]
        A, N = R[k]; B, _ = R[k + 1]
        for i in range(len(A)):
            j = (i + 1) % len(A)
            m = [F.unit(n_ * (y1 - y0) + V(0, q1 - q0, 0)) * sg for n_ in (N[i], N[j])]
            g.poly([A[i] + V(0, y0, 0), A[j] + V(0, y0, 0), B[j] + V(0, y1, 0), B[i] + V(0, y1, 0)], "@" + slot, m[0] + m[1], normals=[m[0], m[1], m[1], m[0]])
    for on, k, d in ((top, -1, 1), (bottom, 0, -1)):
        if on:
            g.poly([p + V(0, levels[k][0], 0) for p in R[k][0]], "@" + slot, V(0, d * sg if not inside else 1, 0))


def rim(g, y, q0, q1, slot):
    A, B = coffin_outline(q0)[0], coffin_outline(q1)[0]
    for i in range(len(A)):
        j = (i + 1) % len(A)
        g.poly([p + V(0, y, 0) for p in (A[i], A[j], B[j], B[i])], "@" + slot, V(0, 1, 0))


def trumna_dol(g, turbo):
    c, tr = ("bl_czarna", "bl_czerwona") if turbo else ("drewno_mahon", "drewno_ciemne")
    prism(g, [(.035, .012), (.045, -.004), (.075, -.004), (.090, .012), (.105, .022)], tr, False)
    prism(g, [(.100, .020), (.325, .004)], c, False, False)
    prism(g, [(.318, .006), (.326, -.012), (.346, -.012), (.352, -.006)], tr, False, False)
    rim(g, .352, -.006, .034, tr)
    prism(g, [(.110, .046), (.352, .034)], "satyna", False, False, True)
    B = coffin_outline(.044)[0]; g.poly([p + V(0, .112, 0) for p in B], "@satyna", V(0, 1, 0))
    for x in (-.78, .80):
        for z in (-.13, .13):
            g.turn(x, 0, z * (1.0 if x > 0 else .9), [(0, 0), (.026, 0), (.036, .012), (.030, .030), (.040, .042), (0, .042)], "zloto", 18)
    for s in (-1, 1):                                                   # uchwyty: sztaba na wspornikach, po trzy z boku
        for x0, x1 in ((-.78, -.44), (-.17, .17), (.52, .80)):
            hw = lambda x: .20 + (x + .98) / 1.43 * .115 if x < .45 else .315 - (x - .45) / .53 * .09
            a, b = V(x0, .215, s * (hw(x0) + .030)), V(x1, .215, s * (hw(x1) + .030))
            g.tube([a - (b - a) * .06, b + (b - a) * .06], .0125, "zloto" if not turbo else "chrom", 14)
            for p in (a, b):
                n = V(0, 0, s)
                g.turn(*(p - n * .046), [(.030, 0), (.032, .006), (.022, .012), (.012, .018), (.012, .046), (0, .050)], "zloto" if not turbo else "chrom", 18, tuple(n))
                g.ball(*(p + (p - (a + b) / 2) * .16), .017, .017, .017, "zloto" if not turbo else "chrom", 14, 9)
    if turbo:                                                           # płomienie na bokach
        for s in (-1, 1):
            hw = lambda x: .20 + (x + .98) / 1.43 * .115 + .0015 if x < .45 else .3165 - (x - .45) / .53 * .09
            for slot, k, e in (("zolty", 1.0, 0), ("pomarancz", .74, .0016), ("bl_czerwona", .46, .0032)):
                for i in range(5):
                    L = (.74, 1.12, .86, 1.24, .70)[i] * (.35 + .65 * k); yc = .137 + i * .041; m = 22; row = []
                    for j in range(m + 1):
                        t = j / m; x = .945 - L * t; h = (.0235 if t < .25 else .0235 * (1 - ((t - .25) / .75) ** 1.3)) * (.35 + .65 * k); y = yc + .013 * math.sin(t * 7 + i * 1.7) * min(t * 3, 1)
                        row.append([V(x, v, s * (hw(x) - (.325 - v) * .072 + .0025 + e)) for v in (y - h, y + h)])
                    for a, b in zip(row, row[1:]):
                        g.poly([a[0], b[0], b[1], a[1]], "@" + slot, V(0, 0, s))

def trumna_wieko(g, turbo, y=.354):
    c, tr = ("bl_czarna", "bl_czerwona") if turbo else ("drewno_mahon", "drewno_ciemne")
    prism(g, [(y, -.006), (y + .006, -.014), (y + .026, -.014), (y + .036, -.002)], tr, False, True)
    prism(g, [(y + .034, .004), (y + .110, .052), (y + .122, .066)], c, False, False)
    prism(g, [(y + .118, .058), (y + .128, .050), (y + .138, .058)], tr, True, False)
    prism(g, [(y + .136, .078), (y + .185, .118), (y + .196, .135), (y + .200, .160)], c, True, False)
    t = y + .200
    if turbo:                                                           # pasy wyścigowe, spojler, wlot powietrza
        for z in (-.055, .055):
            g.box(-.80, .78, t, t + .003, z - .030, z + .030, "@bl_biala")
        g.pad(.20, .46, t, t + .075, -.075, .075, "bl_czerwona", .022)
        k = Facade(g, V(.198, t, 0), V(-1, 0, 0), 1, 0, 1, "@stal"); F.rb(k, -.055, .055, .018, .058, 0, .005, "@czarny", .002)
        for z in (-.12, .12):
            g.soft_hexa([[[V(x + b * .035, t - .02 + b * .13, z + e) for e in (-.010, .010)] for b in (0, 1)] for x in (-.80, -.72)], "@bl_czarna", b=.004)
        g.pad(-.85, -.66, t + .105, t + .128, -.225, .225, "bl_czerwona", .010)
        for z in (-.232, .232):
            g.pad(-.86, -.65, t + .080, t + .155, z - .010, z + .010, "bl_czarna", .006)
    else:                                                               # gałązka laurowa i tabliczka
        c0 = V(-.36, t, 0)
        for q in (-1, 1):                                               # wieniec laurowy
            sp = [c0 + V(-.125 * math.cos(a), .006, q * .125 * math.sin(a)) for a in (math.radians(8 + i * 18) for i in range(9))]
            g.curve(sp, .0055, "zloto", 8)
            for i, p in enumerate(sp[1:]):
                tg = F.unit(sp[i + 1] - sp[i]); sd = np.cross(tg, V(0, 1, 0))
                for w in (-1, 1):
                    d = F.unit(tg + sd * w * .75 + V(0, .16, 0)) * .056; b = F.unit(np.cross(d, V(0, 1, 0)))
                    g.loft([(p + d * k, b * r, V(0, r * .32, 0)) for k, r in ((0, .001), (.25, .010), (.5, .0135), (.78, .009), (1, .001))], "zloto", 12)
            g.ball(*(c0 + V(-.135, .010, q * .018)), .010, .009, .010, "bl_czerwona", 12, 7)
        g.pad(.15, .49, t - .002, t + .008, -.095, .095, "zloto", .005)
    # listwy narożne i ćwieki na wieku
    for x, z in ((-.86, 0), (.84, 0)):
        g.turn(x, y + .134, z * .9, [(.020, 0), (.022, .006), (.012, .016), (0, .018)], "chrom" if turbo else "zloto", 18)


def spioch(g):
    """Co jest w środku: poduszka, kocyk, miś, termos i kapcie. Kierownik uciął tu drzemkę."""
    g.pad(.52, .88, .115, .215, -.155, .155, "tk_biel", .045, .018)
    g.pad(-.86, .30, .112, .185, -.150, .150, "tk_zielen", .030, .014)
    for i in range(6):                                                  # krata na kocu
        x = -.76 + i * .19; g.pad(x - .010, x + .010, .190, .2005, -.140, .140, "tk_musztarda", .003)
    g.pad(.20, .34, .175, .208, -.160, .160, "tk_krem", .014)
    c = V(.47, .235, -.01)                                              # miś w szlafmycy
    g.ball(*(c + V(-.12, -.03, 0)), .13, .062, .082, "futro", 20, 12); g.ball(*c, .078, .072, .082, "futro", 22, 13); g.ball(*(c + V(-.012, .058, 0)), .030, .024, .034, "tk_krem", 16, 10); g.ball(*(c + V(-.006, .082, 0)), .010, .007, .012, "czarny", 12, 7)
    for s in (-1, 1):
        g.ball(*(c + V(.040, .036, s * .066)), .026, .022, .028, "futro", 14, 9); g.curve([c + V(.030, .066, s * .020), c + V(.022, .070, s * .032), c + V(.030, .064, s * .044)], .0035, "czarny", 6)
        g.snake([c + V(-.07, .0, s * .075), c + V(-.12, .035, s * .085), c + V(-.19, .030, s * .055)], [.026, .024, .028], "futro", 12)
    g.snake([c + V(.055, .02, 0), c + V(.115, .02, .01), c + V(.165, -.03, .06), c + V(.175, -.055, .11)], [.066, .048, .026, .012], "bl_niebieska", 16); g.ball(*(c + V(.175, -.055, .125)), .022, .022, .022, "tk_biel", 12, 8)
    for z in (-.075, .035):                                             # kapcie w nogach
        g.loft([(V(-.60, .195, z), V(0, 0, .002), V(0, .002, 0)), (V(-.62, .205, z), V(0, 0, .036), V(0, .014, 0)), (V(-.70, .215, z), V(0, 0, .040), V(0, .022, 0)), (V(-.78, .222, z), V(0, 0, .046), V(0, .034, 0)), (V(-.845, .215, z), V(0, 0, .034), V(0, .024, 0)), (V(-.862, .212, z), V(0, 0, .002), V(0, .002, 0))], "tk_bordo", 18); g.ball(-.79, .262, z, .017, .014, .017, "tk_krem", 12, 8)


def trumna(g, turbo, part):
    if part != "wieko":
        trumna_dol(g, turbo)
        k = Facade(g, V(-.98 - .0065, 0, 0), V(-1, 0, 0), 1, 0, 1, "@stal")
        g.cell(k, 0, .125, .185, .185, ("pogrzeb", 13 if turbo else 10), .012)
        if turbo:                                                       # tylne światła i wydechy
            for q in (-1, 1):
                g.turn(*k.P(q * .125, .285, .006), [(.022, 0), (.024, .006), (.018, .012), (0, .014)], "bl_czerwona", 18, (-1, 0, 0)); g.turn(*k.P(q * .115, .070, -.03), [(0, .02), (.018, .02), (.018, .095), (.024, .095), (.024, 0)], "chrom", 18, (-1, 0, 0))
    if part == "dol":
        spioch(g)
    if part != "dol":
        trumna_wieko(g, turbo)
        if not turbo:
            f = Facade(g, V(.32, .5630, 0), V(0, 0, 1), 1, 0, 1, "@stal"); f.P = lambda u, v, d: V(.32 + u, .5630 + d, -v); f.n = V(0, 1, 0)
            g.cell(f, 0, -.14, .28, .28, ("pogrzeb", 10), .0012)


@item
def trumna_debowa(g):
    """Model Dąb 3000: mahoniowe boki, złote uchwyty, laur na wieku. Wieko tylko położone."""
    trumna(g, False, "")


@item
def trumna_debowa_dol(g):
    trumna(g, False, "dol")


@item
def trumna_debowa_wieko(g):
    trumna(g, False, "wieko")


@item
def trumna_turbo(g):
    """"Ostatnia Jazda": czarna, z płomieniami, spojlerem i dwoma wydechami."""
    trumna(g, True, "")


@item
def trumna_turbo_dol(g):
    trumna(g, True, "dol")


@item
def trumna_turbo_wieko(g):
    trumna(g, True, "wieko")


@item
def urna(g):
    """Urna na marmurowej podstawie, z uchwytami i karteczką, że to nie kawa."""
    g.pad(-.13, .13, 0, .035, -.13, .13, "marmur", .010)
    g.turn(0, .034, 0, [(0, 0), (.080, 0), (.084, .010), (.060, .022), (.040, .040), (.046, .052), (.034, .060), (.060, .085), (.110, .135), (.132, .195), (.130, .245), (.104, .290), (.074, .308), (.072, .318), (.086, .326), (.086, .334), (0, .334)], "fortepian", 36)
    for y, r in ((.168, .1225), (.300, .124)):
        g.curve([V(r * math.cos(t), y, r * math.sin(t)) for t in (math.tau * i / 28 for i in range(28))], .0045, "zloto", 8, 2, True)
    g.turn(0, .368, 0, [(0, 0), (.090, 0), (.092, .008), (.070, .030), (.036, .050), (.020, .056), (.018, .068), (.030, .082), (.024, .100), (0, .106)], "fortepian", 32); g.curve([V(.091 * math.cos(t), .373, .091 * math.sin(t)) for t in (math.tau * i / 28 for i in range(28))], .0045, "zloto", 8, 2, True)
    for s in (-1, 1):
        g.snake([V(s * .098, .322, 0), V(s * .165, .345, 0), V(s * .182, .290, 0), V(s * .150, .235, 0), V(s * .126, .225, 0)], [.009, .010, .011, .010, .008], "zloto", 12); g.ball(s * .172, .340, 0, .014, .014, .014, "zloto", 12, 8)
        g.turn(s * .125, .228, 0, [(.018, 0), (.016, .006), (0, .010)], "zloto", 14, (s, 0, 0))
    f = g.front(.132)
    g.cell(f, 0, .155, .135, .135, ("pogrzeb", 11), .002)
    g.curve([V(.079 * math.cos(t), .318, .079 * math.sin(t)) for t in (math.tau * i / 24 for i in range(24))], .0035, "sznur", 8, 2, True)
    for s in (-1, 1):
        g.curve([V(s * .030, .316, .074), V(s * .044, .306, .108), V(s * .052, .280, .1335)], .0025, "sznur", 7); g.ball(s * .052, .279, .1345, .005, .005, .003, "zloto", 10, 6)


@item
def wieniec(g):
    """Wieniec na sztaludze: świerkowe gałązki, róże i szarfa od kolegów z pracy."""
    C = V(0, .86, .02); tl = V(0, -.18, 1); tl = F.unit(tl); up = F.unit(V(0, 1, .18)); rt = V(1, 0, 0)
    P = lambda r, t, d=0.0: C + (rt * math.cos(t) + up * math.sin(t)) * r + tl * d
    for s in (-1, 1):                                                   # sztaluga
        g.snake([V(s * .34, .012, .14), V(s * .19, .80, -.01), V(s * .07, 1.50, -.15)], [.015, .015, .013], "drewno_ciemne", 12)
        g.turn(s * .34, 0, .14, [(0, 0), (.024, 0), (.024, .02), (0, .026)], "guma", 14)
    g.snake([V(0, .012, -.40), V(0, .80, -.24), V(0, 1.44, -.13)], [.015, .015, .013], "drewno_ciemne", 12); g.turn(0, 0, -.40, [(0, 0), (.024, 0), (.024, .02), (0, .026)], "guma", 14)
    g.snake([V(-.27, .40, .075), V(0, .40, .08), V(.27, .40, .075)], [.013, .013, .013], "drewno_ciemne", 12); g.ball(0, 1.50, -.145, .080, .022, .024, "drewno_ciemne", 16, 10)
    r_ = random.Random(5)
    g.curve([P(.31, math.tau * i / 30) for i in range(30)], .046, "tk_zielen", 14, 2, True)
    for i in range(330):                                                # igły i gałązki
        t = math.tau * i / 330 + r_.uniform(-.03, .03); a = r_.uniform(-.9, math.pi + .9)
        rad = P(1, t) - C; o = P(.31, t) + rad * .036 * math.cos(a) + tl * .036 * math.sin(a)
        tang = F.unit(-rt * math.sin(t) + up * math.cos(t)); d = F.unit(rad * math.cos(a) + tl * math.sin(a) + tang * 1.05) * r_.uniform(.075, .105); w = F.unit(np.cross(d, rad * math.cos(a) + tl * math.sin(a)))
        nr = F.unit(np.cross(w, d))
        g.loft([(o, w * .003, nr * .002), (o + d * .35, w * .013, nr * .005), (o + d * .75, w * .010, nr * .004), (o + d, w * .001, nr * .001)], ("tk_zielen", "tk_oliwka", "kafle_piec")[i % 3], 7)
    def ell(c, a, b, n_, slot):                                          # płatek: spłaszczona elipsoida w dowolnym ustawieniu
        g.loft([(c - a * math.cos(math.pi * i / 6), b * max(math.sin(math.pi * i / 6), .01), n_ * max(math.sin(math.pi * i / 6), .01)) for i in range(7)], slot, 10, False)
    def rose(p, n, k, slot):
        u = F.unit(np.cross(n, V(0, 1, .01))); v = np.cross(n, u)
        g.ball(*(p + n * .016 * k), .015 * k, .015 * k, .015 * k, slot, 12, 8)
        for ring, (m, rr, h, sz, op) in enumerate(((3, .012, .020, .016, .25), (4, .023, .014, .020, .55), (6, .036, .004, .024, 1.0))):
            for j in range(m):
                t = math.tau * j / m + ring * .7; e = u * math.cos(t) + v * math.sin(t); w = np.cross(n, e); ax = F.unit(n * (1 - op * .75) + e * op)
                ell(p + (e * rr + n * h) * k, w * sz * k, ax * .019 * k, np.cross(w, ax) * .0055 * k, slot)
    for i, t in enumerate((-2.45, -2.02, -1.57, -1.12, -.69, .75, 1.57, 2.4)):
        rose(P(.31 + (.02 if i % 2 else -.015), t, .080), tl, 1.45 if i < 5 else 1.25, ("bl_czerwona", "bl_biala", "bl_roz")[i % 3])
    for i in range(16):                                                 # jagody
        t = r_.uniform(0, math.tau); p = P(.31 + r_.uniform(-.045, .045), t, .088); g.ball(*p, .012, .012, .012, "bl_czerwona", 10, 7)
    for s in (-1, 1):                                                   # szarfa: dwa ogony i kokarda
        g.soft_hexa([[[P(0, 0) + rt * (s * (.045 + .10 * q) + a * .058) + up * (-.33 - .34 * q) + tl * (.105 + .03 * q + b * .004) for b in (0, 1)] for a in (-1, 1)] for q in (0, 1)], "@bl_biala", b=.0015)
        g.snake([P(0, 0, .115) - up * .31, P(0, 0, .135) + rt * s * .075 - up * .265, P(0, 0, .120) + rt * s * .125 - up * .300, P(0, 0, .125) + rt * s * .075 - up * .335, P(0, 0, .115) - up * .315], [.012, .024, .028, .024, .012], "bl_biala", 12, 5, .5)
    g.ball(*(P(0, 0, .130) - up * .312), .026, .028, .020, "bl_biala", 14, 9)
    F.rb(g.front(.088), -.20, .20, .345, .465, 0, .010, "@bl_biala", .004); g.cell(g.front(.098), 0, .30, .30, .30, ("pogrzeb", 9), .0015)


@item
def fisharmonia(g):
    """Fisharmonia: rzeźbiona nadstawa, dwa manuały, registry, miechy z pedałami i nuty."""
    c, e = "drewno_mahon", "drewno_ciemne"
    g.pad(-.66, .66, 0, .07, -.25, .27, e, .012); g.pad(-.62, .62, .06, .72, -.23, .10, c, .014)
    g.pad(-.66, .66, .70, .765, -.25, .30, e, .014)
    for s in (-1, 1):
        g.pad(s * .60 - .045, s * .60 + .045, .06, .98, -.24, .28, c, .016)
        g.turn(s * .60, .06, .255, [(0, 0), (.040, 0), (.044, .02), (.026, .05), (.034, .16), (.040, .30), (.026, .44), (.040, .52), (.044, .56), (0, .58)], e, 22)
        g.ball(s * .60, .985, .235, .048, .030, .055, e, 18, 10)
    for lv, (y, z) in enumerate(((.775, .165), (.845, .045))):          # dwa manuały
        g.box(-.55, .55, y - .02, y, z - .11, z + .085, "@" + e)
        n = 29; w = 1.06 / n
        for i in range(n):
            x = -.53 + (i + .5) * w; dn = .008 if (i, lv) in ((11, 0), (17, 1)) else 0
            g.pad(x - w / 2 + .0012, x + w / 2 - .0012, y, y + .020 - dn, z - .070, z + .080, "gips", .003)
            if i % 7 not in (2, 6) and i < n - 1:
                g.pad(x + w / 2 - .0085, x + w / 2 + .0085, y + .012, y + .033, z - .070, z + .022, "bl_czarna", .003)
    g.pad(-.555, .555, .76, 1.13, -.23, -.045, c, .012)
    f = g.front(-.044)
    for i in range(13):                                                 # registry z porcelanowymi główkami
        u = -.48 + i * .08; out = .028 if i in (3, 4, 9) else 0
        g.turn(*f.P(u, .975, 0), [(.011, 0), (.011, .018 + out), (.021, .020 + out), (.023, .030 + out), (.018, .038 + out), (0, .040 + out)], "gips", 16, (0, 0, 1)); g.turn(*f.P(u, .975, .0402 + out), [(.009, 0), (0, .001)], ("bl_czerwona", "bl_niebieska", "zloto")[i % 3], 12, (0, 0, 1))
    g.pad(-.66, .66, 1.12, 1.17, -.26, .0, e, .014)
    g.pad(-.54, .54, 1.16, 1.58, -.24, -.10, c, .014); k = g.front(-.099)
    for u, h in zip([-.42 + i * .105 for i in range(9)], (.20, .24, .28, .32, .35, .32, .28, .24, .20)):       # atrapy piszczałek
        g.turn(*k.P(u, 1.185, .012), [(0, 0), (.012, 0), (.034, .055), (.034, h), (0, h)], "zloto", 20); F.rb(Facade(g, k.P(u, 0, .045), V(0, 0, 1), 1, 0, 1, "@czarny"), -.012, .012, 1.252, 1.272, 0, .004, "@czarny", .001)
    g.pad(-.60, .60, 1.57, 1.62, -.26, -.07, e, .014)
    g.loft([(V(-.50, 1.615, -.165), V(0, .012, 0), V(0, 0, .040)), (V(-.25, 1.63, -.165), V(0, .040, 0), V(0, 0, .045)), (V(0, 1.665, -.165), V(0, .075, 0), V(0, 0, .050)), (V(.25, 1.63, -.165), V(0, .040, 0), V(0, 0, .045)), (V(.50, 1.615, -.165), V(0, .012, 0), V(0, 0, .040))], c, 18)
    g.turn(0, 1.735, -.165, [(0, 0), (.022, 0), (.030, .018), (.016, .036), (.022, .052), (0, .075)], "zloto", 18)
    for s in (-1, 1):                                                   # świeczniki na zawiasach
        g.snake([V(s * .52, 1.30, -.09), V(s * .58, 1.29, .0), V(s * .53, 1.33, .06)], [.007, .008, .007], "zloto", 10); g.turn(s * .53, 1.33, .06, [(0, 0), (.034, .004), (.036, .012), (.014, .010), (.014, .030), (0, .030)], "zloto", 20); g.turn(s * .53, 1.355, .06, [(0, 0), (.011, 0), (.011, .09), (0, .092)], "wosk", 14); g.ball(s * .53, 1.462, .06, .006, .016, .006, "zolty", 10, 8)
    g.soft_hexa([[[V(x, 1.135 + b * .25, .030 - b * .085 + d * .008) for d in (0, 1)] for b in (0, 1)] for x in (-.25, .25)], "@" + e, b=.003)
    for s in (-1, 1):                                                   # nuty
        g.soft_hexa([[[V(s * (.004 + a * .185), 1.150 + b * .225, .0375 - b * .0765 + d * .004 + (1 - a) * .006) for d in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@papier", b=.001)
        for j in range(4):
            v = .19 - j * .048
            for q in range(3):
                y = 1.150 + v + q * .008; z = .0375 - (y - 1.15) * .34 + .010
                g.box(min(s * .02, s * .165), max(s * .02, s * .165), y, y + .0015, z, z + .0012, "@czarny")
            for q in range(5):
                x = s * (.035 + q * .028); y = 1.152 + v + (q * 5 + j) % 4 * .004; g.ball(x, y, .0375 - (y - 1.15) * .34 + .011, .005, .004, .002, "czarny", 8, 6)
    for s in (-1, 1):                                                   # pedały miechów
        g.soft_hexa([[[V(s * .20 + a, .085 + b * .13 + d * .018, .285 - b * .17) for d in (0, 1)] for b in (0, 1)] for a in (-.13, .13)], "@tk_bordo", b=.005)
        for i in range(4):
            g.box(s * .20 - .12, s * .20 + .12, .112 + i * .028, .120 + i * .028, .262 - i * .037, .270 - i * .037, "@zloto")
    b = g.front(.101)
    for u in (-.40, .0, .40):
        g.panel(b, u - .16, u + .16, .30, .66, c, .012, .035)
        g.ball(*b.P(u, .48, .016), .030, .060, .010, "zloto", 16, 9)


@item
def katafalk(g):
    """Wózek z aksamitną spódnicą, złotą lamówką z frędzlami i hamulcem."""
    X, Z = .98, .34
    g.pad(-X, X, .500, .585, -Z, Z, "drewno_ciemne", .016); g.pad(-X + .03, X - .03, .578, .612, -Z + .03, Z - .03, "tk_bordo", .014)
    n = 0
    pts = []
    per = [(-X + .03, Z - .02), (X - .03, Z - .02), (X - .03, -Z + .02), (-X + .03, -Z + .02)]
    for a, b in zip(per, per[1:] + per[:1]):                            # spódnica w fałdach
        L = math.hypot(b[0] - a[0], b[1] - a[1]); m = round(L / .035)
        nx, nz = (b[1] - a[1]) / L, -(b[0] - a[0]) / L
        nx, nz = -nx, -nz
        for i in range(m):
            t = i / m; w = .012 * math.sin(t * L / .13 * math.tau)
            pts.append((V(a[0] + (b[0] - a[0]) * t, 0, a[1] + (b[1] - a[1]) * t), V(nx, 0, nz), w))
    N = len(pts)
    lo = [p + o * (w * 1.6 + .016) + V(0, .115, 0) for p, o, w in pts]; hi = [p + o * w * .4 + V(0, .515, 0) for p, o, w in pts]
    nn = [F.unit(np.cross(V(0, 1, 0), lo[(i + 1) % N] - lo[i - 1])) for i in range(N)]
    nn = [q if np.dot(q, pts[i][1]) > 0 else -q for i, q in enumerate(nn)]
    for i in range(N):
        j = (i + 1) % N
        g.poly([lo[i], lo[j], hi[j], hi[i]], "@tk_bordo", nn[i] + nn[j], normals=[nn[i], nn[j], nn[j], nn[i]])
        g.poly([lo[i] - nn[i] * .004, lo[j] - nn[j] * .004, hi[j] - nn[j] * .004, hi[i] - nn[i] * .004], "@tk_bordo", -nn[i], normals=[-nn[i], -nn[j], -nn[j], -nn[i]])
    for i in range(0, N):                                               # frędzle
        p = lo[i]; g.tube([p + V(0, .012, 0), p - V(0, .038, 0)], .0055, "zloto", 6)
    g.tube([p + V(0, .008, 0) for p in lo] + [lo[0] + V(0, .008, 0)], .0085, "zloto", 8)
    for s in (-1, 1):
        g.tube([V(-X - .002, .548, s * Z * 1.0), V(X + .002, .548, s * Z * 1.0)], .010, "zloto", 10)
    for x in (-.80, .80):
        for z in (-.22, .22):
            g.tube([V(x, .10, z), V(x, .50, z)], .018, "stal", 12); g.turn(x - .022, .062, z, [(0, 0), (.050, 0), (.062, .008), (.062, .036), (.050, .044), (0, .044)], "guma", 26, (1, 0, 0)); g.turn(x - .030, .062, z, [(0, 0), (.030, 0), (.030, .060), (0, .060)], "chrom", 18, (1, 0, 0))
            for q in (-.028, .028):
                g.box(x + q - .003, x + q + .003, .055, .125, z - .014, z + .014, "@stal")
    for s in (-1, 1):                                                   # uchwyt do pchania
        g.snake([V(s * (X - .01), .54, -.22), V(s * (X + .085), .60, -.20), V(s * (X + .10), .61, 0), V(s * (X + .085), .60, .20), V(s * (X - .01), .54, .22)], [.014, .014, .015, .014, .014], "zloto", 14)
    for x in (-.60, 0, .60):                                            # ograniczniki na blacie
        for s in (-1, 1):
            g.turn(x, .605, s * .275, [(.018, 0), (.020, .010), (.014, .022), (0, .026)], "zloto", 16)


@item
def aniol_znudzony(g):
    """Kamienny anioł, który ma dość: podparty na łokciu, w okularach przeciwsłonecznych."""
    k = "kamien"
    g.pad(-.36, .36, 0, .09, -.27, .27, k, .014); g.pad(-.31, .31, .08, .46, -.22, .22, k, .020); g.pad(-.35, .35, .45, .53, -.26, .26, k, .014)
    f = g.front(.221); F.rb(f, -.24, .24, .13, .41, 0, .010, "@kamien", .006)
    # siedzi, nogi w sukni zwisają na lewo
    g.loft([(V(.02, .50, -.02), V(.23, 0, 0), V(0, 0, .17)), (V(.01, .60, -.03), V(.21, 0, 0), V(0, 0, .16)), (V(0, .72, -.05), V(.145, 0, 0), V(0, 0, .115)), (V(0, .84, -.055), V(.125, 0, 0), V(0, 0, .095)), (V(0, .95, -.05), V(.150, 0, 0), V(0, 0, .100)), (V(0, 1.03, -.05), V(.130, 0, 0), V(0, 0, .085)), (V(0, 1.075, -.045), V(.060, 0, 0), V(0, 0, .055)), (V(0, 1.12, -.035), V(.042, 0, 0), V(0, 0, .042))], k, 26)
    for s in (-1, 1):
        g.snake([V(s * .09, .60, .0), V(s * .13, .635, .15), V(s * .12, .58, .245), V(s * .115, .40, .255), V(s * .115, .28, .262)], [.098, .092, .082, .066, .070], k, 20)
        g.snake([V(s * .115, .235, .262), V(s * .120, .215, .30), V(s * .125, .205, .345)], [.036, .038, .026], k, 14)
        for i in range(4):                                              # fałdy sukni
            a = s * (.075 + i * .028); g.snake([V(a, .655 - i * .01, .13 + .02 * i), V(a * 1.02, .59, .315 - abs(i - 1.5) * .012), V(a, .30, .322 - abs(i - 1.5) * .012)], [.006, .009, .010], k, 8)
    # prawa ręka podpiera brodę, lewa zwisa z dłonią na kolanie
    g.snake([V(.135, 1.00, -.03), V(.205, .86, .06), V(.135, .725, .185)], [.046, .042, .036], k, 16); g.snake([V(.135, .725, .185), V(.105, .90, .155), V(.070, 1.075, .085)], [.037, .032, .026], k, 16); g.ball(.062, 1.098, .078, .036, .030, .034, k, 14, 9)
    g.snake([V(-.135, 1.00, -.03), V(-.215, .84, .02), V(-.155, .715, .165), V(-.110, .705, .235)], [.046, .042, .034, .028], k, 16)
    for i in range(4):
        g.snake([V(-.128 + i * .014, .708, .240), V(-.122 + i * .015, .700, .280), V(-.120 + i * .015, .676, .300)], [.010, .010, .008], k, 8)
    h = V(.015, 1.225, .0)
    g.ball(*h, .098, .118, .105, k, 26, 15); g.ball(*(h + V(0, -.07, .035)), .064, .050, .062, k, 18, 11)
    g.loft([(h + V(0, -.002, .098), V(.012, 0, 0), V(0, .012, 0)), (h + V(0, -.014, .122), V(.015, 0, 0), V(0, .014, 0)), (h + V(0, -.020, .130), V(.002, 0, 0), V(0, .002, 0))], k, 12)
    g.curve([h + V(-.032, -.066, .092), h + V(0, -.058, .098), h + V(.030, -.068, .092)], .005, "bl_czarna", 8)       # mina
    for s in (-1, 1):                                                   # okulary
        g.pad(h[0] + s * .042 - .036, h[0] + s * .042 + .036, h[1] + .002, h[1] + .048, .094, .108, "bl_czarna", .007); g.tube([h + V(s * .078, .030, .098), h + V(s * .104, .026, .02)], .005, "bl_czarna", 8)
        g.glare(g.front(.1082), h[0] + s * .042 - .020, h[0] + s * .042 + .010, h[1] + .010, h[1] + .040, .001)
    g.tube([h + V(-.01, .034, .102), h + V(.01, .034, .102)], .006, "bl_czarna", 8)
    r_ = random.Random(4)
    for i in range(46):                                                 # loki
        t = i * 2.4; v = .14 + .86 * (i / 46); p = V(math.cos(t) * math.sqrt(max(1 - (v - .25) ** 2, 0)) * .098, (v - .1) * .118, math.sin(t) * math.sqrt(max(1 - (v - .25) ** 2, 0)) * .102 - .012)
        if p[2] > .055 and p[1] < .072:
            continue
        g.ball(*(h + p), .030, .026, .030, k, 12, 8)
    g.curve([h + V(.112 * math.cos(t), .185, .112 * math.sin(t) - .01) for t in (math.tau * i / 26 for i in range(26))], .010, "zloto", 12, 2, True); g.tube([h + V(0, .10, -.10), h + V(0, .185, -.121)], .005, "zloto", 8)
    for s in (-1, 1):                                                   # skrzydła: trzy rzędy piór
        o = V(s * .055, .95, -.135)
        g.snake([o, o + V(s * .11, .15, -.025), o + V(s * .24, .19, -.045), o + V(s * .315, .10, -.05)], [.030, .038, .032, .018], k, 14)
        for row, (n_, L, y0, d) in enumerate(((8, .40, .0, -.050), (7, .26, .02, -.030), (6, .15, .05, -.012))):
            for i in range(n_):
                t = (i + .5) / n_; b0 = o + V(s * (.02 + .285 * t), .06 + .13 * math.sin(math.pi * (t * .8 + .1)) + y0 * .4, d - .01 * t)
                dr = V(s * (.05 + .22 * t), -1, 0); dr = F.unit(dr); q = L * (1 - .35 * t); w = np.cross(dr, V(0, 0, 1))
                g.loft([(b0, w * .012, V(0, 0, .006)), (b0 + dr * q * .4, w * .027, V(0, 0, .010)), (b0 + dr * q * .8, w * .026, V(0, 0, .009)), (b0 + dr * q, w * .004, V(0, 0, .003))], k, 12)


@item
def kandelabr(g):
    """Wielki stojący kandelabr: pięć ramion dookoła, świece do połowy wypalone, wosk po wszystkim."""
    g.turn(0, 0, 0, [(0, 0), (.21, 0), (.215, .018), (.165, .038), (.150, .060), (.070, .085), (.040, .12), (.030, .16), (.052, .19), (.052, .205), (.026, .235), (.022, .62), (.044, .66), (.044, .68), (.022, .71), (.020, 1.12), (.040, 1.16), (.040, 1.18), (.018, 1.20), (.018, 1.32), (0, 1.32)], "zloto", 32)
    for i in range(3):
        t = math.tau * i / 3 + .5; e = V(math.cos(t), 0, math.sin(t)); g.snake([e * .16 + V(0, .060, 0), e * .225 + V(0, .052, 0), e * .245 + V(0, .022, 0)], [.022, .026, .024], "zloto", 12)
    r_ = random.Random(9)
    heads = [(0, 1.32, 0)]
    for i in range(5):
        t = math.tau * i / 5 + .3; e = V(math.cos(t), 0, math.sin(t)); A = lambda r, y: e * r + V(0, y, 0)
        g.snake([A(.012, 1.00), A(.10, .93), A(.20, .97), A(.265, 1.09), A(.27, 1.18)], [.014, .014, .012, .011, .012], "zloto", 14)
        g.snake([A(.10, .93), A(.12, .88), A(.075, .845), A(.045, .88), A(.075, .905)], [.009, .009, .008, .007, .008], "zloto", 10)      # zawijas
        g.ball(*A(.20, .97), .018, .018, .018, "zloto", 12, 8); heads.append((e[0] * .27, 1.18, e[2] * .27))
        a = A(.268, 1.205); u = math.tau * (i + 1) / 5 + .3; b = V(math.cos(u) * .268, 1.205, math.sin(u) * .268)      # sznur paciorków
        for k in range(1, 10):
            q = k / 10; g.ball(*(a + (b - a) * q - V(0, .055 * 4 * q * (1 - q), 0)), .0085, .0085, .0085, "bl_blekit", 10, 7)
    for x, y, z in heads:
        g.turn(x, y, z, [(0, 0), (.012, 0), (.018, .012), (.046, .026), (.050, .036), (.046, .036), (.020, .028), (0, .028)], "zloto", 22)
        h = r_.uniform(.10, .21); g.turn(x, y + .026, z, [(0, 0), (.019, 0), (.0185, h), (.013, h + .004), (.008, h - .006), (0, h - .008)], "wosk", 18)
        g.tube([V(x, y + .02 + h, z), V(x + .002, y + .040 + h, z)], .0022, "czarny", 6)
        g.loft([(V(x, y + .036 + h, z), V(.002, 0, 0), V(0, 0, .002)), (V(x, y + .052 + h, z), V(.009, 0, 0), V(0, 0, .009)), (V(x + .001, y + .070 + h, z), V(.006, 0, 0), V(0, 0, .006)), (V(x + .003, y + .092 + h, z), V(.0008, 0, 0), V(0, 0, .0008))], "swiatlo", 12)
        for j in range(4):                                              # zacieki
            t = r_.uniform(0, math.tau); L = r_.uniform(.03, h * .8); q = V(math.cos(t) * .019, 0, math.sin(t) * .019); g.snake([V(x, y + .026 + h, z) + q * .9, V(x, y + .026 + h - L * .6, z) + q, V(x, y + .026 + h - L, z) + q * 1.05], [.004, .0045, .0065], "wosk", 8, 3)


@item
def nagrobek_wystawowy(g):
    """Nagrobek z wystawy: wypolerowana płyta, ceramiczny kotek, znicz i metka z ceną."""
    g.pad(-.42, .42, 0, .10, -.20, .24, "kamien", .014); g.pad(-.36, .36, .09, .16, -.13, .13, "fortepian", .012)
    n = 26; f = g.front(.085)
    q = [(-.31, .155)] + [(-.31 + .62 * i / n, .72 + .24 * max(math.sin(math.pi * i / n), 0) ** .7) for i in range(n + 1)] + [(.31, .155)]
    for z, s in ((.085, 1), (-.085, -1)):
        g.poly([V(u, v, z) for u, v in q], "@fortepian", V(0, 0, s))
    for a, b in zip(q, q[1:]):
        d = V(b[0] - a[0], b[1] - a[1], 0); m = F.unit(V(-d[1], d[0], 0)); g.poly([V(a[0], a[1], -.085), V(b[0], b[1], -.085), V(b[0], b[1], .085), V(a[0], a[1], .085)], "@fortepian", m)
    q2 = [(u * .90, .20 + (v - .155) * .915) for u, v in q]
    g.tube([f.P(u, v, .001) for u, v in q2] + [f.P(*q2[0], .001)], .0045, "zloto", 8, .004)
    g.cell(f, 0, .30, .46, .46, ("pogrzeb", 12), .0022)
    g.turn(*f.P(0, .835, .0), [(.052, 0), (.056, .008), (.048, .014), (.046, .008)], "zloto", 30, (0, 0, 1)); g.turn(*f.P(0, .835, .001), [(.046, .006), (0, .007)], "papier", 28, (0, 0, 1))      # portrecik kota
    g.ball(*f.P(0, .828, .010), .024, .021, .006, "pomarancz", 16, 9)
    for s in (-1, 1):
        g.poly([f.P(s * .021, .838, .013), f.P(s * .017, .862, .013), f.P(s * .005, .848, .013)], "@pomarancz", f.n); g.ball(*f.P(s * .009, .832, .0155), .003, .004, .002, "czarny", 8, 6)
    # znicz
    g.turn(.25, .098, .175, [(0, 0), (.046, 0), (.050, .010), (.044, .020), (.052, .035), (.056, .080), (.050, .115), (0, .115)], "bl_czerwona", 26); g.turn(.25, .213, .175, [(.052, 0), (.054, .008), (.040, .022), (.022, .038), (.010, .042), (.014, .056), (0, .062)], "zloto", 22)
    for i in range(6):
        t = math.tau * i / 6; g.tube([V(.25 + .053 * math.cos(t), .125, .175 + .053 * math.sin(t)), V(.25 + .053 * math.cos(t), .20, .175 + .053 * math.sin(t))], .0035, "zloto", 6)
    # doniczka z bratkami i metka
    g.turn(-.25, .098, .165, [(0, 0), (.048, 0), (.066, .070), (.072, .072), (.072, .088), (.060, .088), (.058, .072), (0, .072)], "pomarancz", 24)
    r_ = random.Random(6)
    for i in range(11):
        t = i * 2.4; r = .045 * math.sqrt((i + .5) / 11); p = V(-.25 + r * math.cos(t), .205 + r_.uniform(-.012, .022), .165 + r * math.sin(t)); g.tube([V(-.25 + r * .5 * math.cos(t), .165, .165 + r * .5 * math.sin(t)), p], .003, "tk_zielen", 6)
        for j in range(5):
            a = math.tau * j / 5 + i; g.ball(*(p + V(math.cos(a) * .013, .002, math.sin(a) * .013)), .011, .005, .011, ("tk_fiolet", "zolty", "bl_biala")[i % 3], 10, 6)
        g.ball(*(p + V(0, .005, 0)), .006, .005, .006, "zolty" if i % 3 != 1 else "tk_fiolet", 8, 6)
    for i in range(7):
        t = i * .9; p = V(-.25, .170, .165); d = V(math.cos(t) * .075, .010, math.sin(t) * .075); g.loft([(p + d * .5, V(0, .001, 0), V(.001, 0, 0)), (p + d * .8, np.cross(F.unit(d), V(0, 1, 0)) * .016, V(0, .003, 0)), (p + d * 1.15, V(0, .001, 0), V(.001, 0, 0))], "tk_zielen", 8)
    g.curve([V(.30, .70, .09), V(.335, .66, .10), V(.345, .60, .10)], .0025, "sznur", 6); F.rb(g.front(.095), .290, .405, .485, .600, 0, .005, "@bl_czerwona", .003); g.ball(.347, .585, .102, .006, .006, .003, "bl_biala", 10, 6)
    for i in range(3):
        F.rb(g.front(.1005), .305, .305 + (.085, .060, .075)[i], .505 + i * .022, .512 + i * .022, 0, .0015, "@bl_biala", .0005)


def disc_x(g, x, y, z, prof, slot, s=1, n=30):
    """Krążek na osi X; s = w którą stronę patrzy lico."""
    g.turn(x, y, z, prof, slot, n, (s, 0, 0))


def side(g, x, s):
    return Facade(g, V(x, 0, 0), V(s, 0, 0), 1, 0, 1, "@stal")


@item
def hantel_60(g):
    """Hantel "60 kg na oko": mały, gumowy i absurdalnie ciężki."""
    r = .108
    g.turn(-.10, r, 0, [(.017, 0), (.0195, .03), (.021, .10), (.0195, .17), (.017, .20)], "chrom", 20, (1, 0, 0))
    for i in range(15):                                                 # radełkowanie
        x = -.063 + i * .009; g.turn(x, r, 0, [(.0205, 0), (.0222, .002), (.0222, .004), (.0205, .006)], "stal", 18, (1, 0, 0))
    for s in (-1, 1):
        o = s * .082
        disc_x(g, o, r, 0, [(0, 0), (.060, 0), (.064, .004), (.064, .010), (.088, .012), (r - .004, .020), (r, .030), (r, .108), (r - .004, .118), (.086, .128), (.080, .124), (0, .124)], "guma", s, 36)
        disc_x(g, o + s * .052, r, 0, [(r + .0005, 0), (r + .003, .004), (r + .003, .030), (r + .0005, .034)], "zolty", s, 36)
        disc_x(g, o + s * .124, r, 0, [(.076, 0), (.076, .003), (.070, .004), (0, .004)], "chrom", s, 30)
        f = side(g, o + s * .1285, s); g.cell(f, 0, r - .060, .120, .120, ("silownia", 3), .0006)


def plate_disc(g, x, y, z, r, t, slot, s):
    """Talerz olimpijski: gruby rant, wgłębienie, chromowana piasta i trzy otwory."""
    disc_x(g, x, y, z, [(.030, 0), (r - .006, 0), (r, .006), (r, t - .006), (r - .006, t), (r * .86, t), (r * .82, t - .008), (r * .44, t - .008), (r * .40, t + .001), (.030, t + .001)], slot, s, 36)
    disc_x(g, x, y, z, [(.052, t), (.054, t + .004), (.032, t + .005)], "chrom", s, 24)
    for i in range(3):
        a = math.tau * i / 3 + .5; disc_x(g, x + s * (t - .008), y + r * .63 * math.sin(a), z + r * .63 * math.cos(a), [(r * .115, 0), (r * .12, .003), (r * .095, .004), (r * .09, .001), (0, .001)], "bl_czarna", s, 18)


@item
def sztanga(g):
    """Sztanga olimpijska z kompletem talerzy. Kształt mówi sam za siebie: potoczy się."""
    y = .225
    g.turn(-.68, y, 0, [(.0145, 0), (.0145, 1.36)], "chrom", 20, (1, 0, 0))
    for a, b in ((-.52, -.16), (.16, .52)):                             # radełko
        n = 34
        for i in range(n):
            g.turn(a + (b - a) * i / n, y, 0, [(.0147, 0), (.0160, .003), (.0160, .005), (.0147, .008)], "stal", 14, (1, 0, 0))
    for s in (-1, 1):
        disc_x(g, s * .655, y, 0, [(0, 0), (.036, 0), (.038, .004), (.038, .024), (.026, .028), (.026, .275), (.022, .280), (0, .280)], "chrom", s, 24)
        x = .684
        for r, t, sl in ((.225, .055, "bl_czerwona"), (.225, .045, "bl_niebieska"), (.165, .034, "zolty"), (.115, .026, "tk_zielen")):
            plate_disc(g, s * x, y, 0, r, t, sl, s); x += t + .002
        disc_x(g, s * x, y, 0, [(.026, 0), (.048, 0), (.050, .004), (.050, .024), (.046, .028), (.026, .028)], "bl_czarna", s, 24)          # zacisk
        g.tube([V(s * (x + .014), y + .045, 0), V(s * (x + .014), y + .085, .012)], .007, "bl_czarna", 10); g.ball(s * (x + .014), y + .090, .013, .011, .011, .011, "bl_czerwona", 12, 8)
    g.turn(-.030, y, 0, [(.0150, 0), (.0225, .004), (.0225, .056), (.0150, .060)], "guma", 18, (1, 0, 0))


@item
def kettlebell(g):
    """Kettlebell z charakterem. Złym."""
    c = "bl_czarna"
    g.turn(0, 0, 0, [(0, 0), (.090, 0), (.100, .008), (.140, .055), (.160, .110), (.163, .150), (.150, .205), (.118, .250), (.078, .275), (0, .285)], c, 34, soft=True)
    g.snake([V(-.070, .245, 0), V(-.110, .330, 0), V(-.092, .405, 0), V(0, .428, 0), V(.092, .405, 0), V(.110, .330, 0), V(.070, .245, 0)], [.028, .024, .022, .022, .022, .024, .028], c, 18)
    g.curve([V(.1605 * math.cos(t), .098, .1605 * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))], .0065, "bl_czerwona", 10, 2, True)
    for s in (-1, 1):                                                   # zła mina
        o = V(s * .052, .185, .147); g.ball(*o, .032, .034, .018, "bl_biala", 18, 11); g.ball(*(o + V(-s * .008, -.004, .015)), .013, .015, .007, "czarny", 14, 9); g.ball(*(o + V(-s * .004, .003, .0215)), .004, .004, .002, "bl_biala", 8, 6)
        g.snake([V(s * .092, .232, .122), V(s * .055, .222, .146), V(s * .016, .200, .160)], [.007, .011, .008], "bl_czerwona", 12)
        g.poly([V(s * .034, .118, .1635), V(s * .020, .118, .1645), V(s * .027, .135, .1640)], "@bl_biala", V(0, 0, 1))
    g.curve([V(-.052, .110, .156), V(-.026, .122, .164), V(0, .125, .1665), V(.026, .122, .164), V(.052, .110, .156)], .0055, "bl_czerwona", 10)
    g.cell(g.front(-.1628, 0, True), 0, .125, .080, .080, ("silownia", 3), .002)


@item
def pilka_fitness(g):
    """Wielka piłka do siedzenia i turlania. Uśmiechnięta, bo lekka."""
    R = .34; c = V(0, R, 0)
    g.ball(*c, R, R, R, "bl_roz", 36, 22)
    for k in range(-4, 5):                                              # żebra
        h = k * .067; q = math.sqrt(R * R - h * h)
        if k:
            g.curve([c + V(q * math.cos(t), h, q * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))], .0045, "tk_pudr", 6, 2, True)
    F_ = lambda a, b, k=1.004: c + V(math.sin(a) * math.cos(b), math.sin(b), math.cos(a) * math.cos(b)) * R * k
    for s in (-1, 1):
        g.ball(*F_(s * .27, .20), .026, .038, .012, "czarny", 16, 10); g.ball(*F_(s * .25, .235, 1.03), .008, .010, .004, "bl_biala", 10, 7); g.ball(*F_(s * .46, -.02, .995), .040, .024, .014, "bl_czerwona", 14, 9)
    g.curve([F_(a, -.10 - .13 * math.cos(a * 4.5)) for a in (-.30, -.2, -.1, 0, .1, .2, .30)], .0075, "czarny", 9)
    b = g.front(-R - .002, 0, True); g.cell(b, 0, R - .10, .20, .20, ("silownia", 14), .004)
    g.turn(*F_(math.pi / 2, 0, .995), [(.020, 0), (.018, .004), (.010, .005), (.009, .001), (0, .001)], "bl_biala", 16, (1, 0, 0))


@item
def bieznia(g):
    """Bieżnia: pas z rolkami, konsola z wykresem, ręcznik, bidon i klucz bezpieczeństwa."""
    c = "bl_czarna"
    g.pad(-.27, .27, .10, .165, -.80, .72, c, .018)
    g.pad(-.225, .225, .160, .180, -.76, .66, "guma", .006)
    for i in range(7):
        g.box(-.215, .215, .1801, .1812, -.68 + i * .20, -.655 + i * .20, "@tk_szary")
    for s in (-1, 1):
        g.pad(s * .325 - .065, s * .325 + .065, .06, .205, -.84, .74, "bl_czerwona", .028); g.pad(s * .325 - .045, s * .325 + .045, .200, .214, -.76, .60, "guma", .005)
        for i in range(6):
            g.box(s * .325 - .036, s * .325 + .036, .2135, .2165, -.70 + i * .22, -.62 + i * .22, "@bl_czarna")
        for z in (-.76, .62):
            g.turn(s * .325, 0, z, [(0, 0), (.036, 0), (.040, .010), (.030, .024), (.024, .070), (0, .070)], "guma", 18)
        g.snake([V(s * .325, .18, -.62), V(s * .325, .62, -.66), V(s * .310, 1.02, -.62), V(s * .24, 1.10, -.56)], [.034, .030, .030, .028], c, 16)
        g.snake([V(s * .318, 1.00, -.62), V(s * .325, .985, -.42), V(s * .325, .955, -.18)], [.022, .024, .020], "guma", 14)
    g.turn(-.225, .120, -.765, [(0, 0), (.042, 0), (.042, .45), (0, .45)], "stal", 22, (1, 0, 0)); g.turn(-.225, .120, .675, [(0, 0), (.042, 0), (.042, .45), (0, .45)], "stal", 22, (1, 0, 0))
    g.pad(-.30, .30, .16, .29, -.93, -.70, c, .045); g.vents(Facade(g, V(0, 0, -.932), V(0, 0, -1), 1, 0, 1, "@stal"), -.16, .16, .19, .25, 5)
    # konsola pochylona do biegacza
    P_ = lambda u, v, d: V(u, 1.05 + v * .94 + d * .34, -.60 - v * .34 + d * .94)
    g.soft_hexa([[[P_(u, v, d) for d in (-.05, .02)] for v in (0, .30)] for u in (-.29, .29)], "@" + c, b=.016)
    k = Facade(g, P_(0, 0, .021), V(0, .34, .94), 1, 0, 1, "@stal"); k.P = lambda u, v, d=0.0: P_(u, v, .021 + d); k.n = V(0, .34, .94)
    F.rb(k, -.20, .20, .115, .275, 0, .006, "@ekran", .004)
    for i in range(13):                                                 # wykres tętna: płasko, pik, płasko
        h = (.02, .025, .02, .03, .09, .125, .06, .03, .02, .02, .025, .02, .02)[i]; F.rb(k, -.182 + i * .0285, -.162 + i * .0285, .128, .128 + h, .006, .008, "@" + ("bl_czerwona" if h > .05 else "bl_mieta"), .001)
    for i, s in enumerate(("tk_zielen", "zolty", "bl_czerwona")):
        g.turn(*k.P(-.16 + i * .06, .055, 0), [(.021, 0), (.021, .006), (.016, .010), (0, .010)], s, 18, tuple(k.n))
    g.turn(*k.P(.13, .055, 0), [(.034, 0), (.036, .004), (.030, .012), (.018, .015), (0, .015)], "bl_czerwona", 22, tuple(k.n))
    g.curve([k.P(.13, .055, .016), k.P(.17, .0, .06), k.P(.20, -.12, .08), k.P(.19, -.22, .07)], .004, "bl_czerwona", 7)
    g.turn(.225, 1.085, -.50, [(0, 0), (.032, 0), (.034, .006), (.034, .120), (.026, .135), (.026, .150), (.029, .152), (.029, .172), (.014, .176), (.012, .195), (0, .196)], "bl_niebieska", 22)
    g.soft_hexa([[[V(-.325 + a * .030, .70 + b * .32 , z) for z in (-.40, -.22)] for b in (0, 1)] for a in (-1, -.72)], "@tk_biel", b=.004); g.soft_hexa([[[V(-.325 + a * .030, .82 + b * .20, z) for z in (-.40, -.22)] for b in (0, 1)] for a in (.72, 1)], "@tk_biel", b=.004); g.loft([(V(-.325, .995, z), V(.032, 0, 0), V(0, .030, 0)) for z in (-.40, -.34, -.28, -.22)], "tk_biel", 14)      # ręcznik
    for v in (.74, .78):
        g.box(-.3565, -.3545, v, v + .018, -.40, -.22, "@bl_czerwona")
    g.cell(Facade(g, V(0, 0, -.934), V(0, 0, -1), 1, 0, 1, "@stal"), 0, .165, .10, .10, ("silownia", 15), .001)


@item
def lawka_do_wyciskania(g):
    """Ławka ze stojakami i sztangą, na której ktoś zostawił skarpetkę."""
    c = "bl_czarna"
    g.pad(-.145, .145, .40, .48, -.52, .62, "sk_bordo", .032, .008); g.pad(-.125, .125, .375, .405, -.50, .60, c, .008)
    for z in (-.44, .52):
        g.pad(-.25, .25, 0, .045, z - .028, z + .028, c, .010); g.pad(-.030, .030, .03, .39, z - .030, z + .030, c, .010)
        for s in (-1, 1):
            g.pad(s * .255 - .030, s * .255 + .030, 0, .052, z - .034, z + .034, "guma", .008)
    g.pad(-.028, .028, .15, .21, -.44, .52, c, .010)
    for s in (-1, 1):                                                   # stojaki z hakami
        x = s * .47
        g.pad(x - .030, x + .030, 0, .98, -.565, -.505, "bl_czerwona", .010); g.pad(x - .034, x + .034, 0, .045, -.80, -.10, "bl_czerwona", .010); g.pad(min(x, 0), max(x, 0), .15, .20, -.560, -.510, "bl_czerwona", .004)
        g.tube([V(x, .20, -.52), V(x, .04, -.18)], .016, "bl_czerwona", 10)
        for z0_, z1_, h in ((-.60, -.505, .015), (-.60, -.585, .060), (-.505, -.490, .085)):
            g.pad(x - .034, x + .034, .955, .97 + h, z0_ - .0, z1_, "stal", .004)
        for i in range(6):
            g.turn(x + s * .0305, .42 + i * .09, -.535, [(.009, 0), (.009, .001), (0, .001)], "czarny", 10, (s, 0, 0))
        for z in (-.80, -.10):
            g.pad(x - .037, x + .037, 0, .050, z - .012, z + .012, "guma", .005)
    y, z = .995, -.545
    g.turn(-.78, y, z, [(0, 0), (.014, 0), (.014, 1.56), (0, 1.56)], "chrom", 18, (1, 0, 0))
    for s in (-1, 1):
        disc_x(g, s * .535, y, z, [(.014, 0), (.032, 0), (.032, .018), (.024, .022), (.024, .245), (0, .245)], "chrom", s, 20)
        plate_disc(g, s * .560, y, z, .195, .045, "bl_niebieska", s); plate_disc(g, s * .607, y, z, .145, .032, "zolty", s); disc_x(g, s * .641, y, z, [(.024, 0), (.044, 0), (.044, .022), (.024, .022)], c, s, 20)
    g.snake([V(.30, 1.005, z + .022), V(.30, .93, z + .032), V(.31, .84, z + .035), V(.345, .80, z + .045)], [.022, .026, .028, .020], "tk_biel", 14); g.turn(.30, .93, z + .032, [(.0285, 0), (.0285, .014)], "bl_czerwona", 16)
    g.soft_hexa([[[V(a, .489 + e, .28 + b * .22) for b in (0, 1)] for e in (0, .010)] for a in (-.135, .10)], "@bl_mieta", b=.004)


@item
def rower_stacjonarny(g):
    """Rower, który nigdzie nie jedzie: koło zamachowe w osłonie, siodełko, pedały z paskami."""
    c, w = "bl_czarna", "bl_biala"
    for z, h in ((-.46, .25), (.44, .27)):
        g.turn(-h, .035, z, [(0, 0), (.030, 0), (.032, .006), (.032, h * 2 - .006), (.030, h * 2), (0, h * 2)], c, 20, (1, 0, 0))
        for s in (-1, 1):
            g.turn(s * h - s * .05, .035, z, [(.0325, 0), (.040, .004), (.040, .046), (.034, .054), (0, .054)], "guma", 20, (s, 0, 0))
    g.snake([V(0, .045, -.46), V(0, .16, -.34), V(0, .22, -.10), V(0, .20, .18), V(0, .05, .44)], [.034, .042, .050, .046, .034], c, 18)
    # koło zamachowe i osłona
    d = V(0, .36, .26)
    g.turn(*(d - V(.028, 0, 0)), [(0, .010), (.19, .010), (.20, 0), (.235, 0), (.24, .008), (.24, .048), (.235, .056), (.20, .056), (.19, .046), (0, .046)], "stal", 40, (1, 0, 0))
    g.turn(*(d - V(.040, 0, 0)), [(0, 0), (.040, 0), (.044, .008), (.044, .072), (.040, .080), (0, .080)], "bl_czerwona", 24, (1, 0, 0))
    g.loft([(V(-.057, .33, .06), V(0, .002, 0), V(0, 0, .002)), (V(-.057, .33, .06), V(0, .10, 0), V(0, 0, .20)), (V(-.062, .33, .06), V(0, .165, 0), V(0, 0, .27)), (V(-.035, .33, .06), V(0, .180, 0), V(0, 0, .285)), (V(.035, .33, .06), V(0, .180, 0), V(0, 0, .285)), (V(.062, .33, .06), V(0, .165, 0), V(0, 0, .27)), (V(.057, .33, .06), V(0, .10, 0), V(0, 0, .20)), (V(.057, .33, .06), V(0, .002, 0), V(0, 0, .002))], w, 36)
    for s in (-1, 1):
        f = side(g, s * .0555, s); g.curve([V(s * .064, .33 + .125 * math.sin(t), .06 + .21 * math.cos(t)) for t in (math.tau * i / 26 for i in range(26))], .006, "bl_czerwona", 8, 2, True)
        a = .6 if s > 0 else .6 + math.pi                                # korba i pedał
        o = V(s * .085, .33, -.02); e = o + V(0, math.sin(a), math.cos(a)) * .155
        g.turn(*(o - V(s * .03, 0, 0)), [(0, 0), (.036, 0), (.036, .030), (.026, .036), (0, .036)], "chrom", 20, (s, 0, 0)); g.snake([o, (o + e) / 2, e], [.017, .014, .015], "chrom", 12)
        q = e + V(s * .055, 0, 0); g.pad(q[0] - .045, q[0] + .045, q[1] - .012, q[1] + .012, q[2] - .050, q[2] + .050, c, .006)
        g.curve([q + V(-.040, .006, .02), q + V(-.030, .055, .02), q + V(.030, .055, .02), q + V(.040, .006, .02)], .007, "bl_czerwona", 7)
    # siodełko i kierownica
    g.turn(0, .30, -.22, [(.030, 0), (.030, .30), (.036, .30), (.036, .34), (.026, .34), (0, .34)], c, 20); g.turn(0, .60, -.22, [(.019, 0), (.019, .22)], "chrom", 18); g.ball(.052, .62, -.22, .018, .018, .018, "bl_czerwona", 12, 8); g.tube([V(.02, .62, -.22), V(.05, .62, -.22)], .007, "chrom", 8)
    g.loft([(V(0, .845, -.375), V(.020, 0, 0), V(0, .010, 0)), (V(0, .850, -.35), V(.105, 0, 0), V(0, .034, 0)), (V(0, .850, -.27), V(.118, 0, 0), V(0, .036, 0)), (V(0, .848, -.19), V(.070, 0, 0), V(0, .034, 0)), (V(0, .845, -.09), V(.036, 0, 0), V(0, .028, 0)), (V(0, .838, -.03), V(.024, 0, 0), V(0, .020, 0)), (V(0, .836, -.015), V(.003, 0, 0), V(0, .003, 0))], c, 26)
    g.curve([V(-.070, .872, -.345), V(-.074, .8755, -.27), V(-.044, .874, -.19), V(-.022, .868, -.09)], .0035, "bl_czerwona", 7); g.curve([V(.070, .872, -.345), V(.074, .8755, -.27), V(.044, .874, -.19), V(.022, .868, -.09)], .0035, "bl_czerwona", 7)
    g.snake([V(0, .28, .36), V(0, .66, .36), V(0, 1.00, .30)], [.034, .028, .024], c, 16)
    g.snake([V(-.24, 1.02, .10), V(-.245, 1.06, .22), V(-.12, 1.02, .30), V(0, 1.01, .305), V(.12, 1.02, .30), V(.245, 1.06, .22), V(.24, 1.02, .10)], [.018, .016, .014, .014, .014, .016, .018], "chrom", 14)
    for s in (-1, 1):
        g.snake([V(s * .24, 1.018, .095), V(s * .246, 1.052, .175), V(s * .240, 1.060, .235)], [.022, .021, .020], "guma", 14)
    g.soft_hexa([[[V(u, 1.05 + v * .145, .335 + v * .055 + e) for e in (0, .045)] for v in (0, 1)] for u in (-.11, .11)], "@" + c, b=.012)
    k = Facade(g, V(0, 1.05, .333), V(0, .355, -.935), 1, 0, 1, "@stal"); k.u = V(-1, 0, 0); k.P = lambda u, v, d=0.0: V(-u, 1.05 + v + d * .355, .333 + v * .38 - d * .935); k.n = V(0, .355, -.935)
    F.rb(k, -.080, .080, .045, .125, 0, .004, "@ekran", .002); [F.rb(k, -.062 + i * .030, -.044 + i * .030, .060, .078 + (i % 3) * .014, .004, .0055, "@bl_mieta", .001) for i in range(5)]
    for i in range(3):
        g.turn(*k.P(-.045 + i * .045, .022, 0), [(.010, 0), (.009, .004), (0, .005)], ("bl_czerwona", "zolty", "tk_zielen")[i], 12, tuple(k.n))


@item
def waga_lekarska(g):
    """Waga z przesuwnikiem i miarką wzrostu. Kłamie, i nawet to o sobie mówi."""
    c = "bl_biala"
    g.pad(-.25, .25, .015, .095, -.28, .30, c, .022); g.pad(-.205, .205, .093, .108, -.16, .26, "guma", .006)
    for i in range(9):
        g.box(-.18, .18, .1075, .1105, -.135 + i * .045, -.120 + i * .045, "@bl_czarna")
    for x in (-.19, .19):
        for z in (-.22, .24):
            g.turn(x, 0, z, [(0, 0), (.026, 0), (.026, .018), (0, .018)], "guma", 14)
    g.pad(-.048, .048, .09, 1.24, -.262, -.185, c, .014); g.pad(-.075, .075, .085, .16, -.275, -.165, c, .014)
    # głowica z belką
    g.pad(-.10, .10, 1.21, 1.30, -.27, -.17, c, .018)
    f = Facade(g, V(0, 0, -.169), V(0, 0, 1), 1, 0, 2, "@stal")
    for v, r in ((1.355, .011), (1.300, .009)):
        g.turn(-.27, v, -.195, [(0, 0), (r, 0), (r, .52), (0, .52)], "chrom", 14, (1, 0, 0))
    F.rb(f, -.26, .24, 1.312, 1.343, -.018, -.010, "@zloto", .002)
    for i in range(25):
        F.rb(f, -.245 + i * .019, -.2435 + i * .019, 1.316, 1.338 if i % 5 == 0 else 1.328, -.010, -.0092, "@czarny", .0003)
    g.pad(.045, .110, 1.330, 1.392, -.225, -.165, "bl_czarna", .008); g.pad(-.115, -.080, 1.278, 1.322, -.215, -.175, "bl_czerwona", .006)
    g.turn(-.292, 1.350, -.195, [(0, 0), (.030, 0), (.032, .006), (.032, .024), (.024, .030), (0, .030)], "zloto", 20, (1, 0, 0))
    g.pad(.235, .262, 1.27, 1.39, -.215, -.175, "stal", .005); g.tube([V(.10, 1.255, -.21), V(.248, 1.285, -.195)], .008, "stal", 9)
    # miarka wzrostu
    g.pad(-.013, .013, 1.29, 1.86, -.245, -.232, "zloto", .003)
    b = Facade(g, V(0, 0, -.2318), V(0, 0, 1), 1, 0, 2, "@stal")
    for i in range(26):
        F.rb(b, -.012, -.002 if i % 5 else .008, 1.41 + i * .017, 1.4115 + i * .017, 0, .0008, "@czarny", .0003)
    g.pad(-.020, .020, 1.70, 1.735, -.252, -.224, "chrom", .004); g.pad(-.016, .016, 1.722, 1.732, -.232, .03, "chrom", .003)
    g.cell(Facade(g, V(0, 0, -.184), V(0, 0, 1), 1, 0, 2, "@stal"), 0, .80, .24, .24, ("silownia", 6), .004); F.rb(Facade(g, V(0, 0, -.184), V(0, 0, 1), 1, 0, 2, "@stal"), -.118, .118, .842, .998, 0, .003, "@bl_biala", .001)
    for s in (-1, 1):                                                   # pączek na szalce, żeby było uczciwie
        pass
    R_ = .042
    g.curve([V(.10 + R_ * math.cos(t), .132, .12 + R_ * math.sin(t)) for t in (math.tau * i / 24 for i in range(24))], .024, "drewno_jasne", 14, 2, True); g.curve([V(.10 + R_ * math.cos(t), .1395, .12 + R_ * math.sin(t)) for t in (math.tau * i / 24 for i in range(24))], .0215, "bl_roz", 14, 2, True)
    r_ = random.Random(3)
    for i in range(20):
        t, q = r_.uniform(0, math.tau), r_.uniform(-.011, .011); p = V(.10 + (R_ + q) * math.cos(t), .1595 - abs(q) * .25, .12 + (R_ + q) * math.sin(t)); e = V(math.cos(t * 3), 0, math.sin(t * 3)) * .005; g.tube([p - e, p + e], .0016, ("bl_czerwona", "zolty", "bl_niebieska", "bl_biala")[i % 4], 6)


@item
def worek_treningowy(g):
    """Worek na stojaku, ze zdjęciem kierownika i krawatem. Bardzo zmęczony."""
    c = "bl_czarna"
    for s in (-1, 1):
        g.tube([V(s * .42, .03, .42), V(s * .42, .03, -.44)], .030, c, 14); g.turn(s * .42, 0, .40, [(0, 0), (.036, 0), (.036, .06), (0, .06)], "guma", 14)
        g.tube([V(s * .42, .04, -.36), V(s * .030, 1.62, -.36)], .026, c, 14)
        g.pad(s * .42 - .07, s * .42 + .07, .055, .115, -.44, -.30, "guma", .018)
    g.tube([V(-.42, .03, -.40), V(.42, .03, -.40)], .030, c, 14)
    g.tube([V(-.31, .62, -.36), V(.31, .62, -.36)], .020, c, 12); g.pad(-.075, .075, 1.50, 1.64, -.402, -.318, "bl_czerwona", .014); g.snake([V(0, 1.48, -.36), V(0, 1.86, -.36), V(0, 1.99, -.22), V(0, 2.00, .06)], [.036, .034, .032, .028], c, 16); g.tube([V(0, 1.66, -.35), V(0, 1.96, -.12)], .018, c, 10)
    o = V(0, 1.965, .03)
    g.curve([o + V(.022 * math.cos(t), .012 + .022 * math.sin(t), 0) for t in (math.tau * i / 14 for i in range(14))], .006, "chrom", 9, 2, True)
    y1 = 1.66
    for i in range(4):                                                  # łańcuchy
        t = math.tau * i / 4 + .78; q = V(.135 * math.cos(t), y1, .03 + .135 * math.sin(t))
        for k in range(9):
            p = o + (q - o) * (k + .5) / 9; d = F.unit(q - o); u = F.unit(np.cross(d, V(0, 0, 1) if k % 2 else V(1, 0, .2)))
            g.curve([p + d * .019 * math.cos(a) + u * .009 * math.sin(a) for a in (math.tau * j / 10 for j in range(10))], .0030, "chrom", 6, 2, True)
    g.turn(0, .60, .03, [(0, 0), (.120, 0), (.158, .018), (.172, .060), (.176, .30), (.168, .55), (.174, .80), (.168, 1.00), (.150, 1.045), (.120, 1.058), (0, 1.060)], "sk_bordo", 36, soft=True)
    for y in (.72, 1.12, 1.52):
        g.curve([V(.1745 * math.cos(t), y, .03 + .1745 * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))], .006, "bl_czarna", 8, 2, True)
    for q, (u, v, a) in enumerate(((-.05, .82, .3), (.03, .80, -.4))):    # taśma naprawcza na krzyż
        d = V(math.cos(a), math.sin(a), 0) * .075; w = V(-math.sin(a), math.cos(a), 0) * .020
        z = lambda p: .03 + math.sqrt(max(.1775 ** 2 - p[0] ** 2, 0)) + .002 + q * .001
        P = [[V(u, v, 0) + d * k + w * m for m in (-1, 1)] for k in (-1, -.5, 0, .5, 1)]
        for A, B in zip(P, P[1:]):
            g.poly([V(p[0], p[1], z(p)) for p in (A[0], B[0], B[1], A[1])], "@stal", V(0, 0, 1))
    k = g.front(.203); F.rb(k, -.092, .092, 1.225, 1.475, -.012, .004, "@papier", .003)       # zdjęcie
    F.rb(k, -.078, .078, 1.245, 1.460, .004, .0052, "@bl_blekit", .0005)
    g.ball(*k.P(0, 1.262, .006), .064, .026, .006, "tk_granat", 18, 8); g.ball(*k.P(0, 1.352, .010), .044, .056, .010, "skora_twarz", 22, 12); g.ball(*k.P(0, 1.404, .012), .045, .016, .010, "drewno_ciemne", 16, 8)
    for s in (-1, 1):
        g.ball(*k.P(s * .017, 1.362, .0195), .0045, .006, .002, "czarny", 10, 6); g.tube([k.P(s * .008, 1.374, .020), k.P(s * .026, 1.380, .018)], .0022, "drewno_ciemne", 6)
    g.curve([k.P(-.016, 1.328, .0185), k.P(0, 1.334, .0195), k.P(.016, 1.328, .0185)], .0022, "bl_czerwona", 6)
    for u, v in ((-.084, 1.466), (.084, 1.466), (-.084, 1.234), (.084, 1.234)):
        g.turn(*k.P(u, v, .003), [(.007, 0), (.006, .004), (0, .005)], "bl_czerwona", 10, (0, 0, 1))
    g.soft_hexa([[[V(a * (.018 if b else .030), 1.195 - (0 if b else .165), .205 + e) for e in (0, .008)] for b in (0, 1)] for a in (-1, 1)], "@bl_niebieska", b=.003); g.poly([V(-.030, 1.030, .2132), V(.030, 1.030, .2132), V(0, .995, .2132)], "@bl_niebieska", V(0, 0, 1)); g.pad(-.022, .022, 1.190, 1.222, .200, .220, "bl_niebieska", .006)
    for i in range(3):
        g.poly([V(a, 1.150 - i * .045 + b + a * .5, .2135) for a, b in ((-.018, 0), (.018, 0), (.018, .010), (-.018, .010))], "@bl_biala", V(0, 0, 1))


@item
def odzywka(g):
    """Wiadro białka 10 kg o smaku betonu, z miarką i rozsypanym proszkiem."""
    g.turn(0, 0, 0, [(0, 0), (.150, 0), (.160, .010), (.168, .040), (.174, .335), (.168, .352), (.160, .360), (.160, .372), (0, .372)], "bl_czarna", 36)
    g.turn(0, .362, 0, [(0, 0), (.176, 0), (.180, .006), (.180, .052), (.174, .060), (.120, .062), (.114, .058), (0, .058)], "bl_czerwona", 36)
    for i in range(44):
        t = math.tau * i / 44; e = V(math.cos(t), 0, math.sin(t)); g.tube([e * .180 + V(0, .370, 0), e * .180 + V(0, .412, 0)], .0034, "bl_czerwona", 6)
    n = 26; R_ = .1755                                                  # etykieta zawinięta na wiadrze
    for i in range(n):
        a0, a1 = -1.0 + 2.0 * i / n, -1.0 + 2.0 * (i + 1) / n
        q = [V(math.sin(a) * (R_ - (.335 - v) * .0205), v, math.cos(a) * (R_ - (.335 - v) * .0205)) for a, v in ((a0, .055), (a1, .055), (a1, .325), (a0, .325))]
        x0_, x1_ = 3 / 4 + (i / n) * .25, 3 / 4 + ((i + 1) / n) * .25
        g.poly(q, "@silownia", V(math.sin((a0 + a1) / 2), 0, math.cos((a0 + a1) / 2)), uv2=[(x0_, 2 / 4 - .045), (x1_, 2 / 4 - .045), (x1_, 1 / 4 + .045), (x0_, 1 / 4 + .045)])
    g.snake([V(-.178, .30, 0), V(-.215, .22, .10), V(-.150, .165, .185), V(0, .150, .215), V(.150, .165, .185), V(.215, .22, .10), V(.178, .30, 0)], [.006] * 7, "stal", 10); g.turn(-.045, .150, .214, [(.013, 0), (.015, .006), (.015, .084), (.013, .090)], "bl_biala", 14, (1, 0, 0))
    for s in (-1, 1):
        g.turn(s * .172, .300, 0, [(.016, 0), (.015, .008), (0, .011)], "stal", 14, (s, 0, 0))
    g.ball(.03, .420, -.01, .075, .014, .060, "wosk", 20, 9)            # proszek i miarka na wieku
    g.turn(.03, .428, -.01, [(0, 0), (.026, 0), (.032, .004), (.036, .044), (.033, .044), (.030, .008), (0, .008)], "bl_biala", 20, (.25, 1, .1)); g.ball(.040, .461, -.006, .029, .012, .029, "wosk", 14, 8); g.snake([V(.062, .460, .0), V(.105, .455, .015), V(.140, .440, .03)], [.006, .007, .008], "bl_biala", 10)


# --- sklep zoologiczny: zwierzaki stoją przodem do +Z, w skali "dobrze je widać z drugiego końca sklepu" ---
def chomik(g, x=0.0, y=0.0, z=0.0, k=1.0):
    B = lambda a, b, c, ra, rb, rc, sl, n=18, m=11: g.ball(x + a * k, y + b * k, z + c * k, ra * k, rb * k, rc * k, sl, n, m)
    B(0, .075, -.035, .082, .075, .095, "drewno_jasne", 24, 14); B(0, .066, .02, .062, .058, .070, "bl_biala", 20, 12)
    B(0, .120, .055, .068, .062, .062, "drewno_jasne", 24, 14)
    for s in (-1, 1):
        B(s * .036, .098, .092, .036, .030, .030, "bl_biala"); B(s * .050, .178, .040, .024, .026, .012, "drewno_jasne"); B(s * .050, .177, .049, .015, .017, .006, "bl_roz", 14, 9)
        B(s * .030, .136, .104, .0125, .0145, .008, "czarny", 14, 9); B(s * .027, .141, .1115, .004, .0045, .002, "bl_biala", 8, 6)
        B(s * .040, .012, .040, .020, .012, .030, "bl_roz"); B(s * .050, .012, -.075, .024, .012, .034, "bl_roz"); B(s * .040, .062, .088, .013, .022, .013, "drewno_jasne", 12, 8); B(s * .036, .046, .098, .011, .009, .011, "bl_roz", 10, 7)
        for i in (-1, 0, 1):
            g.tube([V(x + s * .030 * k, y + .106 * k, z + .115 * k), V(x + s * .092 * k, y + (.108 + i * .014) * k, z + .112 * k)], .0016 * k, "czarny", 5)
    B(0, .113, .120, .010, .007, .007, "bl_roz", 12, 8); g.pad(x - .007 * k, x + .007 * k, y + .078 * k, y + .096 * k, z + .114 * k, z + .120 * k, "ceramika", .002 * k)
    B(0, .070, -.130, .014, .014, .020, "bl_roz", 10, 7); B(0, .148, -.02, .020, .014, .070, "drewno_ciemne", 14, 8)


def papuga(g, x=0.0, y=0.0, z=0.0, k=1.0):
    o = V(x, y, z); a = lambda *q: o + V(*q) * k; w = lambda r1, r2: (V(r1 * k, 0, 0), V(0, 0, r2 * k))
    g.loft([(a(0, .025, -.030), *w(.004, .004)), (a(0, .06, -.024), *w(.045, .042)), (a(0, .13, -.004), *w(.064, .062)), (a(0, .20, .010), *w(.055, .055)), (a(0, .24, .016), *w(.044, .044))], "bl_czerwona", 22)
    g.ball(*a(0, .275, .020), .054 * k, .054 * k, .054 * k, "bl_czerwona", 22, 13)
    g.loft([(a(0, .06, -.045), V(.026 * k, 0, 0), V(0, .006 * k, .012 * k)), (a(0, -.02, -.10), V(.024 * k, 0, 0), V(0, .006 * k, .008 * k)), (a(0, -.12, -.150), V(.012 * k, 0, 0), V(0, .004 * k, .005 * k)), (a(0, -.14, -.158), V(.002 * k, 0, 0), V(0, .002 * k, .002 * k))], "bl_niebieska", 12)
    for s in (-1, 1):
        g.loft([(a(s * .052, .205, .000), V(.012 * k, 0, 0), V(0, .010 * k, .030 * k)), (a(s * .068, .15, -.012), V(.013 * k, 0, 0), V(0, .012 * k, .046 * k)), (a(s * .062, .08, -.040), V(.011 * k, 0, 0), V(0, .012 * k, .034 * k)), (a(s * .044, .01, -.075), V(.003 * k, 0, 0), V(0, .004 * k, .008 * k))], "bl_niebieska", 14)
        g.loft([(a(s * .062, .190, .006), V(.010 * k, 0, 0), V(0, .008 * k, .022 * k)), (a(s * .077, .15, -.006), V(.009 * k, 0, 0), V(0, .010 * k, .036 * k)), (a(s * .073, .115, -.018), V(.004 * k, 0, 0), V(0, .005 * k, .024 * k))], "zolty", 12)
        g.ball(*a(s * .038, .286, .048), .022 * k, .024 * k, .016 * k, "bl_biala", 16, 10); g.ball(*a(s * .040, .288, .062), .009 * k, .010 * k, .005 * k, "czarny", 12, 8); g.ball(*a(s * .037, .292, .0665), .003 * k, .003 * k, .0015 * k, "bl_biala", 7, 5)
        for q in (-1, 0, 1):
            g.tube([a(s * .024, .022, .010), a(s * .024 + q * .012, .004, .036)], .006 * k, "tk_szary", 7)
        g.tube([a(s * .024, .06, .0), a(s * .024, .018, .010)], .010 * k, "tk_szary", 8)
    g.loft([(a(0, .285, .062), V(.020 * k, 0, 0), V(0, .024 * k, 0)), (a(0, .280, .094), V(.015 * k, 0, 0), V(0, .018 * k, -.006 * k)), (a(0, .258, .108), V(.008 * k, 0, 0), V(0, .006 * k, -.008 * k)), (a(0, .240, .104), V(.002 * k, 0, 0), V(0, .002 * k, -.002 * k))], "bl_czarna", 14)
    for i in range(3):                                                  # czubek na głowie
        g.snake([a((i - 1) * .010, .320, .020), a((i - 1) * .018, .350, .000 - i * .004), a((i - 1) * .022, .362, -.026)], [.009 * k, .008 * k, .002 * k], ("zolty", "bl_czerwona", "bl_niebieska")[i], 8)


def waz(g, x=0.0, y=0.0, z=0.0, k=1.0):
    P_ = [V(x + math.sin(t * 9.2) * (.085 + .03 * t) * k, y + .032 * k, z + (-.30 + t * .46) * k) for t in (i / 26 for i in range(27))]
    P_ += [V(x + .028 * k, y + .060 * k, z + .195 * k), V(x + .010 * k, y + .120 * k, z + .215 * k), V(x, y + .165 * k, z + .235 * k)]
    n = len(P_); R_ = [(.006 + .030 * min(1, i / 8)) * k * (1 if i < n - 4 else .88) for i in range(n)]
    g.snake(P_, R_, "tk_zielen", 16)
    for i in range(4, n - 3, 2):                                         # romby na grzbiecie
        g.ball(P_[i][0], P_[i][1] + R_[i] * .80, P_[i][2], R_[i] * .55, R_[i] * .30, R_[i] * .55, "zolty", 10, 6)
    h = V(x, y + .180 * k, z + .262 * k)
    g.ball(*h, .044 * k, .034 * k, .056 * k, "tk_zielen", 20, 12); g.ball(*(h + V(0, -.008, .030) * k), .034 * k, .020 * k, .036 * k, "tk_oliwka", 16, 10)
    for s in (-1, 1):
        g.ball(*(h + V(s * .026, .024, .018) * k), .016 * k, .017 * k, .014 * k, "bl_biala", 14, 9); g.ball(*(h + V(s * .028, .025, .030) * k), .006 * k, .009 * k, .004 * k, "czarny", 10, 7)
        g.tube([h + V(0, -.012, .076) * k, h + V(s * .012, -.016, .092) * k], .0028 * k, "bl_czerwona", 6)
    g.tube([h + V(0, -.010, .052) * k, h + V(0, -.012, .078) * k], .0036 * k, "bl_czerwona", 6)
    g.turn(h[0], h[1] + .026 * k, h[2] - .012 * k, [(0, 0), (.036 * k, 0), (.036 * k, .004 * k), (.022 * k, .006 * k), (.020 * k, .040 * k), (0, .042 * k)], "bl_czarna", 18); g.turn(h[0], h[1] + .032 * k, h[2] - .012 * k, [(.0225 * k, 0), (.0222 * k, .010 * k)], "bl_czerwona", 18)          # melonik


def drzwiczki(g, x, y, z, w, h, open_, slot, n=4):
    """Druciane drzwiczki z ryglem w ścianie patrzącej na +Z; otwarte wiszą na zawiasie po lewej."""
    def P_(u, v):
        return V(x - w / 2 + (u * w) * (math.cos(1.9) if open_ else 1), y + v * h, z + (u * w) * (math.sin(1.9) if open_ else 0) + .006)
    q = [P_(0, 0), P_(1, 0), P_(1, 1), P_(0, 1)]
    for a, b in zip(q, q[1:] + q[:1]):
        g.tube([a, b], .0062, slot, 8); g.ball(*a, .0066, .0066, .0066, slot, 8, 6)
    for i in range(1, n):
        g.tube([P_(i / n, 0), P_(i / n, 1)], .0036, slot, 6)
    g.tube([P_(0, .5), P_(1, .5)], .0036, slot, 6); g.ball(*(P_(.94, .5) + V(0, 0, .012)), .013, .013, .011, "bl_czerwona", 12, 8)


def klatka_papugi(g, part):
    if part == "zwierz":
        papuga(g, k=1.15); return
    sl = "zloto"; R_ = .27; y0, y1 = .16, .86
    for i in range(3):
        a = math.tau * i / 3 + .5; g.snake([V(.10 * math.cos(a), .10, .10 * math.sin(a)), V(.20 * math.cos(a), .085, .20 * math.sin(a)), V(.255 * math.cos(a), .022, .255 * math.sin(a))], [.020, .018, .022], sl, 12)
    g.turn(0, .085, 0, [(0, 0), (.13, 0), (.20, .018), (.285, .030), (.300, .042), (.300, .075), (.285, .085), (0, .085)], "bl_niebieska", 36)
    g.turn(0, .170, 0, [(0, .004), (.262, .004), (.262, 0)], "drewno_jasne", 30)
    r = random.Random(3)
    for i in range(26):
        a, q = r.uniform(0, 6.28), .24 * math.sqrt(r.random()); g.ball(q * math.cos(a), .177, q * math.sin(a), .008, .004, .010, r.choice(("tk_krem", "drewno_ciemne", "zolty")), 6, 4)
    for y in (y0 + .012, .50, y1):
        F_ = [V(R_ * math.sin(t), y, R_ * math.cos(t)) for t in (math.tau * i / 40 for i in range(40)) ]
        if y == .50:
            F_ = [p for p in F_ if not (p[2] > 0 and abs(p[0]) < .105)]; F_ = sorted(F_, key=lambda p: (math.atan2(p[0], p[2])) % math.tau); g.curve(F_, .006, sl, 8)
        else:
            g.curve(F_, .0085, sl, 8, 2, True)
    for i in range(24):
        t = math.tau * i / 24; c_, s_ = math.sin(t), math.cos(t); door = s_ > 0 and abs(R_ * c_) < .095
        q = [V(R_ * c_, y, R_ * s_) for y in ((.66, y1) if door else (y0, y1))] + [V(R_ * c_ * math.cos(b), y1 + .22 * math.sin(b), R_ * s_ * math.cos(b)) for b in (.4, .8, 1.15, 1.45)]
        g.curve(q, .0046, sl, 6, 2)
        if door:
            g.tube([V(R_ * c_, y0, R_ * s_), V(R_ * c_, .27, R_ * s_)], .0046, sl, 6)
    drzwiczki(g, 0, .27, R_ + .004, .20, .39, part == "pusta", sl)
    g.turn(0, y1 + .205, 0, [(0, 0), (.055, 0), (.060, .008), (.040, .030), (.020, .042), (.022, .056), (0, .060)], sl, 24)
    g.curve([V(.035 * math.cos(t), y1 + .295 + .035 * math.sin(t), 0) for t in (math.tau * i / 20 for i in range(20))], .008, sl, 9, 2, True)
    # huśtawka z papugą, miski, lusterko
    for s in (-1, 1):
        g.tube([V(s * .085, .400, 0), V(s * .050, y1 + .17, 0)], .0035, "chrom", 6)
        g.turn(s * .195, .43, .06, [(0, 0), (.034, 0), (.046, .012), (.048, .046), (.042, .046), (.038, .018), (0, .014)], ("bl_czerwona", "zolty")[s > 0], 20); g.ball(s * .195, .452, .06, .036, .012, .036, ("woda" if s < 0 else "tk_musztarda"), 14, 7)
    g.tube([V(-.115, .400, 0), V(.115, .400, 0)], .011, "drewno_jasne", 10)
    g.turn(-.10, .60, -.215, [(0, 0), (.050, 0), (.054, .006), (.046, .010), (.043, .007), (0, .007)], "bl_roz", 24, (.3, 0, 1)); g.turn(-.098, .60, -.206, [(.042, 0), (0, .001)], "lustro", 20, (.3, 0, 1))
    g.cell(Facade(g, V(0, 0, .300), V(0, 0, 1), 1, 0, 1, "@stal"), 0, .058, .125, .125, ("zoolog", 4), .003)
    if part == "":
        papuga(g, 0, .405, .010, 1.0)


@item
def klatka_papuga(g):
    """Złota klatka z papugą Henrykiem na huśtawce. Rygiel trzyma, dopóki nikt nią nie rąbnie."""
    klatka_papugi(g, "")


@item
def klatka_papuga_pusta(g):
    klatka_papugi(g, "pusta")


@item
def klatka_papuga_zwierz(g):
    klatka_papugi(g, "zwierz")


def domek_chomika(g, part):
    if part == "zwierz":
        chomik(g, k=1.25); return
    sl = "chrom"; X, Z = .34, .20
    g.pad(-X - .02, X + .02, 0, .115, -Z - .02, Z + .02, "bl_czerwona", .030); g.pad(-X + .005, X - .005, .105, .125, -Z + .005, Z - .005, "drewno_jasne", .008)
    r = random.Random(11)
    for i in range(60):
        a, b, t = r.uniform(-X + .03, X - .03), r.uniform(-Z + .03, Z - .03), r.uniform(0, 3.14); e = V(math.cos(t), r.uniform(-.2, .2), math.sin(t)) * .013; g.tube([V(a, .128, b) - e, V(a, .128, b) + e], .0035, r.choice(("tk_krem", "drewno_jasne", "tk_musztarda")), 5)
    y1 = .47
    for y in (.118, y1):
        g.curve([V(a, y, b) for a, b in ((-X, -Z), (X, -Z), (X, Z), (-X, Z))], .0075, sl, 8, 1, True)
    for a in (-X, X):
        for b in (-Z, Z):
            g.tube([V(a, .11, b), V(a, y1, b)], .0075, sl, 8)
    n = 20
    for i in range(1, n):
        a = -X + 2 * X * i / n
        for b in (-Z, Z):
            if b > 0 and abs(a - .16) < .098:
                g.tube([V(a, .40, b), V(a, y1, b)], .0033, sl, 6)
            else:
                g.tube([V(a, .115, b), V(a, y1, b)], .0033, sl, 6)
        g.tube([V(a, y1, -Z), V(a, y1, Z)], .0033, sl, 6)
    for i in range(1, 11):
        b = -Z + 2 * Z * i / 11
        for a in (-X, X):
            g.tube([V(a, .115, b), V(a, y1, b)], .0033, sl, 6)
    drzwiczki(g, .16, .135, Z + .002, .19, .26, part == "pusta", sl, 5)
    # kołowrotek, domek, piętro z drabinką, poidło
    c = V(-.16, .285, -.07)
    for q in (-.045, .045):
        g.curve([c + V(.125 * math.cos(t), .125 * math.sin(t), q) for t in (math.tau * i / 28 for i in range(28))], .0065, "zolty", 8, 2, True)
    for i in range(22):
        t = math.tau * i / 22; e = c + V(.125 * math.cos(t), .125 * math.sin(t), 0); g.tube([e - V(0, 0, .045), e + V(0, 0, .045)], .0045, "zolty", 6)
    for i in range(3):
        t = math.pi * i / 3; e = V(.122 * math.cos(t), .122 * math.sin(t), -.045); g.tube([c + e, c + V(-e[0], -e[1], -.045)], .0055, "zolty", 6)
    g.turn(*(c - V(0, 0, .065)), [(0, 0), (.018, 0), (.018, .028), (0, .030)], "bl_czerwona", 16, (0, 0, 1))
    for s in (-1, 1):
        g.tube([c - V(0, 0, .06), V(c[0] + s * .10, .125, c[2] - .06)], .008, "bl_czerwona", 9)
    g.pad(.17, .31, .125, .235, -.17, -.04, "bl_mieta", .012); g.turn(.24, .176, -.0405, [(0, 0), (.034, 0), (.034, .002), (0, .002)], "czarny", 20, (0, 0, 1))
    for s in (-1, 1):
        g.soft_hexa([[[V(.24 + s * (a * .088), .300 - a * .075 + b, z) for z in (-.185, -.025)] for b in (0, .016)] for a in (0, 1)], "@bl_czerwona", b=.005)
    g.poly([V(.17, .235, -.0402), V(.31, .235, -.0402), V(.24, .300, -.0402)], "@bl_mieta", V(0, 0, 1)); g.poly([V(.17, .235, -.1698), V(.31, .235, -.1698), V(.24, .300, -.1698)], "@bl_mieta", V(0, 0, -1))
    g.turn(X + .035, .25, .05, [(0, 0), (.028, 0), (.030, .008), (.030, .120), (.022, .134), (0, .136)], "bl_blekit", 18); g.turn(X + .035, .235, .05, [(0, 0), (.031, 0), (.031, .022), (0, .022)], "bl_czerwona", 18); g.tube([V(X + .035, .238, .05), V(X + .01, .205, .05), V(X - .03, .195, .05)], .007, "chrom", 8)
    g.turn(.02, .125, .12, [(0, 0), (.038, 0), (.046, .012), (.044, .026), (.036, .026), (.034, .012), (0, .010)], "bl_niebieska", 20)
    for i in range(12):
        t = i * 2.4; g.ball(.02 + .022 * math.sqrt(i / 12) * math.cos(t), .143 + (i % 2) * .004, .12 + .022 * math.sqrt(i / 12) * math.sin(t), .008, .006, .010, ("zolty", "drewno_ciemne", "tk_zielen")[i % 3], 7, 5)
    g.snake([V(-.10, y1, 0), V(-.095, y1 + .055, 0), V(0, y1 + .075, 0), V(.095, y1 + .055, 0), V(.10, y1, 0)], [.010] * 5, "bl_czerwona", 10)
    g.cell(Facade(g, V(0, 0, Z + .0205), V(0, 0, 1), 1, 0, 1, "@stal"), -.17, .008, .10, .10, ("zoolog", 1), .002)
    if part == "":
        chomik(g, .165, .128, .06, .82)


@item
def klatka_chomik(g):
    """Willa chomika Mietka: kołowrotek, domek, poidło i drzwiczki, które już raz zawiodły."""
    domek_chomika(g, "")


@item
def klatka_chomik_pusta(g):
    domek_chomika(g, "pusta")


@item
def klatka_chomik_zwierz(g):
    domek_chomika(g, "zwierz")


def terrarium(g, part):
    if part == "zwierz":
        waz(g, k=1.25); return
    X, Z, H = .46, .22, .50; w = "drewno_mahon"
    g.pad(-X, X, 0, .08, -Z, Z, w, .012); g.pad(-X, X, H - .05, H, -Z, Z, w, .012); g.pad(-X, X, .06, H - .04, -Z, -Z + .02, w, .004)
    for a in (-X, X - .03):
        g.pad(a, a + .03, .07, H - .04, -Z, Z, w, .006)
    g.box(-X + .03, X - .03, .08, .10, -Z + .02, Z - .02, "@tk_musztarda")
    r = random.Random(8)
    for i in range(30):
        g.ball(r.uniform(-X + .06, X - .06), .101, r.uniform(-Z + .05, Z - .05), r.uniform(.006, .02), .006, r.uniform(.006, .016), r.choice(("tk_szary", "drewno_jasne", "tk_krem")), 8, 5)
    g.snake([V(-.36, .10, -.10), V(-.20, .19, -.12), V(.0, .26, -.08), V(.16, .37, -.10), V(.30, .42, -.08)], [.026, .024, .022, .018, .010], "drewno_ciemne", 12); g.snake([V(.0, .26, -.08), V(.03, .36, -.04), V(-.02, .43, .0)], [.016, .012, .006], "drewno_ciemne", 10)
    g.ball(.27, .115, -.05, .10, .055, .075, "tk_szary", 18, 10); g.ball(.34, .110, .04, .055, .034, .045, "tk_szary", 14, 9)
    for x, z in ((-.36, .08), (.36, -.13), (-.30, -.15)):                 # agawy
        for i in range(8):
            t = math.tau * i / 8; e = V(math.cos(t), 0, math.sin(t)); g.snake([V(x, .10, z), V(x, .15, z) + e * .025, V(x, .155, z) + e * .055], [.010, .012, .002], "tk_oliwka", 7)
    g.turn(-.12, .10, .11, [(0, 0), (.05, 0), (.060, .010), (.060, .028), (.050, .028), (.048, .012), (0, .010)], "bl_niebieska", 22); g.turn(-.12, .118, .11, [(.048, 0), (0, .001)], "woda", 18)
    g.turn(.0, H - .05, .0, [(0, 0), (.030, 0), (.052, .035), (.046, .035), (0, .010)], "bl_czarna", 20, (0, -1, 0)); g.ball(0, H - .085, 0, .020, .020, .020, "swiatlo", 14, 9)
    for q, (a, b) in enumerate(((-X + .03, .02), (-.02, X - .03))):          # dwie przesuwne szyby
        z = Z - .010 - q * .014
        if part == "pusta" and q == 1:
            a, b = a - .33, b - .33
        g.poly([V(a, .08, z), V(b, .08, z), V(b, H - .05, z), V(a, H - .05, z)], "@szyba"); g.pad(a, a + .008, .08, H - .05, z - .003, z + .003, "chrom", .001); g.pad(b - .008, b, .08, H - .05, z - .003, z + .003, "chrom", .001); g.turn((b - .05) if q == 0 else (a + .05), .27, z, [(.016, 0), (.018, .003), (.010, .004), (0, .002)], "chrom", 16)
    if part != "pusta":
        g.pad(-.030, .030, .235, .285, Z - .012, Z + .016, "zloto", .008); g.curve([V(-.016, .28, Z + .002), V(-.016, .315, Z + .002), V(.016, .315, Z + .002), V(.016, .28, Z + .002)], .006, "chrom", 8, 2)
    g.cell(Facade(g, V(0, 0, Z + .0005), V(0, 0, 1), 1, 0, 1, "@stal"), -.30, -.012, .10, .10, ("zoolog", 5), .001)
    for i in range(6):
        g.pad(.12 + i * .045, .145 + i * .045, H - .033, H - .017, Z - .004, Z + .001, "czarny", .001)
    if part == "":
        waz(g, .05, .10, .02, .74)


@item
def terrarium_waz(g):
    """Terrarium węża Zygmunta (w meloniku). Kłódka jest, kluczyk był."""
    terrarium(g, "")


@item
def terrarium_waz_pusta(g):
    terrarium(g, "pusta")


@item
def terrarium_waz_zwierz(g):
    terrarium(g, "zwierz")


def rybka(g, x, y, z, slot, d=1, k=1.0, fin="zolty"):
    """Pucata rybka z wyłupiastymi oczami."""
    X = lambda a: x + d * a * k
    g.loft([(V(X(-.052), y, z), V(0, .006 * k, 0), V(0, 0, .004 * k)), (V(X(-.03), y, z), V(0, .024 * k, 0), V(0, 0, .014 * k)), (V(X(.0), y, z), V(0, .036 * k, 0), V(0, 0, .024 * k)), (V(X(.03), y, z), V(0, .030 * k, 0), V(0, 0, .022 * k)), (V(X(.05), y, z), V(0, .014 * k, 0), V(0, 0, .012 * k)), (V(X(.056), y, z), V(0, .003 * k, 0), V(0, 0, .003 * k))], slot, 14)
    for q in (-1, 1):
        g.loft([(V(X(-.046), y, z), V(.006 * k, 0, 0), V(0, 0, .004 * k)), (V(X(-.075), y + q * .020 * k, z), V(.014 * k, 0, 0), V(0, 0, .004 * k)), (V(X(-.092), y + q * .036 * k, z), V(.003 * k, 0, 0), V(0, 0, .002 * k))], fin, 8)
        g.ball(X(.034), y + .010 * k, z + q * .019 * k, .010 * k, .011 * k, .007 * k, "bl_biala", 12, 8); g.ball(X(.037), y + .011 * k, z + q * .025 * k, .005 * k, .006 * k, .003 * k, "czarny", 8, 6)
        g.loft([(V(X(.008), y - .010 * k, z + q * .022 * k), V(.008 * k, 0, 0), V(0, .003 * k, 0)), (V(X(-.014), y - .022 * k, z + q * .040 * k), V(.010 * k, 0, 0), V(0, .003 * k, 0)), (V(X(-.026), y - .028 * k, z + q * .048 * k), V(.002 * k, 0, 0), V(0, .001, 0))], fin, 8)
    g.loft([(V(X(.012), y + .032 * k, z), V(.016 * k, 0, 0), V(0, 0, .004 * k)), (V(X(-.004), y + .054 * k, z), V(.014 * k, 0, 0), V(0, 0, .003 * k)), (V(X(-.022), y + .062 * k, z), V(.003 * k, 0, 0), V(0, 0, .001))], fin, 8)


def akwarium_xl(g, part):
    """Metr dwadzieścia akwarium na szafce. part: "" całość, "dol" bez wody i ryb, "woda", "rybki"."""
    X, Z, y0, y1 = .62, .26, .52, 1.02; yw = .955
    if part in ("", "rybki"):
        for x, y, z, s, d, k, f in ((-.34, .84, .06, "pomarancz", 1, 1.35, "bl_biala"), (.10, .76, .11, "bl_niebieska", -1, 1.25, "zolty"), (.38, .88, -.04, "zolty", -1, 1.1, "bl_czarna"), (-.10, .90, -.08, "bl_roz", 1, 1.0, "bl_biala"), (-.46, .70, -.03, "bl_czerwona", 1, .95, "zolty"), (.26, .69, .13, "pomarancz", 1, .8, "bl_biala"), (.02, .67, -.02, "tk_fiolet", -1, .9, "bl_mieta")):
            rybka(g, x, y, z, s, d, k, f)
    if part in ("", "woda"):
        g.box(-X + .012, X - .012, .575, yw, -Z + .012, Z - .012, "@woda")
        for i in range(12):
            g.ball(-.50 + .012 * math.sin(i * 2), .60 + i * .029, -.12 + .010 * math.cos(i * 3), .005 + .0004 * i, .005 + .0004 * i, .005, "ceramika", 8, 6)
    if part in ("woda", "rybki"):
        return
    w = "bl_biala"
    g.pad(-X, X, .03, .50, -Z + .01, Z - .01, w, .014); g.pad(-X - .012, X + .012, .49, .525, -Z - .012, Z + .012, "drewno_jasne", .010); g.pad(-X + .02, X - .02, 0, .04, -Z + .03, Z - .03, "bl_czarna", .006)
    f = g.front(Z - .009)
    for s in (-1, 1):
        g.pad(s * .305 - .285, s * .305 + .285, .06, .465, Z - .012, Z + .006, "bl_blekit", .012); g.pad(s * .305 - .22, s * .305 + .22, .115, .41, Z + .002, Z + .012, "bl_blekit", .008); g.snake([V(s * .055, .23, Z + .008), V(s * .055, .24, Z + .030), V(s * .055, .30, Z + .030), V(s * .055, .31, Z + .008)], [.008] * 4, "chrom", 9)
    g.cell(g.front(Z + .0125), -.305, .14, .24, .24, ("zoolog", 3), .001); g.cell(g.front(Z + .0125), .305, .14, .24, .24, ("zoolog", 2), .001)
    # dno: żwir, zamek, skrzynia, rośliny
    g.box(-X + .012, X - .012, .525, .575, -Z + .012, Z - .012, "@tk_krem"); r = random.Random(5)
    for i in range(90):
        x, z, k = r.uniform(-X + .03, X - .03), r.uniform(-Z + .03, Z - .03), r.uniform(.009, .021); g.ball(x, .574, z, k, k * .6, k * .9, r.choice(("tk_szary", "tk_krem", "pomarancz", "bl_niebieska", "bl_mieta")), 7, 5)
    cx, cz = .22, -.07
    for dx, h, rr in ((-.12, .17, .045), (.12, .21, .050), (0, .13, .070)):
        g.turn(cx + dx, .565, cz, [(rr, 0), (rr * .94, h), (rr * 1.18, h + .012), (rr * 1.18, h + .036), (0, h + .036)], "tk_pudr", 20)
        for i in range(6):
            t = math.tau * i / 6; g.pad(cx + dx + rr * 1.05 * math.cos(t) - .009, cx + dx + rr * 1.05 * math.cos(t) + .009, .565 + h + .03, .565 + h + .055, cz + rr * 1.05 * math.sin(t) - .009, cz + rr * 1.05 * math.sin(t) + .009, "tk_pudr", .003)
        g.ball(cx + dx, .565 + h * .62, cz + rr * .93, .010, .017, .006, "czarny", 10, 7)
    g.ball(cx, .600, cz + .064, .026, .042, .010, "czarny", 16, 9); g.turn(cx + .12, .565 + .24, cz, [(.048, 0), (.004, .075), (0, .076)], "bl_czerwona", 18); g.tube([V(cx + .12, .88, cz), V(cx + .12, .915, cz)], .003, "chrom", 6); g.poly([V(cx + .12, .915, cz), V(cx + .12, .893, cz), V(cx + .155, .904, cz)], "@zolty", V(0, 0, 1)); g.poly([V(cx + .12, .915, cz), V(cx + .12, .893, cz), V(cx + .155, .904, cz)], "@zolty", V(0, 0, -1))
    g.pad(-.30, -.19, .570, .625, .06, .13, "drewno_ciemne", .008); g.soft_hexa([[[V(a, .625 + b + (.050 if c == 0 else 0), .055 + c * .075) for c in (0, 1)] for b in (0, .022)] for a in (-.302, -.188)], "@drewno_ciemne", b=.005)      # skrzynia skarbów
    for i in range(9):
        g.ball(-.285 + i * .010, .632 + (i % 3) * .005, .10 + (i % 2) * .012, .009, .005, .009, "zloto", 9, 6)
    for i in range(11):
        x, z, h = r.choice((r.uniform(-.57, -.36), r.uniform(.42, .57), r.uniform(-.1, .04))), r.uniform(-.18, .02), r.uniform(.14, .32); sl = r.choice(("tk_zielen", "tk_oliwka", "bl_mieta"))
        for k in range(5):
            a, l = r.random() * 6.28, r.uniform(.02, .06); e = V(math.cos(a), 0, math.sin(a)); g.snake([V(x, .57, z), V(x, .57 + h * .5, z) + e * l * .3, V(x, .57 + h * r.uniform(.8, 1), z) + e * l], [.006, .009, .002], sl, 7)
    g.pad(-.55, -.45, .78, 1.0, -Z + .012, -Z + .07, "bl_czarna", .012); g.tube([V(-.50, .62, -.12), V(-.50, .80, -.20)], .005, "bl_czarna", 7)
    for a, b, c, d in ((-X, X, Z, Z), (-X, X, -Z, -Z), (-X, -X, -Z, Z), (X, X, -Z, Z)):
        g.poly([V(a, y0, c), V(b, y0, d), V(b, y1, d), V(a, y1, c)], "@szyba")
    for x in (-X, X):
        for z in (-Z, Z):
            g.pad(x - .008, x + .008, y0, y1, z - .008, z + .008, "tk_szary", .002)
    g.pad(-X - .012, X + .012, y1 - .02, y1 + .085, -Z - .012, Z + .012, "bl_czarna", .020); g.box(-X + .06, X - .06, y1 - .024, y1 - .018, -.05, .05, "@swiatlo"); g.pad(-.18, .18, y1 + .083, y1 + .095, -.10, .10, "bl_czarna", .004)
    g.turn(.42, y1 + .083, .06, [(0, 0), (.042, 0), (.044, .006), (.044, .085), (.038, .092), (0, .092)], "zolty", 22); g.turn(.42, y1 + .172, .06, [(0, 0), (.045, 0), (.045, .016), (0, .018)], "bl_czerwona", 22)      # karma dla ryb
    g.glare(g.front(Z + .001), -X, X, y0 + .06, y1 - .04)


@item
def akwarium_duze(g):
    """Akwarium z zamkiem, skarbem i siedmioma rybkami. Wody jest dużo, dopóki się nie przechyli."""
    akwarium_xl(g, "")


@item
def akwarium_duze_dol(g):
    akwarium_xl(g, "dol")


@item
def akwarium_duze_woda(g):
    akwarium_xl(g, "woda")


@item
def akwarium_duze_rybki(g):
    akwarium_xl(g, "rybki")


def kula(g, part):
    if part in ("", "rybki"):
        rybka(g, .01, .165, .01, "pomarancz", 1, 1.25, "bl_biala")
    if part in ("", "woda"):
        g.turn(0, .055, 0, [(0, 0), (.09, 0), (.142, .04), (.163, .10), (.158, .145), (.150, .166), (0, .166)], "woda", 28)
    if part in ("woda", "rybki"):
        return
    g.turn(0, .014, 0, [(0, .034), (.075, .030), (.125, .050), (.140, .062), (0, .066)], "bl_niebieska", 26); r = random.Random(2)
    for i in range(34):
        t, q = r.uniform(0, 6.28), .118 * math.sqrt(r.random()); k = r.uniform(.008, .015); g.ball(q * math.cos(t), .080, q * math.sin(t), k, k * .7, k, r.choice(("bl_biala", "zolty", "bl_mieta", "bl_roz")), 7, 5)
    g.turn(-.07, .075, -.04, [(.030, 0), (.028, .05), (.036, .056), (.036, .066), (0, .068)], "tk_pudr", 16)
    for i in range(6):
        t = i * 1.05; e = V(math.cos(t), 0, math.sin(t)); g.snake([V(.07, .078, -.05), V(.07, .14, -.05) + e * .012, V(.07, .19 + .01 * (i % 3), -.05) + e * .034], [.005, .008, .002], "tk_zielen", 7)
    g.turn(0, 0, 0, [(0, 0), (.095, 0), (.100, .006), (.098, .016), (.080, .022), (.130, .050), (.168, .095), (.182, .150), (.172, .215), (.140, .262), (.128, .275)], "szyba", 34, soft=True)
    g.curve([V(.130 * math.cos(t), .277, .130 * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))], .008, "bl_blekit", 9, 2, True); g.turn(0, 0, 0, [(0, 0), (.097, 0), (.101, .006), (.098, .014), (0, .014)], "bl_blekit", 28)
    g.curve([V(.140 * math.cos(t), .262, .140 * math.sin(t)) for t in (math.tau * i / 30 for i in range(30))], .011, "bl_czerwona", 9, 2, True)   # kokarda
    for s in (-1, 1):
        g.ball(s * .034, .262, .148, .034, .022, .013, "bl_czerwona", 14, 9); g.snake([V(s * .008, .255, .150), V(s * .022, .225, .172), V(s * .034, .195, .180)], [.007, .010, .012], "bl_czerwona", 8)
    g.ball(0, .262, .152, .013, .014, .012, "bl_czerwona", 12, 8)


@item
def akwarium_kula(g):
    """Kula ze złotą rybką i kokardą. Prezent, który trzeba nieść jak zupę."""
    kula(g, "")


@item
def akwarium_kula_dol(g):
    kula(g, "dol")


@item
def akwarium_kula_woda(g):
    kula(g, "woda")


@item
def akwarium_kula_rybki(g):
    kula(g, "rybki")


@item
def kanapa_dla_psa(g):
    """Pikowana kanapa. Dla psa. Lepsza niż wasza."""
    w = "sk_bordo"
    for x in (-.36, .36):
        for z in (-.18, .18):
            g.turn(x, 0, z, [(0, 0), (.018, 0), (.026, .035), (.034, .070), (0, .072)], "zloto", 16)
    g.pad(-.44, .44, .065, .185, -.26, .26, w, .030, .006); g.pad(-.35, .35, .180, .265, -.17, .27, "tk_krem", .040, .014)
    g.pad(-.42, .42, .15, .52, -.29, -.17, w, .050, .008)
    for s in (-1, 1):
        g.pad(s * .405 - .055, s * .405 + .055, .15, .36, -.26, .25, w, .045, .006); g.turn(s * .405, .345, -.25, [(0, 0), (.058, 0), (.064, .008), (.064, .500), (.058, .508), (0, .508)], w, 22, (0, 0, 1)); g.turn(s * .405, .345, .2585, [(.050, 0), (.046, .006), (.020, .010), (0, .008)], "zloto", 20, (0, 0, 1))
    for r_ in range(2):
        for i in range(5):
            g.ball(-.28 + i * .14 + (.07 if r_ else 0) * (1 if i < 4 else 0), .33 + r_ * .10, -.166, .012, .012, .007, "zloto", 12, 8)
    g.snake([V(-.40, .50, -.23), V(-.20, .545, -.23), V(0, .565, -.23), V(.20, .545, -.23), V(.40, .50, -.23)], [.022, .026, .028, .026, .022], "zloto", 12)
    b = V(.16, .285, .10)                                               # nadgryziona kość i łata
    g.snake([b - V(.065, 0, .01), b + V(.065, 0, .01)], [.014, .014], "bl_biala", 12); [g.ball(*(b + V(sx * .072, 0, sx * .011 + sz * .017)), .020, .018, .020, "bl_biala", 14, 9) for sx in (-1, 1) for sz in (-1, 1)]
    g.pad(-.25, -.13, .258, .272, .02, .13, "bl_mieta", .005); [g.tube([V(-.25 + i * .03, .272, .015), V(-.25 + i * .03, .274, .035)], .003, "bl_czerwona", 5) for i in range(5)]
    f = g.front(.2605); g.cell(f, 0, .078, .095, .095, ("zoolog", 9), .003)


@item
def buda_willa(g):
    """Buda z gankiem, skrzynką na listy i anteną. Pies ma kredyt do 2051."""
    g.pad(-.42, .42, 0, .06, -.42, .50, "drewno_ciemne", .012)
    for i in range(6):
        y = .06 + i * .085
        for z0_, z1_ in ((-.38, -.345), (.245, .28)):
            if z1_ > 0 and i < 5:
                g.pad(-.36, -.165, y, y + .080, z0_, z1_, "bl_czerwona", .008); g.pad(.165, .36, y, y + .080, z0_, z1_, "bl_czerwona", .008)
            else:
                g.pad(-.36, .36, y, y + .080, z0_, z1_, "bl_czerwona", .008)
        for s in (-1, 1):
            g.pad(s * .345 - .017, s * .345 + .017, y, y + .080, -.36, .26, "bl_czerwona", .008)
    for z, n in ((.2805, 1), (-.3805, -1)):
        g.poly([V(-.36, .565, z), V(.36, .565, z), V(0, .86, z)], "@bl_czerwona", V(0, 0, n))
    for a in (-.36, .36):
        for z in (-.38, .28):
            g.pad(a - .025, a + .025, .05, .575, z - .025, z + .025, "bl_biala", .008)
    g.curve([V(-.165, .06, .285), V(-.165, .34, .285), *[V(-.165 * math.cos(t), .34 + .165 * math.sin(t), .285) for t in (.4, .8, 1.2, 1.57, 1.94, 2.34, 2.74)], V(.165, .34, .285), V(.165, .06, .285)], .020, "bl_biala", 10, 2)
    q = [V(-.165, .06, .262), V(.165, .06, .262), *[V(.165 * math.cos(t), .34 + .165 * math.sin(t), .262) for t in (0, .4, .8, 1.2, 1.57, 1.94, 2.34, 2.74, 3.14)]]; g.poly(q, "@czarny", V(0, 0, 1))
    for s in (-1, 1):                                                   # dach z gontem
        d = V(s * .50, -.41, 0); n = F.unit(V(s * .41, .50, 0))
        g.soft_hexa([[[V(0, .875, 0) + d * a + n * b + V(0, 0, z) for z in (-.47, .37)] for b in (0, .030)] for a in (0, 1)], "@bl_niebieska", b=.008)
        for i in range(5):
            for j in range(7):
                p0 = V(0, .875, 0) + d * (i * .2) + n * (.030 + .003 * (5 - i) * 0); z = -.465 + j * .119 + (.03 if i % 2 else 0)
                g.soft_hexa([[[p0 + d * a * .215 + n * (b * .014 + a * .012) + V(0, 0, z + c * .112) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@" + ("bl_niebieska" if (i * 3 + j) % 4 else "bl_blekit"), b=.004)
    g.tube([V(0, .912, -.47), V(0, .912, .40)], .026, "bl_biala", 12)
    g.tube([V(-.17, .80, -.25), V(-.17, 1.12, -.25)], .010, "chrom", 9); [g.tube([V(-.17 - .09 + i * .012, 1.00 + i * .035, -.25), V(-.17 + .09 - i * .012, 1.00 + i * .035, -.25)], .0055, "chrom", 7) for i in range(4)]
    g.pad(.18, .28, .73, .98, -.20, -.10, "tk_szary", .010); g.pad(.17, .29, .97, 1.0, -.21, -.09, "bl_czarna", .006)
    g.pad(.30, .40, .30, .38, .30, .42, "bl_blekit", .016); g.tube([V(.35, .05, .36), V(.35, .31, .36)], .014, "drewno_jasne", 9); g.pad(.396, .404, .35, .42, .375, .385, "bl_czerwona", .002)      # skrzynka na listy
    g.pad(-.13, .13, .058, .070, .31, .47, "tk_oliwka", .005); g.cell(g.front(.286), 0, .555, .20, .20, ("zoolog", 9), .003)
    g.turn(-.27, .06, .38, [(0, 0), (.080, 0), (.086, .006), (.070, .050), (.060, .050), (.055, .016), (0, .014)], "zolty", 26); g.ball(-.27, .098, .38, .052, .022, .052, "drewno_ciemne", 16, 8)


@item
def drapak(g):
    """Drapak z hamakiem, budką i kotem, który nie zamierza zejść."""
    g.pad(-.32, .32, 0, .05, -.28, .28, "tk_krem", .018)
    def pal(x, z, y0_, y1_):
        g.turn(x, y0_, z, [(.045, 0), (.045, y1_ - y0_)], "sznur", 18)
        for i in range(int((y1_ - y0_) / .018)):
            g.turn(x, y0_ + i * .018, z, [(.045, .001), (.0505, .006), (.0505, .011), (.045, .016)], "sznur", 16)
    pal(-.20, -.14, .05, 1.42); pal(.20, -.14, .05, .92); pal(.20, .15, .05, .40)
    g.pad(-.02, .32, .40, .435, -.26, .27, "tk_krem", .016)
    g.pad(.0, .32, .62, .92, -.27, .06, "tk_szary", .035); g.turn(.16, .765, .0605, [(0, 0), (.098, 0), (.098, .002), (0, .002)], "czarny", 26, (0, 0, 1)); g.curve([V(.16 + .100 * math.cos(t), .765 + .100 * math.sin(t), .060) for t in (math.tau * i / 26 for i in range(26))], .014, "tk_krem", 9, 2, True)
    g.pad(-.02, .34, .915, .950, -.29, .08, "tk_krem", .014)
    for s in (-1, 1):
        g.ball(.16 + s * .034, .785, .064, .014, .017, .006, "zolty", 14, 9); g.ball(.16 + s * .034, .785, .069, .005, .013, .003, "czarny", 9, 7)       # ktoś patrzy z budki
    g.turn(-.20, 1.42, -.14, [(0, 0), (.16, 0), (.185, .020), (.190, .060), (.165, .072), (.140, .040), (0, .032)], "tk_krem", 30)
    c = V(-.20, 1.48, -.13); m = "pomarancz"                              # rudy kot, rozlany po miseczce
    g.ball(*c, .150, .060, .118, m, 26, 14); g.ball(*(c + V(-.085, .035, .085)), .068, .060, .062, m, 22, 13); g.snake([c + V(.12, 0, .03), c + V(.18, -.04, .08), c + V(.19, -.16, .10), c + V(.16, -.25, .10)], [.024, .024, .022, .018], m, 12); g.ball(*(c + V(.158, -.262, .10)), .019, .024, .019, "bl_biala", 12, 8)
    for i in range(4):
        g.curve([c + V(.02 + i * .035, .061 * math.cos(q) * (1 - i * .06), .118 * math.sin(q) * .98) for q in (-.9, -.45, 0, .45, .9)], .007, "bl_czerwona", 7)
    for s in (-1, 1):
        e = c + V(-.085 + s * .038, .088, .080); g.loft([(e, V(.022, 0, 0), V(0, 0, .012)), (e + V(s * .006, .040, 0), V(.002, 0, 0), V(0, 0, .002))], m, 10)
        g.curve([c + V(-.085 + s * .026 + a * .011, .040 - .006 * (1 - a * a), .146) for a in (-1, -.5, 0, .5, 1)], .0035, "czarny", 6); g.ball(*(c + V(-.085 + s * .016, .014, .140)), .018, .014, .012, "bl_biala", 12, 8)
        g.snake([c + V(-.06 + s * .04, -.02, .09), c + V(-.06 + s * .042, -.05, .135), c + V(-.06 + s * .044, -.09, .150)], [.020, .019, .021], m, 10); g.ball(*(c + V(-.06 + s * .044, -.105, .152)), .022, .016, .022, "bl_biala", 12, 8)
    g.ball(*(c + V(-.085, .026, .150)), .008, .006, .005, "bl_roz", 10, 7)
    g.tube([V(.30, .925, .07), V(.30, .60, .085)], .003, "bl_czerwona", 6); g.ball(.30, .58, .085, .022, .030, .020, "tk_szary", 14, 9); [g.ball(.30 + s * .014, .606, .085, .011, .012, .005, "bl_roz", 10, 7) for s in (-1, 1)]; g.snake([V(.30, .553, .085), V(.31, .52, .09), V(.295, .49, .085)], [.004, .003, .002], "bl_roz", 6)      # myszka
    g.ball(-.10, .090, .16, .042, .042, .042, "bl_czerwona", 18, 11); g.curve([V(-.10, .090, .16) + V(.043 * math.cos(t), .020 * math.sin(3 * t), .043 * math.sin(t)) for t in (math.tau * i / 24 for i in range(24))], .004, "bl_roz", 6, 2, True)


@item
def karma_dla_psa(g):
    """Worek karmy 15 kg o smaku listonosza."""
    c = "pomarancz"
    g.loft([(V(0, .002, 0), V(.17, 0, 0), V(0, 0, .085)), (V(0, .02, 0), V(.215, 0, 0), V(0, 0, .115)), (V(0, .20, 0), V(.230, 0, 0), V(0, 0, .135)), (V(0, .42, 0), V(.222, 0, 0), V(0, 0, .125)), (V(0, .58, 0), V(.215, 0, 0), V(0, 0, .080)), (V(0, .66, 0), V(.212, 0, 0), V(0, 0, .022)), (V(0, .70, 0), V(.212, 0, 0), V(0, 0, .010))], c, 34)
    g.pad(-.214, .214, .665, .715, -.014, .014, "bl_czerwona", .005)
    for i in range(20):
        g.tube([V(-.20 + i * .021, .690, .0145), V(-.19 + i * .021, .690, .0145)], .0028, "bl_biala", 5)
    f = g.front(.139); g.cell(f, 0, .10, .34, .34, ("zoolog", 6), .001)


# --- stary dwór ---
def pajeczyna(g, o, a, b, k=1.0, n=5):
    """Pajęczyna rozpięta w kącie: o = róg, a i b = krawędzie (wektory)."""
    o, a, b = V(*o), V(*a), V(*b); P_ = lambda t, r: o + (a * math.cos(t) + b * math.sin(t)) * r
    T = [math.pi / 2 * i / n for i in range(n + 1)]
    for t in T:
        g.tube([o, P_(t, 1.0 if t in (T[0], T[-1]) else .88)], .0016 * k, "bl_biala", 5)
    for r in (.25, .45, .65, .84):
        for t0, t1 in zip(T, T[1:]):
            m = (t0 + t1) / 2; g.curve([P_(t0, r), P_(m, r * .86), P_(t1, r)], .0014 * k, "bl_biala", 5)


def pajak(g, x, y, z, k=1.0):
    g.ball(x, y, z, .016 * k, .015 * k, .018 * k, "bl_czarna", 12, 8); g.ball(x, y + .003 * k, z + .020 * k, .010 * k, .010 * k, .010 * k, "bl_czarna", 10, 7)
    for s in (-1, 1):
        g.ball(x + s * .005 * k, y + .007 * k, z + .028 * k, .004 * k, .004 * k, .003 * k, "bl_biala", 7, 5)
        for i in range(4):
            g.tube([V(x, y, z + (.012 - i * .007) * k), V(x + s * .026 * k, y + .016 * k, z + (.024 - i * .015) * k), V(x + s * .042 * k, y - .012 * k, z + (.032 - i * .021) * k)], .0022 * k, "bl_czarna", 5)


@item
def duch(g):
    """Duch Hieronim: prześcieradło, muszka, wąs i kapcie. Mieszka tu najdłużej."""
    n, prof = 40, [(.0, 1.42), (.10, 1.40), (.18, 1.34), (.235, 1.24), (.25, 1.12), (.255, .98), (.29, .82), (.335, .62), (.38, .42), (.43, .22)]
    R_ = lambda i, j: prof[j][0] * (1 + (.10 * math.sin(6 * math.tau * i / n) * max(0, (j - 4) / 5)))
    P_ = lambda i, j: V(R_(i, j) * math.sin(math.tau * i / n), prof[j][1] - (.05 * (1 + math.sin(6 * math.tau * i / n)) if j == len(prof) - 1 else 0), R_(i, j) * math.cos(math.tau * i / n) * .92)
    for j in range(len(prof) - 1):
        for i in range(n):
            q = [P_(i, j), P_(i + 1, j), P_(i + 1, j + 1), P_(i, j + 1)]; h = [F.unit(V(p[0], .10 if j > 3 else (p[1] - 1.12), p[2]) + V(0, .001, 0)) for p in q]
            if j == 0:
                q, h = [q[0], q[2], q[3]], [h[0], h[2], h[3]]
            g.poly(q, "@tk_biel", sum(h), normals=h)
    for s in (-1, 1):
        g.ball(s * .085, 1.20, .208, .040, .052, .022, "czarny", 18, 11); g.ball(s * .078, 1.222, .230, .012, .014, .006, "bl_biala", 9, 6); g.ball(s * .150, 1.125, .185, .032, .020, .014, "bl_roz", 12, 8)
        g.snake([V(s * .006, 1.095, .245), V(s * .060, 1.080, .248), V(s * .110, 1.115, .225)], [.016, .020, .005], "drewno_ciemne", 12)
        g.snake([V(s * .215, .98, .06), V(s * .34, .96, .15), V(s * .40, 1.06, .22)], [.075, .062, .040], "tk_biel", 14)
        g.loft([(V(s * .10, .055, -.02), V(.05, 0, 0), V(0, .035, 0)), (V(s * .10, .060, .08), V(.062, 0, 0), V(0, .050, 0)), (V(s * .10, .050, .19), V(.054, 0, 0), V(0, .040, 0)), (V(s * .10, .045, .235), V(.012, 0, 0), V(0, .010, 0))], "bl_czerwona", 18); g.ball(s * .10, .105, .165, .026, .024, .024, "bl_biala", 12, 8); g.pad(s * .10 - .058, s * .10 + .058, 0, .022, -.07, .225, "bl_czarna", .010)
        g.loft([(V(0, .985, .270), V(0, .014, 0), V(0, 0, .010)), (V(s * .045, .990, .272), V(0, .034, 0), V(0, 0, .014)), (V(s * .080, .990, .262), V(0, .030, 0), V(0, 0, .008))], "bl_czerwona", 12)
    g.ball(0, .986, .280, .016, .018, .014, "bl_czerwona", 12, 8); g.ball(0, 1.045, .247, .034, .024, .010, "czarny", 14, 8)


@item
def kanapa_nawiedzona(g):
    """Kanapa, która ziewa: siedzisko z zębami, guziki jak oczy i nogi z pazurami."""
    m, d = "tk_fiolet", "drewno_mahon"
    g.pad(-.98, .98, .14, .27, -.40, .40, d, .035)
    for sx in (-1, 1):
        for z in (-.32, .33):
            g.snake([V(sx * .84, .17, z), V(sx * .90, .10, z + .02), V(sx * .87, .045, z + .04)], [.050, .040, .042], d, 14)
            for q in (-1, 0, 1):
                g.loft([(V(sx * .87 + q * .028, .035, z + .06), V(.014, 0, 0), V(0, .016, 0)), (V(sx * .87 + q * .034, .026, z + .10), V(.010, 0, 0), V(0, .012, 0)), (V(sx * .87 + q * .036, .006, z + .125), V(.002, 0, 0), V(0, .002, 0))], "bl_biala", 9)
    # oparcie w trzy garby, pikowane
    g.loft([(V(x, .60 + h / 2 - .12, -.30 - .02 * (h > .7)), V(0, h / 2 + .10, 0), V(0, .03, .105)) for x, h in ((-.93, .30), (-.88, .52), (-.70, .66), (-.50, .64), (-.32, .70), (0, .84), (.32, .70), (.50, .64), (.70, .66), (.88, .52), (.93, .30))], m, 30)
    top = [V(x, .62 + h - .075, -.30) for x, h in ((-.95, .28), (-.88, .50), (-.70, .655), (-.50, .635), (-.32, .70), (0, .845), (.32, .70), (.50, .635), (.70, .655), (.88, .50), (.95, .28))]
    g.snake(top, [.030, .034, .036, .034, .036, .044, .036, .034, .036, .034, .030], d, 14); g.ball(0, 1.42, -.30, .075, .060, .045, d, 20, 12); g.ball(0, 1.43, -.262, .032, .032, .014, "zloto", 16, 10)
    for s in (-1, 1):                                                   # oczy: pikowane guziki, jeden zaspany
        g.ball(s * .30, .98, -.185, .105, .115, .035, "bl_biala", 26, 15); g.ball(s * .285, .965, -.155, .048, .055, .018, "tk_zielen", 18, 11); g.ball(s * .282, .962, -.140, .018, .036, .010, "czarny", 14, 9); g.ball(s * .265, .990, -.134, .012, .013, .005, "bl_biala", 9, 6)
        lid = .060 if s < 0 else .020; g.loft([(V(s * .30 - .112, .98 + lid, -.185), V(0, .008, 0), V(0, 0, .008)), (V(s * .30 - .07, 1.005 + lid * .7, -.170), V(0, .050, 0), V(0, 0, .042)), (V(s * .30, 1.022 + lid * .4, -.165), V(0, .062, 0), V(0, 0, .052)), (V(s * .30 + .07, 1.005 + lid * .7, -.170), V(0, .050, 0), V(0, 0, .042)), (V(s * .30 + .112, .98 + lid, -.185), V(0, .008, 0), V(0, 0, .008))], m, 16)
        for x, y in ((.62, .86), (.72, 1.04), (.52, 1.10), (.10, 1.18), (.62, .68)):
            g.ball(s * x, y, -.198, .018, .018, .010, "zloto", 12, 8)
        # podłokietniki zwinięte w ślimaka
        g.pad(s * .92 - .10, s * .92 + .10, .22, .60, -.34, .38, m, .060); g.turn(s * .92, .62, -.36, [(0, 0), (.105, 0), (.118, .012), (.118, .755), (.105, .767), (0, .767)], m, 28, (0, 0, 1))
        g.curve([V(s * .92 + (.088 - .0125 * t) * math.cos(t * s + 1.57), .62 + (.088 - .0125 * t) * math.sin(t * s + 1.57), .412) for t in (i * .35 for i in range(19))], .009, "zloto", 8)
    # otwarta "paszcza": siedzisko uchylone, język i zęby
    g.pad(-.80, .80, .25, .335, -.22, .36, "sk_bordo", .030); g.soft_hexa([[[V(x, .385 + .105 * k + t * .115, -.24 + k * .66) for k in (0, 1)] for t in (0, 1)] for x in (-.81, .81)], "@" + m, b=.050)
    g.box(-.76, .76, .33, .47, -.20, .28, "@czarny")
    for i in range(9):
        x = -.68 + i * .17; h = .075 if i % 2 else .055
        g.turn(x, .485, .385, [(.036, 0), (.030, h * .5), (.008, h), (0, h + .004)], "ceramika", 14, (0, -1, .12))
        if i < 8:
            g.turn(x + .085, .325, .325, [(.032, 0), (.026, h * .45), (.007, h * .9), (0, h * .92)], "ceramika", 14, (0, 1, 0))
    g.loft([(V(.10, .345, .10), V(.13, 0, 0), V(0, .022, 0)), (V(.12, .355, .34), V(.14, 0, 0), V(0, .026, 0)), (V(.14, .315, .43), V(.13, 0, 0), V(0, .020, .012)), (V(.16, .235, .455), V(.10, 0, 0), V(0, .010, .018)), (V(.17, .200, .455), V(.02, 0, 0), V(0, .004, .006))], "bl_roz", 20); g.snake([V(.11, .372, .16), V(.125, .383, .33), V(.143, .335, .444), V(.158, .255, .470)], [.005, .006, .006, .003], "bl_czerwona", 7)
    pajeczyna(g, (.86, 1.02, -.245), (-.26, .05, 0), (.02, -.30, .05), 1.4); pajak(g, .66, .80, -.185, 1.2)


@item
def lustro_duch(g):
    """Lustro, w którym ktoś już stoi. Macha."""
    d = "zloto"
    for s in (-1, 1):
        g.snake([V(s * .34, .10, 0), V(s * .36, .05, .12), V(s * .35, .025, .25)], [.032, .030, .034], "drewno_mahon", 12); g.snake([V(s * .34, .10, 0), V(s * .36, .05, -.12), V(s * .35, .025, -.25)], [.032, .030, .034], "drewno_mahon", 12)
        g.turn(s * .43, .10, 0, [(.030, 0), (.036, .05), (.022, .10), (.026, .50), (.036, .56), (.024, .62), (.024, 1.05), (.040, 1.10), (.030, 1.14), (.014, 1.20), (0, 1.22)], "drewno_mahon", 18); g.tube([V(s * .43, .92, 0), V(s * .36, .92, 0)], .016, d, 10); g.ball(s * .47, .92, 0, .028, .028, .028, d, 14, 9)
    g.tube([V(-.42, .22, 0), V(.42, .22, 0)], .020, "drewno_mahon", 12)
    E_ = lambda t, a, b, z: V(a * math.cos(t), 1.00 + b * math.sin(t), z); T = [math.tau * i / 44 for i in range(44)]
    g.poly([E_(t, .325, .66, .012) for t in T], "@lustro", V(0, 0, 1)); g.poly([E_(t, .345, .68, -.030) for t in T], "@drewno_ciemne", V(0, 0, -1))
    g.curve([E_(t, .345, .68, -.004) for t in T], .036, d, 14, 1, True); g.curve([E_(t, .312, .645, .016) for t in T], .010, d, 9, 1, True)
    for i in range(24):
        g.ball(*E_(math.tau * i / 24, .350, .688, .024), .016, .016, .012, d, 10, 7)
    g.ball(0, 1.745, 0, .09, .075, .040, d, 20, 12); g.ball(0, 1.75, .036, .055, .050, .020, "bl_biala", 18, 11)      # czaszeczka na szczycie, uśmiechnięta
    for s in (-1, 1):
        g.ball(s * .020, 1.758, .052, .013, .016, .007, "czarny", 10, 7); g.snake([V(s * .07, 1.72, 0), V(s * .17, 1.74, .005), V(s * .21, 1.68, .005), V(s * .17, 1.645, .005)], [.022, .020, .016, .006], d, 11)
    g.ball(0, 1.738, .056, .005, .007, .004, "czarny", 8, 6); [g.tube([V(q * .010, 1.722, .053), V(q * .010, 1.712, .051)], .002, "czarny", 5) for q in (-1, 0, 1)]
    # odbicie: duch macha (płaskorzeźba tuż przy szkle)
    g.loft([(V(0, .50, .014), V(.20, 0, 0), V(0, 0, .006)), (V(.01, .70, .016), V(.16, 0, 0), V(0, 0, .012)), (V(0, .92, .018), V(.125, 0, 0), V(0, 0, .016)), (V(0, 1.10, .018), V(.115, 0, 0), V(0, 0, .018)), (V(0, 1.22, .017), V(.085, 0, 0), V(0, 0, .014)), (V(0, 1.28, .016), V(.010, 0, 0), V(0, 0, .004))], "tk_biel", 24)
    for q in range(4):
        g.ball(-.15 + q * .10, .50, .014, .052, .045, .006, "tk_biel", 12, 7)
    g.snake([V(.09, .90, .018), V(.17, .98, .020), V(.19, 1.10, .020), V(.18, 1.16, .020)], [.036, .030, .028, .030], "tk_biel", 12)
    for s in (-1, 1):
        g.ball(s * .040, 1.13, .034, .018, .026, .006, "czarny", 14, 9)
    g.ball(0, 1.06, .036, .020, .028, .005, "czarny", 14, 9)
    pajeczyna(g, (-.30, .50, .03), (.02, .24, 0), (.22, -.10, 0), 1.2)


@item
def zbroja(g):
    """Zbroja rycerska na cokole. Pusta, choć zegarek nosi."""
    c, d = "stal", "zloto"
    g.pad(-.30, .30, 0, .08, -.24, .26, "drewno_mahon", .014); g.pad(-.26, .26, .08, .12, -.20, .22, "drewno_ciemne", .010)
    for s in (-1, 1):
        x = s * .105
        for i in range(4):                                               # łuskowy but
            g.ball(x, .150 - i * .006, -.02 + i * .055, .058 - i * .005, .040 - i * .005, .052, c, 16, 10)
        g.turn(x, .16, -.02, [(.050, 0), (.062, .04), (.072, .16), (.060, .29), (.056, .31)], c, 22); g.ball(x, .49, .005, .072, .062, .070, c, 20, 12); g.ball(x, .49, .070, .024, .030, .014, d, 12, 8)
        g.turn(x, .52, -.01, [(.058, 0), (.080, .06), (.092, .20), (.090, .27), (0, .28)], c, 22)
        for y in (.20, .43, .56):
            g.turn(x, y, -.015, [(.0605 if y < .5 else .076, 0), (.070 if y < .5 else .084, .006), (.070 if y < .5 else .084, .016), (.0605 if y < .5 else .078, .022)], d, 22)
    # fartuch z płytek, kirys, naramienniki
    for i in range(3):
        g.turn(0, .76 + i * .045, 0, [(.200 - i * .010, 0), (.206 - i * .010, .004), (.188 - i * .012, .055)], c, 30)
    g.loft([(V(0, .88, 0), V(.155, 0, 0), V(0, 0, .115)), (V(0, .96, .006), V(.170, 0, 0), V(0, 0, .135)), (V(0, 1.10, .014), V(.205, 0, 0), V(0, 0, .160)), (V(0, 1.24, .006), V(.205, 0, 0), V(0, 0, .145)), (V(0, 1.34, 0), V(.150, 0, 0), V(0, 0, .105)), (V(0, 1.38, 0), V(.080, 0, 0), V(0, 0, .075))], c, 32)
    g.snake([V(0, .94, .146), V(0, 1.10, .178), V(0, 1.26, .150), V(0, 1.34, .112)], [.006, .010, .009, .005], d, 9); g.turn(0, .90, 0, [(.166, 0), (.180, .006), (.180, .030), (.170, .036)], "drewno_ciemne", 30); g.pad(-.034, .034, .895, .945, .135, .160, d, .008)
    for s in (-1, 1):
        g.ball(s * .235, 1.265, 0, .100, .085, .098, c, 22, 13)
        for i in range(2):
            g.ball(s * (.262 + i * .012), 1.215 - i * .045, 0, .084 - i * .006, .050, .086 - i * .006, c, 18, 10)
        g.ball(s * .240, 1.330, .045, .018, .018, .018, d, 11, 8)
    # lewa ręka na biodrze, prawa z halabardą
    g.snake([V(-.275, 1.17, 0), V(-.345, 1.03, -.02), V(-.375, .955, -.01)], [.052, .050, .046], c, 16); g.ball(-.38, .935, 0, .060, .058, .058, c, 16, 10); g.snake([V(-.37, .92, .02), V(-.30, .86, .09), V(-.235, .845, .115)], [.046, .044, .050], c, 16); g.ball(-.205, .845, .125, .052, .042, .045, c, 16, 10); g.turn(-.262, .850, .106, [(.050, 0), (.050, .024)], "drewno_ciemne", 16, (1, -.05, .35)); g.turn(-.262, .895, .122, [(0, 0), (.024, 0), (.024, .010), (0, .012)], d, 16, (.1, .5, .85))      # zegarek
    g.snake([V(.275, 1.17, 0), V(.345, 1.05, .02), V(.372, .985, .05)], [.052, .050, .046], c, 16); g.ball(.375, .97, .055, .060, .058, .058, c, 16, 10); g.snake([V(.375, .97, .07), V(.385, 1.02, .16), V(.385, 1.06, .20)], [.046, .044, .048], c, 16)
    h = .385; g.turn(h, .12, .235, [(0, 0), (.018, .0), (.019, .01), (.019, 1.66), (0, 1.67)], "drewno_mahon", 14); [g.ball(h - .004, 1.085 - i * .026, .215 + .014, .036, .016, .040, c, 12, 8) for i in range(4)]
    g.turn(h, 1.74, .235, [(.026, 0), (.030, .02), (.024, .16), (.028, .18), (.016, .22), (.002, .42), (0, .42)], c, 14)
    g.soft_hexa([[[V(h + .02 + a * .17, 1.83 + (b - .5) * (.09 + a * .20) - a * .01, .235 + z * (.014 - a * .010)) for z in (-1, 1)] for b in (0, 1)] for a in (0, 1)], "@" + c, b=.004); g.loft([(V(h - .015, 1.84, .235), V(0, .030, 0), V(0, 0, .012)), (V(h - .08, 1.835, .235), V(0, .018, 0), V(0, 0, .009)), (V(h - .13, 1.80, .235), V(0, .002, 0), V(0, 0, .002))], c, 12)
    # hełm z przyłbicą i pióropuszem
    g.turn(0, 1.375, 0, [(.088, 0), (.098, .012), (.082, .03), (.080, .05)], d, 26); g.ball(0, 1.515, -.005, .118, .135, .128, c, 28, 17)
    g.loft([(V(0, 1.43, .060), V(.080, 0, 0), V(0, .010, .050)), (V(0, 1.47, .090), V(.104, 0, 0), V(0, .0, .066)), (V(0, 1.52, .095), V(.114, 0, 0), V(0, .0, .066)), (V(0, 1.565, .072), V(.112, 0, 0), V(0, .0, .070))], c, 24)
    for s in (-1, 1):
        g.pad(*sorted((s * .020, s * .088)), 1.535, 1.552, .118, .166, "czarny", .004); g.ball(s * .054, 1.544, .158, .008, .008, .006, "neon", 9, 6); g.turn(s * .110, 1.53, .01, [(.026, 0), (.026, .010), (.016, .018), (0, .018)], d, 16, (s, 0, 0))
        for i in range(3):
            g.ball(s * (.030 + i * .020), 1.470 - i * .002, .154 - i * .008, .005, .012, .005, "czarny", 7, 5)
    g.snake([V(0, 1.63, -.06), V(0, 1.72, -.08), V(0, 1.76, -.16), V(0, 1.70, -.25), V(0, 1.58, -.29)], [.020, .044, .054, .046, .010], "bl_czerwona", 16); g.snake([V(0, 1.64, -.03), V(.01, 1.78, -.03), V(.015, 1.83, -.10), V(.01, 1.79, -.18)], [.014, .034, .038, .008], "bl_czerwona", 14)
    pajeczyna(g, (-.255, 1.16, .03), (-.12, -.20, -.02), (.10, -.16, .10), 1.2)


@item
def kufer_mimik(g):
    """Kufer z zębami. Podobno nie gryzie, tylko podgryza."""
    w, d = "drewno_ciemne", "zloto"; X, Z = .46, .29
    g.pad(-X, X, .05, .40, -Z, Z, "drewno_mahon", .020)
    for x in (-X + .05, 0, X - .05):
        g.pad(x - .045, x + .045, .045, .405, -Z - .012, Z + .012, w, .010)
        for y in (.09, .35):
            g.ball(x, y, Z + .013, .013, .013, .008, d, 10, 7)
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.ball(sx * (X - .06), .035, sz * (Z - .06), .050, .040, .050, w, 14, 9)
        g.pad(*sorted((sx * (X + .004), sx * (X + .020))), .18, .24, -.07, .07, d, .006); g.curve([V(sx * (X + .02), .21, -.055), V(sx * (X + .06), .17, -.045), V(sx * (X + .068), .15, 0), V(sx * (X + .06), .17, .045), V(sx * (X + .02), .21, .055)], .010, d, 9)
    g.box(-X + .03, X - .03, .38, .402, -Z + .03, Z - .03, "@czarny"); g.pad(-X - .006, X + .006, .385, .425, Z - .035, Z + .016, d, .008)
    # uchylone wieko: łuk na zawiasie z tyłu, odchylony o ~28 stopni
    a = math.radians(-28); c, s = math.cos(a), math.sin(a); H = lambda x, y, z: V(x, .415 + (y * c - (z + Z) * s), -Z + (y * s + (z + Z) * c))
    n = 14; arc = [(Z * math.cos(math.pi * i / n), Z * .72 * math.sin(math.pi * i / n) + .05) for i in range(n + 1)]
    for x0_, x1_, k, sl in [(-X, X, 0, "@drewno_mahon")] + [(x - .045, x + .045, .012, "@" + w) for x in (-X + .05, 0, X - .05)]:
        A = [(z * (1 + k * 3), y + (k if y > .051 else 0)) for z, y in arc]
        for (z0_, y0_), (z1_, y1_) in zip(A, A[1:]):
            g.poly([H(x0_, y0_, z0_), H(x1_, y0_, z0_), H(x1_, y1_, z1_), H(x0_, y1_, z1_)], sl, H(0, (y0_ + y1_) / 2, (z0_ + z1_) / 2) - H(0, .05, 0))
        for x, nn in ((x0_, -1), (x1_, 1)):
            g.poly([H(x, y, z) for z, y in A] + [H(x, 0, -Z), H(x, 0, Z)], sl, V(nn, 0, 0))
    g.poly([H(-X, 0, -Z), H(X, 0, -Z), H(X, 0, Z), H(-X, 0, Z)], "@sk_bordo", H(0, -1, 0) - H(0, 0, 0))
    for z, y in ((Z, .025),):
        g.soft_hexa([[[H(x, y + v, z + q) for q in (-.03, .016)] for v in (-.03, .035)] for x in (-X - .006, X + .006)], "@" + d, b=.008)
    # oczy pod wiekiem, zęby, język
    for q in (-1, 1):
        e = H(q * .17, .125, Z * .93); g.ball(*(e + V(0, .035, .015)), .066, .070, .050, "bl_biala", 20, 12); g.ball(*(e + V(-q * .010, .030, .060)), .028, .034, .012, "zolty", 14, 9); g.ball(*(e + V(-q * .011, .030, .069)), .010, .025, .007, "czarny", 10, 7)
        g.snake([e + V(-q * .075, .075, .045), e + V(0, .108, .050), e + V(q * .075, .125, .030)], [.012, .018, .010], w, 10)
    for i in range(10):
        x = -.38 + i * .0845; h = .065 + .018 * (i % 2); o = H(x, -.005, Z - .025); g.turn(*o, [(.026, 0), (.021, h * .5), (.006, h), (0, h + .003)], "ceramika", 12, tuple(H(0, -1, 0) - H(0, 0, 0)))
        if i < 9:
            g.turn(x + .042, .415, Z - .030, [(.024, 0), (.019, h * .45), (.005, h * .85), (0, h * .87)], "ceramika", 12)
    g.loft([(V(.05, .410, -.05), V(.10, 0, 0), V(0, .020, 0)), (V(.06, .440, .16), V(.11, 0, 0), V(0, .024, 0)), (V(.075, .445, .30), V(.105, 0, 0), V(0, .022, .006)), (V(.09, .390, .365), V(.095, 0, 0), V(0, .010, .020)), (V(.10, .290, .375), V(.080, 0, 0), V(0, .003, .020)), (V(.105, .235, .372), V(.012, 0, 0), V(0, .003, .004))], "bl_roz", 20)
    r = random.Random(3)
    for i in range(26):
        g.ball(r.uniform(-.38, -.10), .405 + r.uniform(0, .02), r.uniform(-.20, .12), .020, .008, .020, "zloto", 10, 6)
    g.cell(Facade(g, V(X + .001, 0, 0), V(1, 0, 0), 1, 0, 1, "@stal"), 0, .265, .11, .11, ("dwor", 9), .002)


@item
def lalka_bujana(g):
    """Lalka na bujanym krześle. Krzesło buja się samo, lalka udaje, że nie wie."""
    w = "drewno_ciemne"
    for s in (-1, 1):
        x = s * .25
        g.snake([V(x, .10, -.42), V(x, .035, -.22), V(x, .020, 0), V(x, .035, .22), V(x, .10, .40)], [.020, .024, .024, .024, .020], w, 12)
        g.tube([V(x, .035, .19), V(x * .96, .42, .20)], .018, w, 12); g.tube([V(x, .035, -.19), V(x * .96, .42, -.20), V(x * .92, 1.05, -.34)], .018, w, 12); g.ball(x * .92, 1.075, -.345, .028, .034, .028, w, 14, 9)
        g.tube([V(x * .96, .42, .20), V(x * 1.02, .62, .21)], .015, w, 10); g.snake([V(x * .98, .645, -.245), V(x * 1.02, .64, 0), V(x * 1.04, .635, .24)], [.018, .022, .026], w, 12)
        for z in (-.10, .05):
            g.turn(x, .43, z, [(.010, 0), (.016, .06), (.009, .10), (.015, .15), (.010, .205)], w, 10)
    g.pad(-.27, .27, .405, .445, -.24, .25, w, .014); g.pad(-.225, .225, .440, .480, -.19, .21, "sk_bordo", .020)
    for i in range(5):
        x = -.16 + i * .08; g.tube([V(x, .44, -.215), V(x, .98, -.325)], .009, w, 9)
    g.soft_hexa([[[V(x, .93 + b * .15 + (.02 if abs(x) < .1 else 0), -.315 - b * .035 + z) for z in (-.014, .014)] for b in (0, 1)] for x in (-.25, .25)], "@" + w, b=.010); g.tube([V(-.24, .22, .195), V(.24, .22, .195)], .012, w, 10)
    # lalka: sukienka z falbaną, porcelanowa buzia, warkocze
    g.turn(0, .475, .0, [(0, 0), (.175, .0), (.185, .025), (.150, .06), (.095, .16), (.070, .25), (.080, .30), (.050, .345), (0, .35)], "bl_roz", 28, (0, 1, -.12))
    for i in range(16):
        t = math.tau * i / 16; g.ball(.178 * math.sin(t), .487 + .022 * math.cos(t), .178 * math.cos(t), .036, .020, .036, "bl_biala", 9, 6)
    g.pad(-.052, .052, .60, .76, .020, .062, "bl_biala", .014)
    for s in (-1, 1):
        g.snake([V(s * .070, .775, -.03), V(s * .135, .69, .02), V(s * .10, .60, .10)], [.034, .028, .022], "bl_roz", 12); g.ball(s * .092, .585, .115, .024, .022, .022, "ceramika", 12, 8)
        g.snake([V(s * .060, .505, .14), V(s * .062, .495, .25), V(s * .064, .40, .285)], [.028, .026, .022], "bl_biala", 12); g.loft([(V(s * .064, .385, .270), V(.026, 0, 0), V(0, .024, 0)), (V(s * .064, .372, .315), V(.030, 0, 0), V(0, .022, 0)), (V(s * .064, .368, .345), V(.008, 0, 0), V(0, .006, 0))], "bl_czarna", 12)
        g.snake([V(s * .105, .945, -.055), V(s * .155, .88, -.02), V(s * .150, .80, .01), V(s * .155, .74, .03)], [.030, .032, .028, .010], "drewno_ciemne", 12); g.ball(s * .152, .775, .022, .026, .018, .020, "bl_czerwona", 12, 8)
    g.ball(0, .935, -.025, .118, .122, .108, "ceramika", 28, 17); g.ball(0, .968, -.050, .126, .110, .104, "drewno_ciemne", 26, 15); g.snake([V(-.095, .975, .045), V(-.03, 1.005, .068), V(.05, 1.0, .066), V(.10, .965, .042)], [.022, .026, .026, .020], "drewno_ciemne", 12)
    for s in (-1, 1):
        g.ball(s * .042, .930, .072, .024, .028, .012, "bl_biala", 16, 10); g.ball(s * .044 - .006, .930, .082, .011, .013, .006, "czarny", 11, 7); g.ball(s * .066, .898, .066, .022, .015, .010, "bl_roz", 12, 8); [g.tube([V(s * .042 + q * .012, .954, .076), V(s * .042 + q * .018, .968, .078)], .0020, "czarny", 5) for q in (-1, 0, 1)]
    g.ball(0, .884, .082, .016, .010, .007, "bl_czerwona", 12, 7); g.tube([V(.075, .985, .070), V(.052, .955, .083), V(.060, .935, .083)], .0018, "czarny", 5); g.loft([(V(0, 1.075, -.03), V(.012, 0, 0), V(0, .016, 0)), (V(.05, 1.085, -.03), V(0, .030, 0), V(0, 0, .014)), (V(.085, 1.085, -.03), V(0, .020, 0), V(0, 0, .008))], "bl_czerwona", 10); g.loft([(V(0, 1.075, -.03), V(.012, 0, 0), V(0, .016, 0)), (V(-.05, 1.085, -.03), V(0, .030, 0), V(0, 0, .014)), (V(-.085, 1.085, -.03), V(0, .020, 0), V(0, 0, .008))], "bl_czerwona", 10); g.ball(0, 1.078, -.03, .016, .016, .014, "bl_czerwona", 10, 7)


@item
def gargulec(g):
    """Gargulec domowy. Był na dachu, ale marzł."""
    c, k = "kamien", "tk_szary"
    g.pad(-.26, .26, 0, .12, -.24, .26, c, .022); g.pad(-.21, .21, .11, .20, -.19, .21, k, .018)
    g.loft([(V(0, .20, -.04), V(.12, 0, 0), V(0, 0, .11)), (V(0, .30, -.05), V(.165, 0, 0), V(0, 0, .15)), (V(0, .44, -.03), V(.150, 0, 0), V(0, 0, .13)), (V(0, .55, .00), V(.115, 0, 0), V(0, 0, .095)), (V(0, .62, .02), V(.07, 0, 0), V(0, 0, .07))], c, 26); g.ball(0, .36, .085, .095, .12, .045, k, 18, 11)
    for i in range(4):
        g.curve([V(-.065 + .01 * abs(i - 1.5), .29 + i * .042, .126), V(0, .283 + i * .042, .133), V(.065 - .01 * abs(i - 1.5), .29 + i * .042, .126)], .0045, c, 6)
    for s in (-1, 1):
        g.ball(s * .135, .275, .055, .075, .080, .105, c, 18, 11); g.ball(s * .135, .220, .155, .055, .032, .065, c, 14, 9)
        g.snake([V(s * .115, .53, .02), V(s * .165, .42, .08), V(s * .125, .30, .165), V(s * .105, .235, .185)], [.046, .042, .036, .034], c, 14)
        for q in (-1, 0, 1):
            g.turn(s * .135 + q * .030, .215, .205, [(.013, 0), (.009, .018), (0, .036)], "bl_czarna", 8, (0, -.35, 1)); g.ball(s * .105 + q * .020, .212, .200, .013, .013, .018, c, 9, 6)
        # skrzydła: trzy palce i błona
        A = V(s * .08, .52, -.09); tips = [V(s * .30, .82, -.14), V(s * .38, .60, -.20), V(s * .33, .42, -.20), V(s * .15, .33, -.17)]
        for t in tips:
            g.snake([A, (A + t) / 2 + V(0, .03, -.03), t], [.020, .015, .006], c, 9)
        for a, b in zip(tips, tips[1:]):
            m = (a + b) / 2 * .80 + A * .20
            for nn in (V(0, 0, 1), V(0, 0, -1)):
                g.poly([A, a, m], "@" + k, nn); g.poly([A, m, b], "@" + k, nn)
        g.loft([(V(s * .070, .775, -.005), V(.024, 0, 0), V(0, 0, .024)), (V(s * .110, .835, -.020), V(.018, 0, 0), V(0, 0, .018)), (V(s * .115, .895, .005), V(.004, 0, 0), V(0, 0, .004))], "bl_czarna", 12)
        g.loft([(V(s * .100, .700, .01), V(0, .034, 0), V(0, 0, .012)), (V(s * .165, .735, -.010), V(0, .026, 0), V(0, 0, .009)), (V(s * .215, .760, -.030), V(0, .003, 0), V(0, 0, .002))], c, 12)
        g.ball(s * .046, .725, .098, .030, .030, .020, "bl_biala", 16, 10); g.ball(s * .040, .722, .114, .012, .014, .007, "czarny", 10, 7); g.snake([V(s * .088, .768, .085), V(s * .050, .760, .112), V(s * .014, .742, .118)], [.012, .018, .012], c, 10)
        g.turn(s * .040, .640, .118, [(.010, 0), (.007, .014), (0, .030)], "ceramika", 9, (0, 1, .05))
    g.ball(0, .700, .020, .118, .108, .100, c, 26, 16); g.ball(0, .665, .090, .080, .046, .050, c, 20, 12); g.ball(0, .700, .130, .030, .022, .018, k, 14, 9); g.curve([V(-.060, .652, .122), V(0, .640, .140), V(.060, .652, .122)], .006, "czarny", 8)
    g.snake([V(0, .24, -.16), V(.12, .20, -.20), V(.24, .23, -.16), V(.27, .30, -.08)], [.034, .028, .020, .012], c, 12); g.loft([(V(.27, .30, -.08), V(.010, 0, 0), V(0, 0, .010)), (V(.275, .335, -.065), V(.030, 0, 0), V(0, 0, .010)), (V(.28, .375, -.05), V(.002, 0, 0), V(0, 0, .002))], c, 9)
    g.turn(0, .560, .012, [(.088, 0), (.098, .010), (.098, .040), (.088, .050)], "bl_czerwona", 24, (0, 1, .10)); g.snake([V(.055, .575, .100), V(.075, .50, .140), V(.080, .42, .150)], [.024, .026, .022], "bl_czerwona", 12); [g.tube([V(.066 + i * .009, .415, .150), V(.066 + i * .010, .385, .152)], .004, "bl_czerwona", 5) for i in range(4)]       # szalik, bo marzł


@item
def kociolek(g):
    """Kociołek na trójnogu z zupą ogórkową, która mruga."""
    c = "bl_czarna"
    for i in range(3):
        t = math.tau * i / 3 + .5; e = V(math.sin(t), 0, math.cos(t)); g.snake([e * .20 + V(0, .16, 0), e * .27 + V(0, .08, 0), e * .29 + V(0, .012, 0)], [.036, .028, .034], c, 12)
        l = V(math.sin(t + 1.05), 0, math.cos(t + 1.05)); g.snake([l * .04 + V(0, .03, 0), l * .23 + V(0, .034, 0)], [.030, .034], "drewno_ciemne", 11); g.turn(*(l * .23 + V(0, .034, 0)), [(.034, 0), (.026, .002), (0, .003)], "drewno_jasne", 12, tuple(l))
    for i in range(9):
        t = i * 2.4; q = .04 + .012 * i; g.loft([(V(q * math.sin(t), .05, q * math.cos(t)), V(.026, 0, 0), V(0, 0, .026)), (V(q * math.sin(t) + .01, .10, q * math.cos(t)), V(.020, 0, 0), V(0, 0, .020)), (V(q * math.sin(t), .15 + .01 * (i % 3), q * math.cos(t)), V(.002, 0, 0), V(0, 0, .002))], ("pomarancz", "zolty", "bl_czerwona")[i % 3], 9)
    g.turn(0, .12, 0, [(0, 0), (.14, .010), (.245, .070), (.300, .170), (.305, .260), (.270, .350), (.245, .385), (.285, .410), (.295, .430), (.285, .448), (.255, .450), (.235, .400), (0, .395)], c, 40, soft=True)
    g.turn(0, .525, 0, [(.238, 0), (.12, .010), (0, .012)], "sluz", 32); r = random.Random(4)
    for i in range(16):
        t, q = r.uniform(0, 6.28), .20 * math.sqrt(r.random()); k = r.uniform(.014, .040); g.ball(q * math.cos(t), .536, q * math.sin(t), k, k * .75, k, "sluz", 14, 9)
    for x, z in ((-.09, .10), (.07, .13)):                                # oczy w zupie (oliwki)
        g.ball(x, .552, z, .038, .038, .038, "bl_biala", 16, 10); g.ball(x + .004, .562, z + .031, .017, .018, .010, "tk_zielen", 12, 8); g.ball(x + .004, .563, z + .039, .008, .009, .004, "czarny", 9, 6)
    for i in range(4):                                                  # ściekająca zupa
        t = -.5 + i * .38; e = V(math.sin(t), 0, math.cos(t)); l = (.10, .17, .07, .13)[i]; g.snake([e * .262 + V(0, .568, 0), e * .302 + V(0, .555, 0), e * .300 + V(0, .515, 0), e * (.292 + l * .10) + V(0, .52 - l, 0)], [.020, .024, .020, .026], "sluz", 11)
    for s in (-1, 1):
        g.curve([V(s * .300 + s * .030 * math.sin(t), .43 + .045 * math.cos(t), .045 * math.sin(t * 2) * .3) for t in (math.tau * i / 18 for i in range(18))], .010, "stal", 9, 2, True)
    g.snake([V(.10, .53, -.08), V(.22, .72, -.16), V(.31, .88, -.21)], [.016, .017, .020], "drewno_jasne", 12); g.ball(.31, .885, -.212, .026, .026, .026, "drewno_jasne", 12, 8)
    g.ball(-.10, .550, -.09, .050, .022, .026, "tk_zielen", 14, 9)
    g.cell(g.front(.309), 0, .225, .15, .15, ("dwor", 13), .001)


@item
def ksiega_zaklec(g):
    """Księga na pulpicie z łap. Czyta was, zanim wy przeczytacie ją."""
    w, d = "drewno_mahon", "zloto"
    g.turn(0, 0, 0, [(0, 0), (.20, 0), (.21, .012), (.19, .035), (.09, .060), (.045, .10), (.060, .16), (.038, .22), (.034, .52), (.055, .58), (.040, .64), (.060, .74), (0, .75)], w, 28)
    for i in range(3):
        t = math.tau * i / 3 + math.pi / 3 * 0 + .52; e = V(math.sin(t), 0, math.cos(t)); g.snake([e * .12 + V(0, .05, 0), e * .22 + V(0, .055, 0), e * .275 + V(0, .025, 0)], [.036, .034, .036], w, 12)
        for q in (-1, 0, 1):
            f = V(math.cos(t), 0, -math.sin(t)); g.ball(*(e * .30 + f * q * .024 + V(0, .018, 0)), .014, .016, .020, d, 10, 7)
    a = math.radians(24); c, s = math.cos(a), math.sin(a); H = lambda x, y, z: V(x, .80 + y * c - z * s, y * s + z * c)       # pulpit pochylony ku +Z
    hx = lambda x0, x1, y0, y1, z0, z1, sl, b=.006: g.soft_hexa([[[H(x, y, z) for z in (z0, z1)] for y in (y0, y1)] for x in (x0, x1)], "@" + sl, b=b)
    hx(-.31, .31, -.030, 0, -.22, .22, w, .010); hx(-.31, .31, -.01, .045, .20, .228, w, .008); hx(-.285, .285, .0, .020, -.205, .195, "sk_bordo", .006)
    for q in (-1, 1):                                                   # wybrzuszone stronice
        n = 8; top = [(q * .262 * i / n, .026 + .052 * math.sin(math.pi * (i / n) ** .6) + (.016 if i == n else 0)) for i in range(n + 1)]
        top[0] = (0, .032)
        for (x0, y0), (x1, y1) in zip(top, top[1:]):
            g.poly([H(x0, y0, -.19), H(x1, y1, -.19), H(x1, y1, .18), H(x0, y0, .18)], "@papier", H(0, 1, 0) - H(0, 0, 0)); g.poly([H(x0, .02, .18), H(x1, .02, .18), H(x1, y1, .18), H(x0, y0, .18)], "@tk_krem", V(0, 0, 1)); g.poly([H(x0, .02, -.19), H(x1, .02, -.19), H(x1, y1, -.19), H(x0, y0, -.19)], "@tk_krem", V(0, 0, -1))
        g.poly([H(q * .262, .02, -.19), H(q * .262, .02, .18), H(q * .262, top[-1][1], .18), H(q * .262, top[-1][1], -.19)], "@tk_krem", V(q, 0, 0))
        Y = lambda u: float(np.interp(abs(u), [abs(p[0]) for p in top], [p[1] for p in top])) + .0022
        if q < 0:                                                        # rysunek: kanapa z nogami, strzałki
            for z in (-.14, -.115, .10, .125, .15):
                g.tube([H(-.22, Y(.22), z), H(-.135, Y(.135), z), H(-.05, Y(.05), z)], .0022, "tk_szary", 5)
            g.curve([H(x, Y(x), z) for x, z in ((-.20, .03), (-.20, -.04), (-.18, -.06), (-.17, -.02), (-.10, -.02), (-.09, -.06), (-.07, -.04), (-.07, .03))], .004, "sk_bordo", 6, 1, True)
            for x in (-.18, -.09):
                g.tube([H(x, Y(x), .035), H(x + .012, Y(x + .012), .065), H(x + .028, Y(x + .028), .067)], .0032, "sk_bordo", 5)
        else:
            for i in range(9):
                z = -.15 + i * .034; g.tube([H(.05, Y(.05), z), H(.12, Y(.12), z), H(.22 - .05 * (i % 3), Y(.22 - .05 * (i % 3)), z)], .0021, "tk_szary", 5)
    # oko na zakładce i czaszkowa świeczka
    g.snake([H(0, .04, .16), H(.004, .035, .215), H(.006, -.02, .245), H(.006, -.09, .235)], [.010, .010, .009, .006], "bl_czerwona", 9)
    g.ball(.0, .60, .075, .050, .046, .044, "bl_biala", 20, 12); g.ball(0, .60, .112, .024, .024, .012, "tk_fiolet", 14, 9); g.ball(0, .60, .121, .010, .018, .005, "czarny", 10, 7); g.curve([V(.052 * math.cos(t), .60 + .046 * math.sin(t), .085) for t in (math.tau * i / 20 for i in range(20))], .011, d, 9, 2, True)      # oko w trzonie
    g.snake([V(.05, .70, -.03), V(.24, .68, -.05), V(.36, .74, -.05), V(.375, .82, -.05)], [.016, .015, .014, .016], d, 11); g.turn(.375, .82, -.05, [(0, 0), (.030, .004), (.056, .018), (.052, .022), (.024, .014), (.024, .020), (0, .020)], d, 22); g.turn(.375, .835, -.05, [(0, 0), (.026, 0), (.026, .13), (.020, .14), (0, .135)], "wosk", 18); [g.snake([V(.375 + .024 * math.sin(t), .972, -.05 + .024 * math.cos(t)), V(.375 + .029 * math.sin(t), .95, -.05 + .029 * math.cos(t)), V(.375 + .029 * math.sin(t), .95 - l, -.05 + .029 * math.cos(t))], [.006, .007, .009], "wosk", 8) for t, l in ((.3, .05), (2.2, .08), (4.1, .04))]; g.ball(.375, .998, -.05, .012, .026, .012, "swiatlo", 12, 9)


# --- drobiazgi: łupy i znaleziska z szuflad (scripts/items/loot_models.gd) ---
def sheet(g, o, w, h, cell, t=0.0, n=(0, 1, 0), up=(0, 0, -1), two=False):
    """Druk z arkusza drobiazgi.png (tools/textures/loot_art.py) na płasko: o = środek, n = skąd się patrzy, up = góra druku, t = obrót."""
    n, up = F.unit(V(*n)), F.unit(V(*up)); r = np.cross(up, n); u, v = r * math.cos(t) + up * math.sin(t), up * math.cos(t) - r * math.sin(t)
    cx, cy = cell % 4, cell // 4; e = .002; uv = [((cx + a) / 4, (cy + b) / 4) for a, b in ((e, 1 - e), (1 - e, 1 - e), (1 - e, e), (e, e))]
    P_ = [V(*o) + u * a * w / 2 + v * b * h / 2 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; g.poly(P_, "@drobiazgi", n, uv2=uv)
    if two:
        g.poly(P_, "@drobiazgi", -n, uv2=uv)


def wrap(g, r, y0, y1, A, cell, m=16):
    """Etykieta owinięta dookoła butelki o osi Y."""
    cx, cy = cell % 4, cell // 4; e = lambda t: V(math.sin(t), 0, math.cos(t))
    for i in range(m):
        a, b = i / m, (i + 1) / m; p, q = e(-A + 2 * A * a), e(-A + 2 * A * b)
        g.poly([p * r + V(0, y0, 0), q * r + V(0, y0, 0), q * r + V(0, y1, 0), p * r + V(0, y1, 0)], "@drobiazgi", p + q, normals=[p, q, q, p], uv2=[((cx + a) / 4, (cy + .998) / 4), ((cx + b) / 4, (cy + .998) / 4), ((cx + b) / 4, (cy + .002) / 4), ((cx + a) / 4, (cy + .002) / 4)])


def banknote(g, o, w=.19, d=.092, t=0.0, curl=.0):
    """Stówka z drukiem po obu stronach, lekko wygięta."""
    m = 6; c, s_ = math.cos(t), math.sin(t); pt = lambda a, b: V(o[0] + a * c + b * s_, o[1] + curl * (2 * a / w) ** 2, o[2] - a * s_ + b * c)
    for i in range(m):
        a, b = -w / 2 + w * i / m, -w / 2 + w * (i + 1) / m; q = [pt(a, d / 2), pt(b, d / 2), pt(b, -d / 2), pt(a, -d / 2)]; uv = [(i / m / 4, .2495), ((i + 1) / m / 4, .2495), ((i + 1) / m / 4, .0005), (i / m / 4, .0005)]
        g.poly(q, "@drobiazgi", V(0, 1, 0), uv2=uv); g.poly([p - V(0, .0004, 0) for p in q], "@drobiazgi", V(0, -1, 0), uv2=uv)


def wad(g, x, y, z, t=0.0, h=.026, seed=1):
    """Paczka stówek w banderoli."""
    r = random.Random(seed); c, s_ = math.cos(t), math.sin(t); R_ = lambda a, b, k: V(x + a * c + b * s_, y + k, z - a * s_ + b * c); n = 9
    for i in range(n):
        e = r.uniform(-.0016, .0016); g.hexa([[[R_(a + e, b + e * .7, k) for b in (-.046, .046)] for k in (h * i / n, h * (i + .86) / n)] for a in (-.095, .095)], "@" + ("bl_biala", "bl_mieta", "tk_krem")[i % 3])
    banknote(g, (x, y + h + .0006, z), t=t); u, v = V(c, 0, -s_), V(s_, 0, c); q = .021
    g.soft_hexa([[[R_(a, b, k) for b in (-.0472, .0472)] for k in (-.0008, h + .0012)] for a in (-q, q)], "@pomarancz", b=.0012); sheet(g, R_(0, 0, h + .0016), q * 2, .094, 9, t)


@item
def lup_cash(g):
    """Trzy paczki stówek i dwie luźne na wierzchu."""
    wad(g, 0, .001, -.026, .04, seed=1); wad(g, .004, .001, .070 - .026 + .026, -.06, seed=2); wad(g, -.004, .0300, .020, .30, seed=3)
    banknote(g, (.030, .0605, .030), t=-.35, curl=.006); banknote(g, (-.030, .0630, .008), t=.75, curl=.010)


@item
def lup_envelope(g):
    """Gruba koperta przewiązana gumką: znaczek, pieczątka i stówki wystające z rozdarcia."""
    g.pad(-.120, .120, 0, .022, -.064, .064, "karton", .008, .004); sheet(g, (0, .0268, 0), .222, .112, 5)
    for i in range(5):
        banknote(g, (.052 + i * .009, .0065 + i * .0030, (-1) ** i * .003), t=.03 * (i - 2))
    for i in range(9):                                                  # rozdarty brzeg
        z = -.056 + i * .014; g.poly([V(.112, .0205, z - .007), V(.112, .0205, z + .007), V(.124 + .006 * (i % 2), .0195, z)], "@tk_braz", V(0, 1, 0))
    for x in (.012, .017):                                            # gumka
        g.curve([V(x, .0278, -.052), V(x + .001, .0282, 0), V(x, .0278, .052), V(x, .014, .0665), V(x, -.0005, .050), V(x, -.0005, -.050), V(x, .014, -.0665)], .0015, "bl_czerwona", 6, 3, True)


@item
def lup_watch(g):
    """Złoty zegarek w otwartym etui na poduszce."""
    g.pad(-.066, .066, 0, .046, -.052, .052, "tk_granat", .010); g.pad(-.056, .056, .036, .054, -.042, .042, "tk_krem", .012, .004)
    c = lambda y0, y1, d0, d1: [[[V(x, .046 + y * .985 + d * -.17, -.050 - y * .17 - d) for d in (d0, d1)] for y in (y0, y1)] for x in (-.066, .066)]
    g.soft_hexa(c(0, .098, 0, .016), "@tk_granat", b=.005); g.soft_hexa(c(.010, .088, -.003, .001), "@tk_krem", b=.001)
    for z in (-1, 1):                                                   # bransoleta z ogniw
        for i in range(4):
            q = .030 + i * .0085; g.pad(-.0125 + i * .0008, .0125 - i * .0008, .054 - i * i * .0011, .060 - i * i * .0011, min(z * q, z * (q + .0072)), max(z * q, z * (q + .0072)), "zloto", .0025)
    g.turn(0, .053, 0, [(0, 0), (.028, 0), (.033, .004), (.033, .009), (.030, .013), (.0265, .013), (.0255, .0105)], "zloto", 36); sheet(g, (0, .0641, 0), .0512, .0512, 2, .0)
    for i in range(40):                                                 # karbowany pierścień
        a = math.tau * i / 40; e = V(math.sin(a), 0, math.cos(a)); g.ball(*(e * .0322 + V(0, .0635, 0)), .0016, .0022, .0016, "zloto", 6, 4)
    for i in range(3):
        g.pad(-.010 + .0068 * i, -.0045 + .0068 * i, .0592, .0612, .0325, .0335, "zloto", .0004)
    g.turn(0, .044, .0525, [(.008, 0), (.007, .003), (0, .004)], "zloto", 16, (0, 0, 1)); g.tube([(-.050, .046, -.0505), (.050, .046, -.0505)], .0032, "zloto", 8)
    g.turn(.032, .060, 0, [(0, 0), (.0045, 0), (.0045, .006), (0, .007)], "zloto", 12, (1, 0, 0))


@item
def lup_phone(g):
    """Smartfon: ekran z wiadomościami od teściowej, pęknięty róg i etui z uszami."""
    g.pad(-.047, .047, 0, .0135, -.090, .090, "bl_roz", .010); g.pad(-.0425, .0425, .004, .0152, -.0855, .0855, "bl_czarna", .007)
    sheet(g, (0, .0156, 0), .078, .160, 1); g.pad(-.011, .011, .0148, .0161, -.0775, -.0735, "czarny", .0006); g.turn(.008, .0160, -.0755, [(.0012, 0), (0, .0003)], "bl_niebieska", 8)
    for q in (-1, 1):                                                   # uszy królika na etui
        g.loft([((q * .022, .006, -.086), (.013, 0, 0), (0, .005, 0)), ((q * .024, .006, -.102), (.013, 0, 0), (0, .005, 0)), ((q * .027, .006, -.118), (.009, 0, 0), (0, .004, 0)), ((q * .028, .006, -.124), (.003, 0, 0), (0, .002, 0))], "bl_roz", 16)
        g.loft([((q * .023, .0100, -.094), (.006, 0, 0), (0, .0015, 0)), ((q * .025, .0098, -.106), (.007, 0, 0), (0, .0016, 0)), ((q * .027, .0088, -.116), (.003, 0, 0), (0, .001, 0))], "bl_biala", 10)
    for z in (-.040, -.018):
        g.pad(.0455, .0485, .005, .0095, z - .008, z + .008, "bl_biala", .001)
    g.curve([V(-.040, .006, .088), V(-.056, .004, .102), V(-.050, .004, .118), V(-.036, .005, .108), V(-.040, .006, .090)], .0013, "bl_biala", 6, 4); g.ball(-.053, .008, .121, .008, .008, .008, "zolty", 14, 9); g.ball(-.053, .010, .129, .0035, .002, .003, "pomarancz", 8, 5)


@item
def lup_jewelry(g):
    """Szkatułka: aksamit, perły przewieszone przez krawędź, pierścionek i złoto."""
    w = "drewno_mahon"; g.pad(-.11, .11, .010, .080, -.075, .075, w, .010); g.pad(-.116, .116, .004, .020, -.081, .081, "drewno_ciemne", .006)
    for x in (-.095, .095):
        for z in (-.060, .060):
            g.ball(x, .006, z, .010, .007, .010, "zloto", 12, 7)
    g.pad(-.098, .098, .072, .086, -.063, .063, "sk_bordo", .008, .003)
    c = lambda y0, y1, d0, d1, i=0: [[[V(x, .080 + y * .90 - d * .43, -.072 - y * .43 - d * .90) for d in (d0, d1)] for y in (y0, y1)] for x in (-.11 + i, .11 - i)]
    g.soft_hexa(c(0, .150, 0, .026), "@" + w, b=.008); g.soft_hexa(c(.012, .138, -.004, .002, .012), "@sk_bordo", b=.002); g.soft_hexa(c(.024, .126, -.007, -.003, .030), "@lustro", b=.001)
    for x0 in (-.112, .098):
        for z in (-.077, .063):
            g.pad(x0, x0 + .014, .012, .078, z, z + .014, "zloto", .004)
    g.pad(-.014, .014, .044, .072, .072, .080, "zloto", .004); g.turn(0, .058, .080, [(.0035, 0), (0, .001)], "czarny", 8, (0, 0, 1))
    pts = [V(-.070, .092, -.030), V(-.030, .094, -.045), V(.015, .093, -.020), V(-.010, .094, .025), V(-.055, .093, .040), V(-.066, .090, .072), V(-.060, .060, .086), V(-.040, .040, .088), V(-.022, .062, .086), V(-.020, .090, .070)]
    n = 34
    for i in range(n):
        t = i / (n - 1) * (len(pts) - 1); j = min(int(t), len(pts) - 2); p = pts[j] * (1 - t + j) + pts[j + 1] * (t - j); g.ball(*p, .0062, .0062, .0062, "bl_biala", 9, 6)
    g.curve([V(.060 + .014 * math.cos(t), .096 + .014 * math.sin(t), .015) for t in (math.tau * i / 14 for i in range(14))], .0018, "zloto", 7, 2, True); g.turn(.060, .110, .015, [(.004, 0), (.008, .005), (.005, .009), (0, .009)], "bl_blekit", 8)
    g.turn(.022, .0868, .038, [(0, 0), (.0135, 0), (.0145, .002), (.0110, .004), (0, .004)], "zloto", 24); g.turn(.022, .0905, .038, [(.0092, 0), (.0098, .003), (.0060, .007), (0, .0072)], "bl_czerwona", 8); [g.ball(.022 + .0125 * math.cos(a), .0905, .038 + .0125 * math.sin(a), .0020, .0020, .0020, "bl_biala", 7, 5) for a in (math.tau * i / 10 for i in range(10))]
    g.curve([V(-.020 + .1 * t, .0885 + .001 * math.sin(20 * t), -.050 + .010 * math.sin(9 * t)) for t in (i / 12 for i in range(13))], .0022, "zloto", 7, 3)
    for i in range(9):
        g.turn(.055 + .012 * (i % 2), .087 + (i // 3) * .0026, -.034 + .014 * (i % 3), [(0, 0), (.015, 0), (.015, .0022), (0, .0024)], "zloto", 18)


@item
def lup_console(g):
    """Konsola z padem: biała skorupa, czarny środek, niebieska kreska światła."""
    g.pad(-.150, .150, .006, .026, -.115, .115, "bl_biala", .008); g.pad(-.142, .142, .022, .052, -.108, .110, "bl_czarna", .006); g.pad(-.150, .150, .047, .068, -.115, .115, "bl_biala", .009, .003)
    f = g.front(.1105); F.rb(f, -.130, .070, .0345, .0385, 0, .0016, "@neon", .0004); F.rb(f, .084, .096, .031, .043, 0, .002, "@chrom", .001); F.rb(f, .106, .128, .031, .042, 0, .002, "@czarny", .001)
    sheet(g, (.095, .0716, .070), .070, .049, 10, -.10); g.pad(-.075, .010, .0350, .0375, .1085, .1125, "czarny", .0006)
    for x in (.030, .050):
        F.rb(f, x, x + .013, .027, .032, 0, .0014, "@tk_szary", .0006)
    g.curve([V(-.12, .012, -.112), V(-.145, .008, -.130), V(-.10, .007, -.142), V(-.02, .007, -.135), V(.03, .007, -.146), V(.08, .007, -.134), V(.07, .008, -.122)], .0028, "czarny", 7); g.pad(.058, .082, .001, .016, -.128, -.114, "czarny", .003)
    b = g.front(-.108, 0, True); g.vents(b, -.12, .12, .028, .046, 5)
    for x in (-.12, .12):
        for z in (-.09, .09):
            g.turn(x, 0, z, [(0, 0), (.010, 0), (.010, .008)], "guma", 12)
    t = .30; R_ = lambda x, y, z: V(-.01 + x * math.cos(t) + z * math.sin(t), .070 + y, .005 - x * math.sin(t) + z * math.cos(t)); u, k = V(math.cos(t), 0, -math.sin(t)), V(math.sin(t), 0, math.cos(t))
    for s_ in (-1, 1):
        g.loft([(R_(s_ * .040, .017, -.030), u * .008, V(0, .006, 0)), (R_(s_ * .044, .018, -.022), u * .026, V(0, .015, 0)), (R_(s_ * .050, .017, .005), u * .024, V(0, .016, 0)), (R_(s_ * .060, .013, .036), u * .015, V(0, .012, 0)), (R_(s_ * .064, .010, .046), u * .004, V(0, .004, 0))], "bl_czarna", 14)
        o = R_(s_ * .022, .026, .010); g.turn(*o, [(.010, 0), (.007, .004), (.006, .009), (.0095, .012), (.007, .014), (0, .013)], "tk_szary", 16)
    g.soft_hexa([[[R_(x, y, z) for z in (-.030, .014)] for y in (.004, .031)] for x in (-.042, .042)], "@bl_czarna", b=.008)
    for i, c in enumerate(("bl_czerwona", "zolty", "bl_mieta", "bl_niebieska")):
        a = math.tau * i / 4; g.turn(*R_(.048 + .0095 * math.cos(a), .031, -.010 + .0095 * math.sin(a)), [(.0046, 0), (.0040, .003), (0, .0038)], c, 12)
    for a, b_ in ((.012, .004), (.004, .012)):
        g.soft_hexa([[[R_(-.048 + x * a, y, -.010 + z * b_) for z in (-1, 1)] for y in (.030, .035)] for x in (-1, 1)], "@tk_szary", b=.001)


@item
def lup_whisky(g):
    """Whisky kolekcjonerska: ciężka butelka, bursztyn pod samą szyjkę, lak na korku i medal na wstążce."""
    r = [(0, .012), (.037, .012), (.0425, .018), (.0425, .168), (.0385, .184), (.0215, .202), (.0145, .214), (.0140, .232), (0, .233)]; g.turn(0, 0, 0, r, "bursztyn", 32)
    g.turn(0, 0, 0, [(0, 0), (.042, 0), (.047, .005), (.047, .170), (.0425, .188), (.0245, .206), (.0170, .218), (.0165, .262), (.0195, .264), (.0195, .272), (.0165, .273)], "sloik", 34)
    for i in range(12):                                                 # szlif przy dnie
        a = math.tau * i / 12; g.tube([(.0468 * math.sin(a), .006, .0468 * math.cos(a)), (.0474 * math.sin(a), .030, .0474 * math.cos(a))], .0016, "sloik", 6)
    g.turn(0, .258, 0, [(.0200, 0), (.0212, .004), (.0206, .016), (.0220, .022), (.0205, .034), (.0150, .039), (0, .040)], "sk_bordo", 26); [g.snake([V(.0205 * math.sin(a), .262, .0205 * math.cos(a)), V(.0190 * math.sin(a), .262 - l, .0190 * math.cos(a))], [.0030, .0038], "sk_bordo", 8) for a, l in ((.2, .012), (1.5, .020), (2.9, .009), (4.4, .017), (5.4, .010))]
    g.turn(0, .2975, 0, [(.011, 0), (.010, .0015), (.007, .0005), (0, .0005)], "zloto", 20)
    wrap(g, .0476, .044, .134, 1.30, 4); [g.turn(0, y, 0, [(.0474, 0), (.0482, .001), (.0474, .002)], "zloto", 34) for y in (.0405, .1360)]
    g.turn(0, .2085, 0, [(.0235, 0), (.0240, .003), (.0210, .005)], "zloto", 26); g.curve([V(.012, .208, .022), V(.018, .192, .040), V(.016, .176, .0475)], .0016, "sk_bordo", 6); sheet(g, (.014, .164, .0500), .034, .034, 12, -.12, (.14, .10, 1), (0, 1, 0), True)


@item
def lup_piggy(g):
    """Świnka-skarbonka w kwiatki. Patrzy, jakby wiedziała."""
    p, c = "bl_roz", "czarny"
    g.loft([((0, .088, -.092), (.004, 0, 0), (0, .004, 0)), ((0, .090, -.082), (.040, 0, 0), (0, .038, 0)), ((0, .090, -.045), (.068, 0, 0), (0, .064, 0)), ((0, .090, .005), (.074, 0, 0), (0, .068, 0)), ((0, .092, .050), (.064, 0, 0), (0, .060, 0)), ((0, .094, .082), (.042, 0, 0), (0, .042, 0)), ((0, .094, .092), (.028, 0, 0), (0, .026, 0))], p, 30)
    g.turn(0, .092, .086, [(.026, 0), (.029, .012), (.028, .020), (.022, .022), (0, .021)], "tk_roz", 24, (0, 0, 1))
    for s in (-1, 1):
        g.turn(s * .010, .093, .107, [(.0052, 0), (.0050, .0012), (0, .0010)], "sk_bordo", 12, (0, 0, 1)); g.ball(s * .028, .118, .083, .0085, .010, .006, "bl_biala", 12, 8); g.ball(s * .0275, .117, .0882, .0048, .0062, .004, c, 10, 7)
        g.loft([((s * .034, .144, .040), (.018, 0, 0), (0, 0, .007)), ((s * .046, .164, .044), (.014, 0, 0), (0, 0, .006)), ((s * .056, .172, .054), (.004, 0, 0), (0, 0, .003))], "tk_roz", 14); g.ball(s * .052, .092, .062, .012, .009, .008, "tk_roz", 12, 7)
        for z in (-.045, .045):
            g.turn(s * .040, 0, z, [(0, 0), (.017, 0), (.019, .004), (.018, .040), (0, .046)], p, 18); g.turn(s * .040, 0, z, [(.0195, .001), (.0200, .008), (.0192, .010)], "tk_roz", 18)
        for a, y, z in ((.071, .108, -.010), (.066, .070, -.034)):
            for i in range(5):
                t = math.tau * i / 5; g.ball(s * a, y + .008 * math.sin(t), z + .008 * math.cos(t), .003, .005, .005, "bl_biala", 8, 5)
            g.ball(s * (a + .002), y, z, .003, .004, .004, "zolty", 8, 5)
    g.pad(-.0045, .0045, .1555, .1592, -.026, .020, c, .0015); g.turn(-.0022, .166, -.002, [(0, 0), (.0150, 0), (.0160, .0010), (.0160, .0032), (.0150, .0042), (0, .0042)], "zloto", 26, (1, 0, 0)); sheet(g, (.0755, .104, .012), .058, .041, 15, .10, (1, .12, 0), (0, 1, 0)); g.curve([V(-.018, .076, .0985), V(0, .070, .1035), V(.018, .076, .0985)], .0016, "sk_bordo", 6); g.curve([V(0, .100, -.088), V(.010, .108, -.100), V(-.004, .118, -.106), V(-.010, .106, -.110), V(.004, .098, -.116)], .0035, p, 9)


@item
def lup_album(g):
    """Album rodzinny: zdjęcie na okładce, okute rogi, odbitki wystające ze stron i wstążka."""
    b, c = "sk_bordo", "zloto"
    g.pad(-.112, .112, 0, .007, -.086, .086, b, .003); g.rbox(-.100, .106, .007, .043, -.080, .080, "papier", .001); g.pad(-.112, .112, .042, .050, -.086, .086, b, .0035); g.pad(-.121, -.102, 0, .050, -.086, .086, b, .009)
    for i in range(6):
        y = .011 + i * .0055; g.rbox(-.098, .1068, y, y + .0016, -.0808, .0808, "tk_krem", .0003)
    for z in (-.058, -.020, .020, .058):                                 # garby na grzbiecie
        g.pad(-.1232, -.100, .003, .0515, z - .004, z + .004, "drewno_mahon", .003)
    sheet(g, (.006, .0514, 0), .158, .117, 3); q = (.006, .079, .0585); g.tube([(q[0] - q[1], .0512, -q[2]), (q[0] + q[1], .0512, -q[2]), (q[0] + q[1], .0512, q[2]), (q[0] - q[1], .0512, q[2]), (q[0] - q[1], .0512, -q[2])], .0016, c, 6, .001)
    for x in (-.098, .101):
        for z in (-.075, .075):
            g.pad(x - .012, x + .012, .0405, .0520, z - .012, z + .012, c, .003); g.ball(x, .0520, z, .0035, .002, .0035, c, 10, 6)
    sheet(g, (.112, .0260, -.030), .058, .069, 6, -1.35, two=True); sheet(g, (.108, .0370, .034), .058, .069, 7, -1.75, two=True); sheet(g, (.030, .0205, .090), .058, .069, 7, .12, two=True)
    g.loft([((-.030, .046, .084), (.006, 0, 0), (0, .0006, 0)), ((-.031, .030, .092), (.006, 0, 0), (0, .0006, .0004)), ((-.028, .008, .094), (.006, 0, 0), (0, .0004, .0006)), ((-.026, .0015, .112), (.007, 0, 0), (0, .0008, 0))], "bl_czerwona", 10)


@item
def lup_teeth(g):
    """Sztuczna szczęka w szklance. Uśmiecha się."""
    g.turn(0, 0, 0, [(0, .006), (.038, .006), (.043, .076), (0, .076)], "bl_blekitna_woda", 28); g.turn(0, 0, 0, [(0, 0), (.036, 0), (.040, .005), (.048, .108), (.046, .110), (.0435, .107), (.0375, .007), (0, .006)], "sloik", 30)
    for y, s, k in ((.026, 1, 0), (.056, -1, .25)):
        arc = [V(.027 * math.sin(a), y + k * .006, .027 * math.cos(a) - .004 + k * .02) for a in (-1.45 + 2.9 * i / 10 for i in range(11))]
        g.snake(arc, [.0055] + [.0075] * 9 + [.0055], "bl_roz", 10)
        for i in range(9):
            a = -1.25 + 2.5 * i / 8; o = V(.029 * math.sin(a), y + k * .006 + s * .009, .029 * math.cos(a) - .004 + k * .02); u, v = V(math.cos(a), 0, -math.sin(a)), V(math.sin(a), 0, math.cos(a)); w = .0040 if abs(i - 4) < 2 else .0034
            g.soft_hexa([[[o + u * x * w + V(0, h * .0068, 0) + v * z * .0030 for z in (-1, 1)] for h in (-1, 1)] for x in (-1, 1)], "@bl_biala", b=.0016)
    g.turn(0, -.0002, 0, [(0, 0), (.040, 0), (.062, .007), (.0635, .009), (.044, .004), (0, .003)], "ceramika", 34); g.turn(0, 0, 0, [(.0560, .0056), (.0590, .0068)], "bl_niebieska", 34); wrap(g, .0450, .080, .104, .42, 13, 6); g.turn(.050, .009, .024, [(0, 0), (.010, 0), (.011, .001), (.011, .004), (.010, .005), (0, .005)], "bl_biala", 18, (.3, 1, .1))
    for x, y, z in ((.020, .060, -.010), (-.018, .068, .012), (.008, .070, .022), (-.026, .046, -.014)):
        g.ball(x, y, z, .0028, .0028, .0028, "bl_biala", 8, 6)


@item
def lup_remote(g):
    """Pilot do wszystkiego, sklejony taśmą. Bez niego nie ma niedzieli."""
    g.pad(-.027, .027, 0, .021, -.095, .095, "bl_czarna", .009, .002); f = lambda x, z, r, c, h=.0205: g.turn(x, h, z, [(r, 0), (r * .92, .0028), (r * .6, .0036), (0, .0036)], c, 16)
    f(-.014, -.078, .0065, "bl_czerwona"); f(.014, -.078, .0050, "tk_szary"); g.turn(0, .0205, -.044, [(.019, 0), (.018, .003), (.011, .0035), (.010, .001)], "tk_szary", 26); f(0, -.044, .0078, "bl_biala")
    for i in range(12):
        x, z = -.0145 + (i % 3) * .0145, -.010 + (i // 3) * .0145; g.pad(x - .0060, x + .0060, .0195, .0242, z - .0058, z + .0058, "tk_krem", .0022)
    sheet(g, (0, .02435, .01175), .0435, .0580, 8)
    for i, c in enumerate(("bl_czerwona", "bl_mieta", "zolty", "bl_niebieska")):
        g.pad(-.0205 + i * .0110, -.0125 + i * .0110, .0205, .0238, .050, .0555, c, .001)
    g.pad(-.0285, .0285, -.001, .0225, .064, .086, "bl_biala", .008); g.pad(-.0287, .0287, -.0012, .0227, .072, .076, "tk_krem", .008); sheet(g, (0, .0231, .0800), .030, .0135, 13, .06); g.pad(-.0275, .0275, .0085, .0110, -.0965, .0955, "tk_szary", .002); g.ball(0, .012, -.094, .010, .006, .004, "bl_czerwona", 12, 7)


@item
def lup_keys(g):
    """Pęk kluczy do niczego: grube kółko, sześć kluczy, zawieszka i breloczek-kanapa."""
    g.curve([V(.026 * math.cos(t), .010 + .002 * math.sin(2 * t), .026 * math.sin(t)) for t in (math.tau * i / 18 for i in range(18))], .0028, "chrom", 9, 3, True)
    for i, (a, c, l, old) in enumerate(((-.75, "zloto", .066, 1), (-.10, "chrom", .050, 0), (.50, "stal", .078, 1), (1.10, "zloto", .048, 0), (1.70, "chrom", .056, 0), (2.35, "drewno_ciemne", .070, 1))):
        e = V(math.cos(a), 0, math.sin(a)); k = V(-e[2], 0, e[0]); y = .001 + (i % 3) * .0052; o = e * .040 + V(0, y, 0); h = .0048; hx = lambda x0, x1, z0, z1, b=.001: g.soft_hexa([[[o + e * x + k * z + V(0, v, 0) for z in (z0, z1)] for v in (.0002, h - .0002)] for x in (x0, x1)], "@" + c, b=b)
        if old:                                                          # stary klucz: serce z ucha, okrągły trzon, duże pióro
            for q in (-1, 0, 1):
                m = o + e * (-.004 + .010 * (q == 0) * -1) + k * q * .0098 + V(0, h / 2, 0); g.curve([m + e * .0080 * math.cos(t) + k * .0080 * math.sin(t) for t in (math.tau * j / 10 for j in range(10))], .0016, c, 7, 2, True)
            F.sweep(g, [o + e * .004 + V(0, h / 2, 0), o + e * (.010 + l) + V(0, h / 2, 0)], .0036, "@" + c, 12); g.ball(*(o + e * .012 + V(0, h / 2, 0)), .0050, .0050, .0050, c, 12, 8); g.ball(*(o + e * (.010 + l) + V(0, h / 2, 0)), .0042, .0042, .0042, c, 12, 8)
            hx(l - .010, l - .003, .002, .018); hx(l + .001, l + .007, .002, .015); hx(l - .004, l + .003, .012, .0165)
        else:                                                            # zwykły: gumowa nakładka i ząbki
            g.turn(*o, [(0, 0), (.0150, 0), (.0165, .0012), (.0165, h - .0012), (.0150, h), (0, h)], ("bl_niebieska", "bl_czerwona", "zolty")[i % 3], 26); g.turn(*(o - e * .008 + V(0, h, 0)), [(.0042, 0), (.0030, .0004), (0, .0002)], "chrom", 12)
            hx(.012, .012 + l, -.0045, .0035); [hx(.020 + j * .0072, .0248 + j * .0072, .003, .0085 - .0022 * (j % 2), .0006) for j in range(int(l / .0078))]; g.box
            F.sweep(g, [o + e * .018 + V(0, h, 0), o + e * (.008 + l) + V(0, h, 0)], .0009, "@tk_szary", 5)
    g.tube([(-.026, .010, .0), (-.036, .008, .004), (-.046, .006, .004)], .0020, "chrom", 7)                                      # kanapa na szczęście
    p = "pomarancz"; g.pad(-.100, -.044, .003, .014, -.012, .020, p, .005, .002); g.pad(-.101, -.043, .003, .034, -.021, -.009, p, .006, .002); g.pad(-.098, -.073, .012, .0195, -.010, .018, p, .004, .002); g.pad(-.071, -.046, .012, .0195, -.010, .018, p, .004, .002)
    for x in (-.107, -.047):
        g.pad(x, x + .011, .001, .024, -.018, .021, "drewno_mahon", .005)
    g.curve([V(-.012, .010, -.022), V(-.018, .008, -.032), V(-.022, .006, -.040)], .0014, "sznur", 6); g.pad(-.052, .008, .0020, .0050, -.082, -.040, "tk_krem", .0012); sheet(g, (-.022, .0054, -.061), .056, .039, 11)


@item
def lup_teddy(g):
    """Miś Pan Kluska: łata, guzik zamiast oka i kokardka."""
    b, c = "tk_musztarda", "tk_krem"
    g.ball(0, .062, 0, .046, .052, .040, b, 22, 14); g.ball(0, .062, .012, .032, .038, .032, c, 18, 11); g.ball(0, .138, .004, .044, .040, .038, b, 22, 14); g.ball(0, .127, .034, .020, .016, .016, c, 16, 10); g.ball(0, .134, .049, .0075, .0055, .005, "czarny", 12, 8)
    for s in (-1, 1):
        g.ball(s * .036, .172, 0, .016, .016, .009, b, 14, 9); g.ball(s * .036, .172, .006, .010, .010, .006, c, 12, 8)
        g.snake([V(s * .036, .092, .004), V(s * .056, .078, .014), V(s * .066, .056, .026), V(s * .064, .042, .036)], [.015, .0165, .0165, .015], b, 16); g.ball(s * .0635, .040, .046, .0095, .0100, .005, c, 12, 8)
        g.loft([((s * .022, .022, .006), (.016, 0, 0), (0, .016, 0)), ((s * .032, .020, .036), (.018, 0, 0), (0, .018, 0)), ((s * .036, .022, .062), (.019, 0, 0), (0, .021, 0)), ((s * .036, .022, .072), (.010, 0, 0), (0, .011, 0))], b, 16); g.turn(s * .036, .022, .0705, [(.011, 0), (.009, .002), (0, .0025)], c, 14, (0, 0, 1))
        g.loft([((0, .100, .036), (.003, 0, 0), (0, .004, 0)), ((s * .020, .104, .040), (.004, 0, 0), (0, .012, 0)), ((s * .026, .103, .038), (.002, 0, 0), (0, .010, 0))], "bl_czerwona", 12)
    g.ball(0, .100, .040, .007, .007, .006, "bl_czerwona", 10, 7); g.ball(-.016, .146, .037, .0060, .0072, .004, "czarny", 10, 7); g.turn(.016, .146, .036, [(.0085, 0), (.0085, .003), (.006, .0035), (0, .002)], "bl_niebieska", 14, (.2, .1, 1))
    f = g.front(.0405); g.curve([V(0, .088, .0395), V(0, .066, .0442), V(0, .044, .0420), V(0, .030, .0360)], .0009, "tk_braz", 5); [g.tube([(-.0035, y, z), (.0035, y, z)], .0008, "tk_braz", 5) for y, z in ((.082, .0415), (.074, .0435), (.058, .0445), (.042, .0420), (.034, .0385))]; sheet(g, (-.052, .105, -.014), .036, .025, 14, -.45, (-.35, 0, 1), (0, 1, 0), True); F.rb(f, .008, .026, .046, .064, .002, .0040, "@krata_czerwona", .0004); g.curve([V(-.009, .120, .0495), V(0, .116, .051), V(.009, .120, .0495)], .0011, "czarny", 5)


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        g = M(n)
        ALL[n](g)
        for key in ("b", "d"):
            assert not g.tri[key], f"{n}: ścianki bez materiału"
        g.scale_uv()
        if n in LOW:
            g.lower(LOW[n])
        g.write(f"{OUT}/{n}.glb")


if __name__ == "__main__":
    main()
