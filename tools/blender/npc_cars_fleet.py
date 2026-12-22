# Projekty aut NPC (dołączane przez npc_cars.py - korzysta z jego funkcji).
# Każda funkcja zwraca Car; słownik FLEET na dole: nazwa pliku -> funkcja.
# Auta cywilne mają nadwozie w slocie "paint" (losowy lakier), służby i taxi - w stałych kolorach.


def sedan(paint="paint", mirror="paint", plate="N0 M0N3Y"):
    k = Car((-.82, .84), .28, rims="multi")
    k.body([(-1.38, .7), (-1.3, .77), (-.8, .8), (.5, .78), (1.2, .68), (1.38, .58)],
           [(-1.38, .62), (-.9, .69), (.9, .69), (1.38, .6)], slot=paint)
    k.cabin([(-1.02, .78), (-.62, 1.16), (.08, 1.19), (.66, .77)], .64, .78, slot=paint)
    k.side_windows([(-.95, -.3), (-.25, .6)])
    k.screens()
    k.bumpers(.36, paint, .022)
    k.sills("trim", .24)
    k.front([(.3, .5), (.66, .53), (.66, .64), (.36, .61)], "head", .012, True)
    k.front([(.6, .5), (.8, .5), (.8, .66), (.6, .66)], "amber", .014, True, .3)
    k.grille(.26, .45, .59, 4)
    k.front(rect(-.42, .2, .42, .3), "black", .026, False, .2, False)
    k.rear([(.3, .55), (.72, .55), (.72, .68), (.34, .68)], "tail", .012, True)
    k.rear(rect(-.3, .6, .3, .63), "chrome", .012, True, .2, False)
    k.seams([-.78 + .3, -.27, .42])
    k.hood(.62, 1.24)
    k.mirrors(.45, slot=mirror)
    k.plates(.3, .46, plate)
    k.exhaust([-.4])
    k.badge = (.52, .68)
    k.sill_strip(-.98, .6)
    if paint == "paint":
        k.sunroof(-.42, -.08)
    rbox((0, 1.2, -.5), (.03, .06, .13), paint, .012, (0, 0, 0), taper=(.5, .4))
    for s in (1, -1):
        k.front(circle(s * .52, .25, .035, 12), "chrome", .03, False, .2, False)
        k.front(circle(s * .52, .25, .025, 12), "lens", .032, False, .2, False)
    return k


def kombi():
    k = Car((-.84, .86), .28, rims="steel")
    k.body([(-1.42, .74), (-1.3, .8), (.5, .78), (1.22, .69), (1.4, .58)],
           [(-1.42, .63), (-.9, .69), (.9, .69), (1.4, .6)])
    k.cabin([(-1.4, .79), (-1.2, 1.17), (.1, 1.2), (.66, .77)], .64, .78)
    k.side_windows([(-1.32, -.82), (-.76, -.24), (-.18, .6)])
    k.screens()
    k.bumpers(.35, "trim", .028)
    k.b.side(rect(-1.3, .42, 1.3, .47), "trim", .012, True, .4)
    # drewniane boki - klasyk rodzinnych wakacji
    k.b.side(rect(-1.25, .5, .5, .7), "wood", .008)
    for y in (.5, .7):
        k.b.side(rect(-1.26, y - .012, .51, y + .012), "cream", .012, True, .4)
    k.front(rect(.36, .47, .64, .62), "head", .012, True)
    k.front(rect(.65, .47, .75, .62), "amber", .013, True)
    k.grille(.33, .47, .62, 9, "chrome", vertical=True)
    k.rear(rect(.52, .5, .75, .78), "tail", .012, True)
    k.rear(rect(.52, .5, .75, .57), "amber", .016, True)
    k.seams([-.8, -.21, .44], y0=.24)
    k.hood(.64, 1.26)
    k.mirrors(.46, slot="trim")
    k.plates(.29, .58, "HELP ME")
    k.exhaust([.42])
    # bagażnik dachowy z walizkami
    for x in (.42, -.42):
        rbox((x, 1.24, -.5), (.025, .025, 1.2), "chrome", .008, seg=1)
        for z in (-1.0, -.5, 0):
            rbox((x, 1.21, z), (.025, .06, .03), "chrome", 0)
    rbox((.14, 1.33, -.62), (.46, .17, .62), "interior", .035, (0, 4, 0))
    rbox((-.25, 1.31, -.4), (.28, .13, .5), "red", .03, (0, -6, 0))
    rbox((.12, 1.45, -.6), (.3, .1, .42), "blue", .03, (0, 14, 0))
    for z in (-.78, -.44):
        rbox((.14, 1.42, z), (.475, .012, .02), "black", 0)
    k.badge = (None, .7)
    k.rear_wiper()
    k.sill_strip(-1.34, .6)
    k.mudflaps()
    for i in range(3):                                      # dzieciaki przyklejone do szyby
        x = -.32 + i * .3
        k.c.patch(circle(x, .93 + .03 * (i % 2), .055, 12), "z", 0, -3, "sausage", .0125)
        for e in (-.02, .02):
            k.c.patch(circle(x + e, .945 + .03 * (i % 2), .01, 6), "z", 0, -3, "black", .015)
    text("MY OTHER RIDE IS A DIVORCE", (0, .33, -1.462), .8, "yellow", "-z")
    return k


def hatchback():
    k = Car((-.7, .74), .27, rims="five")
    k.body([(-1.12, .74), (-1.02, .8), (.45, .77), (1.02, .68), (1.18, .57)],
           [(-1.12, .62), (-.7, .68), (.7, .68), (1.18, .57)])
    k.cabin([(-1.1, .78), (-.86, 1.14), (-.7, 1.19), (.08, 1.2), (.64, .76)], .63, .77)
    k.side_windows([(-.98, -.36), (-.3, .58)])
    k.screens()
    k.bumpers(.35, "paint", .024)
    k.sills("trim", .25)
    k.flares("trim", .035, .016)
    k.front([(.34, .47), (.7, .52), (.7, .67), (.42, .6)], "head", .014, True)
    k.front(rect(-.3, .5, .3, .57), "black", .01, False, .3, False)
    k.front(rect(-.4, .2, .4, .32), "black", .028, False, .2, False)
    k.round_lamp(.48, .26, .04, 1.185, ring="black")
    k.rear(rect(.5, .5, .75, .8), "tail", .014, True)
    k.badge = (.535, .66)
    k.rear_wiper()
    k.sunroof(-.5, -.06)
    k.seams([-.33, .42])
    k.hood(.6, 1.06)
    k.mirrors(.44)
    k.plates(.33, .5, "2 SMOL")
    k.exhaust([.36, .44], r=.026)
    rbox((0, 1.185, -.9), (1.0, .03, .2), "paint", .012, (10, 0, 0))
    cyl((.0, 1.3, -.62), .006, .2, "y", "trim", 5)
    rbox((.3, .2, -1.2), (.05, .12, .012), "red", 0)       # ucho holownicze
    k.side_text("0-60 EVENTUALLY", .02, .36, .72, "white", .055)
    return k


