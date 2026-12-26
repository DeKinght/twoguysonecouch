"""Obrazki minigierek w Siedzibie -> assets/textures/minigry/*.png: tarcza do rzutek, szyld i bok automatu, skala siłomierza.

    python tools/textures/minigry.py [nazwa ...]
Kroje i napisy jak na plakatach (posters.py). Promienie tarczy muszą się zgadzać z scripts/minigames/darts_game.gd (RINGS).
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

from posters import CREAM, INK, ROOT, dots, font, rays, title, word

OUT = ROOT / "assets/textures/minigry"
ORDER = (20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5)
RINGS = (.034, .086, .48, .56, .80, .88)       # środek, zielone pole, potrójne od-do, podwójne od-do (1 = brzeg tarczy)


def tarcza():
    S = 2048
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im); c = S / 2; R = S / 2 - 4
    black, cream, red, green, wire = (38, 36, 44), (240, 222, 182), (204, 56, 44), (52, 132, 84), (226, 226, 220)
    disk = lambda r, col: d.ellipse([c - r * R, c - r * R, c + r * R, c + r * R], fill=col)
    disk(1, INK); disk(.985, black)
    for a, b, dark, light in ((RINGS[5], RINGS[4], red, green), (RINGS[4], RINGS[3], black, cream), (RINGS[3], RINGS[2], red, green), (RINGS[2], RINGS[1], black, cream)):
        for i in range(20):
            q = 360 * (i - .5) / 20 - 90
            d.pieslice([c - a * R, c - a * R, c + a * R, c + a * R], q, q + 18, fill=dark if i % 2 == 0 else light)
    disk(RINGS[1], green); disk(RINGS[0], red)
    n = np.random.default_rng(4).normal(0, 1, (S // 3, S // 3)); n = np.asarray(Image.fromarray(np.clip(128 + 26 * n, 0, 255).astype("u1")).resize((S, S), Image.BICUBIC), float) / 128 - 1
    a = np.asarray(im, float).copy(); a[..., :3] = np.clip(a[..., :3] * (1 + .10 * n[..., None]), 0, 255); im = Image.fromarray(a.astype("u1")); d = ImageDraw.Draw(im)      # sizalowe włókno
    r = np.random.default_rng(9)
    for _ in range(420):                              # stare dziurki, najwięcej tam, gdzie nikt nie celował
        q, k = r.uniform(0, math.tau), r.beta(2.6, 1.5) * .9
        x, y = c + math.cos(q) * k * R, c + math.sin(q) * k * R; d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(24, 22, 28))
    for k in RINGS:
        d.ellipse([c - k * R, c - k * R, c + k * R, c + k * R], outline=wire, width=8)
    for i in range(20):
        q = math.radians(360 * (i - .5) / 20 - 90)
        d.line([(c + math.cos(q) * RINGS[1] * R, c + math.sin(q) * RINGS[1] * R), (c + math.cos(q) * RINGS[5] * R, c + math.sin(q) * RINGS[5] * R)], fill=wire, width=7)
        q = math.radians(18 * i - 90); f = font("gruby", 100)
        g = Image.new("RGBA", (260, 260), (0, 0, 0, 0)); ImageDraw.Draw(g).text((130, 130), str(ORDER[i]), font=f, fill=(248, 240, 222), anchor="mm")
        turn = -18 * i if not 5 < i < 15 else 180 - 18 * i
        g = g.rotate(turn, Image.BICUBIC); im.alpha_composite(g, (int(c + math.cos(q) * .942 * R - 130), int(c + math.sin(q) * .942 * R - 130)))
    return im.resize((1024, 1024), Image.LANCZOS)


def sofa(d, x, y, w, col, line=7):
    """Kanapa z boku automatu i na szyldzie: środek podstawy w (x, y), szerokość w."""
    h = w * .46; dk = tuple(int(v * .72) for v in col); lt = tuple(min(255, int(v * 1.16 + 14)) for v in col)
    box = lambda a, b, e, f, c, r: d.rounded_rectangle([x + a * w, y - f * h, x + b * w, y - e * h], r * h, fill=c, outline=INK, width=line)
    for s in (-.36, .30):
        box(s, s + .06, -.06, .12, (92, 58, 40), .02)
    box(-.42, .42, .30, 1.0, dk, .22)
    box(-.38, 0, .34, .92, col, .14); box(0, .38, .34, .92, col, .14)
    box(-.44, .44, .06, .34, dk, .10)
    box(-.37, 0, .28, .52, lt, .12); box(0, .37, .28, .52, lt, .12)
    box(-.50, -.34, .04, .70, col, .18); box(.34, .50, .04, .70, col, .18)


COL = ((214, 74, 58), (62, 142, 138), (240, 180, 60), (104, 98, 170), (232, 118, 60), (92, 150, 84), (222, 112, 150))


def automat_szyld():
    W, H = 1280, 400
    im = Image.new("RGB", (W, H), (58, 40, 110)); rays(im, W / 2, H * 1.1, 26, (86, 58, 152)); dots(im, (0, 0, W, H), (240, 104, 140), 26, "down", .5)
    d = ImageDraw.Draw(im); sofa(d, 150, 330, 220, COL[0]); sofa(d, W - 150, 330, 220, COL[1])
    title(im, (W / 2, H * .50), "COUCH TOWER", "gruby", 210, (255, 236, 120), (246, 136, 48), 780, 16, (150, 44, 60), rot=2)
    ImageDraw.Draw(im).rectangle([0, 0, W - 1, H - 1], outline=INK, width=14)
    return im


def automat_bok():
    W, H = 640, 1536
    t = np.linspace(0, 1, H)[:, None, None]; im = Image.fromarray((np.array((50, 36, 104)) * (1 - t) + np.array((236, 104, 104)) * t).repeat(W, 1).astype("u1"))
    rays(im, W / 2, H * .92, 24, (255, 170, 96), 1700, .06, None, 70); d = ImageDraw.Draw(im); r = np.random.default_rng(5)
    for _ in range(60):
        x, y, k = r.uniform(0, W), r.uniform(0, H * .5), r.uniform(2, 6); d.ellipse([x - k, y - k, x + k, y + k], fill=(255, 240, 200))
    for x, y, k in ((110, 420, 90), (520, 250, 74), (560, 720, 84), (70, 860, 70)):
        for a, b, q in ((-.8, .1, .6), (0, -.2, .9), (.8, .1, .6)):
            d.ellipse([x + (a - q) * k, y + (b - q * .7) * k, x + (a + q) * k, y + (b + q * .7) * k], fill=(250, 214, 200))
    for i in range(9):                                # wieża coraz bardziej pijana
        sofa(d, W * .5 + 46 * math.sin(i * 1.15) * (i / 8), H - 30 - i * 134, 360 - i * 6, COL[i % 7], 8)
    d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=12)
    return im


LEVELS = (("NOODLE", (92, 170, 110)), ("INTERN", (132, 184, 84)), ("CUSHION", (190, 196, 70)), ("ARMCHAIR", (240, 196, 62)), ("WARDROBE", (244, 160, 52)), ("FRIDGE", (238, 118, 46)), ("PIANO", (222, 78, 46)), ("BOSS", (188, 44, 54)))


def silomierz():
    W, H = 320, 2240
    im = Image.new("RGB", (W, H), INK); d = ImageDraw.Draw(im); h = H / len(LEVELS)
    for i, (name, col) in enumerate(LEVELS):
        y0, y1 = H - (i + 1) * h, H - i * h
        d.rectangle([0, y0, W, y1], fill=col); rays(im, W / 2, (y0 + y1) / 2, 14, tuple(min(255, int(v * 1.12 + 8)) for v in col), 400, .1 * i, (0, int(y0), W, int(y1)))
        d.rectangle([0, y0, W, y0 + 9], fill=INK)
        for k in range(1, 5):
            y = y1 - k * h / 5; d.rectangle([0, y - 3, 34, y + 3], fill=INK); d.rectangle([W - 34, y - 3, W, y + 3], fill=INK)
        word(im, (W / 2, (y0 + y1) / 2), name, "gruby", 74, CREAM, 236, stroke=7, shadow=INK, off=(3, 6))
    d.rectangle([W / 2 - 7, 0, W / 2 + 7, H], fill=(30, 28, 38)); d.rectangle([0, 0, W - 1, H - 1], outline=INK, width=10)
    for i, (name, col) in enumerate(LEVELS):          # napisy na wierzch prowadnicy
        word(im, (W / 2, H - (i + .5) * h), name, "gruby", 74, CREAM, 236, stroke=7, shadow=INK, off=(3, 6))
    return im


ALL = {f.__name__: f for f in (tarcza, automat_szyld, automat_bok, silomierz)}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        im = ALL[n](); im = im.quantize(200, Image.FASTOCTREE) if im.mode == "RGBA" else im; im.save(OUT / f"{n}.png", optimize=True); print(n, im.size)
