"""Rzeczy z ogrodów i podwórek."""
import math

from kit import Decor, V, unit
from street import parasol


def smietnik(n, slot):
    """Pojemnik na kółkach (przód +Z)."""
    g = Decor(n)
    c = [[[V(x * (.28 if y else .22), .06 + y * .9, z * (.34 if y else .26)) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, slot, "b", ("y1",))
    g.box(-.31, .31, .92, .98, -.36, .36, slot)
    c = [[[V(x * .31, .98 + y * (.09 if z < 0 else .03), z * .37) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, slot)
    g.bar((-.24, 1.0, -.43), (.24, 1.0, -.43), .035, slot)
    for s in (-1, 1):
        g.bar((s * .22, .97, -.34), (s * .22, 1.0, -.43), .035, slot)
        g.wheel(s * .24, -.27, .1, .05, "metal_dark")
    g.quad((0, .62, .318), .22, .22, "label", 9.5 / 16, n=(0, -.08, 1))
    for s in (-1, 1):       # przetłoczenia ścianek i zawiasy klapy
        g.bar((s * .17, .10, .268), (s * .215, .88, .334), .025, slot)
        g.bar((s * .235, .12, -.15), (s * .292, .9, -.2), .025, slot)
        g.bar((s * .235, .12, .12), (s * .292, .9, .16), .025, slot)
        g.rod((s * .16, 1.0, -.40), (s * .10, 1.0, -.40), .03, "metal_dark", 6)
        g.bar((s * .27, 1.025, .30), (s * .27, 1.085, -.28), .03, slot)
    g.box(-.33, .33, .88, .925, -.37, .37, slot)
    g.rod((-.24, .1, -.27), (.24, .1, -.27), .018, "metal_light", 6)
    g.box(-.12, .12, 1.0, 1.02, .37, .40, slot)
    return g


def listy(n, typ):
    g = Decor(n)
    if typ == 0:     # amerykańska
        g.bx(0, 0, 0, .09, 1.05, .09, "wood")
        g.bar((0, .75, .02), (0, 1.03, .2), .05, "wood")
        g.box(-.1, .1, 1.05, 1.17, -.24, .24, "door")
        for i in range(6):
            a, b = math.pi * i / 6, math.pi * (i + 1) / 6
            q = [V(math.cos(c) * .1, 1.17 + math.sin(c) * .1, z) for c, z in ((a, -.24), (b, -.24), (b, .24), (a, .24))]
            g.poly(q, "door", V(math.cos((a + b) / 2), math.sin((a + b) / 2), 0))
            for s in (-1, 1):
                g.poly([V(0, 1.17, s * .24), V(math.cos(a) * .1, 1.17 + math.sin(a) * .1, s * .24), V(math.cos(b) * .1, 1.17 + math.sin(b) * .1, s * .24)], "door", V(0, 0, s))
        g.bx(0, 1.16, .25, .05, .03, .02, "metal_light")
        g.bx(.112, 1.12, .05, .015, .18, .03, "red")
        g.bx(.112, 1.26, .09, .015, .05, .1, "red")
    elif typ == 1:   # skrzynka z daszkiem
        g.bx(0, 0, 0, .07, 1.0, .07, "metal_dark")
        g.bx(0, 1.0, 0, .36, .3, .17, "door")
        for s in (-1, 1):
            g.poly([V(-.21, 1.29, s * .13), V(.21, 1.29, s * .13), V(.21, 1.39, 0), V(-.21, 1.39, 0)], "metal_dark", V(0, 1, s))
            g.poly([V(s * .18, 1.3, -.085), V(s * .18, 1.3, .085), V(s * .18, 1.37, 0)], "door", V(s, 0, 0))
        g.bx(0, 1.2, .088, .24, .025, .01, "black")
        g.bx(0, 1.05, .088, .12, .08, .01, "metal_light")
    else:            # domek dla ptaków zamiast skrzynki
        g.bx(0, 0, 0, .1, .95, .1, "bark")
        g.bx(0, .95, 0, .3, .28, .26, "wood")
        for s in (-1, 1):
            c = [[[V(s * (0 if i else .22), (1.42 if i else 1.2) + j * .03, k * .18) for k in (-1, 1)] for j in (0, 1)] for i in (0, 1)]
            g.hexa(c, "red")
            g.poly([V(-.15, 1.23, s * .13), V(.15, 1.23, s * .13), V(0, 1.38, s * .13)], "wood", V(0, 0, s))
        g.cyl(0, 1.14, .131, .134, .045, "black", 9, axis="z")
        g.bx(0, 1.0, .133, .2, .03, .01, "black")
    return g


def grill(n, gaz):
    g = Decor(n)
    if gaz:
        g.box(-.42, .42, .12, .75, -.26, .26, "metal_dark")
        g.box(-.4, -.01, .16, .7, .26, .275, "metal_light")
        g.box(.01, .4, .16, .7, .26, .275, "metal_light")
        g.box(-.45, .45, .75, .88, -.28, .3, "metal_light")
        for i in range(4):
            g.cyl(-.3 + i * .2, .815, .3, .33, .03, "black", 8, axis="z")
        c = [[[V(x * .43, .88 + y * (.32 if z < 0 else .16), z * .27) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)]
        g.hexa(c, "red")
        g.bar((-.25, 1.0, .31), (.25, 1.0, .31), .03, "metal_light")
        for s in (-1, 1):
            g.box(s * .64 - .18, s * .64 + .18, .8, .84, -.24, .24, "wood")
            g.wheel(s * .36, -.18, .07, .04)
            g.bx(s * .36, 0, .18, .05, .12, .05, "metal_dark")
        g.cyl(.63, 0, .0, .42, .13, "blue", 9)
    else:
        for i in range(3):
            a = i * math.tau / 3 + math.pi / 2
            g.rod((math.cos(a) * .34, 0, math.sin(a) * .34), (math.cos(a) * .14, .62, math.sin(a) * .14), .016, "metal_light", 5)
        for k in range(3):
            a, b = math.pi / 2 * k / 3, math.pi / 2 * (k + 1) / 3
            g.cyl(0, 0, .82 - math.sin(b) * .24, .82 - math.sin(a) * .24, max(math.cos(b) * .29, .001), "red", 14, r1=math.cos(a) * .29, cap=False)
        g.cyl(0, 0, .8, .83, .3, "metal_dark", 14)
        g.dome(0, .83, 0, .29, .2, "red", 14, 3)
        g.path([(-.07, 1.02, 0), (-.06, 1.1, 0), (.06, 1.1, 0), (.07, 1.02, 0)], .014, "wood", 5)
        g.cyl(0, 0, .22, .24, .16, "metal_light", 10)
        for s in (-1, 1):
            g.wheel(s * .28, -.17, .07, .04)
    return g


def stol(n, okragly):
    g = Decor(n)
    if okragly:
        g.cyl(0, 0, .7, .74, .55, "white", 16)
        g.cyl(0, 0, .68, .7, .55, "white", 16, cap=False)
        g.ring((0, .7, 0), .55, .02, "white", 16, m=4)
        g.cyl(0, 0, 0, .04, .28, "white", 12)
        g.cyl(0, 0, .04, .7, .035, "white", 8)
    else:
        for i in range(6):
            g.bx(0, .7, -.4 + i * .16, 1.5, .04, .145, "wood")
        for s in (-1, 1):
            for z in (-.38, .38):
                g.bx(s * .66, 0, z, .07, .7, .07, "wood_dark")
            g.bx(s * .66, .62, 0, .05, .08, .76, "wood_dark")
        g.bx(0, .62, .38, 1.3, .08, .04, "wood_dark")
        g.bx(0, .62, -.38, 1.3, .08, .04, "wood_dark")
    g.cyl(.2, .12, .74, .86, .032, "glass_block", 7)      # kubek, butelka, talerz
    g.cyl(-.18, -.1, .74, .93, .035, "plant", 7)
    g.cyl(-.18, -.1, .93, 1.02, .032, "plant", 7, r1=.013)
    g.cyl(.05, -.22, .74, .755, .1, "white", 10, r1=.12)
    return g


def krzeslo(n, typ):
    g = Decor(n)
    if typ == 0:     # drewniane składane
        for s in (-1, 1):
            g.bar((s * .2, 0, .22), (s * .2, .9, -.22), .035, "wood_dark")
            g.bar((s * .18, 0, -.2), (s * .18, .45, .2), .035, "wood_dark")
        for i in range(4):
            g.bx(0, .44, .19 - i * .11, .42, .025, .09, "wood")
        for h in (.66, .78):
            g.bx(0, h, -.115 - (h - .66) * .5, .42, .08, .02, "wood")
    else:            # plastikowe
        c = [[[V(x * .23, .4 + y * .04, z * .22) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)]
        g.hexa(c, "white")
        for x in (-1, 1):
            for z in (-1, 1):
                g.bar((x * .25, 0, z * .25), (x * .2, .42, z * .2), .045, "white")
            g.path([(x * .24, .42, .2), (x * .26, .64, .16), (x * .24, .66, -.2)], .02, "white", 5)
        for i in range(5):
            g.bar((-.18 + i * .09, .44, -.2), (-.2 + i * .1, .84, -.3), .045, "white")
        g.bar((-.24, .84, -.3), (.24, .84, -.3), .05, "white")
    g.hit = [-.24, .24, 0, .88, -.27, .27]
    return g


def parasol_ogrodowy(n):
    g = Decor(n)
    g.cyl(0, 0, 0, .09, .24, "concrete", 12)
    parasol(g, 0, 0, .09, 2.35, 1.35, "blue", "white")
    g.hit = [-.12, .12, 0, 2.3, -.12, .12]
    return g


def lezak(n):
    g = Decor(n)
    for s in (-1, 1):
        g.bar((s * .3, .3, .9), (s * .3, .3, -.3), .045, "wood_dark")
        g.bar((s * .3, .3, -.3), (s * .3, .78, -.85), .045, "wood_dark")
        for z in (.75, -.25):
            g.bx(s * .3, 0, z, .05, .3, .05, "wood_dark")
    for i in range(9):
        g.bx(0, .31, .85 - i * .135, .6, .025, .1, "wood")
    a, b = V(0, .33, -.3), V(0, .81, -.85)
    n1 = V(0, .55, .48)
    for i in range(5):
        p = a + (b - a) * (i + .5) / 5
        g.bar(p - V(.3, 0, 0), p + V(.3, 0, 0), .05, "wood")
    g.poly([V(-.25, .345, .85), V(.25, .345, .85), V(.25, .345, -.28), V(-.25, .345, -.28)], "awning", V(0, 1, 0), uv2=[(0, 0), (1.5, 0), (1.5, 1), (0, 1)])
    c = b - (b - a) * .1 + n1 * .06
    g.poly([V(-.25, .36, -.28), V(.25, .36, -.28), V(.25, c[1], c[2]), V(-.25, c[1], c[2])], "awning", n1, uv2=[(0, 0), (1.5, 0), (1.5, 1), (0, 1)])
    return g


def hustawka_ogrodowa(n):
    g = Decor(n)
    for s in (-1, 1):
        g.rod((s * .95, 0, .55), (s * .85, 1.75, 0), .03, "metal_dark")
        g.rod((s * .95, 0, -.6), (s * .85, 1.75, 0), .03, "metal_dark")
        g.bar((s * .7, 1.72, .05), (s * .7, .5, .22), .018, "metal_light")
        g.bar((s * .7, 1.72, -.05), (s * .7, .9, -.3), .018, "metal_light")
        g.bx(s * .7, .62, -.02, .05, .04, .5, "metal_dark")
    g.bx(0, .4, 0, 1.4, .13, .5, "awning")
    c = [[[V(x * .7, .5 + y * .48, -.24 - y * .1 - z * .1) for z in (0, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, "awning")
    for e in (1, -1):
        for s in (-1, 1):
            g.poly([V(-1, 1.82, 0), V(1, 1.82, 0), V(1, 1.66, s * .62), V(-1, 1.66, s * .62)], "awning", V(0, e, .2 * s * e), uv2=[(0, 0), (4, 0), (4, 1), (0, 1)])
    return g


def trampolina(n):
    g = Decor(n)
    g.ring((0, .7, 0), 1.35, .05, "blue", 20, m=5)
    for e in (1, -1):
        g.poly([V(math.cos(a) * 1.25, .69, math.sin(a) * 1.25) for a in [i * math.tau / 20 for i in range(20)]], "rubber", V(0, e, 0))
    g.cyl(0, 0, .705, .706, 1.38, "blue", 20, r1=1.12, cap=False)
    for i in range(6):
        a = i * math.tau / 6
        c, s = math.cos(a), math.sin(a)
        g.rod((c * 1.36, 0, s * 1.36), (c * 1.36, 2.2, s * 1.36), .025, "metal_light", 5)
        g.ball((c * 1.36, 2.22, s * 1.36), .05, "yellow", 0)
    for h in (1.2, 1.7, 2.15):
        g.ring((0, h, 0), 1.33, .008, "black", 20, m=3)
    for i in range(40):
        a = i * math.tau / 40
        g.bar((math.cos(a) * 1.33, .75, math.sin(a) * 1.33), (math.cos(a) * 1.33, 2.15, math.sin(a) * 1.33), .006, "black")
    return g


def basenik(n):
    g = Decor(n)
    for i, s in enumerate(("blue", "white", "blue")):
        g.ring((0, .1 + i * .15, 0), .95, .095, s, 18, m=6)
    g.poly([V(math.cos(a) * .93, .34, math.sin(a) * .93) for a in [i * math.tau / 18 for i in range(18)]], "water", V(0, 1, 0))
    g.ball((.35, .39, .2), (.1, .08, .14), "yellow", 1)
    g.ball((.35, .5, .3), .06, "yellow", 1)
    g.bx(.35, .48, .37, .04, .02, .05, "red")
    g.ring((-.35, .37, -.25), .2, .06, "red", 12, m=5)
    return g


def krasnal(n, typ):
    """Krasnal ogrodowy: z piwem albo wypięty."""
    g = Decor(n)
    if typ == 0:
        for s in (-1, 1):
            g.ball((s * .06, .05, .03), (.055, .05, .09), "black", 0)
        g.cyl(0, 0, .06, .3, .13, "blue", 9, r1=.1)
        g.cyl(0, 0, .15, .18, .135, "black", 9, cap=False)
        g.ball((0, .37, .02), .085, "terracotta", 1)
        g.ball((0, .31, .07), (.085, .11, .05), "white", 1)
        g.ball((0, .375, .1), .025, "red", 0)
        g.cyl(0, 0, .41, .68, .105, "red", 9, r1=.005)
        g.rod((-.12, .27, 0), (-.17, .17, .08), .035, "blue", 6)
        g.rod((.12, .27, 0), (.17, .33, .11), .035, "blue", 6)
        g.cyl(.17, .13, .33, .43, .035, "yellow", 7)
        g.cyl(.17, .13, .43, .46, .04, "white", 7)
    else:
        for s in (-1, 1):
            g.rod((s * .07, 0, 0), (s * .06, .2, .02), .05, "blue", 7)
            g.ball((s * .07, .035, .04), (.05, .04, .08), "black", 0)
            g.ball((s * .055, .26, .07), .08, "terracotta", 1)
            g.rod((s * .1, .3, -.12), (s * .1, .12, -.12), .03, "red", 6)
        g.rod((0, .25, .02), (0, .3, -.2), .1, "red", 8)
        g.ball((0, .27, -.27), .08, "terracotta", 1)
        g.rod((0, .25, -.3), (0, .12, -.52), .09, "red", 8, .005)
        g.rod((-.12, .15, .02), (.12, .15, .02), .07, "blue", 7)
    return g


def flaming(n):
    g = Decor(n)
    for s in (-1, 1):
        g.bar((s * .05, 0, 0), (s * .04, .45, 0), .014, "metal_dark")
    g.ball((0, .55, -.02), (.11, .12, .2), "blossom", 1)
    g.ball((0, .57, -.2), (.05, .06, .1), "blossom", 0)
    g.path([(0, .6, .13), (0, .72, .23), (0, .86, .2), (0, .95, .13), (0, .97, .2)], .025, "blossom", 6)
    g.ball((0, .97, .2), .045, "blossom", 1)
    g.rod((0, .97, .23), (0, .91, .31), .02, "black", 5, .005)
    return g


def taczka(n):
    g = Decor(n)
    c = [[[V(x * (.32 if y else .2), .32 + y * .28, z * (.42 if y else .26) + .05) for z in (-1, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, "copper", "b", ("y1",))
    g.poly([V(-.3, .55, -.34), V(.3, .55, -.34), V(.3, .55, .43), V(-.3, .55, .43)], "soil", V(0, 1, 0))
    g.ball((0, .55, .05), (.27, .16, .34), "soil", 1)
    g.rod((-.04, .18, .62), (.04, .18, .62), .18, "rubber", 12)
    g.rod((-.045, .18, .62), (.045, .18, .62), .08, "yellow", 8)
    for s in (-1, 1):
        g.path([(s * .06, .18, .62), (s * .2, .32, .2), (s * .27, .5, -.85)], .02, "metal_light", 5)
        g.rod((s * .27, .5, -.85), (s * .28, .52, -.98), .026, "rubber", 6)
        g.path([(s * .21, .33, -.1), (s * .24, 0, -.3)], .018, "metal_light", 5)
    g.bar((.05, .6, .1), (.18, .95, -.5), .03, "wood")
    g.hit = [-.33, .33, 0, .7, -.95, .8]
    return g


def kompost(n):
    g = Decor(n)
    for i in range(5):
        h = .05 + i * .17
        for s in (-1, 1):
            g.bx(0, h, s * .5, 1.1, .12, .035, "wood_dark")
            g.bx(s * .5, h, 0, .035, .12, 1.0, "wood_dark")
    for x in (-.5, .5):
        for z in (-.5, .5):
            g.bx(x, 0, z, .08, .95, .08, "wood")
    g.crown([(0, .5, 0, .48, .4, .48)], "soil", rough=.12)
    for i in range(7):
        a = i * 2.4
        g.tuft(math.cos(a) * .2, math.sin(a) * .2, .95, 3, .1)
    return g


def drewutnia(n):
    g = Decor(n)
    for x in (-.85, .85):
        g.bx(x, 0, .3, .08, 1.45, .08, "wood_dark")
        g.bx(x, 0, -.3, .08, 1.65, .08, "wood_dark")
    c = [[[V(x * 1.0, 1.42 + (0 if z else .24) + y * .05, (.45 if z else -.45)) for z in (0, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, "shingle")
    g.bx(0, .06, 0, 1.7, .06, .6, "wood_dark")
    r = .085
    for k in range(7):
        for i in range(9 - k % 2):
            x = -.72 + i * .178 + (k % 2) * .09
            y = .12 + r + k * .152
            z = .3 + g.rng.uniform(-.03, .03)
            g.cyl(x, y, -.28, z, r, "bark", 7, axis="z", cap=False)
            for end, s in ((z, 1), (-.28, -1)):
                g.poly([V(x + math.cos(a) * r, y + math.sin(a) * r, end) for a in [q * math.tau / 7 for q in range(7)]], "wood", V(0, 0, s))
    g.bx(1.15, 0, .1, .3, .3, .3, "bark")
    g.bar((1.15, .3, .1), (1.4, .75, .2), .03, "wood")
    g.bx(1.17, .28, .1, .06, .12, .2, "metal_light")
    return g


def grzadka(n, L):
    g = Decor(n)
    for s in (-1, 1):
        g.bx(s * .5, 0, 0, .06, .26, L, "wood")
        g.bx(0, 0, s * (L / 2 - .03), .94, .26, .06, "wood")
    g.box(-.47, .47, 0, .2, -L / 2 + .06, L / 2 - .06, "soil")
    k = int((L - .2) / .42)
    for i in range(k):
        z = -L / 2 + .3 + i * (L - .6) / max(1, k - 1)
        t = i % 3
        for x in (-.24, .24):
            if t == 0:     # kapusta
                g.crown([(x, .3, z, .15, .12, .15)], rough=.12, dark=.5, tile="zurawka", size=.26)
                for q in range(5):
                    a = q * math.tau / 5
                    g.poly([V(x + math.cos(a - .5) * .1, .22, z + math.sin(a - .5) * .1), V(x + math.cos(a + .5) * .1, .22, z + math.sin(a + .5) * .1),
                            V(x + math.cos(a + .3) * .22, .3, z + math.sin(a + .3) * .22), V(x + math.cos(a - .3) * .22, .3, z + math.sin(a - .3) * .22)], "grass", V(0, 1, 0), uv2=[(.8, 0)] * 4)
            elif t == 1:   # pomidory na tyczkach
                g.bar((x, .2, z), (x, .95, z), .02, "wood")
                for q in range(9):
                    a, y = q * 2.4 + x, .32 + q * .065
                    d = V(math.cos(a), 0, math.sin(a))
                    g.card((x + d[0] * .11, y, z + d[2] * .11), d + V(0, .35, 0), V(0, 1, 0) + d * .5, .34 - q * .015, "pomidor", .55 + q * .05, nn=unit(V(d[0], .8, d[2])))
                for q in range(4):
                    g.ball((x + math.cos(q * 2) * .12, .4 + q * .1, z + math.sin(q * 2) * .12), .04, "red", 0)
            else:          # marchew
                for q in (-.09, .09):
                    for o in (-.1, .05):
                        g.bx(x + o, .19, z + q, .04, .04, .04, "terracotta")
                        g.tuft(x + o, z + q, .42, 3, .06)
    return g


def suszarka(n):
    g = Decor(n)
    for s in (-1, 1):
        g.cyl(s * 1.35, 0, 0, 1.85, .035, "metal_light", 7)
        g.bar((s * 1.35, 1.8, -.4), (s * 1.35, 1.8, .4), .05, "metal_light")
        g.bar((s * 1.35, 1.5, 0), (s * 1.35, 1.8, .3), .03, "metal_light")
        g.bar((s * 1.35, 1.5, 0), (s * 1.35, 1.8, -.3), .03, "metal_light")
    r = g.rng
    for z in (-.35, 0, .35):
        g.bar((-1.35, 1.8, z), (1.35, 1.8, z), .01, "white")
        x = -1.15
        while x < .95:
            t = r.randrange(4)
            c = r.random()
            w = [.42, .5, .3, .7][t]
            if r.random() < .3:
                x += .3
                continue
            if t == 0:     # koszulka
                g.box(x + .08, x + w - .08, 1.25, 1.79, z - .012, z + .012, "cloth", rnd=c)
                g.box(x, x + w, 1.6, 1.79, z - .011, z + .011, "cloth", rnd=c)
            elif t == 1:   # spodnie
                g.box(x, x + .4, 1.55, 1.79, z - .014, z + .014, "cloth", rnd=c)
                for q in (0, .22):
                    g.box(x + q, x + q + .18, .95, 1.55, z - .014, z + .014, "cloth", rnd=c)
            elif t == 2:   # wielkie gacie w serduszka
                g.poly([V(x, 1.79, z), V(x + .34, 1.79, z), V(x + .36, 1.55, z), V(x - .02, 1.55, z)], "white", V(0, 0, 1))
                g.poly([V(x, 1.79, z), V(x + .34, 1.79, z), V(x + .36, 1.55, z), V(x - .02, 1.55, z)], "white", V(0, 0, -1))
                for q in (.0, .2):
                    g.box(x - .02 + q, x + .16 + q, 1.45, 1.55, z - .008, z + .008, "white")
                for q in (.08, .24):
                    g.box(x + q, x + q + .05, 1.62, 1.67, z - .012, z + .012, "red")
            else:          # ręcznik
                g.box(x, x + .6, 1.0, 1.79, z - .01, z + .01, "cloth", rnd=c)
            x += w + .1
    g.hit = [-1.4, 1.4, 0, 1.85, -.4, .4]
    return g


def buda(n):
    g = Decor(n)
    g.box(-.38, .38, .05, .6, -.45, .4, "wood")
    for s in (-1, 1):
        c = [[[V(s * (0 if i else .5), (.92 if i else .55) + j * .04, -.52 if k == 0 else .5) for k in (0, 1)] for j in (0, 1)] for i in (0, 1)]
        g.hexa(c, "shingle")
        z = .4 if s > 0 else -.45
        g.poly([V(-.38, .6, z), V(.38, .6, z), V(0, .92, z)], "wood", V(0, 0, s))
    g.box(-.15, .15, .07, .38, .4, .405, "black")
    g.poly([V(math.cos(a) * .15, .38 + math.sin(a) * .15, .406) for a in [i * math.pi / 8 for i in range(9)]], "black", V(0, 0, 1))
    g.bx(0, .6, .41, .3, .09, .015, "white")
    g.cyl(.55, .5, 0, .08, .13, "red", 10, r1=.1, cap=False)
    g.cyl(.55, .5, .05, .055, .1, "soil", 10)
    g.rod((-.5, .03, .6), (-.32, .03, .66), .02, "white", 5)
    return g


def poidlo(n):
    g = Decor(n)
    g.cyl(0, 0, 0, .08, .2, "stone", 10, r1=.16)
    g.cyl(0, 0, .08, .7, .08, "stone", 8, r1=.06)
    g.cyl(0, 0, .68, .8, .08, "stone", 12, r1=.34, cap=False)
    g.cyl(0, 0, .8, .85, .36, "stone", 12, cap=False)
    g.cyl(0, 0, .85, .851, .36, "stone", 12, r1=.3, cap=False)
    g.cyl(0, 0, .82, .821, .32, "water", 12)
    g.ball((.27, .92, .08), (.05, .05, .08), "blue", 0)
    g.ball((.27, .97, .14), .035, "blue", 0)
    return g


S = "knock"
MODELS = [("smietnik_%d" % i, lambda n, s=s: smietnik(n, s), S, 25, "Kosz na śmieci") for i, s in enumerate(("rubber", "copper", "blue", "yellow", "terracotta"))] + [
    ("skrzynka_%d" % i, lambda n, i=i: listy(n, i), S, 12, "Skrzynka na listy") for i in range(3)] + [
    ("grill_a", lambda n: grill(n, False), S, 14, "Grill"), ("grill_b", lambda n: grill(n, True), S, 45, "Grill gazowy"),
    ("stol_ogrodowy", lambda n: stol(n, False), S, 35, "Stolik ogrodowy"), ("stol_okragly", lambda n: stol(n, True), S, 25, "Stolik ogrodowy"),
    ("krzeslo_a", lambda n: krzeslo(n, 0), S, 8, "Krzesło ogrodowe"), ("krzeslo_b", lambda n: krzeslo(n, 1), S, 4, "Krzesło ogrodowe"),
    ("parasol", parasol_ogrodowy, S, 15, "Parasol"), ("lezak", lezak, S, 15, "Leżak"), ("hustawka_ogrodowa", hustawka_ogrodowa, S, 40, "Huśtawka ogrodowa"),
    ("trampolina", trampolina, S, 60, "Trampolina"), ("basenik", basenik, S, 40, "Basenik"),
    ("krasnal_a", lambda n: krasnal(n, 0), S, 5, "Krasnal"), ("krasnal_b", lambda n: krasnal(n, 1), S, 5, "Krasnal"), ("flaming", flaming, S, 2, "Flaming"),
    ("taczka", taczka, S, 20, "Taczka"), ("kompostownik", kompost, S, 60, "Kompostownik"), ("drewutnia", drewutnia, "hard"),
    ("grzadka_a", lambda n: grzadka(n, 2.6), "flat"), ("grzadka_b", lambda n: grzadka(n, 1.7), "flat"), ("suszarka", suszarka, S, 15, "Suszarka z praniem"),
    ("buda", buda, S, 25, "Buda"), ("poidlo", poidlo, S, 30, "Poidło dla ptaków")]
