"""Manekin "HIT THE BOSS" z ringu (siłownia): górna połowa Ważniaka z założonymi rękami i wkurzoną miną -> assets/models/zlecenia/zab_szef_gora.glb.

Twarz i garnitur to model postaci (assets/characters/wazniak): brwi w dół do nosa, wąs w podkówkę, a na teksturze czerwień, zmarszczki, śliwa pod okiem
i plaster. Nogi ucięte pod marynarką - stoi w podstawie zab_szef.glb (tools/buildings/gymkit.py: boss_base, malowana paint.py).
    $BPY tools/furniture/boss_dummy.py
"""
import math
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SRC, OUT = ROOT / "assets/characters/wazniak/wazniak.glb", ROOT / "assets/models/zlecenia/zab_szef_gora.glb"
CLIP, FRAME, CUT, SCALE = "Angry_Stomp", 116, .43, .8
CENTER = (.043, .020)                      # środek bioder w tej klatce


def bump(d, s):
    return np.exp(-(d / s) ** 2)


def scowl(p):
    """Mina w pozie spoczynkowej (x w bok, -y w przód, z w górę)."""
    x, y, z = p.T; a = np.abs(x); front = np.clip((-y - .02) / .06, 0, 1)
    t = np.clip((a - .025) / .150, 0, 1); brow = bump(z - 1.487, .042) * front * np.clip((.215 - a) / .04, 0, 1)
    dz = brow * (-.050 * (1 - t) ** 1.2 + .020 * t); dy = -brow * .012 * (1 - .4 * t)
    lip = bump(z - 1.300, .036) * front * np.clip((.17 - a) / .03, 0, 1); dz += lip * (.010 - .040 * np.clip(a / .125, 0, 1) ** 1.6)
    return p + np.stack([-np.sign(x) * brow * .010 * (1 - t), dy, dz], 1)


def texel_map(co, uv, size):
    """Położenie 3D każdego teksela (rasteryzacja trójkątów w UV), z zapasem jednego piksela."""
    P = np.full((size, size, 3), np.nan)
    for c, u in zip(co, uv):
        q = np.stack([u[:, 0] * size, (1 - u[:, 1]) * size], 1) - .5; lo, hi = np.floor(q.min(0) - 1).astype(int), np.ceil(q.max(0) + 1).astype(int); lo, hi = np.clip(lo, 0, size - 1), np.clip(hi, 0, size - 1)
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); (ax, ay), (bx, by), (cx, cy) = q; d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(d) < 1e-9:
            continue
        w0 = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / d; w1 = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / d; w2 = 1 - w0 - w1; m = (w0 > -.12) & (w1 > -.12) & (w2 > -.12)
        P[Y[m], X[m]] = w0[m, None] * c[0] + w1[m, None] * c[1] + w2[m, None] * c[2]
    return P


