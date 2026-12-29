"""Wspólny styl obrazków kasyna: welur z ornamentem, złota rama z połyskiem, poświaty, iskry, neon i ilustracje z modeli gry.

Ilustracje: tools/preview/poster_art.gd (sceny ks_*) -> plakaty/ks_*.png, na druk z kreską przerabia je posters.art.
"""
import functools
import math

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt, gaussian_filter

from posters import ART, CREAM, INK, dots, font, noise, rays, title, word

GOLD = ((92, 48, 20), (196, 126, 40), (250, 206, 96), (255, 246, 196), (232, 164, 58), (128, 72, 26))


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


def mix(a, b, k):
    return tuple(int(x + (y - x) * k) for x, y in zip(a, b))


def arr(im):
    return np.asarray(im.convert("RGB"), float)


def img(a):
    return Image.fromarray(np.clip(a, 0, 255).astype("u1"))


def clean(a, line, sat):
    """Ilustracja jak z automatu: gładkie cieniowanie, żywy kolor, połysk na górnej krawędzi i równy ciemny obrys. Bez rastra i bez progów."""
    p = line + 4; q = Image.new("RGBA", (a.width + 2 * p, a.height + 2 * p), (0, 0, 0, 0)); q.paste(a, (p, p)); al = np.asarray(q.getchannel("A"), float) / 255; c = np.asarray(q.convert("RGB"), float)
    w = np.clip(al, 1e-3, 1)[..., None]; near = lambda s: gaussian_filter(c * al[..., None], (s, s, 0)) / np.maximum(gaussian_filter(al, s), 1e-3)[..., None]
    c = np.where(al[..., None] > .5, c, near(2.5))                                              # kolor pod wygładzonym brzegiem, a nie czerń z tła
    c = c + (c - near(max(1.5, a.height / 60))) * .55                                           # wyraźniejsze szwy i krawędzie
    t = np.clip(c @ (.3, .59, .11) / 255, .02, 1); lo, hi = np.percentile(t[al > .5], (2, 98)); u = np.clip((t - lo) / max(hi - lo, .2), 0, 1); u = u * .55 + (u * u * (3 - 2 * u)) * .45; lo, hi = max(.05, lo * .72), min(.94, hi * 1.22); want = lo + (hi - lo) * u; c = c * (want / t)[..., None]; m = (c @ (.3, .59, .11))[..., None]; c = m + (c - m) * sat
    d = distance_transform_edt(al > .5); k = max(3.0, a.height / 46); h = gaussian_filter(np.minimum(d, k * 2.2) / (k * 2.2), 1.2); gy, gx = np.gradient(h); up = np.clip((gx * .5 + gy * .86) * k * 2.2, 0, 1) * np.clip(1 - d / (k * 1.8), 0, 1)
    c = c + (255 - c) * (up * .55)[..., None]; c = np.clip(c, 0, 255)
    out = distance_transform_edt(al < .5); rim = np.clip(gaussian_filter(np.clip(line + 1 - out, 0, 1), 1.0) * 1.6 - .3, 0, 1); o = c * al[..., None] + np.array(INK, float) * (1 - al[..., None]); full = np.maximum(al, rim)
    r = Image.fromarray(np.dstack((o, full * 255)).clip(0, 255).astype("u1"), "RGBA"); return r


