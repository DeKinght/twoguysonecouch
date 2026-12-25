"""Gładkie powierzchnie z siatek punktów: wspólne klocki dla mebli (build.py) i budynków (tools/buildings/*.py)."""
import math
import random

import numpy as np

TAU = math.tau


def V(*a):
    return np.array(a, float)


def unit(a):
    a = np.asarray(a, float); return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


def cat(pts, k=6, closed=False):
    """Gęsta krzywa Catmulla-Roma (dowolny wymiar)."""
    q = [np.asarray(p, float) for p in pts]; q = [q[-1]] + q + q[:2] if closed else [2 * q[0] - q[1]] + q + [2 * q[-1] - q[-2]]; C = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        C += [.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for t in (i / k for i in range(k))]
    return np.array(C if closed else C + [q[-2]])


def skin(g, P, slot, closed=True, out=None, caps=False):
    """P[wiersz][kolumna] -> gładka siatka. slot = nazwa albo funkcja(wiersz, kolumna); out = punkt w środku bryły (albo tablica środków wierszy)."""
    P = np.asarray(P, float); m, n = P.shape[:2]; mid = P.mean(1, keepdims=True) if closed and out is None else None
    du = (np.roll(P, -1, 1) - np.roll(P, 1, 1)) if closed else np.gradient(P, axis=1); dv = np.gradient(P, axis=0); N = np.cross(du, dv); bad = np.linalg.norm(N, axis=-1) < 1e-10; N = unit(N)
    ref = P - mid if mid is not None else P - np.asarray(out, float) if out is not None else np.broadcast_to(V(0, 1, 0), P.shape)
    if np.sum(np.sum(N * ref, -1)[~bad]) < 0:
        N = -N
    for i in range(m):
        if bad[i].any():
            N[i][bad[i]] = unit(N[i - 1 if i else 1].mean(0))
    for i in range(m - 1):
        for j in range(n if closed else n - 1):
            ix = [(i, j), (i, (j + 1) % n), (i + 1, (j + 1) % n), (i + 1, j)]; ns = [N[a] for a in ix]; g.poly([P[a] for a in ix], "@" + (slot(i, j) if callable(slot) else slot), sum(ns), normals=ns)
    if caps:
        for i, s in ((0, -1), (-1, 1)):
            c = P[i].mean(0); d = unit(c - P[1 if i == 0 else -2].mean(0)); g.poly(list(P[i]), "@" + (slot(i % (m - 1), 0) if callable(slot) else slot), d)


def rings(prof, n=24, k=4, sq=1.0):
    """Przekroje eliptyczne [(środek, u, v)] wygładzone krzywą: u, v = wektory półosi; sq < 1 = bardziej kwadratowe."""
    C = cat([np.concatenate([np.asarray(a, float) for a in q]) for q in prof], k); t = np.linspace(0, TAU, n, endpoint=False); c, s = np.cos(t), np.sin(t); c, s = np.sign(c) * np.abs(c) ** sq, np.sign(s) * np.abs(s) ** sq
    return C[:, None, 0:3] + c[None, :, None] * C[:, None, 3:6] + s[None, :, None] * C[:, None, 6:9]


def lathe(g, o, prof, slot, n=32, k=4, axis=(0, 1, 0), smooth=True):
    """Bryła toczona o gładkim profilu [(r, h)]; slot jak w skin."""
    w = unit(axis); u = unit(np.cross(w, (0, 0, 1) if abs(w[2]) < .9 else (1, 0, 0))); v = np.cross(w, u); Q = cat(prof, k) if smooth else np.array(prof, float); t = np.linspace(0, TAU, n, endpoint=False)
    P = np.asarray(o, float) + np.maximum(Q[:, 0], 0)[:, None, None] * (np.cos(t)[None, :, None] * u + np.sin(t)[None, :, None] * v) + Q[:, 1][:, None, None] * w
    m = np.asarray(o, float) + Q[:, 1].mean() * w; skin(g, P, slot, True, m)


def strand(g, p, d, l, w, slot, droop=.4, side=None, n=6, flat=.45):
    """Kosmyk sierści: płaski, zwężany, opada pod własnym ciężarem."""
    d = unit(d); side = unit(np.cross(d, (0, 1, 0)) if side is None else side); up = np.cross(side, d); R = []
    for t, k in ((0, .75), (.35, 1.0), (.7, .62), (1, .04)):
        c = np.asarray(p, float) + d * l * t + V(0, -1, 0) * droop * l * t * t; R.append([c + side * w * k * math.cos(TAU * j / n) + up * w * flat * k * math.sin(TAU * j / n) for j in range(n)])
    skin(g, R, slot)


def feather(g, o, d, up, l, w, slot, bend=.12, n=8):
    """Pióro: wypukłe, z zaokrąglonym końcem i stosiną."""
    d, up = unit(d), unit(up); s = unit(np.cross(d, up)); up = np.cross(s, d); R = []
    for t, k in ((0, .30), (.12, .62), (.35, .95), (.62, 1.0), (.82, .80), (.94, .45), (1.0, .06)):
        c = np.asarray(o, float) + d * l * t + up * l * bend * math.sin(math.pi * t * .9); R.append([c + s * w * k * math.cos(TAU * j / n) + up * w * .22 * k * math.sin(TAU * j / n) for j in range(n)])
    skin(g, R, slot)


