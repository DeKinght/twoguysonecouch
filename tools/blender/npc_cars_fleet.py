# Projekty aut NPC (dołączane przez npc_cars.py - korzysta z jego funkcji).
# Każda funkcja zwraca Car; słownik FLEET na dole: nazwa pliku -> funkcja.
# Auta cywilne mają nadwozie w slocie "paint" (losowy lakier), służby i taxi - w stałych kolorach.


def sedan(paint="paint", mirror="paint", plate="N0 M0N3Y"):
    """Trójbryłowy sedan klasy średniej - baza taksówki i radiowozu."""
    k = Car((-.83, .87), .285, rims="multi")
    k.body([(-1.40, .74), (-1.30, .80), (-.90, .825), (.50, .80), (1.12, .725), (1.32, .655), (1.40, .60)],
           [(-1.40, .60), (-1.10, .665), (-.60, .685), (.60, .685), (1.10, .665), (1.40, .585)], slot=paint, y0=.165, waist=.50,
           crease=.665, flare=.042, r=.075, end_r=.075, bow=(.075, .125),
           nose=[(.17, .0), (.24, .030), (.34, .034), (.395, .030), (.425, .004), (.56, .0), (.60, .012)],
           stern=[(.17, .0), (.25, .026), (.36, .030), (.405, .026), (.435, .004), (.66, .0), (.74, .016), (.78, .012)])
    k.cabin([(-1.00, .805), (-.56, 1.150), (-.34, 1.195), (-.10, 1.205), (.12, 1.180), (.70, .785)], [(-1.0, .60), (-.5, .635), (.3, .635), (.70, .615)], .80,
            slot=paint, tum=.30, r=.085, h=.05)
    k.side_windows([(-.86, -.30), (-.235, .56)], lo=.030, m=.058)
    k.screens(m=.070, lo=.028)
    # przód: grill we wnęce, wlot w zderzaku z siatką, halogeny
    k.recess(rounded([(-.27, .455), (.27, .455), (.30, .575), (-.30, .575)], .025), .05, "black", "chrome", .0095)
    k.bars(-.275, .275, (.478, .503, .528, .553), "chrome", .010, .016)
    k.front(circle(0, .516, .044, 20), "chrome", .010, True, .2, False)
    k.front([(-.024, .502), (0, .542), (.024, .502), (0, .514)], "black", .014, False, .2, False)
    k.headlamp(rounded([(.335, .470), (.68, .505), (.70, .605), (.40, .580)], [.02, .03, .03, .035]))
    k.recess(rounded([(-.36, .205), (.36, .205), (.31, .300), (-.31, .300)], .03), .05, "black", None)
    k.bars(-.335, .335, (.232, .272), "trim", .010, .014)
    k.recess(rounded([(.425, .215), (.555, .225), (.555, .300), (.405, .300)], .025), .035, "black", None, mirror=True)
    k.fog(.487, .258, .031, -.032)
    k.front(rect(-1, .05, 1, .178), "trim", .010, True, .30, False)
    k.b.patch(rect(-1, .398, 1, .404), "z", k.b.z1 - .30, 3, "seam", .0025)
    # tył: lampy zachodzące na klapę, wnęka na tablicę, listwa
    k.taillamp([(.355, .580), (.80, .580), (.80, .700), (.395, .700)])
    k.recess(rounded([(-.20, .440), (.20, .440), (.20, .540), (-.20, .540)], .018), .022, "trim", None, sgn=-1)
    k.rear(rounded(rect(-.215, .553, .215, .580), .010), "chrome", .012, True, .2, False)
    k.b.patch(rect(-1, .412, 1, .418), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.rear(rect(-1, .05, 1, .195), "trim", .010, True, .30, False)
    for s in (1, -1):
        k.rear(rounded([(s * .42, .285), (s * .58, .285), (s * .58, .315), (s * .42, .315)][::s], .010), "tail", .006, True, .2, False)
    k.boot_lid(.496, .425, (.573, .707), -1.05)
    k.doors([(-.265, .505), (-.880, -.265)], y0=.262, lean=-.012)
    k.hood_lines(.70, 1.27, .50, .44, y=.614)
    k.sill_strip(-.90, .52)
    k.sills("trim", .215, .010)
    k.wing_mirrors(.475, slot=mirror)
    k.plates(.352, .490, plate, rear_z=.012)
    k.exhaust([-.40], .195, .034)
    if paint == "paint":
        k.sunroof(-.36, -.04)
        k.fin(-.50)
    k.boot, k.badge = False, None
    return k


def kombi():
    """Kanciaste kombi z drewnianymi bokami, dorożka rodzinnych wakacji."""
    k = Car((-.85, .89), .285, rims="steel")
    k.body([(-1.45, .78), (-1.38, .82), (.50, .80), (1.18, .735), (1.34, .690), (1.42, .64)],
           [(-1.45, .63), (-1.15, .675), (-.60, .69), (.60, .69), (1.12, .675), (1.42, .605)], y0=.17, waist=.50,
           crease=.720, flare=.036, r=.060, end_r=.055, bow=(.050, .080), form=.9,
           nose=[(.17, .0), (.43, .0), (.455, .004), (.62, .004), (.66, .014)],
           stern=[(.17, .0), (.44, .0), (.80, .0)])
    k.cabin([(-1.44, .80), (-1.40, .92), (-1.24, 1.165), (-1.12, 1.200), (-.10, 1.215), (.14, 1.190), (.70, .785)],
            [(-1.44, .615), (-1.0, .64), (.3, .64), (.70, .62)], .80, tum=.24, r=.080, h=.045, bow=(.030, .085))
    k.side_windows([(-1.285, -.86), (-.80, -.28), (-.22, .56)], lo=.030, m=.055)
    k.screens(m=.068, lo=.028)
    # drewniany pas z ramką z listew
    zone = [(-1.235, .500), (.480, .500), (.480, .690), (-1.235, .690)]
    k.b.side(zone, "wood", .0045)
    k.b.side(grown(zone, .014), "cream", .011, True, .4, hole=grown(zone, -.010))
    for z in (-.265, .10):
        k.b.side(rect(z - .010, .50, z + .010, .69), "cream", .010, True, .4)
    # chromowane zderzaki z gumą i kłami
    for f, z in ((k.front, 1), (k.rear, -1)):
        f(rounded(rect(-1, .285, 1, .405), .0), "chrome", .036, True, .22, False)
        f(rect(-1, .325, 1, .365), "trim", .043, True, .22, False)
        f(rect(-1, .05, 1, .235), "trim", .006, True, .28, False)
        for s in (1, -1):
            f(rounded(rect(min(s * .27, s * .32), .262, max(s * .27, s * .32), .428), .012), "trim", .060, True, .2, False)
    # szeroki grill z dwiema parami kwadratowych lamp
    k.recess(rounded([(-.36, .470), (.36, .470), (.36, .612), (-.36, .612)], .014), .045, "black", "chrome", .0095)
    k.bars(-.345, .345, (.505, .541, .577), "chrome", .009, .014)
    k.slats([-.24, -.12, .12, .24], .475, .607, "chrome", .010, .012)
    k.front(rounded(rect(-.055, .512, .055, .570), .010), "chrome", .012, True, .2, False)
    k.front(rounded(rect(-.044, .523, .044, .559), .006), "red", .016, True, .2, False)
    k.headlamp(rounded(rect(.385, .470, .735, .612), .012))
    # tył: pionowe lampy, klapa z klamką i wnęką na tablicę
    k.taillamp([(.525, .470), (.82, .470), (.82, .770), (.525, .770)])
    k.recess(rounded(rect(-.21, .500, .21, .605), .016), .020, "trim", None, sgn=-1)
    k.rear(rounded(rect(-.12, .640, .12, .668), .010), "chrome", .014, True, .2, False)
    k.boot_lid(.500, .440, None, None)
    k.rear(rect(-.500, .437, .500, .445), "seam", .0028, mirror=False)
    k.doors([(-.265, .500), (-.860, -.265)], y0=.262, r=.035, slot="chrome", cup="trim", hy=.062)
    k.hood_lines(.70, 1.33, .52, .50, y=.62)
    k.sill_strip(-1.33, .52)
    k.sills("trim", .215, .010)
    k.wing_mirrors(.475, slot="trim")
    k.plates(.345, .553, "HELP ME", rear_z=.010)
    k.exhaust([.42], .150, .032, notch=False)
    # bagażnik dachowy: relingi, poprzeczki, walizki spięte pasami
    for s in (1, -1):
        pts = [(s * .47, 1.190, -1.10), (s * .47, 1.262, -1.04), (s * .47, 1.268, -.55), (s * .47, 1.262, -.06), (s * .47, 1.190, .0)]
        sweep(pts, .013, "chrome", 8)
        sweep([(s * .47, 1.20, -.55), (s * .47, 1.268, -.55)], .012, "chrome", 6)
    for z in (-.92, -.55, -.18):
        rbox((0, 1.272, z), (.98, .016, .040), "chrome", .006, seg=1)
    def suitcase(c, size, slot, rot):
        x, y, z = c
        w, h, d = size
        parts = [rbox((0, 0, 0), size, slot, .030, seg=3), rbox((0, 0, 0), (w + .006, .012, d + .006), "trim", .004, seg=1)]
        for a in (-.28, .28):
            parts.append(rbox((a * w, 0, 0), (.035, h + .010, d + .010), "wood", .008, seg=1))
        for a in (-1, 1):
            for b in (-1, 1):
                parts.append(rbox((a * (w / 2 - .022), 0, b * (d / 2 - .022)), (.050, h + .006, .050), "trim", .014, seg=1))
        parts.append(tube([(-.05, 0, d / 2), (-.05, 0, d / 2 + .030), (.05, 0, d / 2 + .030), (.05, 0, d / 2)], .007, "trim", 6))
        for o in parts:
            move(o, (x, y, z), rot)
    suitcase((.16, 1.362, -.62), (.46, .155, .60), "interior", (0, 4, 0))
    suitcase((-.27, 1.345, -.46), (.30, .125, .50), "red", (0, -5, 0))
    suitcase((.13, 1.492, -.60), (.32, .095, .42), "blue", (0, 13, 0))
    for z in (-.80, -.42):
        sweep([(.47, 1.275, z), (.412, 1.446, z), (.330, 1.549, z), (-.070, 1.549, z), (-.110, 1.420, z), (-.436, 1.414, z), (-.47, 1.275, z)], .006, "yellow", 5)
    k.boot, k.badge = False, None
    k.rear_wiper()
    k.mudflaps()
    for i in range(3):                                      # dzieciaki przyklejone do szyby
        x = -.32 + i * .3
        k.c.patch(circle(x, .96 + .03 * (i % 2), .055, 14), "z", 0, -3, "bun", .001)
        for e in (-.02, .02):
            k.c.patch(circle(x + e, .975 + .03 * (i % 2), .010, 8), "z", 0, -3, "black", .004)
        k.c.patch(circle(x, .945 + .03 * (i % 2), .013, 8), "z", 0, -3, "red", .004)
    k.end_text("MY OTHER RIDE IS A DIVORCE", 0, .466, .60, "cream", .05)
    return k


def hatchback():
    """Mały hot-hatch po tuningu za ostatnie pieniądze."""
    k = Car((-.72, .77), .280, rims="five")
    k.body([(-1.17, .78), (-1.10, .82), (.42, .795), (.98, .715), (1.16, .645), (1.23, .585)],
           [(-1.17, .605), (-.95, .660), (-.55, .675), (.60, .675), (1.0, .650), (1.23, .565)], y0=.150, waist=.48,
           crease=.655, flare=.052, r=.075, end_r=.075, bow=(.070, .125), dome=.020,
           nose=[(.15, .012), (.20, .036), (.33, .036), (.385, .028), (.420, .004), (.54, .0), (.585, .012)],
           stern=[(.15, .0), (.22, .030), (.35, .034), (.405, .028), (.440, .004), (.80, .0)])
    k.cabin([(-1.13, .80), (-1.06, .98), (-.90, 1.155), (-.76, 1.200), (-.08, 1.215), (.12, 1.190), (.64, .78)],
            [(-1.13, .595), (-.7, .625), (.25, .63), (.64, .605)], .795, tum=.28, r=.085, h=.05)
    k.side_windows([(-.86, -.375), (-.305, .52)], lo=.032, m=.058)
    k.screens(m=.068, lo=.028)
    # ostry przód: wąski grill z czerwoną listwą, wielki wlot z siatką i boczne kieszenie z halogenami
    k.recess(rounded([(-.30, .470), (.30, .470), (.325, .545), (-.325, .545)], .018), .045, "black", None)
    k.bars(-.31, .31, (.496, .521), "trim", .009, .014)
    k.bars(-.312, .312, (.4655,), "red", .012, -.004, .010)
    k.front(rounded([(-.050, .486), (.050, .486), (.050, .532), (-.050, .532)], .008), "chrome", .012, True, .2, False)
    k.headlamp(rounded([(.350, .470), (.70, .515), (.70, .635), (.415, .585)], [.016, .03, .03, .03]))
    k.recess(rounded([(-.34, .185), (.34, .185), (.27, .345), (-.27, .345)], .03), .055, "black", None)
    for y in (.215, .255, .295):
        k.bars(-.31, .31, (y,), "trim", .008, .016)
    k.slats([-.24, -.16, -.08, 0, .08, .16, .24], .195, .335, "trim", .008, .016)
    k.recess(rounded([(.395, .190), (.545, .205), (.545, .300), (.360, .320)], .022), .040, "black", None, mirror=True)
    k.fog(.468, .252, .034, -.034)
    k.front(rect(-1, .05, 1, .166), "red", .016, True, .34, False)
    k.b.patch(rect(-1, .392, 1, .398), "z", k.b.z1 - .32, 3, "seam", .0025)
    # tył: pionowe lampy przy szybie, dyfuzor z dwiema rurami
    k.taillamp([(.470, .515), (.80, .495), (.80, .735), (.540, .735)])
    k.recess(rounded(rect(-.20, .470, .20, .570), .018), .022, "trim", None, sgn=-1)
    k.rear(rounded(rect(-.050, .660, .050, .706), .010), "chrome", .012, True, .2, False)
    k.rear(rect(.375, .05, 1, .168), "red", .012, True, .34)
    k.recess(rounded([(-.36, .10), (.36, .10), (.31, .285), (-.31, .285)], .02), .045, "black", None, sgn=-1)
    for x in (-.20, -.10, 0, .10, .20):
        rbox((x, .205, k.b.z0 - .006), (.014, .130, .070), "trim", .004, seg=1)
    k.b.patch(rect(-1, .414, 1, .420), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.boot_lid(.455, .425, None, None)
    k.doors([(-.340, .480)], y0=.255, r=.055, lean=-.015)
    k.hood_lines(.66, 1.12, .48, .42, y=.625)
    for s in (1, -1):                                       # wloty na masce
        c = [(s * .15, .84), (s * .29, .82), (s * .27, .95), (s * .17, .96)]
        k.b.pocket(rounded(c[::s], .012), "y", .55, 2, .018, "black", "trim")
    k.sills("red", .200, .020)
    k.wing_mirrors(.445, slot="black")
    k.plates(.380, .520, "2 SMOL", rear_z=.012)
    k.exhaust([-.262, .262], .205, .040, out=.010, notch=False)
    # wielki spojler dachowy na wspornikach
    y = k.c.y1(-.86) + .012
    slab([(-.60, y + .020, -.84), (.60, y + .020, -.84), (.56, y + .052, -1.12), (-.56, y + .052, -1.12)], (.030, .030, .016, .016), "paint")
    for s in (1, -1):
        rbox((s * .575, y + .030, -.99), (.018, .085, .290), "black", .007, (-6, 0, 0), seg=1)
    rbox((0, y + .035, -1.124), (.26, .012, .010), "tail", .003, seg=1)
    k.boot, k.badge = False, None
    k.flap = -.98
    k.rear_wiper()
    k.fin(-.55, "black")
    k.sunroof(-.46, -.10)
    rbox((.36, .275, k.b.z0 - .038), (.045, .085, .010), "red", .004, seg=1)   # ucho holownicze
    k.b.side([(-.32, .335), (.46, .335), (.44, .352), (-.32, .352)], "red", .004)
    k.side_text("0-60 EVENTUALLY", .06, .400, .66, "white", .055)
    return k


def garbus():
    """Pękaty staruszek z osobnymi błotnikami i kluczem do nakręcania."""
    k = Car((-.76, .80), .295, rims="hubcap", x=.585)
    k.lips, k.marker, k.flap, k.arch_depth = False, None, 0, .02
    k.body([(-1.20, .42), (-1.13, .56), (-.99, .68), (-.74, .775), (.46, .785), (.78, .740), (1.00, .640), (1.13, .490), (1.18, .39)],
           [(-1.20, .30), (-1.02, .42), (-.70, .525), (0, .565), (.50, .550), (.88, .430), (1.18, .29)], y0=.20, waist=.55, h=.07, r=.13,
           crown=.045, form=0, flare=0, dome=0, bow=(.05, .07), barrel=.012, step=.10)
    k.cabin([(-1.03, .66), (-.82, .93), (-.54, 1.13), (-.20, 1.225), (.08, 1.215), (.33, 1.12), (.55, .80)],
            [(-1.03, .42), (-.55, .535), (.2, .545), (.55, .50)], .775, tum=.27, r=.15, h=.08, crown=.05, bow=(.05, .06), barrel=.030, step=.10)
    k.side_windows([(-.70, -.285), (-.225, .425)], lo=.040, m=.080, r=.045)
    k.screens(m=.085, lo=.045, top=1.120, r=.055)
    # cztery pękate błotniki i progi-stopnie między nimi
    for s in (1, -1):
        pontoon(s, k.wz[1], .3, k.r + .030, lambda t: .475 - .10 * t + .035 * math.sin(math.pi * min(1, t * 1.25)), .19, .745, "paint", .86, taper=lambda t: .10 * max(0, .16 - t) / .16 + .05 * max(0, t - .8) / .2)
        pontoon(s, k.wz[0], .3, k.r + .030, lambda t: .385 + .085 * t + .040 * math.sin(math.pi * t), .30, .745, "paint", .86, taper=lambda t: .05 * max(0, .2 - t) / .2 + .10 * max(0, t - .84) / .16)
        rbox((s * .625, .225, .02), (.215, .050, .92), "trim", .020)
        rbox((s * .728, .225, .02), (.014, .026, .92), "chrome", .006, seg=1)
        for i in range(4):
            rbox((s * (.570 + i * .036), .2515, .02), (.012, .006, .84), "black", 0)
    # oczy: reflektory w błotnikach, łezki kierunkowskazów, tylne lampy
    for s in (1, -1):
        cyl((s * .545, .585, 1.135), .108, .17, "z", "paint", 22, .118)
        o = lathe([(0, .098), (.030, .122), (.046, .116), (.040, .096), (.010, .080)], "chrome", 24, 45, True)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * .545, .585, 1.205))
        cyl((s * .545, .585, 1.214), .098, .004, "z", "head", 22)
        dome((s * .545, .585, 1.216), .094, .036, 1, "lens", 22, 5)
        rbox((s * .545, .722, 1.045), (.075, .045, .130), "chrome", .020, (12, 0, 0), seg=3)
        dome((s * .545, .717, 1.105), .024, .020, 1, "amber", 12, 3)
        for y, sl, h in ((.605, "amber", .046), (.545, "hot", .075)):
            rbox((s * .560, y, -1.176), (.092, h, .050), sl, .022, (-14, 0, 0), seg=3)
        rbox((s * .560, .572, -1.160), (.116, .152, .046), "chrome", .030, (-14, 0, 0), seg=3)
    # zderzaki: chromowana listwa z łukiem i rurkami
    for sg, z, back in ((1, 1.350, .100), (-1, -1.300, .110)):
        path = [(x, .300, sg * (abs(z) - back * abs(x / .70) ** 3)) for x in [-.70 + 1.40 * i / 16 for i in range(17)]]
        pts = [(x, y, zz, .9 * (x / .70) ** 3, sg * (1 - .6 * abs(x / .70) ** 3)) for x, y, zz in path]
        strip(pts, .062, .026, "chrome", .4)
        for x in (.24, -.24):
            sweep([(x, .255, sg * (abs(z) + .010)), (x, .30, sg * (abs(z) + .046)), (x, .385, sg * (abs(z) + .040)), (x, .430, sg * (abs(z) - .010))], .019, "chrome", 8)
        sweep([(-.24, .395, sg * (abs(z) + .036)), (.24, .395, sg * (abs(z) + .036))], .014, "chrome", 8)
        for x in (.36, -.36):
            rbox((x, .29, sg * (abs(z) - .16)), (.05, .04, .30), "trim", .01, seg=1)
    # maska: listwa, znaczek, klamka; kreska pod szybami
    k.b.patch(rect(-.011, .58, .011, 1.05), "y", .5, 2, "chrome", .012, True)
    k.b.side(rect(-.62, .702, .52, .716), "chrome", .010, True, .2)
    k.front(circle(0, .585, .050, 20), "chrome", .012, True, .4, False)
    k.front([(-.028, .570), (0, .616), (.028, .570), (0, .583)], "black", .016, False, .4, False)
    k.b.patch(rounded([(-.36, .575), (.36, .575), (.23, 1.6), (-.23, 1.6)], .10, 5), "y", .5, 2, "seam", .0028,
              hole=rounded([(-.352, .583), (.352, .583), (.222, 1.7), (-.222, 1.7)], .095, 5))
    k.doors([(-.245, .440)], y0=.285, r=.10, slot="chrome", cup="paint_dark", hy=.105)
    # tył: klapa silnika z żaluzjami, daszek i światło tablicy
    k.b.patch(rounded([(-.29, .30), (.29, .30), (.24, .735), (-.24, .735)], .08, 4), "z", -.8, -3, "seam", .0028,
              hole=rounded([(-.282, .308), (.282, .308), (.232, .727), (-.232, .727)], .075, 4))
    for i in range(2):
        for x in range(-4, 5):
            k.b.patch(rounded(rect(x * .042 - .013, .600 + i * .062, x * .042 + .013, .650 + i * .062), .010), "z", -.7, -3, "black", .004)
    z = k.surf(0, .455, -1)[0]
    rbox((0, .528, z - .030), (.16, .034, .075), "chrome", .014, (14, 0, 0))
    k.plates(.300, .455, "BUG OFF", f=False)
    k.wing_mirrors(.395, .865, "chrome")
    k.exhaust([-.13, .13], .235, .026, notch=False, out=.10)
    # klucz do nakręcania
    zz = k.surf(0, .690, -1)[0]
    cyl((0, .690, zz - .07), .020, .20, "z", "chrome", 12)
    cyl((0, .690, zz + .004), .038, .022, "z", "chrome", 14)
    for s in (1, -1):
        o = lathe([(-.018, .052), (-.024, .075), (-.018, .098), (0, .106), (.018, .098), (.024, .075), (.018, .052), (0, .046)], "chrome", 18, 60, True)
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
        move(o, (s * .090, .690, zz - .185))
    # stokrotka na masce
    for i in range(7):
        a = math.tau * i / 7
        x, zc = .24 + .052 * math.cos(a), .72 + .052 * math.sin(a)
        dome((0, 0, 0), .028, .014, 1, "white", 10, 3).data.transform(Matrix.Translation(to_bl((x, k.b.y1(zc) + .030, zc))) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    dome((0, 0, 0), .030, .024, 1, "yellow", 12, 3).data.transform(Matrix.Translation(to_bl((.24, k.b.y1(.72) + .030, .72))) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    # deska surfingowa na bagażniku
    for z in (-.46, .06):
        sweep([(-.47, 1.150, z), (-.45, 1.290, z), (.45, 1.290, z), (.47, 1.150, z)], .013, "chrome", 8)
    o = lathe([(-.92, .010), (-.88, .055), (-.72, .130), (-.40, .195), (0, .215), (.40, .185), (.72, .105), (.86, .050), (.92, .008)], "cream", 20, 60)
    o.data.transform(Matrix.Diagonal((1, 1, .13, 1)))
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
    for v in o.data.vertices:                              # nos i ogon podgięte
        v.co.z += .10 * abs(v.co.y / .92) ** 3
    move(o, (.04, 1.330, -.18))
    for x, w, sl in ((0, .030, "red"), (.052, .014, "blue"), (-.052, .014, "blue")):
        q = [(z, 1.330 + .13 * lerp_poly([(-.92, .01), (-.72, .130), (-.40, .195), (0, .215), (.40, .185), (.72, .105), (.92, .008)], z) + .10 * abs(z / .92) ** 3) for z in [-.62 + .155 * i for i in range(9)]]
        for (za, ya), (zb, yb) in zip(q, q[1:]):
            slab([(.04 + x - w / 2, ya + .004 - .3 * x * x, -.18 + za), (.04 + x + w / 2, ya + .004 - .3 * x * x, -.18 + za), (.04 + x + w / 2, yb + .004 - .3 * x * x, -.18 + zb), (.04 + x - w / 2, yb + .004 - .3 * x * x, -.18 + zb)], .010, sl, 0)
    for z in (-.46, .06):
        rbox((.04, 1.332, z), (.46, .068, .030), "trim", .012, seg=1)
    for x in (-.10, .10):
        slab([(.04 + x * .6 - .005, 1.368, -.79), (.04 + x * .6 + .005, 1.368, -.79), (.04 + x * .6 + .005, 1.380, -.90), (.04 + x * .6 - .005, 1.380, -.90)], (.02, .02, .13, .13), "red", .002)
    k.boot, k.badge = False, None
    return k


def suv():
    """Bulwarowy SUV: wielki grill, relingi, plastikowe nakładki, zero kilometrów w terenie."""
    k = Car((-.83, .86), .315, .22, rims="five")
    k.body([(-1.42, .90), (-1.34, .95), (.48, .93), (1.10, .880), (1.30, .825), (1.38, .765)],
           [(-1.42, .635), (-1.12, .695), (-.60, .715), (.60, .715), (1.10, .700), (1.38, .620)], y0=.235, waist=.60, crease=.800, flare=.044,
           r=.080, end_r=.075, bow=(.055, .105), dome=.022,
           nose=[(.235, .0), (.30, .030), (.40, .034), (.455, .028), (.490, .004), (.72, .0), (.765, .016)],
           stern=[(.235, .0), (.30, .030), (.44, .032), (.485, .026), (.515, .004), (.90, .0)])
    k.cabin([(-1.41, .93), (-1.35, 1.10), (-1.19, 1.30), (-1.05, 1.340), (-.05, 1.350), (.16, 1.325), (.70, .92)],
            [(-1.41, .625), (-1.0, .665), (.3, .665), (.70, .645)], .925, tum=.25, r=.090, h=.045, bow=(.045, .09))
    k.side_windows([(-1.22, -.86), (-.80, -.27), (-.21, .565)], lo=.032, m=.058)
    k.screens(m=.070, lo=.030)
    # plastikowe nakładki nadkoli i progi, listwa w drzwiach
    k.flares("trim", .052, .016)
    k.sills("trim", .345, .016)
    k.b.side(rounded([(-.40, .385), (.44, .385), (.44, .430), (-.40, .430)], .012), "trim", .018, True, .4)
    # przód
    k.recess(rounded([(-.24, .515), (.24, .515), (.315, .640), (.28, .760), (-.28, .760), (-.315, .640)], .020), .055, "black", "chrome", .015)
    k.bars(-.29, .29, (.565, .615, .665, .712), "chrome", .015, .016)
    k.front(circle(0, .640, .054, 22), "chrome", .012, True, .2, False)
    k.front([(-.030, .622), (0, .672), (.030, .622), (0, .637)], "black", .016, False, .2, False)
    k.headlamp(rounded([(.370, .650), (.71, .670), (.71, .765), (.360, .745)], [.014, .03, .03, .014]))
    k.front(rect(-1, .05, 1, .300), "trim", .012, True, .36, False)
    k.recess(rounded([(-.33, .330), (.33, .330), (.29, .420), (-.29, .420)], .02), .045, "black", None)
    k.bars(-.31, .31, (.358, .392), "trim", .010, .012)
    k.recess(rounded([(.430, .325), (.580, .335), (.580, .440), (.415, .425)], .025), .040, "black", None, mirror=True)
    k.fog(.505, .382, .036, -.034)
    k.front(rounded([(-.30, .225), (.30, .225), (.25, .300), (-.25, .300)], .015), "chrome", .026, True, .30, False)
    k.b.patch(rect(-1, .462, 1, .468), "z", k.b.z1 - .32, 3, "seam", .0025)
    # tył
    k.taillamp([(.490, .640), (.82, .610), (.82, .870), (.560, .870)])
    k.recess(rounded(rect(-.21, .590, .21, .695), .018), .022, "trim", None, sgn=-1)
    k.rear(rounded(rect(-.23, .712, .23, .742), .012), "chrome", .013, True, .2, False)
    k.rear(rect(-1, .05, 1, .325), "trim", .012, True, .36, False)
    k.rear(rounded([(-.32, .235), (.32, .235), (.27, .315), (-.27, .315)], .015), "chrome", .024, True, .30, False)
    for s in (1, -1):
        k.rear(rounded([(s * .46, .372), (s * .62, .372), (s * .62, .405), (s * .46, .405)][::s], .012), "tail", .006, True, .2, False)
    k.b.patch(rect(-1, .496, 1, .502), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.boot_lid(.470, .508, None, None)
    k.doors([(-.240, .515), (-.865, -.240)], y0=.350, r=.045, slot="chrome", cup="paint_dark")
    k.hood_lines(.70, 1.28, .53, .48, y=.79)
    k.sill_strip(-1.30, .55)
    k.wing_mirrors(.465, slot="paint")
    k.plates(.452, .642, "SCH00L", rear_z=.012)
    k.exhaust([-.45, .45], .275, .032, wide=1.6, notch=False, out=.018)
    # relingi, poprzeczki i box narciarski (na pokaz)
    for s in (1, -1):
        sweep([(s * .505, 1.315, -1.12), (s * .505, 1.378, -1.04), (s * .505, 1.386, -.52), (s * .505, 1.378, .0), (s * .505, 1.318, .08)], .016, "chrome", 8)
        rbox((s * .775, .268, .015), (.085, .028, .88), "chrome", .012, seg=2)      # stopień
        for i in range(5):
            rbox((s * .775, .284, -.30 + i * .155), (.060, .006, .085), "black", .002, seg=1)
        for z in (-.34, .36):
            rbox((s * .70, .262, z), (.12, .022, .04), "trim", .005, seg=1)
    for z in (-.86, -.16):
        rbox((0, 1.396, z), (1.05, .018, .045), "trim", .007, seg=1)
    # znak na tylnej szybie: żółty romb
    d = [(-.27, .985), (-.15, 1.105), (-.27, 1.225), (-.39, 1.105)]
    k.c.patch(rounded(d, .015), "z", 0, -3, "black", .001)
    k.c.patch(rounded(grown(d, -.010), .012), "z", 0, -3, "yellow", .003)
    for q, y in (("BABY", 1.128), ("ON BOARD", 1.090)):
        text(q, (-.27, y, k.glass_z(-.27, y) - .008), .13 if q == "BABY" else .15, "black", "-z", max_h=.030)
    k.boot, k.badge = False, None
    k.rear_wiper()
    k.fin(-.98)
    k.sunroof(-.74, -.24, .33)
    k.mudflaps()
    return k


def terenowka():
    """Kanciasta terenówka z wyprawowym osprzętem."""
    k = Car((-.76, .82), .350, .25, rims="dark")
    k.lips, k.marker = False, None
    k.body([(-1.20, .93), (.50, .94), (1.10, .915), (1.20, .895)], [(-1.20, .655), (.55, .655), (1.20, .640)], y0=.300, waist=.62,
           crease=.840, r=.040, end_r=.040, h=.015, tuck=.02, tum=.02, form=.55, flare=0, dome=.024, bow=(.012, .025), crown=.010)
    k.cabin([(-1.19, .93), (-1.165, 1.395), (.24, 1.415), (.30, 1.385), (.47, .93)], .645, .935, tum=.095, r=.050, h=.015, end_r=.030, bow=(.010, .025), barrel=.004, crown=.012)
    k.side_windows([(-1.085, -.62), (-.54, -.12), (-.055, .385)], lo=.045, m=.070, r=.030)
    k.screens(m=.070, lo=.045, split=True, r=.030)
    # kanciaste poszerzenia nadkoli
    for z in k.wz:
        for s in (1, -1):
            pontoon(s, z, .3, k.r + .040, lambda t: k.r + .108, .50, .790, "trim", .34, a0=8, a1=172, n=16, m=6)
            for a in (35, 63, 90, 117, 145):
                b = math.radians(a)
                q = k.r + .076
                cyl((s * .790, .3 + q * math.sin(b), z + q * math.cos(b)), .011, .010, "x", "chrome", 6)
    k.sills("trim", .390, .022)
    # przód: płaska maskownica z pionowymi szczelinami i okrągłymi lampami
    face = rounded(rect(-.615, .560, .615, .860), .035)
    k.front(face, "trim", .010, True, .15, False)
    for i in range(7):
        x = (i - 3) * .072
        k.front(rounded(rect(x - .022, .610, x + .022, .820), .018), "black", .0125, False, .15, False)
        for dx in (-1, 1):
            k.front(rect(x + dx * .0245 - .0025, .618, x + dx * .0245 + .0025, .812), "chrome", .016, True, .15, False)
    for s in (1, -1):
        zf = k.surf(.445, .72)[0]
        o = lathe([(0, .092), (.030, .112), (.042, .104), (.036, .090), (.012, .076)], "chrome", 24, 45, True)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * .445, .72, zf))
        cyl((s * .445, .72, zf + .012), .092, .006, "z", "head", 22)
        dome((s * .445, .72, zf + .014), .086, .034, 1, "lens", 22, 5)
        cyl((s * .445, .592, zf + .012), .026, .016, "z", "amber", 14)
        # listwy na masce, zatrzaski, kierunkowskazy na błotnikach
        rbox((s * .560, .940, 1.02), (.075, .045, .130), "trim", .016, seg=2)
        dome((s * .560, .944, 1.083), .026, .020, 1, "amber", 14, 3)
        rbox((s * .655, .885, .98), (.022, .085, .040), "trim", .008, seg=1)
        rbox((s * .655, .925, .98), (.030, .020, .050), "chrome", .006, seg=1)
        for zz in (.60, .70):                               # skrzela za maską
            k.b.pocket(rounded(rect(zz - .030, .725, zz + .030, .795), .010), "x", s * .4, s * 1.2, .016, "black", "trim")
    # stalowy zderzak z wyciągarką i orurowaniem
    slab([(-.70, .500, 1.33), (.70, .500, 1.33), (.74, .500, 1.17), (-.74, .500, 1.17)], .150, "trim", .020)
    slab([(-.36, .520, 1.385), (.36, .520, 1.385), (.40, .520, 1.25), (-.40, .520, 1.25)], .150, "trim", .016)
    cyl((0, .445, 1.392), .040, .24, "x", "chrome", 16)
    for x in (-.125, .125):
        cyl((x, .445, 1.392), .054, .020, "x", "black", 16)
    sweep([(0, .445, 1.430), (0, .400, 1.445), (0, .372, 1.440)], .007, "grey", 6)
    o = lathe([(-.010, .016), (-.013, .028), (0, .034), (.013, .028), (.010, .016)], "red", 14, 60, True)
    move(o, (0, .345, 1.440))
    sweep([(-.36, .500, 1.350), (-.36, .800, 1.350), (-.33, .860, 1.345), (.33, .860, 1.345), (.36, .800, 1.350), (.36, .500, 1.350)], .021, "chrome", 10)
    sweep([(-.36, .680, 1.350), (.36, .680, 1.350)], .015, "chrome", 8)
    for s in (1, -1):
        sweep([(s * .36, .640, 1.350), (s * .62, .640, 1.290), (s * .64, .510, 1.270)], .016, "chrome", 8)
        cyl((s * .20, .775, 1.392), .062, .050, "z", "trim", 18)
        cyl((s * .20, .775, 1.419), .055, .006, "z", "yellow", 18)
        dome((s * .20, .775, 1.421), .050, .014, 1, "yellow", 18, 3)
        for xx in (.52,):                                    # szekle
            o = lathe([(-.009, .018), (-.012, .028), (0, .033), (.012, .028), (.009, .018)], "red", 14, 60, True)
            o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
            move(o, (s * xx, .400, 1.345))
    slab([(-.72, .500, -1.17), (.72, .500, -1.17), (.68, .500, -1.32), (-.68, .500, -1.32)], .140, "trim", .020)
    # tył: lampy w obudowach, koło zapasowe w pokrowcu, kanister, saperka
    for s in (1, -1):
        rbox((s * .585, .700, -1.206), (.115, .270, .040), "trim", .014)
        for y, sl, h in ((.775, "hot", .095), (.690, "amber", .060), (.622, "white", .058)):
            rbox((s * .585, y, -1.226), (.088, h, .026), sl, .012, seg=2)
    w = wheel("spare", (0, 0, 0), .315, .19, "dark", 1)
    w.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
    w.location = (0, 0, 0)
    move(w, (-.06, .845, -1.315))
    rbox((-.06, .845, -1.215), (.16, .16, .08), "trim", .02)
    k.b.side(rect(-1.165, .30, -1.155, .92), "seam", .003)
    for y in (.60, .86, 1.24):
        rbox((.600, y, -1.205), (.060, .034, .030), "trim", .010, seg=1)
    cyl((-.555, 1.08, -1.21), .012, .14, "y", "chrome", 8)
    # drzwi z zawiasami na wierzchu
    k.doors([(-.085, .455), (-.565, -.085)], y0=.405, r=.030, slot="trim", cup="trim", hy=.075, w=.0055)
    for s in (1, -1):
        for zz in (.470, -.075):
            for y in (.590, .840):
                x = k.b.x(zz, y)
                rbox((s * (x + .012), y, zz), (.022, .034, .060), "trim", .007, seg=1)
                cyl((s * (x + .020), y, zz + .022), .011, .050, "y", "chrome", 8)
    k.hood_lines(.55, 1.12, .52, .50, y=.88)
    k.wing_mirrors(.425, 1.035, "trim")
    # wydech nad brodem (snorkel) i antena
    sweep([(-.690, .840, .640), (-.715, .950, .600), (-.690, 1.120, .460), (-.640, 1.400, .345), (-.640, 1.500, .330)], [.030, .030, .028, .028, .030], "trim", 10)
    rbox((-.640, 1.535, .345), (.085, .100, .095), "trim", .022, seg=2)
    for i in range(3):
        rbox((-.640, 1.510 + i * .024, .394), (.062, .009, .006), "chrome", .002, seg=1)
    # bagażnik wyprawowy: kosz z burtami, namiot, skrzynia, lampy
    for s in (1, -1):
        sweep([(s * .555, 1.470, -1.10), (s * .555, 1.470, .22)], .014, "trim", 8)
        sweep([(s * .575, 1.555, -1.12), (s * .575, 1.555, .24)], .014, "trim", 8)
        for z in (-1.08, -.64, -.20, .22):
            sweep([(s * .505, 1.360, z), (s * .555, 1.470, z), (s * .575, 1.555, z)], .012, "trim", 6)
    for z in (-1.10, .22):
        sweep([(-.575, 1.555, z), (.575, 1.555, z)], .014, "trim", 8)
    for i in range(7):
        rbox((0, 1.470, -1.02 + i * .195), (1.10, .016, .045), "trim", .006, seg=1)
    for x in (-.42, -.14, .14, .42):
        cyl((x, 1.590, .262), .066, .060, "z", "trim", 18)
        cyl((x, 1.590, .294), .058, .006, "z", "head", 18)
        dome((x, 1.590, .295), .054, .014, 1, "yellow", 18, 3)
    o = lathe([(-.42, .040), (-.40, .095), (-.36, .108), (.36, .108), (.40, .095), (.42, .040)], "interior", 16, 50)       # zwinięty namiot
    move(o, (-.04, 1.585, -.92))
    for x in (-.26, .18):
        o = lathe([(-.022, .112), (.022, .112), (.022, .104), (-.022, .104)], "trim", 16, 50, True)
        move(o, (x, 1.585, -.92))
    rbox((.24, 1.565, -.40), (.44, .170, .50), "green", .022, seg=2)                                                     # skrzynia
    rbox((.24, 1.605, -.40), (.452, .012, .512), "trim", .004, seg=1)
    for x in (.12, .36):
        rbox((x, 1.590, -.144), (.040, .050, .012), "chrome", .004, seg=1)
    rbox((-.26, 1.560, -.42), (.36, .150, .46), "orange", .050, (0, 5, 0), seg=3)                                       # torba
    for z in (-.55, -.30):
        rbox((-.26, 1.563, z), (.366, .152, .028), "trim", .010, (0, 5, 0), seg=1)
    # kanister na boku, łopata po drugiej stronie
    rbox((.690, 1.120, -.860), (.075, .310, .230), "red", .022, seg=2)
    for a in (45, -45):
        rbox((.7295, 1.110, -.860), (.008, .240, .022), "tail", .002, (a, 0, 0), seg=1)
    rbox((.690, 1.290, -.860), (.030, .030, .120), "red", .010, seg=1)
    cyl((.690, 1.290, -.770), .020, .030, "y", "trim", 10)
    rbox((.700, 1.120, -.860), (.082, .024, .245), "trim", .006, seg=1)
    sweep([(-.690, .985, -.86), (-.690, 1.330, -.86)], .013, "wood", 8)
    slab([(-.683, 1.500, -.930), (-.683, 1.500, -.790), (-.697, 1.500, -.790), (-.697, 1.500, -.930)], .180, "grey", .003)
    for y in (1.02, 1.26):
        rbox((-.682, y, -.86), (.036, .026, .050), "trim", .008, seg=1)
    rbox((.45, .425, -1.325), (.300, .088, .012), "trim", .005, seg=1)
    rbox((.45, .425, -1.332), (.280, .072, .010), "white", .004, seg=1)
    text("MUDDY", (.45, .425, -1.339), .2, "black", "-z", max_h=.045)
    k.boot, k.badge, k.flap = False, None, 0
    k.mudflaps()
    k.side_text("OFF ROAD, ON MEDS", .118, .500, .40, "white", .050)
    return k


def coupe():
    """Sportowe coupé kryzysu wieku średniego: pasy, skrzydło, numer startowy."""
    k = Car((-.80, .85), .295, .24, rims="gold")
    k.body([(-1.36, .735), (-1.27, .785), (-.75, .800), (.44, .745), (1.06, .660), (1.28, .580), (1.37, .515)],
           [(-1.36, .595), (-1.10, .670), (-.70, .695), (0, .665), (.70, .690), (1.08, .665), (1.37, .560)], y0=.135, waist=.46, h=.06,
           crease=.640, flare=.062, r=.075, end_r=.075, bow=(.075, .145), dome=.026,
           nose=[(.135, .020), (.185, .046), (.30, .040), (.345, .030), (.380, .004), (.47, .0), (.510, .012)],
           stern=[(.135, .0), (.20, .028), (.33, .032), (.385, .026), (.420, .004), (.68, .0), (.735, .020), (.780, .016)])
    k.cabin([(-1.10, .770), (-.62, 1.035), (-.36, 1.095), (-.10, 1.105), (.08, 1.080), (.66, .730)],
            [(-1.10, .53), (-.6, .60), (.25, .605), (.66, .580)], .765, tum=.36, h=.055, r=.085, bow=(.06, .10))
    k.side_windows([(-.80, -.420), (-.350, .500)], lo=.028, m=.052, r=.026)
    k.screens(m=.066, lo=.026)
    # paszcza: wielki wlot z siatką, splitter, kanały hamulcowe
    k.recess(rounded([(-.40, .190), (.40, .190), (.30, .420), (-.30, .420)], .035), .060, "black", "trim", .010)
    for y in (.225, .265, .305, .345, .385):
        k.bars(-.37 + (y - .19) * .43, .37 - (y - .19) * .43, (y,), "trim", .007, .020)
    k.slats([i * .058 for i in range(-5, 6)], .205, .405, "trim", .007, .020)
    k.front(circle(0, .478, .040, 20), "chrome", .010, True, .2, False)
    k.front([(-.022, .465), (0, .502), (.022, .465), (0, .476)], "black", .014, False, .2, False)
    k.recess(rounded([(.455, .185), (.575, .200), (.555, .335), (.430, .350)], .025), .045, "black", None, mirror=True)
    k.bars(.44, .565, (.232, .268, .304), "trim", .008, .012)
    k.bars(-.565, -.44, (.232, .268, .304), "trim", .008, .012)
    k.headlamp(rounded([(.330, .425), (.68, .450), (.70, .560), (.420, .520)], [.014, .03, .03, .03]))
    k.splitter(.128, .050, .645, .24)
    # tył: okrągłe lampy w czarnym panelu, dyfuzor, cztery rury
    k.recess(rounded(rect(-.600, .545, .600, .670), .035), .022, "black", None, sgn=-1)
    for s in (1, -1):
        for x, sl in ((.500, "hot"), (.365, "hot")):
            zz = k.surf(x, .608, -1)[0]
            o = lathe([(0, .050), (.020, .060), (.028, .055), (.024, .047), (.006, .040)], "chrome", 20, 45, True)
            o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
            move(o, (s * x, .608, zz + .024))
            dome((s * x, .608, zz + .016), .047, .016, -1, sl, 18, 4)
            dome((s * x, .608, zz + .002), .018, .008, -1, "amber" if x < .4 else "white", 12, 3)
    text("MIDL1FE", (0, .608, k.surf(0, .608, -1)[0] + .010), .30, "chrome", "-z", max_h=.055)
    k.recess(rounded([(-.40, .08), (.40, .08), (.35, .300), (-.35, .300)], .025), .060, "black", None, sgn=-1)
    for x in (-.26, -.13, 0, .13, .26):
        slab([(x - .008, .300, k.b.z0 + .02), (x + .008, .300, k.b.z0 + .02), (x + .008, .300, k.b.z0 - .040), (x - .008, .300, k.b.z0 - .040)], (.17, .17, .15, .15), "trim", .003)
    k.exhaust([-.335, -.205, .205, .335], .215, .040, out=.012, notch=False)
    k.b.patch(rect(-1, .398, 1, .404), "z", k.b.z0 + .28, -3, "seam", .0025)
    k.b.patch(rect(-1, .360, 1, .366), "z", k.b.z1 - .34, 3, "seam", .0025)
    # skrzydło: dwa wsporniki, profil, płyty boczne
    slab([(-.62, 1.010, -1.10), (.62, 1.010, -1.10), (.62, 1.048, -1.34), (-.62, 1.048, -1.34)], (.030, .030, .012, .012), "paint", .007)
    slab([(-.60, 1.066, -1.325), (.60, 1.066, -1.325), (.60, 1.088, -1.385), (-.60, 1.088, -1.385)], .010, "trim", .003)
    for s in (1, -1):
        slab([(s * .632 - .009, 1.110, -1.08), (s * .632 + .009, 1.110, -1.08), (s * .632 + .009, 1.120, -1.40), (s * .632 - .009, 1.120, -1.40)], (.11, .11, .19, .19), "trim", .004)
        slab([(s * .42 - .012, 1.000, -1.12), (s * .42 + .012, 1.000, -1.12), (s * .42 + .012, 1.030, -1.27), (s * .42 - .012, 1.030, -1.27)], .25, "trim", .004)
    # pasy przez całe auto, wlot na masce, skrzela
    for x in (.135, -.135):
        k.b.patch(rect(x - .062, .2, x + .062, 1.6), "y", .52, 2, "white", .0036)
        k.b.patch(rect(x - .062, -1.6, x + .062, -.8), "y", .690, 2, "white", .0036)
        k.c.patch(rect(x - .062, -.40, x + .062, .11), "y", .98, 2, "white", .0036)
    y = k.b.y1(.74)
    slab([(-.150, y + .078, .60), (.150, y + .078, .60), (.170, y + .050, .92), (-.170, y + .050, .92)], (.09, .09, .06, .06), "paint", .022)
    slab([(-.125, y + .046, .925), (.125, y + .046, .925), (.125, y + .046, .905), (-.125, y + .046, .905)], .034, "black", .003)
    for s in (1, -1):
        for i in range(3):
            zz = .425 - i * .048
            k.b.pocket([(zz, .440), (zz + .026, .440), (zz + .012, .560), (zz - .014, .560)], "x", s * .4, s * 1.2, .016, "black", "trim")
        k.b.pocket(rounded([(-.430, .420), (-.330, .400), (-.300, .560), (-.440, .600)], .015), "x", s * .4, s * 1.2, .030, "black", "trim")
    k.doors([(-.300, .270)], y0=.235, r=.045, lean=-.02)
    k.hood_lines(.64, 1.20, .47, .40, y=.545)
    k.sills("trim", .195, .030)
    k.wing_mirrors(.425, .840)
    k.plates(.24, .485, "MIDL1FE", f=False, rear_z=0)
    k.b.side(circle(-.02, .500, .108, 28), "white", .0040)
    k.b.side(circle(-.02, .500, .098, 28), "black", .0046, hole=circle(-.02, .500, .092, 28))
    k.side_text("69", -.02, .500, .13, "black", .115)
    k.side_text("TORQUE DIRTY TO ME", .02, .305, .56, "white", .050)
    for s in (1, -1):
        rbox((s * .30, k.top(.30, 1.05) + .008, 1.05), (.012, .010, .050), "chrome", .003, seg=1)     # zatrzaski maski
        cyl((s * .30, k.top(.30, 1.05) + .003, 1.05), .017, .010, "y", "chrome", 12)
    k.boot, k.badge = False, None
    k.flap = -.545
    return k


def supersport():
    """Klin z lat 80.: silnik za plecami, żaluzje, wloty, skrzydło jak stół."""
    k = Car((-.79, .86), .275, .27, rims="cross")
    k.body([(-1.38, .745), (-1.32, .775), (-.50, .775), (.36, .735), (.88, .690), (1.08, .620), (1.27, .490), (1.40, .375)],
           [(-1.38, .650), (-1.10, .705), (-.65, .725), (-.10, .665), (.50, .665), (.95, .690), (1.40, .560)], y0=.125, waist=.42, r=.045, h=.035,
           end_r=.045, crease=.560, flare=.050, form=1.15, dome=.010, bow=(.040, .150), crown=.008,
           nose=[(.125, .024), (.19, .044), (.27, .030), (.31, .0)],
           stern=[(.125, .0), (.21, .026), (.33, .028), (.40, .0), (.70, .0), (.75, .012)])
    k.cabin([(-1.12, .765), (-.46, .985), (-.16, 1.020), (.00, 1.005), (.80, .665)], [(-1.12, .50), (-.5, .575), (.2, .585), (.80, .555)], .735,
            tum=.46, h=.040, r=.060, bow=(.04, .13), crown=.018)
    k.side_windows([(-.520, -.245), (-.190, .570)], lo=.030, m=.045, r=.018)
    k.screens(rear=False, lo=-.010, m=.056, r=.028)
    # żaluzje nad silnikiem
    k.c.patch(rounded(rect(-.40, -1.04, .40, -.47), .03), "y", .6, 2, "black", .003)
    for i in range(6):
        z = -.505 - i * .092
        w = .400 - i * .006
        y = k.c.y1(z)
        slab([(-w, y + .030, z + .030), (w, y + .030, z + .030), (w - .01, y + .022, z - .052), (-w + .01, y + .022, z - .052)], .012, "paint" if i % 2 == 0 else "paint_dark", .004)
    for s in (1, -1):
        slab([(s * .425 - .014, k.c.y1(-.47) + .036, -.45), (s * .425 + .014, k.c.y1(-.47) + .036, -.45), (s * .41 + .014, k.c.y1(-1.04) + .034, -1.05), (s * .41 - .014, k.c.y1(-1.04) + .034, -1.05)], .030, "paint", .006)
    # przód: splitter, wloty, wysunięte lampy
    k.recess(rounded([(-.30, .165), (.30, .165), (.27, .240), (-.27, .240)], .02), .05, "black", None)
    k.bars(-.285, .285, (.190, .215), "trim", .007, .014)
    k.recess(rounded([(.370, .165), (.560, .185), (.545, .270), (.350, .250)], .02), .045, "black", None, mirror=True)
    for s in (1, -1):
        k.bars(min(s * .375, s * .535), max(s * .375, s * .535), (.205, .232), "trim", .007, .012)
        k.front(rounded([(s * .455, .290), (s * .600, .305), (s * .590, .345), (s * .450, .328)][::s], .010), "amber", .006, True, .35, False)
    k.splitter(.112, .048, .640, .26)
    for s in (1, -1):
        z0, z1 = .93, 1.075
        y0 = k.top(.43, z0)
        slab([(s * .43 - .125, y0 + .078, z0), (s * .43 + .125, y0 + .078, z0), (s * .43 + .120, y0 + .066, z1), (s * .43 - .120, y0 + .066, z1)], (.10, .10, .17, .17), "paint", .014)
        rbox((s * .43, y0 + .012, z1 + .002), (.216, .088, .016), "black", .014, seg=2)
        for x in (-.052, .052):
            rbox((s * .43 + x, y0 + .012, z1 + .008), (.092, .072, .018), "chrome", .012, seg=2)
            rbox((s * .43 + x, y0 + .012, z1 + .014), (.080, .060, .016), "lens", .012, seg=2)
        c = [(s * .13, 1.02), (s * .30, 1.00), (s * .27, .82), (s * .15, .83)]
        k.b.pocket(rounded(c[::s], .014), "y", .40, 2, .024, "black", "trim")
        # wlot boczny z lamelami jak u czerwonej gwiazdy lat 80.
        k.b.pocket(rounded([(-.430, .330), (.300, .392), (.300, .420), (-.430, .620)], .012), "x", s * .3, s * 1.2, .040, "black", "trim")
    for i in range(5):
        y0, y1 = .352 + i * .056, .398 + i * .0052
        k.b.side([(-.440, y0), (.290, y1), (.290, y1 + .0035), (-.440, y0 + .022)], "paint", .010, True, .35)
    # tył: czarna krata z lampami, dyfuzor, cztery rury na środku
    k.recess(rounded(rect(-.640, .435, .640, .655), .020), .030, "black", None, sgn=-1)
    for s in (1, -1):
        for x, sl in ((.535, "hot"), (.405, "hot"), (.285, "amber")):
            zz = k.surf(x, .545, -1)[0]
            rbox((s * x, .545, zz + .018), (.112, .130, .026), sl, .012, seg=2)
    for i in range(6):
        y = .458 + i * .035
        k.bars(-.635, .635, (y,), "trim", .010, -.004, .012, sgn=-1)
    k.recess(rounded([(-.52, .06), (.52, .06), (.46, .300), (-.46, .300)], .02), .060, "black", None, sgn=-1)
    for x in (-.40, -.27, .27, .40):
        slab([(x - .008, .300, k.b.z0 + .02), (x + .008, .300, k.b.z0 + .02), (x + .008, .300, k.b.z0 - .045), (x - .008, .300, k.b.z0 - .045)], (.18, .18, .16, .16), "trim", .003)
    k.exhaust([-.150, -.050, .050, .150], .225, .040, out=.030, notch=False)
    k.plates(.2, .372, "SM0L PP", f=False)
    k.end_text("V12", .46, .700, .13, "white", .05)
    k.end_text("TESTOSTERONA", -.36, .700, .40, "white", .06)
    # skrzydło
    slab([(-.70, 1.060, -1.08), (.70, 1.060, -1.08), (.70, 1.100, -1.38), (-.70, 1.100, -1.38)], (.036, .036, .014, .014), "paint", .008)
    for s in (1, -1):
        slab([(s * .712 - .010, 1.130, -1.06), (s * .712 + .010, 1.130, -1.06), (s * .712 + .010, 1.150, -1.40), (s * .712 - .010, 1.150, -1.40)], (.12, .12, .20, .20), "trim", .004)
        slab([(s * .50 - .016, 1.045, -1.12), (s * .50 + .016, 1.045, -1.12), (s * .50 + .016, 1.070, -1.30), (s * .50 - .016, 1.070, -1.30)], .33, "paint", .006)
    k.doors([(-.170, .520)], y0=.235, y1=.735, r=.040, lean=-.03, handles=False)
    k.hood_lines(.84, 1.24, .46, .36, y=.44)
    k.sills("trim", .185, .028)
    k.wing_mirrors(.500, .800)
    k.boot, k.badge, k.marker, k.flap = False, None, None, 0
    k.front(circle(0, .455, .034, 18), "yellow", .006, True, .5, False)
    k.front([(-.018, .444), (0, .476), (.018, .444), (0, .453)], "black", .010, False, .5, False)
    return k


def muscle():
    """Muscle car z dmuchawą wystającą z maski i rurami pod progami."""
    k = Car((-.86, .90), .305, .25, rims="five")
    k.body([(-1.44, .775), (-1.36, .825), (-.60, .840), (.40, .805), (1.26, .775), (1.40, .735), (1.46, .690)],
           [(-1.44, .635), (-1.05, .695), (-.65, .710), (-.02, .660), (.60, .680), (1.20, .690), (1.46, .640)], y0=.175, waist=.52, crease=.690,
           flare=.058, form=1.1, r=.060, end_r=.055, bow=(.035, .060), dome=.030, h=.05,
           nose=[(.175, .0), (.25, .014), (.42, .014), (.46, .0), (.66, .0), (.705, .034), (.74, .026)],
           stern=[(.175, .0), (.42, .010), (.47, .0), (.72, .0), (.775, .018)])
    k.cabin([(-1.14, .815), (-.64, 1.080), (-.42, 1.135), (-.14, 1.145), (.04, 1.120), (.50, .780)],
            [(-1.14, .56), (-.6, .60), (.2, .605), (.50, .59)], .805, tum=.33, h=.05, r=.080, bow=(.04, .07))
    k.side_windows([(-.76, -.395), (-.325, .355)], lo=.028, m=.052, r=.022)
    k.screens(m=.064, lo=.026)
    # przód: grill na całą szerokość z podwójnymi okrągłymi oczami
    k.recess(rounded(rect(-.625, .478, .625, .664), .030), .050, "black", "chrome", .011)
    for y in (.510, .543, .576, .609, .640):
        k.bars(-.235, .235, (y,), "chrome", .007, .018)
    for s in (1, -1):
        k.slats([s * .238], .485, .657, "chrome", .014, .006)
    k.eye(.520, .571, .068, -.014)
    k.eye(.352, .571, .060, -.016)
    k.front(rounded(rect(-.075, .548, .075, .604), .010), "trim", .004, True, .2, False)
    text("V8", (0, .576, k.surf(0, .576)[0] + .010), .10, "red", "+z", max_h=.042)
    # chromowane zderzaki z kłami
    for f, m in ((k.front, 1), (k.rear, -1)):
        f(rect(-1, .315, 1, .415), "chrome", .042, True, .22, False)
        for s in (1, -1):
            f(rounded(rect(min(s * .30, s * .35), .285, max(s * .30, s * .35), .440), .014), "chrome", .064, True, .2, False)
        f(rect(-1, .05, 1, .235), "trim", .006, True, .30, False)
    # tył: czarny panel z sześcioma lampami, żaluzje na szybie, kaczy kuper
    k.recess(rounded(rect(-.600, .500, .600, .665), .022), .028, "black", "chrome", .009, sgn=-1)
    for s in (1, -1):
        for x in (.205, .345, .485):
            zz = k.surf(x, .582, -1)[0] + .016
            rbox((s * x, .582, zz), (.122, .122, .030), "chrome", .012, seg=2)
            rbox((s * x, .582, zz - .006), (.104, .104, .030), "hot", .012, seg=2)
            rbox((s * x, .582, zz - .010), (.034, .034, .028), "amber" if x < .3 else "white", .008, seg=2)
    for i in range(6):
        z = -.675 - i * .078
        y, w = k.top(0, z, k.c), .455 - i * .012
        slab([(-w, y + .034, z + .030), (w, y + .034, z + .030), (w - .008, y + .014, z - .050), (-w + .008, y + .014, z - .050)], .010, "trim", .003)
    for s in (1, -1):
        a, b = k.top(.30, -.64, k.c), k.top(.30, -1.10, k.c)
        slab([(s * .46 - .010, a + .028, -.63), (s * .46 + .010, a + .028, -.63), (s * .40 + .010, b + .022, -1.115), (s * .40 - .010, b + .022, -1.115)], .030, "trim", .004)
    y = k.top(0, -1.33)
    slab([(-.60, y + .016, -1.24), (.60, y + .016, -1.24), (.575, y + .072, -1.455), (-.575, y + .072, -1.455)], (.03, .03, .045, .045), "paint", .012)
    # dmuchawa: misa, sprężarka z żebrami, paski, gaźnik z trzema gardłami
    y = k.top(0, .86)
    slab([(-.225, y + .022, .600), (.225, y + .022, .600), (.225, y + .010, 1.120), (-.225, y + .010, 1.120)], .05, "black", .012)
    rbox((0, y + .100, .845), (.270, .160, .400), "chrome", .030, seg=2)
    for i in range(7):
        rbox((0, y + .108, .690 + i * .052), (.284, .130, .014), "grey", .005, seg=1)
    for s in (1, -1):
        rbox((s * .100, y + .035, .840), (.115, .060, .440), "red", .016, seg=2)          # pokrywy zaworów
        for i in range(4):
            sweep([(s * .150, y + .045, .690 + i * .10), (s * .205, y + .085, .700 + i * .10), (s * .165, y + .135, .720 + i * .10)], .008, "hot", 5)
    for yy, r in ((y + .165, .048), (y + .052, .040)):                                    # koła pasowe z paskiem
        o = lathe([(-.018, .004), (-.018, r), (-.010, r * .90), (.010, r * .90), (.018, r), (.018, r * .62), (.008, r * .55), (.008, r * .28), (.022, r * .24), (.022, .004)], "chrome", 20, 35)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (0, yy, 1.075))
    tube([(.049 * math.cos(a), y + .165 + .049 * math.sin(a), 1.075) for a in [math.pi * i / 8 for i in range(9)]] +
         [(.041 * math.cos(a), y + .052 + .041 * math.sin(a), 1.075) for a in [math.pi + math.pi * i / 8 for i in range(9)]], .008, "black", 6)
    slab([(-.165, y + .305, .700), (.165, y + .305, .700), (.180, y + .285, 1.050), (-.180, y + .285, 1.050)], (.12, .12, .115, .115), "trim", .022)
    for x in (-.105, 0, .105):
        o = lathe([(-.016, .040), (.010, .048), (.016, .045), (.012, .038), (-.010, .032)], "chrome", 18, 45, True)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (x, y + .228, 1.052))
        cyl((x, y + .228, 1.050), .040, .006, "z", "black", 16)
        rbox((x, y + .228, 1.056), (.076, .008, .006), "red", .002, (0, 0, 24), seg=1)
    # rury pod progami z osłonami
    for s in (1, -1):
        x = s * .690
        sweep([(s * .585, .235, .500), (x, .205, .400), (x, .200, -.330), (s * .735, .205, -.480)], [.030, .038, .038, .040], "chrome", 12)
        rbox((x + s * .012, .222, .020), (.070, .046, .620), "chrome", .020, seg=2)
        for i in range(9):
            rbox((x + s * .046, .224, -.24 + i * .065), (.006, .018, .036), "black", 0)
        cyl((s * .7405, .205, -.4835), .031, .004, "z", "black", 14)
        cyl((s * .47, k.top(.47, 1.16) + .004, 1.16), .020, .012, "y", "chrome", 12)       # zatrzaski
        sweep([(s * .47, k.top(.47, 1.16) + .012, 1.16), (s * .47, k.top(.47, 1.20) + .008, 1.215)], .005, "chrome", 5)
        k.b.patch([(s * .400, .70), (s * .455, .60), (s * .425, 1.6), (s * .345, 1.6)][::s], "y", .705, 2, "black", .0034)
    k.b.side([(-1.40, .640), (.10, .668), (.98, .672), (1.02, .690), (.10, .696), (-1.36, .722)], "black", .0036)
    k.doors([(-.330, .340)], y0=.255, r=.035, slot="chrome", cup="trim", hy=.078)
    k.hood_lines(.56, 1.34, .55, .54, y=.735)
    k.wing_mirrors(.300, slot="chrome")
    k.plates(.365, .452, "ALIM0NY", f=False, rear_z=-.020)
    k.boot_lid(.545, .72, None, -1.18)
    k.b.side(rounded([(-.480, .735), (-.375, .735), (-.375, .775), (-.440, .775)], .008), "black", .005)
    k.side_text("BIG BLOCK, SMALL TALK", .02, .390, .62, "white", .055)
    k.boot, k.badge, k.marker = False, None, .600
    k.flap = -.500
    return k