def garbus():
    """Pękaty staruszek z osobnymi błotnikami."""
    k = Car((-.74, .78), .29, rims="hubcap", x=.56)
    k.body([(-1.22, .42), (-1.05, .62), (-.7, .76), (.5, .77), (.95, .68), (1.12, .52), (1.18, .42)],
           [(-1.22, .36), (-.8, .52), (0, .56), (.7, .5), (1.18, .43)], waist=.55, h=.07, r=.14, crown=.03)
    k.cabin([(-1.05, .62), (-.8, .94), (-.45, 1.17), (-.05, 1.25), (.3, 1.16), (.52, .78)], .55, .76, tum=.24, r=.14, h=.09, crown=.03)
    k.side_windows([(-.72, -.3), (-.22, .44)], m=.075)
    k.screens(m=.09, top=1.09)
    for z in k.wz:                       # błotniki
        for s in (1, -1):
            f = Loft([(z - .46, .3), (z - .36, .5), (z - .15, .66), (z + .12, .67), (z + .34, .52), (z + .45, .3)], .2,
                     .16, .4, r=.1, tum=.1, tuck=0, end_r=.08, h=.05, slot="paint_dark")
            c = prism(circle(z, .3, .335, 22), "x", -.3 * s, .5 * s, "trim")
            boolean(f.ob, c, "DIFFERENCE")
            drop(c)
            f.ob.data.transform(Matrix.Translation((s * .56, 0, 0)))
    for s in (1, -1):                    # stopnie
        rbox((s * .6, .22, .02), (.2, .05, .8), "trim", .02)
    k.round_lamp(.5, .56, .1, 1.17)
    for s in (1, -1):
        rbox((s * .54, .5, -1.17), (.1, .16, .06), "tail", .03)
        cyl((s * .36, .27, 1.26), .025, .16, "y", "chrome", 8)
        cyl((s * .36, .27, -1.26), .025, .16, "y", "chrome", 8)
    rbox((0, .27, 1.24), (1.2, .055, .06), "chrome", .025)
    rbox((0, .27, -1.24), (1.2, .055, .06), "chrome", .025)
    k.b.patch(rect(-.012, .6, .012, 1.15), "y", .4, 2, "chrome", .012, True)
    k.seams([-.25, .42], y0=.3)
    k.mirrors(.36, slot="chrome")
    rbox((0, .44, -1.235), (.28, .075, .02), "white", .004, seg=1)
    text("BUG OFF", (0, .44, -1.247), .22, "black", "-z", max_h=.045)
    # kwiatek na masce i klucz do nakręcania z tyłu
    for i in range(5):
        a = math.tau * i / 5
        cyl((.24 + .05 * math.cos(a), .8, .72 + .05 * math.sin(a)), .03, .03, "y", "white", 8)
    cyl((.24, .81, .72), .025, .035, "y", "yellow", 8)
    cyl((0, .66, -1.2), .022, .3, "z", "chrome", 8)
    for s in (1, -1):
        o = lathe([(-.018, .05), (-.018, .1), (.018, .1), (.018, .05)], "chrome", 14, ring=True)
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
        move(o, (s * .09, .66, -1.36))
    k.b.z0 = -1.22
    # bagażnik z deską surfingową
    for z in (-.42, .06):
        rbox((0, 1.315, z), (.86, .025, .03), "chrome", 0)
        for s in (1, -1):
            cyl((s * .4, 1.24, z), .012, .16, "y", "chrome", 6)
    o = lathe([(-.9, .02), (-.8, .1), (-.45, .19), (0, .21), (.5, .17), (.82, .07), (.9, .015)], "cream", 14, 60)
    o.data.transform(Matrix.Diagonal((1, 1, .13, 1)))
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
    move(o, (.05, 1.36, -.18))
    rbox((.05, 1.387, -.18), (.05, .006, 1.45), "red", 0)
    rbox((.05, 1.33, .52), (.02, .12, .14), "red", .008, taper=(1, .5))
    k.boot = False
    for i in range(4):                                     # kratka silnika
        k.b.patch(rect(-.2, -.98 + i * .05, .2, -.96 + i * .05), "y", .4, 2, "seam", .004)
    return k


def suv():
    k = Car((-.8, .82), .31, .22, rims="five")
    k.body([(-1.36, .84), (-1.26, .92), (.5, .9), (1.12, .83), (1.34, .7)],
           [(-1.36, .65), (-.9, .71), (.9, .71), (1.34, .63)], y0=.22, waist=.58)
    k.cabin([(-1.34, .9), (-1.12, 1.3), (.06, 1.34), (.62, .89)], .66, .9, tum=.26)
    k.side_windows([(-1.24, -.8), (-.74, -.24), (-.18, .56)])
    k.screens()
    k.bumpers(.42, "trim", .026)
    k.flares("trim", .05, .018)
    k.sills("trim", .33, .018)
    k.front([(.36, .6), (.7, .64), (.7, .76), (.36, .72)], "head", .014, True)
    k.grille(.31, .53, .73, 3)
    k.front(rect(-.3, .26, .3, .34), "chrome", .034, False, .2, False)
    k.rear(rect(.54, .56, .76, .88), "tail", .014, True)
    k.seams([-.78, -.21, .42], y0=.35)
    k.hood(.6, 1.18)
    k.mirrors(.42)
    k.plates(.46, .56, "SCH00L")
    k.exhaust([-.44, .44])
    for x in (.46, -.46):
        rbox((x, 1.385, -.5), (.03, .03, 1.1), "chrome", .01, seg=1)
        for z in (-.98, 0):
            rbox((x, 1.355, z), (.03, .05, .06), "trim", 0)
    text("BABY ON BOARD", (-.2, 1.0, -1.33), .3, "yellow", "-z")
    k.badge = (.63, .74)
    k.rear_wiper()
    k.sunroof(-.75, -.05, .36)
    k.sill_strip(-1.26, .56)
    for s in (1, -1):
        rbox((s * .73, .24, .02), (.1, .03, .86), "chrome", .012, seg=1)
        k.front(circle(s * .5, .33, .042, 12), "chrome", .034, False, .2, False)
        k.front(circle(s * .5, .33, .03, 12), "lens", .036, False, .2, False)
    for z in (-.9, -.1):
        rbox((0, 1.4, z), (.95, .02, .04), "trim", .006, seg=1)
    return k


def terenowka():
    """Kanciasta terenówka z wyprawowym osprzętem."""
    k = Car((-.72, .8), .34, .24, rims="dark")
    k.body([(-1.18, .92), (.5, .93), (1.14, .9), (1.22, .86)], [(-1.18, .67), (1.22, .66)], y0=.28, waist=.6,
           r=.035, end_r=.035, h=.015, tuck=.03, tum=.03)
    k.cabin([(-1.17, .92), (-1.15, 1.4), (.28, 1.42), (.46, .92)], .65, .93, tum=.1, r=.045, h=.015, end_r=.03)
    k.side_windows([(-1.06, -.62), (-.54, -.12), (-.06, .4)], m=.075)
    k.screens(m=.08, split=True)
    k.flares("trim", .07, .05)
    k.sills("trim", .38, .03)
    k.round_lamp(.48, .72, .095, 1.225, ring="trim")
    k.grille(.33, .6, .84, 6, "trim", "black", vertical=True)
    rbox((0, .42, 1.3), (1.36, .16, .16), "trim", .03)
    rbox((0, .42, -1.22), (1.36, .15, .12), "trim", .03)
    for s in (1, -1):                          # orurowanie, reflektory na dachu
        cyl((s * .26, .68, 1.38), .022, .46, "y", "chrome", 8)
        rbox((s * .56, .97, 1.08), (.07, .05, .13), "amber", .015)
        rbox((s * .59, .64, -1.19), (.1, .2, .04), "tail", .012)
        for x in (.14, .4):
            cyl((s * x, 1.52, .3), .07, .06, "z", "trim", 12)
            cyl((s * x, 1.52, .335), .06, .012, "z", "yellow", 12)
    cyl((0, .9, 1.38), .022, .56, "x", "chrome", 8)
    cyl((0, .7, 1.38), .016, .52, "x", "chrome", 8)
    rbox((0, 1.45, .3), (1.05, .03, .04), "trim", 0)
    for x in (-.5, -.25, 0, .25, .5):
        rbox((x, 1.46, -.45), (.025, .025, 1.25), "trim", 0)
    for z in (-1.05, -.45, .16):
        rbox((0, 1.47, z), (1.1, .025, .025), "trim", 0)
    rbox((.24, 1.56, -.75), (.24, .17, .4), "green", .025)
    rbox((-.22, 1.55, -.6), (.36, .16, .5), "interior", .06)
    w = wheel("spare", (0, 0, 0), .29, .17, "dark", 1)
    w.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
    w.location = (0, 0, 0)
    move(w, (-.08, .84, -1.27))
    k.seams([-.58, -.09, .38], y0=.4, slot="trim")
    k.mirrors(.42, slot="trim")
    rbox((.45, .5, -1.29), (.26, .07, .014), "white", .004, seg=1)
    text("MUDDY", (.45, .5, -1.3), .2, "black", "-z")
    cyl((-.62, 1.2, .54), .022, .62, "y", "trim", 8)
    rbox((-.62, 1.53, .55), (.07, .09, .08), "trim", .02)
    k.boot = False
    rbox((0, .43, 1.37), (.32, .1, .06), "grey", .015)     # wyciągarka z hakiem
    cyl((0, .43, 1.4), .035, .2, "x", "chrome", 10)
    rbox((.0, .36, 1.42), (.04, .08, .03), "red", .01)
    for s in (1, -1):
        for z in (.62, 1.02):
            rbox((s * .6, .925, z), (.05, .03, .07), "trim", .008, seg=1)
        k.b.side(rect(-.5, .72, .3, .735), "trim", .008, True, .4)
    rbox((.66, 1.14, -.86), (.05, .32, .24), "red", .02)   # kanister
    rbox((.69, 1.14, -.86), (.01, .2, .03), "yellow", 0, (45, 0, 0))
    cyl((-.68, 1.12, -.84), .014, .5, "y", "wood", 6)      # łopata
    rbox((-.685, 1.4, -.84), (.015, .16, .13), "grey", .006, seg=1)
    k.mudflaps()
    k.side_text("OFF ROAD, ON MEDS", .02, .5, .56, "white", .06)
    return k


