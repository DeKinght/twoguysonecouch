"""Drugi szlif oklein: ozdoby kładzione między tło a główny rysunek.

<nazwa>() zwraca dodatkową warstwę boku (rysowaną przodem w lewo, prawy bok odbija się sam),
<nazwa>_T / _F / _B (rysunek) przerabia gotową górę, przód albo tył.
"""
import math
import random

from designs import *
from designs import _mark, _scroll, _sparkle
from kit import *


def shade(w, h, top=.10, low=.26, y0=0):
    """Delikatne światło z góry i cień przy progu."""
    return define(f'<linearGradient id="ID" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{top}"/><stop offset=".35" stop-color="#fff" stop-opacity="0"/><stop offset=".55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="{low}"/></linearGradient>').join((f'<rect x="0" y="{y0}" width="{w}" height="{h}" fill="', '"/>'))


def soft(x, y, rx, ry, c, k=.7):
    """Miękka poświata."""
    f = define(f'<radialGradient id="ID"><stop offset="0" stop-color="{c}" stop-opacity="{k}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient>')
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{f}"/>'


def scatter(n, x0, x1, y0, y1, seed, one):
    r = random.Random(seed); return "".join(one(r, r.randint(x0, x1), r.randint(y0, y1)) for _ in range(n))


def sparks(n, x0, x1, y0, y1, seed, cols=("#ffe14a", "#ff9a1c", "#ff5a12")):
    return scatter(n, x0, x1, y0, y1, seed, lambda r, x, y: g(path(f"M0 0Q{r.randint(8,26)} {r.randint(-8,8)} {r.randint(20,60)} {r.randint(-14,4)}", st=r.choice(cols), sw=r.choice((4, 6, 9))), x, y) if r.random() < .5 else circ(x, y, r.choice((3, 5, 7)), r.choice(cols)))


def streaks(n, x0, x1, y0, y1, seed, cols, k=.5):
    return scatter(n, x0, x1, y0, y1, seed, lambda r, x, y: rect(x, y, r.randint(120, 620), r.choice((4, 7, 12)), r.choice(cols), 6, extra=f'opacity="{k*r.uniform(.4, 1):.2f}"'))


def cloud(w, c, k=1.0):
    """Płaska chmura z obłoczków, środek dołu w (0, 0)."""
    return f'<g opacity="{k}">' + rect(-w / 2, -w * .10, w, w * .10, c, w * .05) + circ(-w * .22, -w * .11, w * .12, c) + circ(0, -w * .16, w * .17, c) + circ(w * .22, -w * .11, w * .13, c) + "</g>"


# --- całe auto ----------------------------------------------------------------------------------------------------------------------

def gang():
    out = ""
    for pts, *_ in GANG:      # cienka jasna ramka w każdym kadrze i raster w rogu
        cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts)
        out += poly([(x + (cx - x) * .05, y + (cy - y) * .05) for x, y in pts], "none", "#ffffff", 5, 'opacity=".55"')
    r = random.Random(3); lit = "".join(rect(r.randint(10, 930), r.randint(640, 745), 12, 16, "#ffd65a", extra='opacity=".85"') for _ in range(70))
    heli = path("M-60 0C-60 -34 -20 -44 20 -40L150 -16V-2L30 14C-10 24 -60 20 -60 0ZM-8 -44V-62M-120 -64H110M150 -34V16M-46 34H40M-20 20V34M20 18V34", INK, INK, 9)
    return clip(lit + g(cloud(320, "#fff0c8", .55), 640, 150) + g(cloud(220, "#fff0c8", .4), 120, 110) + g(heli, 700, 330, -6, 1.0), rect(0, 0, 950, H, "#000")) + shade(950, H, .05, .2)


def gang_B(b):
    return b + "".join(g(_star, x, y, a, k) for _star in (star(46, "#ffcf3f", INK, 9),) for x, y, a, k in ((300, 210, -12, 1), (934, 230, 14, 1.1), (330, 760, 10, .8), (900, 750, -8, .9)))


def racing():
    out = streaks(26, 1000, 2300, 60, 730, 5, ("#c9d3e6", "#19b5c9", "#d9232e"), .45) + clip(rect(0, 640, 960, 600, "#7d0f18", extra='opacity=".35"') + stripes_band(), poly([(0, 900), (960, 860), (960, 1208), (0, 1208)], "#000"))
    out += path("M0 624L978 543L1590 -20", st="#ffffff", sw=9) + path("M1880 0L1190 662L1620 1208", st="#12264f", sw=8) + path("M2560 700L2010 1208", st="#ffffff", sw=9)
    return out + shade(W, H, .06, .24)


