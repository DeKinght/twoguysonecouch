"""Druki na drobiazgach klienta (lup_* w tools/furniture/build.py): banknot, ekran telefonu, tarcza zegarka, okładka albumu, etykiety, odbitki
-> assets/textures/wnetrza/drobiazgi.png (4 x 4 pola po 1024 px; pole rozciąga się do kształtu rzeczy).

    python tools/textures/loot_art.py
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import lekki_png
from own import own
from posters import CREAM, INK, NAVY, ORANGE, PINK, RED, ROOT, TEAL, YEL, font

C = 1024
SRC = ROOT / "tools/textures"


def art(name, box):
    """Scenka z gry przycięta do zawartości i wpisana w ramkę (szer., wys.)."""
    im = Image.open(SRC / (name + ".png")).convert("RGBA"); im = im.crop(im.getbbox()); im.thumbnail(box, Image.LANCZOS)
    return im


def fill(name, w, h):
    im = Image.open(SRC / (name + ".png")).convert("RGB"); return ImageOps.fit(im, (w, h), Image.LANCZOS)


def put(im, a, cx, cy):
    im.paste(a, (int(cx - a.width / 2), int(cy - a.height / 2)), a if a.mode == "RGBA" else None)


def text(d, x, y, s, f, size, c, anchor="mm", stroke=0, sc=None, fit=None):
    if fit and font(f, size).getlength(s) > fit:                        # nie szerszy niż fit
        size = size * fit / font(f, size).getlength(s)
    d.text((x, y), s, font=font(f, size), fill=c, anchor=anchor, stroke_width=stroke, stroke_fill=sc)


def curved(im, s, f, size, c, cx, cy, r, a0, step):
    """Napis po łuku."""
    for i, ch in enumerate(s):
        a = a0 + i * step; t = Image.new("RGBA", (size * 2, size * 2)); ImageDraw.Draw(t).text((size, size), ch, font=font(f, size), fill=c, anchor="mm")
        t = t.rotate(-math.degrees(a), Image.BICUBIC); put(im, t, cx + r * math.sin(a), cy - r * math.cos(a))


def banknote():
    W, H = 2048, 990; im = Image.new("RGB", (W, H), (214, 234, 208)); d = ImageDraw.Draw(im, "RGBA")
    for j in range(30):                                                 # giloszowe fale
        q = [(x, H * j / 29 + 26 * math.sin(x * .011 + j * .55) + 10 * math.sin(x * .037 + j)) for x in range(0, W + 1, 8)]; d.line(q, fill=(96, 160, 118, 105), width=3)
    for k in range(46):
        a = math.tau * k / 46; d.ellipse([1024 + 250 * math.cos(a) - 190, H / 2 + 200 * math.sin(a) - 190, 1024 + 250 * math.cos(a) + 190, H / 2 + 200 * math.sin(a) + 190], outline=(206, 128, 72, 70), width=3)
    d.rectangle([26, 26, W - 26, H - 26], outline=(36, 96, 66), width=16); d.rectangle([54, 54, W - 54, H - 54], outline=(36, 96, 66), width=5)
    d.ellipse([704, 115, 1344, 885], fill=(246, 240, 214), outline=(36, 96, 66), width=12)
    a = art("plakaty/o_szef", (640, 740)); g = ImageOps.colorize(ImageOps.autocontrast(ImageOps.grayscale(a.convert("RGB"))), (18, 62, 44), (238, 240, 208), (112, 158, 116)); g.putalpha(a.getchannel("A"))
    m = Image.new("L", (W, H), 0); ImageDraw.Draw(m).ellipse([716, 117, 1332, 873], fill=255); t = im.copy(); put(t, g, 1024, 540); im.paste(t, (0, 0), m); d = ImageDraw.Draw(im, "RGBA")
    G = (24, 78, 54)
    for x, y, s in ((300, 220, 215), (W - 300, H - 220, 215)):
        text(d, x, y, "100", "plakat", s, G, stroke=8, sc=(240, 242, 214))
    for x, y in ((W - 250, 190), (250, H - 185)):
        text(d, x, y, "100", "plakat", 130, (190, 98, 48))
    text(d, 1024, 84, "FEDERAL RESERVE OF BAD DECISIONS", "wysoki", 44, G); text(d, 330, 445, "ONE", "plakat", 120, G); text(d, 330, 560, "HUNDRED", "wysoki", 100, G); text(d, 1720, 430, "LOL 0070012", "maszyna", 62, (180, 46, 40)); text(d, 1720, 540, "Boss of All Bosses", "pismo", 48, G)
    d.rectangle([1440, 60, 1470, H - 60], fill=(214, 190, 112, 230))
    for y in range(80, H - 60, 90):
        text(d, 1455, y, "$", "wysoki", 30, (110, 86, 30))
    return im


def phone():
    W, H = 900, 1780; im = Image.fromarray((np.linspace(0, 1, H)[:, None, None] * np.array([232, 96, 140]) + (1 - np.linspace(0, 1, H)[:, None, None]) * np.array([44, 38, 104])).repeat(W, 1).astype("u1")); d = ImageDraw.Draw(im, "RGBA")
    r = np.random.default_rng(4)
    for x, y, s in zip(r.uniform(0, W, 60), r.uniform(0, H * .6, 60), r.uniform(2, 6, 60)):
        d.ellipse([x - s, y - s, x + s, y + s], fill=(255, 255, 255, 190))
    put(im, art("plakaty/jednorozec", (760, 700)), W / 2, 1110); d = ImageDraw.Draw(im, "RGBA")
    text(d, 60, 62, "NO SIGNAL", "Nunito-Black" if (ROOT / "assets/ui/fonts/Nunito-Black.ttf").exists() else "wysoki", 44, (255, 255, 255), "lm"); d.rounded_rectangle([W - 150, 40, W - 60, 84], 10, outline=(255, 255, 255), width=6); d.rectangle([W - 140, 50, W - 122, 74], fill=(255, 80, 60))
    text(d, W / 2, 250, "13:37", "wysoki", 330, (255, 255, 255)); text(d, W / 2, 440, "Saturday, day of regret", "wysoki", 62, (255, 236, 246))
    for y, c, a, b in ((540, (92, 200, 110), "Mother-in-law (14)", "WHERE ARE MY TEETH?!"), (700, (250, 190, 60), "Neighborhood Snitch", "Whose couch is in the lift?")):
        d.rounded_rectangle([50, y, W - 50, y + 140], 34, fill=(255, 255, 255, 235)); d.rounded_rectangle([74, y + 26, 162, y + 114], 24, fill=c); text(d, 118, y + 70, a[0], "wysoki", 76, (255, 255, 255)); text(d, 186, y + 46, a, "wysoki", 52, (30, 30, 50), "lm"); text(d, 186, y + 98, b, "wysoki", 46, (90, 90, 110), "lm")
    for i, c in enumerate(((92, 200, 110), (70, 140, 240), (250, 190, 60), (232, 80, 70))):
        x = 75 + i * 200; d.rounded_rectangle([x, H - 220, x + 150, H - 70], 40, fill=c)
    w = (255, 255, 255); y = H - 145
    d.arc([112, y - 42, 188, y + 34], 20, 160, fill=w, width=18); d.rounded_rectangle([310, y - 34, 390, y + 22], 14, fill=w); d.polygon([(330, y + 18), (330, y + 44), (356, y + 20)], fill=w); d.ellipse([515, y - 36, 585, y + 34], outline=w, width=14); d.rounded_rectangle([708, y - 6, 792, y + 36], 10, fill=w); d.rounded_rectangle([708, y - 36, 726, y + 10], 8, fill=w); d.rounded_rectangle([774, y - 36, 792, y + 10], 8, fill=w)
    for q in ([(W, 90), (W - 190, 260), (W - 160, 420), (W - 330, 520)], [(W - 190, 260), (W - 340, 230), (W - 470, 90)], [(W - 160, 420), (W - 30, 560)]):
        d.line(q, fill=(255, 255, 255, 190), width=5)
    return im


def dial():
    n = 1024; im = Image.new("RGB", (n, n), (250, 246, 232)); d = ImageDraw.Draw(im); c = n / 2
    for k in range(180):
        a = math.tau * k / 180; d.line([(c, c), (c + 500 * math.cos(a), c + 500 * math.sin(a))], fill=(244, 238, 218), width=6)
    d.ellipse([8, 8, n - 8, n - 8], outline=(180, 132, 40), width=20)
    for i in range(60):
        a = math.tau * i / 60; r = 400 if i % 5 == 0 else 440; d.line([(c + r * math.sin(a), c - r * math.cos(a)), (c + 468 * math.sin(a), c - 468 * math.cos(a))], fill=INK, width=18 if i % 5 == 0 else 6)
    for h in range(1, 13):
        a = math.tau * h / 12; text(d, c + 335 * math.sin(a), c - 335 * math.cos(a), str(h), "kino", 112, INK)
    text(d, c, 330, "Rollecks", "pismo", 92, RED); text(d, c, 690, "WATERPROOF", "wysoki", 44, INK); text(d, c, 736, "ish", "wysoki", 40, INK)
    for a, r, w, k in ((math.radians(305), 250, 34, INK), (math.radians(60), 370, 22, INK), (math.radians(200), 410, 8, RED)):
        x, y = c + r * math.sin(a), c - r * math.cos(a); d.line([(c - 50 * math.sin(a), c + 50 * math.cos(a)), (x, y)], fill=k, width=w)
    d.ellipse([c - 34, c - 34, c + 34, c + 34], fill=(214, 164, 60), outline=INK, width=6)
    return im


def album():
    W, H = 1300, 960; im = Image.new("RGB", (W, H), CREAM); d = ImageDraw.Draw(im); d.rectangle([14, 14, W - 14, H - 14], outline=(196, 146, 50), width=16)
    bg = fill("obrazy/plaza", W - 100, 690); im.paste(bg, (50, 50)); a = art("plakaty/o_rodzina", (880, 640)); clip = im.copy(); put(clip, a, W / 2, 740 - a.height / 2); im.paste(clip.crop((50, 50, W - 50, 740)), (50, 50)); d = ImageDraw.Draw(im)
    text(d, W / 2, 850, "Before the Divorce", "pismo", 128, (120, 36, 34))
    return im


def whisky():
    W, H = 1400, 900; im = Image.new("RGB", (W, H), (240, 224, 184)); d = ImageDraw.Draw(im)
    d.rectangle([20, 20, W - 20, H - 20], outline=(170, 122, 40), width=14); d.rectangle([48, 48, W - 48, H - 48], outline=INK, width=5)
    put(im, art("plakaty/kanapa", (430, 230)), W / 2, 200); d = ImageDraw.Draw(im)
    d.rectangle([48, 345, W - 48, 580], fill=(30, 28, 32)); text(d, W / 2, 462, "OLD REGRET", "plakat", 190, (236, 192, 88), fit=1180); text(d, W / 2, 648, "single couch whisky", "pismo", 92, (120, 36, 34)); text(d, W / 2, 760, "AGED 12 YEARS, 3 IN CUSTODY", "wysoki", 78, INK); text(d, W / 2, 832, "70 CL    40% VOL    100% BAD IDEAS", "wysoki", 46, (100, 80, 50))
    return im


def envelope():
    W, H = 1900, 1000; im = Image.new("RGB", (W, H), (222, 176, 112)); r = np.random.default_rng(7); n = Image.fromarray((r.random((H // 3, W // 3)) * 255).astype("u1")).resize((W, H)).filter(ImageFilter.GaussianBlur(2))
    im = Image.composite(im, Image.new("RGB", (W, H), (196, 146, 86)), n.point(lambda v: 150 + v // 3)); d = ImageDraw.Draw(im)
    for i, s in enumerate(("Totally Not", "a Bribe", "(do not tell my wife)")):
        text(d, 140, 420 + i * 150, s, "pismo", (130, 150, 96)[i], NAVY, "lm")
    x0, y0, x1, y1 = W - 420, 70, W - 90, 480; d.rectangle([x0, y0, x1, y1], fill=(250, 244, 226))
    for x in range(x0, x1 + 1, 33):
        for y in (y0, y1):
            d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=(214, 166, 102))
    for y in range(y0, y1 + 1, 34):
        for x in (x0, x1):
            d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=(214, 166, 102))
    d.rectangle([x0 + 28, y0 + 28, x1 - 28, y1 - 28], fill=TEAL); put(im, art("plakaty/o_pingwin", (260, 270)), (x0 + x1) / 2, y0 + 190); d = ImageDraw.Draw(im); text(d, (x0 + x1) / 2, y1 - 62, "SNAIL MAIL $5", "wysoki", 58, CREAM)
    for k in (150, 118):
        d.ellipse([1370 - k, 250 - k, 1370 + k, 250 + k], outline=(60, 50, 60), width=8)
    text(d, 1370, 250, "DEC 24", "maszyna", 60, (60, 50, 60))
    for i in range(4):
        d.line([(1480 + t * 6, 180 + i * 42 + 12 * math.sin(t * .35)) for t in range(60)], fill=(60, 50, 60), width=7)
    d.rounded_rectangle([90, 70, 690, 240], 10, outline=RED, width=12); text(d, 390, 155, "DO NOT OPEN", "szablon", 78, RED)
    return im


def polaroid(name, caption, figure=None):
    W, H = 860, 1024; im = Image.new("RGB", (W, H), (250, 248, 240)); im.paste(fill(name, 760, 760), (50, 50))
    if figure:
        a = art(figure, (640, 650)); k = im.copy(); put(k, a, W / 2, 810 - a.height / 2); im.paste(k.crop((50, 50, 810, 810)), (50, 50))
    text(ImageDraw.Draw(im), W / 2, 912, caption, "pismo", 96, NAVY); return im


def keypad():
    """Przezroczyste, same oznaczenia: cyfry 3 x 4 na guziki pilota."""
    im = Image.new("RGBA", (900, 1200)); d = ImageDraw.Draw(im)
    for i, s in enumerate("1 2 3 4 5 6 7 8 9 * 0 #".split()):
        text(d, 150 + i % 3 * 300, 150 + i // 3 * 300, s, "wysoki", 190, INK)
    return im


def band():
    im = Image.new("RGB", (500, 1200), (214, 150, 60)); d = ImageDraw.Draw(im); d.rectangle([22, 0, 40, 1200], fill=(150, 90, 30)); d.rectangle([460, 0, 478, 1200], fill=(150, 90, 30))
    t = Image.new("RGBA", (1200, 380)); e = ImageDraw.Draw(t); text(e, 600, 120, "$10,000", "plakat", 170, (110, 40, 24)); text(e, 600, 280, "TAX FREE (ALLEGEDLY)", "wysoki", 96, (110, 40, 24)); t = t.rotate(90, expand=True); im.paste(t, (60, 0), t); return im


def sticker(bg, l1, l2, c1, c2, name=None):
    im = Image.new("RGBA", (1000, 700)); d = ImageDraw.Draw(im); d.rounded_rectangle([10, 10, 990, 690], 90, fill=(255, 255, 255)); d.rounded_rectangle([40, 40, 960, 660], 70, fill=bg)
    if name:
        put(im, art(name, (380, 380)), 260, 350); d = ImageDraw.Draw(im)
    x = 670 if name else 500; k = 180 if name else 210; text(d, x, 270, l1, "plakat", min(k, k * 800 / font("plakat", k).getlength(l1)), c1); text(d, x, 470, l2, "wysoki", 110, c2); return im


def medal():
    im = Image.new("RGBA", (800, 800)); d = ImageDraw.Draw(im)
    for k in range(24):
        a = math.tau * k / 24; d.ellipse([400 + 340 * math.cos(a) - 58, 400 + 340 * math.sin(a) - 58, 400 + 340 * math.cos(a) + 58, 400 + 340 * math.sin(a) + 58], fill=(150, 34, 34))
    d.ellipse([60, 60, 740, 740], fill=(176, 42, 40)); d.ellipse([130, 130, 670, 670], fill=(236, 190, 84), outline=(120, 80, 20), width=10); text(d, 400, 370, "#1", "plakat", 230, (110, 40, 24)); text(d, 400, 545, "AT PARTICIPATING", "wysoki", 74, (110, 40, 24)); return im


CELLS = [banknote, phone, dial, album, whisky, envelope, lambda: polaroid("obrazy/plaza", "Spring Break '58", "plakaty/o_szef"), lambda: polaroid("obrazy/park", "Prime Suspect", "plakaty/o_tesciowa"), keypad, band,
         lambda: sticker(NAVY, "GAME BRO", "touch grass", YEL, CREAM), lambda: sticker(YEL, "EVIDENCE", "or snacks", RED, INK), medal, lambda: sticker(PINK, "GRANDMA", "do not drink!", CREAM, NAVY), lambda: sticker(CREAM, "Mr. Noodle", "sees everything", RED, NAVY), lambda: sticker(ORANGE, "$3", "for bail", CREAM, INK)]


def main():
    sheet = Image.new("RGBA", (C * 4, C * 4))
    for i, fn in enumerate(CELLS):
        im = (own(f"drobiazgi_{i}", (C, C)) or fn()).convert("RGBA"); full = im.getchannel("A").getextrema()[0] == 255
        im = im.resize((C, C) if full else (C - 16, C - 16), Image.LANCZOS); sheet.paste(im, (i % 4 * C + (0 if full else 8), i // 4 * C + (0 if full else 8)))
    lekki_png.save(sheet, ROOT / "assets/textures/wnetrza/drobiazgi.png")


if __name__ == "__main__":
    main()