def pickup():
    """Podniesiony pickup na kredyt: kominy, orurowanie i kanapa na pace."""
    k = Car((-.90, .94), .350, .26, rims="dark")
    k.body([(-1.55, .905), (.46, .920), (1.24, .895), (1.42, .845), (1.50, .785)], [(-1.55, .680), (-.9, .700), (.6, .705), (1.24, .700), (1.50, .635)],
           y0=.300, waist=.62, crease=.820, flare=.046, r=.050, end_r=.050, bow=(.020, .080), tuck=.08, tum=.05, dome=.030, h=.035,
           nose=[(.30, .0), (.36, .018), (.48, .018), (.52, .0), (.78, .0), (.82, .018)])
    c = prism(rounded(rect(-.575, -1.475, .575, -.400), .03), "y", .520, 1.6, "trim")
    boolean(k.b.ob, c, "DIFFERENCE")
    drop(c)
    k.cabin([(-.375, .91), (-.345, 1.28), (-.27, 1.365), (.18, 1.385), (.34, 1.355), (.74, .905)], [(-.375, .655), (.3, .655), (.74, .635)], .915,
            tum=.23, h=.03, r=.080, end_r=.035, bow=(.015, .085))
    k.side_windows([(-.245, -.075), (-.015, .615)], lo=.034, m=.060)
    k.screens(mid=.1, m=.070, lo=.032)
    # wnętrze paki: żebra podłogi, relingi na burtach, uchwyty
    for i in range(9):
        rbox((-.48 + i * .12, .528, -.94), (.045, .018, 1.04), "trim", .006, seg=1)
    for s in (1, -1):
        rbox((s * .625, .925, -.955), (.070, .028, 1.13), "trim", .012, seg=2)
        for z in (-1.30, -.62):
            sweep([(s * .560, .90, z), (s * .535, .86, z), (s * .560, .82, z)], .010, "chrome", 6)
    # przód: potężny grill w chromowanej ramie z krzyżem
    k.recess(rounded([(-.350, .545), (.350, .545), (.365, .790), (-.365, .790)], .030), .055, "black", "chrome", .020)
    for y in (.585, .622, .710, .748):
        k.bars(-.35, .35, (y,), "trim", .010, .022)
    k.bars(-.355, .355, (.667,), "chrome", .052, .000, .020)
    k.slats([0], .550, .785, "chrome", .050, .000, .022)
    k.front(circle(0, .667, .058, 24), "chrome", .036, True, .2, False)
    k.front([(-.032, .648), (0, .702), (.032, .648), (0, .664)], "black", .040, False, .2, False)
    k.headlamp(rounded(rect(.415, .600, .745, .775), .018))
    k.front(rounded(rect(.420, .548, .610, .585), .012), "amber", .007, True)
    # zderzak z kłami, hakami i halogenami
    k.front(rect(-1, .310, 1, .478), "chrome", .050, True, .26, False)
    for s in (1, -1):
        z = k.surf(.47, .395)[0] + .050
        rbox((s * .47, .395, z - .004), (.150, .084, .020), "black", .020, seg=2)
        cyl((s * .47, .395, z + .004), .034, .010, "z", "chrome", 16)
        dome((s * .47, .395, z + .008), .030, .012, 1, "lens", 16, 3)
        o = lathe([(-.010, .018), (-.014, .030), (0, .036), (.014, .030), (.010, .018)], "red", 14, 60, True)
        move(o, (s * .27, .300, k.b.z1 + .040))
    k.flares("trim", .058, .030)
    for z in k.wz:                                         # śruby na poszerzeniach
        for s in (1, -1):
            for a in (30, 60, 90, 120, 150):
                b, q = math.radians(a), k.r + k.gap + .032
                zz, y = z + q * math.cos(b), .3 + q * math.sin(b)
                x = k.flank(zz, y, s)
                if x is not None:
                    cyl((x + s * .032, y, zz), .010, .010, "x", "chrome", 6)
    k.sills("trim", .400, .020)
    for s in (1, -1):                                      # stopnie z rury
        sweep([(s * .66, .335, .50), (s * .735, .285, .42), (s * .735, .285, -.38), (s * .66, .335, -.46)], .026, "chrome", 10)
        for z in (.20, -.18):
            rbox((s * .738, .305, z), (.056, .012, .17), "black", .004, seg=1)
    # tył: tłoczona klapa, lampy na słupkach, zderzak-stopień
    k.taillamp([(.575, .560), (.80, .560), (.80, .850), (.575, .850)])
    k.b.pocket(rounded(rect(-.505, .555, .505, .845), .03), "z", k.b.z0 - .4, k.b.z0 + .10, .012, "paint", "paint_dark")
    text("BIG DEBT", (0, .685, k.b.z0 + .002), .80, "white", "-z", max_h=.135)
    k.rear(rect(-.540, .540, -.534, .905), "seam", .003, mirror=True)
    k.rear(rect(-.540, .536, .540, .542), "seam", .003, mirror=False)
    rbox((0, .820, k.b.z0 - .006), (.200, .040, .024), "chrome", .010, seg=2)
    k.rear(rect(-1, .330, 1, .465), "chrome", .055, True, .24, False)
    rbox((0, .468, k.b.z0 - .034), (.62, .010, .060), "black", .003, seg=1)
    k.plates(.352, .395, "COMP3NS8", rear_z=-.055)
    rbox((0, .300, k.b.z0 - .060), (.075, .055, .150), "trim", .010, seg=1)                  # hak holowniczy z...
    for x in (-.032, .032):                                                                      # ...wiadomo czym
        dome((0, 0, 0), .040, .040, 1, "chrome", 14, 5).data.transform(Matrix.Translation(to_bl((x, .185, k.b.z0 - .090))))
        dome((0, 0, 0), .040, .040, -1, "chrome", 14, 5).data.transform(Matrix.Translation(to_bl((x, .185, k.b.z0 - .090))))
    cyl((0, .245, k.b.z0 - .090), .012, .070, "y", "grey", 8)
    # dwa kominy za kabiną, pałąk z lampami
    for s in (1, -1):
        sweep([(s * .47, .56, -.47), (s * .47, 1.45, -.47), (s * .47, 1.56, -.52)], [.042, .042, .046], "chrome", 14)
        cyl((s * .47, 1.10, -.47), .052, .42, "y", "chrome", 14)
        for i in range(6):
            for a in (-.5, .5):
                rbox((s * .47 + .050 * math.sin(a), .95 + i * .06, -.47 - .050 * math.cos(a)), (.016, .030, .006), "black", 0, (0, 0, 0))
        o = cyl((0, 0, 0), .037, .004, "y", "black", 14)
        move(o, (s * .47, 1.5605, -.5205), (-28, 0, 0))
        sweep([(s * .545, .92, -.545), (s * .535, 1.36, -.500), (s * .47, 1.435, -.480), (0, 1.445, -.480)], .024, "trim", 10)
        for x in (.13, .31):
            cyl((s * x, 1.500, -.480), .055, .055, "z", "trim", 18)
            cyl((s * x, 1.500, -.450), .049, .006, "z", "head", 18)
            dome((s * x, 1.500, -.449), .046, .014, 1, "yellow", 18, 3)
    # na pace: kanapa, opona, deski (nawiązanie do tytułu)
    y0 = .545
    rbox((-.10, y0 + .115, -1.140), (.90, .190, .420), "red", .050, seg=3)
    rbox((-.10, y0 + .330, -1.335), (.90, .400, .150), "red", .060, (-8, 0, 0), seg=3)
    for x in (-.31, .11):
        rbox((x, y0 + .245, -1.105), (.405, .110, .360), "red", .045, seg=3)
        rbox((x, y0 + .400, -1.255), (.400, .270, .100), "red", .045, (-8, 0, 0), seg=3)
    for s in (-.535, .335):
        rbox((s, y0 + .215, -1.135), (.130, .330, .440), "red", .055, seg=3)
        for z in (-.95, -1.32):
            cyl((s, y0 + .010, z), .022, .040, "y", "wood", 10)
    rbox((-.42, y0 + .42, -1.16), (.20, .19, .08), "mustard", .035, (-22, 14, 12), seg=3)       # poduszka
    w = wheel("old", (0, 0, 0), .250, .17, "steel", 1)
    w.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    w.location = (0, 0, 0)
    move(w, (.300, y0 + .070, -.700), (0, 0, 4))
    for i in range(4):
        rbox((-.42 + i * .085, y0 + .015 + (i % 2) * .028, -.690), (.078, .026, .500), "wood", .005, (0, 5 * (i - 1.5), 0), seg=1)
    k.doors([(-.220, .560)], y0=.420, r=.045, slot="chrome", cup="trim", w=.0048)
    k.hood_lines(.74, 1.36, .56, .52, y=.86)
    k.wing_mirrors(.500, 1.010, "chrome")
    k.mudflaps()
    k.markers(.235, (-.30, 0, .30))
    k.boot, k.badge, k.marker, k.flap = False, None, .690, -.565
    k.side_text("LIFTED, NOT GIFTED", .165, .565, .66, "white", .062)
    return k


