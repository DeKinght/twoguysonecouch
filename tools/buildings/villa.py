"""Klocki willi influencerki (missions.willa): rośliny na taras, mleczne jacuzzi, trampolina z jury flamingów, odrzutowiec z dykty, farma botów, brunch z kleju."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from club import boxer, glass
from micro import hexa
from stapl import body, frame

TAU = math.tau


# --- rośliny -------------------------------------------------------------------------------------------------

def leaf(g, p, d, l, w, slot, droop=.3, side=None):
    K.strand(g, p, d, l, w, slot, droop, side, 3, .22)


def pot(g, x, z, y, r=.24, h=.38, slot="bl_biala", band="zloto"):
    """Donica: obła, z rantem i złotą obręczą; zwraca wysokość ziemi."""
    K.lathe(g, V(x, y, z), [(0, 0), (r * .62, 0), (r * .70, .015), (r * .92, h * .45), (r, h * .90), (r * 1.07, h * .92), (r * 1.08, h), (r * .95, h), (r * .92, h * .90), (0, h * .89)], slot, 34, 3)
    if band:
        K.lathe(g, V(x, y, z), [(r * .80, h * .22), (r * .845, h * .235), (r * .885, h * .33), (r * .862, h * .345)], band, 34, 1)
    K.lathe(g, V(x, y + h * .88, z), [(r * .93, 0), (r * .5, .018), (0, .022)], "czekolada", 24, 2); rr = random.Random(int(x * 91 + z * 7))
    for i in range(16):
        a, q = rr.uniform(0, TAU), r * .82 * math.sqrt(rr.random()); g.ball(x + q * math.cos(a), y + h * .89 + .016, z + q * math.sin(a), .022, .013, .018, rr.choice(("bl_biala", "kamien", "tk_krem")), 7, 5)
    g.boxes.append(("Donica", x - r * .8, x + r * .8, y, y + h, z - r * .8, z + r * .8)); return y + h * .90


def trough(g, x0, x1, z0, z1, y, h=.40, slot="bl_biala"):
    """Długa skrzynia na rośliny na złotych nóżkach; zwraca wysokość ziemi."""
    hexa(g, x0, x1, y + .04, y + h - .03, z0, z1, "@" + slot, .022); w = .035
    for a, b, c, d in ((x0 - .012, x1 + .012, z0 - .012, z0 + w), (x0 - .012, x1 + .012, z1 - w, z1 + .012), (x0 - .012, x0 + w, z0, z1), (x1 - w, x1 + .012, z0, z1)):
        hexa(g, a, b, y + h - .05, y + h, c, d, "@" + slot, .012)
    for x in (x0 + .09, x1 - .09):
        for z in (z0 + .06, z1 - .06):
            K.lathe(g, V(x, y, z), [(0, 0), (.022, 0), (.030, .05), (0, .05)], "zloto", 12, 1)
    r = random.Random(int(abs(x0 * 31 + z0 * 17))); K.pile(g, x0 + w, x1 - w, z0 + w, z1 - w, lambda u, v: y + h - .045 + .030 * math.sin(u * 19) * math.sin(v * 3.1), "czekolada", 16, 4)
    for i in range(int((x1 - x0) * (z1 - z0) * 34)):
        g.ball(r.uniform(x0 + .06, x1 - .06), y + h - .020, r.uniform(z0 + .06, z1 - .06), .022, .012, .017, r.choice(("bl_biala", "kamien", "tk_krem")), 7, 5)
    g.boxes.append(("Skrzynia", x0, x1, y, y + h, z0, z1)); return y + h - .03


def frond(g, o, a, l, lift, slot="tk_zielen", n=13, wide=.20, sag=1.0):
    """Liść palmy: łukowata oś i dwa rzędy listków; a = kierunek w poziomie."""
    D = V(math.cos(a), 0, math.sin(a)); side = V(-D[2], 0, D[0]); P = [o + D * (l * t) * .92 + V(0, l * (lift * t - sag * (.55 + lift * .55) * t * t), 0) for t in (k / 6 for k in range(7))]; K.tube(g, P, [.013, .012, .010, .008, .006, .005, .003], "tk_oliwka", 6, 3); C = K.cat(P, 6)
    for k in range(n):
        t = .16 + .82 * k / (n - 1); i = min(int(t * (len(C) - 1)), len(C) - 2); p = C[i]; f = K.unit(C[i + 1] - C[i]); w = wide * (math.sin(math.pi * min(1, t * .85 + .12)) ** .7)
        for s in (-1, 1):
            leaf(g, p, side * s + f * (.55 + .6 * t) + V(0, .28, 0), w * (l / .8) ** .5, .015 + .010 * (1 - t), slot, .55, np.cross(side * s, V(0, 1, 0)))
    leaf(g, C[-1], K.unit(C[-1] - C[-3]), .14, .013, slot, .3)


def areca(g, x, z, y, h=1.15, seed=1, n=9, slot="tk_zielen"):
    """Areka: pęk łodyg z pióropuszami."""
    r = random.Random(seed)
    for i in range(n):
        a = TAU * i / n + r.uniform(-.25, .25); q = .05 + .05 * r.random(); lift = r.uniform(.75, 1.25); s = h * r.uniform(.30, .48); b = V(x + q * math.cos(a), y - .02, z + q * math.sin(a)); t = b + V(.05 * math.cos(a), s, .05 * math.sin(a)); K.tube(g, [b, (b + t) / 2 + V(.01, 0, .01), t], [.016, .013, .011], "tk_oliwka", 8, 3); frond(g, t, a, h * r.uniform(.55, .72), lift, slot if i % 4 else "tk_oliwka", 12, .19)


def tall_palm(g, x, z, y, h=2.35, seed=1):
    """Palma jak z pocztówki: pień w pierścieniach owinięty lampkami, korona, trzy kokosy i okulary przeciwsłoneczne."""
    r = random.Random(seed); a = r.uniform(0, TAU); L = V(math.cos(a), 0, math.sin(a)) * .16; P = [V(x, y - .03, z), V(x, y + h * .35, z) + L * .2, V(x, y + h * .7, z) + L * .6, V(x, y + h, z) + L]; K.tube(g, P, [.085, .066, .056, .062], "drewno_jasne", 16, 12, lambda i: 1 + .10 * (i % 3 == 0)); C = K.cat(P, 14); top = P[-1]
    for i in range(38):                                                    # lampki po spirali
        t = i / 37; p = C[min(int(t * .94 * (len(C) - 1)), len(C) - 1)]; q = i * .95; g.ball(*(p + V(math.cos(q), 0, math.sin(q)) * .078), .013, .013, .013, "swiatlo", 8, 6)
    for i in range(11):
        frond(g, top + V(0, .02, 0), TAU * i / 11 + r.uniform(-.15, .15), r.uniform(.78, .98), (1.0, .55, .25)[i % 3] + r.uniform(-.1, .1), "tk_zielen" if i % 3 else "tk_oliwka", 13, .23, 1.25)
    for i in range(3):
        q = a + i * 2.1 + .6; g.ball(*(top + V(.085 * math.cos(q), -.07, .085 * math.sin(q))), .058, .066, .058, "tk_braz", 16, 11)


def pampas(g, x, z, y, h=1.0, seed=1, slot="tk_krem", n=6):
    """Trawa pampasowa: kępa wąskich liści i puszyste kity."""
    r = random.Random(seed)
    for i in range(26):
        a = r.uniform(0, TAU); D = V(math.cos(a), r.uniform(1.0, 2.6), math.sin(a)); K.strand(g, V(x + .04 * math.cos(a), y - .01, z + .04 * math.sin(a)), D, h * r.uniform(.45, .72), .011, "tk_zielen" if i % 3 else "tk_oliwka", r.uniform(.35, .75), None, 3, .3)
    for i in range(n):
        a = TAU * i / n + r.uniform(-.4, .4); q = r.uniform(.10, .24); k = h * r.uniform(.82, 1.05); b = V(x, y, z); m = b + V(q * .4 * math.cos(a), k * .55, q * .4 * math.sin(a)); t = b + V(q * math.cos(a), k * .80, q * math.sin(a)); e = b + V(q * 1.9 * math.cos(a), k * 1.05, q * 1.9 * math.sin(a)); K.tube(g, [b, m, t], .006, "tk_musztarda", 6, 3)
        U = K.unit(e - t); K.tube(g, [t - U * .03, t + (e - t) * .25, t + (e - t) * .6, e], [.010, .042, .038, .006], slot, 10, 4, lambda j: 1 + .12 * math.sin(j * 2.3))
        for j in range(18):
            u = j / 18; p = t + (e - t) * u; b2 = r.uniform(0, TAU); K.strand(g, p, U * 1.3 + V(math.cos(b2), .1, math.sin(b2)), .085 * (1 - u * .5), .017, slot, .5, None, 3, .5)


def lavender(g, x0, x1, z, y, seed=1, slot="tk_lila"):
    r = random.Random(seed); n = max(1, int((x1 - x0) / .115))
    for i in range(n):
        x = x0 + (x1 - x0) * (i + .5) / n + r.uniform(-.02, .02); zz = z + r.uniform(-.05, .05)
        for j in range(7):
            a = r.uniform(0, TAU); D = V(math.cos(a) * .45, 1.6, math.sin(a) * .45); l = r.uniform(.16, .28); b = V(x + .03 * math.cos(a), y - .01, zz + .03 * math.sin(a)); e = b + K.unit(D) * l; K.strand(g, b, D, l * 1.05, .007, "tk_oliwka", .02, None, 3, .9); K.lathe(g, e, [(.005, 0), (.016, .018), (.014, .055), (0, .092)], slot, 5, 1, K.unit(D))


def agave(g, x, z, y, r_=.30, seed=1, slot="bl_mieta"):
    r = random.Random(seed)
    for k, (n, l, up) in enumerate(((9, 1.0, .45), (8, .85, 1.0), (6, .62, 2.2), (3, .42, 5))):
        for i in range(n):
            a = TAU * (i + .5 * (k % 2)) / n + r.uniform(-.08, .08); D = V(math.cos(a), up, math.sin(a)); K.feather(g, V(x + .025 * math.cos(a), y, z + .025 * math.sin(a)), D, V(0, 1, 0) - K.unit(D) * .3, r_ * l, r_ * .165 * (1 - .12 * k), slot, -.10, 6)


def clump(g, c, rx, ry, rz, n=70, seed=1, slots=("tk_zielen", "tk_zielen", "tk_oliwka"), l=.075, bloom=None, share=.2):
    """Strzyżona kępa: bryła obrośnięta listkami, opcjonalnie z kwiatkami."""
    r = random.Random(seed); g.ball(*c, rx * .92, ry * .92, rz * .92, slots[0], 18, 12)
    for k in range(n):
        h = 1 - 2 * (k + .5) / n; q = math.sqrt(1 - h * h); t = k * 2.39996; N = V(q * math.cos(t), h, q * math.sin(t)); p = V(c[0] + rx * .90 * N[0], c[1] + ry * .90 * N[1], c[2] + rz * .90 * N[2]); a = K.unit(np.cross(N, (.3, 1, .2))); b = np.cross(N, a); s = r.uniform(0, TAU)
        if bloom and r.random() < share:
            blossom(g, p + N * .02, N, r.uniform(.026, .036), r.choice(bloom)); continue
        for j in range(2):
            u = s + j * math.pi; leaf(g, p, N * .75 + a * math.cos(u) + b * math.sin(u), l * r.uniform(.8, 1.2), l * .30, r.choice(slots), .15)


def blossom(g, p, n, r, slot, eye="zolty"):
    n = K.unit(n); a = K.unit(np.cross(n, (.31, 1, .17))); b = np.cross(n, a)
    for i in range(5):
        t = TAU * i / 5; D = a * math.cos(t) + b * math.sin(t); K.strand(g, p, D + n * .55, r * 1.25, r * .62, slot, -.05, np.cross(D, n), 3, .25)
    g.ball(*(p + n * r * .25), r * .26, r * .26, r * .26, eye, 5, 4)


def bracts(g, p, D, q, slot, spin):
    a = K.unit(np.cross(D, (.3, 1, .2))); b = np.cross(D, a)
    for j in range(3):
        t = spin + TAU * j / 3; K.strand(g, p, D * .7 + a * math.cos(t) + b * math.sin(t), q, q * .50, slot, .05, None, 3, .22)


def bougainvillea(g, path, clouds=8, seed=1, slots=("bl_roz", "bl_roz", "tk_roz"), size=.22, start=.12, hang=.5):
    """Bugenwilla: zdrewniały pęd po ścieżce, na nim chmury różowych kwiatów, z nich zwisające gałązki."""
    r = random.Random(seed); K.tube(g, path, [.028] * (len(path) - 1) + [.012], "tk_braz", 9, 4, lambda i: 1 + .08 * math.sin(i * 2.1)); C = K.cat(path, 8)
    for k in range(clouds):
        t = start + (1 - start) * (k + .5) / clouds; c = C[min(int(t * len(C)), len(C) - 1)] + V(r.gauss(0, .03), r.gauss(0, .03), r.gauss(0, .03)); q = size * r.uniform(.80, 1.20); rx, ry, rz = q * r.uniform(1.0, 1.35), q * .72, q * r.uniform(1.0, 1.35); g.ball(*c, rx * .40, ry * .40, rz * .40, "tk_zielen", 10, 7); n = int(64 * (q / .22) ** 1.5)
        for m in range(n):
            h = 1 - 2 * (m + .5) / n; w = math.sqrt(1 - h * h); u = m * 2.39996 + k; N = V(w * math.cos(u), h, w * math.sin(u)); p = c + N * V(rx, ry, rz) * r.uniform(.70, .98)
            if m % 5 > 1:                                              # liście wypełniają środek, kwiaty siedzą na wierzchu
                T_ = K.unit(np.cross(N, (r.uniform(-1, 1), 1, r.uniform(-1, 1)))); leaf(g, c + N * V(rx, ry, rz) * r.uniform(.38, .66) - T_ * .05, T_ + N * r.uniform(.3, .9), r.uniform(.13, .19), .050, "tk_zielen" if m % 3 else "tk_oliwka", .25)
            else:
                bracts(g, p, K.unit(N + V(0, .15, 0)), r.uniform(.080, .108), r.choice(slots), r.uniform(0, TAU))
        if r.random() < hang:
            a = r.uniform(0, TAU); o = c + V(rx * .5 * math.cos(a), -ry * .4, rz * .5 * math.sin(a)); l = r.uniform(.25, .50); P = [o, o + V(.05 * math.cos(a), -l * .45, .05 * math.sin(a)), o + V(.03 * math.cos(a), -l, .03 * math.sin(a))]; K.tube(g, P, .006, "tk_oliwka", 5, 3); H = K.cat(P, 6)
            for m in range(9):
                p = H[min(int((m + 1) / 9 * len(H)), len(H) - 1)]; D = K.unit(V(r.uniform(-1, 1), r.uniform(-.3, .5), r.uniform(-1, 1))); bracts(g, p + D * .02, D, .058, r.choice(slots), r.uniform(0, TAU)) if m % 3 else leaf(g, p, D, .09, .024, "tk_zielen", .3)


def green_wall(g, f, w, h, seed=1):
    """Ogród pionowy w drewnianej ramie: paprocie, trzykrotki, kwiatki."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .04, "@tk_oliwka", .008); r = random.Random(seed)
    for a, b, c, d in ((-w / 2 - .05, w / 2 + .05, h, h + .05), (-w / 2 - .05, w / 2 + .05, -.05, 0), (-w / 2 - .05, -w / 2, -.05, h + .05), (w / 2, w / 2 + .05, -.05, h + .05)):
        F.rb(f, a, b, c, d, 0, .075, "@drewno_jasne", .012)
    nx, ny = int(w / .15), int(h / .15)
    for i in range(nx):
        for j in range(ny):
            u, v = -w / 2 + w * (i + .5) / nx + r.uniform(-.03, .03), h * (j + .5) / ny + r.uniform(-.03, .03); z = math.sin(u * 5 + v * 3.1); sl = "tk_zielen" if z > .1 else "tk_oliwka" if z > -.5 else "bl_mieta"; n = 6
            for k in range(n):
                a = TAU * k / n + r.uniform(-.3, .3); l = r.uniform(.10, .17); leaf(g, f.P(u, v, .035), f.u * math.cos(a) + V(0, math.sin(a) * .8 + .1, 0) + f.n * 1.0, l, l * .20, sl, .65)
            if r.random() < .22:
                blossom(g, f.P(u, v, .13), f.n + V(0, .3, 0), r.uniform(.030, .042), r.choice(("bl_biala", "bl_roz", "tk_lila")))


