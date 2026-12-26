"""Atlas naklejek i obrazków we wnętrzach domów ze zleceń: 4 x 4 pola po 512 px -> assets/textures/wnetrza/naklejki.png.

    python tools/textures/decals.py [arkusz ...]
Obraz z nowe_assety/gemini/naklejka_<nr>.png zastępuje rysowane pole (różowe tło #FF00FF = przezroczyste).
Plakaty i tabliczki Siedziby (plakaty.png, sklep.png, ekipa.png): posters.py.
"""
import math
import random
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

import lekki_png

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "nowe_assety" / "gemini"
FONTS = ROOT / "assets" / "ui" / "fonts"
C = 512
K = 2       # nadpróbkowanie
W = C * K


def font(name, size):
    return ImageFont.truetype(str(FONTS / f"{name}.ttf"), int(size * K))


def text(d, xy, s, f, fill, angle=0, im=None, anchor="mm", w=None):
    """Napis środkiem w xy; za szeroki sam się zmniejsza (w = najwięcej tyle, domyślnie do brzegu pola)."""
    w = w or 2 * min(xy[0], 512 - xy[0]) - 34
    if anchor == "mm" and not 45 < abs(angle) < 135 and d.textlength(s, font=f) > w * K > 40 * K:
        f = ImageFont.truetype(f.path, max(10, int(f.size * w * K / d.textlength(s, font=f))))
    if angle and im is not None:
        t = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(t).text((im.size[0] / 2, im.size[1] / 2), s, font=f, fill=fill, anchor="mm")
        t = t.rotate(angle, resample=Image.BICUBIC)
        im.alpha_composite(t.transform(im.size, Image.AFFINE, (1, 0, im.size[0] / 2 - xy[0] * K, 0, 1, im.size[1] / 2 - xy[1] * K)))
        return
    d.text((xy[0] * K, xy[1] * K), s, font=f, fill=fill, anchor=anchor, align="center")


def fit(d, name, size, t, w):
    """Największy krój nie szerszy niż w (w pikselach komórki 512)."""
    while size > 20 and d.textlength(t, font=font(name, size)) > w * K:
        size -= 2
    return font(name, size)


def sheet(color, box=(14, 14, 498, 498), torn=None, seed=1):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = box
    r = random.Random(seed)
    zig = [(0, 0)]
    if torn == "r":
        p = [(x0, y0)] + [(x1 - r.uniform(0, 34) - 14 * math.sin(i * .9), y0 + (y1 - y0) * i / 16) for i in range(17)] + [(x0, y1)]
    elif torn == "l":
        p = [(x1, y0)] + [(x0 + r.uniform(0, 34) + 14 * math.sin(i * .9), y0 + (y1 - y0) * i / 16) for i in range(17)] + [(x1, y1)]
    else:
        p = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    d.polygon([(a * K, b * K) for a, b in p], fill=color)
    return im, d


def E(d, x, y, rx, ry, fill, **k):
    d.ellipse([(x - rx) * K, (y - ry) * K, (x + rx) * K, (y + ry) * K], fill=fill, **k)


def R(d, x0, y0, x1, y1, fill, r=0, **k):
    d.rounded_rectangle([x0 * K, y0 * K, x1 * K, y1 * K], r * K, fill=fill, **k)


def PG(d, pts, fill):
    d.polygon([(a * K, b * K) for a, b in pts], fill=fill)


def LN(d, pts, fill, w):
    d.line([(a * K, b * K) for a, b in pts], fill=fill, width=int(w * K), joint="curve")


def wedding(side):
    """Zdjęcie ślubne w ramce, przedarte na pół."""
    im, d = sheet((238, 230, 214, 255), torn="r" if side == "l" else "l", seed=4)
    mask = im.split()[3]
    R(d, 40, 40, 472, 472, (150, 178, 190, 255))
    R(d, 40, 330, 472, 472, (118, 146, 96, 255))
    for x, y, q in ((140, 100, 24), (172, 90, 32), (206, 102, 22), (350, 122, 22), (380, 112, 30), (410, 124, 20)):      # chmury
        E(d, x, y, q * 1.3, q, (222, 232, 232, 255))
    r = random.Random(2)
    for i in range(26):
        E(d, r.uniform(40, 472), r.uniform(330, 470), 7, 7, [(240, 214, 220, 255), (250, 246, 238, 255)][i % 2])
    for x in (70, 440):
        E(d, x, 230, 62, 120, (92, 126, 84, 255))
    if side == "l":     # ona
        PG(d, [(175, 470), (205, 268), (285, 268), (345, 470)], (250, 248, 244, 255))
        E(d, 246, 246, 46, 40, (250, 248, 244, 255)); E(d, 246, 178, 62, 66, (116, 70, 44, 255)); E(d, 248, 188, 44, 50, (240, 198, 172, 255))
        PG(d, [(190, 150), (240, 104), (300, 150), (322, 330), (300, 250), (292, 160), (210, 160), (186, 300), (170, 330)], (252, 250, 248, 190))
        for x, c in ((276, (206, 84, 104, 255)), (296, (232, 150, 160, 255)), (286, (240, 214, 120, 255))):
            E(d, x, 318 + (x % 7) * 3, 16, 15, c)
        for x in (232, 264):
            E(d, x, 186, 4, 5, (50, 34, 30, 255))
        d.arc([232 * K, 194 * K, 264 * K, 216 * K], 20, 160, fill=(180, 64, 70, 255), width=4 * K)
    else:               # on
        PG(d, [(190, 470), (196, 286), (240, 262), (300, 262), (344, 286), (352, 470)], (44, 50, 66, 255))
        PG(d, [(250, 262), (290, 262), (270, 350)], (248, 246, 240, 255)); PG(d, [(252, 272), (288, 288), (288, 272), (252, 288)], (150, 40, 46, 255))
        E(d, 270, 192, 47, 54, (232, 188, 160, 255)); PG(d, [(222, 178), (228, 134), (270, 122), (314, 134), (320, 178), (300, 158), (240, 158)], (60, 44, 36, 255))
        for x in (254, 286):
            E(d, x, 192, 4, 5, (50, 34, 30, 255))
        LN(d, [(256, 218), (284, 214)], (150, 70, 66, 255), 4)
    a = np.asarray(im).copy()
    a[:40 * K, :, :3] = a[472 * K:, :, :3] = a[:, :40 * K, :3] = a[:, 472 * K:, :3] = (238, 230, 214)      # passe-partout
    a[..., 3] = np.minimum(a[..., 3], np.asarray(mask))
    return Image.fromarray(a)


def note(lines, color, ink, seed, size=92, tape=True):
    im, d = sheet(color, (40, 60, 472, 452))
    r = random.Random(seed)
    for i in range(40):
        x, y = r.uniform(40, 472), r.uniform(60, 452)
        LN(d, [(x, y), (x + r.uniform(-30, 30), y + r.uniform(-8, 8))], tuple(int(c * .96) for c in color[:3]) + (255,), 1)
    n = len(lines)
    for i, s in enumerate(lines):
        k = size if isinstance(s, str) else s[1]
        t = s if isinstance(s, str) else s[0]
        text(d, (256, 256 + (i - (n - 1) / 2) * size * 1.0), t, font("handwriting", k), ink, r.uniform(-3, 3), im, w=396)
    if tape:
        R(ImageDraw.Draw(im), 196, 40, 316, 84, (226, 208, 150, 255))
    return im


def sale():
    im, d = sheet((206, 40, 36, 255), (10, 90, 502, 422))
    R(d, 24, 104, 488, 408, None, 10, outline=(255, 250, 240, 255), width=7 * K)
    text(d, (256, 172), "FOR SALE", font("hud", 70), (255, 250, 240, 255))
    text(d, (256, 262), "home with character", font("handwriting", 58), (255, 232, 150, 255))
    text(d, (256, 312), "(and two angry owners)", font("handwriting", 40), (255, 232, 150, 255))
    text(d, (256, 372), "call 555-ALIMONY", font("hud", 44), (255, 250, 240, 255))
    return im


def lawyer():
    im, d = sheet((244, 240, 228, 255), (30, 110, 482, 402))
    R(d, 30, 110, 482, 178, (38, 48, 70, 255))
    text(d, (256, 144), "SPLITT & SPLITT LLP", font("hud", 44), (238, 214, 140, 255))
    text(d, (256, 232), "Divorce in 24 hours", font("hud", 40), (38, 48, 70, 255))
    text(d, (256, 282), "or your half is free", font("handwriting", 44), (120, 40, 40, 255))
    LN(d, [(80, 324), (432, 324)], (180, 170, 150, 255), 3)
    text(d, (256, 362), "13 Bitter End Ave", font("hud", 34), (90, 90, 96, 255))
    return im


def calendar():
    im, d = sheet((250, 248, 242, 255), (50, 20, 462, 492))
    R(d, 50, 20, 462, 130, (176, 44, 44, 255))
    text(d, (256, 78), "FREEDOM", font("hud", 62), (255, 250, 240, 255))
    f = font("hud", 34)
    for i in range(30):
        x, y = 90 + (i % 7) * 55, 180 + i // 7 * 62
        text(d, (x, y), str(i + 1), f, (60, 60, 66, 255))
        if i < 17:
            LN(d, [(x - 20, y - 20), (x + 20, y + 20)], (190, 50, 46, 255), 5); LN(d, [(x + 20, y - 20), (x - 20, y + 20)], (190, 50, 46, 255), 5)
    E(d, 90 + 3 * 55, 180 + 2 * 62, 30, 30, None, outline=(40, 130, 70, 255), width=6 * K)
    return im


def poster_motor():
    im, d = sheet((226, 166, 74, 255), (70, 10, 442, 502))
    for i in range(12):
        a = i * math.tau / 12
        PG(d, [(256, 250), (256 + 420 * math.cos(a), 250 + 420 * math.sin(a)), (256 + 420 * math.cos(a + .26), 250 + 420 * math.sin(a + .26))], (234, 188, 104, 255))
    im.putalpha(Image.fromarray((np.asarray(sheet((0, 0, 0, 255), (70, 10, 442, 502))[0])[..., 3])))
    d = ImageDraw.Draw(im)
    for x in (165, 350):
        E(d, x, 318, 62, 62, (34, 34, 38, 255)); E(d, x, 318, 42, 42, (150, 152, 156, 255)); E(d, x, 318, 10, 10, (34, 34, 38, 255))
    PG(d, [(165, 318), (232, 238), (330, 246), (262, 326)], (150, 36, 34, 255)); PG(d, [(210, 232), (290, 222), (330, 246), (240, 256)], (60, 34, 28, 255))
    E(d, 322, 226, 40, 24, (150, 36, 34, 255)); LN(d, [(350, 318), (318, 190), (276, 176)], (190, 192, 196, 255), 10); E(d, 334, 206, 18, 18, (250, 240, 190, 255))
    text(d, (256, 82), "BORN TO FLEE", font("hud", 50), (70, 34, 26, 255)); text(d, (256, 440), "life begins at 40 mph", font("handwriting", 44), (70, 34, 26, 255))
    return im


def poster_yoga():
    im, d = sheet((236, 214, 206, 255), (70, 10, 442, 502))
    E(d, 256, 226, 130, 130, (244, 232, 214, 255))
    c = (168, 98, 104, 255)
    E(d, 256, 138, 24, 27, c); PG(d, [(236, 172), (276, 172), (286, 258), (226, 258)], c)
    LN(d, [(240, 182), (196, 232), (180, 268)], c, 14); LN(d, [(272, 182), (316, 232), (332, 268)], c, 14)
    LN(d, [(240, 262), (166, 296), (250, 304)], c, 24); LN(d, [(272, 262), (346, 296), (262, 304)], c, 24)
    f = font("handwriting", 60)
    text(d, (256, 372), "live, laugh,", f, (120, 64, 70, 255)); text(d, (256, 430), "love", f, (120, 64, 70, 255))
    LN(d, [(186, 436), (330, 424)], (40, 40, 44, 255), 6); text(d, (256, 476), "lawyer up", font("handwriting", 40), (40, 40, 44, 255))
    return im


def kid():
    im, d = sheet((250, 248, 240, 255), (20, 60, 492, 452))
    LN(d, [(20, 400), (492, 400)], (90, 160, 80, 255), 12)
    for x, c in ((120, (210, 70, 90, 255)), (256, (240, 180, 60, 255)), (392, (60, 100, 170, 255))):
        h = 190 if x != 256 else 260
        E(d, x, h, 32, 32, None, outline=c, width=7 * K); LN(d, [(x, h + 32), (x, h + 120)], c, 7)
        LN(d, [(x, h + 120), (x - 26, 398)], c, 7); LN(d, [(x, h + 120), (x + 26, 398)], c, 7); LN(d, [(x - 44, h + 80), (x, h + 56), (x + 44, h + 80)], c, 7)
        E(d, x - 11, h - 4, 4, 4, c); E(d, x + 11, h - 4, 4, 4, c)
    for i in range(8):
        LN(d, [(196 if x else 196, 90 + i * 40), (184, 110 + i * 40)], (120, 120, 126, 255), 4); LN(d, [(326, 90 + i * 40), (316, 110 + i * 40)], (120, 120, 126, 255), 4)
    text(d, (120, 116), "mom", font("handwriting", 46), (210, 70, 90, 255)); text(d, (392, 116), "dad", font("handwriting", 46), (60, 100, 170, 255)); text(d, (256, 200), "dog", font("handwriting", 40), (200, 140, 30, 255))
    return im


def dart():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    E(d, 256, 256, 240, 240, (28, 28, 30, 255))
    for r0, a, b in ((196, (178, 40, 38), (44, 120, 70)), (180, (30, 30, 32), (232, 220, 190)), (120, (178, 40, 38), (44, 120, 70)), (106, (30, 30, 32), (232, 220, 190))):
        for i in range(20):
            d.pieslice([(256 - r0) * K, (256 - r0) * K, (256 + r0) * K, (256 + r0) * K], i * 18 - 9, i * 18 + 9, fill=(a if i % 2 else b) + (255,))
    E(d, 256, 256, 22, 22, (44, 120, 70, 255)); E(d, 256, 256, 10, 10, (178, 40, 38, 255))
    f = font("hud", 28)
    for i, n in enumerate((6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5, 20, 1, 18, 4, 13)):
        text(d, (256 + 217 * math.cos(math.radians(i * 18)), 256 + 217 * math.sin(math.radians(i * 18))), str(n), f, (236, 232, 220, 255))
    return im


def height():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i, s in enumerate(("Kyle, 7", "Kyle, 6", "Kyle, 5", "Dog (standing)", "Kyle, 3")):
        y = 70 + i * 92
        LN(d, [(120, y), (230, y + (-4, 3, -2, 4, 0)[i])], (70, 60, 56, 255), 6)
        text(d, (250, y), s, font("handwriting", 46), (70, 60, 56, 255), anchor="lm")
    return im


def keys():
    im, d = sheet((196, 160, 110, 255), (30, 130, 482, 382))
    text(d, (256, 186), "KEYS", font("hud", 50), (90, 56, 30, 255))
    for x, s in ((120, "hers"), (256, "his"), (392, "mom")):
        E(d, x, 262, 9, 9, (190, 160, 70, 255)); text(d, (x, 310), s, font("handwriting", 46), (90, 56, 30, 255))
    LN(d, [(330, 318), (454, 304)], (170, 40, 40, 255), 7)
    return im


PINK, BLUE = (246, 196, 204, 255), (184, 210, 232, 255)
CELLS = [
    lambda: wedding("l"), lambda: wedding("r"),
    lambda: note([("HERS", 210)], PINK, (150, 30, 60, 255), 1), lambda: note([("HIS", 170)], BLUE, (26, 48, 96, 255), 2),
    sale, lawyer, calendar,
    lambda: note([("DO NOT TOUCH!", 72), "it's mine", ("(sofa too)", 66)], (250, 232, 130, 255), (40, 40, 46, 255), 3, 84),
    poster_motor, poster_yoga, kid, dart, height, keys,
    lambda: note(["couch: me", "TV: me", "your mom: you", ("signed: ........", 60)], (250, 248, 240, 255), (40, 50, 110, 255), 5, 78),
    lambda: note([("Half the fridge", 74), "= the bottom one", ("DON'T ask", 66)], BLUE, (26, 48, 96, 255), 6, 84),
]


# --- klatka schodowa ---
INK, RED = (44, 44, 50, 255), (176, 40, 36, 255)
CREAM = (248, 242, 226, 255)


