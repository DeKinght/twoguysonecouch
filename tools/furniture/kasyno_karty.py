"""Gry kasyna, część trzecia: salon kart. Uruchamia ją kasyno.py."""
import math

import numpy as np

from build import F, I, V
from gear import TAU
from kasyno import between, bulbs, item


def oval(a, b, n=72):
    """Zaokrąglony owal stołu: punkty (x, z)."""
    return [(a * abs(math.cos(TAU * i / n)) ** .72 * (1 if math.cos(TAU * i / n) >= 0 else -1), b * abs(math.sin(TAU * i / n)) ** .82 * (1 if math.sin(TAU * i / n) >= 0 else -1)) for i in range(n)]


@item
def stol_karciany(g):
    """Owalny stół 2,10 x 1,20, sukno y = 0,78 (obrazek 1,80 x 0,94 kładzie gra), gruba noga i pikowana banda."""
    P, Q = oval(.97, .52), oval(1.05, .60); n = len(P); y = .780
    g.poly([V(x, y, z) for x, z in P][::-1], "@ks_sukno", V(0, 1, 0)); g.poly([V(x, y - .07, z) for x, z in Q], "@ks_mahon", V(0, -1, 0))
    prof = [(0, 0), (.25, .022), (.60, .026), (.90, .010), (1.0, -.020), (.96, -.055), (.88, -.070)]
    for (t0, h0), (t1, h1) in zip(prof, prof[1:]):
        for i in range(n):
            j = (i + 1) % n; p = lambda k, t, h: V(P[k][0] + (Q[k][0] - P[k][0]) * t, y + h, P[k][1] + (Q[k][1] - P[k][1]) * t); o = V(P[i][0], 0, P[i][1]); o = o / max(np.linalg.norm(o), 1e-6); nn = F.unit(o * (h0 - h1) + V(0, 1, 0) * (t1 - t0) * .08 + o * 1e-4); g.poly([p(i, t0, h0), p(j, t0, h0), p(j, t1, h1), p(i, t1, h1)], "@ks_wino", nn)
    g.tube([(x * 1.0, y - .062, z * 1.0) for x, z in Q + Q[:1]], .008, "ks_mosiadz", 8)
    g.turn(0, 0, 0, [(0, .10), (.10, .10), (.13, .16), (.10, .26), (.075, .36), (.12, .46), (.17, .54), (.14, .62), (.30, .70), (0, .70)], "ks_mahon", 34)
    for i in range(4):
        a = TAU * i / 4 + TAU / 8; d = V(math.cos(a) * 1.25, 0, math.sin(a)); g.snake([(0, .16, 0), tuple(d * .22 + V(0, .15, 0)), tuple(d * .42 + V(0, .05, 0)), tuple(d * .54 + V(0, .035, 0))], (.055, .050, .036, .030), "ks_mahon", 12)
    g.rbox(.70, .86, .780, .86, -.34, -.12, "czarny", .010); g.rbox(.72, .84, .80, .84, -.125, -.10, "ks_krem", .003)          # sabot na karty


@item
def tv_stary(g):
    """Drewniany telewizor na szafce: ekran 0,96 x 0,60, środek (-0,12, 1,12, 0,262), kineskop rysuje gra."""
    g.rbox(-.76, .76, .10, .66, -.24, .22, "ks_mahon", .014); g.rbox(-.80, .80, .64, .70, -.27, .26, "ks_mahon", .010)
    for x in (-.66, .66):
        for z in (-.17, .15):
            g.leg(x, z, .11, "ks_mosiadz")
    for s in (-1, 1):
        F.rb(g.front(.22), min(s * .03, s * .72), max(s * .03, s * .72), .15, .61, 0, .010, "@ks_mahon", .006); g.turn(s * .10, .38, .232, [(0, 0), (.022, 0), (.020, .010), (0, .013)], "ks_mosiadz", 18, (0, 0, 1))
    g.rbox(-.74, .74, .70, 1.54, -.26, .22, "ks_mahon", .030); f = g.front(.222); F.rb(f, -.68, .44, .76, 1.48, 0, .030, "@ks_krem", .012); F.rb(f, -.625, .385, .795, 1.445, .028, .032, "@czarny", .004)
    F.rb(f, .48, .70, .76, 1.48, 0, .014, "@czarny", .006)
    for y, r in ((1.36, .055), (1.21, .055)):
        g.turn(.59, y, .236, [(r, 0), (r, .012), (r * .7, .030), (0, .032)], "ks_mosiadz", 26, (0, 0, 1)); g.bar(.585, .595, y, y + r * .9, .262, .272, "czarny", .001)
    for i in range(9):
        g.bar(.51, .67, .80 + i * .032, .815 + i * .032, .234, .240, "ks_mosiadz", .001)
    g.turn(0, 1.54, -.02, [(0, 0), (.06, 0), (.05, .02), (0, .024)], "czarny", 20)
    for s in (-1, 1):
        g.tube([(0, 1.56, -.02), (s * .34, 2.0, -.06)], .005, "alu", 8); g.ball(s * .34, 2.0, -.06, .012, .012, .012, "alu", 10, 6)


