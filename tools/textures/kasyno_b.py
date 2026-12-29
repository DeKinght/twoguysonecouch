"""Druga część obrazków kasyna: Gonitwa mebli, Zsyp, Winda Zenona, piwnica i salon; uruchamia ją kasyno.py."""
import math

import numpy as np
from PIL import Image, ImageDraw

from kasyno_styl import arr, board, bricks, drop, fig, gold_frame, gold_line, halo, img, mix, neon, shade, sparks, velvet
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
    name, pay, c, f = (("COUCH", "x2.4", (190, 34, 46), "kanapa"), ("ARMCHAIR", "x4", (226, 138, 36), "fotel"), ("FRIDGE", "x6", (34, 128, 150), "lodowka"), ("PIANO", "x8", (112, 62, 156), "pianino"), ("WARDROBE", "x12", (58, 132, 70), "szafa"))[i]
    W, H = 640, 520; im = velvet(W, H, c, mix(c, (255, 240, 200), .55), (.32, .6), 18, 90, .12, .45); a = fig(f, w=290) if i in (0, 3) else fig(f, h=310); im = drop(im, a, W * .29, H * .60, glow=(255, 200, 120))
    title(im, (W / 2, 82), name, "gruby", 84, (255, 250, 214), (247, 178, 52), 520, 9, shade(c, .36), stroke=7); x, y = W * .75, H * .62
    for q, w in ((116, 11), (92, 4)):
        im = gold_line(im, lambda d: d.ellipse([x - q, y - q, x + q, y + q], outline=255, width=w), 3, 4)
    title(im, (x, y), pay, "gruby", 100, (255, 255, 244), (255, 214, 120), 158, 9, shade(c, .36), stroke=7); return gold_frame(im, 20)


@pic
def gonitwa_szyld():
    return board(1800, 360, (20, 92, 80), "THE GRAND COUCHIONAL", None, .46, 120, 30, (("kanapa", .105, .54, .50, False), ("lodowka", .915, .50, .72, False)), .62, .48, 62, 22)


@pic
def gonitwa_tor():
    """Darń z pięcioma torami w kolorach pól na ladzie; start z lewej, meta z prawej."""
    W, H = 2048, 768; L = H / 5; yy, xx = np.mgrid[0:H, 0:W]; lane = np.minimum((yy / L).astype(int), 4); col = np.array(((58, 132, 70), (112, 62, 156), (34, 128, 150), (226, 138, 36), (190, 34, 46)), float)      # od góry: szafa, pianino, lodówka, fotel, kanapa
    a = np.where((((xx / 128).astype(int) + lane) % 2)[..., None] == 0, (118, 178, 78), (92, 150, 62)).astype(float)                      # skoszone w pasy
    blade = noise(3, 2, W, H) * .55 + noise(4, 14, W, H) * .45; a = a * (1 + .13 * blade[..., None])
    v = (yy % L) / L; edge = np.clip(np.abs(v - .5) * 2 - .62, 0, 1)[..., None] * 1.1; a = a * (1 - edge) + col[lane] * edge * .9 + a * edge * .1; im = img(a); d = ImageDraw.Draw(im)
    for i in range(1, 5):
        d.rectangle([0, i * L - 6, W, i * L + 6], fill=(36, 60, 34)); d.rectangle([0, i * L - 4, W, i * L + 4], fill=(252, 248, 230))
    x0, x1 = int(W * .075), int(W * .925); q = H / 20
    for i in range(5):                                                  # pole startowe w kolorze biegacza
        d.rectangle([0, i * L + 8, x0, (i + 1) * L - 8], fill=tuple(int(c) for c in col[i])); d.rectangle([x0 + 26, (i + .5) * L - 5, x0 + 90, (i + .5) * L + 5], fill=(252, 248, 230)); d.polygon([(x0 + 90, (i + .5) * L - 20), (x0 + 122, (i + .5) * L), (x0 + 90, (i + .5) * L + 20)], fill=(252, 248, 230))
    d.rectangle([x0 - 8, 0, x0 + 8, H], fill=(252, 250, 240))
    for i in range(20):
        for k in range(3):
            d.rectangle([x1 + k * q, i * q, x1 + (k + 1) * q, (i + 1) * q], fill=(252, 250, 240) if (i + k) % 2 else (34, 32, 42))
    for x in (x1 - 8, x1 + 3 * q + 2):
        d.rectangle([x, 0, x + 6, H], fill=(196, 40, 48))
    for i in range(5):
        word(im, (x0 - 74, (i + .5) * L), str(5 - i), "gruby", 104, CREAM, stroke=7)                      # szafa (5) biegnie z tyłu, żeby nikogo nie zasłaniać
    return im


