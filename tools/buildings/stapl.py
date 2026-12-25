"""Klocki startupu STAPLR, „Uber dla zszywaczy” (missions_city.startup): zszywacze w każdym rozmiarze, zjeżdżalnia do kulek, budka do płakania, prezes na kółkach..."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from micro import blanket, curtain, hexa, loop, soft  # noqa: F401

A = "startup2"
TAU = math.tau
HINGE = (-.40, .105)                     # zawias zszywacza (x, y) przy długości 1


def frame(o, yaw=0.0, k=1.0, tilt=0.0):
    """Układ rzeczy: x = długość (obrót yaw wokół pionu [stopnie]), tilt = pochylenie wokół z."""
    a = math.radians(yaw); X, Z = V(math.cos(a), 0, -math.sin(a)), V(math.sin(a), 0, math.cos(a)); Y = V(0, 1, 0); t = math.radians(tilt); X, Y = X * math.cos(t) + Y * math.sin(t), Y * math.cos(t) - X * math.sin(t); o = np.asarray(o, float)
    return lambda x, y, z: o + (X * x + Y * y + Z * z) * k


def body(g, P, prof, slot, n=20, sq=.55, cuts=3, bottom=1.0):
    """Obły korpus wzdłuż x: prof = [(x, środek y, pół wysokości, pół szerokości)]; bottom < 1 spłaszcza spód."""
    C = K.cat(prof, cuts); t = np.linspace(0, TAU, n, endpoint=False) + TAU / n / 2; c, s = np.cos(t), np.sin(t); c, s = np.sign(c) * np.abs(c) ** sq, np.sign(s) * np.abs(s) ** sq
    K.skin(g, [[P(x, y + h * b * (bottom if b < 0 else 1), w * a) for a, b in zip(c, s)] for x, y, h, w in C], slot, True, None, True)


def stapler_arm(g, P, slot, n=20, taxi=False, cuts=3):
    """Górna szczęka: obły garb, gumowy klawisz, chromowany magazynek; zawias w (0, 0)."""
    body(g, P, [(-.055, .015, .020, .058), (-.03, .030, .050, .076), (.10, .055, .058, .082), (.36, .075, .062, .084), (.62, .068, .056, .082), (.80, .050, .046, .076), (.895, .034, .034, .062), (.915, .030, .012, .034)], slot, n, .62, cuts, .55)
    body(g, P, [(.50, .128, .006, .050), (.56, .134, .012, .060), (.76, .116, .014, .058), (.84, .094, .008, .044)], "bl_czarna", max(12, n - 6), .7, cuts)
    hx = lambda a, b, c, d, w, sl, q=.006: g.soft_hexa([[[P(x, y, z) for z in (-w, w)] for y in (c, d)] for x in (a, b)], "@" + sl, b=q)
    hx(-.01, .885, -.012, .032, .048, "chrom", .008); hx(.875, .905, -.020, .030, .050, "chrom", .006)
    for x in (.20, .30, .40):
        hx(x, x + .05, .000, .014, .050, "stal", .002)
    if taxi:                                                                # kogut taksówki
        hx(.24, .42, .135, .152, .030, "bl_czarna", .004); hx(.25, .41, .150, .200, .026, "zolty", .012)


def stapler_base(g, P, slot, n=20, cuts=3):
    """Stopa z gumą, kowadełko i jarzmo zawiasu."""
    body(g, P, [(-.50, .022, .010, .050), (-.485, .024, .020, .076), (-.30, .026, .024, .084), (.30, .024, .022, .080), (.50, .022, .020, .074), (.535, .021, .009, .050)], slot, n, .60, cuts, .9)
    hx = lambda a, b, c, d, w0, w1, sl, q=.006: g.soft_hexa([[[P(x, y, z) for z in (w0, w1)] for y in (c, d)] for x in (a, b)], "@" + sl, b=q)
    hx(.40, .50, .040, .050, -.042, .042, "chrom", .003); hx(.435, .465, .049, .0515, -.020, .020, "czarny", .0005)
    for s in (-1, 1):
        hx(-.455, -.335, .030, .150, *sorted((s * .060, s * .074)), "stal", .010)
        K.lathe(g, P(HINGE[0], HINGE[1], s * .074), [(.026, 0), (.024, .010), (0, .012)], "chrom", 14, 2, P(0, 0, s) - P(0, 0, 0)) if n > 12 else None
    for x in (-.40, .38):
        hx(x, x + .10, -.004, .006, -.055, .055, "guma", .002)


def stapler(g, o, yaw, k, slot, up=13.0, n=20, taxi=False, cuts=3, base=None, tilt=0.0):
    P = frame(o, yaw, k, tilt); stapler_base(g, P, base or slot, n, cuts); a = math.radians(up); c, s = math.cos(a), math.sin(a)
    stapler_arm(g, lambda x, y, z: P(HINGE[0] + x * c - y * s, HINGE[1] + x * s + y * c, z), slot, n, taxi, cuts)


def fleet(g, f, w=1.92, h=1.30):
    """OUR FLEET: garaż na dwadzieścia zszywaczy-taksówek z numerami miejsc; jedno puste, jeden stoi do góry nogami."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .028, "@drewno_jasne", .010); F.rb(f, -w / 2 - .03, w / 2 + .03, h - .015, h + .035, 0, .20, "@bl_czarna", .010); F.rb(f, -w / 2 - .03, w / 2 + .03, -.035, .015, 0, .20, "@bl_czarna", .010)
    for e in (-1, 1):
        F.rb(f, *sorted((e * w / 2, e * (w / 2 + .03))), 0, h, 0, .20, "@bl_czarna", .008)
    cols = ("zolty", "bl_czerwona", "tk_fiolet", "bl_mieta", "bl_roz", "bl_niebieska", "tk_pomarancz"); cw, ch = w / 5, (h - .03) / 4; yaw = math.degrees(math.atan2(-f.u[2], f.u[0]))
    for r in range(4):
        if r:
            F.rb(f, -w / 2, w / 2, r * ch, r * ch + .018, .02, .19, "@bl_biala", .006)
        for i in range(5):
            u, v = -w / 2 + cw * (i + .5), r * ch + (.018 if r else .015); m = r * 5 + i
            if i:
                F.rb(f, u - cw / 2 - .005, u - cw / 2 + .005, v, v + ch * .42, .02, .17, "@bl_biala", .003)
            K.lathe(g, f.P(u - cw * .36, v + ch - .055, .028), [(.021, 0), (.020, .004), (0, .005)], cols[m % 7], 14, 1, f.n)
            if m == 13:                                                     # wolne miejsce: tylko plama oleju
                K.skin(g, [[f.P(u + q * (.060 + .012 * math.sin(3 * t)) * math.cos(t), v + .002 * (1 - q), .10 + q * .042 * math.sin(t)) for t in (TAU * j / 18 for j in range(18))] for q in (1, .5, .02)], "czarny", True, f.P(u, v - 3, .10)); continue
            if m == 7:                                                      # wypadek przy pracy
                Q = frame(f.P(u, v + .070, .10), yaw, .27); R = lambda x, y, z, Q=Q: Q(x, -y, -z); stapler_base(g, R, cols[m % 7], 10, 2); stapler_arm(g, lambda x, y, z: R(HINGE[0] + x, HINGE[1] + y, z), cols[m % 7], 10, False, 2); continue
            stapler(g, f.P(u - .008, v, .102), yaw + (180 if m % 3 == 1 else 0), .30, cols[m % 7], (9, 16, 4, 24)[m % 4], 10, m % 2 == 0, 2)