def minivan():
    """Rodzinny minivan po przejściach. UWAGA: karawan (scripts/houses/hearse.gd) zakłada na niego osprzęt z tools/buildings/grave.py."""
    k = Car((-.89, .90), .285, rims="steel")
    k.body([(-1.42, .790), (-1.34, .830), (.66, .815), (1.14, .725), (1.32, .650), (1.41, .585)],
           [(-1.42, .625), (-1.12, .680), (-.60, .700), (.60, .700), (1.10, .675), (1.41, .585)], y0=.175, waist=.52, crease=.690, flare=.034,
           r=.070, end_r=.070, bow=(.050, .130), dome=.014,
           nose=[(.175, .0), (.25, .028), (.35, .032), (.40, .026), (.435, .004), (.55, .0), (.59, .012)],
           stern=[(.175, .0), (.25, .026), (.37, .030), (.42, .024), (.45, .004), (.82, .0)])
    k.cabin([(-1.41, .81), (-1.36, 1.02), (-1.23, 1.270), (-1.10, 1.325), (-.10, 1.355), (.16, 1.325), (1.00, .755)],
            [(-1.41, .61), (-1.0, .650), (.45, .650), (1.00, .600)], .810, tum=.235, r=.095, h=.055, bow=(.040, .115))
    k.side_windows([(-1.245, -.735), (-.675, -.045), (.015, .640)], lo=.034, m=.060, r=.028)
    k.screens(m=.074, lo=.032, r=.045)
    # łagodny przód
    k.recess(rounded([(-.25, .485), (.25, .485), (.29, .580), (-.29, .580)], .030), .045, "black", "chrome", .009)
    k.bars(-.27, .27, (.510, .534, .558), "chrome", .009, .014)
    k.front(circle(0, .533, .042, 20), "chrome", .010, True, .2, False)
    k.front([(-.023, .519), (0, .558), (.023, .519), (0, .531)], "black", .014, False, .2, False)
    k.headlamp(rounded([(.330, .485), (.66, .520), (.70, .650), (.400, .600)], [.030, .04, .04, .04]))
    k.recess(rounded([(-.36, .215), (.36, .215), (.31, .310), (-.31, .310)], .035), .045, "black", None)
    k.bars(-.335, .335, (.243, .281), "trim", .009, .012)
    k.recess(rounded([(.425, .225), (.545, .240), (.545, .310), (.410, .305)], .025), .035, "black", None, mirror=True)
    k.fog(.480, .268, .029, -.032)
    k.front(rect(-1, .05, 1, .188), "trim", .010, True, .30, False)
    k.b.patch(rect(-1, .408, 1, .414), "z", k.b.z1 - .32, 3, "seam", .0025)
    # tył
    k.taillamp([(.535, .545), (.82, .545), (.82, .740), (.560, .740)])
    k.recess(rounded(rect(-.205, .505, .205, .610), .018), .022, "trim", None, sgn=-1)
    k.rear(rounded(rect(-.22, .628, .22, .656), .010), "chrome", .012, True, .2, False)
    k.rear(rect(-1, .05, 1, .205), "trim", .010, True, .30, False)
    k.rear(rect(-.40, .418, .40, .436), "trim", .012, True, .2, False)
    for s in (1, -1):
        k.rear(rounded([(s * .42, .295), (s * .57, .295), (s * .57, .325), (s * .42, .325)][::s], .010), "tail", .006, True, .2, False)
    k.b.patch(rect(-1, .438, 1, .444), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.boot_lid(.515, .448, (.538, 2), None)
    k.b.side(rect(-1.30, .722, -.705, .738), "seam", .0035)                             # szyna drzwi przesuwnych
    k.b.side(rect(-1.30, .7265, -.705, .7335), "chrome", .0050)
    k.doors([(-.035, .640), (-.690, -.035)], y0=.262, r=.050, slot="chrome", cup="paint_dark", hy=.105)
    k.hood_lines(1.00, 1.28, .46, .42, y=.655)
    k.sill_strip(-1.30, .640)
    k.sills("trim", .222, .010)
    k.wing_mirrors(.690, .885)
    k.plates(.355, .556, "5 KIDS", rear_z=.012)
    k.exhaust([-.44], .205, .030)
    k.b.side(rounded(rect(-.655, .425, .600, .452), .010), "trim", .012, True, .4)
    # naklejki "rodzinka" na tylnej szybie
    for i, h in enumerate((.15, .13, .1, .08, .07)):
        x = .3 - i * .13
        for pts in (rounded([(x - .026, .90), (x + .026, .90), (x + .016, .90 + h * .7), (x - .016, .90 + h * .7)], .008), circle(x, .90 + h * .7 + .026, .024, 12)):
            k.c.patch(pts, "z", 0, -3, "white", .001)
    # box dachowy na relingach (kształt łódki)
    for s in (1, -1):
        sweep([(s * .470, 1.305, -1.10), (s * .470, 1.372, -1.02), (s * .470, 1.392, -.45), (s * .470, 1.378, .06), (s * .470, 1.318, .14)], .014, "chrome", 8)
    for z in (-.86, -.04):
        rbox((0, 1.386, z), (.98, .018, .046), "trim", .007, seg=1)
    box = Loft([(-1.12, 1.500), (-.95, 1.548), (-.10, 1.556), (.16, 1.500), (.22, 1.455)], [(-1.12, 1.400), (.22, 1.405)], [(-1.12, .235), (-.85, .295), (-.10, .295), (.22, .170)],
               1.440, r=.050, tum=.25, tuck=.3, slot="black", end_r=.060, crown=.012, step=.25)
    box.side(rect(-1.2, 1.4365, .3, 1.4425), "grey", .003, inner=.05)
    box.finish()
    k.boot, k.badge = False, None
    k.rear_wiper()
    k.fin(-1.02)
    k.b.side(rounded(rect(.12, .492, .52, .498), .0), "primer", .0045)                  # rysa z parkingu
    k.b.side([(.06, .515), (.36, .535), (.36, .541), (.04, .523)], "primer", .0045)
    k.end_text("LIVE LAUGH LOAN", 0, .372, .50, "white", .045)
    return k


def kabriolet():
    """Wakacyjny kabriolet: kremowe fotele, kostki na lusterku i koło ratunkowe na wszelki wypadek."""
    k = Car((-.80, .84), .285, .22, rims="turbine")
    k.body([(-1.36, .715), (-1.26, .775), (-.62, .795), (.44, .780), (1.06, .715), (1.28, .640), (1.37, .570)],
           [(-1.36, .575), (-1.08, .655), (-.60, .680), (.60, .680), (1.06, .655), (1.37, .550)], y0=.165, waist=.50, crease=.655, flare=.040, r=.085,
           end_r=.080, bow=(.080, .130), dome=.020, h=.05, crown=.018,
           nose=[(.165, .0), (.24, .030), (.34, .034), (.39, .026), (.420, .004), (.54, .0), (.585, .014)],
           stern=[(.165, .0), (.25, .028), (.36, .032), (.41, .026), (.440, .004), (.67, .0), (.735, .014)])
    plan = rounded([(-.530, -.690), (.530, -.690), (.555, .520), (-.555, .520)], .10, 4)
    c = prism(plan, "y", .36, 1.5, "interior")
    boolean(k.b.ob, c, "DIFFERENCE")
    drop(c)
    k.belt, k.roof, k.room, k.room_w, k.floor = .780, 1.08, (-.69, .425), .535, .36
    rim = [(x, k.top(x * 1.02, z) + .004, z) for x, z in plan]                                  # chromowany rant wnętrza
    tube(rim, .011, "chrome", 7)
    k.interior(seat="cream", dash="interior", rows=[-.385], wheel="wood")
    for s in (1, -1):                                                                             # boczki drzwi
        rbox((s * .528, .690, .110), (.030, .060, .52), "cream", .014, seg=2)
        sweep([(s * .505, .700, .02), (s * .488, .705, .06), (s * .488, .705, .16), (s * .505, .700, .20)], .008, "chrome", 6)
        cyl((s * .512, .560, .30), .055, .012, "x", "trim", 16)
    # przednia szyba w ramce, trójkątne szybki, lusterko z kostkami
    n, top, bot = 8, [], []
    for i in range(n + 1):
        t = i / n * 2 - 1
        bot.append((t * .590, .785 + .010 * (1 - t * t), .585 - .10 * t * t))
        top.append((t * .515, 1.090 + .012 * (1 - t * t), .270 - .07 * t * t))
    v = [p for q in zip(bot, top) for p in q]
    f = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(n)]
    g = mk("glass", v + [(x, y - .008, z - .010) for x, y, z in v], f + [tuple(q + 2 * n + 2 for q in p[::-1]) for p in f], "glass", 60)
    sweep(bot, .012, "trim", 6)
    sweep([bot[0], tuple((a + b) / 2 for a, b in zip(bot[0], top[0])), top[0]] + top[1:-1] + [top[-1], tuple((a + b) / 2 for a, b in zip(bot[-1], top[-1])), bot[-1]], .016, "chrome", 8)
    for s in (1, -1):
        mk("quarter", [(s * .596, .790, .470), (s * .596, .790, .335), (s * .535, 1.020, .305), (s * .588, .790, .470), (s * .588, .790, .335), (s * .527, 1.020, .305)],
           [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "glass")
        sweep([(s * .592, .790, .335), (s * .531, 1.020, .305)], .008, "chrome", 6)
    for x in (-.36, .03):
        a, b = (x, .800, .590 - .10 * (x / .59) ** 2), (x + .30, .842, .545 - .10 * ((x + .30) / .59) ** 2)
        sweep([a, tuple((p + q) / 2 + (.006 if i == 2 else .004) for i, (p, q) in enumerate(zip(a, b))), b], .0065, "trim", 5)
    sweep([(0, 1.085, .275), (0, 1.045, .235)], .007, "chrome", 6)
    rbox((0, 1.030, .225), (.155, .048, .022), "black", .012, (-8, 0, 0), seg=2)
    for s in (1, -1):                                                                             # puchate kostki
        sweep([(s * .010, 1.010, .222), (s * .034, .925 - .012 * s, .222)], .003, "white", 4)
        o = rbox((0, 0, 0), (.054, .054, .054), "white", .010, seg=2)
        parts = [o] + [cyl((a, b, .0275), .0062, .003, "z", "black", 8) for a, b in ((-.014, -.014), (0, 0), (.014, .014))] + [cyl((a, .0275, b), .0062, .003, "y", "black", 8) for a, b in ((-.012, .012), (.012, -.012))]
        for q in parts:
            move(q, (s * .036, .895 - .012 * s, .222), (8, 24 * s, 12 * s))
    # złożony dach w harmonijkę, guma, koło ratunkowe
    for i, (w, h, d) in enumerate(((1.04, .075, .100), (1.01, .085, .095), (.97, .080, .090))):
        rbox((0, .820 + .016 * i, -.705 - .066 * i), (w, h, d), "interior", .034, (-14 + 10 * i, 0, 0), seg=3)
    rbox((0, .800, -.790), (1.10, .040, .250), "trim", .018, seg=2)
    sweep([(-.52, .840, -.655), (-.40, .872, -.665), (.40, .872, -.665), (.52, .840, -.655)], .010, "chrome", 6)
    o = lathe([(.052 * math.sin(a), .150 + .052 * math.cos(a)) for a in [math.tau * i / 12 for i in range(12)]], "orange", 26, 60, True)
    uv = o.data.uv_layers[0].data
    for p in o.data.polygons:
        a = math.degrees(math.atan2(p.center.z, p.center.y)) % 90
        if 32 < a < 58:
            for li in p.loop_indices:
                uv[li].uv.x = (SLOTS.index("white") + .5) / N
    o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    move(o, (-.12, .945, -.785), (8, 20, 0))
    # przód: okrągłe oczy w kapslach, uśmiechnięty grill
    k.eye(.485, .540, .080, .022)
    k.recess(rounded([(-.23, .470), (.23, .470), (.31, .575), (-.31, .575)], .045, 4), .045, "black", "chrome", .010)
    k.slats([i * .046 for i in range(-5, 6)], .478, .568, "chrome", .010, .014)
    k.front(circle(0, .620, .034, 20), "chrome", .010, True, .3, False)
    k.front([(-.018, .609), (0, .640), (.018, .609), (0, .618)], "black", .014, False, .3, False)
    k.recess(rounded([(-.36, .205), (.36, .205), (.31, .295), (-.31, .295)], .035), .045, "black", None)
    k.bars(-.335, .335, (.232, .268), "trim", .009, .012)
    k.front(rounded(rect(.430, .225, .560, .265), .016), "amber", .007, True)
    k.b.patch(rect(-1, .398, 1, .404), "z", k.b.z1 - .32, 3, "seam", .0025)
    # tył: podłużne lampy w chromie, listwa, tablica
    k.taillamp([(.330, .570), (.80, .570), (.80, .650), (.330, .650)], ring="chrome", r=.036)
    k.recess(rounded(rect(-.200, .460, .200, .555), .018), .020, "trim", None, sgn=-1)
    k.front(rect(-1, .05, 1, .178), "trim", .010, True, .30, False)
    k.rear(rect(-1, .05, 1, .190), "trim", .010, True, .30, False)
    k.b.patch(rect(-1, .426, 1, .432), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.boot_lid(.480, .436, (.560, 2), -.955)
    k.b.side(rect(-1.20, .568, .545, .584), "chrome", .010, True, .4)
    k.doors([(-.300, .470)], y0=.255, y1=.79, r=.05, slot="chrome", cup="paint_dark")
    k.hood_lines(.66, 1.20, .48, .42, y=.625)
    k.sills("chrome", .200, .012)
    k.wing_mirrors(.405, .865, "paint")
    k.plates(.350, .508, "TAN LN5", rear_z=.010)
    k.exhaust([-.36, .36], .200, .034)
    cyl((.46, k.top(.46, -1.02) + .006, -1.02), .014, .018, "y", "chrome", 10)                # antena
    sweep([(.46, k.top(.46, -1.02), -1.02), (.47, 1.25, -1.12)], [.005, .003], "chrome", 5)
    rbox((-.28, .800, -.215), (.300, .240, .016), "red", .007, (-13, 0, 0), seg=2)            # ręcznik na oparciu
    for x in (-.36, -.28, -.20):
        rbox((x, .801, -.206), (.034, .238, .006), "white", .002, (-13, 0, 0), seg=1)
    k.boot, k.badge, k.marker = False, None, .520
    return k


def gruz():
    """Złom na kołach: drzwi z innego auta, rdza, zderzak na taśmie, worek zamiast szyby i usiadnięte zawieszenie."""
    k = Car((-.84, .86), .280, rims="steel")
    k.sag = (1.2, -1.6)
    k.body([(-1.38, .775), (-1.31, .805), (-.74, .815), (.50, .800), (1.22, .750), (1.33, .715), (1.38, .680)],
           [(-1.38, .625), (-.95, .680), (.90, .685), (1.38, .635)], y0=.185, waist=.52, crease=.690, r=.042, end_r=.045, h=.020, tum=.06, form=.8, flare=.026,
           bow=(.020, .040), dome=.018, nose=[(.185, .0), (.66, .0), (.70, .016)], stern=[(.185, .0), (.76, .0), (.785, .010)])
    k.cabin([(-1.02, .80), (-.80, 1.110), (-.66, 1.165), (.10, 1.185), (.26, 1.155), (.62, .795)], [(-1.02, .60), (-.6, .635), (.3, .635), (.62, .615)], .800,
            tum=.225, r=.055, h=.022, bow=(.020, .045), barrel=.008)
    k.side_windows([(-.86, -.325), (-.265, .520)], lo=.030, m=.055, r=.016)
    k.screens(m=.066, lo=.028, r=.022)
    # drzwi i błotnik ze szrotu (każdy panel w innym kolorze)
    k.b.patch(rounded(rect(-.255, .262, .455, .84), .025), "x", .2, 1, "primer", .0030)
    k.b.patch([(.540, .05), (1.285, .05), (1.285, .90), (.540, .90)], "x", -.2, -1, "orange", .0030)
    k.b.patch(rounded(rect(-.780, .262, -.255, .84), .025), "x", -.2, -1, "cream", .0030)
    # rdza: placki z ciemniejszym środkiem
    def rust(pts, side=None, d=.0045):
        for q, sl, dd in ((rounded(pts, .03), "rust", d), (rounded(grown(pts, -.020), .025), "interior", d + .0012)):
            if side is None:
                k.b.side(q, sl, dd)
            else:
                k.b.patch(q, "x", side * .2, side * 1.2, sl, dd)
    rust([(-1.36, .22), (-1.14, .24), (-1.16, .42), (-1.27, .50), (-1.37, .40)])
    rust([(-.42, .19), (.12, .19), (.04, .29), (-.12, .25), (-.22, .33), (-.34, .30)])
    rust([(1.20, .22), (1.38, .23), (1.36, .46), (1.25, .38)])
    rust([(-.70, .62), (-.55, .575), (-.45, .66), (-.55, .735), (-.68, .72)], 1)
    rust([(-1.20, .60), (-1.05, .585), (-.98, .68), (-1.12, .72)], -1)
    for pts, l, y in (([(-.42, .74), (-.16, .70), (-.02, .82), (-.20, 1.00), (-.42, .94)], k.b, .5), ([(.10, -.58), (.34, -.53), (.30, -.28), (.12, -.34)], k.c, 1.0)):
        l.patch(rounded(pts, .04), "y", y, 2, "rust", .0045)
        l.patch(rounded(grown(pts, -.022), .035), "y", y, 2, "interior", .0055)
    # worek na śmieci zamiast szyby, taśma na krzyż, pajęczyna na przedniej
    c = k.c
    bag = [(-.885, .815), (-.300, .815), (-.300, 1.120), (-.640, 1.130), (-.760, 1.085)]
    c.side(rounded(bag, .03), "trash", .012, True, .3)
    for i, (z0, y0, z1, y1) in enumerate(((-.80, .86, -.42, 1.08), (-.42, .85, -.74, 1.05), (-.86, .95, -.33, .97))):
        dz, dy = z1 - z0, y1 - y0
        L = math.hypot(dz, dy)
        nz, ny = -dy / L * .014, dz / L * .014
        q = [(z0 - nz, y0 - ny), (z1 - nz, y1 - ny), (z1 + nz, y1 + ny), (z0 + nz, y0 + ny)]
        c.side(q, "tape", .017, True, .3)
    for a in range(9):
        b, L = math.tau * a / 9 + .2, (.17, .12, .21, .13)[a % 4]
        x0, y0, x1, y1 = -.30, .955, -.30 + L * math.cos(b), .955 + L * math.sin(b) * .8
        nx, ny = -math.sin(b) * .0028, math.cos(b) * .0028
        c.patch([(x0 - nx, y0 - ny), (x1, y1), (x0 + nx, y0 + ny)], "z", 0, 3, "white", -.0115)
    for r in (.045, .085):
        ring = circle(-.30, .955, r, 9, .2)
        c.patch(ring, "z", 0, 3, "white", -.0118, hole=grown(ring, -.0035))
    # przód: czarny grill, jedna lampa, druga na taśmie
    k.recess(rounded(rect(-.605, .500, .605, .655), .015), .035, "black", "chrome", .008)
    k.bars(-.33, .33, (.530, .560, .592, .624), "chrome", .009, .010)
    z = k.surf(.50, .578)[0]
    for s in (1, -1):
        rbox((s * .465, .578, z - .012), (.265, .136, .040), "chrome", .016, seg=2)
    rbox((.465, .578, z + .004), (.225, .100, .030), "lens", .014, seg=3)
    cyl((-.465, .578, z + .006), .044, .012, "z", "black", 14)
    for x, y, r in ((-.530, .600, 25), (-.410, .560, -18), (-.510, .545, 60)):               # odłamki
        rbox((x, y, z + .012), (.050, .020, .006), "head", .002, (0, 0, r), seg=1)
    for r in (27, -27):
        rbox((-.465, .578, z + .020), (.320, .028, .006), "tape", .002, (0, 0, r), seg=1)
    # zderzaki: krzywy przód na taśmie i sznurku, tył z innego auta
    o = slab([(-.70, .385, 1.445), (.70, .385, 1.445), (.72, .385, 1.350), (-.72, .385, 1.350)], .120, "chrome", .022)
    o.data.transform(Matrix.Translation((0, 0, .33)) @ Matrix.Rotation(math.radians(5.5), 4, "Y") @ Matrix.Translation((0, 0, -.33)))
    for x, dy in ((.40, -.036), (-.32, .030)):
        rbox((x, .340 + dy, 1.405), (.075, .155, .115), "tape", .012, (0, 0, 6), seg=1)
        rbox((x + .02, .345 + dy, 1.408), (.070, .160, .112), "tape", .012, (0, 0, -9), seg=1)
    slab([(-.70, .400, -1.355), (.70, .400, -1.355), (.67, .400, -1.455), (-.67, .400, -1.455)], .115, "trim", .022)
    rbox((-.36, .343, -1.458), (.30, .050, .010), "white", .004, (0, 0, 2), seg=1)
    text("OUCH", (-.36, .343, -1.4645), .20, "red", "-z", max_h=.040)
    k.taillamp([(.430, .545), (.74, .545), (.74, .665), (.430, .665)])
    k.b.patch(rect(-.68, .572, -.46, .600), "z", k.b.z0 + .1, -3, "tape", .006, True)
    k.boot_lid(.420, .430, (.538, .673), -1.10)
    k.doors([(-.255, .455), (-.780, -.255)], y0=.262, r=.025, slot="black", cup="black", w=.006, d=.0042)
    k.hood_lines(.66, 1.26, .55, .53, y=.70, slot="seam")
    k.wing_mirrors(.420, slot="black")
    rbox((-.735, .895, .440), (.075, .060, .090), "tape", .014, (0, 20, 8), seg=2)             # lusterko trzyma taśma
    k.plates(.47, .480, "RUNS OK", f=False)
    k.exhaust([-.42], .150, .034, "rust", notch=False, out=.05)
    sweep([(-.42, .150, -1.30), (-.42, .260, -1.32)], .006, "grey", 5)
    rbox((0, .935, k.glass_z(0, .935) - .004), (.44, .120, .006), "white", .003, (31, 0, 0), seg=1)
    o = text("FOR SALE", (0, 0, 0), .38, "red", "-z", max_h=.085)
    move(o, (0, .937, k.glass_z(0, .935) - .010), (31, 0, 0))
    # materac na dachu przewiązany sznurkiem
    m = Loft([(-1.02, 1.290), (-.90, 1.325), (.34, 1.325), (.44, 1.285)], [(-1.02, 1.215), (.44, 1.215)], .520, 1.265, r=.035, tum=0, tuck=0, slot="cream", end_r=.035, crown=.012, step=.2)
    for i in range(8):
        z = -.93 + i * .185
        m.patch(rect(-1, z - .010, 1, z + .010), "y", 1.0, 2, "blue", .002)
    for x in (-.36, -.12, .12, .36):
        for i in range(7):
            cyl((x, 1.337, -.84 + i * .185), .012, .010, "y", "primer", 8)
    m.finish()
    for z in (-.62, .06):
        sweep([(-.640, .84, z), (-.555, 1.20, z), (-.528, 1.315, z), (-.500, 1.342, z), (.500, 1.342, z), (.528, 1.315, z), (.555, 1.20, z), (.640, .84, z)], .0085, "orange", 6)
    k.side_text("NO LOWBALLS", .100, .440, .46, "black", .065)
    k.boot, k.badge, k.marker, k.flap = False, None, .600, 0
    return k


def dostawczak():
    """Van hydraulika: przetłoczona paka, rury i drabina na dachu."""
    k = Car((-.90, .95), .295, rims="steel")
    k.body([(-1.52, .830), (.86, .840), (1.24, .770), (1.40, .690), (1.49, .610)], [(-1.52, .690), (-.9, .705), (.9, .705), (1.24, .685), (1.49, .595)], y0=.190,
           waist=.56, crease=.735, flare=.030, form=.9, r=.055, h=.05, tuck=.06, tum=.02, end_r=.055, bow=(.020, .120), dome=.012,
           nose=[(.19, .0), (.26, .026), (.38, .030), (.425, .022), (.455, .002), (.60, .0), (.64, .014)])
    k.cabin([(-1.51, .81), (-1.48, 1.48), (-1.42, 1.525), (.24, 1.550), (.44, 1.520), (1.14, .790)], [(-1.51, .680), (.6, .680), (1.14, .635)], .830, tum=.085,
            r=.080, h=.045, end_r=.045, bow=(.012, .110), barrel=.008)
    k.side_windows([(.130, .800)], lo=.036, m=.070, r=.030)
    k.screens(rear=False, mid=.2, top=1.40, m=.078, lo=.034, r=.045)
    # tylne drzwi: dwie szyby, zawiasy, zamki
    for s in (1, -1):
        k._window(rounded([(s * .070, 1.02), (s * .555, 1.02), (s * .535, 1.38), (s * .070, 1.38)][::s], .035), "z", -1.2, -2)
        for y, x in ((.52, .640), (.93, .632), (1.34, .598)):
            rbox((s * x, y, -1.500), (.060, .052, .040), "trim", .014, seg=2)
            cyl((s * (x + .020), y, -1.518), .011, .070, "y", "chrome", 8)
        rbox((s * .060, .900, k.b.z0 - .008), (.034, .130, .026), "trim", .010, seg=2)
    for l, y0, y1 in ((k.b, .30, .835), (k.c, .825, 1.55)):
        l.patch(rect(-.0045, y0, .0045, y1), "z", -1.2, -2.2, "seam", .0030)
    k.c.patch(rounded(rect(-.625, .70, .625, 1.470), .05), "z", -1.2, -2.2, "seam", .0028, hole=rounded(rect(-.616, .60, .616, 1.461), .045))
    k.b.patch(rect(-.625, .452, .625, .458), "z", -1.2, -2.2, "seam", .0028)
    # przód
    k.recess(rounded([(-.29, .470), (.29, .470), (.33, .615), (-.33, .615)], .030), .050, "black", "trim", .012)
    k.bars(-.31, .31, (.500, .530, .560, .590), "trim", .012, .014)
    k.front(rounded([(-.055, .575), (.055, .575), (0, .515)], .010), "chrome", .010, True, .2, False)
    k.headlamp(rounded([(.375, .485), (.68, .505), (.72, .710), (.455, .650)], [.02, .04, .04, .03]))
    k.front(rect(-1, .05, 1, .405), "trim", .014, True, .30, False)
    k.recess(rounded(rect(-.32, .235, .32, .320), .025), .040, "black", None)
    k.bars(-.31, .31, (.262, .292), "trim", .009, .004)
    k.fog(.480, .280, .034, .004)
    k.rear(rect(-1, .05, 1, .400), "trim", .030, True, .26, False)
    rbox((0, .403, k.b.z0 - .018), (.90, .012, .060), "black", .003, seg=1)
    k.taillamp([(.600, .480), (.82, .480), (.82, .790), (.600, .790)])
    # boki: listwa, szyna przesuwnych drzwi, przetłoczenia paki, wielka niebieska plansza
    k.b.side(rounded(rect(-1.44, .405, 1.20, .475), .010), "trim", .014, True, .4)
    k.b.side(rect(-1.40, .762, .02, .778), "seam", .0035)
    k.b.side(rect(-1.40, .7665, .02, .7735), "chrome", .0050)
    board = rounded(rect(-1.400, .880, .010, 1.440), .045, 4)
    k.c.side(board, "blue", .0040)
    k.c.side(grown(board, -.014), "white", .0052, hole=grown(board, -.022))
    k.side_text("DEEP PIPE", -.695, 1.285, 1.22, "white", .20, k.c, .0068)
    k.side_text("PLUMBING", -.695, 1.080, .86, "yellow", .115, k.c, .0068)
    k.side_text("WE LAY IT RIGHT.", -.695, .945, 1.05, "white", .066, k.c, .0068)
    k.doors([(.055, .860)], y0=.285, y1=.852, r=.045, slot="trim", cup="trim", hy=.105)
    k.b.side(rect(-.640, .30, -.634, .835), "seam", .0030)
    k.c.side(rect(-.640, .825, -.634, .88), "seam", .0030)
    k.hood_lines(1.14, 1.36, .50, .45, y=.690)
    for s in (1, -1):
        x = k.c.x(.80, .95)
        sweep([(s * (x - .02), .900, .850), (s * (x + .080), .905, .850), (s * (x + .085), 1.000, .845)], .012, "trim", 7)
        rbox((s * (x + .095), 1.010, .840), (.095, .215, .070), "trim", .026, (0, -8 * s, 0), seg=3)
        rbox((s * (x + .099), 1.045, .806), (.072, .115, .010), "chrome", .004, (0, -8 * s, 0), seg=1)
        rbox((s * (x + .099), .945, .806), (.072, .055, .010), "chrome", .004, (0, -8 * s, 0), seg=1)
    k.plates(.350, .520, "P1PE")
    k.mudflaps()
    # dach: belki, rury miedziane i stalowe, kolanko, drabina
    for z in (-1.22, -.50, .16):
        rbox((0, 1.622, z), (1.18, .030, .046), "trim", .010, seg=1)
        for s in (1, -1):
            rbox((s * .560, 1.585, z), (.040, .070, .070), "trim", .012, seg=1)
    for x, y, r, sl, a, b in ((.500, 1.682, .045, "chrome", -1.52, .52), (.400, 1.682, .045, "sausage", -1.40, .40), (.300, 1.682, .045, "chrome", -1.46, .46), (.450, 1.762, .042, "sausage", -1.44, .36), (.350, 1.762, .042, "chrome", -1.36, .50)):
        o = lathe([(a, r * .8), (a, r), (b, r), (b, r * .8)], sl, 14, 40, True)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (x, y, 0))
        for e in (a, b):
            cyl((x, y, e), r * .8, .01, "z", "black", 12)
            rbox((x, y, e + (.05 if e < 0 else -.05)), (r * 2.25, r * 2.25, .035), sl, r * .6, seg=2)
    for z in (-1.05, -.05):
        sweep([(.250, 1.630, z), (.255, 1.725, z), (.310, 1.808, z), (.490, 1.808, z), (.548, 1.725, z), (.552, 1.630, z)], .008, "orange", 6)
    for x in (-.120, -.460):
        rbox((x, 1.668, -.50), (.034, .058, 1.96), "yellow", .008, seg=1)
    for i in range(9):
        cyl((-.290, 1.668, -1.36 + i * .215), .014, .33, "x", "yellow", 8)
    for x in (-.120, -.460):
        for z in (-1.485, .485):
            rbox((x, 1.668, z), (.044, .068, .030), "black", .008, seg=1)
    k.end_text("CALL US WHEN IT LEAKS", 0, .660, .96, "blue", .060)
    k.boot, k.badge = False, None
    k.exhaust([-.52], .175, .030, notch=False, out=.03)
    return k


# --- Dziwadła ---------------------------------------------------------------------------------------

def maluch():
    """Mikroauto rozwożące pizzę: kawałek większy niż silnik."""
    k = Car((-.50, .56), .265, .20, rims="five")
    k.body([(-.86, .74), (-.80, .80), (.30, .80), (.72, .72), (.86, .62), (.92, .54)], [(-.86, .560), (-.66, .620), (.45, .625), (.74, .600), (.92, .500)], y0=.165, waist=.48,
           crease=.640, flare=.050, r=.085, end_r=.085, bow=(.070, .130), dome=.010, h=.05,
           nose=[(.165, .0), (.23, .026), (.33, .030), (.375, .022), (.405, .004), (.52, .0), (.56, .012)], stern=[(.165, .0), (.24, .024), (.35, .028), (.40, .02), (.43, .0), (.80, .0)])
    k.cabin([(-.85, .78), (-.82, 1.02), (-.70, 1.200), (-.55, 1.265), (.02, 1.280), (.20, 1.245), (.70, .745)], [(-.85, .550), (-.5, .585), (.25, .585), (.70, .545)], .785, tum=.24, r=.100, h=.055,
            bow=(.050, .110))
    k.side_windows([(-.660, -.330), (-.265, .430)], lo=.034, m=.060, r=.034)
    k.screens(m=.066, lo=.034, r=.050)
    # czarna klamra bezpieczeństwa jak w prawdziwych mikroautach
    k.b.side(rounded([(-.300, .15), (-.215, .15), (-.215, .84), (-.300, .84)], .0), "trim", .0036)
    k.eye(.390, .535, .086, .026)
    k.recess(rounded([(-.17, .410), (.17, .410), (.22, .470), (-.22, .470)], .024), .035, "black", "chrome", .007)
    k.recess(rounded([(-.28, .205), (.28, .205), (.24, .290), (-.24, .290)], .03), .04, "black", None)
    k.bars(-.26, .26, (.232, .262), "trim", .008, .010)
    k.front(circle(0, .560, .036, 20), "chrome", .008, True, .3, False)
    k.front([(-.020, .548), (0, .582), (.020, .548), (0, .558)], "black", .012, False, .3, False)
    k.b.patch(rect(-1, .385, 1, .391), "z", k.b.z1 - .30, 3, "seam", .0025)
    k.eye(.440, .610, .052, .004, slot="hot", ring="trim", sgn=-1)
    k.eye(.440, .490, .040, .004, slot="amber", ring="trim", sgn=-1)
    k.recess(rounded(rect(-.185, .470, .185, .565), .016), .020, "trim", None, sgn=-1)
    k.boot_lid(.330, .440, None, None)
    k.doors([(-.205, .345)], y0=.255, r=.055, lean=-.015)
    k.hood_lines(.56, .80, .37, .33, y=.63)
    k.sills("trim", .205, .012)
    k.wing_mirrors(.375, slot="trim")
    k.plates(.345, .517, "CRUSTY", rear_z=.010)
    k.exhaust([-.30], .190, .032)
    k.side_text("30 MINUTES", .070, .560, .44, "white", .060)
    k.side_text("OR WE CRY", .070, .490, .42, "white", .060)
    k.end_text("HONK FOR EXTRA CHEESE", 0, .330, .56, "white", .044)
    # kawał pizzy na dachu, na stojaku
    rbox((0, 1.300, -.250), (.46, .030, .34), "trim", .012, seg=2)
    for x in (-1, 1):                                                                             # widełki trzymające czubek
        sweep([(x * .150, 1.310, -.250), (x * .135, 1.375, -.250), (x * .072, 1.440, -.250), (x * .118, 1.520, -.250)], .015, "chrome", 8)
    def slice_at(pts, z0, z1, sl):
        return prism(pts, "z", z0, z1, sl)
    tip, L, R = (0, 1.320), (-.330, 1.830), (.330, 1.830)
    o = slice_at(rounded([tip, R, L], .035), -.300, -.200, "cream")
    for z, sg in ((-.300, -1), (-.200, 1)):                                                     # sos i ser po obu stronach
        a = z if sg > 0 else z - .012
        slice_at(rounded(grown([tip, R, L], -.022), .03), a, a + .012, "red")
        slice_at(rounded(grown([tip, R, L], -.040), .03), a - (.010 if sg < 0 else 0), a + .012 + (.010 if sg > 0 else 0), "mustard")
        zz = z + sg * .024
        for x, y, r in ((-.115, 1.730, .058), (.110, 1.720, .060), (.005, 1.605, .056), (-.055, 1.490, .046), (.215, 1.782, .036)):
            cyl((x, y, zz), r, .016, "z", "hot", 18)
            for a_, q in ((.6, .5), (2.4, .55), (4.4, .45)):
                cyl((x + r * q * math.cos(a_), y + r * q * math.sin(a_), zz + sg * .009), r * .13, .003, "z", "rust", 6)
        for x, y in ((.055, 1.490), (-.020, 1.775), (-.205, 1.775), (.070, 1.810)):               # bazylia
            o = cyl((0, 0, 0), .024, .006, "z", "green", 10)
            o.data.transform(Matrix.Diagonal((1.5, 1, .7, 1)))
            move(o, (x, y, zz + sg * .004), (0, 0, 40 * x * 10))
    crust = sweep([(-.372, 1.835, -.250), (-.20, 1.860, -.250), (0, 1.868, -.250), (.20, 1.860, -.250), (.372, 1.835, -.250)], [.050, .070, .074, .070, .050], "bun", 14)
    for x, y, h in ((-.045, 1.500, .055), (.030, 1.440, .065), (.0, 1.365, .050)):             # ciągnący się ser
        sweep([(x, y, -.186), (x, y - h * .6, -.180), (x, y - h, -.182)], [.016, .011, .017], "mustard", 8)
        sweep([(-x, y, -.314), (-x, y - h * .6, -.320), (-x, y - h, -.318)], [.016, .011, .017], "mustard", 8)
    k.boot, k.badge, k.flap, k.marker = False, None, 0, None
    return k


def kamper():
    """Hipisowski ogórek: dwa kolory, firanki, podnoszony dach i kwiatki."""
    k = Car((-.86, .90), .290, rims="hubcap")
    k.body([(-1.48, .790), (1.16, .795), (1.38, .770), (1.46, .720)], [(-1.48, .610), (-1.10, .675), (1.00, .680), (1.30, .640), (1.46, .535)], y0=.185, waist=.52, crease=.665, r=.030, h=.05,
           tuck=.09, tum=.03, end_r=.090, form=.6, flare=.034, bow=(.060, .150), dome=0, step=.14,
           nose=[(.185, .0), (.30, .020), (.50, .042), (.72, .030)], stern=[(.185, .0), (.40, .010), (.80, .0)])
    k.cabin([(-1.47, .77), (-1.43, 1.12), (-1.33, 1.300), (-1.18, 1.360), (1.00, 1.375), (1.16, 1.335), (1.27, 1.200), (1.435, .770)], [(-1.47, .605), (-1.10, .665), (1.00, .665), (1.435, .555)], .800,
            slot="white", tum=.135, r=.110, h=.055, end_r=.080, bow=(.055, .140), crown=.030, step=.16)
    c = k.c
    k.side_windows([(-1.190, -.800), (-.735, -.345), (-.280, .110), (.175, .560), (.640, .985)], lo=.075, m=.150, r=.045, pillar=None)
    k.screens(m=.070, lo=.065, top=1.215, split=True, r=.055)
    # firanki w środkowych oknach: widać je przez szybę
    for poly in k.side_polys[:4]:
        a, b, y0, y1 = min(z for z, _ in poly), max(z for z, _ in poly), min(y for _, y in poly), max(y for _, y in poly)
        w = b - a
        for pts in ([(a + .004, y1 - .006), (a + w * .46, y1 - .006), (a + w * .20, y0 + .10), (a + w * .24, y0 + .006), (a + .004, y0 + .006)],
                    [(b - .004, y1 - .006), (b - w * .46, y1 - .006), (b - w * .20, y0 + .10), (b - w * .24, y0 + .006), (b - .004, y0 + .006)][::-1]):
            c.side(rounded(pts, .02), "orange", -.0085, inner=.3)
    # chromowana linia i biały dziób w kształcie litery V
    k.b.side(rect(-2, .752, 1.22, .770), "chrome", .009, True, .3)
    v = [(-.60, .84), (.60, .84), (.52, .735), (.245, .575), (.110, .420), (0, .372), (-.110, .420), (-.245, .575), (-.52, .735)]
    k.front(rounded(v, .05), "white", .0040, False, .40, False)
    k.b.patch(grown(rounded(v, .05), .012), "z", k.b.z1 - .40, 3, "chrome", .008, True, hole=rounded(v, .05))
    zf = k.surf(0, .600)[0]
    # wielki znaczek: pacyfa
    o = lathe([(0, .118), (.010, .124), (.016, .120), (.016, .104), (0, .102)], "chrome", 28, 45, True)
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
    move(o, (0, .600, zf - .004))
    for a, h in ((0, .110), (180, .110), (135, .110), (-135, .110)):
        b = math.radians(a)
        rbox((math.sin(b) * h / 2, .600 + math.cos(b) * h / 2, zf + .005), (.018, h, .014), "chrome", .004, (0, 0, -a), seg=1)
    k.eye(.435, .520, .082, .032)
    for s in (1, -1):
        z = k.surf(.450, .660)[0]
        dome((s * .450, .672, z - .002), .030, .030, 1, "amber", 14, 4)
    # zderzaki z rurki
    for sg, z in ((1, 1.560), (-1, -1.555)):
        path = [(x, .300, sg * (abs(z) - .15 * abs(x / .68) ** 2.6)) for x in [-.68 + 1.36 * i / 14 for i in range(15)]]
        strip([(x, y, zz, .9 * (x / .68) ** 3, sg * (1 - .6 * abs(x / .68) ** 3)) for x, y, zz in path], .085, .024, "white", .4)
        for x in (.30, -.30):
            rbox((x, .300, sg * (abs(z) + .006)), (.050, .130, .040), "chrome", .018, seg=3)
            rbox((x, .30, sg * (abs(z) - .10)), (.05, .04, .20), "trim", .01, seg=1)
    # tył
    for s in (1, -1):
        for y, sl, r in ((.565, "hot", .046), (.470, "amber", .034)):
            z = k.surf(.490, y, -1)[0]
            cyl((s * .490, y, z - .004), r * 1.2, .022, "z", "chrome", 18)
            dome((s * .490, y, z - .014), r, .022, -1, sl, 16, 4)
        for i in range(6):                                                             # skrzela silnika
            k.b.side(rounded(rect(-1.330 + i * .030, .690, -1.316 + i * .030, .742), .005), "black", .0035)
    k.b.patch(rounded(rect(-.33, .30, .33, .735), .06, 4), "z", -1.1, -3, "seam", .0028, hole=rounded(rect(-.322, .308, .322, .727), .055, 4))
    k.plates(.300, .420, "NAM4STE", f=False)
    k.end_text("NO GAS, NO REGRETS", 0, .600, .52, "white", .050)
    zf = 1.560
    rbox((0, .300, zf + .018), (.300, .088, .012), "trim", .005, seg=1)
    rbox((0, .300, zf + .023), (.280, .072, .010), "white", .004, seg=1)
    text("NAM4STE", (0, .300, zf + .0295), .22, "black", "+z", max_h=.045)
    k.doors([(.600, 1.020)], y0=.250, y1=.79, r=.06, slot="chrome", cup="paint_dark", hy=.135)
    k.b.side(rect(-.330, .25, -.324, .78), "seam", .0030)
    k.b.side(rect(.140, .25, .146, .78), "seam", .0030)
    k.b.side(rect(-.330, .25, .146, .256), "seam", .0030)
    # kwiaty na burtach
    def flower(z, y, r, petal, mid, sides=(1, -1)):
        for s in sides:
            for i in range(6):
                a = math.tau * i / 6 + .3
                k.b.patch(circle(z + r * .62 * math.cos(a), y + r * .62 * math.sin(a), r * .40, 10), "x", s * .3, s * 1.2, petal, .0040)
            k.b.patch(circle(z, y, r * .34, 12), "x", s * .3, s * 1.2, mid, .0058)
    flower(-.100, .505, .115, "yellow", "orange")
    flower(.360, .610, .070, "white", "yellow")
    flower(-1.270, .500, .075, "white", "red")
    flower(-.460, .640, .060, "orange", "white")
    k.side_text("MIND YOUR BUSINESS", -.085, .290, .74, "white", .046)
    for s in (1, -1):
        x = k.c.x(1.03, .95)
        sweep([(s * (x - .02), .870, 1.045), (s * (x + .075), .900, 1.070), (s * (x + .100), .985, 1.070)], .009, "chrome", 6)
        o = lathe([(-.010, .062), (.006, .066), (.024, .040), (.030, .004)], "chrome", 18, 50)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * (x + .105), 1.030, 1.075))
    # podnoszony dach: skośny namiot w paski i biała klapa
    ys = k.top(0, -.2, c) - .010
    za, zb, w = -1.02, .62, .430
    n = 12
    for i in range(n):
        z0, z1 = za + (zb - za) * i / n, za + (zb - za) * (i + 1) / n
        h = lambda z: .035 + .270 * (z - za) / (zb - za)
        sl = ("orange", "cream")[i % 2]
        for s in (1, -1):
            q = [(s * w, ys, z0), (s * w, ys, z1), (s * (w + .012), ys + h(z1), z1), (s * (w + .012), ys + h(z0), z0)]
            mk("tent", q + [(x - s * .02, y, z) for x, y, z in q], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], sl)
    for i in range(8):
        x0, x1 = -w + 2 * w * i / 8, -w + 2 * w * (i + 1) / 8
        rbox(((x0 + x1) / 2, ys + .152, zb), (x1 - x0, .305, .016), ("orange", "cream")[i % 2], 0)
    for s in (1, -1):
        rbox((s * .20, ys + .165, zb + .009), (.170, .130, .008), "glass", .003, seg=1)
        tube([(s * .20 + a, ys + .165 + b, zb + .014) for a, b in rounded(rect(-.090, -.070, .090, .070), .02)], .006, "white", 5)
    slab([(-w - .045, ys + .355, zb + .050), (w + .045, ys + .355, zb + .050), (w + .045, ys + .070, za - .040), (-w - .045, ys + .070, za - .040)], .050, "white", .020)
    slab([(-.30, ys + .372, zb - .060), (.30, ys + .372, zb - .060), (.30, ys + .160, za + .420), (-.30, ys + .160, za + .420)], .030, "paint", .010)
    k.boot, k.badge, k.marker, k.flap = False, None, None, 0
    k.lips = True
    return k


