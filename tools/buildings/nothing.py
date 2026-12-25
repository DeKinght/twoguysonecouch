"""Klocki galerii „Gallery of Nothing” (missions_city.galeria): krytycy na ścianie, pralnia pieniędzy, kowadło na nitce, aukcja, sklepik i wymiana bananów."""
import math
import os
import random
import sys

import numpy as np

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K
from micro import hexa, loop
from stapl import body, frame

A = "galeria2"
TAU = math.tau
EYES = ((0, 2.42, .50), (-1.02, 2.02, .25), (1.00, 2.12, .30), (.80, 2.96, .19), (-.78, 2.92, .23))          # (u, wysokość, promień) na ścianie


def eyeball(g, r=.5):
    """Gałka patrząca w +Z: promienista tęczówka, żyłki, błysk (rusza nią scripts/houses/critic_eye.gd)."""
    n, prof = 44, [0, .10, .20, .27, .29, .36, .44, .52, .575, .62, .70, .85, 1.05, 1.3, 1.6, 1.9, 2.25, 2.6, 2.9, math.pi]
    R = [[V(r * math.sin(max(t, .002)) * math.cos(TAU * j / n), r * math.sin(max(t, .002)) * math.sin(TAU * j / n), r * math.cos(t) * (1.045 if t < .3 else 1.03 if t < .57 else 1.0)) for j in range(n)] for t in prof]
    K.skin(g, R, lambda i, j: "czarny" if prof[i] < .28 else ("bl_mieta" if j % 4 < 2 else "tk_zielen") if prof[i] < .51 else "bl_czarna" if prof[i] < .57 else "bl_biala", True, V(0, 0, 0))
    q = random.Random(3)
    for i in range(13):                                                      # żyłki
        a = TAU * i / 13 + q.uniform(-.2, .2); P = []; t = 1.45
        for k in range(5):
            P.append(V(math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)) * r * 1.002); t -= q.uniform(.10, .16); a += q.uniform(-.10, .10)
        K.tube(g, P, [.007 * r / .5, .006 * r / .5, .005 * r / .5, .004 * r / .5, .001], "bl_czerwona", 6, 3)
    for a, b, k in ((-.13, .15, .055), (.08, -.10, .026)):
        c = V(a, b, 0) * (r / .5); c[2] = math.sqrt(r * r - c[0] ** 2 - c[1] ** 2) * 1.035; g.ball(*c, k * r / .5, k * r / .5, .012 * r / .5, "bl_biala", 14, 8)


def critics(g, f):
    """Powieki pięciu krytyków: górna ciężka od znudzenia, dolna opuchnięta od bankietów, rzęsy, brew."""
    cols = ("tk_fiolet", "bl_roz", "bl_blekit", "zolty", "tk_pomarancz"); r_ = random.Random(5)
    for (u, v, r), c, lid in zip(EYES, cols, (.40, .15, .62, .30, .75)):
        o = f.P(u, v, r * .30); D = lambda phi, el, k: o + (f.u * math.cos(el) * math.sin(phi) + V(0, math.sin(el), 0) + f.n * math.cos(el) * math.cos(phi)) * r * k
        K.lathe(g, f.P(u, v, 0), [(r * 1.22, 0), (r * 1.24, .012), (r * 1.12, r * .22), (r * .98, r * .30)], c, 40, 3, f.n)
        for top in (1, -1):
            e = lambda phi: (lid if top > 0 else -.42) * math.cos(phi) ** .7; n, m = 26, 7; ph = [-math.pi / 2 * .985 + math.pi * .985 * j / n for j in range(n + 1)]
            for k in (1.09, 1.045):
                K.skin(g, [[D(p, e(p) + (top * math.pi / 2 * .97 - e(p)) * i / m, k) for p in ph] for i in range(m + 1)], c, False, o if k > 1.06 else o + f.n * r * 9)
            K.tube(g, [D(p, e(p), 1.068) for p in ph], [r * .052 * (.5 + .5 * math.cos(p)) + .004 for p in ph], c if top < 0 else "bl_czarna", 10, 1)
            if top > 0:
                for i in range(2, n - 1, 3):                                # rzęsy
                    p = ph[i]; a = D(p, e(p), 1.09); d = f.u * math.sin(p) * .8 + V(0, .75, 0) + f.n * .8; K.strand(g, a, d, r * r_.uniform(.30, .38), r * .026, "bl_czarna", -.25, None, 6, .8)
                K.tube(g, [D(p, lid * .5 + .55 + .12 * math.cos(p), 1.10) for p in ph[4:-4]], .006 + r * .008, c, 7, 1)          # fałdka
        b = 1.45 + .12 * lid; P = [f.P(u + r * a, v + r * (b + h), r * .28) for a, h in ((-.85, -.16), (-.45, .06), (.05, .10), (.50, .02), (.90, -.22))]; body_ = K.cat(P, 6)
        K.tube(g, P, [r * .04, r * .10, r * .11, r * .09, r * .03], "drewno_ciemne", 12, 6)