def flamingo_bush(g, x, z, y, yaw=0.0, k=1.0):
    """Żywopłot przystrzyżony w flaminga, na dwóch drutach."""
    P = frame((x, y, z), yaw, k); pink = ("bl_roz", "bl_roz", "tk_roz")
    for s in (-1, 1):
        K.tube(g, [P(-.04, 0, s * .07), P(-.02, .34, s * .075), P(-.05, .72, s * .06)], .013, "bl_czarna", 8, 3)
    clump(g, P(-.08, .84, 0), .31 * k, .20 * k, .19 * k, 90, 3, pink, .070 * k); clump(g, P(-.38, .90, 0), .13 * k, .10 * k, .10 * k, 30, 4, pink, .085 * k)
    for i, (a, b, r) in enumerate(((.17, .97, .115), (.25, 1.12, .095), (.24, 1.27, .085), (.15, 1.38, .080), (.12, 1.51, .078), (.20, 1.61, .092))):
        clump(g, P(a, b, 0), r * k, r * k, r * .9 * k, 26, 10 + i, pink, .055 * k)
    K.tube(g, [P(.26, 1.62, 0), P(.36, 1.60, 0), P(.41, 1.52, 0)], [.038 * k, .032 * k, .008 * k], "bl_czarna", 10, 4)
    for s in (-1, 1):
        g.ball(*P(.235, 1.645, s * .080), .022 * k, .022 * k, .014 * k, "bl_biala", 10, 7); g.ball(*P(.240, 1.645, s * .092), .010 * k, .010 * k, .008 * k, "czarny", 8, 6)


