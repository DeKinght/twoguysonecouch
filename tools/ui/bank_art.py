"""Obrazki 3D do aplikacji banku -> assets/ui/bank/<nazwa>.png (przezroczyste tło).

    python tools/ui/bank_art.py [nazwa ...]      (python z modułem bpy), potem import w Godocie

Styl jak nowe_assety: grube zaokrąglone bryły, matowa farba, tektura i taśma. Przód patrzy w -Y.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Quaternion, Vector
from PIL import Image

OUT = "assets/ui/bank"
FONT = "assets/ui/fonts/hud.ttf"
PX = 640
ART = {}
MATS = {}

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
    c.offset = size * .018  # grubsza litera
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


def coin(at, rot=(0, 0, 0), r=.2):
    s = count()
    tube(mat(GOLD, .28, .35), (0, 0, 0), r, r * .3, r * .06)
    ring(mat(GOLD2, .3, .35), (0, 0, r * .15), r * .76, r * .05)
    text(mat(GOLD2, .3, .35), "zł", (0, r * .03, r * .15), r * .95, (0, 0, 0), r * .05)
    e = group(start=s, at=at)
    e.rotation_euler = [math.radians(a) for a in rot]
    return e


def carton(at, size, turn=0.0):
    s = count()
    w, d, h = size
    box(mat(KRAFT, .8), (0, 0, h / 2), size, .025)
    box(mat(TAPE, .35), (0, 0, h / 2), (w * .17, d + .012, h + .012), .012)
    for x in (-1, 1):
        box(mat(KRAFT3, .8), (x * w * .29, 0, h + .008), (w * .40, d * .97, .02), .008)
    return group(turn, at, s)


# --- świnka ------------------------------------------------------------------------------------------------

def pig(mood):
    skin, deep, ink = mat(PINK, .38), mat(PINK2, .45), mat(DARK, .2)
    a, b, c = .86, .98, .80
    front = lambda x, z, k=1.0: Vector((x, -b * math.sqrt(max(1 - (x / a) ** 2 - (z / c) ** 2, 0)) * k, z))
    s = count()
    ball(skin, (0, 0, 0), 1, (a, b, c))
    for x in (-.44, .44):
        for y in (-.46, .48):
            tube(skin, (x, y, -.76), .2, .42, .06)
            tube(deep, (x, y, -.96), .205, .07, .025)
    tube(skin, (0, -1.0, -.06), .30, .24, .07, (90, 0, 0))
    ring(deep, (0, -1.115, -.06), .235, .018, (90, 0, 0))
    for x in (-.095, .095):
        ball(deep, (x, -1.12, -.05), .052, (1, .5, 1.35))
    for x in (-1, 1):  # uszy
        mesh(skin, [(x * .30, -.50, .60), (x * .74, -.36, .44), (x * .72, -.66, .98), (x * .50, -.36, .62)], [(0, 1, 2), (1, 3, 2), (3, 0, 2), (0, 3, 1)], .07)
        mesh(deep, [(x * .42, -.585, .66), (x * .65, -.51, .58), (x * .665, -.665, .86)], [(0, 1, 2)], .03, .02)
    line(skin, [(0, .94, .1), (.10, 1.12, .16), (.18, 1.10, .34), (.02, 1.10, .36), (.0, 1.18, .2), (.16, 1.28, .3)], .042)
    box(deep, (0, 0, c - .030), (.21, .40, .07), .03)
    box(mat(DARK, .8), (0, 0, c - .018), (.10, .28, .055), .02)
    # łata z taśmy na boku
    d = Vector((-.80, -.42, .16)).normalized()
    p = d / math.sqrt((d.x / a) ** 2 + (d.y / b) ** 2 + (d.z / c) ** 2)
    n = Vector((p.x / a ** 2, p.y / b ** 2, p.z / c ** 2)).normalized()
    for r in (.75, -.75):
        o = box(mat(TAPE, .45), p - n * .012, (.40, .12, .05), .015)
        q = n.to_track_quat("Z", "Y")
        o.rotation_euler = (q @ Quaternion((0, 0, 1), r)).to_euler()
    if mood == "happy":
        for x in (-1, 1):
            q = [front(x * .33 + d, .20 + .10 * (1 - (d / .13) ** 2), 1.012) for d in (-.13, -.075, 0, .075, .13)]
            line(ink, q, .032)
            ball(mat((1.0, .22, .30), .6), front(x * .52, -.02, .985), .1, (1, .35, .7))
        line(ink, [front(x, -.50 + 1.9 * x * x, 1.015) for x in (-.36, -.26, -.13, 0, .13, .26, .36)], .028)
    elif mood == "cool":
        for x in (-1, 1):
            box(mat(DARK, .08), front(x * .30, .24, 1.04), (.46, .10, .30), .045, (0, 0, x * 22))
            box(mat((.55, .65, .8), .1), front(x * .30 - .06, .31, 1.12), (.14, .02, .045), .01, (0, 30, x * 22))
            line(mat(DARK, .15), [front(x * .50, .27, 1.05), (x * .82, -.52, .30), (x * .84, -.2, .30)], .026)
        box(mat(DARK, .15), front(0, .28, 1.06), (.2, .06, .06), .02)
        line(ink, [front(x, -.50 + 1.7 * (x + .06) ** 2, 1.015) for x in (-.16, -.06, .06, .2, .33, .40)], .028)
    else:
        scared = mood == "panic"
        for x in (-1, 1):
            e = front(x * .31, .22, .94)
            ball(mat((.95, .95, .93), .15), e, .20 if scared else .175, (1, .62, 1.1))
            look = Vector((-x * .02, -.115 if not scared else -.132, .015 if scared else -.03))
            ball(ink, e + look, .055 if scared else .085, (1, .4, 1))
            ball(mat((1, 1, 1), .1, glow=.6), e + look + Vector((.022, -.03, .03)), .018)
            line(mat(PINK2, .5), [e + Vector((-x * .15, -.05, .31)), e + Vector((0, -.07, .275)), e + Vector((x * .17, -.03, .17))], .036)
        drop = mat((.25, .62, .95), .08)
        for at, r in ([((.62, -.70, .52), .09)] + ([((-.66, -.66, .42), .075), ((.70, -.70, .20), .065)] if scared else [])):
            ball(drop, at, r)
            tube(drop, (at[0], at[1], at[2] + r * 1.15), r * .82, r * 1.7, 0, r2=.004)
        if scared:
            ball(ink, front(0, -.50, .99), .17, (1.2, .4, .8))
            ball(mat((.85, .15, .18), .4), front(0, -.56, 1.03), .09, (1.2, .35, .5))
        else:
            line(ink, [front(x, -.47 + .045 * math.cos(x * 22), 1.015) for x in [i * .035 - .28 for i in range(17)]], .026)
    return group(24, (0, 0, .98), s)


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
    leaf = mat((.16, .55, .14), .5)
    line(mat(GREEN, .5), [(0, 0, 1.05), (.03, 0, 1.4), (-.03, 0, 1.75), (.0, 0, 2.05)], .042)
    for x, z, k, rr in ((-1, 1.78, 1.0, 28), (1, 1.92, 1.15, 34), (-.4, 2.18, .8, 65)):
        ball(leaf, (x * .27 * k, -.03, z + .08), .3 * k, (1, .22, .5), (0, -x * rr, 0))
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
    prof = [(0, 0), (.17, 0), (.21, .03), (.32, .22), (.33, .36), (.24, .52), (.14, .60), (.13, .68), (.20, .76)]
    V, F, N = [], [], 64
    for r, z in prof:
        V += [(r * math.cos(k / N * math.tau), r * math.sin(k / N * math.tau), z) for k in range(N)]
    for i in range(len(prof) - 1):
        F += [(i * N + k, i * N + (k + 1) % N, (i + 1) * N + (k + 1) % N, (i + 1) * N + k) for k in range(N)]
    mesh(vase, V, F, 0, .03)
    ring(mat(CREAM, .4), (0, 0, .30), .335, .018)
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
    drop = mat((.22, .58, .95), .06)
    for x, y, z, r in ((-1.52, -.5, 2.30, .10), (-1.45, -.6, 1.45, .085), (1.62, -.4, 2.42, .10), (1.72, -.5, 1.30, .08), (-.62, -.7, 2.98, .09), (.75, -.6, 3.05, .085)):
        ball(drop, (x, y, z), r)
        tube(drop, (x, y, z + r * 1.15), r * .82, r * 1.7, 0, r2=.004)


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
    look = Vector((0, 1, -.36)).normalized()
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
    # cień na podłodze
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
    bpy.context.object.is_shadow_catcher = True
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
    r.filepath = os.path.abspath("%s/%s.png" % (OUT, name))
    bpy.ops.render.render(write_still=True)
    trim_shadow(r.filepath)


def trim_shadow(path):
    """Zostaje tylko cień pod samą rzeczą - szeroka szara plama ucinałaby się na brzegu obrazka."""
    im = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255
    a = im[..., 3]
    shadow = (im[..., :3].max(2) < .10) & (a < .93)
    y, x = np.mgrid[0:1:a.shape[0] * 1j, 0:1:a.shape[1] * 1j]
    edge = np.clip(np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) / .10, 0, 1)
    im[..., 3] = np.where(shadow, np.clip((a - .30) / .70, 0, 1) * .75 * edge, a)
    out = Image.fromarray((im * 255).round().astype("uint8"))
    crop(out).save(path, optimize=True)


def crop(im):
    """Bez pustych brzegów, żeby obrazek wypełniał swoje miejsce."""
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox())


if __name__ == "__main__":
    for n in sys.argv[1:] or ART:
        render(n)
        print("ok", n)