def washer(g, x, z, y, yaw=180.0):
    """Laundry Day: pralka na cokole; bęben z banknotami jest osobno (kręci się). Zwraca Facade frontu, środek bębna w (0, 0)."""
    P = frame((x, y, z), yaw); f = Facade(g, P(0, 0, .30), P(0, 0, 1) - P(0, 0, 0), 1, 0, 2, "@bl_biala"); S = lambda a, b, c, d, e, h, sl, k=.012: g.soft_hexa([[[P(p, q, w) for w in (e, h)] for q in (c, d)] for p in (a, b)], "@" + sl, b=k)
    S(-.42, .42, 0, .22, -.38, .40, "bl_czarna", .014); S(-.33, .33, .235, 1.09, -.29, .285, "bl_biala", .045); S(-.345, .345, 1.075, 1.115, -.305, .305, "bl_biala", .014)
    F.rb(f, -.315, .315, .955, 1.065, -.02, .004, "@bl_blekit", .008); F.rb(f, -.295, -.105, .97, 1.05, .0, .012, "@bl_biala", .008); F.rb(f, -.23, -.17, .985, 1.0, .010, .020, "@chrom", .003)
    K.lathe(g, f.P(.20, 1.01, .002), [(.036, 0), (.038, .012), (.030, .022), (.012, .034), (0, .034)], "chrom", 24, 2, f.n); F.rb(f, -.075, .13, .985, 1.04, .002, .008, "@czarny", .003)
    for i, c in enumerate(("bl_czerwona", "zolty", "tk_zielen")):
        g.ball(*f.P(.265 + .0 * i, .980 + i * .028, .006), .008, .008, .006, c, 8, 6)
    c = f.P(0, .62, -.02); K.lathe(g, c, [(.200, -.01), (.200, .022), (.212, .040), (.245, .044), (.262, .030), (.265, -.01)], "chrom", 44, 3, f.n); K.lathe(g, c - f.n * .16, [(.0, 0), (.19, .0), (.205, .02), (.205, .16)], "stal", 32, 1, -f.n if False else f.n)
    F.rb(f, .235, .275, .565, .675, .012, .040, "@bl_czarna", .010); r = random.Random(4)
    for i in range(26):                                                      # piana cieknie spod drzwiczek
        t = r.uniform(-1.25, 1.25); q = r.uniform(0, 1); v = .62 - .245 * math.cos(t) - q * (.13 + .24 * abs(math.sin(t * 2.3))); k = r.uniform(.014, .036) * (1.15 - .6 * q); g.ball(*f.P(.235 * math.sin(t) + r.uniform(-.01, .01), max(v, .26), .010 + r.uniform(0, .022)), k, k, k * .8, "bl_biala", 10, 7)
    for i in range(16):
        a = r.uniform(-.30, .30); k = r.uniform(.020, .045); g.ball(*f.P(a, .222 + k * .4, .06 + r.uniform(-.03, .03)), k * 1.2, k * .7, k, "bl_biala", 10, 7)
    K.lathe(g, P(-.16, 1.115, -.06), [(0, 0), (.070, 0), (.074, .008), (.074, .150), (.066, .172), (.030, .180), (.030, .200), (.036, .204), (.036, .226), (0, .228)], "bl_czerwona", 24, 2); g.boxes += [("Pralnia", x - .42, x + .42, y, y + .22, z - .40, z + .40), ("Pralnia", x - .33, x + .33, y + .22, y + 1.13, z - .28, z + .28)]; return f