def reception(g, x0, x1, z0, z1, y, h=1.05):
    """Lada: ryflowany, wygięty front, czarny cokół, gruby biały blat; z tyłu półki, segregatory i kosz."""
    cx, w = (x0 + x1) / 2, (x1 - x0) / 2; n = 260
    def rim(off, wave=0.0):
        q = []
        for i in range(n + 1):
            u = -1 + 2 * i / n; e = max(0, 1 - abs(u) ** 5); q.append((cx + u * (w + off), z0 + .16 * (1 - e) - .05 * math.cos(u * math.pi / 2) - off + wave * abs(math.sin(i / n * 34 * math.pi))))
        return q
    a, b = rim(0, .016), rim(0, .016)
    K.skin(g, [[V(p[0], v, p[1]) for p in a] for v in (y + .09, y + .11, y + .55, y + h - .10, y + h - .075)], "tk_fiolet", False, V(cx, y + .5, z1 + 6))
    c = rim(-.035); K.skin(g, [[V(p[0], v, p[1]) for p in c] for v in (y, y + .09)], "bl_czarna", False, V(cx, y, z1 + 6)); c = rim(-.012); K.skin(g, [[V(p[0], v, p[1]) for p in c] for v in (y + h - .078, y + h - .042)], "neon_zolty", False, V(cx, y, z1 + 6))
    for e, xx in ((-1, x0), (1, x1)):                                      # boki
        hexa(g, *sorted((xx, xx - e * .045)), y, y + h - .045, z0 + .13, z1 - .02, "@drewno_jasne", .010)
    top = rim(.045)[::5]; ring = top + [(x1 + .045, z1 + .04), (cx, z1 + .04), (x0 - .045, z1 + .04)]
    K.skin(g, [[V(cx + (p[0] - cx) * q, v, (z0 + z1) / 2 + (p[1] - (z0 + z1) / 2) * q) for p in ring] for q, v in ((.3, y + h - .045), (.985, y + h - .045), (1, y + h - .036), (1, y + h - .010), (.988, y + h), (.3, y + h), (.01, y + h))], "bl_biala", True, V(cx, y + h - .022, (z0 + z1) / 2))
    for v in (.10, .46):                                                    # zaplecze
        hexa(g, x0 + .04, x1 - .04, y + v, y + v + .025, z0 + .16, z1 - .05, "@drewno_jasne", .006)
    hexa(g, cx - .012, cx + .012, y + .12, y + h - .05, z0 + .16, z1 - .06, "@drewno_jasne", .005); r = random.Random(5); u = x0 + .08
    for i in range(8):                                                      # segregatory
        t = r.uniform(.045, .065); hexa(g, u, u + t, y + .487, y + .487 + r.uniform(.27, .30), z1 - .32, z1 - .07, ("@bl_czerwona", "@bl_niebieska", "@tk_fiolet", "@zolty", "@tk_zielen")[i * 2 % 5], .006); hexa(g, u + .012, u + t - .012, y + .60, y + .66, z1 - .072, z1 - .068, "@papier", .001); u += t + .004
    for i in range(3):
        hexa(g, cx + .10 + i * .012, cx + .42 - i * .02, y + .487 + i * .022, y + .507 + i * .022, z1 - .34, z1 - .10 + i * .01, "@papier", .003)
    K.lathe(g, V(x1 - .20, y + .128, z1 - .20), [(0, 0), (.085, 0), (.092, .01), (.112, .24), (.106, .245), (.090, .03), (0, .026)], "bl_czarna", 22, 2); K.lathe(g, V(x0 + .32, y + .128, z1 - .22), [(0, 0), (.06, 0), (.10, .03), (.115, .10), (.108, .105), (.09, .04), (0, .03)], "bl_mieta", 22, 3)


