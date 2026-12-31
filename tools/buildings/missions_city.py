"""Budynki ze zleceń w śródmieściu (PLAN_ZLECEN.md). Uruchamiane przez missions.py - tam opis i wspólne klocki."""
import math
import random

import numpy as np

import fittings as F
import club as KL
import micro as U
import nothing as N0
import stapl as ST_
import stairkit as SC
from geo import Facade, V
from missions import OUT, RES, SCN, R4, door_ramp, head_of, hood, kitchen, leaf_base, lever, mirror, curtain_rod, node, panels, thresholds, toilet
from stapl import frame
from rek import rek
from walkin import Open, T, Walk


# wystrój klatki: kamienica albo blok z windą
OLD = dict(wall="@sciana_krem", la="@lamperia", pas="@lamperia_pas", iron="@zeliwo", hand="@drewno_ciemne", lift=False)
NEW = dict(wall="@sciana_biala", la="@lamperia_blok", pas="@pas_blok", iron="@stal", hand="@guma", lift=True)
ST = dict(OLD)


def padded(f, w, h, slot, no=None):
    """Drzwi obite skórą na gwoździki, z wizjerem i numerem - jak w każdej starej klatce."""
    g = f.g
    F.rb(f, -w / 2 + .012, w / 2 - .012, .02, h - .02, 0, .016, slot, .010)
    nx, ny = 4, 9
    pw, ph = (w - .14) / nx, (h - .16) / ny
    for j in range(ny):
        for i in range(nx):
            u, v = -w / 2 + .07 + pw * i, .08 + ph * j
            F.rb(f, u + .003, u + pw - .003, v + .003, v + ph - .003, .012, .034, slot, .020)
    for j in range(ny + 1):
        for i in range(nx + 1):
            F.lathe(g, f.P(-w / 2 + .07 + pw * i, .08 + ph * j, .014), f.n, [(.013, 0), (.010, .008), (0, .012)], "@zloto", 8)
    F.lathe(g, f.P(0, 1.50, .02), f.n, [(.020, 0), (.020, .018), (.011, .022), (0, .018)], "@zloto", 14)
    if no is not None:
        g.decal_on(f, 0, 1.58, .24, .24, no, 0, .042, "klatka")


def leaves():
    g, a, b = leaf_base("drzwi_mieszkanie")
    w, h = 1.0, 2.1
    g.box(-.02, .02, 0, h, -w / 2, w / 2, "@drewno_mahon")
    for f, no in ((a, None), (b, 10)):
        s = f.u[2]
        padded(f, w, h, "@sk_bordo", no)
        f.o = f.o + f.n * .014
        lever(f, s * (w / 2 - .035), 1.02, -s, "@zloto")
        F.lathe(g, f.P(s * (w / 2 - .05), 1.30, 0), f.n, [(.026, 0), (.024, .012), (.012, .016), (0, .016)], "@zloto", 16)
    g.write(f"{OUT}/drzwi_mieszkanie.glb")
    g, a, b = leaf_base("drzwi_kamienica")          # ciężka brama wejściowa z kratą
    w, h = 1.3, 2.35
    sl = "@drewno_ciemne"
    g.box(-.026, .026, 0, h, -w / 2, w / 2, sl)
    for f in (a, b):
        f.o = f.o + f.n * .006
        s = f.u[2]
        panels(f, w, h, [(.24, .92)], sl)
        F.rb(f, -w / 2 + .10, w / 2 - .10, 1.06, 2.24, 0, .020, sl, .010)
        f.quad(-w / 2 + .17, w / 2 - .17, 1.13, 2.17, .021, "glass_block", "d")
        for i in range(7):                          # krata z kółkami
            u = -.42 + i * .14
            f.box(u - .008, u + .008, 1.13, 2.17, .026, .042, "@zeliwo", "d")
        for v in (1.30, 2.00):
            f.box(-w / 2 + .17, w / 2 - .17, v - .008, v + .008, .024, .046, "@zeliwo", "d")
            for i in range(6):
                F.sweep(g, [f.P(-.35 + i * .14 + .045 * math.cos(t), v + .053 + .045 * math.sin(t), .034) for t in (math.tau * k / 10 for k in range(11))], .006, "@zeliwo", 6)
        f.box(-w / 2 + .05, w / 2 - .05, .03, .20, 0, .004, "@zloto", "d")
        q = s * (w / 2 - .075)
        F.rb(f, q - .035, q + .035, .88, 1.28, 0, .010, "@zloto", .008)
        for v in (.95, 1.21):
            F.lathe(g, f.P(q, v, .01), f.n, [(.012, 0), (.012, .05)], "@zloto", 10)
        F.sweep(g, [f.P(q, .92, .062), f.P(q, 1.24, .062)], .016, "@zloto", 12)
    g.write(f"{OUT}/drzwi_kamienica.glb")
    g, a, b = leaf_base("drzwi_startup")            # szklane skrzydło biurowe z długim pochwytem
    w, h, t = 1.45, 2.38, .09
    k = "@bl_czarna"
    for p in ((-w / 2, -w / 2 + t, 0, h), (w / 2 - t, w / 2, 0, h), (-w / 2 + t, w / 2 - t, 0, .20), (-w / 2 + t, w / 2 - t, h - t, h)):
        g.box(-.024, .024, p[2], p[3], p[0], p[1], k)
    g.poly([V(0, .2, -w / 2 + t), V(0, .2, w / 2 - t), V(0, h - t, w / 2 - t), V(0, h - t, -w / 2 + t)], "@szyba")
    for f in (a, b):
        q = f.u[2] * (w / 2 - .14)
        F.sweep(g, [f.P(q, .70, .06), f.P(q, 1.70, .06)], .016, "@zloto", 12)
        for v in (.82, 1.58):
            F.lathe(g, f.P(q, v, 0), f.n, [(.012, 0), (.012, .06)], "@zloto", 10)
        for i in range(4):
            F.lathe(g, f.P(-.36 + i * .22, 1.42, -.016), f.n, [(.028, 0), (0, .001)], "@bl_biala", 12)
    g.write(f"{OUT}/drzwi_startup.glb")
    g, a, b = leaf_base("drzwi_galeria")
    w, h, t = 1.55, 2.58, .07
    k = "@bl_czarna"
    for p in ((-w / 2, -w / 2 + t, 0, h), (w / 2 - t, w / 2, 0, h), (-w / 2 + t, w / 2 - t, 0, .20), (-w / 2 + t, w / 2 - t, h - t, h)):
        g.box(-.024, .024, p[2], p[3], p[0], p[1], k)
    g.poly([V(0, .2, -w / 2 + t), V(0, .2, w / 2 - t), V(0, h - t, w / 2 - t), V(0, h - t, -w / 2 + t)], "@szyba")
    for f in (a, b):
        q = f.u[2] * (w / 2 - .14)
        F.sweep(g, [f.P(q, .70, .06), f.P(q, 1.70, .06)], .016, "@zloto", 12)
        for v in (.82, 1.58):
            F.lathe(g, f.P(q, v, 0), f.n, [(.012, 0), (.012, .06)], "@zloto", 10)
        for i in range(4):
            F.lathe(g, f.P(-.36 + i * .22, 1.42, -.016), f.n, [(.028, 0), (0, .001)], "@bl_biala", 12)
    g.write(f"{OUT}/drzwi_galeria.glb")
    g, a, b = leaf_base("drzwi_magazyn")            # szerokie stalowe drzwi magazynu
    w, h = 1.6, 2.45
    g.box(-.028, .028, 0, h, -w / 2, w / 2, "@tk_szary")
    for f in (a, b):
        f.o = f.o + f.n * .008
        s = f.u[2]
        F.rb(f, -w / 2 + .03, w / 2 - .03, .02, .50, 0, .005, "@stal", .003)
        for v in (.95, 1.75):
            F.rb(f, -w / 2 + .10, w / 2 - .10, v - .30, v + .30, -.002, .010, "@tk_szary", .008)
        q = s * (w / 2 - .12)
        F.sweep(g, [f.P(q, .95, .055), f.P(q, 1.35, .055)], .014, "@bl_czarna", 12)
        for v in (.98, 1.32):
            F.lathe(g, f.P(q, v, 0), f.n, [(.010, 0), (.010, .055)], "@bl_czarna", 10)
        g.decal_on(f, 0, 1.42, .62, .62, 10, 0, .012, "galeria")
    g.write(f"{OUT}/drzwi_magazyn.glb")
    g, a, b = leaf_base("drzwi_zaplecze")            # szerokie drzwi na zaplecze klubu
    w, h = 1.6, 2.45
    g.box(-.028, .028, 0, h, -w / 2, w / 2, "@bl_czerwona")
    for f in (a, b):
        f.o = f.o + f.n * .008
        s = f.u[2]
        F.rb(f, -w / 2 + .03, w / 2 - .03, .02, .50, 0, .005, "@stal", .003)
        for v in (.95, 1.75):
            F.rb(f, -w / 2 + .10, w / 2 - .10, v - .30, v + .30, -.002, .010, "@bl_czerwona", .008)
        q = s * (w / 2 - .12)
        F.sweep(g, [f.P(q, .95, .055), f.P(q, 1.35, .055)], .014, "@bl_czarna", 12)
        for v in (.98, 1.32):
            F.lathe(g, f.P(q, v, 0), f.n, [(.010, 0), (.010, .055)], "@bl_czarna", 10)
        g.decal_on(f, 0, 1.42, .62, .62, 8, 0, .012, "klub")
    g.write(f"{OUT}/drzwi_zaplecze.glb")
    g, a, b = leaf_base("drzwi_klub")               # czarna pikowana skóra, bulaj i neonowa klamka
    w, h = 1.50, 2.33
    g.box(-.022, .022, 0, h, -w / 2, w / 2, "@bl_czarna")
    for f in (a, b):
        s = f.u[2]
        padded(f, w, h, "@sk_czarna")
        F.lathe(g, f.P(0, 1.62, .020), f.n, [(.225, 0), (.225, .030), (.205, .040), (.185, .034), (.180, .022)], "@zloto", 36)
        F.lathe(g, f.P(0, 1.62, .040), f.n, [(.184, 0), (0, .002)], "@neon_fiolet", 32)
        q = s * (w / 2 - .13)
        F.sweep(g, [f.P(q, .70, .085), f.P(q, 1.30, .085)], .017, "@zloto", 14)
        for v in (.76, 1.24):
            F.lathe(g, f.P(q, v, .02), f.n, [(.012, 0), (.012, .065)], "@zloto", 10)
    g.write(f"{OUT}/drzwi_klub.glb")


def run(g, x0, x1, za, zb, ya, yb, n, inner, tread="@lastryko", rail=True, closed=False):
    """Bieg schodów wzdłuż Z w dowolną stronę, z sufitem od spodu, policzkiem i żelazną balustradą.
    inner = "x0" / "x1": strona duszy klatki."""
    s = 1 if zb > za else -1
    d, r = (zb - za) / n, (yb - ya) / n
    xi, side = (x0, -1) if inner == "x0" else (x1, 1)
    k = (yb - ya) / (zb - za)
    sof = lambda z: ya + k * (z - za) - .17
    for i in range(n):
        z0, z1, top = za + i * d, za + (i + 1) * d, ya + (i + 1) * r
        lo, hi = sorted((z0 - s * .025, z1))
        g.soft_hexa([[[V(a, b, e) for e in (lo, hi)] for b in (top - .035, top)] for a in (x0, x1)], tread, b=.009)
        g.poly([V(x0, top - r, z0), V(x1, top - r, z0), V(x1, top - .035, z0), V(x0, top - .035, z0)], ST.get("riser", "@listwa_biala"), V(0, 0, -s))
        b0, b1 = (ya, ya) if closed else (sof(z0), sof(z1))
        g.poly([V(xi, b0, z0), V(xi, b1, z1), V(xi, top - .035, z1), V(xi, top - .035, z0)], ST["la"] if closed else ST.get("riser", "@listwa_biala"), V(side, 0, 0))
        g.box(*sorted((xi - side * .10, xi - side * .02)), top, top + .004, min(z0, z1) + .02, max(z0, z1) - .02, ST["pas"], "b", skip=("y0",))
    if not closed:
        g.poly([V(x0, sof(za), za), V(x1, sof(za), za), V(x1, sof(zb), zb), V(x0, sof(zb), zb)], ST.get("soffit", "@sufit"), V(0, -1, 0))
    dz, dy = zb - za, yb - ya
    ln, a = math.hypot(dz, dy), math.atan2(dy, abs(dz)) * s
    up = V(0, math.cos(a), -math.sin(a))
    c = V((x0 + x1) / 2, (ya + yb) / 2, (za + zb) / 2 - d / 2)
    g.ramps.append(("Schody", c - up * .1, (x1 - x0, .2, ln), a, 0.0))
    g.boxes.append(("SchodyGora", x0, x1, yb - .2, yb, *sorted((zb - d * .5, zb + s * .02))))
    if closed:
        for i in range(12):      # sięgają w głąb pochylni, bez szpar w ściance (jak walkin.stairs)
            h = k * (dz * i / 12) + r / 2 - .04
            if h > .04:
                g.boxes.append(("PodSchodami", x0, x1, ya, ya + h, *sorted((za + dz * i / 12, za + dz * (i + 1) / 12))))
    if rail:
        x = xi - side * .06
        hand = lambda z: ya + r + k * (z - za) + .90
        F.sweep(g, [V(x, hand(za) , za), V(x, hand(zb), zb)], .030, ST["hand"], 12)
        F.sweep(g, [V(x, hand(za) - .06, za), V(x, hand(zb) - .06, zb)], .010, ST["iron"], 6)
        for i in range(n):
            for q in (.25, .75):
                z = za + (i + q) * d
                b = ya + (i + 1) * r
                g.box(x - .008, x + .008, b, hand(z) - .055, z - .008, z + .008, ST["iron"])
                m = b + .45
                if q < .5:
                    g.box(x - .015, x + .015, m - .03, m + .03, z - .015, z + .015, ST["iron"])
                else:
                    for e in (-1, 1):
                        F.sweep(g, [V(x, m + e * .10, z), V(x, m + e * .16, z + .035), V(x, m + e * .215, z + .012), V(x, m + e * .18, z - .012)], .005, ST["iron"], 5)
        g.ramps.append(("Porecz", V(x, (hand(za) + hand(zb)) / 2 - .43, (za + zb) / 2), (.05, .82 * math.cos(a), ln), a, 0.0))


def post(g, x, z, y, h=1.08):
    F.lathe(g, (x, y, z), (0, 1, 0), [(.040, 0), (.040, .05), (.022, .07), (.022, h - .12), (.034, h - .10), (.034, h - .06), (.020, h - .04)], ST["iron"], 12)
    F.lathe(g, (x, y + h - .04, z), (0, 1, 0), [(.020, 0), (.046, .03), (.050, .055), (.036, .085), (0, .098)], ST["hand"], 16)


def iron(g, a, b, y, h=1.0):
    """Prosty odcinek żelaznej balustrady, z kolizją."""
    A, B = V(a[0], y, a[1]), V(b[0], y, b[1])
    n = max(2, int(np.linalg.norm(B - A) / .14))
    F.sweep(g, [A + V(0, h, 0), B + V(0, h, 0)], .030, ST["hand"], 12)
    for v in (h - .06, .08):
        F.sweep(g, [A + V(0, v, 0), B + V(0, v, 0)], .010, ST["iron"], 6)
    for i in range(1, n):
        p = A + (B - A) * i / n
        g.box(p[0] - .008, p[0] + .008, y + .08, y + h - .05, p[2] - .008, p[2] + .008, ST["iron"])
        g.box(p[0] - .015, p[0] + .015, y + .42, y + .48, p[2] - .015, p[2] + .015, ST["iron"])
    x0, x1 = sorted((a[0], b[0])); z0, z1 = sorted((a[1], b[1]))
    g.boxes.append(("Balustrada", x0 - .03, x1 + .03, y, y + h, z0 - .03, z1 + .03))


MOODS = {"babcia": (0, (2,), "sas_dab"), "nerwus": (1, (3, 6, 10), "sas_skora"), "plotkarz": (2, (5, 8, 4, 0), "sas_dzieci")}
PAPERS = ("@tapeta_retro", "@tapeta_prl", "@tapeta_ona", "@tapeta_on")


def neighbour_hole(g, c, side, z, y):
    """Otwór na drzwi sąsiada; przed rysowaniem ścian klatki."""
    g.openings.append(Open("x", c - side * .03, z - .53, z + .53, y, y + 2.12, "arch", .06))


def neighbour(g, c, side, z, y, who, seed):
    """Drzwi sąsiada, które się uchylają (NosyNeighbour): ościeżnica, dzwonek, wycieraczka, a za nimi płytki przedpokój. who = klucz MOODS."""
    mood, kinds, leaf = MOODS[who]
    f = Facade(g, V(c, y, z), V(side, 0, 0), 1, 0, 3, "@stolarka_biala")
    w, h = 1.0, 2.1
    fr = "@stolarka_biala" if mood == 2 else "@drewno_mahon"
    for a, b, v0, v1 in ((-w / 2 - .10, -w / 2, 0, h + .10), (w / 2, w / 2 + .10, 0, h + .10), (-w / 2, w / 2, h, h + .10)):
        F.rb(f, a, b, v0, v1, -.06, .045, fr, .008)
    x0, x1 = sorted((c - side * .06, c - side * 1.22)); pap = PAPERS[seed % 4]
    for zz, sd in ((z - .74, 1), (z + .74, -1)):
        g.plane("z", zz, x0, x1, y, y + 2.45, sd, [(0, pap)], [])
    g.plane("x", c - side * 1.22, z - .74, z + .74, y, y + 2.45, side, [(0, pap)], [])
    hs = g.holes_on("x", c, z - .74, z + .74, y, y + 2.45); g.plane("x", c - side * .06, z - .74, z + .74, y, y + 2.45, -side, [(0, pap)], hs)
    for v, n in ((y + .001, 1), (y + 2.45, -1)):
        g.poly([V(x0, v, z - .74), V(x1, v, z - .74), V(x1, v, z + .74), V(x0, v, z + .74)], "@podloga_stara" if n > 0 else "@sufit", V(0, n, 0))
    g.boxes.append((f"Sasiad{seed}", min(c, c - side * .10), max(c, c - side * .10), y, y + 2.12, z - .53, z + .53))
    e = 1 if seed % 2 else -1
    F.rb(f, e * .68 - .035, e * .68 + .035, 1.24, 1.34, 0, .022, "@bl_biala", .008)                  # dzwonek
    F.lathe(g, f.P(e * .68, 1.29, .022), f.n, [(.014, 0), (.012, .007), (0, .009)], "@bl_czerwona" if seed % 3 == 0 else "@czarny", 12)
    col = ("@tk_bordo", "@tk_zielen", "@tk_musztarda", "@tk_granat")[seed % 4]                       # wycieraczka
    p = f.P(0, 0, .42)
    g.soft_hexa([[[V(p[0] + a, y + b, p[2] + d) for d in (-.36, .36)] for b in (0, .016)] for a in (-.21, .21)], col, b=.005)
    for d in (-.31, .31):
        g.box(p[0] - .18, p[0] + .18, y + .016, y + .018, p[2] + d - .012, p[2] + d + .012, "@tk_krem", "b", skip=("y0",))
    n = len(getattr(g, "nosy", [])); uid = 71590040 + n + (0 if ST["lift"] else 20)
    g.nosy = getattr(g, "nosy", []) + [node(f"Sasiad{n + 1}", "Node3D", uid, "nosy", c, y, z, 90 if side > 0 else -90, f'leaf = ExtResource("{leaf}")\nchain = ExtResource("lancuch")\nslipper = ExtResource("kapec")\ninside = ExtResource("przedpokoj")\nmood = {mood}\nkinds = PackedInt32Array({", ".join(map(str, kinds))})\nkey = {seed}\n')]


def stair_scripts():
    return {"nosy": "res://scripts/houses/nosy_neighbour.gd"} | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in (("sas_dab", "sasiad_dab"), ("sas_skora", "sasiad_skora"), ("sas_dzieci", "sasiad_dzieci"), ("lancuch", "lancuch"), ("kapec", "kapec"), ("przedpokoj", "sasiad_przedpokoj"))}


def lift_parts():
    """Kabina windy (0 = próg, w głąb +X) i jedno skrzydło drzwi szybu (0 = środek otworu, w stronę +Z)."""
    g = Walk("winda_kabina")
    d, h, w = 1.86, 2.30, .85
    lam, st = "@laminat", "@stal"
    g.poly([V(0, 0, -w), V(d, 0, -w), V(d, 0, w), V(0, 0, w)], "@linoleum", V(0, 1, 0))
    g.box(-.012, .05, -.03, .004, -w, w, st, "b")
    g.poly([V(0, h, -w), V(d, h, -w), V(d, h, w), V(0, h, w)], "@bl_biala", V(0, -1, 0))
    walls = [Facade(g, V(d / 2, 0, -w), V(0, 0, 1), 1, 0, 3, lam), Facade(g, V(d / 2, 0, w), V(0, 0, -1), 1, 0, 3, lam), Facade(g, V(d, 0, 0), V(-1, 0, 0), 1, 0, 3, lam)]
    for f, ww in zip(walls, (d, d, 2 * w)):
        f.quad(-ww / 2, ww / 2, 0, h, 0, lam)
        n = 3
        for i in range(n):
            u = -ww / 2 + ww * i / n
            F.rb(f, u + .012, u + ww / n - .012, .16, 1.00, 0, .012, lam, .006); F.rb(f, u + .012, u + ww / n - .012, 1.04, h - .06, 0, .012, lam, .006)
        F.rb(f, -ww / 2, ww / 2, .0, .14, 0, .016, "@guma", .004)
        for v in (1.02,):
            F.rb(f, -ww / 2, ww / 2, v - .014, v + .014, 0, .018, st, .004)
    for x, z in ((.0, -w), (.0, w), (d - .03, -w), (d - .03, w)):          # stalowe narożniki
        g.box(x, x + .03, 0, h, min(z, z - .03 * np.sign(z)), max(z, z - .03 * np.sign(z)), st)
    for f, ww in ((walls[0], d), (walls[2], 2 * w)):                       # poręcz
        F.sweep(g, [f.P(-ww / 2 + .12, .92, .075), f.P(ww / 2 - .12, .92, .075)], .016, "@chrom", 12)
        for u in (-ww / 2 + .18, 0, ww / 2 - .18):
            F.sweep(g, [f.P(u, .92, .01), f.P(u, .92, .075)], .009, "@chrom", 8)
    f = walls[2]
    F.rb(f, -.42, .42, 1.14, 2.02, 0, .022, st, .008); f.quad(-.39, .39, 1.17, 1.99, .024, "@chrom")
    for v0, v1, u0, u1 in ((1.62, 1.70, -.30, .05), (1.40, 1.46, .02, .30)):   # odblask
        g.poly([f.P(u0, v0, .025), f.P(u0 + .06, v0, .025), f.P(u1, v1 + .2, .025), f.P(u1 - .06, v1 + .2, .025)], "@papier", f.n)
    # panel z guzikami: jak Lift.button_at
    f = Facade(g, V(.42, 0, w), V(0, 0, -1), 1, 0, 3, st)
    F.rb(f, -.13, .13, .86, 1.92, .010, .026, st, .010)
    F.rb(f, -.115, .115, 1.69, 1.83, .024, .034, "@bl_czarna", .006)
    for i in range(5):
        v = .98 + i * .13
        F.lathe(g, f.P(0, v, .026), f.n, [(.044, 0), (.042, .006), (.034, .009), (.031, .020), (0, .023)], "@bl_biala" if i else "@bl_czerwona", 22)
        g.decal_on(f, 0, v - .026, .052, .052, i, 0, .051, "blok")
    F.lathe(g, f.P(0, .905, .026), f.n, [(.018, 0), (.016, .008), (0, .011)], "@tasma", 14)
    for i in range(5):
        f.box(-.06, .06, 1.60 + i * .014, 1.606 + i * .014, .026, .029, "@czarny")
    for u in (-.115, .115):
        for v in (.875, 1.905):
            F.lathe(g, f.P(u, v, .026), f.n, [(.007, 0), (0, .004)], "@zeliwo", 8)
    F.rb(f, .16, .27, 1.02, 1.05, .010, .022, "@czarny", .004)                                              # przypalony kawałek
    f = walls[1]
    g.decal_on(f, .10, 1.22, .46, .46, 5, 0, .016, "blok"); g.decal_on(f, -.52, 1.30, .42, .42, 7, .04, .016, "blok")
    f = walls[0]
    g.decal_on(f, -.35, 1.28, .50, .50, 8, -.03, .016, "blok"); g.decal_on(f, .45, 1.40, .30, .30, 9, .06, .016, "blok"); g.decal_on(f, .28, 1.16, .30, .30, 9, .06, .016, "klatka")
    F.rb(walls[2], -.01, .01, .3, .31, 0, .001, lam, .0005)
    g.box(d / 2 - .34, d / 2 + .34, h - .045, h, -.20, .20, st); g.box(d / 2 - .30, d / 2 + .30, h - .05, h - .044, -.16, .16, "@swiatlo")
    for i in range(9):                                                                                      # kratka lampy
        g.box(d / 2 - .29 + i * .0725, d / 2 - .284 + i * .0725, h - .062, h - .046, -.17, .17, st)
    g.write(f"{OUT}/winda_kabina.glb")
    g = Walk("winda_drzwi")
    g.box(-.022, .022, .004, 2.135, 0, .58, "@bl_niebieska")
    for sg in (-1, 1):
        f = Facade(g, V(sg * .022, 0, .29), V(sg, 0, 0), 1, 0, 3, "@bl_niebieska")
        q = f.u[2]
        F.rb(f, -.24, .24, .10, .86, 0, .008, "@bl_niebieska", .006); F.rb(f, -.24, .24, 1.72, 2.06, 0, .008, "@bl_niebieska", .006)
        F.rb(f, -.10, .10, .98, 1.62, 0, .010, "@stal", .010); f.quad(-.075, .075, 1.005, 1.595, .011, "@ekran")
        F.rb(f, -.29, .29, .004, .085, 0, .005, "@stal", .003)
        F.rb(f, *sorted((q * -.288, q * -.262)), .09, 2.13, 0, .010, "@guma", .003)
    g.write(f"{OUT}/winda_drzwi.glb")