def money_line(g, a, b, n, y, bills):
    """Sznur z suszącymi się banknotami; bills(k, Facade) dokleja obrazek."""
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); u = (b - a) / L; s = np.cross(u, V(0, 1, 0)); at = lambda t: a + (b - a) * t - V(0, .10 * 4 * t * (1 - t), 0); K.tube(g, [at(i / 10) for i in range(11)], .005, "sznur", 7, 3)
    r = random.Random(7)
    for i in range(n):
        o = at((i + .5) / n); tw = r.uniform(-.16, .16); w = u * math.cos(tw) + s * math.sin(tw); m = np.cross(w, V(0, 1, 0)); hx = .115; top = o - V(0, .006, 0)
        rows = [[top + w * (hx * (2 * j / 8 - 1)) - V(0, .118 * k / 5, 0) + m * (.012 * math.sin(j * .8 + i) * (k / 5)) for j in range(9)] for k in range(6)]
        for q in (1, -1):
            for k in range(5):
                for j in range(8):
                    I = [(k, j), (k, j + 1), (k + 1, j + 1), (k + 1, j)]; uv = lambda k, j: ((3 + (.015 + .97 * (j / 8 if q > 0 else 1 - j / 8))) / 4, (3 + .265 + .47 * k / 5) / 4)
                    g.poly([rows[p][e] + m * q * .0012 for p, e in I], "@" + A, m * q, uv2=[uv(p, e) for p, e in I])
        for e in (-.07, .07):
            c = top + w * e
            for q in (-1, 1):
                g.soft_hexa([[[c + w * p + V(0, v, 0) + m * (q * (.006 + z_)) for z_ in (0, .007)] for v in (-.030, .026)] for p in (-.006, .006)], ("@zolty", "@bl_roz")[i % 2], b=.002)


def drum(g):
    """Bęben: banknoty w bąbelkach, środek w (0, 0, 0), przód +Z."""
    r = random.Random(9); K.lathe(g, V(0, 0, -.07), [(0, 0), (.190, 0), (.192, .004), (0, .010)], "bl_blekit", 36, 1, V(0, 0, 1))
    for i in range(17):
        a, q = r.uniform(0, TAU), .135 * math.sqrt(r.random()); o = V(q * math.cos(a), q * math.sin(a), -.045 + i * .0042); t = r.uniform(0, TAU); u, v = V(math.cos(t), math.sin(t), r.uniform(-.25, .25)), V(-math.sin(t), math.cos(t), r.uniform(-.25, .25)); w, h = .075, .036
        n = np.cross(u, v); g.poly([o - u * w - v * h, o + u * w - v * h, o + u * w + v * h, o - u * w + v * h], "@" + A, n, uv2=[(.755, .933), (.995, .933), (.995, .817), (.755, .817)])
    for _ in range(26):
        a, q = r.uniform(0, TAU), .17 * math.sqrt(r.random()); k = r.uniform(.006, .018); g.ball(q * math.cos(a), q * math.sin(a), .028, k, k, k * .6, "bl_biala", 9, 6)


def cushion_plinth(g, x, z, y, h=.92):
    """Postument niewidzialnej rzeźby: na poduszce widać tylko wgniecenie po czterech literach."""
    hexa(g, x - .27, x + .27, y, y + h, z - .27, z + .27, "@bl_biala", .012); hexa(g, x - .285, x + .285, y, y + .05, z - .285, z + .285, "@bl_czarna", .008); n = 18
    dent = lambda a, b: .085 * max(0, 1 - max(abs(a), abs(b)) ** 6) ** .5 - .045 * (math.exp(-((a - .30) ** 2 + b * b) / .10) + math.exp(-((a + .30) ** 2 + b * b) / .10))
    K.skin(g, [[V(x + .245 * a, y + h + .012 + dent(a, b), z + .245 * b) for a in np.linspace(-1, 1, n)] for b in np.linspace(-1, 1, n)], "sk_bordo", False, V(x, y, z))
    q = [V(x + .245 * a, y + h + .014, z + .245 * b) for a, b in loop(1, 1, .12, 5)]; K.tube(g, q + q[:2], .013, "zloto", 10, 1, None, False)
    for a in (-1, 1):
        for b in (-1, 1):
            o = V(x + a * .245, y + h + .014, z + b * .245); g.ball(*o, .022, .022, .022, "zloto", 12, 8)
            for i in range(7):
                t = TAU * i / 7; K.tube(g, [o + V(math.cos(t) * .008, -.015, math.sin(t) * .008), o + V(math.cos(t) * .015, -.085, math.sin(t) * .015)], .0035, "zloto", 5, 1)
    g.boxes.append(("Niewidzialny", x - .27, x + .27, y, y + h + .06, z - .27, z + .27))


def round_plinth(g, x, z, y, r=.46, h=.14):
    K.lathe(g, V(x, y, z), [(0, 0), (r * .94, 0), (r * .96, .02), (r * .96, h - .05), (r, h - .035), (r, h - .008), (r * .985, h), (0, h)], "bl_czarna", 44, 1); K.lathe(g, V(x, y, z), [(r * .965, .03), (r * .972, .04), (r * .965, .05)], "neon_zolty", 44, 1); g.boxes.append(("Podest", x - r * .8, x + r * .8, y, y + h, z - r * .8, z + r * .8))