def coupe():
    k = Car((-.78, .82), .29, .23, rims="gold")
    k.body([(-1.34, .7), (-1.26, .77), (-.7, .78), (.45, .72), (1.15, .6), (1.36, .48)],
           [(-1.34, .62), (-.8, .71), (0, .66), (.85, .7), (1.36, .55)], y0=.13, waist=.46, h=.06)
    k.cabin([(-1.12, .75), (-.5, 1.07), (-.08, 1.1), (.56, .72)], .6, .74, tum=.36, h=.05)
    k.side_windows([(-.74, -.38), (-.32, .5)])
    k.screens()
    k.bumpers(.3, "paint", .02)
    k.sills("trim", .21, .03)
    k.front([(.34, .43), (.7, .47), (.7, .58), (.44, .53)], "head", .012, True)
    k.front([(-.46, .18), (.46, .18), (.36, .37), (-.36, .37)], "black", .026, False, .3, False)
    rbox((0, .14, 1.29), (1.12, .025, .2), "trim", .008)
    k.rear(rect(-.7, .56, .7, .66), "black", .01, False, .3, False)
    for s in (1, -1):
        for x in (.42, .56):
            cyl((s * x, .61, -1.35), .048, .03, "z", "tail", 14)
        rbox((s * .46, .87, -1.18), (.03, .24, .12), "trim", 0, (-12, 0, 0))
        rbox((s * .63, 1.0, -1.22), (.02, .11, .24), "paint", .008, seg=1)
    rbox((0, .99, -1.22), (1.26, .025, .22), "paint", .01, (8, 0, 0))
    # wlot na masce i pasy
    for x in (.14, -.14):
        k.b.patch(rect(x - .07, .2, x + .07, 1.5), "y", .4, 2, "white", .004)
        k.b.patch(rect(x - .07, -1.5, x + .07, -.9), "y", .4, 2, "white", .004)
        k.c.patch(rect(x - .07, -.52, x + .07, -.02), "y", .95, 2, "white", .004)
    rbox((0, .74, .72), (.3, .07, .3), "black", .03, (8, 0, 0))
    k.seams([-.36, .44], y0=.24)
    k.mirrors(.38)
    k.plates(.24, .42, "MIDL1FE", f=False)
    k.boot = False
    k.exhaust([-.42, -.32, .32, .42], .18, .035)
    for i in range(3):                                      # siatka chłodnicy
        k.front(rect(-.4, .215 + i * .05, .4, .222 + i * .05), "grey", .03, False, .3, False)
    for z in (.25, .19, .13):
        k.b.side([(z + .0, .33), (z + .03, .33), (z + .01, .4), (z - .02, .4)], "black", .007)
    k.b.side(circle(-.04, .55, .115, 20), "white", .007)
    k.side_text("69", -.04, .55, .14, "black", .12)
    k.side_text("TORQUE DIRTY TO ME", .02, .27, .8, "white", .06)
    for x in (-.34, -.2, -.06, .06, .2, .34):               # dyfuzor
        rbox((x, .17, -1.34), (.015, .09, .16), "black", 0)
    return k


def supersport():
    """Klin z lat 80. - silnik z tyłu, skrzydło, wloty."""
    k = Car((-.76, .82), .28, .25, rims="cross")
    k.body([(-1.36, .72), (-1.3, .76), (-.5, .75), (.4, .71), (1.12, .63), (1.3, .45), (1.4, .34)],
           [(-1.36, .69), (-.6, .72), (.3, .66), (1.0, .68), (1.4, .56)], y0=.12, waist=.42, r=.04, h=.03, end_r=.05)
    k.cabin([(-1.1, .74), (-.42, .98), (-.12, 1.0), (.72, .66)], .57, .7, tum=.45, h=.03, r=.05)
    k.side_windows([(-.52, -.2), (-.14, .5)], lo=.04, m=.05)
    k.screens(rear=False, lo=.0, m=.05)
    for i in range(5):                          # żaluzje nad silnikiem
        z = -.52 - i * .115
        rbox((0, k.c.y1(z) + .015, z), (.74, .014, .1), "black", .004, (-8, 0, 0), seg=1)
    k.front(rect(-1, .05, 1, .2), "trim", .022, True, .26, False)
    k.rear(rect(-1, .05, 1, .3), "trim", .022, True, .26, False)
    k.sills("trim", .2, .025)
    k.front(rect(.4, .235, .66, .3), "head", .012, True)
    k.front(rect(.6, .235, .8, .3), "amber", .014, True)
    for s in (1, -1):                           # otwierane lampy
        rbox((s * .43, k.b.y1(1.02) + .035, 1.02), (.24, .1, .14), "paint", .015)
        rbox((s * .43, k.b.y1(1.02) + .04, 1.09), (.2, .065, .02), "lens", .005, seg=1)
        rbox((s * .55, .88, -1.16), (.03, .3, .16), "paint", .008, (-15, 0, 0), seg=1)
    rbox((0, 1.03, -1.24), (1.38, .035, .26), "paint", .012, (7, 0, 0))
    k.b.side([(-.42, .34), (-.02, .4), (-.02, .46), (-.42, .62)], "black", .01)
    for i in range(3):
        k.b.side([(-.42, .4 + i * .07), (-.06, .415 + i * .02), (-.06, .425 + i * .02), (-.42, .42 + i * .07)], "paint", .02, True, .4)
    k.rear(rect(-.64, .46, .64, .64), "black", .01, False, .3, False)
    k.rear(rect(.28, .49, .62, .61), "tail", .016, True)
    k.seams([-.2 + .22, .56], y0=.24, y1=.6, handles=False)
    k.mirrors(.42, .68)
    k.plates(.2, .38, "SM0L PP", f=False)
    k.exhaust([-.12, -.04, .04, .12], .2, .034)
    k.boot = False
    k.badge = (.4, None)
    for x in (-.4, -.24, -.08, .08, .24, .4):
        rbox((x, .16, -1.36), (.015, .12, .16), "black", 0)
    for s in (1, -1):                                      # wloty na masce
        k.b.patch([(s * .1, 1.02), (s * .3, 1.02), (s * .26, .84), (s * .13, .84)], "y", .3, 2, "black", .006)
    text("V12", (.42, .69, -1.372), .13, "white", "-z")
    text("TESTOSTERONA", (-.36, .69, -1.372), .4, "white", "-z")
    return k


