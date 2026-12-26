"""Rzeczy do minigierek w Siedzibie -> assets/models/minigry/<nazwa>.glb

    python tools/furniture/minigry.py [nazwa ...]      potem import w Godocie

Te same klocki i zasady co gear.py i staff.py: metry, środek podstawy w (0, 0, 0), przód w stronę +Z. Rzeczy do ręki mają zero tam,
gdzie się je trzyma. Obrazki (szyld, boki, skala) kładzie gra: tools/textures/minigry.py. Miejsca: staff_room.gd i garage_room.gd.
"""
import math
import os
import random
import sys

import numpy as np

import build as B
import hq  # noqa: F401  materiały sd_*
from build import F, I, V
from gear import G, TAU

OUT = "assets/models/minigry"
ALL = {}

for _k, _c, _r in (("mg_fiolet", (.27, .19, .47), .6), ("mg_koral", (.93, .38, .34), .6), ("mg_grafit", (.17, .16, .21), .7)):
    I.MATS[_k] = ("farba", _c, _r, 0)


def item(fn):
    ALL[fn.__name__] = fn
    return fn


# --- automat -----------------------------------------------------------------------------------------------

# Przód boku automatu: (wysokość, jak daleko w stronę gracza). Ekran leży między EKRAN[0] a EKRAN[1] - te same liczby ma arcade_game.gd.
BOK = [(0, .30), (.10, .33), (.70, .33), (.80, .42), (.86, .43), (.90, .40), (.955, .24), (1.02, .20), (1.50, .06), (1.54, .10), (1.58, .30), (1.82, .33), (1.86, .28)]
EKRAN = ((1.035, .165), (1.485, .035))


