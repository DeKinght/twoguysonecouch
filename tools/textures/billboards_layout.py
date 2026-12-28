"""Układy billboardów (2048 x 880): tło, wycinanka z billboards.py, napisy, drobny druk. Każda marka ma własny styl.
Lista w grze: ORDER (numer reklamy = miejsce w atlasie, tools/decor/ads.py). Teksty po angielsku, humor jak w GTA, zmyślone marki."""
import math
import os
from functools import lru_cache

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
CUT = os.path.join(ROOT, "tools/textures/billboardy")
W, H = 2048, 880
FONT = {"plakat": "AlfaSlabOne-Regular", "pismo": "Lobster-Regular", "wysoki": "BebasNeue-Regular", "komiks": "Bangers-Regular", "wojsko": "BlackOpsOne-Regular", "pedzel": "CaveatBrush-Regular", "gruby": "TitanOne-Regular",
        "maszyna": "SpecialElite-Regular", "neon": "Monoton-Regular", "szablon": "SairaStencilOne-Regular", "kino": "Limelight-Regular", "zwykly": "hud", "marker": "marker", "etykieta": "label"}


def rgb(c):
    return tuple(int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) if isinstance(c, str) else tuple(c)


@lru_cache(512)
def font(name, size, weight=None):
    for d in ("tools/textures/fonts", "assets/ui/fonts"):
        p = os.path.join(ROOT, d, FONT.get(name, name) + ".ttf")
        if os.path.exists(p):
            f = ImageFont.truetype(p, int(size))
            if weight:
                try:
                    f.set_variation_by_axes([weight])
                except OSError:
                    pass
            return f
    raise FileNotFoundError(name)


def mix(a, b, k):
    return "#%02x%02x%02x" % tuple(round(p + (q - p) * k) for p, q in zip(rgb(a), rgb(b)))


# --- Tła ------------------------------------------------------------------------------------------

def flat(c, w=W, h=H):
    return Image.new("RGBA", (w, h), rgb(c) + (255,))