def anvil(g):
    """Kowadło na postrzępionej linie; zawias (sufit) w (0, 0, 0), spód ok. 1,75 m niżej."""
    P = lambda x, y, z: V(x, y - 1.75, z); K.lathe(g, V(0, 0, 0), [(.07, 0), (.075, -.012), (.03, -.03), (.012, -.05), (0, -.05)], "chrom", 20, 2)
    K.tube(g, [V(0, -.04, 0), V(.004, -.62, 0)], .017, "sznur", 12, 6, lambda i: 1 + .10 * math.sin(i * 2.4)); r = random.Random(2)
    for i in range(3):                                                       # trzyma już tylko jedna nitka
        a = TAU * i / 3; K.tube(g, [V(.004 + .006 * math.cos(a), -.60, .006 * math.sin(a)), V(.030 * math.cos(a), -.665 - .02 * i, .030 * math.sin(a)), V(.045 * math.cos(a + .5), -.72 + .02 * i, .045 * math.sin(a + .5))], [.009, .007, .002], "sznur", 7, 5)
        K.tube(g, [V(.004 + .006 * math.cos(a), -.86, .006 * math.sin(a)), V(.028 * math.cos(a + 1), -.80, .028 * math.sin(a + 1)), V(.040 * math.cos(a + 1.5), -.755, .040 * math.sin(a + 1.5))], [.009, .007, .002], "sznur", 7, 5)
    K.tube(g, [V(.004, -.60, 0), V(-.004, -.73, 0), V(.002, -.88, 0)], .0045, "sznur", 7, 5); K.tube(g, [V(.002, -.84, 0), V(0, -1.12, 0)], .017, "sznur", 12, 4, lambda i: 1 + .10 * math.sin(i * 2.4))
    for s in (-1, 1):
        K.tube(g, [V(0, -1.10, 0), V(s * .10, -1.20, 0), V(s * .19, P(0, .40, 0)[1], .0)], .014, "sznur", 10, 5)
    for k in range(4):
        K.tube(g, [V(.022 * math.cos(TAU * j / 10), -1.075 - k * .022, .022 * math.sin(TAU * j / 10)) for j in range(11)], .013, "sznur", 8, 1, None, False)
    body(g, P, [(-.30, .345, .055, .115), (-.28, .345, .072, .130), (.18, .345, .072, .130), (.24, .345, .062, .105), (.34, .352, .050, .078), (.46, .365, .030, .044), (.56, .382, .006, .010)], "zeliwo", 24, .45, 4)      # góra z rogiem
    q = [(0, .285, .180, .120), (0, .235, .118, .085), (0, .16, .100, .072), (0, .10, .150, .105), (0, .055, .240, .150), (0, .0, .250, .160)]; n = 26
    K.skin(g, [[P(-.05 + a * np.sign(math.cos(t)) * abs(math.cos(t)) ** .5, v, b * np.sign(math.sin(t)) * abs(math.sin(t)) ** .5) for t in (TAU * (j + .5) / n for j in range(n))] for _, v, a, b in [tuple(e) for e in K.cat(q, 4)]], "zeliwo", True, None, True)


def target(g, x, z, y, r=.62):
    """Krzyżyk na podłodze: tu stać."""
    for a, b, sl in ((r, r - .07, "@bl_biala"), (r * .62, r * .62 - .07, "@bl_czerwona")):
        for i in range(40):
            if i % 5 == 4 and a == r:
                continue
            t0, t1 = TAU * i / 40, TAU * (i + 1) / 40; g.poly([V(x + q * math.cos(t), y + .012, z + q * math.sin(t)) for q, t in ((a, t0), (a, t1), (b, t1), (b, t0))], sl, V(0, 1, 0))
    for s in (.785, -.785):
        d, w = V(math.cos(s), 0, math.sin(s)), V(-math.sin(s), 0, math.cos(s)) * .040; o = V(x, y + .013, z); g.poly([o - d * .22 - w, o + d * .22 - w, o + d * .22 + w, o - d * .22 + w], "@bl_czerwona", V(0, 1, 0))


