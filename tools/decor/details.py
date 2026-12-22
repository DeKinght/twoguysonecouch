"""Drobne detale dokładane do gotowych modeli (build.py woła add() po zbudowaniu bryły): śruby, zawiasy, szwy, naklejki."""
import math

import numpy as np
from kit import V, unit
from fittings import LABELS

R = math.tau
METAL, DARK = "metal_light", "metal_dark"


def bolt(g, p, n=(0, 0, 1), r=.012, slot=METAL):
    p, n = V(*p), unit(V(*n))
    g.rod(p - n * .004, p + n * r * .7, r, slot, 6, r * .75)


def lines(g, x, y, z, w, k, gap, slot="black", h=.012, d=.004):
    """Rządki "tekstu" na naklejce."""
    for i in range(k):
        q = w * (1 - .3 * ((i * 7) % 3) / 2)
        g.bx(x - (w - q) / 2, y - i * gap, z, q, h, d, slot)


def around(k, r, off=0.0):
    return [(math.cos(R * i / k + off) * r, math.sin(R * i / k + off) * r) for i in range(k)]


def lab(g, p, w, h, name, n=(0, 0, 1)):
    """Naklejka z atlasu labels.png."""
    g.quad(p, w, h, "label", (LABELS.index(name) + .5) / 16, n)


def spiral(g, a, b, r, t, slot, turns, m=8):
    """Sprężyna / zwinięta lina od a do b."""
    a, b = V(*a), V(*b)
    n = int(turns * m)
    P = [a + (b - a) * i / n + V(math.cos(R * i / m) * r, 0, math.sin(R * i / m) * r) for i in range(n + 1)]
    for p, q in zip(P, P[1:]):
        g.rod(p, q, t, slot, 5)


def lampa_a(g):
    for x, z in around(4, .11, .78):
        bolt(g, (x, .02, z), (0, 1, 0), .018, DARK)
    g.cyl(0, 0, 0, .025, .19, METAL, 12)
    for y in (.52, 2.0, 4.6, 5.05):
        g.ring((0, y, 0), .078 if y < 3 else .06, .012, DARK, 12)
    bolt(g, (0, .83, .115), slot=METAL)
    g.bx(-1.6, 5.79, 0, .55, .035, .17, DARK)
    g.ring((-1.24, 5.75, 0), .05, .012, METAL, 10, "x")
    g.cyl(-1.75, .0, 5.82, 5.87, .035, "white", 8)
    g.bx(0, 2.65, .085, .24, .32, .012, "yellow")           # tabliczka z numerem słupa
    lines(g, 0, 2.86, .094, .16, 3, .07)


def lampa_b(g):
    for y in (.36, .82):
        g.ring((0, y, 0), .13 if y < .5 else .085, .022, DARK, 14)
    for x, z in around(8, .062):          # żłobkowany słup
        g.bar((x, .9, z), (x * .8, 3.75, z * .8), .014, DARK)
    for x in (-.55, 0, .55):
        y = 4.2 if x == 0 else 4.12
        for a, b in around(6, .118):
            g.bar((x + a * .8, y + .06, b * .8), (x + a * 1.22, y + .4, b * 1.22), .013, DARK)
        g.ring((x, y + .39, 0), .15, .016, DARK, 12)
        g.ball((x, y + .63, 0), .024, "copper")
    for s in (-1, 1):                     # zawijas pod ramieniem
        g.ring((s * .2, 3.72, 0), .09, .012, DARK, 12, "z", 0, 4.6)


def lawka_a(g):
    for s in (-1, 1):
        x = s * .72
        for z in (.19, .075, -.04, -.155):
            bolt(g, (x, .476, z), (0, 1, 0))
        for i in range(3):
            bolt(g, (x, .56 + i * .13, -.178 - i * .036), (0, .3, 1))
        g.ring((x, .3, .02), .10, .012, DARK, 14, "x")       # żeliwny ornament
        g.ring((x, .3, .02), .05, .010, DARK, 10, "x")
        g.bar((x, .3, .12), (x, .33, .205), .018, DARK)
        g.bar((x, .3, -.08), (x, .33, -.225), .018, DARK)
        for z in (.24, -.28):
            g.ball((x, .02, z), (.045, .028, .06), DARK)
        g.ball((x, .655, .2), .032, DARK)
    g.bar((-.72, .22, -.05), (.72, .22, -.05), .02, DARK)
    g.bx(0, .70, -.215, .2, .055, .012, "copper")            # tabliczka fundatora


def lawka_b(g):
    for s in (-1, 1):
        for i in range(4):
            for o in (-.05, .05):
                bolt(g, (s * .65 + o, .462, -.19 + i * .127), (0, 1, 0), .010)
        g.bx(s * .65, 0, 0, .27, .05, .55, "concrete")
        g.bx(s * .65, .345, 0, .26, .03, .52, DARK)
    g.ball((.3, .475, .06), (.05, .018, .035), "cardboard")


def lawka_c(g):
    for s in (-1, 1):
        for z in (.2, -.2):
            bolt(g, (s * .657, .5, z), (s, 0, 0), .012)
        g.bar((s * .62, .2, -.2), (s * .62, .2, .2), .045, "white")
    g.bar((-.62, .2, 0), (.62, .2, 0), .04, "white")
    g.bx(0, .35, .225, 1.2, .07, .03, "white")


def kosz_a(g):
    for y, r in ((.24, .262), (.66, .283)):
        g.ring((0, y, 0), r, .009, METAL, 18)
    lab(g, (0, .47, .285), .15, .15, "waste")
    g.ball((0, 1.125, 0), .025, DARK)
    g.bx(.0, .95, .20, .10, .07, .02, METAL)                 # popielniczka
    for x, z in around(3, .16):
        bolt(g, (x, .02, z), (0, 1, 0), .014)


def kosz_b(g):
    g.path([(.05, .93, .1), (.1, .98, .16), (.04, 1.0, .2)], .012, "white")
    g.ball((-.2, .74, .16), (.10, .025, .09), "cloth")
    g.rod((.2, .97, -.12), (.23, 1.03, -.13), .008, "white")
    g.poly([V(-.45, .012, .1), V(-.25, .012, .02), V(-.2, .016, .2), V(-.38, .02, .28)], "white", V(0, 1, 0))
    g.ball((-.3, .03, -.24), .05, "cardboard")


