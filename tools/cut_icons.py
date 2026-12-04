"""Wycina ikony z planszy na jednolitym tle magenta (#FF00FF) do osobnych PNG z alfą.

Użycie:
    python tools/cut_icons.py PLANSZA.jpg KATALOG_WYJSCIA kolumny wiersze nazwa1,nazwa2,... [rozmiar]

Alfa liczona z "magentowości" piksela (min(R, B) - G), kolor na krawędziach odmieszany od tła
(bez różowej obwódki), drobne śmieci poza ikonami usuwane. Zapisuje icon_<nazwa>.png.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi


def cut(src, out_dir, cols, rows, names, size=128):
    im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    h, w, _ = im.shape
    border = np.concatenate([im[:8].reshape(-1, 3), im[-8:].reshape(-1, 3),
                             im[:, :8].reshape(-1, 3), im[:, -8:].reshape(-1, 3)])
    bg = np.median(border, axis=0)
    m = np.minimum(im[..., 0], im[..., 2]) - im[..., 1]
    m_bg = float(np.minimum(bg[0], bg[2]) - bg[1])
    lo, hi = 0.12 * m_bg, 0.88 * m_bg
    alpha = 1.0 - np.clip((m - lo) / (hi - lo), 0.0, 1.0)
    # Odmieszanie koloru: obs = a*fg + (1-a)*bg  ->  fg = (obs - (1-a)*bg) / a
    a3 = np.maximum(alpha, 1e-3)[..., None]
    fg = np.clip((im - (1.0 - alpha[..., None]) * bg) / a3, 0, 255)
    fg = np.where(alpha[..., None] > 0.98, im, fg)
    # Śmieci: zostają tylko duże plamy (ikony); wszystko inne przezroczyste.
    solid = alpha > 0.5
    lab, n = ndi.label(solid)
    sizes = ndi.sum(solid, lab, range(1, n + 1))
    keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 2000])
    keep = ndi.binary_fill_holes(keep) & (alpha > 0.02) | keep
    region = ndi.binary_dilation(keep, iterations=2)
    alpha = np.where(region, alpha, 0.0)
    rgba = np.dstack([fg, alpha * 255]).astype(np.uint8)
    lab, n = ndi.label(keep)
    groups = {}
    for i, sl in enumerate(ndi.find_objects(lab)):
        cy = (sl[0].start + sl[0].stop) / 2
        cx = (sl[1].start + sl[1].stop) / 2
        name = names[int(cy // (h / rows)) * cols + int(cx // (w / cols))]
        groups.setdefault(name, []).append(sl)
    for name, sls in groups.items():
        y0 = max(0, min(s[0].start for s in sls) - 3)
        y1 = min(h, max(s[0].stop for s in sls) + 3)
        x0 = max(0, min(s[1].start for s in sls) - 3)
        x1 = min(w, max(s[1].stop for s in sls) + 3)
        img = Image.fromarray(rgba[y0:y1, x0:x1], "RGBA")
        k = size / max(img.size)
        img = img.resize((round(img.size[0] * k), round(img.size[1] * k)), Image.LANCZOS)
        img.save("%s/icon_%s.png" % (out_dir, name))
        print("icon_%s.png %s" % (name, img.size))


if __name__ == "__main__":
    if len(sys.argv) < 6:
        sys.exit(__doc__)
    cut(sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5].split(","),
        int(sys.argv[6]) if len(sys.argv) > 6 else 128)
