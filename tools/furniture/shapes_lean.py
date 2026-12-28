"""Odchudza bryły kolizji mebli (assets/models/ksztalty.res) bez zmiany tego, co czuć w ręku. Godot porównuje wypukłe bryły krawędź
po krawędzi, więc 28 wierzchołków na bryłę kosztuje kilkanaście razy tyle co 8.

    godot --headless --path . res://tools/preview/shapes_export.tscn -- <katalog>          (wymiary: info.json)
    godot --headless --path . res://tools/preview/shapes_lean.tscn -- zapisz <katalog>/bryly.json
    python tools/furniture/shapes_lean.py <katalog>
    godot --headless --path . res://tools/preview/shapes_lean.tscn -- wczytaj <katalog>/lekkie.json

Bryła prawie prostopadłościenna (noga, blat, półka) staje się prostopadłościanem, który wystaje najwyżej BOX metrów; reszta traci
wierzchołki, dopóki powierzchnia nie cofnie się o więcej niż TOL, a dół i góra zostają na swojej wysokości.
Punkty, na których mebel stoi, zostają nietknięte.
"""
import json
import sys

import numpy as np
from scipy.spatial import ConvexHull

BOX, TOL, FLAT, FEET = .008, .008, .0015, .012


def out_of(points, hull):
    """Jak daleko każdy z punktów wystaje poza bryłę [m]."""
    eq = ConvexHull(hull).equations
    return np.maximum((points @ eq[:, :3].T + eq[:, 3]).max(1), 0)


def lean(h, floor):
    """`floor` = spód całego mebla: punkty, na których stoi, zostają co do jednego (bez nich drabinka się przewracała)."""
    lo, hi = h.min(0), h.max(0)
    box = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])])
    try:
        if lo[1] > floor + FEET and out_of(box, h).max() <= BOX:
            return box
        h = h[ConvexHull(h).vertices]
        full, tol = h, min(TOL, .06 * (hi - lo).min() + .002)
        while len(h) > 6:
            best = None
            for i in range(len(h)):
                if h[i, 1] < floor + FEET:
                    continue
                rest = np.delete(h, i, 0)
                try:
                    bad = out_of(full, rest).max()
                except Exception:  # noqa: BLE001 - zostałaby płaska
                    continue
                if rest[:, 1].min() > lo[1] + FLAT or rest[:, 1].max() < hi[1] - FLAT:
                    continue
                if best is None or bad < best[0]:
                    best = (bad, rest)
            if best is None or best[0] > tol:
                break
            h = best[1]
    except Exception:  # noqa: BLE001 - bryła płaska jak kartka: bez zmian
        pass
    return h


def one(job):
    name, size, hulls = job
    s = np.array(size)
    hulls = [np.array(h, float) * s for h in hulls]
    floor = min(h[:, 1].min() for h in hulls)
    return name, [np.round(lean(h, floor) / s, 5).tolist() for h in hulls]


if __name__ == "__main__":
    from multiprocessing import Pool
    folder = sys.argv[1]
    parts = json.load(open(f"{folder}/bryly.json"))
    sizes = {i["f"] if "f" in i else i["m"]: i["size"] for i in json.load(open(f"{folder}/info.json"))["items"]}
    jobs = [(m, sizes[m], h) for m, h in parts.items() if m in sizes]
    with Pool(4) as p:
        done = dict(p.map(one, jobs, chunksize=4))
    json.dump(done, open(f"{folder}/lekkie.json", "w"))
    a = [len(h) for m in done for h in parts[m]]; b = [len(h) for m in done for h in done[m]]
    print(f"{len(done)} z {len(parts)} modeli, {len(a)} brył: wierzchołków {np.mean(a):.1f} -> {np.mean(b):.1f}, prostopadłościanów {np.mean(np.array(b) == 8):.0%}")
