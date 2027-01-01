"""Poprawki modelu pimpa po Meshy: naprawiony kręgosłup i ruchy przeniesione z innych postaci.

    python tools/characters/pimp_fix.py <oryginał z Meshy.glb> assets/characters/pimp/pimp.glb

1. Kręgosłup: automatyczny takielunek Meshy postawił dolną kość 32 cm przed brzuchem (dlatego chodził zgarbiony) i pominął
   środkową. Biodra i cały kręgosłup stoją teraz w środku ciała, a tułów jest między nie podzielony od nowa.
2. Ruchy: od mafioza (te same, których używa reszta przechodniów), a dumny krok od karka (Proud_Strut). Przenosi się kierunek każdej
   kości, a nie sam obrót, więc inne proporcje nie przeszkadzają; biodra dostosowują się do długości nóg.
3. Boki marynarki i biodra: Meshy rozmazał tam cętki w brązowe plamy. Czyste cętki z pleców trafiają na boki jak stemple.
4. Złoto: łańcuch z medalionem na koszuli, trzy sygnety i klamra paska (w modelu z Meshy ich nie było albo były z beżowej farby).
5. Mapa wypukłości bez dużych plam i lżejszy połysk, jak u brygadzisty (brygadzista_fix.py).
"""
import os
import sys

import numpy as np
from embreex import rtcore as rtc
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh
from PIL import Image, ImageDraw
from scipy.ndimage import binary_closing, binary_dilation, gaussian_filter, label
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation, Slerp

sys.dont_write_bytecode = True
from brygadzista_fix import details  # noqa: E402
from diler_fix import fill, glue, signet  # noqa: E402
from janusz_fix import SIZE, Model, Part, cell  # noqa: E402
from mafiozo_fix import free_place  # noqa: E402
from robotnik_fix import save  # noqa: E402
from worker_parts import accessor, bake, read_glb  # noqa: E402

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters")
P = "mixamorig:"
# Nowe miejsca kości tułowia [m]; reszta zostaje tam, gdzie postawił ją Meshy (głowa minimalnie do tyłu).
SPINE = {"Hips": (0, .545, -.020), "Spine": (0, .650, -.028), "Spine1": (0, .765, -.038), "Spine2": (0, .885, -.048),
         "Neck": (0, 1.050, -.055), "Head": (0, 1.125, -.035)}
# Kość -> kość, na którą patrzy (kierunek do przeniesienia). Czego tu nie ma, dostaje sam obrót.
AIM = {"Arm": "ForeArm", "ForeArm": "Hand", "Hand": "HandMiddle1", "UpLeg": "Leg", "Leg": "Foot"}
CLIPS = {"mafiozo": None, "kark": ["Proud_Strut"]}          # None = wszystkie


