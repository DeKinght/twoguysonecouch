"""Kształty kolizji mebli: rozkłada każdy model na kilka-kilkanaście wypukłych brył (CoACD), żeby kolizja
miała kształt mebla, a nie pudła z pustką w środku.

1. godot --headless --path . res://tools/preview/shapes_export.tscn -- <katalog>    (siatki -> <model>.tri)
2. python tools/furniture/shapes.py <katalog> [model ...]                           (-> <model>.json)
3. tools/furniture/doors.py (przejścia przez drzwi)
4. godot --headless --path . res://tools/preview/shapes_pack.tscn -- <katalog>      (-> assets/models/ksztalty.res)
Potrzebne: pip install coacd scipy numpy
"""
import json
import os
import sys
from multiprocessing import Pool

os.environ.setdefault("OMP_NUM_THREADS", "1")
import numpy as np  # noqa: E402
from scipy.spatial import ConvexHull, cKDTree  # noqa: E402

MAX_HULLS = 18


def samples(tris, n=60000):
    a, b, c = tris[:, 0], tris[:, 1], tris[:, 2]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    i = np.random.default_rng(1).choice(len(tris), n, p=area / area.sum())
    u, v = np.random.default_rng(2).random((2, n))
    f = u + v > 1
    u[f], v[f] = 1 - u[f], 1 - v[f]
    return a[i] + (b - a)[i] * u[:, None] + (c - a)[i] * v[:, None]


def hull_tris(points):
    return points[ConvexHull(points).simplices]


def simplify(points, most=28):
    """Najwyżej `most` wierzchołków, wybieranych od najbardziej wystających."""
    h = points[ConvexHull(points, qhull_options="QJ").vertices]
    if len(h) <= most:
        return h
    k = [int(np.argmin(h[:, 0]))]
    d = np.linalg.norm(h - h[k[0]], axis=1)
    while len(k) < most:
        k.append(int(np.argmax(d)))
        d = np.minimum(d, np.linalg.norm(h - h[k[-1]], axis=1))
    return h[k]


def work(job):
    folder, name = job
    import coacd
    coacd.set_log_level("error")
    tris = np.fromfile(f"{folder}/{name}.tri", "<f4").reshape(-1, 3, 3).astype(float)
    verts, idx = np.unique(np.round(tris.reshape(-1, 3), 4), axis=0, return_inverse=True)
    faces = idx.reshape(-1, 3)
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])]
    parts = None
    try:
        parts = coacd.run_coacd(coacd.Mesh(verts, faces), threshold=float(os.environ.get("PROG", .045)), max_convex_hull=MAX_HULLS, preprocess_mode="on",
                                preprocess_resolution=40, resolution=700, mcts_nodes=10, mcts_iterations=30, mcts_max_depth=2, seed=1)
    except Exception as e:  # noqa: BLE001
        print(name, "CoACD:", e)
    hulls = [simplify(np.asarray(p[0])) for p in parts or [(verts, None)] if len(p[0]) >= 4]
    lo, hi = verts.min(0), verts.max(0)
    hulls = [np.clip(h, lo, hi) for h in hulls]
    json.dump({"box": False, "hulls": [np.round(h, 4).tolist() for h in hulls]}, open(f"{folder}/{name}.json", "w"))
    finish(job)


def excess(tree, hulls):
    """Jak daleko powierzchnia kolizji odstaje od tego, co widać [m]: 90. i 99. centyl (bez cięć wewnątrz)."""
    pts = samples(np.concatenate([hull_tris(h) for h in hulls]), 20000)
    seen = np.zeros(len(pts), int)
    for h in hulls:
        eq = ConvexHull(h, qhull_options="QJ").equations
        seen += (pts @ eq[:, :3].T + eq[:, 3] < .004).all(axis=1)
    pts = pts[seen <= 1]
    return np.quantile(tree.query(pts)[0], [.9, .99]) if len(pts) else np.zeros(2)


def finish(job):
    """Najprostszy kształt, który wystarcza: pudło, jedna bryła albo rozkład."""
    folder, name = job
    tris = np.fromfile(f"{folder}/{name}.tri", "<f4").reshape(-1, 3, 3).astype(float)
    v = tris.reshape(-1, 3)
    lo, hi = v.min(0), v.max(0)
    tree = cKDTree(samples(tris))
    data = json.load(open(f"{folder}/{name}.json"))
    hulls = [np.array(h) for h in data["hulls"]]
    box = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])])
    one = np.clip(simplify(v, 40), lo, hi)
    a, b, c = excess(tree, [box]), excess(tree, [one]), excess(tree, hulls)
    pick = "pudło" if a[1] < .035 else "bryła" if b[1] < max(.035, c[1]) else f"{len(hulls)} brył"
    out = {"box": pick == "pudło", "hulls": [np.round(one, 4).tolist()] if pick == "bryła" else data["hulls"]}
    json.dump(out, open(f"{folder}/{name}.json", "w"))
    r = {"pudło": a, "bryła": b}.get(pick, c)
    print(f"{name}: {pick}, odstaje {r[0]:.3f}/{r[1]:.3f} m (pudło: {a[0]:.3f}/{a[1]:.3f})", flush=True)


if __name__ == "__main__":
    folder = sys.argv[1]
    names = [a for a in sys.argv[2:] if a[0] != '-'] or [i["m"] for i in json.load(open(f"{folder}/info.json"))["items"] if not os.path.exists(f"{folder}/{i['m']}.json")]
    with Pool(4) as p:
        p.map(finish if "--popraw" in sys.argv else work, [(folder, n) for n in names], chunksize=1)