def makeup(img, P):
    """Farba na teksturze, liczona z położenia w pozie spoczynkowej: gniew, zmarszczki, śliwa, plaster."""
    c = img[..., :3].astype(float); x, y, z = np.nan_to_num(P[..., 0], nan=9), np.nan_to_num(P[..., 1], nan=9), np.nan_to_num(P[..., 2], nan=-9); a = np.abs(x)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]; skin = (np.clip((r - b - 18) / 25, 0, 1) * np.clip((r - 105) / 30, 0, 1) * (z > 1.10) * (y < .30))[..., None]
    mix = lambda base, col, k: base * (1 - k[..., None]) + np.array(col, float) * k[..., None]
    red = np.clip(.30 + .55 * bump(np.hypot(a - .125, (z - 1.335) * 1.2), .075) + .55 * bump(np.hypot(x, z - 1.375), .055) * (y < 0) + .40 * (a > .235) + .25 * np.clip((z - 1.50) / .12, 0, 1), 0, .95)
    hot = c * np.array([1.02, .70, .64]); c = c * (1 - skin * red[..., None]) + hot * skin * red[..., None]
    f = (y < 0) * 1.0; s = skin[..., 0]
    for u, z0, z1, lean in ((.013, 1.475, 1.532, .10), (.028, 1.500, 1.535, .35)):            # pion między brwiami
        k = bump(a - u - (z - z0) * lean, .0032) * np.clip((z - z0) / .012, 0, 1) * np.clip((z1 - z) / .012, 0, 1); c = mix(c, (122, 54, 44), k * .75 * f * s)
    for z0, w in ((1.560, .115), (1.592, .095)):                                             # czoło
        k = bump(z - z0 - .010 * np.cos(x * 34), .0030) * np.clip((w - a) / .03, 0, 1); c = mix(c, (150, 74, 60), k * .55 * f * s)
    e = np.hypot((x - .100) / .082, (z - 1.395) / .062); k = np.clip(1.25 - e, 0, 1) * np.clip((e - .30) / .35, .25, 1); c = mix(c, (92, 52, 110), np.clip(k, 0, .72) * f * s); k = np.exp(-((e - 1.02) / .16) ** 2); c = mix(c, (150, 128, 70), k * .30 * f * s)
    t = math.radians(-28); u, v = (x + .105) * math.cos(t) + (z - 1.600) * math.sin(t), -(x + .105) * math.sin(t) + (z - 1.600) * math.cos(t)                         # plaster na czole
    box = lambda hu, hv, rr: np.hypot(np.maximum(np.abs(u) - hu + rr, 0), np.maximum(np.abs(v) - hv + rr, 0)) - rr
    on = lambda d, soft=.0012: np.clip(.5 - d / soft, 0, 1) * f * (z > 1.4)
    c = mix(c, (112, 60, 44), on(box(.056, .0195, .017)) * .9); c = mix(c, (238, 196, 146), on(box(.053, .0165, .015))); c = mix(c, (250, 226, 190), on(box(.017, .0135, .004)))
    holes = (np.abs((u + .0045) % .009 - .0045) < .0015) & (np.abs((v + .0045) % .009 - .0045) < .0015) & (np.abs(u) > .021) & (np.abs(u) < .047); c = mix(c, (196, 150, 104), holes * on(box(.053, .0165, .015)))
    img = img.copy(); img[..., :3] = np.clip(c, 0, 255); return img


def pixels(im):
    w, h = im.size; q = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(q); return np.flipud(q.reshape(h, w, 4)) * 255


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=str(SRC))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE"); body = next(o for o in bpy.data.objects if o.type == "MESH" and o.parent == arm); me = body.data
    W = np.array(body.matrix_world); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); rest = co @ W[:3, :3].T + W[:3, 3]
    new = scowl(rest); inv = np.linalg.inv(W); me.vertices.foreach_set("co", (new @ inv[:3, :3].T + inv[:3, 3]).ravel()); me.calc_loop_triangles()
    uvl = me.uv_layers.active.data; T = [[(rest[v], uvl[l].uv[:]) for v, l in zip(t.vertices, t.loops)] for t in me.loop_triangles]
    mat = me.materials[0]; bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); tex = bsdf.inputs["Base Color"].links[0].from_node; im = tex.image; px = pixels(im); n = px.shape[0]
    px = makeup(px, texel_map([np.array([q[0] for q in t]) for t in T], [np.array([q[1] for q in t]) for t in T], n)); im.pixels.foreach_set((np.flipud(px) / 255).astype(np.float32).ravel()); im.update(); im.pack()
    for o in bpy.data.images:
        if o != im and o.size[0] > 1024:
            o.scale(1024, 1024); o.pack()
    act = bpy.data.actions[CLIP]; arm.animation_data.action = act
    if act.slots:
        arm.animation_data.action_slot = act.slots[0]
    for t in arm.animation_data.nla_tracks:
        t.mute = True
    bpy.context.scene.frame_set(FRAME); dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg); half = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
    half.transform(ev.matrix_world); ob = bpy.data.objects.new("szef", half); bpy.context.scene.collection.objects.link(ob)
    for o in list(bpy.data.objects):
        if o != ob:
            bpy.data.objects.remove(o)
    ob.vertex_groups.clear(); import bmesh
    b = bmesh.new(); b.from_mesh(half); bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, 0, CUT), plane_no=(0, 0, 1), clear_inner=True); b.to_mesh(half); b.free()
    from mathutils import Matrix
    half.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation((-CENTER[0], -CENTER[1], 0))); mat.name = "szef"
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_animations=False, export_image_format="JPEG", export_jpeg_quality=92, export_yup=True)
    v = np.array([p.co[:] for p in half.vertices]); print("zab_szef_gora:", len(half.polygons), "ścian, od", v.min(0).round(3), "do", v.max(0).round(3), OUT.stat().st_size // 1024, "KB")


main()
