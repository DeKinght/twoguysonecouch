"""Rozcina zrośnięte pachy robotnika i wszywa klin, jak w prawdziwym ubraniu.

    python tools/characters/worker_armpit.py [plik wejściowy.glb]

Model z generatora ma spód rękawa sklejony z bokiem tułowia aż do 20 cm pod barkiem, więc uniesiona ręka ciągnęła za sobą
pół boku. Skrypt znajduje obwód wszycia rękawa (najtańsze cięcie siatki po wklęsłych krawędziach), rozcina jego dolny łuk
i między brzegami wstawia dwie łatki w kratę złożone do środka. W spoczynku nic nie widać; przy uniesieniu klin się rozkłada.
Potem wygładza wagi kości wokół barku. Uruchomić raz, po worker_parts.py i worker_weights.py.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import breadth_first_order, dijkstra, maximum_flow
from scipy.sparse.linalg import splu

from worker_parts import DIR, UNIT, accessor, boundary, read_glb, write_glb

WRIST = 0.444       # nadgarstek: odległość wzdłuż ręki od barku
TOP = 0.985          # do tej wysokości (w siatce) sięga rozcięcie, wyżej bark zostaje w całości
ROWS = 6             # rzędy oczek w łatce
SOFT = 0.09          # na tej odległości od zgięcia łatki waga ramienia rośnie od 1/2 do 1
STRAP = 0.15         # tyle wagi ramienia zostaje na dżinsie
PALM = 3
SMOOTH = 14           # przebiegi wygładzania wag
AREA = 0.17          # tak daleko od wszycia układamy wagi od nowa
PLAID = (188.5 / 1024, 593.5 / 1024, 19.0 / 1024)   # kwadrat czystej kraty w teksturze: środek i pół boku


def cut(pos, tri, arm, s):
    """Trójkąty ręki (przepływ maksymalny w grafie sąsiedztwa, wklęsłe krawędzie są tanie)."""
    c = pos[tri].mean(1)
    f = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    fn = f / np.maximum(np.linalg.norm(f, axis=1), 1e-12)[:, None]
    e = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1)
    face = np.tile(np.arange(len(tri)), 3)
    o = np.lexsort((e[:, 1], e[:, 0]))
    e, face = e[o], face[o]
    i = np.flatnonzero((e[1:] == e[:-1]).all(1))
    a, b, ed = face[i], face[i + 1], e[i]
    length = np.linalg.norm(pos[ed[:, 0]] - pos[ed[:, 1]], axis=1)
    hollow = np.einsum("ij,ij->i", fn[a], c[b] - c[a]) > 0
    ang = np.degrees(np.arccos(np.clip(np.einsum("ij,ij->i", fn[a], fn[b]), -1, 1)))
    cost = np.maximum((length * np.where(hollow & (ang > 25), np.clip(1 - (ang - 25) / 60, .03, 1), 1) * 1e5).astype(int), 1)
    x = c[:, 0] * s
    src = np.flatnonzero((x > .40) & (c[:, 1] < 1.02))
    dst = np.flatnonzero((x < .19) | ((c[:, 1] < .70) & (x < .30) & (arm[tri].mean(1) < .02)))
    n, big = len(tri), 10 ** 8
    g = coo_matrix((np.concatenate([cost, cost, np.full(len(src) + len(dst), big)]),
                    (np.concatenate([a, b, np.full(len(src), n), dst]), np.concatenate([b, a, src, np.full(len(dst), n + 1)]))),
                   (n + 2, n + 2)).tocsr()
    g.data = np.minimum(g.data, big).astype(np.int32)
    left = g - maximum_flow(g, n, n + 1).flow
    left.data = np.maximum(left.data, 0)
    left.eliminate_zeros()
    out = np.zeros(n + 2, bool)
    out[breadth_first_order(left, n, return_predecessors=False)] = True
    return out[:n]


def clean(full, pos, names):
    """Bok brzucha szedł za udem i obojczykiem, krocze za łydką, a przedramię za kciukiem - oddajemy to właściwym kościom."""
    ramp = lambda v, a, b: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
    b = lambda n: names.index("mixamorig:" + n)

    def move(src, dst, part):
        full[:, dst] += full[:, src] * part
        full[:, src] *= 1 - part

    y = pos[:, 1]
    for side, s in (("Left", 1), ("Right", -1)):
        move(b(side + "UpLeg"), b("Spine"), ramp(y, 0.38, 0.58))
        move(b(side + "Leg"), b(side + "UpLeg"), ramp(y, 0.28, 0.36))
        move(b(side + "UpLeg"), b("Hips"), (1 - ramp(np.abs(pos[:, 0]), 0.02, 0.13)) * 0.85 * ramp(y, 0.24, 0.34))
        move(b(side + "Shoulder"), b("Spine1"), 1 - ramp(y, 0.80, 0.98))
        # wzdłuż ręki: do nadgarstka żadnych palców
        along = (pos[:, 0] * s - 0.24) * 0.783 + (1.04 - y) * 0.622
        for i, n in enumerate(names):
            if side + "Hand" in n:
                move(i, b(side + "ForeArm"), 1 - ramp(along, WRIST - 0.10, WRIST + 0.02) if n.endswith("Hand")
                     else 1 - ramp(along, WRIST - 0.10, WRIST - 0.03) if "Thumb" in n else 1 - ramp(along, WRIST - 0.02, WRIST + 0.06))


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else os.path.join(DIR, "worker_parts.glb")
    gltf, blob = read_glb(source)
    names = [gltf["nodes"][i]["name"] for i in gltf["skins"][0]["joints"]]
    meshes = {}
    for m in gltf["meshes"]:
        pr = m["primitives"][0]
        a = {k: accessor(gltf, blob, i) for k, i in pr["attributes"].items()}
        meshes[m["name"]] = dict(pos=a["POSITION"], nrm=a["NORMAL"], uv=a["TEXCOORD_0"], uv2=a["TEXCOORD_1"], col=a["COLOR_0"],
                                 joints=a["JOINTS_0"], weights=a["WEIGHTS_0"], idx=accessor(gltf, blob, pr["indices"]).ravel().astype(int))
    body = meshes["Body"]
    pos, tri = body["pos"].astype(float), body["idx"].reshape(-1, 3).copy()
    _, first, weld = np.unique(np.round(pos, 5), axis=0, return_index=True, return_inverse=True)
    weld = weld.ravel()
    wpos, wtri = pos[first], weld[tri]
    n = len(wpos)
    full = np.zeros((n, len(names)))
    for k in range(4):
        np.add.at(full, (weld, body["joints"][:, k]), body["weights"][:, k])
    full /= full.sum(1, keepdims=True)
    clean(full, wpos, names)
    is_arm = np.array(["Arm" in x or "Hand" in x for x in names])
    armw = full[:, is_arm].sum(1)

    # Węzły do liczenia wag: sklejone punkty + druga kopia brzegu rozcięcia (strona ręki) + punkty łatek.
    node = weld.copy()                       # wierzchołek -> węzeł
    npos, nfull = [wpos], [full]
    fixed_arm, total = {}, n
    rows = {k: [body[k]] for k in ("pos", "nrm", "uv", "uv2", "col")}
    new_node, new_tri, links = [], [], []
    seam, hands = [], []
    count = len(pos)
    for s, side in ((1.0, "Left"), (-1.0, "Right")):
        hand = cut(wpos, wtri, armw, s)
        hands.append(hand)
        loop = boundary(hand, wtri)[0]
        low = wpos[loop][:, 1] < TOP
        start = next(i for i in range(len(loop)) if low[i] and not low[i - 1])
        arc = []
        for i in range(len(loop)):
            v = loop[(start + i) % len(loop)]
            if wpos[v][1] >= TOP:
                break
            arc.append(v)
        arc = [loop[start - 1]] + arc + [v]  # oba końce zostają całe
        inner = arc[1:-1]
        print(side, "obwód", len(loop), "rozcięte", len(inner), "od", wpos[arc[0]].round(2), "do", wpos[arc[-1]].round(2))
        seam += loop
        # Kopia brzegu dla trójkątów ręki.
        copy = {v: total + i for i, v in enumerate(inner)}
        npos.append(wpos[inner]); nfull.append(full[inner]); total += len(inner)
        clone = {}
        for f in np.flatnonzero(hand):
            for c in range(3):
                v = tri[f, c]
                if weld[v] in copy:
                    if v not in clone:
                        clone[v] = count
                        count += 1
                        for k in rows:
                            rows[k].append(body[k][v:v + 1])
                        new_node.append(copy[weld[v]])
                    tri[f, c] = clone[v]
        # Linia zgięcia klina: prosto od przodu do tyłu, w środku barku.
        lip = wpos[arc]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(lip, axis=0), axis=1))])
        t = run / run[-1]
        fold = lip[0] + (lip[-1] - lip[0]) * t[:, None]
        depth = np.linalg.norm(lip - fold, axis=1)
        grid = lip[None] + (fold - lip)[None] * np.linspace(0, 1, ROWS + 1)[:, None, None]
        m = len(arc)
        folds = [arc[0]] + list(range(total, total + m - 2)) + [arc[-1]]   # wspólny rząd obu łatek
        npos.append(fold[1:-1]); nfull.append(np.zeros((m - 2, len(names)))); total += m - 2
        for who in (0, 1):                   # 0 = strona tułowia, 1 = strona ręki
            ids = np.zeros((ROWS + 1, m), int)
            ids[:, 0], ids[:, -1] = arc[0], arc[-1]
            ids[0, 1:-1] = [copy[v] for v in inner] if who else inner
            ids[ROWS] = folds
            for r in range(1, ROWS):
                ids[r, 1:-1] = range(total, total + m - 2)
                npos.append(grid[r, 1:-1]); nfull.append(np.zeros((m - 2, len(names)))); total += m - 2
            for r in range(ROWS + 1):
                for c in range(1, m - 1):
                    k = np.clip((ROWS - r) / ROWS * depth[c] / SOFT, 0, 1)
                    k = 0.5 + (0.5 if who else -0.5) * k * k * (3 - 2 * k)
                    fixed_arm[ids[r, c]] = (k, side)
            # Osobne wierzchołki łatki (inna tekstura niż sąsiad), siatka odbijana w kwadracie kraty.
            base = count
            zig = lambda v, p: 1 - abs((v / p) % 2 - 1)
            near = np.array([np.flatnonzero(weld == v)[0] for v in arc])
            for r in range(ROWS + 1):
                q = grid[r] + np.array([s * (-0.03 if who else 0.010), 0, 0]) * np.sin(np.pi * r / ROWS) * np.clip(depth / 0.08, 0, 1)[:, None]
                rows["pos"].append(q.astype(np.float32))
                rows["nrm"].append(np.tile([s * 0.55, -0.83, 0] if who else [s, 0, 0], (m, 1)).astype(np.float32))
                u = np.array([zig(c, 3) for c in range(m)])
                rows["uv"].append(np.stack([PLAID[0] + (u * 2 - 1) * PLAID[2], np.full(m, PLAID[1] + (zig(r, 2) * 2 - 1) * PLAID[2])], 1).astype(np.float32))
                rows["uv2"].append(np.stack([run / UNIT, -r / ROWS * depth / UNIT], 1).astype(np.float32))
                col = body["col"][near].copy()
                col[:, 0] = np.maximum(col[:, 0], 1) if who else 0
                rows["col"].append(col)
                new_node += ids[r].tolist()
                count += m
            g = base + np.arange((ROWS + 1) * m).reshape(ROWS + 1, m)
            quad = np.concatenate([np.stack([g[:-1, :-1], g[:-1, 1:], g[1:, 1:]], -1).reshape(-1, 3),
                                   np.stack([g[:-1, :-1], g[1:, 1:], g[1:, :-1]], -1).reshape(-1, 3)])
            p = np.concatenate(rows["pos"])[quad]
            quad = quad[(np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) > 1e-9)]
            p = np.concatenate(rows["pos"])[quad]
            # Każdy trójkąt osobno przodem na zewnątrz (brzeg bywa pozaginany, a odwrócony trójkąt byłby ciemną plamą).
            out = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 0] * (-s if who else s) > 0
            quad[~out] = quad[~out][:, ::-1]
            new_tri.append(quad)

    node = np.concatenate([node, np.array(new_node)])
    tri = np.concatenate([tri] + new_tri)
    npos, nfull = np.concatenate(npos), np.concatenate(nfull)

    # Wagi: w promieniu AREA od wszycia układają się same (błona napięta między ręką, łatkami i tułowiem).
    t = node[tri]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    e = np.unique(np.sort(e, 1), axis=0)
    e = e[e[:, 0] != e[:, 1]]
    d = np.maximum(np.linalg.norm(npos[e[:, 0]] - npos[e[:, 1]], axis=1), 2e-3)
    adj = coo_matrix((np.concatenate([d, d]), (np.concatenate([e[:, 0], e[:, 1]]), np.concatenate([e[:, 1], e[:, 0]]))), (total, total)).tocsr()
    away = dijkstra(adj, indices=np.unique(seam), min_only=True, limit=AREA * 1.5)
    spine = names.index("mixamorig:Spine2")
    torso = np.where(is_arm, 0, nfull)
    torso[:, spine] += 1e-4
    torso /= torso.sum(1, keepdims=True)
    for i, (k, side) in fixed_arm.items():
        base = torso[i] if i < n else np.eye(len(names))[spine]
        nfull[i] = base * (1 - k)
        nfull[i, names.index(f"mixamorig:{side}Arm")] += k
    keep = away > AREA
    # Dalej od nierozciętej góry barku ręka jest tylko ręką, a tułów tylko tułowiem (mankiet nie ciągnie za bokiem).
    top = dijkstra(adj, indices=[v for v in np.unique(seam) if npos[v][1] >= TOP], min_only=True, limit=1.0)
    on_arm = np.zeros(total, bool)
    on_arm[np.unique(node[tri[: len(wtri)][np.logical_or(*hands)]])] = True
    on_arm[np.unique(seam)] = False
    limb = np.where(is_arm, nfull, 0)
    clear = on_arm & (top > 0.13) & (limb.sum(1) > 0.3)
    nfull[clear] = limb[clear] / limb[clear].sum(1, keepdims=True)
    clear_t = ~on_arm & (top > 0.17)
    clear_t[list(fixed_arm)] = False
    nfull[clear_t] = torso[clear_t]
    keep |= clear | clear_t
    # Szelki i plecy ogrodniczek (dżins) prawie nie idą za ręką - marszczy się koszula, nie one.
    zones = np.asarray(Image.open(os.path.join(DIR, "parts_zones_a.png")).convert("RGB"))
    size = zones.shape[0]
    uv = np.clip(body["uv"][first] * size, 0, size - 1).astype(int)
    denim = np.zeros(total, bool)
    denim[:n] = zones[uv[:, 1], uv[:, 0], 1] > 128
    denim &= ~on_arm & ~keep
    share = np.minimum(nfull[denim][:, is_arm].sum(1), STRAP)[:, None]
    limb = nfull[denim] * is_arm
    nfull[denim] = torso[denim] * (1 - share) + limb / np.maximum(limb.sum(1, keepdims=True), 1e-9) * share
    keep |= denim
    keep[list(fixed_arm)] = True
    link = adj.copy()
    link.data = 1 / link.data
    lap = (diags(np.asarray(link.sum(1)).ravel()) - link).tocsr()
    free = np.flatnonzero(~keep)
    hold = np.flatnonzero(keep)
    nfull[free] = splu(lap[free][:, free].tocsc()).solve(-(lap[free][:, hold] @ nfull[hold]))
    print("wagi od nowa:", len(free), "węzłów")
    # Reszta ciała: sąsiednie punkty nie mogą iść za różnymi kośćmi (łokieć, bok ogrodniczek). Głowa i palce zostają.
    stiff = nfull[:, [("Head" in x or "Neck" in x or "Hand" in x or "Foot" in x or "Toe" in x) for x in names]].sum(1) > 0.5
    stiff[list(fixed_arm)] = True
    mean = diags(1 / np.asarray(link.sum(1)).ravel()) @ link
    for _ in range(SMOOTH):
        nfull = np.where(stiff[:, None], nfull, nfull * 0.4 + (mean @ nfull) * 0.6)
    # Dłoń tylko lekko: w modelu opuszki są sklejone z wnętrzem dłoni.
    palm = nfull[:, ["Hand" in x for x in names]].sum(1) > 0.5
    palm[list(fixed_arm)] = False
    for _ in range(PALM):
        nfull = np.where(palm[:, None], nfull * 0.5 + (mean @ nfull) * 0.5, nfull)
    stiff &= ~palm

    order = np.argsort(-nfull, 1)[:, :4]
    val = np.take_along_axis(nfull, order, 1)
    val /= val.sum(1, keepdims=True)
    joints = np.concatenate([body["joints"], np.zeros((count - len(pos), 4), np.uint8)])
    weights = np.concatenate([body["weights"], np.zeros((count - len(pos), 4), np.float32)])
    change = np.zeros(count, bool)
    change[len(pos):] = True
    change |= ~stiff[node] | np.isin(node, list(fixed_arm))
    joints[change], weights[change] = order[node][change], val[node][change]
    meshes["Body"] = {k: np.concatenate(v) for k, v in rows.items()} | dict(joints=joints, weights=weights, idx=tri.ravel())
    print("Body:", len(pos), "->", count, "wierzch.")

    raw, rawblob = read_glb(os.path.join(DIR, "worker.glb"))
    index = next(i for i, x in enumerate(raw["nodes"]) if "mesh" in x)
    write_glb(os.path.join(DIR, "worker_parts.glb"), raw, rawblob, meshes, index)


if __name__ == "__main__":
    main()
