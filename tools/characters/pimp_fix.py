"""Poprawki modelu pimpa po Meshy: naprawiony kręgosłup i ruchy przeniesione z innych postaci.

    python tools/characters/pimp_fix.py <oryginał z Meshy.glb> assets/characters/pimp/pimp.glb

1. Kręgosłup: automatyczny takielunek Meshy postawił dolną kość 32 cm przed brzuchem (dlatego chodził zgarbiony) i pominął
   środkową. Biodra i cały kręgosłup stoją teraz w środku ciała, a tułów jest między nie podzielony od nowa.
2. Ruchy: od mafioza (te same, których używa reszta przechodniów), a dumny krok od karka (Proud_Strut). Przenosi się kierunek każdej
   kości, a nie sam obrót, więc inne proporcje nie przeszkadzają; biodra dostosowują się do długości nóg.
3. Mapa wypukłości bez dużych plam i lżejszy połysk, jak u brygadzisty (brygadzista_fix.py).
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation, Slerp

sys.dont_write_bytecode = True
from brygadzista_fix import details  # noqa: E402
from janusz_fix import SIZE, Model  # noqa: E402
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
    face = bake(m.uv, m.tri, m.pos, SIZE)[1]
    fine = np.clip(details(m.tex["normal"], face >= 0) + .5, 0, 255).astype(np.uint8)
    print("kości %d, klipy %d" % (len(me.names), len(g["animations"])))
    save(m, face, dst, np.asarray(Image.fromarray(fine).resize((SIZE // 2,) * 2, Image.BOX)).astype(np.float32))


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
