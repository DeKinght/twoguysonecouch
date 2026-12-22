"""Atlas reklam dekoracji (2048 x 2048): 8 billboardów 1024 x 440 (2 kolumny x 4 rzędy) i 8 ikon 256 x 256 na dole."""
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "buildings"))
from signs import art, put  # noqa: E402

ADS = [
    ("TWO GUYS.\nONE COUCH.", "we have seen your basement. we said nothing.", "#e39a2d", "#3a1510", 0),
    ("SOFA KING\nCHEAP", "couches from $9.99  *  stains included", "#7c1f5c", "#ffd84a", 0),
    ("SHE GOT\nTHE HOUSE", "Denial & Sons, divorce lawyers", "#b32626", "#fff0dc", 1),
    ("MOIST", "the energy drink your doctor warned you about", "#1f8f8c", "#e9fff4", 2),
    ("SIN NOW,\nTEXT LATER", "Guilt-Free Guilt  *  4.99 per confession", "#4b2c74", "#ffe37a", 3),
    ("OWN NOTHING.\nBE CHARGED.", "luxury closets from $2,900 / month", "#e9e0c8", "#9c1b1b", 4),
    ("HE'S EMPTY\nINSIDE TOO", "Vote Nobody", "#1d467c", "#ffffff", 5),
    ("YOUR AD HERE", "the last client is in prison", "#f1efe8", "#26282c", -1),
]


def icon(i):
    m = Image.new("RGB", (256, 256), "#f4f3ee")
    d = ImageDraw.Draw(m)
    if i == 0:
        d.ellipse([4, 4, 252, 252], fill="#b51d1d")
        d.ellipse([36, 36, 220, 220], fill="#f7f6f2")
        put(d, "30", "hud", (62, 70, 194, 186), "#141414")
    elif i == 1:
        d.ellipse([4, 4, 252, 252], fill="#b51d1d")
        d.ellipse([30, 30, 226, 226], fill="#1c4a9a")
        d.line([58, 58, 198, 198], fill="#b51d1d", width=26)
    elif i == 2:
        d.rectangle([0, 0, 256, 256], fill="#14603a")
        d.rectangle([5, 69, 250, 186], outline="#f4f3ee", width=5)
        put(d, "DEAD END AVE", "hud", (16, 88, 240, 168), "#f4f3ee")
    elif i == 3:
        d.rectangle([0, 0, 256, 256], fill="#1c4a9a")
        d.rounded_rectangle([54, 40, 202, 196], 18, fill="#f4f3ee")
        d.rectangle([70, 62, 186, 122], fill="#1c4a9a")
        for x in (74, 158):
            d.ellipse([x, 148, x + 24, 172], fill="#1c4a9a")
            d.rectangle([x, 190, x + 24, 214], fill="#f4f3ee")
    elif i in (4, 5):
        d.rectangle([0, 0, 256, 256], fill="#23272a")
        a, b = (("SOUP OF\nTHE DAY:", "WHISKEY") if i == 4 else ("HUSBAND\nDAYCARE", "leave him here"))
        put(d, a, "marker", (18, 22, 238, 138), "#f2efe4")
        put(d, b, "marker", (18, 158, 238, 222), "#ffcf4a")
    elif i == 6:
        put(d, "THE DAILY LIE", "label", (10, 6, 246, 50), "#141414")
        d.line([10, 54, 246, 54], fill="#141414", width=3)
        put(d, "COUCH FALLS,\nMOVERS BLAME\nGRAVITY", "hud", (10, 62, 246, 158), "#141414")
        d.rectangle([12, 170, 120, 246], fill="#8d8a80")
        d.rounded_rectangle([28, 200, 104, 234], 8, fill="#4a443a")
        for y in range(172, 246, 12):
            d.line([132, y, 244, y], fill="#77746a", width=4)
    else:
        d.polygon([(128, 14), (246, 232), (10, 232)], fill="#f1c21b", outline="#141414", width=12)
        d.polygon([(140, 74), (96, 150), (124, 150), (110, 208), (164, 128), (134, 128)], fill="#141414")
    return m


def make(path):
    im = Image.new("RGB", (2048, 2048), "#222222")
    for i, (t, s, bg, fg, k) in enumerate(ADS):
        p = Image.new("RGB", (1024, 440), bg)
        d = ImageDraw.Draw(p)
        light = tuple(min(255, int(int(bg[q:q + 2], 16) * 1.12)) for q in (1, 3, 5))
        for r in range(14):
            a, b = r * math.tau / 14, (r + .5) * math.tau / 14
            d.polygon([(790, 200)] + [(790 + math.cos(q) * 1300, 200 + math.sin(q) * 1300) for q in (a, b)], fill=light)
        if k >= 0:
            z = Image.new("RGB", (330, 330), bg)
            m = Image.new("L", (330, 330), 0)
            art(ImageDraw.Draw(z), k, 165, 165, fg)
            ref = Image.new("RGB", (330, 330), "#010203")
            art(ImageDraw.Draw(ref), k, 165, 165, fg)
            px, mx = ref.load(), m.load()
            for y in range(330):
                for x in range(330):
                    mx[x, y] = 0 if px[x, y] == (1, 2, 3) else 255
            z, m = z.resize((400, 400), Image.LANCZOS), m.resize((400, 400), Image.LANCZOS)
            p.paste(z, (600, -14), m)
            put(d, t, "marker", (36, 30, 600, 330), fg)
        else:
            put(d, t, "marker", (60, 60, 964, 320), fg)
        d.rectangle([0, 356, 1024, 440], fill=fg)
        put(d, s, "hud", (30, 368, 994, 428), bg)
        im.paste(p, (i % 2 * 1024, i // 2 * 440))
    for i in range(8):
        im.paste(icon(i), (i * 256, 1792))
    im.save(path)
