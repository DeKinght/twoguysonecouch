"""Sprzęt ze sklepu firmy (PLAN_SKLEPU.md) -> assets/models/sprzet/<nazwa>.glb

    python tools/furniture/gear.py [nazwa ...]      potem import w Godocie

Te same klocki, materiały i zasady co w build.py: metry, środek podstawy w (0, 0, 0), przód w stronę +Z.
Napisy i obrazki: atlas "sprzet" (tools/textures/decals.py).
"""
import contextlib
import math
import os
import random
import sys

import numpy as np

import build as B
from build import F, I, V, Facade

OUT = "assets/models/sprzet"
TAU = math.tau
A = "sprzet"
CROP = (.02, .18, .98, .82)     # sam prostokąt napisu z pola atlasu


def bill(i):
    """Pole nr i z arkusza "plakaty" (800 x 1200 px, tools/textures/posters.py) jako crop pola 0."""
    x, y = i % 5 * 816, i // 5 * 1216
    return (x / 1024, y / 1024, (x + 800) / 1024, (y + 1200) / 1024)

for _k, _c, _r in (("folia", (.80, .91, .97), .22), ("folia_cien", (.62, .80, .91), .3), ("pomaranczowy", (.96, .46, .14), .6), ("turkus", (.16, .60, .62), .6),
                   ("lukier", (.98, .60, .70), .35), ("czeko", (.40, .22, .14), .35), ("ciasto", (.88, .60, .30), .9), ("smar", (.98, .84, .36), .08),
                   ("bl_fiolet", (.50, .28, .62), .65), ("bl_zielona", (.36, .62, .32), .65), ("trawa", (.42, .68, .30), .95), ("alu", (.80, .81, .82), .5)):
    I.MATS[_k] = (None if _k in ("folia", "folia_cien", "smar") else "tkanina" if _k in ("ciasto", "trawa") else "farba", _c, _r, 0)


class G(B.M):
    @contextlib.contextmanager
    def at(self, o=(0, 0, 0), rx=0.0, ry=0.0, rz=0.0, k=1.0):
        """Wszystko zbudowane w środku zostaje obrócone (stopnie: z, potem x, potem y), przeskalowane i przesunięte."""
        n0 = {m: len(v) for m, v in self.mat.items()}
        yield
        a, b, c = (math.radians(q) for q in (rx, ry, rz))
        X = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
        Y = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
        Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
        R = Y @ X @ Z
        for m, v in self.mat.items():
            for i in range(n0.get(m, 0), len(v)):
                q = v[i]
                v[i] = tuple(R @ np.array(q[:3]) * k + V(*o)) + tuple(R @ np.array(q[3:6])) + tuple(q[6:])

    def wrap(self, o, w, e, r, h, wid, cell, crop=CROP, n=16, atlas=A, r1=None, lying=False):
        """Etykieta owinięta wokół walca (stożka): o = środek dołu etykiety na osi, w = oś, e = kierunek przodu.
        lying = napis biegnie wzdłuż osi (wid = wtedy wysokość liter po obwodzie)."""
        o, w, e = V(*o), F.unit(V(*w)), F.unit(V(*e))
        s = np.cross(w, e)
        r1 = r if r1 is None else r1
        cx, cy = cell % 4, cell // 4
        P = lambda a, t: o + (e * math.cos(a) + s * math.sin(a)) * (r + (r1 - r) * t) + w * h * t
        T = lambda i, t: ((cx + crop[0] + (crop[2] - crop[0]) * i / n) / 4, (cy + crop[3] + (crop[1] - crop[3]) * t) / 4)
        if lying:
            T = lambda i, t: ((cx + crop[0] + (crop[2] - crop[0]) * t) / 4, (cy + crop[1] + (crop[3] - crop[1]) * i / n) / 4)
        for i in range(n):
            a, b = (wid / r * (j / n - .5) for j in (i, i + 1))
            na, nb = (e * math.cos(q) + s * math.sin(q) for q in (a, b))
            self.poly([P(a, 0), P(b, 0), P(b, 1), P(a, 1)], "@" + atlas, na + nb, uv2=[T(i, 0), T(i + 1, 0), T(i + 1, 1), T(i, 1)], normals=[na, nb, nb, na])

    def tag(self, f, u, v, w, cell, d=.001, crop=CROP, atlas=A):
        """Naklejka na płaskiej ściance; (u, v) = środek, w = szerokość napisu."""
        cx, cy = cell % 4, cell // 4
        h = w * (crop[3] - crop[1]) / (crop[2] - crop[0]) / 2
        w /= 2
        uv = [((cx + a) / 4, (cy + b) / 4) for a, b in ((crop[0], crop[3]), (crop[2], crop[3]), (crop[2], crop[1]), (crop[0], crop[1]))]
        self.poly([f.P(u + a, v + b, d) for a, b in ((-w, -h), (w, -h), (w, h), (-w, h))], "@" + atlas, f.n, uv2=uv)

    def ribbon(self, pts, w, t, slot, k=4, closed=False):
        """Pas (taśma) po gładkiej krzywej: w = wektor szerokości, t = grubość."""
        q = [V(*p) for p in pts]
        q = [q[-1]] + q + q[:2] if closed else [q[0]] + q + [q[-1]]
        C = []
        for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
            for i in range(k):
                x = i / k
                C.append(.5 * (2 * b + (c - a) * x + (2 * a - 5 * b + 4 * c - d) * x * x + (3 * b - a - 3 * c + d) * x ** 3))
        C.append(q[-2])
        w = V(*w) / 2
        N = []
        for i in range(len(C)):
            N.append(F.unit(np.cross(C[min(i + 1, len(C) - 1)] - C[max(i - 1, 0)], w)))
        for a, b, m, n in zip(C, C[1:], N, N[1:]):
            for s in (1, -1):
                p = [a + w + m * s * t / 2, a - w + m * s * t / 2, b - w + n * s * t / 2, b + w + n * s * t / 2]
                self.poly(p, "@" + slot, (m + n) * s, normals=[m * s, m * s, n * s, n * s])
                self.poly([a + s * w + m * t / 2, a + s * w - m * t / 2, b + s * w - n * t / 2, b + s * w + n * t / 2], "@" + slot, s * w)
        for p, n, s in ((C[0], N[0], C[0] - C[1]), (C[-1], N[-1], C[-1] - C[-2])):
            self.poly([p + w + n * t / 2, p - w + n * t / 2, p - w - n * t / 2, p + w - n * t / 2], "@" + slot, s)

    def ring(self, o, axis, R, r, slot, n=24, m=8):
        """Torus."""
        o, w = V(*o), F.unit(V(*axis))
        s = F.unit(np.cross(w, V(0, 1, 0) if abs(w[1]) < .9 else V(1, 0, 0)))
        t = np.cross(w, s)
        p = lambda i, j: ((s * math.cos(TAU * i / n) + t * math.sin(TAU * i / n)), TAU * j / m)
        for i in range(n):
            for j in range(m):
                q, ns = [], []
                for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    e, g = p(a, b)
                    k = e * math.cos(g) + w * math.sin(g)
                    q.append(o + e * R + k * r); ns.append(k)
                self.poly(q, "@" + slot, sum(ns), normals=ns)

    def bar(self, x0, x1, y0, y1, z0, z1, slot, b=.004):
        """Tania skrzynka ze ściętymi krawędziami - do rzeczy powtarzanych dziesiątki razy."""
        super(B.M, self).soft_hexa([[[V(x, y, z) for z in (z0, z1)] for y in (y0, y1)] for x in (x0, x1)], "@" + slot, b=b)

    def screw(self, f, u, v, d=0.0, r=.007, slot="stal"):
        F.lathe(self, f.P(u, v, d), f.n, [(r, 0), (r * .9, r * .45), (0, r * .6)], "@" + slot, 10)

    def wheel(self, x, y, z, r, w, rim="stal", tyre="guma", axis=(1, 0, 0)):
        """Kółko z pękatą oponą, środek w (x, y, z)."""
        a = F.unit(V(*axis))
        self.turn(*(V(x, y, z) - a * w / 2), [(r * .5, 0), (r * .86, 0), (r, w * .28), (r, w * .72), (r * .86, w), (r * .5, w)], tyre, 24, tuple(a), soft=False)
        for s in (-1, 1):
            self.turn(x, y, z, [(r * .60, 0), (r * .60, w * .50), (r * .50, w * .56), (r * .24, w * .50), (r * .22, w * .66), (r * .12, w * .72), (0, w * .72)], rim, 18, tuple(a * s))


ALL = {}


def item(fn):
    ALL[fn.__name__] = fn
    return fn


def drop(g, x, y, z, r, slot):
    """Kropla wisząca czubkiem do góry."""
    g.turn(x, y, z, [(0, -r), (r * .7, -r * .72), (r, 0), (r * .62, r * .9), (r * .2, r * 1.8), (0, r * 2.2)], slot, 14, soft=True)


# --- jednorazowe ---
@item
def folia_babelkowa(g):
    """Rolka folii bąbelkowej z odwiniętym końcem."""
    R, L, c = .150, .50, .158
    g.turn(-L / 2, c, 0, [(.052, 0), (R - .016, 0), (R, .016), (R, L - .016), (R - .016, L), (.052, L)], "folia", 40, (1, 0, 0))
    g.turn(-L / 2 - .016, c, 0, [(.040, 0), (.054, 0), (.054, L + .032), (.040, L + .032), (.040, 0)], "karton", 28, (1, 0, 0))
    for s in (-1, 1):                                       # zwoje na czołach
        for i in range(5):
            g.ring((s * (L / 2 + .0005), c, 0), (1, 0, 0), .066 + i * .0165, .0030, "folia_cien", 36, 6)
    path = [V(0, c - R, .02), V(0, .010, .10), V(0, .007, .20), V(0, .008, .30), V(0, .030, .375), V(0, .075, .400)]        # odwinięty koniec
    g.ribbon([V(0, c - R * math.cos(a), R * math.sin(a)) for a in (.95, .6, .3)] + path, (L - .02, 0, 0), .010, "folia", 4)
    d = .038
    for i in range(int(TAU * R / d) - 1):
        t = -2.05 + i * d / R
        for j in range(12):
            x = -L / 2 + .032 + j * d + (d / 2 if i % 2 else 0)
            if x < L / 2 - .02:
                e = V(0, math.cos(t), -math.sin(t))
                g.turn(*(V(x, c, 0) + e * (R - .003)), [(.0155, 0), (.0135, .008), (.007, .0125), (0, .0135)], "folia_cien" if (i * 7 + j * 3) % 11 == 0 else "folia", 8, tuple(e))
    for i in range(6):
        z = .135 + i * .040
        y = .0125 + max(0, z - .30) ** 2 * 4.6
        for j in range(12):
            x = -L / 2 + .040 + j * d + (d / 2 if i % 2 else 0)
            if x < L / 2 - .03:
                g.turn(x, y, z, [(.0155, 0), (.0135, .008), (.007, .0125), (0, .0135)], "folia", 8, (0, 1, -max(0, z - .30) * 6))
    g.wrap((.06 - .13, c, 0), (1, 0, 0), V(0, .62, .78), R + .0145, .26, .17, 0, lying=True)       # obwoluta

@item
def tasma_pakowa(g):
    """Ręczny podajnik taśmy: czerwony korpus, ząbki i język taśmy, który zaraz się przyklei."""
    r = "bl_czerwona"
    c = V(0, .150, -.020)                                    # rolka na osi X
    g.turn(-.030, c[1], c[2], [(.048, 0), (.078, 0), (.080, .003), (.080, .057), (.078, .060), (.048, .060)], "zloto", 36, (1, 0, 0))
    for s in (-1, 1):
        for q in (.056, .064, .072):
            g.ring((s * .0302, c[1], c[2]), (1, 0, 0), q, .0012, "karton", 32, 5)
        g.turn(s * .024, c[1], c[2], [(.046, 0), (.046, .010), (.036, .015), (.014, .015), (.012, .021), (0, .022)], r, 26, (s, 0, 0))
        for i in range(5):
            a = TAU * i / 5; g.turn(s * .0385, c[1] + .026 * math.cos(a), c[2] + .026 * math.sin(a), [(.0065, 0), (.005, .002), (0, .002)], "bl_czarna", 10, (s, 0, 0))
        g.snake([c + V(s * .042, 0, 0), V(s * .042, .150, .055), V(s * .040, .165, .115)], [.013, .015, .013], r, 12)      # widelec
    g.snake([V(0, .122, .050), V(0, .096, .020), V(0, .055, .012), V(0, .020, .000)], [.018, .021, .022, .023], "bl_czarna", 18, flat=1.15)     # rączka
    for i in range(4):
        g.ring((0, .032 + i * .016, .004 + i * .003), (0, 1, .15), .0215, .0032, "guma", 20, 6)
    g.pad(-.046, .046, .108, .134, .030, .066, r, .010); g.turn(-.041, .166, .114, [(0, 0), (.015, 0), (.017, .004), (.017, .078), (.015, .082), (0, .082)], "guma", 20, (1, 0, 0))
    g.soft_hexa([[[V(x, y, z + (y - .185) * .5) for z in (.128, .134)] for y in (.140, .190)] for x in (-.036, .036)], "@stal", b=.002)     # nóż
    for i in range(12):
        x = -.033 + i * .006
        g.poly([V(x - .003, .189, .134), V(x + .003, .189, .134), V(x, .200, .142)], "@stal", V(0, 0, 1)); g.poly([V(x - .003, .189, .131), V(x + .003, .189, .131), V(x, .200, .142)], "@stal", V(0, 0, -1))
    g.ribbon([V(0, .2305, -.018), V(0, .228, .015), V(0, .206, .080), V(0, .185, .126), V(0, .158, .150), V(0, .120, .156), V(0, .104, .172)], (.056, 0, 0), .0022, "zloto")
    g.pad(-.024, .024, 0, .008, -.030, .032, "guma", .004)