def stripes_band():
    return "".join(poly([(x, 1208), (x + 40, 1208), (x + 250, 840), (x + 210, 840)], "#ffffff", extra='opacity=".14"') for x in range(-200, 960, 90))


def racing_B(b):
    return b + streaks(12, 60, 800, 160, 380, 9, ("#c9d3e6", "#19b5c9"), .5)


def _ice(q, a=0):
    return g(rect(-q / 2, -q / 2, q, q, "#e8f8ff", q * .2, INK, 9, 'opacity=".95"') + poly([(-q * .3, -q * .34), (q * .06, -q * .34), (-q * .34, q * .08)], WHITE) + path(f"M{q*.3} {-q*.1}V{q*.28}H{-q*.05}", st="#8fd0ea", sw=8), 0, 0, a)


def pigwa():
    r = random.Random(8); drops = ""
    for i in range(34):       # bryzgi coli dookoła napisu
        t = r.uniform(0, math.tau); k = r.uniform(.9, 1.35); x, y, q = 1700 + 560 * k * math.cos(t), 380 + 300 * k * math.sin(t), r.uniform(8, 26)
        drops += g(path(f"M0 {-q*1.8:.0f}C{q:.0f} {-q*.4:.0f} {q:.0f} {q:.0f} 0 {q:.0f}C{-q:.0f} {q:.0f} {-q:.0f} {-q*.4:.0f} 0 {-q*1.8:.0f}Z", "#4a0a10", INK, 5) + path(f"M{-q*.35:.0f} {q*.2:.0f}q0 {-q*.5:.0f} {q*.3:.0f} {-q*.8:.0f}", st="#ff8f78", sw=5), round(x), round(y), round(math.degrees(t) + 90))
    return soft(1700, 380, 900, 460, "#ff9a5a", .55) + drops + "".join(g(_ice(q, a), x, y) for x, y, q, a in ((1420, 690, 96, 16), (2040, 730, 84, -20), (1010, 210, 70, 24), (2470, 160, 74, -14)))


def pigwa_B(b):
    return b.replace("</g>", "</g>", 1) + "".join(g(_ice(q, a), x, y) for x, y, q, a in ((350, 700, 100, 14), (880, 690, 90, -18), (860, 250, 70, 20)))


def _tomato(r):
    return circ(0, 0, r, "#d8322a", INK, 9) + circ(0, 0, r * .78, "#f0604a") + "".join(g(f'<ellipse cx="0" cy="{-r*.44}" rx="{r*.18}" ry="{r*.24}" fill="#ffc98a"/>', 0, 0, i * 60) for i in range(6)) + circ(0, 0, r * .12, "#ffc98a")


def _onion(r):
    return circ(0, 0, r, "none", INK, r * .52) + circ(0, 0, r, "none", "#f3e6f5", r * .34) + circ(0, 0, r, "none", "#a84a9a", r * .08)


def _chili(k=1.0):
    return g(path("M-90 10C-40 -30 40 -30 96 34C40 24 -20 46 -74 40C-100 38 -106 22 -90 10Z", "#e02a1c", INK, 10) + path("M-88 22C-112 8 -120 -12 -118 -30", st="#2f8f3a", sw=14) + path("M-50 6q40 -18 84 6", st="#ff8f78", sw=8), 0, 0, 0, k)


def kebab():
    wood = soft(1785, 420, 700, 380, "#fff6c0", .8)
    return wood + "".join(g(f, x, y, a, k) for f, x, y, a, k in ((_tomato(60), 1100, 700, 0, 1), (_tomato(46), 2475, 650, 20, 1), (_onion(44), 1400, 650, 0, 1), (_onion(34), 2170, 190, 0, 1), (_chili(), 1405, 185, -24, .9), (_chili(), 2160, 690, 16, .9), (_tomato(38), 1300, 560, 0, 1))) + \
        "".join(path(f"M{x} 150c-24 -26 24 -50 0 -78", st="#ffffff", sw=11, extra='opacity=".7"') for x in (1150, 1195, 1240, 2335, 2380, 2425)) + shade(W, H, .0, .2)