def winda():
    """Blok z wielkiej płyty: loggie, klatka z windą na 400 kg i M-4 na czwartym piętrze."""
    ST.update(NEW)
    lift_parts()
    g = Walk("winda")
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    Y = [.15, 3.15, 6.15, 9.15, 12.15]
    ct, H, sx = 14.85, 15.25, 2.86
    m = g.mass(x0, x1, z0, z1, 0, H + .5, "panel")
    n, s = m.n, m.s
    for f in (n, s, m.e, m.w):
        f.zone(0, "plaster2"); f.zone(Y[1] - .25, "panel")
    n.door(-sx, 1.3, 2.35, Y[0], light=.35, fr="frame_dark", rev="concrete", sur=None, leaf="drzwi_kamienica", hinge=1, canopy="concrete", name="Brama", mat=False); door_ramp(g, sx, z0, 1.3 + .3, Y[0])
    n.box(-sx + .92, -sx + 1.24, 1.15, 1.70, 0, .07, "metal_light", "d")              # domofon
    for j in range(5):
        for i in range(2):
            n.box(-sx + .98 + i * .10, -sx + 1.04 + i * .10, 1.21 + j * .065, 1.25 + j * .065, .07, .08, "frame_dark", "d")
    g.decal_on(n, -sx - 1.25, 1.95, .60, .60, 10, 0, .012, "blok"); g.decal_on(n, -sx - 1.25, 1.10, .52, .52, 15, 0, .012, "blok")
    X = [-7.05, -4.60, -2.05, .12, sx, 5.35, 7.45]
    k = dict(fr="frame_white", sill="concrete")
    pal = ["plaster2", "door", "white", "corr", "plaster2"]
    for lv, y in enumerate(Y):
        for i, x in enumerate(X):
            real = i == 4 or (lv == 4 and x < 1.5)
            if i == 4:
                if lv:
                    n.win(-x, y + .95, 1.0, 1.35, **k)
                continue
            w = 1.6 if i in (0, 5, 6) else 1.25
            if lv == 0:
                Facade.win(n, -x, y + .95, w, 1.35, nx=2, **k)
                n.grille(-x, y + .95, w, 1.35) if hasattr(n, "grille") else None
            elif i in (1, 6):
                n.balcony(-x, y + .02, 2.3, 1.0, "solid", panel=pal[(lv * 2 + i) % 5], junk=(lv + i) % 3 != 0, door=False)
                n.win(-x, y + .85, w, 1.42, nx=2, **k) if real else (Facade.win(n, -x - .35, y + .1, .85, 2.1, nx=1, fr="frame_white", sill=None), Facade.win(n, -x + .50, y + .85, .8, 1.35, nx=1, fr="frame_white", sill=None))
            else:
                (n.win if real else lambda *q, **kw: Facade.win(n, *q, **kw))(-x, y + .85, w, 1.42, nx=2, **k)
        for f in (n, s, m.e, m.w):
            if lv:
                f.band(y - .13, .05, .015, "concrete", ext=False)
        for x, w, h, v in ((-7.30, 1.5, 1.4, .85), (-5.00, 1.25, 1.4, .85), (-2.46, .7, .7, 1.50), (.12, 1.10, 1.35, .95), (6.9, 1.6, 1.4, .85)):
            (s.win if lv == 4 and x < 1.5 else lambda *q, **kw: Facade.win(s, *q, **kw))(x, y + v, w, h, nx=2 if w > 1 else 1, **k)
        if lv < 4:
            s.win(sx, y + 1.5 + .95, 1.0, 1.25, **k)
    for x in (-5.98, -.98, 1.40, 4.32):                                                 # styki płyt
        n.box(-x - .025, -x + .025, Y[1] - .2, H + .3, 0, .012, "concrete", back=False); s.box(x - .025, x + .025, Y[1] - .2, H + .3, 0, .012, "concrete", back=False)
    for f in (n, s, m.e, m.w):
        f.band(H + .32, .20, .06, "concrete")
    for q in (m.e, m.w):
        q.poster(0, 1.0, 2.2)
    g.decal_on(m.w, 0, 9.0, 3.2, 3.2, 10, 0, .012, "blok"); g.decal_on(m.e, 0, 9.0, 3.2, 3.2, 10, 0, .012, "blok")
    g.flat(x0, x1, z0, z1, H, .5, "panel")
    g.stairhead(5.35, -1.2, H, 2.6, 2.4, 2.5, "plaster2")                               # maszynownia
    for x in (-7.2, -3.0, .4, 7.9):
        g.vent(x, 1.8, H, .7, .16)
    g.antenna(-5.2, 1.4, H, 2.8); g.antenna(1.6, 3.2, H, 2.2); g.dish((-4.0, H + .85, -2.2), (.3, .5, -.9)); g.skylight(sx, 1.6, H)
    s.pipe(-4.0, .1, H - .1); s.pipe(4.9, .1, H - .1)
    staircase(g, sx, z0, z1, Y, ct)
    parrot = flat_m4(g, x0, z0, z1, Y[4], ct)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/winda.glb")
    g.mission = {"mission_title": "Elevator, As Is", "mission_pay": 1.2, "mission_time": 1.15, "district": 1,
                 "mission_text": "The elevator works. Up to 400 kilos, then it stops between floors and sulks. The piano weighs 250, so do the math. On three they give you lemonade, on two they throw slippers."}
    lift = ('[node name="Winda" type="Node3D" parent="Shell" unique_id=71530022]\n'
            f'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {sx + 1.36:g}, {Y[0]:g}, -1.32)\nscript = ExtResource("lift")\n'
            f'floors = PackedFloat32Array({", ".join(f"{y - Y[0]:g}" for y in Y)})\n')
    voice = node("GlosWindy", "Node3D", 71590030, "glos", 0, 0, 0, 0, "")
    g.scene(f"{SCN}/winda.tscn", RES + "winda.glb", "blok z windą", (4, 0, 6, 17), 17.8, weight=1.0, extra=[lift, voice] + parrot + g.nosy, scripts={"lift": "res://scripts/houses/lift.gd", "glos": "res://scripts/houses/lift_voice.gd", "head": "res://scripts/houses/turning_head.gd"}
            | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in (("papuga", "papuga"), ("dziob", "papuga_dziob"))} | stair_scripts())
    ST.update(OLD)


def flat_m4(g, x0, z0, z1, y, c):
    """M-4 po cioci: tapeta w koła, boazeria w przedpokoju, meblościanka i fortepian na środku."""
    X0, X1, Z0, Z1 = x0 + T, 1.30, z0 + T, z1 - T
    xa, xb, za, zb, xc, xd, h = -1.16, -5.98, -.32, 1.50, -1.16, -3.30, .06
    pk = "@podloga_parkiet"
    g.arch("x", xa, -2.20, -.62, y, y + 2.25)
    g.inner_door("DrzwiKuchnia", "z", za, .50, y, w=1.10, hinge=-1, swing=1)
    g.inner_door("DrzwiPokojDziecka", "x", xb, .55, y, w=.95, hinge=1, swing=-1)
    g.inner_door("DrzwiSypialnia", "z", zb, -5.35, y, w=.95, hinge=-1, swing=1)
    g.inner_door("DrzwiLazienka", "z", zb, -2.10, y, w=.9, hinge=-1, swing=1, leaf="drzwi_lazienka")
    g.room(R4(xa + h, X1, Z0, za - h), y, c, "@sciana_krem", "@linoleum", lower=(1.30, "@boazeria"))
    g.room(R4(xa + h, X1, za + h, Z1), y, c, "@sciana_zielen", "@plytki_szachownica")
    g.room(R4(xb + h, xa - h, Z0, zb - h), y, c, "@tapeta_prl", pk)
    g.room(R4(X0, xb - h, Z0, zb - h), y, c, "@sciana_granat", "@wykladzina")
    g.room(R4(X0, xd - h, zb + h, Z1), y, c, "@tapeta_retro", pk)
    g.room(R4(xd + h, xc - h, zb + h, Z1), y, c, "@sciana_biala", "@plytki_wzor", lower=(1.50, "@plytki_metro"))
    thresholds(g)
    g.slab(x0 + .05, X1 + .1, y - .2, y, z0 + .05, z1 - .05, name="Podloga")
    g.slab(x0 + .05, X1 + .1, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    kitchen(g, xa + h, Z1, y, [("zlew", .75), ("szuflady", .32), ("plyta", .55)], top="@blat_kamien", win=(-.45, .70, .95 - .04))
    toilet(g, "SedesBlok", -1.62, y, Z1 - .37, 180)
    g.prop("UmywalkaBlok", "res://nowe_assety/sink_pedestal.glb", xc - h - .27, y, 2.55, 270, .95); mirror(g, "x", xc - h, -1, 2.55, y + 1.32, .5, .65)
    for x, w in ((-7.05, 1.4), (-4.60, 1.1), (-2.05, 1.1), (.12, .9)):
        g.radiator("z", Z0, 1, x, y, w)
    for x in (-7.30, -5.0):
        g.radiator("z", Z1, -1, x, y, 1.1)
    for a in (("z", Z0, 1, -7.05, y + 2.42, 2.2), ("z", Z0, 1, -4.60, y + 2.42, 1.8), ("z", Z0, 1, -2.05, y + 2.42, 1.6), ("z", Z1, -1, -7.30, y + 2.40, 2.0), ("z", Z1, -1, -5.0, y + 2.40, 1.7)):
        curtain_rod(g, *a)
    for n, x, z, e, r, st in (("Salon", -3.55, -.55, 1.5, 5.2, "wisz"), ("Dziecko", -7.35, -.55, 1.3, 4.6, "klosz"), ("Przedpokoj", .1, -1.45, 1.1, 4.0, "klosz"), ("Kuchnia", .1, 1.9, 1.4, 4.6, "klosz"), ("Lazienka", -2.2, 2.9, 1.0, 3.4, "klosz"), ("Sypialnia", -6.0, 2.85, 1.3, 4.6, "wisz")):
        g.light("Lampa" + n, x, c, z, e, r, (1, .88, .70), style=st)
    for a in (("x", X1, -1, -.62, y, 2), ("z", za + h, 1, 1.16, y), ("x", xa - h, -1, -.42, y), ("z", zb + h, 1, -4.74, y), ("x", xb - h, -1, -.12, y), ("z", zb - h, -1, -1.42, y)):
        g.switch(*a[:5], *(a[5:] or (1,)))
    for a in (("x", xb + h, 1, -2.2, y), ("x", X0, 1, -2.1, y), ("x", X0, 1, 2.0, y), ("z", Z1, -1, -4.0, y), ("x", X1, -1, 1.0, y)):
        g.socket(*a)
    g.ghost("x", xd - h, -1, 3.2, y + 1.4, .6, .45)      # po telewizorze zabranym przez kuzyna
    D = lambda *a: g.decal(*a[:-1], a[-1], .006, "blok")
    g.decal("x", X0, 1, 1.12, y + .62, .26, .26, 9, -.06, .006, "blok")
    g.decal("x", X1, -1, 2.55, y + 1.36, .50, .50, 6)
    q = g.slot
    # duży pokój
    q("Fortepian", "m_fortepian", -3.75, y, -.95, 180)
    q("Mebloscianka", "m_mebloscianka", xb + h + .245, y, -1.30, 90)
    q("Wersalka", "m_wersalka", -3.72, y, zb - h - .47, 180)
    q("Akordeon", "m_akordeon", -6.38, y, -.85, 90)
    q("Kwietnik", "m_kwietnik", -5.02, y, -2.02, 20)
    q("FotelBlok", "m_fotel", -1.76, y, -.08, 270, only=("fotel_rozkladany",))
    # pokój dziecka, które ma 34 lata
    q("BiurkoDziecka", "biurko_drewniane", X0 + .45, y, -1.70, 90); q("KomputerDziecka", "komputer", X0 + .45, y, -1.70, 90, "BiurkoDziecka")
    q("FotelBiurowy", "fotel_biurowy", -7.40, y, -1.55, 250)
    q("RegalDziecka", "m_regal", X0 + .20, y, -.35, 90)
    q("GitaraDziecka", "m_gitara", -6.40, y, -2.15)
    q("GlosnikDziecka", "sprzet_audio", X0 + .30, y, .55, 90)
    q("KartonDziecka", "pudlo", -7.0, y, 1.10, 180, only=("box_taped",)); q("KartonDziecka2", "pudlo", -7.0, y, 1.10, 180, "KartonDziecka", only=("box_taped",))
    # sypialnia
    q("Lozko", "m_lozko", X0 + 1.10, y, 2.95, 90)
    q("Szafa", "m_szafa", -4.12, y, zb + h + .36, 0)
    q("Komoda", "m_komoda", -3.92, y, Z1 - .30, 180); q("TelewizorStary", "telewizor_stary", -3.92, y, Z1 - .30, 180, "Komoda")
    q("Dywan", "dywan", -2.72, y, -2.12, 0)
    q("Walizka", "m_walizka", -5.95, y, 3.72, 0)
    # kuchnia, łazienka, przedpokój
    q("Frania", "m_frania", xd + h + .36, y, 3.70, 90)
    q("Lodowka", "m_lodowka", X1 - .42, y, Z1 - .42, 180)
    q("StolKuchnia", "m_stol", X1 - .56, y, 1.30, 90); q("Krzeslo1", "m_krzeslo", -.02, y, .95, 90); q("Krzeslo2", "m_krzeslo", -.02, y, 1.62, 90)
    q("Sloiki", "m_sloiki", 1.0, y, 2.75, 270)
    q("Rower", "m_rower", .10, y, -2.12, 90)
    q("Parasole", "m_parasole", -.90, y, -.58)
    q("Gazety", "m_gazety", 1.02, y, -.56, 0)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]
    kx, kz = -1.55, -2.18; C_ = frame((kx, y, kz), -30)                    # papuga po cioci przy oknie salonu
    with rek(g, "blok_klatka") as k_:
        SC.cage(k_, C_)
    g.boxes.append(("KlatkaPapugi", kx - .24, kx + .24, y, y + 1.70, kz - .24, kz + .24)); g.decal("x", xa - h, -1, -2.38, y + 1.30, .32, .32, 8, .03, .010, "klatka2")
    return [node("Papuga", "Area3D", 71590031, "head", *C_(0, 1.285, .0), -30, head_of("papuga", "dziob", "Talk to the parrot", ["\"Stanley! Shoes!\" Just like Auntie.", "\"Under the sofa! Under the sofa!\" There's nothing there. Not anymore.", "\"Piano's not paid for! SQUAWK!\"", "\"Who's pretty? Not you.\"", "It whistled the bugle call. It stopped where it always stops.", "\"The elevator's a thief! SQUAWK!\""], 'jaw_at = Vector3(0, 0.236, 0.072)\nsound = "items/skrzek"\npitch = 1.3\nbox = Vector3(0.5, 0.7, 0.5)\nbox_at = Vector3(0, 0.1, 0)\nlimit = 1.3\nidle = Vector2(0.35, 0.05)\nchew = 0.6\n'))]


def modern_door(g, f, cell, seed):
    """Zamknięte drzwi sąsiedniej klitki: gładkie skrzydło, zamek na kod, tabliczka z metrażem."""
    w, h = .95, 2.1
    for a, b, v0, v1 in ((-w / 2 - .06, -w / 2, 0, h + .06), (w / 2, w / 2 + .06, 0, h + .06), (-w / 2, w / 2, h, h + .06)):
        F.rb(f, a, b, v0, v1, 0, .030, "@bl_czarna", .005)
    F.rb(f, -w / 2, w / 2, .01, h, 0, .016, "@drewno_jasne", .004)
    for v in (.55, 1.05, 1.55):
        f.box(-w / 2, w / 2, v - .004, v + .004, .012, .0172, "@czarny", "d")
    F.rb(f, .33, .40, .92, 1.16, .014, .036, "@bl_czarna", .008)
    for i in range(3):
        for j in range(3):
            F.lathe(g, f.P(.348 + i * .017, 1.055 + j * .022, .036), f.n, [(.0055, 0), (.004, .003), (0, .003)], "@chrom", 8)
    F.rb(f, .26, .385, .955, .980, .050, .066, "@chrom", .006); F.rb(f, .355, .378, .957, .978, .03, .055, "@chrom", .004)
    g.decal_on(f, 0, 1.36, .30, .30, cell, 0, .020, "mikro")
    g.toy("sasiad", *f.P(0, 1.15, .04), 0 if f.n[2] > 0 else 180, (.95, 1.9, .12))
    p = f.P(0, 0, .30)
    g.soft_hexa([[[V(p[0] + a, p[1] + b, p[2] + d) for d in (-.17, .17)] for b in (0, .014)] for a in (-.30, .30)], ("@tk_szary", "@tk_musztarda", "@tk_granat")[seed % 3], b=.004)
    if seed % 2:                                                                    # paczki, które nie weszły do środka
        q = f.P(-.70 if seed % 4 == 1 else .72, 0, .085)      # płasko pod ścianą, żeby dało się przenieść mebel
        for i, (sx_, sy, sz) in enumerate(((.17, .22, .075), (.13, .16, .065))):
            y = q[1] + sum(((.22,), (.16,))[k][0] for k in range(i))
            g.soft_hexa([[[V(q[0] + a * sx_, y + b * sy, q[2] + d * sz) for d in (-1, 1)] for b in (0, 1)] for a in (-1, 1)], "@karton", b=.008)
            g.box(q[0] - .025, q[0] + .025, y + sy, y + sy + .002, q[2] - sz, q[2] + sz, "@tasma", "b", skip=("y0",))
        g.boxes.append(("Paczki", q[0] - .17, q[0] + .17, q[1], q[1] + .38, q[2] - .075, q[2] + .075))


