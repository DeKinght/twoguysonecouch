"""Okleiny busa: rysunek wektorowy (designs.py) -> assets/textures/liveries/livery_<nazwa>.png.

    python tools/liveries/make.py [nazwa ...]        (bez nazw: wszystkie; potrzebny Chromium: zmienna CHROMIUM albo w PATH)
    xvfb-run godot --path . res://tools/preview/livery_view.tscn -- <katalog> <nazwa ...>     - bus z czterech stron
    xvfb-run godot --path . res://tools/preview/livery_view.tscn -- assets/textures/liveries/icons icons <nazwa ...>
Nowa okleina = funkcja w designs.py + wpis w UpgradeCatalog ("livery", na końcu listy: numer jest w zapisie gry).
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

import designs
import kit
import polish

sys.path.insert(0, str(kit.ROOT / "tools/textures"))
import lekki_png  # noqa: E402

OUT = kit.ROOT / "assets/textures/liveries"
CHROME = os.environ.get("CHROMIUM") or ("/opt/pw-browsers/chromium" if Path("/opt/pw-browsers/chromium").exists() else "chromium")
BOX = {"L": (0, 0, kit.W, kit.H), "R": (0, 1208, kit.W, kit.H), "T": (0, 2416, kit.W, kit.TOP), "F": (0, 3652, kit.END, kit.H), "B": (1300, 3652, kit.END, kit.H)}


def extra(name):
    """Ozdoba z polish.py (nie to, co moduł zaimportował z designs)."""
    f = getattr(polish, name, None)
    return f if f and f.__module__ == "polish" else None


def sheet(name):
    parts = {}
    fn = getattr(designs, name)
    for key, flip in (("L", False), ("R", True)):
        s = kit.Side(flip); s.deco = extra(name); fn(s); parts[key] = s.out
    for key in "TFB":
        part = getattr(designs, f"{name}_{key}", None)
        kit.LIMIT[0] = {"T": 0, "F": 1010, "B": 710}[key]
        parts[key] = part() if part else ""
        more = extra(f"{name}_{key}")
        parts[key] = more(parts[key]) if more else parts[key]
    kit.LIMIT[0] = 0
    fonts = "".join(f'@font-face{{font-family:"{k}";src:url("file://{kit.font_file(k)}")}}' for k in kit.FONT)
    body = "".join(f'<svg x="{x}" y="{y}" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{parts[k]}</svg>' for k, (x, y, w, h) in BOX.items())
    return (f'<!doctype html><meta charset="utf-8"><style>{fonts}html,body{{margin:0;background:transparent}}svg{{display:block}}</style>'
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{kit.SHEET[0]}" height="{kit.SHEET[1]}"><defs>{kit.take_defs()}</defs>{body}</svg>')


def build(name):
    html = sheet(name)
    with tempfile.TemporaryDirectory() as tmp:
        page = Path(tmp) / "p.html"; shot = Path(tmp) / "okleina.png"; page.write_text(html, encoding="utf-8")
        out = OUT / f"livery_{name}.png"
        for tries in range(4):     # Chromium potrafi się zawiesić przy starcie
            try:
                subprocess.run([CHROME, "--headless", "--no-sandbox", "--disable-gpu", "--disable-background-networking", "--disable-component-update", "--hide-scrollbars", "--allow-file-access-from-files", "--force-device-scale-factor=1",
                                f"--window-size={kit.SHEET[0]},{kit.SHEET[1]}", "--default-background-color=00000000", "--virtual-time-budget=4000",
                                f"--user-data-dir={tmp}/u", f"--screenshot={shot}", f"file://{page}"], check=True, capture_output=True, timeout=25)
                break
            except subprocess.TimeoutExpired:
                if tries == 3:
                    raise
        with Image.open(shot) as im:
            assert im.size == kit.SHEET, im.size
            lekki_png.save(im, out)
    print(name, out.stat().st_size // 1024, "KB")


def main():
    for name in sys.argv[1:] or designs.ALL:
        build(name)


if __name__ == "__main__":
    main()
