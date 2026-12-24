"""Kafle ulic 9 x 9 m, estakada (filar, latarnia, portal tunelu), zapory, ogrodzenia zakładów i płotek działkowy.

Kafle mają osobny materiał (shaders/road.gdshader): slot "black" = jezdnia (UV2 = miejsce na kaflu, UV.y = warstwa maski
pasów z marks()), "stone" = krawężnik (UV2.x = metry wzdłuż), "concrete" = pas chodnika. Asfalt y = 0, wierzch krawężnika 3,5 cm.
"""
import math

import numpy as np
from PIL import Image

import fittings as F
from kit import Decor, V, unit
from port import D, L, beam, flood, lab

K = 3.3           # lico krawężnika od osi ulicy (żółta linia na 2,7)
TOP = .035
LAYERS = ["prosta", "pasy", "zakret", "t", "krzyz"]


# --- maski pasów: R = biały, G = żółty, B = ślady kół --------------------------------------------------
def marks(path, px=1024):
    c = (np.arange(px) + .5) / px * 9 - 4.5
    X, Z = np.meshgrid(c, c)
    aa = 9 / px
    cover = lambda d: np.clip(.5 - d / aa, 0, 1)
    rect = lambda x0, x1, z0, z1: cover(np.maximum(np.abs(X - (x0 + x1) / 2) - (x1 - x0) / 2, np.abs(Z - (z0 + z1) / 2) - (z1 - z0) / 2))

    def arc(cx, cz, r, qx, qz, w=.09):      # ćwiartka okręgu po stronie (qx, qz) od środka
        d = np.abs(np.hypot(X - cx, Z - cz) - r) - w
        return cover(np.maximum(d, np.maximum(-(X - cx) * qx, -(Z - cz) * qz)))
    dash = lambda ks: np.max([rect(-.09, .09, k - .45, k + .45) for k in ks], 0)
    yl = lambda x, a, b: rect(x - .09, x + .09, a, b)
    yh = lambda z, a, b: rect(a, b, z - .09, z + .09)
    ALL = (-3.6, -1.8, 0, 1.8, 3.6)
    track = lambda U: sum(np.exp(-((np.abs(U) - q) / .32) ** 2) for q in (.75, 2.05))
    corner = lambda sx, sz: arc(sx * 4.5, sz * 4.5, 1.8, -sx, -sz)
    M = lambda *a: np.max(a, 0)
    stop = M(rect(2.55, 2.85, -2.6, -.09), *[rect(2.61, 2.79, a, a + .45) for a in (.45, 1.35, 2.25)], rect(2.61, 4.05, -.09, .09))
    R = np.hypot(X - 4.5, Z - 4.5)
    out = [
        (dash(ALL), M(yl(-2.7, -4.5, 4.5), yl(2.7, -4.5, 4.5)), track(X)),
        (M(*[rect(x - .315, x + .315, -1.35, 1.35) for x in (-2.7, -1.35, 0, 1.35, 2.7)]),
         M(*[yl(s * 2.7, a, b) for s in (-1, 1) for a, b in ((-4.5, -1.95), (1.95, 4.5))]), track(X)),
        (M(rect(-.09, .09, 1.35, 2.25), rect(-.09, .09, 3.15, 4.05), rect(1.35, 2.25, -.09, .09), rect(3.15, 4.05, -.09, .09), arc(.45, .45, .45, -1, -1)),
         M(yl(-2.7, -1.35, 4.5), yh(-2.7, -1.35, 4.5), arc(-1.35, -1.35, 1.35, -1, -1), corner(1, 1)), track(np.where(R < 9, R - 4.5, 9))),
        (M(dash(ALL), stop), M(yl(-2.7, -4.5, 4.5), corner(1, 1), corner(1, -1)), np.maximum(track(X), track(Z) * (X > 0) * .8)),
        (M(dash(ALL), stop, stop[::-1, ::-1]), M(*[corner(a, b) for a in (-1, 1) for b in (-1, 1)]), np.maximum(track(X), track(Z)) * .9),
    ]
    img = np.concatenate([np.stack([np.clip(a, 0, 1) for a in t], -1) for t in out], 1)
    Image.fromarray((img * 255).astype(np.uint8)).save(path)