def elektryk():
    """Stalowy trójkąt przyszłości: panele na wcisk i kuloodporna szyba po prezentacji."""
    k = Car((-.92, .96), .340, .26, rims="turbine")
    k.lips = False
    k.body([(-1.58, .900), (1.02, .865), (1.46, .800)], [(-1.58, .690), (1.10, .690), (1.46, .610)], y0=.300, waist=.690, slot="chrome", r=.010, end_r=.012, h=.004, tuck=.16, tum=.18, crown=.004, r_bot=.010,
           form=0, flare=0, dome=0, bow=(.0, .06), step=.4)
    k.cabin([(-1.57, .895), (.12, 1.345), (1.10, .860)], [(-1.57, .640), (.12, .600), (1.10, .610)], .880, slot="chrome", tum=.42, r=.010, h=.004, end_r=.012, bow=(0, .05), barrel=0, crown=.006, step=.4)
    c = k.c
    # szyby: jedna wielka przednia i trapezy z boku
    k._window([(-.505, .885), (.505, .885), (.395, 1.290), (-.395, 1.290)], "z", .12, 3, trim=.010)
    k._on_glass(1, .1, .885, 1.29, .5)
    for s in (1, -1):
        k._window([(-.820, .925), (.900, .925), (.170, 1.265), (.040, 1.265)], "x", s * .2, s * 1.2, trim=.010)
        c.patch(rect(.020, .92, .050, 1.28), "x", s * .2, s * 1.2, "trim", .004)
        c.patch([(-.380, .92), (-.360, .92), (-.360, 1.100), (-.380, 1.092)], "x", s * .2, s * 1.2, "trim", .004)
        for z0, y0, rr in ((.330, 1.040, .085), (-.190, 1.050, .075)):                    # efekt pokazu "niezniszczalnych" szyb
            for i in range(11):
                b, L = math.tau * i / 11 + .3, rr * (1, .7, 1.15, .8)[i % 4]
                nz, ny = -math.sin(b) * .0026, math.cos(b) * .0026
                c.patch([(z0 - nz, y0 - ny), (z0 + L * math.cos(b), y0 + L * math.sin(b)), (z0 + nz, y0 + ny)], "x", s * .2, s * 1.2, "white", -.0112)
            for r in (.026, .050):
                ring = circle(z0, y0, r, 11, .3)
                c.patch(ring, "x", s * .2, s * 1.2, "white", -.0114, hole=grown(ring, -.0030))
            c.patch(circle(z0, y0, .011, 10), "x", s * .2, s * 1.2, "black", -.0100)
    # listwy świetlne przez całą szerokość
    k.b.patch(rect(-1, .752, 1, .775), "z", 1.20, 3, "black", .004)
    k.b.patch(rect(-.66, .757, .66, .770), "z", 1.20, 3, "lens", .008)
    k.b.patch(rect(-1, .820, 1, .852), "z", -1.45, -3, "black", .004)
    k.b.patch(rect(-.66, .828, .66, .845), "z", -1.45, -3, "hot", .008)
    k.b.patch(rect(-1, .05, 1, .520), "z", 1.24, 3, "trim", .010, True)
    k.b.patch(rect(-1, .05, 1, .500), "z", -1.42, -3, "trim", .010, True)
    for s in (1, -1):
        z = k.surf(.47, .430)[0] + .012
        for x in (.40, .50):
            rbox((s * x, .430, z), (.080, .040, .020), "lens", .006, seg=1)
    # kanciaste nadkola
    R = k.r + k.gap
    for z in k.wz:
        q = [(z - R - .115, .20), (z - R - .085, .46), (z - R * .52, .3 + R + .075), (z + R * .52, .3 + R + .075), (z + R + .085, .46), (z + R + .115, .20)]
        k.b.side(q, "trim", .014, True, .4)
        k.b.arches = k.b.arches
    k.b.side(rect(-.62, .05, .66, .395), "trim", .012, True, .4)
    # szpary paneli, klapa bagażnika z żaluzją, zero klamek
    for z in (.545, -.350, -1.18):
        k.b.side([(z, .39), (z + .008, .39), (z + .004, .90), (z - .004, .90)], "seam", .0035)
    for z in (.545, -.350):
        c.side([(z - .003, .86), (z + .004, .86), (z + .004, .925), (z - .003, .925)], "seam", .0035)
    k.b.patch(rect(-.575, .505, -.568, .815), "z", -1.4, -3, "seam", .0035)
    k.b.patch(rect(.568, .505, .575, .815), "z", -1.4, -3, "seam", .0035)
    for i in range(13):                                                                     # roleta paki
        z = -1.50 + i * .058
        c.patch(rect(-.46 + i * .004, z, .46 - i * .004, z + .040), "y", .7, 2, "grey", .004)
    k.b.patch([(-.62, 1.06), (.62, 1.06), (.60, 1.068), (-.60, 1.068)], "y", .6, 2, "seam", .003)
    k.end_text("TRI4NGL3", 0, .665, .74, "black", .085)
    k.end_text("PANEL GAPS INCLUDED", 0, .575, .60, "black", .040)
    k.side_text("FULL SELF-CRASHING", .100, .620, .74, "black", .056)
    k.end_text("B3TA", 0, .640, .24, "black", .070, sgn=1)
    k.wing_mirrors(.700, .945, "trim")
    k.plates(.40, .400, "B3TA", f=False)
    k.boot, k.badge, k.marker, k.flap = False, None, None, 0
    # taśma na odklejającym się panelu
    k.b.patch([(-1.34, .60), (-1.10, .66), (-1.11, .70), (-1.35, .64)], "x", .3, 1.2, "tape", .006, True)
    k.b.patch([(-1.12, .56), (-1.07, .56), (-1.12, .76), (-1.17, .76)], "x", .3, 1.2, "tape", .009, True)
    return k


