"""Ikona gry (icon.png, icon.ico) i ekran startowy silnika (assets/ui/start.png) z assets/ui/ikona.svg i logo.png.
Podaje się ikona.svg wyrenderowaną w dużym rozmiarze (np. Image.load_svg_from_string w Godocie, skala 4):
python tools/ui/ikona_gry.py <ikona_1024.png>
"""
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "../..")
big = Image.open(sys.argv[1]).convert("RGBA")
big = big.crop(big.getchannel("A").getbbox())
side = max(big.size)
sq = Image.new("RGBA", (side, side))
sq.paste(big, ((side - big.width) // 2, (side - big.height) // 2))
sq.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"))
sq.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "icon.ico"), sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])

start = Image.new("RGB", (1920, 1080), (106, 82, 196))
logo = Image.open(os.path.join(ROOT, "assets/ui/logo.png")).convert("RGBA")
logo = logo.resize((900, round(900 * logo.height / logo.width)), Image.LANCZOS)
start.paste(logo, ((1920 - logo.width) // 2, (1080 - logo.height) // 2), logo)
start.save(os.path.join(ROOT, "assets/ui/start.png"), optimize=True)