def kebab_B(b):
    return b + g(_tomato(60), 330, 690) + g(_onion(46), 900, 680) + g(_chili(), 880, 260, -30, .9) + g(_chili(), 350, 280, 24, .8) + "".join(path(f"M{x} 200c-24 -26 24 -50 0 -70", st="#ffffff", sw=11, extra='opacity=".7"') for x in (570, 617, 664))


def taxi():
    out = f'<g opacity=".30">{g(skyline(2700, 420, "#d98400", 21), -60, 592)}</g><g opacity=".32">{g(skyline(2700, 260, "#b86a00", 27, "#ffe27a"), -30, 592)}</g>'
    return out + soft(1735, 300, 700, 260, "#fff3a8", .85) + rect(0, 940, W, 270, "#17151a") + rect(0, 926, W, 10, "#fff7e0") + shade(W, H, .10, .15)


def taxi_B(b):
    return b + g(skyline(1400, 420, "#d98400", 21), -60, 770, extra='opacity=".4"') + g(skyline(1400, 260, "#b86a00", 27, "#ffe27a"), -30, 770, extra='opacity=".5"') + rect(236, 300, 762, 190, "#17151a", 30, "#fff7e0", 12) + g(text("OFF DUTY", 170, "wysoki", "#ffcb1f", gap=12), 617, 400)


def plomienie():
    return sparks(60, 1500, 2540, 40, 960, 6) + sparks(26, 420, 950, 620, 1000, 9)


def plomienie_B(b):
    return b + sparks(46, 230, 1000, 160, 620, 12)


def plomienie_T(b):
    return b + sparks(50, 1700, 2540, 60, 1180, 15)


def _hole(r):
    return "".join(g(path(f"M0 0L{r*2.2} {-r*.2}L{r*1.5} {r*.35}Z", "#c9ccbf"), 0, 0, i * 51 + 10) for i in range(7)) + circ(0, 0, r * 1.25, "#8d9180") + circ(0, 0, r, "#12140d")


def rekin():
    soot = soft(620, 330, 420, 200, "#0c0f08", .38) + soft(1760, 900, 700, 200, "#0c0f08", .30)
    holes = "".join(g(_hole(q), x, y) for x, y, q in ((1100, 600, 13), (1178, 640, 11), (1262, 665, 14), (1970, 190, 13), (1990, 610, 12), (2440, 330, 13), (2470, 420, 10), (840, 215, 11)))
    scratch = scatter(46, 60, 2500, 60, 960, 5, lambda r, x, y: path(f"M{x} {y}l{r.randint(20, 110)} {r.randint(-16, 16)}", st="#cfd3c4", sw=r.choice((2, 3, 4)), extra=f'opacity="{r.uniform(.3, .8):.2f}"'))
    return soot + scratch + holes + shade(W, H, .14, .12)


def rekin_B(b):
    return b + "".join(g(_hole(q), x, y) for x, y, q in ((300, 250, 14), (380, 300, 12), (900, 700, 14), (870, 260, 12))) + shade(END, H, .1, .15)


def zachod():
    out = soft(1760, 470, 760, 480, "#ffe27a", .6) + "".join(g(cloud(w, c, k), x, y) for x, y, w, c, k in ((1390, 150, 260, "#ff6fa8", .55), (2190, 330, 260, "#ff6fa8", .5), (1430, 420, 300, "#ffb46a", .6), (2120, 380, 340, "#ffb46a", .55), (200, 130, 340, "#a02a9a", .55), (700, 180, 280, "#a02a9a", .5)))
    birds = "".join(path(f"M{x-22} {y}q12 -16 22 0q10 -16 22 0", st="#22104a", sw=7) for x, y in ((1400, 180), (1460, 150), (1520, 190), (2050, 300), (2110, 275)))
    r = random.Random(4); shimmer = "".join(rect(r.randint(0, W), y, r.randint(60, 260), 7, r.choice(("#ffd65a", "#ff9ac0", "#c04aa8")), 4, extra=f'opacity="{r.uniform(.35, .8):.2f}"') for y in range(765, 990, 20) for _ in range(7))
    # niebo leży za miastem, więc ozdoby nieba rysujemy tylko nad dachami
    return clip(out + birds, rect(0, 0, W, 470, "#000")) + shimmer


