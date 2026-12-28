"""Napis nad menu warsztatu (assets/ui/workshop/banner.png): pomarańczowe litery z grubością, brązowy obrys, kremowa naklejka, taśma i klucz.

    python tools/ui/banner_warsztat.py [napis]
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
K = 4                                    # nadpróbkowanie
W, H = 900 * K, 196 * K
BROWN, ORANGE, SIDE, LIGHT, CREAM = (74, 38, 18), (238, 160, 58), (180, 98, 34), (252, 198, 112), (253, 246, 226)


def grow(m, r):
    """Pogrubienie maski o r px (na mniejszej kopii, bo filtr jest powolny)."""
    s = m.resize((W // 4, H // 4), Image.LANCZOS)
    n = max(1, round(r / 4))
    for _ in range(n):
        s = s.filter(ImageFilter.MaxFilter(3))
    return s.filter(ImageFilter.GaussianBlur(1.2)).resize((W, H), Image.BICUBIC).point(lambda v: min(255, max(0, (v - 96) * 4)))


def shift(m, dx, dy):
    return ImageChops.offset(m, dx, dy)


def main():
    word = sys.argv[1] if len(sys.argv) > 1 else "MOD SHOP"
    f = ImageFont.truetype(str(ROOT / "tools/textures/fonts/TitanOne-Regular.ttf"), 150 * K)
    face = Image.new("L", (W, H), 0)
    sizes = [f.getlength(c) * (0.55 if c == " " else 1.0) for c in word]
    gap = 7 * K
    x = (W - sum(sizes) - gap * (len(word) - 1)) / 2
    for i, c in enumerate(word):             # litery tańczą, jak w logo gry
        t = Image.new("L", (W, H), 0)
        cx = x + sizes[i] / 2
        ImageDraw.Draw(t).text((cx, H * 0.47 + (3 if i % 2 else -3) * K), c, font=f, fill=255, anchor="mm")
        face = ImageChops.lighter(face, t.rotate((-2.2, 1.6, -1.2, 2.0)[i % 4], Image.BICUBIC, center=(cx, H * 0.47)))
        x += sizes[i] + gap
    body = face
    for d in range(1, 12):                   # grubość liter w dół
        body = ImageChops.lighter(body, shift(face, 0, d * K))
    outline, sticker = grow(body, 7 * K), grow(body, 20 * K)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for m, col in ((sticker, CREAM), (outline, BROWN), (body, SIDE), (face, ORANGE)):
        im.paste(Image.new("RGBA", (W, H), col + (255,)), (0, 0), m)
    rim = ImageChops.subtract(face, shift(face, 2 * K, 3 * K)).filter(ImageFilter.GaussianBlur(K))     # jaśniejszy górny brzeg
    im.paste(Image.new("RGBA", (W, H), LIGHT + (255,)), (0, 0), ImageChops.multiply(rim, face))
    d = ImageDraw.Draw(im)
    rng = random.Random(4)
    cx, cy = W * 0.335, H * 0.42             # taśma w poprzek litery
    a = math.radians(-58)
    ux, uy, vx, vy = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
    L, B = 74 * K, 19 * K
    pts = [(L, -B), (-L, -B)]
    n = 7
    pts = [(-L + rng.uniform(-4, 4) * K, -B + 2 * B * i / n) for i in range(n + 1)] + [(L + rng.uniform(-4, 4) * K, B - 2 * B * i / n) for i in range(n + 1)]
    tape = Image.new("L", (W, H), 0)
    ImageDraw.Draw(tape).polygon([(cx + p * ux + q * vx, cy + p * uy + q * vy) for p, q in pts], fill=255)
    tape = ImageChops.multiply(tape, sticker)
    shade = shift(tape, 2 * K, 3 * K).filter(ImageFilter.GaussianBlur(3 * K)).point(lambda v: v * 0.35)
    im.paste(Image.new("RGBA", (W, H), (60, 34, 10, 255)), (0, 0), ImageChops.multiply(shade, sticker))
    im.paste(Image.new("RGBA", (W, H), (243, 212, 92, 255)), (0, 0), tape.point(lambda v: v * 0.93))
    for q in (-9, 3, 12):
        fold = Image.new("L", (W, H), 0)
        ImageDraw.Draw(fold).line([(cx - L * ux + q * K * vx, cy - L * uy + q * K * vy), (cx + L * ux + (q + 2) * K * vx, cy + L * uy + (q + 2) * K * vy)], fill=120, width=2 * K)
        im.paste(Image.new("RGBA", (W, H), (255, 238, 160, 255)), (0, 0), ImageChops.multiply(fold.filter(ImageFilter.GaussianBlur(K)), tape))
    wrench(im)
    im.resize((900, 196), Image.LANCZOS).save(ROOT / "assets/ui/workshop/banner.png", optimize=True)


def wrench(im):
    """Klucz płaski oparty o literę."""
    t = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(t)
    cx, cy, R = W * 0.565, H * 0.80, 17 * K
    d.rounded_rectangle([cx - 78 * K, cy - 7 * K, cx, cy + 7 * K], 7 * K, fill=255)
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    d.polygon([(cx + 2 * K, cy - 7 * K), (cx + 30 * K, cy - 9 * K), (cx + 30 * K, cy + 9 * K), (cx + 2 * K, cy + 7 * K)], fill=0)
    d.ellipse([cx - 88 * K, cy - 12 * K, cx - 64 * K, cy + 12 * K], fill=255)
    d.ellipse([cx - 82 * K, cy - 6 * K, cx - 70 * K, cy + 6 * K], fill=0)
    t = t.rotate(-24, Image.BICUBIC, center=(cx - 30 * K, cy))
    im.paste(Image.new("RGBA", (W, H), BROWN + (255,)), (0, 0), grow(t, 4 * K))
    im.paste(Image.new("RGBA", (W, H), (150, 158, 168, 255)), (0, 0), t)
    im.paste(Image.new("RGBA", (W, H), (214, 220, 228, 255)), (0, 0), ImageChops.subtract(t, shift(t, 0, 3 * K)).filter(ImageFilter.GaussianBlur(K)))


if __name__ == "__main__":
    main()
