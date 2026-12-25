"""Rzeczy z magazynu na nabrzeżu: wózek widłowy, stolik nocnej zmiany, skrzynia z nie-tygrysem, niszczarka, mewy."""
import math
import random

import cold as C
import fittings as F
import skin as K
from geo import Facade, V

TAU = math.tau
A = "port2"


def hx(g, a, b, c, d, e, f, slot, k=.012):
    g.soft_hexa([[[V(p, q, r) for r in (e, f)] for q in (c, d)] for p in (a, b)], slot, b=k)


def forklift(g, x, z, y):
    """Wózek widłowy przodem do +X; na widłach paleta z jednym bardzo małym kartonem."""
    P = lambda a, b, c=0.0: V(x + a, y + b, z + c); H = lambda a, b, c, d, e, f, s, k=.012: hx(g, x + a, x + b, y + c, y + d, z + e, z + f, s, k)
    body, blk = "@pomarancz", "@bl_czarna"
    K.skin(g, K.rings([(P(q, .56), V(0, h, 0), V(0, 0, w)) for q, h, w in ((-1.10, .10, .20), (-1.08, .28, .36), (-.98, .36, .42), (-.72, .38, .44), (-.44, .37, .44), (-.40, .34, .42))], 36, 3, .45), "pomarancz", True, None, True)          # przeciwwaga
    H(-.46, .30, .16, .50, -.43, .43, body, .030); H(-.44, -.02, .48, .84, -.34, .34, body, .040); H(.14, .30, .46, .92, -.40, .40, body, .030); H(-.02, .16, .46, .50, -.38, .38, "@stal", .004)       # podwozie, pokrywa silnika, kokpit, podłoga
    for i in range(4):
        H(-.02 + .035 * i, .0 + .035 * i, .50, .507, -.34, .34, blk, .002)
    H(-.42, -.06, .84, .93, -.23, .23, "@bl_czerwona", .036); K.skin(g, K.rings([(P(-.40 - .06 * t, .93 + .44 * t), V(.045, 0, 0), V(0, 0, w)) for t, w in ((0, .20), (.3, .225), (.75, .215), (1, .15))], 20, 3, .6), "bl_czerwona", True, None, True)
    K.tube(g, [P(-.10, 1.02, .10), P(-.07, .99, -.12), P(-.24, .955, -.05), P(-.32, .945, .16)], .012, "bl_czarna", 8)                                          # pas bezpieczeństwa, nieużywany
    F.sweep(g, [P(.18, .88, .0), P(.02, 1.10, .0)], .022, blk, 10); c, n = P(.0, 1.12), K.unit(V(-.62, .70, 0)); u = V(0, 0, 1); v = K.unit(np_cross(n, u))
    K.tube(g, [c + (u * math.cos(t) + v * math.sin(t)) * .165 for t in (TAU * i / 26 for i in range(27))], .017, "bl_czarna", 10, 1, None, False); F.lathe(g, c - n * .012, n, [(0, 0), (.040, 0), (.044, .02), (0, .03)], "@pomarancz", 18); g.ball(*(c + u * .165 + n * .035), .022, .026, .022, "bl_czerwona", 12, 8)
    for i in range(3):
        t = TAU * i / 3 + .5; F.sweep(g, [c, c + (u * math.cos(t) + v * math.sin(t)) * .16], .010, "@stal", 7)
    for i, s in enumerate(("@bl_czerwona", "@zolty", "@bl_niebieska")):               # dźwignie
        F.sweep(g, [P(.22, .91, .20 + i * .055), P(.17, 1.06, .20 + i * .055)], .007, "@chrom", 7); g.ball(*P(.165, 1.075, .20 + i * .055), .017, .020, .017, s[1:], 12, 8)
    for a, r, w in ((.24, .27, .15), (-.70, .215, .13)):                                # koła: opona z bieżnikiem, felga ze śrubami
        for q in (-1, 1):
            o, ax = P(a, r, q * (.45 - w / 2 - .01)), V(0, 0, q); K.lathe(g, o - ax * w * .5, [(r * .62, 0), (r * .92, .006), (r, .030), (r, w - .030), (r * .92, w - .006), (r * .62, w)], "guma", 32, 2, ax)
            K.lathe(g, o + ax * (w * .5 - .030), [(r * .64, .026), (r * .56, .004), (r * .30, .008), (r * .24, .030), (0, .034)], "zolty", 28, 2, ax)
            for i in range(6):
                t = TAU * i / 6; F.lathe(g, o + ax * (w * .5 - .022) + V(math.cos(t), math.sin(t), 0) * r * .42, ax, [(.013, 0), (.013, .012), (0, .013)], "@stal", 6)
            for i in range(18):
                t = TAU * i / 18; d, e = V(math.cos(t), math.sin(t), 0), V(-math.sin(t), math.cos(t), 0); g.soft_hexa([[[o + d * (r + h) + e * k * .016 + ax * (m * w * .40) for m in (-1, 1)] for k in (-1, 1)] for h in (-.012, .008)], "@guma", b=.003)
    for q in (-1, 1):                                                                 # błotniki, słupki dachu
        K.tube(g, [P(.24 + .31 * math.cos(t), .27 + .31 * math.sin(t), q * .355) for t in (math.pi * i / 10 for i in range(11))], .020, "bl_czarna", 8, 2)
        F.sweep(g, [P(.22, .90, q * .37), P(.10, 1.60, q * .37), P(.04, 2.02, q * .37)], .026, blk, 10, .08); F.sweep(g, [P(-.60, .86, q * .37), P(-.64, 2.02, q * .37)], .026, blk, 10); F.sweep(g, [P(-.68, 2.03, q * .37), P(.08, 2.03, q * .37)], .028, blk, 10)
        F.lathe(g, P(.115, 1.72, q * .43), V(1, 0, 0), [(0, -.09), (.05, -.07), (.075, -.01), (.078, .015), (.068, .015)], blk, 22); F.lathe(g, P(.128, 1.72, q * .43), V(1, 0, 0), [(.068, 0), (.03, .012), (0, .014)], "@klosz", 20); F.sweep(g, [P(.10, 1.72, q * .37), P(.10, 1.72, q * .42)], .014, blk, 7)
        F.lathe(g, P(-1.085, .70, q * .26), V(-1, 0, 0), [(.050, -.02), (.050, .008), (.040, .016), (0, .020)], "@bl_czerwona", 18)
    for i in range(8):
        F.sweep(g, [P(-.62 + i * .098, 2.045, -.36), P(-.62 + i * .098, 2.045, .36)], .014, blk, 7)
    K.lathe(g, P(-.56, 2.055, .22), [(.050, 0), (.055, .010), (.055, .022), (.042, .026)], "bl_czarna", 20, 2); K.lathe(g, P(-.56, 2.080, .22), [(.042, 0), (.043, .050), (.030, .070), (0, .078)], "pomarancz", 20, 3)      # kogut
    F.sweep(g, [P(-.95, .90, -.30), P(-.95, 1.26, -.30), P(-1.01, 1.31, -.30)], .028, "@stal", 10); g.ball(*P(-.80, .955, .16), .13, .030, .13, "stal", 18, 8)       # komin
    for q in (-1, 1):                                                                 # maszt
        H(.40, .49, .06, 2.06, q * .27 - .035, q * .27 + .035, blk, .008); H(.42, .47, .10, 1.98, q * .20 - .022, q * .20 + .022, "@stal", .005)
        for i in range(24):                                                           # łańcuch
            g.box(*sorted((x + .452, x + .464)), y + .52 + i * .058, y + .52 + i * .058 + .040, *sorted((z + q * .09 - (.012 if i % 2 else .006), z + q * .09 + (.012 if i % 2 else .006))), "@bl_czarna", "d")
        F.lathe(g, P(.445, 1.92, q * .09 - .020), V(0, 0, 1), [(0, 0), (.050, 0), (.050, .040), (0, .040)], "@stal", 20)
    for v in (.10, 1.12, 1.98):
        H(.39, .48, v, v + .08, -.30, .30, blk, .008)
    F.lathe(g, P(.43, .14, 0), V(0, 1, 0), [(0, 0), (.040, 0), (.040, .95), (.030, .97), (.026, .97), (.026, 1.72), (0, 1.72)], "@chrom", 18)
    for v in (.14, .52):
        H(.50, .54, v, v + .09, -.40, .40, blk, .008)
    for i in range(7):                                                                # krata oparcia ładunku
        F.sweep(g, [P(.525, .58, -.38 + i * .1267), P(.525, 1.06, -.38 + i * .1267)], .011, blk, 7)
    F.sweep(g, [P(.525, 1.06, -.39), P(.525, 1.06, .39)], .016, blk, 8)
    for q in (-1, 1):                                                                 # widły
        H(.545, .585, .10, .62, q * .22 - .055, q * .22 + .055, "@stal", .008); g.soft_hexa([[[P(a, b, q * .22 + d) for d in (-.055, .055)] for b in (.100, (.140, .112)[i])] for i, a in enumerate((.55, 1.52))], "@stal", b=.006)
    import missions_port as M
    M.pallet(g, x + 1.10, z, y + .125, .46, .40); r = random.Random(2); C.box(g, x + .96, x + 1.26, y + .25, y + .48, z - .16, z + .16, 10, "-z", r, atlas=A)
    f = Facade(g, P(-.23, .5, -.342), V(0, 0, -1), 1, 0, 1, body); g.decal_on(f, 0, .02, .30, .30, 7, 0, .004, A); f = Facade(g, P(-.23, .5, .342), V(0, 0, 1), 1, 0, 1, body); g.decal_on(f, 0, .02, .30, .30, 7, 0, .004, A); f = Facade(g, P(-1.10, .5, 0), V(-1, 0, 0), 1, 0, 1, body); F.rb(f, -.16, .16, -.02, .18, -.06, .004, "@papier", .003); g.decal_on(f, 0, -.07, .31, .31, 3, 0, .006, A)
    for i in range(5):                                                                # pasy ostrzegawcze na przeciwwadze
        for q in (-1, 1):
            f = Facade(g, P(-.72, .25, q * .432), V(0, 0, q), 1, 0, 1, body); a = -.24 + i * .10; g.poly([f.P(a, 0, .014), f.P(a + .05, 0, .014), f.P(a + .09, .08, .014), f.P(a + .04, .08, .014)], blk, f.n)
    g.boxes += [("WozekWidlowy", x - 1.10, x + .56, y, y + 1.0, z - .45, z + .45), ("WozekMaszt", x + .38, x + .56, y + 1.0, y + 2.1, z - .32, z + .32), ("WozekDach", x - .68, x + .38, y + 1.98, y + 2.1, z - .40, z + .40), ("WozekOparcie", x - .55, x - .38, y + 1.0, y + 1.40, z - .24, z + .24), ("WozekWidly", x + .56, x + 1.56, y, y + .26, z - .41, z + .41), ("WozekKarton", x + .96, x + 1.26, y + .26, y + .48, z - .16, z + .16)]


