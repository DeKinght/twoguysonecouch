"""Poprawki modelu moherowej babci po Meshy (siatka, szkielet i animacje bez zmian).

    python tools/characters/moherowa_fix.py <oryginał z Meshy.glb> assets/characters/moherowa/moherowa.glb

1. Beret: Meshy pomalował go na gładko, a to ma być moher - krótkie włoski w kolorze i na mapie wypukłości.
2. Pieprzyk na brodzie, który był na rysunku, a zniknął po drodze.
3. Mapa wypukłości i połysk 2048 -> 1024 (różnicy nie widać), żeby plik był lżejszy.
"""
import sys

import cv2
import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import bake  # noqa: E402

WOOL = np.array((154, 56, 79), np.float32)     # kolor beretu po Meshy
MOLE = (0.058, 1.078, 0.0075)                  # x, y, promień [m]


def strands(mask, seed=7):
    """Wysokość włosków: dziesiątki tysięcy krótkich, lekko zgiętych kresek rzuconych na beret."""
    r = np.random.default_rng(seed)
    out = np.zeros(mask.shape, np.float32)
    ys, xs = np.nonzero(mask)
    for layer in range(3):
        h = np.zeros(mask.shape, np.uint8)
        for i in r.integers(0, len(ys), 26000):
            a, n = r.uniform(0, 2 * np.pi), r.uniform(5, 13)
            p = np.array([xs[i], ys[i]], float)
            path = [p]
            for _ in range(3):
                path.append(path[-1] + n * np.array([np.cos(a), np.sin(a)]))
                a += r.uniform(-.45, .45)
            cv2.polylines(h, [np.round(np.array(path) * 16).astype(np.int32)], False, int(r.integers(90, 256)), 1, cv2.LINE_AA, 4)
        out += h / 255.0
    out = cv2.GaussianBlur(out, (0, 0), .7)
    return (out - out[mask].mean()) / (out[mask].std() * 2.2)


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    c = m.tex["color"]
    pos, face = bake(m.uv, m.tri, m.pos, SIZE)
    used = face >= 0
    wool = used & (np.linalg.norm(c - WOOL, axis=-1) < 42) & (pos[..., 1] > 1.22)
    print("beret: %d px" % wool.sum())
    near = cv2.dilate(wool.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
    h = np.clip(strands(near), -1, 1.6) * cv2.GaussianBlur(wool.astype(np.float32), (0, 0), 1.0)
    c *= 1.0 + .17 * h[..., None]
    c += np.maximum(h, 0)[..., None] * np.array((9, 7, 8), np.float32)
    gy, gx = np.gradient(cv2.GaussianBlur(h, (0, 0), .8))
    n = m.tex["normal"].copy()
    n[..., 0] -= gx * 62
    n[..., 1] += gy * 62
    d = np.hypot(pos[..., 0] - MOLE[0], pos[..., 1] - MOLE[1])
    spot = np.clip((MOLE[2] - d) / .002, 0, 1) * (used & (pos[..., 2] > .08))
    print("pieprzyk: %d px" % (spot > .5).sum())
    c[:] = c * (1 - .86 * spot[..., None]) + np.array((66, 36, 26), np.float32) * .86 * spot[..., None]
    small = np.asarray(Image.fromarray(np.clip(n + .5, 0, 255).astype(np.uint8)).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32)
    save(m, face, dst, small)


if __name__ == "__main__":
    main()
