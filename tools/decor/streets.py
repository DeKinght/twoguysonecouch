"""Tabliczki z nazwami ulic: atlas 2048 x 2048, 4 kolumny x 16 rzędów po 512 x 128 (nazwy z scripts/levels/street_names.gd).

    python tools/decor/streets.py     -> assets/models/decor/street_names.webp
"""
import os
import re

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
W, H, K = 512, 128, 3                      # komórka i nadpróbkowanie
COLORS = [("#0d5a34", "#ffffff")] * 5 + [("#1b4a96", "#ffffff"), ("#6b3a1e", "#ffe9c2"), ("#0d5a34", "#ffffff")]
SUFFIX = {"AVE", "BLVD", "ST", "LN", "DR", "RD", "CT", "TER", "PL", "WAY", "PKWY", "HTS", "TRL", "CIR", "PASS"}


def names():
    with open(os.path.join(ROOT, "scripts/levels/street_names.gd"), encoding="utf-8") as f:
        body = re.search(r"const NAMES: Array\[String\] = \[(.*?)\n\]", f.read(), re.S)[1]
    out = re.findall(r'"([^"]+)"', body)
    assert len(out) <= 64, "atlas mieści 64 nazwy"
    return out


def face(size):
    return ImageFont.truetype(os.path.join(ROOT, "tools/textures/fonts/BebasNeue-Regular.ttf"), size)


def plate(text, i):
    r = np.random.default_rng(i * 7 + 1)
    bg, fg = COLORS[i % len(COLORS)]
    im = Image.new("RGB", (W * K, H * K), bg)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((8 * K, 8 * K, (W - 8) * K, (H - 8) * K), 14 * K, outline=fg, width=4 * K)
    closed = text.endswith("(CLOSED)")
    if closed:
        text = text[:-9]
    main, tail = text.rsplit(" ", 1) if text.rsplit(" ", 1)[-1] in SUFFIX else (text, "")
    hide = main == "[REDACTED]"
    big, room = 104, 280 if closed else W - 46
    while True:                                                                                  # nazwa duża, skrót (AVE, ST) mniejszy u góry jak na prawdziwych tablicach
        a, b = face(big * K), face(int(big * 0.52) * K)
        wa = 250 * K if hide else a.getlength(main)
        wb = b.getlength(tail) + 10 * K if tail else 0
        if wa + wb <= room * K or big < 40:
            break
        big -= 2
    x, y = ((330 if closed else W) * K - wa - wb) / 2, H * K / 2 + 3 * K
    if hide:
        d.rectangle((x, 34 * K, x + wa, 94 * K), fill="#0a0a0a")
    else:
        d.text((x, y), main, font=a, fill=fg, anchor="lm")
    if tail:
        d.text((x + wa + 10 * K, y - a.size * 0.34), tail, font=b, fill=fg, anchor="lt")
    im = im.resize((W, H), Image.LANCZOS)
    q = np.asarray(im, np.float32)
    # słońce i deszcz: lekko wypłowiałe plamy, ciemniejszy brzeg, zacieki od śrub
    n = np.asarray(Image.fromarray((r.random((5, 16)) * 255).astype("u1")).resize((W, H), Image.BICUBIC), np.float32)[..., None] / 255
    q = q * (0.90 + 0.16 * n) + 7 * n
    im = Image.fromarray(q.clip(0, 255).astype("u1"))
    if closed:                                                                                   # przekreślona pomarańczową taśmą
        t = Image.new("RGBA", (W, H))
        td = ImageDraw.Draw(t)
        td.polygon([(352, 0), (W, 0), (W, 128), (322, 128)], fill=(244, 120, 24, 255))
        im.paste(t, (0, 0), t)
        ImageDraw.Draw(im).text((426, 67), "CLOSED", font=face(62), fill=(20, 20, 20), anchor="mm")
    side = x / K - 14                                                                            # wolne miejsce obok napisu
    if r.random() < 0.7 and side > 58 and not closed:
        stickers(im, r)
    if r.random() < 0.22:
        bullets(im, r)
    return im


def stickers(im, r):
    """Wlepki i mazaj."""
    d = ImageDraw.Draw(im, "RGBA")
    x = int(r.choice([26, W - 74]))
    y = int(r.uniform(58, 78))
    kind = int(r.integers(0, 4))
    if kind == 0:
        d.ellipse((x, y, x + 40, y + 40), fill=(255, 210, 60, 255))
        d.ellipse((x + 10, y + 12, x + 16, y + 18), fill=(20, 20, 20, 255))
        d.ellipse((x + 24, y + 12, x + 30, y + 18), fill=(20, 20, 20, 255))
        d.arc((x + 9, y + 20, x + 31, y + 38), 200, 340, fill=(20, 20, 20, 255), width=3)
    elif kind == 1:
        d.rectangle((x - 4, y, x + 44, y + 34), fill=(245, 245, 240, 255))
        d.text((x + 20, y + 17), "555", font=face(28), fill=(200, 30, 40, 255), anchor="mm")
    elif kind == 2:
        for k in range(3):
            d.line([(x + k * 12 + 6 * np.sin(t * 2 + k), y + 40 - t * 6) for t in range(7)], fill=(236, 80, 170, 235), width=6)
    else:
        d.rounded_rectangle((x, y + 4, x + 42, y + 30), 6, fill=(240, 120, 30, 255))
        d.rectangle((x + 5, y + 10, x + 37, y + 18), fill=(250, 210, 160, 255))


def bullets(im, r):
    """Ktoś ćwiczył celność."""
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(int(r.integers(2, 4))):
        x, y = r.uniform(40, W - 40), r.choice([r.uniform(17, 24), r.uniform(H - 24, H - 17)])
        d.ellipse((x - 11, y - 11, x + 11, y + 11), fill=(205, 208, 212, 255))
        d.ellipse((x - 6, y - 6, x + 6, y + 6), fill=(18, 18, 20, 255))


def make(path):
    im = Image.new("RGB", (2048, 2048), "#0d5a34")
    for i, t in enumerate(names()):
        im.paste(plate(t, i), (i % 4 * W, i // 4 * H))
    im.save(path, quality=93, method=6)


if __name__ == "__main__":
    make(os.path.join(ROOT, "assets/models/decor/street_names.webp"))
