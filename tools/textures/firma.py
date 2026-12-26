"""Logo i szyldy firmy "2 Guys 1 Couch" -> assets/textures/wnetrza/firma.png (4096 x 4096)

    python tools/textures/firma.py [podgląd.png]
Litery jak w logo gry: karmel, ciemny obrys, bok i kremowa naklejka. Pola (piksele): BOX - z nich korzysta tools/furniture/hq.py.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

import lekki_png
import posters as P

ROOT = P.ROOT
BOX = {"front": (0, 0, 3240, 1200), "dach": (0, 1240, 4000, 1200), "tabliczka": (0, 2480, 2040, 1190), "znak": (2080, 2480, 1190, 1190)}
DARK, CREAM = (43, 26, 16), (255, 246, 226)
TOP, LOW, EDGE, SHINE = (250, 180, 84), (232, 146, 48), (158, 82, 24), (255, 216, 150)
NAVY, NAVY2, TEAL = (30, 58, 92), (40, 76, 116), (44, 138, 132)


def grow(m, r):
    """Pogrubienie maski o r px (koło)."""
    k = 4
    s = m.resize((m.width // k, m.height // k), Image.LANCZOS).filter(ImageFilter.GaussianBlur(r / k * .52))
    a = np.asarray(s, float) / 255
    return Image.fromarray((np.clip((a - .07) * 26, 0, 1) * 255).astype("u1")).resize(m.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.2))


def letters(text, size, wob=5.0, space=.0, seed=1):
    """Maska napisu z lekko tańczącymi literami."""
    f = P.font("gruby", size)
    r = np.random.default_rng(seed)
    pad = int(size * .5)
    w = int(sum(f.getlength(c) + size * space for c in text)) + 2 * pad
    m = Image.new("L", (w, int(size * 1.9)), 0)
    x = pad
    for i, c in enumerate(text):
        t = Image.new("L", (int(size * 1.6), int(size * 1.9)), 0)
        ImageDraw.Draw(t).text((size * .3, size * 1.35), c, 255, f, "ls")
        t = t.rotate(r.uniform(-wob, wob) if c != " " else 0, Image.BICUBIC, center=(size * .3 + f.getlength(c) / 2, size))
        dy = int(size * .035 * math.sin(i * 1.9 + seed))
        m.paste(255, (int(x - size * .3), dy), t)
        x += f.getlength(c) + size * space
    return m


def lettering(im, cx, cy, text, size, rot=0.0, seed=1, width=None, space=.0):
    m = letters(text, size, seed=seed, space=space)
    m = m.crop(m.getbbox()); p = int(size * .34)
    m = ImageOps_expand(m, p)
    if width and m.width - 2 * p > width:
        k = width / (m.width - 2 * p); m = m.resize((int(m.width * k), int(m.height * k)), Image.LANCZOS); size *= k
    m = m.rotate(rot, Image.BICUBIC, expand=True)
    e = int(size * .075)                                                       # bok liter
    side = m.copy()
    for i in range(1, e + 1, 2):
        side = ImageChops.lighter(side, ImageChops.offset(m, 0, i))
    line = grow(side, size * .085); halo = grow(line, size * .075)
    at = (int(cx - m.width / 2), int(cy - m.height / 2))
    sh = Image.new("RGB", m.size, (12, 22, 38)); im.paste(sh, (at[0] + int(size * .02), at[1] + int(size * .075)), halo.point(lambda v: v * .55))
    im.paste(CREAM, at, halo); im.paste(DARK, at, line); im.paste(EDGE, at, side)
    t = np.linspace(0, 1, m.height)[:, None, None]
    face = Image.fromarray((np.array(TOP) * (1 - t) + np.array(LOW) * t).repeat(m.width, 1).astype("u1"))
    im.paste(face, at, m)
    inner = m.filter(ImageFilter.GaussianBlur(size * .012)).point(lambda v: 255 if v > 200 else 0)
    rim = ImageChops.subtract(m, ImageChops.offset(inner, 0, int(size * .022)))
    im.paste(SHINE, at, ImageChops.multiply(rim, m).filter(ImageFilter.GaussianBlur(1)))


def ImageOps_expand(m, p):
    o = Image.new("L", (m.width + 2 * p, m.height + 2 * p), 0); o.paste(m, (p, p)); return o


def board(w, h, c0, c1, cx, cy, seed):
    im = Image.new("RGB", (w, h), c0)
    P.rays(im, cx, cy, 26, c1, r=w, a0=.06)
    P.dots(im, (0, int(h * .5), w, h), tuple(int(v * .78) for v in c0), 34, "down", .45)
    return im


def border(im):
    d = ImageDraw.Draw(im); w, h = im.size
    d.rounded_rectangle([22, 22, w - 22, h - 22], 56, outline=CREAM, width=20); d.rounded_rectangle([56, 56, w - 56, h - 56], 36, outline=TOP, width=7)


def sun(im, cx, cy, r):
    d = ImageDraw.Draw(im)
    d.ellipse([cx - r - 26, cy - r - 14, cx + r + 26, cy + r + 38], fill=(14, 28, 46)); d.ellipse([cx - r - 24, cy - r - 24, cx + r + 24, cy + r + 24], fill=CREAM); d.ellipse([cx - r - 8, cy - r - 8, cx + r + 8, cy + r + 8], fill=DARK)
    o = Image.new("RGB", (2 * r, 2 * r), (250, 196, 84)); P.rays(o, r, r, 18, (255, 220, 130), r=r * 2)
    dd = ImageDraw.Draw(o); dd.rectangle([0, int(r * 1.52), 2 * r, 2 * r], fill=(122, 178, 96)); dd.line([(0, int(r * 1.52)), (2 * r, int(r * 1.52))], fill=DARK, width=12)
    m = Image.new("L", o.size, 0); ImageDraw.Draw(m).ellipse([0, 0, 2 * r, 2 * r], fill=255); im.paste(o, (cx - r, cy - r), m)


_art = {}


def scene(width):
    """Dwóch gości z kanapą jako druk: nasycone kolory w kilku stopniach, światło, cień i kontury z kształtu brył (logo_ksztalt.png)."""
    if width in _art:
        return _art[width]
    c = Image.open(P.ART / "logo.png").convert("RGBA"); n = Image.open(P.ART / "logo_ksztalt.png").convert("RGBA")
    box = c.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox(); box = (box[0] - 12, box[1] - 12, box[2] + 12, box[3] + 12)
    c, n = c.crop(box), n.crop(box)
    k = width / c.width; size = (width, int(c.height * k))
    c, n = c.resize(size, Image.LANCZOS), n.resize(size, Image.LANCZOS)
    rgb, al = np.asarray(c, float)[..., :3] / 255, np.asarray(c.getchannel("A"), float) / 255
    g = rgb.mean(2, keepdims=True)
    rgb = np.clip(g + (rgb - g) * 1.38, 0, 1)                                          # nasycenie
    v = rgb.max(2, keepdims=True); smooth = np.asarray(Image.fromarray((np.clip(v[..., 0], 0, 1) * 255).astype("u1")).filter(ImageFilter.GaussianBlur(width / 300)), float)[..., None] / 255
    step = np.round(smooth * 6) / 6                                                      # stopnie jasności jak w kreskówce
    rgb = np.clip(rgb / np.maximum(v, .02) * (.45 * v + .55 * step) * 1.16 + .03, 0, 1)
    def edges(img, lo, hi, r):
        q = np.asarray(img.filter(ImageFilter.GaussianBlur(r)), float)[..., :3] / 255
        dx = np.abs(q[:, 2:] - q[:, :-2]).sum(2); dy = np.abs(q[2:] - q[:-2]).sum(2)
        e = np.zeros(q.shape[:2]); e[:, 1:-1] += dx; e[1:-1] += dy
        return np.clip((e - lo) / (hi - lo), 0, 1)
    r = width / 1500
    line = np.maximum(edges(n, .16, .34, 1.3 * r), edges(c, .20, .40, 1.5 * r) * .75)
    line = np.asarray(Image.fromarray((line * 255).astype("u1")).filter(ImageFilter.MaxFilter(max(3, int(3 * r) | 1))).filter(ImageFilter.GaussianBlur(.9 * r)), float) / 255
    line = np.clip(line * 1.25, 0, 1)[..., None]
    ink = np.array(DARK) / 255
    out = rgb * (1 - line) + ink * line
    im = Image.fromarray((np.dstack([out, al]) * 255).astype("u1"), "RGBA")
    pad = int(width * .02); big = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad), (*DARK, 0)); big.paste(im, (pad, pad))
    rim = grow(big.getchannel("A"), width * .0065)
    done = Image.new("RGBA", big.size, (*DARK, 255)); done.putalpha(rim); done.alpha_composite(big)
    _art[width] = done
    return done


def guys(im, cx, foot, width):
    a = scene(int(width))
    m = a.getchannel("A"); halo = grow(m, width * .011)
    at = (int(cx - a.width / 2), int(foot - a.height))
    im.paste((12, 22, 38), (at[0] + 8, at[1] + 22), halo.point(lambda v: v * .5)); im.paste(CREAM, at, halo); im.paste(a, at, a)


def ribbon(im, cx, cy, text, w, h, fill, ink=CREAM, fnt="gruby"):
    d = ImageDraw.Draw(im); t = h * .55
    for s in (-1, 1):
        d.polygon([(cx + s * (w / 2 - 10), cy - h / 2 + 22), (cx + s * (w / 2 + t), cy - h / 2 + 22), (cx + s * (w / 2 + t * .55), cy + 22), (cx + s * (w / 2 + t), cy + h / 2 + 22), (cx + s * (w / 2 - 10), cy + h / 2 + 22)], fill=tuple(int(v * .7) for v in fill), outline=DARK, width=11)
    d.rounded_rectangle([cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2], 18, fill=fill, outline=DARK, width=12); d.line([(cx - w / 2 + 28, cy - h / 2 + 20), (cx + w / 2 - 28, cy - h / 2 + 20)], fill=tuple(min(255, int(v * 1.25 + 20)) for v in fill), width=7)
    P.word(im, (cx, cy + 2), text, fnt, h * .62, ink, w - 60, stroke=0, shadow=DARK, off=(4, 6))


RED = (204, 62, 44)


def front():
    im = board(3240, 1200, NAVY, NAVY2, 2440, 560, 1); border(im)
    sun(im, 2470, 520, 420); guys(im, 2470, 935, 1330)
    lettering(im, 900, 345, "2 GUYS", 480, 3.0, 3, 1400, .02); lettering(im, 920, 725, "1 COUCH", 450, 3.0, 5, 1480, .01)
    ribbon(im, 920, 1045, "MOVING CO.", 1380, 150, RED); ribbon(im, 2470, 1045, "WE CARRY ANYTHING", 1000, 128, TEAL)
    return im


def dach():
    im = board(4000, 1200, NAVY, NAVY2, 2000, 620, 2); border(im)
    sun(im, 2000, 590, 480); guys(im, 2000, 1065, 1640)
    lettering(im, 690, 520, "2 GUYS", 560, 4.0, 3, 1020, .0); lettering(im, 3320, 520, "1 COUCH", 560, -4.0, 5, 1060, .0)
    ribbon(im, 690, 990, "MOVING CO.", 960, 150, RED); ribbon(im, 3310, 990, "4TH FLOOR? SURE", 960, 150, TEAL)
    return im


def tabliczka():
    im = board(2040, 1190, TEAL, (62, 160, 150), 1020, 420, 3); border(im)
    guys(im, 1020, 590, 1130)
    lettering(im, 1020, 700, "2 GUYS 1 COUCH", 260, 0, 4, 1700, .0)
    P.word(im, (1020, 905), "555-COUCH", "gruby", 130, CREAM, 1500, shadow=(16, 44, 48), off=(5, 7)); P.word(im, (1020, 1050), "open when open", "pismo", 104, (255, 214, 110), 1300, shadow=(16, 44, 48), off=(4, 5))
    return im


def znak():
    im = board(1190, 1190, NAVY, NAVY2, 595, 500, 4); border(im)
    sun(im, 595, 470, 340); guys(im, 595, 800, 1000)
    lettering(im, 595, 930, "2 GUYS 1 COUCH", 180, 0, 4, 960, .0)
    return im


def main():
    out = Image.new("RGB", (4096, 4096), NAVY)
    for n, (x, y, w, h) in BOX.items():
        out.paste(globals()[n](), (x, y))
    lekki_png.save(out, ROOT / "assets/textures/wnetrza/firma.png")
    if sys.argv[1:]:
        out.resize((1600, 1600), Image.LANCZOS).save(sys.argv[1])


if __name__ == "__main__":
    main()
