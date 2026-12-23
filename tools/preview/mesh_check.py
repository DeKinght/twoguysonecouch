"""Czy siatka robotnika się nie psuje w ruchu: rozciągnięte trójkąty i ręce wchodzące w tułów, głowę albo drugą rękę.

    godot --headless --path . res://tools/preview/mesh_dump.tscn -- /tmp/pozy.json
    python tools/preview/mesh_check.py /tmp/pozy.json [nazwa ...] [-v]

Rozciągnięcie: krawędź dłuższa niż w spoczynku o ponad 6 cm i ponad 1,6 raza (tyle bierze samo zgięcie stawu). Przenikanie: dłoń lub przedramię głębiej niż 3 cm pod skórą (co najmniej 3 punkty).
"""
import json
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
from worker_parts import DIR, accessor, read_glb  # noqa: E402

LONG, RATIO, DEEP = 0.06, 1.6, 0.03


def skin_matrices(gltf, blob):
    s = gltf["skins"][0]
    ibm = accessor(gltf, blob, s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
    return [gltf["nodes"][i]["name"].replace(":", "_") for i in s["joints"]], ibm


class Body:
    def __init__(self):
        gltf, blob = read_glb(os.path.join(DIR, "worker_parts.glb"))
        self.names, self.ibm = skin_matrices(gltf, blob)
        pos, joints, weights, tri, off = [], [], [], [], 0
        self.part = []
        for k, mesh in enumerate(gltf["meshes"]):
            pr = mesh["primitives"][0]
            a = {n: accessor(gltf, blob, i) for n, i in pr["attributes"].items()}
            full = np.zeros((len(a["POSITION"]), len(self.names)))
            for c in range(4):
                np.add.at(full, (np.arange(len(full)), a["JOINTS_0"][:, c].astype(int)), a["WEIGHTS_0"][:, c])
            # Sklejamy tylko punkty, które ruszają się razem (brzegi rozcięcia pod pachą leżą w tym samym miejscu, a są osobne).
            key = np.concatenate([np.round(a["POSITION"], 5), np.round(full, 1)], 1)
            _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            p = a["POSITION"][first]
            pos.append(p.astype(float)); joints.append(a["JOINTS_0"][first]); weights.append(a["WEIGHTS_0"][first])
            t = inv.ravel()[accessor(gltf, blob, pr["indices"]).reshape(-1, 3).astype(int)]
            tri.append(t + off); off += len(p); self.part += [mesh["name"]] * len(p)
        self.pos, self.joints, self.weights = map(np.concatenate, (pos, joints, weights))
        self.part = np.array(self.part)
        t = np.concatenate(tri)
        self.tri = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        self.edges = np.unique(np.sort(np.concatenate([self.tri[:, [0, 1]], self.tri[:, [1, 2]], self.tri[:, [2, 0]]]), 1), axis=0)
        dense = np.zeros((len(self.pos), len(self.names)))
        for k in range(4):
            np.add.at(dense, (np.arange(len(dense)), self.joints[:, k].astype(int)), self.weights[:, k])
        self.dense = dense
        col = lambda f: dense[:, [f(n) for n in self.names]].sum(1)
        self.hand = [col(lambda n, s=s: s + "Hand" in n) > .5 for s in ("Left", "Right")]
        self.fore = [(col(lambda n, s=s: s + "ForeArm" in n or s + "Hand" in n) > .97) for s in ("Left", "Right")]
        arm = col(lambda n: "Arm" in n or "Hand" in n)
        leg = col(lambda n: "Leg" in n or "Foot" in n or "Toe" in n)
        head = col(lambda n: n.endswith("Head") or "Neck" in n)
        self.solid = arm < .02          # cała reszta ciała jako jedna zamknięta bryła
        self.where = np.where(head >= .5, 0, np.where(leg >= .5, 2, 1))
        self.scale = 0.8

    def pose(self, row, order):
        m = np.array(row).reshape(-1, 4, 3)
        g = np.zeros((len(self.names), 4, 4))
        for i, n in enumerate(self.names):
            g[i, :3, :] = m[order[n]].T
            g[i, 3, 3] = 1
        sk = g @ self.ibm
        blend = np.einsum("vb,bij->vij", self.dense, sk) / self.dense.sum(1)[:, None, None]
        return np.einsum("vij,vj->vi", blend[:, :3, :3], self.pos) + blend[:, :3, 3]

    def normals(self, p):
        n = np.zeros_like(p)
        f = np.cross(p[self.tri[:, 1]] - p[self.tri[:, 0]], p[self.tri[:, 2]] - p[self.tri[:, 0]])
        for i in range(3):
            np.add.at(n, self.tri[:, i], f)
        return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]

    def depth(self, p, nrm, limb, solid):
        """Jak głęboko punkty kończyny siedzą pod powierzchnią (0 = na zewnątrz)."""
        tree = cKDTree(p[solid])
        d, i = tree.query(p[limb], k=5, distance_upper_bound=.35)
        ok = np.isfinite(d).all(1)
        out = np.zeros(limb.sum())
        q, n = p[solid][i[ok]], nrm[solid][i[ok]]
        side = -np.einsum("vkj,vkj->vk", p[limb][ok][:, None] - q, n)
        out[ok] = np.where((side > 0).all(1), np.minimum(side[:, 0], d[ok, 0]), 0)
        near = np.full(limb.sum(), -1)
        near[ok] = np.flatnonzero(solid)[i[ok][:, 0]]
        return out, near


