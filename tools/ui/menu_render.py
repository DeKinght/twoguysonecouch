"""Rendery interfejsu (assets/ui/menu/render/*.webp): kartony, podkładka z klipsem, przyciski, przedmioty, notes i kartki szefa.
Blender jako moduł (pip install bpy numpy pillow), Cycles na procesorze:
    python tools/ui/menu_render.py [nazwa ...]          (bez nazw: wszystko)
Wszystko powstaje w podwójnej rozdzielczości (S), a 1 jednostka Blendera = 100 pikseli w interfejsie.
"""
import math
import os
import random
import sys

import bpy
import bmesh  # dopiero po bpy
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT = os.path.join(ROOT, "assets/ui/menu/render")
TMP = os.environ.get("TMPDIR", "/tmp")
S = 2                                   # piksele obrazka na piksel interfejsu
STENCIL = os.path.join(ROOT, "assets/ui/fonts/label.ttf")
INK = (74, 44, 22)


def lin(c):
    """Kolor "#rrggbb" albo 0-255 na liniowy RGBA dla Blendera."""
    if isinstance(c, str):
        c = [int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
    return tuple((v / 255 / 12.92 if v / 255 <= 0.04045 else ((v / 255 + 0.055) / 1.055) ** 2.4) for v in c) + (1.0,)


# --- Scena ----------------------------------------------------------------------------------------

def fresh(samples=96):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "16"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    # Ciepłe niebo nad głową, ciemniej od dołu: tyle wystarczy, żeby metal i taśma miały co odbijać.
    geo, sep, ramp = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    add = nt.nodes.new("ShaderNodeMath")
    add.operation = "MULTIPLY_ADD"
    add.inputs[1].default_value = 0.5
    add.inputs[2].default_value = 0.5
    nt.links.new(geo.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], add.inputs[0])
    nt.links.new(add.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    e = ramp.color_ramp.elements
    e[0].color, e[0].position = lin("#4a3d3a"), 0.30
    e[1].color, e[1].position = lin("#fff1dc"), 0.78
    bg.inputs[1].default_value = 0.75
    return sc


def light(at, size, power, color="#fff0d8", to=(0, 0, 0)):
    l = bpy.data.lights.new("l", "AREA")
    l.size, l.energy, l.color = size, power, lin(color)[:3]
    o = bpy.data.objects.new("l", l)
    bpy.context.scene.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return o


def shoot(w, h, center=(0, 0), view=None, scale=None):
    """Zdjęcie w rzucie prostokątnym: w × h pikseli interfejsu, przód = -Z kamery. Zwraca obraz RGBA."""
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.clip_end = 100
    cam.ortho_scale = scale if scale else max(w, h) / 100
    o = bpy.data.objects.new("c", cam)
    sc.collection.objects.link(o)
    if view is None:
        o.location = (center[0], center[1], 20)
    else:
        d = Vector(view).normalized()
        o.location = Vector(center) + d * 30
        o.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = round(w * S), round(h * S)
    path = os.path.join(TMP, f"menu_{os.getpid()}.png")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    im = Image.open(path)
    im.load()
    a = np.asarray(im).astype(np.float32)
    os.remove(path)
    return Image.fromarray((a / (257.0 if a.max() > 255 else 1.0)).clip(0, 255).astype(np.uint8), "RGBA")


def shadow(im, drop=(3, 9), blur=9, power=0.55, touch=0.5):
    """Miękki cień pod przedmiotem: szeroki od lampy i wąski przy samej krawędzi."""
    a = im.getchannel("A")
    out = Image.new("RGBA", im.size)
    for dx, dy, b, p in ((drop[0], drop[1], blur, power), (1, 2.5, 2.2, touch)):
        s = ImageChops.offset(a, round(dx * S), round(dy * S)).filter(ImageFilter.GaussianBlur(b * S)).point(lambda v: int(v * p))
        layer = Image.new("RGBA", im.size, (22, 12, 8, 255))
        layer.putalpha(s)
        out = Image.alpha_composite(out, layer)
    return Image.alpha_composite(out, im)


def level(im, corner):
    """Wyrównuje jasność płytki w poziomie, żeby kawałki po wycięciu środka pasowały do siebie."""
    a = np.asarray(im).astype(np.float32)
    row = slice(im.height // 2 - 16, im.height // 2 + 16)
    line = a[row, :, :3].mean((0, 2))
    x = np.arange(im.width)
    inside = (x > corner) & (x < im.width - corner)
    fit = np.polyval(np.polyfit(x[inside], line[inside], 3), x.clip(corner, im.width - corner))
    a[..., :3] = (a[..., :3] * (fit.mean() / fit)[None, :, None]).clip(0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def neutral(im, face=246):
    """Odbarwia płytkę i rozjaśnia przód do bieli, żeby gra mogła ją pomalować na dowolny kolor (mnożenie)."""
    a = np.asarray(im).astype(np.float32)
    g = a[..., :3] @ np.array([0.30, 0.55, 0.15], np.float32)
    g *= face / np.median(g[a[..., 3] > 250])
    a[..., :3] = g.clip(0, 255)[..., None]
    return level(Image.fromarray(a.astype(np.uint8), "RGBA"), 60)


def balance(im, target):
    """Balans bieli: najjaśniejsza duża powierzchnia dostaje podany kolor."""
    a = np.asarray(im).astype(np.float32)
    full = a[a[..., 3] > 250][:, :3]
    top = full[full.sum(1) > np.percentile(full.sum(1), 55)]
    a[..., :3] = (a[..., :3] * np.array(target, np.float32) / np.median(top, axis=0)).clip(0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def neutral_tint(im):
    """Sama warstwa do barwienia: odcienie szarości, najjaśniejsze miejsca zostają białe."""
    a = np.asarray(im).astype(np.float32)
    g = a[..., :3].mean(-1)
    g *= 235 / np.percentile(g[a[..., 3] > 200], 80)
    a[..., :3] = g.clip(0, 255)[..., None]
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def store(name, im):
    os.makedirs(OUT, exist_ok=True)
    if name.startswith(("ubior_", "emotka_")):           # zakładki garderoby i koło emotek: bez pustych marginesów
        im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 3 else 0).getbbox())
    im.save(os.path.join(OUT, name + ".webp"), quality=93, method=6, alpha_quality=96)
    print(name, im.size, flush=True)


# --- Klocki ---------------------------------------------------------------------------------------

def mat(name, color="#ffffff", rough=0.5, metal=0.0, coat=0.0, image=None, bump=None, alpha=1.0, spec=0.5):
    """Materiał Principled; image/bump = obrazki PIL rozciągnięte po UV."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Specular IOR Level"].default_value = spec
    b.inputs["Alpha"].default_value = alpha
    if image is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = _image(name, image, "sRGB")
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if image.mode == "RGBA":
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    if bump is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = _image(name + "_b", bump[0], "Non-Color")
        n = nt.nodes.new("ShaderNodeBump")
        n.inputs["Distance"].default_value = bump[1]
        nt.links.new(t.outputs["Color"], n.inputs["Height"])
        nt.links.new(n.outputs["Normal"], b.inputs["Normal"])
    return m


def _image(name, im, space):
    a = np.asarray(im.convert("RGBA").transpose(Image.FLIP_TOP_BOTTOM)).astype(np.float32) / 255
    i = bpy.data.images.new(name, im.width, im.height, alpha=True, float_buffer=False)
    i.colorspace_settings.name = space
    i.pixels.foreach_set(a.ravel())
    i.update()
    return i


def mesh(name, verts, faces, material, smooth=False, uv=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    if uv is not None:
        layer = me.uv_layers.new()
        for l in me.loops:
            layer.data[l.index].uv = uv[l.vertex_index]
    me.materials.append(material)
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def grid(name, w, h, nx, ny, place, material, smooth=True):
    """Siatka w × h (środek w zerze), place(u, v, x, y) -> (x, y, z)."""
    verts, uv = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, v = i / nx, j / ny
            verts.append(place(u, v, (u - 0.5) * w, (v - 0.5) * h))
            uv.append((u, v))
    faces = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
    return mesh(name, verts, faces, material, smooth, uv)


def rounded(w, h, r, n=10):
    out = []
    for cx, cy, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        out += [(cx + r * math.cos(math.radians(a + 90 * k / n)), cy + r * math.sin(math.radians(a + 90 * k / n))) for k in range(n + 1)]
    return out


def slab(name, outline, depth, material, bevel=0.03, z=0.0, segments=4, holes=(), uv_size=None):
    """Płytka z obrysu (z góry na dole osi Z) z zaokrąglonymi krawędziami; górna ścianka ma z = `z`."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    for pts in [outline, *holes]:
        sp = cu.splines.new("POLY")
        sp.points.add(len(pts) - 1)
        for p, c in zip(sp.points, pts):
            p.co = (c[0], c[1], 0, 1)
        sp.use_cyclic_u = True
    cu.extrude = max(depth / 2 - bevel, 0.0001)
    cu.bevel_depth = bevel
    cu.bevel_resolution = segments
    cu.offset = -bevel
    o = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(o)
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    if uv_size:
        layer = me.uv_layers.new() if not me.uv_layers else me.uv_layers[0]
        for l in me.loops:
            v = me.vertices[l.vertex_index].co
            layer.data[l.index].uv = (v.x / uv_size[0] + 0.5, v.y / uv_size[1] + 0.5)
    me.materials.clear()
    me.materials.append(material)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.polygons.foreach_set("material_index", [0] * len(me.polygons))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.set_sharp_from_angle(angle=math.radians(40))
    o.location.z = z - depth / 2
    return o


def lathe(name, profile, material, n=72):
    """Bryła obrotowa wokół osi Z z profilu [(promień, z)]."""
    verts = [(r * math.cos(i * math.tau / n), r * math.sin(i * math.tau / n), z) for r, z in profile for i in range(n)]
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(profile) - 1) for i in range(n)]
    o = mesh(name, verts, faces, material, True)
    o.data.set_sharp_from_angle(angle=math.radians(50))
    return o


# --- Powierzchnie ---------------------------------------------------------------------------------

def noise(rng, w, h, sx, sy):
    """Szum rozmyty osobno w poziomie i pionie, znormalizowany do odchylenia 1."""
    a = rng.standard_normal((h, w)).astype(np.float32)
    for s, axis in ((sx, 1), (sy, 0)):
        if s > 0.3:
            k = np.exp(-0.5 * (np.arange(-int(3 * s) - 1, int(3 * s) + 2) / s) ** 2)
            n = a.shape[axis] + len(k) - 1
            a = np.fft.irfft(np.fft.rfft(a, n, axis) * np.fft.rfft(k, n).reshape((-1, 1) if axis == 0 else (1, -1)), n, axis)
            cut = (len(k) - 1) // 2
            a = a[cut:cut + h, :] if axis == 0 else a[:, cut:cut + w]
    return (a - a.mean()) / (a.std() + 1e-6)


def edge_distance(w, h):
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    return np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y))


def pictogram(d, kind, x, y, s, ink):
    """Znaki z kartonów: strzałki, kieliszek, parasol; (x, y) = środek, s = wysokość."""
    k = s / 100
    q = lambda pts: [(x + px * k, y + py * k) for px, py in pts]
    if kind == "arrows":
        for dx in (-24, 24):
            d.polygon(q([(dx, -44), (dx + 20, -12), (dx + 8, -12), (dx + 8, 30), (dx - 8, 30), (dx - 8, -12), (dx - 20, -12)]), fill=ink)
        d.rectangle(q([(-46, 38), (46, 46)])[0] + q([(-46, 38), (46, 46)])[1], fill=ink)
    elif kind == "glass":
        d.polygon(q([(-26, -46), (26, -46), (22, -10), (8, 6), (5, 8), (5, 34), (22, 40), (22, 46), (-22, 46), (-22, 40), (-5, 34), (-5, 8), (-8, 6), (-22, -10)]), fill=ink)
        d.line(q([(4, -46), (-6, -28), (6, -20), (-2, -4)]), fill=0, width=max(2, round(6 * k)))
    elif kind == "umbrella":
        a, b = q([(-44, -44), (44, 44)])
        d.pieslice((*a, *b), 180, 360, fill=ink)
        for dx in (-29.5, 0, 29.5):
            a, b = q([(dx - 14.8, -10), (dx + 14.8, 10)])
            d.ellipse((*a, *b), fill=0)
        d.line(q([(0, -6), (0, 32)]), fill=ink, width=round(7 * k))
        a, b = q([(-22, 18), (4, 44)])
        d.arc((*a, *b), 0, 180, fill=ink, width=round(7 * k))


def carton_skin(w, h, rng, paint, stamp, sign, stamp_right, torn):
    """Kolor i wypukłości przodu kartonu: włókna, nadruk, farba przetarta na brzegach i zdarty róg z falą pod spodem."""
    W, H = round(w * S), round(h * S)
    x = np.arange(W, dtype=np.float32)[None, :]
    fibre = 0.45 * noise(rng, W, H, 3.2 * S, 0.45 * S) + 0.35 * noise(rng, W, H, 0.5 * S, 2.4 * S) + 0.4 * noise(rng, W, H, 1.1 * S, 1.0 * S)
    blot = noise(rng, W, H, 60 * S, 24 * S)
    grain = noise(rng, W, H, 0.5, 0.5)
    ribs = np.sin(x * math.tau / (4.25 * S)) * np.ones((H, 1), np.float32)
    kraft = np.array([206, 153, 98], np.float32)
    tone = 1 + 0.028 * fibre + 0.028 * blot + 0.02 * grain + 0.012 * ribs
    rgb = kraft * tone[..., None]
    specks = rng.random((H, W))
    rgb[specks > 0.9985] *= 0.72
    rgb[specks < 0.0012] *= 1.16
    d = edge_distance(W, H) / S
    rough = noise(rng, W, H, 5 * S, 3 * S) + 0.6 * noise(rng, W, H, 1.1 * S, 0.8 * S)
    if paint:                                            # farba kryjąca, starta przy krawędziach i w kilku rysach
        c = np.array([int(paint[i:i + 2], 16) for i in (1, 3, 5)], np.float32)
        cover = np.clip((d - 2.6 + 1.5 * rough) / 1.4, 0, 1)
        scuff = noise(rng, W, H, 22 * S, 0.7 * S)
        cover *= np.clip((2.75 - scuff) / 0.35, 0.25, 1)
        k = (cover * 0.93)[..., None]
        rgb = rgb * (1 - k) + c * (1 + 0.022 * fibre + 0.03 * blot + 0.014 * grain + 0.010 * ribs)[..., None] * k
    # Nadruk: tusz siada nierówno i nie dochodzi w dołki.
    mask = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(mask)
    right = W - stamp_right * S
    size = 21 if h > 90 else 17
    font = ImageFont.truetype(STENCIL, size * S)
    if stamp:
        lines = stamp.split("\n")
        tw = max(dr.textlength(l, font=font) for l in lines)
        bh = (len(lines) * (size + 2) + 9) * S
        box = (right - tw - 20 * S, (H - bh) / 2, right, (H + bh) / 2)
        dr.rectangle(box, outline=255, width=round(2.6 * S))
        for i, l in enumerate(lines):
            dr.text(((box[0] + box[2]) / 2, box[1] + (5 + (i + 0.5) * (size + 2)) * S), l, font=font, fill=255, anchor="mm")
        right = box[0] - 16 * S
    if sign:
        pictogram(dr, sign, right - 20 * S, H / 2, (52 if h > 90 else 38) * S, 255)
    m = np.asarray(mask.rotate(rng.uniform(-1.2, 1.2), Image.BICUBIC, center=(W * 0.8, H / 2)), np.float32) / 255
    wear = np.clip(0.86 - 0.17 * np.abs(noise(rng, W, H, 1.0 * S, 0.7 * S)) - 0.16 * np.clip(noise(rng, W, H, 9 * S, 5 * S), 0, 3), 0.12, 0.9)
    k = (m * wear * 0.78)[..., None]
    rgb = rgb * (1 - k) + np.array(INK, np.float32) * k
    height = 0.5 + 0.035 * ribs + 0.03 * fibre + 0.02 * grain
    # Starte, jaśniejsze krawędzie.
    k = np.clip((1.9 - d + 0.8 * rough) / 2.2, 0, 1)[..., None] * 0.45
    rgb = rgb * (1 - k) + np.array([222, 184, 138], np.float32) * k
    # Zdarty wierzch w rogach: widać falę.
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32) / S
    for cx, cy, rx, ry in torn:
        r = np.hypot((xx - cx * w) / rx, (yy - cy * h) / ry) + 0.10 * rough
        inside = np.clip((1 - r) * 9, 0, 1)
        rim = np.clip(1 - np.abs(r - 1.0) * 10, 0, 1)
        wave = 0.5 + 0.5 * np.sin(x * math.tau / (8.5 * S))
        under = np.array([171, 119, 70], np.float32) * (0.72 + 0.42 * wave + 0.03 * fibre)[..., None]
        rgb = rgb * (1 - inside[..., None]) + under * inside[..., None]
        k = rim[..., None] * 0.75
        rgb = rgb * (1 - k) + np.array([231, 200, 160], np.float32) * k
        height = height * (1 - inside) + (0.05 + 0.32 * wave) * inside
    return Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB"), Image.fromarray((height * 255).clip(0, 255).astype(np.uint8), "L")


def tape_skin(w, h, rng, color=(196, 138, 66), alpha=0.66):
    """Taśma pakowa: półprzezroczysta, z pęcherzykami i zębatym końcem u góry i dołu."""
    W, H = round(w * S * 2), round(h * S * 2)
    a = np.full((H, W), alpha, np.float32) + 0.05 * noise(rng, W, H, 6, 40) + 0.03 * noise(rng, W, H, 30, 20)
    d = np.minimum(np.arange(W), W - 1 - np.arange(W))[None, :] / (2 * S)
    a += np.clip(1.2 - d, 0, 1) * 0.15
    rgb = np.ones((H, W, 3), np.float32) * np.array(color, np.float32) * (1 + 0.05 * noise(rng, W, H, 3, 60))[..., None]
    im = Image.fromarray(np.dstack([rgb.clip(0, 255), (a * 255).clip(0, 255)]).astype(np.uint8), "RGBA")
    return im, Image.fromarray((128 + 26 * noise(rng, W, H, 5, 50) + 14 * noise(rng, W, H, 40, 12)).clip(0, 255).astype(np.uint8), "L")


# --- Kartony --------------------------------------------------------------------------------------

EDGE = 13                               # wysokość widocznego spodu z falą
PAD = 30                                # margines na cień
CARTONS = {                             # szerokość, wysokość przodu, farba, nadruk, znak, taśma (od prawej), zdarte rogi
    "graj": (640, 104, "#f3b13c", "LIFT WITH\nHIS BACK", None, 34, [(0.985, 0.0, 34, 22)]),
    "wroc": (640, 104, "#f3b13c", "BACK TO\nLIFTING", None, 34, [(0.0, 1.0, 20, 18)]),
    "dolacz": (590, 66, None, "FRAGILE-ISH", None, 30, []),
    "ustawienia": (560, 66, None, "THIS SIDE\nUP?", "arrows", 40, [(1.0, 1.0, 30, 17)]),
    "lokalnie": (575, 66, None, "BRING YOUR\nOWN BACK", None, 36, [(1.0, 0.0, 24, 16)]),
    "odstaw": (580, 66, None, "HANDLE\nWITH ROPE", None, 32, [(0.0, 0.0, 17, 14)]),
    "firma": (550, 66, None, "START\nOVER", "umbrella", 36, []),
    "do_menu": (560, 66, None, "SENT\nBACK", "glass", 28, [(1.0, 0.0, 26, 17)]),
    "wyjdz": (530, 66, None, "NO\nRETURNS", "umbrella", 34, [(0.0, 1.0, 22, 14)]),
}


def carton(key):
    w, h, paint, stamp, sign, tape, torn = CARTONS[key]
    rng = np.random.default_rng(sum(map(ord, key)) * 7)
    fresh(110)
    W, H, T = w / 100, h / 100, 0.20
    slope = EDGE / 100 / T                                # rzut ukośny: spód widać, choć kamera patrzy na wprost
    skin, bumps = carton_skin(w, h, rng, paint, stamp, sign, tape + 42, torn)
    warp = [rng.uniform(-1, 1) for _ in range(12)]

    def lay(x, y, z):
        """Lekko pofalowany, pognieciony na brzegach karton."""
        u, v = x / W, y / H
        n = lambda a, b, c: math.sin(u * a + b) * c
        y += n(5.1, warp[0] * 3, 0.006) + n(17, warp[1] * 3, 0.0035) + n(41, warp[2] * 3, 0.0016)
        x += (math.sin(v * 7 + warp[3] * 3) * 0.005 + math.sin(v * 19 + warp[4] * 3) * 0.003) * (abs(u) * 2) ** 4
        for sx, sy, k in ((-1, 1, 0), (1, 1, 1), (-1, -1, 2), (1, -1, 3)):      # obite rogi
            d = math.hypot(x - sx * W / 2, y - sy * H / 2)
            f = max(0.0, 1 - d / (0.10 + 0.05 * abs(warp[5 + k])))
            x -= sx * 0.020 * f * f
            y -= sy * 0.020 * f * f
            z -= 0.03 * f * f
        z += 0.02 * math.sin(u * 4 + warp[9]) + 0.008 * math.sin(u * 23 + v * 5 + warp[10] * 3)
        return x, y, z

    def back(p):
        x, y, z = p
        return x, y + min(z, 0) * slope, z

    front = mat("przod", rough=0.86, spec=0.25, image=skin, bump=(bumps, 0.035))
    grid("przod", W, H, 220, 44, lambda u, v, x, y: back(lay(x, y, 0)), front)
    side = mat("tektura", "#c08d5a", 0.92, spec=0.15)
    core = mat("fala", "#d6a470", 0.95, spec=0.1)
    n = 460
    paper = 0.022
    for z0, z1 in ((0, -paper), (-T + paper, -T)):        # dwie okładziny od spodu
        v0 = [back(lay((i / n - 0.5) * W, -H / 2, z0)) for i in range(n + 1)]
        v1 = [back(lay((i / n - 0.5) * W, -H / 2, z1)) for i in range(n + 1)]
        mesh("okladzina", v0 + v1, [(i, n + 1 + i, n + 2 + i, i + 1) for i in range(n)], side, True)
    m = 1500
    a, b = [], []
    for i in range(m + 1):                                # fala: wstęga między okładzinami
        x = (i / m - 0.5) * W * 0.998
        q = x * math.tau / 0.105
        z = -T / 2 + (T / 2 - paper) * math.sin(q) * 0.98
        nx, nz = 1.0, (T / 2 - paper) * math.cos(q) * math.tau / 0.105
        L = math.hypot(nx, nz)
        ox, oz = -nz / L * 0.010, nx / L * 0.010
        for lst, s in ((a, 1), (b, -1)):
            px, py, pz = lay(x + ox * s, -H / 2 + 0.004, 0)
            lst.append(back((px, py, pz + z + oz * s)))
    mesh("fala", a + b, [(i, m + 1 + i, m + 2 + i, i + 1) for i in range(m)], core, True)
    deep = mat("glab", "#6b4526", 1.0, spec=0.0)          # cień w kanałach fali
    v0 = [back(lay((i / 60 - 0.5) * W, -H / 2 + 0.03, -0.01)) for i in range(61)]
    v1 = [back(lay((i / 60 - 0.5) * W, -H / 2 + 0.03, -T + 0.01)) for i in range(61)]
    mesh("glab", v0 + v1, [(i, 61 + i, 62 + i, i + 1) for i in range(60)], deep)
    for s in (-1, 1):                                     # boki, ledwo widoczne
        v = [back(lay(s * W / 2, y, z)) for z in (0, -T) for y in (-H / 2, 0, H / 2)]
        mesh("bok", v, [(0, 1, 4, 3), (1, 2, 5, 4)], side)
    # Taśma przez cały przód i na spód.
    tw = 0.30
    tx = W / 2 - tape / 100 - tw / 2
    tim, tb = tape_skin(30, h + 40, rng)
    tm = mat("tasma", rough=0.30, coat=0.9, image=tim, bump=(tb, 0.012), spec=0.6)
    drop = 0.95 * T
    L = H + drop

    def tape_at(u, v, x, y):
        s = v * L                                         # 0 = koniec na spodzie
        px = tx + x + 0.012 * math.sin(v * 3 + warp[11])
        if s < drop:
            p = lay(px, -H / 2, 0)
            return back((p[0], p[1] - 0.003, p[2] - (drop - s)))
        p = lay(px, -H / 2 + s - drop, 0)
        return back((p[0], p[1], p[2] + 0.004 + 0.0025 * math.sin(v * 60 + u * 9 + warp[3])))
    grid("tasma", tw, 1, 10, 160, tape_at, tm)
    light((-3.2, 4.2, 5.0), 3.0, 400, to=(-0.4, 0, 0))
    light((W / 2 + 2, -1.5, 4), 4.0, 45, "#ffd9a8")
    light((0.5, -4, 2.0), 3.0, 80, "#ffcf9c", to=(0, -H / 2, 0))
    im = shoot(w + PAD * 2, h + EDGE + PAD * 2, (0, -EDGE / 200))
    store("karton_" + key, shadow(im))


# --- Podkładka, klips, etykiety, klawisz ----------------------------------------------------------

def studio(w=4.0, h=3.0, key=1.0, far=1.0):
    light((-w * 0.8 * far, h * 1.1 * far, 6.0 * far), 3.2 * far, 520 * key * max(w, h) / 6 * far * far, to=(0, 0, 0))
    light((w * 0.9, -h * 0.6, 5.0), 4.0, 120 * key * max(w, h) / 6, "#ffdcb0")


def oblique(objs, depth, edge):
    """Ścina bryły tak, że przy zdjęciu na wprost widać ich dolny bok (edge pikseli przy grubości depth)."""
    k = edge / 100 / depth
    for o in objs:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix()
        for v in o.data.vertices:
            v.co.y += min(v.co.z, 0) * k