def noise_map(path, px=512):
    """Szum do shaderów ulic i brył (kafelkuje się): R = szum wartości, 128 komórek na bok; G = odległość od pęknięcia
    (0-25 cm) na kaflu 24 x 24 m. Z tekstury jest kilka razy taniej niż liczony w każdym pikselu."""
    rng = np.random.default_rng(5)

    def value(cells):
        t = (np.arange(px) + .5) / px * cells
        i, f = np.floor(t).astype(int) % cells, t % 1
        f, j, g = f * f * (3 - 2 * f), (i + 1) % cells, rng.random((cells, cells))
        a = g[np.ix_(i, i)] * (1 - f) + g[np.ix_(i, j)] * f
        b = g[np.ix_(j, i)] * (1 - f) + g[np.ix_(j, j)] * f
        return a * (1 - f[:, None]) + b * f[:, None]
    n = value(14) + .22 * value(62) + .07 * value(216)
    d = lambda ax: (np.roll(n, -1, ax) - np.roll(n, 1, ax)) / 2 * px / 24
    crack = np.clip(np.abs(n - .66) / np.maximum(np.hypot(d(0), d(1)), .05) / .25, 0, 1)
    img = np.stack([value(128), crack, np.zeros((px, px))], -1)
    Image.fromarray((img * 255 + .5).astype(np.uint8)).save(path)


# --- kafle ---------------------------------------------------------------------------------------------
def curb(g, pts):
    """Krawężnik z fazą wzdłuż łamanej (jezdnia po lewej stronie kierunku marszu); UV2.x = metry."""
    pts = [V(p[0], 0, p[1]) for p in pts]
    N = []
    for i in range(len(pts)):
        d = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
        N.append(V(-d[2], 0, d[0]))
    prof = [(0, -.02), (0, TOP - .014), (.02, TOP), (.14, TOP)]
    s = 0.0
    for i in range(len(pts) - 1):
        w = float(np.linalg.norm(pts[i + 1] - pts[i]))
        for (a, y0), (b, y1) in zip(prof, prof[1:]):
            q = [pts[i] + N[i] * a + V(0, y0, 0), pts[i + 1] + N[i + 1] * a + V(0, y0, 0), pts[i + 1] + N[i + 1] * b + V(0, y1, 0), pts[i] + N[i] * b + V(0, y1, 0)]
            up = V(0, 1, 0) if y1 == y0 else (-N[i] if a == b else unit(V(0, 1, 0) - N[i]))
            g.poly(q, "stone", up, uv2=[(s, a), (s + w, a), (s + w, b), (s, b)])
        s += w
    return [p + n * .14 + V(0, TOP, 0) for p, n in zip(pts, N)]


def pave(g, pts):
    pts = [V(*p) for p in pts]
    g.poly(pts, "concrete", V(0, 1, 0))


def grate(g, x, z):
    """Wpust uliczny przy krawężniku."""
    g.box(x - .2, x + .2, 0, .004, z - .31, z + .31, "rubber")
    for a, b, c, d in ((x - .2, x - .17, z - .31, z + .31), (x + .17, x + .2, z - .31, z + .31), (x - .17, x + .17, z - .31, z - .28), (x - .17, x + .17, z + .28, z + .31)):
        g.box(a, b, 0, .014, c, d, D)
    for i in range(8):
        q = z - .245 + i * .07
        g.box(x - .17, x + .17, 0, .012, q - .012, q + .012, D)