def desk(g, x0, x1, z0, z1, y, h=1.06):
    """Lada-rzeźba: wypukła bryła lastryka jak otoczak, na niej gruby drewniany plaster; wygląda na drogą i jest niewygodna."""
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2; n = 56; se = lambda t, p: np.sign(t) * abs(t) ** p
    prof = [(0, .74, .02), (.04, .82, .02), (.20, .96, .03), (.45, 1.03, .05), (.72, 1.0, .04), (h - .115, .93, .02), (h - .085, .86, 0)]
    K.skin(g, [[V(cx + w * k * se(math.cos(t), .62) * (1 + q * math.sin(2 * t + 1.1 + v * 3)), y + v, cz + (d + .03) * k * se(math.sin(t), .62) * (1 + q * math.sin(3 * t + .6 + v * 4))) for t in (TAU * j / n for j in range(n))] for v, k, q in K.cat(prof, 4)], "lastryko", True, V(cx, y + .5, cz), True)
    K.skin(g, [[V(cx + (w + .05) * k * se(math.cos(t), .45) * (1 + .012 * math.sin(5 * t)), y + v, cz + (d + .05) * k * se(math.sin(t), .45) * (1 + .03 * math.sin(4 * t + 1))) for t in (TAU * j / n for j in range(n))] for v, k in ((h - .088, .5), (h - .086, .97), (h - .076, 1.0), (h - .018, 1.0), (h - .004, .985), (h, .96), (h, .5), (h, .01))], "drewno_jasne", True, V(cx, y + h - .04, cz))
    o = V(x0 + .17, y + h, cz - .02); K.lathe(g, o, [(0, 0), (.055, 0), (.058, .008), (.030, .020), (0, .022)], "bl_czarna", 24, 2); K.lathe(g, o + V(0, .020, 0), [(.050, 0), (.050, .010), (.040, .030), (.018, .042), (0, .044)], "zloto", 24, 3); g.ball(*(o + V(0, .070, 0)), .008, .010, .008, "zloto", 10, 7)      # dzwonek
    for i in range(5):                                                       # katalogi
        t = .08 * math.sin(i * 2.2); c = V(x0 + .47, y + h + .001 + i * .015, cz - .06); a, b = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t)); g.soft_hexa([[[c + a * p + b * q + V(0, v, 0) for q in (-.105, .105)] for v in (0, .014)] for p in (-.075, .075)], ("@bl_czerwona", "@bl_biala", "@bl_czarna", "@zolty", "@bl_biala")[i], b=.003)


