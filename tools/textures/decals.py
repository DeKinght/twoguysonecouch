"""Atlas naklejek i obrazków we wnętrzach domów ze zleceń: 4 x 4 pola po 512 px -> assets/textures/wnetrza/naklejki.png.

    python tools/textures/decals.py [arkusz ...]
Obraz z nowe_assety/gemini/naklejka_<nr>.png zastępuje rysowane pole (różowe tło #FF00FF = przezroczyste).
"""
import math
import random
import sys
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


# --- klatka schodowa ---
INK, RED = (44, 44, 50, 255), (176, 40, 36, 255)
CREAM = (248, 242, 226, 255)


def floor_no(n):
    """Numer piętra malowany od szablonu."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    E(d, 256, 256, 236, 236, (58, 92, 78, 255)); E(d, 256, 256, 212, 212, CREAM); E(d, 256, 256, 198, 198, (58, 92, 78, 255))
    text(d, (256, 238), str(n), font("hud", 270), CREAM); text(d, (256, 388), "PIĘTRO", font("hud", 52), CREAM)
    return im


def notice(head, lines, col=RED, seed=1, size=62):
    """Ogłoszenie administracji: pasek z nagłówkiem, pinezka, pismo ręczne."""
    im, d = sheet(CREAM, (50, 20, 462, 492))
    R(d, 50, 20, 462, 122, col)
    text(d, (256, 74), head, fit(d, "hud", 66, head, 380), CREAM)
    r = random.Random(seed)
    for k, t in enumerate(lines):
        big = isinstance(t, tuple)
        text(d, (256, 176 + k * 300 / max(len(lines) - .2, 1)), t[0] if big else t, font("handwriting", t[1] if big else size), INK, r.uniform(-2, 2), im)
    E(ImageDraw.Draw(im), 256, 28, 13, 13, (236, 190, 60, 255))
    return im


def lost_cat():
    im, d = sheet(CREAM, (50, 10, 462, 502))
    text(d, (256, 58), "ZAGINĄŁ KOT", font("hud", 64), RED)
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
    text(d, (256, 386), "wabi się PREZES", font("handwriting", 56), INK); text(d, (256, 436), "nie reaguje.", font("handwriting", 56), INK)
    text(d, (256, 480), "nagroda: 20 zł i kot", font("handwriting", 40), RED)
    return im


def tearoff():
    im, d = sheet((250, 244, 200, 255), (40, 20, 472, 492))
    text(d, (256, 76), "SPRZEDAM", font("hud", 72), (40, 60, 120, 255))
    for i, t in enumerate(("PIANINO", "4 piętro, bez windy", "odbiór własny :)")):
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
    text(d, (256, 196), "Kaśka", font("handwriting", 104), (196, 60, 74, 255)); text(d, (256, 288), "+ Tomek", font("handwriting", 88), (196, 60, 74, 255))
    LN(d, [(196, 300), (366, 280)], INK, 10); text(d, (270, 356), "Marek", font("handwriting", 66), INK)
    return im


def plate(t, sub, col=(38, 66, 120, 255)):
    """Emaliowana tabliczka."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R(d, 14, 116, 498, 396, col, 34); R(d, 30, 132, 482, 380, None, 24, outline=CREAM, width=7 * K)
    text(d, (256, 226 if sub else 256), t, fit(d, "hud", 130 if len(t) < 5 else 74, t, 410), CREAM)
    if sub:
        text(d, (256, 334), sub, fit(d, "hud", 46, sub, 400), CREAM)
    for x in (48, 464):
        E(d, x, 256, 9, 9, (190, 190, 186, 255))
    return im


STAIRS = [
    lambda: floor_no(1), lambda: floor_no(2), lambda: floor_no(3), lambda: floor_no(4),
    lambda: notice("WINDA", [("Nie ma.", 84), ("Nie było.", 84), ("Nie będzie.", 84), "administracja"], RED, 1),
    lambda: notice("CISZA!", ["Nie trzaskać", "drzwiami.", "Nie tłuc się", "kanapą po nocy.", "Lokator spod 7"], (40, 60, 120, 255), 2),
    lost_cat,
    lambda: notice("MYCIE KLATKI", ["pon: Nowakowa", "wt: Nowakowa", "śr: Nowakowa", "czw: Nowakowa", ("(ile można?!)", 54)], (58, 92, 78, 255), 3, 58),
    tearoff, graffiti,
    lambda: plate("13", "KOWALSCY"), lambda: plate("24", "ul. Długa"),
    lambda: plate("ZAKAZ GRY", "w piłkę i na nerwach", (150, 36, 34, 255)), lambda: plate("PIWNICA", "nie zaglądać", (70, 66, 62, 255)),
    lambda: notice("ZEBRANIE", ["Temat: winda.", "Wynik: nie.", ("Kawa: była.", 62)], (150, 96, 30, 255), 4),
    lambda: plate("UWAGA", "stopień (74 razy)", (196, 130, 20, 255)),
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
    text(d, (256, 88), "DYSKOTEKA", font("hud", 62), (250, 206, 90, 255))
    text(d, (256, 388), "w pralni", font("handwriting", 78), CREAM); text(d, (256, 452), "wstęp: 1 proszek", font("handwriting", 50), CREAM)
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
    lambda: big("P", "parter"), lambda: big("1"), lambda: big("2"), lambda: big("3"), lambda: big("4"),
    lambda: plate("400 kg", "max 1 pianino", (150, 36, 34, 255)),
    lambda: notice("DŹWIG", [("Działa.", 84), ("Nie działa.", 84), ("Działa.", 84), "(odpukać)"], NAVY, 21),
    lambda: notice("UWAGA", ["Jak stanie,", "walnąć w panel.", "Trzy razy.", "Nie w lustro!"], RED, 22),
    disco, smiley,
    lambda: plate("24 B", "klatka III", NAVY), lambda: plate("ZSYP", "nie na kanapy", (70, 66, 62, 255)),
    lambda: notice("KTO", ["trzyma rower", "na korytarzu?", ("Będzie sprzedany.", 58), "(tanio)"], (58, 92, 78, 255), 23),
    lambda: notice("CIEPŁA WODA", ["pon: nie", "wt: nie", "śr: może", "czw: gorąca!", "pt: patrz pon."], NAVY, 24, 58),
    lambda: big("BLOK", "RZĄDZI", (176, 48, 60, 255)), lambda: plate("PIŁKA", "w okno = 50 zł", (196, 130, 20, 255)),
]
def door_no(n, area):
    """Modna tabliczka na drzwiach klitki."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R(d, 86, 40, 426, 472, (36, 38, 42, 255), 30)
    text(d, (256, 190), n, font("hud", 230), (242, 190, 60, 255)); text(d, (256, 372), area, font("hud", 84), CREAM)
    return im


def banner(lines, bg, ink=CREAM):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R(d, 10, 90, 502, 422, bg, 18)
    for y, t, s, f, c in lines:
        text(d, (256, y), t, font(f, s), c or ink)
    return im


def flat_plan():
    """Rzut klitki: wszystko w jednym pomieszczeniu, opisane jak pałac."""
    im, d = sheet((246, 242, 232, 255), (40, 20, 472, 492))
    text(d, (256, 60), "APARTAMENT 9 m²", font("hud", 46), (36, 38, 42, 255))
    R(d, 86, 100, 426, 440, (222, 232, 226, 255), 0, outline=(36, 38, 42, 255), width=10 * K)
    c = (120, 130, 130, 255)
    R(d, 104, 118, 214, 178, (242, 190, 60, 255), 8); text(d, (159, 148), "kuchnia", font("hud", 26), (36, 38, 42, 255))
    R(d, 226, 118, 306, 198, (150, 200, 214, 255), 8); text(d, (266, 158), "SPA", font("hud", 30), (36, 38, 42, 255))
    R(d, 318, 118, 408, 208, (214, 150, 140, 255), 8); text(d, (363, 163), "salon", font("hud", 28), (36, 38, 42, 255))
    R(d, 104, 230, 200, 420, (150, 170, 210, 255), 8); text(d, (152, 325), "sypialnia", font("hud", 26), (36, 38, 42, 255), 90)
    text(d, (308, 300), "sala balowa", font("handwriting", 46), c); text(d, (308, 350), "(30 cm)", font("handwriting", 40), c)
    d.rectangle([330 * K, 428 * K, 400 * K, 446 * K], fill=(246, 242, 232, 255))
    text(d, (256, 466), "wizualizacja", font("hud", 24), c)
    return im


INKD = (36, 38, 42, 255)
YEL = (242, 190, 60, 255)
MICRO = [
    lambda: door_no("1", "9 m²"), lambda: door_no("2", "8,5 m²"), lambda: door_no("3", "9 m²"), lambda: door_no("4", "7 m²"), lambda: door_no("5", "9 m²"),
    lambda: banner([(175, "NORA", 150, "hud", None), (300, "RESIDENCE", 74, "hud", YEL), (376, "apartamenty z charakterem", 34, "hud", None)], INKD),
    lambda: banner([(170, "OD 9 m²", 120, "hud", INKD), (280, "z kosztami na 30 lat", 46, "hud", INKD), (356, "ostatnie sztuki!", 64, "handwriting", (176, 40, 40, 255))], YEL),
    flat_plan,
    lambda: banner([(200, "SPRZEDANE", 88, "hud", None), (320, "(nam się też nie śniło)", 52, "handwriting", None)], (176, 40, 40, 255)),
    lambda: notice("REGULAMIN", ["Nie rozkładać", "rąk na boki.", "Goście: max 1", ("(szczupły).", 62)], INKD, 31),
    lambda: notice("PROMOCJA", ["Miejsce", "parkingowe", "większe niż", "mieszkanie!"], (196, 130, 20, 255), 32),
    lambda: plate("SPA", "sedes z kuchnią", (52, 110, 120, 255)),
    lambda: notice("SĄSIAD!", ["Słyszę, jak", "Pan myśli.", "Proszę ciszej.", ("nr 4", 60)], (58, 92, 78, 255), 33),
    lambda: banner([(190, "DOM", 130, "hud", None), (330, "tam, gdzie wejdzie kanapa", 44, "handwriting", None)], (92, 120, 104, 255)),
    lambda: plate("5 kW", "czajnik albo światło", (150, 36, 34, 255)),
    lambda: banner([(200, "BIURO SPRZEDAŻY", 58, "hud", None), (310, "wejdź pojedynczo", 60, "handwriting", YEL)], INKD),
]
def growth():
    """Wykres wzrostu, tylko w drugą stronę."""
    im, d = sheet((250, 250, 246, 255), (14, 30, 498, 482))
    text(d, (256, 72), "NASZ WZROST", font("hud", 56), INKD)
    LN(d, [(60, 120), (60, 420), (460, 420)], INKD, 8)
    LN(d, [(70, 150), (150, 165), (205, 140), (270, 270), (340, 330), (440, 408)], (200, 50, 46, 255), 16)
    PG(d, [(456, 424), (410, 414), (440, 374)], (200, 50, 46, 255))
    text(d, (345, 200), "tu był bankiet", font("handwriting", 44), (90, 100, 110, 255))
    text(d, (256, 452), "styczeń ... komornik", font("hud", 30), (90, 100, 110, 255))
    return im


def org():
    """Struktura firmy: siedmiu prezesów i jeden stażysta."""
    im, d = sheet((246, 242, 232, 255), (14, 14, 498, 498))
    text(d, (256, 54), "NASZ ZESPÓŁ", font("hud", 54), INKD)
    LN(d, [(256, 150), (256, 390)], INKD, 5); LN(d, [(90, 220), (422, 220)], INKD, 5); LN(d, [(90, 220), (90, 260)], INKD, 5); LN(d, [(422, 220), (422, 260)], INKD, 5)
    c = ((242, 190, 60, 255), (150, 200, 214, 255), (214, 150, 140, 255), (160, 196, 150, 255))
    for (x, y, t), k in zip(((256, 130, "CEO"), (90, 270, "CTO"), (256, 270, "CFO"), (422, 270, "CXO")), c):
        R(d, x - 68, y - 34, x + 68, y + 34, k, 14); text(d, (x, y), t, font("hud", 44), INKD)
    R(d, 106, 372, 406, 452, (230, 226, 214, 255), 14, outline=INKD, width=4 * K)
    text(d, (256, 398), "stażysta", font("hud", 38), INKD); text(d, (256, 432), "(robi resztę)", font("handwriting", 36), INKD)
    return im


def kanban():
    im, d = sheet((236, 240, 242, 255), (6, 40, 506, 472))
    c = ((250, 214, 90, 255), (246, 160, 170, 255), (150, 214, 190, 255), (150, 196, 236, 255))
    for i, (t, n) in enumerate((("POMYSŁY", 9), ("W TOKU", 1), ("GOTOWE", 0))):
        x = 12 + i * 164
        text(d, (x + 80, 76), t, font("hud", 34), INKD)
        if i:
            LN(d, [(x, 56), (x, 456)], (150, 156, 160, 255), 4)
        for k in range(n):
            a, b = x + 10 + (k % 3) * 49, 112 + (k // 3) * 78 + (k % 2) * 8
            R(d, a, b, a + 44, b + 54, c[(k * 5 + i) % 4], 3)
            for q in range(3):
                LN(d, [(a + 7, b + 14 + q * 12), (a + 36 - q * 6, b + 14 + q * 12)], (90, 90, 96, 255), 3)
    text(d, (420, 280), "wkrótce!", font("handwriting", 46), (120, 126, 130, 255), 14, im)
    return im


def seized():
    """Naklejka komornika."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R(d, 20, 130, 492, 382, (246, 240, 224, 255), 10, outline=RED, width=12 * K)
    text(d, (256, 218), "ZAJĘTE", font("hud", 126), RED); text(d, (256, 330), "nie oddychać na mebel", font("hud", 38), INKD)
    return im


