"""Zdjęcia na ekran wczytywania: scenki z tools/preview/loading_art.tscn na tle pokoju (ściana, listwa, podłoga) i rozmyte tło z ilustracji menu.
python tools/ui/wczytywanie.py <katalog ze scenkami>
"""
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "../..")
OUT = os.path.join(ROOT, "assets/ui/wczytywanie")
W, H = 1240, 700
FLOOR = 0.80                     # tu ściana spotyka podłogę
ROOMS = {"kanapa": ((214, 142, 62), (255, 214, 136)), "przerwa": ((84, 128, 118), (172, 206, 186)), "pianino": ((176, 92, 70), (240, 172, 128))}   # ściana w cieniu i w świetle


def room(dark, lit, rng):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    glow = np.clip(1 - np.hypot((x / W - 0.42) * 1.25, y / H - 0.34) / 0.80, 0, 1)[..., None] ** 1.1
    wall = np.array(dark, np.float32) * (1 - glow) + np.array(lit, np.float32) * glow
    grain = np.asarray(Image.fromarray((rng.random((H // 4, W // 4)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32)[..., None] / 255 - 0.5
    wall = wall * (1 + 0.035 * grain)
    line = int(H * FLOOR)
    depth = np.clip((y - line) / (H - line), 0, 1)
    boards = np.floor((x - W / 2) / (0.55 + depth * 0.75) / 118.0)
    seam = np.abs(((x - W / 2) / (0.55 + depth * 0.75) / 118.0) % 1.0 - 0.5) > 0.487
    tone = 1 + 0.07 * np.sin(boards * 12.9898) - 0.35 * seam
    wood = np.array((158, 98, 54), np.float32) * (tone * (0.80 + 0.32 * depth))[..., None] * (0.80 + 0.35 * glow)
    out = np.where((y >= line)[..., None], wood, wall)
    skirt = (y >= line - 26) & (y < line)
    out = np.where(skirt[..., None], np.array((240, 226, 198), np.float32) * (0.74 + 0.28 * glow) * np.where(y < line - 22, 1.04, 0.95)[..., None], out)
    return Image.fromarray(out.clip(0, 255).astype(np.uint8), "RGB").filter(ImageFilter.GaussianBlur(1.1)).convert("RGBA")


def cast(size, mask, move, blur, power):
    layer = Image.new("RGBA", size, (34, 18, 12, 255))
    layer.putalpha(ImageChops.offset(mask, *move).filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * power)))
    return layer


os.makedirs(OUT, exist_ok=True)
for name, (dark, lit) in ROOMS.items():
    im = Image.open(os.path.join(sys.argv[1], name + ".png")).convert("RGBA")
    im = im.crop(im.getchannel("A").getbbox())
    k = min((W - 130) / im.width, (H - 90) / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    out = room(dark, lit, np.random.default_rng(3))
    full = Image.new("RGBA", (W, H))
    full.paste(im, ((W - im.width) // 2, H - 46 - im.height))
    a = full.getchannel("A")
    flat = Image.new("L", (W, H))                        # cień leżący na podłodze: spłaszczona sylwetka
    low = a.crop((0, H - 46 - im.height, W, H - 46)).resize((W, 58))
    flat.paste(low, (0, H - 46 - 40))
    for layer in (cast((W, H), a, (26, 14), 22, 0.26), cast((W, H), flat, (6, 6), 9, 0.55), full):
        out = Image.alpha_composite(out, layer)
    out.convert("RGB").save(os.path.join(OUT, name + ".webp"), quality=90, method=6)
    print(name, out.size)

back = Image.open(os.path.join(ROOT, "assets/ui/menu_bg.jpg")).convert("RGB")
back = back.filter(ImageFilter.GaussianBlur(17)).resize((688, 384), Image.LANCZOS)
back.save(os.path.join(OUT, "tlo.webp"), quality=88, method=6)
