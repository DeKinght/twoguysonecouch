"""Obrazki gier kasyna -> assets/textures/kasyno/*.png: bębny bandyty, tarcza koła, stół do ruletki, talia kart, szyldy.

    python tools/textures/kasyno.py [nazwa ...]
Styl (welur, złote ramy, neony) i ilustracje z modeli gry: kasyno_styl.py. Kroje i napisy jak na plakatach (posters.py). Kolejność pól na bębnie, kole i ruletce musi się zgadzać
z scripts/casino/casino_catalog.gd (REEL, WHEEL, ROULETTE) - pilnuje tego casino_check.gd.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from kasyno_styl import arr, board, drop, fig, gild, gold_frame, gold_line, halo, img, mix, ornament, shade, sparks, velvet
from posters import CREAM, INK, RED, ROOT, YEL, font, noise, title, word

OUT = ROOT / "assets/textures/kasyno"
REEL = (0, 4, 3, 2, 4, 1, 3, 4, 2, 3, 0, 4, 1, 2, 3, 4, 1, 4, 3, 2)
WHEEL = (2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 2, 24, 2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 0, 48, 2, 3, 2, 8,
         2, 3, 2, 3, 2, 24, 2, 3, 2, 8, 2, 3, 2, 3, 2, 8)
ROULETTE = (0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18,
            29, 7, 28, 12, 35, 3, 26)
REDS = (1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36)
FELT = (26, 98, 74)
BLACK, ROUGE, ZERO = (38, 34, 46), (186, 34, 46), (34, 140, 84)
WHEEL_COL = {2: (58, 148, 84), 3: (52, 112, 204), 8: (236, 112, 40), 24: (204, 46, 112), 48: (248, 194, 48), 0: (46, 34, 58)}
SYMBOL = ("kanapa", "kaczka", "karton", "paczek", "kask")


# --- bandyta -----------------------------------------------------------------------------------------------

def beben():
    """Pas bębna: 20 pól jedno pod drugim, pole 0 na górze."""
    S, W = 256, 288
    yy, xx = np.mgrid[0:S * 20, 0:W]; e = np.abs(xx / (W - 1) - .5) * 2; a = np.array((255, 250, 238), float) * (1 - .20 * e ** 3)[..., None]; im = img(a); glow = {1: (120, 200, 255), 2: (255, 190, 110), 3: (255, 150, 196), 4: (120, 226, 170)}      # papier ciemnieje ku brzegom
    for i, k in enumerate(REEL):
        cx, cy = W / 2, (i + .5) * S
        if k == 0:
            q = velvet(W, S, (250, 196, 66), (255, 244, 180), n=16, ray=.75); im.paste(q, (0, i * S)); im = halo(im, cx, cy, 120, 100, (255, 255, 220), .55)
        else:                                                           # każdy symbol na swoim kolorze, żeby było je widać w biegu
            q = arr(im.crop((0, i * S, W, (i + 1) * S))); r2 = np.hypot((xx[:S] - cx) / 150, (yy[:S] - S / 2) / 126)[..., None]; g = np.clip(1.15 - r2, 0, 1) ** .8 * .62; im.paste(img(q * (1 - g) + np.array(glow[k], float) * g), (0, i * S))
        f = fig(SYMBOL[k], w=(258, 0, 0, 0, 232)[k]) if k in (0, 4) else fig(SYMBOL[k], h=(0, 212, 204, 208)[k])
        im = drop(im, f, cx, cy + 4, (5, 9), 7, .42)
    d = ImageDraw.Draw(im)
    for i in range(20):
        y = i * S; d.rectangle([0, y - 2, W, y + 2], fill=(206, 176, 122)); d.rectangle([0, y + 2, W, y + 4], fill=(255, 255, 250))
    for x0, x1 in ((0, 7), (W - 8, W)):
        d.rectangle([x0, 0, x1, S * 20], fill=(188, 142, 66))
    return im


def beben_ruch():
    """Ten sam pas rozmazany w pionie: bęben w pełnym biegu (slot_game.gd podmienia obrazek)."""
    from scipy.ndimage import gaussian_filter1d
    a = arr(beben()); return img(gaussian_filter1d(a, 62, axis=0, mode="wrap") * .75 + gaussian_filter1d(a, 24, axis=0, mode="wrap") * .25)


def bandyta_szyld():
    return board(1280, 660, (148, 18, 34), "COUCH COUCH COUCH", None, .30, 120, 30, (("kanapa", .5, .655, .52, False), ("kaczka", .145, .66, .46, False), ("paczek", .86, .67, .42, False)), .86, .27, 74, 26)


def bandyta_tabela():
    """Tabliczka wypłat pod oknem."""
    W, H = 1024, 460; im = velvet(W, H, (96, 14, 30), (170, 34, 52), orn=70, k=.18); rows = ((100, "5"), (30, "2"), (12, "1.5"), (6, "0.5"), (4, "-"))
    for i, (three, two) in enumerate(rows):
        x = 108 + i * 202; box = (x - 92, 34, x + 92, H - 34); m = Image.new("L", im.size, 0); ImageDraw.Draw(m).rounded_rectangle(box, 24, fill=255)
        im.paste(velvet(W, H, (255, 214, 96) if i == 0 else (255, 244, 216), (255, 250, 220), (x / W, .3), 14 if i == 0 else 0, ray=.6, vig=.25), (0, 0), m); im = gold_line(im, lambda d: d.rounded_rectangle(box, 24, outline=255, width=9), 3, 4)
        f = fig(SYMBOL[i], w=150) if i in (0, 4) else fig(SYMBOL[i], h=122); im = drop(im, f, x, 114, (4, 7), 5, .4)
        title(im, (x, 240), "x%d" % three, "gruby", 84, (255, 120, 84), (176, 20, 40), 156, 6, (96, 10, 26), stroke=5); word(im, (x, 316), "3 THE SAME", "wysoki", 38, INK)
        word(im, (x, 372), ("2 the same x" + two) if two != "-" else "2 the same: nope", "wysoki", 32, (120, 84, 56), 164)
    return gold_frame(im, 16)


# --- koło --------------------------------------------------------------------------------------------------

def tesciowa_glowa(px):
    """Sama głowa Teściowej (na pole koła)."""
    a = fig("tesciowa", h=900); return a.crop((int(a.width * .22), 0, int(a.width * .82), int(a.height * .47))).resize((px, int(px * a.height * .47 / (a.width * .60))), Image.LANCZOS)


def kolo():
    S = 2048; c = S / 2; R = c - 6; n = len(WHEEL); yy, xx = np.mgrid[0:S, 0:S]; r = np.hypot(xx - c, yy - c) / R; ang = np.arctan2(xx - c, c - yy) / math.tau * n; idx = np.floor(ang + .5).astype(int) % n; off = ang - np.floor(ang + .5)
    col = np.array([WHEEL_COL[m] for m in WHEEL], float)[idx]
    k = (.74 + .46 * np.clip((r - .76) / .20, 0, 1)) * (1 - .22 * np.abs(off * 2) ** 3) + .16 * np.exp(-((r - .945) / .018) ** 2); a = col * k[..., None]; im = img(a)      # pola ciemnieją do środka, przy obręczy połysk
    d = ImageDraw.Draw(im)
    for i in range(n):                                                  # złote szprychy między polami
        t = math.tau * (i + .5) / n - math.pi / 2; p = lambda q: (c + math.cos(t) * q * R, c + math.sin(t) * q * R); d.line([p(.765), p(.975)], fill=(110, 58, 24), width=11); d.line([p(.765), p(.975)], fill=(250, 206, 104), width=5)
    im = im.convert("RGBA"); face = tesciowa_glowa(118)
    for i, m in enumerate(WHEEL):                                       # pole 0 na górze, dalej zgodnie z zegarem
        q = 360 * i / n; g = Image.new("RGBA", (320, 320), (0, 0, 0, 0)); e = ImageDraw.Draw(g)
        if m:
            f = font("gruby", 70 if m < 10 else 78 if m < 40 else 88); s = "x%d" % m if m < 10 else str(m); e.text((163, 165), s, font=f, fill=(20, 10, 24, 150), anchor="mm", stroke_width=7, stroke_fill=(20, 10, 24, 150)); e.text((160, 160), s, font=f, fill=(255, 250, 232), anchor="mm", stroke_width=6, stroke_fill=INK)
        else:
            g.alpha_composite(face, (160 - face.width // 2, 160 - face.height // 2))
        g = g.rotate(-q, Image.BICUBIC); t = math.radians(q - 90); im.alpha_composite(g, (int(c + math.cos(t) * .872 * R - 160), int(c + math.sin(t) * .872 * R - 160)))
    hub = velvet(S, S, (140, 18, 34), (226, 58, 58), n=25, orn=150, k=.10, ray=.34); hub = halo(hub, c, c, 560, 560, (255, 170, 90), .45); m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).ellipse([c - .765 * R, c - .765 * R, c + .765 * R, c + .765 * R], fill=255); im = im.convert("RGB"); im.paste(hub, (0, 0), m)
    im = drop(im, fig("zenon", h=640), c - .40 * R, c + .02 * R, glow=(255, 190, 100)); im = drop(im, fig("tesciowa", h=600), c + .42 * R, c + .02 * R, glow=(255, 190, 100))
    title(im, (c, c - .50 * R), "WHEEL OF", "gruby", 200, (255, 248, 206), (247, 172, 44), 860, 18, (84, 8, 24), stroke=11, arc=-60, shine=.7); title(im, (c, c + .50 * R), "MISFORTUNE", "gruby", 200, (255, 248, 206), (247, 172, 44), 1060, 18, (84, 8, 24), stroke=11, arc=70, shine=.7)
    im = sparks(im, [(c - 420, c - .60 * R, 60), (c + 440, c - .52 * R, 46), (c + 470, c + .44 * R, 60), (c - 500, c + .56 * R, 40)])
    ring = lambda q, w: (lambda d: d.ellipse([c - q * R, c - q * R, c + q * R, c + q * R], outline=255, width=w)); im = gold_line(im, ring(.785, 34), 5, 12); im = gold_line(im, ring(.995, 26), 5, 10)
    al = Image.new("L", (S, S), 0); ImageDraw.Draw(al).ellipse([c - R, c - R, c + R, c + R], fill=255); im.putalpha(al); return im.resize((1536, 1536), Image.LANCZOS)


def pole(m):
    """Pole na ladzie koła: kolor i mnożnik."""
    def draw():
        W, H = 540, 680; c = WHEEL_COL[m]; im = velvet(W, H, c, mix(c, (255, 255, 230), .55), (.5, .32), 18, 92, .12, .5); im = halo(im, W / 2, H * .30, 200, 150, (255, 246, 200), .4)
        title(im, (W / 2, H * .29), "x%d" % m, "gruby", 230, (255, 255, 244), (255, 214, 120), 420, 18, shade(c, .36), stroke=10, shine=.7); im = sparks(im, [(120, 96, 34), (430, 270, 26)])
        circle = lambda q, w: (lambda d: d.ellipse([W / 2 - q, 520 - q, W / 2 + q, 520 + q], outline=255, width=w)); im = gold_line(im, circle(122, 12), 4, 5); im = gold_line(im, circle(94, 5), 2, 2)
        return gold_frame(im, 24)
    return draw


# --- ruletka -----------------------------------------------------------------------------------------------

def suknem(W, H, seed=2):
    """Sukno: miękki splot, światło lampy nad środkiem i ledwo widoczny ornament."""
    yy, xx = np.mgrid[0:H, 0:W]; r = np.hypot((xx / W - .5) / .66, (yy / H - .5) / .80); a = np.array(FELT, float) * (1.10 - .22 * np.clip(r, 0, 1.3) ** 2)[..., None]
    a = a + (np.array((92, 190, 140)) - a) * ornament(W, H, 150)[..., None] * .07; n = noise(seed, 2, W, H) * .6 + noise(seed + 1, 4, W, H) * .4; return img(a * (1 + .10 * n[..., None]))


# Pola stołu [m]: lewy dolny róg numeru 1 i boki kratki - te same liczby ma scripts/casino/games/roulette_game.gd (GRID, CELL).
RT_W, RT_H, RT_GRID, RT_CELL = 1.36, .62, (.10, .20), (.092, .118)


def ruletka_stol():
    k = 1500                                                            # px na metr
    W, H = int(RT_W * k), int(RT_H * k); im = suknem(W, H); gx, gy = RT_GRID; cx, cy = RT_CELL; P = lambda u, v: (u * k, H - v * k); lines = []
    def cell(u0, v0, u1, v1, fill=None, r=0):
        a, b = P(u0, v1), P(u1, v0); box = [a[0], a[1], b[0], b[1]]; lines.append((box, r))
        if fill:
            m = Image.new("L", im.size, 0); ImageDraw.Draw(m).rectangle(box, fill=255); sub = velvet(int(b[0] - a[0]) + 2, int(b[1] - a[1]) + 2, fill, shade(fill, 1.35), (.5, .4)); im.paste(sub, (int(a[0]), int(a[1])))
    text = []
    cell(gx - .075, gy, gx, gy + 3 * cy, ZERO); text.append((gx - .0375, gy + 1.5 * cy, "0", 104, 0))
    for n in range(1, 37):
        c, r = (n - 1) // 3, (n - 1) % 3; u, v = gx + c * cx, gy + r * cy; cell(u, v, u + cx, v + cy, ROUGE if n in REDS else BLACK); text.append((u + cx / 2, v + cy / 2, str(n), 84, 0))
    for r in range(3):
        cell(gx + 12 * cx, gy + r * cy, gx + 12 * cx + .085, gy + (r + 1) * cy); text.append((gx + 12 * cx + .0425, gy + (r + .5) * cy, "x3", 62, 0))
    for t, s in enumerate(("1-12", "13-24", "25-36")):
        cell(gx + 4 * t * cx, gy - .075, gx + 4 * (t + 1) * cx, gy); text.append((gx + (4 * t + 2) * cx, gy - .0375, s, 72, 0))
    for t, s in enumerate(("1-18", "EVEN", "", "", "ODD", "19-36")):
        u = gx + 2 * t * cx; cell(u, gy - .155, u + 2 * cx, gy - .075)
        if s:
            text.append((u + cx, gy - .115, s, 62, 0))
        else:
            x, y = P(u + cx, gy - .115); q = (.066 * k, .031 * k); dia = lambda f, d: d.polygon([(x - q[0] * f, y), (x, y - q[1] * f), (x + q[0] * f, y), (x, y + q[1] * f)], fill=255); m = Image.new("L", im.size, 0); dia(1, ImageDraw.Draw(m)); im = gold_line(im, lambda d: dia(1.13, d), 2, 3); im.paste(velvet(W, H, ROUGE if t == 2 else BLACK, (236, 84, 84) if t == 2 else (110, 104, 128), (x / W, y / H)), (0, 0), m)
    def grid(d):
        for box, _ in lines:
            d.rectangle(box, outline=255, width=8)
        d.rounded_rectangle([16, 16, W - 17, H - 17], 46, outline=255, width=9); d.rounded_rectangle([34, 34, W - 35, H - 35], 34, outline=255, width=3)
    im = gold_line(im, grid, 2, 4)
    for u, v, s, size, rot in text:
        word(im, P(u, v), s, "gruby", size, (255, 250, 234), rot=rot, stroke=4, ink=(30, 20, 30), shadow=(16, 40, 34), off=(3, 5))
    word(im, P(gx + 6 * cx, gy + 3 * cy + .036), "THE HOUSE ALWAYS WINS  *  THE COUCH SOMETIMES", "kino", 50, (240, 206, 124), 1560, shadow=(12, 50, 38), off=(2, 4))
    return im


def ruletka_kolo():
    """Pierścień z numerami: pole 0 na górze, zgodnie z zegarem."""
    S = 1536; c = S / 2; R = c - 4; n = 37; yy, xx = np.mgrid[0:S, 0:S]; r = np.hypot(xx - c, yy - c) / R; ang = np.arctan2(xx - c, c - yy) / math.tau * n; i = np.floor(ang + .5).astype(int) % n; off = np.abs(ang - np.floor(ang + .5)) * 2
    col = np.array([ZERO if v == 0 else ROUGE if v in REDS else BLACK for v in ROULETTE], float)[i]; k = np.where(r > .80, (.86 + .30 * np.clip((r - .80) / .18, 0, 1)) * (1 - .10 * off ** 2), .34 + .52 * np.clip((r - .56) / .24, 0, 1) ** 1.4 * (1 - .30 * off ** 2)); im = img(col * k[..., None]); d = ImageDraw.Draw(im)
    for j in range(n):
        t = math.tau * (j + .5) / n - math.pi / 2; p = lambda q: (c + math.cos(t) * q * R, c + math.sin(t) * q * R); d.line([p(.56), p(.985)], fill=(96, 52, 20), width=11); d.line([p(.56), p(.985)], fill=(246, 204, 108), width=5)
    im = im.convert("RGBA")
    for j, v in enumerate(ROULETTE):
        q = 360 * j / n; t = math.radians(q - 90); g = Image.new("RGBA", (160, 160), (0, 0, 0, 0)); ImageDraw.Draw(g).text((80, 80), str(v), font=font("gruby", 72), fill=(255, 250, 234), anchor="mm", stroke_width=3, stroke_fill=(24, 14, 26)); g = g.rotate(-q, Image.BICUBIC); im.alpha_composite(g, (int(c + math.cos(t) * .895 * R - 80), int(c + math.sin(t) * .895 * R - 80)))
    im = im.convert("RGB"); ring = lambda q, w: (lambda d: d.ellipse([c - q * R, c - q * R, c + q * R, c + q * R], outline=255, width=w)); im = gold_line(im, ring(.995, 18), 3, 7); im = gold_line(im, ring(.81, 16), 3, 7); im = gold_line(im, ring(.565, 20), 3, 8)
    al = Image.new("L", (S, S), 0); ImageDraw.Draw(al).ellipse([c - R, c - R, c + R, c + R], fill=255); im.putalpha(al); return im


# --- karty -------------------------------------------------------------------------------------------------

CW, CH = 200, 280


def pip(d, s, x, y, r, c=None):
    """Kolor karty: 0 pik, 1 kier, 2 trefl, 3 karo."""
    c = c or ((194, 30, 46) if s % 2 else (36, 34, 50))
    if s == 3:
        d.polygon([(x, y - r), (x + r * .74, y), (x, y + r), (x - r * .74, y)], fill=c)
    elif s == 1:
        d.polygon([(x + r * .062 * 16 * math.sin(t) ** 3, y - r * .062 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in np.linspace(0, math.tau, 60, False)], fill=c)
    elif s == 0:
        d.polygon([(x + r * .060 * 16 * math.sin(t) ** 3, y - r * .10 + r * .062 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in np.linspace(0, math.tau, 60, False)], fill=c)
        d.polygon([(x, y), (x + r * .36, y + r), (x - r * .36, y + r)], fill=c)
    else:
        for a, b in ((0, -.45), (-.48, .18), (.48, .18)):
            d.ellipse([x + (a - .44) * r, y + (b - .44) * r, x + (a + .44) * r, y + (b + .44) * r], fill=c)
        d.polygon([(x, y - .1 * r), (x + r * .34, y + r), (x - r * .34, y + r)], fill=c)


def figura(r, s):
    """Obrazek walet / dama / król: popiersie z modelu gry w złotej ramce, w kolorze karty."""
    W, H = 206, 330; c = (176, 30, 44) if s % 2 else (44, 48, 92); im = velvet(W, H, c, mix(c, (255, 230, 200), .55), (.5, .4), 16, 58, .16, .4)
    f = fig(("twarz", "dama", "krol")[r - 9], h=290, line=5); im = drop(im, f, W / 2, H - 290 / 2 + 8, (3, 6), 6, .5, (255, 200, 120), 14)
    if r == 11:                                                         # korona
        x, y = W / 2 + 2, 60; im = gold_line(im, lambda d: d.polygon([(x - 50, y + 20), (x - 58, y - 32), (x - 28, y - 8), (x, y - 44), (x + 28, y - 8), (x + 58, y - 32), (x + 50, y + 20)], fill=255), 3, 6); d = ImageDraw.Draw(im)
        for u in (-28, 0, 28):
            d.ellipse([x + u - 7, y + 2, x + u + 7, y + 16], fill=(196, 30, 60), outline=INK, width=2)
    return gold_line(im, lambda d: d.rounded_rectangle([3, 3, W - 4, H - 4], 12, outline=255, width=8), 2, 4)


def rewers(W, H):
    im = velvet(W, H, (138, 14, 32), (214, 52, 58), n=20, orn=56, k=.30, ray=.25); im = halo(im, W / 2, H / 2, 90, 90, (255, 190, 100), .5); im = drop(im, fig("kanapa", w=176), W / 2, H / 2 + 4, (3, 6), 6, .5, (255, 200, 110), 14)
    im = gold_line(im, lambda d: d.ellipse([W / 2 - 108, H / 2 - 108, W / 2 + 108, H / 2 + 108], outline=255, width=8), 3, 4); im = gold_line(im, lambda d: d.rounded_rectangle([16, 16, W - 17, H - 17], 16, outline=255, width=8), 3, 4); d = ImageDraw.Draw(im); d.rectangle([0, 0, W - 1, H - 1], outline=CREAM, width=9); return im


def karty():
    """Atlas talii 13 x 5: wiersz = kolor (pik, kier, trefl, karo), kolumna = 2..A; w piątym wierszu rewers."""
    q = 1.5; w, h = int(CW * q), int(CH * q); names = ("2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"); im = Image.new("RGB", (w * 13, h * 5), (30, 28, 36)); paper = velvet(w, h, (255, 249, 236), (255, 255, 250), k=0, vig=.10); back = rewers(w, h)
    for s in range(5):
        for r in range(13):
            x0, y0 = r * w, s * h
            if s == 4:
                im.paste(back, (x0, y0)); continue
            card = paper.copy(); d = ImageDraw.Draw(card); d.rectangle([4, 4, w - 5, h - 5], outline=(222, 206, 176), width=3); c = (194, 30, 46) if s % 2 else (36, 34, 50); g = Image.new("RGBA", (w, h), (0, 0, 0, 0)); e = ImageDraw.Draw(g)
            e.text((44, 54), names[r], font=font("gruby", 88 if r != 8 else 66), fill=c, anchor="mm", stroke_width=7, stroke_fill=(255, 251, 240)); pip(e, s, 44, 136, 33, (255, 251, 240)); pip(e, s, 44, 136, 27); g.alpha_composite(g.rotate(180)); mx, my = w / 2, h / 2      # duży narożnik: na stole karta ma kilka centymetrów
            if r < 9:                                                   # oczka w dwóch rzędach i na środku
                n = r + 2; two = {2: (), 3: (), 4: (-1, 1), 5: (-1, 1), 6: (-1, 0, 1), 7: (-1, 0, 1), 8: (-1, 0, 1)}.get(n, (-1, -.34, .34, 1)); mid = {2: (-1, 1), 3: (-1, 0, 1), 5: (0,), 7: (-.5,), 8: (-.5, .5), 9: (0,), 10: (-.67, .67)}.get(n, ())
                for k, v in [(k, v) for k in (-1, 1) for v in two] + [(0, v) for v in mid]:      # układ jak w prawdziwej talii
                    x, y = mx + k * 41, my + v * 128; pip(d, s, x + 3, y + 4, 25, (222, 206, 176)); pip(d, s, x, y, 25)
            elif r == 12:
                pip(d, s, mx + 5, my + 8, 112, (222, 206, 176)); pip(d, s, mx, my, 112); a = fig("kanapa", w=112, line=4); card.paste(a.convert("RGB"), (int(mx - a.width / 2), int(my - a.height / 2 + 6)), a.getchannel("A"))
            else:
                f = figura(r, s); card.paste(f, (int(mx - f.width / 2), int(my - f.height / 2)))
            card.paste(g, (0, 0), g); im.paste(card, (x0, y0))
    return im


ALL = {f"kolo_pole_{m}": pole(m) for m in (2, 3, 8, 24, 48)} | {f.__name__: f for f in (beben, beben_ruch, bandyta_szyld, bandyta_tabela, kolo, ruletka_stol, ruletka_kolo, karty)}


def register(fn):
    ALL[fn.__name__] = fn
    return fn


if __name__ == "__main__":
    import kasyno_b                                                     # reszta obrazków (Zsyp, Winda, piwnica, salon)
    ALL.update(kasyno_b.ALL)
    OUT.mkdir(parents=True, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        im = ALL[n](); im.save(OUT / f"{n}.png", optimize=True); print(n, im.size)
