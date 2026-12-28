"""Mała architektura ulic i parków."""
import math

from kit import Decor, V


def lampa(n, klasyczna):
    """Ramię w stronę -X (jezdnia); wysokość ok. 5-6 m."""
    g = Decor(n)
    if klasyczna:
        g.cyl(0, 0, 0, .35, .2, "metal_dark", 8, r1=.17)
        g.cyl(0, 0, .35, .8, .13, "metal_dark", 8, r1=.09)
        g.cyl(0, 0, .8, 4.1, .06, "metal_dark", 8, r1=.045)
        for h in (.8, 2.4, 3.9):
            g.cyl(0, 0, h, h + .07, .1, "metal_dark", 8)
        for s in (-1, 1):
            g.path([(0, 3.75, 0), (s * .3, 3.95, 0), (s * .55, 4.12, 0)], .025, "metal_dark")
            g.path([(0, 3.4, 0), (s * .28, 3.55, 0), (s * .42, 3.98, 0)], .015, "metal_dark", 5)
            lantern(g, s * .55, 4.12)
        lantern(g, 0, 4.2)
    else:
        g.cyl(0, 0, 0, .5, .13, "metal_light", 8, r1=.1)
        g.bx(0, .55, .1, .1, .32, .02, "metal_dark")
        g.cyl(0, 0, .5, 5.2, .075, "metal_light", 8, r1=.05)
        g.path([(0, 5.1, 0), (-.25, 5.5, 0), (-.8, 5.72, 0), (-1.3, 5.76, 0)], .04, "metal_light")
        g.bx(-1.6, 5.7, 0, .75, .09, .26, "metal_dark")
        g.bx(-1.62, 5.685, 0, .6, .02, .2, "lamp")
    g.hit = [-.13, .13, 0, 4.0, -.13, .13]
    return g


def lantern(g, x, y):
    g.cyl(x, 0, y, y + .06, .07, "metal_dark", 6, r1=.1)
    g.cyl(x, 0, y + .06, y + .38, .09, "lamp", 6, r1=.14, cap=False)
    g.cyl(x, 0, y + .38, y + .54, .19, "metal_dark", 6, r1=.03)
    g.cyl(x, 0, y + .54, y + .62, .03, "metal_dark", 5, r1=.001)


def lawka(n, typ):
    g = Decor(n)
    if typ == 0:     # żeliwo i drewno
        for s in (-1, 1):
            x = s * .72
            g.path([(x, 0, .24), (x, .42, .2), (x, .44, -.18), (x, .9, -.32)], .025, "metal_dark")
            g.path([(x, .44, -.18), (x, 0, -.28)], .025, "metal_dark")
            g.path([(x, .42, .2), (x, .64, .2), (x, .66, -.22)], .02, "metal_dark")
        for i in range(4):
            g.bx(0, .44, .19 - i * .115, 1.7, .035, .09, "wood")
        for i in range(3):
            g.bar((-.85, .56 + i * .13, -.215 - i * .036), (.85, .56 + i * .13, -.215 - i * .036), .07, "wood")
    elif typ == 1:   # beton i deski
        for s in (-1, 1):
            g.bx(s * .65, 0, 0, .22, .4, .5, "concrete")
        for i in range(4):
            g.bx(0, .4, -.19 + i * .127, 1.9, .06, .11, "wood")
    else:            # ogrodowa, malowana
        for s in (-1, 1):
            for z in (-.2, .2):
                g.bx(s * .62, 0, z, .07, .42 if z > 0 else .95, .07, "white")
            g.bx(s * .62, .62, 0, .08, .05, .52, "white")
            g.bx(s * .62, .42, .2, .07, .2, .07, "white")
        for i in range(4):
            g.bx(0, .42, .19 - i * .12, 1.3, .035, .1, "white")
        for h in (.58, .87):
            g.bx(0, h, -.2, 1.25, .08, .035, "white")
        for i in range(8):
            g.bx(-.5 + i / 7, .64, -.2, .05, .25, .02, "white")
    return g


def kosz(n, typ):
    g = Decor(n)
    if typ == 0:     # na nóżce, z daszkiem
        g.cyl(0, 0, .02, .1, .19, "metal_dark", 12)
        g.cyl(0, 0, .1, .78, .22, "metal_dark", 12, r1=.25, cap=False)
        for i in range(12):
            a = i * math.tau / 12
            g.bar((math.cos(a) * .235, .16, math.sin(a) * .235), (math.cos(a) * .262, .74, math.sin(a) * .262), .035, "wood_dark")
        g.cyl(0, 0, .62, .63, .24, "black", 12)
        g.ring((0, .78, 0), .25, .022, "metal_dark", 12)
        for a in (.8, 2.4, 3.9, 5.5):
            g.bar((math.cos(a) * .22, .76, math.sin(a) * .22), (math.cos(a) * .22, 1.0, math.sin(a) * .22), .025, "metal_dark")
        g.dome(0, .98, 0, .28, .14, "metal_dark", 12, 2)
        g.bx(.1, .62, .05, .12, .1, .1, "cardboard")
        g.ball((-.08, .68, -.04), .07, "white", 0)
    else:            # przepełniony, druciany
        g.cyl(0, 0, 0, .05, .2, "metal_light", 12)
        for i in range(14):
            a = i * math.tau / 14
            g.bar((math.cos(a) * .19, .03, math.sin(a) * .19), (math.cos(a) * .27, .75, math.sin(a) * .27), .016, "metal_light")
        for h, r in ((.05, .195), (.4, .235), (.75, .275)):
            g.ring((0, h, 0), r, .014, "metal_light", 14, m=4)
        g.crown([(0, .42, 0, .2, .4, .2), (.08, .78, .05, .15, .14, .15)], "rubber", sub=1, rough=.14)
        g.bx(-.12, .78, -.05, .2, .05, .2, "cardboard")
        g.rod((.12, .8, -.08), (.2, .98, -.12), .035, "red", 7)
        g.rod((.34, .035, .22), (.46, .035, .3), .033, "blue", 7)
    return g


