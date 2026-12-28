"""Poprawki modelu dziadka po Meshy (tylko tekstura: siatka, szkielet i animacje zostają bez zmian).

    python tools/characters/dziadek_fix.py <oryginał z Meshy.glb> assets/characters/dziadek/dziadek.glb

1. Tekstury 4096 -> 2048, jak u reszty przechodniów.
2. Skóra i biel, które wyciekły na spód marynarki i brzeg kamizelki, zamalowane kolorem sąsiedniej tkaniny.
3. Marynarka, jarmułka i spodnie były błyszczące jak skóra i czarne jak dziura: teraz to matowy materiał, na którym widać szwy.
Okulary, pejsy i frędzle to osobne siatki: scripts/traffic/specs.gd i dangle.gd.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

sys.dont_write_bytecode = True
from janusz_fix import SIZE, Model  # noqa: E402
from worker_parts import bake  # noqa: E402


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    for k, t in m.tex.items():
        if t.shape[0] != SIZE:
            m.tex[k] = np.asarray(Image.fromarray(t.astype(np.uint8)).resize((SIZE, SIZE), Image.BOX)).astype(np.float32)
    arm = np.array(["Hand" in n or "Arm" in n for n in m.names], float)
    share = (arm[m.joints.astype(int)] * m.weights).sum(1) / m.weights.sum(1)
    pos, face = bake(m.uv, m.tri, np.column_stack([m.pos, share]), SIZE)
    used = face >= 0
    x, y, z, hand = np.moveaxis(pos, -1, 0)
    col, sur = m.tex["color"], m.tex["surface"]
    dark = used & (col.max(-1) < 30)
    skin = used & (col[..., 0] - col[..., 2] > 25) & (col[..., 0] > 60)
    light = used & (col.min(-1) > 92)
    vest = used & (col.max(-1) < 92) & (col.min(-1) > 62)

    # Wycieki: na tułowiu poniżej piersi nie ma ani skóry, ani bieli (dłonie i mankiety należą do kości rąk).
    low = used & (hand < 0.35) & (y > 0.2) & (y < 0.62)
    hem = (np.abs(x) < 0.13) & (z > 0.08) & (y > 0.44) & (y < 0.6)
    for bad, clean in ((low & light & hem & ~skin, vest), (low & (skin | light) & ~(light & hem & ~skin), dark)):
        bad = binary_dilation(bad, iterations=5) & low
        clean = clean & low & ~binary_dilation(bad, iterations=3)
        tree = cKDTree(pos[clean][:, :3])
        _, i = tree.query(pos[bad][:, :3], 9)
        for t in (col, sur):
            t[bad] = np.median(t[clean][i], 1)
        print("zamalowane:", int(bad.sum()))

    # Materiały. Jarmułka jest nad włosami, oczy i buty zostają, jakie były.
    dark = used & (col.max(-1) < 30)
    head = y > 1.15
    eyes = head & (z > 0.1) & (y < 1.42)
    shoe = y < 0.135
    cloth = dark & ~head & ~shoe
    cap = dark & head & ~eyes
    pants = used & ~dark & (col.max(-1) < 62) & (y < 0.62) & ~shoe
    vest = used & (col.max(-1) < 92) & ~dark & ~pants & (y > 0.4) & (y < 1.0)
    for area, lift, rough in ((cloth, (21, 21, 23), 212), (cap, (17, 17, 20), 228), (pants, (6, 6, 7), 214), (vest, (2, 2, 3), 206),
                              (used & head & ~cap & ~eyes, (0, 0, 0), 158), (used & shoe, (8, 8, 8), None)):
        soft = np.clip(gaussian_filter(area.astype(np.float32), 0.8) * 1.6, 0, 1)[..., None] * area[..., None]
        col += soft * np.array(lift, np.float32)
        if rough is not None:
            sur[..., 1] += soft[..., 0] * (rough - sur[..., 1])

    # Rozporek był wypukłą klapą: zostaje sam materiał spodni.
    fly = used & (np.abs(x) < 0.062) & (y > 0.34) & (y < 0.5) & (z > 0.05) & (hand < 0.2)
    soft = np.clip(gaussian_filter(fly.astype(np.float32), 3.0) * 1.5, 0, 1)[..., None]
    m.tex["normal"] += soft * (np.array((128, 128, 255), np.float32) - m.tex["normal"])

    # Margines dookoła wysp, żeby pomniejszone tekstury nie łapały czerni z tła.
    near = distance_transform_edt(~used, return_distances=False, return_indices=True)
    for k in m.tex:
        m.tex[k] = m.tex[k][near[0], near[1]]
    os.makedirs(os.path.dirname(os.path.abspath(dst)), exist_ok=True)
    m.save(dst)
    print("trójkąty %d, wierzchołki %d -> %s" % (len(m.tri), len(m.pos), dst))


if __name__ == "__main__":
    main()