def hotrod():
    """Hot rod 1932: goły silnik, płomienie, wielkie tylne koła."""
    k = Car((-.78, .98), .345, .32, rims="five", x=.640)
    k.fw = (.262, .190, .600)
    k.lips, k.marker, k.flap, k.arch_depth, k.boot, k.badge = False, None, 0, .02, False, None
    k.body([(-1.26, .580), (-1.18, .770), (-1.02, .880), (-.70, .930), (.26, .935), (.42, .900)], [(-1.26, .330), (-1.02, .430), (-.50, .500), (.10, .500), (.42, .455)], y0=.330, waist=.66, r=.085, h=.06, end_r=.05,
           crown=.035, form=0, flare=0, dome=0, tuck=.10, tum=.06, bow=(.060, .030), step=.10, barrel=.016)
    k.cabin([(-1.00, .880), (-.86, 1.110), (-.72, 1.190), (.02, 1.205), (.16, 1.180), (.36, .920)], [(-1.00, .41), (-.5, .470), (.36, .440)], .925, tum=.20, r=.075, h=.045, bow=(.045, .035), barrel=.012)
    k.side_windows([(-.660, .150)], lo=.030, m=.055, r=.030)
    k.screens(m=.060, lo=.030, top=1.135, r=.030, split=True)
    k.doors([(-.560, .210)], y0=.400, y1=.935, r=.06, slot="chrome", cup="paint_dark", hy=.115)
    # błotniki tylne
    for s in (1, -1):
        pontoon(s, -.78, .345, k.r + .030, lambda t: k.r + .075 + .025 * math.sin(math.pi * t), .30, .830, "paint", .72, a0=4, a1=184, taper=lambda t: .05 * max(0, .15 - t) / .15 + .05 * max(0, t - .85) / .15)
        # rama, resory, drążki
        sweep([(s * .300, .395, -1.15), (s * .330, .365, -.30), (s * .290, .355, .55), (s * .230, .345, 1.10), (s * .215, .385, 1.240)], .034, "trim", 8)
        sweep([(s * .420, .330, .10), (s * .470, .300, .92)], .014, "chrome", 7)
        cyl((s * .330, .470, .955), .024, .230, "y", "chrome", 10)
        for i in range(6):
            o = lathe([(-.006, .036), (.006, .036), (.006, .026), (-.006, .026)], "red", 12, 40, True)
            o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
            move(o, (s * .330, .405 + i * .028, .955))
        cyl((s * .490, .262, .98), .055, .060, "x", "chrome", 14)
    cyl((0, .262, .98), .030, .98, "x", "chrome", 10)
    # chłodnica: chromowana skorupa z żeberkami
    sh = Loft([(1.100, .830), (1.130, .860), (1.215, .850), (1.240, .820)], [(1.10, .400), (1.24, .420)], [(1.10, .185), (1.17, .205), (1.24, .180)], .60, r=.060, tum=.05, tuck=.16, slot="chrome", end_r=.020, h=.01, crown=.030, step=.05)
    sh.finish()
    q = rounded([(-.105, .455), (.105, .455), (.150, .800), (-.150, .800)], .05, 4)
    c = prism(q, "z", 1.215, 1.40, "black")
    boolean(sh.ob, c, "DIFFERENCE")
    drop(c)
    for i in range(-5, 6):
        x = i * .023
        sweep([(x * .78, .460, 1.226), (x * 1.08, .800 - .004 * abs(i), 1.226)], .005, "chrome", 5)
    cyl((0, .890, 1.170), .024, .030, "y", "chrome", 12)
    for s in (1, -1):                                                                          # lampy na wspornikach
        sweep([(s * .200, .600, 1.140), (s * .330, .640, 1.180)], .013, "chrome", 7)
        o = lathe([(-.130, .006), (-.110, .044), (-.040, .080), (.010, .088), (.020, .084), (.012, .072)], "chrome", 20, 50)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * .345, .665, 1.230))
        dome((s * .345, .665, 1.236), .074, .026, 1, "lens", 20, 4)
    # silnik V8: blok, głowice, kolektory-piszczałki, sprężarka z trzema gardłami
    rbox((0, .560, .760), (.300, .250, .560), "grey", .024, seg=2)
    rbox((0, .690, .760), (.200, .060, .500), "chrome", .014, seg=1)
    for s in (1, -1):
        o = rbox((0, 0, 0), (.110, .150, .540), "grey", .016, seg=1)
        move(o, (s * .160, .665, .760), (0, 0, -34 * s))
        o = rbox((0, 0, 0), (.120, .046, .520), "red", .018, seg=2)
        move(o, (s * .215, .742, .760), (0, 0, -34 * s))
        for i in range(4):
            z = .560 + i * .130
            sweep([(s * .225, .600, z), (s * .310, .565, z - .010), (s * .370, .600, z - .050), (s * .420, .730, z - .090), (s * .450, .850, z - .120)], [.024, .024, .024, .025, .028], "chrome", 9)
            cyl((s * .4515, .856, z - .1215), .022, .006, "y", "black", 10)
            sweep([(s * .150, .775, z), (s * .110, .850, z)], .006, "hot", 5)
    rbox((0, .800, .760), (.230, .150, .440), "chrome", .030, seg=2)
    for i in range(8):
        rbox((0, .806, .590 + i * .048), (.244, .124, .014), "grey", .005, seg=1)
    for yy, r in ((.810, .052), (.590, .062)):
        o = lathe([(-.018, .004), (-.018, r), (-.010, r * .9), (.010, r * .9), (.018, r), (.018, r * .6), (.008, r * .5), (.022, r * .24), (.022, .004)], "chrome", 20, 35)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (0, yy, 1.060))
    tube([(.053 * math.cos(a), .810 + .053 * math.sin(a), 1.060) for a in [math.pi * i / 8 for i in range(9)]] + [(.063 * math.cos(a), .590 + .063 * math.sin(a), 1.060) for a in [math.pi + math.pi * i / 8 for i in range(9)]], .009, "black", 6)
    for z in (.640, .760, .880):                                                               # trąbki
        for s in (1, -1):
            o = lathe([(0, .030), (.090, .034), (.120, .050), (.126, .046), (.100, .028), (.02, .024)], "chrome", 16, 50, True)
            o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
            move(o, (s * .058, .865, z))
            cyl((s * .058, .885, z), .026, .006, "y", "black", 12)
    # płomienie na burtach i kabinie
    def tongue(z0, y0, L, h, sl, d, l=None):
        z1 = z0 - L
        pts = [(z0, y0 - h), (z0, y0 + h)]
        up = [(z0 - L * t, y0 + h * (1 - t) ** .7 + .030 * math.sin(math.pi * t)) for t in (.2, .4, .6, .8)]
        dn = [(z0 - L * t, y0 - h * (1 - t) ** .9 + .030 * math.sin(math.pi * t)) for t in (.8, .6, .4, .2)]
        (l or k.b).side([pts[0], pts[1]] + up + [(z1, y0 + .012)] + dn, sl, d, inner=.15)
    for y, L, h in ((.450, .60, .045), (.560, .82, .055), (.680, .98, .060), (.800, .86, .055), (.885, .56, .030)):
        tongue(.420, y, L, h, "red", .0036)
        tongue(.420, y, L * .80, h * .74, "orange", .0046)
        tongue(.420, y, L * .55, h * .48, "yellow", .0056)
    k.b.side(rect(.330, .36, .60, .93), "red", .0032, inner=.15)
    # tył: okrągłe lampy, tablica, zbiornik
    for s in (1, -1):
        z = -1.140
        cyl((s * .560, .640, z - .020), .046, .050, "z", "chrome", 18)
        dome((s * .560, .640, z - .044), .038, .020, -1, "hot", 16, 4)
    o = lathe([(-.300, .010), (-.290, .090), (-.250, .110), (.250, .110), (.290, .090), (.300, .010)], "chrome", 22, 45)
    move(o, (0, .440, -1.330))
    for x in (-.16, .16):
        o = lathe([(-.016, .116), (.016, .116), (.016, .108), (-.016, .108)], "trim", 22, 45, True)
        move(o, (x, .440, -1.330))
    k.plates(.3, .640, "GR4NDPA", f=False)
    k.wing_mirrors(.250, .985, "chrome")
    k.end_text("BORN TO BE MILD", 0, .785, .50, "white", .050)
    cyl((0, .345, -.78), .040, 1.10, "x", "chrome", 10)
    cyl((0, .345, -.78), .110, .160, "x", "chrome", 16)
    return k