def zachod_B(b):
    r = random.Random(4)
    return b + "".join(rect(r.randint(0, END), y, r.randint(40, 180), 6, r.choice(("#ffd65a", "#ff9ac0", "#c04aa8")), 3, extra=f'opacity="{r.uniform(.35, .8):.2f}"') for y in range(795, 880, 16) for _ in range(6)) + "".join(path(f"M{x-20} {y}q11 -15 20 0q9 -15 20 0", st="#22104a", sw=7) for x, y in ((520, 260), (580, 235), (700, 280)))


def _crown(q, c="#ffc928"):
    return path(f"M{-q} {q*.5}L{-q*1.1} {-q*.45}L{-q*.5} {q*.05}L0 {-q*.7}L{q*.5} {q*.05}L{q*1.1} {-q*.45}L{q} {q*.5}Z", c, INK, q * .16) + path(f"M{-q*.8} {q*.28}H{q*.8}", st=WHITE, sw=q * .10)


def _arrow(q, c):
    return path(f"M{-q} {q*.2}C{-q*.4} {-q*.5} {q*.1} {-q*.4} {q*.5} {-q*.2}L{q*.4} {-q*.55}L{q*1.1} 0L{q*.35} {q*.5}L{q*.45} {q*.12}C{q*.1} {-q*.05} {-q*.4} {-q*.05} {-q*.8} {q*.55}Z", c, INK, q * .11)


def graffiti():
    spray = scatter(150, 980, 2520, 40, 740, 6, lambda r, x, y: circ(x, y, r.choice((3, 4, 6, 9)), r.choice(("#ffffff", "#fff36b", "#6ff3ff", "#ff9ad5"))))
    bubbles = "".join(circ(x, y, q, "none", c, 9) + circ(round(x - q * .3), round(y - q * .3), round(q * .18), WHITE) for x, y, q, c in ((1120, 330, 34, "#6ff3ff"), (2420, 250, 40, "#fff36b"), (2455, 470, 24, "#ff9ad5"), (1060, 430, 20, "#fff36b"), (2300, 130, 22, "#6ff3ff")))
    return spray + bubbles + g(_crown(74), 2160, 105, 10) + shade(W, H, .0, .3)


def graffiti_B(b):
    return b + g(_crown(80), 617, 270, -4) + scatter(70, 230, 1000, 160, 860, 6, lambda r, x, y: circ(x, y, r.choice((3, 4, 6, 9)), r.choice(("#ffffff", "#fff36b", "#6ff3ff", "#ff9ad5"))))


def _ekg(x0, x1, y, k=1.0, period=420):
    d, x = f"M{x0} {y}", x0
    while x < x1:
        d += f"h{period*.34:.0f}q{12*k:.0f} {-34*k:.0f} {30*k:.0f} 0h{18*k:.0f}l{12*k:.0f} {24*k:.0f}l{26*k:.0f} {-150*k:.0f}l{30*k:.0f} {190*k:.0f}l{20*k:.0f} {-64*k:.0f}h{20*k:.0f}q{20*k:.0f} {-48*k:.0f} {44*k:.0f} 0h{period*.2:.0f}"; x += period * .54 + 212 * k
    return d


def pogotowie():
    line = _ekg(-60, W, 500, .62)
    out = rect(0, 0, W, 540, grad("#ffffff", "#e3ecf2")) + path(line, st="#e2231a", sw=9, extra='opacity=".28"')
    out += f'<g opacity=".10">{"".join(path(f"M{x} 0V540", st="#1e63c4", sw=3) for x in range(0, W, 54))}{"".join(path(f"M0 {y}H{W}", st="#1e63c4", sw=3) for y in range(0, 540, 54))}</g>'
    gloss = rect(0, 560, W, 52, "#ffffff", extra='opacity=".30"') + rect(0, 740, W, 52, "#000000", extra='opacity=".14"')
    return out + gloss + "".join(poly([(x, 990), (x + 46, 990), (x + 106, 1208), (x + 60, 1208)], WHITE, extra='opacity=".9"') for x in range(-60, W, 130))


def pogotowie_T(b):
    return b + f'<g opacity=".10">{"".join(path(f"M{x} 0V{TOP}", st="#1e63c4", sw=3) for x in range(964, W, 60))}{"".join(path(f"M964 {y}H{W}", st="#1e63c4", sw=3) for y in range(0, TOP, 60))}</g>'


