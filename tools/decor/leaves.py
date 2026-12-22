"""Atlas gałązek z liśćmi dla drzew i krzewów: assets/models/decor/leaves.png (4 x 4 pola po 512 px).

    python tools/decor/leaves.py      potem import w Godocie

RGB = mnożnik koloru drzewa (0,5 = bez zmiany), A = kształt. Gałązka wyrasta ze środka dolnej krawędzi pola.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "assets" / "models" / "decor" / "leaves.png"
TILE, K = 512, 2                      # pole i nadpróbkowanie
S = TILE * K
NAMES = ["lisc_a", "lisc_b", "klon", "brzoza", "wierzba", "swierk", "sosna", "drobny",
         "kwiat", "gesty", "kwiat_gesty", "iglasty_gesty", "zurawka", "pomidor", "cyprys", "lisc_c"]


def outline(kind, rng):
    """Połowa liścia: [(szerokość, wysokość)] od ogonka (0) do czubka (1)."""
    n = 14
    t = np.linspace(0, 1, n)
    if kind == "oval":
        w = .30 * np.sin(math.pi * t ** .85) ** .9
    elif kind == "oak":
        w = .27 * np.sin(math.pi * t ** 1.1) ** .7 * (1 + .30 * np.sin(t * math.tau * 3.2 + .6))
    elif kind == "birch":
        w = .36 * np.sin(math.pi * t ** .55) ** 1.2 * (1 + .10 * (np.arange(n) % 2))
    elif kind == "willow":
        w = .085 * np.sin(math.pi * t ** .8) ** .8
    elif kind == "petal":
        w = .36 * np.sin(math.pi * t ** 1.4) ** .6
    elif kind == "maple":
        return [(0, 0), (.06, .10), (.30, .02), (.27, .14), (.50, .22), (.42, .34), (.56, .56), (.34, .52), (.20, .46),
                (.24, .74), (.14, .72), (0, 1.0)]
    else:
        w = .2 * np.sin(math.pi * t)
    return [(max(0.0, a), b) for a, b in zip(w, t)]


class Tile:
    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    def paint(self, fn):
        """Rysuje kształt na osobnej warstwie: cień pada tylko na to, co już narysowane."""
        lay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        box = fn(ImageDraw.Draw(lay))
        x0, y0 = max(0, int(box[0]) - 30), max(0, int(box[1]) - 30)
        x1, y1 = min(S, int(box[2]) + 30), min(S, int(box[3]) + 30)
        if x1 <= x0 or y1 <= y0:
            return
        part, back = lay.crop((x0, y0, x1, y1)), self.im.crop((x0, y0, x1, y1))
        a = np.asarray(part.getchannel("A").filter(ImageFilter.GaussianBlur(7)), float) / 255
        a = np.roll(a, (9, 5), (0, 1))[..., None]
        b = np.asarray(back, float).copy()
        b[..., :3] *= 1 - .5 * a
        back = Image.fromarray(b.astype("u1"), "RGBA")
        self.im.paste(Image.alpha_composite(back, part), (x0, y0))

    def leaf(self, p, ang, size, kind, tone=1.0, rib=True):
        """ang = kierunek czubka (radiany, 0 = w prawo, w górę dodatni); współrzędne 0..1, y w górę."""
        r = self.rng
        half = outline(kind, r)
        c, s = math.cos(ang), math.sin(ang)
        bend = r.uniform(-.18, .18)

        def P(w, t):
            w = w + bend * t * t
            return ((p[0] + (t * c - w * s) * size) * S, (1 - (p[1] + (t * s + w * c) * size)) * S)
        hue = r.uniform(-.06, .08)
        col = lambda k: tuple(int(max(0, min(255, 127 * k * tone * q))) for q in (1 + hue * 1.6, 1.0, 1 - hue)) + (255,)

        def draw(d):
            lit = r.uniform(.95, 1.2)
            L = [P(w, t) for w, t in half]
            R = [P(-w, t) for w, t in half]
            d.polygon(L + [P(0, t) for _, t in half][::-1], fill=col(lit * 1.10))
            d.polygon(R + [P(0, t) for _, t in half][::-1], fill=col(lit * .84))
            if rib and size > .06:
                wd = max(2, int(size * S * .018))
                d.line([P(0, t) for _, t in half], fill=col(lit * 1.4), width=wd)
                for t in np.arange(.18, .8, .155):
                    w = np.interp(t + .1, [q[1] for q in half], [q[0] for q in half]) * .82
                    for sg in (1, -1):
                        d.line([P(0, t), P(sg * w, t + .12)], fill=col(lit * (1.28 if sg > 0 else 1.06)), width=max(1, wd // 2))
            q = L + R
            return min(a[0] for a in q), min(a[1] for a in q), max(a[0] for a in q), max(a[1] for a in q)
        self.paint(draw)

    def twig(self, pts, w0, w1):
        q = [(a * S, (1 - b) * S) for a, b in pts]

        def draw(d):
            for i, (a, b) in enumerate(zip(q, q[1:])):
                w = w0 + (w1 - w0) * i / max(1, len(q) - 1)
                d.line([a, b], fill=(150, 76, 84, 255), width=max(2, int(w * S)))
            return min(a[0] for a in q), min(a[1] for a in q), max(a[0] for a in q), max(a[1] for a in q)
        self.paint(draw)

    def flower(self, p, size, tone=1.0):
        a = self.rng.random() * 6
        for i in range(5):
            self.leaf(p, a + i * math.tau / 5, size, "petal", tone, False)
        x, y, r = p[0] * S, (1 - p[1]) * S, size * S * .2

        def draw(d):
            d.ellipse([x - r, y - r, x + r, y + r], fill=(135, 175, 90, 255))
            return x - r, y - r, x + r, y + r
        self.paint(draw)


def curve(p, ang, length, bend, n=6):
    out = [p]
    for i in range(n):
        ang += bend / n
        p = (p[0] + math.cos(ang) * length / n, p[1] + math.sin(ang) * length / n)
        out.append(p)
    return out, ang


def inside(p, m=.05):
    return m < p[0] < 1 - m and m < p[1] < 1 - m


def spray(seed, kind, size, twigs=6, per=6, spread=1.0, droop=0.0):
    """Gałązka: pęd główny, pędy boczne i liście naprzemiennie wzdłuż pędów."""
    t = Tile(seed)
    r = t.rng
    main, _ = curve((.5, .0), math.pi / 2, .74, r.uniform(-.2, .2), 10)
    rows = [(main, math.pi / 2)]
    for i in range(twigs):
        p = main[2 + int(i * 7 / twigs)]
        s = 1 if i % 2 else -1
        a = math.pi / 2 - s * r.uniform(.65, 1.05) * spread
        rows.append((curve(p, a, r.uniform(.28, .40) * (1 - .35 * i / twigs), s * (.4 - droop))[0], a))
    leaves = []
    for pts, _ in rows:
        for i in range(per + (3 if pts is main else 0)):
            q = .22 + .78 * i / (per + 2)
            k = min(len(pts) - 2, int(q * (len(pts) - 1)))
            d = math.atan2(pts[k + 1][1] - pts[k][1], pts[k + 1][0] - pts[k][0])
            leaves.append((pts[k], d + (1 if i % 2 else -1) * r.uniform(.45, 1.15), size * r.uniform(.8, 1.15)))
        d = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
        leaves.append((pts[-1], d, size * 1.1))
    r.shuffle(leaves)
    n = len(leaves)
    for i, (p, a, s) in enumerate(leaves):
        if i == n // 3:
            for pts, _ in rows:
                t.twig(pts, .014 if pts is main else .008, .005)
        tip = (p[0] + math.cos(a) * s, p[1] + math.sin(a) * s)
        if inside(tip, .03) and inside(p, .0 if p[1] < .1 else .03):
            t.leaf(p, a, s, kind, .62 + .45 * i / n)
    return t.im


def dense(seed, kind, size, n, flower=0.0, round_=False):
    """Gęsta kępa bez prześwitów w środku; round_ = okrągła, inaczej całe pole."""
    t = Tile(seed)
    r = t.rng
    for i in range(n):
        if round_:
            a, q = r.random() * math.tau, r.random() ** .55 * .40
            p = (.5 + math.cos(a) * q, .5 + math.sin(a) * q)
            ang = a + r.uniform(-.9, .9) if q > .14 else r.random() * math.tau
        else:
            p, ang = (r.uniform(-.05, 1.05), r.uniform(-.05, 1.05)), r.random() * math.tau
        s = size * r.uniform(.75, 1.2)
        if round_:
            tip = (p[0] + math.cos(ang) * s, p[1] + math.sin(ang) * s)
            if math.hypot(tip[0] - .5, tip[1] - .5) > .47:
                continue
        k = .55 + .5 * i / n
        if r.random() < flower:
            t.flower(p, s * .6, k * 1.15)
        else:
            t.leaf(p, ang, s, kind, k)
    im = t.im
    if not round_:
        bg = Image.new("RGBA", (S, S), (56, 60, 52, 255))
        im = Image.alpha_composite(bg, im)
    return im


def needles(t, pts, length, step, ang, tone, width=.0045, both=True):
    """Igły po obu stronach pędu."""
    r = t.rng

    def draw(d):
        for a, b in zip(pts, pts[1:]):
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            base = math.atan2(b[1] - a[1], b[0] - a[0])
            for i in range(max(1, int(L / step))):
                q = (i + r.random()) * step / L
                p = (a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q)
                for s in ((1, -1) if both else (r.choice((1, -1)),)):
                    e = base + s * ang * r.uniform(.75, 1.25)
                    n = length * r.uniform(.7, 1.1)
                    c = 127 * tone * r.uniform(.72, 1.35)
                    d.line([(p[0] * S, (1 - p[1]) * S), ((p[0] + math.cos(e) * n) * S, (1 - p[1] - math.sin(e) * n) * S)],
                           fill=(int(min(255, c * 1.02)), int(min(255, c)), int(min(255, c * .92)), 255), width=max(2, int(width * S)))
        return 0, 0, S, S
    t.paint(draw)


def spruce(seed, full=False):
    """Płaska gałąź świerka: pęd i odrosty skierowane ku czubkowi."""
    t = Tile(seed)
    r = t.rng
    main, _ = curve((.5, .0), math.pi / 2, .93, 0, 14)
    shoots = []
    for i in range(1, 12):
        for s in (1, -1):
            q = i / 13
            shoots.append(curve(main[i], math.pi / 2 - s * r.uniform(.72, .95), (.46 - .36 * q) * r.uniform(.85, 1.05), s * .35)[0])
    r.shuffle(shoots)
    for i, p in enumerate(shoots):
        p = [q for q in p if inside(q, .05)]
        if len(p) > 1:
            needles(t, p, .042, .0062, .75, .62 + .45 * i / len(shoots), .0062)
            t.twig(p, .005, .003)
    needles(t, main, .045, .006, .7, 1.1, .0062)
    t.twig(main, .012, .004)
    return t.im


def pine(seed):
    """Pędzel długich igieł sosny - kilka pęków na krótkim pędzie."""
    t = Tile(seed)
    r = t.rng
    t.twig([(.5, 0), (.5, .3), (.52, .5)], .016, .008)
    for k, (cx, cy, L, n) in enumerate([(.36, .40, .27, 90), (.64, .42, .27, 90), (.5, .30, .25, 70), (.42, .56, .28, 100), (.6, .6, .28, 100), (.5, .52, .36, 150)]):
        def draw(d, cx=cx, cy=cy, L=L, n=n, k=k):
            for _ in range(n):
                a = r.uniform(-.5, math.pi + .5)
                m = L * r.uniform(.7, 1.1)
                e = (cx + math.cos(a) * m, cy + math.sin(a) * m)
                if not inside(e, .02):
                    continue
                c = 127 * (.58 + .09 * k) * r.uniform(.75, 1.35)
                d.line([(cx * S, (1 - cy) * S), (e[0] * S, (1 - e[1]) * S)], fill=(int(c * 1.05), int(c), int(c * .85), 255), width=int(.0062 * S))
            return 0, 0, S, S
        t.paint(draw)
    return t.im


def willow(seed):
    """Zwisające witki: pędy z góry pola w dół (gałązka wisi, więc pole używane jest do góry nogami)."""
    t = Tile(seed)
    r = t.rng
    for i in range(9):
        x = .14 + .72 * ((i * 5) % 9) / 8
        L = r.uniform(.72, .93)
        pts, _ = curve((.5 + (x - .5) * .55, .02), math.pi / 2 - (x - .5) * .9, L, (x - .5) * .9, 12)
        pts = [p for p in pts if inside(p, .03) or p[1] < .1]
        t.twig(pts, .005, .003)
        for k in range(26):
            q = .06 + .92 * k / 26
            j = min(len(pts) - 2, int(q * (len(pts) - 1)))
            f = q * (len(pts) - 1) - j
            p = (pts[j][0] + (pts[j + 1][0] - pts[j][0]) * f, pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f)
            d = math.atan2(pts[j + 1][1] - pts[j][1], pts[j + 1][0] - pts[j][0])
            a = d + (1 if k % 2 else -1) * r.uniform(.25, .55)
            s = r.uniform(.10, .15)
            if inside((p[0] + math.cos(a) * s, p[1] + math.sin(a) * s), .015):
                t.leaf(p, a, s, "willow", .66 + .05 * i, False)
    return t.im


def scale(seed):
    """Cyprys / tuja: wachlarz krótkich łuskowatych pędów ku górze."""
    t = Tile(seed)
    r = t.rng
    for i in range(46):
        q = i / 46
        x = r.uniform(-.32, .32) * (1 - .3 * q)
        p = (.5 + x, .02 + r.uniform(0, .55))
        pts, _ = curve(p, math.pi / 2 - x * 1.6 + r.uniform(-.25, .25), r.uniform(.22, .36), 0, 6)
        pts = [a for a in pts if inside(a, .04)]
        if len(pts) > 1:
            needles(t, pts, .030, .007, .5, .55 + .55 * q, .010)
    return t.im


def tiles():
    return [
        lambda: spray(3, "oval", .20, 7, 6), lambda: spray(11, "oak", .23, 7, 5), lambda: spray(23, "maple", .24, 6, 4),
        lambda: spray(31, "birch", .125, 9, 8, 1.1), lambda: willow(5), lambda: spruce(7), lambda: pine(9),
        lambda: dense(13, "oval", .12, 330, 0, True), lambda: dense(17, "oval", .15, 190, .75, True),
        lambda: dense(19, "oval", .17, 420), lambda: dense(29, "oval", .15, 330, .7), lambda: dense(37, "willow", .2, 900),
        lambda: spray(41, "birch", .21, 6, 5, 1.2), lambda: spray(43, "oak", .27, 6, 4, 1.2, .5), lambda: scale(47),
        lambda: spray(53, "oval", .15, 9, 8, 1.15),
    ]


def make(path=OUT):
    out = np.zeros((TILE * 4, TILE * 4, 4), "u1")
    for i, fn in enumerate(tiles()):
        a = np.asarray(fn().convert("RGBa").resize((TILE, TILE), Image.LANCZOS).convert("RGBA")).copy()
        m = a[..., 3] > 200
        mean = a[..., :3][m].mean(0) if m.any() else [90, 90, 90]
        lum = a[..., :3][m].mean()
        a[..., :3] = np.clip(a[..., :3] * (118 / lum), 0, 255)          # każde pole tak samo jasne
        w = (a[..., 3:4] > 8)
        a[..., :3] = np.where(w, a[..., :3], np.clip(np.asarray(mean) * 118 / lum, 0, 255).astype("u1"))
        y, x = i // 4 * TILE, i % 4 * TILE
        out[y:y + TILE, x:x + TILE] = a
        print(f"{NAMES[i]:14} pokrycie {m.mean():.2f}")
    Image.fromarray(out, "RGBA").save(path, optimize=True)


if __name__ == "__main__":
    make()