def limuzyna():
    """Wypożyczona limuzyna po weselu: puszki na sznurku i napis na szybie."""
    k = Car((-1.26, 1.28), .290, rims="multi")
    k.body([(-1.94, .750), (-1.84, .800), (-1.30, .825), (.86, .800), (1.52, .735), (1.74, .665), (1.84, .600)],
           [(-1.94, .590), (-1.60, .665), (-1.10, .685), (1.05, .685), (1.55, .665), (1.84, .580)], y0=.165, waist=.50, crease=.665, flare=.038, r=.070, end_r=.070, bow=(.065, .115), dome=.016,
           nose=[(.165, .0), (.24, .026), (.34, .030), (.395, .026), (.425, .004), (.56, .0), (.60, .012)], stern=[(.165, .0), (.25, .026), (.36, .030), (.405, .026), (.435, .004), (.66, .0), (.76, .014)])
    k.cabin([(-1.50, .805), (-1.12, 1.130), (-.92, 1.185), (.30, 1.190), (.52, 1.170), (1.08, .785)], [(-1.50, .60), (-1.0, .635), (.70, .635), (1.08, .615)], .800, tum=.28, r=.080, h=.05)
    k.side_windows([(-1.360, -.980), (-.925, -.560), (-.510, -.145), (-.095, .270), (.320, .940)], lo=.030, m=.056)
    k.screens(m=.068, lo=.028)
    k.b.side(rect(-1.80, .470, 1.70, .490), "chrome", .010, True, .4)
    k.sill_strip(-1.42, .92)
    k.sills("chrome", .200, .010)
    # dostojny pionowy grill z ozdobą
    k.recess(rounded([(-.190, .420), (.190, .420), (.205, .625), (-.205, .625)], .020), .050, "black", "chrome", .015)
    k.slats([i * .030 for i in range(-5, 6)], .428, .618, "chrome", .010, .008)
    z = k.b.z1
    y = k.top(0, 1.68)
    cyl((0, y + .006, 1.68), .024, .014, "y", "chrome", 14)
    sweep([(0, y, 1.68), (0, y + .045, 1.685), (0, y + .075, 1.710)], [.013, .010, .014], "chrome", 8)      # figurka ze skrzydłami
    for a in (-1, 1):
        sweep([(0, y + .050, 1.685), (a * .026, y + .070, 1.660), (a * .050, y + .088, 1.610)], [.010, .012, .003], "chrome", 6)
    k.headlamp(rounded([(.265, .475), (.66, .490), (.68, .590), (.290, .590)], [.02, .03, .03, .02]))
    k.recess(rounded([(-.36, .205), (.36, .205), (.32, .290), (-.32, .290)], .03), .045, "black", None)
    k.bars(-.34, .34, (.230, .262), "chrome", .009, .010)
    k.fog(.490, .250, .030, .004)
    k.b.patch(rect(-1, .405, 1, .411), "z", k.b.z1 - .32, 3, "seam", .0025)
    k.taillamp([(.300, .560), (.80, .560), (.80, .660), (.300, .660)])
    k.recess(rounded(rect(-.200, .445, .200, .545), .018), .022, "trim", None, sgn=-1)
    k.rear(rect(-1, .05, 1, .190), "trim", .010, True, .30, False)
    k.b.patch(rect(-1, .418, 1, .424), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.boot_lid(.496, .430, (.548, 2), -1.560)
    k.doors([(.300, .890), (-1.365, -.905)], y0=.262, slot="chrome", cup="paint_dark", lean=-.010)
    k.hood_lines(1.08, 1.70, .50, .43, y=.60)
    k.wing_mirrors(.860, slot="paint")
    k.plates(.348, .495, "R3NTED", rear_z=.012)
    k.exhaust([-.40, .40], .195, .032)
    k.sunroof(-.62, -.10, .34)
    k.side_text("PROM NIGHT REGRETS", -.300, .575, 1.00, "mustard", .066)
    # po weselu: napis na tylnej szybie, wstążka i puszki
    for t, y, w in (("JUST", 1.040, .22), ("DIVORCED", .955, .56)):
        k.end_text(t, 0, y, w, "white", .062, loft=k.c, d=.004)
    for s in (1, -1):                                       # kokarda na bagażniku
        yb = k.top(0, -1.72)
        for a, r in ((0, .075), (1, .060)):
            o = lathe([(.020 * math.sin(t), r + .020 * math.cos(t)) for t in [math.tau * i / 8 for i in range(8)]], "red", 16, 60, True)
            o.data.transform(Matrix.Diagonal((1.6, 1, .62, 1)))
            move(o, (s * (.075 + a * .010), yb + .050 + a * .018, -1.72), (0, 72 * s, 24 * s))
        sweep([(s * .010, yb + .030, -1.72), (s * .060, yb + .016, -1.80), (s * .085, yb - .010, -1.90)], [.018, .020, .012], "red", 6)
    dome((0, 0, 0), .040, .036, 1, "red", 12, 4).data.transform(Matrix.Translation(to_bl((0, k.top(0, -1.72) + .035, -1.72))) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    for i, (x, zz, sl, a) in enumerate(((-.24, -2.150, "chrome", 20), (-.08, -2.225, "red", -35), (.09, -2.140, "green", 62), (.25, -2.210, "chrome", -12))):
        sweep([(x * .45, .200, -1.930), (x * .75, .075, -2.02), (x, .052, zz + .05)], .005, "cream", 5)
        parts = [cyl((0, 0, 0), .046, .110, "x", sl, 14)] + [cyl((e * .054, 0, 0), .047, .008, "x", "chrome", 14) for e in (1, -1)] + [cyl((0, 0, 0), .0468, .050, "x", "white", 14)]
        for o in parts:
            move(o, (x, .050, zz), (0, a, 0))
    for s in (1, -1):                                       # proporczyki
        y = k.top(.52, 1.46)
        cyl((s * .52, y + .080, 1.46), .005, .170, "y", "chrome", 6)
        slab([(s * .52 - .002, y + .160, 1.455), (s * .52 + .002, y + .160, 1.455), (s * .52 + .014, y + .150, 1.340), (s * .52 + .010, y + .150, 1.340)], .070, "red", .001)
    k.boot, k.badge, k.marker = False, None, .600
    k.flap = -1.620
    return k


def szkolny():
    """Krótki autobus szkolny: składany STOP, błyskające lampy i dzieci, których nikt nie odbiera."""
    k = Car((-1.02, 1.16), .325, .24, rims="steel", x=.575)
    k.tail, k.boot, k.badge, k.flap, k.marker, k.lips, k.arch_depth = -1.80, False, None, 0, None, False, .06
    k.body([(.78, .930), (1.10, .915), (1.52, .865), (1.66, .800), (1.70, .740)], [(.78, .560), (1.20, .520), (1.70, .400)], y0=.330, waist=.64, slot="yellow", r=.085, end_r=.060, h=.05,
           form=.0, flare=0, crown=.030, dome=.0, bow=(0, .055), tuck=.05, tum=.10, step=.10, barrel=.010)
    k.cabin([(-1.80, 1.545), (-1.72, 1.640), (.62, 1.655), (.78, 1.600), (.90, .930)], [(-1.80, .695), (.60, .700), (.90, .640)], .560, slot="yellow", tum=.045, r=.115, h=.045, end_r=.040, bow=(.012, .050),
            crown=.035, barrel=.004, step=.22)
    c = k.c
    c.arches, c.depth = [(k.wz[0], k.r + k.gap)], .30
    c._cut(c.ob, "trim")
    # okna: rząd uchylnych szybek, przednia dzielona
    for i in range(6):
        z0 = -1.665 + i * .335
        for s in (1, -1):
            k._window(rounded(rect(z0, 1.080, z0 + .285, 1.375), .022), "x", s * .2, s * 1.2, trim=.012)
        c.side(rect(z0, 1.218, z0 + .285, 1.230), "trim", .003)
    k.screens(rear=False, mid=.5, m=.085, lo=.435, top=1.455, split=True, r=.040)
    for s in (1, -1):
        k._window(rounded([(s * .10, 1.10), (s * .52, 1.10), (s * .50, 1.40), (s * .10, 1.40)][::s], .03), "z", -1.4, -3, trim=.012)
    # czarne pasy, napisy
    for y0, y1 in ((.560, .580), (.760, .790), (.985, 1.008)):
        c.side(rect(-1.755, y0, .780, y1), "black", .0080, True, .3)
        c.patch(rect(-.69, y0, .69, y1), "z", -1.6, -3, "black", .0080, True)
    k.side_text("SKOOL DISTRICT 69", -.530, .885, 1.36, "black", .105, c)
    k.side_text("NOT MY KIDS", .270, .675, .52, "black", .062, c)
    c.patch(rounded(rect(-.36, 1.500, .36, 1.600), .02), "z", .5, 3, "yellow", .010, True)
    k.end_text("SKOOL BUS", 0, 1.550, .60, "black", .072, sgn=1, loft=c, d=.0125)
    k.end_text("SKOOL BUS", 0, 1.510, .60, "black", .072, loft=c)
    k.end_text("IF YOU CAN READ THIS, HELP", 0, .885, .96, "black", .062, loft=c)
    c.patch(rounded(rect(-.32, .600, .32, 1.455), .03), "z", -1.6, -3, "seam", .0032, hole=rounded(rect(-.313, .607, .313, 1.448), .027))
    rbox((.250, 1.040, -1.812), (.030, .090, .026), "chrome", .010, seg=2)
    # lampy ostrzegawcze w rogach dachu
    for z, sg in ((c.z0, -1), (.800, 1)):
        for s in (1, -1):
            for x, sl in ((.560, "beacon_red"), (.440, "amber")):
                zz = z + sg * (.012 if sg < 0 else -.012)
                cyl((s * x, 1.530, zz), .052, .040, "z", "black", 18)
                dome((s * x, 1.530, zz + sg * .018), .042, .020, sg, sl, 16, 4)
    # znak STOP na ramieniu
    x = c.x(.30, .88)
    rbox((x + .015, .860, .600), (.030, .080, .050), "trim", .008, seg=1)
    for sg in (1, -1):
        prism(circle(x + .165, .860, .108, 8, math.pi / 8), "z", .600 + (.004 if sg > 0 else -.010), .600 + (.010 if sg > 0 else -.004), "white")
        prism(circle(x + .165, .860, .098, 8, math.pi / 8), "z", .600 + (.009 if sg > 0 else -.0125), .600 + (.0125 if sg > 0 else -.009), "red")
        text("STOP", (x + .165, .860, .600 + sg * .0135), .150, "white", "+z" if sg > 0 else "-z", max_h=.055)
        for y in (.935, .785):
            dome((x + .165, y, .600 + sg * .012), .013, .010, sg, "beacon_red", 10, 3)
    rbox((x + .045, .860, .600), (.070, .022, .010), "trim", .003, seg=1)
    # drzwi harmonijkowe po prawej
    for z0 in (.405, .580):
        k._window(rounded(rect(z0 + .012, .640, z0 + .150, 1.400), .02), "x", -.2, -1.2, trim=.012)
    # błotniki, maska, grill, lampy
    for s in (1, -1):
        pontoon(s, k.wz[1], .325, k.r + .040, lambda t: k.r + .115 - .02 * t, .300, .725, "yellow", .70, a0=2, a1=182, taper=lambda t: .10 * max(0, .18 - t) / .18)
        rbox((s * .600, .345, .70), (.200, .050, .260), "black", .012, seg=1)
        for i in range(3):
            rbox((s * .600, .372, .62 + i * .08), (.16, .006, .040), "grey", .001, seg=1)
        for i in range(4):                                  # skrzela maski
            k.b.pocket(rounded(rect(1.16 + i * .062, .700, 1.185 + i * .062, .800), .008), "x", s * .2, s * 1.2, .014, "black", "trim")
        o = lathe([(-.140, .010), (-.110, .070), (.000, .098), (.020, .096), (.012, .084)], "yellow", 22, 50)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * .490, .660, 1.560))
        tube([(s * .490 + .094 * math.cos(a), .660 + .094 * math.sin(a), 1.578) for a in [math.tau * i / 22 for i in range(22)]], .010, "chrome", 6)
        cyl((s * .490, .660, 1.572), .088, .006, "z", "head", 20)
        dome((s * .490, .660, 1.574), .084, .030, 1, "lens", 20, 4)
        dome((s * .620, .735, 1.420), .030, .030, 1, "amber", 12, 3)
        # wielkie lusterka na pałąkach
        sweep([(s * .610, 1.440, .800), (s * .760, 1.420, 1.000), (s * .760, 1.150, 1.040), (s * .520, .960, .960)], .011, "trim", 7)
        rbox((s * .765, 1.280, 1.020), (.115, .200, .040), "black", .020, (0, -10 * s, 0), seg=2)
        rbox((s * .768, 1.280, .998), (.092, .170, .008), "chrome", .003, (0, -10 * s, 0), seg=1)
        dome((s * .560, .985, 1.480), .052, .034, -1, "chrome", 16, 4)
        sweep([(s * .530, .800, 1.500), (s * .560, .985, 1.500)], .008, "trim", 6)
    k.recess(rounded([(-.250, .520), (.250, .520), (.270, .800), (-.270, .800)], .03), .045, "black", "chrome", .013)
    k.bars(-.26, .26, (.555, .600, .645, .690, .735, .775), "chrome", .013, .010)
    slab([(-.66, .505, 1.800), (.66, .505, 1.800), (.72, .505, 1.700), (-.72, .505, 1.700)], .150, "black", .018)
    slab([(-.70, .520, -1.790), (.70, .520, -1.790), (.66, .520, -1.880), (-.66, .520, -1.880)], .150, "black", .018)
    for zz, sg, way in ((1.806, 1, "+z"), (-1.882, -1, "-z")):
        rbox((0, .430, zz), (.300, .088, .010), "trim", .004, seg=1)
        rbox((0, .430, zz + sg * .005), (.280, .072, .010), "white", .004, seg=1)
        text("D3TENTN", (0, .430, zz + sg * .0115), .22, "black", way, max_h=.045)
    for s in (1, -1):
        for y, sl, r in ((.880, "hot", .044), (.700, "amber", .040), (.625, "white", .030)):
            cyl((s * .560, y, -1.806), r * 1.2, .024, "z", "black", 16)
            dome((s * .560, y, -1.816), r, .018, -1, sl, 16, 4)
        rbox((s * .590, .235, k.wz[0] - k.r - .110), (.230, .230, .014), "black", .004, seg=1)
    _frame(k, -1.74, 1.55, y=.44, tank=False, guards=False)
    for z in (-1.10, -.10):                                  # luki dachowe
        rbox((0, 1.700, z), (.42, .040, .360), "yellow", .016, seg=2)
        rbox((0, 1.722, z), (.32, .012, .260), "black", .006, seg=1)
    return k


def lodziarnia():
    """Lodziarnia na kołach: rożek wielkości człowieka i posypka na całym aucie."""
    k = Car((-.88, .92), .285, rims="hubcap")
    k.body([(-1.46, .800), (.98, .805), (1.28, .765), (1.42, .690), (1.48, .620)], [(-1.46, .660), (-1.05, .690), (1.00, .695), (1.48, .575)], y0=.185, waist=.54, crease=.680, r=.050, h=.05, tuck=.06, tum=.02,
           end_r=.070, form=.75, flare=.034, bow=(.030, .120), dome=0,
           nose=[(.185, .0), (.26, .024), (.37, .028), (.41, .02), (.44, .0), (.62, .0)])
    k.cabin([(-1.45, .78), (-1.42, 1.32), (-1.33, 1.410), (.72, 1.430), (.90, 1.395), (1.30, .770)], [(-1.45, .650), (1.00, .665), (1.30, .610)], .800, slot="white", tum=.045, r=.100, h=.05, end_r=.055,
            bow=(.028, .110), crown=.030)
    c = k.c
    k.side_windows([(.500, .985)], lo=.045, m=.090, r=.035)
    k.screens(rear=False, mid=.45, m=.085, lo=.040, top=1.290, r=.050)
    k.b.side(rect(-2, .775, 2, .790), "chrome", .010, True, .3)
    # falująca polewa spływająca z dachu
    drip = [(-1.60, 1.60), (1.02, 1.60), (1.02, 1.330)]
    xs = [1.02 - .131 * i for i in range(21)]
    for i, z in enumerate(xs[1:]):
        h = (.060, .125, .045, .095, .150, .055, .110)[i % 7]
        m_ = (xs[i] + z) / 2
        drip += [(m_ + .040, 1.330 - h * .55), (m_ + .022, 1.330 - h), (m_ - .022, 1.330 - h), (m_ - .040, 1.330 - h * .55), (z, 1.330)]
    # okno z ladą i lodami zamiast polewy nad nim
    win = rounded(rect(-1.050, .930, .240, 1.215), .035)
    c.side(rounded(drip, .022, 2), "paint", .010, True, 0)
    c.patch(rect(-2, -2, 2, .86), "y", 1.36, 3, "paint", .010, True)
    for s in (1, -1):
        c.pocket(win, "x", s * .2, s * 1.2, .070, "interior", "trim")
        x = c.x(-.4, 1.05)
        d = x - .066
        tube([(s * (c.x(z, y) + .006), y, z) for z, y in win], .012, "chrome", 6)
        for i, sl in enumerate(("sausage", "cream", "green", "red", "yellow")):               # pojemniki z lodami
            z = -.920 + i * .150
            rbox((s * (d + .030), .955, z), (.060, .060, .130), "chrome", .008, seg=1)
            dome((0, 0, 0), .050, .044, 1, sl, 14, 4).data.transform(Matrix.Translation(to_bl((s * (d + .034), .985, z))) @ Matrix.Rotation(math.radians(-90), 4, "X"))
        for i in range(4):                                                                  # rożki na ścianie
            z = -.085 + i * .080
            cyl((s * (d + .022), 1.070, z), .005, .075, "y", "bun", 10, .024)
            dome((0, 0, 0), .026, .030, 1, ("red", "cream", "sausage", "yellow")[i], 12, 4).data.transform(Matrix.Translation(to_bl((s * (d + .022), 1.106, z))) @ Matrix.Rotation(math.radians(-90), 4, "X"))
        rbox((s * (x + .075), .915, -.405), (.180, .026, 1.330), "chrome", .010, seg=2)
        for z in (-.95, -.40, .15):
            sweep([(s * (x + .010), .805, z), (s * (x + .130), .900, z)], .010, "chrome", 6)
        for z, sl, sl2 in ((.060, "cream", "sausage"), (-.760, "red", "cream")):              # reklamowe lody w stojaku na ladzie
            cyl((s * (x + .095), .975, z), .009, .100, "y", "bun", 12, .036)
            for q, (dy, r, col) in enumerate(((.040, .044, sl), (.092, .036, sl2), (.134, .024, sl))):
                for sg in (1, -1):
                    dome((0, 0, 0), r, r, sg, col, 12, 4).data.transform(Matrix.Translation(to_bl((s * (x + .095), 1.000 + dy, z))))
    # posypka na dolnej części nadwozia
    cols = ("red", "yellow", "white", "blue", "orange")
    for i in range(46):
        z, y = -1.34 + (i * .6180339 % 1) * 2.50, .300 + (i * .7548777 % 1) * .150
        if min(abs(z - w) for w in k.wz) < .40:
            continue
        a, L = i * 1.9, .026
        dz, dy = math.cos(a) * L, math.sin(a) * L
        nz, ny = -math.sin(a) * .007, math.cos(a) * .007
        k.b.side(rounded([(z - dz - nz, y - dy - ny), (z + dz - nz, y + dy - ny), (z + dz + nz, y + dy + ny), (z - dz + nz, y - dy + ny)], .006, 2), cols[i % 5], .0045)
    k.side_text("SIR LICKS-A-LOT", -.120, .650, .82, "white", .090)
    # przód
    k.eye(.470, .545, .080, .020)
    k.recess(rounded([(-.250, .450), (.250, .450), (.300, .560), (-.300, .560)], .045, 4), .045, "black", "chrome", .011)
    k.bars(-.27, .27, (.480, .507, .534), "chrome", .010, .012)
    k.front(rect(-1, .245, 1, .345), "chrome", .030, True, .26, False)
    k.rear(rect(-1, .245, 1, .345), "chrome", .030, True, .26, False)
    k.front(circle(0, .690, .044, 20), "red", .008, True, .3, False)
    zf = k.surf(0, .295)[0] + .030
    for z, sg, way in ((zf, 1, "+z"), (k.b.z0 - .030, -1, "-z")):
        rbox((0, .295, z + sg * .006), (.300, .088, .012), "trim", .005, seg=1)
        rbox((0, .295, z + sg * .011), (.280, .072, .010), "white", .004, seg=1)
        text("BR4INFR", (0, .295, z + sg * .0175), .22, "black", way, max_h=.045)
    k.taillamp([(.540, .470), (.82, .470), (.82, .720), (.540, .720)])
    # tył: tablica z menu i ostrzeżenie
    c.patch(rounded(rect(-.44, .860, .44, 1.240), .03), "z", -1.2, -3, "red", .010, True)
    c.patch(rounded(rect(-.41, .890, .41, 1.210), .02), "z", -1.2, -3, "cream", .014, True)
    for t, y, w, sl in (("SLOW", 1.140, .40, "red"), ("CHILDREN AHEAD", 1.045, .66, "black"), ("(FAST ONES WERE SOLD OUT)", .955, .66, "black")):
        k.end_text(t, 0, y, w, sl, .075 if t == "SLOW" else .055, loft=c, d=.0165)
    k.end_text("LICK IT BEFORE IT DRIPS", 0, .580, .72, "white", .055)
    k.wing_mirrors(.985, .930, "chrome")
    k.doors([(.440, 1.015)], y0=.250, y1=.79, r=.05, slot="chrome", cup="paint_dark", hy=.110)
    # rożek na dachu: wafel w kratkę, kręcone lody, wisienka, posypka
    zc, y0 = -.420, 1.445
    rbox((0, y0 + .012, zc), (.42, .040, .42), "chrome", .014, seg=2)
    cone = lathe([(0, .060), (.02, .075), (.330, .205), (.345, .225), (.385, .225), (.392, .205)], "bun", 26, 30)
    cone.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
    move(cone, (0, y0 + .030, zc))
    for i in range(8):                                      # kratka wafla
        for sg in (1, -1):
            pts = []
            for t in range(7):
                q = t / 6
                r, a = .078 + (.206 - .078) * q, math.tau * i / 8 + sg * q * .95
                pts.append((r * math.cos(a) * 1.01, y0 + .052 + .310 * q, zc + r * math.sin(a) * 1.01))
            sweep(pts, .007, "wood", 5)
    turns, n = 3.6, 64
    pts, rs = [], []
    for i in range(n + 1):
        q = i / n
        a = math.tau * turns * q
        R = .150 * (1 - q) ** .85
        pts.append((R * math.cos(a), y0 + .455 + .345 * q ** .95, zc + R * math.sin(a)))
        rs.append(.098 * (1 - q) ** .55 + .012)
    sweep(pts, rs, "cream", 12)
    for sg in (1, -1):
        dome((0, 0, 0), .058, .058, sg, "hot", 16, 5).data.transform(Matrix.Translation(to_bl((.010, y0 + .860, zc))))
    sweep([(.010, y0 + .905, zc), (.030, y0 + .960, zc - .010), (.070, y0 + .990, zc - .020)], .006, "green", 5)
    for i in range(18):
        a, q = i * 2.4, .06 + .60 * (i * .618 % 1)
        R = .150 * (1 - q) ** .85 + (.098 * (1 - q) ** .55 + .012) * .92
        rbox((R * math.cos(a), y0 + .470 + .345 * q, zc + R * math.sin(a)), (.050, .014, .014), cols[i % 5], .005, (20 * (i % 3), 70 * i, 40 * (i % 4)), seg=1)
    for x in (-.28, 0, .28):
        rbox((x, k.top(x, .80, c) + .010, .80), (.060, .024, .036), "amber", .010, seg=2)
    o = lathe([(-.150, .016), (-.120, .022), (.000, .040), (.090, .100), (.100, .104), (.092, .090), (.01, .02)], "chrome", 20, 50)          # megafon z melodyjką
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
    move(o, (.34, 1.530, .640), (-4, 0, 0))
    rbox((.34, 1.475, .580), (.040, .070, .050), "trim", .010, seg=1)
    k.boot, k.badge, k.marker, k.flap = False, None, None, 0
    k.mudflaps()
    return k


def rajdowka():
    """Kanciasta rajdówka z lat 80.: baterie lamp, błoto po dach i pilot, który zgubił mapę."""
    k = Car((-.80, .84), .300, .25, rims="gold")
    k.lips, k.marker = False, None
    k.body([(-1.20, .800), (.46, .800), (1.16, .755), (1.26, .720), (1.30, .680)], [(-1.20, .625), (-.90, .650), (.90, .650), (1.30, .610)], y0=.185, waist=.52, crease=.690, r=.035, h=.018, end_r=.035,
           form=.65, flare=.012, tum=.05, bow=(.014, .040), dome=.018, nose=[(.185, .010), (.42, .012), (.45, .0), (.68, .0), (.70, .012)], stern=[(.185, .008), (.42, .010), (.45, .0), (.80, .0)])
    k.cabin([(-1.12, .79), (-.92, 1.120), (-.84, 1.165), (.04, 1.185), (.20, 1.155), (.60, .790)], [(-1.12, .600), (-.7, .625), (.25, .625), (.60, .605)], .795, tum=.21, r=.050, h=.020, end_r=.040, bow=(.012, .040),
            barrel=.006)
    k.side_windows([(-.830, -.375), (-.310, .490)], lo=.030, m=.054, r=.016)
    k.screens(m=.062, lo=.026, r=.022)
    # pudełkowate poszerzenia z nitami
    for z in k.wz:
        for s in (1, -1):
            pontoon(s, z, .3, k.r + .034, lambda t: k.r + .110, .45, .765, "paint", .30, a0=-4, a1=184, n=18, m=6)
    k.sills("trim", .230, .040)
    # przód: czarny grill z czterema prostokątnymi lampami i czerwoną ramką
    k.recess(rounded(rect(-.560, .490, .560, .650), .014), .035, "black", "red", .009)
    k.bars(-.27, .27, (.520, .548, .576, .604, .630), "trim", .010, .010)
    for s in (1, -1):
        for x in (.345, .490):
            z = k.surf(x, .570)[0] - .016
            rbox((s * x, .570, z), (.132, .118, .030), "chrome", .012, seg=2)
            rbox((s * x, .570, z + .010), (.110, .096, .024), "lens", .012, seg=2)
    k.front(rect(-1, .05, 1, .400), "trim", .030, True, .24, False)
    k.rear(rect(-1, .05, 1, .400), "trim", .030, True, .24, False)
    zf = k.surf(0, .33)[0] + .030
    for i, x in enumerate((-.40, -.135, .135, .40)):                                                 # bateria okrągłych lamp
        cyl((x, .470, zf + .020), .012, .10, "y", "trim", 6)
        cyl((x, .520, zf + .050), .092, .070, "z", "trim", 22, .098)
        cyl((x, .520, zf + .087), .090, .006, "z", "chrome", 22)
        if i in (0, 3):
            cyl((x, .520, zf + .092), .088, .008, "z", "yellow", 22)                             # osłony z uśmiechem
            for e in (-1, 1):
                cyl((x + e * .028, .545, zf + .097), .011, .004, "z", "black", 10)
            sweep([(x + .048 * math.cos(t), .518 + .048 * math.sin(t), zf + .098) for t in [math.pi * (1.12 + .76 * j / 8) for j in range(9)]], .006, "black", 5)
        else:
            dome((x, .520, zf + .090), .084, .030, 1, "lens", 22, 4)
    slab([(-.52, .165, zf + .030), (.52, .165, zf + .030), (.50, .165, zf - .20), (-.50, .165, zf - .20)], .012, "chrome", .004)
    for i in range(6):
        rbox((-.36 + i * .145, .166, zf - .070), (.090, .006, .012), "black", .001, seg=1)
    rbox((0, .315, zf + .006), (.300, .088, .012), "black", .005, seg=1)
    rbox((0, .315, zf + .011), (.280, .072, .010), "white", .004, seg=1)
    text("S1DEWYS", (0, .315, zf + .0175), .22, "black", "+z", max_h=.045)
    # maska: wloty, zatrzaski, pasy barwne
    for s in (1, -1):
        c_ = [(s * .10, .74), (s * .30, .74), (s * .28, .92), (s * .12, .92)]
        k.b.pocket(rounded(c_[::s], .012), "y", .6, 2, .020, "black", "trim")
        for i in range(3):
            y = k.top(.2, .78 + i * .055)
            rbox((s * .20, y - .004, .775 + i * .055), (.165, .008, .022), "paint", .002, (-18, 0, 0), seg=1)
        for z in (1.12,):
            cyl((s * .42, k.top(.42, z) + .004, z), .018, .012, "y", "chrome", 12)
            rbox((s * .42, k.top(.42, z) + .012, z), (.010, .006, .055), "red", .002, seg=1)
    for y0, sl in ((.625, "red"), (.655, "orange"), (.685, "yellow")):                                 # potrójny pas
        k.b.side([(-1.02, y0 - .045), (.55, y0), (1.12, y0 + .008), (1.12, y0 + .036), (.55, y0 + .028), (-1.02, y0 - .017)], sl, .0034, inner=.4)
    # numer startowy, sponsorzy
    k.b.side(rounded(rect(-.215, .380, .175, .640), .02), "white", .0060)
    k.side_text("13", -.020, .510, .30, "black", .200, d=.0075)
    k.b.side(rounded(rect(-.215, .292, .175, .362), .012), "red", .0060)
    k.side_text("NO-BRAKES OIL", -.020, .327, .34, "white", .042, d=.0075)
    k.c.patch(rect(-1, 1.070, 1, 1.30), "z", .02, 3, "red", .004)
    k.end_text("LOST SINCE STAGE 1", 0, 1.092, .78, "white", .032, sgn=1, loft=k.c, d=.006)
    # wlot dachowy, anteny, skrzydło, tył
    y = k.top(0, .02, k.c)
    slab([(-.150, y + .070, .00), (.150, y + .070, .00), (.165, y + .050, .150), (-.165, y + .050, .150)], (.08, .08, .055, .055), "paint", .016)
    slab([(-.125, y + .044, .154), (.125, y + .044, .154), (.125, y + .044, .130), (-.125, y + .044, .130)], .032, "black", .003)
    for x, z, h in ((.28, -.66, .38), (-.28, -.66, .30)):
        y = k.top(x, z, k.c)
        cyl((x, y + .006, z), .014, .018, "y", "black", 10)
        sweep([(x, y, z), (x, y + h * .6, z - .03), (x, y + h, z - .10)], [.0055, .0045, .003], "trim", 5)
    slab([(-.60, 1.190, -.900), (.60, 1.190, -.900), (.60, 1.235, -1.180), (-.60, 1.235, -1.180)], (.036, .036, .014, .014), "paint", .008)
    for s in (1, -1):
        slab([(s * .610 - .009, 1.240, -.880), (s * .610 + .009, 1.240, -.880), (s * .610 + .009, 1.270, -1.200), (s * .610 - .009, 1.270, -1.200)], (.13, .13, .24, .24), "trim", .005)
        slab([(s * .38 - .012, 1.160, -.900), (s * .38 + .012, 1.160, -.900), (s * .38 + .012, 1.190, -1.060), (s * .38 - .012, 1.190, -1.060)], (.06, .06, .22, .22), "trim", .004)
    k.taillamp([(.390, .530), (.600, .530), (.600, .660), (.390, .660)], deep=.030)
    k.b.patch(rounded(rect(-.345, .694, .345, .752), .012), "z", -1.0, -3, "red", .0045)
    k.end_text("SKID MARKS RACING", 0, .723, .62, "white", .040, d=.006)
    k.plates(.3, .560, "S1DEWYS", f=False)
    k.boot_lid(.385, .425, None, None)
    k.exhaust([-.36, -.24], .165, .036, notch=False, out=.05)
    k.doors([(-.345, .480)], y0=.265, r=.022, slot="trim", cup="trim")
    k.hood_lines(.62, 1.24, .55, .53, y=.72)
    k.wing_mirrors(.420, slot="trim")
    # czerwone chlapacze i błoto wyrzucone spod kół
    for z in k.wz:
        for s in (1, -1):
            rbox((s * .640, .185, z - k.r - .085), (.240, .230, .014), "red", .004, (6, 0, 0), seg=1)
            text("OOPS", (s * .640, .190, z - k.r - .098), .15, "white", "-z", max_h=.050)
    import random
    rnd = random.Random(7)
    for i in range(70):
        w = k.wz[i % 2]
        z = w - k.r * rnd.uniform(.95, 2.0)
        y = .22 + rnd.random() ** 1.6 * .42
        r = rnd.uniform(.010, .036) * (1.2 - (y - .2))
        blob = [(z + r * rnd.uniform(.75, 1.25) * math.cos(a), y + r * rnd.uniform(.75, 1.25) * math.sin(a)) for a in [math.tau * q / 8 for q in range(8)]]
        k.b.side(blob, "interior", .0070 + (i % 3) * .0006)
    k.boot, k.badge, k.flap = False, None, 0
    return k


# --- Ciężkie auta: kabina to nadwozie `b`, reszta stoi na ramie --------------------------------------

def _truck(paint, wheels=(-.95, 1.02), top=1.42, z0=.38, z1=1.64, r=.325, rims="steel", back=-1.70, **kw):
    """Kabina ciężarówki nad przednią osią."""
    k = Car(wheels, r, .24, rims=rims, x=.590)
    k.tail, k.boot, k.badge, k.flap, k.marker = back, False, None, 0, None
    k.body([(z0, .845), (z1 - .20, .850), (z1 - .06, .815), (z1, .740)], [(z0, .700), (z1 - .30, .705), (z1, .655)], y0=.275, waist=.56, crease=.775, slot=paint,
           r=.050, end_r=.045, h=.030, tuck=.05, tum=.03, form=.75, flare=.036, bow=(0, .075), dome=0,
           nose=[(.275, .0), (.32, .022), (.44, .026), (.485, .018), (.515, .0), (.80, .0)], **kw)
    k.cabin([(z0, .835), (z0 + .015, top - .06), (z0 + .08, top), (z1 - .42, top + .02), (z1 - .26, top - .015), (z1 - .05, .835)], .670, .840, tum=.095, r=.080, h=.032,
            slot=paint, end_r=.035, bow=(0, .070), barrel=.006)
    k.side_windows([(z0 + .125, z1 - .235)], lo=.040, m=.080, r=.032)
    k.screens(rear=False, mid=z0 + .3, m=.080, lo=.036, r=.042, top=top - .075)
    k.doors([(z0 + .060, z1 - .180)], y0=.400, y1=.862, r=.030, slot="trim", cup="trim", hy=.095, w=.0048)
    for s in (1, -1):
        for zz in (z0 + .035, z1 - .145):                       # uchwyty przy drzwiach i lusterka na ramionach
            x = k.c.x(zz, 1.05)
            if zz < 1:
                sweep([(s * (x - .01), .900, zz), (s * (x + .030), .925, zz), (s * (x + .022), 1.180, zz), (s * (x - .018), 1.205, zz)], .010, "chrome", 7)
        zz = z1 - .165
        x = k.c.x(zz, .98)
        sweep([(s * (x - .03), .905, zz), (s * (x + .100), .920, zz + .02), (s * (x + .105), 1.235, zz + .02), (s * (x - .03), 1.250, zz)], .011, "trim", 7)
        rbox((s * (x + .112), 1.090, zz + .015), (.105, .240, .062), "trim", .026, (0, -8 * s, 0), seg=3)
        rbox((s * (x + .115), 1.130, zz - .018), (.080, .130, .010), "chrome", .004, (0, -8 * s, 0), seg=1)
        rbox((s * (x + .115), 1.010, zz - .018), (.080, .058, .010), "chrome", .004, (0, -8 * s, 0), seg=1)
        for y, w in ((.340, .20), (.440, .18)):                 # stopnie
            rbox((s * .655, y, z0 + .165), (.105, .022, w), "chrome", .007, seg=1)
    return k