def hydrant(n):
    g = Decor(n)
    g.cyl(0, 0, 0, .06, .19, "red", 10)
    g.cyl(0, 0, .06, .55, .125, "red", 10, cap=False)
    g.cyl(0, 0, .5, .56, .165, "red", 10)
    g.dome(0, .56, 0, .135, .14, "red", 10, 2)
    g.cyl(0, 0, .69, .76, .04, "yellow", 5)
    for s in (-1, 1):
        g.rod((s * .1, .4, 0), (s * .22, .4, 0), .055, "red", 8)
        g.rod((s * .22, .4, 0), (s * .26, .4, 0), .065, "yellow", 6)
    g.rod((0, .36, .1), (0, .36, .21), .075, "red", 8)
    g.rod((0, .36, .21), (0, .36, .26), .088, "yellow", 6)
    return g


def pocztowa(n):
    g = Decor(n)
    for x in (-.2, .2):
        for z in (-.17, .17):
            g.bx(x, 0, z, .06, .18, .06, "metal_dark")
    g.bx(0, .16, 0, .52, .74, .46, "blue")
    for i in range(6):   # zaokrąglony wierzch
        a, b = math.pi * i / 6, math.pi * (i + 1) / 6
        q = [V(s * .26, .9 + math.sin(c) * .23, math.cos(c) * .23) for s, c in ((-1, a), (1, a), (1, b), (-1, b))]
        g.poly(q, "blue", V(0, math.sin((a + b) / 2), math.cos((a + b) / 2)))
        for s in (-1, 1):
            g.poly([V(s * .26, .9, 0), V(s * .26, .9 + math.sin(a) * .23, math.cos(a) * .23), V(s * .26, .9 + math.sin(b) * .23, math.cos(b) * .23)], "blue", V(s, 0, 0))
    g.bar((-.16, .95, .235), (.16, .95, .235), .035, "metal_light")
    g.bx(0, .4, .232, .3, .22, .012, "white")
    g.bx(0, .46, .24, .22, .03, .01, "red")
    return g


def budka(n):
    g = Decor(n)
    g.bx(0, 0, 0, .9, .1, .9, "concrete")
    for x in (-.41, .41):
        for z in (-.41, .41):
            g.bx(x, .1, z, .08, 2.15, .08, "red")
    for a, z in (((-.37, .37), -.42), ):
        g.box(a[0], a[1], .1, 2.2, z - .02, z + .02, "red")
    for s in (-1, 1):
        g.box(s * .42 - .012, s * .42 + .012, .55, 2.15, -.37, .37, "glass_block")
        g.box(s * .42 - .02, s * .42 + .02, .1, .55, -.37, .37, "red")
        for h in (.95, 1.35, 1.75):
            g.bx(s * .42, h, 0, .05, .035, .76, "red")
    g.bx(0, 2.2, 0, .98, .3, .98, "red")
    g.bx(0, 2.5, 0, .84, .08, .84, "red")
    for s in (-1, 1):
        g.bx(0, 2.27, s * .495, .7, .16, .01, "white")
    g.bx(0, 1.05, -.33, .34, .6, .12, "metal_dark")
    g.bx(.05, 1.35, -.26, .16, .2, .02, "metal_light")
    g.rod((-.12, 1.2, -.24), (-.12, 1.5, -.24), .03, "rubber", 6)
    g.path([(-.12, 1.2, -.24), (-.14, .8, -.2), (0, .72, -.24), (.05, 1.05, -.27)], .01, "rubber", 4)
    g.bx(0, .95, -.28, .6, .03, .22, "metal_light")
    g.hit = [-.45, .45, 0, 2.55, -.45, .45]
    return g


def parkometr(n):
    g = Decor(n)
    g.cyl(0, 0, 0, .05, .1, "metal_dark", 8)
    g.cyl(0, 0, .05, 1.1, .03, "metal_light", 7)
    g.bx(0, 1.08, 0, .2, .2, .13, "metal_dark")
    g.cyl(0, 1.28, -.065, .065, .1, "metal_dark", 12, axis="z")
    g.poly([V(math.cos(a) * .075, 1.29 + math.sin(a) * .075, .068) for a in [i * math.tau / 10 for i in range(10)]], "white", V(0, 0, 1))
    g.bar((0, 1.29, .072), (.045, 1.33, .072), .012, "red")
    return g


def rower(g, x, z, slot, lean=.0):
    P = lambda a, h: V(x + lean * h, h, z + a)
    for a in (-.5, .5):
        g.ring(P(a, .33), .31, .022, "rubber", 14, "x", m=4)
        for i in range(4):
            b = i * math.pi / 4
            g.bar(P(a - math.cos(b) * .3, .33 - math.sin(b) * .3), P(a + math.cos(b) * .3, .33 + math.sin(b) * .3), .007, "metal_light")
    for a, b in (((-.5, .33), (-.18, .78)), ((-.5, .33), (-.08, .3)), ((-.08, .3), (-.2, .86)), ((-.08, .3), (.36, .74)), ((-.18, .76), (.36, .78)), ((.36, .88), (.5, .33))):
        g.bar(P(*a), P(*b), .03, slot)
    g.bx(x + lean * .88, .87, z - .22, .11, .05, .24, "rubber")
    g.bar(P(.35, .95) - V(.24, 0, 0), P(.35, .95) + V(.24, 0, 0), .025, "metal_dark")
    g.bar(P(.36, .86), P(.35, .96), .03, "metal_dark")


def stojak(n):
    g = Decor(n)
    for x in (-.8, 0, .8):
        g.path([(x, 0, -.3), (x, .72, -.3), (x, .82, -.2), (x, .82, .2), (x, .72, .3), (x, 0, .3)], .025, "metal_light")
    rower(g, -.66, .02, "door", .04)
    rower(g, .13, -.03, "blue", -.05)
    g.hit = [-.95, .95, 0, .95, -.42, .42]
    return g


def pacholek(n):
    g = Decor(n)
    g.cyl(0, 0, 0, .08, .11, "metal_dark", 9)
    g.cyl(0, 0, .08, .8, .07, "metal_dark", 9, r1=.055)
    g.cyl(0, 0, .62, .7, .068, "white", 9, cap=False)
    g.ball((0, .86, 0), .085, "metal_dark", 1)
    return g


