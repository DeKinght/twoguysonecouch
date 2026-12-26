"""Klocki złomowiska (missions_port.zlomowisko): wraki z prawdziwych aut z ulicy (assets/models/npc_cars), żuraw na gąsienicach z magnesem,
tron szefa z opon, organy z klaksonów, robot z części, Bardzo Zły Pies i góry złomu."""
import json
import math
import os
import random
import struct
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from club import boxer
from grave import slab
from haunt import dirz, hexa_
from hoard import shift
from micro import hexa
from stapl import body, frame

TAU = math.tau
SLOTS = ["paint", "paint_dark", "glass", "trim", "chrome", "rubber", "head", "tail", "amber", "white", "black", "interior", "beacon_blue", "beacon_red", "yellow", "red", "rust", "wood", "orange", "sausage",
         "rim", "green", "blue", "cream", "seam", "primer", "lens", "mustard", "grey", "trash", "tape", "hot", "sil", "rotor", "bun", "DEL"]          # kolejność z tools/blender/npc_cars.py
MAT = {"glass": "bl_czarna", "trim": "bl_czarna", "chrome": "stal", "rubber": "guma", "head": "bl_biala", "tail": "bl_czerwona", "amber": "pomarancz", "white": "bl_biala", "black": "bl_czarna", "interior": "tk_braz", "beacon_blue": "bl_niebieska",
       "beacon_red": "bl_czerwona", "yellow": "zolty", "red": "bl_czerwona", "rust": "rdza", "wood": "drewno_jasne", "orange": "pomarancz", "sausage": "tk_bordo", "rim": "stal", "green": "tk_zielen", "blue": "bl_niebieska", "cream": "bl_biala",
       "seam": "czarny", "primer": "tk_szary", "lens": "papier", "mustard": "zolty", "grey": "tk_szary", "trash": "bl_czarna", "tape": "stal", "hot": "bl_czerwona", "sil": "bl_czarna", "rotor": "stal", "bun": "tk_musztarda"}


# --- wraki ----------------------------------------------------------------------------------------------------

def car_mesh(name, wheels=True):
    """Auto z ulicy: wierzchołki, trójkąty, materiał każdego trójkąta; koła osobno jako lista takich trójek."""
    raw = open(f"assets/models/npc_cars/{name}.glb", "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; doc = json.loads(raw[20:20 + n]); blob = raw[28 + n:]
    def arr(i):
        a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]; c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]; return np.frombuffer(blob, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
    out = []
    for nd in doc["nodes"]:
        if "mesh" in nd:
            m = doc["meshes"][nd["mesh"]]["primitives"][0]; P = arr(m["attributes"]["POSITION"]).astype(float) + np.array(nd.get("translation", (0, 0, 0))); I = arr(m["indices"]).reshape(-1, 3).astype(int); s = np.clip((arr(m["attributes"]["TEXCOORD_0"])[:, 0] * len(SLOTS)).astype(int), 0, len(SLOTS) - 1)[I[:, 0]]; k = s != len(SLOTS) - 1; out.append((P, I[k], s[k]))
    return out[0], out[1:] if wheels else []


def _thin(job):
    """Mniej trójkątów (osobny proces, bo bpy nie lubi się z resztą): -> wierzchołki, trójkąty, materiały."""
    import bpy
    P, I, s, goal = job; me = bpy.data.meshes.new("a"); me.from_pydata(P.tolist(), [], I.tolist()); [me.materials.append(bpy.data.materials.new(str(i))) for i in range(len(SLOTS))]; me.polygons.foreach_set("material_index", s.astype("i4")); ob = bpy.data.objects.new("a", me); bpy.context.collection.objects.link(ob)
    w = ob.modifiers.new("w", "WELD"); w.merge_threshold = .0012; d = ob.modifiers.new("d", "DECIMATE"); d.ratio = min(1, goal / len(I)); d.delimit = {"MATERIAL"}
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); ev.calc_loop_triangles(); return np.array([v.co for v in ev.vertices]), np.array([t.vertices[:] for t in ev.loop_triangles]), np.array([t.material_index for t in ev.loop_triangles])


def wobble(P, seed, f=2.4):
    """Gładki szum -1..1 w przestrzeni, trzy składowe."""
    r = np.random.default_rng(seed); out = np.zeros((len(P), 3))
    for i in range(6):
        d = r.normal(size=(3, 3)); d *= f * (1 + i * .35) / np.linalg.norm(d, axis=1, keepdims=True); out += np.sin(P @ d.T + r.uniform(0, TAU, 3)) / (1 + i * .35)
    return out / 2.6


def wreck(g, car, paint, seed=1, flat=True, goal=8200):
    """Wrak: flat = naleśnik po prasie (wys. ok. .60, do układania w stosy), inaczej auto na cegłach: bez kół, z uchyloną maską i wgniecionym dachem. Środek na ziemi, przód +Z."""
    from multiprocessing import get_context
    (P, I, s), wheels = car_mesh(car); r = random.Random(seed); parts = [(P, I, s, False)]; top = P[:, 1].max()
    for k, (Q, J, t) in enumerate(wheels):
        c = Q.mean(0)
        if flat and r.random() < .72:                                       # koło wypchnięte na bok i położone
            a = r.uniform(.5, 1.1) * math.copysign(1, c[0]); D = Q - c; Q = np.stack([D[:, 0] * math.cos(a) - D[:, 1] * math.sin(a), D[:, 0] * math.sin(a) + D[:, 1] * math.cos(a), D[:, 2]], 1) + c + np.array([math.copysign(.05, c[0]), .02, r.uniform(-.05, .05)]); parts.append((Q, J, t, True))
    n = 0; A, B, C = [], [], []
    for Q, J, t, _ in parts:
        A.append(Q); B.append(J + n); C.append(t); n += len(Q)
    with get_context("spawn").Pool(1) as pool:
        P, I, s = pool.apply(_thin, ((np.concatenate(A), np.concatenate(B), np.concatenate(C), goal),))
    raw = P.copy(); W, w2 = wobble(P, seed), wobble(P, seed + 50, 6.5); L = np.abs(P[:, 2]).max(); mid = .60 * top; x, y, z = P.T.copy()
    up = np.clip((y - mid) / (top - mid), 0, 1)
    if flat:
        y = np.where(y < mid, (y - .10) * .40 / (mid - .10), .40 + up * .155); y = np.maximum(y, -.01) + up * (.045 * W[:, 1] - .03 * np.cos(x * 2.2) + .022 * w2[:, 1]) + (1 - up) * .018 * w2[:, 1]
        x = x * (1.05 - .10 * up) + .05 * W[:, 0] + .018 * w2[:, 0]; z = z * .97 + .05 * W[:, 2] * np.abs(z) / L + .020 * w2[:, 2]; e = np.clip((np.abs(z) - .62 * L) / (.38 * L), 0, 1); y += e * (.040 * np.sin(z * 26 + 3 * x) + .02 * np.sin(x * 17)); y = np.clip(y, .0, .60)
    else:
        y = y - .02 - .10 * up ** 2 * np.exp(-((x - .1) / .45) ** 2 - ((z + .1) / .5) ** 2) * 2.0 + .012 * w2[:, 1]; x = x + .020 * W[:, 0] + .010 * w2[:, 0]; e = np.clip((z - .70 * L) / (.3 * L), 0, 1) * np.clip(1 - (x + .1) / .5, 0, 1); z = z - e * .16; y += e * .05 * np.sin(z * 24)
    P = np.stack([x, y, z], 1); N = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); ln = np.linalg.norm(N, axis=1); keep = ln > 1e-9; I, s, N, ln = I[keep], s[keep], N[keep], ln[keep]; U = N / ln[:, None]
    around = [[] for _ in P]; [around[v].append(f) for f, t in enumerate(I) for v in t]; M = raw[I].mean(1); rust = wobble(M, seed + 9, 3.6)[:, 0] + .35 * wobble(M, seed + 11, 11.0)[:, 1] + .25 * (M[:, 1] < .45)
    for f, t in enumerate(I):
        name = SLOTS[s[f]]; slot = paint if name.startswith("paint") else MAT.get(name, "tk_szary")
        if rust[f] > (.52 if name.startswith("paint") else .72) and slot not in ("guma", "bl_czarna", "czarny"):
            slot = "rdza"
        ns = [];
        for v in t:
            q = [o for o in around[v] if U[o] @ U[f] > .72]; m = (N[q]).sum(0); ns.append(m / max(np.linalg.norm(m), 1e-9))
        g.poly([P[v] for v in t], "@" + slot, U[f], normals=ns)
    if not flat:                                                           # cegły pod progami
        for a in (-.52, .52):
            for c in (-.82, .82):
                for i in range(2):
                    hexa(g, a - .13, a + .13, i * .095, i * .095 + .09, c - .07 + .01 * i, c + .07 + .01 * i, "@bl_czerwona" if i else "@tk_szary", .008)


