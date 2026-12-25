"""Klocki chłodni „Biegun” (missions_port.chlodnia, dressing.more_chlodnia): tuńczyki na szynie, robotnik w bryle lodu, waga, palety w folii..."""
import math
import os
import random
import sys

import fittings as F
from geo import Facade, V

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture"))
import skin as K

A = "chlodnia"
TAU = math.tau


def tuna(g, o, k=1.0):
    """Zamrożony tuńczyk na haku za ogon; o = hak, bok w osi Z. Ciemny grzbiet (+X), srebrny bok, jasny brzuch (-X)."""
    P = lambda x, y, z=0.0: V(o[0] + x * k, o[1] + y * k, o[2] + z * k); n = 32
    prof = K.cat([(-.15, .016, .024, 0), (-.22, .022, .030, 0), (-.32, .048, .042, .002), (-.46, .098, .072, .004), (-.64, .150, .104, .006), (-.82, .176, .122, .004), (-.98, .170, .118, 0), (-1.12, .138, .098, -.002), (-1.24, .088, .066, -.006), (-1.32, .040, .032, -.008), (-1.345, .012, .010, -.008)], 4)
    R = [[P(c + w * math.cos(TAU * j / n), y, d * math.sin(TAU * j / n)) for j in range(n)] for y, w, d, c in prof]
    def col(i, j):
        t = abs(((j + .5) / n + .5) % 1 - .5) * 2; return "ryba_grzbiet" if t < .42 else "ryba_bok" if t < .72 else "ryba_brzuch"
    K.skin(g, R, col, True, None)
    def fin(pts, sl, d=.010, z=0.0, lean=0.0):                          # płetwa: soczewkowaty przekrój, ostra krawędź
        q = K.cat([(*p, 0) for p in pts], 5, True)[:, :2]; c = q.mean(0)
        for s in (-1, 1):
            K.skin(g, [[P(c[0] + (a - c[0]) * f, c[1] + (b - c[1]) * f, z + lean * (a - c[0]) + s * d * (1 - f * f)) for a, b in q] for f in (1.0, .8, .5, .02)], sl, True, P(c[0], c[1], z - s * .5))
    fin([(.0, -.21), (.085, -.10), (.19, .05), (.245, .13), (.15, .04), (.05, -.05), (0, -.085), (-.05, -.05), (-.15, .04), (-.245, .13), (-.19, .05), (-.085, -.10)], "ryba_grzbiet", .013)
    fin([(.12, -.80), (.20, -.68), (.275, -.52), (.215, -.56), (.135, -.60)], "ryba_grzbiet"); fin([(.10, -.55), (.17, -.45), (.235, -.30), (.175, -.38), (.095, -.46)], "zolty"); fin([(-.10, -.54), (-.17, -.44), (-.235, -.29), (-.175, -.37), (-.095, -.45)], "zolty")
    for i in range(5):                                                  # żółte płetewki przy ogonie
        for s in (-1, 1):
            x = s * (.068 - i * .011); fin([(x, -.40 + i * .034), (x + s * .036, -.352 + i * .034), (x + s * .004, -.366 + i * .034)], "zolty", .005)
    for s in (-1, 1):
        F.sweep(g, [P(.128, -1.00, s * .070), P(.06, -1.035, s * .108), P(-.02, -1.045, s * .117), P(-.10, -1.02, s * .098)], .0055 * k, "@ryba_grzbiet", 6)                     # skrzela
        F.sweep(g, [P(-.018, -1.342, s * .008), P(-.050, -1.285, s * .046), P(-.062, -1.235, s * .068)], .0045 * k, "@czarny", 6)                                                       # pysk w podkówkę
        g.ball(*P(.030, -1.195, s * .078), .034 * k, .034 * k, .014 * k, "bl_biala", 20, 12); g.ball(*P(.030, -1.200, s * .0895), .019 * k, .019 * k, .006 * k, "czarny", 16, 9); g.ball(*P(.037, -1.190, s * .0955), .006 * k, .006 * k, .003 * k, "bl_biala", 8, 6)
        F.sweep(g, [P(-.004, -1.172, s * .092), P(.034, -1.158, s * .090), P(.068, -1.176, s * .078)], .008 * k, "@ryba_grzbiet", 7)                                                        # znudzona powieka
        q = [(.045, -1.0), (.020, -.86), (-.012, -.68), (-.030, -.86), (-.020, -.99)]; q = K.cat([(*p, 0) for p in q], 5, True)[:, :2]; c = q.mean(0); K.skin(g, [[P(c[0] + (a - c[0]) * f, c[1] + (b - c[1]) * f, s * (.112 + .030 * (b + 1.0) / .32 + .010 * (1 - f * f))) for a, b in q] for f in (1.0, .7, .02)], "ryba_grzbiet", True, P(c[0], c[1], 0))
    rr = random.Random(7)
    for i in range(9):                                                  # sopelki pod pyskiem i na płetwach
        x, y, z = [(-.01, -1.345, 0), (.02, -1.33, .02), (-.03, -1.33, -.02), (.24, -.54, 0), (.21, -.56, 0), (-.20, -.36, 0), (.20, -.37, 0), (.22, .09, 0), (-.22, .09, 0)][i]; L = rr.uniform(.05, .12); F.lathe(g, P(x, y, z), (0, -1, 0), [(.011 * k, -.012), (.008 * k, L * .4 * k), (.003 * k, L * .8 * k), (0, L * k)], "@lod", 8)
    F.sweep(g, [P(0, .16), P(.022, .07), P(.030, -.09), P(-.018, -.165), P(-.055, -.11)], .011 * k, "@chrom", 9)
    c = [P(.052 * math.cos(TAU * i / 14), -.245, .050 * math.sin(TAU * i / 14)) for i in range(15)]; F.sweep(g, c, .005 * k, "@sznur", 6)
    for s in (-1, 1):                                                   # metka z ceną
        f = Facade(g, P(-.03, -.31, s * .072), V(0, 0, s), 1, 0, 1, "@papier"); F.rb(f, -.05, .05, -.055, .045, -.002, .002, "@papier", .001); g.decal_on(f, 0, -.055, .09, .09, 12, .05, .0035, A)


def meat_rail(g, x0, x1, z, y, h, xs):
    """Dwuteowa szyna pod sufitem z wózkami na rolkach."""
    g.box(x0, x1, y + .10, y + .118, z - .045, z + .045, "@stal"); g.box(x0, x1, y, y + .016, z - .045, z + .045, "@stal"); g.box(x0, x1, y + .016, y + .10, z - .008, z + .008, "@stal")
    for i in range(4):
        x = x0 + .15 + (x1 - x0 - .3) * i / 3; g.box(x - .02, x + .02, y + .118, h, z - .02, z + .02, "@stal"); g.box(x - .06, x + .06, h - .012, h, z - .06, z + .06, "@stal")
    for x in xs:
        for s in (-1, 1):
            for q in (-.045, .045):
                F.lathe(g, V(x + q, y + .038, z + s * .012), (0, 0, s), [(.022, 0), (.022, .020), (0, .022)], "@bl_czerwona", 14)
            g.box(x - .07, x + .07, y - .05, y + .055, *sorted((z + s * .050, z + s * .058)), "@chrom")
        F.lathe(g, V(x, y - .11, z), (0, 1, 0), [(0, 0), (.020, 0), (.020, .06), (.010, .07)], "@chrom", 14)