# --- zsyp --------------------------------------------------------------------------------------------------

CHUTE = (24, 8, 3, 1.5, 1.1, .7, .5, .7, 1.1, 1.5, 3, 8, 24)


@pic
def zsyp_tlo():
    """Ściana bloku za kołkami: 1,24 x 1,62 m; na dole kolorowe kosze (13 pól po 0,092 m)."""
    k = 1000; W, H = 1240, 1620; im = bricks(W, H, 62, 30, (104, 116, 158), 5, 2); rng = np.random.default_rng(8); d = ImageDraw.Draw(im)
    for y in range(0, H, 270):                                          # gzymsy między piętrami
        d.rectangle([0, y, W, y + 20], fill=(206, 200, 208)); d.rectangle([0, y, W, y + 5], fill=(244, 240, 240)); d.rectangle([0, y + 20, W, y + 27], fill=(56, 62, 92))
    kinds = rng.permutation([0, 1, 2, 3, 4, 5, 6, 7, 0, 5, 3, 2, 6, 4, 7, 1, 5, 2, 6, 3])
    for j in range(5):
        for i in range(4):
            x, y, what = 62 + i * 310, 62 + j * 270, int(kinds[j * 4 + i]); lit = what not in (2, 6); im = halo(im, x + 95, y + 85, 170, 140, (255, 200, 110), .34) if lit else im; d = ImageDraw.Draw(im)
            d.rounded_rectangle([x - 6, y - 4, x + 198, y + 170], 10, fill=(40, 40, 64)); d.rounded_rectangle([x, y, x + 190, y + 160], 8, fill=(250, 244, 232)); gl = velvet(160, 130, (250, 190, 84) if lit else (44, 60, 112), (255, 244, 180) if lit else (96, 126, 190), (.5, .35), 0, 0, vig=1.0); im.paste(gl, (x + 15, y + 15)); d = ImageDraw.Draw(im); q = lambda *b: [x + 15 + b[0], y + 15 + b[1], x + 15 + b[2], y + 15 + b[3]]; dark = (92, 48, 60)
            if what in (0, 1, 3):                                       # Zenon, Teściowa albo fachowiec w oknie
                f = fig(("krol", "dama", "", "twarz")[what], h=112, line=3); f = f.crop((0, 0, f.width, min(f.height, 112))); im.paste(f.convert("RGB"), (int(x + 95 - f.width / 2), y + 145 - f.height), f.getchannel("A")); d = ImageDraw.Draw(im)
            elif what == 4:                                             # kaczka na parapecie
                f = fig("kaczka", h=92, line=3); im.paste(f.convert("RGB"), (int(x + 95 - f.width / 2), y + 145 - f.height), f.getchannel("A")); d = ImageDraw.Draw(im)
            elif what == 5:                                             # kot
                d.ellipse(q(56, 66, 108, 134), fill=(58, 50, 66)); d.ellipse(q(60, 38, 104, 80), fill=(58, 50, 66)); d.polygon([(x + 76, y + 66), (x + 80, y + 38), (x + 96, y + 58)], fill=(58, 50, 66)); d.polygon([(x + 118, y + 66), (x + 114, y + 38), (x + 98, y + 58)], fill=(58, 50, 66)); d.ellipse(q(69, 54, 78, 63), fill=(170, 240, 120)); d.ellipse(q(86, 54, 95, 63), fill=(170, 240, 120)); d.rectangle(q(0, 130, 160, 131), fill=dark)
            elif what == 7:                                             # lampa i kwiat
                d.polygon([(x + 60, y + 72), (x + 104, y + 72), (x + 94, y + 40), (x + 70, y + 40)], fill=(226, 84, 70)); d.rectangle([x + 80, y + 72, x + 84, y + 145], fill=dark); d.ellipse([x + 112, y + 88, x + 160, y + 132], fill=(70, 150, 84)); d.rectangle([x + 124, y + 126, x + 148, y + 145], fill=(206, 110, 66))
            for sx in (0, 1):                                           # zasłony
                c = ((206, 60, 74), (74, 140, 190), (120, 86, 170), (226, 150, 60))[(i + j) % 4]
                for t in range(3):
                    x2 = x + 15 + t * 11 if not sx else x + 175 - (t + 1) * 11; d.rectangle([x2, y + 15, x2 + 10, y + 145], fill=shade(c, (1.0, .82, 1.1)[t]))
            if not lit:
                d.polygon([(x + 60, y + 20), (x + 96, y + 20), (x + 66, y + 140), (x + 48, y + 140)], fill=(92, 118, 178))
            d.rectangle([x + 15, y + 15, x + 175, y + 21], fill=(120, 76, 60) if lit else (30, 36, 66)); d.rectangle([x - 10, y + 156, x + 200, y + 172], fill=(236, 230, 226), outline=(56, 62, 92), width=3)
            if (i * 3 + j) % 4 == 0:                                    # skrzynka z kwiatami
                d.rectangle([x + 20, y + 170, x + 170, y + 192], fill=(150, 86, 52), outline=INK, width=3)
                for t in range(9):
                    fx = x + 28 + t * 17; d.ellipse([fx - 9, y + 156, fx + 9, y + 174], fill=(74, 150, 80)); d.ellipse([fx - 5, y + 154 - t % 2 * 5, fx + 5, y + 164 - t % 2 * 5], fill=((240, 90, 110), (255, 214, 90), (250, 246, 240))[t % 3])
    col = {24: (226, 56, 120), 8: (246, 122, 44), 3: (64, 134, 226), 1.5: (62, 164, 88), 1.1: (112, 186, 82), .7: (150, 132, 172), .5: (112, 96, 140)}
    x0 = (W - 13 * 92) / 2
    for i, m in enumerate(CHUTE):
        x = x0 + i * 92; g = velvet(92, 300, shade(col[m], .92), mix(col[m], (255, 250, 220), .55), (.5, .30), vig=.5); im.paste(g, (int(x), H - 300)); d = ImageDraw.Draw(im); d.rectangle([x, H - 300, x + 92, H], outline=INK, width=5); d.line([(x + 8, H - 294), (x + 84, H - 294)], fill=(255, 226, 130), width=6)      # jasny kosz; liczby wiszą z przodu (chute_game.gd)
    return im