def paper_skin(w, h, rng, color, strength=1.0):
    W, H = round(w * S), round(h * S)
    t = 1 + strength * (0.008 * noise(rng, W, H, 0.8 * S, 0.5 * S) + 0.005 * noise(rng, W, H, 50 * S, 40 * S) + 0.008 * noise(rng, W, H, 0.4, 0.4))
    rgb = np.array(color, np.float32) * t[..., None]
    m = rng.random((H, W))
    rgb[m > 0.9993] *= 0.86
    bump = 0.5 + 0.05 * noise(rng, W, H, 0.6 * S, 0.5 * S)
    return Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB"), Image.fromarray((bump * 255).clip(0, 255).astype(np.uint8), "L")


BOARD = (700, 600)


def clipboard():
    """Tło do rozciągania: płyta pilśniowa, dwie kartki i odwinięty róg. Narożniki mają 90 pikseli."""
    w, h = BOARD
    rng = np.random.default_rng(5)
    fresh(110)
    W, H = w / 100, h / 100
    pw, ph = round(w * S), round(h * S)
    tone = 1 + 0.05 * noise(rng, pw, ph, 2.2 * S, 1.6 * S) + 0.05 * noise(rng, pw, ph, 0.6, 0.6) + 0.03 * noise(rng, pw, ph, 40 * S, 30 * S)
    rgb = np.array([139, 86, 48], np.float32) * tone[..., None]
    for _ in range(5200):                                 # wióry
        x, y, a, l = rng.integers(0, pw), rng.integers(0, ph), rng.uniform(0, math.pi), rng.uniform(2, 9) * S
        t = np.linspace(0, 1, int(l))
        ix, iy = (x + np.cos(a) * l * t).astype(int) % pw, (y + np.sin(a) * l * t).astype(int) % ph
        rgb[iy, ix] = rgb[iy, ix] * 0.6 + rgb[iy, ix] * rng.choice((0.72, 1.28)) * 0.4
    board = mat("plyta", rough=0.55, coat=0.25, image=Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB"))
    b = slab("plyta", rounded(W, H, 0.24), 0.12, board, 0.035, uv_size=(W, H))
    bpy.context.view_layer.update()
    b.data.transform(b.matrix_world)
    b.matrix_world = Matrix()
    for v in b.data.vertices:
        v.co.y += v.co.z * 0.75
    x0, x1, y0, y1 = -W / 2 + 0.15, W / 2 - 0.15, -H / 2 + 0.15, H / 2 - 0.34
    pwid, phei = x1 - x0, y1 - y0
    for k, (color, turn, lift) in enumerate((((236, 222, 192), -0.0052, 0.010), ((251, 242, 221), 0.0, 0.022))):
        skin, bump = paper_skin(pwid * 100, phei * 100, rng, color)
        m = mat("papier%d" % k, rough=0.9, spec=0.2, image=skin, bump=(bump, 0.006))

        def place(u, v, x, y, lift=lift, turn=turn, k=k):
            z = lift + 0.004 * math.sin(u * 5 + k) * math.sin(v * 4)
            if k == 1:                                    # prawy dolny róg odwija się do góry
                d = ((u * pwid - (pwid - 0.62)) + ((0.62) - v * phei)) / math.sqrt(2) - 0.30 * math.sqrt(2) / 2 * 0.9
                if d > 0:
                    r = 0.26
                    ang = min(d / r, 1.75)
                    back = (d - r * math.sin(ang)) / math.sqrt(2)
                    x -= back
                    y += back
                    z += r * (1 - math.cos(ang))
            c, s_ = math.cos(turn), math.sin(turn)
            cx, cy = (x0 + x1) / 2 + (0.045 if k == 0 else 0), (y0 + y1) / 2 - (0.03 if k == 0 else 0)
            return cx + x * c - y * s_, cy + x * s_ + y * c, z
        grid("papier%d" % k, pwid, phei, 260, 230, place, m)
    studio(W * 0.55, H * 0.75, 1.0, far=2.4)
    store("podkladka", shadow(balance(shoot(w + PAD * 2, h + PAD * 2 + 10, (0, -0.05)), (251, 243, 222)), blur=11, power=0.6))


def steel(color="#e6eaf0", rough=0.24):
    return mat("stal", color, rough, 1.0)


def clip():
    fresh(160)
    m, dark = steel(), mat("ciemne", "#2a2320", 0.6)
    slab("szczeka", rounded(2.24, 0.34, 0.09), 0.10, m, 0.04, z=0.16)
    slab("rowek", rounded(1.96, 0.035, 0.017), 0.02, steel("#8b919c", 0.35), 0.004, z=0.166).location.y = -0.085
    tube = lathe("rurka", [(0.0, -0.62), (0.075, -0.62), (0.085, -0.60), (0.085, 0.60), (0.075, 0.62), (0.0, 0.62)], m)
    tube.rotation_euler = (0, math.pi / 2, 0)
    tube.location = (0, 0.20, 0.12)
    hole = [(0.105 * math.cos(-i * math.tau / 40), 0.30 + 0.105 * math.sin(-i * math.tau / 40)) for i in range(40)]
    lever = [(-0.44, 0.0), (0.44, 0.0), (0.42, 0.10)] + [(0.40 * math.cos(math.radians(a)) * 1.0, 0.30 + 0.24 * math.sin(math.radians(a))) for a in range(0, 181, 9)] + [(-0.42, 0.10)]
    o = slab("dzwignia", lever, 0.07, m, 0.028, z=0.20, holes=[hole])
    o.location.y = 0.09
    o.rotation_euler = (math.radians(-9), 0, 0)
    ring = lathe("oczko", [(0.105, 0.0), (0.135, 0.0), (0.142, 0.018), (0.125, 0.030), (0.105, 0.022)], m)
    ring.location = (0, 0.39, 0.19)
    for x in (-0.90, 0.90):
        r = lathe("nit", [(0.0, 0.055), (0.03, 0.052), (0.055, 0.038), (0.068, 0.012), (0.070, 0.0)], steel("#dfe3ea", 0.2))
        r.location = (x, 0.025, 0.158)
    light((-2.4, 3.0, 4.0), 2.6, 260, "#fff6ea")
    light((2.6, 1.0, 3.0), 1.6, 70, "#e8f0ff")
    light((0, -3.0, 2.0), 3.0, 26, "#ffcf9c")
    store("klips", shadow(shoot(260, 120, (0, 0.18), scale=2.6), drop=(2, 6), blur=6, power=0.6))


def label(name, w, h, edge, radius, rough, coat, tex, bevel=0.022):
    """Neutralna (biała) płytka do rozciągania i barwienia: przyciski, karty, klawisze."""
    fresh(120)
    rng = np.random.default_rng(8)
    skin, bump = paper_skin(w, h, rng, (246, 244, 240), tex)
    m = mat(name, rough=rough, coat=coat, spec=0.4, image=skin, bump=(bump, 0.004 * tex) if tex else None)
    depth = 0.10
    o = slab(name, rounded(w / 100, h / 100, radius / 100), depth, m, bevel, uv_size=(w / 100, h / 100))
    bpy.context.view_layer.update()
    oblique([o], depth, edge)
    return o


def button():
    label("etykieta", 240, 64, 6, 10, 0.62, 0.15, 1.0)
    studio(2.4, 1.6, 1.25)
    store("etykieta", shadow(neutral(shoot(240 + 32, 64 + 6 + 32, (0, -0.03))), drop=(1, 4), blur=4, power=0.42, touch=0.5))


def card():
    label("karta", 300, 130, 3, 9, 0.85, 0.0, 1.4, 0.012)
    studio(3.0, 2.0, 1.25)
    store("karta", shadow(neutral(shoot(300 + 32, 130 + 3 + 32, (0, -0.015)), 250), drop=(1, 4), blur=5, power=0.38, touch=0.42))


def key():
    label("klawisz", 120, 46, 9, 9, 0.38, 0.35, 0.0, 0.045)
    top = slab("wierzch", rounded(1.04, 0.34, 0.07), 0.03, bpy.data.materials["klawisz"], 0.014, z=0.012)
    top.location.y = 0.015
    studio(2.0, 1.4, 1.15)
    store("klawisz", shadow(neutral(shoot(120 + 32, 46 + 9 + 32, (0, -0.045)), 250), drop=(1, 3), blur=3.5, power=0.45, touch=0.5))


def badge():
    """Plastikowy identyfikator z otworem na smycz."""
    fresh(130)
    w, h = 214, 262
    skin, _ = paper_skin(w, h, np.random.default_rng(3), (248, 246, 241), 0.7)
    m = mat("plastik", rough=0.28, coat=0.5, image=skin)
    slot = [(-x, 1.12 + y) for x, y in rounded(0.52, 0.12, 0.06)]
    o = slab("karta", rounded(w / 100, h / 100, 0.14), 0.07, m, 0.022, uv_size=(w / 100, h / 100), holes=[slot])
    bpy.context.view_layer.update()
    oblique([o], 0.07, 5)
    studio(2.6, 2.8, 1.35)
    store("identyfikator", shadow(neutral(shoot(w + 32, h + 5 + 32, (0, -0.025)), 250), drop=(1, 5), blur=6, power=0.42))


def plate():
    """Pusta tablica rejestracyjna: tłoczony rant, niebieski pasek z gwiazdkami i dwie śruby."""
    fresh(130)
    w, h = 176, 56
    white, blue = mat("biel", "#f4f3ee", 0.35, coat=0.4), mat("blekit", "#173a94", 0.35, coat=0.4)
    slab("blacha", rounded(w / 100, h / 100, 0.08), 0.05, white, 0.016)
    rim = slab("rant", rounded(w / 100 - 0.05, h / 100 - 0.05, 0.06), 0.03, mat("czern", "#26211f", 0.4), 0.010, z=0.012, holes=[rounded(w / 100 - 0.10, h / 100 - 0.10, 0.045)[::-1]])
    strip = [p for p in rounded(0.30, h / 100 - 0.12, 0.035)]
    s = slab("pasek", strip, 0.012, blue, 0.004, z=0.004)
    s.location.x = -w / 200 + 0.21
    star = mat("gwiazdki", "#ffd04a", 0.4)
    for i in range(12):
        a = i * math.tau / 12
        d = slab("g", [(0.013 * math.cos(k * math.tau / 10) * (1 if k % 2 == 0 else 0.45), 0.013 * math.sin(k * math.tau / 10) * (1 if k % 2 == 0 else 0.45)) for k in range(10)], 0.004, star, 0.0008, z=0.012, segments=1)
        d.location.x, d.location.y = -w / 200 + 0.21 + 0.078 * math.cos(a), 0.085 + 0.078 * math.sin(a)
    studio(2.0, 1.4, 1.2)
    store("tablica", shadow(balance(shoot(w + 24, h + 24, (0, 0)), (247, 246, 240)), drop=(1, 3), blur=3, power=0.45))


# --- Przedmioty -----------------------------------------------------------------------------------

VIEW = (-0.42, -1.0, 0.34)


def item(name, build, size=150, view=VIEW, zoom=1.12, key=1.0, cast=True, neutral=False):
    """Przedmiot w lekkim skosie, wykadrowany do kwadratu."""
    sc = fresh(140)
    nt = sc.world.node_tree
    sep = next(n for n in nt.nodes if n.type == "SEPXYZ")
    add = next(n for n in nt.nodes if n.type == "MATH")
    nt.links.new(sep.outputs["Z"], add.inputs[0])         # tu góra to Z
    build()
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(v) for o in sc.objects if o.type == "MESH" for v in o.bound_box]
    d = Vector(view).normalized()
    q = (-d).to_track_quat("-Z", "Y")
    right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
    us, vs = [p @ right for p in pts], [p @ up for p in pts]
    mid = right * (min(us) + max(us)) / 2 + up * (min(vs) + max(vs)) / 2
    span = max(max(us) - min(us), max(vs) - min(vs)) * zoom
    r = span
    light(mid + Vector((-1.5, -2.0, 2.4)) * r, 1.6 * r, 165 * r * r * key, to=mid)
    light(mid + Vector((2.2, -1.2, 0.6)) * r, 1.6 * r, 34 * r * r * key, "#ffd6a6", to=mid)
    light(mid + Vector((0.6, 2.0, 1.8)) * r, 1.0 * r, 90 * r * r * key, "#cfe0ff", to=mid)
    im = shoot(size, size, mid, view, span)
    if neutral:
        im = neutral_tint(im)
    store(name, shadow(im, drop=(2, 5), blur=5, power=0.5, touch=0.35) if cast else neutral_tint(im))


def puff(name, size, at, material, bevel=0.3, bulge=0.0, turn=(0, 0, 0)):
    """Miękka poducha: kostka z dużym zaokrągleniem."""
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    b = o.modifiers.new("b", "BEVEL")
    b.width = min(size) * bevel
    b.segments = 6
    s = o.modifiers.new("s", "SUBSURF")
    s.levels = s.render_levels = 2
    if bulge:
        c = o.modifiers.new("c", "CAST")
        c.factor = bulge
    o.location = at
    o.rotation_euler = turn
    o.data.materials.append(material)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    return o


def rod(a, b, r, material, n=32):
    a, b = Vector(a), Vector(b)
    o = lathe("pret", [(0, 0), (r * 0.8, 0), (r, r * 0.25), (r, (b - a).length - r * 0.25), (r * 0.8, (b - a).length), (0, (b - a).length)], material, n)
    o.location = a
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return o


def couch():
    """Kanapa z obrazka w tle: pomarańczowa, pikowana, z wałkami na bokach."""
    skin = mat("skora", "#e58a24", 0.48, coat=0.12)
    dark = mat("spod", "#b96515", 0.55)
    wood = mat("drewno", "#5a351c", 0.45, coat=0.3)
    puff("korpus", (2.2, 0.92, 0.36), (0, 0, 0.36), dark, 0.25)
    for x in (-0.50, 0.50):
        puff("siedzisko", (1.0, 0.86, 0.30), (x, -0.10, 0.64), skin, 0.42)
        puff("oparcie", (1.02, 0.34, 0.86), (x, 0.36, 1.02), skin, 0.42, turn=(math.radians(-9), 0, 0))
        for bx, bz in ((-0.22, 1.18), (0.22, 1.18), (0.0, 0.98)):
            g = lathe("guzik", [(0, 0.03), (0.025, 0.027), (0.042, 0.012), (0.046, 0)], dark, 24)
            g.location = (x + bx, 0.36 - 0.195 + (bz - 1.02) * 0.158, bz)
            g.rotation_euler = (math.radians(90 - 9), 0, 0)
    for x in (-1.16, 1.16):
        puff("bok", (0.30, 0.98, 0.62), (x, -0.02, 0.56), skin, 0.4)
        o = lathe("walek", [(0, 0), (0.12, 0), (0.185, 0.035), (0.20, 0.09), (0.20, 0.93), (0.185, 0.985), (0.12, 1.02), (0, 1.02)], skin)
        o.location = (x, 0.49, 0.90)
        o.rotation_euler = (math.radians(90), 0, 0)
        g = lathe("guzik", [(0, 0.03), (0.045, 0.02), (0.06, 0)], dark, 24)
        g.location = (x, -0.53, 0.90)
        g.rotation_euler = (math.radians(90), 0, 0)
        for y in (-0.36, 0.36):
            rod((x * 0.92, y, 0.0), (x * 0.92, y, 0.22), 0.07, wood)


def glb(path, scale=1.0, turn=(0, 0, 0), at=(0, 0, 0), recolor=None):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, path))
    new = [o for o in bpy.context.scene.objects if o not in before]
    if recolor:
        for o in new:
            for ms in o.material_slots if o.type == "MESH" else []:
                for n in ms.material.node_tree.nodes:
                    if n.type == "TEX_IMAGE":
                        i = n.image
                        a = np.empty(len(i.pixels), np.float32)
                        i.pixels.foreach_get(a)
                        a = a.reshape(-1, 4)
                        i.pixels.foreach_set(recolor(a).ravel())
                        i.update()
    pivot = bpy.data.objects.new("os", None)
    bpy.context.scene.collection.objects.link(pivot)
    for o in new:
        if o.parent is None:
            o.parent = pivot
    pivot.scale = (scale,) * 3
    pivot.rotation_euler = turn
    pivot.location = at
    return new


def phone():
    """Czerwona słuchawka z telefonu tarczowego, z kręconym kablem."""
    red, dark = mat("bakelit", "#cf2f27", 0.25, coat=0.8), mat("czern", "#2a2223", 0.35, coat=0.5)
    # Rączka: łuk o owalnym przekroju, zakończony dwiema muszlami.
    n, k = 60, 28
    verts, faces = [], []
    for i in range(n + 1):
        t = i / n
        a = math.radians(205 + 130 * t)
        c = Vector((1.02 * math.cos(a), 0, 1.18 * math.sin(a) + 1.9))
        tang = Vector((-1.02 * math.sin(a), 0, 1.18 * math.cos(a))).normalized()
        nor = Vector((tang.z, 0, -tang.x))
        fat = 0.15 + 0.05 * (2 * t - 1) ** 2
        for j in range(k):
            b = j * math.tau / k
            verts.append(c + nor * math.cos(b) * fat * 0.85 + Vector((0, 1, 0)) * math.sin(b) * fat * 1.15)
    faces = [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n) for j in range(k)]
    o = [mesh("raczka", verts, faces, red, True)]
    for s in (-1, 1):
        a = math.radians(270 + 65 * s)
        c = Vector((1.02 * math.cos(a), 0, 1.18 * math.sin(a) + 1.9))
        cup = lathe("muszla", [(0, 0.20), (0.16, 0.20), (0.30, 0.13), (0.36, 0.0), (0.38, -0.12), (0.36, -0.18), (0.30, -0.20)], red)
        mic = lathe("sitko", [(0.31, -0.185), (0.27, -0.215), (0, -0.225)], dark)
        for p in (cup, mic):
            p.location = c + Vector((s * 0.02, 0, 0.10))
            p.rotation_euler = (0, math.radians(180 + 16 * s), 0)
            o.append(p)
    turn = Matrix.Rotation(math.radians(-38), 4, "Y") @ Matrix.Rotation(math.radians(16), 4, "Z")
    for p in o:
        p.matrix_world = turn @ (Matrix.Translation(p.location) @ p.rotation_euler.to_matrix().to_4x4())


def gear():
    """Zębatka i klucz płaski."""
    m, w = mat("zeliwo", "#aab2bd", 0.34, 0.9), mat("klucz", "#e07a1f", 0.32, coat=0.6)
    out = []
    for i in range(9):
        a = i * math.tau / 9
        for da, r in ((-0.215, 0.80), (-0.135, 1.04), (0.135, 1.04), (0.215, 0.80)):
            out.append((r * math.cos(a + da), r * math.sin(a + da)))
    hole = [(0.30 * math.cos(-i * math.tau / 48), 0.30 * math.sin(-i * math.tau / 48)) for i in range(48)]
    parts = [slab("kolo", out, 0.36, m, 0.05, holes=[hole])]
    parts.append(lathe("piasta", [(0.32, 0.0), (0.32, 0.05), (0.36, 0.08), (0.50, 0.08), (0.54, 0.05), (0.54, 0.0)], m))
    head = [(0.30 * math.cos(math.radians(a)), 0.30 * math.sin(math.radians(a))) for a in range(130, 411, 10)]
    jaw = [(0.30 * math.cos(math.radians(50)), 0.30 * math.sin(math.radians(50))), (0.12, 0.02), (-0.12, 0.02), (0.30 * math.cos(math.radians(130)), 0.30 * math.sin(math.radians(130)))]
    bodyw = [slab("szczeki", [p for p in head] + jaw[1:3], 0.20, w, 0.045), slab("trzon", rounded(0.26, 1.75, 0.10), 0.16, w, 0.05)]
    bodyw[1].location = (0, -0.95, -0.10)
    ring = lathe("oczko", [(0.12, -0.10), (0.12, 0.10), (0.15, 0.13), (0.25, 0.13), (0.29, 0.09), (0.29, -0.09), (0.25, -0.12), (0.15, -0.12)], w)
    ring.location = (0, -1.85, -0.02)
    bodyw.append(ring)
    bpy.context.view_layer.update()
    tilt = Matrix.Rotation(math.radians(90), 4, "X")
    for p in parts:
        p.matrix_world = tilt @ Matrix.Translation((-0.12, 0.12, 0)) @ p.matrix_world
    for p in bodyw:
        p.matrix_world = tilt @ Matrix.Translation((0.40, 0.42, 0.42)) @ Matrix.Rotation(math.radians(38), 4, "Z") @ Matrix.Scale(0.98, 4) @ p.matrix_world


def door():
    """Uchylone drzwi wyjściowe w futrynie, zza których leci światło."""
    frame, leaf, gold = mat("futryna", "#efe2c6", 0.5), mat("skrzydlo", "#a8452c", 0.42, coat=0.35), mat("mosiadz", "#e0a93a", 0.25, 1.0)
    glow = bpy.data.materials.new("swiatlo")
    glow.use_nodes = True
    b = glow.node_tree.nodes["Principled BSDF"]
    b.inputs["Emission Color"].default_value = lin("#ffd98a")
    b.inputs["Emission Strength"].default_value = 1.15
    b.inputs["Base Color"].default_value = lin("#ffd98a")
    puff("tyl", (1.12, 0.02, 2.1), (0, 0.12, 1.05), glow, 0.1)
    for x in (-0.66, 0.66):
        puff("slupek", (0.20, 0.34, 2.32), (x, 0, 1.16), frame, 0.12)
    puff("nadproze", (1.52, 0.34, 0.20), (0, 0, 2.26), frame, 0.12)
    puff("prog", (1.6, 0.42, 0.08), (0, -0.04, 0.02), mat("prog", "#6b4a32", 0.5), 0.2)
    parts = [puff("skrzydlo", (1.10, 0.09, 2.08), (0.55, 0, 1.08), leaf, 0.12)]
    for z, h in ((0.58, 0.66), (1.52, 0.86)):
        for x in (0.31, 0.79):
            parts.append(puff("plycina", (0.36, 0.05, h), (x, -0.045, z), leaf, 0.45))
    parts.append(lathe("galka", [(0, 0.13), (0.05, 0.125), (0.082, 0.09), (0.075, 0.05), (0.035, 0.03), (0.035, 0.0), (0.075, 0.0)], gold))
    parts[-1].location = (0.98, -0.05, 1.04)
    parts[-1].rotation_euler = (math.radians(90), 0, 0)
    bpy.context.view_layer.update()
    swing = Matrix.Translation((-0.55, -0.10, 0)) @ Matrix.Rotation(math.radians(-38), 4, "Z")
    for p in parts:
        p.matrix_world = swing @ p.matrix_world


def lifebuoy():
    white, red, rope = mat("biel", "#f6efe0", 0.42, coat=0.3), mat("czerwien", "#d6382b", 0.40, coat=0.4), mat("lina", "#d9b67a", 0.85)

    def ring(a0, a1, R, r, material, n=48):
        k = 28
        verts = [((R + r * math.cos(b)) * math.cos(a), -r * 0.88 * math.sin(b), (R + r * math.cos(b)) * math.sin(a))
                 for a in (a0 + (a1 - a0) * i / n for i in range(n + 1)) for b in (j * math.tau / k for j in range(k))]
        return mesh("kolo", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n) for j in range(k)], material, True)
    ring(0, math.tau, 1.0, 0.36, white, 160)
    for q in range(4):
        c = math.pi / 4 + q * math.pi / 2
        ring(c - 0.27, c + 0.27, 1.0, 0.375, red)
        for e in (c - 0.25, c + 0.25):
            ring(e - 0.022, e + 0.022, 1.0, 0.395, rope, 6)
        # luźna linka między opaskami
        verts, k = [], 10
        for i in range(41):
            t = i / 40
            a = c + 0.27 + (math.pi / 2 - 0.54) * t
            R = 1.40 + 0.17 * math.sin(math.pi * t) + 0.012 * math.sin(t * 90)
            verts += [((R + 0.034 * math.cos(b)) * math.cos(a), 0.034 * math.sin(b), (R + 0.034 * math.cos(b)) * math.sin(a)) for b in (j * math.tau / k for j in range(k))]
        mesh("linka", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(40) for j in range(k)], rope, True)


def house():
    def roof(a):                                          # zielony dach z zestawu Kenneya na ceglasty
        green = (a[:, 1] > a[:, 0] * 1.25) & (a[:, 1] > a[:, 2] * 1.1)
        v = a[green, 1]
        a[green, 0], a[green, 1], a[green, 2] = v * 1.12, v * 0.42, v * 0.27
        return a.clip(0, 1)
    glb("assets/models/suburban/building-type-a.glb", recolor=roof)


def new_plate():
    """Nowa tablica rejestracyjna, prosto z urzędu."""
    white, black, blue = mat("biel", "#f7f6f1", 0.3, coat=0.5), mat("czern", "#231d1b", 0.4), mat("blekit", "#2453b0", 0.35, coat=0.4)
    o = [slab("blacha", rounded(2.5, 1.0, 0.14), 0.08, white, 0.03),
         slab("rant", rounded(2.40, 0.90, 0.10), 0.05, black, 0.015, z=0.025, holes=[rounded(2.30, 0.80, 0.07)[::-1]]),
         slab("pasek", rounded(0.36, 0.78, 0.05), 0.03, blue, 0.008, z=0.015)]
    o[2].location.x = -0.96
    cu = bpy.data.curves.new("napis", "FONT")
    cu.body = "NEW 1"
    cu.font = bpy.data.fonts.load(os.path.join(ROOT, "assets/ui/fonts/hud.ttf"))
    cu.size = 0.80
    cu.extrude, cu.bevel_depth, cu.offset = 0.02, 0.012, 0.022
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    t = bpy.data.objects.new("napis", cu)
    bpy.context.scene.collection.objects.link(t)
    t.data.materials.append(black)
    t.location = (0.17, 0.0, 0.02)
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    bpy.context.view_layer.objects.active = t
    bpy.ops.object.convert(target="MESH")
    o.append(bpy.context.object)
    for x in (-0.62, 0.62):
        s = lathe("sruba", [(0, 0.03), (0.035, 0.028), (0.055, 0.0)], steel())
        s.location = (x, 0.33, 0.0)
        o.append(s)
    bpy.context.view_layer.update()
    turn = Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Rotation(math.radians(9), 4, "Z")
    for p in o:
        p.matrix_world = turn @ p.matrix_world