# --- drobnica -------------------------------------------------------------------------------------------------

def cog(g, P, r=.18, slot="stal", t=.05, n=11):
    Z = dirz(P); R = []
    for c in (0, t):
        R.append([P(q * math.cos(a), q * math.sin(a), c) for a, q in ((TAU * (i + o) / n, r * k) for i in range(n) for o, k in ((-.30, .80), (-.20, 1.0), (.20, 1.0), (.30, .80)))])
    K.skin(g, R, slot, True, P(0, 0, t / 2)); g.poly(R[1], "@" + slot, Z); g.poly(R[0], "@" + slot, -Z); K.lathe(g, P(0, 0, 0), [(r * .42, -.006), (r * .44, t + .008), (r * .22, t + .012), (r * .20, t - .01), (0, t - .01)], "zeliwo", 22, 2, Z)


def hubcap(g, P, r=.17, slot="chrom", k=6):
    Z = dirz(P); K.lathe(g, P(0, 0, 0), [(r, 0), (r * 1.04, .012), (r * .90, .030), (r * .80, .018), (r * .40, .026), (r * .30, .050), (0, .056)], slot, 30, 3, Z); [K.tube(g, [P(r * .36 * math.cos(a), r * .36 * math.sin(a), .028), P(r * .82 * math.cos(a), r * .82 * math.sin(a), .022)], .012, "stal", 7, 1) for a in (TAU * i / k for i in range(k))]


def pipe(g, P, L=.7, r=.035, slot="rdza"):
    """Wydech z tłumikiem."""
    K.tube(g, [P(-L / 2, 0, 0), P(-L * .2, .02, 0), P(L * .15, .02, .04), P(L * .32, .10, .05), P(L / 2, .12, .02)], r, slot, 12, 5); K.tube(g, [P(-L * .28, .012, 0), P(-L * .24, .015, 0), P(L * .06, .018, .02), P(L * .10, .02, .03)], [r * 1.2, r * 2.2, r * 2.2, r * 1.2], "stal", 16, 2)


def spring(g, P, h=.34, r=.055, n=6, slot="bl_czerwona", w=.011):
    K.tube(g, [P(r * math.cos(t), h * t / (TAU * n), r * math.sin(t)) for t in np.linspace(0, TAU * n, n * 12)], w, slot, 7, 1)


def tyre(g, P, r=.30, t=.19):
    """Opona z bieżnikiem, leży na y = 0."""
    Y = K.unit(P(0, 1, 0) - P(0, 0, 0)); K.lathe(g, P(0, 0, 0), [(r * .56, .03), (r * .62, .002), (r * .90, .0), (r, .035), (r, t - .035), (r * .90, t), (r * .62, t - .002), (r * .56, t - .03), (r * .60, t / 2), (r * .56, .03)], "guma", 34, 2, Y)
    for i in range(22):
        a = TAU * i / 22; hexa_(g, frame(P(r * math.cos(a), t / 2, r * math.sin(a)), 0) if False else (lambda u, v, w, a=a: P((r + w) * math.cos(a + u / r), t / 2 + v, (r + w) * math.sin(a + u / r))), -.016, .016, -t * .40, t * .40, -.012, .008, "guma", .003)


def toaster(g, P):
    S = boxer(g, P); S(-.15, .15, .02, .19, -.085, .085, "chrom", .034); S(-.155, .155, 0, .03, -.09, .09, "bl_czarna", .010); [S(-.11, .11, .183, .194, c - .014, c + .014, "czarny", .002) for c in (-.035, .035)]; slab(lambda a, b, t: P(a, .15 + b, -.035 + t), g, [(-.085, 0), (.085, 0), (.09, .10), (.06, .125), (-.06, .125), (-.09, .10)], -.010, .010, "tk_braz", 3, .004); S(.150, .180, .12, .14, -.018, .018, "bl_czarna", .005)


def rad(g, P):
    """Chłodnica z żebrami."""
    S = boxer(g, P); S(-.26, .26, 0, .045, -.03, .03, "stal", .010); S(-.26, .26, .36, .41, -.035, .035, "stal", .012); [S(-.245 + i * .049, -.215 + i * .049, .04, .365, -.018, .018, "zeliwo", .004) for i in range(10)]; K.lathe(g, P(.12, .41, 0), [(.026, 0), (.026, .02), (.036, .022), (.036, .034), (0, .036)], "zloto", 14, 1)


def wheel_rim(g, P):
    """Kierownica."""
    K.tube(g, [P(.17 * math.cos(t), .17 * math.sin(t), 0) for t in (TAU * i / 26 for i in range(28))], .017, "bl_czarna", 10, 1, None, False); K.lathe(g, P(0, 0, -.03), [(.05, 0), (.055, .02), (.03, .035), (0, .037)], "bl_czerwona", 18, 2, dirz(P)); [K.tube(g, [P(.04 * math.cos(a), .04 * math.sin(a), -.015), P(.165 * math.cos(a), .165 * math.sin(a), 0)], .011, "chrom", 8, 1) for a in (-.35, math.pi + .35, -math.pi / 2)]