# --- taras ---------------------------------------------------------------------------------------------------

def pergola(g, x0, x1, z0, z1, y, h=2.30):
    """Pergola: słupy, belki, listwy i sznur lampek; bugenwillę dokłada dom."""
    for x in (x0, x1):
        for z in (z0, z1):
            hexa(g, x - .05, x + .05, y, y + h, z - .05, z + .05, "@drewno_jasne", .012); hexa(g, x - .075, x + .075, y, y + .07, z - .075, z + .075, "@bl_czarna", .008); g.boxes.append(("Slup", x - .05, x + .05, y, y + h, z - .05, z + .05))
    for z in (z0, z1):
        hexa(g, x0 - .22, x1 + .22, y + h, y + h + .13, z - .035, z + .035, "@drewno_jasne", .012)
    n = 9
    for i in range(n):
        x = x0 - .10 + (x1 - x0 + .20) * i / (n - 1); hexa(g, x - .020, x + .020, y + h + .12, y + h + .19, z0 - .25, z1 + .25, "@drewno_jasne", .008)
    for z in (z0 + .10, z1 - .10):
        P = [V(x0 + (x1 - x0) * t, y + h - .04 - .16 * math.sin(math.pi * t), z) for t in (k / 10 for k in range(11))]; K.tube(g, P, .005, "bl_czarna", 5, 2)
        for p in P[1:-1]:
            K.lathe(g, p, [(.010, 0), (.010, -.02), (.024, -.045), (.022, -.070), (0, -.085)], "swiatlo", 10, 2)


def jacuzzi(g, x, z, y, r=.92):
    """Mleczne jacuzzi: klepkowa obudowa, złota obręcz, dysze, dwa stopnie, łyżka wielkości wiosła."""
    n = 52; H = .72
    K.lathe(g, V(x, y, z), [(0, .0), (r - .04, 0), (r - .02, .03), (r - .02, H - .10), (r + .04, H - .08), (r + .06, H - .03), (r + .02, H), (r - .10, H), (r - .15, H - .05), (r - .16, H - .20), (r - .18, .30), (0, .28)], "bl_biala", n, 2)
    for i in range(n):
        a = TAU * (i + .5) / n; P = lambda u, v, d, a=a: V(x + (r - .015 + d) * math.cos(a) - u * math.sin(a), y + v, z + (r - .015 + d) * math.sin(a) + u * math.cos(a)); g.soft_hexa([[[P(u, v, d) for d in (-.01, .022)] for v in (.03, H - .10)] for u in (-.048, .048)], "@drewno_jasne", b=.008)
    for v in (.13, H - .19):
        K.tube(g, [V(x + (r + .014) * math.cos(TAU * j / 40), y + v, z + (r + .014) * math.sin(TAU * j / 40)) for j in range(42)], .013, "zloto", 8, 1, None, False)
    K.lathe(g, V(x, y + H - .13, z), [(r - .13, 0), (r * .5, .006), (0, .010)], "tk_biel", 44, 2)
    for i in range(3):                                                     # poduszki pod głowę
        a = TAU * i / 3 + .5; c = V(x + (r - .06) * math.cos(a), y + H + .01, z + (r - .06) * math.sin(a)); T = V(-math.sin(a), 0, math.cos(a)); K.tube(g, [c - T * .15, c - T * .07 + V(0, .02, 0), c + T * .07 + V(0, .02, 0), c + T * .15], [.035, .052, .052, .035], "bl_roz", 14, 4)
    g.boxes.append(("Jacuzzi", x - r * .74, x + r * .74, y, y + H, z - r * .74, z + r * .74)); g.boxes += [("Jacuzzi", x - r, x + r, y, y + H, z - r * .42, z + r * .42), ("Jacuzzi", x - r * .42, x + r * .42, y, y + H, z - r, z + r)]
    o, e = V(x + .10, y + H - .12, z - .30), V(x + .98, y + 1.62, z - .74); D = K.unit(e - o); K.tube(g, [o + D * .05, o + D * .35, o + D * .9, e], [.026, .020, .022, .034], "chrom", 12, 5); S_ = K.unit(np.cross(D, (0, 1, 0))); U = np.cross(S_, D)
    K.skin(g, [[o - D * .12 + D * .20 * q * math.cos(t) + S_ * .125 * q * math.sin(t) - U * .055 * (1 - q * q) for t in (TAU * j / 22 for j in range(22))] for q in (1.0, .9, .6, .3, .02)], "chrom", True, o - D * .12 + U * .3)


def cereal(g):
    """Płatki pływające w mleku: krążki, które powoli dryfują dookoła. Środek tafli w (0, 0, 0)."""
    r = random.Random(12); cols = ("bl_czerwona", "zolty", "bl_mieta", "pomarancz", "bl_roz", "bl_niebieska"); done = []
    while len(done) < 62:
        a, q, k = r.uniform(0, TAU), .74 * math.sqrt(r.random()), r.uniform(.042, .060); p = V(q * math.cos(a), 0, q * math.sin(a))
        if any(np.linalg.norm(p - o) < (k + b) * 1.45 for o, b in done):
            if r.random() < .985:
                continue
        done.append((p, k)); t1, t2 = r.uniform(-.35, .35), r.uniform(-.35, .35); K.tube(g, [p + V(k * math.cos(t), .010 + k * (t1 * math.cos(t) + t2 * math.sin(t)), k * math.sin(t)) for t in (TAU * j / 12 for j in range(14))], k * .46, r.choice(cols), 8, 1, None, False)
    for i in range(3):                                                     # truskawki "z reklamy"
        a = i * 2.2 + .4; c = V(.45 * math.cos(a), .02, .45 * math.sin(a)); K.lathe(g, c - V(0, .03, 0), [(0, 0), (.035, .02), (.058, .07), (.045, .10), (0, .11)], "bl_czerwona", 16, 3); [leaf(g, c + V(0, .075, 0), V(math.cos(t), .4, math.sin(t)), .05, .014, "tk_zielen", .3) for t in (k * TAU / 5 for k in range(5))]


