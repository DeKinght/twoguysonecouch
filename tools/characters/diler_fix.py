"""Poprawki modelu dilera po Meshy (szkielet i animacje bez zmian, siatka tylko dostaje sygnet).

    python tools/characters/diler_fix.py <oryginał z Meshy.glb> assets/characters/diler/diler.glb

1. Tekstury 4096 -> 2048, jak u reszty przechodniów.
2. Oczy: pod kapturem były dwie brązowe plamy. Teraz są tam zmęczone, przekrwione oczy z ciężkimi powiekami, workami i brwiami -
   widać je dopiero od dołu, gdy leży albo gdy ktoś kuca.
3. Łańcuch: farba nie trafiała w ogniwa (czarne dziury, złote smugi na bluzie). Każdy trójkąt jest teraz łańcuchem albo bluzą, z granicą
   po załamaniach siatki, a złoto ciemnieje w zagłębieniach.
4. Dłonie: ostre tatuaże zamiast rozmytych, czyste brzegi rękawów i szpary między palcami, a w miejscu zielonkawej plamy prawdziwy sygnet.
5. Bluza, spodnie i nerka matowe i trochę jaśniejsze, żeby było widać, co jest czym (i żeby dało się je przefarbować: ped_zones.py).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.ndimage import binary_dilation, binary_opening, gaussian_filter, median_filter
from scipy.spatial import cKDTree

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model, Part  # noqa: E402
from mafiozo_fix import cell, cut, free_place, neighbours, pad  # noqa: E402
from worker_parts import bake  # noqa: E402

SKIN = np.array([249, 192, 170], np.float32)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(col, where, color, k):
    k = np.clip(k, 0, 1)[..., None]
    col[where] += (np.asarray(color, np.float32) - col[where]) * k


def edges(m, full, pos, face):
    """Rogi cienkich wysp zahaczają o piksele, których środek leży już poza nimi. Dostają swój kolor z pełnej tekstury, zamiast
    dziedziczyć go po sąsiedniej wyspie."""
    more = np.zeros(face.shape, int)
    verts = np.column_stack([m.pos, m.share])
    for a, b in ((0, 1), (1, 2), (2, 0)):
        for k in np.linspace(0, 1, 40):
            i, j = m.tri[:, a], m.tri[:, b]
            uv = m.uv[i] * (1 - k) + m.uv[j] * k
            x, y = np.clip((uv * SIZE).astype(int), 0, SIZE - 1).T
            new = np.flatnonzero(face[y, x] < 0)
            x, y, uv = x[new], y[new], uv[new]
            face[y, x] = new
            pos[y, x] = verts[i[new]] * (1 - k) + verts[j[new]] * k
            for name, t in full.items():
                u, v = np.clip((uv * t.shape[0]).astype(int), 0, t.shape[0] - 1).T
                m.tex[name][y, x] = t[v, u]
            more[y, x] = 1
    print("brzegi wysp: %d px" % more.sum())


def overlaps(m, pos, face):
    """Meshy położyło część trójkątów na cudzym miejscu tekstury (czarne kliny na palcach, złoty wiórek na bluzie) i sporo ścinków
    mniejszych od piksela. Jednobarwny trójkąt, który łapie obcy kolor, dostaje punkt z czystego sąsiedztwa."""
    n, t = len(m.pos), m.tri
    ij = np.concatenate([t[:, :2], t[:, 1:]])
    _, isle = connected_components(coo_matrix((np.ones(len(ij)), (ij[:, 0], ij[:, 1])), (n, n)), directed=False)
    own = isle[t[:, 0]]
    size = np.bincount(own[face[face >= 0]], minlength=isle.max() + 1)
    col = m.tex["color"]
    g = 9
    w = np.array([(i + .34, j + .33, g - i - j - .67) for i in range(g) for j in range(g - i)]) / g
    uv = np.einsum("kc,tcd->tkd", w, m.uv[t])
    x, y = np.clip((uv * SIZE).astype(int), 0, SIZE - 1).transpose(2, 0, 1)
    there = face[y, x]
    alien = (there < 0) | (own[np.maximum(there, 0)] != own[:, None])
    c = col[y, x]
    # Kolor, jaki powinien tam być: czyste, duże wyspy obok w przestrzeni.
    flat = np.abs(m.tex["normal"] - (128, 128, 255)).max(-1) < 14
    gy, gx = np.nonzero((face >= 0) & (size[own[np.maximum(face, 0)]] > 400) & flat)
    pick = np.random.default_rng(5).permutation(len(gy))[:300000]
    gy, gx = gy[pick], gx[pick]
    gn = m.nrm[t[face[gy, gx]]].mean(1)
    tree = cKDTree(np.column_stack([pos[gy, gx, :3], gn * .02]))
    here = np.column_stack([m.pos[t].mean(1), m.nrm[t].mean(1) * .02])
    near = tree.query(here, 25)[1]
    want = np.median(col[gy, gx][near], 1)
    wrong = alien & (np.abs(c - want[:, None]).max(-1) > 34)
    mine = np.where(alien[..., None], want[:, None], c)
    plain = np.abs(mine - want[:, None]).max(-1).max(1) < 60
    bad = np.flatnonzero((wrong.sum(1) > 0) & plain)
    pts = near[bad, np.abs(col[gy, gx][near[bad]] - want[bad][:, None]).sum(-1).argmin(1)]
    fresh = t[bad].reshape(-1)
    spot = (np.column_stack([gx[pts], gy[pts]]) + .5) / SIZE
    m.uv = np.concatenate([m.uv, np.repeat(spot, 3, 0)])
    for k in ("pos", "nrm", "joints", "weights"):
        setattr(m, k, np.concatenate([getattr(m, k), getattr(m, k)[fresh]]))
    m.tri = t.copy()
    m.tri[bad] = n + np.arange(len(fresh)).reshape(-1, 3)
    print("nachodzące trójkąty: %d" % len(bad))


# --- Oczy --------------------------------------------------------------------------------------------

def paint_eyes(m, pos, used):
    col, sur, nor = m.tex["color"], m.tex["surface"], m.tex["normal"]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    face = used & (y > 1.29) & (y < 1.43) & (z > 0.11) & (np.abs(x) < 0.18)
    blot = face & (col[..., 0] - col[..., 2] > 14) & (col[..., 0] > 55)
    ax, ay = np.abs(x[blot]), y[blot]
    side = np.sign(x[blot])
    # Tam, gdzie były plamy, czysta skóra; dalej stara. Wszystko coraz ciemniejsze w głąb kaptura.
    clean = np.maximum(step(1.30, 1.0, np.hypot((ax - 0.103) / 0.066, (ay - 1.362) / 0.056)), step(1.378, 1.388, ay)) * (z[blot] < 0.235)
    out = col[blot] + (SKIN - col[blot]) * clean[:, None]
    out *= 1 - step(1.318, 1.372, ay)[:, None] * np.array([0.36, 0.44, 0.44])
    u = (ax - 0.103) / 0.049
    v = (ay - 1.3745) / 0.0245
    arc = np.sqrt(np.clip(1 - u * u, 0, 1))
    every = np.ones(len(u), bool)
    # Worki: fioletowobrązowy cień pod okiem z dwiema fałdami.
    low = -0.90 * arc
    bag = step(1.42, 0.85, np.hypot(u, (v + 0.55) / 1.25))
    mix(out, every, (112, 64, 74), bag * 0.62)
    for depth, wide, k in ((0.62, 0.92, 0.5), (1.12, 0.74, 0.34)):
        line = -0.90 * np.sqrt(np.clip(1 - (u / 1.02) ** 2, 0, 1)) - depth * np.sqrt(np.clip(1 - (u / wide) ** 2, 0, 1)) * 0.62
        mix(out, every, (104, 55, 62), step(0.13, 0.03, np.abs(v - line)) * step(wide, wide * 0.7, np.abs(u)) * k)
    # Górna powieka: opuszczona do połowy, z fałdą.
    up = 0.30 * arc
    lid = step(1.06, 0.98, np.hypot(u, np.maximum(v, 0))) * (v > -0.2)
    mix(out, every, (150, 92, 84), lid)
    fold = 0.86 * arc
    mix(out, every, (84, 44, 44), step(0.12, 0.03, np.abs(v - fold)) * step(1.0, 0.8, np.abs(u)) * 0.75)
    # Białko: żółtawe, przekrwione od kącików.
    white = (step(-0.05, 0.03, v - low) * step(0.03, -0.05, v - up)) * (np.abs(u) < 1)
    mix(out, every, (226, 204, 184), white)
    mix(out, every, (214, 118, 108), white * step(0.45, 1.0, np.abs(u)) * 0.75)
    rng = np.random.default_rng(7)
    for i in range(18):
        a0, s0 = rng.uniform(-0.7, 0.25), 1.0 if i % 2 else -1.0
        far, bend, wave = rng.uniform(0.35, 0.62), rng.uniform(-0.25, 0.25), rng.uniform(6, 11)
        t = (1 - u * s0)                                        # 0 = kącik
        path = a0 * arc + bend * t + 0.05 * np.sin(t * wave + i)
        mix(out, every, (188, 48, 46), white * step(0.045, 0.015, np.abs(v - path)) * step(far, far * 0.5, t) * 0.8)
    # Tęczówka i źrenica jak spodek; patrzy trochę w dół i do środka, jedno oko odrobinę ucieka.
    cx = -0.10 + np.where(side > 0, 0.05, -0.02)
    r = np.hypot((u - cx) * 0.049 / 0.0265, v + 0.26)
    mix(out, every, (52, 38, 34), white * step(0.60, 0.54, r))
    mix(out, every, (124, 136, 112), white * step(0.53, 0.47, r))
    mix(out, every, (14, 11, 12), white * step(0.37, 0.32, r))
    mix(out, every, (255, 250, 240), white * step(0.105, 0.065, np.hypot((u - cx) * 0.049 / 0.0265 + side * 0.17, v + 0.06)))
    mix(out, every, (90, 60, 58), white * step(0.24, 0.0, up - v) * 0.55)      # cień powieki na oku
    # Czerwony brzeg dolnej powieki i ciemna linia rzęs.
    mix(out, every, (196, 92, 88), step(0.12, 0.05, np.abs(v - low + 0.05)) * step(1.05, 0.95, np.abs(u)))
    mix(out, every, (58, 32, 32), step(0.11, 0.05, np.abs(v - up)) * step(1.06, 1.0, np.abs(u)))
    # Brwi: grube, ściągnięte do nosa, prawa (blizna) z przerwą.
    slope = 1.4005 + (ax - 0.105) * 0.17
    thick = 0.0085 - 0.0035 * step(0.10, 0.165, ax)
    brow = step(thick + 0.0015, thick - 0.0015, np.abs(ay - slope)) * step(0.040, 0.047, ax) * step(0.166, 0.158, ax)
    gap = step(0.0045, 0.0025, np.abs(ax - 0.130 - (ay - 1.40) * 0.5)) * (side < 0)
    mix(out, every, (92, 66, 50), brow * (1 - gap))
    col[blot] = out
    nor[blot] = (128, 128, 255)
    sur[blot, 1] = 150
    wet = np.zeros(used.shape, bool)
    wet[blot] = white > 0.5
    sur[wet, 1] = 62
    print("oczy: %d px, białka %d px" % (blot.sum(), wet.sum()))


# --- Łańcuch -----------------------------------------------------------------------------------------

def chain(m, pos, face, used):
    col, sur, nor = m.tex["color"], m.tex["surface"], m.tex["normal"]
    n, f, c = len(m.tri), face[used], col[used]
    gold = (c[:, 0] - c[:, 2] > 45) & (c[:, 1] - c[:, 2] > 30) & (c[:, 0] > 90)
    frac = np.bincount(f, gold.astype(float), minlength=n) / np.maximum(np.bincount(f, minlength=n), 1)
    p = m.pos[m.tri]
    mid, area = p.mean(1), np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    # Środek łańcucha co kilka stopni dookoła szyi.
    g = pos[used][gold]
    g = g[(g[:, 1] > .93) & (g[:, 1] < 1.1)]
    th, k = np.arctan2(g[:, 0], g[:, 2]), 48
    line = np.zeros((k, 3))
    for i in range(k):
        w = np.abs(np.angle(np.exp(1j * (th + np.pi - (i + .5) * 2 * np.pi / k)))) < .1
        line[i] = np.median(g[w], 0)[:3]
    tree = cKDTree(np.concatenate([line * (1 - t) + np.roll(line, -1, 0) * t for t in np.linspace(0, 1, 8, endpoint=False)]))
    dist = tree.query(mid)[0]
    near = (dist < .045) & (mid[:, 1] > .9) & (mid[:, 1] < 1.13)
    pairs = neighbours(m)
    pairs = pairs[near[pairs[:, 0].astype(int)] & near[pairs[:, 1].astype(int)]]
    ang = pairs[:, 3]
    price = pairs[:, 2] * .004 * np.where(ang < -20, .05, np.where(ang > 20, 1.6, 1.0))
    far = np.clip((dist - .014) / .012, 0, 1)
    on = cut(area * frac * near * (1 - far), area * ((1 - frac) * .6 + far * 2) * near, pairs, price) & near
    links = used & on[np.maximum(face, 0)]
    # Bluza i pasek dookoła: resztki złota i jasnych obwódek biorą kolor z czystego sąsiedztwa.
    around = used & ~links & (tree.query(pos[..., :3])[0] < .08)
    dirty = around & ((col.max(-1) > 48) | (sur[..., 2] > 40)) & ~((col[..., 0] - col[..., 2] > 45) & (col[..., 1] - col[..., 2] < 26) & (sur[..., 2] < 40) & (pos[..., 1] > 1.02))
    dirty = binary_dilation(dirty, iterations=4) & around
    clean = used & ~links & ~dirty & (col.max(-1) < 48) & (sur[..., 2] < 20) & (pos[..., 1] > .8) & (pos[..., 1] < 1.2)
    fill(m, pos, dirty, clean)
    # Między łańcuchem a szyją Meshy pomalowało kawałek bluzy na szaro jak pasek nerki (pasek kończy się na skos, po lewej).
    x, y = pos[..., 0], pos[..., 1]
    blue = col[..., 2] - col[..., 0] > 5
    chest = used & ~links & (x > -.074 + (1.013 - y) * .95) & (x < .10) & (y > .972) & (y < 1.06) & (pos[..., 2] > .1)
    gray = chest & (col.max(-1) < 60) & ~blue
    gray = binary_dilation(gray, iterations=3) & chest
    fill(m, pos, gray, used & ~links & ~gray & blue & (col.max(-1) < 48) & (y > .9) & (y < 1.1) & (pos[..., 2] > .1))
    # Złoto: jasne na grzbietach ogniw, ciemne w rowkach.
    d = tree.query(pos[links][:, :3])[0]
    lit = step(.0085, .0185, d)[:, None]
    grain = median_filter(col, (3, 3, 1))[links]
    was = step(120, 235, grain[:, 0])[:, None]
    gold = np.array([118, 74, 16]) * (1 - lit) + np.array([250, 196, 84]) * lit
    col[links] = gold * (.90 + .10 * was)
    sur[links] = (255, 78, 235)
    nor[links] = nor[links] * .5 + np.array((128, 128, 255)) * .5
    print("łańcuch: %d trójkątów, bluza wyczyszczona %d px, szara łata %d px" % (on.sum(), dirty.sum(), gray.sum()))
    return links


def fill(m, pos, bad, good, near=9):
    y, x = np.nonzero(good)
    pick = np.random.default_rng(3).permutation(len(y))[:60000]
    tree = cKDTree(pos[y[pick], x[pick], :3])
    by, bx = np.nonzero(bad)
    if len(by) == 0:
        return
    i = tree.query(pos[by, bx, :3], near)[1]
    for k in ("color", "surface"):
        m.tex[k][by, bx] = np.median(m.tex[k][y[pick], x[pick]][i], 1)


# --- Dłonie ------------------------------------------------------------------------------------------

def hands(m, pos, used):
    col, sur, nor = m.tex["color"], m.tex["surface"], m.tex["normal"]
    x, y, hand = np.abs(pos[..., 0]), pos[..., 1], pos[..., 3]
    arm = used & (hand > .5) & (x > .27)
    skin = (col[..., 0] - col[..., 2] > 38) & (col[..., 0] > 178) & (np.abs(col[..., 1] - col[..., 2]) < 42)
    # Brzeg rękawa: czysta granica wg odległości od osi przedramienia (największa skóra pod mankietem).
    ink = arm & (y > .545) & (col[..., 0] - col[..., 2] > 8) & (col[..., 0] > 58) & (col[..., 0] < 190)
    sleeve = arm & (col.max(-1) < 56) & (col[..., 0] - col[..., 2] < 6)
    lum = col @ np.array([.3, .59, .11], np.float32)
    below = arm & (y < .545)
    stain = below & ~skin
    ringed = below & (col[..., 1] - col[..., 2] > 40)
    bad = binary_dilation(stain | ringed, iterations=5) & below
    fill(m, pos, bad, below & skin & ~bad)
    # Tatuaż: ta sama kreska, tylko ostra i jednego koloru.
    fore = arm & ~sleeve & (y > .545)
    level = gaussian_filter(np.where(fore, lum, 205), .8)
    k = step(172, 146, level)
    tint = np.median(col[fore & (lum > 195)], 0)
    even = step(.55, .64, y[fore])[:, None] * (1 - k[fore])[:, None]
    even = np.maximum(even, step(215, 195, level[fore])[:, None])
    col[fore] += (tint - col[fore]) * even
    col[fore] += (np.array([66, 50, 50]) - col[fore]) * k[fore][:, None]
    # Szum na szwie rękawa.
    specks = arm & (y > .62) & ~sleeve & ~binary_opening(arm & ~sleeve, iterations=3)
    fill(m, pos, specks, sleeve & ~binary_dilation(specks, iterations=2))
    sur[arm & ~sleeve, 1] = 165
    sur[arm, 2] = 0
    nor[bad] = (128, 128, 255)
    print("dłonie: %d px skóry, tatuaż %d px, brzeg rękawa %d px" % (bad.sum(), (k[fore] > .5).sum(), specks.sum()))


def signet(m, pos, face, place, spot=None):
    """Gruby złoty sygnet na lewym palcu wskazującym, tam gdzie Meshy zostawiło żółtą plamę (albo na palcu `spot`)."""
    dial, flat_at = place
    center, along, out, across, wide, deep = finger(spot or FINGER)
    at = lambda a, l, o: center + across * a + along * l + out * o  # noqa: E731
    p, flat = Part(), cell(flat_at, .5, .5)
    n, rows = 24, []
    for i in range(n):
        a = 2 * np.pi * i / n
        r = np.array([np.sin(a) * wide, np.cos(a) * deep])
        d = np.array([np.sin(a) / wide, np.cos(a) / deep])
        d /= np.linalg.norm(d)
        half = .0062 + .0045 * max(np.cos(a), 0) ** 2
        side = across * d[0] + out * d[1]
        put = lambda k, l: at((r + d * k)[0], l, (r + d * k)[1])  # noqa: E731,B023
        rows.append([p.add(put(-.005, -half), -along + side * .2, flat), p.add(put(.0012, -half), side - along, flat), p.add(put(.0034, 0), side, flat),
                     p.add(put(.0012, half), side + along, flat), p.add(put(-.005, half), along + side * .2, flat)])
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for k in range(4):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
    n, rows, low = 20, [], deep + .001
    for i in range(n):
        a = 2 * np.pi * (i + .5) / n
        c, s = np.cos(a), np.sin(a)
        r = (abs(c) ** 4 + abs(s) ** 4) ** (-1 / 4)
        side = across * c + along * s
        put = lambda k, h: at(c * r * .0150 * k, s * r * .0145 * k, low + h)  # noqa: E731,B023
        rows.append([p.add(put(.8, -.004), side - out * .3, flat), p.add(put(1, .0045), side, flat), p.add(put(.9, .0075), side * .5 + out, flat),
                     p.add(put(.9, .0075), out, cell(dial, .5 - c * r * .5, .5 + s * r * .5))])
    top = p.add(at(0, 0, low + .0075), out, cell(dial, .5, .5))
    for i in range(n):
        a, b = rows[i], rows[(i + 1) % n]
        for k in range(2):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
        p.face(a[3], b[3], top)
    print("sygnet:", glue(m, p, center + out * deep), len(p.tri), "trójkątów")


def glue(m, p, at):
    """Dokleja część do siatki: rusza się w całości jak skóra albo ubranie w punkcie `at`."""
    k, start = len(p.pos), len(m.pos)
    near = cKDTree(m.pos).query(at, 8)[1]
    bones = np.zeros(len(m.names))
    for i in near:
        np.add.at(bones, m.joints[i].astype(int), m.weights[i] / m.weights[i].sum())
    best = np.argsort(-bones)[:4]
    share = bones[best] / bones[best].sum()
    if m.weights.dtype.kind == "u":
        share = np.round(share * np.iinfo(m.weights.dtype).max)
    m.pos, m.nrm = np.concatenate([m.pos, p.pos]), np.concatenate([m.nrm, p.nrm])
    m.uv, m.tri = np.concatenate([m.uv, p.uv]), np.concatenate([m.tri, np.array(p.tri) + start])
    m.joints = np.concatenate([m.joints, np.tile(best.astype(m.joints.dtype), (k, 1))])
    m.weights = np.concatenate([m.weights, np.tile(share.astype(m.weights.dtype), (k, 1))])
    return [(m.names[b][10:], round(float(s), 2)) for b, s in zip(best, share)]


def finger(spot):
    """Palec: środek, kierunek ku paznokciowi, grzbiet dłoni, w poprzek i półosie przekroju."""
    c, along = np.array(spot[0]), np.array(spot[1])
    along = along / np.linalg.norm(along)
    out = np.array(spot[2]) - along * (np.array(spot[2]) @ along)
    out /= np.linalg.norm(out)
    return c, along, out, np.cross(along, out), spot[3], spot[4]


FINGER = ((0.4465, 0.480, 0.1145), (-0.17, -0.98, 0.09), (0.93, 0.0, 0.36), 0.0262, 0.0252)


def paint_ring(m, dial, flat):
    big = 8 * dial[2]
    im = Image.new("RGB", (big, big), (236, 180, 66))
    d = ImageDraw.Draw(im)
    e, w = big * .10, int(big * .06)
    d.rounded_rectangle((e, e, big - e, big - e), big * .2, outline=(150, 98, 24), width=w)
    d.line([(big * .30, big * .36), (big * .70, big * .36), (big * .30, big * .66), (big * .70, big * .66)], fill=(120, 74, 16), width=int(big * .09), joint="curve")
    for place, tile in ((dial, im), (flat, Image.new("RGB", (big, big), (240, 184, 70)))):
        x, y, s = place
        m.tex["color"][y - s:y + s, x - s:x + s] = np.asarray(tile.resize((2 * s, 2 * s), Image.LANCZOS), np.float32)
        m.tex["surface"][y - s:y + s, x - s:x + s] = (255, 78, 235)
        m.tex["normal"][y - s:y + s, x - s:x + s] = (128, 128, 255)


# --- Ubranie -----------------------------------------------------------------------------------------

def cloth(m, pos, used, links):
    col, sur = m.tex["color"], m.tex["surface"]
    y, hand = pos[..., 1], pos[..., 3]
    even = median_filter(col, (7, 7, 1))
    top = even.max(-1)
    blue = used & ~links & (top < 56) & (even[..., 2] - even[..., 0] > 5) & (y > .5)
    gray = used & ~links & (top < 92) & ~blue & (np.ptp(even, axis=-1) < 14)
    pants = gray & (y < .62) & (y > .1) & (top > 50)
    dark = gray & ~pants
    pouch = dark & (y > .6)
    shoe = dark & (y <= .3)
    for area, lift, rough in ((blue, (17, 18, 22), 218), (pants, (10, 10, 12), 216), (pouch, (20, 20, 21), 150), (shoe, (16, 16, 18), 170)):
        soft = np.clip(gaussian_filter(area.astype(np.float32), .8) * 1.6, 0, 1)[..., None] * area[..., None]
        col += soft * np.array(lift, np.float32)
        sur[..., 1] += soft[..., 0] * (rough - sur[..., 1])
    print("bluza %d, spodnie %d, nerka i pasek %d, buty %d px" % tuple(a.sum() for a in (blue, pants, pouch, shoe)))


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    full = dict(m.tex)
    for k, t in m.tex.items():
        if t.shape[0] != SIZE:
            m.tex[k] = np.asarray(Image.fromarray(t.astype(np.uint8)).resize((SIZE, SIZE), Image.BOX)).astype(np.float32)
    arm = np.array(["Hand" in n or "Arm" in n for n in m.names], float)
    m.share = (arm[m.joints.astype(int)] * m.weights).sum(1) / m.weights.sum(1)
    pos, face = bake(m.uv, m.tri, np.column_stack([m.pos, m.share]), SIZE)
    edges(m, full, pos, face)
    used = face >= 0
    dial = free_place(face, 26, [])
    flat = free_place(face, 9, [dial])
    paint_eyes(m, pos, used)
    links = chain(m, pos, face, used)
    hands(m, pos, used)
    cloth(m, pos, used, links)
    overlaps(m, pos, face)
    pad(m, face)
    paint_ring(m, dial, flat)
    signet(m, pos, face, (dial, flat))
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    m.save(dst)
    print("trójkąty %d, wierzchołki %d -> %s" % (len(m.tri), len(m.pos), dst))


if __name__ == "__main__":
    main()
