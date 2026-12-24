"""Auta NPC (ruch uliczny, parkingi, obwodnica) - generator modeli.

Użycie (z katalogu projektu):
    blender -b --factory-startup -P tools/blender/npc_cars.py -- [nazwa ...] [--preview plik.png]
Bez nazw: wszystkie auta. Wyjście: assets/models/npc_cars/<nazwa>.glb

UKŁAD: współrzędne jak w grze (x = lewo auta, y = góra, z = przód), 1 j. = 1,35 m
(TrafficManager.SCALE). Węzły: `body` + `wheel-front-left` itd. - tak jak w Kenney Car Kit.

KOLORY: siatka nie ma tekstur ani materiałów. UV.x wskazuje "slot" (farba, szyba, chrom...), a kolory
slotów i losowy lakier nakłada shaders/npc_car.gdshader. Kolejność SLOTS musi się zgadzać z shaderem.

KSZTAŁT: nadwozie i kabina to przekroje rozciągnięte wzdłuż auta (Loft). Szyby, lampy, szczeliny
drzwi, zderzaki to "łaty": wycinki odrobinę napompowanej kopii nadwozia, więc idealnie leżą na blachach.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

SLOTS = ["paint", "paint_dark", "glass", "trim", "chrome", "rubber", "head", "tail", "amber", "white",
         "black", "interior", "beacon_blue", "beacon_red", "yellow", "red", "rust", "wood", "orange", "sausage",
         "rim", "green", "blue", "cream", "seam", "primer", "lens", "mustard", "grey", "trash", "tape", "hot", "sil", "rotor", "bun", "DEL"]
N = len(SLOTS)
PREVIEW = {"paint": (.75, .1, .08), "paint_dark": (.35, .05, .04), "glass": (.06, .1, .14), "trim": (.05, .05, .06),
           "chrome": (.7, .72, .75), "rubber": (.025, .025, .03), "head": (.5, .55, .6), "tail": (.7, .02, .02),
           "amber": (1, .4, .02), "white": (.85, .85, .83), "black": (.03, .03, .035), "interior": (.35, .2, .11),
           "beacon_blue": (.05, .2, 1), "beacon_red": (1, .05, .05), "yellow": (1, .6, .02), "red": (.7, .04, .03),
           "rust": (.3, .11, .04), "wood": (.35, .18, .07), "orange": (.95, .3, .03), "sausage": (.65, .2, .1),
           "rim": (.45, .47, .5), "green": (.06, .3, .12), "blue": (.05, .15, .5), "cream": (.85, .75, .55),
           "seam": (.015, .015, .02), "primer": (.3, .3, .3), "lens": (1, 1, .95), "hot": (1, .08, .05), "sil": (.02, .025, .03), "bun": (.75, .42, .16), "rotor": (.25, .25, .26), "mustard": (.9, .6, .05),
           "grey": (.35, .36, .38), "trash": (.04, .045, .05), "tape": (.5, .5, .52), "DEL": (1, 0, 1)}
OUT = "assets/models/npc_cars"
FONT = "assets/ui/fonts/label.ttf"
COL = None


def to_bl(p):
    return Vector((p[0], -p[2], p[1]))


def paint_uv(me, slot):
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    uv = me.uv_layers.new(name="UVMap")
    u = (SLOTS.index(slot) + .5) / N
    uv.data.foreach_set("uv", [u, .5] * len(me.loops))


def mk(name, verts, faces, slot, smooth=38):
    """Obiekt z wierzchołków we współrzędnych gry; normalne na zewnątrz."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_bl(v) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    paint_uv(me, slot)
    ob = bpy.data.objects.new(name, me)
    COL.objects.link(ob)
    shade(ob, smooth)
    return ob


def shade(ob, angle):
    me = ob.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=math.radians(angle))