def barrel(g, P, slot="bl_niebieska"):
    K.lathe(g, P(0, 0, 0), [(0, 0), (.215, 0), (.225, .015), (.215, .03), (.215, .19), (.230, .20), (.215, .21), (.215, .39), (.230, .40), (.215, .41), (.215, .58), (.225, .595), (.215, .61), (.19, .60), (0, .60)], slot, 32, 1, K.unit(P(0, 1, 0) - P(0, 0, 0)))


def drum(g, P):
    """Pralka z urwanymi drzwiczkami."""
    S = boxer(g, P); S(-.29, .29, .02, .80, -.27, .27, "bl_biala", .024); S(-.285, .285, .66, .785, .262, .280, "tk_szary", .008); Z = dirz(P); K.lathe(g, P(0, .36, .268), [(.205, 0), (.21, .014), (.165, .022), (.155, .0), (.15, -.14), (0, -.15)], "chrom", 34, 2, Z); [K.lathe(g, P(-.20 + i * .10, .725, .280), [(.028, 0), (.026, .02), (0, .022)], ("bl_czarna", "chrom", "bl_czerwona")[i], 14, 1, Z) for i in range(3)]; K.tube(g, [P(.05, .30, .20), P(.06, .24, .32), P(.02, .06, .36), P(.10, .01, .42)], [.05, .06, .05, .02], "tk_roz", 10, 4)


def heap(g, x0, x1, z0, z1, y, h=1.0, seed=1, n=34):
    """Góra złomu przy ścianie z1: usypisko, z którego sterczą koła zębate, wydechy, sprężyny, sprzęty."""
    r = random.Random(seed); cx, hw, d = (x0 + x1) / 2, (x1 - x0) / 2, z1 - z0; top = lambda x, z: y + h * max(0, 1 - ((x - cx) / hw) ** 2) ** .7 * (.18 + .82 * min(1, max(0, (z - z0) / (d * .8)))) * (1 + .12 * math.sin(x * 7 + z * 5)) * (1 if z > z0 + .02 else 0)
    m, k = 30, 14; K.skin(g, [[V(x, max(y, top(x, z) - .04 + .05 * math.sin(x * 19 + z * 7) * math.sin(z * 23 - x * 5)), z) for x in np.linspace(x0, x1, m)] for z in np.linspace(z0, z1, k)], lambda i, j: "rdza" if math.sin(i * .9 + j * .5) + math.sin(j * .8 - i * .3) > -.3 else "tk_szary", False, V(cx, y - 9, z1))
    for i in range(16):                                                    # blachy i drzwi od aut między gratami
        x, z = cx + hw * r.uniform(-.8, .8), z0 + d * r.uniform(.1, .8); a, b, c = r.uniform(0, TAU), r.uniform(-.8, .8), r.uniform(-.6, .6); X = V(math.cos(a), b * .5, -math.sin(a)); X = K.unit(X); Y = K.unit(np.cross(V(math.sin(a), c, math.cos(a)), X)); Z = np.cross(X, Y); o = V(x, top(x, z) + .01, z); w, l = r.uniform(.12, .30), r.uniform(.10, .22); hexa_(g, lambda p, q, t, o=o, X=X, Y=Y, Z=Z: o + X * p + Y * (q + .03 * math.sin(p * 14)) + Z * t, -w, w, -.008, .008, -l, l, r.choice(("bl_czerwona", "bl_mieta", "zolty", "stal", "bl_niebieska", "rdza", "bl_biala")), .005)
    kinds = [cog, hubcap, pipe, spring, tyre, toaster, rad, wheel_rim, barrel, cog, hubcap, pipe]
    for i in range(n):
        x, z = cx + hw * r.uniform(-.86, .86), z0 + d * r.uniform(.12, .85); o = V(x, top(x, z), z); fn = kinds[i % len(kinds)]; a, b, c = r.uniform(0, TAU), r.uniform(-.7, .7), r.uniform(-.7, .7)
        X = V(math.cos(a), 0, -math.sin(a)); Z = V(math.sin(a), 0, math.cos(a)); Y = K.unit(V(0, 1, 0) + X * b - Z * (.25 + abs(c) * .5)); X = K.unit(X - Y * (X @ Y)); Z = np.cross(X, Y); lift = {"cog": .06, "hubcap": .10, "tyre": -.02, "barrel": -.20, "rad": -.08, "spring": -.06, "wheel_rim": .10, "pipe": .05}.get(fn.__name__, -.03); Q = lambda p, q, s, o=o, X=X, Y=Y, Z=Z, l=lift: o + X * p + Y * (q + l) + Z * s
        if fn in (cog, hubcap):
            r_ = r.uniform(.12, .24); fn(g, Q, r_, r.choice(("stal", "rdza", "zloto", "chrom")))
        elif fn is pipe:
            pipe(g, Q, r.uniform(.6, 1.0), .034, r.choice(("rdza", "stal")))
        elif fn is spring:
            spring(g, Q, r.uniform(.3, .5), .06, 6, r.choice(("bl_czerwona", "zolty", "stal")))
        elif fn is barrel:
            barrel(g, Q, r.choice(("bl_niebieska", "bl_czerwona", "zolty")))
        else:
            fn(g, Q)


def weeds(g, x, z, y, seed=1, n=17, h=.20):
    r = random.Random(seed)
    for i in range(n):
        a = r.uniform(0, TAU); K.strand(g, V(x + .05 * math.cos(a), y, z + .05 * math.sin(a)), V(.6 * math.cos(a), 1, .6 * math.sin(a)), h * r.uniform(.6, 1.3), .0085, "tk_zielen" if i % 3 else "tk_oliwka", .5)
    if seed % 2:                                                           # mlecz: jedyna ozdoba placu
        K.tube(g, [V(x, y, z), V(x + .02, y + h, z), V(x + .01, y + h * 1.35, z + .02)], .006, "tk_zielen", 6, 3); [K.feather(g, V(x + .01, y + h * 1.36, z + .02), V(math.cos(a), .35, math.sin(a)), V(0, 1, 0), .045, .014, "zolty", .1) for a in (TAU * i / 9 for i in range(9))]


# --- żuraw ----------------------------------------------------------------------------------------------------

