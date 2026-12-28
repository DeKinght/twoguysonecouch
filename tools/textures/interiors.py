"""Tekstury wnętrz domów ze zleceń -> assets/textures/wnetrza/<nazwa>.jpg + <nazwa>_n.jpg i materiały .tres.

    python tools/textures/interiors.py      potem import w Godocie

Wzory są rysowane kodem i łączą się na brzegach. Gdy w nowe_assety/gemini/ leży <nazwa>.png (prompty:
tekstury/02_zlecenia.md), obraz zastępuje rysowany wzór. Siatka z walkin.py ma UV w metrach, a materiał
powtarza teksturę co `size` metrów.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
from prepare import smooth, wrap

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "nowe_assety" / "gemini"
OUT = ROOT / "assets" / "textures" / "wnetrza"
MAT = ROOT / "scenes" / "houses" / "materials" / "zlecenia"
N = 1024
rng = np.random.default_rng(7)


def noise(sx, sy=None, seed=0):
    """Szum bez szwu, 0..1; sx, sy = wielkość plam w pikselach."""
    sy = sy or sx
    w = np.random.default_rng(seed).standard_normal((N, N))
    f = np.fft.rfft2(w)
    fy, fx = np.fft.fftfreq(N)[:, None], np.fft.rfftfreq(N)[None]
    a = np.fft.irfft2(f * np.exp(-2 * np.pi ** 2 * ((fx * sx) ** 2 + (fy * sy) ** 2)), s=(N, N))
    a = (a - a.mean()) / a.std()
    return np.clip(.5 + a * .22, 0, 1)


def fbm(s, seed=0):
    return sum(noise(s / 2 ** i, seed=seed + i) * .5 ** i for i in range(4)) / 1.875


def rgb(h, c):
    return h[..., None] * np.array(c, float)[None, None]


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t


Y, X = np.mgrid[0:N, 0:N] / N


def cells(nx, ny, off=0.0):
    """Siatka komórek (off = przesunięcie co drugiego rzędu): numer komórki i odległość od brzegu w ułamku obrazu."""
    r = np.floor(Y * ny)
    x = X * nx + (r % 2) * off
    c = np.floor(x) % nx
    fx, fy = x % 1, (Y * ny) % 1
    return (c + r * nx).astype(int), np.minimum(np.minimum(fx, 1 - fx) / nx, np.minimum(fy, 1 - fy) / ny)


def per(ids, seed):
    return np.random.default_rng(seed).random(ids.max() + 1)[ids]


def wood(ids, seed, vertical=False):
    """Słoje jak w nowe_assety: szerokie, faliste pociągnięcia pędzla, różne w każdej desce (ids)."""
    if vertical:
        return wood(ids.T, seed).T
    a, b = noise(75, 4.5, seed), noise(150, 13, seed + 1)
    w = ((noise(110, 60, seed + 2) - .5) * 90).astype(int)
    k = np.random.default_rng(seed).integers(0, N, ids.max() + 1)
    yy, xx = (np.mgrid[0:N, 0:N])
    a = a[(yy + w + k[ids]) % N, (xx + k[ids] * 3) % N]
    b = b[(yy + w + k[ids] * 5) % N, (xx + k[ids] * 7) % N]
    return np.clip(.5 + (.62 * (a - .5) + .38 * (b - .5)) * 1.5, 0, 1)


def boards(nx, ny, base, dark, seed, gap=.0016, vary=.16, off=.5):
    ids, e = cells(nx, ny, off)
    g = wood(ids, seed)
    c = mix(rgb(np.ones((N, N)), dark), rgb(np.ones((N, N)), base), g)
    c = c * (1 - vary / 2 + vary * per(ids, seed + 9))[..., None]
    rim = np.clip(1 - np.abs(e - gap * 2.6) / (gap * 1.6), 0, 1)       # jaśniejsza, "przetarta" krawędź deski
    s = np.clip(e / gap, 0, 1)
    return c * (1 + .07 * rim)[..., None] * (.52 + .48 * s)[..., None], .75 * np.clip(e / (gap * 3), 0, 1) + .05 * g


def tiles(nx, ny, cols, grout, seed, off=0.0, gap=.004, gloss=.05, pick=None):
    ids, e = cells(nx, ny, off)
    v = per(ids, seed)
    if pick is not None:
        i = pick(np.floor(X * nx), np.floor(Y * ny)).astype(int)
    else:
        i = (v * len(cols)).astype(int) % len(cols)
    c = np.array(cols, float)[i]
    c = c * (1 - gloss + 2 * gloss * per(ids, seed + 3))[..., None] * (.94 + .12 * fbm(90, seed))[..., None]
    s = np.clip((e - gap * .5) / (gap * .35), 0, 1)
    return mix(rgb(.85 + .3 * fbm(20, seed + 5), grout), c, s), np.clip((e - gap * .4) / (gap * 1.4), 0, 1)


def stamp(draw, size=N):
    """Rysunek (PIL, 2x) z powtórzeniem przez krawędzie: draw(d, ox, oy)."""
    im = Image.new("RGBA", (size * 2, size * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for ox in (-size * 2, 0, size * 2):
        for oy in (-size * 2, 0, size * 2):
            draw(d, ox, oy)
    return np.asarray(im.resize((size, size), Image.LANCZOS), float) / 255


def over(c, img):
    return mix(c, img[..., :3], img[..., 3])


# --- wzory: zwracają (kolor 0..1 sRGB, wysokość 0..1) ---
def tapeta_ona():
    c = rgb(.97 + .05 * fbm(60, 1), (.93, .80, .80))
    r = np.random.default_rng(3)

    def rose(d, x, y, s, a):
        for q in (a, a + 2.4, a + 4.1):     # liście
            lx, ly = x + np.cos(q) * s * 1.35, y + np.sin(q) * s * 1.35
            p = []
            for t in np.linspace(0, 2 * np.pi, 16):
                u, v = np.cos(t) * s * .75, np.sin(t) * s * .32
                p.append((lx + u * np.cos(q) - v * np.sin(q), ly + u * np.sin(q) + v * np.cos(q)))
            d.polygon(p, fill=(132, 150, 118, 255))
            d.line([(x + np.cos(q) * s * .8, y + np.sin(q) * s * .8), (x + np.cos(q) * s * 2, y + np.sin(q) * s * 2)], fill=(104, 124, 94, 255), width=4)
        for i, k in enumerate((1.0, .80, .58, .36, .17)):
            col = [(196, 98, 112), (214, 122, 134), (228, 148, 156), (204, 104, 118), (170, 72, 90)][i]
            for j in range(5):
                q = a + i * .7 + j * 2 * np.pi / 5
                px, py = x + np.cos(q) * s * k * .42, y + np.sin(q) * s * k * .42
                rr = s * k * .62
                d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=col + (255,), outline=(178, 84, 100, 255), width=3)
    P = [(.25, .22, 92, .3), (.75, .72, 92, 1.9), (.77, .20, 54, .9), (.23, .74, 54, 2.7), (.5, .47, 40, 4.0), (.02, .48, 40, 1.0)]

    def draw(d, ox, oy):
        for x, y, s, a in P:
            rose(d, x * 2 * N + ox, y * 2 * N + oy, s, a)
        for i in range(8):
            x, y = (i % 4) * .25 + .125, (i // 4) * .5 + (.02 if i % 2 else .27)
            q = 9
            d.ellipse([x * 2 * N + ox - q, y * 2 * N + oy - q, x * 2 * N + ox + q, y * 2 * N + oy + q], fill=(208, 150, 156, 255))
    im = stamp(draw)
    return over(c, im), .5 + .12 * im[..., 3] + .1 * fbm(6, 4)


def tapeta_on():
    c = rgb(.92 + .14 * fbm(50, 11), (.19, .27, .37))
    f = (X * 4) % 1
    wide = ((f > .08) & (f < .46)).astype(float)
    c = mix(c, rgb(np.ones((N, N)), (.15, .215, .30)), wide * .9)
    for q in (.04, .50):
        c = mix(c, rgb(np.ones((N, N)), (.62, .50, .30)), np.clip(1 - np.abs(f - q) / .009, 0, 1) * .85)
    w = noise(1.4, 26, 12)
    return c * (.92 + .16 * w)[..., None], .5 + .2 * w


def tynk(seed=21):
    h = fbm(14, seed) * .6 + fbm(120, seed + 5) * .4
    return rgb(.93 + .13 * (h - .5), (1, 1, 1)), h * .5


def tynk_zewn():
    a = np.asarray(Image.open(SRC / "sciana_tynk.png").convert("L").resize((N, N), Image.LANCZOS), float) / 255
    a, _, _ = wrap(a)
    b, _, _ = wrap(a.T)
    a = np.asarray(Image.fromarray(b.T.astype("f4")).resize((N, N), Image.LANCZOS), float)
    a /= smooth(a, 170)
    a /= a.mean()
    return rgb(np.clip(.90 + (a - 1) * .8, 0, 1), (1, 1, 1)), np.clip(a * .5, 0, 1)


def beton():
    """Zatarta posadzka: chmury od pacy, drobne kruszywo, blade zacieki i pęknięcia. Bez dużych plam - powtarzałyby się co 2,6 m."""
    a, b = fbm(150, 31), fbm(9, 32)
    trowel = noise(60, 5, seed=36) * .5 + noise(6, 70, seed=37) * .5
    c = rgb(.93 + .16 * (a - .5) + .10 * (b - .5) + .10 * (trowel - .5), (.60, .585, .56))
    # zacieki: poszarpany brzeg z kilku skal szumu, ledwo ciemniejsze niż reszta, z cienką obwódką
    s = noise(80, seed=35) + .35 * (fbm(24, 38) - .5) + .12 * (noise(4, seed=39) - .5)
    wet = np.clip((s - .60) * 7, 0, 1)
    ring = np.exp(-((s - .605) / .012) ** 2)
    c *= (1 - .10 * wet - .05 * ring)[..., None]
    # kruszywo i pory
    grit = noise(1.1, seed=40)
    c *= (1 + .10 * np.clip((grit - .86) * 8, 0, 1) - .22 * np.clip((.13 - grit) * 9, 0, 1))[..., None]

    def crack(d, ox, oy, fill=(52, 48, 46, 200), width=3, shift=0):
        r = np.random.default_rng(8)
        for k in range(3):
            p = r.random(2) * 2 * N
            q = r.random() * 6.3
            pts = [tuple(p + (ox + shift, oy + shift))]
            for i in range(34):
                q += r.normal() * .33
                p = p + np.array((np.cos(q), np.sin(q))) * (10 + 18 * r.random()) + r.normal(size=2) * 5
                pts.append(tuple(p + (ox + shift, oy + shift)))
                if r.random() < .09:                              # odnoga
                    w, o = q + r.choice((-1, 1)) * .9, p.copy()
                    twig = [tuple(o + (ox + shift, oy + shift))]
                    for _ in range(int(r.integers(3, 7))):
                        w += r.normal() * .3
                        o = o + np.array((np.cos(w), np.sin(w))) * 16
                        twig.append(tuple(o + (ox + shift, oy + shift)))
                    d.line(twig, fill=fill, width=max(width - 1, 1))
            d.line(pts, fill=fill, width=width)
    light = stamp(lambda d, x, y: crack(d, x, y, (222, 214, 202, 110), 4, 3))
    im = stamp(crack)
    return over(over(c, light), im), .5 * b + .12 * trowel + .3 - .3 * im[..., 3]


def wykladzina():
    a, b = noise(1.6, seed=41), fbm(70, 42)
    return rgb(.62 + .5 * a + .22 * (b - .5), (.60, .55, .49)), a


def blat():
    a = noise(2.4, seed=51)
    c = rgb(.9 + .2 * fbm(80, 52), (.30, .29, .28))
    for t, col, s in ((.70, (.66, .62, .56), 53), (.74, (.10, .10, .10), 54), (.76, (.80, .78, .74), 55)):
        c = mix(c, rgb(np.ones((N, N)), col), np.clip((noise(3.2, seed=s) - t) * 14, 0, 1))
    return c, a * .06 + .5


def drewno(base, dark, seed):
    """Lite drewno, słoje wzdłuż osi V."""
    g = wood(np.zeros((N, N), int), seed).T
    return mix(rgb(np.ones((N, N)), dark), rgb(np.ones((N, N)), base), g) * (.96 + .08 * fbm(180, seed + 6))[..., None], g * .3 + .3


def farba():
    """Lakier, plastik, malowany metal: prawie gładki, z miękkimi plamami jak malowany ręcznie."""
    h = .75 * fbm(170, 191) + .25 * noise(45, 30, 195)
    return rgb(.91 + .15 * (h - .5), (1, 1, 1)), h


def gingham(c):
    """Kraciasta szmatka na słoiki: biało-kolorowa kratka i widoczny splot."""
    a, b = (np.floor(X * 8) % 2 == 0).astype(float), (np.floor(Y * 8) % 2 == 0).astype(float); k = (a + b) / 2; w = .5 + .5 * np.sin(X * N * .9) * np.sin(Y * N * .9)
    col = np.array((.97, .95, .90)) * (1 - k[..., None]) + np.array(c) * k[..., None]
    return col * (.93 + .10 * w)[..., None], .4 + .4 * w


def patchwork():
    """Azulejos nad blatem: 4 x 4 płytki, wzór w każdej."""
    c, h = tiles(4, 4, [(.93, .91, .85)], (.72, .69, .63), 61, gap=.005)

    def draw(d, ox, oy):
        s = 2 * N / 4
        for i in range(4):
            for j in range(4):
                cx, cy = (i + .5) * s + ox, (j + .5) * s + oy
                blue, sand = (62, 92, 128, 255), (198, 146, 82, 255)
                a, b = (blue, sand) if (i + j) % 2 else (sand, blue)
                for q in range(4):
                    t = q * np.pi / 2 + np.pi / 4
                    p = [(cx + np.cos(t + e) * r * s, cy + np.sin(t + e) * r * s) for e, r in ((0, .52), (.32, .26), (0, .12), (-.32, .26))]
                    d.polygon(p, fill=a)
                    t += np.pi / 4
                    ex, ey, rr = cx + np.cos(t) * .30 * s, cy + np.sin(t) * .30 * s, .055 * s
                    d.ellipse([ex - rr, ey - rr, ex + rr, ey + rr], fill=b)
                d.ellipse([cx - .085 * s, cy - .085 * s, cx + .085 * s, cy + .085 * s], fill=b)
    im = stamp(draw)
    im[..., 3] *= np.clip((h - .5) * 4, 0, 1)
    return over(c, im * np.array([1, 1, 1, .92])), h


def szachownica():
    return tiles(4, 4, [(.86, .82, .74), (.50, .33, .26)], (.55, .51, .46), 71, pick=lambda x, y: (x + y) % 2)


def tkanina():
    """Obicie: gładkie, miękko cieniowane plamy bez widocznego splotu; kolor nadaje materiał."""
    h = fbm(110, 122)
    return rgb(.90 + .16 * (h - .5) + .05 * (noise(7, seed=121) - .5), (1, 1, 1)), .5 * h + .2 * noise(9, seed=126)


def skora():
    """Skóra: gładka, z szerokimi przetarciami; kolor nadaje materiał."""
    h = fbm(130, 133)
    return rgb(.90 + .20 * (h - .5), (1, 1, 1)), .5 * h + .3


def blacha():
    """Szczotkowany metal / lakier z drobnymi rysami, prawie biały."""
    a = noise(120, .8, 141)
    return rgb(.88 + .10 * (a - .5) + .08 * (fbm(200, 142) - .5), (1, 1, 1)), a * .2 + .4


def tapeta_retro():
    """Tapeta babci: brązowo-musztardowe koła z lat siedemdziesiątych, trochę zaplamiona."""
    c = rgb(np.ones((N, N)), (.80, .70, .50))
    for ox, oy in ((0, 0), (.5, .5)):
        x, y = (X * 3 + ox) % 1 - .5, (Y * 3 + oy) % 1 - .5
        r = np.hypot(x, y)
        for lo, hi, col in ((0, .10, (.62, .36, .16)), (.15, .22, (.74, .50, .18)), (.27, .33, (.50, .34, .20))):
            c = mix(c, rgb(np.ones((N, N)), col), np.clip(np.minimum(r - lo, hi - r) * 160 + .5, 0, 1) * (.85 if lo else 1))
    h = noise(3, seed=151)
    c = c * (.92 + .12 * fbm(170, 152))[..., None] * (.97 + .06 * h)[..., None]
    return mix(c, rgb(np.ones((N, N)), (.62, .52, .36)), np.clip((fbm(130, 156) - .60) * 3, 0, .35)), h * .3 + .4


def tapeta_adamaszek():
    """Adamaszek ze starego dworu: palmety z listków, a w środku każdej uśmiecha się czaszka. Kolor daje materiał."""
    from PIL import ImageDraw, ImageFilter
    n = 2048; im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im)
    def at(cx, cy, pts, v=255, s=1):
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.polygon([(cx + ox + s * x, cy + oy + y) for x, y in pts], fill=v)
    def petal(a, l, w, r0=0.0, bend=.0, m=14):
        P = []
        for sg in (1, -1):
            for i in range(m + 1):
                t = i / m if sg > 0 else 1 - i / m; q = a + bend * t; P.append((math.sin(q) * (r0 + l * t) + math.cos(q) * sg * w * math.sin(math.pi * t ** .8), -math.cos(q) * (r0 + l * t) + math.sin(q) * sg * w * math.sin(math.pi * t ** .8)))
        return P
    for k, (cx, cy) in enumerate(((512, 512), (1536, 512), (1024, 1536), (0, 1536))):
        for s_ in (-1, 1):
            for a, l, w, r0, b in ((.42, 300, 40, 150, .5), (.95, 280, 38, 160, .5), (1.5, 240, 34, 165, .55), (2.05, 250, 34, 150, .45), (2.6, 330, 36, 130, .25)):
                at(cx, cy, petal(a, l, w, r0, b), 255, s_)
                at(cx, cy, petal(a + .06, l * .62, w * .34, r0 + 40, b), 0, s_)
            at(cx, cy, petal(.16, 190, 26, 250, .9), 255, s_); at(cx, cy, petal(2.95, 210, 24, 330, -.5), 255, s_)
        at(cx, cy, petal(0, 330, 52, 160)); at(cx, cy, petal(0, 190, 20, 210), 0)
        E = lambda x, y, rx, ry, v: [d.ellipse([cx + ox + x - rx, cy + oy + y - ry, cx + ox + x + rx, cy + oy + y + ry], fill=v) for ox in (-n, 0, n) for oy in (-n, 0, n)]
        E(0, -30, 118, 112, 255); E(0, 62, 74, 56, 255)
        for s_ in (-1, 1):
            E(s_ * 46, -22, 31, 34, 0); E(s_ * 30, 74, 5, 26, 0); E(s_ * 10, 80, 5, 28, 0)
        at(cx, cy, [(0, 12), (-16, 42), (16, 42)], 0)
    for cx, cy in ((0, 512), (1024, 512), (512, 1536), (1536, 1536)):
        for i in range(4):
            at(cx, cy + 90, petal(math.pi / 2 * i, 120 if i % 2 == 0 else 74, 22, 26)); at(cx, cy + 90, petal(math.pi / 2 * (i + .5), 60, 9, 34))
        at(cx, cy + 90, petal(0, 12, 14, -6)); at(cx, cy + 90, petal(math.pi, 12, 14, -6))
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.6)).resize((N, N), Image.LANCZOS), float) / 255; w = fbm(40, 191); k = np.clip(a - .12 * (w > .62) * a, 0, 1)
    v = .74 + .26 * k; c = np.stack([v, v, v], -1) * (.92 + .12 * noise(4, seed=192))[..., None] * (.94 + .10 * fbm(180, 193))[..., None]
    return c, k * .8 + noise(3, seed=194) * .12


def linoleum():
    """Stare linoleum w kuchni: beżowe romby, wytarte przejścia."""
    a, b = (X * 8 + Y * 8) % 1, (X * 8 - Y * 8) % 1
    e = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b))
    k = ((np.floor(X * 8 + Y * 8) + np.floor(X * 8 - Y * 8)) % 2)
    c = mix(rgb(np.ones((N, N)), (.74, .66, .50)), rgb(np.ones((N, N)), (.52, .58, .46)), k)
    c = mix(rgb(np.ones((N, N)), (.40, .34, .26)), c, np.clip(e * 22, 0, 1))
    w = fbm(200, 161)
    return mix(c * (.92 + .12 * noise(4, seed=165))[..., None], rgb(np.ones((N, N)), (.66, .60, .50)), np.clip((w - .5) * 3, 0, .6)), w * .2 + np.clip(e * 12, 0, .3)


def marmur(joint=False):
    """Biały marmur w wielkich płytach: miękkie szare i złote żyły, malowane szerokim pędzlem."""
    w = fbm(260, 201) * 2.2 + fbm(120, 202) * .7
    c = rgb(.95 + .08 * (fbm(200, 203) - .5), (1, .985, .96))
    for f, ph, col, k, w0 in ((2, 0, (.70, .69, .71), .75, .10), (3, .37, (.84, .70, .50), .55, .045), (5, .7, (.80, .79, .81), .5, .06)):
        v = np.abs(((X + Y) * f + w * 1.6 + ph) % 1 - .5) * 2
        c = mix(c, rgb(np.ones((N, N)), col), np.clip(1 - v / w0, 0, 1) * k * np.clip(fbm(90, 205 + f) * 2.4 - .7, 0, 1))
    if not joint:
        return c, np.full((N, N), .5)
    _, e = cells(2, 2)
    return c * (.74 + .26 * np.clip(e / .0022, 0, 1))[..., None], .7 * np.clip(e / .004, 0, 1)


def mozaika():
    """Mozaika basenowa: drobne kwadraty w kilku odcieniach turkusu."""
    return tiles(12, 12, [(.36, .74, .80), (.44, .80, .84), (.30, .66, .76), (.56, .86, .87), (.36, .72, .79)], (.80, .90, .90), 211, gap=.009, gloss=.04)


def lastryko():
    """Lastryko na klatce schodowej: jasna masa z okruchami kamienia w kilku kolorach."""
    c = rgb(.95 + .10 * fbm(120, 231), (.80, .76, .69))

    def chips(d, ox, oy):
        r = np.random.default_rng(232)
        for i in range(1500):
            x, y, s = r.random() * 2 * N, r.random() * 2 * N, 5 + 24 * r.random() ** 2.2
            k = 5 + int(r.random() * 3)
            a0 = r.random() * 6.3
            p = [(ox + x + np.cos(a0 + 6.283 * j / k) * s * (.65 + .5 * r.random()), oy + y + np.sin(a0 + 6.283 * j / k) * s * (.5 + .4 * r.random())) for j in range(k)]
            d.polygon(p, fill=[(120, 104, 92), (238, 230, 214), (168, 92, 70), (92, 96, 92), (206, 178, 138), (222, 214, 200)][int(r.random() * 6)] + (255,))
    im = stamp(chips)
    return over(c, im), np.full((N, N), .5)


def boazeria():
    """Sosnowa boazeria: pionowe deseczki z głębokim rowkiem."""
    nx = 10
    fx = X * nx % 1
    ids = np.floor(X * nx).astype(int)
    g = wood(ids, 301, True)
    e = np.minimum(fx, 1 - fx)
    c = mix(rgb(np.ones((N, N)), (.68, .40, .20)), rgb(np.ones((N, N)), (.88, .60, .34)), g) * (.90 + .2 * per(ids, 303))[..., None]
    c = c * (1 + .10 * np.clip(1 - np.abs(e - .13) / .06, 0, 1))[..., None] * (.40 + .60 * np.clip(e / .07, 0, 1))[..., None]
    return c, .9 * np.clip(e / .11, 0, 1) + .05 * g


def tapeta_prl():
    """Tapeta z lat 70.: rzędy zaokrąglonych fal i kół w brązach i pomarańczu."""
    n = 3
    fx, fy = X * n % 1, Y * n % 1
    c = np.broadcast_to(np.array([.93, .80, .56]), (N, N, 3)).copy()
    for ox, oy in ((.5, .5), (0, 0), (1, 0), (0, 1), (1, 1)):
        r = np.maximum(np.abs(fx - ox), np.abs(fy - oy)) * .35 + np.hypot(fx - ox, fy - oy) * .65
        for q, col in ((.40, (.55, .30, .16)), (.335, (.89, .52, .20)), (.245, (.95, .86, .66)), (.165, (.55, .30, .16)), (.10, (.89, .52, .20))):
            a = np.clip((q - r) * 160, 0, 1)[..., None]
            c = c * (1 - a) + np.array(col) * a
    return c * (.965 + .07 * noise(6, 6, 305))[..., None], .3 * noise(40, 40, 307)


def jodelka():
    """Stary parkiet w jodełkę: klepki 1 x 6, słoje w dwóch kierunkach."""
    n, q = 24, 6                               # kratka i długość klepki w kratkach
    gx, gy = np.floor(X * n).astype(int), np.floor(Y * n).astype(int)
    k = (gx - gy) % (2 * q)
    hor = k < q                                # klepka pozioma zaczyna się w kolumnie gx - k
    a, b = np.where(hor, (gx - k) % n, gx), np.where(hor, gy, (gy - (2 * q - 1 - k)) % n)
    ids = a * n + b + np.where(hor, 0, n * n)
    fx, fy = X * n % 1, Y * n % 1
    k2 = 2 * q - 1 - k                         # położenie w klepce pionowej
    along = np.where(hor, np.minimum(k + fx, q - k - fx), np.minimum(k2 + fy, q - k2 - fy))
    across = np.where(hor, np.minimum(fy, 1 - fy), np.minimum(fx, 1 - fx))
    e = np.minimum(along, across)
    g = np.where(hor, wood(np.where(hor, ids, 0), 241), wood(np.where(hor, 0, ids), 243, True))
    c = mix(rgb(np.ones((N, N)), (.50, .30, .16)), rgb(np.ones((N, N)), (.72, .46, .26)), g) * (.86 + .28 * per(ids, 245))[..., None]
    c = c * (1 + .08 * np.clip(1 - np.abs(e - .13) / .07, 0, 1))[..., None] * (.55 + .45 * np.clip(e / .055, 0, 1))[..., None]
    return c, .75 * np.clip(e / .12, 0, 1) + .05 * g


# nazwa: (rozmiar w metrach, wzór, wypukłość, szorstkość)
# --- rzeczy z nocnych włamań (tools/furniture/heist.py): jasne, kolor nadaje materiał ---
def _uv(nx, ny):
    y, x = np.mgrid[0:N, 0:N] / N
    return x * nx, y * ny


def dzianina(nx=14, ny=18):
    """Prawe oczka: kolumny warkoczyków w kształcie V."""
    x, y = _uv(nx, ny); s = np.abs(x % 1 - .5) * 2; k = (y - .62 * s) % 1
    h = (np.sin(np.pi * np.clip(s * .94 + .05, 0, 1)) ** .55) * (np.sin(np.pi * k) ** .45)
    f = .5 + .5 * np.sin(TAU_ * (k * 3 + s * 2)); h = h * (.93 + .07 * f); g = .42 + .58 * h + .05 * (noise(5, 5, 501) - .5)
    return np.repeat(g[..., None], 3, 2) * np.array([1, .985, .965]), h


def sciagacz(nx=10, ny=20):
    """Ściągacz: wypukłe prążki z oczek."""
    x, y = _uv(nx, ny); r = np.sin(np.pi * (x % 1)); s = np.abs(x % 1 - .5) * 2; k = (y - .5 * s) % 1
    h = r ** .8 * (.72 + .28 * np.sin(np.pi * k) ** .5); g = .34 + .66 * h
    return np.repeat(g[..., None], 3, 2) * np.array([1, .985, .965]), h


def juta(n=34):
    """Rzadki splot płócienny z nierównych nitek."""
    x, y = _uv(n, n); x = x + .22 * (noise(9, 9, 511) - .5) * 2; y = y + .22 * (noise(9, 9, 512) - .5) * 2
    a = np.sin(np.pi * (x % 1)) ** .6; b = np.sin(np.pi * (y % 1)) ** .6; up = (np.floor(x) + np.floor(y)) % 2
    h = np.where(up > 0, a * (.62 + .38 * np.sin(np.pi * (y % 1))), b * (.62 + .38 * np.sin(np.pi * (x % 1)))); g = .46 + .50 * h + .16 * (noise(60, 4, 513) - .5) + .16 * (noise(4, 60, 514) - .5)
    return np.clip(np.repeat(g[..., None], 3, 2), 0, 1) * np.array([1, .97, .92]), h


def baranek(seed=521):
    """Kudełki: sztuczny baranek."""
    r = np.random.default_rng(seed); h = np.zeros((N, N)); yy, xx = np.mgrid[0:N, 0:N]
    for i in range(520):
        cx, cy, q = r.uniform(0, N), r.uniform(0, N), r.uniform(26, 44); R = int(q) + 2; X = (np.arange(-R, R) + int(cx)) % N; Y = (np.arange(-R, R) + int(cy)) % N
        dx, dy = np.meshgrid(np.arange(-R, R), np.arange(-R, R)); d = np.hypot(dx, dy) / q; a = np.arctan2(dy, dx); v = np.clip(1 - d, 0, 1) ** .5 * (.80 + .20 * np.sin(d * 11 + a + i)); h[np.ix_(Y, X)] = np.maximum(h[np.ix_(Y, X)], v)
    g = .58 + .42 * h; return np.repeat(g[..., None], 3, 2) * np.array([1, .98, .94]), h


def skret(n=4):
    """Lina: skręcone pasma z włóknami (u = wzdłuż, v = dookoła)."""
    x, y = _uv(n, 3); k = (x + y) % 1; h = np.sin(np.pi * k) ** .6; f = .5 + .5 * np.sin(TAU_ * ((x * .35 - y) * 7)); g = .40 + .56 * h * (.86 + .14 * f) + .08 * (noise(40, 40, 531) - .5)
    return np.repeat(g[..., None], 3, 2) * np.array([1, .97, .90]), h * (.9 + .1 * f)


def pikowana():
    """Patchwork 4 x 4 po babci: kratki, groszki, kwiatki, paski; przeszycia i puch."""
    cols = [(.93, .52, .52), (.98, .90, .74), (.48, .68, .72), (.96, .74, .36), (.66, .74, .50), (.80, .58, .74)]; im = Image.new("RGB", (N, N)); d = ImageDraw.Draw(im); q = N // 4; r = np.random.default_rng(541)
    t = lambda c: tuple(int(255 * v) for v in c); lit = lambda c, k: tuple(min(1, v + (1 - v) * k) for v in c); dark = lambda c, k: tuple(v * k for v in c)
    for j in range(4):
        for i in range(4):
            c = cols[(i * 2 + j * 3 + (i * j) % 2) % 6]; x, y = i * q, j * q; d.rectangle([x, y, x + q, y + q], fill=t(c)); m = (i + j * 2 + j // 2) % 5
            if m == 0:
                [d.ellipse([x + a * 52 + (b % 2) * 26 - 9, y + b * 43 + 21 - 9, x + a * 52 + (b % 2) * 26 + 9, y + b * 43 + 21 + 9], fill=t(lit(c, .7))) for a in range(6) for b in range(6)]; d.rectangle([x + q, y, x + q + 12, y + q], fill=0)
            elif m == 1:
                for a in range(0, q, 64):
                    d.rectangle([x + a, y, x + a + 24, y + q], fill=t(lit(c, .45)))
            elif m == 2:
                for a in range(3):
                    for b in range(3):
                        u, v = x + 44 + a * 84, y + 44 + b * 84
                        for k in range(5):
                            e = TAU_ * k / 5 + a; d.ellipse([u + 15 * np.cos(e) - 11, v + 15 * np.sin(e) - 11, u + 15 * np.cos(e) + 11, v + 15 * np.sin(e) + 11], fill=t(lit(c, .75)))
                        d.ellipse([u - 8, v - 8, u + 8, v + 8], fill=t(dark(c, .7)))
            elif m == 3:
                for a in range(0, q, 64):
                    d.rectangle([x + a, y, x + a + 20, y + q], fill=t(dark(c, .84)))
                for a in range(0, q, 64):
                    d.rectangle([x, y + a, x + q, y + a + 20], fill=t(lit(c, .4)))
    c = np.asarray(im, float) / 255; x, y = _uv(4, 4); u, v = x % 1, y % 1; e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)); h = np.clip(e / .22, 0, 1) ** .5; h = h * (.93 + .07 * noise(24, 24, 542))
    st = (np.abs(e - .065) < .010) & (((np.where(np.minimum(u, 1 - u) < np.minimum(v, 1 - v), v, u) * 14) % 1) < .6); c = c * (.62 + .38 * h)[..., None]; c[st] = (.99, .96, .88); return c, h - st * .05


def kokos():
    """Włosie maty kokosowej."""
    r = np.random.default_rng(551); im = Image.new("L", (N, N), 70); d = ImageDraw.Draw(im)
    for i in range(9000):
        x, y, a = r.uniform(0, N), r.uniform(0, N), r.uniform(0, TAU_); l = r.uniform(9, 20); c = int(r.uniform(90, 255))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -30 < x + ox < N + 30 and -30 < y + oy < N + 30:
                    d.line([x + ox, y + oy, x + ox + l * np.cos(a), y + oy + l * np.sin(a)], fill=c, width=4)
    h = np.asarray(im, float) / 255; g = .45 + .55 * h; return np.repeat(g[..., None], 3, 2) * np.array([1, .96, .90]), h


TAU_ = 2 * np.pi
HEIST = {"dzianina": (.13, dzianina, 1.5, .95), "sciagacz": (.13, sciagacz, 1.5, .95), "juta": (.16, juta, 1.2, .95), "baranek": (.14, baranek, 1.6, 1.0), "skret": (.08, skret, 1.4, .9), "pikowana": (.72, pikowana, 2.4, .95), "kokos": (.22, kokos, 1.0, 1.0)}


TEX = {
    "podloga_parkiet": (2.0, lambda: boards(2, 12, (.70, .43, .24), (.58, .33, .17), 81), .6, .7),
    "podloga_panele": (2.2, lambda: boards(2, 10, (.86, .67, .45), (.76, .56, .35), 85), .5, .75),
    "podloga_stara": (1.8, lambda: boards(1, 9, (.60, .40, .24), (.47, .29, .16), 88, .0032, .22), 1.0, .85),
    "plytki_szachownica": (1.6, szachownica, .7, .5),
    "plytki_metro": (.9, lambda: tiles(3, 9, [(.93, .93, .91)], (.70, .69, .66), 91, .5, .006, .02), .7, .45),
    "plytki_szare": (1.8, lambda: tiles(3, 3, [(.62, .62, .61), (.58, .58, .575)], (.40, .40, .39), 95, 0, .0035, .05), .6, .6),
    "plytki_wzor": (.6, patchwork, .7, .5),
    "krata_czerwona": (.16, lambda: gingham((.80, .20, .17)), .25, .95),
    "krata_niebieska": (.16, lambda: gingham((.20, .36, .62)), .25, .95),
    "tapeta_ona": (1.1, tapeta_ona, .35, .9),
    "tapeta_retro": (1.2, tapeta_retro, .35, .92),
    "tapeta_adamaszek": (1.25, tapeta_adamaszek, .30, .88),
    "linoleum": (1.6, linoleum, .4, .7),
    "tapeta_on": (.9, tapeta_on, .35, .85),
    "tynk_gladki": (2.4, tynk, .30, .92),
    "tynk_zewn": (3.2, tynk_zewn, .9, .95),
    "beton_garaz": (2.6, beton, .5, .85),
    "wykladzina": (.9, wykladzina, 1.0, 1.0),
    "blat_kamien": (1.0, blat, .1, .55),
    "tkanina": (1.1, tkanina, .25, .97),
    "skora": (1.1, skora, .3, .72),
    "farba": (.9, farba, .12, .75),
    "marmur": (1.6, marmur, .1, .45),
    "podloga_marmur": (2.4, lambda: marmur(True), .35, .45),
    "mozaika": (.96, mozaika, .5, .4),
    "taras": (1.68, lambda: boards(1, 12, (.72, .52, .36), (.58, .40, .27), 221, .0040, .12), 1.0, .85),
    "lastryko": (1.2, lastryko, .1, .6),
    "jodelka": (2.16, jodelka, .6, .7),
    "boazeria": (1.0, boazeria, .9, .75),
    "tapeta_prl": (1.05, tapeta_prl, .3, .92),
    "blacha": (1.0, blacha, .1, .7),
    "drewno_jasne": (1.0, lambda: drewno((.86, .58, .32), (.74, .45, .22), 101), .3, .8),
    "drewno_ciemne": (1.0, lambda: drewno((.52, .32, .19), (.40, .23, .13), 105), .3, .8),
}
# materiał: (tekstura albo None, kolor, szorstkość albo None, metaliczność)
def _kasyno(name):
    return lambda: getattr(__import__("kasyno_wnetrze"), name)()


TEX |= {"dywan_kasyno": (2.4, _kasyno("dywan_kasyno"), .4, 1.0), "dywan_salon": (1.7, _kasyno("dywan_salon"), .4, 1.0),
        "tapeta_kasyno": (1.5, _kasyno("tapeta_kasyno"), .35, .85), "tapeta_salon": (1.5, _kasyno("tapeta_salon"), .35, .85),
        "drewno_gladkie": (1.3, _kasyno("drewno_gladkie"), .25, .72), "drewno_poziom": (1.3, _kasyno("drewno_poziom"), .25, .72),
        "cegla": (2.1, _kasyno("cegla"), 1.0, .95), "tynk_stary": (2.6, _kasyno("tynk_stary"), .7, .95), "beton_gladki": (3.2, _kasyno("beton_gladki"), .6, .92)}
TEX |= HEIST
MATS = {k: (k, (1, 1, 1), None, 0) for k in TEX if not k.startswith("tynk") or k == "tynk_stary"}
MATS |= {
    "sciana_krem": ("tynk_gladki", (.95, .90, .80), None, 0), "sciana_biala": ("tynk_gladki", (.96, .95, .92), None, 0),
    "sciana_roz": ("tynk_gladki", (.93, .76, .74), None, 0), "sciana_granat": ("tynk_gladki", (.30, .42, .55), None, 0),
    "sciana_mieta": ("tynk_gladki", (.72, .85, .78), None, 0), "sciana_morela": ("tynk_gladki", (.96, .80, .64), None, 0),
    "sciana_zielen": ("tynk_gladki", (.60, .68, .56), None, 0), "sufit": ("tynk_gladki", (.97, .96, .94), None, 0),
    "elewacja_roz": ("tynk_zewn", (.95, .72, .70), None, 0), "elewacja_granat": ("tynk_zewn", (.36, .48, .62), None, 0),
    "mahon_kasyno": ("drewno_gladkie", (.42, .235, .150), .68, 0), "mahon_belka": ("drewno_poziom", (.42, .235, .150), .68, 0), "mahon_plycina": ("drewno_gladkie", (.52, .305, .195), .68, 0), "zloto_kasyno": ("farba", (.86, .62, .29), .5, 0), "sufit_kasyno": ("tynk_gladki", (.90, .80, .63), None, 0),
    "tynk_spod": ("tynk_stary", (.66, .62, .58), None, 0), "cegla_luzna": ("tynk_gladki", (.50, .335, .275), .95, 0),
    "kas_rura": ("farba", (.52, .30, .20), .6, 0), "kas_cynk": ("farba", (.58, .60, .60), .55, 0),
    "elewacja_bordo": ("tynk_zewn", (.62, .23, .23), None, 0), "elewacja_zloto": ("tynk_zewn", (.95, .70, .34), None, 0),
    "elewacja_biala": ("tynk_zewn", (.97, .96, .93), None, 0), "elewacja_krem": ("tynk_zewn", (.90, .82, .66), None, 0),
    "stolarka_biala": ("farba", (.93, .9, .84), .75, 0), "listwa_biala": ("farba", (.95, .92, .86), .75, 0),
    "front_kremowy": ("farba", (.93, .85, .68), .75, 0), "front_granat": ("farba", (.27, .38, .47), .75, 0),
    "ceramika": ("farba", (.99, .95, .88), .5, 0), "chrom": ("farba", (.8, .76, .71), .65, 0),
    "stal": ("farba", (.66, .63, .6), .75, 0), "czarny": ("farba", (.2, .175, .165), .8, 0),
    "grzejnik": ("farba", (.95, .92, .86), .75, 0), "tasma": ("farba", (.95, .74, .22), .8, 0),
    # meble (tools/furniture/build.py)
    "tk_roz": ("tkanina", (0.9, 0.56, 0.52), None, 0), "tk_granat": ("tkanina", (0.27, 0.36, 0.5), None, 0),
    "tk_krem": ("tkanina", (0.98, 0.83, 0.62), None, 0), "tk_zielen": ("tkanina", (0.42, 0.55, 0.34), None, 0),
    "tk_szary": ("tkanina", (0.62, 0.58, 0.56), None, 0), "tk_musztarda": ("tkanina", (0.92, 0.65, 0.24), None, 0),
    "tk_bordo": ("tkanina", (0.6, 0.23, 0.2), None, 0), "tk_biel": ("tkanina", (0.99, 0.95, 0.87), None, 0),
    "sk_czarna": ("skora", (.31, .22, .24), None, 0), "sk_braz": ("skora", (.68, .36, .17), None, 0),
    "bl_mieta": ("farba", (.55, .8, .72), .65, 0), "bl_biala": ("farba", (.97, .94, .89), .65, 0),
    "bl_czarna": ("farba", (.24, .215, .205), .75, 0), "bl_czerwona": ("farba", (.8, .27, .17), .65, 0),
    "bl_niebieska": ("farba", (.27, .47, .7), .65, 0), "zloto": ("farba", (.93, .68, .3), .65, 0),
    "drewno_biale": ("farba", (.96, .91, .82), .8, 0), "drewno_mahon": ("drewno_ciemne", (1.12, .74, .58), .75, 0),
    "ekran": (None, (.22, .23, .29), .3, 0), "papier": ("farba", (.97, .92, .8), .95, 0),
    "sluz": (None, (.42, .82, .26), .12, 0), "satyna": ("tkanina", (.97, .88, .84), .55, 0), "kamien": ("tynk_gladki", (.74, .73, .72), None, 0), "wosk": ("farba", (.98, .93, .80), .5, 0), "rdza": ("tkanina", (.62, .34, .18), None, 0), "lod": (None, (.66, .88, .97), .10, 0), "szron": ("tkanina", (.84, .93, .98), None, 0), "mieso": ("tkanina", (.80, .38, .35), None, 0), "futro": ("tkanina", (.60, .38, .22), None, 0), "pistacja": ("tkanina", (.70, .86, .50), None, 0), "czekolada": ("tkanina", (.40, .24, .16), None, 0), "bl_blekit": ("blacha", (.62, .82, .92), None, 0), "sznur": ("tkanina", (.78, .62, .38), None, 0), "tk_oliwka": ("tkanina", (.50, .52, .30), None, 0),
    "karton": ("farba", (.86, .61, .34), .95, 0), "woda": (None, (.25, .60, .72), .08, 0),
    "skora_twarz": ("farba", (.95, .72, .56), .85, 0), "zolty": ("farba", (.96, .74, .22), .75, 0), "pomarancz": ("farba", (.94, .5, .18), .75, 0),
    "sciana_pudr": ("tynk_gladki", (.95, .80, .77), None, 0), "bl_roz": ("farba", (.96, .56, .62), .65, 0),
    "tk_pudr": ("tkanina", (.97, .74, .70), None, 0), "tk_lila": ("tkanina", (.72, .62, .82), None, 0),
    "gips": ("farba", (.98, .95, .90), .9, 0), "rattan": ("farba", (.86, .66, .42), .85, 0),
    "front_bialy": ("farba", (.96, .94, .90), .7, 0), "rama_czarna": ("farba", (.23, .22, .22), .7, 0),
    "wykladzina_jasna": ("wykladzina", (1.95, 1.75, 1.62), None, 0),
    "blat_marmur": ("marmur", (1, 1, 1), None, 0),
    "lamperia": ("farba", (.44, .60, .50), .6, 0), "lamperia_pas": ("farba", (.24, .36, .30), .7, 0),
    "kafle_piec": ("farba", (.33, .55, .46), .5, 0), "sk_bordo": ("skora", (.62, .22, .20), None, 0),
    "zeliwo": ("farba", (.30, .29, .30), .75, 0), "morze": ("farba", (.46, .68, .72), .75, 0), "lad": ("farba", (.88, .72, .42), .8, 0),
    "lamperia_blok": ("farba", (.42, .56, .66), .6, 0), "pas_blok": ("farba", (.24, .33, .42), .7, 0),
    "laminat": ("drewno_jasne", (.86, .80, .74), .55, 0), "polysk": ("drewno_ciemne", (1.30, .98, .74), .42, 0),
    "fortepian": ("farba", (.13, .12, .13), .32, 0), "tk_braz": ("tkanina", (.60, .38, .22), None, 0), "tk_pomarancz": ("tkanina", (.93, .52, .22), None, 0),
    "sciana_grafit": ("tynk_gladki", (.34, .36, .38), None, 0), "sciana_miod": ("tynk_gladki", (.94, .74, .36), None, 0),
    "sciana_czarna": ("tynk_gladki", (.13, .12, .16), None, 0), "sciana_sliwka": ("tynk_gladki", (.34, .16, .36), None, 0), "adamaszek_sliwka": ("tapeta_adamaszek", (.46, .21, .44), None, 0), "adamaszek_zielen": ("tapeta_adamaszek", (.42, .54, .38), None, 0), "adamaszek_granat": ("tapeta_adamaszek", (.25, .37, .50), None, 0), "adamaszek_bordo": ("tapeta_adamaszek", (.58, .22, .20), None, 0), "tk_fiolet": ("tkanina", (.42, .20, .52), None, 0),
    "guma": ("farba", (.22, .2, .19), .95, 0),
    "futro_tygrys": ("tkanina", (.96, .52, .16), .95, 0), "futro_pasy": ("tkanina", (.20, .15, .14), .95, 0), "mamut": ("tkanina", (.86, .54, .33), .95, 0), "mamut_ciemny": ("tkanina", (.64, .37, .24), .95, 0), "mamut_jasny": ("tkanina", (1.0, .72, .46), .95, 0), "mamut_roz": ("farba", (.93, .60, .52), .9, 0), "kosc": ("farba", (.97, .92, .78), .5, 0), "piasek": ("farba", (.95, .80, .52), .95, 0), "tasma_srebrna": ("farba", (.70, .73, .76), .42, 0),
    "szynka": ("farba", (.80, .36, .27), .45, 0), "szynka_dymiona": ("farba", (.62, .27, .15), .45, 0), "salami": ("farba", (.80, .68, .60), .85, 0),
    "panel_lod": ("farba", (.86, .95, 1.0), .55, 0), "epoksyd": ("farba", (.56, .66, .72), .35, 0), "sufit_hala": ("farba", (.84, .90, .94), .8, 0),
    "ryba_grzbiet": ("farba", (.20, .32, .46), .35, 0), "ryba_bok": ("farba", (.52, .66, .74), .32, 0), "ryba_brzuch": ("farba", (.90, .93, .92), .35, 0),
}


def save_mats():
    MAT.mkdir(parents=True, exist_ok=True)
    for name, (tex, c, rough, metal) in MATS.items():
        r = rough if rough is not None else TEX[tex][3]
        ext = body = ""
        if tex:
            base = f"res://assets/textures/wnetrza/{tex}"
            ext = f'[ext_resource type="Texture2D" path="{base}.jpg" id="1"]\n[ext_resource type="Texture2D" path="{base}_n.png" id="2"]\n\n'
            k = 1 / TEX[tex][0]
            body = f'albedo_texture = ExtResource("1")\nnormal_enabled = true\nnormal_texture = ExtResource("2")\nuv1_scale = Vector3({k:.5g}, {k:.5g}, 1)\ntexture_filter = 5\n'
        (MAT / f"{name}.tres").write_text(
            f'[gd_resource type="StandardMaterial3D" format=3]\n\n{ext}[resource]\nresource_name = "{name}"\nalbedo_color = Color({c[0]}, {c[1]}, {c[2]}, 1)\n'
            f'roughness = {r}\nmetallic = {metal}\n{body}', encoding="utf8", newline="\n")


    # materiały specjalne
    head = '[gd_resource type="StandardMaterial3D" format=3]\n\n'
    sp = {"szyba": "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.72, 0.84, 0.90, 0.16)\nroughness = 0.04\nmetallic_specular = 0.8\n",
          "neon": "albedo_color = Color(1, 0.62, 0.72, 1)\nemission_enabled = true\nemission = Color(1, 0.15, 0.40, 1)\nemission_energy_multiplier = 1.2\n",
          "neon_cyjan": "albedo_color = Color(0.60, 0.95, 1, 1)\nemission_enabled = true\nemission = Color(0.10, 0.65, 1, 1)\nemission_energy_multiplier = 1.2\n",
          "neon_fiolet": "albedo_color = Color(0.80, 0.66, 1, 1)\nemission_enabled = true\nemission = Color(0.45, 0.16, 1, 1)\nemission_energy_multiplier = 1.2\n",
          "neon_zolty": "albedo_color = Color(1, 0.90, 0.55, 1)\nemission_enabled = true\nemission = Color(1, 0.62, 0.08, 1)\nemission_energy_multiplier = 1.2\n",
          "lod": "transparency = 1\nalbedo_color = Color(0.66, 0.88, 0.97, 0.45)\nroughness = 0.06\nmetallic_specular = 0.9\n",
          "piwo": "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.86, 0.58, 0.16, 0.42)\nroughness = 0.03\nmetallic_specular = 0.9\n",
          "kaluza": "transparency = 1\nalbedo_color = Color(0.30, 0.36, 0.40, 0.40)\nroughness = 0.02\nmetallic_specular = 0.9\n",
          "swiatlo": "albedo_color = Color(1, 0.97, 0.90, 1)\nemission_enabled = true\nemission = Color(1, 0.90, 0.74, 1)\nemission_energy_multiplier = 1.8\n",
          "klosz": "albedo_color = Color(1, 0.93, 0.80, 1)\nemission_enabled = true\nemission = Color(1, 0.82, 0.58, 1)\nemission_energy_multiplier = 1.8\n",
          "abazur": "cull_mode = 2\nalbedo_color = Color(0.90, 0.80, 0.64, 1)\nroughness = 0.9\nemission_enabled = true\nemission = Color(0.85, 0.55, 0.28, 1)\nemission_energy_multiplier = 0.35\n",
          "lustro": "albedo_color = Color(0.62, 0.70, 0.74, 1)\nroughness = 0.08\nmetallic = 0.35\n",
          "slad_po_obrazie": "transparency = 1\nalbedo_color = Color(1, 0.99, 0.95, 0.30)\nroughness = 0.9\n"}
    sp["sluz_ogien"] = "albedo_color = Color(0.62, 1, 0.42, 1)\nemission_enabled = true\nemission = Color(0.22, 1, 0.10, 1)\nemission_energy_multiplier = 1.3\n"
    sp["bryla_lodu"] = "transparency = 1\nalbedo_color = Color(0.62, 0.86, 0.97, 0.20)\nroughness = 0.05\nmetallic_specular = 0.9\nrim_enabled = true\nrim = 0.6\n"; sp["folia_stretch"] = "transparency = 1\nalbedo_color = Color(0.86, 0.94, 1, 0.14)\nroughness = 0.12\nmetallic_specular = 0.9\n"
    for name, body in sp.items():
        (MAT / f"{name}.tres").write_text(head + f'[resource]\nresource_name = "{name}"\n' + body, encoding="utf8", newline="\n")
    for name in ATLASES:
        (MAT / f"{name}.tres").write_text(head.replace("format", "load_steps=2 format") + f'[ext_resource type="Texture2D" path="res://assets/textures/wnetrza/{name}.png" id="1"]\n\n'
            f'[resource]\nresource_name = "{name}"\ntransparency = 2\nalpha_scissor_threshold = 0.5\nalbedo_texture = ExtResource("1")\nroughness = 0.8\n', encoding="utf8", newline="\n")


# powierzchnie, które mają dziś sam kolor: gdy obraz pojawi się w SRC, podane materiały biorą go z zachowaniem koloru (tekstury/03_nowe.md, grupa A)
OPTIONAL = {"tasma_srebrna": (.3, .4, .42, ("tasma_srebrna",)), "piasek": (.5, .5, .95, ("piasek",)), "lod_sciana": (2.4, .4, .5, ("panel_lod",)), "posadzka_farba": (3.0, .3, .5, ("epoksyd",)), "beton_sufit": (3.0, .4, .95, ("sufit_hala",)), "futro": (.5, 1.0, .95, ("mamut", "mamut_ciemny", "mamut_jasny")),
            "luska": (.4, .4, .4, ("ryba_grzbiet", "ryba_bok", "ryba_brzuch")), "wedlina": (.35, .3, .5, ("mieso", "szynka", "szynka_dymiona")), "karton_fala": (.8, .4, .95, ("karton",)), "guma_opona": (.4, .6, .9, ("guma",))}
for _n, (_s, _r, _k, _m) in OPTIONAL.items():
    if (SRC / f"{_n}.png").exists():
        TEX[_n] = (_s, None, _r, _k)
        for _q in _m:
            MATS[_q] = (_n,) + tuple(MATS[_q][1:])

ATLASES = ["naklejki", "klatka2", "fabryka2", "zlom2", "rozwod2", "babcia2", "tesciowa2", "klatka", "blok", "mikro", "mikro2", "startup", "startup2", "galeria", "galeria2", "klub", "klub2", "silownia2", "willa", "pogrzeb2", "port", "port2", "fabryka", "chlodnia", "zlom", "pogrzeb", "silownia", "zoolog", "zoolog2", "dwor", "dwor2", "sprzet", "sklep", "ekipa", "siedziba", "firma", "plakaty", "drobiazgi", "wlamanie", "kasyno_wystroj"]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    only = sys.argv[1:]
    for name, (size, make, relief, _) in TEX.items():
        if only and name not in only:
            continue
        p = SRC / f"{name}.png"
        if p.exists():
            im = np.asarray(Image.open(p).convert("RGB"), float) / 255
            _, ph, _ = wrap(im.mean(2)[:, :])
            c = np.asarray(Image.open(p).convert("RGB").resize((N, N), Image.LANCZOS), float) / 255
            h = c.mean(2)
        else:
            c, h = make()
        h = smooth(h, 1.0)
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 3 * relief
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3 * relief
        n = np.stack([-gx, gy, np.ones_like(h)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype("u1")).save(OUT / f"{name}.jpg", quality=92)
        Image.fromarray((n * 127.5 + 127.5).astype("u1")).resize((512, 512), Image.LANCZOS).save(OUT / f"{name}_n.png")
        print(name)
    save_mats()


if __name__ == "__main__":
    sys.modules["interiors"] = sys.modules["__main__"]      # kasyno_wnetrze bierze stąd szumy
    main()