def split_spine(m):
    """Tułów podzielony między biodra i trzy kości kręgosłupa według wysokości, z łagodnymi przejściami."""
    n = len(m.pos)
    full = np.zeros((n, len(m.names)))
    for k in range(4):
        np.add.at(full, (np.arange(n), m.joints[:, k].astype(int)), m.weights[:, k])
    idx = {b: m.names.index(P + b) for b in ("Hips", "Spine", "Spine1", "Spine2")}
    total = sum(full[:, i] for i in idx.values())
    y = m.pos[:, 1]
    step = lambda a, b: np.clip((y - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((y - a) / (b - a), 0, 1))  # noqa: E731
    up = [step(.56, .70), step(.69, .83), step(.81, .95)]
    for b, w in zip(("Hips", "Spine", "Spine1", "Spine2"), (1 - up[0], up[0] * (1 - up[1]), up[0] * up[1] * (1 - up[2]), up[0] * up[1] * up[2])):
        full[:, idx[b]] = total * w
    order = np.argsort(-full, 1)[:, :4]
    top = np.take_along_axis(full, order, 1)
    m.joints = order.astype(np.uint16)
    m.weights = (top / top.sum(1, keepdims=True)).astype(np.float32)


class Rig:
    """Szkielet z pliku: miejsca i obroty kości w pozie siatki, rodzice i klipy."""

    def __init__(self, gltf, blob):
        self.g, self.blob = gltf, blob
        nodes, skin = gltf["nodes"], gltf["skins"][0]
        self.names = [nodes[i]["name"].removeprefix(P) for i in skin["joints"]]
        self.node = dict(zip(self.names, skin["joints"]))
        by = {i: n for n, i in self.node.items()}
        self.parent = {by.get(c): by.get(i) for i, n in enumerate(nodes) for c in n.get("children", []) if c in by}
        bind = np.linalg.inv(accessor(gltf, blob, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
        self.pos = {n: bind[k, :3, 3] for k, n in enumerate(self.names)}
        self.rot = {n: Rotation.from_matrix(bind[k, :3, :3]) for k, n in enumerate(self.names)}

    def order(self):
        out = []
        while len(out) < len(self.names):
            out += [n for n in self.names if n not in out and (self.parent.get(n) is None or self.parent[n] in out)]
        return out

    def play(self, clip):
        """Klip -> czasy, obroty wszystkich kości w świecie i miejsce bioder."""
        anim = next(a for a in self.g["animations"] if a["name"] == clip)
        tracks = {(c["target"]["node"], c["target"]["path"]): anim["samplers"][c["sampler"]] for c in anim["channels"]}
        read = lambda i: accessor(self.g, self.blob, i).astype(float)  # noqa: E731
        t = max((read(s["input"]).ravel() for s in tracks.values()), key=len)
        glob = {}
        for n in self.order():
            i = self.node[n]
            s = tracks.get((i, "rotation"))
            if s is None:
                local = Rotation.from_quat(np.tile(self.g["nodes"][i].get("rotation", [0, 0, 0, 1]), (len(t), 1)))
            else:
                at = read(s["input"]).ravel()
                local = Rotation.from_quat(read(s["output"]))
                local = local if len(at) == len(t) else Slerp(at, local)(np.clip(t, at[0], at[-1]))
            up = self.parent.get(n)
            glob[n] = glob[up] * local if up else local
        s = tracks.get((self.node["Hips"], "translation"))
        at, val = read(s["input"]).ravel(), read(s["output"])
        hips = np.stack([np.interp(t, at, val[:, k]) for k in range(3)], 1)
        return t, glob, hips


def between(a, b):
    """Najkrótszy obrót z kierunku a na b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    return Rotation.from_rotvec(v / max(np.linalg.norm(v), 1e-9) * np.arctan2(np.linalg.norm(v), c))


def aim_of(rig, n):
    side = next((s for s in ("Left", "Right") if n.startswith(s)), "")
    what = n[len(side):]
    if what in AIM and side + AIM[what] in rig.pos:
        return rig.pos[side + AIM[what]] - rig.pos[n]
    if what.startswith("Hand") and what != "Hand":
        last = side + what[:-1] + "3"
        if what.endswith("1") and last in rig.pos:
            return rig.pos[last] - rig.pos[n]
        if what.endswith("3") and side + what[:-1] + "1" in rig.pos:
            return rig.pos[n] - rig.pos[side + what[:-1] + "1"]
    return None


def legs(rig):
    p = [rig.pos["Left" + b] for b in ("UpLeg", "Leg", "Foot")]
    return np.linalg.norm(p[0] - p[1]) + np.linalg.norm(p[1] - p[2])


def main():
    src, dst = sys.argv[1:3]
    m = Model(src)
    assert m.tex["color"].shape[0] == SIZE
    g = m.gltf
    me = Rig(g, read_glb(src)[1])
    # Szkielet: kości tułowia na nowych miejscach, między Spine i Spine2 brakująca Spine1.
    me.names.append("Spine1")
    me.node["Spine1"] = len(g["nodes"])
    g["nodes"].append({"name": P + "Spine1"})
    g["skins"][0]["joints"].append(me.node["Spine1"])
    m.names.append(P + "Spine1")
    me.parent["Spine1"], me.parent["Spine2"] = "Spine", "Spine1"
    me.rot["Spine1"] = me.rot["Spine2"]
    for n, p in SPINE.items():
        me.pos[n] = np.array(p, float)
    donors = {n: Rig(*read_glb(os.path.join(HERE, n, n + ".glb"))) for n in CLIPS}
    for n in SPINE:                                          # osie kręgosłupa jak u reszty postaci
        me.rot[n] = donors["mafiozo"].rot[n]
    split_spine(m)
    for n in me.names:
        node, up = g["nodes"][me.node[n]], me.parent.get(n)
        base = me.rot[up].inv() if up else Rotation.identity()
        node["rotation"] = (base * me.rot[n]).as_quat().tolist()
        node["translation"] = base.apply(me.pos[n] - (me.pos[up] if up else 0)).tolist()
        node["scale"] = [1.0, 1.0, 1.0]
        kids = [me.node[c] for c in me.names if me.parent.get(c) == n]
        node.pop("children", None)
        if kids:
            node["children"] = kids

    accs, views = [], []

    def put(arr, kind):
        arr = np.asarray(arr, np.float32)
        a = {"bufferView": len(m.views) + len(views), "componentType": 5126, "count": len(arr), "type": kind}
        if kind == "SCALAR":
            a["min"], a["max"] = [float(arr.min())], [float(arr.max())]
        accs.append(a)
        views.append(arr.tobytes())
        return len(g["accessors"]) + len(accs) - 1

    inv = np.zeros((len(me.names), 4, 4))
    for k, n in enumerate(me.names):
        b = np.eye(4)
        b[:3, :3], b[:3, 3] = me.rot[n].as_matrix(), me.pos[n]
        inv[k] = np.linalg.inv(b).T
    g["skins"][0]["inverseBindMatrices"] = put(inv.reshape(-1, 16), "MAT4")
    g["animations"] = []
    for who, clips in CLIPS.items():
        d = donors[who]
        size = legs(me) / legs(d)
        foot_me, foot_d = me.pos["LeftFoot"][1], d.pos["LeftFoot"][1]
        # Obrót, który ustawia kość pimpa tak, jak stoi u dawcy w pozie siatki.
        fit = {n: between(aim_of(me, n), aim_of(d, n)) if n in d.pos and aim_of(me, n) is not None and aim_of(d, n) is not None
               else Rotation.identity() for n in me.names}
        for clip in clips or [a["name"] for a in d.g["animations"]]:
            t, glob, hips = d.play(clip)
            world = {n: glob[n] * d.rot[n].inv() * fit[n] * me.rot[n] if n in glob else None for n in me.names}
            time = put(t, "SCALAR")
            anim = {"name": clip, "channels": [], "samplers": []}

            def track(n, path, arr, kind, time=time, anim=anim):
                anim["channels"].append({"sampler": len(anim["samplers"]), "target": {"node": me.node[n], "path": path}})
                anim["samplers"].append({"input": time, "interpolation": "LINEAR", "output": put(arr, kind)})

            for n in me.order():
                up = me.parent.get(n)
                if world[n] is None:                          # dawca nie ma tej kości (palce): jedzie z rodzicem
                    world[n] = world[up] * me.rot[up].inv() * me.rot[n]
                q = (world[up].inv() * world[n] if up else world[n]).as_quat()
                for k in range(1, len(q)):
                    if q[k] @ q[k - 1] < 0:
                        q[k] = -q[k]
                track(n, "rotation", q, "VEC4")
            # Biodra: wysokość nad kostką i wychylenia w skali nóg. U obu liczone od stawu biodrowego, nie od samej kości bioder.
            joint = lambda r: (r.pos["LeftUpLeg"] + r.pos["RightUpLeg"]) / 2 - r.pos["Hips"]  # noqa: E731
            leg = hips + (glob["Hips"] * d.rot["Hips"].inv()).apply(joint(d))
            leg = np.stack([leg[:, 0] * size, foot_me + (leg[:, 1] - foot_d) * size, leg[:, 2] * size], 1)
            track("Hips", "translation", leg - (world["Hips"] * me.rot["Hips"].inv()).apply(joint(me)), "VEC3")
            g["animations"].append(anim)
    g["accessors"] += accs
    for raw in views:
        g["bufferViews"].append({"buffer": 0, "byteLength": len(raw)})
        m.views.append(raw)
    drop_unused(m)
    pos, face, share = places(m)
    sides(m, pos, face, share)
    mouth(m, pos, face, share)
    palms(m, pos, face, share)
    buckle(m, pos, face)
    pockets(m, pos, face)
    dial = free_place(face, 26, [])
    flat = free_place(face, 9, [dial])
    disc = free_place(face, 40, [dial, flat])
    fine = np.clip(details(m.tex["normal"], face >= 0) + .5, 0, 255).astype(np.uint8)
    print("kości %d, klipy %d" % (len(me.names), len(g["animations"])))
    rings(m, pos, face, (dial, flat))
    necklace(m, disc, flat)
    fine[dial[1] - 26:dial[1] + 26, dial[0] - 26:dial[0] + 26] = (128, 128, 255)
    fine[disc[1] - 40:disc[1] + 40, disc[0] - 40:disc[0] + 40] = (128, 128, 255)
    paint_gold(m, dial, flat, disc)
    for x, y, k in (dial, flat, disc):                       # żeby marginesy wysp ich nie zamalowały
        face[y - k:y + k, x - k:x + k] = 0
    save(m, face, dst, np.asarray(Image.fromarray(fine).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))


FUR = (196, 158, 86)                                        # kolor materiału między cętkami


def stamps(m, pos, nrm, cloth):
    """Całe, ostre cętki ze środka pleców: [obrazek (co pół milimetra) z kolorem i siłą, promień]."""
    px = .0005
    back = cloth & (nrm[..., 2] < -.8) & (np.abs(pos[..., 0]) < .17) & (pos[..., 1] > .47) & (pos[..., 1] < .95)
    p, c = pos[back], m.tex["color"][back]
    gx, gy = np.meshgrid(np.arange(-.17, .17, px), np.arange(.47, .95, px))
    far, near = cKDTree(p[:, :2]).query(np.column_stack([gx.ravel(), gy.ravel()]))
    img = c[near].reshape(gx.shape + (3,))
    fur = np.median(c[np.abs(c - FUR).max(1) < 25], 0)
    power = np.clip((np.abs(img - fur).max(2) - 14) / 26, 0, 1)
    lab, n = label(binary_closing(power > .3, iterations=3))
    out = []
    for k in range(1, n + 1):
        y, x = np.nonzero(lab == k)
        h, w = np.ptp(y) + 1, np.ptp(x) + 1
        if not (.048 < h * px < .088 and .048 < w * px < .088) or min(x.min(), y.min()) < 6 or x.max() > img.shape[1] - 7 or y.max() > img.shape[0] - 7:
            continue
        if far.reshape(gx.shape)[lab == k].max() > .002:
            continue
        r = int(max(h, w) / 2 + 6)
        cy, cx = (y.min() + y.max()) // 2, (x.min() + x.max()) // 2
        if cy - r < 0 or cx - r < 0 or cy + r >= img.shape[0] or cx + r >= img.shape[1]:
            continue
        cut = np.s_[cy - r:cy + r + 1, cx - r:cx + r + 1]
        own = gaussian_filter((lab[cut] == k).astype(float), 1.5)
        out.append((img[cut], np.minimum(power[cut], np.clip(own * 2, 0, 1)), r * px))
    return out, px, fur


def places(m):
    """Miejsce na ciele, trójkąt i udział rąk dla każdego piksela tekstury."""
    arm = np.array(["Hand" in n or "Arm" in n for n in m.names], float)
    share = (arm[m.joints.astype(int)] * m.weights).sum(1) / m.weights.sum(1)
    pos, face = bake(m.uv, m.tri, np.column_stack([m.pos, share]), SIZE)
    return pos[..., :3], face, pos[..., 3]


def sides(m, pos, face, share):
    """Rozmazane cętki na bokach marynarki i na biodrach: materiał na czysto, a na nim stemple z pleców w tych samych odstępach."""
    col = m.tex["color"]
    used = face >= 0
    nrm = np.zeros_like(pos)
    e = m.pos[m.tri]
    fn = np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    nrm[used] = fn[face[used]]
    az = np.degrees(np.arctan2(np.abs(pos[..., 0]), pos[..., 2] + .03))
    body = used & (share < .5)
    y = pos[..., 1]
    jacket = body & (y > .435) & (y < .80) & (np.abs(pos[..., 0]) > .12)
    hips = body & (y > .12) & (y <= .435) & (np.abs(pos[..., 0]) > .1)
    spotty = lambda a: (a[..., 0] > a[..., 2] * 1.25) & (a[..., 2] < 125)  # noqa: E731  materiał i cętki, nie klapy ani koszula
    cloth = used & spotty(col)
    side = ((jacket & (az > 56) & (az < 146)) | (hips & (az > 58) & (az < 132))) & cloth
    marks, px, fur = stamps(m, pos, nrm, cloth & body)
    spot = cloth & body & (np.abs(col - fur).max(2) > 26) & (y > .1) & (y < .95)
    # Cętka w całości zostaje albo w całości znika - zależnie od tego, gdzie ma środek.
    vox = .003
    low = np.array([-.4, .06, -.4])
    q = ((pos[spot] - low) / vox).astype(int)
    grid = np.zeros((270, 320, 270), bool)
    grid[tuple(q.T)] = True
    lab, n = label(grid, np.ones((3, 3, 3)))
    ids = lab[tuple(q.T)]
    count = np.bincount(ids, minlength=n + 1)
    inside = np.bincount(ids, side[spot], minlength=n + 1) / np.maximum(count, 1)
    wide = np.zeros(n + 1)
    for a in range(3):
        lo, hi = np.full(n + 1, 1e9), np.full(n + 1, -1e9)
        np.minimum.at(lo, ids, pos[spot][:, a])
        np.maximum.at(hi, ids, pos[spot][:, a])
        wide = np.maximum(wide, hi - lo)
    gone = np.zeros_like(used)
    gone[spot] = (inside[ids] > .5) | ((wide[ids] > .1) & side[spot])
    stay = spot & ~gone
    clean = gone | (side & ~stay)
    pts = pos[stay & (np.abs(pos[..., 0]) > .1)][::7]
    # Odcień materiału z najbliższej okolicy, żeby na brzegu łatki nie było widać linii.
    plain = cloth & body & ~clean & (np.abs(col - fur).max(2) < 20) & (y > .1) & (y < .95)
    tone = pos[plain][::40]
    near = cKDTree(tone).query(pos[clean], k=60, workers=-1)[1]
    col[clean] = gaussian_filter(col, (2, 2, 0))[plain][::40][near].mean(1) + np.random.default_rng(4).normal(0, .8, (int(clean.sum()), 1))
    # Środki nowych cętek: losowo, byle nie bliżej niż na plecach; stara cętka też trzyma dystans.
    rng = np.random.default_rng(11)
    yy, xx = np.nonzero(clean)
    pick = rng.permutation(len(yy))[:60000]
    old = cKDTree(pts)
    flat = cloth & body & (np.abs(nrm[..., 1]) < .3)          # bez podwinięć dołu marynarki i brzegów kieszeni
    wall = cKDTree(pos[flat][::25])
    lean = nrm[flat][::25]
    pick = pick[flat[yy[pick], xx[pick]]]
    placed = []
    for need, grow in ((.043, .077), (.041, .072), (.038, .067)):
        free = pick[old.query(pos[yy[pick], xx[pick]])[0] > need]
        for i in free:
            c = pos[yy[i], xx[i]]
            if all(np.linalg.norm(c - o[0]) > grow for o in placed):
                n0 = lean[wall.query(c, k=60)[1]].mean(0)
                placed.append((c, n0 / np.linalg.norm(n0)))
    near = clean | (cloth & body & ~stay)
    ny, nx = np.nonzero(near)
    where = pos[ny, nx]
    tree = cKDTree(where)
    order = rng.permutation(len(placed))
    for k, i in enumerate(order):
        c, n0 = placed[i]
        img, power, r = marks[k % len(marks)]
        ids = np.array(tree.query_ball_point(c, r * 1.35))
        d = where[ids] - c
        t = np.cross([0, 1, 0], n0)
        t /= np.linalg.norm(t)
        b = np.cross(n0, t)
        turn = rng.uniform(0, 2 * np.pi)
        u, v = d @ t, d @ b
        u, v = u * np.cos(turn) - v * np.sin(turn), u * np.sin(turn) + v * np.cos(turn)
        gx, gy = np.round((u + r) / px).astype(int), np.round((v + r) / px).astype(int)
        ok = (gx >= 0) & (gy >= 0) & (gx < img.shape[1]) & (gy < img.shape[0]) & (nrm[ny[ids], nx[ids]] @ n0 > .2)
        a = power[gy[ok], gx[ok]][:, None]
        at = ny[ids[ok]], nx[ids[ok]]
        col[at] = col[at] * (1 - a) + img[gy[ok], gx[ok]] * a
    print("boki: %d stempli, %d nowych cętek" % (len(marks), len(placed)))


def mouth(m, pos, face, share):
    """Szare i czarne okruchy w kącikach ust i pod końcami wąsów: kolor z najbliższej czystej skóry albo ust."""
    col = m.tex["color"]
    x, y = np.abs(pos[..., 0]), pos[..., 1]
    near = (face >= 0) & (pos[..., 2] > 0) & (x < .125) & (y > 1.195) & (y < 1.24)
    light = col.max(-1)
    lips = near & (x > .060) & (x < .096) & (y > 1.208) & (y < 1.228)
    corner = near & (x >= .092) & (x < .1125) & (y > 1.212) & (y < 1.2285)
    clean = near & ~corner & (light > 128) & (col[..., 0] > col[..., 2] * 1.45)
    clean &= ~(lips & (binary_dilation(lips & ~clean, iterations=6)))
    bad = binary_dilation((lips | corner) & ~clean, iterations=2) & (lips | corner)
    clean &= ~bad
    near = cKDTree(pos[clean]).query(pos[bad], k=40)[1]
    col[bad] = col[clean][near].mean(1)
    # Postrzępione zewnętrzne kąciki oczu.
    area = (face >= 0) & (pos[..., 2] > 0) & (x > .126) & (x < .162) & (y > 1.335) & (y < 1.405)
    flat = gaussian_filter(col, (2, 2, 0))
    skin = np.median(col[area & (x > .152)], 0)
    clean = area & (x > .150)
    lens = np.abs(y - 1.371) < .0125 * np.sqrt(np.clip((.144 - x) / .016, 0, 1))
    bad = area & (x > .128) & ~clean & ~lens & (np.abs(flat - skin).max(-1) > 7)
    near = cKDTree(pos[clean]).query(pos[bad], k=40)[1]
    col[bad] = col[clean][near].mean(1)


def palms(m, pos, face, share):
    """Fioletowe i żółte zacieki od mankietu na skórze dłoni."""
    own = np.array(["Hand" in n for n in m.names], float)[m.joints.astype(int)] * m.weights
    hand = (face >= 0) & (own.sum(1) / m.weights.sum(1) > .6)[m.tri].all(1)[face] & (np.abs(pos[..., 0]) > .33) & (pos[..., 1] < .600)
    col = m.tex["color"]
    skin = np.median(col[hand], 0)
    off = np.abs(gaussian_filter(col, (2, 2, 0)) - skin).max(-1)
    cuff = binary_dilation((face >= 0) & (col.max(-1) < 116) & ((col[..., 2] > col[..., 1] + 8) | (col.max(-1) < 84)), iterations=9)
    bad = binary_dilation(hand & (off > 15) & ~cuff, iterations=5) & hand & ~cuff
    fill(m, pos, bad, hand & (off < 9) & ~bad, 40)


# --- Złoto -------------------------------------------------------------------------------------------

GOLD, SHINE = (240, 184, 70), (255, 78, 235)                # kolor i połysk (nic, chropowatość, metal)


def pockets(m, pos, face):
    """Końce klap kieszeni są w oryginale metalowe (resztki nitów) - w cieniu robiły się z nich czarne kropki. Mają być z materiału."""
    surf = m.tex["surface"]
    k = SIZE // surf.shape[0]
    p = pos[::k, ::k]
    area = (face[::k, ::k] >= 0) & (np.abs(p[..., 0]) > .19) & (np.abs(p[..., 0]) < .32) & (p[..., 1] > .58) & (p[..., 1] < .72)
    surf[area] = np.median(surf[area & (surf[..., 2] < 40)], 0)


def buckle(m, pos, face):
    """Klamra paska: owal z beżowej farby staje się złoty, z ciemniejszym rowkiem dookoła."""
    x, y = pos[..., 0] / .072, (pos[..., 1] - .594) / .050
    r = np.hypot(x, y)
    col = m.tex["color"]
    beige = (col[..., 0] > 195) & (col[..., 2] < 165) & (col[..., 0] - col[..., 2] > 50)
    on = (face >= 0) & (pos[..., 2] > .1) & (r < 1.15) & binary_closing(beige, iterations=2)
    k = np.exp(-((r - .74) / .05) ** 2)[on][:, None]
    col[on] = np.array(GOLD) * (1 - k) + np.array([150, 98, 24]) * k
    m.tex["surface"][on] = SHINE
    print("klamra: %d px" % on.sum())


def hits(m, tri, o, d):
    """Pierwsze trafienie promieni w podane trójkąty (albo NaN)."""
    sc = rtcs.EmbreeScene(rtc.EmbreeDevice())
    TriangleMesh(sc, m.pos[tri].astype(np.float32))
    q = sc.run(np.asarray(o, np.float32), np.asarray(d, np.float32), output=1)
    return np.where(q["primID"] >= 0, q["tfar"], np.nan)


def rings(m, pos, face, place):
    """Sygnety: prawy wskazujący i serdeczny, lewy wskazujący. Grubość palca zmierzona promieniami z obu stron."""
    share = np.zeros((len(m.pos), len(m.names)))
    for k in range(4):
        np.add.at(share, (np.arange(len(m.pos)), m.joints[:, k].astype(int)), m.weights[:, k])
    tri = m.tri.copy()
    for side, y, z in ((-1, .478, .094), (-1, .470, .007), (1, .478, .094)):
        o, d = [[side * .6, y, z], [side * .30, y, z]], [[-side, 0, 0], [side, 0, 0]]
        t = hits(m, tri, o, d)
        outer, inner = .6 - t[0], .30 + t[1]
        print("palec: od %.3f do %.3f" % (inner, outer))
        signet(m, pos, face, place, ((side * (outer + inner) / 2, y, z), (-side * .10, -1, 0), (side, 0, 0), .0222, (outer - inner) / 2 + .0005))


def necklace(m, disc, flat):
    """Łańcuch z grubych ogniw od kołnierza po medalion na koszuli. Ogniwo leży na tym, co pod nim, i z tym się rusza."""
    head = [i for i, n in enumerate(m.names) if "Head" in n]
    share = (np.isin(m.joints.astype(int), head) * m.weights).sum(1) / m.weights.sum(1)
    tri = m.tri[(share[m.tri] < .5).all(1)]
    low = .868
    # Przód: na skórze i na koszuli, promieniami z przodu. Wyżej dookoła szyi, pod kołnierzem - promieniami od środka szyi.
    t = np.linspace(0, 1, 120)
    front = np.column_stack([.056 * t ** .80, low + .125 * t ** 1.15, np.full(120, .6)])
    front[:, 2] = gaussian_filter(np.nanmax([.6 - hits(m, tri, front * (s, 1, 1), np.tile([0, 0, -1.0], (120, 1))) for s in (1, -1)], 0), 4) + .0035
    mid = np.array([0, 0, -.045])
    a0 = np.arctan2(front[-1, 0], front[-1, 2] - mid[2])
    ang = np.linspace(a0, a0 + np.radians(32), 160)
    y = front[-1, 1] + (1.085 - front[-1, 1]) * np.linspace(0, 1, 160)
    d = np.column_stack([np.sin(ang), np.zeros(160), np.cos(ang)])
    r = hits(m, tri, mid + np.column_stack([np.zeros(160), y, np.zeros(160)]), d) + .004
    r0 = np.hypot(front[-1, 0], front[-1, 2] - mid[2])
    r = np.where(np.isfinite(r), r, np.nanmedian(r))
    r = gaussian_filter(np.concatenate([np.full(40, r0), r]), 9)[40:]
    k = np.clip(np.arange(160) / 60, 0, 1)
    r = r0 * (1 - k) + np.minimum(r, r0 - .009) * k
    half = np.concatenate([front, mid + np.column_stack([np.zeros(160), y, np.zeros(160)]) + d * r[:, None]])
    line = np.concatenate([half[::-1] * (-1, 1, 1), half[1:]])
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    n = int(round(far[-1] / .0172))
    at = np.column_stack([np.interp(np.linspace(0, far[-1], n), far, line[:, k]) for k in range(3)])
    gold = cell(flat, .5, .5)
    for i in range(n):
        way = at[min(i + 1, n - 1)] - at[max(i - 1, 0)]
        way /= np.linalg.norm(way)
        face_out = np.array([0, .12, 1.0]) - way * (np.array([0, .12, 1.0]) @ way)
        face_out /= np.linalg.norm(face_out)
        side = np.cross(way, face_out)
        a = np.radians(38 if i % 2 else -38)
        u, v = side * np.cos(a) + face_out * np.sin(a), face_out * np.cos(a) - side * np.sin(a)
        p, rows = Part(), []
        for j in range(8):
            b = 2 * np.pi * j / 8
            c = at[i] + way * np.cos(b) * .0122 + u * np.sin(b) * .0088
            r = way * np.cos(b) * .0088 + u * np.sin(b) * .0122
            r /= np.linalg.norm(r)
            rows.append([p.add(c + (r * np.cos(g) + v * np.sin(g)) * .0036, r * np.cos(g) + v * np.sin(g), gold) for g in np.pi * np.arange(4) / 2 + .4])
        for j in range(8):
            for k in range(4):
                p.face(rows[j][k], rows[(j + 1) % 8][k], rows[(j + 1) % 8][(k + 1) % 4], rows[j][(k + 1) % 4])
        glue(m, p, at[i])
    # Medalion: krążek z obwódką i koroną.
    c = np.array([0, low - .047, 0.0])
    c[2] = np.nanmax(.6 - hits(m, tri, [[x, y, .6] for x in (-.03, 0, .03) for y in (c[1] - .03, c[1], c[1] + .03)], np.tile([0, 0, -1.0], (9, 1)))) + .002
    top = hits(m, tri, [[0, c[1] + .035, .6], [0, c[1] - .035, .6]], np.tile([0, 0, -1.0], (2, 1)))
    lean = np.array([0, (top[0] - top[1]) / .07, 1.0])
    lean /= np.linalg.norm(lean)
    up = np.array([0, 1, 0]) - lean * lean[1]
    up /= np.linalg.norm(up)
    right, p, rows = np.cross(up, lean), Part(), []
    for i in range(24):
        b = 2 * np.pi * i / 24
        d, pic = right * np.cos(b) + up * np.sin(b), (.5 + np.cos(b) * .5, .5 - np.sin(b) * .5)
        rows.append([p.add(c + d * .040 - lean * .002, d - lean * .4, gold), p.add(c + d * .042 + lean * .004, d, gold),
                     p.add(c + d * .040 + lean * .0085, d * .5 + lean, gold), p.add(c + d * .034 + lean * .0085, lean - d * .4, gold),
                     p.add(c + d * .0325 + lean * .0062, lean, gold), p.add(c + d * .0325 + lean * .0062, lean, cell(disc, *pic))])
    mid = p.add(c + lean * .0075, lean, cell(disc, .5, .5))
    for i in range(24):
        a, b = rows[i], rows[(i + 1) % 24]
        for k in range(3):
            p.face(a[k], b[k], b[k + 1], a[k + 1])
        p.face(a[3], b[3], b[4], a[4])
        p.face(a[5], b[5], mid)
    glue(m, p, c)
    print("łańcuch: %d ogniw, medalion na z=%.3f" % (n, c[2]))


def paint_gold(m, dial, flat, disc):
    for (x, y, s), rough in ((flat, SHINE), (dial, SHINE)):
        m.tex["color"][y - s:y + s, x - s:x + s] = GOLD
        m.tex["surface"][y - s:y + s, x - s:x + s] = rough
    # Oczko sygnetu: fioletowy kamień w złotej oprawie.
    x, y, s = dial
    yy, xx = np.mgrid[-s:s, -s:s] / (s - 3)
    r = (np.abs(xx) ** 3 + np.abs(yy) ** 3) ** (1 / 3)
    gem = np.array([104, 38, 150]) * (.75 + .5 * np.clip(-(xx + yy) * .6 + .2, -.5, .9))[..., None] + 90 * np.exp(-((xx + .3) ** 2 + (yy + .32) ** 2) / .02)[..., None]
    rim = np.clip((r - .70) / .06, 0, 1)[..., None]
    col = m.tex["color"][y - s:y + s, x - s:x + s]
    col[:] = gem * (1 - rim) + (col * (1 - .4 * np.exp(-((r - .78) / .06) ** 2))[..., None]) * rim
    m.tex["surface"][y - s:y + s, x - s:x + s] = np.array([255, 40, 0]) * (1 - rim) + np.array(SHINE) * rim
    big = 8 * disc[2]
    im = Image.new("RGB", (big, big), GOLD)
    d = ImageDraw.Draw(im)
    q = lambda pts: [(big * a, big * b) for a, b in pts]  # noqa: E731
    d.polygon(q([(.24, .66), (.20, .34), (.36, .50), (.50, .26), (.64, .50), (.80, .34), (.76, .66)]), fill=(132, 82, 18))
    d.rectangle(q([(.24, .70), (.76, .77)]), fill=(132, 82, 18))
    x, y, s = disc
    m.tex["color"][y - s:y + s, x - s:x + s] = np.asarray(im.resize((2 * s, 2 * s), Image.LANCZOS), np.float32)
    m.tex["surface"][y - s:y + s, x - s:x + s] = SHINE


def drop_unused(m):
    """Stare animacje Meshy znikają z pliku razem z danymi."""
    g = m.gltf
    used = {s[k] for a in g["animations"] for s in a["samplers"] for k in ("input", "output")}
    used |= set(m.prim["attributes"].values()) | {m.prim["indices"], g["skins"][0]["inverseBindMatrices"]}
    at = {old: new for new, old in enumerate(sorted(used))}
    g["accessors"] = [g["accessors"][i] for i in sorted(used)]
    for a in g["animations"]:
        for s in a["samplers"]:
            s["input"], s["output"] = at[s["input"]], at[s["output"]]
    g["skins"][0]["inverseBindMatrices"] = at[g["skins"][0]["inverseBindMatrices"]]
    m.prim["attributes"] = {k: at[v] for k, v in m.prim["attributes"].items()}
    m.prim["indices"] = at[m.prim["indices"]]
    g["accessors"][m.prim["attributes"]["JOINTS_0"]]["componentType"] = 5123
    live = sorted({a["bufferView"] for a in g["accessors"]} | {i["bufferView"] for i in g["images"]})
    to = {old: new for new, old in enumerate(live)}
    m.views = [m.views[i] for i in live]
    g["bufferViews"] = [g["bufferViews"][i] for i in live]
    for x in g["accessors"] + g["images"]:
        x["bufferView"] = to[x["bufferView"]]


if __name__ == "__main__":
    main()