def manhole(g, x, z):
    F.lathe(g, (x, 0, z), V(0, 1, 0), [(.40, 0), (.40, .008), (.335, .008), (.33, .003), (.32, .003), (.315, .009), (0, .009)], D, 28)
    for r in (.10, .19, .27):
        F.lathe(g, (x, .008, z), V(0, 1, 0), [(r + .012, 0), (r + .008, .005), (r - .008, .005), (r - .012, 0)], D, 24)
    for i in range(8):
        a = math.tau * i / 8
        d = V(math.cos(a), 0, math.sin(a))
        g.bar(V(x, .009, z) + d * .11, V(x, .009, z) + d * .27, .009, D)


def ulica(name, layer, extra=()):
    g = Decor(name)
    g.road = True
    i = LAYERS.index(layer)
    n = 3
    for a in range(n):
        for b in range(n):
            x0, x1, z0, z1 = [-4.5 + 9 * q / n for q in (a, a + 1, b, b + 1)]
            uv = lambda x, z: ((x + 4.5) / 9, (z + 4.5) / 9)
            g.poly([V(x0, 0, z0), V(x0, 0, z1), V(x1, 0, z1), V(x1, 0, z0)], "black", V(0, 1, 0), rnd=(i + .5) / 8, uv2=[uv(x0, z0), uv(x0, z1), uv(x1, z1), uv(x1, z0)])

    def side(s):                         # prosty pas chodnika wzdłuż Z
        e = curb(g, [(s * K, s * z) for z in np.linspace(4.5, -4.5, 7)])
        pave(g, [e[0], e[-1], (s * 4.5, TOP, -s * 4.5), (s * 4.5, TOP, s * 4.5)])

    def island(sx, sz):                  # narożnik skrzyżowania
        a = [(sx * 4.5 - sx * (4.5 - K) * math.cos(q), sz * 4.5 - sz * (4.5 - K) * math.sin(q)) for q in np.linspace(0, math.pi / 2, 10)]
        a = a if sx * sz > 0 else a[::-1]
        e = curb(g, a)
        pave(g, e + [(sx * 4.5, TOP, sz * 4.5)])
    if layer in ("prosta", "pasy"):
        side(1), side(-1)
    elif layer == "t":
        side(-1), island(1, 1), island(1, -1)
    elif layer == "krzyz":
        [island(a, b) for a in (-1, 1) for b in (-1, 1)]
    else:
        island(1, 1)
        r = K - 1.35                    # współśrodkowo z żółtą linią
        c = -K + r
        p = [(-K, z) for z in np.linspace(4.5, c, 5)] + [(c - r * math.cos(q), c - r * math.sin(q)) for q in np.linspace(0, math.pi / 2, 9)][1:-1] + [(x, -K) for x in np.linspace(c, 4.5, 5)]
        e = curb(g, p[::-1])
        o = [V(-4.5, TOP, max(-4.5, q[2])) if q[2] > c + .01 else (V(max(-4.5, q[0]), TOP, -4.5) if q[0] > c + .01 else V(-4.5, TOP, -4.5)) for q in e]
        for a, b, d, f in zip(e, e[1:], o[1:], o):
            pave(g, [a, b, d, f] if np.linalg.norm(d - f) > 1e-6 else [a, b, d])
    for kind, x, z in extra:
        (grate if kind == "g" else manhole)(g, x, z)
    return g


