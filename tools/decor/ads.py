"""Atlas reklam i znaków (3072 x 4096): billboardy 1024 x 440 (3 kolumny, najwyżej 8 rzędów = 24), pod nimi ikony 256 x 256 (12 w rzędzie, od y = 3524).

Billboardy: sceny tools/textures/billboards.py, układy i kolejność tools/textures/billboards_layout.py. Ikony:
0 "30", 1 zakaz postoju, 3 autobus, 4-5 i 11-14 tablice kredowe, 6 i 8-10 gazety, 7 prąd, 15-20 znaki ostrzegawcze, 21 agencja reklamowa.
(2 = nazwa ulicy, bierze ją atlas street_names.webp). Wariant ikony 4-6 i 15 losuje shader. Zmiana układu = także shaders/building.gdshaderinc.

    python tools/decor/ads.py     -> assets/models/decor/decor_signs.webp
"""
import math
import os
import sys
from multiprocessing import Pool

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
sys.path.insert(0, os.path.join(ROOT, "tools/textures"))
import billboards_layout as B  # noqa: E402

W, H, ICONS_Y = 3072, 4096, 3524
K = 3                                   # nadpróbkowanie ikon
INK, PAPER, CHALK, YELLOW = "#141414", "#f4f3ee", "#23272a", "#ffc21a"


def write(d, text, font, box, color, lead=0.94):
    """Napis wpasowany w ramkę (współrzędne ikony 0-256)."""
    x0, y0, x1, y1 = [v * K for v in box]
    lines, size = text.split("\n"), 200 * K
    while True:
        f = B.font(font, size)
        a, b = f.getmetrics()
        lh = (a + b) * 0.80 * lead
        if (max(f.getlength(l) for l in lines) <= x1 - x0 and lh * len(lines) <= y1 - y0) or size < 12:
            break
        size = int(size * 0.96) - 1
    y = (y0 + y1) / 2 - lh * (len(lines) - 1) / 2
    for l in lines:
        d.text(((x0 + x1) / 2, y), l, font=f, fill=color, anchor="mm")
        y += lh


NEWS = {6: ("COUCH FALLS.\nMOVERS BLAME\nGRAVITY.", 0), 8: ("MAYOR DENIES\nBEING MAYOR", 1), 9: ("RENT GOES UP.\nSO DO\nLANDLORDS.", 2), 10: ("LOCAL MAN READS\nTERMS. WEEPS.", 3)}
BOARDS = {4: ("SOUP OF\nTHE DAY:", "WHISKEY"), 5: ("HUSBAND\nDAYCARE", "leave him here"), 11: ("TODAY'S\nSPECIAL:", "YESTERDAY'S"), 12: ("UNATTENDED\nKIDS GET", "ESPRESSO"),
          13: ("NO WI-FI.\nTALK TO\nEACH OTHER.", "or just leave"), 14: ("COFFEE.\nBECAUSE CRIME", "IS ILLEGAL")}
WARN = {15: ("spada", "FALLING\nFURNITURE"), 16: ("babcia", "SLOW KIDS\nFAST GRANDMAS"), 17: ("kaczka", "DUCK"), 18: ("", "THIS SIGN\nHAS SHARP\nEDGES"), 19: ("garb", "YOU'LL\nFEEL IT"), 20: ("", "NO SIGNS\nNEXT\n2 MILES")}


def couch(d, x, y, s, color, turn=0.0):
    """Znak kanapy (środek x, y; szerokość s)."""
    parts = [(-.5, -.10, -.34, .24), (.34, -.10, .5, .24), (-.36, -.30, .36, .06), (-.34, .04, .34, .24), (-.42, .24, -.34, .32), (.34, .24, .42, .32)]
    c, q = math.cos(turn), math.sin(turn)
    for a, b, e, f in parts:
        d.polygon([((x + (u * c - v * q) * s) * K, (y + (u * q + v * c) * s) * K) for u, v in ((a, b), (e, b), (e, f), (a, f))], fill=color)


