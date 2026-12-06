"""Okleiny paki z grafik z Gemini: przycięcie do samej ilustracji, zamalowanie dorysowanego
nadkola (prawdziwe nadkole i tak wycina kształt paki) i skalowanie do proporcji boku paki.

Użycie:
    python tools/prepare_liveries.py [nazwa ...]      - bez nazw: wszystkie z CONFIG

Wejście: assets/ui/workshop/src/livery_<nazwa>_raw.jpg
Wyjście: assets/textures/liveries/livery_<nazwa>.png (1640x1000 = bok paki 3,40 x 2,08 m)

CONFIG: nazwa -> (przycięcie [x0, y0, x1, y1] w pikselach oryginału,
                  punkty wewnątrz dorysowanego nadkola do zamalowania (lista (x, y)) albo []).
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

SRC = "assets/ui/workshop/src/livery_%s_raw.jpg"
OUT_DIR = "assets/textures/liveries"
SIZE = (1640, 1000)

CONFIG = {
    "mom": ((35, 20, 1278, 725), [(820, 680)]),
    "drawers": ((48, 60, 1280, 757), [(930, 700)]),
    "insured": ((22, 22, 1290, 760), [(980, 720)]),
    "divorced": ((35, 30, 1278, 790), [(930, 700)]),
    "no_questions": ((24, 14, 1290, 800), [(650, 740)]),
}


def fill_region(rgb: np.ndarray, seeds: list, tol: float = 38.0) -> np.ndarray:
    """Maska plamy jednolitego koloru wokół punktów (np. białe półkole) + jej obrys."""
    mask = np.zeros(rgb.shape[:2], bool)
    for x, y in seeds:
        ref = rgb[y, x].astype(np.float32)
        close = np.linalg.norm(rgb.astype(np.float32) - ref, axis=2) < tol
        lab, _ = ndi.label(close)
        mask |= lab == lab[y, x]
    return ndi.binary_dilation(mask, iterations=6)  # razem z czarnym obrysem półkola


def inpaint(rgb: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Zamalowanie: najbliższy piksel spoza maski, potem rozmycie tylko w masce."""
    if not mask.any():
        return rgb
    _, (iy, ix) = ndi.distance_transform_edt(mask, return_indices=True)
    filled = rgb[iy, ix].astype(np.float32)
    blurred = np.stack([ndi.gaussian_filter(filled[..., c], 9) for c in range(3)], axis=2)
    soft = ndi.gaussian_filter(mask.astype(np.float32), 3)[..., None]
    out = rgb.astype(np.float32) * (1 - soft) + blurred * soft
    return np.clip(out, 0, 255).astype(np.uint8)


def prepare(name: str) -> None:
    crop, seeds = CONFIG[name]
    rgb = np.asarray(Image.open(SRC % name).convert("RGB"))
    if seeds:
        rgb = inpaint(rgb, fill_region(rgb, seeds))
    x0, y0, x1, y1 = crop
    img = Image.fromarray(rgb[y0:y1, x0:x1]).resize(SIZE, Image.LANCZOS)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = "%s/livery_%s.png" % (OUT_DIR, name)
    img.save(path)
    print(path, img.size)


if __name__ == "__main__":
    for n in sys.argv[1:] or list(CONFIG):
        prepare(n)
