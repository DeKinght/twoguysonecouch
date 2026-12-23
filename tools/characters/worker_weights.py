"""Ogrodniczki trzymają się tułowia, a nie ramion: bez tego uniesiona ręka ciągnie dżins spod pachy.

    python tools/characters/worker_weights.py

Zmienia w worker_parts.glb tylko wagi kości siatki Body (JOINTS_0/WEIGHTS_0, ten sam rozmiar pliku).
Uruchomić po worker_parts.py. Drugie uruchomienie na tym samym pliku nic nie psuje, ale rozmywa przejście odrobinę dalej.
"""
import os

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix, diags

from worker_parts import DIR, accessor, read_glb

KEEP = 0.12      # ile wagi ramienia zostaje na dżinsie
SMOOTH = 5       # rozmycie przejścia dżins/rękaw [oczka siatki]


def main():
    path = os.path.join(DIR, "worker_parts.glb")
    gltf, blob = read_glb(path)
    names = [gltf["nodes"][i]["name"] for i in gltf["skins"][0]["joints"]]
    prim = gltf["meshes"][0]["primitives"][0]
    at = {k: accessor(gltf, blob, i) for k, i in prim["attributes"].items()}
    tri = accessor(gltf, blob, prim["indices"]).reshape(-1, 3).astype(int)
    pos, uv = at["POSITION"], at["TEXCOORD_0"]

    tex = np.asarray(Image.open(os.path.join(DIR, "worker_texture_0.png")).convert("RGB")).astype(float)
    h, w = tex.shape[:2]
    c = tex[np.clip(uv[:, 1] * h, 0, h - 1).astype(int), np.clip(uv[:, 0] * w, 0, w - 1).astype(int)]
    blue = (c[:, 2] > c[:, 0] * 1.25) & (c[:, 2] > 45) & (pos[:, 1] < 1.05)

    _, weld = np.unique(np.round(pos, 5), axis=0, return_inverse=True)
    weld = weld.ravel()
    n = weld.max() + 1
    count = np.bincount(weld, minlength=n)
    full = np.zeros((n, len(names)))
    for k in range(4):
        np.add.at(full, (weld, at["JOINTS_0"][:, k]), at["WEIGHTS_0"][:, k])
    full /= full.sum(1, keepdims=True)
    denim = np.bincount(weld, blue, minlength=n) / count > 0.5
    t = weld[tri]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    adj = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr()
    adj = ((adj + adj.T) > 0).astype(float).tocsr()

    # Guziki, szwy i łaty wewnątrz dżinsu też są dżinsem.
    torso = np.abs(np.array([np.bincount(weld, pos[:, i], minlength=n) / count for i in range(3)]).T)
    for _ in range(3):
        denim |= (adj @ denim / np.maximum(adj.sum(1).A1, 1) > 0.6) & (torso[:, 0] < 0.3)
    arm = np.array(["Arm" in x or "Hand" in x for x in names])
    spine = names.index("mixamorig:Spine2")
    out = full.copy()
    moved = full[denim][:, arm].sum(1) * (1 - KEEP)
    rest = np.where(arm, 0, full[denim])
    rest[:, spine] += 1e-3
    out[denim] = np.where(arm, full[denim] * KEEP, full[denim]) + rest / rest.sum(1, keepdims=True) * moved[:, None]
    # Rękaw przejmuje naciąg: łagodne przejście kilka oczek od granicy, reszta ciała bez zmian.
    near = (denim & (full[:, arm].sum(1) > 0.02)).astype(float)
    for _ in range(SMOOTH):
        near = np.maximum(near, (adj @ near > 0).astype(float))
    avg = diags(1 / np.maximum(adj.sum(1).A1, 1)) @ adj
    for _ in range(SMOOTH):
        mean = avg @ out
        out = np.where((near > 0)[:, None], out * 0.5 + mean * 0.5, out)

    order = np.argsort(-out, 1)[:, :4]
    val = np.take_along_axis(out, order, 1)
    val /= val.sum(1, keepdims=True)
    touched = (near > 0)[weld]
    joints, weights = at["JOINTS_0"].copy(), at["WEIGHTS_0"].copy()
    joints[touched], weights[touched] = order[weld][touched], val[weld][touched]

    data = bytearray(open(path, "rb").read())
    start = len(data) - len(blob)
    for key, arr in (("JOINTS_0", joints), ("WEIGHTS_0", weights)):
        a = gltf["accessors"][prim["attributes"][key]]
        o = start + gltf["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = arr.astype(at[key].dtype).tobytes()
        data[o:o + len(raw)] = raw
    open(path, "wb").write(data)
    print("dżins:", denim.sum(), "z wagą ramion:", int((full[denim][:, arm].sum(1) > 0.05).sum()), "zmienione wierzchołki:", int(touched.sum()), "/", len(pos))


if __name__ == "__main__":
    main()