def candy(g, x, z, y):
    """Miska ze zszywkami dla gości i dzwonek recepcyjny."""
    K.lathe(g, V(x, y, z), [(0, 0), (.032, 0), (.034, .006), (.058, .030), (.070, .052), (.066, .054), (.050, .034), (0, .026)], "bl_roz", 24, 3); r = random.Random(8)
    for _ in range(16):
        a, q = r.uniform(0, TAU), r.uniform(0, .042); o = V(x + q * math.cos(a), y + .046 + r.uniform(0, .010), z + q * math.sin(a)); b = r.uniform(0, TAU); d = V(math.cos(b), 0, math.sin(b)); K.tube(g, [o - d * .011 - V(0, .012, 0), o - d * .011, o + d * .011, o + d * .011 - V(0, .012, 0)], .0016, "chrom", 5, 1)


def ball_pit(g, x, z, y, r=.64):
    """BRAINSTORM PIT: dmuchany basen, kulki i ręka stażysty z kubkiem."""
    for i, (c, v) in enumerate((("tk_fiolet", .095), ("zolty", .255), ("tk_fiolet", .410))):
        q = [V(x + r * math.cos(TAU * k / 44), y + v, z + r * math.sin(TAU * k / 44)) for k in range(45)]; K.tube(g, q + [q[1]], .098 - .006 * i, c, 14, 1, lambda j: 1 + .018 * math.cos(j * TAU / 5.5), False)
    K.lathe(g, V(x, y, z), [(r - .02, .34), (r * .5, .37), (0, .38)], "bl_niebieska", 28, 2); rnd = random.Random(12); pts = []
    for _ in range(6000):
        a, q = rnd.uniform(0, TAU), (r - .135) * math.sqrt(rnd.random()); p = (x + q * math.cos(a), z + q * math.sin(a))
        if all((p[0] - s[0]) ** 2 + (p[1] - s[1]) ** 2 > .072 ** 2 for s in pts):
            pts.append(p)
    for i, (a, b) in enumerate(pts):
        g.ball(a, y + .395 + .030 * math.cos(math.hypot(a - x, b - z) * 3) + rnd.uniform(-.012, .016), b, .044, .044, .044, ("bl_czerwona", "zolty", "bl_niebieska", "bl_mieta", "bl_roz", "tk_pomarancz")[rnd.randrange(6)], 12, 8)
    for i, (a, b) in enumerate(((-.78, -.30), (-.70, .28), (.10, -.80))):  # uciekinierki
        g.ball(x + a, y + .044, z + b, .044, .044, .044, ("bl_mieta", "bl_czerwona", "zolty")[i], 14, 9)
    o = V(x - .24, y + .40, z - .16)                                       # stażysta numer trzy
    K.tube(g, [o, o + V(-.02, .10, .0), o + V(-.045, .20, -.01)], [.047, .046, .050], "krata_niebieska", 16, 4); K.tube(g, [o + V(-.042, .19, -.01), o + V(-.055, .26, -.012), o + V(-.060, .30, -.012)], [.031, .028, .036], "skora_twarz", 14, 4); h = o + V(-.062, .335, -.012); g.ball(*h, .040, .044, .034, "skora_twarz", 16, 11)
    for i in range(4):
        K.tube(g, [h + V(-.02, .012 - i * .020, .020), h + V(-.062, .012 - i * .020, .034), h + V(-.092, .010 - i * .020, .006)], .0115, "skora_twarz", 9, 4)
    m = h + V(-.075, -.045, -.022); K.lathe(g, m, [(0, 0), (.036, 0), (.040, .006), (.040, .092), (.036, .094), (.034, .012), (0, .010)], "bl_biala", 22, 1); K.lathe(g, m, [(.0345, .078), (0, .079)], "czekolada", 18, 1)


