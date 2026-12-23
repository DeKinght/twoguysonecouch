"""Proste kształty kolizji dla rzeczy, które stoją w miejscu: rozstawiony sprzęt i gęste siatki Siedziby.

Postać dotykająca siatki z tysiącami trójkątów liczyła zderzenie z każdym z nich - jeden krok fizyki trwał
do 360 ms (rama windy), 130 ms (rampa), 84 ms (dołek minigolfa). Tu każda luźna część (rura, uchwyt, worek)
staje się wypukłą bryłą, a zagięta jest cięta, aż bryły odstają od modelu najwyżej o "tol" z eksportu.

1. godot --headless --path . res://tools/preview/static_shapes.tscn -- export <katalog>    (siatki -> .tri + info.json)
2. python tools/furniture/static_shapes.py <katalog>                                      (-> .json)
3. godot --headless --path . res://tools/preview/static_shapes.tscn -- pack <katalog>      (-> ksztalty.res, hq_ksztalty.res)
Po zmianie modelu Siedziby trzeba to powtórzyć - do tego czasu zmienione siatki mają dawną, wolną kolizję.
Potrzebne: pip install scipy numpy
"""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull, cKDTree

MOST = 20        # wierzchołków na bryłę
MIN_CUT = 0.10   # krótszych części już nie tniemy [m]


def samples(tris, step):
    """Punkty na powierzchni, co ok. `step` m."""
    a, b, c = tris[:, 0], tris[:, 1], tris[:, 2]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * .5
    if area.sum() < 1e-9:
        return tris.reshape(-1, 3)
    n = int(np.clip(area.sum() / step ** 2, 60, 40000))
    rng = np.random.default_rng(1)
    i = rng.choice(len(tris), n, p=area / area.sum())
    u, v = rng.random((2, n))
    f = u + v > 1
    u[f], v[f] = 1 - u[f], 1 - v[f]
    return np.concatenate([a[i] + (b - a)[i] * u[:, None] + (c - a)[i] * v[:, None], tris.reshape(-1, 3)])


def hull(points):
    """Wierzchołki bryły (najwyżej MOST, od najbardziej wystających); płaskie dostają 1 cm grubości."""
    lo, hi = points.min(0), points.max(0)
    thin = hi - lo < .01
    if thin.any():
        points = np.concatenate([points - thin * .005, points + thin * .005])
    h = points[ConvexHull(points, qhull_options="QJ").vertices]
    if len(h) <= MOST:
        return h
    k = [int(np.argmin(h[:, 0]))]
    d = np.linalg.norm(h - h[k[0]], axis=1)
    while len(k) < MOST:
        k.append(int(np.argmax(d)))
        d = np.minimum(d, np.linalg.norm(h - h[k[-1]], axis=1))
    return h[k]


def surface(h):
    return h[ConvexHull(h, qhull_options="QJ").simplices]


def excess(h, tree):
    """Jak daleko bryła odstaje od siatki [m] (98. centyl)."""
    return float(np.quantile(tree.query(samples(surface(h), .02))[0], .98))


def clip(tris, axis, at, sign):
    """Część trójkątów po jednej stronie płaszczyzny (punkty wielokątów, potem wachlarz)."""
    out = []
    side = (tris[:, :, axis] - at) * sign
    whole = (side <= 0).all(1)
    out.append(tris[whole])
    for t, s in zip(tris[~whole & (side < 0).any(1)], side[~whole & (side < 0).any(1)]):
        poly = []
        for i in range(3):
            j = (i + 1) % 3
            if s[i] <= 0:
                poly.append(t[i])
            if s[i] * s[j] < 0:
                poly.append(t[i] + (t[j] - t[i]) * (s[i] / (s[i] - s[j])))
        if len(poly) >= 3:
            out.append(np.array([[poly[0], poly[i], poly[i + 1]] for i in range(1, len(poly) - 1)]))
    return np.concatenate(out)


def volume(tris):
    p = tris.reshape(-1, 3)
    try:
        return ConvexHull(p, qhull_options="QJ").volume
    except Exception:  # noqa: BLE001
        return 0.0


def split(tris, tree, tol, depth=0):
    if len(tris) == 0:
        return []
    p = tris.reshape(-1, 3)
    size = p.max(0) - p.min(0)
    h = hull(p)
    if depth >= 9 or size.max() < MIN_CUT or excess(h, tree) <= tol:
        return [h]
    best = None
    for axis in range(3):
        if size[axis] < MIN_CUT:
            continue
        for k in (.25, .5, .75):
            at = p[:, axis].min() + size[axis] * k
            a, b = clip(tris, axis, at, 1), clip(tris, axis, at, -1)
            if len(a) == 0 or len(b) == 0:
                continue
            v = volume(a) + volume(b) + 1e-4 * abs(k - .5)
            if best is None or v < best[0]:
                best = (v, a, b)
    if best is None:
        return [h]
    return split(best[1], tree, tol, depth + 1) + split(best[2], tree, tol, depth + 1)