def mug():
    """Emaliowany kubek z kawą, z odpryskiem i logo-kanapą."""
    red, cream, coffee = mat("emalia", "#c8382b", 0.22, coat=0.9), mat("krem", "#f3e6cc", 0.3, coat=0.6), mat("kawa", "#4a2511", 0.35, spec=0.25)
    lathe("kubek", [(0, 0), (0.62, 0), (0.70, 0.03), (0.74, 0.10), (0.76, 1.50)], red, 96)
    lathe("rant", [(0.76, 1.49), (0.79, 1.52), (0.80, 1.56), (0.77, 1.60), (0.72, 1.58), (0.70, 1.52), (0.69, 1.0)], cream, 96)
    lathe("kawa", [(0.0, 1.36), (0.60, 1.36), (0.70, 1.375)], coffee, 96)
    n, k = 40, 20
    verts = []
    for i in range(n + 1):
        a = math.radians(105 - 210 * i / n)
        c = Vector((0.72 + 0.44 * math.cos(a), 0, 0.80 + 0.46 * math.sin(a)))
        nor = Vector((math.cos(a), 0, math.sin(a)))
        verts += [c + nor * 0.085 * math.cos(b) + Vector((0, 1, 0)) * 0.125 * math.sin(b) for b in (j * math.tau / k for j in range(k))]
    mesh("ucho", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n) for j in range(k)], red, True)


def bin_():
    """Kosz: karbowana blacha i pokrywka."""
    m, d = mat("blacha", "#b9c0c8", 0.38, 0.85), mat("czerwony", "#cf3b2d", 0.35, coat=0.6)
    n = 120
    verts, rows = [], [(0.56, 0.0), (0.58, 0.05), (0.72, 1.36), (0.75, 1.40), (0.75, 1.46)]
    for r, z in rows:
        rib = 0.026 if 0.04 < z < 1.37 else 0.0
        verts += [((r + rib * math.cos(i * math.tau / n * 20)) * math.cos(i * math.tau / n), (r + rib * math.cos(i * math.tau / n * 20)) * math.sin(i * math.tau / n), z) for i in range(n)]
    mesh("kosz", verts, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(rows) - 1) for i in range(n)], m, True)
    parts = [lathe("pokrywa", [(0, 0.20), (0.40, 0.17), (0.70, 0.07), (0.80, 0.02), (0.82, -0.04), (0.79, -0.06)], d, 96), rod((-0.18, 0, 0.27), (0.18, 0, 0.27), 0.045, d), rod((-0.18, 0, 0.16), (-0.18, 0, 0.28), 0.045, d), rod((0.18, 0, 0.16), (0.18, 0, 0.28), 0.045, d)]
    bpy.context.view_layer.update()
    up = Matrix.Translation((0.06, 0, 1.56)) @ Matrix.Rotation(math.radians(-11), 4, "Y")
    for p in parts:
        p.matrix_world = up @ p.matrix_world


def helmet():
    """Kask bez koloru (barwi go gra)."""
    m = mat("kask", "#f2f0ec", 0.28, coat=0.6)
    dome = lathe("kopula", [(0.0, 0.92), (0.18, 0.905), (0.38, 0.84), (0.56, 0.71), (0.68, 0.52), (0.74, 0.28), (0.76, 0.0)], m, 96)
    dome.scale.y = 1.16
    brim = lathe("rondo", [(0.74, 0.02), (0.90, -0.03), (0.98, -0.07), (0.99, -0.11), (0.94, -0.12), (0.74, -0.06)], m, 96)
    brim.scale = (0.96, 1.22, 1)
    brim.location.y = -0.08
    for x, w in ((0, 0.15), (-0.30, 0.09), (0.30, 0.09)):
        verts, k = [], 24
        for i in range(k + 1):
            a = math.radians(8 + 164 * i / k)
            c = math.sqrt(max(0.0, 1 - (x / 0.76) ** 2))
            for dx, dr in ((-w / 2, -0.03), (-w / 2 * 0.8, 0.045), (w / 2 * 0.8, 0.045), (w / 2, -0.03)):
                verts.append((x + dx, (0.76 * c + dr) * 1.16 * math.cos(a), (0.92 * c + dr) * math.sin(a)))
        mesh("zebro", verts, [(i * 4 + j, i * 4 + j + 1, (i + 1) * 4 + j + 1, (i + 1) * 4 + j) for i in range(k) for j in range(3)], m, True)


def groove():
    """Wgłębienie w papierze: pola tekstowe, listy i tory suwaków (do barwienia)."""
    w, h, n = 120, 44, 8 * S
    im = Image.new("L", ((w + 8) * S, (h + 8) * S), 0)
    ImageDraw.Draw(im).rounded_rectangle((n / 2, n / 2, im.width - n / 2, im.height - n / 2), 9 * S, fill=255)
    m = np.asarray(im.filter(ImageFilter.GaussianBlur(0.6)), np.float32) / 255
    inv = ImageChops.invert(im)
    cast = np.asarray(ImageChops.offset(inv, round(1.0 * S), round(2.6 * S)).filter(ImageFilter.GaussianBlur(2.4 * S)), np.float32) / 255
    edge = np.asarray(inv.filter(ImageFilter.GaussianBlur(0.9 * S)), np.float32) / 255
    g = 250 * (1 - 0.50 * cast) * (1 - 0.42 * edge)
    lip = np.asarray(ImageChops.offset(im, 0, round(1.2 * S)).filter(ImageFilter.GaussianBlur(0.5 * S)), np.float32) / 255 * (1 - m)
    a = np.maximum(m, lip * 0.8)
    g = g * m + 255 * (1 - m)
    store("rowek", Image.fromarray(np.dstack([g, g, g, a * 255]).clip(0, 255).astype(np.uint8), "RGBA"))


def tape_measure():
    """Żółta miarka: wypełnienie suwaków w ustawieniach."""
    k, w, h = 4, 960, 14
    im = Image.new("RGB", (w * S * k, h * S * k), (250, 200, 62))
    d = ImageDraw.Draw(im)
    u = S * k
    font = ImageFont.truetype(os.path.join(ROOT, "assets/ui/fonts/hud.ttf"), round(8.5 * u))
    font.set_variation_by_axes([800])
    for i in range(1, w // 5 + 1):
        x = i * 5 * u
        long = 14 if i % 8 == 0 else (6.0 if i % 4 == 0 else 3.6)
        d.rectangle((x - 0.45 * u, 0, x + 0.45 * u, long * u), fill=(52, 36, 22))
        if i % 8 == 0:
            d.text((x - 2.0 * u, 9.6 * u), str(i // 8), font=font, fill=(178, 36, 24) if i % 40 == 0 else (52, 36, 22), anchor="rm")
    a = np.asarray(im.resize((w * S, h * S), Image.LANCZOS), np.float32)
    y = np.linspace(-1, 1, h * S)[:, None, None]
    a = a * (1.03 - 0.20 * np.abs(y + 0.25) ** 2.2) + 26 * np.exp(-((y + 0.45) / 0.22) ** 2)
    store("miarka", Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGB"))


def coffee_ring():
    """Ślad po kubku: ciemniejszy brzeg, przerwy i kilka kropel."""
    rng = np.random.default_rng(21)
    n = 150 * S
    yy, xx = (np.mgrid[0:n, 0:n].astype(np.float32) - n / 2) / S
    ang, rad = np.arctan2(yy, xx), np.hypot(xx, yy)
    wob = 1.1 * np.sin(ang * 3 + 1) + 0.7 * np.sin(ang * 7 + 2)
    d = rad - 52 - wob
    body = np.exp(-(np.clip(np.abs(d) - 2.2, 0, None) / 1.0) ** 2) * 0.30 + np.exp(-((d - 2.7) / 0.7) ** 2) * 0.42 + np.exp(-((d + 2.8) / 0.6) ** 2) * 0.22
    wet = np.clip(0.62 + 0.55 * np.sin(ang * 1.0 + 0.6) + 0.30 * np.sin(ang * 2.0 + 2.2), 0.04, 1.0)
    a = body * wet * np.clip(1 + 0.22 * noise(rng, n, n, 4 * S, 4 * S), 0.3, 1.6)
    inside = np.clip(-d / 4, 0, 1)
    a += inside * 0.035
    for x, y, r in ((62, -30, 3.4), (66, -20, 1.6), (-58, 34, 2.2)):
        q = np.hypot(xx - x, yy - y) - r
        a += np.clip(0.5 - q, 0, 1) * 0.16 + np.exp(-(q / 0.6) ** 2) * 0.22
    rgb = np.ones((n, n, 3), np.float32) * np.array([122, 72, 30], np.float32)
    store("slad_kubka", Image.fromarray(np.dstack([rgb, a.clip(0, 1) * 255]).astype(np.uint8), "RGBA"))


def worker():
    """Popiersie robotnika na wprost, prosto z modelu postaci."""
    new = glb("assets/characters/worker/worker.glb")
    for o in new:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
        elif o.type == "MESH" and not o.data.materials:   # pomocnicza kula z pliku
            bpy.data.objects.remove(o)
    for m in bpy.data.materials:
        for n in m.node_tree.nodes if m.node_tree else []:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Roughness"].default_value = 0.55
                for l in list(n.inputs["Roughness"].links) + list(n.inputs["Normal"].links):
                    m.node_tree.links.remove(l)
    # Model do gry jest oszczędny: do portretu dostaje gęstszą siatkę (mapa normalnych pasuje tylko do oryginalnej, więc bez niej).
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            bpy.context.view_layer.objects.active = o
            o.data.attributes.remove(o.data.attributes["custom_normal"]) if "custom_normal" in o.data.attributes else None
            o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
            w = o.modifiers.new("zszyj", "WELD")
            w.merge_threshold = 0.0008
            d = o.modifiers.new("gesciej", "SUBSURF")
            d.levels = d.render_levels = 2


def icon():
    """Ikona gry: robotnik od przodu na fioletowym kafelku; icon.png, icon.ico i assets/ui/ikona.png."""
    fresh(200)
    worker()
    side = 512
    # Kafelek renderuje się osobno, bo postać ma wychodzić kaskiem nad jego krawędź.
    span, mid = 0.86, Vector((0.0, 0.0, 1.335))
    nt = bpy.context.scene.world.node_tree
    nt.links.new(next(n for n in nt.nodes if n.type == "SEPXYZ").outputs["Z"], next(n for n in nt.nodes if n.type == "MATH").inputs[0])
    light(mid + Vector((-1.1, -2.2, 1.0)), 1.1, 50, to=mid)
    light(mid + Vector((1.6, -1.2, 0.2)), 1.2, 16, "#ffcf9c", to=mid)
    light(mid + Vector((1.2, 1.3, 0.7)), 0.7, 60, "#c9b4ff", to=mid)
    light(mid + Vector((-1.3, 1.2, 0.5)), 0.7, 36, "#ffd9a8", to=mid)
    man = shoot(side, side, mid, (0, -1, 0.02), span)
    n = side * S
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    glow = np.clip(1 - np.hypot(xx - 0.5, yy - 0.46) / 0.62, 0, 1)[..., None]
    base = np.array([70, 48, 142], np.float32) * (1 - glow) + np.array([150, 122, 236], np.float32) * glow
    base *= (1.06 - 0.22 * yy)[..., None]
    tile = Image.fromarray(np.dstack([base.clip(0, 255), np.full((n, n), 255, np.float32)]).astype(np.uint8), "RGBA")
    box, rad = [round(n * k) for k in (0.035, 0.085, 0.965, 0.985)], round(n * 0.20)
    mask = Image.new("L", (n, n), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, rad, fill=255)
    rim = Image.new("L", (n, n), 0)                       # jasna górna krawędź kafelka
    ImageDraw.Draw(rim).rounded_rectangle(box, rad, outline=255, width=round(n * 0.012))
    fade = Image.fromarray(((1 - yy).clip(0, 1) * 150).astype(np.uint8), "L")
    tile.paste((255, 255, 255, 255), (0, 0), ImageChops.multiply(rim, fade))
    out = Image.new("RGBA", (n, n))
    out.paste(tile, (0, 0), mask)
    # Cień postaci na kafelku, potem postać: dół przycięty do kafelka, góra może wystawać.
    a = man.getchannel("A")
    soft = ImageChops.multiply(ImageChops.offset(a, 0, round(n * 0.02)).filter(ImageFilter.GaussianBlur(n * 0.03)), mask).point(lambda v: int(v * 0.55))
    dark = Image.new("RGBA", (n, n), (24, 12, 60, 255))
    dark.putalpha(soft)
    out = Image.alpha_composite(out, dark)
    free = mask.copy()
    ImageDraw.Draw(free).rectangle((0, 0, n, n // 2), fill=255)
    man.putalpha(ImageChops.multiply(a, free))
    out = Image.alpha_composite(out, man)
    out.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"), optimize=True)
    out.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "icon.ico"), sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
    print("icon (512, 512)", flush=True)


def parcel():
    """Zaklejone pudełko: licznik dowiezionych rzeczy."""
    kraft, tape = mat("karton", "#c08c56", 0.85, spec=0.2), mat("tasma", "#d8bd8c", 0.35, coat=0.5)
    puff("pudlo", (1.3, 1.1, 1.0), (0, 0, 0.5), kraft, 0.035)
    puff("tasma", (0.24, 1.115, 1.012), (0, 0, 0.5), tape, 0.02)
    slab("szpara", rounded(1.28, 0.02, 0.009), 0.01, mat("cien", "#6e4a28", 0.9), 0.002, z=1.008)


def gloves():
    glb("assets/models/sprzet/rekawice.glb")


# --- Notes i kartki szefa -------------------------------------------------------------------------

def curl(x, y, z, right, bottom, reach, r=0.26, top=1.75):
    """Prawy dolny róg kartki odwija się do góry; reach = jak daleko od rogu zaczyna się zgięcie."""
    d = ((x - (right - reach)) + ((bottom + reach) - y)) / math.sqrt(2) - reach * 0.45
    if d > 0:
        ang = min(d / r, top)
        back = (d - r * math.sin(ang)) / math.sqrt(2)
        x, y, z = x - back, y + back, z + r * (1 - math.cos(ang))
    return x, y, z


def notepad():
    """Kołonotatnik 638 × 880 (tyle samo co plastelinowy): kartki, tekturowe plecki, druciana spirala i ołówek w środku."""
    fresh(120)
    rng = np.random.default_rng(12)
    skin, bump = carton_skin(612, 800, rng, None, "", None, 0, [])
    back = slab("plecki", rounded(6.10, 7.96, 0.16), 0.07, mat("plecki", rough=0.9, spec=0.15, image=skin), 0.012, z=-0.09, uv_size=(6.10, 7.96))
    back.location.x, back.location.y = 0.03, -0.36
    top, bottom, half = 3.55, -4.18, 2.98
    for k in range(5):
        last = k == 4
        img, b = paper_skin(half * 200, (top - bottom) * 100, rng, (250, 243, 226) if last else (240, 231, 208))
        m = mat("kartka%d" % k, rough=0.92, spec=0.15, image=img, bump=(b, 0.006))
        dx, dy = (0.0, 0.0) if last else (rng.uniform(-0.02, 0.05), rng.uniform(-0.07, -0.01))
        turn = 0.0 if last else rng.uniform(-0.006, 0.006)

        def place(u, v, x, y, k=k, last=last, dx=dx, dy=dy, turn=turn):
            y += (top + bottom) / 2
            z = -0.07 + k * 0.018
            if last:
                z += 0.05 * (1 - v) ** 3 + 0.010 * math.sin(u * 6 + 1) * (1 - v)
                x, y, z = curl(x, y, z, half, bottom, 0.95, 0.34)
            return x * math.cos(turn) - y * math.sin(turn) + dx, x * math.sin(turn) + y * math.cos(turn) + dy, z
        grid("kartka%d" % k, half * 2, top - bottom, 150, 190, place, m)
    dark, wire = mat("dziura", "#2b2019", 0.9), mat("drut", "#4a4d55", 0.28, 1.0)
    turns, pitch, R, cy = 14, 0.405, 0.35, 3.50
    x0 = -turns * pitch / 2
    for i in range(turns):
        o = slab("otwor", rounded(0.15, 0.15, 0.07), 0.004, dark, 0.001, z=0.012)
        o.location.x, o.location.y = x0 + (i + 0.5) * pitch - 0.04, cy - 0.335
    n, k, verts = turns * 40, 12, []
    for i in range(n + 1):
        a = i / 40 * math.tau - math.pi / 2                # zaczyna z tyłu na dole
        c = Vector((x0 + i / 40 * pitch, cy + R * math.cos(a + math.pi), 0.02 + R * math.sin(a)))
        t = Vector((pitch / math.tau, -R * math.sin(a + math.pi), R * math.cos(a))).normalized()
        n1 = t.cross(Vector((1, 0, 0))).normalized()
        n2 = t.cross(n1)
        verts += [c + (n1 * math.cos(b) + n2 * math.sin(b)) * 0.036 for b in (j * math.tau / k for j in range(k))]
    mesh("spirala", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n) for j in range(k)], wire, True)
    # Ołówek przetknięty przez spiralę.
    paint, bare, lead = mat("lakier", "#f0a92c", 0.35, coat=0.6), mat("drewno", "#dcb27c", 0.8), mat("grafit", "#2c2b30", 0.4)
    tin, gum = mat("skuwka", "#c9ccd2", 0.3, 1.0), mat("gumka", "#d9766c", 0.8)
    parts = [lathe("trzon", [(0.13, 0.0), (0.13, 4.35)], paint, 6), lathe("stozek", [(0.128, 4.35), (0.045, 4.78)], bare, 24), lathe("rysik", [(0.045, 4.78), (0.012, 4.95), (0, 4.95)], lead, 16),
             lathe("skuwka", [(0.135, -0.30), (0.142, -0.27), (0.132, -0.22), (0.142, -0.16), (0.132, -0.10), (0.138, 0.0)], tin, 40), lathe("gumka", [(0, -0.56), (0.09, -0.555), (0.122, -0.52), (0.128, -0.45), (0.128, -0.29)], gum, 40)]
    for p in parts:
        p.matrix_world = Matrix.Translation((-2.15, cy + 0.03, 0.05)) @ Matrix.Rotation(math.radians(-0.8), 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(math.radians(12), 4, "Z")
    studio(6.4 * 0.7, 8.8 * 0.6, 1.0, far=2.0)
    im = balance(shoot(638 + 60, 880 + 60, (0, 0)), (250, 243, 226))
    im = shadow(im, drop=(3, 9), blur=11, power=0.55)
    store("notes", im.resize((round(im.width * 0.6), round(im.height * 0.6)), Image.LANCZOS))


NOTE = (440, 330)


def note():
    """Kartka szefa do rozciągania: lekko pofalowany papier z odwiniętym rogiem."""
    fresh(110)
    w, h = NOTE
    rng = np.random.default_rng(31)
    img, b = paper_skin(w, h, rng, (252, 244, 224))
    m = mat("papier", rough=0.92, spec=0.15, image=img, bump=(b, 0.006))
    W, H = w / 100, h / 100

    def place(u, v, x, y):
        z = 0.05 + 0.018 * math.sin(u * 3.2 + 0.4) * (0.4 + v) + 0.06 * max(0, 0.18 - u) + 0.05 * (1 - v) ** 4
        return curl(x, y, z, W / 2, -H / 2, 0.62, 0.24)
    grid("papier", W, H, 200, 150, place, m)
    studio(W * 0.7, H * 0.9, 1.0, far=2.0)
    store("notatka", shadow(balance(shoot(w + PAD * 2, h + PAD * 2), (252, 244, 224)), drop=(3, 8), blur=9, power=0.5, touch=0.4))


def tape_bit():
    """Kawałek taśmy: zębate końce, smugi i odblask."""
    rng = np.random.default_rng(9)
    w, h, k = 112, 34, 4
    im = Image.new("L", (w * S * k, h * S * k), 0)
    u = S * k
    teeth = 9
    pts = []
    for i in range(teeth * 2 + 1):
        pts.append(((3.2 if i % 2 else 0.4) * u, (2 + (h - 4) * i / (teeth * 2)) * u))
    pts += [(w * u - x, y) for x, y in reversed(pts)]
    ImageDraw.Draw(im).polygon(pts, fill=255)
    m = np.asarray(im.resize((w * S, h * S), Image.LANCZOS), np.float32) / 255
    W, H = w * S, h * S
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32) / S
    a = 0.64 + 0.03 * noise(rng, W, H, 60, 5)
    a += 0.14 * np.exp(-((np.minimum(yy - 2, h - 2 - yy)) / 1.2) ** 2)
    g = 1 + 0.022 * noise(rng, W, H, 90, 2.2)
    rgb = np.array([238, 211, 142], np.float32) * g[..., None]
    shine = np.exp(-((yy - 9 - 0.05 * xx) / 2.6) ** 2) * (0.6 + 0.4 * np.sin(xx * 0.09))
    rgb += 46 * shine[..., None]
    out = Image.fromarray(np.dstack([rgb, (a.clip(0, 1) * m * 255)]).clip(0, 255).astype(np.uint8), "RGBA")
    big = Image.new("RGBA", (W + 16 * S, H + 16 * S))
    big.paste(out, (8 * S, 8 * S))
    solid = Image.new("RGBA", big.size)
    solid.paste(Image.merge("RGBA", (*[Image.new("L", (W, H), 0)] * 3, Image.fromarray((m * 255).astype(np.uint8)))), (8 * S, 8 * S))
    cast = Image.new("RGBA", big.size, (60, 34, 14, 255))
    cast.putalpha(ImageChops.offset(solid.getchannel("A"), S, 2 * S).filter(ImageFilter.GaussianBlur(2 * S)).point(lambda v: int(v * 0.30)))
    store("tasma", Image.alpha_composite(cast, big))


def felt(points, width, color, size, seed, dry=0.35):
    """Pociągnięcie flamastrem po łamanej: nierówny brzeg, smugi wzdłuż ruchu, mocniejszy tusz na końcach."""
    rng = np.random.default_rng(seed)
    w, h = size[0] * S, size[1] * S
    k = 3
    im = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(im)
    pts = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = max(2, int(math.hypot(x1 - x0, y1 - y0)))
        pts += [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n + 1)]
    for i, (x, y) in enumerate(pts):
        r = width / 2 * (1 + 0.05 * math.sin(i * 0.11 + seed) + 0.03 * rng.standard_normal()) * S * k
        d.ellipse((x * S * k - r, y * S * k - r, x * S * k + r, y * S * k + r), fill=255)
    m = np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255
    grain = 1 - dry * np.clip(0.35 + 0.5 * noise(rng, w, h, 9 * S, 0.7 * S), 0, 1) * 0.6 - 0.08 * noise(rng, w, h, 0.8 * S, 0.8 * S)
    a = (m * grain.clip(0, 1) * 255).clip(0, 255)
    rgb = np.ones((h, w, 3), np.float32) * np.array(color, np.float32)
    return Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), "RGBA")


def marks():
    """Zakreślacz pod tytułem, kratka narysowana długopisem i zielony ptaszek flamastrem."""
    store("zakreslacz", felt([(12, 15), (100, 13), (190, 16), (288, 12)], 15, (255, 190, 66), (300, 30), 4, 0.8))
    box = Image.new("RGBA", (34 * S, 34 * S))
    for i, line in enumerate(([(6, 7), (28, 5.5)], [(27.5, 4.5), (28.5, 28)], [(29, 27.5), (6.5, 28.5)], [(7, 29), (5.8, 6)])):
        box = Image.alpha_composite(box, felt(line, 2.3, (52, 40, 58), (34, 34), i + 3, 0.2))
    store("kratka", box)
    store("ptaszek", felt([(8, 24), (17, 35), (24, 27), (42, 7)], 6.4, (38, 140, 62), (50, 44), 6, 0.5))


def soften():
    """Model do gry jest oszczędny: do portretu dostaje gęstszą siatkę, bez mapy normalnych, i matową powierzchnię."""
    for m in bpy.data.materials:
        for n in m.node_tree.nodes if m.node_tree else []:
            if n.type == "BSDF_PRINCIPLED" and any(l.from_node.type == "TEX_IMAGE" for l in n.inputs["Base Color"].links):
                n.inputs["Roughness"].default_value = 0.55
                for l in list(n.inputs["Roughness"].links) + list(n.inputs["Normal"].links) + list(n.inputs["Metallic"].links):
                    m.node_tree.links.remove(l)
                n.inputs["Metallic"].default_value = 0.0
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and any(x.type == "ARMATURE" for x in o.modifiers):
            w = o.modifiers.new("zszyj", "WELD")
            w.merge_threshold = 0.0008
            d = o.modifiers.new("gesciej", "SUBSURF")
            d.levels = d.render_levels = 2


def portrait_light(mid):
    nt = bpy.context.scene.world.node_tree
    nt.links.new(next(n for n in nt.nodes if n.type == "SEPXYZ").outputs["Z"], next(n for n in nt.nodes if n.type == "MATH").inputs[0])
    light(mid + Vector((-1.1, -2.2, 1.0)), 1.1, 50, to=mid)
    light(mid + Vector((1.6, -1.2, 0.2)), 1.2, 16, "#ffcf9c", to=mid)
    light(mid + Vector((1.2, 1.3, 0.7)), 0.7, 50, "#cfe0ff", to=mid)


def person(path, recolor=None):
    """Sama postać z modelu gry, w pozie spoczynkowej; zwraca wysokość czubka głowy."""
    fresh(150)
    for o in glb(path, recolor=recolor):
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
        elif o.type == "MESH" and not o.data.materials:   # pomocnicza kula z pliku
            bpy.data.objects.remove(o)
    soften()
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    return max((o.matrix_world @ v.co).z for o in bpy.context.scene.objects if o.type == "MESH" for v in o.evaluated_get(dg).data.vertices)


# Szef jest jeden: Ważniak, ten sam co na plakacie "BOSS IS WATCHING" i manekinie "HIT THE BOSS". Bez przeróbek wyglądu.
BOSS = "assets/characters/wazniak/wazniak.glb"


