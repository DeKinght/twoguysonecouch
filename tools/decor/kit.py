"""Wspólne klocki dekoracji: zieleń (pnie, konary, gałązki z atlasu) i proste kształty.

UKŁAD: 1 j. = 1 m, ziemia y = 0, PRZÓD dekoracji = +Z (w stronę, w którą gra ją obraca),
środek podstawy w (0, 0). Wszystko trafia do jednej siatki; materiał i sloty jak w tools/buildings.
"""
import math
import os
import sys

import numpy as np

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "buildings"))   # na końcu: port.py jest w obu katalogach
from geo import Geo, V  # noqa: E402


def _ico(sub):
    t = (1 + 5 ** .5) / 2
    v = [V(*p) / math.hypot(1, t) for p in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t),
                                            (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
         (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        mid, g = {}, []

        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                q = v[a] + v[b]
                v.append(q / np.linalg.norm(q))
                mid[k] = len(v) - 1
            return mid[k]
        for a, b, c in f:
            x, y, z = m(a, b), m(b, c), m(c, a)
            g += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        f = g
    return v, f


ICO = [_ico(i) for i in range(3)]
TILES = ["lisc_a", "lisc_b", "klon", "brzoza", "wierzba", "swierk", "sosna", "drobny",   # pola atlasu leaves.py
         "kwiat", "gesty", "kwiat_gesty", "iglasty_gesty", "zurawka", "pomidor", "cyprys", "lisc_c"]


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


class Decor(Geo):
    whole = False          # True = rzecz do podniesienia: walce mają też spód (ustawia build.py)

    def __init__(self, name):
        super().__init__(name)
        self.leafy = False # ma liście z atlasu -> materiał z wycinaniem
        self.crisp = False # True = bez faz (rzeczy powielane tysiącami)
        self.hit = None    # pudełko kolizji [x0, x1, y0, y1, z0, z1]; None = cała siatka

    # --- miękkie krawędzie: wszystkie skrzynki, belki i walce dekoracji mają fazę z gładkim cieniowaniem ---
    def hexa(self, c, slot, l="b", skip=(), rnd=0.0, bevel=None):
        E = [np.linalg.norm(c[1][0][0] - c[0][0][0]), np.linalg.norm(c[0][1][0] - c[0][0][0]), np.linalg.norm(c[0][0][1] - c[0][0][0]),
             np.linalg.norm(c[1][1][1] - c[0][1][1]), np.linalg.norm(c[1][1][1] - c[1][0][1]), np.linalg.norm(c[1][1][1] - c[1][1][0])]
        b = min(.028, min(E) * .24) if bevel is None else bevel
        if b < .0045 or self.crisp:
            return super().hexa(c, slot, l, skip, rnd)
        self.soft_hexa(c, slot, l, skip, rnd, b)

    def cyl(self, x, z, y0, y1, r, slot, n=12, l="b", r1=None, cap=True, axis="y"):
        if self.whole and cap and r > 1e-4 and y1 > y0:
            m = max(n, 26 if r > .45 else 20 if r > .2 else 14 if r > .07 else 10 if r > .03 else 7) if n > 5 else n
            P = {"y": lambda c, s: V(x + c, y0, z + s), "x": lambda c, s: V(y0, x + c, z + s), "z": lambda c, s: V(x + c, z + s, y0)}[axis]
            down = {"y": V(0, 1, 0), "x": V(1, 0, 0), "z": V(0, 0, 1)}[axis] * (-1 if y1 >= y0 else 1)
            self.poly([P(math.cos(math.tau * i / m) * r, math.sin(math.tau * i / m) * r) for i in range(m)], slot, down, l)
        R = max(r, r if r1 is None else r1)
        n = max(n, 26 if R > .45 else 20 if R > .2 else 14 if R > .07 else 10 if R > .03 else 7) if n > 5 else n
        b = min(.022, R * .22, abs(y1 - y0) * .3)
        if cap and r1 is None and b > .004:
            e = b if y1 > y0 else -b
            super().cyl(x, z, y0, y1 - e, r, slot, n, l, None, False, axis)
            up = {"y": V(0, 1, 0), "x": V(1, 0, 0), "z": V(0, 0, 1)}[axis] * (1 if y1 > y0 else -1)

            def Q(a, rr, h):
                c, s = math.cos(a) * rr, math.sin(a) * rr
                return {"y": V(x + c, h, z + s), "x": V(h, x + c, z + s), "z": V(x + c, z + s, h)}[axis]
            for i in range(n):       # zaokrąglony brzeg wieczka
                p, q = math.tau * i / n, math.tau * (i + 1) / n
                na, nb = Q(p, 1, 0) - Q(p, 0, 0), Q(q, 1, 0) - Q(q, 0, 0)
                self.poly([Q(p, r, y1 - e), Q(q, r, y1 - e), Q(q, r - b, y1), Q(p, r - b, y1)], slot, na + nb + up, l, normals=[na, nb, up, up])
            self.poly([Q(math.tau * i / n, r - b, y1) for i in range(n)], slot, up, l)
        else:
            super().cyl(x, z, y0, y1, r, slot, n, l, r1, cap, axis)

    # --- domykanie dziur ---
    def patch(self, below=True, least=2, most=9000):
        """Ścianki, których tył widać z zewnątrz (gra tyłów nie rysuje, więc świeci tam dziura), dostają drugą stronę.
        Z tyłu każdej ścianki patrzymy w 48 stron: jeśli wzrok ucieka co najmniej `least` razy, ktoś ją stamtąd zobaczy.
        below = liczą się też widoki od spodu (rzecz do podniesienia); bez tego tylko to, co wisi wyżej niż oczy gracza
        (klosz latarni), a ziemia pod rzeczą zasłania. Zwraca liczbę dodanych trójkątów."""
        rows = self.tri["b"]
        if not rows or len(rows) // 3 > most:
            return 0
        tri = np.array([r[:3] for r in rows], float).reshape(-1, 3, 3)
        cross = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        area = np.linalg.norm(cross, axis=1)
        n = cross / np.maximum(area, 1e-12)[:, None]
        big = area > 6e-5
        # punkty na ściance: środek, przy rogach i przy krawędziach (duża ścianka bywa zasłonięta tylko w środku)
        spots = [(1 / 3, 1 / 3), (.06, .06), (.88, .06), (.06, .88), (.47, .06), (.06, .47), (.47, .47)]
        own = np.concatenate([np.nonzero(big & (area > (0 if j == 0 else 1.5e-3)))[0] for j in range(len(spots))])
        at = np.concatenate([np.full(int((big & (area > (0 if j == 0 else 1.5e-3))).sum()), j) for j in range(len(spots))])
        sp = np.array(spots)[at]
        mid = tri[own, 0] * (1 - sp.sum(1))[:, None] + tri[own, 1] * sp[:, :1] + tri[own, 2] * sp[:, 1:] + n[own] * 1e-4
        gone = np.zeros(len(tri), int)
        high = below | (mid[:, 1] > 1.2)
        low = tri.reshape(-1, 3)
        low = low[low[:, 1] < .1]
        if not below and len(low):
            (x0, _, z0), (x1, _, z1), h = low.min(0), low.max(0), low[:, 1].min() - .001
            a, b, c, d = V(x0, h, z0), V(x1, h, z0), V(x1, h, z1), V(x0, h, z1)
            tri = np.concatenate([tri, np.array([[a, b, c], [a, c, d]])])
        k = np.arange(48) + .5
        y, a = 1 - 2 * k / 48, k * math.pi * (3 - 5 ** .5) + .37
        for d in np.stack([np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)], 1):
            ask = np.nonzero((n[own] @ d < -.12) & (gone[own] < least) & (high if d[1] < -.12 else True))[0]
            if not len(ask):
                continue
            u = unit(np.cross(d, V(0, 1, 0) if abs(d[1]) < .9 else V(1, 0, 0)))
            w = np.cross(d, u)
            q, z = np.stack([tri @ u, tri @ w], -1), tri @ d
            pu, pw, pz = mid[ask] @ u, mid[ask] @ w, mid[ask] @ d
            e = q[:, [1, 2, 0]] - q
            den = e[:, 0, 0] * (q[:, 2, 1] - q[:, 0, 1]) - e[:, 0, 1] * (q[:, 2, 0] - q[:, 0, 0])
            ok = np.nonzero(np.abs(den) > 1e-12)[0]
            lo, hi, far = q[ok].min(1), q[ok].max(1), z[ok].max(1)
            for i0 in range(0, len(ask), 400):
                part = slice(i0, i0 + 400)
                U, W, Z = pu[part, None], pw[part, None], pz[part, None]
                r, c = np.nonzero((U >= lo[:, 0]) & (U <= hi[:, 0]) & (W >= lo[:, 1]) & (W <= hi[:, 1]) & (far > Z - 1e-3))
                t = ok[c]
                keep = t != own[ask[part][r]]
                r, t = r[keep], t[keep]
                s1 = ((pu[part][r] - q[t, 0, 0]) * (q[t, 2, 1] - q[t, 0, 1]) - (pw[part][r] - q[t, 0, 1]) * (q[t, 2, 0] - q[t, 0, 0])) / den[t]
                s2 = (e[t, 0, 0] * (pw[part][r] - q[t, 0, 1]) - e[t, 0, 1] * (pu[part][r] - q[t, 0, 0])) / den[t]
                h = z[t, 0] + s1 * (z[t, 1] - z[t, 0]) + s2 * (z[t, 2] - z[t, 0])
                hit = (s1 >= -1e-6) & (s2 >= -1e-6) & (s1 + s2 <= 1 + 1e-6) & (h > pz[part][r] - 2e-6)
                free = np.ones(len(pu[part]), bool)
                free[r[hit]] = False
                np.add.at(gone, own[ask[part][free]], 1)
        add = np.nonzero(gone >= least)[0]
        for i in add:
            for v in (rows[3 * i], rows[3 * i + 2], rows[3 * i + 1]):
                v = list(v)
                v[3:6] = [-x for x in v[3:6]]
                self.tri["b"].append(type(rows[0])(v))
        return len(add)

    # --- kształty ---
    def bx(self, x, y, z, w, h, d, slot, rnd=0.0):
        """Pudełko: środek podstawy (x, y, z)."""
        self.box(x - w / 2, x + w / 2, y, y + h, z - d / 2, z + d / 2, slot, rnd=rnd)

    def bar(self, a, b, t, slot):
        self.beam(a, b, t, slot, "b")

    def rod(self, a, b, r, slot, n=6, r1=None):
        """Walec między dwoma punktami."""
        if slot not in ("bark", "birch"):
            n = max(n, 16 if r > .2 else 12 if r > .07 else 9 if r > .03 else 7 if r > .014 else 5) if n > 4 else n
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = unit(b - a)
        s = unit(np.cross(d, V(0, 1, 0) if abs(d[1]) < .95 else V(1, 0, 0)))
        t = np.cross(s, d)
        r1 = r if r1 is None else r1
        N = [s * math.cos(q) + t * math.sin(q) for q in np.arange(n) * math.tau / n]
        for i in range(n):
            j = (i + 1) % n
            self.poly([a + N[i] * r, a + N[j] * r, b + N[j] * r1, b + N[i] * r1], slot, N[i] + N[j], normals=[N[i], N[j], N[j], N[i]])
        for p, rr, h in ((a, r, -d), (b, r1, d)):
            if rr > .012:
                self.poly([p + q * rr for q in N], slot, h)

    def path(self, pts, r, slot, n=6):
        for a, b in zip(pts, pts[1:]):
            self.rod(a, b, r, slot, n)
        for p in pts[1:-1]:      # kolanko
            if r > .012:
                self.ball(p, r * 1.0, slot, 0 if r < .04 else 1)

    def ring(self, c, r, t, slot, n=14, axis="y", a0=0.0, a1=math.tau, m=5):
        """Obręcz (opona, koło, uchwyt)."""
        n, m = max(n, int((10 + 26 * min(r, .7)) * (a1 - a0) / math.tau)), max(m, 5 if t < .02 else 7 if t < .06 else 9)
        c = np.asarray(c, float)
        X, Y = {"y": (V(1, 0, 0), V(0, 0, 1)), "x": (V(0, 0, 1), V(0, 1, 0)), "z": (V(1, 0, 0), V(0, 1, 0))}[axis]
        U = np.cross(X, Y)
        P = lambda i, k: (lambda q, w: (c + (X * math.cos(q) + Y * math.sin(q)) * (r + t * math.cos(w)) + U * t * math.sin(w),
                                        (X * math.cos(q) + Y * math.sin(q)) * math.cos(w) + U * math.sin(w)))(a0 + (a1 - a0) * i / n, math.tau * k / m)
        for i in range(n):
            for k in range(m):
                q = [P(i, k), P(i + 1, k), P(i + 1, k + 1), P(i, k + 1)]
                self.poly([x[0] for x in q], slot, sum(x[1] for x in q), normals=[x[1] for x in q])

    def wheel(self, x, z, r=.12, w=.05, hub="metal_light"):
        self.ring((x, r, z), r - w * .45, w * .45, "rubber", 18, "x", m=8)
        self.rod((x - w / 2 - .006, r, z), (x + w / 2 + .006, r, z), r * .62, hub, 14)
        self.rod((x - w / 2 - .02, r, z), (x + w / 2 + .02, r, z), r * .2, "metal_dark", 8)

    def ball(self, c, r, slot, sub=1, rnd=0.0):
        """Gładka elipsoida; r - liczba albo (rx, ry, rz)."""
        big = float(np.max(r))
        sub = max(sub, 0 if big < .025 else 1 if big < .13 else 2)
        c, r = np.asarray(c, float), np.broadcast_to(np.asarray(r, float), 3)
        v, f = ICO[sub]
        for t in f:
            self.poly([c + v[i] * r for i in t], slot, sum(v[i] for i in t), rnd=rnd, normals=[unit(v[i] / r) for i in t])

    def dome(self, x, y, z, r, h, slot, n=12, rows=3):
        n, rows = max(n, 20 if r > .2 else 14), max(rows, 5 if r > .15 else 4)
        for k in range(rows):
            a, b = math.pi / 2 * k / rows, math.pi / 2 * (k + 1) / rows
            self.cyl(x, z, y + h * math.sin(a), y + h * math.sin(b), r * math.cos(a), slot, n, r1=max(r * math.cos(b), 1e-5), cap=False)

    def quad(self, c, w, h, slot, rnd=0.0, n=(0, 0, 1)):
        """Pionowa tabliczka w (środek) zwrócona w stronę n, z UV2 0..1."""
        c, n = np.asarray(c, float), unit(np.asarray(n, float))
        u = unit(np.cross(V(0, 1, 0), n))
        up = np.cross(n, u)
        q = [c + u * (a * w / 2) + up * (b * h / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.poly(q, slot, n, rnd=rnd, uv2=[(0, 0), (1, 0), (1, 1), (0, 1)])

    # --- zieleń ---
    def card(self, c, up, face, size, tile, light, slot="leaf", nn=None, wide=1.0, hang=0.0):
        """Gałązka z atlasu leaves.py: c = środek, up = kierunek czubka, face = przód; nn = normalne od środka korony."""
        self.leafy = True
        c, up = np.asarray(c, float), unit(np.asarray(up, float))
        side = np.cross(up, face)
        side = unit(side) if np.linalg.norm(side) > 1e-4 else unit(np.cross(up, V(.3, .2, 1)))
        if self.rng.random() < .5:
            side = -side
        i, h, w = TILES.index(tile), size / 2, size / 2 * wide
        x, y, e = i % 4 / 4, i // 4 / 4, .004
        nn = unit(np.asarray(face, float)) if nn is None else nn
        P = [c - side * w - up * h, c + side * w - up * h, c + side * w + up * h, c - side * w + up * h]
        T = [(x + e, y + .25 - e), (x + .25 - e, y + .25 - e), (x + .25 - e, y + e), (x + e, y + e)]
        self.poly(P, slot, rnd=min(.99, max(.02, light)), uv2=T, normals=[nn] * 4)

    def crown(self, blobs, slot="leaf", sub=1, rough=.16, lo=None, hi=None, dark=.42, tile=None, size=None, dens=1.0, core=.80):
        """Gęsty krzak z brył [(x, y, z, rx, ry, rz)]: ciemny środek i gałązki na powierzchni; inne sloty - gładka bryła."""
        B = [(V(*b[:3]), V(*(b[3:] if len(b) > 4 else [b[3]] * 3))) for b in blobs]
        lo = min(c[1] - r[1] for c, r in B) if lo is None else lo
        hi = max(c[1] + r[1] for c, r in B) if hi is None else hi
        mid = sum(c for c, r in B) / len(B)
        green = slot in ("leaf", "needle", "blossom")
        tile = tile or {"leaf": "drobny", "needle": "sosna", "blossom": "kwiat"}.get(slot)
        inner = {"needle": "iglasty_gesty", "blossom": "kwiat_gesty"}.get(slot, "gesty")
        v, f = ICO[sub]
        light = lambda p: min(1.0, max(0.0, dark + (1 - dark) * max(0.0, (p[1] - lo) / (hi - lo)) ** .8))
        for c, r in B:
            k = core if green else 1.0
            P = [c + r * k * d * (1 + rough * .62 * (self.rng.random() * 2 - 1)) for d in v]
            N = [unit(unit(d / r) * .75 + unit(p - mid) * .45 + V(0, .12, 0)) for d, p in zip(v, P)]
            i = TILES.index(inner)
            for t in f:
                if any(all(np.sum(((P[q] - o) / (w * k * .9)) ** 2) < 1 for q in t) for o, w in B if o is not c):
                    continue   # trójkąt schowany w sąsiedniej bryle
                uv = None
                if green:
                    a, s = self.rng.random() * 6, .05
                    m = (i % 4 / 4 + self.rng.uniform(.06, .19), i // 4 / 4 + self.rng.uniform(.06, .19))
                    uv = [(m[0] + math.cos(a + q * 2.094) * s, m[1] + math.sin(a + q * 2.094) * s) for q in range(3)]
                self.poly([P[q] for q in t], slot, sum(v[q] for q in t), rnd=light(sum(P[q] for q in t) / 3) * .6, normals=[N[q] for q in t], uv2=uv)
            if not green:
                continue
            self.leafy = True
            big = float(max(r))
            z = size or min(.8, .16 + .62 * big)
            area = 4 * math.pi * float(np.mean([r[0] * r[1], r[1] * r[2], r[0] * r[2]]))
            n = max(9, int(area / z ** 2 * 3.0 * dens))
            for q in range(n):
                y = 1 - 2 * (q + .5) / n
                a = q * 2.39996 + self.rng.uniform(-.4, .4)
                d = V(math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y))
                p = c + r * d * self.rng.uniform(.80, .98)
                if any(np.sum(((p - o) / (w * .9)) ** 2) < 1 for o, w in B if o is not c):
                    continue
                if p[1] < .02 + z * .1:
                    continue
                j = V(*[self.rng.gauss(0, 1) for _ in range(3)])
                nn = unit(unit(d / r) * .7 + unit(p - mid) * .4 + V(0, .3, 0))
                self.card(p, d * .55 + unit(j) * .75 + V(0, .3, 0), unit(d + unit(j[::-1]) * .5), z * self.rng.uniform(.8, 1.2), tile,
                          light(p) * self.rng.uniform(.85, 1.1), slot, nn)

    def limb(self, a, b, r0, r1, slot, n=5, bend=.12, parts=3):
        """Wygięty konar; zwraca punkty osi."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = np.linalg.norm(b - a)
        k = V(self.rng.uniform(-1, 1), self.rng.uniform(-.2, 1.2), self.rng.uniform(-1, 1)) * bend * L
        pts = [a + (b - a) * t + k * math.sin(math.pi * t) for t in np.linspace(0, 1, parts + 1)]
        for i in range(parts):
            self.rod(pts[i], pts[i + 1], r0 + (r1 - r0) * i / parts, slot, n, r0 + (r1 - r0) * (i + 1) / parts)
        return pts

    def tree(self, h, y0, shape, tile, bark="bark", r=.2, slot="leaf", limbs=9, size=1.0, cards=11, puff=.62, rise=.55, lean=(0, 0),
             sag=0.0, top=1.0, roots=5, fork=2, dark=.34):
        """Drzewo liściaste: zbieżysty pień, konary pod złotym kątem i kępy gałązek na ich końcach.
        shape(t) = promień korony na wysokości t (0 = dół korony y0, 1 = czubek h)."""
        R = self.rng
        n = 8
        axis = lambda t: V(lean[0] * t * t + .05 * math.sin(t * 7), h * top * .9 * t, lean[1] * t * t + .05 * math.cos(t * 5) - .05)
        rad = lambda t: r * (1 - t) ** .8 + .02
        ts = [0, .06, .18, .34, .5, .68, .85, 1.0]
        self.rod(V(0, -.15, 0), axis(.06), r * 1.45, bark, n, rad(.06) * 1.05)
        for a, b in zip(ts[1:], ts[2:]):
            self.rod(axis(a), axis(b), rad(a), bark, n if a < .4 else 6, rad(b))
        for i in range(roots):      # nabiegi korzeniowe
            a = math.tau * (i + R.uniform(-.2, .2)) / roots
            d = V(math.cos(a), 0, math.sin(a))
            self.rod(d * r * .5 + V(0, h * .05, 0), d * r * R.uniform(1.9, 2.5) + V(0, -.05, 0), r * .42, bark, 5, r * .2)
        mid = V(lean[0] * .5, y0 + (h - y0) * .45, lean[1] * .5)
        wmax = max(shape(t) for t in np.linspace(0, 1, 12))
        puffs = []
        for i in range(limbs):
            t = (i + .5) / limbs
            a = i * 2.39996 + R.uniform(-.25, .25)
            d = V(math.cos(a), 0, math.sin(a))
            y = y0 + (h - y0) * (t * .86 + .07)
            w = max(.1, shape((y - y0) / (h - y0)) - puff * .55) * R.uniform(.85, 1.08)
            ax = min(.96, max(.16, (y - w * rise) / (h * top * .9)))
            base = axis(ax)
            tip = V(axis(ax)[0], y, axis(ax)[2]) + d * w
            pts = self.limb(base, tip, max(.022, rad(ax) * .62), .018, bark, 5, .10)
            puffs.append((tip, puff * R.uniform(.9, 1.15)))
            if w > puff * 1.25:
                puffs.append((pts[2] + V(0, .12, 0), puff * R.uniform(.75, .95)))
                for s in (-1, 1)[:fork]:
                    q = pts[2] + (V(-d[2], 0, d[0]) * s * R.uniform(.55, .8) + d * .35 + V(0, R.uniform(-.1, .35), 0)) * w * .62
                    self.limb(pts[1 if s > 0 else 2], q, .03, .012, bark, 4, .1, 2)
                    puffs.append((q, puff * R.uniform(.75, 1.0)))
        puffs.append((axis(1.0) + V(0, h * (1 - top * .9) - puff * .55, 0), puff * .95))
        for c, b in puffs:
            for q in range(cards):
                y = 1 - 2 * (q + .5) / cards
                a = q * 2.39996 + R.random()
                d = V(math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y))
                p = c + d * b * R.uniform(.35, .85) * V(1, .8, 1)
                j = unit(V(R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1)))
                out = (p - mid) / V(wmax, (h - y0) * .55, wmax)
                deep = min(1.0, float(np.linalg.norm(out)))
                L = dark + (1 - dark) * (deep ** 1.5 * .5 + .5 * min(1, max(0, (p[1] - y0) / (h - y0)))) * (.82 + .18 * d[1])
                nn = unit(unit(out) * .75 + d * .5 + V(0, .25, 0))
                self.card(p, d * .7 + unit(out) * .35 + j * .6 + V(0, .2 - sag, 0), d * .7 + j[::-1] * .7, size * R.uniform(.8, 1.2), tile, L * R.uniform(.88, 1.1), slot, nn)
        return puffs

    def fir(self, y0, y1, r, rows=11, n=9, slot="needle", size=.62):
        """Świerk: okółki płaskich, zwieszonych gałęzi, coraz krótsze ku czubkowi."""
        R = self.rng
        rows = max(rows, round((y1 - y0) * 2.2))
        for k in range(rows):
            t = k / rows
            y, w = y0 + (y1 - y0 - .3) * (1 - (1 - t) ** 1.25), r * (1 - t) ** .95 + .24
            m = max(5, round(n * (1 - t * .45)))
            off = R.random() * 6
            for i in range(m):
                a = off + math.tau * (i + R.uniform(-.2, .2)) / m
                d = V(math.cos(a), 0, math.sin(a))
                L = w * R.uniform(.85, 1.12) + .06
                droop = -.42 + .95 * t * t + R.uniform(-.06, .06)
                u = unit(d + V(0, droop, 0))
                self.card(V(0, y, 0) + u * L * .52, u, unit(V(0, 1, 0) + d * .25 + V(-d[2], 0, d[0]) * R.uniform(-.35, .35)), L * 1.05, "swierk",
                          (.62 + .38 * t) * R.uniform(.85, 1.1), slot, unit(d * .8 + V(0, .75, 0)), min(1.7, size / max(L, .2) + .8))
                if t > .3:    # stromy odrost przy pniu wypełnia rzadszą górę
                    u = unit(d * (1.05 - .55 * t) + V(0, 1, 0))
                    self.card(V(0, y, 0) + u * .32, u, unit(d + V(0, .4, 0)), .8 - .2 * t, "swierk", .5 + .3 * t, slot, unit(d + V(0, .5, 0)), 1.1)
                if L > .45:    # druga warstwa w głębi: ciemna, zasłania pień
                    q = V(0, y + .12, 0) + unit(V(math.cos(a + .35), droop - .25, math.sin(a + .35))) * L * .36
                    self.card(q, unit(d + V(0, droop - .3, 0)), unit(V(0, 1, 0) + d * .8), L * .8, "swierk", .34 + .2 * t, slot, unit(d + V(0, .4, 0)), 1.2)
        for a in (0, math.pi / 3, math.pi * 2 / 3):
            self.card(V(0, y1 - .22, 0), V(0, 1, 0), V(math.cos(a), 0, math.sin(a)), .62, "swierk", 1.0, slot, V(0, 1, 0), .7)

    def trunk(self, h, r, r1=None, slot="bark", lean=(0, 0), n=8, limbs=()):
        a, r1 = V(0, -.15, 0), r * .6 if r1 is None else r1
        b, c = V(lean[0] * .4, h * .5, lean[1] * .4), V(lean[0], h, lean[1])
        self.rod(a, V(0, .28, 0), r * 1.5, slot, n, r)
        self.rod(V(0, .28, 0), b, r, slot, n, (r + r1) / 2)
        self.rod(b, c, (r + r1) / 2, slot, n, r1)
        for q in limbs:
            self.limb(V(lean[0] * q[0], h * q[0], lean[1] * q[0]), V(*q[1:4]), r * .5, r * .2, slot, 5)

    def tuft(self, x, z, h, n=7, spread=.12, slot="grass", w=.03):
        """Kępka trawy / liści: wąskie, wygięte źdźbła (dwustronne)."""
        for i in range(n):
            a, s = self.rng.random() * math.tau, self.rng.uniform(.4, 1.2)
            d, k = V(math.cos(a), 0, math.sin(a)), h * self.rng.uniform(.65, 1.0)
            b = V(x, 0, z) + d * spread * .35 * s
            m, t = b + d * spread * .5 * s + V(0, k * .6, 0), b + d * spread * 1.7 * s + V(0, k, 0)
            o = V(-d[2], 0, d[0]) * w
            up = [unit(V(d[0] * .4, 1, d[2] * .4))]
            for sg in (1, -1):
                r = self.rng.random()
                self.poly([b - o, b + o, m + o * .8, m - o * .8], slot, d * sg, rnd=r, normals=up * 4, uv2=[(.3, 0), (.3, 0), (.75, 0), (.75, 0)])
                self.poly([m - o * .8, m + o * .8, t], slot, d * sg, rnd=r, normals=up * 3, uv2=[(.75, 0), (.75, 0), (1, 0)])

    def bloom(self, p, n, r, rnd=0.0, petals=5):
        """Kwiat o osi n: płatki lekko uniesione, żółty środek."""
        p, n = np.asarray(p, float), unit(np.asarray(n, float))
        s = unit(np.cross(n, V(.3, .1, 1)))
        t = np.cross(s, n)
        a0 = self.rng.random() * 6
        D = lambda a: s * math.cos(a) + t * math.sin(a)
        for i in range(petals):
            a, w = a0 + math.tau * i / petals, math.tau / petals * .5
            q = [p, p + D(a - w) * r * .75 + n * r * .25, p + D(a) * r * 1.1 + n * r * .3, p + D(a + w) * r * .75 + n * r * .25]
            for h in (1, -1):
                self.poly(q, "flower", n * h, rnd=rnd)
        q = [p + n * r * .16 + D(math.tau * i / 5) * r * .3 for i in range(5)]
        for i in range(5):
            self.poly([q[i], q[(i + 1) % 5], p + n * r * .42], "yellow", n + D(math.tau * (i + .5) / 5))

    def flowers(self, x, y, z, r, n, h=.25, size=.07):
        """Kwiaty na łodygach w kole r."""
        for i in range(n):
            a, q = self.rng.random() * math.tau, r * self.rng.random() ** .5
            p = V(x + math.cos(a) * q, y, z + math.sin(a) * q)
            t = p + V(0, h * self.rng.uniform(.7, 1.2), 0)
            rnd = self.rng.random()
            self.bar(p, t, .012, "grass")
            self.bloom(t, V(math.cos(a) * .35, 1, math.sin(a) * .35), size * 1.25, rnd)
            for k in (1, -1):    # listki przy łodydze
                d = V(math.cos(a + k), 0, math.sin(a + k)) * size
                q = [p + V(0, h * .15, 0), p + d + V(0, h * .42, 0), p + V(0, h * .32, 0)]
                for w in (1, -1):
                    self.poly(q, "grass", V(0, w, 0), normals=[V(0, 1, 0)] * 3, uv2=[(.5, 0), (1, 0), (.7, 0)])

    def rock(self, x, y, z, rx, ry, rz, rough=.13, sub=2):
        """Głaz."""
        v, f = ICO[sub]
        P = [V(x, y, z) + V(rx, ry, rz) * d * (1 + rough * (self.rng.random() * 2 - 1)) for d in v]
        N = [unit(d / V(rx, ry, rz)) for d in v]
        for t in f:      # krawędzie lekko zaokrąglone: normalne między ścianką a bryłą
            fn = unit(np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]))
            fn = fn if np.dot(fn, sum(N[i] for i in t)) > 0 else -fn
            self.poly([P[i] for i in t], "rock", sum(v[i] for i in t), rnd=self.rng.random(), normals=[unit(fn * .22 + N[i] * .8) for i in t])

    # --- zapis ---
    def finish(self):
        self.tri["b"] += self.tri["d"]
        self.tri["d"] = []
        super().finish()
        p = np.array([v[:3] for v in self.tri["b"]])
        self.aabb = [p[:, 0].min(), p[:, 0].max(), max(0.0, p[:, 1].min()), p[:, 1].max(), p[:, 2].min(), p[:, 2].max()]
        self.hit = self.hit or self.aabb
