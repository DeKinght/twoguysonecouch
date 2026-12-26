"""Kartonowa podobizna influ do studia w Willi Influencerki -> assets/models/zlecenia/zab_karton_influ.glb.

Zdjęcie robi tools/preview/standee_shot.tscn (przezroczyste tło, 1,5 m w pionie), tu powstaje z niego wycięty karton: biała
obwódka, tabliczka na wysokości łydek, brązowe plecy i składana podpórka. Stopy w (0, 0, 0), przód = -Z (jak HouseGuest).
    godot --path . --windowed res://tools/preview/standee_shot.tscn -- /tmp/influ.png influ Talk_with_Left_Hand_on_Hip 1.0
    $BPY tools/furniture/standee.py /tmp/influ.png
"""
import sys
from pathlib import Path

import bpy  # noqa: I001 - bmesh działa dopiero po nim
import bmesh
import matplotlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import binary_dilation, binary_fill_holes, gaussian_filter

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/models/zlecenia/zab_karton_influ.glb"
FONT = str(ROOT / "assets/ui/fonts/hud.ttf")
HIGH, FEET = 1.5, .04                       # jak w standee_shot.gd
THICK, EDGE = .012, .020                    # grubość kartonu i biała obwódka [m]
PINK, INK = (217, 78, 128), (38, 26, 34)


