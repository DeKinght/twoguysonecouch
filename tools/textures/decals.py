"""Atlas naklejek i obrazków we wnętrzach domów ze zleceń: 4 x 4 pola po 512 px -> assets/textures/wnetrza/naklejki.png.

    python tools/textures/decals.py
Obraz z nowe_assety/gemini/naklejka_<nr>.png zastępuje rysowane pole (różowe tło #FF00FF = przezroczyste).
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "nowe_assety" / "gemini"
FONTS = ROOT / "assets" / "ui" / "fonts"
C = 512
K = 2       # nadpróbkowanie
W = C * K


def font(name, size):
    return ImageFont.truetype(str(FONTS / f"{name}.ttf"), int(size * K))


def text(d, xy, s, f, fill, angle=0, im=None, anchor="mm"):
    if angle and im is not None:
        t = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(t).text((im.size[0] / 2, im.size[1] / 2), s, font=f, fill=fill, anchor="mm")
        t = t.rotate(angle, resample=Image.BICUBIC)
        im.alpha_composite(t.transform(im.size, Image.AFFINE, (1, 0, im.size[0] / 2 - xy[0] * K, 0, 1, im.size[1] / 2 - xy[1] * K)))
        return
    d.text((xy[0] * K, xy[1] * K), s, font=f, fill=fill, anchor=anchor, align="center")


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
        text(d, (256, 256 + (i - (n - 1) / 2) * size * 1.0), t, font("handwriting", k), ink, r.uniform(-3, 3), im)
    if tape:
        R(ImageDraw.Draw(im), 196, 40, 316, 84, (226, 208, 150, 255))
    return im


def sale():
    im, d = sheet((206, 40, 36, 255), (10, 90, 502, 422))
    R(d, 24, 104, 488, 408, None, 10, outline=(255, 250, 240, 255), width=7 * K)
    text(d, (256, 172), "NA SPRZEDAŻ", font("hud", 70), (255, 250, 240, 255))
    text(d, (256, 262), "dom z charakterem", font("handwriting", 58), (255, 232, 150, 255))
    text(d, (256, 312), "(i dwoma właścicielami)", font("handwriting", 40), (255, 232, 150, 255))
    text(d, (256, 372), "tel. 500 100 900", font("hud", 44), (255, 250, 240, 255))
    return im


def lawyer():
    im, d = sheet((244, 240, 228, 255), (30, 110, 482, 402))
    R(d, 30, 110, 482, 178, (38, 48, 70, 255))
    text(d, (256, 144), "MEC. ROZWODZKI", font("hud", 44), (238, 214, 140, 255))
    text(d, (256, 232), "Rozwód ekspresowy", font("hud", 40), (38, 48, 70, 255))
    text(d, (256, 282), "w 24 h albo pół żony gratis", font("handwriting", 44), (120, 40, 40, 255))
    LN(d, [(80, 324), (432, 324)], (180, 170, 150, 255), 3)
    text(d, (256, 362), "ul. Sądowa 13", font("hud", 34), (90, 90, 96, 255))
    return im


def calendar():
    im, d = sheet((250, 248, 242, 255), (50, 20, 462, 492))
    R(d, 50, 20, 462, 130, (176, 44, 44, 255))
    text(d, (256, 78), "WOLNOŚĆ", font("hud", 62), (255, 250, 240, 255))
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
    text(d, (256, 82), "WOLNA DROGA", font("hud", 50), (70, 34, 26, 255)); text(d, (256, 440), "życie zaczyna się po 40", font("handwriting", 44), (70, 34, 26, 255))
    return im


def poster_yoga():
    im, d = sheet((236, 214, 206, 255), (70, 10, 442, 502))
    E(d, 256, 226, 130, 130, (244, 232, 214, 255))
    c = (168, 98, 104, 255)
    E(d, 256, 138, 24, 27, c); PG(d, [(236, 172), (276, 172), (286, 258), (226, 258)], c)
    LN(d, [(240, 182), (196, 232), (180, 268)], c, 14); LN(d, [(272, 182), (316, 232), (332, 268)], c, 14)
    LN(d, [(240, 262), (166, 296), (250, 304)], c, 24); LN(d, [(272, 262), (346, 296), (262, 304)], c, 24)
    f = font("handwriting", 60)
    text(d, (256, 372), "żyj, śmiej się,", f, (120, 64, 70, 255)); text(d, (256, 430), "kochaj", f, (120, 64, 70, 255))
    LN(d, [(186, 436), (330, 424)], (40, 40, 44, 255), 6); text(d, (256, 476), "dziel majątek", font("handwriting", 40), (40, 40, 44, 255))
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
    text(d, (120, 116), "mama", font("handwriting", 46), (210, 70, 90, 255)); text(d, (392, 116), "tata", font("handwriting", 46), (60, 100, 170, 255)); text(d, (256, 200), "pies", font("handwriting", 40), (200, 140, 30, 255))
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
    for i, s in enumerate(("Kuba 7 lat", "Kuba 6 lat", "Kuba 5 lat", "Burek (stoi)", "Kuba 3 lata")):
        y = 70 + i * 92
        LN(d, [(120, y), (230, y + (-4, 3, -2, 4, 0)[i])], (70, 60, 56, 255), 6)
        text(d, (250, y), s, font("handwriting", 46), (70, 60, 56, 255), anchor="lm")
    return im


def keys():
    im, d = sheet((196, 160, 110, 255), (30, 130, 482, 382))
    text(d, (256, 186), "KLUCZE", font("hud", 50), (90, 56, 30, 255))
    for x, s in ((120, "jej"), (256, "jego"), (392, "teściowa")):
        E(d, x, 262, 9, 9, (190, 160, 70, 255)); text(d, (x, 310), s, font("handwriting", 46), (90, 56, 30, 255))
    LN(d, [(330, 318), (454, 304)], (170, 40, 40, 255), 7)
    return im


PINK, BLUE = (246, 196, 204, 255), (184, 210, 232, 255)
CELLS = [
    lambda: wedding("l"), lambda: wedding("r"),
    lambda: note([("JEJ", 210)], PINK, (150, 30, 60, 255), 1), lambda: note([("JEGO", 170)], BLUE, (26, 48, 96, 255), 2),
    sale, lawyer, calendar,
    lambda: note([("NIE DOTYKAĆ!", 72), "to moje", ("(sofa też)", 66)], (250, 232, 130, 255), (40, 40, 46, 255), 3, 84),
    poster_motor, poster_yoga, kid, dart, height, keys,
    lambda: note(["kanapa: ja", "telewizor: ja", "teściowa: ty", ("podpis: ........", 60)], (250, 248, 240, 255), (40, 50, 110, 255), 5, 78),
    lambda: note([("Połowa lodówki", 74), "= dolna", ("NIE pytaj", 66)], BLUE, (26, 48, 96, 255), 6, 84),
]


def main():
    out = Image.new("RGBA", (4 * C, 4 * C), (0, 0, 0, 0))
    for i, f in enumerate(CELLS):
        p = SRC / f"naklejka_{i}.png"
        if p.exists():
            a = np.asarray(Image.open(p).convert("RGB").resize((C, C), Image.LANCZOS)).astype(int)
            key = (a[..., 0] > 200) & (a[..., 1] < 90) & (a[..., 2] > 200)
            im = Image.fromarray(np.dstack([a, np.where(key, 0, 255)]).astype("u1"))
        else:
            im = f().resize((C, C), Image.LANCZOS)
        out.paste(im, (i % 4 * C, i // 4 * C))
    out.save(ROOT / "assets/textures/wnetrza/naklejki.png", optimize=True)


if __name__ == "__main__":
    main()
