"""Druga część obrazków kasyna: Gonitwa mebli, Zsyp, Winda Zenona, piwnica i salon; uruchamia ją kasyno.py."""
import math

import numpy as np
from PIL import Image, ImageDraw

from kasyno import BLACK, FELT, karton, kaczka, pip, suknem
from minigry import COL, sofa
from posters import CREAM, GREEN, INK, NAVY, ORANGE, PINK, RED, TEAL, YEL, dots, font, noise, rays, title, word

ALL = {}


def pic(fn):
    ALL[fn.__name__] = fn
    return fn


def many(name, keys):
    def wrap(fn):
        for k in keys:
            ALL[f"{name}_{k}"] = (lambda k=k: fn(k))
        return fn
    return wrap


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


def frame(im, w=14, ink=INK):
    ImageDraw.Draw(im).rectangle([0, 0, im.width - 1, im.height - 1], outline=ink, width=w)
    return im


# --- meble z przodu ----------------------------------------------------------------------------------------

def mebel(d, k, x, y, w, line=7):
    """0 kanapa, 1 fotel, 2 lodówka, 3 pianino, 4 szafa; (x, y) = środek podstawy."""
    b = lambda x0, y0, x1, y1, c, r=.04: d.rounded_rectangle([x + x0 * w, y - y1 * w, x + x1 * w, y - y0 * w], r * w, fill=c, outline=INK, width=line)
    if k == 0:
        sofa(d, x, y, w, COL[0], line)
    elif k == 1:
        c = (232, 160, 60); b(-.30, .20, .30, .92, shade(c, .8), .16); b(-.22, .28, .22, .84, c, .12); b(-.24, .12, .24, .38, shade(c, 1.12), .08)
        for s in (-1, 1):
            b(min(s * .40, s * .22), .06, max(s * .40, s * .22), .52, c, .09); b(min(s * .34, s * .26), -.02, max(s * .34, s * .26), .06, (92, 58, 40), .01)
    elif k == 2:
        c = (120, 196, 190); b(-.28, .0, .28, 1.05, c, .10); d.line([(x - .28 * w, y - .70 * w), (x + .28 * w, y - .70 * w)], fill=INK, width=line); b(.14, .38, .20, .62, CREAM, .02); b(.14, .78, .20, .92, CREAM, .02); b(-.18, .86, .02, .92, shade(c, 1.2), .02)
    elif k == 3:
        c = (104, 58, 46); b(-.44, .0, .44, .84, c, .03); b(-.40, .52, .40, .78, shade(c, 1.25), .03); b(-.48, .34, .48, .46, CREAM, .02)
        for i in range(11):
            if i % 4 != 3:
                b(-.42 + i * .08, .39, -.38 + i * .08, .46, INK, .005)
        b(-.48, .28, .48, .35, shade(c, .8), .02)
    else:
        c = (170, 112, 66); b(-.38, .02, .38, 1.06, c, .03); b(-.42, 1.02, .42, 1.12, shade(c, .8), .03)
        for s in (-1, 1):
            b(min(s * .02, s * .34), .08, max(s * .02, s * .34), .98, shade(c, 1.15), .02); d.ellipse([x + s * .06 * w - 7, y - .54 * w - 7, x + s * .06 * w + 7, y - .54 * w + 7], fill=(240, 190, 70), outline=INK, width=3)


RACE = ((0, "KANAPA", "x2.4", (206, 74, 62)), (1, "FOTEL", "x4", (232, 160, 60)), (2, "FRIDGE", "x6", (72, 156, 160)), (3, "PIANO", "x8", (128, 88, 160)), (4, "WARDROBE", "x12", (86, 146, 84)))


