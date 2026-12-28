"""Auta na parkingi piętrowe: te same modele, które jeżdżą po mieście, tylko uproszczone i bez tego, czego nie widać.

    python tools/buildings/cars.py <godot>        # -> tools/buildings/cars.npz (potrzebne embreex i fast-simplification)
Godot wyjmuje siatki aut (tools/preview/car_lods.tscn). Tutaj odpadają ścianki, których z zewnątrz nie widać, reszta jest
upraszczana osobno dla każdego materiału (inaczej znikają lampy i szyby), koła są nowe, a na koniec każdy wierzchołek
dostaje zacienienie (nadkola, spód). Budynek bierze gotowe trójkąty przez load().
"""
import functools
import json
import math
import os
import subprocess
import sys
import tempfile
from multiprocessing import Pool

import numpy as np

FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cars.npz")
SCALE = 1.35        # TrafficManager.SCALE
# ile trójkątów zostaje na każdy materiał nadwozia (numery jak SLOTS w tools/blender/npc_cars.py)
GOAL = {0: 2100, 1: 100, 2: 420, 3: 420, 4: 300, 26: 110, 31: 110, 7: 60, 8: 50, 9: 30, 10: 160, 24: 260, 16: 16, 28: 16}
REST = 110


@functools.lru_cache(None)
def load():
    """nazwa -> (wierzchołki [n, 3, 3], normalne [n, 3, 3], slot lakieru auta [n], światło [n, 3]); przód auta = +Z, metry."""
    z = np.load(FILE)
    return {k[2:]: (z[k].astype(float) / 1000, z["n_" + k[2:]].astype(float) / 100, z["s_" + k[2:]], z["a_" + k[2:]] / 255) for k in z.files if k[:2] == "v_"}


# materiał z gry -> numer w tablicy CAR w shaders/building.gdshaderinc (0 = lakier, wybiera go scripts/levels/garage_cars.gd)
PART = {0: 0, 1: 13, 2: 12, 3: 13, 4: 14, 5: 15, 6: 16, 7: 17, 8: 18, 9: 19, 10: 20, 11: 21, 14: 18, 15: 26, 16: 23, 17: 25, 18: 18, 20: 14,
        21: 22, 22: 22, 23: 24, 24: 20, 25: 22, 26: 16, 27: 18, 28: 22, 29: 20, 30: 22, 31: 17, 32: 20, 33: 22, 34: 25}


def write(path):
    """Wszystkie auta w jednym pliku, każde jako osobna siatka."""
    from geo import SID, save
    parts = []
    for name, (v, n, slot, light) in load().items():
        rows = []
        for i in range(len(v)):
            for j in range(3):
                rows.append((*v[i, j], *n[i, j], (SID["paint"] + .5) / 64, .99, 100 + PART.get(int(slot[i]), 13), light[i, j]))
        parts.append((name, rows))
    save(path, parts)


def sphere(n, low=-1.0):
    out = []
    for i in range(n):                         # równo po kuli
        y = 1 - 2 * (i + .5) / n
        a = i * 2.39996
        if y > low:
            out.append((math.cos(a) * math.sqrt(1 - y * y), y, math.sin(a) * math.sqrt(1 - y * y)))
    return np.array(out)


def scene_of(v):
    from embreex import rtcore_scene as rs
    from embreex.mesh_construction import TriangleMesh
    scene = rs.EmbreeScene()
    TriangleMesh(scene, v.astype(np.float32))
    return scene


def seen(v):
    """Które trójkąty widać z zewnątrz (z góry, z boku i trochę od dołu)."""
    scene = scene_of(v)
    n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    hits = np.zeros(len(v), int)
    for w in ((1, 1, 1), (4, 2, 1), (1, 4, 2)):
        p = np.einsum("j,ijk->ik", np.array(w) / sum(w), v)
        for d in sphere(150, -.22):
            o = np.nonzero(n @ d > .02)[0]     # tylko od strony, z której ścianka jest rysowana
            if len(o):
                r = scene.run((p[o] + n[o] * .0015 + d * .001).astype(np.float32), np.tile(d, (len(o), 1)).astype(np.float32))
                hits[o] += r < 0
    return hits >= 2


def light(v, n):
    """Ile nieba widzi każdy wierzchołek (auto stoi na posadzce)."""
    f = np.array([[[-9, 0, -9], [-9, 0, 9], [9, 0, 9]], [[-9, 0, -9], [9, 0, 9], [9, 0, -9]]], float)
    scene = scene_of(np.concatenate([v, f]))
    p, q = v.reshape(-1, 3), n.reshape(-1, 3)
    p0 = p
    mid = np.repeat(v.mean(1), 3, 0)
    p = p + (mid - p) * .06 + q * .012
    got, most = np.zeros(len(p)), np.zeros(len(p))
    for d in sphere(200):
        k = np.maximum(q @ d, 0)
        r = scene.run(p.astype(np.float32), np.tile(d, (len(p), 1)).astype(np.float32))
        got += k * (r < 0)
        most += k * (d[1] > -.05)
    l = np.clip(got / np.maximum(most, 1e-6), 0, 1)
    _, i, c = np.unique(np.round(np.concatenate([p0, q], 1), 2), axis=0, return_inverse=True, return_counts=True)
    i = i.reshape(-1)
    return (np.bincount(i, l) / c)[i].reshape(-1, 3)     # wspólny wierzchołek ma jedną wartość