# --- estakada ------------------------------------------------------------------------------------------
def filar(name):
    """Filar z oczepem; y = 0 to spód dźwigara, trzon schodzi 11,5 m w dół (ziemia zasłania resztę). Jezdnia wzdłuż Z."""
    g = Decor(name)
    s = "concrete"
    P = [(-3.8, -.25), (3.8, -.25), (3.8, -.75), (1.3, -1.9), (-1.3, -1.9), (-3.8, -.75)]
    for z in (-1, 1):
        g.poly([V(x, y, z * .95) for x, y in P], s, V(0, 0, z))
        g.poly([V(x * .93, y * .9 - .1, z * .99) for x, y in P], s, V(0, 0, z))
    for (a, b), (c, d) in zip(P, P[1:] + P[:1]):
        n = V(d - b, a - c, 0)
        g.poly([V(a, b, -.95), V(c, d, -.95), V(c, d, .95), V(a, b, .95)], s, -n if np.dot(n, V((a + c) / 2, (b + d) / 2 + 1, 0)) < 0 else n)
    for a, b, e in ((-2.0, -4.6, 0), (-4.75, -7.4, 0), (-7.55, -11.5, 0)):       # trzon z bruzdami roboczymi i fazami
        F.lathe(g, (0, a, 0), V(0, -1, 0), [(1.0, 0), (1.06, .05), (1.06, a - b - .05), (1.0, a - b)], s, 8)
        g.cyl(0, 0, b - .16, a + .1, .98, s, 8, cap=False)
    for x in (-2.6, -.9, .9, 2.6):          # łożyska
        g.box(x - .35, x + .35, -.25, -.1, -.35, .35, s)
        g.box(x - .28, x + .28, -.1, 0, -.28, .28, "rubber")
        g.box(x - .32, x + .32, -.03, .02, -.32, .32, L)
    F.sweep(g, [V(3.0, .1, 1.15), V(3.0, -1.2, 1.15), V(1.15, -2.2, 1.15), V(1.15, -11.4, 1.15)], .09, L, 9, .3)   # rura spustowa
    for y in (-3.4, -5.6, -7.8):
        g.box(1.0, 1.3, y, y + .07, .9, 1.27, D)
    lab(g, (0, -6.2, 1.03), .6, .6, "clear")
    return g


def lampa(name):
    """Podwójna latarnia na barierze środkowej estakady."""
    g = Decor(name)
    g.bx(0, 0, 0, .34, .05, .34, D)
    g.rod((0, 0, 0), (0, 7.6, 0), .095, L, 12, .055)
    for s in (-1, 1):
        F.sweep(g, [V(0, 7.0, 0), V(s * .25, 7.8, 0), V(s * 2.3, 8.15, 0)], .04, L, 8, .5)
        g.box(*sorted((s * 1.9, s * 2.75)), 8.1, 8.22, -.15, .15, D)
        g.box(*sorted((s * 1.98, s * 2.68)), 8.07, 8.1, -.11, .11, "lamp")
        for q in (-.13, .13):
            g.rod((s * .13, .04, q), (s * .13, .1, q), .02, D, 6)
    return g


