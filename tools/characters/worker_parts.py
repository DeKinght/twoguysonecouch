"""Tnie robotnika (jedna siatka, jedna tekstura) na części do szafy z ubraniami.

    python tools/characters/worker_parts.py [katalog_podglądu]

Wejście: assets/characters/worker/worker.glb (oryginał z Meshy, zostaje bez zmian).
Wyjście (assets/characters/worker/):
  worker_parts.glb    ten sam szkielet, skóra i animacje (kopiowane bez zmian), a zamiast jednej
                      siatki węzły: Body, hat_1 (kask), beard_1 (wąs). Bez tekstur.
  parts_detail.png    RGB: tekstura podzielona przez kolor bazowy strefy, x0.5 (cienie, szwy, nos)
  parts_zones_a.png   maski stref: R koszula, G jeans, B pas, A metal
  parts_zones_b.png   maski stref: R buty, G włosy, B zarost na brodzie (cień), reszta = skóra
  parts_normal.png    mapa normalnych

Dane wierzchołków dla shadera (shaders/worker_outfit.gdshader):
  UV2    współrzędne wzoru tkaniny, 1 = ok. 10,6 cm, bez szwu dla wzorów o okresie 1, 2, 4 i 8;
         na tułowiu x = 0 z przodu pośrodku, +/-8 na środku pleców
  COLOR  R: pozycja wzdłuż ręki (0 bark, 1 czubki palców; nadgarstek ok. 0,7), 0 = nie ręka
         G: 1 = łatka dorobiona pod kaskiem/wąsem (sama skóra, bez tekstury)
         B: czubek głowy: wysokość od linii kasku (0..1), do włosów malowanych shaderem

Strefy rozpoznajemy po kolorze i miejscu na ciele. Pod kaskiem i wąsem model nie miał głowy, więc
Body dostaje łatki: trójkąty kasku ułożone w kopułę czaszki i nową siatkę wargi w obrysie wąsa.
"""
import json
import os
import struct
import sys

import numpy as np
from matplotlib.colors import rgb_to_hsv
from matplotlib.path import Path
from PIL import Image
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import distance_transform_edt, uniform_filter
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import spsolve
from scipy.spatial import Delaunay

DIR = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "characters", "worker")
SIZE = 2048
EDGE = 6                # szerokość zabrudzonego paska na granicy stref [px]
UNIT = 0.106            # metry na jednostkę wzoru
SKULL_HEIGHT = 0.21     # wysokość kopuły czaszki nad linią kasku
SKIN, SHIRT, DENIM, BELT, METAL, BOOTS, HAIR, HELMET, STACHE = range(9)
# kolory bazowe stref (sRGB 0..1) - przez nie dzielimy teksturę
BASE = np.array([[254, 181, 144], [255, 255, 255], [39, 86, 132], [128, 82, 45], [205, 205, 205],
                 [122, 84, 48], [62, 34, 30], [251, 204, 52], [62, 34, 30]]) / 255.0

CTYPE = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + n]), data[28 + n:]


def accessor(gltf, blob, index):
    a = gltf["accessors"][index]
    v = gltf["bufferViews"][a["bufferView"]]
    dtype, n = CTYPE[a["componentType"]], NCOMP[a["type"]]
    size = np.dtype(dtype).itemsize * n
    assert v.get("byteStride", size) == size, "przeplatane bufory nieobsługiwane"
    start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(blob, dtype, a["count"] * n, start).reshape(-1, n)


def bake(uv, tri, values, size):
    """Wartości wierzchołków rozłożone w przestrzeni tekstury + numer trójkąta (-1 = pusto)."""
    out = np.zeros((size, size, values.shape[1]), np.float32)
    face = np.full((size, size), -1, np.int32)
    pts = uv * size - 0.5
    for f, t in enumerate(tri):
        p = pts[t]
        x0, y0 = np.maximum(np.floor(p.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int), size - 1)
        d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
        if abs(d) < 1e-12 or x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a = ((p[1, 1] - p[2, 1]) * (gx - p[2, 0]) + (p[2, 0] - p[1, 0]) * (gy - p[2, 1])) / d
        b = ((p[2, 1] - p[0, 1]) * (gx - p[2, 0]) + (p[0, 0] - p[2, 0]) * (gy - p[2, 1])) / d
        c = 1 - a - b
        m = (a >= -0.02) & (b >= -0.02) & (c >= -0.02)
        w = np.stack([a[m], b[m], c[m]], 1)
        out[gy[m], gx[m]] = w @ values[t]
        face[gy[m], gx[m]] = f
    return out, face