def fade(a, b, angle=90, w=W, h=H, mid=0.5):
    """Przejście kolorów: 0 = w prawo, 90 = w dół. mid = gdzie wypada połowa."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ca, sa = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    t = xx * ca + yy * sa
    t = (t - t.min()) / (t.max() - t.min())
    t = t ** (math.log(0.5) / math.log(mid))
    c = np.array(rgb(a), np.float32) * (1 - t[..., None]) + np.array(rgb(b), np.float32) * t[..., None]
    c += np.random.default_rng(1).uniform(-0.8, 0.8, (h, w, 1))      # bez pasków na przejściach
    return Image.fromarray(np.dstack([c.clip(0, 255), np.full((h, w), 255)]).astype("u1"), "RGBA")


def glow(im, at, r, color, power=0.8):
    """Miękka plama światła."""
    w, h = im.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    k = np.clip(1 - np.hypot(xx - at[0], (yy - at[1])) / r, 0, 1) ** 1.6 * power
    a = np.asarray(im.convert("RGB"), np.float32)
    a = a * (1 - k[..., None]) + np.array(rgb(color), np.float32) * k[..., None]
    return Image.merge("RGBA", (*Image.fromarray(a.clip(0, 255).astype("u1"), "RGB").split(), im.getchannel("A")))


def rays(im, at, n, color, alpha=60, turn=0.0, soft=1.2):
    m = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(m)
    for i in range(n):
        a, b = turn + i * math.tau / n, turn + (i + 0.5) * math.tau / n
        d.polygon([at] + [(at[0] + math.cos(q) * 3000, at[1] + math.sin(q) * 3000) for q in (a, b)], fill=alpha)
    im.paste(Image.new("RGBA", im.size, rgb(color) + (255,)), (0, 0), m.filter(ImageFilter.GaussianBlur(soft)))
    return im


def dots(im, color, step=26, box=None, k0=0.0, k1=1.0, angle=90, alpha=255):
    """Raster drukarski: kropki rosną od k0 do k1 w kierunku `angle`."""
    w, h = im.size
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    ca, sa = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    span = abs(w * ca) + abs(h * sa)
    for j in range(-1, h // (step // 2) + 2):
        for i in range(-1, w // step + 2):
            x, y = i * step + (step / 2 if j % 2 else 0), j * step / 2
            t = (x * ca + y * sa) / span if ca >= 0 and sa >= 0 else 1 + (x * ca + y * sa) / span
            r = step * 0.52 * max(0.0, min(1.0, k0 + (k1 - k0) * t))
            if r > 0.6:
                d.ellipse((x - r, y - r, x + r, y + r), fill=alpha)
    im.paste(Image.new("RGBA", im.size, rgb(color) + (255,)), (0, 0), m)
    return im


def cloud(w, h, cells, seed, octaves=5):
    """Szum 0..1 (dym, zacieki)."""
    out, amp, tot = np.zeros((h, w), np.float32), 1.0, 0.0
    r = np.random.default_rng(seed)
    for i in range(octaves):
        n = cells * 2 ** i
        g = Image.fromarray((r.random((max(2, n * h // w + 2), n + 2)) * 255).astype("u1")).resize((w, h), Image.BICUBIC)
        out += np.asarray(g, np.float32) / 255 * amp
        tot += amp
        amp *= 0.5
    return out / tot


# --- Napisy ---------------------------------------------------------------------------------------

def words(text, name, size, fill="#ffffff", edge=None, edge_w=0, deep=None, deep_at=(0, 14), drop=0, spacing=0, lead=1.0, align="center", shine=None, weight=None, bend=0.0):
    """Napis jako obraz: fill = kolor albo (góra, dół), edge = obrys, deep = kolor bryły (przesunięcie deep_at), drop = miękki cień, bend = wygięcie w łuk."""
    f = font(name, size, weight)
    lines = text.split("\n")
    asc, desc = f.getmetrics()
    ws = [sum(f.getlength(c) + spacing for c in l) - spacing if spacing else f.getlength(l) for l in lines]
    pad = edge_w + abs(deep_at[0]) + abs(deep_at[1]) + drop * 3 + 16
    w, lh = int(max(ws)) + 2 * pad, int((asc + desc) * 0.86 * lead)
    h = lh * len(lines) + 2 * pad + desc
    face, ring = Image.new("L", (w, h), 0), Image.new("L", (w, h), 0)
    for m, sw in ((face, 0), (ring, edge_w)):
        d = ImageDraw.Draw(m)
        for i, l in enumerate(lines):
            x = pad + {"left": 0, "center": (max(ws) - ws[i]) / 2, "right": max(ws) - ws[i]}[align]
            y = pad + i * lh
            if spacing:
                for c in l:
                    d.text((x, y), c, font=f, fill=255, stroke_width=sw)
                    x += f.getlength(c) + spacing
            else:
                d.text((x, y), l, font=f, fill=255, stroke_width=sw)
    out = Image.new("RGBA", (w, h))
    base = ring if edge_w else face
    if drop:
        s = Image.new("L", (w, h), 0)
        s.paste(base, (int(deep_at[0] * 1.5) if deep else drop // 2, int(deep_at[1] * 1.2) + drop // 2 if deep else drop))
        out.paste(Image.new("RGBA", (w, h), (0, 0, 0, 255)), (0, 0), s.filter(ImageFilter.GaussianBlur(drop)).point(lambda v: int(v * 0.55)))
    if deep:
        n = max(abs(deep_at[0]), abs(deep_at[1]))
        layer = Image.new("L", (w, h), 0)
        for i in range(n, 0, -1):
            layer = ImageChops.lighter(layer, ImageChops.offset(base, round(deep_at[0] * i / n), round(deep_at[1] * i / n)))
        out.alpha_composite(tint(layer, deep))
    if edge_w:
        out.alpha_composite(tint(ring, edge))
    if isinstance(fill, tuple) and not isinstance(fill[0], int):
        top = fade(fill[0], fill[1], 90, w, h)
        if len(lines) > 1:
            top = Image.new("RGBA", (w, h))
            for i in range(len(lines)):
                top.paste(fade(fill[0], fill[1], 90, w, lh + desc), (0, pad + i * lh))
        top.putalpha(ImageChops.multiply(top.getchannel("A"), face))
        out.alpha_composite(top)
    else:
        out.alpha_composite(tint(face, fill))
    if shine:                                               # jasny odblask na górnej połowie liter
        band = Image.new("L", (w, h), 0)
        for i in range(len(lines)):
            ImageDraw.Draw(band).rectangle((0, pad + i * lh, w, pad + i * lh + int(asc * 0.60)), fill=int(255 * shine))
        out.alpha_composite(tint(ImageChops.multiply(band, face.filter(ImageFilter.MinFilter(9))), "#ffffff"))
    if bend:
        out = arc(out, bend)
    out = out.crop(out.getbbox())
    ink = tuple(int((p + q) / 2) for p, q in zip(rgb(fill[0]), rgb(fill[1]))) if isinstance(fill, tuple) and not isinstance(fill[0], int) else rgb(fill)
    out.note = (ink, edge if edge_w else None, text.replace("\n", " "))
    return out


def lean(im, k=0.18):
    """Pochyla napis w prawo (jak kursywa)."""
    w, h = im.size
    out = im.transform((w + int(h * k), h), Image.AFFINE, (1, k, -h * k, 0, 1, 0), Image.BICUBIC)
    out.note = getattr(im, "note", None)
    return out


def tint(mask, color):
    im = Image.new("RGBA", mask.size, rgb(color) + (0,))
    im.putalpha(mask)
    return im


def arc(im, k):
    """Wygina napis: środek wyżej o k szerokości."""
    w, h = im.size
    up = int(abs(k) * w)
    a = np.zeros((h + up, w, 4), "u1")
    src = np.asarray(im)
    for x in range(w):
        t = (x / w - 0.5) * 2
        s = int(up * (t * t if k > 0 else 1 - t * t))
        a[s:s + h, x] = src[:, x]
    return Image.fromarray(a, "RGBA")


REPORT = []                                              # [kontrast, wysokość liter w pikselach, napis] ostatniej reklamy


def luma(c):
    v = [x / 255 / 12.92 if x / 255 <= 0.04045 else ((x / 255 + 0.055) / 1.055) ** 2.4 for x in c]
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]


def measure(im, layer, x, y, ink, edge, text):
    """Kontrast napisu (jak w WCAG): kolor liter do tego, co jest tuż wokół nich (obrys albo tło; liczy się gorsza ćwiartka tła)."""
    if edge:
        around = [luma(rgb(edge))]
    else:
        a = layer.getchannel("A").point(lambda v: 255 if v > 200 else 0)
        near = ImageChops.subtract(a.filter(ImageFilter.MaxFilter(13)), a.filter(ImageFilter.MaxFilter(3)))
        back = im.convert("RGB").crop((x, y, x + layer.width, y + layer.height))
        px = np.asarray(back)[np.asarray(near) > 128]
        l = np.array([luma(c) for c in px[:: max(1, len(px) // 3000)]])
        around = [np.quantile(l, 0.12), np.quantile(l, 0.88)] if len(l) else [0.5]
    i = luma(rgb(ink))
    REPORT.append((min((max(i, b) + 0.05) / (min(i, b) + 0.05) for b in around), layer.height, text))


def put(im, layer, at, fit=None, turn=0.0, anchor="mm"):
    """Kładzie warstwę: at = punkt, fit = (największa szerokość, wysokość)."""
    note = getattr(layer, "note", None)
    if fit:
        k = min((fit[0] or 9999) / layer.width, (fit[1] or 9999) / layer.height)
        layer = layer.resize((max(1, round(layer.width * k)), max(1, round(layer.height * k))), Image.LANCZOS)
    if turn:
        layer = layer.rotate(turn, Image.BICUBIC, expand=True)
    x = at[0] - {"l": 0, "m": layer.width / 2, "r": layer.width}[anchor[0]]
    y = at[1] - {"t": 0, "m": layer.height / 2, "b": layer.height}[anchor[1]]
    x, y = round(x), round(y)
    if note:
        measure(im, layer, x, y, *note)
        if x < 0 or y < 0 or x + layer.width > im.width or y + layer.height > im.height:
            REPORT.append((0.0, layer.height, "WYCHODZI POZA KRAWĘDŹ: " + note[2]))
    cx, cy = max(0, -x), max(0, -y)
    if cx < layer.width and cy < layer.height and x < im.width and y < im.height:
        im.alpha_composite(layer.crop((cx, cy, min(layer.width, im.width - x), min(layer.height, im.height - y))), (max(0, x), max(0, y)))
    return im


def cut(name, height=None, width=None, mirror=False, sat=1.06, light=1.0, box=None):
    im = Image.open(os.path.join(CUT, name + ".webp")).convert("RGBA")
    if box:
        im = im.crop([int(v * (im.width if i % 2 == 0 else im.height)) for i, v in enumerate(box)])
    im = im.crop(im.getbbox())
    if mirror:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    k = height / im.height if height else width / im.width if width else 1
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    a = im.getchannel("A")
    c = ImageEnhance.Brightness(ImageEnhance.Color(im.convert("RGB")).enhance(sat)).enhance(light)
    return Image.merge("RGBA", (*c.split(), a))


def cast(layer, dx=18, dy=22, blur=22, power=0.45, color="#000000", rim=0, rim_color="#ffffff"):
    """Cień rzucony na tło i ewentualnie biały obrys jak w wycinance."""
    p = blur * 2 + max(abs(dx), abs(dy)) + rim * 2
    out = Image.new("RGBA", (layer.width + 2 * p, layer.height + 2 * p))
    a = Image.new("L", out.size, 0)
    a.paste(layer.getchannel("A"), (p, p))
    if rim:
        fat = a.resize((a.width // 2, a.height // 2)).filter(ImageFilter.MaxFilter(rim | 1)).resize(a.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.5)).point(lambda v: min(255, max(0, (v - 100) * 5)))
    else:
        fat = a
    out.alpha_composite(tint(ImageChops.offset(fat, dx, dy).filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * power)), color))
    if rim:
        out.alpha_composite(tint(fat, rim_color))
    out.alpha_composite(layer, (p, p))
    return out


def ground(im, x, y, w, h=46, power=0.5, color="#000000"):
    """Cień pod stopami."""
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).ellipse((x - w / 2, y - h / 2, x + w / 2, y + h / 2), fill=int(255 * power))
    im.alpha_composite(tint(m.filter(ImageFilter.GaussianBlur(h * 0.35)), color))
    return im


def star(n, r1, r2, color, edge=None, edge_w=10, turn=0.0):
    """Wybuch cenowy."""
    k = 2
    s = int(r1 + edge_w + 8) * 2
    im = Image.new("RGBA", (s * k, s * k))
    d = ImageDraw.Draw(im)

    def ring(a, b):
        return [((s / 2 + math.cos(turn + i * math.pi / n) * (a if i % 2 == 0 else b)) * k, (s / 2 + math.sin(turn + i * math.pi / n) * (a if i % 2 == 0 else b)) * k) for i in range(2 * n)]
    if edge:
        d.polygon(ring(r1 + edge_w, r2 + edge_w), fill=rgb(edge) + (255,))
    d.polygon(ring(r1, r2), fill=rgb(color) + (255,))
    return im.resize((s, s), Image.LANCZOS)


def bar(im, box, color, r=0, alpha=255):
    layer = Image.new("RGBA", im.size)
    ImageDraw.Draw(layer).rounded_rectangle(box, r, fill=rgb(color) + (alpha,))
    im.alpha_composite(layer)
    return im


def slant(im, pts, color, alpha=255):
    layer = Image.new("RGBA", (im.width * 2, im.height * 2))
    ImageDraw.Draw(layer).polygon([(x * 2, y * 2) for x, y in pts], fill=rgb(color) + (alpha,))
    im.alpha_composite(layer.resize(im.size, Image.LANCZOS))
    return im


def small(im, text, at, color, size=26, anchor="mm", name="zwykly"):
    """Drobny druk."""
    l = words(text, name, size, color, weight=600 if name == "zwykly" else None)
    return put(im, l, at, anchor=anchor)


def printed(im, seed=0, wear=1.0):
    """Billboard to arkusze papieru: łączenia, lekko pofalowany klej, zacieki od góry i kurz przy dole."""
    a = np.asarray(im.convert("RGB"), np.float32)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    k = 1 + (cloud(w, h, 7, seed + 3, 4) - 0.5) * 0.10 * wear                                  # fale papieru
    for i in range(1, 8):                                                                        # łączenia arkuszy
        x = w * i / 8
        k *= 1 - 0.13 * wear * np.exp(-((xx - x) / 1.6) ** 2) + 0.05 * wear * np.exp(-((xx - x - 4) / 3.0) ** 2)
    k *= 1 - 0.07 * wear * np.exp(-((yy - h * 0.5) / 1.8) ** 2)
    streak = np.asarray(Image.fromarray((np.random.default_rng(seed).random((1, 160)) * 255).astype("u1")).resize((w, 1), Image.BICUBIC), np.float32)[0] / 255
    k *= 1 - 0.16 * wear * np.clip(streak - 0.62, 0, 1)[None, :] * np.clip(1 - yy / (h * 0.55), 0, 1)
    k *= 1 - 0.10 * wear * np.clip((yy - h * 0.86) / (h * 0.14), 0, 1) ** 1.5
    a = a * k[..., None] + np.random.default_rng(seed + 9).normal(0, 1.6, (h, w, 1))
    return Image.fromarray(a.clip(0, 255).astype("u1"), "RGB")


# --- Reklamy ---------------------------------------------------------------------------------------

def a_couch():
    im = rays(fade("#3fb0a6", "#1f7f80", 90), (1370, 520), 26, "#7fd6c6", 90)
    slant(im, [(0, 600), (W, 700), (W, H), (0, H)], "#12343c")
    slant(im, [(0, 586), (W, 686), (W, 706), (0, 606)], "#ffb12e")
    ground(im, 1400, 806, 1120, 54, 0.5)
    put(im, cast(cut("ekipa", height=760), 14, 16, 20, 0.35), (1400, 850), anchor="mb")
    logo = Image.open(os.path.join(ROOT, "assets/ui/logo.png")).convert("RGBA")
    put(im, cast(logo.crop(logo.getbbox()), 12, 18, 16, 0.4), (425, 280), (800, 460), 2)
    put(im, words("We've seen your basement.\nWe said nothing.", "pedzel", 76, "#ffffff", align="left"), (70, 756), (540, 180), anchor="lm")
    bar(im, (640, 722, 910, 800), "#b8240f", 38)
    put(im, words("555-PIVOT", "wysoki", 60, "#fff6e0", spacing=3), (775, 762), (220, 46))
    return im


def a_sofaking():
    im = rays(fade("#ffe53b", "#ffb400", 90), (1290, 420), 34, "#fff7a8", 150)
    dots(im, "#f08a00", 30, k0=-0.8, k1=0.9)
    for x, y, r1, c in ((1720, 190, 200, "#c4082c"),):
        put(im, cast(star(18, r1, r1 * 0.80, c, "#ffffff", 10), 10, 12, 12, 0.35), (x, y))
    ground(im, 1330, 850, 760, 60, 0.55, "#5a2400")
    put(im, cast(cut("sofaking", height=790), 14, 14, 16, 0.3, rim=9), (1330, 912), anchor="mb")
    put(im, cast(star(18, 150, 122, "#1238a8", "#ffffff", 10), 10, 12, 12, 0.35), (950, 690))
    put(im, words("SOFA KING", "komiks", 300, ("#ffffff", "#ffe9f4"), "#6b0f56", 14, "#3c0633", (10, 20), 14), (505, 215), (930, 330), 5)
    put(im, words("CHEAP!", "komiks", 330, ("#d8143c", "#b00426"), "#ffffff", 14, "#6b0f56", (10, 20), 14), (500, 500), (850, 330), 5)
    put(im, words("FROM", "wysoki", 60, "#ffffff", spacing=4), (1720, 104), (120, 40), 8)
    put(im, words("$9.99", "komiks", 190, "#ffe53b", "#6b0016", 8, drop=6), (1722, 196), (310, 150), 8)
    put(im, words("STAINS\nINCLUDED", "komiks", 90, "#ffffff", lead=0.95), (950, 692), (206, 130), -8)
    bar(im, (0, 806, 780, H), "#6b0f56")
    put(im, words("NO RECEIPTS. NO REFUNDS. NO EYE CONTACT.", "wysoki", 70, "#ffe53b", spacing=2), (390, 845), (720, 44))
    return im


def a_dom():
    im = fade("#0b1433", "#26407a", 90, mid=0.55)
    d = ImageDraw.Draw(im)
    r = np.random.default_rng(6)
    for _ in range(190):
        x, y, s = r.uniform(0, W), r.uniform(0, 560), r.uniform(0.8, 2.6)
        d.ellipse((x - s, y - s, x + s, y + s), fill=(230, 236, 255, int(r.uniform(90, 230))))
    im = glow(im, (150, 120), 330, "#7f9be0", 0.45)
    ImageDraw.Draw(im).ellipse((96, 62, 206, 172), fill=(247, 243, 224, 255))
    ImageDraw.Draw(im).ellipse((128, 50, 226, 148), fill=(52, 76, 136, 255))
    s = Image.open(os.path.join(CUT, "dom.webp")).convert("RGBA")
    im.alpha_composite(s.resize((W, H), Image.LANCZOS))
    im.alpha_composite(shade(0, 0.72, 0.0, 980))
    put(im, words("SHE GOT\nTHE HOUSE.", "plakat", 190, "#fff3dc", align="left", lead=0.98, drop=10), (76, 330), (760, 360), anchor="lm")
    put(im, words("You got our number.", "pismo", 96, "#ffc061", drop=6), (82, 575), (560, 86), anchor="lm")
    bar(im, (80, 668, 164, 672), "#ffc061")
    put(im, words("DENIAL & SONS", "kino", 84, "#fff3dc", spacing=4), (80, 730), (560, 66), anchor="lm")
    small(im, "DIVORCE LAWYERS  ·  SHE KNOWS  ·  SHE'S ALWAYS KNOWN", (82, 806), "#ffffff", 40, "lm", name="wysoki")
    return im


def shade(a, b, c, width, color="#050a1c", w=W, h=H):
    """Przyciemnienie z lewej: od b do c na długości width."""
    xx = np.arange(w, dtype=np.float32)
    k = np.clip(1 - xx / width, 0, 1) ** 1.2 * b
    m = Image.fromarray((np.repeat(k[None], h, 0) * 255).astype("u1"))
    return tint(m, color)


def a_moist():
    im = glow(fade("#0a7f8c", "#02303d", 90), (1530, 380), 760, "#7ff5e4", 0.75)
    a = cloud(W, H, 5, 12)
    im = Image.fromarray(np.dstack([(np.asarray(im)[..., :3] * (0.88 + 0.24 * a[..., None])).clip(0, 255), np.full((H, W), 255)]).astype("u1"), "RGBA")
    drops(im, 150, 5)
    put(im, cast(cut("moist", height=940), 20, 20, 26, 0.4, "#012a33"), (1560, 1090), anchor="mb")
    put(im, words("MOIST", "komiks", 420, ("#ffffff", "#b6fff2"), "#053a47", 18, "#022630", (12, 26), 18, spacing=6, shine=0.30), (500, 300), (860, 430), 4)
    put(im, words("THE ENERGY DRINK YOUR DOCTOR\nWARNED YOU ABOUT", "wysoki", 96, "#e2ff4f", "#02222b", 7, align="left", spacing=2), (90, 640), (800, 150), anchor="lm")
    small(im, "May contain energy. May contain doctor. Do not consume near an open heart.", (92, 800), "#e6fffa", 34, "lm")
    return im


def drops(im, n, seed):
    """Krople wody na tle: jasny brzeg, cień i odblask."""
    r = np.random.default_rng(seed)
    lay = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(lay)
    for _ in range(n):
        x, y, s = r.uniform(0, W), r.uniform(0, H), r.uniform(5, 26) * r.uniform(0.5, 1)
        k = r.uniform(1.0, 1.4)
        d.ellipse((x - s + 2, y - s * k + 5, x + s + 2, y + s * k + 5), fill=(0, 40, 50, 80))
        d.ellipse((x - s, y - s * k, x + s, y + s * k), fill=(190, 255, 246, 90), outline=(235, 255, 252, 150), width=2)
        d.ellipse((x - s * 0.55, y - s * k * 0.62, x - s * 0.05, y - s * k * 0.18), fill=(255, 255, 255, 225))
    im.alpha_composite(lay.filter(ImageFilter.GaussianBlur(0.8)))


def neon(text, name, size, color, core="#ffffff", r=22, spacing=0, lead=1.0):
    """Neonowy napis."""
    base = words(text, name, size, core, spacing=spacing, lead=lead)
    p = r * 4
    out = Image.new("RGBA", (base.width + 2 * p, base.height + 2 * p))
    m = Image.new("L", out.size, 0)
    m.paste(base.getchannel("A"), (p, p))
    for b, k in ((r * 1.6, 1.0), (r * 0.7, 1.0), (r * 0.25, 1.0)):
        out.alpha_composite(tint(m.filter(ImageFilter.GaussianBlur(b)).point(lambda v: min(255, int(v * k * 1.5))), color))
    out.alpha_composite(base, (p, p))
    return out


def a_grzech():
    im = glow(glow(fade("#1c0b3a", "#3b1470", 90), (1490, 420), 820, "#8a2ad0", 0.75), (1490, 120), 360, "#ffcf4a", 0.4)
    rays(im, (1490, 200), 40, "#c58bff", 26)
    s = cut("grzech", height=1060)
    halo = Image.new("L", s.size, 0)
    halo.paste(s.getchannel("A").crop((0, 0, s.width, int(s.height * 0.10))), (0, 0))
    lay = Image.new("RGBA", (s.width + 240, s.height + 240))
    big = Image.new("L", lay.size, 0)
    big.paste(halo, (120, 120))
    for b in (60, 24, 8):
        lay.alpha_composite(tint(big.filter(ImageFilter.GaussianBlur(b)).point(lambda v: min(255, int(v * 2.0))), "#ffbf2e"))
    lay.alpha_composite(s, (120, 120))
    put(im, lay, (1490, -70), anchor="mt")
    put(im, neon("SIN NOW,", "gruby", 220, "#ff2fa8", "#fff0fa"), (600, 235), (1180, 400))
    put(im, neon("TEXT LATER", "gruby", 220, "#ffb42e", "#fff8e2"), (600, 465), (1180, 400))
    put(im, words("GUILT-FREE GUILT™", "wysoki", 92, "#ffffff", spacing=6), (600, 660), (640, 70))
    put(im, words("$4.99 per confession. Bulk discount for politicians.", "zwykly", 50, "#ffffff", weight=700), (600, 742), (880, 48))
    small(im, "Msg & damnation rates may apply.", (600, 812), "#e2ccff", 36)
    return im


def a_klitka():
    im = fade("#f8f3e6", "#eadfc6", 60)
    slant(im, [(0, 0), (1010, 0), (900, H), (0, H)], "#163c34")
    slant(im, [(1010, 0), (1026, 0), (916, H), (900, H)], "#c9a24a")
    ground(im, 1510, 822, 900, 60, 0.4)
    put(im, cast(cut("klitka", height=790), 26, 20, 30, 0.35), (1500, 910), anchor="mb")
    put(im, words("OWN NOTHING.\nBE CHARGED.", "plakat", 170, "#fbf3df", align="left", lead=0.98), (72, 260), (800, 300), anchor="lm")
    put(im, words("Kitchen, bedroom and bathroom.\nSimultaneously.", "pismo", 80, "#e8c66a", align="left"), (76, 500), (690, 150), anchor="lm")
    bar(im, (76, 630, 640, 730), "#c9a24a")
    put(im, words("LUXURY CLOSETS FROM $2,900/MO", "wysoki", 72, "#163c34", spacing=1), (358, 682), (520, 52))
    small(im, "SLUMLORD & PARTNERS REAL ESTATE", (78, 778), "#e8c66a", 38, "lm", name="wysoki")
    small(im, "Door sold separately. Air billed hourly.", (78, 824), "#ffffff", 34, "lm")
    return im


def a_nikt():
    im = flat("#f4efe2")
    slant(im, [(0, 0), (1240, 0), (1080, H), (0, H)], "#16356e")
    r = rays(Image.new("RGBA", (W, H), (0, 0, 0, 0)), (1520, 470), 22, "#c5202e", 255)
    a = np.asarray(r).copy()
    xx = np.arange(W)[None, :] + (np.arange(H)[:, None] * 160 / H)
    a[..., 3] = np.where(xx < 1246, 0, a[..., 3])
    im.alpha_composite(Image.fromarray(a, "RGBA"))
    slant(im, [(1240, 0), (1262, 0), (1102, H), (1080, H)], "#ffffff")
    for i in range(7):
        put(im, star(5, 26, 11, "#ffffff", turn=-math.pi / 2), (110 + i * 78, 96))
    s = cut("nikt", height=900)
    put(im, cast(s, 18, 18, 20, 0.4, rim=11), (1540, 1005), anchor="mb")
    put(im, words("HE'S EMPTY\nINSIDE TOO", "wysoki", 260, "#ffffff", align="left", lead=0.94), (84, 330), (920, 400), anchor="lm")
    bar(im, (84, 566, 900, 724), "#b01522")
    put(im, words("VOTE NOBODY", "wysoki", 190, "#ffffff", spacing=8), (492, 652), (770, 122))
    small(im, "“Nobody keeps his promises. Nobody cares.”", (86, 776), "#ffffff", 40, "lm")
    small(im, "Paid for by nobody in particular.", (86, 828), "#ffffff", 34, "lm")
    return im


def a_wolne():
    """Zerwana reklama: spod białego papieru wychodzi sklejka i poprzedni klient."""
    ply = np.zeros((H, W, 3), np.float32)
    ply[:] = (190, 150, 104)
    grain = np.asarray(Image.fromarray((np.random.default_rng(2).random((H // 3, 24)) * 255).astype("u1")).resize((W, H), Image.BICUBIC), np.float32) / 255
    ply *= (0.80 + 0.28 * grain[..., None]) * (0.86 + 0.24 * cloud(W, H, 5, 4)[..., None])
    im = Image.fromarray(np.dstack([ply.clip(0, 255), np.full((H, W), 255)]).astype("u1"), "RGBA")
    d = ImageDraw.Draw(im)
    for x in (512, 1024, 1536):
        d.line((x, 0, x, H), fill=(86, 60, 36, 255), width=5)
    old = Image.new("RGBA", (W, H))
    old.alpha_composite(a_sofaking().convert("RGBA"))
    im.paste(old, (0, 0), torn([(1010, 0), (2048, 0), (2048, 880), (1210, 880), (1130, 600), (1060, 300)], 21, 34))
    paper = glow(flat("#f2efe6"), (500, 300), 900, "#ffffff", 0.6)
    m = torn([(0, 0), (1190, 0), (1120, 210), (1210, 430), (1090, 640), (1180, 880), (0, 880)], 9, 40)
    sh = tint(ImageChops.offset(m, 14, 16).filter(ImageFilter.GaussianBlur(16)).point(lambda v: int(v * 0.5)), "#000000")
    im.alpha_composite(sh)
    im.paste(flat("#fffdf6"), (0, 0), ImageChops.offset(m, 9, 4))
    im.paste(paper, (0, 0), m)
    put(im, words("YOUR AD\nHERE", "marker", 260, "#22252c", lead=0.92), (560, 330), (900, 480), 3)
    put(im, words("The last client is in prison.", "marker", 90, "#b0141c"), (560, 650), (860, 90), 2)
    put(im, words("CALL 555-OOPS.  WE ACCEPT CASH, COUCHES AND KIDNEYS.", "wysoki", 60, "#22252c", spacing=2), (560, 790), (900, 44))
    phot = Image.new("RGBA", (560, 700), (252, 250, 243, 255))
    wall = fade("#b9c0c4", "#8f979c", 90, 500, 570)
    dd = ImageDraw.Draw(wall)
    for i in range(8):
        dd.line((0, 40 + i * 70, 500, 40 + i * 70), fill=(90, 98, 104, 255), width=3)
        dd.text((14, 44 + i * 70), "%d'%d" % (6 - i // 3, 9 - i % 3 * 3), font=font("maszyna", 26), fill=(70, 78, 84, 255))
    put(wall, cast(cut("areszt", height=590), 14, 8, 12, 0.35), (252, 596), anchor="mb")
    phot.alpha_composite(wall, (30, 30))
    put(phot, words("previous client", "marker", 54, "#22252c"), (280, 648), (420, 50), 1)
    put(im, cast(phot, 14, 18, 18, 0.55), (1610, 440), (600, 780), -6)
    tape = Image.new("RGBA", (210, 62), (226, 208, 150, 215))
    put(im, cast(tape, 3, 5, 5, 0.35), (1575, 74), turn=4)
    return im


def torn(pts, seed, rough):
    """Maska z podartym brzegiem."""
    r = np.random.default_rng(seed)
    out = []
    for i, a in enumerate(pts):
        b = pts[(i + 1) % len(pts)]
        n = max(2, int(math.dist(a, b) / 22))
        edge = (a[0] in (0, W) and a[0] == b[0]) or (a[1] in (0, H) and a[1] == b[1])
        for k in range(n):
            t = k / n
            q = 0 if edge or k == 0 else rough
            out.append((a[0] + (b[0] - a[0]) * t + r.uniform(-q, q), a[1] + (b[1] - a[1]) * t + r.uniform(-q, q) * 0.4))
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(out, fill=255)
    return m.filter(ImageFilter.GaussianBlur(1))


def a_pivot():
    k = cloud(W, H, 5, 31, 6)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.hypot((xx - 1430) / 1.25, yy - 560) / 760 + (k - 0.5) * 0.85
    stops = [(0.0, (255, 250, 214)), (0.22, (255, 214, 92)), (0.42, (255, 136, 28)), (0.62, (196, 52, 14)), (0.82, (70, 24, 20)), (1.05, (16, 20, 28)), (1.6, (8, 12, 20))]
    c = np.stack([np.interp(d, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
    im = Image.fromarray(np.dstack([c, np.full((H, W), 255)]).astype("u1"), "RGBA")
    r = np.random.default_rng(3)
    sp = Image.new("RGBA", (W, H))
    q = ImageDraw.Draw(sp)
    for _ in range(170):
        a, t, l = r.uniform(0, math.tau), r.uniform(180, 1100), r.uniform(8, 60)
        x, y = 1430 + math.cos(a) * t * 1.2, 560 + math.sin(a) * t
        q.line((x, y, x + math.cos(a) * l, y + math.sin(a) * l), fill=(255, int(r.uniform(150, 235)), 90, 230), width=int(r.uniform(2, 5)))
    im.alpha_composite(sp)
    s = Image.open(os.path.join(CUT, "pivot.webp")).convert("RGBA")
    put(im, s, (1460, 1010), (None, 1040), anchor="mb")
    im.alpha_composite(shade(0, 0.85, 0, 1150, "#05070d"))
    put(im, words("THIS SUMMER, THE STAIRS FIGHT BACK", "wysoki", 60, "#ffd9a0", spacing=8), (500, 130), (820, 42))
    put(im, words("PIVOT 3", "wojsko", 360, ("#ffffff", "#ff9a2e"), "#2a0a04", 8, "#7a1c06", (0, 16), 20), (500, 320), (880, 260))
    put(im, words("LANDING ZONE", "wysoki", 130, "#ffffff", spacing=26), (500, 500), (800, 90))
    small(im, "A CHUCK L. HEEVE FILM   STARRING ANNA O'CLYNE   PHIL A. DUST   AND THE COUCH", (500, 636), "#f3e3cc", 36, name="wysoki")
    small(im, "STUNTS BY PEOPLE WITHOUT INSURANCE   ·   NO DOORFRAMES WERE SPARED", (500, 684), "#f3e3cc", 36, name="wysoki")
    put(im, words("ONLY IN THEATERS. TAKE THE ELEVATOR.", "wysoki", 80, "#ff9a2e", spacing=4), (500, 780), (820, 52))
    return im


def a_twarze():
    im = fade("#ffffff", "#ffe3ee", 90)
    slant(im, [(0, 640), (W, 560), (W, H), (0, H)], "#c4124f")
    for i, (n, t, c, y) in enumerate((("twarz_a", "BEFORE", "#3c444f", 0), ("twarz_b", "AFTER", "#c4124f", -14), ("twarz_c", "AFTER WARRANTY", "#3c444f", 0))):
        x = 1030 + i * 372
        f = Image.new("RGBA", (344, 560), (255, 255, 255, 255))
        bg = fade(*[("#c7d0da", "#9aa6b3"), ("#ffc3dc", "#ff7fb0"), ("#c7d0da", "#9aa6b3")][i], 90, 316, 446)
        if i == 1:
            rays(bg, (158, 200), 20, "#ffffff", 90)
        put(bg, cut(n, height=430), (158, 470), anchor="mb")
        f.alpha_composite(bg, (14, 14))
        put(f, words(t, "wysoki", 70, c, spacing=2), (172, 510), (306, 52))
        put(im, cast(f, 10, 14, 16, 0.35), (x, 360 + y), turn=(2.2, -1.2, 1.6)[i])
    put(im, words("SMILE.", "gruby", 200, "#c4124f"), (64, 170), (640, 200), anchor="lm")
    put(im, words("YOU HAVE TO.", "gruby", 200, "#c4124f"), (64, 390), (760, 200), anchor="lm")
    put(im, words("DISCOUNT FACES CLINIC", "wysoki", 110, "#ffffff", spacing=4), (70, 742), (700, 80), anchor="lm")
    put(im, words("Now 40% licensed!", "pismo", 90, "#ffffff"), (1860, 740), (520, 80), 2, "rm")
    small(im, "Results are permanent. So is Kevin, our surgeon-ish.", (72, 822), "#ffffff", 36, "lm")
    return im


def a_wypadek():
    im = glow(fade("#cfe6f2", "#f7f3e8", 90), (1500, 250), 700, "#ffd08a", 0.6)
    slant(im, [(0, 744), (W, 744), (W, H), (0, H)], "#6d7780")
    m = cloud(W, H, 4, 17, 5)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    sm = np.clip((m - 0.42) * 3.2, 0, 1) * np.clip(1 - np.abs(xx - 1640 - (420 - yy) * 0.35) / 330, 0, 1) * np.clip((470 - yy) / 260, 0, 1)
    im.alpha_composite(tint(Image.fromarray((sm * 235).astype("u1")), "#3a3a40"))
    ground(im, 1430, 806, 1000, 56, 0.45)
    put(im, cut("wypadek", height=870), (1420, 846), anchor="mb")
    put(im, words("YOU CRASH.\nWE THINK\nABOUT IT.", "plakat", 190, "#1d3b57", align="left", lead=0.96), (74, 330), (720, 500), anchor="lm")
    bar(im, (0, 690, 900, 846), "#1d3b57")
    put(im, words("THOUGHTS & PRAYERS", "kino", 90, "#ffffff", spacing=2), (74, 742), (720, 62), anchor="lm")
    put(im, words("INSURANCE  ·  COVERS EVERYTHING UNTIL SOMETHING HAPPENS", "wysoki", 44, "#ffd36b", spacing=1), (76, 808), (760, 36), anchor="lm")
    return im


def a_boom():
    im = glow(fade("#5e6b2e", "#2e3517", 90), (1450, 420), 780, "#c9c46a", 0.7)
    dots(im, "#1f2410", 30, k0=0.9, k1=-0.7, angle=0, alpha=110)
    for i in range(24):
        x = i * 100 - 60
        slant(im, [(x, 806), (x + 50, 806), (x + 10, H), (x - 40, H)], "#ffc21f")
    lay = Image.new("RGBA", (W, H))
    ImageDraw.Draw(lay).rectangle((0, 796, W, 806), fill=(24, 26, 16, 255))
    im.alpha_composite(lay)
    ground(im, 1460, 800, 620, 56, 0.55)
    put(im, cast(cut("boom", height=780), 16, 14, 18, 0.4), (1450, 812), anchor="mb")
    put(im, words("911 PUTS YOU\nON HOLD.", "wojsko", 190, "#ffc21f", "#1b1e10", 10, "#1b1e10", (8, 12), align="left", lead=1.0), (70, 250), (960, 360), anchor="lm")
    put(im, words("UNCLE BOOM DOESN'T.", "wojsko", 110, "#ffffff", "#1b1e10", 8, align="left"), (72, 500), (930, 100), anchor="lm")
    put(im, words("Self-defense for people with no self-control.", "maszyna", 62, "#ffffff", "#1b1e10", 5, align="left"), (74, 610), (900, 60), anchor="lm")
    put(im, words("SENIORS SHOOT HALF PRICE ON TUESDAYS", "wysoki", 80, "#ffc21f", "#1b1e10", 7, spacing=2), (74, 716), (840, 56), anchor="lm")
    return im


def a_moneta():
    im = glow(fade("#141034", "#3a1a7a", 60), (1420, 430), 900, "#7a4bff", 0.6)
    d = Image.new("RGBA", (W, H))
    q = ImageDraw.Draw(d)
    pts, r, y = [], np.random.default_rng(12), 700.0
    for i in range(34):
        y += r.uniform(-52, 30) if i < 22 else r.uniform(-4, 86)
        pts.append((i * 64, max(90, min(840, y))))
    q.polygon(pts + [(pts[-1][0], H), (0, H)], fill=(110, 255, 190, 34))
    q.line(pts, fill=(120, 255, 196, 170), width=7, joint="curve")
    for gx in range(0, W, 128):
        q.line((gx, 0, gx, H), fill=(255, 255, 255, 16), width=2)
    for gy in range(0, H, 110):
        q.line((0, gy, W, gy), fill=(255, 255, 255, 16), width=2)
    im.alpha_composite(d)
    im.alpha_composite(shade(0, 0.96, 0, 1250, "#120c30"))
    ground(im, 1440, 826, 1100, 60, 0.6)
    put(im, cast(cut("moneta", height=800), 14, 14, 22, 0.4), (1480, 890), anchor="mb")
    put(im, words("COUCHCOIN", "gruby", 230, ("#fff3b0", "#ffb21f"), "#2a0f5c", 12, "#1a0940", (8, 16), 14), (470, 210), (820, 200))
    put(im, words("SIT ON IT UNTIL\nIT'S WORTHLESS", "wysoki", 170, "#ffffff", spacing=3, lead=0.98), (470, 470), (800, 280))
    bar(im, (90, 664, 850, 746), "#6effbe", 41)
    put(im, words("BACKED BY 100% REAL FEELINGS", "wysoki", 70, "#141034", spacing=2), (470, 708), (680, 48))
    small(im, "Not financial advice. Not financial anything.", (470, 806), "#ffffff", 38)
    return im


def a_randka():
    im = glow(fade("#b3124a", "#7a0a3a", 60), (1450, 380), 720, "#ff9cc8", 0.85)
    r = np.random.default_rng(4)
    for _ in range(26):
        x, y, s = r.uniform(780, W), r.uniform(20, 640), r.uniform(14, 46)
        h = heart(int(s * 2), "#ffffff")
        h.putalpha(h.getchannel("A").point(lambda v: int(v * 0.42)))
        put(im, h, (x, y), turn=r.uniform(-25, 25))
    ground(im, 1430, 830, 980, 60, 0.4, "#5a0a2a")
    put(im, cast(cut("randka", height=780), 14, 14, 18, 0.3, "#5a0a2a", rim=9), (1430, 852), anchor="mb")
    put(im, words("THEY SAID NO?\nASK THEIR SISTER.", "gruby", 170, "#ffffff", "#5a0428", 10, align="left", lead=1.0), (64, 270), (900, 330), anchor="lm")
    put(im, heart(130, "#ffffff"), (130, 560))
    put(im, words("2", "gruby", 90, "#b3124a"), (130, 556), (50, 62))
    put(im, words("Second Opinion Dating", "pismo", 110, "#ffffff", drop=5), (215, 560), (640, 100), anchor="lm")
    put(im, words("12 MILLION SINGLES. MOST OF THEM FOR A REASON.", "wysoki", 66, "#ffd84f", spacing=2), (66, 700), (800, 48), anchor="lm")
    small(im, "Photo shows an actual match. Both have asked us not to use it.", (68, 790), "#ffffff", 35, "lm")
    return im


def heart(s, color):
    k = 3
    n = s * k
    im = Image.new("RGBA", (n, n))
    pts = [(16 * math.sin(t) ** 3, -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in np.linspace(0, math.tau, 80)]
    ImageDraw.Draw(im).polygon([(n / 2 + x * n / 35, n / 2 + (y - 2) * n / 35) for x, y in pts], fill=rgb(color) + (255,))
    return im.resize((s, s), Image.LANCZOS)


def a_earl():
    im = fade("#ffcf6a", "#ff8a3c", 90, mid=0.6)
    rays(im, (1300, 640), 28, "#fff0b8", 70)
    r = np.random.default_rng(9)
    for base, amp, c in ((610, 90, "#d9603a"), (690, 60, "#a83f2c")):             # góry stołowe
        x, pts = 0, [(0, H)]
        lvl = base
        while x < W:
            lvl = base - r.uniform(0, amp) if r.random() < 0.5 else base
            w = r.uniform(120, 330)
            pts += [(x, lvl), (x + w, lvl)]
            x += w + r.uniform(20, 60)
        slant(im, pts + [(W, H)], c)
    slant(im, [(0, 740), (W, 740), (W, H), (0, H)], "#e8b06a")
    ground(im, 1400, 818, 1180, 60, 0.45, "#3a1408")
    put(im, cast(cut("earl", height=690), 14, 12, 16, 0.3), (1560, 872), anchor="mb")
    wood = np.asarray(Image.fromarray((np.random.default_rng(5).random((150, 14)) * 255).astype("u1")).resize((790, 760), Image.BICUBIC), np.float32)[..., None] / 255
    plank = Image.fromarray(np.dstack([(np.array((74, 34, 18), np.float32) * (0.78 + 0.42 * wood)).clip(0, 255), np.full((760, 790), 255)]).astype("u1"), "RGBA")
    q = ImageDraw.Draw(plank)
    for y in (190, 380, 570):
        q.line((0, y, 790, y), fill=(28, 12, 6, 255), width=7)
    q.rectangle((14, 14, 775, 745), outline=(255, 207, 106, 255), width=7)
    put(im, cast(plank, 14, 16, 16, 0.5, "#2a0c04"), (440, 446), turn=-1.0)
    put(im, words("BIG EARL'S", "kino", 210, "#fff3d6"), (440, 180), (680, 150), -1)
    put(im, words("USED TRUCKS", "plakat", 150, "#ffb52e"), (440, 330), (680, 130), -1)
    put(im, words("If it runs, it's stolen.\nIf it don't, it's $995.", "pismo", 110, "#ffffff", align="center"), (440, 520), (680, 200), -1)
    put(im, words("NO CREDIT? NO TITLE? NO PROBLEM.", "wysoki", 76, "#ffcf6a", spacing=2), (440, 728), (680, 56), -1)
    return im


def a_kasyno():
    im = glow(fade("#4a0714", "#16040a", 90), (1420, 470), 900, "#d8303c", 0.6)
    for a in (-24, -8, 9, 25):                                                                  # reflektory
        x = 1500 + a * 10
        q = Image.new("L", (W, H), 0)
        ImageDraw.Draw(q).polygon([(x, 560), (x + a * 30 - 90, -40), (x + a * 30 + 90, -40)], fill=70)
        im.alpha_composite(tint(q.filter(ImageFilter.GaussianBlur(14)), "#ffd98a"))
    ground(im, 1420, 800, 1180, 80, 0.7)
    put(im, cast(cut("kasyno", width=1060), 10, 14, 20, 0.5), (1490, 850), anchor="mb")
    put(im, words("THE", "kino", 100, "#ffe2a0", spacing=14), (490, 116), (150, 66))
    put(im, words("GOLDEN\nCOUCH", "kino", 260, ("#fff1c0", "#e09a1c"), "#3a0a0a", 8, "#7a3a08", (0, 14), 16, lead=0.98), (490, 340), (820, 370))
    put(im, words("BRING MONEY. OR A COUCH.", "wysoki", 120, "#ffffff", spacing=4), (490, 610), (800, 84))
    put(im, words("Your rent misses you already.", "pismo", 84, "#ffd36b"), (490, 710), (640, 76))
    small(im, "CASINO  ·  CASHIER  ·  PAWN SHOP  ·  THERAPIST (THURSDAYS)", (490, 794), "#ffffff", 40, name="wysoki")
    b = Image.new("RGBA", (W, H))
    q = ImageDraw.Draw(b)
    lit = Image.new("L", (W, H), 0)
    ql = ImageDraw.Draw(lit)
    pts = [(x, y) for x in np.linspace(26, W - 26, 52) for y in (26, H - 26)] + [(x, y) for y in np.linspace(26, H - 26, 23) for x in (26, W - 26)]
    for i, (x, y) in enumerate(pts):
        ql.ellipse((x - 11, y - 11, x + 11, y + 11), fill=255)
        q.ellipse((x - 11, y - 11, x + 11, y + 11), fill=(255, 240, 190, 255))
    im.alpha_composite(tint(lit.filter(ImageFilter.GaussianBlur(14)).point(lambda v: min(255, v * 2)), "#ffb02e"))
    im.alpha_composite(b)
    return im


def a_pigula():
    im = glow(fade("#7fd0ff", "#eaf8ff", 90, mid=0.42), (1650, 100), 620, "#fffbe0", 0.8)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    c = np.clip((cloud(W, H, 4, 8, 5) - 0.52) * 5, 0, 1) * np.clip((430 - yy) / 300, 0, 1)
    im.alpha_composite(tint(Image.fromarray((c * 235).astype("u1")), "#ffffff"))
    s = Image.open(os.path.join(CUT, "pigula.webp")).convert("RGBA")
    im.alpha_composite(s.resize((W, H), Image.LANCZOS))
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).ellipse((-420, -160, 1040, 800), fill=242)
    im.alpha_composite(tint(m.filter(ImageFilter.GaussianBlur(110)), "#ffffff"))
    put(im, words("Numbitol", "pismo", 280, "#c2185b"), (430, 200), (700, 230))
    put(im, words("FEEL NOTHING.", "gruby", 150, "#0f3f78"), (430, 375), (690, 120))
    put(im, words("Side effects include feeling.", "zwykly", 76, "#14202c", weight=700), (430, 478), (640, 66))
    bar(im, (0, 756, W, H), "#0f3f78")
    small(im, "May cause calm, extreme calm, taxes, or a second Kevin. Your house is probably OK.", (W // 2, 794), "#ffffff", 42)
    small(im, "Ask your doctor to stop asking questions.", (W // 2, 846), "#bfe0ff", 36)
    return im


def a_bank():
    im = glow(fade("#0e3b2c", "#06211a", 90), (1500, 430), 800, "#3f8f63", 0.6)
    for i in range(9):                                                                           # giloszowe linie jak na banknocie
        q = ImageDraw.Draw(im)
        q.line([(x, 90 + i * 88 + 26 * math.sin(x / 90 + i)) for x in range(0, 1010, 12)], fill=(30, 92, 68, 255), width=2)
    pig = Image.open(os.path.join(ROOT, "assets/ui/bank/swinka_panika.png")).convert("RGBA")
    ground(im, 1480, 690, 560, 70, 0.55)
    put(im, pig, (1490, 716), (None, 560), anchor="mb")
    s = Image.open(os.path.join(CUT, "bank.webp")).convert("RGBA")
    put(im, cast(s, 16, 14, 16, 0.45), (1500, 440), (None, 960))
    im.alpha_composite(shade(0, 0.85, 0, 1250, "#07241c"))
    slant(im, [(0, 0), (22, 0), (22, H), (0, H)], "#d9b75a")
    put(im, words("YOUR MONEY\nIS SAFE.", "plakat", 210, "#f7efd8", align="left", lead=0.96), (84, 250), (800, 370), anchor="lm")
    put(im, words("From you.", "pismo", 170, "#e8c35e"), (88, 500), (520, 130), anchor="lm")
    bar(im, (88, 606, 860, 610), "#d9b75a")
    put(im, words("BANK OF DEBT", "etykieta", 130, "#f7efd8", spacing=4), (86, 690), (640, 84), anchor="lm")
    small(im, "Missed a payment? We never miss.", (88, 784), "#ffffff", 42, "lm")
    return im


def a_noga():
    im = fade("#ffe14a", "#ffc400", 90)
    slant(im, [(0, 730), (W, 690), (W, H), (0, H)], "#17181c")
    dots(im, "#e8a400", 30, k0=-0.6, k1=0.8, angle=0, alpha=120)
    slant(im, [(0, 730), (W, 690), (W, H), (0, H)], "#17181c")
    q = ImageDraw.Draw(im)
    for i in range(9):                                                                           # kreski uderzenia
        a = math.radians(200 + i * 17.5)
        q.line((1470 + math.cos(a) * 560, 480 + math.sin(a) * 380, 1470 + math.cos(a) * 690, 480 + math.sin(a) * 480), fill=(23, 24, 28, 255), width=14)
    ground(im, 1470, 800, 900, 80, 0.6)
    put(im, cast(cut("noga", height=640), 14, 14, 18, 0.4), (1470, 838), anchor="mb")
    put(im, words("HIT BY A\nCOUCH?", "wysoki", 330, "#17181c", align="left", lead=0.90), (70, 270), (860, 420), anchor="lm")
    put(im, words("You may be entitled to another couch.", "marker", 90, "#8f0a14"), (74, 560), (880, 80), 1.2, "lm")
    put(im, words("SLIP, FALL & PARTNERS", "plakat", 90, "#ffe14a"), (74, 780), (700, 60), anchor="lm")
    put(im, words("1-800-OW-MY-BACK", "wysoki", 90, "#ffffff", spacing=4), (74, 842), (420, 40), anchor="lm")
    return im


def a_cola():
    im = glow(fade("#e01e30", "#8c0a18", 90), (1400, 400), 900, "#ff6a5c", 0.6)
    r = np.random.default_rng(3)
    lay = Image.new("RGBA", (W, H))
    q = ImageDraw.Draw(lay)
    for _ in range(130):
        x, y, s = r.uniform(0, W), r.uniform(0, H), r.uniform(4, 30) * r.uniform(0.4, 1)
        q.ellipse((x - s, y - s, x + s, y + s), outline=(255, 214, 206, 120), width=3, fill=(255, 190, 180, 34))
        q.ellipse((x - s * 0.5, y - s * 0.6, x - s * 0.1, y - s * 0.2), fill=(255, 255, 255, 150))
    im.alpha_composite(lay)
    wave = [(x, 560 + 60 * math.sin(x / 330 + 0.6) - x * 0.03) for x in range(0, W + 40, 16)]
    slant(im, wave + [(W, H), (0, H)], "#ffffff")
    slant(im, [(x, y + 26) for x, y in wave] + [(W, H), (0, H)], "#a10c1c")
    put(im, cast(cut("cola", height=870), 18, 16, 24, 0.45, "#2a0006"), (1450, 940), anchor="mb")
    put(im, words("Regret", "pismo", 360, "#ffffff", "#7a0612", 8, "#7a0612", (8, 14), 12), (460, 230), (760, 320), 4)
    put(im, words("COLA", "wysoki", 150, "#ffffff", spacing=60), (520, 440), (520, 110), 4)
    put(im, words("TASTE IT TWICE.", "wysoki", 190, "#ffffff", spacing=4), (76, 700), (760, 126), anchor="lm")
    small(im, "0% sugar. 0 survivors in the focus group.", (78, 808), "#ffffff", 40, "lm")
    return im


def a_czytasz():
    """Miejska kampania bezpieczeństwa: sam tekst."""
    im = flat("#ffc21a")
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((26, 26, W - 26, H - 26), 60, outline=(20, 20, 22, 255), width=16)
    put(im, words("STOP READING\nBILLBOARDS.", "wysoki", 330, "#141416", align="left", lead=0.92, spacing=4), (110, 300), (1240, 440), anchor="lm")
    put(im, words("That was a cyclist.", "marker", 130, "#8f0a14"), (116, 610), (980, 110), 1.5, "lm")
    small(im, "COUCH CITY DEPARTMENT OF TRAFFIC  ·  EYES ON THE ROAD, KEVIN", (116, 772), "#141416", 44, "lm", name="wysoki")
    s = Image.new("RGBA", (560, 560))
    q = ImageDraw.Draw(s)
    q.polygon([(280, 6), (554, 280), (280, 554), (6, 280)], fill=(20, 20, 22, 255))
    q.polygon([(280, 26), (534, 280), (280, 534), (26, 280)], fill=(255, 246, 222, 255))
    for cx, cy, bent in ((190, 356, 0), (384, 340, 1)):                                          # rower po spotkaniu z autem
        if bent:
            pts = [(cx + (62 + 13 * math.sin(3 * t)) * math.cos(t), cy + (62 + 13 * math.sin(3 * t)) * math.sin(t) * 0.82) for t in np.linspace(0, math.tau, 60)]
            q.line(pts + pts[:1], fill=(20, 20, 22, 255), width=13, joint="curve")
        else:
            q.ellipse((cx - 62, cy - 62, cx + 62, cy + 62), outline=(20, 20, 22, 255), width=13)
    for a, b in (((190, 356), (262, 262)), ((262, 262), (352, 276)), ((352, 276), (270, 362)), ((270, 362), (190, 356)), ((270, 362), (246, 236)), ((384, 340), (346, 230)), ((222, 236), (272, 232)), ((346, 230), (392, 214))):
        q.line((*a, *b), fill=(20, 20, 22, 255), width=14)
    for i in range(3):
        a = math.radians(-50 + i * 32)
        q.line((424 + math.cos(a) * 30, 262 + math.sin(a) * 30, 424 + math.cos(a) * 72, 262 + math.sin(a) * 72), fill=(179, 20, 31, 255), width=13)
    put(im, cast(s, 12, 14, 12, 0.35), (1660, 430), (640, 640), 0)
    return im


# --- Plakaty na przystanki i słupy (te same marki, pion 2:3) ---------------------------------------------

def poster(i):
    """Plakat 1024 x 1536; numer jak w tools/buildings/signs.py (kolejność w atlasie szyldów)."""
    w, h = 1024, 1536
    if i == 0:
        im = rays(fade("#3fb0a6", "#1b6f72", 90, w, h), (512, 860), 24, "#7fd6c6", 90)
        put(im, words("COUCH\nTHERAPY", "gruby", 240, "#ffffff", "#0d2c33", 12, lead=0.96), (512, 250), (900, 400))
        ground(im, 512, 1130, 900, 70, 0.5)
        put(im, cast(cut("noga", width=940), 12, 16, 18, 0.4), (512, 1180), anchor="mb")
        bar(im, (0, 1240, w, h), "#0d2c33")
        put(im, words("It has seen things.\nLet it talk.", "pedzel", 130, "#ffd36b"), (512, 1385), (860, 220))
    elif i == 1:
        im = fade("#7a0f1a", "#3c060d", 90, w, h)
        rays(im, (512, 760), 22, "#a81f2c", 120)
        put(im, words("DIVORCED?", "plakat", 230, "#ffffff"), (512, 190), (900, 190))
        f = Image.open(os.path.join(CUT, "dom.webp")).convert("RGBA").crop((880, 0, 1880, 880)).resize((1024, 901), Image.LANCZOS)
        night = fade("#0b1433", "#26407a", 90, 1024, 901)
        night.alpha_composite(f)
        im.alpha_composite(night, (0, 330))
        bar(im, (0, 1231, w, h), "#fff3dc")
        put(im, words("We'll take half too.", "pismo", 170, "#7a0f1a"), (512, 1325), (880, 140))
        put(im, words("DENIAL & SONS", "kino", 110, "#1d2a44", spacing=4), (512, 1452), (700, 80))
    elif i == 2:
        im = glow(fade("#0a7f8c", "#02303d", 90, w, h), (512, 760), 760, "#7ff5e4", 0.75)
        put(im, cast(cut("moist", height=1250, box=(0, 0, 1, 1)), 18, 18, 22, 0.4, "#012a33"), (560, 1590), (1120, None), anchor="mb")
        put(im, words("MOIST", "komiks", 420, "#ffffff", "#02222b", 18, "#02222b", (10, 22), spacing=4), (512, 230), (920, 380), 3)
        bar(im, (0, 1310, w, h), "#02222b")
        put(im, words("THE ENERGY DRINK\nNOBODY ASKED FOR", "wysoki", 150, "#e2ff4f", spacing=2), (512, 1425), (880, 190))
    elif i == 3:
        im = glow(fade("#1c0b3a", "#3b1470", 90, w, h), (512, 620), 760, "#8a2ad0", 0.75)
        rays(im, (512, 420), 36, "#c58bff", 30)
        put(im, cut("grzech", height=1130), (512, 1370), anchor="mb")
        bar(im, (0, 1080, w, h), "#1c0b3a")
        put(im, neon("GUILT-FREE\nGUILT", "gruby", 190, "#ff2fa8", "#fff0fa", 16), (512, 1210), (960, 350))
        put(im, words("Confess by text. $4.99 per sin.", "zwykly", 90, "#ffffff", weight=700), (512, 1420), (900, 80))
    elif i == 4:
        im = fade("#f8f3e6", "#eadfc6", 90, w, h)
        bar(im, (0, 0, w, 420), "#163c34")
        put(im, words("RENT IS\nMURDER", "plakat", 220, "#fbf3df", lead=0.98), (512, 210), (860, 340))
        put(im, cast(cut("klitka", width=800), 18, 18, 24, 0.35), (512, 1250), anchor="mb")
        bar(im, (0, 1290, w, h), "#a01818")
        put(im, words("Kidneys accepted.", "pismo", 150, "#ffffff"), (512, 1375), (820, 120))
        put(im, words("CITY HOUSING DEPT.", "wysoki", 90, "#ffe2c0", spacing=4), (512, 1475), (640, 62))
    else:
        im = rays(flat("#f4efe2", w, h), (512, 800), 22, "#c5202e", 255)
        bar(im, (0, 0, w, 430), "#16356e")
        put(im, words("VOTE\nNOBODY", "wysoki", 290, "#ffffff", spacing=6, lead=0.92), (512, 222), (860, 370))
        put(im, cast(cut("nikt", height=860), 16, 16, 18, 0.4, rim=11), (512, 1385), anchor="mb")
        bar(im, (0, 1310, w, h), "#16356e")
        put(im, words("NOBODY CARES ABOUT YOU.", "wysoki", 130, "#ffffff", spacing=2), (512, 1420), (900, 100))
    return im.convert("RGB")


def a_couchers():
    im = fade("#d6ff3a", "#a6e800", 90)
    dots(im, "#7fc400", 34, k0=-0.7, k1=0.85, angle=0, alpha=170)
    slant(im, [(1150, 0), (1700, 0), (1330, H), (780, H)], "#ffffff", 70)
    slant(im, [(1770, 0), (1850, 0), (1480, H), (1400, H)], "#ffffff", 70)
    ground(im, 1440, 822, 1100, 70, 0.45, "#1a2400")
    put(im, cast(cut("couchers", height=770), 16, 16, 20, 0.35, "#1a2400"), (1420, 892), anchor="mb")
    put(im, lean(words("COUCHERS", "gruby", 300, "#121316", spacing=4)), (56, 176), (900, 230), anchor="lm")
    put(im, words("BORN TO RUN.\nWORN TO SIT.", "wysoki", 210, "#121316", align="left", spacing=3, lead=0.96), (70, 446), (660, 310), anchor="lm")
    bar(im, (70, 646, 690, 752), "#121316", 12)
    put(im, words("NOW WITH REAL COUCH SPRINGS", "wysoki", 72, "#d6ff3a", spacing=1), (380, 700), (560, 60))
    small(im, "0 steps were taken to make this ad.", (72, 812), "#121316", 43, "lm")
    put(im, cast(star(16, 138, 116, "#dc1f2c", "#ffffff", 9), 8, 10, 10, 0.35), (1878, 160))
    put(im, words("$299", "komiks", 120, "#ffffff"), (1878, 140), (190, 90), 7)
    put(im, words("PER FOOT", "wysoki", 60, "#ffffff", spacing=2), (1873, 204), (150, 40), 7)
    return im


def a_drift():
    im = fade("#2b1055", "#ff6a88", 90, mid=0.62)
    im = glow(im, (1330, 430), 760, "#ffb347", 0.75)
    sun = Image.new("L", (W, H), 0)
    q = ImageDraw.Draw(sun)
    q.ellipse((1330 - 330, 400 - 330, 1330 + 330, 400 + 330), fill=255)
    for i in range(8):                                                                           # paski na słońcu
        y = 420 + i * 40
        q.rectangle((0, y, W, y + 6 + i * 3), fill=0)
    disc = Image.new("RGBA", (W, H))
    disc.paste(fade("#fff27a", "#ff3d86", 90, W, 660), (0, 70))
    im.paste(disc, (0, 0), sun)
    r = np.random.default_rng(8)
    pts, x = [(0, 640)], 0
    while x < W:                                                                                 # góry na horyzoncie
        x += r.uniform(90, 200)
        pts.append((x, r.uniform(500, 610) if len(pts) % 2 else r.uniform(590, 640)))
    slant(im, pts + [(W, 640), (W, 700), (0, 700)], "#3a1458")
    slant(im, [(0, 660), (W, 660), (W, H), (0, H)], "#1c1430")
    for i in range(-14, 15):                                                                     # siatka drogi
        slant(im, [(1100 + i * 60 - 1, 660), (1100 + i * 60 + 1, 660), (1100 + i * 330 + 5, H), (1100 + i * 330 - 5, H)], "#ff5fa8", 90)
    for i in range(5):
        y = 672 + i * i * 13
        slant(im, [(0, y), (W, y), (W, y + 2 + i), (0, y + 2 + i)], "#ff5fa8", 90)
    ground(im, 1420, 812, 900, 60, 0.7)
    put(im, cast(cut("drift", height=760), 12, 14, 16, 0.4), (1530, 846), anchor="mb")
    im.alpha_composite(shade(0, 0.62, 0, 900, "#1c0b3a"))
    put(im, lean(words("SHE BRAKES\nFOR NOBODY.", "gruby", 210, "#ffffff", "#2b0f4a", 12, align="left", lead=0.98), 0.14), (52, 250), (860, 340), anchor="lm")
    put(im, words("Grandma Drift Club", "pismo", 150, "#ffe45e", "#2b0f4a", 8), (66, 492), (700, 130), anchor="lm")
    bar(im, (66, 590, 690, 726), "#ffe45e", 14)
    put(im, words("AVERAGE AGE: 82.\nAVERAGE SPEED: ALSO 82.", "wysoki", 80, "#2b0f4a", align="left", spacing=2, lead=0.98), (92, 658), (572, 112), anchor="lm")
    small(im, "Sundays, right after church. Bring a casserole.", (68, 796), "#ffffff", 44, "lm")
    return im


def a_lodz():
    im = glow(fade("#58b9f2", "#eaf8ff", 90, mid=0.40), (1720, 90), 560, "#fffbe0", 0.85)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    c = np.clip((cloud(W, H, 4, 14, 5) - 0.53) * 5, 0, 1) * np.clip((380 - yy) / 260, 0, 1) * np.clip((xx - 850) / 300, 0, 1)
    im.alpha_composite(tint(Image.fromarray((c * 240).astype("u1")), "#ffffff"))
    s = Image.open(os.path.join(CUT, "lodz.webp")).convert("RGBA")
    im.alpha_composite(s.resize((W, H), Image.LANCZOS))
    slant(im, [(0, 0), (900, 0), (740, H), (0, H)], "#0f2747")
    slant(im, [(900, 0), (922, 0), (762, H), (740, H)], "#f4b431")
    put(im, words("YOUR DREAM JOB.", "wysoki", 250, "#ffffff", spacing=3), (64, 150), (740, 170), anchor="lm")
    put(im, words("HIS DREAM BOAT.", "wysoki", 250, "#f7c948", spacing=3), (64, 330), (720, 170), anchor="lm")
    bar(im, (66, 452, 300, 460), "#f7c948")
    put(im, words("GRINDSET ACADEMY", "plakat", 100, "#ffffff"), (64, 536), (680, 80), anchor="lm")
    put(im, words("Sleep is for shareholders.", "pismo", 96, "#f7c948"), (66, 640), (620, 84), anchor="lm")
    small(im, "$999 per seminar.", (68, 744), "#ffffff", 46, "lm")
    small(im, "Paddles sold separately.", (68, 808), "#ffffff", 42, "lm")
    return im


ORDER = ["couch", "sofaking", "dom", "moist", "grzech", "klitka", "nikt", "wolne", "pivot", "twarze", "wypadek", "boom", "moneta", "randka", "earl", "kasyno", "pigula", "bank", "noga", "cola", "czytasz", "couchers", "drift", "lodz"]


def make(name):
    REPORT.clear()
    return printed(globals()["a_" + name](), ORDER.index(name), 1.0)


def preview(folder, names):
    os.makedirs(folder, exist_ok=True)
    for n in names or ORDER:
        make(n).save(os.path.join(folder, n + ".jpg"), quality=92)
        for k, h, t in REPORT:
            if k < 4.5:
                print("SŁABO %-10s kontrast %.1f, wysokość %d: %s" % (n, k, h, t), flush=True)
