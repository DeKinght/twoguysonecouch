"""Poprawki modelu profesora po Meshy (siatka, szkielet i animacje bez zmian).

    python tools/characters/profesor_fix.py <oryginał z Meshy.glb> assets/characters/profesor/profesor.glb

1. Okulary: brązowe ślady oprawek na nosie i skroniach biorą kolor skóry, a cieliste smugi na oprawkach - kolor oprawek.
2. Kołnierzyk i mankiety: ząbkowana granica swetra i koszuli wygładzona, brązowe plamki na prawym mankiecie zamalowane.
3. Zegarek: pusta tarcza dostaje obwódkę, kreski godzin i wskazówki.
4. Usta: ledwo widoczne z daleka, więc fałda ust jest trochę ciemniejsza, a wargi różowsze.
5. Mapa wypukłości i połysk 2048 -> 1024 (różnicy nie widać) i bez ścieżek ruchu, które nic nie ruszają - plik jest o połowę lżejszy.
"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter, gaussian_filter1d
from scipy.spatial import cKDTree

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import accessor, bake, read_glb  # noqa: E402
from zul_fix import fill  # noqa: E402

EYES = ((-.078, 1.392), (.078, 1.392))     # środki oczu: brązowych tęczówek nie ruszamy
NAVY, SHIRT, TIE = (23, 41, 66), (174, 192, 210), (92, 33, 45)
DIAL = np.array((.492, .645, .014))       # tarcza zegarka na lewym nadgarstku


def share(what, where, face, n):
    """Jaka część każdego trójkąta (z pikseli `where`) jest `what` - rozpisana z powrotem na piksele."""
    s = np.bincount(face[what & where], minlength=n) / np.maximum(np.bincount(face[where], minlength=n), 1)
    return s[np.maximum(face, 0)]


def vote(lab, tri, pos, rounds=8):
    """Pojedynczy trójkąt innego koloru niż dwaj sąsiedzi przyjmuje ich kolor."""
    w = np.unique(np.round(pos, 5), axis=0, return_inverse=True)[1].ravel()[tri]
    e = np.sort(np.concatenate((w[:, [0, 1]], w[:, [1, 2]], w[:, [2, 0]])), 1)
    f = np.tile(np.arange(len(tri)), 3)
    order = np.lexsort((e[:, 1], e[:, 0]))
    e, f = e[order], f[order]
    same = (e[1:] == e[:-1]).all(1)
    a, b = f[:-1][same], f[1:][same]
    for _ in range(rounds):
        yes, all_ = np.zeros(len(tri)), np.zeros(len(tri))
        for x, y in ((a, b), (b, a)):
            np.add.at(yes, x, lab[y])
            np.add.at(all_, x, 1)
        lab = np.where(yes >= 2, True, np.where(all_ - yes >= 2, False, lab))
    return lab


def glasses(m, pos, face, used):
    c, n = m.tex["color"], len(m.tri)
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    box = used & (y > 1.29) & (y < 1.442) & (z > -.10) & (np.abs(x) < .25)
    for ex, ey in EYES:
        box &= ~((np.hypot(x - ex, y - ey) < .047) & (z < .19))
    warm = c[..., 0] - c[..., 2]
    frame = box & (warm > 24) & (c[..., 0] < 112)
    skin = box & (c[..., 0] > 190) & (warm > 45)
    hair = box & (np.ptp(c, -1) < 18)
    share = np.bincount(face[frame], minlength=n) / np.maximum(np.bincount(face[box], minlength=n), 1)
    wood = vote(share > .62, m.tri, m.pos)[np.maximum(face, 0)]
    stain = box & ~wood & ((warm > 24) & (c[..., 0] < 190) | (np.abs(x) < .05) & ~skin) & ~hair
    stain = binary_dilation(stain, iterations=3) & box & ~wood & ~hair & ((warm > 30) | (np.abs(x) < .05))
    a = fill(m, pos, stain, skin & ~wood & ~binary_dilation(stain, iterations=3), 25)
    streak = box & wood & ~(frame & (c[..., 0] < 92))
    b = fill(m, pos, streak, frame & wood & (c[..., 0] < 92), 25)
    print("okulary: %d px skóry, %d px oprawek" % (a, b))


def hems(m, pos, used):
    """Każdy piksel przy granicy tkanin należy do tej, której jest więcej w promieniu `r` - ząbki znikają."""
    c = m.tex["color"]
    kinds = np.array((NAVY, SHIRT, TIE), np.float32)
    lab = np.linalg.norm(c[..., None, :] - kinds, axis=-1)
    best, gap = lab.argmin(-1), lab.min(-1)
    neck = used & (pos[..., 1] > .88) & (pos[..., 1] < 1.20) & (np.abs(pos[..., 0]) < .27)
    wrist = used & (np.abs(pos[..., 0]) > .40) & (pos[..., 1] > .54) & (pos[..., 1] < .74)
    for name, where, r in (("kołnierzyk", neck, .014), ("mankiety", wrist, .009)):
        ok = where & (gap < 140) & (np.linalg.norm(pos[..., :3] - DIAL, axis=-1) > .042) & ~((c[..., 0] - c[..., 2] > 20) & (best != 2))     # bez skóry, paska i tarczy
        ys, xs = np.nonzero(ok)
        p, l = pos[ys, xs, :3], best[ys, xs]
        pick = np.random.default_rng(1).permutation(len(ys))[:90000]
        tree = cKDTree(p[pick])
        dist, i = tree.query(p, 160, distance_upper_bound=r)
        w = np.where(np.isfinite(dist), np.exp(-(np.minimum(dist, 1) / (r * .6)) ** 2), 0)
        near = np.r_[l[pick], 0][i]
        vote = np.stack([(w * (near == k)).sum(1) for k in range(3)], -1)
        new = np.where(vote.sum(-1) > 0, vote.argmax(-1), l)
        pure = gap[ys, xs] < 22
        done = 0
        for k in range(3):
            bad = np.zeros(used.shape, bool)
            bad[ys[(new == k) & ((l != k) | ~pure)], xs[(new == k) & ((l != k) | ~pure)]] = True
            good = np.zeros(used.shape, bool)
            good[ys[(new == k) & (l == k) & pure], xs[(new == k) & (l == k) & pure]] = True
            if good.sum() > 200:
                keep = m.tex["normal"].copy()
                done += fill(m, pos, bad, good, 15)
                m.tex["normal"] = keep              # ściągacz swetra jest na mapie wypukłości i zostaje
        print("%s: %d px" % (name, done))


def right_cuff(m, pos, used):
    c = m.tex["color"]
    box = used & (pos[..., 0] < -.38) & (pos[..., 1] > .53) & (pos[..., 1] < .74)
    brown = box & (c[..., 0] < 130) & (c[..., 0] - c[..., 2] > 12)
    brown = binary_dilation(brown, iterations=4) & box & (np.linalg.norm(c - NAVY, axis=-1) > 30) & ~((c[..., 0] > 195) & (c[..., 0] - c[..., 2] > 40))
    print("prawy mankiet: %d px" % fill(m, pos, brown, box & (np.linalg.norm(c - SHIRT, axis=-1) < 30) & ~brown, 25))


def watch(m, pos, face, used):
    c, n = m.tex["color"], len(m.tri)
    box = used & (np.linalg.norm(pos[..., :3] - DIAL, axis=-1) < .06)
    beige = box & (c[..., 0] > 120) & (np.ptp(c, -1) < 42) & (c[..., 0] > c[..., 2] + 8)
    s = share(beige, box, face, n)
    dial = box & (s > .5)
    p = pos[dial][:, :3]
    nrm = np.linalg.svd(p - p.mean(0), full_matrices=False)[2][2]
    nrm *= np.sign(nrm[0])
    up = np.cross(nrm, (0.0, 1.0, 0.0))             # 12-6 wzdłuż paska, czyli w poprzek ręki
    up /= np.linalg.norm(up)
    right = np.cross(up, nrm)
    u, v = p @ right, p @ up
    cu, cv = (np.percentile(u, 1) + np.percentile(u, 99)) / 2, (np.percentile(v, 1) + np.percentile(v, 99)) / 2
    r = (np.ptp(np.percentile(u, (1, 99))) + np.ptp(np.percentile(v, (1, 99)))) / 4
    mid = right * cu + up * cv + nrm * np.median(p @ nrm)
    u, v = (u - cu) / r, (v - cv) / r
    rho, soft = np.hypot(u, v), lambda d, w: np.clip((w - d) / .05 + .5, 0, 1)[:, None]
    out = np.full((len(p), 3), (232, 226, 210), np.float32)
    mix = lambda a, col: out * (1 - a) + np.array(col, np.float32) * a  # noqa: E731
    for h in range(12):
        a = np.radians(30 * h)
        along, across = u * np.sin(a) + v * np.cos(a), np.abs(u * np.cos(a) - v * np.sin(a))
        out = mix(soft(np.abs(along - .60), .09 if h % 3 else .13) * soft(across, .035 if h % 3 else .055), (60, 44, 34))
    for deg, length, wide in ((304, .36, .055), (62, .54, .04)):         # dziesiąta dziesięć
        a = np.radians(deg)
        along, across = u * np.sin(a) + v * np.cos(a), np.abs(u * np.cos(a) - v * np.sin(a))
        out = mix(soft(across, wide) * soft(np.abs(along - length * .45), length * .55), (38, 30, 28))
    out = mix(soft(rho, .07), (38, 30, 28))
    out = mix(1 - soft(rho, .80), (196, 152, 78))
    m.tex["color"][dial] = out
    m.tex["normal"][dial] = (128, 128, 255)
    band = box & ~dial & (np.abs((pos[..., :3] - mid) @ right) < .013) & (np.linalg.norm(pos[..., :3] - mid, axis=-1) < .05)
    brown = box & ~dial & (c[..., 0] < 92) & (c[..., 0] - c[..., 2] > 24)
    fill(m, pos, band & ~brown, brown, 15)
    print("zegarek: %d px, promień %.1f mm, środek %s, oś %s" % (dial.sum(), r * 1000, mid.round(3), nrm.round(2)))


def mouth(m, pos, used):
    """Linia ust to rowek w siatce: w każdej kolumnie twarzy szukamy, gdzie jest najgłębszy."""
    near = used & (np.abs(pos[..., 0]) < .10) & (pos[..., 1] > 1.13) & (pos[..., 1] < 1.25) & (pos[..., 2] > .10)
    p = pos[near][:, :3]
    gx, gy = np.arange(-.09, .0901, .003), np.arange(1.13, 1.2501, .0015)
    z = np.full((len(gx), len(gy)), np.nan)
    i, j = np.round((p[:, 0] - gx[0]) / .003).astype(int), np.round((p[:, 1] - gy[0]) / .0015).astype(int)
    ok = (i >= 0) & (i < len(gx)) & (j >= 0) & (j < len(gy))
    top = np.full(z.size, -1.0)
    np.maximum.at(top, (i * len(gy) + j)[ok], p[ok, 2])
    z = np.where(top > 0, top, np.nan).reshape(z.shape)
    for k in range(len(gx)):
        g = np.isfinite(z[k])
        z[k] = np.interp(gy, gy[g], z[k][g])
    z = gaussian_filter(z, (1.0, 1.2))
    deep = gaussian_filter1d(z, 7, axis=1) - z
    line = gy[deep[:, (gy > 1.205) & (gy < 1.235)].argmax(1) + np.nonzero(gy > 1.205)[0][0]]
    fit = np.polyfit(gx, line, 4)
    c, x = m.tex["color"], pos[..., 0]
    d = pos[..., 1] - np.polyval(fit, x)
    ends = np.clip((.074 - np.abs(x)) / .022, 0, 1) * near * ((c[..., 0] - c[..., 2] > 45) & (c[..., 0] > 190))
    lips = np.exp(-((d + .004) / .012) ** 2) * np.clip((.060 - np.abs(x)) / .03, 0, 1) * ends
    c += lips[..., None] * np.array((-8, -26, -18), np.float32)
    groove = np.exp(-(d / .0032) ** 2) * ends
    c *= 1 - groove[..., None] * np.array((.36, .50, .50), np.float32)
    print("usta: środek %.3f, kąciki %.3f" % (np.polyval(fit, 0), np.polyval(fit, .07)))


def slim(path):
    """Wyrzuca z ruchów ścieżki, które nic nie ruszają (stała wartość = poza spoczynkowa kości), i dane, których nikt już nie używa."""
    g, blob = read_glb(path)
    for an in g["animations"]:
        keep = []
        for ch in an["channels"]:
            what = ch["target"]["path"]
            out = accessor(g, blob, an["samplers"][ch["sampler"]]["output"])
            node = g["nodes"][ch["target"]["node"]]
            rest = node.get(what, {"translation": (0, 0, 0), "rotation": (0, 0, 0, 1), "scale": (1, 1, 1)}[what])
            if np.abs(out - np.array(rest)).max() > (1e-4 if what != "translation" else 1e-5):
                keep.append(ch)
        an["samplers"] = [an["samplers"][c["sampler"]] for c in keep]
        an["channels"] = [dict(c, sampler=i) for i, c in enumerate(keep)]
    use = set()
    for an in g["animations"]:
        for q in an["samplers"]:
            use |= {q["input"], q["output"]}
    for me in g["meshes"]:
        for pr in me["primitives"]:
            use |= set(pr["attributes"].values()) | {pr["indices"]}
    use |= {k["inverseBindMatrices"] for k in g["skins"]}
    acc = {a: i for i, a in enumerate(sorted(use))}
    g["accessors"] = [g["accessors"][a] for a in sorted(use)]
    for an in g["animations"]:
        for q in an["samplers"]:
            q["input"], q["output"] = acc[q["input"]], acc[q["output"]]
    for me in g["meshes"]:
        for pr in me["primitives"]:
            pr["attributes"] = {k: acc[v] for k, v in pr["attributes"].items()}
            pr["indices"] = acc[pr["indices"]]
    for k in g["skins"]:
        k["inverseBindMatrices"] = acc[k["inverseBindMatrices"]]
    views, out = {}, bytearray()
    for o in g["accessors"] + g["images"]:
        v = g["bufferViews"][o["bufferView"]]
        if o["bufferView"] not in views:
            a = v.get("byteOffset", 0)
            views[o["bufferView"]] = (len(views), dict(v, byteOffset=len(out)))
            out += blob[a:a + v["byteLength"]] + b"\0" * (-v["byteLength"] % 4)
        o["bufferView"] = views[o["bufferView"]][0]
    g["bufferViews"] = [v for _, v in views.values()]
    g["buffers"] = [{"byteLength": len(out)}]
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    size = os.path.getsize(path)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(js) + len(out), len(js), 0x4E4F534A) + js + struct.pack("<II", len(out), 0x004E4942) + out)
    print("ruchy bez martwych ścieżek: %.1f -> %.1f MB" % (size / 1e6, os.path.getsize(path) / 1e6))


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    pos, face = bake(m.uv, m.tri, m.pos, SIZE)
    used = face >= 0
    glasses(m, pos, face, used)
    right_cuff(m, pos, used)
    hems(m, pos, used)
    watch(m, pos, face, used)
    mouth(m, pos, used)
    # Przed pomniejszeniem tło wokół wysp bierze wartość z ich brzegu - inaczej na szwach (czoło!) robią się czarne kreski.
    near = distance_transform_edt(~used, return_distances=False, return_indices=True)
    n = np.clip(m.tex["normal"][near[0], near[1]] + .5, 0, 255).astype(np.uint8)
    save(m, face, dst, np.asarray(Image.fromarray(n).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))
    slim(dst)


if __name__ == "__main__":
    main()
