"""Druga strona cienkich ścianek budynku (markiza, daszek, szyba balustrady, liść w skrzynce): gra tyłów nie rysuje, więc kto
stanął pod markizą, widział przez nią niebo. Patrzymy z wielu miejsc dookoła budynku, z wysokości oczu; ścianka, której tył stamtąd
widać, dostaje kopię odwróconą na drugą stronę. Woła to build.py przed zapisem; bez biblioteki embreex nie robi nic.
"""
import numpy as np

try:
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
except ImportError:
    rtcore_scene = None

NEAR = 26           # miejsc blisko każdej ścianki
RING = 26           # wspólnych miejsc dookoła budynku
SPOTS = [(1 / 3, 1 / 3), (.08, .08), (.84, .08), (.08, .84)]


def _first(scene, a, d):
    r = scene.run(a.astype(np.float32), d.astype(np.float32), output=1)
    return r["primID"], r["tfar"]


def close(g):
    """Dopisuje odwrócone ścianki do g.tri; zwraca ich liczbę."""
    if rtcore_scene is None:
        return 0
    keys = [k for k in ("b", "d") if g.tri[k]]
    P = np.concatenate([np.array([r[:3] for r in g.tri[k]], float).reshape(-1, 3, 3) for k in keys])
    owner = np.concatenate([np.full(len(g.tri[k]) // 3, i) for i, k in enumerate(keys)])
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    ln = np.linalg.norm(n, axis=1)
    n /= np.maximum(ln, 1e-12)[:, None]
    lo, hi = P.reshape(-1, 3).min(0), P.reshape(-1, 3).max(0)
    G = np.array([[lo[0] - 60, 0, lo[2] - 60], [hi[0] + 60, 0, lo[2] - 60], [hi[0] + 60, 0, hi[2] + 60], [lo[0] - 60, 0, hi[2] + 60]])
    scene = rtcore_scene.EmbreeScene()
    TriangleMesh(scene, np.concatenate([P, G[[[0, 2, 1], [0, 3, 2]]]]).astype(np.float32))
    N = np.concatenate([n, [[0, 1, 0], [0, 1, 0]]])
    rng = np.random.default_rng(5)

    def outside(v):
        """Na zewnątrz bryły: w każdą stronę widać przód albo nic (w środku ściany widać od tyłu)."""
        bad = np.zeros(len(v), int)
        for d in ((1, .1, .03), (-1, .1, .05), (.04, .1, 1), (.02, .1, -1), (.1, 1, .07), (.6, .5, .6), (-.6, .5, -.6)):
            d = np.tile(np.array(d, float) / np.linalg.norm(d), (len(v), 1))
            h, _ = _first(scene, v, d)
            bad += (h >= 0) & (np.einsum("ij,ij->i", N[np.maximum(h, 0)], d) > 0)
        return bad <= 2

    big = np.nonzero(ln > 5e-4)[0]     # drobniejszych niż 2,5 cm2 nikt nie zauważy
    seen = np.zeros(len(P), int)
    a = rng.uniform(0, 2 * np.pi, RING)
    far = rng.uniform(2, 22, RING)
    half = (hi - lo) / 2
    ring = np.stack([(lo[0] + hi[0]) / 2 + np.cos(a) * (half[0] * 1.2 + far), rng.choice([.9, 1.65, 1.8, 2.4, 5.7], RING), (lo[2] + hi[2]) / 2 + np.sin(a) * (half[2] * 1.2 + far)], 1)
    ring = ring[outside(ring)]
    for j in range(NEAR + len(ring)):
        w = np.array(SPOTS[j % len(SPOTS)])
        q = P[big, 0] * (1 - w.sum()) + P[big, 1] * w[0] + P[big, 2] * w[1]
        if j < NEAR:
            t = rng.uniform(0, 2 * np.pi, len(big))
            r = rng.uniform(.4, 6.0, len(big))
            v = np.stack([q[:, 0] + np.cos(t) * r, rng.choice([.9, 1.65, 1.8, 2.4], len(big)), q[:, 2] + np.sin(t) * r], 1)
        else:
            v = np.tile(ring[j - NEAR], (len(big), 1))
        d = v - q
        far = np.linalg.norm(d, axis=1)
        d /= np.maximum(far, 1e-9)[:, None]
        k = np.nonzero((np.einsum("ij,ij->i", n[big], d) < -.06) & (far > .3))[0]
        h, t = _first(scene, q[k] + d[k] * 4e-4, d[k])
        k = k[(h < 0) | (t > far[k] - 1e-3)]
        if j < NEAR and len(k):
            k = k[outside(v[k])]
        seen[big[k]] += 1
    add = seen >= 2
    for i, key in enumerate(keys):
        rows = g.tri[key]
        for t in np.nonzero(add[owner == i])[0]:
            for v in (rows[3 * t], rows[3 * t + 2], rows[3 * t + 1]):
                g.tri[key].append(tuple(v[:3]) + tuple(-x for x in v[3:6]) + tuple(v[6:]))
    return int(add.sum())