def main():
    args = [a for a in sys.argv[1:] if a != "-v"]
    verbose = "-v" in sys.argv
    data = json.load(open(args[0]))
    order = {n: i for i, n in enumerate(data["bones"])}
    b = Body()
    r = np.linalg.norm(b.pos[b.edges[:, 0]] - b.pos[b.edges[:, 1]], axis=1)
    bad = 0
    for name, rows in data["poses"].items():
        if args[1:] and name not in args[1:]:
            continue
        worst, wedge, wt, deep = 0, 0, 0, {}
        for k, row in enumerate(rows):
            p = b.pose(row, order)
            unit = b.scale if np.ptp(p[:, 1]) > 1.2 else 1.0
            now = np.linalg.norm(p[b.edges[:, 0]] - p[b.edges[:, 1]], axis=1)
            e = np.where(now > r * RATIO, (now - r) * b.scale, 0)
            if e.max() > worst:
                worst, wedge, wt = e.max(), b.edges[e.argmax(), 0], k / 15
            nrm = b.normals(p)
            for s in range(2):
                who = "lewa" if s == 0 else "prawa"
                found = []
                d, near = b.depth(p, nrm, b.fore[s], b.solid)
                for w, t in enumerate(("głowa", "tułów", "noga")):
                    found.append((t, d[b.where[near] == w]))
                found.append(("druga ręka", b.depth(p, nrm, b.fore[s], b.fore[1 - s])[0]))
                for t, d in found:
                    if len(d) and d.max() * b.scale > deep.get(f"{who} w: {t}", (0,))[0]:
                        deep[f"{who} w: {t}"] = (d.max() * b.scale, k / 15, int((d * b.scale > DEEP).sum()))
        hits = {k: v for k, v in deep.items() if v[2] > 2}
        ok = worst < LONG and not hits
        bad += not ok
        q = b.pos[wedge]
        print(f"{'OK  ' if ok else 'ŹLE '} {name:14s} rozciągnięcie {worst * 100:4.1f} cm (x {q[0]:+.2f} y {q[1]:.2f} z {q[2]:+.2f}, {wt:.1f} s)  "
              + "  ".join(f"{k} {v[0] * 100:.1f} cm @{v[1]:.1f}s [{v[2]}]" for k, v in (deep if verbose else hits).items()))
    print("WYNIK:", "OK" if not bad else f"{bad} ŹLE")
    return bad


if __name__ == "__main__":
    sys.exit(main())