def hydrant(g):
    for x, z in around(8, .165):
        bolt(g, (x, .06, z), (0, 1, 0), .014, "red")
    for x, z in around(8, .15):
        bolt(g, (x, .565, z), (0, 1, 0), .012, "red")
    g.ring((0, .55, 0), .16, .013, "red", 18)
    g.ring((0, .1, 0), .14, .02, "red", 18)
    for x, z in around(8, .128):
        g.bar((x, .58, z), (x * .35, .69, z * .35), .012, "red")
    g.bx(0, .335, .262, .045, .045, .03, "yellow")
    for s in (-1, 1):
        g.bx(s * .275, .38, 0, .03, .04, .04, "yellow")
    P = [V(.16, .36, .2), V(.19, .27, .19), V(.15, .22, .16), V(.125, .28, .10)]
    for a, b in zip(P, P[1:]):                                # łańcuszek zaślepki
        for i in range(3):
            g.ball(a + (b - a) * (i + .5) / 3, .012, METAL)


def skrzynka_pocztowa(g):
    g.bx(0, .885, 0, .55, .035, .49, "blue")
    g.bx(0, .16, 0, .55, .04, .49, "blue")
    g.bx(0, .97, .236, .36, .1, .014, "blue")
    g.bx(0, 1.0, .246, .32, .012, .008, "black")
    lines(g, 0, .59, .240, .22, 2, .035, "blue", .014)
    g.bx(0, .40, .24, .24, .04, .006, "white")
    g.rod((.19, .74, .23), (.19, .74, .245), .018, METAL, 8)
    for s in (-1, 1):
        g.bx(s * .262, .3, 0, .012, .42, .34, "blue")
    for x in (-.24, .24):
        for y in (.24, .82):
            bolt(g, (x, y, .232), r=.010)