def classify(tex, pos, used):
    hsv = rgb_to_hsv(tex)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    yellow = (h > 0.105) & (h < 0.16) & (s > 0.5) & (v > 0.6)
    blue = (h > 0.5) & (h < 0.72) & (s > 0.12)
    brown = (v < 0.66) & ~blue & (h < 0.14) | (v < 0.36)
    red = (h > 0.95) | (h < 0.03)
    zone = np.full(h.shape, SKIN, np.uint8)
    zone[(y > 0.7) & (y < 1.2) & red & (np.abs(x) < 0.5) & (s > 0.1)] = SHIRT
    zone[(y > 1.1) & (z > 0.05) & red] = SKIN  # nos, policzki, broda
    zone[blue & (y < 1.2)] = DENIM
    zone[brown & (y > 0.36) & (y < 0.68)] = BELT
    grey = (s < 0.25) & (v > 0.35) & ~blue
    zone[(yellow & (y < 1.05)) | (grey & (y > 0.42) & (y < 0.62) & (np.abs(x) < 0.36))] = METAL
    zone[(y < 0.17) & ~blue] = BOOTS
    dark = brown & (y > 1.05)
    zone[dark] = HAIR
    zone[dark & (z > 0.09) & (np.abs(x) < 0.24) & (y < 1.34)] = STACHE
    zone[((y > 1.25) & yellow) | ((y > 1.3) & brown & (v > 0.36))] = HELMET
    # Obwódki guzików (między złotem a jeansem) wychodzą w kolorze skóry, a tu skóry nie ma.
    zone[(zone == SKIN) & (y > 0.75) & (y < 0.955) & (np.abs(x) < 0.28) & (z > 0.08)] = DENIM
    k = 5 * h.shape[0] // 1024 | 1
    for _ in range(2):
        votes = np.stack([uniform_filter((used & (zone == i)).astype(np.float32), k) for i in range(9)])
        zone = np.where(used, votes.argmax(0), 0).astype(np.uint8)
    return zone


def adjacency(tri, n):
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    m = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr()
    return ((m + m.T) > 0).astype(float).tocsr()


def main_patch(sel, tri, n):
    """Największy spójny kawałek zaznaczonych trójkątów, z zaklejonymi dziurkami."""
    def pieces(mask):
        idx = np.flatnonzero(mask)
        rows = np.repeat(idx, 3)
        m = coo_matrix((np.ones(len(rows)), (rows, tri[idx].ravel())), (len(tri), n)).tocsr()
        # spójność przez krawędzie: dwa trójkąty z 2 wspólnymi wierzchołkami
        link = (m @ m.T) >= 2
        _, lab = connected_components(link)
        return idx, lab[idx]

    idx, lab = pieces(sel)
    sel = np.zeros(len(tri), bool)
    sel[idx[lab == np.bincount(lab).argmax()]] = True
    idx, lab = pieces(~sel)
    mine = np.zeros(n, bool)
    mine[tri[sel]] = True
    for k in range(lab.max() + 1):  # dziurki stykają się z kawałkiem; odprysk siatki z tułowia nie
        hole = idx[lab == k]
        if k != np.bincount(lab).argmax() and mine[tri[hole]].any():
            sel[hole] = True
    return sel


def boundary(sel, tri):
    """Pętle brzegowe zaznaczenia, najdłuższa pierwsza. Siatka z Meshy ma zdegenerowane i podwójne
    trójkąty, więc krawędzie liczymy modulo 2 - wtedy brzeg zawsze się domyka."""
    t = tri[sel]
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=1)
    e = e[e[:, 0] != e[:, 1]]
    e, n = np.unique(e, axis=0, return_counts=True)
    links = {}
    for a, b in e[n % 2 == 1].tolist():
        links.setdefault(a, set()).add(b)
        links.setdefault(b, set()).add(a)
    loops = []
    while links:
        path = [next(iter(links))]
        while path[-1] in links:
            a = path[-1]
            b = links[a].pop()
            links[b].discard(a)
            for v in (a, b):
                if not links.get(v, True):
                    del links[v]
            if b in path:  # domknięta pętla (także boczne oczko ósemki)
                k = path.index(b)
                loops.append(path[k:])
                path = path[:k + 1]
            else:
                path.append(b)
    loops.sort(key=len, reverse=True)
    print("  pętle brzegowe:", [len(x) for x in loops])
    return loops