@pic
def zsyp_szyld():
    return board(1240, 280, (30, 62, 132), "THE CHUTE", "PLEASE THROW FURNITURE RESPONSIBLY", .54, 90, 26, (("fotel", .12, .52, .62, False), ("pianino", .88, .54, .56, True)), .56, .38, 0, 16)


# --- winda -------------------------------------------------------------------------------------------------

@pic
def winda_szyb():
    """Ściana szybu, powtarza się w pionie: 1,9 x 2,6 m na piętro."""
    W, H = 1024, 1400; im = bricks(W, H, 128, 56, (156, 84, 66), 6); d = ImageDraw.Draw(im)
    for x in (120, 172, 850):                                           # rury
        d.rectangle([x, 0, x + 34, H], fill=(120, 130, 142)); d.rectangle([x + 6, 0, x + 12, H], fill=(170, 180, 190)); d.rectangle([x - 6, 560, x + 40, 600], fill=(86, 92, 104)); d.line([(x, 0), (x, H)], fill=INK, width=4); d.line([(x + 34, 0), (x + 34, H)], fill=INK, width=4)
    d.rectangle([0, H - 150, W, H], fill=(150, 146, 150)); d.rectangle([0, H - 150, W, H - 138], fill=(190, 186, 188)); d.rectangle([0, H - 12, W, H], fill=(104, 100, 108))
    for i in range(0, W, 90):
        d.polygon([(i, H - 40), (i + 45, H - 40), (i + 20, H - 12), (i - 25, H - 12)], fill=YEL)
    word(im, (520, 330), "LENNY WAS HERE", "pedzel", 92, (250, 232, 180), 560, rot=7); word(im, (530, 440), "since 2011", "pedzel", 66, (250, 232, 180), 400, rot=5)
    d.rounded_rectangle([340, 760, 700, 1080], 14, fill=(250, 200, 60), outline=INK, width=9); d.polygon([(520, 800), (610, 960), (430, 960)], fill=INK); d.polygon([(520, 838), (582, 944), (458, 944)], fill=(250, 200, 60)); word(im, (520, 908), "!", "gruby", 90, INK); word(im, (520, 1016), "DON'T LOOK DOWN", "wysoki", 52, INK, 330)
    return im


