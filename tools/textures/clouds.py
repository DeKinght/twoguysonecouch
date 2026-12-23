"""Panorama chmur na kopułę nieba (shaders/clouds.gdshader).

    python tools/textures/clouds.py   ->  assets/textures/niebo/chmury.png

Poziomo pełne 360 stopni (bez szwu), pionowo 0..70 stopni nad horyzontem (dół obrazka = horyzont).
RG: normalna powierzchni chmury (w prawo, w górę), B: grubość (0 brzeg, 1 środek), A: krycie. Kolor i światło liczy shader.
"""
import os

import numpy as np
from PIL import Image

W, H, SS = 4096, 800, 2
TOP = 70.0
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "niebo", "chmury.png")
rng = np.random.default_rng(21)


def balls(width, tall, n):
    """Kłęby jednej chmury [x, y, promień] w jednostkach szerokości chmury: płaski spód, garb pośrodku."""
    out = []
    for _ in range(n):
        x = rng.normal(0, .24)
        crown = max(0.0, 1 - (x / .55) ** 2)
        r = rng.uniform(.06, .15) * (0.55 + crown * .7)
        y = rng.uniform(0, 1) ** 1.3 * tall * crown
        out.append((x * width, y * width, r * width))
    for x in np.linspace(-.42, .42, 7):
        out.append(((x + rng.normal(0, .02)) * width, .01 * width, rng.uniform(.05, .09) * width))
    # drobne kłębki na wierzchu
    for x, y, r in list(out):
        for _ in range(4):
            a = rng.uniform(.1, np.pi - .1)
            k = rng.uniform(.28, .5)
            out.append((x + np.cos(a) * r * .85, y + np.sin(a) * r * .85, r * k))
    return out


def main():
    w, h = W * SS, H * SS
    deg = w / 360.0                      # piksele na stopień w poziomie; w pionie skala ta sama na niebie
    vert = h / TOP
    height = np.zeros((h, w), np.float32)
    base_of = np.full((h, w), 0, np.float32)
    clouds = []
    for low, high, n, size in ((3, 7, 17, (9, 17)), (10, 17, 9, (17, 30)), (23, 32, 5, (26, 40))):
        for i in range(n):
            clouds.append(((i + rng.uniform(-.35, .35)) * 360 / n, rng.uniform(low, high), rng.uniform(*size)))
    for az, el, size in sorted(clouds, key=lambda c: -c[1]):      # dalsze (niższe) na wierzchu nie zasłaniają bliższych
        stretch = 1 / np.cos(np.radians(el))
        for x, y, r in balls(size, rng.uniform(.22, .42), int(rng.integers(12, 20))):
            cx, cy = (az + x * stretch) * deg, h - (el + y * .8) * vert
            rx, ry = r * stretch * deg, r * .92 * vert
            x0, x1, y0, y1 = int(cx - rx), int(cx + rx) + 2, max(int(cy - ry), 0), min(int(cy + ry) + 2, h)
            if y1 <= y0:
                continue
            xs, ys = np.arange(x0, x1), np.arange(y0, y1)
            d = 1 - ((xs - cx) / rx) ** 2 - ((ys[:, None] - cy) / ry) ** 2
            z = np.sqrt(np.maximum(d, 0)) * r
            floor = h - (el - size * .035) * vert                # płaski spód
            z *= np.clip((floor - ys[:, None]) / (size * .10 * vert), 0, 1)
            ix = xs % w
            height[np.ix_(ys, ix)] = np.maximum(height[np.ix_(ys, ix)], z)
    # Normalne z wysokości (lekko wygładzonej, żeby kłęby się zlewały, ale zachowały kształt).
    def blur(a, k):
        f = np.fft.rfft2(np.pad(a, ((k * 3, k * 3), (0, 0))))
        fy, fx = np.fft.fftfreq(a.shape[0] + k * 6)[:, None], np.fft.rfftfreq(w)[None]
        f *= np.exp(-2 * (np.pi * k) ** 2 * (fx ** 2 + fy ** 2))
        return np.fft.irfft2(f, (a.shape[0] + k * 6, w))[k * 3:-k * 3].astype(np.float32)
    cover = blur((height > .02).astype(np.float32), 2)
    soft = blur(height, 8) * .6 + blur(height, 26) * .85
    gx = (np.roll(soft, -2, 1) - np.roll(soft, 2, 1)) / 4 * deg
    gy = np.gradient(soft, axis=0) * vert
    nx, ny, nz = -gx * .8, gy * .8, np.ones_like(soft)
    ln = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    thick = np.clip(soft / 3.2, 0, 1)
    # Wysokie pierzaste smugi: rozciągnięty szum, delikatne krycie.
    spec = np.fft.rfft2(rng.normal(size=(h, w)).astype(np.float32))
    fy, fx = np.fft.fftfreq(h)[:, None] * h, np.fft.rfftfreq(w)[None] * w
    rad = np.sqrt((fx / 24) ** 2 + (fy / 40) ** 2)
    streak = np.fft.irfft2(spec * np.exp(-rad ** 1.1) * (rad > .15), (h, w))
    streak = np.clip(streak / streak.std() * .5 - .5, 0, 1)
    el = (h - np.arange(h))[:, None] / vert
    streak *= np.clip((el - 20) / 14, 0, 1) * np.clip((TOP - 2 - el) / 14, 0, 1) * .45
    a = np.maximum(cover, streak * (1 - cover))
    wisp = (1 - cover) * (streak > 0)
    img = np.stack([(nx / ln) * (1 - wisp) * .5 + .5, (ny / ln * (1 - wisp) + wisp * .5) * .5 + .5, np.where(cover > .02, thick, .35), a], -1)
    img = img.reshape(H, SS, W, SS, 4).mean((1, 3))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(OUT)
    print(os.path.getsize(OUT) // 1024, "kB")


if __name__ == "__main__":
    main()