def arrays(p):
    v, n = np.array(p["v"], float).reshape(-1, 3, 3), np.array(p["n"], float).reshape(-1, 3, 3)
    s = np.array(p["slot"]).reshape(-1, 3)[:, 0]
    face = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    flip = (face * n.sum(1)).sum(1) < 0        # Godot ma odwrotną kolejność wierzchołków niż glTF
    v[flip], n[flip] = v[flip][:, ::-1], n[flip][:, ::-1]
    keep = np.linalg.norm(face, axis=1) > 2e-5
    return v[keep], n[keep], s[keep]


def wheel(x, y, z, r, w):
    """Koło: opona, felga z pięcioma ramionami; widać tylko stronę od ulicy."""
    s = 1 if x > 0 else -1
    x1, n = x + s * w / 2, 14
    P = lambda t, q, d: (d, y + math.sin(t) * q, z + math.cos(t) * q)
    T = [math.tau * i / n for i in range(n + 1)]
    v, m, k = [], [], []

    def quad(q, nn, slot):
        for t in ((0, 1, 2), (0, 2, 3)):
            v.append([q[i] for i in t]), m.append([nn[i] for i in t]), k.append(slot)
    side = (s, 0, 0)
    for a, b in zip(T, T[1:]):
        na, nb = [(0, math.sin(t), math.cos(t)) for t in (a, b)]
        quad([P(a, r, x), P(b, r, x), P(b, r, x1), P(a, r, x1)], [na, nb, nb, na], 5)
        quad([P(a, r, x1), P(b, r, x1), P(b, r * .66, x1 + s * .004), P(a, r * .66, x1 + s * .004)], [side] * 4, 5)
        v.append([P(a, r * .66, x1 - s * .01), P(b, r * .66, x1 - s * .01), (x1 - s * .01, y, z)]), m.append([side] * 3), k.append(10)
    for i in range(5):
        a = math.tau * i / 5 + .3
        quad([P(a - .22, r * .65, x1 + s * .003), P(a + .22, r * .65, x1 + s * .003), P(a + .6, r * .13, x1 + s * .008), P(a - .6, r * .13, x1 + s * .008)], [side] * 4, 20)
    v, m = np.array(v, float), np.array(m, float)
    f = (np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]) * m.sum(1)).sum(1) < 0
    v[f], m[f] = v[f][:, ::-1], m[f][:, ::-1]
    return v, m, np.array(k)


def simple(v, goal, crease=.77):
    """Mniej trójkątów i nowe gładkie normalne (krawędzie ostrzejsze niż ok. 40 stopni zostają ostre)."""
    import fast_simplification as fs
    p, i = np.unique(np.round(v.reshape(-1, 3), 4), axis=0, return_inverse=True)
    f = i.reshape(-1, 3)
    if len(f) > goal:
        p, f = fs.simplify(p.astype(np.float32), f.astype(np.int32), target_count=goal, agg=4)
    v = p[f].astype(float)
    n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    ln = np.linalg.norm(n, axis=1)
    k = ln > 1e-6
    v, n, f = v[k], n[k], f[k]
    u = n / ln[k][:, None]
    out = np.zeros_like(v)
    at = {}
    for t, q in enumerate(f):
        for c in q:
            at.setdefault(int(c), []).append(t)
    for t, q in enumerate(f):
        for j, c in enumerate(q):
            w = [x for x in at[int(c)] if u[x] @ u[t] > crease]
            m = n[w].sum(0)
            out[t, j] = m / np.linalg.norm(m)
    return v, out


def one(job):
    name, p = job
    v, n, s = arrays(p)
    was, k = len(v), seen(v)
    v, s = v[k], s[k]
    parts = [wheel(*w) for w in p["wheels"]]
    for slot in np.unique(s):
        if GOAL.get(int(slot), REST):
            a, b = simple(v[s == slot], GOAL.get(int(slot), REST))
            parts.append((a, b, np.full(len(a), slot)))
    v, n, s = (np.concatenate(q) for q in zip(*parts))
    return name, was, k.sum(), v, n, s, light(v, n)


def main():
    a = os.path.join(tempfile.mkdtemp(), "auta.json")
    subprocess.run([sys.argv[1], "--headless", "--path", ".", "res://tools/preview/car_lods.tscn", "--", a], check=True)
    out = {}
    with Pool(4) as pool:
        for name, was, k, v, n, s, l in pool.map(one, json.load(open(a)).items(), chunksize=1):
            print(f"{name:10} {was:6} -> widać {k:6} -> {len(v):5}")
            out["a_" + name] = np.round(l * 255).astype(np.uint8)
            out["v_" + name] = np.round(v * SCALE * 1000).astype(np.int16)
            out["n_" + name] = np.round(n * 100).astype(np.int8)
            out["s_" + name] = s.astype(np.uint8)
    np.savez_compressed(FILE, **out)
    print(os.path.getsize(FILE) // 1024, "KB")


if __name__ == "__main__":
    main()