def slide(g, pts, r=.29, slot="zolty"):
    """Rura zjeżdżalni z kołnierzami na łączeniach; dolny koniec otwarty, z grubą wargą."""
    C = K.cat([np.asarray(p, float) for p in pts], 8); T = K.unit(np.gradient(C, axis=0)); n = 30; R, I_ = [], []; u = V(1, 0, 0)
    for c, t in zip(C, T):
        a = K.unit(u - t * np.dot(u, t)); b = np.cross(t, a); R.append([c + (a * math.cos(TAU * j / n) + b * math.sin(TAU * j / n)) * r for j in range(n)]); I_.append([c + (a * math.cos(TAU * j / n) + b * math.sin(TAU * j / n)) * (r - .02) for j in range(n)])
    K.skin(g, R, slot)
    for q0, q1, t in zip(I_[-9:], I_[-8:], T[-9:]):                        # wnętrze widoczne od dołu
        for j in range(n):
            k = (j + 1) % n; c = (q0[j] + q1[k]) / 2; m = np.mean(q0 + q1, axis=0); g.poly([q0[j], q0[k], q1[k], q1[j]], "@tk_pomarancz", m - c)
    g.poly([p for p in I_[-9]], "@czarny", T[-1])
    for i in list(range(6, len(C) - 4, 8)) + [len(C) - 1]:
        w = .026 if i == len(C) - 1 else .017; q = R[i]; K.tube(g, q + [q[0], q[1]], w, "tk_pomarancz" if i != len(C) - 1 else "bl_czerwona", 10, 1, None, False)
        if i != len(C) - 1:
            for j in range(0, n, 5):
                d = K.unit(q[j] - C[i]); g.ball(*(q[j] + d * .016), .010, .010, .010, "chrom", 8, 6)


