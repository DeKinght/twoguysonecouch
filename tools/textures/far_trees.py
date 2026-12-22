"""Atlas dalekiego lasu ze zdjęć tools/preview/tree_impostors.gd: kolor rozlany pod przezroczyste krawędzie (bez obwódek).

Użycie: python tools/textures/far_trees.py <zdjęcie.png>   ->   assets/models/decor/far_trees.png
"""
import sys

import numpy as np
from PIL import Image

a = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(float)
rgb, al = a[..., :3], a[..., 3:] / 255
col, w = rgb * (al > .5), (al > .5).astype(float)
for _ in range(24):
    s, k = col.copy(), w.copy()
    for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
        s += np.roll(col, d, ax)
        k += np.roll(w, d, ax)
    new = (w == 0) & (k > 0)
    col = np.where(new, s / np.maximum(k, 1), col)
    w = np.where(new, 1, w)
out = np.concatenate([np.where(w > 0, col, rgb[al[..., 0] > .5].mean(0)), a[..., 3:]], -1)
Image.fromarray(out.astype(np.uint8)).save("assets/models/decor/far_trees.png")
