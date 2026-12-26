"""Klocki starego dworu (missions_special.dwor): kominek-paszcza, regały z księgami, stolik do seansu, obrotowy regał z kryjówką Hieronima,
hrabia przy biurku, łoże ze śpiochem, stolik agentki HELL ESTATES, schody, które zamieniają się w zjeżdżalnię."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from club import boxer
from grave import slab
from micro import hexa
from stapl import body, frame

TAU = math.tau
W, M, G = "drewno_ciemne", "drewno_mahon", "zloto"
SPINES = ("sk_bordo", "tk_zielen", "tk_granat", "tk_fiolet", "sk_braz", "tk_musztarda", "tk_braz", "tk_bordo", "tk_szary")


def dirz(P):
    return P(0, 0, 1) - P(0, 0, 0)


def cloth(g, P, rad, drop, slot, folds=9, amp=.05, y=0.0, n=90, seed=1, hem=None):
    """Obrus na okrągłym blacie: gładki wierzch, miękkie fałdy coraz głębsze ku dołowi; rad = promień blatu, drop = zwis."""
    r = random.Random(seed); ph = [r.uniform(0, TAU) for _ in range(3)]; R = []
    for t in (0.02, .5, .94, 1.0):
        R.append([P(rad * t * math.cos(a), y + (0 if t < 1 else -.006), rad * t * math.sin(a)) for a in (TAU * j / n for j in range(n))])
    for k in range(1, 8):
        q = k / 7
        R.append([P((rad + .012 + .05 * q + amp * q ** .8 * (.55 * math.cos(folds * a + ph[0]) + .30 * math.cos((folds + 4) * a + ph[1]))) * math.cos(a), y - .006 - drop * q * (1 + .05 * math.sin(3 * a + ph[2]) * q), (rad + .012 + .05 * q + amp * q ** .8 * (.55 * math.cos(folds * a + ph[0]) + .30 * math.cos((folds + 4) * a + ph[1]))) * math.sin(a)) for a in (TAU * j / n for j in range(n))])
    m = len(R); K.skin(g, R, (lambda i, j: hem if hem and i >= m - 3 else slot), True, P(0, y - drop * .5, 0))
    return R[-1]


def flame(g, o, k=1.0, slot="swiatlo", lean=0.0):
    K.lathe(g, o, [(.003 * k, 0), (.013 * k, .015 * k), (.009 * k, .036 * k), (0, .056 * k)], slot, 10, 3, V(lean, 1, 0))


def candle(g, o, h=.16, r=.022, seed=1, lit=True):
    """Świeca z zaciekami: krzywy wosk, kałuża u spodu, knot."""
    q = random.Random(seed); n = 18; ph = q.uniform(0, TAU); R = []
    for t in (0, .02, .12, .5, .82, .94, 1.0, .985):
        k = {0: 1.5, .02: 1.42, .12: 1.08, .94: 1.06, .985: .5}.get(t, 1.0); R.append([o + V(r * k * (1 + (.07 if t > .1 else .16) * math.sin(3 * a + ph)) * math.cos(a), h * t, r * k * (1 + (.07 if t > .1 else .16) * math.sin(3 * a + ph)) * math.sin(a)) for a in (TAU * j / n for j in range(n))])
    K.skin(g, R, "wosk", True, o + V(0, h / 2, 0))
    for i in range(4):
        a = i * TAU / 4 + ph; e = V(math.cos(a), 0, math.sin(a)) * r; l = h * q.uniform(.2, .6); K.tube(g, [o + V(0, h * .985, 0) + e * .85, o + V(0, h * .93, 0) + e * 1.10, o + V(0, h - l, 0) + e * 1.16, o + V(0, h - l - .012, 0) + e * 1.14], [r * .16, r * .24, r * .28, r * .10], "wosk", 7, 3)
    K.tube(g, [o + V(0, h * .97, 0), o + V(.001, h + .014, 0)], .0016, "czarny", 5, 1)
    if lit:
        flame(g, o + V(0, h + .008, 0), r / .020)


# --- salon ---------------------------------------------------------------------------------------------------

def arch_line(hw, h, r, n=9):
    """Od lewej stopy przez łuk do prawej: (x, y); r = promień rogów u góry."""
    q = [(-hw, h * i / 5) for i in range(5)]; q = [(x, y) for x, y in q if y < h - r]
    q += [(-hw + r - r * math.cos(t), h - r + r * math.sin(t)) for t in (math.pi / 2 * i / n for i in range(n + 1))]
    return q + [(-x, y) for x, y in q[::-1]]


def hearth(g, P, top, eyes=True):
    """Kominek-paszcza: rozdziawiona gęba z kamienia, zęby, nos, łypiące oczy nad gzymsem. P: x wzdłuż ściany, z od ściany; top = wysokość sufitu."""
    S = boxer(g, P); n = 60; res = lambda L: [tuple(p) for p in K.cat([(*q, 0) for q in L], 8)[:, :2]]
    def ring(L):
        L = np.array(res(L)); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; return [(float(np.interp(t, d, L[:, 0])), float(np.interp(t, d, L[:, 1]))) for t in np.linspace(0, d[-1], n)]
    A, B, C, D = ring(arch_line(.50, .84, .40)), ring(arch_line(.56, .90, .42)), ring(arch_line(.74, 1.02, .40)), ring(arch_line(.94, 1.13, .16))
    lump = lambda i, k: 1 + k * math.sin(i * .9) * math.cos(i * .37)
    K.skin(g, [[P(*A[i], .02) for i in range(n)], [P(*A[i], .34) for i in range(n)], [P(*B[i], .47 + .012 * lump(i, 1)) for i in range(n)], [P(*C[i], .52 + .020 * lump(i, 1.4)) for i in range(n)], [P(*D[i], .45) for i in range(n)], [P(*D[i], .0) for i in range(n)]], "kamien", False, P(0, .6, -2.0))
    K.tube(g, [P(*q, .475) for q in ring(arch_line(.545, .885, .41))[1:-1:3]], [.030 + .020 * math.sin(math.pi * i / 19) for i in range(len(ring(arch_line(.545, .885, .41))[1:-1:3]))], "sk_bordo", 14, 3)         # warga
    top_ = ring(arch_line(.52, .855, .40))
    for i, k in ((14, .8), (19, 1.0), (24, 1.9), (28, 1.0), (32, 1.1), (36, 1.8), (41, 1.05), (46, .75)):                     # zęby: dwa kły, reszta po przejściach
        x, y = top_[i]; o = P(x, y + .015, .44); l = .085 * k; K.tube(g, [o, o + V(0, -l * .5, 0) + dirz(P) * .012, o + V(0, -l, 0)], [.034, .028, .004 if k > 1.5 else .014], "kosc", 12, 4)
    for x, k in ((-.36, 1.1), (-.24, .7), (.10, .75), (.33, 1.2)):
        o = P(x, .02, .50); K.tube(g, [o, o + V(0, .05 * k, 0), o + V(0, .10 * k, 0) - dirz(P) * .01], [.036, .030, .006], "kosc", 12, 4)
    S(-.62, .62, 0, .055, .02, .74, "kamien", .02); K.skin(g, [[P(x, .06 + .012 * math.sin(3 * z) + .02 * (1 - (x / .30) ** 2), .44 + z * .36) for x in np.linspace(-.30, .30, 13)] for z in np.linspace(0, .92, 10)] + [[P(x * .7, .045, .80) for x in np.linspace(-.30, .30, 13)]], "sk_bordo", False, P(0, -3, .5))      # język wywalony na posadzkę
    K.tube(g, [P(0, .098, .46), P(0, .100, .62), P(0, .086, .76)], .007, "tk_bordo", 7, 3)
    body(g, lambda a, b, c: P(c, 1.00 + b + a * .10, .50 + a), [(-.06, 0, .05, .07), (.03, .012, .062, .105), (.10, .0, .050, .085), (.135, -.01, .018, .04)], "kamien", 20, .9, 4)       # nos
    for s in (-1, 1):
        g.ball(*P(s * .045, .965, .605), .020, .014, .020, "czarny", 12, 8)
    # gzyms: gruba, spękana decha
    slab(lambda a, b, t: P(a, 1.14 + t, b), g, [(-1.10, .0), (1.10, .0), (1.12, .30), (1.09, .56), (.60, .60), (.05, .585), (-.55, .605), (-1.08, .57), (-1.13, .28)], 0, .10, W, 5, .02)
    R = [[P(x * w_ + ox, v, z) for x, z in ((-1, 0), (-1, d * .8), (-.86, d), (0, d * 1.05), (.86, d), (1, d * .8), (1, 0))] for v, w_, d, ox in ((1.22, .78, .40, 0), (1.36, .74, .40, 0), (1.75, .60, .345, .01), (2.35, .50, .30, -.01), (top - .10, .47, .285, 0), (top, .47, .285, 0))]
    K.skin(g, R, "tk_szary", False, P(0, 1.8, -2)); S(-.52, .52, top - .12, top - .02, 0, .33, W, .02)
    if eyes:
        for s in (-1, 1):                                                  # kamienne powieki; gałki wstawia dom (wodzą wzrokiem)
            o = lambda a, b, d, s=s: P(s * .27 + a, 1.52 + b, .345 + d)
            for k, (h0, h1) in ((1, (.0, .088)), (-1, (.0, -.070))):
                K.skin(g, [[o(.125 * math.cos(t), (h0 + (h1 - h0) * math.sin(t)) * q + k * .012 * (1 - q), d) for t in (math.pi * j / 16 for j in range(17))] for q, d in ((.92, .062), (1.12, .075), (1.42, .045), (1.60, .0))], "kamien", False, o(0, 0, -1))
            K.tube(g, [o(-s * .16, .10, .05), o(0, .150, .075), o(s * .17, .115 + .06, .04)], [.018, .036, .014], "kamien", 12, 4)


def logs(g, P):
    for i, (a, b, c, d) in enumerate(((-.30, .10, .24, .30), (-.27, .12, .33, .26), (-.32, .19, .28, .33))):
        Q = [P(a, b + .02 * (i == 1), c), P(0, b + .015, (c + d) / 2 + .02), P(-a, b - .01, d)]; K.tube(g, Q, [.050, .056, .048], "drewno_ciemne", 14, 5, lambda j: 1 + .06 * math.sin(j * 2.1)); [K.lathe(g, Q[e], [(.047, 0), (.030, .004), (0, .005)], "drewno_jasne", 14, 1, K.unit(Q[e] - Q[1])) for e in (0, 2)]
    K.skin(g, [[P(x, .055 + .035 * (1 - (x / .40) ** 2) * (1 - ((z - .28) / .24) ** 2) + .008 * math.sin(17 * x + 9 * z), z) for x in np.linspace(-.40, .40, 17)] for z in np.linspace(.06, .48, 9)], "zeliwo", False, P(0, -5, .3))


def fire_tongue(g):
    """Jeden język zielonego ognia, spód w (0, 0, 0), wysokość 1 (skaluje scripts/houses/green_fire.gd)."""
    for k, sl, z in ((1.0, "sluz_ogien", 0), (.62, "neon_zolty", .05)):
        K.skin(g, [[V((c + w * math.cos(t)) * k, h * k + .02, z + w * .55 * k * math.sin(t)) for t in (TAU * j / 14 for j in range(14))] for h, w, c in ((0, .10, 0), (.12, .17, .01), (.30, .19, .03), (.50, .13, .00), (.70, .075, -.05), (.88, .030, -.02), (1.0, .002, .04))], sl, True)


def skull(g, P, jaw=True, slot="bl_biala"):
    """Czaszka: sklepienie, łuki brwiowe, jarzma, oczodoły; P w środku podstawy, przód +Z, wysokość ok. .23."""
    R = K.rings([(P(0, .040, .010), P(.040, 0, 0) - P(0, 0, 0), P(0, 0, .045) - P(0, 0, 0)), (P(0, .062, .012), P(.060, 0, 0) - P(0, 0, 0), P(0, 0, .070) - P(0, 0, 0)), (P(0, .100, .005), P(.066, 0, 0) - P(0, 0, 0), P(0, 0, .080) - P(0, 0, 0)), (P(0, .145, -.010), P(.080, 0, 0) - P(0, 0, 0), P(0, 0, .096) - P(0, 0, 0)), (P(0, .185, -.014), P(.074, 0, 0) - P(0, 0, 0), P(0, 0, .090) - P(0, 0, 0)), (P(0, .215, -.014), P(.046, 0, 0) - P(0, 0, 0), P(0, 0, .058) - P(0, 0, 0)), (P(0, .226, -.014), P(.004, 0, 0) - P(0, 0, 0), P(0, 0, .005) - P(0, 0, 0))], 30, 4); K.skin(g, R, slot, True)
    for s in (-1, 1):
        g.ball(*P(s * .031, .112, .072), .023, .025, .018, "czarny", 16, 10); K.tube(g, [P(s * .008, .142, .086), P(s * .034, .148, .082), P(s * .064, .130, .050)], [.008, .012, .008], slot, 10, 4); K.tube(g, [P(s * .020, .076, .078), P(s * .048, .080, .066), P(s * .066, .096, .020)], [.008, .012, .007], slot, 10, 4)
    K.skin(g, [[P(x * w_, v, .083 - v * .02) for x in (-1, -.3, 0, .3, 1)] for v, w_ in ((.070, .011), (.082, .012), (.098, .002))], "czarny", False, P(0, .08, -1))
    for i in range(6):
        hexa_(g, P, -.026 + i * .0088, -.0185 + i * .0088, .026, .046, .046 - abs(i - 2.5) * .003, .060 - abs(i - 2.5) * .003, slot, .003)
    if jaw:
        jawbone(g, P, slot)


def hexa_(g, P, a, b, c, d, e, f, sl, k=.006):
    g.soft_hexa([[[P(p, q, w) for w in (e, f)] for q in (c, d)] for p in (a, b)], "@" + sl, b=k)


def jawbone(g, P, slot="bl_biala"):
    """Żuchwa; zawias przy (0, .05, 0)."""
    K.tube(g, [P(-.056, .058, .0), P(-.052, .020, .020), P(-.026, .004, .056), P(0, .001, .062), P(.026, .004, .056), P(.052, .020, .020), P(.056, .058, .0)], [.009, .014, .016, .017, .016, .014, .009], slot, 12, 5)
    for i in range(6):
        hexa_(g, P, -.025 + i * .0085, -.018 + i * .0085, .010, .027, .048 - abs(i - 2.5) * .003, .060 - abs(i - 2.5) * .003, slot, .003)


# --- regały --------------------------------------------------------------------------------------------------

def book(S, u, w, v, h, d0, d1, slot, r):
    """Książka grzbietem do pokoju: oprawa, kartki, złote paski."""
    S(u, u + w, v, v + h, d0, d1, slot, .005); S(u + w * .16, u + w * .84, v + h - .002, v + h + .003, d0 + .010, d1 - .014, "papier", .001)
    for q in ((.16, .80) if r.random() < .7 else (.12, .20, .74)):
        S(u - .0012, u + w + .0012, v + h * q, v + h * q + .010, d1 - .010, d1 + .0022, G, .001)
    if w > .045 and r.random() < .45:
        S(u + w * .22, u + w * .78, v + h * .42, v + h * .60, d1 - .004, d1 + .0026, "papier" if r.random() < .5 else "bl_czerwona", .001)


def shelves(g, P, w, h, seed=1, d=.34, crown=True):
    """Regał: tralki po bokach, gzyms z zębami, półki pełne ksiąg, słoje z oczami, czaszki. P: x w prawo, z do pokoju, tył w z = 0."""
    r = random.Random(seed); S = boxer(g, P); rows = max(3, round((h - .20) / .40)); hw = w / 2; cols = max(1, round(w / .95)); cw = w / cols
    S(-hw, hw, 0, h, .0, .018, M, .004); S(-hw - .02, hw + .02, 0, .11, .0, d + .03, W, .014); S(-hw - .035, hw + .035, .10, .125, .0, d + .045, W, .008)
    if crown:
        S(-hw - .03, hw + .03, h - .015, h + .035, 0, d + .04, W, .010); S(-hw - .06, hw + .06, h + .03, h + .075, 0, d + .075, W, .014)
        for i in range(int(w / .085)):
            S(-hw + .02 + i * .085, -hw + .06 + i * .085, h + .000, h + .030, d + .035, d + .060, M, .004)
    for i in range(cols + 1):
        a = -hw + cw * i; S(a - .024, a + .024, .11, h, 0, d, W, .008); K.tube(g, [P(a, .13 + (h - .16) * j / 16, d + .004) for j in range(17)], .015, M, 9, 2, lambda j: 1 + .35 * math.sin(j * 1.15))
    for j in range(rows):
        v, t = .125 + (h - .14) * j / rows, (h - .14) / rows
        if j:
            S(-hw, hw, v - .026, v, 0, d - .01, W, .006)
        for i in range(cols):
            a, e = -hw + cw * i + .034, -hw + cw * (i + 1) - .034; k = r.random() if d > .28 else 1.0; u = a
            if k < .16:                                                    # słój z oczami
                m = (a + e) / 2 + r.uniform(-.1, .1); eye_jar(g, P(m, v, d * .52), dirz(P), r.randrange(99)); stop = m - .10; again = m + .10
            elif k < .30:
                m = (a + e) / 2 + r.uniform(-.15, .15); q = r.uniform(-25, 25); o = P(m, v, d * .55); B = frame(o, math.degrees(math.atan2(dirz(P)[0], dirz(P)[2])) + q); skull(g, B); candle(g, B(0, .222, -.014), .05, .018, seed + j) if r.random() < .6 else None; stop = m - .11; again = m + .11
            else:
                stop = again = 9
            while u < e - .03:
                if u + .03 > stop and u < again:
                    u = again; stop = 9; continue
                bw, bh, bd = r.uniform(.024, .060), t * r.uniform(.58, .86), min(d - .075, r.uniform(.19, .25))
                if u + bw > min(e, stop if stop < 9 else e):
                    if stop < 9:
                        u = again; stop = 9; continue
                    break
                if r.random() < .06:                                       # stosik na leżąco
                    n_ = r.randrange(2, 5); vv = v; L = min(r.uniform(.17, .23), min(e, stop) - u)
                    if L < .14:
                        break
                    for _ in range(n_):
                        th = r.uniform(.025, .045)
                        if vv + th > v + t * .85:
                            break
                        q = r.uniform(-.01, .01); S(u + q, u + L + q, vv, vv + th, max(.022, d - .30), d - .055 + q, r.choice(SPINES), .005); S(u + q + .004, u + L + q - .004, vv + .005, vv + th - .005, max(.026, d - .29), d - .051 + q, "papier", .001); vv += th
                    u += L + .012; continue
                if r.random() < .09 and u + bw + .07 < min(e, stop):       # oparta o sąsiadkę
                    lean = .20; Q = lambda x, yy, z, u=u: P(u + x * math.cos(lean) + (yy - v) * math.sin(lean) * 1.0, v + (yy - v) * math.cos(lean) + (.0 - x) * math.sin(lean) + bw * math.sin(lean), z); book(boxer(g, Q), 0, bw, v, bh, d - .05 - bd, d - .05, r.choice(SPINES), r); u += bw + bh * math.sin(lean) * .92; continue
                book(S, u, bw - .002, v, bh, d - .045 - bd + r.uniform(-.012, .012), d - .045 + r.uniform(-.012, .012), r.choice(SPINES), r); u += bw


def eye_jar(g, o, fwd, seed=1):
    r = random.Random(seed); K.lathe(g, o, [(0, .004), (.070, .004), (.074, .02), (.074, .150), (0, .152)], "sluz", 24, 2); K.lathe(g, o, [(0, 0), (.078, 0), (.083, .014), (.083, .160), (.066, .186), (.064, .204), (.070, .206), (.070, .212)], "sloik", 26, 2); K.lathe(g, o + V(0, .204, 0), [(.074, 0), (.076, .006), (.076, .026), (.060, .032), (0, .034)], W, 24, 2)
    side = np.cross(V(0, 1, 0), fwd)
    for i in range(6):
        p = o + V(0, .030 + i * .022, 0) + side * r.uniform(-.042, .042) + fwd * r.uniform(.020, .040); n = K.unit(fwd + side * r.uniform(-.5, .5) + V(0, r.uniform(-.3, .5), 0)); g.ball(*p, .020, .020, .020, "bl_biala", 14, 9); K.lathe(g, p, [(.0115, .0165), (.0095, .0188), (0, .0205)], r.choice(("tk_zielen", "bl_niebieska", "drewno_jasne")), 14, 1, n); K.lathe(g, p, [(.0050, .0202), (0, .0212)], "czarny", 10, 1, n)


def den(g, P, w, h):
    """Kryjówka z tyłu obrotowego regału: Hieronim transmituje na żywo. Ta sama rama, tył w z = 0, wnęka do pokoju."""
    S = boxer(g, P); hw = w / 2; S(-hw, hw, 0, h, 0, .018, "tk_fiolet", .004); d = .34
    for s in (-1, 1):
        S(*sorted((s * hw, s * (hw - .05))), 0, h, 0, d, W, .010)
    S(-hw, hw, h - .06, h + .035, 0, d + .02, W, .012); S(-hw, hw, 0, .08, 0, d + .02, W, .012)
    S(-hw + .05, hw - .05, .70, .745, .02, d + .03, M, .010)               # blat
    for s in (-1, 1):
        S(*sorted((s * .52, s * .47)), .08, .70, .05, d - .03, M, .010)
    S(-.44, .02, .84, 1.16, .10, .135, "bl_czarna", .014); S(-.42, 0, .862, 1.14, .134, .1375, "neon_fiolet", .002); K.lathe(g, P(-.21, .745, .12), [(.085, 0), (.085, .008), (.018, .016), (.014, .10), (0, .10)], "bl_czarna", 20, 2)
    for i, (a, b, l, sl) in enumerate(((-.40, 1.09, .16, "neon_zolty"), (-.40, 1.05, .10, "neon_cyjan"), (-.40, 1.01, .20, "bl_biala"), (-.40, .97, .13, "neon"), (-.40, .93, .22, "bl_biala"), (-.40, .89, .08, "neon_zolty"))):          # czat
        S(a, a + l, b, b + .018, .137, .1395, sl, .001)
    S(.10, .46, .90, 1.16, .09, .125, "bl_czarna", .014); S(.115, .445, .915, 1.145, .124, .1275, "neon_cyjan", .002); K.lathe(g, P(.28, .745, .11), [(.07, 0), (.07, .008), (.016, .014), (.014, .16), (0, .16)], "bl_czarna", 18, 2)
    g.ball(*P(.28, 1.05, .127), .058, .066, .004, "bl_biala", 18, 12); [g.ball(*P(.28 + s * .020, 1.065, .131), .008, .012, .002, "czarny", 8, 6) for s in (-1, 1)]; g.ball(*P(.28, 1.035, .131), .012, .016, .002, "czarny", 10, 6)          # on sam w kamerce
    S(-.36, -.02, .745, .765, .20, .33, "bl_czarna", .006); [S(-.35 + i * .0322, -.324 + i * .0322, .764, .772, .215 + j * .036, .243 + j * .036, ("neon_cyjan", "bl_biala", "bl_biala", "neon_fiolet")[(i + j) % 4], .002) for i in range(10) for j in range(3)]
    for i in range(4):                                                     # puszki
        o = P(.50 + .05 * (i % 2), .745 + (.115 if i == 3 else 0), .14 + .065 * (i % 3)); K.lathe(g, o, [(0, 0), (.026, 0), (.030, .008), (.030, .100), (.025, .112), (.022, .110), (0, .108)], ("bl_mieta", "bl_roz", "bl_mieta", "zolty")[i], 18, 1)
    K.tube(g, [P(-.56, .745, .16), P(-.58, 1.05, .20), P(-.44, 1.24, .28), P(-.34, 1.16, .30)], .008, "bl_czarna", 8, 6); K.lathe(g, P(-.34, 1.16, .30), [(.020, 0), (.032, .012), (.034, .06), (.024, .085), (0, .09)], "bl_czarna", 18, 3, V(0, -1, 0))          # mikrofon
    c = P(0, 1.62, .06); K.tube(g, [c + (P(math.cos(t), 0, 0) - P(0, 0, 0)) * .15 + V(0, .15 * math.sin(t), 0) for t in (TAU * i / 26 for i in range(28))], .014, "bl_biala", 10, 1, None, False); K.tube(g, [c + (P(math.cos(t), 0, 0) - P(0, 0, 0)) * .15 + V(0, .15 * math.sin(t), 0) + dirz(P) * .008 for t in (TAU * i / 26 for i in range(28))], .010, "swiatlo", 8, 1, None, False)           # lampa pierścieniowa
    for i in range(9):                                                     # LED-y wokół wnęki
        S(-hw + .055, -hw + .062, .15 + i * .24, .32 + i * .24, .05, .06, ("neon_fiolet", "neon_cyjan", "neon")[i % 3], .001) if .32 + i * .24 < h - .08 else None; S(hw - .062, hw - .055, .15 + i * .24, .32 + i * .24, .05, .06, ("neon_fiolet", "neon_cyjan", "neon")[(i + 1) % 3], .001) if .32 + i * .24 < h - .08 else None


def pivot_case(g, w=1.46, h=2.34):
    """Obrotowy regał: oś pionowa w (0, 0, 0), przód (+Z) z książkami, tył z kryjówką."""
    shelves(g, frame((0, 0, .0), 0), w, h, 21, .20, True); B = frame((0, 0, 0), 180); S = boxer(g, B)
    den(g, lambda a, b, c: B(a, b, c * .62), w, h); K.tube(g, [V(.34, 1.33, .16), V(.35, 1.36, .19), V(.35, 1.46, .20)], .004, G, 6, 3)


# --- biblioteka ----------------------------------------------------------------------------------------------

def seance_table(g):
    """Lewitujący stolik: obrus z frędzlami, kryształowa kula, tablica ouija, świece. Spód obrusu w y = 0, blat .74."""
    P = frame((0, .74, 0), 0); edge = cloth(g, P, .56, .60, "tk_fiolet", 9, .080, 0, 96, 5, "tk_musztarda")
    for j in range(0, 96, 3):
        p = edge[j]; K.tube(g, [p, p + V(.004, -.035, .003), p + V(-.003, -.075, 0)], [.007, .009, .003], "tk_musztarda", 6, 2)
    for i in range(7):                                                     # gwiazdki i księżyce haftowane
        a = TAU * i / 7 + .2; o = P(.43 * math.cos(a), .003, .43 * math.sin(a)); pts = [o + V(q * math.cos(b), 0, q * math.sin(b)) for q, b in ((.034 if k % 2 == 0 else .014, TAU * k / 10 + a) for k in range(10))]; g.poly(pts, "@tk_musztarda", V(0, 1, 0))
    K.lathe(g, P(0, .002, .04), [(0, 0), (.115, 0), (.120, .012), (.085, .030), (.070, .046), (.082, .062), (0, .060)], G, 30, 3)
    for i in range(3):
        a = TAU * i / 3; o = P(.098 * math.cos(a), .012, .04 + .098 * math.sin(a)); g.ball(*o, .022, .014, .022, G, 10, 7)
    B = lambda a, b, c: P(-.02 + a * .96 - c * .28, .004 + b, -.33 + c * .96 + a * .28) if False else P(a, .004 + b, -.32 + c); S = boxer(g, B); S(-.20, .20, 0, .014, -.115, .115, "drewno_jasne", .008); S(-.185, .185, .013, .0155, -.10, .10, "tk_krem", .002)
    for k in range(13):                                                    # litery w łuku i "TAK / NIE"
        a = math.pi * (.14 + .72 * k / 12); o = B(.150 * math.cos(a), .0156, .055 - .105 * math.sin(a)); g.poly([o + V(x, 0, z) for x, z in ((-.006, -.008), (.006, -.008), (.006, .008), (-.006, .008))], "@czarny", V(0, 1, 0))
    slab(lambda a, b, t: B(.03 + a, .0165 + t, .03 + b), g, [(0, -.055), (.030, -.01), (.038, .030), (0, .045), (-.038, .030), (-.030, -.01)], 0, .010, M, 4, .003)
    for a, h, s in ((.55, .15, 3), (2.45, .10, 4), (3.7, .19, 5)):
        o = P(.40 * math.cos(a), .003, .40 * math.sin(a)); K.lathe(g, o, [(0, 0), (.044, 0), (.048, .006), (.030, .012), (.026, .010)], G, 20, 2); candle(g, o + V(0, .008, 0), h, .020, s)


def crystal(g):
    """Kula do seansu, środek w (0, 0, 0): w środku mgła i jedno oko (świeci osobna lampa)."""
    g.ball(0, 0, 0, .128, .128, .128, "bl_blekit", 30, 18); r = random.Random(4)
    for i in range(3):
        K.tube(g, [V(.129 * math.cos(t) * math.cos(q), .129 * math.sin(q), .129 * math.sin(t) * math.cos(q)) for t, q in ((1.2 * i + k * .32, .5 * math.sin(k * .8 + i)) for k in range(7))], [.002, .008, .012, .012, .009, .006, .002], "bl_biala", 7, 4)


def tarot(g):
    """Karta tarota, środek w (0, 0, 0), rewers i awers."""
    S = boxer(g, lambda a, b, c: V(a, b, c)); S(-.036, .036, -.060, .060, -.0012, .0012, "tk_krem", .001); S(-.031, .031, -.055, .055, .0010, .0018, "tk_bordo", .0004); S(-.031, .031, -.055, .055, -.0018, -.0010, "bl_czerwona", .0004)
    g.poly([V(q * math.cos(b), q * math.sin(b), .0022) for q, b in ((.024 if k % 2 == 0 else .010, TAU * k / 10 + .314) for k in range(10))], "@zloto", V(0, 0, 1))


def cat(g, P, slot="bl_czarna"):
    """Czarny kot, który siedzi pod stolikiem i udaje, że go tam nie ma."""
    body(g, lambda a, b, c: P(c, b + .0, a), [(-.13, .06, .055, .060), (-.06, .095, .095, .085), (.04, .12, .110, .078), (.09, .14, .085, .055)], slot, 20, 1.0, 4); g.ball(*P(0, .265, .10), .068, .060, .058, slot, 20, 13)
    for s in (-1, 1):
        K.tube(g, [P(s * .038, .300, .095), P(s * .050, .335, .092), P(s * .052, .362, .090)], [.024, .015, .002], slot, 10, 3); g.ball(*P(s * .026, .272, .148), .017, .018, .010, "neon_zolty", 14, 9); g.ball(*P(s * .026, .272, .1575), .0045, .013, .003, "czarny", 9, 7); body(g, lambda a, b, c, s=s: P(s * .035 + c, b, .10 + a), [(0, .02, .016, .016), (.05, .016, .016, .020), (.07, .014, .010, .014)], slot, 12, 1.0, 3)
        K.tube(g, [P(s * .026, .19, .075), P(s * .036, .12, .112), P(s * .037, .06, .122), P(s * .036, .02, .125)], [.022, .026, .020, .018], slot, 12, 4)
        for k in (-1, 0, 1):
            K.tube(g, [P(s * .012, .250, .156), P(s * .060, .252 + k * .012, .150), P(s * .100, .246 + k * .022, .135)], [.0012, .0010, .0005], "bl_biala", 4, 2)
    g.ball(*P(0, .254, .160), .006, .004, .004, "bl_roz", 8, 6); K.tube(g, [P(.05, .03, -.12), P(.16, .03, -.10), P(.20, .05, .02), P(.17, .09, .08)], [.020, .019, .018, .012], slot, 11, 6)


# --- gabinet -------------------------------------------------------------------------------------------------

def desk(g, P):
    """Biurko hrabiego: dwie szafki z rzeźbionymi szufladami, skórzany blat, umowa sprzedaży, kałamarz, kubek, czaszka przycisku. Hrabia po stronie +Z."""
    S = boxer(g, P)
    for s in (-1, 1):
        S(*sorted((s * .86, s * .36)), .06, .74, -.36, .36, M, .016); S(*sorted((s * .88, s * .34)), 0, .07, -.38, .38, W, .014)
        for v in (.10, .31, .52):
            for e in (-1, 1):
                S(*sorted((s * .82, s * .40)), v, v + .185, *sorted((e * .350, e * .378)), W, .010); S(*sorted((s * .78, s * .44)), v + .03, v + .155, *sorted((e * .370, e * .386)), M, .008); K.lathe(g, P(s * .61, v + .092, e * .384), [(.010, 0), (.010, .010), (.020, .018), (.018, .030), (0, .034)], G, 16, 2, dirz(P) * e)
        for e in (-1, 1):
            K.tube(g, [P(s * .855, .10 + .60 * j / 10, e * .355) for j in range(11)], .020, W, 10, 2, lambda j: 1 + .25 * math.sin(j * 1.3))
    slab(lambda a, b, t: P(a, .735 + t, b), g, [(-.94, -.40), (-.5, -.435), (.5, -.435), (.94, -.40), (.96, 0), (.94, .40), (.5, .435), (-.5, .435), (-.94, .40), (-.96, 0)], 0, .055, W, 4, .016); S(-.72, .72, .789, .793, -.31, .31, "tk_zielen", .002)
    [S(a, b, .7925, .7945, c, d, G, .001) for a, b, c, d in ((-.70, .70, -.295, -.285), (-.70, .70, .285, .295), (-.70, -.69, -.29, .29), (.69, .70, -.29, .29))]
    Q = frame(P(-.02, .794, .10), 8); T = boxer(g, Q)                      # umowa z karteczkami "tu podpisać"
    for i in range(4):
        T(-.15 + i * .004, .15 + i * .004, i * .003, .002 + i * .003, -.20 + i * .003, .20 - i * .003, "papier", .001)
    [T(-.12, .12 - .06 * (k % 3 == 2), .0112, .0118, -.16 + k * .032, -.153 + k * .032, "czarny", .0001) for k in range(9)]; [T(.12, .19, .0112, .0125, -.12 + k * .11, -.075 + k * .11, ("neon_zolty", "bl_roz", "neon_zolty")[k], .0004) for k in range(3)]
    K.lathe(g, P(.36, .793, .14), [(0, 0), (.040, 0), (.045, .010), (.045, .100), (.040, .102), (.037, .020), (0, .018)], "bl_biala", 24, 2); K.lathe(g, P(.36, .793, .14), [(0, .088), (.0375, .088)], "czekolada", 20, 1); K.tube(g, [P(.40, .875, .14), P(.436, .868, .14), P(.440, .835, .14), P(.402, .818, .14)], .008, "bl_biala", 8, 4)
    K.lathe(g, P(-.50, .793, -.08), [(0, 0), (.046, 0), (.050, .008), (.046, .040), (.024, .052), (.022, .064), (.030, .066), (0, .060)], "tk_granat", 22, 3); K.feather(g, P(-.50, .85, -.08), P(.25, 1, .05) - P(0, 0, 0), dirz(P), .34, .035, "bl_biala", .16)
    B = frame(P(.62, .793, -.16), 160); skull(g, B); candle(g, B(0, .222, -.012), .10, .020, 6)
    for i, (a, c, h) in enumerate(((-.70, .16, .05), (-.69, .17, .04), (-.71, .155, .045))):
        v = .793 + sum((.05, .04)[:i]); q = frame(P(a, v, c - .05), (6, -9, 14)[i]); U = boxer(g, q); U(-.11, .11, 0, h, -.15, .15, ("sk_bordo", "tk_granat", "tk_musztarda")[i], .006); U(-.104, .112, .005, h - .005, -.142, .142, "papier", .001)


def throne(g, P):
    """Fotel hrabiego: pikowane oparcie z rogami, złote gwoździe. Siedzi twarzą w stronę -Z."""
    S = boxer(g, P); r = "sk_bordo"
    body(g, lambda a, b, c: P(a, .42 + b, c), [(-.29, 0, .035, .20), (-.25, 0, .068, .255), (0, .012, .078, .262), (.25, 0, .068, .255), (.29, 0, .035, .20)], r, 24, .5, 4)
    slab(lambda a, b, t: P(a, b, .20 + (b - .4) * .10 + t), g, [(-.27, .34), (.27, .34), (.31, .80), (.33, 1.20), (.42, 1.52), (.24, 1.40), (0, 1.46), (-.24, 1.40), (-.42, 1.52), (-.33, 1.20), (-.31, .80)], .0, .10, W, 5, .02); slab(lambda a, b, t: P(a, b, .20 + (b - .4) * .10 + t), g, [(-.23, .44), (.23, .44), (.265, .82), (.27, 1.16), (.20, 1.32), (0, 1.36), (-.20, 1.32), (-.27, 1.16), (-.265, .82)], -.045, .02, r, 5, .045)
    for i in range(3):
        for j in range(3):
            g.ball(*P(-.13 + i * .13, .72 + j * .20, .162 + (.72 + j * .20 - .4) * .10), .014, .014, .008, G, 10, 7)
    for s in (-1, 1):
        body(g, lambda a, b, c, s=s: P(s * .335 + c, .66 + b, a), [(-.26, .01, .02, .03), (-.22, 0, .040, .048), (.10, 0, .040, .046), (.24, .02, .036, .040)], r, 18, .7, 4); g.ball(*P(s * .335, .655, -.262), .042, .046, .030, W, 14, 9); K.tube(g, [P(s * .33, .62, -.22), P(s * .32, .40, -.20), P(s * .30, .22, -.21), P(s * .31, 0, -.24)], [.030, .036, .030, .024], W, 12, 5); K.tube(g, [P(s * .28, .38, .22), P(s * .28, .15, .24), P(s * .30, 0, .30)], [.030, .026, .022], W, 12, 4)
    S(-.29, .29, .32, .39, -.23, .24, W, .014)


def count_body(g, P):
    """Hrabia Hieronim, część doczesna: szlafrok z kołnierzem, żebra, kościste dłonie na umowie, papucie. Głowa osobno (kręci się). Siedzisko w y = 0, twarz -Z."""
    b, r = "bl_biala", "tk_granat"; X = lambda k: P(k, 0, 0) - P(0, 0, 0); Z = lambda k: P(0, 0, k) - P(0, 0, 0)
    K.skin(g, K.rings([(P(0, -.01, .02), X(.19), Z(.15)), (P(0, .10, .02), X(.175), Z(.135)), (P(0, .30, .03), X(.185), Z(.125)), (P(0, .44, .04), X(.205), Z(.115)), (P(0, .52, .045), X(.14), Z(.085)), (P(0, .555, .045), X(.060), Z(.050))], 30, 4), r, True)
    K.skin(g, [[P(u * (.075 - .05 * t), .50 - .42 * t, -.088 - .030 * math.sin(math.pi * t) - .010 * (1 - u * u)) for u in (-1, -.5, 0, .5, 1)] for t in (0, .2, .4, .6, .8, 1)], "czarny", False, P(0, .3, 1))          # rozchylony szlafrok
    for i in range(5):
        w = .070 - i * .009; K.tube(g, [P(-w, .465 - i * .058, -.090 - .006 * i), P(0, .450 - i * .058, -.122 - .003 * i), P(w, .465 - i * .058, -.090 - .006 * i)], [.006, .009, .006], b, 9, 5)
    K.tube(g, [P(0, .49, -.112), P(0, .28, -.130)], .010, b, 9, 3)
    for s in (-1, 1):
        K.tube(g, [P(s * .05, .56, .06), P(s * .115, .48, -.055), P(s * .075, .30, -.125), P(s * .015, .10, -.135)], [.020, .032, .030, .016], "tk_musztarda", 14, 6)                                  # szalowy kołnierz
        K.tube(g, [P(s * .09, .475, .04), P(s * .19, .455, .035), P(s * .265, .33, .02), P(s * .26, .21, -.10), P(s * .20, .20, -.22)], [.045, .070, .068, .064, .072], r, 18, 6); K.tube(g, [P(s * .205, .20, -.205), P(s * .196, .20, -.235)], [.078, .076], "tk_musztarda", 18, 2)
        K.tube(g, [P(s * .20, .20, -.20), P(s * .175, .195, -.33)], [.013, .012], b, 9, 2); hand_bones(g, P, s)
        K.tube(g, [P(s * .10, .02, -.02), P(s * .13, .04, -.24), P(s * .13, .0, -.38), P(s * .13, -.12, -.40)], [.095, .088, .080, .085], r, 18, 5); K.tube(g, [P(s * .13, -.08, -.39), P(s * .13, -.40, -.36)], [.018, .016], b, 10, 2)
        body(g, lambda a, bb, c, s=s: P(s * .13 + c, -.43 + bb, -.34 - a), [(-.05, .0, .020, .032), (0, .01, .034, .045), (.08, .006, .030, .048), (.14, .0, .016, .030)], "tk_fiolet", 16, .9, 4); g.ball(*P(s * .13, -.395, -.44), .022, .020, .022, "bl_roz", 11, 8)
    K.tube(g, [P(-.16, .12, -.09), P(0, .10, -.128), P(.16, .12, -.09)], .016, "tk_musztarda", 9, 5); [K.tube(g, [P(s * .01, .10, -.130), P(s * .03, .0, -.150), P(s * .045, -.02, -.20)], [.012, .010, .014], "tk_musztarda", 8, 4) for s in (-1, 1)]


def hand_bones(g, P, s):
    c = P(s * .165, .195, -.36); g.ball(*c, .026, .012, .026, "bl_biala", 12, 8)
    for i in range(5):
        a = (i - 2) * .28 - s * .1; e = lambda q, h: P(s * .165 + math.sin(a) * q, .195 + h, -.36 - math.cos(a) * q); K.tube(g, [e(.012, .004), e(.045, .014), e(.075, .008), e(.095, -.006)], [.006, .0072, .0065, .004], "bl_biala", 8, 3); g.ball(*e(.047, .014), .0085, .0085, .0085, "bl_biala", 8, 6)


def count_head(g):
    """Głowa hrabiego (szyja w (0, 0, 0), przód +Z): czaszka, szlafmyca z pomponem, monokl, wąs, który przetrwał."""
    P = lambda a, b, c: V(a, b + .045, c); K.tube(g, [V(0, -.05, -.015), V(0, .02, -.010), V(0, .075, -.005)], .019, "bl_biala", 10, 3, lambda i: 1 + .18 * math.sin(i * 2.0)); skull(g, P, False)
    for s in (-1, 1):
        g.ball(*P(s * .031, .110, .082), .008, .008, .006, "neon_cyjan", 10, 7); K.tube(g, [P(s * .004, .062, .085), P(s * .034, .066, .088), P(s * .066, .052, .070), P(s * .084, .068, .058)], [.006, .010, .007, .002], "tk_szary", 9, 5)
    K.tube(g, [P(.031 + .027 * math.cos(t), .112 + .029 * math.sin(t), .092) for t in (TAU * i / 22 for i in range(24))], .0028, G, 7, 1, None, False); K.tube(g, [P(.058, .105, .090), P(.075, .02, .07), P(.070, -.06, .04)], .0014, G, 5, 5)
    n = 28; R = [[P(rx * math.cos(t), y0, -.014 + rz * math.sin(t)) for t in (TAU * j / n for j in range(n))] for rx, rz, y0 in ((.086, .102, .150), (.090, .106, .158), (.090, .106, .182), (.084, .100, .186), (.078, .092, .196), (.066, .078, .228))]; K.skin(g, R, lambda i, j: "bl_biala" if i < 3 else "tk_granat", True, P(0, .18, -.01)); K.tube(g, [P(0, .215, -.014), P(.02, .275, -.035), P(.075, .300, -.075), P(.125, .255, -.105), P(.140, .195, -.11)], [.082, .056, .036, .022, .014], "tk_granat", 20, 6); g.ball(*P(.142, .175, -.11), .030, .030, .030, "bl_biala", 14, 9)
    for i in range(6):
        t = TAU * i / 6; o = P(.076 * math.cos(t), .213, -.014 + .090 * math.sin(t)); g.ball(*o, .007, .007, .007, "tk_musztarda", 8, 6)


def count_jaw(g):
    """Żuchwa hrabiego, zawias w (0, 0, 0)."""
    jawbone(g, lambda a, b, c: V(a, b - .055, c))


# --- sypialnia -----------------------------------------------------------------------------------------------

def bed(g, P, bw=.86, bl=1.02):
    """Łoże z baldachimem: toczone słupy, rzeźbione wezgłowie z nietoperzem, materac, poduchy. Wezgłowie przy -Z. Kołdra i śpioch osobno."""
    S = boxer(g, P); S(-bw, bw, .16, .36, -bl, bl, M, .022); S(-bw - .015, bw + .015, .15, .20, -bl - .01, bl + .015, W, .012); body(g, lambda a, b, c: P(a, .44 + b, c), [(-bw + .07, 0, .04, bl - .14), (-bw + .11, 0, .085, bl - .08), (0, .012, .095, bl - .07), (bw - .11, 0, .085, bl - .08), (bw - .07, 0, .04, bl - .14)], "tk_krem", 28, .35, 4)
    slab(lambda a, b, t: P(a, b, -bl + t), g, [(-bw, .20), (bw, .20), (bw + .01, .95), (.60, 1.18), (.34, 1.22), (.20, 1.38), (0, 1.46), (-.20, 1.38), (-.34, 1.22), (-.60, 1.18), (-bw - .01, .95)], -.03, .045, M, 5, .018); slab(lambda a, b, t: P(a, b, -bl + t), g, [(-.66, .48), (.66, .48), (.68, .90), (.40, 1.06), (0, 1.12), (-.40, 1.06), (-.68, .90)], .03, .068, "tk_bordo", 5, .03)
    for i in range(5):
        for j in range(2):
            g.ball(*P(-.44 + i * .22, .66 + j * .22, -bl + .070), .015, .015, .008, G, 10, 7)
    o = P(0, 1.30, -bl + .05); g.ball(*o, .045, .055, .026, W, 14, 9)                                                         # nietoperz z drewna
    for s in (-1, 1):
        slab(lambda a, b, t, s=s: P(s * a, 1.30 + b, -bl + .040 + t), g, [(.02, .03), (.12, .085), (.27, .045), (.235, -.005), (.17, .0), (.13, -.045), (.07, -.015), (.02, -.03)], 0, .022, W, 3, .006); K.tube(g, [P(s * .022, 1.345, -bl + .05), P(s * .030, 1.385, -bl + .05)], [.014, .002], W, 8, 2); g.ball(*P(s * .017, 1.315, -bl + .074), .008, .009, .005, "neon_zolty", 9, 6)
    for x in (-1, 1):
        for z in (-1, 1):
            K.lathe(g, P(x * bw, 0, z * bl), [(0, 0), (.055, 0), (.070, .03), (.060, .08), (.036, .12), (.052, .17), (.056, .30), (.050, .42), (.030, .50), (.044, .62), (.052, .74), (.034, .95), (.026, 1.35), (.030, 1.70), (.050, 1.80), (.034, 1.86), (.050, 1.94), (.050, 2.13), (0, 2.13)], W, 24, 3)
    S(-bw - .07, bw + .07, 2.10, 2.15, -bl - .07, bl + .07, W, .014); S(-bw - .10, bw + .10, 2.145, 2.23, -bl - .10, bl + .10, M, .022); S(-bw + .02, bw - .02, 2.09, 2.11, -bl + .02, bl - .02, "tk_fiolet", .004)
    for (ax, n_) in (("x", 13), ("z", 11)):                                 # lambrekin w ząbki z chwostami
        for s in (-1, 1):
            if ax == "x" and s < 0:
                continue
            L = bw + .075 if ax == "x" else bl + .075
            for i in range(n_):
                a0, a1 = -L + 2 * L * i / n_, -L + 2 * L * (i + 1) / n_; Q = lambda a, v, d, s=s, ax=ax: P(a, v, s * (bl + .078 + d)) if ax == "x" else P(s * (bw + .078 + d), v, a)
                K.skin(g, [[Q(a0 + (a1 - a0) * k / 8, 2.14 - q * (.10 + .10 * math.sin(math.pi * k / 8)), .012 * math.sin(math.pi * k / 8) * q + .004) for k in range(9)] for q in (0, .5, 1)], "tk_bordo", False, Q((a0 + a1) / 2, 2.0, -3)); g.ball(*Q((a0 + a1) / 2, 1.935, .012), .014, .020, .014, G, 10, 7)
    for s in (-1, 1):                                                      # zasłony zebrane sznurem
        for z0 in (-bl + .10,):
            n = 36; R = []
            for v, sc, sh in ((2.10, 1.0, 0), (1.70, .92, .02), (1.30, .62, .10), (1.12, .34, .16), (.95, .44, .14), (.60, .66, .08), (.16, .78, .05)):
                R.append([P(s * (bw + .060) + s * .040 * math.sin(TAU * k / n * 7) * (1 - .4 * (sc < .4)), v, z0 + (.44 * k / n) * sc + sh * .0) for k in range(n + 1)])
            K.skin(g, R, "tk_bordo", False, P(s * -3, 1, z0 + .2)); K.tube(g, [P(s * (bw + .02), 1.10, z0 - .02), P(s * (bw + .11), 1.09, z0 + .06), P(s * (bw + .02), 1.13, z0 + .19)], .014, G, 9, 5)
    for i, (x, t) in enumerate(((-.38, .12), (.38, -.1))):                   # poduchy
        body(g, lambda a, b, c, x=x, t=t: P(x + a * math.cos(t) - c * math.sin(t), .585 + b + (-.05 - c) * .25, -.74 + c * math.cos(t) + a * math.sin(t)), [(-.31, 0, .02, .10), (-.27, 0, .065, .17), (-.12, .012, .095, .185), (.12, .012, .095, .185), (.27, 0, .065, .17), (.31, 0, .02, .10)], ("bl_biala", "tk_krem")[i], 24, .7, 4)


def quilt(g):
    """Kołdra w łaty na łożu: oddycha (skaluje się w pionie), spód w (0, 0, 0). Pod nią brzuch, kolana i stopy."""
    n, m = 40, 34; hw, z0, z1 = .90, -.42, .98
    def h(x, z):
        belly = .30 * math.exp(-((x + .30) / .34) ** 2 - ((z - .02) / .30) ** 2); knee = .16 * math.exp(-((x + .28) / .20) ** 2 - ((z - .48) / .16) ** 2); feet = .17 * (math.exp(-((x + .40) / .075) ** 2) + math.exp(-((x + .20) / .075) ** 2)) * math.exp(-((z - .80) / .07) ** 2)
        return .07 + belly + knee + feet + .010 * math.sin(9 * x + 4 * z) + .008 * math.sin(13 * z - 5 * x)
    P = []
    for j in range(m + 1):
        z = z0 + (z1 - z0) * j / m; row = []
        for i in range(n + 1):
            u = -1 + 2 * i / n; x = u * hw; e = max(0.0, (abs(u) - .84) / .16); f = max(0.0, (z - .88) / .10); row.append(V(x - math.copysign(.0, x), h(x * .95, z) * (1 - e ** 2) - .24 * e ** 1.5 - .20 * f ** 1.6, z + .012 * math.sin(7 * x)))
        P.append(row)
    pal = ("tk_fiolet", "tk_musztarda", "tk_bordo", "tk_granat", "tk_zielen", "tk_krem"); K.skin(g, P, lambda j, i: pal[((i // 5) * 2 + (j // 5) * 3 + (i // 5) * (j // 5)) % 6], False, V(0, -9, .3))
    K.tube(g, [p + V(0, .012, -.01) for p in P[0]][::2], .026, "bl_biala", 10, 2)


def sleeper(g):
    """Śpioch-duch od pasa w górę: głowa na poduszce w (0, 0, 0), twarz w górę i lekko do przodu (+Z), szlafmyca, opaska na oczy uchylona."""
    b = "tk_biel"; K.skin(g, K.rings([(V(0, -.30, .30), V(.20, 0, 0), V(0, .09, .10)), (V(0, -.16, .20), V(.22, 0, 0), V(0, .10, .12)), (V(0, -.02, .09), V(.17, 0, 0), V(0, .12, .10)), (V(0, .06, .02), V(.165, 0, 0), V(0, .11, .13)), (V(0, .14, -.06), V(.16, 0, 0), V(0, .09, .13)), (V(0, .19, -.12), V(.10, 0, 0), V(0, .05, .08)), (V(0, .21, -.145), V(.01, 0, 0), V(0, .006, .008))], 30, 4), b, True)
    F_ = lambda a, v, d: V(a, .07 + v * .72 + d * .69, .115 - v * .69 + d * .72)
    for s in (-1, 1):
        K.tube(g, [F_(s * .030, .048, .030), F_(s * .062, .036, .036), F_(s * .094, .050, .020)], [.004, .008, .004], "czarny", 9, 5); g.ball(*F_(s * .090, -.012, .016), .022, .016, .010, "bl_roz", 12, 8)
        K.tube(g, [V(s * .16, -.05, .16), V(s * .24, -.02, .26), V(s * .20, .02, .36), V(s * .10, .03, .40)], [.050, .046, .040, .030], b, 14, 6); [K.tube(g, [V(s * .10 - s * .01 * k, .035, .385 + .022 * k), V(s * .075 - s * .012 * k, .045, .40 + .022 * k)], [.014, .010], b, 8, 2) for k in range(-1, 3)]
    g.ball(*F_(0, -.030, .030), .026, .030, .014, "czarny", 16, 10); g.ball(*F_(0, -.044, .036), .015, .010, .010, "sk_bordo", 10, 7)
    K.tube(g, [V(0, .12, -.04), V(.0, .20, -.17), V(.06, .22, -.30), V(.17, .13, -.36), V(.24, .02, -.34)], [.160, .115, .070, .045, .024], "bl_blekit", 26, 7); K.tube(g, [V(.165 * math.cos(t), .13 + .11 * math.sin(t) * .72 + .0, -.045 + .11 * math.sin(t) * -.69 + 0) for t in (TAU * i / 26 for i in range(28))], .030, "bl_biala", 11, 1, None, False)


def pompom(g):
    r = random.Random(3); g.ball(0, 0, 0, .040, .040, .040, "bl_biala", 14, 9)
    for i in range(70):
        d = K.unit(V(r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))); K.strand(g, d * .034, d, .022, .007, "bl_biala", .1)


# --- hol -----------------------------------------------------------------------------------------------------

def realtor_table(g, P, L=.46):
    """Stolik HELL ESTATES: obrus z falbaną, wachlarz ulotek, ciastka, dzwonek, czaszka z długopisami, balony. P: z do pokoju."""
    S = boxer(g, P); n = 44
    for k, (v0, v1, sl, amp) in enumerate(((.02, .74, "tk_bordo", .018), (.52, .74, "tk_musztarda", .022))):
        rim = K.cat([(x, z, 0) for x, z in ((-L, -.22), (-L, 0), (-L, .205), (-L + .035, .24), (-L / 2, .24), (0, .24), (L / 2, .24), (L - .035, .24), (L, .205), (L, 0), (L, -.22))], 10)[:, :2]; tn = np.gradient(rim, axis=0); no = np.stack([-tn[:, 1], tn[:, 0]], 1); no /= np.linalg.norm(no, axis=1, keepdims=True)
        K.skin(g, [[P(*(lambda q: (q[0], v + (.012 * math.cos(i * .42) if v == v0 and k else 0), q[1]))(rim[i] + no[i] * (.004 + .006 * k + amp * (.5 + .5 * math.sin(i * .82)) * (v1 - v) / (v1 - v0)))) for i in range(len(rim))] for v in np.linspace(v1, v0, 6)], sl, False, P(0, .4, -.1))
    slab(lambda a, b, t: P(a, .735 + t, b), g, [(-L - .02, -.23), (L + .02, -.23), (L + .02, .25), (-L - .02, .25)], 0, .022, "tk_bordo", 1, .006)
    for i in range(7):                                                     # ulotki
        Q = frame(P(-.20, .758 + i * .0016, .04), 90 + (i - 3) * 11); T = boxer(g, lambda a, b, c: Q(a + .06, b, c)); T(-.10, .10, 0, .0013, -.045, .045, "papier", .0004); T(-.02, .09, .0012, .0018, -.038, .038, ("tk_bordo", "tk_fiolet", "tk_zielen")[i % 3], .0002)
    K.lathe(g, P(.16, .757, .08), [(0, 0), (.060, 0), (.115, .014), (.118, .018), (.110, .018), (0, .008)], "bl_biala", 30, 2); r = random.Random(2)
    for i in range(8):                                                     # ciastka: nagrobki i duszki
        a = r.uniform(0, TAU); q = .065 * math.sqrt(r.random()); o = P(.16 + q * math.cos(a), .768 + .010 * (i // 3), .08 + q * math.sin(a)); K.lathe(g, o, [(0, 0), (.026, 0), (.029, .006), (.024, .012), (0, .013)], ("tk_braz", "tk_krem")[i % 2], 14, 2); [g.ball(*(o + V(.011 * math.cos(b), .013, .011 * math.sin(b))), .004, .003, .004, "czekolada", 6, 5) for b in (.4, 2.4, 4.3)]
    K.lathe(g, P(.36, .757, -.04), [(.052, 0), (.054, .008), (.030, .010), (.044, .012), (.040, .030), (.022, .044), (.006, .048), (.006, .056), (0, .057)], G, 24, 3)
    B = frame(P(-.38, .757, -.08), math.degrees(math.atan2(dirz(P)[0], dirz(P)[2])) - 12, 1.0); skull(g, B); [K.tube(g, [B(.012 * k, .20, -.01), B(.030 * k, .315, -.02 + .01 * k)], .0045, ("bl_niebieska", "bl_czerwona", "zolty")[k + 1], 8, 1) for k in (-1, 0, 1)]
    for i, (a, h, sl) in enumerate(((.43, 1.86, "bl_czarna"), (.30, 1.72, "pomarancz"), (.46, 1.60, "tk_fiolet"))):              # balony
        o = P(.42, .757, -.16); e = P(a, h, -.10 + .05 * i); K.tube(g, [o, (o + e) / 2 + V(.02, 0, .015), e - V(0, .13, 0)], .0022, "tk_krem", 5, 6); K.lathe(g, e - V(0, .13, 0), [(.012, -.012), (.004, 0), (.045, .025), (.098, .10), (.108, .16), (.080, .225), (.030, .255), (0, .258)], sl, 24, 4); D = dirz(P); sd = np.cross(V(0, 1, 0), D); [g.ball(*(e + V(0, .035, 0) + D * .098 + sd * q * .034), .014, .020, .006, "bl_biala", 9, 7) for q in (-1, 1)]; g.ball(*(e - V(0, .012, 0) + D * .104), .020, .012, .005, "bl_biala", 10, 7)
    K.lathe(g, P(.42, .757, -.16), [(0, 0), (.05, 0), (.052, .03), (.030, .05), (0, .055)], "stal", 18, 2)


def lever_plate(g, P):
    """Mosiężna tablica z gargulcem, z paszczy wystaje wajcha (osobno: lever_arm). Środek w (0, 0, 0)."""
    slab(lambda a, b, t: P(a, b, t), g, [(-.13, -.24), (.13, -.24), (.17, -.10), (.13, .05), (.16, .20), (0, .30), (-.16, .20), (-.13, .05), (-.17, -.10)], 0, .022, G, 5, .008); [K.lathe(g, P(a, b, .020), [(.013, 0), (.010, .007), (0, .008)], "zeliwo", 10, 2, dirz(P)) for a, b in ((-.12, -.18), (.12, -.18), (0, .25))]
    g.ball(*P(0, .06, .045), .092, .100, .060, G, 24, 15); g.ball(*P(0, -.035, .055), .066, .044, .048, "czarny", 18, 11); K.tube(g, [P(-.072, -.03, .085), P(0, -.085, .102), P(.072, -.03, .085)], [.010, .018, .010], G, 11, 5); K.tube(g, [P(-.072, -.02, .085), P(0, .010, .112), P(.072, -.02, .085)], [.010, .016, .010], G, 11, 5)
    for s in (-1, 1):
        g.ball(*P(s * .036, .085, .092), .022, .024, .018, "bl_biala", 14, 9); g.ball(*P(s * .034, .080, .108), .008, .010, .005, "czarny", 9, 6); K.tube(g, [P(s * .012, .112, .100), P(s * .040, .130, .100), P(s * .070, .112, .074)], [.007, .012, .005], G, 10, 4); K.tube(g, [P(s * .060, .13, .05), P(s * .10, .19, .055), P(s * .095, .245, .070)], [.022, .015, .002], G, 11, 5); K.tube(g, [P(s * .030, .005, .106), P(s * .030, -.020, .104)], [.007, .001], "bl_biala", 8, 2)
    g.ball(*P(0, .045, .112), .020, .016, .020, G, 12, 8)


def lever_arm(g):
    """Wajcha, zawias w (0, 0, 0), rączka w górę i do przodu."""
    K.tube(g, [V(0, 0, 0), V(0, .06, .07), V(0, .20, .105)], [.013, .012, .012], "stal", 12, 4); K.lathe(g, V(0, .185, .101), [(.014, 0), (.024, .010), (.028, .035), (.022, .065), (.030, .085), (.018, .105), (0, .110)], "bl_czerwona", 18, 3, V(0, .97, .2))


def hands(g, P, n=4, gap=.34):
    """Wieszak: ręce wystające ze ściany, każda pokazuje co innego."""
    S = boxer(g, P); S(-.20, (n - 1) * gap + .20, -.05, .05, 0, .022, M, .010); fur = "tk_zielen"
    for i in range(n):
        o = lambda a, b, c, i=i: P(i * gap + a, b, c); K.lathe(g, o(0, 0, .018), [(.070, 0), (.074, .010), (.050, .022), (.044, .018)], G, 24, 2, dirz(P)); K.tube(g, [o(0, 0, .02), o(0, -.01, .09), o(0, .05, .14)], [.036, .030, .026], fur, 16, 5); K.tube(g, [o(0, -.004, .052), o(0, -.010, .080)], [.044, .042], "bl_biala", 16, 2); body(g, lambda a, b, c, o=o: o(c, .095 + a, .150 + b), [(-.045, 0, .020, .024), (-.01, 0, .022, .036), (.035, .004, .018, .040), (.050, .004, .008, .030)], fur, 16, .8, 3)
        up = {0: (0, 0, 0, 0), 1: (0, 1, 1, 0), 2: (1, 0, 0, 1), 3: (1, 1, 1, 1)}[i % 4]                  # hak, ok, rock, piątka
        for k in range(4):
            a = -.028 + k * .0187; b0 = .135; q = [o(a, b0, .152), o(a * 1.1, b0 + .035, .160), o(a * 1.15, b0 + .062, .158), o(a * 1.2, b0 + .085, .152)] if up[k] else [o(a, b0, .154), o(a, b0 + .028, .172), o(a, b0 + .020, .200), o(a, b0 - .004, .198)]; K.tube(g, q, [.0100, .0095, .0085, .006], fur, 9, 4)
        K.tube(g, [o(.030, .085, .160), o(.055, .105, .176), o(.050, .135, .188) if i % 4 != 3 else o(.080, .125, .170)], [.012, .011, .008], fur, 9, 4)
    K.tube(g, [P(-.02, .16, .21), P(.0, .08, .205), P(.02, -.10, .19), P(-.01, -.42, .16)], [.035, .042, .034, .040], "tk_bordo", 14, 6); K.tube(g, [P(.05, .14, .21), P(.06, -.12, .19), P(.05, -.55, .155)], [.032, .034, .040], "tk_bordo", 14, 6)          # szalik


def stair_step(g, w, d, r):
    """Jeden stopień: deska z noskiem, podstopnica, chodnik i złoty pręt. Początek w środku deski, wierzch y = 0; +Z w górę schodów."""
    hexa(g, -w / 2 - .03, w / 2, -.036, 0, -d / 2 - .032, d / 2, "@" + W, .010); hexa(g, -w / 2, w / 2, -r + .001, -.034, -d / 2, -d / 2 + .018, "@" + M, .004); q = .33; hexa(g, -q, q, .0, .008, -d / 2 - .034, d / 2, "@tk_fiolet", .003); hexa(g, -q, q, -r, .006, -d / 2 - .040, -d / 2 - .030, "@tk_fiolet", .003); [hexa(g, *sorted((s * (q - .035), s * (q - .02))), .0082, .0095, -d / 2 - .032, d / 2, "@tk_musztarda", .0004) for s in (-1, 1)]; K.tube(g, [V(-q - .05, .012, d / 2 - .012), V(q + .05, .012, d / 2 - .012)], .009, G, 10, 1); [g.ball(s * (q + .05), .012, d / 2 - .012, .015, .015, .015, G, 10, 7) for s in (-1, 1)]


def blind_door(g, w=.90, h=2.0):
    """Drzwi donikąd: skrzydło z zawiasem w (0, 0, 0), otwiera się w +Z; za nim mur (blind_wall)."""
    n = 5
    for i in range(n):
        a = i * w / n; hexa(g, a + .003, a + w / n - .003, .01 + .004 * (i % 3), h - .01 * (i % 2), -.022, .022, "@" + (M if i % 2 else W), .008)
    for v in (.30, h - .32):
        for s in (-1, 1):
            hexa(g, .01, w - .10, v - .03, v + .03, *sorted((s * .020, s * .032)), "@zeliwo", .006); K.tube(g, [V(w - .11, v, s * .028), V(w - .06, v + .035, s * .028), V(w - .09, v + .055, s * .028)], [.016, .012, .006], "zeliwo", 9, 4)
    for s in (-1, 1):
        K.lathe(g, V(w - .10, .98, s * .022), [(.034, 0), (.036, .006), (.014, .014), (.014, .034), (.030, .044), (.030, .058), (0, .070)], G, 20, 3, V(0, 0, s))
    g.ball(w * .42, 1.52, .035, .080, .095, .040, G, 20, 13); [g.ball(w * .42 + s * .030, 1.545, .070, .014, .016, .010, "czarny", 10, 7) for s in (-1, 1)]; K.tube(g, [V(w * .42 + .055 * math.sin(t), 1.445 + .055 * math.cos(t), .078) for t in (TAU * i / 20 for i in range(22))], .008, G, 8, 1, None, False)


def blind_wall(g, P, w=.90, h=2.0):
    """Zamurowany otwór i framuga: cegły rzędami, jedna wystaje, z jednej dziury patrzą oczy."""
    S = boxer(g, P); r = random.Random(6); S(-w / 2, w / 2, 0, h, .0, .012, "tk_szary", .002)
    for j in range(int(h / .085)):
        o = 0 if j % 2 else .10
        for i in range(-1, 6):
            a, b = -w / 2 + i * .20 + o, -w / 2 + (i + 1) * .20 + o - .012; a, b = max(a, -w / 2 + .004), min(b, w / 2 - .004)
            if b - a < .03 or (j in (14, 15) and .02 < (a + b) / 2 < .22):
                continue
            S(a, b, j * .085 + .006, j * .085 + .079, .008, .034 + r.uniform(0, .014) + (.05 if (i, j) == (1, 7) else 0), ("tk_bordo", "pomarancz", "sk_braz")[r.randrange(3)] if r.random() < .5 else "sk_braz", .008)
    S(.02, .22, 1.19, 1.355, .010, .016, "czarny", .002); [g.ball(*P(.085 + s * .036, 1.275, .024), .021, .023, .010, "bl_biala", 13, 8) or g.ball(*P(.088 + s * .036, 1.272, .034), .008, .010, .004, "czarny", 9, 6) for s in (0, 2)]
    for s in (-1, 1):
        S(*sorted((s * (w / 2 - .002), s * (w / 2 + .085))), 0, h + .02, 0, .070, W, .012); S(*sorted((s * (w / 2 - .012), s * (w / 2 + .10))), 0, .16, 0, .082, W, .012)
    S(-w / 2 - .11, w / 2 + .11, h + .01, h + .10, 0, .085, W, .014); S(-w / 2 - .14, w / 2 + .14, h + .095, h + .125, 0, .11, W, .010)


# --- podwórko ------------------------------------------------------------------------------------------------

def pumpkin(g, x, y, z, k=1.0, yaw=0.0, mood=0):
    """Dynia wydrążona: żebra jednym gładkim płaszczem, wycięte oczy i zęby świecą od środka, ogonek jak rogal."""
    P = frame((x, y, z), yaw, k); n = 70; R = []
    for v, q in ((.012, .10), (.0, .17), (.03, .225), (.09, .262), (.16, .268), (.23, .235), (.275, .165), (.282, .10), (.262, .045), (.255, .005)):
        R.append([P(q * (1 - .085 * (abs(math.sin(5 * t)) < .35) * (1 - abs(math.sin(5 * t)) / .35) ** .8) * math.cos(t), v + .006 * math.sin(5 * t), q * (1 - .085 * (abs(math.sin(5 * t)) < .35) * (1 - abs(math.sin(5 * t)) / .35) ** .8) * math.sin(t)) for t in (TAU * j / n for j in range(n))])
    K.skin(g, R, "pomarancz", True, P(0, .14, 0)); K.tube(g, [P(0, .25, 0), P(.01, .31, .0), P(.05, .35, .01), P(.10, .345, .0)], [.040, .026, .022, .028], "tk_oliwka", 12, 5, lambda i: 1 + .12 * math.sin(i * 2.4))
    f = lambda a, v: P(.274 * math.sin(a) * math.sqrt(max(0, 1 - ((v - .15) / .19) ** 2)) ** .5, v, -.274 * math.cos(a) * math.sqrt(max(0, 1 - ((v - .15) / .19) ** 2)) ** .5); fan = lambda pts, sl="swiatlo": [g.poly([f(*pts[0]), f(*pts[i]), f(*pts[i + 1])], "@" + sl, f(*pts[0]) - P(0, .15, 0)) for i in range(1, len(pts) - 1)]
    for s in (-1, 1):
        fan([(s * .16, .205), (s * .38, .205 + (.035 if mood == 0 else -.01)), (s * .42, .165), (s * .28, .150)]); fan([(s * .245, .188), (s * .305, .190), (s * .300, .160), (s * .250, .158)], "czarny")
    fan([(0, .165), (.055, .125), (-.055, .125)])
    T = [(-.48, .105), (-.36, .075), (-.30, .095), (-.20, .055), (-.12, .082), (0, .045), (.12, .082), (.20, .055), (.30, .095), (.36, .075), (.48, .105)]; B = [(.36, .040), (.18, .015), (0, .010), (-.18, .015), (-.36, .040)]
    for i in range(10):
        a, b = T[i], T[i + 1]; c = (((a[0] + b[0]) / 2) * .80, .030 - .012 * (1 - abs(i - 4.5) / 5)); g.poly([f(*a), f(*b), f(*c)], "@swiatlo", f(*c) - P(0, .15, 0))
    g.boxes.append(("Dynia", x - .22 * k, x + .22 * k, y, y + .3 * k, z - .22 * k, z + .22 * k))


def dead_tree(g, dx, dz):
    """Uschnięte drzewo z twarzą: pień z korzeniami, dziuple-oczy, konary jak ręce z palcami."""
    B = V(dx, 0, dz); r = random.Random(12); T = [B + V(0, -.05, 0), B + V(.03, .35, .01), B + V(.08, .9, .02), B + V(-.05, 1.6, 0), B + V(.08, 2.3, .04), B + V(.02, 3.05, 0)]; K.tube(g, T, [.34, .25, .20, .17, .13, .07], W, 22, 6, lambda i: 1 + .05 * math.sin(i * 1.7))
    for i in range(6):
        a = TAU * i / 6 + .3; e = V(math.cos(a), 0, math.sin(a) * .8); K.tube(g, [B + V(0, .26, 0) + e * .16, B + V(0, .10, 0) + e * .32, B + V(0, -.02, 0) + e * .55], [.10, .07, .02], W, 12, 5)
    for i in range(8):
        a = i * 2.4 + .4; e = V(math.cos(a), 0, math.sin(a) * .55); o = T[3] + (T[5] - T[3]) * (i / 7.0); L = .98 - i * .06; p1, p2 = o + e * L * .5 + V(0, .26, 0), o + e * L + V(0, .40 + .1 * (i % 2), 0); K.tube(g, [o, p1, p2], [.070, .048, .034], W, 12, 6)
        for q in (-.7, 0, .7):
            d = V(e[0] * math.cos(q) - e[2] * math.sin(q), .45 + .2 * math.cos(3 * i + q), e[2] * math.cos(q) + e[0] * math.sin(q)); K.tube(g, [p2, p2 + d * .16, p2 + d * .30 + V(0, .05, 0)], [.028, .017, .003], W, 8, 4)
    Z = V(0, 0, -1)
    for s in (-1, 1):
        o = B + V(.035 + s * .085, 1.36, -.155); K.tube(g, [o + V(.055 * math.cos(t), .062 * math.sin(t), -.012) for t in (TAU * i / 16 for i in range(18))], .020, W, 9, 1, None, False); g.ball(*(o + V(0, 0, .010)), .055, .060, .022, "neon_zolty", 16, 10); g.ball(*(o + V(-s * .012, -.010, -.014)), .016, .026, .008, "czarny", 10, 7); K.tube(g, [o + V(-s * .07, .06, -.02), o + V(0, .105, -.03), o + V(s * .08, .10, .0)], [.014, .022, .010], W, 10, 4)
    o = B + V(.05, 1.02, -.185); g.ball(*o, .085, .120, .045, "czarny", 18, 12); K.tube(g, [o + V(.088 * math.cos(t), .125 * math.sin(t), -.010) for t in (TAU * i / 20 for i in range(22))], .022, W, 9, 1, None, False)
    g.boxes.append(("Drzewo", dx - .24, dx + .24, 0, 3, dz - .24, dz + .24))


PARTS = {"plomien": fire_tongue, "seans": seance_table, "kula": crystal, "karta": tarot, "regal": pivot_case, "hrabia": count_head, "zuchwa": count_jaw, "koldra": quilt, "spioch": sleeper, "pompon": pompom,
         "wajcha": lever_arm, "stopien": lambda g: stair_step(g, 1.12 - .06, 4.2 / 17, 3.19 / 17), "donikad": blind_door}

if __name__ == "__main__":
    from rek import zab_all
    zab_all(PARTS, sys.argv[1:])
