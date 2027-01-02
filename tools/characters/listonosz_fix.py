"""Poprawki modelu listonosza po Meshy (siatka, szkielet i animacje bez zmian).

    python tools/characters/listonosz_fix.py <oryginał z Meshy.glb> assets/characters/listonosz/listonosz.glb

1. Granice farb od nowa: baki i brwi miały ciemne strzępy, nad daszkiem szła złota kreska, a przy mankietach na dłoniach były czerwone okruchy.
2. Pusta blaszka na czapce dostaje kopertę.
3. Skórzana torba na listy przewieszona przez prawe ramię (Meshy jej nie dało): pasek leży na ciele i ugina się razem z nim.
4. Mapa wypukłości i połysk 2048 -> 1024 i bez ścieżek ruchu, które nic nie ruszają.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
from scipy.spatial import ConvexHull, cKDTree

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model, Part, cell  # noqa: E402
from profesor_fix import slim  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import bake  # noqa: E402
from zul_fix import border, fill  # noqa: E402

NAVY, RED, BLACK, SKIN, HAIR, GOLD, WHITE = range(7)
PAINT = np.array(((25, 48, 73), (168, 46, 42), (24, 25, 26), (232, 171, 145), (66, 47, 37), (219, 176, 119), (247, 241, 233)), np.float32)
INK, PAPER = (22, 36, 58), (244, 236, 216)
# Wolne miejsca na teksturze (środek i pół boku w pikselach 2048): przód torby, boki, pasek, koperta z przodu i z tyłu, mosiądz.
FRONT, SIDE, STRAP, LETTER, FLAP, BRASS = (1991, 233, 52), (1999, 126, 44), (2006, 808, 36), (858, 1097, 36), (1009, 250, 33), (1759, 383, 20)
LEATHER, STITCH, GOLDEN = (122, 74, 40), (214, 178, 120), (214, 172, 92)
BAG = (.29, .235, .085)                     # szerokość, wysokość tyłu, grubość [m]
HIP, LOW = np.radians(112), .485            # gdzie wisi: kąt od przodu (po lewej, trochę z tyłu) i wysokość dna
SHOULDER = (-.150, 1.02, .0)                # przez to miejsce na prawym ramieniu idzie pasek


def kinds(c, allowed):
    """Najbliższa farba z podanych."""
    return np.array(allowed)[np.stack([np.linalg.norm(c - PAINT[k], axis=-1) for k in allowed], -1).argmin(-1)]


def straight_cuffs(m, pos, used):
    """Mankiet kończy się równo: granica z rękawem to jedna płaszczyzna w poprzek ręki, a co jest po złej stronie, zmienia farbę."""
    c = m.tex["color"]
    for side in (-1, 1):
        arm = used & (pos[..., 0] * side > .33) & (pos[..., 1] > .44) & (pos[..., 1] < .82)
        k = kinds(c, (NAVY, RED, SKIN))
        ys, xs = np.nonzero(arm & (k != SKIN))
        p = np.column_stack((pos[ys, xs, :3], np.ones(len(ys))))
        red = np.where(k[ys, xs] == RED, 1.0, -1.0)
        near = np.ones(len(ys), bool)
        for _ in range(8):
            w = np.linalg.lstsq(p[near], red[near], rcond=None)[0]
            d = p @ w / np.linalg.norm(w[:3])
            near = np.abs(d) < .04
        for want, paint in ((1, RED), (-1, NAVY)):
            bad, good = np.zeros(used.shape, bool), np.zeros(used.shape, bool)
            pure = np.linalg.norm(c[ys, xs] - PAINT[paint], axis=-1) < 24
            hit = (d * want > .0015) & ~pure & (np.abs(d) < .03)
            bad[ys[hit], xs[hit]] = True
            good[ys[(d * want > 0) & pure], xs[(d * want > 0) & pure]] = True
            keep = m.tex["normal"].copy()
            n = fill(m, pos, bad, good, 15)
            m.tex["normal"] = keep
            print("mankiet %+d, %s: %d px" % (side, "czerwień" if want > 0 else "granat", n))


def edges(m, pos, used):
    c = m.tex["color"]
    x, y, z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
    every = (NAVY, RED, BLACK, GOLD, SKIN, HAIR)
    k = kinds(c, every)
    border(m, pos, used, (y > 1.37) & (y < 1.52) & np.isin(k, (RED, BLACK, GOLD)), k == BLACK, "daszek", .005)
    k = kinds(c, every)
    border(m, pos, used, (y > 1.44) & (k != HAIR), k == GOLD, "blaszka", .004)
    eyes = (y > 1.26) & (y < 1.372) & (x > .02) & (x < .15) & (z > .08)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    other = (r - g > 80) | (r - b > 95) | (r + g + b < 90) | (b > r)                 # otok, guziki i daszek
    head = (y > 1.11) & (y < 1.44) & ((y < 1.36) | ~other)
    border(m, pos, used, head & ~eyes, kinds(c, (SKIN, HAIR)) == HAIR, "włosy", .007)
    cuff = (x > .34) & (y > .44) & (y < .82)
    k = kinds(c, (NAVY, RED, SKIN))
    border(m, pos, used, cuff, k == SKIN, "dłonie", .007)
    straight_cuffs(m, pos, used)
    k = kinds(c, (NAVY, RED, SKIN))
    border(m, pos, used, cuff & (k != SKIN), k == RED, "mankiety", .005)


def badge(m, pos, used):
    """Koperta na blaszce: rysowana w jej płaszczyźnie, więc nie zależy od ułożenia tekstury."""
    c = m.tex["color"]
    front = used & (np.abs(pos[..., 0]) < .075) & (pos[..., 1] > 1.48) & (pos[..., 2] > .12) & (np.linalg.norm(c - PAINT[GOLD], axis=-1) < 70)
    p = pos[front][:, :3]
    n = np.linalg.svd(p - np.median(p, 0), full_matrices=False)[2][2]
    n *= np.sign(n[2])
    up = np.array((0.0, 1.0, 0.0)) - n * n[1]
    up /= np.linalg.norm(up)
    u, v = p @ np.cross(up, n), p @ up
    lo, hi = np.percentile(v, (1, 99))
    wide = np.ptp(np.percentile(u, (1, 99)))
    u, v = u - np.median(u), v - (lo + hi) / 2
    w, h = wide * .33, (hi - lo) * .27            # połowy boków koperty
    line, soft = .0032, .0012
    box = np.maximum(np.abs(u) - w, np.abs(v) - h)
    flap = np.abs(v - (h - (w - np.abs(u)) / w * h * 1.15)) * (w / np.hypot(w, h * 1.15))
    inner = np.clip(.5 - box / soft, 0, 1)
    ink = np.maximum(np.clip((line - np.abs(box)) / soft + .5, 0, 1), np.clip((line * .8 - flap) / soft + .5, 0, 1) * inner)
    out = c[front]
    out += (np.array(PAPER) - out) * inner[:, None]
    c[front] = out + (np.array(INK) - out) * ink[:, None]
    print("blaszka: %d px, %.0f x %.0f mm" % (front.sum(), wide * 1000, (hi - lo) * 1000))


def hang_bag(m):
    """Torba: przód niższy od tyłu, więc z wierzchu widać listy. Zwraca jej narożniki, do których dochodzi pasek, i kości."""
    out, along, up = np.array((np.sin(HIP), 0, np.cos(HIP))), np.array((np.cos(HIP), 0, -np.sin(HIP))), np.array((0.0, 1.0, 0.0))
    arm = np.array([("Arm" in n or "Hand" in n) for n in m.names])[m.joints[np.arange(len(m.pos)), m.weights.argmax(1)]]
    near = (~arm) & (m.pos[:, 1] > LOW - .01) & (m.pos[:, 1] < LOW + BAG[1]) & (np.abs(m.pos @ along) < BAG[0] * .5) & (m.pos @ out > 0)
    base = out * ((m.pos[near] @ out).max() + .010) + up * LOW
    w, h, t = BAG
    p = Part()
    at = lambda x, y, z: base + along * x * w + up * y * h + out * z * t  # noqa: E731
    # Worek od dołu zaokrąglony: obrys boku [głębokość 0..1, wysokość 0..1] od tyłu przez dno do przodu.
    side = [(0, 1.0), (0, .10), (.10, .02), (.5, 0), (.90, .02), (1.03, .12), (1.0, .45), (.96, .80)]
    bulge = [0, 0, 0, .01, .03, .06, .07, .0]
    cols = [-.5, -.43, -.2, .2, .43, .5]
    back, rim = [1, .93, .93, .93, .93, 1], .80
    shrink = lambda x: .06 * max(0, abs(x) - .40) / .10  # noqa: E731
    rows = []
    for x in cols:
        row = []
        for (z, y), b in zip(side, bulge):
            k = 1 - (2 * abs(x)) ** 4
            zz, yy = z + b * 2 * k, y + (shrink(x) if y < .5 else 0)
            nrm = along * (1.6 * np.sign(x) if abs(x) > .45 else 0) + out * (1 if z > .5 else -1 if z < .05 else 0) * (.2 if .05 < y < .09 else 1) - up * (1 if y < .11 else 0)
            row.append(p.add(at(x, yy, zz), nrm, cell(FRONT, x + .5, 1 - y / rim if z > .5 else 1 - y)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(len(side) - 1):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
    inner = [(.06, .97), (.06, .55), (.90, .55), (.90, .79)]
    for a, b in zip(cols, cols[1:]):                                   # środek: ciemny
        ids = [[p.add(at(x * .97, y, z), n, cell(SIDE, .5, .04)) for (z, y), n in zip(inner, (out, out + up, up - out, -out))] for x in (a, b)]
        for k in range(3):
            p.face(ids[0][k], ids[1][k], ids[1][k + 1], ids[0][k + 1])
    lip = lambda x, y, z0, z1: [p.add(at(x, y, z), up, cell(SIDE, .5, .9)) for z in (z0, z1)]  # noqa: E731
    for a, b in zip(cols, cols[1:]):
        for y, z0, z1 in ((1.0, 0, .06), (.80, .90, .96)):
            (i, j), (k, l) = lip(a, y, z0, z1), lip(b, y, z0, z1)
            p.face(i, k, l, j)
    for s in (-1, 1):                                                  # boki
        ids = [p.add(at(s * .5, y + (.06 if y < .5 else 0), z), along * s, cell(SIDE, .1 + .8 * z, 1 - .8 * y - .1)) for z, y in side]
        c = p.add(at(s * .5, .45, .5), along * s, cell(SIDE, .5, .5))
        for i, j in zip(ids, ids[1:] + ids[:1]):
            p.face(i, j, c)
    for z, x, y, tip, wide in ((.16, -.10, 1.17, .05, .60), (.32, .13, 1.10, -.07, .58), (.47, -.06, 1.06, .10, .62), (.62, .08, 1.00, -.04, .60), (.76, -.03, .93, .03, .64)):
        for sgn, place in ((1, LETTER), (-1, FLAP)):
            q = []
            for u, v in ((-.5, 0), (.5, 0), (.5, 1), (-.5, 1)):
                dx, dy = u * wide * w, (v - 1) * .15
                c, k = np.cos(tip), np.sin(tip)
                q.append(p.add(at(x, y, z) + along * (dx * c - dy * k) + up * (dx * k + dy * c) + out * .0012 * sgn, out * sgn, cell(place, .5 + u * sgn, 1 - v)))
            p.face(*q)
    for dx, dy, size in ((0, .50, .024),):                             # zapinka
        c, r = at(dx, dy, 1.17), size
        q = [p.add(c + along * x * r + up * y * r * .8 + out * z * .008, n, cell(BRASS, .5, .5)) for x, y, z, n in (
            (-1, -1, 0, -along), (1, -1, 0, along), (1, 1, 0, along), (-1, 1, 0, -along), (-.8, -.8, 1, out), (.8, -.8, 1, out), (.8, .8, 1, out), (-.8, .8, 1, out))]
        p.face(*q[4:])
        for i in range(4):
            p.face(q[i], q[(i + 1) % 4], q[4 + (i + 1) % 4], q[4 + i])
    bone = np.zeros((len(p.pos), 4)), np.zeros((len(p.pos), 4))
    d = cKDTree(m.pos[near]).query(at(0, .6, 0), 60)[1]
    sums = np.zeros(len(m.names))
    for j, v in zip(m.joints[near][d], m.weights[near][d]):
        np.add.at(sums, j, v)
    sums[[("Leg" in n or "Arm" in n or "Hand" in n) for n in m.names]] = 0
    best = np.argsort(-sums)[:4]
    bone[0][:], bone[1][:] = best, sums[best] / sums[best].sum()
    print("torba: kości %s" % ", ".join("%s %.2f" % (m.names[i][10:], sums[i] / sums[best].sum()) for i in best if sums[i] > 0))
    return p, bone, (at(-.5, .88, .35), at(.5, .88, .35)), out


def hang_strap(m, p, bone, ends, out):
    """Pasek napięty na ciele: przekrój tułowia płaszczyzną przez ramię i oba rogi torby, a na nim gumka (otoczka wypukła) - osobno dla obu brzegów."""
    a, b = ends
    s = np.array(SHOULDER)
    n = np.cross(b - a, s - a)
    n /= np.linalg.norm(n)
    u = (s - (a + b) / 2)
    u /= np.linalg.norm(u)
    v = np.cross(n, u)
    top = m.joints[np.arange(len(m.pos)), m.weights.argmax(1)]
    skip = np.array([any(q in x for q in ("LeftArm", "ForeArm", "Hand", "Head")) for x in m.names])[top] | (m.pos[:, 1] > 1.13)
    tri = m.tri[~skip[m.tri].any(1)]
    mid = (a + b + s) / 3
    half, deep = .021, .0055
    angles = np.linspace(-np.pi, np.pi, 181)[:-1]
    reach = []
    for side in (-1, 1):
        o = mid + n * half * side
        d = (m.pos[tri] - o) @ n
        q = []
        for i, j in ((0, 1), (1, 2), (2, 0)):
            hit = d[:, i] * d[:, j] < 0
            k = (d[hit, i] / (d[hit, i] - d[hit, j]))[:, None]
            q.append(m.pos[tri[hit, i]] * (1 - k) + m.pos[tri[hit, j]] * k)
        q = np.concatenate(q + [np.array([a, b]) + n * half * side]) - o
        q = np.column_stack((q @ u, q @ v))
        h = q[ConvexHull(q).vertices]
        e = np.roll(h, -1, 0) - h
        r = np.full(len(angles), np.inf)
        for (x, y), (dx, dy) in zip(h, e):                              # promień z środka do otoczki
            c, k = np.cos(angles), np.sin(angles)
            det = c * dy - k * dx
            with np.errstate(divide="ignore", invalid="ignore"):
                t, w = (x * dy - y * dx) / det, (x * k - y * c) / det
            ok = (t > 0) & (w >= -1e-9) & (w <= 1 + 1e-9)
            r = np.where(ok, np.minimum(r, t), r)
        reach.append(r)
    where = [np.arctan2((e - mid) @ v, (e - mid) @ u) for e in (a, b)]
    lo, hi = min(where), max(where)
    steps = np.linspace(lo, hi, 47)
    r = [np.interp(steps, angles, q) + .004 for q in reach]
    line = [mid + n * half * side + (np.cos(steps)[:, None] * u + np.sin(steps)[:, None] * v) * q[:, None] for side, q in zip((-1, 1), r)]
    face = np.cos(steps)[:, None] * u + np.sin(steps)[:, None] * v
    along = np.gradient((line[0] + line[1]) / 2, axis=0)
    flat = np.cross(along, line[1] - line[0])
    flat /= np.linalg.norm(flat, axis=1, keepdims=True)
    flat *= np.sign((flat * face).sum(1, keepdims=True))
    dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff((line[0] + line[1]) / 2, axis=0), axis=1))]
    first = len(p.pos)
    rows = []
    for i in range(len(steps)):
        l, k, f = line[0][i], line[1][i], flat[i]
        e = (k - l) / np.linalg.norm(k - l)
        y = (dist[i] * 6) % 2
        y = y if y < 1 else 2 - y                                       # wzór tam i z powrotem, bez szwu
        rows.append([p.add(l, -e, cell(STRAP, .02, y)), p.add(l + f * deep, -e * .4 + f, cell(STRAP, .06, y)),
                     p.add(k + f * deep, e * .4 + f, cell(STRAP, .94, y)), p.add(k, e, cell(STRAP, .98, y))])
    for x, y in zip(rows, rows[1:]):
        for k in range(3):
            p.face(x[k], y[k], y[k + 1], x[k + 1])
    buckle = int(np.argmin(np.abs(steps - (where[0] * .45 if (a - b) @ np.array((0, 0, 1)) > 0 else where[1] * .45))))
    c, f = (line[0][buckle] + line[1][buckle]) / 2 + flat[buckle] * deep, flat[buckle]
    e = (line[1][buckle] - line[0][buckle]) / (2 * half)
    g = np.cross(f, e)
    for x0, x1, y0, y1 in ((-1.25, 1.25, -1.0, -.66), (-1.25, 1.25, .66, 1.0), (-1.25, -.95, -.66, .66), (.95, 1.25, -.66, .66), (-.10, .10, -.66, .66)):
        q = [p.add(c + e * x * half + g * y * half + f * .006, f, cell(BRASS, .5, .5)) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
        p.face(*q)
        for i in range(4):
            x, y = p.pos[q[i]], p.pos[q[(i + 1) % 4]]
            d = np.cross(y - x, f)
            d *= np.sign(d @ ((x + y) / 2 - c - e * (x0 + x1) / 2 * half - g * (y0 + y1) / 2 * half)) or 1
            p.face(*[p.add(z, d, cell(BRASS, .5, .2)) for z in (x, y, y - f * .007, x - f * .007)])
    # Kości: jak ciało pod spodem, wygładzone wzdłuż paska, a przy torbie - jak torba.
    body = np.flatnonzero(~skip)
    i = cKDTree(m.pos[body]).query((line[0] + line[1]) / 2, 8)[1]
    full = np.zeros((len(steps), len(m.names)))
    for r_, ids in enumerate(body[i]):
        for j in ids:
            np.add.at(full[r_], m.joints[j], m.weights[j] / 8)
    for _ in range(4):
        full[1:-1] = (full[:-2] + full[1:-1] * 2 + full[2:]) / 4
    bag = np.zeros(len(m.names))
    np.add.at(bag, bone[0][0].astype(int), bone[1][0])
    near = np.minimum(dist, dist[-1] - dist)
    k = np.clip(1 - near / .14, 0, 1)[:, None]
    full = full * (1 - k) + bag * k
    joints, weights = np.zeros((len(p.pos) - first, 4)), np.zeros((len(p.pos) - first, 4))
    for q in range(len(joints)):
        row = full[q // 4 if q < len(rows) * 4 else buckle]
        best = np.argsort(-row)[:4]
        joints[q], weights[q] = best, row[best] / row[best].sum()
    return np.concatenate((bone[0], joints)), np.concatenate((bone[1], weights))


def bag(m):
    p, bone, ends, out = hang_bag(m)
    joints, weights = hang_strap(m, p, bone, ends, out)
    first = len(m.pos)
    m.pos, m.nrm = np.concatenate([m.pos, p.pos]), np.concatenate([m.nrm, p.nrm])
    m.uv, m.tri = np.concatenate([m.uv, p.uv]), np.concatenate([m.tri, np.array(p.tri) + first])
    m.joints = np.concatenate([m.joints, joints.astype(m.joints.dtype)])
    m.weights = np.concatenate([m.weights, weights.astype(m.weights.dtype)])
    print("torba z paskiem: %d wierzchołków, %d trójkątów" % (len(p.pos), len(p.tri)))


def paint_bag(m):
    def put(place, img, rough, metal=0):
        x, y, s = place
        area = (slice(y - s, y + s), slice(x - s, x + s))
        m.tex["color"][area] = np.asarray(img.convert("RGB").resize((2 * s, 2 * s), Image.LANCZOS))
        m.tex["normal"][area] = (128, 128, 255)
        m.tex["surface"][area] = (255, rough, metal)

    def skin(n, seed):
        g = np.random.default_rng(seed).normal(0, 1, (n // 16, n // 16, 1))
        g = np.asarray(Image.fromarray(g[..., 0].astype(np.float32)).resize((n, n), Image.BICUBIC))[..., None]
        return Image.fromarray(np.clip(np.array(LEATHER) * (1 + g * .05), 0, 255).astype(np.uint8))

    def dashes(d, a, b, step=22, wide=6):
        a, b = np.array(a, float), np.array(b, float)
        k = int(np.linalg.norm(b - a) // step)
        for i in range(k):
            d.line([tuple(a + (b - a) * (i + .2) / k), tuple(a + (b - a) * (i + .75) / k)], fill=STITCH, width=wide)

    dark = tuple(int(v * .62) for v in LEATHER)
    n = 416
    front = skin(n, 2)
    d = ImageDraw.Draw(front)
    d.rectangle([0, 0, n, 30], fill=dark)
    for a, b in (((26, 48), (n - 26, 48)), ((26, 48), (26, n - 30)), ((n - 26, 48), (n - 26, n - 30)), ((26, n - 30), (n - 26, n - 30))):
        dashes(d, a, b)
    d.rounded_rectangle([86, 120, n - 86, n - 74], 20, outline=dark, width=9)
    for a, b in (((106, 140), (n - 106, 140)), ((106, 140), (106, n - 94)), ((n - 106, 140), (n - 106, n - 94)), ((106, n - 94), (n - 106, n - 94))):
        dashes(d, a, b)
    d.rectangle([n / 2 - 24, 30, n / 2 + 24, 216], fill=dark)
    put(FRONT, front, 165)
    side = skin(n, 5)
    d = ImageDraw.Draw(side)
    d.rectangle([0, 0, n, 60], fill=(46, 28, 18))
    d.rectangle([0, n - 60, n, n], fill=dark)
    dashes(d, (36, 90), (36, n - 90))
    dashes(d, (n - 36, 90), (n - 36, n - 90))
    put(SIDE, side, 165)
    strap = skin(n, 7)
    d = ImageDraw.Draw(strap)
    for x in (0, n - 26):
        d.rectangle([x, 0, x + 26, n], fill=dark)
    for x in (62, n - 62):
        dashes(d, (x, 0), (x, n), 52, 16)
    put(STRAP, strap, 165)
    letter = Image.new("RGB", (n, n), (245, 240, 228))
    d = ImageDraw.Draw(letter)
    for i in range(0, n, 64):                                           # lotnicza lamówka
        for y in (0, n - 22):
            d.rectangle([i, y, i + 24, y + 22], fill=(178, 52, 46))
            d.rectangle([i + 32, y, i + 56, y + 22], fill=(44, 78, 128))
    d.rectangle([n - 104, 44, n - 34, 132], fill=(184, 62, 52))
    d.rectangle([n - 94, 54, n - 44, 122], fill=(226, 196, 150))
    for y, w in ((196, 210), (232, 170), (268, 190)):
        d.rectangle([120, y, 120 + w, y + 10], fill=(70, 74, 92))
    put(LETTER, letter, 225)
    flap = Image.new("RGB", (n, n), (236, 228, 210))
    d = ImageDraw.Draw(flap)
    d.line([(0, 0), (n / 2, n * .58), (n, 0)], fill=(176, 164, 142), width=12)
    d.line([(0, n), (n * .40, n * .48)], fill=(206, 196, 176), width=8)
    d.line([(n, n), (n * .60, n * .48)], fill=(206, 196, 176), width=8)
    put(FLAP, flap, 225)
    put(BRASS, Image.new("RGB", (16, 16), GOLDEN), 90, 190)


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    pos, face = bake(m.uv, m.tri, m.pos, SIZE)
    m.face, used = face, face >= 0
    edges(m, pos, used)
    badge(m, pos, used)
    near = distance_transform_edt(~used, return_distances=False, return_indices=True)
    m.tex["normal"] = m.tex["normal"][near[0], near[1]]
    bag(m)
    paint_bag(m)
    face = bake(m.uv, m.tri, m.pos, SIZE)[1]
    for x, y, half in (FRONT, SIDE, STRAP, LETTER, FLAP, BRASS):        # jednobarwne części mają jeden punkt na teksturze - to miejsce też jest zajęte
        face[y - half:y + half, x - half:x + half] = len(m.tri) - 1
    n = np.clip(m.tex["normal"] + .5, 0, 255).astype(np.uint8)
    save(m, face, dst, np.asarray(Image.fromarray(n).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))
    slim(dst)


if __name__ == "__main__":
    main()