def budka_telefoniczna(g):
    for s in (-1, 1):
        for z in (-.185, 0, .185):
            g.bx(s * .425, .55, z, .03, 1.6, .025, "red")
        lines(g, 0, 2.37, s * .502, .5, 1, .1, "black", .05)
    g.ring((0, 2.59, 0), .30, .035, "red", 24)
    g.ball((0, 2.58, 0), (.3, .07, .3), "red")
    for s in (-1, 1):
        g.bx(s * .37, .1, .42, .02, 2.1, .06, "red")
    for i in range(12):
        g.bx(.0 + (i % 3) * .042, 1.40 + (i // 3) * .035, -.247, .026, .022, .008, "white")
    g.bx(.05, 1.56, -.247, .1, .03, .006, "neon")
    g.bx(.17, 1.12, -.262, .02, .05, .01, "black")
    g.ball((-.12, 1.2, -.235), (.035, .04, .035), "rubber")
    g.ball((-.12, 1.5, -.235), (.035, .04, .035), "rubber")
    g.bx(.17, .98, -.26, .2, .05, .16, "yellow")              # książka telefoniczna
    g.bx(.17, 1.03, -.26, .19, .004, .15, "white")
    for x, y, s in ((-.2, 1.8, "blossom"), (-.08, 1.88, "yellow"), (.2, 1.82, "white"), (.1, 1.95, "blossom")):
        g.quad((x, y, -.395), .1, .07, s)
    g.bx(0, 2.19, 0, .5, .02, .5, "lamp")


def parkometr(g):
    for x, z in around(4, .075, .78):
        bolt(g, (x, .05, z), (0, 1, 0), .011)
    g.ring((0, 1.29, .068), .08, .010, METAL, 18, "z")
    g.bx(0, 1.12, .068, .12, .07, .006, METAL)
    g.bx(-.03, 1.145, .073, .008, .03, .004, "black")
    g.cyl(.035, 1.155, .07, .09, .018, METAL, 10, axis="z")
    g.ring((0, 1.04, 0), .035, .014, DARK, 12)
    for i in range(7):
        a = math.pi * i / 6
        g.bx(math.cos(a) * .058, 1.285 + math.sin(a) * .058, .070, .008, .014, .003, "black")
    g.quad((0, .85, .034), .07, .11, "blue")


def stojak_rowery(g):
    for x, z in ((-.66, .02), (.13, -.03)):
        for s in (-1, 1):                                      # pedały, korba, łańcuch
            g.bar((x + s * .06, .3, z - .08), (x + s * .06, .3 - s * .15, z - .08 + s * .05), .016, METAL)
            g.bx(x + s * .11, .29 - s * .15, z - .08 + s * .05, .09, .02, .06, "rubber")
            g.rod((x + s * .17, .955, z + .35), (x + s * .27, .955, z + .33), .017, "rubber", 7)
        g.ring((x + .035, .3, z - .08), .075, .008, METAL, 14, "x")
        for y in (.23, .37):
            g.bar((x + .035, y, z - .08), (x + .035, .33 + (y - .3) * .4, z - .5), .009, DARK)
        g.ball((x, .92, z - .27), (.055, .025, .06), "rubber")
        g.ball((x, .92, z - .14), (.03, .02, .07), "rubber")
        g.cyl(x, .8, z + .46, z + .50, .035, "lamp", 10, axis="z")
        g.ring((x, .33, z + .5), .335, .006, METAL, 16, "x", .4, 2.6, 4)
        g.ring((x, .33, z - .5), .335, .006, METAL, 16, "x", .6, 3.0, 4)
    g.path([(-.8, .6, .1), (-.72, .5, .2), (-.66, .55, .28)], .012, "yellow")
    for x in (-.8, 0, .8):
        for z in (-.3, .3):
            g.cyl(x, z, 0, .015, .06, METAL, 10)


def pacholek(g):
    g.ring((0, .09, 0), .085, .02, DARK, 14)
    g.ring((0, .79, 0), .062, .016, DARK, 14)
    g.ring((0, .55, 0), .066, .009, DARK, 14)


def szafka_energetyczna(g):
    for s in (-1, 1):
        x = s * .44
        for y in (.3, .65, 1.0):
            g.rod((x, y, .185), (x, y + .07, .185), .013, DARK, 6)
        g.bx(s * .225, .16, .182, .40, .97, .008, METAL)
        for y in (.19, 1.09):
            for o in (-.17, .17):
                bolt(g, (s * .225 + o, y, .188), r=.009)
        for i in range(6):
            g.bx(s * .452, .75 + i * .045, 0, .008, .018, .22, "black")
    g.bx(.07, .6, .194, .05, .18, .012, DARK)
    g.bar((.07, .64, .21), (.07, .76, .21), .018, METAL)
    lab(g, (.24, .93, .192), .2, .2, "dave")
    g.poly([V(.13, .52, .194), V(.35, .55, .194), V(.33, .60, .194), V(.15, .565, .194)], "neon", V(0, 0, 1))   # bazgroł


def gazetomat(g):
    for x, s in ((-.27, "yellow"), (.27, "red")):
        g.bx(x, .50, .202, .40, .47, .012, DARK)
        g.quad((x, .74, .2105), .35, .41, "icon", 6.5 / 8)
        g.bx(x + .15, .86, .21, .06, .1, .03, METAL)
        g.bx(x + .15, .92, .226, .006, .025, .004, "black")
        lines(g, x, .34, .210, .22, 3, .04)
        g.bx(x, 1.02, .19, .47, .03, .05, s)
        for y in (.15, .45):
            for o in (-.2, .2):
                bolt(g, (x + o, y, .203), r=.009)


def slup_ogloszeniowy(g):
    for y in (.5, 2.24):
        g.ring((0, y, 0), .43, .018, DARK, 26)
    g.ring((0, 2.46, 0), .50, .035, DARK, 26)
    for i in range(12):
        a = R * i / 12
        P = [V(math.cos(a) * .475 * math.cos(q), 2.56 + .385 * math.sin(q), math.sin(a) * .475 * math.cos(q)) for q in np.linspace(0, 1.4, 6)]
        for p, q in zip(P, P[1:]):
            g.bar(p, q, .016, "copper")
        g.bx(math.cos(a) * .52, 2.43, math.sin(a) * .52, .035, .06, .035, "copper")
    for x, y, a in ((.18, 1.15, .02), (-.1, 1.95, -.03)):       # oderwana karteczka
        z = math.sqrt(.43 ** 2 - x * x) + .008
        g.quad((x, y, z), .13, .16, "white", n=(x, a, z))


def przystanek(g):
    for x in (-1.45, 1.45):
        g.bx(x, 0, -.5, .18, .02, .18, DARK)
        for a, b in around(4, .085, .78):
            bolt(g, (x + a, .02, -.5 + b), (0, 1, 0), .012)
        g.bar((x, 2.15, -.46), (x, 2.4, -.15), .035, DARK)
    g.box(-1.62, 1.62, 2.44, 2.47, .60, .66, METAL)
    g.box(-1.3, 1.3, 2.375, 2.395, -.12, -.02, "lamp")
    g.quad((-.95, 1.45, -.49), .36, .56, "white")
    g.box(-1.17, -.73, 1.13, 1.17, -.497, -.47, DARK)
    g.box(-1.17, -.73, 1.75, 1.79, -.497, -.47, DARK)
    for i in range(9):
        lines(g, -1.05, 1.68 - i * .055, -.486, .10, 1, .1)
        lines(g, -.86, 1.68 - i * .055, -.486, .12, 1, .1, "blue" if i == 0 else "black")
    for x in (-1.1, -.6, -.1, .4):
        g.bar((x, .5, -.40), (x, .5, -.12), .012, METAL)
    for z in (-.44, .38):
        g.bx(1.45, .33, z, .09, 1.9, .025, METAL)
    g.cyl(1.15, .25, 0, .55, .14, DARK, 14, r1=.16)              # kosz pod wiatą
    g.ring((1.15, .55, .25), .16, .012, METAL, 16)


def znak_ulica(g):
    for y in (2.2, 2.4, 1.92, 2.12):
        g.ring((0, y, 0), .036, .010, METAL, 12)
    g.ring((0, .03, 0), .05, .02, METAL, 12)


def znak(g):
    g.ring((0, .03, 0), .05, .02, METAL, 12)
    g.ring((0, 2.3, .012), .335, .012, METAL, 28, "z")
    for y in (2.15, 2.45):
        g.bx(0, y, -.02, .16, .03, .02, METAL)
        g.ring((0, y + .015, -.03), .036, .010, METAL, 12)
    g.quad((0, 1.6, .034), .07, .1, "white")                      # wlepka


def donica_a(g):
    for y, r in ((.12, .385), (.30, .415)):
        g.ring((0, y, 0), r, .014, "concrete", 26)
    for x, z in around(3, .27):
        g.bx(x, -.0, z, .1, .03, .1, DARK)
    g.ball((.3, .555, .24), (.03, .012, .03), "white")


def donica_b(g):
    for x in (-.58, .58):
        for y in (.09, .24, .39):
            for z in (-.24, .24):
                bolt(g, (x, y, z), (0, 0, 1 if z > 0 else -1), .010)
    for z in (-.215, .215):
        g.bx(0, .475, z, 1.22, .03, .06, "wood_dark")
    for x in (-.6, .6):
        g.bx(x, .475, 0, .06, .03, .44, "wood_dark")


def donica_c(g):
    g.cyl(0, 0, 0, .03, .19, "terracotta", 16)
    g.ring((0, .37, 0), .205, .015, "terracotta", 20)


def donica_d(g):
    g.ring((.25, .32, .06), .205, .014, "stone", 18)
    for y in (.12, .5):
        g.bx(-.18, y, 0, .355, .02, .355, METAL)


def worki_smieci(g):
    for x, z, r, y in ((-.3, 0, .27, 0), (.22, .05, .3, 0), (-.02, -.18, .24, 0), (-.02, .02, .22, .36)):
        for i in range(9):       # fałdy schodzące się do węzła
            a = R * i / 9 + x
            top = V(x + math.cos(a) * .03, y + r * 1.62, z + math.sin(a) * .03)
            m = V(x + math.cos(a) * r * .62, y + r * 1.42, z + math.sin(a) * r * .62)
            e = V(x + math.cos(a + .2) * r * .97, y + r * .95, z + math.sin(a + .2) * r * .97)
            g.rod(top, m, .012, "rubber", 6, .02)
            g.rod(m, e, .02, "rubber", 6, .004)
        g.ring((x, y + r * 1.62, z), .045, .012, "yellow", 10)
        for i in range(4):
            a = R * i / 4 + z * 9
            g.ball((x + math.cos(a) * r * .72, y + r * (.5 + .2 * (i % 2)), z + math.sin(a) * r * .72), (r * .36, r * .30, r * .36), "rubber")
    g.bx(.48, .10, -.055, .14, .05, .006, "white")
    g.ball((.0, .03, .33), (.07, .02, .05), "terracotta")
    g.rod((.1, .035, .35), (.22, .035, .30), .033, "red", 10)


def potykacz(g):
    for x in (-.32, .32):
        g.rod((x - .015, 1.06, .0), (x + .015, 1.06, 0), .022, METAL, 8)
    g.bar((.32, .3, -.2), (.32, .3, .2), .015, METAL)
    g.bar((-.32, 1.0, .055), (.32, 1.0, .055), .035, "wood_dark")
    g.bar((-.32, .1, .25), (.32, .1, .25), .035, "wood_dark")
    g.bar((.1, .185, .26), (.17, .185, .26), .016, "white")


def automat(g):
    for s in (-1, 1):
        g.bx(s * .455, .1, .366, .03, 1.75, .02, METAL)
    for a in ((-.12, .55, .62, .025), (-.12, 1.74, .62, .025)):
        g.bx(a[0], a[1], .375, a[2], a[3], .03, METAL)
    for x in (-.43, .19):
        g.bx(x, .55, .375, .025, 1.21, .03, METAL)
    for k in range(5):
        for i in range(6):
            x, y = -.35 + i * .092, .615 + k * .225
            g.rod((x, y + .135, .385), (x, y + .165, .385), .013, "white", 7)
            g.bx(x, y - .022, .384, .05, .018, .006, "yellow")
    g.bx(-.12, .235, .376, .5, .15, .02, DARK)
    g.bar((-.3, .385, .39), (.06, .385, .39), .02, METAL)
    g.bx(.33, .86, .376, .12, .02, .012, "black")
    g.bx(.33, .92, .376, .07, .03, .02, METAL)
    lines(g, 0, 1.85, .37, .6, 1, .1, "red", .05)
    for i in range(7):
        g.bx(.478, .3 + i * .05, 0, .008, .018, .4, "black")


def wozek_hotdog(g):
    for s in (-1, 1):
        for a, b in around(8, .19):
            g.bar((s * .735, .3, 0), (s * .735, .3 + a, b), .014, "red")
        g.ring((s * .72, .3, 0), .255, .014, "red", 20, "x")
        g.bx(s * .76, .5, 0, .02, .44, .66, METAL)
    for i in range(4):
        x = .05 + i * .09
        g.rod((x, 1.07, -.16), (x, 1.07, .14), .042, "cardboard", 9)
        P = [(x + (.012 if k % 2 else -.012), 1.123, -.11 + k * .03) for k in range(8)]
        g.path(P, .006, "yellow" if i % 2 else "red", 4)
    g.box(-.05, .45, 1.05, 1.06, -.22, .2, METAL)
    g.bar((-.55, 1.31, .0), (-.25, 1.31, .0), .025, DARK)
    for x in (-.62, -.18):
        g.rod((x, 1.27, -.26), (x + .06, 1.27, -.26), .015, METAL, 6)
    for i in range(3):
        g.bx(.6, 1.05 + i * .012, -.2, .16, .010, .16, "white")
    g.box(-.8, .8, .98, 1.0, .40, .43, "red")
    g.rod((-.3, .5, .30), (-.3, .5, .0), .1, "blue", 12)
    g.ball((.35, 2.53, -.2), .03, "yellow")


def parasol(g):
    P = around(8, 1.35)
    for a, b in P:
        g.bar((0, 2.38, 0), (a, 2.35 - .405, b), .014, METAL)
        g.bar((0, 1.75, 0), (a * .5, 2.18, b * .5), .012, METAL)
        g.ball((a, 1.945, b), .016, "white")
    g.cyl(0, 0, 1.70, 1.80, .04, "white", 12)
    g.ball((0, 2.44, 0), .035, "white")
    g.cyl(0, 0, .09, .3, .04, METAL, 12)
    g.rod((.03, .22, 0), (.09, .22, 0), .012, DARK, 6)


def kontener_smieci(g):
    for x in (-.8, -.4, 0, .4, .8):
        g.bar((x, .22, -.63), (x, 1.1, -.65), .05, "door")
    g.box(-.98, .98, .5, .56, .53, .60, "door")
    for s in (-1, 1):
        for z in (-.2, .2):
            g.bar((s * .985, .25, z), (s * 1.02, 1.08, z), .05, "door")
        g.rod((s * .3, 1.2, -.64), (s * .75, 1.2, -.64), .022, DARK, 8)
        g.bar((s * .35, 1.185, .50), (s * .65, 1.185, .50), .02, DARK) if s < 0 else None
    for i in range(3):
        g.bar((-.85 + i * .3, 1.225, -.55), (-.85 + i * .3, 1.20, .55), .03, "rubber")
    lab(g, (-.6, .85, .615), .3, .3, "waste", (0, -.17, 1))
    g.poly([V(.15, .62, .578), V(.62, .70, .59), V(.58, .78, .60), V(.2, .72, .592)], "neon", V(0, 0, 1))
    g.path([(.2, 1.12, .45), (.25, 1.2, .62), (.24, 1.0, .68)], .02, "terracotta")
    g.ball((-.75, .03, .75), (.09, .02, .07), "cardboard")


def recykling(g):
    for x, s in ((-1.25, "yellow"), (0, "blue"), (1.25, "copper")):
        for y, r in ((.1, .505), (.8, .555)):
            g.ring((x, y, 0), r, .022, s, 26)
        g.ring((x, 1.05, .515), .135, .025, DARK, 18, "z")
        for a, b in around(8, .53, .39):
            g.bar((x + a * .97, .14, b * .97), (x + a * 1.03, .78, b * 1.03), .025, s)
        lab(g, (x, .55, .568), .3, .3, "waste")
        g.cyl(x, 0, 1.40, 1.46, .09, DARK, 12)


def pacholek_drogowy(g):
    for y in (.26, .38, .5, .6):
        g.ring((0, y, 0), .15 - y * .165, .003, "white", 16, m=4)
    for x in (-.16, .16):
        for z in (-.16, .16):
            g.ball((x, .04, z), (.025, .012, .025), "rubber")
    g.ring((0, .72, 0), .031, .006, "red", 12)


def barierka(g):
    for x in (-.75, .75):
        for h in (.6, .9):
            bolt(g, (x, h, .032), r=.018)
        g.bar((x, .3, -.17), (x, .3, .17), .02, METAL)
        g.bx(x, 1.0, 0, .12, .05, .09, "yellow")
        for z in (-.25, .25):
            g.ball((x, .02, z), (.04, .02, .05), "rubber")
    g.ball((0, .06, -.02), (.26, .07, .13), "cloth")
    g.quad((0, .9, .033), .22, .1, "yellow")


def bariera_betonowa(g):
    for s in (-1, 1):
        g.path([(s * .55, .81, 0), (s * .55, .88, 0), (s * .40, .88, 0), (s * .40, .81, 0)], .012, "rust")
        g.rod((s * .98, .55, 0), (s * 1.03, .55, 0), .05, DARK, 8)
        for e in (-1, 1):
            g.bx(s * .45, .0, e * .29, .3, .06, .04, "black")
    for e in (-1, 1):
        g.quad((.0, .55, e * .142), .25, .12, "yellow", n=(0, .2, e))


def pomnik(g):
    y, b = 1.85, "copper"
    g.bx(0, .86, .668, .74, .38, .012, "copper")
    lines(g, 0, 1.18, .678, .56, 4, .075, "black", .02)
    for x in (-.4, .4):
        for h in (.85, 1.25):
            bolt(g, (x, h, .667), r=.018, slot="copper")
    for s in (-1, 1):                                   # szelki, kieszenie, buty, dłonie
        g.bar((s * .11, y + .98, .20), (s * .13, y + 1.5, .22), .035, b)
        g.ball((s * .22, y + .08, .12 + .1 * s), (.10, .08, .17), b)
        g.ball((s * .5, y + 2.07, .03), (.09, .05, .1), b)
        g.ball((s * .055, y + 1.83, .185), .017, "black")
        g.ball((s * .15, y + 1.8, .03), (.03, .045, .03), b)
    g.ring((0, y + .97, 0), .20, .025, b, 18)
    g.bx(0, y + .94, .21, .08, .06, .02, b)
    g.ball((0, y + 1.79, .2), (.03, .035, .04), b)
    g.bar((-.05, y + 1.715, .18), (.05, y + 1.715, .18), .014, "black")
    k = y + 2.1
    for x in (-.8, .8):
        for z in (-.3, .3):
            g.cyl(x, z, k - .08, k, .035, b, 8)
    for i in range(4):                                  # guziki oparcia i szwy poduch
        g.ball((-.66 + i * .44, k + .52, -.18), .022, b)
    for s in (-1, 1):
        g.ring((s * .42, k + .40, .08), .02, .008, b, 8)
        g.rod((s * .95, k + .58, -.4), (s * .95, k + .58, .4), .11, b, 14)
    g.rod((-.86, k + .72, -.3), (.86, k + .72, -.3), .10, b, 14)
    g.ball((.55, k + .86, -.28), (.09, .07, .14), "metal_light")   # gołąb
    g.ball((.55, k + .95, -.18), .045, "metal_light")
    g.rod((.55, k + .945, -.14), (.55, k + .94, -.10), .010, "yellow", 5, .002)
    g.poly([V(.5, k + .87, -.38), V(.6, k + .87, -.38), V(.58, k + .85, -.52), V(.52, k + .85, -.52)], DARK, V(0, 1, 0))


def fontanna(g):
    g.ring((0, .62, 0), 1.98, .04, "stone", 30)
    g.ring((0, .05, 0), 1.92, .06, "stone", 30)
    g.ring((0, 1.29, 0), .96, .035, "stone", 26)
    g.ring((0, 2.0, 0), .41, .025, "stone", 20)
    for y, r in ((.55, .26), (.95, .22), (1.55, .14)):
        g.ring((0, y, 0), r, .03, "stone", 18)
    for x, z in around(9, 1.2):
        g.cyl(x, z, .452, .456, .045, "yellow", 8)            # monety na szczęście
    for x, z in around(10, 1.23):
        g.ring((x, .455, z), .09, .010, "white", 10)
    for x, z in around(6, 1.965, .5):
        g.ball((x, .33, z), (.09, .09, .09), "stone")


def hustawka(g):
    for x in (-1.6, 1.6):
        g.ball((x, 2.25, 0), .075, "yellow")
        for z in (-.75, .75):
            g.cyl(x, z, 0, .05, .11, "concrete", 12)
    for x, a in ((-.75, .12), (.75, -.35)):
        for s in (-.22, .22):
            g.ring((x + s, 2.25, 0), .055, .013, METAL, 12, "x")
            for i in range(9):          # łańcuch
                p = V(x + s, 2.2, 0) + (V(x + s, .55, a) - V(x + s, 2.2, 0)) * (i + .5) / 9
                g.ball(p, (.014, .05, .014), METAL)
            g.rod((x + s, .5, a - .06), (x + s, .5, a + .06), .015, METAL, 6)
        g.bx(x, .497, a, .46, .012, .17, "rubber")
    g.poly([V(math.cos(q) * .45 - .75, .008, math.sin(q) * .65) for q in np.arange(14) * R / 14], "sand", V(0, 1, 0))
    g.poly([V(math.cos(q) * .45 + .75, .008, math.sin(q) * .65) for q in np.arange(14) * R / 14], "sand", V(0, 1, 0))


def zjezdzalnia(g):
    for x in (-.35, .35):
        for z in (-1.35, -.6):
            g.ball((x, 2.2, z), .055, "yellow")
            g.bx(x, 0, z, .14, .04, .14, DARK)
            bolt(g, (x, 1.38, z + .036), r=.016)
    for s in (-1, 1):
        g.box(s * .36 - .012, s * .36 + .012, 1.48, 1.72, -1.32, -.63, "yellow")
        g.cyl(1.6, -.97, s * .375 - .004, s * .375 + .004, .07, "blue", 12, axis="x")
    g.bar((-.27, 1.95, -.58), (.27, 1.95, -.58), .04, "red")
    for a, b in (((-.5, 2.2, -1.45), (.5, 2.2, -1.45)), ((-.5, 2.2, -.5), (.5, 2.2, -.5)), ((-.5, 2.56, -.97), (.5, 2.56, -.97))):
        g.rod(a, b, .025, "red", 8)
    for x in (-.27, .27):
        g.path([(x, 1.38, -1.4), (x, 1.85, -1.5), (x, 1.9, -1.36)], .02, METAL)
    g.poly([V(math.cos(q) * .6, .008, 1.95 + math.sin(q) * .5) for q in np.arange(14) * R / 14], "sand", V(0, 1, 0))


def bujak(g):
    spiral(g, (0, .06, 0), (0, .42, 0), .088, .014, METAL, 5)
    for s in (-1, 1):
        g.ball((s * .15, .6, -.05), (.05, .11, .2), "yellow")        # skrzydła
        g.ball((s * .13, .57, -.2), (.03, .07, .12), "yellow")
        g.rod((s * .2, .85, .1), (s * .27, .85, .1), .024, "rubber", 9)
        g.rod((s * .14, .42, .14), (s * .3, .42, .14), .022, "rubber", 9)
        g.ball((s * .105, 1.005, .372), .010, "white")
    g.ball((0, .68, -.38), (.08, .08, .1), "yellow")
    g.ball((0, .925, .47), (.065, .022, .085), "red")
    g.ball((0, 1.12, .24), (.025, .07, .04), "yellow")
    g.ball((0, .78, -.12), (.14, .03, .18), "red")
    for x, z in around(4, .17):
        bolt(g, (x, .04, z), (0, 1, 0), .016)


def karuzela(g):
    g.ring((0, .17, 0), .95, .04, "red", 30)
    for i in range(8):
        a = R * i / 8
        g.bar((math.cos(a) * .15, .213, math.sin(a) * .15), (math.cos(a) * .88, .208, math.sin(a) * .88), .02, METAL)
    for i in range(4):
        a = i * math.pi / 2 + .4
        c, s = math.cos(a), math.sin(a)
        g.ring((c * .85, .22, s * .85), .035, .014, METAL, 10)
        g.rod((c * .7, .765, s * .7), (c * .45, .785, s * .45), .032, "rubber", 9)
    g.ring((0, .875, 0), .235, .028, "blue", 22)
    g.ball((0, .9, 0), (.08, .035, .08), "yellow")


def stol_piknikowy(g):
    for s in (-1, 1):
        x = s * .65
        for i in range(5):
            bolt(g, (x, .767, -.34 + i * .17), (0, 1, 0), .010)
        for e in (-1, 1):
            for i in (0, 1):
                bolt(g, (x, .477, e * (.66 + i * .15)), (0, 1, 0), .010)
            bolt(g, (x + s * .045, .39, e * .48), (s, 0, 0), .018)
        g.bar((x, .4, 0), (s * .12, .71, 0), .05, "wood_dark")
    g.bx(-.35, .79, -.05, .30, .02, .30, "cardboard")
    g.cyl(-.35, -.05, .795, .815, .14, "yellow", 18)              # pizza
    for x, z in around(5, .085):
        g.cyl(-.35 + x, -.05 + z, .812, .822, .026, "red", 9)
    g.poly([V(-.52, .8, -.22), V(-.18, .8, -.22), V(-.18, 1.1, -.31), V(-.52, 1.1, -.31)], "cardboard", V(0, 0, 1))
    g.poly([V(-.52, .8, -.22), V(-.18, .8, -.22), V(-.18, 1.1, -.31), V(-.52, 1.1, -.31)], "cardboard", V(0, 0, -1))
    g.cyl(.62, -.2, .765, .87, .035, "red", 10)
    g.rod((.1, .80, .22), (.22, .80, .26), .033, "glass_block", 9)


def piaskownica(g):
    for a in (-.8, .8):
        for b in (-.8, .8):
            bolt(g, (a, .3, b), (0, 1, 0), .014)
    g.bar((-.05, .16, .35), (-.02, .16, .55), .02, "blue")
    g.poly([V(-.1, .165, .54), V(.05, .165, .56), V(.03, .165, .68), V(-.1, .165, .66)], "blue", V(0, 1, 0))
    for x, z in ((-.6, .5), (-.45, .62), (.65, .55)):
        g.cyl(x, z, .15, .22, .055, "sand", 10, r1=.04)
    g.ball((.62, .19, .15), .055, "red")
    g.bx(.42, .30, -.32, .09, .04, .02, "glass_block")


def grill_a(g):
    for k in range(3):
        a = k * R / 3 + math.pi / 2
        g.bx(math.cos(a) * .14, .60, math.sin(a) * .14, .05, .05, .05, DARK)
    g.ring((0, .815, 0), .298, .012, DARK, 24)
    for s in (-1, 1):
        g.path([(s * .29, .80, -.06), (s * .36, .82, -.06), (s * .36, .82, .06), (s * .29, .80, .06)], .013, "wood")
    g.cyl(.1, .1, 1.0, 1.012, .03, METAL, 10)
    g.quad((0, .93, .285), .085, .085, "label", 8.5 / 16, n=(0, .35, 1))   # termometr
    g.bar((-.33, .8, .1), (-.35, .45, .12), .012, METAL)              # szczypce
    g.bar((-.33, .8, .13), (-.36, .45, .14), .012, METAL)


def grill_b(g):
    for x in (-.06, .06):
        g.bar((x, .36, .285), (x, .58, .285), .018, DARK)
    for i in range(4):
        g.bx(-.3 + i * .2, .835, .33, .008, .022, .006, "white")
    g.cyl(0, 1.10, .245, .262, .05, METAL, 14, axis="z")
    lab(g, (0, 1.10, .264), .085, .085, "gauge")
    for s in (-1, 1):
        g.bar((s * .25, 1.0, .27), (s * .25, 1.0, .32), .02, METAL)
        for i in range(3):
            g.bar((s * .64 - .12 + i * .12, .845, -.22), (s * .64 - .12 + i * .12, .845, .22), .006, "wood_dark")
    g.path([(.63, .44, 0), (.63, .5, .05), (.5, .55, .1), (.42, .5, .05)], .014, "yellow")
    g.cyl(.63, 0, .40, .47, .045, METAL, 10)
    g.cyl(-.62, .05, .84, .98, .03, "red", 9)
    g.bar((-.75, .8, .25), (-.75, .5, .27), .014, METAL)


def stol_ogrodowy(g):
    for s in (-1, 1):
        for i in range(6):
            bolt(g, (s * .66, .742, -.4 + i * .16), (0, 1, 0), .009)
        for z in (-.38, .38):
            g.bar((s * .64, .5, z), (s * .5, .64, z), .035, "wood_dark")


def stol_okragly(g):
    for x, z in around(3, .27):
        g.rod((0, .1, 0), (x, .02, z), .025, "white", 8)
    g.ring((0, .72, 0), .553, .018, "white", 28)
    g.ring((0, .4, 0), .037, .012, "white", 12)


def krzeslo_a(g):
    for s in (-1, 1):
        bolt(g, (s * .225, .24, .10), (s, 0, 0), .018)
        for h in (.68, .8):
            bolt(g, (s * .2, h + .02, -.09 - (h - .66) * .5), (0, 0, 1), .009)
    g.bar((-.2, .12, .16), (.2, .12, .16), .025, "wood_dark")


def lezak(g):
    for s in (-1, 1):
        for z in (.75, -.25):
            bolt(g, (s * .33, .26, z), (s, 0, 0), .014)
        g.bar((s * .3, .3, -.55), (s * .3, .56, -.6), .03, "wood_dark")
        g.cyl(.075, -.3, s * .33, s * .37, .075, "wood", 14, axis="x")
    g.ball((0, .74, -.72), (.2, .05, .09), "awning")
    g.ball((.14, .36, .55), (.09, .02, .06), "yellow")


def hustawka_ogrodowa(g):
    for s in (-1, 1):
        g.rod((s * .95, .05, .55), (s * .95, .05, -.6), .022, DARK, 7)
        for i in range(6):
            p = V(s * .7, 1.7, .05) + (V(s * .7, .52, .22) - V(s * .7, 1.7, .05)) * (i + .5) / 6
            g.ball(p, (.013, .05, .013), METAL)
        g.ball((s * .5, .58, .02), (.18, .16, .09), "yellow" if s > 0 else "white")
    g.rod((-.86, 1.76, 0), (.86, 1.76, 0), .028, DARK, 9)
    for i in range(3):
        g.ball((-.45 + i * .45, .74, -.185), .018, "white")
    n = 16
    for e in (-1, 1):         # falbana daszka
        for i in range(n):
            a, b = -1 + 2 * i / n, -1 + 2 * (i + 1) / n
            for q in (1, -1):
                g.poly([V(a, 1.66, e * .62), V(b, 1.66, e * .62), V(b - .02, 1.59, e * .625), V((a + b) / 2, 1.565, e * .625), V(a + .02, 1.59, e * .625)], "awning", V(0, 0, e * q), uv2=[(i * .25, 0)] * 5)


def trampolina(g):
    for x, z in around(24, 1.24):
        g.bar((x, .697, z), (x * 1.07, .70, z * 1.07), .012, METAL)
    for x, z in around(6, 1.36):
        g.rod((x, .9, z), (x, 2.12, z), .042, "blue", 9)
    g.ring((0, 2.2, 0), 1.345, .014, "blue", 30)
    g.poly([V(-.08, .70, -.02), V(.08, .70, -.02), V(.08, .70, .02), V(-.08, .70, .02)], "white", V(0, 1, 0))
    g.ball((-.5, .78, .3), .08, "red")


def basenik(g):
    for i in range(3):
        g.ring((0, .175 + i * .15 - .07, 0), 1.035, .006, "white" if i != 1 else "blue", 26, m=3)
    g.cyl(1.05, 0, .40, .44, .022, "white", 8)
    g.ball((.41, .52, .345), .009, "black")
    g.ball((.31, .52, .345), .009, "black")
    g.path([(-1.1, .02, .5), (-1.02, .25, .42), (-.95, .5, .38), (-.88, .42, .34)], .016, "copper")
    g.ball((-.35, .375, -.05), .055, "white")


def krasnal_a(g):
    g.bx(0, .148, .128, .045, .04, .02, "yellow")
    for s in (-1, 1):
        g.ball((s * .034, .398, .093), .012, "white")
        g.ball((s * .034, .398, .103), .006, "black")
        g.ball((s * .045, .362, .085), .02, "blossom")
        g.ball((s * .085, .37, .02), (.018, .026, .018), "terracotta")
        g.ball((s * .04, .353, .098), (.036, .013, .016), "white")
        g.ball((s * .035, .418, .09), (.02, .007, .010), "white")
    g.ball((-.17, .165, .09), .03, "terracotta")
    g.ball((.17, .335, .115), .03, "terracotta")
    g.ring((0, .415, 0), .1, .018, "red", 16)
    for y in (.21, .255):
        g.ball((0, y, .118 - (y - .2) * .1), .009, "yellow")
    g.path([(.205, .355, .13), (.225, .36, .13), (.225, .41, .13), (.205, .415, .13)], .007, "yellow")
    for x, z in ((.16, .12), (.18, .14), (.175, .115)):
        g.ball((x, .463, z), .02, "white")
    g.ball((0, .69, 0), .014, "red")


def krasnal_b(g):
    g.ring((0, .22, .03), .115, .014, "black", 16)
    for s in (-1, 1):
        g.ball((s * .1, .105, -.12), .03, "terracotta")
        g.ball((s * .034, .285, -.34), .012, "white")
    g.ball((0, .20, -.325), (.07, .08, .04), "white")
    g.ball((.02, .335, .13), .007, "bark")


def flaming(g):
    for s in (-1, 1):
        g.ball((s * .085, .56, -.06), (.03, .085, .16), "blossom")
        for i in range(3):
            g.ball((s * .06, .56 - i * .02, -.17 - i * .035), (.035, .03, .07), "blossom")
        g.ball((s * .037, .985, .215), .008, "black")
        g.ball((s * .045, .24, 0), .014, DARK)
        for a in (-.4, 0, .4):
            g.bar((s * .05, .008, 0), (s * .05 + math.sin(a) * .05, .008, .05), .008, DARK)
    g.ball((0, .955, .245), (.022, .02, .035), "white")


def taczka(g):
    P = [(.33, .605, -.38), (.33, .605, .48), (-.33, .605, .48), (-.33, .605, -.38), (.33, .605, -.38)]
    g.path(P, .014, METAL, 6)
    g.ring((0, .18, .62), .155, .04, "rubber", 20, "x", m=8)
    for x, y in around(5, .05):
        g.bx(.047, .175 + x, .62 + y, .006, .012, .012, DARK)
    g.bar((-.27, .2, -.25), (.27, .2, -.25), .02, METAL)
    g.bx(.19, .93, -.52, .12, .03, .04, "wood")
    for s in (-1, 1):
        bolt(g, (s * .15, .30, .30), (s, 0, 0), .014)


def kompostownik(g):
    for x in (-.5, .5):
        for z in (-.5, .5):
            for i in range(5):
                bolt(g, (x, .11 + i * .17, z + (.045 if z > 0 else -.045)), (0, 0, z), .010)
    g.path([(.1, .9, .1), (.2, .95, .16), (.3, .9, .12)], .022, "yellow")
    g.ball((-.2, .9, .12), (.06, .05, .06), "terracotta")
    g.ball((-.05, .91, -.2), (.05, .03, .06), "white")


def drewutnia(g):
    for x in (-.85, .85):
        g.bar((x, 1.1, .3), (x * .75, 1.42, .3), .04, "wood_dark")
        g.bar((x, .5, -.28), (x, .5, .28), .035, "wood_dark")
    g.bar((-.9, 1.42, .44), (.9, 1.42, .44), .05, "wood_dark")
    for i in range(7):
        a = i * 2.4
        g.ball((1.15 + math.cos(a) * .28, .015, .1 + math.sin(a) * .26), (.05, .012, .02), "wood")


def suszarka(g):
    for x in np.linspace(-1.0, 1.0, 11):
        g.bx(x, 1.71, .0, .015, .06, .03, "wood")
    g.cyl(-.6, .45, 0, .22, .2, "white", 14, r1=.26)
    g.ring((-.6, .22, .45), .26, .014, "white", 20)
    g.ball((-.6, .25, .45), (.2, .09, .2), "cloth")


def buda(g):
    g.bx(0, .0, 0, .9, .06, .95, "wood_dark")
    g.path([(.32, .1, .5), (.45, .03, .62), (.6, .02, .55), (.7, .02, .7)], .010, METAL)
    g.ball((.72, .04, .72), .04, "red")


def poidlo(g):
    for y, r in ((.12, .14), (.62, .085)):
        g.ring((0, y, 0), r, .025, "stone", 18)


def paleta_kartony(g):
    z = .53
    for x, y in ((-.28, .25), (.28, .58), (-.28, .91)):
        lab(g, (x, y + .07, z + .003), .17, .14, "barcode")
    for x in (-.28, .28):
        for y in (.15, .48, .81):
            g.bx(x, y, z - .004, .045, .31, .006, "sand")


def beczka(g):
    for y in (.02, .30, .60, .88):
        g.ring((0, y, 0), .292, .012, "blue" if g.name == "beczka_a" else "rust", 22)
    g.cyl(.14, .1, .89, .915, .035, METAL, 10)
    g.cyl(-.16, -.06, .89, .905, .02, METAL, 8)
    if g.name == "beczka_a":
        lab(g, (0, .45, .306), .24, .24, "clear")


def koksownik(g):
    for i in range(3):
        for a, b in around(9, .296, i * .35):
            g.ball((a * .985, .2 + i * .18, b * .985), (.02, .02, .02), "black")
    for i in range(9):
        a = i * 2.4
        q = .2 * (i / 9) ** .5
        g.ball((math.cos(a) * q, .86, math.sin(a) * q), (.06, .05, .06), "lamp" if i % 3 == 0 else "black")
    for i in range(5):       # płomienie
        a = i * R / 5
        p = V(math.cos(a) * .1, .84, math.sin(a) * .1)
        g.rod(p, p + V(math.cos(a) * .04, .20 + .1 * (i % 2), math.sin(a) * .04), .05, "lamp", 8, .002)


def ibc(g):
    g.cyl(0, .0, 1.12, 1.16, .13, "red", 16)
    lab(g, (-.09, .77, .517), .15, .15, "voltage")
    lab(g, (.09, .77, .517), .15, .15, "plate")


def zbiornik(g):
    for s in (-1, 1):
        for x in (-.55, .55):
            bolt(g, (x, .15, s * .95 + s * .126), (0, 0, s), .03, "rust")
        g.ring((0, 1.25, s * 1.45), .85, .022, "white", 30, "z")
    g.ring((0, 2.23, 0), .26, .02, METAL, 18)
    for x, z in around(8, .2):
        bolt(g, (x, 2.25, z), (0, 1, 0), .018)
    g.cyl(0, -.7, 2.05, 2.35, .035, METAL, 10)
    g.cyl(0, -.7, 2.35, 2.42, .07, "yellow", 12)
    g.ring((.4, .55, -1.72), .1, .014, "red", 16, "z")
    for s in (-1, 1):
        g.bar((.4, .55, -1.72), (.4 + s * .1, .55, -1.72), .012, "red")


def toi_toi(g):
    for i in range(3):
        g.bx(.0, .3 + i * .55, .556, .62, .02, .008, "white")
    for y in (.35, 1.1, 1.85):
        g.rod((-.37, y, .57), (-.37, y + .1, .57), .016, METAL, 7)
    for s in (-1, 1):
        for z in (-.3, 0, .3):
            g.bx(s * .556, .25, z, .02, 1.5, .05, "blue")
        g.bx(s * .3, .0, .62, .18, .05, .12, DARK)
    g.bx(.24, 1.28, .575, .05, .03, .012, "copper")


def agregat(g):
    lab(g, (-.25, .85, .905), .28, .28, "voltage")
    lab(g, (.25, .85, .905), .3, .2, "plate")
    lab(g, (.56, .85, -.35), .3, .3, "dave", (1, 0, 0))
    for x in (-.45, .45):
        for y in (.36, 1.08):
            bolt(g, (x, y, .9), r=.014)


def skrzynie(g):
    lab(g, (-.32, .42, .487), .3, .3, "barcode")
    lab(g, (.62, .3, .487), .24, .24, "couch")


def kontener_a(g):
    for x in (-.53, .53):
        lab(g, (x, 1.55, 2.448), .34, .34, "clear" if x < 0 else "plate")


MAP = {"kontener_b": kontener_a, "znak_30": znak, "znak_zakaz": znak, "potykacz_a": potykacz, "potykacz_b": potykacz, "beczka_a": beczka, "beczka_b": beczka}


def add(name, g):
    fn = MAP.get(name) or globals().get(name)
    if not callable(fn):
        return
    box = g.hit
    if box is None:              # kolizja liczona z samej bryły, detale jej nie powiększają
        p = np.array([v[:3] for v in g.tri["b"]])
        box = [p[:, 0].min(), p[:, 0].max(), max(0.0, p[:, 1].min()), p[:, 1].max(), p[:, 2].min(), p[:, 2].max()]
    fn(g)
    g.hit = box