def muscle():
    k = Car((-.84, .86), .3, .24, rims="five")
    k.body([(-1.42, .72), (-1.34, .8), (-.55, .82), (.42, .78), (1.28, .74), (1.42, .66)],
           [(-1.42, .64), (-.8, .71), (0, .67), (.9, .7), (1.42, .64)], y0=.17, waist=.52, r=.05)
    k.cabin([(-1.14, .8), (-.52, 1.1), (-.06, 1.13), (.42, .77)], .6, .79, tum=.34)
    k.side_windows([(-.72, -.36), (-.3, .36)])
    k.screens()
    k.front(rect(-.66, .47, .66, .66), "black", .008, False, .2, False)
    k.round_lamp(.54, .565, .07, 1.42)
    k.round_lamp(.36, .565, .055, 1.42)
    for i in range(3):
        rbox((0, .51 + i * .055, 1.425), (.5, .01, .02), "chrome", 0)
    k.front(rect(-1, .27, 1, .4), "chrome", .032, True, .24, False)
    k.rear(rect(-1, .27, 1, .4), "chrome", .032, True, .24, False)
    k.rear(rect(-.62, .52, .62, .66), "black", .008, False, .2, False)
    for s in (1, -1):
        for x in (.22, .36, .5):
            k.rear(rect(min(s * x, s * (x + .11)), .54, max(s * x, s * (x + .11)), .64), "tail", .014, True, .2, False)
    # sprężarka wystająca z maski
    rbox((0, .83, .86), (.4, .06, .46), "black", .015)
    rbox((0, .93, .84), (.26, .16, .34), "chrome", .02)
    rbox((0, 1.05, .87), (.32, .12, .26), "chrome", .03, taper=(.85, .75))
    for x in (-.09, 0, .09):
        cyl((x, 1.05, 1.0), .034, .02, "z", "black", 10)
    for x in (.42, -.42):
        k.b.patch(rect(x - .05, .45, x + .05, 1.5), "y", .4, 2, "black", .004)
        k.b.patch(rect(x - .05, -1.5, x + .05, -.95), "y", .4, 2, "black", .004)
    k.b.side(rect(-1.4, .66, 1.36, .69), "black", .006)
    k.seams([-.34, .36], y0=.24)
    k.mirrors(.3, slot="chrome")
    k.plates(.34, .47, "ALIM0NY")
    for s in (1, -1):
        cyl((s * .64, .2, 0), .035, 1.0, "z", "chrome", 8)
    k.exhaust([-.42, .42], .2, .04)
    k.boot = False
    k.side_text("BIG BLOCK, SMALL TALK", .02, .36, .84, "white", .06)
    for s in (1, -1):
        cyl((s * .5, .795, 1.22), .022, .02, "y", "chrome", 10)
        rbox((s * .1, 1.0, .72), (.05, .1, .06), "red", .015)
    rbox((0, 1.13, .85), (.12, .03, .16), "black", .012)
    return k


def pickup():
    k = Car((-.86, .9), .33, .24, rims="steel")
    k.body([(-1.52, .84), (.5, .86), (1.32, .82), (1.46, .72)], [(-1.52, .69), (1.0, .71), (1.46, .65)], y0=.25,
           waist=.58, r=.05, end_r=.05, tuck=.08, tum=.05)
    # paka
    c = prism(rect(-.58, -1.44, .58, -.36), "y", .46, 1.5, "trim")
    boolean(k.b.ob, c, "DIFFERENCE")
    drop(c)
    k.cabin([(-.33, .84), (-.27, 1.3), (.22, 1.32), (.64, .85)], .64, .86, tum=.24, h=.02)
    k.side_windows([(-.24, .58)])
    k.screens(mid=.1)
    k.front(rect(-1, .1, 1, .42), "chrome", .035, True, .24, False)
    k.rear(rect(-1, .1, 1, .4), "chrome", .035, True, .24, False)
    k.flares("trim", .05, .022)
    k.sills("trim", .33, .025)
    k.front(rect(.42, .5, .66, .74), "head", .014, True)
    k.front(rect(.42, .5, .74, .56), "amber", .018, True)
    k.grille(.38, .48, .75, 3)
    k.rear(rect(.55, .5, .76, .76), "tail", .014, True)
    text("BIG DEBT", (0, .66, -1.53), .8, "white", "-z")
    k.seams([-.28, .5], y0=.36)
    k.hood(.66, 1.32)
    k.mirrors(.46, slot="chrome", big=True)
    k.plates(.35, .32, "COMP3NS8")
    k.mudflaps()
    k.boot = False
    k.badge = (.615, None)
    k.exhaust([.5], .25, .045)
    # graty na pace: opona, deski, kanapa ;)
    w = wheel("old", (0, 0, 0), .24, .16, "steel", 1)
    w.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    w.location = (0, 0, 0)
    move(w, (.28, .56, -.62))
    rbox((-.12, .6, -1.06), (.78, .2, .34), "red", .05)
    rbox((-.12, .78, -1.23), (.78, .36, .13), "red", .05)
    for s in (.32, -.56):
        rbox((s, .7, -1.08), (.12, .3, .36), "red", .05)
    for i in range(3):
        rbox((-.45 + i * .1, .5 + i * .02, -.7), (.08, .03, .5), "wood", .004, (0, 4 * i, 0), seg=1)
    # pałąk z lampami
    for s in (1, -1):
        cyl((s * .52, 1.08, -.4), .025, .5, "y", "trim", 8)
        for x in (.12, .34):
            cyl((s * x, 1.39, -.37), .055, .05, "z", "yellow", 12)
    cyl((0, 1.33, -.4), .025, 1.08, "x", "trim", 8)
    rbox((0, .28, 1.5), (.24, .06, .08), "red", .02)
    k.side_text("LIFTED, NOT GIFTED", .02, .47, .86, "white", .07)
    for y0 in (.5, .82):
        k.rear(rect(-.5, y0 - .005, .5, y0 + .005), "seam", .0035, mirror=False)
    rbox((0, .8, -1.525), (.2, .035, .02), "chrome", .008, seg=1)
    return k


def minivan():
    k = Car((-.86, .86), .28, rims="steel")
    k.body([(-1.4, .74), (-1.32, .82), (.72, .8), (1.22, .68), (1.4, .56)],
           [(-1.4, .66), (-.9, .71), (.9, .71), (1.4, .58)], h=.05)
    k.cabin([(-1.39, .8), (-1.24, 1.3), (-1.1, 1.34), (.2, 1.35), (.98, .77)], .66, .8, tum=.22, h=.05)
    k.side_windows([(-1.28, -.72), (-.66, .0), (.06, .74)])
    k.screens()
    k.bumpers(.36, "paint", .022)
    k.sills("trim", .25)
    k.front([(.32, .5), (.7, .55), (.7, .68), (.4, .62)], "head", .014, True)
    k.grille(.28, .48, .58, 2)
    k.rear(rect(.55, .6, .78, .82), "tail", .012, True)
    k.b.side(rect(-1.3, .6, 0, .615), "seam", .004)   # szyna drzwi przesuwnych
    k.seams([-.69, .03, .66])
    k.mirrors(.62)
    k.plates(.3, .5, "5 KIDS")
    k.exhaust([-.44])
    # naklejki "rodzinka" na tylnej szybie i narciarski box
    for i, h in enumerate((.15, .13, .1, .08, .07)):
        x = .3 - i * .13
        for pts in (rect(x - .022, .85, x + .022, .85 + h * .7), circle(x, .85 + h * .7 + .024, .022, 8)):
            k.c.patch(pts, "z", 0, -3, "white", .014)
    rbox((.05, 1.47, -.45), (.6, .17, 1.3), "black", .07, seg=3)
    for z in (-.9, 0):
        rbox((0, 1.375, z), (1.0, .03, .05), "chrome", 0)
    k.badge = (.53, .66)
    k.sill_strip(-1.3, .8)
    k.b.side(rect(.12, .4, .52, .406), "primer", .006)     # rysa z parkingu
    k.b.side([(-.3, .4), (.0, .43), (.0, .44), (-.32, .41)], "primer", .006)
    for s in (1, -1):
        k.c.side(rect(.1 - .02, .84, .1, 1.28), "trim", .012)
    text("LIVE LAUGH LOAN", (0, .4, -1.43), .6, "white", "-z")
    return k