def boss():
    """Szef na odbitkę przypiętą do kartek."""
    mid = Vector((0.0, 0.0, person(BOSS) - 0.345))
    portrait_light(mid)
    man = shoot(260, 260, mid, (0, -1, 0.02), 0.84)
    n = man.width
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    glow = np.clip(1 - np.hypot(xx - 0.5, yy - 0.42) / 0.75, 0, 1)[..., None]
    wall = np.array([196, 120, 44], np.float32) * (1 - glow) + np.array([255, 205, 120], np.float32) * glow
    face = Image.fromarray(np.dstack([wall, np.full((n, n), 255.0)]).astype(np.uint8), "RGBA")
    return Image.alpha_composite(face, man).convert("RGB")


def boss_photo():
    """Odbitka zdjęcia szefa przypięta spinaczem."""
    face = boss()
    fresh(140)
    w, h = 92, 104
    paper = mat("odbitka", "#fbf8f0", 0.45, coat=0.3)
    slab("odbitka", rounded(w / 100, h / 100, 0.02), 0.02, paper, 0.005)
    grid("zdjecie", 0.78, 0.78, 1, 1, lambda u, v, x, y: (x, y + 0.055, 0.003), mat("zdjecie", rough=0.35, coat=0.4, image=face))
    wire = steel("#b9c2cf", 0.22)
    path = []

    def arc(cx, cy, r, a0, a1):
        path.extend((cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in np.linspace(a0, a1, 14))
    # spinacz: trzy zawinięte pętle
    path.append((0.075, 0.30))
    arc(0.0, 0.60, 0.075, 0, 180)
    arc(-0.005, 0.24, 0.07, 180, 360)
    arc(0.01, 0.53, 0.055, 0, 180)
    path.append((-0.045, 0.32))
    k, verts = 10, []
    pts = [Matrix.Rotation(math.radians(8), 4, "Z") @ Vector((x - 0.20, y * 0.8 + 0.10, 0.022)) for x, y in path]
    for i, c in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n1 = Vector((-t.y, t.x, 0))
        verts += [c + (n1 * math.cos(b) + Vector((0, 0, 1)) * math.sin(b)) * 0.013 for b in (j * math.tau / k for j in range(k))]
    mesh("spinacz", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(len(pts) - 1) for j in range(k)], wire, True)
    light((-1.2, 1.6, 2.6), 1.4, 62)
    light((1.4, -0.6, 2.0), 1.4, 12, "#ffdcb0")
    store("szef", shadow(shoot(w + 28, h + 38, (0, 0.05)), drop=(1.5, 4), blur=5, power=0.5))


def mouse(lit):
    """Myszka z podświetlonym przyciskiem do podpowiedzi sterowania."""
    shell, hot, dark = mat("obudowa", "#f4ecdc", 0.4, coat=0.4), mat("przycisk", "#ff9d1f", 0.35, coat=0.5), mat("szczelina", "#3a2f33", 0.7)

    def cap(name, keep, material, lift=0.0):
        n, k = 360, 90
        verts, faces = [], []
        for j in range(k + 1):
            for i in range(n):
                a, b = i * math.tau / n, j / k * math.pi / 2
                verts.append((0.62 * math.cos(b) ** 0.75 * math.cos(a), 0.92 * math.cos(b) ** 0.75 * math.sin(a), 0.44 * math.sin(b) + lift))
        for j in range(k):
            for i in range(n):
                q = (j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i)
                c = sum((Vector(verts[v]) for v in q), Vector()) / 4
                if keep(c.x, c.y):
                    faces.append(q)
        return mesh(name, verts, faces, material, True)
    cap("spod", lambda x, y: True, dark, -0.03)
    cap("tyl", lambda x, y: y < 0.12, shell)
    cap("lewy", lambda x, y: y > 0.16 and x < -0.025, hot if lit == "lpm" else shell)
    cap("prawy", lambda x, y: y > 0.16 and x > 0.025, hot if lit == "ppm" else shell)
    wheel = lathe("kolko", [(0, -0.07), (0.12, -0.07), (0.15, -0.045), (0.15, 0.045), (0.12, 0.07), (0, 0.07)], hot if lit in ("spm", "kolko") else mat("guma", "#5a4c50", 0.6), 40)
    wheel.rotation_euler = (0, math.pi / 2, 0)
    wheel.location = (0, 0.50, 0.33)
    if lit == "ruch":
        for s in (-1, 1):
            o = slab("strzalka", [(s * 1.12, 0), (s * 0.84, 0.20 * s), (s * 0.84, -0.20 * s)], 0.10, hot, 0.02, z=0.12)


def mice():
    for key, lit in (("lpm", "lpm"), ("ppm", "ppm"), ("spm", "spm"), ("ruch", "ruch")):
        fresh(90)
        mouse(lit)
        light((-1.6, 2.0, 3.0), 1.6, 120)
        light((1.8, -1.0, 2.4), 1.6, 26, "#ffdcb0")
        wide = 2.5 if key == "ruch" else 1.5
        im = shoot(60 if key == "ruch" else 38, 50, (0, 0), scale=2.3 * (60 / 50 if key == "ruch" else 1))
        store("mysz_" + key, shadow(im, drop=(0.6, 1.8), blur=2.0, power=0.5, touch=0.3))


# --- Czym gra gracz (menu „Lokalnie”) ---------------------------------------------------------------

def _tube(pts, r, material):
    """Rurka po łamanej wygładzonej krzywą (kabel)."""
    cu = bpy.data.curves.new("kabel", "CURVE")
    cu.dimensions = "3D"
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, c in zip(sp.points, pts):
        p.co = (*c, 1)
    sp.use_endpoint_u = True
    sp.order_u = 4
    cu.bevel_depth = r
    cu.bevel_resolution = 6
    o = bpy.data.objects.new("kabel", cu)
    bpy.context.scene.collection.objects.link(o)
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    me.materials.clear()
    me.materials.append(material)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = bpy.data.objects.new("kabel", me)
    bpy.context.scene.collection.objects.link(o)


def gamepad():
    """Pad: grafitowy, pomarańczowa taśma na uchwycie (jak wszystko w tej firmie), kolorowe przyciski."""
    shell, deep = mat("pad", "#3d3c4b", 0.42, coat=0.35), mat("pad_spod", "#24232d", 0.6)
    rubber, cream = mat("pad_guma", "#1c1b23", 0.75), mat("pad_krem", "#f4ead6", 0.45, coat=0.3)
    half = [(0.0, 0.60), (0.46, 0.60), (0.70, 0.68), (0.98, 0.66), (1.20, 0.50), (1.34, 0.18), (1.47, -0.28), (1.55, -0.72), (1.45, -0.98), (1.22, -0.98), (1.03, -0.72), (0.86, -0.44), (0.62, -0.34), (0.30, -0.32)]
    outline = _smooth(half + [(0.0, -0.32)] + [(-x, y) for x, y in reversed(half[1:])], 7)
    slab("korpus", outline, 0.56, shell, 0.23, z=0.28, segments=10)
    for s in (-1, 1):
        b = slab("bark", _smooth([(s * 0.58, 0.60), (s * 0.66, 0.84), (s * 0.98, 0.84), (s * 1.16, 0.62), (s * 0.88, 0.54)][::s], 6), 0.22, deep, 0.07, z=0.13, segments=6)
        b.location.y -= 0.03
        ring = lathe("kolnierz", [(0.30, 0.20), (0.30, 0.285), (0.27, 0.31), (0.235, 0.30), (0.20, 0.24), (0, 0.22)], deep)
        ring.location = (s * 0.47, -0.20, 0)
        stick = lathe("galka", [(0.10, 0.22), (0.10, 0.42), (0.19, 0.45), (0.215, 0.49), (0.21, 0.53), (0.175, 0.545), (0.13, 0.515), (0, 0.505)], rubber)
        stick.location = (s * 0.47, -0.20, 0)
        rim = lathe("rant", [(0.182, 0.546), (0.200, 0.552), (0.216, 0.530)], cream)
        rim.location = stick.location
    slab("touchpad", rounded(0.78, 0.44, 0.07), 0.08, mat("pad_plytka", "#55546a", 0.35, coat=0.4), 0.025, z=0.325).location.y = 0.31
    slab("swiatlo", rounded(0.42, 0.045, 0.02), 0.05, glow("#ffb545", 2.2), 0.012, z=0.325).location.y = 0.575
    a, b = 0.235, 0.083
    plus = [(-b, b), (-b, a), (b, a), (b, b), (a, b), (a, -b), (b, -b), (b, -a), (-b, -a), (-b, -b), (-a, -b), (-a, b)]
    cross = slab("krzyzak", plus[::-1], 0.14, cream, 0.03, z=0.385)
    cross.location.x, cross.location.y = -0.93, 0.24
    for dx, dy, color in ((0, 0.19, "#35c48f"), (0.19, 0, "#f0564a"), (0, -0.19, "#4f93ea"), (-0.19, 0, "#ee7fc8")):
        k = lathe("przycisk", [(0.098, 0.24), (0.098, 0.365), (0.08, 0.39), (0, 0.398)], mat("p" + color, color, 0.28, coat=0.6))
        k.location = (0.93 + dx, 0.24 + dy, 0)


def keyboard():
    """Mała klawiatura: kremowe klawisze, a WSAD na pomarańczowo."""
    base, cream, hot = mat("klaw_spod", "#3d3c4b", 0.45, coat=0.3), mat("klaw", "#f4ead6", 0.42, coat=0.3), mat("wsad", "#ff9d2e", 0.38, coat=0.4)
    slab("podstawa", rounded(3.12, 1.36, 0.16), 0.24, base, 0.07, z=0.0, segments=6)
    step = 0.285
    for row, (n, shift) in enumerate(((10, 0.0), (10, 0.07), (9, 0.16))):
        for i in range(n):
            x = -1.285 + shift + i * step + (0.0 if n == 10 else 0.0)
            lit = (row, i) in ((0, 2), (1, 1), (1, 2), (1, 3))
            k = slab("k", rounded(0.245, 0.245, 0.05, 5), 0.17, hot if lit else cream, 0.045, z=0.13 if not lit else 0.15, segments=4)
            k.location.x, k.location.y = x, 0.44 - row * step
    for x, w in ((-1.19, 0.44), (-0.02, 1.72), (1.16, 0.46)):
        k = slab("k", rounded(w, 0.245, 0.05, 5), 0.17, cream, 0.045, z=0.13, segments=4)
        k.location.x, k.location.y = x, 0.44 - 3 * step


def desk_mouse():
    """Ta sama myszka co w podpowiedziach, tylko w skosie i z kablem."""
    mouse("kolko")
    _tube([(0, 0.80, 0.02), (0, 1.10, 0.02), (0.10, 1.34, 0.02), (0.34, 1.42, 0.02), (0.52, 1.60, 0.02)], 0.045, mat("kabel", "#3a2f33", 0.6))


def split_tv():
    """Telewizor z dwoma ekranami: w grze pod ramką rysują się kolory graczy (LocalPanel). Ekrany są puste na wylot."""
    fresh(120)
    wood, trim = mat("tv_drewno", "#8a4f26", 0.5, coat=0.25), mat("tv_listwa", "#3b2b26", 0.5, coat=0.3)
    hole = lambda cx: [(x + cx, y + 0.02) for x, y in rounded(2.56, 2.16, 0.13)][::-1]
    slab("rama", rounded(5.72, 2.60, 0.26, 14), 0.42, wood, 0.09, z=0.20, segments=8, holes=[hole(-1.355), hole(1.355)])
    for cx in (-1.355, 1.355):
        inner = [(x + cx, y + 0.02) for x, y in rounded(2.52, 2.12, 0.11)][::-1]
        slab("listwa", [(x + cx, y + 0.02) for x, y in rounded(2.68, 2.28, 0.19)], 0.16, trim, 0.045, z=0.28, segments=5, holes=[inner])
    studio(5.0, 3.0, 1.15)
    store("telewizor", shadow(shoot(600, 290, (0, 0)), drop=(1, 6), blur=7, power=0.5))


# --- Telefon służbowy -----------------------------------------------------------------------------

PHONE = (300, 548)                      # obudowa; ekran 256 × 400 zaczyna się w (22, 40)
SCREEN = (256, 400)


def handset(size, material, z, turn):
    """Wypukły znak słuchawki na klawiszu: łuk i dwie muszle."""
    arc = [(math.cos(math.radians(a)) * 0.92, math.sin(math.radians(a)) * 0.80 + 0.45) for a in np.linspace(200, 340, 26)]
    arc += [(math.cos(math.radians(a)) * 0.58, math.sin(math.radians(a)) * 0.44 + 0.45) for a in np.linspace(340, 200, 26)]
    out = [slab("luk", [(x * size, y * size) for x, y in arc], 0.03, material, 0.008, z=z)]
    for s in (-1, 1):
        c = slab("muszla", rounded(0.62 * size, 0.46 * size, 0.15 * size), 0.034, material, 0.008, z=z + 0.002)
        c.rotation_euler.z = math.radians(16 * s)
        c.location.x, c.location.y = s * 0.80 * size, 0.40 * size
        out.append(c)
    return out


def dymo(text, w, h):
    """Metka z etykieciarki: czarny pasek z wytłoczonymi białymi literami."""
    k = 4
    im = Image.new("RGB", (round(w * k), round(h * k)), (30, 78, 158))
    d = ImageDraw.Draw(im)
    font = ImageFont.truetype(os.path.join(ROOT, "assets/ui/fonts/hud.ttf"), round(h * 0.60 * k))
    font.set_variation_by_axes([700])
    total = sum(d.textlength(c, font=font) + 1.3 * k for c in text)
    x = (im.width - total) / 2
    for i, c in enumerate(text):
        d.text((x, im.height * 0.5 + (0.4 if i % 3 else -0.3) * k), c, font=font, fill=(236, 234, 228), anchor="lm")
        x += d.textlength(c, font=font) + 1.3 * k
    return im


def phone_body(ringing):
    fresh(150)
    W, H = PHONE[0] / 100, PHONE[1] / 100
    rng = np.random.default_rng(44)
    w, h = PHONE[0] * S, PHONE[1] * S
    # Pomarańczowy pancerz: rysy, otarcia i brud przy krawędziach.
    base = np.array([232, 134, 30], np.float32) * (1 + 0.025 * noise(rng, w, h, 30, 30) + 0.012 * noise(rng, w, h, 0.6, 0.6))[..., None]
    chips = np.clip((noise(rng, w, h, 7, 7) + 0.7 * noise(rng, w, h, 1.6, 1.6) - 2.7) * 1.5, 0, 1)[..., None]
    base = base * (1 - chips) + np.array([92, 84, 82], np.float32) * chips
    sc = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(sc)
    for _ in range(90):
        x, y, a, l = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0, math.tau), rng.uniform(10, 90)
        d.line((x, y, x + math.cos(a) * l, y + math.sin(a) * l), fill=int(rng.uniform(40, 150)), width=1)
    k = (np.asarray(sc, np.float32) / 255 * 0.5)[..., None]
    base = base * (1 - k) + np.array([255, 205, 140], np.float32) * k
    armor = mat("pancerz", rough=0.42, coat=0.25, image=Image.fromarray(base.clip(0, 255).astype(np.uint8), "RGB"))
    rubber, plate, glass = mat("guma", "#2c2a2f", 0.72, spec=0.35), mat("front", "#211f24", 0.45, coat=0.15), mat("szklo", "#0b0a0d", 0.12, coat=0.4)
    slab("guma", rounded(W, H, 0.44), 0.50, rubber, 0.15, z=0.0)
    slab("pancerz", rounded(W - 0.10, H - 0.10, 0.39), 0.16, armor, 0.045, z=0.07, uv_size=(W, H), holes=[rounded(W - 0.36, H - 0.42, 0.24)[::-1]])
    slab("front", rounded(W - 0.34, H - 0.40, 0.25), 0.05, plate, 0.015, z=0.035)
    for sx in (-1, 1):                                    # gumowe narożniki ze śrubami
        for sy in (-1, 1):
            pts = [(1.06 + 0.44 * math.cos(a), 2.30 + 0.44 * math.sin(a)) for a in np.linspace(0, math.pi / 2, 12)]
            pts += [(0.80, 2.74), (0.74, 2.66), (0.95, 2.61), (1.22, 2.53), (1.36, 2.40), (1.40, 2.10), (1.43, 1.96), (1.50, 1.90)]
            corner = [(x * sx, y * sy) for x, y in pts]
            slab("naroznik", corner if sx * sy > 0 else corner[::-1], 0.14, rubber, 0.04, z=0.115)
            s = lathe("sruba", [(0, 0.022), (0.04, 0.022), (0.055, 0.008), (0.058, 0)], steel("#c8ccd4", 0.3), 32)
            s.location = (sx * 1.352, sy * 2.565, 0.112)
            slot = slab("rowek", rounded(0.075, 0.014, 0.006), 0.004, mat("rowek", "#25232a", 0.8), 0.001, z=0.137, segments=1)
            slot.location.x, slot.location.y = sx * 1.352, sy * 2.565
            slot.rotation_euler.z = 0.6 * sx + sy
    for y, l in ((1.35, 0.50), (0.65, 0.34)):              # klawisze z boku
        o = slab("bok", rounded(0.12, l, 0.05), 0.2, armor, 0.03, z=-0.10)
        o.location.x, o.location.y = -W / 2 - 0.02, y
    sx0, sy0 = SCREEN[0] / 100, SCREEN[1] / 100
    cy = H / 2 - 0.40 - sy0 / 2
    ring = slab("ramka", rounded(sx0 + 0.12, sy0 + 0.12, 0.19), 0.03, mat("ramka", "#3a373f", 0.35, coat=0.4), 0.012, z=0.052, holes=[rounded(sx0 + 0.02, sy0 + 0.02, 0.15)[::-1]])
    ring.location.y = cy
    g = slab("szklo", rounded(sx0 + 0.04, sy0 + 0.04, 0.15), 0.02, glass, 0.004, z=0.036)
    g.location.y = cy
    top = H / 2 - 0.235
    sl = slab("glosnik", rounded(0.62, 0.075, 0.035), 0.02, mat("siatka", "#0e0d10", 0.9), 0.004, z=0.040)
    sl.location.y = top
    for i in range(11):
        c = lathe("oczko", [(0, 0.006), (0.012, 0.004), (0.015, 0)], steel("#7d7a82", 0.4), 12)
        c.location = (-0.25 + i * 0.05, top, 0.040)
    led = lathe("dioda", [(0, 0.03), (0.03, 0.026), (0.045, 0.01), (0.048, 0)], glow("#7dff6a", 5.0) if ringing else mat("dioda", "#3d5a38", 0.25, coat=0.6), 24)
    led.location = (0.62, top, 0.036)
    # Klawisze: odbierz, okrągły środek, rozłącz.
    ky = -H / 2 + 0.72
    green = glow("#43e04f", 0.95, "#2fae43") if ringing else mat("zielony", "#2c9a40", 0.38, coat=0.4)
    white = glow("#ffffff", 1.6) if ringing else mat("bialy", "#f4f1ea", 0.5)
    for x, m, icon, turn in ((-0.83, green, white, -45), (0.83, mat("czerwony", "#c22f25", 0.38, coat=0.4), mat("bialy2", "#f4f1ea", 0.5), 180)):
        well = slab("wneka", rounded(0.86, 0.52, 0.20), 0.02, mat("wneka", "#141216", 0.8), 0.004, z=0.040)
        well.location.x, well.location.y = x, ky
        b = slab("klawisz", rounded(0.78, 0.44, 0.17), 0.14, m, 0.05, z=0.125)
        b.location.x, b.location.y = x, ky
        bpy.context.view_layer.update()
        for i in handset(0.17, icon, 0.137, turn):
            bpy.context.view_layer.update()
            i.matrix_world = Matrix.Translation((x, ky, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ i.matrix_world
    disc = lathe("srodek", [(0, 0.075), (0.12, 0.075), (0.135, 0.055), (0.16, 0.055), (0.175, 0.085), (0.245, 0.085), (0.27, 0.06), (0.275, 0)], steel("#a9adb6", 0.32), 64)
    disc.location = (0, ky, 0.040)
    tag_ = grid("metka", 1.86, 0.17, 1, 1, lambda u, v, x, y: (x, y, 0), mat("metka", rough=0.35, coat=0.4, image=dymo("COMPANY PROPERTY. MOSTLY.", 186, 17)))
    tag_.location = (0.02, -H / 2 + 0.31, 0.046)
    tag_.rotation_euler.z = math.radians(-1.2)
    light((-2.6, 3.4, 4.6), 2.2, 330)
    light((3.0, -1.0, 3.6), 2.6, 70, "#ffd9a8")
    light((0.4, 4.6, 1.2), 2.2, 60, "#dfe8ff")
    return shoot(PHONE[0] + PAD * 2, PHONE[1] + PAD * 2)


def glow(color, power, base=None):
    m = mat("swieci" + color, base or color, 0.35, coat=0.3)
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Emission Color"].default_value = lin(color)
    b.inputs["Emission Strength"].default_value = power
    return m


def phone_case():
    for name, lit in (("komorka", False), ("komorka_dzwoni", True)):
        im = phone_body(lit)
        if lit:                                           # poświata wokół zielonego klawisza
            n = np.asarray(im).astype(np.float32)
            yy, xx = np.mgrid[0:im.height, 0:im.width].astype(np.float32) / S
            d = np.hypot((xx - PAD - 67) / 62, (yy - PAD - 476) / 42)
            k = (np.exp(-d ** 2 * 1.5) * 0.30)[..., None]
            n[..., :3] = n[..., :3] * (1 - k) + np.array([110, 255, 120], np.float32) * k
            im = Image.fromarray(n.clip(0, 255).astype(np.uint8), "RGBA")
        store(name, shadow(im, drop=(4, 10), blur=11, power=0.6))


def phone_glass():
    """Odblask, smugi po palcach i pęknięty prawy górny róg; kładzie się na treść ekranu."""
    rng = np.random.default_rng(17)
    w, h = SCREEN[0] * S, SCREEN[1] * S
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) / S
    t = xx + yy * 0.52
    a = 0.085 * np.clip(1 - np.abs(t - 118) / 44, 0, 1) ** 0.6 + 0.05 * np.clip(1 - np.abs(t - 186) / 12, 0, 1) ** 0.6
    a *= np.clip(1 - yy / 330, 0, 1)
    a += 0.012 * np.clip(noise(rng, w, h, 26, 12), 0, 2)
    k = 3
    cr = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(cr)
    c = (SCREEN[0] - 26, 30)
    ends = []
    for i in range(10):
        ang = math.radians(rng.uniform(0, 360) if i > 8 else i * 40 + rng.uniform(-12, 12))
        x, y, pts = c[0], c[1], [c]
        for _ in range(int(rng.integers(3, 6))):
            ang += rng.uniform(-0.28, 0.28)
            l = rng.uniform(7, 17)
            x, y = x + math.cos(ang) * l, y + math.sin(ang) * l
            pts.append((x, y))
        ends.append(pts)
        d.line([(px * S * k, py * S * k) for px, py in pts], fill=230, width=round(0.8 * S * k), joint="curve")
    for ring in (1, 2):
        for i in range(len(ends) - 1):
            if ring < len(ends[i]) and ring < len(ends[i + 1]) and rng.random() < 0.8:
                p, q = ends[i][ring], ends[i + 1][ring]
                d.line([(p[0] * S * k, p[1] * S * k), (q[0] * S * k, q[1] * S * k)], fill=170, width=round(0.6 * S * k))
    crack = np.asarray(cr.resize((w, h), Image.LANCZOS), np.float32) / 255
    a = np.maximum(a.clip(0, 1), crack * 0.62)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), 14 * S, fill=255)
    dark = np.asarray(ImageChops.offset(cr, 2 * k, 3 * k).resize((w, h), Image.LANCZOS), np.float32) / 255 * 0.35
    alpha = np.maximum(a, dark) * np.asarray(mask, np.float32) / 255
    tone = np.where(dark > a, 0.0, 255.0)
    store("komorka_szklo", Image.fromarray(np.dstack([tone, tone, tone, alpha * 255]).clip(0, 255).astype(np.uint8), "RGBA"))


def bluer(a):
    """Fioletowa koszula na firmowy błękit."""
    m = (a[:, 2] > a[:, 1] * 1.35) & (a[:, 2] > 0.10) & (a[:, 0] > a[:, 1] * 1.05)
    v = a[m, 2]
    a[m, 0], a[m, 1], a[m, 2] = v * 0.10, v * 0.42, v * 1.05
    return a.clip(0, 1)


CALLERS = {                             # model, kolor ściany za plecami
    "szef": (BOSS, "#f2a640"),
    "szwagier": ("assets/characters/grubas/grubas.glb", "#7dbb58"),
    "halinka": ("assets/characters/babcia/babcia.glb", "#ee92b6"),
    "zenek": ("assets/characters/nerd/nerd.glb", "#f0c23c"),
    "gwiazda": ("assets/characters/influ/influ.glb", "#a47ae6"),
    "rywal": ("assets/characters/ziomek/ziomek.glb", "#5a9fe8"),
}


def caller(name):
    """Zdjęcie rozmówcy na górną część ekranu: 256 × 200."""
    path, wall = CALLERS[name]
    top = person(path, bluer if name == "rywal" else None)
    mid = Vector((0, 0, top - 0.345))
    portrait_light(mid)
    man = shoot(256, 200, mid, (0, -1, 0.02), 1.08)
    w, h = man.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    g = np.clip(1 - np.hypot((xx / w - 0.5) * 1.28, yy / h - 0.42) / 0.85, 0, 1)[..., None]
    c = np.array([int(wall[i:i + 2], 16) for i in (1, 3, 5)], np.float32)
    back = Image.fromarray(np.dstack([(c * 0.74 * (1 - g) + np.minimum(c * 1.14 + 16, 255) * g), np.full((h, w), 255.0)]).clip(0, 255).astype(np.uint8), "RGBA")
    cast = Image.new("RGBA", man.size, (30, 14, 6, 255))
    moved = Image.new("L", man.size, 0)
    moved.paste(man.getchannel("A"), (10, 14))
    cast.putalpha(moved.filter(ImageFilter.GaussianBlur(16)).point(lambda v: int(v * 0.35)))
    im = Image.alpha_composite(Image.alpha_composite(back, cast), man)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h + 60), 14 * S, fill=255)
    im.putalpha(mask)
    store("dzwoni_" + name, im)


# --- Warsztat: zdjęcia części -----------------------------------------------------------------------