@functools.lru_cache(None)
def fig(name, h=None, w=None, flip=False, rot=0, line=6, sat=1.22):
    """Ilustracja z modelu gry, przezroczyste tło."""
    a = Image.open(ART / ("ks_%s.png" % name)).convert("RGBA"); a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()); k = w / a.width if w else h / a.height
    a = a.resize((max(1, int(a.width * k * 2)), max(1, int(a.height * k * 2))), Image.LANCZOS)      # podwójnie, potem w dół: gładkie brzegi
    if flip:
        a = a.transpose(Image.FLIP_LEFT_RIGHT)
    if rot:
        a = a.rotate(rot, Image.BICUBIC, True)
    a = clean(a, line * 2, sat); return a.resize((a.width // 2, a.height // 2), Image.LANCZOS)


def drop(im, a, cx, cy, off=(10, 14), blur=9, k=.55, glow=None, gr=26):
    """Wkleja ilustrację środkiem w (cx, cy) z miękkim cieniem; glow = kolor poświaty dookoła."""
    x, y = int(cx - a.width / 2), int(cy - a.height / 2); al = a.getchannel("A"); m = Image.new("L", im.size, 0); m.paste(al, (x, y))
    base = arr(im)
    if glow:
        g = gaussian_filter(np.asarray(m, float), gr)[..., None] / 255; g = np.clip(g * 1.9, 0, 1) * .85; base = 255 - (255 - base) * (255 - np.array(glow) * g) / 255
    if k:
        s = gaussian_filter(np.asarray(ImageChops.offset(m, *off), float), blur)[..., None] / 255 * k; base = base * (1 - s) + np.array((26, 12, 30)) * s
    out = img(base); out.paste(a.convert("RGB"), (x, y), al); return out


def ornament(W, H, step, seed=0):
    """Maska 0..1: powtarzany kwiat lilii w rombach, jak na tapecie."""
    s = 3; t = step * s; q = Image.new("L", (t, t), 0); d = ImageDraw.Draw(q)

    def lily(cx, cy, r):
        d.ellipse([cx - r * .17, cy - r * .95, cx + r * .17, cy + r * .25], fill=255)
        for k in (-1, 1):
            d.arc([cx + k * r * .42 - r * .44, cy - r * .62, cx + k * r * .42 + r * .44, cy + r * .30], 180 if k > 0 else 270, 270 if k > 0 else 360, fill=255, width=max(3, int(r * .15))); d.ellipse([cx + k * r * .80 - r * .13, cy - r * .30, cx + k * r * .80 + r * .13, cy - r * .02], fill=255)
            d.polygon([(cx, cy + r * .12), (cx + k * r * .46, cy + r * .62), (cx + k * r * .18, cy + r * .66)], fill=255)
        d.rounded_rectangle([cx - r * .34, cy + r * .12, cx + r * .34, cy + r * .26], int(r * .07), fill=255); d.ellipse([cx - r * .10, cy + r * .58, cx + r * .10, cy + r * .86], fill=255)
    lily(t / 2, t / 2, t * .27)
    for x in (0, t):
        for y in (0, t):
            lily(x, y, t * .27)
    for x, y in ((t / 2, 0), (0, t / 2), (t, t / 2), (t / 2, t)):
        d.ellipse([x - t * .025, y - t * .025, x + t * .025, y + t * .025], fill=255)
    q = q.resize((step, step), Image.LANCZOS); a = np.asarray(q, float) / 255
    return np.tile(a, (H // step + 2, W // step + 2))[:H, :W]


def velvet(W, H, color, light=None, center=(.5, .5), n=0, orn=0, k=.13, ray=.16, vig=1.0):
    """Tło: kolor jaśniejszy w środku, miękkie promienie (n) i tapetowy ornament (orn = krok w px)."""
    yy, xx = np.mgrid[0:H, 0:W]; cx, cy = center[0] * W, center[1] * H; r = np.hypot((xx - cx) / (W * .62), (yy - cy) / (H * .85)); g = 1 + (np.clip(1.12 - r * .72, .34, 1.12) - 1)[..., None] * vig
    a = np.array(color, float) * g; hi = np.array(light or shade(color, 1.5), float)
    if n:
        t = np.arctan2(yy - cy, xx - cx) * n / math.tau; w = np.clip((np.abs(t % 1 - .5) - .25) * 9 + .5, 0, 1)[..., None]; a = a + (hi - a) * w * ray * np.clip(1.25 - r, 0, 1)[..., None]
    if orn:
        o = ornament(W, H, orn)[..., None]; a = a + (hi - a) * o * k
    a = a * (1 + .035 * noise(W + H, 3, W, H)[..., None]); return img(a)


def gild(mask, light=(-.6, -.8), bevel=7):
    """Złoto z fazą: maska (L) -> obrazek RGB z połyskiem według odległości od brzegu i kierunku światła."""
    m = np.asarray(mask, float) / 255; d = np.minimum(distance_transform_edt(m > .5), bevel) / bevel; h = gaussian_filter(np.sin(d * math.pi / 2), 1.4); gy, gx = np.gradient(h); s = -(gx * light[0] + gy * light[1]) * bevel * 1.15
    H, W = m.shape; band = .5 + .5 * np.sin((np.mgrid[0:H, 0:W][1] * .9 + np.mgrid[0:H, 0:W][0]) / max(W, H) * 26)
    t = np.clip(.50 + s * .55 + (band - .5) * .22, 0, 1) * (len(GOLD) - 1.001); i = t.astype(int); f = (t - i)[..., None]; G = np.array(GOLD, float)
    order = np.array([0, 5, 1, 4, 2, 3]); G = G[order]; return img(G[i] * (1 - f) + G[i + 1] * f)


def gold_line(im, draw, ink=5, bevel=6):
    """draw(d) rysuje na masce białym; wychodzi złoty kształt z ciemnym obrysem."""
    m = Image.new("L", im.size, 0); draw(ImageDraw.Draw(m)); dist = distance_transform_edt(np.asarray(m) < 128); o = Image.fromarray((np.clip(ink + .5 - dist, 0, 1) * 255).astype("u1")); im.paste(INK, (0, 0), o); im.paste(gild(m, bevel=bevel), (0, 0), m); return im


def gold_frame(im, w=22, bulbs=0, corner=True, ink=6):
    """Złota rama dookoła; bulbs = co ile px żarówka na ramie."""
    W, H = im.size; a = arr(im); yy, xx = np.mgrid[0:H, 0:W]; e = np.minimum.reduce([xx - w, yy - w, W - 1 - w - xx, H - 1 - w - yy]); sh = np.clip(1 - e / (w * 1.6), 0, 1)[..., None] ** 1.6 * .62; a = a * (1 - sh) + np.array((20, 8, 22)) * sh; im = img(a)      # cień ramy na obrazku

    def fr(d):
        d.rectangle([ink, ink, W - 1 - ink, H - 1 - ink], fill=255); d.rectangle([w, w, W - 1 - w, H - 1 - w], fill=0)
        if corner:
            for x in (0, 1):
                for y in (0, 1):
                    cx, cy = (W - 1 - w * .9 if x else w * .9), (H - 1 - w * .9 if y else w * .9); r = w * 1.25; d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    im = gold_line(im, fr, ink - 1, max(4, w * .42)); d = ImageDraw.Draw(im); d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=ink)
    if corner:
        for x in (0, 1):
            for y in (0, 1):
                cx, cy = (W - 1 - w * .9 if x else w * .9), (H - 1 - w * .9 if y else w * .9); r = w * .62; d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(176, 26, 50), outline=INK, width=3); d.ellipse([cx - r * .55, cy - r * .62, cx + r * .05, cy - r * .1], fill=(255, 190, 190))
    if bulbs:
        P = []; nx, ny = max(2, round((W - 5 * w) / bulbs)), max(1, round((H - 5 * w) / bulbs)); y0, x0 = w * .52, w * .52
        P += [(2.6 * w + (W - 5.2 * w) * i / nx, y) for i in range(nx + 1) for y in (y0 + ink * .5, H - 1 - y0 - ink * .5)] + [(x, 2.6 * w + (H - 5.2 * w) * i / ny) for i in range(ny + 1) for x in (x0 + ink * .5, W - 1 - x0 - ink * .5)]
        g = np.zeros((H, W)); r = w * .34
        for x, y in P:
            g[int(np.clip(y, 0, H - 1)), int(np.clip(x, 0, W - 1))] = 1
        g = gaussian_filter(g, w * .75); g = (g / g.max())[..., None] * .55; im = img(255 - (255 - arr(im)) * (255 - np.array((255, 214, 120)) * g) / 255); d = ImageDraw.Draw(im)
        for x, y in P:
            d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 236, 170), outline=(120, 66, 24), width=3); d.ellipse([x - r * .5, y - r * .6, x + r * .1, y], fill=(255, 255, 246))
    return im