@pic
def winda_szyld():
    return board(1500, 260, (138, 18, 34), "GOING UP. PROBABLY.", None, .52, 90, 28, (("zenon", .075, .55, .86, False), ("tesciowa", .925, .56, .84, False)), .70, .48, 54, 16)


# --- piwnica: kości ----------------------------------------------------------------------------------------

@pic
def kosci_mur():
    """Mur za kośćmi, 2,4 x 1,5 m: cegła, sprej i neony, które ją oświetlają."""
    W, H = 1536, 960; im = bricks(W, H, 128, 56, (164, 82, 62)); im = halo(im, W * .5, 250, 700, 260, (255, 150, 90), .22)
    word(im, (W * .50, 250), "LUCKY SEVEN", "komiks", 230, (250, 214, 70), 1120, rot=4, stroke=14, ink=(64, 30, 90), shadow=(210, 60, 120), off=(12, 14)); im = neon(im, (W * .20, 570), "NO COPS", "pedzel", 120, (60, 220, 230), 420, rot=-7); im = neon(im, (W * .80, 590), "mom said no", "pedzel", 100, (255, 90, 160), 430, rot=6)
    d = ImageDraw.Draw(im)
    for x, y, r, a in ((640, 640, 74, 12), (830, 660, 74, -18)):          # dwie kostki od szablonu
        q = Image.new("RGBA", (260, 260), (0, 0, 0, 0)); e = ImageDraw.Draw(q); e.rounded_rectangle([62, 68, 214, 216], 28, fill=(40, 16, 24, 110)); e.rounded_rectangle([56, 56, 204, 204], 26, fill=(206, 186, 170, 255), outline=INK + (255,), width=9); e.rounded_rectangle([65, 65, 192, 188], 20, fill=(255, 250, 238, 255))
        for u, v in (((95, 95), (165, 165), (130, 130)) if a > 0 else ((95, 95), (165, 165), (95, 165), (165, 95))):
            e.ellipse([u - 15, v - 15, u + 15, v + 15], fill=(140, 20, 34, 255)); e.ellipse([u - 13, v - 11, u + 13, v + 15], fill=(226, 48, 56, 255))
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
def kubki_sukno():
    """Sukno cwaniaka 1,24 x 0,48 m: złota lamówka i trzy kółka pod kubki (co 0,30 m, z = 0,02)."""
    W, H = 1488, 576; im = velvet(W, H, (24, 104, 78), (92, 190, 140), (.5, .5), 0, 120, .10, 0, .5); im = img(arr(im) * (1 + .09 * noise(21, 2, W, H)[..., None]))
    for i in range(3):
        x, y = W / 2 + (i - 1) * 360, H / 2 + 24
        for r, w in ((104, 9), (86, 3)):
            im = gold_line(im, lambda d: d.ellipse([x - r, y - r, x + r, y + r], outline=255, width=w), 2, 4)
    im = gold_line(im, lambda d: (d.rounded_rectangle([18, 18, W - 19, H - 19], 40, outline=255, width=9), d.rounded_rectangle([36, 36, W - 37, H - 37], 28, outline=255, width=3)), 2, 4)
    word(im, (W / 2, 78), "KEEP YOUR EYES ON THE NOSE", "wysoki", 44, (240, 214, 140), 760); return im