def ice_man(g, x, z, y, yaw=-90.0):
    """Bryła lodu z robotnikiem w środku. Kciuk w górę, zegarek stanął. Przód po obrocie yaw."""
    a = math.radians(yaw); c, s_ = math.cos(a), math.sin(a); P = lambda u, v, w: V(x + u * c + w * s_, y + v, z - u * s_ + w * c); U, W = V(c, 0, -s_), V(s_, 0, c)
    E = lambda u, v, w, a_, b_: (P(u, v, w), U * a_, W * b_)
    for q in (-1, 1):
        g.loft([E(q * .105, .13, .02, .075, .13), E(q * .105, .20, .01, .080, .125), E(q * .105, .27, -.01, .065, .070)], "sk_braz", 18)
        g.loft([E(q * .100, .24, -.01, .085, .090), E(q * .105, .45, 0, .095, .100), E(q * .085, .66, 0, .115, .125)], "bl_niebieska", 20)
    g.loft([E(0, .58, 0, .175, .150), E(0, .74, .02, .215, .195), E(0, .90, .02, .205, .185), E(0, 1.04, 0, .175, .150), E(0, 1.10, 0, .10, .09)], "bl_niebieska", 26)
    g.loft([E(0, .93, 0, .212, .180), E(0, 1.05, 0, .200, .160), E(0, 1.13, 0, .120, .100)], "bl_czerwona", 26)
    for q in (-1, 1):
        F.sweep(g, [P(q * .10, 1.12, .07), P(q * .115, .98, .175), P(q * .10, .86, .205)], .020, "@bl_niebieska", 8); g.ball(*P(q * .10, .90, .208), .020, .020, .020, "zolty", 12, 8)
    g.snake([P(-.19, 1.04, 0), P(-.30, .88, .02), P(-.28, .70, .06)], [.066, .060, .050], "bl_czerwona", 14); g.ball(*P(-.28, .64, .07), .052, .060, .050, "skora_twarz", 16, 10)
    g.snake([P(.19, 1.04, 0), P(.32, .92, .08), P(.30, 1.02, .22)], [.066, .060, .050], "bl_czerwona", 14); g.ball(*P(.30, 1.07, .25), .055, .058, .048, "skora_twarz", 16, 10); g.snake([P(.29, 1.10, .25), P(.285, 1.19, .25)], [.022, .020], "skora_twarz", 10)      # kciuk
    g.ball(*P(0, 1.30, .0), .168, .185, .165, "skora_twarz", 26, 16); g.ball(*P(0, 1.31, .185), .058, .048, .052, "bl_roz", 16, 10)
    for q in (-1, 1):
        g.snake([P(q * .015, 1.255, .185), P(q * .075, 1.245, .180), P(q * .135, 1.265, .135)], [.030, .030, .010], "tk_braz", 12); g.ball(*P(q * .062, 1.395, .145), .036, .040, .022, "bl_biala", 14, 9); g.ball(*P(q * .055, 1.392, .166), .014, .017, .007, "czarny", 10, 7)
        g.ball(*P(q * .172, 1.31, -.01), .026, .040, .030, "skora_twarz", 10, 7)
    F.lathe(g, P(0, 1.42, 0), (0, 1, 0), [(.19, 0), (.205, .004), (.20, .018), (.180, .022), (.172, .070), (.130, .125), (.060, .150), (0, .154)], "@zolty", 28)
    r = random.Random(4); w, d, h = .56, .42, 1.92                       # lód: przejrzysta, krzywo ociosana bryła
    K.ice_block(g, x - (d if abs(s_) > .5 else w), x + (d if abs(s_) > .5 else w), y + .03, y + h, z - (w if abs(s_) > .5 else d), z + (w if abs(s_) > .5 else d), "bryla_lodu", 9, .05)
    for i in range(26):                                                 # pęcherzyki powietrza lecą od ust
        g.ball(*P(r.uniform(-.42, .42), r.uniform(.3, 1.8), r.uniform(.10, .32)), *(r.uniform(.006, .017),) * 3, "szron", 8, 6)
    for i in range(6):
        g.ball(*P(.10 + .02 * math.sin(i * 1.7), 1.30 + i * .085, .24), *(.010 + .003 * i,) * 3, "szron", 10, 7)
    for pts in ([(-.40, 1.70), (-.30, 1.52), (-.36, 1.36), (-.22, 1.20)], [(-.30, 1.52), (-.18, 1.48)], [(.42, .62), (.30, .50), (.36, .34)], [(.30, .50), (.20, .54), (.16, .44)]):       # pęknięcia
        F.sweep(g, [P(a, b, .385) for a, b in pts], .0040, "@szron", 5)
    for i in range(15):
        t = TAU * i / 15; q = r.uniform(.10, .19); g.ball(*P(math.cos(t) * (w + .02), .01 + q * .18, math.sin(t) * (d + .03)), q, q * .42, q * .9, "szron", 14, 8)
    top = [[P(math.cos(TAU * j / 22) * w * f * (1 + .10 * math.sin(3 * TAU * j / 22)), h + b, math.sin(TAU * j / 22) * d * f * (1 + .08 * math.cos(4 * TAU * j / 22))) for j in range(22)] for f, b in ((.93, -.09), (.99, -.02), (.90, .045), (.55, .075), (.02, .085))]; K.skin(g, top, "szron", True, P(0, h - .2, 0))       # czapa śniegu
    for i in range(12):
        t = TAU * i / 12 + .2; L = r.uniform(.06, .20); F.lathe(g, P(math.cos(t) * w * .97, h - .07, math.sin(t) * d * .97), (0, -1, 0), [(.022, -.02), (.016, L * .4), (.006, L * .8), (0, L)], "@szron", 8)
    f = Facade(g, P(0, .22, .455), W, 1, 0, 1, "@stal"); F.rb(f, -.16, .16, -.055, .055, 0, .014, "@zloto", .006); F.rb(f, -.13, .13, .008, .020, .014, .016, "@czarny", .001); F.rb(f, -.09, .09, -.022, -.010, .014, .016, "@czarny", .001)      # mosiężna tabliczka jak w muzeum
    g.boxes.append(("BrylaLodu", x - .46, x + .46, y, y + 1.95, z - .60, z + .60))