@many("gonitwa_pole", range(5))
def gonitwa_pole(i):
    k, name, pay, c = RACE[i]; name = ("COUCH", "ARMCHAIR", "FRIDGE", "PIANO", "WARDROBE")[i]
    W, H = 640, 520; im = Image.new("RGB", (W, H), c); rays(im, W * .32, H * .55, 18, shade(c, 1.14), 800); d = ImageDraw.Draw(im)
    mebel(d, k, W * .27, H * .80, 250 if k else 270, 8); d.ellipse([W * .56, H * .40, W * .56 + 250, H * .40 + 250], outline=CREAM, width=9); d.ellipse([W * .56 + 22, H * .40 + 22, W * .56 + 228, H * .40 + 228], outline=CREAM, width=4)
    word(im, (W / 2, 62), name, "gruby", 84, CREAM, W - 60, stroke=8, shadow=INK, off=(3, 6)); word(im, (W * .56 + 125, H * .40 + 125), pay, "gruby", 92, YEL, 190, stroke=8)
    return frame(im)


@pic
def gonitwa_szyld():
    W, H = 1800, 360; im = Image.new("RGB", (W, H), (34, 92, 84)); rays(im, W / 2, H * 1.2, 30, (44, 112, 100)); dots(im, (0, 0, W, H), (240, 190, 70), 26, "down", .35)
    title(im, (W / 2, H * .47), "THE GRAND COUCHIONAL", "gruby", 190, (255, 246, 190), (246, 176, 50), 1560, 14, (20, 50, 50)); d = ImageDraw.Draw(im)
    for s in (-1, 1):
        sofa(d, W / 2 + s * 800, H - 60, 160, COL[0 if s < 0 else 1], 7)
    return frame(im, 16)


@pic
def gonitwa_tor():
    """Darń z pięcioma torami; start z lewej, meta z prawej."""
    W, H = 2048, 768; n = noise(3, 9, W, H)[..., None]; a = np.zeros((H, W, 3)); yy = np.arange(H)[:, None, None]; lane = (yy * 5 // H) % 2
    a[:] = np.where(lane == 0, (104, 160, 72), (92, 146, 64)); a = a * (1 + .07 * n); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im)
    for i in range(1, 5):
        d.rectangle([0, i * H / 5 - 4, W, i * H / 5 + 4], fill=(240, 238, 220))
    x0, x1 = int(W * .075), int(W * .925); d.rectangle([x0 - 8, 0, x0 + 8, H], fill=(250, 248, 236)); q = H / 20
    for i in range(20):
        for k in range(3):
            d.rectangle([x1 + k * q, i * q, x1 + (k + 1) * q, (i + 1) * q], fill=(250, 248, 236) if (i + k) % 2 else (34, 32, 42))
    for i in range(5):
        word(im, (x0 - 74, (i + .5) * H / 5), str(5 - i), "gruby", 88, CREAM, stroke=6)                      # szafa (5) biegnie z tyłu, żeby nikogo nie zasłaniać
    return im


# --- zsyp --------------------------------------------------------------------------------------------------

CHUTE = (24, 8, 3, 1.5, 1.1, .7, .5, .7, 1.1, 1.5, 3, 8, 24)