def baked(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    ob.modifiers.clear()
    ob.data = me
    return ob


def boolean(ob, cutter, op):
    m = ob.modifiers.new("b", "BOOLEAN")
    m.object = cutter
    m.operation = op
    m.solver = "MANIFOLD"
    return baked(ob)


def keep_normals(ob, ref, skip=("trim", "DEL")):
    """Po wycięciu dziur cieniowanie bierzemy z gładkiej, niepociętej bryły `ref` (bez smug przy nadkolach)."""
    me, rm = ob.data, ref.data
    tree = BVHTree.FromPolygons([v.co for v in rm.vertices], [p.vertices[:] for p in rm.polygons])
    rn = [Vector(c.vector) for c in rm.corner_normals]
    own = [Vector(c.vector) for c in me.corner_normals]
    uv = me.uv_layers[0].data
    bad = {SLOTS.index(x) for x in skip}
    for p in me.polygons:
        if int(uv[p.loop_start].uv.x * N) in bad:
            continue
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            _, n, k, _ = tree.find_nearest(co.lerp(p.center, .02))
            if k is None or n.dot(p.normal) < .5:
                continue
            q = rm.polygons[k]
            w = poly_3d_calc([rm.vertices[i].co for i in q.vertices], co)
            nn = sum((rn[l] * a for l, a in zip(q.loop_indices, w)), Vector())
            if nn.length > .5 and nn.dot(p.normal) > .3:
                own[li] = nn.normalized()
    me.normals_split_custom_set(own)


def drop(ob):
    bpy.data.objects.remove(ob, do_unlink=True)


def drop_faces(ob, slot="DEL"):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uv = bm.loops.layers.uv.active
    k = SLOTS.index(slot)
    dead = [f for f in bm.faces if int(f.loops[0][uv].uv.x * N) == k]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


# --- Bryły proste ---------------------------------------------------------------------------------

def prism(poly, axis, a, b, slot="DEL"):
    """Wielokąt rozciągnięty wzdłuż osi. x: punkty (z, y); y: (x, z); z: (x, y)."""
    def pt(p, h):
        return {"x": (h, p[1], p[0]), "y": (p[0], h, p[1]), "z": (p[0], p[1], h)}[axis]
    n = len(poly)
    v = [pt(p, a) for p in poly] + [pt(p, b) for p in poly]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return mk("prism", v, f, slot)


def circle(cx, cy, r, n=20, a0=0.0):
    return [(cx + r * math.cos(a0 + math.tau * i / n), cy + r * math.sin(a0 + math.tau * i / n)) for i in range(n)]


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def rbox(c, s, slot, r=.02, rot=(0, 0, 0), seg=2, taper=None):
    """Zaokrąglona kostka: środek, wymiary (x, y, z), obrót w stopniach (osie gry)."""
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    t = taper or (1, 1)
    v = [(sx * hx * (t[0] if sy > 0 else 1), sy * hy, sz * hz * (t[1] if sy > 0 else 1))
         for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    ob = mk("box", v, f, slot)
    if r > 0:
        m = ob.modifiers.new("bv", "BEVEL")
        m.width = min(r, min(s) * .48)
        m.segments = seg
        m.limit_method = "NONE"
        baked(ob)
        paint_uv(ob.data, slot)
        shade(ob, 50)
    return move(ob, c, rot)


def move(ob, c, rot=(0, 0, 0)):
    rx, ry, rz = (math.radians(a) for a in rot)
    m = Matrix.Rotation(-ry * -1, 4, "Z") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(-rz, 4, "Y")
    ob.data.transform(Matrix.Translation(to_bl(c)) @ m)
    return ob


def cyl(c, r, h, axis, slot, n=14, r2=None, smooth=38):
    """Walec (stożek przy r2) o środku c, wzdłuż osi gry."""
    r2 = r if r2 is None else r2
    def pt(a, rr, t):
        p, q = rr * math.cos(a), rr * math.sin(a)
        return {"x": (t, p, q), "y": (p, t, q), "z": (p, q, t)}[axis]
    v = [pt(math.tau * i / n, r, -h / 2) for i in range(n)] + [pt(math.tau * i / n, r2, h / 2) for i in range(n)]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return move(mk("cyl", v, f, slot, smooth), c)


def lathe(profile, slot, n=20, smooth=40, ring=False):
    """Bryła obrotowa wokół osi x: profil [(x, r)]. ring = zamknięty profil (pierścień z dziurą)."""
    v, f = [], []
    for x, r in profile:
        v += [(x, r * math.cos(math.tau * i / n), r * math.sin(math.tau * i / n)) for i in range(n)]
    for k in range(len(profile) - 1):
        f += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
    if ring:
        k = (len(profile) - 1) * n
        f += [(k + i, k + (i + 1) % n, (i + 1) % n, i) for i in range(n)]
    else:
        f += [tuple(range(n)), tuple(range(len(v) - 1, len(v) - n - 1, -1))]
    return mk("lathe", v, f, slot, smooth)


def dome(c, r, h, sgn, slot, n=16, m=4):
    """Wypukła soczewka: czasza o promieniu r i wysokości h, skierowana w +z (sgn=1) albo -z."""
    v = [(c[0] + r * math.cos(b) * math.cos(math.tau * i / n), c[1] + r * math.cos(b) * math.sin(math.tau * i / n), c[2] + sgn * h * math.sin(b))
         for b in (math.pi / 2 * k / m for k in range(m)) for i in range(n)] + [(c[0], c[1], c[2] + sgn * h)]
    f = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(m - 1) for i in range(n)]
    f += [((m - 1) * n + i, (m - 1) * n + (i + 1) % n, m * n) for i in range(n)] + [tuple(range(n))]
    return mk("dome", v, f, slot, 60)


def tube(pts, r, slot, n=6):
    """Zamknięta rurka po punktach (ramka lampy)."""
    P = [Vector(p) for p in pts]
    v, k = [], len(P)
    for i in range(k):
        t = (P[(i + 1) % k] - P[i - 1]).normalized()
        a = t.cross(Vector((0, 0, 1))).normalized()
        b = t.cross(a)
        v += [tuple(P[i] + a * r * math.cos(math.tau * j / n) + b * r * math.sin(math.tau * j / n)) for j in range(n)]
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) % k * n + (j + 1) % n, (i + 1) % k * n + j) for i in range(k) for j in range(n)]
    return mk("tube", v, f, slot, 60)


def clip_x(poly, xm):
    """Część wielokąta z x <= xm."""
    out = []
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        if x0 <= xm:
            out.append((x0, y0))
        if (x0 <= xm) != (x1 <= xm):
            out.append((xm, y0 + (y1 - y0) * (xm - x0) / (x1 - x0)))
    return out


def span_y(poly, x):
    """Dół i góra wielokąta na danym x."""
    ys = [y0 + (y1 - y0) * (x - x0) / (x1 - x0) for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]) if min(x0, x1) <= x <= max(x0, x1) and abs(x1 - x0) > 1e-9]
    return min(ys), max(ys)


# --- Nadwozie -------------------------------------------------------------------------------------

def lerp_poly(poly, z):
    if z <= poly[0][0]:
        return poly[0][1]
    for (a, va), (b, vb) in zip(poly, poly[1:]):
        if z <= b:
            return va + (vb - va) * (z - a) / max(b - a, 1e-6)
    return poly[-1][1]