def _frame(k, z0, z1, y=.50, tank=True, guards=True):
    """Rama: podłużnice, poprzeczki, zbiornik, nadkola tylnej osi, barierki boczne, chlapacze."""
    L, zc, r = z1 - z0, (z0 + z1) / 2, k.r
    for s in (1, -1):
        rbox((s * .30, y - .05, zc), (.075, .110, L), "trim", .010, seg=1)
        a, b = k.wz[0] + r + .10, z1 - .06
        if tank:
            if s > 0:
                o = lathe([(-.5 * (b - a) * .62, .02), (-.5 * (b - a) * .62, .125), (-.5 * (b - a) * .58, .135), (.5 * (b - a) * .58, .135), (.5 * (b - a) * .62, .125), (.5 * (b - a) * .62, .02)], "chrome", 20, 40)
                o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
                move(o, (.545, .345, b - (b - a) * .34))
                for q in (-.16, .16):
                    o = lathe([(-.018, .141), (.018, .141), (.018, .132), (-.018, .132)], "trim", 20, 40, True)
                    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
                    move(o, (.545, .345, b - (b - a) * .34 + q * (b - a)))
                cyl((.600, .480, b - (b - a) * .30), .030, .030, "y", "black", 12)
            else:
                rbox((-.545, .350, b - .19), (.22, .230, .30), "trim", .022, seg=2)
                for q in range(4):
                    rbox((-.657, .285 + q * .042, b - .19), (.008, .014, .25), "black", 0)
                rbox((-.545, .345, b - .50), (.20, .200, .22), "grey", .026, seg=2)
        if guards:
            pontoon(s, k.wz[0], .3, r + .035, lambda t: r + .052, .455, .720, "trim", .45, a0=12, a1=168, n=14, m=4)
        rbox((s * .590, .235, k.wz[0] - r - .115), (.240, .240, .014), "black", .004, seg=1)
        rbox((s * .590, .150, k.wz[0] - r - .124), (.110, .034, .006), "white", .002, seg=1)
    n = max(3, round(L / .42))
    for i in range(n):
        rbox((0, y - .05, z0 + .05 + (L - .10) * i / (n - 1)), (.60, .070, .060), "trim", .008, seg=1)


def _tail_bar(z, y=.385, w=1.36, plate="", stripes=("red", "white")):
    """Tylna belka z zespolonymi lampami, tablicą i pasami ostrzegawczymi."""
    rbox((0, y, z), (w, .110, .055), "trim", .014, seg=2)
    for s in (1, -1):
        rbox((s * (w / 2 - .150), y, z - .024), (.250, .088, .034), "black", .012, seg=2)
        for dx, sl, q in ((-.082, "hot", .070), (-.006, "amber", .062), (.062, "white", .052)):
            rbox((s * (w / 2 - .150 - dx), y, z - .038), (q, .064, .028), sl, .009, seg=2)
        for i in range(4):
            rbox((s * (.225 + i * .046), y, z - .029), (.026, .096, .006), stripes[i % 2], .001, (0, 0, 24 * s), seg=1)
    if plate:
        rbox((0, y + .002, z - .031), (.300, .088, .010), "black", .004, seg=1)
        rbox((0, y + .002, z - .036), (.280, .072, .010), "white", .004, seg=1)
        text(plate, (0, y + .002, z - .0425), .22, "black", "-z", max_h=.045)


def _cargo(z0, z1, y0, y1, w, slot, rail="chrome", roof=True):
    """Zabudowa kontenerowa: ściany, aluminiowe narożniki z okuciami, rząd nitów."""
    zc, L, yc, H = (z0 + z1) / 2, z1 - z0, (y0 + y1) / 2, y1 - y0
    rbox((0, yc, zc), (w, H, L), slot, .018, seg=2)
    for s in (1, -1):
        x = s * (w / 2 - .012)
        for y in (y0 + .012, y1 - .012):
            rbox((x, y, zc), (.044, .044, L + .012), rail, .010, seg=1)
        for z in (z0 + .010, z1 - .010):
            rbox((x, yc, z), (.044, H, .044), rail, .010, seg=1)
        for y in (y0 + .012, y1 - .012):
            for z in (z0 + .012, z1 - .012):
                rbox((x + s * .003, y, z), (.052, .062, .062), "trim", .014, seg=2)
        n = int(L / .17)
        for i in range(1, n):
            for y in (y0 + .046, y1 - .046):
                cyl((s * (w / 2 + .001), y, z0 + L * i / n), .0065, .006, "x", rail, 6)
    for z in (z0 + .010, z1 - .010):
        for y in (y0 + .012, y1 - .012):
            rbox((0, y, z), (w - .03, .044, .044), rail, .010, seg=1)
    if roof:
        for i in range(1, 6):
            rbox((0, y1 + .002, z0 + L * i / 6), (w - .08, .010, .030), rail, .003, seg=1)


def _bar_doors(z, y0, y1, w, slot="white"):
    """Tylne drzwi kontenera: dwa skrzydła, cztery drążki z zamkami, zawiasy."""
    yc, H = (y0 + y1) / 2, y1 - y0
    for s in (1, -1):
        rbox((s * w * .243, yc, z - .008), (w * .470, H - .10, .022), slot, .008, seg=1)
        for x in (.10, .36):
            cyl((s * w * x, yc, z - .036), .011, H - .07, "y", "chrome", 8)
            for y in (y0 + .09, yc + .10, y1 - .09):
                rbox((s * w * x, y, z - .026), (.052, .034, .028), "chrome", .008, seg=1)
        for x in (.10, .36):
            rbox((s * w * (x - .055), y0 + H * .30, z - .046), (.120, .024, .014), "chrome", .006, (0, 0, 8 * s), seg=1)
        for i in range(4):
            rbox((s * (w * .478), y0 + .12 + (H - .24) * i / 3, z - .018), (.050, .050, .026), "trim", .008, seg=1)


def ciezarowka():
    """Kontener firmy od karniszy."""
    k = _truck("paint", top=1.42, z1=1.66)
    _frame(k, -1.70, .40)
    _cargo(-1.71, .315, .530, 1.660, 1.44, "white")
    _bar_doors(-1.715, .560, 1.630, 1.40)
    # owiewka na dachu i boczne deflektory
    o = Loft([(.40, 1.655), (.55, 1.660), (.95, 1.560), (1.18, 1.430)], [(.40, 1.40), (1.18, 1.40)], [(.40, .620), (.70, .600), (1.18, .440)], 1.42, r=.055, tum=.10, tuck=0, slot="paint",
             end_r=.030, h=.05, crown=.020, step=.14, bow=(0, .10))
    o.patch(rounded([(-.36, .66), (.36, .66), (.32, .88), (-.32, .88)], .06), "y", 1.40, 2, "black", .003)
    k.end_text("HUNG & SONS", 0, 1.522, .46, "white", .052, sgn=1, loft=o)
    o.finish()
    for s in (1, -1):
        slab([(s * .655 - .010, 1.360, .365), (s * .655 + .010, 1.360, .365), (s * .690 + .008, 1.360, .325), (s * .690 - .012, 1.360, .325)], .60, "paint", .004)
        # listwy boczne, barierki antynajazdowe, światła obrysowe
        for y in (.330, .425):
            rbox((s * .700, y, .035), (.020, .042, .42), "chrome", .008, seg=1)
        rbox((s * .7225, .615, -.70), (.006, .055, 1.86), "red", .002, seg=1)
        rbox((s * .7225, 1.590, -.70), (.006, .035, 1.86), "red", .002, seg=1)
        for z in (-1.55, -.68, .19):
            rbox((s * .728, .560, z), (.016, .026, .060), "amber", .006, seg=1)
            rbox((s * .55, 1.672, z), (.050, .016, .030), "amber", .006, seg=1) if z != -.68 else None
    both("HUNG & SONS", .7235, 1.330, -.70, 1.72, "red", .26)
    both("CURTAIN RAILS", .7235, 1.070, -.70, 1.36, "black", .135)
    both("WELL HUNG SINCE 1969", .7235, .870, -.70, 1.56, "red", .095)
    for s in (1, -1):                                       # karnisz z zasłonką jako ozdoba
        sweep([(s * .735, .755, -1.45), (s * .735, .755, .05)], .012, "mustard", 8)
        for z in (-1.46, .06):
            dome((0, 0, 0), .026, .026, 1, "mustard", 12, 4).data.transform(Matrix.Translation(to_bl((s * .735, .755, z))))
            dome((0, 0, 0), .026, .026, -1, "mustard", 12, 4).data.transform(Matrix.Translation(to_bl((s * .735, .755, z))))
    rbox((0, 1.480, -1.772), (1.16, .150, .012), "white", .005, seg=1)
    text("HOW'S MY HANGING?", (0, 1.480, -1.7795), 1.06, "red", "-z")
    _tail_bar(-1.740, .395, 1.36, "BR4CKET")
    # front
    k.recess(rounded([(-.33, .545), (.33, .545), (.36, .745), (-.36, .745)], .030), .045, "black", "chrome", .012)
    k.bars(-.34, .34, (.580, .620, .660, .705), "chrome", .015, .012)
    k.headlamp(rounded([(.415, .555), (.70, .555), (.70, .730), (.440, .730)], [.02, .04, .04, .03]))
    k.front(rect(-1, .05, 1, .490), "trim", .014, True, .30, False)
    k.recess(rounded(rect(-.30, .315, .30, .385), .022), .03, "black", None)
    k.fog(.480, .390, .042, .004)
    zf = k.surf(0, .440)[0] + .012
    rbox((0, .440, zf + .006), (.300, .088, .012), "black", .005, seg=1)
    rbox((0, .440, zf + .011), (.280, .072, .010), "white", .004, seg=1)
    text("BR4CKET", (0, .440, zf + .0175), .22, "black", "+z", max_h=.045)
    k.front(circle(0, .795, .034, 18), "chrome", .010, True, .3, False)
    k.front([(-.018, .784), (0, .815), (.018, .784), (0, .793)], "black", .014, False, .3, False)
    for x in (-.40, -.20, 0, .20, .40):
        rbox((x, k.top(x, 1.30, k.c) + .010, 1.30), (.062, .024, .036), "amber", .010, seg=2)
    cyl((-.50, 1.58, .345), .045, .42, "y", "chrome", 14)     # komin za kabiną
    return k


def foodtruck():
    """Hot dogi: prawdziwe okno z ladą, markiza i wielka parówka na dachu."""
    k = Car((-.92, 1.00), .295, rims="hubcap")
    k.body([(-1.58, .830), (1.16, .835), (1.40, .795), (1.52, .730), (1.57, .670)], [(-1.58, .700), (1.10, .705), (1.57, .625)], y0=.190, waist=.56, crease=.700, r=.045, h=.040,
           tuck=.05, tum=.01, end_r=.055, form=.7, flare=.030, bow=(.012, .090), dome=0,
           nose=[(.19, .0), (.40, .0), (.44, .012), (.66, .012), (.70, .0)])
    k.cabin([(-1.57, .81), (-1.545, 1.46), (-1.47, 1.510), (1.04, 1.530), (1.20, 1.500), (1.46, .800)], [(-1.57, .690), (1.10, .690), (1.46, .640)], .830, tum=.030, r=.090, h=.045,
            end_r=.045, bow=(.012, .080), barrel=.004)
    k.side_windows([(.780, 1.240)], lo=.045, m=.100, r=.030)
    k.screens(rear=False, mid=.6, top=1.370, m=.095, lo=.045, r=.050)
    c = k.c
    # pasy, listwa, chromowane zderzaki
    k.b.side(rect(-1.380, .500, 1.385, .612), "white", .0040, inner=.4)
    k.b.side(rect(-1.380, .610, 1.385, .628), "chrome", .011, True, .4)
    k.b.side(rect(-1.380, .484, 1.385, .502), "chrome", .011, True, .4)
    for f in (k.front, k.rear):
        f(rect(-1, .245, 1, .385), "chrome", .034, True, .24, False)
        f(rect(-1, .05, 1, .222), "trim", .008, True, .28, False)
    # okno sprzedaży: wnęka z wnętrzem, kucharz, półka z kubkami, menu
    win = rounded(rect(-1.170, .925, .370, 1.335), .025)
    for s in (1, -1):
        c.pocket(win, "x", s * .2, s * 1.2, .070, "interior", "trim")
        x = c.x(-.4, 1.12)
        d = x - .068
        tube([(s * (c.x(z, y) + .004), y, z) for z, y in win], .012, "chrome", 6)
        rbox((s * (d + .004), 1.150, .150), (.012, .300, .330), "black", .006, seg=1)                       # tablica
        for i, w in enumerate((.17, .24, .13, .21)):
            rbox((s * (d + .012), 1.235 - i * .055, .285 - w / 2), (.004, .014, w), "white", 0)
            rbox((s * (d + .012), 1.235 - i * .055, .030), (.004, .014, .040), "yellow", 0)
        rbox((s * (d + .030), 1.200, -.985), (.050, .012, .30), "wood", .003, seg=1)                          # półka
        for i, sl in enumerate(("red", "white", "red", "yellow")):
            cyl((s * (d + .034), 1.234, -1.090 + i * .066), .020, .056, "y", sl, 10, .025)
        rbox((s * (d + .026), 1.000, -.985), (.060, .130, .28), "chrome", .012, seg=2)                        # grill z parówkami
        for i in range(5):
            cyl((s * (d + .034), 1.075, -1.085 + i * .050), .015, .055, "x", "sausage", 8)
        rbox((s * (x + .085), .915, -.400), (.200, .026, 1.560), "chrome", .010, seg=2)                       # lada
        for z in (-1.06, -.40, .26):
            sweep([(s * (x + .010), .800, z), (s * (x + .150), .900, z)], .010, "chrome", 6)
        for i, sl in enumerate(("red", "mustard", "green")):                                                     # sosy
            cyl((s * (x + .110), .972, -.930 + i * .085), .027, .088, "y", sl, 12)
            cyl((s * (x + .110), 1.030, -.930 + i * .085), .026, .032, "y", sl, 12, .008)
            cyl((s * (x + .110), 1.054, -.930 + i * .085), .008, .024, "y", "white", 8, .004)
        rbox((s * (x + .100), .960, .180), (.075, .070, .110), "chrome", .010, seg=1)                          # serwetki
        rbox((s * (x + .100), .992, .180), (.050, .030, .090), "white", .004, seg=1)
        # markiza: listwa, pasy, falbanka, podpórki
        n = 13
        for i in range(n):
            z0, z1 = -1.205 + i * 1.610 / n, -1.205 + (i + 1) * 1.610 / n
            sl = ("red", "white")[i % 2]
            q = [(s * (x + .010), 1.425, z0), (s * (x + .010), 1.425, z1), (s * (x + .265), 1.300, z1), (s * (x + .265), 1.300, z0)]
            slab(q if s < 0 else q[::-1], .014, sl, 0)
            o = cyl((s * (x + .264), 1.294, (z0 + z1) / 2), (z1 - z0) / 2, .010, "x", sl, 14)
            for v in o.data.vertices:
                v.co.z = min(v.co.z, 1.296)
        cyl((s * (x + .014), 1.428, -.400), .020, 1.640, "z", "chrome", 10)
        for z in (-1.20, .40):
            sweep([(s * (x + .005), 1.120, z), (s * (x + .255), 1.300, z)], .008, "chrome", 6)
    k.side_text("BIG FRANK'S", -.420, .735, .98, "white", .130)
    k.side_text("12 INCHES OF JOY", .040, .556, .92, "red", .080)
    # front: okrągłe oczy, grill w kształcie uśmiechu
    k.eye(.500, .560, .088, .012)
    k.recess(rounded([(-.315, .445), (.315, .445), (.350, .640), (-.350, .640)], .060, 4), .045, "black", "chrome", .013)
    k.bars(-.33, .33, (.480, .520, .560, .600), "chrome", .013, .012)
    for s in (1, -1):
        k.front(rounded([(s * .440, .672), (s * .580, .664), (s * .580, .700), (s * .440, .706)][::s], .014), "amber", .008, True, .3, False)
    k.front(circle(0, .735, .046, 20), "red", .008, True, .3, False)
    k.front(circle(0, .735, .030, 20), "mustard", .013, True, .3, False)
    zf = k.surf(0, .315)[0] + .034
    for z, sg, way in ((zf, 1, "+z"), (k.b.z0 - .034, -1, "-z")):
        rbox((0, .315, z + sg * .006), (.300, .088, .012), "trim", .005, seg=1)
        rbox((0, .315, z + sg * .011), (.280, .072, .010), "white", .004, seg=1)
        text("W1ENER", (0, .315, z + sg * .0175), .22, "black", way, max_h=.045)
    # tył: drzwi, lampy, okrągłe okienko, drabinka
    k.taillamp([(.590, .470), (.84, .470), (.84, .760), (.590, .760)])
    for l, y0, y1 in ((k.b, .420, .835), (k.c, .825, 1.420)):
        for x in (-.34, .16):
            l.patch(rect(x - .003, y0, x + .003, y1), "z", -1.2, -2.2, "seam", .0030)
    k.c.patch(rect(-.343, 1.414, .163, 1.420), "z", -1.2, -2.2, "seam", .0030)
    k.b.patch(rect(-.343, .420, .163, .426), "z", -1.2, -2.2, "seam", .0030)
    rbox((-.29, .880, c.z0 - .012), (.032, .120, .028), "chrome", .010, seg=2)
    for y in (.52, .72, .95, 1.17, 1.39):
        cyl((.38, y, c.z0 - .055), .010, .210, "x", "chrome", 8)
    for x in (.275, .485):
        sweep([(x, 1.545, -1.50), (x, 1.530, c.z0 - .050), (x, .460, c.z0 - .055), (x, .450, c.z0 - .010)], .012, "chrome", 8)
    k.end_text("SWALLOW", -.090, 1.270, .42, "yellow", .075, loft=c)
    k.end_text("RESPONSIBLY", -.090, 1.180, .42, "yellow", .065, loft=c)
    k.end_text("HONK IF YOU'RE HUNGRY", -.09, .600, .46, "white", .05)
    for s in (1, -1):
        x = c.x(1.10, 1.0)
        sweep([(s * (x - .02), .915, 1.250), (s * (x + .095), .930, 1.265), (s * (x + .100), 1.120, 1.265), (s * (x - .02), 1.150, 1.215)], .010, "chrome", 7)
        rbox((s * (x + .105), 1.030, 1.262), (.095, .170, .050), "chrome", .022, (0, -8 * s, 0), seg=3)
    # wielki hot dog na dachu: bułka, parówka, musztarda, stojak
    def link(r, L, x, y, bend, slot, n=10, seg=18):
        q = [L / 2 - r + r * math.sin(math.pi / 2 * i / 7) for i in range(8)]              # zaokrąglone końce
        zs = [-z for z in q[::-1]] + [(-1 + 2 * i / n) * (L / 2 - r) for i in range(1, n)] + q
        pts = [(x, y + bend * (2 * z / L) ** 2, z - .20) for z in zs]
        rs = [max(.004, r * math.sqrt(max(0, 1 - (max(0, abs(z) - (L / 2 - r)) / r) ** 2))) for z in zs]
        return sweep(pts, rs, slot, seg)
    link(.170, 1.66, .165, 1.700, .020, "bun")
    link(.170, 1.66, -.165, 1.700, .020, "bun")
    link(.128, 2.02, 0, 1.850, .110, "sausage")
    for e in (1, -1):                                       # supełki
        dome((0, 0, 0), .022, .030, e, "interior", 10, 3).data.transform(Matrix.Translation(to_bl((0, 1.958, -.20 + e * 1.010))))
    zz = [(.052 * math.sin(i * math.pi / 2), 1.850 + .110 * ((-.86 + i * .0716) / 1.01) ** 2 + .122, -.20 - .86 + i * .0716) for i in range(25)]
    fine = []
    for a, b in zip(zz, zz[1:]):
        fine += [tuple(p + (q - p) * t for p, q in zip(a, b)) for t in (0, .5)]
    sweep(fine + [zz[-1]], .021, "yellow", 8)
    for z in (-.80, .40):
        rbox((0, 1.545, z), (.62, .035, .080), "trim", .010, seg=1)
        for s in (1, -1):
            sweep([(s * .30, 1.550, z), (s * .335, 1.640, z), (s * .325, 1.720, z)], .012, "chrome", 6)
    cyl((-.46, 1.600, .84), .050, .170, "y", "chrome", 14)                                                     # kominek grilla
    cyl((-.46, 1.700, .84), .022, .040, "y", "chrome", 10)
    o = lathe([(0, .085), (.012, .088), (.055, .010)], "chrome", 16, 45)
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
    move(o, (-.46, 1.712, .84))
    for x in (-.30, 0, .30):
        rbox((x, k.top(x, 1.08, c) + .010, 1.08), (.062, .024, .036), "amber", .010, seg=2)
    k.mudflaps()
    k.boot, k.badge, k.marker, k.flap = False, None, None, 0
    return k


# --- Stałe kolory: taxi i służby ------------------------------------------------------------------

def taxi():
    k = sedan("yellow", "yellow", "L05T")
    n = 15
    for i in range(n):                                      # szachownica idąca za blachą
        for j in range(2):
            if (i + j) % 2:
                z, y = -.42 + i * .060, .480 + j * .046
                k.b.side(rect(z, y, z + .060, y + .046), "black", .0040)
    for y in (.474, .574):
        k.b.side(rect(-.42, y, -.42 + n * .060, y + .005), "black", .0040)
    k.side_text("SCENIC ROUTE CABS", .080, .405, .74, "black", .062)
    # kogut: podświetlana lampa z podstawą i magnesami
    rbox((0, 1.243, -.240), (.60, .024, .200), "black", .010, seg=2)
    rbox((0, 1.316, -.240), (.52, .130, .160), "white", .030, seg=3, taper=(.88, .62))
    for s in (1, -1):
        rbox((s * .285, 1.292, -.240), (.040, .080, .150), "amber", .016, seg=2, taper=(.8, .7))
    for z, way in ((-.1675, "+z"), (-.3125, "-z")):
        o = text("TAXI", (0, 0, 0), .30, "black", way, max_h=.085)
        move(o, (0, 1.308, z), (-14 if way == "+z" else 14, 0, 0))
    k.end_text("LONELY? RIDE IN THE FRONT.", 0, .345, .74, "black", .045)
    return k


def policja():
    """Radiowóz: szeroki sedan z taranem, halogenami i pączkiem na dachu."""
    k = Car((-.88, .92), .300, .23, rims="dark")
    k.body([(-1.46, .760), (-1.36, .815), (-.86, .840), (.50, .820), (1.16, .755), (1.38, .690), (1.47, .625)],
           [(-1.46, .615), (-1.14, .685), (-.62, .705), (.62, .705), (1.14, .690), (1.47, .600)], slot="black", y0=.170, waist=.51, crease=.680, flare=.050, r=.070,
           end_r=.070, bow=(.065, .100), dome=.026,
           nose=[(.17, .0), (.25, .030), (.37, .032), (.415, .026), (.445, .004), (.58, .0), (.625, .014)],
           stern=[(.17, .0), (.26, .026), (.39, .030), (.435, .024), (.465, .004), (.70, .0), (.775, .018)])
    k.cabin([(-1.06, .825), (-.62, 1.170), (-.40, 1.220), (-.10, 1.232), (.12, 1.205), (.72, .800)], [(-1.06, .615), (-.5, .650), (.3, .650), (.72, .630)], .820, slot="white",
            tum=.29, r=.085, h=.05)
    k.side_windows([(-.900, -.315), (-.250, .580)], lo=.030, m=.058)
    k.screens(m=.070, lo=.028)
    # białe drzwi, grill, stalowy taran
    k.b.side(rounded([(-.870, .185), (.520, .185), (.520, .95), (-.870, .95)], [.05, .05, 0, 0]), "white", .0030)
    k.recess(rounded([(-.30, .470), (.30, .470), (.33, .590), (-.33, .590)], .022), .050, "black", "trim", .010)
    for y in (.495, .525, .555):
        k.bars(-.31, .31, (y,), "trim", .010, .014)
    k.headlamp(rounded([(.365, .490), (.70, .520), (.72, .625), (.420, .598)], [.02, .03, .03, .03]))
    k.recess(rounded([(-.38, .215), (.38, .215), (.33, .325), (-.33, .325)], .03), .05, "black", None)
    k.bars(-.35, .35, (.245, .285), "trim", .010, .012)
    k.front(rect(-1, .05, 1, .185), "trim", .010, True, .30, False)
    z = k.b.z1
    for s in (1, -1):
        slab([(s * .235 - .018, .640, z + .085), (s * .235 + .018, .640, z + .085), (s * .235 + .018, .640, z + .005), (s * .235 - .018, .640, z + .005)], .430, "trim", .008)
        sweep([(s * .250, .452, z + .060), (s * .530, .440, z + .015), (s * .615, .385, z - .040), (s * .565, .300, z - .012), (s * .250, .270, z + .060)], .019, "trim", 9)
        # szperacz przy słupku
        x = k.c.x(.44, .90)
        sweep([(s * (x - .01), .890, .440), (s * (x + .055), .925, .455)], .012, "trim", 7)
        o = lathe([(-.050, .010), (-.040, .036), (.020, .050), (.030, .048), (.026, .040)], "chrome", 18, 45)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * (x + .075), .945, .470))
        dome((s * (x + .075), .945, .492), .042, .012, 1, "lens", 16, 3)
    for y in (.270, .452, .600):
        rbox((0, y, z + .062), (.50, .040, .024), "trim", .010, seg=2)
    rbox((0, .378, z + .080), (.300, .088, .012), "black", .005, seg=1)
    rbox((0, .378, z + .085), (.280, .072, .010), "white", .004, seg=1)
    text("B4D C0P", (0, .378, z + .0915), .22, "black", "+z", max_h=.045)
    # tył
    k.taillamp([(.370, .585), (.84, .585), (.84, .715), (.410, .715)])
    k.recess(rounded(rect(-.20, .485, .20, .585), .018), .022, "trim", None, sgn=-1)
    k.rear(rounded(rect(-.33, .612, .33, .645), .010), "chrome", .010, True, .2, False)
    k.end_text("911", 0, .700, .20, "white", .070)
    k.rear(rect(-1, .05, 1, .200), "trim", .010, True, .30, False)
    k.b.patch(rect(-1, .442, 1, .448), "z", k.b.z0 + .30, -3, "seam", .0025)
    k.boot_lid(.505, .455, (.575, 2), -1.10)
    k.doors([(-.280, .520), (-.870, -.280)], y0=.265, lean=-.012, slot="black", cup="grey", d=.0042)
    k.hood_lines(.72, 1.32, .52, .46, y=.635)
    k.sills("trim", .222, .010)
    k.wing_mirrors(.500, slot="black")
    k.plates(.3, .534, "B4D C0P", f=False, rear_z=.012)
    k.exhaust([-.40, .40], .200, .034)
    k.side_text("POLICE", -.060, .612, .74, "blue", .130)
    k.side_text("TO PROTECT AND SELF-SERVE", -.090, .470, .92, "black", .056)
    k.b.side(rect(-.700, .528, .480, .536), "blue", .0045)
    k.b.side(rect(-.700, .516, .480, .522), "mustard", .0045)
    # belka świetlna z kloszami, syreną i strzałką
    y = 1.262
    rbox((0, y, -.250), (.90, .034, .185), "trim", .012, seg=2)
    for s in (1, -1):
        rbox((s * .285, y + .058, -.250), (.300, .088, .160), "beacon_blue" if s > 0 else "beacon_red", .032, seg=3)
        rbox((s * .285, y + .058, -.250), (.012, .092, .166), "chrome", .004, seg=1)
        rbox((s * .400, y - .014, -.250), (.070, .034, .230), "chrome", .010, seg=1)
    rbox((0, y + .056, -.250), (.230, .080, .150), "chrome", .022, seg=2)
    for i in range(4):
        rbox((0, y + .032 + i * .016, -.172), (.170, .006, .010), "black", .002, seg=1)
    # pączek z lukrem i posypką
    o = lathe([(.042 * math.sin(a), .072 + .042 * math.cos(a)) for a in [math.tau * i / 12 for i in range(12)]], "bun", 22, 60, True)
    o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    move(o, (.22, 1.272, -.545))
    o = lathe([(.044 * math.sin(a), .072 + .045 * math.cos(a)) for a in [math.pi * i / 9 for i in range(10)]] + [(.004, .040), (.004, .104)], "sausage", 22, 60, True)
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
    move(o, (.22, 1.276, -.545))
    for i in range(12):
        a = i * 2.4
        q = .055 + .032 * ((i * 7) % 5) / 5
        rbox((.22 + q * math.cos(a), 1.3195, -.545 + q * math.sin(a)), (.020, .007, .007), ("yellow", "blue", "white", "green")[i % 4], .002, (0, 53 * i, 0), seg=1)
    for x, z, h in ((-.30, -.70, .34), (.44, -1.12, .42)):                                   # anteny
        l = k.c if z > -1 else k.b
        y = k.top(x, z, l)
        cyl((x, y + .008, z), .014, .018, "y", "black", 10)
        sweep([(x, y, z), (x, y + h * .6, z - .02), (x, y + h, z - .07)], [.0055, .0045, .003], "trim", 5)
    k.end_text("DONUT DISTURB", 0, .345, .50, "white", .050)
    k.boot, k.badge, k.marker = False, None, .600
    return k


