"""Poprawki modelu janusza biznesu po Meshy - bez ruszania szkieletu, animacji i numeracji reszty wierzchołków.

    git show 432b72f:assets/characters/wazniak/wazniak.glb > /tmp/meshy.glb
    python tools/characters/janusz_fix.py /tmp/meshy.glb assets/characters/wazniak/wazniak.glb

1. Gniazdo na głowie: łysina miała prostą krawędź i dwa ostre rogi. Brzeg (krawędź siatki razem z teksturą) przesuwa się
   po głowie na równy owal, a włosy dookoła dociągają się same, dlatego brzeg zostaje ostry.
2. Kosmyk sterczący nad prawą skronią przyklepany, rysa na skroni zamalowana.
3. Pognieciona złota opaska na lewym nadgarstku wycięta. W jej miejscu biały mankiet (jak na prawej ręce) i na nim
   zegarek: bransoleta i duża tarcza. To ta sama siatka i ten sam materiał, więc żadnego dodatkowego rysowania.
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, gaussian_filter1d

sys.dont_write_bytecode = True
from worker_parts import accessor, bake, read_glb  # noqa: E402

SIZE = 2048
# Głowa: środek, kierunek środka łysiny i mapa "stopnie od środka łysiny" (x w bok, y ku czołu).
HEAD = np.array([0, 1.42, -0.03])
AXIS = np.array([0, np.sin(np.radians(58)), -np.cos(np.radians(58))])
SIDE = np.array([1.0, 0, 0])
FRONT = np.cross(SIDE, AXIS) * np.sign(np.cross(SIDE, AXIS)[2])
SPOT = np.array([0.0, -2.5])   # środek owalu [stopnie]
OVAL = (28.0, 25.5)            # półosie owalu [stopnie]
REACH = 60.0                   # dalej włosy zostają na swoim miejscu
# Nadgarstek: środek i oś opaski (w dół, ku dłoni).
WRIST = np.array([0.505, 0.588, -0.018])
DOWN = np.array([0.22, -0.93, 0.29]) / np.linalg.norm([0.22, -0.93, 0.29])
W1 = np.cross(DOWN, [0, 0, 1.0]) / np.linalg.norm(np.cross(DOWN, [0, 0, 1.0]))
W2 = np.cross(DOWN, W1)
# Wolne miejsca na teksturze: (środek x, środek y, pół boku) [px].
DIAL, LINK, WHITE, GOLD = (1992, 214, 52), (1992, 1444, 40), (684, 40, 34), (2004, 618, 36)


class Model:
    def __init__(self, path):
        self.gltf, blob = read_glb(path)
        g = self.gltf
        self.views = [blob[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in g["bufferViews"]]
        self.prim = g["meshes"][0]["primitives"][0]
        get = lambda i: accessor(g, blob, i).copy()  # noqa: E731
        a = self.prim["attributes"]
        self.pos, self.nrm = get(a["POSITION"]).astype(float), get(a["NORMAL"]).astype(float)
        self.uv, self.tri = get(a["TEXCOORD_0"]).astype(float), get(self.prim["indices"]).reshape(-1, 3).astype(int)
        self.joints, self.weights = get(a["JOINTS_0"]), get(a["WEIGHTS_0"])
        m = g["materials"][0]
        slot = lambda t: g["textures"][t["index"]]["source"]  # noqa: E731
        self.slots = {"color": slot(m["pbrMetallicRoughness"]["baseColorTexture"]), "normal": slot(m["normalTexture"]),
                      "surface": slot(m["pbrMetallicRoughness"]["metallicRoughnessTexture"])}
        self.tex = {k: np.asarray(Image.open(io.BytesIO(self.views[g["images"][i]["bufferView"]])).convert("RGB")).astype(np.float32)
                    for k, i in self.slots.items()}
        self.names = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]

    def color_at(self, uv):
        px = np.clip((uv * SIZE).astype(int), 0, SIZE - 1)
        return self.tex["color"][px[..., 1], px[..., 0]]

    def save(self, path):
        g, a = self.gltf, self.prim["attributes"]

        def put(index, arr):
            acc = g["accessors"][index]
            dtype = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[acc["componentType"]]
            self.views[acc["bufferView"]] = arr.astype(dtype).tobytes()
            acc.pop("byteOffset", None)
            acc["count"] = arr.shape[0] if arr.ndim > 1 else arr.size
            if "min" in acc:
                acc["min"], acc["max"] = arr.min(0).tolist(), arr.max(0).tolist()

        put(a["POSITION"], self.pos)
        put(a["NORMAL"], self.nrm)
        put(a["TEXCOORD_0"], self.uv)
        put(a["JOINTS_0"], self.joints)
        put(a["WEIGHTS_0"], self.weights)
        put(self.prim["indices"], self.tri.reshape(-1))
        for k, i in self.slots.items():
            out = io.BytesIO()
            Image.fromarray(np.clip(self.tex[k] + 0.5, 0, 255).astype(np.uint8)).save(out, "PNG", compress_level=6)
            self.views[g["images"][i]["bufferView"]] = out.getvalue()
        data = bytearray()
        for v, raw in zip(g["bufferViews"], self.views):
            while len(data) % 4:
                data.append(0)
            v["byteOffset"], v["byteLength"] = len(data), len(raw)
            data.extend(raw)
        while len(data) % 4:
            data.append(0)
        g["buffers"] = [{"byteLength": len(data)}]
        js = json.dumps(g, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(data)))
            f.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(data), 0x004E4942) + bytes(data))


def weld(pos):
    return np.unique(np.round(pos, 5), axis=0, return_inverse=True)[1].ravel()


def smooth_normals(pos, tri):
    """Normalne ważone polem, wspólne dla wierzchołków w tym samym miejscu (szwy tekstury)."""
    w = weld(pos)
    out = np.zeros((w.max() + 1, 3))
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    for k in range(3):
        np.add.at(out, w[tri[:, k]], face)
    out = out[w]
    return out / (np.linalg.norm(out, axis=1, keepdims=True) + 1e-12)


def turn(vec, a, b):
    """Obraca vec tym obrotem, który przenosi a na b (wiersz po wierszu)."""
    v, c = np.cross(a, b), (a * b).sum(1, keepdims=True)
    cr = np.cross(v, vec)
    return vec + cr + np.cross(v, cr) / np.maximum(1 + c, 0.05)


# --- Głowa -------------------------------------------------------------------------------------------

def to_map(p):
    d = p - HEAD
    r = np.linalg.norm(d, axis=-1)
    d = d / np.maximum(r, 1e-9)[..., None]
    ang = np.degrees(np.arccos(np.clip(d @ AXIS, -1, 1)))
    t = np.stack([d @ SIDE, d @ FRONT], -1)
    return t / (np.linalg.norm(t, axis=-1, keepdims=True) + 1e-12) * ang[..., None], r


def from_map(q, r):
    a = np.linalg.norm(q, axis=1)
    t = q / (a[:, None] + 1e-12)
    a = np.radians(a)[:, None]
    return HEAD + r[:, None] * (np.cos(a) * AXIS + np.sin(a) * (t[:, :1] * SIDE + t[:, 1:] * FRONT))


def oval(th):
    return 1 / np.sqrt((np.cos(th) / OVAL[0]) ** 2 + (np.sin(th) / OVAL[1]) ** 2)


def quad(q):
    """Gładka czaszka: promień jako wielomian mapy (z dala od łysiny już stały)."""
    a = q * np.minimum(1, 42 / np.maximum(np.linalg.norm(q, axis=-1), 1e-9))[..., None]
    x, y = a[..., 0], a[..., 1]
    return np.stack([np.ones_like(x), x, y, x * x, y * y, x * y], -1)


def spot_border(m, q, head):
    """Promień brzegu łysiny co stopień kąta: tam zaczynają się włosy na teksturze."""
    grid = np.array([[i / 8, j / 8, 1 - (i + j) / 8] for i in range(9) for j in range(9 - i)])
    pts, skin = [], []
    for t in m.tri:
        if head[t].all() and np.linalg.norm(q[t], axis=1).max() < 62 and np.ptp(q[t], 0).max() < 30:
            pts.append(grid @ q[t])
            skin.append(m.color_at(grid @ m.uv[t])[:, 0] > 140)
    pts, skin = np.concatenate(pts) - SPOT, np.concatenate(skin)
    rho, th = np.linalg.norm(pts, axis=1), np.degrees(np.arctan2(pts[:, 1], pts[:, 0])) % 360
    out = np.zeros(360)
    for k in range(360):
        near = np.abs((th - k + 180) % 360 - 180) < 1.6
        rr, s = rho[near], skin[near]
        for h in np.sort(rr[~s]):
            w = (rr >= h) & (rr < h + 3)
            if w.sum() >= 4 and (~s[w]).mean() > 0.7:
                out[k] = h
                break
    return gaussian_filter1d(out, 1.5, mode="wrap")


def fix_head(m):
    old = m.pos.copy()
    head = old[:, 1] > 1.2
    q, r = to_map(old)
    border = spot_border(m, q, head)
    v = q - SPOT
    rho, th = np.linalg.norm(v, axis=1), np.arctan2(v[:, 1], v[:, 0])
    was, want = np.interp(np.degrees(th) % 360, np.arange(361), np.r_[border, border[0]]), oval(th)
    sel = head & (rho < REACH)
    new = np.where(rho <= was, rho * want / np.maximum(was, 1), want + (rho - was) * (REACH - want) / (REACH - was))
    q2 = SPOT + v / np.maximum(rho, 1e-9)[:, None] * new[:, None]
    inside = sel & (rho < was - 2.5)
    skull = np.linalg.lstsq(quad(q[inside]), r[inside], rcond=None)[0]
    m.pos[sel] = from_map(q2[sel], (r + quad(q2) @ skull - quad(q) @ skull)[sel])
    # Kosmyk nad prawą skronią: czubek wygładzony do otoczenia.
    q3, r3 = to_map(m.pos)
    w = weld(m.pos)
    tip = np.zeros(w.max() + 1, bool)
    tip[w[head & (np.linalg.norm(q3 - [-41.5, 33], axis=1) < 7.5) & (r3 > 0.286)]] = True
    at = np.zeros((w.max() + 1, 3))
    at[w] = m.pos
    edges = np.unique(np.sort(np.concatenate([w[m.tri[:, [0, 1]]], w[m.tri[:, [1, 2]]], w[m.tri[:, [2, 0]]]]), 1), axis=0)
    edges = edges[(edges[:, 0] != edges[:, 1]) & (tip[edges[:, 0]] | tip[edges[:, 1]])]
    for _ in range(40):
        total, count = np.zeros_like(at), np.zeros(len(at))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(total, edges[:, a], at[edges[:, b]])
            np.add.at(count, edges[:, a], 1)
        at[tip] = total[tip] / count[tip, None]
    m.pos = at[w]
    moved = np.linalg.norm(m.pos - old, axis=1) > 1e-6
    n0, n1 = smooth_normals(old, m.tri), smooth_normals(m.pos, m.tri)
    n = turn(m.nrm, n0, n1)
    m.nrm = np.where(moved[:, None], n / np.linalg.norm(n, axis=1, keepdims=True), m.nrm)
    print("głowa: przesunięte wierzchołki %d, kosmyk %d" % (moved.sum(), tip.sum()))
    paint_head(m, head, skull)


def paint_head(m, head, skull):
    """Dopina teksturę do nowego brzegu (resztki rogów, plamki) i zamalowuje rysę na skroni."""
    top = m.tri[head[m.tri].all(1)]
    pos, face = bake(m.uv, top, m.pos, SIZE)
    q, r = to_map(pos.astype(float))
    col = m.tex["color"]
    v = q - SPOT
    rho, th = np.linalg.norm(v, axis=-1), np.arctan2(v[..., 1], v[..., 0])
    rng = np.random.default_rng(7)
    teeth = gaussian_filter1d(rng.normal(size=720), 1.2, mode="wrap")
    teeth = teeth / np.abs(teeth).max() * 0.7
    out = rho - oval(th) + teeth[(np.degrees(th) * 2).astype(int) % 720]
    on = (face >= 0) & (rho < 47)
    # Grzywka (wyżej niż czaszka) to zawsze włosy, reszta wg owalu.
    hair = np.clip(np.maximum(out / 0.7 + 0.5, (r - quad(q) @ skull - 0.004) / 0.003), 0, 1)
    is_skin = col[..., 0] > 140
    dark, light = np.median(col[on & ~is_skin & (out > 4)], 0), np.median(col[on & is_skin & (out < -4)], 0)
    wrong = on & (np.abs(out) < 3.5) | on & (is_skin == (hair > 0.5)) & (rho < 45)
    wrong |= on & (hair > 0.9) & (col[..., 0] - col[..., 1] > 20)   # czerwonawe smużki po starym brzegu
    keep = rho > oval(th) + 14   # skroń zostaje
    wrong &= ~keep
    grain = gaussian_filter(rng.normal(size=col.shape[:2]).astype(np.float32), 1.5)[..., None] * 12
    want = (dark + grain) * hair[..., None] + light * (1 - hair[..., None])
    soft = np.clip(gaussian_filter(wrong.astype(np.float32), 1.0) * 1.6, 0, 1)[..., None] * on[..., None]
    col[:] = col * (1 - soft) + want * soft
    # Rysa: ciemniejsza kreska na skórze skroni - kolor z czystej skóry obok.
    zone = (face >= 0) & (pos[..., 0] < -0.09) & (pos[..., 1] > 1.585) & (pos[..., 1] < 1.65) & (pos[..., 2] > 0.02) & (pos[..., 2] < 0.115)
    skin = zone & (col[..., 0] > 190)
    blur = lambda a, s: gaussian_filter(a.astype(np.float32), s)  # noqa: E731
    base = np.stack([blur(col[..., k] * skin, 14) for k in range(3)], -1) / np.maximum(blur(skin, 14), 1e-3)[..., None]
    far = blur((zone & (col[..., 0] < 110)).astype(np.float32), 5) < 0.02   # nie przy samych włosach
    scratch = zone & far & ((base - col).max(-1) > 4)
    fix = np.clip(blur(scratch, 1.5) * 2.5, 0, 1)[..., None] * (zone & far)[..., None]
    col[:] = col * (1 - fix) + base * fix
    print("tekstura: brzeg %d px, rysa %d px" % (wrong.sum(), scratch.sum()))


# --- Mankiet i zegarek --------------------------------------------------------------------------------

def ring_at(q):
    d = q - WRIST
    x, y = d @ W1, d @ W2
    return np.arctan2(y, x), np.hypot(x, y), d @ DOWN


def around(ang, val, order=3):
    """Gładka funkcja kąta (kilka harmonicznych) przez podane punkty."""
    f = lambda a: np.stack([np.ones_like(a)] + [g(k * a) for k in range(1, order + 1) for g in (np.cos, np.sin)], -1)  # noqa: E731
    k = np.linalg.lstsq(f(ang), val, rcond=None)[0]
    return lambda a: f(np.asarray(a, float)) @ k


def cut_band(m):
    """Wycina złotą opaskę; zwraca pętle brzegu: rękaw i dłoń."""
    mid = m.pos[m.tri].mean(1)
    c = m.color_at(m.uv[m.tri].mean(1))
    near = (np.abs(mid[:, 0] - 0.53) < 0.13) & (np.abs(mid[:, 1] - 0.63) < 0.09)
    cut = near & (c[:, 0] > 120) & (c[:, 0] - c[:, 2] > 50) & (c[:, 0] - c[:, 1] < 45)
    w = weld(m.pos)
    sides = {}
    for i, t in enumerate(m.tri):
        for a, b in ((0, 1), (1, 2), (2, 0)):
            sides.setdefault(tuple(sorted((w[t[a]], w[t[b]]))), []).append(i)
    grown = True
    while grown:   # trójkąty wklinowane między złote
        grown = False
        for i in np.flatnonzero(near & ~cut):
            t = m.tri[i]
            if sum(any(cut[j] for j in sides[tuple(sorted((w[t[a]], w[t[b]])))] if j != i) for a, b in ((0, 1), (1, 2), (2, 0))) >= 2:
                cut[i] = grown = True
    links = {}
    for (a, b), l in sides.items():
        if a != b and 0 < sum(cut[i] for i in l) < len(l):
            links.setdefault(a, []).append(b)
            links.setdefault(b, []).append(a)
    at = np.zeros((w.max() + 1, 3))
    at[w] = m.pos
    loops, left = [], set(links)
    while left:
        todo, loop = [left.pop()], set()
        while todo:
            x = todo.pop()
            loop.add(x)
            todo += [y for y in links[x] if y not in loop]
        left -= loop
        loops.append(at[sorted(loop)])
    loops = sorted(sorted(loops, key=len)[-2:], key=lambda l: ring_at(l)[2].mean())
    print("opaska: wycięte trójkąty %d, brzeg rękawa %d, dłoni %d" % (cut.sum(), len(loops[0]), len(loops[1])))
    m.tri = m.tri[~cut]
    return loops


class Part:
    """Dorabiane części: wierzchołki z normalnymi i miejscem na teksturze, na końcu doklejane do siatki."""

    def __init__(self):
        self.pos, self.nrm, self.uv, self.tri = [], [], [], []

    def add(self, pos, nrm, uv):
        self.pos.append(pos)
        self.nrm.append(nrm / (np.linalg.norm(nrm) + 1e-12))
        self.uv.append(uv)
        return len(self.pos) - 1

    def face(self, *ids):
        """Wielokąt odwrócony tak, żeby patrzył tam, gdzie normalne wierzchołków."""
        n = np.cross(self.pos[ids[1]] - self.pos[ids[0]], self.pos[ids[2]] - self.pos[ids[0]])
        ids = ids if n @ sum(self.nrm[i] for i in ids) >= 0 else ids[::-1]
        self.tri += [(ids[0], ids[i], ids[i + 1]) for i in range(1, len(ids) - 1)]


def cell(place, x, y):
    """Punkt (0..1) wycinka tekstury -> UV."""
    return np.array([place[0] + (x * 2 - 1) * (place[2] - 3), place[1] + (y * 2 - 1) * (place[2] - 3)]) / SIZE


def radial(a):
    return np.cos(a) * W1 + np.sin(a) * W2


def build_wrist(m, loops):
    sleeve, hand = [ring_at(l) for l in loops]
    r_out, h_top = around(sleeve[0], sleeve[1]), around(sleeve[0], sleeve[2])
    r_in, h_hand = around(hand[0], hand[1]), around(hand[0], hand[2])
    low = lambda a: np.maximum(h_hand(a) * 0.55 + 0.45 * hand[2].mean(), hand[2].mean() * 0.6) + 0.004  # noqa: E731
    size = lambda a: np.maximum(r_out(a) - 0.0045, r_in(a) + 0.004)  # noqa: E731
    p = Part()
    n = 28
    rows = []
    for i in range(n):
        a = 2 * np.pi * i / n
        d, w = radial(a), cell(WHITE, 0.5, 0.5)
        at = lambda r, h: WRIST + d * r + DOWN * h  # noqa: E731,B023
        r, h = size(a), low(a)
        rows.append([p.add(at(r, h_top(a) - 0.012), d, w), p.add(at(r, h - 0.004), d, w),
                     p.add(at(r - 0.0035, h), d * 0.6 + DOWN * 0.8, w), p.add(at(min(r_in(a), r) - 0.012, h - 0.002), DOWN, w)])
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for k in range(3):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
    # Bransoleta: 30 ogniw, każde z tym samym wycinkiem tekstury (złoto, stalowy środek, ciemna szczelina).
    angles = np.linspace(-np.pi, np.pi, 721)
    face_at = angles[np.argmax([radial(a) @ [1, 0.1, -0.05] for a in angles])]
    mid = lambda a: (h_top(a) + low(a)) * 0.5 + 0.003  # noqa: E731
    n, half, thick = 30, 0.0115, 0.0055
    for i in range(n):
        ends = []
        for s, a in enumerate((2 * np.pi * i / n, 2 * np.pi * (i + 1) / n)):
            d, r, h = radial(a), size(a), mid(a)
            at = lambda dr, dh: WRIST + d * (r + dr) + DOWN * (h + dh)  # noqa: E731,B023
            ends.append([p.add(at(-0.001, -half), -DOWN, cell(LINK, s, 0)), p.add(at(thick - 0.001, -half), d * .5 - DOWN * .8, cell(LINK, s, 0)),
                         p.add(at(thick, 0), d, cell(LINK, s, .5)),
                         p.add(at(thick - 0.001, half), d * .5 + DOWN * .8, cell(LINK, s, 1)), p.add(at(-0.001, half), DOWN, cell(LINK, s, 1))])
        for k in range(4):
            p.face(ends[0][k], ends[1][k], ends[1][k + 1], ends[0][k + 1])
    # Koperta: pierścień i tarcza zwrócona na zewnątrz, godzina 12 od strony łokcia.
    out = radial(face_at)
    up = -DOWN
    right = np.cross(up, out)
    base = WRIST + out * (size(face_at) + 0.001) + DOWN * mid(face_at)
    n = 26
    big, tall = 0.031, 0.0135
    rim = []
    for i in range(n):
        a = 2 * np.pi * i / n
        d = np.sin(a) * right + np.cos(a) * up
        g = cell(GOLD, 0.5, 0.5)
        uv = [cell(DIAL, 0.5 + k * np.sin(a), 0.5 - k * np.cos(a)) for k in (0.5, 0.45)]
        rim.append([p.add(base + d * big, d, g), p.add(base + d * big + out * (tall - 0.003), d, g),
                    p.add(base + d * (big - 0.004) + out * tall, d * .4 + out, g),
                    p.add(base + d * (big - 0.004) + out * tall, d * .4 + out, uv[0]),
                    p.add(base + d * (big - 0.0065) + out * (tall - 0.002), out, uv[1])])
    middle = p.add(base + out * (tall - 0.002), out, cell(DIAL, .5, .5))
    for i in range(n):
        a, b = rim[i], rim[(i + 1) % n]
        for k in (0, 1, 3):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
        p.face(a[4], b[4], middle)
    crown = base - right * (big + 0.003) + out * tall * 0.45   # koronka (sześcianik) po stronie palców
    for ax, bx in ((right, up), (up, out), (out, right)):
        cx = np.cross(ax, bx)
        for s in (-1, 1):
            ids = [p.add(crown + cx * s * 0.0045 + ax * x * 0.0045 + bx * y * 0.0045, cx * s, cell(GOLD, .5, .5)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            p.face(*ids)
    first = len(m.pos)
    hand_bone, arm_bone = m.names.index("mixamorig:LeftHand"), m.names.index("mixamorig:LeftForeArm")
    k = len(p.pos)
    m.pos, m.nrm = np.concatenate([m.pos, p.pos]), np.concatenate([m.nrm, p.nrm])
    m.uv, m.tri = np.concatenate([m.uv, p.uv]), np.concatenate([m.tri, np.array(p.tri) + first])
    # Sztywno i w całości: jak prawy mankiet (prawie sama dłoń, trochę przedramię).
    m.joints = np.concatenate([m.joints, np.tile(np.array([hand_bone, arm_bone, 0, 0], m.joints.dtype), (k, 1))])
    m.weights = np.concatenate([m.weights, np.tile(np.array([.87, .13, 0, 0], m.weights.dtype), (k, 1))])
    print("nadgarstek: %d wierzchołków, %d trójkątów" % (k, len(p.tri)))


def paint_wrist(m):
    def put(place, img, rough, metal):
        x, y, s = place
        area = (slice(y - s, y + s), slice(x - s, x + s))
        m.tex["color"][area] = np.asarray(img.convert("RGB").resize((2 * s, 2 * s), Image.LANCZOS))
        m.tex["normal"][area] = (128, 128, 255)
        m.tex["surface"][area] = (255, rough, metal)

    big = 416
    dial = Image.new("RGB", (big, big), (214, 178, 96))
    d = ImageDraw.Draw(dial)
    c = big / 2
    d.ellipse([18, 18, big - 18, big - 18], fill=(243, 236, 214), outline=(120, 92, 40), width=6)
    for i in range(12):
        a, long = np.radians(i * 30), 52 if i % 3 == 0 else 30
        x, y = np.sin(a), -np.cos(a)
        d.line([c + x * (c - 36), c + y * (c - 36), c + x * (c - 36 - long), c + y * (c - 36 - long)], fill=(38, 32, 26), width=20 if i % 3 == 0 else 11)
    for deg, length, width in ((305, 88, 22), (60, 132, 15)):   # dziesięć po dziesiątej, jak w reklamie
        a = np.radians(deg)
        d.line([c - np.sin(a) * 18, c + np.cos(a) * 18, c + np.sin(a) * length, c - np.cos(a) * length], fill=(26, 24, 22), width=width)
    a = np.radians(205)
    d.line([c, c, c + np.sin(a) * 140, c - np.cos(a) * 140], fill=(176, 34, 30), width=7)
    d.ellipse([c - 16, c - 16, c + 16, c + 16], fill=(26, 24, 22))
    put(DIAL, dial, 70, 0)
    link = Image.new("RGB", (160, 160), (214, 170, 74))
    d = ImageDraw.Draw(link)
    d.rectangle([0, 48, 160, 112], fill=(188, 190, 194))
    for y in (46, 112):
        d.rectangle([0, y, 160, y + 5], fill=(96, 74, 36))
    d.rectangle([0, 0, 13, 160], fill=(84, 64, 32))
    put(LINK, link, 80, 200)
    put(GOLD, Image.new("RGB", (16, 16), (216, 172, 78)), 78, 215)
    put(WHITE, Image.new("RGB", (16, 16), (246, 242, 236)), 200, 0)


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    fix_head(m)
    build_wrist(m, cut_band(m))
    paint_wrist(m)
    assert len(m.pos) < 65536
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    m.save(dst)
    print("trójkąty %d, wierzchołki %d -> %s" % (len(m.tri), len(m.pos), dst))


if __name__ == "__main__":
    main()