def szafka(n):
    g = Decor(n)
    g.bx(0, 0, 0, .95, .12, .42, "concrete")
    g.bx(0, .12, 0, .9, 1.05, .36, "metal_light")
    g.bx(0, 1.17, 0, .98, .05, .44, "metal_light")
    g.bx(0, .16, .181, .012, .97, .006, "black")
    for s in (-1, 1):
        for i in range(5):
            g.bx(s * .22, .3 + i * .05, .182, .24, .02, .008, "black")
    g.bx(.07, .62, .19, .03, .14, .02, "metal_dark")
    g.quad((-.22, .85, .184), .3, .3, "icon", 7.5 / 8)
    return g


def gazety(n):
    g = Decor(n)
    for k, (x, s) in enumerate(((-.27, "yellow"), (.27, "red"))):
        g.bx(x, .1, 0, .46, .95, .4, s)
        g.bx(x, 0, 0, .3, .1, .26, "metal_dark")
        g.poly([V(x - .23, 1.05, .2), V(x + .23, 1.05, .2), V(x + .23, 1.22, -.2), V(x - .23, 1.22, -.2)], s, V(0, 1, .4))
        g.poly([V(x - .23, 1.05, -.2), V(x + .23, 1.05, -.2), V(x + .23, 1.22, -.2), V(x - .23, 1.22, -.2)], s, V(0, 0, -1))
        for e in (-1, 1):
            g.poly([V(x + e * .23, 1.05, -.2), V(x + e * .23, 1.05, .2), V(x + e * .23, 1.22, -.2)], s, V(e, 0, 0))
        g.quad((x, .74, .203), .36, .42, "icon", (6.2 if x < 0 else 6.7) / 8)
        g.bar((x - .16, .98, .215), (x + .16, .98, .215), .025, "metal_light")
        g.bx(x, .2, .203, .3, .18, .008, "white")
    return g


def slup(n):
    """Słup ogłoszeniowy z plakatami."""
    g = Decor(n)
    g.cyl(0, 0, 0, .25, .5, "stone", 16)
    g.cyl(0, 0, .25, 2.45, .42, "metal_dark", 18, cap=False)
    for i in range(3):   # zakrzywione plakaty
        for k in range(5):
            a, b = [math.tau * (i / 3) + (q - 2.5) * .36 for q in (k, k + 1)]
            q = [V(math.sin(c) * .428, y, math.cos(c) * .428) for c, y in ((a, .55), (b, .55), (b, 2.2), (a, 2.2))]
            g.poly(q, "poster", V(math.sin((a + b) / 2), 0, math.cos((a + b) / 2)), rnd=(i * 2 + .5) / 6, uv2=[(k / 5, 0), ((k + 1) / 5, 0), ((k + 1) / 5, 1), (k / 5, 1)])
    g.cyl(0, 0, 2.45, 2.56, .53, "metal_dark", 18)
    g.dome(0, 2.56, 0, .47, .38, "copper", 16, 3)
    g.cyl(0, 0, 2.93, 3.15, .05, "copper", 6, r1=.001)
    return g


def przystanek(n):
    g = Decor(n)
    for x in (-1.45, 1.45):
        g.bx(x, 0, -.5, .08, 2.4, .08, "metal_dark")
    g.bx(1.45, 0, .42, .08, 2.42, .08, "metal_dark")
    g.box(-1.6, 1.6, 2.4, 2.5, -.62, .62, "metal_dark")
    g.box(-1.4, 1.4, .3, 2.25, -.52, -.5, "glass_block")
    for x in (-.47, .47):
        g.bx(x, .2, -.51, .05, 2.2, .05, "metal_dark")
    g.box(-1.41, 1.41, .22, .3, -.54, -.48, "metal_dark")
    g.box(1.42, 1.48, .35, 2.2, -.44, .38, "metal_dark")   # gablota z plakatami
    g.quad((1.415, 1.28, -.03), .76, 1.7, "poster", .1, (-1, 0, 0))
    g.quad((1.485, 1.28, -.03), .76, 1.7, "poster", .6, (1, 0, 0))
    for i in range(3):
        g.bx(-.35, .45, -.38 + i * .12, 1.9, .04, .1, "wood")
    for x in (-1.1, .4):
        g.bx(x, 0, -.28, .06, .45, .3, "metal_dark")
    g.cyl(-1.45, .5, 0, 2.75, .03, "metal_light", 7)
    g.bx(-1.45, 2.3, .5, .5, .5, .03, "metal_light")
    for s in (-1, 1):
        g.quad((-1.45, 2.55, .5 + s * .017), .46, .46, "icon", 3.5 / 8, (0, 0, s))
    g.quad((-.95, 1.45, -.495), .4, .6, "white")
    g.bx(-1.0, .02, .1, .1, .03, .06, "red")
    g.hit = [-1.5, 1.5, 0, 2.5, -.55, .5]
    return g