def kabriolet():
    k = Car((-.76, .8), .28, .22, rims="multi")
    k.body([(-1.3, .68), (-1.2, .76), (-.6, .78), (.45, .76), (1.1, .67), (1.32, .54)],
           [(-1.3, .6), (-.8, .69), (.8, .69), (1.32, .56)], h=.05, r=.09)
    # wnętrze
    c = prism([(-.5, -.56), (.5, -.56), (.52, .44), (-.52, .44)], "y", .4, 1.5, "interior")
    boolean(k.b.ob, c, "DIFFERENCE")
    drop(c)
    k.belt, k.roof = .77, 1.06
    for s in (1, -1):
        rbox((s * .25, .52, -.1), (.36, .14, .4), "cream", .04)
        rbox((s * .25, .74, -.33), (.36, .42, .12), "cream", .05, (-12, 0, 0))
        rbox((s * .25, .97, -.39), (.2, .12, .08), "cream", .03, (-12, 0, 0))
        rbox((s * .56, .9, .4), (.03, .36, .04), "chrome", .008, (-32, 0, 0), seg=1)
        rbox((s * .7 * .98, .83, .4), (.1, .07, .06), "paint", .02)
    rbox((0, .74, .36), (1.0, .14, .16), "interior", .04)
    rbox((0, .885, .4), (1.08, .33, .012), "glass", 0, (-32, 0, 0))
    rbox((0, 1.05, .3), (1.14, .03, .04), "chrome", .01, seg=1)
    o = lathe([(-.012, .09), (-.012, .115), (.012, .115), (.012, .09)], "black", 16, ring=True)
    o.data.transform(Matrix.Rotation(math.pi / 2 , 4, "Z"))
    move(o, (.25, .8, .2), (25, 0, 0))
    rbox((0, .83, -.7), (1.06, .14, .3), "interior", .06)      # złożony dach
    rbox((-.05, .83, .5), (.04, .02, .02), "chrome", 0)
    k.bumpers(.34, "paint", .02)
    k.round_lamp(.5, .53, .085, 1.27)
    k.grille(.26, .43, .57, 4)
    k.front(rect(-.4, .2, .4, .3), "black", .024, False, .2, False)
    k.rear(rect(.36, .54, .74, .63), "tail", .014, True)
    k.b.side(rect(-1.25, .57, 1.2, .585), "chrome", .01, True, .4)
    k.seams([-.42, .46], y0=.24, y1=.72)
    k.hood(.6, 1.18)
    k.plates(.28, .44, "TAN LN5")
    k.exhaust([-.38, .38])
    # koło ratunkowe na złożonym dachu
    o = lathe([(-.03, .1), (-.045, .14), (-.03, .18), (0, .19), (.03, .18), (.045, .14), (.03, .1), (0, .09)], "orange", 16, 60, True)
    o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    move(o, (-.05, .94, -.68), (6, 0, 0))
    k.badge = (.62, .66)
    for s in (1, -1):
        rbox((s * .035, .9, .32), (.045, .045, .045), "white", .008, (10, 20 * s, 0), seg=1)     # kostki
        cyl((s * .035, .97, .33), .004, .11, "y", "black", 4)
        rbox((s * .53, .73, -.05), (.03, .1, .8), "interior", .012, seg=1)
    rbox((0, .56, .05), (.12, .1, .5), "interior", .02)
    cyl((0, .68, .12), .01, .16, "y", "chrome", 6)
    cyl((0, .77, .12), .025, .04, "y", "black", 8)
    rbox((-.25, .82, -.33), (.3, .02, .16), "red", .008, (-12, 0, 0), seg=1)                  # ręcznik
    cyl((.5, .95, -.98), .006, .42, "y", "chrome", 5)
    return k


def gruz():
    """Złom na kołach: drzwi z innego auta, rdza, zderzak na taśmie, worek zamiast szyby."""
    k = Car((-.82, .82), .27, rims="steel")
    k.body([(-1.34, .74), (-1.28, .79), (-.72, .8), (.5, .79), (1.24, .73), (1.34, .68)],
           [(-1.34, .66), (.9, .69), (1.34, .65)], y0=.18, r=.035, end_r=.04, h=.015, tum=.06)
    k.cabin([(-.95, .79), (-.76, 1.15), (.16, 1.17), (.56, .79)], .63, .79, tum=.22, r=.05, h=.015)
    k.side_windows([(-.86, -.34), (-.27, .52)])
    k.screens()
    k.b.patch(rect(-.25, .22, .44, .84), "x", .2, 1, "primer", .004)                 # drzwi ze szrotu
    k.b.patch([(.5, .5), (1.3, .5), (1.3, .72), (.95, .79), (.5, .82)], "x", -.2, -1, "orange", .004)
    for poly in ([(-1.3, .24), (-1.05, .27), (-1.12, .44), (-1.25, .52), (-1.34, .4)], [(-.4, .2), (.1, .2), (0, .3), (-.2, .27), (-.3, .34)],
                 [(1.1, .24), (1.3, .25), (1.28, .46), (1.18, .4)], [(-.62, .6), (-.5, .55), (-.42, .64), (-.52, .72)]):
        k.b.side(poly, "rust", .007)
    k.b.patch([(-.4, .7), (-.1, .66), (.05, .8), (-.15, .98), (-.38, .9)], "y", .5, 2, "rust", .005)
    k.c.patch([(.1, -.6), (.34, -.55), (.28, -.3), (.12, -.36)], "y", 1.0, 2, "rust", .005)
    k.c.side([(-.86, .81), (-.34, .81), (-.34, 1.1), (-.74, 1.1)], "trash", .02)      # worek na śmieci
    k.c.side(rect(-.8, .93, -.34, .955), "tape", .024)
    k.front(rect(-.66, .5, .66, .67), "trim", .006, False, .2, False)
    rbox((.5, .585, 1.345), (.24, .13, .03), "head", .015)
    cyl((-.5, .585, 1.33), .07, .03, "z", "black", 12)                                 # wybita lampa
    rbox((-.5, .585, 1.352), (.26, .025, .01), "tape", 0, (0, 0, 28))
    rbox((-.5, .585, 1.352), (.26, .025, .01), "tape", 0, (0, 0, -28))
    for i in range(3):
        rbox((0, .53 + i * .05, 1.345), (.62, .012, .02), "chrome", 0)
    rbox((.02, .31, 1.38), (1.34, .12, .1), "chrome", .03, (0, 0, 5))                  # krzywy zderzak
    rbox((0, .33, -1.38), (1.34, .12, .1), "trim", .03, (0, 0, -2))
    for x in (.38, -.3):
        rbox((x, .36, 1.4), (.06, .26, .1), "tape", .01, (0, 0, 5))
    k.rear(rect(.46, .5, .7, .66), "tail", .01, True)
    k.seams([-.6, -.3, .47], y0=.24)
    k.hood(.62, 1.2)
    k.mirrors(.42, slot="black")
    k.plates(.47, .47, "RUNS OK", f=False)
    k.exhaust([-.42], .15, .035, "rust")
    text("FOR SALE", (0, .92, -.985), .42, "white", "-z")
    # materac na dachu
    rbox((0, 1.255, -.3), (1.05, .13, 1.3), "cream", .05)
    for i in range(6):
        rbox((0, 1.255, -.82 + i * .21), (1.056, .1, .018), "primer", 0)
    for z in (-.7, .1):
        rbox((0, 1.26, z), (1.09, .15, .03), "blue", .01, seg=1)
    k.c.patch([(-.52, .93), (-.3, .9), (-.12, 1.0), (-.13, 1.006), (-.3, .908), (-.52, .938)], "z", 0, 3, "white", .013)
    k.c.patch([(-.32, .9), (-.31, .9), (-.38, 1.08), (-.39, 1.08)], "z", 0, 3, "white", .013)     # pęknięta szyba
    k.side_text("NO LOWBALLS", .1, .44, .5, "black", .07)
    k.boot = False
    rbox((.1, .705, -1.35), (.5, .02, .012), "tape", 0, (0, 0, 6))
    return k