# Kolory slotów jak w shaders/player_van.gdshader (sRGB, szorstkość); UV.x siatki wskazuje slot.
SLOTS = [(1, 1, 1, .3), (1, 1, 1, .35), (.21, .29, .34, .06), (.13, .13, .14, .75), (.80, .81, .83, .22), (.09, .09, .095, .95), (.70, .74, .78, .12), (.62, .05, .05, .2),
         (1, .55, .08, .25), (.93, .93, .91, .4), (.08, .08, .09, .3), (.48, .33, .22, .85), (.15, .35, 1, .2), (1, .12, .1, .2), (1, .76, .08, .35), (.80, .13, .11, .4),
         (.45, .24, .13, .95), (.55, .36, .20, .7), (.96, .50, .12, .4), (.76, .36, .24, .35), (.66, .67, .70, .35), (.16, .45, .27, .5), (.13, .30, .68, .45), (.92, .86, .72, .7),
         (.05, .05, .06, .8), (.55, .55, .55, .9), (1, .98, .92, .1), (.92, .70, .18, .5), (.45, .46, .48, .6), (.13, .14, .15, .4), (.70, .71, .73, .5), (.95, .10, .08, .2), (.10, .13, .155, .12),
         (.42, .42, .44, .4), (.87, .60, .30, .75), (1, 0, 1, 1)]