def merge(hulls, tree, tol):
    """Skleja sąsiednie bryły, gdy razem dalej nie odstają (mniej kształtów)."""
    hulls = list(hulls)
    i = 0
    while i < len(hulls):
        lo, hi = hulls[i].min(0) - .02, hulls[i].max(0) + .02
        for j in range(len(hulls) - 1, i, -1):
            if (hulls[j].min(0) > hi).any() or (hulls[j].max(0) < lo).any():
                continue
            both = hull(np.concatenate([hulls[i], hulls[j]]))
            if excess(both, tree) <= tol:
                hulls[i] = both
                hulls.pop(j)
                i -= 1
                break
        i += 1
    return hulls


def parts(tris):
    """Luźne części siatki (połączone wierzchołkami)."""
    _, idx = np.unique(np.round(tris.reshape(-1, 3), 4), axis=0, return_inverse=True)
    f = idx.reshape(-1, 3)
    n = idx.max() + 1
    g = coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(n, n))
    lab = connected_components(g, directed=False)[1][f[:, 0]]
    return [tris[lab == k] for k in range(lab.max() + 1)]


def golf_hole(tris):
    """Mata z prawdziwym otworem (piłeczka musi wpaść): kliny dookoła dziury i chorągiewka."""
    p = tris.reshape(-1, 3)
    mat, flag = p[p[:, 1] < .03], p[p[:, 1] >= .03]
    ang = np.arctan2(mat[:, 2], mat[:, 0])
    far = np.hypot(mat[:, 0], mat[:, 2]) > .054
    out, n = [], 12
    for k in range(n):
        a0, a1 = -np.pi + k * 2 * np.pi / n, -np.pi + (k + 1) * 2 * np.pi / n
        # brzeg maty w tym klinie: obrys przycięty promieniami
        pts = [mat[far & (ang >= a0 - 1e-6) & (ang <= a1 + 1e-6)]]
        for a in (a0, a1):
            d = np.array([np.cos(a), np.sin(a)])
            lo, hi = mat[:, [0, 2]].min(0), mat[:, [0, 2]].max(0)
            r = min(((hi if d[i] > 0 else lo)[i] / d[i]) for i in range(2) if abs(d[i]) > 1e-6) * .985
            for q, y in ((.055, .022), (.055, 0), (r, .012), (r, 0), (r - .02, .022)):
                pts.append(np.array([[d[0] * q, y, d[1] * q]]))
        out.append(hull(np.concatenate(pts)))
    pole = p[(p[:, 1] > .0) & (np.hypot(p[:, 0], p[:, 2]) < .012)]
    out.append(hull(pole))
    out.append(hull(flag[flag[:, 1] > .3]))
    return out


def work(job):
    folder, it = job
    tris = np.fromfile(f"{folder}/{it['file']}.tri", "<f4").reshape(-1, 3, 3).astype(float)
    tree = cKDTree(samples(tris, .012))
    if it["name"] == "minigolf_dolek":
        hulls = golf_hole(tris)
    else:
        most, tol = max(24, len(tris) // 40), it["tol"]
        solid = [t for t in parts(tris) if np.ptp(t.reshape(-1, 3), axis=0).max() >= it["skip"]]
        while True:   # za dużo brył = grubsze przybliżenie, a jak i to nie pomaga - zostaje siatka
            hulls = [h for t in solid for h in split(t, tree, tol)]
            if len(hulls) < most * 6:
                hulls = merge(hulls, tree, tol)
            if len(hulls) <= most or tol > .1:
                break
            tol *= 1.5
        if len(hulls) > most:
            print(f"{it['name']}: {len(tris)} trójkątów zostaje siatką ({len(hulls)} brył)", flush=True)
            json.dump({"hulls": [], "mesh": True}, open(f"{folder}/{it['file']}.json", "w"))
            return
    json.dump({"hulls": [np.round(h, 4).tolist() for h in hulls]}, open(f"{folder}/{it['file']}.json", "w"))
    worst = max((excess(h, tree) for h in hulls), default=0)
    print(f"{it['name']}: {len(tris)} trójkątów -> {len(hulls)} brył, odstaje do {worst:.3f} m", flush=True)


if __name__ == "__main__":
    folder = sys.argv[1]
    jobs = [(folder, i) for i in json.load(open(f"{folder}/info.json")) if len(sys.argv) < 3 or i["name"] in sys.argv[2:]]
    jobs.sort(key=lambda j: -os.path.getsize(f"{folder}/{j[1]['file']}.tri"))
    with Pool() as p:
        p.map(work, jobs, chunksize=1)