def mikro():
    """"Nora Residence": aparthotel z klitkami po 9 m². Wąski korytarz, pięcioro drzwi i jedno okno."""
    g = Walk("mikro")
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, H = .15, 3.45, 12.9
    m = g.mass(x0, x1, z0, z1, 0, H + .5, "white")
    n, s = m.n, m.s
    for f in (n, s, m.e, m.w):
        f.zone(0, "metal_dark"); f.zone(3.62, "white")
    # parter: biuro sprzedaży, wejście, witryna z makietą
    n.shop(1.30, 8.55, 2.75, .12, "frame_dark", awning=False, sign=False, sh=.30)
    n.shop(-8.55, -4.60, 2.75, .9, "frame_dark", awning=False, sign=False, sh=.30)
    n.door(-1.9, 1.3, 2.35, y, light=0, fr="frame_dark", rev="metal_dark", sur=None, leaf="drzwi_nowoczesne", hinge=1, canopy="metal_dark", name="Wejscie", mat=False); door_ramp(g, 1.9, z0, 1.3 + .3, y)
    g.decal_on(n, 4.9, 2.55, 2.0, 2.0, 5, 0, .03, "mikro"); g.decal_on(n, -6.6, 2.72, 1.4, 1.4, 15, 0, .03, "mikro"); g.decal_on(n, -.35, 1.15, 1.25, 1.25, 6, 0, .012, "mikro")
    # elewacja: siatka malutkich okien, każde to osobne "mieszkanie", żółte i drewniane ramy
    r = random.Random(8)
    for lv in range(3):
        v = 4.05 + lv * 3.0
        for i in range(9):
            u = -7.92 + i * 1.98
            col = "frame_dark"
            if (i + lv * 2) % 5 == 0:
                n.balcony(u, v - .15, 1.45, .62, "bars", "metal_dark", brackets=False, junk=(i + lv) % 2 == 0, door=False)
                Facade.win(n, u, v + .0, .95, 2.05, nx=1, fr=col, sill=None)
            else:
                Facade.win(n, u, v + .55, 1.12, 1.45, nx=1, fr=col, sill=None)
                if (i * 3 + lv) % 4 == 1:                                        # ramka wykuszowa
                    for a, b, p, q in ((-.70, -.58, .42, 2.12), (.58, .70, .42, 2.12), (-.70, .70, .36, .46), (-.70, .70, 2.06, 2.16)):
                        n.box(u + a, u + b, v + p, v + q, 0, .34, "door_wood")
        for f in (n, m.e, m.w, s):
            f.band(v - .42, .06, .03, "metal_dark", ext=False)
        for i in range(8):
            Facade.win(s, -7.6 + i * 2.17, v + .55, 1.0, 1.35, nx=1, fr="frame_dark", sill=None)
    for f in (n, s, m.e, m.w):
        f.band(H + .30, .22, .10, "metal_dark")
    s.win(-7.10, y + .95, 1.30, 1.45, nx=2, fr="frame_dark", sill=None)          # jedyne prawdziwe okno
    for x in (-4.0, -1.0, 2.0, 5.3, 7.6):
        Facade.win(s, x, y + .95, 1.0, 1.35, nx=1, fr="frame_dark", sill=None)
    n.box(-2.6, 2.6, H + .55, H + .70, -.10, .10, "metal_dark", back=True)      # neon na dachu
    for u in (-2.2, 0, 2.2):
        n.box(u - .04, u + .04, H + .4, H + 2.35, -.05, .02, "metal_dark", back=True)
    n.box(-2.7, 2.7, H + .70, H + 2.55, -.04, .06, "metal_dark", back=True)
    g.decal_on(n, 0, H + .28, 2.70, 2.70, 5, 0, .075, "mikro")
    g.flat(x0, x1, z0, z1, H, .5, "white")
    for x in (-6.8, -4.6, 3.8, 6.4):
        g.hvac(x, 1.6, H, 1.5, 1.0, 1.0)
    g.stairhead(1.0, 2.2, H, 2.2, 2.2, 2.3, "white")
    s.pipe(-5.3, .1, H - .1); s.pipe(4.1, .1, H - .1)
    micro_inside(g, x0, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/mikro.glb")
    g.mission = {"mission_title": "Cozy Studio, 90 Sq Ft", "mission_pay": 1.15, "mission_time": 1.0, "district": 1,
                 "mission_text": "Ninety square feet, and that's with the kitchen, bathroom and living room. Everything has to fit inside. The hallway doesn't count, the neighbor already tried."}
    extra = [f'[node name="Lokator{i}" type="Node3D" parent="Shell" unique_id={71570001 + i}]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {-1.10 - U.COLS[0]:g}, {.15 + v - U.HH + .115:g}, {1.04 + .24:g})\nscript = ExtResource("lokator")\nkey = {i * 7 + 3}\n' for i, v in enumerate(U.ROWS)]
    g.scene(f"{SCN}/mikro.tscn", RES + "mikro.glb", "micro-apartments", (0, 3, 1, 9), 15.6, weight=1.0, extra=extra, scripts={"lokator": "res://scripts/houses/sleeping_tenant.gd"})


def micro_corridor(g, y, c, X0, e, zn, zs):
    """Udogodnienia: kapsuły, siłownia, biblioteka, co-working, pralnia i rowerownia pod sufitem, widok za dolara i prywatna plaża."""
    M = "res://assets/models/meble/"; N_ = "res://nowe_assety/"; W = lambda x: Facade(g, V(x, y, zn), V(0, 0, 1), 1, 0, 3, "@bl_biala")
    f = Facade(g, V(-1.10, y, zs), V(0, 0, -1), 1, 0, 3, "@bl_biala")
    with rek(g, "kapsuly") as q:
        U.capsules(q, Facade(q, f.o, f.n, 1, 0, 3, "@bl_biala"), (("@bl_niebieska", "@tk_musztarda", "@bl_mieta", "@bl_czerwona"), ("@bl_roz", "@bl_mieta", "@tk_fiolet", "@bl_blekit")))
    lo, hi = U.ROWS; C = U.COLS; at = lambda u, v, d: f.P(u, v, d); bed = lambda v: v - U.HH + .115
    for v in U.ROWS:                                           # listwa światła w każdej kapsule
        for i, u in enumerate(C):
            F.rb(f, u - .16, u + .16, v + U.HH - .020, v + U.HH - .006, -.62, -.56, ("@klosz", "@neon_zolty", "@klosz", "@klosz")[i] if v == lo else ("@klosz", "@neon", "@neon_fiolet", "@klosz")[i], .004)
    # dół: 0 śpi lokator, 1 domowe biuro, 2 złota rybka, 3 zapchana kartonami; góra: 0 śpi, 1 dżungla pod lampą, 2 zasłonka, 3 do wynajęcia
    pr = lambda n, sc, u, v, d, yaw, k: (lambda p: g.prop(n, sc, p[0], p[1], p[2], yaw, k, False))(at(u, v, d))
    pr("KapsLaptop", N_ + "laptop_open.glb", C[1] + .02, bed(lo), -.34, 180, .42); pr("KapsLampka", N_ + "table_lamp.glb", C[1] - .29, bed(lo), -.52, 200, .42); pr("KapsGazety", M + "gazety.glb", C[1] + .26, bed(lo), -.72, 160, .8); pr("KapsKawa", N_ + "coffee_machine.glb", C[1] - .22, bed(lo), -.95, 180, .38)
    pr("KapsRybka", M + "akwarium_kula.glb", C[2] - .02, bed(lo) + .02, -.42, 180, 1.05); pr("KapsTv", N_ + "tv_vintage.glb", C[2] + .16, bed(lo), -1.16, 190, .62); pr("KapsMis", M + "lup_teddy.glb", C[2] - .30, bed(lo), -.34, 200, 1.15)
    for i, (u, v, d, yw, k, sc) in enumerate(((-.17, 0, -.36, 4, .46, "box_taped"), (.24, 0, -.34, -9, .38, "box_taped"), (-.16, .40, -.40, 13, .42, "box_open"), (.23, .33, -.38, -6, .44, "pizza_boxes"), (.02, 0, -.92, 20, .62, "box_taped"))):
        pr(f"KapsKarton{i}", N_ + sc + ".glb", C[3] + u, bed(lo) + v, d, 180 + yw, k)
    pr("KapsRadio", N_ + "radio_retro.glb", C[3] + .24, bed(lo) + .53, -.36, 172, .22)
    for i, (u, d, yw, k, sc) in enumerate(((-.24, -.34, 0, .50, "plant_monstera"), (.02, -.30, 40, .34, "plant_succulent"), (.26, -.36, 90, .48, "plant_fern"), (-.10, -.80, 60, .62, "plant_cactus"), (.22, -.90, 10, .60, "plant_monstera"))):
        pr(f"KapsRoslina{i}", N_ + sc + ".glb", C[1] + u, bed(hi), d, yw, k)
    with rek(g, "kapsuly_zaslona") as q:
        fq = Facade(q, f.o, f.n, 1, 0, 3, "@bl_biala"); K_ = U.K; K_.tube(q, [fq.P(C[2] - .41, hi + .385, -.040), fq.P(C[2] + .41, hi + .385, -.040)], .008, "chrom", 9, 2); U.curtain(q, fq, C[2] - .395, C[2] + .395, hi - .345, hi + .39, "tk_fiolet", -.034, .013, 9)
        for i, u in enumerate((-.085, .085)):                  # zza zasłonki wystają kapcie
            U.slipper(q, fq.P(C[2] + u, hi - .335, -.085), f.n * math.cos(u * 3) + f.u * math.sin(u * 3), "tk_pudr")
    for i, (r_, k) in enumerate(((0, 0), (0, 1), (0, 2), (0, 3), (1, 0), (1, 1), (1, 3))):   # klapy z pleksi
        u, v = C[k], U.ROWS[r_]; H = U.loop(U.HW - .004, U.HH - .004, U.R_); g.poly([f.P(u + a, v + b, -.035) for a, b in H], "@szyba", f.n)
        F.rb(f, u + .27, u + .35, v - .018, v + .018, -.034, .012, "@chrom", .006)
    g.decal_on(f, C[2] + .24, hi - .26, .30, .30, 10, -.04, -.004, "mikro2"); g.decal_on(f, C[3], hi - .20, .52, .52, 9, .03, .006, "mikro2");
    fs = Facade(g, V(1.44, y, zs), V(0, 0, -1), 1, 0, 3, "@bl_czarna"); g.decal_on(fs, 0, 1.28, .62, .62, 5, .0, .008, "mikro2"); g.decal_on(fs, .02, .86, .34, .34, 14, .03, .008, "mikro2")
    g.lamps.append(("LampaKapsuly", -.6, y + hi + .2, zs + .75, .55, 1.6, (1, .55, .75))); g.lamps.append(("LampaKapsuly2", -2.1, y + lo + .2, zs + .8, .45, 1.5, (1, .85, .6)))
    g.toy("lokator", *f.P(C[0], hi, .03), 180, (.86, .92, .10)); g.toy("lokator", *f.P(C[0], lo, .03), 180, (.86, .92, .10)); g.toy("rybka", *f.P(C[2], lo, .03), 180, (.86, .92, .10)); g.toy("kapcie", *f.P(C[2], hi, .05), 180, (.86, .92, .12))
    # siłownia na zachodnim końcu
    fg = Facade(g, V(X0, y, (zn + zs) / 2), V(1, 0, 0), 1, 0, 3, "@bl_czarna")
    with rek(g, "mikro_silownia") as q:
        U.gym(q, Facade(q, fg.o, fg.n, 1, 0, 3, "@bl_czarna"))
    g.decal_on(fg, 0, 1.42, .82, .82, 0, 0, .008, "mikro2"); F.rb(fg, -.36, .36, .56, 1.44, 0, .022, "@bl_czarna", .008); fg.quad(-.33, .33, .59, 1.41, .023, "@lustro")
    p = fg.P(.14, .034, .24); g.prop("SilowniaKettle", M + "kettlebell.glb", *p, 90, .80, False); p = fg.P(-.24, .034, .22); g.prop("SilowniaHantel", M + "karma_dla_psa.glb", *p, 80, .48, False)
    g.toy("silka", *fg.P(.12, .22, .24), 90, (.36, .42, .36))
    # biblioteka i co-working
    with rek(g, "mikro_biblioteka") as q:
        U.library(q, Facade(q, V(-5.38, y + 1.12, zn), V(0, 0, 1), 1, 0, 3, "@bl_biala"))
    g.decal_on(W(-5.38), 0, 1.50, .58, .58, 1, -.015, .008, "mikro2"); g.toy("ksiazka", -5.38, y + 1.25, zn + .10, 0, (.60, .34, .20))
    with rek(g, "mikro_coworking") as q:
        U.coworking(q, Facade(q, V(-7.62, y + 1.00, zn), V(0, 0, 1), 1, 0, 3, "@bl_biala"))
    g.prop("CoworkLaptop", N_ + "laptop_open.glb", -7.58, y + 1.032, zn + .115, 0, .30, False); g.decal_on(W(-7.62), 0, 1.36, .58, .58, 2, .015, .008, "mikro2")
    # pralnia i rowerownia: pod sufitem, bo gdzie
    with rek(g, "mikro_pranie") as q:
        U.laundry(q, -5.55, -3.62, (zn + zs) / 2, y + 2.92)
    g.decal_on(W(-3.38), 0, 1.46, .62, .62, 3, .02, .008, "mikro2")
    with rek(g, "mikro_rower") as q:
        U.bike_rack(q, Facade(q, V(.10, y + 2.40, zn), V(0, 0, 1), 1, 0, 3, "@bl_czarna"), .92)
    g.prop("RowerSufit", M + "rower_skladany.glb", .10, y + 2.415, zn + .36, 90, .86, False); g.decal_on(W(.30), 0, 1.36, .62, .62, 4, -.02, .008, "mikro2"); g.decal_on(W(-1.50), 0, 1.33, .50, .50, 11, .02, .008, "mikro2"); g.decal_on(W(-1.98), 0, 1.36, .42, .42, 15, -.03, .008, "mikro2")
    # wschodni koniec: okno z widokiem i plaża
    fe = Facade(g, V(e, y, (zn + zs) / 2 - .10), V(-1, 0, 0), 1, 0, 3, "@bl_biala"); g.decal_on(fe, 0, .985, .80, .97, 7, 0, .012, "mikro2")
    with rek(g, "mikro_widok") as q:
        U.toll_view(q, Facade(q, fe.o, fe.n, 1, 0, 3, "@bl_biala"))
    g.decal_on(fe, 0, 2.02, .66, .66, 6, 0, .008, "mikro2"); g.toy("widok", *fe.P(.0, 1.45, .06), -90, (.95, 1.1, .16))
    with rek(g, "mikro_plaza") as q:
        U.beach_box(q, e - .42, e - .02, zn + .05, zs - .05, y)
    g.decal_on(Facade(g, V(e - .42, y, fe.o[2]), V(-1, 0, 0), 1, 0, 3, "@drewno_jasne"), 0, -.050, .235, .235, 8, 0, .006, "mikro2")


def micro_flat(g, y, X0, X1, Z1, zn):
    """Klitka: zasłona prysznica, toster pod prysznicem, ociekacz, lustro, strefy z taśmy na podłodze."""
    f = Facade(g, V(X1 - .84, y, Z1 - .42), V(-1, 0, 0), 1, 0, 3, "@bl_biala")
    with rek(g, "mikro_zaslona") as q:
        U.curtain(q, Facade(q, f.o, f.n, 1, 0, 3, "@bl_biala"), -.06, .41, .13, 2.03, "tk_musztarda", 0, .034, 6, .12)
    with rek(g, "mikro_prysznic") as q:
        U.shower_stuff(q, Facade(q, V(X1, y + 1.18, Z1 - .46), V(-1, 0, 0), 1, 0, 3, "@bl_biala"))
    with rek(g, "mikro_ociekacz") as q:
        U.dish_rack(q, Facade(q, V(X0 + .40, y + 1.52, Z1), V(0, 0, -1), 1, 0, 3, "@bl_biala"))
    fm = Facade(g, V(X1, y + 1.30, 2.02), V(-1, 0, 0), 1, 0, 3, "@bl_biala")
    with rek(g, "mikro_szafka") as q:
        U.cabinet(q, Facade(q, fm.o, fm.n, 1, 0, 3, "@bl_biala"))
    F.rb(fm, -.18, .165, .03, .47, .113, .118, "@lustro", .003)
    S = lambda x, z, w, cell, t=0.0: g.poly([V(x + a * math.cos(t) - b * math.sin(t), y + .004, z + a * math.sin(t) + b * math.cos(t)) for a, b in ((-w / 2, w / 2), (w / 2, w / 2), (w / 2, -w / 2), (-w / 2, -w / 2))], "@mikro2", V(0, 1, 0),
                                              uv2=[(cell % 4 / 4 + i / 4, (cell // 4 + j) / 4) for i, j in ((0, 1), (1, 1), (1, 0), (0, 0))])
    for a, b, p, q in ((X0 + .98, X0 + 1.01, zn + .85, Z1 - .85), (X0 + 1.01, X1 - .05, Z1 - .98, Z1 - .95)):      # taśma: tu kończy się sypialnia, tu zaczyna SPA
        n = max(1, round(max(b - a, q - p) / .22))
        for i in range(n):
            if b - a > q - p:
                g.box(a + (b - a) * i / n, a + (b - a) * (i + .62) / n, y, y + .003, p, q, "@bl_biala", "d")
            else:
                g.box(a, b, y, y + .003, p + (q - p) * i / n, p + (q - p) * (i + .62) / n, "@bl_biala", "d")
    S(X1 - .72, zn + .62, .62, 12, .04)


def micro_inside(g, x0, z0, z1, y, c):
    X0, Z0, Z1 = x0 + T, z0 + T, z1 - T                     # -8.67, -2.57, 4.17
    h, ux, k0, k1 = .06, -5.67, -.10, 1.10                   # klitka do ux, korytarz k0..k1
    e = 3.70                                                 # koniec korytarza
    # wejście do hallu, hall i korytarz; w ścianie korytarza wnęka na kapsuły
    g.arch("z", k1, -3.17, .97, y, y + 2.43, slot="@bl_czarna")
    g.arch("z", k0, 1.05, 2.75, y, y + 2.45, slot="@bl_czarna")
    g.inner_door("DrzwiKlitka", "z", k1, -6.42, y, w=1.10, h=2.1, hinge=1, swing=1, leaf="drzwi_nowoczesne", slot="@bl_czarna")
    g.room(R4(.30, 3.60, Z0, k0 - h), y, c, "@sciana_grafit", "@plytki_szare")
    g.room(R4(X0, e, k0 + h, k1 - h), y, c, "@sciana_biala", "@wykladzina", lower=(1.10, "@sciana_miod"))
    g.room(R4(X0, ux, k1 + h, Z1), y, c, "@sciana_mieta", "@podloga_panele")
    thresholds(g)
    g.slab(x0 + .05, e + .1, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, e + .1, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    # hall: skrzynki, plan, ławka z hulajnogą, kącik "co-working"
    f = Facade(g, V(.30, y, -1.35), V(1, 0, 0), 1, 0, 3, "@bl_czarna")
    mailboxes(g, f, ("@bl_czarna", "@zolty", "@bl_czarna", "@bl_biala"))
    f = Facade(g, V(3.60, y, -1.35), V(-1, 0, 0), 1, 0, 3, "@bl_czarna")
    F.rb(f, -.50, .50, .98, 2.02, 0, .03, "@bl_czarna", .008); g.decal_on(f, 0, 1.0, 1.0, 1.0, 7, 0, .036, "mikro")
    F.rb(f, -.70, .70, .40, .46, .02, .40, "@drewno_jasne", .012); F.rb(f, -.62, -.56, 0, .40, .06, .36, "@bl_czarna", .006); F.rb(f, .56, .62, 0, .40, .06, .36, "@bl_czarna", .006)
    g.boxes.append(("Lawka", 3.18, 3.60, y, y + .46, -2.05, -.65))
    g.decal("z", k0 - h, -1, .68, y + 1.35, .50, .50, 9, .02, .006, "mikro"); g.decal("z", k0 - h, -1, 3.18, y + 1.40, .50, .50, 13, -.02, .006, "mikro")
    # korytarz: zamknięte klitki, liczniki, ogłoszenia, kinkiety
    for x, cell_, i in ((-4.35, 3, 0), (2.45, 0, 3)):
        modern_door(g, Facade(g, V(x, y, k1 - h), V(0, 0, -1), 1, 0, 3, "@drewno_jasne"), cell_, i)
    fz = Facade(g, V(-6.42, y, k1 - h), V(0, 0, -1), 1, 0, 3, "@drewno_jasne")
    g.decal_on(fz, fz.u[0] * .72, 1.42, .30, .30, 4, 0, .008, "mikro")
    D = lambda x, v, w, cell, t=0.0: g.decal("z", k0 + h, 1, x, y + v, w, w, cell, t, .006, "mikro")
    D(-6.72, 1.30, .60, 6, .02); D(-2.55, 1.35, .60, 8, .04); D(-.42, 1.34, .46, 10, .02); D(-6.02, 1.42, .34, 14)
    micro_corridor(g, y, c, X0, e, k0 + h, k1 - h)
    for x in (-4.72, -4.38, -4.04):                           # liczniki, każdy na swój czajnik
        f = Facade(g, V(x, y, k0 + h), V(0, 0, 1), 1, 0, 3, "@bl_biala")
        F.rb(f, -.13, .13, 1.45, 1.80, 0, .06, "@bl_biala", .010); F.rb(f, -.09, .09, 1.62, 1.75, .056, .064, "@ekran", .004); F.rb(f, -.02, .02, 1.50, 1.56, .056, .066, "@bl_czerwona", .003)
        F.sweep(g, [f.P(0, 1.80, .02), f.P(0, c - y, .02)], .010, "@bl_czarna", 8)
    # klitka: aneks, "SPA" i okno
    kitchen(g, X0, Z1, y, [("zlew", .60), ("plyta", .50)], front="@front_bialy", splash="@plytki_metro", win=None)
    toilet(g, "SedesKlitka", -7.10, y, Z1 - .37, 180)
    g.decal("z", Z1, -1, -6.28, y + 1.62, .34, .34, 11, 0, .006, "mikro")
    X1 = ux
    g.box(X1 - .82, X1, y, y + .09, Z1 - .82, Z1, "@ceramika", "b", skip=("y0",)); g.boxes.append(("Brodzik", X1 - .82, X1, y, y + .09, Z1 - .82, Z1))
    g.box(X1 - .74, X1 - .08, y + .09, y + .092, Z1 - .74, Z1 - .08, "@chrom", "b", skip=("y0",)); F.lathe(g, (X1 - .41, y + .092, Z1 - .41), (0, 1, 0), [(.045, 0), (.040, .004), (0, .002)], "@czarny", 16)
    F.sweep(g, [V(X1 - .10, y + .95, Z1 - .02), V(X1 - .10, y + 2.12, Z1 - .02), V(X1 - .10, y + 2.18, Z1 - .30)], .012, "@chrom", 12)
    F.lathe(g, (X1 - .10, y + 2.18, Z1 - .30), (0, -1, 0), [(.012, 0), (.020, .02), (.085, .05), (.085, .062), (0, .062)], "@chrom", 22)
    F.rb(Facade(g, V(X1 - .10, y, Z1), V(0, 0, -1), 1, 0, 3, "@chrom"), -.09, .09, 1.05, 1.11, 0, .06, "@chrom", .012)
    F.sweep(g, [V(X1 - .84, y + 2.05, Z1), V(X1 - .84, y + 2.05, Z1 - .84), V(X1, y + 2.05, Z1 - .84)], .012, "@chrom", 10)
    micro_flat(g, y, X0, X1, Z1, k1 + h)
    # półka pod sufitem, na wszystko, co się nie zmieściło
    g.soft_hexa([[[V(a, y + b, d) for d in (k1 + h, k1 + h + .42)] for b in (2.42, 2.46)] for a in (X0, ux)], "@drewno_jasne", b=.006)
    g.boxes.append(("Pawlacz", X0, ux, y + 2.42, y + 2.46, k1 + h, k1 + h + .42))
    for x in (X0 + .3, X0 + 1.5, ux - .3):
        g.box(x - .012, x + .012, y + 2.20, y + 2.42, k1 + h, k1 + h + .30, "@bl_czarna")
    g.radiator("x", ux, -1, 2.62, y, .7)
    for a in (("LampaHall", 1.95, -1.35, 1.3, 4.6, "wisz"), ("LampaKorytarz1", -6.6, .5, .8, 3.2, "klosz"), ("LampaKorytarz2", -3.4, .5, .8, 3.2, "klosz"), ("LampaKorytarz3", -.2, .5, .8, 3.2, "klosz"), ("LampaKorytarz4", 3.0, .5, .8, 3.2, "klosz"), ("LampaKlitka", -7.17, 2.55, 1.4, 4.4, "wisz")):
        g.light(a[0], a[1], c, a[2], a[3], a[4], (1, .92, .78), a[5])
    g.switch("x", ux, -1, 1.55, y); g.switch("x", .30, 1, -.42, y); g.switch("z", k0 + h, 1, .78, y)
    g.socket("x", X0, 1, 2.9, y); g.socket("z", k1 + h, 1, -8.3, y); g.socket("x", ux, -1, 1.9, y)
    q = g.slot
    q("Futon", "m_futon", X0 + .47, y, 2.42, 90)
    q("Regal", "m_regal", -8.17, y, k1 + h + .20, 0)
    q("Lodowka", "m_pralkosuszarka", -7.33, y, k1 + h + .37, 0)
    q("Stolik", "m_stolik_skladany", -7.12, y, 2.62, 90)
    q("Laptop", "komputer", -7.12, y, 2.62, 0, "Stolik")
    q("Krzeslo", "m_krzeslo_skladane", -6.42, y, 2.70, 270)
    q("Skladak", "m_rower_skladany", 2.86, y, -1.72, 0)
    q("MonsteraHall", "m_monstera", .92, y, -.72)
    q("Walizka", "m_walizka", -8.15, y + 2.46, k1 + h + .20, 0)
    q("Karton1", "pudlo", -7.35, y + 2.46, k1 + h + .21, 0, only=("box_taped",))
    q("Mikrofalowka", "m_mikrofalowka", X0 + .35, y + .94, Z1 - .30, 180)
    q("Kartony2", "pudlo", 2.95, y, -.62, 0, only=("box_taped",)); q("Kartony3", "pudlo", 2.95, y, -.62, 0, "Kartony2", only=("box_taped",))
    g.zones = [(X0, ux, y - .1, c, k1 + h, Z1)]


def glass_wall(g, z, a0, a1, y, h, gap, n):
    """Ścianka ze szkła w czarnych profilach (wzdłuż X), z przejściem `gap` i odsuniętym skrzydłem."""
    g.arch("z", z, a0, a1, y, y + h, slot="@bl_czarna")
    k = "@bl_czarna"
    f = Facade(g, V(0, y, z), V(0, 0, 1), 1, 0, 3, k)
    f.u = V(1, 0, 0)
    for u0, u1 in ((a0, gap[0]), (gap[1], a1)):
        if u1 - u0 < .1:
            continue
        m = max(1, round((u1 - u0) / 1.2)) if n else 1
        for i in range(m + 1):
            c = min(max(u0 + (u1 - u0) * i / m, u0 + .025), u1 - .025)
            g.box(c - .025, c + .025, y, y + h, z - .035, z + .035, k)
        for v in (0, 1.0, h - .06):
            g.box(u0, u1, y + v, y + v + (.10 if v == 0 else .06 if v > 2 else .04), z - .032, z + .032, k)
        g.poly([V(u0, y + .1, z), V(u1, y + .1, z), V(u1, y + h - .06, z), V(u0, y + h - .06, z)], "@szyba")
        for i in range(int((u1 - u0) / .22)):                        # mleczne kropki, żeby nikt nie wszedł w szybę
            u = u0 + .14 + i * .22
            if u < u1 - .08:
                for q in (.003, -.003):
                    F.lathe(g, (u, y + 1.45, z + q), (0, 0, 1 if q > 0 else -1), [(.022, 0), (0, .001)], "@bl_biala", 10)
        g.boxes.append(("Szklo", u0, u1, y, y + h, z - .035, z + .035))


def ceiling_duct(g, x0, x1, z, y, r=.17):
    """Rura wentylacyjna pod sufitem - bez niej nie ma startupu."""
    F.lathe(g, (x0, y, z), (1, 0, 0), [(0, 0), (r, 0), (r, x1 - x0), (0, x1 - x0)], "@stal", 20)
    n = int((x1 - x0) / 1.2)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        F.lathe(g, (min(x, x1 - .05), y, z), (1, 0, 0), [(r, 0), (r + .018, .005), (r + .018, .045), (r, .05)], "@chrom", 20)
        if i < n:
            g.box(x + .45, x + .75, y - r - .012, y - r + .02, z - .06, z + .06, "@czarny")
            for q in (-.05, 0, .05):
                g.box(x + .47, x + .73, y - r - .018, y - r - .010, z + q - .008, z + q + .008, "@stal")
            g.box(x + .10, x + .115, y + r, y + r + .4, z - .008, z + .008, "@czarny")


def counter(g, x0, x1, z0, z1, y, h, front="@drewno_jasne", top="@bl_biala"):
    g.box(x0, x1, y, y + h - .04, z0, z1, front)
    g.soft_hexa([[[V(a, y + h - .04 + b, d) for d in (z0 - .04, z1 + .04)] for b in (0, .04)] for a in (x0 - .04, x1 + .04)], top, b=.008)
    g.boxes.append(("Lada", x0 - .02, x1 + .02, y, y + h, z0 - .02, z1 + .02))


def startup():
    """Biurowiec "Zszywato": szklana fasada, a na parterze open space, akwarium, strefa chillu i prezes."""
    g = Walk("startup")
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, B, H = .12, 3.45, 3.80, 17.0
    m = g.mass(x0, x1, z0, z1, 0, B, "concrete")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "metal_dark"); f.zone(.45, "concrete")
    k = dict(fr="frame_dark", rev="metal_dark", sill="metal_dark")
    n.door(-1.10, 1.45, 2.40, y, light=.45, fr="frame_dark", rev="metal_dark", leaf="drzwi_startup", hinge=1, lamp=False, name="Wejscie", mat=False); door_ramp(g, 1.10, z0, 1.45 + .3, y)
    for x, w in ((-5.85, 3.9), (3.55, 3.0), (6.95, 2.8)):   # okna obok drzwi (0,38-1,83)
        n.win(-x, y + .42, w, 2.45, nx=3 if w > 3 else 2, **k)
    for x, w, v, h in ((-7.9, .7, 1.75, .6), (-4.90, 1.5, 1.05, 1.25), (0.10, 2.6, .55, 1.95), (6.0, 3.0, .55, 1.95)):
        s.win(x, y + v, w, h, nx=1 if w < 1 else 3 if w > 2 else 2, **k)
    m.e.win(-(-.75 - .8), y + .42, 2.0, 2.30, nx=2, **k); m.w.win(-.75 - .8, y + .42, 2.0, 2.30, nx=2, **k)
    n.box(-2.70, .50, 3.18, 3.34, 0, 1.15, "metal_dark"); n.box(-2.55, .35, 3.15, 3.18, .15, 1.0, "lamp", "d")
    # szklana wieża nad parterem
    t = g.mass(x0, x1, z0, z1, B, H + .5, "metal_light", solid=False)
    fl = 4
    fh = (H - B) / fl
    for f in t.all():
        f.off = True
        q = max(3, round(f.w / 1.5))
        f.quad(-f.w / 2, f.w / 2, B, H, 0, "glass_curtain", rnd=.5, uv=(0, q, 0, fl))
        f.box(-f.w / 2, f.w / 2, H, H + .5, -.02, .06, "metal_light")
        for i in range(fl + 1):
            f.box(-f.w / 2, f.w / 2, B + fh * i - .16, B + fh * i + .16, 0, .09, "metal_dark" if i % 2 else "concrete")
        for i in range(q + 1):
            u = -f.w / 2 + f.w * i / q
            f.box(u - .05, u + .05, B, H + .4, 0, .24 if i % 2 == 0 else .11, "metal_light" if i % 2 else "door_wood", skip=("y0",))
    g.flat(x0, x1, z0, z1, H, .5, "metal_light", "metal_light")
    g.stairhead(4.2, 2.3, H, 2.4, 2.0, 2.3, "concrete")
    for x in (-6.5, -3.8, 1.2):
        g.hvac(x, 2.0, H, 1.8, 1.3, 1.2)
    # neonowy znak firmy: pionowy kaseton i tablica nad wejściem
    t.n.box(6.35, 8.55, 8.2, 10.4, .10, .34, "metal_dark"); g.decal_on(t.n, 7.45, 8.25, 2.1, 2.1, 0, 0, .35, "startup")
    g.decal_on(n, -1.10, 2.735, 1.55, 1.55, 0, 0, 1.175, "startup")
    g.decal_on(n, -.20, 1.25, .62, .62, 5, .05, .012, "startup")
    # produkt firmy nad wejściem, w skali mówiącej o kosztach marketingu
    F.rb(Facade(g, V(1.10, 0, z0), V(0, 0, -1), 1, 0, 9, "metal_dark"), -.76, .76, 3.04, 3.98, 1.02, 1.155, "metal_dark", .02, True)
    with rek(g, "zszywacz_szyld") as q:
        ST_.stapler(q, (1.02, 4.06, z0 - .98), 0, 2.45, "zloto", 15, 26, base="bl_czarna", cuts=5)
        for a in (.35, 1.85):
            K_ = ST_.K; K_.tube(q, [V(a, 3.33, z0 - .98), V(a, 4.12, z0 - .98)], .045, "bl_czarna", 14, 1)
    startup_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/startup.glb")
    g.mission = {"mission_title": "Startup, Shut Down", "mission_pay": 1.35, "mission_time": .75, "district": 1,
                 "mission_text": "The investor stopped answering the phone, and the repo man started. Get the desks, the vending machine and the unicorn out before he shows up. The coffee machine's borrowed. The unicorn isn't."}
    g.scene(f"{SCN}/startup.tscn", RES + "startup.glb", "startup office", (0, 1, 2, 5), H + 2.6, weight=1.0)


def startup_props(g, y, c, X0, X1, Z0, Z1, xa, xb, xw, zb, h):
    """STAPLR od środka: flota zszywaczy, recepcja, zjeżdżalnia do kulek, budka do płakania, prezes z Bali na tablecie."""
    A = ST_.A; W = lambda ax, cc, sd, a, v=0.0: Facade(g, V(cc, y + v, a) if ax == "x" else V(a, y + v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "@bl_biala"); at = lambda q, f: Facade(q, f.o, f.n, 1, 0, 3, "@bl_biala")
    S = lambda f, u, v, w, cell, t=0.0, d=.008: g.decal_on(f, u, v, w, w, cell, t, d, A)
    # recepcja: ryflowana lada, na niej zszywacz, który gryzie
    with rek(g, "startup_recepcja") as q:
        ST_.reception(q, .55, 2.15, .52, .98, y)
    g.boxes.append(("Lada", .53, 2.17, y, y + 1.05, .48, 1.0)); fr = W("z", .47, -1, 1.35); S(fr, 0, .12, .84, 12)
    with rek(g, "startup_zszywacz") as q:
        ST_.stapler_base(q, ST_.frame((1.03, y + 1.052, .74), 0, .74), "bl_czerwona", 24, 4); ST_.candy(q, .66, .70, y + 1.05)
    g.toy("zszywacz", 1.03 + ST_.HINGE[0] * .74, y + 1.052 + ST_.HINGE[1] * .74, .74, 90, (.26, .30, .80), "zab_zszywacz")
    # OUR FLEET na ścianie gabinetu
    ff = W("x", xa + h, 1, -1.30, .86)
    with rek(g, "startup_flota") as q:
        ST_.fleet(q, at(q, ff))
    S(ff, -.05, 1.32, .92, 0); g.toy("flota", *ff.P(0, .65, .12), 90, (1.95, 1.35, .24))
    # kartonowy inwestor przy drzwiach
    fi = Facade(g, V(-2.06, y, Z0 + .52), V(math.sin(.35), 0, math.cos(.35)), 1, 0, 3, "@karton")
    with rek(g, "startup_inwestor") as q:
        ST_.standee(q, at(q, fi))
    S(fi, 0, .015, 1.62, 3, 0, .0); g.poly([fi.P(a, b, -.004) for a, b in ((.81, .015), (-.81, .015), (-.81, 1.635), (.81, 1.635))], "@" + A, -fi.n, uv2=[(1, .25), (.75, .25), (.75, 0), (1, 0)]); g.decal_on(fi, 0, -.015, .34, .34, 13, 0, .012, A)
    g.toy("inwestor", *fi.P(0, .85, 0), 20, (.70, 1.5, .14)); g.boxes.append(("Inwestor", -2.34, -1.78, y, y + 1.60, Z0 + .45, Z0 + .59))
    # wycena wisi nad biurkami
    for s_ in (-1, 1):
        fv = Facade(g, V(5.25, y + 2.10, .10), V(0, 0, s_), 1, 0, 3, "@bl_biala"); S(fv, 0, 0, 1.15, 11, 0, .016)
    F.rb(Facade(g, V(5.25, y + 2.10, .10), V(0, 0, 1), 1, 0, 3, "@tk_zielen"), -.555, .555, .215, .94, -.015, .015, "@tk_zielen", .008, True)
    for a in (-.45, .45):
        F.sweep(g, [V(5.25 + a, y + 3.04, .10), V(5.25 + a, c, .10)], .006, "@chrom", 6)
    # EXIT STRATEGY: zjeżdżalnia z sufitu prosto do kulek
    px, pz = xb - h - .74, Z1 - .75
    with rek(g, "startup_basen") as q:
        ST_.ball_pit(q, px, pz, y)
    with rek(g, "startup_zjezdzalnia") as q:
        ST_.slide(q, [(xb - h - .36, c + .02, zb + h + .44), (xb - h - .36, y + 2.55, zb + h + .46), (xb - h - .37, y + 1.92, zb + h + .74), (xb - h - .40, y + 1.40, zb + h + 1.16), (xb - h - .48, y + 1.02, zb + h + 1.52)])
    g.boxes += [("Kulki", px - .56, px + .56, y, y + .40, pz - .56, pz + .56), ("Zjezdzalnia", xb - h - .66, xb - h, y + 1.62, c, zb + h + .12, zb + h + .92), ("Zjezdzalnia", xb - h - .74, xb - h, y + .98, y + 1.95, zb + h + .92, zb + h + 1.50)]
    S(W("x", xb - h, -1, 3.62), 0, 1.62, .84, 2, .02); S(W("z", Z1, -1, 1.98), 0, 1.36, .74, 8, -.02); g.toy("kulki", px, y + .42, pz, 0, (1.1, .40, 1.1))
    # akwarium: prezes na kółkach u szczytu stołu
    with rek(g, "startup_ceobot") as q:
        fb = ST_.ceo_bot(q, 7.92, 2.92, y, -100)
    g.decal_on(Facade(g, fb.o, fb.n, 1, 0, 1, "@ekran"), 0, -.185, .37, .37, 5, 0, .026, A); S(W("z", Z1, -1, 8.08), 0, 1.50, .74, 6, .02); g.toy("prezesobot", 7.92, y + 1.15, 2.92, -100, (.44, .85, .34)); g.lamps.append(("LampaBot", 7.60, y + 1.40, 2.86, .30, 1.3, (.55, .85, 1)))
    # gabinet: mapa podboju, plan, pierwszy dolar, deska z Bali, zszywacz pod kloszem
    fm = W("x", xa - h, -1, -1.32); F.rb(fm, -.66, .66, 1.00, 2.32, 0, .030, "@bl_czarna", .010); S(fm, 0, 1.03, 1.26, 14, 0, .032)
    S(W("z", zb - h, -1, -5.18), 0, 1.36, .82, 4, -.03); fd = W("x", X0, 1, .78); F.rb(fd, -.36, .36, 1.32, 2.04, 0, .030, "@zloto", .012); S(fd, 0, 1.355, .65, 10, 0, .032)
    with rek(g, "startup_deska") as q:
        ST_.surfboard(q, at(q, W("z", zb - h, -1, -6.00)))
    with rek(g, "startup_trofeum") as q:
        o = ST_.trophy(q, X0 + .36, Z0 + .36, y)
    F.lathe(g, o, (0, 1, 0), [(.158, 0), (.158, .20), (.140, .275), (.09, .325), (0, .345)], "@szyba", 28); g.ball(*(o + V(0, .358, 0)), .016, .016, .016, "zloto", 10, 7) if hasattr(g, "ball") else None
    # kuchnia: budka do płakania, bar z płatkami, miejsce zbrodni na jogurcie
    fp = W("z", zb + h, 1, -4.62)
    with rek(g, "startup_budka") as q:
        glass = ST_.cry_pod(q, at(q, fp))
    g.poly(glass, "@szyba", fp.n); S(fp, 0, 2.10, .82, 1, 0, .80); F.rb(fp, -.40, .40, 2.245, 2.775, .772, .796, "@bl_niebieska", .010, True)
    for a in (-.3, .3):
        F.sweep(g, [fp.P(a, 2.20, .78), fp.P(a, 2.27, .784)], .012, "@bl_czarna", 8)
    g.toy("placz", *fp.P(0, 1.25, .78), 0, (.84, 1.9, .12)); g.lamps.append(("LampaBudka", *fp.P(0, 1.75, .45), .35, 1.2, (.75, .70, 1)))
    fc = W("z", zb + h, 1, -5.86, 1.02)
    with rek(g, "startup_platki") as q:
        ST_.cereal_bar(q, at(q, fc))
    S(fc, 0, .66, .80, 7, .015); g.toy("platki", *fc.P(0, .36, .16), 0, (.86, .72, .32))
    with rek(g, "startup_zbrodnia") as q:
        ST_.crime_tape(q, -4.55, 2.92, y)
    g.poly([V(-4.55 + a, y + .0045, 2.92 + b) for a, b in ((-.29, .29), (.29, .29), (.29, -.29), (-.29, -.29))], "@" + A, V(0, 1, 0), uv2=[(.25, .75), (.5, .75), (.5, .5), (.25, .5)])


def startup_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06          # -8.67 8.67 -2.57 4.17
    xa, zb, xb, xw = -2.90, 1.36, 3.24, -6.55                         # prezes|open, przód|tył, chill|akwarium, toaleta|kuchnia
    # przejścia
    g.inner_door("DrzwiPrezes", "x", xa, .45, y, w=1.0, h=2.1, hinge=1, swing=-1, leaf="drzwi_nowoczesne", slot="@bl_czarna")
    glass_wall(g, zb, xb + .20, X1 - .12, y, 2.60, (3.62, 4.86), 1)
    g.arch("z", zb, -2.45, 2.10, y, y + 2.60, slot="@bl_czarna")
    g.arch("x", xa, 2.05, 3.20, y, y + 2.30, slot="@bl_czarna")
    g.inner_door("DrzwiSerwer", "x", xw, 2.55, y, w=1.0, h=2.1, hinge=-1, swing=1, leaf="drzwi_nowoczesne", slot="@bl_czarna")
    g.room(R4(xa + h, X1, Z0, zb - h), y, c, "@sciana_biala", "@podloga_panele", ceil="@sciana_grafit", skirt="@bl_czarna")
    g.room(R4(xb + h, X1, zb + h, Z1), y, c, "@sciana_biala", "@wykladzina", ceil="@sciana_grafit", skirt="@bl_czarna")
    g.room(R4(xa + h, xb - h, zb + h, Z1), y, c, "@sciana_miod", "@podloga_panele", ceil="@sciana_grafit", skirt="@bl_czarna")
    g.room(R4(X0, xa - h, Z0, zb - h), y, c, "@sciana_granat", "@podloga_parkiet", skirt="@bl_czarna")
    g.room(R4(xw + h, xa - h, zb + h, Z1), y, c, "@sciana_biala", "@plytki_szare", skirt="@bl_czarna")
    g.room(R4(X0, xw - h, zb + h, Z1), y, c, "@sciana_grafit", "@plytki_szachownica", skirt="@bl_czarna", lower=(1.30, "@plytki_metro"))
    thresholds(g, "@bl_czarna")
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    ceiling_duct(g, xa + .25, X1 - .1, -1.95, c - .42); ceiling_duct(g, xb + .3, X1 - .1, 3.62, c - .42, .13)
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .006, "startup")
    # recepcja i open space
    startup_props(g, y, c, X0, X1, Z0, Z1, xa, xb, xw, zb, h)
    D("z", Z0, 1, -2.08, 1.86, .78, 12, .02); D("z", Z0, 1, .02, 1.30, .42, 11, -.05); D("x", X1, -1, .75, 1.15, .80, 14, .02)
    D("z", zb - h, -1, 2.72, 1.55, .62, 6); D("z", zb - h, -1, 2.72, .95, .50, 13, .03); D("z", zb - h, -1, -2.66, 1.60, .34, 8)
    # akwarium: ekran z wykresem, kartki
    D("x", X1, -1, 2.75, 1.0, 1.35, 2); D("z", Z1, -1, 3.85, 1.05, .95, 3); D("x", xb + h, 1, 2.55, .95, 1.45, 4)
    # prezes
    D("x", xa + h, 1, .45, 2.24, .72, 9)
    # kuchnia
    kitchen(g, xw + h, Z1, y, [("szuflady", .60), ("zlew", .75), ("szuflady", .45), ("plyta", .55)], front="@front_granat", splash="@plytki_metro", win=(-5.65, -4.15, 1.05 - .04))
    D("z", zb + h, 1, -3.42, 1.30, .56, 15, .03); D("x", xa - h, -1, 1.72, 1.42, .44, 10, -.04)
    D("x", xw + h, 1, 1.82, 1.55, .42, 7)
    # toaleta z serwerownią
    toilet(g, "SedesSerwer", -7.90, y, Z1 - .37, 180)
    g.prop("UmywalkaSerwer", "res://nowe_assety/sink_pedestal.glb", X0 + .27, y, 2.75, 90, .95); mirror(g, "x", X0, 1, 2.75, y + 1.32, .5, .65)
    for i, q in enumerate(("@bl_czerwona", "@zolty", "@bl_niebieska", "@bl_mieta")):   # kable prosto z sufitu
        F.sweep(g, [V(-7.02 + i * .035, c, 1.66), V(-7.02 + i * .035, y + 2.15, 1.60), V(-7.00 + i * .030, y + 1.85, 1.56)], .009, q, 8)
    # strefa chillu: sztuczna trawa i półka na trofea
    g.box(-1.75, 1.75, y, y + .014, 1.75, 3.85, "@tk_zielen", "b", skip=("y0",))
    for i, u in enumerate((-2.0, -1.55)):
        g.soft_hexa([[[V(u + a, y + 1.45 + (i % 2) * .4 + b, Z1 + d) for d in (-.20, 0)] for b in (0, .03)] for a in (-.20, .20)], "@drewno_jasne", b=.005)
        F.lathe(g, (u, y + 1.48 + (i % 2) * .4, Z1 - .10), (0, 1, 0), [(0, 0), (.045, 0), (.06, .09), (.052, .09), (.05, .08), (0, .08)], ("@bl_roz", "@zolty", "@bl_mieta", "@bl_biala")[i], 16)
        F.lathe(g, (u, y + 1.56 + (i % 2) * .4, Z1 - .10), (0, 1, 0), [(0, 0), (.045, .02), (.055, .06), (.03, .11), (0, .13)], "@tk_zielen", 14)
    # światło
    for i, x in enumerate((-1.0, 1.9, 4.8, 7.4)):
        g.light(f"LampaOpen{i}", x, c, -.75, 1.0, 4.4, (1, .95, .86), style="wisz")
    for nm, x, z, e, r, st in (("Akwarium", 6.0, 2.6, 1.3, 5.0, "rura"), ("Chill", 0, 2.75, 1.4, 5.0, "wisz"), ("Prezes", -5.8, -.65, 1.5, 5.4, "wisz"), ("Kuchnia", -4.7, 2.6, 1.3, 4.6, "klosz"), ("Serwer", -7.6, 2.8, .9, 3.4, "zarowka")):
        g.light("Lampa" + nm, x, c, z, e, r, (1, .93, .82), style=st)
    for a in (("z", Z0, 1, .17, y, 2), ("x", xa - h, -1, -.32, y), ("x", xa - h, -1, 1.86, y), ("x", xw + h, 1, 3.20, y), ("x", xb + h, 1, 1.66, y)):
        g.switch(*a[:5], *(a[5:] or (1,)))
    for a in (("z", Z0, 1, 3.4, y), ("z", Z0, 1, 6.4, y), ("x", X0, 1, -1.0, y), ("x", X1, -1, 3.7, y), ("z", Z1, -1, 1.7, y)):
        g.socket(*a)
    for x, w in ((-5.85, 1.6), (6.95, 1.4)):
        g.radiator("z", Z0, 1, x, y, w, .34)
    q = g.slot
    # open space: trzy biurka z silnikiem, krzesła, drukarka, dystrybutor
    for i, x in enumerate((3.15, 5.25, 7.40)):
        q(f"Biurko{i}", "m_biurko_regulowane", x, y, -1.62, 0)
        q(f"Fotel{i}", "fotel_biurowy", x - .05 + .06 * i, y, -.72, 180 + (i - 1) * 22)
    q("Drukarka", "m_drukarka", X1 - .38, y, .72, 270)
    q("Jednorozec", "m_jednorozec", 2.72, y, .56, 180)
    q("Automat", "m_automat", -.85, y, Z0 + .45, 0)
    q("RoslinaOpen", "roslina_doniczkowa", 6.9, y, .85); q("LaptopLada", "komputer", 1.75, y + 1.05, .75, 180, only=("laptop_open",))
    # akwarium
    q("StolAkwarium", "m_stol", 6.35, y, 2.85, 0)
    for i, (x, z, r) in enumerate(((5.85, 2.02, 0), (6.85, 2.02, 0), (5.85, 3.66, 180), (6.85, 3.66, 180))):
        q(f"KrzesloA{i}", "fotel_biurowy", x, y, z, r) if i in (1, 2) else q(f"KrzesloA{i}", "m_krzeslo_skladane", x, y, z, r)
    q("Tablica", "tablica", 4.35, y, 3.72, 180)
    # chill
    q("Pilkarzyki", "m_pilkarzyki", 0, y + .014, 2.55, 0)
    q("Pufa1", "m_pufa", -2.24, y, 3.62, 180); q("Pufa2", "m_pufa", -1.10, y, 3.64, 180); q("Pufa3", "m_pufa", 2.55, y, 2.05, 285)
    q("Monstera", "m_monstera", .95, y + .014, 3.62)
    # prezes
    q("BiurkoPrezesa", "biurko_drewniane", -6.35, y, -1.0, 90); q("KomputerPrezesa", "komputer", -6.35, y, -1.0, 90, "BiurkoPrezesa", only=("laptop_open",))
    q("FotelPrezesa", "m_fotel_gracza", -7.45, y, -1.0, 90)
    q("SzafkaPrezesa", "szafka_na_dokumenty", X0 + .52, y, .72, 90); q("RegalPrezesa", "m_regal", -7.00, y, zb - h - .20, 180)
    q("TelewizorPrezesa", "m_szafka_rtv", -4.75, y, zb - h - .26, 180); q("Ekran", "m_telewizor", -4.75, y, zb - h - .26, 180, "TelewizorPrezesa")
    q("Puchar", "m_puchar", -3.30, y, -2.20); q("Hantle", "m_hantle", -3.35, y, -1.20, 270)
    q("DywanPrezesa", "dywan", -4.75, y, -.75, 0)
    # kuchnia i serwerownia
    q("Dystrybutor", "dystrybutor_wody", xa - h - .28, y, 3.78, 180)
    q("Ekspres", "agd_kuchenne", -6.20, y + .94, Z1 - .30, 180, only=("coffee_machine",)); q("Pizza", "pizza", -3.42, y, 1.74, 0)
    q("Hoker", "m_krzeslo_skladane", -3.86, y, 3.70, 190)
    q("Serwer", "m_serwer", -7.0, y, zb + h + .40, 0)
    q("Gasnica", "gasnica", -8.35, y, 1.70)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


def sculptor(g):
    """Pożycza bryły obrotowe i loft z generatora mebli (do rzeźb będących częścią budynku)."""
    import importlib.util
    import os
    import types
    import sys
    q = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture")
    if q not in sys.path:
        sys.path.insert(0, q)         # build.py bierze stamtąd fix_faces, shapes...
    sp = importlib.util.spec_from_file_location("meble_build", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture", "build.py"))
    b = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(b)
    for k in ("loft", "snake", "ball"):
        setattr(g, k, types.MethodType(getattr(b.M, k), g))
    return g


def spot_rail(g, x0, x1, z, y, n, to=1):
    """Szyna z reflektorkami pod sufitem, skierowanymi na ścianę."""
    g.box(x0, x1, y - .05, y - .02, z - .02, z + .02, "@bl_czarna")
    for i in range(n):
        x = x0 + (x1 - x0) * (i + .5) / n
        d = F.unit(V(0, -.75, .66 * to))
        F.lathe(g, (x, y - .11, z), (0, 1, 0), [(.012, 0), (.012, .07)], "@bl_czarna", 8)
        F.lathe(g, V(x, y - .13, z) - d * .06, d, [(0, 0), (.034, .002), (.038, .02), (.040, .135), (.034, .137), (.032, .115)], "@bl_czarna", 16)
        F.lathe(g, V(x, y - .13, z) + d * .055, d, [(.033, 0), (0, .004)], "@klosz", 14)


def ropes(g, pts, y):
    """Złote słupki ze sznurem."""
    for i, (x, z) in enumerate(pts):
        F.lathe(g, (x, y, z), (0, 1, 0), [(0, 0), (.13, 0), (.135, .012), (.05, .035), (.022, .05), (.020, .86), (.030, .88), (.030, .90), (.034, .93), (.022, .965), (0, .975)], "@zloto", 20)
        g.boxes.append(("Slupek", x - .06, x + .06, y, y + .95, z - .06, z + .06))
        if i:
            a, b = V(pts[i - 1][0], y + .85, pts[i - 1][1]), V(x, y + .85, z)
            F.sweep(g, [a + (b - a) * t - V(0, .20 * 4 * t * (1 - t), 0) for t in (k / 8 for k in range(9))], .016, "@sk_bordo", 10)


def exhibit_label(g, ax, c, side, a, y, cell):
    g.decal(ax, c, side, a, y + 1.22, .30, .30, cell, 0, .006, "galeria")


def galeria():
    """"Galeria Nic": biały sześcian z czarną wnęką, wielkim bananem na fasadzie i ciemną salą w środku."""
    g = sculptor(Walk("galeria"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, H = .12, 4.30, 9.2
    m = g.mass(x0, x1, z0, z1, 0, H + .4, "white")
    n, s = m.n, m.s
    for f in m.all():
        f.zone(0, "metal_dark"); f.zone(.40, "white")
    k = dict(fr="frame_dark", rev="metal_dark", sill="metal_dark")
    # parter: szerokie szklane wejście pod daszkiem, dwie wielkie witryny
    n.door(6.30, 1.55, 2.60, y, light=.55, fr="frame_dark", rev="metal_dark", leaf="drzwi_galeria", hinge=1, lamp=False, name="Wejscie", mat=False); door_ramp(g, -6.30, z0, 1.55 + .3, y)
    for x, w in ((-.35, 4.3), (6.20, 3.4)):
        n.win(-x, y + .36, w, 3.10, nx=3 if w > 4 else 2, **k)
    n.box(4.75, 7.85, 3.52, 3.70, 0, 1.45, "metal_dark"); n.box(5.0, 7.6, 3.49, 3.52, .15, 1.30, "lamp", "d")
    for u in (4.85, 7.75):
        n.box(u - .05, u + .05, 0, 3.52, 1.30, 1.40, "metal_dark")
    m.w.win(1.35, y + 1.9, 1.5, .8, nx=2, **k); m.e.win(-1.0, y + .36, 2.6, 3.10, nx=2, **k)
    s.win(-7.2, y + 2.3, 1.6, .8, nx=2, **k); s.win(-1.2, y + .36, 3.2, 3.10, nx=3, **k)
    # góra: pusta biała ściana, poziome szczeliny i świetlik
    for f in m.all():
        f.band(4.55, .16, .05, "metal_dark"); f.band(H + .22, .20, .08, "metal_dark")
        for i in range(1, max(2, round(f.w / 2.98))):                     # fugi płyt elewacyjnych
            u = -f.w / 2 + f.w * i / max(2, round(f.w / 2.98))
            f.box(u - .012, u + .012, 4.72, H + .2, -.002, .006, "metal_dark", "d")
        f.box(-f.w / 2, f.w / 2, 6.95, 6.975, -.002, .006, "metal_dark", "d")
    for x in (-7.2, -4.2, 4.2, 7.2):
        Facade.win(s, x, 5.4, 1.9, .8, nx=2, fr="frame_dark", sill=None)
    # banan na taśmie, tylko sześć metrów
    B = lambda u, v, d: n.P(u, v, d)
    pts = [(-3.05, 7.75), (-2.45, 6.75), (-1.30, 6.05), (.10, 5.95), (1.35, 6.50), (2.15, 7.45)]
    pts = [(u + 1.2, v - .1) for u, v in pts]
    g.snake([tuple(B(u, v, .46)) for u, v in pts], [.14, .42, .54, .54, .40, .16], "zolty", 9, 7)
    g.snake([tuple(B(3.30, 7.25, .46)), tuple(B(3.50, 7.70, .44)), tuple(B(3.62, 8.05, .44))], [.17, .13, .15], "tk_zielen", 9, 4)
    g.ball(*B(-1.87, 7.72, .46), .15, .15, .15, "drewno_ciemne", 12, 7)
    for u, v, r in ((-.9, 6.45, .10), (.35, 5.95, .13), (1.35, 6.10, .08), (1.9, 6.30, .10), (-.2, 6.20, .07)):
        g.ball(*B(u, v, .96), r, r * .6, .05, "drewno_ciemne", 12, 6)
    N0.K.tape_over(g, B, [(u, v, .46, r) for (u, v), r in zip(pts, (.14, .42, .54, .54, .40, .16))], (1.02, 5.98), 1.12, 2.05, .95, "tasma_srebrna", .025, .02)
    g.decal_on(n, 6.45, 4.70, 2.9, 2.9, 0, 0, .03, "galeria"); g.decal_on(n, -6.6, 5.0, 3.2, 3.2, 11, 0, .03, "galeria")
    g.flat(x0, x1, z0, z1, H, .4, "white", "metal_light")
    for x in (-3.2, 1.4):                                                # świetliki piłokształtne
        g.box(x - 1.5, x + 1.5, H, H + .9, .2, 2.6, "metal_light"); g.lid(x - 1.5, x + 1.5, H, H + .9, .2, 2.6)
        g.poly([V(x - 1.4, H + .1, .19), V(x + 1.4, H + .1, .19), V(x + 1.4, H + .8, .19), V(x - 1.4, H + .8, .19)], "glass", V(0, 0, -1), rnd=.8)
    g.hvac(6.4, 2.2, H, 1.6, 1.2, 1.1); g.hvac(-6.8, 2.2, H, 1.6, 1.2, 1.1)
    gallery_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/galeria.glb")
    g.mission = {"mission_title": "Modern Art", "mission_pay": .8, "mission_time": 1.25, "district": 1,
                 "mission_text": "The exhibits cost as much as a house and crack if you look at them. There are three identical trash cans. Two are bronze and weigh a ton, one's just a trash can. Don't mix them up in the paperwork."}
    X1, Z1 = x1 - T, z1 - T; q = lambda nm, i, tf, sc, more="": f'[node name="{nm}" type="{"Label3D" if sc == "ticker" else "Node3D"}" parent="Shell" unique_id={71580000 + i}]\ntransform = Transform3D({tf})\nscript = ExtResource("{sc}")\n{more}'
    extra = [q(f"Oko{i + 1}", 10 + i, f"-1, 0, 0, 0, 1, 0, 0, 0, -1, {6.35 - u:g}, {y + v:g}, {Z1 - r * .30:g}", "oko", f"radius = {r:g}\n") for i, (u, v, r) in enumerate(N0.EYES)]
    extra += [q("Turysta", 30, f"1, 0, 0, 0, 1, 0, 0, 0, 1, 1.42, {y + .14:g}, {Z1 - .62:g}", "posag", "key = 5\n"), q("Cena", 31, f"0, 0, -1, 0, 1, 0, 1, 0, 0, {X1 - .070:g}, {y + 2.19:g}, 3.28", "ticker")]
    g.scene(f"{SCN}/galeria.tscn", RES + "galeria.glb", "art gallery", (0, 3, 2, 9), H + 2.4, weight=1.0, extra=extra,
            scripts={"oko": "res://scripts/houses/critic_eye.gd", "posag": "res://scripts/houses/living_statue.gd", "ticker": "res://scripts/houses/price_ticker.gd"})


def gallery_props(g, y, c, X0, X1, Z0, Z1, xa, xb, xw, zb, h):
    """Eksponaty, które żyją: krytycy, pralnia pieniędzy, kowadło, aukcja, niewidzialny człowiek; sklepik i wymiana bananów."""
    A = N0.A; W = lambda ax, cc, sd, a, v=0.0: Facade(g, V(cc, y + v, a) if ax == "x" else V(a, y + v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "@bl_biala"); at = lambda q, f: Facade(q, f.o, f.n, 1, 0, 3, "@bl_biala")
    S = lambda f, u, v, w, cell, t=0.0, d=.008: g.decal_on(f, u, v, w, w, cell, t, d, A)
    # hol: lada za osiemdziesiąt tysięcy, sklepik
    with rek(g, "galeria_lada") as q:
        N0.desk(q, -8.10, -6.70, -.42, .10, y)
    g.boxes.append(("Lada", -8.12, -6.68, y, y + 1.06, -.44, .12)); fl = Facade(g, V(-7.40, y, -.475), V(0, 0, -1), 1, 0, 3, "@bl_biala"); F.rb(fl, -.31, .31, .47, .87, -.05, .012, "@bl_czarna", .010, True); S(fl, 0, .36, .60, 11, 0, .016)
    fs = W("x", X0, 1, -1.36, .84)
    with rek(g, "galeria_sklepik") as q:
        bags = N0.gift_shop(q, at(q, fs))
    for i, (u, v) in enumerate(bags):
        S(fs, u, v - .115, .235, 14, 0, .094)
    S(fs, 0, 1.22, .80, 4); g.toy("sklepik", *fs.P(0, .72, .14), 90, (1.30, 1.25, .28)); S(W("z", Z0, 1, -4.55), 0, 1.45, .62, 10, .02)
    # sala biała: pralnia pieniędzy pod oknem, turysta na podeście
    with rek(g, "galeria_pralka") as q:
        fw = N0.washer(q, -1.62, Z1 - .44, y)
    F.lathe(g, fw.P(0, .62, .012), fw.n, [(.200, 0), (.185, .030), (.12, .052), (0, .060)], "@szyba", 32); g.toy("pralnia", *fw.P(0, .62, -.010), 180, (.56, .62, .16), "zab_pralka");
    fd = Facade(g, fw.P(0, 0, .105), fw.n, 1, 0, 1, "@bl_biala"); S(fd, 0, -.045, .30, 1)
    with rek(g, "galeria_banknoty") as q:
        a, b = (-1.30, y + 2.02, Z1 - .30), (.30, y + 1.98, Z1 - .30); N0.money_line(q, a, b, 5, y, None); K_ = N0.K
        for (px, py, pz) in (a, b):
            K_.lathe(q, V(px, y, pz), [(0, 0), (.13, 0), (.135, .012), (.05, .035), (.018, .05), (.016, py - y), (.026, py - y + .01), (.022, py - y + .04), (0, py - y + .05)], "chrom", 20, 1)
    with rek(g, "galeria_podest") as q:
        N0.round_plinth(q, 1.42, Z1 - .62, y)
    S(Facade(g, V(1.42, y, Z1 - 1.085), V(0, 0, -1), 1, 0, 1, "@bl_biala"), 0, -.06, .26, 3); g.toy("turysta", 1.42, y + .95, Z1 - .62, 180, (.75, 1.5, .75))
    # sala ciemna: krytycy nad kanapą, kowadło na nitce, niewidzialny człowiek, aukcja
    fk = W("z", Z1, -1, 6.35)
    with rek(g, "galeria_krytycy") as q:
        N0.critics(q, at(q, fk))
    S(fk, 1.52, 1.34, .32, 0); S(fk, 1.60, 1.58, .28, 8, .08); g.toy("krytycy", *fk.P(0, 2.10, .30), 180, (1.9, 1.3, .5))
    N0.target(g, 7.05, .95, y); g.toy("kowadlo", 7.05, c - .01, .95, 0, (.95, .60, .50), "zab_kowadlo")
    for q_ in (1, -1):
        S(Facade(g, V(xb + h + .62, y + 2.78, 1.60), V(q_, 0, 0), 1, 0, 3, "@bl_biala"), 0, 0, .95, 13, 0, .012)
    F.rb(Facade(g, V(xb + h + .62, y + 2.78, 1.60), V(1, 0, 0), 1, 0, 3, "@bl_czerwona"), -.455, .455, .180, .775, -.011, .011, "@bl_czerwona", .008, True)
    for a in (-.36, .36):
        F.sweep(g, [V(xb + h + .62, y + 3.55, 1.60 + a), V(xb + h + .62, c, 1.60 + a)], .006, "@chrom", 6)
    with rek(g, "galeria_niewidzialny") as q:
        N0.cushion_plinth(q, 8.02, -1.98, y)
    S(Facade(g, V(8.02, y, -1.98 + .27), V(0, 0, 1), 1, 0, 1, "@bl_biala"), 0, .50, .34, 2, 0, .006); g.toy("niewidzialny", 8.02, y + 1.28, -1.98, 0, (.55, .85, .55))
    with rek(g, "galeria_mownica") as q:
        fp = N0.podium(q, 8.00, 3.28, y); N0.paddles(q, at(q, W("x", X1, -1, 3.28, 1.18)))
    S(fp, 0, .32, .40, 6, 0, .004); fx = W("x", X1, -1, 3.28, 2.02); F.rb(fx, -.60, .60, 0, .34, 0, .06, "@bl_czarna", .016); F.rb(fx, -.56, .56, .04, .30, .055, .064, "@czarny", .004); S(fx, 0, .30, .90, 6)
    g.toy("aukcja", *fp.P(0, 1.16, -.20), -90, (.72, .55, .62))
    # magazyn: wymiana bananów; toaleta: rolka w ramie
    with rek(g, "galeria_banany") as q:
        N0.refill(q, -5.02, xa - h - .02, Z1, y)
    fb = W("z", Z1, -1, -4.50); S(fb, 0, 1.36, .84, 7, -.02); g.toy("wymiana", *fb.P(0, 1.02, .26), 180, (1.0, .42, .46))
    fr = W("x", xw - h, -1, 3.62, .62)
    with rek(g, "galeria_rolka") as q:
        N0.roll_frame(q, at(q, fr))
    S(fr, 0, .40, .28, 9)


def gallery_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xa, zb, xb, xw = -3.90, 1.00, 3.90, -6.90                              # hol|sala, hol|magazyn, sala|ciemna, toaleta|magazyn
    g.arch("x", xa, -2.20, .40, y, y + 3.0, slot="@bl_czarna")
    g.arch("x", xb, .60, 2.60, y, y + 2.70, slot="@bl_czarna")
    g.inner_door("DrzwiMagazyn", "x", xa, 2.60, y, w=1.6, h=2.45, hinge=-1, swing=-1, leaf="drzwi_magazyn", slot="@bl_czarna")
    g.inner_door("DrzwiToaleta", "z", zb, -7.85, y, w=.95, h=2.1, hinge=-1, swing=1, leaf="drzwi_nowoczesne", slot="@bl_czarna")
    W_ = "@sciana_biala"
    g.room(R4(X0, xa - h, Z0, zb - h), y, c, "@sciana_grafit", "@lastryko", skirt="@bl_czarna")
    g.room(R4(xa + h, xb - h, Z0, Z1), y, c, W_, "@podloga_parkiet", ceil="@sufit", skirt="@listwa_biala")
    g.room(R4(xb + h, X1, Z0, Z1), y, c, "@sciana_grafit", "@wykladzina", ceil="@sciana_grafit", skirt="@bl_czarna")
    g.room(R4(xw + h, xa - h, zb + h, Z1), y, c, W_, "@beton_garaz", skirt="@bl_czarna")
    g.room(R4(X0, xw - h, zb + h, Z1), y, c, W_, "@plytki_szare", skirt="@bl_czarna", lower=(1.5, "@plytki_metro"))
    thresholds(g, "@bl_czarna")
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .006, "galeria")
    # hol: kasa, sklepik z pocztówkami, szatnia
    gallery_props(g, y, c, X0, X1, Z0, Z1, xa, xb, xw, zb, h)
    D("x", X0, 1, -1.40, 2.70, 1.15, 11); D("z", zb - h, -1, -7.00, 1.50, .42, 9)
    F.lathe(g, (-4.55, y, .42), (0, 1, 0), [(0, 0), (.20, 0), (.21, .02), (.03, .05), (.022, .10), (.022, 1.62), (.03, 1.64), (0, 1.66)], "@bl_czarna", 22)      # obrotowy stojak z pocztówkami
    r = random.Random(3)
    for i in range(6):
        t = math.tau * i / 6
        d, u = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t))
        ff = Facade(g, V(-4.55, y, .42) + d * .15, d, 1, 0, 2, "@bl_biala")
        for j in range(4):
            F.rb(ff, -.078, .078, .62 + j * .25, .82 + j * .25, 0, .006, "@papier", .001)
            g.decal_on(ff, 0, .645 + j * .25, .136, .15, (12, 13, 14, 0, 11)[(i * 3 + j) % 5], 0, .0075, "galeria")
            F.rb(ff, -.082, .082, .605 + j * .25, .618 + j * .25, -.01, .022, "@bl_czarna", .002)
    g.boxes.append(("Stojak", -4.76, -4.34, y, y + 1.66, .21, .63))
    # sala biała: ścianka ekspozycyjna na środku, obrazy na ścianach, tabliczki, postumenty dla koszy
    g.box(-1.35, 1.35, y, y + 2.85, .52, .76, W_); g.box(-1.36, 1.36, y, y + .10, .51, .77, "@bl_czarna"); g.boxes.append(("Scianka", -1.35, 1.35, y, y + 2.85, .52, .76))
    for (ax, cc, sd, a, w, hh, cell) in (("x", xa + h, 1, 1.05, .95, 1.25, 13), ("x", xb - h, -1, -1.15, 1.9, 1.55, 12), ("x", xb - h, -1, 3.40, .8, 1.0, 14), ("x", xa + h, 1, 3.75, .55, .75, 12)):
        f = g.on_wall(ax, cc, sd, a)
        yy = y + 1.55 - hh / 2 + .1
        F.rb(f, -w / 2 - .035, w / 2 + .035, yy - .035, yy + hh + .035, 0, .030, "@bl_czarna", .006); g.decal_on(f, 0, yy, w, hh, cell, 0, .032, "galeria")
    exhibit_label(g, "z", .52, -1, -1.10, y, 3); D("z", .52, -1, 1.02, 1.30, .46, 7, -.03); exhibit_label(g, "z", .76, 1, 1.05, y, 5)
    for i, x in enumerate((-.72, 0, .72)):                                # trzy identyczne cokoły pod kosze
        g.soft_hexa([[[V(x + a * .235, y + b * .46, .20 + d * .235) for d in (-1, 1)] for b in (0, 1)] for a in (-1, 1)], "@bl_biala", b=.010)
        g.boxes.append((f"Cokol{i}", x - .235, x + .235, y, y + .46, -.035, .435))
    ropes(g, [(-1.35, -.52), (0, -.62), (1.35, -.52)], y)
    g.soft_hexa([[[V(a, y + b, d) for d in (2.62, 3.04)] for b in (.38, .46)] for a in (-.85, .85)], "@drewno_jasne", b=.012)     # ławka do zadumy
    for x in (-.62, .62):
        g.box(x - .03, x + .03, y, y + .38, 2.68, 2.98, "@bl_czarna")
    g.boxes.append(("Lawka", -.85, .85, y, y + .46, 2.62, 3.04))
    spot_rail(g, -3.4, 3.4, -.95, c, 6); spot_rail(g, -3.4, 3.4, 2.15, c, 5, -1)
    # sala ciemna: neonowe koła na ścianie
    for (z, yy, r_, sl) in ((-1.15, 1.75, .62, "@neon"), (-.55, 2.10, .42, "@swiatlo"), (-1.75, 2.25, .30, "@swiatlo")):
        F.sweep(g, [V(X1 - .06, y + yy + r_ * math.cos(math.tau * i / 40), z + r_ * math.sin(math.tau * i / 40)) for i in range(41)], .014, sl, 8)
        for t in (.6, 2.7, 4.8):
            F.lathe(g, (X1, y + yy + r_ * math.cos(t), z + r_ * math.sin(t)), (-1, 0, 0), [(.010, 0), (.010, .05)], "@chrom", 8)
    exhibit_label(g, "x", xb + h, 1, 2.92, y, 6); spot_rail(g, 4.4, 8.3, 2.9, c, 4, 1)
    # magazyn: regał na obrazy, stół do pakowania, ogłoszenie o wiadrze
    for x in (-6.60, -6.12, -5.64, -5.16):
        g.box(x - .025, x + .025, y, y + 2.05, Z1 - .95, Z1 - .02, "@drewno_jasne")
    for v in (.08, 2.02):
        g.box(-6.625, -5.135, y + v - .05, y + v, Z1 - .95, Z1 - .02, "@drewno_jasne")
    r = random.Random(6)
    for i in range(9):                                                   # obrazy wsunięte na sztorc
        x = -6.52 + i * .155 + (.02 if i % 3 == 0 else 0)
        hh = r.uniform(1.0, 1.75)
        if min(abs(x - q) for q in (-6.60, -6.12, -5.64, -5.16)) > .045:
            g.box(x - .016, x + .016, y + .085, y + .085 + hh, Z1 - .97 - r.uniform(0, .10), Z1 - .10, ("@zloto", "@bl_czarna", "@drewno_ciemne", "@tk_biel")[i % 4])
    g.boxes.append(("RegalObrazy", -6.63, -5.13, y, y + 2.05, Z1 - 1.06, Z1))
    D("x", xw + h, 1, 1.75, 1.30, .50, 8, .03)
    F.lathe(g, (-6.60, y, 1.32), (0, 1, 0), [(0, 0), (.115, 0), (.145, .27), (.150, .275), (.146, .28), (.135, .265), (.110, .02), (0, .02)], "@bl_niebieska", 22)     # wiadro. Zwykłe.
    F.sweep(g, [V(-6.60 + .145 * math.cos(t), y + .26 + .13 * math.sin(t), 1.32) for t in (math.pi * k / 10 for k in range(11))], .005, "@stal", 6)
    F.sweep(g, [V(-6.62, y + .03, 1.30), V(-6.78, y + 1.35, 1.16)], .011, "@drewno_jasne", 8)
    toilet(g, "SedesGaleria", -7.95, y, Z1 - .37, 180)
    g.prop("UmywalkaGaleria", "res://nowe_assety/sink_pedestal.glb", X0 + .27, y, 2.35, 90, .95); mirror(g, "x", X0, 1, 2.35, y + 1.32, .5, .65)
    for i, (x, z, e, r_) in enumerate(((-2.0, -1.2, 1.3, 5.6), (2.0, -1.2, 1.3, 5.6), (0, 2.6, 1.4, 6.0))):
        g.lamps.append((f"LampaSala{i}", x, c - .35, z, e, r_, (1, .96, .90)))
    g.lamps.append(("LampaCiemna", 6.3, c - .4, 2.6, .8, 5.0, (1, .86, .70))); g.lamps.append(("LampaNeon", X1 - .5, y + 1.9, -1.1, 1.1, 4.6, (1, .38, .50)))
    g.light("LampaHol", -6.2, c, -.9, 1.3, 5.4, (1, .92, .80), style="wisz"); g.light("LampaMagazyn", -5.3, c, 2.4, 1.2, 4.8, (.95, .98, 1), style="rura"); g.light("LampaToaleta", -7.8, c, 2.6, .9, 3.6, (1, .93, .82), style="klosz")
    for a in (("z", Z0, 1, -4.95, y, 2), ("x", xa - h, -1, 1.50, y), ("z", zb + h, 1, -7.10, y), ("x", xb - h, -1, .36, y)):
        g.switch(*a[:5], *(a[5:] or (1,)))
    q = g.slot
    for i, x in enumerate((-.72, 0, .72)):
        q(f"Kosz{i}", "m_smietnik", x, y + .46, .20, 0)
    q("Jamnik", "m_jamnik", -2.55, y, -1.55, 25)
    q("Banan", "m_banan", 2.65, y, 3.55, 200)
    q("Pisuar", "m_pisuar", -2.75, y, 2.45, 90)
    q("Mobil", "m_mobil", 2.55, y, 1.55, 30)
    q("PlotnoXXL", "m_obraz_xxl", 0, y, 1.02, 0)
    q("Popiersie", "m_popiersie", 2.85, y, -1.85, 320)
    # ciemna sala
    q("Szklo", "m_szklo", 6.25, y, -.35, 0); q("Szklo2", "m_szklo", 4.62, y, -1.75, 45)
    q("Usta", "m_kanapa_usta", 6.35, y, 3.35, 180)
    q("NeonLajk", "m_neon", 4.70, y, 3.70, 150); q("Manekin", "m_manekin", 8.10, y, 1.30, 270)
    # hol
    q("Ekspres", "komputer", -7.15, y + 1.06, -.16, 180, only=("laptop_open",))
    q("Fikus", "m_monstera", -4.55, y, -2.02); q("Hoker", "m_hoker", -6.75, y, .50, 180)
    # magazyn
    q("Skrzynia1", "m_skrzynia_sztuki", -5.95, y, zb + h + .34, 0); q("Skrzynia2", "m_skrzynia_sztuki", -7.98, y, -2.18, 0)
    q("Karton1", "pudlo", -4.35, y, 1.42, 0, only=("box_taped",)); q("Karton2", "pudlo", -4.35, y, 1.42, 0, "Karton1", only=("box_taped",)); q("Folia", "folia", -4.95, y, 1.40, 0)
    q("Gasnica", "gasnica", -7.20, y, 1.45)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


def puddle(g, x, z, w, d, y, seed, slot="@piwo", foam=True):
    """Rozlana kałuża o nierównym brzegu, z bąbelkami piany. Śliskość daje węzeł SlipZone."""
    r = random.Random(seed)
    ph = [r.uniform(0, math.tau) for _ in range(3)]
    R = lambda t: .86 + .10 * math.sin(2 * t + ph[0]) + .07 * math.sin(3 * t + ph[1]) + .04 * math.sin(5 * t + ph[2])
    q = [V(x + w / 2 * R(t) * math.cos(t), y + .007, z + d / 2 * R(t) * math.sin(t)) for t in (math.tau * i / 40 for i in range(40))]
    g.poly(q, slot, V(0, 1, 0), "d")
    for _ in range(3):                                                   # odpryski obok
        t, k = r.uniform(0, math.tau), r.uniform(1.08, 1.25)
        F.lathe(g, (x + w / 2 * k * math.cos(t), y + .001, z + d / 2 * k * math.sin(t)), (0, 1, 0), [(r.uniform(.03, .07), 0), (0, .006)], slot, 14)
    if foam:
        for _ in range(16):
            t = r.uniform(0, math.tau); k = R(t) * r.uniform(.80, .97)
            F.lathe(g, (x + w / 2 * k * math.cos(t), y + .007, z + d / 2 * k * math.sin(t)), (0, 1, 0), [(r.uniform(.010, .026), 0), (0, .006)], "@papier", 10)


def slip_node(name, uid, x, z, y, w, d, grip=.18, chance=2.2):
    return (f'[node name="{name}" type="Area3D" parent="Shell" unique_id={uid}]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, {y:g}, {z:g})\n'
            f'script = ExtResource("slip")\nsize = Vector2({w * .84:.3g}, {d * .84:.3g})\ngrip = {grip:g}\nfall_chance = {chance:g}\n')


def bottle(g, x, y, z, k, slot):
    F.lathe(g, (x, y, z), (0, 1, 0), [(0, 0), (.036 * k, 0), (.038 * k, .01), (.038 * k, .15 * k), (.014, .20 * k), (.013, .25 * k), (.016, .252 * k), (.016, .27 * k), (0, .272 * k)], slot, 14)
    F.lathe(g, (x, y + .05 * k, z), (0, 1, 0), [(.0388 * k, 0), (.0388 * k, .065 * k)], "@papier", 14)


KALUZE = [(5.30, -.55, 1.7, 1.25), (-.70, .95, 2.0, 1.35), (6.55, 2.62, 1.3, 1.0), (-4.45, -1.15, 1.2, 1.1)]


def klub():
    """"Piwnica, klub na parterze": ceglana kamienica z czarnym parterem, neonową szklanką i kałużami piwa w środku."""
    g = sculptor(Walk("klub"))
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    y, c, B, H = .12, 3.80, 4.25, 10.4
    m = g.mass(x0, x1, z0, z1, 0, H + .5, "brick")
    n, s = m.n, m.s
    n.zone(0, "metal_dark"); n.zone(B, "brick")
    for f in (s, m.e, m.w):
        f.zone(0, "concrete"); f.zone(.6, "brick")
    n.door(6.95, 1.50, 2.35, y, light=0, fr="frame_dark", rev="metal_dark", leaf="drzwi_klub", hinge=1, lamp=False, name="Wejscie", mat=False); door_ramp(g, -6.95, z0, 1.50 + .3, y)
    # parter: czarne kasetony, zaślepione witryny z luksferami, pas neonu
    for u in (3.4, .2, -3.0, -6.2):
        n.box(u - 1.25, u + 1.25, .55, 3.05, 0, .07, "wood_dark"); n.box(u - 1.12, u + 1.12, .68, 2.92, .07, .10, "metal_dark")
        n.quad(u - 1.0, u + 1.0, 2.05, 2.80, .102, "glass_block", "d")
    for cell, u, w, t in ((1, 3.95, 1.0, .02), (2, 2.85, 1.0, -.03), (13, .2, 1.75, 0), (1, -2.45, 1.0, -.02), (2, -3.55, 1.0, .03), (3, -6.2, 1.1, .05), (4, 5.55, .62, .02)):
        g.decal_on(n, u, .82 if w > .7 else 1.15, w, w, cell, t, .108 if u < 5 else .012, "klub")
    n.box(-8.95, 8.95, 3.30, 3.42, 0, .16, "metal_dark"); n.box(-8.95, 8.95, B - .16, B + .10, 0, .34, "metal_dark")
    for k, v in ((0, 3.55), (1, 3.70), (2, 3.85)):
        q = [V(-8.6, v, z0 - .10), V(8.6, v, z0 - .10)]
        F.sweep(g, q, .028, ("@neon", "@neon_fiolet", "@neon_cyjan")[k], 8)
        for i in range(13):
            n.box(-8.4 + i * 1.4 - .02, -8.4 + i * 1.4 + .02, v - .05, v + .05, 0, .14, "metal_light", "d")
    n.box(5.75, 8.15, 3.02, 3.20, 0, 1.30, "metal_dark"); n.box(5.95, 7.95, 2.99, 3.02, .15, 1.15, "neon", "d")
    for u in (5.80, 8.10):
        for i in range(2):
            F.sweep(g, [n.P(u, 3.02, 1.24 - i * .5), n.P(u, 3.62, .02)], .014, "@bl_czarna", 8)
    # piętro: okna mieszkań, gzyms, attyka
    for u in (-7.0, -4.2, 4.2, 7.0):
        for v in (5.05, 7.85):
            Facade.win(n, u, v, 1.25, 1.65, nx=2, fr="frame_dark", sill="concrete", lint="concrete")
    for x in (-6.8, -2.3, 2.3, 6.8):
        for v in (5.05, 7.85):
            Facade.win(s, x, v, 1.2, 1.5, nx=2, fr="frame_dark", sill="concrete", lint="concrete")
    for u in (-6.6, 0, 6.6):
        Facade.win(s, u, 2.2, 1.0, .6, nx=2, fr="frame_dark", sill="concrete") if u else s.box(-.6, .6, .1, 2.2, 0, .06, "metal_dark")
    for f in m.all():
        f.band(7.30, .14, .05, "concrete"); f.band(H + .02, .16, .14, "concrete"); f.band(H + .34, .18, .22, "concrete")
    # neon na elewacji: koktajl z kanapą na wykałaczce
    N = lambda u, v, d=.30: n.P(u, v, d)
    n.box(-2.05, 2.05, 4.85, 9.75, .06, .16, "metal_dark")
    tb = lambda q, r, k: F.sweep(g, [N(*p) for p in q], r, k, 10)
    tb([(-1.55, 9.0), (1.55, 9.0), (.06, 6.75), (.06, 5.40), (.95, 5.25), (-.95, 5.25), (-.06, 5.40), (-.06, 6.75), (-1.55, 9.0)], .055, "@neon")
    tb([(-1.12, 8.55), (-.75, 8.62), (-.38, 8.52), (0, 8.60), (.38, 8.52), (.75, 8.62), (1.12, 8.55)], .042, "@neon_cyjan")
    tb([(1.75, 9.60), (-.62, 7.95)], .034, "@neon_zolty")
    K = lambda a, b: (.12 + a * .86 - b * .50, 8.42 + a * .60 + b * .72)                # kanapa nadziana na wykałaczkę
    tb([K(*p) for p in ((-.62, -.18), (.62, -.18), (.62, .18), (.42, .24), (.42, .02), (-.42, .02), (-.42, .24), (-.62, .18), (-.62, -.18))], .040, "@neon_fiolet")
    tb([K(*p) for p in ((-.42, .22), (-.38, .46), (.38, .46), (.42, .22))], .040, "@neon_fiolet")
    for i, (u, v, r_) in enumerate(((-.62, 7.55, .10), (.30, 7.30, .07), (-.1, 7.8, .085), (.55, 7.9, .06))):
        tb([(u + r_ * math.cos(math.tau * k / 14), v + r_ * math.sin(math.tau * k / 14)) for k in range(15)], .018, "@neon_cyjan")
    for u in (-1.5, 1.5):
        for v in (5.1, 9.3):
            n.box(u - .04, u + .04, v - .04, v + .04, .16, .30, "metal_light", "d")
    # szyld: kaseton prostopadły do ściany
    g.box(-5.72, -5.52, 4.65, 7.10, z0 - 1.55, z0 - .25, "metal_dark")
    for sd in (-1, 1):
        ff = Facade(g, V(-5.62 + sd * .10, 0, z0 - .90), V(sd, 0, 0), 1, 0, 2, "metal_dark")
        g.decal_on(ff, 0, 5.55, 1.22, 1.22, 0, 0, .012, "klub"); g.decal_on(ff, 0, 4.70, 1.05, 1.05, 11, 0, .012, "klub")
        F.sweep(g, [ff.P(a, b, .03) for a, b in ((-.60, 4.70), (.60, 4.70), (.60, 7.05), (-.60, 7.05), (-.60, 4.70))], .022, "@neon", 8)
    for v in (4.9, 6.85):
        g.box(-5.65, -5.59, v - .03, v + .03, z0 - .3, z0, "metal_light")
    g.flat(x0, x1, z0, z1, H, .5, "concrete", "concrete")
    for x in (-6.0, 5.2):
        g.hvac(x, 1.8, H, 1.7, 1.3, 1.2)
    club_inside(g, x0, x1, z0, z1, y, c)
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/klub.glb")
    g.mission = {"mission_title": "Last Call", "mission_pay": 1.25, "mission_time": 1.1, "district": 1,
                 "mission_text": "The club closes for good tonight. Get the bar, the pool table and the disco ball out. The floor's wet, and it isn't water. If you run, you fall. The DJ's still playing, because nobody told him."}
    extra = [slip_node(f"Kaluza{i + 1}", 71540010 + i, a, b, y, w, d) for i, (a, b, w, d) in enumerate(KALUZE)]
    extra.append(f'[node name="Swiatla" type="Node3D" parent="Shell" unique_id=71540020]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -0.8, {c - .32:g}, 0.4)\nscript = ExtResource("disco")\n')
    extra.append(f'[node name="Parkiet" type="Node3D" parent="Shell" unique_id=71540021]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -0.8, {y + .0085:g}, 0.35)\nscript = ExtResource("floor")\nscreen = Vector3(-0.8, {c - .59:g}, -0.55)\n')
    turn = lambda deg: (lambda t: f"{math.cos(t):.4g}, 0, {math.sin(t):.4g}, 0, 1, 0, {-math.sin(t):.4g}, 0, {math.cos(t):.4g}")(math.radians(deg))
    for i, (nm, role, deg, a, b, d) in enumerate((("Bramkarz", "bramkarz", -120, -8.22, y, -2.12), ("Didzej", "didzej", 0, .10, y + .54, 3.88), ("Mark", "mark", 0, -2.75, y + .006, 1.65))):
        extra.append(f'[node name="{nm}" type="Node3D" parent="Shell" unique_id={71540030 + i}]\ntransform = Transform3D({turn(deg)}, {a:g}, {b:g}, {d:g})\nscript = ExtResource("guest")\nrole = "{role}"\nkey = {i + 4}\n')
    g.scene(f"{SCN}/klub.tscn", RES + "klub.glb", "klub nocny", (1, 3, 2, 21), H + 2.4, weight=1.0, extra=extra,
            scripts={"slip": "res://scripts/houses/slip_zone.gd", "disco": "res://scripts/houses/disco_lights.gd", "floor": "res://scripts/houses/dance_floor.gd", "guest": "res://scripts/houses/club_guest.gd"})


def club_props(g, y, c, X0, X1, Z0, Z1, xa, za, xb, zc, h):
    """Wszystko, co w klubie żyje albo zostało po gościach: szatnia, rodeo, bar, dymiarka, automat z żalem, bimbrownia. Ludzie: scripts/houses/club_guest.gd."""
    W = lambda ax, cc, sd, a, v=0.0: Facade(g, V(cc, y + v, a) if ax == "x" else V(a, y + v, cc), V(sd, 0, 0) if ax == "x" else V(0, 0, sd), 1, 0, 3, "@bl_czarna"); at = lambda q, f: Facade(q, f.o, f.n, 1, 0, 3, "@bl_czarna")
    S = lambda f, u, v, w, cell, t=0.0, d=.008: g.decal_on(f, u, v, w, w, cell, t, d, "klub2")
    # szatnia: drążek z trzema płaszczami, kontuar, skrzynia z rzeczami znalezionymi, bramkarz z listą
    with rek(g, "klub_szatnia") as q:
        KL.coat_rail(q, X0, -1.55, .15, y); KL.coat_desk(q, X0 + .72, X0 + 1.08, -1.62, -.70, y)
    g.boxes.append(("Szatnia", X0 + .70, X0 + 1.11, y, y + .98, -1.64, -.68)); g.toy("dzwon", X0 + .93, y + 1.05, -1.46, 90, (.16, .18, .16), None, (), ["The coat check guy left in 2009. So did happy hour.", "Ding. The coat didn't answer.", "Ticket 47. There's no coat 47. There never was.", "Five dollars for a coat, ten for regret."])
    with rek(g, "klub_znalezione") as q:
        KL.lost_box(q, -6.02, za - h - .27, y)
    S(W("z", za - h, -1, -6.02), 0, .80, .62, 3, .02); g.toy("znalezione", -6.02, y + .42, za - h - .30, 180, (.74, .50, .46))
    S(W("z", Z0, 1, -8.28), 0, 1.42, .52, 8, -.02); g.toy("bramkarz", -8.22, y + .95, -2.12, 60, (.80, 1.45, .70))
    # rodeo: kanapa, która się broni
    rx, rz = -4.27, .98
    with rek(g, "klub_rodeo") as q:
        KL.rodeo_ring(q, rx, rz, y); KL.rodeo_desk(q, rx - .62, rz - .98, y, 200)
    g.boxes += [("Rodeo", rx - .52, rx + .52, y, y + .30, rz - .52, rz + .52), ("Rodeo", rx - .36, rx + .36, y + .30, y + .95, rz - .26, rz + .26)]
    g.toy("rodeo", rx, y + .38, rz, 90, (1.25, .72, .80), "zab_rodeo"); S(W("x", xa + h, 1, .98), 0, 1.36, .95, 0)
    # didżej, dymiarka, wyświetlacz combo na kratownicy
    with rek(g, "klub_skrzynki") as q:                         # didżej jest niski, więc stoi na skrzynkach po piwie
        KL.crates(q, .10, 3.90, y + .16)
    g.boxes.append(("Skrzynki", -.20, .40, y + .16, y + .54, 3.70, 4.10)); g.lamps.append(("LampaDidzej", .10, y + 2.35, 3.35, .8, 2.2, (.60, .85, 1)))
    g.toy("didzej", .10, y + 1.36, Z1 - .32, 180, (.70, 1.0, .50)); S(W("z", Z1, -1, 1.32), 0, 1.40, .50, 6, .03)
    with rek(g, "klub_dymiarka") as q:
        KL.smoker(q, -1.62, 3.02, y + .16, 180)
    g.boxes.append(("Dymiarka", -1.80, -1.44, y + .16, y + .44, 2.80, 3.26)); g.toy("dymiarka", -1.62, y + .34, 2.98, 180, (.42, .42, .52)); S(W("z", Z1, -1, -1.62), 0, .60, .52, 15, -.02)
    with rek(g, "klub_combo") as q:
        KL.ticker(q, -.80, c - .74, -.55)
    g.toy("mark", -2.75, y + .95, 1.65, 0, (.80, 1.5, .80)); S(W("z", Z0, 1, 1.72), 0, 1.72, .62, 7, .02)
    p, k = V(-2.45, y + .009, 2.42), .30; g.poly([p + V(a, 0, b) for a, b in ((-k, -k), (k, -k), (k, k), (-k, k))], "@klub2", V(0, 1, 0), uv2=[(.25, .75), (0, .75), (0, 1), (.25, 1)])
    # bar z ołtarzem flaszek
    with rek(g, "klub_bar") as q:
        KL.bar(q, 6.45, 7.05, Z0, .55, y)
    g.boxes += [("Bar", 6.43, 7.07, y, y + 1.08, Z0, .58)]; g.toy("drink", 6.72, y + 1.28, -.60, -90, (.95, .42, .62));
    with rek(g, "klub_flaszki") as q:
        KL.shelves(q, X1 - .34, X1, Z0, .60, y)
    g.boxes.append(("PolkiBar", X1 - .34, X1, y, y + 2.7, Z0, .60)); fs = W("z", zc - h, -1, 7.40); F.rb(fs, -.62, .62, 1.12, 2.36, 0, .028, "@bl_czarna", .010); S(fs, 0, 1.15, 1.18, 1, 0, .030); S(W("z", zc - h, -1, 6.05), 0, 1.25, .60, 13, .02); S(W("z", Z0, 1, 5.68), 0, 1.35, .92, 9, .02); S(W("z", Z0, 1, 7.55), 0, 2.35, .62, 2)
    # toaleta: automat z żalem i suszarka
    fa = W("x", X0, 1, 1.86, 1.02)
    with rek(g, "klub_zal") as q:
        KL.dispenser(q, at(q, fa))
    S(fa, 0, .205, .575, 5, 0, .213); g.toy("zal", *fa.P(0, .42, .12), 90, (.64, .90, .26)); fb = W("x", xa - h, -1, 2.52, 1.02)
    with rek(g, "klub_suszarka") as q:
        KL.dryer(q, at(q, fb))
    g.toy("suszarka", *fb.P(0, .15, .10), -90, (.34, .46, .24)); S(W("z", za - h, -1, -7.75), 0, 2.14, .60, 10)
    # zaplecze: bimbrownia
    with rek(g, "klub_bimber") as q:
        KL.still(q, 6.98, zc + h + .27, y)
    S(W("z", zc + h, 1, 7.30), 0, 1.42, .80, 4, -.02); g.toy("bimber", 7.62, y + .55, zc + h + .34, 0, (.60, .80, .46))


def club_inside(g, x0, x1, z0, z1, y, c):
    X0, X1, Z0, Z1, h = x0 + T, x1 - T, z0 + T, z1 - T, .06
    xa, za, xb, zc = -5.20, .55, 4.90, 1.60
    BL, W_ = "@bl_czarna", "@sciana_czarna"
    g.arch("x", xa, -2.15, -.15, y, y + 2.60, slot=BL)
    g.arch("x", xb, -2.20, 1.20, y, y + 2.85, slot=BL)
    g.inner_door("DrzwiToaleta", "z", za, -7.75, y, w=.95, h=2.1, hinge=-1, swing=1, leaf="drzwi_nowoczesne", slot=BL)
    g.inner_door("DrzwiZaplecze", "x", xb, 2.75, y, w=1.6, h=2.45, hinge=-1, swing=1, leaf="drzwi_zaplecze", slot=BL)
    g.room(R4(X0, xa - h, Z0, za - h), y, c, "@sciana_sliwka", "@lastryko", ceil=W_, skirt=BL)
    g.room(R4(X0, xa - h, za + h, Z1), y, c, "@sciana_sliwka", "@plytki_szare", ceil=W_, skirt=BL, lower=(1.6, "@plytki_metro"))
    g.room(R4(xa + h, xb - h, Z0, Z1), y, c, W_, "@podloga_parkiet", ceil=W_, skirt=BL)
    g.room(R4(xb + h, X1, Z0, zc - h), y, c, "@sciana_sliwka", "@lastryko", ceil=W_, skirt=BL)
    g.room(R4(xb + h, X1, zc + h, Z1), y, c, "@sciana_biala", "@beton_garaz", skirt=BL)
    thresholds(g, BL)
    g.slab(x0 + .05, x1 - .05, y - .2, y, z0 + .05, z1 - .05, name="Podloga"); g.slab(x0 + .05, x1 - .05, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    D = lambda ax, cc, sd, a, v, w, cell, t=0.0: g.decal(ax, cc, sd, a, y + v, w, w, cell, t, .006, "klub")
    r = random.Random(21)
    # hol: szatnia z jednym płaszczem, selekcja, plakaty
    club_props(g, y, c, X0, X1, Z0, Z1, xa, za, xb, zc, h)
    D("x", X0, 1, -.70, 2.12, .75, 5); D("z", za - h, -1, -6.72, 1.35, .55, 4, .03)
    D("z", Z0, 1, -5.70, 1.25, .62, 2, -.02); D("z", za - h, -1, -5.65, 1.35, .48, 12, -.03)
    # toalety: dwie kabiny bez drzwi, umywalka, bazgroły
    for x in (-7.42, -6.28):
        g.box(x - .02, x + .02, y + .15, y + 2.05, 2.85, Z1, "@bl_czerwona"); g.box(x - .025, x + .025, y, y + 2.08, 2.82, 2.87, "@chrom"); g.boxes.append(("Kabina", x - .025, x + .025, y, y + 2.08, 2.82, Z1))
    toilet(g, "Sedes1", -8.02, y, Z1 - .37, 180); toilet(g, "Sedes2", -6.85, y, Z1 - .37, 180)
    g.prop("UmywalkaKlub", "res://nowe_assety/sink_pedestal.glb", xa - h - .27, y, 1.75, 270, .95); mirror(g, "x", xa - h, -1, 1.75, y + 1.32, .55, .70)
    D("z", Z1, -1, -8.05, 1.62, .42, 15); D("z", Z1, -1, -6.80, 1.60, .46, 3, .1); D("x", X0, 1, 3.05, 1.55, .55, 1, -.04)
    # parkiet: świecące płyty, kratownica z reflektorami, pusty hak po kuli
    e, tx, tz = .80, -3.20, -1.25
    g.box(tx - .05, tx + 6 * e + .05, y, y + .004, tz - .05, tz + 4 * e + .05, "@chrom", "d")
    g.box(tx, tx + 6 * e, y + .001, y + .0045, tz, tz + 4 * e, BL, "d")            # płyty świecą w scripts/houses/dance_floor.gd
    for za_ in (-.55, 1.35):
        a, b = V(-3.4, c - .24, za_), V(1.8, c - .24, za_)
        L = [V(0, .09, -.09), V(0, .09, .09), V(0, -.07, 0)]
        for l in L:
            F.sweep(g, [a + l, b + l], .014, "@chrom", 8)
        for i in range(16):
            p, q = a + (b - a) * i / 16, a + (b - a) * (i + 1) / 16
            for l, m_ in ((L[0], L[2]), (L[1], L[2]), (L[0], L[1])):
                F.sweep(g, [p + l, q + m_] if i % 2 else [p + m_, q + l], .007, "@chrom", 6)
        for i in range(5):                                                # puszki reflektorów
            p = a + (b - a) * (i + .5) / 5 - V(0, .12, 0)
            d = F.unit(V(.35 * math.sin(i * 2.1), -1, .5 * (1 if za_ < 0 else -1)))
            F.lathe(g, p - V(0, .06, 0) - d * .08, d, [(0, 0), (.055, .004), (.065, .03), (.070, .20), (.064, .20), (.060, .16)], BL, 18)
            F.lathe(g, p - V(0, .06, 0) + d * .078, d, [(.061, 0), (0, .006)], ("@neon", "@neon_cyjan", "@neon_fiolet", "@neon_zolty")[(i + (za_ > 0)) % 4], 16)
    F.lathe(g, (-.8, c, .4), (0, -1, 0), [(0, 0), (.09, 0), (.09, .05), (.03, .06), (.03, .16), (.045, .17), (.045, .20), (0, .21)], "@chrom", 18)
    # podium didżeja
    g.box(-1.95, 2.15, y, y + .16, 2.72, Z1, BL); g.box(-1.96, 2.16, y + .135, y + .165, 2.70, 2.74, "@neon", "d"); g.boxes.append(("Podium", -1.95, 2.15, y, y + .16, 2.72, Z1))
    D("z", Z1, -1, .10, 1.65, 1.60, 11); D("z", Z1, -1, -1.35, 1.55, .8, 2, .04)
    # ślady po klubie: plakaty, rekord flipera, tabliczki
    D("z", Z0, 1, -4.35, 1.05, .95, 1, -.02); D("z", Z0, 1, 2.45, 1.25, .55, 14, .03); D("z", Z0, 1, 3.75, 1.05, .95, 2, .02)
    D("x", xb - h, -1, 1.52, 1.35, .50, 10, .02); D("x", xa + h, 1, 3.45, 2.05, .70, 7)
    ropes(g, [(-5.02, 2.12), (-3.95, 2.02), (-2.88, 2.12)], y)
    
    # zaplecze: regał ze skrzynkami, rozpiska
    with rek(g, "klub_zaplecze") as q_:
        for x in (6.55, 7.60, 8.62):
            q_.box(x - .02, x + .02, y, y + 2.0, Z1 - .45, Z1 - .41, "@stal"); q_.box(x - .02, x + .02, y, y + 2.0, Z1 - .04, Z1, "@stal")
        for v in (.12, .75, 1.38, 1.98):
            q_.box(6.53, 8.64, y + v - .03, y + v, Z1 - .46, Z1, "@tk_szary")
        for j, (x, v) in enumerate(((6.88, .12), (7.30, .12), (7.92, .12), (6.92, .75), (7.95, .75), (8.33, .75), (7.15, 1.38))):    # skrzynki na butelki
            k = ("@bl_czerwona", "@zolty", "@bl_niebieska")[j % 3]
            a, b, u0, u1 = x - .18, x + .18, Z1 - .40, Z1 - .08
            q_.box(a, b, y + v, y + v + .02, u0, u1, k)
            for q in ((a, a + .015, u0, u1), (b - .015, b, u0, u1), (a, b, u0, u0 + .015), (a, b, u1 - .015, u1)):
                q_.box(q[0], q[1], y + v, y + v + .10, q[2], q[3], k); q_.box(q[0], q[1], y + v + .16, y + v + .24, q[2], q[3], k)
            for ix in range(4):
                for iz in range(3):
                    if r.random() < .8:
                        bottle(q_, a + .055 + ix * .083, y + v + .02, u0 + .065 + iz * .095, .95, "@tk_zielen" if j % 2 else "@drewno_ciemne")
    g.boxes.append(("RegalZaplecze", 6.53, 8.64, y, y + 2.0, Z1 - .46, Z1))
    D("x", X1, -1, 2.75, 1.35, .55, 10, -.03)
    for i, k in enumerate(KALUZE):
        puddle(g, *k, y + (.004 if i == 1 else 0), 40 + i)
    with rek(g, "klub_stojak") as q:
        ws = KL.wet_sign(q, 3.98, -1.05, y, 90)
    for w_ in ws:
        g.decal_on(w_, 0, .20, .30, .30, 11, 0, .012, "klub2")
    # światło: ciemno, plamy koloru; reszta w DiscoLights
    g.lamps.append(("LampaParkiet", -.8, c - .8, .4, 1.9, 7.5, (.72, .46, 1))); g.lamps.append(("LampaScena", .1, 2.6, 3.0, 1.4, 4.6, (1, .36, .66)))
    g.lamps.append(("LampaBar", 7.6, y + 2.3, -1.0, 1.5, 4.4, (1, .66, .36))); g.lamps.append(("LampaBilard", 3.0, y + 2.3, .75, 1.3, 3.4, (1, .82, .55))); g.lamps.append(("LampaLoza", -4.0, y + 2.4, 3.0, 1.2, 4.2, (.85, .35, 1)))
    F.sweep(g, [V(3.0, c, .75), V(3.0, y + 2.42, .75)], .008, BL, 8)
    F.lathe(g, (3.0, y + 2.18, .75), (0, 1, 0), [(.30, 0), (.27, .07), (.12, .20), (.04, .26), (0, .265)], "@tk_zielen", 26); F.lathe(g, (3.0, y + 2.19, .75), (0, 1, 0), [(0, .16), (.10, .15), (.285, 0)], "@klosz", 26)
    g.light("LampaHol", -6.9, c, -.95, 1.7, 5.2, (1, .62, .70), style="klosz"); g.light("LampaToaleta", -7.0, c, 2.2, 1.1, 4.4, (.86, .95, 1), style="rura"); g.light("LampaZaplecze", 6.8, c, 2.7, 1.2, 4.6, (.95, .98, 1), style="rura")
    for a in (("x", xa - h, -1, .10, y), ("z", za + h, 1, -7.05, y), ("x", xb + h, 1, 3.75, y)):
        g.switch(*a)
    q = g.slot
    q("KonsolaDJ", "m_konsola_dj", .10, y + .16, 3.30, 180)
    q("KolumnaL", "m_kolumna", -2.42, y, Z1 - .34, 180); q("KolumnaP", "m_kolumna", 2.62, y, Z1 - .34, 180)
    q("Kula", "m_kula_disco", 1.62, y + .16, 3.25, 180)
    q("LozaVip", "m_loza", -3.95, y, Z1 - .58, 180); q("Loza2", "m_loza", -2.35, y, Z0 + .58, 0)
    q("SzafaGrajaca", "m_szafa_grajaca", -.62, y, Z0 + .37, 0); q("Fliper", "m_fliper", .85, y, Z0 + .76, 0)
    q("Bilard", "m_bilard", 3.0, y, .75, 90)
    q("Pilkarzyki", "m_pilkarzyki", 3.05, y, Z0 + .68, 0)
    for i, z in enumerate((-2.05, -1.35, -.65, .10)):
        q(f"Stolek{i}", "m_hoker_barowy", 5.98, y, z, 90)
    q("NeonLajk", "m_neon", 4.05, y, 3.88, 180)
    q("Pufa", "m_pufa", -6.08, y, -1.82, 330)
    q("Beczka1", "m_beczka", 8.30, y, 2.05); q("Beczka2", "m_beczka", 8.32, y, 2.54, 40); q("Beczka3", "m_beczka", 5.35, y, 3.80, 80); q("Beczka4", "m_beczka", 5.88, y, 3.75, 10)
    q("Karton", "pudlo", 8.24, y, 3.20, 0, only=("box_taped",))
    q("Gasnica", "gasnica", -5.45, y, .28)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


def czwarte():
    """Kamienica w pierzei: trzy sklepy, wąska klatka z duszą i mieszkanie na czwartym piętrze. Windy brak."""
    g = Walk("czwarte")
    x0, x1, z0, z1 = -8.95, 8.95, -2.85, 4.45
    Y = [.15, 3.45, 6.45, 9.45, 12.45]
    ct, H = 15.30, 15.70
    zc = (z0 + z1) / 2
    m = g.mass(x0, x1, z0, z1, 0, H + .55, "plaster")
    n, s = m.n, m.s
    for f in (n, s, m.e, m.w):
        f.zone(0, "stone"); f.zone(3.30, "plaster")
    sx = 2.86                                           # oś klatki
    # parter: sklepy i brama
    n.shop(-8.55, -4.75, 2.55, 0, "frame_dark", awning=True, sign=True, sh=.5)         # u = -x: prawa strona
    n.shop(-1.10, 3.75, 2.55, .5, "frame_brown", awning=False, sign=True, sh=.5)
    n.shop(4.05, 8.60, 2.55, 1, "door", awning=True, sign=True, sh=.5)
    n.door(-sx, 1.3, 2.35, Y[0], light=.35, fr="frame_dark", rev="stone", sur="trim", leaf="drzwi_kamienica", hinge=1, name="Brama", mat=False); door_ramp(g, sx, z0, 1.3 + .3, Y[0])
    g.decal_on(n, -sx - 1.12, 2.05, .46, .46, 11, 0, .012, "klatka")
    for a, b, v0, v1, d in ((-sx - 1.02, -sx - .84, .0, 2.95, .10), (-sx + .84, -sx + 1.02, .0, 2.95, .10)):
        n.box(a, b, v0, v1, 0, d, "trim", back=True)
    n.box(-sx - 1.10, -sx + 1.10, 3.02, 3.16, 0, .30, "trim", back=True)
    n.band(3.28, .22, .16)
    # okna: na 1-3 piętrze nieprawdziwe (tam nie wejdziemy), na 4 i na klatce prawdziwe
    X = [-7.05, -4.60, -2.05, .12, sx, 5.35, 7.45]
    fake = lambda f, *a, **k: Facade.win(f, *a, **k)
    r = random.Random(5)
    for lv in range(1, 5):
        y = Y[lv]
        for i, x in enumerate(X):
            real = i == 4 or (lv == 4 and x < 1.5)
            k = dict(fr="frame_white", ny=[.66], sur="trim", lint=("tri" if lv == 1 else "corn") if lv < 4 and i != 4 else None)
            h = 1.65 if i != 4 else 1.45
            v = y + .85 if i != 4 else y + .95
            if lv == 4 and i == 2:                                          # okno przerobione na drzwi: tędy jeździ kosz
                n.door(-x, 1.10, 2.13, y, light=.30, fr="frame_white", lamp=False, reg=False, sur="trim", leaf="drzwi_taras", hinge=-1, name="DrzwiKosz", bell=False, mat=False)
            elif real:
                k.pop("lint")
                n.win(-x, v, 1.10 if i != 4 else 1.0, h, extra="box" if lv == 4 and i in (0, 2) else None, **k)
            elif i in (1, 5) and lv < 4:
                n.balcony(-x, y + .10, 1.9, .85, "bars", "stone", brackets=True, junk=(lv + i) % 2 == 0)
            else:
                fake(n, -x, v, 1.10, h, extra=r.choice([None, None, "box"]), **k)
        if lv > 1:
            n.band(y - .02, .10, .06, ext=False)
    for f, sg in ((n, 1),):
        f.pilasters([-8.72, 8.72], 3.5, H - .1, .40, .08)
        f.pilasters([-sx - 1.02, -sx + 1.02], 3.5, H - .1, .26, .06)
    for f in (n, m.e, m.w):
        f.band(H - .08, .14, .2); f.band(H + .06, .18, .42)
    n.dentils(H - .22)
    # podwórko
    for lv in range(1, 5):
        y = Y[lv]
        for x, w, h, v in ((-7.30, 1.15, 1.5, .85), (-5.00, 1.15, 1.5, .85), (-2.46, .8, .9, 1.45), (.12, 1.15, 1.45, .95), (6.6, 1.15, 1.5, .85)):
            if lv == 4 and x < 1.5:
                s.win(x, y + v, w, h, ny=[.66], sur=None)
            else:
                fake(s, x, y + v, w, h, ny=[.66])
        if lv > 1 or True:
            ym = (Y[lv - 1] + Y[lv]) / 2
            s.win(sx, ym + .95, 1.0, 1.35, ny=[.66], fr="frame_brown")
    s.pipe(-4.0, .1, H - .2); s.pipe(4.9, .1, H - .2)
    n.pipe(8.86, .1, H - .3)
    # dach
    g.flat(x0, x1, z0, z1, H, .55, "plaster", "zinc")
    g.stairhead(5.6, 2.6, H, 2.0, 1.8, 2.1, "plaster")
    g.chimney(-6.6, 1.0, H, H + 1.6, 1.6, .5); g.chimney(-1.0, 2.6, H, H + 1.5, 1.1, .45); g.chimney(7.6, .4, H, H + 1.5, 1.3, .45)
    g.antenna(-3.6, 1.6, H, 2.4); g.dish((-8.0, H + .9, -2.0), (.3, .5, -.9)); g.skylight(sx, 1.6, H); g.vent(.8, .2, H)
    n.box(-1.2 + .0, 1.2, H + .3, H + 1.35, -.25, .04, "plaster", back=True); n.box(-1.35, 1.35, H + 1.35, H + 1.5, -.35, .16, "trim", back=True)
    g.decal_on(n, 0, H + .42, .86, .86, 11, 0, .046, "klatka")
    staircase(g, sx, z0, z1, Y, ct)
    flat4(g, x0, z0, z1, Y[4], ct)
    # kosz na linie (stairkit.py, FreightHoist z silnikiem): wysięgnik nad drzwiami, próg, kasety na górze i na dole
    kx, y4 = -2.05, Y[4]; O_ = frame((kx, y4 + 2.74, z0), 180); kz = z0 - .30 - .04 - .55; top_ = y4 - .06 - .02
    with rek(g, "kam_wysiegnik") as q:
        SC.outrigger(q, O_, 1.61); SC.ledge(q, frame((kx, y4, z0), 180)); SC.control(q, frame((kx - .66, y4 + 1.12, z0 - .15), 90)); K_ = frame((kx - 1.02, 1.25, z0 - .62), 180); SC.control(q, K_); SC.K.tube(q, [K_(0, -1.25, -.03), K_(0, .24, -.03)], .032, "stal", 11, 1); SC.K.lathe(q, K_(0, -1.25, -.03), [(0, 0), (.13, 0), (.13, .02), (.04, .04)], "stal", 18, 1)
    g.boxes += [("ProgKosza", kx - .68, kx + .68, y4 - .12, y4, z0 - .30, z0), ("PoreczA", kx - .66, kx - .60, y4, y4 + 1.0, z0 - .30, z0), ("PoreczB", kx + .60, kx + .66, y4, y4 + 1.0, z0 - .30, z0), ("KasetaDol", kx - 1.10, kx - .94, 0, 1.45, z0 - .70, z0 - .56)]
    lo = lambda p_: f"{kx - p_[0]:.4g}, {p_[1] - .02:.4g}, {kz - p_[2]:.4g}"
    basket = node("Kosz", "Node3D", 71590050, "hoist", kx, .02, kz, 180, 'platform = ExtResource("kosz")\nflap = ExtResource("klapa")\ngate = ExtResource("szlaban")\nworks = NodePath("")\nmotor = true\ngate_front = true\nsides = 0.55\n'
                  f'top = {top_:.4g}\nsize = Vector3(1.36, 0.06, 1.1)\nroof = {y4 + 2.56:.4g}\nropes = PackedFloat32Array(0)\nrope_z = 0.0\nrope_low = 2.0\nheavy = 70.0\ndrive = 1.15\nfall = 7.0\nhurt = 11.0\nposts = PackedVector3Array({lo((kx - 1.02, 1.25, z0 - .70))}, {lo((kx - .56, y4 + 1.12, z0 - .15))})\npost_yaw = PackedFloat32Array(0, 90)\ngate_at = Vector3(-0.55, {top_ + .06 + .95:.4g}, -0.60)\ngate_yaw = 0.0\n')
    g.foot = [x0, x1, z0, z1]
    g.style = "com"
    g.finish()
    g.write(f"{OUT}/czwarte.glb")
    g.mission = {"mission_title": "Fourth Floor, No Elevator", "mission_pay": 1.3, "mission_time": 1.3, "district": 1,
                 "mission_text": "Fourth floor. There's no elevator and there won't be. Light things can go down in the basket through the window (up to 70 kg, anything heavier flies). The couch got in somehow in 1938, so somehow it has to go down the stairs. Keep it quiet, the neighbors throw slippers."}
    g.scene(f"{SCN}/czwarte.tscn", RES + "czwarte.glb", "building with no elevator", (5, 2, 3, 11), 17.4, weight=1.0, extra=[basket] + g.nosy,
            scripts={"hoist": "res://scripts/houses/freight_hoist.gd"} | {k: f"res://assets/models/zlecenia/zab_{v}.glb" for k, v in (("kosz", "kosz_linowy"), ("klapa", "kosz_klapa"), ("szlaban", "szlaban"))} | stair_scripts())


HOUSE = [(1, 1, "babcia"), (1, -1, "plotkarz"), (2, 1, "nerwus"), (2, -1, "plotkarz"), (3, 1, "plotkarz"), (3, -1, "nerwus"), (4, -1, "babcia")]          # (piętro, strona, kto)
BLOCK = [(1, 1, "plotkarz"), (2, 1, "nerwus"), (3, 1, "babcia")]


def staircase(g, sx, z0, z1, Y, ct):
    a, b = sx - 1.36, sx + 1.36                         # 1.50..4.22
    Z0, Z1 = z0 + T, z1 - T                             # -2.57..4.17
    f0, f1 = -.15, 2.55                                 # biegi między podestami
    A, B = (a, sx - .06), (sx + .06, b)
    wh, la = ST["wall"], ST["la"]
    dz = -1.32                                          # drzwi do mieszkań
    M = [(p + q) / 2 for p, q in zip(Y, Y[1:])]
    g.inner_door("DrzwiMieszkanie", "x", a - .10, dz, Y[4], w=1.0, h=2.1, t=.20, leaf="drzwi_mieszkanie", hinge=1, swing=-1, slot="@drewno_mahon")
    top = Y[4]
    if ST["lift"]:
        for i, y in enumerate(Y):
            g.arch("x", b + .0625, dz - .58, dz + .58, y, y + 2.14, t=.125, slot="@stal")
    who = BLOCK if ST["lift"] else HOUSE
    for i, sd, _ in who:
        neighbour_hole(g, a if sd > 0 else b, sd, dz, Y[i])
    # ściany: krem, a na dole zielona lamperia z ciemnym paskiem, która idzie za schodami
    L = 1.30
    for c, side in ((a, 1), (b, -1)):
        hs = g.holes_on("x", c, Z0, Z1, Y[0], ct)
        g.plane("x", c, Z0, Z1, Y[0], ct, side, [(0, wh)], hs)
        g.wall_col("x", c - side * .03, Z0, Z1, Y[0], ct, .06, hs)
        q = c + side * .004
        def slope(ya, yb, za, zb):
            for d, v0, v1, sl in ((0, 0, L, la), (.002, L, L + .035, ST["pas"])):
                g.poly([V(q + side * d, ya + v0, za), V(q + side * d, yb + v0, zb), V(q + side * d, yb + v1, zb), V(q + side * d, ya + v1, za)], sl, V(side, 0, 0))
        def level(y, u0, u1):
            for d, v0, v1, sl in ((0, 0, L, la), (.002, L, L + .035, ST["pas"])):
                g.plane("x", q + side * d, u0, u1, y + v0, y + v1, side, [(0, sl)], hs)
        for i in range(5):
            level(Y[i], Z0, f0)
            if i < 4:
                level(M[i], f1, Z1)
                slope(Y[i], M[i], f0, f1) if side > 0 else slope(M[i], Y[i + 1], f1, f0)
        if side < 0:
            level(Y[0], f0, f1)
    for c, side in ((Z0, 1), (Z1, -1)):
        hs = g.holes_on("z", c, a, b, Y[0], ct)
        g.plane("z", c, a, b, Y[0], ct, side, [(0, wh)], hs)
        g.wall_col("z", c - side * .03, a, b, Y[0], ct, .06, hs)
        for y in (Y if side > 0 else M):
            for d, v0, v1, sl in ((.004, 0, L, la), (.006, L, L + .035, ST["pas"])):
                g.plane("z", c + side * d, a, b, y + v0, y + v1, side, [(0, sl)], hs)
    g.poly([V(a, ct, Z0), V(b, ct, Z0), V(b, ct, Z1), V(a, ct, Z1)], "@sufit", V(0, -1, 0))
    g.slab(a - .2, b + .2, ct, ct + .1, Z0 - .1, Z1 + .1, name="SufitKlatka")
    # podesty
    def deck(y, za, zb, edge, t=.20, under=True):
        g.poly([V(a, y, za), V(b, y, za), V(b, y, zb), V(a, y, zb)], "@lastryko", V(0, 1, 0))
        if under:
            g.poly([V(a, y - t, za), V(b, y - t, za), V(b, y - t, zb), V(a, y - t, zb)], "@sufit", V(0, -1, 0))
            c = za if edge < 0 else zb
            g.poly([V(a, y - t, c), V(b, y - t, c), V(b, y, c), V(a, y, c)], "@listwa_biala", V(0, 0, edge))
            g.slab(a - .05, b + .05, y - t, y, za, zb, name="Podest")
        k = .10                                        # ciemna obwódka
        for r in ((a + .06, b - .06, za + .06, za + .06 + .05), (a + .06, b - .06, zb - .11, zb - .06), (a + .06, a + .11, za + .11, zb - .11), (b - .11, b - .06, za + .11, zb - .11)):
            g.poly([V(r[0], y + .002, r[2]), V(r[1], y + .002, r[2]), V(r[1], y + .002, r[3]), V(r[0], y + .002, r[3])], ST["pas"], V(0, 1, 0))
    deck(Y[0], Z0, f1, 1, under=False)
    g.slab(a - .3, b + .3, -.05, Y[0], z0 + .05, f1 + .1, name="Podloga")
    for y in Y[1:]:
        deck(y, Z0, f0, 1)
    g.slab(a - .12, a + .02, top - .2, top, dz - .53, dz + .53, name="Prog")      # pod drzwiami mieszkania: bez tego między podłogą a podestem była szpara
    for y in M:
        deck(y, f1, Z1, -1)
    # biegi
    for i in range(4):
        k = 10 if i == 0 else 9
        run(g, *A, f0, f1, Y[i], M[i], k, "x1", closed=i == 0)
        run(g, *B, f1, f0, M[i], Y[i + 1], k, "x0")
        post(g, sx, f1 + .04, M[i]); post(g, sx, f0 - .04, Y[i])
    post(g, sx, f0 - .04, top)
    iron(g, (a, f0 - .04), (sx, f0 - .04), top)
    # pod schodami: komórka i kratka
    g.poly([V(B[0] - .12, Y[0], f1), V(b, Y[0], f1), V(b, M[0] - .2, f1), V(B[0] - .12, M[0] - .2, f1)], wh, V(0, 0, -1))
    g.boxes.append(("Komorka", A[0], b, Y[0], M[0] - .2, f1, f1 + .1))
    f = Facade(g, V(sx + .72, Y[0], f1), V(0, 0, -1), 1, 0, 2, "@drewno_ciemne")
    for i in range(6):
        F.rb(f, -.42 + i * .14, -.285 + i * .14, .02, 1.30, 0, .028, "@drewno_ciemne", .006)
    for v in (.25, 1.05):
        F.rb(f, -.42, .42, v - .05, v + .05, .024, .044, "@drewno_ciemne", .006); F.rb(f, .16, .44, v - .018, v + .018, .044, .052, ST["iron"], .004)
    F.rb(f, -.36, -.28, .62, .72, .028, .050, "@zloto", .008); F.lathe(g, f.P(-.32, .655, .05), f.n, [(.012, 0), (0, .002)], "@czarny", 10)
    g.decal_on(f, .02, .60, .40, .40, 13, .03, .032, "klatka")
    if ST["lift"]:
        block_hall(g, a, b, dz, Y, M, Z1)
    else:
        old_hall(g, sx, a, b, dz, Y, M)
    # liczniki prądu i rury na półpiętrach, kaloryfer na dole
    for i, y in enumerate(M):
        f = Facade(g, V(a, y, 3.75), V(1, 0, 0), 1, 0, 3, "@grzejnik")
        F.sweep(g, [V(a + .05, y - 1.4 if i else Y[0], Z1 - .06), V(a + .05, y + 1.62, Z1 - .06)], .022, "@grzejnik", 10)
        for v in (.4, 1.2):
            F.rb(Facade(g, V(a, y, Z1 - .06), V(1, 0, 0), 1, 0, 3, "@stal"), -.035, .035, v, v + .03, 0, .08, "@stal", .004)
    F.sweep(g, [V(a + .05, M[3] + 1.5, Z1 - .06), V(a + .05, ct, Z1 - .06)], .022, "@grzejnik", 10)
    for i, y in enumerate(Y):
        g.light(f"LampaKlatka{i}", sx, (Y[i + 1] - .2) if i < 4 else ct, -1.4, 1.25, 4.6, (1, .84, .62), "klosz")
    for i, y in enumerate(M):
        g.light(f"LampaPolpietro{i}", sx, (M[i + 1] - .2) if i < 3 else ct, 3.35, .8, 3.8, (1, .84, .62), "klosz")
    for i, y in enumerate(Y):
        g.switch("x", *((a, 1) if ST["lift"] else (b, -1)), -2.30, y)


def old_hall(g, sx, a, b, dz, Y, M):
    # skrzynki na listy, tablica ogłoszeń, gaśnica
    D = lambda c, side, z, y, w, cell, t=0.0: g.decal("x", c, side, z, y, w, w, cell, t, .010, "klatka")
    f = Facade(g, V(a, Y[0], -1.45), V(1, 0, 0), 1, 0, 3, "@drewno_jasne")
    F.rb(f, -.72, .72, 1.12, 2.02, 0, .03, "@drewno_ciemne", .008); F.rb(f, -.67, .67, 1.17, 1.97, .02, .034, "@karton", .004)
    for u, v, w, c, t in ((-.42, 1.44, .46, 4, .03), (.04, 1.46, .42, 14, -.04), (.44, 1.42, .48, 8, .02), (-.40, 1.17, .30, 9, 0), (.12, 1.17, .30, 7, .06)):
        g.decal_on(f, u, v, w, w, c, t, .038, "klatka")
    for i in range(1, 5):
        D(b, -1, -.52, Y[i] + 1.50, .44, i - 1)          # numer piętra przy schodach
    D(a, 1, 3.35, M[0] + 1.42, .44, 5, .03); D(a, 1, 3.40, M[2] + .35, .75, 9); D(b, -1, 3.30, M[3] + 1.10, .42, 14, -.03); D(b, -1, 1.2, M[2] + 1.95, .42, 12)
    for k, (i, sd, who) in enumerate(HOUSE):
        neighbour(g, a if sd > 0 else b, sd, dz, Y[i], who, k + 1)
    N2 = lambda c, side, z, y, w, cell, t=0.0: g.decal("x", c, side, z, y - w / 2, w, w, cell, t, .010, "klatka2")
    N2(b, -1, -.50, Y[0] + 1.62, .52, 5, .03); N2(b, -1, 1.2, M[0] + 2.05, .50, 2, -.02); N2(a, 1, 1.0, Y[1] + 2.05, .48, 15, .03); N2(b, -1, 1.2, M[1] + 2.05, .48, 11, .02); N2(a, 1, 1.0, Y[2] + 2.05, .48, 9, -.03); N2(b, -1, 1.2, M[3] + 2.0, .48, 10, .02); N2(a, 1, 1.0, Y[3] + 2.05, .50, 13, -.02); N2(a, 1, -2.32, Y[1] + 1.50, .40, 14, .02)
    for i, y in enumerate(M):
        with rek(g, f"kam_polpietro{i}") as q:
            SC.landing(q, a, b, 4.15, y, i)
    cx0, cx1 = sx + .08, b - .02
    with rek(g, "kam_komorka") as q:
        SC.cellar(q, cx0, cx1, .90, 2.50, Y[0])
    g.boxes += [("KatWozek", cx0, cx1, Y[0], Y[0] + 1.0, 1.72, 2.50), ("KatSkrzynki", cx1 - .62, cx1, Y[0], Y[0] + .75, .94, 1.36)]; g.toy("wozek_ziemniaki", cx0 + .62, Y[0] + .62, 2.0, 180, (1.1, .9, .5)); N2(b, -1, 1.62, Y[0] + 1.35, .46, 6, -.03)
    with rek(g, "kam_skrzynki") as q:
        SC.mailboxes(q, Facade(q, V(b, Y[0], -1.55), V(-1, 0, 0), 1, 0, 3, "white"), "tk_zielen", "bl_biala")


def block_hall(g, a, b, dz, Y, M, Z1):
    """Klatka w bloku: drzwi windy na każdym piętrze, skrzynki, tablica na półpiętrze, zsyp, malowane numery."""
    D = lambda c, side, z, y, w, cell, t=0.0: g.decal("x", c, side, z, y, w, w, cell, t, .010, "blok")
    for i, y in enumerate(Y):
        hs = g.holes_on("x", b + .0625, dz - 1.0, dz + 1.0, y - .22, y + 2.78)
        g.plane("x", b + .125, dz - 1.0, dz + 1.0, y - .22, y + 2.78, 1, [(-1, "@beton_garaz")], hs)     # szyb od strony kabiny
        g.box(b, b + .135, y - .012, y + .002, dz - .58, dz + .58, "@stal", "b", skip=("y0",))          # próg z rowkami
        for q in (.055, .085):
            g.box(b + q - .006, b + q + .006, y + .002, y + .003, dz - .56, dz + .56, "@czarny", "b", skip=("y0",))
        f = Facade(g, V(b, y, dz), V(-1, 0, 0), 1, 0, 3, "@stal")
        s = f.u[2]
        F.rb(f, -.20, .20, 2.27, 2.51, 0, .050, "@bl_czarna", .012)                                     # wyświetlacz
        F.rb(f, -.17, .17, 2.30, 2.48, .046, .053, "@ekran", .004)
        u = s * -.84
        F.rb(f, u - .055, u + .055, 1.02, 1.28, 0, .018, "@stal", .010)
        F.lathe(g, f.P(u, 1.15, .018), f.n, [(.032, 0), (.030, .006), (.022, .008), (.020, .016), (0, .018)], "@bl_czerwona", 20)
        for e in (-.035, .035):
            for v in (1.04, 1.26):
                F.lathe(g, f.P(u + e, v, .018), f.n, [(.006, 0), (0, .004)], "@zeliwo", 8)
        D(b, -1, -.44, y + 1.52, .50, i)
    D(b, -1, -2.33, Y[0] + 1.42, .38, 6, .03); D(b, -1, -2.33, Y[2] + 1.42, .38, 6, -.02)
    with rek(g, "blok_skrzynki") as q:
        SC.mailboxes(q, Facade(q, V(a, Y[0], -1.45), V(1, 0, 0), 1, 0, 3, "white"), "bl_niebieska", "bl_biala")
    N2 = lambda c, side, z, y, w, cell, t=0.0: g.decal("x", c, side, z, y - w / 2, w, w, cell, t, .010, "klatka2")
    N2(b, -1, -2.33, Y[1] + 1.55, .40, 5, .03); N2(b, -1, -2.33, Y[3] + 1.55, .44, 14, -.02); N2(b, -1, -2.33, Y[4] + 1.55, .44, 4, .02); N2(a, 1, 1.0, Y[1] + 2.05, .48, 15, .03); N2(a, 1, 1.0, Y[2] + 2.05, .48, 9, -.03); N2(b, -1, 1.2, M[1] + 2.05, .48, 11, .02); N2(a, 1, 1.0, Y[3] + 2.05, .48, 7, .02)
    cx = (a + b) / 2
    for i, y in enumerate(M):
        with rek(g, f"blok_polpietro{i}") as q:
            SC.sill(q, cx, Z1 - .02, y + .95, i * 3 + 2)
            if i == 1:
                L_ = frame((a, y, 3.32), 90); SC.sledge(q, lambda p_, v_, c_: L_(p_ * .976 - v_ * .218, 1.78 + p_ * .218 + v_ * .976, c_))
    f = Facade(g, V(a, M[0], 3.36), V(1, 0, 0), 1, 0, 3, "@drewno_jasne")
    F.rb(f, -.68, .68, 1.10, 1.98, 0, .03, "@stal", .008); F.rb(f, -.64, .64, 1.14, 1.94, .02, .034, "@tk_zielen", .004)
    for u, v, w, c, t in ((-.40, 1.42, .46, 13, .03), (.05, 1.44, .42, 12, -.04), (.44, 1.36, .50, 8, .02), (-.05, 1.15, .27, 15, 0)):
        g.decal_on(f, u, v, w, w, c, t, .038, "blok")
    D(b, -1, 3.30, M[1] + .75, .90, 14); D(a, 1, 3.40, M[2] + 1.45, .55, 9, .05); D(b, -1, 3.30, M[3] + 1.40, .46, 12, -.03); D(a, 1, 3.40, M[3] + 1.4, .46, 13, .02)
    for i, y in enumerate(M[:3]):                    # zsyp: rura i klapa
        x, z = b - .20, Z1 - .20
        F.sweep(g, [V(x, (M[i - 1] + 1.0) if i else Y[0], z), V(x, M[i + 1] - .2 if i < 2 else M[2] + 2.8, z)], .15, "@stal", 20)
        F.lathe(g, (x, y, z), (0, 1, 0), [(.15, 0), (.175, .01), (.175, .04), (.15, .05)], "@zeliwo", 20)
        q = Facade(g, V(x - .02, y, z - .14), V(0, 0, -1), 1, 0, 3, "@stal")
        F.rb(q, -.15, .15, .78, 1.08, -.05, .035, "@zeliwo", .012); F.rb(q, -.12, .12, .81, 1.05, .03, .046, "@stal", .010); F.rb(q, -.06, .06, 1.00, 1.02, .046, .075, "@czarny", .005)
        g.boxes.append(("Zsyp", x - .17, x + .17, y, y + 2.2, z - .19, z + .17))
        g.decal_on(q, -.02, 1.12, .28, .28, 11, 0, .040, "blok")
    for k, (i, sd, who) in enumerate(BLOCK):
        neighbour(g, a, sd, dz, Y[i], who, k + 2)


def tile_stove(g, x0, x1, z0, z1, y):
    """Piec kaflowy: cokół, kafle z ramką, gzyms, drzwiczki. Front w stronę -Z."""
    s = "@kafle_piec"
    xc, w = (x0 + x1) / 2, x1 - x0
    g.box(x0 - .04, x1 + .04, y, y + .10, z0 - .04, z1, "@zeliwo")
    g.box(x0 + .02, x1 - .02, y + .10, y + 2.12, z0 + .02, z1, s)
    for f, ww in ((Facade(g, V(xc, y, z0 + .02), V(0, 0, -1), 1, 0, 3, s), w - .04), (Facade(g, V(x0 + .02, y, (z0 + z1 + .02) / 2), V(-1, 0, 0), 1, 0, 3, s), z1 - z0 - .02), (Facade(g, V(x1 - .02, y, (z0 + z1 + .02) / 2), V(1, 0, 0), 1, 0, 3, s), z1 - z0 - .02)):
        n = round(ww / .215)
        for j in range(9):
            for i in range(n):
                u, v = -ww / 2 + ww * i / n, .12 + j * .222
                if abs(f.n[2]) > .5 and i in (1, 2) and j in (1, 2, 5):
                    continue
                a = ww / n
                F.rb(f, u + .004, u + a - .004, v + .004, v + .218, 0, .020, s, .008)
                F.rb(f, u + .035, u + a - .035, v + .035, v + .187, .016, .030, s, .012)
    f = Facade(g, V(xc, y, z0 + .02), V(0, 0, -1), 1, 0, 3, s)
    for v0, v1 in ((.36, .76), (1.25, 1.44)):            # drzwiczki żeliwne
        F.rb(f, -.20, .20, v0, v1, 0, .030, "@zeliwo", .010); F.rb(f, -.165, .165, v0 + .035, v1 - .035, .026, .044, "@zeliwo", .012)
        F.lathe(g, f.P(.135, (v0 + v1) / 2, .044), f.n, [(.016, 0), (.008, .008), (.008, .024), (.017, .032), (.012, .044), (0, .046)], "@zloto", 12)
    for i in range(5):
        f.box(-.10 + i * .045, -.08 + i * .045, .42, .52, .044, .046, "@swiatlo")
    for a, b, v0, v1, d in ((-.05, w + .05, 2.10, 2.17, .05), (-.08, w + .08, 2.17, 2.26, .08), (-.04, w + .04, 2.26, 2.30, .04)):
        g.soft_hexa([[[V(p, y + q, r) for r in (z0 - d, z1)] for q in (v0, v1)] for p in (x0 + a, x0 + b)], s, b=.014)
    q = [(-w * .36, 2.30), (-w * .30, 2.40), (-.10, 2.44), (0, 2.52), (.10, 2.44), (w * .30, 2.40), (w * .36, 2.30)]
    g.poly([V(xc + a, y + b, z0 + .02) for a, b in q], s, V(0, 0, -1))
    g.poly([V(xc + a, y + b, z0 + .08) for a, b in q], s, V(0, 0, 1))
    for a, b in zip(q, q[1:]):
        g.poly([V(xc + a[0], y + a[1], z0 + .02), V(xc + b[0], y + b[1], z0 + .02), V(xc + b[0], y + b[1], z0 + .08), V(xc + a[0], y + a[1], z0 + .08)], s, V(a[1] - b[1], b[0] - a[0], 0))
    g.box(x0 - .10, x1 + .10, y, y + .012, z0 - .45, z0 - .04, "@stal", skip=("y0",))      # blacha przed paleniskiem
    g.boxes.append(("Piec", x0 - .06, x1 + .06, y, y + 2.45, z0 - .06, z1))


def rosette(g, x, z, y, r=.42):
    """Gipsowa rozeta na suficie."""
    F.lathe(g, (x, y, z), (0, -1, 0), [(r, 0), (r, .012), (r * .93, .028), (r * .84, .030), (r * .78, .014), (r * .45, .012), (r * .38, .030), (r * .26, .036), (0, .036)], "@gips", 36)
    for i in range(12):
        t = math.tau * i / 12
        F.lathe(g, (x + math.cos(t) * r * .62, y - .006, z + math.sin(t) * r * .62), (0, -1, 0), [(r * .12, 0), (r * .10, .014), (0, .022)], "@gips", 12)


def flat4(g, x0, z0, z1, y, c):
    X0, X1, Z0, Z1 = x0 + T, 1.30, z0 + T, z1 - T        # -8.67..1.30, -2.57..4.17
    xa, xb, za, zb, xc, xd = -1.16, -5.36, .36, 1.56, -1.16, -3.76
    wh, jo = "@sciana_krem", "@jodelka"
    # przejścia
    g.arch("x", xa, -1.80, -.25, y, y + 2.30)
    g.inner_door("DrzwiKuchnia", "z", za, .50, y, w=1.10, hinge=1, swing=1)
    g.inner_door("DrzwiSypialnia", "x", xb, .80, y, w=.95, hinge=1, swing=-1)
    g.inner_door("DrzwiGabinet", "z", zb, -4.65, y, w=.95, hinge=-1, swing=1)
    g.inner_door("DrzwiLazienka", "z", zb, -2.95, y, w=.9, hinge=-1, swing=1, leaf="drzwi_lazienka")
    h = .06
    g.room(R4(xa + h, X1, Z0, za - h), y, c, wh, jo, crown="@gips")
    g.room(R4(xa + h, X1, za + h, Z1), y, c, "@sciana_mieta", "@plytki_szachownica", crown="@gips")
    g.room(R4(xb + h, xa - h, Z0, zb - h), y, c, "@sciana_morela", jo, crown="@gips")
    g.room(R4(X0, xb - h, Z0, zb - h), y, c, "@tapeta_ona", jo, crown="@gips")
    g.room(R4(X0, xd - h, zb + h, Z1), y, c, "@sciana_zielen", jo, crown="@gips")
    g.room(R4(xd + h, xc - h, zb + h, Z1), y, c, "@sciana_biala", "@plytki_szare", lower=(1.55, "@plytki_metro"))
    thresholds(g)
    g.slab(x0 + .05, X1 + .1, y - .2, y, z0 + .05, z1 - .05, name="Podloga")
    g.slab(x0 + .05, X1 + .1, c, c + .1, z0 + .05, z1 - .05, name="Sufit")
    for x, z in ((-3.25, -.55), (-7.0, -.55)):
        rosette(g, x, z, c)
    tile_stove(g, -2.20, -1.34, .92, zb - h, y)
    kitchen(g, xa + h, Z1, y, [("zlew", .75), ("szuflady", .32), ("plyta", .55)], top="@blat_kamien", win=(-.45, .70, .95 - .04))
    toilet(g, "SedesCzwarte", -1.65, y, Z1 - .37, 180)
    g.prop("UmywalkaCzwarte", "res://nowe_assety/sink_pedestal.glb", xc - h - .27, y, 2.55, 270, .95); mirror(g, "x", xc - h, -1, 2.55, y + 1.32, .5, .65)
    # grzejniki, zasłony
    for x, w in ((-7.05, 1.1), (-4.60, 1.1), (.12, .9)):
        g.radiator("z", Z0, 1, x, y, w)
    g.radiator("z", Z1, -1, -5.00, y, 1.0)
    for a in (("z", Z0, 1, -7.05, y + 2.56, 1.9), ("z", Z0, 1, -4.60, y + 2.56, 1.8), ("z", Z1, -1, -7.30, y + 2.42, 1.7), ("z", Z1, -1, -5.0, y + 2.42, 1.7)):
        curtain_rod(g, *a)
    for n, x, z, e, r, st in (("Salon", -3.25, -.55, 1.5, 5.2, "wisz"), ("Sypialnia", -7.0, -.55, 1.3, 5.0, "wisz"), ("Przedpokoj", .1, -1.1, 1.2, 4.2, "klosz"), ("Kuchnia", .1, 2.2, 1.4, 4.4, "klosz"), ("Lazienka", -2.4, 2.9, 1.0, 3.4, "klosz"), ("Gabinet", -6.2, 2.9, 1.3, 4.6, "wisz")):
        g.light("Lampa" + n, x, c, z, e, r, (1, .88, .70), style=st)
    for a in (("x", X1, -1, -.62, y, 2), ("z", za + h, 1, 1.16, y), ("x", xa - h, -1, .02, y), ("z", zb + h, 1, -4.00, y), ("x", xb - h, -1, .12, y), ("z", zb - h, -1, -2.30, y)):
        g.switch(*a[:5], *(a[5:] or (1,)))
    for a in (("x", xb + h, 1, -1.9, y), ("x", X0, 1, -2.1, y), ("x", X0, 1, 2.0, y), ("z", Z1, -1, -4.0, y), ("x", X1, -1, 1.0, y), ("x", X1, -1, .15, y)):
        g.socket(*a)
    g.decal("z", Z0, 1, -3.30, y + 1.62, .60, .60, 0, -.02, .010, "klatka2"); g.decal("x", xa - h, -1, -2.18, y + 1.42, .48, .48, 1, .03, .010, "klatka2")
    # ślady stu lat mieszkania
    g.ghost("x", xb + h, 1, -.35, y + 1.45, .7, .5); g.ghost("z", zb - h, -1, -6.9, y + 1.5, .55, .75); g.ghost("x", xd - h, -1, 3.0, y + 1.4, .8, .55)
    g.decal("x", xa + h, 1, -.18, y + .70, .8, .8, 12); g.decal("x", xa + h, 1, 2.75, y + 1.40, .55, .55, 6); g.decal("x", X1, -1, -2.05, y + 1.42, .34, .34, 13)
    # rzeczy
    q = g.slot
    # salon
    q("Kanapa", "m_chesterfield", -3.42, y, -1.60, 0)
    q("Stolik", "m_stolik_kawowy", -3.42, y, -.52, 0)
    q("Pianino", "m_pianino", xb + h + .36, y, -1.10, 90)
    q("Wiolonczela", "m_wiolonczela", -5.14, y, 3.70, 180)
    q("Lampa", "m_lampa", -5.02, y, -2.12)
    q("Fotel", "m_fotel", -1.95, y, .15, 215, only=("fotel_uszak",))
    q("Gazety", "m_gazety", -3.79, y, 1.26, 0)
    # sypialnia
    q("Lozko", "m_lozko", X0 + 1.10, y, -.70, 90)
    q("Nocna1", "m_szafka_nocna", X0 + .26, y, -1.92, 90); q("Nocna2", "m_szafka_nocna", X0 + .26, y, .52, 90)
    q("LampkaNocna", "lampka_biurkowa", X0 + .26, y, -1.92, 90, "Nocna1")
    q("Szafa", "m_szafa", -7.55, y, zb - h - .36, 180)
    q("Toaletka", "m_toaletka", xb - h - .26, y, -1.30, 270)
    q("Skrzynia", "m_skrzynia", -6.20, y, -2.10, 0)
    # gabinet
    q("Sekretarzyk", "m_sekretarzyk", -6.18, y, Z1 - .34, 180); q("KrzesloGabinet", "m_krzeslo", -6.18, y, 3.05, 0)
    q("Regal1", "m_regal", X0 + .20, y, 2.35, 90); q("Regal2", "m_regal", X0 + .20, y, 3.50, 90)
    q("Globus", "m_globus", -7.55, y, 2.10)
    q("Zegar", "m_zegar", xd - h - .20, y, 2.95, 270)
    q("KomodaGabinet", "m_komoda", -6.50, y, zb + h + .26, 0); q("Gramofon", "m_gramofon", -6.50, y, zb + h + .26, 0, "KomodaGabinet")
    q("KartonGabinet1", "pudlo", -4.35, y, 3.85, 180, only=("box_taped",)); q("KartonGabinet2", "pudlo", -4.35, y, 3.85, 180, "KartonGabinet1", only=("box_taped",))
    # łazienka i kuchnia
    q("Wanna", "m_wanna", -2.78, y, Z1 - .42, 180)
    q("Pralka", "m_pralka", xd + h + .38, y, 2.80, 90)
    q("Kredens", "m_kredens", X1 - .28, y, 2.10, 270)
    q("Lodowka", "m_lodowka", X1 - .42, y, Z1 - .42, 180)
    q("Krzeslo1", "m_krzeslo", -.72, y, .85, 90); q("Krzeslo2", "m_krzeslo", -.72, y, 1.45, 90)
    q("Sloiki", "m_sloiki", -.78, y, 2.10, 90)
    # przedpokój
    q("Rower", "m_rower", .10, y, -2.12, 90)
    q("KomodaHol", "m_komoda", -.48, y, za - h - .26, 180); q("Maszyna", "m_maszyna_pisania", -.48, y, za - h - .26, 180, "KomodaHol")
    q("Parasole", "m_parasole", 1.05, y, .05)
    q("Walizka", "m_walizka", -.93, y, -2.0, 90)
    q("Roslina", "roslina_doniczkowa", xb + h + .30, y, .02)
    g.zones = [(X0, X1, y - .1, c, Z0, Z1)]


BUILD = {"czwarte": czwarte, "winda": winda, "mikro": mikro, "startup": startup, "galeria": galeria, "klub": klub}