def van(names, paint="#f0a02c", rims=None, at=None, half=0):
    """Wybrane części modelu busa w kolorach z gry. at = {nazwa: [przesunięcia]} (np. cztery koła); half = tylko strona o tym znaku X."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/models/van/van.glb"))
    mats = {}
    for i, (r_, g, b, rough) in enumerate(SLOTS):
        color = [r_ * 255, g * 255, b * 255]
        if i in (0, 1):
            color = [int(paint[k:k + 2], 16) * (1 if i == 0 else 0.7) for k in (1, 3, 5)]
        if i == 20 and rims:
            color = [int(rims[k:k + 2], 16) for k in (1, 3, 5)]
        m = mat("slot%d" % i, rough=max(rough, 0.18), metal=0.85 if i in (4, 20) else 0.0, coat=0.4 if i in (0, 2, 14, 18) else 0.0)
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = lin(color)
        if i in (26, 31):
            e = m.node_tree.nodes["Principled BSDF"]
            e.inputs["Emission Color"].default_value = lin(color)
            e.inputs["Emission Strength"].default_value = 0.8
        mats[i] = m
    bpy.context.view_layer.update()
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type != "MESH" or o.name.split(".")[0] not in names:
            if o.type == "MESH":
                bpy.data.objects.remove(o)
            continue
        me = o.data
        uv = me.uv_layers[0].data
        slots = [min(int(uv[p.loop_start].uv.x * 36), 35) for p in me.polygons]
        me.materials.clear()
        used = sorted(set(slots))
        for i in used:
            me.materials.append(mats[i])
        me.polygons.foreach_set("material_index", [used.index(i) for i in slots])
        me.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix()
        if half:
            b = bmesh.new()
            b.from_mesh(me)
            bmesh.ops.delete(b, geom=[f for f in b.faces if f.calc_center_median().x * half < 0], context="FACES")
            b.to_mesh(me)
            b.free()
        for k, move in enumerate((at or {}).get(o.name.split(".")[0], [])):
            c = o if k == 0 else o.copy()
            if k:
                bpy.context.scene.collection.objects.link(c)
            c.matrix_world = Matrix.Translation(move[0]) @ Matrix.Rotation(move[1] if len(move) > 1 else 0, 4, "Z")


FRONT, BACK, LEFT, FACE = (-0.45, -1, 0.30), (0.50, 1, 0.34), (-1, -0.42, 0.24), (1, -0.42, 0.20)
WHEELS = [((-0.665, -1.01, 0.30), math.pi), ((0.665, -1.01, 0.30),), ((-0.665, 0.61, 0.30), math.pi), ((0.665, 0.61, 0.30),)]     # osie jak w grze: TRACK_U, AXLE_F_U, AXLE_R_U w van.gd
BODY = ["cab", "box", "box_trim", "chassis", "door", "bumper_0", "grille_0", "exhaust_0"]


def engine():
    """Widlasta ósemka ze sprężarką na górze."""
    iron, alu, red, black, belt = mat("zeliwo", "#5d626b", 0.5, 0.6), mat("alu", "#c3c8cf", 0.3, 0.9), mat("glowica", "#c8321f", 0.35, coat=0.5), mat("czarny", "#242327", 0.6), mat("pasek", "#1a191c", 0.85)
    puff("blok", (1.3, 1.7, 0.75), (0, 0, 0.55), iron, 0.10)
    puff("miska", (0.9, 1.5, 0.34), (0, 0, 0.12), black, 0.2)
    for s in (-1, 1):
        puff("glowica", (0.52, 1.66, 0.34), (s * 0.55, 0, 1.06), alu, 0.12, turn=(0, math.radians(38 * s), 0))
        puff("pokrywa", (0.40, 1.60, 0.20), (s * 0.70, 0, 1.25), red, 0.35, turn=(0, math.radians(38 * s), 0))
        for i in range(4):
            y = -0.60 + i * 0.40
            rod((s * 0.80, y, 0.88), (s * 1.16, y - 0.05, 0.55), 0.085, mat("rura", "#b98f5e", 0.3, 0.9))
        rod((s * 1.16, -0.80, 0.52), (s * 1.16, 0.86, 0.46), 0.12, mat("kolektor", "#b98f5e", 0.3, 0.9))
    puff("sprezarka", (0.62, 1.2, 0.40), (0, 0.05, 1.46), alu, 0.18)
    for i in range(6):
        puff("zebro", (0.66, 0.05, 0.42), (0, -0.42 + i * 0.19, 1.47), iron, 0.2)
    puff("wlot", (0.60, 0.72, 0.30), (0, 0.0, 1.82), red, 0.25)
    for x in (-0.16, 0.16):
        c = lathe("gardziel", [(0.13, 0.0), (0.15, 0.03), (0.15, 0.10), (0.11, 0.10), (0.10, 0.0)], alu, 32)
        c.location = (x, -0.36, 1.82)
        c.rotation_euler.x = math.radians(90)
    for x, z, r_ in ((0, 0.42, 0.30), (0.42, 0.95, 0.17), (-0.42, 0.95, 0.17), (0, 1.44, 0.21)):
        w = lathe("kolo", [(0, 0.10), (r_ * 0.4, 0.10), (r_ * 0.5, 0.04), (r_ * 0.86, 0.04), (r_, 0.10), (r_, -0.02), (0, -0.02)], alu, 48)
        w.location = (x, -0.90, z)
        w.rotation_euler.x = math.radians(90)
        t = lathe("pas", [(r_ * 1.0, 0.075), (r_ * 1.06, 0.075), (r_ * 1.06, 0.0), (r_ * 1.0, 0.0)], belt, 48)
        t.location = (x, -0.90, z)
        t.rotation_euler.x = math.radians(90)


def brake():
    disc, cal, hub = mat("tarcza", "#b4b9c1", 0.28, 0.95), mat("zacisk", "#cc2a1f", 0.32, coat=0.7), mat("piasta", "#4b4e56", 0.45, 0.8)
    holes = [[(R * math.cos(a) + 0.045 * math.cos(-k * math.tau / 12), R * math.sin(a) + 0.045 * math.sin(-k * math.tau / 12)) for k in range(12)]
             for n, R, off in ((18, 0.82, 0), (18, 0.68, 0.17)) for a in (i * math.tau / n + off for i in range(n))]
    d = slab("tarcza", [(math.cos(i * math.tau / 96), math.sin(i * math.tau / 96)) for i in range(96)], 0.10, disc, 0.012, holes=holes)
    h = lathe("piasta", [(0, 0.24), (0.14, 0.24), (0.16, 0.20), (0.34, 0.18), (0.40, 0.12), (0.42, 0.0)], hub, 64)
    parts = [d, h]
    for i in range(5):
        n = lathe("sruba", [(0, 0.10), (0.035, 0.10), (0.045, 0.08), (0.045, 0)], disc, 12)
        n.location = (0.27 * math.cos(i * math.tau / 5), 0.27 * math.sin(i * math.tau / 5), 0.17)
        parts.append(n)
    arc = [(R * math.cos(math.radians(a)), R * math.sin(math.radians(a))) for R, aa in ((1.12, range(20, 86, 5)), (0.56, range(85, 19, -5))) for a in aa]
    parts.append(slab("zacisk", arc, 0.42, cal, 0.06, z=0.21))
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(90), 4, "X") @ q.matrix_world


def shock():
    spring, tube, rubber = mat("sprezyna", "#d8321f", 0.35, coat=0.6), mat("tuleja", "#c6cad1", 0.22, 1.0), mat("guma", "#26242a", 0.75)
    parts = [lathe("trzon", [(0, -1.5), (0.10, -1.5), (0.10, 0.2), (0, 0.2)], tube, 40), lathe("cylinder", [(0, 0.0), (0.21, 0.0), (0.23, 0.04), (0.23, 1.15), (0.20, 1.2), (0, 1.2)], mat("cyl", "#e8a12a", 0.35, coat=0.5), 48),
             lathe("talerz1", [(0, -1.32), (0.44, -1.32), (0.46, -1.27), (0.40, -1.22), (0, -1.22)], tube, 48), lathe("talerz2", [(0, 0.72), (0.40, 0.72), (0.46, 0.77), (0.44, 0.82), (0, 0.82)], tube, 48)]
    n, k, verts = 260, 14, []
    for i in range(n + 1):
        t = i / n
        a = t * math.tau * 6.0
        c = Vector((0.36 * math.cos(a), 0.36 * math.sin(a), -1.18 + 1.86 * t))
        tang = Vector((-0.36 * math.sin(a) * 6 * math.tau, 0.36 * math.cos(a) * 6 * math.tau, 1.86)).normalized()
        n1 = tang.cross(Vector((0, 0, 1))).normalized()
        n2 = tang.cross(n1)
        verts += [c + (n1 * math.cos(b) + n2 * math.sin(b)) * 0.07 for b in (j * math.tau / k for j in range(k))]
    parts.append(mesh("sprezyna", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n) for j in range(k)], spring, True))
    for z in (-1.62, 1.32):
        o = lathe("oczko", [(0.09, -0.13), (0.09, 0.13), (0.20, 0.13), (0.20, -0.13), (0.09, -0.13)], rubber, 40)
        o.matrix_world = Matrix.Translation((0, 0, z)) @ Matrix.Rotation(math.radians(90), 4, "X")
        parts.append(o)
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(32), 4, "Y") @ q.matrix_world


def axle():
    """Napęd: most z dyferencjałem i dwoma kołami."""
    van(["tire_0", "rim_0"], at={"tire_0": [((-0.75, 0, 0), math.pi), ((0.75, 0, 0),)], "rim_0": [((-0.75, 0, 0), math.pi), ((0.75, 0, 0),)]})
    iron = mat("most", "#6a6f78", 0.45, 0.7)
    rod((-0.72, 0, 0), (0.72, 0, 0), 0.055, iron)
    puff("dyfer", (0.34, 0.36, 0.34), (0, 0, 0), mat("dyfer", "#c8321f", 0.35, coat=0.5), 0.45)
    rod((0, -0.10, 0), (0, -0.75, 0.10), 0.05, mat("wal", "#c3c8cf", 0.3, 0.9))


def spray(color_only):
    """Puszka sprayu. Druga wersja ma tylko barwione części (nasadka, etykieta), reszta je zasłania: gra nakłada ją w kolorze lakieru."""
    def build():
        tin, dark, white = mat("blacha", "#cdd2d9", 0.24, 1.0), mat("dysza", "#f3efe6", 0.45), mat("pasek", "#f6f1e4", 0.4, coat=0.3)
        paint = mat("kolor", "#f4f4f4", 0.30, coat=0.7)
        plain = [lathe("dno", [(0, 0), (0.44, 0), (0.48, 0.03), (0.48, 0.09), (0.45, 0.12)], tin, 80), lathe("gora", [(0.45, 1.50), (0.48, 1.53), (0.48, 1.58), (0.42, 1.66), (0.28, 1.76), (0.22, 1.78), (0.22, 1.83), (0, 1.83)], tin, 80),
                 lathe("pas", [(0.4535, 0.98), (0.4535, 1.10)], white, 80), lathe("pas2", [(0.4535, 0.30), (0.4535, 0.35)], white, 80),
                 lathe("dysza", [(0, 1.83), (0.11, 1.83), (0.11, 2.02), (0.135, 2.04), (0.135, 2.17), (0.10, 2.22), (0, 2.22)], dark, 40)]
        hole = lathe("otwor", [(0, 0.012), (0.03, 0.012), (0.035, 0)], mat("otwor", "#2b2622", 0.8), 20)
        hole.location, hole.rotation_euler = (0, -0.130, 2.11), (math.radians(90), 0, 0)
        plain.append(hole)
        tinted = [lathe("puszka", [(0.45, 0.12), (0.45, 1.50)], paint, 80), lathe("kolnierz", [(0.22, 1.80), (0.26, 1.80), (0.27, 1.90), (0.24, 1.93), (0.12, 1.93)], paint, 60)]
        if color_only:
            for o in plain:
                o.is_holdout = True
        bpy.context.view_layer.update()
        for o in plain + tinted:
            o.matrix_world = Matrix.Rotation(math.radians(9), 4, "Y") @ o.matrix_world
    return build


def sticker():
    """Okrągła naklejka z gwiazdą, której brzeg odkleja się od podkładu."""
    n, k = 96, 40
    face, star_, back = mat("folia", "#22424f", 0.30, coat=0.8), mat("gwiazda", "#f3ead2", 0.35, coat=0.6), mat("spod", "#e9e4d8", 0.7)

    def lay(x, y, z):
        """Prawy dolny brzeg zawija się i kładzie spodem do góry."""
        d, R, top = (x - y) / math.sqrt(2) - 0.42, 0.13, 2.75
        if d <= 0:
            return x, y, z
        ang = min(d / R, top)
        rest = max(d - R * top, 0.0)
        along, up = (R - z) * math.sin(ang) + rest * math.cos(ang), R - (R - z) * math.cos(ang) + rest * math.sin(ang)
        k = (d - along) / math.sqrt(2)
        return x - k, y + k, up
    for m, z in ((back, 0.0), (face, 0.012)):
        verts, faces = [], []
        for j in range(k + 1):
            for i in range(n):
                a = i * math.tau / n
                verts.append(lay(j / k * math.cos(a), j / k * math.sin(a), z))
        faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k) for i in range(n)]
        mesh("folia", verts, faces, m, True)
    pts = [(0.62 * (1 if i % 2 == 0 else 0.45) * math.sin(i * math.pi / 5), 0.62 * (1 if i % 2 == 0 else 0.45) * math.cos(i * math.pi / 5)) for i in range(10)]
    verts, faces = [], []
    m_ = 14
    for i in range(10):                                   # gwiazda z drobnych trójkątów, żeby gięła się z folią
        a, b = Vector(pts[i]), Vector(pts[(i + 1) % 10])
        base = len(verts)
        for r_ in range(m_ + 1):
            for c in range(m_ + 1):
                q = (a * (1 - c / m_) + b * (c / m_)) * (r_ / m_)
                verts.append(lay(q.x, q.y, 0.022))
        faces += [(base + r_ * (m_ + 1) + c, base + r_ * (m_ + 1) + c + 1, base + (r_ + 1) * (m_ + 1) + c + 1, base + (r_ + 1) * (m_ + 1) + c) for r_ in range(m_) for c in range(m_)]
    mesh("gwiazda", verts, faces, star_, True)
    bpy.context.view_layer.update()
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.matrix_world = Matrix.Rotation(math.radians(84), 4, "X") @ o.matrix_world


def grille():
    """Chromowana atrapa chłodnicy: gruba rama, pionowe żebra i pomarańczowy znaczek."""
    chrome, dark, slat = mat("chrom", "#eef1f6", 0.10, 1.0), mat("tyl", "#17161a", 0.9), mat("zebra", "#dfe4ec", 0.14, 1.0)

    def shape(k):
        pts = []
        for cx, cy, r, a in ((0.92, 0.42, 0.26, 0), (-0.92, 0.42, 0.26, 90), (-0.66, -0.46, 0.26, 180), (0.66, -0.46, 0.26, 270)):
            pts += [(cx + (r - k) * math.cos(math.radians(a + 90 * i / 10)), cy + (r - k) * math.sin(math.radians(a + 90 * i / 10))) for i in range(11)]
        return pts
    parts = [slab("rama", shape(0.0), 0.34, chrome, 0.075, holes=[shape(0.17)], segments=8), slab("tyl", shape(0.10), 0.05, dark, 0.01, z=-0.22)]
    for i in range(-5, 6):
        x = i * 0.165
        parts.append(slab("zebro", [(x + a * 0.05, y) for a, y in ((-1, -0.62), (1, -0.62), (1, 0.60), (-1, 0.60))], 0.16, slat, 0.02, z=-0.05))
    parts.append(slab("belka", [(-1.05, -0.05), (1.05, -0.05), (1.05, 0.07), (-1.05, 0.07)], 0.12, chrome, 0.03, z=0.0))
    ring = lathe("obwodka", [(0, 0), (0.30, 0), (0.33, 0.03), (0.33, 0.09), (0.29, 0.12), (0.26, 0.10), (0, 0.10)], chrome, 64)
    face = lathe("znaczek", [(0, 0.125), (0.24, 0.115), (0.265, 0.10)], mat("znaczek", "#f08a1c", 0.25, coat=0.9), 64)
    parts += [ring, face]
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(82), 4, "X") @ q.matrix_world


def side_sill():
    """Dół boku auta: dwa koła w nadkolach, a między nimi wystający pomarańczowy próg z wlotami."""
    van(["tire_0", "rim_4"], at={k: [((0, y, 0.30), math.pi) for y in (-0.88, 0.88)] for k in ("tire_0", "rim_4")})
    side, paint, dark = mat("bok", "#5f7f95", 0.30, coat=0.7), mat("prog", "#f5861a", 0.26, coat=0.8), mat("czarne", "#1f1d22", 0.6)

    def arch(cy, r, a0, a1):
        return [(cy + r * math.cos(math.radians(a0 + (a1 - a0) * i / 24)), 0.30 + r * math.sin(math.radians(a0 + (a1 - a0) * i / 24))) for i in range(25)]
    lift = 6
    body = slab("bok", arch(-0.88, 0.40, 180 - lift, lift) + arch(0.88, 0.40, 180 - lift, lift) + [(1.36, 0.34), (1.36, 1.10), (1.32, 1.20), (1.22, 1.24), (-1.22, 1.24), (-1.32, 1.20), (-1.36, 1.10), (-1.36, 0.34)], 0.26, side, 0.05, segments=6)
    back = slab("nadkole", [(-1.28, 0.34), (1.28, 0.34), (1.28, 0.90), (-1.28, 0.90)], 0.05, dark, 0.01, z=-0.24)
    line = slab("listwa", [(-1.30, 0.92), (1.30, 0.92), (1.30, 0.98), (-1.30, 0.98)], 0.04, dark, 0.012, z=0.012)
    sill_ = slab("prog", arch(-0.88, 0.41, -34, 34) + arch(0.88, 0.41, 146, 214), 0.36, paint, 0.07, z=0.16, segments=8)
    lip = slab("lotka", [(-0.58, -0.02), (0.58, -0.02), (0.56, 0.09), (-0.56, 0.09)], 0.44, dark, 0.035, z=0.26)
    vents = [slab("wlot", [(y - 0.04, 0.18), (y + 0.05, 0.18), (y + 0.11, 0.42), (y + 0.02, 0.42)], 0.05, dark, 0.012, z=0.175) for y in (-0.24, -0.03, 0.18)]
    bpy.context.view_layer.update()
    turn = Matrix.Translation((-0.02, 0, 0)) @ Matrix(((0, 0, -1, 0), (-1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    for o in [body, back, line, sill_, lip, *vents]:
        o.matrix_world = turn @ o.matrix_world


def polisher():
    """Polerka: pomarańczowy korpus, czarne uchwyty i żółta gąbka, która błyszczy."""
    body, dark, foam, grey = mat("korpus", "#f0861e", 0.30, coat=0.6), mat("uchwyt", "#232127", 0.6), mat("gabka", "#ffd23c", 0.85, spec=0.2), mat("stal2", "#c9ced6", 0.25, 1.0)
    lathe("gabka", [(0, 0), (0.70, 0), (0.80, 0.05), (0.82, 0.16), (0.76, 0.28), (0.60, 0.32), (0, 0.32)], foam, 80)
    lathe("talerz", [(0, 0.32), (0.58, 0.32), (0.58, 0.40), (0.30, 0.46), (0, 0.46)], dark, 72)
    lathe("szyjka", [(0.20, 0.44), (0.20, 0.60), (0.34, 0.62), (0.38, 0.70), (0.38, 1.02), (0.30, 1.14), (0, 1.18)], body, 64)
    lathe("pier", [(0.385, 0.74), (0.40, 0.76), (0.40, 0.84), (0.385, 0.86)], grey, 64)
    rod((0.10, 0, 0.88), (1.15, 0, 0.98), 0.29, body, 48)
    rod((1.08, 0, 0.97), (2.05, 0, 1.06), 0.24, dark, 48)
    puff("spust", (0.46, 0.14, 0.12), (1.42, 0, 0.77), mat("spust", "#d8402c", 0.4), 0.4)
    rod((0, -0.30, 0.88), (0, -1.02, 0.98), 0.13, dark, 40)


def muffler():
    """Tłumik: puszka na opaskach, wygięta rura i dwie chromowane końcówki."""
    can, pipe, chrome, dark, band = mat("puszka", "#aeb4bd", 0.30, 0.9), mat("rura", "#8f7a68", 0.38, 0.8), mat("chrom", "#eef0f4", 0.08, 1.0), mat("sadza", "#171518", 0.95), mat("opaska", "#d8402c", 0.35, coat=0.5)

    def lying(o, at=(0, 0, 0)):
        o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(90), 4, "Y")
        return o
    body = lathe("puszka", [(0, -0.92), (0.26, -0.92), (0.40, -0.86), (0.44, -0.78), (0.44, 0.78), (0.40, 0.86), (0.26, 0.92), (0, 0.92)], can, 72)
    body.scale.y = 1.25
    bpy.context.view_layer.update()
    body.data.transform(Matrix.Scale(1.25, 4, (0, 1, 0)))
    body.scale.y = 1.0
    lying(body)
    for x in (-0.46, 0.46):
        b_ = lathe("opaska", [(0.445, -0.06), (0.475, -0.05), (0.475, 0.05), (0.445, 0.06)], band, 72)
        b_.data.transform(Matrix.Scale(1.25, 4, (0, 1, 0)))
        lying(b_, (x, 0, 0))
    n, k, verts = 60, 24, []
    path = [Vector((-0.85, 0, 0)), Vector((-1.25, 0, 0.0)), Vector((-1.55, 0, 0.12)), Vector((-1.75, 0, 0.42)), Vector((-1.95, 0, 0.66)), Vector((-2.35, 0, 0.74))]
    pts = []
    for i in range(n + 1):                                # gładka krzywa przez punkty (Catmull-Rom)
        t = i / n * (len(path) - 1)
        q = min(int(t), len(path) - 2)
        f = t - q
        p0, p1, p2, p3 = path[max(q - 1, 0)], path[q], path[q + 1], path[min(q + 2, len(path) - 1)]
        pts.append(0.5 * ((2 * p1) + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3))
    for i, c in enumerate(pts):
        t = (pts[min(i + 1, n)] - pts[max(i - 1, 0)]).normalized()
        n1 = Vector((0, 1, 0))
        n2 = t.cross(n1)
        verts += [c + (n1 * math.cos(b) + n2 * math.sin(b)) * 0.14 for b in (j * math.tau / k for j in range(k))]
    mesh("rura", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(n) for j in range(k)], pipe, True)
    for y in (-0.27, 0.27):
        lying(lathe("koncowka", [(0.15, 0.0), (0.155, 0.25), (0.19, 0.55), (0.225, 0.78), (0.235, 0.81), (0.215, 0.82), (0.19, 0.72), (0.14, 0.40)], chrome, 56), (0.86, y, 0))
        lying(lathe("srodek", [(0, 0.45), (0.17, 0.45)], dark, 40), (0.86, y, 0))


def cargo_hold():
    """Paka busa od tyłu, bez klapy: mata na podłodze i zaklejone kartony."""
    van(["box", "box_trim", "cargo_1"], paint="#3f9f4c")
    kraft, tape = mat("karton", "#c98f55", 0.85, spec=0.2), mat("tasma2", "#ecd9ae", 0.4, coat=0.4)
    for x, y, z, w, d, h in ((-0.27, 1.22, 0.53, 0.46, 0.44, 0.38), (0.27, 1.18, 0.53, 0.48, 0.50, 0.46), (-0.24, 1.20, 0.91, 0.40, 0.40, 0.34)):
        puff("karton", (w, d, h), (x, y, z + h / 2), kraft, 0.03)
        puff("tasma", (w * 0.18, d * 1.012, h * 1.012), (x, y, z + h / 2), tape, 0.01)


def headlight():
    ring, bowl = mat("ramka", "#d9dde4", 0.12, 1.0), mat("odblask", "#f4f2ea", 0.10, 1.0)
    parts = [lathe("ramka", [(0.98, -0.05), (1.10, -0.02), (1.14, 0.06), (1.08, 0.16), (0.98, 0.14), (0.94, 0.04)], ring, 96), lathe("misa", [(0.0, -0.42), (0.30, -0.40), (0.62, -0.26), (0.85, -0.08), (0.96, 0.08)], bowl, 96),
             lathe("tyl", [(0, -0.75), (0.45, -0.72), (0.80, -0.45), (1.02, 0.0)], mat("tyl", "#2b2a30", 0.5), 64), lathe("zarowka", [(0, 0.10), (0.12, 0.08), (0.19, -0.02), (0.18, -0.16), (0.10, -0.40)], glow("#ffe9a6", 9.0), 48)]
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(90), 4, "X") @ q.matrix_world


def neons():
    for i, (c, z) in enumerate((("#2f6bff", 0.0), ("#ff2fb0", 0.42), ("#35ff5a", 0.84))):
        rod((-1.25 + i * 0.12, 0, z), (1.05 + i * 0.12, 0, z), 0.10, glow(c, 3.2))
        for x in (-1.30, 1.10):
            rod((x + i * 0.12 - 0.08, 0, z), (x + i * 0.12 + 0.13, 0, z), 0.135, mat("koncowka", "#c9cdd4", 0.25, 1.0))


def bulb_horn():
    """Mosiężna trąbka z gumową gruszką."""
    brass, rubber = mat("mosiadz", "#e3a93b", 0.18, 1.0), mat("gruszka", "#c22a20", 0.45, coat=0.3)
    parts = [lathe("dzwon", [(0.085, 0.0), (0.09, 0.7), (0.13, 1.15), (0.24, 1.45), (0.48, 1.70), (0.62, 1.78), (0.65, 1.82), (0.61, 1.82), (0.45, 1.72), (0.20, 1.45), (0.08, 1.1)], brass, 72),
             lathe("gruszka", [(0, -1.02), (0.22, -0.99), (0.40, -0.84), (0.46, -0.60), (0.40, -0.34), (0.20, -0.10), (0.11, 0.0), (0.11, 0.06)], rubber, 56), lathe("opaska", [(0.12, 0.02), (0.15, 0.03), (0.15, 0.13), (0.12, 0.14)], brass, 40)]
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(66), 4, "Y") @ q.matrix_world


def glass():
    """Przyciemniona szyba w uszczelce."""
    pane = [(-1.15, -0.62), (1.05, -0.62), (1.22, 0.62), (-0.86, 0.62)]
    def soft(k):
        cx, cy = 0.06, 0.0
        return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in pane]
    parts = [slab("uszczelka", soft(1.08), 0.14, mat("uszczelka", "#1c1b20", 0.7), 0.05), slab("szyba", soft(0.96), 0.06, mat("szyba", "#22303a", 0.06, coat=1.0, metal=0.35), 0.015, z=0.02)]
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(78), 4, "X") @ q.matrix_world


def paint_can():
    """Puszka farby z zaciekiem i wałek."""
    tin, paint = mat("puszka", "#c6ccd4", 0.28, 0.95), mat("farba", "#f07c1a", 0.42, spec=0.3)
    lathe("puszka", [(0, 0), (0.74, 0), (0.78, 0.03), (0.76, 0.07), (0.76, 1.32), (0.80, 1.36), (0.80, 1.42), (0.70, 1.42), (0.70, 1.30)], tin, 96)
    slab("farba", [(0.71 * math.cos(i * math.tau / 64), 0.71 * math.sin(i * math.tau / 64)) for i in range(64)], 0.05, paint, 0.01, z=1.35)
    for a, l, w in ((-1.9, 0.72, 0.13), (-1.45, 1.02, 0.16), (-1.08, 0.50, 0.12), (-2.3, 0.38, 0.11)):
        puff("zaciek", (w * 2, 0.10, l), (0.79 * math.cos(a), 0.79 * math.sin(a), 1.43 - l / 2), paint, 0.49, turn=(0, 0, a + math.pi / 2))
    lathe("brzeg", [(0.68, 1.41), (0.74, 1.455), (0.81, 1.43), (0.82, 1.38), (0.80, 1.36)], paint, 96)
    rod((-0.55, 0.15, 1.75), (0.62, -0.10, 2.02), 0.20, paint, 48)
    grey = mat("drut", "#aab0b8", 0.3, 1.0)
    rod((0.62, -0.10, 2.02), (0.86, -0.15, 2.07), 0.035, grey)
    rod((0.86, -0.15, 2.07), (0.95, 0.02, 1.68), 0.035, grey)
    rod((0.95, 0.02, 1.68), (0.42, 0.02, 1.52), 0.035, grey)


def padlock():
    body, ring = mat("mosiadz", "#eab040", 0.32, 0.45, coat=0.4), mat("palak", "#c9ced6", 0.2, 1.0)
    puff("korpus", (1.25, 0.46, 1.0), (0, 0, 0.5), body, 0.30)
    n, k, verts = 40, 16, []
    pts = [Vector((-0.40, 0, 0.9)), Vector((-0.40, 0, 1.25))] + [Vector((-0.40 * math.cos(i / 20 * math.pi), 0, 1.25 + 0.42 * math.sin(i / 20 * math.pi))) for i in range(1, 20)] + [Vector((0.40, 0, 1.25)), Vector((0.40, 0, 0.9))]
    for i, c in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n1 = Vector((0, 1, 0))
        n2 = t.cross(n1)
        verts += [c + (n1 * math.cos(b) + n2 * math.sin(b)) * 0.10 for b in (j * math.tau / k for j in range(k))]
    mesh("palak", verts, [(i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j) for i in range(len(pts) - 1) for j in range(k)], ring, True)
    dark = mat("dziurka", "#2a1b0e", 0.9)
    h = lathe("dziurka", [(0, 0.02), (0.11, 0.02), (0.12, 0)], dark, 32)
    h.location, h.rotation_euler = (0, -0.225, 0.58), (math.radians(90), 0, 0)
    puff("rowek", (0.10, 0.03, 0.26), (0, -0.225, 0.42), dark, 0.2)


# --- HUD: znaczniki kompasu, ikony liczb, tarcza auta, wybuch --------------------------------------------------------

def garage():
    """Siedziba w miniaturze: hala z bramą i szyldem."""
    wall, roof, door, dark, sign_ = mat("mur", "#f3e3c2", 0.7), mat("dach", "#c8502c", 0.5, coat=0.2), mat("brama", "#6d7f8f", 0.4, coat=0.3), mat("cien", "#2d2a30", 0.7), mat("szyld", "#ffb42e", 0.4, coat=0.3)
    puff("hala", (2.1, 1.2, 1.15), (0, 0, 0.575), wall, 0.06); puff("dach", (2.32, 1.42, 0.20), (0, 0, 1.24), roof, 0.3); puff("wneka", (1.34, 0.10, 0.86), (0, -0.60, 0.43), dark, 0.1)
    for i in range(5):
        puff("listwa", (1.24, 0.10, 0.145), (0, -0.66, 0.09 + i * 0.165), door, 0.35)
    puff("szyld", (0.96, 0.12, 0.26), (0, -0.70, 1.23), sign_, 0.3)


MARKS = {  # nazwa: (kolor, co na nim stoi, powiększenie, przesunięcie w górę)
    "cel_hq": ("#f0922c", "garaz", 1.02, 3), "cel_pickup": ("#3f8fe0", "pudelko", 0.92, 3), "cel_delivery": ("#46b05a", "dom", 1.0, 4), "cel_van": ("#ffd23f", "bus", 1.12, 1), "cel_rival": ("#dd4a38", "bus_rywal", 1.12, 1),
    "cel_thief": ("#dd4a38", "@assets/ui/sprzet/loot_bag.png", 0.80, 3), "cel_heist": ("#a79ae6", "@assets/ui/sprzet/balaclava.png", 0.86, 2), "cel_casino": ("#c8283c", "kanapa", 1.04, 1), "cel_call": ("#f07ab8", "telefon", 0.92, 1),
}


def compass_mark(name):
    """Okrągły znacznik: plastikowy krążek z kremowym rantem, a na nim przedmiot, który lekko wystaje."""
    color, what, k, up = MARKS[name]; fresh(110)
    parts = [slab("rant", _disc(0.30), 0.07, mat("rant", "#fff6e2", 0.42, coat=0.35), 0.020), slab("pole", _disc(0.250), 0.05, mat("pole", color, 0.45, coat=0.3), 0.010, z=0.006)]
    bpy.context.view_layer.update(); oblique(parts, 0.07, 4); studio(1.0, 0.9, 1.2)
    disc = np.asarray(shoot(60 + 20, 60 + 4 + 20, (0, -0.02))).astype(np.float32); disc[..., :3] *= 1.20
    base = shadow(Image.fromarray(disc.clip(0, 255).astype(np.uint8), "RGBA"), drop=(1, 3), blur=3, power=0.45, touch=0.5)
    path = os.path.join(ROOT, what[1:]) if what[0] == "@" else os.path.join(OUT, what + ".webp"); it = Image.open(path).convert("RGBA"); it = it.crop(it.getchannel("A").point(lambda v: 255 if v > 90 else 0).getbbox())
    side = 46 * S * k; q = side / max(it.size); it = it.resize((round(it.width * q), round(it.height * q)), Image.LANCZOS)
    layer = Image.new("RGBA", base.size); layer.paste(it, ((base.width - it.width) // 2, round(base.height / 2 - it.height / 2 - up * S)), it)
    store(name, Image.alpha_composite(base, shadow(layer, drop=(0.5, 2), blur=1.6, power=0.45, touch=0.3)))


def vase():
    """Straty: pęknięty wazon."""
    glaze, dark = mat("szkliwo", "#2fa79c", 0.22, coat=0.6), mat("pekniecie", "#17302f", 0.8)
    lathe("wazon", [(0, 0), (0.34, 0), (0.40, 0.05), (0.44, 0.14), (0.68, 0.50), (0.74, 0.80), (0.66, 1.10), (0.40, 1.38), (0.33, 1.52), (0.44, 1.68), (0.47, 1.72), (0.43, 1.74), (0.30, 1.56), (0, 1.5)], glaze, 96)
    lathe("pas", [(0.690, 0.94), (0.716, 0.96), (0.700, 1.02), (0.672, 1.03)], mat("pas", "#fff1d2", 0.4, coat=0.4), 96)
    prof = lambda z: 0.44 + 0.30 * math.sin(max(0, min(1, (z - 0.14) / 1.3)) * math.pi) ** 0.8
    zig = [(-0.10, 1.20), (0.10, 0.96), (-0.06, 0.80), (0.14, 0.52), (0.02, 0.34)]
    for (a0, z0), (a1, z1) in zip(zig, zig[1:]):
        for t in np.linspace(0, 1, 14):
            a, z = a0 + (a1 - a0) * t - math.pi / 2 - 0.22, z0 + (z1 - z0) * t; r = prof(z) + 0.005
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.036, location=(r * math.cos(a), r * math.sin(a), z), segments=12, ring_count=8); bpy.context.object.data.materials.append(dark)


def kettlebell():
    iron = mat("zeliwo", "#5d5a6a", 0.38, 0.35, coat=0.3); lathe("kula", [(0, 0), (0.40, 0), (0.50, 0.03)] + [(0.72 * math.cos(math.radians(a)), 0.60 + 0.66 * math.sin(math.radians(a))) for a in range(-50, 86, 8)] + [(0, 1.27)], iron, 96)
    pts = [Vector((0.36 * math.cos(math.radians(a)) * (1.15 if 40 < a < 140 else 1.0), 0, 1.12 + 0.46 * math.sin(math.radians(a)))) for a in range(-8, 189, 7)]
    for a, b in zip(pts, pts[1:]):
        rod(a, b, 0.105, iron, 24)
    for p in pts:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.105, location=p, segments=20, ring_count=12); bpy.context.object.data.materials.append(iron); bpy.context.object.data.polygons.foreach_set("use_smooth", [True] * len(bpy.context.object.data.polygons))


DIAL = 112                              # promień białego pola, jak HudVehicle.DIAL_R


def car_dial():
    """Tarcza z deski rozdzielczej: chromowana obręcz i kremowe pole; podziałkę i liczby pisze gra."""
    fresh(150); R = DIAL / 100; chrome = steel("#dfe3ea", 0.18); rng = np.random.default_rng(6); skin, _ = paper_skin(DIAL * 2, DIAL * 2, rng, (255, 246, 226), 0.8)
    lathe("obrecz", [(R - 0.02, -0.05), (R - 0.02, 0.05), (R + 0.02, 0.10), (R + 0.07, 0.115), (R + 0.12, 0.08), (R + 0.145, 0.0), (R + 0.145, -0.08)], chrome, 128)
    lathe("czarna", [(R - 0.045, 0.012), (R - 0.045, 0.04), (R - 0.015, 0.05), (R, 0.02)], mat("czern", "#2b2320", 0.5), 128)
    f = slab("pole", _disc(R, 128), 0.04, mat("pole", rough=0.75, image=skin), 0.002, z=0.0, uv_size=(R * 2, R * 2))
    studio(2.4, 2.4, 1.1, far=1.4); store("zegar", shadow(shoot(DIAL * 2 + 60, DIAL * 2 + 60), drop=(2, 6), blur=7, power=0.5, touch=0.5))


def car_needle():
    """Wskazówka w prawo, oś obrotu w środku obrazka."""
    fresh(120); red = mat("czerwona", "#d8402f", 0.35, coat=0.4); L = (DIAL - 14) / 100
    slab("wsk", [(-0.24, -0.045), (0, -0.055), (L, -0.012), (L, 0.012), (0, 0.055), (-0.24, 0.045)], 0.04, red, 0.012, z=0.05)
    lathe("os", [(0, 0.10), (0.07, 0.097), (0.115, 0.07), (0.125, 0.03), (0.125, 0)], steel("#dfe3ea", 0.22), 64)
    studio(2.0, 1.0, 1.1); store("wskazowka", shadow(shoot(DIAL * 2 + 20, 60), drop=(1, 4), blur=2.5, power=0.45, touch=0.35))


def burst():
    """Komiksowy wybuch z kartonu, do barwienia."""
    fresh(120); r = random.Random(4); out = []
    for i in range(22):
        a = math.tau * i / 22; q = (0.84 if i % 2 == 0 else 0.56) * r.uniform(0.90, 1.10); out.append((q * 1.28 * math.cos(a), q * math.sin(a)))
    o = slab("wybuch", out, 0.09, mat("karton", "#f4f2ee", 0.6, coat=0.15), 0.018); bpy.context.view_layer.update(); oblique([o], 0.09, 6); studio(2.2, 1.8, 1.25)
    store("wybuch", shadow(neutral_tint(shoot(250, 196, (0, -0.03))), drop=(2, 5), blur=5, power=0.45, touch=0.5))


def pointer():
    """Dziób nad miarką kompasu."""
    fresh(120); o = slab("dziob", [(-0.095, 0.075), (0.095, 0.075), (0.095, 0.02), (0, -0.095), (-0.095, 0.02)], 0.05, mat("plastik", "#d8402f", 0.35, coat=0.5), 0.016); bpy.context.view_layer.update(); oblique([o], 0.05, 3); studio(0.8, 0.6, 1.2)
    store("dziob", shadow(shoot(36, 38, (0, -0.01)), drop=(0.5, 2), blur=1.8, power=0.45, touch=0.5))


# --- Kieszeń na sprzęt (HudPockets) -----------------------------------------------------------------------------------

def _denim(w, h, rng, color=(66, 98, 146)):
    """Dżins: skośny splot, przetarcia i bump z tego samego wzoru."""
    W, H = round(w * S * 2), round(h * S * 2); y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    twill = 0.5 + 0.5 * np.sin((x + y * 1.0) * math.tau / 5.0); worn = 0.5 * noise(rng, W, H, 26 * S, 20 * S) + 0.3 * noise(rng, W, H, 3, 1)
    t = 0.90 + 0.13 * twill + 0.045 * worn + 0.03 * noise(rng, W, H, 0.6, 5)
    return Image.fromarray((np.array(color, np.float32) * t[..., None]).clip(0, 255).astype(np.uint8), "RGB"), Image.fromarray((255 * (0.35 + 0.4 * twill)).clip(0, 255).astype(np.uint8), "L")


def _pocket_shape(w, h, r=0.10):
    """Kieszeń z ogrodniczek: prosta góra, boki lekko do środka, dół ścięty w szpic."""
    pts = [(w / 2, h / 2), (-w / 2, h / 2), (-w * 0.47, -h * 0.26), (-w * 0.06, -h / 2), (w * 0.06, -h / 2), (w * 0.47, -h * 0.26)]
    out = []
    for i, p in enumerate(pts):                                  # zaokrąglone narożniki
        a, b, c = Vector(pts[i - 1]), Vector(p), Vector(pts[(i + 1) % len(pts)]); d = min(r, (a - b).length * 0.4, (c - b).length * 0.4)
        p0, p1 = b + (a - b).normalized() * d, b + (c - b).normalized() * d
        out += [tuple((p0 * (1 - t) ** 2 + b * 2 * t * (1 - t) + p1 * t ** 2)) for t in (0, .25, .5, .75, 1)]
    return out


def pocket():
    """Przód kieszeni (rzecz wystaje zza niego) i osobno ciemne wnętrze za rzeczą."""
    rng = np.random.default_rng(12); w, h = 96, 74; W, H = w / 100, h / 100
    fresh(150)
    skin, bump = _denim(w, h, rng); d = ImageDraw.Draw(skin); k = S * 2; shape = _pocket_shape(W, H)
    px = lambda p, q=1.0: ((p[0] * q / W + .5) * skin.width, (.5 - p[1] * q / H) * skin.height)
    for q in (0.90, 0.80):                                       # podwójny pomarańczowy szew
        loop = [Vector(px(p, q)) for p in [(-W * 0.49, H * 0.26), *shape[10:], (W * 0.49, H * 0.26)]]; step = 5.2 * k; at = 0.0
        for a, b in zip(loop, loop[1:]):                         # ściegi równe na całej długości, także na zakrętach
            long = (b - a).length; n = max(1, int(long / 1.5))
            for i in range(n):
                if (at + long * i / n) % step < step * 0.62:
                    c = a.lerp(b, i / n); d.ellipse([c.x - 0.75 * k, c.y - 0.75 * k, c.x + 0.75 * k, c.y + 0.75 * k], fill=(240, 164, 58))
            at += long
    for y in (13.5, 17.5):
        for x in np.arange(4, w - 4, 5.2):
            d.line([(x * k, y * k), ((x + 3.2) * k, y * k)], fill=(240, 164, 58), width=round(1.5 * k))
    cloth = mat("dzins", rough=0.92, spec=0.15, image=skin, bump=(bump, 0.010))
    front = slab("przod", shape, 0.07, cloth, 0.022, uv_size=(W, H)); bpy.context.view_layer.update(); oblique([front], 0.07, 4)
    hem = slab("rabek", rounded(W + 0.012, 0.115, 0.035), 0.05, mat("dzins2", rough=0.92, spec=0.15, image=_denim(w, 12, rng, (78, 112, 160))[0]), 0.020, z=0.020, uv_size=(W, 0.12)); hem.location.y = H / 2 - 0.055
    copper = mat("miedz", "#d9924a", 0.26, 1.0)
    for x in (-1, 1):
        r = lathe("nit", [(0, .030), (.018, .029), (.030, .022), (.040, .008), (.042, 0)], copper, 32); r.location = (x * (W / 2 - 0.085), H / 2 - 0.058, 0.020)
    studio(1.6, 1.3, 1.25)
    store("kieszen", shadow(shoot(w + 32, h + 4 + 32, (0, -0.02)), drop=(1, 4), blur=4, power=0.45, touch=0.5))


# --- Garderoba: ikony zakładek, wszystkie do barwienia ------------------------------------------------------------

def _worker_part(keep, name="Body", cut=None):
    """Kawałek gołego modelu postaci: siatka `name`, z której zostają ściany spełniające keep(środek)."""
    import bmesh
    for o in glb("assets/characters/worker/worker_parts.glb"):
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
    bpy.context.view_layer.update()
    src = bpy.data.objects[name]
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(src.evaluated_get(dg))
    me.transform(src.matrix_world)
    for o in list(bpy.context.scene.objects):
        if o.type in ("MESH", "ARMATURE", "EMPTY"):
            bpy.data.objects.remove(o)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0008)
    for co, no in cut or []:                                 # równe cięcie płaszczyzną
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=co, plane_no=no, clear_outer=True)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
    bm.to_mesh(me)
    bm.free()
    if "custom_normal" in me.attributes:
        me.attributes.remove(me.attributes["custom_normal"])
    me.materials.clear()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    d = o.modifiers.new("gesciej", "SUBSURF")
    d.levels = d.render_levels = 2
    return o


def _ball(name, at, r, material, squash=(1, 1, 1)):
    n = 24
    o = lathe(name, [(max(r * math.sin(math.pi * i / n), 1e-4), -r * math.cos(math.pi * i / n)) for i in range(n + 1)], material, 48)
    o.scale, o.location = squash, at
    return o


def wear_skin():
    """Łysa głowa z wielkim nosem, uszami i uśmiechem, bez wąsa i kasku; oczy zostają ciemne po pomalowaniu."""
    light((-0.4, -2.2, -1.6), 2.2, 26, "#ffe6cc")                # odbite od dołu, żeby broda nie ginęła w cieniu
    skin = mat("skora", "#dedede", 0.50, coat=0.12)
    n, m = 64, 40
    verts, faces = [], []
    for j in range(m + 1):                                   # jajo: węższy czubek, szeroka szczęka
        t = math.pi * j / m
        z = -math.cos(t)
        wide = max(math.sin(t), 0.0) ** (0.62 if z < 0 else 0.84) * (1.0 + 0.07 * math.exp(-((z + 0.45) / 0.40) ** 2))
        verts += [(0.36 * wide * math.cos(i * math.tau / n), 0.335 * wide * math.sin(i * math.tau / n), 0.39 * z) for i in range(n)]
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(m) for i in range(n)]
    mesh("glowa", verts, faces, skin, True)
    _ball("nos", (0, -0.385, -0.020), 0.105, skin, (1.12, 0.95, 0.92))
    for x in (-1, 1):
        _ball("ucho", (x * 0.385, 0.0, -0.02), 0.095, skin, (0.55, 0.75, 1.15))
        _ball("ucho_w", (x * 0.412, -0.040, -0.02), 0.052, mat("ucho_w", "#a9a9a9", 0.7), (0.5, 0.75, 1.15))
        _ball("oko", (x * 0.135, -0.305, 0.095), 0.040, mat("oko", "#151515", 0.10, coat=0.9), (0.85, 0.6, 1.25))
        _ball("blysk", (x * 0.135 - 0.012, -0.330, 0.115), 0.011, mat("blysk", "#ffffff", 0.2))
        brow = [(x * (0.085 + 0.105 * k / 8), -0.318 + 0.030 * k / 8, 0.195 + 0.022 * math.sin(math.pi * k / 8)) for k in range(9)]
        for a, b in zip(brow, brow[1:]):
            rod(a, b, 0.0135, mat("brew", "#6a6a6a", 0.7))
            _ball("brew", b, 0.0135, bpy.data.materials["brew"])
    smile = [(0.150 * math.sin(math.radians(a)), -0.352 + 0.055 * (1 - math.cos(math.radians(a))) * 0.9, -0.130 - 0.085 * math.cos(math.radians(a * 1.15))) for a in range(-66, 67, 6)]
    for a, b in zip(smile, smile[1:]):
        rod(a, b, 0.0115, mat("usta", "#5a5a5a", 0.7))
        _ball("usta", b, 0.0115, bpy.data.materials["usta"])


def wear_helmet():
    """Kask z głowy postaci."""
    o = _worker_part(lambda c: True, "hat_1")
    o.data.materials.append(mat("kask", "#dedede", 0.30, coat=0.5))


CLOTH_PX = 420                                               # siatka materiału na jednostkę


def _cloth(name, shapes, puff, z, rng, soft=0.05, wrinkle=0.012, folds=(), shade="#d6d6d6", box=1.5):
    """Miękki kawałek ubrania: wypukły w środku, cienki przy brzegu, z fałdami. shapes = wielokąty w jednostkach."""
    n = int(CLOTH_PX * box)
    k = 3
    im = Image.new("L", (n * k, n * k))
    d = ImageDraw.Draw(im)
    for pts in shapes:
        d.polygon([((x / box + 0.5) * n * k, (0.5 - y / box) * n * k) for x, y in pts], fill=255)
    im = im.filter(ImageFilter.GaussianBlur(k * 5)).point(lambda v: min(255, max(0, (v - 118) * 14)))      # miękkie rogi
    mask = im.resize((n, n), Image.LANCZOS)
    a = np.asarray(mask, np.float32) / 255
    wide = np.asarray(mask.filter(ImageFilter.GaussianBlur(soft * CLOTH_PX)), np.float32) / 255
    h = np.sqrt(np.clip((wide - 0.46) / 0.50, 0, 1)) * puff
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    X, Y = (xx / n - 0.5) * box, (0.5 - yy / n) * box
    lift = noise(rng, n, n, 0.05 * CLOTH_PX, 0.09 * CLOTH_PX) * wrinkle
    for x0, y0, ang, long, deep in folds:                    # fałda: podłużny garb od (x0, y0) pod kątem
        u, v = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        along, across = (X - x0) * u + (Y - y0) * v, -(X - x0) * v + (Y - y0) * u
        lift += deep * np.exp(-(across / 0.022) ** 2) * np.exp(-((along - long / 2) / (long / 2)) ** 4)
    h = h + lift * np.clip(h / max(puff, 1e-4), 0, 1)
    step = 2
    hs, alpha = h[::step, ::step], a[::step, ::step]
    m = hs.shape[0]
    weave = 0.95 + 0.018 * noise(rng, n, n, 0.7, 3) + 0.018 * noise(rng, n, n, 3, 0.7)
    base = np.array([int(shade[i:i + 2], 16) for i in (1, 3, 5)], np.float32)
    skin = Image.fromarray(np.dstack([(base * weave[..., None]).clip(0, 255), a * 255]).astype(np.uint8), "RGBA")
    material = mat(name, rough=0.88, spec=0.18, image=skin)
    o = grid(name, box, box, m - 1, m - 1, lambda u, v, x, y: (x, y, z + float(hs[m - 1 - round(v * (m - 1)), round(u * (m - 1))])), material)
    return o


def _stitch(points, at_z, size=0.0095, step=0.034, color="#ffffff"):
    """Ścieg: krótkie nitki wzdłuż łamanej."""
    m = bpy.data.materials.get("nitka") or mat("nitka", color, 0.6)
    gone = 0.0
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        long = (b - a).length
        t = (-gone) % step
        while t < long:
            c = a.lerp(b, t / long)
            q = _ball("nitka", (c.x, c.y, at_z(c.x, c.y) if callable(at_z) else at_z), size, m, (1.5, 0.62, 0.5))
            q.rotation_euler.z = math.atan2(b.y - a.y, b.x - a.x)
            t += step
        gone = (gone + long) % step


def wear_hair():
    """Sumiasty wąs z podkręconymi końcami i pasmami włosów."""
    fresh(120)
    rng = np.random.default_rng(4)
    top = [(0.0, 0.075), (0.09, 0.135), (0.20, 0.140), (0.31, 0.085), (0.42, 0.030), (0.52, 0.045), (0.585, 0.125), (0.640, 0.190)]
    low = [(0.655, 0.100), (0.610, -0.030), (0.500, -0.125), (0.350, -0.165), (0.190, -0.150), (0.075, -0.095), (0.0, -0.045)]
    curve = _smooth([*top, *low])
    strands = [(0.03, 0.045 - 0.030 * i, -8 - 5 * i, 0.50 - 0.035 * i, 0.020) for i in range(5)]
    for x in (-1, 1):
        half = [(x * a, b) for a, b in curve]
        _cloth("was", [half], 0.17, 0.0, rng, soft=0.060, wrinkle=0.006, shade="#d2d2d2",
               folds=[(x * a, b, c if x > 0 else 180 - c, l, d) for a, b, c, l, d in strands])
    _wear_shot("ubior_was", 134, 84, (0, 0.0), 1.55)


def _smooth(pts, n=8):
    """Zamknięta krzywa przez punkty (Catmull-Rom)."""
    out = []
    for i in range(len(pts)):
        p0, p1, p2, p3 = (Vector(pts[(i + k) % len(pts)]) for k in (-1, 0, 1, 2))
        for k in range(n):
            t = k / n
            q = 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)
            out.append((q.x, q.y))
    return out


def wear_boots():
    """Para roboczych butów z boku: gruba podeszwa z bieżnikiem, nosek, miękki kołnierz i sznurówki."""
    fresh(120)
    rng = np.random.default_rng(15)
    for back, dx, dy, z in ((True, 0.17, 0.085, -0.20), (False, -0.09, -0.02, 0.0)):
        at = lambda pts: [(x + dx, y + dy) for x, y in pts]
        tone = (lambda c: c) if not back else (lambda c: "#" + "".join(f"{int(int(c[i:i + 2], 16) * 0.80):02x}" for i in (1, 3, 5)))
        upper = _smooth([(-0.40, 0.36), (-0.20, 0.375), (-0.02, 0.35), (0.00, 0.20), (0.05, 0.06), (0.20, -0.02), (0.36, -0.07), (0.435, -0.17), (0.43, -0.27), (0.10, -0.29), (-0.40, -0.28), (-0.425, -0.10), (-0.385, 0.10)])
        _cloth("cholewka", [at(upper)], 0.17, z, rng, soft=0.070, wrinkle=0.006, shade=tone("#cccccc"),
               folds=[(-0.36 + dx, 0.02 + dy, -14, 0.24, 0.018), (-0.34 + dx, -0.08 + dy, -4, 0.26, 0.014)])
        toe = _smooth([(0.20, -0.015), (0.36, -0.065), (0.445, -0.17), (0.44, -0.27), (0.17, -0.28), (0.135, -0.15)])
        _cloth("nosek", [at(toe)], 0.075, z + 0.115, rng, soft=0.050, wrinkle=0.002, shade=tone("#dcdcdc"))
        heel = _smooth([(-0.415, -0.03), (-0.25, -0.05), (-0.225, -0.27), (-0.41, -0.275), (-0.435, -0.15)])
        _cloth("pieta", [at(heel)], 0.050, z + 0.105, rng, soft=0.035, wrinkle=0.002, shade=tone("#dcdcdc"))
        collar = _smooth([(-0.425, 0.385), (-0.20, 0.415), (0.005, 0.375), (0.010, 0.285), (-0.20, 0.300), (-0.415, 0.280)])
        _cloth("kolnierz", [at(collar)], 0.085, z + 0.095, rng, soft=0.035, wrinkle=0.004, shade=tone("#eeeeee"))
        sole = [(-0.44, -0.255), (0.455, -0.255), (0.470, -0.330), (0.455, -0.375)]
        x = 0.455
        while x > -0.40:                                     # ząbki bieżnika
            sole += [(x - 0.050, -0.375), (x - 0.058, -0.345), (x - 0.092, -0.345), (x - 0.100, -0.375)]
            x -= 0.100
        sole += [(-0.445, -0.375), (-0.455, -0.32)]
        slab("podeszwa", at(sole), 0.16, mat("podeszwa", tone("#8a8a8a"), 0.7), 0.014, z=z + 0.205)
        slab("rant", at([(-0.445, -0.232), (0.455, -0.232), (0.465, -0.268), (-0.450, -0.268)]), 0.05, mat("rant", tone("#f4f4f4"), 0.6), 0.012, z=z + 0.222)
        lace, eye = mat("sznurowka", tone("#ffffff"), 0.7), mat("oczko", tone("#777777"), 0.3, coat=0.5)
        for i in range(4):
            y = 0.245 - 0.075 * i
            a, b = Vector((-0.120 + 0.020 * i + dx, y + dy, z + 0.196)), Vector((0.005 + 0.038 * i + dx, y + 0.012 - 0.010 * i + dy, z + 0.150))
            mid = (a + b) / 2 + Vector((0, 0, 0.022))
            for c, d in ((a, mid), (mid, b)):
                rod(c, d, 0.0165, lace)
            _ball("wezel", mid, 0.0165, lace)
            _ball("oczko", a, 0.026, eye, (1, 1, 0.6))
    _wear_shot("ubior_buty", 144, 112, (0.045, 0.015), 1.45)


def _flip(pts):
    return [(-x, y) for x, y in pts]


def _wear_shot(name, w, h, center, scale):
    studio(1.6, 1.6, 1.0)
    store(name, shadow(neutral_tint(shoot(w, h, center, scale=scale)), drop=(2, 5), blur=5, power=0.45, touch=0.4))


def wear_shirt():
    """Koszula z krótkim rękawem, kołnierzyk, guziki i kieszonka."""
    fresh(120)
    rng = np.random.default_rng(21)
    sleeve = [(0.20, 0.40), (0.34, 0.33), (0.60, 0.04), (0.42, -0.12), (0.26, 0.04)]
    cuff = [(0.625, 0.055), (0.405, -0.140), (0.365, -0.085), (0.575, 0.105)]
    for f in (lambda p: p, _flip):
        _cloth("rekaw", [f(sleeve)], 0.11, 0.0, rng, folds=[(f([(0.30, 0.10)])[0][0], 0.10, 40 if f(sleeve) == sleeve else 140, 0.22, 0.020)])
        _cloth("mankiet", [f(cuff)], 0.05, 0.075, rng, soft=0.025, wrinkle=0.004, shade="#e2e2e2")
    body = [(-0.14, 0.43), (0.14, 0.43), (0.30, 0.35), (0.31, 0.10), (0.30, -0.44), (0.0, -0.47), (-0.30, -0.44), (-0.31, 0.10), (-0.30, 0.35)]
    _cloth("tulow", [body], 0.15, 0.03, rng, soft=0.07, wrinkle=0.010,
           folds=[(-0.28, 0.14, -28, 0.24, 0.026), (0.28, 0.14, 208, 0.24, 0.026), (-0.26, -0.20, 12, 0.18, 0.018), (0.26, -0.26, 170, 0.20, 0.018), (-0.12, -0.42, 82, 0.20, 0.014)])
    slab("szyja", [(0.125 * math.cos(i * math.tau / 40), 0.375 + 0.080 * math.sin(i * math.tau / 40)) for i in range(40)], 0.02, mat("srodek", "#5c5c5c", 0.9), 0.004, z=0.197)
    _cloth("listwa", [[(-0.042, 0.34), (0.042, 0.34), (0.042, -0.455), (-0.042, -0.455)]], 0.022, 0.172, rng, soft=0.012, wrinkle=0.002, shade="#e4e4e4")
    flap = [(0.004, 0.318), (0.125, 0.452), (0.200, 0.375), (0.118, 0.205)]
    for f in (flap, _flip(flap)):
        _cloth("kolnierz", [f], 0.05, 0.195, rng, soft=0.022, wrinkle=0.002, shade="#ececec")
    _cloth("kieszonka", [[(0.095, 0.115), (0.235, 0.115), (0.235, -0.020), (0.165, -0.060), (0.095, -0.020)]], 0.026, 0.158, rng, soft=0.016, wrinkle=0.002, shade="#e2e2e2")
    button_ = mat("guzik", "#ffffff", 0.25, coat=0.6)
    for y in (0.20, 0.05, -0.10, -0.25, -0.39):
        b = lathe("guzik", [(0.0001, 0.012), (0.018, 0.012), (0.025, 0.020), (0.031, 0.012), (0.032, 0)], button_, 32)
        b.location = (0, y, 0.196)
        for x, dy in ((-1, 0), (1, 0)):
            _ball("dziurka", (x * 0.008, y, 0.209), 0.0045, mat("dziurka", "#333333", 0.9))
    _wear_shot("ubior_koszula", 134, 116, (0, -0.015), 1.48)


def wear_pants():
    """Ogrodniczki: karczek z kieszenią i szelkami, nogawki z mankietami, jasne ściegi."""
    fresh(120)
    rng = np.random.default_rng(8)
    leg = [(-0.005, 0.02), (0.285, 0.05), (0.300, -0.20), (0.270, -0.56), (0.045, -0.56), (0.020, -0.18)]
    for f in (leg, _flip(leg)):
        side = 1 if f is leg else -1
        _cloth("nogawka", [f], 0.13, 0.0, rng, soft=0.055, wrinkle=0.010, folds=[(side * 0.05, -0.10, -12 if side > 0 else 192, 0.20, 0.022), (side * 0.06, -0.34, 10 if side > 0 else 170, 0.17, 0.018)], shade="#cfcfcf")
        cuff = [(side * x, y) for x, y in ((0.030, -0.50), (0.290, -0.50), (0.285, -0.615), (0.034, -0.615))]
        _cloth("mankiet", [cuff], 0.070, 0.085, rng, soft=0.028, wrinkle=0.003, shade="#e8e8e8")
        strap = [(side * x, y) for x, y in ((0.120, 0.30), (0.205, 0.30), (0.250, 0.60), (0.165, 0.625))]
        _cloth("szelka", [strap], 0.045, 0.08, rng, soft=0.018, wrinkle=0.002, shade="#dcdcdc")
    _cloth("tyl", [[(-0.24, 0.32), (0.24, 0.32), (0.24, 0.12), (-0.24, 0.12)]], 0.02, -0.02, rng, soft=0.02, shade="#8a8a8a")
    _cloth("karczek", [[(-0.215, 0.375), (0.215, 0.375), (0.250, 0.12), (0.300, 0.08), (0.295, -0.03), (0.0, -0.06), (-0.295, -0.03), (-0.300, 0.08), (-0.250, 0.12)]], 0.10, 0.065, rng, soft=0.045, wrinkle=0.006,
           folds=[(-0.22, 0.06, 8, 0.14, 0.012), (0.22, 0.06, 172, 0.14, 0.012)])
    pocket_ = [(-0.125, 0.265), (0.125, 0.265), (0.120, 0.105), (0.0, 0.050), (-0.120, 0.105)]
    _cloth("kieszen", [pocket_], 0.032, 0.148, rng, soft=0.018, wrinkle=0.002, shade="#dedede")
    _stitch([(x * 0.84, 0.162 + (y - 0.162) * 0.80) for x, y in [*pocket_[1:], pocket_[0], pocket_[1]]], 0.181)
    _stitch([(-0.185, 0.343), (0.185, 0.343)], 0.158)
    for side in (-1, 1):
        _stitch([(side * 0.055, -0.527), (side * 0.262, -0.527)], 0.153)
        b = lathe("guzik", [(0.0001, 0.030), (0.020, 0.028), (0.034, 0.018), (0.040, 0)], mat("blaszka", "#ffffff", 0.22, coat=0.8), 32)
        b.location = (side * 0.158, 0.330, 0.150)
    _wear_shot("ubior_spodnie", 114, 132, (0, 0.0), 1.44)


# --- Koło emotek ---------------------------------------------------------------------------------------------------

def _cap(a, b, r, material, r2=None):
    """Pałeczka z okrągłymi końcami; r2 = grubość drugiego końca."""
    a, b, r2 = Vector(a), Vector(b), r2 or r
    o = lathe("palka", [(r, 0), (r2, (b - a).length)], material, 32)
    o.location = a
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    _ball("koniec", a, r, material)
    _ball("koniec", b, r2, material)


def _wire(points, r, material):
    """Gładki drut przez punkty, z okrągłymi końcami."""
    cu = bpy.data.curves.new("drut", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth, cu.bevel_resolution, cu.resolution_u = r, 6, 6
    sp = cu.splines.new("NURBS")
    sp.points.add(len(points) - 1)
    for q, c in zip(sp.points, points):
        q.co = (*c, 1)
    sp.use_endpoint_u, sp.order_u = True, 3
    tmp = bpy.data.objects.new("drut", cu)
    bpy.context.scene.collection.objects.link(tmp)
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp)
    me.materials.clear()
    me.materials.append(material)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("drut", me))
    for c in (points[0], points[-1]):
        _ball("koniec", c, r, material)


def _melt(material, voxel=0.014, soft=10):
    """Stapia wszystkie bryły z tego materiału w jedną gładką (kule robią się chmurą, palce dłonią)."""
    bpy.context.view_layer.update()
    verts, faces = [], []
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.data.materials and o.data.materials[0] == material]:
        k = len(verts)
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        faces += [tuple(k + i for i in f.vertices) for f in o.data.polygons]
        bpy.data.objects.remove(o)
    o = mesh("stop", verts, faces, material, True)
    m = o.modifiers.new("siatka", "REMESH")
    m.mode, m.voxel_size, m.use_smooth_shade = "VOXEL", voxel, True
    m = o.modifiers.new("gladko", "SMOOTH")
    m.factor, m.iterations = 0.5, soft
    return o


def _upright(o, at=(0, 0, 0), turn=0.0):
    """Płytka ze slab() postawiona przodem do widza (-Y); turn = obrót w płaszczyźnie [stopnie]."""
    bpy.context.view_layer.update()
    o.data.transform(Matrix.Translation(at) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Rotation(math.radians(turn), 4, "Z") @ o.matrix_world)
    o.matrix_world = Matrix()
    return o


def emote_smoke():
    a, b = Vector((-0.50, 0, -0.34)), Vector((0.42, 0, 0.02))
    at = lambda t: a.lerp(b, t)
    r = 0.082
    rod(at(0.0), at(0.34), r * 1.02, mat("filtr", "#e8923a", 0.65))
    rod(at(0.335), at(0.90), r, mat("bibulka", "#f8f1e2", 0.6))
    rod(at(0.325), at(0.355), r * 1.05, mat("pasek", "#c9a24a", 0.3, 0.8))
    rod(at(0.895), at(0.965), r * 0.98, mat("popiol", "#8d857f", 0.95))
    _ball("zar", at(0.965), r * 0.90, glow("#ff5a24", 2.2, "#ff5a24"), (1, 1, 1))
    smoke_ = mat("dym", "#e9e5e4", 0.95, spec=0.1)
    for x, z, q in ((0.46, 0.16, 0.050), (0.50, 0.25, 0.066), (0.45, 0.35, 0.080), (0.36, 0.42, 0.088), (0.31, 0.53, 0.096), (0.39, 0.63, 0.104), (0.51, 0.67, 0.092), (0.29, 0.66, 0.070)):
        _ball("dym", (x, 0.02, z), q * 1.12, smoke_, (1, 0.8, 1.0))
    _melt(smoke_, 0.012, 14)


def emote_beer():
    beer, glass_, foam = mat("piwo", "#f5a51e", 0.16, coat=0.9), mat("szklo", "#dfeaf2", 0.08, coat=1.0), mat("piana", "#fffaf0", 0.75)
    n = 72
    prof = [(0.0, 0), (0.30, 0), (0.33, 0.03), (0.33, 0.09), (0.30, 0.12), (0.29, 0.62), (0.31, 0.66)]
    body = lathe("kufel", prof, beer, n)
    for v in body.data.vertices:                             # pionowe wgłębienia w szkle
        ang = math.atan2(v.co.y, v.co.x)
        if 0.12 < v.co.z < 0.62:
            k = 1 - 0.055 * (0.5 + 0.5 * math.cos(ang * 9))
            v.co.x *= k
            v.co.y *= k
    lathe("dno", [(0.0, -0.012), (0.31, -0.012), (0.345, 0.03), (0.345, 0.085), (0.305, 0.115)], glass_, n)
    lathe("brzeg", [(0.292, 0.60), (0.330, 0.62), (0.335, 0.685), (0.30, 0.70)], glass_, n)
    _wire([(0.30 + 0.20 * math.sin(t), 0, 0.36 + 0.185 * math.cos(t)) for t in [math.pi * k / 14 for k in range(15)]], 0.045, glass_)
    for x, y, z, r in ((-0.20, -0.06, 0.74, 0.145), (0.02, -0.14, 0.78, 0.165), (0.21, -0.05, 0.74, 0.140), (-0.08, 0.12, 0.80, 0.16), (0.12, 0.12, 0.82, 0.15), (0.0, 0.0, 0.86, 0.13)):
        _ball("piana", (x, y, z), r, foam)
    for x, z in ((-0.14, 0.60), (-0.06, 0.66)):
        _cap((x, -0.300, 0.70), (x, -0.315, z), 0.055, foam, 0.045)
    _melt(foam, 0.014, 8)


def emote_wave():
    skin, sleeve = mat("dlon", "#ffbd92", 0.5, coat=0.1), mat("mankiet", "#d8443c", 0.85)
    for x, tilt, long in ((-0.165, -0.20, 0.30), (-0.055, -0.06, 0.39), (0.058, 0.07, 0.37), (0.165, 0.22, 0.27)):
        _cap((x * 0.75, 0, -0.08), (x, 0, 0.14), 0.092, skin, 0.080)
        _cap((x, 0, 0.12), (x + tilt * long, -0.01, 0.16 + long), 0.078, skin, 0.070)
    _ball("poduszka", (0, 0.01, -0.03), 0.20, skin, (1.05, 0.55, 1.05))
    _cap((-0.10, -0.03, -0.13), (-0.26, -0.05, 0.00), 0.095, skin, 0.085)
    _cap((-0.26, -0.05, 0.00), (-0.385, -0.06, 0.15), 0.082, skin, 0.070)
    _cap((0, 0, -0.12), (0, 0, -0.34), 0.130, skin)
    _melt(skin, 0.011, 7)
    crease = mat("zmarszczka", "#e08e62", 0.7)
    _wire([(-0.105 + 0.030 * k, -0.118 - 0.006 * math.sin(math.pi * k / 7), 0.035 - 0.050 * math.sin(math.pi * k / 7)) for k in range(8)], 0.008, crease)
    lathe("rekaw", [(0.0, 0), (0.185, 0), (0.205, 0.03), (0.205, 0.13), (0.185, 0.16), (0.0, 0.16)], sleeve, 48).location = (0, 0, -0.50)
    lines = mat("ruch", "#f0a030", 0.5)
    for side in (-1, 1):
        for q, half in ((0.50, 17), (0.60, 22)):
            _wire([(side * (0.05 + q * math.cos(math.radians(a))), 0.02, 0.20 + q * math.sin(math.radians(a))) for a in range(-half + 8, half + 9, 5)], 0.022, lines)


def emote_dance():
    rng = random.Random(6)
    tints = [mat(f"lustro{i}", c, 0.16, 0.75) for i, c in enumerate(("#c9b8ff", "#a88cf5", "#e6deff", "#8f6fe6", "#ffd36b", "#ff9fc4", "#8fe6f5"))]
    nu, nv, r = 26, 15, 0.42
    for j in range(nv):
        for i in range(nu):
            quad = []
            for di, dj in ((0.04, 0.05), (0.96, 0.05), (0.96, 0.95), (0.04, 0.95)):
                u, v = (i + di) * math.tau / nu, math.pi * (j + dj) / nv
                quad.append((r * math.sin(v) * math.cos(u), r * math.sin(v) * math.sin(u), -r * math.cos(v)))
            mesh("lusterko", quad, [(0, 1, 2, 3)], tints[rng.choices(range(7), (26, 26, 18, 18, 5, 4, 4))[0]])
    _ball("kula", (0, 0, 0), r * 0.985, mat("fuga", "#4a3a78", 0.6))
    steel_ = steel()
    lathe("czapka", [(0.0, 0.10), (0.055, 0.10), (0.085, 0.05), (0.09, 0.0)], steel_, 32).location = (0, 0, 0.395)
    rod((0, 0, 0.47), (0, 0, 0.70), 0.016, steel_)
    gold = mat("nuta", "#ffb52e", 0.25, 0.25, coat=0.5)
    y = -0.46
    for x, z in ((0.27, -0.30), (0.52, -0.23)):
        _ball("glowka", (x, y, z), 0.085, gold, (1.15, 0.6, 0.85))
        _cap((x + 0.075, y, z), (x + 0.075, y, z + 0.42), 0.020, gold)
    for d in (0.0, 0.075):
        _cap((0.345, y, 0.12 - d), (0.595, y, 0.19 - d), 0.036, gold)


def emote_boss():
    red, dark = mat("gwizdek", "#e0463a", 0.22, coat=0.8), mat("dziura", "#2a1512", 0.8)
    r = 0.30
    out = [(r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in range(90, 335, 6)]
    out += [(0.30, 0.02), (0.66, 0.05), (0.68, 0.07), (0.68, 0.28), (0.66, r)]
    _upright(slab("korpus", out, 0.30, red, 0.045), (0, 0.15, 0))
    _upright(slab("bok", _disc(0.205), 0.04, mat("bok", "#fff1d6", 0.35, coat=0.4), 0.012, z=0.018), (0, 0, 0))
    _upright(slab("kulka", _disc(0.105), 0.05, mat("kulka", "#f2a02c", 0.35, coat=0.4), 0.018, z=0.040), (0, 0, 0))
    w = slab("okienko", [(0.10, 0.17), (0.27, 0.17), (0.24, 0.315), (0.12, 0.315)], 0.31, dark, 0.006, z=0.006)
    _upright(w, (0, 0.0, 0))
    steel_ = steel()
    _wire([(-0.36 + 0.10 * math.cos(math.radians(a)), 0.15, 0.16 + 0.10 * math.sin(math.radians(a))) for a in range(0, 361, 24)], 0.018, steel_)
    lines = mat("dzwiek", "#f0a030", 0.5)
    for a, q in ((118, 0.44), (140, 0.52), (92, 0.42)):
        u = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        _cap(u * q + Vector((0, 0.1, 0.04)), u * (q + 0.16) + Vector((0, 0.1, 0.04)), 0.024, lines)


def emote_cash():
    W, H = 640, 320
    font = ImageFont.truetype(os.path.join(ROOT, "assets/ui/fonts/hud.ttf"), 120)
    font.set_variation_by_axes([800])
    bill = Image.new("RGB", (W, H), "#8fd48a")
    d = ImageDraw.Draw(bill)
    for k in range(0, W, 14):
        d.line([(k, 0), (k + 120, H)], fill="#86cc82", width=5)
    d.rounded_rectangle((26, 26, W - 26, H - 26), 26, outline="#3f8f4a", width=12)
    d.ellipse((W / 2 - 108, H / 2 - 108, W / 2 + 108, H / 2 + 108), fill="#f7f2dc", outline="#3f8f4a", width=12)
    d.text((W / 2, H / 2 - 6), "$", font=font, fill="#2f7a3c", anchor="mm")
    for x in (86, W - 86):
        d.ellipse((x - 24, H / 2 - 24, x + 24, H / 2 + 24), fill="#3f8f4a")
    front, edge = mat("banknot", rough=0.7, image=bill), mat("brzegi", "#e4efcf", 0.8)
    for i, turn in enumerate((26, 12, -4)):
        at = (0.03 * (2 - i), 0.12 - 0.10 * i, 0.02 * (2 - i))
        _upright(slab("plik", rounded(0.98, 0.49, 0.03), 0.075, edge, 0.012), at, turn)
        _upright(slab("wierzch", rounded(0.965, 0.475, 0.03), 0.012, front, 0.003, z=0.006, uv_size=(0.965, 0.475)), at, turn)
    _upright(slab("banderola", [(-0.36, -0.252), (-0.27, -0.252), (-0.27, 0.252), (-0.36, 0.252)], 0.088, mat("banderola", "#f2a02c", 0.5), 0.004, z=0.010), (0, -0.08, 0), -4)


def _letter_z(size, at, turn, color):
    q = [(-0.5, 0.5), (0.5, 0.5), (0.5, 0.26), (-0.10, -0.24), (0.5, -0.24), (0.5, -0.5), (-0.5, -0.5), (-0.5, -0.26), (0.10, 0.24), (-0.5, 0.24)]
    _upright(slab("zet", [(x * size, y * size) for x, y in q], size * 0.42, mat("zet" + color, color, 0.32, coat=0.4), size * 0.07), at, turn)


def emote_nap():
    pillow = mat("poduszka", "#7fb4f2", 0.85)
    n = 44
    def place(s):
        def f(u, v, x, y):
            a, b = 2 * u - 1, 2 * v - 1
            pinch = 1 - 0.13 * (1 - a * a) * abs(b) ** 2 - 0.0
            wide = 1 - 0.10 * (1 - b * b) * abs(a) ** 2
            h = 0.235 * (max(1 - a ** 4, 0) * max(1 - b ** 4, 0)) ** 0.55
            dent = 0.07 * math.exp(-((a / 0.42) ** 2 + (b / 0.45) ** 2))
            return (0.56 * a * wide, s * (h - (dent if s < 0 else 0)) + 0.02, 0.37 * b * pinch - 0.22)
        return f
    grid("przod", 1, 1, n, n, place(-1), pillow)
    grid("tyl", 1, 1, n, n, place(1), pillow)
    seam = mat("lamowka", "#fff6e2", 0.7)
    f = place(1)
    loop = [f((a + 1) / 2, (b + 1) / 2, 0, 0) for a, b in [(k / 12, -1) for k in range(-12, 12)] + [(1, k / 12) for k in range(-12, 12)] + [(-k / 12, 1) for k in range(-12, 12)] + [(-1, -k / 12) for k in range(-12, 13)]]
    _wire(loop, 0.020, seam)
    _letter_z(0.17, (-0.26, -0.05, 0.27), 8, "#8fd8ee")
    _letter_z(0.28, (0.02, -0.05, 0.40), -4, "#fff1d6")
    _letter_z(0.20, (0.34, -0.05, 0.60), 10, "#ffb52e")


def emote_pee():
    gold = mat("krople", "#ffc21f", 0.10, coat=1.0)
    prof = lambda k: [(max(k * 0.40 * math.sin(u) * math.sin(u / 2) ** 1.6, 1e-4), k * 0.40 * math.cos(u)) for u in [math.pi * i / 48 for i in range(49)]]      # łezka: szpic u góry, brzuszek na dole
    lathe("kropla", prof(1.18), gold, 64).location = (0, 0, 0.18)
    lathe("kropla", prof(0.42), gold, 40).location = (-0.50, -0.05, 0.02)
    lathe("kropla", prof(0.36), gold, 40).location = (0.50, -0.05, 0.14)
    n, rings = 90, 12
    edge = [1 + 0.07 * math.sin(3 * i * math.tau / n + 1) + 0.05 * math.sin(5 * i * math.tau / n) for i in range(n)]
    verts = [(0, 0, -0.36)] + [(0.56 * edge[i] * t * math.cos(i * math.tau / n), 0.36 * edge[i] * t * math.sin(i * math.tau / n), -0.44 + 0.08 * (1 - t ** 4) ** 0.5) for t in [j / rings for j in range(1, rings + 1)] for i in range(n)]
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + j * n + i, 1 + (j + 1) * n + i, 1 + (j + 1) * n + (i + 1) % n, 1 + j * n + (i + 1) % n) for j in range(rings - 1) for i in range(n)]
    mesh("kaluza", verts, faces, mat("kaluza", "#f0a81c", 0.12, coat=1.0), True)


def emote_fart():
    green, dark = mat("chmura", "#9ccc3c", 0.8), mat("mina", "#33420f", 0.6)
    for x, y, z, r in ((-0.32, 0.02, -0.08, 0.20), (0.32, 0.02, -0.08, 0.21), (0.0, 0.0, -0.10, 0.27), (-0.17, 0.02, 0.12, 0.22), (0.17, 0.02, 0.13, 0.23), (-0.16, 0.0, -0.20, 0.19), (0.17, 0.0, -0.20, 0.19), (0.48, 0.06, -0.15, 0.12), (-0.48, 0.06, -0.15, 0.11), (0.0, 0.05, 0.22, 0.17)):
        _ball("klab", (x, y, z), r, green)
    _melt(green, 0.014, 6)
    for s in (-1, 1):
        _wire([(s * 0.115 + 0.055 * math.cos(math.radians(a)), -0.262 + 0.02 * abs(math.cos(math.radians(a))), 0.02 + 0.045 * math.sin(math.radians(a))) for a in range(10, 171, 20)], 0.015, dark)
    _wire([(0.085 * math.cos(math.radians(a)), -0.275, -0.17 + 0.06 * math.sin(math.radians(a))) for a in range(15, 166, 15)], 0.016, dark)
    smell = mat("smrod", "#7a9a2c", 0.7)
    for x, z in ((-0.24, 0.42), (0.02, 0.50), (0.27, 0.43)):
        _wire([(x + 0.035 * math.sin(k * 0.9), 0.02, z + 0.024 * k) for k in range(9)], 0.017, smell)


def emote_nose():
    skin, hole = mat("nos", "#f59a80", 0.42, coat=0.2), mat("dziurka", "#5a201c", 0.8)
    _cap((0, 0.03, 0.40), (0, -0.05, 0.02), 0.115, skin, 0.20)
    _ball("czubek", (0, -0.10, -0.03), 0.225, skin, (1.05, 0.95, 0.90))
    for s in (-1, 1):
        _ball("skrzydlo", (s * 0.225, -0.02, -0.075), 0.155, skin, (1.0, 0.95, 0.88))
        _ball("dziurka", (s * 0.150, -0.135, -0.175), 0.066, hole, (1.05, 0.9, 0.75))
        _wire([(s * (0.20 + 0.055 * k), 0.03, 0.42 + 0.075 * math.sin(math.pi * (k + 0.6) / 5.4)) for k in range(6)], 0.034, mat("brew", "#4a2c22", 0.8))
    _melt(skin, 0.012, 7)
    finger, nail = mat("palec", "#ffc49a", 0.5, coat=0.1), mat("paznokiec", "#ffe6d6", 0.25, coat=0.5)
    _cap((0.225, -0.24, -0.52), (0.155, -0.175, -0.215), 0.100, finger, 0.082)
    _ball("piesc", (0.33, -0.18, -0.63), 0.170, finger, (1.05, 0.85, 0.85))
    for x, z in ((0.42, -0.50), (0.47, -0.62), (0.45, -0.73)):       # zgięte palce
        _cap((x - 0.06, -0.28, z), (x + 0.02, -0.18, z), 0.068, finger)
    _melt(finger, 0.012, 6)
    _ball("paznokiec", (0.172, -0.262, -0.290), 0.047, nail, (1.0, 0.40, 1.35))
    snot = mat("koza", "#a5d03e", 0.2, coat=0.8)
    _ball("koza", (-0.235, -0.18, -0.345), 0.050, snot)
    _ball("koza", (-0.180, -0.16, -0.255), 0.026, snot)


EMOTES = {k: globals()["emote_" + k] for k in ("smoke", "beer", "wave", "dance", "boss", "cash", "nap", "pee", "fart", "nose")}


# --- Kasyno: żetony, stosik i stoper --------------------------------------------------------------------------------

CHIPS = {"zeton_1": ("#3f7fd0", "#f7ecd2", "#fff6e0"), "zeton_2": ("#2f9a57", "#f7ecd2", "#fff6e0"), "zeton_3": ("#d8402f", "#f7ecd2", "#fff6e0"),
         "zeton_wszystko": ("#2b2633", "#f0b63a", "#ffd876"), "zeton_mebel": ("#a5642c", "#f7ecd2", "#fff6e0")}


def _sector(r0, r1, a, half, n=8):
    arc = [math.radians(a - half + 2 * half * k / n) for k in range(n + 1)]
    return [(r1 * math.cos(t), r1 * math.sin(t)) for t in arc] + [(r0 * math.cos(t), r0 * math.sin(t)) for t in reversed(arc)]


def _disc(r, n=96):
    return [(r * math.cos(i * math.tau / n), r * math.sin(i * math.tau / n)) for i in range(n)]


def chip(name):
    """Żeton na wprost, z widoczną dolną krawędzią jak przy klawiszach. Środek jest pusty: kwotę pisze gra."""
    color, edge, face = CHIPS[name]
    fresh(150)
    body, light_, paper = mat("zeton", color, 0.36, coat=0.35), mat("wstawki", edge, 0.40, coat=0.3), mat("srodek", face, 0.62, spec=0.3)
    d, r = 0.13, 0.50
    parts = [slab("krazek", _disc(r), d, body, 0.022)]
    for i in range(8):
        parts.append(slab("wstawka", _sector(r * 0.735, r + 0.002, 22.5 + i * 45, 8.5), d + 0.004, light_, 0.004, z=0.002))
    parts.append(slab("rant", _disc(r * 0.70), 0.05, light_, 0.008, z=0.008))
    parts.append(slab("pole", _disc(r * 0.645), 0.05, paper, 0.006, z=0.012))
    for i in range(24):                                # nacięcia na jasnym rancie
        a = math.radians(i * 15)
        n = slab("kreska", _sector(r * 0.655, r * 0.69, i * 15, 2.2, 3), 0.01, body, 0.001, z=0.0125, segments=1)
        parts.append(n)
    bpy.context.view_layer.update()
    oblique(parts, d, 8)
    studio(1.5, 1.4, 1.15)
    store(name, shadow(balance(shoot(100 + 32, 100 + 8 + 32, (0, -0.04)), [int(face[i:i + 2], 16) for i in (1, 3, 5)]), drop=(1, 4), blur=4, power=0.45, touch=0.5))


def _flat_chip(at, color, edge="#f7ecd2", r=0.5, h=0.13, turn=0.0):
    body, ins = mat("z", color, 0.36, coat=0.35), mat("w", edge, 0.42, coat=0.3)
    o = lathe("krazek", [(0, 0), (r * 0.94, 0), (r, h * 0.2), (r, h * 0.8), (r * 0.94, h), (r * 0.72, h), (r * 0.70, h * 0.93), (0, h * 0.93)], body, 96)
    o.location = at
    for i in range(8):
        w = slab("wst", _sector(r * 0.74, r + 0.004, i * 45 + turn, 9), h * 0.9, ins, 0.006, z=h + 0.003)
        w.location.x, w.location.y, w.location.z = at[0], at[1], w.location.z + at[2]
    m = slab("pole", _disc(r * 0.62), 0.02, mat("p", "#e2cfa6", 0.8, spec=0.15), 0.005, z=h * 0.93 + 0.012)
    m.location.x, m.location.y, m.location.z = at[0], at[1], m.location.z + at[2]


def chip_stack():
    """Pula ekipy: trzy stosiki i jeden żeton oparty z przodu."""
    rng = np.random.default_rng(4)
    for x, y, n, color, edge in ((-0.52, 0.22, 4, "#3f7fd0", "#f7ecd2"), (0.50, 0.30, 6, "#d8402f", "#f7ecd2"), (0.02, -0.52, 3, "#2f9a57", "#f7ecd2")):
        for k in range(n):
            _flat_chip((x + rng.uniform(-0.03, 0.03), y + rng.uniform(-0.03, 0.03), k * 0.135), color, edge, turn=rng.uniform(0, 45))
    _flat_chip((0.02, -0.52, 3 * 0.135), "#2b2633", "#f0b63a", turn=12)


def _face_up(name, parts_, d, w, h, size, view_h=1.4):
    """Neutralna rzecz na wprost, do barwienia w grze."""
    bpy.context.view_layer.update()
    oblique(parts_, d, 5)
    studio(1.5, view_h, 1.15)
    store(name, shadow(neutral_tint(shoot(w + 24, h + 28, (0, -0.03), scale=size)), drop=(1, 3), blur=3.5, power=0.42, touch=0.45))


def sewing_button():
    """Guzik: kolor ubrania w garderobie."""
    fresh(150)
    m = mat("guzik", "#e8e8e8", 0.30, coat=0.5)
    holes = [[(x * 0.105 + 0.052 * math.cos(-i * math.tau / 28), y * 0.105 + 0.052 * math.sin(-i * math.tau / 28)) for i in range(28)] for x in (-1, 1) for y in (-1, 1)]
    rim = slab("rant", _disc(0.5), 0.15, m, 0.05, holes=[list(reversed(_disc(0.355)))])
    mid = slab("srodek", _disc(0.40), 0.09, m, 0.012, z=-0.035, holes=holes)
    deep = slab("dno", _disc(0.40), 0.03, mat("dno", "#3a3a3a", 0.9), 0.002, z=-0.11)
    _face_up("guzik", [rim, mid, deep], 0.15, 100, 100, 1.28)


def dab():
    """Klecks gęstej farby: kolor skóry, włosów i kasku w garderobie."""
    fresh(150)
    rng = np.random.default_rng(5)
    m = mat("farba", "#e6e6e6", 0.42, coat=0.25)
    n, rings = 120, 26
    amp = [(k, rng.uniform(0.006, 0.020), rng.uniform(0, math.tau)) for k in (2, 3, 4, 5, 7)]
    edge = [0.475 + sum(a * math.cos(k * i * math.tau / n + f) for k, a, f in amp) for i in range(n)]
    verts = [(0, 0, 0.17)]
    for j in range(1, rings + 1):
        t = j / rings
        z = 0.17 * (1 - t ** 3.2) ** 0.5
        verts += [(edge[i] * t * math.cos(i * math.tau / n), edge[i] * t * math.sin(i * math.tau / n), z + 0.012 * math.sin(2 * i * math.tau / n + t * 7) * t * t * (1 - t) * 6) for i in range(n)]
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    faces += [(1 + j * n + i, 1 + (j + 1) * n + i, 1 + (j + 1) * n + (i + 1) % n, 1 + j * n + (i + 1) % n) for j in range(rings - 1) for i in range(n)]
    o = mesh("kleks", verts, faces, m, True)
    _face_up("kleks", [o], 0.15, 100, 100, 1.28)


def rosette():
    """Kotylion: wyróżnienie w podsumowaniu zmiany, w kolorze nagrody."""
    fresh(150)
    cloth, paper = mat("wstazka", "#dcdcdc", 0.75, spec=0.25), mat("tarcza", "#ffffff", 0.45, coat=0.2)
    parts_ = []
    for x in (-1, 1):                                       # dwa ogony wstążki
        a = math.radians(-90 + x * 17)
        u, v = Vector((math.cos(a), math.sin(a))), Vector((-math.sin(a), math.cos(a))) * 0.10
        end = u * 0.72
        parts_.append(slab("ogon", [tuple(q) for q in (v, -v, end - v, end - u * 0.09, end + v)], 0.03, cloth, 0.006, z=-0.06))
    folds = 22
    verts, faces = [(0, 0, 0.0)], []
    for i in range(folds * 2):                              # plisowany kołnierz
        a = i * math.pi / folds
        r, z = (0.43, 0.045) if i % 2 == 0 else (0.395, -0.03)
        verts += [(0.20 * math.cos(a), 0.20 * math.sin(a), z * 0.4), (r * math.cos(a), r * math.sin(a), z)]
    k = folds * 2
    faces = [(1 + 2 * i, 2 + 2 * i, 2 + 2 * ((i + 1) % k), 1 + 2 * ((i + 1) % k)) for i in range(k)]
    parts_.append(mesh("plisy", verts, faces, cloth))
    parts_.append(slab("rant", _disc(0.285), 0.05, cloth, 0.016, z=0.075))
    parts_.append(slab("tarcza", _disc(0.245), 0.05, paper, 0.008, z=0.085))
    star = [((0.165 if i % 2 == 0 else 0.075) * math.cos(math.pi / 2 + i * math.pi / 5), (0.165 if i % 2 == 0 else 0.075) * math.sin(math.pi / 2 + i * math.pi / 5)) for i in range(10)]
    parts_.append(slab("gwiazda", star, 0.05, cloth, 0.012, z=0.115))
    for o in parts_:
        o.location.y += 0.16
    _face_up("kotylion", parts_, 0.15, 90, 110, 1.38)


def stopwatch():
    """Zegar wieczoru: mosiężny stoper z kremową tarczą i czerwoną wskazówką."""
    brass, cream, ink, red = mat("mosiadz", "#e3a63a", 0.24, 1.0), mat("tarcza", "#fff4da", 0.55, coat=0.3), mat("kreski", "#2b1a10", 0.6), mat("wskazowka", "#d8402f", 0.4, coat=0.3)
    parts = []
    o = lathe("koperta", [(0, -0.16), (0.78, -0.16), (0.94, -0.08), (0.98, 0.02), (0.94, 0.12), (0.86, 0.16), (0.82, 0.13), (0.82, 0.06), (0, 0.06)], brass, 96)
    parts.append(o)
    parts.append(slab("tarcza", _disc(0.815), 0.02, cream, 0.002, z=0.075))
    for i in range(12):
        parts.append(slab("kreska", _sector(0.58 if i % 3 == 0 else 0.66, 0.75, i * 30, 3.4 if i % 3 == 0 else 1.8, 2), 0.012, ink, 0.001, z=0.084, segments=1))
    parts.append(slab("pole", _sector(0.0001, 0.55, 45, 45, 24), 0.008, mat("ile", "#ffb84a", 0.5), 0.001, z=0.083, segments=1))
    for a, long, w in ((90, 0.60, 0.035), (0, 0.44, 0.035)):
        h = slab("wsk", [(-0.10, -w), (long, -w * 0.35), (long, w * 0.35), (-0.10, w)], 0.02, red, 0.004, z=0.115)
        h.rotation_euler.z = math.radians(a)
        parts.append(h)
    parts.append(slab("os", _disc(0.075, 40), 0.03, brass, 0.010, z=0.135))
    turn = Matrix.Rotation(math.radians(90), 4, "X")
    bpy.context.view_layer.update()
    for q in parts:                                     # tarczą do przodu (-Y), góra to Z
        q.matrix_world = turn @ q.matrix_world
    rod((0, 0, 0.94), (0, 0, 1.12), 0.10, brass)
    rod((0, 0, 1.10), (0, 0, 1.30), 0.19, brass)
    for x in (-1, 1):
        rod((x * 0.62, 0, 0.72), (x * 0.76, 0, 0.88), 0.09, brass)


def microphone():
    """Rozmowa głosowa: estradowy mikrofon z siatką z drutu i pomarańczowym uchwytem."""
    chrome, inside, grip, dark = mat("siatka", "#dfe4ec", 0.24, 1.0), mat("gabka", "#3a3742", 0.85), mat("uchwyt", "#e8862a", 0.38, coat=0.5), mat("guma", "#2b2730", 0.6, coat=0.2)
    parts = [lathe("gabka", [(0, -0.50)] + [(0.505 * math.cos(math.radians(a)), 0.505 * math.sin(math.radians(a))) for a in range(-80, 90, 8)] + [(0, 0.505)], inside, 64)]
    for a in range(-64, 90, 13):                          # siatka: obręcze i południki z drutu
        z, r = 0.53 * math.sin(math.radians(a)), 0.53 * math.cos(math.radians(a))
        bpy.ops.mesh.primitive_torus_add(major_radius=max(r, 0.02), minor_radius=0.017, major_segments=72, minor_segments=8, location=(0, 0, z))
        parts.append(bpy.context.object)
    for i in range(12):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.53, minor_radius=0.017, major_segments=72, minor_segments=8, rotation=(math.radians(90), 0, math.radians(i * 15)))
        parts.append(bpy.context.object)
    for o in parts[1:]:
        o.data.materials.append(chrome)
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    parts += [lathe("obrecz", [(0.50, -0.10), (0.575, -0.09), (0.585, 0.0), (0.575, 0.09), (0.50, 0.10)], chrome, 96), lathe("kolnierz", [(0.30, -0.44), (0.43, -0.44), (0.46, -0.50), (0.42, -0.58), (0.34, -0.62)], chrome, 72),
              lathe("uchwyt", [(0.30, -0.56), (0.375, -0.60), (0.36, -0.80), (0.27, -1.72), (0.25, -1.80), (0, -1.80)], grip, 72), lathe("koniec", [(0.262, -1.70), (0.285, -1.74), (0.27, -1.90), (0.20, -1.96), (0, -1.96)], dark, 56),
              puff("wlacznik", (0.15, 0.10, 0.30), (0, -0.335, -0.98), dark)]
    bpy.context.view_layer.update()
    for q in parts:
        q.matrix_world = Matrix.Rotation(math.radians(32), 4, "Y") @ q.matrix_world


def _part(names, view, **more):
    return (lambda: van(names, **more), {"view": view, "size": 130, "zoom": 1.10})


PARTS = {
    "silnik": (engine, {"view": (-0.6, -1, 0.42), "size": 130}), "hamulec": (brake, {"view": (-0.35, -1, 0.16), "size": 130}), "zawieszenie": (shock, {"view": (-0.2, -1, 0.2), "size": 130}),
    "naped": (axle, {"view": (-0.55, -1, 0.42), "size": 130}), "wykonczenie": (polisher, {"view": (-0.55, -1, 0.30), "size": 130}), "reflektor": (headlight, {"view": (-0.45, -1, 0.16), "size": 130}),
    "neon": (neons, {"view": (-0.35, -1, 0.3), "size": 130}), "klakson": (bulb_horn, {"view": (-0.35, -1, 0.25), "size": 130}), "szyba": (glass, {"view": (-0.3, -1, 0.2), "size": 130}),
    "farba": (paint_can, {"view": (-0.2, -1, 0.42), "size": 130}), "klodka": (padlock, {"view": (-0.35, -1, 0.2), "size": 90}),
    "bus": _part([*BODY, "tire_0", "rim_0"], (-0.85, -1, 0.42), at={"tire_0": WHEELS, "rim_0": WHEELS}),
    "bus_lift": _part([*BODY, "tire_1", "rim_4"], (-1, -0.75, 0.10), at={"tire_1": [((x[0][0], x[0][1], 0.12), *x[1:]) for x in WHEELS], "rim_4": [((x[0][0], x[0][1], 0.12), *x[1:]) for x in WHEELS]}),
    "klapa": _part(["door"], BACK, paint="#3f9f4c"),
    "kolo_felga": _part(["tire_0", "rim_4"], FACE), "felga_kolor": _part(["rim_2"], FACE, rims="#eab32e"),
}
# Kategorie części: jedno zdjęcie na kategorię, z najbardziej charakterystycznej sztuki.
PARTS |= {
    "czesc_bumper": _part(["bumper_2"], FRONT), "czesc_grille": (grille, {"view": (-0.42, -1, 0.20), "size": 130}),
    "czesc_roof": _part(["cab", "grille_0", "bumper_0", "tire_0", "rim_0", "roof_2"], (-0.60, -1, 0.52), at={"tire_0": WHEELS[:2], "rim_0": WHEELS[:2]}), "czesc_bling": _part(["bling_3"], FRONT),
    "czesc_exhaust": (muffler, {"view": (0.62, -1, 0.42), "size": 130}), "czesc_spoiler": _part(["spoiler_1"], BACK), "czesc_skirt": (side_sill, {"view": (-1, -0.30, 0.16), "size": 130}),
    "czesc_nitro": _part(["nitro_1"], LEFT), "czesc_cargo": (cargo_hold, {"view": (0.42, 1, 0.30), "size": 130}), "czesc_rims": _part(["rim_4"], FACE), "czesc_tires": _part(["tire_2"], FACE),
    "naklejka": (sticker, {"view": (-0.1, -1, 0.12), "size": 130}),
    "spray": (spray(False), {"view": (-0.15, -1, 0.22), "size": 130}), "spray_kolor": (spray(True), {"view": (-0.15, -1, 0.22), "size": 130, "cast": False}),
}


ITEMS = {
    "kanapa": (couch, {}),
    "rekawice": (gloves, {"key": 1.15}),
    "telefon": (phone, {"view": (-0.15, -1, 0.16)}),
    "narzedzia": (gear, {"view": (-0.30, -1, 0.22)}),
    "drzwi": (door, {"view": (0.38, -1, 0.20)}),
    "kolo": (lifebuoy, {"view": (-0.35, -1, 0.18)}),
    "dom": (house, {}),
    "tablica_nowa": (new_plate, {"view": (-0.28, -1, 0.18)}),
    "kubek": (mug, {"view": (-0.10, -1, 0.42)}),
    "kosz": (bin_, {"view": (-0.20, -1, 0.34)}),
    "kask": (helmet, {"view": (-0.45, -1, 0.26)}),
    "pudelko": (parcel, {"view": (-0.50, -1, 0.55)}),
    "suwak": (couch, {"view": (0.0, -1, 0.22), "zoom": 1.02}),
    "garaz": (garage, {"view": (-0.45, -1, 0.42), "size": 130}),
    "wazon": (vase, {"view": (-0.15, -1, 0.20), "size": 100}), "odwaznik": (kettlebell, {"view": (-0.35, -1, 0.22), "size": 100}),
    "zetony": (chip_stack, {"view": (-0.25, -1, 0.62), "size": 130, "key": 0.72}),
    "ubior_skora": (wear_skin, {"view": (-0.32, -1, 0.10), "size": 118, "neutral": True}), 
    "ubior_kask": (wear_helmet, {"view": (-0.55, -1, 0.22), "size": 118, "neutral": True}),
    "stoper": (stopwatch, {"view": (-0.22, -1, 0.14), "size": 130}),
    "pad": (gamepad, {"view": (-0.16, -0.95, 1.25), "zoom": 1.10}), "klawiatura": (keyboard, {"view": (-0.20, -0.95, 1.20), "size": 170, "zoom": 1.08}),
    "mysz": (desk_mouse, {"view": (-0.30, -0.95, 1.15), "size": 110}),
    "mikrofon": (microphone, {"view": (-0.25, -1, 0.24), "size": 110}),
}

if __name__ == "__main__":
    jobs = {"karton_" + k: (carton, k) for k in CARTONS}
    jobs |= {"podkladka": (clipboard,), "klips": (clip,), "etykieta": (button,), "karta": (card,), "klawisz": (key,), "identyfikator": (badge,), "tablica": (plate,), "ikona": (icon,), "telewizor": (split_tv,), "rowek": (groove,), "miarka": (tape_measure,), "slad_kubka": (coffee_ring,),
             "notes": (notepad,), "notatka": (note,), "tasma": (tape_bit,), "flamaster": (marks,), "kieszen": (pocket,), "szef": (boss_photo,), "myszki": (mice,), "komorka": (phone_case,), "komorka_szklo": (phone_glass,)}
    jobs |= {"dzwoni_" + k: (caller, k) for k in CALLERS}
    jobs |= {k: (chip, k) for k in CHIPS} | {k: (compass_mark, k) for k in MARKS}
    jobs |= {"zegar": (car_dial,), "wskazowka": (car_needle,), "wybuch": (burst,), "dziob": (pointer,), "guzik": (sewing_button,), "kleks": (dab,), "kotylion": (rosette,), "ubior_koszula": (wear_shirt,), "ubior_spodnie": (wear_pants,), "ubior_was": (wear_hair,), "ubior_buty": (wear_boots,)}
    PARTS["bus_rywal"] = _part([*BODY, "tire_0", "rim_0"], (-0.85, -1, 0.42), at={"tire_0": WHEELS, "rim_0": WHEELS}, paint="#c23a30")
    ITEMS |= PARTS
    ITEMS |= {"emotka_" + k: (f, {"view": (-0.16, -1, 0.16), "size": 144, "zoom": 1.22}) for k, f in EMOTES.items()}
    for name in sys.argv[1:] or [*jobs, *ITEMS]:
        if name in ITEMS:
            item(name, ITEMS[name][0], **ITEMS[name][1])
        else:
            jobs[name][0](*jobs[name][1:])
