"""Upadki: czy stawy zginają się jak u człowieka i ile ciała wchodzi w podłogę.

    python tools/preview/joint_check.py /tmp/upadki.json      (zapisuje je ragdoll_dump.tscn)

Kolano i łokieć: zgięcie w dobrą stronę, przeprost (minus) i wygięcie w bok [stopnie]. Biodro i bark: skręt wzdłuż kości.
"""
import json
import sys

import numpy as np

from mesh_check import Body

b = Body()
d = json.load(open(sys.argv[1]))
order = {n: i for i, n in enumerate(d["bones"])}
rest = np.linalg.inv(b.ibm)
at = lambda n: rest[b.names.index("mixamorig_" + n)]
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)


def split(r, axis):
    """Obrót -> (wektor wychylenia, skręt wokół osi) [stopnie]."""
    w = np.sqrt(max(0, 1 + np.trace(r))) / 2
    if w < 1e-4:
        return np.array([180., 0, 0]), 0.
    v = np.array([r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1]]) / (4 * w)
    t = np.array([w, *(axis * (v @ axis))])
    t /= max(np.linalg.norm(t), 1e-9)
    if t[0] < 0:
        t = -t
    tw = np.degrees(2 * np.arctan2(t[1:] @ axis, t[0]))
    # swing = q * twist^-1
    sw = w * t[0] + v @ t[1:]
    sv = -w * t[1:] + t[0] * v - np.cross(v, t[1:])
    if sw < 0:
        sw, sv = -sw, -sv
    n = np.linalg.norm(sv)
    return (sv / n * np.degrees(2 * np.arctan2(n, sw)) if n > 1e-9 else sv), tw


JOINTS = {}
for s in ("Left", "Right"):
    JOINTS[s + "Leg"] = (s + "UpLeg", s + "Foot")
    JOINTS[s + "ForeArm"] = (s + "Arm", s + "Hand")
    JOINTS[s + "UpLeg"] = ("Hips", s + "Leg")
    JOINTS[s + "Arm"] = ("Spine", s + "ForeArm")
JOINTS["Spine"] = ("Hips", "Neck")
JOINTS["Head"] = ("Spine", "HeadTop_End")
bad = 0
for n, rows in d["poses"].items():
    kn, el, tw, part, sink = [0, 0, 0], [0, 0, 0], {"UpLeg": 0, "Arm": 0, "Spine": 0, "Head": 0}, 0, 0
    for k, row in enumerate(rows):
        m = np.array(row).reshape(-1, 4, 3)
        dr = {}
        for x in {*JOINTS, *(p for p, _ in JOINTS.values())}:
            r = m[order["mixamorig_" + x]][:3].T @ at(x)[:3, :3].T
            dr[x] = r / np.cbrt(np.linalg.det(r))
        for j, (p, e) in JOINTS.items():
            axis = unit(at(e)[:3, 3] - at(j)[:3, 3])
            swing, twist = split(dr[p].T @ dr[j], axis)
            for key in tw:
                if j.endswith(key) and j not in ("LeftLeg", "RightLeg") and "Fore" not in j:
                    tw[key] = max(tw[key], abs(twist))
            if j.endswith("Leg") and "Up" not in j or "ForeArm" in j:
                leg = "Leg" in j
                hinge = np.array([1., 0, 0]) if leg else unit(np.cross(axis, [0, 0, 1.]))
                flex, side = swing @ hinge, np.linalg.norm(swing - hinge * (swing @ hinge))
                box = kn if leg else el
                box[0], box[1], box[2] = max(box[0], flex), min(box[1], flex), max(box[2], side)
        if n in d.get("floor", {}) and n != "schody" and k < 34:   # potem już wstaje
            t = d["floor"][n][k]
            y = b.pose(row, order) @ np.array(t[:3]) + t[3]
            if -y.min() > sink:
                sink, part = -y.min(), b.names[b.dense[y.argmin()].argmax()][10:] + f"@{k / 10:.1f}s"
    ok = kn[1] > -20 and kn[2] < 30 and el[1] > -20 and el[2] < 45 and tw["UpLeg"] < 50 and tw["Arm"] < 110 and sink < 0.2
    bad += not ok
    print(f"{'OK  ' if ok else 'ŹLE '} {n:10s} kolano {kn[1]:4.0f}..{kn[0]:4.0f} bok {kn[2]:3.0f} | łokieć {el[1]:4.0f}..{el[0]:4.0f} bok {el[2]:3.0f} | skręt "
          + " ".join(f"{k} {v:.0f}" for k, v in tw.items()) + f" | w podłodze {sink * 100:.0f} cm {part}")
print("WYNIK:", "OK" if not bad else f"{bad} ŹLE")
sys.exit(bad)