def cry_pod(g, f, w=.92, d=.76, h=2.18):
    """CRY POD: budka telefoniczna do płakania; pikowane ściany, stołek, chusteczki, chmurka z deszczem na suficie."""
    H = loop(w / 2, h / 2, .16, 9); m = h / 2 + .05; P = lambda a, b, dd: f.P(a, m + b, dd); n = len(H)
    for s0, s1, d0, d1, sl, inn in ((1, 1, 0, d, "tk_lila", 0), (.90, .90, .04, d, "tk_krem", 1)):      # skorupa i wnętrze
        for j in range(n):
            q = (j + 1) % n; a, b = H[j], H[q]; no = f.u * (a[0] + b[0]) + V(0, a[1] + b[1], 0); no = no / np.linalg.norm(no) * (-1 if inn else 1); k = (lambda p, s=s0: (p[0] * s, p[1] * (s + .045 if s < 1 else 1)))
            for t0, t1 in ((0, .33), (.33, .66), (.66, 1)):
                g.poly([P(*k(a), d0 + (d1 - d0) * t0), P(*k(b), d0 + (d1 - d0) * t0), P(*k(b), d0 + (d1 - d0) * t1), P(*k(a), d0 + (d1 - d0) * t1)], "@" + sl, no)
    k = [(p[0] * .90, p[1] * .945) for p in H]
    for j in range(n):                                                      # ramka czołowa
        q = (j + 1) % n; g.poly([P(*H[j], d), P(*H[q], d), P(*k[q], d), P(*k[j], d)], "@bl_biala", f.n)
    g.poly([P(*p, .04) for p in k], "@tk_krem", f.n)
    C_ = loop(w / 2 * .955, h / 2 * .975, .15, 9); rim = []
    for a, b in zip(C_, C_[1:] + C_[:1]):
        e = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / .06)); rim += [P(a[0] + (b[0] - a[0]) * t / e, a[1] + (b[1] - a[1]) * t / e, d + .004) for t in range(e)]
    K.tube(g, rim + rim[:2], .024, "tk_fiolet", 12, 1, None, False)
    for r in range(7):                                                      # pikowane poduszki
        for i in range(4):
            u, v = -.30 + i * .20 + (.0 if r % 2 else -.0), .52 + r * .215; F.rb(f, u - .096, u + .096, v, v + .208, .035, .085, "@tk_lila", .035); g.ball(*f.P(u, v + .104, .087), .010, .010, .008, "zloto", 8, 6) if i < 4 else None
    F.rb(f, -w / 2 + .02, w / 2 - .02, 0, .07, .02, d - .02, "@bl_czarna", .012)
    o = f.P(-.06, .10, .36); K.lathe(g, o, [(0, 0), (.13, 0), (.13, .012), (.03, .03), (.026, .36), (0, .37)], "chrom", 20, 2); K.lathe(g, o + V(0, .36, 0), [(0, 0), (.16, 0), (.185, .025), (.18, .065), (.10, .085), (0, .085)], "tk_musztarda", 26, 3)
    F.rb(f, .20, .40, 1.02, 1.045, .06, .30, "@drewno_jasne", .008); F.rb(f, .225, .375, 1.045, 1.125, .09, .24, "@bl_blekit", .012); K.skin(g, [[f.P(.30 + .035 * q * math.cos(t), 1.125 + .075 * (1 - q) + .012 * math.sin(3 * t) * q, .165 + .030 * q * math.sin(t)) for t in (TAU * j / 16 for j in range(16))] for q in (.55, .9, .7, .35, .05)], "bl_biala", True, f.P(.30, 1.1, .165))
    r = random.Random(3)
    for i in range(11):                                                     # zużyte chusteczki
        g.ball(*f.P(r.uniform(-.34, .36), .115 + r.uniform(0, .02), r.uniform(.45, .68)), .030, .024, .028, "bl_biala", 9, 6)
    for a, b, q in ((-.13, .0, .085), (0, .03, .115), (.13, .0, .090), (.05, -.03, .080), (-.06, -.03, .080)):       # chmurka
        g.ball(*f.P(-.04 + a, 1.94 + b, .30), q, q * .72, q * .8, "tk_szary", 18, 12)
    for i in range(6):
        a = -.20 + i * .064; l = .10 + .05 * (i % 3); K.tube(g, [f.P(a, 1.89, .30), f.P(a, 1.89 - l, .30)], .0025, "chrom", 5, 1); K.lathe(g, f.P(a, 1.89 - l - .034, .30), [(0, 0), (.011, .010), (.009, .020), (0, .038)], "bl_niebieska", 10, 2)
    F.rb(f, .445, .475, .95, 1.25, d - .01, d + .045, "@chrom", .008); p, q = f.P(-w / 2, 0, 0), f.P(w / 2, 0, d + .02); g.boxes.append(("BudkaPlacz", min(p[0], q[0]), max(p[0], q[0]), f.o[1], f.o[1] + h + .06, min(p[2], q[2]), max(p[2], q[2])))
    return [P(*p, d - .03) for p in k]


