"""Projekty oklein. Funkcja <nazwa>(s) rysuje bok (kit.Side), <nazwa>_T / _F / _B: górę, przód i tył. Wymiary i pomoce: kit.py."""
import math
import random

from kit import *

ALL = ["gang", "racing", "pigwa", "kebab", "taxi", "free_candy", "plomienie", "rekin", "zachod", "graffiti", "pogotowie", "moro", "idolka",
       "lowrider", "kosmos", "fala", "spadlo", "rdza", "naklejki", "chomik", "nie_policja",
       "pasy", "retro", "dwukolor", "szyldzik", "tonwton", "karbon", "kreski", "bok", "panterka", "dolary", "dolary_lakier", "pizza", "ameryka", "kasyno"]


def free_candy(s):
    s.put(1735, 440, f'<image href="file://{ROOT}/tools/liveries/art/free_candy.png" x="-610" y="-385" width="1220" height="744"/>')


# --- Wielka Przeprowadzka: okładka gry z naszą obsadą -------------------------------------------------------------------------------------

GANG = [  # (wielokąt, tło od, do, postać, x, dół, wysokość, odbicie)
    ([(964, 0), (1330, 0), (1270, 470), (964, 430)], "#ff9a2e", "#e2452a", "kark", 1120, 520, 500, False),
    ([(1330, 0), (1790, 0), (1760, 400), (1277, 400)], "#1fb8b2", "#0c5c78", "babcia_zla", 1530, 470, 450, False),
    ([(1790, 0), (2200, 0), (2230, 440), (1758, 440)], "#ffd23f", "#f08a1c", "boss", 1995, 540, 540, False),
    ([(2200, 0), (2560, 0), (2560, 520), (2235, 520)], "#e34a86", "#7a2583", "tonya", 2375, 600, 560, False),
    ([(964, 430), (1270, 470), (1277, 400), (1500, 400), (1450, 1208), (964, 1208)], "#7b3fc4", "#3a1f7a", "ziomek", 1180, 1010, 580, True),
    ([(2010, 440), (2230, 440), (2235, 520), (2560, 520), (2560, 1208), (2050, 1208)], "#35a853", "#145a45", "taryfiarz", 2330, 1080, 520, False),
    ([(1500, 400), (1760, 400), (1758, 440), (2010, 440), (2050, 1208), (1450, 1208)], "#ffb03a", "#e8552b", None, 0, 0, 0, False),
]


def gang(s):
    back = rect(0, 0, W, H, grad("#ff8a3c", "#f0437a", "#5b2a86")) + circ(300, 420, 330, "#ffd65a") + g(skyline(1100, 330, "#3b1d5e", 4), 0, 760) + rect(0, 756, 970, 460, "#2a1446")
    back += g(palm(560, INK, .16, 2), 905, 700) + g(palm(420, INK, -.14, 5), 250, 660) + f'<g opacity=".35">{fade("#ffcf5a", 970, 700, 270, .8)}</g>'
    for pts, a, b, who, x, y, h, fl in GANG:
        inside = poly(pts, grad(a, b))
        cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts)
        inside += f'<g opacity=".22">{rays(cx, cy + 60, 900, 14, WHITE, .1)}</g>'
        if who:
            inside += g(img(who, h, fl), x, y)
        back += clip(inside, poly(pts, "#000")) + poly(pts, "none", INK, 22)
    back += path("M964 0V1208", st=INK, sw=26)
    s.bg(back)
    s.put(1735, 555, text("GRAND THEFT", fit("GRAND THEFT", "plakat", 760), "plakat", WHITE, [(46, INK)], (10, 16, INK), skew=4))
    s.put(1735, 688, text("COUCH", fit("COUCH", "plakat", 560), "plakat", "#ffcf3f", [(46, INK)], (10, 16, INK), skew=4))


def gang_T():
    out = rect(0, 0, W, TOP, grad("#f0437a", "#ff8a3c", "#ffd65a", a=0)) + f'<g opacity=".3">{rays(1735, 618, 3200, 26, WHITE)}</g>'
    return out + g(img("para", 640), 1735, 960) + g(text("2 GUYS 1 COUCH", 130, "gruby", "#ffcf3f", [(46, INK)], (8, 14, INK)), 1735, 210)


def gang_F():
    return rect(0, 0, END, H, grad("#ff8a3c", "#f0437a", "#5b2a86")) + g(text("GRAND THEFT COUCH", 92, "plakat", WHITE, [(24, INK)], (4, 7, INK)), 617, 108) + g(skyline(1300, 150, INK, 9), -20, 742) + rect(0, 740, END, 470, "#2a1446")


def gang_B():
    out = rect(0, 0, END, H, grad("#1fb8b2", "#0c5c78")) + f'<g opacity=".25">{rays(617, 640, 1100, 18, WHITE)}</g>' + g(img("para", 330), 617, 640)
    return out


# --- Kanapex Racing: wyścigówka ze sponsorami --------------------------------------------------------------------------------------------

def _race_bg(w, h, k=0):
    return rect(0, 0, w, h, "#f4f1ea")