def floor_no(n):
    """Numer piętra malowany od szablonu."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    E(d, 256, 256, 236, 236, (58, 92, 78, 255)); E(d, 256, 256, 212, 212, CREAM); E(d, 256, 256, 198, 198, (58, 92, 78, 255))
    text(d, (256, 238), str(n), font("hud", 270), CREAM); text(d, (256, 388), "FLOOR", font("hud", 52), CREAM)
    return im

# --- druk: tabliczki z blachy, szyldy i kartki, które widziały już niejedno ----------------------------------------

AGED = []             # ile razy postarzono (rysunki bez tego dostają papier w _sheet)
POSTER = {"plakat": "AlfaSlabOne-Regular", "gruby": "TitanOne-Regular", "wysoki": "BebasNeue-Regular", "komiks": "Bangers-Regular", "wojsko": "BlackOpsOne-Regular", "szablon": "SairaStencilOne-Regular", "pismo": "Lobster-Regular", "pedzel": "CaveatBrush-Regular"}


def pfont(name, size):
    return ImageFont.truetype(str(ROOT / "tools/textures/fonts" / f"{POSTER[name]}.ttf"), int(size * K))


def seed_of(*t):
    return zlib.crc32("|".join(map(str, t)).encode())


def mix(a, b, t):
    return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3)) + (255,)


def bright(c):
    return .3 * c[0] + .59 * c[1] + .11 * c[2]


def blobs(seed, cell):
    """Miękki szum -1..1."""
    r = np.random.default_rng(seed); n = max(2, W // cell + 2); return np.asarray(Image.fromarray((r.random((n, n)) * 255).astype("u1")).resize((W, W), Image.BICUBIC), float) / 127.5 - 1


def shout(im, xy, s, fam, size, fill, side, w=452, depth=7, line=None):
    """Nagłówek z głębią: bok liter, ciemny kontur, jaśniejsza góra."""
    d = ImageDraw.Draw(im); f = pfont(fam, size)
    while d.textlength(s, font=f) > w * K and f.size > 20:
        f = ImageFont.truetype(f.path, f.size - 3)
    m = Image.new("L", (W, W), 0); ImageDraw.Draw(m).text((xy[0] * K, xy[1] * K), s, font=f, fill=255, anchor="mm"); a = np.asarray(m, float) / 255; b = m.getbbox()
    if not b:
        return
    k = max(1, int(depth * K * min(1, f.size / (90 * K)))); body = m
    for i in range(1, k + 1):
        body = ImageChops.lighter(body, ImageChops.offset(m, int(i * .5), i))
    rim = body.filter(ImageFilter.MaxFilter(2 * K + 1 | 1)); lay = Image.new("RGBA", (W, W), (0, 0, 0, 0)); lay.paste(line or mix(side, (0, 0, 0), .45), (0, 0), rim); lay.paste(side, (0, 0), body)
    t = np.clip((np.arange(W) - b[1]) / max(1, b[3] - b[1]), 0, 1)[:, None, None]; g = np.array(fill[:3]) * (1.0 - .16 * t) + 255 * .10 * (1 - t); lit = np.clip(a - np.roll(a, 2 * K, 0), 0, 1)[..., None] * .5; g = g * (1 - lit) + 255 * lit
    lay.paste(Image.fromarray(np.broadcast_to(g, (W, W, 3)).clip(0, 255).astype("u1")), (0, 0), m); im.alpha_composite(lay)


def say(im, xy, s, fam, size, fill, w=440, angle=0, under=None):
    """Druga linijka napisu (bez głębi), opcjonalnie z cieniem farby."""
    d = ImageDraw.Draw(im); f = pfont(fam, size)
    if under:
        text(d, (xy[0] + 1.6, xy[1] + 2), s, f, under, 0, None, "mm", w)
    text(d, xy, s, f, fill, angle, im, "mm", w)


def shade(im, k=.16, dots=True):
    """Farba jaśniejsza u góry, u dołu drobny raster."""
    a = np.asarray(im, float).copy(); al = a[..., 3:] / 255; b = im.getchannel("A").getbbox(); yy, xx = np.mgrid[0:W, 0:W]; t = np.clip((yy - b[1]) / (b[3] - b[1]), 0, 1); c = a[..., :3] * (1 + k * (.5 - t))[..., None]
    if dots:
        z = 7.0 * K; u, v = (xx + yy) / z, (xx - yy) / z; r = np.hypot(u % 1 - .5, v % 1 - .5); c = np.where((r < np.clip((t - .55) * .9, 0, .40))[..., None], c * .84, c)
    a[..., :3] = c; return Image.fromarray(a.clip(0, 255).astype("u1"))


def aged(im, seed, kind):
    """tin = blacha: obicia z rdzą na brzegach, rysy, odblask; print = szyld: wytarta farba; paper = kartka: ziarno, zgięcia, zagięte brzegi."""
    from scipy.ndimage import distance_transform_edt
    AGED.append(kind); a = np.asarray(im, float).copy(); al = a[..., 3]; c = a[..., :3]; q = np.random.default_rng(seed); n1, n2, n3 = blobs(seed, 5 * K), blobs(seed + 1, 22 * K), blobs(seed + 2, 90 * K); d = distance_transform_edt(np.pad(al > 128, 1))[1:-1, 1:-1] / K; yy, xx = np.mgrid[0:W, 0:W]
    c = c * (1 + .035 * n1 + .05 * n3)[..., None]
    if kind == "tin":
        chip = d + 5 * n2 + 3 * n1; r = np.clip((5.5 - chip) / 1.6, 0, 1)[..., None]; rust = np.array((132, 70, 36)) * (1 + .3 * n1)[..., None]; e = np.clip((8.5 - chip) / 1.6, 0, 1)[..., None] * (1 - r); c = c * (1 - e * .55) + 255 * e * .30; c = c * (1 - r) + rust * r
        spot = np.clip((n2 * .6 + blobs(seed + 5, 9 * K) * .7 - .92) * 9, 0, 1)[..., None]; c = c * (1 - spot) + rust * spot; g = np.exp(-(((xx * .8 + yy) / K - 250 - 60 * (seed % 5)) / 34) ** 2) + .6 * np.exp(-(((xx * .8 + yy) / K - 320 - 60 * (seed % 5)) / 12) ** 2); c = c + 255 * .07 * g[..., None]
        for _ in range(7):
            x, y, l, m = q.uniform(40, 470) * K, q.uniform(100, 410) * K, q.uniform(14, 60) * K, q.uniform(-.8, .8); t = (np.abs((yy - y) - m * (xx - x)) < .7 * K) & (np.abs(xx - x) < l / 2); c[t] = c[t] * .7 + 70
    elif kind == "print":
        w = np.clip((n1 * .8 + n2 * .7 - .98) * 7, 0, .55)[..., None]; c = c * (1 - w) + np.array((236, 226, 204)) * w; e = np.clip((4.5 - d - 3 * n2) / 2, 0, 1)[..., None]; c = c * (1 - e * .6) + np.array((240, 230, 208)) * e * .6
    else:
        for ax, at in ((yy, .36 + .3 * q.random()), (xx, .5)):
            z = ax / W - at + .004 * n3; c = c * (1 + .07 * np.exp(-((z - .004) / .005) ** 2) - .10 * np.exp(-((z + .004) / .005) ** 2))[..., None]
        v = np.clip(1 - d / 46, 0, 1)[..., None] ** 2 * .20; c = c * (1 - v) + np.array((176, 128, 70)) * v
        if seed % 4 == 0:
            x, y = q.uniform(150, 360) * K, q.uniform(330, 440) * K; g = np.exp(-((np.hypot(xx - x, yy - y) / K - 46 - 2 * n2) / 3.0) ** 2) * (.30 + .2 * n3); c = c * (1 - g[..., None]) + np.array((120, 72, 36)) * g[..., None]
    a[..., :3] = c; return Image.fromarray(a.clip(0, 255).astype("u1"))


def screw(im, x, y, seed, r=9):
    d = ImageDraw.Draw(im); a = seed % 180 / 57.3; E(d, x + 1, y + 2, r + 2, r + 2, (20, 18, 22, 255)); E(d, x, y, r + 1, r + 1, (92, 90, 92, 255)); E(d, x - .6, y - 1, r - 1, r - 1, (196, 196, 192, 255)); LN(d, [(x - r * .7 * math.cos(a), y - r * .7 * math.sin(a)), (x + r * .7 * math.cos(a), y + r * .7 * math.sin(a))], (70, 66, 66, 255), 3)


def pin(im, seed, x=256, y=30):
    """Pinezka z cieniem albo kawałek taśmy."""
    d = ImageDraw.Draw(im)
    if seed % 3 == 0:
        t = Image.new("RGBA", (W, W), (0, 0, 0, 0)); PG(ImageDraw.Draw(t), [(x - 52, y - 20), (x + 50, y - 26), (x + 54, y + 12), (x - 50, y + 18)], (240, 214, 130, 205)); im.alpha_composite(t); return
    c = ((214, 44, 44, 255), (236, 190, 60, 255), (50, 120, 190, 255), (60, 150, 90, 255))[seed // 3 % 4]; t = Image.new("RGBA", (W, W), (0, 0, 0, 0)); E(ImageDraw.Draw(t), x + 7, y + 10, 15, 13, (30, 20, 20, 110)); im.alpha_composite(t.filter(ImageFilter.GaussianBlur(3 * K))); E(d, x, y, 15, 15, mix(c, (0, 0, 0), .45)); E(d, x - 1, y - 2, 13, 13, c); E(d, x - 5, y - 7, 4.5, 3.5, (255, 255, 255, 230))


def notice(head, lines, col=RED, seed=1, size=62):
    """Ogłoszenie: kartka z kolorowym nagłówkiem, pismo flamastrem, pinezka albo taśma."""
    z = seed_of(head, seed); r = random.Random(z); im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); edge = [(50 + r.uniform(0, 4), 20), (462 - r.uniform(0, 4), 20)] + [(462 - r.uniform(0, 3), 492 - (2 + r.uniform(0, 7)))] + [(462 - 412 * i / 22, 490 - r.uniform(0, 9)) for i in range(1, 22)] + [(50, 490 - r.uniform(0, 7))]; PG(d, edge, (250, 243, 226, 255))
    n = len(lines); step = 300 / max(n - .2, 1); im = shade(im, .05, False); d = ImageDraw.Draw(im)
    for k in range(n):                                                   # liniatura
        LN(d, [(74, 200 + k * step), (438, 200 + k * step)], (198, 206, 214, 255), 2)
    R(d, 50, 20, 462, 126, mix(col, (0, 0, 0), .32)); R(d, 50, 20, 462, 118, col); R(d, 60, 28, 452, 110, None, 6, outline=mix(col, CREAM, .55), width=3 * K); shout(im, (256, 68), head, ("wysoki", "plakat", "gruby", "szablon")[z // 5 % 4], 74, CREAM, mix(col, (0, 0, 0), .55), 366, 5)
    pen = ((34, 40, 74, 255), INK, (40, 60, 120, 255))[z % 3]
    for k, t in enumerate(lines):
        big = isinstance(t, tuple); say(im, (256, 172 + k * step), t[0] if big else t, "pedzel", (t[1] if big else size) * .92, (186, 38, 40, 255) if big else pen, 376, r.uniform(-1.6, 1.6))
    im = aged(im, z, "paper"); pin(im, z); return im


def lost_cat():
    im, d = sheet(CREAM, (50, 10, 462, 502))
    text(d, (256, 58), "LOST CAT", font("hud", 64), RED)
    R(d, 96, 104, 416, 344, (166, 196, 204, 255), 10)
    c, k = (222, 142, 62, 255), (186, 104, 40, 255)
    PG(d, [(160, 344), (178, 262), (334, 262), (352, 344)], c)
    E(d, 256, 226, 82, 70, c)
    for s in (-1, 1):
        PG(d, [(256 + s * 78, 210), (256 + s * 74, 128), (256 + s * 22, 168)], c); PG(d, [(256 + s * 66, 190), (256 + s * 65, 148), (256 + s * 36, 170)], (240, 176, 160, 255))
        E(d, 256 + s * 32, 216, 17, 20, (250, 240, 170, 255)); E(d, 256 + s * 32, 218, 7, 15, INK)
        for q in (-8, 6, 20):
            LN(d, [(256 + s * 20, 248 + q * .3), (256 + s * 96, 240 + q)], CREAM, 3)
    for x in (226, 256, 286):
        LN(d, [(x, 160), (x, 186)], k, 9)
    PG(d, [(246, 238), (266, 238), (256, 250)], (206, 96, 96, 255)); LN(d, [(236, 262), (256, 254), (276, 262)], INK, 4)
    text(d, (256, 386), "answers to CEO,", font("handwriting", 56), INK); text(d, (256, 436), "ignores everyone.", font("handwriting", 56), INK)
    text(d, (256, 480), "reward: $20 and the cat", font("handwriting", 40), RED)
    return im


def tearoff():
    im, d = sheet((250, 244, 200, 255), (40, 20, 472, 492))
    text(d, (256, 76), "FOR SALE", font("hud", 72), (40, 60, 120, 255))
    for i, t in enumerate(("PIANO", "4th floor, no elevator", "pickup only, lol")):
        text(d, (256, 156 + i * 66), t, font("handwriting", (84, 56, 56)[i]), INK)
    for i in range(7):
        x = 40 + i * 432 / 7
        LN(d, [(x, 350), (x, 492)], (170, 160, 120, 255), 3)
        if i in (2, 5):
            R(ImageDraw.Draw(im), x + 2, 354, x + 60, 500, (0, 0, 0, 0))
        else:
            t = Image.new("RGBA", im.size, (0, 0, 0, 0))
            ImageDraw.Draw(t).text((im.size[0] / 2, im.size[1] / 2), "555-0142", font=font("hud", 26), fill=INK, anchor="mm")
            t = t.rotate(90)
            im.alpha_composite(t.transform(im.size, Image.AFFINE, (1, 0, (256 - x - 31) * K, 0, 1, (256 - 422) * K)))
    return im


def graffiti():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    p = [(256 + 13.6 * 16 * math.sin(t) ** 3, 236 - 13.6 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in (math.tau * i / 60 for i in range(61))]
    LN(d, p, (196, 60, 74, 255), 13)
    text(d, (256, 196), "Kasey", font("handwriting", 104), (196, 60, 74, 255)); text(d, (256, 288), "+ Tommy", font("handwriting", 88), (196, 60, 74, 255))
    LN(d, [(196, 300), (366, 280)], INK, 10); text(d, (270, 356), "Mark", font("handwriting", 66), INK)
    return im


def plate(t, sub, col=(38, 66, 120, 255)):
    """Emaliowana tabliczka: wypukły rant, nity, odpryski z rdzą."""
    z = seed_of(t, sub); im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); R(d, 14, 116, 498, 396, mix(col, (0, 0, 0), .45), 34); R(d, 18, 118, 494, 390, mix(col, (255, 255, 255), .16), 31); R(d, 22, 123, 490, 388, col, 28); im = shade(im, .20); d = ImageDraw.Draw(im)
    R(d, 34, 136, 478, 376, None, 20, outline=CREAM, width=6 * K); R(d, 43, 145, 469, 367, None, 14, outline=mix(col, CREAM, .45), width=2 * K)
    fam = ("plakat", "wysoki", "szablon", "gruby", "wojsko")[z % 5]; shout(im, (256, 224 if sub else 254), t, fam, 150 if len(t) < 5 else 104, CREAM, mix(col, (0, 0, 0), .55), 372)
    if sub:
        d = ImageDraw.Draw(im); LN(d, [(96, 292), (236, 292)], mix(col, CREAM, .6), 3); LN(d, [(276, 292), (416, 292)], mix(col, CREAM, .6), 3); PG(d, [(256, 284), (264, 292), (256, 300), (248, 292)], CREAM); say(im, (256, 330), sub, "wysoki", 56, CREAM, 384)
    im = aged(im, z, "tin")
    for i, x in enumerate((60, 452)):
        screw(im, x, 256, z + i * 61, 8)
    return im


STAIRS = [
    lambda: floor_no(1), lambda: floor_no(2), lambda: floor_no(3), lambda: floor_no(4),
    lambda: notice("ELEVATOR", [("Broken.", 84), ("Never was.", 84), ("Never will be.", 84), "the management"], RED, 1),
    lambda: notice("QUIET!", ["Stop slamming", "the doors.", "No dragging", "couches at night.", "The guy in 7"], (40, 60, 120, 255), 2),
    lost_cat,
    lambda: notice("STAIR CLEANING", ["Mon: Karen", "Tue: Karen", "Wed: Karen", "Thu: Karen", ("(I have a lawyer)", 54)], (58, 92, 78, 255), 3, 58),
    tearoff, graffiti,
    lambda: plate("13", "THE SMITHS"), lambda: plate("24", "Regret Ave"),
    lambda: plate("NO BALL GAMES", "no mind games either", (150, 36, 34, 255)), lambda: plate("BASEMENT", "don't look down there", (70, 66, 62, 255)),
    lambda: notice("HOA MEETING", ["Topic: elevator.", "Verdict: no.", ("Donuts: gone.", 62)], (150, 96, 30, 255), 4),
    lambda: plate("WARNING", "step (74 of them)", (196, 130, 20, 255)),
]
def big(t, sub=None, col=(38, 66, 120, 255)):
    """Wielki znak malowany od szablonu na betonie."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    text(d, (256, 230 if sub else 256), t, font("hud", 330 if len(t) < 2 else 200), col)
    if sub:
        text(d, (256, 430), sub, font("hud", 64), col)
    return im


def disco():
    im = sheet((52, 34, 92, 255), (70, 14, 442, 498))
    im = im[0] if isinstance(im, tuple) else im
    d = ImageDraw.Draw(im)
    for i in range(9):
        a = math.tau * i / 9
        PG(d, [(256, 236), (256 + 330 * math.cos(a), 236 + 330 * math.sin(a)), (256 + 330 * math.cos(a + .30), 236 + 330 * math.sin(a + .30))], (112, 58, 140, 255))
    for x0, y0, x1, y1 in ((0, 0, 70, 512), (442, 0, 512, 512), (0, 0, 512, 14), (0, 498, 512, 512)):
        d.rectangle([v * K for v in (x0, y0, x1, y1)], fill=(0, 0, 0, 0))
    E(d, 256, 236, 92, 92, (222, 214, 226, 255))
    for j in range(-3, 4):
        w = math.sqrt(max(0, 92 ** 2 - (j * 26) ** 2))
        LN(d, [(256 - w, 236 + j * 26), (256 + w, 236 + j * 26)], (150, 130, 168, 255), 4)
        LN(d, [(256 + j * 26, 236 - w), (256 + j * 26, 236 + w)], (150, 130, 168, 255), 4)
    text(d, (256, 88), "DISCO", font("hud", 62), (250, 206, 90, 255))
    text(d, (256, 388), "in the laundry", font("handwriting", 78), CREAM); text(d, (256, 452), "entry: 1 detergent", font("handwriting", 50), CREAM)
    return im


def smiley():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = (40, 40, 48, 255)
    LN(d, [(256 + 190 * math.cos(t), 256 + 186 * math.sin(t)) for t in (math.tau * i / 50 for i in range(52))], c, 16)
    E(d, 190, 206, 18, 26, c); E(d, 322, 206, 18, 26, c)
    LN(d, [(256 + 104 * math.cos(t), 270 + 92 * math.sin(t)) for t in (math.pi * i / 24 for i in range(25))], c, 16)
    return im


NAVY = (40, 60, 120, 255)
BLOCK = [
    lambda: big("P", "lobby"), lambda: big("1"), lambda: big("2"), lambda: big("3"), lambda: big("4"),
    lambda: plate("900 lbs", "max 1 piano", (150, 36, 34, 255)),
    lambda: notice("ELEVATOR", [("It works.", 84), ("It lies.", 84), ("It works.", 84), "(knock on wood)"], NAVY, 21),
    lambda: notice("WARNING", ["If it stops,", "punch the panel.", "Three times.", "Not the mirror!"], RED, 22),
    disco, smiley,
    lambda: plate("24 B", "stairwell III", NAVY), lambda: plate("TRASH CHUTE", "no couches. or bodies", (70, 66, 62, 255)),
    lambda: notice("WHO", ["keeps a bike", "in the hallway?", ("It's on eBay now.", 58), "(cheap)"], (58, 92, 78, 255), 23),
    lambda: notice("HOT WATER", ["Mon: no", "Tue: no", "Wed: maybe", "Thu: lava!", "Fri: see Mon"], NAVY, 24, 58),
    lambda: big("THE HOOD", "RULES", (176, 48, 60, 255)), lambda: plate("FOOTBALL", "1 window = $50", (196, 130, 20, 255)),
]
def door_no(n, area):
    """Modna tabliczka na drzwiach klitki: szczotkowana blacha, cyfra większa niż mieszkanie."""
    z = seed_of(n, area); im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); R(d, 86, 40, 426, 472, (18, 18, 22, 255), 30); R(d, 90, 42, 422, 466, (74, 76, 84, 255), 28); R(d, 94, 47, 418, 464, (40, 42, 48, 255), 25); im = shade(im, .30, False); R(ImageDraw.Draw(im), 108, 62, 404, 448, None, 16, outline=(206, 164, 72, 255), width=3 * K)
    shout(im, (256, 196), n, "plakat", 250, (246, 196, 72, 255), (130, 74, 20, 255), 260, 10); LN(ImageDraw.Draw(im), [(140, 326), (372, 326)], (206, 164, 72, 255), 3); say(im, (256, 382), area, "wysoki", 98, CREAM, 270); return aged(im, z, "print")


def banner(lines, bg, ink=CREAM):
    """Szyld: blacha albo malowana płyta z ramką, nagłówek z głębią, reszta kapitalikami i pismem."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); z = seed_of(*[q[1] for q in lines]); r = random.Random(z)
    if len(bg) > 3 and bg[3] == 0:                                       # sam szablon, bez tła
        for y, t, s, f, c in lines:
            say(im, (256, y), t, "szablon", s * 1.05, c or ink)
        return im
    dark = bright(bg) < 128; low, high = mix(bg, (0, 0, 0), .40), mix(bg, (255, 255, 255), .22); R(d, 10, 90, 502, 422, low, 18); R(d, 13, 91, 499, 416, high, 16); R(d, 17, 96, 495, 414, bg, 13); im = shade(im, .18); d = ImageDraw.Draw(im); tint = next((q[4] for q in lines if q[4]), None) or ink; edge = mix(bg, tint if abs(bright(tint) - bright(bg)) > 50 else ink, .75)
    if z % 3 == 0:                                                       # ramki: podwójna, z wciętymi rogami, pasy ostrzegawcze
        R(d, 28, 107, 484, 403, None, 9, outline=edge, width=4 * K); R(d, 36, 115, 476, 395, None, 6, outline=mix(bg, edge, .5), width=2 * K)
    elif z % 3 == 1:
        q = 22; p = [(28 + q, 107), (484 - q, 107), (484 - q, 107 + q), (484, 107 + q), (484, 403 - q), (484 - q, 403 - q), (484 - q, 403), (28 + q, 403), (28 + q, 403 - q), (28, 403 - q), (28, 107 + q), (28 + q, 107 + q), (28 + q, 107)]; LN(d, p, edge, 5)
        for x, y in ((38, 117), (474, 117), (38, 393), (474, 393)):
            PG(d, [(x, y - 7), (x + 7, y), (x, y + 7), (x - 7, y)], edge)
    else:
        for y in (110, 402):
            LN(d, [(30, y), (482, y)], edge, 6); LN(d, [(30, y + (8 if y < 200 else -8)), (482, y + (8 if y < 200 else -8))], mix(bg, edge, .5), 2)
    fams = ("plakat", "gruby", "wysoki", "komiks", "wojsko", "szablon"); fam = fams[z // 3 % 6]; script = ("pismo", "pedzel")[z // 18 % 2]
    for y, t, s, f, c in lines:
        c = c or ink; y = 256 + (y - 256) * .94 + 2
        if f == "hud" and s >= 66:
            up = {"plakat": 1.04, "gruby": 1.08, "wysoki": 1.42, "komiks": 1.30, "wojsko": 1.12, "szablon": 1.16}[fam]; shout(im, (256, y - 2), t, fam, s * up, c, mix(bg, (0, 0, 0), .55) if bright(c) > 110 or dark else mix(bg, c, .45), 430, 7, None if dark or bright(c) > 110 else mix(bg, (255, 255, 255), .35))
        elif f == "hud":
            say(im, (256, y), t, "wysoki", s * 1.22, c, 420)
        else:
            say(im, (256, y), t, script, s * (.92 if script == "pismo" else 1.0), c, 424)
    kind = "tin" if z % 5 < 3 else "print"; im = aged(im, z, kind)
    if kind == "tin" and z % 3 != 1:
        for i, (x, y) in enumerate(((30, 109), (482, 109), (30, 401), (482, 401))):
            screw(im, x, y, z + i * 47, 7)
    return im


def flat_plan():
    """Rzut klitki: wszystko w jednym pomieszczeniu, opisane jak pałac."""
    im, d = sheet((246, 242, 232, 255), (40, 20, 472, 492))
    text(d, (256, 60), "LUXURY 97 SQ FT", font("hud", 46), (36, 38, 42, 255))
    R(d, 86, 100, 426, 440, (222, 232, 226, 255), 0, outline=(36, 38, 42, 255), width=10 * K)
    c = (120, 130, 130, 255)
    R(d, 104, 118, 214, 178, (242, 190, 60, 255), 8); text(d, (159, 148), "kitchen", font("hud", 26), (36, 38, 42, 255))
    R(d, 226, 118, 306, 198, (150, 200, 214, 255), 8); text(d, (266, 158), "SPA", font("hud", 30), (36, 38, 42, 255))
    R(d, 318, 118, 408, 208, (214, 150, 140, 255), 8); text(d, (363, 163), "lounge", font("hud", 28), (36, 38, 42, 255))
    R(d, 104, 230, 200, 420, (150, 170, 210, 255), 8); text(d, (152, 325), "bedroom", font("hud", 26), (36, 38, 42, 255), 90)
    text(d, (308, 300), "ballroom", font("handwriting", 46), c); text(d, (308, 350), "(12 inches)", font("handwriting", 40), c)
    d.rectangle([330 * K, 428 * K, 400 * K, 446 * K], fill=(246, 242, 232, 255))
    text(d, (256, 466), "artist was high", font("hud", 24), c)
    return im


INKD = (36, 38, 42, 255)
YEL = (242, 190, 60, 255)
MICRO = [
    lambda: door_no("1", "97 sq ft"), lambda: door_no("2", "91 sq ft"), lambda: door_no("3", "97 sq ft"), lambda: door_no("4", "75 sq ft"), lambda: door_no("5", "97 sq ft"),
    lambda: banner([(175, "THE HOLE", 150, "hud", None), (300, "RESIDENCES", 74, "hud", YEL), (376, "micro living, macro rent", 34, "hud", None)], INKD),
    lambda: banner([(170, "FROM 97 SQ FT", 120, "hud", INKD), (280, "30 years of debt included", 46, "hud", INKD), (356, "act now, regret later!", 64, "handwriting", (176, 40, 40, 255))], YEL),
    flat_plan,
    lambda: banner([(200, "SOLD OUT", 88, "hud", None), (320, "(we can't believe it either)", 52, "handwriting", None)], (176, 40, 40, 255)),
    lambda: notice("HOUSE RULES", ["Do not spread", "your arms.", "Guests: max 1", ("(a thin one).", 62)], INKD, 31),
    lambda: notice("HOT DEAL", ["Parking spot", "now bigger", "than your", "apartment!"], (196, 130, 20, 255), 32),
    lambda: plate("SPA", "toilet with kitchen", (52, 110, 120, 255)),
    lambda: notice("NEIGHBOR!", ["I can hear", "you think.", "Think quieter.", ("no. 4", 60)], (58, 92, 78, 255), 33),
    lambda: banner([(190, "HOME", 130, "hud", None), (330, "is where the couch fits", 44, "handwriting", None)], (92, 120, 104, 255)),
    lambda: plate("FUSE BOX", "kettle OR lights", (150, 36, 34, 255)),
    lambda: banner([(200, "SALES OFFICE", 58, "hud", None), (310, "enter one at a time", 60, "handwriting", YEL)], INKD),
]

def beach():
    """Widok za dolara: plaża na rolecie, z zagiętym rogiem i plamą po kawie."""
    im, d = sheet((126, 206, 226, 255), (4, 4, 508, 508))
    for i in range(9):
        R(d, 4, 4 + i * 26, 508, 32 + i * 26, (112 + i * 12, 200 + i * 4, 228, 255))
    E(d, 392, 104, 50, 50, (255, 226, 120, 255)); E(d, 392, 104, 40, 40, (255, 240, 170, 255))
    for x, y, k in ((110, 82, 1.0), (240, 132, .7)):
        for a, b, r in ((-44, 8, 24), (-14, -8, 32), (24, 0, 28), (52, 10, 18)):
            E(d, x + a * k, y + b * k, r * k, r * k * .8, (250, 252, 250, 255))
    R(d, 4, 236, 508, 340, (38, 142, 178, 255))
    for i in range(5):
        LN(d, [(4 + j * 24, 256 + i * 17 + 5 * math.sin(j * 1.3 + i)) for j in range(22)], (104, 198, 214, 255), 3)
    PG(d, [(4, 344), (120, 326), (260, 340), (400, 322), (508, 336), (508, 508), (4, 508)], (244, 212, 148, 255))
    LN(d, [(4, 342), (120, 324), (260, 338), (400, 320), (508, 334)], (252, 250, 240, 255), 9)
    LN(d, [(96, 470), (106, 390), (128, 310), (164, 236)], (140, 92, 52, 255), 17)
    for a in range(7):
        t = -2.9 + a * .52; q = [(164 + 104 * f * math.cos(t), 236 + 104 * f * math.sin(t) + 58 * f * f) for f in (0, .35, .7, 1)]
        LN(d, q, (44, 124, 70, 255), 17); LN(d, q, (78, 164, 84, 255), 6)
    PG(d, [(292, 356), (366, 314), (440, 356)], (222, 66, 56, 255)); PG(d, [(340, 356), (366, 314), (392, 356)], CREAM); LN(d, [(366, 314), (366, 440)], (240, 240, 236, 255), 6)
    PG(d, [(300, 440), (420, 418), (446, 434), (326, 458)], (62, 128, 190, 255))
    d.arc([330 * K, 392 * K, 470 * K, 500 * K], 20, 330, fill=(150, 96, 48, 90), width=7 * K)
    PG(d, [(508, 4), (438, 4), (508, 74)], (232, 226, 210, 255)); LN(d, [(438, 4), (508, 74)], (150, 140, 120, 255), 4)
    return im


def tenant():
    """Lokator miesiąca: złota rybka."""
    im = notice("TENANT", ["", "", "", ("of the month: Gary", 48), ("pays on time. has gills.", 40)], (58, 92, 78, 255), 71); d = ImageDraw.Draw(im)
    R(d, 156, 142, 356, 322, (150, 208, 220, 255), 14); E(d, 246, 234, 56, 38, (240, 136, 40, 255)); PG(d, [(292, 234), (338, 196), (330, 234), (338, 272)], (226, 104, 30, 255)); PG(d, [(236, 200), (276, 172), (270, 206)], (226, 104, 30, 255))
    E(d, 216, 224, 13, 13, CREAM); E(d, 213, 225, 6, 6, INKD); LN(d, [(200, 246), (212, 252), (224, 248)], INKD, 4); R(d, 226, 266, 268, 280, (178, 40, 40, 255), 4)
    return im


def rent():
    im, d = sheet((250, 250, 246, 255), (14, 30, 498, 482))
    text(d, (256, 72), "RENT vs. SPACE", font("hud", 50), INKD); LN(d, [(60, 120), (60, 420), (460, 420)], INKD, 8)
    LN(d, [(70, 398), (160, 372), (240, 316), (330, 214), (436, 130)], (200, 50, 46, 255), 16); PG(d, [(456, 108), (450, 158), (412, 130)], (200, 50, 46, 255))
    LN(d, [(70, 150), (170, 190), (260, 292), (350, 372), (440, 408)], (58, 122, 176, 255), 16)
    text(d, (290, 160), "rent", font("handwriting", 56), (200, 50, 46, 255)); text(d, (150, 262), "you", font("handwriting", 56), (58, 122, 176, 255)); text(d, (256, 452), "source: your wallet", font("handwriting", 38), INKD)
    return im


def tape(t, sub):
    """Napis z szablonu na podłodze (samo tło jest przezroczyste)."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    text(d, (256, 210), t, font("hud", 120), CREAM, w=480); text(d, (256, 318), sub, font("hud", 62), CREAM, w=440)
    return im