def ceo_bot(g, x, z, y, yaw=0.0):
    """CEO-BOT: tablet na kiju i trzech kółkach, z hawajskim wieńcem i drinkiem w uchwycie. Zwraca Facade ekranu (środek)."""
    P = frame((x, y, z), yaw); K.lathe(g, P(0, .055, 0), [(0, 0), (.17, 0), (.19, .012), (.185, .040), (.12, .070), (.035, .095), (.030, .12)], "bl_biala", 32, 3); K.lathe(g, P(0, .066, 0), [(.191, 0), (.194, .008), (.190, .016)], "neon_cyjan", 32, 1)
    for i in range(3):
        t = TAU * i / 3 + .5; c = P(.135 * math.cos(t), .034, .135 * math.sin(t)); d = P(math.cos(t + TAU / 4), 0, math.sin(t + TAU / 4)) - P(0, 0, 0); K.lathe(g, c - d * .014, [(0, 0), (.030, 0), (.034, .005), (.034, .023), (.030, .028), (0, .028)], "guma", 18, 1, d)
    K.tube(g, [P(0, .15, 0), P(0, .70, 0), P(0, 1.20, 0)], .017, "chrom", 14, 2); K.tube(g, [P(0, .62, 0), P(0, .70, 0)], .026, "bl_czarna", 14, 1)
    f = Facade(g, P(0, 1.36, .012), P(0, 0, 1) - P(0, 0, 0), 1, 0, 1, "@bl_czarna"); F.rb(f, -.205, .205, -.205, .205, -.022, .012, "@bl_czarna", .016, True); K.lathe(g, f.P(0, .192, .012), [(.005, 0), (0, .002)], "chrom", 8, 1, f.n)
    r = random.Random(2)
    for i in range(26):                                                     # wieniec z kwiatów
        t = TAU * i / 26; a, b = .105 * math.cos(t), .15 * math.sin(t); c = P(a, 1.06 + b * .75, .035 + .030 * math.sin(t * .5)); sl = ("bl_roz", "zolty", "bl_biala", "tk_pomarancz")[i % 4]
        for q in range(5):
            e = TAU * q / 5 + i; g.ball(*(c + (P(math.cos(e), math.sin(e), 0) - P(0, 0, 0)) * .013), .012, .012, .008, sl, 8, 5)
        g.ball(*(c + (P(0, 0, 1) - P(0, 0, 0)) * .008), .007, .007, .006, "zolty", 7, 5)
    K.tube(g, [P(.015, .84, 0), P(.09, .84, .0), P(.115, .84, 0)], .008, "bl_czarna", 8, 3); o = P(.16, .80, 0); K.lathe(g, o, [(0, 0), (.022, .002), (.050, .030), (.058, .062), (.050, .092), (.044, .094), (.048, .064), (0, .060)], "tk_braz", 24, 3); K.lathe(g, o, [(.047, .082), (0, .083)], "bl_biala", 20, 1)
    K.tube(g, [o + V(.01, .06, 0), o + V(.03, .15, 0), o + V(.055, .175, 0)], .0045, "bl_czerwona", 8, 4); top = o + V(-.025, .19, .01); K.tube(g, [o + V(-.01, .07, 0), top], .0022, "drewno_jasne", 6, 1); K.lathe(g, top - V(0, .022, 0), [(.052, 0), (.030, .016), (0, .024)], "bl_roz", 16, 1)
    g.boxes.append(("Prezesobot", x - .17, x + .17, y, y + 1.5, z - .17, z + .17)); return f