def dostawczak():
    """Van hydraulika."""
    k = Car((-.86, .92), .29, rims="steel")
    k.body([(-1.5, .82), (.85, .82), (1.3, .72), (1.46, .56)], [(-1.5, .7), (1.0, .71), (1.46, .61)], y0=.18,
           waist=.55, r=.04, h=.05, tuck=.06, tum=.02, end_r=.05)
    k.cabin([(-1.49, .8), (-1.46, 1.5), (.3, 1.52), (.5, 1.46), (1.08, .8)], .69, .82, tum=.09, r=.07, h=.03, end_r=.04)
    k.side_windows([(.1, .94)], m=.08)
    k.screens(rear=False, mid=.2, top=1.36)
    for s in (1, -1):
        k.c.patch(rect(min(s * .06, s * .54), 1.02, max(s * .06, s * .54), 1.38), "z", -1.2, -2, "glass", .008)
    k.rear(rect(-.006, .3, .006, .8), "seam", .004, False, .2, False)
    k.c.patch(rect(-.006, .8, .006, 1.48), "z", -1.2, -2, "seam", .004)
    k.bumpers(.36, "trim", .028)
    k.b.side(rect(-1.4, .44, 1.2, .5), "trim", .014, True, .4)
    k.front([(.34, .5), (.7, .55), (.7, .7), (.44, .64)], "head", .014, True)
    k.grille(.3, .46, .62, 3, "trim")
    k.rear(rect(.58, .52, .78, .8), "tail", .014, True)
    k.b.side(rect(-1.4, .72, .0, .73), "seam", .004)
    k.seams([.04, .86], y0=.26)
    k.mirrors(.84, big=True)
    k.plates(.29, .42, "P1PE", True)
    x = k.c.x(-.7, 1.2) + .012
    k.boot = False
    k.badge = (.66, None)
    k.mudflaps()
    k.c.side([(-1.38, .87), (-1.34, .85), (-.02, .85), (.02, .87), (.02, 1.4), (-.02, 1.42), (-1.34, 1.42), (-1.38, 1.4)], "blue", .006)
    both("DEEP PIPE", k.c.x(-.7, 1.26) + .012, 1.27, -.68, 1.3, "white", .2)
    both("PLUMBING", k.c.x(-.7, 1.08) + .012, 1.08, -.68, .9, "yellow", .12)
    both("WE LAY IT RIGHT.", k.c.x(-.7, .94) + .012, .94, -.68, 1.1, "white", .07)
    # rury i drabina na dachu
    for z in (-1.2, -.5, .2):
        rbox((0, 1.57, z), (1.16, .03, .04), "trim", 0)
    for i, xx in enumerate((.44, .34, .24)):
        cyl((xx, 1.63, -.5), .045, 1.9, "z", ("chrome", "rust", "chrome")[i], 10)
    for xx in (-.12, -.44):
        rbox((xx, 1.61, -.5), (.035, .05, 1.8), "yellow", 0)
    for i in range(7):
        rbox((-.28, 1.61, -1.25 + i * .25), (.3, .025, .03), "yellow", 0)
    for s in (1, -1):
        rbox((s * .07, .92, -1.51), (.03, .12, .03), "trim", .008, seg=1)
        for y in (.5, .95, 1.4):
            rbox((s * .67, y, -1.49), (.04, .06, .05), "trim", .01, seg=1)
    text("CALL US WHEN IT LEAKS", (0, .62, -1.53), .9, "white", "-z")
    return k


def _cab(k, paint, top=1.34, z0=.42, z1=1.5, w=.7):
    """Kabina ciężarówki (nos nad kołem), wspólna dla ciężkich aut."""
    k.cabin([(z0, .8), (z0 + .02, top), (z1 - .32, top + .02), (z1 - .06, .82)], w - .03, .82, tum=.1, r=.07, h=.03,
            slot=paint, end_r=.04)
    k.side_windows([(z0 + .12, z1 - .16)], m=.07)
    k.screens(rear=False, mid=z0 + .3)
    k.mirrors(z1 - .2, big=True)


def ciezarowka():
    """Kontener: firma od karniszy."""
    k = Car((-.95, 1.0), .32, .24, rims="steel")
    k.body([(-1.68, .52), (.36, .52), (.42, .82), (1.44, .82), (1.62, .74)], [(-1.68, .6), (.36, .6), (.42, .71), (1.62, .67)],
           y0=.24, waist=.5, r=.05, h=.02, end_r=.05, tuck=.05, tum=.03)
    _cab(k, "paint", z1=1.6)
    rbox((0, 1.08, -.68), (1.46, 1.12, 2.04), "white", .03)
    for z in (-1.69, .33):
        for s in (1, -1):
            rbox((s * .72, 1.08, z), (.05, 1.14, .05), "chrome", .01, seg=1)
    for i in range(8):
        rbox((0, .62 + i * .13, -1.705), (1.3, .015, .015), "grey", 0)
    rbox((0, .56, -1.71), (.24, .04, .03), "chrome", 0)
    rbox((0, 1.42, .72), (1.1, .2, .5), "paint", .08, (0, 0, 0), taper=(.9, .5))
    for s in (1, -1):
        rbox((s * .733, .6, -.68), (.006, .12, 1.96), "paint", 0)
        rbox((s * .733, 1.58, -.68), (.006, .06, 1.96), "paint", 0)
        rbox((s * .6, .4, -1.7), (.16, .09, .03), "tail", .01)
        cyl((s * .58, .38, .05), .12, .55, "z", "chrome", 14)
    both("HUNG & SONS", .74, 1.3, -.68, 1.75, "red", .28)
    both("CURTAIN RAILS", .74, 1.03, -.68, 1.4, "black", .14)
    both("WELL HUNG SINCE 1969", .74, .82, -.68, 1.6, "red", .1)
    k.boot = False
    k.mudflaps()
    k.markers(1.12)
    rbox((0, 1.25, -1.708), (1.24, .2, .012), "white", 0)
    text("HOW'S MY HANGING?", (0, 1.25, -1.716), 1.15, "red", "-z")
    k.bumpers(.42, "trim", .03, r=False)
    k.front(rect(.42, .5, .64, .68), "head", .014, True)
    k.front(rect(.65, .5, .78, .68), "amber", .014, True)
    k.grille(.36, .48, .74, 4)
    k.seams([.5, 1.3], y0=.42)
    k.plates(.34, .4, "BR4CKET")
    rbox((0, .34, -1.72), (1.3, .05, .1), "trim", .012)
    for s in (1, -1):
        rbox((s * .5, .32, -1.74), (.26, .06, .02), "red", 0)
        rbox((s * .42, .32, -1.742), (.06, .06, .02), "white", 0)
        rbox((s * .62, .33, .62), (.16, .03, .3), "chrome", .008, seg=1)
        for z in (-1.6, .24):
            rbox((s * .7, 1.645, z), (.05, .03, .08), "amber", .01, seg=1)
    return k