def gift_shop(g, f, w=1.26):
    """Sklepik: trzy półki z puszkami oddechu, kulami śnieżnymi, kubkami i bananem w ramce; pod spodem torby na hakach."""
    r = random.Random(8); F.rb(f, -w / 2 - .03, w / 2 + .03, -.02, 1.30, 0, .022, "@bl_czarna", .008); U = lambda k, n: -w / 2 + w * (k + .5) / n
    for v in (.42, .80, 1.16):
        F.rb(f, -w / 2, w / 2, v - .024, v, .018, .22, "@bl_biala", .007)
        for e in (-w / 2 + .05, w / 2 - .05):
            K.tube(g, [f.P(e, v - .13, .024), f.P(e, v - .05, .06), f.P(e, v - .026, .17)], .007, "zloto", 8, 4)
    cans = []
    for k in range(9):                                                      # piramidka puszek
        row = 0 if k < 5 else 1; u = -.44 + (k if row == 0 else k - 4.5) * .118; o = f.P(u, .80 + row * .148, .115); K.lathe(g, o, [(0, 0), (.050, 0), (.053, .005), (.050, .012), (.050, .134), (.053, .141), (.050, .147), (.044, .143), (0, .143)], "chrom", 24, 1, (0, 1, 0), False); cans.append(Facade(g, o, f.n, 1, 0, 1, "@bl_biala"))
        q = cans[-1]; m = 7
        for i in range(m):                                                  # etykieta owinięta wokół puszki
            a0, a1 = -1.15 + 2.3 * i / m, -1.15 + 2.3 * (i + 1) / m; P = lambda a, b: o + (f.u * math.sin(a) + f.n * math.cos(a)) * .0506 + V(0, b, 0); g.poly([P(a0, .016), P(a1, .016), P(a1, .130), P(a0, .130)], "@" + A, f.u * math.sin((a0 + a1) / 2) + f.n * math.cos((a0 + a1) / 2), uv2=[((1 + p) / 4, (1 + b) / 4) for p, b in ((.01 + .98 * i / m, .99), (.01 + .98 * (i + 1) / m, .99), (.01 + .98 * (i + 1) / m, .01), (.01 + .98 * i / m, .01))])
    for k in range(3):                                                      # kule śnieżne z niczym w środku
        o = f.P(.22 + k * .15, .80, .115); K.lathe(g, o, [(0, 0), (.052, 0), (.056, .010), (.046, .034), (.040, .040), (0, .041)], ("sk_bordo", "tk_granat", "tk_zielen")[k], 24, 2); K.lathe(g, o + V(0, .038, 0), [(.040, 0), (.054, .022), (.056, .046), (.044, .076), (.022, .092), (0, .096)], "sloik", 26, 3); K.lathe(g, o + V(0, .040, 0), [(.044, 0), (.030, .012), (0, .016)], "bl_biala", 18, 2)
    for k in range(5):                                                      # kubki
        o = f.P(-.50 + k * .135, .42, .115); c = ("bl_biala", "bl_czerwona", "bl_biala", "zolty", "bl_czarna")[k]; K.lathe(g, o, [(0, 0), (.036, 0), (.041, .006), (.041, .092), (.038, .094), (.035, .012), (0, .010)], c, 22, 1); K.tube(g, [o + f.u * .039 + V(0, .076, 0), o + f.u * .068 + V(0, .066, 0), o + f.u * .066 + V(0, .034, 0), o + f.u * .039 + V(0, .024, 0)], .0065, c, 8, 5)
    fb = Facade(g, f.P(.40, .425, .10), K.unit(f.n + V(0, .16, 0)), 1, 0, 1, "@zloto")                                            # banan w ramce: miniatura
    for a, b, c, d in ((-.15, .15, 0, .022), (-.15, .15, .238, .26), (-.15, -.128, 0, .26), (.128, .15, 0, .26)):
        F.rb(fb, a, b, c, d, -.004, .020, "@zloto", .006, True)
    F.rb(fb, -.13, .13, .02, .24, -.004, .004, "@bl_biala", .002, True); K.tube(g, [fb.P(-.085, .150, .016), fb.P(-.045, .108, .020), fb.P(.02, .092, .020), fb.P(.078, .128, .014)], [.005, .017, .018, .005], "zolty", 12, 6); K.tape_over(g, fb.P, [(-.085, .150, .016, .005), (-.045, .108, .020, .017), (.02, .092, .020, .018), (.078, .128, .014, .005)], (-.006, .100), 1.25, .078, .030, "tasma_srebrna", .0008, .004)
    for k in range(7):                                                      # breloki-gwoździe i książki na górze
        t = r.uniform(.03, .055); u = -.55 + k * .062; F.rb(f, u, u + t, 1.16, 1.16 + r.uniform(.17, .22), .04, .19, ("@bl_czerwona", "@bl_biala", "@bl_czarna", "@zolty", "@tk_granat")[k % 5], .005)
    K.lathe(g, f.P(.10, 1.16, .11), [(0, 0), (.060, 0), (.075, .03), (.060, .09), (.030, .125), (.034, .150), (.030, .150), (0, .13)], "bl_mieta", 26, 3); K.lathe(g, f.P(.42, 1.16, .11), [(0, 0), (.085, 0), (.09, .010), (.05, .016), (.018, .05), (.018, .10), (.045, .125), (.05, .17), (.03, .21), (0, .22)], "zloto", 26, 3)
    B = []
    for k in range(3):                                                      # torby na zakupy
        u = -.40 + k * .40; K.lathe(g, f.P(u, .345, .022), [(.014, 0), (.012, .006), (.006, .010), (.006, .045), (.010, .050), (0, .052)], "zloto", 12, 2, f.n)
        for e in (-1, 1):
            K.tube(g, [f.P(u + e * .085, .175, .040), f.P(u + e * .060, .270, .050), f.P(u, .352, .056)], .0075, ("bl_biala", "zolty", "bl_biala")[k], 8, 5)
        n = 20; R = []
        for i, (v, a, b) in enumerate(((.190, .150, .016), (.10, .155, .030), (-.05, .150, .036), (-.16, .146, .028), (-.175, .140, .010))):
            R.append([f.P(u + a * np.sign(math.cos(t)) * abs(math.cos(t)) ** .4, v, .052 + b * np.sign(math.sin(t)) * abs(math.sin(t)) ** .6) for t in (TAU * j / n for j in range(n))])
        K.skin(g, R, ("bl_biala", "zolty", "bl_biala")[k], True, None, True); B.append((u, .02))
    return B