MICRO2 = [
    lambda: banner([(176, "GYM", 150, "hud", YEL), (290, "1 member at a time", 50, "hud", None), (360, "no breathing during sets", 42, "handwriting", None)], INKD),
    lambda: banner([(176, "LIBRARY", 110, "hud", INKD), (280, "all our book", 56, "hud", (150, 38, 34, 255)), (356, "(yes, book)", 50, "handwriting", INKD)], (240, 214, 150, 255)),
    lambda: banner([(176, "CO-WORKING", 88, "hud", None), (280, "desk for 1 elbow", 52, "hud", YEL), (356, "wi-fi: ask your parents", 42, "handwriting", None)], (44, 98, 118, 255)),
    lambda: banner([(176, "LAUNDRY", 110, "hud", None), (280, "look up", 64, "hud", YEL), (356, "not our fault if it drips", 42, "handwriting", None)], (66, 106, 160, 255)),
    lambda: banner([(176, "BIKE ROOM", 96, "hud", INKD), (280, "look up again", 56, "hud", (150, 38, 34, 255)), (356, "bring a ladder", 50, "handwriting", INKD)], YEL),
    lambda: banner([(172, "CAPSULE DELUXE", 74, "hud", YEL), (262, "21 sq ft from $1,900", 48, "hud", None), (346, "like a coffin, but with bills", 44, "handwriting", None)], INKD),
    lambda: banner([(190, "VIEW $1", 124, "hud", INKD), (310, "per minute. sky is extra", 46, "handwriting", (150, 38, 34, 255))], (130, 208, 226, 255)),
    beach,
    lambda: plate("PRIVATE BEACH", "2 sq ft. no running", (196, 116, 40, 255)),
    lambda: banner([(178, "FOR RENT", 104, "hud", None), (282, "smells like Kevin", 52, "hud", YEL), (356, "Kevin not included", 48, "handwriting", None)], (176, 40, 40, 255)),
    lambda: notice("SHHH!", ["I'm in a", "very important", "meeting.", ("(asleep)", 58)], (92, 66, 140, 255), 73),
    lambda: notice("NO GUESTS", ["Also no pets,", "no cooking,", "no dreams", "over 5 ft long."], INKD, 74, 58),
    lambda: tape("BALLROOM", "max. 1/2 couple"),
    lambda: tape("BEDROOM", "see also: kitchen"),
    tenant,
    rent,
]

def growth():
    """Wykres wzrostu, tylko w drugą stronę."""
    im, d = sheet((250, 250, 246, 255), (14, 30, 498, 482))
    text(d, (256, 72), "OUR GROWTH", font("hud", 56), INKD)
    LN(d, [(60, 120), (60, 420), (460, 420)], INKD, 8)
    LN(d, [(70, 150), (150, 165), (205, 140), (270, 270), (340, 330), (440, 408)], (200, 50, 46, 255), 16)
    PG(d, [(456, 424), (410, 414), (440, 374)], (200, 50, 46, 255))
    text(d, (345, 200), "launch party", font("handwriting", 44), (90, 100, 110, 255))
    text(d, (256, 452), "January ... bailiff", font("hud", 30), (90, 100, 110, 255))
    return im


def org():
    """Struktura firmy: siedmiu prezesów i jeden stażysta."""
    im, d = sheet((246, 242, 232, 255), (14, 14, 498, 498))
    text(d, (256, 54), "OUR TEAM", font("hud", 54), INKD)
    LN(d, [(256, 150), (256, 390)], INKD, 5); LN(d, [(90, 220), (422, 220)], INKD, 5); LN(d, [(90, 220), (90, 260)], INKD, 5); LN(d, [(422, 220), (422, 260)], INKD, 5)
    c = ((242, 190, 60, 255), (150, 200, 214, 255), (214, 150, 140, 255), (160, 196, 150, 255))
    for (x, y, t), k in zip(((256, 130, "CEO"), (90, 270, "CTO"), (256, 270, "CFO"), (422, 270, "CXO")), c):
        R(d, x - 68, y - 34, x + 68, y + 34, k, 14); text(d, (x, y), t, font("hud", 44), INKD)
    R(d, 106, 372, 406, 452, (230, 226, 214, 255), 14, outline=INKD, width=4 * K)
    text(d, (256, 398), "unpaid intern", font("hud", 38), INKD); text(d, (256, 432), "(does the work)", font("handwriting", 36), INKD)
    return im