def moro():
    r = random.Random(4)
    speck = scatter(260, 0, W, 0, 1000, 7, lambda r, x, y: rect(x // 10 * 10, y // 10 * 10, 10, 10, r.choice(MORO)))
    mud = "".join(g(splat(r.randint(26, 70), "#4a3520", r.randint(0, 999), 9, 10, True), x, r.randint(900, 1010), extra='opacity=".85"') for x in range(40, W, 190))
    net = "".join(path(f"M{x} 0q30 60 -10 120q-30 60 14 130", st="#151b11", sw=5, extra='opacity=".45"') for x in range(1000, 2520, 74))
    leaves = scatter(46, 980, 2500, 10, 210, 8, lambda r, x, y: g(path("M0 0C14 -26 46 -30 66 -8C46 14 16 18 0 0Z", r.choice(("#5d6b3a", "#7b8a4c", "#37452a", "#a89a63")), "#151b11", 5), x, y, r.randint(0, 360), r.uniform(.7, 1.3)))
    return speck + net + leaves + mud + shade(W, H, .06, .22)


def moro_B(b):
    return b + scatter(40, 0, END, 10, 200, 3, lambda r, x, y: g(path("M0 0C14 -26 46 -30 66 -8C46 14 16 18 0 0Z", r.choice(("#5d6b3a", "#7b8a4c", "#37452a", "#a89a63")), "#151b11", 5), x, y, r.randint(0, 360), r.uniform(.7, 1.3))) + g(star(120, CREAM), 617, 480)


def idolka():
    r = random.Random(5); speed = "".join(poly([(1330, 420), (1330 + 1500 * math.cos(a), 420 + 1500 * math.sin(a)), (1330 + 1500 * math.cos(a + d), 420 + 1500 * math.sin(a + d))], WHITE, extra=f'opacity="{k:.2f}"') for a, d, k in ((r.uniform(0, 6.28), r.uniform(.01, .035), r.uniform(.12, .35)) for _ in range(46)))
    branch = path("M2560 60C2420 70 2330 40 2230 90M2440 66C2400 110 2380 120 2330 130M2360 62C2330 30 2300 20 2270 22", st="#5a1a4a", sw=13)
    flower = lambda q: "".join(g(path(f"M0 0C{-q*.7} {-q*.5} {-q*.5} {-q*1.2} 0 {-q}C{q*.5} {-q*1.2} {q*.7} {-q*.5} 0 0Z", "#ffd3e6", "#d11a7c", 5), 0, 0, i * 72) for i in range(5)) + circ(0, 0, q * .2, "#ffcf3f", "#d11a7c", 4)
    return clip(speed, rect(964, 0, 1600, H, "#000")) + g(fade("#ffffff", 700, 330, 270, .5), 1870, 0, extra='opacity=".45"') + branch + "".join(g(flower(q), x, y, a) for x, y, q, a in ((2240, 92, 34, 0), (2330, 40, 28, 20), (2340, 128, 26, 40), (2430, 74, 36, 10), (2510, 60, 30, 50)))


def lowrider():
    fan = lambda x, y, r, a0: "".join(poly([(x, y)] + [(x + r * math.cos(math.radians(a0 + i * 7 + e)), y + r * math.sin(math.radians(a0 + i * 7 + e))) for e in (0, 3.5)], "#e060ff") for i in range(26))
    flake = scatter(620, 0, W, 0, 1000, 6, lambda r, x, y: circ(x, y, r.choice((2, 2, 3, 4)), r.choice(("#ffd9ff", "#ff9aff", "#ffe58a")), extra=f'opacity="{r.uniform(.3, .9):.2f}"'))
    au = grad(*GOLD); corner = "".join(g(_scroll(.26, au, 22), x, y, a) for x, y, a in ((1090, 128, 0), (2380, 128, 0)))
    return f'<g opacity=".22">{fan(1735, 520, 1500, 180)}</g>' + soft(1735, 300, 640, 260, "#ff7aff", .45) + flake + g(_scroll(.34, au, 16), 700, 190, 0) + path("M90 250H470M930 250H880", st=au, sw=6)


def lowrider_B(b):
    return b + scatter(200, 0, END, 0, 900, 6, lambda r, x, y: circ(x, y, r.choice((2, 2, 3, 4)), r.choice(("#ffd9ff", "#ff9aff", "#ffe58a")), extra=f'opacity="{r.uniform(.3, .9):.2f}"'))


def _rock(q, seed, c="#8a7fa8", d="#5a4f7c"):
    r = random.Random(seed); pts = [(q * r.uniform(.72, 1.1) * math.cos(i * math.tau / 10), q * r.uniform(.72, 1.1) * math.sin(i * math.tau / 10)) for i in range(10)]
    return poly(pts, c, INK, 9) + "".join(circ(round(q * u), round(q * v), round(q * z), d, INK, 4) for u, v, z in ((-.3, -.2, .18), (.28, .2, .22), (.12, -.42, .10), (-.32, .38, .11)))


def kosmos():
    comet = g(path("M0 0L520 -96L470 -20L540 30L60 22Z", "#6ff3ff", extra='opacity=".55"') + path("M0 0L330 -52L300 14Z", WHITE, extra='opacity=".8"') + circ(6, 4, 30, WHITE, INK, 9), 430, 260, -14, .8)
    belt = "".join(g(_rock(q, i), x, y, i * 40) for i, (x, y, q) in enumerate(((1090, 640, 46), (1200, 690, 26), (1020, 560, 20), (2440, 560, 52), (2350, 650, 30), (2470, 690, 24), (1310, 140, 24), (2010, 150, 30), (850, 680, 34), (330, 640, 24))))
    return soft(1640, 460, 620, 420, "#ff7a3c", .28) + comet + belt


def spadlo():
    speed = "".join(rect(x, y, 13, h, "#ffb91a", 6, extra='opacity=".55"') for x, y, h in ((1050, 40, 110), (1110, 24, 150), (1180, 40, 90), (1260, 16, 130), (1340, 36, 120), (1410, 20, 90), (1470, 60, 120)))
    r = random.Random(3); bits = "".join(g(poly([(-16, -10), (14, -16), (20, 10), (-10, 14)], r.choice(("#ecbc7c", "#d79a55", "#a86c33")), INK, 6), r.randint(1010, 1540), r.randint(620, 720), r.randint(0, 360), r.uniform(.6, 1.4)) for _ in range(26))
    peanuts = "".join(g(path("M-20 -8C-10 -20 10 -4 20 -12C32 0 24 14 12 12C0 10 -10 18 -20 10C-28 4 -26 -2 -20 -8Z", "#fff1d6", INK, 5), r.randint(1000, 1560), r.randint(560, 740), r.randint(0, 360), r.uniform(.7, 1.2)) for _ in range(18))
    return clip(soft(1990, 380, 760, 420, "#a86c33", .7) + f'<g opacity=".12">{rays(1990, 380, 1500, 26, "#ffb91a")}</g>' + speed + bits + peanuts + shade(W, H, .04, .3), rect(964, 0, 1600, H, "#000"))


def rdza():
    r = random.Random(8); prim = "".join(g(splat(q, c, i + 70, 6, 0, True), x, y, extra='opacity=".9"') for i, (x, y, q, c) in enumerate(((1560, 220, 150, "#8b9096"), (700, 520, 90, "#8b9096"), (260, 760, 110, "#9a5a4a"))))
    scratch = scatter(70, 40, 2500, 40, 960, 9, lambda r, x, y: path(f"M{x} {y}q{r.randint(30, 90)} {r.randint(-20, 20)} {r.randint(80, 210)} {r.randint(-26, 26)}", st=r.choice(("#dfeae6", "#2f6660")), sw=r.choice((2, 3, 5)), extra=f'opacity="{r.uniform(.4, .9):.2f}"'))
    dent = "".join(f'<ellipse cx="{x}" cy="{y}" rx="{q}" ry="{q*.7:.0f}" fill="none" stroke="#2f6660" stroke-width="8" opacity=".7"/>' + path(f"M{x-q*.6:.0f} {y+q*.45:.0f}q{q*.6:.0f} {q*.35:.0f} {q*1.2:.0f} 0", st="#d6efe9", sw=8) for x, y, q in ((1330, 450, 60), (2240, 250, 0.1), (2050, 480, 46), (900, 830, 40)))
    return prim + scratch + dent + shade(W, H, .10, .28)


def rdza_B(b):
    return b + shade(END, H, .08, .25)


def nie_policja():
    wedge = poly([(300, 1208), (420, 0), (446, 0), (326, 1208)], "#c9ced8") + poly([(2250, 0), (2276, 0), (2156, 1208), (2130, 1208)], "#c9ced8") + poly([(2296, 0), (2310, 0), (2190, 1208), (2176, 1208)], "#2a62d8")
    grid = f'<g opacity=".55">{g(fade("#d5dae4", 900, 380, 270, .55), 1180, 0)}</g>'
    low = "".join(poly([(x, 1000), (x + 50, 1000), (x + 110, 870), (x + 60, 870)], "#e6e9f0") for x in range(990, 2120, 110))
    stars_ = "".join(g(star(26, "#2a62d8"), x, 800) for x in range(1130, 2060, 460))
    return grid + low + wedge + stars_ + g(star(110, "#e8b93a", INK, 12), 200, 330) + shade(W, H, .05, .2)


def nie_policja_T(b):
    return b + rect(420, 0, 26, TOP, "#c9ced8") + rect(980, 0, 40, TOP, "#2a62d8") + rect(2440, 0, 40, TOP, "#e2231a")


def _leafy(q):
    return path(f"M0 {q}C{-q*.9} {q*.4} {-q*.8} {-q*.6} 0 {-q}C{q*.8} {-q*.6} {q*.9} {q*.4} 0 {q}Z", "#3f9b3c", INK, 9) + path(f"M0 {q*.8}V{-q*.6}M0 {q*.2}L{-q*.4} {-q*.1}M0 {q*.2}L{q*.4} {-q*.1}M0 {-q*.2}L{-q*.3} {-q*.45}M0 {-q*.2}L{q*.3} {-q*.45}", st="#a5dc7a", sw=6)


def pizza():
    mush = path("M-52 0C-52 -48 52 -48 52 0C40 14 18 12 16 8V44C10 56 -10 56 -16 44V8C-18 12 -40 14 -52 0Z", "#fff1d6", INK, 9) + path("M-34 -6q34 -22 68 0", st="#d9b98a", sw=6)
    return soft(1385, 420, 520, 330, "#6fe08a", .45) + "".join(g(f, x, y, a, k) for f, x, y, a, k in ((_leafy(46), 1050, 560, -30, 1), (_leafy(38), 1740, 230, 40, .9), (_tomato(48), 1060, 240, 0, 1), (mush, 1700, 610, 20, 1), (mush, 1150, 640, -24, .8), (_leafy(34), 2500, 690, 20, 1), (_tomato(38), 2490, 170, 0, 1), (_chili(), 1790, 705, 10, .7))) + shade(W, H, .0, .16)


def pizza_B(b):
    return b + g(_leafy(44), 300, 330, -30) + g(_tomato(48), 930, 330) + g(_leafy(38), 930, 600, 40) + g(_tomato(40), 310, 610)


def ameryka():
    rays_ = clip(f'<g opacity=".13">{rays(1480, 380, 1500, 22, "#ffd23f")}</g>', rect(964, 0, 1600, H, "#000"))
    return rays_ + soft(1475, 360, 700, 480, "#fff6d8", .85)


# --- subtelne ------------------------------------------------------------------------------------------------------------------------------

def szyldzik():
    return rect(1000, 76, 1470, 390, "none", 34, "#f4efe2", 5) + rect(1014, 90, 1442, 362, "none", 26, "#f4efe2", 2) + "".join(g(star(17, "#f4efe2"), x, y) for x, y in ((1040, 116), (2430, 116), (1040, 428), (2430, 428)))


def retro():
    return clip("".join(circ(2290, 210, 150 - i * 34, c) for i, c in enumerate(RETRO)), rect(2100, 46, 420, 164, "#000")) + "".join(rect(2130, 222 + i * 17, 320, 9 - i * 2, RETRO[1]) for i in range(4))


def dwukolor():
    return path("M1010 640C1500 640 2000 600 2470 520", st="#d8b04a", sw=3) + g(_mark(62, "#d8b04a"), 2330, 330)


def bok():
    return g(fade("#f4efe2", 420, 420, 90, .55), 2060, 560, extra='opacity=".75"') + "".join(rect(1720, y, w, 9, "#f4efe2", extra=f'opacity="{k}"') for y, w, k in ((560, 640, .95), (582, 560, .7), (604, 470, .45)))


def kreski():
    au = "#e8c15a"; return g(_scroll(.62, au, 11), 1735, 372) + g(star(20, au), 1735, 150) + "".join(circ(1735 + d * i, 150, 6, au) for d in (-1, 1) for i in (48, 74, 100, 126)) + path("M1130 150H1560M1910 150H2340", st=au, sw=4)