def racing(s):
    b = _race_bg(W, H)
    b += poly([(0, 1208), (0, 640), (980, 560), (1500, 1208)], "#d9232e") + poly([(0, 640), (980, 560), (1560, 0), (1740, 0), (1050, 640), (1510, 1208), (1410, 1208), (950, 660), (0, 730)], "#12264f")
    b += poly([(1790, 0), (1860, 0), (1160, 660), (1600, 1208), (1540, 1208), (1090, 656)], "#19b5c9") + poly([(2560, 1208), (2560, 520), (2280, 760), (1840, 1208)], "#d9232e") + poly([(2560, 430), (2560, 520), (1840, 1208), (1750, 1208)], "#12264f")
    b += clip(g(fade("#12264f", 1500, 420, 90, .55), 1060, 790), poly([(1230, 780), (2240, 780), (1840, 1208), (1600, 1208)], "#000")) + checker(2330, 0, 230, 230, 5, "#12264f", None)
    b += clip(g(fade("#ffffff", 700, 420, 180, .5), 0, 800), rect(0, 780, 800, 430, "#000"))
    s.bg(b)
    navy = "#12264f"
    s.put(1215, 270, circ(0, 0, 178, WHITE, navy, 24) + text("21", 236, "wojsko", navy))
    s.put(1960, 215, text("DEAD LAST", fit("DEAD LAST", "plakat", 940), "plakat", "#d9232e", [(40, WHITE), (22, navy)], (10, 14, navy), skew=12)); s.put(1950, 345, text("RACING TEAM · STILL COUNTS AS FINISHING", 48, "wysoki", navy, gap=2))
    # główny sponsor wielki i pod kątem, średni wzdłuż pasów, reszta drobnicą za kołem
    s.put(1960, 505, mark("kurz", 740, "#8dff2a", INK, 14, (8, 11, "#3b0f86"), "#6a24c0"), -7)
    s.put(1322, 535, mark("flak", 400, INK, WHITE), -44)
    s.put(1520, 706, mark("sprezyna", 340, "#ff7a12", navy), -7); s.put(1920, 690, mark("bigos", 380, "#27a043", WHITE, 8, None), -7)
    s.put(2300, 690, mark("lokiec", 320, "#c03418", WHITE), -7)
    s.put(2300, 900, mark("pigwa", 330, WHITE, navy, 0), -7)
    small = ("sloik", "tasmex", "gips", "wersal", "kanapex", "dwoch")
    for i, k in enumerate(small):
        s.put(1078 + 150 * (i % 2), 778 + 60 * (i // 2), brand(k), 0, .42)
    s.put(1153, 958, brand("lokiec"), 0, .42)
    for i, k in enumerate(("flak", "bigos", "sprezyna", "tasmex", "gips")):       # słupek przy tylnej krawędzi kabiny
        s.put(893, 792 + 44 * i, brand(k), 0, .31)
    s.put(560, 668, mark("sloik", 330, WHITE, navy, 6)); s.put(182, 700, text("21", 120, "wojsko", WHITE, skew=8))


def racing_T():
    b = _race_bg(W, TOP) + rect(0, 400, W, 190, "#d9232e") + rect(0, 646, W, 190, "#d9232e") + rect(0, 370, W, 14, "#12264f") + rect(0, 852, W, 14, "#12264f")
    return b + g(circ(0, 0, 330, WHITE, "#12264f", 34) + text("21", 420, "wojsko", "#12264f"), 1735, 618, 90) + g(mark("pigwa", 620, WHITE, INK, 0, None, "#d9232e"), 190, 618, 90) + g(mark("kurz", 560, "#8dff2a", INK, 10, None, "#6a24c0"), 675, 618, 90) + g(mark("flak", 900, WHITE, "#12264f", 8), 1130, 618, 90) + g(mark("kurz", 900, "#8dff2a", INK, 10, None, "#6a24c0"), 2320, 618, 90)


def racing_F():
    b = _race_bg(END, H) + rect(400, 0, 190, H, "#d9232e") + rect(646, 0, 190, H, "#d9232e") + rect(370, 0, 14, H, "#12264f") + rect(852, 0, 14, H, "#12264f")
    return b + rect(120, 36, 995, 142, "#12264f") + g(text("DEAD LAST", 128, "plakat", WHITE, skew=10, gap=8), 617, 108)


def racing_B():
    b = _race_bg(END, H) + poly([(0, 1208), (0, 700), (1235, 420), (1235, 1208)], "#d9232e") + poly([(0, 700), (0, 610), (1235, 330), (1235, 420)], "#12264f") + checker(0, 0, END, 144, 3, "#12264f", None)
    return b + g(circ(0, 0, 150, WHITE, "#12264f", 22) + text("21", 200, "wojsko", "#12264f"), 617, 345) + g(mark("flak", 660, WHITE, "#12264f", 8), 617, 610, -5) + "".join(g(brand(k), 400 + 218 * (i % 3), 745 + 82 * (i // 3), 0, .60) for i, k in enumerate(("pigwa", "sprezyna", "sloik", "kurz", "bigos", "gips")))


# --- Pigwa Cola: ciężarówka z napojem -----------------------------------------------------------------------------------------------------

def _bubbles(n, w, h, seed, c="#ffffff"):
    r = random.Random(seed); out = ""
    for _ in range(n):
        q = r.choice((8, 12, 18, 28, 44)); x, y = r.randint(0, w), r.randint(0, h)
        out += circ(x, y, q, "none", c, max(3, q * .16), 'opacity=".55"') + circ(x - q * .35, y - q * .35, q * .2, c, extra='opacity=".7"')
    return out


def _can(h=520):
    """Puszka Pigwy: środek w (0, 0)."""
    w = h * .56; y = -h / 2
    return (path(f"M{-w*.42} {y}H{w*.42}L{w*.5} {y+h*.09}V{y+h*.91}L{w*.42} {y+h}H{-w*.42}L{-w*.5} {y+h*.91}V{y+h*.09}Z", grad("#a80f1c", ("#f03a34", .22), ("#ff8f78", .34), ("#e2242c", .5), "#8c0c1a", a=0), INK, 16) +
            path(f"M{-w*.5} {y+h*.09}H{w*.5}L{w*.42} {y}H{-w*.42}Z", "#d9dee2", INK, 12) + path(f"M{-w*.5} {y+h*.91}H{w*.5}L{w*.42} {y+h}H{-w*.42}Z", "#aab3ba", INK, 12) +
            path(f"M{-w*.5} {h*.16}C{-w*.2} {h*.02} {w*.15} {h*.34} {w*.5} {h*.14}V{h*.24}C{w*.15} {h*.44} {-w*.2} {h*.12} {-w*.5} {h*.26}Z", "#ffd21f", INK, 8) +
            g(text("Regret", h * .18, "pismo", WHITE, [(h * .035, INK)]), 0, -h * .10, -10) + g(text("COLA", h * .09, "gruby", "#ffd21f", [(h * .02, INK)], gap=4), 0, h * .02, -10) +
            path(f"M{-w*.34} {y+h*.14}V{y+h*.86}", st=WHITE, sw=h * .022, extra='opacity=".65"') + "".join(circ(round(w * u), round(h * v), round(h * q), "#ffffff", extra='opacity=".75"') + circ(round(w * u + h * q * .25), round(h * v + h * q * .3), round(h * q * .7), "#f03a34", extra='opacity=".55"') for u, v, q in ((.30, -.32, .016), (.38, -.20, .022), (.24, -.05, .012), (.41, .02, .015), (-.18, .36, .018), (.10, .33, .013), (.33, .37, .021), (-.40, .30, .012), (.18, -.36, .011))))


def pigwa(s):
    wave = "M0 880C420 560 760 1010 1180 830S1900 520 2560 760V{}C1960 {} 1700 1010 1200 {}S420 {} 0 {}Z"
    b = rect(0, 0, W, H, grad("#f0303a", "#b30d1f")) + f'<g opacity=".16">{rays(1735, 380, 3200, 30, "#ffd0a0")}</g>' + _bubbles(60, W, H, 3, "#ffd9c8")
    b += path(wave.format(960, 710, 1010, 770, 1060), "#7d0716") + path(wave.format(900, 660, 965, 710, 1000), WHITE) + path("M0 940C420 640 760 1060 1190 880S1900 580 2560 800", st="#ffd21f", sw=22)
    s.bg(b)
    s.put(1690, 320, text("Regret", 390, "pismo", WHITE, [(64, "#7d0716"), (30, INK)], (14, 20, "#5a0410")), -7)
    s.put(1840, 575, text("COLA", 170, "gruby", "#ffd21f", [(40, INK)], (8, 14, INK), gap=14), -7)
    s.put(2310, 470, _can(560), 12); s.put(1130, 500, _can(400), -14)
    s.put(1245, 868, text("TASTE IT TWICE", 72, "komiks", INK, skew=8), -6)
    s.put(600, 660, text("Regret", 120, "pismo", WHITE, [(24, INK)]), -5)


def pigwa_T():
    return rect(0, 0, W, TOP, "#d81e2c") + f'<g opacity=".2">{rays(1735, 618, 3200, 28, "#ffd0a0")}</g>' + _bubbles(70, W, TOP, 7, "#ffd9c8") + g(text("Regret", 500, "pismo", WHITE, [(64, "#7d0716"), (30, INK)], (14, 20, "#5a0410")), 1735, 600, -6) + path("M0 1130C700 960 1500 1240 2560 1040", st=WHITE, sw=60)


def pigwa_F():
    return rect(0, 0, END, H, grad("#f0303a", "#b30d1f")) + g(text("Regret COLA", 128, "pismo", WHITE, [(22, INK)]), 617, 108) + path("M0 880C300 700 900 1080 1235 880V1208H0Z", WHITE) + path("M0 900C300 720 900 1100 1235 900", st="#ffd21f", sw=20)


def pigwa_B():
    return rect(0, 0, END, H, grad("#f0303a", "#b30d1f")) + _bubbles(40, END, H, 5, "#ffd9c8") + g(_can(640), 617, 480, -10) + path("M0 860C300 740 900 960 1235 820V1208H0Z", WHITE)


# --- Kebab u Grubasa -----------------------------------------------------------------------------------------------------------------------

def _kebab(h=560):
    w = h * .5; layers = ""
    r = random.Random(4)
    for i in range(11):
        t = i / 10; y = -h * .40 + i * h * .076; q = w * (.92 - .42 * t); d = r.uniform(-8, 8)
        layers += path(f"M{-q/2+d} {y}q{q/2} {h*.03} {q} 0q{h*.02} {h*.035} {-h*.01} {h*.08}q{-q/2} {h*.035} {-q+h*.02} 0q{-h*.03} {-h*.04} {-h*.01} {-h*.08}Z", ("#c9702c", "#e08f3d", "#a9531f")[i % 3], INK, 7)
        layers += path(f"M{-q*.3+d} {y+h*.03}q{q*.2} {h*.02} {q*.4} {h*.005}", st="#ffc67a", sw=7)
    return rect(-9, -h * .5, 18, h, "#c5ccd2", 6, INK, 7) + layers + circ(0, -h * .47, h * .045, "#e23c2e", INK, 8) + rect(-w * .34, h * .44, w * .68, h * .05, "#8d969c", 8, INK, 8)


def kebab(s):
    b = rect(0, 0, W, H, "#ffd34a") + f'<g opacity=".55">{rays(1735, 420, 3200, 32, "#ffb21c")}</g>' + rect(0, 760, W, 460, "#c8281e") + checker(0, 744, W, 90, 2, "#ffffff", "#1c8a48")
    aw = "".join(rect(964 + i * 110, 0, 111, 124, ("#c8281e", WHITE)[i % 2]) + path(f"M{964+i*110} 118a55.5 48 0 0 0 111 0Z", ("#c8281e", WHITE)[i % 2], INK, 8) for i in range(15))
    b += aw + g(_kebab(620), 1195, 470) + rect(90, 600, 880, 14, "#c8281e")
    s.bg(b + g(_kebab(620), 2380, 470))
    s.put(1785, 355, text("KEBAB", 300, "gruby", "#ffde59", [(66, INK), (34, "#c8281e")], (10, 18, INK)), -4)
    s.put(1785, 585, text("probably lamb", 158, "pismo", WHITE, [(40, INK)], (6, 12, INK)), -4)
    s.put(600, 672, text("KEBAB", 90, "gruby", "#c8281e", [(20, WHITE)]))


def kebab_T():
    b = "".join(rect(i * 160, 0, 161, TOP, ("#c8281e", WHITE)[i % 2]) for i in range(16))
    return b + g(rect(-640, -200, 1280, 400, "#ffd34a", 60, INK, 18) + text("KEBAB", 340, "gruby", "#c8281e", [(40, INK)], (8, 14, INK)), 1735, 618)


def kebab_F():
    return rect(0, 0, END, H, "#ffd34a") + rect(0, 700, END, 520, "#c8281e") + checker(0, 640, END, 80, 2, "#ffffff", "#1c8a48") + g(text("PROBABLY LAMB", 118, "gruby", "#c8281e", [(20, INK)]), 617, 108)


def kebab_B():
    b = rect(0, 0, END, H, "#ffd34a") + f'<g opacity=".55">{rays(617, 400, 1100, 22, "#ffb21c")}</g>' + rect(0, 780, END, 440, "#c8281e") + checker(0, 740, END, 80, 2, "#ffffff", "#1c8a48")
    return b + g(_kebab(660), 617, 480)


# --- Taksówka bagażowa ----------------------------------------------------------------------------------------------------------------------

def taxi(s):
    b = rect(0, 0, W, H, grad("#ffcb1f", "#f6a50a")) + checker(0, 604, W, 132, 3, "#17151a", "#fff7e0") + rect(0, 592, W, 14, "#17151a") + rect(0, 734, W, 14, "#17151a")
    b += f'<g opacity=".35">{g(fade("#e07f00", W, 420, 90, .7), 0, 790)}</g>'
    s.bg(b)
    s.put(1735, 250, text("TAXI", fit("TAXI", "gruby", 800), "gruby", "#17151a", [(34, "#fff7e0")], (8, 14, "#b56b00")))
    s.put(1735, 490, text("WE TAKE THE LONG WAY", 112, "wysoki", "#c4231c", gap=10))
    s.put(590, 668, rect(-140, -50, 280, 100, "#17151a", 20) + text("TAXI 069", 78, "wysoki", "#ffcb1f", gap=4))


def taxi_T():
    return rect(0, 0, W, TOP, "#ffc219") + checker(964, 0, 1600, 210, 3, "#17151a", "#fff7e0") + checker(964, 1026, 1600, 210, 3, "#17151a", "#fff7e0") + g(text("TAXI", 430, "gruby", "#17151a", [(34, "#fff7e0")], (8, 14, "#b56b00")), 1735, 618)


def taxi_F():
    return rect(0, 0, END, H, grad("#ffcb1f", "#f6a50a")) + rect(240, 40, 755, 136, "#17151a", 24) + g(text("OFF DUTY", 124, "wysoki", "#ffcb1f", gap=16), 617, 110) + checker(0, 620, END, 100, 2, "#17151a", "#fff7e0")


def taxi_B():
    b = rect(0, 0, END, H, grad("#ffcb1f", "#f6a50a")) + checker(0, 0, END, 140, 2, "#17151a", "#fff7e0") + checker(0, 770, END, 120, 2, "#17151a", "#fff7e0")
    return b


# --- Płomienie --------------------------------------------------------------------------------------------------------------------------------

HOT = ("#fff9c4", ("#ffe14a", .14), ("#ffb01c", .34), ("#ff6a12", .60), ("#e0220f", .84), "#9c0f1c")


def _hot(x0, x1):
    """Kolor ognia liczony wzdłuż auta: biały żar z przodu, wiśniowe czubki z tyłu."""
    st = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for c, o in [(c, i / 5) if isinstance(c, str) else c for i, c in enumerate(HOT)])
    return define(f'<linearGradient id="ID" gradientUnits="userSpaceOnUse" x1="{x0}" y1="0" x2="{x1}" y2="0">{st}</linearGradient>')


def plomienie(s):
    b = rect(0, 0, W, H, grad("#23242f", "#0c0c12", "#050508")) + f'<g opacity=".55">{path("M0 150Q1300 50 2560 200V300Q1300 150 0 260Z", "#34374c")}</g>'
    ghost = [(960, 160, 1500, 190, -60, .10, 1.0, -.05), (960, 420, 1640, 230, -90, .09, 2.6, -.06), (960, 700, 1580, 220, -160, .10, .4, -.05)]
    b += f'<g opacity=".55" transform="translate(40 26)">{"".join(path(tongue(*t), "#5c0f1c") for t in ghost)}</g>'
    # kabina: ogień spod grilla, języki pod oknem i nad nadkolem
    cab = [(200, 640, 1150, 120, -30, .05, .6, -.05), (160, 760, 900, 150, -60, .06, 2.4, -.06), (120, 880, 560, 170, -40, .05, 1.0, -.08), (100, 990, 420, 150, 10, .05, 2.0, -.08), (470, 205, 440, 40, 0, .03, .5, -.05)]
    b += clip(fire(W, H, rect(-60, 590, 330, 640, "#fff", 60), cab, _hot(60, 1180)), rect(0, 0, 960, H, "#000"))
    # paka: ciało przy przedniej krawędzi, długie i krótkie języki na przemian
    box = [(1000, 90, 1240, 120, 10, .05, .2, -.05), (1000, 210, 760, 120, -20, .07, 2.2, -.08), (1000, 330, 1440, 150, -70, .06, .9, -.05), (1000, 450, 820, 120, 10, .07, 3.0, -.09),
           (1000, 570, 1330, 160, -90, .06, 1.6, -.06), (1000, 690, 640, 120, -30, .07, .4, -.09), (1000, 820, 560, 160, -60, .06, 2.0, -.06), (1000, 950, 420, 150, 0, .05, .8, -.08), (2010, 700, 400, 50, -110, .10, 1.4, -.10), (2230, 330, 240, 34, -40, .10, .3, -.12)]
    b += clip(fire(W, H, rect(880, -60, 190, 1300, "#fff", 60), box, _hot(960, 2420)), rect(962, 0, 1600, H, "#000"))
    s.bg(b)


def plomienie_T():
    b = rect(0, 0, W, TOP, "#0c0c12")
    hood = [(70, 120 + i * 166, (760, 420, 860, 500, 860, 420, 760)[i], 130, 0, .05, i * 1.3, (-.05, .05)[i % 2]) for i in range(7)]
    box = [(1000, 90 + i * 132, (1260, 700, 1420, 860, 1500, 860, 1420, 700, 1260)[i], 128, 0, .05, i * 1.1, (-.05, .05)[i % 2]) for i in range(9)]
    b += clip(fire(W, TOP, rect(-60, -60, 190, 1360, "#fff"), hood, _hot(60, 900)), rect(0, 0, 950, TOP, "#000"))
    return b + clip(fire(W, TOP, rect(880, -60, 180, 1360, "#fff"), box, _hot(960, 2460)), rect(962, 0, 1600, TOP, "#000"))


def _upfire(y0, reach, n, seed):
    """Ogień idący w górę (przód i tył auta)."""
    r = random.Random(seed); step = END / (n - 1)
    ts = [(H - y0, i * step, reach * (r.uniform(.8, 1.0) if i % 2 == 0 else r.uniform(.45, .62)), step * 1.05, 0, .05, i * 1.4, (-.05, .05)[i % 2]) for i in range(n)]
    return f'<g transform="matrix(0 -1 1 0 0 {H})">{fire(H, END, rect(-60, -60, H - y0 + 90, END + 120, "#fff"), ts, _hot(H - 1000, H - y0 + reach))}</g>'


def plomienie_F():
    return rect(0, 0, END, H, "#0c0c12") + _upfire(760, 300, 9, 5) + clip(_upfire(230, 180, 11, 8), rect(0, 0, END, 230, "#000"))


def plomienie_B():
    return rect(0, 0, END, H, "#0c0c12") + _upfire(900, 420, 8, 14)


# --- Latająca Wersalka: bombowiec z paszczą rekina ---------------------------------------------------------------------------------------------

def _weather(w, h, seed, dark="#00000030", light="#ffffff26", rivets=True):
    """Blachy z nitami, zacieki i odpryski."""
    r = random.Random(seed); out = ""
    for x in range(120, w, 310):
        out += path(f"M{x} 0V{h}", st=dark, sw=5) + path(f"M{x+4} 0V{h}", st=light, sw=3)
    for y in range(190, h, 270):
        out += path(f"M0 {y}H{w}", st=dark, sw=5)
    if rivets:
        d = "".join(f"M{x+dx-4} {y}a4 4 0 1 0 8 0a4 4 0 1 0 -8 0" for x in range(120, w, 310) for dx in (-16, 20) for y in range(20, h, 42))
        out += path(d, dark)
    for _ in range(26):
        x, y, L = r.randint(0, w), r.randint(0, h), r.randint(60, 190)
        out += path(f"M{x} {y}q{r.randint(3,9)} {L*.6} 2 {L}q-9 {-L*.4} -12 {-L}Z", dark)
    for _ in range(60):
        x, y, q = r.randint(0, w), r.randint(0, h), r.randint(5, 22)
        out += g(splat(q, "#c9ccbf", r.randint(0, 999), 5, 2, True), x, y, extra='opacity=".75"')
    return out


def _roundel(r):
    return circ(0, 0, r, WHITE) + path(f"M0 0V{-r}A{r} {r} 0 0 1 {r} 0ZM0 0V{r}A{r} {r} 0 0 1 {-r} 0Z", "#d1262c") + circ(0, 0, r, "none", "#20281c", r * .07)


def rekin(s):
    b = rect(0, 0, W, H, grad("#6d7a48", "#525e36")) + path("M0 700C300 640 500 760 900 700S1500 820 2000 720 2560 760 2560 760V1208H0Z", "#a9b4b0")
    for i, (x, y, q) in enumerate(((300, 180, 150), (1080, 610, 170), (1500, 120, 190), (2050, 560, 200), (2420, 190, 150))):
        b += g(splat(q, "#46502d", i + 40, 6, 0, True), x, y)
    b += _weather(W, H, 5)
    mouth = "M60 690C260 560 520 590 900 612C850 700 780 760 700 830L300 960C200 990 100 985 60 960Z"
    teeth = "".join(f"M{70+i*82} {676-min(i,4)*20+max(0,i-4)*3}l41 {104-i*5}l41 {-104+i*5-(16 if i<4 else -3)}z" for i in range(10))
    low = "".join(f"M{70+i*70} {985-i*20}l35 {-78+i*4}l35 {58-i*4}z" for i in range(5))
    b += path(mouth, "#8c1218", INK, 20) + clip(path("M60 900C200 800 420 850 700 760V1000H60Z", "#e35a62") + path(teeth, WHITE, INK, 8) + path(low, WHITE, INK, 8), path(mouth, "#000")) + path(mouth, "none", INK, 18)
    b += g(circ(0, 0, 62, WHITE, INK, 14) + circ(-12, 6, 26, INK) + circ(-22, -4, 8, WHITE) + path("M-78 -34L70 -70", st=INK, sw=24), 250, 612, 6)
    s.bg(b)
    s.bg("".join(rect(2080 + i * 62, 0, 63, H, (INK, "#f1efe4")[i % 2]) for i in range(5)))
    s.put(1660, 385, _roundel(230))
    for i in range(9):
        s.put(1080 + i % 3 * 110, 150 + i // 3 * 92, g(sofa("#ffde7a", "#c98a2a", "#fff0b8", sw=14), 0, 24, 0, .23) + (path("M-44 40L44 -40", st="#d1262c", sw=11) if i < 7 else ""))


def rekin_T():
    b = rect(0, 0, W, TOP, "#5f6b3e")
    for i, (x, y, q) in enumerate(((200, 300, 170), (1150, 900, 210), (1500, 240, 190), (2050, 800, 230), (2380, 250, 170))):
        b += g(splat(q, "#46502d", i + 60, 6, 0, True), x, y)
    return b + _weather(W, TOP, 8) + g(_roundel(300), 1735, 618)


def rekin_F():
    b = rect(0, 0, END, H, "#5f6b3e") + _weather(END, H, 3)
    b += path("M0 690Q617 560 1235 690V1208H0Z", "#8c1218", INK, 20)
    return b + "".join(path(f"M{i*112} {690-90*math.sin(math.pi*i/11):.0f}l56 120l56 {-120}z", WHITE, INK, 8) for i in range(11))


def rekin_B():
    return rect(0, 0, END, H, "#5f6b3e") + _weather(END, H, 6) + g(poly([(0, -120), (130, 100), (-130, 100)], "#ffde7a", INK, 16) + g(sofa(sw=12), 0, 72, -18, .34), 617, 520, 0, 2.0)


# --- Zachód Słońca: pastelowe miasto nad morzem -----------------------------------------------------------------------------------------------

SUNSET = ("#2b1158", ("#7a1f8f", .22), ("#f0357f", .48), ("#ff8a3c", .72), "#ffd65a")


def _sun(r, lines="#f0357f"):
    out = circ(0, 0, r, grad("#fff27a", "#ff5a8a"))
    return out + "".join(rect(-r, r * (.12 + i * .16), 2 * r, 8 + i * 7, lines) for i in range(6))


def zachod(s):
    b = rect(0, 0, W, 800, grad(*SUNSET)) + "".join(circ(random.Random(i).randint(0, W), random.Random(i + 99).randint(0, 190), 4, WHITE, extra='opacity=".8"') for i in range(60))
    b += g(clip(_sun(330, "#ff7a55"), rect(-400, -400, 800, 640, "#000")), 1760, 500)
    b += f'<g opacity=".75">{g(skyline(2700, 330, "#a32382", 12), -40, 740)}</g>' + g(skyline(2700, 230, "#4a1670", 7, "#ffd65a"), -60, 742)
    b += rect(0, 738, W, 480, grad("#ff5a8a", "#6a1f8f", "#22104a")) + "".join(rect(1760 - 300 + i * 22, 760 + i * 34, 600 - i * 44, 12, "#ffd65a", 6) for i in range(10))
    for x, h, l, q in ((1040, 720, .12, 1), (1150, 540, -.16, 2), (2470, 700, -.14, 3), (240, 560, .1, 4), (905, 500, -.05, 6)):
        b += g(palm(h, "#160a30", l, q), x, 800)
    s.bg(b + f'<ellipse cx="1760" cy="738" rx="400" ry="34" fill="#160a30" opacity=".55"/>' + g(sofa("#e8472b", "#8c1a3c", "#ff7d55", "#160a30"), 1760, 752, 0, .95))


def zachod_T():
    b = rect(0, 0, W, TOP, grad(*SUNSET, a=0)) + f'<g opacity=".25">{rays(1735, 618, 3200, 30, "#fff27a")}</g>'
    return b + g(_sun(430, "#ff8a3c"), 1735, 600) + g(palm(820, "#160a30", .15, 3), 1300, 1230) + g(palm(700, "#160a30", -.15, 4), 2200, 1230)


def zachod_F():
    return rect(0, 0, END, H, grad(*SUNSET)) + g(skyline(1400, 170, "#22104a", 5, "#ffd65a"), -20, 745) + rect(0, 742, END, 470, "#22104a")


def zachod_B():
    b = rect(0, 0, END, H, grad(*SUNSET)) + g(_sun(300, "#ff7a55"), 617, 480) + g(skyline(1400, 190, "#4a1670", 15, "#ffd65a"), -40, 784)
    return b + rect(0, 780, END, 440, "#22104a") + g(palm(640, "#160a30", .12, 5), 260, 860) + g(palm(560, "#160a30", -.16, 6), 980, 860)


# --- Graffiti ---------------------------------------------------------------------------------------------------------------------------------------

def _wild(t, size, c0, c1, seed, edge="#1b1030", halo="#ffffff"):
    """Napis z osobno poprzestawianych liter."""
    r = random.Random(seed); fill = grad(c0, c1); w = [width(c, "gruby", size) for c in t]; x = -sum(w) * .82 / 2; back = mid = front = ""
    for c, q in zip(t, w):
        a, dy, k = r.uniform(-13, 13), r.uniform(-.09, .09) * size, r.uniform(1.0, 1.22); at = (x + q * .41, dy)
        lay = lambda f, sw: g(f'<text font-family="gruby" font-size="{size}" text-anchor="middle" y="{size*.35:.0f}" fill="{f}" stroke="{f}" stroke-width="{sw}" stroke-linejoin="round">{c}</text>', *at, a, k)
        for i in range(9):
            back += g(lay(edge, size * .15), i * 4, i * 5)
        back = lay(halo, size * .25) + back
        mid += lay(edge, size * .13); front += lay(fill, 0) + g(path(f"M{-q*.24:.0f} {-size*.18:.0f}q{q*.1:.0f} {-size*.09:.0f} {q*.24:.0f} {-size*.06:.0f}", st=WHITE, sw=size * .045), *at, a, k)
        x += q * .82
    return back + mid + front


def _wall(w, h, seed):
    r = random.Random(seed); out = rect(0, 0, w, h, "#8f4a3a")
    for j in range(h // 46 + 1):
        for i in range(-1, w // 118 + 1):
            c = r.choice(("#a45a45", "#9a503e", "#b06550", "#86432f")); out += rect(i * 118 + (j % 2) * 59 + 3, j * 46 + 3, 112, 40, c, 4)
    return out


def _clouds(w, h, seed, cols):
    r = random.Random(seed)
    return "".join(g(splat(r.randint(110, 230), r.choice(cols), r.randint(0, 999), 10, 7), r.randint(0, w), r.randint(int(h * .1), int(h * .9))) for _ in range(int(w / 130)))


def graffiti(s):
    s.bg(_wall(W, H, 3) + _clouds(W, 900, 4, ("#18b7c9", "#ff4f8b", "#ffc928", "#7b3fe0", "#27c06a")))
    s.put(1735, 410, _wild("M.I.L.F.", 420, "#fff36b", "#ff4f1f", 7))
    s.put(1130, 150, star(56, "#ffc928", INK, 10), 12); s.put(590, 668, _wild("BROKE", 100, "#b6ff5a", "#1c9a48", 5))
    s.put(1735, 655, text("man, i lift furniture", 118, "pedzel", WHITE, [(24, INK)]), -3)


def graffiti_T():
    return _wall(W, TOP, 6) + _clouds(W, TOP, 9, ("#18b7c9", "#ff4f8b", "#ffc928", "#7b3fe0")) + g(_wild("UNINSURED", 260, "#ff9ad5", "#c2187a", 9), 1735, 600)


def graffiti_F():
    return _wall(END, H, 8) + _clouds(END, H, 12, ("#18b7c9", "#ff4f8b", "#ffc928", "#27c06a")) + g(_wild("2 GUYS", 112, "#fff36b", "#ff4f1f", 4), 617, 104)


def graffiti_B():
    return _wall(END, H, 9) + _clouds(END, H, 22, ("#7b3fe0", "#ff4f8b", "#ffc928")) + g(sofa(sw=14), 617, 700, -4, 1.55) + g(star(70, "#ffc928", INK, 12), 330, 280, -14) + g(star(48, "#6ff3ff", INK, 10), 900, 330, 12)


# --- Pogotowie Meblowe ---------------------------------------------------------------------------------------------------------------------------------

def _battenburg(w, h, n, a="#d4f03c", b="#1f7a3a"):
    q = h / n; return "".join(rect(i * q * 2, j * q, q * 2 + 1, q + 1, (a, b)[(i + j) % 2]) for j in range(n) for i in range(int(w / q / 2) + 1))


def _cross(r, inner=True):
    arm = r * .36; out = "".join(g(rect(-arm, -r, 2 * arm, 2 * r, "#1e63c4", 10), 0, 0, a) for a in (0, 60, 120)); white = "".join(g(rect(-arm - 12, -r - 12, 2 * arm + 24, 2 * r + 24, WHITE, 14), 0, 0, a) for a in (0, 60, 120))
    return white + out + (g(sofa("#ffffff", "#dfe8f2", "#ffffff", "#123a78", 14), 0, r * .30, 0, r / 330) if inner else "")


def pogotowie(s):
    b = rect(0, 0, W, H, "#fbfbf7") + g(_battenburg(W, 232, 2), 0, 560) + rect(0, 540, W, 20, "#e2231a") + rect(0, 792, W, 20, "#e2231a") + rect(0, 990, W, 220, "#e2231a")
    s.bg(b)
    s.put(1215, 290, _cross(185)); s.put(1935, 190, text("CHEAPER THAN", fit("CHEAPER THAN", "wojsko", 960), "wojsko", "#e2231a"))
    s.put(1935, 385, text("AN AMBULANCE", fit("AN AMBULANCE", "wojsko", 960), "wojsko", "#1e63c4"))
    s.put(585, 668, _cross(56, False))
    s.put(200, 880, text("911", 110, "wysoki", "#1e63c4"))


def pogotowie_T():
    return rect(0, 0, W, TOP, "#fbfbf7") + rect(964, 0, 1600, 70, "#e2231a") + rect(964, 1166, 1600, 70, "#e2231a") + g(_cross(430), 1735, 618, 90)


def pogotowie_F():
    t = g(text("AMBULANCE-ISH", 120, "wojsko", "#e2231a", gap=6), 617, 108)
    return rect(0, 0, END, H, "#fbfbf7") + f'<g transform="translate({END} 0) scale(-1 1)">{t}</g>' + g(_battenburg(END, 160, 2), 0, 620)


def pogotowie_B():
    chev = "".join(poly([(617, y), (0, y + 420), (0, y + 540), (617, y + 120), (1235, y + 540), (1235, y + 420)], ("#e2231a", "#d4f03c")[i % 2]) for i, y in enumerate(range(-600, 1200, 120)))
    return chev + g(_cross(230), 617, 480)


# --- Moro cyfrowe z kanap ---------------------------------------------------------------------------------------------------------------------------------

def _camo(w, h, seed, cols, cell=30):
    """Kamuflaż z kwadratów: suma kilku fal losowych o różnej wielkości, pocięta na progi."""
    r = random.Random(seed); nx, ny = w // cell + 2, h // cell + 2
    grids = [(k, a, [[r.random() for _ in range(nx // k + 3)] for _ in range(ny // k + 3)]) for k, a in ((9, 1.0), (4, .55), (2, .3), (1, .16))]
    out = {c: "" for c in cols}
    def val(x, y):
        v = 0
        for k, a, q in grids:
            fx, fy = x / k, y / k; i, j = int(fx), int(fy); u, t = fx - i, fy - j
            v += a * ((q[j][i] * (1 - u) + q[j][i + 1] * u) * (1 - t) + (q[j + 1][i] * (1 - u) + q[j + 1][i + 1] * u) * t)
        return v / 2.01
    vals = [[val(x, y) for x in range(nx)] for y in range(ny)]; flat = sorted(v for q in vals for v in q)
    cuts = [flat[int(len(flat) * k)] for k in (.30, .62, .85)]
    for y in range(ny):
        x = 0
        while x < nx:
            c = cols[sum(vals[y][x] > t for t in cuts)]; x0 = x
            while x < nx and cols[sum(vals[y][x] > t for t in cuts)] == c:
                x += 1
            out[c] += f"M{x0*cell} {y*cell}h{(x-x0)*cell+1}v{cell+1}h{-(x-x0)*cell-1}z"
    return "".join(path(d, c) for c, d in out.items())


MORO = ("#5d6b3a", "#37452a", "#a89a63", "#1d2419")


def _hidden(w, h, seed):
    r = random.Random(seed); out = ""
    for _ in range(int(w * h / 210000)):
        a, b, c = r.sample(MORO, 3); out += g(sofa(a, c, b, "#151b11", 10), r.randint(80, w - 80), r.randint(160, h), r.randint(-25, 25), r.uniform(.42, .75))
    return out


def moro(s):
    s.bg(_camo(W, H, 5, MORO) + _hidden(W, 800, 8))
    s.put(2300, 880, star(76, CREAM))


def moro_T():
    return _camo(W, TOP, 7, MORO) + _hidden(W, TOP, 4) + g(star(330, CREAM), 1735, 640)


def moro_F():
    return _camo(END, H, 8, MORO)


def moro_B():
    return _camo(END, H, 9, MORO) + _hidden(END, 900, 5)


# --- Idolka: japońska okleina z babcią --------------------------------------------------------------------------------------------------------------------

def _heart(r, f, st=None, sw=0):
    return path(f"M0 {r*.9}C{-r*1.5} {-r*.1} {-r*.8} {-r*1.1} 0 {-r*.35}C{r*.8} {-r*1.1} {r*1.5} {-r*.1} 0 {r*.9}Z", f, st, sw)


def _sparkle(r, f=WHITE):
    return path(f"M0 {-r}Q{r*.12} {-r*.12} {r} 0Q{r*.12} {r*.12} 0 {r}Q{-r*.12} {r*.12} {-r} 0Q{-r*.12} {-r*.12} 0 {-r}Z", f)


def _petals(w, h, n, seed):
    r = random.Random(seed)
    return "".join(g(path("M0 0C-26 -20 -22 -56 -6 -62L0 -52L6 -62C22 -56 26 -20 0 0Z", r.choice(("#ffd3e6", "#ff9cc6", "#ffffff"))), r.randint(0, w), r.randint(0, h), r.randint(0, 360), r.uniform(.6, 1.6)) for _ in range(n))


def idolka(s):
    b = rect(0, 0, W, H, grad("#ff8cc4", ("#ff5aa8", .45), "#7a3ff0", a=20)) + poly([(980, 0), (1480, 0), (2120, 1208), (1500, 1208)], "#6ff3ff", extra='opacity=".9"') + poly([(1540, 0), (1620, 0), (2260, 1208), (2170, 1208)], "#fff36b")
    b += poly([(0, 1208), (0, 820), (900, 560), (1300, 1208)], "#ffffff", extra='opacity=".92"') + clip(g(fade("#ff5aa8", 1300, 640, 90, .7), 0, 580), poly([(0, 1208), (0, 820), (900, 560), (1300, 1208)], "#000")) + _petals(W, H, 70, 3)
    b += "".join(g(_sparkle(random.Random(i).randint(18, 60)), random.Random(i + 7).randint(964, W), random.Random(i + 50).randint(40, 740)) for i in range(26))
    s.bg(b + g(circ(0, 0, 330, "#fff36b", WHITE, 26) + f'<g opacity=".7">{rays(0, 0, 330, 16, "#ffc928")}</g>', 1330, 420) + g(img("babcia", 780), 1330, 815))
    s.put(2020, 230, text("GRANDMA", fit("GRANDMA", "gruby", 800), "gruby", grad("#ffffff", "#ffd3e6"), [(70, WHITE), (46, "#d11a7c"), (20, INK)], (6, 12, "#7a1a9a"), skew=8), -4)
    s.put(2060, 400, text("DRIFT CLUB", 134, "komiks", "#6ff3ff", [(30, INK)], (5, 9, INK), skew=12, gap=4), -4)
    s.put(1990, 575, _heart(50, "#ff2f6a", WHITE, 12))
    s.put(2290, 860, brand("tasmex"), 0, .9); s.put(600, 668, text("GRANDMA", 82, "gruby", "#d11a7c", [(22, WHITE)], skew=8))
    s.put(200, 860, _heart(64, "#ff2f6a", WHITE, 12))


def idolka_T():
    b = rect(0, 0, W, TOP, grad("#ff8cc4", "#ff5aa8", "#7a3ff0", a=0)) + poly([(1100, 0), (1500, 0), (1900, 1236), (1500, 1236)], "#6ff3ff") + _petals(W, TOP, 60, 8)
    return b + g(circ(0, 0, 420, "#fff36b", WHITE, 30) + f'<g opacity=".7">{rays(0, 0, 420, 18, "#ffc928")}</g>', 1735, 618) + g(img("babcia_zla", 800), 1735, 1036)


def idolka_F():
    return rect(0, 0, END, H, grad("#ff8cc4", "#ff5aa8", "#ffffff")) + _petals(END, H, 26, 5) + g(text("GRANDMA DRIFT", 122, "gruby", WHITE, [(26, "#d11a7c")], skew=8), 617, 108)


def idolka_B():
    b = rect(0, 0, END, H, grad("#7a3ff0", "#ff5aa8")) + _petals(END, H, 40, 9) + g(_heart(330, "#fff36b", WHITE, 22), 617, 460)
    return b + g(img("babcia_zla", 660), 617, 800)


# --- Lowrider: złote listki na śliwce -----------------------------------------------------------------------------------------------------------------------------

GOLD = ("#fff3b0", ("#f0c24a", .35), ("#a86a14", .62), "#ffe58a")


def _scroll(k, c, sw=12):
    """Zawijas pinstripe: symetryczny, wys. ok. 200 na boki."""
    d = "M0 0C90 -110 230 -120 300 -40C340 20 290 80 240 60C200 44 210 0 244 6M0 0C120 -20 200 60 330 70C420 76 470 20 440 -30C420 -62 380 -40 392 -14M60 -40C120 -160 60 -200 0 -260"
    return "".join(f'<g transform="scale({q*k} {k})">{path(d, st=c, sw=sw)}{path("M300 -40q60 -50 130 -34q-40 50 -130 34zM330 70q70 10 120 60q-80 6 -120 -60z", c)}</g>' for q in (1, -1))


def _rose(r, c="#e0203a", d="#8c0c26"):
    out = g(path(f"M{-r*1.2} {r*.5}Q{-r*2.1} {r*.2} {-r*2.3} {r*1.1}Q{-r*1.5} {r*1.3} {-r*1.0} {r*.7}ZM{r*1.2} {r*.5}Q{r*2.1} {r*.2} {r*2.3} {r*1.1}Q{r*1.5} {r*1.3} {r*1.0} {r*.7}Z", "#1f7a44", INK, r * .08))
    for i in range(6):
        out += g(f'<ellipse cx="0" cy="{-r*.62}" rx="{r*.62}" ry="{r*.52}" fill="{c}" stroke="{INK}" stroke-width="{r*.08}"/>', 0, 0, i * 60)
    for i in range(4):
        out += g(f'<ellipse cx="0" cy="{-r*.30}" rx="{r*.46}" ry="{r*.38}" fill="{(c, d)[i%2]}" stroke="{INK}" stroke-width="{r*.07}"/>', 0, 0, i * 90 + 25)
    return out + circ(0, 0, r * .24, d, INK, r * .07) + path(f"M{-r*.12} {-r*.02}q{r*.12} {-r*.16} {r*.22} 0", st="#ff8a9a", sw=r * .06)


def _scales(w, h, f, st):
    q = 46; return "".join(f'<circle cx="{(i + .5*(j%2))*q*2}" cy="{j*q*.9}" r="{q}" fill="{f}" stroke="{st}" stroke-width="5"/>' for j in range(int(h / q / .9) + 3, -2, -1) for i in range(-1, int(w / q / 2) + 2))


def lowrider(s):
    au = grad(*GOLD); b = rect(0, 0, W, H, grad("#8a1fae", "#4a0f78", "#230640"))
    fish = "M0 640C420 560 760 700 1180 640S2100 540 2560 650V900C2000 820 1700 960 1180 860S420 780 0 880Z"
    b += clip(_scales(W, H, "#c22fd0", "#f0c24a"), path(fish, "#000")) + path(fish, "none", au, 16)
    b += path("M0 604C420 524 760 664 1180 604S2100 504 2560 614M0 916C420 816 700 900 1180 896S2000 856 2560 936", st=au, sw=6) + rect(1000, 76, 1470, 470, "none", 60, au, 12) + rect(1020, 96, 1430, 430, "none", 46, au, 4)
    s.bg(b)
    s.bg(g(_scroll(1.25, au, 9), 1735, 500, extra='opacity=".55"')); s.put(1735, 280, text("Low Expectations", fit("Low Expectations", "pismo", 1130), "pismo", au, [(48, INK), (18, "#5a0f1e")], (8, 14, INK)), -4)
    for x, y, q in ((1090, 500, 60), (2380, 500, 60), (1190, 556, 40), (2280, 556, 40)):
        s.put(x, y, _rose(q))
    s.put(600, 676, text("Low", 130, "pismo", au, [(20, INK)])); s.put(210, 850, _rose(44))


def lowrider_T():
    au = grad(*GOLD); return clip(_scales(W, TOP, "#8a1fae", "#f0c24a"), rect(0, 0, W, TOP, "#000")) + rect(1030, 60, 1410, 1116, "#3a0c60", 90, au, 18) + g(_scroll(1.35, au, 10), 1735, 640) + g(_scroll(1.35, au, 10), 1735, 600, 180) + g(_rose(170), 1735, 620)


def lowrider_F():
    au = grad(*GOLD); return rect(0, 0, END, H, grad("#8a1fae", "#4a0f78")) + g(text("Low Expectations", 128, "pismo", au, [(22, INK)]), 617, 104) + g(_scroll(.8, au, 10), 617, 900)


def lowrider_B():
    au = grad(*GOLD); return rect(0, 0, END, H, grad("#8a1fae", "#230640")) + rect(232, 170, 770, 690, "none", 50, au, 12) + g(_scroll(.78, au, 12), 617, 780) + g(_rose(120), 617, 440)


# --- Kosmos --------------------------------------------------------------------------------------------------------------------------------------------------------

def _space(w, h, seed):
    r = random.Random(seed); out = rect(0, 0, w, h, grad("#0a0820", "#1a0f4a", "#0b1a4a", a=30))
    for _ in range(int(w / 150)):
        c = r.choice(("#ff3fa0", "#7a3ff0", "#1fb8ff", "#ff7a3c", "#18d0b0")); q = r.randint(180, 420); x, y = r.randint(0, w), r.randint(0, h)
        out += f'<ellipse cx="{x}" cy="{y}" rx="{q*1.5:.0f}" ry="{q}" fill="{glow(c + "a0", c + "00")}" transform="rotate({r.randint(-30, 30)} {x} {y})" style="mix-blend-mode:screen"/>'
    out += "".join(circ(r.randint(0, w), r.randint(0, h), r.choice((2, 2, 3, 4, 6)), r.choice((WHITE, "#cfe6ff", "#ffe6b0"))) for _ in range(int(w * h / 5200)))
    return out + "".join(g(_sparkle(r.randint(20, 56)), r.randint(0, w), r.randint(0, h)) for _ in range(int(w / 180)))


def _planet(r, a, b, ring=None):
    p = circ(0, 0, r, grad(a, b, a=50), INK, 12) + clip("".join(f'<ellipse cx="0" cy="{r*k}" rx="{r*1.2}" ry="{r*.09}" fill="{WHITE}" opacity=".22" transform="rotate(-16)"/>' for k in (-.5, -.1, .32, .62)), circ(0, 0, r, "#000"))
    if not ring:
        return p
    d = f"M{-r*1.75} 0A{r*1.75} {r*.42} 0 0 0 {r*1.75} 0"; back = f"M{-r*1.75} 0A{r*1.75} {r*.42} 0 0 1 {r*1.75} 0"
    lay = lambda q: path(q, st=INK, sw=r * .26) + path(q, st=ring, sw=r * .16)
    return g(lay(back) + g(p, 0, 0, 16) + lay(d), 0, 0, -16)


def _jet(L, w):
    return path(f"M0 {-w}C{L*.4} {-w*1.3} {L*.7} {-w*.4} {L} 0C{L*.7} {w*.4} {L*.4} {w*1.3} 0 {w}Z", "#ff7a12", INK, 12) + path(f"M0 {-w*.6}C{L*.3} {-w*.7} {L*.5} {-w*.2} {L*.7} 0C{L*.5} {w*.2} {L*.3} {w*.7} 0 {w*.6}Z", "#ffde59")


def kosmos(s):
    s.bg(_space(W, H, 4) + g(_planet(170, "#ffb347", "#d1396a", "#6ff3ff"), 2290, 230) + g(_planet(70, "#6ff3ff", "#1466c8"), 1080, 140) + g(_planet(230, "#7a3ff0", "#22104a"), 120, 1040) + g(_jet(560, 78), 1930, 590, 4) + g(_jet(380, 50), 1930, 455, 0) + g(sofa(sw=11), 1640, 700, -6, 1.75))


def kosmos_T():
    return _space(W, TOP, 9) + g(_planet(300, "#ffb347", "#d1396a", "#6ff3ff"), 1735, 618)


def kosmos_F():
    return _space(END, H, 6)


def kosmos_B():
    return _space(END, H, 7) + g(_planet(240, "#6ff3ff", "#1466c8"), 617, 430) + g(sofa(), 617, 300, -10, 1.0)


# --- Wielka Fala: drzeworyt japoński -------------------------------------------------------------------------------------------------------------------------------------------------

SEA = ("#10264a", "#1d4a86", "#4f8fc0", "#cfe3ea", "#f6efdc")


def _curve(pts, n=40):
    """Punkty wzdłuż łamanej z krzywych Béziera: [p0, (c1, c2, p1), (c1, c2, p2) ...]."""
    out, p = [pts[0]], pts[0]
    for a, b, q in pts[1:]:
        for i in range(1, n + 1):
            t = i / n; u = 1 - t; out.append(tuple(u**3 * p[k] + 3 * u * u * t * a[k] + 3 * u * t * t * b[k] + t**3 * q[k] for k in (0, 1)))
        p = q
    return out


def _wave(crest, floor, seed, foam=44, lines=5):
    """Fala: grzbiet (krzywa), podstawa floor, piana z zachodzących na siebie obłoczków i smugi pod grzbietem."""
    r = random.Random(seed); pts = _curve(crest); out = poly(pts + [(pts[-1][0], floor), (pts[0][0], floor)], SEA[1], SEA[0], 14); inside = ""
    for i in range(1, lines + 1):
        inside += path("M" + "L".join(f"{x:.0f} {y + i * 58 + 14 * math.sin(x / 90 + i):.0f}" for x, y in pts), st=(SEA[2], SEA[3])[i % 2], sw=20 - i * 2)
    out += clip(inside, poly(pts + [(pts[-1][0], floor), (pts[0][0], floor)], "#000"))
    walk, last, blobs = 0, pts[0], []
    for q in pts[1:]:
        walk += math.dist(last, q); last = q
        if walk > foam * .72:
            walk = 0; blobs.append((q[0] + r.uniform(-6, 6), q[1] + r.uniform(-4, 14), foam * r.uniform(.62, 1.1)))
    out += "".join(circ(round(x), round(y), round(q + 7), SEA[0]) for x, y, q in blobs) + "".join(circ(round(x), round(y), round(q), SEA[4]) for x, y, q in blobs)
    out += "".join(path(f"M{x-q*.45:.0f} {y+q*.1:.0f}a{q*.45:.0f} {q*.45:.0f} 0 0 1 {q*.8:.0f} {-q*.2:.0f}", st=SEA[2], sw=6) for x, y, q in blobs[::2])
    return out + "".join(circ(round(x + r.uniform(-150, 60)), round(y - r.uniform(40, 170)), r.choice((5, 8, 12)), SEA[4], SEA[0], 4) for x, y, _ in blobs for _ in range(2))


def _seigaiha(w, h, q=70):
    one = lambda x, y: "".join(circ(x, y, round(q * k), f, SEA[0], 5) for k, f in ((1, SEA[1]), (.76, SEA[4]), (.54, SEA[1]), (.32, SEA[4])))
    return "".join(one(round((i + .5 * (j % 2)) * 2 * q), round(j * q * .5)) for j in range(int(h / q * 2) + 3) for i in range(-1, int(w / q / 2) + 2))


def fala(s):
    b = rect(0, 0, W, H, grad("#f3c48a", "#f7e3bd", "#f6efdc")) + circ(1300, 300, 190, "#d8402c")
    b += "".join(rect(x, y, w, 20, SEA[4], 10, "#d9a86a", 5) for x, y, w in ((1090, 330, 300), (1180, 372, 330), (200, 150, 260), (120, 196, 200)))
    b += path("M330 700L690 330C716 306 760 304 790 330L1150 700Z", "#6d93ad", SEA[0], 13) + path("M580 443L690 330C716 306 760 304 790 330L900 443L842 420L806 470L760 418L716 474L672 420L630 466Z", SEA[4], SEA[0], 9)
    b += "".join(rect(x, y, w, 22, SEA[4], 11, "#d9a86a", 5) for x, y, w in ((330, 520, 330), (820, 560, 300), (1960, 70, 0)) if w)
    b += _wave([(-40, 640), ((200, 560), (420, 720), (700, 640)), ((900, 580), (1100, 700), (1300, 640)), ((1600, 560), (1900, 640), (2600, 560))], 1300, 3, 32, 4)
    big = [(1130, 1010), ((1330, 930), (1480, 800), (1560, 640)), ((1650, 440), (1760, 330), (1700, 190)), ((1690, 160), (1640, 150), (1560, 200)), ((1660, 40), (1880, 10), (2100, 70)), ((2300, 130), (2440, 110), (2620, 40))]
    s.bg(b + g(sofa(ink=SEA[0]), 1190, 600, 13, .62) + _wave(big, 1300, 7, 50, 7) + _wave([(-40, 830), ((240, 760), (460, 900), (760, 830)), ((960, 780), (1250, 930), (1500, 850)), ((1800, 780), (2100, 930), (2620, 800))], 1300, 5, 36, 5))


def fala_T():
    return _seigaiha(W, TOP) + circ(1735, 618, 330, "#d8402c", SEA[4], 30)


def fala_F():
    return rect(0, 0, END, H, "#f7e3bd") + clip(_seigaiha(END, 230, 54), rect(0, 0, END, 230, "#000")) + _wave([(-60, 700), ((200, 600), (420, 760), (640, 680)), ((860, 600), (1060, 750), (1300, 660))], 1300, 9, 34, 5)


def fala_B():
    b = rect(0, 0, END, H, grad("#f3c48a", "#f7e3bd")) + circ(617, 400, 210, "#d8402c")
    return b + _wave([(-60, 560), ((160, 480), (380, 660), (600, 560)), ((820, 460), (1060, 640), (1300, 520))], 1300, 11, 42, 6)


# --- Ojej, spadło (tylko paka) ----------------------------------------------------------------------------------------------------------------------------------------------

def _box(q):
    """Pęknięty karton do góry nogami; środek w (0, 0)."""
    k = q / 2; up = lambda x: path(f"M{x} {-q*.10}V{q*.17}M{x-q*.075} {q*.09}L{x} {q*.17}L{x+q*.075} {q*.09}", st=INK, sw=q * .03)
    out = poly([(-k, -k * .72), (k * .55, -k * .72), (k * .55, k * .78), (-k, k * .78)], "#d79a55", INK, 14) + poly([(k * .55, -k * .72), (k, -k * 1.02), (k, k * .44), (k * .55, k * .78)], "#a86c33", INK, 14) + poly([(-k, -k * .72), (-k * .5, -k * 1.02), (k, -k * 1.02), (k * .55, -k * .72)], "#ecbc7c", INK, 14)
    out += poly([(-k * .36, -k * .72), (-k * .10, -k * .72), (-k * .10, k * .78), (-k * .36, k * .78)], "#f0d3a0") + up(k * .12) + up(k * .34)
    out += path(f"M{-k} {k*.05}L{-k*.72} {k*.18}L{-k*.80} {k*.36}L{-k*.46} {k*.44}L{-k*.52} {k*.78}", st=INK, sw=12) + poly([(-k * .52, k * .78), (-k * .46, k * .44), (-k * .30, k * .56), (-k * .24, k * .78)], INK)
    return out + "".join(path(f"M{x} {y}l{dx} {dy}", st="#ffb91a", sw=16) for x, y, dx, dy in ((-k * 1.18, k * .7, -k * .24, k * .16), (-k * .9, k * 1.0, -k * .10, k * .24), (k * .3, k * 1.0, k * .06, k * .24), (k * .9, k * .86, k * .2, k * .16)))


def spadlo(s):
    b = rect(964, 0, 1600, H, grad("#6b4423", "#4a2d14")) + path("M964 700C1400 560 2000 860 2560 620V760C2000 980 1400 690 964 830Z", "#ffb91a")
    s.bg(b + g(_box(380), 1265, 400, 24))
    s.put(1990, 270, text("OOPS", 260, "gruby", "#ffb91a", [(30, INK)], (6, 10, INK)), -4); s.put(1990, 470, text("IT CAME LIKE THAT", fit("IT CAME LIKE THAT", "gruby", 860), "gruby", WHITE, [(26, INK)], (5, 8, INK)), -4)


def spadlo_B():
    return rect(0, 0, END, H, grad("#6b4423", "#4a2d14")) + g(_box(430), 617, 480, -17)


# --- Rdza i taśma --------------------------------------------------------------------------------------------------------------------------------------------------------

def _rust(w, h, seed, base=("#6fb3a8", "#4f8f88")):
    r = random.Random(seed); out = rect(0, 0, w, h, grad(*base)) + f'<g opacity=".16">{_camo(w, h, seed, ("#ffffff", "#7fbfb4", "#3f7f78", "#2f6660"), 60)}</g>'
    for _ in range(int(w / 105)):
        x = r.randint(0, w); y = r.choice((r.randint(0, h), h - r.randint(0, 460), r.randint(0, 100))); q = r.randint(26, 120); k = r.randint(0, 9999)
        out += path(f"M{x-q*.5:.0f} {y}q{q*.1:.0f} {q*2.2:.0f} {q*.2:.0f} {q*3:.0f}q{q*.3:.0f} {-q*2:.0f} {q*.7:.0f} {-q*3:.0f}Z", "#8a4a1c", extra='opacity=".45"')
        out += g(splat(q * 1.14, "#e9dcc0", k, 7, 0, True) + splat(q, "#8a3f16", k, 7, 7, True) + splat(q * .66, "#5e2a10", k + 1, 6, 0, True) + splat(q * .3, "#c2661f", k + 2, 5, 5, True), x, y)
    return out


def _tape(L, w=74, c="#c3c9cf"):
    z = "".join(f"L{L/2 + (12 if i % 2 else 0)} {-w/2 + w*i/6:.0f}" for i in range(7)); z2 = "".join(f"L{-L/2 - (12 if i % 2 else 0)} {w/2 - w*i/6:.0f}" for i in range(7))
    return g(path(f"M{-L/2} {-w/2}{z}{z2}Z", "#00000040"), 5, 8) + path(f"M{-L/2} {-w/2}{z}{z2}Z", c, INK, 6) + path(f"M{-L/2+14} {-w*.2}H{L/2-20}", st="#eef2f5", sw=7) + "".join(path(f"M{x} {-w/2+6}l8 {w-12}", st="#8d959c", sw=3) for x in range(int(-L / 2) + 40, int(L / 2) - 20, 58))


def rdza(s):
    b = _rust(W, H, 11) + g(rect(0, 0, 420, 330, "#c9553a", 6, INK, 8) + "".join(circ(x, y, 9, "#8d969c", INK, 4) for x in (24, 396) for y in (24, 306)), 1930, 90, 3)
    s.bg(b)
    for x, y, a, L in ((1080, 600, 38, 420), (1130, 590, -34, 400), (2370, 600, -18, 380), (1735, 600, 4, 620), (640, 668, -4, 330), (910, 250, 80, 300)):
        s.put(x, y, _tape(L), a)


def rdza_T():
    return _rust(W, TOP, 12) + g(_tape(900, 110), 1600, 500, 24) + g(_tape(800, 110), 1650, 520, -30)


def rdza_F():
    return _rust(END, H, 13) + g(_tape(560, 90), 420, 108, -2) + g(_tape(420, 70), 900, 800, 30)


def rdza_B():
    return _rust(END, H, 14) + g(_tape(760, 100), 617, 640, 6)


# --- Naklejki: całe auto oklejone ------------------------------------------------------------------------------------------------------------------------------------------------

def _sticker(k, r):
    """Naklejka nr k: postać w kółku, znaczek marki albo obrazek; ok. 300 px szerokości."""
    faces = ["babcia_zla", "chomik"]; cols = ["#ff4f8b", "#18b7c9", "#ffc928", "#7b3fe0", "#27c06a", "#ff7a2e", "#e23c2e", "#1f56a8"]
    c = cols[(k * 3) % 8]; disc = lambda inside, f: circ(0, 0, 142, WHITE) + circ(0, 0, 128, f, INK, 8) + clip(f'<g opacity=".3">{rays(0, 0, 130, 12, WHITE)}</g>' + inside, circ(0, 0, 124, "#000"))
    if k % 15 == 0:
        return disc(g(img(faces[k // 15 % 2], 236), 0, 128), c)
    if k % 3 == 1:
        return g(brand(BRANDS[(k // 3) % 12]), 0, 0, 0, 1.12)
    return [lambda: star(150, WHITE, WHITE, 26) + star(150, "#ffc928", INK, 12), lambda: g(sofa(sw=34, ink=WHITE), 0, 90, 0, .8) + g(sofa(), 0, 90, 0, .8), lambda: _heart(120, "#ff2f6a", WHITE, 34) + _heart(120, "#ff2f6a", INK, 10),
            lambda: circ(0, 0, 150, WHITE) + g(_rose(62), 0, 0), lambda: disc(g(_can(250), 0, 10, 14), "#ffd21f"), lambda: disc(g(_sun(104, "#ff7a55"), 0, 0), "#7a1f8f"), lambda: disc(g(_planet(62, "#ffb347", "#d1396a", "#6ff3ff"), 0, 0), "#14104a"),
            lambda: circ(0, 0, 146, WHITE) + g(_shield(118), 0, 0), lambda: circ(0, 0, 142, WHITE) + clip(checker(-130, -130, 260, 260, 6, INK), circ(0, 0, 130, "#000")), lambda: disc(g(_kebab(230), 0, 0), "#27c06a"), lambda: circ(0, 0, 146, WHITE) + _roundel(130)][(k * 7 // 3) % 11]()


def _bomb(w, h, seed, place=None):
    r = random.Random(seed); pts = [(x + r.randint(-45, 45) + (j % 2) * 105, y + r.randint(-35, 35)) for j, y in enumerate(range(0, h + 120, 142)) for x in range(-60, w + 200, 218)]
    r.shuffle(pts); out = ""
    for k, (x, y) in enumerate(pts):
        one = g(g(f'<g opacity=".28">{circ(8, 12, 90, INK)}</g>') + _sticker(k + seed, r), 0, 0, 0, r.uniform(.72, 1.05)); a = r.randint(-24, 24)
        out += place(x, y, one, a) or "" if place else g(one, x, y, a)
    return out


def naklejki(s):
    s.bg(rect(0, 0, W, H, "#1b1c26")); _bomb(W, H, 3, s.put)


def naklejki_T():
    return rect(0, 0, W, TOP, "#1b1c26") + _bomb(W, TOP, 11)


def naklejki_F():
    return rect(0, 0, END, H, "#1b1c26") + _bomb(END, H, 21)


def naklejki_B():
    return rect(0, 0, END, H, "#1b1c26") + _bomb(END, H, 31)


# --- Chomik i Księżyc (tylko paka): aerograf z lat 90. ------------------------------------------------------------------------------------------------------------------------------------

def chomik(s):
    r = random.Random(6)
    pines = lambda y, hh, c, q: "".join(g(path(f"M0 {-hh}L{hh*.12} {-hh*.70}H{hh*.06}L{hh*.19} {-hh*.42}H{hh*.10}L{hh*.27} {-hh*.12}H{hh*.03}V0H{-hh*.03}V{-hh*.12}H{-hh*.27}L{-hh*.10} {-hh*.42}H{-hh*.19}L{-hh*.06} {-hh*.70}H{-hh*.12}Z", c), x, y, 0, r.uniform(.8, 1.2)) for x in range(980, 2580, q))
    b = rect(964, 0, 1600, H, grad("#0a0f3a", "#2a2f8c", "#7a4fc0")) + "".join(circ(r.randint(964, W), r.randint(0, 560), r.choice((2, 3, 5)), WHITE) for _ in range(150)) + "".join(path(f"M964 {y}C1300 {y-150} 1600 {y+120} 1960 {y-40}S2400 {y-140} 2560 {y-20}V{y+110}C2400 {y+10} 2200 {y+180} 1960 {y+100}S1300 {y-10} 964 {y+140}Z", c, extra='opacity=".26"') for y, c in ((130, "#3affc0"), (230, "#6ff3ff"), (330, "#c07aff")))
    b += circ(2030, 330, 440, glow("#cfe0ff90", "#cfe0ff00")) + circ(2030, 330, 265, grad("#ffffff", "#bcd0ff")) + "".join(circ(x, y, q, "#a4bbf0", extra='opacity=".7"') for x, y, q in ((1930, 250, 50), (2110, 220, 30), (2140, 410, 58), (1960, 440, 28), (2040, 330, 20)))
    b += path("M964 640L1180 420L1330 560L1560 380L1760 600L2060 470L2300 620L2560 450V1208H964Z", "#1c2468") + path("M1180 420L1115 486L1150 478L1175 502L1200 470L1225 462ZM1560 380L1491 434L1530 428L1560 456L1590 430L1620 446Z", "#e6eeff") + rect(964, 795, 1600, 420, "#121a4c") + pines(800, 230, "#121a4c", 76) + pines(1010, 330, "#080c26", 118)
    b += path("M964 1208V740C1150 690 1330 700 1500 770C1620 830 1700 900 1720 1208Z", "#05071a")
    for x in (1560, 2500):
        b += path(f"M{x} 0L{x-60} 120L{x-10} 130L{x-90} 290L{x-60} 180L{x-110} 170L{x-50} 0Z", "#e6d8ff", extra='opacity=".85"')
    s.bg(b + g(circ(0, -240, 330, glow("#ffd9a060", "#ffd9a000")) + img("chomik", 600), 1370, 745, -14))


def chomik_B():
    r = random.Random(2)
    return rect(0, 0, END, H, grad("#0a0f3a", "#2a2f8c", "#7a4fc0")) + "".join(circ(r.randint(0, END), r.randint(0, 700), r.choice((2, 3, 5)), WHITE) for _ in range(110)) + circ(617, 430, 230, grad("#ffffff", "#bcd0ff")) + g(img("chomik", 380), 617, 640)


# --- Nie Policja -------------------------------------------------------------------------------------------------------------------------------------------------------------------

def _shield(r):
    return path(f"M0 {-r}C{r*.4} {-r*.8} {r*.7} {-r*.8} {r*.86} {-r*.86}C{r*1.0} {-r*.1} {r*.7} {r*.7} 0 {r}C{-r*.7} {r*.7} {-r*1.0} {-r*.1} {-r*.86} {-r*.86}C{-r*.7} {-r*.8} {-r*.4} {-r*.8} 0 {-r}Z", grad(*GOLD), INK, r * .08) + circ(0, -r * .05, r * .52, "#16306a", INK, r * .05) + g(sofa(sw=14), 0, r * .16, 0, r / 460)


def nie_policja(s):
    b = rect(0, 0, W, H, "#14161d") + rect(560, 0, 1620, H, WHITE) + poly([(500, 0), (600, 0), (480, 1208), (380, 1208)], "#14161d") + path("M0 604H2560", st="#2a62d8", sw=26) + path("M0 640H2560", st="#e2231a", sw=12)
    b = rect(0, 0, W, H, "#14161d") + poly([(420, 0), (956, 0), (956, 1208), (300, 1208)], WHITE) + poly([(964, 0), (2250, 0), (2130, 1208), (964, 1208)], WHITE) + rect(0, 578, W, 30, "#2a62d8") + rect(0, 618, W, 12, "#e2231a")
    s.bg(b)
    s.put(1620, 240, text("NOT", 170, "plakat", "#e2231a", skew=6), -3); s.put(1590, 430, text("POLICE", fit("POLICE", "plakat", 940), "plakat", "#14161d", skew=6)); s.put(2340, 330, _shield(165))
    s.put(590, 680, text("NOT POLICE", 78, "wysoki", "#14161d", gap=3))
    s.put(1590, 692, text("TO PROTECT AND TO SOFA", 74, "wysoki", "#14161d", gap=8))


def nie_policja_T():
    return rect(0, 0, W, TOP, WHITE) + rect(0, 0, 420, TOP, "#14161d") + g(text("21", 700, "wojsko", "#14161d"), 1735, 618, 90)


def nie_policja_F():
    return rect(0, 0, END, H, "#14161d") + rect(60, 40, 1115, 136, "#2a62d8", 20) + g(text("NOT POLICE", 130, "wysoki", WHITE, gap=14), 617, 110) + rect(0, 610, END, 26, "#2a62d8")


def nie_policja_B():
    return rect(0, 0, END, H, WHITE) + rect(0, 0, END, 140, "#14161d") + rect(0, 780, END, 440, "#14161d") + g(_shield(230), 617, 470)


# === SUBTELNE: przezroczyste tło, więc widać własny lakier z warsztatu ===========================================================================================================

def pasy(s):
    s.bg(rect(0, 800, W, 26, "#f4efe2") + rect(0, 838, W, 8, "#f4efe2"))


def pasy_T():
    return rect(0, 402, W, 170, "#f4efe2") + rect(0, 664, W, 170, "#f4efe2") + rect(0, 380, W, 9, "#f4efe2") + rect(0, 847, W, 9, "#f4efe2")


def _pasy_v():
    return rect(402, 0, 170, H, "#f4efe2") + rect(664, 0, 170, H, "#f4efe2") + rect(380, 0, 9, H, "#f4efe2") + rect(847, 0, 9, H, "#f4efe2")


pasy_F = pasy_B = _pasy_v


RETRO = ("#f6e3bd", "#f0a52c", "#d9571e", "#7a2718")


def retro(s):
    out = ""
    for i, c in enumerate(RETRO):
        y = 628 + i * 40; q = 128 - i * 0
        out += path(f"M-20 {y}H1500C1760 {y} 1790 {y-300} 2060 {y-300}H2580", st=c, sw=40.8)
    s.bg(out)


def retro_T():
    return "".join(rect(0, 538 + i * 40, 960, 41, c) for i, c in enumerate(RETRO)) + "".join(rect(964, 538 + i * 40, 1600, 41, c) for i, c in enumerate(RETRO))


def retro_F():
    return "".join(rect(0, 608 + i * 40, END, 41, c) for i, c in enumerate(RETRO)) + "".join(rect(538 + i * 40, 0, 41, 230, c) for i, c in enumerate(RETRO))


def retro_B():
    return "".join(rect(0, 308 + i * 40, END, 41, c) for i, c in enumerate(RETRO))


def dwukolor(s):
    s.bg(path("M0 690H964V600C1500 600 2000 560 2560 470V1208H0Z", "#17181d") + path("M0 690H956M964 600C1500 600 2000 560 2560 470", st="#d8b04a", sw=12) + path("M0 668H956M964 578C1500 578 2000 538 2560 448", st="#d8b04a", sw=4))


def dwukolor_F():
    return rect(0, 690, END, 520, "#17181d") + rect(0, 684, END, 12, "#d8b04a") + rect(0, 666, END, 4, "#d8b04a")


def dwukolor_B():
    return rect(0, 470, END, 740, "#17181d") + rect(0, 464, END, 12, "#d8b04a") + rect(0, 446, END, 4, "#d8b04a")


def _mark(r, c="#f4efe2", ink="#17181d"):
    """Skromny znak firmy: kanapa w pierścieniu."""
    return circ(0, 0, r, ink, c, r * .07) + circ(0, 0, r * .82, "none", c, r * .025) + g(sofa(c, c, c, ink, 16), 0, r * .30, 0, r / 330)


def szyldzik(s):
    s.put(1190, 300, _mark(130)); s.put(1800, 262, text("2 Guys 1 Couch", fit("2 Guys 1 Couch", "pismo", 880), "pismo", "#f4efe2", [(12, "#17181d")]))
    s.put(1800, 392, text("DISCREET REMOVALS", 66, "wysoki", "#f4efe2", [(9, "#17181d")], gap=20)); s.bg(rect(1360, 340, 880, 5, "#f4efe2"))
    s.put(1210, 905, text("555-NO-BODY", 52, "wysoki", "#f4efe2", [(9, "#17181d")], gap=3)); s.put(590, 668, text("2 Guys 1 Couch", 58, "pismo", "#f4efe2", [(9, "#17181d")]))


def szyldzik_F():
    return g(text("2 Guys 1 Couch", 112, "pismo", "#f4efe2", [(12, "#17181d")]), 617, 106)


def szyldzik_B():
    return g(_mark(150), 617, 400)


def _facets(w, h, seed, x0=0, cell=150):
    r = random.Random(seed); nx, ny = w // cell + 2, h // cell + 2
    p = [[(i * cell - 40 + r.randint(-48, 48), j * cell - 40 + r.randint(-48, 48)) for i in range(nx + 1)] for j in range(ny + 1)]; out = ""
    for j in range(ny):
        for i in range(nx):
            a, b, c, d = p[j][i], p[j][i + 1], p[j + 1][i + 1], p[j + 1][i]
            for t in ((a, b, c), (a, c, d)):
                k = min(1, max(0, (sum(q[0] for q in t) / 3 - x0) / (w - x0))); v = r.random()
                f, o = ("#000000", .10 + .42 * k * v) if v > .35 else ("#ffffff", .05 + .22 * k * r.random())
                out += poly(t, f, extra=f'opacity="{o:.2f}"')
    return out


def tonwton(s):
    s.bg(_facets(W, H, 4, 300))


def tonwton_T():
    return _facets(W, TOP, 6, 300)


def tonwton_B():
    return _facets(END, H, 8, -900)


def _carbon():
    return define('<pattern id="ID" width="28" height="28" patternUnits="userSpaceOnUse"><rect width="28" height="28" fill="#17191e"/><rect width="14" height="14" fill="#2b2f37"/><rect x="14" y="14" width="14" height="14" fill="#2b2f37"/><rect y="14" width="14" height="14" fill="#1e2127"/><path d="M0 7h14M14 21h14" stroke="#3b404a" stroke-width="3"/></pattern>')


def karbon(s):
    c = _carbon(); s.bg(path("M0 860H700L964 780V700H1500L1640 640H2560V1208H0Z", c) + path("M0 860H700L956 782M964 700H1500L1640 640H2560", st="#e2231a", sw=9) + rect(0, 0, 960, 250, c))


def karbon_T():
    return rect(0, 0, W, TOP, _carbon()) + rect(0, 606, 960, 24, "#e2231a")


def karbon_F():
    return rect(0, 0, END, H, _carbon()) + rect(605, 230, 24, 978, "#e2231a")


def karbon_B():
    return rect(0, 640, END, 570, _carbon()) + rect(0, 634, END, 9, "#e2231a")


def kreski(s):
    au = "#e8c15a"; s.bg(path("M60 640H930M60 654H760M1010 640C1400 640 2000 640 2470 600M1010 656H1900", st=au, sw=6) + g(_scroll(.30, au, 18), 2360, 560) + g(_scroll(.22, au, 20), 1060, 604, 0) + rect(1006, 88, 1460, 480, "none", 44, au, 5))
    s.bg("".join(g(path("M0 0C40 -60 110 -60 130 -20M0 0C10 -60 60 -110 40 -150", st=au, sw=6), x, y, 0, 1).replace("scale(1)", f"scale({a} {b})") for x, y, a, b in ((1030, 110, 1, -1), (2442, 110, -1, -1), (1030, 546, 1, 1), (2442, 546, -1, 1))))


def kreski_T():
    au = "#e8c15a"; return path("M110 380H270M110 856H270M110 618H300", st=au, sw=7) + g(_scroll(.42, au, 16), 330, 618, 90) + rect(1010, 60, 1450, 1116, "none", 60, au, 6) + g(_scroll(.7, au, 9), 1735, 660) + g(_scroll(.7, au, 9), 1735, 600, 180)


def kreski_F():
    return g(_scroll(.36, "#e8c15a", 15), 617, 720)


def kreski_B():
    au = "#e8c15a"; return rect(236, 176, 762, 680, "none", 40, au, 6) + g(_scroll(.62, au, 11), 617, 600)


def bok(s):
    s.bg("".join(poly([(1010 + i * 74, 990), (1050 + i * 74, 990), (1330 + i * 74, 46), (1290 + i * 74, 46)], "#f4efe2", extra=f'opacity="{.95 - i*.16:.2f}"') for i in range(5)) + checker(2210, 46, 300, 150, 3, "#f4efe2", None) + rect(90, 646, 860, 14, "#f4efe2"))
    s.put(2010, 420, text("21", 330, "wojsko", "#f4efe2", skew=10))


def bok_T():
    return checker(2210, 0, 300, TOP, 12, "#f4efe2", None) + g(text("21", 420, "wojsko", "#f4efe2"), 1560, 618, 90)


# --- Panterka i dolary: panterka i dolary_lakier biorą kolor z lakieru auta ---------------------------------------------------------------------------------------------------------------------

def _leopard(w, h, seed, step=118):
    """Cętki: ciemniejszy środek i 2-4 grube, nierówne łuki dookoła; między nimi pojedyncze plamki."""
    r = random.Random(seed); arcs = core = dot = ""
    for j in range(int(h / step / .82) + 2):
        for i in range(-1, int(w / step) + 2):
            x, y = (i + .5 * (j % 2)) * step + r.uniform(-20, 20), j * step * .82 + r.uniform(-16, 16); a, b, tilt = r.uniform(25, 40), r.uniform(20, 29), r.uniform(-.7, .7); n = r.choice((2, 3, 3, 4)); t = r.uniform(0, math.tau)
            at = lambda q, k: (x + k * (a * math.cos(q) * math.cos(tilt) - b * math.sin(q) * math.sin(tilt)), y + k * (a * math.cos(q) * math.sin(tilt) + b * math.sin(q) * math.cos(tilt)))
            core += "M" + "L".join(f"{u:.0f} {v:.0f}" for u, v in (at(q * .5, r.uniform(.82, 1.0)) for q in range(13))) + "Z"
            for _ in range(n):
                L = math.tau / n * r.uniform(.60, .82); out, inn = [], []
                for q in range(9):
                    f = q / 8; th = (.20 + .34 * math.sin(math.pi * f) ** .7) * r.uniform(.85, 1.2); g0 = t + L * f
                    out.append(at(g0, 1.08 + th * .6)); inn.append(at(g0, 1.08 - th * .55))
                ring = out + inn[::-1]; mid = [((ring[q][0] + ring[(q + 1) % 18][0]) / 2, (ring[q][1] + ring[(q + 1) % 18][1]) / 2) for q in range(18)]
                arcs += f"M{mid[-1][0]:.0f} {mid[-1][1]:.0f}" + "".join(f"Q{ring[q][0]:.0f} {ring[q][1]:.0f} {mid[q][0]:.0f} {mid[q][1]:.0f}" for q in range(18)) + "Z"
                t += math.tau / n
            if r.random() < .6:
                q = r.uniform(5, 10); u, v = x + step * .5 + r.uniform(-8, 8), y + r.uniform(-14, 14); dot += f"M{u-q:.0f} {v:.0f}a{q:.0f} {q*.8:.0f} 0 1 0 {2*q:.0f} 0a{q:.0f} {q*.8:.0f} 0 1 0 {-2*q:.0f} 0"
    return g(path(core, "#2a1206", extra='opacity=".34"') + path(arcs + dot, "#140c0a", "#140c0a", 5), 0, 0, 0, 1.5)


def panterka(s):
    s.bg(_leopard(1720, 820, 3))


def panterka_T():
    return _leopard(1720, 830, 5)


def panterka_F():
    return _leopard(830, 820, 7)


def panterka_B():
    return _leopard(830, 820, 9)


def _note(paper, dark, light):
    """Banknot 400 x 172 z kanapą w owalu; środek w (0, 0)."""
    wave = "".join(f'<ellipse rx="{150 - i * 16}" ry="{62 - i * 5}" fill="none" stroke="{dark}" stroke-width="2" opacity=".35" transform="rotate({i * 7 - 21})"/>' for i in range(7))
    return (rect(-200, -86, 400, 172, paper, 5, dark, 5) + rect(-184, -70, 368, 140, light, 4, dark, 4) + clip(wave, rect(-182, -68, 364, 136, "#000")) + rect(-172, -58, 344, 116, "none", 0, dark, 2) +
            f'<ellipse rx="56" ry="62" fill="{paper}" stroke="{dark}" stroke-width="6"/>' + g(sofa(dark, dark, dark, paper, 16), 0, 26, 0, .23) +
            "".join(circ(x, 0, 27, paper, dark, 4) + g(text("$", 44, "plakat", dark), x, 0) for x in (-108, 108)) + "".join(g(text("100", 30, "plakat", dark), x, y) for x in (-148, 148) for y in (-46, 46)))


def _money(w, h, seed, tint=False):
    r = random.Random(seed); tones = [("#dfeecb", "#1d5a34", "#b9d8a4"), ("#cfe6bd", "#17502d", "#a3cb92"), ("#e8f2d6", "#256a3e", "#c6e0b0")]
    if tint:
        tones = [("#ffffff60", "#000000b8", "#ffffff24"), ("#ffffff40", "#000000c0", "#ffffff10"), ("#ffffff78", "#000000b0", "#ffffff34")]
    pts = [(x + r.randint(-60, 60) + (j % 2) * 150, y + r.randint(-26, 26)) for j, y in enumerate(range(0, h + 120, 118)) for x in range(-60, w + 260, 300)]
    r.shuffle(pts); out = rect(0, 0, w, h, "#00000090" if tint else "#0f3a22")
    if tint:   # przezroczyste banknoty nie mogą na siebie nachodzić: równe rzędy lekko pochylone
        pts = [(x + (j % 2) * 212, y) for j, y in enumerate(range(20, h + 190, 190)) for x in range(-20, w + 420, 424)]
    for x, y in pts:
        a = r.uniform(-1.5, 1.5) if tint else r.uniform(-34, 34); out += ("" if tint else g(rect(-200, -86, 400, 172, "#061c10", 5, extra='opacity=".45"'), x + 9, y + 13, round(a, 1))) + g(_note(*r.choice(tones)), x, y, round(a, 1))
    return out


def dolary(s):
    s.out += _money(W, H, 4)


def dolary_T():
    return _money(W, TOP, 6)


def dolary_F():
    return _money(END, H, 8)


def dolary_B():
    return _money(END, H, 10)


def dolary_lakier(s):
    s.out += _money(W, H, 4, True)


def dolary_lakier_T():
    return _money(W, TOP, 6, True)


def dolary_lakier_F():
    return _money(END, H, 8, True)


def dolary_lakier_B():
    return _money(END, H, 10, True)


# --- Dowóz pizzy --------------------------------------------------------------------------------------------------------------------------------------------------------------------------

def _pizza(r, cut=True, seed=2):
    """Pizza z góry, środek w (0, 0); cut: jeden kawałek odjeżdża w lewo na ciągnącym się serze."""
    q = random.Random(seed); a0, a1 = math.radians(158), math.radians(202); out = ""
    def pie(inner_only=False):
        o = circ(0, 0, r, "#d98a35", INK, r * .035) + circ(0, 0, r * .93, "#f0ad4e") + circ(0, 0, r * .86, "#c8301c") + path("".join(("M" if i == 0 else "L") + f"{r*.83*(1+.03*math.sin(i*2.7))*math.cos(i*math.tau/60):.0f} {r*.83*(1+.03*math.sin(i*2.7))*math.sin(i*math.tau/60):.0f}" for i in range(60)) + "Z", "#ffd257")
        o += "".join(circ(round(r * k * math.cos(t)), round(r * k * math.sin(t)), round(r * z), "#ffe795") for k, t, z in ((q.uniform(.1, .75), q.uniform(0, 6.28), q.uniform(.03, .08)) for _ in range(26)))
        for i, (k, n) in enumerate(((.60, 8), (.24, 3))):
            for j in range(n):
                t = math.tau * j / n + i * .5 + .2; x, y = r * k * math.cos(t), r * k * math.sin(t); z = r * .118
                o += circ(round(x), round(y), round(z), "#c5271d", INK, r * .018) + circ(round(x), round(y), round(z * .78), "#de3d2b") + "".join(circ(round(x + z * u), round(y + z * v), round(z * .13), "#9c1a14") for u, v in ((-.3, -.2), (.25, -.35), (.1, .3), (-.35, .35), (.42, .12)))
        for j in range(9):
            t, k = math.tau * j / 9 + .55, q.uniform(.36, .46); o += g(path(f"M{-r*.07} 0Q0 {-r*.06} {r*.07} 0Q0 {r*.06} {-r*.07} 0Z", "#3f9b3c", INK, r * .012) + path(f"M{-r*.05} 0H{r*.05}", st="#a5dc7a", sw=r * .010), round(r * k * math.cos(t)), round(r * k * math.sin(t)), q.randint(0, 180))
        for j in range(7):
            t, k = math.tau * j / 7 + .1, q.uniform(.68, .76); o += circ(round(r * k * math.cos(t)), round(r * k * math.sin(t)), round(r * .042), INK) + circ(round(r * k * math.cos(t)), round(r * k * math.sin(t)), round(r * .018), "#ffd257")
        return o
    if not cut:
        return pie()
    R = r * 1.2; wedge = f"M0 0L{R*math.cos(a0):.0f} {R*math.sin(a0):.0f}L{-R*1.2:.0f} 0L{R*math.cos(a1):.0f} {R*math.sin(a1):.0f}Z"
    rest = f"M0 0L{R*math.cos(a0):.0f} {R*math.sin(a0):.0f}L{-R:.0f} {R:.0f}H{R:.0f}V{-R:.0f}H{-R:.0f}L{R*math.cos(a1):.0f} {R*math.sin(a1):.0f}Z"
    body = pie(); edge = lambda d: path(d, "none", INK, r * .035)
    out += clip(body, path(rest, "#000")) + edge(f"M{r*math.cos(a0):.0f} {r*math.sin(a0):.0f}L0 0L{r*math.cos(a1):.0f} {r*math.sin(a1):.0f}")
    dx = -r * .34
    for k, y0, y1, sag in ((.18, -.03, -.05, .02), (.36, .10, .13, .10), (.56, -.17, -.2, -.02), (.72, .24, .27, .12)):
        d = f"M{-r*k:.0f} {r*y0:.0f}Q{-r*k+dx*.5:.0f} {r*(y0+sag):.0f} {-r*k+dx:.0f} {r*y1:.0f}"; out += path(d, st=INK, sw=r * .062) + path(d, st="#ffd257", sw=r * .036)
    return out + g(clip(body, path(wedge, "#000")) + edge(f"M{r*math.cos(a0):.0f} {r*math.sin(a0):.0f}L0 0L{r*math.cos(a1):.0f} {r*math.sin(a1):.0f}"), dx, 0)


def _melt(w, h, seed, c="#ffd257"):
    """Ser spływający z górnej krawędzi."""
    r = random.Random(seed); x, d = -20, "M-20 -20"
    d += f"V{h*.35:.0f}"
    while x < w + 40:
        a, L = r.randint(46, 86), r.uniform(.35, 1.0) * h; gap = r.randint(34, 60)
        d += f"V{L:.0f}a{a/2} {a/2} 0 0 0 {a} 0V{h*.3:.0f}a{gap/2} {gap/2} 0 0 1 {gap} 0"; x += a + gap
    return path(d + "V-20Z", c, INK, 12)


def _gingham(w, h, q=58, a="#d5281e"):
    return rect(0, 0, w, h, "#fff8ea") + "".join(rect(i * 2 * q, 0, q, h, a, extra='opacity=".5"') for i in range(int(w / q / 2) + 1)) + "".join(rect(0, j * 2 * q, w, q, a, extra='opacity=".5"') for j in range(int(h / q / 2) + 1))


def pizza(s):
    b = rect(0, 0, W, H, grad("#1f8a47", "#146234")) + f'<g opacity=".22">{rays(2100, 380, 3200, 30, "#ffe795")}</g>' + clip(g(_gingham(W, 480), 0, 760), rect(0, 760, W, 480, "#000")) + rect(0, 744, W, 20, INK)
    b += clip(_melt(W, 190, 4), rect(962, 0, 1600, H, "#000")) + g(_pizza(330), 2150, 440, 8)
    s.bg(b)
    s.put(1385, 310, text("Mamma", 190, "pismo", WHITE, [(40, INK), (0, INK)], (6, 12, INK)), -5); s.put(1400, 475, text("MAFIA", 210, "gruby", "#ffd257", [(46, INK), (20, "#c8301c")], (8, 14, INK)), -5)
    s.put(1385, 655, text("30 MINUTES OR IT'S YOUR PROBLEM", fit("30 MINUTES OR IT'S YOUR PROBLEM", "wysoki", 740), "wysoki", WHITE, [(14, INK)], gap=1)); s.put(580, 668, text("PIZZA", 100, "gruby", "#ffd257", [(24, INK)]))


def pizza_T():
    return _gingham(W, TOP) + g(_pizza(540, False), 1735, 618)


def pizza_F():
    return rect(0, 0, END, H, "#1f8a47") + clip(_gingham(END, 480), rect(0, 0, 1, 1, "#000")) + g(_gingham(END, 480), 0, 720) + g(text("Mamma MAFIA", 128, "pismo", WHITE, [(24, INK)]), 617, 108)


def pizza_B():
    return rect(0, 0, END, H, grad("#1f8a47", "#146234")) + g(_gingham(END, 440), 0, 790) + _melt(END, 150, 9) + g(_pizza(235, False, 5), 617, 430) + g(text("NO WITNESSES, NO REFUNDS", 90, "wysoki", WHITE, [(16, INK)]), 617, 735)


# --- Ameryka ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

RED, BLUE, OLD = "#c4202e", "#1d2f66", "#f7f1e3"


def _plume(L, w, tone, tip=False):
    """Pióro w górę od (0, 0): światło z jednej strony, stosina, nacięcia."""
    a, b, hi = tone
    d = f"M{-w*.18:.0f} 0C{-w*.62:.0f} {-L*.25:.0f} {-w*.60:.0f} {-L*.72:.0f} {-w*.10:.0f} {-L:.0f}C{w*.42:.0f} {-L*.90:.0f} {w*.60:.0f} {-L*.45:.0f} {w*.22:.0f} 0Z"
    out = path(d, a) + path(f"M0 0C{w*.05:.0f} {-L*.4:.0f} {w*.02:.0f} {-L*.8:.0f} {-w*.10:.0f} {-L:.0f}C{w*.42:.0f} {-L*.90:.0f} {w*.60:.0f} {-L*.45:.0f} {w*.22:.0f} 0Z", b)
    if tip:
        out += path(f"M{-w*.46:.0f} {-L*.80:.0f}Q{-w*.34:.0f} {-L*.94:.0f} {-w*.10:.0f} {-L:.0f}Q{w*.30:.0f} {-L*.93:.0f} {w*.44:.0f} {-L*.76:.0f}Q0 {-L*.88:.0f} {-w*.46:.0f} {-L*.80:.0f}Z", hi)
    out += path(f"M0 {-L*.06:.0f}Q{w*.04:.0f} {-L*.5:.0f} {-w*.07:.0f} {-L*.94:.0f}", st=INK, sw=4, extra='opacity=".55"') + "".join(path(f"M{x*w:.0f} {-L*y:.0f}l{x*w*.5:.0f} {-L*.05:.0f}", st=INK, sw=5) for x, y in ((-.30, .42), (.30, .56)))
    return out + path(d, "none", INK, 9)


BROWN = (("#7a4724", "#552d14", "#b98352"), ("#8a5530", "#643819", "#c99560"), ("#a56a3a", "#7d4a22", "#d8a874"))


def _spread():
    """Prawe skrzydło uniesione: bark w (0, 0), nadgarstek w (250, -170)."""
    out = ""
    for i in range(10):                                     # lotki od nadgarstka
        t = i / 9; out += g(_plume(330 - 40 * abs(t - .35) - 70 * t, 74, BROWN[0], True), 262 - 26 * t, -168 + 40 * t, round(6 + 92 * t, 1))
    for i in range(8):                                      # lotki wzdłuż ramienia
        t = i / 7; out += g(_plume(236 - 40 * t, 72, BROWN[0], True), 236 - 200 * t, -130 + 120 * t, round(104 + 62 * t, 1))
    for i in range(9):
        t = i / 8; out += g(_plume(190 - 50 * t, 62, BROWN[1]), 256 - 30 * t, -170 + 30 * t, round(10 + 98 * t, 1))
    for i in range(8):
        t = i / 7; out += g(_plume(140 - 20 * t, 62, BROWN[1]), 226 - 200 * t, -136 + 122 * t, round(108 + 58 * t, 1))
    for i in range(15):                                     # pokrywy
        t = i / 14; x, y = 270 - 270 * t, -176 + 170 * t - 34 * math.sin(math.pi * t); out += g(_plume(82, 50, BROWN[2]), round(x), round(y), round(30 + 120 * t))
    return out + path("M280 -178C250 -214 180 -200 120 -142S20 -40 -20 -20L-10 24C40 0 90 -60 140 -104S240 -140 276 -140Z", "#b87a45", INK, 10) + path("M262 -180C230 -196 180 -176 130 -128S50 -50 10 -26", st="#e0b27c", sw=9)


def _claw(k=1):
    """Łapa: podudzie z góry (0, -110), szpony zaciśnięte wokół (0, 0)."""
    leg = path("M-26 -116L-20 -26H24L30 -116Z", "#f0b01e", INK, 10) + "".join(path(f"M-20 {y}q22 10 44 0", st="#b87408", sw=6) for y in (-96, -76, -56, -38))
    toe = lambda x, r: g(path("M-15 -34C-26 -4 -22 26 -6 40C6 44 16 34 16 20V-34Z", "#f0b01e", INK, 9) + path("M-10 32C-14 56 2 74 20 78C14 60 18 46 14 28Z", "#22242c", INK, 6) + path("M-8 -20v26", st="#ffe08a", sw=6), x, 0, r)
    return leg + toe(-30, 14) + toe(28, -12) + toe(-1, 0)


def _shield_us(r):
    d = f"M{-r*.8} {-r*.86}Q{-r*.4} {-r*.74} 0 {-r*.92}Q{r*.4} {-r*.74} {r*.8} {-r*.86}Q{r*.92} {-r*.2} {r*.70} {r*.32}Q{r*.46} {r*.80} 0 {r*1.08}Q{-r*.46} {r*.80} {-r*.70} {r*.32}Q{-r*.92} {-r*.2} {-r*.8} {-r*.86}Z"
    ins = rect(-r, -r, 2 * r, 2.2 * r, OLD) + "".join(rect(round(-r * .9 + i * r * .2571), -r, round(r * .1286), 2.2 * r, RED) for i in range(8)) + rect(-r, -r, 2 * r, r * .72, BLUE)
    ins += "".join(g(star(r * .10, OLD), round(x * r), round(y * r)) for x, y in ((-.6, -.62), (-.3, -.62), (0, -.66), (.3, -.62), (.6, -.62), (-.45, -.42), (-.15, -.44), (.15, -.44), (.45, -.42)))
    return clip(ins + path(f"M{r*.1} {-r}H{r}V{r*1.1}H{-r*.1}Q{r*.5} {r*.2} {r*.1} {-r}Z", "#000", extra='opacity=".16"') + path(f"M{-r*.68} {-r*.7}Q{-r*.76} {-r*.1} {-r*.56} {r*.34}", st=WHITE, sw=r * .06, extra='opacity=".7"'), path(d, "#000")) + path(d, "none", INK, r * .15) + path(d, "none", "#e8b93a", r * .07)


def _great_eagle():
    """Orzeł jak z godła: skrzydła w górze, tarcza na piersi, karabin i rewolwer w szponach. Ok. 1150 x 760, środek piersi w (0, 0)."""
    tail = "".join(g(_plume(210, 76, ("#fbf6ea", "#d5cfc0", "#ffffff")), x, 90, a) for x, a in ((-54, 208), (54, 152), (-30, 194), (30, 166), (0, 180)))
    wings = g(_spread(), 78, -50) + f'<g transform="translate(-78 -50) scale(-1 1)">{_spread()}</g>'
    body = path("M-96 -150C-150 -60 -140 80 -70 170Q0 214 70 170C140 80 150 -60 96 -150Z", "#6d3d1c", INK, 13)
    rows = "".join(path(f"M{x-19} {y-14}Q{x-19} {y+16} {x} {y+24}Q{x+19} {y+16} {x+19} {y-14}Z", ("#8a5530", "#7a4724", "#96603a")[(i + j) % 3], INK, 5) for j, y in enumerate(range(150, -150, -28)) for i in range(-4, 5) for x in [i * 31 + (j % 2) * 15] if abs(x) < 118 - abs(y - 10) * .30)
    body += clip(rows, path("M-96 -150C-150 -60 -140 80 -70 170Q0 214 70 170C140 80 150 -60 96 -150Z", "#000")) + path("M-96 -150C-150 -60 -140 80 -70 170Q0 214 70 170C140 80 150 -60 96 -150Z", "none", INK, 13)
    thigh = lambda q: g(path("M-46 -70C-70 -10 -54 60 -34 92L-20 74L-8 104L6 78L20 100L30 72C54 40 60 -20 44 -70Z", "#7a4724", INK, 11) + path("M-24 -30v50M0 -34v62M22 -28v48", st="#4c2811", sw=7), 86 * q, 150, -16 * q)
    guns = g(_rifle(), -250, 268, 14, .60) + f'<g transform="translate(262 262) rotate(-12) scale(-.66 .66)">{_revolver()}</g>'
    return tail + wings + thigh(-1) + thigh(1) + guns + g(_claw(), -146, 262, 12, .92) + g(_claw(), 146, 262, -12, .92) + body + g(_shield_us(104), 0, 26) + g(_eagle(), -4, -196, 0, .60)


def _eagle():
    """Głowa bielika z profilu, patrzy w lewo i drze dziób; ok. 560 x 620, środek w (0, 0)."""
    head = ("M-120 -190C-60 -262 70 -275 150 -205C196 -172 214 -128 222 -84L262 -92L232 -36L286 -24L240 26L296 58L240 88L284 142L222 150L250 214L186 202L190 268L132 236L112 300"
            "L70 250L30 306L6 246L-44 286L-52 224L-104 238C-92 190 -96 140 -110 96C-128 60 -150 10 -150 -40C-152 -100 -146 -152 -120 -190Z")
    out = path(head, OLD, INK, 18)
    out += clip(path("M260 -140C140 -120 120 60 150 330H330V-140Z", "#8fa0b8", extra='opacity=".35"') + path("M-120 -190C-60 -262 70 -275 150 -205", st=WHITE, sw=40), path(head, "#000")) + path(head, "none", INK, 18)
    out += path("M60 -40q50 20 60 70M110 20q50 24 52 76M40 60q50 24 50 80M100 110q46 20 44 66M-10 120q44 26 38 76M140 -90q40 14 52 52M-50 150q34 20 28 50", st="#b9b3a4", sw=11)
    out += path("M-118 40C-150 60 -196 74 -236 70C-206 104 -150 128 -102 116C-84 92 -92 58 -118 40Z", "#f09a1a", INK, 16)                        # dolna szczęka
    out += path("M-120 44C-160 58 -200 66 -232 66C-216 30 -180 4 -128 -6Z", "#7c1018", INK, 10) + path("M-124 46C-160 58 -190 60 -214 52C-196 34 -160 26 -128 28Z", "#ef6f78", INK, 7)
    out += path("M-104 -128C-170 -150 -250 -128 -286 -72C-306 -38 -306 6 -286 44C-272 14 -252 -6 -222 -8C-180 -8 -140 2 -104 12C-92 -30 -92 -84 -104 -128Z", grad("#ffd23f", "#f09a1a"), INK, 18)
    out += path("M-250 -86q28 -28 74 -30", st="#fff0a8", sw=13) + path("M-176 -62q20 -8 30 4", st=INK, sw=11)
    out += path("M-126 -128C-60 -150 40 -150 96 -120L92 -86C60 -98 -30 -98 -112 -88Z", "#e6dfcd", INK, 12)                                           # groźna brew
    out += path("M96 -96L226 -70", st="#d8b04a", sw=15) + path("M-112 -96C-60 -108 60 -106 92 -92C96 -30 66 22 8 22C-52 22 -108 -20 -112 -96Z", grad("#4a5a78", "#11151f"), INK, 13) + path("M-112 -96C-60 -108 60 -106 92 -92", st="#ffd970", sw=11)
    return out + path("M-74 -78L-30 -84L-62 -28L-86 -44ZM-14 -84L8 -85L-34 -10L-50 -20Z", "#ffffff", extra='opacity=".55"')


def _rifle(c="#4a5260", c2="#8a94a3", wood="#9a5a28"):
    """Karabin lufą w lewo; ok. 900 px, środek w (0, 0)."""
    return (rect(-470, -20, 270, 22, c2, 5, INK, 11) + rect(-486, -28, 44, 38, c, 6, INK, 11) + poly([(-405, -20), (-392, -62), (-378, -62), (-372, -20)], c, INK, 10) + rect(-250, -36, 200, 62, wood, 14, INK, 12) + "".join(path(f"M{x} -20v30", st=INK, sw=7) for x in (-218, -186, -154, -122, -90)) +
            path("M-60 -52H150L176 -34V34H-60Z", c, INK, 12) + path("M-10 34L-34 176C-20 196 40 200 62 184L76 34Z", c2, INK, 12) + "".join(path(f"M{-14-i*7} {74+i*32}l84 10", st=INK, sw=6) for i in range(3)) + path("M112 34L138 150C150 160 178 158 188 146L164 34Z", wood, INK, 12) + path("M78 34q4 48 48 42", st=INK, sw=10) +
            path("M176 -30L300 -16L430 -40C452 -40 460 -26 460 -8V94C458 108 444 112 430 104L300 36L176 26Z", wood, INK, 12) + rect(438, -42, 24, 156, c, 6, INK, 10) + rect(-20, -98, 170, 38, c2, 12, INK, 11) + rect(-34, -106, 30, 54, c, 8, INK, 10) + rect(136, -106, 26, 54, c, 8, INK, 10) + path("M20 -60v12M110 -60v12", st=INK, sw=16) + path("M-40 -40H130", st="#7b8492", sw=7))


def _revolver(m="#e8c15a", d="#b5832a", hi="#fff0b0"):
    """Złoty rewolwer lufą w lewo; ok. 520 px."""
    return (path("M110 20C150 40 190 120 214 214C190 236 140 240 112 226C100 150 76 90 40 50Z", "#f7f1e3", INK, 13) + path("M128 96l38 -14M142 140l40 -14M150 184l44 -12", st="#c9bfa6", sw=7) + path("M14 44q-10 76 50 72q34 -4 26 -50", st=INK, sw=13) + path("M44 50q-6 30 12 44", st=INK, sw=12) +
            rect(-300, -58, 270, 50, m, 8, INK, 13) + rect(-292, -14, 200, 26, d, 8, INK, 11) + poly([(-290, -58), (-272, -84), (-252, -58)], d, INK, 10) + path("M-60 -70H108L140 -40L122 40H20L-60 26Z", m, INK, 13) + rect(-46, -62, 118, 92, d, 18, INK, 12) + "".join(path(f"M{x} -44v56", st=INK, sw=8) for x in (-18, 13, 44)) +
            path("M112 -56L156 -96L172 -84L146 -36Z", d, INK, 11) + path("M-284 -44H-60", st=hi, sw=8) + path("M-30 -50h84", st=hi, sw=7))


def _burger(q=1.0):
    """Burger z flagą; środek w (0, 0), szerokość ok. 420."""
    out = path("M0 -140V-262", st="#c98a4a", sw=11) + path("M4 -262q46 -20 92 0t60 -4V-190q-40 14 -80 0t-72 4Z", OLD, INK, 9) + path("M4 -240q46 -20 92 0t60 -4M4 -212q46 -20 92 0t60 -4", st=RED, sw=10) + rect(4, -264, 48, 40, BLUE)
    out += path("M-196 46H196C200 110 160 140 110 140H-110C-160 140 -200 110 -196 46Z", "#e79a3c", INK, 14) + rect(-206, 4, 412, 62, "#6b3216", 30, INK, 13) + path("M-196 18H196L150 34L120 78L78 36L20 40L-30 96L-74 38L-140 36L-160 60Z", "#ffc928", INK, 11)
    out += path("M-214 0q26 34 54 6q26 34 54 4q26 34 54 4q26 34 54 0q26 34 54 2q26 34 54 -2q26 30 50 -4q12 -40 -30 -44H-184q-44 0 -30 34Z", "#57b03c", INK, 12) + rect(-190, -52, 380, 34, "#d8322a", 16, INK, 11)
    out += path("M-200 -48C-206 -140 -110 -176 0 -176S206 -140 200 -48Z", grad("#f7b956", "#e08a30"), INK, 14) + "".join(g(f'<ellipse rx="12" ry="7" fill="#fff0c8" stroke="{INK}" stroke-width="4"/>', x, y, a) for x, y, a in ((-120, -96, -30), (-60, -136, -12), (10, -112, 8), (76, -140, 14), (128, -92, 34), (-20, -152, 0), (-74, -84, -20), (60, -86, 20)))
    return out


def _boom(r, a, b, seed=1):
    """Fajerwerk."""
    q = random.Random(seed); n = 18; out = ""
    for i in range(n):
        t = math.tau * i / n; L = r * q.uniform(.78, 1.0); c, k = math.cos(t), math.sin(t)
        out += path(f"M{r*.22*c:.0f} {r*.22*k:.0f}L{L*c:.0f} {L*k:.0f}", st=(a, b)[i % 2], sw=r * .045) + circ(round(L * 1.12 * c), round(L * 1.12 * k), round(r * .045), (a, b)[i % 2])
    return out


def _flag_stripes(w, h, n, seed=0.0, amp=26):
    """Falujące pasy z cieniem fałd."""
    q = h / n; out = rect(0, 0, w, h, OLD); y = lambda x, b: b + amp * math.sin(x / 210 + seed)
    for i in range(-1, n + 1, 2):
        top = [(x, y(x, i * q)) for x in range(0, w + 41, 40)]; out += poly(top + [(x, v + q) for x, v in top[::-1]], RED)
    soft_ = lambda c, k: define(f'<linearGradient id="ID"><stop offset="0" stop-color="{c}" stop-opacity="0"/><stop offset=".5" stop-color="{c}" stop-opacity="{k}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></linearGradient>')
    dark, lite = soft_("#1a1030", .20), soft_("#ffffff", .32)
    return out + "".join(g(rect(0, -200, 420, h + 400, dark), x, 0, 0, 1, -12) + g(rect(0, -200, 260, h + 400, lite), x + 400, 0, 0, 1, -12) for x in range(-200 - int(seed * 210) % 660, w + 200, 660))


def _stars(x0, y0, w, h, q=86, r=25):
    return "".join(g(star(r, OLD), round(x0 + q * (i + .5 + .5 * (j % 2))), round(y0 + q * .8 * (j + .6))) for j in range(int(h / q / .8)) for i in range(int(w / q)))


def ameryka(s):
    b = _flag_stripes(W, H, 13) + rect(0, 0, 958, 600, BLUE) + _stars(0, 0, 958, 600) + rect(0, 594, 958, 14, OLD)
    b += g(_boom(130, "#ffd23f", RED, 2), 2060, 130) + g(_boom(110, RED, "#ffd23f", 4), 2370, 700)
    front = g(_great_eagle(), 1480, 400, 0, .84)
    s.bg(b); s.bg(front)
    s.put(2235, 270, text("'MERICA", fit("'MERICA", "plakat", 420), "plakat", OLD, [(40, INK), (20, BLUE)], (7, 12, INK), skew=6), -4)
    ribbon = poly([(-250, -8), (-176, -20), (-176, 78), (-250, 92), (-218, 40)], "#8c1420", INK, 10) + poly([(250, -8), (176, -20), (176, 78), (250, 92), (218, 40)], "#8c1420", INK, 10) + path("M-206 -52Q0 -84 206 -52V54Q0 22 -206 54Z", RED, INK, 11) + path("M-194 -38Q0 -68 194 -38M-194 40Q0 10 194 40", st="#ffd23f", sw=5)
    s.put(2235, 465, ribbon + g(text("FREEDOM*", 96, "wysoki", OLD, [(14, INK)], gap=3), 0, -14), -4)
    s.put(2235, 372, text("NOW WITH 20% MORE", 58, "wysoki", "#ffd23f", [(16, INK)], gap=2), -4); s.put(2235, 578, text("*terms and conditions apply", 42, "pedzel", OLD, [(14, INK)]), -4)


def ameryka_T():
    return _flag_stripes(W, TOP, 13, 1.4) + rect(964, 0, 1600, TOP, BLUE) + _stars(964, 0, 1600, TOP, 120, 34) + g(_boom(480, "#ffd23f", OLD, 6), 1735, 640, extra='opacity=".6"') + g(_revolver(), 1470, 760, 28, 1.1) + f'<g transform="translate(2000 760) rotate(-28) scale(-1.1 1.1)">{_revolver()}</g>' + g(_burger(), 1735, 660, 0, 1.35)


def ameryka_F():
    return _flag_stripes(END, H, 11, .6, 16) + rect(0, 0, END, 560, BLUE) + _stars(0, 180, END, 380) + g(text("LAND OF THE FEE", 128, "plakat", OLD, [(22, INK)], skew=4), 617, 108)


def ameryka_B():
    return _flag_stripes(END, H, 13, 2.2, 16) + rect(0, 0, END, 144, BLUE) + _stars(0, 0, END, 160, 80, 22) + g(_great_eagle(), 617, 400, 0, .60) + g(text("MY OTHER CAR", 110, "plakat", OLD, [(28, INK)]), 617, 650) + g(text("IS ALSO A LOAN", 110, "plakat", "#ffd23f", [(28, INK)]), 617, 750)


# --- High Roller: złota kanapa, żetony i ruletka. Za rozbicie banku w kasynie ------------------------------------------------------------------------------

REDS = ("#c22a3c", "#8e1526", "#4e0a18")


def _chip(r, c="#d8344a", edge="#fff4dc", core="#ffcf4a"):
    out = circ(0, 0, r, c, INK, r * .09) + "".join(g(rect(-r * .15, -r * .95, r * .30, r * .27, edge, r * .04), rot=i * 45) for i in range(8))
    return out + circ(0, 0, r * .62, core, INK, r * .06) + g(sofa(c, c, c, INK, 0), 0, r * .25, 0, r * .0023)


def _wheel(r):
    au = grad(*GOLD); out = circ(0, 0, r, "#5a2a14", INK, r * .05) + circ(0, 0, r * .92, au)
    q = lambda k, a: (r * k * math.cos(math.radians(a)), r * k * math.sin(math.radians(a)))
    for i in range(24):
        a0, a1 = i * 15, i * 15 + 15
        out += poly([q(.86, a0), q(.86, (a0 + a1) / 2), q(.86, a1), q(.52, a1), q(.52, a0)], "#1f7a44" if i == 0 else ("#d8344a", "#201820")[i % 2], "#ffe9b0", r * .012)
    return out + circ(0, 0, r * .52, "#7a3a1c", INK, r * .03) + "".join(g(rect(-r * .035, -r * .44, r * .07, r * .44, au, r * .03, INK, r * .018), rot=i * 90 + 20) for i in range(4)) + circ(0, 0, r * .13, au, INK, r * .03) + circ(*q(.69, 38), r * .055, WHITE, INK, r * .02)


def _damask(w, h, c="#a81f33", q=150):
    one = g(sofa(c, c, c, c, 0), 0, 0, 0, .20) + path("M0 -78q-26 -18 0 -44q26 26 0 44zM-40 14q-24 22 0 36M40 14q24 22 0 36", c, c, 5)
    return "".join(g(one, i * q + (j % 2) * q / 2, j * q * .8) for j in range(-1, int(h / q / .8) + 2) for i in range(-1, int(w / q) + 2))


def _bulbs(x0, x1, y, step=44, r=11):
    n = int((x1 - x0) / step); return "".join(circ(x0 + i * step, y, r * 2.1, "#ffd45a", extra='opacity=".28"') + circ(x0 + i * step, y, r, "#fff3b8", "#8a5410", 3) for i in range(n + 1))


def kasyno(s):
    au = grad(*GOLD); b = rect(0, 0, W, H, grad(*REDS)) + _damask(W, 1000)
    b += rect(0, 742, W, 74, "#2a0a14") + rect(0, 734, W, 9, au) + rect(0, 815, W, 9, au) + _bulbs(30, W, 779)
    b += rect(0, 824, W, 400, "#2f0a14") + rect(0, 906, W, 7, au)
    s.bg(b)
    s.bg(g(_wheel(250), 2300, 392))
    for x, y, q, a, c in ((1066, 640, 84, -14, "#3f7fd0"), (1196, 668, 64, 20, "#d8344a"), (1060, 480, 58, 30, "#1f8a4c"), (2030, 672, 62, 16, "#1f8a4c")):
        s.bg(g(_chip(q, c), x, y, a))
    s.put(1610, 262, text("High Roller", fit("High Roller", "pismo", 880), "pismo", au, [(46, INK), (16, "#5a0f1e")], (8, 14, INK)), -4)
    s.put(1590, 700, sofa("#f0b429", "#a8680e", "#ffe07a"), 0, 1.10)
    s.put(600, 656, text("21", 130, "plakat", au, [(20, INK)]))
    s.put(210, 600, _chip(74))


def kasyno_T():
    au = grad(*GOLD); return rect(0, 0, W, TOP, REDS[1]) + _damask(W, TOP) + rect(1010, 60, 1450, 1116, "none", 60, au, 14) + rect(1046, 96, 1378, 1044, "none", 40, au, 5) + g(_wheel(420), 1735, 618)


def kasyno_F():
    au = grad(*GOLD); return rect(0, 0, END, H, grad(*REDS)) + _damask(END, 740) + rect(0, 0, END, 178, "#2a0a14") + _bulbs(30, END, 24, 44, 8) + _bulbs(30, END, 160, 44, 8) + g(text("High Roller", 128, "pismo", au, [(18, INK)]), 617, 92) + rect(0, 950, END, 260, "#2f0a14") + rect(0, 944, END, 8, au)


def kasyno_B():
    au = grad(*GOLD); return (rect(0, 0, END, H, grad(*REDS)) + _damask(END, 900) + rect(232, 166, 770, 696, "none", 40, au, 12) + g(sofa("#f0b429", "#a8680e", "#ffe07a"), 617, 520, 0, 1.25)
        + g(text("Broke the bank", 104, "pismo", au, [(20, INK)]), 617, 620) + g(_chip(62, "#3f7fd0"), 440, 750, -12) + g(_chip(70), 617, 752) + g(_chip(62, "#1f8a4c"), 794, 750, 14) + rect(0, 906, END, 300, "#2f0a14"))