@item
def automat(g):
    """Automat z lat, kiedy kanapy były cięższe."""
    X, T, back = .335, .026, -.34
    for s in (-1, 1):
        x0, x1 = sorted((s * X, s * (X - T)))
        for (y0, z0), (y1, z1) in zip(BOK, BOK[1:]):
            for x, n in ((x0, -1), (x1, 1)):
                g.poly([V(x, y0, back), V(x, y0, z0), V(x, y1, z1), V(x, y1, back)], "@mg_fiolet", V(n, 0, 0))
            g.poly([V(x0, y0, z0), V(x1, y0, z0), V(x1, y1, z1), V(x0, y1, z1)], "@mg_koral", V(0, z0 - z1, y1 - y0))
        g.poly([V(x0, BOK[-1][0], back), V(x1, BOK[-1][0], back), V(x1, BOK[-1][0], BOK[-1][1]), V(x0, BOK[-1][0], BOK[-1][1])], "@mg_koral", V(0, 1, 0))
        g.tube([(s * X, y, z) for y, z in BOK], .006, "mg_koral", 8)
    w = X - T
    flat = lambda y0, z0, y1, z1, slot, u=w: g.poly([V(-u, y0, z0), V(u, y0, z0), V(u, y1, z1), V(-u, y1, z1)], "@" + slot, V(0, z0 - z1, y1 - y0))
    flat(.0, .275, .71, .305, "mg_grafit"); flat(1.86, .28, 1.861, back, "mg_grafit")
    g.poly([V(-X, 0, back), V(X, 0, back), V(X, 1.86, back), V(-X, 1.86, back)], "@mg_grafit", V(0, 0, -1))
    g.rbox(-w, w, .0, .07, .20, .315, "czarny", .010)
    # wrzutnik monet i drzwiczki
    f = g.front(.302)
    F.rb(f, -.17, .17, .16, .56, 0, .014, "@mg_fiolet", .006)
    for x in (-.075, .075):
        F.rb(f, x - .05, x + .05, .36, .50, .014, .024, "@alu", .004); f.box(x - .004, x + .004, .40, .46, .024, .026, "@czarny", "d"); F.rb(f, x - .032, x + .032, .22, .30, .012, .020, "@czarny", .004)
    # pulpit: joystick i cztery guziki
    q = [V(-w, .775, .345), V(w, .775, .345), V(w, .775, .345), V(-w, .775, .345)]
    flat(.70, .30, .79, .40, "mg_fiolet"); flat(.79, .40, .835, .405, "mg_koral")
    top = lambda x, t, h=0.0: V(x, .84 + .085 * t, .405 - .19 * t) + F.unit(V(0, .19, .085)) * h
    g.poly([top(-w, 0), top(w, 0), top(w, 1), top(-w, 1)], "@mg_grafit", V(0, .19, .085))
    n = F.unit(V(0, .19, .085))
    g.turn(*top(-.15, .45), [(.040, 0), (.040, .006), (.026, .012), (0, .014)], "czarny", 20, tuple(n)); a = top(-.15, .45, .010); b = top(-.15, .45, .085) + V(.010, 0, .006)
    g.tube([a, b], .007, "alu", 10); g.ball(*b, .026, .026, .026, "bl_czerwona", 18, 11)
    for x, t, c in ((.02, .42, "zolty"), (.10, .56, "bl_czerwona"), (.18, .62, "bl_niebieska"), (.255, .60, "bl_zielona")):
        g.turn(*top(x, t), [(.030, 0), (.030, .008), (.025, .010), (.023, .020), (0, .023)], c, 20, tuple(n))
    g.poly([top(-w, 1), top(w, 1), V(w, .98, .205), V(-w, .98, .205)], "@mg_grafit", V(0, .19, .1))
    # ekran w głębokiej czarnej ramie
    (y0, z0), (y1, z1) = EKRAN
    e = .185; m = lambda t: (y0 + (y1 - y0) * t, z0 + (z1 - z0) * t); nn = F.unit(V(0, z0 - z1, y1 - y0))
    g.poly([V(-w, .98, .205), V(w, .98, .205), V(w, y0, z0 + .012), V(-w, y0, z0 + .012)], "@czarny", V(0, 1, .4)); g.poly([V(-w, y1, z1 + .012), V(w, y1, z1 + .012), V(w, 1.54, .085), V(-w, 1.54, .085)], "@czarny", V(0, -.4, 1))
    for s in (-1, 1):
        g.poly([V(s * e, y0, z0 + .003), V(s * w, y0, z0 + .012), V(s * w, y1, z1 + .012), V(s * e, y1, z1 + .003)], "@czarny", nn)
    g.poly([V(-e, y0, z0), V(e, y0, z0), V(e, y1, z1), V(-e, y1, z1)], "@czarny", nn)
    # daszek z głośnikiem i szyld (podświetlony obrazek kładzie gra)
    g.poly([V(-w, 1.54, .085), V(w, 1.54, .085), V(w, 1.585, .295), V(-w, 1.585, .295)], "@mg_grafit", V(0, -1, .2)); flat(1.585, .295, 1.825, .325, "czarny")
    for i in range(7):
        g.bar(-.13, .13, 1.548 + i * .004, 1.552 + i * .004, .115 + i * .022, .124 + i * .022, "czarny", .001)
    g.pad(-.10, .02, 1.861, 1.895, -.16, -.06, "karton", .006); g.turn(.18, 1.861, -.05, [(0, 0), (.036, 0), (.040, .085), (.034, .085), (.032, .012), (0, .012)], "bl_czerwona", 18)      # zapomniane na górze


# --- siłomierz ---------------------------------------------------------------------------------------------

