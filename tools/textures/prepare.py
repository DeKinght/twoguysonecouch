"""Tekstury z Gemini (nowe_assety/gemini) -> assets/models/buildings/surfaces.png dla shaders/building.gdshader.

    python tools/textures/prepare.py      potem import w Godocie

Każdy obraz: przycięcie do okresu wzoru i zmiękczenie szwu, wyrównanie jasności, przeliczenie na
R = odcień (0,5 = średnia, mnoży kolor budynku), G/B = nachylenie powierzchni. Siatka 4 x 3 = warstwy
Texture2DArray w kolejności LAYERS (te same numery w shaderze).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "nowe_assety" / "gemini"
HQ = ROOT / "assets" / "textures" / "hq_ext"
OUT = ROOT / "assets" / "models" / "buildings" / "surfaces.png"
N = 1024
# nazwa: (kontrast odcienia, siła wypukłości)
LAYERS = {
    "sciana_tynk": (1.0, 1.0), "sciana_cegla": (1.0, 1.0), "sciana_deski": (1.0, 0.9),
    "sciana_kamien": (1.0, 1.0), "sciana_beton": (1.0, 0.8), "sciana_blacha": (0.8, 1.6),
    "dach_dachowka": (1.0, 1.3), "dach_gont": (1.0, 1.0), "dach_papa": (0.35, 0.4),
    # blachy z siedziby (assets/textures/hq_ext): lakierowana, ocynk, pordzewiała
    "metal_light": (1.3, 0.8), "metal_zinc": (1.6, 0.5), "steel_rust": (1.0, 1.0),
}


def smooth(a, r):
    """Rozmycie na zawiniętym obrazie (gauss w dziedzinie częstotliwości)."""
    h, w = a.shape
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy)), s=a.shape)


def wrap(a, k=40):
    """Przycina wzdłuż osi 0 tam, gdzie koniec najlepiej pasuje do początku, i przenika oba brzegi."""
    n = a.shape[0]
    step = np.sqrt(np.mean(np.diff(a, axis=0) ** 2, axis=1))
    jump = float(np.sqrt(np.mean((a[0] - a[-1]) ** 2)))
    if jump < 1.6 * np.percentile(step, 95):   # obraz już się łączy - zostaje cały
        return a, n, jump
    err = {}
    for p in range(int(n * .72), n - k + 1):
        for o in (0, (n - k - p) // 2, n - k - p):
            err[p, o] = float(np.mean((a[o:o + k] - a[o + p:o + p + k]) ** 2)) * (1 + .5 * (1 - p / n))
    (p, o), e = min(err.items(), key=lambda q: q[1])
    out = a[o:o + p].copy()
    t = np.linspace(0, 1, k)[:, None]
    t = t * t * (3 - 2 * t)
    out[:k] = a[o + p:o + p + k] * (1 - t) + a[o:o + k] * t
    return out, p, e ** .5


def source(name):
    p = SRC / (name + ".png")
    return p if p.exists() else HQ / (name + ".jpg")


def layer(name, contrast, relief):
    im = np.asarray(Image.open(source(name)).convert("RGB"), float) / 255
    a = np.where(im <= .04045, im / 12.92, ((im + .055) / 1.055) ** 2.4) @ [.2126, .7152, .0722]
    a /= a.mean()
    a, ph, eh = wrap(a)
    b, pw, ew = wrap(a.T)
    a = np.asarray(Image.fromarray(b.T.astype("f4")).resize((N, N), Image.LANCZOS), float)
    a /= smooth(a, 170)                       # bez plam, które powtarzałyby się na ścianie
    tone = np.clip(1 + (a / a.mean() - 1) * contrast, 0, 2)
    tone /= tone.mean()
    h = smooth(np.clip(a, .3, 1.5), 1.6)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 4 * relief
    gy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 4 * relief   # w górę obrazu
    print(f"{name:15} okres {pw}x{ph} px   szew {ew:.3f} / {eh:.3f}   odcień {np.percentile(tone, 1):.2f}-{np.percentile(tone, 99):.2f}")
    # wyższe miejsce = powierzchnia pochyla się od niego
    ch = [tone * .5, .5 - np.clip(gx, -1, 1) * .5, .5 - np.clip(gy, -1, 1) * .5]
    return np.clip(np.stack(ch, -1) * 255 + .5, 0, 255).astype("u1")


def main():
    missing = [n for n in LAYERS if not source(n).exists()]
    if missing:
        sys.exit("Brakuje: " + ", ".join(missing))
    out = np.zeros((3 * N, 4 * N, 3), "u1")
    for i, (name, par) in enumerate(LAYERS.items()):
        y, x = i // 4 * N, i % 4 * N
        out[y:y + N, x:x + N] = layer(name, *par)
    Image.fromarray(out).save(OUT, optimize=True)


if __name__ == "__main__":
    main()
