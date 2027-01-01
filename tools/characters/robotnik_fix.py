"""Poprawki modelu młodego robotnika po Meshy (siatka, szkielet i animacje bez zmian).

    python tools/characters/robotnik_fix.py <oryginał z Meshy.glb> assets/characters/robotnik/robotnik.glb

1. Mapa wypukłości: Meshy wypalił ją do gęstszej siatki, więc na tej (5 tys. trójkątów) robiła trójkątne cienie na twarzy,
   dłoniach i nogawkach. Szwy, sznurówki i fałdy są namalowane w kolorze, więc mapa jest teraz płaska (i mała).
2. Ramiona pod rękawami: ciemne okruchy farby z koszulki biorą kolor skóry obok.
3. Połysk 2048 -> 1024 (same gładkie plamy, różnicy nie widać), żeby plik był lżejszy.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model  # noqa: E402
from mafiozo_fix import pad  # noqa: E402
from worker_parts import bake  # noqa: E402
from zul_fix import fill  # noqa: E402


def sleeves(m, pos, face):
    """Trójkąt ramienia, który jest w większości skórą, a ma na sobie farbę koszulki - farba znika."""
    c = m.tex["color"]
    used = face >= 0
    arm = used & (np.abs(pos[..., 0]) > .24) & (pos[..., 1] > .76) & (pos[..., 1] < 1.0)
    skin = arm & (c[..., 0] > 165) & (c[..., 0] - c[..., 2] > 40)
    n = len(m.tri)
    share = np.bincount(face[skin], minlength=n) / np.maximum(np.bincount(face[arm], minlength=n), 1)
    bad = arm & ~skin & (share[np.maximum(face, 0)] > .55)
    bad = binary_dilation(bad, iterations=3) & arm & (share[np.maximum(face, 0)] > .55)
    print("okruchy pod rękawami: %d px" % fill(m, pos, bad, skin & ~binary_dilation(bad, iterations=2), 25))


def save(m, face, dst, normal=None):
    """Zapis z podaną mapą wypukłości (bez niej - płaską) i połyskiem o połowę mniejszym."""
    m.tex["normal"][:] = (128, 128, 255)
    pad(m, face)
    m.tex["normal"] = m.tex["normal"][:32, :32] if normal is None else normal
    m.tex["surface"] = np.asarray(Image.fromarray(np.clip(m.tex["surface"] + .5, 0, 255).astype(np.uint8)).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32)
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    m.save(dst)
    print("trójkąty %d, wierzchołki %d -> %s" % (len(m.tri), len(m.pos), dst))


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    pos, face = bake(m.uv, m.tri, m.pos, SIZE)
    sleeves(m, pos, face)
    save(m, face, dst)


if __name__ == "__main__":
    main()