@item
def silomierz(g):
    """Siłomierz z wesołego miasteczka: podest z grzybkiem, maszt 2,5 m, dzwon. Prowadnica krążka: x = 0, z = -0,115, y od 0,30 do 2,34 (strength_game.gd)."""
    g.rbox(-.36, .36, 0, .10, -.34, .46, "drewno_ciemne", .012)
    for i in range(6):
        g.bar(-.35, .35, .100, .116, -.33 + i * .131, -.21 + i * .131, "sd_sosna" if i % 2 else "drewno_jasne", .004)
    for x in (-.33, .33):
        g.bar(x - .02, x + .02, .02, .085, -.30, .463, "mg_koral", .004)
    g.turn(0, .116, .22, [(0, 0), (.150, 0), (.150, .016), (.120, .024), (.075, .026), (.075, .050), (0, .050)], "stal", 32)
    g.turn(0, .160, .22, [(0, 0), (.095, 0), (.125, .012), (.130, .034), (.105, .056), (0, .064)], "bl_czerwona", 34, soft=True)
    g.rbox(-.215, .215, .10, 2.52, -.24, -.135, "mg_fiolet", .014)                                                   # maszt; skalę kładzie gra na z = -0,134
    for s in (-1, 1):
        g.rbox(s * .215 - .030, s * .215 + .030, .10, 2.52, -.25, -.112, "mg_koral", .010)
        for i in range(12):
            g.ball(s * .215, .32 + i * .19, -.106, .017, .017, .013, ("neon_zolty", "swiatlo")[i % 2], 12, 8)
        g.tube([(s * .20, .12, .02), (s * .205, .62, -.13)], .014, "stal", 10)
    g.tube([(0, .28, -.112), (0, 2.38, -.112)], .006, "alu", 10)
    g.rbox(-.28, .28, 2.50, 2.60, -.26, -.09, "mg_koral", .016)
    g.tube([(0, 2.44, -.17), (0, 2.66, -.17)], .012, "stal", 10)
    g.turn(0, 2.43, -.115, [(.105, 0), (.108, .006), (.090, .030), (.074, .085), (.045, .115), (.016, .125), (0, .128)], "zloto", 34, soft=True); g.ball(0, 2.432, -.115, .022, .022, .022, "mg_grafit", 14, 9)
    g.rbox(-.33, .33, 2.595, 2.755, -.215, -.160, "mg_koral", .014); F.rb(g.front(-.160), -.305, .305, 2.617, 2.733, 0, .010, "@mg_fiolet", .004)      # tabliczka z rekordem
    for i in range(5):                                                                                               # promienie nad nią
        a = math.radians(-60 + 30 * i); c = V(0, 2.75, -.190)
        g.tube([c + V(math.sin(a) * .06, math.cos(a) * .04, 0), c + V(math.sin(a) * .20, math.cos(a) * .15, 0)], .012, "zolty", 8)


@item
def krazek(g):
    """Krążek jeżdżący po prowadnicy; środek w zerze."""
    g.pad(-.060, .060, -.030, .030, -.010, .038, "bl_czerwona", .014); g.pad(-.040, .040, -.008, .008, .036, .042, "zloto", .003)


@item
def mlot(g):
    """Drewniany młot: trzonek wzdłuż +Y, chwyt od 0 do 0,2, głowica na 0,78 (bije stroną +Z)."""
    g.tube([(0, -.05, 0), (0, .80, 0)], .014, "drewno_jasne", 12)
    for i in range(7):
        g.ring((0, .0 + i * .028, 0), (0, 1, 0), .019, .005, "bl_czarna", 16, 6)
    g.turn(0, .78, -.17, [(0, 0), (.088, 0), (.098, .010), (.098, .060), (.090, .070), (.090, .270), (.098, .280), (.098, .330), (.088, .340), (0, .340)], "drewno_jasne", 30, (0, 0, 1))
    for z in (-.145, .115):
        g.turn(0, .78, z, [(.099, 0), (.101, .006), (.101, .024), (.099, .030)], "bl_czerwona", 30, (0, 0, 1))
    g.turn(0, .872, 0, [(0, 0), (.020, 0), (.018, .012), (0, .014)], "stal", 14)


# --- zespół ------------------------------------------------------------------------------------------------

@item
def gitara(g):
    """Gitara do grania (bez stojaka): zero w środku pudła, gryf w stronę +Y, struny w stronę +Z."""
    import build
    tmp = G("x"); build.ALL["gitara"](tmp)
    # Bierzemy tę samą gitarę co na stojaku, bez rurek stojaka i pochyłu.
    for slot, v in tmp.mat.items():
        for i in range(0, len(v), 3):
            tri = v[i:i + 3]
            if slot == "czarny" and max(q[2] for q in tri) - min(q[2] for q in tri) >= 0 and not all(abs(q[2] + (q[1] - .1) * .22 - .0565) < .004 for q in tri):
                continue
            for q in tri:
                p = V(q[0], q[1] - .36, q[2] + (q[1] - .1) * .22)
                g.mat.setdefault(slot, []).append(tuple(p) + tuple(q[3:]))


@item
def stojak_gitary(g):
    """Stojak na gitarę z sypialni; gitara stoi w (0, 0,38, 0) pochylona o 12,4 stopnia do tyłu."""
    P = lambda *p: p
    for x in (-1, 1):
        g.tube([P(x * .02, .62, -.18), P(x * .17, .0, -.20)], .009, "czarny")
        g.tube([P(x * .02, .62, -.18), P(x * .07, .16, .02), P(x * .07, .10, .13), P(x * .07, .13, .14)], .008, "czarny", 6, .03)
        g.tube([P(x * .07, .14, .02), P(x * .15, .0, .13)], .009, "czarny")
        g.ball(*P(x * .07, .13, .14), .012, .012, .012, "bl_czerwona", 10, 7)