def standee(g, f, h=1.55):
    """Stopka i zastrzał kartonowego inwestora (sam obrazek dokleja dom)."""
    F.rb(f, -.30, .30, 0, .014, -.20, .16, "@karton", .004); g.soft_hexa([[[f.P(u, v, d) for d in ((-.028, -.018) if v else (-.185, -.170))] for v in (.014, h * .62)] for u in (-.05, .05)], "@karton", b=.003); F.rb(f, -.20, .20, .012, .15, -.004, .002, "@karton", .002)


def cereal_bar(g, f):
    """CEREAL BAR: trzy szklane tuby: płatki, cukierki i zszywki (błonnik)."""
    F.rb(f, -.42, .42, 0, .035, 0, .26, "@drewno_jasne", .012); F.rb(f, -.42, .42, .30, .72, 0, .03, "@bl_roz", .012); r = random.Random(6)
    for e in (-.32, .32):
        K.tube(g, [f.P(e, -.20, .012), f.P(e, -.04, .06), f.P(e, -.002, .20)], .011, "bl_czarna", 9, 4)
    for i, c in enumerate(("tk_musztarda", "bl_roz", "stal")):
        o = f.P(-.27 + i * .27, .34, .135); K.lathe(g, o, [(.078, 0), (.080, .33)], "sloik", 24, 1, (0, 1, 0), False); K.lathe(g, o + V(0, .33, 0), [(.086, 0), (.088, .012), (.080, .034), (.03, .046), (.018, .060), (0, .064)], "bl_czarna", 24, 3)
        K.lathe(g, o - V(0, .085, 0), [(.018, 0), (.022, .02), (.050, .05), (.084, .078), (.086, .090), (.080, .092)], "bl_biala", 24, 2); K.lathe(g, o - V(0, .060, 0) + f.n * .045, [(.020, 0), (.022, .026), (.010, .030), (0, .030)], "bl_czerwona", 14, 2, f.n)
        F.rb(f, -.27 + i * .27 - .014, -.27 + i * .27 + .014, .27, .345, .0, .06, "@chrom", .004); top = (.26, .17, .22)[i]
        K.lathe(g, o + V(0, .004, 0), [(0, 0), (.070, 0), (.072, top - .02), (.05, top), (0, top + .012)], c, 20, 1)
        for _ in range(46):
            t, q = r.uniform(0, TAU), r.random(); p = o + V(.066 * math.cos(t), .02 + q * (top - .02), .066 * math.sin(t)) if q < .85 else o + V(.05 * math.cos(t), top, .05 * math.sin(t))
            if i == 0:
                d = K.unit(V(math.cos(t), r.uniform(-.4, .4), math.sin(t))); u = K.unit(np.cross(d, (0, 1, .1))); w = np.cross(d, u); K.tube(g, [p + (u * math.cos(TAU * j / 7) + w * math.sin(TAU * j / 7)) * .010 for j in range(8)], .0042, "tk_pomarancz" if r.random() < .5 else "tk_musztarda", 5, 1, None, False)
            elif i == 1:
                g.ball(*p, .010, .010, .010, r.choice(("bl_czerwona", "zolty", "bl_niebieska", "bl_mieta", "bl_biala")), 8, 6)
            else:
                b = r.uniform(0, TAU); d = V(math.cos(b), r.uniform(-.5, .5), math.sin(b)); K.tube(g, [p - d * .011 - V(0, .010, 0), p - d * .011, p + d * .011, p + d * .011 - V(0, .010, 0)], .0017, "chrom", 5, 1)
    K.lathe(g, f.P(-.27, .037, .145), [(0, 0), (.030, 0), (.034, .006), (.064, .044), (.066, .052), (.060, .050), (.034, .014), (0, .012)], "bl_blekit", 24, 3); K.lathe(g, f.P(.0, .037, .15), [(0, 0), (.030, 0), (.034, .006), (.064, .044), (.066, .052), (.060, .050), (.034, .014), (0, .012)], "bl_mieta", 24, 3)


