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
                 step=.18, slot="paint", drop_top=True, r_bot=.05, wheels=(), wr=.28, form=0.0, flare=.045, crease=None,
                 bow=(0.0, 0.0), dome=0.0, barrel=0.0, nose=(), stern=()):
        """form = siła przetłoczeń boku, flare = wypukłość błotników, crease = wysokość ostrego załamania, bow = (tył, przód) o tyle
        cofają się narożniki, dome = garb na masce, barrel = wybrzuszenie szyb bocznych. nose / stern = profil czoła widziany z boku:
        [(wysokość, o ile wystaje w przód / w tył)] - zderzak, wcięcie na grill, warga maski."""
        self.top, self.width = top, width if isinstance(width, list) else [(0, width)]
        self.bot = bot if isinstance(bot, list) else [(0, bot)]
        self.waist, self.r, self.tum, self.tuck = waist, r, tum, tuck
        self.crown, self.end_r, self.h, self.slot, self.drop_top, self.r_bot = crown, end_r, h, slot, drop_top, r_bot
        self.z0, self.z1 = top[0][0], top[-1][0]
        self.wheels, self.wr, self.form, self.flare, self.bow, self.dome, self.barrel = wheels, wr, form, flare, bow, dome, barrel
        self.crease = crease or waist + .58 * (lerp_poly(top, 0) - waist)
        self.memo = {}
        self.nose, self.stern = sorted(nose), sorted(stern)
        self.levels = sorted({round(y, 4) for y, _ in list(nose) + list(stern)})
        zs = {self.z0, self.z1}
        for d in (.08, .3, .62, 1.0):
            zs |= {self.z0 + end_r * d, self.z1 - end_r * d}
        for z, _ in top + self.width + self.bot:
            zs |= {z - h, z, z + h}
        for z in wheels:                         # błotniki potrzebują gęstszych przekrojów
            zs |= {z + (wr + .24) * k for k in (-.95, -.6, -.28, 0, .28, .6, .95)}
        zs = sorted(z for z in zs if self.z0 <= z <= self.z1)
        out = [zs[0]]
        for z in zs[1:]:
            if z - out[-1] < (.018 if self.form else .006) and z != self.z1:
                continue
            k = int((z - out[-1]) / step)
            a = out[-1]
            out += [a + (z - a) * (i + 1) / (k + 1) for i in range(k)] + [z]
        self.zs = out
        self.arches = []
        self.cache, self.raw = {}, {}
        self.ob = self.build(slot)

    def smooth(self, poly, z):
        return sum(lerp_poly(poly, z + self.h * k) for k in (-1, -.5, 0, .5, 1)) / 5

    def end_inset(self, z):
        d = min(z - self.z0, self.z1 - z)
        if d >= self.end_r:
            return 0.0
        return self.end_r - math.sqrt(max(self.end_r ** 2 - (self.end_r - d) ** 2, 0))

    def y1(self, z):
        if z not in self.memo:
            self.memo[z] = self.smooth(self.top, z) - (self.end_inset(z) if self.drop_top else 0)
        return self.memo[z]

    def y0(self, z):
        return self.smooth(self.bot, z) + (self.end_inset(z) * .6 if self.drop_top else 0)

    def fender(self, z):
        """0..1: jak blisko koła jest ten przekrój."""
        return max([max(0, 1 - ((z - w) / (self.wr + .24)) ** 2) ** 1.5 for w in self.wheels] or [0])

    def x(self, z, y):
        w = self.smooth(self.width, z) - self.end_inset(z)
        w -= self.tum * (y - self.waist) if y > self.waist else self.tuck * (self.waist - y)
        if self.form:
            top, c, d = self.y1(z), self.crease, y - self.crease
            fade = min(1, max(0, (top - y) / .10))                             # przy krawędzi maski wszystko się wygładza
            ridge = max(0, 1 - (d / .055 if d > 0 else -d / .035))             # ostre przetłoczenie
            scoop = math.exp(-((y - c + .125) / .062) ** 2) * (1 - .75 * self.fender(z))  # wklęsły pas pod nim
            sill = max(0, 1 - (y - self.y0(z)) / .13) ** 2
            w += self.form * (.013 * ridge * fade - .021 * scoop + .012 * sill)
            w += self.flare * self.fender(z) * (.40 + .60 * fade) * min(1, .45 + max(0, (y - self.y0(z)) / .25))
        if self.barrel:
            u = min(1, max(0, (y - self.waist) / max(max(v for _, v in self.top) - self.waist, .1)))
            w += self.barrel * 4 * u * (1 - u)
        return w

    def shift(self, z, k=1.0, y=None):
        """O tyle przesuwa się punkt boku (k = 1) względem środka auta: wygięcie zderzaków, maski i szyb widziane z góry,
        a przy samych czołach także profil nosa i kufra (y)."""
        out = 0.0
        e = lambda t: t * t * (3 - 2 * t)
        if any(self.bow):
            L = self.z1 - self.z0
            reach = min(.55, L * .45) if self.drop_top else L * .42
            a, b = max(0, 1 - (z - self.z0) / reach), max(0, 1 - (self.z1 - z) / reach)
            out += (self.bow[0] * e(a) - self.bow[1] * e(b)) * abs(k) ** 2.2
        if y is not None and self.levels:
            a, b = max(0, 1 - (z - self.z0) / .20), max(0, 1 - (self.z1 - z) / .20)
            if a and self.stern:
                out -= lerp_poly(self.stern, y) * e(a)
            if b and self.nose:
                out += lerp_poly(self.nose, y) * e(b)
        return out

    COLS = (.88, .72, .57, .48, .24, 0.0)                    # kolumny punktów na masce (grzbiet błotnika, dolinka, brzeg garbu...)

    def ring(self, z):
        """Połowa przekroju: dół od środka do progu, bok w górę, zaokrąglony narożnik, góra do środka."""
        y0, y1 = self.y0(z), self.y1(z)
        y1 = max(y1, y0 + .02)
        r = min(self.r, (y1 - y0) * .42)
        rb = min(self.r_bot, (y1 - y0) * .3)
        lo, hi = y0 + rb + .002, y1 - r - .002
        ys = list(self.levels)
        if self.form:
            c = self.crease
            ys += [y0 + .10, c - .19, c - .125, c - .06, c - .026, c, c + .026, c + .06]
        elif self.barrel:
            ys += [lo + (hi - lo) * t for t in (.0, .2, .4, .6, .8)]
        else:
            ys += [min(max(self.waist, lo), hi)]
        n = len(ys)
        ys = [max(lo + .0025 * i, min(v, hi - .0025 * (n - 1 - i))) for i, v in enumerate(sorted(ys))]
        xb, xt = self.x(z, y0) - rb, self.x(z, y1 - r)
        half = [(xb * t, y0) for t in self.COLS[::-1]] + [(xb, y0), (self.x(z, y0 + rb), y0 + rb)] + [(self.x(z, v), v) for v in ys]
        half += [(xt, y1 - r), (xt - r * .13, y1 - r * .5), (xt - r * .5, y1 - r * .13), (xt - r, y1)]
        w, f, hood = xt - r, 0.0, 0.0
        if self.form:
            f = self.fender(z)
            if self.dome:                        # garb na masce: od podszybia do nosa
                a, b = max(self.wheels) - self.wr - .12, self.z1 - .10
                hood = max(0, min(1, (z - a) / .14, (b - z) / .18))
        for t, g, h in zip(self.COLS, (.75, -.15, -.30, 0, 0, 0), (0, 0, .15, 1, 1, 1)):
            half.append((w * t, y1 + self.crown * (1 - t * t) + .020 * self.form * f * g + self.dome * hood * h))
        return half

    def build(self, slot):
        v, f = [], []
        halves = [self.ring(z) for z in self.zs]
        m, c = len(halves[0]), len(self.COLS)
        n = 2 * m - 2
        def put(x, y, z, w):
            v.append((x, y, z + self.shift(z, x / w, y)))
        for z, half in zip(self.zs, halves):
            w = max(x for x, _ in half)
            for x, y in half + [(-x, y) for x, y in half[-2:0:-1]]:
                put(x, y, z, w)
        for k in range(len(self.zs) - 1):
            f += [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for i in range(n)]
        for k, flip in ((0, True), (len(self.zs) - 1, False)):
            z, half = self.zs[k], halves[k]
            w = max(x for x, _ in half)
            right = lambda j: k * n + j                      # punkt połówki o numerze j po stronie +x i jego odbicie
            left = lambda j: k * n + (n - j) % n
            rows = []
            lo, hi = c, m - c - 1                            # od krawędzi spodu do krawędzi maski
            rows.append([right(c - i) for i in range(c)] + [right(0)] + [left(i) for i in range(1, c)] + [left(c)])
            for j in range(lo + 1, hi):
                x, y = half[j]
                row = [right(j)]
                for t in self.COLS[:-1] + (0.0,) + tuple(-t for t in self.COLS[-2::-1]):
                    row.append(len(v))
                    put(x * t, y, z, w)
                rows.append(row + [left(j)])
            rows.append([right(hi + i) for i in range(c)] + [right(m - 1)] + [left(m - 1 - i) for i in range(1, c)] + [left(hi)])
            for a, b in zip(rows, rows[1:]):
                for i in range(len(a) - 1):
                    q = (a[i], a[i + 1], b[i + 1], b[i])
                    f.append(q[::-1] if flip else q)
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
            raw = ob.copy()                        # niepocięta kopia: z niej łaty biorą gładkie cieniowanie
            raw.data = ob.data.copy()
            self.raw[d] = raw
            self._cut(ob, "DEL")
            ob.hide_render = True
            self.cache[d] = ob
        return self.cache[d]

    def patch(self, poly, axis, a, b, slot, d=.006, solid=False, hole=None):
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
        if hole:
            lo, hi = min(a, b) - .1, max(a, b) + .1
            c = prism(hole, axis, lo, hi, slot if solid else "DEL")
            boolean(ob, c, "DIFFERENCE")
            drop(c)
        drop_faces(ob)
        if ob.data.polygons:
            shade(ob, 32)
            if not solid:
                keep_normals(ob, self.raw[d])
        return ob

    def pocket(self, poly, axis, a, b, depth, floor, wall):
        """Wnęka o głębokości `depth`, której dno powtarza krzywiznę blachy."""
        cut = prism(poly, axis, a, b, wall)
        core = self.shell(-depth)
        lid = core.copy()
        lid.data = core.data.copy()
        lid.hide_render = False
        COL.objects.link(lid)
        paint_uv(lid.data, floor)
        boolean(cut, lid, "DIFFERENCE")
        boolean(self.ob, cut, "DIFFERENCE")
        drop(lid)
        drop(cut)

    def ref(self):
        return getattr(self, "smooth_ob", None) or self.ob

    def side(self, poly, slot, d=.006, solid=False, inner=.2, hole=None):
        return [self.patch(poly, "x", s * inner, s * 1.2, slot, d, solid, hole) for s in (1, -1)]

    def finish(self):
        if not getattr(self, "smooth_ob", None):
            self.smooth_ob = self.build(self.slot)
        keep_normals(self.ob, self.smooth_ob, ("trim", "DEL", "seam", "interior", "black"))
        drop(self.smooth_ob)
        for ob in list(self.cache.values()) + list(self.raw.values()):
            drop(ob)