def cereal_box(g, x, z, y, yaw=0.0):
    """Pudło płatków jak szafa: róg rozdarty, sypie się."""
    P = frame((x, y, z), yaw); S = boxer(g, P); S(-.34, .34, 0, .98, -.12, .12, "bl_czerwona", .018); S(-.345, .345, .90, .985, -.125, .125, "zolty", .010); S(-.30, .02, .98, 1.10, -.115, -.095, "bl_czerwona", .004); g.boxes.append(("Platki", x - .30, x + .30, y, y + .98, z - .14, z + .14)); r = random.Random(3)
    for i in range(14):
        p = P(r.uniform(-.42, .40), .022, r.uniform(.16, .42)); K.tube(g, [p + V(.040 * math.cos(t), .004 * math.sin(t * 2), .040 * math.sin(t)) for t in (TAU * j / 12 for j in range(14))], .018, r.choice(("bl_mieta", "zolty", "bl_roz", "bl_niebieska")), 8, 1, None, False)


def board_stand(g, P):
    """Stojak trampoliny: płyta, chromowane pałąki, wałek. Oś deski +X."""
    S = boxer(g, P); S(-.10, 1.10, 0, .055, -.30, .30, "bl_biala", .014); S(-.10, 1.10, .050, .062, -.24, .24, "guma", .004)
    for s in (-1, 1):
        K.tube(g, [P(.94, .05, s * .33), P(.94, .62, s * .33), P(.86, .72, s * .33), P(.30, .72, s * .33), P(.10, .60, s * .33), P(.06, .05, s * .33)], .019, "chrom", 12, 5); K.tube(g, [P(.34, .40, s * .33), P(.94, .40, s * .33)], .012, "chrom", 9, 1)
    K.tube(g, [P(.95, .085, -.30), P(.95, .085, .30)], .030, "bl_niebieska", 14, 1)


