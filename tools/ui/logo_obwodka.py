"""Gładka biała obwódka logo gry (assets/ui/logo.png): stała odległość od ciemnego konturu liter zamiast poszarpanego papieru, cień pod spodem.
Napis, kanapa i taśma zostają bez zmian. Potem ekran_startowy.py.
python tools/ui/logo_obwodka.py [plik wejściowy]
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.join(os.path.dirname(__file__), "../..")
OUT = os.path.join(ROOT, "assets/ui/logo.png")
K = 4                   # nadpróbkowanie
WIDTH = 15.0            # szerokość obwódki [px]
ROUND = 14.0            # zaokrąglenie wcięć między literami [px]
CREAM = np.array([253, 245, 230], float)

src = Image.open(sys.argv[1] if len(sys.argv) > 1 else OUT).convert("RGBA")
px = np.asarray(src).astype(float)
h, w = px.shape[:2]
# Rysunek = to, czego nie sięga z zewnątrz papier ani cień. Brzeg konturu: jasność między papierem a tuszem.
lum = px[..., :3].mean(-1)
paper = (px[..., 3] < 250) | (lum > 200) & (px[..., :3].max(-1) - px[..., :3].min(-1) < 60)
lab, n = nd.label(paper)
outer = lab == lab[0, 0]
shape = nd.binary_opening(~outer, iterations=3)
lab, n = nd.label(shape)
sizes = nd.sum(shape, lab, range(1, n + 1))
shape = np.isin(lab, 1 + np.flatnonzero(sizes > 2000))

big = np.asarray(Image.fromarray((nd.gaussian_filter(shape.astype(float), 1.0) * 255).astype("uint8")).resize((w * K, h * K), Image.BICUBIC)) > 127
far = nd.distance_transform_edt(~big) <= (WIDTH + ROUND) * K
edge = nd.distance_transform_edt(far) - ROUND * K                 # > 0 w środku obwódki
edge = nd.gaussian_filter(edge, 2.0 * K)
rim = np.clip(edge + 0.5, 0, 1).reshape(h, K, w, K).mean((1, 3))
rim = np.where(nd.binary_fill_holes(rim > 0.5), np.maximum(rim, nd.binary_erosion(nd.binary_fill_holes(rim > 0.5), iterations=2)), rim)

# Wewnątrz zostaje stary obraz, a pas przy dawnej krawędzi papieru (i wszystko poza nim) dostaje czysty krem.
keep = np.clip(1.0 - (nd.distance_transform_edt(~shape) - 2.0) / 2.0, 0, 1)
deep = np.clip((nd.distance_transform_edt(px[..., 3] > 250) - 5.0) / 3.0, 0, 1)
keep = np.maximum(keep, deep)[..., None]
rgb = px[..., :3] * keep + CREAM * (1 - keep)
shadow = nd.shift(nd.gaussian_filter(rim, 9.0), (7, 0), order=1) * 0.5
a = rim + shadow * (1 - rim)
rgb = (rgb * rim[..., None] + np.array([12, 8, 10]) * (shadow * (1 - rim))[..., None]) / np.maximum(a, 1e-4)[..., None]
Image.fromarray(np.dstack([rgb, a * 255]).round().clip(0, 255).astype("uint8")).save(OUT, optimize=True)
print("brzeg płótna, największe krycie:", max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max()).round(3))
