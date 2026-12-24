"""Obrazy na ściany i dywany do domów ze zleceń (wystrój: tools/buildings/dressing.py).

    python tools/textures/dressing_art.py [obrazy|dywany]     -> assets/textures/wnetrza/<arkusz>.png, 4 x 4 pola po 1024 px
Portrety to postacie z gry, pejzaże - kadry z miasta; oil() przemalowuje je pociągnięciami pędzla, press() robi starą odbitkę.
Plakaty: mission_posters.py.
Własny obraz ma pierwszeństwo: nowe_assety/gemini/<arkusz>_<nr>.png (prompty w TEKSTURY_ZLECENIA.md).
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import decals

decals.K, decals.W = 4, 2048      # rysujemy w 2048 px, zapisujemy pole w 1024
from decals import K, ROOT, W, E, LN, PG, R, fit, font, text

C = 1024

INK = (58, 36, 28, 255)
CREAM = (250, 240, 218, 255)


def new(col, box=(0, 0, 512, 512), r=0):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    R(d, *box, col, r)
    return im, d


def sky(d, top, bot, y1=512, n=44):
    """Niebo pasami, jak malowane szerokim pędzlem."""
    for i in range(n):
        t = i / (n - 1)
        c = tuple(int(a + (b - a) * t) for a, b in zip(top, bot)) + (255,)
        y = y1 * i / n
        PG(d, [(0, y), (0, y1), (512, y1), (512, y + 6 * math.sin(i * 2.1)), (340, y + 10 * math.sin(i)), (170, y - 8 * math.sin(i * 1.7))], c)


def blob(d, pts, fill, w=6, ink=INK):
    """Gładki zamknięty kształt z konturem (Catmull-Rom przez punkty)."""
    n, q = len(pts), []
    for i in range(n):
        p0, p1, p2, p3 = (pts[(i + k) % n] for k in (-1, 0, 1, 2))
        for j in range(10):
            t = j / 10
            q.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3) for a, b, c, e in zip(p0, p1, p2, p3)))
    PG(d, q, fill)
    if w:
        LN(d, q + q[:2], ink, w)


def O(d, x, y, rx, ry, fill, w=6, ink=INK):
    if w:
        E(d, x, y, rx + w / 2, ry + w / 2, ink)
    E(d, x, y, rx - w / 2, ry - w / 2, fill)


def ln(d, p, w=6, c=INK):
    LN(d, p, c, w)
    for q in (p[0], p[-1]):
        E(d, *q, w / 2, w / 2, c)


def title(d, y, s, size, col=INK, f="hud", w=440):
    text(d, (256, y), s, fit(d, f, size, s, w), col)


def rays(d, x, y, a, b, n=22):
    for i in range(n):
        t, u = math.tau * i / n, math.tau * (i + .5) / n
        PG(d, [(x, y), (x + 800 * math.cos(t), y + 800 * math.sin(t)), (x + 800 * math.cos(u), y + 800 * math.sin(u))], a if i % 2 else b)


def eye(d, x, y, r=13, look=(0, 0), lid=None):
    O(d, x, y, r, r * 1.1, (255, 252, 242, 255), 4)
    E(d, x + look[0] * r * .4, y + look[1] * r * .4, r * .45, r * .5, INK)
    if lid:
        PG(d, [(x - r - 3, y - r - 4), (x + r + 3, y - r - 4), (x + r + 3, y - r * .1), (x - r - 3, y - r * .1)], lid)
        ln(d, [(x - r - 3, y - r * .1), (x + r + 3, y - r * .1)], 4)


# --- obrazy: postacie i widoki z gry na malowanym tle ---
ART = ROOT / "tools" / "textures" / "plakaty"      # scenki: tools/preview/poster_art.gd (o_*)
VIEW = ROOT / "tools" / "textures" / "obrazy"      # kadry z miasta


def paste(im, name, h, cx, by, flip=False, tone=None, crop=None, blur=0):
    """Scenka z modeli: wysokość h (ułamek obrazu), środek cx, dół by; tone = przyciemnienie / barwa."""
    a = Image.open(ART / f"{name}.png").convert("RGBA"); a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox())
    if crop:
        a = a.crop((int(a.width * crop[0]), int(a.height * crop[1]), int(a.width * crop[2]), int(a.height * crop[3])))
    k = h * im.height / a.height; a = a.resize((int(a.width * k), int(a.height * k)), Image.LANCZOS)
    if flip:
        a = a.transpose(Image.FLIP_LEFT_RIGHT)
    if tone:
        q = np.asarray(a, float); q[..., :3] = np.clip(q[..., :3] * np.array(tone), 0, 255); a = Image.fromarray(q.astype("u1"), "RGBA")
    im.alpha_composite(a, (int(cx * im.width - a.width / 2), int(by * im.height - a.height))) if cx * im.width - a.width / 2 >= 0 and by * im.height <= im.height + 1 else im.paste(a, (int(cx * im.width - a.width / 2), int(by * im.height - a.height)), a)


def backdrop(c0, c1, at=(.36, .34), seed=1):
    """Tło portretowe: światło z jednej strony, ciemne rogi, plamy pędzla."""
    y, x = np.mgrid[0:C, 0:C] / C; r = np.clip(np.hypot(x - at[0], y - at[1]) / .85, 0, 1)[..., None] ** 1.1; n = (noise(C, C, 150, seed) - .5)[..., None] * .35; a = (np.array(c0) * (1 - r) + np.array(c1) * r) * (1 + n)
    return Image.fromarray(np.clip(a, 0, 255).astype("u1")).convert("RGBA")


def land(sky_top, sky_low, hills, seed=1, sun=None):
    """Pejzaż: niebo, obłoki, pasma wzgórz (kolor, wysokość, falowanie)."""
    from scipy import ndimage as nd
    y, x = np.mgrid[0:C, 0:C] / C; t = np.clip(y / .62, 0, 1)[..., None]; a = np.array(sky_top) * (1 - t) + np.array(sky_low) * t
    if sun:
        g = np.exp(-(np.hypot(x - sun[0], y - sun[1]) / .22) ** 2)[..., None]; a = a + (np.array((255, 238, 180)) - a) * g * .8; a[np.hypot(x - sun[0], y - sun[1]) < .062] = (255, 244, 206)
    c = nd.gaussian_filter(noise(C, C, 64, seed) * .6 + noise(C, C, 24, seed + 1) * .4, (6, 26)); m = np.clip((c - .54) * 7, 0, 1) * np.clip(1 - y / .55, 0, 1); a = a + (np.array((255, 232, 214)) - a) * (m * .75)[..., None]
    for i, (col, h, amp) in enumerate(hills):
        edge = h + amp * np.sin(x * (5 + i * 2.3) + seed + i * 1.7) + amp * .5 * np.sin(x * (11 + i * 3) + i) + (noise(C, C, 26, seed + 9 + i)[0] - .5) * .018; k = np.clip((y - edge) * 220, 0, 1); shade = 1 + (.22 * (edge - y) * 3 + .30 * (noise(C, C, 46, seed + 20 + i) - .5)); a = a * (1 - k[..., None]) + np.array(col) * shade[..., None] * k[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype("u1")).convert("RGBA")


def spruces(im, seed, spots, col):
    d = ImageDraw.Draw(im); r = random.Random(seed)
    for x, y, h in spots:
        for i in range(int(h * 90)):
            t = i / (h * 90); k = h * .23 * (t ** .85) * r.uniform(.75, 1.15) + .003; yy = y - h * (1 - t); c = tuple(int(v * r.uniform(.72, 1.3) * (1.15 - .35 * t)) for v in col)
            for s_ in (-1, 1):
                d.line([(x * C, yy * C), ((x + s_ * k) * C, (yy + k * .42) * C)], fill=c + (255,), width=max(3, int(h * 22)))
    return im


def view(name, box, sat=1.25, gain=1.12, warm=(1, 1, 1)):
    im = Image.open(VIEW / f"{name}.png").convert("RGB"); w, h = im.size; s = min(w * (box[2] - box[0]), h * (box[3] - box[1])); cx, cy = w * (box[0] + box[2]) / 2, h * (box[1] + box[3]) / 2; im = im.crop((int(cx - s / 2), int(cy - s / 2), int(cx + s / 2), int(cy + s / 2))).resize((C, C), Image.LANCZOS)
    a = np.asarray(im, float); m = a.mean(2, keepdims=True); a = (m + (a - m) * sat) * gain * np.array(warm); return Image.fromarray(np.clip(a, 0, 255).astype("u1")).convert("RGBA")


def rykowisko():
    im = land((206, 92, 72), (255, 206, 120), [((150, 96, 120), .50, .035), ((112, 104, 104), .58, .02), ((92, 112, 66), .68, .015), ((66, 92, 48), .80, .012)], 3, (.70, .34)); spruces(im, 3, ((.07, .74, .42), (.18, .72, .28), (.93, .76, .46), (.83, .73, .26)), (44, 78, 54)); paste(im, "o_konik", .56, .47, .90, tone=(1.04, .94, .80)); d = ImageDraw.Draw(im); r = random.Random(5)
    for i in range(420):
        x, y = r.uniform(0, 1) * C, r.uniform(.845, 1.02) * C; k = r.uniform(18, 46); d.line([(x, y), (x + r.uniform(-9, 9), y - k)], fill=(int(r.uniform(70, 130)), int(r.uniform(100, 150)), int(r.uniform(44, 70)), 255), width=5)
    return im


def martwa():
    im = backdrop((132, 92, 66), (44, 28, 26), (.30, .25), 5); d = ImageDraw.Draw(im); a = np.asarray(im, float).copy(); y = np.mgrid[0:C, 0:C][0] / C; k = np.clip((y - .72) * 90, 0, 1)[..., None]; wood = np.array((168, 104, 58)) * (1.1 - (y[..., None] - .72)) * (1 + .25 * (noise(C, C, 40, 8)[..., None] - .5)); a[..., :3] = a[..., :3] * (1 - k) + wood * k; im = Image.fromarray(np.clip(a, 0, 255).astype("u1"), "RGBA"); q = Image.new("RGBA", im.size); ImageDraw.Draw(q).ellipse([.16 * C, .82 * C, .96 * C, .92 * C], fill=(40, 20, 16, 150)); im.alpha_composite(q.filter(ImageFilter.GaussianBlur(18))); paste(im, "o_martwa", .60, .50, .89, tone=(1.08, .98, .86)); return im


def paproc():
    im = backdrop((150, 186, 172), (60, 92, 92), (.34, .30), 7); a = np.asarray(im, float).copy(); y = np.mgrid[0:C, 0:C][0] / C; k = np.clip((y - .78) * 90, 0, 1)[..., None]; a[..., :3] = a[..., :3] * (1 - k) + np.array((214, 160, 96)) * (1.08 - (y[..., None] - .78)) * k; im = Image.fromarray(np.clip(a, 0, 255).astype("u1"), "RGBA"); q = Image.new("RGBA", im.size); ImageDraw.Draw(q).ellipse([.28 * C, .84 * C, .80 * C, .93 * C], fill=(80, 40, 20, 150)); im.alpha_composite(q.filter(ImageFilter.GaussianBlur(16))); paste(im, "o_kwiat", .72, .5, .90); return im


def szef():
    im = backdrop((150, 70, 52), (40, 16, 22), (.32, .30), 11); paste(im, "o_szef", .90, .5, 1.0, tone=(1.05, .96, .86)); return im


def tesciowa():
    im = backdrop((104, 128, 104), (26, 40, 38), (.32, .30), 13); paste(im, "o_tesciowa", .92, .5, 1.0, tone=(1.05, .97, .88)); return im


def gwiazda():
    im = backdrop((255, 196, 206), (214, 96, 130), (.5, .42), 15); d = ImageDraw.Draw(im); d.ellipse([.14 * C, .06 * C, .86 * C, .78 * C], outline=(255, 246, 236, 255), width=34); paste(im, "o_gwiazda", .90, .5, 1.0, tone=(1.1, 1.02, 1.0)); return im


def roman():
    im = backdrop((120, 150, 176), (30, 44, 66), (.34, .30), 17); paste(im, "o_pingwin", .92, .5, .985, tone=(1.06, 1.0, .92)); return im


def _sepia(im):
    a = np.asarray(im.convert("L"), float)[..., None] / 255; a = np.clip((a - .5) * 1.08 + .53, 0, 1); q = np.array((58, 38, 28)) * (1 - a) + np.array((246, 228, 194)) * a; return Image.fromarray(q.astype("u1")).convert("RGBA")


def rodzina():
    im = backdrop((190, 190, 190), (96, 96, 96), (.5, .3), 19); paste(im, "o_rodzina", .50, .5, .88); return _sepia(im)


def ekipa():
    im = backdrop((176, 176, 176), (92, 92, 92), (.5, .3), 21); paste(im, "o_ekipa", .62, .5, .90); return _sepia(im)


def nad_morzem():
    return view("plaza", (.16, .0, .76, .80), 1.35, 1.4)


def holownik():
    return view("ujscie", (.24, .02, .86, .64), 1.45, 1.22, (.94, 1.0, 1.10))


def park():
    return view("park", (.18, .10, .86, .98), 1.4, 1.45)


def noc_dwor():
    im = view("dwor", (.16, .0, .80, 1.0), 1.0, 1.0); a = np.asarray(im.convert("RGB"), float); l = a.mean(2, keepdims=True); n = l * np.array((.34, .42, .78)) * .95 + a * .14; lit = np.clip((a[..., 0:1] - 200) / 40, 0, 1) * np.clip((a[..., 0:1] - a[..., 2:3] - 20) / 40, 0, 1); n = n + (np.array((255, 206, 110)) - n) * lit; im = Image.fromarray(np.clip(n, 0, 255).astype("u1")).convert("RGBA"); q = Image.new("RGBA", im.size); d = ImageDraw.Draw(q); d.ellipse([.74 * C, .05 * C, .92 * C, .23 * C], fill=(250, 240, 206, 255)); im.alpha_composite(q.filter(ImageFilter.GaussianBlur(40))); im.alpha_composite(q); return im


def stitch():
    im, d = new((246, 234, 210, 255)); r = random.Random(1)
    def cross(x, y, c):
        LN(d, [(x - 5, y - 5), (x + 5, y + 5)], c, 4); LN(d, [(x - 5, y + 5), (x + 5, y - 5)], c, 4)
    for i in range(38):
        q = 30 + i * 12.2; c = ((200, 60, 70, 255), (70, 120, 84, 255))[i % 2]
        for p in ((q, 30 + 8 * math.sin(i)), (q, 482 + 8 * math.sin(i)), (30 + 8 * math.sin(i), q), (482 + 8 * math.sin(i), q)):
            cross(*p, c)
    H = ["....rr....", "...rrrr...", "..rrrrrr..", ".rrrrrrrr.", "..wwwwww..", "..wbwwbw..", "..wwwdww..", "..wwwdww.."]
    P = {"r": (196, 66, 60, 255), "w": (228, 178, 108, 255), "b": (84, 140, 176, 255), "d": (120, 74, 48, 255)}
    for j, row in enumerate(H):
        for i, ch in enumerate(row):
            if ch != ".":
                for q in range(4):
                    cross(136 + i * 24 + q % 2 * 12, 80 + j * 22 + q // 2 * 11, P[ch])
    title(d, 318, "Home is where", 66, (176, 50, 60, 255), "handwriting"); title(d, 378, "the couch is", 74, (176, 50, 60, 255), "handwriting"); title(d, 432, "~ do not lift ~", 40, (70, 120, 84, 255), "handwriting")
    return im


def arches():
    im, d = new((248, 232, 220, 255))
    for i, c in enumerate(((206, 120, 100, 255), (232, 164, 140, 255), (240, 196, 170, 255), (196, 148, 96, 255), (248, 232, 220, 255))):
        r_ = 190 - i * 36; E(d, 220, 300, r_, r_, c); R(d, 220 - r_, 300, 220 + r_, 512, c)
    O(d, 392, 120, 60, 60, (222, 150, 70, 255), 0)
    for i in range(6):
        y = 470 - i * 52; ln(d, [(420, 512), (424, y)], 5, (84, 104, 78, 255))
        for s in (-1, 1):
            blob(d, [(424, y), (424 + s * 34, y - 26), (424 + s * 52, y - 14), (424 + s * 30, y + 4)], (108, 134, 98, 255), 0)
    return im


def lineface():
    im, d = new((250, 244, 236, 255)); blob(d, [(70, 170), (190, 60), (380, 90), (440, 270), (330, 440), (140, 410)], (240, 178, 166, 255), 0); O(d, 396, 392, 66, 66, (226, 168, 88, 255), 0); O(d, 100, 90, 34, 34, (120, 146, 118, 255), 0)
    def curve(p, w=8):
        q = []; n = len(p)
        for i in range(n - 1):
            p0, p1, p2, p3 = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, n - 1)]
            for j in range(12):
                t = j / 12; q.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3) for a, b, c, e in zip(p0, p1, p2, p3)))
        ln(d, q + [p[-1]], w)
    curve([(300, 86), (236, 104), (202, 150), (196, 196), (198, 214), (182, 246), (168, 274), (178, 286), (190, 288), (186, 304), (176, 314), (190, 322), (180, 334), (190, 350), (190, 376), (216, 396), (258, 386), (286, 360)])
    curve([(286, 360), (292, 410), (316, 460), (330, 512)]); curve([(222, 392), (226, 440), (206, 512)])
    curve([(300, 86), (366, 104), (404, 170), (396, 250), (352, 300), (330, 330)]); curve([(330, 330), (300, 312), (302, 268), (326, 252), (346, 268), (338, 296)], 7)
    curve([(208, 178), (228, 166), (252, 172)]); curve([(212, 206), (230, 214), (250, 206)]); [curve([(x, 210 + abs(x - 230) * -.1), (x - 5, 224)], 5) for x in (216, 228, 240)]
    for x, y, t in ((330, 110, .4), (368, 150, .9), (384, 206, 1.4)):
        c, s_ = math.cos(t), math.sin(t); P = [(0, 0), (30, -20), (62, 0), (30, 20)]; blob(d, [(x + a * c - b * s_, y + a * s_ + b * c) for a, b in P], (112, 142, 112, 255), 6); ln(d, [(x, y), (x + 52 * c, y + 52 * s_)], 4)
    return im


# --- dywany (pole 512 px, nieprzycięte rogi, frędzle po bokach) ---
def rug(base, fringe=(240, 226, 196, 255), pad=16):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    if fringe:
        for i in range(48):
            x = pad + 6 + i * (512 - 2 * pad - 12) / 47; LN(d, [(x, 2 + i % 3), (x, 510 - i % 2 * 3)], fringe, 5)
    R(d, pad, pad, 512 - pad, 512 - pad, base, 6); return im, d


def sym(fn, d):
    for a, b in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        fn(lambda p: [(256 + a * (x - 256), 256 + b * (y - 256)) for x, y in p])


def persian(a, b, c, g):
    im, d = rug(a)
    R(d, 34, 34, 478, 478, c); R(d, 40, 40, 472, 472, b); R(d, 78, 78, 434, 434, c); R(d, 84, 84, 428, 428, a)
    for i in range(12):
        q = 59 + i * 35.8
        for p in ((q, 59), (q, 453), (59, q), (453, q)):
            PG(d, [(p[0], p[1] - 15), (p[0] + 15, p[1]), (p[0], p[1] + 15), (p[0] - 15, p[1])], g if i % 2 else c); E(d, *p, 5, 5, a)
    def corner(m):
        PG(d, m([(84, 84), (190, 84), (172, 116), (136, 124), (124, 160), (112, 184), (84, 190)]), b); LN(d, m([(190, 84), (172, 116), (136, 124), (124, 160), (112, 184), (84, 190)]), c, 5); E(d, *m([(112, 112)])[0], 13, 13, g)
        LN(d, m([(256, 130), (220, 150), (214, 186)]), g, 5); E(d, *m([(208, 190)])[0], 10, 10, c); LN(d, m([(130, 256), (150, 222), (182, 214)]), g, 5); E(d, *m([(190, 206)])[0], 7, 7, b)
    sym(corner, d)
    for k, col in ((1, c), (.93, b), (.62, c), (.55, g), (.3, a), (.14, c)):
        p = [(256 + (118 + 14 * math.cos(16 * t)) * k * math.cos(t), 256 + (118 + 14 * math.cos(16 * t)) * k * math.sin(t)) for t in (math.tau * i / 160 for i in range(160))]; PG(d, p, col)
    for i in range(8):
        t = math.tau * i / 8; E(d, 256 + 90 * math.cos(t), 256 + 90 * math.sin(t), 9, 9, c)
    return im


def crochet():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); P = [(200, 70, 60, 255), (244, 226, 190, 255), (86, 134, 110, 255), (238, 176, 72, 255), (92, 120, 160, 255), (244, 226, 190, 255), (196, 100, 120, 255)]
    for i in range(14):
        r_ = 248 - i * 17.5; n = 44 - i * 2; PG(d, [(256 + (r_ + 5 * math.cos(n * t)) * math.cos(t), 256 + (r_ + 5 * math.cos(n * t)) * math.sin(t)) for t in (math.tau * k / 400 for k in range(400))], P[i % 7])
        for k in range(n):
            t = math.tau * k / n; E(d, 256 + (r_ - 8) * math.cos(t), 256 + (r_ - 8) * math.sin(t), 2.6, 2.6, (90, 60, 50, 255))
    return im


def folk():
    im, d = rug((60, 46, 52, 255)); P = [(206, 62, 54, 255), (238, 170, 60, 255), (74, 128, 96, 255), (240, 224, 190, 255), (74, 104, 160, 255), (206, 92, 130, 255)]; y = 18; r = random.Random(5); i = 0
    while y < 492:
        h = r.choice((10, 16, 26, 40)); R(d, 16, y, 496, min(y + h, 496), P[i % 6]); 
        if h == 40:
            for k in range(12):
                x = 36 + k * 40; PG(d, [(x, y + 6), (x + 14, y + 20), (x, y + 34), (x - 14, y + 20)], P[(i + 3) % 6])
        y += h; i += 1
    return im


def shag(a, b, seed=1):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r = random.Random(seed); R(d, 22, 22, 490, 490, a, 60)
    for i in range(5200):
        x, y = r.uniform(24, 488), r.uniform(24, 488)
        if min(x, 512 - x) < 60 and min(y, 512 - y) < 60 and math.hypot(60 - min(x, 512 - x), 60 - min(y, 512 - y)) > 46:
            continue
        t = r.uniform(0, 6.3); k = r.random(); LN(d, [(x, y), (x + 13 * math.cos(t), y + 13 * math.sin(t))], tuple(int(p + (q - p) * k) for p, q in zip(a, b)), 4)
    return im


def modern():
    im, d = rug((240, 230, 214, 255), None); r = random.Random(3)
    blob(d, [(16, 60), (180, 30), (260, 140), (190, 260), (60, 250)], (206, 140, 104, 255), 0); blob(d, [(300, 300), (440, 240), (496, 330), (470, 480), (330, 480)], (72, 84, 92, 255), 0); O(d, 360, 140, 66, 66, (232, 184, 110, 255), 0)
    for i in range(6):
        LN(d, [(40 + i * 18, 480), (120 + i * 22, 340), (260 + i * 14, 300 + i * 10)], (96, 80, 74, 255), 4)
    return im


def kids_road():
    im, d = rug((104, 166, 88, 255), None); g, wh = (92, 94, 104, 255), (246, 240, 220, 255); P = [(80, 90), (420, 80), (440, 250), (300, 270), (290, 430), (90, 420), (80, 90)]
    LN(d, P, wh, 70); LN(d, P, g, 60); [E(d, *q, 30, 30, g) for q in P]
    for a, b in zip(P, P[1:]):
        for i in range(7):
            t, u = i / 7, i / 7 + .07; LN(d, [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)], wh, 5)
    for x, y, c in ((190, 180, (214, 80, 64, 255)), (190, 320, (240, 180, 70, 255)), (400, 380, (90, 130, 190, 255))):
        R(d, x - 36, y - 24, x + 36, y + 30, CREAM); PG(d, [(x - 44, y - 22), (x, y - 58), (x + 44, y - 22)], c); R(d, x - 8, y, x + 10, y + 30, INK)
    O(d, 350, 170, 34, 22, (110, 180, 214, 255), 4); return im


def mat(text_, a, b, sub=None):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); R(d, 10, 90, 502, 422, a, 14); R(d, 30, 110, 482, 402, None, 8, outline=b, width=10); title(d, 240 if sub else 256, text_, 110, b, "hud", 400)
    if sub:
        title(d, 340, sub, 52, b, "handwriting", 400)
    return im


def leopard():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im); r = random.Random(6)
    blob(d, [(60, 70), (150, 110), (256, 70), (362, 110), (452, 70), (420, 180), (440, 330), (470, 440), (360, 400), (256, 440), (152, 400), (42, 440), (72, 330), (92, 180)], (232, 176, 98, 255), 8)
    P = []
    while len(P) < 60:
        q = (r.uniform(90, 420), r.uniform(100, 410))
        if all(math.dist(q, p) > 34 for p in P):
            P.append(q); O(d, *q, 12, 10, (196, 126, 60, 255), 0)
            for k in range(3):
                t = r.random() + k * 2.1; ln(d, [(q[0] + 13 * math.cos(t), q[1] + 12 * math.sin(t)), (q[0] + 13 * math.cos(t + 1.1), q[1] + 12 * math.sin(t + 1.1))], 6)
    return im


def rainbow():
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for i, c in enumerate(((214, 84, 74, 255), (238, 152, 80, 255), (246, 206, 104, 255), (128, 170, 120, 255), (100, 140, 186, 255), (150, 110, 168, 255))):
        r_ = 246 - i * 30; d.pieslice([(256 - r_) * K, (380 - r_) * K, (256 + r_) * K, (380 + r_) * K], 180, 360, fill=c); R(d, 256 - r_, 378, 256 + r_, 430, c)
    r_ = 66; d.pieslice([(256 - r_) * K, (380 - r_) * K, (256 + r_) * K, (380 + r_) * K], 180, 360, fill=(0, 0, 0, 0)); R(d, 190, 378, 322, 432, (0, 0, 0, 0)); return im


def deco(a, b, c):
    im, d = rug(a, None); R(d, 30, 30, 482, 482, None, 0, outline=b, width=12)
    for x, y in ((256, 482), (30, 482), (482, 482), (143, 330), (369, 330), (256, 178), (30, 178), (482, 178)):
        for i in range(5):
            r_ = 108 - i * 22; d.pieslice([(x - r_) * K, (y - r_) * K, (x + r_) * K, (y + r_) * K], 180, 360, fill=(b, a, c, a, b)[i])
    R(d, 0, 0, 16, 512, (0, 0, 0, 0)); R(d, 496, 0, 512, 512, (0, 0, 0, 0)); return im


def checker(a, b):
    im, d = rug(a, None)
    for i in range(6):
        for j in range(6):
            if (i + j) % 2:
                R(d, 16 + i * 80, 16 + j * 80, 96 + i * 80, 96 + j * 80, b)
    return im


OBRAZY = [rykowisko, nad_morzem, holownik, martwa, paproc, szef, rodzina, roman, stitch, tesciowa, arches, lineface, gwiazda, park, noc_dwor, ekipa]
R_, N_, G_, Z_ = (164, 44, 42, 255), (40, 52, 92, 255), (54, 92, 70, 255), (232, 186, 96, 255)
DYWANY = [lambda: persian(R_, N_, CREAM, Z_), lambda: persian(N_, R_, Z_, CREAM), crochet, folk, lambda: shag((246, 176, 190, 255), (255, 218, 222, 255)), modern, kids_road,
          lambda: mat("SWEAT", (44, 92, 150, 255), (220, 236, 246, 255), "the lying down mat"), lambda: mat("WIPE!", (120, 84, 54, 255), (246, 230, 190, 255), "feet too"), lambda: persian(G_, Z_, CREAM, R_), leopard, rainbow,
          lambda: checker((244, 240, 230, 255), (96, 170, 176, 255)), lambda: persian((74, 40, 92, 255), (40, 24, 54, 255), Z_, (190, 150, 200, 255)), lambda: deco((26, 66, 72, 255), Z_, (190, 90, 70, 255)), lambda: shag((236, 226, 208, 255), (255, 250, 240, 255), 2)]
SHEETS = {"obrazy": OBRAZY, "dywany": DYWANY}


def noise(h, w, cell, seed):
    r = np.random.default_rng(seed); q = r.random((h // cell + 3, w // cell + 3)); return np.asarray(Image.fromarray((q * 255).astype("u1")).resize((w + 2 * cell, h + 2 * cell), Image.BICUBIC), float)[:h, :w] / 255


def oil(im, seed):
    """Obraz olejny: warstwy pociągnięć od szerokich do drobnych, prowadzonych wzdłuż krawędzi, i światło na grubej farbie."""
    from scipy import ndimage as nd
    src = np.asarray(im.convert("RGB"), float); h, w = src.shape[:2]; r = np.random.default_rng(seed); can = Image.fromarray(nd.gaussian_filter(src, (14, 14, 0)).astype("u1")); ht = Image.new("L", (w, h), 110)
    lum = src.mean(2); g = nd.gaussian_filter(lum, 5); gy, gx = np.gradient(g); jj = [nd.gaussian_filter(q, 11) for q in (gx * gx, gy * gy, gx * gy)]; ang = .5 * np.arctan2(2 * jj[2], jj[0] - jj[1]) + np.pi / 2; flow = noise(h, w, 220, seed) * 3.0; strong = np.sqrt((jj[0] - jj[1]) ** 2 + 4 * jj[2] ** 2) > .6
    for size, step, ln_, thr in ((26, 15, 78, 0), (14, 9, 46, 12), (7, 5.0, 26, 15), (4, 3.2, 14, 17)):
        ref = nd.gaussian_filter(src, (size * .28, size * .28, 0)); now = np.asarray(can, float); err = nd.gaussian_filter(np.abs(now - ref).sum(2), size * .4); d, dh = ImageDraw.Draw(can), ImageDraw.Draw(ht); ys, xs = np.mgrid[0:h:step, 0:w:step]; P = np.stack([xs.ravel(), ys.ravel()], 1) + r.uniform(-step / 2, step / 2, (xs.size, 2)); r.shuffle(P)
        for x, y in P:
            i, j = min(max(int(y), 0), h - 1), min(max(int(x), 0), w - 1)
            if err[i, j] < thr:
                continue
            t = ang[i, j] if strong[i, j] else flow[i, j]; c = ref[i, j] * (1 + r.normal(0, .035)) + r.normal(0, 3.5, 3); L = ln_ * r.uniform(.6, 1.1); b = r.normal(0, .25); pts = [(x - L / 2 * math.cos(t - b), y - L / 2 * math.sin(t - b)), (x, y), (x + L / 2 * math.cos(t + b), y + L / 2 * math.sin(t + b))]
            col = tuple(int(min(max(v, 0), 255)) for v in c); z = int(r.uniform(70, 190)); ww = max(1, int(size * r.uniform(.75, 1.1))); d.line(pts, fill=col, width=ww, joint="curve"); dh.line(pts, fill=z, width=ww, joint="curve"); o = ww * .28; dh.line([(p[0] - o * math.sin(t), p[1] + o * math.cos(t)) for p in pts], fill=min(255, z + 46), width=max(1, ww // 4))
            for p in (pts[0], pts[2]):
                q = ww / 2 - .5; d.ellipse([p[0] - q, p[1] - q, p[0] + q, p[1] + q], fill=col)
    a = np.asarray(can, float); keep = np.clip((60 - lum) / 40, 0, 1)[..., None] * .55; a = a * (1 - keep) + src * keep          # kontury zostają czytelne
    z = nd.gaussian_filter(np.asarray(ht, float), .8); l = nd.gaussian_filter((np.roll(z, (1, 1), (0, 1)) - np.roll(z, (-1, -1), (0, 1))), .5) / 255; yy, xx = np.mgrid[0:h, 0:w]; weave = .012 * (np.sin(xx * math.pi / 2) + np.sin(yy * math.pi / 2)); vig = 1 - .16 * (np.maximum(abs(xx / w - .5), abs(yy / h - .5)) * 2) ** 4
    a = a * (1 - l * .55 + weave)[..., None] * vig[..., None] * np.array([1.02, 1.0, .95]); return Image.fromarray(np.clip(a, 0, 255).astype("u1")).convert("RGBA")


def press(im, seed):
    """Plakat z drukarni: biały margines, raster w cieniach, ziarno papieru, zagięcia i przetarte rogi."""
    from scipy import ndimage as nd
    h = im.size[0]; m = int(h * .030); art = im.resize((h - 2 * m, h - 2 * m), Image.LANCZOS); base = Image.new("RGBA", (h, h), (246, 238, 220, 255)); base.paste(art, (m, m), art); a = np.asarray(base.convert("RGB"), float); yy, xx = np.mgrid[0:h, 0:h]
    lum = a.mean(2) / 255; u, v = (xx + yy) * .7071, (xx - yy) * .7071; dot = .5 + .25 * (np.cos(u * 2 * np.pi / 9) + np.cos(v * 2 * np.pi / 9)); tone = nd.gaussian_filter(lum, 5); ink = np.clip((dot - (.18 + tone * .95)) * 6, 0, 1) * (tone < .80); a *= (1 - .15 * ink)[..., None]
    g = noise(h, h, 3, seed) - .5; c = noise(h, h, 190, seed + 1) - .5; a = a * (1 + .05 * g + .07 * c)[..., None]
    r = np.random.default_rng(seed)
    for ax in (0, 1):                                    # zagięcia po złożeniu na cztery
        p = (xx if ax else yy) - h / 2 - 5 * np.sin((yy if ax else xx) / 160 + seed); e = np.exp(-(p / 1.6) ** 2) * (.5 + .5 * noise(h, h, 30, seed + 7 + ax)); a += (np.array([250, 244, 228]) - a) * (.42 * e)[..., None]; a *= (1 + .035 * np.tanh(p / 34) * np.exp(-(p / 120) ** 2))[..., None]
    ed = np.minimum(np.minimum(xx, h - 1 - xx), np.minimum(yy, h - 1 - yy)); w = np.clip((9 + 22 * noise(h, h, 26, seed + 3) ** 3 - ed) / 9, 0, 1); a += (np.array([238, 226, 200]) - a) * (.75 * w)[..., None]; a *= (1 - .10 * np.clip(1 - ed / 70, 0, 1) ** 2)[..., None]
    k = Image.new("L", (h, h), 0); dd = ImageDraw.Draw(k); n = 60; q = [(x + r.uniform(-1.4, 1.4), 2 + r.uniform(0, 3)) for x in np.linspace(3, h - 3, n)] + [(h - 2 - r.uniform(0, 3), y) for y in np.linspace(3, h - 3, n)] + [(x, h - 2 - r.uniform(0, 3)) for x in np.linspace(h - 3, 3, n)] + [(2 + r.uniform(0, 3), y) for y in np.linspace(h - 3, 3, n)]; dd.polygon(q, fill=255)
    return Image.fromarray(np.dstack([np.clip(a, 0, 255), np.asarray(k)]).astype("u1"), "RGBA")


def weave(im, seed):
    """Dywan: splot, runo i lekko sprane kolory."""
    a = np.asarray(im, float); h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]; r = np.random.default_rng(seed); k = np.sin(y * math.pi / 3) * np.sin((x + 3 * (np.floor(y / 6) % 2)) * math.pi / 6)
    n = 1 + .10 * k + (r.random((h, w)) - .5) * .12 + (noise(h, w, 120, seed) - .5) * .12 + (noise(h, w, 14, seed + 1) - .5) * .06; a[..., :3] = np.clip(a[..., :3] * n[..., None], 0, 255); return Image.fromarray(a.astype("u1"), "RGBA")


def lace():
    """Firana: rzadka siatka z kwiatami; kafelek 1 m bez szwu -> firana.png."""
    n = 1024; r = random.Random(3); y, x = np.mgrid[0:n, 0:n]; a = 52 + 34 * ((x % 8 < 2) | (y % 8 < 2)) + 10 * np.sin(x * 2 * np.pi / 128)
    im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im)
    def flower(cx, cy, k, q):
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                X, Y = cx + ox, cy + oy
                for i in range(7):
                    t = q + math.tau * i / 7; d.ellipse([X + k * .62 * math.cos(t) - k * .30, Y + k * .62 * math.sin(t) - k * .30, X + k * .62 * math.cos(t) + k * .30, Y + k * .62 * math.sin(t) + k * .30], fill=205)
                d.ellipse([X - k * .30, Y - k * .30, X + k * .30, Y + k * .30], fill=150); d.ellipse([X - k * .16, Y - k * .16, X + k * .16, Y + k * .16], fill=230)
                for s_ in (-1, 1):
                    d.arc([X - k * 1.7, Y - k * .4 + s_ * k * .5, X + k * 1.7, Y + k * 1.9 + s_ * k * .5], 200 if s_ > 0 else 20, 330 if s_ > 0 else 150, fill=190, width=max(4, int(k * .10)))
    for i, (cx, cy) in enumerate(((128, 160), (640, 160), (384, 416), (896, 416), (128, 672), (640, 672), (384, 928), (896, 928))):
        flower(cx, cy, 64, i * .5)
    al = np.maximum(a, np.asarray(im, float)); out = np.dstack([np.full((n, n, 3), 255.0), al]).astype("u1"); Image.fromarray(out, "RGBA").save(ROOT / "assets/textures/wnetrza/firana.png", optimize=True)


def finish(name, i):
    own = ROOT / "nowe_assety" / "gemini" / f"{name}_{i}.png"
    if own.exists():
        return Image.open(own).convert("RGBA").resize((C, C), Image.LANCZOS)
    im = SHEETS[name][i]()
    if name == "dywany":
        return weave(im.resize((C, C), Image.LANCZOS), i)
    im = im.resize((C, C), Image.LANCZOS) if im.size != (C, C) else im
    if i in (6, 15) and name == "obrazy":      # stare zdjęcia: bez farby, tylko papier
        return press(im, i)
    if i in (8, 10, 11) and name == "obrazy":  # haft i grafiki: płasko
        return weave(im, i) if i == 8 else im
    return oil(im, i)


def main():
    from concurrent.futures import ProcessPoolExecutor
    lace()
    for name, cells in SHEETS.items():
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        out = Image.new("RGBA", (4 * C, 4 * C), (0, 0, 0, 0))
        with ProcessPoolExecutor(4) as ex:
            for i, im in enumerate(ex.map(finish, [name] * len(cells), range(len(cells)))):
                out.paste(im, (i % 4 * C, i // 4 * C))
        out.save(ROOT / f"assets/textures/wnetrza/{name}.png", optimize=True)


if __name__ == "__main__":
    main()