@pic
def zsyp_tlo():
    """Ściana bloku za kołkami: 1,24 x 1,62 m; na dole kolorowe kosze (13 pól po 0,092 m)."""
    k = 1000; W, H = 1240, 1620; im = Image.new("RGB", (W, H), (92, 104, 132)); a = np.asarray(im, float) * (1 + .035 * noise(5, 4, W, H)[..., None]); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im)
    for y in range(0, H, 270):
        d.rectangle([0, y, W, y + 12], fill=(72, 82, 108))
    for x in range(0, W, 310):
        d.rectangle([x, 0, x + 8, H], fill=(80, 92, 118))
    r = np.random.default_rng(8)
    for j in range(5):
        for i in range(4):
            x, y = 62 + i * 310, 56 + j * 270; lit = r.random() < .55; c = (250, 214, 120) if lit else (56, 70, 104)
            d.rounded_rectangle([x, y, x + 190, y + 160], 10, fill=(246, 240, 226), outline=(52, 58, 80), width=6); d.rectangle([x + 16, y + 16, x + 174, y + 144], fill=c); d.rectangle([x + 90, y + 16, x + 100, y + 144], fill=(246, 240, 226))
            what = int(r.integers(0, 5))
            if lit and what == 0:                                       # babcia w oknie
                d.ellipse([x + 32, y + 62, x + 82, y + 112], fill=(150, 146, 156)); d.ellipse([x + 38, y + 72, x + 76, y + 114], fill=(240, 196, 164)); d.rectangle([x + 28, y + 112, x + 86, y + 144], fill=(150, 70, 90))
            elif lit and what == 1:                                     # kot
                d.ellipse([x + 116, y + 100, x + 162, y + 144], fill=(56, 50, 60)); d.ellipse([x + 122, y + 78, x + 156, y + 108], fill=(56, 50, 60)); d.polygon([(x + 124, y + 88), (x + 128, y + 66), (x + 138, y + 80)], fill=(56, 50, 60)); d.polygon([(x + 154, y + 88), (x + 150, y + 66), (x + 140, y + 80)], fill=(56, 50, 60))
            elif what == 2:                                             # pranie
                d.line([(x - 10, y + 176), (x + 200, y + 182)], fill=(90, 74, 66), width=4)
                for q, cc in ((10, (206, 74, 62)), (66, (246, 240, 226)), (120, (72, 130, 190))):
                    d.polygon([(x + q, y + 178), (x + q + 44, y + 180), (x + q + 40, y + 232), (x + q + 4, y + 230)], fill=cc, outline=(90, 74, 66))
    col = {24: (196, 62, 110), 8: (232, 118, 52), 3: (76, 134, 206), 1.5: (86, 158, 92), 1.1: (120, 176, 96), .7: (150, 146, 150), .5: (112, 106, 118)}
    x0 = (W - 13 * 92) / 2
    for i, m in enumerate(CHUTE):
        x = x0 + i * 92; d.rectangle([x, H - 300, x + 92, H], fill=col[m], outline=INK, width=6); s = "x%g" % m; word(im, (x + 46, H - 96), s, "gruby", 44 if len(s) < 4 else 34, CREAM, 82, stroke=5)
    return im


@pic
def zsyp_szyld():
    W, H = 1240, 280; im = Image.new("RGB", (W, H), (52, 78, 128)); rays(im, W / 2, H * 1.3, 26, (64, 96, 152)); title(im, (W / 2, H * .42), "THE CHUTE", "gruby", 190, (255, 246, 190), (246, 176, 50), 1000, 14, (24, 36, 70)); word(im, (W / 2, H * .84), "PLEASE THROW FURNITURE RESPONSIBLY", "wysoki", 46, CREAM, 1050)
    return frame(im)


# --- winda -------------------------------------------------------------------------------------------------