def board(g):
    """Deska trampoliny: zamocowany koniec w (0, 0, 0), wystaje w +X na 2,45 m."""
    L, w = 2.45, .24; n = 14
    K.skin(g, [[V(L * i / n, y, z) for y, z in ((.026, -w), (.026, w), (-.012, w + .004), (-.020, w - .02), (-.020, -w + .02), (-.012, -w - .004))] for i in range(n + 1)], "bl_niebieska", True, None, True)
    for i in range(4):
        x = L - .10 - i * .15; g.soft_hexa([[[V(x - .035 + .07 * a, .0262 + .003 * b, (c - .5) * 2 * (w - .02)) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@bl_biala", b=.0012)
    g.soft_hexa([[[V(a, .0262 + .0025 * b, c) for c in (-w + .035, w - .035)] for b in (0, 1)] for a in (.10, L - .72)], "@tk_szary", b=.0012)


def judge(g, x, z, y, yaw=0.0, kind=0):
    """Flaming z jury: drutowe nogi, tabliczka na wynik, a do tego muszka, okulary albo cylinder. Przód +Z."""
    P = frame((x, y, z), yaw); K.lathe(g, P(0, 0, 0), [(0, 0), (.15, 0), (.155, .012), (.13, .028), (0, .032)], "bl_biala", 26, 2)
    for s in (-1, 1):
        K.tube(g, [P(s * .035, .02, 0), P(s * .040, .27, .015), P(s * .035, .52, -.01)], .008, "bl_czarna", 8, 3)
    body(g, lambda a, b, c: P(c, .60 + b + a * .10, -a), [(-.17, .01, .05, .04), (-.12, .01, .10, .085), (.02, .0, .115, .105), (.14, .02, .075, .070), (.25, .06, .02, .025)], "bl_roz", 22, .9, 4)
    for i in range(5):
        K.feather(g, P((i - 2) * .025, .66, -.16), P((i - 2) * .25, .55, -1) - P(0, 0, 0), V(0, 1, 0), .16, .035, "tk_roz", .2, 6)
    for s in (-1, 1):
        K.feather(g, P(s * .085, .64, .09), P(s * .12, -.10, -1) - P(0, 0, 0), P(s, .3, 0) - P(0, 0, 0), .26, .075, "tk_roz", .12, 8)
    K.tube(g, [P(0, .62, .13), P(0, .74, .24), P(0, .88, .24), P(0, .98, .15), P(0, 1.10, .13), P(0, 1.19, .18)], [.060, .046, .036, .034, .036, .050], "bl_roz", 16, 6); g.ball(*P(0, 1.205, .20), .056, .054, .064, "bl_roz", 18, 12)
    K.tube(g, [P(0, 1.20, .24), P(0, 1.185, .32), P(0, 1.13, .365)], [.034, .029, .006], "bl_biala", 12, 4); K.tube(g, [P(0, 1.172, .335), P(0, 1.13, .367), P(0, 1.115, .368)], [.026, .010, .004], "bl_czarna", 10, 3)
    for s in (-1, 1):
        g.ball(*P(s * .046, 1.222, .225), .016, .018, .014, "bl_biala", 10, 8); g.ball(*P(s * .053, 1.222, .234), .008, .009, .007, "czarny", 8, 6); K.tube(g, [P(s * .020, 1.250 + .012 * (kind == 1), .245), P(s * .052, 1.262 - .014 * (kind == 1), .235)], .006, "bl_czarna", 6, 2)
    if kind == 0:                                                          # cylinder
        K.lathe(g, P(0, 1.252, .18), [(0, 0), (.095, 0), (.098, .008), (.060, .012), (.056, .10), (.060, .125), (0, .127)], "bl_czarna", 26, 2, P(0, 1, -.12) - P(0, 0, 0)); K.lathe(g, P(0, 1.262, .18), [(.0605, .0), (.060, .022)], "bl_czerwona", 26, 1, P(0, 1, -.12) - P(0, 0, 0), False)
    elif kind == 1:                                                        # okulary
        for s in (-1, 1):
            K.tube(g, [P(s * .050 + .030 * math.cos(t), 1.222 + .028 * math.sin(t), .262 - abs(math.cos(t)) * .004) for t in (TAU * j / 16 for j in range(18))], .0065, "zloto", 7, 1, None, False); K.tube(g, [P(s * .080, 1.225, .258), P(s * .066, 1.232, .17)], .005, "zloto", 6, 1)
        K.tube(g, [P(-.020, 1.226, .264), P(.020, 1.226, .264)], .005, "zloto", 6, 1)
    else:                                                                  # perły
        for i in range(15):
            t = TAU * i / 15; g.ball(*P(.046 * math.cos(t), .955 + .012 * math.sin(t), .180 + .046 * math.sin(t)), .013, .013, .013, "bl_biala", 8, 6)
    S = boxer(g, P); S(-.15, .15, .43, .62, .215, .240, "bl_czarna", .012); S(-.135, .135, .445, .605, .238, .243, "czarny", .003); K.tube(g, [P(-.09, .62, .228), P(0, .80, .235), P(.09, .62, .228)], .004, "zloto", 6, 4); g.boxes.append(("Jury", x - .13, x + .13, y, y + 1.2, z - .13, z + .13))


# --- wnętrza -------------------------------------------------------------------------------------------------

def big_phone(g, f, w=.80, h=1.52):
    """Telefon na ścianie: obły korpus, guziki; ekran dokłada dom."""
    F.rb(f, -w / 2 - .055, w / 2 + .055, -.075, h + .085, 0, .075, "@bl_roz", .040); F.rb(f, -w / 2 - .020, w / 2 + .020, -.030, h + .045, .060, .082, "@bl_czarna", .012)
    for a, b in ((.62, .20), (.95, .10), (1.10, .10)):
        F.rb(f, w / 2 + .048, w / 2 + .072, h * a / 1.5, h * a / 1.5 + b, .020, .050, "@zloto", .008)


def jet(g, f, w=1.66, h=2.12):
    """Prywatny odrzutowiec z dykty: krzywa ściana kabiny, dwa okna, skórzany fotel, stolik z sokiem jabłkowym. Z boku widać listwy i worek z piaskiem."""
    prof = [(0, .10), (.35, .085), (.75, .08), (1.15, .095), (1.45, .15), (1.75, .28), (1.98, .50), (h, .74)]; C = K.cat([(a, b, 0) for a, b in prof], 4)[:, :2]; n = 10
    K.skin(g, [[f.P(-w / 2 + w * i / n, v, d) for i in range(n + 1)] for v, d in C], "tk_krem", False, f.P(0, 1.0, -1)); K.skin(g, [[f.P(-w / 2 + w * i / n, v, d - .022) for i in range(n + 1)] for v, d in C], "drewno_jasne", False, f.P(0, 1.0, 3))
    for s in (-1, 1):                                                      # wręgi z dykty
        P = [f.P(s * w / 2, v, d) for v, d in C]; Q = [f.P(s * w / 2, v, max(.004, d - .085)) for v, d in C]
        K.skin(g, [[p + f.u * s * .012 for p in P], [q + f.u * s * .012 for q in Q]], "drewno_jasne", False, f.P(0, 1, .2)); K.skin(g, [[p - f.u * s * .006 for p in Q], [p + f.u * s * .012 for p in Q]], "drewno_jasne", False, f.P(0, 1, 2)); K.tube(g, [p + f.u * s * .003 for p in P[::3]], .012, "zloto", 7, 2)
    F.rb(f, -w / 2, w / 2, .02, .10, .02, .12, "@drewno_jasne", .006); F.rb(f, -w / 2 + .02, w / 2 - .02, .60, .64, .08, .115, "@drewno_mahon", .008); F.rb(f, -w / 2 + .02, w / 2 - .02, 1.60, 1.625, .19, .235, "@swiatlo", .006)
    for u in (-.36, .36):                                                  # ramy okien
        K.tube(g, [f.P(u + (.155 + .02) * abs(math.cos(t)) ** .75 * math.copysign(1, math.cos(t)), 1.12 + .235 * abs(math.sin(t)) ** .75 * math.copysign(1, math.sin(t)), .112 + .02 * math.sin(t)) for t in (TAU * j / 28 for j in range(30))], .026, "bl_biala", 12, 1, None, False)
    A = lambda a, b, c: f.P(-.30 + a, b, .55 + c)                          # fotel bokiem do okna (przód +u)
    body(g, lambda a, b, c: A(a, .36 + b, c), [(-.24, 0, .06, .22), (-.18, 0, .10, .25), (.20, .01, .10, .25), (.29, -.01, .05, .22)], "sk_braz", 24, .5, 4); body(g, lambda a, b, c: A(-.24 - a * .18 + b, .42 + a, c), [(-.04, 0, .06, .21), (.06, .01, .085, .25), (.44, .0, .080, .25), (.52, .0, .055, .22)], "sk_braz", 24, .5, 4); body(g, lambda a, b, c: A(-.335 + b, .98 + a, c), [(-.08, .02, .045, .13), (0, .03, .065, .17), (.10, .02, .05, .15)], "sk_braz", 20, .6, 3)
    for s in (-1, 1):
        body(g, lambda a, b, c, s=s: A(a, .55 + b, s * .27 + c), [(-.24, 0, .03, .03), (-.18, 0, .055, .045), (.20, 0, .050, .045), (.26, -.01, .025, .03)], "sk_braz", 16, .7, 3)
    F.rb(f, -.47, -.13, .10, .27, .38, .72, "@bl_czarna", .02); F.rb(f, .20, .68, .66, .70, .20, .62, "@drewno_mahon", .012); K.tube(g, [f.P(.44, .66, .40), f.P(.44, .02, .40)], .028, "zloto", 14, 1); K.lathe(g, f.P(.44, 0, .40), [(0, 0), (.16, 0), (.16, .015), (.03, .03), (0, .03)], "zloto", 26, 1)
    glass(g, *f.P(.34, .70, .44), .12, .7, "zolty"); b = f.P(.54, .70, .36); K.lathe(g, b, [(0, 0), (.040, 0), (.044, .01), (.044, .12), (.018, .19), (.017, .235), (.021, .237), (.021, .262), (0, .264)], "tk_zielen", 20, 2); K.lathe(g, b, [(.0455, .035), (.0455, .10)], "zolty", 20, 1, (0, 1, 0), False)
    body(g, lambda a, b_, c: f.P(w / 2 - .16 + a, .20 + b_, .28 + c), [(-.13, 0, .03, .05), (-.09, 0, .07, .09), (.06, .0, .07, .09), (.13, .01, .03, .05)], "tk_musztarda", 16, .7, 3)


def bot_farm(g, f, w=.88, h=1.30, cols=6, rows=5):
    """Farma botów: stelaż z telefonami, listwy zasilające i makaron z kabli. Zwraca środki ekraników."""
    out = []; F.rb(f, -w / 2, w / 2, 0, h, 0, .03, "@bl_czarna", .010); r = random.Random(8); cw, ch = w / cols, (h - .16) / rows
    for j in range(rows):
        v = .16 + j * ch; F.rb(f, -w / 2 + .01, w / 2 - .01, v - .022, v - .006, .025, .085, "@stal", .004)
        for i in range(cols):
            u = -w / 2 + cw * (i + .5) + r.uniform(-.004, .004); F.rb(f, u - .052, u + .052, v - .004, v + .178, .036, .054, "@" + r.choice(("bl_czarna", "bl_czarna", "bl_biala", "bl_roz")), .008); out.append((u, v + .087))
            K.tube(g, [f.P(u, v, .046), f.P(u + r.uniform(-.02, .02), v - .035, .075), f.P(u + r.uniform(-.05, .05), v - .06, .060), f.P(u + r.uniform(-.08, .08), v - .03, .034)], .0035, r.choice(("bl_biala", "bl_czarna", "bl_czerwona")), 5, 3)
    F.rb(f, -w / 2 + .05, .12, .02, .075, .03, .075, "@bl_biala", .010); [g.ball(*f.P(-w / 2 + .10 + i * .075, .05, .076), .016, .016, .004, "czarny", 9, 5) for i in range(6)]; g.ball(*f.P(.09, .048, .076), .010, .010, .006, "neon", 8, 5)
    for i in range(7):
        a = r.uniform(-w / 2 + .08, w / 2 - .06); K.tube(g, [f.P(a, .13, .055), f.P(a + r.uniform(-.1, .1), .02, .10), f.P(a + r.uniform(-.2, .2), -.10 - r.random() * .10, .085), f.P(r.uniform(-.2, .1), .045, .080)], .005, r.choice(("bl_czarna", "bl_biala", "bl_czerwona")), 6, 4)
    return out


def brunch(g, x, z, y):
    """Brunch do zdjęć: tosty z farbą, wieża naleśników ociekająca klejem, cytryny z wosku, croissant z ceną."""
    def dish(cx, cz, r, sl="bl_biala"):
        K.lathe(g, V(cx, y, cz), [(0, .004), (r * .6, .0), (r * .72, .004), (r, .022), (r * .99, .028), (r * .70, .012), (0, .010)], sl, 30, 2)
    dish(x, z, .15); dish(x + .42, z - .04, .14, "bl_roz"); dish(x + .83, z + .02, .13)
    for i, (a, b, t) in enumerate(((-.045, -.02, .3), (.055, .025, -.4))):    # tosty
        P = frame((x + a, y + .012 + i * .018, z + b), math.degrees(t), 1, 5 * (1 - 2 * i)); S = boxer(g, P); S(-.062, .062, 0, .022, -.055, .055, "drewno_jasne", .010); S(-.052, .052, .020, .030, -.045, .045, "tk_zielen", .006); g.ball(*P(0, .034, 0), .034, .010, .030, "bl_biala", 16, 7); g.ball(*P(.004, .042, 0), .015, .009, .015, "zolty", 12, 7)
    c = V(x + .42, y + .012, z - .04)
    for i in range(7):
        K.lathe(g, c + V(.006 * math.sin(i * 2.1), i * .021, .006 * math.cos(i * 1.7)), [(0, 0), (.082, 0), (.090, .006), (.090, .014), (.082, .020), (0, .021)], "drewno_jasne" if i % 2 else "tk_musztarda", 26, 1)
    T = c + V(0, .148, 0); n = 24; K.skin(g, [[T + V(q * (1 + .16 * math.sin(3 * t) * (q > .05)) * math.cos(t), v - (.055 + .05 * math.sin(5 * t + 1)) * max(0, q - .080) / .016, q * (1 + .16 * math.sin(3 * t) * (q > .05)) * math.sin(t)) for t in (TAU * j / n for j in range(n))] for q, v in ((.096, .0), (.092, .010), (.075, .016), (.04, .018), (.004, .018))], "bl_biala", True, T - V(0, .1, 0)); g.ball(*(T + V(0, .030, 0)), .020, .018, .020, "bl_czerwona", 12, 9)
    F.rb(Facade(g, c + V(.075, .0, .105), V(.3, .3, 1) / 1.086, 1, 0, 1, "@bl_biala"), -.030, .030, 0, .085, 0, .030, "@bl_biala", .006)          # tubka kleju stoi obok: nikt jej nie schował
    P = lambda t: V(x + .83 + .062 * math.cos(t), y + .036, z + .02 + .062 * math.sin(t)); K.tube(g, [P(t) for t in (.3 + 4.0 * k / 8 for k in range(9))], [.010, .022, .030, .036, .038, .036, .030, .022, .010], "tk_musztarda", 14, 3, lambda i: 1 + .12 * (i % 3 == 0))
    o = V(x + .62, y, z + .20); K.lathe(g, o, [(0, 0), (.06, 0), (.10, .035), (.125, .075), (.118, .078), (.09, .04), (0, .015)], "bl_mieta", 28, 2)
    for i in range(6):
        a = i * 1.05; q = .055 if i < 5 else 0; K.lathe(g, o + V(q * math.cos(a), .045 + .035 * (i == 5), q * math.sin(a)), [(0, -.045), (.012, -.038), (.030, -.010), (.030, .012), (.010, .040), (0, .045)], "zolty", 14, 2, V(math.cos(a * 1.7), .3, math.sin(a * 1.7)))
    glass(g, x + .22, y, z + .16, .12, .8, "tk_biel"); glass(g, x + 1.02, y, z - .06, .12, .7, "pomarancz")


def closet_island(g, x0, x1, z0, z1, y, h=.92):
    """Wyspa w garderobie: szuflady ze złotymi gałkami, szklany blat, pod nim zegarki, na nim torebki i kapelusz z metką."""
    hexa(g, x0 + .03, x1 - .03, y, y + .07, z0 + .03, z1 - .03, "@zloto", .006); hexa(g, x0, x1, y + .06, y + h - .10, z0, z1, "@bl_biala", .018)
    for s, z in ((-1, z0), (1, z1)):
        f = Facade(g, V((x0 + x1) / 2, y, z), V(0, 0, s), 1, 0, 1, "@bl_biala"); w = (x1 - x0) / 2
        for i in range(3):
            for j in range(3):
                a = -w + .03 + i * (2 * w - .06) / 3; b = .10 + j * .235; F.rb(f, a + .012, a + (2 * w - .06) / 3 - .012, b, b + .215, -.002, .016, "@tk_pudr", .010); g.ball(*f.P(a + (w - .03) / 3, b + .108, .028), .016, .016, .014, "zloto", 12, 8)
    hexa(g, x0 + .02, x1 - .02, y + h - .11, y + h - .085, z0 + .02, z1 - .02, "@tk_fiolet", .004)
    for a, b, c, d in ((x0 - .01, x1 + .01, z0 - .01, z0 + .03), (x0 - .01, x1 + .01, z1 - .03, z1 + .01), (x0 - .01, x0 + .03, z0, z1), (x1 - .03, x1 + .01, z0, z1)):
        hexa(g, a, b, y + h - .11, y + h, c, d, "@zloto", .008)
    for i in range(5):                                                     # zegarki: wszystkie pokazują inną godzinę
        c = V(x0 + .16 + i * .15, y + h - .080, z0 + .20); K.lathe(g, c, [(0, 0), (.030, 0), (.034, .006), (.030, .014), (0, .014)], ("zloto", "chrom", "zloto", "bl_roz", "zloto")[i], 22, 1); K.lathe(g, c + V(0, .0145, 0), [(.026, 0), (0, .0005)], "bl_biala", 18, 1); [hexa(g, c[0] - .012, c[0] + .012, c[1], c[1] + .006, *sorted((c[2] + s * .030, c[2] + s * .090)), "@" + ("sk_braz", "chrom", "sk_czarna", "bl_roz", "zloto")[i], .003) for s in (-1, 1)]; a = i * 1.9; K.tube(g, [c + V(0, .016, 0), c + V(.018 * math.cos(a), .016, .018 * math.sin(a))], .0018, "czarny", 5, 1)
    T = y + h + .008
    for i, (x, z, sl, k, yaw) in enumerate(((x0 + .26, z1 - .22, "bl_roz", 1.0, 12), (x0 + .60, z1 - .20, "bl_czarna", .82, -14))):
        P = frame((x, T, z), yaw, k); body(g, lambda a, b, c: P(c, a, b), [(0, 0, .045, .125), (.02, 0, .062, .138), (.14, 0, .050, .120), (.185, 0, .022, .100)], sl, 24, .5, 4); g.soft_hexa([[[P(a * (.118 - .012 * b), .185 - .115 * b, .040 + .022 * b + .008 * c) for c in (0, 1)] for b in (0, 1)] for a in (-1, 1)], "@" + sl, b=.006); g.ball(*P(0, .078, .074), .016, .012, .008, "zloto", 12, 8); K.tube(g, [P(-.08, .17, 0), P(-.07, .28, 0), P(0, .32, 0), P(.07, .28, 0), P(.08, .17, 0)], .009, "zloto", 8, 5)
        g.soft_hexa([[[P(.10 + .035 * a, .10 - .055 * b, .070 + .002 * c) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@bl_biala", b=.0008); K.tube(g, [P(.115, .098, .071), P(.09, .19, .03)], .0015, "bl_czerwona", 4, 1)
    o = V(x1 - .30, T, (z0 + z1) / 2 + .02); K.lathe(g, o, [(0, 0), (.055, 0), (.055, .010), (.012, .02), (.012, .15), (0, .15)], "zloto", 20, 1); n = 40; K.skin(g, [[o + V(q * math.cos(t), .15 + v + (.022 * math.sin(2 * t) if q > .14 else 0), q * 1.06 * math.sin(t)) for t in (TAU * j / n for j in range(n))] for q, v in ((.235, .004), (.238, .010), (.17, .016), (.105, .022), (.100, .075), (.080, .115), (.035, .108), (.002, .106))], "tk_musztarda", True, o); K.lathe(g, o + V(0, .15, 0), [(.107, .024), (.104, .058)], "bl_czarna", 36, 1, (0, 1, 0), False)
    g.boxes.append(("WyspaGarderoba", x0, x1, y, y + h, z0, z1))


def return_pile(g, x, z, y):
    """Stos zwrotów: worki kurierskie, pudełka po butach, sukienka z metką długości paragonu."""
    r = random.Random(6)
    for i, (a, b, w, h, d, yaw, sl) in enumerate(((0, 0, .20, .15, .15, 8, "karton"), (-.03, .15, .18, .13, .14, -12, "bl_roz"), (.02, .28, .16, .11, .12, 21, "bl_biala"), (.36, 0, .15, .13, .17, -20, "karton"))):
        P = frame((x + a, y + b, z + r.uniform(-.03, .03)), yaw); S = boxer(g, P); S(-w, w, 0, h, -d, d, sl, .010); S(-w - .006, w + .006, h - .045, h + .006, -d - .006, d + .006, sl, .008); S(-.02, .02, -.0, h + .008, -d - .008, d + .008, "tasma" if sl == "karton" else "zloto", .002)
    body(g, lambda a, b, c: V(x + .36 + a, y + .20 + b, z + c), [(-.17, -.01, .02, .10), (-.10, .0, .062, .14), (.08, .01, .066, .14), (.17, -.01, .02, .10)], "bl_czarna", 18, .7, 3)
    P = [V(x + .02 + .05 * i, y + .415 - .010 * i * i, z + .06 + .035 * i) for i in range(7)]; K.skin(g, [[p + V(-.022, 0, .03), p + V(.022, .002, -.03)] for p in P], "bl_biala", False, V(x, y, z)); g.boxes.append(("Zwroty", x - .20, x + .50, y, y + .38, z - .16, z + .16))


def flower_wall(g, f, w=1.9, h=2.05, seed=5):
    """Ściana ze sztucznych róż w złotej ramie."""
    F.rb(f, -w / 2, w / 2, 0, h, 0, .030, "@tk_roz", .008); r = random.Random(seed); done = []
    for a, b, c, d in ((-w / 2 - .035, w / 2 + .035, h, h + .035), (-w / 2 - .035, w / 2 + .035, -.035, 0), (-w / 2 - .035, -w / 2, -.035, h + .035), (w / 2, w / 2 + .035, -.035, h + .035)):
        F.rb(f, a, b, c, d, 0, .055, "@zloto", .010)
    for i in range(5200):
        q = r.choice((.070, .088, .106)); u, v = r.uniform(-w / 2 + q * .7, w / 2 - q * .7), r.uniform(q * .7, h - q * .7)
        if any((u - a) ** 2 + (v - b) ** 2 < ((q + c) * .80) ** 2 for a, b, c in done):
            continue
        done.append((u, v, q))
    for u, v, q in done:
        rose(g, f.P(u, v, .030 + r.uniform(0, .025)), f.n + f.u * r.uniform(-.35, .35) + V(0, r.uniform(-.25, .35), 0), q, r.choice(("bl_roz", "bl_roz", "tk_pudr", "bl_biala", "tk_roz", "tk_lila")))
    for i in range(170):
        a = r.uniform(0, TAU); leaf(g, f.P(r.uniform(-w / 2 + .05, w / 2 - .05), r.uniform(.05, h - .05), .045), f.u * math.cos(a) + V(0, math.sin(a), 0) + f.n * .8, r.uniform(.09, .13), .030, "tk_oliwka", .2)


def rose(g, o, n, r, slot):
    n = K.unit(n); a = K.unit(np.cross(n, (.31, 1, .17))); b = np.cross(n, a)
    for k, (q, h, w, m) in enumerate(((1.0, .50, .14, 9), (.66, .82, .16, 8), (.34, 1.0, .18, 6))):      # trzy falujące kielichy
        K.skin(g, [[o + (a * math.cos(t + k) + b * math.sin(t + k)) * r * q * s * (1 + w * math.sin(t * 5 / (1 + .25 * k))) + n * r * z for t in (TAU * j / m for j in range(m))] for s, z in ((.25, 0), (.85, h * .55), (1.0, h), (.80, h * .92), (.45, h * .55))], slot, True, o)


def vanity(g, f, w=.52):
    """Szafka łazienkowa: wisząca, marmurowy blat, misa, złota bateria, ręcznik i kosmetyki."""
    F.rb(f, -w, w, .46, .78, 0, .44, "@tk_pudr", .016); F.rb(f, -w - .015, w + .015, .78, .82, 0, .46, "@bl_biala", .010)
    for s in (-1, 1):
        F.rb(f, *sorted((s * .012, s * (w - .02))), .50, .75, .436, .454, "@tk_pudr", .010); K.tube(g, [f.P(s * .06, .70, .46), f.P(s * .06, .70, .478), f.P(s * .20, .70, .478), f.P(s * .20, .70, .46)], .007, "zloto", 8, 2)
    c = f.P(0, .82, .25); K.lathe(g, c, [(0, .012), (.10, .014), (.155, .05), (.172, .098), (.190, .102), (.196, .088), (.175, .02), (.14, 0), (0, 0)], "bl_biala", 34, 3); K.lathe(g, c, [(.020, .0135), (0, .0145)], "zloto", 14, 1); o = f.P(0, .82, .050); K.tube(g, [o, o + V(0, .19, 0), o + V(0, .25, 0) + f.n * .05, o + V(0, .225, 0) + f.n * .13], [.017, .014, .013, .012], "zloto", 12, 5)
    for t in (-1, 1):
        K.lathe(g, f.P(t * .085, .82, .050), [(.017, 0), (.013, .035), (.024, .04), (.024, .052), (0, .056)], "zloto", 14, 2)
    r = random.Random(int(f.o[0] * 13))
    for i, (u, d, h, q, sl) in enumerate(((-w + .08, .10, .13, .026, "bl_roz"), (-w + .15, .16, .09, .030, "bl_biala"), (-w + .09, .22, .07, .034, "tk_lila"), (w - .10, .12, .16, .024, "zloto"), (w - .17, .20, .06, .032, "bl_mieta"))):
        K.lathe(g, f.P(u, .82, d), [(0, 0), (q, 0), (q * 1.05, .006), (q, h * .68), (q * .55, h * .76), (q * .5, h), (0, h)], sl, 18, 2)
    K.tube(g, [f.P(-w - .012, .62, .10), f.P(-w - .05, .62, .10), f.P(-w - .05, .62, .34), f.P(-w - .012, .62, .34)], .008, "zloto", 8, 2)


# --- ruchome -------------------------------------------------------------------------------------------------

def robot(g):
    """Odkurzacz-robot z oczami, czapeczką i przyklejonym telefonem. Przód +Z, spód w (0, 0, 0)."""
    K.lathe(g, V(0, .012, 0), [(0, 0), (.155, 0), (.168, .012), (.170, .055), (.160, .070), (.06, .078), (0, .078)], "bl_biala", 42, 3); K.skin(g, [[V((.174 + .003 * k) * math.sin(t), v, (.174 + .003 * k) * math.cos(t)) for t in (-1.5 + 3.0 * j / 20 for j in range(21))] for v, k in ((.020, 0), (.024, 1), (.060, 1), (.066, 0))], "guma", False, V(0, .04, 0)); K.lathe(g, V(0, .0895, 0), [(.050, 0), (.050, .004), (.042, .006)], "neon_cyjan", 26, 1)
    for s in (-1, 1):
        g.ball(s * .055, .118, .085, .036, .040, .034, "bl_biala", 18, 12); g.ball(s * .048 + .004, .122, .114, .015, .017, .009, "czarny", 10, 8); K.tube(g, [V(s * .030, .162, .096), V(s * .080, .172, .088)], .006, "bl_czarna", 6, 2); K.lathe(g, V(s * .12, 0, -.02), [(0, 0), (.022, 0), (.022, .014), (0, .014)], "guma", 14, 1)
    K.lathe(g, V(.0, .088, -.03), [(.052, 0), (.030, .055), (.004, .120)], "bl_roz", 20, 3, (.08, 1, -.10)); g.ball(.011, .212, -.044, .016, .016, .016, "zolty", 10, 8); [g.ball(.045 * math.cos(t) * (1 - v / .15), .092 + v, -.03 + .045 * math.sin(t) * (1 - v / .15) - v * .1, .008, .008, .008, "zolty", 7, 5) for t, v in ((.5, .02), (2.4, .03), (4.2, .02), (1.4, .06), (3.4, .065))]
    S = boxer(g, frame((.02, .090, -.115), 0)); S(-.036, .036, 0, .125, -.006, .006, "bl_czarna", .006); S(-.030, .030, .008, .117, .0055, .0075, "neon_fiolet", .001); g.soft_hexa([[[V(-.05 + .14 * a, .088 + .040 * b, -.1055 + .003 * c) for c in (0, 1)] for b in (0, 1)] for a in (0, 1)], "@tasma_srebrna", b=.001)


def fan_bush(g):
    """Fan przebrany za krzak: trampki, oczy, obiektyw jak rura. Przód +Z, stopy w (0, 0, 0)."""
    clump(g, V(0, .60, 0), .36, .42, .32, 230, 2, ("tk_zielen", "tk_zielen", "tk_zielen", "bl_mieta"), .115, ("bl_roz", "bl_biala"), .05); clump(g, V(-.16, .90, -.05), .20, .20, .18, 60, 5, ("tk_zielen",), .11); clump(g, V(.18, .86, -.06), .18, .18, .17, 50, 6, ("tk_zielen",), .11)
    for s in (-1, 1):
        K.tube(g, [V(s * .10, .08, -.01), V(s * .10, .26, -.01)], .048, "tk_granat", 14, 2); body(g, lambda a, b, c, s=s: V(s * .11 + c + a * s * .15, .050 + b, .03 + a), [(-.11, .008, .045, .040), (-.04, .010, .050, .046), (.06, -.004, .036, .050), (.13, -.014, .022, .036)], "bl_czerwona", 18, .75, 4); hexa(g, s * .11 - .050, s * .11 + .050, 0, .020, -.085, .150, "@bl_biala", .008); [K.tube(g, [V(s * .11 - .025 + s * .012, .083 - .010 * i, .055 + .024 * i), V(s * .11 + .025 + s * .012, .083 - .010 * i, .055 + .024 * i)], .004, "bl_biala", 5, 1) for i in range(3)]
        g.ball(s * .085, .755, .300, .058, .062, .040, "bl_biala", 20, 13); g.ball(s * .072, .750, .334, .024, .027, .012, "czarny", 12, 9); g.ball(s * .066, .760, .344, .007, .007, .005, "bl_biala", 6, 5)
    A = K.unit(V(.10, .06, 1)); o = V(.05, .56, .26); K.lathe(g, o, [(0, 0), (.050, 0), (.055, .02), (.055, .10), (.066, .115), (.066, .20), (.078, .22), (.078, .30), (.066, .305), (.060, .27), (0, .265)], "bl_czarna", 26, 2, A); K.lathe(g, o + A * .275, [(.060, 0), (0, .012)], "neon_cyjan", 22, 2, A); [K.lathe(g, o, [(r, a), (r + .004, a + .004), (r + .004, a + .016), (r, a + .020)], sl, 26, 1, A) for r, a, sl in ((.066, .14, "bl_czerwona"), (.055, .05, "stal"))]
    S = boxer(g, frame((.05, .56, .22), 6)); S(-.085, .085, -.06, .065, -.05, .05, "bl_czarna", .014); S(-.035, .035, .060, .100, -.03, .035, "bl_czarna", .010)
    P = frame((-.23, .52, .24), -20, 1, -8); S = boxer(g, P); S(-.10, .10, 0, .115, -.008, .008, "karton", .003); K.tube(g, [P(-.055, .070, .010), P(-.030, .088, .011), P(-.018, .070, .010), P(-.005, .088, .011), P(.020, .070, .010), P(-.018, .028, .010), P(-.055, .070, .010)], .006, "bl_czerwona", 6, 3)


def letters(g, f, text, h=.78, gap=.13):
    """Litery z żarówkami na dachu; każda trochę krzywa. Pas liter wyśrodkowany w f.o."""
    A = {"#": [[(.12, 0), (.24, 1)], [(.40, 0), (.52, 1)], [(.0, .32), (.60, .32)], [(.04, .68), (.64, .68)]], "B": [[(0, 0), (0, 1), (.38, 1), (.50, .88), (.50, .64), (.38, .53), (0, .53)], [(.38, .53), (.54, .40), (.54, .14), (.40, 0), (0, 0)]], "L": [[(0, 1), (0, 0), (.46, 0)]], "E": [[(.48, 1), (0, 1), (0, 0), (.48, 0)], [(0, .52), (.40, .52)]],
         "S": [[(.50, .86), (.36, 1), (.14, 1), (0, .86), (0, .66), (.14, .54), (.36, .48), (.50, .36), (.50, .14), (.36, 0), (.14, 0), (0, .14)]], "D": [[(0, 0), (0, 1), (.28, 1), (.52, .78), (.52, .22), (.28, 0), (0, 0)]]}
    W = {c: max(p[0] for s in A[c] for p in s) for c in A}; tot = sum(W[c] * h + gap for c in text) - gap; u = -tot / 2; r = random.Random(4)
    for i, c in enumerate(text):
        last = i == len(text) - 1; t = math.radians(-24 if last else r.uniform(-3, 3)); v0 = .10 if not last else .03
        P = lambda a, b, d, u=u, t=t, v0=v0: f.P(u + a * h * math.cos(t) - b * h * math.sin(t), v0 + a * h * math.sin(t) + b * h * math.cos(t) + (.20 if t < -.3 else 0), d)
        for s in A[c]:
            for (a, b), (e, q) in zip(s, s[1:]):
                L = math.hypot(e - a, q - b) * h; D = K.unit(P(e, q, 0) - P(a, b, 0)); U = np.cross(f.n, D); o = P(a, b, .06); g.soft_hexa([[[o + D * x + U * y + f.n * z for z in (-.055, .055)] for y in (-.070, .070)] for x in (-.050, L + .050)], "@bl_roz", b=.020); g.soft_hexa([[[o + D * x + U * y + f.n * z for z in (.050, .064)] for y in (-.048, .048)] for x in (-.030, L + .030)], "@bl_biala", b=.008)
            m = [np.array(p, float) for p in s]; ds = [np.linalg.norm(b - a) for a, b in zip(m, m[1:])]; n = max(2, int(sum(ds) * h / .125))
            for k in range(n + 1):
                x = sum(ds) * k / n; j = 0
                while j < len(ds) - 1 and x > ds[j]:
                    x -= ds[j]; j += 1
                p = m[j] + (m[j + 1] - m[j]) * min(1, x / ds[j]); g.ball(*P(p[0], p[1], .134), .024, .024, .020, "swiatlo", 10, 7)
        if not last:
            for a in (.05, W[c] - .05):
                K.tube(g, [P(a, .45, .0), f.P(u + a * h, -.28, -.42)], .012, "stal", 7, 1); K.tube(g, [P(a, -.02, .05), f.P(u + a * h, .0, .05)], .012, "stal", 7, 1)
        u += W[c] * h + gap


def alexis(g, x, z, y):
    """Głośnik, który wszystko słyszy."""
    o = V(x, y, z); K.lathe(g, o, [(0, 0), (.045, 0), (.050, .006), (.050, .115), (.044, .128), (0, .130)], "tk_szary", 28, 2); K.lathe(g, o, [(.0505, .100), (.052, .104), (.052, .112), (.0505, .116)], "neon_cyjan", 28, 1); [K.lathe(g, o, [(.0503, .014 + i * .013), (.0515, .018 + i * .013), (.0503, .022 + i * .013)], "bl_czarna", 28, 1) for i in range(6)]


def sign_post(g, P, w=.62, h=.42, v=1.0):
    S = boxer(g, P); K.tube(g, [P(0, 0, -.012), P(0, v + h, -.012)], .016, "zloto", 10, 1); K.lathe(g, P(0, 0, -.012), [(0, 0), (.10, 0), (.10, .010), (.025, .022), (0, .025)], "bl_biala", 22, 1); S(-w / 2, w / 2, v, v + h, -.002, .016, "bl_biala", .006)


def reflector(g, P, r=.46):
    """Złota blenda, którą mąż trzyma od rana."""
    n = 40; K.skin(g, [[P(q * math.cos(t), q * math.sin(t), d + .012 * math.sin(3 * t) * (q > .3)) for t in (TAU * j / n for j in range(n))] for q, d in ((r, 0), (r * .7, -.018), (r * .3, -.026), (.004, -.028))], "zloto", True, P(0, 0, -.5)); K.skin(g, [[P(q * math.cos(t), q * math.sin(t), d - .006 + .012 * math.sin(3 * t) * (q > .3)) for t in (TAU * j / n for j in range(n))] for q, d in ((r, 0), (r * .7, -.018), (r * .3, -.026), (.004, -.028))], "bl_biala", True, P(0, 0, .5)); K.tube(g, [P(r * math.cos(t), r * math.sin(t), .012 * math.sin(3 * t)) for t in (TAU * j / n for j in range(n + 2))], .014, "bl_czarna", 9, 1, None, False)