@pic
def kubki_szyld():
    W, H = 900, 620; im = Image.new("RGB", (W, H), (200, 152, 100)); a = np.asarray(im, float) * (1 + .05 * noise(19, 5, W, H)[..., None]); im = Image.fromarray(a.clip(0, 255).astype("u1")); d = ImageDraw.Draw(im)
    word(im, (W / 2, 120), "FIND THE NOSE", "marker", 118, (170, 40, 44), 820, rot=2); word(im, (W / 2, 250), "WIN x2", "marker", 120, (50, 36, 40), 600, rot=-2); word(im, (W / 2, 385), "catch me cheating: x3", "marker", 66, (50, 36, 40), 760, rot=1); word(im, (W / 2, 505), "(you won't. i never cheat.)", "marker", 50, (90, 66, 56), 760, rot=-1)
    d.rectangle([0, 0, W - 1, H - 1], outline=(150, 106, 64), width=12)
    return im


# --- kartony -----------------------------------------------------------------------------------------------

@pic
def kartony_szyld():
    return board(1300, 330, (196, 92, 22), "FRAGILE EGO INSIDE", "25 BOXES. SOME OF THEM HATE YOU.", .44, 100, 28, (("karton", .10, .53, .62, False), ("karton", .90, .53, .62, True)), .62, .40, 0, 18)