def tunel(name, w=6.4, y=7.0):
    """Portal tunelu, +Z = wyjazd; jezdnia na wysokości y."""
    g = Decor(name)
    X, H, r = 12.0, 15.2, 5.6
    arch = [V(-w, y - 1.4, 0), V(-w, y + 1.2, 0)] + [V(-w * math.cos(q), y + 1.2 + r * math.sin(q), 0) for q in np.linspace(0, math.pi, 17)][1:-1] + [V(w, y + 1.2, 0), V(w, y - 1.4, 0)]
    f = V(0, 0, 1.2)
    top = lambda p: V(p[0] / w * X if abs(p[0]) > w - .01 else p[0] * X / w, H, 0)
    for a, b in zip(arch, arch[1:]):
        A, B = (V(-X, a[1], 0) if a[0] <= -w + .01 else top(a)), (V(-X, b[1], 0) if b[0] <= -w + .01 and b[1] < y + 1.3 else top(b))
        if a[0] >= w - .01:
            A = V(X, a[1], 0)
        if b[0] >= w - .01:
            B = V(X, b[1], 0)
        g.poly([a + f, b + f, B + f, A + f], "stone", V(0, 0, 1))
        m = V(-(a[0] + b[0]) / 2, y + 1 - (a[1] + b[1]) / 2, 0)
        g.poly([a + f, b + f, b - f * 3, a - f * 3], "concrete", m)
        d = lambda p: V(p[0], p[1] - y - 1.2, 0) / max(1e-6, float(np.hypot(p[0], p[1] - y - 1.2)))
        if a[1] >= y + 1.19 and b[1] >= y + 1.19:      # kamienny łuk z klinów
            g.hexa([[[p + d(p) * (.0 + .75 * j) + f * (.98 + .16 * k) for k in (0, 1)] for j in (0, 1)] for p in (a + (b - a) * .02, b - (b - a) * .02)], "concrete")
    for s in (-1, 1):
        for a, b in ((V(s * w, y + 1.2, 0), V(s * X, H, 0)),):
            g.poly([a + f, V(s * X, y + 1.2, 1.2), b + f], "stone", V(0, 0, 1))
        g.box(*sorted((s * X, s * (X - .9))), -1, H + .5, -.6, 1.7, "concrete")
        for q in range(4):
            g.box(*sorted((s * (X + .08), s * (X - .98))), 2.5 + q * 3.6, 2.65 + q * 3.6, -.7, 1.8, "stone")
        g.poly([V(s * X, H, 1.2), V(s * (X + 9), 2, 5.5), V(s * (X + 9), -2, 5.5), V(s * X, -2, 1.2)], "stone", V(-s * .3, 0, 1))
        beam(g, (s * X, H + .1, 1.1), (s * (X + 9), 2.1, 5.4), .7, .35, "concrete")
        for z in (-.4, -1.8, -3.0):
            g.box(*sorted((s * 3.4, s * 3.9)), y + 5.6, y + 5.72, z - .35, z + .35, "lamp")
        F.lathe(g, (s * 9.2, y + 4.2, 1.2), V(0, 0, 1), [(.7, 0), (.7, .16), (.55, .2), (.55, .06), (0, .06)], D, 22)
    g.box(-X, X, -2, y - 1.3, -.4, 1.2, "stone")
    g.box(-X - .3, X + .3, H, H + .45, -.7, 1.6, "concrete")
    g.box(-X, X, y - 2, H, -3.6, -3.5, "rubber")
    g.quad((0, H - 1.0, 1.24), 9.6, 1.2, "sign_ind", .3)
    g.hit = [-1, 1, 0, 1, -1, 1]
    return g


# --- zapora na końcu ulicy -----------------------------------------------------------------------------
def zapora(name):
    g = Decor(name)
    g.crisp = True
    for x in (-3.7, -1.25, 1.25, 3.7):
        g.box(x - .045, x + .045, .05, 1.28, -.045, .045, L)
        g.box(x - .3, x + .3, .0, .07, -.42, .42, "rubber")
        g.bar((x, .85, -.04), (x, .06, -.38), .05, L)
        for s in (-1, 1):
            g.ball((x + .02 * s, .13, s * .27), (.24, .09, .14), "sand", 2)
        F.lathe(g, (x, 1.28, 0), V(0, 1, 0), [(.07, 0), (.07, .06), (.05, .07)], D, 10)
        g.cyl(x, 1.42, -.05, .05, .1, "lamp", 16, axis="z")
        g.ring((x, 1.42, 0), .1, .018, "yellow", 16, "z")
    for y, o in ((.82, 0), (.34, 1)):
        for k in range(9):
            a, b = -4.05 + k * .9, -4.05 + (k + 1) * .9
            c = "red" if (k + o) % 2 == 0 else "white"
            q = lambda x, sk: V(x + sk, 0, 0)
            sk = .12
            a0, b0 = (a if k else a + sk), (b if k < 8 else b - sk)
            g.hexa([[[V(xx + (sk if j else -sk) * (1 if 0 < e < 9 else 0), y + j * .27, .05 + .03 * m) for m in (0, 1)] for j in (0, 1)] for xx, e in ((a0, k), (b0, k + 1))], c, bevel=0)
        for x in (-3.7, -1.25, 1.25, 3.7):
            for v in (.07, .2):
                g.rod((x, y + v, .08), (x, y + v, .095), .02, L, 6)
    return g