VIO = (104, 76, 150, 255)
START = [
    lambda: banner([(170, "ZSZYWATO", 98, "hud", None), (265, "Uber dla zszywaczy", 48, "hud", YEL), (350, "już prawie zarabiamy", 50, "handwriting", None)], VIO),
    lambda: banner([(170, "PADNIJ SZYBKO", 68, "hud", INKD), (260, "PADNIJ DROGO", 68, "hud", INKD), (356, "motto założyciela", 48, "handwriting", None)], YEL),
    growth, org, kanban, seized,
    lambda: plate("AKWARIUM", "spotkania o spotkaniach", (40, 104, 130, 255)),
    lambda: plate("SERWEROWNIA", "i toaleta", (74, 80, 92, 255)),
    lambda: plate("STREFA CHILLU", "maks. 4 minuty", (58, 120, 92, 255)),
    lambda: plate("PREZES", "oraz CFO, CTO i kierowca", VIO),
    lambda: notice("CZWARTEK!", ["Owocowy dzień.", "Dziś: pół", "cytryny", ("(wspólnej).", 56)], (196, 130, 20, 255), 41),
    lambda: notice("WI-FI", ["sieć: BOGACTWO", "hasło:", "zaplace_jutro", ("(serio)", 56)], VIO, 42, 54),
    lambda: banner([(180, "DNI BEZ ZWOLNIEŃ", 54, "hud", None), (310, "0", 190, "hud", YEL)], INKD),
    lambda: notice("DO KOMORNIKA", ["Ekspres nie", "jest nasz.", "Jednorożec", "też nie."], RED, 43),
    lambda: banner([(200, "MYŚL W CHMURZE", 56, "hud", None), (320, "(rachunki spadną na ziemię)", 44, "handwriting", None)], (70, 130, 170, 255)),
    lambda: notice("KUCHNIA", ["Kto zjadł", "mój jogurt,", "ten dostaje", ("1% udziałów.", 58)], (58, 92, 78, 255), 44),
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
    lambda: banner([(180, "GALERIA NIC", 76, "hud", None), (272, "sztuka nowoczesna", 48, "hud", YEL), (352, "wstęp wolny, wyjście 40 zł", 42, "handwriting", None)], INKD),
    lambda: label("Jamnik, wydech", "2021, stal i ego", "nie przekłuwać"),
    lambda: label("Obiad", "2023, banan, taśma", "termin: czwartek"),
    lambda: label("Bez tytułu (kosz)", "2022, technika własna", "dwa z trzech są z brązu"),
    lambda: label("Źródło, hydraulik", "2020, ceramika", "nie używać. SERIO"),
    lambda: label("Równowaga", "2018, blacha i nerwy", "nie kichać"),
    lambda: label("Lęk nr 4", "2024, szkło", "4, bo trzy już pękły"),
    lambda: notice("NIE DOTYKAĆ", ["Nie siadać.", "Nie wzdychać.", "Nie pytać", "„co to jest”."], RED, 51),
    lambda: notice("DO EKIPY", ["To w rogu to", "wiadro. Zwykłe.", "Proszę nie", "podziwiać."], (58, 92, 78, 255), 52),
    lambda: plate("TOALETA", "to nie instalacja", (40, 104, 130, 255)),
    lambda: plate("MAGAZYN", "sztuka śpi", (74, 80, 92, 255)),
    lambda: banner([(196, "BÓL", 118, "hud", None), (300, "retrospektywa", 60, "hud", YEL), (376, "do niedzieli albo do skutku", 40, "handwriting", None)], (176, 44, 40, 255)),
    lambda: abstract(0), lambda: abstract(1), lambda: abstract(2),
    lambda: banner([(176, "OSTROŻNIE", 92, "hud", (176, 40, 40, 255)), (262, "SZTUKA", 92, "hud", (176, 40, 40, 255)), (358, "ta strona do góry", 46, "handwriting", INKD)], (236, 214, 176, 255)),
]
def rave(k):
    """Plakat imprezy."""
    im, d = sheet(((34, 26, 60, 255), (232, 92, 60, 255))[k], (60, 14, 452, 498))
    if k == 0:
        for i in range(10):
            a = math.tau * i / 10
            PG(d, [(256, 230), (256 + 420 * math.cos(a), 230 + 420 * math.sin(a)), (256 + 420 * math.cos(a + .31), 230 + 420 * math.sin(a + .31))], (70, 40, 130, 255))
        R(d, 0, 0, 59, 512, (0, 0, 0, 0)); R(d, 453, 0, 512, 512, (0, 0, 0, 0)); R(d, 0, 0, 512, 13, (0, 0, 0, 0)); R(d, 0, 499, 512, 512, (0, 0, 0, 0))
        E(d, 256, 230, 92, 92, (250, 80, 150, 255)); E(d, 226, 215, 12, 16, INKD); E(d, 286, 215, 12, 16, INKD); d.arc([206 * K, 200 * K, 306 * K, 290 * K], 20, 160, fill=INKD, width=9 * K)
        text(d, (256, 82), "TECHNO", font("hud", 82), YEL); text(d, (256, 400), "dla dorosłych", font("hud", 44), CREAM); text(d, (256, 456), "koniec o 22:00", font("handwriting", 48), CREAM)
    else:
        text(d, (256, 92), "OSTATNI", font("hud", 76), CREAM); text(d, (256, 170), "WIECZÓR", font("hud", 76), CREAM)
        R(d, 196, 236, 300, 392, YEL, 12); R(d, 188, 214, 308, 254, CREAM, 20); d.arc([286 * K, 262 * K, 346 * K, 352 * K], -90, 90, fill=YEL, width=14 * K)
        text(d, (256, 446), "(znowu)", font("handwriting", 60), INKD)
    return im


