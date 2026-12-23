"""Tapety pulpitu bez modeli 3D: kartony (wzorek z rzeczy do przewiezienia) i klasyczna (Kanapa 98).
python tools/ui/tapety.py      potrzebne: pillow. Reszta tapet: tools/preview/desktop_art.gd
"""
import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "../..")
OUT = os.path.join(ROOT, "assets/ui/tapety")
W, H = 1920, 1060


def kartony():
    rng = random.Random(98)
    im = Image.new("RGB", (W, H), (201, 150, 96))
    d = ImageDraw.Draw(im)
    for x in range(-H, W, 48):  # tektura w ukośne paski
        d.polygon([(x, H), (x + 24, H), (x + 24 + H, 0), (x + H, 0)], fill=(194, 142, 88))
    items = ["sofa_chesterfield", "lampa_stojaca", "lodowka_retro", "pianino", "monstera", "rower", "szafa_grajaca",
             "fotel_uszak", "telewizor_plaski", "gitara", "sejf_prezesa", "globus", "wanna_lwia", "zegar_stojacy", "akwarium", "pingwin_roman"]
    items = [i for i in items if os.path.exists(f"{ROOT}/assets/ui/zlecenia/rzeczy/{i}.webp")]
    k = 0
    for row in range(6):
        for col in range(10):
            pic = Image.open(f"{ROOT}/assets/ui/zlecenia/rzeczy/{items[k % len(items)]}.webp").convert("RGBA")
            k += 1 + (col == 9) * 3
            pic = pic.resize((132, 132), Image.LANCZOS).rotate(rng.uniform(-16, 16), Image.BICUBIC, expand=True)
            x = col * 205 + (102 if row % 2 else 0) - 20
            y = row * 186 + 6
            sh = Image.new("RGBA", pic.size, (70, 35, 10, 0))
            sh.putalpha(pic.getchannel("A").point(lambda a: a * 80 // 255))
            im.paste(sh, (x + 7, y + 9), sh)
            im.paste(pic, (x, y), pic)
    im.save(f"{OUT}/kartony.webp", quality=88)


def klasyczna():
    small = Image.new("RGB", (W // 4, H // 4), (0, 128, 128))
    d = ImageDraw.Draw(small)
    cx, cy = small.width // 2, small.height // 2 - 8
    font = ImageFont.truetype(f"{ROOT}/assets/ui/fonts/terminal.ttf", 60)
    d.fontmode = "1"
    # Kanapa z pikseli.
    px = ["..11111111111111..", ".1222222212222221.", ".1222222212222221.", ".1222222212222221.", "111222222122222111", "121111111111111121",
          "122122222122221221", "122122222122221221", "122111111111111221", "122222222222222221", "111111111111111111", ".11............11."]
    col = {"1": (48, 26, 12), "2": (214, 78, 52)}
    n = 5
    for y, line in enumerate(px):
        for x, c in enumerate(line):
            if c != ".":
                r = (cx - 9 * n + x * n, cy - 44 + y * n)
                d.rectangle((*r, r[0] + n - 1, r[1] + n - 1), fill=col[c])
    for dx, c in ((2, (0, 70, 70)), (0, (255, 246, 226))):
        d.text((cx + dx, cy + 22 + dx), "Kanapa 98", font=font, fill=c, anchor="mt")
    small.resize((W, H), Image.NEAREST).save(f"{OUT}/klasyczna.webp", quality=95)


kartony()
klasyczna()
