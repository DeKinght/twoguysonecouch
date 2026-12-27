"""Wystrój kasyna, część druga: piwnica, neony i elewacja. Uruchamia kasyno_meble.py."""
import math
import random

import numpy as np

import kasyno_meble as K
from build import F, V, Facade
from gear import TAU
from kasyno import between, bulbs
from kasyno_meble import GOLD, GREEN, RED, W, WL, art, item


# --- neony: same rurki (nie idą do malowania), plecy na z = 0 -----------------------------------------------------

def tube(g, q, slot, r=.011, z=.045, closed=False, k=4):
    p = [(u, v, z) for u, v in q]; g.curve(p, r, slot, 10, k, closed)


def line(g, q, slot, r=.011, z=.045):
    g.tube([(u, v, z) for u, v in q], r, slot, 10, .018)


def clips(g, pts, z=.045):
    for u, v in pts:
        g.tube([(u, v, 0), (u, v, z)], .006, "stal", 8)


@item
def neon_kanapa(g):
    """Różowa kanapa z żółtą gwiazdą, 1,1 x 0,7 m."""
    line(g, [(-.50, -.20), (.50, -.20), (.50, .10), (.38, .14), (.32, .06), (.32, -.04), (-.32, -.04), (-.32, .06), (-.38, .14), (-.50, .10), (-.50, -.20)], "neon", .014); tube(g, [(-.36, .13), (-.36, .24), (-.24, .31), (0, .34), (.24, .31), (.36, .24), (.36, .13)], "neon", .014)
    line(g, [(0, -.04), (0, -.19)], "neon", .011)
    for s in (-1, 1):
        line(g, [(s * .42, -.21), (s * .45, -.31)], "neon_zolty", .012)
    q = [(.60 + (.13 if i % 2 == 0 else .052) * math.sin(TAU * i / 10), .36 + (.13 if i % 2 == 0 else .052) * math.cos(TAU * i / 10)) for i in range(11)]; line(g, q, "neon_zolty", .011); clips(g, [(-.45, -.19), (.45, -.19), (0, .33), (.60, .23)])


@item
def neon_karty(g):
    """Wachlarz czterech kart."""
    for i in range(4):
        a = math.radians(27 - i * 18); o = V(-.03 + i * .02, -.42); R = lambda u, v: (o[0] + u * math.cos(a) - v * math.sin(a), o[1] + u * math.sin(a) + v * math.cos(a)); c = ("neon_cyjan", "neon")[i % 2]; z = .030 + i * .014
        line(g, [R(-.13, .36), R(.13, .36), R(.13, .76), R(-.13, .76), R(-.13, .36)], c, .010, z); m = [(0, .07), (.05, 0), (0, -.07), (-.05, 0), (0, .07)] if i % 2 else [(0, -.06), (.062, .015), (.035, .055), (0, .025), (-.035, .055), (-.062, .015), (0, -.06)]
        line(g, [R(u, .56 + v) for u, v in m], "neon_zolty" if i % 2 else "neon", .009, z); clips(g, [R(0, .37)], z)


@item
def neon_strzalka(g):
    """Strzałka zawinięta w dół."""
    tube(g, [(-.30, .28), (.05, .30), (.26, .20), (.28, .0), (.12, -.10), (-.06, -.14)], "neon_cyjan", .014); line(g, [(.06, -.02), (-.10, -.16), (.08, -.28)], "neon_cyjan", .014); tube(g, [(-.28, .20), (.04, .21), (.17, .14), (.17, .02), (.06, -.04)], "neon_zolty", .009); clips(g, [(-.28, .28), (.27, .02)])


@item
def neon_siodemki(g):
    for i in range(3):
        x = -.34 + i * .34; line(g, [(x - .12, .15), (x - .12, .21), (x + .12, .21), (x + .02, -.02), (x - .02, -.21)], ("neon", "neon_zolty", "neon")[i], .015); clips(g, [(x, .21), (x - .01, -.18)])