def tablica(name, slot):
    g = Decor(name)
    for x in (-.95, .95):
        g.rod((x, 0, -.05), (x, 2.75, -.05), .04, L, 10)
        g.cyl(x, -.05, 0, .1, .13, "concrete")
        g.cyl(x, -.05, 2.75, 2.78, .045, D)
        for y in (1.95, 2.45):
            g.box(x - .07, x + .07, y - .03, y + .03, -.1, -.0, D)
    F.rb(_front(g), -1.2, 1.2, 1.7, 2.7, 0, .03, D, .012)
    g.box(-1.17, 1.17, 1.73, 2.67, .03, .036, "black")
    g.box(-1.12, 1.12, 1.78, 2.62, .036, .042, slot)
    for x in (-1.05, 1.05):
        for y in (1.85, 2.55):
            g.rod((x, y, .042), (x, y, .05), .018, L, 6)
    return g


class _front:
    """Płaszczyzna z = 0 widziana od +Z (układ u, v, d jak w fittings)."""
    def __init__(self, g):
        self.g, self.used = g, []

    def P(self, u, v, d=0.0):
        return V(u, v, d)


# --- ogrodzenia (odcinek od z = 0 do z = długość modułu; gra skaluje długość) ---------------------------
def beton(name, full=True):
    """Płot z płyt żelbetowych, 2 m: słupek i cztery płyty z płycinami; full=False - sam słupek na koniec."""
    g = Decor(name)
    g.crisp = True
    s = "concrete"
    g.box(-.1, .1, 0, 2.06, -.09, .09, s)
    g.poly([V(-.1, 2.06, -.09), V(.1, 2.06, -.09), V(0, 2.13, 0)], s, V(0, 1, -1))
    g.poly([V(-.1, 2.06, .09), V(.1, 2.06, .09), V(0, 2.13, 0)], s, V(0, 1, 1))
    for q in (-1, 1):
        g.poly([V(q * .1, 2.06, -.09), V(q * .1, 2.06, .09), V(0, 2.13, 0)], s, V(q, 1, 0))
    if not full:
        return g
    for i in range(4):
        y = .02 + i * .5
        g.box(-.035, .035, y, y + .5, .08, 1.92, s)
        for q in (-1, 1):
            if i < 3:                    # wypukła rama i dwie płyciny
                for a, b, c, d in ((y + .02, y + .08, .12, 1.88), (y + .41, y + .47, .12, 1.88), (y + .08, y + .41, .12, .19), (y + .08, y + .41, .965, 1.035), (y + .08, y + .41, 1.81, 1.88)):
                    g.box(*sorted((q * .035, q * .055)), a, b, c, d, s)
            else:
                for k in range(6):       # ażurowa góra jako pionowe żebra
                    z = .25 + k * .3
                    g.box(*sorted((q * .035, q * .06)), y + .06, y + .43, z - .05, z + .05, s)
    g.box(-.055, .055, 2.0, 2.05, .08, 1.92, s)
    return g


def siatka(name, full=True):
    """Płot z siatki, 2,5 m: słupek z odkosem, cokół, linki naciągowe, trzy rzędy drutu kolczastego. Samą siatkę kładzie gra."""
    g = Decor(name)
    g.crisp = True
    g.rod((0, 0, 0), (0, 2.03, 0), .035, D, 10)
    g.rod((0, 2.0, 0), (.24, 2.34, 0), .025, D, 7)
    g.cyl(0, 0, 0, .27, .12, "concrete", 10)
    if not full:
        return g
    g.box(-.09, .09, 0, .24, .03, 2.47, "concrete")
    for y in (.3, 1.1, 1.95):
        g.rod((.0, y, 0), (.0, y, 2.5), .008, L, 4)
        g.box(-.045, .045, y - .025, y + .025, -.045, .045, L)
        g.rod((0, y, .14), (0, y, .24), .02, L, 6)
    for k, t in enumerate((.35, .68, 1.0)):
        x, y = .24 * t, 2.0 + .34 * t
        g.rod((x, y, 0), (x, y - .01, 2.5), .006, L, 3)
        for i in range(5):
            z = .2 + i * .5 + k * .12
            g.bar((x - .03, y - .03, z), (x + .03, y + .03, z + .02), .007, L)
            g.bar((x - .03, y + .03, z + .02), (x + .03, y - .03, z), .007, L)
    return g