class Loft:
    """Bryła z przekrojów: top / bot / width to łamane [(z, wartość)] rosnąco po z."""

    def __init__(self, top, bot, width, waist, r=.07, tum=.12, tuck=.15, crown=.015, end_r=.08, h=.03,
                 step=.16, slot="paint", drop_top=True, r_bot=.05):
        self.top, self.width = top, width if isinstance(width, list) else [(0, width)]
        self.bot = bot if isinstance(bot, list) else [(0, bot)]
        self.waist, self.r, self.tum, self.tuck = waist, r, tum, tuck
        self.crown, self.end_r, self.h, self.slot, self.drop_top, self.r_bot = crown, end_r, h, slot, drop_top, r_bot
        self.z0, self.z1 = top[0][0], top[-1][0]
        zs = {self.z0, self.z1}
        for d in (.08, .3, .62, 1.0):
            zs |= {self.z0 + end_r * d, self.z1 - end_r * d}
        for z, _ in top + self.width + self.bot:
            zs |= {z - h, z, z + h}
        zs = sorted(z for z in zs if self.z0 <= z <= self.z1)
        out = [zs[0]]
        for z in zs[1:]:
            if z - out[-1] < .006 and z != self.z1:
                continue
            k = int((z - out[-1]) / step)
            a = out[-1]
            out += [a + (z - a) * (i + 1) / (k + 1) for i in range(k)] + [z]
        self.zs = out
        self.arches = []
        self.cache = {}
        self.ob = self.build(slot)

    def smooth(self, poly, z):
        return sum(lerp_poly(poly, z + self.h * k) for k in (-1, -.5, 0, .5, 1)) / 5

    def end_inset(self, z):
        d = min(z - self.z0, self.z1 - z)
        if d >= self.end_r:
            return 0.0
        return self.end_r - math.sqrt(max(self.end_r ** 2 - (self.end_r - d) ** 2, 0))

    def y1(self, z):
        return self.smooth(self.top, z) - (self.end_inset(z) if self.drop_top else 0)

    def y0(self, z):
        return self.smooth(self.bot, z) + (self.end_inset(z) * .6 if self.drop_top else 0)

    def x(self, z, y):
        w = self.smooth(self.width, z) - self.end_inset(z)
        return w - (self.tum * (y - self.waist) if y > self.waist else self.tuck * (self.waist - y))

    def build(self, slot):
        v, f, n = [], [], 0
        for z in self.zs:
            y0, y1 = self.y0(z), self.y1(z)
            y1 = max(y1, y0 + .02)
            r = min(self.r, (y1 - y0) * .42)
            rb = min(self.r_bot, (y1 - y0) * .3)
            ym = min(max(self.waist, y0 + rb + .002), y1 - r - .002)
            xt = self.x(z, y1 - r)
            half = [(0, y0), (self.x(z, y0) - rb, y0), (self.x(z, y0 + rb), y0 + rb), (self.x(z, ym), ym),
                    (xt, y1 - r), (xt - r * .13, y1 - r * .5), (xt - r * .5, y1 - r * .13), (xt - r, y1),
                    (xt * .45, y1 + self.crown * .8), (0, y1 + self.crown)]
            ring = half + [(-x, y) for x, y in half[-2:0:-1]]
            n = len(ring)
            v += [(x, y, z) for x, y in ring]
        for k in range(len(self.zs) - 1):
            f += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
        f += [tuple(range(n)), tuple(range(len(v) - 1, len(v) - n - 1, -1))]
        return mk("loft", v, f, slot, 32)

    def cut_arches(self, wheels, r, depth=.3):
        self.arches = [(z, r) for z in wheels]
        self.depth = depth
        self.smooth_ob = self.build(self.slot)
        self.smooth_ob.hide_render = True
        self._cut(self.ob, "trim")

    def _cut(self, ob, slot):
        for z, r in self.arches:
            for s in (1, -1):
                x = self.x(z, .3)
                c = prism(circle(z, .3, r, 22), "x", s * (x - self.depth), s * (x + .3), slot)
                boolean(ob, c, "DIFFERENCE")
                drop(c)

    def shell(self, d):
        if d not in self.cache:
            ob = self.build(self.slot)
            me = ob.data
            nrm = [v.normal.copy() for v in me.vertices]
            for v, nn in zip(me.vertices, nrm):
                v.co += nn * d
            self._cut(ob, "DEL")
            ob.hide_render = True
            self.cache[d] = ob
        return self.cache[d]

    def patch(self, poly, axis, a, b, slot, d=.006, solid=False):
        src = self.shell(d)
        ob = src.copy()
        ob.data = src.data.copy()
        ob.hide_render = False
        COL.objects.link(ob)
        paint = SLOTS.index("DEL")
        for lp in ob.data.uv_layers[0].data:   # nadkola zostają DEL, blacha dostaje slot łaty
            if int(lp.uv.x * N) != paint:
                lp.uv.x = (SLOTS.index(slot) + .5) / N
        c = prism(poly, axis, a, b, slot if solid else "DEL")
        boolean(ob, c, "INTERSECT")
        drop(c)
        drop_faces(ob)
        if ob.data.polygons:
            shade(ob, 32)
            if not solid:
                keep_normals(ob, self.ref())
        return ob

    def ref(self):
        return getattr(self, "smooth_ob", None) or self.ob

    def side(self, poly, slot, d=.006, solid=False, inner=.2):
        for s in (1, -1):
            self.patch(poly, "x", s * inner, s * 1.2, slot, d, solid)

    def finish(self):
        if self.arches:
            keep_normals(self.ob, self.smooth_ob)
            drop(self.smooth_ob)
        for ob in self.cache.values():
            drop(ob)