@item
def neon_kosci(g):
    """Dwie kostki w rzucie."""
    for (ox, oy, s, a, c) in ((-.20, -.06, .26, .22, "neon"), (.20, .10, .23, -.26, "neon")):
        R = lambda u, v: (ox + (u * math.cos(a) - v * math.sin(a)) * s, oy + (u * math.sin(a) + v * math.cos(a)) * s)
        line(g, [R(-.75, .35), R(0, .75), R(.75, .35), R(.75, -.50), R(0, -.92), R(-.75, -.50), R(-.75, .35)], c, .012); line(g, [R(-.75, .35), R(0, -.05), R(.75, .35)], c, .012); line(g, [R(0, -.05), R(0, -.90)], c, .012)
        for u, v in ((0, .35), (-.38, -.08), (-.38, -.42), (.24, -.10), (.38, -.28), (.52, -.46)):
            g.ball(*R(u, v), .045, .020, .020, .012, "neon_zolty", 12, 8)
        clips(g, [R(0, .74), R(0, -.90)])


@item
def neon_podkowa(g):
    q = [(.24 * math.sin(a) * (1.0 if abs(a) < 2.3 else .92), -.02 - .26 * math.cos(a)) for a in np.linspace(-2.62, 2.62, 22)]; tube(g, q, "neon_cyjan", .017, k=2); q = [(.17 * math.sin(a), -.02 - .18 * math.cos(a)) for a in np.linspace(-2.4, 2.4, 18)]; tube(g, q, "neon_cyjan", .009, k=2)
    for s in (-1, 1):
        line(g, [(s * .10, .215), (s * .17, .215)], "neon_cyjan", .014)
        for a in (.7, 1.4, 2.1):
            g.ball(s * .205 * math.sin(a), -.02 - .22 * math.cos(a), .045, .013, .013, .010, "neon_zolty", 10, 6)
    clips(g, [(0, -.28), (-.13, .20), (.13, .20)])


@item
def neon_plomien(g):
    """Papryka w płomieniu."""
    tube(g, [(-.14, -.26), (-.24, -.06), (-.14, .10), (-.12, .28), (0, .14), (.06, .34), (.14, .12), (.24, -.04), (.14, -.26)], "neon", .013); tube(g, [(-.06, -.20), (-.10, -.06), (0, .06), (.08, -.06), (.06, -.20)], "neon_zolty", .011); clips(g, [(-.14, -.25), (.14, -.25), (.05, .32)])


# --- piwnica -------------------------------------------------------------------------------------------------------

@item
def lampion(g):
    """Czerwony papierowy lampion; zero przy suficie."""
    g.tube([(0, 0, 0), (0, -.34, 0)], .005, "czarny", 8); n = 9; R = .19
    for i in range(n):
        a0, a1 = (-1.18 + 2.36 * k / n for k in (i, i + 1)); y = lambda a: -.52 + .165 * math.sin(a) / math.sin(1.18); r = lambda a: R * math.cos(a) ** .55; m = (a0 + a1) / 2
        g.turn(0, 0, 0, [(r(a0), y(a0)), (r(m) * 1.045, y(m)), (r(a1), y(a1))], "lampion", 34)
    for s in (-1, 1):
        g.turn(0, -.52 + s * .168 - .012, 0, [(0, 0), (.112, 0), (.116, .012), (.112, .024), (0, .024)], GOLD, 28)
    g.tube([(0, -.70, 0), (0, -.78, 0)], .004, RED, 8); g.ball(0, -.79, 0, .018, .018, .018, GOLD, 12, 8); g.turn(0, -.92, 0, [(0, 0), (.026, 0), (.014, .11), (0, .12)], RED, 14)


@item
def lampa_blacha(g):
    """Emaliowany klosz warsztatowy na kablu 0,6 m."""
    g.tube([(0, 0, 0), (.004, -.22, 0), (0, -.42, 0)], .006, "czarny", 8); g.turn(0, -.62, 0, [(.21, 0), (.218, .008), (.190, .055), (.110, .110), (.050, .140), (.042, .20), (0, .205)], "kas_klosz_z", 34); g.turn(0, -.616, 0, [(.204, 0), (.180, .050), (.10, .102), (0, .115)], "ks_krem", 34); g.turn(0, -.60, 0, [(0, 0), (.034, .010), (.040, .040), (.026, .085), (0, .095)], "swiatlo", 16, soft=True)


