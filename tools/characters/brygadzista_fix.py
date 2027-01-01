"""Poprawki modelu brygadzisty (gruby szef drogowców) po Meshy - siatka, szkielet i animacje bez zmian.

    python tools/characters/brygadzista_fix.py <oryginał z Meshy.glb> assets/characters/brygadzista/brygadzista.glb

Mapę wypukłości Meshy wypalił do gęstszej siatki, więc na tej (5 tys. trójkątów) robiła trójkątne cienie na kasku, pod oczami i na
dłoniach. Zostają w niej same drobne szczegóły (włosy wąsa, guziki, przetłoczenia kasku), a duże plamy znikają. Połysk lżejszy
jak u młodego (robotnik_fix.py). Brzegi żółtych pól kamizelki są w oryginale wyblakłe (pół żółci, pół szarości) i po przefarbowaniu
świeciły na różowo - dostają czysty kolor kamizelki albo czystą szarość paska.
"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import bake  # noqa: E402

VEST = (176, 187, 74)   # żółć kamizelki
FINE = 9.0      # [px] większe plamy niż tyle to już nie szczegół, tylko błąd wypalania


def details(normal, used):
    """Mapa bez dużych plam: od odchylenia odejmujemy jego średnią z okolicy (liczoną tylko po siatce)."""
    n = normal[..., :2] / 127.5 - 1.0
    w = np.maximum(gaussian_filter(used.astype(np.float32), FINE), 1e-4)
    for k in range(2):
        n[..., k] -= gaussian_filter(np.where(used, n[..., k], 0.0).astype(np.float32), FINE) / w
    n = np.where(used[..., None], np.clip(n, -.7, .7), 0.0)
    out = np.dstack([n, np.sqrt(np.clip(1.0 - (n ** 2).sum(-1), 0.05, 1.0))])
    return (out + 1.0) * 127.5


def vest_edges(tex):
    """Blada żółć na brzegach pól: bliżej żółci - pełna barwa kamizelki, bliżej szarości - sama szarość."""
    r, g, b = tex[..., 0], tex[..., 1], tex[..., 2]
    top, hue = tex.max(-1), np.array(VEST, np.float32) / max(VEST)
    k = (top - b) / np.maximum(top, 1) / (1 - hue[2])               # 0 = szary, 1 = kolor kamizelki
    edge = np.clip((g - r + 14) / 8, 0, 1) * np.clip((top - 105) / 25, 0, 1) * (k > .1)
    t = np.clip((k - .34) / .22, 0, 1)[..., None]
    clean = top[..., None] * (hue * t * .97 + .96 * (1 - t))
    edge = (edge * np.clip((1.0 - k) / .15, 0, 1))[..., None]
    tex[:] = tex * (1 - edge) + clean * edge


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    vest_edges(m.tex["color"])
    face = bake(m.uv, m.tri, m.pos, SIZE)[1]
    fine = np.clip(details(m.tex["normal"], face >= 0) + .5, 0, 255).astype(np.uint8)
    save(m, face, dst, np.asarray(Image.fromarray(fine).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))


if __name__ == "__main__":
    main()