def lattice(g, a, b, u, v, w, slot, n, r=.026):
    """Kratownica od a do b: cztery pasy w odległości w / 2 wzdłuż u i v, krzyżulce na każdej ścianie."""
    a, b, u, v = (np.asarray(q, float) for q in (a, b, u, v)); C = [(s * w / 2, t * w / 2) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; at = lambda t, c: a + (b - a) * t + u * c[0] + v * c[1]
    [K.tube(g, [at(0, c), at(1, c)], r, slot, 8, 1) for c in C]
    for i in range(n):
        for k in range(4):
            c, d = C[k], C[(k + 1) % 4]; p, q = (c, d) if (i + k) % 2 else (d, c); K.tube(g, [at(i / n, p), at((i + 1) / n, q)], r * .55, slot, 6, 1)


def tracks(g, P):
    """Podwozie gąsienicowe (środek obrotu w (0, 0, 0) na ziemi, jedzie wzdłuż Z), wieniec obrotu na .62."""
    S = boxer(g, P)
    for s in (-1, 1):
        c = s * .52; m = 40; loop = []
        for i in range(m):
            t = TAU * i / m; loop.append((.60 * math.copysign(min(1, abs(math.cos(t)) * 1.25), math.cos(t)), .22 + .20 * math.copysign(min(1, abs(math.sin(t)) * 1.25), math.sin(t))))
        L = np.array(loop); K.skin(g, [[P(c + q, b, a) for a, b in L] for q in (-.17, .17)], "bl_czarna", True, P(c, .22, 0)); [g.poly([P(c + q * .17, b, a) for a, b in L], "@bl_czarna", (P(1, 0, 0) - P(0, 0, 0)) * q) for q in (-1, 1)]
        for i in range(m):                                                 # ogniwa
            a, b = (L[i] + L[(i + 1) % m]) / 2; d = L[(i + 1) % m] - L[i]; l = np.linalg.norm(d)
            if l > .004:
                d = d / l; e = np.array([d[1], -d[0]]) * (1 if np.dot([d[1], -d[0]], [a, b - .22]) > 0 else -1); hexa_(g, lambda u, v, w, a=a, b=b, d=d, e=e: P(c + u, b + d[1] * v + e[1] * w, a + d[0] * v + e[0] * w), -.19, .19, -l * .38, l * .38, 0, .022, "zeliwo", .004)
        for i in range(4):
            a = -.42 + i * .28; K.lathe(g, P(c + s * .165, .20, a), [(.125, 0), (.13, .02), (.09, .03), (.05, .025), (.045, .05), (0, .055)], "bl_czerwona", 22, 1, (P(1, 0, 0) - P(0, 0, 0)) * s)
    S(-.38, .38, .24, .44, -.42, .42, "tk_szary", .03); K.lathe(g, P(0, .42, 0), [(.40, 0), (.42, .02), (.42, .10), (.36, .12), (.36, .20), (0, .20)], "zeliwo", 40, 1); [K.lathe(g, P(.39 * math.cos(t), .54, .39 * math.sin(t)), [(.018, 0), (.018, .014), (0, .016)], "stal", 8, 1) for t in (TAU * i / 14 for i in range(14))]


def rig(g, L=7.6, H=4.15):
    """Obracana część żurawia: (0, 0, 0) = wieniec, wysięgnik w stronę +Z na wysokości H; kabina operatora, maszt, przeciwwaga z lodówki zalanej betonem."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); Y = "zolty"; S(-.56, .56, .0, .10, -.72, .56, "tk_szary", .02); S(-.20, .56, .10, .72, -.70, -.02, Y, .05); [S(.53, .575, .22 + i * .085, .25 + i * .085, -.62, -.12, "bl_czarna", .006) for i in range(5)]
    K.tube(g, [P(.42, .70, -.52), P(.42, 1.02, -.52), P(.44, 1.10, -.58)], [.045, .042, .046], "rdza", 14, 3)
    # kabina: słupki, dach, fotel, wajchy, kostki do gry
    for a in (-.54, .06):
        for c in (.02, .54):
            K.tube(g, [P(a, .10, c), P(a, 1.28, c - (.10 if c > .3 else 0))], .028, Y, 9, 1)
    S(-.60, .12, 1.26, 1.34, -.05, .52, Y, .030); S(-.56, .08, .10, .46, .50, .55, Y, .015); S(-.57, -.53, .10, .46, .02, .52, Y, .012); S(-.44, -.04, .30, .40, .04, .36, "sk_czarna", .03); S(-.42, -.06, .38, .86, .0, .08, "sk_czarna", .03); S(-.40, -.08, .10, .30, .08, .32, "bl_czarna", .01)
    for a in (-.46, -.02):
        K.tube(g, [P(a, .40, .42), P(a, .66, .40)], .010, "stal", 8, 1); g.ball(a, .69, .40, .030, .030, .030, "bl_czerwona", 12, 8)
    for i, a in enumerate((-.30, -.20)):
        K.tube(g, [P(a, 1.26, .40), P(a, 1.12, .40)], .003, "sznur", 5, 1); hexa(g, a - .028, a + .028, 1.06, 1.116, .372, .428, "@bl_biala", .006)
    # maszt i wysięgnik
    lattice(g, P(.18, .10, -.34), P(.18, H + .22, -.34), V(1, 0, 0), V(0, 0, 1), .34, Y, 9, .030); o = P(.18, H, -.34); hw = .15
    for s in (-1, 1):
        K.tube(g, [P(.18 + s * hw, H, -1.55), P(.18 + s * hw, H, L)], .030, Y, 9, 1)
    K.tube(g, [P(.18, H + .34, -.34), P(.18, H + .32, L * .55), P(.18, H + .06, L)], .028, Y, 9, 6); n = 18
    for i in range(n):
        c0, c1 = -.30 + (L + .3) * i / n, -.30 + (L + .3) * (i + 1) / n; m = (c0 + c1) / 2; h = H + float(np.interp(m, (-.3, L * .55, L), (.34, .32, .07)))
        for s in (-1, 1):
            K.tube(g, [P(.18 + s * hw, H, c0), P(.18, h, m)], .013, Y, 6, 1); K.tube(g, [P(.18, h, m), P(.18 + s * hw, H, c1)], .013, Y, 6, 1)
        K.tube(g, [P(.18 - hw, H, c0), P(.18 + hw, H, c1 if i % 2 else c0)], .012, Y, 6, 1)
    K.tube(g, [P(.18, H + .22, -.34), P(.18, H + 1.05, -.34)], .040, Y, 9, 1); [K.tube(g, [P(.18, H + 1.02, -.34), P(.18, H + .30, c)], .009, "stal", 6, 1) for c in (L * .5, L * .85, -1.45)]; K.lathe(g, P(.18, H + 1.05, -.34), [(.05, 0), (.05, .06), (.03, .09), (0, .095)], "neon", 16, 2)
    # przeciwwaga: lodówka zalana betonem, przypięta łańcuchem
    S(-.13, .49, H - .72, H + .02, -1.62, -1.12, "bl_mieta", .05); S(-.12, .48, H - .30, H - .285, -1.63, -1.60, "czarny", .002); K.tube(g, [P(.40, H - .22, -1.63), P(.40, H - .06, -1.63)], .014, "chrom", 8, 1); K.skin(g, [[P(a, H + .02 + .05 * math.sin(a * 11 + c * 9), c) for a in np.linspace(-.10, .46, 9)] for c in np.linspace(-1.60, -1.14, 7)], "tk_szary", False, P(.18, H - 3, -1.3)); [K.tube(g, [P(-.14, H - .5, c), P(.18, H + .07, c), P(.50, H - .5, c)], .016, "stal", 7, 5) for c in (-1.50, -1.24)]


def trolley(g):
    """Wózek na wysięgniku: (0, 0, 0) = spód pasów, lina schodzi w dół."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); S(-.21, .21, -.13, -.03, -.17, .17, "bl_czarna", .02); [K.lathe(g, V(s * .20, .0, c), [(0, -.02), (.045, -.02), (.05, .0), (.045, .02), (0, .02)], "stal", 16, 1, V(s, 0, 0)) for s in (-1, 1) for c in (-.12, .12)]; K.lathe(g, V(-.09, -.15, 0), [(.07, 0), (.045, .02), (.045, .16), (.07, .18), (0, .18)], "bl_czerwona", 22, 1, V(1, 0, 0))


def magnet(g):
    """Elektromagnes: spód w (0, 0, 0), hak na .42. Parę garnków i podkowa już się przykleiły."""
    K.lathe(g, V(0, 0, 0), [(0, 0), (.36, 0), (.42, .012), (.44, .04), (.44, .13), (.40, .17), (.16, .20), (.12, .26), (.05, .28), (0, .28)], "bl_czarna", 44, 2); K.lathe(g, V(0, 0, 0), [(.443, .055), (.452, .065), (.452, .115), (.443, .125)], "zolty", 44, 1); K.lathe(g, V(0, 0, 0), [(.30, -.004), (.30, .004), (.20, .004), (.20, -.004)], "zloto", 40, 1)
    for i in range(3):
        a = TAU * i / 3; K.tube(g, [V(.30 * math.cos(a), .18, .30 * math.sin(a)), V(0, .42, 0)], .012, "stal", 7, 1)
    K.tube(g, [V(.05 * math.cos(t), .45 + .05 * math.sin(t), 0) for t in (TAU * i / 14 for i in range(16))], .016, "stal", 9, 1, None, False); K.tube(g, [V(.14, .22, 0), V(.30, .34, .05), V(.16, .50, .04), V(.02, .48, .0)], .012, "bl_czarna", 7, 5)
    for a, sl in ((.5, "bl_czerwona"), (2.9, "bl_niebieska")):              # garnki na boku
        d = V(math.cos(a), 0, math.sin(a)); o = d * .45 + V(0, .09, 0); K.lathe(g, o, [(0, 0), (.055, 0), (.060, .010), (.066, .075), (.070, .080), (.060, .078), (.054, .014), (0, .012)], sl, 20, 1, d); K.tube(g, [o + d * .05 + V(0, .06, 0), o + d * .05 + V(0, .15, 0)], .008, "bl_czarna", 7, 1)
    d = V(math.cos(4.6), 0, math.sin(4.6)); e = V(-d[2], 0, d[0]); K.tube(g, [d * .465 + e * (.055 * math.cos(t)) + V(0, .09 + .065 * math.sin(t), 0) for t in np.linspace(-.7, math.pi + .7, 14)], .013, "rdza", 8, 1)


def console(g, P):
    """Pulpit magnesu: beczka z blatem, gniazdo dźwigni w (0, .98, .05), wielki guzik, kubek po kawie i kanapka."""
    barrel(g, P, "bl_czerwona"); K.lathe(g, P(0, .60, 0), [(0, 0), (.225, 0), (.23, .012), (.225, .03), (0, .032)], "stal", 32, 1); S = boxer(g, P)
    hexa_(g, lambda a, b, c: P(a, .62 + b + (c + .17) * -.42 + .14, c), -.27, .27, -.10, .06, -.17, .20, "zolty", .02); S(-.27, .27, .60, .70, -.17, .19, "zolty", .02); Q = lambda a, b, c: P(a, .82 - (c + .17) * .42 + b, c); K.lathe(g, Q(.15, .0, .06), [(.060, 0), (.060, .014), (.046, .018), (.046, .036), (0, .044)], "bl_czerwona", 24, 1); K.lathe(g, Q(0, 0, .02), [(.075, 0), (.075, .012), (.050, .040), (0, .045)], "bl_czarna", 24, 2)
    for i in range(3):
        K.lathe(g, Q(-.19 + i * .055, .0, -.10), [(.015, 0), (.014, .012), (0, .015)], ("neon", "zolty", "tk_zielen")[i], 12, 2)
    K.lathe(g, Q(-.17, -.005, .08), [(.030, 0), (.034, .075), (.030, .075), (.027, .012), (0, .010)], "bl_biala", 18, 1); K.tube(g, [P(0, .30, -.22), P(0, .10, -.30), P(.05, .02, -.50), P(.2, .015, -.8)], .018, "bl_czarna", 8, 5)


def lever(g):
    """Dźwignia z gałką od skrzyni biegów, obrót w (0, 0, 0)."""
    K.tube(g, [V(0, -.02, 0), V(0, .12, .01), V(0, .26, 0)], [.014, .011, .012], "chrom", 10, 2); K.lathe(g, V(0, .24, 0), [(.012, 0), (.034, .02), (.040, .045), (.030, .070), (0, .078)], "bl_czarna", 20, 3); K.lathe(g, V(0, .306, 0), [(.022, 0), (.018, .012), (0, .014)], "bl_biala", 14, 1)


# --- szef, organy, robot, pies --------------------------------------------------------------------------------

def throne(g, P):
    """Tron szefa złomu: podest z palety, fotel z auta na oponach, oparcie z kołpaków jak pawi ogon, parasol ogrodowy. Siedzisko .62, przód +Z."""
    S = boxer(g, P); [S(-.62, .62, .09, .115, -.52 + i * .155, -.40 + i * .155, "drewno_jasne", .006) for i in range(7)]; [S(a - .05, a + .05, 0, .09, -.50, .52, "drewno_ciemne", .006) for a in (-.52, 0, .52)]
    for s in (-1, 1):
        for i in range(3):
            tyre(g, frame(P(s * .42, .115 + i * .165, -.02), 30 * i + s * 10), .20, .165)
        S(s * .42 - .11, s * .42 + .11, .605, .66, -.20, .18, "sk_bordo", .025); K.lathe(g, P(s * .42, .66, .10), [(.045, 0), (.045, .004), (.030, .004), (.030, .0)], "stal", 18, 1); K.lathe(g, P(s * .42, .655, .10), [(0, 0), (.030, 0), (.032, .11), (.028, .115), (0, .115)], ("bl_czerwona", "bl_niebieska")[s > 0], 18, 1)
    S(-.24, .24, .115, .44, -.24, .24, "tk_szary", .02); body(g, lambda a, b, c: P(c, .52 + b, .02 + a), [(-.24, .02, .05, .20), (-.1, 0, .08, .235), (.12, 0, .08, .235), (.24, .01, .06, .22), (.28, 0, .03, .18)], "sk_bordo", 26, .55, 4); body(g, lambda a, b, c: P(c, .60 + a, -.26 - a * .12 + b), [(-.04, 0, .05, .18), (.10, 0, .075, .225), (.42, 0, .075, .235), (.60, 0, .06, .20), (.66, 0, .03, .14)], "sk_bordo", 26, .55, 4)
    [K.tube(g, [P(a, .66 + .0, -.165 + .0), P(a, .92, -.205), P(a, 1.14, -.245)], .010, "bl_biala", 7, 3) for a in (-.12, 0, .12)]; body(g, lambda a, b, c: P(c, 1.33 + a, -.36 + b), [(-.09, 0, .03, .10), (0, 0, .055, .135), (.09, 0, .03, .10)], "sk_bordo", 20, .6, 3)
    for i in range(7):                                                     # pawi ogon: wydechy z kołpakami na końcach
        t = math.radians(-66 + i * 22); d = V(math.sin(t), math.cos(t), 0); L = .98 - .10 * abs(i - 3) / 3; a, b = P(d[0] * .16, .74 + d[1] * .10, -.40), P(d[0] * L * .92, .74 + d[1] * L, -.44); K.tube(g, [a, (a + b) / 2, b], [.030, .024, .026], "rdza" if i % 2 else "stal", 10, 3); hubcap(g, lambda u, v, w, q=(d[0] * L * .92, .74 + d[1] * L): P(q[0] + u, q[1] + v, -.42 + w), .155 if i % 2 else .185, ("chrom", "zloto", "chrom", "zloto", "chrom", "zloto", "chrom")[i], 5 + i % 3)
    wheel_rim(g, lambda a, b, c: P(.36 + a, .98 + b * .9 + c * .3, .16 + c * .9 - b * .3) if False else P(a, .20 + b, .30 + c))
    o = (-.62, -.46); K.tube(g, [P(o[0], .0, o[1]), P(o[0], 2.25, o[1])], .020, "stal", 10, 1); K.lathe(g, P(o[0], 0, o[1]), [(0, 0), (.17, 0), (.17, .06), (.04, .09), (.03, .14)], "tk_szary", 20, 1); n = 8
    for i in range(n):                                                     # parasol w pasy, jedna połać dziurawa
        a0, a1 = TAU * i / n, TAU * (i + 1) / n; R = []
        for q, h in ((.03, 2.32), (.35, 2.24), (.70, 2.10), (1.0, 1.92), (1.02, 1.84)):
            R.append([P(o[0] + .30 * q + q * 1.02 * math.cos(a0 + (a1 - a0) * t) * (1 - .05 * math.sin(math.pi * t) * q), h - .05 * math.sin(math.pi * t) * q - .06 * q, o[1] + .22 * q + q * 1.02 * math.sin(a0 + (a1 - a0) * t) * (1 - .05 * math.sin(math.pi * t) * q)) for t in np.linspace(0, 1, 7)])
        K.skin(g, R, "tk_pomarancz" if i % 2 else "tk_krem", False, P(o[0], .9, o[1])); K.skin(g, [[p - V(0, .006, 0) for p in row] for row in R], "tk_krem", False, P(o[0], 9, o[1])); K.tube(g, [P(o[0], 2.26, o[1])] + [R[k][0] - V(0, .010, 0) for k in (1, 2, 3)], .006, "stal", 6, 1)
    g.ball(*P(o[0], 2.33, o[1]), .03, .04, .03, "zloto", 12, 8)


def paddle(g):
    """Lizak sędziego: rączka w dół od (0, 0, 0), tarcza nad nią, cyfrę dopisuje gra."""
    K.tube(g, [V(0, -.06, 0), V(0, .16, 0)], [.014, .012], "drewno_jasne", 10, 1); K.lathe(g, V(0, .30, -.012), [(0, 0), (.150, 0), (.156, .012), (.150, .024), (0, .024)], "bl_biala", 40, 1, V(0, 0, 1)); K.lathe(g, V(0, .30, -.012), [(.128, .0245), (.136, .027), (.144, .0245)], "bl_czerwona", 40, 1, V(0, 0, 1))


def scoreboard(g, P, w=1.30, h=.62):
    """Tablica combo na dwóch rurach wydechowych: rama z tablic rejestracyjnych, sygnalizator z boku. Tarcza (cyfry gry) w (0, 1.75, .05)."""
    for s in (-1, 1):
        K.tube(g, [P(s * w * .36, 0, -.02), P(s * w * .36, 1.9, -.02)], .032, "rdza", 11, 1); K.lathe(g, P(s * w * .36, 0, -.02), [(0, 0), (.13, 0), (.13, .02), (.04, .04)], "stal", 18, 1)
    S = boxer(g, P); S(-w / 2, w / 2, 1.75 - h / 2, 1.75 + h / 2, 0, .035, "bl_czarna", .012); r = random.Random(3); n = 0
    for v in (1.75 - h / 2 - .03, 1.75 + h / 2 + .03):
        for i in range(5):
            a = -w / 2 + w * (i + .5) / 5; t = r.uniform(-.06, .06); hexa_(g, lambda u, q, c, a=a, v=v, t=t: P(a + u - q * t, v + q + u * t, .03 + c + .004 * (i % 2)), -.118, .118, -.042, .042, 0, .014, ("bl_biala", "zolty", "bl_biala", "bl_mieta", "bl_biala")[(i + n) % 5], .006); [S(a - .085 + k * .034, a - .067 + k * .034, v - .020, v + .020, .046, .0495, "bl_czarna", .001) for k in range(6)]
        n += 2
    a = w / 2 + .14; S(a - .10, a + .10, 1.75 - .30, 1.75 + .30, -.05, .09, "bl_czarna", .03)
    for i, sl in enumerate(("tk_zielen", "zolty", "bl_czerwona")):
        K.lathe(g, P(a, 1.56 + i * .19, .09), [(.070, 0), (.074, .012), (.064, .012), (.060, .004), (.030, .016), (0, .020)], sl, 22, 2, dirz(P)); K.skin(g, [[P(a + .078 * math.cos(t), 1.56 + i * .19 + .078 * math.sin(t), c) for t in np.linspace(.1, math.pi - .1, 12)] for c in (.09, .17)], "bl_czarna", False, P(a, 1.56 + i * .19, .1))


def horn(g):
    """Trąbka klaksonu, stoi: gruszka u dołu w (0, 0, 0), czara u góry na 1,0 (gra skaluje wysokość)."""
    g.ball(0, .10, 0, .055, .095, .055, "bl_czarna", 18, 12); K.lathe(g, V(0, 0, 0), [(.018, .17), (.024, .19), (.018, .21), (.016, .40), (.020, .60), (.030, .76), (.055, .88), (.098, .97), (.115, 1.0), (.108, 1.0), (.050, .89), (.020, .78), (0, .76)], "zloto", 26, 3); [K.lathe(g, V(0, h, 0), [(.022, -.012), (.032, 0), (.022, .012)], "chrom", 16, 2) for h in (.215, .56)]


def horn_desk(g, P, n=7, gap=.17):
    """Deska rozdzielcza z auta jako stół organowy: zegary, kierownica, stacyjka, ławka z opony. Trąbki stają na blacie (y = .92, z = -.12)."""
    S = boxer(g, P); w = n * gap / 2 + .10; [S(s * w - .05 * (s > 0) - .0, s * w + .05 * (s < 0), 0, .80, -.22, .10, "zolty", .015) for s in (-1, 1)]; S(-w, w, .78, .92, -.24, .02, "bl_czarna", .03); body(g, lambda a, b, c: P(a, .80 + b, .06 + c), [(-w + .02, 0, .07, .10), (-w * .5, .01, .085, .13), (0, .02, .095, .14), (w * .5, .01, .085, .13), (w - .02, 0, .07, .10)], "sk_czarna", 22, .7, 4)
    for i, a in enumerate((-.42, -.27, .22, .40)):
        if abs(a) < w - .08:
            Z = K.unit(P(0, .45, 1) - P(0, 0, 0)); o = P(a, .845, .175); K.lathe(g, o, [(.060, -.012), (.064, .004), (.054, .008), (.050, .0), (0, .001)], "chrom", 24, 1, Z); K.lathe(g, o, [(.050, .002), (0, .003)], "bl_biala", 20, 1, Z); u = K.unit(np.cross(V(0, 1, 0), Z)); K.tube(g, [o + Z * .006, o + Z * .006 + K.unit(u * math.cos(i * 1.3 + .6) + np.cross(Z, u) * math.sin(i * 1.3 + .6)) * .040], .004, "bl_czerwona", 5, 1)
    wheel_rim(g, lambda a, b, c: P(-.03 + a, .86 + b * .85 - c * .5, .30 + c * .85 + b * .5) if False else P(-.03 + a * .9, .84 + b * .78, .27 - b * .42 + c)); S(-w, w, .30, .36, -.20, -.12, "stal", .01); tyre(g, frame(P(0, 0, .72), 0), .26, .18); tyre(g, frame(P(.01, .18, .72), 40), .25, .17); K.lathe(g, P(0, .35, .72), [(0, 0), (.20, 0), (.21, .03), (.15, .07), (0, .08)], "sk_bordo", 26, 2)
    for i in range(n):
        K.lathe(g, P((i - (n - 1) / 2) * gap, .915, -.12), [(.055, 0), (.055, .012), (.035, .018), (.030, .0)], "stal", 18, 1)


def robot_body(g, P):
    """Złomek, robot z części, stoi przy bramie: pralka zamiast brzucha, amortyzatory zamiast nóg, macha wydechem. Szyja w (0, 1.52, 0), przód +Z."""
    drum(g, frame(P(0, .62, 0), 0) if False else (lambda a, b, c: P(a, .64 + b, c))); S = boxer(g, P); K.lathe(g, P(0, 1.42, 0), [(.13, 0), (.13, .02), (.06, .04), (.055, .09), (0, .10)], "zeliwo", 22, 1)
    for s in (-1, 1):
        spring(g, lambda a, b, c: P(s * .17 + a, .20 + b, c), .46, .070, 6, "bl_czerwona" if s > 0 else "zolty", .014); K.tube(g, [P(s * .17, .14, 0), P(s * .17, .68, 0)], .030, "chrom", 12, 1); hexa_(g, lambda a, b, c: P(s * .19 + a, b, .06 + c), -.10, .10, 0, .14, -.18, .20, "tk_szary", .03); [K.lathe(g, P(s * .19 + a, .075, .262), [(.022, 0), (.020, .012), (0, .014)], "stal", 10, 1, dirz(P)) for a in (-.05, .05)]
        K.lathe(g, P(s * .30, 1.22, 0), [(0, -.02), (.085, -.02), (.09, .02), (.05, .05), (0, .055)], "zeliwo", 20, 1, (P(1, 0, 0) - P(0, 0, 0)) * s)
    K.tube(g, [P(.33, 1.22, 0), P(.52, 1.20, .04), P(.62, 1.44, .06), P(.60, 1.72, .08)], [.045, .050, .040, .036], "rdza", 14, 5); cog(g, lambda a, b, c: P(.60 + a, 1.84 + b, .06 + c), .14, "zloto", .045, 8)                                                # macha
    K.tube(g, [P(-.33, 1.22, 0), P(-.50, 1.06, .06), P(-.50, .84, .22), P(-.40, .86, .36)], [.045, .050, .040, .034], "stal", 14, 5); [K.tube(g, [P(-.40, .86, .36), P(-.36 + s * .05, .90, .44), P(-.36 + s * .02, .92, .52)], [.020, .018, .010], "chrom", 9, 3) for s in (-1, 1)]
    K.tube(g, [P(-.37, .55, .50), P(-.37, 1.30, .50)], .014, "drewno_jasne", 9, 1); S(-.60, -.14, 1.18, 1.52, .49, .515, "tk_szary", .008); K.lathe(g, P(.0, 1.18, .28), [(.045, 0), (.05, .012), (0, .018)], "bl_czerwona", 6, 1, dirz(P))


def robot_head(g):
    """Głowa Złomka: mikrofala z oczami z reflektorów, uszy z sit, antena; szyja w (0, 0, 0), twarz +Z."""
    P = lambda a, b, c: V(a, b, c); S = boxer(g, P); S(-.24, .24, .02, .36, -.17, .16, "bl_mieta", .035); S(-.21, .21, .05, .33, .150, .170, "bl_czarna", .015)
    for s in (-1, 1):
        K.lathe(g, P(s * .105, .235, .165), [(.085, 0), (.090, .035), (.078, .045), (.070, .020), (0, .012)], "chrom", 28, 2, V(0, 0, 1)); K.lathe(g, P(s * .105, .235, .165), [(.070, .022), (.045, .036), (0, .042)], "zolty", 24, 2, V(0, 0, 1)); g.ball(s * .100, .238, .206, .024, .026, .010, "czarny", 14, 9); g.ball(s * .100 + .008, .248, .214, .007, .007, .004, "bl_biala", 8, 6)
        K.tube(g, [P(s * .045, .345 + (.015 if s > 0 else 0), .185), P(s * .11, .352 + (.02 if s > 0 else 0), .19), P(s * .175, .335, .185)], [.008, .014, .008], "rdza", 9, 3); K.lathe(g, P(s * .24, .20, 0), [(.075, 0), (.070, .02), (.030, .045), (.012, .05), (.010, .085), (0, .09)], "stal", 20, 2, V(s, 0, 0))
    K.tube(g, [P(.06, .36, -.04), P(.09, .50, -.05), P(.03, .58, -.04), P(.08, .68, -.05)], .007, "stal", 7, 5); g.ball(.08, .70, -.05, .028, .028, .028, "neon", 14, 9); K.lathe(g, P(-.09, .355, -.02), [(.055, 0), (.055, .02), (.075, .025), (.10, .10), (0, .10)], "zolty", 18, 1)


def robot_jaw(g):
    """Szczęka z kratki chłodnicy, zawias w (0, 0, 0)."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); S(-.15, .15, -.085, .0, .0, .030, "stal", .010); [S(-.13 + i * .044, -.105 + i * .044, -.070, -.012, .028, .038, "bl_biala", .004) for i in range(6)]


def mutt(g, P):
    """Bardzo Zły Pies siedzi i pilnuje: kundel w łaty, obroża z ćwiekami, łańcuch. Szyja w (0, .60, .10), przód +Z."""
    f, d, w = "tk_musztarda", "tk_braz", "tk_krem"; X = lambda k: P(k, 0, 0) - P(0, 0, 0); Z = lambda k: P(0, 0, k) - P(0, 0, 0); R = K.rings([(P(0, .02, -.16), X(.16), Z(.15)), (P(0, .12, -.15), X(.20), Z(.19)), (P(0, .28, -.07), X(.19), Z(.175)), (P(0, .44, .02), X(.165), Z(.150)), (P(0, .55, .07), X(.12), Z(.11)), (P(0, .62, .09), X(.10), Z(.095))], 32, 4); m = len(R)
    K.skin(g, R, lambda i, j: w if 6 <= j % 32 <= 10 and i > m * .3 else d if (22 <= j <= 29 and i < m * .62) else f, True)
    for s in (-1, 1):
        K.tube(g, [P(s * .10, .44, .06), P(s * .115, .26, .14), P(s * .11, .06, .16)], [.070, .052, .044], f, 16, 5); body(g, lambda a, b, c, s=s: P(s * .112 + c, .034 + b, .20 + a), [(-.06, 0, .030, .042), (0, .002, .036, .052), (.055, 0, .030, .050), (.085, -.006, .015, .034)], w, 16, .9, 3); [K.tube(g, [P(s * .112 + k * .022, .052, .262), P(s * .112 + k * .022, .030, .284)], .004, "czarny", 5, 2) for k in (-1, 0, 1)]
        K.tube(g, [P(s * .15, .16, -.18), P(s * .215, .20, -.04), P(s * .20, .06, .02)], [.095, .090, .050], d if s > 0 else f, 16, 5); body(g, lambda a, b, c, s=s: P(s * .205 + c, .032 + b, .06 + a), [(-.08, 0, .028, .038), (0, 0, .034, .048), (.07, 0, .028, .046), (.10, -.005, .014, .030)], w, 16, .9, 3)
    K.tube(g, [P(0, .08, -.31), P(.10, .05, -.42), P(.24, .04, -.40), P(.32, .08, -.30)], [.036, .030, .026, .012], f, 12, 6); K.lathe(g, P(0, .555, .075), [(.118, -.022), (.128, 0), (.118, .022)], "bl_czerwona", 32, 2)
    for i in range(12):
        a = TAU * i / 12; K.lathe(g, P(.126 * math.cos(a), .555, .075 + .126 * math.sin(a)), [(.013, 0), (.008, .016), (0, .030)], "chrom", 9, 1, P(math.cos(a), 0, math.sin(a)) - P(0, 0, 0))
    K.lathe(g, P(0, .50, .205), [(0, -.004), (.030, -.004), (.032, .0), (.030, .004), (0, .004)], "zloto", 18, 1, dirz(P))


def _recolour(fn, swap, drop=()):
    """Rysuje fn z podmienionymi materiałami; `drop` znika."""
    def draw(g):
        from rek import _build
        t = _build().M("tmp"); fn(t)
        for k, rows in t.mat.items():
            if k not in drop:
                g.mat.setdefault(swap.get(k, k), []).extend(rows)
    return draw


def mutt_head(g):
    from zookit import dog_head
    _recolour(dog_head, {"drewno_jasne": "tk_musztarda", "drewno_ciemne": "tk_braz", "bl_biala": "tk_krem"}, ("bl_czerwona", "bl_mieta"))(g); K.tube(g, [V(.05, .272, .02), V(.09, .22, .10), V(.115, .16, .11)], .005, "tk_roz", 6, 3)          # blizna


def mutt_jaw(g):
    from zookit import dog_jaw
    _recolour(dog_jaw, {"bl_biala": "tk_krem"})(g)


def kennel(g, P):
    """Buda z desek i maski samochodowej: reflektory nad wejściem, łańcuch, miska, gnat. Wejście +Z."""
    S = boxer(g, P); w = "drewno_jasne"
    for i in range(6):
        v = .04 + i * .105; S(-.42, .42, v, v + .097, -.44, -.415, w, .006); [S(s * .42 - .012, s * .42 + .012, v, v + .097, -.43, .38, w, .006) for s in (-1, 1)]; o = math.sqrt(max(0, .21 ** 2 - max(0, v + .05 - .34) ** 2)) if v < .50 else 0
        [S(*sorted((s * .42, s * o)), v, v + .097, .365, .39, w, .006) for s in (-1, 1)] if o else S(-.42, .42, v, v + .097, .365, .39, w, .006)
    S(-.40, .40, .03, .05, -.42, .37, "tk_krem", .004); S(-.38, .38, .05, .62, -.40, -.38, "czarny", .001); n = 18; H = lambda a, c: .70 + .20 * (1 - (a / .56) ** 2) ** .8 + .03 * c - .05 * abs(a) ** 3
    top = [[P(a, H(a, c), c) for a in np.linspace(-.55, .55, n)] for c in np.linspace(-.56, .60, 12)]; K.skin(g, top, "bl_czerwona", False, P(0, 0, 0)); K.skin(g, [[p - V(0, .018, 0) for p in row] for row in top], "rdza", False, P(0, 9, 0)); K.tube(g, [P(a, H(a, .60) - .01, .60) for a in np.linspace(-.55, .55, 14)], .014, "chrom", 9, 1); [K.tube(g, [P(a, H(a, -.5) + .012, -.5), P(a * .8, H(a * .8, .0) + .020, 0), P(a * .6, H(a * .6, .5) + .012, .5)], .012, "bl_czerwona", 8, 4) for a in (-.24, .24)]
    for s in (-1, 1):
        K.lathe(g, P(s * .30, .70, .40), [(.075, -.03), (.085, .02), (.078, .035), (.070, .018), (0, .022)], "chrom", 24, 2, dirz(P)); K.lathe(g, P(s * .30, .70, .40), [(.068, .022), (.040, .034), (0, .038)], "bl_biala", 20, 2, dirz(P))
    K.lathe(g, P(.62, 0, .62), [(0, 0), (.13, 0), (.115, .065), (.100, .065), (.088, .018), (0, .018)], "bl_niebieska", 24, 1); g.ball(*P(.62, .040, .62), .08, .035, .08, "tk_braz", 16, 9); K.tube(g, [P(-.52, .03, .70), P(-.30, .035, .78)], [.022, .020], "kosc", 10, 3); [g.ball(*P(a, .035, c), .032, .028, .030, "kosc", 10, 7) for a, c in ((-.54, .68), (-.53, .73), (-.29, .755), (-.28, .81))]


def crane_wheel(g):
    pass


CARS = (("a", "sedan", "bl_czerwona", 3), ("b", "maluch", "bl_mieta", 5), ("c", "kombi", "zolty", 8), ("d", "muscle", "tk_granat", 12), ("e", "minivan", "pomarancz", 15))
PARTS = {**{f"wrak_{k}": (lambda g, c=c, p=p, s=s: wreck(g, c, p, s)) for k, c, p, s in CARS}, "wrak_cegly": lambda g: wreck(g, "gruz", "bl_niebieska", 21, False, 11000), "zuraw": rig, "zuraw_wozek": trolley, "magnes": magnet, "magnes_dzwignia": lever, "lizak": paddle, "klakson": horn,
         "zlomek_glowa": robot_head, "zlomek_szczeka": robot_jaw, "burek_glowa": mutt_head, "burek_zuchwa": mutt_jaw}
del crane_wheel

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
