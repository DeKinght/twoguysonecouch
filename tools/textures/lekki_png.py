"""Zapis dużych arkuszy (plakaty, dywany, obrazy, naklejki...) tak, żeby `git pull` pobierał jak najmniej.

    from lekki_png import save
    save(obraz, ROOT / "assets/textures/wnetrza/plakaty.png")

1. Plik jest o ćwierć lżejszy: kolor zmienia się najwyżej o NEAR poziomów z 255, kanał alfa zostaje co do piksela. Przy NEAR = 2 byłby
   lżejszy o 40%, ale w dużym powiększeniu widać już wtedy pionowe smużki na ciemnych, gładkich polach.
2. Obraz dzieli się na niezależnie spakowane pasy po ROWS wierszy. Niezmieniony pas daje te same bajty, więc po podmianie jednego
   plakatu git wysyła tylko pasy, w których ten plakat leży, a nie cały arkusz.
3. Jeśli obraz wygląda tak samo jak ten, który już leży na dysku, plik zostaje nietknięty.

Wynik to zwykły PNG. Nie przerabiać nim hurtem gotowych plików: każdy trzeba by wtedy pobrać od nowa.
"""
import os
import struct
import zlib
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

NEAR = 1       # największa zmiana jednego koloru (0..255)
ROWS = 64      # wysokość pasa
KIND = {1: 0, 3: 2, 4: 6}


def _array(im):
    if isinstance(im, Image.Image):
        im = np.asarray(im if im.mode in ("L", "RGB", "RGBA") else im.convert("RGBA" if "A" in im.mode or "transparency" in im.info else "RGB"))
    a = np.ascontiguousarray(im)
    return a[..., None] if a.ndim == 2 else a


def _rounding(near):
    """Tabela zaokrągleń różnicy -255..255 do wielokrotności 2 * near + 1."""
    d = np.arange(-255, 256); s = 2 * near + 1
    return (np.sign(d) * ((np.abs(d) + near) // s) * s).astype(np.int16)


def _strip(a, near):
    """Jeden pas, spakowany. Wiersz = różnica do wiersza wyżej, liczona od już zaokrąglonego, więc błąd się nie zbiera."""
    h, w, c = a.shape; src = a.reshape(h, w * c).astype(np.int16); out = np.empty((h, 1 + w * c), np.uint8); tab = _rounding(near)
    up = src[0]; out[0, 0] = 1; out[0, 1:1 + c] = up[:c]; out[0, 1 + c:] = (up[c:] - up[:-c]).astype(np.uint8)      # pierwszy wiersz: dokładny
    for y in range(1, h):
        d = src[y] - up; r = tab[d + 255]
        if c == 4:
            r[3::4] = d[3::4]
        v = up + r; bad = (v < 0) | (v > 255); r[bad] = d[bad]; up = up + r; out[y, 0] = 2; out[y, 1:] = r.astype(np.uint8)
    z = zlib.compressobj(7, zlib.DEFLATED, -15, 9); raw = out.tobytes()
    return z.compress(raw) + z.flush(zlib.Z_FULL_FLUSH), zlib.adler32(raw), len(raw)


def _adler(one, two, size):
    """Suma kontrolna dwóch sklejonych kawałków (drugi ma `size` bajtów)."""
    m = 65521; a1, b1, a2, b2 = one & 65535, one >> 16, two & 65535, two >> 16
    return ((b1 + b2 + size * (a1 - 1)) % m) << 16 | (a1 + a2 - 1) % m


def _same(a, path, near):
    if not os.path.exists(path):
        return False
    try:
        old = _array(Image.open(path))
    except Exception:
        return False
    if old.shape != a.shape:
        return False
    d = np.abs(old.astype(np.int16) - a.astype(np.int16))
    return bool(d[..., :3].max() <= near and (a.shape[2] < 4 or d[..., 3].max() == 0))


def save(im, path, near=NEAR):
    """Zapisuje obraz. Zwraca True, gdy plik się zmienił."""
    a = _array(im); assert a.dtype == np.uint8 and a.shape[2] in KIND, "lekki_png: tylko 8-bitowe L, RGB i RGBA"
    if _same(a, path, near):
        return False
    h, w, c = a.shape; chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with ThreadPoolExecutor(min(8, os.cpu_count() or 1)) as pool:
        strips = list(pool.map(lambda y: _strip(a[y:y + ROWS], near), range(0, h, ROWS)))
    total = 1
    for _, adler, size in strips:
        total = _adler(total, adler, size)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, KIND[c], 0, 0, 0)))
        for i, (data, _, _) in enumerate(strips):
            f.write(chunk(b"IDAT", (b"" if i else b"\x78\xda") + data))
        f.write(chunk(b"IDAT", b"\x03\x00" + struct.pack(">I", total)) + chunk(b"IEND", b""))
    return True