def kanban():
    im, d = sheet((236, 240, 242, 255), (6, 40, 506, 472))
    c = ((250, 214, 90, 255), (246, 160, 170, 255), (150, 214, 190, 255), (150, 196, 236, 255))
    for i, (t, n) in enumerate((("IDEAS", 9), ("DOING", 1), ("DONE", 0))):
        x = 12 + i * 164
        text(d, (x + 80, 76), t, font("hud", 34), INKD)
        if i:
            LN(d, [(x, 56), (x, 456)], (150, 156, 160, 255), 4)
        for k in range(n):
            a, b = x + 10 + (k % 3) * 49, 112 + (k // 3) * 78 + (k % 2) * 8
            R(d, a, b, a + 44, b + 54, c[(k * 5 + i) % 4], 3)
            for q in range(3):
                LN(d, [(a + 7, b + 14 + q * 12), (a + 36 - q * 6, b + 14 + q * 12)], (90, 90, 96, 255), 3)
    text(d, (420, 280), "soon!", font("handwriting", 46), (120, 126, 130, 255), 14, im)
    return im


def seized():
    """Naklejka komornika."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R(d, 20, 130, 492, 382, (246, 240, 224, 255), 10, outline=RED, width=12 * K)
    text(d, (256, 218), "SEIZED", font("hud", 126), RED); text(d, (256, 330), "do not breathe on it", font("hud", 38), INKD)
    return im


VIO = (104, 76, 150, 255)
START = [
    lambda: banner([(170, "STAPLR", 98, "hud", None), (265, "Uber for staplers", 48, "hud", YEL), (350, "pre-revenue, post-shame", 50, "handwriting", None)], VIO),
    lambda: banner([(170, "FAIL FAST", 68, "hud", INKD), (260, "FAIL EXPENSIVE", 68, "hud", INKD), (356, "our founder, from Bali", 48, "handwriting", None)], YEL),
    growth, org, kanban, seized,
    lambda: plate("FISHBOWL", "meetings about meetings", (40, 104, 130, 255)),
    lambda: plate("SERVER ROOM", "and restroom", (74, 80, 92, 255)),
    lambda: plate("CHILL ZONE", "max 4 minutes, we count", (58, 120, 92, 255)),
    lambda: plate("THE CEO", "and CFO, CTO and driver", VIO),
    lambda: notice("FRUIT DAY!", ["Instead of raises.", "Today: half", "a lemon", ("(shared).", 56)], (196, 130, 20, 255), 41),
    lambda: notice("WI-FI", ["network: UNICORN", "password:", "ipo_next_year", ("(seriously)", 56)], VIO, 42, 54),
    lambda: banner([(180, "DAYS WITHOUT LAYOFFS", 54, "hud", None), (310, "0", 190, "hud", YEL)], INKD),
    lambda: notice("DEAR BAILIFF", ["The espresso", "machine is leased.", "The unicorn", "is rented too."], RED, 43),
    lambda: banner([(200, "THINK IN THE CLOUD", 56, "hud", None), (320, "(the bills live on earth)", 44, "handwriting", None)], (70, 130, 170, 255)),
    lambda: notice("KITCHEN", ["Whoever ate", "my yogurt", "now owns", ("1% equity.", 58)], (58, 92, 78, 255), 44),
]

def suit(d, cx=256, top=30, col=(58, 70, 96, 255)):
    """Kartonowy inwestor: garnitur, uścisk dłoni i dziura zamiast twarzy."""
    PG(d, [(cx - 74, top + 118), (cx + 74, top + 118), (cx + 92, top + 160), (cx + 70, top + 268), (cx - 70, top + 268), (cx - 92, top + 160)], col)
    PG(d, [(cx - 62, top + 262), (cx - 6, top + 262), (cx - 10, top + 432), (cx - 54, top + 432)], (46, 56, 80, 255)); PG(d, [(cx + 62, top + 262), (cx + 6, top + 262), (cx + 10, top + 432), (cx + 54, top + 432)], (46, 56, 80, 255))
    PG(d, [(cx - 24, top + 116), (cx + 24, top + 116), (cx, top + 196)], CREAM); PG(d, [(cx - 9, top + 122), (cx + 9, top + 122), (cx + 13, top + 178), (cx, top + 196), (cx - 13, top + 178)], (178, 40, 40, 255))
    LN(d, [(cx - 80, top + 140), (cx - 108, top + 210), (cx - 84, top + 262)], col, 34); LN(d, [(cx + 80, top + 140), (cx + 112, top + 196), (cx + 150, top + 178)], col, 34)
    E(d, cx - 82, top + 270, 17, 17, (240, 192, 158, 255)); E(d, cx + 166, top + 172, 19, 16, (240, 192, 158, 255))
    E(d, cx, top + 62, 50, 58, (240, 192, 158, 255)); PG(d, [(cx - 52, top + 56), (cx - 44, top + 6), (cx + 6, top - 8), (cx + 48, top + 8), (cx + 52, top + 56), (cx + 34, top + 26), (cx - 30, top + 30)], (92, 62, 40, 255))
    E(d, cx, top + 72, 34, 38, (28, 30, 36, 255)); text(d, (cx, top + 74), "?", font("hud", 62), YEL)
    PG(d, [(cx - 66, top + 426), (cx - 4, top + 426), (cx - 4, top + 446), (cx - 74, top + 446)], INKD); PG(d, [(cx + 66, top + 426), (cx + 4, top + 426), (cx + 4, top + 446), (cx + 74, top + 446)], INKD)
    PG(d, [(cx - 52, top + 150), (cx - 30, top + 146), (cx - 34, top + 164)], (250, 214, 92, 255))


def investor():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); suit(d); a = im.split()[3].filter(ImageFilter.MaxFilter(2 * (5 * K // 2) + 1)); b = Image.new("RGBA", (W, W), CREAM); b.putalpha(a); b.alpha_composite(im); return b


def bali():
    """Prezes na łączach: hamak, palma, okulary i zamrożony obraz."""
    im, d = sheet((116, 200, 222, 255), (0, 0, 512, 512))
    for i in range(6):
        R(d, 0, i * 34, 512, 36 + i * 34, (106 + i * 12, 192 + i * 6, 224, 255))
    R(d, 0, 204, 512, 280, (40, 146, 178, 255)); R(d, 0, 272, 512, 512, (244, 212, 148, 255)); E(d, 420, 84, 40, 40, (255, 232, 130, 255))
    LN(d, [(70, 420), (84, 300), (118, 176)], (140, 92, 52, 255), 22)
    for a in range(7):
        t = -2.9 + a * .5; LN(d, [(118 + 108 * f * math.cos(t), 176 + 108 * f * math.sin(t) + 60 * f * f) for f in (0, .35, .7, 1)], (52, 136, 74, 255), 18)
    PG(d, [(150, 512), (176, 400), (250, 372), (330, 372), (404, 400), (430, 512)], (226, 90, 70, 255))
    for x, y in ((206, 430), (300, 416), (370, 450), (256, 480), (330, 490)):
        E(d, x, y, 14, 14, YEL); E(d, x, y, 6, 6, CREAM)
    R(d, 262, 330, 318, 392, (226, 160, 118, 255), 14); E(d, 290, 268, 74, 86, (238, 174, 132, 255)); PG(d, [(212, 262), (214, 190), (262, 158), (330, 160), (368, 194), (368, 262), (346, 214), (292, 204), (236, 216)], (222, 182, 96, 255))
    R(d, 226, 240, 284, 278, INKD, 12); R(d, 298, 240, 356, 278, INKD, 12); LN(d, [(282, 252), (300, 252)], INKD, 7); PG(d, [(236, 246), (252, 246), (240, 270)], (110, 130, 160, 255)); PG(d, [(308, 246), (324, 246), (312, 270)], (110, 130, 160, 255))
    E(d, 292, 312, 26, 17, (150, 40, 44, 255)); R(d, 268, 298, 316, 310, CREAM, 4)
    for y in (120, 226, 330, 418):                       # szarpnięty obraz
        q = im.crop((0, y * K, W, (y + 12) * K)); im.paste(q, (18 * K, y * K))
    d = ImageDraw.Draw(im); R(d, 96, 410, 416, 486, INKD, 14); text(d, (256, 448), "you're on mute", font("hud", 46), CREAM, w=296); R(d, 18, 18, 134, 62, RED, 10); text(d, (76, 40), "LIVE-ish", font("hud", 30), CREAM, w=106)
    return im


def dollar():
    """Pierwszy zarobiony dolar w ramce."""
    im, d = sheet((236, 228, 208, 255), (4, 4, 508, 508))
    R(d, 60, 130, 452, 316, (118, 160, 112, 255), 8); R(d, 76, 146, 436, 300, None, 6, outline=(226, 238, 214, 255), width=5 * K); E(d, 256, 222, 56, 66, (226, 238, 214, 255)); text(d, (256, 224), "$", font("hud", 100), (70, 112, 70, 255))
    for x, y in ((106, 176), (406, 176), (106, 272), (406, 272)):
        text(d, (x, y), "1", font("hud", 46), (226, 238, 214, 255), w=60)
    text(d, (256, 372), "OUR FIRST DOLLAR", font("hud", 48), INKD, w=420); text(d, (256, 436), "(we owe it back)", font("handwriting", 52), RED, w=420)
    return im


def markets():
    """Mapa podboju świata: chorągiewki wszędzie, tylko nie tam, gdzie są klienci."""
    im, d = sheet((150, 200, 216, 255), (4, 4, 508, 508)); g_ = (126, 164, 108, 255)
    for p in ([(40, 150), (110, 120), (180, 140), (170, 200), (120, 230), (128, 262), (90, 236), (56, 200)], [(130, 270), (180, 276), (196, 320), (160, 400), (140, 372)], [(230, 140), (290, 116), (320, 150), (286, 196), (236, 190)], [(236, 210), (310, 206), (336, 262), (300, 360), (268, 330), (240, 262)], [(300, 110), (420, 96), (476, 140), (460, 210), (400, 246), (350, 226), (326, 170)], [(396, 330), (460, 318), (474, 366), (420, 386)]):
        PG(d, p, g_)
    for i, (x, y) in enumerate(((84, 178), (160, 330), (264, 156), (286, 270), (392, 160), (440, 352), (210, 420), (340, 400))):
        LN(d, [(x, y), (x, y - 40)], INKD, 4); PG(d, [(x, y - 42), (x + 30, y - 32), (x, y - 20)], (VIO, RED, YEL)[i % 3])
    R(d, 4, 4, 508, 74, VIO); text(d, (256, 40), "WORLD DOMINATION", font("hud", 46), CREAM); text(d, (256, 470), "customers so far: my mom", font("handwriting", 46), INKD)
    return im


def chalk():
    """Obrys jogurtu kredą i tabliczka z dowodem."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = (250, 250, 246, 255)
    LN(d, [(150, 150), (176, 380), (320, 380), (346, 150), (150, 150)], c, 16); LN(d, [(134, 150), (362, 150), (362, 118), (134, 118), (134, 150)], c, 16); LN(d, [(320, 118), (392, 40), (416, 58)], c, 14)
    for x, y, r in ((398, 330, 26), (430, 380, 16), (96, 300, 20)):
        E(d, x, y, r, r * .7, (246, 200, 214, 255))
    text(d, (248, 452), "died: Tuesday", font("handwriting", 62), c, w=420); return im


START2 = [
    lambda: banner([(172, "OUR FLEET", 104, "hud", YEL), (272, "20 staplers. 19 jammed.", 50, "hud", None), (352, "surge pricing on Mondays", 46, "handwriting", None)], VIO),
    lambda: banner([(176, "CRY POD", 118, "hud", None), (282, "10 min max", 58, "hud", YEL), (354, "tissues: $2 each", 48, "handwriting", None)], (40, 104, 130, 255)),
    lambda: banner([(178, "EXIT STRATEGY", 80, "hud", INKD), (276, "founders first", 56, "hud", (150, 38, 34, 255)), (350, "(keep your arms and equity inside)", 40, "handwriting", INKD)], YEL),
    investor,
    lambda: notice("5-YEAR PLAN", ["1. raise money", "2. move to Bali", "3. ???", "4. sue everyone"], VIO, 81, 58),
    bali,
    lambda: banner([(184, "CEO-BOT", 112, "hud", None), (292, "speaks fluent synergy", 48, "hud", YEL), (356, "do not feed it ideas", 44, "handwriting", None)], INKD),
    lambda: banner([(172, "CEREAL BAR", 96, "hud", INKD), (270, "breakfast, lunch", 52, "hud", (150, 38, 34, 255)), (346, "& severance package", 54, "handwriting", INKD)], (240, 214, 150, 255)),
    lambda: banner([(172, "BRAINSTORM PIT", 74, "hud", None), (266, "lost inside: 3 interns", 50, "hud", YEL), (346, "if found, promote", 50, "handwriting", None)], (196, 70, 110, 255)),
    chalk,
    dollar,
    lambda: banner([(166, "VALUATION", 84, "hud", None), (272, "$1 BILLION", 96, "hud", YEL), (362, "source: vibes", 54, "handwriting", None)], (52, 110, 62, 255)),
    lambda: banner([(200, "STAPLR", 128, "hud", None), (318, "please take a staple", 54, "handwriting", YEL)], VIO),
    lambda: plate("INVESTOR", "life-size. the real one left", (74, 80, 92, 255)),
    markets,
    lambda: plate("CRIME SCENE", "yogurt, 1% equity", (178, 40, 40, 255)),
]


def label(title, year, what):
    """Tabliczka przy eksponacie: tytuł, rok i technika."""
    im, d = sheet((250, 248, 242, 255), (40, 130, 472, 382))
    f = fit(d, "hud", 60, title, 390)
    d.text((66 * K, 188 * K), title, font=f, fill=INKD, anchor="lm")
    d.text((66 * K, 252 * K), year, font=font("hud", 36), fill=(120, 124, 130, 255), anchor="lm")
    d.text((66 * K, 324 * K), what, font=fit(d, "handwriting", 50, what, 390), fill=(90, 94, 100, 255), anchor="lm")
    return im


def abstract(k):
    """Bohomaz za grube pieniądze (cała kratka, bez marginesu)."""
    r = random.Random(40 + k)
    if k == 0:                                     # wielkie plamy i chlapnięcia
        im = Image.new("RGBA", (W, W), (244, 236, 218, 255)); d = ImageDraw.Draw(im)
        for x, y, a, b, c in ((150, 170, 170, 130, (232, 92, 60, 255)), (360, 300, 160, 190, (44, 86, 150, 255)), (190, 400, 130, 90, (242, 190, 60, 255)), (400, 90, 90, 70, (40, 40, 46, 255))):
            PG(d, [(x + a * math.cos(t) * (1 + .16 * math.sin(3 * t + x)), y + b * math.sin(t) * (1 + .14 * math.cos(4 * t + y))) for t in (math.tau * i / 60 for i in range(60))], c)
        for i in range(9):
            y = 60 + i * 48
            LN(d, [(q, y + 26 * math.sin(q / 60 + i * 1.7)) for q in range(20 + i * 12, 330 + (i * 53) % 170, 8)], ((40, 40, 46, 255), (246, 160, 170, 255), (250, 250, 244, 255))[i % 3], 5 + i % 4 * 4)
        for i in range(70):
            x, y, q = r.uniform(10, 500), r.uniform(10, 500), r.uniform(2, 9)
            E(d, x, y, q, q, ((40, 40, 46, 255), (232, 92, 60, 255), (250, 250, 244, 255))[i % 3])
    elif k == 1:                                   # kostka w czerni i kolorach
        im = Image.new("RGBA", (W, W), (248, 246, 238, 255)); d = ImageDraw.Draw(im)
        for x0, y0, x1, y1, c in ((0, 0, 170, 210, (226, 70, 50, 255)), (330, 340, 512, 512, (40, 84, 160, 255)), (170, 400, 330, 512, (246, 200, 60, 255)), (400, 0, 512, 90, (246, 200, 60, 255)), (0, 330, 80, 512, (40, 84, 160, 255))):
            R(d, x0, y0, x1, y1, c)
        for x0, y0, x1, y1 in ((162, 0, 178, 512), (322, 0, 338, 512), (0, 202, 512, 218), (0, 322, 330, 338), (322, 332, 512, 348), (162, 392, 330, 408), (392, 0, 408, 210), (322, 82, 512, 98), (72, 330, 88, 512)):
            R(d, x0, y0, x1, y1, (30, 32, 36, 255))
    else:                                          # biały na białym, z odciskiem palca
        im = Image.new("RGBA", (W, W), (246, 244, 238, 255)); d = ImageDraw.Draw(im)
        R(d, 90, 80, 430, 420, (252, 251, 248, 255), 6)
        for i in range(6):
            d.arc([(396 - i * 7) * K, (396 - i * 9) * K, (416 + i * 7) * K, (424 + i * 9) * K], 20 * i, 300 + 9 * i, fill=(168, 160, 150, 255), width=3 * K)
    return im


ART = [
    lambda: banner([(180, "GALLERY OF NOTHING", 76, "hud", None), (272, "modern art, medieval prices", 48, "hud", YEL), (352, "free entry, $40 to leave", 42, "handwriting", None)], INKD),
    lambda: label("Dachshund, Exhaling", "2021, steel and ego", "do not pop"),
    lambda: label("Lunch", "2023, banana, tape", "expires Thursday"),
    lambda: label("Untitled (Trash Can)", "2022, trust fund on tin", "one of these is a trash can"),
    lambda: label("Fountain, Plumber", "2020, ceramic", "do not use. AGAIN"),
    lambda: label("Balance", "2018, tin and anxiety", "do not sneeze"),
    lambda: label("Panic No. 4", "2024, glass", "no. 4, the rest broke"),
    lambda: notice("DO NOT TOUCH", ["Do not sit.", "Do not sigh.", "Do not ask", "\"is this art?\""], RED, 51),
    lambda: notice("TO THE MOVERS", ["The thing in the", "corner is a bucket.", "Please stop", "admiring it."], (58, 92, 78, 255), 52),
    lambda: plate("RESTROOM", "not an installation", (40, 104, 130, 255)),
    lambda: plate("STORAGE", "art is napping", (74, 80, 92, 255)),
    lambda: banner([(196, "PAIN", 118, "hud", None), (300, "a retrospective", 60, "hud", YEL), (376, "until Sunday or a lawsuit", 40, "handwriting", None)], (176, 44, 40, 255)),
    lambda: abstract(0), lambda: abstract(1), lambda: abstract(2),
    lambda: banner([(176, "CAREFUL", 92, "hud", (176, 40, 40, 255)), (262, "ART", 92, "hud", (176, 40, 40, 255)), (358, "this side up. we think", 46, "handwriting", INKD)], (236, 214, 176, 255)),
]

def bill():
    """Banknot do prania: prezydent w okularach."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); g_ = (126, 172, 116, 255); c = (226, 238, 214, 255); k = (62, 104, 62, 255)
    R(d, 6, 134, 506, 378, g_, 10); R(d, 22, 150, 490, 362, None, 8, outline=c, width=6 * K); R(d, 34, 162, 478, 350, None, 6, outline=k, width=3 * K); E(d, 256, 256, 74, 88, c); E(d, 256, 262, 40, 50, (206, 222, 190, 255)); PG(d, [(212, 250), (218, 196), (256, 180), (294, 196), (300, 250), (284, 216), (228, 216)], k)
    R(d, 222, 244, 252, 264, INKD, 5); R(d, 260, 244, 290, 264, INKD, 5); LN(d, [(250, 250), (262, 250)], INKD, 4); LN(d, [(240, 290), (258, 296), (276, 286)], k, 5)
    for x, y in ((74, 190), (438, 190), (74, 322), (438, 322)):
        text(d, (x, y), "100", font("hud", 44), c, w=80)
    text(d, (124, 256), "$", font("hud", 86), c, w=80); text(d, (388, 256), "$", font("hud", 86), c, w=80); return im


def breath():
    """Etykieta puszki z oddechem artysty."""
    im, d = sheet((244, 238, 222, 255), (0, 0, 512, 512)); R(d, 0, 0, 512, 104, RED); R(d, 0, 428, 512, 512, INKD)
    text(d, (256, 56), "100% ARTIST", font("hud", 62), CREAM); text(d, (256, 186), "BREATH", font("hud", 124), INKD); text(d, (256, 280), "canned Tuesday", font("handwriting", 58), RED); text(d, (256, 360), "hints of garlic & ego", font("handwriting", 48), INKD); text(d, (256, 470), "$300  NET WT 0 OZ", font("hud", 42), YEL); return im


def minimal():
    im, d = sheet((250, 249, 245, 255), (40, 4, 472, 508)); text(d, (256, 470), "MINIMALISM. this poster cost $12,000", font("hud", 19), INKD, w=300); R(d, 300, 150, 312, 162, RED); return im


ART2 = [
    lambda: label("The Critics", "2024, pure judgement", "yes, they are looking at you"),
    lambda: label("Laundry Day", "2021, cash, delicate cycle", "fully tax deductible"),
    lambda: label("Invisible Man No. 3", "2023, premium air", "please do not sit on him"),
    lambda: label("Tourist, Lost", "2024, hyperrealism", "blinking is in your head"),
    lambda: banner([(172, "GIFT SHOP", 104, "hud", INKD), (276, "exit through here", 56, "hud", (176, 40, 40, 255)), (352, "no, really. it's the only way", 44, "handwriting", INKD)], YEL),
    breath,
    lambda: banner([(172, "AUCTION", 116, "hud", YEL), (276, "scratch your nose = sold", 46, "hud", None), (352, "all sales final. so is art", 46, "handwriting", None)], (92, 30, 48, 255)),
    lambda: banner([(172, "ART REFILLS", 88, "hud", None), (270, "fresh banana every Thursday", 44, "hud", YEL), (350, "old one: free lunch", 52, "handwriting", None)], (52, 110, 62, 255)),
    lambda: banner([(200, "SOLD", 170, "hud", None), (346, "to a guy named LLC", 54, "handwriting", YEL)], (196, 36, 40, 255)),
    lambda: label("Roll, Unfinished", "2022, two-ply on steel", "$9,000. take one sheet"),
    lambda: notice("NO PHOTOS", ["Flash scares", "the value.", "Crying is", ("allowed ($5).", 58)], INKD, 91, 58),
    lambda: banner([(184, "THIS DESK: $80,000", 70, "hud", None), (290, "chair sold separately", 50, "hud", YEL), (358, "receptionist: priceless", 46, "handwriting", None)], INKD),
    minimal,
    lambda: banner([(184, "DANGER", 118, "hud", None), (298, "HIGH CONCEPT", 72, "hud", YEL), (364, "mind your head", 48, "handwriting", None)], (196, 36, 40, 255)),
    lambda: banner([(166, "I PAID $40", 92, "hud", INKD), (262, "AND ALL I GOT", 62, "hud", INKD), (350, "were these feelings", 58, "handwriting", (176, 40, 40, 255))], (250, 249, 245, 255)),
    bill,
]


def rave(k):
    """Plakat imprezy: gotowa ilustracja z tools/textures/posters.py klub."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); p = Image.open(ROOT / f"tools/textures/plakaty/klub_{k}.jpg").convert("RGBA").resize((392 * K, 484 * K), Image.LANCZOS); im.paste(p, (60 * K, 14 * K)); AGED.append("plakat"); return im


def stamp():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    c = (250, 80, 150, 255)
    LN(d, [(256 + 200 * math.cos(t) * (1 + .05 * math.sin(9 * t)), 256 + 200 * math.sin(t) * (1 + .05 * math.sin(9 * t))) for t in (math.tau * i / 90 for i in range(91))], c, 14)
    text(d, (256, 220), "WAS HERE", font("handwriting", 96), c, 8, im); text(ImageDraw.Draw(im), (256, 320), "I don't remember", font("handwriting", 62), c, 8, im)
    return im

def shame(title="WALL OF SHAME", who=None, strip=(150, 26, 34, 255), free=(3,), cross=True):
    """Sześć polaroidów z podpisami (portrety z plakaty/*.png): ściana wstydu w klubie, członkowie miesiąca na siłowni. `free` = bez skreślenia."""
    from posters import art
    im, d = sheet((236, 222, 190, 255), (6, 6, 506, 506)); R(d, 6, 6, 506, 84, strip); shout(im, (256, 42), title, "wysoki", 82, CREAM, (70, 8, 14, 255), 470, 4)
    who = who or (("o_szef", "ate the bar", None), ("o_tesciowa", "ran the bar", None), ("o_gwiazda", "bought the bar", None), ("masa", "IS the bar", (.18, 0, .82, .42)), ("ceo", "sued the bar", (.0, 0, .62, .42)), ("chrapie", "slept at the bar", None))
    for i, (n, t, crop) in enumerate(who):
        x, y = 22 + i % 3 * 158, 96 + i // 3 * 204; r = random.Random(i); c = Image.new("RGBA", (152 * K, 196 * K), (0, 0, 0, 0)); q = ImageDraw.Draw(c); q.rectangle([6 * K, 6 * K, 146 * K, 190 * K], fill=(252, 250, 244, 255)); q.rectangle([14 * K, 14 * K, 138 * K, 150 * K], fill=((92, 150, 170, 255), (206, 150, 90, 255), (150, 110, 170, 255))[(i * 2 + i // 3) % 3])
        a = art(n, height=136 * K, crop=crop, line=5); k = min(1, 124 * K / a.width); a = a.resize((int(a.width * k), int(a.height * k)), Image.LANCZOS); c.alpha_composite(a, (int(76 * K - a.width / 2), 150 * K - a.height)); q = ImageDraw.Draw(c); f = pfont("pedzel", 25); f = f.font_variant(size=min(f.size, int(f.size * 126 * K / q.textlength(t, font=f)))); q.text((76 * K, 170 * K), t, font=f, fill=INK, anchor="mm")
        if cross and i not in free:
            q.line([(20 * K, 24 * K), (132 * K, 142 * K)], fill=(206, 36, 40, 230), width=7 * K); q.line([(132 * K, 24 * K), (20 * K, 142 * K)], fill=(206, 36, 40, 230), width=7 * K)
        c = c.rotate(r.uniform(-4, 4), Image.BICUBIC); im.alpha_composite(c, (int(x * K), int(y * K))); E(ImageDraw.Draw(im), x + 76, y + 8, 7, 7, (214, 44, 44, 255))
    return aged(im, 5, "paper")


def dispenser():
    """REGRET-O-MAT: front automatu z żalem."""
    im, d = sheet((196, 40, 80, 255), (0, 0, 512, 512)); im = shade(im, .2); d = ImageDraw.Draw(im); R(d, 18, 14, 494, 108, (40, 14, 40, 255), 14); shout(im, (256, 60), "REGRET-O-MAT", "komiks", 92, YEL, (150, 60, 20, 255), 440, 5); d = ImageDraw.Draw(im)
    for i, (a, b) in enumerate((("BREATH MINTS", "$4"), ("FAKE NUMBER", "$6"), ("COURAGE (used)", "$9"), ("UN-SEND TEXT", "$50"))):
        y = 124 + i * 86; R(d, 24, y, 488, y + 76, (250, 236, 208, 255), 10); R(d, 34, y + 12, 86, y + 64, ((90, 200, 170, 255), (250, 180, 60, 255), (230, 90, 60, 255), (120, 130, 220, 255))[i], 8); E(d, 456, y + 38, 18, 18, (60, 20, 40, 255)); E(d, 456, y + 36, 15, 15, (236, 60, 60, 255)); say(im, (238, y + 38), a, "wysoki", 52, INK, 270); say(im, (406, y + 38), b, "plakat", 34, RED, 74); d = ImageDraw.Draw(im)
    text(d, (256, 486), "no refunds on feelings", font("handwriting", 40), CREAM); return aged(im, 9, "tin")


def star():
    """Gwiazda w podłodze dla Marka."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); p = lambda k: [(256 + (244 if i % 2 == 0 else 112) * k * math.cos(-math.pi / 2 + math.pi * i / 5), 270 + (244 if i % 2 == 0 else 112) * k * math.sin(-math.pi / 2 + math.pi * i / 5)) for i in range(10)]
    PG(d, p(1), (120, 72, 20, 255)); PG(d, p(.965), (246, 200, 90, 255)); PG(d, p(.89), (120, 72, 20, 255)); PG(d, p(.865), (222, 96, 140, 255)); im = shade(im, .2, False); shout(im, (256, 250), "MARK", "plakat", 92, CREAM, (120, 30, 70, 255), 190, 4); say(im, (256, 312), "dancing since 1998", "wysoki", 34, CREAM, 170); return aged(im, 12, "print")


CLUB2 = [
    lambda: banner([(170, "COUCH RODEO", 84, "hud", None), (268, "hold on to your deposit", 48, "hud", YEL), (350, "record: 4 seconds (Zenek)", 50, "handwriting", None)], (176, 44, 40, 255)),
    shame,
    lambda: banner([(200, "TIPS", 150, "hud", YEL), (326, "fuel for bad decisions", 54, "handwriting", None)], (26, 22, 40, 255)),
    lambda: banner([(172, "LOST & FOUND", 84, "hud", INKD), (270, "teeth $5, shoe (left) $3", 48, "hud", (150, 38, 34, 255)), (350, "dignity: sold out", 56, "handwriting", INKD)], (240, 214, 150, 255)),
    lambda: banner([(176, "HOUSE VODKA", 88, "hud", None), (276, "98% proof, 2% regret", 50, "hud", YEL), (352, "also cleans engines", 52, "handwriting", None)], (52, 110, 62, 255)),
    dispenser,
    lambda: notice("REQUESTS", ["1: no", "2: also no", "$100: maybe", ("Wonderwall: ban", 58)], (104, 76, 150, 255), 111, 66),
    lambda: banner([(176, "MAX LOAD", 104, "hud", INKD), (284, "1 drunk uncle", 66, "hud", (150, 38, 34, 255)), (356, "per tile", 54, "handwriting", INKD)], YEL),
    lambda: notice("GUEST LIST", ["You: no", "Your friend: no", "Your couch: VIP", ("+1 armchair", 60)], INKD, 113, 62),
    lambda: banner([(176, "HAPPY HOUR", 94, "hud", YEL), (280, "ended in 2009", 62, "hud", None), (354, "we're still not over it", 48, "handwriting", None)], (150, 30, 90, 255)),
    lambda: plate("EVERYONE", "one toilet, many stories", (92, 30, 48, 255)),
    lambda: banner([(178, "WET FLOOR", 104, "hud", INKD), (284, "it's not water", 62, "hud", (150, 38, 34, 255)), (358, "it was never water", 48, "handwriting", INKD)], YEL),
    star,
    lambda: notice("COCKTAILS", ["Sofa Sour $18", "Bloody Kyle $19", "Old Landlord $21", ("tap water $16", 58)], (150, 38, 34, 255), 118, 62),
    lambda: banner([(184, "NO EXIT", 128, "hud", None), (300, "drink more, think less", 52, "hud", YEL), (364, "(door is behind you)", 46, "handwriting", None)], (40, 104, 60, 255)),
    lambda: banner([(176, "SMOKE", 128, "hud", None), (290, "it's art, not a fire", 56, "hud", YEL), (360, "usually", 56, "handwriting", None)], (74, 80, 92, 255)),
]

def ladder():
    """Skala siłomierza 1:9 (ściśnięta do kwadratu, dom rozciąga ją z powrotem): od turysty do sześćdziesiątki pod gwiazdą."""
    n = (("COUCH LIFTER", (250, 196, 60)), ("FORKLIFT", (236, 120, 50)), ("GYM BRO", (214, 58, 54)), ("DAD STRENGTH", (150, 70, 160)), ("OFFICE CHAIR", (70, 120, 196)), ("KYLE", (70, 160, 150)), ("WET NAPKIN", (150, 170, 150)))
 
    w, h = 380 * K, 512 * K * 5; im = Image.new("RGBA", (w, h), (246, 232, 200, 255)); d = ImageDraw.Draw(im); q = h / len(n)
    for i, (t, c) in enumerate(n):
        y = int(q * i); d.rectangle([0, y, w, int(y + q)], fill=c + (255,)); d.rectangle([0, y, w, y + 9 * K], fill=(40, 26, 30, 255)); d.polygon([(0, y + q * .5 - 40 * K), (0, y + q * .5 + 40 * K), (46 * K, y + q * .5)], fill=(255, 250, 236, 255))
        a, b_ = t.split(" ") if " " in t else (t, "")
        for k, z in enumerate([a, b_] if b_ else [a]):
            f = pfont("plakat", 74)
            while d.textlength(z, font=f) > 300 * K:
                f = f.font_variant(size=f.size - 4)
            yy = y + q * .5 + ((k - .5) * 92 * K if b_ else 0); d.text((208 * K, yy + 7 * K), z, font=f, fill=(40, 26, 30, 255), anchor="mm"); d.text((208 * K, yy), z, font=f, fill=(255, 248, 232, 255), anchor="mm")
        for k in range(1, 5):
            d.line([(w - 40 * K, y + q * k / 5), (w, y + q * k / 5)], fill=(40, 26, 30, 255), width=7 * K)
    return aged(im.resize((W, W), Image.LANCZOS), 21, "tin")


def gainz():
    """Automat GAINZ-O-MAT: panel z cenami."""
    im, d = sheet((38, 46, 60, 255), (0, 0, 512, 512)); im = shade(im, .2); d = ImageDraw.Draw(im); R(d, 18, 14, 494, 116, (196, 40, 36, 255), 14); shout(im, (256, 64), "GAINZ-O-MAT", "komiks", 92, YEL, (90, 14, 20, 255), 440, 5); d = ImageDraw.Draw(im)
    for i, (a, b) in enumerate((("RAW EGG", "$3"), ("EGG, OLDER", "$2"), ("SWEAT (LITE)", "$7"), ("A NECK", "$400"))):
        y = 130 + i * 84; R(d, 24, y, 488, y + 74, (250, 236, 208, 255), 10); R(d, 34, y + 12, 84, y + 62, ((250, 240, 220, 255), (170, 190, 120, 255), (110, 180, 230, 255), (226, 160, 120, 255))[i], 8); E(d, 456, y + 38, 18, 18, (60, 20, 40, 255)); E(d, 456, y + 36, 15, 15, (70, 190, 90, 255)); say(im, (232, y + 37), a, "wysoki", 52, INK, 260); say(im, (396, y + 37), b, "plakat", 34, RED, 76); d = ImageDraw.Draw(im)
    text(d, (256, 488), "exact change. inexact results", font("handwriting", 36), CREAM); return aged(im, 9, "tin")


def month():
    """30 DAYS: przed i po (to nie jest ten sam człowiek)."""
    from posters import art
    im = banner([(134, "30 DAYS", 74, "hud", INKD)], (246, 214, 110, 255)); d = ImageDraw.Draw(im)
    for x, n, crop, t, c, h in ((146, "bestia", (.30, 0, .74, .60), "BEFORE", (92, 150, 170, 255), 170), (366, "masa", (.24, 0, .80, .62), "AFTER", (206, 96, 60, 255), 184)):
        R(d, x - 96, 172, x + 96, 350, INKD, 8); R(d, x - 90, 178, x + 90, 344, c, 6); a = art(n, height=h * K, crop=crop, line=5); k = min(1, 178 * K / a.width); a = a.resize((int(a.width * k), int(a.height * k)), Image.LANCZOS); a = a.crop((0, 0, a.width, min(a.height, 164 * K))); im.alpha_composite(a, (int(x * K - a.width / 2), 344 * K - a.height)); d = ImageDraw.Draw(im); say(im, (x, 366), t, "plakat", 30, RED, 170); d = ImageDraw.Draw(im)
    text(d, (256, 394), "(two different guys)", font("handwriting", 32), INKD); return im


def coach():
    """Ulotka trenerki: babcia z ringu."""
    from posters import art
    im, d = sheet((60, 130, 128, 255), (30, 6, 482, 506)); a = art("o_tesciowa", height=300 * K, line=6); im.alpha_composite(a, (int(256 * K - a.width / 2), 400 * K - a.height)); d = ImageDraw.Draw(im); R(d, 30, 392, 482, 506, (30, 26, 34, 255)); R(d, 30, 6, 482, 104, (196, 40, 36, 255)); shout(im, (256, 55), "COACH WANDA", "plakat", 72, YEL, (90, 14, 20, 255), 420, 5); say(im, (256, 424), "benches 315. knits 400.", "wysoki", 52, CREAM, 420); say(im, (256, 474), "first cry is free", "pedzel", 40, YEL, 400); return aged(im, 15, "paper")


GYM2 = [
    ladder,
    lambda: banner([(172, "MAX-O-METER", 96, "hud", YEL), (268, "hit it like it owes you money", 50, "hud", None), (346, "it does", 56, "handwriting", None)], (176, 40, 36, 255)),
    lambda: banner([(176, "ROAD TO NOWHERE", 80, "hud", None), (272, "11,000 miles. same wall.", 54, "hud", YEL), (352, "exit: backwards, fast", 52, "handwriting", None)], (42, 40, 44, 255)),
    gainz,
    lambda: banner([(172, "SAUNA", 128, "hud", None), (284, "he's been in since Tuesday", 54, "hud", YEL), (358, "do not poke", 54, "handwriting", None)], (134, 70, 34, 255)),
    lambda: banner([(172, "ICE BATH", 110, "hud", None), (280, "shrinkage non-refundable", 54, "hud", YEL), (354, "duck included", 52, "handwriting", None)], (36, 104, 160, 255)),
    lambda: banner([(172, "THE SOAP", 104, "hud", INKD), (280, "undefeated since 1994", 56, "hud", (150, 38, 34, 255)), (354, "wear shoes. or don't", 50, "handwriting", INKD)], YEL),
    lambda: banner([(172, "LEG DAY", 118, "hud", YEL), (284, "postponed since 1998", 56, "hud", None), (356, "stairs count", 54, "handwriting", None)], (40, 84, 60, 255)),
    lambda: shame("MEMBERS OF THE MONTH", (("o_szef", "did one push-up", None), ("o_tesciowa", "deadlifted a Buick", None), ("o_gwiazda", "left via the wall", None), ("masa", "IS the wall", (.18, 0, .82, .42)), ("ceo", "came for the wifi", (.0, 0, .62, .42)), ("chrapie", "asleep since March", None)), (40, 84, 60, 255), cross=False),
    lambda: notice("GAINZ BAR", ["chalk shake $9", "egg (raw) $3", "egg (older) $2", ("water (wet) $7", 58)], (150, 38, 34, 255), 141, 62),
    lambda: banner([(172, "HIT THE BOSS", 92, "hud", YEL), (274, "3 rounds, no HR", 62, "hud", None), (352, "he always gets up. sadly", 48, "handwriting", None)], (40, 84, 150, 255)),
    lambda: notice("MISSING", ["one 60 lb dumbbell.", "Last seen", ("on Kyle's foot.", 58), "Kyle also missing."], INKD, 143, 56),
    coach,
    lambda: banner([(176, "TOWELS", 116, "hud", None), (284, "used / also used", 62, "hud", YEL), (354, "you can't tell either", 50, "handwriting", None)], (74, 80, 92, 255)),
    lambda: banner([(176, "FLEX ZONE", 104, "hud", INKD), (284, "no crying near the glass", 54, "hud", (150, 38, 34, 255)), (356, "it streaks", 54, "handwriting", INKD)], (238, 226, 200, 255)),
    month,
]

def live_screen():
    """Ekran wielkiego telefonu: ramka transmisji (licznik i czat dopisuje scripts/houses/live_stream.gd)."""
    from posters import art
    im = Image.new("RGBA", (W, W), (250, 176, 196, 255)); d = ImageDraw.Draw(im)
    for i in range(12):
        PG(d, [(256, 300), (256 + 420 * math.cos(math.tau * i / 12), 300 + 420 * math.sin(math.tau * i / 12)), (256 + 420 * math.cos(math.tau * (i + .5) / 12), 300 + 420 * math.sin(math.tau * (i + .5) / 12))], (246, 150, 180, 255))
    a = art("o_gwiazda", height=330 * K, line=6); a = a.resize((int(a.width * 1.55), a.height), Image.LANCZOS); im.alpha_composite(a, (int(256 * K - a.width / 2), 92 * K)) if a.width <= W else im.alpha_composite(a.crop(((a.width - W) // 2, 0, (a.width + W) // 2, a.height)), (0, 92 * K))
    v = Image.new("RGBA", (W, W), (0, 0, 0, 0)); q = ImageDraw.Draw(v)
    for y in range(230, 512, 2):
        q.rectangle([0, y * K, W, (y + 2) * K], fill=(24, 10, 26, min(225, int((y - 230) * 1.3))))
    q.rectangle([0, 0, W, 62 * K], fill=(24, 10, 26, 190)); im.alpha_composite(v); d = ImageDraw.Draw(im); R(d, 20, 12, 150, 52, (226, 30, 60, 255), 10); say(im, (85, 32), "LIVE", "plakat", 34, CREAM, 100); return im


def like_phones():
    """Farma botów: 16 ekraników po jednej czwartej komórki (4 x 4), każdy lajkuje co innego."""
    im = Image.new("RGBA", (W, W), (16, 14, 22, 255)); d = ImageDraw.Draw(im); c = ((90, 170, 220), (240, 130, 160), (120, 200, 140), (250, 190, 80), (160, 120, 210)); t = ("wow", "slay", "queen", "yass", "so real", "first", "iconic", "crying", "need", "link?", "same", "help me", "goals", "fire", "obsessed", "mom?")
    for i in range(16):
        x, y = i % 4 * 128, i // 4 * 128; k = c[(i * 7 + i // 4) % 5]; R(d, x + 8, y + 6, x + 120, y + 122, k + (255,), 10); R(d, x + 16, y + 14, x + 112, y + 70, (252, 246, 236, 255), 6); E(d, x + 64, y + 42, 22, 22, tuple(int(v * .8) for v in k) + (255,)); q = (x + 34, y + 95)
        E(d, q[0] - 7, q[1] - 5, 8, 8, (226, 40, 70, 255)); E(d, q[0] + 7, q[1] - 5, 8, 8, (226, 40, 70, 255)); PG(d, [(q[0] - 15, q[1] - 2), (q[0] + 15, q[1] - 2), (q[0], q[1] + 15)], (226, 40, 70, 255)); say(im, (x + 82, y + 96), t[i], "wysoki", 27, CREAM, 56); d = ImageDraw.Draw(im)
    return im


def play_plaque():
    """Złota tabliczka za sto obserwujących."""
    im, d = sheet((236, 184, 70, 255), (30, 20, 482, 492)); R(d, 46, 36, 466, 476, (150, 96, 26, 255), 18); R(d, 52, 42, 460, 470, (250, 208, 104, 255), 14); im = shade(im, .25); d = ImageDraw.Draw(im); R(d, 130, 78, 382, 252, (150, 96, 26, 255), 40); R(d, 136, 80, 376, 244, (255, 232, 150, 255), 36); PG(d, [(222, 114), (222, 212), (306, 163)], (176, 116, 34, 255))
    shout(im, (256, 306), "100 FOLLOWERS", "plakat", 60, CREAM, (120, 70, 20, 255), 380, 4); say(im, (256, 364), "98 are bots", "wysoki", 52, INK, 340); say(im, (256, 420), "2 are mom", "pedzel", 48, RED, 320); return aged(im, 23, "print")


def sky_card():
    """Tekturowe niebo za oknem odrzutowca: chmury, taśma i cena."""
    im = Image.new("RGBA", (W, W), (112, 184, 232, 255)); d = ImageDraw.Draw(im); r = random.Random(4)
    for y in range(0, 512, 4):
        d.rectangle([0, y * K, W, (y + 4) * K], fill=(int(96 + y * .16), int(170 + y * .12), int(226 + y * .04), 255))
    for i in range(9):
        x, y, k = r.uniform(20, 490), 60 + i * 50, r.uniform(.7, 1.3)
        for a, b, q in ((-46, 6, 26), (-16, -10, 36), (24, -2, 32), (52, 10, 22)):
            E(d, x + a * k, y + b * k + 8, q * k, q * k * .8, (206, 224, 240, 255))
        for a, b, q in ((-46, 6, 26), (-16, -10, 36), (24, -2, 32), (52, 10, 22)):
            E(d, x + a * k, y + b * k, q * k, q * k * .8, (255, 255, 255, 255))
    say(im, (400, 470), "sky: $4.99", "pedzel", 38, INK, 190); return aged(im, 6, "paper")


def fame_cover():
    """Okładka FAME-ISH."""
    from posters import art
    im, d = sheet((244, 150, 176, 255), (56, 6, 456, 506)); a = art("o_gwiazda", height=290 * K, line=6); a = a.crop((max(0, a.width // 2 - 198 * K), 0, min(a.width, a.width // 2 + 198 * K), a.height)); im.alpha_composite(a, (int(256 * K - a.width / 2), 176 * K)); shout(im, (256, 58), "FAME-ISH", "plakat", 92, CREAM, (150, 30, 80, 255), 380, 5)
    say(im, (256, 118), "I CRIED 3 TEARS. ONE WAS REAL", "wysoki", 40, INK, 380); d = ImageDraw.Draw(im); R(d, 60, 408, 452, 502, (30, 22, 34, 235)); say(im, (256, 434), "10 WAYS TO BE HUMBLE (LOUDLY)", "wysoki", 38, YEL, 370); say(im, (256, 478), "plus: is your dog on brand?", "pedzel", 36, CREAM, 370); return aged(im, 14, "paper")


VILLA = [
    live_screen, like_phones, play_plaque,
    lambda: banner([(172, "PRIVATE JET", 96, "hud", YEL), (276, "$40 an hour, no wings", 56, "hud", None), (354, "champagne = apple juice", 50, "handwriting", None)], (42, 46, 66, 255)),
    lambda: banner([(172, "NO DIVING", 104, "hud", None), (284, "unless it's content", 60, "hud", YEL), (356, "judges are flamingos", 50, "handwriting", None)], (30, 110, 160, 255)),
    lambda: banner([(168, "MILK JACUZZI", 88, "hud", (150, 38, 80, 255)), (272, "sponsored by a cereal", 56, "hud", INKD), (352, "bring your own spoon", 52, "handwriting", INKD)], (250, 226, 214, 255)),
    lambda: notice("MY DAY", ["9:00 wake up (take 14)", "10:00 cry on camera", "11:00 nap (ad)", ("12:00 be humble", 58)], (196, 70, 120, 255), 151, 54),
    lambda: banner([(176, "RETURN PILE", 92, "hud", INKD), (282, "tags on = never worn", 58, "hud", (150, 38, 34, 255)), (354, "it's legal. ish", 54, "handwriting", INKD)], (240, 214, 224, 255)),
    lambda: notice("DO NOT EAT", ["toast: glue", "avocado: paint", "eggs: also paint", ("smile: rented", 60)], (74, 124, 60, 255), 153, 62),
    lambda: banner([(176, "SHOES OFF", 104, "hud", None), (284, "phones ON", 72, "hud", YEL), (356, "tag us or leave", 54, "handwriting", None)], (196, 70, 120, 255)),
    lambda: notice("WIFI", ["password:", "my real age.", ("(nobody knows it)", 56), "guest wifi: no"], INKD, 155, 62),
    fame_cover,
    lambda: banner([(172, "REAL PLASTIC", 92, "hud", None), (278, "please water it", 62, "hud", YEL), (354, "it has feelings (also fake)", 48, "handwriting", None)], (52, 116, 70, 255)),
    sky_card,
    lambda: notice("UNPAID", ["pool guy: exposure", "lawyer: exposure", "chef: exposure", ("power co: said no", 58)], (176, 40, 36, 255), 157, 60),
    lambda: notice("NEW BUSH?", ["We didn't order", "a bush.", ("It waved.", 66), "Call someone."], (52, 116, 70, 255), 159, 62),
]

def memorial():
    """Portret zmarłego z szarfą: GARY."""
    from posters import art
    im, d = sheet((74, 58, 96, 255), (46, 6, 466, 506)); d = ImageDraw.Draw(im)
    for i in range(18):
        a = math.tau * i / 18; PG(d, [(256, 236), (256 + 330 * math.cos(a), 236 + 330 * math.sin(a)), (256 + 330 * math.cos(a + .17), 236 + 330 * math.sin(a + .17))], (98, 78, 122, 255))
    R(d, 0, 0, 46, 512, (0, 0, 0, 0)); R(d, 466, 0, 512, 512, (0, 0, 0, 0)); E(d, 256, 78, 74, 18, (250, 208, 90, 255)); E(d, 256, 78, 58, 9, (98, 78, 122, 255)); a = art("o_szef", height=300 * K, line=6); a = a.crop((max(0, a.width // 2 - 206 * K), 0, min(a.width, a.width // 2 + 206 * K), a.height)); im.alpha_composite(a, (int(256 * K - a.width / 2), 96 * K)); d = ImageDraw.Draw(im)
    PG(d, [(46, 372), (466, 330), (466, 392), (46, 436)], (24, 20, 26, 255)); R(d, 46, 430, 466, 506, (240, 226, 196, 255)); say(im, (256, 452), "GARY", "plakat", 56, (120, 30, 60, 255), 220); say(im, (256, 488), "1961 - Tuesday", "pedzel", 32, INK, 300); return aged(im, 31, "print")


def headstone(big, small, seed):
    """Wykuty napis na nagrobku (przezroczyste tło)."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); n = len(big)
    for i, t in enumerate(big):
        y = 236 + (i - (n - 1) / 2) * 104; say(im, (256, y + 5), t, "plakat", 92, (236, 232, 222, 255), 460); say(im, (256, y), t, "plakat", 92, (52, 48, 56, 255), 460)
    if small:
        y = 236 + (n / 2) * 104 + 22; say(im, (256, y + 3), small, "pedzel", 50, (236, 232, 222, 255), 440); say(im, (256, y), small, "pedzel", 50, (70, 62, 72, 255), 440)
    return im


def tall_chart():
    """Miarka: tak wysoki trzeba być na karawan."""
    im, d = sheet((244, 226, 186, 255), (120, 4, 392, 508)); R(d, 120, 4, 392, 84, PLUM); shout(im, (256, 44), "THIS TALL", "wysoki", 66, YEL, (40, 20, 40, 255), 250, 4); d = ImageDraw.Draw(im)
    for i in range(22):
        y = 104 + i * 18; R(d, 120, y, 120 + (70 if i % 4 == 0 else 38), y + 5, INK)
    for y, t, c in ((140, "ride the hearse", (40, 100, 60, 255)), (212, "drive the hearse", (40, 90, 150, 255)), (290, "standard box", INK), (364, "folded", (150, 90, 30, 255)), (440, "urn", RED)):
        say(im, (296, y), t, "pedzel", 36, c, 176)
    return aged(im, 33, "paper")


def employee():
    """Pracownik miesiąca - w ramce trzy razy ten sam."""
    from posters import art
    im, d = sheet((244, 236, 214, 255), (60, 6, 452, 506)); R(d, 60, 6, 452, 90, PLUM); shout(im, (256, 48), "EMPLOYEE", "wysoki", 74, YEL, (40, 20, 40, 255), 330, 4); say(im, (256, 118), "of the month (again)", "pedzel", 40, INK, 350); d = ImageDraw.Draw(im); R(d, 104, 146, 408, 424, (150, 170, 180, 255)); a = art("chrapie", height=250 * K, line=5); a = a.crop((max(0, a.width // 2 - 148 * K), 0, min(a.width, a.width // 2 + 148 * K), a.height)); im.alpha_composite(a, (int(256 * K - a.width / 2), 422 * K - a.height)); say(im, (256, 464), "he never leaves", "wysoki", 50, RED, 340); return aged(im, 34, "paper")


FUNERAL2 = [
    memorial,
    lambda: banner([(172, "GIFT SHOP", 104, "hud", YEL), (280, "grief, but make it merch", 54, "hud", None), (354, "no refunds. he tried", 52, "handwriting", None)], (74, 44, 66, 255)),
    lambda: banner([(172, "BUFFET", 118, "hud", INKD), (284, "he'd have wanted you to pay", 50, "hud", (150, 38, 34, 255)), (356, "$14 a plate. rest in cheese", 46, "handwriting", INKD)], (246, 226, 176, 255)),
    lambda: banner([(172, "THE STANDING 500", 70, "hud", YEL), (268, "saves 40% floor", 60, "hud", None), (350, "occupied. knock first", 50, "handwriting", None)], (40, 84, 80, 255)),
    lambda: headstone(["MY UNCLE", "DIED"], "all I got was this lousy t-shirt", 1),
    lambda: headstone(["I TOLD", "YOU I WAS", "SICK"], "", 2),
    lambda: headstone(["BE RIGHT", "BACK"], "Zenek, probably", 3),
    lambda: headstone(["404"], "pulse not found", 4),
    lambda: headstone(["HE LIKED.", "SUBSCRIBED.", "LEFT."], "", 5),
    lambda: banner([(172, "CRYING ZONE", 92, "hud", None), (276, "tissues $2 each", 62, "hud", YEL), (352, "sleeves are free", 54, "handwriting", None)], (40, 90, 150, 255)),
    tall_chart,
    lambda: banner([(172, "HEARSES ONLY", 88, "hud", None), (276, "all others will be buried", 54, "hud", YEL), (352, "no, really. we have shovels", 46, "handwriting", None)], (150, 30, 34, 255)),
    employee,
    lambda: headstone(["YOUR NAME", "HERE"], "ask about our group rates", 6),
    lambda: banner([(172, "HEAVEN EFFECT", 80, "hud", (40, 90, 150, 255)), (272, "fog $49, angels extra", 56, "hud", INKD), (350, "harp: Kevin on kazoo", 50, "handwriting", INKD)], (238, 240, 244, 255)),
    lambda: notice("COFFEE", ["left: coffee", "right: Harold", ("do NOT mix up", 60), "(again)"], (110, 66, 34, 255), 161, 62),
]


CLUB = [
    lambda: banner([(190, "BASEMENT", 112, "hud", (250, 80, 150, 255)), (296, "a club, somehow upstairs", 50, "hud", None), (366, "open till it collapses", 42, "handwriting", YEL)], (26, 22, 40, 255)),
    lambda: rave(0), lambda: rave(1), stamp,
    lambda: notice("DRESS CODE", ["No tracksuits.", "No slippers.", "No couches.", ("(ok, fine)", 58)], RED, 61),
    lambda: plate("COAT CHECK", "coat $5, regrets $10", (104, 30, 60, 255)),
    lambda: notice("PRICE LIST", ["Beer $14", "Water $16", "Glass $3", "Small talk $25"], INKD, 62, 66),
    lambda: plate("VIP", "very insecure people", (150, 110, 30, 255)),
    lambda: plate("BACKSTAGE", "no dancing. no witnesses", (74, 80, 92, 255)),
    lambda: plate("RESTROOMS", "both kinds occupied", (40, 104, 130, 255)),
    lambda: notice("SLIPPERY", ["It's not water.", "No running.", "No licking.", ("Seriously, Mark.", 58)], (196, 130, 20, 255), 63),
    lambda: banner([(200, "DJ XANAX", 84, "hud", (110, 220, 255, 255)), (310, "he plays, we feed him", 42, "handwriting", None)], (26, 22, 40, 255)),
    lambda: notice("LOST", ["My dignity,", "Saturday, 2 am.", "If found, please", "delete the video."], (104, 76, 150, 255), 64, 56),
    lambda: banner([(180, "CLOSING DOWN", 92, "hud", INKD), (270, "landlord 1, us 0", 54, "hud", INKD), (354, "thanks for the lawsuits", 50, "handwriting", (176, 40, 40, 255))], YEL),
    lambda: notice("HIGH SCORE", ["Pinball:", "1. CHAD 9999", "2. CHAD 9998", "3. his ex 12000"], (40, 104, 130, 255), 65, 54),
    graffiti,
]
PORT = [
    lambda: banner([(176, "PIER 13", 84, "hud", None), (268, "totally just a warehouse", 44, "hud", YEL), (350, "in and out, no questions", 42, "handwriting", None)], (44, 70, 92, 255)),
    lambda: banner([(200, "DON'T ASK", 92, "hud", (178, 40, 40, 255)), (310, "no really, don't", 52, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: banner([(190, "NOT LEAKING", 78, "hud", (52, 128, 40, 255)), (300, "it's just sweating", 46, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: banner([(190, "NOT TICKING", 96, "hud", (178, 40, 40, 255)), (300, "please stop listening", 48, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: banner([(190, "NOT BARKING", 78, "hud", (40, 84, 150, 255)), (300, "do not feed", 54, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: notice("CARGO", ["1. crate", "2. crate", "3. crate", "4. forget it"], INKD, 60),
    lambda: notice("NIGHT WATCH", ["Saw nothing.", "Heard nothing.", "The sandwich", "ate itself."], (44, 70, 92, 255), 60),
    lambda: plate("OFFICE", "closed since the incident", (74, 80, 92, 255)),
    lambda: notice("INSPECTION", ["Tuesday 9 am.", "On Monday", "we shred", "everything."], RED, 60),
    lambda: banner([(200, "JUST A RUG", 78, "hud", INKD), (304, "a regular, heavy rug.", 52, "handwriting", INKD)], CREAM),
    lambda: banner([(190, "SANDWICHES", 92, "hud", (40, 84, 150, 255)), (300, "Zenek's. Do not open!", 46, "handwriting", INKD)], CREAM),
    lambda: banner([(180, "FRUIT", 110, "hud", None), (290, "(these are not fruit)", 50, "handwriting", YEL)], (52, 110, 62, 255)),
    lambda: plate("ZONE", "question-free", (178, 40, 40, 255)),
    lambda: banner([(200, "THIS WAY UP", 110, "hud", (178, 40, 40, 255)), (310, "allegedly", 60, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: notice("SHIFTS", ["Night: Zenek", "Day: nobody", "Alibi: Zenek"], (52, 110, 62, 255), 64),
    lambda: banner([(200, "SOUP", 110, "hud", (52, 128, 40, 255)), (310, "barrel 4 of 3", 54, "handwriting", INKD)], YEL),
]
_BOX = (214, 178, 124, 255)
PORT2 = [
    lambda: banner([(200, "NOT A TIGER", 84, "hud", (190, 84, 20, 255)), (310, "just a big orange hamster", 42, "handwriting", INKD)], _BOX),
    lambda: banner([(170, "DAYS WITHOUT", 62, "hud", None), (240, "A LEAK:", 62, "hud", None), (350, "0", 130, "hud", YEL)], (52, 110, 62, 255)),
    lambda: banner([(200, "BANANAS", 104, "hud", (150, 104, 10, 255)), (310, "contains no bananas", 48, "handwriting", INKD)], (250, 214, 92, 255)),
    lambda: banner([(200, "DO NOT HONK", 80, "hud", None), (306, "we are hiding", 60, "handwriting", YEL)], (178, 40, 40, 255)),
    lambda: banner([(200, "SHREDDER", 92, "hud", None), (306, "feed twice a day", 54, "handwriting", YEL)], (44, 70, 92, 255)),
    lambda: banner([(200, "TAXES", 120, "hud", INKD), (314, "(fiction)", 62, "handwriting", (178, 40, 40, 255))], CREAM),
    lambda: banner([(200, "100% LEGAL", 90, "hud", None), (306, "ask our lawyer in crate 4", 42, "handwriting", YEL)], (52, 110, 62, 255)),
    lambda: banner([(200, "FORKLIFT", 100, "hud", INKD), (310, "license? what license?", 46, "handwriting", INKD)], YEL),
    lambda: banner([(200, "RECEIPTS", 100, "hud", INKD), (310, "keep near open flame", 48, "handwriting", (178, 40, 40, 255))], CREAM),
    lambda: banner([(200, "TEDDY BEARS", 82, "hud", None), (306, "440 lbs each", 62, "handwriting", YEL)], (150, 60, 90, 255)),
    lambda: banner([(200, "HEAVY", 128, "hud", (178, 40, 40, 255)), (316, "like our conscience", 50, "handwriting", INKD)], _BOX),
    lambda: banner([(200, "KEEP DRY", 104, "hud", (40, 84, 150, 255)), (312, "stored next to the sea", 48, "handwriting", INKD)], _BOX),
    lambda: banner([(262, "13", 330, "hud", None)], (0, 0, 0, 0)),
    lambda: notice("POKER NIGHT", ["Loser carries", "the crate", "that isn't", "barking."], (178, 40, 40, 255), 60),
    lambda: banner([(200, "FRAGILE", 112, "hud", (178, 40, 40, 255)), (312, "unlike our alibi", 54, "handwriting", INKD)], _BOX),
    lambda: banner([(200, "SOUVENIRS", 92, "hud", (40, 84, 150, 255)), (306, "formerly: evidence", 54, "handwriting", INKD)], CREAM),
]


def worker():
    """Przodownik miesiąca: w ramce jest sejf z wąsami."""
    im = notice("EMPLOYEE", ["", "", "", ("of the month (386th)", 46)], RED, 54); d = ImageDraw.Draw(im)
    R(d, 156, 146, 356, 372, YEL, 10); R(d, 168, 158, 344, 360, (180, 200, 206, 255), 6)
    R(d, 188, 190, 324, 344, (74, 80, 92, 255), 12); E(d, 226, 232, 12, 12, CREAM); E(d, 286, 232, 12, 12, CREAM); E(d, 228, 234, 5, 5, INKD); E(d, 284, 234, 5, 5, INKD)
    d.arc([206 * K, 262 * K, 258 * K, 306 * K], 180, 350, fill=INKD, width=11 * K); d.arc([254 * K, 262 * K, 306 * K, 306 * K], 190, 360, fill=INKD, width=11 * K)
    d.arc([236 * K, 296 * K, 276 * K, 322 * K], 20, 160, fill=CREAM, width=5 * K)
    return im


FACTORY = [
    lambda: banner([(170, "PROGRESS", 116, "hud", None), (268, "Cog Works, est. 1952", 32, "hud", YEL), (350, "no progress since 1989", 44, "handwriting", None)], (150, 38, 34, 255)),
    lambda: notice("SAFETY", ["A finger is", "not a tool.", "Neither is", "the other one."], RED, 62),
    worker,
    lambda: plate("THE CEO", "knock with respect", (92, 58, 36, 255)),
    lambda: plate("FRONT DESK", "boss is out. so am I", (92, 58, 36, 255)),
    lambda: banner([(160, "DAYS WITHOUT INJURY", 54, "hud", None), (268, "0", 150, "hud", YEL), (372, "(record: 1)", 44, "handwriting", None)], (40, 84, 60, 255)),
    lambda: notice("FALLING SAFE", ["It has opinions.", "Don't stand below.", "Don't stand above", "it either."], (196, 130, 20, 255), 60),
    lambda: plate("LOCKER ROOM", "bring your own slippers", (74, 80, 92, 255)),
    lambda: notice("CAFETERIA", ["Mon: soup", "Tue: same soup", "Wed: what's left", "Thu: sick leave"], (40, 84, 60, 255), 58),
    lambda: notice("SAFE CODE", ["mother-in-law's", "birthday.", "Nobody can", "remember it."], (150, 110, 30, 255), 64),
    lambda: plate("HALL 1", "there was never a hall 2", (74, 80, 92, 255)),
    lambda: banner([(200, "QUOTA 110%", 84, "hud", YEL), (304, "30% of it on paper only", 44, "handwriting", None)], (150, 38, 34, 255)),
    lambda: notice("TIME CARDS", ["Punch your own.", "Not your buddy's.", "Not from home.", ("Come on, Hank.", 58)], INKD, 60),
    lambda: notice("ELEVATOR", ["Closed since", "opening day.", "The stairs are", "in great shape."], (40, 84, 150, 255), 58),
    lambda: notice("LAYOFFS", ["are handled by", "the front desk.", "She was", "laid off too."], RED, 60, 60),
    lambda: banner([(176, "SOLD OUT", 90, "hud", INKD), (270, "future overpriced lofts", 56, "hud", (150, 38, 34, 255)), (354, "from 200 sq ft", 48, "handwriting", INKD)], YEL),
]
def penguin():
    """Szyld: pingwin w szaliku na krze."""
    im = banner([], (52, 116, 168, 255)); d = ImageDraw.Draw(im)
    E(d, 256, 372, 150, 30, (214, 238, 248, 255)); E(d, 256, 250, 88, 118, INKD); E(d, 256, 276, 60, 86, CREAM)
    for q in (-1, 1):
        E(d, 256 + q * 28, 186, 20, 24, CREAM); E(d, 256 + q * 24, 190, 8, 10, INKD); E(d, 256 + q * 34, 368, 30, 13, YEL)
    d.polygon([(232 * K, 212 * K), (280 * K, 212 * K), (256 * K, 240 * K)], fill=YEL); R(d, 184, 240, 328, 264, RED, 10); R(d, 292, 252, 322, 322, RED, 8)
    return im


FREEZER = [
    lambda: banner([(170, "THE POLE", 118, "hud", None), (268, "cold storage, colder people", 40, "hud", YEL), (350, "frigid since 1978", 46, "handwriting", None)], (40, 100, 156, 255)),
    penguin,
    lambda: plate("FREEZER 1", "0°F. no warm feelings", (40, 100, 156, 255)),
    lambda: notice("SLIPPERY", ["No running.", "No turning.", "Ideally", "no standing."], (196, 130, 20, 255), 62),
    lambda: notice("SHUT IT!", ["Shut the door.", "The fish are shy", "when warm.", ("(the manager)", 50)], RED, 56, 60),
    lambda: notice("MAMMOTH", ["Do not wake.", "Do not feed.", "Do not ask", "who paid for it."], (40, 100, 156, 255), 62),
    lambda: banner([(176, "FRAGILE", 112, "hud", None), (284, "a swan. real ice, fake class", 40, "hud", None), (360, "summer kills the swan", 42, "handwriting", None)], RED),
    lambda: notice("TEMPERATURE", ["Mon: 0°F", "Tue: 0°F", "Wed: 1°F", "Thu: Zenek opened it"], INKD, 56, 54),
    lambda: banner([(190, "PISTACHIO", 100, "hud", None), (300, "with pistachio! (one)", 46, "handwriting", None)], (92, 140, 62, 255)),
    lambda: banner([(190, "ICE CREAM", 150, "hud", None), (320, "not for the staff", 44, "handwriting", None)], (206, 92, 130, 255)),
    lambda: plate("DISPATCHER", "has a heater. won't share", (74, 80, 92, 255)),
    lambda: notice("HATS", ["are mandatory.", "Lost ears are", "collected Fridays."], (40, 84, 60, 255), 60),
    lambda: banner([(190, "FRESH", 120, "hud", None), (310, "last year", 52, "handwriting", None)], (40, 100, 156, 255)),
    lambda: notice("COLDER TOGETHER", ["Keep the frozen stuff", "side by side.", "It melts", "slower!"], (40, 84, 150, 255), 56, 52),
    lambda: plate("LOADING DOCK", "reverse until it crunches", (74, 80, 92, 255)),
    lambda: notice("SHIFTS", ["Roman: Mon-Sun", "Roman: nights", "Roman: Christmas", ("(the penguin)", 50)], INKD, 58),
]
def witraz(seed, sun):
    """Witraż: ołowiane szprosy, promienie i lilie."""
    im, d = sheet((60, 56, 64, 255), (10, 10, 502, 502)); r = random.Random(seed)
    glass = [(236, 176, 74, 255), (226, 120, 74, 255), (112, 158, 190, 255), (150, 118, 176, 255), (240, 208, 140, 255), (104, 156, 120, 255)]
    c = (256, 196)
    for i in range(20):
        a0, a1 = math.tau * i / 20, math.tau * (i + 1) / 20
        for r0, r1, k in ((66, 170, 0), (178, 420, 3)):
            q = [(c[0] + math.cos(a) * rr, c[1] + math.sin(a) * rr) for a, rr in ((a0 + .02, r0), (a1 - .02, r0), (a1 - .02, r1), (a0 + .02, r1))]
            q = [(min(max(x, 18), 494) * K, min(max(y, 18), 494) * K) for x, y in q]
            b = glass[(i + k + r.randrange(2)) % 6]; d.polygon(q, fill=tuple(int(v * r.uniform(.88, 1.06)) if v * 1.06 < 255 else 250 for v in b[:3]) + (255,))
    E(d, *c, 60, 60, (250, 214, 110, 255) if sun else (236, 236, 226, 255))
    if not sun:
        E(d, c[0] + 22, c[1] - 12, 46, 46, (112, 158, 190, 255))
    for x, h in ((150, 300), (256, 270), (362, 300)):                       # lilie
        d.line([(x * K, 494 * K), (x * K, h * K + 40 * K)], fill=(60, 56, 64, 255), width=16 * K); d.line([(x * K, 494 * K), (x * K, h * K + 40 * K)], fill=(98, 150, 104, 255), width=9 * K)
        for s_ in (-1, 0, 1):
            q = [(x, h + 62), (x + s_ * 34 - 17, h + 14), (x + s_ * 46, h - 26), (x + s_ * 34 + 17, h + 14)]
            d.polygon([(a * K, b * K) for a, b in q], fill=(250, 240, 224, 255), outline=(60, 56, 64, 255)); d.line([(a * K, b * K) for a, b in q + q[:1]], fill=(60, 56, 64, 255), width=5 * K)
    return im


def before_after():
    """Plakat PRZED / PO: ten sam pan, drugi raz z wciągniętym brzuchem."""
    im = banner([(136, "MIRACLE DIET", 62, "hud", INKD)], (246, 220, 120, 255)); d = ImageDraw.Draw(im)
    for x, t, b in ((146, "BEFORE", 62), (366, "AFTER", 54)):
        E(d, x, 326, b, 58, (238, 178, 140, 255)); R(d, x - 34, 262, x + 34, 300, (238, 178, 140, 255), 14); E(d, x, 226, 36, 40, (238, 178, 140, 255)); E(d, x, 196, 36, 16, (84, 54, 40, 255))
        R(d, x - b + 8, 352, x + b - 8, 388, RED, 14); E(d, x, 334, 5, 6, (150, 90, 70, 255))
        for q in (-1, 1):
            E(d, x + q * 13, 226, 5, 6, INKD); d.line([((x + q * (b - 6)) * K, 292 * K), ((x + q * (b + 16)) * K, 330 * K), ((x + q * (b - 4)) * K, 362 * K)], fill=(238, 178, 140, 255), width=17 * K)
        d.arc([(x - 13) * K, (232 if b > 60 else 226) * K, (x + 13) * K, 250 * K], 200 if b > 60 else 20, 340 if b > 60 else 160, fill=INKD, width=4 * K)
        text(d, (x, 406), t, font("hud", 32), RED)
    return im


def paw_sign():
    im = banner([(300, "PAWS & CLAWS", 66, "hud", None), (372, "pet store, no refunds", 44, "handwriting", YEL)], (34, 104, 112, 255)); d = ImageDraw.Draw(im)
    E(d, 256, 222, 50, 40, CREAM)
    for x, y in ((184, 180), (228, 142), (284, 142), (328, 180)):
        E(d, x, y, 21, 27, CREAM)
    return im


def wanted():
    """List gończy za chomikiem."""
    im = banner([(128, "WANTED", 60, "hud", INKD), (372, "HAMSTER MITCH", 44, "hud", RED), (416, "armed to the teeth", 36, "handwriting", INKD)], (240, 220, 170, 255)); d = ImageDraw.Draw(im); F_ = (206, 132, 62, 255)
    for q in (-1, 1):
        E(d, 256 + q * 54, 184, 22, 24, F_); E(d, 256 + q * 54, 186, 12, 14, (238, 160, 160, 255))
    E(d, 256, 246, 82, 74, F_); E(d, 256, 276, 52, 40, CREAM)
    for q in (-1, 1):
        E(d, 256 + q * 34, 230, 12, 14, INKD); E(d, 256 + q * 30, 226, 4, 5, CREAM); d.line([((256 + q * 56) * K, 204 * K), ((256 + q * 20) * K, 216 * K)], fill=INKD, width=8 * K)
    E(d, 256, 256, 10, 7, (220, 110, 110, 255)); R(d, 246, 276, 266, 298, (255, 255, 255, 255), 3)
    return im


def ancestor(kind):
    """Portret przodka: babka z wąsem, hrabia bez głowy, kot z monoklem."""
    im, d = sheet((58, 44, 40, 255), seed=4); G = (196, 154, 66, 255); SK = (226, 190, 160, 255)
    for i in range(9):
        E(d, 256, 250, 236 - i * 14, 236 - i * 14, (58 + i * 7, 44 + i * 6, 40 + i * 3, 255))
    if kind == 0:
        E(d, 256, 470, 176, 130, (70, 40, 80, 255)); E(d, 256, 232, 88, 104, SK); E(d, 256, 150, 104, 62, (206, 204, 210, 255)); E(d, 256, 92, 44, 38, (206, 204, 210, 255))
        for q in (-1, 1):
            E(d, 256 + q * 92, 206, 26, 60, (206, 204, 210, 255)); E(d, 256 + q * 34, 226, 19, 15, (252, 250, 240, 255)); E(d, 256 + q * 38, 228, 8, 10, INKD)
            d.line([((256 + q * 62) * K, 192 * K), ((256 + q * 16) * K, 206 * K)], fill=(120, 112, 116, 255), width=9 * K); E(d, 256 + q * 30, 284, 32, 11, (150, 144, 150, 255))
        E(d, 256, 258, 13, 20, (206, 160, 130, 255)); d.arc([228 * K, 300 * K, 284 * K, 330 * K], 200, 340, fill=(140, 50, 50, 255), width=6 * K); E(d, 256, 372, 20, 24, G); E(d, 256, 372, 12, 15, (60, 130, 90, 255))
    elif kind == 1:
        E(d, 256, 470, 190, 160, (40, 60, 56, 255)); R(d, 214, 262, 298, 330, (240, 236, 224, 255), 16)
        for q in (-1, 1):
            d.polygon([(256 * K, 330 * K), ((256 + q * 66) * K, 300 * K), ((256 + q * 56) * K, 366 * K)], fill=RED)
        E(d, 372, 396, 58, 66, SK); E(d, 372, 346, 58, 26, (70, 46, 34, 255))                     # głowa pod pachą
        for q in (-1, 1):
            E(d, 372 + q * 21, 388, 11, 11, (252, 250, 240, 255)); E(d, 372 + q * 21, 389, 5, 6, INKD); E(d, 372 + q * 17, 420, 20, 7, (70, 46, 34, 255))
        d.arc([352 * K, 418 * K, 392 * K, 440 * K], 20, 160, fill=(140, 50, 50, 255), width=5 * K)
        d.arc([286 * K, 330 * K, 460 * K, 500 * K], 100, 200, fill=(52, 78, 72, 255), width=34 * K)
    else:
        E(d, 256, 470, 170, 130, (110, 34, 40, 255)); E(d, 256, 250, 108, 98, (62, 60, 68, 255))
        for q in (-1, 1):
            d.polygon([((256 + q * 100) * K, 214 * K), ((256 + q * 96) * K, 110 * K), ((256 + q * 26) * K, 168 * K)], fill=(62, 60, 68, 255)); E(d, 256 + q * 42, 240, 26, 26, (226, 196, 70, 255)); E(d, 256 + q * 42, 240, 7, 20, INKD)
            for i in (-1, 0, 1):
                d.line([((256 + q * 30) * K, 292 * K), ((256 + q * 140) * K, (292 + i * 22) * K)], fill=CREAM, width=4 * K)
        d.arc([252 * K, 194 * K, 344 * K, 286 * K], 0, 360, fill=G, width=8 * K); d.line([(342 * K, 250 * K), (366 * K, 400 * K)], fill=G, width=4 * K); E(d, 256, 282, 13, 9, (220, 130, 130, 255)); E(d, 256, 372, 30, 18, CREAM)
    return im


HAUNTED = [
    lambda: banner([(150, "FOR SALE", 68, "hud", None), (250, "A STEAL!", 104, "hud", YEL), (330, "quiet street,", 48, "handwriting", None), (386, "dead neighbors", 48, "handwriting", None)], (110, 40, 44, 255)),
    lambda: ancestor(0), lambda: ancestor(1), lambda: ancestor(2),
    lambda: banner([(176, "GHOST", 118, "hud", None), (290, "included in the price", 58, "hud", YEL), (366, "(non-refundable)", 50, "handwriting", None)], (60, 44, 84, 255)),
    lambda: notice("HOUSE RULES", ["After midnight", "no howling.", "This includes", "guests."], INKD, 62),
    lambda: notice("DRAFTS", ["The doors shut", "themselves.", "Not the wind.", "It's Jerome."], (60, 44, 84, 255), 58),
    lambda: notice("FURNITURE", ["moves back", "on its own.", "Don't watch.", "They get shy."], (40, 84, 60, 255), 56),
    lambda: notice("SPELLS", ["1. Abracadabra", "2. Hocus pocus", "3. Couch, walk!", "(didn't work)"], RED, 56),
    lambda: banner([(200, "DO NOT FEED", 82, "hud", None), (302, "the trunk", 96, "hud", YEL), (376, "already ate someone", 50, "handwriting", None)], RED),
    lambda: notice("AWARD", ["Best Ghost", "of 1887.", "Runner-up", "didn't show up."], (150, 110, 30, 255), 58),
    lambda: notice("WI-FI", ["network: AFTERLIFE", "password: boooooo", "(five o's)", "signal: dead"], (30, 100, 150, 255), 58),
    lambda: banner([(208, "EYEBALLS", 128, "hud", INKD), (320, "(olives)", 78, "handwriting", RED)], CREAM),
    lambda: banner([(178, "POTION", 100, "hud", None), (286, "pickle soup", 82, "hud", YEL), (362, "left from Tuesday", 48, "handwriting", None)], (40, 84, 60, 255)),
    lambda: plate("LIBRARY", "quiet, or it wakes up", (60, 44, 84, 255)),
    lambda: plate("STUDY", "the count is dead, knock", (60, 44, 84, 255)),
]
def oil(name, height, dx=0, dy=0, bg=((52, 40, 34), (150, 112, 62)), extra=None, crop=None, flip=False, seed=1, plate_=None):
    """Portret przodka: postać z gry jako olej na płótnie - ciemne tło, pociągnięcia pędzla, pożółkły werniks i spękania. Płótno wypełnia pole 12..500."""
    from posters import art
    rng = np.random.default_rng(seed); yy, xx = np.mgrid[0:W, 0:W] / W; t = np.clip(np.hypot(xx - .5, (yy - .42) * .9) / .62, 0, 1)[..., None] ** 1.3; c = np.array(bg[1]) * (1 - t) + np.array(bg[0]) * t; c = c * (1 + .10 * blobs(seed, 26 * K) + .06 * blobs(seed + 1, 8 * K))[..., None]
    im = Image.fromarray(np.dstack([c.clip(0, 255), np.full((W, W), 255)]).astype("u1")); a = art(name, height=height * K, line=5, crop=crop, flip=flip); sh = Image.new("RGBA", (W, W), (0, 0, 0, 0)); x, y = (W - a.width) // 2 + dx * K, W - a.height + dy * K + 8 * K; sh.paste((20, 12, 10, 150), (x + 9 * K, y + 7 * K), a.getchannel("A")); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(9 * K)))
    lay = Image.new("RGBA", (W, W), (0, 0, 0, 0)); lay.paste(a, (x, y), a); im.alpha_composite(lay)
    if extra:
        extra(im, ImageDraw.Draw(im))
    b = np.asarray(im.convert("RGB").filter(ImageFilter.ModeFilter(2 * K + 1 | 1)), float); br = .5 * blobs(seed + 3, 4 * K) + .5 * blobs(seed + 4, 7 * K); b = b * (1 + .07 * br)[..., None] * np.array((1.0, .94, .80)); n = np.abs(blobs(seed + 6, 20 * K) + .45 * blobs(seed + 7, 9 * K)); crack = np.clip((.020 - n) / .014, 0, 1)[..., None] * (.35 + .3 * blobs(seed + 8, 80 * K))[..., None].clip(0, 1); b = b * (1 - crack * .7); v = np.clip(np.hypot(xx - .5, yy - .5) / .72, 0, 1)[..., None] ** 3; b = b * (1 - .55 * v)
    out = Image.new("RGBA", (W, W), (0, 0, 0, 0)); m = Image.new("L", (W, W), 0); ImageDraw.Draw(m).rectangle([8 * K, 8 * K, 504 * K, 504 * K], fill=255); out.paste(Image.fromarray(b.clip(0, 255).astype("u1")), (0, 0), m)
    if plate_:
        d = ImageDraw.Draw(out); R(d, 126, 444, 386, 492, (92, 66, 24, 255), 6); R(d, 129, 445, 383, 488, (222, 178, 84, 255), 5); say(out, (256, 467), plate_, "pismo", 31, (60, 36, 14, 255), 236)
    AGED.append("olej"); return out


def ruff(im, d, y, rx, ry, n=15, x=256):
    """Kreza: biały, marszczony kołnierz."""
    for i in range(n):
        a = math.pi * (i + .5) / n; ex, ey = x - rx * math.cos(a), y + ry * math.sin(a); E(d, ex, ey, rx * 2.3 / n, ry * .52, (150, 140, 128, 255)); E(d, ex, ey - 3, rx * 2.1 / n, ry * .48, (246, 240, 226, 255)); E(d, ex, ey - 1, rx * .8 / n, ry * .28, (176, 166, 150, 255))


def crown(im, d, x, y, w, col=(226, 176, 60, 255)):
    h = w * .52; PG(d, [(x - w / 2, y), (x - w / 2 - 6, y - h), (x - w * .26, y - h * .45), (x, y - h * 1.18), (x + w * .26, y - h * .45), (x + w / 2 + 6, y - h), (x + w / 2, y)], mix(col, (0, 0, 0), .5)); PG(d, [(x - w / 2 + 5, y - 5), (x - w / 2 + 1, y - h + 14), (x - w * .26, y - h * .45 + 8), (x, y - h * 1.18 + 14), (x + w * .26, y - h * .45 + 8), (x + w / 2 - 1, y - h + 14), (x + w / 2 - 5, y - 5)], col)
    R(d, x - w / 2, y - 14, x + w / 2, y + 4, mix(col, (0, 0, 0), .25), 4)
    for q, c in ((-.5, RED), (0, (50, 120, 190, 255)), (.5, RED)):
        E(d, x + q * (w + 12) * (1 if q else 0), y - h * (1.18 if q == 0 else 1), 9, 9, c)
    for i in range(5):
        E(d, x - w * .38 + i * w * .19, y - 5, 6, 6, ((60, 150, 90, 255), (236, 236, 236, 255))[i % 2])


HAUNTED2 = [
    lambda: banner([(166, "OPEN HOUSE", 96, "hud", YEL), (268, "we can't close it", 62, "hud", None), (350, "HELL ESTATES since 1666", 46, "handwriting", None)], (110, 32, 38, 255)),
    lambda: oil("szef", 372, 0, 0, ((34, 26, 40), (124, 84, 70)), lambda im, d: (ruff(im, d, 418, 150, 46), crown(im, d, 258, 156, 150)), seed=5, plate_="Count Jerome, 1666"),
    lambda: oil("o_tesciowa", 440, 6, 0, ((30, 38, 34), (120, 118, 74)), lambda im, d: ruff(im, d, 392, 118, 34, x=262), seed=8, plate_="Duchess No"),
    lambda: oil("o_gwiazda", 440, 0, 0, ((40, 28, 24), (160, 96, 60)), None, seed=11, plate_="Lady T. (left angry)"),
    lambda: banner([(166, "DO NOT PULL", 96, "hud", None), (268, "seriously, Kevin", 66, "hud", YEL), (350, "stairs get slippery", 50, "handwriting", None)], RED),
    lambda: notice("ROOMMATE DEAL", ["Attic: Jerome", "Fridge: Jerome", "Rent: you", ("Signed: X (forced)", 54)], (60, 44, 84, 255), 201, 60),
    lambda: banner([(176, "9 ROOMS, 1 SOUL", 78, "hud", INKD), (276, "cold spots = free A/C", 58, "hud", (150, 38, 34, 255)), (352, "screams well in the evening", 46, "handwriting", INKD)], (240, 226, 180, 255)),
    lambda: banner([(176, "WALK-IN CLOSET", 80, "hud", None), (276, "walk-out not included", 58, "hud", YEL), (352, "nobody complained yet", 48, "handwriting", None)], (40, 84, 60, 255)),
    lambda: notice("SEANCE TODAY", ["We have", "a medium.", ("Also L and XL.", 66), "Bring a snack."], (104, 52, 140, 255), 203, 64),
    lambda: banner([(166, "LIVE", 150, "hud", None), (288, "3 watching. 2 breathing", 58, "hud", YEL), (358, "smash that boo button", 48, "handwriting", None)], (176, 30, 40, 255)),
    lambda: notice("REQUESTS", ["The organ plays", "one song.", "He dances", ("every. single. time.", 56)], (150, 110, 30, 255), 205, 62),
    lambda: notice("SHHH", ["Great-grandma", "is dead tired.", ("Wake her =", 60), "your problem."], (40, 60, 110, 255), 207, 62),
    lambda: banner([(172, "NOW EATING", 92, "hud", YEL), (276, "junk mail & taxes", 66, "hud", None), (352, "fingers by appointment", 48, "handwriting", None)], (52, 74, 44, 255)),
    lambda: banner([(158, "SOLD!", 130, "hud", None), (258, "returned. sold! returned.", 54, "hud", YEL), (344, "record: 4 nights", 54, "handwriting", None)], (176, 40, 36, 255)),
    lambda: notice("GHOST WANTED", ["(as in: caught)", "Bring own pants,", "spare pants,", "and a mop."], (30, 100, 90, 255), 209, 60),
    lambda: banner([(172, "KNIGHT RENTAL", 84, "hud", INKD), (272, "$9/h, squeaks free", 60, "hud", (150, 38, 34, 255)), (350, "may contain an uncle", 48, "handwriting", INKD)], (206, 206, 214, 255)),
]

ZOO = [
    paw_sign,
    wanted,
    lambda: notice("FISH", ["Don't knock.", "They don't", "knock", "on yours."], (30, 100, 150, 255), 64),
    lambda: banner([(200, "DO NOT TILT", 56, "hud", None), (290, "SOMEBODY LIVES HERE", 62, "hud", YEL), (366, "~ ~ ~ ~", 60, "handwriting", None)], (30, 100, 150, 255)),
    lambda: notice("HENRY THE PARROT", ["He talks. Too much.", "He knows your", "bank password."], (40, 120, 60, 255), 52),
    lambda: notice("SIGMUND THE SNAKE", ["Very gentle.", "Just likes", "hugging.", "For ages."], RED, 58),
    lambda: banner([(178, "KIBBLES & BITES", 98, "hud", None), (276, "dog food, 33 lbs", 62, "hud", YEL), (356, "flavor: mailman", 54, "handwriting", None)], (190, 84, 30, 255)),
    lambda: notice("PRICE LIST", ["fish: $5", "2nd fish: give it a week", "turtle: installments", "(he has time)"], (34, 104, 112, 255), 54),
    lambda: plate("BACKSTAGE", "quiet, they're plotting", (34, 104, 112, 255)),
    lambda: banner([(206, "REX", 128, "hud", INKD), (320, "the real owner", 64, "handwriting", RED)], CREAM),
    lambda: notice("RULES", ["Lock the cages.", "Count Sigmund", "twice", "a day."], INKD, 54),
    lambda: notice("HOT DEAL", ["Buy two hamsters,", "wait a month,", "get fourteen."], (196, 130, 20, 255), 54),
    lambda: banner([(188, "FRESH", 92, "hud", None), (288, "BUGS", 104, "hud", YEL), (368, "they just showed up", 52, "handwriting", None)], (74, 104, 40, 255)),
    lambda: notice("FREE CAT", ["to a good home.", "The cat disagrees.", "Help."], (140, 60, 110, 255), 52),
    lambda: notice("TURTLE", ["escaped in March.", "He has reached", "the register."], (74, 104, 40, 255), 60),
    lambda: banner([(200, "GROOMER", 96, "hud", None), (296, "for dogs", 66, "hud", YEL), (366, "you can sit too, sir", 50, "handwriting", None)], (150, 60, 110, 255)),
]
def doom_face():
    """Tarcza zegara teściowej: od piątej do szóstej czerwone pole, przy szóstej jej usta."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); E(d, 256, 256, 252, 252, (250, 242, 222, 255)); d.pieslice([10 * K, 10 * K, 502 * K, 502 * K], 60, 90, fill=(232, 92, 74, 255)); E(d, 256, 256, 176, 176, (250, 242, 222, 255))
    for i in range(60):
        a = math.tau * i / 60; r0 = 214 if i % 5 else 200; LN(d, [(256 + r0 * math.sin(a), 256 - r0 * math.cos(a)), (256 + 236 * math.sin(a), 256 - 236 * math.cos(a))], INK, 3 if i % 5 else 9)
    for i in range(1, 13):
        a = math.tau * i / 12; x, y = 256 + 168 * math.sin(a), 256 - 168 * math.cos(a); say(im, (x, y), str(i), "plakat", 58 if i != 6 else 84, RED if i == 6 else INK, 120)
    say(im, (256, 168), "SHE'S BACK", "wysoki", 44, RED, 200); say(im, (256, 206), "at six", "pismo", 36, INK, 160); d = ImageDraw.Draw(im)
    PG(d, [(212, 338), (238, 326), (256, 332), (274, 326), (300, 338), (274, 356), (256, 360), (238, 356)], (176, 30, 44, 255)); LN(d, [(214, 339), (256, 343), (298, 339)], (90, 10, 20, 255), 3)
    a = np.asarray(im, float).copy(); a[..., :3] *= (1 + .03 * blobs(71, 9 * K))[..., None]; AGED.append("tarcza"); return Image.fromarray(a.clip(0, 255).astype("u1"))


def closer(stage):
    """Portret teściowej w trzech ujęciach: ogród, próg, twarz na całą ramę."""
    if stage == 0:
        def garden(im, d):
            pass
        im = oil("o_tesciowa", 210, 60, -70, ((120, 150, 120), (196, 214, 190)), None, seed=21); return im
    if stage == 1:
        return oil("o_tesciowa", 452, 0, 6, ((58, 44, 40), (170, 126, 90)), None, seed=22)
    def fury(im, d):
        for x, y, q in ((60, 120, 30), (40, 84, 22), (452, 120, 30), (474, 84, 22)):
            E(d, x, y, q, q * .8, (240, 236, 230, 235))
    return oil("o_tesciowa", 900, 26, 372, ((90, 14, 16), (224, 60, 40)), fury, seed=23)


STAIRS2 = [
    lambda: banner([(166, "SOFA EXPRESS", 90, "hud", YEL), (268, "up to 154 lb by rope", 52, "hud", None), (350, "over: by gravity", 58, "handwriting", None)], (30, 100, 150, 255)),
    lambda: notice("THE BASKET", ["Under 154: flies", "Over 154: flies", ("(just faster)", 66), "Look up! Always."], RED, 901, 58),
    lambda: banner([(166, "QUIET HOURS", 96, "hud", INKD), (268, "6 AM - 6 AM", 74, "hud", RED), (350, "slippers are loaded", 50, "handwriting", INKD)], (240, 226, 180, 255)),
    lambda: notice("MR. ZENON", ["lives here (2011)", "Likes tea.", ("Weighs 176 lb", 58), "Ask nicely."], (40, 84, 150, 255), 903, 60),
    lambda: banner([(166, "THIS LIFT TALKS", 76, "hud", YEL), (268, "don't answer", 70, "hud", None), (350, "she remembers", 56, "handwriting", None)], (60, 44, 84, 255)),
    lambda: notice("THE STAIRS", ["1st: warm-up", "2nd: regret", ("3rd: prayer", 68), "4th: why"], INKD, 905, 66),
    lambda: banner([(166, "FREE TO TAKE", 92, "hud", None), (268, "pram, barrel, uncle", 56, "hud", YEL), (350, "uncle: not free", 54, "handwriting", None)], (74, 104, 40, 255)),
    lambda: notice("PICKLES", ["belong to no. 3", "He counts them.", ("He KNOWS.", 74), "- no. 3"], (74, 104, 40, 255), 907, 60),
    lambda: notice("THE PARROT", ["repeats all", "Aunt's secrets:", ("cover her up", 60), "before guests"], (190, 84, 30, 255), 909, 60),
    lambda: notice("FOUND", ["1 slipper, size 9", "left, plaid,", ("still warm", 68), "Thrower: known"], (150, 40, 80, 255), 911, 58),
    lambda: banner([(166, "BIKES HANG", 98, "hud", YEL), (268, "neighbors don't", 62, "hud", None), (350, "house rule no. 4", 52, "handwriting", None)], (52, 84, 60, 255)),
    lambda: notice("HOUSE MEETING", ["Topic: stairs", "For: 0", ("Against: legs", 60), "Cake: eaten"], (104, 52, 140, 255), 913, 62),
    lambda: banner([(166, "880 - ZENON", 98, "hud", INKD), (268, "= 704 lb. do the math", 50, "hud", RED), (350, "or do the stairs", 56, "handwriting", INKD)], (206, 214, 214, 255)),
    lambda: banner([(166, "NO SOFAS", 118, "hud", None), (272, "after 1938", 74, "hud", YEL), (352, "we don't know how", 50, "handwriting", None)], (120, 66, 34, 255)),
    lambda: notice("KNOCK CODE", ["1x: friend", "2x: landlord", ("3x: compote", 66), "BANG: slipper"], (40, 104, 96, 255), 915, 64),
    lambda: banner([(166, "SMILE", 130, "hud", YEL), (278, "3rd floor is watching", 52, "hud", None), (350, "through the peephole", 50, "handwriting", None)], (150, 60, 110, 255)),
]


MILL2 = [
    lambda: banner([(166, "HELEN", 134, "hud", YEL), (280, "feeds on coal & overtime", 50, "hud", None), (352, "est. 1904, hot since", 52, "handwriting", None)], (40, 92, 62, 255)),
    lambda: banner([(166, "FREIGHT HOIST", 82, "hud", INKD), (268, "max 1 honest boss", 60, "hud", RED), (350, "or 285 lb of anything else", 46, "handwriting", INKD)], (240, 206, 70, 255)),
    lambda: notice("HOIST", ["1. Feed Helen", "2. Turn crank", ("No steam? PRAY.", 56), "Never stand below"], RED, 801, 58),
    lambda: banner([(166, "ON STRIKE", 120, "hud", None), (274, "since 1989", 76, "hud", YEL), (352, "back after lunch", 56, "handwriting", None)], RED),
    lambda: banner([(166, "SOUP OF THE DAY", 72, "hud", YEL), (268, "yesterday's", 80, "hud", None), (352, "day: 1974", 56, "handwriting", None)], (120, 66, 34, 255)),
    lambda: notice("MENU", ["Soup, red", "Soup, green", ("Soup, brave", 70), "Bun (paperweight)"], (150, 40, 80, 255), 803, 58),
    lambda: banner([(166, "THE PRESS", 112, "hud", YEL), (272, "hands off. or hands flat", 50, "hud", None), (350, "she can't tell", 56, "handwriting", None)], (60, 58, 66, 255)),
    lambda: notice("NAP ROOM", ["Union nap: 8 h", "Private nap: 2 h", ("Work: ask Ed", 66), "Ed is napping."], (40, 84, 150, 255), 805, 60),
    lambda: banner([(166, "SMILING COGS", 84, "hud", INKD), (268, "we press the smile in", 52, "hud", RED), (350, "nobody asked why", 54, "handwriting", INKD)], (240, 226, 180, 255)),
    lambda: notice("QUALITY", ["Round? Good.", "Square? Export.", ("Smiling? Cog.", 66), "Crying? HR."], (74, 104, 40, 255), 807, 62),
    lambda: notice("PRESSURE", ["Green: work", "Yellow: hurry", ("Red: run", 78), "Black: too late"], INKD, 809, 66),
    lambda: banner([(166, "OUR FOUNDER", 92, "hud", YEL), (270, "found it, kept it", 60, "hud", None), (350, "sold it on Tuesday", 54, "handwriting", None)], (104, 34, 48, 255)),
    lambda: notice("DEMANDS", ["1. Chairs (soft)", "2. Longer Friday", ("3. Cake", 80), "4. More cake"], (190, 84, 30, 255), 811, 60),
    lambda: banner([(166, "NO SMOKING", 104, "hud", None), (272, "except Helen", 72, "hud", YEL), (352, "you ask her", 58, "handwriting", None)], (150, 40, 44, 255)),
    lambda: notice("WORKER OF THE", ["MONTH: the safe", "never late", ("never moved", 66), "(until today)"], (104, 52, 140, 255), 813, 60),
    lambda: banner([(166, "PLEASE KNOCK", 88, "hud", INKD), (268, "the boss is golden", 58, "hud", (120, 66, 34, 255)), (350, "literally", 62, "handwriting", INKD)], (236, 214, 150, 255)),
]


SCRAP2 = [
    lambda: banner([(166, "THE MAGNET", 98, "hud", YEL), (270, "couch in circle, pull lever", 48, "hud", None), (350, "or stand there yourself", 48, "handwriting", None)], (150, 40, 44, 255)),
    lambda: banner([(166, "THE BOSS", 112, "hud", YEL), (272, "of all things flat", 62, "hud", None), (350, "kneel. mind the oil", 50, "handwriting", None)], (60, 44, 84, 255)),
    lambda: notice("GOOD CUBE", ["6 sides (min.)", "No springs", ("No passengers", 60), "Smells of regret"], (40, 84, 150, 255), 701, 62),
    lambda: banner([(166, "HORN QUARTET", 84, "hud", INKD), (268, "honk if you're scrap", 58, "hud", RED), (350, "(there are six of us)", 48, "handwriting", INKD)], (240, 214, 120, 255)),
    lambda: banner([(166, "HIRE ME!", 118, "hud", YEL), (274, "will crush for oil", 62, "hud", None), (350, "no couches. bad back", 48, "handwriting", None)], (40, 104, 96, 255)),
    lambda: notice("DOG OF THE", ["MONTH: Rusty", "(only dog)", ("Bit: 1 tire", 66), "Regrets: 0"], INKD, 703, 66),
    lambda: notice("CAR MENU", ["Hatchback: light", "Wagon: filling", ("Limo: to share", 60), "EV: tingly"], (150, 40, 80, 255), 705, 60),
    lambda: notice("COMBO", ["3 in a row: confetti", "6: respect", ("9: I cry", 70), "0: go home"], (190, 84, 30, 255), 707, 56),
    lambda: banner([(166, "RUNS GREAT", 100, "hud", INKD), (270, "downhill", 78, "hud", RED), (352, "wheels sold separately", 48, "handwriting", INKD)], (240, 232, 210, 255)),
    lambda: banner([(166, "DAYS WITHOUT", 82, "hud", INKD), (260, "an accident: 0", 72, "hud", RED), (350, "record: also 0", 54, "handwriting", INKD)], (234, 214, 176, 255)),
    lambda: banner([(166, "NO NOSTALGIA", 86, "hud", None), (270, "past the yellow line", 58, "hud", YEL), (350, "it was just a chair, Dave", 46, "handwriting", None)], (52, 84, 60, 255)),
    lambda: notice("DIPLOMA", ["Best Corner", "Flattest Volvo", ("Rust: honors", 62), "- Me, to me"], (120, 90, 30, 255), 709, 62),
    lambda: banner([(166, "FREE HUGS", 108, "hud", YEL), (270, "from the crusher", 62, "hud", None), (350, "one per customer. ever", 48, "handwriting", None)], (150, 60, 110, 255)),
    lambda: banner([(166, "BUY 2 WRECKS", 86, "hud", None), (268, "get 3rd stuck to you", 56, "hud", YEL), (350, "(magnet sale)", 54, "handwriting", None)], (30, 100, 150, 255)),
    lambda: notice("MISSING", ["1 forklift", "last seen:", ("on the magnet", 58), "Reward: a cube"], RED, 711, 62),
    lambda: banner([(166, "KEEP OUT", 118, "hud", None), (272, "of the good pile", 62, "hud", YEL), (350, "the bad pile is fine", 50, "handwriting", None)], (60, 58, 66, 255)),
]


MIL = [
    doom_face, lambda: closer(0), lambda: closer(1), lambda: closer(2),
    lambda: banner([(166, "WIPE YOUR FEET", 80, "hud", None), (268, "or carry yourself", 60, "hud", YEL), (350, "I count the prints", 52, "handwriting", None)], (150, 40, 44, 255)),
    lambda: banner([(166, "FELT SLIPPERS", 82, "hud", INKD), (268, "like in a museum", 60, "hud", (150, 38, 34, 255)), (350, "you break it, you marry it", 46, "handwriting", INKD)], (234, 214, 176, 255)),
    lambda: banner([(166, "SMILE!", 124, "hud", YEL), (276, "the cats are recording", 56, "hud", None), (352, "24 / 7 / forever", 52, "handwriting", None)], (40, 70, 120, 255)),
    lambda: notice("HOUSE RULES", ["Sit on plastic.", "Breathe quietly.", ("Don't touch: all", 58), "Smile at 6."], (150, 40, 80, 255), 501, 60),
    lambda: notice("SON-IN-LAW", ["may use:", "- the chair", ("- that's it", 66), "- not that chair"], INKD, 503, 62),
    lambda: banner([(166, "PRINTS TODAY", 84, "hud", INKD), (262, "", 40, "hud", INKD), (356, "acceptable: 0", 52, "handwriting", RED)], (240, 232, 210, 255)),
    lambda: notice("PHONE", ["1st ring: run", "2nd: run faster", ("3rd: too late", 62), "Never say couch."], RED, 505, 62),
    lambda: banner([(166, "FOR SUNDAY", 96, "hud", YEL), (270, "43 cutlets. counted", 56, "hud", None), (350, "I know there were 43", 50, "handwriting", None)], (120, 66, 34, 255)),
    lambda: notice("GUEST ROOM", ["Not for guests.", "The sofa is new.", ("(1987)", 70), "Look only."], (74, 104, 40, 255), 507, 62),
    lambda: banner([(166, "THE RUG", 116, "hud", None), (274, "is flat. always was", 60, "hud", YEL), (350, "don't look under", 52, "handwriting", None)], (52, 84, 60, 255)),
    lambda: notice("6 PM CHECK", ["Dust: finger", "Fridge: sniff", ("Couch: WHERE", 66), "Marriage: hmm"], (104, 52, 140, 255), 509, 60),
    lambda: banner([(166, "DO NOT MOVE", 92, "hud", None), (268, "since 1991", 74, "hud", YEL), (350, "the dust outlines match", 46, "handwriting", None)], (60, 58, 66, 255)),
]


HOARD = [
    lambda: banner([(166, "7 CATS", 130, "hud", YEL), (280, "find them all", 66, "hud", None), (352, "pet = attendance", 52, "handwriting", None)], (150, 60, 110, 255)),
    lambda: banner([(166, "DO NOT OPEN", 94, "hud", None), (268, "it's holding", 66, "hud", YEL), (350, "since 1983", 56, "handwriting", None)], RED),
    lambda: notice("TO THROW OUT", ["1. nothing", "2. nothing", ("3. the list?", 62), "No. Keep the list."], (40, 84, 150, 255), 601, 60),
    lambda: banner([(166, "NEWSPAPERS", 92, "hud", INKD), (268, "1971 - tomorrow", 62, "hud", RED), (350, "in order. DON'T", 54, "handwriting", INKD)], (236, 226, 200, 255)),
    lambda: banner([(166, "BAG OF BAGS", 92, "hud", None), (268, "take one, leave two", 58, "hud", YEL), (350, "it breathes", 56, "handwriting", None)], (30, 100, 150, 255)),
    lambda: notice("PIEROGI", ["today: 214", "guests: 2", ("so 107 each", 62), "No, you're not full."], (190, 84, 30, 255), 603, 58),
    lambda: banner([(166, "THE SCARF", 104, "hud", (150, 38, 34, 255)), (272, "98 feet and counting", 56, "hud", INKD), (350, "for whom? for winter", 50, "handwriting", INKD)], (248, 222, 180, 255)),
    lambda: notice("THIS WAY", ["left: 1974", "right: 1986", ("ahead: jars", 62), "exit: ask a cat"], INKD, 605, 62),
    lambda: banner([(166, "MIGHT BE USEFUL", 74, "hud", YEL), (264, "SOMEDAY", 96, "hud", None), (352, "(day not found)", 52, "handwriting", None)], (74, 104, 40, 255)),
    lambda: notice("CAT ROLL CALL", ["Mruczek x2", "The President", ("Cutlet, Halina", 56), "That New One"], (104, 52, 140, 255), 607, 60),
    lambda: banner([(166, "LIDS", 130, "hud", INKD), (280, "no pots. just lids", 60, "hud", RED), (352, "the pots are upstairs", 48, "handwriting", INKD)], (206, 214, 214, 255)),
    lambda: banner([(166, "UPSTAIRS?", 104, "hud", None), (270, "there is no upstairs", 58, "hud", YEL), (350, "only more boxes", 54, "handwriting", None)], (120, 66, 34, 255)),
    lambda: notice("HEATING", ["Stove: 1 log", "Cat: 3 cats", ("Scarf: 5 ft", 64), "Love: free"], (190, 84, 30, 255), 609, 64),
    lambda: banner([(166, "SAVE STRING", 92, "hud", INKD), (268, "too short to use", 62, "hud", RED), (350, "4 boxes full", 54, "handwriting", INKD)], (240, 226, 180, 255)),
    lambda: notice("GRANDSON!", ["Eat.", "Hat on.", ("Eat again.", 72), "Call me."], (150, 40, 80, 255), 611, 72),
    lambda: banner([(166, "EST. 1962", 110, "hud", YEL), (272, "nothing left since", 62, "hud", None), (350, "(grandpa tried)", 52, "handwriting", None)], (60, 44, 84, 255)),
]


SPLIT = [
    lambda: banner([(186, "HERS", 176, "hud", None), (318, "you may look", 60, "handwriting", (255, 236, 200, 255))], (226, 78, 122, 255)),
    lambda: banner([(186, "HIS", 190, "hud", None), (318, "whatever's left", 60, "handwriting", YEL)], (38, 70, 126, 255)),
    lambda: banner([(166, "MEDIATOR", 104, "hud", YEL), (270, "$300 an hour", 66, "hud", None), (350, "sighs billed separately", 48, "handwriting", None)], (52, 50, 58, 255)),
    lambda: notice("DOG CUSTODY", ["Mon-Wed: hers", "Thu-Sat: his", ("Sunday: dog's", 64), "Walks: nobody"], (196, 130, 20, 255), 401, 62),
    lambda: notice("PIN GUIDE", ["knee: ouch", "back: OUCH", ("heart: empty", 62), "(tried twice)"], (150, 40, 80, 255), 403, 64),
    lambda: banner([(166, "MY LITTLE HARLEY", 74, "hud", (226, 78, 122, 255)), (268, "she had it for 1 weekend", 52, "hud", INKD), (350, "it had glitter. it still does", 44, "handwriting", (226, 78, 122, 255))], CREAM),
    lambda: banner([(166, "WEDDING CAKE", 84, "hud", INKD), (270, "50 / 50", 100, "hud", (150, 38, 34, 255)), (354, "the groom fell first", 48, "handwriting", INKD)], (250, 226, 226, 255)),
    lambda: notice("BATHROOM", ["hers: 6 to 9", "his: 9 to 9:04", ("seat: DOWN", 70), "(court order)"], (40, 110, 150, 255), 405, 62),
    lambda: banner([(166, "BORDER", 118, "hud", None), (276, "passports, please", 62, "hud", YEL), (352, "no snacks across the tape", 46, "handwriting", None)], (176, 40, 36, 255)),
    lambda: notice("WHO GETS WHAT", ["house: lawyer", "car: lawyer", ("cat: left us both", 54), "debts: shared!"], INKD, 407, 60),
    lambda: banner([(166, "FREE HUSBAND", 86, "hud", YEL), (268, "slightly used", 66, "hud", None), (350, "will deliver. today.", 52, "handwriting", None)], (226, 78, 122, 255)),
    lambda: banner([(166, "DAYS SINCE", 84, "hud", INKD), (262, "LAST PLATE:", 84, "hud", INKD), (358, "0", 110, "hud", RED)], (240, 214, 120, 255)),
    lambda: notice("NEW WI-FI", ["password:", "YourMotherWasRight", ("(no spaces)", 58), "(she was)"], (104, 52, 140, 255), 409, 56),
    lambda: notice("RETURN SLIP", ["item: vows", "used: 9 years", ("reason: snoring", 58), "refund: none"], (90, 90, 96, 255), 411, 62),
    lambda: banner([(166, "MAN CAVE", 106, "hud", YEL), (272, "population: 1", 66, "hud", None), (350, "mostly crying", 52, "handwriting", None)], (38, 70, 126, 255)),
    lambda: banner([(166, "YOGA & RAGE", 88, "hud", None), (268, "inhale. exhale. invoice", 54, "hud", YEL), (350, "namaste out of my house", 46, "handwriting", None)], (150, 60, 110, 255)),
]

ZOO2 = [
    lambda: notice("THE PLAN", ["1. Nap", "2. ???", ("3. WORLD", 74), "4. Nap (big one)"], INKD, 301, 66),
    lambda: banner([(168, "SMALL GECKO", 92, "hud", YEL), (272, "grows a little", 64, "hud", None), (350, "sorry. so sorry.", 54, "handwriting", None)], (46, 104, 60, 255)),
    lambda: notice("GROOMER", ["wash: $10", "cut: $15", ("humans: $9", 62), "(we don't ask)"], (150, 60, 110, 255), 303, 62),
    lambda: banner([(166, "SPEEDY 500", 96, "hud", YEL), (270, "live since March", 62, "hud", None), (350, "place your bets & a chair", 46, "handwriting", None)], RED),
    lambda: banner([(166, "MYSTERY PET", 90, "hud", None), (274, "$5, alive (probably)", 60, "hud", YEL), (350, "shake = we'll know", 50, "handwriting", None)], (104, 52, 140, 255)),
    lambda: banner([(166, "CASHIER: REX", 88, "hud", INKD), (270, "pays in ham", 72, "hud", RED), (352, "he's a very good boss", 50, "handwriting", INKD)], CREAM),
    lambda: banner([(166, "HAMSTER METRO", 80, "hud", None), (270, "mind the gap", 70, "hud", YEL), (352, "delays: none. ever.", 50, "handwriting", None)], (30, 90, 150, 255)),
    lambda: banner([(166, "DO NOT TAP", 100, "hud", None), (272, "they tap back", 66, "hud", YEL), (352, "and they remember", 52, "handwriting", None)], (30, 100, 150, 255)),
    lambda: banner([(166, "TREATS", 122, "hud", (150, 38, 34, 255)), (276, "shake = crowd", 66, "hud", INKD), (352, "yes, also for the snake", 48, "handwriting", INKD)], (250, 226, 150, 255)),
    lambda: notice("LOST & FOUND", ["Lost: snake.", "Found: snake.", ("Lost: snake.", 66), "Found: carpet?"], (74, 104, 40, 255), 305, 60),
    lambda: banner([(166, "PET A PET", 100, "hud", YEL), (270, "$2 / minute", 66, "hud", None), (350, "the cat charges double", 48, "handwriting", None)], (34, 104, 112, 255)),
    lambda: notice("STAFF ONLY", ["Knock first.", "If it meows,", ("knock again.", 62), "Bring tuna."], RED, 307, 62),
    lambda: banner([(166, "FISH OFFICE", 92, "hud", None), (270, "open space. very wet", 56, "hud", YEL), (350, "HR = human repellent", 48, "handwriting", None)], (24, 60, 104, 255)),
    lambda: banner([(166, "SUNKEN MOVERS", 78, "hud", INKD), (268, "lift with your gills", 60, "hud", RED), (350, "est. 1987, sank 1987", 50, "handwriting", INKD)], YEL),
    lambda: notice("OF THE MONTH", ["Rex.", "Before: Rex.", ("Before that:", 56), "also Rex."], (196, 130, 20, 255), 309, 62),
    lambda: banner([(166, "ADOPT A ROCK", 88, "hud", INKD), (268, "never dies, never sheds", 54, "hud", RED), (350, "Sold out. Somehow.", 52, "handwriting", INKD)], (206, 206, 200, 255)),
]
GYM = [
    lambda: banner([(180, "IRON BRO", 72, "hud", YEL), (264, "gym", 62, "hud", None), (346, "gains or refunds. no refunds", 54, "handwriting", None)], (42, 40, 44, 255)),
    before_after,
    lambda: notice("PRICE LIST", ["membership: a kidney", "cancelling: ha ha", "shower: please", "mirror: free"], (40, 84, 60, 255), 56),
    lambda: banner([(230, "135 LBS", 150, "hud", YEL), (352, "eyeballed", 60, "handwriting", None)], (42, 40, 44, 255)),
    lambda: banner([(180, "PAIN IS TEMPORARY", 88, "hud", None), (296, "gym selfies are forever", 56, "hud", YEL), (366, "(sadly)", 46, "handwriting", None)], RED),
    lambda: notice("MIRACLE DIET", ["Mon: salad", "Tue: photo of salad", "Wed: water", "Thu: pizza"], RED, 58),
    lambda: banner([(200, "THE SCALE", 120, "hud", INKD), (318, "LIES", 104, "hud", (150, 38, 34, 255))], CREAM),
    lambda: banner([(170, "PROTEIN", 112, "hud", None), (280, "22 lbs", 74, "hud", YEL), (360, "flavor: drywall", 52, "handwriting", None)], (40, 100, 156, 255)),
    lambda: plate("LOCKER ROOM", "smell at your own risk", (42, 40, 44, 255)),
    lambda: notice("WEIGHTS", ["Put them", "back. Yes, you.", "Not on the floor.", "Not on Zenek."], INKD, 58),
    lambda: notice("NO MOANING", ["after 10 pm.", "The neighbors", "keep joining in."], (196, 130, 20, 255), 62),
    lambda: banner([(200, "ONE MORE", 96, "hud", None), (306, "REP!", 118, "hud", YEL), (384, "said the paramedic", 40, "handwriting", None)], (40, 84, 60, 255)),
    lambda: notice("PERSONAL BEST", ["Zenek: 265 lbs", "(with the bench", "and a paramedic)"], (40, 84, 150, 255), 58),
    lambda: notice("KARATE", ["is cancelled.", "Sensei's belt", "shrank in", "the laundry."], RED, 56, 58),
    lambda: banner([(190, "YOGA BALL", 110, "hud", None), (300, "do not sit", 58, "hud", None), (368, "in stilettos", 54, "handwriting", None)], (150, 60, 110, 255)),
    lambda: notice("TREADMILL", ["Since 2019", "nobody got anywhere.", "Keep trying."], INKD, 58),
]

PLUM = (74, 44, 66, 255)
FUNERAL = [
    lambda: banner([(168, "LAST STOP", 47, "hud", (236, 190, 60, 255)), (256, "funeral home", 48, "hud", None), (346, "zero complaints so far", 46, "handwriting", None)], PLUM),
    lambda: witraz(3, True),
    lambda: witraz(8, False),
    lambda: notice("PRICE LIST", ["oak: ouch", "pine: cheaper", "cardboard: it happens", "payments: for life"], PLUM, 60),
    lambda: banner([(170, "HOT DEAL", 92, "hud", YEL), (268, "2nd urn free", 50, "hud", None), (352, "stock up!", 54, "handwriting", None)], RED),
    lambda: notice("DO NOT TILT", ["The lid", "pops open.", "Then it won't", "close again."], RED, 60, 58),
    lambda: plate("SHOWROOM", "try before you die", PLUM),
    lambda: plate("OFFICE", "quiet, manager is lying down", PLUM),
    lambda: notice("HOUSE RULES", ["No running.", "No clapping.", "No asking", "for an encore."], INKD, 62),
    lambda: banner([(180, "FROM THE GUYS", 72, "hud", INKD), (262, "at the office", 60, "hud", INKD), (348, "who does the report now?", 46, "handwriting", (150, 38, 34, 255))], CREAM),
    lambda: banner([(190, "OAK 3000", 88, "hud", INKD), (280, "tested on the manager", 36, "hud", INKD), (352, "he slept great", 52, "handwriting", INKD)], (222, 178, 92, 255)),
    lambda: banner([(210, "THIS IS NOT", 110, "hud", INKD), (330, "COFFEE", 130, "hud", (150, 38, 34, 255))], CREAM),
    lambda: banner([(160, "YOUR AD", 56, "hud", YEL), (240, "could be", 52, "hud", YEL), (330, "HERE", 92, "hud", YEL)], (62, 60, 66, 255)),
    lambda: banner([(200, "THE LAST", 84, "hud", None), (296, "RIDE", 110, "hud", YEL), (372, "0 to 6 feet under", 44, "handwriting", None)], RED),
    lambda: notice("GUEST BOOK", ["So peaceful.", "5 stars. Dying to", "come back.", "(Zenek)"], (40, 84, 60, 255), 56),
    lambda: notice("FOUND", ["a set of teeth", "(smiling).", "Claim at the office,", "quickly."], (196, 130, 20, 255), 54),
]
SCRAP = [
    lambda: banner([(172, "SCRAP KING", 104, "hud", YEL), (268, "we buy, we sell, we crush", 36, "hud", None), (350, "no emotional baggage", 46, "handwriting", None)], (92, 58, 36, 255)),
    lambda: notice("PRICE LIST", ["couch: $1", "couch with mouse:", "$1 and a mouse", "mother-in-law: no"], (40, 84, 60, 255), 56),
    lambda: notice("CRUSHER", ["Do not enter.", "Do not peek.", "Do not test", "with your hand."], RED, 62, 60),
    lambda: banner([(176, "THROW IT IN", 100, "hud", INKD), (280, "no damage charges here", 44, "hud", INKD), (360, "finally!", 56, "handwriting", (150, 38, 34, 255))], YEL),
    lambda: plate("OFFICE", "cash only, no receipts", (74, 80, 92, 255)),
    lambda: notice("BAD DOG", ["Very bad.", "Sometimes gets up.", "Barked once", "(2019)."], INKD, 60),
    lambda: banner([(190, "MAGNET", 116, "hud", None), (300, "remove watch and pacemaker", 42, "handwriting", None)], RED),
    lambda: notice("WE DON'T BUY", ["- trains", "- other people's gates", "- railroads", "(ever again)"], RED, 60, 58),
    lambda: banner([(190, "FOR SALE", 96, "hud", None), (290, "car, condition: flat", 46, "hud", YEL), (360, "one careful owner, once", 44, "handwriting", None)], (40, 100, 156, 255)),
    lambda: notice("THE SCALE", ["It's accurate.", "It cheats", "just a little.", "In our favor."], (40, 84, 150, 255), 60),
    lambda: plate("ENTRANCE", "exit as a cube", (40, 84, 60, 255)),
    lambda: banner([(200, "PARTS", 116, "hud", None), (310, "for everything. almost", 44, "handwriting", None)], (74, 80, 92, 255)),
    lambda: notice("CRUSHED TODAY", ["a washer", "another washer", "Zenek's dreams", "(they were tight)"], INKD, 54, 50),
    lambda: notice("LOST & FOUND", ["watch from a couch", "teeth from a chair", "mouse (alive)"], (196, 130, 20, 255), 54),
    lambda: plate("TIRES", "all summer tires now", (92, 58, 36, 255)),
    lambda: banner([(230, "$10", 170, "hud", INKD), (350, "for two", 56, "handwriting", (150, 38, 34, 255))], CREAM),
]
def crane_can():
    """Napój "Dźwig": hak dźwigu niosący kanapę."""
    im, d = sheet((28, 30, 38, 255), (0, 60, 512, 452)); Y_ = (246, 196, 52, 255)
    for i in range(-1, 9):                                              # taśma ostrzegawcza
        for y in (60, 428):
            PG(d, [(i * 64, y + 24), (i * 64 + 32, y + 24), (i * 64 + 56, y), (i * 64 + 24, y)], Y_)
    text(d, (256, 148), "CRANE", font("hud", 122), Y_)
    LN(d, [(256, 214), (256, 262)], CREAM, 9); d.arc([232 * K, 252 * K, 280 * K, 300 * K], -60, 200, fill=CREAM, width=10 * K)
    LN(d, [(256, 300), (176, 334)], CREAM, 5); LN(d, [(256, 300), (336, 334)], CREAM, 5)
    R(d, 168, 326, 344, 372, (214, 70, 52, 255), 14); R(d, 150, 344, 188, 392, (184, 52, 40, 255), 12); R(d, 324, 344, 362, 392, (184, 52, 40, 255), 12); R(d, 184, 362, 328, 392, (232, 96, 72, 255), 8)
    text(d, (256, 413), "drink now, sue later", font("handwriting", 29), CREAM)
    return im


def fake_note():
    """Banknot, który nie przejdzie w żadnym sklepie."""
    im, d = sheet((150, 190, 136, 255), (0, 110, 512, 402)); G = (66, 104, 62, 255)
    R(d, 14, 124, 498, 388, None, 16, outline=G, width=7 * K)
    for i in range(5):
        E(d, 256, 256, 112 - i * 9, 112 - i * 9, (166 + i * 9, 204 + i * 6, 150 + i * 9, 255))
    R(d, 196, 236, 316, 290, (120, 78, 48, 255), 16); R(d, 180, 262, 212, 316, (98, 62, 38, 255), 12); R(d, 300, 262, 332, 316, (98, 62, 38, 255), 12); R(d, 206, 282, 306, 316, (146, 98, 62, 255), 8)
    for q in (-1, 1):
        E(d, 256 + q * 22, 256, 11, 12, CREAM); E(d, 256 + q * 22, 258, 5, 6, INKD)
    d.arc([232 * K, 256 * K, 280 * K, 284 * K], 25, 155, fill=INKD, width=5 * K)
    PG(d, [(212, 236), (222, 196), (240, 218), (256, 188), (272, 218), (290, 196), (300, 236)], (236, 190, 60, 255))    # korona
    for x in (82, 430):
        text(d, (x, 206), "100", font("hud", 74), G)
    text(d, (84, 316), "couch", font("handwriting", 44), G); text(d, (430, 316), "allegedly", font("handwriting", 44), G)
    return im


def cassette():
    im, d = sheet((244, 236, 214, 255), (10, 90, 502, 422))
    R(d, 10, 90, 502, 160, (214, 70, 52, 255)); R(d, 10, 160, 502, 184, (246, 196, 52, 255)); R(d, 10, 184, 502, 208, (48, 140, 140, 255))
    text(d, (256, 262), "HITS", font("hud", 88), INKD); text(d, (256, 330), "for carrying wardrobes", font("handwriting", 58), INKD); text(d, (256, 388), "side B: groaning", font("handwriting", 38), RED)
    return im


def bullseye():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for r, c in ((246, (206, 52, 44, 255)), (198, CREAM), (150, (206, 52, 44, 255)), (102, CREAM), (54, (246, 196, 52, 255))):
        E(d, 256, 256, r, r, c)
    return im


GEAR = [
    lambda: banner([(188, "BUBBLE", 124, "hud", None), (296, "WRAP", 72, "hud", YEL), (372, "pop therapy", 46, "handwriting", None)], (38, 96, 150, 255)),
    crane_can,
    lambda: banner([(190, "LUBE", 136, "hud", INKD), (300, "silicone", 66, "hud", RED), (374, "slide into it, couch", 50, "handwriting", INKD)], (246, 200, 66, 255)),
    lambda: banner([(178, "DONUTS", 104, "hud", (190, 50, 92, 255)), (282, "for the client", 62, "hud", INKD), (360, "(and the cops)", 54, "handwriting", INKD)], (252, 240, 222, 255)),
    lambda: banner([(178, "DRY ICE", 84, "hud", None), (284, "-109°F", 104, "hud", (170, 226, 244, 255)), (372, "do not lick", 56, "handwriting", None)], (30, 78, 130, 255)),
    lambda: banner([(180, "SUPER GLUE", 88, "hud", RED), (280, "XXL", 110, "hud", INKD), (370, "bonds everything, incl. you", 40, "handwriting", INKD)], (246, 200, 66, 255)),
    fake_note,
    lambda: banner([(168, "THIS SIDE", 74, "hud", INKD), (256, "BACK!", 104, "hud", RED), (358, "(tested once)", 50, "handwriting", INKD)], CREAM),
    lambda: banner([(190, "MAX 130 LBS", 86, "hud", None), (290, "aim for the middle", 84, "hud", YEL), (370, "not the edge", 52, "handwriting", None)], (190, 44, 40, 255)),
    lambda: banner([(190, "MAX 440 LBS", 78, "hud", INKD), (290, "we weigh your brother-in-law too", 46, "hud", RED), (366, "~ the management", 48, "handwriting", INKD)], (246, 200, 66, 255)),
    lambda: banner([(210, "PFFFT!", 128, "hud", (150, 30, 70, 255)), (330, "it was the chair, honest", 56, "handwriting", (150, 30, 70, 255))], (0, 0, 0, 0)),
    lambda: banner([(184, "CONFETTI", 88, "hud", None), (288, "BANG! 120 dB", 66, "hud", YEL), (368, "not at the client's ceiling", 46, "handwriting", None)], (110, 50, 130, 255)),
    cassette, bullseye,
    lambda: banner([(200, "BEFORE", 118, "hud", INKD), (318, "& AFTER", 100, "hud", RED), (388, "it was already scratched!", 40, "handwriting", INKD)], CREAM),
    lambda: banner([(174, "1 PERSON", 88, "hud", None), (268, "or", 54, "handwriting", None), (350, "1 COUCH", 88, "hud", YEL)], (38, 96, 150, 255)),
]
SHEETS = {"klatka2": (STAIRS2, "klatka2"), "fabryka2": (MILL2, "fabryka2"), "zlom2": (SCRAP2, "zlom2"), "tesciowa2": (MIL, "tesciowa2"), "babcia2": (HOARD, "babcia2"), "rozwod2": (SPLIT, "rozwod2"), "zoolog2": (ZOO2, "zoolog2"), "dwor2": (HAUNTED2, "dwor2"), "pogrzeb2": (FUNERAL2, "pogrzeb2"), "willa": (VILLA, "willa"), "silownia2": (GYM2, "silownia2"), "klub2": (CLUB2, "klub2"), "galeria2": (ART2, "galeria2"), "startup2": (START2, "startup2"), "mikro2": (MICRO2, "mikro2"), "sprzet": (GEAR, "sprzet"), "dwor": (HAUNTED, "dwor"), "zoolog": (ZOO, "zoolog"), "silownia": (GYM, "silownia"), "pogrzeb": (FUNERAL, "pogrzeb"), "zlom": (SCRAP, "zlom"), "chlodnia": (FREEZER, "chlodnia"), "fabryka": (FACTORY, "fabryka"), "port": (PORT, "port"), "port2": (PORT2, "port2"), "klub": (CLUB, "klub"), "galeria": (ART, "galeria"), "startup": (START, "startup"), "mikro": (MICRO, "mikro"), "blok": (BLOCK, "blok"), "naklejki": (CELLS, "naklejka"), "klatka": (STAIRS, "klatka")}


def _sheet(name):
    cells, src = SHEETS[name]
    out = Image.new("RGBA", (4 * C, 4 * C), (0, 0, 0, 0))
    for i, f in enumerate(cells):
        p = SRC / f"{src}_{i}.png"
        if p.exists():
            a = np.asarray(Image.open(p).convert("RGB").resize((C, C), Image.LANCZOS)).astype(int)
            key = (a[..., 0] > 200) & (a[..., 1] < 90) & (a[..., 2] > 200)
            im = Image.fromarray(np.dstack([a, np.where(key, 0, 255)]).astype("u1"))
        else:
            n = len(AGED); im = f(); share = np.asarray(im.getchannel("A")).mean() / 255
            if len(AGED) == n and .30 < share < .985:                     # rysunek na kartce
                im = aged(im, seed_of(name, i), "paper")
            im = im.resize((C, C), Image.LANCZOS)
        out.paste(im, (i % 4 * C, i // 4 * C))
    lekki_png.save(out, ROOT / f"assets/textures/wnetrza/{name}.png")


def main():
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex:
        list(ex.map(_sheet, [n for n in SHEETS if not sys.argv[1:] or n in sys.argv[1:]]))



if __name__ == "__main__":
    main()