def karetka():
    """Karetka na podwoziu vana: kontener z zaokrąglonymi krawędziami, światła na każdym rogu."""
    k = Car((-.98, 1.02), .305, .22, rims="steel", x=.590)
    k.tail, k.boot, k.badge, k.flap = -1.70, False, None, 0
    k.body([(.14, .840), (1.02, .830), (1.36, .755), (1.52, .680), (1.60, .605)], [(.14, .695), (1.05, .700), (1.36, .680), (1.60, .590)], y0=.195, waist=.56, crease=.730,
           slot="white", flare=.034, form=.9, r=.055, h=.04, tuck=.06, tum=.02, end_r=.055, bow=(0, .115), dome=.012,
           nose=[(.195, .0), (.27, .026), (.39, .030), (.435, .022), (.465, .002), (.60, .0), (.64, .014)])
    k.cabin([(.14, .82), (.16, 1.32), (.23, 1.380), (.46, 1.390), (.62, 1.360), (1.26, .790)], [(.14, .670), (.7, .670), (1.26, .625)], .825, tum=.105, slot="white", r=.075, h=.040,
            end_r=.035, bow=(0, .105), barrel=.008)
    k.side_windows([(.250, .920)], lo=.036, m=.070, r=.030)
    k.screens(rear=False, mid=.40, top=1.290, m=.078, lo=.034, r=.045)
    _frame(k, -1.70, .16, tank=False)
    # kontener
    box = Loft([(-1.68, 1.600), (.060, 1.640), (.130, 1.560)], [(-1.68, .520), (.13, .520)], .725, 1.0, r=.070, tum=.015, tuck=0, slot="white", end_r=.030, h=.03, crown=.015, r_bot=.02, step=.3)
    for y0, y1, sl in ((.700, .860, "red"), (.655, .685, "red"), (.875, .890, "red")):
        box.side(rect(-2, y0, 1, y1), sl, .0035)
        box.patch(rect(-1, y0, 1, y1), "z", -1.5, -3, sl, .0035)
    box.side(rounded(rect(-.330, .985, .040, 1.360), .030), "seam", .0030, hole=rounded(rect(-.324, .991, .034, 1.354), .028))
    for s in (1, -1):
        box.pocket(rounded(rect(-.290, 1.150, .000, 1.400), .030), "x", s * .3, s * 1.2, .014, "glass", "seam")
        box.pocket(rounded([(s * .070, 1.080), (s * .560, 1.080), (s * .560, 1.420), (s * .070, 1.420)][::s], .035), "z", -1.4, -2.2, .014, "glass", "seam")
        for rot in (0, 60, 120):                            # gwiazda życia z obwódką
            c = (-1.330, 1.270)
            a = math.radians(rot)
            for hw, hh, sl, d in ((.048, .165, "white", .0042), (.040, .157, "blue", .0052)):
                q = [(c[0] + u * math.cos(a) - v * math.sin(a), c[1] + u * math.sin(a) + v * math.cos(a)) for u, v in ((-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh))]
                box.patch(q, "x", s * .3, s * 1.2, sl, d)
        sweep([(s * (box.x(-1.33, 1.27) + .008), 1.165, -1.330), (s * (box.x(-1.33, 1.27) + .008), 1.375, -1.330)], .008, "white", 6)
        q = [(s * (box.x(-1.33, 1.27) + .012), 1.190 + i * .016, -1.330 + .024 * math.sin(i * .9)) for i in range(11)]
        sweep(q, .006, "white", 5)
        for z in (-1.560, .000):                            # lampy na rogach w oprawach
            rbox((s * .640, 1.560, z), (.190, .110, .150), "trim", .020, seg=2)
            rbox((s * .665, 1.562, z), (.170, .084, .124), "beacon_red" if (s > 0) == (z < -1) else "beacon_blue", .022, seg=3)
        rbox((s * .715, 1.525, -.780), (.040, .055, .120), "head", .012, seg=2)                   # światło robocze
        rbox((s * .7375, 1.110, .075), (.022, .300, .024), "chrome", .008, seg=1)
        rbox((s * .7330, 1.020, -.300), (.016, .034, .090), "trim", .006, seg=1)
        rbox((s * .055, .955, -1.692), (.026, .150, .028), "chrome", .008, seg=2)
        for y in (.62, 1.00, 1.42):
            rbox((s * .680, y, -1.690), (.050, .050, .028), "trim", .010, seg=1)
        rbox((s * .7300, .560, -.420), (.020, .036, .62), "trim", .008, seg=1)
    box.patch(rect(-.003, .53, .003, 1.55), "z", -1.5, -3, "seam", .0040)
    box.patch(rounded(rect(-.655, .545, .655, 1.500), .04), "z", -1.5, -3, "seam", .0040, hole=rounded(rect(-.648, .552, .648, 1.493), .036))
    k.side_text("AMBULANCE", -.880, .985, .98, "red", .120, box)
    k.side_text("CASH OR ORGANS", -.800, .780, 1.10, "white", .085, box)
    k.end_text("DON'T DIE -", 0, 1.530, .50, "red", .050, loft=box)
    k.end_text("WE'RE STILL BILLING", 0, 1.458, .90, "red", .042, loft=box)
    k.end_text("NO REFUNDS", 0, .780, .70, "white", .085, loft=box)
    box.finish()
    rbox((0, 1.500, .120), (.90, .200, .060), "white", .024, seg=2)
    k.b.side(rect(.12, .700, 1.10, .7345), "red", .0040)
    k.b.side(rect(.12, .655, 1.10, .684), "red", .0040)
    # przód
    k.recess(rounded([(-.27, .480), (.27, .480), (.31, .610), (-.31, .610)], .030), .050, "black", "chrome", .010)
    k.bars(-.29, .29, (.508, .536, .564, .590), "chrome", .009, .014)
    k.headlamp(rounded([(.360, .490), (.67, .510), (.71, .690), (.430, .640)], [.02, .04, .04, .03]))
    k.front(rect(-1, .05, 1, .412), "trim", .014, True, .30, False)
    k.fog(.470, .295, .036, .004)
    o = text("AMBULANCE", (0, 0, 0), .46, "red", "+z", max_h=.050)
    o.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))        # napis lustrzany, jak na prawdziwej karetce
    o.data.flip_normals()
    for v in o.data.vertices:
        zz = k.surf(v.co.x, .700)[0] or 1.45
        v.co.y = -(k.surf(v.co.x, v.co.z + .700)[0] or zz) - .004
        v.co.z += .700
    k.doors([(.205, .960)], y0=.300, y1=.845, r=.045, slot="trim", cup="trim", hy=.105)
    k.hood_lines(1.26, 1.46, .47, .43, y=.685)
    for s in (1, -1):
        x = k.c.x(.90, .95)
        sweep([(s * (x - .02), .895, .955), (s * (x + .080), .900, .955), (s * (x + .085), .990, .950)], .012, "trim", 7)
        rbox((s * (x + .095), 1.005, .945), (.092, .205, .068), "white", .026, (0, -8 * s, 0), seg=3)
        rbox((s * (x + .099), 1.005, .912), (.070, .165, .010), "chrome", .004, (0, -8 * s, 0), seg=1)
    zf = k.surf(0, .345)[0] + .014
    rbox((0, .345, zf + .006), (.300, .088, .012), "black", .005, seg=1)
    rbox((0, .345, zf + .011), (.280, .072, .010), "white", .004, seg=1)
    text("H34RSE", (0, .345, zf + .0175), .22, "black", "+z", max_h=.045)
    y = 1.418
    rbox((0, y, .400), (.86, .030, .170), "trim", .012, seg=2)
    for s in (1, -1):
        rbox((s * .270, y + .056, .400), (.290, .086, .148), "beacon_blue" if s > 0 else "beacon_red", .032, seg=3)
    rbox((0, y + .050, .400), (.210, .072, .138), "head", .020, seg=2)
    _tail_bar(-1.725, .425, 1.34, "H34RSE")
    rbox((0, .330, -1.770), (1.00, .034, .150), "chrome", .010, seg=2)                       # stopień
    for i in range(7):
        rbox((-.42 + i * .14, .350, -1.770), (.085, .008, .110), "black", .002, seg=1)
    for s in (1, -1):
        rbox((s * .36, .375, -1.735), (.030, .090, .050), "trim", .006, seg=1)
    for z in (-1.10, -.45):                                   # klimatyzator i wywietrznik
        rbox((0, 1.655, z), (.34, .060, .260), "grey", .024, seg=2)
        for i in range(4):
            rbox((0, 1.688, z - .08 + i * .053), (.26, .008, .018), "black", .002, seg=1)
    return k


def straz():
    """Wóz strażacki: podwójna kabina, rolety, drabina, węże i dzwon."""
    k = _truck("red", wheels=(-.96, 1.08), top=1.44, z0=.42, z1=1.74, back=-1.76)
    _frame(k, -1.74, .44, tank=False)
    # zabudowa ze skrytkami
    z0, z1 = -1.72, .400
    rbox((0, .985, (z0 + z1) / 2), (1.400, .870, z1 - z0), "red", .030, seg=2)
    k.b.side(rect(0, .545, 1.500, .640), "white", .0040, inner=.4)
    k.b.side(rect(0, .535, 1.500, .545), "mustard", .0045, inner=.4)
    for s in (1, -1):
        rbox((s * .702, .592, (z0 + z1) / 2), (.008, .095, z1 - z0 - .03), "white", .002, seg=1)
        rbox((s * .703, .540, (z0 + z1) / 2), (.008, .010, z1 - z0 - .03), "mustard", .002, seg=1)
        for z, w in ((-1.385, .560), (-.660, .680), (.070, .560)):
            tube([(s * .706, y, zz) for zz, y in rounded(rect(z - w / 2, .680, z + w / 2, 1.330), .025)], .014, "chrome", 6)
            rbox((s * .694, 1.005, z), (.020, .640, w - .02), "grey", .004, seg=1)
            for i in range(12):
                rbox((s * .7055, .712 + i * .0525, z), (.010, .036, w - .035), "chrome", .005, seg=1)
            rbox((s * .714, .700, z), (.020, .022, .180), "trim", .008, seg=1)
        # relingi, węże tłoczne, toporek, poręcz
        sweep([(s * .650, 1.415, -1.64), (s * .650, 1.500, -1.60), (s * .650, 1.500, .30), (s * .650, 1.415, .35)], .013, "chrome", 8)
        for z in (-1.10, -.60, -.10):
            sweep([(s * .650, 1.415, z), (s * .650, 1.500, z)], .010, "chrome", 6)
        rbox((s * .610, 1.360, z0 - .012), (.150, .110, .046), "trim", .016, seg=2)
        rbox((s * .610, 1.360, z0 - .030), (.126, .086, .040), "beacon_red", .018, seg=3)
        for y, sl in ((.880, "hot"), (.790, "amber"), (.710, "white")):
            rbox((s * .610, y, z0 - .012), (.110, .076, .036), sl, .014, seg=2)
        rbox((s * .610, .795, z0 - .004), (.140, .280, .028), "chrome", .014, seg=2)
        sweep([(s * .470, .640, z0 - .010), (s * .470, .660, z0 - .055), (s * .470, 1.300, z0 - .055), (s * .470, 1.320, z0 - .010)], .012, "chrome", 8)
    # drabina wysuwana na obrotnicy
    for lvl, (w, z_a, z_b, y) in enumerate(((.250, -1.66, .72, 1.560), (.195, -1.50, .98, 1.612))):
        for x in (w, -w):
            rbox((x, y, (z_a + z_b) / 2), (.034, .060, z_b - z_a), "chrome", .008, seg=1)
        n = int((z_b - z_a) / .19)
        for i in range(n + 1):
            cyl((0, y, z_a + .06 + (z_b - z_a - .12) * i / n), .012, w * 2, "x", "chrome", 8)
    cyl((0, 1.460, -1.18), .200, .080, "y", "grey", 20)
    cyl((0, 1.500, -1.18), .150, .060, "y", "trim", 20)
    rbox((0, 1.480, .150), (.60, .060, .060), "trim", .012, seg=1)
    rbox((0, 1.650, .900), (.30, .030, .160), "trim", .010, seg=1)                             # kosz na końcu
    # pompa z tyłu: zwinięty wąż, zawory, manometry
    rbox((0, .960, z0 - .008), (.840, .620, .020), "trim", .012, seg=1)
    for i, r in enumerate((.195, .155, .115, .075)):
        o = lathe([(.022 * math.sin(a), r + .021 * math.cos(a)) for a in [math.tau * i / 8 for i in range(8)]], "cream", 26, 60, True)
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
        move(o, (-.170, 1.015, z0 - .040))
    cyl((-.170, 1.015, z0 - .040), .052, .060, "z", "red", 18)
    sweep([(-.170, .800, z0 - .045), (-.060, .770, z0 - .060), (.030, .745, z0 - .055)], .019, "cream", 8)
    cyl((.060, .740, z0 - .055), .022, .080, "x", "mustard", 12, .012)
    for x, y in ((.170, 1.160), (.300, 1.160)):
        cyl((x, y, z0 - .026), .048, .020, "z", "chrome", 18)
        cyl((x, y, z0 - .037), .041, .004, "z", "white", 18)
        rbox((x + .008, y + .008, z0 - .041), (.006, .044, .004), "red", 0, (0, 0, -40), seg=1)
    for x in (.150, .260, .370):
        cyl((x, .950, z0 - .040), .036, .060, "z", "chrome", 14)
        cyl((x, .950, z0 - .072), .045, .018, "z", "red", 14)
        for a in range(4):
            rbox((x, .950, z0 - .080), (.090, .014, .010), "mustard", .003, (0, 0, 45 * a), seg=1)
    text("KEEP BACK - WE'RE HOT", (0, 1.305, z0 - .0205), .76, "white", "-z", max_h=.055)
    for i in range(9):                                      # odblaskowe jodełki
        for s in (1, -1):
            if i < 5:
                rbox((s * (.045 + i * .090), .600, z0 - .004), (.052, .120, .010), ("yellow", "red")[i % 2], .001, (0, 0, 35 * s), seg=1)
    _tail_bar(-1.770, .395, 1.36, "H0T ST0F")
    rbox((0, .465, -1.800), (1.30, .026, .130), "chrome", .010, seg=2)
    # przód: chromowany zderzak-półka, wielki grill, dzwon, belka
    k.recess(rounded([(-.34, .555), (.34, .555), (.37, .760), (-.37, .760)], .035), .045, "black", "chrome", .015)
    k.bars(-.35, .35, (.590, .630, .670, .712), "chrome", .017, .010)
    z = k.surf(0, .655)[0]
    rbox((0, .655, z + .006), (.250, .082, .020), "red", .014, seg=2)
    text("FIRE", (0, .655, z + .0175), .20, "mustard", "+z", max_h=.052)
    k.headlamp(rounded([(.430, .560), (.70, .560), (.70, .740), (.450, .740)], [.02, .04, .04, .03]))
    k.front(rect(-1, .290, 1, .505), "chrome", .060, True, .30, False)
    k.front(rect(-1, .05, 1, .285), "trim", .010, True, .30, False)
    zf = k.surf(0, .400)[0] + .062
    rbox((0, .400, zf + .006), (.300, .088, .012), "black", .005, seg=1)
    rbox((0, .400, zf + .011), (.280, .072, .010), "white", .004, seg=1)
    text("H0T ST0F", (0, .400, zf + .0175), .22, "black", "+z", max_h=.045)
    for s in (1, -1):
        cyl((s * .400, .415, k.surf(.4, .4)[0] + .070), .045, .030, "z", "chrome", 16)
        cyl((s * .400, .415, k.surf(.4, .4)[0] + .087), .034, .004, "z", "black", 16)
        o = lathe([(-.090, .012), (-.060, .016), (.010, .026), (.060, .060), (.066, .058), (.020, .020)], "chrome", 18, 50)       # trąby
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))
        move(o, (s * .510, k.top(.51, 1.12, k.c) + .055, 1.140))
    yb = k.top(.40, .72, k.c)                               # dzwon na kabłąku
    sweep([(.310, yb, .72), (.310, yb + .160, .72), (.330, yb + .185, .72), (.470, yb + .185, .72), (.490, yb + .160, .72), (.490, yb, .72)], .012, "chrome", 7)
    o = lathe([(0, .078), (.010, .080), (.050, .056), (.090, .048), (.112, .020), (.120, .003)], "mustard", 20, 50)
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
    move(o, (.400, yb + .055, .72))
    ry = k.top(0, 1.24, k.c) + .012
    rbox((0, ry, 1.240), (1.06, .030, .170), "trim", .012, seg=2)
    for s in (1, -1):
        rbox((s * .355, ry + .058, 1.240), (.320, .090, .150), "beacon_red", .034, seg=3)
        rbox((s * .355, ry + .058, 1.240), (.012, .094, .156), "chrome", .004, seg=1)
    rbox((0, ry + .050, 1.240), (.330, .074, .130), "chrome", .022, seg=2)
    k.side_text("GRAB OUR POLE", .985, .752, .58, "yellow", .056)
    both("FIRE DEPT", .7075, .594, -.130, .72, "red", .066)
    return k


def smieciarka():
    """Śmieciarka: żebrowany kontener, zgniatacz z tyłu, worki, miś i muchy."""
    k = _truck("orange", wheels=(-.88, 1.04), top=1.40, z1=1.66, back=-1.70)
    _frame(k, -1.50, .40, tank=True)
    hop = Loft([(-1.30, 1.560), (-1.18, 1.610), (.26, 1.610), (.34, 1.540)], [(-1.30, .520), (.34, .520)], .690, .95, r=.090, tum=.05, tuck=.06, slot="green", end_r=.045, h=.03, crown=.02, step=.3, bow=(0, .02))
    for z in (-1.02, -.70, -.38, -.06, .22):               # żebra
        hop.side(rounded(rect(z - .028, .50, z + .028, 1.70), .0), "green", .020, True, .2)
        hop.patch(rect(-1, z - .028, 1, z + .028), "y", 1.2, 2, "green", .020, True)
    for y in (.560, 1.480):
        hop.side(rect(-2, y - .022, 1, y + .022), "green", .012, True, .3)
    k.side_text("WASTED POTENTIAL", -.480, 1.270, 1.34, "white", .125, hop, .0225)
    k.side_text("YOUR TRASH, OUR CAREER", -.480, 1.075, 1.30, "yellow", .078, hop, .0225)
    hop.finish()
    # zgniatacz: wielka paszcza z siłownikami i pasami ostrzegawczymi
    maw = Loft([(-1.74, 1.120), (-1.62, 1.420), (-1.46, 1.600), (-1.27, 1.640)], [(-1.74, .600), (-1.50, .470), (-1.27, .470)], .715, .90, r=.060, tum=.04, tuck=.04, slot="orange", end_r=.025,
               h=.03, crown=.0, step=.12)
    c = prism(rounded(rect(-.590, .700, .590, 1.250), .05), "z", -1.42, -2.2, "black")
    boolean(maw.ob, c, "DIFFERENCE")
    drop(c)
    for s in (1, -1):
        maw.patch([(-1.62, .56), (-1.36, .56), (-1.36, .66), (-1.62, .66)], "x", s * .2, s * 1.2, "black", .0035)
        for i in range(4):
            z = -1.60 + i * .062
            maw.patch([(z, .56), (z + .030, .56), (z + .060, .66), (z + .030, .66)], "x", s * .2, s * 1.2, "yellow", .0050)
        x = maw.x(-1.45, 1.2) + .030                          # siłowniki
        sweep([(s * x, .800, -1.560), (s * x, 1.180, -1.450)], .034, "yellow", 12)
        sweep([(s * x, 1.160, -1.456), (s * x, 1.440, -1.375)], .018, "chrome", 10)
        for y, z in ((.800, -1.560), (1.440, -1.375)):
            cyl((s * x, y, z), .040, .060, "x", "trim", 12)
        sweep([(s * .735, .760, -1.700), (s * .775, .760, -1.720), (s * .775, 1.200, -1.640), (s * .735, 1.200, -1.620)], .013, "yellow", 8)
        rbox((s * .560, .355, -1.790), (.250, .024, .180), "chrome", .008, seg=2)              # stopnie dla załogi
        for i in range(4):
            rbox((s * .560, .369, -1.850 + i * .040), (.21, .006, .016), "black", .001, seg=1)
        sweep([(s * .640, .360, -1.720), (s * .640, .500, -1.660)], .014, "trim", 6)
        rbox((s * .540, 1.655, -1.360), (.110, .024, .110), "trim", .008, seg=1)
        cyl((s * .540, 1.700, -1.360), .044, .070, "y", "amber", 14, .036)
        dome((0, 0, 0), .036, .020, 1, "amber", 14, 3).data.transform(Matrix.Translation(to_bl((s * .540, 1.735, -1.360))) @ Matrix.Rotation(math.radians(-90), 4, "X"))
    k.end_text("SMELLS LIKE A PENSION", 0, 1.330, .92, "black", .060, loft=maw)
    maw.finish()
    for i in range(12):
        rbox((-.55 + i * .10, .650, -1.722), (.055, .070, .010), ("yellow", "black")[i % 2], .001, (0, 0, 22), seg=1)
    # worki ze supełkami
    for x, y, z, r, a in ((.33, .845, -1.640, .165, 10), (-.02, .835, -1.690, .185, 60), (-.37, .850, -1.620, .160, 130), (.16, 1.040, -1.580, .150, 200), (-.19, 1.050, -1.590, .150, 280)):
        v, f = [], []
        n, m = 12, 8
        for i in range(m + 1):
            b = math.pi * i / m
            for j in range(n):
                t = math.tau * j / n
                q = r * (1 + .07 * math.sin(3 * t + a) * math.sin(b) + .05 * math.sin(5 * t + 2 * a) * math.sin(b)) * (math.sin(b) ** .8)
                v.append((x + q * math.cos(t), y + r * .92 * math.cos(b) * (1.0 if b > 1.5 else .95), z + q * math.sin(t)))
        for i in range(m):
            f += [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for j in range(n)]
        mk("bag", v, f, "trash", 60)
        cyl((x, y + r * .93, z), .034, .05, "y", "trash", 8, .016)
        for s in (1, -1):
            rbox((x + s * .030, y + r * .93 + .045, z), (.026, .060, .012), "yellow", .005, (0, a, -28 * s), seg=1)
    # porzucony miś
    bx, by, bz = -.40, 1.115, -1.640
    def ball(c, r, sl, n=12, m=6):
        for sg in (1, -1):
            dome((0, 0, 0), r, r, sg, sl, n, m).data.transform(Matrix.Translation(to_bl(c)))
    ball((bx, by, bz), .078, "wood")
    ball((bx, by + .115, bz - .012), .062, "wood")
    ball((bx, by + .100, bz - .062), .026, "bun", 10, 4)
    ball((bx, by + .108, bz - .086), .010, "black", 8, 3)
    for s in (1, -1):
        ball((bx + s * .046, by + .165, bz - .008), .024, "wood", 10, 4)
        ball((bx + s * .024, by + .128, bz - .066), .009, "black", 8, 3)
        ball((bx + s * .078, by + .025, bz - .020), .028, "wood", 10, 4)
        ball((bx + s * .046, by - .055, bz - .055), .032, "wood", 10, 4)
    rbox((.36, 1.010, -1.690), (.150, .012, .110), "cream", .004, (28, 20, 14), seg=1)          # pudełko po pizzy
    _tail_bar(-1.700, .470, 1.10, "ST1NKY", ("yellow", "black"))
    # przód
    k.recess(rounded([(-.32, .550), (.32, .550), (.35, .740), (-.35, .740)], .030), .045, "black", "trim", .014)
    k.bars(-.33, .33, (.585, .622, .660, .700), "trim", .015, .012)
    k.headlamp(rounded([(.410, .555), (.70, .555), (.70, .725), (.435, .725)], [.02, .04, .04, .03]))
    k.front(rect(-1, .05, 1, .490), "trim", .016, True, .30, False)
    zf = k.surf(0, .425)[0] + .014
    rbox((0, .425, zf + .006), (.300, .088, .012), "black", .005, seg=1)
    rbox((0, .425, zf + .011), (.280, .072, .010), "white", .004, seg=1)
    text("ST1NKY", (0, .425, zf + .0175), .22, "black", "+z", max_h=.045)
    k.fog(.470, .420, .036, .004)
    for i in range(6):
        for s in (1, -1):
            rbox((s * (.300 + i * .055), .325, k.surf(.30 + i * .055, .345)[0] + .017), (.028, .060, .006), ("yellow", "black")[i % 2], .001, (0, 8 * s * i, 24 * s), seg=1)
    ry = k.top(0, 1.12, k.c) + .010
    rbox((0, ry, 1.120), (.62, .026, .120), "trim", .010, seg=2)
    rbox((0, ry + .046, 1.120), (.56, .070, .100), "amber", .028, seg=3)
    for x in (-.52, .52):
        rbox((x, k.top(x, 1.22, k.c) + .008, 1.22), (.056, .022, .034), "amber", .009, seg=2)
    sweep([(-.540, .55, .345), (-.540, 1.480, .345), (-.540, 1.580, .300)], [.040, .040, .042], "chrome", 14)
    return k


FLEET = {
    "sedan": sedan, "kombi": kombi, "hatchback": hatchback, "garbus": garbus, "suv": suv, "terenowka": terenowka,
    "coupe": coupe, "supersport": supersport, "muscle": muscle, "pickup": pickup, "minivan": minivan,
    "kabriolet": kabriolet, "gruz": gruz, "dostawczak": dostawczak, "ciezarowka": ciezarowka, "foodtruck": foodtruck,
    "taxi": taxi, "policja": policja, "karetka": karetka, "straz": straz, "smieciarka": smieciarka,
    "maluch": maluch, "kamper": kamper, "elektryk": elektryk, "hotrod": hotrod,
    "limuzyna": limuzyna, "szkolny": szkolny, "lodziarnia": lodziarnia, "rajdowka": rajdowka,
}