@item
def kanapa_popekana(g):
    """Skórzana kanapa z łatami, siedzisko y = 0,42, przód +Z (jak na obrazku salonu)."""
    import build
    from gear import G
    tmp = G("x"); build.ALL["sofa_chesterfield"](tmp)
    for slot, v in tmp.mat.items():
        g.mat.setdefault("sk_braz" if slot.startswith(("sk_", "tk_")) else slot, []).extend(v)
    for x, y, z, r in ((-.62, .30, .425, 14), (.55, .55, .10, -20)):
        with g.at((x, y, z), rz=r):
            g.bar(-.08, .08, -.022, .022, 0, .006, "tasma_srebrna", .001); g.bar(-.022, .022, -.08, .08, .001, .008, "tasma_srebrna", .001)


# --- waga --------------------------------------------------------------------------------------------------

@item
def waga_stojak(g):
    """Stolik i mosiężna kolumna; oś belki w (0, 1,86, 0) (weigh_game.gd)."""
    g.rbox(-.72, .72, .66, .72, -.34, .34, "ks_mahon", .012); g.rbox(-.66, .66, .54, .67, -.29, .29, "ks_mahon", .008)
    for x in (-.60, .60):
        for z in (-.24, .24):
            g.snake([(x, .60, z), (x * 1.04, .36, z * 1.06), (x * .97, .12, z * .98), (x * 1.06, .02, z * 1.1)], (.045, .036, .022, .032), "ks_mahon", 12)
    g.turn(0, .72, 0, [(0, 0), (.20, 0), (.21, .015), (.19, .035), (.12, .05), (.07, .08), (.045, .12), (.05, .20), (.034, .26), (.028, .60), (.034, .90), (.048, .94), (.036, .99), (.030, 1.10), (.045, 1.14), (0, 1.17)], "ks_mosiadz", 36)
    g.ball(0, 1.93, 0, .040, .046, .040, "ks_mosiadz", 20, 12)
    for i, (r, h) in enumerate(((.045, .10), (.036, .075), (.026, .05))):
        g.turn(.44 + i * .10, .72, .20, [(0, 0), (r, 0), (r, h), (r * .4, h + .006), (r * .4, h + .018), (r * .7, h + .026), (r * .6, h + .040), (0, h + .042)], "ks_mosiadz", 22)


@item
def waga_belka(g):
    """Belka 1,24 m, oś w zerze."""
    g.snake([(-.62, .03, 0), (-.32, .05, 0), (0, 0, 0), (.32, .05, 0), (.62, .03, 0)], (.014, .022, .036, .022, .014), "ks_mosiadz", 14); g.turn(0, 0, -.045, [(0, 0), (.055, 0), (.055, .09), (0, .09)], "ks_mosiadz", 26, (0, 0, 1)); g.tube([(0, 0, .05), (0, -.24, .05)], .006, "bl_czerwona", 8)
    for s in (-1, 1):
        g.ring((s * .62, .005, 0), (0, 0, 1), .022, .006, "ks_mosiadz", 18, 7)


@item
def waga_szala(g):
    """Szala na trzech łańcuszkach: zero w haczyku, talerz 0,62 niżej, promień 0,22."""
    g.turn(0, -.62, 0, [(0, 0), (.10, .002), (.18, .018), (.22, .045), (.226, .050), (.218, .052), (.175, .028), (.10, .012), (0, .010)], "ks_mosiadz", 40)
    for i in range(3):
        a = TAU * i / 3 + .5; g.tube([(0, 0, 0), (math.cos(a) * .22, -.57, math.sin(a) * .22)], .0035, "ks_mosiadz", 6)
    g.ring((0, 0, 0), (1, 0, 0), .016, .004, "ks_mosiadz", 14, 6)