def wiaderko(g, x, y, z, r, h, slot, tilt=0.0, turn=0.0, band="tk_krem"):
    """Wiadro dnem do góry - dno to membrana."""
    with g.at((x, y, z), rx=tilt, ry=turn):
        g.turn(0, 0, 0, [(r * 1.16, 0), (r * 1.20, .008), (r * 1.16, .022), (r * 1.13, .024), (r * 1.02, h - .014), (r * .98, h - .002), (r * .90, h), (r * .86, h - .008), (0, h - .008)], slot, 34)
        g.turn(0, h * .40, 0, [(r * 1.092, 0), (r * 1.10, .003), (r * 1.076, h * .22), (r * 1.066, h * .22 + .003)], band, 34)
        g.curve([(-r * 1.18, .02, 0), (-r * 1.1, -.0 + h * .30, r * .7), (0, h * .12, r * 1.24), (r * 1.1, h * .30, r * .7), (r * 1.18, .02, 0)], .004, "stal", 8)
        for i in range(5):
            a = TAU * i / 5 + x * 9
            g.turn(math.cos(a) * r * .4, h - .0075, math.sin(a) * r * .4, [(r * .10, 0), (0, .001)], "bl_czarna", 10)


# Gdzie co stoi (x, wierzch, z), w układzie bębniarza patrzącego w stronę +Z: te same liczby ma band_game.gd (HITS).
@item
def bebny(g):
    """Perkusja z tego, co wyciekło, i tego, co się nie domywa: beczka, trzy wiadra, skrzynki, dwie pokrywki."""
    r = random.Random(4)
    g.turn(0, .270, -.02, [(0, .010), (.215, .010), (.225, 0), (.240, 0), (.246, .014), (.240, .030), (.236, .034), (.236, .125), (.246, .133), (.246, .150), (.236, .158), (.236, .250), (.240, .254), (.246, .270), (.240, .284), (.225, .284), (.215, .274), (0, .274)], "bl_niebieska", 40, (0, 0, 1))
    f = g.front(.2545)
    for a, b, c, d in ((-.110, .110, .235, .262), (-.110, -.086, .262, .320), (.086, .110, .262, .320), (-.086, .086, .262, .285), (-.080, .080, .285, .345)):
        F.rb(f, a, b, c, d, 0, .004, "@tk_krem", .002)                                                              # kanapa od szablonu
    for s in (-1, 1):
        g.pad(s * .20 - .05, s * .20 + .05, 0, .06, .02, .22, "drewno_ciemne", .010)
    for x, z, h, c in ((-.33, -.10, .20, "bl_czerwona"), (.33, -.10, .20, "zolty")):                                 # skrzynki pod wiadra
        for y in (.0, .10):
            g.rbox(x - .15, x + .15, y, y + .085, z - .13, z + .13, c, .012)
        g.rbox(x - .13, x + .13, .08, .11, z - .11, z + .11, c, .004)
    wiaderko(g, -.33, .185, -.10, .125, .270, "alu", 0, 20, "bl_czerwona"); wiaderko(g, .33, .185, -.10, .135, .245, "bl_zielona", 0, -30)
    g.tube([(-.10, .50, .10), (-.13, .53, .10)], .010, "stal", 8); wiaderko(g, 0, .505, .08, .110, .115, "bl_pomarancz" if "bl_pomarancz" in I.MATS else "pomaranczowy", 0, 0)
    for s in (-1, 1):
        g.tube([(s * .07, .50, .10), (s * .09, .515, .10)], .012, "stal", 8)
    # statywy: mop i grabie
    g.tube([(-.56, 0, .06), (-.55, .80, .04)], .012, "drewno_jasne", 10)
    for i in range(12):
        a = TAU * i / 12
        g.tube([(-.56, .05, .06), (-.56 + .11 * math.cos(a), .008, .06 + .11 * math.sin(a))], .010, ("tk_krem", "sd_siatka")[i % 2], 7)
    g.tube([(.56, .02, .06), (.55, .84, .04)], .012, "drewno_jasne", 10); g.tube([(.42, .02, .06), (.70, .02, .06)], .010, "bl_zielona", 8)
    for i in range(7):
        g.tube([(.43 + i * .043, .02, .06), (.43 + i * .043, .008, .13)], .005, "bl_zielona", 6)
    g.pad(-.30, -.22, .0, .10, .20, .27, "folia", .010); g.turn(-.26, .10, .235, [(.014, 0), (.014, .016), (0, .017)], "bl_niebieska", 12)                              # woda dla perkusisty


