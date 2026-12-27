"""Obrazki gier kasyna -> assets/textures/kasyno/*.png: bębny bandyty, tarcza koła, stół do ruletki, talia kart, szyldy.

    python tools/textures/kasyno.py [nazwa ...]
Kroje i napisy jak na plakatach (posters.py), kanapa z minigry.py. Kolejność pól na bębnie, kole i ruletce musi się zgadzać
z scripts/casino/casino_catalog.gd (REEL, WHEEL, ROULETTE) - pilnuje tego casino_check.gd.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from minigry import COL, sofa
from posters import CREAM, GREEN, INK, NAVY, ORANGE, PINK, RED, ROOT, TEAL, YEL, dots, font, rays, title, word

OUT = ROOT / "assets/textures/kasyno"
REEL = (0, 4, 3, 2, 4, 1, 3, 4, 2, 3, 0, 4, 1, 2, 3, 4, 1, 4, 3, 2)
WHEEL = (2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 2, 24, 2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 2, 8, 2, 3, 2, 3, 0, 48, 2, 3, 2, 8,
         2, 3, 2, 3, 2, 24, 2, 3, 2, 8, 2, 3, 2, 3, 2, 8)
ROULETTE = (0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18,
            29, 7, 28, 12, 35, 3, 26)
REDS = (1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36)
FELT, FELT2 = (34, 96, 74), (28, 82, 64)
BLACK = (40, 37, 48)
WHEEL_COL = {2: (86, 158, 92), 3: (76, 134, 206), 8: (232, 118, 52), 24: (196, 62, 110), 48: (246, 196, 60), 0: (44, 38, 52)}


# --- rysunki gratów ----------------------------------------------------------------------------------------

def kaczka(d, x, y, w, c=(246, 190, 48), line=7):
    e = lambda a, b, p, q, f: d.ellipse([x + a * w, y + b * w, x + p * w, y + q * w], fill=f, outline=INK, width=line)
    dk = tuple(int(v * .8) for v in c)
    d.polygon([(x - .50 * w, y - .26 * w), (x - .30 * w, y - .10 * w), (x - .26 * w, y - .30 * w)], fill=c, outline=INK, width=line)
    e(-.42, -.34, .34, .20, c); e(.02, -.62, .42, -.18, c)
    d.polygon([(x + .38 * w, y - .46 * w), (x + .60 * w, y - .39 * w), (x + .38 * w, y - .32 * w)], fill=(232, 104, 44), outline=INK, width=line)
    d.chord([x - .26 * w, y - .24 * w, x + .10 * w, y + .06 * w], 0, 180, fill=dk, outline=INK, width=line)
    e(.22, -.50, .30, -.41, INK); d.ellipse([x + .25 * w, y - .49 * w, x + .28 * w, y - .46 * w], fill=(255, 255, 255))


def karton(d, x, y, w, line=7):
    c, dk, lt = (208, 150, 88), (168, 114, 62), (228, 176, 112)
    d.polygon([(x - .42 * w, y - .30 * w), (x + .10 * w, y - .20 * w), (x + .10 * w, y + .34 * w), (x - .42 * w, y + .20 * w)], fill=c, outline=INK, width=line)
    d.polygon([(x + .10 * w, y - .20 * w), (x + .44 * w, y - .34 * w), (x + .44 * w, y + .16 * w), (x + .10 * w, y + .34 * w)], fill=dk, outline=INK, width=line)
    d.polygon([(x - .42 * w, y - .30 * w), (x - .06 * w, y - .43 * w), (x + .44 * w, y - .34 * w), (x + .10 * w, y - .20 * w)], fill=lt, outline=INK, width=line)
    d.polygon([(x - .20 * w, y - .258 * w), (x + .17 * w, y - .388 * w), (x + .25 * w, y - .375 * w), (x - .11 * w, y - .24 * w)], fill=(244, 226, 170))
    d.polygon([(x - .20 * w, y - .258 * w), (x - .11 * w, y - .24 * w), (x - .11 * w, y - .10 * w), (x - .20 * w, y - .12 * w)], fill=(244, 226, 170))
    for k in (0, .10):
        d.line([(x + (.20 + k) * w, y + (.16 - k * .4) * w), (x + (.20 + k) * w, y + (-.02 - k * .4) * w)], fill=INK, width=line - 2)
        d.polygon([(x + (.165 + k) * w, y + (.02 - k * .4) * w), (x + (.20 + k) * w, y + (-.06 - k * .4) * w), (x + (.235 + k) * w, y + (-.01 - k * .4) * w)], fill=INK)


def paczek(d, x, y, w, line=7):
    d.ellipse([x - .44 * w, y - .36 * w, x + .44 * w, y + .40 * w], fill=(214, 140, 70), outline=INK, width=line)
    p = [(x + (.40 + .035 * math.sin(6 * a)) * w * math.cos(a), y - .03 * w + (.32 + .035 * math.sin(6 * a)) * w * math.sin(a)) for a in np.linspace(0, math.tau, 72, False)]
    d.polygon(p, fill=(238, 122, 158), outline=INK, width=line - 1)
    d.ellipse([x - .13 * w, y - .13 * w, x + .13 * w, y + .09 * w], fill=(246, 232, 208), outline=INK, width=line)
    r = np.random.default_rng(3)
    for i in range(13):
        a, k = i * 2.4, r.uniform(.20, .29); q = r.uniform(0, 3.1)
        cx, cy = x + k * w * math.cos(a) * 1.1, y - .03 * w + k * w * math.sin(a) * .85
        d.line([(cx - .03 * w * math.cos(q), cy - .03 * w * math.sin(q)), (cx + .03 * w * math.cos(q), cy + .03 * w * math.sin(q))], fill=((255, 240, 160), (120, 200, 220), (255, 255, 255))[i % 3], width=max(4, int(w * .028)))


def kask(d, x, y, w, c=(250, 196, 44), line=7):
    d.pieslice([x - .40 * w, y - .42 * w, x + .40 * w, y + .46 * w], 180, 360, fill=c, outline=INK, width=line)
    d.rounded_rectangle([x - .09 * w, y - .47 * w, x + .09 * w, y + .02 * w], .07 * w, fill=tuple(min(255, int(v * 1.12)) for v in c), outline=INK, width=line)
    d.rounded_rectangle([x - .52 * w, y - .02 * w, x + .52 * w, y + .13 * w], .07 * w, fill=tuple(int(v * .86) for v in c), outline=INK, width=line)
    d.arc([x - .32 * w, y - .34 * w, x + .10 * w, y + .20 * w], 195, 250, fill=(255, 244, 190), width=line + 2)


def symbol(d, k, x, y, w, line=7):
    if k == 0:
        sofa(d, x, y + w * .23, w * .96, (206, 58, 52), line)
    elif k == 1:
        kaczka(d, x - w * .04, y + w * .20, w * .92, line=line)
    else:
        (karton, paczek, kask)[k - 2](d, x, y + (.04 if k == 2 else 0) * w, w * .86, line=line)


# --- bandyta -----------------------------------------------------------------------------------------------

def beben():
    """Pas bębna: 20 pól jedno pod drugim, pole 0 na górze."""
    S = 256
    im = Image.new("RGB", (S + 32, S * 20), (252, 244, 226)); d = ImageDraw.Draw(im)
    for i, k in enumerate(REEL):
        y = i * S
        if k == 0:
            d.rectangle([0, y, S + 32, y + S], fill=(255, 226, 138)); rays(im, (S + 32) / 2, y + S / 2, 14, (255, 240, 184), 260, 0, (0, y, S + 32, y + S - 1)); d = ImageDraw.Draw(im)
        symbol(d, k, (S + 32) / 2, y + S / 2, S * .80, 8)
        d.line([(0, y), (S + 32, y)], fill=(214, 196, 168), width=5)
    d.rectangle([0, 0, 7, S * 20], fill=(196, 178, 150)); d.rectangle([S + 24, 0, S + 32, S * 20], fill=(196, 178, 150))
    return im


def bandyta_szyld():
    W, H = 1280, 440
    im = Image.new("RGB", (W, H), (150, 32, 40)); rays(im, W / 2, H * 1.15, 28, (190, 48, 50)); dots(im, (0, 0, W, H), (244, 176, 60), 26, "down", .45); d = ImageDraw.Draw(im)
    title(im, (W / 2, H * .36), "COUCH COUCH COUCH", "gruby", 170, (255, 240, 150), (246, 150, 40), 1130, 14, (120, 20, 34), rot=0)
    d = ImageDraw.Draw(im)
    for i in range(3):
        sofa(d, W / 2 + (i - 1) * 330, H - 34, 230, COL[(0, 2, 1)[i]], 8)
    d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=16)
    return im


def bandyta_tabela():
    """Tabliczka wypłat pod oknem."""
    W, H = 1024, 460
    im = Image.new("RGB", (W, H), (252, 240, 212)); d = ImageDraw.Draw(im)
    rows = ((0, 100, "5"), (1, 30, "2"), (2, 12, "1.5"), (3, 6, "0.5"), (4, 4, "-"))
    for i, (k, three, two) in enumerate(rows):
        x = 92 + i * 210
        d.rounded_rectangle([x - 92, 14, x + 92, H - 14], 26, fill=((255, 220, 120) if i == 0 else (246, 226, 188)), outline=INK, width=7)
        symbol(d, k, x, 108, 132, 6)
        word(im, (x, 250), "x%d" % three, "gruby", 78, RED, 170, stroke=5, ink=CREAM); word(im, (x, 322), "3 same", "wysoki", 40, INK)
        word(im, (x, 385), ("2 same x" + two) if two != "-" else "2 same: nope", "wysoki", 38, (110, 84, 60), 170)
    return im


# --- koło --------------------------------------------------------------------------------------------------

def kolo():
    S = 2048; c = S / 2; R = c - 6; n = len(WHEEL)
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse([c - R, c - R, c + R, c + R], fill=INK)
    for i, m in enumerate(WHEEL):                                       # pole 0 na górze, dalej zgodnie z zegarem
        a = 360 * (i - .5) / n - 90
        d.pieslice([c - .975 * R, c - .975 * R, c + .975 * R, c + .975 * R], a, a + 360 / n, fill=WHEEL_COL[m], outline=INK, width=5)
    for i, m in enumerate(WHEEL):
        q = 360 * i / n; f = font("gruby", 88 if m < 10 else 74 if m < 40 else 80)
        g = Image.new("RGBA", (300, 300), (0, 0, 0, 0)); e = ImageDraw.Draw(g)
        if m:
            e.text((150, 150), "x%d" % m if m < 10 else str(m), font=f if m > 9 else font("gruby", 68), fill=(255, 246, 224), anchor="mm", stroke_width=6, stroke_fill=INK)
        else:                                                           # Teściowa: kok, okulary, mina
            e.ellipse([128, 60, 172, 104], fill=(150, 146, 156), outline=INK, width=5); e.ellipse([98, 84, 202, 196], fill=(150, 146, 156), outline=INK, width=5); e.ellipse([108, 106, 192, 200], fill=(240, 194, 164), outline=INK, width=5)
            for s in (-1, 1):
                e.ellipse([150 + s * 21 - 17, 128, 150 + s * 21 + 17, 160], fill=(255, 255, 255), outline=(180, 40, 60), width=5); e.line([(150 + s * 36, 116), (150 + s * 8, 126)], fill=INK, width=7); e.ellipse([150 + s * 19 - 4, 140, 150 + s * 19 + 4, 150], fill=INK)
            e.arc([132, 170, 168, 196], 200, 340, fill=INK, width=6)
        g = g.rotate(-q, Image.BICUBIC); t = math.radians(q - 90)
        im.alpha_composite(g, (int(c + math.cos(t) * .875 * R - 150), int(c + math.sin(t) * .875 * R - 150)))
    d = ImageDraw.Draw(im); d.ellipse([c - .77 * R, c - .77 * R, c + .77 * R, c + .77 * R], fill=(122, 30, 42), outline=INK, width=14)
    g = Image.new("RGB", (S, S), (122, 30, 42)); rays(g, c, c, 25, (160, 44, 50), .77 * R); k = Image.new("L", (S, S), 0); ImageDraw.Draw(k).ellipse([c - .755 * R, c - .755 * R, c + .755 * R, c + .755 * R], fill=255); im.paste(g, (0, 0), k)
    title(im, (c, c - .47 * R), "WHEEL OF", "gruby", 190, (255, 240, 150), (246, 150, 40), 900, 14, (90, 14, 30)); title(im, (c, c + .47 * R), "MISFORTUNE", "gruby", 190, (255, 240, 150), (246, 150, 40), 1080, 14, (90, 14, 30))
    return im.resize((1536, 1536), Image.LANCZOS)


# --- ruletka -----------------------------------------------------------------------------------------------

def suknem(W, H, seed=2):
    n = np.random.default_rng(seed).normal(0, 1, (H // 2, W // 2)); n = np.asarray(Image.fromarray(np.clip(128 + 30 * n, 0, 255).astype("u1")).resize((W, H), Image.BICUBIC), float) / 128 - 1
    a = np.array(FELT, float) * (1 + .12 * n[..., None])
    return Image.fromarray(a.clip(0, 255).astype("u1"))


# Pola stołu [m]: lewy dolny róg numeru 1 i boki kratki - te same liczby ma scripts/casino/games/roulette_game.gd (GRID, CELL).
RT_W, RT_H, RT_GRID, RT_CELL = 1.36, .62, (.10, .20), (.092, .118)


def ruletka_stol():
    k = 1500                                                            # px na metr
    W, H = int(RT_W * k), int(RT_H * k); im = suknem(W, H); d = ImageDraw.Draw(im); L = 6; ink = (244, 232, 200)
    gx, gy = RT_GRID; cx, cy = RT_CELL
    P = lambda u, v: (u * k, H - v * k)
    def cell(u0, v0, u1, v1, fill=None):
        a, b = P(u0, v1), P(u1, v0); d.rectangle([*a, *b], fill=fill, outline=ink, width=L)
    def text(u, v, s, size, rot=0, name="gruby"):
        x, y = P(u, v); word(im, (x, y), s, name, size, (255, 248, 226), rot=rot)
    cell(gx - .075, gy, gx, gy + 3 * cy, (52, 140, 84)); text(gx - .0375, gy + 1.5 * cy, "0", 110, 90)
    for n in range(1, 37):
        c, r = (n - 1) // 3, (n - 1) % 3; u, v = gx + c * cx, gy + r * cy
        cell(u, v, u + cx, v + cy, (190, 48, 48) if n in REDS else BLACK); text(u + cx / 2, v + cy / 2, str(n), 92, 90)
    for r in range(3):
        cell(gx + 12 * cx, gy + r * cy, gx + 12 * cx + .085, gy + (r + 1) * cy); text(gx + 12 * cx + .0425, gy + (r + .5) * cy, "x3", 64, 90)
    for t, s in enumerate(("1-12", "13-24", "25-36")):
        cell(gx + 4 * t * cx, gy - .075, gx + 4 * (t + 1) * cx, gy); text(gx + (4 * t + 2) * cx, gy - .0375, s, 70)
    for t, s in enumerate(("1-18", "EVEN", "", "", "ODD", "19-36")):
        u = gx + 2 * t * cx; cell(u, gy - .155, u + 2 * cx, gy - .075)
        if s:
            text(u + cx, gy - .115, s, 62)
        else:
            x, y = P(u + cx, gy - .115); q = (.062 * k, .030 * k); d.polygon([(x - q[0], y), (x, y - q[1]), (x + q[0], y), (x, y + q[1])], fill=(200, 48, 48) if t == 2 else BLACK, outline=ink, width=5)
    word(im, P(gx + 6 * cx, gy + 3 * cy + .034), "THE HOUSE ALWAYS WINS  *  THE COUCH SOMETIMES", "kino", 46, (150, 196, 160), 1500)
    d.rounded_rectangle([10, 10, W - 11, H - 11], 40, outline=ink, width=7)
    return im


def ruletka_kolo():
    """Pierścień z numerami: pole 0 na górze, zgodnie z zegarem."""
    S = 1536; c = S / 2; R = c - 4; n = 37
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.ellipse([c - R, c - R, c + R, c + R], fill=(196, 150, 70))
    for i, v in enumerate(ROULETTE):
        a = 360 * (i - .5) / n - 90; col = (52, 140, 84) if v == 0 else (190, 48, 48) if v in REDS else BLACK
        d.pieslice([c - .985 * R, c - .985 * R, c + .985 * R, c + .985 * R], a, a + 360 / n, fill=col, outline=(232, 196, 116), width=5)
    for i, v in enumerate(ROULETTE):
        q = 360 * i / n; t = math.radians(q - 90)
        g = Image.new("RGBA", (160, 160), (0, 0, 0, 0)); ImageDraw.Draw(g).text((80, 80), str(v), font=font("gruby", 66), fill=(255, 248, 226), anchor="mm"); g = g.rotate(-q, Image.BICUBIC)
        im.alpha_composite(g, (int(c + math.cos(t) * .90 * R - 80), int(c + math.sin(t) * .90 * R - 80)))
    d.ellipse([c - .80 * R, c - .80 * R, c + .80 * R, c + .80 * R], outline=(232, 196, 116), width=8)
    for i, v in enumerate(ROULETTE):                                    # kieszenie ciemniejsze
        a = 360 * (i - .5) / n - 90; col = (34, 96, 60) if v == 0 else (138, 34, 38) if v in REDS else (26, 24, 32)
        d.pieslice([c - .79 * R, c - .79 * R, c + .79 * R, c + .79 * R], a, a + 360 / n, fill=col, outline=(232, 196, 116), width=5)
    d.ellipse([c - .56 * R, c - .56 * R, c + .56 * R, c + .56 * R], fill=(120, 70, 40), outline=(232, 196, 116), width=10)
    return im


# --- karty -------------------------------------------------------------------------------------------------

CW, CH = 200, 280


def pip(d, s, x, y, r):
    """Kolor karty: 0 pik, 1 kier, 2 trefl, 3 karo."""
    c = (200, 44, 50) if s % 2 else (40, 38, 50)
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


def karty():
    """Atlas talii 13 x 5: wiersz = kolor (pik, kier, trefl, karo), kolumna = 2..A; w piątym wierszu rewers."""
    z = 3
    im = Image.new("RGB", (CW * 13 * z // 2, CH * 5 * z // 2), (30, 28, 36)); q = z / 2; names = ("2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A")
    d = ImageDraw.Draw(im)
    for s in range(5):
        for r in range(13):
            x0, y0 = r * CW * q, s * CH * q; box = [x0, y0, x0 + CW * q - 1, y0 + CH * q - 1]
            if s == 4:
                d.rectangle(box, fill=(150, 36, 46)); d.rectangle([box[0] + 14, box[1] + 14, box[2] - 14, box[3] - 14], fill=(176, 50, 54), outline=CREAM, width=7)
                for a in range(5):
                    for b in range(8):
                        cx, cy = box[0] + 44 + a * 53, box[1] + 45 + b * 47
                        d.polygon([(cx, cy - 15), (cx + 15, cy), (cx, cy + 15), (cx - 15, cy)], fill=(214, 92, 78))
                d.ellipse([x0 + 75, y0 + 135, x0 + 225, y0 + 285], fill=CREAM, outline=INK, width=6); sofa(d, x0 + 150, y0 + 240, 116, (206, 58, 52), 5)
                continue
            d.rectangle(box, fill=(252, 246, 232)); d.rectangle([box[0] + 5, box[1] + 5, box[2] - 5, box[3] - 5], outline=(214, 200, 172), width=4)
            c = (200, 44, 50) if s % 2 else (40, 38, 50); f = font("gruby", 74 if r != 8 else 62)
            g = Image.new("RGBA", (int(CW * q), int(CH * q)), (0, 0, 0, 0)); e = ImageDraw.Draw(g)
            e.text((44, 52), names[r], font=f, fill=c, anchor="mm"); pip(e, s, 44, 116, 25)
            g.alpha_composite(g.rotate(180)); im.paste(g, (int(x0), int(y0)), g)
            mx, my = x0 + CW * q / 2, y0 + CH * q / 2
            if r < 9:                                                   # oczka w dwóch rzędach i na środku
                n = r + 2; side = n // 2 if n not in (2, 3) else 0; mid = n - 2 * side
                cols = [(-.0, i) for i in range(mid)] + [(k, i) for k in (-1, 1) for i in range(side)]
                for k, i in cols:
                    m = mid if k == 0 else side; span = 118 if m > 1 else 0; h = (-span + 2 * span * i / (m - 1)) if m > 1 else (0 if n % 2 or side == 0 else 0)
                    if k == 0 and side and m == 2:
                        h = (-60, 60)[i]
                    pip(d, s, mx + k * 42, my + h, 24)
            elif r == 12:
                pip(d, s, mx, my, 88)
            else:                                                       # figury: walet w kasku, dama w lokówkach, król w koronie z młotków
                skin = (244, 190, 150); d.rounded_rectangle([mx - 66, my - 118, mx + 66, my + 118], 18, fill=((198, 214, 226), (244, 206, 214), (248, 222, 150))[r - 9], outline=c, width=5)
                d.rounded_rectangle([mx - 50, my + 40, mx + 50, my + 116], 22, fill=c, outline=INK, width=5); d.ellipse([mx - 38, my - 44, mx + 38, my + 50], fill=skin, outline=INK, width=5)
                for k in (-1, 1):
                    d.ellipse([mx + k * 14 - 5, my - 8, mx + k * 14 + 5, my + 4], fill=INK)
                if r == 9:
                    kask(d, mx, my - 36, 104, (250, 196, 44), 5); d.rounded_rectangle([mx - 24, my + 14, mx + 24, my + 26], 6, fill=(62, 34, 30))
                elif r == 10:
                    for k in range(5):
                        a = math.radians(200 + k * 35); d.ellipse([mx + 44 * math.cos(a) - 17, my - 6 + 44 * math.sin(a) - 17, mx + 44 * math.cos(a) + 17, my - 6 + 44 * math.sin(a) + 17], fill=(226, 120, 160), outline=INK, width=4)
                    d.arc([mx - 14, my + 8, mx + 14, my + 28], 20, 160, fill=(190, 40, 60), width=6)
                else:
                    d.polygon([(mx - 44, my - 32), (mx - 50, my - 84), (mx - 22, my - 58), (mx, my - 96), (mx + 22, my - 58), (mx + 50, my - 84), (mx + 44, my - 32)], fill=(250, 200, 60), outline=INK, width=5)
                    d.chord([mx - 34, my - 4, mx + 34, my + 56], 10, 170, fill=(150, 146, 156), outline=INK, width=4); d.arc([mx - 14, my + 10, mx + 14, my + 26], 10, 170, fill=INK, width=4)
                pip(d, s, mx + 44, my - 94 if r != 11 else my + 94, 15)
    return im


def pole(m):
    """Pole na ladzie koła: kolor i mnożnik."""
    def draw():
        W, H = 540, 680; c = WHEEL_COL[m]; im = Image.new("RGB", (W, H), c); rays(im, W / 2, H * .38, 18, tuple(min(255, int(v * 1.14 + 6)) for v in c), 700); d = ImageDraw.Draw(im)
        title(im, (W / 2, H * .30), "x%d" % m, "gruby", 230, (255, 255, 244), (255, 226, 150), 470, 14, tuple(int(v * .5) for v in c)); d = ImageDraw.Draw(im)
        d.ellipse([W / 2 - 120, H * .56, W / 2 + 120, H * .56 + 240], outline=CREAM, width=9); d.ellipse([W / 2 - 98, H * .56 + 22, W / 2 + 98, H * .56 + 218], outline=CREAM, width=4)
        d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=16); d.rectangle([22, 22, W - 23, H - 23], outline=CREAM, width=6)
        return im
    return draw


ALL = {f"kolo_pole_{m}": pole(m) for m in (2, 3, 8, 24, 48)} | {f.__name__: f for f in (beben, bandyta_szyld, bandyta_tabela, kolo, ruletka_stol, ruletka_kolo, karty)}


def register(fn):
    ALL[fn.__name__] = fn
    return fn


if __name__ == "__main__":
    import kasyno_b                                                     # reszta obrazków (Zsyp, Winda, piwnica, salon)
    ALL.update(kasyno_b.ALL)
    OUT.mkdir(parents=True, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        im = ALL[n](); im = im.quantize(200, Image.FASTOCTREE) if im.mode == "RGBA" else im; im.save(OUT / f"{n}.png", optimize=True); print(n, im.size)
