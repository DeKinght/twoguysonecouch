"""Ekran startowy silnika (assets/ui/start.png) z logo.png. Ikonę gry (icon.png, icon.ico) renderuje menu_render.py ikona.
python tools/ui/ekran_startowy.py
"""
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "../..")
# Ekran startowy: tło w kolorze ściany z menu (to samo w project.godot, boot_splash/bg_color), bo logo zjeżdża z niego prosto do menu.
start = Image.new("RGB", (1920, 1080), (38, 32, 36))
logo = Image.open(os.path.join(ROOT, "assets/ui/logo.png")).convert("RGBA")
logo = logo.resize((900, round(900 * logo.height / logo.width)), Image.LANCZOS)
start.paste(logo, ((1920 - logo.width) // 2, (1080 - logo.height) // 2), logo)
start.save(os.path.join(ROOT, "assets/ui/start.png"), optimize=True)