@item
def skrzynki(g):
    """Skrzynki po mleku: stos i jedna obok."""
    def crate(x, y, z, yaw, c):
        with g.at((x, y, z), ry=yaw):
            for s in (-1, 1):
                for v in (.0, .115, .23):
                    g.bar(-.19, .19, v, v + .055, s * .165 - .012, s * .165 + .012, c, .005); g.bar(s * .19 - .012, s * .19 + .012, v, v + .055, -.165, .165, c, .005)
                for i in range(5):
                    g.bar(-.16 + i * .08 - .011, -.16 + i * .08 + .011, .02, .27, s * .165 - .008, s * .165 + .008, c, .003); g.bar(s * .19 - .008, s * .19 + .008, .02, .27, -.14 + i * .07 - .011, -.14 + i * .07 + .011, c, .003)
                for t in (-1, 1):
                    g.bar(s * .185 - .020, s * .185 + .020, 0, .288, t * .160 - .020, t * .160 + .020, c, .007)
            g.bar(-.18, .18, .004, .020, -.155, .155, c, .003)
    crate(0, 0, 0, 6, "bl_czerwona"); crate(.02, .290, .01, -9, "bl_niebieska"); crate(.44, 0, .06, 24, "kas_lisc")
    for i in range(5):
        x, z = -.10 + (i % 3) * .10, -.05 + (i // 3) * .11; g.turn(x + .44, .02, z + .06, [(0, 0), (.036, 0), (.038, .01), (.038, .17), (.016, .22), (.016, .30), (0, .30)], ("kas_lisc_c", "bursztyn")[i % 2], 14)


@item
def tablica_kredowa(g):
    g.rbox(-.62, .62, -.46, .46, 0, .018, W, .004); art(g, g.front(.0185), 0, -.43, 1.14, .855, "kreda", .001)
    for s in (-1, 1):
        g.pad(s * .60 - .035, s * .60 + .035, -.50, .50, 0, .045, WL, .016); g.pad(-.635, .635, s * .465 - .035, s * .465 + .035, 0, .045, WL, .016)
    g.rbox(-.55, .55, -.535, -.505, .02, .10, WL, .008); g.tube([(.10, -.497, .07), (.18, -.497, .06)], .006, "kas_kreda", 8); g.pad(-.35, -.20, -.505, -.455, .035, .085, "tk_szary", .014)


@item
def piec(g):
    """Żeliwny piec z żarem za kratką i rurą do sufitu (3,2 m)."""
    b = "zeliwo"
    for s in (-1, 1):
        for t in (-1, 1):
            g.snake([(s * .26, .20, t * .20), (s * .31, .10, t * .24), (s * .29, .02, t * .23)], [.040, .032, .036], b, 12, 5)
    g.turn(0, .16, 0, [(0, 0), (.33, 0), (.37, .03), (.37, .08), (.34, .11), (.36, .40), (.36, .62), (.32, .74), (.35, .77), (.35, .82), (.24, .90), (.12, .94), (0, .94)], b, 40)
    for y in (.30, .60, .80):
        g.ring((0, y, 0), (0, 1, 0), .352, .016, "czarny", 40, 8)
    g.pad(-.19, .19, .36, .68, .30, .385, "czarny", .030); g.rbox(-.145, .145, .41, .63, .375, .390, "neon_zolty", .006)
    for i in range(6):
        x = -.125 + i * .05; g.bar(x - .009, x + .009, .40, .64, .388, .402, "czarny", .003)
    g.ball(.17, .52, .40, .022, .022, .022, GOLD, 12, 8); g.pad(-.26, .26, .20, .235, .22, .48, b, .014)
    g.turn(0, 1.06, 0, [(.105, 0), (.105, 2.10)], "kas_cynk", 26)
    for y in (1.10, 1.75, 2.45, 3.05):
        g.ring((0, y, 0), (0, 1, 0), .108, .012, "kas_cynk", 28, 8)
    g.turn(.24, .95, .22, [(0, 0), (.055, 0), (.060, .01), (.050, .022), (0, .024)], "ks_krem", 24, (.3, .55, 1))


@item
def klatka_fantow(g):
    """Druciana klatka na przegrane meble: 2,4 x 1,2 x 2,1 m, przód otwarty na widok, szyld u góry. Rzeczy ustawia CasinoDecor."""
    X, Z, H = 1.20, .60, 2.05
    for x in (-X, X):
        for z in (-Z, Z):
            g.tube([(x, 0, z), (x, H, z)], .020, "kas_cynk", 12)
    for y in (.05, 1.0, H):
        g.tube([(-X, y, -Z), (-X, y, Z), (X, y, Z), (X, y, -Z)], .014, "kas_cynk", 10)
    s = .15
    for (a, b) in (((-X, Z), (X, Z)), ((-X, -Z), (-X, Z)), ((X, -Z), (X, Z))):
        L = math.dist(a, b); d = V((b[0] - a[0]) / L, 0, (b[1] - a[1]) / L); n = int(L / s)
        for i in range(-int(H / s), n + 1):                      # ukośna siatka: dwie rodziny drutów
            for e in (0, 1):
                u0, v0 = i * s, 0.05; u1, v1 = u0 + H - .05, H
                if u0 < 0:
                    v0 += -u0; u0 = 0
                if u1 > L:
                    v1 -= u1 - L; u1 = L
                if v1 - v0 > .06:
                    p, q = (u0, u1) if not e else (L - u0, L - u1); g.tube([tuple(V(a[0], v0, a[1]) + d * p), tuple(V(a[0], v1, a[1]) + d * q)], .0026, "kas_cynk", 6)
    g.pad(-.60, .60, H - .10, H + .22, Z + .01, Z + .05, W, .018); art(g, g.front(Z + .051), 0, H - .08, 1.12, .28, "wlasnosc", .001)
    g.pad(.93, 1.07, .92, 1.08, Z - .01, Z + .05, GOLD, .020); g.tube([(.96, 1.08, Z + .02), (.96, 1.15, Z + .02), (1.04, 1.15, Z + .02), (1.04, 1.08, Z + .02)], .011, "kas_cynk", 10, .03)


@item
def beczka(g):
    """Drewniana beczka jako stolik: świeczka w butelce, karty, szklanka."""
    n = 16
    for i in range(n):
        a0, a1 = TAU * i / n + .012, TAU * (i + 1) / n - .012
        for k in range(6):
            y0, y1 = .02 + .82 * k / 6, .02 + .82 * (k + 1) / 6; R = lambda y: .27 + .055 * math.sin(math.pi * (y - .02) / .82); P = lambda a, y: V(R(y) * math.sin(a), y, R(y) * math.cos(a)); m = (a0 + a1) / 2; N = V(math.sin(m), 0, math.cos(m)); g.poly([P(a0, y0), P(a1, y0), P(a1, y1), P(a0, y1)], "@" + (WL if i % 3 else W), N)
    g.turn(0, .0, 0, [(0, .02), (.262, .02), (.262, .84), (0, .84)], W, 32)
    for y in (.09, .27, .60, .78):
        r = .272 + .055 * math.sin(math.pi * (y - .02) / .82); g.turn(0, y - .022, 0, [(r, 0), (r + .008, .004), (r + .008, .040), (r, .044)], "kas_cynk", 40)
    T = .84; g.turn(-.08, T, -.06, [(0, 0), (.036, 0), (.040, .01), (.040, .14), (.014, .20), (.014, .25), (0, .25)], "kas_lisc_c", 18); g.turn(-.08, T + .25, -.06, [(0, 0), (.011, 0), (.010, .10), (0, .102)], "ks_krem", 12); g.ball(-.08, T + .372, -.06, .010, .020, .010, "swiatlo", 10, 8)
    r = random.Random(3)
    for i in range(5):
        with g.at((.08 + r.uniform(-.06, .06), T + .002 + i * .0015, .07 + r.uniform(-.06, .06)), ry=r.uniform(0, 180)):
            g.rbox(-.030, .030, 0, .0012, -.044, .044, "ks_krem" if i % 2 else "bl_czerwona", .0004)
    g.turn(.13, T, -.10, [(0, 0), (.032, 0), (.034, .008), (.039, .10), (.036, .10), (.030, .012), (0, .012)], "sloik", 18); g.turn(.13, T, -.10, [(0, .013), (.029, .013), (.032, .055), (0, .055)], "bursztyn", 16)


@item
def szczur(g):
    """Szczur, przód +Z, 0,26 m bez ogona."""
    b = "kas_szczur"
    g.loft([((0, .055, -.13), (.012, 0, 0), (0, .012, 0)), ((0, .062, -.11), (.040, 0, 0), (0, .040, 0)), ((0, .070, -.05), (.056, 0, 0), (0, .056, 0)), ((0, .066, .02), (.046, 0, 0), (0, .046, 0)), ((0, .072, .07), (.036, 0, 0), (0, .036, 0)), ((0, .068, .11), (.022, 0, 0), (0, .022, 0)), ((0, .064, .135), (.008, 0, 0), (0, .008, 0))], b, 20)
    g.ball(0, .064, .138, .009, .008, .008, "bl_roz", 10, 7)
    for s in (-1, 1):
        g.ball(s * .030, .110, .055, .022, .024, .008, b, 14, 9); g.ball(s * .030, .110, .061, .015, .016, .005, "bl_roz", 12, 8); g.ball(s * .020, .084, .098, .0065, .0065, .0065, "czarny", 10, 7)
        for z in (.05, -.08):
            g.ball(s * .038, .012, z, .014, .012, .022, "bl_roz", 10, 7)
    g.snake([(0, .055, -.12), (.02, .03, -.18), (-.02, .014, -.25), (.03, .010, -.32)], [.011, .009, .007, .003], "bl_roz", 10, 6)


@item
def materac(g):
    """Stos poduch i zwinięty dywan pod ścianą."""
    for i, (c, w) in enumerate(((RED, .40), ("tk_musztarda", .37), (GREEN, .36), ("tk_granat", .33))):
        with g.at((.02 * (-1) ** i, .16 * i, .01 * i), ry=(-7, 9, -4, 12)[i]):
            g.pad(-w, w, .0, .17, -w * .8, w * .8, c, .075, .02); g.loop(-w, w, -w * .8, w * .8, .085, GOLD, .006, "y", .06)
    with g.at((.66, .13, .05), rx=0, ry=8):
        g.turn(0, 0, -.55, [(0, 0), (.125, 0), (.130, .02), (.130, 1.08), (.125, 1.10), (0, 1.10)], K.WINE, 30, (0, 0, 1))
        for z in (-.30, .30):
            g.ring((0, 0, z), (0, 0, 1), .133, .010, "sznur", 28, 8)
        g.turn(0, 0, .552, [(.105, 0), (.085, .004), (.060, 0), (.040, .004), (0, 0)], "tk_krem", 26, (0, 0, 1))


@item
def wentylator(g):
    """Wentylator sufitowy, część stała: zero przy suficie (łopaty: wentylator_lopaty, oś na y = -0,40)."""
    g.turn(0, -.05, 0, [(0, 0), (.05, 0), (.075, .02), (.080, .05), (0, .05)], GOLD, 24); g.tube([(0, -.04, 0), (0, -.30, 0)], .011, GOLD, 12); g.turn(0, -.44, 0, [(0, 0), (.055, 0), (.098, .020), (.110, .055), (.098, .105), (.050, .135), (0, .14)], GOLD, 32); K.tulip(g, 0, -.44, 0, 1.1, -1)


@item
def wentylator_lopaty(g):
    for i in range(4):
        with g.at((0, 0, 0), ry=90 * i):
            g.rbox(-.022, .022, -.008, .008, .08, .24, GOLD, .005)
            with g.at((0, 0, .47), rz=10):
                g.pad(-.068, .068, -.008, .008, -.27, .27, WL, .008)


# --- waga na meble (scripts/casino/casino_scale.gd) ------------------------------------------------------------------

@item
def waga(g):
    """Rama wagi w podłodze: 1,70 x 1,30 m, mosiężny brzeg z żarówkami, pod klapami czarna dziura."""
    X, Z = .85, .65
    g.rbox(-X + .02, X - .02, 0, .004, -Z + .02, Z - .02, "czarny", .001)
    for s in (-1, 1):
        g.pad(s * (X + .035) - .055, s * (X + .035) + .055, 0, .058, -Z - .09, Z + .09, GOLD, .022); g.pad(-X - .09, X + .09, 0, .058, s * (Z + .035) - .055, s * (Z + .035) + .055, GOLD, .022)
        for e in (-1, 1):
            g.turn(s * (X + .035), .050, e * (Z + .035), [(0, 0), (.050, 0), (.050, .010), (.030, .020), (0, .022)], GOLD, 24)
    bulbs(g, [(s * (X + .035), .060, z) for s in (-1, 1) for _, _, z in between((0, 0, -Z + .12), (0, 0, Z - .12), 6)] + [(x, .060, s * (Z + .035)) for s in (-1, 1) for x, _, _ in between((-X + .12, 0, 0), (X - .12, 0, 0), 8)], .020)


@item
def waga_klapa(g):
    """Lewa połowa platformy: zawias w x = 0, klapa sięga do x = 0,85 (prawa to ta sama, obrócona)."""
    for i in range(4):
        x0 = .004 + i * .2115; g.pad(x0, x0 + .206, -.030, .012, -.645, .645, WL if i % 2 else W, .012)
    for z in (-.48, .48):
        g.rbox(.02, .82, .010, .020, z - .040, z + .040, GOLD, .006)
        for i in range(4):
            g.turn(.11 + i * .21, .020, z, [(.014, 0), (.012, .005), (0, .007)], GOLD, 12)


@item
def waga_tarcza(g):
    """Tarcza na ścianę: plecy na z = 0, środek tarczy w zerze, szyld nad nią, pod nią czarne okienko 0,62 x 0,20 (środek y = -0,52)."""
    R = .34; g.turn(0, 0, 0, [(0, 0), (R + .06, 0), (R + .085, .020), (R + .075, .055), (R + .035, .070), (R + .020, .055), (R + .010, .040), (0, .040)], GOLD, 60, (0, 0, 1)); f = Facade(g, V(0, 0, .0415), V(0, 0, 1), 1, 0, 1, "@stal"); n = 48; u = K.ART.uv("tarcza")
    mu = [(u[0][0] + u[1][0]) / 2, (u[0][1] + u[2][1]) / 2]; su = (u[1][0] - u[0][0]) * .47, (u[0][1] - u[2][1]) * .47
    for i in range(n):
        a, b = (TAU * k / n for k in (i, i + 1)); g.poly([f.P(0, 0), f.P(R * math.cos(a), R * math.sin(a)), f.P(R * math.cos(b), R * math.sin(b))], K.A, f.n, uv2=[tuple(mu)] + [(mu[0] + su[0] * math.cos(q), mu[1] - su[1] * math.sin(q)) for q in (a, b)])
    g.pad(-.40, .40, -.66, -.385, 0, .060, W, .026); g.rbox(-.335, .335, -.625, -.415, .045, .066, "czarny", .006); g.tube([(-.34, -.63, .064), (.34, -.63, .064), (.34, -.41, .064), (-.34, -.41, .064), (-.34, -.63, .064)], .008, GOLD, 10, .012)
    g.pad(-.60, .60, .42, .72, 0, .070, W, .030); art(g, g.front(.071), 0, .435, 1.08, .27, "waga", .001)
    for s in (-1, 1):
        g.rbox(s * .30 - .020, s * .30 + .020, -.42, .46, .004, .022, GOLD, .006)


@item
def waga_wskazowka(g):
    """Wskazówka tarczy: oś w zerze, czubek w +Y."""
    g.poly([V(-.020, -.05, .006), V(.020, -.05, .006), V(.004, .255, .006), V(-.004, .255, .006)], "@bl_czerwona", V(0, 0, 1)); g.snake([(0, -.07, 0), (0, .0, 0), (0, .15, 0), (0, .255, 0)], [.016, .013, .009, .004], "bl_czerwona", 10, 5); g.turn(0, 0, -.004, [(0, 0), (.042, 0), (.040, .016), (.024, .026), (0, .028)], GOLD, 26, (0, 0, 1))


# --- elewacja ------------------------------------------------------------------------------------------------------

@item
def markiza(g):
    """Daszek nad wejściem: 5,2 m x 1,35 m, złoty brzeg i żarówki od spodu. Plecy na z = 0, zero na spodzie."""
    X, Z, H = 2.60, 1.35, .52
    n = 20; q = [(X * math.cos(math.pi * i / n), .55 + (Z - .55) * math.sin(math.pi * i / n) ** .7) for i in range(n + 1)]; ring = [(X, 0)] + q + [(-X, 0)]
    for a, b in zip(ring, ring[1:]):
        N = F.unit(V(b[1] - a[1], 0, a[0] - b[0])); N = N if N @ V(a[0] + b[0], 0, a[1] + b[1]) > 0 else -N
        g.poly([V(a[0], .10, a[1]), V(b[0], .10, b[1]), V(b[0], H - .06, b[1]), V(a[0], H - .06, a[1])], "@ks_wino", N)
    g.poly([V(x, H - .02, z) for x, z in ring], "@ks_wino_c", V(0, 1, 0)); g.poly([V(x, .06, z) for x, z in ring], "@ks_krem", V(0, -1, 0))
    for y, r in ((.07, .030), (.12, .014), (H - .05, .030), (H - .11, .012)):
        g.tube([(x, y, z) for x, z in ring], r, GOLD, 12)
    P = [V(*a, 0) for a in ring]; L = [0]
    for a, b in zip(P, P[1:]):
        L.append(L[-1] + float(np.linalg.norm(b - a)))
    for y, m in ((.20, 44), (.35, 44)):
        for i in range(m):
            t = L[-1] * (i + .5) / m; k = min(int(np.searchsorted(L, t)) - 1, len(P) - 2); u = (t - L[k]) / max(L[k + 1] - L[k], 1e-6); c = P[k] * (1 - u) + P[k + 1] * u; g.ball(c[0] * 1.008, y, c[1] * 1.012 + .004, .030, .030, .030, ("neon_zolty", "swiatlo")[(i + (y > .3)) % 2], 12, 8)
    for i in range(7):
        for j in range(3):
            x = -1.95 + i * .65; z = .28 + j * .34
            if z < .55 + (Z - .55) * max(0, 1 - (x / X) ** 2) ** .35 - .12:
                g.ball(x, .050, z, .036, .030, .036, "swiatlo", 12, 8)
    for s in (-1, 1):
        g.tube([(s * 2.1, H, 1.0), (s * 2.1, H + .95, .02)], .014, GOLD, 10); g.turn(s * 2.1, H + .95, 0, [(0, 0), (.06, 0), (.05, .02), (0, .03)], GOLD, 20, (0, 0, 1))


@item
def szyld_nazwa(g):
    """Szyld nad markizą: 4,9 x 1,02 m, plecy na z = 0, zero na dole w środku."""
    g.pad(-2.52, 2.52, 0, 1.14, 0, .16, W, .05); art(g, g.front(.161), 0, .06, 4.90, 1.02, "nazwa", .001)
    bulbs(g, between((-2.44, 1.115, .13), (2.44, 1.115, .13), 40) + between((-2.44, .025, .13), (2.44, .025, .13), 40) + between((-2.49, .10, .13), (-2.49, 1.04, .13), 8) + between((2.49, .10, .13), (2.49, 1.04, .13), 8), .030)


@item
def neon_dach(g):
    """Wielka neonowa kanapa na dach, 3,4 x 1,9 m, na stelażu. Przód +Z, zero na dole w środku."""
    for x in (-1.3, 0, 1.3):
        g.tube([(x, 0, -.10), (x, 1.75, -.10)], .022, "stal", 10); g.tube([(x, 0, -.75), (x, 1.2, -.12)], .018, "stal", 10)
    for y in (.35, 1.25):
        g.tube([(-1.55, y, -.10), (1.55, y, -.10)], .018, "stal", 10)
    S = 3.1; Q = lambda q: [(u * S, .95 + v * S) for u, v in q]
    for z, r, c in ((0, .040, "neon"),):
        line(g, Q([(-.50, -.20), (.50, -.20), (.50, .10), (.38, .14), (.32, .06), (.32, -.04), (-.32, -.04), (-.32, .06), (-.38, .14), (-.50, .10), (-.50, -.20)]), c, r, z); tube(g, Q([(-.36, .13), (-.36, .22), (-.24, .28), (0, .31), (.24, .28), (.36, .22), (.36, .13)]), c, r, z); line(g, Q([(0, -.04), (0, -.19)]), c, .030, z)
    for s in (-1, 1):
        line(g, Q([(s * .42, -.215), (s * .45, -.29)]), "neon_zolty", .034, 0); tube(g, Q([(s * .27, .05), (s * .26, .15), (s * .15, .20), (0, .215)]), "neon_zolty", .022, 0)
    q = [(0, .43), (.028, .36), (.095, .40), (.062, .335), (.10, .30)]; line(g, Q([(-.12, .325), (-.15, .43), (-.07, .38), (0, .47), (.07, .38), (.15, .43), (.12, .325), (-.12, .325)]), "neon_zolty", .032, 0)


@item
def szyld_pion(g):
    """Pionowy szyld prostopadły do ściany: litery CASINO z neonu na obu stronach. Ściana jest w x = 0, szyld wystaje w stronę +X, wysokość 3,0 m, środek w zerze."""
    x0, x1, H = .28, 1.02, 1.50; c = (x0 + x1) / 2
    g.pad(x0, x1, -H, H, -.11, .11, "ks_wino", .070); g.tube([(x0 + .04, -H + .04, .105), (x1 - .04, -H + .04, .105), (x1 - .04, H - .04, .105), (x0 + .04, H - .04, .105), (x0 + .04, -H + .04, .105)], .016, GOLD, 10, .05); g.tube([(x0 + .04, -H + .04, -.105), (x1 - .04, -H + .04, -.105), (x1 - .04, H - .04, -.105), (x0 + .04, H - .04, -.105), (x0 + .04, -H + .04, -.105)], .016, GOLD, 10, .05)
    for y in (-1.05, 1.05):
        g.tube([(0, y, 0), (x0 + .05, y, 0)], .026, GOLD, 12); g.turn(0, y, 0, [(0, 0), (.09, 0), (.08, .02), (0, .03)], GOLD, 22, (1, 0, 0))
    a, b = .15, .16
    L = {"C": [[(a, .10), (.06, b), (-.06, b), (-a, .08), (-a, -.08), (-.06, -b), (.06, -b), (a, -.10)]], "A": [[(-a, -b), (0, b), (a, -b)], [(-.09, -.04), (.09, -.04)]], "S": [[(a, .10), (.07, b), (-.08, b), (-a, .09), (-.09, .02), (.09, -.02), (a, -.09), (.08, -b), (-.07, -b), (-a, -.10)]], "I": [[(0, -b), (0, b)], [(-.06, b), (.06, b)], [(-.06, -b), (.06, -b)]], "N": [[(-a, -b), (-a, b), (a, -b), (a, b)]], "O": [[(-.06, b), (.06, b), (a, .08), (a, -.08), (.06, -b), (-.06, -b), (-a, -.08), (-a, .08), (-.06, b)]]}
    for i, ch in enumerate("CASINO"):
        y = 1.15 - i * .46
        for q in L[ch]:
            for s in (-1, 1):
                g.tube([(c + u * s, y + v, s * .145) for u, v in q], .015, ("neon_zolty", "neon")[i % 2], 10, .03)


@item
def drzewko(g):
    """Strzyżony krzak w kulki w złotej donicy, 1,7 m."""
    g.turn(0, 0, 0, [(0, 0), (.20, 0), (.22, .02), (.19, .05), (.24, .30), (.27, .33), (.27, .38), (.23, .38), (.22, .35), (0, .35)], GOLD, 34); g.turn(0, .345, 0, [(.22, 0), (.1, .015), (0, .02)], "kas_ziemia", 24); g.tube([(0, .34, 0), (0, 1.5, 0)], .020, W, 12); r = random.Random(2)
    for y, R in ((.66, .27), (1.10, .21), (1.45, .15)):
        g.ball(0, y, 0, R * .93, R * .90, R * .93, "kas_lisc_c", 26, 16)
        for i in range(int(520 * R)):                             # kępki listków
            u = r.uniform(-1, 1); a = r.uniform(0, TAU); d = V(math.sqrt(1 - u * u) * math.cos(a), u, math.sqrt(1 - u * u) * math.sin(a)); p = V(0, y, 0) + d * R * r.uniform(.90, .98); k = r.uniform(.026, .042); g.ball(*p, k, k * .8, k, ("kas_lisc", "kas_lisc", "kas_lisc_c")[i % 3], 8, 5)


@item
def gablota(g):
    pass


for _n in ("kolo", "winda", "ruletka"):
    def _g(g, n=_n):
        """Oświetlona gablota z plakatem na elewację: 1,06 x 1,52 m, zero w środku dołu."""
        g.pad(-.56, .56, 0, 1.66, 0, .11, GOLD, .040); g.rbox(-.49, .49, .07, 1.59, .09, .114, "czarny", .004); art(g, g.front(.1145), 0, .10, .97, 1.456, "plakat_" + n, .001)
        g.tube([(-.42, 1.72, .18), (.42, 1.72, .18)], .016, "swiatlo", 10); g.pad(-.48, .48, 1.72, 1.78, .02, .24, GOLD, .020)
        for s in (-1, 1):
            g.tube([(s * .40, 1.66, .05), (s * .40, 1.74, .10)], .012, GOLD, 8)
    _g.__name__ = "gablota_" + _n; item(_g)
del K.ALL["gablota"]


@item
def wycieraczka(g):
    """Czerwony dywan przed wejściem: 1,9 x 0,62 m razem z napisem (przed progiem jest tylko podjazd)."""
    g.rbox(-.95, .95, 0, .010, -.31, .31, K.WINE, .004); g.poly([V(-.62, .0112, .31), V(.62, .0112, .31), V(.62, .0112, -.31), V(-.62, .0112, -.31)], K.A, V(0, 1, 0), uv2=K.ART.uv("wycieraczka"))