@item
def napoj_dzwig(g):
    """Puszka "Dźwig" z hakiem przy zawleczce."""
    R, H = .046, .205
    g.turn(0, 0, 0, [(0, .006), (.026, .004), (.034, 0), (.038, .003), (R, .020), (R, H - .024), (.041, H - .008), (.0385, H - .004), (.0400, H), (.0385, H + .003), (.0360, H + .001), (.0350, H - .006), (0, H - .005)], "zolty", 40)
    g.turn(0, 0, 0, [(.0395, .0045), (.0405, .006), (.036, .001)], "alu", 36); g.turn(0, H - .009, 0, [(.0412, 0), (.0390, .005), (.0408, .009), (.0385, .0125), (.0362, .010), (.0352, .0035), (0, .0042)], "alu", 40)
    g.turn(0, .036, 0, [(R + .0003, 0), (R + .0003, .126)], "bl_czarna", 40)
    for s in (-1, 1): g.wrap((0, .036, 0), (0, 1, 0), (0, 0, s), R + .0008, .126, math.pi * R, 1, (0, .125, 1, .875), 24)
    y = H - .0035
    g.poly([V(.014 * math.cos(a), y + .0006, .017 + .010 * math.sin(a)) for a in (TAU * i / 16 for i in range(16))], "@czarny", V(0, 1, 0))
    g.curve([V(.011 * math.cos(a), y + .004 + .004 * math.sin(a) * -1, -.006 + .017 * math.sin(a)) for a in (TAU * i / 12 for i in range(12))], .0022, "alu", 8, 2, True); g.turn(0, y, .004, [(.006, 0), (.005, .004), (0, .005)], "stal", 12)
    # hak dźwigu na łańcuszku
    p = [V(0, y + .005, -.024), V(.010, y + .004, -.038), V(.026, y - .010, -.044), V(.036, y - .032, -.040)]
    for a, b, i in zip(p, p[1:], range(9)):
        g.tube([a, b], .0016, "stal", 6)
    with g.at((.040, y - .064, -.032), ry=48, k=.55):
        g.ball(0, .052, 0, .013, .013, .013, "bl_czerwona", 14, 9); g.snake([V(0, .046, 0), V(0, .026, 0), V(.022, .008, 0), V(.024, -.018, 0), V(0, -.034, 0), V(-.024, -.018, 0), V(-.026, -.002, 0)], [.007, .009, .011, .012, .012, .009, .004], "bl_czerwona", 12)
    for i in range(9):                                      # zimna rosa
        a = (-1.35, -1.2, 1.25, 1.4, 1.1, -1.05, 1.3, -1.4, 2.0)[i]; g.ball(math.sin(a) * (R + .001), .035 + i * .0155, math.cos(a) * (R + .001), .0028, .0036, .0028, "folia", 8, 5)


@item
def smar_silikonowy(g):
    """Oliwiarka z długim dziobem. Kapie zanim ktoś naciśnie."""
    R = .085
    g.turn(0, 0, 0, [(0, 0), (R - .006, 0), (R + .003, .004), (R + .003, .012), (R, .016), (R, .112), (R + .003, .116), (R + .003, .124), (R - .004, .130), (.070, .152), (.040, .170), (.026, .176), (.026, .196), (.022, .200), (0, .200)], "bl_czerwona", 40)
    g.wrap((0, .022, 0), (0, 1, 0), (0, 0, 1), R + .0008, .086, .150, 2)
    g.turn(0, .192, 0, [(.030, 0), (.031, .003), (.031, .018), (.028, .022), (0, .022)], "zloto", 28)
    for i in range(16):
        a = TAU * i / 16; g.tube([V(.031 * math.cos(a), .196, .031 * math.sin(a)), V(.031 * math.cos(a), .210, .031 * math.sin(a))], .0014, "zloto", 6)
    g.snake([V(0, .205, 0), V(.012, .235, 0), V(.060, .275, 0), V(.125, .318, 0), V(.165, .328, 0)], [.014, .012, .009, .006, .0045], "zloto", 14)
    g.turn(.160, .328, 0, [(.0075, 0), (.0075, .010), (.005, .013), (0, .013)], "bl_czerwona", 14, (1, .1, 0))
    g.snake([V(.176, .329, 0), V(.184, .324, 0), V(.186, .312, 0)], [.0035, .0045, .005], "smar", 10); drop(g, .187, .288, 0, .0085, "smar")
    g.snake([V(-R + .010, .120, 0), V(-R - .030, .128, 0), V(-R - .052, .095, 0), V(-R - .040, .048, 0), V(-R + .004, .032, 0)], [.010, .010, .011, .010, .010], "bl_czerwona", 12)
    g.snake([V(-.018, .205, 0), V(-.050, .190, 0), V(-.088, .168, 0), V(-.112, .160, 0)], [.006, .006, .007, .010], "zloto", 12)        # spust pompki
    for a, l in ((1.12, .05), (1.42, .085), (-1.25, .065)):              # zacieki
        e = V(math.sin(a), 0, math.cos(a)); g.snake([e * .070 + V(0, .150, 0), e * (R + .002) + V(0, .126, 0), e * (R + .003) + V(0, .122 - l, 0)], [.007, .008, .0095], "smar", 10)


def plama(g, k=1.0, y=0.0, seed=3):
    r = random.Random(seed); n = 72
    ph = [r.uniform(0, TAU) for _ in range(4)]
    w = lambda a: 1 + .10 * math.sin(3 * a + ph[0]) + .08 * math.sin(5 * a + ph[1]) + .05 * math.sin(8 * a + ph[2])
    lv = [(.700, 0), (.690, .010), (.660, .016), (.60, .018), (.30, .017), (0, .017)]
    P = lambda i, j: V(lv[j][0] * w(TAU * i / n) * math.cos(TAU * i / n) * k, y + lv[j][1] * k, lv[j][0] * w(TAU * i / n) * math.sin(TAU * i / n) * k)
    nr = [V(.9, .43, 0), V(.7, .7, 0), V(.25, .97, 0), V(0, 1, 0), V(0, 1, 0), V(0, 1, 0)]
    for i in range(n):
        for j in range(len(lv) - 1):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            m = [V(nr[b][0] * math.cos(TAU * a / n), nr[b][1], nr[b][0] * math.sin(TAU * a / n)) for a, b in q]
            g.poly([P(*x) for x in q], "@smar", V(0, 1, 0), normals=m)


@item
def smar_plama(g):
    """Rozlany smar: to, po czym wszystko jedzie."""
    plama(g)
    for x, z, q in ((.84, .20, .055), (-.70, .56, .070), (.30, -.82, .045), (-.86, -.18, .035), (.62, .66, .030)):
        g.ball(x, .002, z, q, .014, q * .9, "smar", 18, 8)
    for x, z, q in ((.20, .12, .060), (-.25, -.15, .040), (.05, -.34, .028), (-.10, .30, .034)):       # bąble
        g.ball(x, .012, z, q, q * .55, q, "smar", 16, 9)


def donut(g, x, y, z, glaze, seed, sprinkle=True, R=.040, r=.0215):
    rn = random.Random(seed)
    g.ring((x, y + r, z), (0, 1, 0), R, r, "ciasto", 28, 12)
    for i in range(36):                                      # polewa z falistym brzegiem
        a, b = TAU * i / 36, TAU * (i + 1) / 36
        def P(t, k):
            lo = -.05 + .22 * math.sin(5 * t + seed) + .10 * math.sin(9 * t)
            q = lo + (math.pi - 2 * lo) * k / 7 if k < 7 else math.pi - lo
            rr = r + .0032 * math.sin(math.pi * min(max(k / 7, .0), 1)) ** .3 if 0 < k < 7 else r - .0005
            e = V(math.cos(t), 0, math.sin(t)); m = e * math.cos(q) + V(0, math.sin(q), 0)
            return V(x, y + r, z) + e * R + m * rr, m
        for k in range(7):
            c = [P(a, k), P(b, k), P(b, k + 1), P(a, k + 1)]; g.poly([p for p, _ in c], "@" + glaze, sum(m for _, m in c), normals=[m for _, m in c])
    if sprinkle:
        cs = ["bl_niebieska", "zolty", "bl_biala", "bl_zielona", "bl_czerwona"]
        for i in range(16):
            t, q = rn.uniform(0, TAU), rn.uniform(.75, 2.4); e = V(math.cos(t), 0, math.sin(t)); m = e * math.cos(q) + V(0, math.sin(q), 0)
            c = V(x, y + r, z) + e * R + m * (r + .0036); u = rn.uniform(0, TAU); d = F.unit(np.cross(m, V(math.cos(u), .3, math.sin(u)))) * .0042
            g.tube([c - d, c + d], .0014, cs[i % 5], 6)