@item
def pokrywka(g):
    """Pokrywka od gara jako talerz; zero w środku (tu się kiwa)."""
    g.turn(0, 0, 0, [(0, .030), (.035, .028), (.060, .012), (.165, -.010), (.178, -.012), (.180, -.016), (.165, -.015), (.060, .006), (0, .010)], "zloto", 40)
    g.turn(0, .028, 0, [(.010, 0), (.010, .014), (.022, .022), (.022, .032), (0, .036)], "czarny", 16)


@item
def lyzka(g):
    """Pałka: drewniana łyżka z kuchni. Trzyma się w zerze, uderza końcem w +Y."""
    g.tube([(0, -.10, 0), (0, .20, 0)], .0075, "drewno_jasne", 10); g.ball(0, .235, 0, .024, .038, .010, "drewno_jasne", 16, 10)


# --- rzutki ------------------------------------------------------------------------------------------------

def rzutka(g, c):
    g.turn(0, 0, 0, [(0, 0), (.0022, .010), (.0022, .034), (.0062, .040), (.0074, .062), (.0074, .080), (.0034, .088), (.0030, .135)], "stal", 12, (0, 0, 1))
    for i in range(4):
        g.ring((0, 0, .046 + i * .010), (0, 0, 1), .0072, .0012, "czarny", 12, 5)
    for k in range(4):
        a = TAU * k / 4 + TAU / 8; p = V(math.cos(a), math.sin(a), 0)
        for s in (1, -1):
            g.poly([V(0, 0, .098), p * .028 + V(0, 0, .112), p * .028 + V(0, 0, .146), V(0, 0, .138)], "@" + c, np.cross(p, V(0, 0, 1)) * s)


@item
def rzutka_a(g):
    """Rzutka: ostrze w zerze, lotki w stronę +Z."""
    rzutka(g, "bl_czerwona")


@item
def rzutka_b(g):
    rzutka(g, "bl_niebieska")


@item
def rzutka_c(g):
    rzutka(g, "zolty")


@item
def tabliczka_kredowa(g):
    """Tabliczka z kredą na wyniki, 0,74 x 0,40, na ścianę."""
    g.rbox(-.37, .37, 0, .40, 0, .020, "drewno_ciemne", .006); F.rb(g.front(.020), -.335, .335, .035, .365, 0, .003, "@mg_grafit", .001)
    g.rbox(-.30, .30, -.012, .006, .0, .050, "drewno_ciemne", .004); g.tube([(-.20, .014, .036), (-.14, .014, .034)], .006, "papier", 8); g.pad(.10, .19, .006, .036, .016, .046, "tk_bordo", .006)


@item
def guzik_kosz(g):
    """Czerwony guzik konkursu rzutów na żółto-czarnej tabliczce; zero w środku, na ścianie."""
    g.rbox(-.17, .17, -.17, .17, 0, .014, "czarny", .012); f = g.front(.014)
    F.rb(f, -.150, .150, -.150, .150, 0, .005, "@zolty", .003)
    for a in (-.105, -.035, .035, .105):
        F.rb(f, a - .013, a + .013, -.146, -.118, .005, .006, "@czarny", .001); F.rb(f, a - .013, a + .013, .118, .146, .005, .006, "@czarny", .001)
    g.turn(0, 0, .018, [(0, 0), (.098, 0), (.098, .012), (.086, .020), (0, .020)], "stal", 36, (0, 0, 1)); g.turn(0, 0, .034, [(0, 0), (.074, 0), (.078, .012), (.070, .030), (.040, .038), (0, .040)], "bl_czerwona", 36, (0, 0, 1), soft=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or ALL:
        g = G(n)
        ALL[n](g)
        for key in ("b", "d"):
            assert not g.tri[key], f"{n}: ścianki bez materiału"
        g.scale_uv()
        g.write(f"{OUT}/{n}.glb")
        print(n, sum(len(v) for v in g.mat.values()) // 3, "trójkątów")


if __name__ == "__main__":
    main()