def tube(g, pts, r, slot, n=12, k=6, wob=None, caps=True):
    """Rura po gładkiej krzywej; r = liczba albo lista promieni w punktach; wob(i) = mnożnik promienia (pierścienie)."""
    r = [r] * len(pts) if np.isscalar(r) else list(r); C = cat([np.append(np.asarray(p, float), q) for p, q in zip(pts, r)], k); c, rr = C[:, :3], C[:, 3]; T = unit(np.gradient(c, axis=0)); u = unit(np.cross(T[0], (.13, .2, 1) if abs(T[0][2]) < .8 else (1, .2, 0))); R = []
    for i, t in enumerate(T):
        u = unit(u - t * np.dot(u, t)); v = np.cross(t, u); q = rr[i] * (wob(i) if wob else 1); R.append([c[i] + (u * math.cos(TAU * j / n) + v * math.sin(TAU * j / n)) * q for j in range(n)])
    skin(g, R, slot, True, None, caps)


def pile(g, x0, x1, z0, z1, h, slot, n=14, m=18):
    """Kopczyk na prostokącie: h(u, v) dla u, v w 0..1; brzegi schodzą na dół."""
    X, Z = np.linspace(x0, x1, n + 1), np.linspace(z0, z1, m + 1); skin(g, [[V(x, h((x - x0) / (x1 - x0), (z - z0) / (z1 - z0)), z) for x in X] for z in Z], slot, False)


def ice_block(g, x0, x1, y0, y1, z0, z1, slot, seed=1, k=.05):
    """Bryła lodu: krzywe, obłe ściany jak po dłucie."""
    r = random.Random(seed); n, m = 28, 10; cx, cz, hx, hz = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2; a, b, c = (r.uniform(0, TAU) for _ in range(3)); R = []
    for i in range(m + 1):
        t = i / m; e = 1 - .10 * max(0, (t - .82) / .18) ** 2 - .03 * max(0, (.1 - t) / .1); y = y0 + (y1 - y0) * t; row = []
        for j in range(n):
            q = TAU * j / n; u, v = math.cos(q), math.sin(q); s = max(abs(u), abs(v)) ** .82 * 1.0; u, v = (np.sign(u) * abs(u) ** .28, np.sign(v) * abs(v) ** .28); w = e * (1 - k * (.5 + .5 * math.sin(3 * q + a + t * 4)) - k * .6 * (.5 + .5 * math.sin(5 * q + b - t * 7))); row.append(V(cx + hx * u * w, y, cz + hz * v * w))
        R.append(row)
    top = [[V(cx, y1 + .01, cz) + (p - V(cx, y1, cz)) * f + V(0, .010 * (1 - f), 0) for p in R[-1]] for f in (.85, .5, .02)]; skin(g, R + top, slot, True, V(cx, (y0 + y1) / 2, cz))


def tape_over(g, P, spine, c, ang, half, w, slot, lift=.002, wall=0.0, n=56, m=8, seed=1):
    """Taśma przyklejona do ściany i naciągnięta na rurę (banana): spine = [(u, v, d, r)], P(u, v, d) -> punkt w świecie, c = środek taśmy,
    ang = jej kierunek [rad]. Od ściany idzie prosto do stycznej, dalej leży na krzywiźnie; końce urwane."""
    S = cat(spine, 10); e, o = np.array([math.cos(ang), math.sin(ang)]), np.array([-math.sin(ang), math.cos(ang)]); r = random.Random(seed); c = np.asarray(c, float); jag = [(r.uniform(-1, 1) * w * .07, r.uniform(-1, 1) * w * .07) for _ in range(m + 1)]; G = []
    for j in range(m + 1):
        t = w * (j / m - .5); s = np.linspace(-half + jag[j][0], half + jag[j][1], n + 1); q = c + s[:, None] * e + t * o; h = np.full(n + 1, float(wall))
        for u, v, d, k in S:
            x = k * k - (q[:, 0] - u) ** 2 - (q[:, 1] - v) ** 2; ok = x > 0; h[ok] = np.maximum(h[ok], d + np.sqrt(x[ok]))
        up = np.nonzero(h > wall + 1e-6)[0]
        if len(up):
            top = h.max() - wall; a, b = max(0, np.searchsorted(s, s[up[0]] - .45 * top) - 1), min(n, np.searchsorted(s, s[up[-1]] + .45 * top) + 1); hull = []
            for i in range(a, b + 1):                                       # naciągnięta: górna otoczka wypukła
                while len(hull) > 1 and (h[hull[-1]] - h[hull[-2]]) * (s[i] - s[hull[-2]]) <= (h[i] - h[hull[-2]]) * (s[hull[-1]] - s[hull[-2]]):
                    hull.pop()
                hull.append(i)
            h[a:b + 1] = np.interp(s[a:b + 1], s[hull], h[hull])
            h = np.convolve(np.pad(h, 1, "edge"), (.25, .5, .25), "valid")
        G.append([(q[i], h[i]) for i in range(n + 1)])
    mid = P(c[0], c[1], wall)
    for z, s in ((lift, -1), (lift * .35, 1)):
        far = P(c[0], c[1], wall + s * 40 * half); skin(g, [[P(a[0], a[1], h + z) for a, h in row] for row in G], slot, False, far)