def relax(verts, fixed, values, adj):
    """Błona napięta na brzegu: każdy wolny wierzchołek = średnia sąsiadów."""
    free = np.setdiff1d(verts, fixed)
    lap = diags(np.asarray(adj.sum(1)).ravel()) - adj
    out = values.copy()
    a = lap[free][:, free].tocsc()
    rhs = -(lap[free][:, fixed] @ values[fixed])
    out[free] = np.stack([spsolve(a, rhs[:, i]) for i in range(values.shape[1])], 1)
    return out


def smooth_normals(pos, tri):
    n = np.zeros_like(pos)
    f = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    for i in range(3):
        np.add.at(n, tri[:, i], f)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


def build_skull(pos, tri, sel):
    """Kopuła czaszki z trójkątów kasku. Zwraca nowe pozycje i wysokość 0..1."""
    t = tri[sel]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
    verts = np.unique(tri[sel])
    loop = np.array(boundary(sel, tri)[0])
    center = pos[loop].mean(0)
    # Rozpłaszczenie na koło: brzeg na okręgu, równo co wierzchołek, wnętrze jak napięta błona.
    d = pos[loop] - center
    la = np.unwrap(np.arctan2(d[:, 2], d[:, 0]))
    even = la[0] + np.sign(la[-1] - la[0]) * 2 * np.pi * np.arange(len(loop)) / len(loop)
    even += np.mean(la - even)
    disk = np.zeros((len(pos), 2))
    disk[loop] = np.stack([np.cos(even), np.sin(even)], 1)
    disk = relax(verts, loop, disk, adjacency(t, len(pos)))
    r = np.clip(np.linalg.norm(disk, axis=1), 0, 1)
    a = np.mod(np.arctan2(disk[:, 1], disk[:, 0]), 2 * np.pi)
    order = np.argsort(np.mod(even, 2 * np.pi))
    ea, ring = np.mod(even, 2 * np.pi)[order], pos[loop][order]
    # Im dalej od brzegu, tym gładszy obrys (brzeg jest postrzępiony).
    n = len(loop)
    k = np.exp(-0.5 * (np.minimum(np.arange(n), n - np.arange(n)) / 3.0) ** 2)
    soft = np.real(np.fft.ifft(np.fft.fft(ring, axis=0) * np.fft.fft(k / k.sum())[:, None], axis=0))
    at = lambda vals: np.stack([np.interp(a, ea, vals[:, i], period=2 * np.pi) for i in range(3)], 1)
    free = np.setdiff1d(verts, loop)
    # Błona ściąga punkty do środka: rozkładamy promienie równo po kopule.
    r[free] = np.sqrt(np.argsort(np.argsort(r[free])) / len(free)) * 0.96
    mix = np.clip((1 - r) / 0.25, 0, 1)[:, None]
    edge = at(ring) * (1 - mix) + at(soft) * mix
    side, up = np.sin(r * np.pi / 2), np.cos(r * np.pi / 2)
    out = pos.copy()
    dome = center + (edge - center) * side[:, None]
    dome[:, 1] += SKULL_HEIGHT * up
    out[free] = dome[free]
    height = np.zeros(len(pos))
    height[free] = np.clip(up[free], 0.02, 1)
    return out, height