def podium(g, x, z, y, yaw=-90.0):
    """Mównica licytatora: mosiężne listwy, młotek na klocku, mikrofon, wachlarz tabliczek z numerami."""
    P = frame((x, y, z), yaw); S = lambda a, b, c, d, e, h, sl, k=.012: g.soft_hexa([[[P(p, q, w) for w in (e, h)] for q in (c, d)] for p in (a, b)], "@" + sl, b=k)
    S(-.34, .34, 0, .07, -.27, .27, "drewno_ciemne", .014)
    g.soft_hexa([[[P(p * (.255 if q < 1 else .30), q, w * (.20 if q < 1 else .235)) for w in (-1, 1)] for q in (.07, 1.02)] for p in (-1, 1)], "@drewno_mahon", b=.012); S(-.35, .35, 1.02, 1.06, -.28, .28, "drewno_ciemne", .014)
    f = Facade(g, P(0, 0, .222), P(0, 0, 1) - P(0, 0, 0), 1, 0, 2, "@zloto")
    for a, b, c, d in ((-.215, .215, .16, .180), (-.225, .225, .90, .920), (-.215, -.198, .16, .92), (.198, .215, .16, .92)):
        F.rb(f, a, b, c, d, -.01, .016, "@zloto", .005)
    g.soft_hexa([[[P(p, 1.06 + (.115 if w > 0 else .035) * q, w * .23 + .01) for w in (-1, 1)] for q in (.02, 1)] for p in (-.30, .30)], "@drewno_mahon", b=.010)
    g.soft_hexa([[[P(p, 1.062 + (.075 + w * .040) + .002 + q * .008, w * .15 + .005) for w in (-1, 1)] for q in (0, 1)] for p in (-.24, .02)], "@papier", b=.002)
    o = P(.17, 1.135, .02); up = K.unit(V(0, 1, 0) - (P(0, 0, 1) - P(0, 0, 0)) * -.17); K.lathe(g, o, [(0, 0), (.060, 0), (.064, .008), (.060, .026), (0, .028)], "drewno_ciemne", 24, 2, up); h = o + up * .062; ax = K.unit(P(.8, 0, .5) - P(0, 0, 0)); K.lathe(g, h - ax * .062, [(0, 0), (.030, 0), (.034, .006), (.034, .030), (.026, .038), (.026, .086), (.034, .094), (.034, .118), (.030, .124), (0, .124)], "drewno_mahon", 22, 1, ax)
    K.lathe(g, h - ax * .008, [(.0275, 0), (.0285, .002), (.0285, .014), (.0275, .016)], "zloto", 20, 1, ax); d = K.unit(np.cross(ax, up)); K.tube(g, [h, h + d * .10, h + d * .22 - up * .025], [.009, .010, .013], "drewno_mahon", 12, 4)
    K.tube(g, [P(-.24, 1.10, .12), P(-.25, 1.26, .10), P(-.21, 1.36, .02), P(-.17, 1.375, -.06)], .006, "bl_czarna", 9, 6); K.lathe(g, P(-.17, 1.375, -.055), [(0, 0), (.020, .004), (.024, .022), (.020, .048), (0, .055)], "bl_czarna", 16, 3, P(.25, .02, -1) - P(0, 0, 0)); g.boxes.append(("Mownica", x - .30, x + .30, y, y + 1.18, z - .34, z + .34)); return f


def paddles(g, f):
    """Stojak na tabliczki do licytacji."""
    F.rb(f, -.30, .30, 0, .05, 0, .10, "@drewno_mahon", .008); F.rb(f, -.30, .30, .05, .10, .085, .10, "@drewno_mahon", .005); out = []
    for i in range(5):
        u = -.23 + i * .115; t = (i - 2) * .05; F.rb(f, u - .010, u + .010, .02, .17, .045, .058, "@drewno_jasne", .004); c = f.P(u + t * .2, .235, .052); K.lathe(g, c - f.n * .005, [(0, 0), (.066, 0), (.070, .005), (.066, .010), (0, .010)], ("bl_czerwona", "bl_biala", "zolty", "bl_biala", "bl_niebieska")[i], 26, 1, f.n)
    return out