def icon(i):
    m = Image.new("RGB", (256 * K, 256 * K), PAPER)
    d = ImageDraw.Draw(m)

    def e(x0, y0, x1, y1, **a):
        d.ellipse((x0 * K, y0 * K, x1 * K, y1 * K), **a)

    def r(x0, y0, x1, y1, rad=0, **a):
        d.rounded_rectangle((x0 * K, y0 * K, x1 * K, y1 * K), rad * K, **a)

    def p(pts, fill):
        d.polygon([(x * K, y * K) for x, y in pts], fill=fill)

    def ln(pts, fill, w):
        d.line([(x * K, y * K) for x, y in pts], fill=fill, width=int(w * K), joint="curve")
        for x, y in pts:
            e(x - w / 2, y - w / 2, x + w / 2, y + w / 2, fill=fill)
    if i == 0:
        e(4, 4, 252, 252, fill="#b51d1d")
        e(36, 36, 220, 220, fill="#f7f6f2")
        write(d, "30", "wysoki", (62, 74, 194, 190), INK)
        write(d, "(ish)", "marker", (88, 172, 168, 204), "#b51d1d")
    elif i == 1:
        e(4, 4, 252, 252, fill="#b51d1d")
        e(30, 30, 226, 226, fill="#1c4a9a")
        ln([(66, 66), (190, 190)], "#b51d1d", 26)
    elif i == 3:
        r(0, 0, 256, 256, fill="#1c4a9a")
        r(54, 40, 202, 196, 18, fill=PAPER)
        r(70, 62, 186, 122, 4, fill="#1c4a9a")
        for x in (74, 158):
            e(x, 148, x + 24, 172, fill="#1c4a9a")
            r(x, 190, x + 24, 208, 3, fill=PAPER)
        write(d, "LATE, SORRY", "wysoki", (30, 214, 226, 246), "#ffd84a")
    elif i in BOARDS:
        d.rectangle((0, 0, 256 * K, 256 * K), fill=CHALK)
        for k in range(7):                                           # starta kreda
            ln([(20 + k * 31, 40 + (k * 53) % 170), (70 + k * 27, 52 + (k * 53) % 170)], "#2b3033", 16)
        a, b = BOARDS[i]
        write(d, a, "marker", (16, 18, 240, 142), "#f2efe4")
        ln([(52, 156), (204, 152)], "#8d9399", 3)
        write(d, b, "marker", (16, 166, 240, 234), "#ffcf4a")
    elif i in NEWS:
        t, k = NEWS[i]
        write(d, "THE DAILY LIE", "etykieta", (8, 8, 248, 48), INK)
        ln([(10, 54), (246, 54)], INK, 3)
        write(d, t, "wysoki", (10, 58, 246, 162), INK)
        r(12, 170, 122, 246, fill=("#c9a27a", "#9fb4c8", "#c98a8a", "#a9b98f")[k])
        if k == 0:
            couch(d, 66, 206, 74, "#4a2a18", 0.5)
        elif k == 1:
            e(48, 178, 86, 216, fill="#33302c")
            p([(30, 246), (44, 216), (90, 216), (104, 246)], "#33302c")
        elif k == 2:
            p([(30, 212), (66, 182), (102, 212)], "#5a1a1a")
            r(40, 212, 92, 244, fill="#5a1a1a")
            p([(60, 236), (66, 218), (72, 236)], "#ffd84a")
        else:
            r(44, 178, 90, 240, 3, fill="#f7f6f2")
            for y in range(186, 236, 8):
                ln([(50, y), (84, y)], "#77746a", 2)
        for y in range(174, 246, 11):
            ln([(134, y), (244 - (y * 7) % 23, y)], "#77746a", 4)
    elif i in WARN:
        d.rectangle((0, 0, 256 * K, 256 * K), fill=YELLOW)          # romb wycina siatka znaku (środek ikony)
        p([(128, 7), (249, 128), (128, 249), (7, 128)], INK)
        p([(128, 17), (239, 128), (128, 239), (17, 128)], YELLOW)
        kind, t = WARN[i]
        if kind == "spada":
            couch(d, 128, 74, 76, INK, 0.35)
            for x in (96, 128, 160):
                ln([(x, 34 if x != 128 else 26), (x, 44 if x != 128 else 38)], INK, 4)
            e(118, 112, 138, 132, fill=INK)
            ln([(128, 134), (128, 158)], INK, 9)
            ln([(108, 126), (128, 142), (148, 126)], INK, 6)
            ln([(114, 178), (128, 158), (142, 178)], INK, 7)
            write(d, t, "wysoki", (90, 181, 166, 212), INK)
        elif kind == "babcia":
            e(112, 38, 136, 62, fill=INK)
            e(118, 28, 131, 41, fill=INK)
            p([(112, 64), (138, 64), (152, 110), (104, 110)], INK)
            ln([(114, 110), (92, 124)], INK, 7)
            ln([(140, 110), (156, 126)], INK, 7)
            ln([(136, 72), (160, 88)], INK, 6)
            for y in (60, 78, 96):
                ln([(66 + abs(78 - y) / 3, y), (94, y)], INK, 4)
            write(d, t, "wysoki", (66, 130, 190, 178), INK)
        elif kind == "kaczka":
            e(84, 88, 166, 146, fill=INK)
            e(142, 56, 182, 96, fill=INK)
            p([(178, 70), (204, 78), (178, 88)], INK)
            p([(90, 104), (66, 88), (76, 122)], INK)
            e(160, 68, 168, 76, fill=YELLOW)
            write(d, t, "wysoki", (88, 152, 168, 206), INK)
        elif kind == "garb":
            p([(54, 118), (92, 116), (112, 90), (144, 90), (164, 116), (202, 118), (202, 128), (54, 128)], INK)
            couch(d, 128, 62, 48, INK, -0.25)
            write(d, t, "wysoki", (74, 136, 182, 202), INK)
        else:
            write(d, t, "wysoki", (62, 74, 194, 182), INK)
    elif i == 7:
        p([(128, 10), (250, 234), (6, 234)], INK)
        p([(128, 36), (228, 222), (28, 222)], "#f1c21b")
        p([(140, 80), (98, 150), (124, 150), (110, 206), (164, 130), (134, 130)], INK)
    elif i == 21:
        d.rectangle((0, 0, 256 * K, 256 * K), fill="#1b1d22")
        write(d, "OOPS OUTDOOR  555-OOPS", "wysoki", (8, 112, 248, 144), "#ffc21a")
    else:
        d.rectangle((0, 0, 256 * K, 256 * K), fill="#14603a")
    return m.resize((256, 256), Image.LANCZOS)


def ad(name):
    return B.make(name).resize((1024, 440), Image.LANCZOS)


def make(path):
    im = Image.new("RGB", (W, H), "#222222")
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        for i, a in enumerate(pool.map(ad, B.ORDER)):
            im.paste(a, (i % 3 * 1024, i // 3 * 440))
    for i in range(24):
        im.paste(icon(i), (i % 12 * 256, ICONS_Y + i // 12 * 256))
    im.save(path, quality=93, method=6)


if __name__ == "__main__":
    make(os.path.join(ROOT, "assets/models/decor/decor_signs.webp"))
