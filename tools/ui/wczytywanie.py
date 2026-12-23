"""Naklejki na ekran wczytywania: scenki z tools/preview/loading_art.tscn dostają biały margines, ciemny obrys i cień.
python tools/ui/wczytywanie.py <katalog ze scenkami>
"""
import os
import sys

from PIL import Image, ImageChops, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui/wczytywanie")


def grow(mask, r):
    """Pogrubienie maski o r pikseli (rozmycie i próg, więc rogi zostają okrągłe)."""
    big = mask
    for _ in range(3):
        big = big.filter(ImageFilter.GaussianBlur(r / 2.2)).point(lambda v: min(255, max(0, (v - 26) * 9)))
    return big


for name in ("kanapa", "przerwa", "pianino"):
    im = Image.open(os.path.join(sys.argv[1], name + ".png")).convert("RGBA")
    im = im.crop(im.getchannel("A").getbbox())
    pad = 44
    full = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    full.paste(im, (pad, pad))
    a = full.getchannel("A")
    ink, white = grow(a, 5), None
    white = grow(ink, 7)
    edge = grow(white, 4)
    out = Image.new("RGBA", full.size)
    shadow = ImageChops.offset(edge, 0, 12)
    out.paste((20, 12, 40, 90), (0, 0), shadow)
    for mask, color in ((edge, (43, 26, 16)), (white, (255, 246, 226)), (ink, (43, 26, 16))):
        layer = Image.new("RGBA", full.size, color + (255,))
        layer.putalpha(mask)
        out = Image.alpha_composite(out, layer)
    out = Image.alpha_composite(out, full)
    os.makedirs(OUT, exist_ok=True)
    out.save(os.path.join(OUT, name + ".webp"), quality=92, method=6)
    print(name, out.size)