def fish_crate(g, x, z, y, yaw=0.0, full=True, seed=1, slot="@bl_niebieska"):
    """Skrzynka na ryby z lodem: 0,60 x 0,40 x 0,22 m."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); P = lambda u, v, w: V(x + u * c + w * s, y + v, z - u * s + w * c); hx = lambda u0, u1, v0, v1, w0, w1, sl, b=.006: g.soft_hexa([[[P(u, v, w) for w in (w0, w1)] for v in (v0, v1)] for u in (u0, u1)], sl, b=b)
    hx(-.30, .30, 0, .02, -.20, .20, slot)
    for q in (-1, 1):
        hx(*sorted((q * .28, q * .30)), .02, .20, -.20, .20, slot); hx(-.30, .30, .02, .20, *sorted((q * .18, q * .20)), slot); hx(-.315, .315, .185, .22, *sorted((q * .185, q * .215)), slot); hx(*sorted((q * .285, q * .315)), .185, .22, -.215, .215, slot)
        hx(*sorted((q * .301, q * .306)), .12, .16, -.06, .06, "@bl_czarna", .002)
    if not full:
        return
    r = random.Random(seed)
    for i in range(26):
        g.ball(*P(r.uniform(-.25, .25), .16 + r.uniform(0, .02), r.uniform(-.15, .15)), r.uniform(.028, .045), .028, r.uniform(.028, .042), ("szron", "lod")[i % 4 == 3], 7, 5)
    for i in range(4):
        u, a = -.18 + i * .12, r.uniform(-.2, .2); F_ = lambda t, v, w=0.0: P(u + a * t * .15, v, -.15 + t * .30 + w); sl = ("ryba_bok", "ryba_grzbiet", "bl_roz", "ryba_bok")[i]
        g.loft([(F_(0, .20), V(.006, 0, 0), V(0, .008, 0)), (F_(.12, .205), V(.022, 0, 0), V(0, .024, 0)), (F_(.45, .21), V(.034, 0, 0), V(0, .034, 0)), (F_(.80, .205), V(.016, 0, 0), V(0, .018, 0)), (F_(.92, .205), V(.006, 0, 0), V(0, .008, 0))], sl, 12)
        g.poly([F_(.90, .206), F_(1.08, .215) + V(.045, 0, 0), F_(1.0, .21), F_(1.08, .215) - V(.045, 0, 0)], "@" + sl, V(0, 1, 0)); g.ball(*(F_(.10, .222) + V(.012, 0, 0)), .006, .006, .006, "czarny", 7, 5)


def box(g, x0, x1, y0, y1, z0, z1, cell, side, r, slot="@karton", atlas=A):
    """Karton z klapami, taśmą i nadrukiem na wskazanym boku (-x, +x, -z, +z)."""
    g.soft_hexa([[[V(a, b, c) for c in (z0, z1)] for b in (y0, y1)] for a in (x0, x1)], slot, b=.012); n = {"-x": V(-1, 0, 0), "+x": V(1, 0, 0), "-z": V(0, 0, -1), "+z": V(0, 0, 1)}[side]; o = V((x0 + x1) / 2, 0, (z0 + z1) / 2); along = abs(n[0]) > .5
    o = o + n * ((x1 - x0) if along else (z1 - z0)) / 2; f = Facade(g, V(o[0], y0, o[2]), n, 1, 0, 1, slot); w, h = (z1 - z0) if along else (x1 - x0), y1 - y0; k = min(w * .62, h * .74)
    g.decal_on(f, r.uniform(-.02, .02), h * .10, k, k, cell, r.uniform(-.05, .05), .0025, atlas); F.rb(f, -.028, .028, h - .075, h + .001, 0, .003, "@tasma", .001); F.rb(f, w / 2 - .055, w / 2 - .025, h - .10, h - .05, 0, .002, "@bl_czerwona", .001)
    c = (z0 + z1) / 2 if along else (x0 + x1) / 2; g.box(*((x0 + .01, x1 - .01) if along else (c - .028, c + .028)), y1, y1 + .003, *((c - .028, c + .028) if along else (z0 + .01, z1 - .01)), "@tasma", "d")
    for q in (-1, 1):                                                   # szpara między klapami
        g.box(*((x0 + .012, x1 - .012) if along else (c + q * .030 - .001, c + q * .030 + .001)), y1, y1 + .0015, *((c + q * .030 - .001, c + q * .030 + .001) if along else (z0 + .012, z1 - .012)), "@drewno_ciemne", "d")


def foam_box(g, x0, x1, y0, y1, z0, z1, cell, r):
    """Styropianowa skrzynka na ryby z niebieską taśmą, front w -X."""
    g.soft_hexa([[[V(a, b, c) for c in (z0, z1)] for b in (y0, y1 - .055)] for a in (x0, x1)], "@bl_biala", b=.022); g.soft_hexa([[[V(a, b, c) for c in (z0 - .008, z1 + .008)] for b in (y1 - .058, y1)] for a in (x0 - .008, x1 + .008)], "@bl_biala", b=.020); m = (z0 + z1) / 2
    f = Facade(g, V(x0, y0, m), V(-1, 0, 0), 1, 0, 1, "@bl_biala"); k = min((z1 - z0) * .5, (y1 - y0) * .62); g.decal_on(f, -.03, .02, k, k, cell, r.uniform(-.04, .04), .0025, A)
    F.rb(f, (z1 - z0) / 2 - .10, (z1 - z0) / 2 - .055, 0, y1 - y0, .006, .010, "@bl_niebieska", .001)


def wrapped_pallet(g, x, z, y, h=1.35, seed=1, w=.58, d=.40):
    """Paleta z opisanymi kartonami w folii stretch: narożniki, taśma, luźny koniec folii."""
    from missions_port import pallet
    pallet(g, x, z, y, w, d); r = random.Random(seed); n = max(2, round((h - .14) / .32)); k = (h - .14) / n
    for i in range(n):
        for a in range(3):
            for b in range(2):
                if i == n - 1 and (a, b) == (2, 1):
                    continue
                q = r.uniform(-.008, .008); x0 = x - w + .02 + a * (2 * w - .04) / 3; z0 = z - d + .02 + b * (2 * d - .04) / 2
                box(g, x0 + .005 + q, x0 + (2 * w - .04) / 3 - .005 + q, y + .13 + i * k, y + .13 + (i + 1) * k - .005, z0 + .005, z0 + (2 * d - .04) / 2 - .005, (8, 9, 12, 6)[(i * 2 + a + seed) % 4], ("-z", "+z")[b], r)
    e, y0, y1 = .012, y + .125, y + h - .02
    W_ = [(-1, 1), (1, 1), (1, -1), (-1, -1)]
    for i, (a, b) in enumerate(zip(W_, W_[1:] + W_[:1])):                 # folia: jedna gładka warstwa, na niej skośne zakładki
        A_, B_ = V(x + a[0] * (w + e), 0, z + a[1] * (d + e)), V(x + b[0] * (w + e), 0, z + b[1] * (d + e)); nn = V((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2); g.poly([A_ + V(0, y0, 0), B_ + V(0, y0, 0), B_ + V(0, y1, 0), A_ + V(0, y1, 0)], "@folia_stretch", nn)
        for j in range(5):
            v = y0 + .02 + j * (y1 - y0) / 5; o = nn * .003; t = .055 if i % 2 else -.055; g.poly([A_ + V(0, v, 0) + o, B_ + V(0, v + t, 0) + o, B_ + V(0, v + t + .035, 0) + o, A_ + V(0, v + .030, 0) + o], "@folia_stretch", nn); g.poly([A_ + V(0, v, 0) + o * 1.5, B_ + V(0, v + t, 0) + o * 1.5, B_ + V(0, v + t + .006, 0) + o * 1.5, A_ + V(0, v + .006, 0) + o * 1.5], "@szron", nn)
    for sx in (-1, 1):
        for sz in (-1, 1):                                              # tekturowe narożniki
            g.box(*sorted((x + sx * (w + .004), x + sx * (w - .05))), y + .14, y1, *sorted((z + sz * (d + .002), z + sz * (d + .008))), "@papier", "d"); g.box(*sorted((x + sx * (w + .002), x + sx * (w + .008))), y + .14, y1, *sorted((z + sz * (d + .004), z + sz * (d - .05))), "@papier", "d")
    f = Facade(g, V(x + w + .016, y + .62, z), V(1, 0, 0), 1, 0, 1, "@papier"); F.rb(f, -.13, .13, -.09, .09, 0, .003, "@papier", .001); g.decal_on(f, 0, -.085, .17, .17, 14, .03, .004, A)
    g.boxes.append((f"PaletaFolia{seed}", x - w, x + w, y, y + h, z - d, z + d))


def lockers(g, x0, z, y, n=3, w=.38, slots=("@bl_niebieska", "@bl_blekit", "@bl_czerwona")):
    """Szafki BHP przy ścianie (front w -Z). Środkowa otwarta: kurtka, zdjęcie Romana, termos; na górze kaski."""
    D, H = .42, 1.86; hx = lambda a, b, c, d_, e, f_, sl, k=.008: g.soft_hexa([[[V(p, q, r_) for r_ in (e, f_)] for q in (c, d_)] for p in (a, b)], sl, b=k)
    hx(x0 - .01, x0 + n * w + .01, y + .06, y + .10, z - D - .005, z, "@stal"); hx(x0 - .012, x0 + n * w + .012, y + H - .02, y + H + .015, z - D - .010, z, "@stal")
    for i in range(n + 1):
        a = x0 + i * w; hx(a - .010, a + .010, y + .10, y + H - .02, z - D, z, slots[0] if i in (0,) else slots[min(i, n - 1) % 3], .003)
        for q in (z - D + .05, z - .05):
            g.box(a - .016, a + .016, y, y + .06, q - .016, q + .016, "@bl_czarna")
    g.box(x0, x0 + n * w, y + .10, y + H - .02, z - .012, z, "@stal")
    for i in range(n):
        a, b = x0 + i * w + .010, x0 + (i + 1) * w - .010; sl = slots[i % 3]; c = (a + b) / 2
        if i != 1:
            f = Facade(g, V(c, y, z - D), V(0, 0, -1), 1, 0, 1, sl)
        else:                                                             # drzwi odchylone o 100 stopni na lewym zawiasie
            t = math.radians(100); f = Facade(g, V(b, y, z - D) + V(math.sin(t - math.pi / 2) * 0, 0, 0) + V(-math.cos(t) * (b - a) / 2, 0, -math.sin(t) * (b - a) / 2) * 1.0, V(-math.sin(t), 0, math.cos(t)) * 1.0, 1, 0, 1, sl)
        hw = (b - a) / 2
        F.rb(f, -hw, hw, .105, H - .025, -.010, .012, sl, .008); F.rb(f, -hw + .030, hw - .030, .16, 1.38, .010, .017, sl, .006); F.rb(f, -hw + .030, hw - .030, 1.42, H - .06, .010, .017, sl, .006)
        for j in range(5):                                                # żaluzje wentylacji
            F.rb(f, -.090, .090, 1.63 + j * .034, 1.645 + j * .034, .016, .024, "@bl_czarna" if j % 2 == 9 else sl, .003); F.rb(f, -.090, .090, 1.622 + j * .034, 1.632 + j * .034, .016, .0185, "@czarny", .001)
        F.rb(f, hw - .075, hw - .045, .90, 1.08, .016, .024, "@stal", .004); F.sweep(g, [f.P(hw - .060, .95, .022), f.P(hw - .060, .96, .050), f.P(hw - .060, 1.03, .050), f.P(hw - .060, 1.04, .022)], .008, "@chrom", 8); F.lathe(g, f.P(hw - .060, .885, .020), f.n, [(.016, 0), (.016, .016), (0, .018)], "@zloto", 16)
        F.rb(f, -.085, .055, 1.465, 1.545, .017, .021, "@papier", .001)
        if i == 0:
            g.decal_on(f, -.015, 1.10, .22, .22, 1, .12, .019, A)
        elif i == 2:
            g.decal_on(f, -.03, .98, .24, .24, 9, -.10, .019, A); g.decal_on(f, .03, .30, .20, .20, 3, .16, .019, A)
        if i == 1:                                                        # w środku
            bk = Facade(g, f.P(0, 0, -.010), -f.n, 1, 0, 1, sl); F.rb(bk, -hw, hw, .105, H - .025, -.004, .004, sl, .003); F.rb(bk, -.10, .10, 1.28, 1.56, .003, .012, "@chrom", .006); g.decal_on(bk, 0, .86, .24, .24, 9, .08, .006, A)            # wnętrze drzwi: lusterko i idol
            F.sweep(g, [bk.P(-.12, .55, .004), bk.P(-.12, .54, .045), bk.P(.12, .54, .045), bk.P(.12, .55, .004)], .007, "@chrom", 7); g.soft_hexa([[[bk.P(u, v, d) for d in (.040, .052)] for v in (.30, .56)] for u in (-.08, .08)], "@bl_mieta", b=.004)
            F.sweep(g, [V(a, y + 1.50, z - D / 2), V(b, y + 1.50, z - D / 2)], .010, "@chrom", 8); hx(a, b, y + 1.56, y + 1.575, z - D + .02, z - .01, "@stal", .002); g.decal_on(Facade(g, V(c, y, z - .012), V(0, 0, -1), 1, 0, 1, sl), 0, 1.18, .20, .20, 1, .06, .004, A)
            K.skin(g, K.rings([(V(c, y + 1.46, z - .20), V(.05, 0, 0), V(0, 0, .05)), (V(c, y + 1.40, z - .20), V(.145, 0, 0), V(0, 0, .085)), (V(c, y + 1.18, z - .20), V(.140, 0, 0), V(0, 0, .105)), (V(c, y + .92, z - .20), V(.150, 0, 0), V(0, 0, .11)), (V(c, y + .80, z - .20), V(.145, 0, 0), V(0, 0, .10))], 22, 3), "pomarancz", True, None, True)
            for q in (-1, 1):
                K.tube(g, [(c + q * .125, y + 1.38, z - .21), (c + q * .150, y + 1.16, z - .25), (c + q * .135, y + .96, z - .27)], [.050, .052, .044], "pomarancz", 12); g.ball(c + q * .135, y + .93, z - .275, .042, .048, .042, "bl_czarna", 12, 8)
                K.skin(g, K.rings([(V(c + q * .075, y + .115, z - .24), V(.050, 0, 0), V(0, 0, .105)), (V(c + q * .075, y + .19, z - .23), V(.052, 0, 0), V(0, 0, .095)), (V(c + q * .075, y + .25, z - .17), V(.050, 0, 0), V(0, 0, .055)), (V(c + q * .075, y + .40, z - .16), V(.055, 0, 0), V(0, 0, .058))], 16, 3), "guma", True, None, True)
            F.sweep(g, [V(c, y + .80 + .07 * j, z - .305 - .002 * j) for j in range(9)], .005, "@chrom", 6); K.lathe(g, (c + .06, y + 1.575, z - .20), [(0, 0), (.042, .002), (.045, .02), (.045, .17), (.036, .19), (.036, .235), (.030, .245), (0, .247)], "bl_czerwona", 22, 3)
        o = V(c, y + H + .015, z - .21)
        if i == 1:
            hx(a + .03, b - .06, y + H + .015, y + H + .175, z - .33, z - .08, "@karton", .008); g.decal_on(Facade(g, V(c - .015, y, z - .33), V(0, 0, -1), 1, 0, 1, sl), 0, H + .03, .12, .12, 11, .05, .003, A)
        else:                                                             # kask z żebrem i daszkiem
            hs = "zolty" if i == 0 else "bl_biala"; K.lathe(g, o, [(.150, 0), (.156, .010), (.140, .022), (.134, .070), (.105, .118), (.055, .143), (0, .150)], hs, 30, 3); K.tube(g, [o + V(0, .030, -.137), o + V(0, .115, -.110), o + V(0, .158, 0), o + V(0, .115, .110), o + V(0, .030, .137)], [.010, .016, .018, .016, .010], hs, 10); K.skin(g, K.rings([(o + V(0, .006, -.12), V(.115, 0, 0), V(0, .007, .02)), (o + V(0, .004, -.17), V(.095, 0, 0), V(0, .006, .02)), (o + V(0, .000, -.205), V(.050, 0, 0), V(0, .004, .01))], 16, 3), hs, True, None, True)
    g.boxes.append(("SzafkiBHP", x0, x0 + n * w, y, y + 2.0, z - D - .02, z))


SEG = {"0": "abcdef", "1": "bc", "2": "abged", "8": "abcdefg", "-": "g", "4": "fgbc", "5": "afgcd"}


def led(g, f, text, h=.16, slot="@neon_cyjan"):
    """Cyfry siedmiosegmentowe na ściance f (środek w 0,0)."""
    w = h * .55; t = h * .10; u = -(len(text) * w * 1.35) / 2 + w * .68
    for ch in text:
        if ch == "°":
            F.rb(f, u - w * .3, u + w * .1, h * .28, h * .50, 0, .006, slot, .002); F.rb(f, u - w * .18, u - w * .02, h * .35, h * .43, .005, .008, "@czarny", .001)
        for s in SEG.get(ch, ""):
            a, b, c, d = {"a": (-w / 2, w / 2, h / 2 - t, h / 2), "d": (-w / 2, w / 2, -h / 2, -h / 2 + t), "g": (-w / 2, w / 2, -t / 2, t / 2), "f": (-w / 2, -w / 2 + t, .01, h / 2), "b": (w / 2 - t, w / 2, .01, h / 2), "e": (-w / 2, -w / 2 + t, -h / 2, -.01), "c": (w / 2 - t, w / 2, -h / 2, -.01)}[s]
            F.rb(f, u + a, u + b, c, d, 0, .006, slot, .001)
        u += w * 1.35


def door_display(g, f, v):
    """Tablica nad drzwiami komory: temperatura i kogut."""
    f = Facade(g, f.P(0, v, 0), f.n, 1, 0, 1, "@stal"); F.rb(f, -.42, .42, -.16, .16, 0, .07, "@bl_czarna", .015); F.rb(f, -.38, .38, -.125, .125, .066, .073, "@czarny", .004); led(g, Facade(g, f.P(-.03, 0, .073), f.n, 1, 0, 1, "@stal"), "-18°", .19)
    F.lathe(g, f.P(.56, -.08, .06), V(0, 1, 0), [(0, 0), (.06, 0), (.06, .02), (.048, .025)], "@bl_czarna", 18); F.lathe(g, f.P(.56, -.055, .06), V(0, 1, 0), [(.046, 0), (.046, .07), (.030, .10), (0, .11)], "@neon_cyjan", 18)


def tea_corner(g, x, z, y, r_):
    """Kąt na rozgrzewkę przy ścianie komory (front w -X): szafka, samowar, szklanki w koszyczkach, ciastka i cukier."""
    hx = lambda a, b, c, d_, e, f_, sl, k=.012: g.soft_hexa([[[V(p, q, r) for r in (e, f_)] for q in (c, d_)] for p in (a, b)], sl, b=k)
    hx(x - .38, x, y + .08, y + .86, z - .49, z + .49, "@bl_blekit"); hx(x - .43, x, y + .855, y + .905, z - .52, z + .52, "@drewno_jasne", .016); g.box(x - .33, x, y, y + .08, z - .46, z + .46, "@bl_czarna")
    f = Facade(g, V(x - .38, y, z), V(-1, 0, 0), 1, 0, 1, "@bl_blekit")
    for q in (-1, 1):                                                    # drzwiczki z ramką i gałką
        u = q * .240; F.rb(f, u - .225, u + .225, .115, .69, 0, .018, "@bl_biala", .010); F.rb(f, u - .175, u + .175, .165, .64, .016, .022, "@bl_blekit", .010); F.lathe(g, f.P(q * .050, .44, .018), f.n, [(.008, 0), (.008, .012), (.018, .020), (.020, .030), (.012, .038), (0, .040)], "@zloto", 18)
        F.rb(f, u - .225, u + .225, .715, .835, 0, .018, "@bl_biala", .010); F.sweep(g, [f.P(u - .06, .775, .018), f.P(u - .055, .775, .042), f.P(u + .055, .775, .042), f.P(u + .06, .775, .018)], .007, "@zloto", 8)
    n = 36; c0 = V(x - .22, y + .9055, z - .20); K.skin(g, [[c0 + V(math.cos(TAU * j / n) * R_ * (1 + (.045 if R_ > .18 else 0) * abs(math.sin(TAU * j / n * 9))), .002, math.sin(TAU * j / n) * R_ * (1 + (.045 if R_ > .18 else 0) * abs(math.sin(TAU * j / n * 9)))) for j in range(n)] for R_ in (.001, .08, .16, .195)], "bl_biala", True, c0 - V(0, 1, 0))      # serwetka
    o = V(x - .22, y + .908, z - .20); L = lambda prof, sl, k=4: K.lathe(g, o, prof, sl, 36, k)
    for a in range(4):
        t = TAU * a / 4 + .78; g.ball(*(o + V(.080 * math.cos(t), .012, .080 * math.sin(t))), .018, .014, .018, "zloto", 12, 8)
    L([(.060, .010), (.094, .014), (.096, .026), (.072, .036), (.046, .050), (.040, .070), (.052, .088), (.092, .112), (.122, .160), (.134, .220), (.128, .280), (.104, .325), (.086, .345), (.092, .356), (.092, .368), (.072, .380), (.052, .392), (.050, .420), (.060, .428), (.060, .438), (.040, .446), (.016, .462)], "zloto"); g.ball(*(o + V(0, .478, 0)), .020, .022, .020, "bl_czerwona", 16, 10)
    for v, rr in ((.135, .1115), (.300, .1215)):
        K.tube(g, [o + V(rr * math.cos(TAU * i / 24), v, rr * math.sin(TAU * i / 24)) for i in range(25)], .0042, "drewno_mahon", 6, 1, None, False)
    for i in range(16):                                                  # wytłaczane kanelury na brzuchu
        t = TAU * i / 16; K.tube(g, [o + V(rr * math.cos(t), v, rr * math.sin(t)) for v, rr in ((.148, .119), (.185, .131), (.225, .1365), (.262, .1325), (.288, .126))], [.002, .006, .0075, .006, .002], "zloto", 6, 3)
    for s in (-1, 1):
        K.tube(g, [o + V(0, .300, s * .118), o + V(0, .325, s * .160), o + V(0, .290, s * .188), o + V(0, .235, s * .182), o + V(0, .215, s * .138)], [.008, .008, .013, .008, .008], "zloto", 10); K.tube(g, [o + V(0, .312, s * .178), o + V(0, .262, s * .190)], .0135, "drewno_mahon", 12)
    K.tube(g, [o + V(-.120, .165, 0), o + V(-.165, .165, 0), o + V(-.190, .158, 0), o + V(-.196, .130, 0)], [.014, .011, .010, .009], "zloto", 12); K.tube(g, [o + V(-.160, .172, 0), o + V(-.160, .200, 0)], .006, "zloto", 8); K.tube(g, [o + V(-.160, .202, -.028), o + V(-.160, .202, .028)], .009, "drewno_mahon", 10)
    for i, (dx, dz) in enumerate(((-.10, .06), (-.24, .13), (-.11, .19))):    # szklanki w metalowych koszyczkach
        q = V(x + dx - .06, y + .905, z + dz); K.lathe(g, q, [(0, .004), (.036, .004), (.038, .010), (.036, .050), (.037, .056)], "chrom", 22, 2); K.lathe(g, q, [(0, .012), (.030, .012), (.031, .060), (.030, .070), (0, .0705)], "drewno_mahon", 20, 2); K.lathe(g, q, [(.0325, .012), (.0335, .098), (.0320, .099)], "szyba", 20, 2); K.tube(g, [q + V(0, .046, .036), q + V(0, .050, .060), q + V(0, .026, .062), q + V(0, .014, .037)], .0045, "chrom", 7); K.tube(g, [q + V(.006, .02, .004), q + V(-.016, .135, -.018)], .0022, "chrom", 6)
    q = V(x - .20, y + .905, z + .385); K.lathe(g, q, [(0, .002), (.070, .002), (.100, .016), (.103, .020), (.070, .009), (0, .008)], "bl_biala", 30, 3)
    for i in range(7):                                                   # pierniki
        t = i * 2.4; k = .052 if i < 6 else 0; h_ = .016 + .012 * (i > 3); c = q + V(k * math.cos(t), h_, k * math.sin(t)); K.lathe(g, c, [(0, 0), (.026, 0), (.030, .006), (.026, .012), (0, .014)], "pomarancz", 18, 3); K.lathe(g, c + V(0, .0125, 0), [(.020, 0), (.018, .003), (0, .004)], ("bl_roz", "bl_biala", "bl_mieta")[i % 3], 16, 2)
    g.boxes.append(("KatHerbata", x - .42, x, y, y + .92, z - .50, z + .50))


def heater(g, f, w=.8):
    """Promiennik nad blatem."""
    F.rb(f, -w / 2, w / 2, 0, .12, .05, .16, "@stal", .012); F.rb(f, -w / 2 + .04, w / 2 - .04, .025, .095, .155, .165, "@neon", .010)
    for i in range(9):
        u = -w / 2 + .06 + (w - .12) * i / 8; F.rb(f, u - .003, u + .003, .015, .105, .165, .175, "@chrom", .001)


def scale_plate(g, x, z, y, w=1.5, d=1.3):
    """Waga najazdowa w posadzce: ryflowana płyta w żółtej ramce."""
    g.box(x - w / 2 - .06, x + w / 2 + .06, y, y + .004, z - d / 2 - .06, z + d / 2 + .06, "@zolty", "d"); g.box(x - w / 2, x + w / 2, y, y + .010, z - d / 2, z + d / 2, "@stal")
    for i in range(12):
        for j in range(10):
            a, b = x - w / 2 + .10 + i * (w - .2) / 11, z - d / 2 + .10 + j * (d - .2) / 9; k = .035; s = 1 if (i + j) % 2 else -1; g.poly([V(a - k, y + .0125, b - s * k * .5), V(a + k, y + .0125, b + s * k * .5 - .012), V(a + k, y + .0125, b + s * k * .5), V(a - k, y + .0125, b - s * k * .5 + .012)], "@chrom", V(0, 1, 0))


def scale_head(g, f):
    """Wyświetlacz wagi na ścianie (cyfry daje scripts/houses/house_scale.gd)."""
    F.rb(f, -.30, .30, -.17, .17, 0, .09, "@bl_niebieska", .02); F.rb(f, -.25, .25, -.03, .12, .086, .094, "@czarny", .004); F.sweep(g, [f.P(0, -.17, .04), f.P(0, -1.2, .04)], .018, "@czarny", 7)
    for i in range(4):
        F.lathe(g, f.P(-.18 + i * .12, -.10, .088), f.n, [(.030, 0), (.028, .012), (0, .015)], ("@bl_czerwona", "@zolty", "@bl_biala", "@tk_zielen")[i], 16)


def footprints(g, pts, y, slot="@bl_niebieska"):
    """Ślady pingwina: trzy palce, na zmianę lewa i prawa."""
    k = .075
    for i, ((x, z), (x1, z1)) in enumerate(zip(pts, pts[1:])):
        n = max(1, round(math.hypot(x1 - x, z1 - z) / .26)); a = math.atan2(z1 - z, x1 - x); c, s = math.cos(a), math.sin(a)
        for j in range(n):
            t = j / n; side = 1 if j % 2 else -1; o = V(x + (x1 - x) * t - s * side * .07, y + .0035, z + (z1 - z) * t + c * side * .07); Q = lambda u, w: o + V(u * c - w * s, 0, u * s + w * c)
            [g.poly([Q(-k, 0), Q(k * .2, w - .022), Q(k * e, w * 1.25), Q(k * .2, w + .022)], slot, V(0, 1, 0)) for w, e in ((-.045, .95), (0, 1.25), (.045, .95))]


def drift(g, x, z, y, r, seed=1):
    """Zaspa w kącie."""
    q = random.Random(seed)
    for i in range(6):
        g.ball(x + q.uniform(-r, r) * .6, y + r * .06, z + q.uniform(-r, r) * .6, r * q.uniform(.45, .8), r * q.uniform(.18, .34), r * q.uniform(.45, .8), "szron", 16, 9)


def cot(g, x, z, y):
    """Leżanka dyspozytora wzdłuż Z: materac, koc w kratę, poduszka z logo pingwina."""
    g.box(x - .36, x + .36, y + .26, y + .32, z - .85, z + .85, "@stal")
    for a in (-.32, .32):
        for b in (-.80, .80):
            F.sweep(g, [V(x + a, y, z + b), V(x + a, y + .26, z + b)], .018, "@stal", 8)
    H = lambda x0, x1, y0, y1, z0, z1, s, b: g.soft_hexa([[[V(p, q, w) for w in (z0, z1)] for q in (y0, y1)] for p in (x0, x1)], s, b=b)
    H(x - .35, x + .35, y + .32, y + .44, z - .84, z + .84, "@tk_krem", .035); H(x - .37, x + .37, y + .36, y + .475, z - .35, z + .86, "@krata_czerwona", .03); H(x - .26, x + .26, y + .43, y + .56, z - .80, z - .45, "@bl_biala", .05)
    g.boxes.append(("Lezanka", x - .37, x + .37, y, y + .5, z - .86, z + .86))


def monitors(g, f):
    """Dwa ekrany z wykresem temperatury i podglądem Romana."""
    for i, u in enumerate((-.36, .36)):
        F.rb(f, u - .33, u + .33, -.22, .22, .03, .10, "@bl_czarna", .02); F.rb(f, u - .29, u + .29, -.18, .18, .098, .104, "@ekran", .004); F.rb(f, u - .04, u + .04, -.05, .05, 0, .03, "@stal", .004)
    pts = [(-.62 + i * .035, .02 + .05 * math.sin(i * .9) + (.09 if i in (11, 12) else 0)) for i in range(16)]; F.sweep(g, [f.P(a, b, .108) for a, b in pts], .006, "@neon_cyjan", 6)
    for v in (-.12, -.04, .12):
        F.rb(f, -.62, -.10, v, v + .003, .104, .106, "@bl_blekit", .001)
    o = lambda a, b: f.P(.36 + a, b, .106)                              # pingwin na podglądzie
    F.lathe(g, o(0, -.04), f.n, [(.095, 0), (0, .002)], "@bl_biala", 22); F.lathe(g, o(0, .07), f.n, [(.055, .001), (0, .003)], "@bl_biala", 18); F.lathe(g, o(0, .055), f.n, [(.016, .003), (0, .005)], "@zolty", 8)
    for s in (-1, 1):
        F.lathe(g, o(s * .022, .082), f.n, [(.008, .003), (0, .005)], "@czarny", 10)


def dock(g, xc, z, y, w=2.6):
    """Strefa załadunku przed bramą: skośne pasy, odbojnice ze słupków, światła dla kierowcy."""
    n = 14; x0, x1 = xc - w / 2 - .12, xc + w / 2 + .12
    for i in range(n):
        a = x0 + (x1 - x0) * i / n; k = (x1 - x0) / n; g.poly([V(a, y + .003, z + .10), V(a + k * .55, y + .003, z + .10), V(a + k * 1.0, y + .003, z + .42), V(a + k * .45, y + .003, z + .42)], "@zolty", V(0, 1, 0))
    for x in (x0 - .10, x1 + .06):
        F.lathe(g, V(x, y, z + .16), (0, 1, 0), [(0, 0), (.085, 0), (.085, .012), (.050, .014), (.050, .86), (.044, .90), (0, .91)], "@zolty", 20)
        for v in (.30, .55):
            F.lathe(g, V(x, y + v, z + .16), (0, 1, 0), [(.0505, 0), (.0515, .002), (.0515, .078), (.0505, .08)], "@bl_czarna", 20)
        g.boxes.append((f"Slupek{x:.1f}".replace(".", "_").replace("-", "m"), x - .05, x + .05, y, y + .9, z + .11, z + .21))


def lane(g, pts, y, w=.07, slot="@zolty"):
    """Namalowana linia po łamanej równoległej do osi."""
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        g.box(min(x0, x1) - w / 2, max(x0, x1) + w / 2, y, y + .0028, min(z0, z1) - w / 2, max(z0, z1) + w / 2, slot, "d")


def drain(g, x, z, y, k=.26):
    g.box(x - k, x + k, y, y + .004, z - k, z + k, "@stal", "d")
    for i in range(9):
        a = x - k + .05 + i * (2 * k - .1) / 8; g.box(a - .010, a + .010, y + .003, y + .005, z - k + .05, z + k - .05, "@czarny", "d")


def snowflake(g, f, v, r, slot="@bl_niebieska"):
    """Wielki płatek śniegu na ścianie."""
    for i in range(6):
        t = TAU * i / 6 + .2; e = lambda q, d=0.0: f.P(math.cos(t) * q - math.sin(t) * d, v + math.sin(t) * q + math.cos(t) * d, .012); F.sweep(g, [e(0), e(r)], .030 * r / .6, slot, 7)
        for q, L in ((.45, .24), (.72, .17)):
            for s in (-1, 1):
                F.sweep(g, [e(r * q), e(r * (q + L), s * r * L)], .022 * r / .6, slot, 7)


def compressor(g, x, z, y, slot, pipe, X0, c, i=0):
    """Sprężarka: zbiornik na siodłach, silnik z żebrami, koło pasowe w osłonie, manometry, oszroniony przewód do sufitu."""
    hx = lambda a, b, p, q, e, f_, sl, k=.012: g.soft_hexa([[[V(m, n, r) for r in (e, f_)] for n in (p, q)] for m in (a, b)], sl, b=k)
    hx(x - .58, x + .58, y, y + .07, z - .40, z + .40, "@tk_szary", .020)
    for a in (-.34, .30):                                                # siodła na gumowych stopach
        for q in (-.24, .24):
            K.lathe(g, (x + a, y + .07, z + q), [(.050, 0), (.050, .020), (.040, .030), (0, .031)], "guma", 18, 2)
        hx(x + a - .035, x + a + .035, y + .095, y + .30, z - .28, z + .28, "@bl_czarna", .014)
    o = V(x - .56, y + .50, z); K.lathe(g, o, [(0, 0), (.10, .006), (.20, .035), (.272, .100), (.290, .17), (.290, .52), (.290, .95), (.272, 1.02), (.20, 1.085), (.10, 1.114), (0, 1.12)], slot, 40, 3, (1, 0, 0))
    for a in (.16, .56, .96):                                            # obręcze ze śrubami
        K.lathe(g, o, [(.291, a - .022), (.300, a - .018), (.300, a + .018), (.291, a + .022)], "stal", 40, 1, (1, 0, 0), False)
    f = Facade(g, V(x + .04, y + .50, z), V(0, 0, -1), 1, 0, 1, "@stal")
    for s in (-1, 1):                                                     # tabliczki na bokach
        f = Facade(g, V(x + .02, y + .38, z + s * .293), V(0, 0, s), 1, 0, 1, "@stal"); F.rb(f, -.13, .13, .02, .24, -.03, .004, "@papier", .003); g.decal_on(f, 0, .02, .21, .21, (7, 6)[s > 0], .03, .0055, A)
    m = V(x - .16, y + .92, z); K.lathe(g, m + V(-.24, 0, 0), [(0, 0), (.07, .004), (.115, .03), (.122, .07), (.122, .34), (.115, .37), (.05, .39), (0, .392)], "bl_czarna", 32, 3, (1, 0, 0))       # silnik
    for k in range(18):
        t = TAU * k / 18; hx_ = V(0, math.cos(t), math.sin(t)); K.tube(g, [m + V(-.18, 0, 0) + hx_ * .124, m + V(.10, 0, 0) + hx_ * .124], .0065, "stal", 5, 1)
    hx(m[0] - .13, m[0] + .05, y + .78, y + .83, z - .13, z + .13, "@stal"); hx(m[0] - .08, m[0] + .02, m[1] + .10, m[1] + .17, z - .055, z + .055, "@bl_czarna", .014); F.sweep(g, [m + V(-.03, .165, 0), m + V(-.03, .25, 0), m + V(-.20, .28, .12), V(X0 + .06, y + 1.35, z + .20)], .013, "@czarny", 8)
    w = V(x + .24, y + .94, z); K.lathe(g, w + V(-.035, 0, 0), [(.165, 0), (.178, .010), (.178, .060), (.165, .070)], "zolty", 36, 1, (1, 0, 0), False); K.lathe(g, w + V(-.012, 0, 0), [(0, 0), (.040, 0), (.040, .036), (.018, .040), (0, .041)], "stal", 20, 2, (1, 0, 0))            # osłona z kratką
    for k in range(10):
        t = TAU * k / 10; F.sweep(g, [w + V(.030, .036 * math.cos(t), .036 * math.sin(t)), w + V(.030, .168 * math.cos(t), .168 * math.sin(t))], .0055, "@zolty", 6)
    for q in (.075, .120):
        F.sweep(g, [w + V(.030, q * math.cos(TAU * k / 24), q * math.sin(TAU * k / 24)) for k in range(25)], .0045, "@zolty", 5)
    hx(x + .16, x + .32, y + .775, y + .82, z - .09, z + .09, "@stal")
    p = V(x + .44, y + .77, z); K.lathe(g, p, [(.045, 0), (.045, .035), (.030, .045), (.026, .10)], "stal", 20, 2); C = [p + V(0, .09, 0), p + V(0, .52, 0), p + V(-.02, .70, 0), p + V(-.12, .78, 0), V(X0 + .22, y + 1.57, z), V(X0 + .09, y + 1.62, z), V(X0 + .07, y + 1.80, z), V(X0 + .07, c, z)]
    K.tube(g, C, .036, pipe, 14, 5); wh = p + V(0, .30, 0); F.sweep(g, [wh, wh + V(0, 0, -.10)], .010, "@chrom", 8); F.sweep(g, [wh + V(.060 * math.cos(TAU * k / 20), .060 * math.sin(TAU * k / 20), -.10) for k in range(21)], .009, "@bl_czerwona", 8)
    for k in range(3):
        t = TAU * k / 6; F.sweep(g, [wh + V(-.058 * math.cos(t), -.058 * math.sin(t), -.10), wh + V(.058 * math.cos(t), .058 * math.sin(t), -.10)], .006, "@bl_czerwona", 6)
    rr = random.Random(i + 3)
    if pipe == "szron":                                                  # narośl szronu na kolankach
        for k in range(16):
            q = C[rr.randrange(1, 6)]; g.ball(*(q + V(rr.uniform(-.05, .05), rr.uniform(-.05, .05), rr.uniform(-.03, .03))), *(rr.uniform(.030, .055),) * 3, "szron", 10, 7)
    for k, (dy, dz, a) in enumerate(((.12, -.09, .5), (.12, .09, 2.1))):       # dwa manometry na dennicy
        q = V(x + .545, y + .50 + dy, z + dz); K.lathe(g, q, [(0, 0), (.062, 0), (.066, .008), (.066, .026), (.058, .032), (.055, .026), (0, .026)], "chrom", 28, 1, (1, 0, 0), False); K.lathe(g, q + V(.0265, 0, 0), [(.054, 0), (0, .001)], "papier", 24, 1, (1, 0, 0), False)
        for j in range(9):
            t = -2.2 + j * .55; F.sweep(g, [q + V(.029, .040 * math.cos(t), .040 * math.sin(t)), q + V(.029, .049 * math.cos(t), .049 * math.sin(t))], .0022, "@bl_czerwona" if j > 6 else "@czarny", 4)
        F.sweep(g, [q + V(.031, -.010 * math.cos(a), -.010 * math.sin(a)), q + V(.031, .038 * math.cos(a), .038 * math.sin(a))], .0035, "@bl_czerwona", 5)
    g.boxes.append((f"Sprezarka{i}", x - .58, x + .58, y, y + 1.15, z - .40, z + .40))


def cold_shelf_goods(g, x0, x1, z0, z1, y, r):
    """Towar na jednej półce jednego przęsła: kartony z nadrukiem, styropian z rybą, wiadra lodów, worek groszku."""
    z = z0 + .03
    while z < z1 - .30:
        k = r.random(); w = r.uniform(.34, .46)
        if z + w > z1:
            w = z1 - z - .01
        if w < .26:
            break
        if k < .52:
            box(g, x0 + r.uniform(.05, .10), x1 - .08, y, y + r.uniform(.28, .46), z, z + w, r.choice((8, 9, 12, 6)), "-x", r)
        elif k < .78:
            for j in range(r.choice((1, 2))):
                foam_box(g, x0 + .08 + .01 * j, x1 - .10, y + j * .215, y + j * .215 + .21, z, z + w, 12, r)
        elif k < .90:
            for j in range(2):
                q = V(x0 + .24, y, z + .11 + j * .19); K.lathe(g, q, [(0, 0), (.072, 0), (.078, .01), (.090, .16), (.096, .165), (.096, .185), (0, .187)], "bl_biala", 24, 1, (0, 1, 0), False); K.lathe(g, q + V(0, .040, 0), [(.0825, 0), (.0885, .085)], ("bl_roz", "bl_mieta")[j], 24, 1, (0, 1, 0), False); F.sweep(g, [q + V(0, .165, -.092), q + V(-.085, .10, -.04), q + V(-.085, .10, .04), q + V(0, .165, .092)], .004, "@chrom", 5)
            w = .40
        else:
            for j in range(3):
                K.skin(g, K.rings([(V(x0 + .30, y + .045 + j * .085, z + .02), V(.10, 0, 0), V(0, .006, 0)), (V(x0 + .30, y + .050 + j * .085, z + .08), V(.15, 0, 0), V(0, .042, 0)), (V(x0 + .30, y + .050 + j * .085, z + w * .5), V(.16, 0, 0), V(0, .050, 0)), (V(x0 + .30, y + .050 + j * .085, z + w - .08), V(.15, 0, 0), V(0, .042, 0)), (V(x0 + .30, y + .045 + j * .085, z + w - .02), V(.10, 0, 0), V(0, .006, 0))], 20, 3), "tk_zielen" if j % 2 == 0 else "bl_mieta", True, None, True)
        z += w + r.uniform(.03, .07)