# --- Auto -----------------------------------------------------------------------------------------

def wheel(name, pos, r, w, style, side):
    """Koło: opona + felga; twarz felgi po stronie `side` (+1 = lewa, x dodatnie)."""
    parts = []
    hw = w / 2
    rr = r * .66
    parts.append(lathe([(-hw * .85, rr), (-hw, r * .8), (-hw * .8, r * .97), (-hw * .5, r), (hw * .5, r),
                        (hw * .8, r * .97), (hw, r * .8), (hw * .9, rr), (hw * .15, rr)], "rubber", 22, 50))
    face = hw * .72
    if style == "steel":
        parts.append(lathe([(hw * .3, rr), (hw * .95, rr), (hw * .95, rr * .9), (face * .6, rr * .8), (face, rr * .5), (face * .95, rr * .3)], "rim", 18))
        parts += [cyl((face * .82, rr * .64 * math.cos(a), rr * .64 * math.sin(a)), rr * .1, .02, "x", "black", 6)
                  for a in [math.tau * i / 8 for i in range(8)]]
        parts.append(cyl((face, 0, 0), rr * .24, .03, "x", "chrome", 10))
        parts += [cyl((face + .004, rr * .38 * math.cos(a), rr * .38 * math.sin(a)), rr * .045, .014, "x", "trim", 5)
                  for a in [math.tau * i / 5 for i in range(5)]]
    elif style == "hubcap":
        parts.append(lathe([(hw * .3, rr), (hw * .95, rr), (hw * .95, rr * .88)], "white", 20))
        parts.append(lathe([(hw * .3, rr * .88), (hw * .7, rr * .86), (hw * 1.05, rr * .5), (hw * 1.15, rr * .2), (hw * 1.15, .005)], "chrome", 18, 60))
    else:
        rim, spokes, width, back = {"five": ("rim", 5, .30, "black"), "multi": ("rim", 10, .13, "black"),
                                    "dark": ("black", 6, .24, "grey"), "gold": ("mustard", 7, .18, "black"),
                                    "cross": ("chrome", 4, .34, "black")}[style]
        parts.append(lathe([(hw * .2, rr), (hw * .97, rr), (hw * .97, rr * .87), (hw * .3, rr * .85)], rim, 20))
        parts.append(cyl((hw * .25, 0, 0), rr * .86, .02, "x", back, 16))
        parts.append(cyl((hw * .42, 0, 0), rr * .62, .02, "x", "rotor", 18))
        parts.append(cyl((hw * .5, 0, 0), rr * .3, .03, "x", "trim", 10))
        for i in range(spokes):
            a = 360 * i / spokes
            b = rbox((0, 0, 0), (.028, rr * .86, rr * width), rim, .008, seg=1, taper=(1, .75))
            b.data.transform(Matrix.Translation(to_bl((face, rr * .45, 0))))
            b.data.transform(Matrix.Rotation(math.radians(a), 4, "X"))
            parts.append(b)
        parts.append(cyl((face + .005, 0, 0), rr * .3, .03, "x", rim, 14))
        parts.append(cyl((face + .018, 0, 0), rr * .13, .02, "x", "chrome", 10))
        parts += [cyl((face + .02, rr * .22 * math.cos(a), rr * .22 * math.sin(a)), rr * .035, .014, "x", "black", 5)
                  for a in [math.tau * i / 5 for i in range(5)]]
        parts.append(lathe([(hw * .9, rr * .97), (hw * 1.0, rr * .95), (hw * .9, rr * .9)], "chrome", 20, ring=True))
    ob = join(parts, name)
    if side < 0:
        ob.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
    ob.location = to_bl(pos)
    return ob


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def text(s, c, width, slot, facing, font=FONT, max_h=None):
    """Napis (płaska siatka). facing: +x / -x / +z / -z."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = s
    cu.font = bpy.data.fonts.load(os.path.abspath(font), check_existing=True)
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.resolution_u = 1
    tmp = bpy.data.objects.new("t", cu)
    COL.objects.link(tmp)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    drop(tmp)
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    k = width / (max(xs) - min(xs))
    if max_h:
        k = min(k, max_h / (max(ys) - min(ys)))
    me.transform(Matrix.Scale(k, 4) @ Matrix.Translation((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, 0)))
    # w Blenderze: tekst w płaszczyźnie XY -> pion, przodem do -Y (przód auta), potem obrót wokół Z
    ang = {"+z": 0, "+x": math.pi / 2, "-z": math.pi, "-x": -math.pi / 2}[facing]
    me.transform(Matrix.Translation(to_bl(c)) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X"))
    paint_uv(me, slot)
    ob = bpy.data.objects.new("text", me)
    COL.objects.link(ob)
    return ob


def both(s, x, y, z, width, slot, max_h=None):
    text(s, (x, y, z), width, slot, "+x", max_h=max_h)
    text(s, (-x, y, z), width, slot, "-x", max_h=max_h)


class Car:
    def __init__(self, wheels, r, tread=.2, rims="five", x=None):
        self.wz, self.r, self.tw, self.rims, self.wx = wheels, r, tread, rims, x
        self.b = self.c = None
        self.boot, self.badge = True, None

    # -- nadwozie z kabiną
    def body(self, top, width, y0=.17, waist=.5, **kw):
        self.b = Loft(top, y0, width, waist, **kw)
        self.b.cut_arches(self.wz, self.r + .045)
        return self.b

    def cabin(self, top, width, belt, tum=.3, r=.08, slot="paint", **kw):
        kw.setdefault("end_r", .06)
        self.c = Loft(top, belt - .12, width, belt, r=r, tum=tum, tuck=0, slot=slot, drop_top=False, **kw)
        self.belt = belt
        self.roof = max(y for _, y in top)
        return self.c

    def side_windows(self, spans, lo=.035, m=.06, frame=True):
        """Szyby boczne: spans = [(z0, z1)] między słupkami; górna krawędź idzie za linią dachu."""
        c = self.c
        def yin(z, m):
            return min(c.y1(z - m), c.y1(z), c.y1(z + m)) - m * .9
        for grow, slot, d in ([(.018, "seam", .004)] if frame else []) + [(0, "glass", .008)]:
            for a, b in spans:
                a2, b2 = a - grow, b + grow
                y = self.belt + lo - grow
                zs = sorted({a2, b2} | {a2 + (b2 - a2) * i / 24 for i in range(25)})
                pts = [(z, yin(z, m - grow)) for z in zs]
                up = [(z, t) for z, t in pts if t > y + .012]
                if len(up) < 2:
                    continue
                thin = [up[0]]
                for i in range(1, len(up) - 1):   # tylko załamania
                    (z0, t0), (z1, t1), (z2, t2) = thin[-1], up[i], up[i + 1]
                    if abs((t1 - t0) / (z1 - z0) - (t2 - t1) / (z2 - z1)) > .06:
                        thin.append(up[i])
                thin.append(up[-1])
                self.c.side([(up[0][0], y), (up[-1][0], y)] + thin[::-1], slot, d)

    def screens(self, front=True, rear=True, lo=.03, m=.065, top=None, mid=0.0, split=False):
        c = self.c
        for sgn, on in ((1, front), (-1, rear)):
            if not on:
                continue
            for grow, slot, d in ((.018, "seam", .004), (0, "glass", .008)):
                y0, y1 = self.belt + lo - grow, (top or self.roof - .05) + grow
                w = lerp_poly(c.width, c.z1 if sgn > 0 else c.z0)
                xa, xb = w - m + grow, w - c.tum * (y1 - self.belt) - m + grow
                poly = [(-xa, y0), (xa, y0), (xb, y1), (-xb, y1)]
                c.patch(poly, "z", mid, sgn * 3, slot, d)
            self._on_glass(sgn, mid, y0 + .0, y1, w - m)
            if split:
                c.patch(rect(-.012, y0, .012, y1), "z", mid, sgn * 3, "trim", .012)

    def _on_glass(self, sgn, mid, y0, y1, w):
        """Na szybie: lusterko i wycieraczki / linie ogrzewania (wnętrza celowo nie udajemy)."""
        h = y1 - y0
        def on(poly, slot, d=.0105, solid=False):
            self.c.patch(poly, "z", mid, sgn * 3, slot, d, solid)
        if sgn > 0:
            on(rect(-.055, y1 - .055, .055, y1 - .025), "trim", .012)
            for x in (-.36, .03):       # wycieraczki
                on([(x, y0 + .012), (x + .34, y0 + .05), (x + .34, y0 + .062), (x, y0 + .026)], "trim", .018, True)
            on(rect(-w * .97, y0, w * .97, y0 + .014), "trim", .013)
        else:
            for i in range(4):
                y = y0 + h * (.35 + .15 * i)
                on(rect(-w * .7, y, w * .7, y + .004), "rust", .012)

    def surf(self, x, y, sgn=1):
        """Punkt i normalna gładkiej karoserii widziane z przodu (sgn=1) albo z tyłu."""
        if not hasattr(self, "_tree"):
            me = self.b.ref().data
            self._tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices[:] for p in me.polygons])
        co, n, _, _ = self._tree.ray_cast(to_bl((x, y, sgn * 4)), to_bl((0, 0, -sgn)))
        return (-co.y, -n.y * sgn) if co else (None, 0)

    def headlamp(self, poly):
        """Reflektor: wnęka w błotniku, chromowana ramka, klosze z wypukłymi soczewkami i kierunkowskaz na rogu."""
        xs = [p[0] for p in poly]
        x0, xm = min(xs), min(xs)
        while xm < max(xs):                      # tylko tam, gdzie blacha patrzy do przodu
            lo, hi = span_y(poly, min(xm + .01, max(xs) - 1e-4))
            z, n = self.surf(xm + .01, (lo + hi) / 2)
            if z is None or n < .62:
                break
            xm += .01
        xm = min(xm, max(xs))
        face = clip_x(poly, xm)
        ring = []
        for (ax, ay), (bx, by) in zip(face, face[1:] + face[:1]):
            k = max(1, round(math.hypot(bx - ax, by - ay) / .035))
            ring += [(ax + (bx - ax) * i / k, ay + (by - ay) * i / k) for i in range(k)]
        zs = [self.surf(x, y)[0] for x, y in ring]
        ok = [z for z in zs if z is not None]
        zs = [z if z is not None else min(ok) for z in zs]
        back = min(zs) - .06
        two = xm - x0 > .17
        for m in (1, -1):
            c = prism([(m * x, y) for x, y in face], "z", back, self.b.z1 + .3, "trim")
            boolean(self.b.ob, c, "DIFFERENCE")
            drop(c)
            tube([(m * x, y, z + .001) for (x, y), z in zip(ring, zs)], .0115, "chrome")
            for f in ((.27, .73) if two else (.5,)):
                x = x0 + (xm - x0) * f
                lo, hi = span_y(face, x)
                r_ = min((hi - lo) * .43, (xm - x0) * (.22 if two else .43), .075)
                z = (self.surf(x, (lo + hi) / 2)[0] or min(zs)) - .012
                cyl((m * x, (lo + hi) / 2, (back + z) / 2), r_ * .8, z - back, "z", "chrome", 16, r_ * 1.08)
                dome((m * x, (lo + hi) / 2, z), r_ * .92, r_ * .42, 1, "lens")
            if max(xs) - xm > .025:              # reszta wielokąta zawija się na bok auta: pomarańczowy klosz
                side = [(-a, b) for a, b in clip_x([(-a, b) for a, b in poly], -(xm + .012))]
                if m > 0:
                    self.blinker(side)

    def blinker(self, poly, deep=.17):
        """Kierunkowskaz na rogu błotnika: chromowana oprawka i klosz z trzech poziomych żeber."""
        z, xs = self.b.z1, [p[0] for p in poly]
        x0 = min(xs)
        a0, b0 = span_y(poly, x0 + .002)
        a1, b1 = span_y(poly, max(min(max(xs), self.b.x(z - deep, (a0 + b0) / 2)) - .004, x0 + .004))
        far, h = max(xs) + .2, 3
        def band(lo, hi, x):                     # pas klosza między ułamkami wysokości, podąża za skosem lampy
            k = (far - x0) / max(max(xs) - x0, .02)
            ya, yb = lambda t: a0 + (a1 - a0) * min(t, 1), lambda t: b0 + (b1 - b0) * min(t, 1)
            return [(x, ya(0) + (yb(0) - ya(0)) * lo), (far, ya(1) + (yb(1) - ya(1)) * lo), (far, ya(1) + (yb(1) - ya(1)) * hi), (x, ya(0) + (yb(0) - ya(0)) * hi)]
        def on(pts, sl, dd, d):
            for m in (1, -1):
                self.b.patch([(m * x, y) for x, y in pts], "z", z - d, z + .3, sl, dd, True)
        on(band(0, 1, x0), "chrome", .009, deep)
        g = .10
        for i in range(h):
            on(band(g + (1 - 2 * g) * i / h + .035, g + (1 - 2 * g) * (i + 1) / h - .035, x0 + .009), "amber", .019, deep - .012)

    def taillamp(self, poly, d, deep):
        """Tylna lampa: ciemna podstawa i wypukłe segmenty (stop, kierunkowskaz, cofanie)."""
        z = self.b.z0
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        x0, x1, y0, y1 = min(xs), min(max(xs), self.b.x(z + .1, sum(ys) / len(ys)) - .02), min(ys), max(ys)
        def on(pts, sl, dd):
            for m in (1, -1):
                self.b.patch([(m * x, y) for x, y in pts], "z", z + deep, z - .3, sl, dd, True)
        on(poly, "trim", d)
        g, w, h = .011, x1 - x0, y1 - y0
        if h > w:
            for a, b, sl, dd in ((.52, 1, "hot", .020), (.26, .52, "amber", .017), (0, .26, "white", .014)):
                on(rect(x0 + g, y0 + h * a + g * (.5 if a else 1), x1 + .2, y0 + h * b - g * (.5 if b < 1 else 1)), sl, d + dd)
        else:
            for a, b, sl, dd in ((0, .24, "white", .014), (.24, .62, "tail", .018), (.62, 1.0, "hot", .020)):
                on(rect(x0 + w * a + g * (.5 if a else 1), y0 + g, x0 + w * b - g * .5 if b < 1 else x1 + .2, y1 - g), sl, d + dd)

    def fog(self, x, y, r=.034):
        """Halogen w zderzaku."""
        z = self.surf(x, y)[0] + .024
        for s in (1, -1):
            cyl((s * x, y, z), r * 1.25, .03, "z", "chrome", 14)
            dome((s * x, y, z + .013), r, .014, 1, "lens", 12, 3)

    def front(self, poly, slot, d=.008, solid=False, deep=.3, mirror=True):
        z = self.b.z1
        if slot == "head":
            return self.headlamp(poly)
        self.b.patch(poly, "z", z - deep, z + .3, slot, d, solid)
        if mirror:
            self.b.patch([(-x, y) for x, y in poly], "z", z - deep, z + .3, slot, d, solid)

    def rear(self, poly, slot, d=.008, solid=False, deep=.3, mirror=True):
        z = self.b.z0
        if slot in ("tail", "amber"):
            deep = min(deep, .17)
        if slot == "tail" and mirror:
            return self.taillamp(poly, d, deep)
        self.b.patch(poly, "z", z + deep, z - .3, slot, d, solid)
        if mirror:
            self.b.patch([(-x, y) for x, y in poly], "z", z + deep, z - .3, slot, d, solid)

    def round_lamp(self, x, y, r, z, slot="lens", ring="chrome", sgn=1):
        for s in (1, -1):
            cyl((s * x, y, z), r * 1.18, .06, "z", ring, 16)
            cyl((s * x, y, z + sgn * .02), r, .04, "z", "head" if slot == "lens" else slot, 16)
            dome((s * x, y, z + sgn * .038), r * .9, r * .38, sgn, slot)

    def bumpers(self, y1=.36, slot="trim", d=.028, f=True, r=True, deep=.26):
        if f:
            self.front(rect(-1, .05, 1, y1), slot, d, True, deep, False)
        if r:
            self.rear(rect(-1, .05, 1, y1), slot, d, True, deep, False)

    def sills(self, slot="trim", y=.27, d=.016):
        self.b.side(rect(self.wz[0], .05, self.wz[1], y), slot, d, True, .4)

    def flares(self, slot="trim", w=.05, d=.02):
        for z in self.wz:
            self.b.side(circle(z, .3, self.r + .045 + w, 22), slot, d, True, .45)

    def seams(self, zs, y0=.28, y1=None, handles=True, slot="chrome"):
        """Pionowe szczeliny drzwi + klamki."""
        y1 = y1 or self.belt
        for i, z in enumerate(zs):
            self.b.side(rect(z - .006, y0, z + .006, y1 + .05), "seam", .003)
            if handles and i < len(zs) - (len(zs) > 1):
                hz = z + .09
                hy = y1 - .075
                for s in (1, -1):
                    rbox((s * (self.b.x(hz, hy) + .006), hy, hz), (.025, .022, .1), slot, .006, seg=1)

    def hood(self, z0, z1, w=.5, slot="seam"):
        t = .006
        for x in (w, -w):
            self.b.patch([(x - t, z0), (x + t, z0), (x * .92 + t, z1), (x * .92 - t, z1)], "y", .45, 2, slot, .003)
        self.b.patch(rect(-w, z0 - t, w, z0 + t), "y", .45, 2, slot, .003)

    def mirrors(self, z, y=None, slot="paint", big=False):
        y = y or self.belt + .06
        for s in (1, -1):
            x = self.c.x(z, y) if self.c else self.b.x(z, y)
            if big:
                rbox((s * (x + .05), y + .08, z + .04), (.1, .02, .02), "trim", 0)
                rbox((s * min(x + .09, .73), y + .06, z + .05), (.05, .2, .05), "trim", .015)
            else:
                rbox((s * (x + .02), y - .03, z), (.09, .025, .035), "trim", 0)
                rbox((s * min(x + .065, .72), y, z), (.1, .075, .06), slot, .022)
                rbox((s * min(x + .065, .72), y, z - .03), (.075, .052, .006), "chrome", 0)

    def plates(self, yf=.3, yr=.42, label="", f=True):
        z1, z0 = self.b.z1 + .03, self.b.z0 - .012
        if f:
            rbox((0, yf, z1), (.28, .075, .012), "white", .004, seg=1)
        rbox((0, yr, z0), (.28, .075, .02), "white", .004, seg=1)
        if label:
            if f:
                text(label, (0, yf, z1 + .008), .22, "black", "+z", max_h=.045)
            text(label, (0, yr, z0 - .012), .22, "black", "-z", max_h=.045)

    def grille(self, x, y0, y1, bars=3, bar="chrome", back="black", d=.01, vertical=False):
        self.front(rect(-x, y0, x, y1), back, d, False, .3, False)
        for i in range(bars):
            if vertical:
                cx = -x + 2 * x * (i + .5) / bars
                self.front(rect(cx - .008, y0 + .01, cx + .008, y1 - .01), bar, d + .008, True, .2, False)
            else:
                cy = y0 + (y1 - y0) * (i + .5) / bars
                self.front(rect(-x + .01, cy - .007, x - .01, cy + .007), bar, d + .008, True, .2, False)

    def exhaust(self, xs, y=.2, r=.03, slot="chrome"):
        for x in xs:
            cyl((x, y, self.b.z0 - .01), r, .14, "z", slot, 10)
            cyl((x, y, self.b.z0 - .079), r * .75, .006, "z", "black", 10)

    def rear_wiper(self):
        y = self.belt + .05
        self.c.patch([(-.02, y - .03), (.02, y - .03), (.24, y + .07), (.235, y + .085)], "z", 0, -3, "trim", .018, True)

    def sunroof(self, z0, z1, w=.3):
        y = self.belt + .2
        self.c.patch(rect(-w - .015, z0 - .015, w + .015, z1 + .015), "y", y, 3, "seam", .004)
        self.c.patch(rect(-w, z0, w, z1), "y", y, 3, "glass", .008)

    def sill_strip(self, z0, z1, slot="chrome"):
        """Listwa pod szybami bocznymi."""
        y = self.belt + .012
        self.c.side(rect(z0, y - .008, z1, y + .006), slot, .014, True, .3)

    def side_text(self, s, z, y, width, slot, h):
        """Napis na boku nadwozia, odsunięty tak, by najszersze miejsce blachy go nie zasłaniało."""
        x = max(self.b.x(z + dz, y + dy) for dz in (-width / 2, 0, width / 2) for dy in (-h / 2, 0, h / 2))
        both(s, x + .011, y, z, width, slot, h)

    def mudflaps(self, slot="trim"):
        for z in self.wz:
            for sgn in (1, -1):
                rbox((sgn * (self.b.x(z, .3) - .13), .2, z - self.r - .06), (.22, .2, .015), slot, 0)

    def markers(self, z, xs=(-.4, -.2, 0, .2, .4)):
        """Światełka obrysowe na dachu kabiny."""
        for x in xs:
            rbox((x, self.c.y1(z) + .018, z), (.07, .03, .04), "amber", .01, seg=1)

    def details(self):
        """Drobiazgi wspólne dla całej floty: wlew paliwa, kierunkowskazy, klapa, znaczek, podwozie."""
        b, r = self.b, self.r
        zb, zf = self.wz
        top = .3 + r + .045
        paint = b.slot
        belt = getattr(self, "belt", .78)
        if belt - top > .1:
            y = (belt + top) / 2
            for g, sl, d in ((.042, "seam", .0035), (.036, paint, .006)):
                b.patch([(zb + px * g, y + py * g) for px, py in ((-1, -.7), (-.7, -1), (.7, -1), (1, -.7), (1, .7), (.7, 1), (-.7, 1), (-1, .7))],
                        "x", -.2, -1.2, sl, d)
        z = zf - r - .13
        b.side(rect(z - .035, .55, z + .035, .575), "amber", .012, True, .4)
        if self.boot:
            y1, y0 = b.y1(b.z0 + .06), .44
            for x in (.5, -.5):
                self.rear(rect(x - .005, y0, x + .005, y1 + .1), "seam", .0035, mirror=False)
            self.rear(rect(-.5, y0 - .005, .5, y0 + .005), "seam", .0035, mirror=False)
        if self.badge:
            for f, y in ((self.front, self.badge[0]), (self.rear, self.badge[1])):
                if y:
                    f(circle(0, y, .036, 14), "chrome", .014, True, .2, False)
                    f([(-.02, y - .012), (0, y + .022), (.02, y - .012), (0, y - .002)], "black", .017, False, .2, False)
        # podwozie (auta w tej grze często lądują na dachu)
        y = lerp_poly(b.bot, 0)
        w = lerp_poly(b.width, 0)
        for zz in self.wz:
            cyl((0, r, zz), .035, w * 1.7, "x", "grey", 8)
            cyl((0, r * .95, zz), .08, .16, "x", "trim", 10)
        cyl((0, y, (zb + zf) / 2), .03, zf - zb, "z", "grey", 8)
        a, c = b.z0 + .06, zb + r + .5
        cyl((-.3, y - .005, (a + c) / 2), .025, c - a, "z", "rust", 7)
        rbox((-.3, y, zb + r + .25), (.2, .08, .32), "grey", .03, seg=1)
        rbox((.05, y, zf - .05), (.44, .07, .4), "trim", .02, seg=1)

    def done(self, name):
        self.details()
        for l in (self.b, self.c):
            if l:
                l.finish()
        parts = [o for o in COL.objects if o.type == "MESH"]
        body = join(parts, "body")
        obs = [body]
        w = self.wx or lerp_poly(self.b.width, 0) - self.tw / 2 - .015
        for z, fb in ((self.wz[1], "front"), (self.wz[0], "back")):
            for s, lr in ((1, "left"), (-1, "right")):
                obs.append(wheel("wheel-%s-%s" % (fb, lr), (s * w, self.r, z), self.r, self.tw, self.rims, s))
        return obs


def lightbar(y, z, slots=("beacon_blue", "beacon_red"), w=.72, base="trim"):
    rbox((0, y + .015, z), (w, .03, .15), base, .01)
    h = w / 2 - .05
    rbox((h / 2 + .045, y + .065, z), (h, .075, .13), slots[0], .025)
    rbox((-h / 2 - .045, y + .065, z), (h, .075, .13), slots[1], .025)
    rbox((0, y + .06, z), (.085, .06, .12), "white", .01)


exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "npc_cars_fleet.py"), encoding="utf-8").read(),
             "npc_cars_fleet.py", "exec"))


def export(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_materials="NONE",
                              export_yup=True, export_apply=False, export_animations=False)


def preview(path, groups):
    img = bpy.data.images.new("pal", N, 1)
    px = []
    for s in SLOTS:
        px += [c ** (1 / 2.2) for c in PREVIEW[s]] + [1]
    img.pixels = px
    m = bpy.data.materials.new("pal")
    m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image, t.interpolation = img, "Closest"
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = .35
    m.node_tree.links.new(t.outputs[0], p.inputs["Base Color"])
    cols = 4
    for i, obs in enumerate(groups):
        for o in obs:
            o.data.materials.clear()
            o.data.materials.append(m)
            back = "--back" in sys.argv
            if back:
                o.matrix_world = Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world
            o.matrix_world = Matrix.Translation(((i % cols) * 2.5, (i // cols) * 3.9, 0)) @ o.matrix_world
    s = bpy.context.scene
    rows = (len(groups) - 1) // cols + 1
    n = min(len(groups), cols)
    ctr = Vector(((n - 1) * 1.25, (rows - 1) * 1.95, .5))
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    s.collection.objects.link(cam)
    s.camera = cam
    span = max(n * 2.7, rows * 3.4 + 1)
    cam.location = ctr + Vector((.62, -1.0, .62)).normalized() * span * 1.3
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    l = bpy.data.lights.new("s", "SUN")
    l.energy = 2.4
    lo = bpy.data.objects.new("s", l)
    lo.rotation_euler = (.75, .35, .5)
    s.collection.objects.link(lo)
    g = mk("floor", [(-30, 0, -30), (30, 0, -30), (30, 0, 30), (-30, 0, 30)], [(0, 1, 2, 3)], "rim")
    g.data.materials.append(m)
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    bg = s.world.node_tree.nodes.get("Background") or s.world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = (.32, .4, .5, 1)
    s.render.resolution_x, s.render.resolution_y = 1700, 1150
    s.view_settings.view_transform = "Standard"
    s.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


def main():
    global COL
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    prev = args[args.index("--preview") + 1] if "--preview" in args else None
    names = [a for a in args if not a.startswith("--") and a != prev] or list(FLEET)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    groups = []
    for n in names:
        COL = bpy.data.collections.new(n)
        bpy.context.scene.collection.children.link(COL)
        obs = FLEET[n]().done(n)
        tris = 0
        for o in obs:
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
        b = [v.co for v in obs[0].data.vertices]
        print("AUTO %-14s %6d trójk. (nadwozie %d)  szer. %.2f  wys. %.2f  dł. %.2f" % (
            n, tris, len(obs[0].data.loop_triangles), max(v.x for v in b) - min(v.x for v in b),
            max(v.z for v in b), max(v.y for v in b) - min(v.y for v in b)))
        export(n, obs)
        for o in obs:
            o.name = n + "." + o.name
        groups.append(obs)
    if prev:
        preview(prev, groups)


main()