def foodtruck():
    """Hot dogi: wielka parówka na dachu."""
    k = Car((-.9, .98), .29, rims="hubcap")
    k.body([(-1.55, .82), (1.2, .82), (1.42, .76), (1.52, .66)], [(-1.55, .71), (1.1, .71), (1.52, .66)], y0=.18,
           waist=.55, r=.05, h=.04, tuck=.05, tum=0, end_r=.06)
    k.cabin([(-1.54, .8), (-1.5, 1.5), (1.08, 1.52), (1.22, 1.46), (1.38, .8)], .7, .82, tum=.03, r=.09, h=.04, end_r=.05)
    k.side_windows([(.72, 1.3)], m=.09)
    k.screens(rear=False, mid=.6, top=1.3)
    k.b.side(rect(-1.5, .5, 1.45, .62), "white", .008)
    k.b.side(rect(-1.5, .62, 1.45, .645), "chrome", .012, True, .4)
    k.bumpers(.36, "chrome", .028)
    # okno sprzedaży + markiza w pasy (obie strony)
    k.boot = False
    k.c.side(rect(-1.15, .92, .35, 1.32), "interior", .006)
    k.c.side(rect(-.1, 1.0, .28, 1.29), "black", .009)                      # tablica z menu
    for i, w2 in enumerate((.3, .22, .27, .18)):
        k.c.side(rect(.25 - w2, 1.05 + i * .055, .25, 1.065 + i * .055), "white", .011)
    k.c.side([(-.72, .92), (-.38, .92), (-.4, 1.06), (-.5, 1.1), (-.6, 1.1), (-.7, 1.06)], "white", .009)   # kucharz
    k.c.side(circle(-.55, 1.16, .07, 14), "sausage", .01)
    k.c.side([(-.62, 1.2), (-.48, 1.2), (-.46, 1.3), (-.64, 1.3)], "white", .012)
    for e in (-.575, -.53):
        k.c.side(circle(e, 1.165, .009, 6), "black", .012)
    k.c.side(rect(-.585, 1.13, -.52, 1.142), "black", .012)
    for s in (1, -1):
        rbox((s * .73, .9, -.4), (.12, .03, 1.56), "chrome", .008, seg=1)
        for i in range(10):
            rbox((s * .755, 1.375, -1.105 + i * .157), (.17, .02, .155), ("red", "white")[i % 2], 0, (0, 0, -24 * s))
        for i, sl in enumerate(("red", "mustard", "green")):
            cyl((s * .725, .97, -.95 + i * .09), .025, .11, "y", sl, 8, .012)
    both("BIG FRANK'S", .725, .72, -.35, 1.6, "white", .15)
    both("12 INCHES OF JOY", .73, .56, .03, .92, "red", .085)
    text("HONK IF YOU'RE HUNGRY", (0, 1.2, -1.545), 1.1, "white", "-z")
    text("SWALLOW RESPONSIBLY", (0, 1.05, -1.555), .95, "yellow", "-z")
    k.round_lamp(.5, .58, .08, 1.52)
    k.grille(.32, .46, .68, 5)
    k.rear(rect(.55, .5, .8, .76), "tail", .014, True)
    k.mirrors(1.12, big=True)
    k.plates(.28, .42, "W1ENER")
    # parówka
    def tube(r, y, x0, slot, length, bend=.1, n=9):
        for i in range(n):
            a = -length / 2 + length * (i + .5) / n
            v = cyl((0, 0, 0), r, length / n * 1.04, "z", slot, 12, smooth=60)
            move(v, (x0, y + bend * (2 * a / length) ** 2, a - .15), (-math.degrees(math.atan(bend * 8 * a / length ** 2)), 0, 0))
        for e in (1, -1):
            o = lathe([(-r * .98, r * .1), (-r * .75, r * .66), (-r * .4, r * .92), (0, r)], slot, 12, 60)
            o.data.transform(Matrix.Rotation(e * math.pi / 2, 4, "Z"))
            move(o, (x0, y + bend, e * length / 2 - .15))
    tube(.17, 1.68, .17, "bun", 1.6, .02, 3)
    tube(.17, 1.68, -.17, "bun", 1.6, .02, 3)
    tube(.125, 1.83, 0, "sausage", 1.95, .1)
    for i in range(12):
        z = -.95 + i * .145
        rbox((0, 1.965 + .1 * ((z + .15) / .975) ** 2, z), (.03, .03, .19), "yellow", .01, (0, 50 if i % 2 else -50, 0), seg=1)
    for z in (-1.0, .7):
        rbox((0, 1.53, z), (.6, .04, .08), "trim", .01, seg=1)
    cyl((-.45, 1.6, .75), .05, .2, "y", "chrome", 10)      # komin grilla
    cyl((-.45, 1.72, .75), .08, .03, "y", "chrome", 10, .02)
    k.markers(1.02, (-.3, 0, .3))
    return k


# --- Stałe kolory: taxi i służby ------------------------------------------------------------------

def taxi():
    k = sedan("yellow", "yellow", "L05T")
    for s in (1, -1):                                   # szachownica
        for i in range(16):
            for j in range(2):
                if (i + j) % 2:
                    z = -.5 + i * .06
                    y = .6 + j * .05
                    rbox((s * (k.b.x(z, y + .025) + .003), y, z), (.008, .05, .06), "black", 0)
    rbox((0, 1.27, -.2), (.5, .14, .16), "white", .025, taper=(.85, .7))
    rbox((0, 1.205, -.2), (.56, .03, .2), "black", 0)
    text("TAXI", (0, 1.27, -.112), .3, "black", "+z")
    text("TAXI", (0, 1.27, -.288), .3, "black", "-z")
    both("SCENIC ROUTE CABS", .7, .5, -.02, .86, "black", .06)
    text("LONELY? RIDE IN THE FRONT.", (0, .36, -1.412), .78, "black", "-z")
    return k


def policja():
    k = Car((-.86, .88), .3, .23, rims="steel")
    k.body([(-1.44, .74), (-1.34, .82), (-.8, .84), (.5, .82), (1.26, .73), (1.42, .62)],
           [(-1.44, .64), (-.9, .71), (.9, .71), (1.42, .62)], slot="black", y0=.18)
    k.cabin([(-1.06, .82), (-.66, 1.2), (.06, 1.23), (.64, .81)], .66, .82, slot="white")
    k.side_windows([(-.98, -.33), (-.27, .58)])
    k.screens()
    k.b.side([(-.62, .2), (.5, .2), (.5, .9), (-.62, .9)], "white", .004)
    k.bumpers(.37, "black", .022)
    k.sills("trim", .25)
    k.front([(.34, .53), (.7, .56), (.7, .68), (.38, .65)], "head", .012, True)
    k.grille(.3, .48, .64, 3)
    k.rear(rect(.36, .58, .76, .73), "tail", .012, True)
    k.seams([-.6, -.3, .46])
    k.mirrors(.46, slot="black")
    for s in (1, -1):                                   # taran
        rbox((s * .24, .44, 1.49), (.05, .46, .05), "trim", .012)
        cyl((s * .62, .95, .5), .045, .1, "z", "chrome", 10)
        cyl((s * .62, .95, .555), .04, .012, "z", "lens", 10)
    for y in (.36, .62):
        cyl((0, y, 1.52), .022, 1.0, "x", "trim", 8)
    k.plates(.28, .47, "B4D C0P", f=False)
    x = k.b.x(0, .66) + .012
    k.side_text("POLICE", .0, .635, .6, "blue", .125)
    k.side_text("TO PROTECT AND SELF-SERVE", -.03, .5, .88, "black", .06)
    lightbar(1.235, -.25)
    text("911", (0, .72, -1.462), .2, "white", "-z")
    k.exhaust([-.42, .42])
    # pączek na desce... to znaczy na dachu
    o = lathe([(-.03, .035), (-.045, .06), (-.03, .09), (0, .1), (.03, .09), (.045, .06), (.03, .035)], "sausage", 14, 70, True)
    o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    move(o, (.2, 1.29, -.52))
    k.badge = (None, .8)
    cyl((-.3, 1.35, -.75), .006, .3, "y", "trim", 5)
    cyl((.42, .98, -1.1), .006, .4, "y", "trim", 5)
    text("DONUT DISTURB", (0, .33, -1.468), .5, "white", "-z")
    return k


def karetka():
    k = Car((-.96, .98), .3, .22, rims="steel")
    k.body([(-1.64, .62), (.3, .62), (.38, .82), (1.0, .8), (1.42, .7), (1.58, .56)], [(-1.64, .7), (1.1, .71), (1.58, .62)],
           y0=.2, waist=.5, slot="white", r=.05, h=.03, tuck=.05, tum=.03)
    k.cabin([(.18, .8), (.2, 1.3), (.62, 1.32), (1.14, .8)], .67, .82, tum=.14, slot="white", h=.03, end_r=.03)
    k.side_windows([(.34, 1.02)])
    k.screens(rear=False, mid=.45)
    rbox((0, 1.08, -.72), (1.46, 1.08, 1.86), "white", .05)
    k.bumpers(.38, "trim", .028)
    for s in (1, -1):
        rbox((s * .732, .78, -.72), (.008, .16, 1.78), "red", 0)
        rbox((s * .732, .66, -.72), (.008, .035, 1.78), "red", 0)
        rbox((s * .732, 1.32, -.1), (.01, .26, .4), "glass", .003, seg=1)
        for rot in (0, 60, 120):                        # gwiazda życia
            rbox((s * .734, 1.3, -1.35), (.008, .3, .08), "blue", 0, (rot, 0, 0))
        rbox((s * .36, 1.12, -1.652), (.44, .4, .01), "glass", .003, seg=1)
        rbox((s * .36, .7, -1.655), (.66, .12, .01), "red", 0)
        rbox((s * .62, .45, -1.66), (.16, .1, .03), "tail", .01)
        for z in (-1.55, .1):
            rbox((s * .6, 1.6, z), (.2, .07, .12), "beacon_red" if s > 0 else "beacon_blue", .02)
    k.boot = False
    k.mudflaps()
    rbox((0, .94, -1.655), (.012, .86, .01), "seam", 0)
    k.b.side(rect(.4, .56, 1.16, .68), "red", .006)
    both("AMBULANCE", .738, 1.05, -.72, 1.1, "red", .16)
    both("CASH OR ORGANS", .738, .78, -.72, 1.0, "white", .085)
    text("DON'T DIE - WE'RE STILL BILLING", (0, 1.42, -1.66), 1.15, "red", "-z")
    k.front([(.34, .5), (.7, .55), (.7, .69), (.4, .63)], "head", .014, True)
    k.grille(.3, .46, .62, 3)
    k.seams([.4, .96], y0=.3)
    k.mirrors(.94, big=True)
    lightbar(1.33, .5)
    k.plates(.3, .34, "H34RSE")
    rbox((0, .36, -1.7), (1.1, .035, .14), "chrome", .01, seg=1)
    for s in (1, -1):
        rbox((s * .06, .92, -1.665), (.025, .16, .03), "chrome", .008, seg=1)
        rbox((s * .735, 1.1, .12), (.02, .3, .025), "chrome", .006, seg=1)
        k.b.side(rect(.5, .3, .84, .36), "red", .006)
    for z in (-1.2, -.4):
        rbox((0, 1.64, z), (.3, .05, .2), "grey", .02)
    text("NO REFUNDS", (0, .56, -1.655), .6, "red", "-z")
    return k


