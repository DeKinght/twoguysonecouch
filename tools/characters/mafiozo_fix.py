"""Poprawki modelu mafioza po Meshy - bez ruszania szkieletu, animacji i numeracji reszty wierzchołków.

    python tools/characters/mafiozo_fix.py <oryginał z Meshy.glb> assets/characters/mafiozo/mafiozo.glb

1. Szelki i krawat: farba na teksturze miała poszarpane brzegi (biel na koszuli, czerń na szelkach). Siatka jest dobra, więc każdy
   trójkąt dostaje jedną część (koszula, szelka, metal), z granicą po załamaniach siatki, a źle pomalowane miejsca biorą
   kolor z czystej farby tej samej części.
2. Sygnet: krzywa pięciokątna nakrętka wycięta, w jej miejscu obrączka z grubą prostokątną tarczą i grawerem (Ring).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_cdt, distance_transform_edt, gaussian_filter
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import breadth_first_order, maximum_flow
from scipy.spatial import cKDTree

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model, Part, weld  # noqa: E402
from worker_parts import bake  # noqa: E402

OTHER, SHIRT, IVORY, METAL = range(4)
WAIST = 0.545      # niżej są spodnie i pasek [m]
# Sygnet: wierzchołki starej nakrętki (numer po sklejeniu szwów), środek palca, kierunek palca (ku paznokciowi) i tarczy.
OLD_RING = (4964, 4972, 4975, 4981, 4984, 4988, 4989, 4990, 4992, 4994, 4995)
FINGER = np.array([0.4585, 0.4045, 0.0225])
ALONG = np.array([-0.175, -0.973, 0.150]) / np.linalg.norm([-0.175, -0.973, 0.150])
OUT = np.array([0.975, -0.17, 0.13])
OUT = OUT - ALONG * (OUT @ ALONG)
OUT /= np.linalg.norm(OUT)
ACROSS = np.cross(ALONG, OUT)
FOLD = 22.0        # od takiego załamania w głąb [stopnie] granica części wypada na krawędzi


def neighbours(m):
    """Pary trójkątów ze wspólną krawędzią: (a, b, długość, kąt: + wypukły, - wklęsły)."""
    w = weld(m.pos)
    side = {}
    for i, t in enumerate(m.tri):
        for a, b in ((0, 1), (1, 2), (2, 0)):
            side.setdefault(tuple(sorted((w[t[a]], w[t[b]]))), []).append(i)
    at = np.zeros((w.max() + 1, 3))
    at[w] = m.pos
    p = m.pos[m.tri]
    mid, n = p.mean(1), np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    out = []
    for (a, b), l in side.items():
        for i, j in ((l[x], l[y]) for x in range(len(l)) for y in range(x + 1, len(l))):
            ang = np.degrees(np.arccos(np.clip(n[i] @ n[j], -1, 1)))
            out.append((i, j, np.linalg.norm(at[a] - at[b]), ang if (mid[j] - mid[i]) @ n[i] < 0 else -ang))
    return np.array(out)


def cut(cost0, cost1, pairs, price):
    """Najtańszy podział na 0/1: koszt etykiety w każdym trójkącie + cena granicy na krawędziach."""
    n, big = len(cost0), 1e7
    a, b = pairs[:, 0].astype(int), pairs[:, 1].astype(int)
    src, dst = np.full(n, n), np.full(n, n + 1)
    i = np.arange(n)
    rows = np.concatenate([src, i, a, b])
    cols = np.concatenate([i, dst, b, a])
    caps = (np.concatenate([cost1, cost0, price, price]) * big).astype(np.int64).clip(0, 2 ** 30).astype(np.int32)
    g = coo_matrix((caps, (rows, cols)), (n + 2, n + 2)).tocsr()
    rest = g - maximum_flow(g, n, n + 1).flow
    rest.data[rest.data < 0] = 0
    rest.eliminate_zeros()
    seen = breadth_first_order(rest, n, return_predecessors=False)
    zero = np.zeros(n + 2, bool)
    zero[seen] = True
    return ~zero[:n]


def parts(m, face):
    """Etykieta każdego trójkąta torsu: koszula, kość słoniowa (szelki, krawat) albo metal."""
    n = n_tri = len(m.tri)
    col, sur = m.tex["color"], m.tex["surface"]
    used = face >= 0
    f = face[used]
    c = col[used]
    count = np.maximum(np.bincount(f, minlength=n), 1)
    frac = lambda sel: np.bincount(f, sel.astype(float), minlength=n) / count  # noqa: E731
    metal = sur[used][:, 2] > 110
    ivory = (c.min(1) > 95) & (c[:, 0] - c[:, 2] < 62) & ~metal
    dark = c.max(1) < 48
    skin = (c[:, 0] - c[:, 2] > 45) & (c[:, 0] > 120)
    p = m.pos[m.tri]
    mid, area = p.mean(1), np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    torso = (mid[:, 1] > WAIST) & (np.abs(mid[:, 0]) < 0.33) & (frac(skin) < 0.4)
    # Najwyżej szelki przechodzą przez bark tuż przy szyi - wyżej jest już głowa.
    torso &= (mid[:, 1] < 1.08) | (mid[:, 1] < 1.1) & (np.abs(mid[:, 0]) > 0.155) & (mid[:, 2] < -0.04)
    pairs = neighbours(m)
    pairs = pairs[torso[pairs[:, 0].astype(int)] & torso[pairs[:, 1].astype(int)]]
    ang = pairs[:, 3]
    price = pairs[:, 2] * 0.006 * np.where(ang < -FOLD, 0.05, np.where(ang > FOLD, 1.6, 1.0))
    light = frac(ivory | metal)
    on = cut(area * light * torso, area * (frac(dark) + 0.02) * torso, pairs, price)
    out = np.zeros(n, int)
    out[torso] = SHIRT
    out[torso & on] = IVORY
    out[torso & on & (frac(metal) > 0.5)] = METAL
    # Miejsca, w których farba kłamie: prążki na biodrze, zaprasowany na biało skrawek koszuli przy szelkach z przodu,
    # boki klamer pomalowane jak szelka.
    x, y, z = mid.T
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]) / (2 * area[:, None] + 1e-12)
    shine = np.bincount(f, sur[used][:, 2], minlength=n_tri) / count
    ivory = lambda: out == IVORY  # noqa: E731
    out[ivory() & (y < 0.6) & (z < 0) & (light > .5)] = METAL
    out[ivory() & (z < -.2) & (y < 0.646) & (np.abs(x) > 0.07)] = METAL
    out[ivory() & (y < 0.6)] = OTHER
    out[ivory() & (z > 0) & (z < 0.135) & (y > 0.684) & (y < 0.77) & (n[:, 0] * np.sign(x) > .55) & (n[:, 2] > .45)] = SHIRT
    out[ivory() & (np.abs(x) > 0.12) & ((shine > 40) & (n[:, 1] > -.6) & (y < 0.69) | (y < 0.6685))] = METAL
    return out


def repaint(m, pos, face, where, bad, clean, near=12):
    """Złe piksele (i ich miękki brzeg) dostają kolor i połysk najbliższych czystych pikseli tej samej części."""
    bad = where & binary_dilation(bad & where, iterations=3)
    good = where & clean & ~binary_dilation(bad, iterations=2)
    y, x = np.nonzero(good)
    pick = np.random.default_rng(3).permutation(len(y))[:60000]
    tree = cKDTree(pos[y[pick], x[pick]])
    by, bx = np.nonzero(bad)
    _, i = tree.query(pos[by, bx], near)
    for k in ("color", "surface"):
        t = m.tex[k]
        t[by, bx] = np.median(t[y[pick], x[pick]][i], 1)
    return len(by)


def pad(m, face):
    """Marginesy wokół wysp tekstury: kolor najbliższego piksela wyspy zamiast pasiastego tła z Meshy."""
    iy, ix = distance_transform_edt(face < 0, return_distances=False, return_indices=True)
    for k in m.tex:
        m.tex[k] = m.tex[k][iy, ix]


def fix_straps(m, pos, face, lab):
    part = np.where(face >= 0, lab[face], -1)
    col, sur = m.tex["color"], m.tex["surface"]
    top, metal = col.max(-1), sur[..., 2] > 90
    light = col @ np.array([.299, .587, .114], np.float32)
    # Pasek, spodnie i kołnierzyk są ciemne, więc jasny piksel na nich to zawsze farba z szelki albo z krawata.
    ink = (part == SHIRT) & (pos[..., 1] > WAIST)
    skin = (col[..., 0] - col[..., 2] > 40) & (col[..., 0] > 90)
    a = repaint(m, pos, face, ink, (top > 66) & ~skin | (sur[..., 2] > 40), top < 62)
    b = repaint(m, pos, face, part == IVORY, (light < 196) | metal, (light > 214) & ~metal)
    c = repaint(m, pos, face, part == METAL, ~metal, metal & (light > 90))
    # Schodki na granicy części: miękkie przejście szerokości jednego piksela, tylko po stronie szelki i klamry - rozjaśniona
    # koszula po przemalowaniu na jasny kolor dostawała białą obwódkę.
    border = np.zeros(part.shape, bool)
    for ax in (0, 1):
        step = (part != np.roll(part, 1, ax)) & (part >= 0) & (np.roll(part, 1, ax) >= 0) & (np.maximum(part, np.roll(part, 1, ax)) > SHIRT)
        border |= step | np.roll(step, -1, ax)
    border = binary_dilation(border) & (part >= 0) & (part != SHIRT)
    mass = gaussian_filter((part >= 0).astype(np.float32), 0.9)
    for t in (col, sur):
        soft = np.stack([gaussian_filter(t[..., k] * (part >= 0), 0.9) for k in range(3)], -1) / np.maximum(mass, 1e-3)[..., None]
        t[border] = soft[border]
    print("farba: koszula %d px, szelki i krawat %d px, klamerki %d px" % (a, b, c))


# --- Sygnet ------------------------------------------------------------------------------------------

def free_place(face, half, taken):
    """Środek wolnego kwadratu na teksturze (z zapasem od wysp i od zajętych już miejsc)."""
    busy = np.pad(face >= 0, 1, constant_values=True)
    for x, y, s in taken:
        busy[y - s:y + s + 2, x - s:x + s + 2] = True
    d = distance_transform_cdt(~busy, "chessboard")[1:-1, 1:-1]
    y, x = np.unravel_index(d.argmax(), d.shape)
    assert d[y, x] > half + 3, (d[y, x], half)
    return int(x), int(y), half


def cell(place, x, y):
    return np.array([place[0] + (x * 2 - 1) * (place[2] - 3), place[1] + (y * 2 - 1) * (place[2] - 3)]) / SIZE


def at(across, along, out):
    return FINGER + ACROSS * across + ALONG * along + OUT * out


def swap_ring(m, pos, face):
    w = weld(m.pos)
    gone = np.isin(w[m.tri], OLD_RING).any(1)
    edge = {}
    for t in w[m.tri[gone]]:
        for k in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            if k[::-1] in edge:
                del edge[k[::-1]]
            else:
                edge[k] = True
    assert gone.sum() == 27 and len(edge) == 7, (gone.sum(), len(edge))
    follow = dict(edge.keys())
    loop = [next(iter(follow))]
    while follow[loop[-1]] != loop[0]:
        loop.append(follow[loop[-1]])
    first = np.array([np.flatnonzero(w == v)[0] for v in loop])
    # Skóra dookoła: ciemna i złota obwódka po starym pierścieniu.
    d = np.linalg.norm(pos - m.pos[first].mean(0), axis=-1)
    kept = np.isin(face, np.flatnonzero(~gone)) & (d < 0.075)
    col = m.tex["color"]
    base = np.median(col[kept & (d > 0.045)], 0)
    halo = (np.abs(col - base).max(-1) > 13) & (d < 0.036) | (m.tex["surface"][..., 2] > 12) & (d < 0.05)
    # Przy samym brzegu dziury przechodzi wszystko: resztki złota i cień pod starą nakrętką.
    ring = np.stack([m.pos[first] * (1 - k) + np.roll(m.pos[first], -1, 0) * k for k in np.linspace(0, 1, 12)]).reshape(-1, 3)
    py, px = np.nonzero(kept)
    halo[py, px] |= cKDTree(ring).query(pos[py, px])[0] < 0.004
    print("sygnet: wycięte %d trójkątów, skóra %d px" % (gone.sum(), repaint(m, pos, face, kept, halo, d > 0.03)))
    m.tri = m.tri[~gone]
    dial = free_place(face, 34, [])
    gold = free_place(face, 11, [dial])
    p = Part()
    # Załatana dziura pod tarczą.
    y, x = np.nonzero(kept & (d > 0.03) & (d < 0.05))
    flat_skin = np.abs(m.tex["normal"][y, x].astype(float) - (128, 128, 255)).max(-1) + np.abs(m.tex["color"][y, x] - base).max(-1)
    i = flat_skin.argmin()
    skin = np.array([x[i] + .5, y[i] + .5]) / SIZE
    # Wspólne normalne łatki i skóry dookoła, żeby nie było widać brzegu.
    hole = m.pos[first]
    middle_at = hole.mean(0) + OUT * 0.001
    soft = {v: np.zeros(3) for v in loop}
    for t in m.tri:
        if any(v in soft for v in w[t]):
            n = np.cross(m.pos[t[1]] - m.pos[t[0]], m.pos[t[2]] - m.pos[t[0]])
            for v in w[t]:
                if v in soft:
                    soft[v] += n
    for i in range(len(loop)):
        j = (i + 1) % len(loop)
        n = np.cross(hole[j] - hole[i], middle_at - hole[i])
        soft[loop[i]] += n
        soft[loop[j]] += n
    for v in loop:
        m.nrm[np.flatnonzero(w == v)] = soft[v] / np.linalg.norm(soft[v])
    rim = [p.add(m.pos[i], m.nrm[i], skin) for i in first]
    middle = p.add(middle_at, OUT, skin)
    for i in range(len(rim)):
        p.face(rim[i], rim[(i + 1) % len(rim)], middle)
    # Obrączka: elipsa wokół palca, przekrój lekko wypukły.
    n, flat = 28, cell(gold, .5, .5)
    rows = []
    for i in range(n):
        a = 2 * np.pi * i / n
        r = np.array([np.sin(a) * 0.0292, np.cos(a) * 0.0355])
        d2 = np.array([np.sin(a) / 0.0292, np.cos(a) / 0.0355])
        d2 /= np.linalg.norm(d2)
        half = 0.0062 + 0.0035 * max(np.cos(a), 0) ** 2     # szersza pod tarczą
        out = lambda k: r + d2 * k  # noqa: E731,B023
        side = ACROSS * d2[0] + OUT * d2[1]
        rows.append([p.add(at(out(-.004)[0], -half, out(-.004)[1]), -ALONG + side * .2, flat), p.add(at(out(0)[0], -half, out(0)[1]), side - ALONG, flat),
                     p.add(at(out(.0018)[0], 0, out(.0018)[1]), side, flat),
                     p.add(at(out(0)[0], half, out(0)[1]), side + ALONG, flat), p.add(at(out(-.004)[0], half, out(-.004)[1]), ALONG + side * .2, flat)])
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for k in range(4):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
    # Tarcza: zaokrąglony prostokąt, wyżej szerszy, z ściętą krawędzią i grawerem.
    n = 32
    wide, tall, low = 0.0165, 0.0185, 0.0315
    rows = []
    for i in range(n):
        a = 2 * np.pi * (i + .5) / n
        c, s = np.cos(a), np.sin(a)
        r = (abs(c) ** 5 + abs(s) ** 5) ** (-1 / 5)
        x, y = c * r, s * r
        side = ACROSS * c + ALONG * s
        put = lambda k, h: at(x * wide * k, y * tall * k, low + h)  # noqa: E731,B023
        uv = cell(dial, .5 - x * .5, .5 + y * .5)
        rows.append([p.add(put(.74, -.003), side - OUT * .3, flat), p.add(put(1, .0062), side, flat), p.add(put(1, .0082), side + OUT * .3, flat),
                     p.add(put(.9, .0100), side * .4 + OUT, flat), p.add(put(.9, .0100), OUT, uv)])
    top = p.add(at(0, 0, low + .0100), OUT, cell(dial, .5, .5))
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for k in range(3):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
        p.face(a[4], b[4], top)
    k, start = len(p.pos), len(m.pos)
    bone = m.names.index("mixamorig:LeftHandMiddle1")
    bones, share = np.zeros(len(m.names)), None
    for i in first:
        np.add.at(bones, m.joints[i], m.weights[i])
    best = np.argsort(-bones)[:4]
    share = bones[best] / bones[best].sum()
    print("sygnet: kości", [(m.names[b][10:], round(float(s), 2)) for b, s in zip(best, share)], "trójkątów", len(p.tri))
    assert bone in best
    m.pos, m.nrm = np.concatenate([m.pos, p.pos]), np.concatenate([m.nrm, p.nrm])
    m.uv, m.tri = np.concatenate([m.uv, p.uv]), np.concatenate([m.tri, np.array(p.tri) + start])
    joints, weights = np.tile(best.astype(m.joints.dtype), (k, 1)), np.tile(share.astype(m.weights.dtype), (k, 1))
    # Brzeg łatki rusza się razem ze skórą, do której przylega - inaczej przy zgiętym palcu robi się szpara.
    joints[rim], weights[rim] = m.joints[first], m.weights[first]
    m.joints, m.weights = np.concatenate([m.joints, joints]), np.concatenate([m.weights, weights])
    return dial, gold


def paint_ring(m, dial, gold):
    big = 408
    img = Image.new("RGB", (big, big), (232, 186, 84))
    d = ImageDraw.Draw(img)
    dark, lit = (92, 58, 20), (255, 226, 140)
    d.rounded_rectangle([34, 34, big - 34, big - 34], 74, outline=dark, width=22)
    line = [(112, 300), (112, 112), (204, 226), (296, 112), (296, 300)]     # wygrawerowane M
    for shift, ink in ((7, lit), (0, dark)):
        pts = [(x + shift, y + shift) for x, y in line]
        d.line(pts, fill=ink, width=40, joint="curve")
        for x, y in (pts[0], pts[-1]):
            d.ellipse([x - 20, y - 20, x + 20, y + 20], fill=ink)
    for (x, y, s), im in ((dial, img), (gold, Image.new("RGB", (8, 8), (232, 186, 84)))):
        area = (slice(y - s, y + s), slice(x - s, x + s))
        m.tex["color"][area] = np.asarray(im.resize((2 * s, 2 * s), Image.LANCZOS))
        m.tex["normal"][area] = (128, 128, 255)
        m.tex["surface"][area] = (255, 84, 150)


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    pos, face = bake(m.uv, m.tri, m.pos, SIZE)
    fix_straps(m, pos, face, parts(m, face))
    places = swap_ring(m, pos, face)
    pad(m, face)
    paint_ring(m, *places)
    assert len(m.pos) < 65536
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    m.save(dst)
    print("trójkąty %d, wierzchołki %d -> %s" % (len(m.tri), len(m.pos), dst))


if __name__ == "__main__":
    main()
