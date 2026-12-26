"""Klocki wystroju wnętrz: obrazy, półki, zasłony, neony, girlandy, dywany... i szukanie na nie wolnego miejsca.

Walk.write() woła dressing.apply(g), a ten układa wystrój każdego domu z tych klocków. Ściana (Wall) zna wszystko, co już przy niej
stoi: okna, drzwi, skrzynie z kolizją, siatkę mebli stałych i rzeczy klienta (ItemSlot, wymiary z item_sizes.json), więc put()
przesuwa element na najbliższe wolne miejsce, a gdy go nie ma - pomija i pisze o tym.
Elementy są płaskie albo wiszą: nie mają kolizji i nie wolno ich stawiać na drodze. Klocek = funkcja (g, f, w, h, ...):
f = ściana z u = 0 w środku elementu i v = 0 na jego dole.
"""
import json
import math
import os
import random

import numpy as np

import fittings as F
from geo import V

SIZES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "item_sizes.json")))
CELL = .04
FLAT = .0135      # tyle od ściany to jeszcze ściana (tapeta, listwa), nie mebel
FLOATERS = {"naklejki", "klatka2", "fabryka2", "zlom2", "rozwod2", "babcia2", "tesciowa2", "silownia", "klub", "klub2", "silownia2", "willa", "pogrzeb2", "galeria", "galeria2", "startup", "startup2", "port", "port2", "fabryka", "pogrzeb", "zoolog", "zoolog2", "dwor", "dwor2", "mikro", "mikro2", "klatka", "blok", "chlodnia", "zlom", "slad_po_obrazie"}      # płaskie obrazki, które już wiszą


class _Dry:
    """Udaje generator: potrzebna tylko szerokość drobiazgu."""
    bevel_min, bevel_max = .006, .45

    def __getattr__(self, k):
        return lambda *a, **q: None


class Wall:
    def __init__(self, d, room, ax, c, side, a0, a1, y0, y1):
        c += side * d.ribs.get(room, 0)
        self.d, self.g, self.room, self.ax, self.c, self.side, self.a0, self.a1, self.y0, self.y1 = d, d.g, room, ax, c, side, a0, a1, y0, y1
        self.key, self.last = (room, ax, round(c, 3), side), (0, 0)
        self.nu, self.nv = int((a1 - a0) / CELL), int((y1 - y0) / CELL)
        self.occ = np.full((self.nu + 1, self.nv + 1), 9.0)      # najmniejsza odległość czegoś od ściany
        ia, id_ = (2, 0) if ax == "x" else (0, 2)
        P = d.tris
        if len(P):
            dep = (P[:, :, id_] - c) * side; lo, hi = dep.min(1), dep.max(1)
            a, y = P[:, :, ia], P[:, :, 1]
            ok = (hi > np.where(d.paper, .002, FLAT)) & (lo < .6) & (hi > -.02) & (a.max(1) > a0) & (a.min(1) < a1) & (y.max(1) > y0 + .03) & (y.min(1) < y1 - .02)
            ok &= ~((lo < .004) & (hi > 1.2))                    # ściany poprzeczne, podłoga
            for q0, q1, v0, v1, dd in zip(a.min(1)[ok], a.max(1)[ok], y.min(1)[ok], y.max(1)[ok], lo[ok]):
                self.fill(q0, q1, v0, v1, max(dd, 0))
        for o in self.g.holes_on(ax, c, a0, a1, y0, y1):
            self.fill(o.a0 - .10, o.a1 + .10, o.y0 - (.10 if o.kind == "win" else 0), o.y1 + .10, 0)
            if o.kind != "win":                                  # skrzydło odchylone na ścianę
                w = o.a1 - o.a0; self.fill(o.a0 - w, o.a1 + w, o.y0, o.y1, .10)
        for b in d.blocks:
            p0, p1 = (b[4], b[5]) if ax == "x" else (b[0], b[1]); q0, q1 = sorted(((b[0] - c) * side, (b[1] - c) * side)) if ax == "x" else sorted(((b[4] - c) * side, (b[5] - c) * side))
            if q0 < .55 and q1 > .02:
                self.fill(p0, p1, b[2], b[3], max(q0, 0))
        for key, q, (w, h) in d.reserved:
            if q is not None and key == self.key:
                self.fill(q[0] - w / 2, q[0] + w / 2, q[1], q[1] + h, 0)

    def fill(self, p0, p1, v0, v1, dep):
        i0, i1 = max(0, int((p0 - self.a0) / CELL)), min(self.nu, int(math.ceil((p1 - self.a0) / CELL)))
        j0, j1 = max(0, int((v0 - self.y0) / CELL)), min(self.nv, int(math.ceil((v1 - self.y0) / CELL)))
        if i1 >= i0 and j1 >= j0:
            s = self.occ[i0:i1 + 1, j0:j1 + 1]; np.minimum(s, dep, out=s)

    def free(self, a, y, w, h, dep, gap=.05):
        p0, p1, v0, v1 = a - w / 2 - gap, a + w / 2 + gap, y - gap, y + h + gap
        if p0 < self.a0 - .001 or p1 > self.a1 + .001 or y < self.y0 - .001 or y + h > self.y1 + .001:
            return False
        i0, i1 = int((p0 - self.a0) / CELL), int((p1 - self.a0) / CELL); j0, j1 = max(0, int((v0 - self.y0) / CELL)), min(self.nv, int((v1 - self.y0) / CELL))
        return bool((self.occ[i0:i1 + 1, j0:j1 + 1] >= dep + .01).all())

    def find(self, w, h, y, a=None, dep=.05, gap=.05, reach=99.0, dy=(0,)):
        """Najbliższe wolne miejsce: a = wzdłuż ściany w metrach świata, y = nad podłogą pokoju."""
        a = (self.a0 + self.a1) / 2 if a is None else a
        best = None
        for q in dy:
            for i in range(int(min(reach, self.a1 - self.a0) / .06) + 1):
                hit = [a + s * i * .06 for s in ((0,) if i == 0 else (1, -1)) if self.free(a + s * i * .06, self.y0 + y + q, w, h, dep, gap)]
                if hit:
                    k = i * .06 + abs(q) * 1.5
                    if best is None or k < best[0]:
                        best = (k, hit[0], y + q)
                    break
        return best and best[1:]

    def put(self, fn, w, h, y=1.35, a=None, dep=.05, gap=.05, reach=99.0, dy=(0, .15, -.15, .3, .5), must=True, plan=False, **kw):
        self.last = (w, h)
        if self.d.plan is not None and not plan:
            return None
        at = self.find(w, h, y, a, dep, gap, reach, dy)
        if at is None:
            for k in (.8, .65):
                at = self.find(w * k, h * k, y, a, dep, gap, reach, dy)
                if at:
                    w, h = w * k, h * k; break
        if at is None:
            self.d.skipped += 1
            if must:
                print(f"  brak miejsca: {self.g.name} pokój {self.room} ściana {self.ax}={self.c:.2f}: {getattr(fn, '__name__', fn)} {w:.2f}x{h:.2f}")
            return None
        a, y = at
        self.last = (w, h)
        if plan:
            self.fill(a - w / 2, a + w / 2, self.y0 + y, self.y0 + y + h, 0); return a, self.y0 + y
        f = self.f(a, y)
        self.fill(a - w / 2, a + w / 2, self.y0 + y, self.y0 + y + h, 0)
        fn(self.g, f, w, h, **kw)
        self.d.placed += 1
        return a, self.y0 + y

    def f(self, a, y=0.0):
        f = self.g.on_wall(self.ax, self.c, self.side, a); f.o = f.o + V(0, self.y0 + y, 0)
        return f

    @property
    def yaw(self):          # przód rzeczy (+Z) w stronę pokoju [stopnie]
        return (90 if self.side > 0 else -90) if self.ax == "x" else (0 if self.side > 0 else 180)


def nudge(g):
    """Tabliczki i plakaty z generatora domu, które zachodzą na okno albo drzwi, odsuwa obok ościeżnicy (przejścia łukowe zostają: tam wiszą na poręczach)."""
    for slot in FLOATERS & set(g.mat):
        L = g.mat[slot]
        for i in range(0, len(L) - 5, 6):
            q = np.array(L[i:i + 6])[:, :3]; lo, hi = q.min(0), q.max(0)
            for ax, ia, ic in (("x", 2, 0), ("z", 0, 2)):
                if hi[ic] - lo[ic] > .002:
                    continue
                for pts, y0, y1 in g.rooms:
                    if not (y0 <= lo[1] and hi[1] <= y1 + .01):
                        continue
                    for a, b in zip(pts, pts[1:] + pts[:1]):
                        c = a[0] if ax == "x" else a[1]; e = b[0] if ax == "x" else b[1]
                        if abs(c - e) > 1e-6 or abs(c - lo[ic]) > .02:
                            continue
                        u0, u1 = sorted((a[1], b[1]) if ax == "x" else (a[0], b[0]))
                        for o in g.holes_on(ax, c, u0, u1, y0, y1):
                            if o.kind == "arch" or min(hi[ia], o.a1) - max(lo[ia], o.a0) < .03 or min(hi[1], o.y1) - max(lo[1], o.y0) < .03:
                                continue
                            left, right = o.a0 - .11 - hi[ia], o.a1 + .11 - lo[ia]; opt = [m for m in sorted((left, right), key=abs) if lo[ia] + m >= u0 + .01 and hi[ia] + m <= u1 - .01]
                            if not opt:
                                print(f"  ZASŁANIA: {g.name} {slot} {ax}={c:.2f} {lo[ia]:.2f}..{hi[ia]:.2f} i nie ma dokąd odsunąć"); continue
                            for k in range(i, i + 6):
                                v = list(L[k]); v[ia] += opt[0]; L[k] = tuple(v)
                            q = np.array(L[i:i + 6])[:, :3]; lo, hi = q.min(0), q.max(0)