def sign(size):
    """Tabliczka na sznurku: wróci za pięć minut, wisi od marca."""
    w, h = size; k = 2; im = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle((4, 4, w * k - 5, h * k - 5), 34 * k // 2, fill=(255, 253, 250, 255), outline=PINK + (255,), width=11 * k)
    def line(text, y, px, col, weight):
        f = ImageFont.truetype(FONT, px * k)
        try:
            f.set_variation_by_axes([weight])
        except OSError:
            pass
        d.text((w * k / 2, y * k), text, font=f, fill=col, anchor="mm")
    line("BACK IN 5 MIN", h * .31, 82, INK, 800); line("I'M STILL LIVE (I'M NOT)", h * .60, 41, PINK, 800); line("since March", h * .82, 34, (120, 104, 112), 600)
    return im.resize((w, h), Image.LANCZOS).rotate(4.0, Image.BICUBIC, expand=True)


def picture(path):
    img = Image.open(path).convert("RGBA"); W, H = img.size; m = H / HIGH
    card = sign((int(.50 * m), int(.205 * m))); img.alpha_composite(card, (W // 2 - card.width // 2, int(H - (.04 + .33) * m)))
    a = np.asarray(img).astype(float); rgb, al = a[..., :3], a[..., 3:] / 255
    flat = rgb * al + np.array([252, 250, 247.0]) * (1 - al)
    y = np.arange(H)[:, None]; crease = np.exp(-((y - H * .565 - 5 * np.sin(np.arange(W) / 90)) / 2.2) ** 2) - .7 * np.exp(-((y - H * .565 - 5 - 5 * np.sin(np.arange(W) / 90)) / 3.0) ** 2)
    flat = np.clip(flat - crease[..., None] * 34, 0, 255)                # zagięcie od wożenia w bagażniku
    solid = al[..., 0] > .5
    solid[int(H - (FEET + .035) * m):int(H - FEET * m), :] |= binary_fill_holes(solid.any(0))[None, :] & (np.abs(np.arange(W) - W / 2) < .21 * m)[None, :]
    r = int(EDGE * m); yy, xx = np.ogrid[-r:r + 1, -r:r + 1]; small = 4
    mask = binary_fill_holes(binary_dilation(solid[::small, ::small], (xx * xx + yy * yy <= r * r)[::small, ::small])); mask[int((H - (FEET - .002) * m) / small):] = False
    return flat.astype(np.uint8), mask, small, m


def outline(mask, small, m, W, H):
    """Obrys sylwetki [m]: x w prawo zdjęcia, y w górę od stóp."""
    c = plt.contour(gaussian_filter(np.pad(mask, 2).astype(float), 1.6), levels=[.5]); seg = max(c.allsegs[0], key=len) - 2; plt.close()
    p = np.stack([(seg[:, 0] * small - W / 2) / m, (H - seg[:, 1] * small) / m - FEET], 1)[:-1]
    keep = np.zeros(len(p), bool); keep[[0, len(p) // 2]] = True; todo = [(0, len(p) // 2), (len(p) // 2, len(p))]
    while todo:                                                           # Douglas-Peucker, 2 mm
        i, j = todo.pop(); a, b = p[i], p[j % len(p)]; q = p[i + 1:j]
        if len(q) == 0:
            continue
        n = np.array([-(b - a)[1], (b - a)[0]]); n /= max(np.linalg.norm(n), 1e-9); d = np.abs((q - a) @ n); k = int(d.argmax())
        if d[k] > .002:
            keep[i + 1 + k] = True; todo += [(i, i + 1 + k), (i + 1 + k, j)]
    return p[keep]


def material(name, img, rough):
    mat = bpy.data.materials.new(name); mat.use_nodes = True; nt = mat.node_tree; b = nt.nodes["Principled BSDF"]; t = nt.nodes.new("ShaderNodeTexImage"); t.image = img
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = 0; return mat


def main(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rgb, mask, small, m = picture(path); H, W = rgb.shape[:2]; p = outline(mask, small, m, W, H); tmp = Path(path).with_name("karton_przod.jpg"); Image.fromarray(rgb).save(tmp, quality=90)
    me = bpy.data.meshes.new("karton"); bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
    # Blender: z w górę, przód kartonu patrzy w +y (po eksporcie -Z); prawa strona zdjęcia to wtedy -x.
    P = lambda x, z, y: bm.verts.new((-x, y, z))                                                                 # noqa: E731
    f = [P(x, z, THICK / 2) for x, z in p]; b = [P(x, z, -THICK / 2) for x, z in p]
    def face(vs, mat, at):
        q = bm.faces.new(vs); q.material_index = mat
        for l in q.loops:
            l[uv].uv = at(l.vert.co)
        return q
    front = face(f, 0, lambda c: ((-c.x * m + W / 2) / W, ((c.z + FEET) * m) / H)); back = face(b[::-1], 1, lambda c: (c.x * 1.1, c.z * 1.1))
    for i in range(len(p)):
        j = (i + 1) % len(p); face([f[j], f[i], b[i], b[j]], 1, lambda c: (c.x * 1.1 + c.y * 3, c.z * 1.1))
    # podpórka: trójkątne skrzydło z zagiętym paskiem
    s = THICK * .7
    for x in (-.075, .075):
        t = [(x, .74, -THICK / 2), (x, 0, -THICK / 2), (x * 1.5, 0, -.27), (x * 1.5, .03, -.285)]; l = [bm.verts.new((-q[0] - s / 2, q[2], q[1])) for q in t]; r = [bm.verts.new((-q[0] + s / 2, q[2], q[1])) for q in t]
        face(l, 1, lambda c: (c.y * 1.1, c.z * 1.1)); face(r[::-1], 1, lambda c: (c.y * 1.1, c.z * 1.1))
        for i in range(4):
            face([l[(i + 1) % 4], l[i], r[i], r[(i + 1) % 4]], 1, lambda c: (c.x * 1.1, c.z * 1.1))
    bm.normal_update()
    if front.normal.y < 0:
        front.normal_flip(); [q.normal_flip() for q in bm.faces if q is not front]
    bmesh.ops.triangulate(bm, faces=list(bm.faces), ngon_method="EAR_CLIP"); bm.to_mesh(me); ob = bpy.data.objects.new("karton", me); bpy.context.scene.collection.objects.link(ob)
    me.materials.append(material("przod", bpy.data.images.load(str(tmp)), .62)); me.materials.append(material("karton", bpy.data.images.load(str(ROOT / "assets/textures/cardboard.jpg")), .92))
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_image_format="JPEG", export_jpeg_quality=88, export_animations=False)
    print("KARTON", len(p), "punktów obrysu,", len(me.polygons), "trójkątów,", OUT.stat().st_size // 1024, "kB, szer.", round(float(np.ptp(p[:, 0])), 2), "wys.", round(float(p[:, 1].max()), 2))


if __name__ == "__main__":
    main(sys.argv[-1])