def refill(g, x0, x1, z1, y):
    """ART REFILLS: stół, skrzynka zapasowych dzieł, podajnik taśmy, wzorcowy banan w imadle z linijką, kosz na zużyte arcydzieła."""
    z0 = z1 - .50; hexa(g, x0, x1, y + .80, y + .85, z0, z1 - .02, "@drewno_jasne", .012); S = lambda a, b, c, d, e, h, sl, k=.008: hexa(g, a, b, y + c, y + d, e, h, "@" + sl, k)
    for a in (x0 + .04, x1 - .08):
        for b in (z0 + .03, z1 - .08):
            S(a, a + .045, 0, .80, b, b + .045, "bl_czarna", .006)
    S(x0 + .05, x1 - .05, .20, .225, z0 + .04, z1 - .05, "drewno_jasne")
    a0, a1, b0, b1 = x0 + .04, x0 + .44, z1 - .40, z1 - .10                # skrzynka
    for p in ((a0, a1, b0, b0 + .014), (a0, a1, b1 - .014, b1), (a0, a0 + .014, b0, b1), (a1 - .014, a1, b0, b1)):
        for v in (.855, .925):
            S(p[0], p[1], v, v + .055, p[2], p[3], "drewno_jasne", .004)
    S(a0, a1, .852, .862, b0, b1, "drewno_jasne", .002); r = random.Random(3)
    def banana(o, yaw, k=1.0, tilt=0.0, slot="zolty"):
        P = frame(o, yaw, k, tilt); q = [(-.092, .052, 0), (-.070, .022, 0), (-.030, .003, 0), (.020, .002, 0), (.065, .022, 0), (.092, .056, 0)]; K.tube(g, [P(*c) for c in q], [.006 * k, .015 * k, .0185 * k, .0185 * k, .015 * k, .007 * k], slot, 9, 4); K.tube(g, [P(.092, .056, 0), P(.103, .080, 0)], [.006 * k, .0045 * k], "tk_oliwka", 7, 2); g.ball(*P(-.095, .056, 0), .007 * k, .007 * k, .007 * k, "drewno_ciemne", 8, 6)
    for i in range(15):
        banana((r.uniform(a0 + .11, a1 - .11), y + .875 + .030 * (i // 5) + r.uniform(0, .008), r.uniform(b0 + .05, b1 - .05)), r.uniform(-30, 30) + (90 if i % 4 == 3 else 0) * .3, 1.0)
    o = V(x0 + .58, y + .85, z1 - .22); K.lathe(g, o - V(0, 0, .035) + V(0, .055, 0), [(.026, 0), (.055, 0), (.055, .07), (.026, .07), (.026, 0)], "tasma_srebrna", 28, 1, (0, 0, 1), False); S(o[0] - .085, o[0] + .10, .85, .875, o[2] - .05, o[2] + .05, "bl_czerwona", .010); S(o[0] + .075, o[0] + .085, .87, .915, o[2] - .035, o[2] + .035, "chrom", .002)
    S(x1 - .34, x1 - .04, .85, .858, z0 + .06, z0 + .30, "papier", .002); banana((x1 - .19, y + .875, z0 + .18), 8, 1.05); S(x1 - .34, x1 - .06, .858, .862, z0 + .245, z0 + .275, "zolty", .001)
    for i in range(14):
        S(x1 - .335 + i * .020, x1 - .333 + i * .020, .8618, .8625, z0 + (.250 if i % 5 == 0 else .260), z0 + .275, "czarny", .0002)
    c = V((x0 + x1) / 2 + .18, y, z0 + .20); K.lathe(g, c, [(0, 0), (.115, 0), (.12, .01), (.150, .34), (.156, .345), (.150, .35), (.135, .335), (.108, .03), (0, .03)], "bl_czarna", 26, 2)      # kosz skórek
    for i in range(9):
        t = TAU * i / 9 + .3; q = c + V(math.cos(t) * .055, .30 + .04 * (i % 3), math.sin(t) * .055); K.tube(g, [q, q + V(math.cos(t) * .05, .035, math.sin(t) * .05), q + V(math.cos(t) * .11, -.005, math.sin(t) * .11)], [.013, .011, .004], "zolty" if i % 3 else "tk_oliwka", 7, 4)
    g.boxes.append(("WymianaBananow", x0, x1, y, y + .86, z0, z1))


def roll_frame(g, f):
    """Roll, Unfinished: rolka w złotej ramie i aksamitny sznurek długości papieru."""
    for a, b, c, d in ((-.21, .21, 0, .045), (-.21, .21, .365, .41), (-.21, -.165, 0, .41), (.165, .21, 0, .41)):
        F.rb(f, a, b, c, d, 0, .040, "@zloto", .014)
    F.rb(f, -.17, .17, .04, .37, 0, .008, "@sk_bordo", .002)
    for e in (-1, 1):
        F.rb(f, *sorted((e * .085, e * .097)), .20, .25, 0, .085, "@chrom", .004)
    K.lathe(g, f.P(-.075, .225, .072), [(.020, 0), (.054, 0), (.056, .004), (.056, .146), (.054, .150), (.020, .150), (.020, 0)], "bl_biala", 26, 1, f.u, False); m = [(.225, .128), (.17, .131), (.12, .128), (.075, .136)]
    for s in (1, -1):
        K.skin(g, [[f.P(u, v, d + s * .0008) for u in np.linspace(-.070, .070, 5)] for v, d in m], "bl_biala", False, f.P(0, .15, .13 - s * 5))