# --- Auto -----------------------------------------------------------------------------------------

def wheel(name, pos, r, w, style, side):
    """Koło: opona z rowkami i wypukłym bokiem, głęboka obręcz, tarcza z zaciskiem i ramiona; twarz felgi po stronie `side`."""
    parts = []
    hw, rr = w / 2, r * .68
    tyre = [(-hw * .80, rr * .97), (-hw * .96, rr * 1.06), (-hw, r * .83), (-hw * .97, r * .90), (-hw * .84, r * .965), (-hw * .70, r * .99),
            (-hw * .42, r), (-hw * .38, r * .968), (-hw * .30, r * .968), (-hw * .26, r), (hw * .26, r), (hw * .30, r * .968), (hw * .38, r * .968),
            (hw * .42, r), (hw * .70, r * .99), (hw * .84, r * .965), (hw * .97, r * .90), (hw, r * .83), (hw * .985, r * .80), (hw * 1.0, r * .775),
            (hw * .96, rr * 1.06), (hw * .84, rr * .985), (hw * .10, rr * .93)]
    parts.append(lathe(tyre, "rubber", 26, 42))
    face = hw * .80
    def lugs(x, rad, rl, n=5, slot="chrome"):
        return [cyl((x, rad * math.cos(a), rad * math.sin(a)), rl, .016, "x", slot, 6) for a in [math.tau * (i + .5) / n for i in range(n)]]
    if style in ("steel", "hubcap"):
        col = "rim" if style == "steel" else "white"
        parts.append(lathe([(hw * .05, rr * .97), (hw * .90, rr * .99), (hw * .97, rr * .955), (hw * .93, rr * .90), (hw * .42, rr * .86), (hw * .36, rr * .72),
                            (hw * .60, rr * .56), (hw * .66, rr * .44), (hw * .52, rr * .34), (hw * .50, rr * .02)], col, 26, 34))
        if style == "steel":
            for i in range(8):                       # owalne otwory
                a = math.tau * i / 8
                o = cyl((0, 0, 0), rr * .085, .012, "x", "black", 10)
                o.data.transform(Matrix.Diagonal((1, 1.5, 1, 1)))
                o.data.transform(Matrix.Translation(to_bl((hw * .47, rr * .665, 0))))
                o.data.transform(Matrix.Rotation(a, 4, "X"))
                parts.append(o)
            parts.append(lathe([(hw * .50, rr * .26), (hw * .74, rr * .235), (hw * .84, rr * .16), (hw * .86, .004)], "chrome", 18, 50))
            parts += lugs(hw * .60, rr * .37, rr * .048)
        else:
            parts.append(lathe([(hw * .50, rr * .84), (hw * .76, rr * .82), (hw * .90, rr * .70), (hw * .96, rr * .52), (hw * .90, rr * .44), (hw * 1.02, rr * .34), (hw * 1.10, rr * .18), (hw * 1.12, .004)], "chrome", 26, 40))
    else:
        rim, spokes, width, twin, cal = {"five": ("rim", 5, .30, 0, "hot"), "multi": ("rim", 10, .115, 0, "grey"), "dark": ("grey", 6, .24, 0, "grey"),
                                         "gold": ("mustard", 7, .17, 0, "hot"), "cross": ("chrome", 5, .15, .17, "yellow"), "twin": ("rim", 5, .12, .15, "grey"),
                                         "turbine": ("rim", 14, .085, 0, "grey")}[style]
        parts.append(lathe([(-hw * .50, rr * .92), (hw * .90, rr * .99), (hw * .985, rr * .96), (hw * .95, rr * .90), (hw * .72, rr * .86), (-hw * .45, rr * .80)], rim, 26, 40))
        parts.append(lathe([(-hw * .52, rr * .90), (-hw * .40, rr * .84), (-hw * .40, .004)], "black", 20))
        parts.append(lathe([(-hw * .10, rr * .68), (-hw * .02, rr * .69), (hw * .06, rr * .68), (hw * .06, rr * .36), (hw * .20, rr * .34), (hw * .22, .004)], "rotor", 24, 30))
        c = rbox((0, 0, 0), (hw * .46, rr * .24, rr * .62), cal, rr * .06)         # zacisk hamulca
        c.data.transform(Matrix.Translation(to_bl((hw * .02, rr * .64, 0))))
        c.data.transform(Matrix.Rotation(math.radians(-62), 4, "X"))
        parts.append(c)
        for i in range(spokes):
            for off in ((-twin, twin) if twin else (0,)):
                L, wo, wi = rr * .88, rr * width * .5, rr * width * (.62 if not twin else .5)
                th = hw * .20
                prof = [(rr * .16, face * 1.00, wi), (rr * .34, face * 1.02, wi * .96), (rr * .62, face * .95, wo * .92), (L, face * .98, wo * 1.25)]
                v, f = [], []
                for y, x, h in prof:                 # ramię: płaska twarz, ścięte krawędzie, podcięty tył
                    zc = off * rr * (y / L)
                    v += [(x - th, y, zc - h), (x - th * .35, y, zc - h * 1.06), (x, y, zc - h * .72), (x, y, zc + h * .72), (x - th * .35, y, zc + h * 1.06), (x - th, y, zc + h)]
                for k in range(3):
                    f += [(k * 6 + q, k * 6 + (q + 1) % 6, k * 6 + 6 + (q + 1) % 6, k * 6 + 6 + q) for q in range(6)]
                f += [tuple(range(6)), tuple(range(23, 17, -1))]
                b = mk("spoke", v, f, rim, 24)
                b.data.transform(Matrix.Rotation(math.tau * i / spokes, 4, "X"))
                parts.append(b)
        parts.append(lathe([(hw * .10, rr * .30), (face * .98, rr * .29), (face * 1.05, rr * .22), (face * 1.05, .004)], rim, 20, 30))
        parts.append(lathe([(face * 1.0, rr * .135), (face * 1.13, rr * .12), (face * 1.16, .004)], "chrome", 16, 40))
        parts += lugs(face * 1.05, rr * .205, rr * .035)
    ob = join(parts, name)
    if side < 0:
        ob.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
    ob.location = to_bl(pos)
    return ob