def halo(im, cx, cy, rx, ry, color=(255, 206, 110), k=.6):
    W, H = im.size; yy, xx = np.mgrid[0:H, 0:W]; g = np.exp(-(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2))[..., None] * k; return img(255 - (255 - arr(im)) * (255 - np.array(color) * g) / 255)


def sparks(im, pts, color=(255, 252, 226)):
    """Iskry: czteroramienne gwiazdki [(x, y, r)]."""
    m = Image.new("L", im.size, 0); d = ImageDraw.Draw(m)
    for x, y, r in pts:
        d.polygon([(x, y - r), (x + r * .16, y - r * .16), (x + r, y), (x + r * .16, y + r * .16), (x, y + r), (x - r * .16, y + r * .16), (x - r, y), (x - r * .16, y - r * .16)], fill=255)
    g = gaussian_filter(np.asarray(m, float), 7)[..., None] / 255 * 1.3; im = img(255 - (255 - arr(im)) * (255 - np.array((255, 220, 140)) * np.clip(g, 0, 1)) / 255); im.paste(color, (0, 0), m); return im


def bricks(W, H, bw, bh, color, seed=12, gap=4):
    """Mur: każda cegła ma swój odcień, jaśniejszą górę, cień u dołu i chropowatą powierzchnię."""
    rng = np.random.default_rng(seed); yy, xx = np.mgrid[0:H, 0:W]; row = yy // bh; sx = xx + (row % 2) * (bw // 2); col = sx // bw; u, v = sx % bw, yy % bh
    e = np.minimum.reduce([u, v, bw - 1 - u, bh - 1 - v]).astype(float) + noise(seed, 5, W, H) * 1.6; tone = rng.uniform(.74, 1.14, (H // bh + 2, W // bw + 3))[row, col]; warm = rng.uniform(-9, 9, (H // bh + 2, W // bw + 3))[row, col]
    a = np.array(color, float) * tone[..., None]; a[..., 0] += warm; a[..., 2] -= warm * .6; a = a * (1 + .11 * noise(seed + 1, 3, W, H) + .07 * noise(seed + 2, 40, W, H))[..., None]; a = a * (1.13 - .28 * v / bh)[..., None]
    a = a + 34 * (np.clip(1 - np.abs(v - gap - 1.5) / 2.5, 0, 1) * (e > gap))[..., None]; m = np.clip((e - gap + 1.5) / 3, 0, 1)[..., None]; mortar = np.array(shade(color, .42), float) * (1 + .16 * noise(seed + 3, 2, W, H))[..., None]
    return img(mortar * (1 - m) + a * m)


def neon(im, xy, s, name, size, color, width=None, rot=0):
    """Napis z rurki neonowej: biały środek, kolorowa rurka, poświata na ścianie."""
    m = Image.new("RGB", im.size, 0); word(m, xy, s, name, size, (255, 255, 255), width, rot); m = m.convert("L"); a = np.asarray(m, float) / 255; d = distance_transform_edt(a > .5); core = np.clip(d - 2.2, 0, 1) * (a > .5)
    g = np.clip(gaussian_filter(a, 9) * 1.5 + gaussian_filter(a, 34) * 1.5 + gaussian_filter(a, 90) * 1.1, 0, 1)[..., None]; b = 255 - (255 - arr(im)) * (255 - np.array(color) * g) / 255
    b = b * (1 - a[..., None]) + np.array(mix(color, (255, 255, 255), .25)) * a[..., None]; core = gaussian_filter(core, .8)[..., None]; return img(b * (1 - core) + 255 * core)


def board(W, H, color, text, sub=None, size=.62, orn=110, n=26, figs=(), width=.8, y=.44, bulbs=0, w=20, top=(255, 248, 206), bottom=(247, 172, 44), side=None, light=None, spark=True):
    """Szyld: welur, ilustracje po bokach [(nazwa, x 0..1, y 0..1, wysokość 0..1, lustro)], złoty napis z głębią, rama."""
    im = velvet(W, H, color, light, (.5, .55), n, orn); im = halo(im, W / 2, H * y, W * .40, H * .42, k=.42); dots(im, (0, int(H * .55), W, H), mix(color, (0, 0, 0), .35), 18, "down", .5)
    for name, fx, fy, fh, flip in figs:
        im = drop(im, fig(name, h=int(H * fh), flip=flip), W * fx, H * fy, glow=(255, 190, 100))
    box = title(im, (W / 2, H * y), text, "gruby", int(H * size), top, bottom, int(W * width), max(8, int(H * .045)), side or shade(color, .38), stroke=max(6, int(H * .024)), shine=.7)
    if sub:
        word(im, (W / 2, H * .82), sub, "wysoki", int(H * .165), CREAM, int(W * width), stroke=4, shadow=INK, off=(2, 4))
    if spark:
        im = sparks(im, [(box[0] + (box[2] - box[0]) * u, box[1] + (box[3] - box[1]) * v, H * r) for u, v, r in ((.02, .10, .06), (.975, .20, .08), (.52, .0, .05))])
    return gold_frame(im, w, bulbs)
