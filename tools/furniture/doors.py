"""Czy każdy mebel da się przenieść przez drzwi na drodze do swojego miejsca.
godot ... res://tools/preview/routes_export.tscn -- <katalog>, potem: python tools/furniture/doors.py <katalog>
(wynik <katalog>/doors.json bierze shapes_pack.gd)
Mebel można obrócić dowolnie (także na bok); liczy się obrys w kierunku ruchu, bez manewru "na raty".
"""
import json
import sys
from functools import lru_cache

import numpy as np
from scipy.spatial import ConvexHull

folder = sys.argv[1]
LEAF = .035          # tyle otworu zabiera otwarte skrzydło
SPARE = .02          # luz, żeby dało się trafić
info = {i["m"]: i for i in json.load(open(f"{folder}/info.json"))["items"]}
n = 700
k = np.arange(n) + .5
phi, th = np.arccos(1 - k / n), np.pi * (1 + 5 ** .5) * k
DIRS = np.c_[np.cos(th) * np.sin(phi), np.cos(phi), np.sin(th) * np.sin(phi)]
DIRS = np.r_[DIRS, np.eye(3)]
ROT = np.radians(np.arange(0, 180, 3))


@lru_cache(None)
def need(model, height):
    """Najwęższe drzwi o tej wysokości, przez które przejdzie."""
    p = np.fromfile(f"{folder}/{model}.tri", "<f4").reshape(-1, 3).astype(float)
    p = p[ConvexHull(p, qhull_options="QJ").vertices]
    best = 9.0
    for d in DIRS:
        a = np.cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0]); a /= np.linalg.norm(a)
        q = p @ np.c_[a, np.cross(d, a)]
        w = np.ptp(q @ np.c_[np.cos(ROT), np.sin(ROT)].T, axis=0)
        h = np.roll(w, len(ROT) // 2)
        ok = h <= height
        if ok.any():
            best = min(best, w[ok].min())
    return best


gaps = {m: round(float(need(m, 2.02)), 3) for m in info}
routes = json.load(open(f"{folder}/routes.json"))
bad = 0
for house, slots in routes.items():
    for name, s in slots.items():
        for m in s["models"]:
            for dn, w, h in s["doors"]:
                x = need(m, h - SPARE)
                if x > w - LEAF - SPARE:
                    bad += 1
                    print(f"{house}: {m} ({name}) przez {dn}: potrzebuje {x:.2f} m, światło {w - LEAF:.2f} m")
json.dump({"gaps": gaps, "doors": {h: {n: round(min(d[1] for d in s["doors"]) - LEAF - SPARE, 3) for n, s in v.items() if s["doors"]} for h, v in routes.items()}},
          open(f"{folder}/doors.json", "w"))
print("Najszersze:", ", ".join(f"{m} {x:.2f}" for x, m in sorted(((need(m, 2.02), m) for m in info), reverse=True)[:45]))
print("BŁĘDÓW:", bad)