def build_lip(pos, tri, sel):
    """Gładka twarz pod wąsem: nowa siatka w obrysie wąsa. Brzeg wąsa leży na twarzy (walec o promieniu
    ok. 22 cm), więc reszty głowy nie ruszamy. Trójkątów samego wąsa użyć się nie da - jego obrys
    jest wklęsły i by się pofałdowały. Zwraca (nowe punkty, trójkąty na pozycjach + nowych punktach)."""
    axis, scale = np.array([0.0, -0.02]), 0.22
    loop = np.array(boundary(sel, tri)[0])
    d = pos[loop][:, [0, 2]] - axis
    poly = np.stack([np.arctan2(d[:, 0], d[:, 1]) * scale, pos[loop][:, 1]], 1)
    # pod nosem brzeg odstaje (0,24) - wnętrze ma iść po twarzy, nie po nosie
    fit = RBFInterpolator(poly, np.minimum(np.linalg.norm(d, axis=1), 0.223), smoothing=1e-3)

    outline = Path(poly)
    step = 0.014
    lo, hi = poly.min(0), poly.max(0)
    grid = np.stack(np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step)), -1).reshape(-1, 2)
    grid = grid[outline.contains_points(grid)]
    grid = grid[np.linalg.norm(grid[:, None] - poly[None], axis=2).min(1) > step * 0.6]
    q = grid[:, 0] / scale
    rad = np.minimum(fit(grid), 0.224)
    new = np.stack([np.sin(q) * rad + axis[0], grid[:, 1], np.cos(q) * rad + axis[1]], 1)

    # Triangulacja musi zawierać cały brzeg: brakującym krawędziom dokładamy środki.
    ring, ring3 = poly, pos[loop]
    index = loop.tolist()
    for _ in range(8):
        pts = np.concatenate([ring, grid])
        t = Delaunay(pts).simplices
        t = t[outline.contains_points(pts[t].mean(1))]
        e = {tuple(sorted(k)) for f in t.tolist() for k in ((f[0], f[1]), (f[1], f[2]), (f[2], f[0]))}
        n = len(ring)
        gaps = [i for i in range(n) if tuple(sorted((i, (i + 1) % n))) not in e]
        if not gaps:
            break
        for i in reversed(gaps):
            k = (i + 1) % n
            ring = np.insert(ring, i + 1, (ring[i] + ring[k]) / 2, 0)
            ring3 = np.insert(ring3, i + 1, (ring3[i] + ring3[k]) / 2, 0)
            index.insert(i + 1, -1)
    print("  krawędzie brzegu bez trójkąta:", len(gaps), " dołożone punkty:", len(ring) - len(loop))
    base = len(pos)
    added = [i for i, v in enumerate(index) if v < 0]
    for k, i in enumerate(added):
        index[i] = base + k
    allnew = np.concatenate([ring3[added].reshape(-1, 3), new])
    index = np.array(index + (base + len(added) + np.arange(len(grid))).tolist())
    t = index[t]
    p = np.concatenate([pos, allnew])
    f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    outward = np.einsum("ij,ij->i", f, p[t].mean(1) - np.array([0, 1.23, -0.02])) > 0
    t[~outward] = t[~outward][:, ::-1]
    return allnew, t


def head_only(n, head):
    j = np.zeros((n, 4), np.uint8)
    j[:, 0] = head
    w = np.zeros((n, 4), np.float32)
    w[:, 0] = 1
    return j, w


def pattern_coords(pos, tri, limb):
    """UV2 na narożnik trójkąta: walec wokół tułowia, każdej ręki i nogi."""
    p = pos[tri]
    out = np.zeros((len(tri), 3, 2))
    for part, (origin, axis, front, repeats) in {
        0: ((0, 0, -0.02), (0, 1, 0), (0, 0, 1), 16),
        1: ((0.26, 1.02, -0.06), (0.62, -0.78, 0), (0, 0, 1), 8),
        2: ((-0.26, 1.02, -0.06), (-0.62, -0.78, 0), (0, 0, 1), 8),
        3: ((0.17, 0, -0.03), (0, 1, 0), (0, 0, 1), 8),
        4: ((-0.17, 0, -0.03), (0, 1, 0), (0, 0, 1), 8),
    }.items():
        m = limb == part
        axis = np.array(axis, float) / np.linalg.norm(axis)
        front = np.array(front, float)
        side = np.cross(axis, front)
        d = p[m] - np.array(origin)
        ang = np.arctan2(d @ side, d @ front) / (2 * np.pi)
        # trójkąt przecinający szew z tyłu: wyrównaj do pierwszego narożnika
        ang -= np.round(ang - ang[:, :1])
        out[m] = np.stack([ang * repeats, (d @ axis) / UNIT], -1)
    return out