def surfboard(g, f, slot="bl_mieta", h=2.02, w=.25):
    """Deska oparta o ścianę: pamiątka z Bali, z metką."""
    lean = lambda v: .36 - .30 * v / h; out = lambda t: w * max(.015, math.sin(math.pi * min(1, max(0, t)) ** .82)) ** .62; n = 28; R = []
    for i in range(37):
        t = i / 36; v = .02 + h * t; b = out(t); th = .030 * max(.10, math.sin(math.pi * (.06 + .88 * t))) ** .5; R.append([f.P(b * math.cos(TAU * j / n), v, lean(v) + .05 * (2 * t - 1) ** 2 + th * math.sin(TAU * j / n)) for j in range(n)])
    pas = lambda i, j: "bl_roz" if 9 <= i < 12 or 24 <= i < 27 else "zolty" if i in (12, 23) else slot
    K.skin(g, R, pas, True, None, True)
    K.tube(g, [f.P(0, .02 + h * t, lean(.02 + h * t) + .05 * (2 * t - 1) ** 2 + .030) for t in np.linspace(.03, .97, 16)], .0045, "drewno_mahon", 6, 2)
    for i in range(7):                                                      # kwiat hibiskusa
        v = 1.36; c = f.P(0, v, lean(v) + .038)
        if i < 5:
            e = TAU * i / 5 + .3; g.ball(*(c + f.u * .050 * math.cos(e) + V(0, .050 * math.sin(e), -0)), .036, .036, .008, "bl_czerwona", 12, 7)
    g.ball(*f.P(0, 1.36, lean(1.36) + .044), .016, .016, .012, "zolty", 10, 7); v = 1.70; K.tube(g, [f.P(.10, v, lean(v) + .03), f.P(.14, v - .07, lean(v) + .05)], .0018, "sznur", 5, 2); F.rb(f, .115, .175, v - .165, v - .070, lean(v) + .046, lean(v) + .050, "@papier", .001)


def trophy(g, x, z, y):
    """Złoty zszywacz pod kloszem na postumencie (klosz dokleja dom)."""
    K.lathe(g, V(x, y, z), [(0, 0), (.20, 0), (.205, .012), (.19, .05), (.155, .075), (.150, .12), (.150, .74), (.158, .78), (.19, .81), (.205, .845), (.205, .875), (.19, .885), (0, .885)], "bl_biala", 36, 2); K.lathe(g, V(x, y + .885, z), [(0, 0), (.165, 0), (.168, .010), (.160, .022), (0, .024)], "tk_fiolet", 32, 2)
    stapler(g, (x, y + .908, z), 32, .26, "zloto", 14, 18); g.boxes.append(("Postument", x - .19, x + .19, y, y + 1.25, z - .19, z + .19))
    return V(x, y + .905, z)


def crime_tape(g, x, z, y, r=.42):
    """Miejsce zbrodni: słupki z taśmy byłyby za drogie, więc taśma leży, a przy niej tabliczki 1-3."""
    P = [(x + r * 1.05 * math.cos(TAU * i / 5 + .4) * (1 + .08 * (i % 2)), z + r * math.sin(TAU * i / 5 + .4)) for i in range(5)]
    for (a, b), (c, d) in zip(P, P[1:] + P[:1]):
        L = math.hypot(c - a, d - b); m = max(3, int(L / .07)); u = V((c - a) / L, 0, (d - b) / L); w = V(-u[2], 0, u[0]) * .022
        for i in range(m):
            p, q = V(a, y + .004, b) + u * L * i / m, V(a, y + .004, b) + u * L * (i + 1) / m; s = u * .018; g.poly([p - w, q - w, q + w + s, p + w + s], "@zolty" if i % 2 else "@bl_czarna", V(0, 1, 0))
    for i, (a, b) in enumerate(((P[0][0] - .05, P[0][1] - .10), (P[2][0] + .10, P[2][1] + .06), (P[3][0] + .16, P[3][1] + .03))):
        t = (.4, -.5, .2)[i]; u, w = V(math.cos(t), 0, -math.sin(t)), V(math.sin(t), 0, math.cos(t)); o = V(a, y, b)
        for s in (-1, 1):
            g.soft_hexa([[[o + u * e * .038 + V(0, v, 0) + w * (s * (.030 if v == 0 else .003) + q * .003) for q in (0, 1)] for v in (0, .085)] for e in (-1, 1)], "@zolty", b=.002)
        ff = Facade(g, o + V(0, .012, 0) + w * .029, K.unit(w + V(0, .32, 0)), 1, 0, 1, "@czarny")
        for k in range(i + 1):
            F.rb(ff, -.008 * i + .016 * k - .003, -.008 * i + .016 * k + .003, .014, .050, 0, .003, "@czarny", .0005)