def np_cross(a, b):
    return V(a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def card_table(g, x, z, y):
    """Stolik nocnej zmiany: blat na beczce, przerwane rozdanie, żetony, kanapka, trzy siedziska."""
    r = random.Random(13); K.lathe(g, (x, y, z), [(0, .004), (.272, .004), (.285, .012), (.285, .034), (.270, .044), (.268, .235), (.285, .250), (.285, .272), (.268, .286), (.268, .480), (.285, .495), (.285, .517), (.268, .530), (.268, .690), (.285, .700), (.285, .715), (0, .716)], "bl_niebieska", 40, 1)
    t0 = y + .715; F.lathe(g, (x, t0, z), (0, 1, 0), [(0, 0), (.500, 0), (.516, .006), (.523, .022), (.516, .038), (.500, .044), (.466, .044)], "@drewno_ciemne", 56); K.lathe(g, (x, t0 + .042, z), [(.470, 0), (.470, .004), (0, .0045)], "tk_zielen", 44, 1); T = t0 + .047
    def card(a, b, yaw, h=0.0, face=None):
        c, s = math.cos(yaw), math.sin(yaw); Q = lambda u, w, e: V(x + a + u * c - w * s, T + h + e, z + b + u * s + w * c); up = V(0, 1, 0); g.poly([Q(-.031, -.044, .0012), Q(.031, -.044, .0012), Q(.031, .044, .0012), Q(-.031, .044, .0012)], "@papier" if face else "@bl_czerwona", up)
        if face:
            g.poly([Q(0, -.020, .0020), Q(.014, 0, .0020), Q(0, .020, .0020), Q(-.014, 0, .0020)], face, up); g.poly([Q(-.024, .026, .0020), Q(-.016, .026, .0020), Q(-.016, .038, .0020), Q(-.024, .038, .0020)], face, up)
        else:
            g.poly([Q(-.025, -.038, .0020), Q(.025, -.038, .0020), Q(.025, .038, .0020), Q(-.025, .038, .0020)], "@tk_krem", up); g.poly([Q(-.020, -.033, .0028), Q(.020, -.033, .0028), Q(.020, .033, .0028), Q(-.020, .033, .0028)], "@bl_czerwona", up)
    for i in range(5):
        card(-.150 + i * .075, 0, r.uniform(-.06, .06), 0, ("@bl_czerwona", "@bl_czarna")[i % 2])
    for k in range(3):                                                    # trzy ręce kart, w jednej pięć asów
        t = TAU * k / 3 + .55
        for i in range(5):
            q = (i - 2) * .22; card(.330 * math.cos(t) + .05 * math.cos(t + math.pi / 2) * (i - 2) * .8, .330 * math.sin(t) + .05 * math.sin(t + math.pi / 2) * (i - 2) * .8, t - math.pi / 2 + q, .001 * i, "@bl_czarna" if k == 1 else None)
    for i, (a, b, n) in enumerate(((.10, .17, 7), (.045, .20, 4), (.13, .115, 9), (-.17, .18, 5), (-.36, .02, 6), (.24, -.16, 3))):
        for j in range(n):
            o = (x + a + r.uniform(-.002, .002), T + j * .0085, z + b + r.uniform(-.002, .002)); K.lathe(g, o, [(0, 0), (.0200, 0), (.0212, .0015), (.0212, .0065), (.0200, .008), (0, .008)], ("bl_czerwona", "bl_niebieska", "zolty", "bl_biala", "tk_zielen", "bl_czarna")[(i + (j > n // 2)) % 6], 18, 1)
    o = V(x - .10, T, z - .24); hx(g, o[0] - .085, o[0] + .085, T, T + .004, o[2] - .065, o[2] + .065, "@papier", .001)              # kanapka stróża, która „sama się zjadła”
    for h, s, w, k in ((.004, "tk_musztarda", .058, .018), (.022, "tk_zielen", .064, .006), (.028, "bl_czerwona", .055, .009), (.037, "zolty", .062, .005), (.042, "tk_musztarda", .058, .020)):
        g.soft_hexa([[[V(o[0] + a * w, T + b, o[2] + c * w * .78) for c in (-1, 1)] for b in (h, h + k)] for a in (-1, 1)], "@" + s, b=.006)
    for a, b, s in ((.30, .16, "bl_biala"), (-.28, .27, "bl_mieta")):        # kubki
        q = V(x + a, T, z + b); K.lathe(g, q, [(0, 0), (.032, 0), (.036, .006), (.038, .075), (.035, .078), (.033, .070), (.032, .055), (0, .054)], s, 22, 2); K.tube(g, [q + V(.036, .062, 0), q + V(.062, .058, 0), q + V(.060, .026, 0), q + V(.036, .018, 0)], .0055, s, 8)
    sits = ((-.02, .86, 0), (.80, -.12, 1), (-.80, -.22, 2))
    for a, b, k in sits:
        o = V(x + a, y, z + b)
        if k == 0:                                                         # odwrócona skrzynka po owocach
            for i in range(3):
                for q in (-1, 1):
                    hx(g, o[0] - .22, o[0] + .22, y + .03 + i * .135, y + .14 + i * .135, o[2] + q * .155 - .009, o[2] + q * .155 + .009, "@drewno_jasne", .005); hx(g, o[0] + q * .21 - .009, o[0] + q * .21 + .009, y + .03 + i * .135, y + .14 + i * .135, o[2] - .15, o[2] + .15, "@drewno_jasne", .005)
            for i in range(4):
                hx(g, o[0] - .225 + i * .114, o[0] - .117 + i * .114, y + .425, y + .442, o[2] - .165, o[2] + .165, "@drewno_jasne", .005)
            f = Facade(g, V(o[0], y, o[2] + .165), V(0, 0, 1), 1, 0, 1, "@papier"); g.decal_on(f, 0, .08, .27, .27, 2, .03, .003, A)
            f = Facade(g, V(o[0], y, o[2] - .165), V(0, 0, -1), 1, 0, 1, "@papier"); g.decal_on(f, 0, .08, .27, .27, 2, .03, .003, A)
        elif k == 1:                                                       # stołek barowy przerobiony piłą
            K.lathe(g, o + V(0, .405, 0), [(0, 0), (.170, 0), (.182, .012), (.186, .045), (.172, .068), (.09, .076), (0, .074)], "bl_czerwona", 32, 3); K.lathe(g, o + V(0, .400, 0), [(.176, 0), (.190, .004), (.190, .018), (.176, .022)], "chrom", 32, 1)
            for i in range(4):
                t = TAU * i / 4 + .5; F.sweep(g, [o + V(.11 * math.cos(t), .41, .11 * math.sin(t)), o + V(.175 * math.cos(t), .015, .175 * math.sin(t))], .013, "@chrom", 9); g.ball(*(o + V(.175 * math.cos(t), .012, .175 * math.sin(t))), .019, .013, .019, "bl_czarna", 10, 6)
            K.tube(g, [o + V(.150 * math.cos(TAU * i / 24), .16, .150 * math.sin(TAU * i / 24)) for i in range(25)], .008, "chrom", 8, 1, None, False)
        else:                                                              # opona, na niej poduszka
            for j in range(2):
                K.lathe(g, o + V(0, .195 * j, 0), [(.150, .010), (.215, .002), (.262, .022), (.272, .070), (.272, .125), (.262, .172), (.215, .192), (.150, .184), (.140, .10), (.150, .010)], "guma", 36, 2)
                for i in range(20):
                    t = TAU * i / 20; d, e = V(math.cos(t), 0, math.sin(t)), V(-math.sin(t), 0, math.cos(t)); g.soft_hexa([[[o + V(0, .195 * j + h, 0) + d * q + e * m for m in (-.018, .018)] for h in (.050, .145)] for q in (.262, .280)], "@guma", b=.004)
            K.skin(g, K.rings([(o + V(0, h, 0), V(w, 0, 0), V(0, 0, w)) for h, w in ((.375, .05), (.385, .19), (.425, .225), (.465, .19), (.478, .06), (.476, .004))], 30, 3, .62), "tk_musztarda"); g.ball(*(o + V(0, .474, 0)), .020, .008, .020, "tk_bordo", 12, 6)
        g.boxes.append((f"Siedzisko{k}", o[0] - .20, o[0] + .20, y, y + .45, o[2] - .20, o[2] + .20))
    g.boxes.append(("StolikKarty", x - .42, x + .42, y, y + .76, z - .42, z + .42))


def not_a_tiger(g, x, z, y, w=.66, h=1.22, d=.42):
    """Wielka skrzynia (front w +Z), z której patrzy, macha ogonem i sięga po gości duży pomarańczowy chomik."""
    r = random.Random(7); g.box(x - w + .03, x + w - .03, y + .12, y + h - .02, z - d + .03, z + d - .03, "@czarny"); fr = "@drewno_ciemne"; wd = "@drewno_jasne"
    for q in (-1, 1):
        hx(g, x - w, x + w, y, y + .12, z + q * d * .62 - .05, z + q * d * .62 + .05, fr, .012)
    F_ = [Facade(g, V(x, y, z + d), V(0, 0, 1), 1, 0, 1, wd), Facade(g, V(x, y, z - d), V(0, 0, -1), 1, 0, 1, wd), Facade(g, V(x + w, y, z), V(1, 0, 0), 1, 0, 1, wd), Facade(g, V(x - w, y, z), V(-1, 0, 0), 1, 0, 1, wd)]
    n = 7; ph = (h - .12) / n
    for q, f in enumerate(F_):
        W = w if q < 2 else d - .02
        for i in range(n):
            v0, v1 = .12 + ph * i + .006, .12 + ph * (i + 1) - .006
            if q == 0 and i == 4:                                          # wygryziona deska
                for a, b in ((-W, -.36), (.36, W)):
                    F.rb(f, a, b, v0, v1, -.03, r.uniform(-.004, .004), wd, .007)
                for s_ in (-1, 1):
                    for k in range(4):
                        g.loft([(f.P(s_ * .37, v0 + ph * (k + .5) / 4 * .95, -.015), V(0, .016, 0), f.n * .012), (f.P(s_ * (.33 - .03 * r.random()), v0 + ph * (k + .5) / 4 * .95, -.012), V(0, .003, 0), f.n * .003)], "drewno_jasne", 8)
                continue
            if q == 0 and i == 0:                                          # dziura na łapę
                F.rb(f, -W, .10, v0, v1, -.03, 0, wd, .007); F.rb(f, .46, W, v0, v1, -.03, 0, wd, .007); continue
            F.rb(f, -W, W, v0, v1, -.03, r.uniform(-.004, .004), wd, .007)
        for a in (-W + .05, W - .05):
            F.rb(f, a - .05, a + .05, .12, h, -.004, .024, fr, .008)
            for i in range(n):
                F.lathe(g, f.P(a, .12 + ph * (i + .5), .024), f.n, [(.011, 0), (.009, .004), (0, .005)], "@stal", 10)
    for i in range(8):
        hx(g, x - w - .01 + i * (2 * w + .02) / 8 + .004, x - w - .01 + (i + 1) * (2 * w + .02) / 8 - .004, y + h, y + h + .028, z - d - .01, z + d + .01, wd, .006)
    for q in (-1, 1):
        hx(g, x - w - .02, x + w + .02, y + h + .024, y + h + .052, z + q * (d - .08) - .05, z + q * (d - .08) + .05, fr, .008)
    f = F_[0]; v = .12 + ph * 4.5
    for q in (-1, 1):                                                      # oczy z pionową źrenicą
        c = f.P(q * .125, v, -.022); g.ball(*c, .072, .052, .020, "zolty", 24, 14); g.ball(*(c + f.n * .013), .015, .044, .010, "czarny", 14, 10); g.ball(*(c + f.n * .020 + V(.014, .018, 0)), .009, .009, .004, "bl_biala", 10, 6); K.tube(g, [f.P(q * .030, v + .016, -.004), f.P(q * .110, v + .050, -.002), f.P(q * .215, v + .062, -.006)], [.010, .020, .010], "pomarancz", 10)
    pw = lambda u, h_, o: f.P(.28 + u, h_, o)                              # łapa na podłodze
    K.tube(g, [pw(0, .20, -.05), pw(0, .17, .06), pw(0, .10, .17), pw(0, .075, .25)], [.078, .086, .092, .088], lambda i, j: "bl_czarna" if i % 7 in (2, 3) and i < 16 else "pomarancz", 22, 7); g.ball(*pw(0, .070, .265), .112, .068, .100, "pomarancz", 26, 14)
    for i in range(4):
        u = -.078 + i * .052; g.ball(*pw(u, .052, .345 - .012 * abs(i - 1.5)), .034, .046, .048, "pomarancz", 16, 10); K.tube(g, [pw(u, .052, .380), pw(u, .046, .412), pw(u, .012, .430)], [.013, .010, .002], "kosc", 8, 3)
    t = F_[2]; F.lathe(g, t.P(-.10, .62, -.002), t.n, [(.100, 0), (.100, .014), (.078, .016), (.078, .002)], fr, 28); F.lathe(g, t.P(-.10, .62, .001), t.n, [(.078, 0), (0, .0005)], "@czarny", 24)
    K.tube(g, [t.P(-.10, .62, -.03), t.P(-.10, .60, .08), t.P(-.08, .48, .15), t.P(-.02, .40, .20), t.P(.05, .44, .24), t.P(.06, .54, .24)], [.038, .040, .040, .038, .036, .022], lambda i, j: "bl_czarna" if i % 6 in (2, 3) or i > 26 else "pomarancz", 16, 6)            # ogon
    F.rb(f, -.40, .06, .20, .60, .001, .010, "@drewno_jasne", .004); g.decal_on(f, -.17, .155, .46, .46, 0, -.03, .013, A)
    for a in (.20, .26, .32, .38):
        F.sweep(g, [f.P(a, .60, .004), f.P(a + .016, .48, .005), f.P(a + .010, .36, .004)], .0065, "@drewno_ciemne", 6)
    o = V(x - .28, y + h + .055, z + .02); K.lathe(g, o, [(0, 0), (.150, 0), (.160, .008), (.135, .085), (.126, .090), (.118, .084), (.120, .050), (0, .048)], "bl_niebieska", 32, 2)          # miska z rybą i nadgryziony but
    K.skin(g, K.rings([(o + V(-.15, .085, 0), V(0, .004, 0), V(0, 0, .004)), (o + V(-.10, .092, 0), V(0, .034, 0), V(0, 0, .022)), (o + V(0, .098, 0), V(0, .046, 0), V(0, 0, .030)), (o + V(.09, .092, 0), V(0, .020, 0), V(0, 0, .014)), (o + V(.12, .092, 0), V(0, .014, 0), V(0, 0, .008)), (o + V(.17, .100, 0), V(0, .044, 0), V(0, 0, .005))], 18, 4), "bl_blekit"); g.ball(*(o + V(-.10, .102, .020)), .010, .010, .006, "bl_biala", 10, 7); g.ball(*(o + V(-.10, .102, .026)), .005, .005, .003, "czarny", 8, 5)
    g.boxes.append(("NieTygrys", x - w - .02, x + w + .02, y, y + h + .05, z - d - .02, z + d + .02))


def closed_container(g, x0, x1, z0, z1, y, h, slot, cell):
    """Zamknięty kontener na kontenerze: blacha w fale, narożniki, drzwi z drągami i kłódką od +X."""
    g.box(x0, x1, y, y + h, z0, z1, slot); s6 = "@stal"
    for z, s in ((z0, -1), (z1, 1)):
        n = round((x1 - x0) / .28)
        for i in range(n):
            u = x0 + (x1 - x0) * (i + .5) / n; g.soft_hexa([[[V(u + e * (.10 if k == 0 else .05), v, z + s * (.0 if k == 0 else .035)) for k in (0, 1)] for v in (y + .14, y + h - .14)] for e in (-1, 1)], slot, b=.004)
    for z in (z0, z1):
        for x in (x0, x1):
            hx(g, x - .06, x + .06, y, y + h, z - .06, z + .06, slot, .010)
            for v in (0, h - .12):
                hx(g, x - .085, x + .085, y + v, y + v + .12, z - .085, z + .085, s6, .012)
        for v in (0, h - .10):
            hx(g, x0, x1, y + v, y + v + .10, z - .05, z + .05, slot, .010)
    f = Facade(g, V(x1, y, (z0 + z1) / 2), V(1, 0, 0), 1, 0, 1, slot); w = (z1 - z0) / 2 - .07
    for q in (-1, 1):
        F.rb(f, min(q * .01, q * w), max(q * .01, q * w), .10, h - .10, .0, .045, slot, .012); F.rb(f, min(q * .10, q * (w - .10)), max(q * .10, q * (w - .10)), .24, h - .24, .043, .056, slot, .010)
        for u in (.24, .78):
            F.sweep(g, [f.P(q * w * u, .06, .085), f.P(q * w * u, h - .06, .085)], .016, s6, 9)
            for v in (.16, h * .5, h - .16):
                F.rb(f, q * w * u - .035, q * w * u + .035, v - .03, v + .03, .045, .095, s6, .006)
            F.sweep(g, [f.P(q * w * u, .92, .095), f.P(q * w * u - q * .26, .90, .105)], .014, s6, 8)
    F.rb(f, -.045, .045, .76, .86, .09, .135, "@zloto", .010); F.sweep(g, [f.P(-.028, .86, .11), f.P(-.028, .91, .11), f.P(.028, .91, .11), f.P(.028, .86, .11)], .010, "@chrom", 8, .02)
    g.decal_on(f, 0, 1.05, .80, .80, 6, 0, .100, A); k = Facade(g, V((x0 + x1) / 2 + .3, y, z0 - .038), V(0, 0, -1), 1, 0, 1, slot); g.decal_on(k, 0, .22, 1.75, 1.75, cell, 0, .004, A)
    g.boxes.append(("KontenerGora", x0, x1, y, y + h, z0, z1))


def gull(g, x, y, z, yaw=0.0, k=1.0):
    """Mewa. Ma czapkę strażnika i pretensje."""
    a = math.radians(yaw); c, s = math.cos(a), math.sin(a); P = lambda u, v, w=0.0: V(x + (u * c + w * s) * k, y + v * k, z + (-u * s + w * c) * k); R = lambda u, v, h, w: (P(u, v), V(0, h * k, 0), V(w * s, 0, w * c) * k)
    K.skin(g, K.rings([R(-.20, .150, .008, .012), R(-.15, .150, .030, .036), R(-.06, .150, .068, .066), R(.03, .160, .078, .072), R(.10, .190, .062, .056), R(.13, .215, .036, .034), R(.145, .22, .008, .008)], 22, 4), "bl_biala"); K.tube(g, [P(.08, .20), P(.115, .26), P(.125, .31)], [.050, .038, .036], "bl_biala", 16, 5); g.ball(*P(.130, .325), .050 * k, .046 * k, .046 * k, "bl_biala", 20, 12)
    K.tube(g, [P(.165, .322), P(.215, .316), P(.238, .296)], [.017, .013, .004], "zolty", 12, 5); g.ball(*P(.224, .300), .006 * k, .006 * k, .010 * k, "bl_czerwona", 8, 5)
    for q in (-1, 1):
        g.ball(*P(.150, .336, q * .034), .013 * k, .013 * k, .013 * k, "zolty", 12, 8); g.ball(*P(.157, .336, q * .042), .006 * k, .007 * k, .006 * k, "czarny", 8, 6); K.tube(g, [P(.168, .344, q * .030), P(.140, .357, q * .042)], [.006, .005], "tk_szary", 6)
        K.skin(g, K.rings([(P(.08, .185, q * .062), V(0, .030, 0) * k, V(s, 0, c) * .010 * k), (P(0, .180, q * .076), V(0, .052, 0) * k, V(s, 0, c) * .014 * k), (P(-.12, .165, q * .062), V(0, .034, 0) * k, V(s, 0, c) * .012 * k), (P(-.20, .150, q * .038), V(0, .016, 0) * k, V(s, 0, c) * .008 * k)], 14, 4), "tk_szary"); K.tube(g, [P(-.16, .158, q * .048), P(-.25, .145, q * .024)], [.016, .004], "bl_czarna", 8)
        F.sweep(g, [P(.0, .10, q * .030), P(.012, .01, q * .034)], .007 * k, "@pomarancz", 7)
        for e in (-.35, 0, .35):
            F.sweep(g, [P(.012, .006, q * .034), P(.060, .004, q * .034 + e * .06)], .005 * k, "@pomarancz", 5)


def shredder(g, x, z, y):
    """Niszczarka po bardzo pracowitym poniedziałku: kosz przepełniony paskami."""
    r = random.Random(5); K.skin(g, K.rings([(V(x, y + h, z), V(a, 0, 0), V(0, 0, b)) for h, a, b in ((.004, .15, .11), (.012, .165, .125), (.20, .180, .138), (.44, .195, .150), (.455, .198, .152))], 32, 2, .5), "bl_niebieska", True, None, True)
    hx(g, x - .225, x + .225, y + .47, y + .60, z - .165, z + .165, "@bl_czarna", .030); hx(g, x - .150, x + .150, y + .598, y + .604, z - .014, z + .014, "@czarny", .001); g.ball(x + .175, y + .600, z + .08, .012, .008, .012, "bl_czerwona", 10, 6); g.ball(x + .175, y + .600, z + .04, .012, .008, .012, "tk_zielen", 10, 6)
    g.poly([V(x - .105, y + .60, z), V(x + .105, y + .60, z), V(x + .112, y + .76, z + .03), V(x - .100, y + .77, z + .03)], "@papier", V(0, 0, 1)); g.poly([V(x - .105, y + .60, z), V(x + .105, y + .60, z), V(x + .112, y + .76, z + .03), V(x - .100, y + .77, z + .03)], "@papier", V(0, 0, -1))
    for i in range(4):
        F.sweep(g, [V(x - .080, y + .64 + i * .026, z + .012 + i * .004), V(x + (.08 if i % 2 else .03), y + .64 + i * .026, z + .012 + i * .004)], .0022, "@czarny", 4)
    f = Facade(g, V(x, y, z + .165), V(0, 0, 1), 1, 0, 1, "@bl_czarna"); g.decal_on(f, 0, .455, .16, .16, 4, 0, .004, A)
    for i in range(90):                                                   # paski
        t = r.uniform(0, TAU); q = r.uniform(.12, .42) if i > 30 else r.uniform(.13, .19); o = V(x + q * math.cos(t), y + (.004 + .10 * max(0, .36 - q) if i > 30 else .455), z + q * math.sin(t) * .85); d = V(r.uniform(-1, 1), r.uniform(.0, .7), r.uniform(-1, 1)); K.strand(g, o + V(0, .006, 0), d, r.uniform(.07, .15), .0055, ("papier", "papier", "tk_krem", "bl_roz")[i % 4], .75, None, 4, .25)
    g.boxes.append(("Niszczarka", x - .22, x + .22, y, y + .60, z - .17, z + .17))


def puddle(g, x, z, y, r, seed=1):
    """Kałuża po przypływie z gumową kaczką."""
    q = random.Random(seed); a, b = q.uniform(0, 6), q.uniform(0, 6); ring = lambda f, h: [V(x + math.cos(t) * r * f * (1 + .16 * math.sin(2 * t + a) + .08 * math.sin(3 * t + b)), y + h, z + math.sin(t) * r * f * .72 * (1 + .12 * math.sin(3 * t + a))) for t in (TAU * i / 40 for i in range(40))]
    K.skin(g, [ring(1.0, .003), ring(.95, .007), ring(.5, .008), ring(.01, .008)], "lustro", True, V(x, y - 1, z))


def duck(g, x, y, z, yaw=0.0, k=1.0, hat=None):
    a = math.radians(yaw); c, s = math.cos(a), math.sin(a); P = lambda u, v, w=0.0: V(x + (u * c + w * s) * k, y + v * k, z + (-u * s + w * c) * k); R = lambda u, v, h, w: (P(u, v), V(0, h * k, 0), V(w * s, 0, w * c) * k)
    K.skin(g, K.rings([R(-.095, .075, .006, .008), R(-.080, .068, .020, .026), R(-.045, .046, .040, .048), R(.010, .044, .044, .056), R(.050, .048, .036, .044), R(.072, .050, .010, .012)], 24, 4), "zolty"); g.ball(*P(.035, .112), .040 * k, .038 * k, .038 * k, "zolty", 22, 13); g.ball(*P(.078, .106), .020 * k, .008 * k, .020 * k, "pomarancz", 14, 8)
    for q in (-1, 1):
        g.ball(*P(.062, .124, q * .020), .009 * k, .010 * k, .008 * k, "bl_biala", 10, 7); g.ball(*P(.069, .124, q * .022), .004 * k, .006 * k, .004 * k, "czarny", 8, 6); g.ball(*P(-.015, .056, q * .050), .036 * k, .022 * k, .012 * k, "zolty", 14, 9)


def worms(g, x, z, y, n, seed, slot="sznur"):
    """Rozsypana słoma z pak."""
    r = random.Random(seed)
    for i in range(n):
        t, q = r.uniform(0, TAU), r.random() ** .6 * .42; K.strand(g, V(x + q * math.cos(t), y + .006, z + q * math.sin(t)), V(r.uniform(-1, 1), .12, r.uniform(-1, 1)), r.uniform(.06, .15), .0045, slot, .10, None, 4, .4)
