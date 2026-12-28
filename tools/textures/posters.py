"""Plakaty: Siedziba (sklep BHP, pokój ekipy) -> assets/textures/wnetrza/plakaty.png (5 x 3 pola po 800 x 1200 px na 4096 x 4096)
oraz tabliczki sklep.png, ekipa.png i siedziba.png (4 x 4 pola po 1024 px).

    python tools/textures/posters.py [początek nazwy podglądów]
    python tools/textures/posters.py --pola 1 8 14     (tylko te plakaty, reszta zostaje z obecnego atlasu; tabliczki zawsze)
Pełne sceny na plakaty: tools/preview/poster_scene.gd (-> plakaty/s_*.png, nie ma ich w repozytorium) + ink.py; małe scenki na tabliczki: poster_art.gd (plakaty/*.png).
Kroje: tools/textures/fonts (Google Fonts, licencje OFL / Apache) i assets/ui/fonts. Numery pól: LIST na dole.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

import ink
import lekki_png
from own import own

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "tools/textures/plakaty"
FONT = {"plakat": "AlfaSlabOne-Regular", "pismo": "Lobster-Regular", "wysoki": "BebasNeue-Regular", "komiks": "Bangers-Regular", "wojsko": "BlackOpsOne-Regular", "pedzel": "CaveatBrush-Regular", "gruby": "TitanOne-Regular",
        "maszyna": "SpecialElite-Regular", "neon": "Monoton-Regular", "szablon": "SairaStencilOne-Regular", "kino": "Limelight-Regular"}
W, H = 1200, 1800                         # rysujemy większe, w atlasie 800 x 1200
INK, CREAM, RED, YEL, TEAL, NAVY = (30, 32, 44), (246, 234, 208), (206, 58, 40), (247, 190, 52), (44, 128, 124), (28, 52, 86)
ORANGE, PINK, GREEN = (232, 112, 48), (232, 96, 140), (62, 134, 82)


def font(name, size):
    p = ROOT / "tools/textures/fonts" / f"{FONT[name]}.ttf" if name in FONT else ROOT / "assets/ui/fonts" / f"{name}.ttf"
    return ImageFont.truetype(str(p), int(size))


def noise(seed, cell, w=W, h=H):
    """Miękki szum -1..1 o plamach wielkości cell."""
    r = np.random.default_rng(seed)
    a = Image.fromarray((r.random((max(2, h // cell + 2), max(2, w // cell + 2))) * 255).astype("u1")).resize((w, h), Image.BICUBIC)
    return np.asarray(a, float) / 127.5 - 1


def base(top, bottom=None):
    if bottom is None:
        return Image.new("RGB", (W, H), top)
    t = np.linspace(0, 1, H)[:, None, None]
    return Image.fromarray((np.array(top) * (1 - t) + np.array(bottom) * t).repeat(W, 1).astype("u1"))


def rays(im, cx, cy, n, color, r=2400, a0=0.0, box=None, alpha=255):
    m = Image.new("L", im.size, 0); d = ImageDraw.Draw(m)
    for i in range(n):
        a = a0 + math.tau * i / n
        q = math.tau / n / 4
        d.polygon([(cx, cy), (cx + r * math.cos(a - q), cy + r * math.sin(a - q)), (cx + r * math.cos(a + q), cy + r * math.sin(a + q))], fill=alpha)
    if box:
        k = Image.new("L", im.size, 0); ImageDraw.Draw(k).rectangle(box, fill=255); m = ImageChops.multiply(m, k)
    im.paste(color, (0, 0), m)


def dots(im, box, color, step=22, fade="down", k=.62):
    """Raster: kropki rosnące w stronę krawędzi."""
    d = ImageDraw.Draw(im); x0, y0, x1, y1 = box
    for j in range(int((y1 - y0) / step * 1.42) + 1):
        y = y0 + j * step * .707
        t = (y - y0) / (y1 - y0)
        t = {"down": t, "up": 1 - t, "both": abs(2 * t - 1)}[fade]
        r = step * k * t
        if r < 1:
            continue
        for i in range(int((x1 - x0) / step) + 2):
            x = x0 + (i + (j % 2) / 2) * step
            if x - r < x1 and y - r < y1:
                d.ellipse([x - r, y - r, min(x + r, x1), min(y + r, y1)], fill=color)


def art(name, width=None, height=None, duo=None, levels=5, line=7, ink=INK, sat=1.12, flip=False, crop=None, rot=0, shade=True):
    """Scenka jako druk: stopnie jasności, kreska na krawędziach i raster w cieniach. duo = (ciemny, jasny): dwa kolory farby."""
    a = Image.open(ART / f"{name}.png").convert("RGBA")
    a = a.crop(a.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    if crop:
        a = a.crop((int(crop[0] * a.width), int(crop[1] * a.height), int(crop[2] * a.width), int(crop[3] * a.height)))
    k = width / a.width if width else height / a.height
    a = a.resize((int(a.width * k), int(a.height * k)), Image.LANCZOS)
    if flip:
        a = a.transpose(Image.FLIP_LEFT_RIGHT)
    if rot:
        a = a.rotate(rot, Image.BICUBIC, True)
    p = line * 3
    q = Image.new("RGBA", (a.width + 2 * p, a.height + 2 * p), (0, 0, 0, 0)); q.paste(a, (p, p)); a = q
    al = a.getchannel("A").point(lambda v: 255 if v > 110 else 0).filter(ImageFilter.GaussianBlur(1))
    rgb = Image.composite(a.convert("RGB"), Image.new("RGB", a.size, (128, 128, 128)), al).filter(ImageFilter.MedianFilter(7))
    c = np.asarray(rgb, float)
    lum = c @ (.3, .59, .11)
    t = lum / 255
    f = np.clip(t * levels, 0, levels - .001); s = np.floor(f); fr = f - s
    step = (s + np.clip((fr - .42) / .16, 0, 1) * .999 + .30) / (levels + .1)
    if duo:
        g = np.clip(step, 0, 1)[..., None]
        c = np.array(duo[0]) * (1 - g) + np.array(duo[1]) * g
    else:
        c = c * (step / np.maximum(t, .03)).clip(.5, 1.9)[..., None]
        m = c.mean(2, keepdims=True); c = m + (c - m) * sat
    if shade:                                                           # raster w cieniach
        yy, xx = np.mgrid[0:a.height, 0:a.width]; z = 11
        u, v = (xx + yy) / z, (xx - yy) / z
        dot = np.hypot(u % 1 - .5, v % 1 - .5)
        lo = np.clip((.46 - t) * 1.5, 0, .5)
        c = np.where((dot < lo)[..., None], c * .62 + np.array(ink) * .20, c)
    blur = rgb.filter(ImageFilter.GaussianBlur(1.6))                    # kreska wewnątrz
    b = np.asarray(blur, float)
    gx, gy = np.zeros_like(lum), np.zeros_like(lum)
    for ch in range(3):
        y1, x1 = np.gradient(b[..., ch]); gx = np.maximum(gx, np.hypot(x1, y1))
    e = np.clip((gx - 9) / 9, 0, 1)
    e = np.asarray(Image.fromarray((e * 255).astype("u1")).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(.8)), float) / 255
    c = c * (1 - e[..., None] * .9) + np.array(ink) * e[..., None] * .9
    out = Image.fromarray(np.clip(c, 0, 255).astype("u1")).convert("RGBA"); out.putalpha(al)
    rim = al
    for _ in range(line // 2):
        rim = rim.filter(ImageFilter.MaxFilter(5))
    rim = rim.filter(ImageFilter.GaussianBlur(1.4))
    r = Image.new("RGBA", a.size, ink + (255,)); r.putalpha(rim); r.alpha_composite(out)
    return r


def put(im, a, cx, cy, halo=None, w=14, drop=None):
    """Wkleja scenkę środkiem w (cx, cy); halo = biała obwódka jak w naklejce, drop = płaski cień."""
    x, y = int(cx - a.width / 2), int(cy - a.height / 2)
    al = a.getchannel("A")
    if halo or drop:
        big = Image.new("L", im.size, 0); big.paste(al, (x, y))
        if drop:
            im.paste(drop, (0, 0), ImageChops.offset(big, 20, 22))
        if halo:
            m = big
            for _ in range(w // 4):
                m = m.filter(ImageFilter.MaxFilter(9))
            im.paste(halo, (0, 0), m.filter(ImageFilter.GaussianBlur(1.2)))
    im.paste(a.convert("RGB"), (x, y), al)


def word(im, xy, s, name, size, fill, width=None, rot=0, stroke=0, ink=INK, shadow=None, off=(8, 9), arc=0, skew=0.0, space=0, wear=0):
    """Napis środkiem w xy; width = nie szerszy niż; shadow = drugi kolor farby pod spodem; arc = wygięcie w łuk (px)."""
    f = font(name, size)
    D = ImageDraw.Draw(im)
    ln = lambda f: sum(D.textlength(c, font=f) + space for c in s) - space if space else D.textlength(s, font=f)
    while width and ln(f) > width and size > 14:
        size -= 2; f = font(name, size)
    w, h = int(ln(f)), int(size * 1.7)
    p = 60 + abs(arc)
    m = Image.new("L", (w + 2 * p, h + 2 * p), 0); o = Image.new("L", m.size, 0)
    x = p
    for c in (s if space else [s]):
        for q, st in ((m, 0), (o, stroke)):
            ImageDraw.Draw(q).text((x, p + h / 2), c, font=f, fill=255, anchor="lm", stroke_width=st)
        x += D.textlength(c, font=f) + space
    def warp(q):
        if arc:
            a = np.asarray(q); r = np.zeros_like(a)
            for i in range(a.shape[1]):
                t = 2 * i / a.shape[1] - 1
                r[:, i] = np.roll(a[:, i], int(arc * t * t - arc / 2))
            q = Image.fromarray(r)
        if skew:
            q = q.transform(q.size, Image.AFFINE, (1, skew, -skew * q.height / 2, 0, 1, 0), Image.BICUBIC)
        return q.rotate(rot, Image.BICUBIC, True) if rot else q
    m, o = warp(m), warp(o)
    if wear:
        n = (noise(int(size) + len(s), 5, *m.size) + noise(3 + len(s), 60, *m.size) * .8) > 1.15 - wear
        k = Image.fromarray(np.where(n, 0, 255).astype("u1")); m = ImageChops.multiply(m, k)
    at = (int(xy[0] - m.width / 2), int(xy[1] - m.height / 2))
    if shadow:
        im.paste(shadow, (at[0] + off[0], at[1] + off[1]), o)
    if stroke:
        im.paste(ink, at, o)
    im.paste(fill, at, m)
    return size


def title(im, xy, s, name, size, top, bottom=None, width=None, depth=16, side=None, ink=INK, stroke=8, rot=0, arc=0, skew=0.0, space=0, away=(.55, .85), wear=0, shine=.45):
    """Duży napis z głębią: wypełnienie w gradiencie, jasna krawędź u góry, bok liter (side) i kontur dookoła całości. Zwraca pudełko napisu."""
    f = font(name, size); D = ImageDraw.Draw(im); ln = lambda f: sum(D.textlength(c, font=f) + space for c in s) - space if space else D.textlength(s, font=f)
    while width and ln(f) > width and size > 14:
        size -= 2; f = font(name, size)
    w, h = int(ln(f)), int(size * 1.7); p = 70 + abs(arc) + depth; m = Image.new("L", (w + 2 * p, h + 2 * p), 0); x = p
    for c in (s if space else [s]):
        ImageDraw.Draw(m).text((x, p + h / 2), c, font=f, fill=255, anchor="lm"); x += D.textlength(c, font=f) + space
    b = m.getbbox(); t = np.clip((np.arange(m.height) - b[1]) / max(1, b[3] - b[1]), 0, 1)[:, None, None]; g = np.array(top) * (1 - t) + np.array(bottom or top) * t; a = np.asarray(m, float) / 255; e = max(2, int(size * .022))
    lit = np.clip(a - np.roll(a, e, 0), 0, 1)[..., None] * shine; dim = np.clip(a - np.roll(a, -e, 0), 0, 1)[..., None] * shine * .5; g = (g * (1 - lit) + 255 * lit) * (1 - dim); face = Image.fromarray(np.broadcast_to(g, a.shape + (3,)).clip(0, 255).astype("u1"))
    def warp(q):
        if arc:
            v = np.asarray(q); r = np.zeros_like(v)
            for i in range(v.shape[1]):
                k = 2 * i / v.shape[1] - 1; r[:, i] = np.roll(v[:, i], int(arc * k * k - arc / 2), 0)
            q = Image.fromarray(r)
        if skew:
            q = q.transform(q.size, Image.AFFINE, (1, skew, -skew * q.height / 2, 0, 1, 0), Image.BICUBIC)
        return q.rotate(rot, Image.BICUBIC, True) if rot else q
    m, face = warp(m), warp(face)
    if wear:
        k = (noise(int(size) + len(s), 5, *m.size) + noise(3 + len(s), 60, *m.size) * .8) > 1.15 - wear; m = ImageChops.multiply(m, Image.fromarray(np.where(k, 0, 255).astype("u1")))
    grow = lambda q, r: Image.fromarray((np.clip(distance(np.asarray(q)) - (-r) + .5, 0, 1) * 255).astype("u1")) if r else q
    def distance(v):
        from scipy.ndimage import distance_transform_edt
        return -distance_transform_edt(v < 128)
    body = Image.new("L", m.size, 0)
    for k in range(depth + 1):
        body = ImageChops.lighter(body, ImageChops.offset(m, int(k * away[0]), int(k * away[1])))
    at = (int(xy[0] - m.width / 2), int(xy[1] - m.height / 2)); im.paste(ink, at, grow(body, stroke))
    if depth:
        im.paste(side or tuple(int(v * .45) for v in (bottom or top)), at, body)
        im.paste(ink, at, grow(m, max(2, stroke // 3)))
    im.paste(face, at, m); q = m.getbbox(); return at[0] + q[0], at[1] + q[1], at[0] + q[2], at[1] + q[3]


def lines(im, x, y, rows, name, size, fill, gap=1.2, width=1000, anchor="m"):
    for s in rows:
        word(im, (x, y), s, name, size, fill, width); y += size * gap


def frame(im, m, w, color, r=0):
    ImageDraw.Draw(im).rounded_rectangle([m, m, W - m, H - m], r, outline=color, width=w)


def paper(im, seed, wear=1.0, creases=True, edge=CREAM, metal=False):
    """Papier po przejściach: ziarno, zagniecenia, przetarte brzegi i plama po kubku; metal = blacha z rdzą."""
    r = random.Random(seed)
    a = np.asarray(im, float)
    H, W = a.shape[:2]
    def noise(s, c): return globals()["noise"](s, c, W, H)
    a = a * (1 + .035 * noise(seed, 3)[..., None] + .05 * noise(seed + 1, 160)[..., None])
    yy, xx = np.mgrid[0:H, 0:W]
    dist = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)).astype(float)
    vig = np.clip(1 - dist / 260, 0, 1) ** 2 * .16 * wear
    a = a * (1 - vig[..., None]) + np.array((150, 104, 56)) * vig[..., None] * .55
    if creases and not metal:
        for fx, fy in ((None, .5), (.5, None)):
            q = (yy - H * fy + 5 * noise(seed + 4, 90)) if fy else (xx - W * fx + 5 * noise(seed + 5, 90))
            a = a * (1 + .10 * np.exp(-((q - 5) / 5) ** 2) - .13 * np.exp(-((q + 4) / 5) ** 2))[..., None]
            rub = (np.abs(q) < 3 + 5 * np.clip(noise(seed + 6, 24), 0, 1)) & (noise(seed + 7, 6) > .05)
            a[rub] = a[rub] * (1 - .65 * min(1, wear)) + np.array(edge) * .65 * min(1, wear)
    bite = dist + (13 * noise(seed + 2, 34) + 7 * noise(seed + 3, 8)) * min(1, max(.2, wear * 1.1 - .1))
    if metal:
        rust = np.clip((22 * wear + 16 * noise(seed + 8, 70) - bite) / 14, 0, 1)[..., None]
        a = a * (1 - rust) + (np.array((126, 66, 34)) * (1 + .25 * noise(seed + 9, 7)[..., None])) * rust
        for _ in range(26):                                             # rysy
            x, y, l, g = r.uniform(0, W), r.uniform(0, H), r.uniform(40, 260), r.uniform(-.5, .5)
            t = np.abs((yy - y) - g * (xx - x)) < 1.3
            t &= np.abs(xx - x) < l / 2
            a[t] = a[t] * .55 + 112
    else:
        e = np.clip((14 * wear - bite) / 5, 0, 1)[..., None]
        a = a * (1 - e) + np.array(edge) * .96 * e
    im = Image.fromarray(np.clip(a, 0, 255).astype("u1"))
    if metal:
        d = ImageDraw.Draw(im)
        for x in (62, W - 62):
            for y in (62, H - 62):
                d.ellipse([x - 23, y - 23, x + 23, y + 23], fill=(96, 92, 88)); d.ellipse([x - 18, y - 20, x + 16, y + 14], fill=(190, 188, 180)); d.line([(x - 12, y - 8), (x + 10, y + 6)], fill=(80, 76, 72), width=5)
    elif seed % 3 == 1:                                                 # ślad po kubku
        x, y, R = r.uniform(.17, .83) * W, r.uniform(.70, .86) * H, 120
        ring = np.exp(-((np.hypot(xx - x, yy - y) - R - 3 * noise(seed, 50)) / 6) ** 2) * np.clip(.35 + .5 * noise(seed + 11, 120), 0, .5)
        b = np.asarray(im, float); im = Image.fromarray((b * (1 - ring[..., None]) + np.array((112, 66, 34)) * ring[..., None]).astype("u1"))
    return im


def badge(im, x, y, r, fill, rows, ink=CREAM, spikes=0, rot=0):
    d = ImageDraw.Draw(im)
    if spikes:
        d.polygon([(x + (r if i % 2 else r * 1.16) * math.cos(math.pi * i / spikes), y + (r if i % 2 else r * 1.16) * math.sin(math.pi * i / spikes)) for i in range(2 * spikes)], fill=fill)
    else:
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)
    d.ellipse([x - r * .88, y - r * .88, x + r * .88, y + r * .88], outline=ink, width=5)
    n = len(rows)
    for i, (s, f, k) in enumerate(rows):
        word(im, (x, y + (i - (n - 1) / 2) * r * .46), s, f, r * k, ink, r * 1.5, rot=rot)


# --- plakaty -----------------------------------------------------------------------------------------------

def pracownik():
    im = base((244, 238, 222)); d = ImageDraw.Draw(im)
    for m, w, c in ((36, 14, NAVY), (62, 5, (190, 146, 60)), (78, 3, NAVY)):
        frame(im, m, w, c)
    word(im, (600, 200), "EMPLOYEE", "plakat", 128, NAVY, 960, shadow=(206, 180, 120), off=(6, 6)); word(im, (600, 335), "OF THE MONTH", "plakat", 128, NAVY, 960, shadow=(206, 180, 120), off=(6, 6))
    word(im, (600, 430), "for outstanding standing around", "maszyna", 42, INK, 900)
    x0, y0, x1, y1 = 250, 545, 950, 1270                                # złota rama
    for i, c in enumerate(((120, 82, 28), (214, 164, 66), (246, 212, 120), (190, 138, 48), (232, 186, 86), (120, 82, 28))):
        q = i * 11; d.rectangle([x0 - 62 + q, y0 - 62 + q, x1 + 62 - q, y1 + 62 - q], fill=c)
    for x in (x0 - 34, x1 + 34):
        for y in (y0 - 34, y1 + 34):
            for a in range(8):
                d.ellipse([x + 20 * math.cos(a * .785) - 13, y + 20 * math.sin(a * .785) - 13, x + 20 * math.cos(a * .785) + 13, y + 20 * math.sin(a * .785) + 13], fill=(246, 212, 120), outline=(150, 104, 36), width=3)
            d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=(190, 138, 48))
    g, _ = ink.scene("woda", (60, 14, 50), (255, 236, 190), sat=1.12); g = g.crop((90, 300, W - 90, 300 + (W - 180) * (y1 - y0) // (x1 - x0))).resize((x1 - x0, y1 - y0), Image.LANCZOS); im.paste(g, (x0, y0))
    word(im, (600, 1435), "Water Cooler", "pismo", 150, RED, 900)
    lines(im, 600, 1555, ("the only one who never took a break",), "maszyna", 40, INK); word(im, (780, 1665), "The Boss", "pismo", 84, NAVY, rot=6); d.line([(620, 1700), (940, 1700)], fill=INK, width=3); word(im, (400, 1665), "congrats!", "pedzel", 62, RED, rot=-4)
    return paper(im, 13)


def film():
    im, m = ink.scene("film", (30, 4, 24), (255, 170, 90), sky=((70, 6, 14), (150, 20, 20)), sat=1.2, hatch=.7, gain=1.4); im = ink.glow(im, 600, 560, 420, 300, (255, 70, 30), .55); clean = ink.rim(im, m, (255, 110, 50), 0, 12, .8); im = clean.copy()
    title(im, (600, 190), "COUCH 2", "plakat", 340, (255, 90, 50), (170, 14, 24), 1110, 26, (40, 2, 14), arc=-34, wear=.2); word(im, (600, 375), "This time it carries you.", "wysoki", 104, CREAM, 1000, stroke=6); im = ink.behind(im, clean, m); im = ink.fade(im, 1330, 1540, (10, 4, 12), .98)
    lines(im, 600, 1560, ("DIRECTED BY LENNY \"BAD BACK\" NOLAN   MUSIC BY LOOSE SPRING", "STARRING A COUCH   STUNTS BY DUANE AND THE KID", "SHOT ON SECURITY CAMERA"), "wysoki", 50, (214, 160, 140), 1.12, 1080); word(im, (600, 1738), "IN THEATERS FRIDAY. STREAMING BY SATURDAY.", "wysoki", 74, YEL, 1080); return paper(im, 21, .5, edge=(120, 100, 92))


def urlop():
    bg = base((40, 150, 196), (200, 236, 222)); bg = ink.glow(bg, 900, 420, 520, 420, (255, 226, 130), .8); d = ImageDraw.Draw(bg); d.ellipse([740, 270, 1060, 590], fill=(255, 236, 150))
    for x, y, k in ((230, 640, 1.3), (560, 520, .8), (1080, 760, .9)):
        for a, b, r in ((-90, 0, 50), (-30, -34, 66), (46, -14, 58), (104, 8, 40)):
            d.ellipse([x + (a - r) * k, y + (b - r) * k, x + (a + r) * k, y + (b + r * .8) * k], fill=(255, 250, 238))
    for j, c in enumerate(((30, 130, 168), (24, 116, 156), (40, 150, 176))):
        P = [(x, 930 + j * 66 + 12 * math.sin(x / 70 + j * 2)) for x in range(0, W + 20, 20)]; d.polygon([(0, H)] + P + [(W, H)], fill=c); d.line(P, fill=(190, 236, 238), width=7, joint="curve")
    im, m = ink.scene("plaza", (90, 50, 100), (255, 244, 200), bg=bg, sat=1.15); clean = im; im = clean.copy(); title(im, (590, 215), "VACATION!", "pismo", 340, CREAM, YEL, 1080, 20, RED, rot=5, stroke=10); im = ink.behind(im, clean, m); word(im, (730, 425), "you've earned nothing", "pedzel", 92, CREAM, 800, rot=4, stroke=7, ink=NAVY); d = ImageDraw.Draw(im)
    d.polygon([(0, 1530), (W, 1470), (W, H), (0, H)], fill=RED); d.line([(0, 1530), (W, 1470)], fill=CREAM, width=14); word(im, (600, 1610), "request pending until 2031", "gruby", 90, CREAM, 1080, rot=2.4); word(im, (600, 1725), "(the boss went. twice.)", "pedzel", 76, YEL, 900, rot=2); return paper(im, 34, .5)


def disco():
    im, m = ink.scene("disco", (50, 16, 100), (255, 226, 250), sky=((50, 20, 90), (150, 30, 120)), sat=1.25, gain=.82); im = ink.beams(im, 600, 470, 12, (255, 200, 250), .1, 3.04, k=.55, width=.045); clean = im; d = ImageDraw.Draw(im); r = random.Random(3)
    for i in range(46):
        x, y, s = r.uniform(60, W - 60), r.uniform(430, 1240), r.uniform(8, 24); d.polygon([(x, y - s), (x + s * .2, y - s * .2), (x + s, y), (x + s * .2, y + s * .2), (x, y + s), (x - s * .2, y + s * .2), (x - s, y), (x - s * .2, y - s * .2)], fill=((255, 240, 180), (255, 150, 220), (150, 240, 255))[i % 3])
    clean = im; im = clean.copy(); title(im, (600, 180), "DISCO LIFT", "gruby", 280, (255, 236, 130), (255, 110, 170), 1130, 22, (110, 20, 120), arc=-44); word(im, (600, 365), "feat. Grandma Wanda on bass", "pismo", 104, CREAM, 1000, stroke=8, ink=(60, 16, 90)); im = ink.behind(im, clean, m); im = ink.fade(im, 1400, 1560, (32, 10, 54), .97)
    title(im, (600, 1580), "THE \"LIFT ME UP\" TOUR", "wysoki", 150, YEL, ORANGE, 1060, 8, (120, 20, 90), stroke=0, ink=(32, 10, 54)); word(im, (600, 1715), "LOBBY  *  STAIRWELL  *  2ND FLOOR (IF WE MAKE IT)", "wysoki", 66, CREAM, 1080); return paper(im, 42, .5)


def chrapanie():
    bg = base((36, 60, 110), (120, 170, 200)); bg = ink.beams(bg, 600, -100, 9, (255, 240, 190), .6, 2.55, k=.6, width=.06); im, m = ink.scene("chrapie", (40, 40, 90), (255, 244, 200), bg=bg, sat=1.12); d = ImageDraw.Draw(im); r = random.Random(6)
    for i in range(90):
        x, y, a, s = r.uniform(0, W), r.uniform(380, 1500), r.uniform(0, 3.14), r.uniform(8, 18); d.polygon([(x + s * math.cos(a), y + s * math.sin(a)), (x - s * .5 * math.sin(a), y + s * .5 * math.cos(a)), (x - s * math.cos(a), y - s * math.sin(a)), (x + s * .5 * math.sin(a), y - s * .5 * math.cos(a))], fill=(YEL, RED, CREAM, (110, 210, 200))[i % 4])
    im = ink.behind(im, ink.scene("chrapie", (40, 40, 90), (255, 244, 200), bg=bg, sat=1.12)[0], m); title(im, (600, 160), "TOP 3 IN", "wojsko", 190, CREAM, None, 900, 14, NAVY); title(im, (600, 345), "SNORING", "wojsko", 270, YEL, ORANGE, 1090, 20, (120, 40, 20))
    for x, y, s, q in ((720, 520, 90, 12), (820, 440, 130, 20), (330, 660, 70, -10), (270, 590, 96, -16), (960, 740, 60, 10)):
        title(im, (x, y), "Z", "komiks", s * 1.5, CREAM, (180, 220, 240), None, 8, NAVY, stroke=6, rot=q)
    for x, y, n, db, c in ((600, 1180, "1", "104 dB", CREAM), (222, 1290, "2", "71 dB", INK), (978, 1370, "3", "12 dB", CREAM)):
        word(im, (x, y), n, "wojsko", 210, c, stroke=0); word(im, (x, y + 128), db, "wojsko", 66, c, 300)
    d = ImageDraw.Draw(im); d.rectangle([0, 1520, W, H], fill=INK); d.rectangle([0, 1520, W, 1536], fill=YEL);
    for x, n in ((222, "Duane"), (600, "Lenny"), (978, "The Kid")):
        word(im, (x, 1600), n, "pismo", 104, YEL, 340)
    word(im, (600, 1698), "Lenny is classified as heavy machinery", "maszyna", 46, CREAM, 1040); word(im, (900, 1758), "appeal denied", "pedzel", 56, (240, 100, 80), 400, rot=3); return paper(im, 55, .5, creases=False)


def zmywanie():
    im = base((250, 246, 232)); d = ImageDraw.Draw(im)
    for y in range(400, H, 62):
        d.line([(0, y), (W, y)], fill=(190, 212, 226), width=3)
    d.line([(120, 0), (120, H)], fill=(232, 150, 150), width=4)
    word(im, (610, 150), "DISH DUTY", "gruby", 130, TEAL, 980, shadow=YEL, off=(6, 7)); word(im, (620, 280), "yes, a mug is also a dish", "pedzel", 72, RED, 900, rot=-1.5)
    x0, xs, y0, rh = 70, (400, 546, 692, 838, 984), 400, 176
    cols = (YEL, (232, 140, 90), (110, 180, 200), (150, 190, 110))
    d.rounded_rectangle([x0, y0, 1130, y0 + 90 + 4 * rh], 12, fill=(255, 253, 244), outline=INK, width=7); d.rectangle([x0 + 4, y0 + 4, 1126, y0 + 90], fill=TEAL)
    for x, t in zip(xs, ("MO", "TU", "WE", "TH", "FR")):
        word(im, (x + 62, y0 + 48), t, "wysoki", 76, CREAM)
    for j, n in enumerate(("Lenny", "Duane", "The Kid", "The Boss")):
        y = y0 + 90 + j * rh; d.line([(x0, y), (1130, y)], fill=INK, width=5); d.rectangle([x0 + 5, y + 3, xs[0] - 12, y + rh - 3], fill=cols[j]); word(im, ((x0 + xs[0]) / 2 - 4, y + rh / 2), n, "pedzel", 90, INK, 300)
        for i, x in enumerate(xs):
            d.line([(x - 12, y0), (x - 12, y0 + 90 + 4 * rh)], fill=INK, width=4); cx, cy = x + 58, y + rh / 2
            if j == 2:
                d.line([(cx - 36, cy + 4), (cx - 8, cy + 36), (cx + 42, cy - 36)], fill=GREEN, width=16, joint="curve")
            elif j < 2 and (i + j) % 4 != 1:
                d.line([(cx - 32, cy - 32), (cx + 34, cy + 30)], fill=RED, width=15); d.line([(cx + 34, cy - 34), (cx - 30, cy + 34)], fill=RED, width=15)
            elif j < 2:
                word(im, (cx, cy), ("bad back", "asleep")[j], "pedzel", 56, NAVY, rot=8)
    word(im, (780, y0 + 90 + 3.5 * rh), "excused, he owns the place", "pedzel", 88, RED, 640, rot=-3)
    d.polygon([(330 + (300 if i % 2 else 236) * math.cos(math.pi * i / 16), 1560 + (212 if i % 2 else 170) * math.sin(math.pi * i / 16)) for i in range(32)], fill=YEL, outline=INK); a = art("chrapie", width=330); put(im, a, 330, 1690 - a.height / 2, halo=CREAM, w=8)
    for i in range(4):                                                  # umyte talerze lśnią
        x, y = 92 + i * 34, 1712 - i * 20; d.ellipse([x - 78, y - 20, x + 78, y + 26], fill=(236, 246, 244) if i % 2 else (150, 206, 200), outline=INK, width=6); d.ellipse([x - 46, y - 10, x + 46, y + 12], outline=INK, width=4)
    for x, y, q in ((560, 1430, 26), (600, 1500, 16), (110, 1420, 22)):
        d.polygon([(x, y - q), (x + q * .25, y - q * .25), (x + q, y), (x + q * .25, y + q * .25), (x, y + q), (x - q * .25, y + q * .25), (x - q, y), (x - q * .25, y - q * .25)], fill=TEAL)
    word(im, (830, 1500), "Kid,", "pedzel", 110, GREEN, rot=4); word(im, (830, 1610), "you're the best", "pedzel", 104, GREEN, 560, rot=4); word(im, (820, 1710), "(and only)", "pedzel", 64, INK, rot=3)
    return paper(im, 60)


def pierogi():
    im = base((252, 226, 112), (246, 210, 84)); d = ImageDraw.Draw(im)
    word(im, (600, 180), "WHO ATE", "pedzel", 190, INK, 1000, rot=2); word(im, (600, 370), "MY DUMPLINGS?!", "pedzel", 210, RED, 1080, rot=2); d.line([(110, 480), (600, 462), (1090, 440)], fill=RED, width=12, joint="curve"); d.line([(180, 505), (1000, 474)], fill=RED, width=8)
    d.ellipse([196, 596, 1036, 906], fill=(206, 168, 60))                                     # cień, talerz z rantem, samotny pieróg
    for q, c in ((0, INK), (9, (250, 250, 246)), (40, (206, 222, 230)), (47, (244, 248, 248)), (112, (176, 200, 212)), (120, (228, 238, 240))):
        d.ellipse([180 + q, 550 + q * .42, 1020 - q, 860 - q * .42], fill=c)
    for i in range(18):                                                 # wzorek na rancie
        t = math.tau * i / 18; x, y = 600 + 345 * math.cos(t), 705 + 124 * math.sin(t); d.ellipse([x - 13, y - 7, x + 13, y + 7], fill=(70, 120, 176) if i % 2 else RED)
    d.ellipse([440, 716, 780, 790], fill=(172, 190, 196)); top = [(420 + 360 * i / 24, 752 - 168 * math.sin(math.pi * i / 24) ** .8) for i in range(25)]; low = [(780 - 360 * i / 24, 752 + 26 * math.sin(math.pi * i / 24)) for i in range(25)]
    d.polygon(top + low, fill=(250, 232, 186)); d.polygon([(x, y + 34) if 0 < i < 24 else (x, y) for i, (x, y) in enumerate(top)][3:22] + [(x, y - 8) for x, y in low][3:22], fill=(240, 212, 158)); d.line(top + low + [top[0]], fill=INK, width=10, joint="curve")
    for i in range(2, 23, 2):                                           # falbanka
        x, y = top[i]; c = (x + (600 - x) * .12, y + 40); d.line([(x, y), c], fill=INK, width=6)
    for x in (560, 640):
        d.ellipse([x - 20, 640, x + 20, 684], fill=(255, 255, 250), outline=INK, width=5); d.ellipse([x - 6, 656, x + 10, 676], fill=INK)
    d.line([(532, 628), (578, 640)], fill=INK, width=9); d.line([(668, 628), (622, 640)], fill=INK, width=9); d.line([(536, 716), (566, 696), (600, 704), (634, 696), (664, 716)], fill=(80, 46, 30), width=20, joint="curve")
    for x, y, q in ((330, 740, 11), (352, 778, 7), (850, 700, 12), (880, 742, 8), (820, 772, 9)):
        d.ellipse([x - q, y - q * .7, x + q, y + q * .7], fill=(214, 170, 96), outline=(150, 100, 50), width=3)
    for y, s, c, k, r in ((960, "Me. It was great.", (38, 96, 160), 130, -2), (1090, "SIGN IT, COWARD", RED, 120, 1), (1215, "no.", (38, 96, 160), 130, -4), (1340, "that was my food for the WEEK", RED, 96, 1), (1450, "can confirm, lasted 10 minutes", GREEN, 84, -1), (1560, "how much for my silence? ~ Grandma", (130, 50, 120), 80, 1)):
        word(im, (600, y), s, "pedzel", k, c, 1040, rot=r)
    word(im, (320, 1690), "+1", "pedzel", 120, INK, rot=8); word(im, (520, 1685), "+1", "pedzel", 90, GREEN, rot=-10); word(im, (880, 1690), "complaint no. 47", "maszyna", 58, INK, rot=-3)
    return paper(im, 73, .9, edge=(252, 240, 180))


def zdjecie():
    im = base((250, 247, 238)); s, m = ink.scene("ekipa", (60, 50, 100), (255, 240, 200), sky=((84, 164, 206), (226, 236, 214)), sat=1.1); x0, y0, x1, y1 = 56, 56, W - 56, 1330; im.paste(s.crop((90, 130, W - 90, 130 + int((W - 180) * (y1 - y0) / (x1 - x0)))).resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0)); d = ImageDraw.Draw(im); d.rectangle([x0 - 3, y0 - 3, x1 + 3, y1 + 3], outline=(196, 188, 172), width=6)
    t = Image.new("RGBA", (330, 96), (250, 226, 150, 170)); t = t.rotate(-32, Image.BICUBIC, True); im.paste(t.convert("RGB"), (-70, -60), t.getchannel("A")); im.paste(t.convert("RGB").transpose(Image.FLIP_LEFT_RIGHT), (W - 240, -60), t.getchannel("A").transpose(Image.FLIP_LEFT_RIGHT))
    word(im, (600, 1450), "Our first couch.", "pedzel", 160, INK, 1040, rot=2); word(im, (600, 1595), "Delivered!", "pedzel", 176, RED, 1000, rot=2); word(im, (600, 1725), "(wrong address, but still)", "pedzel", 84, NAVY, 1000, rot=1); return paper(im, 80, .4, creases=False)


def kask():
    bg = base((250, 200, 60), (240, 140, 40)); bg = ink.beams(bg, 600, 1000, 26, (255, 240, 160), 0, math.tau, k=.7, width=.045); im, m = ink.scene("kask", (40, 30, 90), (255, 244, 200), bg=bg, sat=1.15); d = ImageDraw.Draw(im)
    for x, y, a in ((330, 760, 2.6), (860, 700, .5), (600, 640, 1.5), (760, 660, 1.0), (440, 690, 2.1)):
        for q in (-.25, 0, .25):
            c, s = math.cos(a + q), -math.sin(a + q); d.line([(x + 30 * c, y + 30 * s), (x + 110 * c, y + 110 * s)], fill=RED, width=14)
    clean = im; im = clean.copy(); title(im, (600, 480), "HELMETS GO", "plakat", 250, CREAM, YEL, 1120, 18, NAVY); im = ink.fade(im, 1280, 1420, NAVY, .96); title(im, (600, 1400), "ON YOUR HEAD", "plakat", 230, (255, 120, 70), RED, 1110, 16, (90, 14, 30)); d = ImageDraw.Draw(im)
    word(im, (600, 1575), "Not your knee. Not the water heater.", "pismo", 104, YEL, 1080); word(im, (600, 1710), "SAFETY DEPT.  (LENNY)", "wysoki", 90, CREAM, 900); return paper(im, 91, .5, creases=False)


def nogi():
    bg = base((248, 232, 200)); d = ImageDraw.Draw(bg); d.polygon([(90, 560), (1010, 470), (1120, 1380), (150, 1400)], fill=(238, 156, 96)); dots(bg, (60, 560, 1140, 1100), (248, 200, 150), 30, "up"); im, m = ink.scene("niesie", (110, 50, 70), (255, 240, 206), bg=bg, sat=1.1); d = ImageDraw.Draw(im)
    for x, y, r in ((985, 640, 30), (1055, 720, 10), (1010, 560, 50), (930, 520, 66)):
        t = Image.new("RGBA", (90, 90), (0, 0, 0, 0)); q = ImageDraw.Draw(t); q.polygon([(45, 6), (66, 56), (24, 56)], fill=NAVY + (255,)); q.ellipse([21, 38, 69, 84], fill=NAVY + (255,)); q.ellipse([32, 50, 56, 74], fill=(150, 206, 226, 255)); t = t.rotate(-r); im.paste(t.convert("RGB"), (x, y), t.getchannel("A"))
    clean = im; im = clean.copy(); title(im, (600, 180), "LIFT WITH YOUR LEGS!", "komiks", 250, NAVY, (44, 84, 140), 1090, 12, ORANGE, rot=4, skew=.1, ink=CREAM); im = ink.behind(im, clean, m); word(im, (400, 335), "You have one spine.", "pismo", 104, NAVY, 900, rot=4, stroke=7, ink=CREAM); word(im, (790, 420), "There are many fridges.", "pismo", 92, RED, 800, rot=4, stroke=7, ink=CREAM)
    d = ImageDraw.Draw(im); d.rectangle([0, 1530, W, H], fill=ORANGE); d.rectangle([0, 1530, W, 1546], fill=NAVY); word(im, (510, 1635), "YOUR SPINE IS OUT OF WARRANTY", "wysoki", 106, CREAM, 900); word(im, (500, 1735), "tested on Duane", "pedzel", 76, NAVY); badge(im, 1060, 1665, 104, NAVY, (("OSHA", "plakat", .5), ("above", "wysoki", .32), ("all", "wysoki", .32))); return paper(im, 100, 1.0)


def dostawa():
    bg = base((30, 120, 130), (250, 206, 130)); bg = ink.glow(bg, 700, 1100, 700, 380, (255, 220, 130), .7); d = ImageDraw.Draw(bg); r = random.Random(5)
    for i in range(16):
        a = math.tau * i / 16; d.polygon([(620, 1000), (620 + 2400 * math.cos(a), 1000 + 2400 * math.sin(a)), (620 + 2400 * math.cos(a + .07), 1000 + 2400 * math.sin(a + .07))], fill=(255, 240, 200) if i % 2 else (60, 156, 156))
    im, m = ink.scene("dostawa", (40, 30, 90), (255, 240, 200), bg=bg, sat=1.15); d = ImageDraw.Draw(im)
    for i in range(34):                                                 # kurz i pęd
        x, y, s = r.uniform(0, 620), r.uniform(1230, 1400), r.uniform(26, 90); d.ellipse([x - s, y - s * .7, x + s, y + s * .7], fill=(236, 214, 178) if i % 3 else (214, 186, 150))
    clean = im; im = clean.copy(); title(im, (600, 175), "NEW DELIVERY", "gruby", 250, CREAM, YEL, 1130, 22, RED, arc=-30, rot=2); im = ink.behind(im, clean, m); word(im, (840, 1370), "after every job", "pismo", 124, YEL, 700, stroke=9, rot=8); badge(im, 180, 560, 140, RED, (("WHAT'S", "plakat", .40), ("INSIDE?", "plakat", .40)), spikes=18, rot=8)
    d = ImageDraw.Draw(im); d.polygon([(0, 1500), (W, 1450), (W, H), (0, H)], fill=INK); d.line([(0, 1500), (W, 1450)], fill=YEL, width=14); word(im, (600, 1600), "The driver has no idea either.", "plakat", 104, YEL, 1080, rot=1); word(im, (600, 1722), "complaints: ask the previous driver", "maszyna", 52, CREAM, 1060); return paper(im, 111, .5)


def wypadek():
    im = base((206, 200, 188)); d = ImageDraw.Draw(im)
    t = Image.new("L", (W, H), 0); q = ImageDraw.Draw(t)
    for i in range(-20, 24):
        q.polygon([(i * 130, 0), (i * 130 + 65, 0), (i * 130 + 65 + H, H), (i * 130 + H, H)], fill=255)
    im.paste(YEL, (0, 0, W, H)); im.paste(INK, (0, 0), t); d = ImageDraw.Draw(im)
    d.rounded_rectangle([78, 78, W - 78, H - 78], 26, fill=(214, 208, 196)); d.rounded_rectangle([78, 78, W - 78, 520], 26, fill=YEL); d.rectangle([78, 480, W - 78, 520], fill=YEL); d.line([(78, 524), (W - 78, 524)], fill=INK, width=10)
    word(im, (600, 210), "DAYS WITHOUT", "szablon", 190, INK, 960, wear=.3); word(im, (600, 390), "ACCIDENT", "szablon", 200, INK, 980, wear=.3)
    for i, c in enumerate("000"):                                       # licznik z klapkami
        x = 330 + i * 270; d.rounded_rectangle([x - 122, 580, x + 122, 880], 16, fill=(70, 70, 74)); d.rounded_rectangle([x - 108, 594, x + 108, 866], 10, fill=(246, 243, 232)); word(im, (x, 734), c if i == 2 else "", "wojsko", 270, RED if i == 2 else INK); d.line([(x - 108, 730), (x + 108, 730)], fill=(120, 116, 110), width=5)
        for s in (-1, 1):
            d.rounded_rectangle([x + s * 110 - 12, 706, x + s * 110 + 12, 754], 4, fill=(150, 150, 150), outline=INK, width=3)
    word(im, (600, 955), "RECORD: UNTIL LUNCH", "szablon", 88, INK, 960); q, _ = ink.scene("wypadek", (60, 44, 80), (255, 240, 206), sat=1.05); q = q.crop((60, 560, W - 60, 560 + 1080 * 620 // 1044)).resize((W - 156, 620), Image.LANCZOS); im.paste(q, (78, 1010)); d.line([(78, 1010), (W - 78, 1010)], fill=INK, width=8)
    title(im, (300, 1130), "THUD!", "komiks", 170, (255, 110, 70), RED, None, 10, INK, rot=10, stroke=7, ink=CREAM); d.rounded_rectangle([78, 1620, W - 78, H - 78], 26, fill=INK); word(im, (600, 1672), "Lenny, stop counting out loud.", "pedzel", 66, YEL, 960)
    return paper(im, 121, 1.2, metal=True)


def szef():
    bg = base((120, 14, 24), (214, 60, 40)); bg = ink.beams(bg, 600, 760, 22, (255, 130, 80), 0, math.tau, k=.6, width=.06); im, m = ink.scene("szef", bg=bg, duo=((44, 10, 22), (252, 226, 184)), levels=5, ink=(30, 8, 16), hatch=.7, gain=1.1); clean = im; im = clean.copy(); title(im, (600, 175), "BOSS IS", "plakat", 230, CREAM, (246, 206, 150), 1100, 18, (60, 6, 16)); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1240, 1400, (34, 10, 20), .95); title(im, (600, 1400), "WATCHING", "plakat", 290, YEL, ORANGE, 1110, 20, (120, 20, 20)); word(im, (600, 1590), "Even from the yacht.", "pismo", 134, CREAM, 1040); word(im, (600, 1715), "MOSTLY THE REGISTER", "wysoki", 110, YEL, 1000); frame(im, 30, 8, (246, 206, 150)); return paper(im, 131, .8, edge=(236, 214, 190))


def kalendarz():
    im = base((250, 244, 230)); d = ImageDraw.Draw(im); g, _ = ink.scene("miss", (120, 40, 80), (255, 236, 210), sat=1.1); g = g.crop((0, 640, W, 640 + 1200 * 860 // 1100)).resize((W - 100, 860), Image.LANCZOS); im.paste(g, (50, 120)); d.rectangle([50, 120, W - 50, 980], outline=CREAM, width=6)
    d.polygon([(50, 160), (430, 160), (390, 214), (430, 268), (50, 268)], fill=RED); word(im, (222, 214), "Miss July", "pismo", 72, CREAM); word(im, (830, 210), "Pink Brenda", "pismo", 104, (120, 30, 44), 560); word(im, (850, 296), "3 seats, beech legs, likes ground floors", "maszyna", 34, (120, 30, 44), 540)
    d.rectangle([0, 0, W, 84], fill=(70, 74, 84))
    for i in range(17):
        x = 60 + i * 67; d.ellipse([x - 13, 50, x + 13, 76], fill=(24, 24, 30)); d.arc([x - 13, 14, x + 13, 74], 180, 60, fill=(206, 210, 216), width=7)
    word(im, (600, 1070), "COUCH OF THE MONTH", "plakat", 100, NAVY, 1060)
    for i, t in enumerate(("MO", "TU", "WE", "TH", "FR", "SA", "SU")):
        x = 150 + i * 150; d.rounded_rectangle([x - 66, 1150, x + 66, 1212], 8, fill=RED if i == 6 else NAVY); word(im, (x, 1183), t, "wysoki", 56, CREAM)
    for n in range(31):
        i, j = (n + 2) % 7, (n + 2) // 7; x, y = 150 + i * 150, 1265 + j * 96; d.rounded_rectangle([x - 66, y - 42, x + 66, y + 44], 8, fill=(255, 252, 244), outline=(190, 180, 164), width=3); word(im, (x - 30, y - 8), str(n + 1), "wysoki", 54, RED if i == 6 else INK)
        if n < 11:
            d.line([(x - 50, y + 34), (x + 54, y - 32)], fill=(90, 110, 160), width=6)
        if n + 1 in (14, 19, 24, 30):
            word(im, (x + 22, y + 20), {14: "payday?", 19: "vacation NO", 24: "boiler!", 30: "payday!"}[n + 1], "pedzel", 32, RED, rot=8)
        if n + 1 == 12:
            d.ellipse([x - 60, y - 44, x + 60, y + 46], outline=RED, width=8)
    return paper(im, 142, .7, creases=False)


def taniec():
    bg = base((70, 16, 60), (190, 40, 80)); d = ImageDraw.Draw(bg)
    for i in range(13):                                                 # kurtyna
        x = i * 100; c = (130, 20, 50) if i % 2 else (168, 32, 62); d.rectangle([x, 0, x + 100, 1300], fill=c); d.rectangle([x + 70, 0, x + 100, 1300], fill=tuple(int(v * .7) for v in c))
    bg = ink.glow(bg, 600, 820, 460, 460, (255, 220, 150), .75); d = ImageDraw.Draw(bg); d.ellipse([150, 380, 1050, 1280], outline=(255, 214, 130), width=12); d.ellipse([186, 416, 1014, 1244], fill=(250, 196, 120)); im, m = ink.scene("taniec", (90, 20, 80), (255, 240, 200), bg=bg, sat=1.12); d = ImageDraw.Draw(im)
    for x, y, k, c in ((150, 620, 1.7, YEL), (1060, 700, 1.4, YEL), (110, 1050, 1.2, CREAM), (1110, 1060, 1.5, CREAM), (930, 500, 1.1, CREAM)):
        for q, e in ((INK, 7), (c, 0)):
            d.ellipse([x - 34 * k - e, y - 22 * k - e, x + 22 * k + e, y + 22 * k + e], fill=q); d.rectangle([x + 12 * k - e, y - 130 * k - e, x + 22 * k + e, y], fill=q); d.polygon([(x + 12 * k - e, y - 130 * k - e), (x + 70 * k + e, y - 96 * k - e), (x + 70 * k + e, y - 60 * k + e), (x + 12 * k - e, y - 96 * k + e)], fill=q)
    clean = im; im = clean.copy(); title(im, (600, 160), "DANCE LESSONS", "kino", 210, (255, 236, 170), (230, 160, 80), 1110, 10, (80, 10, 50), stroke=7); title(im, (600, 345), "with a Fridge", "pismo", 230, CREAM, (255, 200, 190), 1040, 14, (130, 20, 60), rot=2, stroke=9); im = ink.behind(im, clean, m); d = ImageDraw.Draw(im)
    d.rectangle([0, 1450, W, H - 170], fill=(48, 12, 44)); d.rectangle([0, 1450, W, 1464], fill=(255, 214, 130)); word(im, (600, 1545), "She leads. You don't argue.", "gruby", 86, YEL, 1080)
    for i in range(8):                                                  # paski do oderwania
        x = i * 150; d.rectangle([x, H - 170, x + 150, H], fill=(255, 250, 236)); d.line([(x, H - 170), (x, H)], fill=(130, 120, 110), width=5)
        if i in (2, 5):
            d.rectangle([x + 4, H - 164 + (i % 3) * 10, x + 150, H], fill=(120, 96, 76))
        else:
            word(im, (x + 75, H - 100), "Lenny", "pedzel", 52, INK); word(im, (x + 75, H - 50), "knock 2x", "maszyna", 28, RED)
    return paper(im, 153, .5)


def klub(k):
    """Dwa plakaty do klubu (pole 392 x 484 w atlasie klub) -> plakaty/klub_<k>.jpg."""
    if k == 0:
        im, m = ink.scene("techno", (40, 14, 100), (255, 226, 250), sat=1.25); im = ink.beams(im, 200, 300, 3, (255, 80, 200), .7, 1.5, k=.7, width=.07); im = ink.beams(im, 1000, 300, 3, (70, 220, 255), 1.65, 2.45, k=.7, width=.07, seed=3); clean = im; im = clean.copy()
        title(im, (600, 480), "TECHNO", "wojsko", 340, (255, 240, 110), (255, 120, 170), 1060, 24, (110, 16, 120), stroke=12); im = ink.behind(im, clean, m); im = ink.fade(im, 1330, 1480, (26, 10, 48), .97); word(im, (600, 1500), "FOR DIVORCED DADS", "wysoki", 170, CREAM, 1080); word(im, (600, 1640), "ends at 10 pm sharp", "pismo", 120, YEL, 1040)
    else:
        im, m = ink.scene("ostatnia", (80, 20, 60), (255, 236, 180), sat=1.2); im = ink.beams(im, 600, 1050, 20, (255, 190, 90), 0, math.tau, k=.35, width=.05); clean = im; im = clean.copy()
        title(im, (600, 430), "THE LAST", "plakat", 230, CREAM, (255, 214, 150), 1060, 16, (110, 20, 30)); title(im, (600, 650), "NIGHT", "plakat", 320, YEL, ORANGE, 1060, 22, (110, 20, 30)); im = ink.behind(im, clean, m); im = ink.fade(im, 1430, 1570, (60, 14, 30), .96); word(im, (600, 1610), "(again)", "pedzel", 190, CREAM)
    im = im.crop((0, 250, W, 250 + W * 484 // 392)); return paper(im, 300 + k, .6)


LIST = [pracownik, film, urlop, disco, chrapanie, zmywanie, pierogi, zdjecie, kask, nogi, dostawa, wypadek, szef, kalendarz, taniec]


# --- tabliczki (pola 4 x 4 po 1024 px, napis w środkowych 983 x 655 px: gear.CROP) -------------------------

SW, SH = 1474, 983


def plate(rows, bg, style="blacha", pic=None, seed=1, light=None):
    """Tabliczka. rows = [(tekst, krój, rozmiar, kolor, y[, x])], pic = (scenka, wysokość, x, y); napisy zajmują miejsce obok obrazka."""
    im = Image.new("RGB", (SW, SH), bg); d = ImageDraw.Draw(im)
    lt = light or tuple(min(255, int(v * 1.14 + 10)) for v in bg)
    dk = tuple(int(v * .72) for v in bg)
    if style == "deska":
        for i in range(4):
            y = i * SH / 4
            d.rectangle([0, y, SW, y + SH / 4], fill=tuple(int(v * (.94 + .05 * (i * 7 % 3))) for v in bg)); d.line([(0, y), (SW, y)], fill=dk, width=9)
            for k in range(7):
                q = y + 18 + k * 33; d.line([(x, q + 7 * math.sin(x / 190 + i * 2 + k * .4)) for x in range(0, SW + 30, 30)], fill=tuple(int(v * .88) for v in bg), width=4)
    elif style == "tablica":
        n = globals()["noise"](seed, 70, SW, SH)[..., None]; im = Image.fromarray(np.clip(np.array(bg) * (1 + .14 * n) + 6 * n, 0, 255).astype("u1")); d = ImageDraw.Draw(im)
    elif style == "papier":
        for y in range(120, SH, 74):
            d.line([(0, y), (SW, y)], fill=(196, 214, 222), width=3)
    else:
        rays(im, SW * (pic[2] if pic else .5), SH * .55, 22, lt, alpha=170)
        dots(im, (0, int(SH * .55), SW, SH), dk, 26, "down", .42)
        d.rounded_rectangle([34, 34, SW - 34, SH - 34], 34, outline=CREAM if sum(bg) < 470 else INK, width=11); d.rounded_rectangle([56, 56, SW - 56, SH - 56], 22, outline=CREAM if sum(bg) < 470 else INK, width=3)
    lo, hi = 80, SW - 80
    if pic:
        a = art(pic[0], height=pic[1]) if len(pic) < 5 else art(pic[0], width=pic[4]); put(im, a, SW * pic[2], SH * pic[3], halo=CREAM, w=9)
        e = SW * pic[2] + (a.width / 2 + 14) * (1 if pic[2] < .5 else -1)
        lo, hi = (e, hi) if pic[2] < .5 else (lo, e)
        if len(pic) > 5:
            lo, hi = 80, SW - 80
    dark = sum(bg) < 470
    for t, f, k, c, y, *x in rows:
        word(im, (SW * x[0] if x else (lo + hi) / 2, SH * y), t, f, k, c, hi - lo - 20, shadow=None if f in ("pedzel", "maszyna") or style == "tablica" else ((14, 16, 26) if dark else (255, 250, 236)), off=(6, 7), wear=.22 if style in ("deska", "blacha") and k > 120 else 0)
    if style == "papier":
        return paper(im, seed, .8)
    if style == "tablica":
        return paper(im, seed, .2, creases=False, edge=(60, 70, 74))
    return paper(im, seed, .75, creases=False, metal=style == "blacha", edge=(190, 140, 84))


WHITE, WOOD, SLATE, BLUE = (244, 240, 226), (206, 150, 92), (42, 58, 64), (36, 92, 150)
SKLEP = {
    0: lambda: plate([("THE SHOP", "gruby", 330, YEL, .30), ("NO REFUNDS", "gruby", 270, CREAM, .60), ("You Break It, We Bill It", "pismo", 104, CREAM, .84)], NAVY, "blacha", None, 2),
    1: lambda: plate([("CASH", "plakat", 330, INK, .34), ("self-checkout, trust issues", "wysoki", 118, RED, .65), ("(and cameras)", "pedzel", 104, INK, .82)], YEL, "blacha", ("kamera", 430, .20, .50), 5),
    2: lambda: plate([("SALE", "komiks", 230, CREAM, .22), ("-0%", "plakat", 400, YEL, .53), ("same price, bigger sign", "pismo", 120, CREAM, .83)], RED, "blacha", None, 7),
    3: lambda: plate([("BOILER", "wojsko", 300, RED, .27), ("NOT FOR SALE", "wysoki", 200, INK, .57), ("seriously, stop asking", "pedzel", 104, NAVY, .81)], WHITE, "blacha", None, 11),
    7: lambda: plate([("SURVEILLANCE", "wojsko", 200, CREAM, .25), ("24/7", "wojsko", 270, YEL, .53), ("(once Lenny plugs it in)", "pedzel", 100, CREAM, .80)], NAVY, "blacha", ("kamera", 470, .21, .52), 14),
    8: lambda: plate([("WIPE YOUR", "szablon", 300, (232, 208, 160), .27), ("BOOTS", "szablon", 320, (232, 208, 160), .57), ("the dog's too", "pedzel", 130, (232, 208, 160), .84)], (92, 68, 50), "deska", None, 17),
    9: lambda: plate([("RETURNS", "gruby", 230, RED, .22), ("we refund nothing,", "pismo", 128, INK, .43), ("but with feeling", "pedzel", 110, NAVY, .84)], WHITE, "papier", ("koszyki", 300, .5, .64, 260, 1), 19),
    12: lambda: plate([("BIG STUFF TAKES TWO", "wysoki", 176, CREAM, .17), ("the third one films", "pedzel", 108, YEL, .87)], TEAL, "blacha", ("we_dwoch", 480, .5, .53, 860, 1), 22),
    13: lambda: plate([("CREW GEAR", "szablon", 190, INK, .22), ("ALREADY PAID FOR", "plakat", 150, RED, .48), ("don't buy it twice", "pedzel", 110, INK, .76)], YEL, "blacha", ("kask", 620, .20, .60), 25),
    14: lambda: plate([("BARGAINS!", "komiks", 400, RED, .34), ("dig in,", "pedzel", 140, INK, .66), ("nothing bites. probably", "pedzel", 104, INK, .84)], YEL, "blacha", ("koszyki", 480, .20, .55), 28),
}
EKIPA = {
    0: lambda: plate([("CREW ROOM", "gruby", 210, INK, .22), ("KNOCK", "plakat", 270, RED, .53), ("or don't", "pismo", 140, INK, .83)], YEL, "blacha", ("chrapie", 520, .19, .60), 3),
    1: lambda: plate([("Wardrobe", "pismo", 290, YEL, .32), ("into work clothes", "wysoki", 150, CREAM, .62), ("out of trouble", "wysoki", 150, CREAM, .80)], (44, 62, 88), "blacha", ("kask", 640, .20, .56), 6),
    3: lambda: plate([("FRIDGE", "gruby", 230, RED, .20), ("hands off my food!", "pedzel", 150, INK, .44), ("Lenny, this means you", "pedzel", 130, BLUE, .64), ("Lenny: what fridge?", "pedzel", 96, GREEN, .82)], WHITE, "papier", ("lodowka", 760, .14, .52), 9),
    5: lambda: plate([("QUIET HOURS", "gruby", 200, CREAM, .22), ("10 PM - 6 AM", "wojsko", 210, YEL, .50), ("snoring exempt", "pismo", 116, CREAM, .78)], (34, 44, 92), "blacha", ("prycza", 560, .20, .55, 440), 12),
    9: lambda: plate([("Wi-Fi: COUCH", "gruby", 190, INK, .22), ("password: couch7", "maszyna", 160, BLUE, .48), ("(you'll never guess)", "pedzel", 128, RED, .70), ("range: couch only", "pedzel", 90, INK, .87)], WHITE, "papier", None, 15),
    10: lambda: plate([("NO DISHES?", "wysoki", 210, CREAM, .18), ("YOU GET THE PIANO", "wysoki", 210, YEL, .40), ("fourth floor,", "pismo", 128, CREAM, .65, .27), ("no elevator", "pismo", 128, CREAM, .82, .27)], RED, "blacha", ("pianino", 520, .77, .72, 540, 1), 18),
    14: lambda: plate([("NAPPING", "gruby", 280, CREAM, .22), ("in progress", "pismo", 190, YEL, .45), ("wake for lunch or cops", "pedzel", 116, CREAM, .88)], GREEN, "blacha", ("lozko", 330, .5, .68, 640, 1), 21),
    15: lambda: plate([("TOP: The Kid", "pedzel", 170, INK, .20), ("BOTTOM: first come", "pedzel", 160, RED, .44), ("next to it: Lenny", "pedzel", 140, BLUE, .66), ("(snores)", "pedzel", 120, BLUE, .83)], WHITE, "papier", ("prycza", 600, .20, .52, 440), 24),
}


def mapa():
    """Plan miasta z trasą wyrysowaną flamastrem."""
    im = Image.new("RGB", (SW, SH), (232, 222, 190)); d = ImageDraw.Draw(im); r = random.Random(4)
    xs, ys = [90, 320, 560, 830, 1080, 1360], [80, 270, 480, 700, 900]
    for i in range(-1, len(xs)):
        for j in range(-1, len(ys)):
            x0, x1 = (xs[i] + 26 if i >= 0 else -20), (xs[i + 1] - 26 if i + 1 < len(xs) else SW + 20)
            y0, y1 = (ys[j] + 26 if j >= 0 else -20), (ys[j + 1] - 26 if j + 1 < len(ys) else SH + 20)
            kind = r.random()
            d.rounded_rectangle([x0, y0, x1, y1], 16, fill=(150, 186, 118) if kind < .22 else (214, 178, 126) if kind < .6 else (206, 160, 120), outline=INK, width=5)
            if kind < .22:
                for _ in range(7):
                    a, b = r.uniform(x0 + 24, max(x0 + 25, x1 - 24)), r.uniform(y0 + 24, max(y0 + 25, y1 - 24)); d.ellipse([a - 17, b - 17, a + 17, b + 17], fill=(98, 146, 84), outline=INK, width=4)
            else:
                a = x0 + 16
                while a < x1 - 50:
                    w = r.randint(44, 84); d.rectangle([a, y0 + 14, min(a + w, x1 - 14), y0 + 62], fill=r.choice([(196, 84, 62), (90, 128, 156), (240, 214, 150)]), outline=INK, width=4); a += w + 12
    d.polygon([(SW, SH), (SW - 330, SH), (SW - 210, SH - 120), (SW - 60, SH - 190), (SW, SH - 260)], fill=(106, 166, 190)); d.line([(SW - 330, SH), (SW - 210, SH - 120), (SW - 60, SH - 190), (SW, SH - 260)], fill=INK, width=6)
    way = [(xs[0], ys[3]), (xs[2], ys[3]), (xs[2], ys[1]), (xs[4], ys[1]), (xs[4], ys[2])]
    for a, b in zip(way, way[1:]):
        n = int(math.dist(a, b) / 34)
        for i in range(0, n, 2):
            q = lambda t: (a[0] + (b[0] - a[0]) * t / n + 4 * math.sin(t), a[1] + (b[1] - a[1]) * t / n + 4 * math.cos(t * 2)); d.line([q(i), q(i + 1.2)], fill=RED, width=15)
    for (x, y), t, c in ((way[0], "US", TEAL), (way[-1], "CLIENT", RED)):
        d.polygon([(x - 26, y - 44), (x + 26, y - 44), (x, y + 6)], fill=INK); d.ellipse([x - 42, y - 112, x + 42, y - 28], fill=c, outline=INK, width=8); d.ellipse([x - 13, y - 83, x + 13, y - 57], fill=CREAM)
        word(im, (x + (104 if t == "US" else 0), y - (76 if t == "US" else 146)), t, "komiks", 78, CREAM, 300, stroke=9)
    word(im, (SW * .27, 122), "THE CITY", "plakat", 104, INK, 420, stroke=0); word(im, (SW * .58, SH - 120), "no turning here (chickens)", "pedzel", 74, RED, 560, rot=-3)
    return paper(im, 31, .9)


def plan_dnia():
    """Suchościeralna: plan dnia pisany w pośpiechu."""
    im = Image.new("RGB", (SW, SH), (240, 242, 240)); d = ImageDraw.Draw(im)
    word(im, (SW * .5, 78), "TODAY'S PLAN", "pedzel", 130, BLUE, 900); d.line([(260, 140), (SW - 250, 148)], fill=BLUE, width=8)
    for i, (t, c, done) in enumerate((("get up", GREEN, 1), ("coffee", GREEN, 1), ("second coffee", GREEN, 1), ("find the keys", RED, 0), ("work", INK, 0))):
        y = 218 + i * 92; d.rectangle([96, y - 30, 154, y + 28], outline=INK, width=8)
        if done:
            d.line([(104, y - 4), (124, y + 22), (172, y - 48)], fill=GREEN, width=13, joint="curve")
        word(im, (430, y), t, "pedzel", 88, c, 480)
    d.rectangle([800, 330, 1230, 520], outline=INK, width=9); d.rectangle([1120, 390, 1330, 520], outline=INK, width=9); d.rounded_rectangle([860, 250, 1160, 330], 20, fill=(206, 90, 60), outline=INK, width=8)
    for x in (900, 1230):
        d.ellipse([x - 46, 480, x + 46, 572], fill=(240, 242, 240), outline=INK, width=10)
    word(im, (1050, 640), "can we? we can.", "pedzel", 88, RED, 520, rot=4)
    return im


SIEDZIBA = {
    0: lambda: plate([("BATHROOM", "gruby", 260, INK, .24), ("occupied = sing", "pismo", 126, RED, .50), ("vacant = also sing", "pedzel", 104, INK, .78)], YEL, "blacha", None, 3),
    1: lambda: plate([("FLUSH!", "komiks", 330, RED, .28), ("Lenny, seriously.", "pedzel", 150, INK, .58), ("we all know it's you", "pedzel", 104, BLUE, .81)], WHITE, "papier", None, 5),
    2: lambda: plate([("WASH YOUR PAWS", "gruby", 270, CREAM, .24), ("after work", "wysoki", 150, YEL, .52), ("and before lunch", "wysoki", 150, YEL, .72)], TEAL, "blacha", None, 8),
    3: lambda: plate([("SHOWER", "wojsko", 220, CREAM, .23), ("max 5 minutes", "wysoki", 170, YEL, .50), ("hot water for the brave", "pedzel", 104, CREAM, .77)], BLUE, "blacha", None, 10),
    4: lambda: plate([("OFFICE", "gruby", 330, YEL, .28), ("boss will be right back", "pismo", 130, CREAM, .58), ("(since 2009)", "pedzel", 104, CREAM, .80)], NAVY, "blacha", None, 12),
    5: mapa,
    6: lambda: plate([("EMPLOYEE", "plakat", 170, RED, .18), ("OF THE MONTH", "plakat", 170, RED, .37), ("Lenny", "pismo", 170, INK, .62), ("(nobody else applied)", "pedzel", 96, INK, .84)], YEL, "papier", ("chrapie", 560, .19, .60), 14),
    7: lambda: plate([("DIPLOMA", "kino", 230, (120, 70, 30), .22), ("for carrying a piano", "pismo", 116, INK, .47), ("to the fourth floor", "pismo", 116, INK, .63), ("and back down, wrong building", "pedzel", 92, RED, .83)], (246, 232, 196), "papier", None, 16),
    8: lambda: plate([("DAYS WITHOUT ACCIDENT:", "wysoki", 190, CREAM, .19), ("0", "plakat", 430, YEL, .55), ("record: half", "pedzel", 116, CREAM, .87)], GREEN, "blacha", None, 18),
    9: lambda: plate([("KEYS", "szablon", 250, INK, .30), ("they were here yesterday", "pedzel", 130, RED, .66)], YEL, "blacha", None, 20),
    10: lambda: plate([("TWO GUYS", "gruby", 230, YEL, .20), ("ONE COUCH", "gruby", 210, CREAM, .83)], RED, "blacha", ("kanapa", 380, .5, .51, 760, 1), 22),
    11: lambda: plate([("WORKSHOP", "wojsko", 240, YEL, .26), ("if you can't fix it,", "pedzel", 112, CREAM, .58), ("duct tape it", "pedzel", 112, CREAM, .77)], SLATE, "blacha", None, 24),
    12: lambda: plate([("HOOPS", "komiks", 330, YEL, .27), ("loser does the dishes", "pedzel", 126, CREAM, .60), ("fouls encouraged", "wysoki", 110, CREAM, .81)], ORANGE, "blacha", None, 26),
    13: lambda: plate([("HELMET ON HEAD", "szablon", 200, INK, .23), ("or head in helmet", "pismo", 126, RED, .52), ("just keep them together", "pedzel", 110, INK, .77)], YEL, "blacha", ("kask", 540, .19, .60), 28),
    14: plan_dnia,
    15: lambda: plate([("PAPER", "gruby", 270, RED, .24), ("3 sheets per person", "wysoki", 150, INK, .52), ("(couch: 2 sheets)", "pedzel", 110, BLUE, .77)], WHITE, "papier", None, 30),
}


def _one(i):
    im = own(f"plakaty_{i}", (800, 1200))
    if im:
        return np.asarray(im.convert("RGB"))
    return np.asarray(LIST[i]().resize((800, 1200), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 60, 2)))


def _sign(k):
    im = own(f"{k[0]}_{k[1]}", (983, 655))
    if im:
        return k, np.asarray(im.convert("RGB"))
    return k, np.asarray({"sklep": SKLEP, "ekipa": EKIPA, "siedziba": SIEDZIBA}[k[0]][k[1]]().resize((983, 655), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 50, 2)))


def main():
    from multiprocessing import Pool
    if sys.argv[1:] == ["klub"]:
        for k in (0, 1):
            klub(k).resize((784, 968), Image.LANCZOS).save(ART / f"klub_{k}.jpg", quality=92)
        return
    some = [int(a) for a in sys.argv[2:]] if sys.argv[1:2] == ["--pola"] else []
    if some:
        sys.argv = sys.argv[:1]
    keys = [("sklep", i) for i in SKLEP] + [("ekipa", i) for i in EKIPA] + [("siedziba", i) for i in SIEDZIBA]
    with Pool(4) as p:
        cells = dict(zip(some or range(len(LIST)), p.map(_one, some or range(len(LIST)), 1)))
        signs = p.map(_sign, keys, 1)
    where = ROOT / "assets/textures/wnetrza"
    out = np.array(Image.open(where / "plakaty.png").convert("RGB")) if some else np.zeros((4096, 4096, 3), "u1") + 200
    for i, c in cells.items():
        x, y = i % 5 * 816, i // 5 * 1216
        out[y:y + 1216, x:x + 816] = np.pad(c, ((0, 16), (0, 16), (0, 0)), constant_values=226)
    lekki_png.save(out, where / "plakaty.png")
    view = [Image.fromarray(out[:3648, :4080]).resize((2040, 1824), Image.LANCZOS)]
    for name in ("sklep", "ekipa", "siedziba"):
        o = np.zeros((4096, 4096, 3), "u1") + 200
        for (n, i), c in signs:
            if n == name:
                x, y = i % 4 * 1024, i // 4 * 1024
                o[y:y + 1024, x:x + 1024] = np.pad(c, ((184, 185), (20, 21), (0, 0)), "edge")
        lekki_png.save(o, where / f"{name}.png"); view.append(Image.fromarray(o).resize((2048, 2048), Image.LANCZOS))
    for i, v in enumerate(view if sys.argv[1:] else []):
        v.save(f"{sys.argv[1]}_{i}.png")


if __name__ == "__main__":
    main()
