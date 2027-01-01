"""Poprawki modelu kamerdynera (pozszywany potwór z nawiedzonego dworu) po Meshy - siatka, szkielet i animacje bez zmian.

    python tools/characters/kamerdyner_fix.py <oryginał z Meshy.glb> assets/characters/kamerdyner/kamerdyner.glb

1. Podbródek trzymał się w połowie tułowia (Meshy wziął go za szyję) i rozciągał się przy każdym ruchu głowy. Wszystko powyżej
   szwu na szyi idzie teraz za głową, sam szew i kołnierz za tułowiem, a przejście mieści się na krótkim kawałku szyi.
2. Mapa wypukłości bez dużych plam i lżejszy połysk, jak u brygadzisty (brygadzista_fix.py).
3. Animacje bez kanałów, które niczego nie zmieniają (skala i przesunięcia kości stojące w miejscu) - o 5 MB mniej.
"""
import sys

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

sys.dont_write_bytecode = True
from brygadzista_fix import details  # noqa: E402
from janusz_fix import SIZE, Model, weld  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import bake  # noqa: E402

# Szew na szyi dookoła osi szyi: kąt od przodu -> wysokość i promień (zmierzone na teksturze, lewa i prawa strona uśrednione).
AXIS_Z = -0.02
ANGLE = np.array([0, 20, 40, 60, 80, 100, 120, 140, 160, 180.0])
SEAM_Y = np.array([1.014, 1.030, 1.046, 1.072, 1.096, 1.121, 1.136, 1.150, 1.156, 1.158])
SEAM_R = np.array([.123, .123, .126, .130, .137, .141, .140, .139, .132, .131])


def seam(p):
    """O ile punkt jest nad szwem i o ile dalej od osi szyi."""
    a = np.degrees(np.abs(np.arctan2(p[:, 0], p[:, 2] - AXIS_Z)))
    return p[:, 1] - np.interp(a, ANGLE, SEAM_Y), np.hypot(p[:, 0], p[:, 2] - AXIS_Z) - np.interp(a, ANGLE, SEAM_R), a


def head_part(m, up, out):
    """Wierzchołki głowy: część siatki, do której da się dojść od czubka bez przechodzenia przez szew."""
    w = weld(m.pos)
    wall = np.zeros(w.max() + 1, bool)
    wall[w[(up < .006) & (out < .03)]] = True
    edge = np.concatenate([m.tri[:, [0, 1]], m.tri[:, [1, 2]], m.tri[:, [2, 0]]])
    e = w[edge]
    e = e[~wall[e].any(1)]
    n = wall.size
    part = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)), directed=False)[1]
    top = part[w[m.pos[:, 1].argmax()]]
    return part[w] == top


def chin(m):
    up, out, angle = seam(m.pos)
    head = head_part(m, up, out)
    full = np.zeros((len(m.pos), len(m.names)))
    for k in range(4):
        np.add.at(full, (np.arange(len(m.pos)), m.joints[:, k].astype(int)), m.weights[:, k])
    i_head, i_neck, i_chest = (m.names.index("mixamorig:" + n) for n in ("Head", "Neck", "Spine2"))
    length = np.interp(angle, [0, 60, 110, 180], [.03, .045, .06, .05])
    t = np.clip((np.maximum(up, 0) + np.maximum(out, 0)) / length, 0, 1)
    t = t * t * (3 - 2 * t)
    full[head] = 0
    full[head, i_head] = t[head]
    full[head, i_chest] = 1 - t[head]
    cloth = ~head
    full[cloth, i_chest] += full[cloth, i_head] + full[cloth, i_neck]
    full[cloth, i_head] = full[cloth, i_neck] = 0
    order = np.argsort(-full, 1)[:, :4]
    top = np.take_along_axis(full, order, 1)
    m.joints = order.astype(m.joints.dtype)
    m.weights = (top / top.sum(1, keepdims=True)).astype(np.float32)
    print("głowa: %d z %d wierzchołków, najniżej %.3f" % (head.sum(), len(head), m.pos[head, 1].min()))


def slim(m):
    """Wyrzuca kanały animacji równe pozie spoczynkowej. Ruch zostaje co do bitu ten sam."""
    g = m.gltf
    size = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}
    rest = {"translation": [0, 0, 0], "scale": [1, 1, 1]}

    def read(i):
        a = g["accessors"][i]
        return np.frombuffer(m.views[a["bufferView"]], np.float32, a["count"] * size[a["type"]], a.get("byteOffset", 0)).reshape(a["count"], -1)

    dropped = 0
    for anim in g["animations"]:
        keep = []
        for c in anim["channels"]:
            path = c["target"]["path"]
            if path in rest:
                still = np.array(g["nodes"][c["target"]["node"]].get(path, rest[path]))
                if np.abs(read(anim["samplers"][c["sampler"]]["output"]) - still).max() < 1e-4:
                    dropped += 1
                    continue
            keep.append(c)
        anim["samplers"] = [anim["samplers"][c["sampler"]] for c in keep]
        anim["channels"] = [dict(c, sampler=i) for i, c in enumerate(keep)]
    # Same dane, do których nic już nie prowadzi, też wylatują z pliku.
    used = {s[k] for a in g["animations"] for s in a["samplers"] for k in ("input", "output")}
    used |= set(m.prim["attributes"].values()) | {m.prim["indices"]} | {s["inverseBindMatrices"] for s in g["skins"]}
    order = sorted(used)
    at = {old: new for new, old in enumerate(order)}
    g["accessors"] = [g["accessors"][i] for i in order]
    for a in g["animations"]:
        for s in a["samplers"]:
            s["input"], s["output"] = at[s["input"]], at[s["output"]]
    for s in g["skins"]:
        s["inverseBindMatrices"] = at[s["inverseBindMatrices"]]
    m.prim["attributes"] = {k: at[v] for k, v in m.prim["attributes"].items()}
    m.prim["indices"] = at[m.prim["indices"]]
    live = sorted({a["bufferView"] for a in g["accessors"]} | {i["bufferView"] for i in g["images"]})
    to = {old: new for new, old in enumerate(live)}
    m.views = [m.views[i] for i in live]
    g["bufferViews"] = [g["bufferViews"][i] for i in live]
    for x in g["accessors"] + g["images"]:
        x["bufferView"] = to[x["bufferView"]]
    print("wyrzucone kanały: %d" % dropped)


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    chin(m)
    slim(m)
    face = bake(m.uv, m.tri, m.pos, SIZE)[1]
    fine = np.clip(details(m.tex["normal"], face >= 0) + .5, 0, 255).astype(np.uint8)
    save(m, face, dst, np.asarray(Image.fromarray(fine).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))


if __name__ == "__main__":
    main()
