"""Poprawki modelu żula po Meshy (siatka, szkielet i animacje bez zmian).

    python tools/characters/zul_fix.py <oryginał z Meshy.glb> assets/characters/zul/zul.glb

1. Tekstury 4096 -> 2048, jak u reszty przechodniów.
2. Czoło: niebieska plama nad prawą brwią to pomyłka Meshy - bierze kolor skóry obok.
3. Buty są nie do pary (czarny i brązowy dziurawy), ale pięta brązowego była czarna, a bok czarnego brązowy. Każdy ma już jeden kolor.
4. Sznurek w pasie, rękawiczki z dziurami i broda: czarne i jasne okruchy farby na granicach. Granice są teraz gładkie i czyste.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, median_filter
from scipy.spatial import cKDTree

sys.dont_write_bytecode = True
from diler_fix import edges, overlaps, step  # noqa: E402
from janusz_fix import SIZE, Model  # noqa: E402
from mafiozo_fix import pad  # noqa: E402
from worker_parts import bake  # noqa: E402


def fill(m, pos, bad, good, near=9):
    """Złe piksele biorą kolor i połysk najbliższych dobrych, a wypukłości się wygładzają."""
    y, x = np.nonzero(good)
    by, bx = np.nonzero(bad)
    if len(by) == 0:
        return 0
    pick = np.random.default_rng(3).permutation(len(y))[:80000]
    i = cKDTree(pos[y[pick], x[pick], :3]).query(pos[by, bx, :3], near)[1]
    for k in ("color", "surface"):
        m.tex[k][by, bx] = np.median(m.tex[k][y[pick], x[pick]][i], 1)
    m.tex["normal"][by, bx] = (128, 128, 255)
    return len(by)


def forehead(m, pos, used):
    c = m.tex["color"]
    head = used & (pos[..., 1] > 1.2)
    blue = head & (c[..., 2] - c[..., 0] > 6)
    skin = head & (c[..., 0] - c[..., 2] > 45) & (c[..., 0] > 200)
    spot = np.median(pos[blue][:, :3], 0)
    near = head & (np.linalg.norm(pos[..., :3] - spot, axis=-1) < .06)
    # Postrzępiona, biała obwódka plamy zostawiłaby cień - czyścimy z zapasem, ale brew zostaje.
    brow = near & (c.max(-1) < 135) & (np.ptp(c, axis=-1) < 30)
    white = near & (c.min(-1) > 190) & (c[..., 0] - c[..., 2] < 38)
    bad = binary_dilation(blue | white, iterations=7) & near & ~brow
    print("plama nad brwią: %d px przy %s" % (fill(m, pos, bad, skin & near & ~binary_dilation(bad, iterations=3), 25), spot.round(3)))


def shoes(m, pos, used):
    c = m.tex["color"]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    low = used & (y < .128)
    lum = c @ np.array([.3, .59, .11], np.float32)
    warm = c[..., 0] - c[..., 2]
    skin = c[..., 0] > 150
    upper = low & ~skin & (y > .029)
    brown = upper & (x > 0) & (warm > 38)
    base, level = np.median(c[brown], 0), np.median(lum[brown])
    cold = np.median(lum[upper & (x > 0) & (warm < 6)])
    k = step(36, 8, warm) * (upper & (x > 0))
    # Czarna skóra jest ciemniejsza od brązowej: szew i zagięcia zostają, podniesiona jest tylko jasność.
    shade = np.clip(lum / cold, .7, 1.35)[..., None]
    c += (base * (.55 + .45 * shade) * .94 - c) * k[..., None]
    sole = low & (x > 0) & (y <= .029) & ~skin
    k2 = step(16, 4, warm) * sole
    c += (lum[..., None] * np.array([1.22, 1.0, .84]) - c) * k2[..., None]
    side = upper & (x < 0) & (z < .03)
    k3 = step(4, 14, warm) * side
    c += (np.clip(lum, 0, 40)[..., None] * np.array([.93, 1.02, 1.05]) - c) * k3[..., None]
    print("buty: brązowy %d px, podeszwa %d px, czarny %d px (kolor %s, jasność %.0f/%.0f)" % ((k > .5).sum(), (k2 > .5).sum(), (k3 > .5).sum(), base, cold, level))


def border(m, pos, used, zone, inside, what, r=.005, turn=1.5):
    """Granica dwóch farb od nowa: o stronie piksela decyduje większość w promieniu kilku milimetrów (w przestrzeni, więc szwy tekstury
    nie przeszkadzają), a pas przy granicy bierze czysty kolor swojej strony. Okruchy i strzępy znikają, zostaje gładka linia."""
    area = used & zone
    y, x = np.nonzero(area)
    at = np.column_stack([pos[y, x, :3], m.nrm[m.tri[m.face[y, x]]].mean(1) * .001 * turn])
    mine = inside[y, x]
    tree = cKDTree(at)
    far = cKDTree(at[mine]).query(at, distance_upper_bound=.02)[0], cKDTree(at[~mine]).query(at, distance_upper_bound=.02)[0]
    band = np.flatnonzero((far[0] < .012) & (far[1] < .012))
    d, i = tree.query(at[band], 90, distance_upper_bound=r * 2)
    w = np.where(np.isfinite(d), np.exp(-(d / r) ** 2 * 1.5), 0)
    share = (w * mine[np.minimum(i, len(mine) - 1)]).sum(1) / w.sum(1)
    pure = np.where(mine, 1.0, 0.0)
    pure[band] = share
    k = step(.42, .58, share)[:, None]
    col = {}
    for side, clean in ((0, (pure < .02) & ~mine), (1, (pure > .98) & mine)):
        c = np.flatnonzero(clean)
        n = c[cKDTree(at[c]).query(at[band], 25)[1]]
        col[side] = {t: np.median(m.tex[t][y[n], x[n]], 1) for t in ("color", "surface")}
    edge = (share > .03) & (share < .97) | ((share > .5) != mine[band])
    b = band[edge]
    for t in ("color", "surface"):
        m.tex[t][y[b], x[b]] = (col[0][t] * (1 - k) + col[1][t] * k)[edge]
    print("%s: %d px granicy" % (what, len(b)))


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    full = dict(m.tex)
    for k, t in m.tex.items():
        if t.shape[0] != SIZE:
            m.tex[k] = np.asarray(Image.fromarray(t.astype(np.uint8)).resize((SIZE, SIZE), Image.BOX)).astype(np.float32)
    arm = np.array(["Hand" in n for n in m.names], float)
    m.share = (arm[m.joints.astype(int)] * m.weights).sum(1) / m.weights.sum(1)
    pos, face = bake(m.uv, m.tri, np.column_stack([m.pos, m.share]), SIZE)
    edges(m, full, pos, face)
    used = face >= 0
    forehead(m, pos, used)
    shoes(m, pos, used)
    m.face = np.maximum(face, 0)
    c = median_filter(m.tex["color"], (3, 3, 1))
    y = pos[..., 1]
    cream = used & (c.min(-1) > 112) & (c[..., 0] - c[..., 2] > 20) & (c[..., 0] - c[..., 2] < 78) & (y < .72) & (y > .4) & (pos[..., 3] < .3)
    away = np.full(used.shape, 9.0)
    away[used] = cKDTree(pos[cream][::7, :3]).query(pos[used][:, :3], distance_upper_bound=.05)[0]
    near = away < .04
    # Ciemne okruchy przy sznurku nie są ani sznurkiem, ani płaszczem.
    crumb = (away < .014) & (c.max(-1) < 74) & (pos[..., 3] < .3) & (y > .43)
    fill(m, pos, binary_dilation(crumb, iterations=2) & (away < .02) & ~cream, near & ~cream & ~binary_dilation(crumb, iterations=4) & (np.ptp(c, axis=-1) < 24))
    border(m, pos, used, near & (y > .43), cream, "sznurek", .006, 4)
    pink = used & (c[..., 0] > 160) & (c[..., 0] - c[..., 2] > 36)
    glove = used & (np.abs(pos[..., 0]) > .3) & (y > .47) & (y < .6) & (pos[..., 3] > .4)
    pale = glove & ~pink & (c.max(-1) > 92)
    fill(m, pos, binary_dilation(pale, iterations=2) & glove & ~pink, glove & (c.max(-1) < 85))
    border(m, pos, used, (np.abs(pos[..., 0]) > .3) & (y < .66) & (y > .3) & (pos[..., 3] > .4), pink, "palce i dziury w rękawiczkach", .007)
    # Broda od spodu: jasne okruchy.
    c = m.tex["color"]
    beard = used & (y > 1.0) & (y < 1.35) & (np.ptp(c, axis=-1) < 32) & (c.max(-1) < 150)
    crumb = used & (y > 1.0) & (y < 1.35) & ~beard
    solid = binary_dilation(~binary_dilation(~crumb, iterations=4), iterations=5) & crumb
    specks = crumb & ~solid & (pos[..., 2] > 0)
    print("okruchy na brodzie: %d px" % fill(m, pos, specks & binary_dilation(beard, iterations=6), beard))
    overlaps(m, pos, face)
    pad(m, face)
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    m.save(dst)
    print("trójkąty %d, wierzchołki %d -> %s" % (len(m.tri), len(m.pos), dst))


if __name__ == "__main__":
    main()
