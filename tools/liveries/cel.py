"""Zdjęcia modeli -> rysunek jak z okładki gry gangsterskiej: kilka stopni światła, fioletowy cień, ciepłe światło i gruby kontur.

    xvfb-run godot --path . res://tools/preview/livery_art.tscn -- /tmp/art
    python tools/liveries/cel.py /tmp/art [nazwa ...]        -> tools/liveries/art/<nazwa>.png
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).parent / "art"
INK = np.array((24, 14, 20)) / 255
SHADE = np.array((.34, .16, .46))      # kolor cienia
LIGHT = np.array((1.0, .90, .62))      # kolor światła


def blur(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).filter(ImageFilter.GaussianBlur(r)), float) / 255


def edges(rgb, lo, hi, r):
    q = blur(rgb, r)
    e = np.zeros(q.shape[:2])
    e[:, 1:-1] += np.abs(q[:, 2:] - q[:, :-2]).sum(2)
    e[1:-1] += np.abs(q[2:] - q[:-2]).sum(2)
    return np.clip((e - lo) / (hi - lo), 0, 1)


def cel(src, shape, big=1500):
    c, n = Image.open(src).convert("RGBA"), Image.open(shape).convert("RGBA")
    b = c.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    c, n = c.crop(b), n.crop(b)
    k = big / max(c.size)
    size = (round(c.width * k), round(c.height * k))
    c, n = c.resize(size, Image.LANCZOS), n.resize(size, Image.LANCZOS)
    full = np.asarray(c, float) / 255
    al = np.asarray(c.filter(ImageFilter.GaussianBlur(1.6)).getchannel("A"), float) / 255
    al = np.clip((al - .3) / .4, 0, 1)
    rgb = full[..., :3]
    # odszumienie faktury: mediana zostawia krawędzie plam
    med = Image.fromarray((rgb * 255).astype("u1")).filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.MedianFilter(7))
    rgb = np.asarray(med, float) / 255
    g = rgb.mean(2, keepdims=True)
    rgb = np.clip(g + (rgb - g) * 1.42, 0, 1)
    v = rgb.max(2)
    s = blur(np.dstack([v] * 3), 2.2)[..., 0]
    # trzy progi światła względem jasności samej plamy
    local = blur(np.dstack([v] * 3), 60)[..., 0] / np.maximum(blur(np.dstack([full[..., 3]] * 3), 60)[..., 0], .05)
    t = s / np.maximum(local, .05)
    step = lambda e, w=.035: np.clip((t - e + w) / (2 * w), 0, 1)[..., None]
    dark, mid, hot = 1 - step(.80), step(.80), step(1.20)
    flat = np.clip(rgb / np.maximum(v[..., None], .03) * (.55 * v[..., None] + .45 * np.round(s[..., None] * 5) / 5), 0, 1)
    out = flat * 1.10
    out = out * (1 - dark * .55) + (out * .62 * (.6 + SHADE)) * dark * .55 + SHADE * .06 * dark
    out = out + (LIGHT - out) * hot * .26
    r = big / 1500
    line = np.maximum(edges(np.asarray(n, float)[..., :3] / 255, .20, .40, 1.5 * r), edges(rgb, .34, .62, 2.0 * r) * .85)
    line = np.asarray(Image.fromarray((line * 255).astype("u1")).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.2)), float) / 255
    line = np.clip(line * 1.3 - .08, 0, 1)[..., None]
    out = np.clip(out, 0, 1) * (1 - line) + INK * line
    im = Image.fromarray((np.dstack([out, al]) * 255).astype("u1"), "RGBA")
    pad = 26
    base = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad), (0, 0, 0, 0))
    base.paste(im, (pad, pad))
    a = np.asarray(base.getchannel("A").filter(ImageFilter.GaussianBlur(7)), float) / 255
    rim = Image.fromarray((np.clip((a - .10) * 12, 0, 1) * 255).astype("u1")).filter(ImageFilter.GaussianBlur(1))
    done = Image.new("RGBA", base.size, tuple(int(q * 255) for q in INK) + (255,))
    done.putalpha(rim)
    done.alpha_composite(base)
    return done


if __name__ == "__main__":
    src = Path(sys.argv[1])
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[2:] or sorted(p.stem for p in src.glob("*.png") if not p.stem.endswith("_ksztalt")):
        cel(src / f"{name}.png", src / f"{name}_ksztalt.png", 2100 if name == "para" else 1500).save(OUT / f"{name}.png", optimize=True)
        print(name)