def strip(pts, h, d, slot, r=.35):
    """Listwa o przekroju h (w górę) x d (na zewnątrz) po punktach [(x, y, z, normalna x, normalna z)]; ścięte krawędzie."""
    v, f, k = [], [], len(pts)
    for x, y, z, nx, nz in pts:
        for a, b in ((-1, 0), (-1, 1 - r), (-(1 - r), 1), (1 - r, 1), (1, 1 - r), (1, 0)):
            v.append((x + nx * d * b, y + a * h / 2, z + nz * d * b))
    for i in range(k - 1):
        f += [(i * 6 + q, i * 6 + (q + 1) % 6, i * 6 + 6 + (q + 1) % 6, i * 6 + 6 + q) for q in range(6)]
    f += [tuple(range(6)), tuple(range(6 * k - 1, 6 * k - 7, -1))]
    return mk("strip", v, f, slot, 45)


def sweep(pts, r, slot, n=8, caps=True):
    """Pręt po otwartej łamanej (kierownica, ramki, wycieraczki)."""
    P, v, f = [Vector(p) for p in pts], [], []
    up = Vector((0, 1, 0)) if abs((P[1] - P[0]).normalized().y) < .8 else Vector((1, 0, 0))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        a = t.cross(up).normalized()
        b = a.cross(t)
        rr = r[i] if isinstance(r, (list, tuple)) else r
        v += [tuple(p + a * rr * math.cos(math.tau * j / n) + b * rr * math.sin(math.tau * j / n)) for j in range(n)]
    for i in range(len(P) - 1):
        f += [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for j in range(n)]
    if caps:
        f += [tuple(range(n)), tuple(range(len(v) - 1, len(v) - n - 1, -1))]
    return mk("sweep", v, f, slot, 60)


def slab(quad, th, slot, r=.008):
    """Płytka z czterech punktów górnej ściany (skrzydła, daszki, owiewki), sfazowana."""
    v = [tuple(p) for p in quad] + [(x, y - (th[i] if isinstance(th, (list, tuple)) else th), z) for i, (x, y, z) in enumerate(quad)]
    o = mk("slab", v, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], slot)
    if r > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments = r, 2
        baked(o)
        paint_uv(o.data, slot)
        shade(o, 40)
    return o


def pontoon(s, z, y, ri, rad, x0, x1, slot="paint", power=.80, a0=-14, a1=196, n=22, m=7, inner="trim", taper=None):
    """Błotnik nad kołem (oś w (z, y)): s = strona, rad(t) = promień zewnętrzny dla t 0 (przód) .. 1 (tył), od x0 do x1.
    power < 1 = kanciasty przekrój, 1 = ćwierćkole; taper(t) = o ile mniej wystaje na bok."""
    v, f, fi = [], [], []
    k = m + 3
    for i in range(n + 1):
        t = i / n
        a = math.radians(a0 + (a1 - a0) * t)
        ro, w = rad(t), (x1 - x0) - (taper(t) if taper else 0)
        sec = []
        for j in range(m + 1):
            b = math.pi / 2 * j / m
            sec.append((x0 + w * max(math.sin(b), 0) ** power, ri + (ro - ri) * max(math.cos(b), 0) ** power))
        sec += [(x0 + w - .012, ri - .004), (x0, ri - .001)]
        v += [(s * x, y + q * math.sin(a), z + q * math.cos(a)) for x, q in sec]
    for i in range(n):
        for j in range(k):
            q = (i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j)
            f.append(q)
    f += [tuple(range(k)), tuple(range(len(v) - 1, len(v) - k - 1, -1))]
    o = mk("pontoon", v, f, slot, 42)
    if inner:                                      # spód nadkola ciemny
        uv = o.data.uv_layers[0].data
        c = Vector(to_bl((0, y, z)))
        for p in o.data.polygons:
            d = p.center - c
            d.x = 0
            if p.normal.dot(d.normalized()) < -.5:
                for li in p.loop_indices:
                    uv[li].uv.x = (SLOTS.index(inner) + .5) / N
    return o