def stamp():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    c = (250, 80, 150, 255)
    LN(d, [(256 + 200 * math.cos(t) * (1 + .05 * math.sin(9 * t)), 256 + 200 * math.sin(t) * (1 + .05 * math.sin(9 * t))) for t in (math.tau * i / 90 for i in range(91))], c, 14)
    text(d, (256, 220), "TU BYŁAM", font("handwriting", 96), c, 8, im); text(ImageDraw.Draw(im), (256, 320), "nie pamiętam", font("handwriting", 62), c, 8, im)
    return im


CLUB = [
    lambda: banner([(190, "PIWNICA", 112, "hud", (250, 80, 150, 255)), (296, "klub na parterze", 50, "hud", None), (366, "otwarte, dopóki stoi", 42, "handwriting", YEL)], (26, 22, 40, 255)),
    lambda: rave(0), lambda: rave(1), stamp,
    lambda: notice("SELEKCJA", ["Nie w dresie.", "Nie w kapciach.", "Nie z kanapą.", ("(no dobra)", 58)], RED, 61),
    lambda: plate("SZATNIA", "płaszcz 5 zł, żal 10 zł", (104, 30, 60, 255)),
    lambda: notice("CENNIK", ["Piwo 14", "Woda 16", "Szklanka 3", "Rozmowa 25"], INKD, 62, 66),
    lambda: plate("VIP", "bardzo inny przedział", (150, 110, 30, 255)),
    lambda: plate("ZAPLECZE", "tu się nie tańczy", (74, 80, 92, 255)),
    lambda: plate("TOALETY", "oba rodzaje zajęte", (40, 104, 130, 255)),
    lambda: notice("UWAGA ŚLISKO", ["To nie woda.", "Nie biegać.", "Nie lizać.", ("Serio, Marek.", 58)], (196, 130, 20, 255), 63),
    lambda: banner([(200, "DJ SPOKÓJ", 84, "hud", (110, 220, 255, 255)), (310, "gra, bo go nie wypuszczamy", 42, "handwriting", None)], (26, 22, 40, 255)),
    lambda: notice("ZGUBIONO", ["Godność,", "sobota, ok. 2:00.", "Znalazcę proszę", "o dyskrecję."], (104, 76, 150, 255), 64, 56),
    lambda: banner([(180, "ZAMYKAMY", 92, "hud", INKD), (270, "czynsz 1, my 0", 54, "hud", INKD), (354, "dziękujemy za tańce", 50, "handwriting", (176, 40, 40, 255))], YEL),
    lambda: notice("REKORD", ["Fliper:", "1. ZDZICH 9999", "2. ZDZICH 9998", "3. żona 12000"], (40, 104, 130, 255), 65, 54),
    graffiti,
]
PORT = [
    lambda: banner([(176, "NABRZEŻE 13", 84, "hud", None), (268, "magazyn i nic więcej", 44, "hud", YEL), (350, "wjazd tylko na chwilę", 42, "handwriting", None)], (44, 70, 92, 255)),
    lambda: banner([(200, "NIE PYTAĆ", 92, "hud", (178, 40, 40, 255)), (310, "serio, nie pytać", 52, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: banner([(190, "NIE CIEKNIE", 78, "hud", (52, 128, 40, 255)), (300, "to wilgoć naturalna", 46, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: banner([(190, "NIE TYKA", 96, "hud", (178, 40, 40, 255)), (300, "proszę nie słuchać", 48, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: banner([(190, "NIE SZCZEKA", 78, "hud", (40, 84, 150, 255)), (300, "nie karmić", 54, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: notice("ŁADUNEK", ["1. skrzynia", "2. skrzynia", "3. skrzynia", "4. nieważne"], INKD, 60),
    lambda: notice("DYŻURNY", ["Nic nie widział.", "Nic nie słyszał.", "Kanapkę zjadł", "ktoś inny."], (44, 70, 92, 255), 60),
    lambda: plate("BIURO", "nieczynne od czynu", (74, 80, 92, 255)),
    lambda: notice("KONTROLA", ["wtorek 9:00.", "W poniedziałek", "sprzątamy", "do zera."], RED, 60),
    lambda: banner([(200, "TYLKO DYWAN", 78, "hud", INKD), (304, "zwykły. Ciężki.", 52, "handwriting", INKD)], CREAM),
    lambda: banner([(190, "KANAPKI", 92, "hud", (40, 84, 150, 255)), (300, "Zenka. Nie otwierać!", 46, "handwriting", INKD)], CREAM),
    lambda: banner([(180, "OWOCE", 110, "hud", None), (290, "(to nie są owoce)", 50, "handwriting", YEL)], (52, 110, 62, 255)),
    lambda: plate("STREFA", "wolna od pytań", (178, 40, 40, 255)),
    lambda: banner([(200, "GÓRA", 110, "hud", (178, 40, 40, 255)), (310, "chyba", 60, "handwriting", INKD)], (214, 178, 124, 255)),
    lambda: notice("GRAFIK", ["Noc: Zenek", "Dzień: nikt", "Alibi: Zenek"], (52, 110, 62, 255), 64),
    lambda: banner([(200, "ZUPA", 110, "hud", (52, 128, 40, 255)), (310, "beczka 4 z 3", 54, "handwriting", INKD)], YEL),
]
def worker():
    """Przodownik miesiąca: w ramce jest sejf z wąsami."""
    im = notice("PRZODOWNIK", ["", "", "", ("miesiąca (386.)", 46)], RED, 54); d = ImageDraw.Draw(im)
    R(d, 156, 146, 356, 372, YEL, 10); R(d, 168, 158, 344, 360, (180, 200, 206, 255), 6)
    R(d, 188, 190, 324, 344, (74, 80, 92, 255), 12); E(d, 226, 232, 12, 12, CREAM); E(d, 286, 232, 12, 12, CREAM); E(d, 228, 234, 5, 5, INKD); E(d, 284, 234, 5, 5, INKD)
    d.arc([206 * K, 262 * K, 258 * K, 306 * K], 180, 350, fill=INKD, width=11 * K); d.arc([254 * K, 262 * K, 306 * K, 306 * K], 190, 360, fill=INKD, width=11 * K)
    d.arc([236 * K, 296 * K, 276 * K, 322 * K], 20, 160, fill=CREAM, width=5 * K)
    return im


FACTORY = [
    lambda: banner([(170, "POSTĘP", 116, "hud", None), (268, "Zakłady Trybików, rok zał. 1952", 32, "hud", YEL), (350, "postępu brak od 1989", 44, "handwriting", None)], (150, 38, 34, 255)),
    lambda: notice("BHP", ["Palec to nie", "narzędzie.", "Drugi palec", "też nie."], RED, 62),
    worker,
    lambda: plate("PREZES", "pukać nisko", (92, 58, 36, 255)),
    lambda: plate("SEKRETARIAT", "prezesa nie ma. Pani też", (92, 58, 36, 255)),
    lambda: banner([(160, "DNI BEZ WYPADKU", 54, "hud", None), (268, "0", 150, "hud", YEL), (372, "(rekord: 1)", 44, "handwriting", None)], (40, 84, 60, 255)),
    lambda: notice("UWAGA SEJF", ["Zjeżdża sam.", "Nie stać na dole.", "Nie stać", "na górze też."], (196, 130, 20, 255), 60),
    lambda: plate("SZATNIA", "kapcie własne", (74, 80, 92, 255)),
    lambda: notice("STOŁÓWKA", ["pn: zupa", "wt: ta sama zupa", "śr: co zostało", "cz: zwolnienie"], (40, 84, 60, 255), 58),
    lambda: notice("SZYFR", ["urodziny", "teściowej.", "Nikt nie", "pamięta."], (150, 110, 30, 255), 64),
    lambda: plate("HALA 1", "hali 2 nigdy nie było", (74, 80, 92, 255)),
    lambda: banner([(200, "NORMA 110%", 84, "hud", YEL), (304, "z czego 30% na papierze", 44, "handwriting", None)], (150, 38, 34, 255)),
    lambda: notice("KARTY", ["Odbijać swoją.", "Nie kolegi.", "Nie z domu.", ("Heniek, no.", 58)], INKD, 60),
    lambda: notice("WINDA", ["Nieczynna", "od otwarcia.", "Schody", "w dobrej formie."], (40, 84, 150, 255), 58),
    lambda: notice("ZWOLNIENIA", ["wydaje pani", "z sekretariatu.", "Pani też", "zwolniona."], RED, 60, 60),
    lambda: banner([(176, "SPRZEDANE", 90, "hud", INKD), (270, "tu będą lofty", 56, "hud", (150, 38, 34, 255)), (354, "od 19 metrów", 48, "handwriting", INKD)], YEL),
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
    lambda: banner([(170, "BIEGUN", 118, "hud", None), (268, "chłodnia pełna wrażeń", 40, "hud", YEL), (350, "zimno od 1978", 46, "handwriting", None)], (40, 100, 156, 255)),
    penguin,
    lambda: plate("KOMORA 1", "-18°. Ciepło nie wchodzić", (40, 100, 156, 255)),
    lambda: notice("ŚLISKO", ["Nie biegać.", "Nie skręcać.", "Najlepiej", "nie stać."], (196, 130, 20, 255), 62),
    lambda: notice("ZAMYKAĆ!", ["Drzwi zamykać.", "Ryby się wstydzą", "jak ciepło.", ("(kierownik)", 50)], RED, 56, 60),
    lambda: notice("MAMUT", ["Nie budzić.", "Nie karmić.", "Nie pytać,", "skąd jest."], (40, 100, 156, 255), 62),
    lambda: banner([(176, "KRUCHE", 112, "hud", None), (284, "łabędź. Prawdziwy lód", 40, "hud", None), (360, "jak lato, to po łabędziu", 42, "handwriting", None)], RED),
    lambda: notice("TEMPERATURA", ["pn: -18", "wt: -18", "śr: -17", "cz: Zenek otworzył"], INKD, 56, 54),
    lambda: banner([(190, "PISTACJA", 100, "hud", None), (300, "z pistacją! (jedną)", 46, "handwriting", None)], (92, 140, 62, 255)),
    lambda: banner([(190, "LODY", 150, "hud", None), (320, "nie dla magazynierów", 44, "handwriting", None)], (206, 92, 130, 255)),
    lambda: plate("DYSPOZYTOR", "ma kaloryfer. Nie da", (74, 80, 92, 255)),
    lambda: notice("CZAPKI", ["obowiązkowe.", "Uszy zbieramy", "w piątki."], (40, 84, 60, 255), 60),
    lambda: banner([(190, "ŚWIEŻE", 120, "hud", None), (310, "w zeszłym roku", 52, "handwriting", None)], (40, 100, 156, 255)),
    lambda: notice("RAZEM ZIMNIEJ", ["Trzymaj mrożone", "obok siebie.", "Wolniej", "się topi!"], (40, 84, 150, 255), 56, 52),
    lambda: plate("RAMPA", "cofać na słuch", (74, 80, 92, 255)),
    lambda: notice("GRAFIK", ["Roman: pn-nd", "Roman: noc", "Roman: święta", ("(pingwin)", 50)], INKD, 58),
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
    im = banner([(136, "DIETA CUD", 62, "hud", INKD)], (246, 220, 120, 255)); d = ImageDraw.Draw(im)
    for x, t, b in ((146, "PRZED", 62), (366, "PO", 54)):
        E(d, x, 326, b, 58, (238, 178, 140, 255)); R(d, x - 34, 262, x + 34, 300, (238, 178, 140, 255), 14); E(d, x, 226, 36, 40, (238, 178, 140, 255)); E(d, x, 196, 36, 16, (84, 54, 40, 255))
        R(d, x - b + 8, 352, x + b - 8, 388, RED, 14); E(d, x, 334, 5, 6, (150, 90, 70, 255))
        for q in (-1, 1):
            E(d, x + q * 13, 226, 5, 6, INKD); d.line([((x + q * (b - 6)) * K, 292 * K), ((x + q * (b + 16)) * K, 330 * K), ((x + q * (b - 4)) * K, 362 * K)], fill=(238, 178, 140, 255), width=17 * K)
        d.arc([(x - 13) * K, (232 if b > 60 else 226) * K, (x + 13) * K, 250 * K], 200 if b > 60 else 20, 340 if b > 60 else 160, fill=INKD, width=4 * K)
        text(d, (x, 406), t, font("hud", 32), RED)
    return im


def paw_sign():
    im = banner([(300, "ŁAPA W ŁAPĘ", 66, "hud", None), (372, "sklep zoologiczny", 44, "handwriting", YEL)], (34, 104, 112, 255)); d = ImageDraw.Draw(im)
    E(d, 256, 222, 50, 40, CREAM)
    for x, y in ((184, 180), (228, 142), (284, 142), (328, 180)):
        E(d, x, y, 21, 27, CREAM)
    return im


def wanted():
    """List gończy za chomikiem."""
    im = banner([(128, "POSZUKIWANY", 60, "hud", INKD), (372, "CHOMIK MIETEK", 44, "hud", RED), (416, "uzbrojony w zęby", 36, "handwriting", INKD)], (240, 220, 170, 255)); d = ImageDraw.Draw(im); F_ = (206, 132, 62, 255)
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
    lambda: banner([(150, "NA SPRZEDAŻ", 68, "hud", None), (250, "OKAZJA!", 104, "hud", YEL), (330, "cisza, spokój,", 48, "handwriting", None), (386, "sąsiedzi nie żyją", 48, "handwriting", None)], (110, 40, 44, 255)),
    lambda: ancestor(0), lambda: ancestor(1), lambda: ancestor(2),
    lambda: banner([(176, "DUCH", 118, "hud", None), (290, "wliczony w cenę", 58, "hud", YEL), (366, "(nie do zwrotu)", 50, "handwriting", None)], (60, 44, 84, 255)),
    lambda: notice("REGULAMIN", ["Po północy", "nie wyć.", "To dotyczy", "też gości."], INKD, 62),
    lambda: notice("PRZECIĄGI", ["Drzwi zamykają", "się same.", "To nie wiatr.", "To Hieronim."], (60, 44, 84, 255), 58),
    lambda: notice("MEBLE", ["wracają same", "na miejsce.", "Nie pilnować.", "Wstydzą się."], (40, 84, 60, 255), 56),
    lambda: notice("ZAKLĘCIA", ["1. Abrakadabra", "2. Hokus pokus", "3. Kanapo, idź!", "(nie działa)"], RED, 56),
    lambda: banner([(200, "NIE KARMIĆ", 82, "hud", None), (302, "kufra", 96, "hud", YEL), (376, "już jadł", 50, "handwriting", None)], RED),
    lambda: notice("DYPLOM", ["Najlepszy Duch", "roku 1887.", "Drugi nie", "przyszedł."], (150, 110, 30, 255), 58),
    lambda: notice("WI-FI", ["sieć: ZAŚWIATY", "hasło: buuuuu", "(pięć u)", "zasięg: słaby"], (30, 100, 150, 255), 58),
    lambda: banner([(208, "OCZY", 128, "hud", INKD), (320, "(oliwki)", 78, "handwriting", RED)], CREAM),
    lambda: banner([(178, "ELIKSIR", 100, "hud", None), (286, "ogórkowa", 82, "hud", YEL), (362, "zostało od wtorku", 48, "handwriting", None)], (40, 84, 60, 255)),
    lambda: plate("BIBLIOTEKA", "cisza, bo budzi się", (60, 44, 84, 255)),
    lambda: plate("GABINET", "hrabia nie żyje, pukać", (60, 44, 84, 255)),
]
ZOO = [
    paw_sign,
    wanted,
    lambda: notice("RYBKI", ["Nie pukać.", "One też", "nie pukają", "do was."], (30, 100, 150, 255), 64),
    lambda: banner([(200, "NIE PRZECHYLAĆ", 56, "hud", None), (290, "TU SIĘ PŁYWA", 62, "hud", YEL), (366, "~ ~ ~ ~", 60, "handwriting", None)], (30, 100, 150, 255)),
    lambda: notice("PAPUGA HENRYK", ["Mówi. Za dużo.", "Zna wasze", "hasło do banku."], (40, 120, 60, 255), 52),
    lambda: notice("WĄŻ ZYGMUNT", ["Łagodny.", "Tylko się", "przytula.", "Długo."], RED, 58),
    lambda: banner([(178, "CHRUPEK", 98, "hud", None), (276, "karma 15 kg", 62, "hud", YEL), (356, "smak: listonosz", 54, "handwriting", None)], (190, 84, 30, 255)),
    lambda: notice("CENNIK", ["rybka: 5 zł", "druga: urodzi się", "żółw: w ratach", "(ma czas)"], (34, 104, 112, 255), 54),
    lambda: plate("ZAPLECZE", "wchodzić cicho, śpią", (34, 104, 112, 255)),
    lambda: banner([(206, "REKS", 128, "hud", INKD), (320, "właściciel", 64, "handwriting", RED)], CREAM),
    lambda: notice("ZASADY", ["Klatki zamykamy.", "Zygmunta liczymy", "dwa razy", "dziennie."], INKD, 54),
    lambda: notice("PROMOCJA", ["Kup dwa chomiki,", "za miesiąc", "masz czternaście."], (196, 130, 20, 255), 54),
    lambda: banner([(188, "ŚWIEŻE", 92, "hud", None), (288, "ROBAKI", 104, "hud", YEL), (368, "same przyszły", 52, "handwriting", None)], (74, 104, 40, 255)),
    lambda: notice("ODDAM", ["kota w dobre ręce.", "Kot się nie zgadza.", "Pomocy."], (140, 60, 110, 255), 52),
    lambda: notice("ŻÓŁW", ["uciekł w marcu.", "Jest już", "przy kasie."], (74, 104, 40, 255), 60),
    lambda: banner([(200, "FRYZJER", 96, "hud", None), (296, "dla psów", 66, "hud", YEL), (366, "pan też siada", 50, "handwriting", None)], (150, 60, 110, 255)),
]
GYM = [
    lambda: banner([(180, "ŻELAZNY KEFIR", 72, "hud", YEL), (264, "siłownia", 62, "hud", None), (346, "masa albo kasa", 54, "handwriting", None)], (42, 40, 44, 255)),
    before_after,
    lambda: notice("CENNIK", ["karnet: drogo", "rezygnacja: ha ha", "prysznic: zimny", "lustro: gratis"], (40, 84, 60, 255), 56),
    lambda: banner([(230, "60 KG", 150, "hud", YEL), (352, "na oko", 60, "handwriting", None)], (42, 40, 44, 255)),
    lambda: banner([(180, "BÓL MIJA", 88, "hud", None), (296, "kanapka zostaje", 56, "hud", YEL), (366, "(w brzuchu)", 46, "handwriting", None)], RED),
    lambda: notice("DIETA CUD", ["pn: sałata", "wt: zdjęcie sałaty", "śr: woda", "czw: pizza"], RED, 58),
    lambda: banner([(200, "WAGA", 120, "hud", INKD), (318, "KŁAMIE", 104, "hud", (150, 38, 34, 255))], CREAM),
    lambda: banner([(170, "BIAŁKO", 112, "hud", None), (280, "10 kg", 74, "hud", YEL), (360, "smak: beton", 52, "handwriting", None)], (40, 100, 156, 255)),
    lambda: plate("SZATNIA", "skarpety osobno", (42, 40, 44, 255)),
    lambda: notice("CIĘŻARY", ["Odkładamy", "na miejsce.", "Nie na podłogę.", "Nie na Zenka."], INKD, 58),
    lambda: notice("NIE JĘCZEĆ", ["po 22:00.", "Sąsiadka", "źle to odbiera."], (196, 130, 20, 255), 62),
    lambda: banner([(200, "JESZCZE", 96, "hud", None), (306, "JEDNO!", 118, "hud", YEL), (384, "powtórzenie", 40, "handwriting", None)], (40, 84, 60, 255)),
    lambda: notice("REKORD", ["Zenek: 120 kg", "(razem z ławką", "i ratownikiem)"], (40, 84, 150, 255), 58),
    lambda: notice("KARATE", ["odwołane.", "Mistrz oddał pas", "do pralni", "i się skurczył."], RED, 56, 58),
    lambda: banner([(190, "PIŁKA", 110, "hud", None), (300, "nie siadać", 58, "hud", None), (368, "w szpilkach", 54, "handwriting", None)], (150, 60, 110, 255)),
    lambda: notice("BIEŻNIA", ["Od 2019 roku", "nikt nie dobiegł.", "Ale próbujcie."], INKD, 58),
]
PLUM = (74, 44, 66, 255)
FUNERAL = [
    lambda: banner([(168, "OSTATNI PRZYSTANEK", 47, "hud", (236, 190, 60, 255)), (256, "zakład pogrzebowy", 48, "hud", None), (346, "nikt jeszcze nie narzekał", 46, "handwriting", None)], PLUM),
    lambda: witraz(3, True),
    lambda: witraz(8, False),
    lambda: notice("CENNIK", ["dąb: drogo", "sosna: taniej", "karton: bywało", "raty: do końca"], PLUM, 60),
    lambda: banner([(170, "PROMOCJA", 92, "hud", YEL), (268, "druga urna gratis", 50, "hud", None), (352, "weź na zapas!", 54, "handwriting", None)], RED),
    lambda: notice("NIE PRZECHYLAĆ", ["Wieko samo", "się otwiera.", "Potem nie chce", "się zamknąć."], RED, 60, 58),
    lambda: plate("SALON", "można przymierzyć", PLUM),
    lambda: plate("BIURO", "cicho, kierownik leży", PLUM),
    lambda: notice("REGULAMIN", ["Nie biegać.", "Nie klaskać.", "O bis", "nie prosić."], INKD, 62),
    lambda: banner([(180, "OD KOLEGÓW", 72, "hud", INKD), (262, "z pracy", 60, "hud", INKD), (348, "kto teraz zrobi raport?", 46, "handwriting", (150, 38, 34, 255))], CREAM),
    lambda: banner([(190, "DĄB 3000", 88, "hud", INKD), (280, "testowany na kierowniku", 36, "hud", INKD), (352, "wyspał się", 52, "handwriting", INKD)], (222, 178, 92, 255)),
    lambda: banner([(210, "TO NIE", 110, "hud", INKD), (330, "KAWA", 130, "hud", (150, 38, 34, 255))], CREAM),
    lambda: banner([(160, "TU JEST MIEJSCE", 56, "hud", YEL), (240, "na twoją", 52, "hud", YEL), (330, "REKLAMĘ", 92, "hud", YEL)], (62, 60, 66, 255)),
    lambda: banner([(200, "OSTATNIA", 84, "hud", None), (296, "JAZDA", 110, "hud", YEL), (372, "0-100 w dół", 44, "handwriting", None)], RED),
    lambda: notice("KSIĘGA ŻYCZEŃ", ["Cisza i spokój.", "Polecam. 5/5", "Wrócę na pewno.", "(Zenek)"], (40, 84, 60, 255), 56),
    lambda: notice("ZNALEZIONO", ["sztuczną szczękę", "(uśmiechnięta).", "Odbiór w biurze,", "ale szybko."], (196, 130, 20, 255), 54),
]
SCRAP = [
    lambda: banner([(172, "ZŁOMPOL", 104, "hud", YEL), (268, "skup, sprzedaż, zgniatanie", 36, "hud", None), (350, "żalu nie skupujemy", 46, "handwriting", None)], (92, 58, 36, 255)),
    lambda: notice("CENNIK", ["kanapa: zł", "kanapa z myszą:", "zł i mysz", "teściowa: nie"], (40, 84, 60, 255), 56),
    lambda: notice("ZGNIATARKA", ["Nie wchodzić.", "Nie zaglądać.", "Nie sprawdzać", "ręką."], RED, 62, 60),
    lambda: banner([(176, "WRZUCAJ", 100, "hud", INKD), (280, "szkody się nie liczą", 44, "hud", INKD), (360, "nareszcie!", 56, "handwriting", (150, 38, 34, 255))], YEL),
    lambda: plate("BIURO", "gotówka i herbata", (74, 80, 92, 255)),
    lambda: notice("ZŁY PIES", ["Bardzo zły.", "Czasem wstaje.", "Raz szczeknął", "(2019)."], INKD, 60),
    lambda: banner([(190, "MAGNES", 116, "hud", None), (300, "zdjąć okulary i zegarki", 42, "handwriting", None)], RED),
    lambda: notice("NIE KUPUJEMY", ["- pociągów", "- cudzych bram", "- torów", "(znowu)"], RED, 60, 58),
    lambda: banner([(190, "SPRZEDAM", 96, "hud", None), (290, "auto, stan: płaski", 46, "hud", YEL), (360, "Niemiec płakał", 44, "handwriting", None)], (40, 100, 156, 255)),
    lambda: notice("WAGA", ["Waży dobrze.", "Oszukuje", "tylko trochę.", "Na korzyść."], (40, 84, 150, 255), 60),
    lambda: plate("WJAZD", "wyjazd w kostce", (40, 84, 60, 255)),
    lambda: banner([(200, "CZĘŚCI", 116, "hud", None), (310, "do wszystkiego. Prawie", 44, "handwriting", None)], (74, 80, 92, 255)),
    lambda: notice("DZIŚ ZGNIECIONO", ["pralka", "druga pralka", "marzenia Zenka", "(ciasne były)"], INKD, 54, 50),
    lambda: notice("DO ODBIORU", ["zegarek z kanapy", "zęby z fotela", "mysz (żywa)"], (196, 130, 20, 255), 54),
    lambda: plate("OPONY", "letnie. Już wszystkie", (92, 58, 36, 255)),
    lambda: banner([(230, "10 zł", 170, "hud", INKD), (350, "za dwa", 56, "handwriting", (150, 38, 34, 255))], CREAM),
]
def crane_can():
    """Napój "Dźwig": hak dźwigu niosący kanapę."""
    im, d = sheet((28, 30, 38, 255), (0, 60, 512, 452)); Y_ = (246, 196, 52, 255)
    for i in range(-1, 9):                                              # taśma ostrzegawcza
        for y in (60, 428):
            PG(d, [(i * 64, y + 24), (i * 64 + 32, y + 24), (i * 64 + 56, y), (i * 64 + 24, y)], Y_)
    text(d, (256, 148), "DŹWIG", font("hud", 122), Y_)
    LN(d, [(256, 214), (256, 262)], CREAM, 9); d.arc([232 * K, 252 * K, 280 * K, 300 * K], -60, 200, fill=CREAM, width=10 * K)
    LN(d, [(256, 300), (176, 334)], CREAM, 5); LN(d, [(256, 300), (336, 334)], CREAM, 5)
    R(d, 168, 326, 344, 372, (214, 70, 52, 255), 14); R(d, 150, 344, 188, 392, (184, 52, 40, 255), 12); R(d, 324, 344, 362, 392, (184, 52, 40, 255), 12); R(d, 184, 362, 328, 392, (232, 96, 72, 255), 8)
    text(d, (256, 413), "wypij i nie pytaj", font("handwriting", 29), CREAM)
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
    text(d, (84, 316), "kanap", font("handwriting", 44), G); text(d, (430, 316), "chyba", font("handwriting", 44), G)
    return im


def cassette():
    im, d = sheet((244, 236, 214, 255), (10, 90, 502, 422))
    R(d, 10, 90, 502, 160, (214, 70, 52, 255)); R(d, 10, 160, 502, 184, (246, 196, 52, 255)); R(d, 10, 184, 502, 208, (48, 140, 140, 255))
    text(d, (256, 262), "HITY", font("hud", 88), INKD); text(d, (256, 330), "do noszenia szaf", font("handwriting", 58), INKD); text(d, (256, 388), "strona B: jęki", font("handwriting", 38), RED)
    return im


def bullseye():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for r, c in ((246, (206, 52, 44, 255)), (198, CREAM), (150, (206, 52, 44, 255)), (102, CREAM), (54, (246, 196, 52, 255))):
        E(d, 256, 256, r, r, c)
    return im


GEAR = [
    lambda: banner([(188, "FOLIA", 124, "hud", None), (296, "bąbelkowa", 72, "hud", YEL), (372, "pęka ze śmiechu", 46, "handwriting", None)], (38, 96, 150, 255)),
    crane_can,
    lambda: banner([(190, "SMAR", 136, "hud", INKD), (300, "silikonowy", 66, "hud", RED), (374, "suń się, kanapo", 50, "handwriting", INKD)], (246, 200, 66, 255)),
    lambda: banner([(178, "PĄCZKI", 104, "hud", (190, 50, 92, 255)), (282, "dla klienta", 62, "hud", INKD), (360, "(i dla władzy)", 54, "handwriting", INKD)], (252, 240, 222, 255)),
    lambda: banner([(178, "SUCHY LÓD", 84, "hud", None), (284, "-78°C", 104, "hud", (170, 226, 244, 255)), (372, "nie lizać", 56, "handwriting", None)], (30, 78, 130, 255)),
    lambda: banner([(180, "KROPELKA", 88, "hud", RED), (280, "XXL", 110, "hud", INKD), (370, "klei wszystko, palce też", 40, "handwriting", INKD)], (246, 200, 66, 255)),
    fake_note,
    lambda: banner([(168, "TĄ STRONĄ", 74, "hud", INKD), (256, "W TYŁ!", 104, "hud", RED), (358, "(sprawdzone raz)", 50, "handwriting", INKD)], CREAM),
    lambda: banner([(190, "MAX 60 KG", 86, "hud", None), (290, "celować", 84, "hud", YEL), (370, "nie w brzeg", 52, "handwriting", None)], (190, 44, 40, 255)),
    lambda: banner([(190, "MAX 200 KG", 78, "hud", INKD), (290, "szwagra też ważymy", 46, "hud", RED), (366, "~ kierownictwo", 48, "handwriting", INKD)], (246, 200, 66, 255)),
    lambda: banner([(210, "PRRRT!", 128, "hud", (150, 30, 70, 255)), (330, "to krzesło, serio", 56, "handwriting", (150, 30, 70, 255))], (0, 0, 0, 0)),
    lambda: banner([(184, "KONFETTI", 88, "hud", None), (288, "HUK! 120 dB", 66, "hud", YEL), (368, "nie w sufit klienta", 46, "handwriting", None)], (110, 50, 130, 255)),
    cassette, bullseye,
    lambda: banner([(200, "PRZED", 118, "hud", INKD), (318, "i PO", 100, "hud", RED), (388, "rysa już była!", 40, "handwriting", INKD)], CREAM),
    lambda: banner([(174, "1 OSOBA", 88, "hud", None), (268, "albo", 54, "handwriting", None), (350, "1 KANAPA", 88, "hud", YEL)], (38, 96, 150, 255)),
]
def poster(bg, lines, draw=None, ink=INKD, frame=None):
    """Plakat na całe pole: tło, rysunek, napisy (y, tekst, rozmiar, krój, kolor)."""
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    R(d, 40, 8, 472, 504, bg, 10)
    if frame:
        R(d, 54, 22, 458, 490, None, 8, outline=frame, width=7 * K)
    if draw:
        draw(d)
    for y, t, s, f, c in lines:
        text(d, (256, y), t, fit(d, f, s, t, 384), c or ink)
    return im


def man(d, x, y, k, c, bend=False):
    """Ludzik z piktogramu; bend = schyla się z prostymi nogami."""
    E(d, x + (74 * k if bend else 0), y - (86 if bend else 150) * k, 22 * k, 22 * k, c)
    if bend:
        LN(d, [(x, y + 40 * k), (x, y - 50 * k), (x + 62 * k, y - 66 * k), (x + 66 * k, y - 6 * k)], c, 26 * k)
    else:
        LN(d, [(x - 26 * k, y + 40 * k), (x + 16 * k, y - 10 * k), (x - 14 * k, y - 44 * k), (x, y - 116 * k)], c, 28 * k); LN(d, [(x, y - 104 * k), (x + 58 * k, y - 62 * k)], c, 20 * k)


def lift_poster():
    def draw(d):
        for x, col, bend in ((150, (54, 140, 74, 255), False), (320, RED, True)):
            man(d, x, 300, 1.0, INKD, bend); R(d, x + 42, 292 if bend else 236, x + 104, 340 if bend else 292, (206, 142, 78, 255), 5); LN(d, [(x + 73, 292 if bend else 236), (x + 73, 340 if bend else 292)], CREAM, 9)
            E(d, x + 10, 372, 22, 22, col)
        LN(d, [(150, 372), (158, 381), (172, 362)], CREAM, 7); LN(d, [(321, 363), (339, 381)], CREAM, 7); LN(d, [(339, 363), (321, 381)], CREAM, 7)
    return poster((246, 200, 66, 255), [(64, "PODNOŚ Z NÓG", 58, "hud", None), (440, "plecy masz jedne,", 42, "handwriting", None), (474, "kanap będzie wiele", 38, "handwriting", None)], draw)


def helmet_poster():
    def draw(d):
        E(d, 256, 262, 116, 104, (246, 200, 66, 255)); R(d, 120, 262, 392, 296, (246, 200, 66, 255), 16); d.rectangle([110 * K, 297 * K, 402 * K, 372 * K], fill=(38, 96, 150, 255)); R(d, 236, 150, 276, 262, (226, 172, 44, 255), 12)
        R(d, 176, 296, 336, 372, (240, 190, 150, 255), 14); E(d, 224, 322, 13, 16, INKD); E(d, 288, 322, 13, 16, INKD); LN(d, [(228, 352), (256, 360), (286, 350)], INKD, 7)
    return poster((38, 96, 150, 255), [(72, "KASK NOSIMY", 60, "hud", None), (118, "na głowie", 46, "handwriting", YEL), (418, "nie na kolanie", 46, "handwriting", None), (464, "Dział BHP (Zenek)", 30, "hud", YEL)], draw, CREAM)


def boss_eyes():
    def draw(d):
        for x in (176, 336):
            E(d, x, 244, 66, 50, CREAM); E(d, x + 12, 252, 27, 27, INKD); E(d, x + 20, 242, 8, 8, CREAM)
            s = 1 if x < 256 else -1; LN(d, [(x - 66 * s, 160), (x + 56 * s, 192)], INKD, 24)
        LN(d, [(170, 344), (220, 326), (256, 338), (292, 326), (342, 344)], INKD, 24)
    return poster((196, 54, 44, 255), [(72, "SZEF PATRZY", 62, "hud", None), (414, "nawet jak go nie ma", 44, "handwriting", None), (462, "zwłaszcza na kasę", 38, "handwriting", YEL)], draw, CREAM)


def truck_poster():
    def draw(d):
        R(d, 104, 190, 296, 316, CREAM, 10); R(d, 300, 226, 398, 316, (214, 62, 46, 255), 14); PG(d, [(336, 238), (376, 238), (390, 272), (336, 272)], (170, 214, 230, 255))
        for x in (156, 346):
            E(d, x, 320, 30, 30, INKD); E(d, x, 320, 13, 13, (190, 190, 186, 255))
        text(d, (200, 250), "?", font("hud", 100), RED)
        for y in (214, 252, 290):
            LN(d, [(58, y), (92, y)], CREAM, 7)
    return poster((52, 128, 112, 255), [(70, "NOWA DOSTAWA", 56, "hud", None), (124, "po każdym zleceniu", 44, "handwriting", YEL), (398, "co przyjedzie?", 48, "handwriting", None), (452, "kierowca też nie wie", 38, "handwriting", YEL)], draw, CREAM)


def days_board():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    R(d, 10, 90, 502, 422, (54, 120, 74, 255), 18); R(d, 24, 104, 488, 408, None, 12, outline=CREAM, width=6 * K)
    text(d, (256, 148), "DNI BEZ WYPADKU", fit(d, "hud", 56, "DNI BEZ WYPADKU", 430), CREAM)
    R(d, 186, 186, 326, 336, CREAM, 10); text(d, (256, 262), "0", font("hud", 150), RED)
    text(d, (256, 374), "rekord: do obiadu", font("handwriting", 46), YEL)
    return im


def neon_sign():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    R(d, 10, 90, 502, 422, (34, 52, 70, 255), 18)
    text(d, (256, 208), "SKLEP", font("hud", 150), YEL); text(d, (256, 316), "BHP", font("hud", 92), CREAM)
    text(d, (256, 384), "Bierzesz, Hajs Płacisz", font("handwriting", 40), CREAM)
    for x in (60, 100, 412, 452):
        PG(d, [(x - 18, 350), (x + 4, 286), (x + 22, 286), (x, 350)], YEL)
    return im


def calendar():
    def draw(d):
        R(d, 80, 60, 432, 236, (150, 196, 214, 255), 6); PG(d, [(80, 236), (190, 120), (270, 200), (340, 140), (432, 236)], (92, 140, 96, 255)); E(d, 380, 100, 24, 24, YEL)
        R(d, 150, 172, 296, 214, (190, 70, 60, 255), 14); R(d, 150, 146, 296, 186, (206, 84, 72, 255), 12); R(d, 134, 166, 164, 220, (206, 84, 72, 255), 9); R(d, 282, 166, 312, 220, (206, 84, 72, 255), 9)
        for i in range(35):
            x, y = 104 + i % 7 * 50, 316 + i // 7 * 34
            text(d, (x, y), str(i + 1) if i < 31 else "", font("hud", 24), RED if i % 7 == 6 else INKD)
        E(d, 254, 384, 21, 17, None, outline=RED, width=5 * K); LN(d, [(94, 340), (114, 358)], RED, 5)
    return poster(CREAM, [(268, "KANAPA MIESIĄCA", 40, "hud", None), (52, "", 10, "hud", None)], draw)


NAVY, GREEN = (38, 96, 150, 255), (52, 128, 112, 255)
SHOP = [
    neon_sign,
    lambda: banner([(212, "KASA", 168, "hud", INKD), (330, "samoobsługa z zaufaniem", 40, "hud", RED), (384, "(i kamerą)", 46, "handwriting", INKD)], YEL),
    lambda: banner([(178, "PROMOCJA", 92, "hud", None), (284, "-0%", 116, "hud", YEL), (376, "taniej już było", 52, "handwriting", None)], (196, 54, 44, 255)),
    lambda: banner([(180, "BOJLER", 112, "hud", RED), (280, "NIE NA SPRZEDAŻ", 52, "hud", INKD), (360, "naprawdę, przestańcie pytać", 42, "handwriting", INKD)], CREAM),
    helmet_poster, lift_poster, truck_poster,
    lambda: banner([(184, "MONITORING", 78, "hud", None), (282, "24 h", 104, "hud", YEL), (374, "(jak Zenek podłączy)", 46, "handwriting", None)], NAVY),
    lambda: banner([(206, "WYTRZYJ", 108, "hud", (222, 196, 150, 255)), (318, "BUTY", 108, "hud", (222, 196, 150, 255)), (392, "psu też", 44, "handwriting", (222, 196, 150, 255))], (88, 66, 52, 255)),
    lambda: banner([(176, "ZWROTY", 92, "hud", RED), (262, "tylko z uczuciem", 52, "hud", INKD), (356, "pieniędzy nie oddajemy", 48, "handwriting", INKD)], CREAM),
    days_board, boss_eyes,
    lambda: banner([(186, "DUŻE RZECZY", 72, "hud", None), (282, "BIERZ WE DWÓCH", 58, "hud", YEL), (368, "trzeci niech filmuje", 48, "handwriting", None)], GREEN),
    lambda: banner([(192, "SPRZĘT EKIPY", 72, "hud", INKD), (286, "JUŻ ZAPŁACONE", 60, "hud", RED), (370, "nie kupuj drugi raz", 50, "handwriting", INKD)], YEL),
    lambda: banner([(206, "OKAZJE", 128, "hud", INKD), (326, "grzeb śmiało", 66, "handwriting", RED)], YEL),
    calendar,
]
def month_worker():
    def draw(d):
        R(d, 136, 128, 376, 372, (206, 168, 84, 255), 8); R(d, 152, 144, 360, 356, (238, 226, 200, 255), 4)
        E(d, 256, 222, 44, 48, (120, 112, 104, 255)); PG(d, [(180, 356), (196, 296), (232, 274), (280, 274), (316, 296), (332, 356)], (120, 112, 104, 255)); text(d, (256, 226), "?", font("hud", 70), CREAM)
    return poster((52, 92, 130, 255), [(56, "PRACOWNIK", 52, "hud", None), (100, "MIESIĄCA", 44, "hud", YEL), (414, "konkurs unieważniony", 44, "handwriting", None), (458, "(brak pracy)", 40, "handwriting", YEL)], draw, CREAM)


def dishes_rota():
    def draw(d):
        for j in range(6):
            LN(d, [(70, 134 + j * 52), (442, 134 + j * 52)], INKD, 4)
        for x in (70, 208, 266, 324, 382, 442):
            LN(d, [(x, 134), (x, 394)], INKD, 4)
        for i, t in enumerate(("pn", "wt", "śr", "czw")):
            text(d, (237 + i * 58, 160), t, font("hud", 28), INKD)
        for j, t in enumerate(("Zenek", "Kazik", "Młody", "Szef")):
            text(d, (139, 212 + j * 52), t, font("handwriting", 40), INKD)
            for i in range(4):
                x, y = 237 + i * 58, 212 + j * 52
                if j == 2:
                    LN(d, [(x - 13, y), (x - 3, y + 11), (x + 14, y - 13)], (54, 140, 74, 255), 7)
                elif (i + j) % 3 and j < 3:
                    LN(d, [(x - 11, y - 11), (x + 11, y + 11)], RED, 7); LN(d, [(x + 11, y - 11), (x - 11, y + 11)], RED, 7)
        text(d, (324, 368), "zwolniony", font("handwriting", 38), RED)
    return poster(CREAM, [(60, "GRAFIK ZMYWANIA", 50, "hud", None), (104, "tak, dotyczy też kubków", 36, "handwriting", RED), (440, "Młody, jesteś wielki", 42, "handwriting", (54, 140, 74, 255))], draw)


def sofa_ic(d, x, y, k, c, c2):
    R(d, x - 120 * k, y - 78 * k, x + 120 * k, y + 20 * k, c2, 22 * k); R(d, x - 130 * k, y - 14 * k, x + 130 * k, y + 52 * k, c, 16 * k)
    for s in (-1, 1):
        R(d, x + s * 128 * k - 26 * k, y - 44 * k, x + s * 128 * k + 26 * k, y + 56 * k, c, 18 * k); R(d, x + s * 100 * k - 9 * k, y + 54 * k, x + s * 100 * k + 9 * k, y + 76 * k, INKD, 3)


def sofa_movie():
    def draw(d):
        E(d, 256, 232, 128, 128, (246, 196, 52, 255)); PG(d, [(54, 372), (190, 268), (320, 268), (458, 372)], (70, 44, 70, 255)); sofa_ic(d, 256, 276, .92, RED, (150, 40, 34, 255))
        for x in (218, 294):
            E(d, x, 234, 15, 19, CREAM); E(d, x, 238, 7, 9, INKD)
    return poster((50, 30, 56, 255), [(64, "KANAPA 2", 74, "hud", YEL), (412, "TYM RAZEM WNOSIMY", 38, "hud", None), (456, "w kinach obok klatki schodowej", 32, "handwriting", YEL)], draw, CREAM, (246, 196, 52, 255))


def beach():
    def draw(d):
        R(d, 40, 8, 472, 260, (150, 212, 226, 255), 10); d.rectangle([40 * K, 220 * K, 472 * K, 330 * K], fill=(56, 146, 170, 255)); PG(d, [(40, 330), (472, 296), (472, 494), (40, 494)], (240, 208, 140, 255)); E(d, 392, 84, 40, 40, (250, 208, 90, 255))
        LN(d, [(150, 392), (166, 300), (204, 214)], (130, 86, 54, 255), 18)
        for a in (-2.7, -2.1, -1.2, -.5, .15, 3.0):
            x, y = 204 + 100 * math.cos(a), 208 + 62 * math.sin(a); PG(d, [(204, 208), ((204 + x) / 2 - 12 * math.sin(a), (208 + y) / 2 - 22), (x, y + 18), ((204 + x) / 2, (208 + y) / 2 + 8)], (66, 138, 78, 255))
        sofa_ic(d, 330, 372, .52, RED, (160, 44, 36, 255))
    return poster((240, 208, 140, 255), [(56, "URLOP!", 78, "hud", CREAM), (440, "wniosek rozpatrzymy", 42, "handwriting", None), (476, "w 2031", 40, "hud", RED)], draw)


def disco_crane():
    def draw(d):
        for i in range(10):
            a = math.pi * (1 + i / 9); PG(d, [(256, 330), (256 + 330 * math.cos(a - .06), 330 + 330 * math.sin(a - .06)), (256 + 330 * math.cos(a + .06), 330 + 330 * math.sin(a + .06))], (150, 60, 140, 255))
        LN(d, [(148, 400), (148, 176), (388, 176)], YEL, 16); LN(d, [(148, 226), (204, 176)], YEL, 9); LN(d, [(330, 176), (330, 226)], CREAM, 5); E(d, 330, 268, 44, 44, (206, 216, 226, 255))
        for i in range(-2, 3):
            LN(d, [(290 + abs(i) * 5, 268 + i * 16), (370 - abs(i) * 5, 268 + i * 16)], (120, 136, 156, 255), 3); LN(d, [(330 + i * 16, 228 + abs(i) * 5), (330 + i * 16, 308 - abs(i) * 5)], (120, 136, 156, 255), 3)
        R(d, 40, 384, 472, 504, (90, 34, 96, 255), 10); R(d, 40, 384, 472, 420, (90, 34, 96, 255))
    im = poster((90, 34, 96, 255), [(74, "DISCO DŹWIG", 66, "hud", YEL), (420, "„Podnieś mnie”", 52, "handwriting", None), (468, "TRASA: PARTER I PIĘTRO", 30, "hud", YEL)], draw, CREAM)
    m = Image.new("L", im.size, 0); ImageDraw.Draw(m).rounded_rectangle([40 * K, 8 * K, 472 * K, 504 * K], 10 * K, fill=255)
    im.putalpha(m)
    return im


def snore_rank():
    def draw(d):
        for i, (n, h, c) in enumerate((("Kazik", 88, (246, 196, 52, 255)), ("Zenek", 220, RED), ("Młody", 40, (92, 150, 200, 255)))):
            x = 138 + i * 118
            R(d, x - 42, 388 - h, x + 42, 388, c, 6); text(d, (x, 412), n, font("handwriting", 38), INKD); text(d, (x, 370), ("71 dB", "104 dB", "12 dB")[i], font("hud", 22), INKD if i != 1 else CREAM)
        LN(d, [(80, 390), (432, 390)], INKD, 5)
        for x, y, z in ((318, 176, 40), (350, 142, 54), (392, 108 + 6, 30)):
            text(d, (x, y), "Z", font("hud", z), (92, 110, 130, 255))
    return poster((226, 236, 224, 255), [(58, "RANKING CHRAPANIA", 46, "hud", None), (464, "Zenek liczony jak młot udarowy", 36, "handwriting", RED)], draw)


def pierogi():
    return poster((250, 226, 120, 255), [(100, "KTO ZJADŁ", 62, "hud", None), (176, "MOJE PIEROGI?!", 58, "hud", RED), (262, "Ja. Dobre były.", 54, "handwriting", (38, 96, 150, 255)), (330, "A PODPIS?", 46, "hud", RED), (396, "nie.", 58, "handwriting", (38, 96, 150, 255)), (460, "+1", 48, "handwriting", (54, 140, 74, 255))])


def team_photo():
    def draw(d):
        R(d, 66, 34, 446, 392, (158, 206, 220, 255), 4); d.rectangle([66 * K, 306 * K, 446 * K, 392 * K], fill=(150, 142, 134, 255))
        R(d, 92, 150, 330, 326, (246, 240, 226, 255), 10); R(d, 326, 206, 420, 326, (246, 240, 226, 255), 16); R(d, 350, 220, 408, 262, (90, 120, 140, 255), 6); sofa_ic(d, 206, 236, .5, RED, (150, 40, 34, 255))
        for x in (150, 372):
            E(d, x, 330, 30, 30, INKD); E(d, x, 330, 13, 13, (190, 190, 186, 255))
        for x, c, h in ((228, (196, 54, 44, 255), 0), (306, (54, 120, 90, 255), 14)):
            R(d, x - 26, 282 - h, x + 26, 372, c, 12); R(d, x - 22, 326 - h, x + 22, 384, (44, 70, 110, 255), 8); E(d, x, 256 - h, 23, 25, (240, 190, 150, 255)); d.pieslice([(x - 28) * K, (222 - h) * K, (x + 28) * K, (278 - h) * K], 180, 360, fill=YEL)
            E(d, x - 8, 257 - h, 3, 4, INKD); E(d, x + 8, 257 - h, 3, 4, INKD)
    return poster((250, 246, 236, 255), [(446, "pierwsza kanapa. doniesiona!", 40, "handwriting", None)], draw)


CREW = [
    lambda: banner([(178, "POKÓJ EKIPY", 82, "hud", INKD), (278, "pukać", 78, "hud", RED), (366, "albo i nie", 56, "handwriting", INKD)], YEL),
    lambda: banner([(212, "GARDEROBA", 82, "hud", YEL), (324, "z roboczego w robocze", 52, "handwriting", None)], (44, 58, 78, 255)),
    month_worker,
    lambda: banner([(172, "LODÓWKA", 88, "hud", RED), (264, "cudzego nie ruszać", 50, "hud", INKD), (358, "Zenek, to o tobie", 54, "handwriting", (38, 96, 150, 255))], CREAM),
    dishes_rota,
    lambda: banner([(174, "CISZA NOCNA", 78, "hud", None), (272, "22:00 - 6:00", 80, "hud", YEL), (368, "nie dotyczy chrapania", 50, "handwriting", None)], NAVY),
    sofa_movie, beach, disco_crane,
    lambda: banner([(170, "Wi-Fi: KANAPA", 68, "hud", INKD), (262, "hasło: kanapa1", 60, "hud", (38, 96, 150, 255)), (358, "(nie zgadniecie)", 54, "handwriting", RED)], CREAM),
    lambda: banner([(176, "KTO NIE ZMYWA", 64, "hud", None), (276, "TEN NOSI PIANINO", 56, "hud", YEL), (368, "na czwarte, bez windy", 50, "handwriting", None)], (196, 54, 44, 255)),
    snore_rank, pierogi, team_photo,
    lambda: banner([(196, "DRZEMKA", 108, "hud", None), (292, "W TOKU", 70, "hud", YEL), (376, "budzić tylko na obiad", 46, "handwriting", None)], GREEN),
    lambda: banner([(180, "GÓRA: MŁODY", 70, "hud", INKD), (270, "DÓŁ: KTO PIERWSZY", 50, "hud", RED), (364, "obok: Zenek (chrapie)", 48, "handwriting", INKD)], CREAM),
]
SHEETS = {"ekipa": (CREW, "ekipa"), "sklep": (SHOP, "sklep"), "sprzet": (GEAR, "sprzet"), "dwor": (HAUNTED, "dwor"), "zoolog": (ZOO, "zoolog"), "silownia": (GYM, "silownia"), "pogrzeb": (FUNERAL, "pogrzeb"), "zlom": (SCRAP, "zlom"), "chlodnia": (FREEZER, "chlodnia"), "fabryka": (FACTORY, "fabryka"), "port": (PORT, "port"), "klub": (CLUB, "klub"), "galeria": (ART, "galeria"), "startup": (START, "startup"), "mikro": (MICRO, "mikro"), "blok": (BLOCK, "blok"), "naklejki": (CELLS, "naklejka"), "klatka": (STAIRS, "klatka")}


def main():
    for name, (cells, src) in SHEETS.items():
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        out = Image.new("RGBA", (4 * C, 4 * C), (0, 0, 0, 0))
        for i, f in enumerate(cells):
            p = SRC / f"{src}_{i}.png"
            if p.exists():
                a = np.asarray(Image.open(p).convert("RGB").resize((C, C), Image.LANCZOS)).astype(int)
                key = (a[..., 0] > 200) & (a[..., 1] < 90) & (a[..., 2] > 200)
                im = Image.fromarray(np.dstack([a, np.where(key, 0, 255)]).astype("u1"))
            else:
                im = f().resize((C, C), Image.LANCZOS)
            out.paste(im, (i % 4 * C, i // 4 * C))
        out.save(ROOT / f"assets/textures/wnetrza/{name}.png", optimize=True)


if __name__ == "__main__":
    main()