@pic
def winda_szyb():
    """Ściana szybu, powtarza się w pionie: 1,9 x 2,6 m na piętro."""
    W, H = 1024, 1400; rng = np.random.default_rng(6); im = Image.new("RGB", (W, H), (104, 78, 76)); d = ImageDraw.Draw(im); bh, bw = 56, 128
    for j in range(H // bh):
        for i in range(-1, W // bw + 1):
            c = shade((160, 92, 74), rng.uniform(.82, 1.1)); x = i * bw + (bw // 2 if j % 2 else 0); d.rounded_rectangle([x + 3, j * bh + 3, x + bw - 3, (j + 1) * bh - 3], 6, fill=c)
    for x in (120, 172, 850):                                           # rury
        d.rectangle([x, 0, x + 34, H], fill=(120, 130, 142)); d.rectangle([x + 6, 0, x + 12, H], fill=(170, 180, 190)); d.rectangle([x - 6, 560, x + 40, 600], fill=(86, 92, 104)); d.line([(x, 0), (x, H)], fill=INK, width=4); d.line([(x + 34, 0), (x + 34, H)], fill=INK, width=4)
    d.rectangle([0, H - 150, W, H], fill=(150, 146, 150)); d.rectangle([0, H - 150, W, H - 138], fill=(190, 186, 188)); d.rectangle([0, H - 12, W, H], fill=(104, 100, 108))
    for i in range(0, W, 90):
        d.polygon([(i, H - 40), (i + 45, H - 40), (i + 20, H - 12), (i - 25, H - 12)], fill=YEL)
    word(im, (520, 330), "ZENON WAS HERE", "pedzel", 92, (250, 232, 180), 560, rot=7); word(im, (530, 440), "since 2011", "pedzel", 66, (250, 232, 180), 400, rot=5)
    d.rounded_rectangle([340, 760, 700, 1080], 14, fill=(250, 200, 60), outline=INK, width=9); d.polygon([(520, 800), (610, 960), (430, 960)], fill=INK); d.polygon([(520, 838), (582, 944), (458, 944)], fill=(250, 200, 60)); word(im, (520, 908), "!", "gruby", 90, INK); word(im, (520, 1016), "DON'T LOOK DOWN", "wysoki", 52, INK, 330)
    return im


@pic
def winda_szyld():
    W, H = 1500, 260; im = Image.new("RGB", (W, H), (120, 30, 42)); rays(im, W / 2, H * 1.3, 28, (150, 42, 48)); title(im, (W / 2, H * .50), "GOING UP. PROBABLY.", "gruby", 150, (255, 246, 190), (246, 176, 50), 1330, 13, (70, 14, 26))
    return frame(im)


# --- piwnica: kości ----------------------------------------------------------------------------------------

@pic
def kosci_mur():
    """Mur za kośćmi, 2,4 x 1,5 m: cegła i sprej."""
    W, H = 1536, 960; rng = np.random.default_rng(12); im = Image.new("RGB", (W, H), (92, 66, 62)); d = ImageDraw.Draw(im); bh, bw = 48, 112
    for j in range(H // bh):
        for i in range(-1, W // bw + 1):
            c = shade((158, 84, 66), rng.uniform(.80, 1.12)); x = i * bw + (bw // 2 if j % 2 else 0); d.rounded_rectangle([x + 3, j * bh + 3, x + bw - 3, (j + 1) * bh - 3], 6, fill=c)
    word(im, (W * .50, 250), "LUCKY SEVEN", "komiks", 230, (250, 214, 70), 1120, rot=4, stroke=14, ink=(64, 30, 90), shadow=(210, 60, 120), off=(12, 14)); word(im, (W * .22, 560), "NO COPS", "pedzel", 110, (120, 220, 210), 420, rot=-7); word(im, (W * .78, 590), "mom said no", "pedzel", 90, (250, 240, 220), 430, rot=6)
    d = ImageDraw.Draw(im)
    for x, y, r, a in ((640, 640, 74, 12), (830, 660, 74, -18)):          # dwie kostki od szablonu
        q = Image.new("RGBA", (260, 260), (0, 0, 0, 0)); e = ImageDraw.Draw(q); e.rounded_rectangle([56, 56, 204, 204], 26, fill=(250, 244, 230, 255), outline=INK + (255,), width=9)
        for u, v in (((95, 95), (165, 165), (130, 130)) if a > 0 else ((95, 95), (165, 165), (95, 165), (165, 95))):
            e.ellipse([u - 13, v - 13, u + 13, v + 13], fill=(200, 48, 48, 255))
        q = q.rotate(a, Image.BICUBIC); im.paste(q, (x - 130, y - 130), q)
    return im


@pic
def kosci_mata():
    """Rozłożony karton z polem na zakłady, 1,9 x 1,3 m."""
    W, H = 1520, 1040; im = Image.new("RGB", (W, H), (196, 148, 96)); a = np.asarray(im, float) * (1 + .05 * noise(9, 5, W, H)[..., None] + .05 * noise(10, 160, W, H)[..., None]); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im)
    for x in (W // 3, 2 * W // 3):
        d.line([(x, 0), (x, H)], fill=(160, 114, 70), width=6)
    for y in range(8, H, 18):
        d.line([(0, y), (W, y)], fill=(188, 140, 90), width=1)
    d.rounded_rectangle([W * .5 - 330, H - 300, W * .5 + 330, H - 60], 40, outline=(60, 40, 40), width=10); word(im, (W * .5, H - 180), "WIN  x2", "marker", 130, (170, 40, 44), 560); word(im, (W * .16, H - 130), "7 or 11: yay", "marker", 58, (60, 40, 40), 380, rot=3); word(im, (W * .84, H - 130), "2, 3, 12: nay", "marker", 58, (60, 40, 40), 380, rot=-3)
    d.rectangle([W * .62, 60, W * .80, 200], outline=(60, 40, 40), width=8); word(im, (W * .71, 130), "THIS SIDE UP", "label", 34, (60, 40, 40), 240)
    return im


# --- kubki -------------------------------------------------------------------------------------------------

@pic
def kubki_szyld():
    W, H = 900, 620; im = Image.new("RGB", (W, H), (200, 152, 100)); a = np.asarray(im, float) * (1 + .05 * noise(19, 5, W, H)[..., None]); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im)
    word(im, (W / 2, 120), "FIND THE NOSE", "marker", 118, (170, 40, 44), 820, rot=2); word(im, (W / 2, 250), "WIN x2", "marker", 120, (50, 36, 40), 600, rot=-2); word(im, (W / 2, 385), "catch me cheating: x3", "marker", 66, (50, 36, 40), 760, rot=1); word(im, (W / 2, 505), "(you won't. i never cheat.)", "marker", 50, (90, 66, 56), 760, rot=-1)
    d.rectangle([0, 0, W - 1, H - 1], outline=(150, 106, 64), width=12)
    return im


# --- kartony -----------------------------------------------------------------------------------------------

@pic
def kartony_szyld():
    W, H = 1300, 330; im = Image.new("RGB", (W, H), (250, 196, 50))
    d = ImageDraw.Draw(im)
    for i in range(-4, 40):
        d.polygon([(i * 70, 0), (i * 70 + 35, 0), (i * 70 + 5, 40), (i * 70 - 30, 40)], fill=INK); d.polygon([(i * 70, H - 40), (i * 70 + 35, H - 40), (i * 70 + 5, H), (i * 70 - 30, H)], fill=INK)
    word(im, (W / 2, H * .42), "FRAGILE EGO INSIDE", "gruby", 118, INK, 1120); word(im, (W / 2, H * .72), "25 boxes. Some of them hate you.", "wysoki", 58, (150, 40, 40), 1100)
    return frame(im, 12)


@pic
def kartony_gora():
    """Wierzch małego kartonu: taśma i naklejka."""
    S = 320; im = Image.new("RGB", (S, S), (204, 150, 92)); a = np.asarray(im, float) * (1 + .05 * noise(29, 4, S, S)[..., None]); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im)
    d.line([(S / 2, 0), (S / 2, S)], fill=(140, 96, 54), width=5); d.rectangle([S / 2 - 34, 0, S / 2 + 34, S], fill=(236, 214, 160)); d.rectangle([S / 2 - 34, 0, S / 2 - 30, S], fill=(214, 190, 136)); d.rectangle([S / 2 + 30, 0, S / 2 + 34, S], fill=(214, 190, 136))
    word(im, (74, 250), "?", "gruby", 110, (150, 96, 56)); d.rectangle([222, 24, 300, 84], fill=CREAM, outline=INK, width=3)
    for i in range(9):
        d.rectangle([230 + i * 8, 34, 230 + i * 8 + (2 + i % 3), 62], fill=INK)
    d.rectangle([0, 0, S - 1, S - 1], outline=(150, 106, 62), width=8)
    return im


# --- czwarte -----------------------------------------------------------------------------------------------

@pic
def czwarte_tlo():
    """Przekrój kamienicy: osiem pięter po 0,235 m, 1,20 x 1,88 m; dół = parter."""
    k = 700; W, H = int(1.20 * k), int(1.88 * k); im = Image.new("RGB", (W, H), (60, 48, 60)); d = ImageDraw.Draw(im); fh = .235 * k
    walls = ((104, 134, 128), (176, 126, 96), (118, 112, 150), (170, 150, 96), (128, 98, 108), (92, 126, 156), (160, 112, 122), (190, 148, 80))
    for i in range(8):
        y1 = H - i * fh; y0 = y1 - fh; d.rectangle([0, y0, W, y1], fill=walls[i])
        for x in range(0, W, 42):
            d.line([(x, y0), (x, y1 - fh * .30)], fill=shade(walls[i], 1.10), width=12)
        d.rectangle([0, y1 - fh * .30, W, y1], fill=shade(walls[i], .72)); d.rectangle([0, y1 - fh * .32, W, y1 - fh * .29], fill=(226, 206, 170)); d.rectangle([0, y1 - 14, W, y1], fill=(120, 84, 58)); d.rectangle([0, y0, W, y0 + 7], fill=INK)
        word(im, (34, y0 + 42), str(i + 1), "gruby", 46, (255, 240, 200), stroke=4)
    return frame(im, 10)


@pic
def czwarte_szyld():
    W, H = 1200, 270; im = Image.new("RGB", (W, H), (70, 52, 100)); rays(im, W / 2, H * 1.3, 26, (88, 66, 124)); title(im, (W / 2, H * .42), "NO ELEVATOR", "gruby", 170, (255, 246, 190), (246, 176, 50), 1040, 13, (34, 24, 56)); word(im, (W / 2, H * .84), "MOTHER-IN-LAW BEHIND ONE OF THE DOORS", "wysoki", 46, CREAM, 1060)
    return frame(im)


@pic
def tesciowa():
    """Teściowa do pasa, wycięta: wyskakuje zza złych drzwi."""
    S = 768; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = S / 2; L = 11
    d.rounded_rectangle([c - 210, 480, c + 210, S + 60], 110, fill=(150, 56, 92), outline=INK, width=L)
    for x, y in ((-120, 590), (-30, 660), (60, 580), (130, 680), (-150, 700), (20, 740)):
        d.ellipse([c + x - 18, y - 18, c + x + 18, y + 18], fill=(240, 196, 90))
    d.ellipse([c - 74, 26, c + 74, 160], fill=(158, 152, 164), outline=INK, width=L); d.ellipse([c - 186, 96, c + 186, 440], fill=(158, 152, 164), outline=INK, width=L); d.ellipse([c - 150, 150, c + 150, 496], fill=(242, 196, 166), outline=INK, width=L)
    for s in (-1, 1):
        d.line([(c + s * 128, 222), (c + s * 32, 268)], fill=INK, width=22); d.ellipse([c + s * 72 - 56, 262, c + s * 72 + 56, 366], fill=(255, 255, 255), outline=(196, 40, 60), width=13); d.ellipse([c + s * 62 - 15, 302, c + s * 62 + 15, 334], fill=INK); d.ellipse([c + s * 158 - 14, 330, c + s * 158 + 14, 372], fill=(240, 200, 90), outline=INK, width=6)
        d.ellipse([c + s * 104 - 26, 384, c + s * 104 + 26, 420], fill=(232, 150, 140))
    d.line([(c - 18, 310), (c + 18, 310)], fill=(196, 40, 60), width=13); d.ellipse([c - 26, 344, c + 26, 398], fill=(232, 170, 146), outline=INK, width=8); d.chord([c - 72, 404, c + 72, 486], 180, 360, fill=(120, 24, 44), outline=INK, width=9)
    d.rounded_rectangle([c + 150, 400, c + 222, 600], 34, fill=(242, 196, 166), outline=INK, width=L); d.rounded_rectangle([c + 176, 250, c + 214, 430], 19, fill=(242, 196, 166), outline=INK, width=L)      # palec w górę
    word(im.convert("RGB"), (0, 0), " ", "gruby", 10, INK)
    return im.resize((512, 512), Image.LANCZOS)


# --- babcia ------------------------------------------------------------------------------------------------

@pic
def babcia_jezdnia():
    """Dziesięć pasów z góry: 3,2 x 5,6 m; dół obrazka = start."""
    W, H = 1024, 1792; im = Image.new("RGB", (W, H), (84, 84, 94)); a = np.asarray(im, float) * (1 + .06 * noise(33, 3, W, H)[..., None] + .05 * noise(34, 90, W, H)[..., None]); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im); lh = H / 10
    for i in range(1, 10):
        y = i * lh
        if i == 5:
            d.rectangle([0, y - 9, W, y - 3], fill=YEL); d.rectangle([0, y + 3, W, y + 9], fill=YEL)
        else:
            for x in range(20, W, 128):
                d.rectangle([x, y - 4, x + 70, y + 4], fill=(236, 232, 220))
    for i in range(10):                                                  # zebra na środku
        for k in range(2):
            y = i * lh + lh * (.14 + .44 * k); d.rounded_rectangle([W / 2 - 170, y, W / 2 + 170, y + lh * .27], 8, fill=(240, 236, 226))
        t = 10 - i; word(im, (92, (i + .5) * lh), "x%.2f" % (.97 / .85 ** t) if t < 10 else "x4.93", "gruby", 50, (250, 214, 90), 150, stroke=5)
    return im


@pic
def babcia_znak():
    S = 512; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = S / 2
    d.polygon([(c, 14), (S - 10, S - 50), (10, S - 50)], fill=(206, 44, 44), outline=INK); d.polygon([(c, 74), (S - 66, S - 82), (66, S - 82)], fill=(252, 214, 70)); k = INK
    d.ellipse([c - 24, 176, c + 22, 222], fill=k); d.ellipse([c - 42, 170, c - 12, 200], fill=k); d.polygon([(c - 22, 216), (c + 20, 216), (c + 40, 330), (c - 46, 330)], fill=k); d.line([(c - 20, 326), (c - 34, 396)], fill=k, width=16); d.line([(c + 16, 326), (c + 34, 396)], fill=k, width=16); d.line([(c + 8, 240), (c + 62, 288)], fill=k, width=13); d.line([(c + 62, 280), (c + 72, 398)], fill=k, width=9); d.rectangle([c - 78, 268, c - 42, 304], fill=k); d.line([(c - 18, 236), (c - 58, 272)], fill=k, width=12)
    return im


# --- lotto -------------------------------------------------------------------------------------------------

@pic
def lotto_kupon():
    """Pole typowania 5 x 4: 0,80 x 0,56 m; numer 1 w lewym górnym rogu."""
    W, H = 1200, 840; im = Image.new("RGB", (W, H), (252, 240, 210)); d = ImageDraw.Draw(im); d.rectangle([0, 0, W, 92], fill=(44, 128, 124)); word(im, (W / 2, 46), "PICK 1 TO 5", "gruby", 66, CREAM)
    cw, ch = W / 5, (H - 92) / 4
    for i in range(20):
        x, y = (i % 5 + .5) * cw, 92 + (i // 5 + .5) * ch; c = COL[(i * 3) % 7]; r = 74; d.ellipse([x - r, y - r, x + r, y + r], fill=c, outline=INK, width=8); d.ellipse([x - 48, y - 48, x + 48, y + 48], fill=CREAM); word(im, (x, y), str(i + 1), "gruby", 62, INK)
    return frame(im, 12)


@pic
def lotto_szyld():
    W, H = 1300, 280; im = Image.new("RGB", (W, H), (44, 128, 124)); rays(im, W / 2, H * 1.3, 26, (58, 150, 142)); title(im, (W / 2, H * .44), "MIX & MATCH LOTTO", "gruby", 150, (255, 246, 190), (246, 176, 50), 1140, 13, (16, 60, 60)); word(im, (W / 2, H * .85), "100% CONCRETE ODDS", "wysoki", 48, CREAM, 1000)
    return frame(im)