def brama_slup(name):
    g = Decor(name)
    g.box(-.12, .12, 0, 2.3, -.12, .12, D)
    g.box(-.15, .15, 2.3, 2.34, -.15, .15, D)
    g.poly([V(-.15, 2.34, -.15), V(.15, 2.34, -.15), V(.15, 2.34, .15), V(-.15, 2.34, .15)], D, V(0, 1, 0))
    g.box(-.2, .2, 0, .06, -.2, .2, "concrete")
    F.lathe(g, (0, 2.34, 0), V(0, 1, 0), [(.07, 0), (.07, .05), (.055, .06), (.055, .17), (.03, .21), (0, .22)], "lamp", 12)
    for s in (-1, 1):
        for y in (.25, 1.85):
            g.box(-.05, .05, y, y + .12, *sorted((s * .12, s * .17)), L)
        lab(g, (0, 1.45, s * .125), .2, .2, "cctv", (0, 0, s))
    for i in range(3):
        g.box(-.125, .125, .3 + i * .3, .45 + i * .3, -.125, .125, "yellow")
    return g


def brama_skrzydlo(name, W=6.0):
    """Skrzydło bramy przesuwnej wzdłuż +Z (siatkę kładzie gra)."""
    g = Decor(name)
    for y, t in ((.15, .1), (1.85, .06)):
        g.box(-.04, .04, y - t / 2, y + t / 2, 0, W, D)
    for i in range(5):
        z = .03 + (W - .06) * i / 4
        g.box(-.03, .03, .15, 1.85, z - .03, z + .03, D)
        if i < 4:
            g.rod((0, .2, z + .03), (0, 1.8, z + W / 4 - .03), .018, D, 6)
    for z in (.9, 2.4):                # wózki rolkowe
        g.box(-.09, .09, 0, .05, z - .3, z + .3, D)
        for q in (-.15, .15):
            g.rod((-.05, .075, z + q), (.05, .075, z + q), .045, L, 12)
    g.box(-.02, .02, .06, .09, 0, W, L)
    for q in (-1, 1):
        lab(g, (q * .045, 1.25, W / 2 + .5), .5, .5, "clear", (q, 0, 0))
        lab(g, (q * .045, 1.25, W / 2 - .5), .5, .5, "cctv", (q, 0, 0))
    g.box(-.035, .035, .95, 1.55, W / 2 - .85, W / 2 + .85, L)
    return g


def szlaban(name):
    """Podniesiony szlaban: słupek z napędem, ramię w pasy w stronę +X, przeciwwaga."""
    g = Decor(name)
    g.box(-.22, .22, 0, .05, -.2, .2, "concrete")
    F.rb(_front(g), -.17, .17, .05, 1.02, -.15, .15, "white", .02)
    g.box(-.19, .19, 1.02, 1.07, -.17, .17, "red")
    g.box(-.13, .13, .15, .85, .15, .165, "white")
    g.rod((.09, .5, .165), (.09, .6, .165), .012, D, 6)
    lab(g, (-.02, .66, .168), .2, .2, "wires")
    g.box(-.12, .12, .5, .52, -.16, -.15, D)
    F.lathe(g, (0, 1.07, 0), V(0, 1, 0), [(.07, 0), (.07, .05), (.055, .06), (.055, .16), (0, .2)], "yellow", 12)
    d = V(math.cos(math.radians(75)), math.sin(math.radians(75)), 0)
    c = V(0, .92, .22)
    g.cyl(0, .92, .14, .24, .1, D, 16, axis="z")
    n = 10
    for k in range(n):
        g.rod(c + d * (.1 + 4.9 * k / n), c + d * (.1 + 4.9 * (k + 1) / n), .05, "red" if k % 2 == 0 else "white", 12)
    g.hexa([[[c - d * (.12 + .5 * i) + V(d[1], -d[0], 0) * j * .11 + V(0, 0, k * .06) for k in (-1, 1)] for j in (-1, 1)] for i in (0, 1)], D)
    F.lathe(g, c + d * 5.0, d, [(.07, 0), (.07, .06), (0, .1)], "red", 10)
    return g


