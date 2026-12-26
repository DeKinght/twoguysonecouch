"""Druki na rzeczach z nocnych włamań (tools/furniture/heist.py) -> assets/textures/wnetrza/wlamanie.png (4 x 4 pola).

    python tools/textures/heist_art.py [podgląd.png]
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import lekki_png
from own import own
from loot_art import art, curved, put, text
from posters import CREAM, INK, NAVY, RED, ROOT, TEAL, YEL

C = 768
W = 1024


def new(w=W, h=W, bg=(0, 0, 0, 0)):
    im = Image.new("RGBA", (w, h), bg); return im, ImageDraw.Draw(im)


def grain(im, k=16, seed=1, sc=3):
    """Malarska nierówność koloru."""
    r = np.random.default_rng(seed); n = sum(np.asarray(Image.fromarray((r.random((im.height // q + 1, im.width // q + 1)) * 255).astype("u1")).resize(im.size, Image.BICUBIC), float) for q in (sc, sc * 8, sc * 40)) / 3 - 127
    a = np.asarray(im, float).copy(); a[..., :3] = np.clip(a[..., :3] + n[..., None] * k / 60, 0, 255); return Image.fromarray(a.astype("u1"), im.mode)


def dial():
    im, d = new(); c = 512; d.ellipse([4, 4, 1020, 1020], fill=(232, 232, 226)); d.ellipse([22, 22, 1002, 1002], fill=(28, 28, 34))
    for i in range(100):
        a = math.tau * i / 100; r = 400 if i % 10 == 0 else 430 if i % 5 == 0 else 455; d.line([(c + r * math.sin(a), c - r * math.cos(a)), (c + 484 * math.sin(a), c - 484 * math.cos(a))], fill=(250, 246, 232), width=13 if i % 10 == 0 else 6)
    for i in range(10):
        curved(im, str(i * 10), "wysoki", 104, (250, 246, 232), c, c, 335, math.tau * i / 10 - .06 * (len(str(i * 10)) - 1), .13)
    d.polygon([(c - 26, 30), (c + 26, 30), (c, 100)], fill=(226, 60, 40)); return im


def plate():
    im, d = new(1024, 400); d.rounded_rectangle([6, 6, 1018, 394], 50, fill=(120, 80, 26)); d.rounded_rectangle([20, 20, 1004, 380], 40, fill=(236, 190, 84)); d.rounded_rectangle([44, 44, 980, 356], 24, outline=(120, 80, 26), width=8)
    for x in (72, 952):
        for y in (72, 328):
            d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=(150, 104, 36)); d.line([x - 10, y - 8, x + 10, y + 8], fill=(80, 50, 16), width=6)
    text(d, 512, 165, "OVERCOMPENSATOR", "plakat", 150, (92, 48, 18), fit=820); text(d, 512, 290, "code is NOT 1234", "wysoki", 96, (92, 48, 18), fit=780); return grain(im, 14, 3)


def mat():
    im, d = new(1536, 1024, (0, 0, 0, 0)); k = (40, 30, 28); d.rounded_rectangle([44, 44, 1492, 980], 60, outline=k, width=26); d.rounded_rectangle([92, 92, 1444, 932], 40, outline=(176, 44, 34), width=14)
    text(d, 768, 390, "GO AWAY", "plakat", 420, k, fit=1220); text(d, 768, 690, "(leave the wine)", "pismo", 200, (176, 44, 34), fit=780)
    for s in (-1, 1):                                                     # ślady kapci
        for q in range(2):
            x, y = 768 + s * (430 + q * 110), 800 + q * 24; d.ellipse([x - 34, y - 60, x + 34, y + 30], fill=k); d.ellipse([x - 24, y + 40, x + 24, y + 88], fill=k)
    a = np.asarray(im).copy(); r = np.random.default_rng(5); n = np.asarray(Image.fromarray((r.random((512, 768)) * 255).astype("u1")).resize((1536, 1024), Image.BICUBIC)); a[..., 3] = np.where((a[..., 3] > 128) & (n > 62), 255, 0); return Image.fromarray(a)


def badge():
    """Odznaka z dumnym gołębiem."""
    im, d = new(); g, dk, hi = (238, 186, 62), (122, 78, 18), (255, 232, 150)
    for r_, c_ in ((500, dk), (474, g)):
        p = [(512 + (r_ if i % 2 == 0 else r_ * .84) * math.sin(math.tau * i / 32), 512 - (r_ if i % 2 == 0 else r_ * .84) * math.cos(math.tau * i / 32)) for i in range(32)]; d.polygon(p, fill=c_)
    d.ellipse([170, 170, 854, 854], fill=dk); d.ellipse([190, 190, 834, 834], fill=(36, 62, 112))
    w, s = (246, 242, 230), (168, 172, 184)                                 # gołąb
    d.polygon([(330, 690), (420, 560), (460, 690)], fill=s); d.ellipse([370, 420, 690, 740], fill=w); d.ellipse([500, 300, 700, 520], fill=w); d.polygon([(690, 392), (770, 420), (690, 452)], fill=g); d.ellipse([606, 372, 654, 420], fill=INK); d.ellipse([622, 380, 636, 394], fill=(255, 255, 255))
    d.pieslice([340, 440, 620, 740], 90, 280, fill=s)
    for i in range(3):
        d.arc([360 + i * 34, 470 + i * 26, 600, 720], 110, 250, fill=(120, 124, 140), width=10)
    d.polygon([(520, 312), (540, 236), (584, 280), (616, 222), (648, 282), (694, 244), (690, 330)], fill=g); d.line([(500, 520), (640, 540)], fill=(120, 124, 140), width=12)
    for x in (490, 570):
        d.line([(x, 730), (x, 790)], fill=g, width=18); d.line([(x - 26, 792), (x + 30, 792)], fill=g, width=16)
    d.arc([60, 60, 964, 964], 200, 300, fill=hi, width=12); return im


def screen():
    im, d = new(1024, 512, (20, 40, 34, 255)); g = (150, 255, 170)
    for y in range(0, 512, 8):
        d.line([(0, y), (1024, y)], fill=(26, 50, 42), width=3)
    text(d, 512, 140, "ARMED-ISH", "terminal", 230, g, fit=940); text(d, 512, 300, "CODE: _ _ _ _", "terminal", 170, g); text(d, 512, 430, "20 sec to rethink your life", "terminal", 110, (110, 200, 130), fit=960); return im


def keys():
    im, d = new(900, 1200)
    for i, s in enumerate("1 2 3 4 5 6 7 8 9 * 0 #".split()):
        text(d, 150 + i % 3 * 300, 150 + i // 3 * 300, s, "wysoki", 200, INK)
    return im


def telco():
    im, d = new(1024, 768); d.rounded_rectangle([6, 6, 1018, 762], 60, fill=INK); d.rounded_rectangle([28, 28, 996, 740], 46, fill=YEL); d.pieslice([90, 110, 470, 470], 180, 360, fill=INK); d.rectangle([90, 280, 470, 290], fill=YEL); d.pieslice([160, 180, 400, 420], 180, 360, fill=YEL)
    for x in (70, 370):
        d.rounded_rectangle([x, 270, x + 120, 370], 30, fill=INK)
    text(d, 745, 200, "ON HOLD", "plakat", 170, RED, fit=430); text(d, 745, 340, "TELECOM", "plakat", 130, INK, fit=430); text(d, 512, 585, "CUT HERE", "plakat", 190, INK, fit=880); text(d, 512, 700, "(we dare you)", "wysoki", 76, INK); return grain(im, 14, 7)


def scope():
    im, d = new(1024, 512, (14, 30, 40, 255))
    for x in range(0, 1025, 128):
        d.line([(x, 0), (x, 512)], fill=(40, 84, 90), width=4)
    for y in range(0, 513, 128):
        d.line([(0, y), (1024, y)], fill=(40, 84, 90), width=4)
    q = [(x, 256 + (130 * math.sin(x * .022) + 60 * math.sin(x * .09)) * (.4 + .6 * math.sin(x * .0031) ** 2)) for x in range(0, 1025, 6)]
    for w_, c_ in ((34, (24, 90, 80)), (18, (60, 200, 150)), (8, (210, 255, 220))):
        d.line(q, fill=c_, width=w_, joint="curve")
    text(d, 30, 46, "BZZZ 98%", "terminal", 90, (120, 255, 180), "lm"); return im


def label(bg, a, b, ca, cb, stripes=False, w=1024, h=420):
    im, d = new(w, h); d.rounded_rectangle([4, 4, w - 4, h - 4], 46, fill=INK); d.rounded_rectangle([18, 18, w - 18, h - 18], 36, fill=bg)
    if stripes:
        m = Image.new("L", (w, h), 0); e = ImageDraw.Draw(m); [e.polygon([(x, h - 96), (x + 50, h - 96), (x - 30, h - 20), (x - 80, h - 20)], fill=255) for x in range(0, w + 100, 100)]; e.rectangle([0, 0, 30, h], fill=0); e.rectangle([w - 30, 0, w, h], fill=0); im.paste(Image.new("RGBA", (w, h), (*INK, 255)), (0, 0), m); d = ImageDraw.Draw(im)
    text(d, w / 2, h * .34, a, "plakat", 170, ca, fit=w - 130); text(d, w / 2, h * (.66 if stripes else .74), b, "wysoki", 100, cb, fit=w - 130); return grain(im, 12, 9)


def patch():
    """Łata na worku: dolar jak z kreskówki, przyszyta grubą nicią."""
    im, d = new(); r = np.random.default_rng(4); p = [(512 + (470 + r.uniform(-14, 14)) * math.cos(math.tau * i / 40), 512 + (470 + r.uniform(-14, 14)) * math.sin(math.tau * i / 40)) for i in range(40)]; d.polygon(p, fill=(150, 104, 58)); d.polygon([(512 + (x - 512) * .955, 512 + (y - 512) * .955) for x, y in p], fill=(246, 230, 190))
    text(d, 512, 520, "$", "plakat", 700, (62, 132, 70), stroke=16, sc=(30, 74, 44))
    for i in range(26):
        a = math.tau * i / 26; d.line([(512 + 400 * math.cos(a), 512 + 400 * math.sin(a)), (512 + 455 * math.cos(a + .07), 512 + 455 * math.sin(a + .07))], fill=(196, 60, 44), width=20)
    return grain(im, 26, 5, 2)


def leaf():
    """Liść pelargonii: karbowany, z ciemną obwódką."""
    im, d = new(); s = lambda k, c_: d.polygon([(512 + k * (430 + 40 * math.cos(9 * a)) * math.sin(a) * (1 - .55 * math.exp(-((a - math.pi) / .22) ** 2)), 500 - k * (430 + 40 * math.cos(9 * a)) * math.cos(a) * (1 - .55 * math.exp(-((a - math.pi) / .22) ** 2))) for a in (math.tau * i / 160 for i in range(160))], fill=c_)
    s(1.06, (34, 82, 40)); s(1.0, (92, 160, 66)); s(.74, (52, 108, 50)); s(.56, (116, 182, 78))
    for i in range(7):
        a = -2.1 + 4.2 * i / 6; d.line([(512, 560), (512 + 400 * math.sin(a), 520 - 400 * math.cos(a))], fill=(170, 210, 110), width=9)
    return grain(im, 22, 6)


def pouch():
    im, d = new(1024, 420); text(d, 512, 150, "Trust me,", "pismo", 190, (240, 200, 120)); text(d, 512, 310, "I'M A DENTIST", "wysoki", 170, (240, 200, 120), fit=940); return im


def gauge():
    im, d = new(); c = 512; d.ellipse([4, 4, 1020, 1020], fill=INK); d.ellipse([40, 40, 984, 984], fill=CREAM)
    for i, k in enumerate(((86, 160, 80), YEL, RED)):
        d.arc([100, 100, 924, 924], 150 + i * 80, 230 + i * 80, fill=k, width=90)
    for i in range(13):
        a = math.radians(150 + i * 20); d.line([(c + 412 * math.cos(a), c + 412 * math.sin(a)), (c + (300 if i % 3 == 0 else 350) * math.cos(a), c + (300 if i % 3 == 0 else 350) * math.sin(a))], fill=INK, width=14)
    a = math.radians(352); d.line([(c - 60 * math.cos(a), c - 60 * math.sin(a)), (c + 350 * math.cos(a), c + 350 * math.sin(a))], fill=INK, width=30); d.ellipse([c - 50, c - 50, c + 50, c + 50], fill=INK); text(d, c, 760, "OUCH", "plakat", 170, RED, fit=330); return im


CELLS = [dial, plate, mat, badge, screen, keys, telco, scope, lambda: label((226, 70, 50), "SHUSH-O-TRON", "built in mom's basement", CREAM, CREAM), patch, lambda: label(YEL, "BORING MOLE", "loud. proud. illegal.", INK, INK, True), lambda: label(NAVY, "SECURITY", "allegedly", YEL, CREAM),
         lambda: label(CREAM, "KNOCK KNOCK", "the universal key", RED, INK), leaf, pouch, gauge]


def main():
    sheet = Image.new("RGBA", (C * 4, C * 4))
    for i, fn in enumerate(CELLS):
        im = (own(f"wlamanie_{i}", (C, C)) or fn()).convert("RGBA"); full = im.getchannel("A").getextrema()[0] == 255; k = C if full else C - 12
        if not full:                                                    # kolor pod przezroczystością, żeby krawędź nie czerniała
            rgb = im.convert("RGB"); m = im.getchannel("A"); b = rgb
            for q in (24, 8, 3):
                a = Image.composite(rgb, Image.new("RGB", im.size), m).filter(ImageFilter.GaussianBlur(q)); w_ = np.asarray(m.filter(ImageFilter.GaussianBlur(q)), float)[..., None] / 255; f = Image.fromarray(np.clip(np.asarray(a, float) / np.maximum(w_, .02), 0, 255).astype("u1")); b = Image.composite(rgb, f, m)
            b.putalpha(m); im = b
        sheet.paste(im.resize((k, k), Image.LANCZOS), (i % 4 * C + (C - k) // 2, i // 4 * C + (C - k) // 2))
    lekki_png.save(sheet, ROOT / "assets/textures/wnetrza/wlamanie.png")
    if len(sys.argv) > 1:
        bg = Image.new("RGB", sheet.size, (120, 140, 150)); bg.paste(sheet, (0, 0), sheet); bg.resize((1400, 1400), Image.LANCZOS).save(sys.argv[1])


if __name__ == "__main__":
    main()
