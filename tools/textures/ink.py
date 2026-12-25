"""Scena 3D -> ilustracja plakatowa: plamy farby (filtr Kuwahary), stopnie światła, barwny cień, kontur tuszem o zmiennej grubości, kreskowanie.

    im, maska = ink.scene("masa", shadow=(58, 30, 90), light=(255, 226, 170), sky=((..góra..), (..dół..)))
Sceny: tools/preview/poster_scene.gd (opis w poster_scenes.json) -> plakaty/s_<nazwa>.png + _linie.png + _maska.png.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, maximum_filter, uniform_filter

ART = Path(__file__).resolve().parents[2] / "tools/textures/plakaty"
W, H = 1200, 1800


def kuwahara(a, r=5):
    """Każdy piksel bierze średnią z najspokojniejszej ćwiartki otoczenia: gładkie plamy, ostre granice."""
    h = (r + 1) // 2; lum = a @ (.3, .59, .11); best = None; out = None
    for dy, dx in ((-1, -1), (-1, 1), (1, -1), (1, 1), (0, -1), (0, 1), (-1, 0), (1, 0)):
        o = tuple(int(np.clip(v * h, -(r // 2), r // 2)) for v in (dy, dx)); m = uniform_filter(lum, r + 1, origin=o); v = uniform_filter(lum * lum, r + 1, origin=o) - m * m; c = np.stack([uniform_filter(a[..., i], r + 1, origin=o) for i in range(3)], -1)
        if best is None:
            best, out = v.copy(), c
        else:
            q = v < best; best[q] = v[q]; out[q] = c[q]
    return out


def edges(line, alpha, ink_w=2.2):
    """Kontury z kierunków ścianek i głębi (0..1); bliżej grubsze."""
    n = line[..., :2]; z = line[..., 2]; e = np.zeros(z.shape); s = 2
    for ax in (0, 1):
        d = np.abs(np.roll(n, s, ax) - np.roll(n, -s, ax)).sum(-1); e = np.maximum(e, np.clip((d - .34) / .30, 0, 1) * .75)
        dz = np.abs(np.roll(z, s, ax) - np.roll(z, -s, ax)) / np.maximum(z, .04); e = np.maximum(e, np.clip((dz - .06) / .06, 0, 1))
        da = np.abs(np.roll(alpha, s, ax) - np.roll(alpha, -s, ax)); e = np.maximum(e, np.clip(da * 1.5, 0, 1))
    e[:4] = e[-4:] = 0; e[:, :4] = e[:, -4:] = 0; near = np.clip(1.25 - z * 2.2, .35, 1); fat = gaussian_filter(maximum_filter(e, 5), 1.0); thin = gaussian_filter(e, .8)
    e = thin * (1 - near) + fat * near; return np.clip((e - .22) / .30, 0, 1)


def scene(name, shadow=(52, 34, 84), light=(255, 232, 186), sky=None, ink=(24, 18, 32), levels=4, sat=1.12, hatch=.55, tone=.42, r=6, gain=1.0, gamma=1.0, duo=None, bg=None):
    """Gotowa ilustracja 1200 x 1800 i maska pierwszego planu. shadow / light = barwa cieni i świateł, duo = druk dwoma farbami (ciemna, jasna)."""
    c = Image.open(ART / f"s_{name}.png").convert("RGBA"); L = np.asarray(Image.open(ART / f"s_{name}_linie.png").convert("RGBA"), float) / 255; M = Image.open(ART / f"s_{name}_maska.png").convert("RGBA").getchannel("A")
    a = np.asarray(c, float); al = a[..., 3:] / 255; rgb = a[..., :3]
    if bg is not None:
        back = np.asarray(bg.convert("RGB"), float)
    else:
        t = np.linspace(0, 1, H)[:, None, None]; s0, s1 = sky or ((90, 130, 160), (220, 210, 180)); back = (np.array(s0) * (1 - t) + np.array(s1) * t).repeat(W, 1).astype(float)
    solid = np.where(al > .02, rgb, 0); p = kuwahara(np.clip(solid * gain, 0, 255), r); p = kuwahara(p, max(3, r // 2))
    lum = np.clip((p @ (.3, .59, .11)) / 255, 0, 1) ** gamma; q = gaussian_filter(lum, 1.2) * levels; f = np.floor(q); fr = q - f; st = np.clip((f + np.clip((fr - .40) / .20, 0, 1) + .16) / (levels * .97), 0, 1.06)
    if duo:
        g = np.clip(st, 0, 1)[..., None]; p = np.array(duo[0]) * (1 - g) + np.array(duo[1]) * g
    else:
        m = p.mean(2, keepdims=True); p = m + (p - m) * sat; p = p * (st / np.maximum(lum, .05)).clip(.5, 1.28)[..., None]
        k = np.clip(1 - st * 1.5, 0, 1)[..., None] * tone; p = p * (1 - k) + np.array(shadow) * k * (.55 + st[..., None]); k = np.clip(st * 1.9 - 1.05, 0, 1)[..., None] * tone * .8; p = p * (1 - k) + (p * .35 + np.array(light) * .70) * k
    yy, xx = np.mgrid[0:H, 0:W]; z = 13.0; u = ((xx + yy * .92) / z) % 1; w = np.clip((.40 - st) * 1.6, 0, .46) * hatch / .55      # kreskowanie w cieniu
    p = np.where(((np.abs(u - .5) < w) & (al[..., 0] > .5))[..., None], p * .62 + np.array(ink) * .24, p)
    A = gaussian_filter(np.clip(al[..., 0], 0, 1), .7)[..., None]; p = back * (1 - A) + p * A
    e = edges(L, L[..., 3])[..., None] * .95; p = p * (1 - e) + np.array(ink) * e
    return Image.fromarray(np.clip(p, 0, 255).astype("u1")), M.filter(ImageFilter.GaussianBlur(.8))


def rim(im, mask, color, dx=-9, dy=-7, k=.85):
    """Kolorowa krawędź światła z jednej strony postaci."""
    m = np.asarray(mask, float) / 255; e = np.clip(m - np.roll(np.roll(m, -dx, 1), -dy, 0), 0, 1); e = gaussian_filter(e, 1.0)[..., None] * k; a = np.asarray(im, float); return Image.fromarray((a * (1 - e) + np.array(color) * e).clip(0, 255).astype("u1"))


def glow(im, x, y, rx, ry, color, k=.8):
    yy, xx = np.mgrid[0:H, 0:W]; g = np.exp(-(((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2))[..., None] * k; a = np.asarray(im, float); return Image.fromarray((255 - (255 - a) * (255 - np.array(color) * g) / 255).clip(0, 255).astype("u1"))


def beams(im, x, y, n, color, a0, a1, length=2200, width=.05, k=.35, seed=1):
    """Snopy światła z punktu, miękkie na brzegach."""
    r = np.random.default_rng(seed); m = Image.new("L", (W, H), 0); d = ImageDraw.Draw(m)
    for i in range(n):
        a = a0 + (a1 - a0) * (i + .5) / n + r.uniform(-.03, .03); w = width * r.uniform(.6, 1.3); d.polygon([(x, y), (x + length * np.cos(a - w), y + length * np.sin(a - w)), (x + length * np.cos(a + w), y + length * np.sin(a + w))], fill=int(255 * r.uniform(.6, 1)))
    g = np.asarray(m.filter(ImageFilter.GaussianBlur(7)), float)[..., None] / 255; yy, xx = np.mgrid[0:H, 0:W]; g = g * np.exp(-np.hypot(xx - x, yy - y) / (length * .45))[..., None] * k; a = np.asarray(im, float); return Image.fromarray((255 - (255 - a) * (255 - np.array(color) * g) / 255).clip(0, 255).astype("u1"))


def fade(im, y0, y1, color, k=1.0):
    """Przejście obrazu w kolor między y0 a y1 (miejsce na napis)."""
    t = np.clip((np.arange(H) - y0) / (y1 - y0), 0, 1); t = (t * t * (3 - 2 * t) * k)[:, None, None]; a = np.asarray(im, float); return Image.fromarray((a * (1 - t) + np.array(color) * t).astype("u1"))


def behind(im, clean, mask):
    """Przywraca pierwszy plan na wierzch: napis dodany w `im` chowa się za postacią z `clean`."""
    im = im.copy(); im.paste(clean, (0, 0), mask); return im