def write_glb(path, gltf, blob, meshes, node_index):
    """Podmienia siatkę w pliku; szkielet, skóra i animacje zostają bajt w bajt."""
    old = {i for p in gltf["meshes"][0]["primitives"] for i in [*p["attributes"].values(), p["indices"]]}
    views, accs, data, remap = [], [], bytearray(), {}

    def add_view(raw, target=None):
        while len(data) % 4:
            data.append(0)
        v = {"buffer": 0, "byteOffset": len(data), "byteLength": len(raw)}
        if target:
            v["target"] = target
        data.extend(raw)
        views.append(v)
        return len(views) - 1

    for i in range(len(gltf["accessors"])):
        if i in old:
            continue
        arr, a = accessor(gltf, blob, i), dict(gltf["accessors"][i])
        a.pop("byteOffset", None)
        a["bufferView"] = add_view(arr.tobytes())
        remap[i] = len(accs)
        accs.append(a)
    for s in gltf["skins"]:
        s["inverseBindMatrices"] = remap[s["inverseBindMatrices"]]
    for anim in gltf["animations"]:
        for s in anim["samplers"]:
            s["input"], s["output"] = remap[s["input"]], remap[s["output"]]

    def add(arr, ctype, kind, target=34962, norm=False):
        a = {"bufferView": add_view(arr.astype(CTYPE[ctype]).tobytes(), target),
             "componentType": ctype, "count": len(arr), "type": kind}
        if norm:
            a["normalized"] = True
        if kind == "VEC3" and ctype == 5126:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accs.append(a)
        return len(accs) - 1

    gltf["meshes"], gltf["materials"] = [], [{"name": "Outfit", "doubleSided": True}]
    skin = gltf["nodes"][node_index]["skin"]
    parent = next((n for n in gltf["nodes"] if node_index in n.get("children", [])), None)
    siblings = parent["children"] if parent else gltf["scenes"][0]["nodes"]
    for i, (name, m) in enumerate(meshes.items()):
        gltf["meshes"].append({"name": name, "primitives": [{"material": 0, "attributes": {
            "POSITION": add(m["pos"], 5126, "VEC3"), "NORMAL": add(m["nrm"], 5126, "VEC3"),
            "TEXCOORD_0": add(m["uv"], 5126, "VEC2"), "TEXCOORD_1": add(m["uv2"], 5126, "VEC2"),
            "COLOR_0": add(m["col"], 5121, "VEC4", norm=True),
            "JOINTS_0": add(m["joints"], 5121, "VEC4"), "WEIGHTS_0": add(m["weights"], 5126, "VEC4"),
        }, "indices": add(m["idx"].reshape(-1, 1), 5125, "SCALAR", 34963)}]})
        node = {"name": name, "mesh": i, "skin": skin}
        if i == 0:
            gltf["nodes"][node_index] = node
        else:
            gltf["nodes"].append(node)
            siblings.append(len(gltf["nodes"]) - 1)
    for key in ("images", "textures", "samplers"):
        gltf.pop(key, None)
    gltf["accessors"], gltf["bufferViews"] = accs, views
    while len(data) % 4:
        data.append(0)
    gltf["buffers"] = [{"byteLength": len(data)}]
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(data)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(data), 0x004E4942) + bytes(data))


def save_textures(tex, normal, zone, used, pos, left):
    near = distance_transform_edt(~used, return_distances=False, return_indices=True)
    spread = lambda a: a[near[0], near[1]]  # margines wokół wysp, żeby mipmapy nie ciągnęły czerni
    lum = tex.mean(-1)
    detail = np.clip(tex / BASE[zone], 0, 2) * 0.5
    detail[zone == SHIRT] = 0.5  # krata znika - wzór daje shader
    # Cień zarostu na brodzie: osobna maska, a sama skóra bez szarości.
    hsv = rgb_to_hsv(tex)
    chin = (zone == SKIN) & (pos[..., 1] > 1.0) & (pos[..., 1] < 1.3) & (pos[..., 2] > -0.05)
    stubble = np.where(chin, np.clip((0.40 - hsv[..., 1]) / 0.25, 0, 1), 0)
    clean = chin & (stubble > 0.02)
    detail[clean] = 0.5
    for i in (HAIR, STACHE):
        m = zone == i
        detail[m] = np.clip(lum[m] / BASE[i].mean(), 0.5, 1.6)[:, None] * 0.5
    # Jeans, pas i buty: tylko jasność (szwy w kolorze tkaniny, nie rdzawe na innym lakierze).
    grey = np.isin(zone, (DENIM, BELT, BOOTS))
    detail[grey] = np.clip(lum[grey] / BASE[zone[grey]].mean(-1), 0, 2)[:, None] * 0.5
    # Pasek przy granicy strefy ma domieszkę koloru sąsiada - bierzemy piksel z głębi tej samej strefy.
    for i in range(9):
        m = used & (zone == i)
        inner = m & (distance_transform_edt(m | ~used) > EDGE)
        if inner.any():
            src = distance_transform_edt(~inner, return_distances=False, return_indices=True)
            rim = m & ~inner
            detail[rim] = detail[src[0][rim], src[1][rim]]
            stubble[rim] = stubble[src[0][rim], src[1][rim]]
    detail[zone == SKIN] = np.maximum(detail[zone == SKIN], 0.33)  # ciemne obwódki przy wąsie
    near_lip = distance_transform_edt(zone != STACHE) < 14
    detail[near_lip & (zone == SKIN) & (pos[..., 1] < 1.19)] = 0.5
    detail[left], stubble[left] = 0.5, 0
    normal = normal.copy()
    normal[left] = (0.5, 0.5, 1.0)
    z = spread(np.where(left, SKIN, zone))
    img = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    img(spread(detail)).save(os.path.join(DIR, "parts_detail.png"))
    img(np.stack([z == SHIRT, z == DENIM, z == BELT, z == METAL], -1).astype(float)).save(
        os.path.join(DIR, "parts_zones_a.png"))
    img(np.stack([z == BOOTS, z == HAIR, spread(stubble)], -1).astype(float)).save(
        os.path.join(DIR, "parts_zones_b.png"))
    # Przy kasku i wąsie mapa normalnych ma odcisk ich krawędzi - bez nich zostałaby bruzda.
    near_part = distance_transform_edt(~np.isin(zone, (HELMET, STACHE))) < 14
    normal[near_part & np.isin(zone, (SKIN, HAIR))] = (0.5, 0.5, 1.0)
    img(spread(normal)).save(os.path.join(DIR, "parts_normal.png"))


