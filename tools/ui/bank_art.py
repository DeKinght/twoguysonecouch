"""Obrazki 3D do aplikacji banku -> assets/ui/bank/<nazwa>.png (przezroczyste tło).

    python tools/ui/bank_art.py [nazwa ...]      (python z bpy, scipy i scikit-image), potem import w Godocie

Styl jak nowe_assety: grube zaokrąglone bryły, matowa farba, tektura i taśma. Przód patrzy w -Y.
Świnkę rzeźbi bank_pig.py. SPP = próbki, VOXEL = dokładność rzeźby, OUT = inny katalog na próby.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bank_pig import FOOT, Pig, cloud, curve, smax

OUT = os.environ.get("OUT", "assets/ui/bank")
FONT = "assets/ui/fonts/hud.ttf"
PX = 640
ART = {}
MATS = {}
SMALL = ("monety", "kogut")               # tylko w kółkach przy operacjach
TURN = 34                                # o ile stopni świnka stoi bokiem

PINK, PINK2, DARK = (.93, .36, .42), (.80, .20, .28), (.035, .03, .05)
KRAFT, KRAFT2, KRAFT3 = (.62, .36, .15), (.48, .25, .09), (.75, .49, .24)
TAPE, GOLD, GOLD2 = (.95, .74, .30), (1.0, .56, .06), (.80, .36, .02)
TEAL, NAVY, CREAM, RED, GREEN = (.03, .36, .33), (.03, .06, .13), (.93, .84, .66), (.75, .07, .05), (.14, .48, .13)


def art(fn):
    ART[fn.__name__] = fn
    return fn


# --- klocki ------------------------------------------------------------------------------------------------

def mat(c, rough=.55, metal=0.0, alpha=1.0, glow=0.0):
    k = (c, rough, metal, alpha, glow)
    if k not in MATS:
        m = bpy.data.materials.new("m%d" % len(MATS))
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        for name, v in (("Base Color", (*c, 1)), ("Roughness", rough), ("Metallic", metal), ("Alpha", alpha), ("Coat Weight", .25 if rough < .5 else 0.0),
                        ("Emission Color", (*c, 1)), ("Emission Strength", glow)):
            b.inputs[name].default_value = v
        MATS[k] = m
    return MATS[k]


def done(m, at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), bevel=0.0, smooth=True, sub=0):
    o = bpy.context.object
    o.location, o.rotation_euler, o.scale = at, [math.radians(a) for a in rot], scale
    if bevel:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 5, "ANGLE"
    if sub:
        s = o.modifiers.new("s", "SUBSURF")
        s.levels = s.render_levels = sub
    if smooth:
        bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o


def box(m, at, size, bevel=.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1)
    return done(m, at, rot, size, bevel)


def ball(m, at, r, scale=(1, 1, 1), rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=r)
    return done(m, at, rot, scale)


def tube(m, at, r, h, bevel=.02, rot=(0, 0, 0), r2=None, n=64):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
    return done(m, at, rot, bevel=bevel)


def ring(m, at, r, t, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=t, major_segments=64, minor_segments=20)
    return done(m, at, rot)


def line(m, pts, r):
    c = bpy.data.curves.new("c", "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution, c.use_fill_caps = "3D", r, 6, True
    s = c.splines.new("NURBS")
    s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts):
        p.co = (*q, 1)
    s.use_endpoint_u, s.order_u, s.resolution_u = True, min(4, len(pts)), 16
    o = bpy.data.objects.new("c", c)
    bpy.context.collection.objects.link(o)
    c.materials.append(m)
    for p in (pts[0], pts[-1]):
        ball(m, p, r)
    return o


def text(m, s, at, size, rot=(90, 0, 0), depth=.012):
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.extrude, c.bevel_depth, c.align_x, c.align_y = s, size, depth, .004, "CENTER", "CENTER"
    c.font = bpy.data.fonts.load(os.path.abspath(FONT), check_existing=True)
    c.offset = size * .010  # grubsza litera
    o = bpy.data.objects.new("t", c)
    bpy.context.collection.objects.link(o)
    o.location, o.rotation_euler = at, [math.radians(a) for a in rot]
    c.materials.append(m)
    return o


def mesh(m, verts, faces, bevel=0.0, thick=0.0):
    d = bpy.data.meshes.new("m")
    d.from_pydata(verts, [], faces)
    o = bpy.data.objects.new("m", d)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    if thick:
        s = o.modifiers.new("t", "SOLIDIFY")
        s.thickness, s.offset = thick, 0
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments = bevel, 4
    bpy.ops.object.shade_smooth()
    d.materials.append(m)
    return o


def group(turn=0.0, at=(0, 0, 0), start=0, scale=1.0, tilt=(0, 0)):
    """Wszystko, co powstało od `start`, obraca się i przesuwa razem."""
    e = bpy.data.objects.new("g", None)
    bpy.context.collection.objects.link(e)
    for o in list(bpy.context.scene.objects)[start:]:
        if o is not e and o.parent is None and o.type in ("MESH", "CURVE", "FONT", "EMPTY"):
            o.parent = e
    e.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[1]), math.radians(turn))
    e.location, e.scale = at, (scale,) * 3
    return e


def count():
    return len(bpy.context.scene.objects)


def lathe(m, prof, n=64, wave=None):
    """Bryła obrotowa z profilu [(promień, z)]; wave(kąt) marszczy najszerszy brzeg."""
    V, F, top = [], [], max(p[0] for p in prof) * .985
    for r, z in prof:
        for k in range(n):
            t = k / n * math.tau
            q = r * wave(t) if wave and r > top else r
            V.append((q * math.cos(t), q * math.sin(t), z))
    for i in range(len(prof) - 1):
        F += [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for k in range(n)]
    return mesh(m, V, F)


def coin(at, rot=(0, 0, 0), r=.2):
    """Moneta: podniesiony rant, wgłębione pole i ząbkowany brzeg."""
    s, h = count(), r * .16
    prof = [(0, -h), (.80, -h), (.95, -h), (.99, -h * .8), (1, -h * .55), (1, h * .55), (.99, h * .8), (.95, h), (.84, h), (.80, h * .85), (.77, h * .55), (0, h * .55)]
    o = lathe(mat(GOLD, .24, .45), [(max(a * r, 1e-4), z) for a, z in prof], 288, lambda t: 1 - .009 * (1 + math.cos(t * 48)))
    w = o.modifiers.new("w", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    text(mat(GOLD2, .28, .45), "zł", (0, r * .03, h * .55), r * 1.05, (0, 0, 0), r * .045)
    e = group(start=s, at=at)
    e.rotation_euler = [math.radians(a) for a in rot]
    return e


def leaf(m, at, long, wide, rise, turn):
    """Liść: łódkowaty, z nerwem i czubkiem wygiętym w dół."""
    n, k = 24, 12
    V = []
    for i in range(n + 1):
        t = i / n
        w = wide * math.sin(math.pi * t ** .72) ** .85 * (1 - .15 * t)
        for j in range(k + 1):
            u = j / k * 2 - 1
            V.append((long * t, w * u, rise * math.sin(t * 2.3) + .34 * w * u * u - .030 * math.exp(-(u / .10) ** 2) * (1 - t)))
    F = [(i * (k + 1) + j, (i + 1) * (k + 1) + j, (i + 1) * (k + 1) + j + 1, i * (k + 1) + j + 1) for i in range(n) for j in range(k)]
    o = mesh(m, V, F, 0, .032)
    o.location, o.rotation_euler = at, (0, 0, math.radians(turn))
    return o


def carton(at, size, turn=0.0):
    s = count()
    w, d, h = size
    box(mat(KRAFT, .8), (0, 0, h / 2), size, .025)
    box(mat(TAPE, .35), (0, 0, h / 2), (w * .17, d + .012, h + .012), .012)
    for x in (-1, 1):
        box(mat(KRAFT3, .8), (x * w * .29, 0, h + .008), (w * .40, d * .97, .02), .008)
    return group(turn, at, s)


# --- świnka ------------------------------------------------------------------------------------------------

def skin():
    """Lakierowana ceramika: róż z maskami z bank_pig (kopytka i uszy, szczelina i usta, rumieńce)."""
    m = mat(PINK, .34).copy()
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    last = None
    for name, col, k in (("low", (.88, .29, .37), .35), ("blush", (.95, .16, .26), .62), ("deep", PINK2, 1.0), ("dark", (.10, .012, .03), 1.0)):
        a, mix, mul = nt.nodes.new("ShaderNodeAttribute"), nt.nodes.new("ShaderNodeMix"), nt.nodes.new("ShaderNodeMath")
        a.attribute_name, mix.data_type, mul.operation = name, "RGBA", "MULTIPLY"
        mul.inputs[1].default_value = k
        nt.links.new(a.outputs["Fac"], mul.inputs[0])
        nt.links.new(mul.outputs[0], mix.inputs["Factor"])
        mix.inputs[6].default_value = (*PINK, 1)
        mix.inputs[7].default_value = (*col, 1)
        if last:
            nt.links.new(last, mix.inputs[6])
        last = mix.outputs[2]
    nt.links.new(last, b.inputs["Base Color"])
    b.inputs["Coat Weight"].default_value = .45
    b.inputs["Coat Roughness"].default_value = .12
    return m


def stroke(m, pts, r, ends=.35):
    """Pociągnięcie pędzla po skórze: grubsze w środku, zwężone na końcach."""
    c = bpy.data.curves.new("s", "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution, c.use_fill_caps = "3D", r, 8, True
    s = c.splines.new("POLY")
    s.points.add(len(pts) - 1)
    for i, (p, q) in enumerate(zip(s.points, pts)):
        t = i / (len(pts) - 1) * 2 - 1
        p.co, p.radius = (*q, 1), ends + (1 - ends) * math.sqrt(max(1 - t * t, 0))
    s.use_smooth = True
    o = bpy.data.objects.new("s", c)
    bpy.context.collection.objects.link(o)
    c.materials.append(m)
    for p in (pts[0], pts[-1]):
        ball(m, p, r * ends)
    return o


def drop(at, r, lean=0.0):
    """Kropla: jedna gładka bryła z czubkiem."""
    N, M = 48, 28
    V, F = [], []
    for i in range(M + 1):
        t = i / M
        z, rr = -math.cos(t * math.pi) * (1.0 if t < .5 else 1.75), math.sin(t * math.pi) * (1.0 if t < .5 else math.sin(t * math.pi) ** .55)
        V += [(rr * r * math.cos(k / N * math.tau), rr * r * math.sin(k / N * math.tau), z * r) for k in range(N)]
    for i in range(M):
        F += [(i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k) for k in range(N)]
    o = mesh(mat((.22, .60, .95), .06), V, F)
    o.location, o.rotation_euler = at, (0, math.radians(lean), 0)
    return o


def cap(m, c, r, look, rr):
    """Krążek na kuli: tęczówka, źrenica albo błysk w oku."""
    q, top = Vector(look).normalized().to_track_quat("Z", "Y"), math.asin(rr / r)
    V = [Vector(c) + q @ Vector((0, 0, r))]
    for i in range(1, 9):
        a = top * i / 8
        V += [Vector(c) + q @ Vector((math.sin(a) * math.cos(k / 48 * math.tau), math.sin(a) * math.sin(k / 48 * math.tau), math.cos(a))) * r for k in range(48)]
    F = [(0, 1 + k, 1 + (k + 1) % 48) for k in range(48)]
    for i in range(7):
        F += [(1 + i * 48 + k, 1 + (i + 1) * 48 + k, 1 + (i + 1) * 48 + (k + 1) % 48, 1 + i * 48 + (k + 1) % 48) for k in range(48)]
    return mesh(m, V, F)


def mouth(p, top, low, half, tongue):
    """Otwarta buzia: dziura między dwiema krzywymi (x -> z), z językiem w środku."""
    def hole(q):
        x, z = np.clip(q[:, 0], -.5, .5), q[:, 2]
        d = smax(z - top(x), low(x) - z, .02) * .8
        return np.maximum(np.maximum(d, np.abs(x) - half), np.maximum(np.abs(p.base(q)) - .13, q[:, 1] + .6))
    hole.dark = True
    p.holes.append((hole, .018))
    a = p.front([(.02, tongue)], -.085)[0]
    ball(mat((.86, .17, .22), .35), a, .105, (1.25, .8, .62))


def pig(mood, turn=TURN):
    p = Pig(mood)
    ink, white = mat(DARK, .2), mat((.95, .95, .93), .12)
    s = count()
    xs = lambda a, b, n: [a + (b - a) * i / (n - 1) for i in range(n)]
    smile = None
    if mood == "happy":
        mouth(p, lambda x: .775 + .95 * x * x, lambda x: .625 + 2.6 * x * x, .27, .66)
        for x in (-1, 1):
            stroke(ink, p.front([(x * .31 + d, 1.31 + .10 * math.cos(d / .135 * math.pi / 2)) for d in xs(-.135, .135, 21)], .012), .034)
    elif mood == "cool":
        smile = [(x, .725 + .10 * (x - .20) ** 2 + 1.25 * max(-x, 0) ** 2) for x in xs(-.42, .22, 41)]
    elif mood == "worried":
        smile = [(x, .735 + .10 * x * x + .026 * math.sin(x * 25)) for x in xs(-.33, .33, 61)]
    else:
        mouth(p, lambda x: .795 - 1.1 * x * x, lambda x: .505 + 4.2 * x * x, .235, .545)
    if smile:
        p.holes.append((cloud(p.front(smile), .034), .03))
    if mood in ("worried", "panic"):
        scared = mood == "panic"
        for x in (-1, 1):
            r = .195 if scared else .170
            e = p.front([(x * .29, 1.345)], -r * .40)[0]
            ball(white, e, r)
            look = Vector((.30 - x * .10, -1, -.02) if scared else (.36 - x * .05, -1, -.16)).normalized()
            if scared:
                cap(ink, e, r * 1.012, look, r * .34)
            else:
                cap(mat((.23, .095, .04), .2), e, r * 1.010, look, r * .60)
                cap(ink, e, r * 1.022, look, r * .38)
            cap(mat((1, 1, 1), .1, glow=.8), e, r * 1.035, look + Vector((.20, 0, .26)), r * .12)
            if not scared:                                 # opadająca powieka
                t = np.array([x * .50, -.55, 1.0]) / np.linalg.norm([.50, .55, 1.0])
                p.lids.append(lambda q, e=np.array(e), t=t, r=r: smax(np.abs(np.linalg.norm(q - e, axis=1) - r - .016) - .020, .80 * r - (q - e) @ t, .014))
            top = 1.64 if scared else 1.60
            path = p.drape([(x * (.15 + .37 * t), -1.05 + .22 * t, top - .17 * t ** 1.3) for t in xs(0, 1, 40)], .020)
            t = np.linspace(-1, 1, 40)
            p.ridges.append((cloud(path, .028 + .022 * np.sqrt(1 - (t * .95) ** 2)), .03))
    p.mesh(skin())
    if smile:
        stroke(ink, p.front(smile, -.016), .024, .5)
    # plaster z taśmy na boku
    c = p.drape([(-.80, .02, 1.12)])[0]
    n = p.grad(c[None])[0]
    a = np.cross(n, (0, 0, 1)); a /= np.linalg.norm(a)
    b = np.cross(n, a)
    for skew, lift in ((.75, .012), (-.80, .024)):
        u, v = a * math.cos(skew) + b * math.sin(skew), -a * math.sin(skew) + b * math.cos(skew)
        g = [c + u * i + v * j for i in xs(-.25, .25, 25) for j in xs(-.07, .07, 9)]
        q = p.drape(g, lift)
        mesh(mat(TAPE, .42), q.tolist(), [(i * 9 + j, i * 9 + j + 1, i * 9 + j + 10, i * 9 + j + 9) for i in range(24) for j in range(8)], .006, .026)
    if mood == "cool":
        shades(p)
    if mood == "worried":
        drop(p.drape([(-.62, -.80, 1.36)], .050)[0], .078, -6)
    if mood == "panic":
        drop((.80, -.66, 1.78), .10, 14)
        drop((.86, -.80, 1.40), .075, 18)
        drop(p.drape([(-.62, -.80, 1.36)], .045)[0], .072, -6)
    return group(turn, (0, 0, -FOOT), s)


def shades(p):
    """Okulary wayfarery: grube oprawki szersze u góry, ciemne wypukłe szkła, zauszniki schowane za uszami."""
    frame, glass = mat(DARK, .12), mat((.025, .035, .06), .03)
    N, H, Y = 72, 1.36, -1.215
    bend = lambda x, z, off=0.0: (x, Y + .62 * x * x + .10 * (z - H) - off, z)

    def lens(sx, grow):
        out = []
        for k in range(N):
            t = k / N * math.tau
            ca, sa = math.cos(t), math.sin(t)
            w, h = math.copysign(abs(ca) ** .58, ca), math.copysign(abs(sa) ** .66, sa)
            wide = (.228 + grow) * (1 + .11 * h)                       # góra szersza od dołu
            up = (.165 + grow * (1.45 if h > 0 else .85)) * (1 - (.10 * w * w if h < 0 else 0))
            out.append((sx * (.293 + w * wide + (.022 if h > 0 and w > 0 else 0) * h * w), H + h * up + .026 * w))
        return out
    for sx in (-1, 1):
        inner, outer = lens(sx, 0), lens(sx, .052)
        V, F = [], []
        for ring_, off in ((outer, -.035), (outer, .030), (inner, .030), (inner, -.035)):
            V += [bend(x, z, off) for x, z in ring_]
        for i in range(4):
            j = (i + 1) % 4
            q = [(i * N + k, i * N + (k + 1) % N, j * N + (k + 1) % N, j * N + k) for k in range(N)]
            F += q if sx > 0 else [f[::-1] for f in q]
        mesh(frame, V, F, .016)
        cx, cz = sx * .293, H
        V = [bend(cx, cz, .030)]
        for i in range(1, 9):
            V += [bend(cx + (x - cx) * i / 8 * 1.03, cz + (z - cz) * i / 8 * 1.03, .030 * (1 - (i / 8) ** 2)) for x, z in inner]
        F = [(0, 1 + (k + 1) % N, 1 + k) for k in range(N)]
        for i in range(7):
            F += [(1 + i * N + k, 1 + i * N + (k + 1) % N, 1 + (i + 1) * N + (k + 1) % N, 1 + (i + 1) * N + k) for k in range(N)]
        mesh(glass, V, F, 0, .012)
        a = np.array(bend(sx * .585, H + .115, -.01))
        path = curve([a, (sx * .665, -.86, H + .125), (sx * .70, -.62, H + .13), (sx * .66, -.36, H + .10)], 24)
        side = np.array([sx * .020, 0, 0])
        up = np.array([0, 0, 1.0])[None] * np.interp(np.linspace(0, 1, 24), [0, .5, 1], [.048, .036, .044])[:, None]
        V = [tuple(q) for ring_ in (path - side - up, path + side - up, path + side + up, path - side + up) for q in ring_]
        F = [(i * 24 + k, i * 24 + k + 1, (i + 1) % 4 * 24 + k + 1, (i + 1) % 4 * 24 + k) for i in range(4) for k in range(23)] + [(0, 24, 48, 72), (23, 95, 71, 47)]
        mesh(frame, V, F, .014)
        for z in (-.016, .016):                               # nity na oprawce
            ball(mat((.85, .86, .88), .2, .9), bend(sx * .545, H + .125 + z, .030), .011)
    line(frame, [bend(-.06, H + .085, .0), bend(0, H + .110, .012), bend(.06, H + .085, .0)], .036)


def coins_floor(seed, spots):
    rnd = random.Random(seed)
    for x, y, n in spots:
        for i in range(n):
            coin((x + rnd.uniform(-.03, .03), y + rnd.uniform(-.03, .03), .04 + i * .066), (0, 0, rnd.uniform(-60, 60)), .21)


@art
def swinka_happy():
    pig("happy")
    coin((.02, -.02, 2.08), (80, 0, 32), .24)
    coins_floor(1, [(-1.12, -.55, 4), (-.98, -1.02, 2), (1.18, -.35, 3)])


@art
def swinka_nerwowa():
    pig("worried")
    coins_floor(2, [(-1.10, -.70, 1), (1.12, -.62, 1)])


@art
def swinka_panika():
    pig("panic")


@art
def swinka_luz():
    pig("cool")
    coins_floor(4, [(-1.15, -.45, 7), (-1.02, -.95, 4), (1.18, -.25, 6), (1.02, -.88, 3)])


# --- usługi ------------------------------------------------------------------------------------------------

@art
def lokata():
    rnd = random.Random(5)
    for lay in range(9):
        n = 7 if lay < 7 else 4
        for i in range(n):
            r = .0 if i == 0 else (.40 if lay < 7 else .24)
            t = i / max(n - 1, 1) * math.tau + lay * .5
            coin((math.cos(t) * r, math.sin(t) * r, .12 + lay * .10 + rnd.uniform(0, .03)), (rnd.uniform(-14, 14), rnd.uniform(-14, 14), rnd.uniform(-40, 40)), .23)
    glass = mat((.72, .93, .95), .04, 0, .17)
    prof = [(.0, .02), (.66, .02), (.76, .10), (.76, 1.18), (.70, 1.34), (.58, 1.42), (.58, 1.56)]
    V, F, N = [], [], 72
    for r, z in prof:
        V += [(r * math.cos(k / N * math.tau), r * math.sin(k / N * math.tau), z) for k in range(N)]
    for i in range(len(prof) - 1):
        F += [(i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k) for k in range(N)]
    mesh(glass, V, F, 0, .035)
    ring(mat((.80, .95, .96), .05, 0, .55), (0, 0, 1.56), .585, .035)
    ring(mat(KRAFT2, .8), (0, 0, 1.43), .60, .026)
    line(mat((1, 1, 1), .2, 0, .75), [(-.52, -.56, .35), (-.55, -.56, .7), (-.54, -.56, 1.05)], .024)
    # roślinka z monet
    green = mat((.16, .55, .14), .42)
    line(mat(GREEN, .5), [(0, 0, 1.05), (.03, 0, 1.4), (-.03, 0, 1.75), (.0, 0, 2.08)], .040)
    leaf(green, (.0, -.01, 1.66), .62, .21, .20, 196)
    leaf(green, (.0, -.01, 1.80), .72, .24, .24, -22)
    leaf(mat((.24, .66, .18), .42), (.0, 0, 2.04), .46, .16, .22, 148)
    leaf(mat((.24, .66, .18), .42), (.0, 0, 2.06), .34, .12, .20, 30)
    # metka
    s = count()
    box(mat(CREAM, .7), (0, 0, 0), (.62, .03, .36), .02)
    text(mat(TEAL, .5), "+8%", (0, -.03, -.01), .27)
    group(-6, (.10, -.80, .62), s, 1, (0, -5))
    coins_floor(7, [(-.92, -.62, 3), (.88, -.72, 1)])


@art
def polisa():
    carton((-.02, 0, 0), (1.15, .95, .80), 22)
    s = count()  # wazon wystaje z kartonu obok
    vase = mat((.06, .42, .46), .2)
    c = curve([(.19, .02, 0), (.27, .12, 0), (.335, .28, 0), (.30, .44, 0), (.19, .57, 0), (.135, .66, 0), (.15, .73, 0), (.21, .78, 0)], 48)
    lathe(vase, [(1e-4, 0), (.15, 0)] + [(x, y) for x, y, _ in c] + [(.195, .775), (.13, .72), (.11, .64)], 72)
    for z, thick in ((.27, .016), (.33, .010)):
        ring(mat(CREAM, .4), (0, 0, z), float(np.interp(z, c[:, 1], c[:, 0])), thick)
    group(0, (.92, -.52, .0), s, 1.15)
    # parasol
    s = count()
    R, N = 1.42, 8
    for k in range(N):
        V, F, M = [], [], 10
        for i in range(M + 1):
            for j in range(9):
                t = (k + j / 8) / N * math.tau
                ph = i / M * math.radians(74)
                sag = .10 * math.sin(j / 8 * math.pi) * (i / M) ** 2
                V.append((math.sin(ph) * R * math.cos(t) * (1 - sag * .6), math.sin(ph) * R * math.sin(t) * (1 - sag * .6), math.cos(ph) * R * .78 + sag * .7))
        for i in range(M):
            for j in range(8):
                F.append((i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j))
        mesh(mat((.05, .47, .43) if k % 2 else CREAM, .55), V, F, 0, .04)
    tube(mat(KRAFT2, .5), (0, 0, .28), .042, 1.75, .01)
    ball(mat(GOLD, .3, .3), (0, 0, 1.18), .085)
    group(12, (.12, .05, 1.42), s, 1.0, (8, 13))
    for x, y, z, r in ((-1.52, -.5, 2.30, .11), (-1.45, -.6, 1.45, .09), (1.62, -.4, 2.42, .11), (1.72, -.5, 1.30, .085), (-.62, -.7, 2.98, .10), (.75, -.6, 3.05, .09)):
        drop((x, y, z), r)


@art
def odroczenie():
    s = count()
    box(mat(KRAFT, .75), (0, .20, .86), (1.66, .16, 1.70), .05, (-9, 0, 0))
    box(mat(KRAFT2, .75), (0, .34, .06), (1.72, .85, .12), .04)
    box(mat((.95, .93, .87), .7), (0, .05, .80), (1.48, .07, 1.40), .03, (-9, 0, 0))
    box(mat((.97, .96, .92), .7), (0, -.005, .82), (1.46, .035, 1.36), .02, (-9, 0, 0))
    box(mat(RED, .5), (0, .165, 1.46), (1.50, .12, .40), .04, (-9, 0, 0))
    for x in (-.48, -.16, .16, .48):
        ring(mat((.75, .77, .80), .2, .9), (x, .22, 1.70), .10, .024, (0, 90, 0))
    text(mat(NAVY, .5), "+1", (0, -.055, .74), 1.35, (81, 0, 0), .02)
    group(16, (-.28, .1, 0), s)
    s = count()  # budzik
    tube(mat(TEAL, .35), (0, 0, 0), .46, .26, .07, (90, 0, 0))
    tube(mat((.97, .95, .88), .6), (0, -.115, 0), .37, .06, .015, (90, 0, 0))
    for k in range(12):
        t = k / 12 * math.tau
        box(mat(NAVY, .5), (math.sin(t) * .30, -.15, math.cos(t) * .30), (.026, .02, .075 if k % 3 == 0 else .04), .004, (0, math.degrees(t), 0))
    line(mat(NAVY, .4), [(0, -.165, 0), (-.05, -.165, .11), (-.10, -.165, .20)], .020)
    line(mat(RED, .4), [(0, -.18, 0), (.08, -.18, .06), (.17, -.18, .13)], .016)
    ball(mat(NAVY, .4), (0, -.175, 0), .035)
    for x in (-1, 1):
        ball(mat(GOLD, .28, .4), (x * .30, 0, .47), .165, (1, .9, .72), (0, x * 32, 0))
        line(mat(NAVY, .4), [(x * .26, 0, -.36), (x * .32, 0, -.46), (x * .38, 0, -.55)], .05)
    line(mat(NAVY, .4), [(0, 0, .44), (0, 0, .56), (0, 0, .64)], .025)
    ball(mat(NAVY, .4), (0, 0, .65), .065)
    group(-14, (.86, -.62, .57), s)
    coin((-1.02, -.78, .04), (0, 0, 25), .21)


# --- bank z tektury ----------------------------------------------------------------------------------------

@art
def bank():
    s = count()
    k1, k2, k3 = mat(KRAFT, .82), mat(KRAFT2, .82), mat(KRAFT3, .82)
    for i, (w, d) in enumerate(((3.0, 1.95), (2.8, 1.75), (2.6, 1.55))):
        box(k3 if i % 2 else k1, (0, 0, .07 + i * .14), (w, d, .14), .025)
    box(k1, (0, .22, 1.12), (2.3, 1.0, 1.45), .03)
    box(mat(NAVY, .6), (0, -.285, .92), (.54, .05, 1.02), .02)
    box(k2, (0, -.30, 1.47), (.70, .08, .10), .02)
    ball(mat(GOLD, .3, .4), (.16, -.33, .88), .04)
    for x in (-.80, .80):  # okna z krzyżem z taśmy
        box(mat((.35, .75, .80), .15), (x, -.285, 1.12), (.36, .04, .62), .015)
        box(mat(CREAM, .7), (x, -.31, 1.12), (.05, .03, .66), .01)
        box(mat(CREAM, .7), (x, -.31, 1.12), (.40, .03, .05), .01)
    for x in (-1.08, -.46, .46, 1.08):  # rolki tektury jako kolumny
        tube(k3, (x, -.55, 1.12), .125, 1.36, .02)
        for z in (.48, 1.78):
            box(k2, (x, -.55, z), (.36, .36, .09), .02)
        ring(mat(TAPE, .4), (x, -.55, 1.12), .118, .022)
    box(k1, (0, -.02, 1.93), (2.75, 1.60, .20), .03)
    y0, y1 = -.80, .76
    mesh(k3, [(-1.42, y0, 2.03), (1.42, y0, 2.03), (0, y0, 2.78), (-1.42, y1, 2.03), (1.42, y1, 2.03), (0, y1, 2.78)],
         [(0, 1, 2), (4, 3, 5), (0, 2, 5, 3), (1, 4, 5, 2), (0, 3, 4, 1)], .035)
    mesh(k2, [(-1.02, y0 - .02, 2.12), (1.02, y0 - .02, 2.12), (0, y0 - .02, 2.65)], [(0, 1, 2)], .012, .03)
    coin((0, y0 - .06, 2.32), (90, 0, 0), .20)
    for x, r in ((-.72, 28), (.72, -28)):  # taśma na dachu
        box(mat(TAPE, .4), (x, 0, 2.425), (.22, 1.64, .02), .008, (0, -r, 0))
    text(mat(NAVY, .5), "BANK", (0, -.835, 1.925), .26, depth=.02)
    group(-22, (0, 0, 0), s)
    coins_floor(9, [(-1.62, -1.0, 5), (-1.30, -1.38, 2), (1.50, -1.28, 3)])


# --- małe ikony operacji -----------------------------------------------------------------------------------

@art
def monety():
    rnd = random.Random(3)
    for x, y, n in ((-.34, .16, 6), (.36, .10, 4), (.02, -.44, 2)):
        for i in range(n):
            coin((x + rnd.uniform(-.03, .03), y + rnd.uniform(-.03, .03), .06 + i * .115), (0, 0, rnd.uniform(-50, 50)), .37)


@art
def kogut():
    """Policyjny kogut: do mandatów, kaucji i grzywien."""
    s = count()
    black, chrome = mat((.05, .055, .07), .35), mat((.75, .77, .80), .22, .9)
    box(black, (0, 0, .10), (1.90, .74, .20), .07)
    box(chrome, (0, 0, .24), (1.72, .60, .08), .03)
    box(mat((.88, .89, .90), .35), (0, 0, .47), (.40, .62, .44), .07)
    for x, c in ((-1, (.90, .03, .04)), (1, (.03, .12, .90))):
        box(mat(c, .10, 0, .80, .35), (x * .54, 0, .50), (.68, .62, .46), .12)
        tube(chrome, (x * .54, 0, .40), .13, .22, .03)
        ball(mat((1, .95, .85), .2, 0, 1, 2.5), (x * .54, 0, .54), .11)
    group(-20, (0, 0, 0), s)


@art
def logo():
    """Znak KartonBanku: świnka wychylająca się z turkusowego kafelka."""
    pig("happy", 10)


def badge(im):
    """Świnka na kafelku: uszy wystają ponad górną krawędź, dół jest obcięty jego zaokrągleniem."""
    k, n = 4, 256
    w = round(n * k * .82)                                 # szerokość świnki na kafelku
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    tile, top = Image.new("L", (n * k, n * k), 0), round(n * k * .14)
    ImageDraw.Draw(tile).rounded_rectangle((round(n * k * .05), top, round(n * k * .95), n * k - 1), round(n * k * .20), 255)
    t = np.linspace(0, 1, n * k)[:, None, None]
    grad = np.array([92, 222, 205]) * (1 - t) + np.array([12, 122, 118]) * t
    out = Image.fromarray(np.dstack([np.broadcast_to(grad, (n * k, n * k, 3)), np.asarray(tile)[..., None]]).round().astype("uint8"))
    free = tile.copy()
    ImageDraw.Draw(free).rectangle((round(n * k * .05), 0, round(n * k * .95), n * k // 2), fill=255)
    pic = Image.new("RGBA", out.size)
    pic.paste(im, ((n * k - w) // 2, round(n * k * .07)))
    pic.putalpha(ImageChops.multiply(pic.getchannel("A"), free))
    return Image.alpha_composite(out, pic).resize((n, n), Image.LANCZOS)


# --- kadr i światło ----------------------------------------------------------------------------------------

def render(name):
    global MATS
    MATS = {}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    ART[name]()
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in sc.objects:
        if o.type in ("MESH", "FONT", "CURVE"):
            e = o.evaluated_get(dg)
            pts += [e.matrix_world @ Vector(c) for c in e.bound_box]
    look = Vector((0, 1, -.16 if name == "logo" else -.36)).normalized()
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    m = co.rotation_euler.to_matrix().inverted()
    xs, ys = zip(*((m @ p).xy for p in pts))
    mid = co.rotation_euler.to_matrix() @ Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, 0))
    co.location = mid - look * 12
    cam.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.10
    sc.camera = co
    for at, e, size, c in (((-4, -5, 7), 500, 3.0, (1, .93, .82)), ((5, -4, 3), 170, 4.0, (.78, .88, 1)), ((1, 5, 5), 300, 3.0, (1, .85, .7))):
        li = bpy.data.lights.new("l", "AREA")
        li.energy, li.size, li.color = e, size, c
        lo = bpy.data.objects.new("l", li)
        lo.location = at
        lo.rotation_euler = (Vector((0, 0, .9)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(lo)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.85, .9, 1, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .48
    r = sc.render
    r.engine, r.film_transparent = "CYCLES", True
    r.resolution_x = r.resolution_y = PX
    r.threads_mode, r.threads = "FIXED", 2
    sc.cycles.samples, sc.cycles.use_denoising = int(os.environ.get("SPP", 64)), True
    sc.cycles.transparent_max_bounces = 16
    sc.view_settings.view_transform = "Standard"
    r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
    out = os.path.abspath("%s/%s.png" % (OUT, name))
    shot = lambda path: (setattr(r, "filepath", path), bpy.ops.render.render(write_still=True), np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255)[2]
    top = shot(out)
    if name == "logo":
        badge(crop(Image.open(out))).save(out, optimize=True)
        return
    things = [o for o in sc.objects if o.type in ("MESH", "FONT", "CURVE")]
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))   # cień osobno: sama rzecz ma wtedy czyste brzegi
    bpy.context.object.is_shadow_catcher = True
    for o in things:
        o.visible_camera = False
    sc.cycles.samples = 24
    im = under(top, shot(out)[..., 3])
    if name in SMALL:
        im.thumbnail((192, 192), Image.LANCZOS)
    im.save(out, optimize=True)


def clear_glass(im):
    """Przezroczystość szkła wychodzi z Cycles ziarnista (odszumianie jej nie rusza): uśredniamy ją w środku szyby."""
    a = im[..., 3]
    inside = (ndimage.minimum_filter(a, 9) > .02) & (ndimage.maximum_filter(a, 9) < .97)
    k = ndimage.gaussian_filter(inside.astype(float), 1.5)[..., None]
    return im * (1 - k) + ndimage.gaussian_filter(im, (2.2, 2.2, 0)) * k


def under(top, dark):
    """Podkłada cień pod rzecz. Zostaje tylko ten tuż przy niej - szeroka szara plama ucinałaby się na brzegu obrazka."""
    top = clear_glass(top)
    a = top[..., 3]
    near = Image.fromarray((np.where(a > .5, 255, 0)).astype("uint8")).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(PX * .030))
    dark = np.clip((dark - .22) / .78, 0, 1) * .72 * np.clip(np.asarray(near) / 255 * 1.9, 0, 1)
    alpha = a + dark * (1 - a)
    rgb = (top[..., :3] * a[..., None] + np.array([.10, .07, .12]) * (dark * (1 - a))[..., None]) / np.maximum(alpha, 1e-6)[..., None]
    return crop(Image.fromarray((np.dstack([rgb, alpha]) * 255).round().astype("uint8")))


def crop(im):
    """Bez pustych brzegów, żeby obrazek wypełniał swoje miejsce."""
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox())


if __name__ == "__main__":
    for n in sys.argv[1:] or ART:
        render(n)
        print("ok", n)
