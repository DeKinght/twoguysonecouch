"""Poprawki modelu gliniarza po Meshy (siatka, szkielet i animacje bez zmian).

    python tools/characters/gliniarz_fix.py <oryginał z Meshy.glb> assets/characters/gliniarz/gliniarz.glb

1. Granice farb od nowa: brwi, wąsy, włosy i kołnierz miały rude strzępy, a na skroniach były szare smugi.
2. Zegarek: złoto kończy się tam, gdzie siatka, bransoleta ma ogniwa, a tarcza wskazówki.
3. Odznaka na piersi i naszywka na rękawie (rozmazany bohomaz z udawanym napisem) to nowe, czyste części z własnym miejscem na teksturze.
4. Mapa wypukłości i połysk 2048 -> 1024 i bez ścieżek ruchu, które nic nie ruszają.

Czapkę, okulary i pałkę dokłada gra (CopCap, Aviators, Baton), bo czapka spada, a pałka wędruje z pasa do ręki.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_edt
from scipy.spatial import cKDTree

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model, Part, cell  # noqa: E402
from profesor_fix import slim, vote  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import bake  # noqa: E402
from zul_fix import border, fill  # noqa: E402

SKIN, HAIR, NAVY, BLACK, GREY, GOLD = range(6)
PAINT = np.array(((168, 108, 85), (42, 38, 32), (27, 30, 39), (24, 24, 21), (54, 55, 53), (236, 212, 158)), np.float32)
DIAL, LOOK = np.array((.612, .757, .012)), np.array((.78, .60, .15))         # mniej więcej: środek tarczy zegarka i dokąd patrzy
BADGE, PATCH = (1125, 52, 49), (1228, 52, 49)       # wolne miejsca na teksturze: środek i pół boku
RICH, DEEP, PALE = (214, 168, 74), (140, 98, 38), (244, 212, 132)


def kinds(c, allowed):
    return np.array(allowed)[np.stack([np.linalg.norm(c - PAINT[k], axis=-1) for k in allowed], -1).argmin(-1)]


def edges(m, pos, used):
    c = m.tex["color"]
    x, y, z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
    top = used & (y > 1.20)
    eye = (y > 1.43) & (y < 1.51) & (x > .03) & (x < .17) & (z > .1)
    # Włosy to jedna farba: bez szarych smug na skroniach i rudych brzegów brwi.
    dark = np.linalg.norm(c - PAINT[HAIR], axis=-1) < .62 * np.linalg.norm(c - PAINT[SKIN], axis=-1)
    grey = top & ~eye & (np.ptp(c, -1) < 26) & (c.max(-1) < 150)
    hair = (dark | grey) & ~eye
    clean = top & ~eye & (np.linalg.norm(c - PAINT[HAIR], axis=-1) < 14)
    n = fill(m, pos, top & hair & ~clean, clean, 15)
    print("włosy, brwi i wąsy: %d px" % n)
    border(m, pos, used, (y > 1.24) & ~eye & ~((y < 1.3) & (z < .0) & (np.linalg.norm(c - PAINT[NAVY], axis=-1) < 18)), hair, "linia włosów", .006)
    now = top & ~eye & (np.linalg.norm(c - PAINT[HAIR], axis=-1) < 30)
    rim(m, pos, now, top & ~eye & ~now & (c[..., 0] - c[..., 2] > 30), .011, "skóra przy włosach")
    k = kinds(c, (SKIN, NAVY, BLACK))
    neck = (y > 1.02) & (y < 1.30) & (x < .26) & ~((y > 1.19) & hair & (z < 0))
    border(m, pos, used, neck, k == SKIN, "kołnierz", .007)
    sleeve = (x > .30) & (y > .74) & (y < 1.05)
    border(m, pos, used, sleeve, kinds(c, (SKIN, NAVY)) == SKIN, "rękawy", .007)


def rim(m, pos, of, skin, r, what):
    """Skóra bliżej niż `r` od `of` bierze kolor skóry z tuż za tym pasem (wyblakła obwódka znika)."""
    y, x = np.nonzero(skin)
    d = cKDTree(pos[of][:, :3]).query(pos[y, x, :3], distance_upper_bound=r * 3)[0]
    bad, good = np.zeros(of.shape, bool), np.zeros(of.shape, bool)
    bad[y[d < r], x[d < r]] = True
    good[y[(d > r * 1.15) & np.isfinite(d)], x[(d > r * 1.15) & np.isfinite(d)]] = True
    keep = m.tex["normal"].copy()
    print("%s: %d px" % (what, fill(m, pos, bad, good, 25)))
    m.tex["normal"] = keep


def shirt(m, pos, used):
    """Ze starej odznaki, naszywki i jasnych kresek na naramiennikach zostaje czysta koszula."""
    c = m.tex["color"]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    good = used & (y > .72) & (y < 1.17) & (np.linalg.norm(c - PAINT[NAVY], axis=-1) < 12)
    spots = np.linalg.norm(pos[..., :3] - (.165, 1.02, .13), axis=-1) < .10
    spots |= (x > .30) & (y > .965)
    spots |= (y > 1.02) & (np.abs(x) > .17) & (np.abs(x) < .42) & (c[..., 0] - c[..., 2] < 22)
    spots |= (y > .98) & (y < 1.27) & (c.max(-1) < 115) & (c[..., 0] - c[..., 1] > 9) & (c[..., 0] - c[..., 2] > 0) & (np.abs(x) < .30)     # rude cienie pod kołnierzem
    bad = used & spots & ~good & (y < 1.2) & ~((c[..., 0] - c[..., 2] > 45) & (c[..., 0] > 120) & (x > .30) & (y < .99))
    bad = binary_dilation(bad, iterations=3) & used & spots
    keep = m.tex["normal"].copy()
    n = fill(m, pos, bad, good & ~bad, 15)
    flat = np.linalg.norm(pos[..., :3] - (.165, 1.02, .13), axis=-1) < .09
    keep[flat & used] = (128, 128, 255)
    m.tex["normal"] = keep
    print("koszula: %d px" % n)


def watch(m, pos, face, used):
    c, n = m.tex["color"], len(m.tri)
    box = used & (pos[..., 0] > .44) & (pos[..., 1] > .58) & (pos[..., 1] < .82)
    gold = box & (np.linalg.norm(c - PAINT[GOLD], axis=-1) < np.linalg.norm(c - PAINT[SKIN], axis=-1))
    part = np.bincount(face[gold], minlength=n) / np.maximum(np.bincount(face[box], minlength=n), 1)
    band = box & vote(part > .55, m.tri, m.pos, 4)[np.maximum(face, 0)]
    skin = box & ~band
    clean = skin & (np.linalg.norm(c - PAINT[SKIN], axis=-1) < 34)
    fill(m, pos, skin & ~clean, clean, 15)
    rim(m, pos, band, skin, .027, "skóra przy zegarku")
    p = pos[band][:, :3]
    mid = p.mean(0)
    bone = lambda b: m.pos[m.joints[np.arange(len(m.pos)), m.weights.argmax(1)] == m.names.index("mixamorig:" + b)].mean(0)  # noqa: E731
    axis = bone("LeftHand") - bone("LeftForeArm")
    axis /= np.linalg.norm(axis)
    # Tarcza: największa płaska powierzchnia zwrócona od nadgarstka.
    t = m.pos[m.tri[np.unique(face[band])]]
    at, nrm = t.mean(1), np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    size = np.linalg.norm(nrm, axis=1)
    nrm /= size[:, None]
    near = np.linalg.norm(at - DIAL, axis=1) < .034
    out = (nrm * size[:, None])[near & (nrm @ LOOK > .8)].sum(0)
    out /= np.linalg.norm(out)
    lid_ = near & (nrm @ out > .93)
    high = np.average(at[lid_] @ out, weights=size[lid_])
    side = np.cross(axis, out)
    side /= np.linalg.norm(side)
    up = np.cross(out, side)                         # 12-6 wzdłuż ręki
    u, v, w = p @ side, p @ up, p @ out
    lid = (np.abs(w - high) < .006) & (np.linalg.norm(p - DIAL, axis=1) < .045)
    lo, hi = np.percentile(np.column_stack((u, v))[lid], (2, 98), axis=0)
    (cu, cv), r = (lo + hi) / 2, (hi - lo).mean() / 2
    u, v = (u - cu) / r, (v - cv) / r
    rho = np.hypot(u, v)
    lid = (w > high - .008) & (rho < 1.2)
    soft = lambda d, k: np.clip((k - d) / .06 + .5, 0, 1)[:, None]  # noqa: E731
    col = np.full((len(p), 3), RICH, np.float32)
    mix = lambda a, paint: col * (1 - a) + np.array(paint, np.float32) * a  # noqa: E731
    around = np.arctan2((p - mid) @ side, (p - mid) @ np.cross(side, axis))
    links = np.abs(((around / (2 * np.pi) * 26) % 1) - .5) > .41
    col[links] = DEEP
    along = np.abs((p - mid) @ axis - np.interp(around, *wave(around, (p - mid) @ axis)))
    col = np.where((along < .0045)[:, None] & ~links[:, None], np.array(PALE, np.float32), col)
    head = (rho < 1.5) & (w > high - .024)
    col[head] = RICH
    face_ = lid[:, None]
    dial = mix(soft(rho, .78) * face_, (24, 30, 44))
    col = dial
    for h in range(12):
        a = np.radians(30 * h)
        on, off = u * np.sin(a) + v * np.cos(a), np.abs(u * np.cos(a) - v * np.sin(a))
        col = mix(soft(np.abs(on - .60), .09) * soft(off, .05) * face_, PALE)
    for deg, size, wide in ((305, .34, .07), (62, .52, .05)):
        a = np.radians(deg)
        on, off = u * np.sin(a) + v * np.cos(a), np.abs(u * np.cos(a) - v * np.sin(a))
        col = mix(soft(off, wide) * soft(np.abs(on - size * .45), size * .55) * face_, PALE)
    m.tex["color"][band] = col
    m.tex["surface"][band] = (255, 82, 205)
    print("zegarek: %d px, tarcza %.0f mm, zwrócona %s" % (band.sum(), r * 2000, out.round(2)))


def wave(angle, v):
    """Środek bransolety wzdłuż ręki w zależności od kąta."""
    at = np.linspace(-np.pi, np.pi, 25)
    mid = []
    for a in at:
        d = np.abs((angle - a + np.pi) % (2 * np.pi) - np.pi) < .2
        mid.append((v[d].min() + v[d].max()) / 2 if d.sum() > 5 else 0.0)
    return at, np.array(mid)


def onto(m, p, centre, out, half, place, outline, rings, lift):
    """Blaszka o obrysie `outline` (-1..1, y w dół) przyłożona do ciała w `centre` z kierunku `out`. Zwraca kości jej wierzchołków."""
    up = np.array((0.0, 1.0, 0.0)) - out * out[1]
    up /= np.linalg.norm(up)
    right = np.cross(up, out)
    near = np.flatnonzero(np.linalg.norm(m.pos - centre, axis=1) < half * 3.5)
    t = m.tri[np.isin(m.tri, near).any(1)]
    a, e1, e2 = m.pos[t[:, 0]], m.pos[t[:, 1]] - m.pos[t[:, 0]], m.pos[t[:, 2]] - m.pos[t[:, 0]]
    tree, bones = cKDTree(m.pos[near]), []

    def depth(u, v):
        s = centre + right * u * half + up * v * half + out * .25 - a
        h, q = np.cross(-out, e2), np.cross(s, e1)
        det = (e1 * h).sum(1)
        with np.errstate(divide="ignore", invalid="ignore"):
            b1, b2, d = (s * h).sum(1) / det, -(q @ out) / det, (e2 * q).sum(1) / det
        ok = (b1 >= -1e-6) & (b2 >= -1e-6) & (b1 + b2 <= 1 + 1e-6) & (d > 0)
        return .25 - d[ok].min() if ok.any() else -.02

    def point(u, v, h, nrm, tu, tv):
        at = centre + right * u * half + up * v * half + out * h
        w = np.zeros(len(m.names))
        for d_, k in zip(*tree.query(at, 6)):
            np.add.at(w, m.joints[near[k]], m.weights[near[k]] / (d_ + .004))
        best = np.argsort(-w)[:4]
        bones.append((best, w[best] / w[best].sum()))
        return p.add(at, nrm, cell(place, .5 + tu * .5, .5 - tv * .5))

    n = len(outline)
    spot = [[(x * k, -y * k) for x, y in outline] for k in rings]
    high = np.array([[depth(u, v) for u, v in row] for row in spot])
    fine = np.array([[max(depth(u * f, v * f) for f in (1, .93, .86)) for u, v in row] for row in spot])
    high = np.maximum(high, fine)
    for _ in range(2):                                                    # bez dołków między sąsiadami
        high = np.maximum(high, (np.roll(high, 1, 1) + np.roll(high, -1, 1)) / 2)
    high += lift
    rows = [[point(u, v, h, out + (right * u + up * v) * .25, u, v) for (u, v), h in zip(row, hs)] for row, hs in zip(spot, high)]
    top = point(0, 0, max(depth(0, 0) + lift, high[-1].mean()), out, 0, 0)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(n):
            p.face(r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k])
    for k in range(n):
        p.face(rows[-1][k], rows[-1][(k + 1) % n], top)
        (u0, v0), (u1, v1) = spot[0][k], spot[0][(k + 1) % n]             # brzeg
        side = right * (v1 - v0) - up * (u1 - u0)
        side *= np.sign(side @ (right * (u0 + u1) + up * (v0 + v1))) or 1
        side /= np.linalg.norm(side)
        q = [point(u, v, h - low, side, u, v) for (u, v), h, low in (((u0, v0), high[0][k], 0), ((u1, v1), high[0][(k + 1) % n], 0),
             ((u1, v1), high[0][(k + 1) % n], lift + .004), ((u0, v0), high[0][k], lift + .004))]
        p.face(*q)
    return bones


def star_points(c, r, k=.56, n=6):
    return [(c + np.sin(np.pi * i / n) * r * (1 if i % 2 == 0 else k), c - np.cos(np.pi * i / n) * r * (1 if i % 2 == 0 else k)) for i in range(2 * n)]


def crest(c, r):
    """Obrys tarczy herbowej."""
    side = [(.0, -1.0), (.34, -.86), (.62, -.95), (.86, -.78), (.80, -.42), (.84, .05), (.70, .45), (.40, .78), (.0, 1.0)]
    return [(c + x * r, c + y * r) for x, y in side] + [(c - x * r, c + y * r) for x, y in side[-2:0:-1]]


def signs(m):
    p = Part()
    chest = onto(m, p, np.array((.166, 1.024, .13)), np.array((.19, .30, .93)) / np.linalg.norm((.19, .30, .93)), .060, BADGE, [(x / .47, y / .47) for x, y in star_points(0, .47)], (1, .8, .6, .4, .2), .005)
    arm = onto(m, p, np.array((.395, 1.025, -.045)), np.array((.80, .58, -.14)) / np.linalg.norm((.80, .58, -.14)), .062, PATCH, crest(0, .98), (1, .8, .6, .4, .2), .002)
    bones = chest + arm
    first = len(m.pos)
    m.pos, m.nrm = np.concatenate([m.pos, p.pos]), np.concatenate([m.nrm, p.nrm])
    m.uv, m.tri = np.concatenate([m.uv, p.uv]), np.concatenate([m.tri, np.array(p.tri) + first])
    m.joints = np.concatenate([m.joints, np.array([b[0] for b in bones]).astype(m.joints.dtype)])
    m.weights = np.concatenate([m.weights, np.array([b[1] for b in bones]).astype(m.weights.dtype)])
    n = 784

    def put(place, img, metal_of):
        x, y, s = place
        area = (slice(y - s, y + s), slice(x - s, x + s))
        small = np.asarray(img.resize((2 * s, 2 * s), Image.LANCZOS)).astype(np.float32)
        m.tex["color"][area] = small
        m.tex["normal"][area] = (128, 128, 255)
        gold = np.clip((small[..., 0] - small[..., 2] - 30) / 40, 0, 1)[..., None] * metal_of
        m.tex["surface"][area] = np.array((255, 200, 0)) * (1 - gold) + np.array((255, 78, 205)) * gold

    img = Image.new("RGB", (n, n), DEEP)
    d = ImageDraw.Draw(img)
    c = n / 2
    d.polygon(star_points(c, n * .47), fill=RICH)
    q = star_points(c, n * .44)
    for i in range(12):                                                    # fasetki: co druga połówka ramienia ciemniejsza
        d.polygon([(c, c), q[i], q[(i + 1) % 12]], fill=PALE if i % 2 == 0 else (198, 150, 62))
    d.ellipse([c - 150, c - 150, c + 150, c + 150], fill=DEEP)
    d.ellipse([c - 138, c - 138, c + 138, c + 138], fill=RICH)
    d.ellipse([c - 100, c - 100, c + 100, c + 100], fill=(36, 44, 70))
    d.polygon(star_points(c, 84, .45, 5), fill=PALE)
    put(BADGE, img, 1.0)
    img = Image.new("RGB", (n, n), (206, 162, 72))
    d = ImageDraw.Draw(img)
    d.polygon(crest(c, n * .43), fill=(34, 42, 72))
    d.polygon([(x, min(y, c - 92)) for x, y in crest(c, n * .43)], fill=(150, 44, 40))
    d.line([(c - n * .35, c - 92), (c + n * .35, c - 92)], fill=(206, 162, 72), width=20)
    d.polygon([(x, y + 78) for x, y in star_points(c, 150, .45, 5)], fill=(226, 184, 92))
    for k in (-1, 0, 1):
        d.polygon([(x + k * 130, y - 178) for x, y in star_points(c, 48, .45, 5)], fill=(226, 184, 92))
    put(PATCH, img, .35)
    print("odznaka i naszywka: %d trójkątów" % len(p.tri))


def details(m, pos, used):
    """Spinka krawata i klamra: metal błyszczy, krawędzie bez szarej mgły."""
    c = m.tex["color"]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    clip = used & (np.abs(x) < .09) & (y > .86) & (y < .94) & (z > .1) & (c[..., 0] > 95) & (c[..., 0] - c[..., 2] > 12)
    c[clip] = RICH
    m.tex["surface"][clip] = (255, 80, 205)
    buckle = used & (np.abs(x) < .09) & (y > .56) & (y < .72) & (z > .15) & (c.min(-1) > 120)
    c[buckle] = np.minimum(c[buckle], 205)
    m.tex["surface"][buckle] = (255, 85, 200)
    print("spinka %d px, klamra %d px" % (clip.sum(), buckle.sum()))


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    pos, face = bake(m.uv, m.tri, m.pos, SIZE)
    m.face, used = np.maximum(face, 0), face >= 0
    shirt(m, pos, used)
    edges(m, pos, used)
    watch(m, pos, face, used)
    details(m, pos, used)
    near = distance_transform_edt(~used, return_distances=False, return_indices=True)
    for k in ("color", "normal"):
        m.tex[k] = m.tex[k][near[0], near[1]]
    signs(m)
    face = bake(m.uv, m.tri, m.pos, SIZE)[1]
    for x, y, half in (BADGE, PATCH):
        face[y - half:y + half, x - half:x + half] = len(m.tri) - 1
    n = np.clip(m.tex["normal"] + .5, 0, 255).astype(np.uint8)
    save(m, face, dst, np.asarray(Image.fromarray(n).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))
    slim(dst)


if __name__ == "__main__":
    main()