class Dress:
    def __init__(self, g, ribs=None):
        self.g, self.skipped, self.placed, self._w = g, 0, 0, {}
        self.plan, self.reserved, self.turn = None, [], 0      # przymiarka zabawek (dressing.apply)
        self.ribs = ribs or {}       # pokoje obite blachą: tyle przed ścianą zaczyna się wystrój
        t = [np.array(v)[:, :3] for v in g.mat.values() if len(v)] + [np.array([p[:3] for p in v]) for k, v in g.tri.items() if v] + [np.array(v) for v in getattr(g, "rek", [])]
        self.paper = np.concatenate([np.full(len(v) // 3, k in FLOATERS) for k, v in g.mat.items() if len(v)] + [np.zeros(len(v) // 3, bool) for v in [*g.tri.values(), *getattr(g, "rek", [])] if len(v)]) if t else np.zeros(0, bool)
        self.tris = np.concatenate(t).reshape(-1, 3, 3) if t else np.zeros((0, 3, 3))
        self.blocks = [tuple(b[1:]) for b in g.boxes]
        for n, kind, x, y, z, yaw, sup, only in g.slots:
            s = SIZES.get(kind, [.6, .8, .6]); c, k = abs(math.cos(math.radians(yaw))), abs(math.sin(math.radians(yaw)))
            w, dd = s[0] * c + s[2] * k, s[0] * k + s[2] * c
            self.blocks.append((x - w / 2, x + w / 2, y, y + s[1], z - dd / 2, z + dd / 2))

    def walls(self, r):
        if r not in self._w:
            pts, y0, y1 = self.g.rooms[r]
            area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
            P, out = (pts if area > 0 else pts[::-1]), []
            for i, (a, b) in enumerate(zip(P, P[1:] + P[:1])):
                ax = "x" if abs(a[0] - b[0]) < 1e-6 else "z"; e = (b[0] - a[0], b[1] - a[1])
                side = (-1 if e[1] > 0 else 1) if ax == "x" else (1 if e[0] > 0 else -1)
                u = sorted((a[1], b[1]) if ax == "x" else (a[0], b[0]))
                out.append(Wall(self, r, ax, a[0] if ax == "x" else a[1], side, u[0], u[1], y0, y1))
                if i in self.g.open_sides[r]:
                    out[-1].occ[:] = -1                  # umowna granica pokoi, nie ściana
            self._w[r] = out
        return self._w[r]

    def w(self, r, s):
        """Ściana pokoju: "n" = przy ulicy (-Z), "s" = tylna, "w" = -X, "e" = +X (najdłuższa z takich)."""
        ax, side = {"n": ("z", 1), "s": ("z", -1), "w": ("x", 1), "e": ("x", -1)}[s]
        return max((q for q in self.walls(r) if q.ax == ax and q.side == side), key=lambda q: q.a1 - q.a0)

    def floor(self, r):
        return self.g.rooms[r][1]

    def hangs_free(self, x0, x1, z0, z1, y0, y1):
        """Czy pod sufitem nic nie wisi w tym pudełku (lampy, kanały, kratownice)."""
        P = self.tris; lo, hi = P.min(1), P.max(1)
        return not bool(((lo[:, 0] < x1) & (hi[:, 0] > x0) & (lo[:, 1] < y1) & (hi[:, 1] > y0) & (lo[:, 2] < z1) & (hi[:, 2] > z0)).any())


# --- na ścianę ---
def cell(g, f, w, h, atlas, c, d=.006, u=0.0, v=0.0, tilt=0.0, crop=None):
    """Pole atlasu 4 x 4 na prostokącie w x h (crop = ułamek pola po bokach, przy niekwadratowym)."""
    k = w / h / (2 / 3 if atlas == "plansze" else 1); cu, cv = (min(1, k), min(1, 1 / k)) if crop is None else crop
    cx, cy = c % 4, c // 4; a, b = (1 - cu) / 2, (1 - cv) / 2; e = .004
    U0, U1, V0, V1 = (cx + a + e) / 4, (cx + 1 - a - e) / 4, (cy + b + e) / 4, (cy + 1 - b - e) / 4
    s, t = math.sin(tilt), math.cos(tilt); q = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    g.poly([f.P(u + x * t - y * s, v + h / 2 + x * s + y * t, d) for x, y in q], "@" + atlas, f.n, uv2=[(U0, V1), (U1, V1), (U1, V0), (U0, V0)])


PROFILE = {      # (od brzegu 0 do światła 1, wysokość [m])
    "gladka": ((0, 0), (0, .016), (.10, .024), (.32, .026), (.42, .020), (.58, .020), (.70, .025), (.88, .022), (1, .010)),
    "bogata": ((0, 0), (0, .020), (.08, .032), (.20, .038), (.34, .034), (.42, .022), (.52, .018), (.62, .024), (.74, .036), (.84, .034), (.92, .022), (1, .010)),
    "prosta": ((0, 0), (0, .022), (.04, .026), (.96, .026), (1, .022), (1, .008)),
}


def moulding(g, f, w, h, b, prof, slot, v=0.0):
    """Rama z profilu, przycięta na ucios w rogach."""
    for (t0, d0), (t1, d1) in zip(prof, prof[1:]):
        a, c = t0 * b, t1 * b; R0 = [(-w / 2 + a, a), (w / 2 - a, a), (w / 2 - a, h - a), (-w / 2 + a, h - a)]; R1 = [(-w / 2 + c, c), (w / 2 - c, c), (w / 2 - c, h - c), (-w / 2 + c, h - c)]
        for i, out in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            j = (i + 1) % 4; q = [f.P(*R0[i][:1], R0[i][1] + v, d0), f.P(R0[j][0], R0[j][1] + v, d0), f.P(R1[j][0], R1[j][1] + v, d1), f.P(R1[i][0], R1[i][1] + v, d1)]
            n = (f.P(*out, 0) - f.P(0, 0, 0)) * (d1 - d0) * 1.0 + f.n * max(c - a, 1e-4)
            if c == a:
                n = (f.P(*out, 0) - f.P(0, 0, 0)) * (1 if d1 > d0 else -1)
            g.poly(q, slot, n)


def picture(g, f, w, h, img=0, atlas="obrazy", fr="@drewno_mahon", b=None, mat=None, tilt=0.0, prof=None):
    """Obraz w profilowanej ramie; mat = passe-partout, złota ma cieńszy złoty próg przy płótnie i rozetki w rogach."""
    if atlas == "plansze":
        w = h * 2 / 3
    m = min(w, h); b = b or min(.075, max(.032, m * .095)); prof = prof or ("prosta" if fr in ("@bl_czarna", "@bl_biala", "@neon", "@bl_roz") else "bogata" if fr == "@zloto" and m >= .45 else "gladka"); moulding(g, f, w, h, b, PROFILE[prof], fr)
    if prof == "gladka":
        moulding(g, f, w - 1.72 * b, h - 1.72 * b, b * .16, ((0, .010), (.3, .017), (1, .010)), "@zloto", b * .86)
    if prof == "bogata":
        for su in (-1, 1):
            for v in (b * .5, h - b * .5):
                o = f.P(su * (w / 2 - b * .5), v, .018); F.lathe(g, o, f.n, [(b * .46, 0), (b * .46, .016), (b * .30, .022), (b * .16, .030), (0, .031)], fr, 14)
                for q in range(6):
                    t = math.tau * q / 6; g.ball(*(o + (f.u * math.cos(t) + V(0, 1, 0) * math.sin(t)) * b * .34 + f.n * .018), b * .11, b * .11, b * .10, fr[1:], 7, 5)
    i, d = b * .97, .010
    if mat:
        k = m * .10; f.quad(-w / 2 + i, w / 2 - i, i, h - i, d, mat); moulding(g, f, w - 2 * (i + k) + .012, h - 2 * (i + k) + .012, .006, ((0, .010), (1, .013)), "@bl_biala", i + k - .006); i, d = i + k, .0125
    cell(g, f, w - 2 * i, h - 2 * i, atlas, img, d, 0, i)


def poster(g, f, w, h, img=0, atlas="plansze", tilt=0.0, pin="@bl_czerwona", tape=None):
    """Plakat 2:3 (plansze) albo kwadrat: papier lekko odstaje i podwija się na dole, przypięty albo przyklejony."""
    if atlas == "plansze":
        w = h * 2 / 3
    r = random.Random(int(img * 7 + w * 100 + h * 31)); tape = r.random() < .4 if tape is None else tape
    cx, cy = img % 4, img // 4; e = .004; n = 7; ct, st = math.cos(tilt), math.sin(tilt); side = r.choice((-1, 1)); curl = r.uniform(.022, .05)
    def pt(i, j):
        a, c = i / n, j / n; x, y = (a - .5) * w, (c - .5) * h; k = max(0, (a - .5) * 2 * side * .5 + (1 - c) - .82) / .68; d = .005 + .004 * math.sin(a * math.pi) * (1 - c) + curl * k ** 2.2; x -= side * k ** 2 * .02
        return f.P(x * ct - y * st, h / 2 + x * st + y * ct, d), ((cx + e + a * (1 - 2 * e)) / 4, (cy + 1 - e - c * (1 - 2 * e)) / 4)
    for i in range(n):
        for j in range(n):
            q = [pt(i, j), pt(i + 1, j), pt(i + 1, j + 1), pt(i, j + 1)]; g.poly([p[0] for p in q], "@" + atlas, f.n, uv2=[p[1] for p in q])
            if j < 3:
                g.poly([p[0] - f.n * .0008 for p in q], "@papier", -f.n)
    for su in (-1, 1):
        u, y = su * (w / 2 - .025), h / 2 - .025; p = (u * ct - y * st, h / 2 + u * st + y * ct)
        if tape:
            t = -su * .78 + r.uniform(-.2, .2); a, b_ = V(0, 0, 0) + (f.P(math.cos(t), math.sin(t), 0) - f.P(0, 0, 0)) * .045, (f.P(-math.sin(t), math.cos(t), 0) - f.P(0, 0, 0)) * .014; o = f.P(p[0] + su * .012, p[1] + .012, .0075); g.poly([o - a - b_, o + a - b_, o + a + b_, o - a + b_], "@tasma", f.n)
        else:
            F.lathe(g, f.P(*p, .006), f.n, [(.007, 0), (.006, .008), (.012, .010), (.013, .016), (.008, .020), (0, .021)], pin, 10)


def sign(g, f, w, h, img=0, atlas="silownia", tilt=0.0):
    cell(g, f, w, h, atlas, img, .008, 0, 0, tilt)


def wall_clock(g, f, w, h, rim="@bl_czerwona", face="@bl_biala", at=(5, 50)):
    r, o = w / 2, f.P(0, h / 2, 0)
    F.lathe(g, o, f.n, [(r, 0), (r, .035), (r - .02, .045), (r - .03, .03)], rim, 28); F.lathe(g, o, f.n, [(r - .025, .028), (0, .028)], face, 28)
    for i in range(12):
        t = math.tau * i / 12; k = r - .055; F.lathe(g, f.P(k * math.sin(t), h / 2 + k * math.cos(t), .028), f.n, [(.010 if i % 3 == 0 else .006, .003), (0, .003)], "@czarny", 8)
    for t, l, b in ((math.tau * (at[0] + at[1] / 60) / 12, r * .45, .009), (math.tau * at[1] / 60, r * .7, .006)):
        F.sweep(g, [f.P(0, h / 2, .034), f.P(l * math.sin(t), h / 2 + l * math.cos(t), .034)], b, "@czarny", 5)
    F.lathe(g, f.P(0, h / 2, .03), f.n, [(.014, 0), (.014, .012), (0, .014)], rim, 10)


def sconce(g, f, w, h, metal="@zloto"):
    F.lathe(g, f.P(0, h * .35, 0), f.n, [(.045, 0), (.045, .012), (.02, .02)], metal, 16); F.sweep(g, [f.P(0, h * .35, .02), f.P(0, h * .30, .10), f.P(0, h * .5, .12)], .010, metal, 7)
    o = f.P(0, h * .5, .12); F.lathe(g, o, (0, 1, 0), [(.03, 0), (.085, .02), (.055, h * .42)], "@abazur", 18); F.lathe(g, o, (0, 1, 0), [(0, .01), (.03, .03), (.03, .08), (0, .10)], "@klosz", 10)


# --- półka i drobiazgi na półkę: fn(g, p, r) - p(u, v, d) punkt na półce, zwraca szerokość ---
BOOKS = ("@bl_czerwona", "@tk_granat", "@tk_zielen", "@bl_biala", "@zolty", "@tk_bordo", "@sk_braz", "@bl_mieta", "@tk_fiolet", "@pomarancz")


def books(n=5):
    def fn(g, f, u, v, r):
        x = u
        for i in range(n):
            w, h = r.uniform(.022, .042), r.uniform(.15, .22); F.rb(f, x, x + w, v, v + h, .03, .16, r.choice(BOOKS), .004); f.box(x + .002, x + w - .002, v + h * .75, v + h * .8, .16, .1615, "@zloto"); x += w + .002
        return x - u
    return fn


def round_thing(prof, slot, n=18, top=None, label=None, handle=None, soft=False):
    """Bryła obrotowa; soft = profil wygładzony krzywą; top = (profil, materiał) nakrętki, label = (od, do, materiał) pas etykiety, handle = (dół, góra) ucho."""
    def fn(g, f, u, v, r):
        k = max(p[0] for p in prof); o = f.P(u + k, v, .10); F.lathe(g, o, (0, 1, 0), F.smooth(prof, 4) if soft else prof, slot, max(n, 24))
        if top:
            F.lathe(g, o + V(0, prof[-1][1], 0), (0, 1, 0), top[0], top[1], n)
        if label:
            F.lathe(g, o, (0, 1, 0), [(k * 1.004, label[0]), (k * 1.012, label[0] + .003), (k * 1.012, label[1] - .003), (k * 1.004, label[1])], label[2], n); m = (label[0] + label[1]) / 2; h = (label[1] - label[0])
            q = o + f.n * k * 1.015; g.poly([q - f.u * h * .32 + V(0, m - h * .28, 0), q + f.u * h * .32 + V(0, m - h * .28, 0), q + f.u * h * .32 + V(0, m + h * .28, 0), q - f.u * h * .32 + V(0, m + h * .28, 0)], "@bl_biala", f.n)
        if handle:
            a, b_ = handle; F.sweep(g, [o + f.u * (k * .92) + V(0, a, 0), o + f.u * (k + .026) + V(0, a + .008, 0), o + f.u * (k + .026) + V(0, b_ - .008, 0), o + f.u * (k * .92) + V(0, b_, 0)], .0062, slot, 7)
        return 2 * k + (.03 if handle else 0)
    return fn


VASE = round_thing([(0, 0), (.036, 0), (.040, .008), (.064, .055), (.066, .075), (.052, .13), (.026, .175), (.024, .19), (.036, .215), (.031, .215), (.020, .19), (0, .17)], "@bl_blekit", 26, None, None, None, True)
VASE2 = round_thing([(0, 0), (.040, 0), (.052, .03), (.050, .055), (.030, .10), (.028, .115), (.050, .165), (.045, .166), (.022, .115), (0, .10)], "@bl_czerwona", 22, None, (.022, .036, "@zloto"))
MUG = round_thing([(0, 0), (.033, 0), (.037, .006), (.038, .088), (.034, .090), (.032, .012), (0, .010)], "@bl_mieta", 20, None, (.030, .058, "@bl_biala"), (.022, .070))
MUG2 = round_thing([(0, 0), (.033, 0), (.037, .006), (.038, .088), (.034, .090), (.032, .012), (0, .010)], "@bl_czerwona", 20, None, None, (.022, .070))
def preserve(kind, cloth=True, pattern="krata_czerwona", r_=.052, h=.158):
    """Słoik z przetworami (fittings.jar)."""
    def fn(g, f, u, v, r):
        if not isinstance(g, _Dry):
            F.jar(g, f.P(u + r_ * 1.12, v, .10), f.n, kind, r_, h * r.uniform(.94, 1.06), cloth, pattern, r.randrange(99))
        return 2 * r_ * 1.12
    return fn


JAR = preserve("dzem", True, "krata_czerwona"); PICKLES = preserve("ogorki", False); PLUMS = preserve("sliwki", True, "krata_niebieska"); PEACH = preserve("brzoskwinie", True, "krata_czerwona"); KRAUT = preserve("kapusta", False); BEETS = preserve("buraki", True, "krata_niebieska")
TIN = round_thing([(0, 0), (.054, 0), (.056, .004), (.056, .010), (.054, .014), (.054, .126), (.056, .130), (.056, .136), (0, .136)], "@tk_musztarda", 22, ([(.057, -.016), (.058, .004), (.050, .010), (.012, .012), (.012, .022), (0, .024)], "@bl_czerwona"), (.034, .092, "@bl_czerwona"))
SUGAR = round_thing([(0, 0), (.045, 0), (.058, .030), (.056, .075), (.040, .098)], "@bl_biala", 20, ([(.044, 0), (.043, .006), (.034, .015), (.012, .019), (.008, .024), (.013, .031), (.010, .038), (0, .041)], "@bl_niebieska"), None, None, True)
GLOBE = round_thing([(0, 0), (.060, 0), (.058, .008), (.018, .018), (.012, .030), (.012, .048), (.050, .068), (.078, .098), (.085, .130), (.078, .162), (.050, .192), (0, .206)], "@bl_niebieska", 24, ([(.008, 0), (.006, .012), (0, .014)], "@zloto"), (.124, .136, "@tk_zielen"))
CUP = round_thing([(0, 0), (.050, 0), (.050, .022), (.044, .030), (.016, .040), (.012, .070), (.020, .085), (.046, .108), (.062, .160), (.066, .205), (.060, .205), (.030, .110), (0, .100)], "@zloto", 24, None, (.004, .018, "@bl_czarna"))
BUDDHA = round_thing([(0, 0), (.08, 0), (.085, .04), (.05, .10), (.055, .13), (.022, .145), (.038, .175), (.032, .21), (0, .23)], "@gips", 22)
BOTTLE = round_thing([(0, 0), (.032, 0), (.035, .006), (.035, .150), (.028, .176), (.012, .205), (.011, .245), (.014, .247), (.014, .256), (0, .256)], "@tk_zielen", 18, ([(.012, -.002), (.012, .012), (0, .013)], "@sznur"), (.045, .115, "@papier"))
CANDLE = round_thing([(0, 0), (.050, 0), (.052, .008), (.030, .014), (.030, .110), (.026, .116), (.010, .112), (0, .112)], "@wosk", 18, ([(.002, 0), (.002, .010), (.008, .018), (.009, .028), (0, .048)], "@neon_zolty"))
SPRAY = round_thing([(0, 0), (.028, 0), (.030, .005), (.030, .140), (.024, .154), (.014, .160)], "@bl_roz", 18, ([(.013, 0), (.013, .022), (.009, .026), (0, .026)], "@bl_biala"), (.030, .110, "@bl_biala"))
SHAMPOO = round_thing([(0, 0), (.034, 0), (.036, .006), (.034, .120), (.026, .142), (.014, .150)], "@bl_blekit", 18, ([(.015, 0), (.014, .022), (0, .024)], "@bl_niebieska"), (.030, .100, "@bl_biala"))


def plant(g, f, u, v, r, pot="@pomarancz", leaf="@tk_zielen", hang=False, k=1.0):
    """Doniczka z liśćmi (hang = pędy zwisają z półki)."""
    c = u + .07 * k; o = f.P(c, v, .10); F.lathe(g, o, (0, 1, 0), [(0, 0), (.045 * k, 0), (.06 * k, .085 * k), (.068 * k, .085 * k), (.068 * k, .11 * k), (.055 * k, .11 * k), (0, .10 * k)], pot, 16)
    for i in range(13):
        t = i * 2.4 + r.random() * .5; l = r.uniform(.12, .22) * k; up = r.uniform(.4, 1.3); a = V(math.cos(t), 0, math.sin(t))
        if hang and i % 2:
            a = f.n * .7 + f.u * math.cos(t) * .8; p = [o + V(0, .11 * k, 0), o + a * .10 * k + V(0, .13 * k, 0), o + a * .15 * k + V(0, -l * 1.6, 0)]
        else:
            p = [o + V(0, .10 * k, 0), o + a * l * .45 + V(0, .10 * k + l * up * .7, 0), o + a * l * (1.1 - up * .3) + V(0, .10 * k + l * up * .55, 0)]
        s = F.unit(np.cross(p[2] - p[0], V(0, 1, 0)) + V(1e-4, 0, 1e-4)); w = [.004, .030 * k, .0]
        for q, e, w0, w1 in ((p[0], p[1], w[0], w[1]), (p[1], p[2], w[1], .002)):
            for sg in (1, -1):
                g.poly([q - s * w0, q + s * w0, e + s * w1, e - s * w1], leaf, V(0, sg, 0) + f.n * .3 * sg)
    return .14 * k


def photo(img, atlas="obrazy", fr="@zloto", w=.13, h=.16):
    def fn(g, f, u, v, r):
        F.rb(f, u, u + w, v, v + h, .08, .095, fr, .004); cell(g, f, w - .024, h - .024, atlas, img, .0965, u + w / 2, v + .012); return w
    return fn


def radio(g, f, u, v, r):
    """Tranzystor z uchwytem: obła obudowa, maskownica z listew, podświetlona skala z igłą, dwa radełkowane pokrętła, teleskop."""
    if isinstance(g, _Dry):
        return .33
    w, h, d0, d1 = .31, .185, .025, .125; c = u + .01 + w / 2; X = lambda a: c + a
    F.rb(f, X(-w / 2), X(w / 2), v + .010, v + h, d0, d1, "@bl_czerwona", .026, True); F.rb(f, X(-w / 2 + .012), X(w / 2 - .012), v + .022, v + h - .012, d1 - .004, d1 + .004, "@tk_krem", .008)
    for s_ in (-1, 1):
        F.rb(f, X(s_ * w * .36) - .014, X(s_ * w * .36) + .014, v, v + .014, d0 + .012, d1 - .012, "@bl_czarna", .004)
    g0, g1, y0, y1 = -w / 2 + .022, .035, v + .034, v + h - .024                      # maskownica
    f.quad(X(g0), X(g1), y0, y1, d1 + .0046, "@bl_czarna")
    for i in range(9):
        y = y0 + (y1 - y0) * (i + .5) / 9; F.rb(f, X(g0), X(g1), y - .0042, y + .0042, d1 + .004, d1 + .0095, "@zloto", .002)
    for a in (g0, g1):
        F.rb(f, X(a) - .003, X(a) + .003, y0 - .003, y1 + .003, d1 + .004, d1 + .011, "@chrom", .001)
    F.rb(f, X(-.092), X(-.030), y0 + .006, y0 + .022, d1 + .009, d1 + .012, "@bl_czerwona", .001)       # znaczek
    s0, s1, t0, t1 = .048, w / 2 - .020, v + h - .078, v + h - .026                       # skala
    F.rb(f, X(s0), X(s1), t0, t1, d1 + .003, d1 + .008, "@chrom", .003); f.quad(X(s0 + .005), X(s1 - .005), t0 + .005, t1 - .005, d1 + .0085, "@klosz")
    for i in range(11):
        x = s0 + .011 + (s1 - s0 - .022) * i / 10; k = .012 if i % 5 == 0 else .007; F.rb(f, X(x) - .0007, X(x) + .0007, t1 - .010 - k, t1 - .010, d1 + .0085, d1 + .0092, "@czarny", .0001)
    x = s0 + .062; F.rb(f, X(x) - .0012, X(x) + .0012, t0 + .008, t1 - .007, d1 + .009, d1 + .0105, "@bl_czerwona", .0002)
    for x, k in ((s0 + .020, .017), (s1 - .020, .017)):                                    # pokrętła
        o = f.P(X(x), v + .062, d1 + .004); F.lathe(g, o, f.n, [(k + .003, 0), (k + .003, .003), (k, .004), (k * .96, .018), (k * .80, .021), (k * .74, .019), (0, .019)], "@chrom", 22)
        for i in range(16):
            t = math.tau * i / 16; q = o + (f.u * math.cos(t) + V(0, 1, 0) * math.sin(t)) * k; F.sweep(g, [q + f.n * .005, q * 1 + f.n * .017], .0013, "@bl_biala", 4)
        t = .8 if x < .1 else 2.2; F.sweep(g, [o + f.n * .0200 + (f.u * math.cos(t) + V(0, 1, 0) * math.sin(t)) * k * .25, o + f.n * .0205 + (f.u * math.cos(t) + V(0, 1, 0) * math.sin(t)) * k * .7], .0014, "@bl_czerwona", 4)
    for i in range(3):
        F.rb(f, X(s0 + .046 + i * .013), X(s0 + .056 + i * .013), v + .036, v + .046, d1 + .003, d1 + .010 - .003 * (i == 1), "@bl_biala", .001)
    m = (d0 + d1) / 2; F.sweep(g, [f.P(X(-w * .34), v + h - .012, m), f.P(X(-w * .34), v + h + .038, m), f.P(X(w * .34), v + h + .038, m), f.P(X(w * .34), v + h - .012, m)], .0085, "@bl_czarna", 9, .022)
    for s_ in (-1, 1):
        F.lathe(g, f.P(X(s_ * w * .34) - .012, v + h + .004, m), f.u, [(.013, 0), (.013, .024), (0, .024)], "@chrom", 14)
    a, b = f.P(X(w / 2 - .022), v + h - .006, d0 + .018), f.P(X(w / 2 + .050), v + h + .235, d0 + .012)          # teleskop
    for q0, q1, k in ((0, .36, .0040), (.34, .68, .0030), (.66, 1, .0020)):
        F.sweep(g, [a + (b - a) * q0, a + (b - a) * q1], k, "@chrom", 7)
    g.ball(*b, .0055, .0055, .0055, "chrom", 9, 7); return .33


def cat_fig(slot="@bl_biala"):
    def fn(g, f, u, v, r):
        o = f.P(u + .05, v, .10); F.lathe(g, o, (0, 1, 0), [(0, 0), (.045, 0), (.05, .04), (.03, .10)], slot, 14); g.ball(*(o + V(0, .125, 0)), .042, .038, .040, slot[1:], 14, 9)
        for s in (-1, 1):
            F.lathe(g, o + f.u * s * .024 + V(0, .15, 0), (0, 1, 0), [(.014, 0), (0, .032)], slot, 6); g.ball(*(o + f.u * s * .015 + V(0, .13, 0) + f.n * .038), .005, .007, .004, "czarny", 6, 5)
        F.sweep(g, [o + f.u * .05 + V(0, .02, 0), o + f.u * .085 + V(0, .06, 0), o + f.u * .06 + V(0, .11, 0)], .009, slot, 7); return .12
    return fn


def shelf(g, f, w, h, things=(), wood="@drewno_jasne", dep=.20, seed=1, br="@bl_czarna"):
    """Półka na wspornikach; każda rzecz z listy staje raz, w równych odstępach - bez powtarzania w kółko."""
    F.rb(f, -w / 2, w / 2, 0, .026, 0, dep, wood, .007); F.rb(f, -w / 2 + .01, w / 2 - .01, -.030, -.002, 0, .016, wood, .004)
    for u in (-w / 2 + min(.12, w * .16), w / 2 - min(.12, w * .16)):
        F.rb(f, u - .011, u + .011, -.150, 0, 0, .012, br, .003); F.rb(f, u - .011, u + .011, -.013, -.001, 0, dep * .86, br, .003); P = [f.P(u, -.135 + .128 * (1 - math.cos(t)), .012 + (dep * .74) * math.sin(t)) for t in (math.pi / 2 * i / 6 for i in range(7))]; F.sweep(g, P, .0065, br, 6, .004)
    if not things:
        return
    import copy
    dry = copy.copy(f); dry.g = _Dry(); W_ = [t(_Dry(), dry, 0, .026, random.Random(seed * 31 + i)) for i, t in enumerate(things)]; T_ = list(zip(things, W_, range(len(things)))); random.Random(seed).shuffle(T_)
    while T_ and sum(q[1] for q in T_) + .02 * (len(T_) + 1) > w - .04:
        T_.pop()
    if not T_:
        return
    gap = (w - .04 - sum(q[1] for q in T_)) / (len(T_) + 1); gap = min(gap, .11); u = -(sum(q[1] for q in T_) + gap * (len(T_) - 1)) / 2
    for t, k, i in T_:
        t(g, f, u, .026, random.Random(seed * 31 + i)); u += k + gap


def shelves(g, f, w, h, rows=2, things=(), wood="@drewno_jasne", seed=1, br="@bl_czarna"):
    import copy
    n = len(things)
    for i in range(rows):
        q = copy.copy(f); q.o = f.o + V(0, .15 + i * (h - .12) / rows, 0); shelf(g, q, w, h, things[i::rows], wood, .20, seed + i, br)


def hooks(g, f, w, h, hang=("tk_bordo",), wood="@drewno_ciemne", seed=1):
    """Listwa z hakami, na nich ręczniki / płaszcze."""
    F.rb(f, -w / 2, w / 2, h - .09, h, 0, .022, wood, .006); n = max(2, int(w / .20)); r = random.Random(seed)
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n; F.sweep(g, [f.P(u, h - .045, .02), f.P(u, h - .06, .07), f.P(u, h - .03, .09)], .007, "@chrom", 6)
        s = hang[i % len(hang)]
        if not s:
            continue
        l, k = r.uniform(.6, .92) * (h - .10), .075; rows = 7
        def pt(a, j):
            v = j / (rows - 1); q = k * (.35 + .75 * v ** .6); return f.P(u + a * q, h - .05 - l * v, .035 + .05 * (1 - abs(a)) + .015 * math.sin(a * 7 + i))
        A = [-1, -.6, -.2, .2, .6, 1]
        for a, b in zip(A, A[1:]):
            for j in range(rows - 1):
                g.poly([pt(a, j), pt(b, j), pt(b, j + 1), pt(a, j + 1)], "@" + s, f.n)


def plates(g, f, w, h, n=5, cols=("@bl_niebieska", "@tk_zielen", "@tk_bordo")):
    r = random.Random(n); R_ = min(.12, w / n / 2 - .01)
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n; v = h / 2 + (h / 2 - R_) * (1 if i % 2 else -1) * .8; k = R_ * r.uniform(.85, 1); o = f.P(u, v, 0)
        F.lathe(g, o, f.n, [(k * .7, 0), (k, .014), (k, .020)], "@bl_biala", 24)
        for q0, q1, sl in ((1, .93, "@zloto"), (.93, .70, cols[i % len(cols)]), (.70, .64, "@zloto"), (.64, 0, "@bl_biala")):
            F.lathe(g, o, f.n, [(k * q0, .020 + (1 - q0) * .004), (k * q1, .020 + (1 - q1) * .004)], sl, 24)
        for q in range(6):
            t = math.tau * q / 6; F.lathe(g, f.P(u + k * .3 * math.cos(t), v + k * .3 * math.sin(t), .024), f.n, [(k * .15, 0), (0, .001)], cols[(i + 1) % len(cols)], 8)


def pegboard(g, f, w, h, back="@drewno_jasne", seed=1):
    """Tablica z narzędziami."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .02, back, .006); r = random.Random(seed); u = -w / 2 + .10; i = 0; top = h - .10
    while u < w / 2 - .08:
        k = i % 5; l = min(h - .2, r.uniform(.26, .40)); s = ("@bl_czerwona", "@bl_niebieska", "@zolty", "@tk_zielen")[i % 4]; F.lathe(g, f.P(u, top, .02), f.n, [(.008, 0), (.008, .05), (0, .052)], "@chrom", 6)
        if k == 0:      # młotek
            F.sweep(g, [f.P(u, top - .02, .04), f.P(u, top - l, .04)], .014, "@drewno_mahon", 7); F.rb(f, u - .06, u + .05, top - .05, top - .005, .02, .062, "@stal", .008)
        elif k == 1:    # klucz
            F.sweep(g, [f.P(u, top - .03, .03), f.P(u, top - l, .03)], .011, "@chrom", 6)
            for v in (top - .02, top - l):
                F.lathe(g, f.P(u, v, .02), f.n, [(.032, 0), (.032, .018), (.016, .018), (.016, 0)], "@chrom", 12)
        elif k == 2:    # śrubokręt
            F.lathe(g, f.P(u, top, .035), (0, -1, 0), [(0, 0), (.018, .005), (.018, .10), (.008, .12)], s, 10); F.sweep(g, [f.P(u, top - .12, .035), f.P(u, top - l, .035)], .006, "@chrom", 5)
        elif k == 3:    # piła
            g.poly([f.P(u - .05, top - .10, .03), f.P(u + .05, top - .10, .03), f.P(u + .03, top - l - .08, .03), f.P(u - .01, top - l - .08, .03)], "@chrom", f.n); F.rb(f, u - .05, u + .05, top - .11, top, .02, .045, "@pomarancz", .014)
        else:           # kombinerki
            for q in (-1, 1):
                F.sweep(g, [f.P(u - q * .012, top + .01, .035), f.P(u, top - .05, .035), f.P(u + q * .03, top - .10, .035), f.P(u + q * .022, top - l * .7, .035)], .010, s, 7)
        u += .15; i += 1


def corkboard(g, f, w, h, notes=(), atlas="startup", fr="@drewno_jasne", seed=2, string=True):
    """Tablica korkowa z karteczkami i czerwoną nitką."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .018, "@sznur", .004); r = random.Random(seed)
    for a in ((-w / 2, w / 2, h - .03, h), (-w / 2, w / 2, 0, .03), (-w / 2, -w / 2 + .03, 0, h), (w / 2 - .03, w / 2, 0, h)):
        F.rb(f, *a, 0, .028, fr, .005)
    n = max(3, len(notes)); cols = max(1, round(math.sqrt(n * w / h))); rows = math.ceil(n / cols); P = []
    for i in range(n):
        u = -w / 2 + .06 + (w - .12) * (i % cols + .5) / cols + r.uniform(-.02, .02); k = min((w - .12) / cols, (h - .10) / rows) * .92; v = .05 + (h - .10) * (i // cols + .5) / rows
        if i < len(notes) and notes[i] is not None:
            q = notes[i]; at, c = q if isinstance(q, tuple) else (atlas, q); cell(g, f, k, k, at, c, .021 + .0008 * i, u, v - k / 2, r.uniform(-.12, .12))
        else:
            f.quad(u - k * .35, u + k * .35, v - k * .4, v + k * .4, .021, r.choice(("@zolty", "@papier", "@bl_roz", "@bl_mieta")))
        F.lathe(g, f.P(u, v + k * .36, .02), f.n, [(.011, 0), (.011, .010), (0, .013)], "@bl_czerwona", 8); P.append(f.P(u, v + k * .36, .034))
    if string:
        r.shuffle(P); F.sweep(g, P[:5], .0035, "@bl_czerwona", 4, .002)


def screen(g, f, w, h, img=None, atlas="plansze"):
    F.rb(f, -w / 2, w / 2, 0, h, .03, .075, "@bl_czarna", .010); f.box(-.12, .12, h * .3, h * .7, 0, .03, "@czarny")
    if img is None:
        f.quad(-w / 2 + .025, w / 2 - .025, .03, h - .025, .0765, "@ekran")
    else:
        cell(g, f, w - .05, h - .055, atlas, img, .0765, 0, .03)


def fusebox(g, f, w, h):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .09, "@bl_biala", .010); F.rb(f, -w / 2 + .03, w / 2 - .03, h * .35, h * .75, .09, .096, "@czarny", .003)
    for i in range(6):
        u = -w / 2 + .06 + (w - .12) * i / 5; F.rb(f, u - .012, u + .012, h * .48, h * .62, .096, .115, ("@bl_czerwona", "@bl_biala", "@tk_zielen")[i % 3], .003)
    F.sweep(g, [f.P(0, h, .045), f.P(0, h + .5, .045)], .016, "@bl_biala", 7)


def vent(g, f, w, h, slot="@stal"):
    F.rb(f, -w / 2, w / 2, 0, h, 0, .02, slot, .005); f.quad(-w / 2 + .02, w / 2 - .02, .02, h - .02, .0215, "@czarny")
    n = max(3, int(h / .045))
    for i in range(n):
        v = .025 + (h - .05) * i / (n - 1); f.box(-w / 2 + .02, w / 2 - .02, v - .008, v + .008, .021, .030, slot)


def antlers(g, f, w, h):
    F.lathe(g, f.P(0, h * .3, 0), f.n, [(.10, 0), (.12, .012), (.10, .03), (0, .035)], "@drewno_mahon", 20); g.ball(*f.P(0, h * .38, .06), .045, .04, .04, "gips", 12, 8)
    for s in (-1, 1):
        P = [f.P(s * .02, h * .4, .06), f.P(s * w * .28, h * .5, .12), f.P(s * w * .44, h * .72, .10), f.P(s * w * .38, h, .08)]; F.sweep(g, P, .014, "@sk_braz", 7, .10)
        for a, b in ((P[1], (s * w * .22, h * .78)), (P[2], (s * w * .5, h * .95))):
            F.sweep(g, [a, f.P(*b, .13)], .010, "@sk_braz", 6)


def cuckoo(g, f, w, h):
    """Zegar z kukułką: domek, liście, szyszki na łańcuszkach (kukułkę dokłada zabawka)."""
    y, k = h * .45, w / 2; F.rb(f, -k * .75, k * .75, y, y + h * .34, 0, .13, "@drewno_mahon", .010)
    for s in (-1, 1):
        g.poly([f.P(0, h, .17), f.P(0, h, -.0), f.P(s * k, y + h * .28, 0), f.P(s * k, y + h * .28, .17)], "@drewno_ciemne", V(0, 1, 0) + f.u * s); g.poly([f.P(0, h - .03, .17), f.P(0, h - .03, 0), f.P(s * k, y + h * .25, 0), f.P(s * k, y + h * .25, .17)], "@drewno_ciemne", V(0, -1, 0)); g.poly([f.P(0, h, .17), f.P(s * k, y + h * .28, .17), f.P(s * k, y + h * .25, .17), f.P(0, h - .03, .17)], "@drewno_ciemne", f.n)
    g.poly([f.P(-k * .75, y + h * .33, .13), f.P(k * .75, y + h * .33, .13), f.P(0, h - .03, .13)], "@drewno_mahon", f.n)
    F.lathe(g, f.P(0, y + h * .14, .13), f.n, [(.062, 0), (.062, .012), (.05, .014), (0, .012)], "@bl_biala", 20); F.sweep(g, [f.P(.025, y + h * .19, .146), f.P(0, y + h * .14, .146), f.P(0, y + h * .20, .146)], .005, "@czarny", 5); f.box(-.028, .028, y + h * .27, y + h * .36, .13, .134, "@bl_czerwona")
    for s in (-1, 1):
        for i in range(4):
            g.ball(*f.P(s * k * .72, y + h * (.02 + .08 * i), .135), .030, .022, .012, "tk_zielen", 8, 6)
        F.sweep(g, [f.P(s * .04, y, .07), f.P(s * .04, h * (.10 if s > 0 else .2), .07)], .003, "@zloto", 4); g.ball(*f.P(s * .04, h * (.06 if s > 0 else .16), .07), .018, .040, .018, "drewno_ciemne", 10, 8)


def dartless_trophies(g, f, w, h, seed=1):
    shelf(g, f, w, h, (CUP, photo(6), CUP, VASE2), "@drewno_mahon", .18, seed)


# --- neon: kształt z kresek w kwadracie -1..1 ---
def _arc(x, y, r, a, b, n=14, ry=None):
    return [(x + r * math.cos(math.radians(a + (b - a) * i / n)), y + (ry or r) * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


NEON = {
    "hantel": [("neon", [(-.45, 0), (.45, 0)]), ("neon_cyjan", [(-.45, -.55), (-.45, .55), (-.68, .55), (-.68, -.55), (-.45, -.55)]), ("neon_cyjan", [(.45, -.55), (.45, .55), (.68, .55), (.68, -.55), (.45, -.55)]), ("neon", [(-.68, -.3), (-.92, -.3), (-.92, .3), (-.68, .3)]), ("neon", [(.68, -.3), (.92, -.3), (.92, .3), (.68, .3)])],
    "serce": [("neon", [(0, -.8)] + _arc(-.42, .28, .44, 200, 20, 12) + _arc(.42, .28, .44, 160, -20, 12) + [(0, -.8)])],
    "drink": [("neon_cyjan", [(-.75, .7), (.75, .7), (0, -.1), (-.75, .7)]), ("neon_cyjan", [(0, -.1), (0, -.8)]), ("neon_cyjan", [(-.4, -.8), (.4, -.8)]), ("neon", [(-.25, .35), (.55, 1.0)]), ("neon_zolty", _arc(.12, .42, .13, 0, 360, 12))],
    "lapa": [("neon_zolty", _arc(0, -.35, .42, 0, 360, 18, .36))] + [("neon_zolty", _arc(x, y, .17, 0, 360, 12, .23)) for x, y in ((-.62, .15), (-.24, .5), (.24, .5), (.62, .15))],
    "blyskawica": [("neon_zolty", [(.2, .95), (-.5, -.1), (-.05, -.1), (-.25, -.95), (.5, .15), (.05, .15), (.2, .95)])],
    "nuta": [("neon_fiolet", _arc(-.45, -.55, .25, 0, 360, 14, .19)), ("neon_fiolet", _arc(.45, -.4, .25, 0, 360, 14, .19)), ("neon_fiolet", [(-.2, -.55), (-.2, .65), (.7, .85), (.7, -.4)]), ("neon", [(-.2, .4), (.7, .6)])],
    "strzalka": [("neon_zolty", _arc(0, .1, .8, 130, 300, 16)), ("neon_zolty", [(.12, -.35), (.4, -.6), (.2, -.92)])],
    "rakieta": [("neon", [(0, .95), (-.32, .4), (-.32, -.35), (.32, -.35), (.32, .4), (0, .95)]), ("neon_cyjan", _arc(0, .25, .15, 0, 360, 12)), ("neon_fiolet", [(-.32, -.05), (-.65, -.5), (-.32, -.35)]), ("neon_fiolet", [(.32, -.05), (.65, -.5), (.32, -.35)]), ("neon_zolty", [(-.18, -.45), (0, -.95), (.18, -.45)])],
    "kotwica": [("neon_cyjan", _arc(0, .72, .18, 0, 360, 12)), ("neon_cyjan", [(0, .54), (0, -.8)]), ("neon_cyjan", [(-.35, .3), (.35, .3)]), ("neon_cyjan", _arc(0, -.05, .72, 190, 350, 14))],
    "usta": [("neon", [(-.95, .05), (-.4, .42), (0, .25), (.4, .42), (.95, .05), (.4, -.45), (0, -.55), (-.4, -.45), (-.95, .05)]), ("neon", [(-.8, .03), (-.3, .08), (0, .02), (.3, .08), (.8, .03)])],
    "lody": [("neon_zolty", [(-.42, 0), (0, -.95), (.42, 0), (-.42, 0)]), ("neon", _arc(0, .18, .46, -20, 200, 16)), ("neon_cyjan", _arc(0, .66, .18, 0, 360, 10))],
}


def neon(g, f, w, h, shape="serce", back=None):
    if back:
        F.rb(f, -w / 2, w / 2, 0, h, 0, .025, back, .02)
    k = min(w, h) / 2 * .92; d = .055
    for s, pts in NEON[shape]:
        P = [f.P(x * k, h / 2 + y * k, d) for x, y in pts]; F.sweep(g, P, max(.009, k * .035), "@" + s, 6, k * .05)
        for p in (P[0], P[len(P) // 2]):
            F.sweep(g, [p, p - f.n * (d - .005)], .005, "@czarny", 5)


# --- okna ---
def cloth(g, f, u0, u1, v0, v1, slot, tie=None, amp=.06, d0=.05, fold=.15, scallop=0.0, both=False):
    """Tkanina w fałdach; scallop = głębokość ząbków na dole, both = widać ją z obu stron."""
    m = max(6, int(abs(u1 - u0) / .026)); rows = 11 if tie else 5
    def pt(i, j):
        a = i / m; v = j / (rows - 1); u = u0 + (u1 - u0) * a; h = v0 + (v1 - v0) * v + scallop * (1 - v) * (1 - abs(math.sin(a * abs(u1 - u0) / .11 * math.pi))); d = d0 + amp * (1 + math.sin(a * abs(u1 - u0) / fold * math.tau)) / 2 * (1 - .3 * v)
        if tie:
            q = .55 * math.exp(-((h - tie[0]) / .5) ** 2) + (.30 if h < tie[0] else 0) * (1 - math.exp(-((h - tie[0]) / .5) ** 2)); e = u0 if tie[1] < 0 else u1; u += (e - u) * q
        return f.P(u, h, d)
    G = [[pt(i, j) for j in range(rows)] for i in range(m + 1)]
    N = [[F.unit(np.cross(G[min(i + 1, m)][j] - G[max(i - 1, 0)][j], G[i][min(j + 1, rows - 1)] - G[i][max(j - 1, 0)])) for j in range(rows)] for i in range(m + 1)]
    for i in range(m):
        for j in range(rows - 1):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; n = [N[a][b] if np.dot(N[a][b], f.n) > 0 else -N[a][b] for a, b in k]; uv = [((u0 + (u1 - u0) * a / m) * 1.25, (v1 - v0) * (1 - b / (rows - 1))) for a, b in k]; g.poly([G[a][b] for a, b in k], "@" + slot, sum(n), normals=n, uv2=uv)
            if both:
                g.poly([G[a][b] for a, b in k], "@" + slot, -sum(n), normals=[-q for q in n], uv2=uv)
    if tie:
        e = u0 + .05 if tie[1] < 0 else u1 - .05; g.ball(*f.P(e, tie[0], d0 + amp), .035, .045, .035, "zloto", 10, 7)


def windows(d, r, slot="tk_krem", style="zaslony", rod="@drewno_ciemne", tie=True, top=.16, walls=None, sheer=True):
    """Okna pokoju: karnisz z żabkami, firana i dwie równe zasłony (albo rolety, żaluzje, zazdrostki).

    Zasłony są do ziemi tylko wtedy, gdy przy każdym oknie pokoju jest na to miejsce po obu stronach parapetu; inaczej wszystkie
    kończą się równo na parapecie. Nigdy nie ma jednej z jednej strony."""
    g = d.g; todo = []
    for W in d.walls(r):
        if walls and {("z", 1): "n", ("z", -1): "s", ("x", 1): "w", ("x", -1): "e"}[(W.ax, W.side)] not in walls:
            continue
        for o in g.holes_on(W.ax, W.c, W.a0, W.a1, W.y0, W.y1):
            if o.kind == "win" and o.a1 - o.a0 >= .5:
                todo.append((W, o))
    def room_for(W, lo, hi):           # wolne od podłogi do karnisza?
        i0, i1 = int((lo - W.a0) / CELL), int((hi - W.a0) / CELL); j1 = int((o_top - W.y0) / CELL)
        return lo >= W.a0 and hi <= W.a1 and bool((W.occ[i0 + 1:i1, 1:j1] > .16).all())
    full = style == "zaslony"
    for W, o in todo:
        o_top = o.y1 - .1
        full = full and room_for(W, o.a0 - .42, o.a0 - .10) and room_for(W, o.a1 + .10, o.a1 + .42)
    for W, o in todo:
        f = W.f((o.a0 + o.a1) / 2); f.o[1] = 0; s = f.u[2] if W.ax == "x" else f.u[0]; w = o.a1 - o.a0; up = min(o.y1 + top, W.y1 - .06)
        if style in ("roleta", "zaluzja"):
            F.rb(f, -w / 2 - .05, w / 2 + .05, o.y1 - .02, o.y1 + .07, .01, .10, "@bl_biala" if style == "zaluzja" else rod, .02)
            if style == "roleta":
                b = o.y1 - (o.y1 - o.y0) * .34; g.poly([f.P(-w / 2, b, .05), f.P(w / 2, b, .05), f.P(w / 2, o.y1, .05), f.P(-w / 2, o.y1, .05)], "@" + slot, f.n); F.sweep(g, [f.P(-w / 2, b, .05), f.P(w / 2, b, .05)], .012, rod, 6); F.sweep(g, [f.P(w / 2 - .06, b, .055), f.P(w / 2 - .06, b - .22, .055)], .003, "@sznur", 4); g.ball(*f.P(w / 2 - .06, b - .24, .055), .014, .018, .014, "drewno_jasne", 8, 6)
            else:
                n = int((o.y1 - o.y0) * .5 / .042)
                for i in range(n):
                    y = o.y1 - .04 - i * .042; q = [f.P(-w / 2 + .02, y, .030), f.P(w / 2 - .02, y, .030), f.P(w / 2 - .02, y - .016, .068), f.P(-w / 2 + .02, y - .016, .068)]; g.poly(q, "@" + slot, V(0, 1, 0) + f.n); g.poly(q, "@" + slot, -V(0, 1, 0) - f.n)
                for u in (-w / 2 + .14, w / 2 - .14):
                    F.sweep(g, [f.P(u, o.y1, .05), f.P(u, o.y1 - .04 - n * .042, .05)], .0022, "@bl_biala", 4)
                F.rb(f, -w / 2 + .02, w / 2 - .02, o.y1 - .06 - n * .042, o.y1 - .04 - n * .042, .034, .066, "@bl_biala", .005, True)
            continue
        if style == "firanka":       # zazdrostka: pół okna na mosiężnym pręcie i lambrekin z ząbkami
            y = o.y0 + (o.y1 - o.y0) * .52
            for v in (y, o.y1 + .05):
                F.sweep(g, [f.P(-w / 2 - .06, v, .05), f.P(w / 2 + .06, v, .05)], .007, "@zloto", 7)
                for e in (-1, 1):
                    g.ball(*f.P(e * (w / 2 + .065), v, .05), .013, .013, .013, "zloto", 9, 7); F.sweep(g, [f.P(e * (w / 2 + .04), v, 0), f.P(e * (w / 2 + .04), v, .05)], .005, "@zloto", 5)
            cloth(g, f, -w / 2 - .03, w / 2 + .03, o.y0 + .02, y + .012, "firana", None, .030, .030, .085, .022, True); cloth(g, f, -w / 2 - .05, w / 2 + .05, o.y1 - .19, o.y1 + .062, slot, None, .034, .032, .10, .040); continue
        P = d.tris; id_, ia = (0, 2) if W.ax == "x" else (2, 0); c = P.mean(1); q = (c[:, id_] - W.c) * W.side
        old = c[(q > .06) & (q < .10) & (c[:, 1] > o.y1) & (c[:, 1] < o.y1 + .45) & (np.abs(c[:, ia] - (o.a0 + o.a1) / 2) < .3)]
        L0, L1 = max(o.a0 - .40, W.a0 + .03), min(o.a1 + .40, W.a1 - .03); U = lambda a: (a - (o.a0 + o.a1) / 2) * s
        if len(old):
            up = float(old[:, 1].mean())
        else:
            F.sweep(g, [f.P(U(L0), up, .085), f.P(U(L1), up, .085)], .013, rod, 9)
            for a in (L0, L1):
                g.ball(*f.P(U(a), up, .085), .026, .026, .026, rod[1:], 12, 8); b = a + .10 * (1 if a == L0 else -1); F.sweep(g, [f.P(U(b), up, 0), f.P(U(b), up, .085)], .009, rod, 6)
        sill = o.y0 + .012
        if sheer:
            k0, k1 = sorted((U(max(L0 + .02, o.a0 - .06)), U(min(L1 - .02, o.a1 + .06)))); cloth(g, f, k0, k1, sill, up - .012, "firana", None, .026, .036, .07, .0, True)
        for e in (-1, 1):            # -1 = strona a0
            if full:
                a, b = (o.a0 - .40, o.a0 - .09) if e < 0 else (o.a1 + .09, o.a1 + .40); lo = W.y0 + .025
            else:
                a, b = (max(L0 + .01, o.a0 - .20), o.a0 + min(.20, w * .17)) if e < 0 else (o.a1 - min(.20, w * .17), min(L1 - .01, o.a1 + .20)); lo = sill
            u0, u1 = sorted((U(a), U(b))); out = -1 if u0 + u1 < 0 else 1
            cloth(g, f, u0, u1, lo, up + .016, slot, (W.y0 + 1.0, out) if tie and full else None, .050, .062, .078)
            n = 5
            for i in range(n):                    # żabki
                u = u0 + (u1 - u0) * (i + .5) / n; F.lathe(g, f.P(u - .003, up, .085), f.u, [(.019, 0), (.019, .006), (.015, .006), (.015, 0)], "@zloto", 10)
            W.fill(min(a, b), max(a, b), lo, up, 0); d.placed += 1


def sills(d, r, seed=1, every=1, pots=("@pomarancz", "@bl_biala", "@bl_niebieska"), skip=()):
    """Doniczki na parapetach (na parapecie, nie obok)."""
    g = d.g; n = 0
    for W in d.walls(r) if isinstance(r, int) else [r]:
        for o in g.holes_on(W.ax, W.c, W.a0, W.a1, W.y0, W.y1):
            if o.kind != "win" or o.a1 - o.a0 < .6:
                continue
            n += 1
            if n % every or n in skip:
                continue
            f = W.f((o.a0 + o.a1) / 2); f.o[1] = 0; rr = random.Random(seed * 13 + n); k = min(3, max(1, int((o.a1 - o.a0) / .55)))
            for i in range(k):
                u = (o.a1 - o.a0 - .36) * ((i + .5) / k - .5) + rr.uniform(-.05, .05); plant(g, f, u - .055, o.y0 + .004, rr, pots[(n + i) % len(pots)], ("@tk_zielen", "@tk_oliwka")[i % 2], False, .80)
    d.placed += n


# --- sufit, podłoga ---
def rug(d, r, x, z, w, l, img, yaw=0.0, lift=.009):
    y = d.floor(r) + lift; c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); cx, cy = img % 4, img // 4; e = .004
    q = [(-w / 2, -l / 2), (w / 2, -l / 2), (w / 2, l / 2), (-w / 2, l / 2)]; uv = [((cx + e) / 4, (cy + e) / 4), ((cx + 1 - e) / 4, (cy + e) / 4), ((cx + 1 - e) / 4, (cy + 1 - e) / 4), ((cx + e) / 4, (cy + 1 - e) / 4)]
    if img in (7, 8):      # maty: środkowe 2/3 pola, szersze niż dłuższe
        uv = [(u, (cy + (.82 if i > 1 else .18)) / 4) for i, (u, _) in enumerate(uv)]
        if w < l:
            q = [(-b, a) for a, b in ((-l / 2, -w / 2), (l / 2, -w / 2), (l / 2, w / 2), (-l / 2, w / 2))]
    d.g.poly([V(x + a * c + b * s, y, z - a * s + b * c) for a, b in q], "@dywany", V(0, 1, 0), uv2=uv); d.placed += 1


def papers(d, r, x, z, n, spread=.9, seed=1, atlas=None, cells=(), size=.22, lift=.006):
    """Rozrzucone kartki na podłodze."""
    k = random.Random(seed); y = d.floor(r) + lift
    for i in range(n):
        px, pz, t = x + k.gauss(0, spread / 2), z + k.gauss(0, spread / 2), k.uniform(0, 6.28); pts, _, _ = d.g.rooms[r]
        if not (min(p[0] for p in pts) + .2 < px < max(p[0] for p in pts) - .2 and min(p[1] for p in pts) + .2 < pz < max(p[1] for p in pts) - .2):
            continue
        a, b, h = V(math.cos(t), 0, math.sin(t)) * size / 2, V(-math.sin(t), 0, math.cos(t)) * size * .66, V(px, y + i * .0006, pz); q = [h - a - b, h + a - b, h + a + b, h - a + b]
        if atlas:
            c = cells[i % len(cells)]; cx, cy = c % 4, c // 4; d.g.poly(q, "@" + atlas, V(0, 1, 0), uv2=[(cx / 4, (cy + 1) / 4), ((cx + 1) / 4, (cy + 1) / 4), ((cx + 1) / 4, cy / 4), (cx / 4, cy / 4)])
        else:
            d.g.poly(q, "@papier", V(0, 1, 0))
            for j in range(4):
                m = h + b * (.6 - j * .35); d.g.poly([m - a * .7 + V(0, .0004, 0), m + a * (.7 - .3 * (j % 2)) + V(0, .0004, 0), m + a * (.7 - .3 * (j % 2)) + b * .08 + V(0, .0004, 0), m - a * .7 + b * .08 + V(0, .0004, 0)], "@tk_szary", V(0, 1, 0))
    d.placed += 1


def _sag(a, b, drop, n):
    return [a + (b - a) * (i / n) - V(0, drop * 4 * (i / n) * (1 - i / n), 0) for i in range(n + 1)]


def bunting(d, a, b, cols=("@bl_czerwona", "@zolty", "@bl_mieta", "@bl_biala"), drop=.25, k=.20):
    """Chorągiewki na sznurku od a do b."""
    a, b = V(*a), V(*b); L = float(np.linalg.norm(b - a)); n = max(4, int(L / k)); P = _sag(a, b, drop, n); F.sweep(d.g, P, .005, "@sznur", 4, .01); s = F.unit(np.cross(b - a, V(0, 1, 0)))
    for i, (p, q) in enumerate(zip(P, P[1:])):
        p, q = p + (q - p) * .06, q - (q - p) * .06; m = (p + q) / 2 - V(0, k * 1.05, 0) + s * .02 * math.sin(i * 2.1)
        for e in (1, -1):
            d.g.poly([p, q, m], cols[i % len(cols)], s * e)
    d.placed += 1


def bulbs(d, a, b, drop=.30, k=.32, cols=("@klosz",), cord="@czarny"):
    """Sznur żarówek."""
    a, b = V(*a), V(*b); n = max(4, int(float(np.linalg.norm(b - a)) / k)); P = _sag(a, b, drop, n); F.sweep(d.g, P, .006, cord, 4, .01)
    for i, p in enumerate(P[1:-1]):
        F.lathe(d.g, p, (0, -1, 0), [(.013, 0), (.013, .03)], cord, 6); F.lathe(d.g, p - V(0, .028, 0), (0, -1, 0), [(.012, 0), (.032, .03), (.026, .06), (0, .075)], cols[i % len(cols)], 9)
    d.placed += 1


def beams(d, r, slot="@drewno_ciemne", n=4, h=.16, w=.14, axis="z"):
    """Belki stropowe (omijają lampy)."""
    pts, y0, y1 = d.g.rooms[r]; x0, x1, z0, z1 = min(p[0] for p in pts), max(p[0] for p in pts), min(p[1] for p in pts), max(p[1] for p in pts)
    a0, a1 = (x0, x1) if axis == "z" else (z0, z1)
    for i in range(n):
        c = a0 + (a1 - a0) * (i + .5) / n
        for q in (0, .15, -.15, .3, -.3, .45, -.45):
            b = (c + q - w / 2, c + q + w / 2, z0, z1) if axis == "z" else (x0, x1, c + q - w / 2, c + q + w / 2)
            if d.hangs_free(b[0] - .04, b[1] + .04, b[2] + .25, b[3] - .25, y1 - h - .02, y1 - .02):
                d.g.soft_hexa([[[V(x, y, z) for z in b[2:]] for y in (y1 - h, y1)] for x in b[:2]], slot, b=.02); d.placed += 1; break


def panels(d, r, slot="@listwa_biala", lo=.22, hi=.95, w=.85, dep=.022, bar=.035, walls=None, up=None, must=False):
    """Sztukaterie: ramy z listew wzdłuż ścian (up = druga, wyższa seria do tej wysokości)."""
    for W in d.walls(r):
        if walls and {("z", 1): "n", ("z", -1): "s", ("x", 1): "w", ("x", -1): "e"}[(W.ax, W.side)] not in walls:
            continue
        n = max(1, int((W.a1 - W.a0 - .1) / (w + .14))); p = (W.a1 - W.a0) / n
        for i in range(n):
            a = W.a0 + p * (i + .5); k = p - .16
            for v0, v1 in ((lo, hi),) + (((hi + .14, up),) if up else ()):
                if W.free(a, W.y0 + v0, k, v1 - v0, dep, .02):
                    f = W.f(a, v0); h = v1 - v0
                    for q in ((-k / 2, k / 2, h - bar, h), (-k / 2, k / 2, 0, bar), (-k / 2, -k / 2 + bar, 0, h), (k / 2 - bar, k / 2, 0, h)):
                        F.rb(f, *q, 0, dep, slot, .006)
                    d.placed += 1


def pipe(d, W, y, a0=None, a1=None, r=.045, slot="@bl_niebieska", dep=.12, wheel=True):
    """Rura wzdłuż ściany na obejmach, z zaworem."""
    a0, a1 = W.a0 + .02 if a0 is None else a0, W.a1 - .02 if a1 is None else a1; g = d.g; best = (0, 0)
    q = p = a0
    while q < a1 - .1:           # najdłuższy wolny odcinek
        q += .1
        if W.free(q - .05, W.y0 + y - r, .1, 2 * r, dep + r, 0):
            best = max(best, (q - p, p))
        else:
            p = q
    L, a0 = best
    if L < 1.5:
        print(f"  brak miejsca: {g.name} rura {W.ax}={W.c:.2f} y={y}"); return
    a1 = a0 + L; f = W.f((a0 + a1) / 2, y)
    F.lathe(g, f.P(-L / 2, 0, dep), f.u, [(r, 0), (r, L)], slot, 14)
    n = max(2, int(L / 1.6))
    for i in range(n):
        u = -L / 2 + L * (i + .5) / n; F.lathe(g, f.P(u - .03, 0, dep), f.u, [(r, 0), (r + .012, 0), (r + .012, .06), (r, .06)], "@stal", 14); F.sweep(g, [f.P(u, 0, 0), f.P(u, 0, dep)], .012, "@stal", 5)
    if wheel:
        o = f.P(L * .18, 0, dep); F.lathe(g, o - f.u * .07, f.u, [(r, 0), (r + .03, .01), (r + .03, .13), (r, .14)], "@stal", 14); F.sweep(g, [o, o + f.n * .14], .012, "@stal", 6)
        F.sweep(g, [o + f.n * .14 + (f.u * math.cos(t) + V(0, 1, 0) * math.sin(t)) * .075 for t in (math.tau * i / 14 for i in range(15))], .011, "@bl_czerwona", 6, .01)
        for t in (0, 1.05, 2.1):
            q = (f.u * math.cos(t) + V(0, 1, 0) * math.sin(t)) * .075; F.sweep(g, [o + f.n * .14 - q, o + f.n * .14 + q], .007, "@bl_czerwona", 5)
    W.fill(a0, a1, W.y0 + y - r, W.y0 + y + r, 0); d.placed += 1


def hanging_plant(d, x, y, z, k=1.3, drop=.45, pot="@bl_biala", seed=1):
    g = d.g; f = g.on_wall("z", z - .10, 1, x); f.o = f.o + V(0, y - drop - .25 * k, 0); plant(g, f, -.07 * k, 0, random.Random(seed), pot, "@tk_zielen", True, k)
    for t in range(3):
        a = math.tau * t / 3; F.sweep(g, [V(x + .06 * k * math.cos(a), y - drop - .14 * k, z + .06 * k * math.sin(a)), V(x, y - .02, z)], .004, "@sznur", 4)
    d.placed += 1


def balloon(d, x, y, z, slot="@bl_roz", cord=.8):
    g = d.g; F.lathe(g, (x, y, z), (0, 1, 0), [(0, 0), (.02, .012), (.10, .09), (.135, .19), (.11, .28), (.05, .325), (0, .335)], slot, 16); F.sweep(g, [V(x, y, z), V(x + .03, y - cord * .5, z + .02), V(x - .02, y - cord, z)], .003, "@sznur", 4)


# --- duże formy: murale, rzeczy pod sufitem ---
def mural(d, W, bands, step=.12, dep=.0045, a0=None, a1=None):
    """Malunek na ścianie: bands = [(dół(a), góra(a), materiał)] w metrach nad podłogą, a = metry wzdłuż ściany od W.a0. Omija okna i drzwi."""
    g = d.g; a0 = W.a0 if a0 is None else a0; a1 = W.a1 if a1 is None else a1; hs = g.holes_on(W.ax, W.c, W.a0, W.a1, W.y0, W.y1); n = V(W.side, 0, 0) if W.ax == "x" else V(0, 0, W.side)
    us = sorted({a0 + (a1 - a0) * i / max(1, int((a1 - a0) / step)) for i in range(int((a1 - a0) / step) + 1)} | {a0, a1} | {x for o in hs for x in (o.a0 - .02, o.a1 + .02) if a0 < x < a1})
    P = (lambda a, y, e: V(W.c + W.side * e, y, a)) if W.ax == "x" else (lambda a, y, e: V(a, y, W.c + W.side * e))
    for k, (lo, hi, slot) in enumerate(bands):
        e = dep + .0004 * k; lim = lambda v: min(max(W.y0 + v, W.y0 + .02), W.y1 - .01)
        for p, q in zip(us, us[1:]):
            if q - p < 1e-4:
                continue
            y = [lim(lo(p - W.a0)), lim(lo(q - W.a0)), lim(hi(q - W.a0)), lim(hi(p - W.a0))]
            if y[2] - y[1] < .003 and y[3] - y[0] < .003:
                continue
            cut = sorted((o.y0 - .02, o.y1 + .02) for o in hs if o.a0 - .021 < (p + q) / 2 < o.a1 + .021); s = [(-9, 99)]
            for c0, c1 in cut:
                s = [t for r0, r1 in s for t in ((r0, min(r1, c0)), (max(r0, c1), r1)) if t[1] > t[0]]
            for r0, r1 in s:
                z = [min(max(v, r0), r1) for v in y]
                if z[2] - z[1] > .003 or z[3] - z[0] > .003:
                    g.poly([P(p, z[0], e), P(q, z[1], e), P(q, max(z[2], z[1]), e), P(p, max(z[3], z[0]), e)], slot, n)
    d.placed += 1


def splats(d, W, n=6, cols=("@neon", "@neon_cyjan", "@neon_zolty", "@neon_fiolet"), seed=1, y=(1.2, 2.8), k=(.15, .4)):
    """Rozbryzgi farby."""
    r = random.Random(seed)
    for i in range(n):
        m = r.uniform(*k); at = W.find(2 * m, 2 * m, r.uniform(*y), r.uniform(W.a0, W.a1), .01, .0)
        if at is None:
            continue
        f = W.f(*at); c = cols[i % len(cols)]; p = []
        for j in range(26):
            t = math.tau * j / 26; q = m * (.55 + .4 * r.random() * (j % 3 == 0)); p.append((q * math.cos(t), m + q * math.sin(t)))
        for j in range(26):
            g_ = [f.P(0, m, .006 + i * .0003), f.P(*p[j], .006 + i * .0003), f.P(*p[(j + 1) % 26], .006 + i * .0003)]; d.g.poly(g_, c, f.n)
        for _ in range(3):
            t = r.uniform(0, 6.28); F.lathe(d.g, f.P(m * .95 * math.cos(t), m + m * .95 * math.sin(t), .004), f.n, [(m * .08, .002), (0, .003)], c, 8)
    d.placed += 1


def lifebuoy(g, f, w, h):
    r = w / 2; n = 24
    for i in range(n):
        a, b = math.tau * i / n, math.tau * (i + 1) / n; k = r * .22; p = [f.P((r - k) * math.cos(t), h / 2 + (r - k) * math.sin(t), k) for t in (a, (a + b) / 2, b)]; F.sweep(g, p, k, "@bl_czerwona" if i // 3 % 2 else "@bl_biala", 10, .02)


def net(d, W, a, w, h, y, floats=True):
    """Sieć rybacka rozwieszona na ścianie, z pływakami."""
    g = d.g; f = W.f(a, y); n, m = int(w / .16), int(h / .16)
    def pt(i, j):
        u = -w / 2 + w * i / n; return f.P(u, h * j / m - .28 * h * (1 - (2 * i / n - 1) ** 2) * (.35 + .65 * (j / m)) + .28 * h, .05 + .03 * math.sin(i * 1.7 + j))
    for i in range(n + 1):
        for j in range(m + 1):
            if i < n:
                F.sweep(g, [pt(i, j), pt(i + 1, (j + 1) if j < m else j)], .005 if j < m else .010, "@sznur", 4, .001)
            if i and j < m:
                F.sweep(g, [pt(i, j), pt(i - 1, j + 1)], .005, "@sznur", 4, .001)
    if floats:
        for i in range(0, n + 1, 2):
            g.ball(*pt(i, m), .055, .055, .055, ("bl_czerwona", "zolty", "bl_biala")[i // 2 % 3], 12, 8)
    d.placed += 1


def overhead(d, a, b, y, things, step=.9, drop=.5, rail="@zolty"):
    """Szyna pod sufitem z hakami, na których jadą rzeczy: thing(g, x, y, z) wiesza coś pod punktem."""
    g = d.g; a, b = V(a[0], y, a[1]), V(b[0], y, b[1]); L = float(np.linalg.norm(b - a)); u = (b - a) / L; s = np.cross(u, V(0, 1, 0)); r = .05
    g.soft_hexa([[[a + u * L * i + s * e * r + V(0, j * .10, 0) for e in (-1, 1)] for j in (0, 1)] for i in (0, 1)], rail, b=.01)
    top = max(q[2] for q in g.rooms)
    for i in range(int(L / 2.2) + 1):
        p = a + u * min(L - .05, .05 + i * 2.2); F.sweep(g, [p + V(0, .10, 0), V(p[0], d.g.rooms[0][2], p[2])], .012, "@stal", 5)
    n = int(L / step)
    for i in range(n):
        p = a + u * (i + .5) * step; F.lathe(g, p - V(0, .03, 0) - s * .02, s, [(.03, 0), (.03, .04), (0, .04)], "@stal", 10); F.sweep(g, [p - V(0, .03, 0), p - V(0, drop, 0)], .008, "@czarny", 5); things[i % len(things)](g, p[0], y - drop, p[2])
    d.placed += 1


def swag(d, a, b, slot="@tk_biel", drop=.5, w=.7, n=14):
    """Upięta pod sufitem tkanina między dwoma punktami."""
    a, b = V(*a), V(*b); P = _sag(a, b, drop, n); s = F.unit(np.cross(b - a, V(0, 1, 0)))
    for i in range(n):
        k = [w * (.35 + .65 * math.sin(math.pi * j / n)) / 2 for j in (i, i + 1)]; m = 4
        for j in range(m):
            q0, q1 = -1 + 2 * j / m, -1 + 2 * (j + 1) / m; q = [P[i] + s * k[0] * q0 - V(0, .10 * (1 - q0 * q0), 0), P[i] + s * k[0] * q1 - V(0, .10 * (1 - q1 * q1), 0), P[i + 1] + s * k[1] * q1 - V(0, .10 * (1 - q1 * q1), 0), P[i + 1] + s * k[1] * q0 - V(0, .10 * (1 - q0 * q0), 0)]
            d.g.poly(q, slot, V(0, -1, 0)); d.g.poly(q, slot, V(0, 1, 0))
    d.placed += 1


def umbrella(d, x, y, z, slot="@bl_czerwona", r=.45, tilt=.35, yaw=0.0):
    """Parasolka zawieszona pod sufitem."""
    g = d.g; ax = F.unit(V(math.sin(tilt) * math.cos(yaw), math.cos(tilt), math.sin(tilt) * math.sin(yaw))); o = V(x, y, z); F.lathe(g, o, -ax, [(0, 0), (r * .5, r * .10), (r * .85, r * .30), (r, r * .48)], slot, 8); F.lathe(g, o - ax * r * .48, ax, [(r * .98, 0), (r * .83, r * .17), (r * .48, r * .36), (0, r * .46)][::-1], slot, 8)
    F.sweep(g, [o + ax * .06, o - ax * r * 1.3], .009, "@chrom", 6); F.sweep(g, [o + ax * .05, V(x, d.g.rooms[1][2] if len(d.g.rooms) > 1 else y + .5, z)], .003, "@czarny", 4)


def big_leaf(g, o, dir_, l, slot="@tk_zielen", droop=.5):
    """Duży liść (dżungla): łuk z dwóch połówek."""
    d_ = F.unit(V(*dir_)); s = F.unit(np.cross(d_, V(0, 1, 0)) + V(1e-4, 0, 0)); P = [V(*o) + d_ * l * t - V(0, droop * l * t * t, 0) for t in (0, .2, .45, .7, 1)]; w = [.01, .13 * l, .20 * l, .14 * l, 0]
    for i in range(4):
        for e in (-1, 1):
            q = [P[i], P[i] + s * e * w[i] + V(0, .05 * l * (i > 0), 0), P[i + 1] + s * e * w[i + 1] + V(0, .05 * l * (i < 3), 0), P[i + 1]]
            for n in (1, -1):
                g.poly(q, slot, V(0, n, 0))


def jungle_tree(d, x, z, y0, y1, lean=(1, 1), n=11, seed=1):
    """Sztuczne drzewo w kącie: pień w pudełku kolizji, liście pod sufitem."""
    g = d.g; r = random.Random(seed); F.lathe(g, (x, y0, z), (0, 1, 0), [(.20, 0), (.14, .12), (.11, 1.0), (.12, y1 - y0 - .3), (.05, y1 - y0 - .05)], "@sk_braz", 12)
    for i in range(6):
        F.lathe(g, (x, y0 + .3 + i * .42, z), (0, 1, 0), [(.115, 0), (.135, .02), (.115, .05)], "@drewno_ciemne", 12)
    for i in range(n):
        t = math.atan2(lean[1], lean[0]) + r.uniform(-1.1, 1.1); big_leaf(g, (x, y1 - .25 - r.random() * .25, z), (math.cos(t), r.uniform(.1, .5), math.sin(t)), r.uniform(.8, 1.35), ("@tk_zielen", "@tk_oliwka", "@bl_mieta")[i % 3], .55)
    g.boxes.append(("Drzewo", x - .13, x + .13, y0, y0 + 2.2, z - .13, z + .13)); d.placed += 1


def vine(d, a, b, drop=.25, k=.16, seed=1):
    """Liana z listkami."""
    r = random.Random(seed); a, b = V(*a), V(*b); n = max(4, int(float(np.linalg.norm(b - a)) / k)); P = _sag(a, b, drop, n); F.sweep(d.g, P, .010, "@tk_oliwka", 5, .02)
    for i, p in enumerate(P):
        t = r.uniform(0, 6.28); big_leaf(d.g, p, (math.cos(t), -.6, math.sin(t)), r.uniform(.14, .24), ("@tk_zielen", "@bl_mieta", "@tk_oliwka")[i % 3], .4)
    d.placed += 1


def rings(d, x, y, z, top, gap=.5):
    """Kółka gimnastyczne."""
    for s in (-1, 1):
        F.sweep(d.g, [V(x + s * gap / 2, top, z), V(x + s * gap / 2, y + .11, z)], .010, "@zolty", 5); F.sweep(d.g, [V(x + s * gap / 2 + .11 * math.cos(t), y + .11 * math.sin(t) - .11 + .11, z) for t in (math.tau * i / 18 for i in range(19))], .014, "@drewno_jasne", 7, .01)
    d.placed += 1


def dots(d, r, pts, slot="@zolty", rad=.35, lift=.005, ring=False):
    """Kropki / kręgi namalowane na podłodze."""
    y = d.floor(r) + lift
    for x, z in pts:
        F.lathe(d.g, (x, y, z), (0, 1, 0), [(rad, 0), (rad * .82, .0004)] if ring else [(rad, 0), (0, .0006)], slot, 28)
    d.placed += 1


def icicle_row(d, a, b, seed=1):
    """Sople pod sufitem komory."""
    r = random.Random(seed); a, b = V(*a), V(*b); n = int(float(np.linalg.norm(b - a)) / .13)
    for i in range(n):
        p = a + (b - a) * (i + r.random()) / n; l = r.uniform(.08, .42) * (1 if r.random() < .75 else 1.4); F.lathe(d.g, p, (0, -1, 0), [(.028 + l * .05, 0), (.018 + l * .03, l * .4), (0, l)], "@lod", 7)
    d.placed += 1


def stencil(d, r, x, z, w, atlas, c, yaw=0.0, lift=.006):
    """Napis z atlasu namalowany na podłodze (góra napisu w stronę -Z przy yaw = 0)."""
    y = d.floor(r) + lift; k, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); cx, cy = c % 4, c // 4; e = .004
    q = [(-w / 2, -w / 2), (w / 2, -w / 2), (w / 2, w / 2), (-w / 2, w / 2)]; uv = [((cx + e) / 4, (cy + e) / 4), ((cx + 1 - e) / 4, (cy + e) / 4), ((cx + 1 - e) / 4, (cy + 1 - e) / 4), ((cx + e) / 4, (cy + 1 - e) / 4)]
    d.g.poly([V(x + a * k + b * s, y, z - a * s + b * k) for a, b in q], "@" + atlas, V(0, 1, 0), uv2=uv); d.placed += 1


def hopscotch(d, r, x, z, k=.42, slot="@bl_biala"):
    """Klasy narysowane kredą."""
    y = d.floor(r) + .005; b = .03
    for i, n in enumerate((1, 1, 2, 1, 2, 1)):
        for j in range(n):
            x0 = x + (j - n / 2) * k; z0 = z + i * k
            for q in ((x0, x0 + k, z0, z0 + b), (x0, x0 + k, z0 + k - b, z0 + k), (x0, x0 + b, z0, z0 + k), (x0 + k - b, x0 + k, z0, z0 + k)):
                d.g.poly([V(q[0], y, q[2]), V(q[1], y, q[2]), V(q[1], y, q[3]), V(q[0], y, q[3])], slot, V(0, 1, 0))
    d.placed += 1


# --- łazienka, przedpokój, kuchnia ---
def towel_rail(g, f, w, h, cols=("tk_krem", "tk_bordo")):
    for e in (-1, 1):
        F.lathe(g, f.P(e * (w / 2 - .02), h - .03, 0), f.n, [(.020, 0), (.020, .006), (.009, .010), (.009, .055), (0, .056)], "@chrom", 12)
    F.sweep(g, [f.P(-w / 2 + .01, h - .03, .048), f.P(w / 2 - .01, h - .03, .048)], .008, "@chrom", 8); n = len(cols); k = (w - .10) / n
    for i, c in enumerate(cols):
        u0 = -w / 2 + .05 + k * i + .012; u1 = u0 + k - .024; l = (h - .05) * (1 if i % 2 == 0 else .72)
        cloth(g, f, u0, u1, h - .03 - l, h - .022, c, None, .010, .056, .09); cloth(g, f, u0, u1, h - .03 - l * .8, h - .022, c, None, .008, .026, .09)
        for v in (.06, .085):
            f.box(u0, u1, h - .03 - l + v, h - .03 - l + v + .010, .0675, .0685, "@bl_biala")


def paper_roll(g, f, w, h):
    F.rb(f, -w / 2, w / 2, h - .035, h, 0, .10, "@chrom", .008); F.lathe(g, f.P(-w / 2 + .01, h * .42, .065), f.u, [(.018, 0), (.052, 0), (.052, w - .02), (.018, w - .02)], "@bl_biala", 20); f.quad(-w / 2 + .012, w / 2 - .012, -.02, h * .42, .116, "@papier")


def tapestry(g, f, w, h, img=8):
    """Makatka na listwie z frędzlami."""
    F.sweep(g, [f.P(-w / 2 - .03, h - .012, .016), f.P(w / 2 + .03, h - .012, .016)], .010, "@drewno_ciemne", 8); cell(g, f, w, h - .06, "obrazy", img, .010, 0, .05)
    for i in range(int(w / .018)):
        u = -w / 2 + .009 + i * .018; F.sweep(g, [f.P(u, .052, .010), f.P(u + .002, .012, .012)], .0022, "@bl_czerwona" if i % 3 == 0 else "@papier", 3)


def coats(g, f, w, h, cols=("tk_granat", "tk_bordo", "tk_szary"), hat=True):
    """Wieszak z półką na kapelusze; płaszcze mają kołnierz, rękawy i guziki."""
    F.rb(f, -w / 2, w / 2, h - .24, h - .13, 0, .020, "@drewno_mahon", .006); F.rb(f, -w / 2, w / 2, h - .10, h - .078, 0, .20, "@drewno_mahon", .006)
    for e in (-1, 1):
        F.rb(f, e * (w / 2 - .03) - .010, e * (w / 2 - .03) + .010, h - .24, h - .10, .0, .17, "@drewno_mahon", .006)
    n = max(3, int(w / .22))
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n; y = h - .185; F.sweep(g, [f.P(u, y, .02), f.P(u, y - .018, .055), f.P(u, y + .012, .078)], .0065, "@zloto", 7); g.ball(*f.P(u, y + .016, .080), .010, .010, .010, "zloto", 9, 7)
        if i >= len(cols) or not cols[i]:
            continue
        c = "@" + cols[i]; l = min(h - .30, .86 - .10 * (i % 2)); y0 = y - .02
        prof = [(0, .045, .040), (.05, .095, .055), (.12, .120, .075), (l * .55, .112, .070), (l * .8, .128, .080), (l, .140, .085)]
        for (v0, r0, d0), (v1, r1, d1) in zip(prof, prof[1:]):
            m = 9
            for j in range(m):
                a0, a1 = math.pi * j / m, math.pi * (j + 1) / m; wv = lambda a, v: 1 + .06 * math.sin(a * 7) * v / l; pt = lambda a, v, r_, dd: f.P(u + r_ * wv(a, v) * math.cos(a), y0 - v, .012 + dd * wv(a, v) * math.sin(a)); g.poly([pt(a0, v0, r0, d0), pt(a1, v0, r0, d0), pt(a1, v1, r1, d1), pt(a0, v1, r1, d1)], c, f.n * 2 + f.u * math.cos((a0 + a1) / 2))
        for e in (-1, 1):
            F.sweep(g, [f.P(u + e * .085, y0 - .07, .055), f.P(u + e * .135, y0 - .26, .070), f.P(u + e * .130, y0 - l * .68, .078)], .034, c, 9, .08); g.poly([f.P(u + e * .006, y0 - .20, .094), f.P(u + e * .055, y0 - .03, .074), f.P(u + e * .085, y0 - .09, .086), f.P(u + e * .045, y0 - .21, .096)], c, f.n)
        for q in range(4):
            F.lathe(g, f.P(u + .012, y0 - .26 - q * .10, .084), f.n, [(.010, 0), (.009, .004), (0, .005)], "@zloto", 9)
    if hat:
        o = f.P(w * .22, h - .078, .10); F.lathe(g, o, (0, 1, 0), [(0, 0), (.130, 0), (.134, .006), (.080, .012), (.076, .070), (.064, .088), (.030, .080), (0, .078)], "@tk_szary", 24); F.lathe(g, o, (0, 1, 0), [(.079, .012), (.080, .016), (.079, .032), (.077, .034)], "@bl_czarna", 24); F.rb(f, -w * .36, -w * .10, h - .078, h - .010, .03, .17, "@karton", .006)


def key_rack(g, f, w, h):
    F.rb(f, -w / 2, w / 2, h * .45, h, 0, .016, "@drewno_mahon", .006); n = 5
    for i in range(n):
        u = -w / 2 + w * (i + .5) / n; F.sweep(g, [f.P(u, h * .55, .016), f.P(u, h * .50, .034), f.P(u, h * .56, .040)], .0035, "@zloto", 5)
        if i in (0, 2, 3):
            F.lathe(g, f.P(u - .002, h * .40, .030), f.u, [(.018, 0), (.018, .004), (.013, .004), (.013, 0)], "@chrom", 12); F.rb(f, u - .004, u + .004, h * .06, h * .30, .026, .031, "@chrom", .001); F.rb(f, u + .002, u + .012, h * .06, h * .12, .026, .031, "@chrom", .001); F.lathe(g, f.P(u + .012, h * .22, .026), f.n, [(.012, 0), (.012, .003), (0, .004)], ("@bl_czerwona", "@zolty", "@tk_zielen")[i % 3], 10)


def tile_band(d, W, y0, y1, slot="@plytki_metro", a0=None, a1=None, trim="@bl_biala"):
    """Pas glazury (nad blatem) z listwą, omija otwory."""
    mural(d, W, [(lambda a: y0, lambda a: y1, slot)], .4, .004, a0, a1)