def main():
    gltf, blob = read_glb(os.path.join(DIR, "worker.glb"))
    node_index = next(i for i, n in enumerate(gltf["nodes"]) if "mesh" in n)
    prim = gltf["meshes"][0]["primitives"][0]
    at = {k: accessor(gltf, blob, i) for k, i in prim["attributes"].items()}
    tri = accessor(gltf, blob, prim["indices"]).reshape(-1, 3).astype(int)
    pos = at["POSITION"].astype(float)

    def texture(name):
        im = Image.open(os.path.join(DIR, name)).convert("RGB")
        return np.asarray(im.resize((SIZE, SIZE), Image.BOX)) / 255.0
    tex, normal = texture("worker_texture_0.png"), texture("worker_normal.png")
    baked, face = bake(at["TEXCOORD_0"], tri, pos, SIZE)
    used = face >= 0
    zone = classify(tex, baked, used)

    # sklejone pozycje: wierzchołki rozcięte przez UV to ten sam punkt siatki
    _, first, weld = np.unique(np.round(pos, 6), axis=0, return_index=True, return_inverse=True)
    weld = weld.ravel()
    wpos, wtri = pos[first], weld[tri]
    votes = np.zeros((len(tri), 9))
    np.add.at(votes, (face[used], zone[used]), 1)
    fzone = votes.argmax(1)
    adj = adjacency(wtri, len(wpos))
    names = [gltf["nodes"][i]["name"] for i in gltf["skins"][0]["joints"]]
    head = names.index("mixamorig:Head")

    print("kask")
    helmet = main_patch(fzone == HELMET, wtri, len(wpos))
    skull, height = build_skull(wpos, wtri, helmet)
    print("wąs")
    stache = main_patch(fzone == STACHE, wtri, len(wpos))
    lip_new, lip_tri = build_lip(wpos, wtri, stache)

    # Piksele kasku i wąsa, które zostały na trójkątach ciała, to już zwykła skóra.
    left = used & np.isin(zone, (HELMET, STACHE)) & ~(helmet | stache)[face]
    left |= used & (zone == HAIR) & (baked[..., 2] > 0.07)  # cień pod wąsem, nie włosy
    save_textures(tex, normal, zone, used, baked, left)

    # Ciało z łatkami: wspólne normalne, żeby na brzegu łatki nie było widać szwu.
    joined = np.concatenate([skull, lip_new])
    joined_nrm = smooth_normals(joined, np.concatenate([wtri[~stache], lip_tri]))
    patched = np.zeros(len(wpos), bool)
    patched[np.unique(wtri[helmet | stache])] = True

    rims = np.zeros(len(wpos), bool)  # punkty wspólne łatek i reszty ciała
    rims[np.intersect1d(wtri[helmet | stache], wtri[~helmet & ~stache])] = True

    # część ciała na trójkąt (do wzorów): po kościach
    w = np.zeros((len(pos), 5))
    for slot in range(4):
        for bone, name in enumerate(names):
            part = 0
            if "Arm" in name or "Hand" in name:
                part = 1 if "Left" in name else 2
            elif "Leg" in name or "Foot" in name or "Toe" in name:
                part = 3 if "Left" in name else 4
            m = at["JOINTS_0"][:, slot] == bone
            w[m, part] += at["WEIGHTS_0"][m, slot]
    limb = w[tri].sum(1).argmax(1)
    limb[(limb >= 3) & (pos[tri][:, :, 1].mean(1) > 0.42)] = 0  # biodra jak tułów
    uv2 = pattern_coords(pos, tri, limb)
    axis = np.array([0.62, -0.78]) / np.hypot(0.62, 0.78)
    along = (np.abs(pos[:, 0]) - 0.24) * axis[0] + (pos[:, 1] - 1.04) * axis[1]
    arm = np.where(w[:, 1] + w[:, 2] > 0.02, np.clip(along / 0.78, 0.004, 1), 0)

    def part_mesh(sel, patch=None, crown=None):
        """patch: None = część bez zmian, False = ciało, True = łatka dorobiona na ciele."""
        t = tri[sel]
        p = pos if patch is None else joined[weld]
        corner = t.ravel()
        col = np.zeros((len(corner), 4))
        col[:, 0], col[:, 3] = arm[corner], 1
        if patch:
            col[:, 0], col[:, 1] = 0, 1
        if crown is not None:
            col[:, 2] = crown[weld][corner]
        joints, weights = at["JOINTS_0"][corner], at["WEIGHTS_0"][corner]
        if patch:
            # Wnętrze łatki sztywno na głowie, a brzeg z wagami ciała - inaczej w ruchu robią się szczeliny.
            inner = ~rims[weld[corner]]
            joints, weights = joints.copy(), weights.copy()
            joints[inner], weights[inner] = head_only(inner.sum(), head)
        nrm = at["NORMAL"][corner].copy()
        if patch is not None:
            m = patched[weld[corner]]
            nrm[m] = joined_nrm[weld[corner][m]]
        rows = dict(pos=p[corner], nrm=nrm, uv=at["TEXCOORD_0"][corner],
                    uv2=uv2[sel].reshape(-1, 2), col=col, joints=joints, weights=weights)
        return rows

    def lip_mesh():
        """Warga: wierzchołki brzegu mają wagi ciała, nowe punkty idą sztywno z głową."""
        corner = lip_tri.ravel()
        joints, weights = head_only(len(corner), head)
        old = corner < len(wpos)
        src = first[corner[old]]
        joints[old], weights[old] = at["JOINTS_0"][src], at["WEIGHTS_0"][src]
        p = joined[corner]
        col = np.tile([0.0, 1.0, 0.0, 1.0], (len(corner), 1))
        # uv nie jest używane (sama skóra), ale musi być niezerowe, żeby dało się policzyć styczne
        return dict(pos=p, nrm=joined_nrm[corner], uv=p[:, :2] % 1.0, uv2=p[:, :2], col=col,
                    joints=joints, weights=weights)

    def finish(chunks):
        rows = {k: np.concatenate([c[k] for c in chunks]) for k in chunks[0]}
        rows["col"] = np.round(rows["col"] * 255)
        key = np.concatenate([np.round(rows[k].astype(float), 5) for k in rows], 1)
        _, i, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        out = {k: v[i] for k, v in rows.items()}
        out["idx"] = inv.ravel()
        return out

    body = ~helmet & ~stache
    meshes = {
        "Body": finish([part_mesh(body, False), part_mesh(helmet, True, height), lip_mesh()]),
        "hat_1": finish([part_mesh(helmet)]),
        "beard_1": finish([part_mesh(stache)]),
    }
    for m in ("hat_1", "beard_1"):  # sztywno na głowie, jak dorobione pod nimi łatki
        meshes[m]["joints"], meshes[m]["weights"] = head_only(len(meshes[m]["pos"]), head)
    for name, m in meshes.items():
        print(name, len(m["pos"]), "wierzch.", len(m["idx"]) // 3, "trójk.")
    write_glb(os.path.join(DIR, "worker_parts.glb"), gltf, blob, meshes, node_index)


if __name__ == "__main__":
    main()
