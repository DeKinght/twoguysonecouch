"""Obraz wgrany ręcznie (nowe_assety/gemini/<nazwa>.png) zamiast rysowanego kodem. Lista i prompty: tekstury/."""
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path(__file__).resolve().parents[2] / "nowe_assety" / "gemini"


def own(name, size):
    """Obraz w podanym rozmiarze albo None; magentowe tło (#FF00FF) staje się przezroczyste."""
    p = SRC / f"{name}.png"
    if not p.exists():
        return None
    a = np.asarray(Image.open(p).convert("RGB").resize(size, Image.LANCZOS)).astype(int); key = (a[..., 0] > 200) & (a[..., 1] < 90) & (a[..., 2] > 200)
    return Image.fromarray(np.dstack([a, np.where(key, 0, 255)]).astype("u1")) if key.any() else Image.fromarray(a.astype("u1"))