def plotek(name):
    """Drewniany płotek działkowy, 1,5 m wzdłuż +Z."""
    g = Decor(name)
    g.crisp = True
    g.bx(0, -.35, 0, .09, 1.35, .09, "wood_dark")
    for y in (.3, .72):
        g.box(.03, .065, y, y + .08, 0, 1.5, "wood")
    for i in range(9):
        z, h = .14 + i * .16, .92 + g.rng.uniform(-.03, .03)
        x0, x1 = .065, .085
        g.box(x0, x1, .1, h, z - .045, z + .045, "wood")
        g.hexa([[[V(x, h + j * .06, z + k * .045 * (1 - j * .85)) for k in (-1, 1)] for j in (0, 1)] for x in (x0, x1)], "wood", bevel=0)
    return g


R = "flat"
def pas(name):
    """Prosty kafel z gęstym podziałem wzdłuż (co 1 m): gra wygina go w łuki i podjazdy (scripts/levels/road_curves.gd)."""
    g = Decor(name)
    g.road = True
    cuts, across = np.linspace(-4.5, 4.5, 10), [-4.5, -1.5, 1.5, 4.5]
    uv = lambda x, z: ((x + 4.5) / 9, (z + 4.5) / 9)
    for z0, z1 in zip(cuts, cuts[1:]):
        for x0, x1 in zip(across, across[1:]):
            g.poly([V(x0, 0, z0), V(x0, 0, z1), V(x1, 0, z1), V(x1, 0, z0)], "black", V(0, 1, 0), rnd=.5 / 8, uv2=[uv(x0, z0), uv(x0, z1), uv(x1, z1), uv(x1, z0)])
    for s in (1, -1):
        e = curb(g, [(s * K, s * z) for z in cuts[::-1]])
        for a, b in zip(e, e[1:]):
            pave(g, [a, b, (s * 4.5, TOP, b[2]), (s * 4.5, TOP, a[2])])
    return g


MODELS = [("ulica_pas", pas, R), ("ulica_a", lambda n: ulica(n, "prosta"), R), ("ulica_b", lambda n: ulica(n, "prosta", [("g", K - .22, 1.6), ("g", .22 - K, -2.2)]), R),
          ("ulica_c", lambda n: ulica(n, "prosta", [("m", 1.4, -1.7)]), R), ("ulica_pasy", lambda n: ulica(n, "pasy", [("g", K - .22, 3.2), ("g", .22 - K, 3.2)]), R),
          ("ulica_zakret", lambda n: ulica(n, "zakret", [("m", -1.3, 1.5)]), R), ("ulica_t", lambda n: ulica(n, "t", [("m", 1.2, .9), ("g", .22 - K, 2.4)]), R),
          ("ulica_krzyz", lambda n: ulica(n, "krzyz", [("m", -1.1, 1.3), ("m", 1.5, -.9)]), R),
          ("filar", filar, R), ("lampa_estakada", lampa, R), ("tunel", tunel, R), ("zapora", zapora, R),
          ("tablica_a", lambda n: tablica(n, "yellow"), R), ("tablica_b", lambda n: tablica(n, "white"), R),
          ("plot_beton", beton, R), ("plot_siatka", siatka, R),
          ("plot_beton_slup", lambda n: beton(n, False), R), ("plot_siatka_slup", lambda n: siatka(n, False), R), ("brama_slup", brama_slup, R), ("brama_skrzydlo", brama_skrzydlo, R),
          ("szlaban", szlaban, R), ("plotek", plotek, R)]
