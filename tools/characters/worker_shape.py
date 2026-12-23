"""Kształt ciała robotnika do kolizji rąk: promień tułowia i głowy (z wąsem i kaskiem) dla wysokości i kierunku.

    python tools/characters/worker_shape.py   ->  scripts/player/worker_shape.gd
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "preview"))
from mesh_check import Body  # noqa: E402

LOW, STEP, LEVELS, SECTORS = 0.24, 0.04, 30, 24


def main():
    b = Body()
    tri = b.tri[b.solid[b.tri].all(1)]
    p = b.pos * [-b.scale, b.scale, -b.scale]            # układ postaci: przód = -Z
    # gęste próbki powierzchni
    rng = np.random.default_rng(1)
    q = np.concatenate([p[tri] @ np.eye(3)] + [np.einsum("k,nkj->nj", w, p[tri])[:, None] for w in rng.dirichlet(np.ones(3), 40)], 1).reshape(-1, 3)
    table = np.zeros((LEVELS, SECTORS))
    for i in range(LEVELS):
        near = q[np.abs(q[:, 1] - LOW - i * STEP) < STEP * 0.6]
        a = np.arctan2(near[:, 0], -near[:, 2]) / (2 * np.pi) * SECTORS
        r = np.hypot(near[:, 0], near[:, 2])
        for k in range(SECTORS):
            d = np.abs((a - k + SECTORS / 2) % SECTORS - SECTORS / 2) < 0.6
            table[i, k] = np.percentile(r[d], 97) if d.any() else 0
        gap = table[i] == 0
        if gap.any() and not gap.all():                  # otwór rękawa: między sąsiadami
            k = np.arange(SECTORS)
            table[i, gap] = np.interp(k[gap], k[~gap], table[i, ~gap], period=SECTORS)
    print(np.round(table, 2))
    rows = ",\n".join("\t" + ", ".join(f"{v:.3f}" for v in row) for row in table)
    text = f'''class_name WorkerShape
extends RefCounted
## Kształt tułowia i głowy robotnika w spoczynku: promień od osi Y dla wysokości i kierunku (0 = przód, dalej w prawo).
## Plik generuje tools/characters/worker_shape.py - nie poprawiać ręcznie.

const LOW: float = {LOW}
const STEP: float = {STEP}
const LEVELS: int = {LEVELS}
const SECTORS: int = {SECTORS}
const RADIUS: Array[float] = [
{rows},
]


## Promień ciała w miejscu p (układ postaci, poza spoczynkowa); 0 nad głową i poniżej bioder.
static func radius(p: Vector3) -> float:
	var level: float = (p.y - LOW) / STEP
	if level <= 0.0 or level >= LEVELS - 1:
		return 0.0
	var sector: float = fposmod(atan2(p.x, -p.z) / TAU, 1.0) * SECTORS
	var i: int = int(level)
	var k: int = int(sector) % SECTORS
	var n: int = (k + 1) % SECTORS
	var part: float = sector - floorf(sector)
	var low: float = lerpf(RADIUS[i * SECTORS + k], RADIUS[i * SECTORS + n], part)
	var high: float = lerpf(RADIUS[(i + 1) * SECTORS + k], RADIUS[(i + 1) * SECTORS + n], part)
	return lerpf(low, high, level - i)
'''
    open(os.path.join(HERE, "..", "..", "scripts", "player", "worker_shape.gd"), "w").write(text)


if __name__ == "__main__":
    main()