def grown(poly, d):
    """Wielokąt odsunięty na zewnątrz o d (dla uszczelek i ramek)."""
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    sg = 1 if area > 0 else -1
    out = []
    for i in range(n):
        (x0, y0), (x1, y1), (x2, y2) = poly[i - 1], poly[i], poly[(i + 1) % n]
        a, b = Vector((x1 - x0, y1 - y0)).normalized(), Vector((x2 - x1, y2 - y1)).normalized()
        m = Vector((a.y + b.y, -(a.x + b.x)))
        c = max(m.length_squared / 2, .5)
        out.append((x1 + sg * d * m.x / c, y1 + sg * d * m.y / c))
    return out


def rounded(poly, r, k=3):
    """Wielokąt z zaokrąglonymi narożnikami (r: jedna wartość albo lista dla kolejnych rogów)."""
    out, n = [], len(poly)
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        rr = r[i] if isinstance(r, (list, tuple)) else r
        a, b = p0 - p1, p2 - p1
        q = min(rr, a.length * .48, b.length * .48)
        if q < .002:
            out.append(tuple(p1))
            continue
        s, e = p1 + a.normalized() * q, p1 + b.normalized() * q
        for j in range(k + 1):
            t = j / k
            out.append(tuple(s * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + e * t * t))
    return out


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
        self.wz, self.r, self.tw, self.rims, self.wx = wheels, r * 1.06, tread * 1.08, rims, x
        self.b = self.c = None
        self.boot, self.badge = True, None
        self.arch_depth, self.sag = .3, None
        self.fw = None                             # inne przednie koła niż tylne: (promień, szerokość, x)
        self.tail = None                           # koniec pojazdu, gdy nadwozie `b` to tylko kabina (ciężarówki)
        self.flap = None                           # wlew paliwa: z (None = za tylnym kołem, 0 = brak)
        self.marker = True                         # boczny kierunkowskaz za przednim kołem (True albo wysokość)
        self.gap, self.lips = .034, True           # szczelina między oponą a błotnikiem, wywinięty rant nadkola
        self.room = None                           # wnętrze (tylko auta bez dachu)

    # -- nadwozie z kabiną
    def body(self, top, width, y0=.17, waist=.5, **kw):
        kw.setdefault("form", 1.0)
        kw.setdefault("bow", (.075, .105))
        kw.setdefault("dome", .016)
        self.b = Loft(top, y0, width, waist, wheels=self.wz, wr=self.r, **kw)
        self.b.cut_arches(self.wz, self.r + self.gap, self.arch_depth)
        self.b.smooth_ob.hide_render = True
        return self.b

    def cabin(self, top, width, belt, tum=.3, r=.08, slot="paint", **kw):
        kw.setdefault("end_r", .06)
        kw.setdefault("bow", (.05, .09))
        kw.setdefault("barrel", .014)
        kw.setdefault("crown", .026)
        self.c = Loft(top, belt - .12, width, belt, r=r, tum=tum, tuck=0, slot=slot, drop_top=False, **kw)
        self.c.smooth_ob = self.c.build(slot)
        self.c.smooth_ob.hide_render = True
        self.belt = belt
        self.roof = max(y for _, y in top)
        return self.c

    def _window(self, poly, axis, a, b, trim=.016, depth=.013, seal="seam", slot="glass"):
        """Okno: szyba wpuszczona w blachę (dno wnęki idzie za krzywizną kabiny), dookoła gumowa uszczelka."""
        self.c.pocket(poly, axis, a, b, depth, slot, seal)
        if trim:
            self.c.patch(grown(poly, trim), axis, a, b, seal, .0045, hole=poly)

    def side_windows(self, spans, lo=.035, m=.06, frame=True, r=.022, pillar="black"):
        """Szyby boczne: spans = [(z0, z1)] między słupkami; górna krawędź idzie za linią dachu."""
        c = self.c
        def yin(z, m):
            return min(c.y1(z - m), c.y1(z), c.y1(z + m)) - m * .9
        self.side_polys = []
        for a, b in spans:
            y = self.belt + lo
            pts = [(z, yin(z, m)) for z in sorted({a, b} | {a + (b - a) * i / 24 for i in range(25)})]
            up = [(z, t) for z, t in pts if t > y + .02]
            if len(up) < 2:
                continue
            thin = [up[0]]
            for i in range(1, len(up) - 1):   # tylko załamania
                (z0, t0), (z1, t1), (z2, t2) = thin[-1], up[i], up[i + 1]
                if abs((t1 - t0) / (z1 - z0) - (t2 - t1) / (z2 - z1)) > .06:
                    thin.append(up[i])
            thin.append(up[-1])
            poly = [(z + c.shift(z), t) for z, t in [(up[0][0], y), (up[-1][0], y)] + thin[::-1]]
            poly = rounded(poly, r)
            self.side_polys.append(poly)
        if pillar:                            # ciemne słupki między szybami
            for p, q in zip(self.side_polys, self.side_polys[1:]):
                a, b = max(z for z, _ in p), min(z for z, _ in q)
                if 0 < b - a < .16:
                    y0 = self.belt + lo - .004
                    top = lambda w, z: max(t for u, t in w if abs(u - z) < r + .006)
                    ya, yb = top(p, a) + .012, top(q, b) + .012
                    c.side([(a - .02, y0), (b + .02, y0), (b + .02, yb), (a - .02, ya)], pillar, .0045)
        for poly in self.side_polys:
            for s in (1, -1):
                self._window(poly, "x", s * .2, s * 1.2)

    def screens(self, front=True, rear=True, lo=.03, m=.065, top=None, mid=0.0, split=False, r=.035):
        c = self.c
        for sgn, on in ((1, front), (-1, rear)):
            if not on:
                continue
            y0, y1 = self.belt + lo, (top or self.roof - .05)
            w = lerp_poly(c.width, c.z1 if sgn > 0 else c.z0)
            xa, xb = w - m, w - c.tum * (y1 - self.belt) - m
            poly = rounded([(-xa, y0), (xa, y0), (xb, y1), (-xb, y1)], r)
            self._window(poly, "z", mid, sgn * 3, .020)
            self._on_glass(sgn, mid, y0, y1, w - m)
            if split:
                c.patch(rect(-.012, y0, .012, y1), "z", mid, sgn * 3, "trim", .010, True)

    def _on_glass(self, sgn, mid, y0, y1, w):
        """Na szybie: lusterko i wycieraczki / linie ogrzewania (wnętrza celowo nie udajemy)."""
        h = y1 - y0
        def at(x, y, d):                      # punkt na gładkiej szybie, odsunięty o d
            if not hasattr(self, "_ctree"):
                me = self.c.ref().data
                self._ctree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices[:] for p in me.polygons])
            co, n, _, _ = self._ctree.ray_cast(to_bl((x, y, sgn * 4)), to_bl((0, 0, -sgn)))
            return None if co is None else (co.x + n.x * d, co.z + n.z * d, -co.y - n.y * d)
        if sgn > 0:
            for x in (-.40, .02):             # wycieraczki: ramię z przegubem i pióro
                k = [at(x + t, y0 + .012 + .045 * t / .36, .012) for t in (0, .09, .18, .27, .36)]
                if None not in k:
                    sweep(k, .0065, "trim", 5)
                    a = at(x + .06, y0 - .018, .010)
                    if a:
                        sweep([a, at(x + .10, y0 + .010, .024), k[2]], .0055, "trim", 5)
                        cyl(a, .015, .018, "y", "trim", 8)
        else:
            for i in range(4):
                y = y0 + h * (.35 + .15 * i)
                self.c.patch(rect(-w * .7, y, w * .7, y + .0035), "z", mid, sgn * 3, "rust", -.004)

    def glass_z(self, x, y, sgn=-1):
        """z szyby (gładkiej kabiny) w punkcie (x, y) od przodu albo od tyłu."""
        me = self.c.ref().data
        t = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices[:] for p in me.polygons])
        co, _, _, _ = t.ray_cast(to_bl((x, y, sgn * 4)), to_bl((0, 0, -sgn)))
        return -co.y

    def top(self, x, z, loft=None):
        """Wysokość gładkiej blachy (domyślnie nadwozia) w punkcie (x, z) widzianym z góry."""
        l = loft or self.b
        if not hasattr(l, "tree"):
            me = l.ref().data
            l.tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices[:] for p in me.polygons])
        co, _, _, _ = l.tree.ray_cast(to_bl((x, 4, z)), to_bl((0, -1, 0)))
        return co.z if co else l.y1(z)

    def eye(self, x, y, r, out=0.0, slot="lens", ring="chrome", sgn=1, mirror=True, bulge=.36):
        """Okrągła lampa: głęboki pierścień, odbłyśnik i wypukły klosz, dosunięta do blachy (out = o ile wystaje)."""
        z = self.surf(x, y, sgn)[0] + sgn * out
        for s in ((1, -1) if mirror else (1,)):
            o = lathe([(-.030, r * 1.02), (.016, r * 1.20), (.030, r * 1.14), (.026, r * .98), (.004, r * .84)], ring, 24, 45, True)
            o.data.transform(Matrix.Rotation(-math.pi / 2 * sgn, 4, "Z"))
            move(o, (s * x, y, z))
            cyl((s * x, y, z + sgn * .008), r, .006, "z", "head" if slot == "lens" else slot, 22)
            dome((s * x, y, z + sgn * .010), r * .95, r * bulge, sgn, slot, 20, 4)

    def splitter(self, y, out=.045, w=.64, back=.26, th=.018, slot="trim"):
        """Dokładka pod zderzakiem: obrys idzie za łukiem nosa."""
        P, z1 = [], self.b.z1
        for i in range(17):
            x = -w + 2 * w * i / 16
            z = self.surf(x, y + th + .035)[0]
            P.append((x, (z if z is not None else z1 - .22) + out))
        for i in (0, 16):                            # końce miękko cofnięte
            P[i] = (P[i][0], min(P[i][1], P[1 if i == 0 else 15][1] - .05))
        o = prism(P + [(w, z1 - back), (-w, z1 - back)], "y", y, y + th, slot)
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method = .005, 2, "ANGLE"
        baked(o)
        paint_uv(o.data, slot)
        shade(o, 40)
        return o

    def surf(self, x, y, sgn=1):
        """Punkt i normalna gładkiej karoserii widziane z przodu (sgn=1) albo z tyłu."""
        if not hasattr(self, "_tree"):
            me = self.b.ref().data
            self._tree = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices[:] for p in me.polygons])
        co, n, _, _ = self._tree.ray_cast(to_bl((x, y, sgn * 4)), to_bl((0, 0, -sgn)))
        return (-co.y, -n.y * sgn) if co else (None, 0)

    def flank(self, z, y, s=1):
        """x gładkiej karoserii w punkcie (z, y) widzianym z boku (None = obok auta)."""
        self.surf(0, .5)
        co, _, _, _ = self._tree.ray_cast(to_bl((s * 4, y, z)), to_bl((-s, 0, 0)))
        return None if co is None else co.x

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
        R, y_ = self.r + self.gap, min(p[1] for p in poly) - .3
        back = min(max(back, self.wz[1] + math.sqrt(max(R * R - y_ * y_, 0)) + .012), min(zs) - .02)      # nie przebij się do nadkola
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
                cy = (lo + hi) / 2
                o = lathe([(0, r_ * .62), (z - back - .004, r_ * .98), (z - back, r_ * 1.07), (z - back - .004, r_ * 1.12), (0, r_ * .9)], "chrome", 18, 40, True)
                o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
                move(o, (m * x, cy, back))
                dome((m * x, cy, back + (z - back) * .35), r_ * .74, r_ * .50, 1, "lens")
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

    def recess(self, poly, depth=.045, slot="black", ring="chrome", rr=.008, sgn=1, mirror=False, floor=None):
        """Prawdziwa wnęka w przodzie (sgn=1) albo tyle: wycięta w blasze, z ramką po krawędzi. Zwraca z dna."""
        edge = []
        for (ax, ay), (bx, by) in zip(poly, poly[1:] + poly[:1]):
            k = max(1, round(math.hypot(bx - ax, by - ay) / .04))
            edge += [(ax + (bx - ax) * i / k, ay + (by - ay) * i / k) for i in range(k)]
        zs = [self.surf(x, y, sgn)[0] for x, y in edge]
        ok = [z for z in zs if z is not None]
        lim = min(ok) if sgn > 0 else max(ok)
        zs = [z if z is not None else lim for z in zs]
        back = lim - sgn * depth
        for m in ((1, -1) if mirror else (1,)):
            c = prism([(m * x, y) for x, y in poly], "z", back, (self.b.z1 if sgn > 0 else self.b.z0) + sgn * .4, slot)
            boolean(self.b.ob, c, "DIFFERENCE")
            drop(c)
            if ring:
                tube([(m * x, y, z + sgn * .001) for (x, y), z in zip(edge, zs)], rr, ring)
        return back

    def bars(self, x0, x1, ys, slot="chrome", h=.012, inset=.012, d=.014, sgn=1):
        """Poziome listwy grilla idące za wygięciem nosa, schowane o `inset` w głąb wnęki."""
        for y in ys:
            pts = []
            for i in range(9):
                x = x0 + (x1 - x0) * i / 8
                z = self.surf(x, y, sgn)[0]
                if z is not None:
                    pts.append((x, y, z - sgn * inset, 0, sgn))
            if len(pts) > 1:
                strip(pts, h, d, slot)

    def slats(self, xs, y0, y1, slot="chrome", w=.012, inset=.010, d=.014, sgn=1):
        """Pionowe żebra grilla."""
        for x in xs:
            z0, z1 = self.surf(x, y0 + .01, sgn)[0], self.surf(x, y1 - .01, sgn)[0]
            if z0 is None or z1 is None:
                continue
            z0, z1 = z0 - sgn * inset, z1 - sgn * inset
            v = [(x + a * w / 2, y, z + sgn * d * b) for y, z in ((y0, z0), (y1, z1)) for a, b in ((-1, 0), (-1, .7), (-.6, 1), (.6, 1), (1, .7), (1, 0))]
            mk("slat", v, [(q, (q + 1) % 6, 6 + (q + 1) % 6, 6 + q) for q in range(6)] + [tuple(range(6)), tuple(range(11, 5, -1))], slot, 40)

    def taillamp(self, poly, d=0, deep=.17, parts=None, ring="trim", r=.02):
        """Tylna lampa: wnęka z ciemnym dnem, w środku klosze stopu, kierunkowskazu i cofania, na wierzchu przezroczysta osłona."""
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        x0, y0, y1 = min(xs), min(ys), max(ys)
        x1 = min(max(xs), self.b.x(self.b.z0 + .05, (y0 + y1) / 2) + .3)
        z, w, h = self.b.z0, x1 - x0, y1 - y0
        poly = rounded(poly, r)
        for m in (1, -1):                        # wnęka 3 cm w głąb blachy, także za rogiem auta
            self.b.pocket([(m * a, b) for a, b in poly], "z", z - .4, z + deep, .030, "black", "trim")
        tall = h > w * .9 if max(xs) < .74 else h > (.74 - x0) * .9
        parts = parts or ([(.50, 1, "hot"), (.25, .50, "amber"), (0, .25, "white")] if tall else [(0, .20, "white"), (.20, .40, "amber"), (.40, 1, "hot")])
        g = .009
        wide = min(max(xs), self.b.x(self.b.z0 + .045, (y0 + y1) / 2)) - x0
        for a, b, sl in parts:
            lo, hi = a if a > 0 else -.3, b if b < 1 else 1.3        # skrajne klosze tnie dopiero obrys lampy
            seg = rect(x0 - .05, y0 + h * lo + g * .7, x1 + .05, y0 + h * hi - g * .7) if tall else rect(x0 + wide * lo + g * .7, y0 - .05, x1 + .05 if b >= 1 else x0 + wide * b - g * .7, y1 + .05)
            c = prism(seg, "z", z - .5, z + deep + .1)
            o = [self.b.patch([(m * p, q) for p, q in grown(poly, -g)], "z", z + deep - .010, z - .4, sl, -.010, True) for m in (1, -1)]
            for k, ob in enumerate(o):
                cc = c if k == 0 else prism([(-p, q) for p, q in seg], "z", z - .5, z + deep + .1)
                before = len(ob.data.polygons)
                boolean(ob, cc, "INTERSECT")
                if not ob.data.polygons:
                    print("PUSTY KLOSZ", sl, k, before, [tuple(round(q, 3) for q in p) for p in seg])
                    drop(cc)
                    drop(ob)
                    continue
                uv = ob.data.uv_layers[0].data
                uv.foreach_set("uv", [(SLOTS.index(sl) + .5) / N, .5] * len(uv))
                shade(ob, 32)
                drop(cc)
        if ring:
            for m in (1, -1):
                self.b.patch([(m * a, b) for a, b in grown(poly, .007)], "z", z + deep + .006, z - .4, ring, .003, hole=[(m * a, b) for a, b in poly])

    def boot_lid(self, x=.496, y0=.42, gap=None, zf=-1.05, w=.004):
        """Klapa: boczne szczeliny z tyłu (z przerwą na lampy) i obrys na wierzchu."""
        b = self.b
        top = b.y1(b.z0 + .10)
        for a, c in (((y0, gap[0]), (gap[1], top + .1)) if gap else ((y0, top + .1),)):
            if c - a > .01:
                for m in (1, -1):
                    b.patch(rect(min(m * (x - w), m * (x + w)), a, max(m * (x - w), m * (x + w)), c), "z", b.z0 + .12, b.z0 - .4, "seam", .0028)
        if zf:
            out = rounded([(-x - w, b.z0 - .3), (x + w, b.z0 - .3), (x + w, zf), (-x - w, zf)], [0, 0, .05, .05])
            inn = rounded([(-x + w, b.z0 - .4), (x - w, b.z0 - .4), (x - w, zf - 2 * w), (-x + w, zf - 2 * w)], [0, 0, .045, .045])
            b.patch(out, "y", top - .12, 2, "seam", .0028, hole=inn)

    def doors(self, spans, y0=.27, y1=None, r=.05, lean=.0, handles=True, slot="paint", cup="paint_dark", hy=.088, w=.0042, d=.0028):
        """Drzwi: zamknięty obrys szczeliny z zaokrąglonym dołem i klamka w miseczce (przy tylnej krawędzi)."""
        b = self.b
        if b.slot != "paint" and slot == "paint":
            slot, cup = b.slot, "trim"
        y1 = y1 or self.belt + .02
        top_r = max(.004, w * 2.2)
        for za, zb in spans:
            poly = rounded([(za, y0), (zb, y0), (zb + lean, y1), (za + lean, y1)], [r, r, top_r, top_r])
            b.side(grown(poly, w), "seam", d, hole=grown(poly, -w))
            if not handles:
                continue
            zh, yh = za + lean * .8 + .115, self.belt - hy
            b.side([(zh + .062 * math.cos(a), yh + .021 * math.sin(a)) for a in [math.tau * i / 16 for i in range(16)]], cup, d + .0002)
            for s in (1, -1):
                pts = []
                for t, o in ((-1, .000), (-.86, .013), (-.5, .019), (0, .020), (.5, .019), (.86, .013), (1, .000)):
                    z = zh + t * .058
                    pts.append((s * (b.x(z, yh) + o), yh + .002, z, s, 0))
                strip(pts, .017, .011, slot)

    def arch_lips(self, slot=None, r=.0085):
        """Wywinięty rant blachy nad kołem."""
        b, R = self.b, self.r + self.gap
        for z in self.wz:
            for s in (1, -1):
                pts = []
                for i in range(31):
                    a = math.pi * (i / 30 * 1.36 - .18)
                    zz, y = z + R * math.cos(a), .3 + R * math.sin(a)
                    x = self.flank(zz, y, s)
                    if x is not None and s * x > self.b.x(z, .3) - .16:
                        pts.append((x - s * .002, y, zz))
                if len(pts) > 3:
                    sweep(pts, r, slot or b.slot, 6)

    def interior(self, seat="interior", dash="trim", rear=True, wheel="black", rows=None, bench=False):
        """Wnętrze widoczne przez szyby: deska z zegarami, kierownica, fotele z zagłówkami, tylna kanapa."""
        if not self.room:
            return
        za, zb = self.room
        w, y, f = self.room_w, self.belt, self.floor
        rbox((0, y - .035, zb - .07), (2 * w - .01, .13, .26), dash, .035, (-6, 0, 0))
        rbox((0, y - .13, zb - .10), (2 * w - .04, .14, .18), dash, .03)
        rbox((.28, y + .045, zb - .13), (.26, .055, .13), dash, .024, (-12, 0, 0))              # daszek zegarów
        rbox((.28, y + .030, zb - .200), (.21, .045, .012), "grey", .006, (-22, 0, 0), seg=1)
        for x in (.225, .335):
            cyl((x, y + .032, zb - .207), .017, .010, "z", "white", 10)
        rbox((0, y - .055, zb - .205), (.15, .085, .02), "black", .008, seg=1)                   # radio
        rbox((0, y - .040, zb - .216), (.10, .022, .006), "beacon_blue", .002, seg=1)
        sx, sy, sz = .28, y - .005, zb - .285                                                    # kierownica
        T = lambda a, b, c: (sx + a, sy + b * math.cos(.42) + c * math.sin(.42), sz + c * math.cos(.42) - b * math.sin(.42) * -1)
        tube([T(.115 * math.cos(math.tau * i / 20), .115 * math.sin(math.tau * i / 20), 0) for i in range(20)], .0105, wheel, 7)
        for a in (.0, math.pi, -math.pi / 2):
            sweep([T(.02 * math.cos(a), .02 * math.sin(a), .006), T(.108 * math.cos(a), .108 * math.sin(a), 0)], .0085, wheel, 6)
        cyl(T(0, 0, .004), .030, .022, "z", wheel, 12)
        sweep([T(0, 0, .02), (sx, sy - .06, zb - .13)], .018, wheel, 8)
        def seat_at(x, z, ww, back=True, head=True):
            rbox((x, f + .115, z), (ww, .13, .34), seat, .045, (-4, 0, 0), seg=3)
            rbox((x, f + .295, z - .175), (ww * .96, .40, .105), seat, .045, (-13, 0, 0), seg=3)
            for m in (-1, 1):                                                                     # boczki
                rbox((x + m * ww * .43, f + .165, z + .01), (.055, .085, .30), seat, .026, (-4, 0, 0))
                rbox((x + m * ww * .42, f + .29, z - .150), (.055, .30, .085), seat, .026, (-13, 0, 0))
            if head:
                rbox((x, f + .560, z - .232), (ww * .52, .105, .070), seat, .032, (-10, 0, 0), seg=3)
                for m in (-1, 1):
                    cyl((x + m * ww * .14, f + .50, z - .222), .007, .06, "y", "chrome", 6)
        front = zb - .47
        self.seat = (sx, f, front)
        if bench:
            seat_at(0, front, 2 * w - .08, head=False)
        else:
            for x in (sx, -sx):
                seat_at(x, front, .37)
            rbox((0, f + .09, front + .02), (.12, .12, .52), dash, .03)                            # tunel z lewarkiem
            sweep([(0, f + .14, front + .16), (0, f + .24, front + .13)], .009, "chrome", 6)
            dome((0, f + .235, front + .13), .022, .022, 1, "black", 10, 3)
            cyl((0, f + .245, front + .13), .021, .03, "y", "black", 10)
        if rows is None:
            z = za + .24
            while z < front - .34 and self.c.y1(z - .27) < f + .64:      # zagłówki muszą się zmieścić pod tylną szybą
                z += .02
            rows = [z] if rear and front - z > .30 else []
        for z in rows:
            seat_at(0, z, 2 * w - .10, head=False)
            for m in (-1, 1):
                rbox((m * w * .52, f + .535, z - .225), (.17, .08, .060), seat, .028, (-10, 0, 0))
        if rows and min(rows) - .24 - za > .05:                                                   # półka za kanapą
            zz = min(rows) - .23
            rbox((0, y - .015, (za + zz) / 2), (2 * w - .01, .03, zz - za), dash, .008, seg=1)
        if self.c:
            rbox((0, self.roof - .085, self.c.z1 - (self.c.z1 - self.c.z0) * .40), (.17, .048, .022), "black", .012)   # lusterko

    def fog(self, x, y, r=.034, out=None):
        """Halogen w zderzaku."""
        z = self.surf(x, y)[0] + (.024 if out is None else out)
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
            self.b.side(circle(z, .3, self.r + self.gap + w, 26), slot, d, True, .45)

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

    def hood_lines(self, z0, z1, w0=.5, w1=.44, slot="seam", y=.56):
        """Obrys maski: szczelina przy podszybiu i dwie boczne, zbieżne do nosa."""
        t = .0042
        poly = rounded([(-w0, z0), (w0, z0), (w1, z1 + .3), (-w1, z1 + .3)], [.05, .05, 0, 0])
        inner = rounded([(-w0 + t * 2, z0 + t * 2), (w0 - t * 2, z0 + t * 2), (w1 - t * 2, z1 + .4), (-w1 + t * 2, z1 + .4)], [.045, .045, 0, 0])
        self.b.patch(poly, "y", y, 2, slot, .0028, hole=inner)

    def wing_mirrors(self, z, y=None, slot="paint"):
        """Lusterka: opływowa obudowa na nóżce, szkło w ramce i pasek kierunkowskazu."""
        y = y or self.belt + .075
        for s in (1, -1):
            x = (self.c or self.b).x(z, y - .03) - .01
            sweep([(s * x, y - .040, z + .005), (s * (x + .045), y - .036, z + .004), (s * (x + .075), y - .015, z)], [.020, .016, .014], "trim", 8)
            o = rbox((0, 0, 0), (.125, .088, .078), slot, .034, seg=4, taper=(.92, .80))
            for v in o.data.vertices:                 # przód zaokrąglony jak kropla
                if v.co.y < 0:
                    v.co.y *= 1 + .5 * (1 - min(1, abs(v.co.x) / .062) ** 2) * (1 - min(1, abs(v.co.z) / .044) ** 2)
            move(o, (s * (x + .095), y + .012, z), (0, -9 * s, 0))
            rbox((s * (x + .095 + .005), y + .012, z - .0345), (.090, .056, .010), "chrome", .004, (0, -9 * s, 0), seg=1)
            rbox((s * (x + .130), y + .004, z + .036), (.050, .009, .012), "amber", .004, (0, 32 * s, 0), seg=1)

    def fin(self, z, slot="paint"):
        """Antena-płetwa na dachu."""
        y = self.c.y1(z) + self.c.crown
        v = [(-.020, y - .004, z + .075), (.020, y - .004, z + .075), (.024, y - .004, z - .070), (-.024, y - .004, z - .070), (0, y + .038, z - .058), (0, y + .032, z - .072)]
        mk("fin", v, [(0, 1, 2, 3), (0, 4, 1), (1, 4, 5, 2), (3, 5, 4, 0), (2, 5, 3)], slot, 60)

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

    def plates(self, yf=.3, yr=.42, label="", f=True, rear_z=None):
        """Tablice w ramkach, dosunięte do blachy; rear_z = o tyle głębiej (we wnęce)."""
        z1, z0 = self.surf(0, yf, 1)[0] or self.b.z1, self.surf(0, yr, -1)[0] or self.b.z0
        z0 += rear_z or 0
        for on, y, z, sg, way in ((f, yf, z1, 1, "+z"), (True, yr, z0, -1, "-z")):
            if not on:
                continue
            rbox((0, y, z + sg * .006), (.300, .088, .012), "trim", .005, seg=1)
            rbox((0, y, z + sg * .011), (.280, .072, .010), "white", .004, seg=1)
            if label:
                text(label, (0, y, z + sg * .0175), .22, "black", way, max_h=.045)
            for m in (1, -1):
                cyl((m * .125, y, z + sg * .017), .005, .004, "z", "chrome", 6)

    def grille(self, x, y0, y1, bars=3, bar="chrome", back="black", d=.01, vertical=False):
        self.front(rect(-x, y0, x, y1), back, d, False, .3, False)
        for i in range(bars):
            if vertical:
                cx = -x + 2 * x * (i + .5) / bars
                self.front(rect(cx - .008, y0 + .01, cx + .008, y1 - .01), bar, d + .008, True, .2, False)
            else:
                cy = y0 + (y1 - y0) * (i + .5) / bars
                self.front(rect(-x + .01, cy - .007, x - .01, cy + .007), bar, d + .008, True, .2, False)

    def exhaust(self, xs, y=.2, r=.03, slot="chrome", out=.022, wide=1.0, notch=True):
        """Końcówki wydechu: rura z wywiniętym rantem i czarnym środkiem; wide > 1 = owalna."""
        for x in xs:
            z = self.surf(x, max(y, self.b.y0(self.b.z0 + .10) + .04), -1)[0] or self.b.z0
            if notch:                              # wycięcie w zderzaku, w którym siedzi rura
                c = prism([(x + a * wide, b) for a, b in circle(0, y, r * 1.38, 16)], "z", z - .3, z + .11, "trim")
                boolean(self.b.ob, c, "DIFFERENCE")
                drop(c)
            o = lathe([(-.10, r * .86), (out - .012, r * .92), (out - .003, r * 1.08), (out, r * 1.02), (out - .004, r * .86), (-.03, r * .80), (-.03, .003), (-.10, .003)], slot, 16, 40)
            d = lathe([(-.028, r * .82), (-.026, .003)], "black", 16)
            for q in (o, d):
                q.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))       # oś x -> tył auta
                q.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
                q.data.transform(Matrix.Diagonal((wide, 1, 1, 1)))
                move(q, (x, y, z))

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

    def side_text(self, s, z, y, width, slot, h, loft=None, d=.0045):
        """Napis na boku: litery przylegają do krzywizny blachy."""
        l = loft or self.b
        self.top(0, 0, l)
        for sg, way in ((1, "+x"), (-1, "-x")):
            o = text(s, (sg * 2, y, z), width, slot, way, max_h=h)
            for v in o.data.vertices:
                co, _, _, _ = l.tree.ray_cast(Vector((sg * 4, v.co.y, v.co.z)), Vector((-sg, 0, 0)))
                v.co.x = (co.x if co else sg * l.x(z, y)) + sg * d

    def end_text(self, s, x, y, width, slot, h, sgn=-1, loft=None, d=.0045):
        """Napis z tyłu (sgn=-1) albo z przodu, przylegający do blachy."""
        l = loft or self.b
        self.top(0, 0, l)
        o = text(s, (x, y, sgn * 3), width, slot, "+z" if sgn > 0 else "-z", max_h=h)
        for v in o.data.vertices:
            co, _, _, _ = l.tree.ray_cast(Vector((v.co.x, -sgn * 4, v.co.z)), Vector((0, sgn, 0)))
            v.co.y = (co.y if co else -sgn * l.z1) - sgn * d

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
        if self.flap is None:
            self.flap = zb - r - .04
        if self.flap and belt - top > .08:
            y = (belt + top) / 2
            for g, sl, d in ((.042, "seam", .0035), (.036, paint, .006)):
                b.patch([(self.flap + px * g, y + py * g) for px, py in ((-1, -.7), (-.7, -1), (.7, -1), (1, -.7), (1, .7), (.7, 1), (-.7, 1), (-1, .7))],
                        "x", -.2, -1.2, sl, d)
        z = zf - r * 1.12
        if self.marker:
            y = self.marker if self.marker is not True else .612
            b.side(rounded(rect(z - .032, y - .012, z + .032, y + .012), .010), "amber", .008, True, .4)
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
        a, c = (b.z0 if self.tail is None else self.tail) + .06, zb + r + .5
        cyl((-.3, y - .005, (a + c) / 2), .025, c - a, "z", "rust", 7)
        rbox((-.3, y, zb + r + .25), (.2, .08, .32), "grey", .03, seg=1)
        rbox((.05, y, zf - .05), (.44, .07, .4), "trim", .02, seg=1)

    def done(self, name):
        self.details()
        if self.lips:
            self.arch_lips()
        for l in (self.b, self.c):
            if l:
                l.finish()
        if self.sag:                               # zmęczone zawieszenie: nadwozie przechylone, koła stoją prosto
            a, r = (math.radians(q) for q in self.sag)
            for o in COL.objects:
                o.data.transform(Matrix.Translation((0, 0, .3)) @ Matrix.Rotation(a, 4, "X") @ Matrix.Rotation(r, 4, "Y") @ Matrix.Translation((0, 0, -.3)))
        body = join([o for o in COL.objects if o.type == "MESH"], "body")
        obs = [body]
        w = self.wx or min(self.b.x(z, .3 + self.r * .7) for z in self.wz) - self.tw / 2 - .034
        for z, fb in ((self.wz[1], "front"), (self.wz[0], "back")):
            for s, lr in ((1, "left"), (-1, "right")):
                r, tw, x = self.fw if self.fw and fb == "front" else (self.r, self.tw, w)
                obs.append(wheel("wheel-%s-%s" % (fb, lr), (s * x, r, z), r, tw, self.rims, s))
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