@item
def paczki(g):
    """Otwarte pudełko: sześć sztuk, jedna już nadgryziona."""
    W, D, H, s = .170, .120, .062, "lukier"
    g.pad(-W, W, 0, .008, -D, D, s, .003); g.pad(-W + .006, W - .006, .008, .0095, -D + .006, D - .006, "papier", .0005)
    for a, b, c, d in ((-W, W, D - .006, D), (-W, W, -D, -D + .006), (-W, -W + .006, -D, D), (W - .006, W, -D, D)):
        g.pad(a, b, .002, H, c, d, s, .0025)
    with g.at((0, H - .003, -D + .003), rx=-20):              # wieko
        g.pad(-W, W, 0, 2 * D, -.006, 0, s, .0025); g.tag(g.front(.0002), 0, D, .22, 3, .001)
        for q in (-1, 1):
            g.pad(*sorted((q * W, q * (W - .006))), .004, 2 * D - .004, 0, .040, s, .0025)
        g.pad(-W, W, 2 * D - .006, 2 * D, 0, .046, s, .0025)
        g.tag(g.front(-.0062, 0, True), 0, D, .24, 3, .001)
    gl = [("lukier", 1), ("czeko", 1), ("bl_biala", 1), ("zolty", 1), ("lukier", 0), ("czeko", 0)]
    for i, (c, sp) in enumerate(gl):
        x, z = -.108 + (i % 3) * .108, -.053 + (i // 3) * .108
        with g.at((x, .009 + (.006 if i == 4 else 0), z), rx=(0, 4, -3, 5, 9, -4)[i], ry=i * 37):
            if i == 4:
                n0 = {m: len(v) for m, v in g.mat.items()}
                donut(g, 0, 0, 0, c, i, True)
                for m, v in g.mat.items():                     # ugryziony kawałek
                    q0 = n0.get(m, 0); tr = [v[j:j + 3] for j in range(q0, len(v), 3)]
                    v[q0:] = [p for t in tr if np.linalg.norm(sum(np.array(p[:3]) for p in t) / 3 - V(.058, .02, 0)) > .034 for p in t]
                for a in (-.62, .62):
                    e = V(math.cos(a), 0, math.sin(a)); g.turn(*(e * .040 + V(0, .0215, 0)), [(.0205, 0), (.017, -.006), (0, -.009)], "tk_krem", 18, tuple(np.cross(e, V(0, 1, 0)) * (1 if a > 0 else -1) * -1))
            else:
                donut(g, 0, 0, 0, c, i, bool(sp))
                if not sp:
                    g.curve([V(-.055 + j * .011, .0465 - .012 * abs(j % 2), (-1) ** j * .035) for j in range(11)], .0016, "lukier" if c == "czeko" else "czeko", 6, 3)
    g.pad(-.05, .05, H - .012, H + .006, D - .004, D + .002, s, .0025); g.tag(g.front(D + .0002), 0, .030, .085, 3, .001)


@item
def suchy_lod(g):
    """Worek suchego lodu. Bryłki parują, metka ostrzega."""
    n = 40
    def rg(y, w, d, sq=.55, wob=.0, ph=0.0):
        out = []
        for i in range(n):
            a = TAU * i / n; c, s = math.cos(a), math.sin(a)
            k = 1 + wob * math.sin(7 * a + ph) + wob * .7 * math.sin(4 * a + 1)
            out.append(V(math.copysign(abs(c) ** sq, c) * w * k, y, math.copysign(abs(s) ** sq, s) * d * k))
        return out
    lv = [rg(0, .125, .080, .5), rg(.012, .145, .098, .5), rg(.07, .162, .118, .55, .010), rg(.17, .160, .116, .6, .014, 1), rg(.27, .148, .104, .65, .020, 2), rg(.34, .142, .098, .7, .035, 3), rg(.375, .154, .110, .75, .045, 3.4), rg(.372, .164, .120, .75, .045, 3.4), rg(.335, .160, .114, .75, .045, 3.6)]
    ins = [rg(.374, .150, .106, .75, .045, 3.4), rg(.33, .132, .090, .7, .03, 3), rg(.29, .125, .084, .7)]
    def skin(L, slot, sg):
        N = [[F.unit(np.cross(L[i][(j + 1) % n] - L[i][j - 1], L[min(i + 1, len(L) - 1)][j] - L[max(i - 1, 0)][j])) for j in range(n)] for i in range(len(L))]
        for i in range(len(L)):
            for j in range(n):
                if i < 6 and np.dot(N[i][j], V(L[i][j][0], 0, L[i][j][2])) * sg < 0: N[i][j] = -N[i][j]
                if i >= 6: N[i][j] = F.unit(V(L[i][j][0], .06, L[i][j][2]))
        for i in range(len(L) - 1):
            for j in range(n):
                k = (j + 1) % n; m = [N[i][j], N[i][k], N[i + 1][k], N[i + 1][j]]; g.poly([L[i][j], L[i][k], L[i + 1][k], L[i + 1][j]], "@" + slot, sum(m), normals=m)
    skin(lv, "bl_biala", 1); skin(ins, "szron", -1); g.poly(lv[0], "@bl_biala", V(0, -1, 0)); g.poly(ins[-1], "@szron", V(0, 1, 0))
    r = random.Random(5)
    for i in range(13):
        a = i * 2.4; q = .105 * math.sqrt((i + .5) / 13); s = r.uniform(.034, .048)
        with g.at((q * 1.15 * math.cos(a), .325 + .055 * (1 - q / .11) + r.uniform(0, .015), q * .8 * math.sin(a)), r.uniform(-40, 40), r.uniform(0, 90), r.uniform(-40, 40)):
            g.pad(-s, s, -s * .7, s * .7, -s * .8, s * .8, "lod" if i % 3 else "szron", .010)
    f = g.front(.126); g.pad(-.104, .104, .100, .242, .108, .1255, "bl_niebieska", .008); g.tag(f, 0, .171, .198, 4, .0008)
    for s in (-1, 1):                                        # uszy z grubej taśmy
        g.curve([V(-.05, .345, s * .112), V(-.055, .44, s * .100), V(0, .475, s * .092), V(.055, .44, s * .100), V(.05, .345, s * .112)], .0075, "bl_niebieska", 10)
        for x in (-.05, .05): g.pad(x - .018, x + .018, .325, .365, *sorted((s * .098, s * .122)), "bl_niebieska", .006)


@item
def kaczka_wabik(g):
    """Gumowa kaczka z głośnikiem w brzuchu i kluczykiem w grzbiecie."""
    y, o = "zolty", "pomaranczowy"
    g.loft([(V(0, 0, -.005), V(.055, 0, 0), V(0, 0, .065)), (V(0, .006, -.005), V(.078, 0, 0), V(0, 0, .092)), (V(0, .045, -.005), V(.098, 0, 0), V(0, .008, .118)), (V(0, .085, -.008), V(.092, 0, 0), V(0, .012, .112)), (V(0, .118, -.008), V(.068, 0, 0), V(0, .012, .080)), (V(0, .138, .006), V(.040, 0, 0), V(0, .006, .046)), (V(0, .146, .012), V(.006, 0, 0), V(0, 0, .006))], y, 32)
    g.loft([(V(0, .080, -.085), V(.052, 0, 0), V(0, .030, .010)), (V(0, .108, -.120), V(.036, 0, 0), V(0, .020, .012)), (V(0, .142, -.146), V(.016, 0, 0), V(0, .008, .010)), (V(0, .156, -.150), V(.002, 0, 0), V(0, .001, .001))], y, 20)        # kuper
    g.ball(0, .190, .030, .070, .067, .068, y, 32, 18)
    for s in (-1, 1):
        g.loft([(V(s * .086, .080, .050), V(.010, 0, 0), V(0, .014, 0)), (V(s * .102, .078, .025), V(.017, 0, 0), V(0, .034, 0)), (V(s * .104, .084, -.030), V(.016, 0, 0), V(0, .034, 0)), (V(s * .100, .106, -.075), V(.010, 0, 0), V(0, .016, 0)), (V(s * .102, .124, -.092), V(.001, 0, 0), V(0, .002, 0))], y, 18)       # skrzydła
        g.ball(s * .030, .208, .086, .017, .020, .010, "bl_biala", 18, 10); g.ball(s * .027, .206, .0935, .0085, .011, .006, "czarny", 14, 8); g.ball(s * .0245, .211, .0985, .003, .003, .002, "bl_biala", 8, 5)
        g.snake([V(s * .046, .235, .078), V(s * .030, .238, .088), V(s * .014, .228, .094)], [.0035, .005, .004], "czeko", 8)              # brwi: ktoś tu ma plan
    g.loft([(V(0, .180, .086), V(.030, 0, 0), V(0, .012, 0)), (V(0, .181, .105), V(.034, 0, 0), V(0, .010, 0)), (V(0, .186, .124), V(.027, 0, 0), V(0, .006, 0)), (V(0, .189, .132), V(.010, 0, 0), V(0, .002, 0))], o, 22)       # dziób
    g.loft([(V(0, .168, .086), V(.024, 0, 0), V(0, .008, 0)), (V(0, .163, .104), V(.024, 0, 0), V(0, .006, 0)), (V(0, .160, .116), V(.010, 0, 0), V(0, .002, 0))], o, 20)
    g.snake([V(0, .250, .020), V(0, .268, .012), V(.004, .272, -.006)], [.009, .008, .004], y, 10); g.snake([V(.004, .250, .018), V(.016, .264, .012), V(.026, .262, .000)], [.007, .006, .003], y, 10)
    g.turn(0, .066, .106, [(.040, 0), (.040, .010), (.036, .013), (.031, .012), (.030, .008), (0, .007)], "bl_czarna", 30, (0, .16, 1))       # głośnik
    for i in range(5):
        for j in range(5):
            u, v = (i - 2) * .011, (j - 2) * .011
            if u * u + v * v < .0007: g.ball(u, .067 + v, .1145 - v * .16, .0032, .0032, .002, "stal", 8, 5)
    g.turn(0, .125, -.045, [(.009, 0), (.007, .004), (.0055, .006), (.0055, .038)], "zloto", 12, (0, 1, -.35))
    with g.at((0, .172, -.062), rx=-19):                     # kluczyk
        for s in (-1, 1): g.ring((s * .017, .008, 0), (0, 0, 1), .0125, .0048, "zloto", 18, 8)
        g.ball(0, .004, 0, .009, .008, .006, "zloto", 12, 8)


NOTE, NOTE_L = (0, .215, 1, .785), .150


def note(g, P, N, n=14):
    """Banknot na krzywej powierzchni: P(t) = linia przez środek, N(t) = normalna; długość wzdłuż X."""
    for i in range(n):
        a, b = i / n, (i + 1) / n
        uv = [((2 + NOTE[0]) / 4, (1 + NOTE[3] - (NOTE[3] - NOTE[1]) * a) / 4), ((2 + NOTE[2]) / 4, (1 + NOTE[3] - (NOTE[3] - NOTE[1]) * a) / 4), ((2 + NOTE[2]) / 4, (1 + NOTE[3] - (NOTE[3] - NOTE[1]) * b) / 4), ((2 + NOTE[0]) / 4, (1 + NOTE[3] - (NOTE[3] - NOTE[1]) * b) / 4)]
        X = V(NOTE_L / 2, 0, 0)
        for s in (1, -1):
            o = (N(a) + N(b)) * .5 * s * .0003
            g.poly([P(a) - X + o, P(a) + X + o, P(b) + X + o, P(b) - X + o], "@sprzet", (N(a) + N(b)) * s, uv2=uv, normals=[N(a) * s, N(a) * s, N(b) * s, N(b) * s])


@item
def falszywe_banknoty(g):
    """Rulon stuzłotówek. Kanapa w koronie nie wzbudza podejrzeń."""
    R, L, y = .042, NOTE_L, .043
    p = "bl_zielona"
    g.turn(-L / 2, y, 0, [(.008, .002), (R - .001, 0), (R, .001), (R, L - .001), (R - .001, L), (.008, L - .002)], "pistacja", 36, (1, 0, 0))
    for s in (-1, 1):
        sp = [V(s * (L / 2 + .0002), y + (.009 + .0315 * t / 34) * math.cos(t * .62), (.009 + .0315 * t / 34) * math.sin(t * .62)) for t in range(35)]
        g.curve(sp, .0012, p, 5, 2)
        g.poly([V(s * (L / 2 - .0015), y + .009 * math.cos(TAU * i / 14), .009 * math.sin(TAU * i / 14)) for i in range(14)], "@czarny", V(s, 0, 0))
    h = L * .57
    an = lambda t: 1.85 - t * h / R                         # od przodu ku górze
    note(g, lambda t: V(0, y + math.cos(an(t)) * (R + .001), math.sin(an(t)) * (R + .001)), lambda t: V(0, math.cos(an(t)), math.sin(an(t))))
    for q in (-.018, .022):                                  # gumki recepturki
        g.ring((q, y, 0), (1, .06, .03), R + .0028, .0032, "bl_czerwona", 36, 8)


@item
def banknot(g):
    """Jeden banknot w locie."""
    h = NOTE_L * .57
    note(g, lambda t: V(0, .003 + .014 * math.sin(math.pi * t) + .03 * max(0, t - .7), h / 2 - t * h), lambda t: F.unit(V(0, 1, .5 * math.cos(math.pi * t))))


# --- na kilka użyć ---
@item
def klej_kropelka(g):
    """Kropelka XXL: butelka, dziób, wieczna kropla i plaster na poprzednim użytkowniku."""
    y = "zolty"
    lv = [(0, .050, .030), (.006, .060, .038), (.030, .064, .042), (.110, .066, .044), (.165, .064, .042), (.190, .054, .036), (.206, .034, .028), (.212, .026, .026)]
    g.loft([(V(0, h, 0), V(a, 0, 0), V(0, 0, b)) for h, a, b in lv], y, 36)
    g.turn(0, .210, 0, [(.027, 0), (.027, .012), (.024, .015), (.024, .030), (.020, .034), (.013, .062), (.008, .092), (.0055, .108), (.0035, .110), (0, .110)], "bl_czerwona", 26)
    for i in range(14):
        a = TAU * i / 14; g.tube([V(.0245 * math.cos(a), .226, .0245 * math.sin(a)), V(.0245 * math.cos(a), .238, .0245 * math.sin(a))], .0016, "bl_czerwona", 6)
    n = 18                                                  # etykieta na owalu
    P = lambda a, h: V(.0668 * math.sin(a), h, .0448 * math.cos(a))
    for i in range(n):
        a, b = (-1.05 + 2.1 * j / n for j in (i, i + 1)); m = [F.unit(V(math.sin(q) / .066, 0, math.cos(q) / .044)) for q in (a, b)]
        T = lambda j, t: ((1 + .02 + .96 * j / n) / 4, (1 + .82 - .64 * t) / 4)
        g.poly([P(a, .052), P(b, .052), P(b, .142), P(a, .142)], "@sprzet", m[0] + m[1], uv2=[T(i, 0), T(i + 1, 0), T(i + 1, 1), T(i, 1)], normals=[m[0], m[1], m[1], m[0]])
    w = "folia"
    g.snake([V(.003, .316, 0), V(.010, .322, .002), V(.017, .312, .004), V(.019, .292, .005)], [.0045, .006, .006, .005], w, 10); drop(g, .020, .272, .005, .009, w)
    g.snake([V(-.020, .222, .018), V(-.035, .200, .033), V(-.045, .165, .038), V(-.047, .120, .040)], [.004, .005, .005, .007], w, 10)
    with g.at((.030, .162, .0395), rz=-24, ry=22, rx=-6):      # plaster po poprzednim użytkowniku
        g.pad(-.030, .030, -.011, .011, 0, .003, "skora_twarz", .0014); g.pad(-.010, .010, -.009, .009, .002, .0045, "papier", .001)
        for s in (-1, 1):
            for i in range(4): g.ball(s * (.016 + (i % 2) * .007), -.004 + (i // 2) * .008, .003, .0012, .0012, .0008, "czeko", 6, 4)


@item
def materac(g):
    """Dmuchany materac kaskaderski: 2 x 2 m, tarcza i zero gwarancji."""
    a, b = "bl_niebieska", "zolty"
    for i in range(5):                                      # dolne komory
        z = -.80 + i * .40
        g.pad(-1.0, 1.0, .0, .30, z - .205, z + .205, a, .125, .02)
    for i in range(5):                                      # górne komory w poprzek
        x = -.78 + i * .39
        g.pad(x - .20, x + .20, .25, .52, -.96, .96, b if i % 2 else a, .115, .028)
    for s in (-1, 1):                                       # burty
        g.snake([V(s * .97, .52, -.90), V(s * .99, .535, 0), V(s * .97, .52, .90)], [.105] * 3, "bl_czerwona", 20)
        g.snake([V(-.90, .52, s * .97), V(0, .535, s * .99), V(.90, .52, s * .97)], [.105] * 3, "bl_czerwona", 20)
    for x in (-1, 1):
        for z in (-1, 1): g.ball(x * .955, .53, z * .955, .125, .125, .125, "bl_czerwona", 20, 12)
    for i in range(3):                                      # tarcza z materiału, układa się na komorach
        q = (.62, .42, .20)[i]; g.turn(0, .553 + i * .005, 0, [(q, -.016), (q - .015, .0), (0, .002)], ("bl_czerwona", "bl_biala", "bl_czerwona")[i], 48)
    g.pad(-.30, .30, .040, .280, .985, 1.040, "bl_czerwona", .012); g.tag(g.front(1.0405), 0, .160, .33, 8)
    for s in (-1, 1):
        for x in (-.62, .62):                               # uchwyty
            g.snake([V(x - .11, .18, s * 1.01), V(x - .07, .20, s * 1.055), V(x + .07, .20, s * 1.055), V(x + .11, .18, s * 1.01)], [.016] * 4, "bl_czarna", 12)
            for q in (-.115, .115): g.pad(x + q - .035, x + q + .035, .145, .215, *sorted((s * .995, s * 1.022)), "bl_czarna", .010)
    g.turn(1.0, .15, -.45, [(.055, 0), (.055, .020), (.040, .026), (.040, .045), (.045, .047), (.045, .062), (.030, .068), (0, .068)], "bl_biala", 26, (1, 0, 0))        # zawór
    g.curve([V(1.045, .10, -.45), V(1.075, .06, -.42), V(1.06, .02, -.36)], .005, "bl_biala", 8); g.turn(1.06, .012, -.33, [(.036, 0), (.036, .012), (.028, .018), (0, .018)], "bl_biala", 20)
    with g.at((-.62, .555, .55), ry=24, rx=-90):              # łata
        for r in (0, 90):
            with g.at((0, 0, 0), rz=r + 45): g.pad(-.085, .085, -.028, .028, -.002, .006, "tasma", .003)


@item
def materac_zlozony(g):
    """Ten sam materac bez powietrza: rulon w pasach i pompka nożna."""
    R, y = .155, .156
    g.turn(-.40, y, 0, [(0, .02), (.05, .012), (R - .03, 0), (R, .03), (R + .004, .20), (R - .010, .40), (R + .004, .60), (R, .77), (R - .03, .80), (.05, .788), (0, .78)], "bl_niebieska", 36, (1, 0, 0))
    for s in (-1, 1):
        g.curve([V(s * .402, y + (.03 + .108 * t / 26) * math.cos(t * .72), (.03 + .108 * t / 26) * math.sin(t * .72)) for t in range(27)], .007, "zolty", 8, 2)
    for x in (-.22, .22):
        g.ribbon([V(x, y + (R + .008) * math.cos(TAU * i / 16), (R + .008) * math.sin(TAU * i / 16)) for i in range(16)], (.045, 0, 0), .008, "bl_czarna", 3, True)
        g.pad(x - .032, x + .032, y + .02, y + .075, R + .002, R + .020, "stal", .006); g.pad(x - .018, x + .018, y + .033, y + .062, R + .012, R + .0225, "bl_czarna", .003)
    g.snake([V(-.20, y + R + .012, 0), V(-.10, y + R + .055, 0), V(.10, y + R + .055, 0), V(.20, y + R + .012, 0)], [.012, .016, .016, .012], "bl_czarna", 12)
    g.wrap((-.11, y, 0), (1, 0, 0), (0, .55, 1), R + .0045, .22, .147, 8, lying=True)
    z = .30                                                  # pompka żabka
    g.pad(-.10, .10, 0, .016, z - .075, z + .075, "bl_czarna", .006)
    for i in range(4): g.turn(-.02, .014 + i * .016, z, [(.050, 0), (.062, .008), (.050, .016)], "bl_czerwona", 28)
    with g.at((-.095, .016, z), rz=22): g.pad(0, .175, .032, .048, -.058, .058, "bl_czarna", .006); [g.pad(.03 + i * .03, .042 + i * .03, .046, .053, -.045, .045, "guma", .003) for i in range(4)]
    g.curve([V(.05, .03, z), V(.14, .03, z + .02), V(.24, .015, z - .03), V(.31, .02, z - .12), V(.30, .06, R - .005)], .010, "guma", 10)


@item
def rakieta(g):
    """Rakieta na przyssawkach. Kierunek lotu: przód (+Z), mniej więcej."""
    y, r = .185, "bl_czerwona"
    g.turn(0, y, -.25, [(.052, 0), (.074, .006), (.080, .02), (.082, .14), (.080, .33), (.072, .40), (.062, .43)], "bl_biala", 36, (0, 0, 1), soft=False)
    g.turn(0, y, .160, [(.079, 0), (.077, .021), (.060, .06), (.040, .11), (.018, .148), (.006, .160), (0, .162)], r, 36, (0, 0, 1), soft=True)
    g.ball(0, y, .333, .015, .015, .015, "zolty", 14, 9)
    for z in (-.225, .150): g.turn(0, y, z, [(.080, 0), (.086, .003), (.086, .021), (.078, .024)], r, 36, (0, 0, 1))
    for i in range(12):
        a = TAU * i / 12; e = V(math.cos(a), math.sin(a), 0); g.turn(*(V(0, y, -.2135) + e * .085), [(.0045, 0), (.003, .003), (0, .003)], "stal", 8, tuple(e))
    g.turn(0, y, -.25, [(.048, .01), (.040, -.010), (.036, -.026), (.050, -.055), (.062, -.078), (.056, -.078), (.030, -.034), (0, -.030)], "bl_czarna", 30, (0, 0, 1))       # dysza
    for i in range(4):                                      # stateczniki
        a = TAU * i / 4 + TAU / 8; e = V(math.cos(a), math.sin(a), 0); t = V(-math.sin(a), math.cos(a), 0) * .008; o = V(0, y, 0)
        p = [(.072, -.09), (.130, -.17), (.172, -.27), (.150, -.285), (.074, -.225)]
        for s in (-1, 1): g.poly([o + e * q + V(0, 0, z) + t * s for q, z in p], "@" + r, t * s)
        g.tube([o + e * q + V(0, 0, z) for q, z in p], .0072, r, 8, .012)
    f = Facade(g, V(.0, y, 0), V(1, 0, 0), 1, 0, 1, "@stal")
    n = 12                                                  # napis wzdłuż burt
    for s in (-1, 1):
        for i in range(n):
            q = lambda j: (-.62 + 1.24 * j / n); P = lambda j, zz: V(s * .0830 * math.cos(q(j)), y + .0830 * math.sin(q(j)), zz); m = lambda j: V(s * math.cos(q(j)), math.sin(q(j)), 0)
            z0, z1 = (.050, -.105) if s > 0 else (-.105, .050); T = lambda u, j: ((3 + (.02 + .96 * u)) / 4, (1 + .82 - .64 * j / n) / 4)
            g.poly([P(i, z0), P(i, z1), P(i + 1, z1), P(i + 1, z0)], "@sprzet", m(i) + m(i + 1), uv2=[T(0, i), T(1, i), T(1, i + 1), T(0, i + 1)], normals=[m(i), m(i), m(i + 1), m(i + 1)])
    g.turn(0, y + .080, .110, [(.026, -.012), (.026, .004), (.022, .009), (.017, .008), (.016, .004), (0, .009)], "zolty", 24); g.ball(0, y + .083, .110, .0155, .006, .0155, "bl_niebieska", 18, 9)      # bulaj
    for z in (-.12, .10):                                   # siodełka z przyssawkami
        g.pad(-.045, .045, .062, .112, z - .024, z + .024, "bl_czarna", .010)
        g.turn(0, 0, z, [(.066, 0), (.068, .004), (.050, .018), (.026, .036), (.022, .046), (.030, .052), (.030, .066), (0, .066)], "bl_czerwona" if z > 0 else "bl_czerwona", 30)
        g.ribbon([V(.088 * math.cos(a), y + .088 * math.sin(a), z) for a in (TAU * i / 16 for i in range(16))], (0, 0, .034), .006, "sk_braz", 3, True)
        g.pad(.082, .100, y + .01, y + .046, z - .022, z + .022, "zloto", .004)
    g.curve([V(0, y, -.285), V(.01, y - .01, -.35), V(.05, y - .05, -.38), V(.10, y - .085, -.36), V(.13, y - .125, -.38)], .0052, "sznur", 8); g.ball(.133, y - .131, -.382, .011, .011, .011, "pomaranczowy", 12, 8); g.ball(.136, y - .137, -.384, .007, .007, .007, "swiatlo", 10, 7)


@item
def megafon(g):
    """Megafon szefa. Tubą do przodu."""
    y = .185
    g.turn(0, y, -.13, [(.0, 0), (.030, .0), (.036, .006), (.038, .05), (.040, .09), (.052, .15), (.076, .215), (.110, .270), (.132, .295), (.137, .305), (.133, .312), (.122, .300), (.098, .268), (.066, .212), (.040, .160), (0, .155)], "bl_biala", 44, (0, 0, 1))
    g.turn(0, y, .165, [(.128, -.012), (.142, -.006), (.147, .006), (.142, .018), (.130, .014)], "bl_czerwona", 44, (0, 0, 1)); g.turn(0, y, .03, [(0, 0), (.028, 0), (.030, .02), (.022, .045), (0, .052)], "bl_czerwona", 24, (0, 0, 1))
    g.turn(0, y, -.150, [(0, 0), (.044, 0), (.050, .006), (.052, .034), (.046, .074), (.041, .078)], "bl_czerwona", 36, (0, 0, 1)); g.turn(0, y, -.152, [(.034, .003), (.034, .0), (.028, -.004), (0, -.003)], "bl_czarna", 26, (0, 0, 1))
    for i in range(3): g.pad(-.022, .022, y - .013 + i * .011, y - .008 + i * .011, -.159, -.154, "stal", .002)
    g.snake([V(0, y - .036, -.090), V(0, y - .085, -.088), V(0, y - .135, -.100), V(0, .017, -.106)], [.019, .021, .021, .024], "bl_czarna", 18, flat=1.2)
    g.pad(-.028, .028, 0, .016, -.140, -.070, "bl_czarna", .007); g.pad(-.009, .009, y - .085, y - .045, -.072, -.055, "zolty", .005)
    g.curve([V(0, y - .040, -.046), V(0, y - .075, -.036), V(0, y - .108, -.060)], .0042, "bl_czarna", 8)
    g.turn(.040, y + .016, -.095, [(.013, 0), (.013, .010), (.010, .013), (0, .013)], "zolty", 16, (1, .4, 0)); g.turn(-.040, y + .016, -.095, [(.009, 0), (.009, .008), (0, .009)], "bl_zielona", 14, (-1, .4, 0))
    g.curve([V(.0, y - .038, .02), V(.055, y - .10, .02), V(.085, .06, -.02), V(.075, .010, -.08), V(.040, .010, -.14), V(.012, y - .12, -.150), V(0, y - .040, -.140)], .0048, "bl_czarna", 8)
    # wzorek: pasy na tubie
    g.turn(0, y, -.13, [(.0775, .214), (.0938, .2405), (.0945, .2395), (.0790, .213)], "bl_czerwona", 44, (0, 0, 1))


@item
def aparat_przed_po(g):
    """Aparat natychmiastowy. Dowód rzeczowy wysuwa się sam."""
    w = "tk_krem"; w = "ceramika"
    g.pad(-.090, .090, 0, .066, -.050, .058, w, .014); g.pad(-.090, .090, .054, .150, -.050, .040, w, .020); g.pad(-.080, .080, .142, .160, -.040, .028, "bl_czarna", .008)
    f = g.front(.041)
    for i, c in enumerate(("bl_czerwona", "pomaranczowy", "zolty", "turkus")): g.pad(-.022 + i * .011, -.011 + i * .011, .058, .1505, .0395, .0425, c, .001)
    g.turn(0, .096, .034, [(.048, 0), (.048, .016), (.043, .020), (.040, .020), (.038, .040), (.034, .043), (.029, .040), (.026, .030), (0, .028)], "bl_czarna", 36, (0, 0, 1)); g.ball(0, .096, .058, .0255, .0255, .010, "bl_niebieska", 24, 10); g.ball(-.008, .104, .066, .0065, .0065, .003, "bl_biala", 10, 6)
    g.ring((0, .096, .054), (0, 0, 1), .0415, .0028, "stal", 32, 6)
    g.pad(-.080, -.034, .118, .148, .034, .052, "stal", .006); g.pad(-.075, -.039, .123, .143, .050, .0545, "swiatlo", .003)        # lampa
    g.pad(.040, .076, .120, .146, .034, .050, "bl_czarna", .006); g.pad(.046, .070, .125, .141, .048, .0512, "ekran", .002)            # wizjer
    g.turn(.062, .100, .038, [(.012, 0), (.012, .010), (.009, .013), (0, .013)], "bl_czerwona", 18, (0, 0, 1)); g.turn(-.062, .158, -.005, [(.013, 0), (.013, .008), (.010, .011), (0, .011)], "bl_czerwona", 18)
    g.pad(-.070, .070, .020, .030, .054, .0595, "czarny", .002)                                                                        # szczelina
    with g.at((0, .0235, .052), rx=-78):                      # zdjęcie: stół cały / stół w kawałkach
        g.pad(-.056, .056, -.118, 0, 0, .0022, "papier", .001); q = g.front(.0024); g.poly([q.P(a, b, 0) for a, b in ((-.049, -.095), (.049, -.095), (.049, -.008), (-.049, -.008))], "@bl_blekit", q.n)
        F.rb(q, -.049, .049, -.095, -.074, 0, .0006, "@drewno_jasne", .0002); F.rb(q, -.0008, .0008, -.095, -.008, .0006, .0014, "@bl_biala", .0002)
        F.rb(q, -.043, -.007, -.050, -.044, 0, .0012, "@sk_braz", .0003); [F.rb(q, x, x + .004, -.082, -.049, 0, .0012, "@sk_braz", .0003) for x in (-.040, -.014)]
        g.tube([q.P(.008, -.078, .001), q.P(.026, -.066, .001)], .0022, "sk_braz", 6); g.tube([q.P(.024, -.080, .001), q.P(.042, -.058, .001)], .0022, "sk_braz", 6); g.tube([q.P(.014, -.050, .001), q.P(.030, -.040, .001)], .0018, "sk_braz", 6)
    for s in (-1, 1): g.turn(s * .088, .120, -.010, [(.009, 0), (.009, .006), (.006, .009), (0, .009)], "stal", 14, (s, 0, 0))
    g.ribbon([V(.096, .118, -.010), V(.125, .085, -.015), V(.130, .025, -.040), V(.105, .006, -.090), V(0, .0045, -.115), V(-.105, .006, -.090), V(-.130, .025, -.040), V(-.125, .085, -.015), V(-.096, .118, -.010)], (0, .004, .018), .003, "sk_braz", 5)
    b = g.front(-.051, 0, True); g.tag(b, 0, .092, .110, 14, .001); g.pad(-.066, .066, .010, .042, -.056, -.048, "bl_czarna", .004)


# --- na stałe ---
@item
def rekawice(g):
    """Rękawice z gumą, para. Stoją, bo guma już nie puszcza."""
    k, o = "tk_szary", "pomaranczowy"
    for s in (-1, 1):
        with g.at((s * .078, 0, 0), ry=s * -9, rz=s * -4):
            g.loft([(V(0, h, 0), V(a, 0, 0), V(0, 0, b)) for h, a, b in ((0, .046, .030), (.006, .050, .034), (.020, .050, .034), (.026, .046, .030), (.060, .042, .027), (.085, .044, .027))], "bl_czarna", 28)      # ściągacz
            for i in range(5): g.ring((0, .032 + i * .010, 0), (0, 1, 0), .0405, .0024, "bl_czarna", 20, 6)
            g.loft([(V(0, h, 0), V(a, 0, 0), V(0, 0, b)) for h, a, b in ((.070, .038, .024), (.085, .045, .029), (.115, .054, .031), (.150, .055, .029), (.172, .050, .025), (.186, .034, .016), (.190, .004, .002))], k, 28)      # dłoń
            F_ = [(-.040, .238, .0135, -.056), (-.0135, .262, .0145, -.017), (.0140, .256, .0145, .019), (.040, .226, .0130, .054)]
            for x, h, q, tx in F_:
                g.snake([V(x * .9, .155, 0), V(x, .185, .002), V((x + tx) / 2, (h + .185) / 2, .004), V(tx, h, .002)], [q * 1.05, q * 1.1, q * 1.08, q], k, 14)
                g.snake([V((x + tx) / 2, .203, .0065), V((x * .3 + tx * .7), (h * .7 + .185 * .3), .0085), V(tx, h + .002, .0062)], [q * .94, q * 1.0, q * .96], o, 14, flat=.9)                    # gumowane palce
            g.snake([V(-s * .035, .105, .006), V(-s * .062, .130, .012), V(-s * .078, .165, .016), V(-s * .080, .190, .016)], [.018, .0175, .016, .0145], k, 14)                        # kciuk
            g.snake([V(-s * .066, .140, .0165), V(-s * .079, .170, .0205), V(-s * .0815, .191, .0200)], [.0155, .0155, .0142], o, 14, flat=.9)
            g.ball(0, .128, .0135, .046, .046, .024, o, 26, 14)                                                                                                                          # gumowa dłoń
            for i in range(5):
                for j in range(5):
                    x, y = (i - 2) * .0145 + (j % 2) * .007, .102 + j * .0135; d = 1 - (x / .046) ** 2 - ((y - .128) / .046) ** 2
                    if d > .22: g.ball(x, y, .0135 + .024 * math.sqrt(d), .0042, .0042, .0026, "bl_czarna", 8, 5)
            g.pad(-.024, .024, .030, .056, -.042, -.028, "zolty", .005)


@item
def pasy_transportowe(g):
    """Szelki dla dwóch: naramienniki, wspólny pas i klamra, której nikt nie umie odpiąć."""
    o, c = "pomaranczowy", "bl_czarna"
    R, y = .098, .100                                        # zwinięty pas
    sp = [V(0, y + (.026 + .070 * t / 60) * math.cos(t * .42), (.026 + .070 * t / 60) * math.sin(t * .42) - .06) for t in range(61)]
    g.ribbon(sp + [V(0, .012, .05), V(0, .006, .13), V(0, .006, .22), V(0, .018, .285)], (.062, 0, 0), .0075, o, 2)
    for s in (-1, 1): g.curve([p + V(s * .022, 0, 0) for p in sp[-16:]] , .0016, "bl_biala", 5, 2)
    g.pad(-.046, .046, .010, .036, .255, .325, "stal", .008); g.pad(-.030, .030, .030, .042, .266, .314, "bl_czerwona", .005); g.pad(-.040, .040, .012, .028, .318, .350, c, .006)          # klamra
    for s in (-1, 1):                                        # dwie pary szelek
        with g.at((s * .185, 0, .01), ry=s * 16):
            q = [V(-.055, .020, .110), V(-.070, .13, .125), V(-.066, .235, .070), V(-.058, .262, 0), V(-.050, .225, -.075), V(-.030, .12, -.110), V(0, .030, -.105)]
            for m in (-1, 1):
                g.ribbon([V(p[0] * m, p[1], p[2]) for p in q], (.040, 0, 0), .007, o, 5)
                g.snake([V(-.070 * m, .150, .118), V(-.066 * m, .236, .070), V(-.058 * m, .263, 0), V(-.050 * m, .226, -.074)], [.020, .026, .027, .020], c, 16, flat=.62)               # naramiennik
                g.pad(-.055 * m - .026, -.055 * m + .026, .074, .108, .112, .134, "stal", .005)
            g.ribbon([V(-.075, .026, .108), V(0, .028, .122), V(.075, .026, .108), V(.112, .028, .02), V(.078, .030, -.09), V(0, .030, -.112), V(-.078, .030, -.09), V(-.112, .028, .02)], (0, .050, 0), .008, o, 4, True)
            g.pad(-.034, .034, .002, .056, .106, .134, "stal", .008); g.pad(-.020, .020, .016, .042, .128, .1385, "bl_czerwona", .004)
            g.pad(-.026, .026, .150, .172, -.114, -.094, c, .006)


@item
def wozek_schodowy(g):
    """Wózek z potrójnymi kołami do schodów."""
    y, c = "zolty", "bl_czarna"
    for s in (-1, 1):
        g.curve([V(s * .165, .115, .02), V(s * .165, .45, .0), V(s * .165, .86, -.02), V(s * .160, 1.02, -.06), V(s * .155, 1.10, -.15), V(s * .155, 1.115, -.21)], .0165, y, 14)
        g.snake([V(s * .155, 1.108, -.155), V(s * .155, 1.118, -.205), V(s * .155, 1.118, -.275)], [.025, .028, .026], c, 16)
        for i in range(4): g.ring((s * .155, 1.117, -.185 - i * .022), (0, .02, 1), .0265, .0030, "guma", 18, 6)
    for h, z in ((.28, .010), (.52, -.004), (.76, -.016), (.95, -.038)):                                  # poprzeczki lekko wklęsłe pod beczki
        g.curve([V(-.165, h, z), V(0, h, z - .030), V(.165, h, z)], .0125, y, 12)
    for s in (-1, 1): g.tube([V(s * .165, .30, .008), V(s * .165, .20, -.125)], .010, y, 10)
    g.ribbon([V(0, .28, -.018), V(0, .52, -.032), V(0, .76, -.044), V(0, .95, -.066)], (.055, 0, 0), .007, "stal", 3)
    g.pad(-.215, .215, .012, .034, .015, .275, "stal", .010); g.pad(-.205, .205, .02, .155, .005, .032, y, .010); g.pad(-.215, .215, .010, .036, .262, .284, "bl_czerwona", .008)     # półka
    g.tag(g.front(.033), 0, .094, .15, 9, .001)
    for x in (-.17, .17): [g.screw(g.front(.032), x, v) for v in (.065, .125)]
    a = V(0, .20, -.115)                                     # oś i gwiazdy kół
    g.turn(-.275, a[1], a[2], [(.013, 0), (.013, .55)], "stal", 14, (1, 0, 0))
    for s in (-1, 1):
        x = s * .235
        for i in range(3):
            t = TAU * i / 3 + math.pi / 2 + TAU / 6; e = V(0, math.sin(t), math.cos(t)) * .112; w = a + e
            g.wheel(x, w[1], w[2], .088, .052, "bl_czerwona"); g.snake([V(s * .272, *a[1:]), V(s * .274, *(a + e * .55)[1:]), V(s * .272, *w[1:])], [.026, .019, .021], c, 12, flat=.7)
            g.turn(s * .283, w[1], w[2], [(.010, 0), (.008, .005), (0, .006)], "stal", 10, (s, 0, 0))
        g.turn(s * .278, a[1], a[2], [(.026, 0), (.024, .010), (.012, .014), (0, .014)], "stal", 18, (s, 0, 0))
    g.ribbon([V(-.182, .62, -.004), V(-.10, .628, .030), V(0, .632, .036), V(.10, .628, .030), V(.182, .62, -.004)], (0, .042, 0), .007, "pomaranczowy", 5)                     # pas
    g.pad(-.036, .036, .604, .660, .030, .056, "stal", .008); g.pad(-.018, .018, .618, .646, .050, .061, "bl_czerwona", .004)


@item
def deska_na_kolkach(g):
    """Deska meblowa. Numer startowy sam się nie nakleił."""
    W, D, y = .38, .26, .115
    for i in range(4):
        z = -D + (2 * D) * (i + .5) / 4; g.pad(-W, W, y, y + .034, z - D / 4 + .003, z + D / 4 - .003, "drewno_jasne", .010)
    for x in (-.27, .27): g.pad(x - .042, x + .042, y - .028, y + .003, -D + .012, D - .012, "drewno_ciemne", .008)
    for x in (-.27, .27):                                    # wykładzina na końcach
        g.pad(x - .088, x + .088, y + .026, y + .052, -D - .010, D + .010, "tk_bordo", .012)
        for s in (-1, 1): g.pad(x - .088, x + .088, y - .002, y + .046, *sorted((s * (D - .006), s * (D + .013))), "tk_bordo", .008); [g.screw(g.front(s * (D + .013), 0, s < 0), x * s + q, y + .018, r=.0065) for q in (-.06, 0, .06)]
    for i in range(4):
        for x in (-.155, .155): g.turn(x, y + .033, -D + 2 * D * (i + .5) / 4, [(.0085, 0), (.007, .003), (0, .004)], "stal", 10)
    with g.at((0, y + .0345, 0), rx=-90, ry=9):               # numer startowy
        g.turn(0, 0, 0, [(.098, 0), (.096, .0012), (0, .0013)], "bl_biala", 36, (0, 0, 1)); g.ring((0, 0, .0006), (0, 0, 1), .094, .0030, "bl_czerwona", 36, 5)
        for q in (-1, 1): g.curve([V(q * .030 + .021 * math.cos(t) * (1 if q > 0 else 1), .001 + .040 * math.sin(t), .0018) for t in (TAU * i / 14 for i in range(14))] if q > 0 else [V(-.048, .022, .0018), V(-.028, .041, .0018), V(-.028, -.041, .0018)], .0052, "bl_czarna", 8, 3 if q > 0 else 1, q > 0)
    for sx in (-1, 1):                                       # kółka skrętne
        for sz in (-1, 1):
            t = (24, -38, 70, 12)[(sx + 1) + (sz + 1) // 2]
            with g.at((sx * .27, 0, sz * .19), ry=t):
                g.pad(-.034, .034, y - .034, y - .026, -.034, .034, "stal", .003); g.turn(0, y - .046, 0, [(.026, 0), (.026, .014)], "stal", 20)
                for s in (-1, 1): g.snake([V(s * .024, y - .044, 0), V(s * .027, .072, -.012), V(s * .026, .042, -.022)], [.010, .012, .011], "stal", 10, flat=.5)
                g.wheel(0, .042, -.022, .042, .034, "bl_czerwona")
    g.curve([V(-W + .012, y + .017, .10), V(-W - .055, y - .02, .12), V(-W - .125, .012, .06), V(-W - .150, .010, -.03), V(-W - .10, .012, -.12), V(-W - .03, y - .03, -.11), V(-W + .012, y + .017, -.10)], .0082, "sznur", 10); [g.ball(-W - .003, y + .017, z, .016, .017, .017, "sznur", 12, 8) for z in (-.10, .10)]


def ramp_half(g, L, W, tip):
    """Połowa rampy wzdłuż +Z, w płaszczyźnie y = 0; tip = ścięty koniec."""
    a = "alu"
    for s in (-1, 1):
        g.pad(*sorted((s * W, s * (W - .040))), -.030, .040, 0, L, a, .010); g.pad(*sorted((s * (W + .002), s * (W - .042))), .030, .046, .02, L - .02, "zolty", .006)
        n = int(L / .20)
        for i in range(n): g.bar(*sorted((s * (W - .003), s * (W + .0035))), -.018, .022, .05 + i * .20, .05 + i * .20 + .085, "bl_czarna", .0015)
    n = int(L / .105)
    for i in range(n):
        z = .035 + i * (L - .07) / (n - 1); g.bar(-W + .03, W - .03, -.016, .004, z - .034, z + .034, a, .006)
        for j in range(7): g.turn(-W + .10 + j * (2 * W - .20) / 6, .003, z, [(.013, 0), (.010, .006), (0, .007)], "stal", 8)
    for x in (-W * .4, W * .4): g.pad(x - .020, x + .020, -.034, -.012, .01, L - .01, a, .006)
    if tip == "dol":
        with g.at((0, -.004, L - .006), rx=9): g.pad(-W, W, -.010, .010, 0, .110, "stal", .006); g.pad(-W, W, -.012, .012, .098, .120, "bl_czerwona", .008)
    if tip == "gora":
        with g.at((0, .004, .006), ry=180, rx=-14): g.pad(-W, W, -.010, .010, 0, .100, "stal", .006); g.pad(-W + .02, W - .02, -.032, -.006, .060, .096, "guma", .008)


RAMP = (.42, 1.10, .62)      # pół szerokości, długość połowy, wysokość górnej krawędzi


@item
def rampa(g):
    """Rampa rozłożona: góra z tyłu (-Z), zjazd do przodu. Dla busa wygląda jak zachęta."""
    W, L, H = RAMP
    a = math.degrees(math.asin((H - .065) / (2 * L)))
    with g.at((0, H, -L), rx=a):
        with g.at((0, 0, 0)): ramp_half(g, L - .004, W, "gora")
        with g.at((0, 0, L + .004)): ramp_half(g, L - .004, W, "dol")
        for x in (-.28, 0, .28):                             # zawiasy
            g.turn(x - .055, .000, L, [(0, 0), (.016, 0), (.016, .11), (0, .11)], "stal", 14, (1, 0, 0)); [g.screw(Facade(g, V(x, .006, L), V(0, 1, 0), 1, 0, 1, "@stal"), 0, 0) for _ in (0,)]
    for z, k in ((-.86, 1), (-.12, .56)):                    # podpory
        h = (H - .065) * (1 - (z + L) / (2 * L)) - .035
        for s in (-1, 1):
            g.tube([V(s * (W - .06), h, z), V(s * (W - .03), .02, z - .02)], .014, "bl_czerwona", 12); g.turn(s * (W - .03), 0, z - .02, [(0, 0), (.036, 0), (.034, .012), (.018, .022), (0, .022)], "guma", 18)
        g.tube([V(-(W - .045), h * .45, z - .012), V(W - .045, h * .45, z - .012)], .010, "bl_czerwona", 10)
    g.tube([V(-(W - .06), .46, -.86), V(W - .04, .06, -.875)], .008, "bl_czerwona", 10)
    with g.at((W + .003, 0, 0), ry=90): pass
    f = Facade(g, V(W + .0045, 0, 0), V(1, 0, 0), 1, 0, 1, "@stal")
    g.pad(W - .01, W + .012, .40, .52, -.80, -.60, "bl_biala", .004); g.tag(Facade(g, V(W + .0125, 0, -.70), V(1, 0, 0), 1, 0, 1, "@stal"), 0, .46, .17, 9, .0008)


@item
def rampa_zlozona(g):
    """Rampa złożona na pół, stoi na boku i ma uchwyt jak walizka."""
    W, L, H = RAMP
    with g.at((-L / 2, W + .004, .048), ry=90, rz=0):
        with g.at((0, 0, 0), rz=90): ramp_half(g, L, W, "")
    with g.at((-L / 2, W + .004, -.048), ry=90):
        with g.at((0, 0, 0), rz=-90): ramp_half(g, L, W, "")
    for h in (.14, .42, .70): g.turn(-L / 2, h - .05, 0, [(0, 0), (.018, 0), (.018, .10), (0, .10)], "stal", 14)
    y = 2 * W + .006
    g.snake([V(-.11, y, 0), V(-.08, y + .052, 0), V(.08, y + .052, 0), V(.11, y, 0)], [.013, .018, .018, .013], "bl_czarna", 14)
    for s in (-1, 1): g.pad(s * .11 - .03, s * .11 + .03, y - .012, y + .012, -.06, .06, "bl_czarna", .006)
    for x in (-.36, .36): g.ribbon([V(x, h, z) for h, z in ((.006, .0), (.012, .078), (W, .092), (y - .002, .078), (y + .004, 0), (y - .002, -.078), (W, -.092), (.012, -.078))], (.044, 0, 0), .006, "pomaranczowy", 4, True)


@item
def dmuchawa(g):
    """Dmuchawa do liści, wazonów i szwagra."""
    o, c, y = "pomaranczowy", "bl_czarna", .150
    g.pad(-.090, .090, .030, .260, -.250, .040, o, .060, .010); g.pad(-.075, .075, .010, .070, -.235, .025, c, .022)
    for z in (-.20, -.01): g.pad(-.085, .085, 0, .026, z - .024, z + .024, "guma", .010)
    for s in (-1, 1):                                        # kratka wentylatora
        g.turn(s * .082, y, -.105, [(.092, 0), (.094, .012), (.086, .020), (.078, .018), (.076, .010), (0, .009)], c, 36, (s, 0, 0))
        for i in range(8):
            t = TAU * i / 8; g.snake([V(s * .099, y + .016 * math.cos(t), -.105 + .016 * math.sin(t)), V(s * .101, y + .048 * math.cos(t + .35), -.105 + .048 * math.sin(t + .35)), V(s * .098, y + .080 * math.cos(t + .55), -.105 + .080 * math.sin(t + .55))], [.0042, .0042, .0042], o, 8)
        g.ring((s * .100, y, -.105), (1, 0, 0), .048, .0035, o, 30, 6); g.turn(s * .094, y, -.105, [(.020, 0), (.018, .012), (0, .014)], "bl_biala", 18, (s, 0, 0))
    g.turn(0, .135, .020, [(.066, 0), (.070, .010), (.070, .040), (.060, .050), (.054, .060), (.052, .30), (.050, .56), (.0525, .565), (.0525, .585), (.046, .588), (.044, .55), (0, .50)], c, 32, (0, -.05, 1))      # rura
    g.turn(0, .1335, .055, [(.0735, 0), (.0755, .004), (.0755, .020), (.0735, .024)], o, 32, (0, -.05, 1)); g.turn(0, .120, .325, [(.0545, 0), (.0565, .003), (.0565, .021), (.0545, .024)], "zolty", 32, (0, -.05, 1))
    g.snake([V(0, .245, -.215), V(0, .315, -.200), V(0, .335, -.110), V(0, .325, -.010), V(0, .250, .030)], [.019, .020, .021, .020, .018], c, 16)      # uchwyt
    g.pad(-.008, .008, .298, .318, -.150, -.115, "bl_czerwona", .005); g.turn(-.022, .335, -.060, [(.009, 0), (.009, .044)], "bl_czerwona", 12, (1, 0, 0))
    g.turn(.055, .262, -.205, [(.022, -.02), (.024, .004), (.024, .016), (.018, .020), (0, .020)], c, 20)        # korek paliwa
    g.turn(-.050, .20, -.250, [(.016, .006), (.018, -.004), (.013, -.008), (0, -.008)], "bl_czerwona", 16, (0, 0, 1)); g.snake([V(-.075, .20, -.262), V(-.025, .20, -.262)], [.009, .009], c, 10)       # linka rozrusznika
    g.vents(g.front(-.262, 0, True), .0 - .055, .015, .075, .145, 5)


def grapple(g, k=1.0):
    """Hak kotwiczny: trzon od z = 0 w stronę +Z."""
    c = "stal"
    g.turn(0, 0, -.06, [(0, 0), (.015, .002), (.017, .02), (.017, .10), (.024, .115), (.030, .135), (.026, .155), (.012, .165), (0, .166)], "bl_czerwona", 20, (0, 0, 1))
    for i in range(3):
        t = TAU * i / 3 + math.pi / 2; e = V(math.cos(t), math.sin(t), 0)
        g.snake([e * .008 + V(0, 0, .075), e * .050 + V(0, 0, .118), e * .098 + V(0, 0, .100), e * .120 + V(0, 0, .040), e * .112 + V(0, 0, .005)], [.012, .014, .014, .0115, .003], c, 12)
    g.ring((0, 0, -.072), (1, 0, 0), .013, .0045, c, 18, 7)


@item
def hak_z_lina(g):
    """Kusza na hak: bęben z liną, korba i zero przeciwwskazań."""
    y, c = .200, "bl_czarna"
    g.turn(0, y, -.16, [(0, 0), (.036, 0), (.042, .008), (.042, .11), (.034, .125), (.034, .30), (.041, .306), (.041, .330), (.034, .334), (.027, .334), (.026, .25), (0, .25)], "zolty", 30, (0, 0, 1))      # lufa
    g.turn(0, y, .01, [(.0355, 0), (.0355, .05)], c, 30, (0, 0, 1)); g.turn(0, y, -.13, [(.0435, 0), (.0435, .022)], c, 30, (0, 0, 1))
    with g.at((0, y, .225)): grapple(g)
    g.snake([V(0, y - .02, -.10), V(0, .120, -.115), V(0, .060, -.135), V(0, .014, -.150)], [.022, .023, .023, .025], c, 18, flat=1.15); g.pad(-.028, .028, 0, .014, -.180, -.118, "guma", .006)
    g.curve([V(0, y - .042, -.085), V(0, .130, -.050), V(0, .105, -.075), V(0, .105, -.105)], .0045, c, 8); g.snake([V(0, .160, -.080), V(0, .140, -.072), V(0, .124, -.080)], [.006, .006, .005], "bl_czerwona", 10)
    g.snake([V(0, y, -.15), V(0, y + .002, -.22), V(0, y - .010, -.29), V(0, y - .030, -.330)], [.026, .020, .024, .030], c, 16); g.pad(-.026, .026, y - .085, y + .025, -.352, -.325, "guma", .010)       # kolba
    bz, by = .035, .128                                      # bęben pod lufą
    for s in (-1, 1):
        g.turn(s * .036, by, bz, [(.066, 0), (.068, .003), (.068, .009), (.062, .012), (.026, .012), (.024, .020), (0, .020)], "bl_czerwona", 34, (s, 0, 0)); g.pad(*sorted((s * .034, s * .050)), by, y, bz - .014, bz + .014, "stal", .005)
        for i in range(5):
            t = TAU * i / 5; g.ball(s * .0485, by + .043 * math.cos(t), bz + .043 * math.sin(t), .002, .011, .011, c, 12, 7)
    g.curve([V(-.033 + .066 * i / 95, by + .050 * math.cos(TAU * i / 12), bz + .050 * math.sin(TAU * i / 12)) for i in range(96)], .0042, "sznur", 8, 2)
    g.turn(-.034, by, bz, [(.047, 0), (.047, .068)], "sznur", 26, (1, 0, 0))
    g.curve([V(.02, by + .036, bz + .036), V(.012, y - .044, .110), V(.006, y - .046, .150), V(0, y - .012, .165), V(0, y, .158)], .0042, "sznur", 8)
    g.turn(.056, by, bz, [(.010, 0), (.010, .018)], "stal", 14, (1, 0, 0)); g.snake([V(.072, by, bz), V(.074, by - .028, bz - .030), V(.074, by - .055, bz - .060)], [.008, .008, .008], "stal", 10); g.turn(.074, by - .055, bz - .060, [(.008, 0), (.013, .008), (.014, .034), (.010, .042), (0, .044)], c, 16, (1, 0, 0))
    g.ring((0, y + .052, .085), (0, 0, 1), .012, .003, c, 18, 6); g.pad(-.003, .003, y + .030, y + .042, .080, .090, c, .001); g.pad(-.004, .004, y + .036, y + .058, -.115, -.105, c, .002)       # celownik


@item
def hak_grot(g):
    """Sam hak w locie (przód +Z)."""
    with g.at((0, .135, 0)): grapple(g)


LIFT = (.42, 3.20)           # pół szerokości platformy, wysokość masztu


def lift(g, part):
    """Winda okienna: maszt przy ścianie (-Z), platforma jeździ na wózku po dwóch szynach."""
    W, H = LIFT; a = "alu"; zb = -.40
    if part != "platforma":
        for s in (-1, 1):
            g.pad(s * .24 - .028, s * .24 + .028, .06, H, zb - .035, zb + .035, a, .010); g.pad(s * .24 - .012, s * .24 + .012, .10, H - .04, zb + .030, zb + .042, "bl_czarna", .003)
            g.pad(s * .24 - .050, s * .24 + .050, 0, .075, zb - .06, .44, "zolty", .016); g.turn(s * .24, 0, .39, [(0, 0), (.060, 0), (.056, .016), (.020, .024)], "guma", 22)
            g.tube([V(s * .24, .90, zb + .02), V(s * .46, .035, .05)], .015, "zolty", 12); g.turn(s * .46, 0, .05, [(0, 0), (.055, 0), (.050, .016), (.022, .030), (0, .030)], "guma", 20)
            g.snake([V(s * .24, H - .06, zb - .02), V(s * .24, H + .01, zb - .10), V(s * .24, H - .05, zb - .17)], [.020, .022, .020], "bl_czerwona", 12); g.pad(s * .24 - .045, s * .24 + .045, H - .13, H - .03, zb - .19, zb - .155, "guma", .012)      # zaczep o parapet
            for i in range(16): g.bar(s * .24 - .029, s * .24 + .029, .16 + i * .19, .22 + i * .19, zb - .0365, zb - .030, "zolty" if i % 2 else "bl_czarna", .0015)
        for i in range(8): g.pad(-.22, .22, .30 + i * .38, .335 + i * .38, zb - .018, zb + .012, a, .008)
        g.pad(-.29, .29, H - .02, H + .055, zb - .045, zb + .055, "zolty", .016); g.tag(g.front(zb + .056), 0, H + .017, .10, 9, .001)
        g.pad(-.022, .022, H - .09, H, zb - .01, zb + .06, "stal", .006); g.turn(-.017, H - .11, zb + .055, [(.052, 0), (.054, .004), (.044, .010), (.044, .024), (.054, .030), (.052, .034)], "bl_czerwona", 28, (1, 0, 0)); g.turn(-.024, H - .11, zb + .055, [(0, 0), (.012, 0), (.012, .048), (0, .048)], "stal", 14, (1, 0, 0))
        by, bz = .95, zb - .09                               # wciągarka z korbą
        g.pad(-.20, .20, by - .11, by - .085, bz - .06, zb, "stal", .006)
        for s in (-1, 1): g.turn(s * .10, by, bz, [(.078, 0), (.080, .003), (.080, .012), (.030, .014), (.028, .050), (0, .050)], "bl_czerwona", 32, (s, 0, 0)); g.pad(*sorted((s * .145, s * .165)), by - .10, by + .03, bz - .03, zb, "stal", .006)
        g.curve([V(-.09 + .18 * i / 119, by + .056 * math.cos(TAU * i / 10), bz + .056 * math.sin(TAU * i / 10)) for i in range(120)], .0050, "stal", 7, 2); g.turn(-.095, by, bz, [(.054, 0), (.054, .19)], "stal", 24, (1, 0, 0))
        g.turn(.16, by, bz, [(.013, 0), (.013, .190)], "stal", 14, (1, 0, 0)); g.snake([V(.345, by, bz), V(.350, by + .10, bz - .06), V(.350, by + .18, bz - .11)], [.014, .013, .013], "stal", 12); g.turn(.350, by + .18, bz - .11, [(.012, 0), (.022, .012), (.024, .08), (.018, .105), (0, .110)], "bl_czerwona", 20, (1, 0, 0))
    y = 0 if part == "platforma" else .115
    if part != "rama":
        z1 = .42
        with g.at((0, y, 0)):
            g.pad(-W, W, .010, .050, zb + .085, z1, "zolty", .014)
            for i in range(6): g.pad(-W + .03, W - .03, .044, .066, zb + .115 + i * .113, zb + .115 + i * .113 + .100, "drewno_jasne", .008)
            for s in (-1, 1):
                g.pad(s * .24 - .040, s * .24 + .040, .0, .62, zb + .045, zb + .090, "bl_czerwona", .012); g.tube([V(s * .24, .58, zb + .07), V(s * .24, .06, z1 - .16)], .014, "bl_czerwona", 12)
                for h in (.10, .52): g.wheel(s * .24, h, zb + .062, .036, .030, "stal", "guma")
                g.curve([V(s * (W - .02), .05, zb + .11), V(s * (W - .02), .40, zb + .11), V(s * (W - .02), .46, zb + .17), V(s * (W - .02), .46, z1 - .10), V(s * (W - .02), .40, z1 - .03), V(s * (W - .02), .05, z1 - .03)], .013, "zolty", 12, 4)       # barierka
                g.tube([V(s * (W - .02), .25, zb + .11), V(s * (W - .02), .25, z1 - .03)], .010, "zolty", 10)
            g.pad(-.30, .30, .54, .60, zb + .050, zb + .085, "bl_czerwona", .010); g.ring((0, .625, zb + .065), (0, 0, 1), .022, .008, "stal", 20, 8)
            g.pad(-.13, .13, -.002, .0 + .055, z1 - .008, z1 + .012, "bl_czarna", .005); g.pad(-.17, .17, .20, .42, zb + .088, zb + .104, "zolty", .008); g.tag(g.front(zb + .1045), 0, .31, .31, 9, .001)
    if part == "":
        g.tube([V(0, .115 + .645, zb + .065), V(0, H - .12, zb + .085)], .0050, "stal", 7); g.tube([V(0, H - .12, zb + .010), V(0, .95, zb - .034)], .0050, "stal", 7)


@item
def winda_okienna(g):
    """Winda okienna, komplet do sklepu."""
    lift(g, "")


@item
def winda_rama(g):
    lift(g, "rama")


@item
def winda_platforma(g):
    lift(g, "platforma")


# --- do zabawy ---
@item
def pistolet_na_pileczki(g):
    """Pistolet na piłeczki z kopułą pełną amunicji."""
    b, o, y = "bl_niebieska", "pomaranczowy", .175
    g.pad(-.040, .040, .125, .225, -.180, .110, b, .026, .003); g.pad(-.043, .043, .150, .172, -.165, .098, "bl_biala", .008)
    g.turn(0, y, .095, [(.042, 0), (.046, .006), (.046, .030), (.038, .036), (.036, .150), (.052, .172), (.056, .190), (.054, .206), (.046, .210), (.038, .200), (.034, .15), (0, .14)], o, 34, (0, 0, 1))      # lufa
    for i in range(3): g.turn(0, y, .143 + i * .028, [(.0375, 0), (.0420, .003), (.0420, .013), (.0375, .016)], "bl_biala", 30, (0, 0, 1))
    g.ball(0, y, .240, .031, .031, .031, "bl_czerwona", 20, 12)
    g.snake([V(0, .150, -.105), V(0, .095, -.118), V(0, .050, -.135), V(0, .014, -.145)], [.024, .024, .025, .027], b, 18, flat=1.25); g.pad(-.030, .030, 0, .014, -.180, -.108, o, .006)
    for i in range(4): g.pad(-.027, .027, .036 + i * .017, .044 + i * .017, -.112 - .004 * (3 - i), -.092 - .004 * (3 - i), o, .003)
    g.curve([V(0, .128, -.045), V(0, .078, -.040), V(0, .068, -.075), V(0, .076, -.108)], .0060, b, 10); g.snake([V(0, .128, -.072), V(0, .108, -.064), V(0, .090, -.070)], [.009, .009, .007], o, 12)
    g.snake([V(0, .120, .060), V(0, .080, .052), V(0, .030, .048)], [.018, .019, .020], b, 16, flat=1.2); g.pad(-.024, .024, .014, .030, .022, .074, o, .006)            # przedni chwyt
    g.turn(0, .218, -.030, [(.058, 0), (.062, .004), (.062, .016), (.056, .020)], o, 32)                                                                                      # zasobnik
    r = random.Random(8); cs = ["bl_czerwona", "zolty", "bl_zielona", "bl_roz", "bl_biala"]
    P = [(0, 0, .25)] + [(.036 * math.cos(TAU * i / 5), .036 * math.sin(TAU * i / 5), .252) for i in range(5)] + [(.026 * math.cos(TAU * i / 4 + .5), .026 * math.sin(TAU * i / 4 + .5), .281) for i in range(4)] + [(.004, .002, .303)]
    for i, (x, z, h) in enumerate(P): g.ball(x, h, z - .030, .0185, .0185, .0185, cs[(i * 3) % 5], 14, 9)
    g.turn(0, .236, -.030, [(.0580, 0), (.0585, .030), (.052, .056), (.036, .078), (.016, .088), (0, .089)], "bryla", 32); g.turn(0, .324, -.030, [(.014, 0), (.012, .007), (0, .009)], o, 16)
    g.pad(-.034, .034, .140, .205, -.196, -.172, o, .010); g.turn(0, .175, -.196, [(.016, 0), (.018, -.012), (.012, -.018), (0, -.018)], "bl_biala", 18, (0, 0, 1))
    g.pad(-.005, .005, .222, .246, .070, .092, o, .003)
    for s in (-1, 1): g.tag(Facade(g, V(s * .0445, 0, -.115), V(s, 0, 0), 1, 0, 1, "@stal"), 0, .176, .050, 13, .0006, (.01, .01, .99, .99))


@item
def pileczka(g):
    """Jedna piłeczka z szwem."""
    g.ball(0, .032, 0, .032, .032, .032, "bl_czerwona", 24, 14); g.ring((0, .032, 0), (.3, 1, .1), .0316, .0014, "bl_biala", 32, 5)


@item
def tarcza(g):
    """Tarcza do strzelania na stojaku."""
    for s in (-1, 1): g.tube([V(s * .05, .95, -.03), V(s * .26, .012, .10)], .013, "drewno_jasne", 12)
    g.tube([V(0, .93, -.04), V(0, .012, -.30)], .013, "drewno_jasne", 12); g.tube([V(-.20, .28, .062), V(.20, .28, .062)], .010, "drewno_jasne", 10)
    g.turn(0, .66, .0, [(0, 0), (.285, 0), (.300, .006), (.300, .036), (.290, .044), (0, .044)], "karton", 48, (0, 0, 1)); g.tag(g.front(.0445), 0, .66, .57, 13, .001, (.01, .01, .99, .99))
    for x, y, c in ((.12, .74, "zolty"), (-.16, .53, "bl_niebieska")): g.ball(x, y, .056, .028, .028, .018, c, 16, 10)


@item
def trampolina(g):
    """Trampolina. Obowiązuje tabliczka."""
    R, y = .85, .42
    g.turn(0, y - .012, 0, [(0, 0), (R - .15, 0), (R - .148, .006), (R - .15, .012), (0, .010)], "bl_czarna", 56); g.ring((0, y, 0), (0, 1, 0), R - .150, .008, "bl_biala", 56, 6)
    g.turn(0, y + .0005, 0, [(.20, 0), (.198, .003), (.17, .003), (.168, 0)], "bl_biala", 44)
    with g.at((0, y + .001, 0), rx=-90): g.tag(g.front(0), 0, 0, .30, 13, .003, (.01, .01, .99, .99))
    g.ring((0, y, 0), (0, 1, 0), R, .024, "stal", 64, 10)
    for i in range(40):                                      # sprężyny
        t = TAU * i / 40; e = V(math.cos(t), 0, math.sin(t)); g.tube([e * (R - .150) + V(0, y, 0), e * (R - .02) + V(0, y, 0)], .0060, "stal", 6)
    n = 60                                                   # otulina z kolorowych klinów
    for i in range(n):
        a, b = TAU * i / n, TAU * (i + 1) / n; c = "bl_niebieska" if (i // 5) % 2 else "zolty"
        pr = [(R - .105, .020), (R - .095, .038), (R - .05, .052), (R, .054), (R + .040, .038), (R + .050, .006), (R + .044, -.022)]
        nr = [(-.9, .4), (-.6, .8), (-.1, 1), (.2, 1), (.75, .65), (1, .05), (1, -.2)]
        for k in range(len(pr) - 1):
            Q = [(a, k), (b, k), (b, k + 1), (a, k + 1)]; p = [V(pr[j][0] * math.cos(t), y + pr[j][1], pr[j][0] * math.sin(t)) for t, j in Q]; m = [F.unit(V(nr[j][0] * math.cos(t), nr[j][1], nr[j][0] * math.sin(t))) for t, j in Q]
            g.poly(p, "@" + c, sum(m), normals=m)
    for i in range(6):                                       # nogi
        t = TAU * i / 6 + TAU / 12; e = V(math.cos(t), 0, math.sin(t)); q = V(-e[2], 0, e[0])
        g.curve([e * R + q * .17 + V(0, y - .01, 0), e * (R + .01) + q * .15 + V(0, .12, 0), e * (R + .012) + q * .09 + V(0, .022, 0), e * (R + .012) - q * .09 + V(0, .022, 0), e * (R + .01) - q * .15 + V(0, .12, 0), e * R - q * .17 + V(0, y - .01, 0)], .0150, "stal", 12)
        g.snake([e * (R + .012) + q * .085 + V(0, .023, 0), e * (R + .012) - q * .085 + V(0, .023, 0)], [.0235, .0235], "bl_czerwona", 14)
    f = g.front(R + .058); g.pad(-.17, .17, .165, .375, R + .032, R + .058, "bl_biala", .010); g.tag(f, 0, .270, .31, 15, .001)
    for x in (-.13, .13): g.ribbon([V(x, .36, R + .045), V(x, .42, R + .050), V(x, .46, R + .02)], (.018, 0, 0), .004, "bl_czarna", 3)


@item
def kask_z_kamerka(g):
    """Kask z kamerką. Nagrywa tylko wpadki."""
    y = "zolty"; h = .050
    g.turn(0, h, 0, [(.118, -.004), (.124, 0), (.128, .010), (.126, .050), (.112, .095), (.080, .128), (.040, .143), (0, .147)], y, 44, soft=True)
    g.turn(0, h, 0, [(.119, -.003), (.110, .020), (.09, .07), (0, .10)], "bl_czarna", 36)
    g.loft([(V(0, h - .002, .010), V(.152, 0, 0), V(0, 0, .158)), (V(0, h + .003, .010), V(.156, 0, 0), V(0, 0, .163)), (V(0, h + .010, .010), V(.150, 0, 0), V(0, 0, .156)), (V(0, h + .014, .005), V(.120, 0, 0), V(0, 0, .124))], y, 48, False)     # rondo
    R0 = [V(.119 * math.cos(TAU * i / 48), h - .004, .119 * math.sin(TAU * i / 48)) for i in range(48)]; R1 = [V(.152 * math.cos(TAU * i / 48), h - .002, .010 + .158 * math.sin(TAU * i / 48)) for i in range(48)]
    for i in range(48): g.poly([R0[i], R0[(i + 1) % 48], R1[(i + 1) % 48], R1[i]], "@" + y, V(0, -1, 0))
    for x in (-.034, 0, .034):                               # żebra
        k = math.sqrt(1 - (x / .125) ** 2); g.snake([V(x, h + .147 * k * math.sin(t) + .003, -.122 * k * math.cos(t)) for t in (.45, .8, 1.2, 1.57, 1.95, 2.35, 2.7)], [.006, .010, .011, .011, .011, .010, .006], y, 10)
    g.pad(-.048, .048, h + .024, h + .060, .100, .134, "bl_czarna", .009)                               # uchwyt i kamerka
    g.snake([V(0, h + .050, .118), V(0, h + .085, .128), V(0, h + .108, .118)], [.011, .010, .012], "bl_czarna", 12)
    with g.at((0, h + .148, .112), rx=-4):
        g.pad(-.046, .046, -.032, .032, -.026, .030, "stal", .010); g.pad(-.040, .040, -.026, .026, .024, .034, "bl_czarna", .006)
        g.turn(.012, .002, .030, [(.023, 0), (.024, .008), (.020, .014), (.017, .012), (0, .010)], "bl_czarna", 28, (0, 0, 1)); g.ball(.012, .002, .041, .015, .015, .005, "bl_niebieska", 18, 8); g.ball(.007, .008, .0455, .0036, .0036, .0015, "bl_biala", 8, 5)
        g.ball(-.027, .014, .034, .0052, .0052, .003, "bl_czerwona", 12, 7); g.turn(-.026, .032, .0, [(.010, 0), (.010, .005), (0, .006)], "bl_czerwona", 14)
    t = "stal"                                              # taśma, bo uchwyt był w promocji
    with g.at((.030, h + .044, .128), rz=24, ry=14): g.pad(-.052, .052, -.012, .012, 0, .009, t, .003)
    with g.at((-.030, h + .044, .128), rz=-28, ry=-14): g.pad(-.050, .050, -.012, .012, .001, .010, t, .003)
    for s in (-1, 1): g.ribbon([V(s * .116, h + .010, .02), V(s * .118, h - .030, .045), V(s * .070, .010, .075), V(0, .005, .090)], (0, .006, .016), .003, "bl_czarna", 4)
    g.pad(-.022, .022, 0, .012, .080, .102, "bl_czarna", .004)
    with g.at((0, h + .072, -.1225), rx=-20, ry=180): g.tag(g.front(.004), 0, 0, .062, 14, .001)


@item
def magnetofon(g):
    """Jamnik na kasety. Gra głośniej, niż wypada."""
    c, y = "bl_czerwona", .020
    g.pad(-.270, .270, y, .270, -.070, .070, c, .026); g.pad(-.255, .255, y + .014, .205, .060, .078, "bl_czarna", .010)
    for x in (-.20, .20): g.pad(x - .035, x + .035, 0, .030, -.050, .050, "guma", .010)
    for s in (-1, 1):                                        # głośniki
        x = s * .170; g.turn(x, .118, .070, [(.082, 0), (.084, .012), (.078, .018), (.071, .014), (.066, .006), (.040, -.002), (.026, .000), (.024, .008), (.014, .014), (0, .015)], "stal", 40, (0, 0, 1)); g.turn(x, .118, .072, [(.069, .010), (.060, .0062), (.040, .000), (.026, .001)], "bl_czarna", 40, (0, 0, 1))
        g.ring((x, .118, .0775), (0, 0, 1), .060, .0035, "zolty", 36, 6)
        for i in range(4): t = TAU * i / 4 + .78; g.ball(x + .0785 * math.cos(t), .118 + .0785 * math.sin(t), .086, .004, .004, .003, "bl_czarna", 8, 5)
    g.pad(-.072, .072, .052, .150, .072, .086, "stal", .007); g.pad(-.063, .063, .060, .142, .080, .0885, "bl_czarna", .004)                                # kieszeń z kasetą
    f = g.front(.0888); g.pad(-.054, .054, .066, .136, .084, .0905, "tk_krem", .005); g.tag(g.front(.0906), 0, .1115, .100, 12, .0006, (.02, .18, .98, .70))
    for s in (-1, 1): g.turn(s * .024, .078, .0885, [(.0095, 0), (.0095, .0035), (.005, .0035), (.005, .002), (0, .002)], "bl_biala", 16, (0, 0, 1))
    g.poly([V(x, h, .0935) for x, h in ((-.063, .060), (.063, .060), (.063, .142), (-.063, .142))], "@szyba", V(0, 0, 1))
    for i in range(6): g.pad(-.069 + i * .0235, -.049 + i * .0235, .030, .046, .074, .094, ("bl_biala", "bl_biala", "bl_biala", "bl_biala", "bl_biala", "bl_czerwona")[i], .004)
    g.pad(-.120, .120, .214, .250, .064, .0745, "tk_krem", .006); q = g.front(.0748)            # skala radia
    for i in range(19): F.rb(q, -.108 + i * .012 - .0008, -.108 + i * .012 + .0008, .224, .240 if i % 3 == 0 else .233, 0, .0008, "@bl_czarna", .0003)
    F.rb(q, .030, .034, .218, .247, 0, .0016, "@bl_czerwona", .0005)
    for x in (-.205, -.160, .160, .205): g.turn(x, .232, .068, [(.019, 0), (.019, .010), (.016, .014), (0, .015)], "bl_biala", 24, (0, 0, 1)); g.pad(x - .0015, x + .0015, .236, .250, .078, .0845, "bl_czarna", .0005)
    g.snake([V(-.235, .255, 0), V(-.235, .325, 0), V(-.200, .350, 0), V(.200, .350, 0), V(.235, .325, 0), V(.235, .255, 0)], [.012, .012, .014, .014, .012, .012], "stal", 14); g.snake([V(-.12, .3495, 0), V(.12, .3495, 0)], [.021, .021], "bl_czarna", 16)
    g.tube([V(.225, .262, -.045), V(.330, .520, -.060)], .0042, "stal", 8); g.ball(.331, .524, -.060, .010, .010, .010, "stal", 12, 8); g.turn(.224, .258, -.045, [(.012, 0), (.012, .012), (0, .016)], "bl_czarna", 14)
    for i, k in enumerate((.7, 1.0, .5, .85, .3)): F.rb(Facade(g, V(0, 0, .0785), V(0, 0, 1), 1, 0, 1, "@stal"), -.040 + i * .017, -.029 + i * .017, .158, .158 + .040 * k, 0, .002, "@" + ("neon_cyjan", "neon_cyjan", "neon", "neon_zolty", "neon_cyjan")[i], .001)
    b = g.front(-.0702, 0, True); g.pad(-.11, .11, .055, .150, -.076, -.066, "bl_czarna", .006); g.cord(b, -.18, .20)


@item
def poduszka_pierdziuszka(g):
    """Poduszka pierdziuszka, świeżo nadmuchana."""
    p = "bl_roz"; n = 56
    w = lambda t: 1
    pr = [(.150, .021), (.152, .025), (.150, .029), (.140, .032), (.128, .046), (.095, .066), (.050, .076), (0, .078)]
    for up in (1, -1):
        L = [(q, .025 + (h - .025) * (1 if up > 0 else .29)) for q, h in pr[1:]]
        for i in range(n):
            for (r0, h0), (r1, h1) in zip(L, L[1:]):
                P = lambda j, q, h: V(q * (w(TAU * j / n) if q > .125 else 1) * math.cos(TAU * j / n), h if up > 0 else .025 - (h - .025), q * (w(TAU * j / n) if q > .125 else 1) * math.sin(TAU * j / n))
                N = lambda j, q: F.unit(V(math.cos(TAU * j / n) * q * 4, up, math.sin(TAU * j / n) * q * 4))
                c = [(i, r0, h0), (i + 1, r0, h0), (i + 1, r1, h1), (i, r1, h1)]; m = [N(j, q) for j, q, _ in c]; g.poly([P(*x) for x in c], "@" + p, V(0, up, 0), normals=m)
    g.ring((0, .025, 0), (0, 1, 0), .147, .0062, "bl_czerwona", 56, 8)
    g.loft([(V(0, .025, .135), V(.036, 0, 0), V(0, .016, 0)), (V(0, .026, .165), V(.026, 0, 0), V(0, .013, 0)), (V(0, .026, .205), V(.025, 0, 0), V(0, .009, 0)), (V(0, .028, .235), V(.034, 0, 0), V(0, .010, 0)), (V(0, .030, .250), V(.040, 0, 0), V(0, .013, 0))], p, 28); g.loft([(V(0, .030, .2505), V(.030, 0, 0), V(0, .006, 0)), (V(0, .030, .2510), V(.001, 0, 0), V(0, .001, 0))], "bl_czarna", 22)
    g.snake([V(.040 * math.cos(t), .030 + .0125 * math.sin(t), .250) for t in (TAU * i / 20 for i in range(21))], [.0048] * 21, "bl_czerwona", 8, 2)
    N_ = 10                                                  # nadruk układa się na wypukłości
    H = lambda x, z: float(np.interp(math.hypot(x, z), [q for q, _ in pr[::-1]], [h for _, h in pr[::-1]])) + .0016
    for i in range(N_):
        for j in range(N_):
            q = [(i + a, j + b) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]; xz = [(-.092 + .184 * a / N_, .058 - .116 * b / N_ - .004) for a, b in q]
            g.poly([V(x, H(x, z), z) for x, z in xz], "@sprzet", V(0, 1, 0), uv2=[((2 + .02 + .96 * a / N_) / 4, (2 + .82 - .64 * b / N_) / 4) for a, b in q], normals=[F.unit(V(x * 4, 1, z * 4)) for x, z in xz])


def tuba(g):
    g.turn(0, 0, 0, [(0, 0), (.030, 0), (.034, .004), (.034, .030), (.031, .034), (.031, .20), (.035, .204), (.036, .214), (.033, .220), (.028, .216), (.026, .17), (0, .165)], "bl_fiolet", 32)
    g.wrap((0, .052, 0), (0, 1, 0), (0, 0, 1), .0318, .058, .084, 11)
    for h in (.044, .130, .150, .170): g.turn(0, h, 0, [(.0315, 0), (.0328, .002), (.0328, .007), (.0315, .009)], "zolty", 32)
    for i in range(10):
        t = TAU * i / 10; g.ball(.0318 * math.cos(t), .1845, .0318 * math.sin(t), .0045, .0045, .0045, ("bl_biala", "zolty")[i % 2], 10, 6)
    g.curve([V(.020, .012, .024), V(.040, .006, .040), V(.052, .012, .030), V(.060, .010, .020)], .0016, "sznur", 6); g.ring((.066, .0085, .010), (.2, 1, 0), .012, .0032, "bl_czerwona", 18, 7)


@item
def petarda_konfetti(g):
    """Tuba z konfetti przed odpaleniem. Sznurek kusi."""
    tuba(g)
    g.turn(0, .216, 0, [(.0345, -.006), (.0355, 0), (.0335, .004), (.018, .009), (0, .010)], "zloto", 32)
    for i in range(12): t = TAU * i / 12; g.tube([V(.006 * math.cos(t), .2262, .006 * math.sin(t)), V(.031 * math.cos(t), .2215, .031 * math.sin(t))], .0010, "zolty", 5)
    g.turn(0, .224, 0, [(.0085, 0), (.007, .004), (0, .005)], "bl_czerwona", 14)


@item
def petarda_wystrzal(g):
    """Ta sama tuba sekundę po pociągnięciu za sznurek."""
    tuba(g)
    r = random.Random(11); cs = ["bl_czerwona", "zolty", "turkus", "bl_roz", "bl_zielona", "bl_niebieska", "bl_biala"]
    for i in range(9):                                       # serpentyny
        t = TAU * i / 9 + r.uniform(-.2, .2); e = V(math.cos(t), 0, math.sin(t)); s = V(-e[2], 0, e[0]); l = r.uniform(.05, .105)
        g.ribbon([e * (.012 + l * k * .8) + s * .012 * math.sin(k * 11 + i) + V(0, .19 + .13 * math.sin(min(k * 1.9, 2.6)) * (.7 + l * 3) , 0) for k in (j / 9 for j in range(10))], tuple(s * .010 + V(0, .003, 0)), .0014, cs[i % 7], 3)
    for i in range(70):
        t, q, h = r.uniform(0, TAU), r.uniform(0, 1), r.uniform(0, 1); d = .018 + .085 * q * (.35 + h)
        with g.at((d * math.cos(t), .222 + .175 * h * (1 - .45 * q), d * math.sin(t)), r.uniform(0, 180), r.uniform(0, 180), r.uniform(0, 180)):
            c = cs[i % 7]
            if i % 3: g.bar(-.0058, .0058, -.0008, .0008, -.0042, .0042, c, .0004)
            else: g.turn(0, 0, 0, [(0, -.0008), (.0058, -.0008), (.0058, .0008), (0, .0008)], c, 8)


@item
def przebranie_kanapy(g):
    """Kostium kanapy z pianki: dziury na oczy, szelki i trampki, których nikt nie zauważy."""
    b, d = "sk_braz", "tk_braz"
    g.pad(-.46, .46, .20, .42, -.24, .24, b, .055)
    for s in (-1, 1): g.pad(*sorted((.004 * s, s * .37)), .38, .53, -.12, .27, b, .060, .022); g.loop(*sorted((s * .018, s * .356)), -.10, .252, .458, d)
    for s in (-1, 1):
        g.pad(*sorted((s * .36, s * .52)), .20, .66, -.24, .26, b, .070, .012); g.turn(s * .44, .47, .262, [(.028, 0), (.026, .008), (.012, .012), (0, .011)], d, 20, (0, 0, 1))
        g.loop(*sorted((s * .398, s * .482)), .262, .600, .268, d, axis="z", bend=.035)
    # oparcie z dziurami na oczy: pasy wokół otworów
    ey, eh, ex, ew = .80, .050, .115, .062
    g.pad(-.44, .44, .36, ey - eh, -.27, -.10, b, .040); g.pad(-.44, .44, ey + eh, 1.00, -.27, -.10, b, .055)
    for a, c in ((-.44, -ex - ew), (-ex + ew, ex - ew), (ex + ew, .44)): g.pad(a, c, ey - eh - .045, ey + eh + .045, -.27, -.105, b, .030, faces="xXyYzZ")
    g.pad(-.40, .40, .50, .97, -.262, -.235, "czarny", .010)
    for s in (-1, 1):
        g.curve([V(s * ex + (ew + .004) * math.copysign(abs(math.cos(t)) ** .6, math.cos(t)), ey + (eh + .004) * math.copysign(abs(math.sin(t)) ** .6, math.sin(t)), -.098) for t in (TAU * i / 20 for i in range(20))], .0095, d, 10, 2, True)
        g.ball(s * ex, ey - .002, -.175, .043, .044, .034, "bl_biala", 22, 13); g.ball(s * ex + .010, ey - .004, -.143, .018, .020, .010, "czarny", 16, 9); g.ball(s * ex + .004, ey + .005, -.134, .006, .006, .003, "bl_biala", 8, 5)          # ktoś już jest w środku
        g.pad(*sorted((s * (ex - .050), s * (ex + .050))), ey + .016, ey + .052, -.165, -.128, "skora_twarz", .010)
    for x in (-.29, 0, .29): g.turn(x, .655, -.098, [(.017, 0), (.014, .008), (0, .010)], d, 14, (0, 0, 1))
    g.pad(.17, .39, .53, .74, -.10, .035, "tk_musztarda", .055, .030); g.loop(.176, .384, .536, .734, -.032, "tk_krem", axis="z", bend=.06)
    for s in (-1, 1):                                        # nogi i trampki
        g.turn(s * .16, .075, -.02, [(.062, 0), (.060, .06), (.066, .15), (0, .15)], "tk_granat", 22); g.turn(s * .16, .070, -.02, [(.052, 0), (.054, .022), (.050, .034)], "bl_biala", 20)
        g.loft([(V(s * .16, .0, .020), V(.050, 0, 0), V(0, 0, .098)), (V(s * .16, .004, .020), V(.055, 0, 0), V(0, 0, .104)), (V(s * .16, .024, .020), V(.055, 0, 0), V(0, 0, .104)), (V(s * .16, .027, .020), V(.050, 0, 0), V(0, 0, .098))], "bl_biala", 30)
        g.loft([(V(s * .16, .024, .018), V(.050, 0, 0), V(0, 0, .098)), (V(s * .16, .050, .010), V(.050, 0, 0), V(0, .012, .090)), (V(s * .16, .078, -.012), V(.047, 0, 0), V(0, .016, .062)), (V(s * .16, .100, -.024), V(.044, 0, 0), V(0, .004, .046))], "bl_czerwona", 28)
        for i in range(3): g.snake([V(s * .16 - .022, .064 + i * .013, .066 - i * .018), V(s * .16, .070 + i * .013, .070 - i * .018), V(s * .16 + .022, .064 + i * .013, .066 - i * .018)], [.0035] * 3, "bl_biala", 6)
    for x in (-.40, .40):                                    # udawane nóżki kanapy
        for z in (-.17, .18): g.leg(x, z, .21, "drewno_ciemne", .016, .024)
    for s in (-1, 1): g.ribbon([V(s * .12, .98, -.262), V(s * .13, .90, -.300), V(s * .13, .66, -.320), V(s * .12, .46, -.268)], (.044, 0, 0), .008, "bl_czarna", 5); g.pad(s * .13 - .030, s * .13 + .030, .62, .67, -.332, -.306, "stal", .006)
    for i in range(24): g.bar(-.008 + (.008 if i % 2 else 0), (.008 if i % 2 else 0), .43 + i * .022, .440 + i * .022, -.276, -.266, "stal", .001)                     # zamek na plecach
    g.pad(-.010, .010, .925, .965, -.290, -.268, "zloto", .004)


def putter(g):
    """Kij do minigolfa stojący pionowo, główka na dole, przód +Z."""
    g.pad(-.075, .035, 0, .042, -.018, .020, "stal", .010); g.pad(-.070, .030, .006, .036, .016, .0235, "bl_czerwona", .003); g.pad(-.023, -.017, .038, .0435, -.014, .018, "bl_biala", .001)
    g.snake([V(.018, .034, 0), V(.024, .070, 0), V(.020, .115, 0)], [.011, .010, .009], "stal", 12); g.tube([V(.020, .11, 0), V(.0, .90, 0)], .0062, "alu", 12)
    e = F.unit(V(-.020, .79, 0)); o = V(.0056, .68, 0); g.turn(*o, [(0, 0), (.011, 0), (.0135, .006), (.0155, .20), (.0175, .235), (.013, .246), (0, .247)], "bl_czarna", 18, tuple(e))
    for i in range(9): g.ring(o + e * (.018 + i * .022), e, .0142 + i * .0002, .0018, "turkus", 18, 6)


def green(g):
    n = 56; r = random.Random(4); w = lambda t: 1 + .05 * math.sin(2 * t + .6) + .03 * math.sin(3 * t)
    pr = [(.40, 0), (.405, .010), (.395, .020), (.385, .022), (.052, .022)]
    for i in range(n):
        for (r0, h0), (r1, h1), c in zip(pr, pr[1:], ("bl_zielona", "bl_zielona", "bl_zielona", "trawa")):
            P = lambda j, q, h: V(q * (w(TAU * j / n) if q > .1 else 1) * math.cos(TAU * j / n), h, q * (w(TAU * j / n) if q > .1 else 1) * math.sin(TAU * j / n)); e = V(math.cos(TAU * (i + .5) / n), 0, math.sin(TAU * (i + .5) / n))
            g.poly([P(i, r0, h0), P(i + 1, r0, h0), P(i + 1, r1, h1), P(i, r1, h1)], "@" + c, e * (1 if h0 < .02 else 0) + V(0, 1, 0))
    g.turn(0, .003, 0, [(0, 0), (.050, 0), (.052, .019), (.057, .021), (.058, .0195)], "bl_biala", 30); g.turn(0, .0035, 0, [(0, 0), (.049, 0)], "czarny", 30)
    g.tube([V(0, .004, 0), V(0, .52, 0)], .0055, "bl_biala", 10); g.ball(0, .525, 0, .011, .011, .011, "zolty", 12, 8)
    for i in range(8):                                       # powiewająca chorągiewka
        a, b = i / 8, (i + 1) / 8; P = lambda k, up: V(.006 + .165 * k, .51 - (.115 * k * .5 if up else .115 - .115 * k * .5), .016 * math.sin(k * 5))
        for s in (1, -1): g.poly([P(a, 0) + V(0, 0, s * .001), P(b, 0) + V(0, 0, s * .001), P(b, 1) + V(0, 0, s * .001), P(a, 1) + V(0, 0, s * .001)], "@bl_czerwona", V(0, 0, s))
    for x, z in ((-.27, -.20), (.25, -.24), (-.30, .16)):    # kępki
        for k in range(5): t = k * 1.3; g.snake([V(x, .018, z), V(x + .010 * math.cos(t), .040, z + .010 * math.sin(t)), V(x + .022 * math.cos(t), .056 + .004 * k, z + .022 * math.sin(t))], [.005, .004, .0015], "bl_zielona", 7)


def golf_ball(g, x, y, z):
    g.ball(x, y + .021, z, .021, .021, .021, "bl_biala", 22, 14)
    for i in range(46):
        h = 1 - 2 * (i + .5) / 46; t = i * 2.39996; q = math.sqrt(1 - h * h); e = V(q * math.cos(t), h, q * math.sin(t)); g.turn(*(V(x, y + .021, z) + e * .0207), [(.0024, 0), (0, .0006)], "tk_szary", 6, tuple(e))


@item
def minigolf(g):
    """Zestaw do minigolfa: dołek, kij, piłeczka, zero toru."""
    green(g); golf_ball(g, .20, .022, .16)
    with g.at((.262, .022, .185), rz=6, rx=0, ry=62): putter(g)


@item
def minigolf_kij(g):
    putter(g)


@item
def minigolf_dolek(g):
    green(g)


@item
def minigolf_pileczka(g):
    golf_ball(g, 0, 0, 0)


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        g = G(n)
        ALL[n](g)
        for key in ("b", "d"):
            assert not g.tri[key], f"{n}: ścianki bez materiału"
        g.scale_uv()
        if n not in ("hak_grot", "banknot", "smar_plama"):   # dół dokładnie na ziemi
            d = min(q[1] for v in g.mat.values() for q in v)
            for m, v in g.mat.items():
                g.mat[m] = [(q[0], q[1] - d, *q[2:]) for q in v]
        g.write(f"{OUT}/{n}.glb")
        print(n, sum(len(v) for v in g.mat.values()) // 3, "trójkątów")


if __name__ == "__main__":
    main()