def straz():
    k = Car((-.94, 1.02), .32, .24, rims="steel")
    k.body([(-1.7, .8), (.4, .8), (.5, .84), (1.56, .84), (1.68, .78)], [(-1.7, .71), (1.68, .7)], y0=.24, waist=.5,
           slot="red", r=.04, h=.02, end_r=.05, tuck=.04, tum=.02)
    _cab(k, "red", 1.4, .5, 1.68, .72)
    rbox((0, 1.1, -.64), (1.42, .66, 2.08), "red", .04)
    k.b.side(rect(-1.66, .56, 1.6, .64), "white", .008)
    for s in (1, -1):                                   # żaluzje schowków
        for z in (-1.3, -.64, .02):
            rbox((s * .705, 1.08, z), (.02, .5, .56), "chrome", .008, seg=1)
            for i in range(5):
                rbox((s * .718, .9 + i * .09, z), (.006, .012, .54), "grey", 0)
        cyl((s * .52, 1.49, .25), .05, .3, "z", "chrome", 10)
        rbox((s * .6, .62, -1.72), (.14, .2, .04), "tail", .012)
        rbox((s * .6, 1.38, -1.68), (.16, .1, .06), "beacon_red", .02)
    # drabina
    for x in (.24, -.24):
        rbox((x, 1.58, -.55), (.04, .07, 2.3), "chrome", 0)
    for i in range(11):
        rbox((0, 1.58, -1.6 + i * .21), (.46, .03, .035), "chrome", 0)
    cyl((0, 1.48, -1.3), .16, .12, "y", "grey", 14)
    for y in (1.0, 1.08, 1.16):                         # wąż
        o = lathe([(-.03, .1), (-.03, .2), (.03, .2), (.03, .1)], "cream", 16, ring=True)
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
        move(o, (0, 1.08, -1.7 - (y - 1.0) * .2))
    k.boot = False
    k.mudflaps()
    lightbar(1.42, 1.0, ("beacon_red", "beacon_red"), .9)
    both("FIRE DEPT", k.b.x(0, .72) + .012, .725, -.18, 1.0, "white", .11)
    both("GRAB OUR POLE", k.b.x(1, .72) + .012, .735, 1.1, .7, "yellow", .07)
    k.bumpers(.44, "chrome", .04)
    k.front(rect(.42, .52, .66, .7), "head", .014, True)
    k.grille(.36, .5, .76, 4)
    k.seams([.6, 1.4], y0=.42)
    k.plates(.34, .4, "H0T ST0F")
    for i in range(6):                                      # roleta z tyłu i odblaski
        rbox((0, .84 + i * .09, -1.685), (.9, .012, .012), "grey", 0)
    for i in range(8):
        rbox((-.42 + i * .12, .64, -1.712), (.07, .13, .012), ("yellow", "red")[i % 2], 0, (0, 0, 35))
    text("KEEP BACK - WE'RE HOT", (0, .52, -1.722), .9, "white", "-z")
    for s in (1, -1):
        rbox((s * .7, .97, .44), (.03, .3, .03), "chrome", .01, seg=1)
        rbox((s * .55, .33, -1.78), (.3, .03, .16), "grey", .008, seg=1)
    return k


def smieciarka():
    k = Car((-.86, 1.02), .32, .24, rims="steel")
    k.body([(-1.66, .56), (.36, .56), (.42, .82), (1.5, .82), (1.62, .76)], [(-1.66, .66), (.36, .66), (.42, .71), (1.62, .69)],
           y0=.24, waist=.5, slot="orange", r=.05, h=.02, end_r=.05, tuck=.05, tum=.03)
    _cab(k, "orange", 1.34, .46, 1.62)
    hop = Loft([(-1.72, 1.0), (-1.5, 1.5), (-1.1, 1.6), (.28, 1.6), (.34, 1.52)], [(-1.72, .72), (-1.5, .55), (.34, .55)], .72, .9, r=.08, tum=.04,
               tuck=.05, slot="green", end_r=.04)
    for z in (-1.05, -.7, -.35, 0):                     # żebra
        hop.side(rect(z - .025, .55, z + .025, 1.7), "green", .011, True, .4)
    hop.patch([(-.6, .74), (.6, .74), (.56, 1.2), (-.56, 1.2)], "z", -1.4, -3, "black", .01)
    hop.finish()
    for x, y, z, r in ((.3, .86, -1.66, .17), (-.05, .84, -1.7, .19), (-.38, .87, -1.64, .16), (.12, 1.04, -1.6, .15), (-.2, 1.05, -1.6, .15)):
        o = rbox((x, y, z), (r * 2, r * 1.7, r * 1.8), "trash", r * .7, (10 * x, 60 * x, 20 * x), seg=3)
        cyl((x, y + r * .9, z), .03, .07, "y", "trash", 6, .05)
    rbox((-.36, 1.12, -1.66), (.14, .16, .1), "sausage", .05)            # porzucony miś
    cyl((-.36, 1.24, -1.67), .06, .09, "z", "sausage", 10)
    for s in (1, -1):
        cyl((s * (-.36 + .36) - .36 + s * .05, 1.3, -1.67), .024, .04, "z", "sausage", 8)
        rbox((s * .6, .46, -1.68), (.16, .1, .04), "tail", .01)
        rbox((s * .55, 1.62, -1.3), (.1, .08, .1), "amber", .02)
        cyl((s * .66, 1.05, -1.62), .02, .5, "y", "yellow", 8)
        rbox((s * .55, .4, -1.72), (.3, .03, .14), "trim", 0)
        for i in range(5):
            rbox((s * .33 + (i - 2) * .11, .62, -1.735), (.07, .06, .01), ("yellow", "black")[i % 2], 0, (0, 0, 20))
    both("WASTED POTENTIAL", .738, 1.27, -.52, 1.6, "white", .15)
    both("YOUR TRASH, OUR CAREER", .738, 1.06, -.52, 1.5, "yellow", .085)
    k.bumpers(.42, "trim", .03, r=False)
    k.front(rect(.42, .52, .66, .68), "head", .014, True)
    k.grille(.36, .5, .74, 4, "trim")
    k.seams([.56, 1.36], y0=.42)
    rbox((0, 1.42, .9), (.5, .08, .12), "amber", .02)
    k.plates(.34, .5, "ST1NKY")
    k.boot = False
    k.mudflaps()
    k.markers(1.1, (-.5, .5))
    for s in (1, -1):
            rbox((s * .68, .98, .4), (.04, .5, .04), "chrome", .012, seg=1)
    text("SMELLS LIKE A PENSION", (0, 1.36, -1.655), .9, "yellow", "-z")
    return k


FLEET = {
    "sedan": sedan, "kombi": kombi, "hatchback": hatchback, "garbus": garbus, "suv": suv, "terenowka": terenowka,
    "coupe": coupe, "supersport": supersport, "muscle": muscle, "pickup": pickup, "minivan": minivan,
    "kabriolet": kabriolet, "gruz": gruz, "dostawczak": dostawczak, "ciezarowka": ciezarowka, "foodtruck": foodtruck,
    "taxi": taxi, "policja": policja, "karetka": karetka, "straz": straz, "smieciarka": smieciarka,
}