def znak(n, ikony, ksztalt="round"):
    g = Decor(n)
    g.cyl(0, -.03, 0, 1.86 if ksztalt == "street" else 2.55, .03, "metal_light", 7)
    y = 2.3
    for i in ikony:
        if ksztalt == "street":      # dwie tabliczki na szczycie słupka: dolna wzdłuż Z, górna wzdłuż X (nazwy dobiera shader z danych egzemplarza)
            L, T = .66, .165
            for h, w, d in ((2.40, L, .014), (2.03, .014, L)):
                for s in (-1, 1):
                    q = [V(s * a * L, h + b * T, s * .015) if w > .1 else V(s * .015, h + b * T, -s * a * L) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                    g.poly(q, "icon", V(0, 0, s) if w > .1 else V(s, 0, 0), rnd=(i + .5) / 8, uv2=[(0, 0), (1, 0), (1, 1), (0, 1)])
                for e in (-1, 1):                                                               # rant blachy
                    g.box(-w, w, h + e * T - .007, h + e * T + .007, -d, d, "metal_light")
                    g.box(*((e * L - .007, e * L + .007) if w > .1 else (-d if d < .1 else -.014, .014)), h - T, h + T, *((-.014, .014) if w > .1 else (e * L - .007, e * L + .007)), "metal_light")
            for h in (1.85, 2.215):                                                             # uchwyty
                g.cyl(0, 0, h - .025, h + .02, .045, "metal_dark", 10)
            g.ball((0, 2.59, 0), .035, "metal_light", 0)
        else:
            m = 16 if ksztalt == "round" else 4
            o = 0 if m == 16 or ksztalt == "romb" else math.pi / 4
            r = .33 if m == 16 else .46
            ring = [(math.cos(o + k * math.tau / m) * r, math.sin(o + k * math.tau / m) * r) for k in range(m)]
            f = .5 / (r if o == 0 else r * math.cos(o))
            g.poly([V(a, y + b, .02) for a, b in ring], "icon", V(0, 0, 1), rnd=(i + .5) / 8, uv2=[(.5 + a * f, .5 + b * f) for a, b in ring])
            g.poly([V(a, y + b, .0) for a, b in ring], "metal_light", V(0, 0, -1))
            for k in range(m):
                a, b = ring[k], ring[(k + 1) % m]
                g.poly([V(a[0], y + a[1], 0), V(b[0], y + b[1], 0), V(b[0], y + b[1], .02), V(a[0], y + a[1], .02)], "metal_light", V(a[0] + b[0], a[1] + b[1], 0))
        y -= .75
    g.hit = [-.12, .12, 0, 2.6, -.12, .12]
    return g


def krata(n):
    g = Decor(n)
    for r in (.2, .34, .48, .62):
        for i in range(4):
            a = r
            q = [(-a, -a, a, -a), (a, -a, a, a), (a, a, -a, a), (-a, a, -a, -a)][i]
            g.bar((q[0], .02, q[1]), (q[2], .02, q[3]), .035, "metal_dark")
    g.poly([V(-.62, .012, -.62), V(.62, .012, -.62), V(.62, .012, .62), V(-.62, .012, .62)], "soil", V(0, 1, 0))
    for a, b in (((-.62, 0), (-.2, 0)), ((.62, 0), (.2, 0)), ((0, -.62), (0, -.2)), ((0, .62), (0, .2))):
        g.bar((a[0], .022, a[1]), (b[0], .022, b[1]), .04, "metal_dark")
    return g


def donica(n, typ):
    g = Decor(n)
    if typ == 0:     # duża miejska z krzewem
        g.cyl(0, 0, 0, .55, .36, "concrete", 10, r1=.46, cap=False)
        g.cyl(0, 0, .55, .62, .5, "concrete", 10, cap=False)
        g.cyl(0, 0, .62, .5, .5, "concrete", 10, r1=.4, cap=False)
        g.cyl(0, 0, .5, .54, .43, "soil", 10)
        g.crown([(0, .82, 0, .4, .36, .4), (.1, 1.12, .05, .26, .26, .26)], dark=.3)
        g.flowers(0, .54, 0, .4, 12, .2, .05)
    elif typ == 1:   # drewniana skrzynia z kwiatami
        for i in range(3):
            g.bx(0, .03 + i * .15, 0, 1.2 - i * .0, .14, .44, "wood")
        for x in (-.58, .58):
            for z in (-.2, .2):
                g.bx(x, 0, z, .07, .5, .07, "wood_dark")
        g.bx(0, .43, 0, 1.12, .05, .36, "soil")
        for i in range(6):
            g.tuft(-.45 + i * .18, 0, .3, 5, .1)
        g.crown([(-.38, .52, 0, .17, .14, .16), (.02, .54, .02, .2, .15, .16), (.4, .52, 0, .17, .14, .16)], sub=0)
        g.flowers(0, .48, 0, .2, 5, .2, .06)
        for x in (-.4, .4):
            g.flowers(x, .48, 0, .16, 6, .2, .06)
    elif typ == 2:   # terakota
        g.cyl(0, 0, 0, .3, .13, "terracotta", 10, r1=.19, cap=False)
        g.cyl(0, 0, .3, .37, .22, "terracotta", 10)
        g.cyl(0, 0, .371, .375, .18, "soil", 10)
        g.crown([(0, .52, 0, .22, .2, .22)], dark=.3)
        g.flowers(0, .42, 0, .18, 9, .24, .055)
    else:            # dwie donice: wysoka i niska
        g.bx(-.18, 0, 0, .34, .62, .34, "metal_dark")
        g.bx(-.18, .62, 0, .28, .01, .28, "soil")
        g.crown([(-.18, .85, 0, .2, .26, .2), (-.18, 1.2, 0, .13, .22, .13)], dark=.35, rough=.1)
        g.cyl(.25, .06, 0, .32, .15, "stone", 10, r1=.21)
        g.crown([(.25, .4, .06, .2, .13, .2)], sub=0)
        g.flowers(.25, .4, .06, .17, 8, .15, .05)
    # kolizja = sama donica; liście mogą wystawać nad chodnik
    g.hit = [[-.5, .5, 0, 1.0, -.5, .5], [-.62, .62, 0, .55, -.24, .24], [-.22, .22, 0, .6, -.22, .22], [-.36, .47, 0, 1.1, -.2, .28]][typ]
    return g


def worki(n):
    g = Decor(n)
    for x, z, r in ((-.3, 0, .27), (.22, .05, .3), (-.02, -.18, .24)):
        g.ball((x, r * .8, z), (r, r * .85, r), "rubber", 1)
        g.cyl(x, z, r * 1.55, r * 1.55 + .14, .05, "rubber", 6, r1=.09)
    g.ball((-.02, .52, .02), (.24, .19, .22), "rubber", 1)
    g.cyl(0, .02, .68, .8, .04, "rubber", 6, r1=.08)
    g.bx(.48, 0, -.2, .34, .26, .28, "cardboard")
    g.poly([V(.31, .26, -.06), V(.65, .26, -.06), V(.66, .33, .08), V(.32, .33, .08)], "cardboard", V(0, 1, 0))
    g.rod((-.52, .04, .24), (-.36, .04, .3), .035, "glass_block", 7)
    return g


def potykacz(n, i):
    g = Decor(n)
    for s in (-1, 1):
        q = [V(a * .32, y, s * (.26 - (y - .02) * .22)) for a, y in ((-1, .02), (1, .02), (1, 1.05), (-1, 1.05))]
        g.poly(q, "wood", V(0, .2, s))
        g.poly(q, "wood", V(0, -.2, -s))
        q = [V(a * .27 * s, y, s * (.268 - (y - .02) * .22)) for a, y in ((-1, .2), (1, .2), (1, .99), (-1, .99))]
        g.poly(q, "icon", V(0, .2, s), rnd=(i + .5) / 8, uv2=[(0, 0), (1, 0), (1, 1), (0, 1)])
        for a in (-1, 1):
            g.bar((a * .32, 0, s * .262), (a * .32, 1.07, s * .03), .04, "wood_dark")
    g.bar((-.32, .3, -.2), (-.32, .3, .2), .015, "metal_light")
    return g


def automat(n):
    g = Decor(n)
    g.bx(0, .06, 0, .95, 1.85, .72, "red")
    g.bx(0, 0, 0, .85, .06, .62, "black")
    g.bx(-.12, .55, .362, .6, 1.2, .01, "metal_dark")
    r = g.rng
    for k in range(5):
        g.bx(-.12, .6 + k * .225, .372, .56, .015, .02, "metal_light")
        for i in range(6):
            s = ["red", "blue", "yellow", "white", "copper"][r.randrange(5)]
            g.rod((-.35 + i * .092, .615 + k * .225, .385), (-.35 + i * .092, .75 + k * .225, .385), .032, s, 6)
    g.bx(.33, .75, .362, .2, .8, .015, "metal_light")
    g.bx(.33, 1.3, .375, .14, .1, .01, "neon")
    for i in range(6):
        g.bx(.29 + i % 2 * .08, 1.0 + i // 2 * .08, .375, .05, .05, .01, "metal_dark")
    g.bx(-.12, .22, .362, .56, .2, .02, "black")
    g.bx(0, 1.76, .362, .85, .12, .01, "lamp")
    return g


def hotdog(n):
    """Wózek z hot dogami."""
    g = Decor(n)
    g.box(-.75, .75, .45, 1.0, -.36, .36, "metal_light")
    g.box(-.8, .8, 1.0, 1.05, -.42, .42, "metal_light")
    g.box(-.74, .74, .55, .92, .36, .372, "red")
    g.quad((0, .735, .374), 1.4, .175, "sign", .999)
    g.wheel(-.68, 0, .3, .08)
    g.wheel(.68, 0, .3, .08)
    for z in (-.25, .25):
        g.bx(-.0, 0, z, .05, .45, .05, "metal_dark")
    g.path([(.78, .85, -.3), (1.05, .95, -.3), (1.05, .95, .3), (.78, .85, .3)], .022, "metal_dark")
    g.bx(-.4, 1.05, 0, .55, .2, .5, "metal_light")
    g.bx(-.4, 1.25, 0, .57, .03, .52, "metal_dark")
    for i in range(4):   # parówki i sosy
        g.rod((.05 + i * .09, 1.09, -.14), (.05 + i * .09, 1.09, .12), .032, "terracotta", 6)
    for x, s in ((.52, "red"), (.62, "yellow")):
        g.cyl(x, .1, 1.05, 1.22, .035, s, 7)
        g.cyl(x, .1, 1.22, 1.3, .03, s, 7, r1=.005)
    parasol(g, .35, -.2, 1.05, 2.45, 1.0)
    g.hit = [-.85, 1.05, 0, 1.3, -.45, .45]
    return g


def parasol(g, x, z, y0, y1, r, a="red", b="white", n=8):
    g.cyl(x, z, y0, y1, .025, "metal_light", 6)
    top, rise = V(x, y1 + .06, z), r * .3
    for i in range(n):
        p, q = [V(x + math.cos(c) * r, y1 - rise, z + math.sin(c) * r) for c in (math.tau * i / n, math.tau * (i + 1) / n)]
        s = a if i % 2 else b
        m = (p + q) / 2 - V(x, 0, z)
        for e in (1, -1):
            g.poly([p, q, top], s, V(m[0] * .3, 1, m[2] * .3) * e)
            g.poly([p, q, q - V(0, .12, 0), p - V(0, .12, 0)], s, V(m[0], 0, m[2]) * e)


def kontener_smieci(n):
    g = Decor(n)
    c = [[[V(x * (1.0 if y else .92), .18 + y * .95, (-.62 if z == 0 else (.62 if y else .45))) for z in (0, 1)] for y in (0, 1)] for x in (-1, 1)]
    g.hexa(c, "door", "b", ("y1",))
    for i in range(5):
        x = -.8 + i * .4
        g.bar((x, .22, .47), (x, 1.1, .635), .06, "door")
    g.box(-1.06, 1.06, 1.08, 1.17, .58, .68, "door")
    g.box(-1.06, 1.06, 1.08, 1.17, -.68, -.6, "door")
    for s, up in ((-1, 0), (1, 1)):
        a = V(s * .52, 1.2, -.62)
        z1, y1 = (.62, 1.17) if not up else (-.05, 1.95)
        b = V(s * .52, y1, z1)
        for o in (0, .04):
            g.poly([a + V(-.5, o, 0), a + V(.5, o, 0), b + V(.5, o, 0), b + V(-.5, o, 0)], "rubber", V(0, 1 if o else -1, .3 if o else -.3))
        g.bar(b - V(.5, 0, 0), b + V(.5, 0, 0), .05, "rubber")
    for x, z in ((-.8, .35), (.8, .35), (-.8, -.45), (.8, -.45)):
        g.wheel(x, z, .09, .06)
    g.poly([V(-1, .95, -.6), V(1, .95, -.6), V(1, .95, .58), V(-1, .95, .58)], "black", V(0, 1, 0))
    g.ball((.35, 1.0, .2), (.3, .24, .26), "rubber", 1)
    g.ball((.75, .98, -.1), (.26, .22, .28), "white", 1)
    g.bx(.55, .95, .32, .35, .3, .2, "cardboard")
    for s in (-1, 1):
        g.box(s * 1.0 - .05, s * 1.0 + .05, .6, .75, -.35, .35, "metal_dark")
    g.hit = [-1.05, 1.05, 0, 1.2, -.68, .68]
    return g


def recykling(n):
    """Dzwony do segregacji."""
    g = Decor(n)
    for x, s in ((-1.25, "yellow"), (0, "blue"), (1.25, "copper")):
        g.cyl(x, 0, .05, .8, .5, s, 12, r1=.55, cap=False)
        g.dome(x, .8, 0, .55, .62, s, 12, 3)
        g.cyl(x, 0, 0, .05, .42, "metal_dark", 12)
        g.cyl(x, 1.05, .4, .52, .13, "black", 10, axis="z")
        g.ring((x, 1.45, 0), .1, .02, "metal_light", 8, "z")
        g.quad((x, .55, .555), .3, .3, "white")
    return g


def pacholek_drogowy(n):
    g = Decor(n)
    g.bx(0, 0, 0, .4, .04, .4, "rubber")
    for a, b, s in ((.04, .26, "neon"), (.26, .38, "white"), (.38, .5, "neon"), (.5, .6, "white"), (.6, .72, "neon")):
        r = lambda h: .15 - h * .165
        g.cyl(0, 0, a, b, r(a), "red" if s == "neon" else s, 10, r1=r(b), cap=b > .7)
    return g


def barierka(n):
    g = Decor(n)
    for x in (-.75, .75):
        g.bar((x, 0, -.25), (x, .95, 0), .05, "metal_light")
        g.bar((x, 0, .25), (x, .95, 0), .05, "metal_light")
    for h in (.5, .8):
        for i in range(8):
            g.box(-1 + i * .25, -.75 + i * .25, h, h + .2, -.02, .03, "red" if i % 2 else "white")
    for x in (-.75, .75):
        g.cyl(x, 0, 1.0, 1.02, .05, "metal_dark", 7)
        g.ball((x, 1.09, 0), .07, "lamp", 1)
    return g


def betonowa(n):
    """Bariera betonowa (typ New Jersey)."""
    g = Decor(n)
    prof = [(-.3, 0), (-.3, .08), (-.17, .32), (-.09, .82), (.09, .82), (.17, .32), (.3, .08), (.3, 0)]
    for a, b in zip(prof, prof[1:]):
        g.poly([V(-1, a[1], a[0]), V(1, a[1], a[0]), V(1, b[1], b[0]), V(-1, b[1], b[0])], "concrete", V(0, (a[1] + b[1]) / 2 - .3, (a[0] + b[0])))
    for s in (-1, 1):
        for i in range(3):
            q = [prof[i], prof[i + 1], prof[6 - i], prof[7 - i]]
            g.poly([V(s, y, z) for z, y in q], "concrete", V(s, 0, 0))
    for i in range(4):
        x = -.75 + i * .5
        for s in (-1, 1):
            g.poly([V(x - .12, .4, s * .162), V(x + .02, .4, s * .162), V(x + .12, .7, s * .117), V(x - .02, .7, s * .117)], "red", V(0, .1, s))
    return g


# --- park ---
def pomnik(n):
    """Pomnik: przeprowadzkowiec z kanapą nad głową."""
    g = Decor(n)
    g.bx(0, 0, 0, 2.4, .2, 2.4, "stone")
    g.bx(0, .2, 0, 1.9, .2, 1.9, "stone")
    g.bx(0, .4, 0, 1.3, 1.3, 1.3, "stone")
    g.bx(0, 1.7, 0, 1.5, .15, 1.5, "stone")
    g.bx(0, .8, .655, .9, .5, .02, "copper")
    b, y = "copper", 1.85
    for s in (-1, 1):
        g.path([(s * .22, y + .06, .1 * s), (s * .2, y + .5, .16 * s + .06), (s * .12, y + .95, 0)], .11, b, 7)
        g.bx(s * .22, y, .1 * s + .07, .17, .1, .34, b)
        g.path([(s * .25, y + 1.5, 0), (s * .52, y + 1.72, .05), (s * .5, y + 2.08, .02)], .075, b, 7)
    g.rod((0, y + .9, 0), (0, y + 1.55, 0), .2, b, 9, .27)
    g.ball((0, y + 1.8, .03), (.15, .18, .17), b, 1)
    g.cyl(0, .03, y + 1.86, y + 1.95, .165, b, 9)
    g.bx(0, y + 1.86, .2, .24, .03, .16, b)
    k = y + 2.1      # kanapa
    g.bx(0, k, 0, 2.0, .28, .8, b)
    g.bx(0, k + .28, -.3, 2.0, .45, .22, b)
    for s in (-1, 1):
        g.bx(s * .95, k + .1, 0, .24, .5, .84, b)
        g.bx(s * .42, k + .28, .08, .78, .13, .56, b)
    for i in range(3):
        pass
    g.hit = [-1.2, 1.2, 0, 4.0, -1.2, 1.2]
    return g


def fontanna(n):
    g = Decor(n)
    g.cyl(0, 0, 0, .5, 1.9, "stone", 20, cap=False)
    g.cyl(0, 0, .5, .62, 2.0, "stone", 20, cap=False)
    g.cyl(0, 0, .62, .621, 2.0, "stone", 20, r1=1.65, cap=False)
    g.cyl(0, 0, .62, .1, 1.65, "stone", 20, cap=False)
    g.poly([V(math.cos(a) * 1.65, .45, math.sin(a) * 1.65) for a in [i * math.tau / 20 for i in range(20)]], "water", V(0, 1, 0))
    g.cyl(0, 0, .1, 1.1, .3, "stone", 10, r1=.2)
    g.cyl(0, 0, 1.0, 1.25, .25, "stone", 16, r1=.95, cap=False)
    g.cyl(0, 0, 1.25, 1.3, .98, "stone", 16, cap=False)
    g.cyl(0, 0, 1.28, 1.281, .92, "water", 16)
    g.cyl(0, 0, 1.2, 1.9, .15, "stone", 8, r1=.1)
    g.cyl(0, 0, 1.85, 2.0, .12, "stone", 12, r1=.42, cap=False)
    g.cyl(0, 0, 2.0, 2.001, .4, "water", 12)
    g.ball((0, 2.12, 0), .13, "stone", 1)
    for r, y0, y1, k in ((.42, 1.98, 1.28, 6), (.98, 1.27, .45, 10)):   # strugi
        for i in range(k):
            a = i * math.tau / k
            d = V(math.cos(a), 0, math.sin(a))
            g.path([d * r + V(0, y0, 0), d * (r + .12) + V(0, y0 - .08, 0), d * (r + .22) + V(0, (y0 + y1) / 2, 0), d * (r + .26) + V(0, y1, 0)], .025, "water", 4)
    g.hit = [-1.75, 1.75, 0, .75, -1.75, 1.75]
    return g


def hustawka(n):
    g = Decor(n)
    for x in (-1.6, 1.6):
        for z in (-.75, .75):
            g.rod((x, 0, z), (x, 2.25, 0), .045, "red", 7)
        g.bar((x, .8, -.48), (x, .8, .48), .05, "red")
    g.rod((-1.7, 2.25, 0), (1.7, 2.25, 0), .05, "yellow", 7)
    return g


def hustawka_lawka(n):
    """Ławka na łańcuchach: zero w osi drążka, wisi w dół (rusza nią SwingToy)."""
    g = Decor(n)
    for s in (-.22, .22):
        g.bar((s, -.03, 0), (s, -1.75, 0), .015, "metal_light")
    g.bx(0, -1.79, 0, .5, .04, .2, "rubber")
    return g


def zjezdzalnia(n):
    g = Decor(n)
    for x in (-.35, .35):
        for z in (-1.35, -.6):
            g.bx(x, 0, z, .07, 2.2 if z < -1 else 2.2, .07, "blue")
    g.box(-.38, .38, 1.35, 1.42, -1.38, -.57, "wood")
    for s in (-1, 1):
        for h in (1.75, 2.1):
            g.bar((s * .35, h, -1.35), (s * .35, h, -.6), .04, "yellow")
    g.poly([V(-.5, 2.2, -1.45), V(.5, 2.2, -1.45), V(.5, 2.55, -.97), V(-.5, 2.55, -.97)], "red", V(0, 1, -1))
    g.poly([V(-.5, 2.2, -.5), V(.5, 2.2, -.5), V(.5, 2.55, -.97), V(-.5, 2.55, -.97)], "red", V(0, 1, 1))
    g.poly([V(-.5, 2.2, -1.45), V(.5, 2.2, -1.45), V(.5, 2.2, -.5), V(-.5, 2.2, -.5)], "red", V(0, -1, 0))
    for x in (-.27, .27):   # drabinka
        g.bar((x, 0, -1.95), (x, 1.4, -1.38), .045, "metal_light")
    for i in range(5):
        q = (i + .7) / 5.4
        g.bar((-.27, 1.4 * q, -1.95 + .57 * q), (.27, 1.4 * q, -1.95 + .57 * q), .04, "metal_light")
    pts = [V(0, 1.42, -.57), V(0, 1.2, -.2), V(0, .45, .95), V(0, .25, 1.35), V(0, .22, 1.7)]
    for a, b in zip(pts, pts[1:]):
        for e in (1, -1):
            g.poly([a - V(.25, 0, 0), a + V(.25, 0, 0), b + V(.25, 0, 0), b - V(.25, 0, 0)], "yellow", V(0, e, .3 * e))
        for s in (-1, 1):
            g.bar(a + V(s * .27, .07, 0), b + V(s * .27, .07, 0), .07, "yellow")
    g.bx(0, 0, 1.5, .06, .23, .06, "metal_light")
    return g


def bujak(n):
    """Bujak na sprężynie (kaczka)."""
    g = Decor(n)
    g.cyl(0, 0, 0, .04, .22, "metal_dark", 10)
    for i in range(4):
        g.ring((0, .1 + i * .08, 0), .09, .018, "metal_light", 9, m=4)
    g.ball((0, .58, 0), (.17, .2, .36), "yellow", 1)
    g.ball((0, .95, .26), .15, "yellow", 1)
    g.bx(0, .9, .43, .1, .05, .14, "red")
    for s in (-1, 1):
        g.ball((s * .1, 1.0, .36), .025, "black", 0)
    g.bar((-.2, .85, .1), (.2, .85, .1), .03, "metal_light")
    g.bx(0, .75, -.1, .26, .04, .3, "red")
    return g


def karuzela(n):
    g = Decor(n)
    g.cyl(0, 0, .12, .2, .95, "red", 16)
    g.cyl(0, 0, .2, .205, .7, "yellow", 16)
    g.cyl(0, 0, 0, .12, .25, "metal_dark", 10)
    g.cyl(0, 0, .2, .85, .05, "metal_light", 8)
    g.cyl(0, 0, .85, .9, .24, "blue", 12)
    for i in range(4):
        a = i * math.pi / 2 + .4
        c, s = math.cos(a), math.sin(a)
        g.path([(c * .85, .2, s * .85), (c * .85, .75, s * .85), (c * .3, .8, s * .3)], .025, "metal_light")
    return g


def piknik(n):
    g = Decor(n)
    for i in range(5):
        g.bx(0, .72, -.34 + i * .17, 1.8, .045, .15, "wood")
    for s in (-1, 1):
        for i in (0, 1):
            g.bx(0, .43, s * (.66 + i * .15), 1.8, .045, .13, "wood")
        x = s * .65
        g.bar((x, 0, -.72), (x, .74, -.25), .08, "wood_dark")
        g.bar((x, 0, .72), (x, .74, .25), .08, "wood_dark")
        g.bar((x, .39, -.8), (x, .39, .8), .08, "wood_dark")
    g.cyl(.4, .1, .765, .88, .035, "red", 8)
    g.bx(-.35, .765, -.05, .34, .045, .34, "cardboard")
    return g


def rabata(n, r=1.5):
    g = Decor(n)
    m = 18
    for i in range(m):
        a = math.tau * i / m
        g.rock(math.cos(a) * r, .06, math.sin(a) * r, .2, .13, .17, .16, 0)
    g.cyl(0, 0, 0, .1, r, "soil", 16, r1=r * .97, cap=False)
    g.cyl(0, 0, .1, .22, r * .97, "soil", 16, r1=.2)
    for ring, k in ((r * .8, 13), (r * .5, 8)):
        for i in range(k):
            a = math.tau * (i + g.rng.random() * .4) / k
            x, z = math.cos(a) * ring, math.sin(a) * ring
            g.tuft(x, z, .32, 3, .12)
            g.flowers(x, .12, z, .17, 2, .24, .085)
    g.crown([(0, .5, 0, .42, .42, .42), (.12, .85, .05, .26, .28, .26)], dark=.3)
    return g


def oczko(n):
    g = Decor(n)
    m = 15
    P = [V(math.cos(a) * (1.7 + .3 * math.sin(2 * a)), .05, math.sin(a) * (1.25 + .18 * math.cos(3 * a))) for a in [i * math.tau / m for i in range(m)]]
    for i in range(m):
        g.poly([V(0, .05, 0), P[i], P[(i + 1) % m]], "water", V(0, 1, 0))
        k = g.rng.uniform(.8, 1.3)
        g.rock(P[i][0], .08, P[i][2], .26 * k, .15 * k, .22 * k, .2, 0)
    for x, z in ((.5, .3), (.75, .05), (-.6, -.3)):
        g.cyl(x, z, .055, .07, .16, "grass", 8)
    g.flowers(.5, .06, .3, .05, 2, .06, .08)
    for x, z in ((-1.35, .5), (-1.2, .7), (1.45, -.6)):
        g.tuft(x, z, .95, 8, .12, w=.025)
        g.rod((x, .75, z), (x + .02, .95, z), .03, "bark", 5)
    g.hit = [-1.9, 1.9, 0, .22, -1.4, 1.4]
    return g


def piaskownica(n):
    g = Decor(n)
    for s in (-1, 1):
        g.bx(s * .8, 0, 0, .16, .26, 1.76, "wood")
        g.bx(0, 0, s * .8, 1.44, .26, .16, "wood")
        g.bx(s * .8, .26, 0, .26, .04, 1.86, "wood")
    g.bx(0, 0, 0, 1.46, .15, 1.46, "sand")
    g.cyl(-.3, -.25, .15, .34, .3, "sand", 10, r1=.12)
    g.cyl(-.3, -.25, .34, .42, .1, "sand", 8, r1=.02)
    g.cyl(.3, .2, .15, .32, .08, "red", 9, r1=.11, cap=False)
    g.cyl(.3, .2, .28, .29, .1, "sand", 9)
    g.ring((.3, .32, .2), .11, .008, "white", 8, "z", 0, math.pi, 4)
    g.bar((.05, .17, .4), (.2, .2, .5), .03, "blue")
    g.bx(.5, .15, -.4, .3, .1, .16, "yellow")
    g.bx(.42, .25, -.4, .12, .1, .15, "yellow")
    for x in (.4, .6):
        for z in (-.5, -.3):
            g.rod((x, .18, z - .02), (x, .18, z + .02), .05, "rubber", 7)
    return g


S, H = "knock", "hard"
MODELS = [
    ("lampa_a", lambda n: lampa(n, False), "lamp"), ("lampa_b", lambda n: lampa(n, True), "lamp"),
    ("lawka_a", lambda n: lawka(n, 0), S, 45, "Ławka"), ("lawka_b", lambda n: lawka(n, 1), S, 70, "Ławka"), ("lawka_c", lambda n: lawka(n, 2), S, 30, "Ławka ogrodowa"),
    ("kosz_a", lambda n: kosz(n, 0), S, 22, "Kosz na śmieci"), ("kosz_b", lambda n: kosz(n, 1), S, 14, "Przepełniony kosz"),
    ("hydrant", hydrant, S, 60, "Hydrant"), ("skrzynka_pocztowa", pocztowa, S, 45, "Skrzynka pocztowa"), ("budka_telefoniczna", budka, S, 110, "Budka telefoniczna"),
    ("parkometr", parkometr, S, 18, "Parkometr"), ("stojak_rowery", stojak, S, 45, "Stojak z rowerami"), ("pacholek", pacholek, S, 30, "Słupek"),
    ("szafka_energetyczna", szafka, S, 80, "Szafka z prądem"), ("gazetomat", gazety, S, 35, "Automat z gazetami"), ("slup_ogloszeniowy", slup, S, 140, "Słup ogłoszeniowy"),
    ("przystanek", przystanek, S, 140, "Przystanek"),
    ("znak_ulica", lambda n: znak(n, [2], "street"), S, 12, "Znak"), ("znak_30", lambda n: znak(n, [0]), S, 12, "Znak"),
    ("znak_zakaz", lambda n: znak(n, [1]), S, 12, "Znak"), ("znak_uwaga", lambda n: znak(n, [6.6], "romb"), S, 12, "Znak"),
    ("krata", krata, "flat"),
    ("donica_a", lambda n: donica(n, 0), S, 70, "Donica"), ("donica_b", lambda n: donica(n, 1), S, 35, "Skrzynia z kwiatami"),
    ("donica_c", lambda n: donica(n, 2), S, 10, "Doniczka"), ("donica_d", lambda n: donica(n, 3), S, 25, "Donice"),
    ("worki_smieci", worki, S, 15, "Worki ze śmieciami"), ("potykacz_a", lambda n: potykacz(n, 4), S, 8, "Potykacz"), ("potykacz_b", lambda n: potykacz(n, 5), S, 8, "Potykacz"),
    ("automat", automat, S, 120, "Automat z napojami"), ("wozek_hotdog", hotdog, S, 80, "Wózek z hot dogami"),
    ("kontener_smieci", kontener_smieci, S, 130, "Śmietnik"), ("recykling", recykling, H),
    ("pacholek_drogowy", pacholek_drogowy, S, 4, "Pachołek"), ("barierka", barierka, S, 15, "Zapora drogowa"), ("bariera_betonowa", betonowa, H),
    ("pomnik", pomnik, H), ("fontanna", fontanna, H), ("hustawka", hustawka, "flat"), ("hustawka_lawka", hustawka_lawka, "flat"), ("zjezdzalnia", zjezdzalnia, "flat"), ("bujak", bujak, S, 25, "Bujak"),
    ("karuzela", karuzela, S, 90, "Karuzela"), ("stol_piknikowy", piknik, S, 50, "Stół piknikowy"), ("rabata", rabata, "flat"), ("oczko_wodne", oczko, "flat"),
    ("piaskownica", piaskownica, S, 60, "Piaskownica"),
]
