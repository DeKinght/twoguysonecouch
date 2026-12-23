"""Naprawa odwróconych ścianek w modelach .glb: trójkąt nawinięty przeciwnie do swoich normalnych gra ukrywa, więc widać
przez niego na wylot. Skrypt odwraca kolejność wierzchołków w takich trójkątach (siatka, UV i normalne bez zmian).
double() włącza rysowanie materiałów z obu stron: otwarte skorupy (kask, abażur) i części wywrócone na lewą stronę
wyglądają wtedy normalnie, bo gra sama odwraca im oświetlenie. Oba kroki robi build.py po zapisie modelu;
starszym plikom pomaga autoload TwoSided (ponowny import kilkuset modeli trwałby bardzo długo).
python tools/furniture/fix_faces.py [-n] <plik.glb albo katalog> ...     (-n: tylko policz)
"""
import glob
import json
import os
import struct
import sys

import numpy as np

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def fix(path, dry=False):
    data = bytearray(open(path, "rb").read())
    n = struct.unpack_from("<I", data, 12)[0]
    g = json.loads(bytes(data[20:20 + n]))
    start = 28 + n
    flipped = total = bad_mats = 0

    def view(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        dt, c = CT[a["componentType"]], NC[a["type"]]
        step = v.get("byteStride", 0) or np.dtype(dt).itemsize * c
        off = start + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], c), dt, data, off, (step, np.dtype(dt).itemsize))

    seen = set()
    for m in g.get("meshes", []):
        for p in m["primitives"]:
            if p.get("mode", 4) != 4 or "indices" not in p or "NORMAL" not in p["attributes"] or p["indices"] in seen:
                continue
            if "extensions" in p and "KHR_draco_mesh_compression" in p["extensions"]:
                continue
            seen.add(p["indices"])
            pos = view(p["attributes"]["POSITION"]).astype(float)
            nrm = view(p["attributes"]["NORMAL"]).astype(float)
            idx = view(p["indices"])
            t = idx.reshape(-1, 3).astype(int)
            face = np.cross(pos[t[:, 1]] - pos[t[:, 0]], pos[t[:, 2]] - pos[t[:, 0]])
            size = np.linalg.norm(face, axis=1)
            bad = (np.einsum("ij,ij->i", face, nrm[t].sum(1)) < -.15 * size) & (size > 1e-12)
            total += len(t)
            flipped += int(bad.sum())
            if bad.any() and not dry:
                t[bad] = t[bad][:, [0, 2, 1]]
                idx[:, 0] = t.ravel()
    if flipped and not dry:
        open(path, "wb").write(data)
    return flipped, total


def double(path):
    raw = open(path, "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    g = json.loads(raw[20:20 + n])
    if all(m.get("doubleSided") for m in g.get("materials", [])):
        return False
    for m in g["materials"]:
        m["doubleSided"] = True
    doc = json.dumps(g, separators=(",", ":")).encode()
    doc += b" " * (-len(doc) % 4)
    rest = raw[20 + n:]
    open(path, "wb").write(raw[:8] + struct.pack("<I", 20 + len(doc) + len(rest)) + struct.pack("<I", len(doc)) + raw[16:20] + doc + rest)
    return True


if __name__ == "__main__":
    args = sys.argv[1:]
    dry = "-n" in args
    for a in [q for q in args if q != "-n"]:
        for f in sorted(glob.glob(os.path.join(a, "*.glb"))) if os.path.isdir(a) else [a]:
            k, n = fix(f, dry)
            if not dry and double(f):
                print(f"{f}: materiały z obu stron")
            if k:
                print(f"{f}: {k} z {n} trójkątów {'odwróconych' if dry else 'naprawionych'}")