# --- moneta ------------------------------------------------------------------------------------------------

@item
def scena(g):
    """Półokrągła scenka z kurtyną i cokołem; moneta staje na y = 0,86 (coin_game.gd)."""
    n = 28; R = 1.45
    for (y0, y1, r, z, slot) in ((0, .12, R + .28, .0, "ks_mahon"), (.12, .24, R, .0, "drewno_jasne")):
        q = [(r * math.cos(math.pi * i / n), z + r * .72 * math.sin(math.pi * i / n) - .55) for i in range(n + 1)]
        g.poly([V(x, y1, k) for x, k in q][::-1], "@" + slot, V(0, 1, 0))
        for a, b in zip(q, q[1:]):
            g.poly([V(a[0], y0, a[1]), V(b[0], y0, b[1]), V(b[0], y1, b[1]), V(a[0], y1, a[1])], "@" + slot, V((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2 + .55))
        g.tube([(x, y1 - .012, k) for x, k in q], .010, "ks_mosiadz", 8)
    g.rbox(-1.48, 1.48, 0, 2.72, -.72, -.60, "ks_wino_c", .010)
    def cloth(x0, x1, top, bot, z, folds, slot="ks_welur"):
        m = folds * 6
        for i in range(m):
            f = lambda k: (x0 + (x1 - x0) * k / m, z + .035 * math.sin(TAU * folds * k / m)); a, b = f(i), f(i + 1); d = V(-(b[1] - a[1]), 0, b[0] - a[0]); d = d if d[2] > 0 else -d
            g.poly([V(a[0], bot, a[1]), V(b[0], bot, b[1]), V(b[0], top, b[1]), V(a[0], top, a[1])], "@" + slot, d)
    cloth(-1.30, 1.30, 2.50, .24, -.555, 15, "ks_wino_c"); cloth(-1.32, -.78, 2.50, .24, -.46, 5); cloth(.78, 1.32, 2.50, .24, -.46, 5)
    for s in (-1, 1):
        g.rbox(min(s * 1.32, s * 1.50), max(s * 1.32, s * 1.50), 0, 2.72, -.72, -.34, "ks_mahon", .014); g.tube([(s * 1.33, 1.05, -.40), (s * 1.05, .98, -.37), (s * .80, 1.05, -.40)], .016, "ks_mosiadz", 10, .05)
        g.tube([(s * 1.41, .20, -.335), (s * 1.41, 2.55, -.335)], .010, "ks_mosiadz", 8)
    g.rbox(-1.54, 1.54, 2.50, 2.86, -.74, -.32, "ks_mahon", .016)
    for i in range(5):                                                  # lambrekin
        x = -1.06 + i * .53; k = 14; q = [(x + .27 * math.cos(math.pi * j / k), 2.50 - .24 * math.sin(math.pi * j / k)) for j in range(k + 1)]; g.poly([V(u, v, -.395) for u, v in q], "@ks_welur", V(0, 0, 1)); g.tube([(u, v, -.393) for u, v in q], .010, "ks_mosiadz", 8)
    bulbs(g, between((-1.44, 2.78, -.31), (1.44, 2.78, -.31), 20) + between((-1.44, 2.58, -.31), (1.44, 2.58, -.31), 20), .017)
    g.turn(0, .24, .0, [(0, 0), (.34, 0), (.35, .03), (.30, .06), (.28, .10), (.28, .46), (.31, .50), (.33, .54), (.32, .58), (0, .58)], "ks_wino", 40)
    for y in (.27, .78):
        g.ring((0, y, 0), (0, 1, 0), .315, .012, "ks_mosiadz", 44, 8)


@item
def moneta(g):
    """Wielka moneta: środek w zerze, promień 0,42, przód +Z (obrazki kładzie gra na z = +-0,031)."""
    g.turn(0, 0, -.030, [(0, 0), (.385, 0), (.392, -.008), (.415, -.008), (.42, 0), (.42, .060), (.415, .068), (.392, .068), (.385, .060), (0, .060)], "zloto", 64, (0, 0, 1))
    for i in range(72):
        a = TAU * i / 72; u = V(math.cos(a), math.sin(a), 0); w = V(-u[1], u[0], 0); g.poly([u * .4225 - w * .008 + V(0, 0, -.026), u * .4225 + w * .008 + V(0, 0, -.026), u * .4225 + w * .008 + V(0, 0, .026), u * .4225 - w * .008 + V(0, 0, .026)], "@ks_mosiadz", u)