@pic
def kartony_mata():
    """Mata pod kartonami 1 x 1 m: granatowy welur i 25 pól co 0,19 m."""
    S = 1000; im = velvet(S, S, (36, 58, 118), (120, 160, 230), (.5, .5), 0, 95, .10, 0, .5)

    def cells(d):
        for i in range(25):
            x, y = 500 + (i % 5 - 2) * 190, 500 + (i // 5 - 2) * 190; d.rounded_rectangle([x - 88, y - 88, x + 88, y + 88], 14, outline=255, width=5)
        d.rectangle([8, 8, S - 9, S - 9], outline=255, width=10)
    return gold_line(im, cells, 2, 4)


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
    """Przekrój kamienicy: osiem pięter po 0,235 m, 1,20 x 1,88 m; dół = parter. Tapeta we wzór, boazeria, kinkiety i obrazki."""
    k = 1000; W, H = int(1.20 * k), int(1.88 * k); im = Image.new("RGB", (W, H), INK); fh = .235 * k; low = int(fh * .30)
    walls = ((64, 134, 118), (206, 120, 74), (112, 98, 178), (192, 160, 70), (158, 82, 112), (62, 122, 178), (184, 92, 116), (214, 150, 62)); pics = ("krol", "kaczka", "dama", "kanapa", "twarz", "paczek", "zenon", "fotel")
    for i in range(8):
        y1 = int(H - i * fh); y0 = int(y1 - fh); h = y1 - y0; w = walls[i]; im.paste(velvet(W, h, w, mix(w, (255, 246, 214), .6), (.5, .3), 0, 58, .34, 0, .35), (0, y0))
        for x in range(0, W + 1, 300):                                    # kinkiety między drzwiami
            part = im.crop((0, y0, W, y1)); im.paste(halo(part, x, h * .36, 110, 90, (255, 214, 130), .55), (0, y0))
        d = ImageDraw.Draw(im)
        for x in range(0, W + 1, 300):
            d.polygon([(x - 13, y0 + 76), (x + 13, y0 + 76), (x + 8, y0 + 100), (x - 8, y0 + 100)], fill=(255, 240, 190), outline=INK); d.rectangle([x - 3, y0 + 100, x + 3, y0 + 112], fill=(196, 140, 60))
        wood = shade(w, .50); d.rectangle([0, y1 - low, W, y1], fill=wood)
        for x in range(10, W, 74):
            d.rounded_rectangle([x, y1 - low + 14, x + 58, y1 - 20], 5, fill=shade(w, .62), outline=shade(w, .36), width=3); d.line([(x + 5, y1 - low + 18), (x + 53, y1 - low + 18)], fill=shade(w, .86), width=2)
        d.rectangle([0, y1 - low - 5, W, y1 - low + 5], fill=(240, 222, 184)); d.rectangle([0, y1 - low + 5, W, y1 - low + 8], fill=shade(w, .34)); d.rectangle([0, y1 - 13, W, y1], fill=(128, 84, 54)); d.rectangle([0, y1 - 13, W, y1 - 10], fill=(190, 134, 86))
        a = arr(im.crop((0, y0, W, y0 + 40))); im.paste(img(a * np.linspace(.45, 1, 40)[:, None, None]), (0, y0)); d = ImageDraw.Draw(im); d.rectangle([0, y0, W, y0 + 8], fill=INK)      # cień pod stropem
        d.ellipse([18, y0 + 24, 84, y0 + 90], fill=(176, 28, 48), outline=(244, 200, 96), width=6); word(im, (51, y0 + 56), str(i + 1), "gruby", 46, (255, 244, 210), stroke=3)
        x = W - 74; f = velvet(84, 100, mix(w, (255, 240, 210), .7), (255, 250, 230), n=12, ray=.5); g = fig(pics[i], h=74, line=3) if i not in (3, 5) else fig(pics[i], w=70, line=3); g = g.crop((max(0, (g.width - 76) // 2), 0, min(g.width, (g.width + 76) // 2), g.height)); f.paste(g.convert("RGB"), ((84 - g.width) // 2, (106 - g.height) // 2), g.getchannel("A")); im.paste(f, (x - 42, y0 + 34)); d.rectangle([x - 45, y0 + 31, x + 45, y0 + 137], outline=(110, 62, 26), width=8); d.rectangle([x - 43, y0 + 33, x + 43, y0 + 135], outline=(242, 194, 92), width=4)
    return frame(im, 10)


@pic
def czwarte_szyld():
    return board(1200, 270, (76, 44, 122), "NO ELEVATOR", "MOTHER-IN-LAW BEHIND ONE OF THE DOORS", .52, 84, 26, (("tesciowa", .105, .55, .84, False), ("lodowka", .905, .52, .74, False)), .62, .38, 0, 16)


@pic
def tesciowa():
    """Teściowa do pasa, wycięta: wyskakuje zza złych drzwi."""
    S = 512; a = fig("tesciowa", h=500); a = a.resize((int(a.width * min(1, 500 / a.width)), int(a.height * min(1, 500 / a.width))), Image.LANCZOS); im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); im.paste(a, ((S - a.width) // 2, S - a.height), a); return im


# --- ulica -------------------------------------------------------------------------------------------------

@pic
def ulica_jezdnia():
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
def ulica_znak():
    S = 512; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = S / 2
    d.polygon([(c, 14), (S - 10, S - 50), (10, S - 50)], fill=(206, 44, 44), outline=INK); d.polygon([(c, 74), (S - 66, S - 82), (66, S - 82)], fill=(252, 214, 70)); k = INK
    limb = lambda pts, w: (d.line(pts, fill=k, width=w, joint="curve"), [d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=k) for x, y in pts])
    d.ellipse([c - 14, 168, c + 34, 216], fill=k); d.pieslice([c - 22, 150, c + 42, 214], 180, 360, fill=k); d.rounded_rectangle([c - 32, 178, c + 54, 188], 5, fill=k)      # pieszy w kasku, w biegu
    limb([(c + 4, 238), (c - 12, 306)], 46); limb([(c - 10, 312), (c + 36, 342), (c + 24, 396)], 22); limb([(c - 14, 312), (c - 34, 356), (c - 80, 382)], 22)
    limb([(c + 6, 238), (c + 46, 274), (c + 80, 256)], 16); limb([(c - 2, 238), (c - 46, 256), (c - 54, 300)], 16)
    return im


# --- lotto -------------------------------------------------------------------------------------------------

@pic
def lotto_kupon():
    """Pole typowania 5 x 4: 0,80 x 0,56 m; numer 1 w lewym górnym rogu. Kule jak w betoniarce: cień, blask i jasne kółko z liczbą."""
    W, H = 1200, 840; cw, ch = W / 5, (H - 92) / 4; im = velvet(W, H, (250, 232, 190), (255, 250, 226), (.5, .55), 0, 96, .35, 0, .35)
    yy, xx = np.mgrid[0:H, 0:W]
    for i in range(20):
        x, y = (i % 5 + .5) * cw, 92 + (i // 5 + .5) * ch; c = np.array(COL[(i * 3) % 7], float); r = 78; a = arr(im); q = np.hypot(xx - x, yy - y); s = np.clip(1 - np.hypot(xx - x - 5, yy - y - 13) / (r + 14), 0, 1)[..., None] ** .5 * .45; a = a * (1 - s) + np.array((70, 40, 30)) * s
        ball = np.clip(r - q, 0, 1)[..., None]; light = np.clip(1.25 - np.hypot(xx - x + 26, yy - y + 30) / 96, .42, 1.25)[..., None]; shine = np.exp(-(((xx - x + 34) / 20) ** 2 + ((yy - y + 44) / 11) ** 2))[..., None] * .85
        a = a * (1 - ball) + (c * light * (1 - shine) + 255 * shine) * ball; im = img(a); d = ImageDraw.Draw(im); d.ellipse([x - r, y - r, x + r, y + r], outline=INK, width=6); d.ellipse([x - 46, y - 40, x + 46, y + 52], fill=(255, 250, 232), outline=shade(tuple(int(v) for v in c), .6), width=4); word(im, (x, y + 6), str(i + 1), "gruby", 62, INK)
    im.paste(velvet(W, 92, (30, 118, 112), (120, 214, 190), (.5, .5), 26, 0, ray=.35), (0, 0)); ImageDraw.Draw(im).rectangle([0, 88, W, 94], fill=(240, 190, 86)); title(im, (W / 2, 48), "PICK 1 TO 5", "gruby", 66, (255, 250, 214), (247, 178, 52), 700, 7, (10, 56, 54), stroke=5)
    return gold_frame(im, 13, corner=False)


@pic
def lotto_szyld():
    return board(1300, 280, (20, 112, 112), "MIX & MATCH LOTTO", "100% CONCRETE ODDS", .50, 90, 26, (("kask", .085, .52, .50, False), ("kaczka", .925, .52, .66, False)), .66, .38, 0, 16)

@pic
def ulica_szyld():
    return board(1660, 200, (26, 44, 104), "CROSS THE ROAD", None, .60, 80, 26, (("kask", .085, .52, .56, False), ("kask", .915, .52, .56, True)), .70, .47, 0, 13)


# --- salon kart --------------------------------------------------------------------------------------------

from kasyno import ROUGE, suknem  # noqa: E402


def owal(im, a=.72, b=.82, w=10):
    """Przycina sukno do owalu stołu i daje złotą lamówkę."""
    W, H = im.size; P = lambda k: [(W / 2 + (W / 2 - 14) * k * abs(math.cos(t)) ** a * np.sign(math.cos(t)), H / 2 + (H / 2 - 14) * k * abs(math.sin(t)) ** b * np.sign(math.sin(t))) for t in np.linspace(0, math.tau, 160, False)]
    im = gold_line(im, lambda d: d.line(P(.985) + P(.985)[:2], fill=255, width=w, joint="curve"), 2, 4); m = Image.new("L", (W, H), 0); ImageDraw.Draw(m).polygon(P(1), fill=255); im.putalpha(m); return im


# Pola [m od środka sukna, y w stronę gracza]: te same liczby w jack_game.gd (BOX) i baccarat_game.gd (FIELDS).
@pic
def oczko_sukno():
    k = 1000; W, H = 1800, 940; im = suknem(W, H, 5); title(im, (W / 2, H * .435), "BLACKJACK PAYS 3 TO 2", "gruby", 66, (255, 246, 200), (246, 180, 60), 800, 8, (12, 54, 40), arc=-30, stroke=6); word(im, (W / 2, H * .512), "DEALER STANDS ON 17 AND SITS ON THE COUCH", "wysoki", 34, (226, 214, 160), 760, arc=-24)
    for x, y in ((0, .33), (-.56, .25), (.56, .25)):
        c = (W / 2 + x * k, H / 2 + y * k); im = gold_line(im, lambda d: d.ellipse([c[0] - 72, c[1] - 72, c[0] + 72, c[1] + 72], outline=255, width=9), 2, 4); im = gold_line(im, lambda d: d.ellipse([c[0] - 56, c[1] - 56, c[0] + 56, c[1] + 56], outline=255, width=3), 1, 2)
    return owal(im)


@pic
def bakarat_sukno():
    k = 1000; W, H = 1800, 940; im = suknem(W, H, 6)
    for x, s, pay, c in ((-.47, "PLAYER", "x2", (40, 92, 176)), (0, "TIE", "x10", (30, 128, 78)), (.47, "BANKER", "x1.95", ROUGE)):
        cx, cy = W / 2 + x * k, H / 2 + .19 * k; box = [cx - 215, cy - 105, cx + 215, cy + 105]; m = Image.new("L", im.size, 0); ImageDraw.Draw(m).rounded_rectangle(box, 34, fill=255); im.paste(velvet(W, H, c, mix(c, (255, 255, 230), .5), (cx / W, cy / H), 14, 70, .14, .4), (0, 0), m); im = gold_line(im, lambda d: d.rounded_rectangle(box, 34, outline=255, width=9), 2, 4)
        title(im, (cx, cy - 40), s, "gruby", 84, (255, 250, 214), (247, 178, 52), 400, 8, shade(c, .36), stroke=6); word(im, (cx, cy + 56), pay, "gruby", 54, CREAM, stroke=4)
    for x, s in ((-.40, "PLAYER"), (.40, "BANKER")):
        cx, cy = W / 2 + x * k, H / 2 - .22 * k; im = gold_line(im, lambda d: d.rounded_rectangle([cx - 210, cy - 100, cx + 210, cy + 100], 20, outline=255, width=6), 2, 3); word(im, (cx, cy + 122), s, "kino", 38, (240, 206, 124))
    return owal(im)


def lico(name, c, text, sub):
    S = 800; im = velvet(S, S, (206, 142, 46), (255, 230, 140), n=24, ray=.5); im = drop(im, fig(name, h=430) if name != "kanapa" else fig(name, w=520), S / 2, S * .50, glow=(255, 240, 170)); title(im, (S / 2, S * .17), text, "gruby", 96, (255, 250, 214), (247, 178, 52), 460, 10, (110, 56, 18), stroke=7, arc=-46); word(im, (S / 2, S * .85), sub, "gruby", 46, CREAM, 360, stroke=5, arc=40)
    im = gold_line(im, lambda d: d.ellipse([26, 26, S - 27, S - 27], outline=255, width=26), 4, 9); d = ImageDraw.Draw(im)
    for i in range(48):
        a = math.tau * i / 48; x, y = S / 2 + math.cos(a) * 340, S / 2 + math.sin(a) * 340; d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 236, 160), outline=(130, 74, 22), width=2)
    m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).ellipse([4, 4, S - 5, S - 5], fill=255); im.putalpha(m); return im


@pic
def poker_ekran():
    """Tło ekranu Pokera na kanapie, 960 x 600."""
    W, H = 960, 600; im = velvet(W, H, (18, 92, 72), (70, 190, 140), (.5, .16), 28, 96, .10, .30); im = halo(im, W / 2, 70, 330, 90, (255, 214, 120), .35)
    return gold_line(im, lambda d: (d.rounded_rectangle([16, 16, W - 17, H - 17], 44, outline=255, width=8), d.rounded_rectangle([32, 32, W - 33, H - 33], 32, outline=255, width=3)), 2, 4)


@pic
def moneta_kanapa():
    return lico("kanapa", 0, "DOUBLE", "IN COUCH WE TRUST")


@pic
def moneta_tesciowa():
    return lico("tesciowa", 0, "NOTHING", "TOLD YOU SO")


@pic
def moneta_szyld():
    return board(1500, 170, (120, 16, 34), "DOUBLE OR NOTHING", None, .62, 80, 26, (), .74, .47, 0, 12)
