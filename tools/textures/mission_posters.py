"""Plakaty w domach ze zleceń -> assets/textures/wnetrza/plansze.png (4 x 4 pola 768 x 1152, proporcje 2:3).

    xvfb-run godot --path . res://tools/preview/poster_scene.tscn -- tools/textures/plakaty      (sceny 3D; pliki s_* nie są w repozytorium)
    python tools/textures/mission_posters.py [numer ...]      (z numerami: tylko te pola, reszta z obecnego atlasu; --podglad <katalog> = same podglądy)
Każdy plakat to pełna scena z gry (poster_scenes.json) zamieniona w ilustrację tuszem (ink.py), z napisem, który może chować się za postacią.
Numery pól używa tools/buildings/dressing.py (K.poster(img=...)).
"""
import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageDraw, ImageFilter

import ink
import lekki_png
from own import own
from posters import CREAM, GREEN, H, INK, NAVY, ORANGE, PINK, RED, ROOT, TEAL, W, YEL, badge, base, frame, lines, paper, title, word

CW, CH = 768, 1152
PURPLE, MINT, SKY = (74, 34, 110), (150, 210, 186), (120, 186, 214)


def band(im, y0, y1, fill, line=None, tilt=0, w=12):
    d = ImageDraw.Draw(im); d.polygon([(0, y0 + tilt), (W, y0 - tilt), (W, y1 - tilt if y1 < H else H), (0, y1 + tilt if y1 < H else H)], fill=fill)
    if line:
        d.line([(0, y0 + tilt), (W, y0 - tilt)], fill=line, width=w)
        if y1 < H:
            d.line([(0, y1 + tilt), (W, y1 - tilt)], fill=line, width=w)


def stars(im, n, box, col=CREAM, seed=3, big=5):
    d = ImageDraw.Draw(im); r = random.Random(seed)
    for _ in range(n):
        x, y, s = r.uniform(box[0], box[2]), r.uniform(box[1], box[3]), r.uniform(1.4, big); d.ellipse([x - s, y - s, x + s, y + s], fill=col)


def masa():
    im, m = ink.scene("masa", (46, 22, 70), (255, 214, 140), sat=1.2); im = ink.beams(im, 1180, -80, 5, (255, 190, 110), 1.75, 2.75, k=.5); clean = ink.rim(im, m, (255, 170, 70), 10, -6)
    im = clean.copy(); title(im, (600, 210), "GAINS OR", "plakat", 270, CREAM, (250, 214, 150), 1120, 20, (120, 30, 40), arc=-26); title(im, (600, 500), "CASH", "plakat", 420, (255, 214, 80), (240, 120, 40), 1120, 26, (130, 26, 36)); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1370, 1600, (26, 16, 34), .96); word(im, (600, 1560), "A shot glass weighs half a pound. Do your sets.", "pismo", 84, YEL, 1080); word(im, (600, 1690), "IRON BRO GYM  *  MEMBERSHIP: $99 + YOUR KNEES", "wysoki", 74, CREAM, 1080); return paper(im, 201, .5)


def bestia():
    im, m = ink.scene("bestia", (30, 8, 40), (255, 190, 110), sky=((40, 6, 16), (90, 12, 20)), sat=1.15); clean = ink.rim(im, m, (120, 160, 255), 10, 6, .9)
    im = clean.copy(); title(im, (610, 210), "WAKE THE", "komiks", 330, YEL, (244, 120, 30), 960, 22, (120, 10, 24), rot=-5, skew=.08); title(im, (600, 470), "BEAST WITHIN", "komiks", 260, CREAM, (240, 190, 170), 1010, 18, (120, 10, 24), rot=-5, skew=.08); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1400, 1600, (20, 8, 20), .97); word(im, (600, 1570), "The beast gets up at 11.", "pismo", 128, YEL, 1060); word(im, (600, 1700), "NO SCREAMING BEFORE 11 AM", "wysoki", 84, CREAM, 1040); badge(im, 1010, 1330, 120, (176, 20, 30), (("PAIN", "plakat", .5), ("FREE", "wysoki", .46)), spikes=16, rot=10); return paper(im, 203, .5, creases=False)


def wanda():
    im, m = ink.scene("wanda", (30, 10, 70), (255, 220, 250), sky=((60, 16, 90), (160, 30, 110)), sat=1.2); im = ink.beams(im, 300, -60, 3, (255, 90, 200), 1.0, 1.9, k=.7, width=.07); im = ink.beams(im, 900, -60, 3, (80, 220, 255), 1.25, 2.15, k=.7, width=.07, seed=4); clean = im
    im = clean.copy(); title(im, (600, 190), "DJ WANDA", "neon", 250, (255, 230, 120), (255, 110, 190), 1120, 0, stroke=16, ink=(40, 10, 60), shine=.2); word(im, (600, 370), "72 years on stage", "pismo", 116, CREAM, 1000, stroke=6, ink=(40, 10, 60)); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1340, 1480, (26, 8, 44), .97); title(im, (600, 1470), "THE POLKA DOT PANTIES TOUR", "gruby", 120, YEL, ORANGE, 1110, 10, (130, 20, 90), stroke=6); word(im, (600, 1595), "+ three other songs about the same thing", "pismo", 80, CREAM, 1040); word(im, (600, 1705), "SATURDAY 8 PM   ENDS 9 PM (HIP)", "wysoki", 80, (120, 230, 240), 1040); return paper(im, 204, .5)


def rock():
    im, m = ink.scene("rock", (44, 8, 40), (255, 206, 130), sky=((90, 14, 20), (200, 60, 30)), sat=1.2); im = ink.beams(im, 600, 260, 7, (255, 130, 60), .35, 2.8, k=.55, width=.06); clean = ink.rim(im, m, (255, 150, 60), 0, 12, .8)
    im = clean.copy(); title(im, (600, 200), "RUBBLE", "wojsko", 400, CREAM, (240, 170, 110), 1130, 26, (120, 20, 26), wear=.25, arc=-30); word(im, (600, 400), "AND FRIENDS", "wojsko", 130, YEL, 1040, stroke=8, shadow=(120, 20, 26), wear=.2); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1370, 1560, (24, 10, 22), .97); title(im, (600, 1530), "FAREWELL SHOW", "plakat", 150, YEL, ORANGE, 1100, 12, (120, 20, 26), stroke=6); word(im, (600, 1650), "(the tenth)", "pedzel", 96, CREAM); word(im, (600, 1742), "Mike's garage, enter by the dumpster", "maszyna", 48, CREAM, 1040); return paper(im, 205, .9, edge=(60, 30, 40))


def ksiezyc():
    bg = base((14, 14, 50), (96, 40, 130)); d = ImageDraw.Draw(bg); bg = ink.glow(bg, 300, 1200, 700, 420, (190, 60, 170), .5); bg = ink.glow(bg, 980, 330, 420, 420, (110, 130, 240), .5); stars(bg, 260, (0, 0, W, 1500)); d = ImageDraw.Draw(bg)
    for r, c in ((470, (238, 214, 150)), (452, (250, 234, 184))):
        d.ellipse([720 - r, 700 - r, 720 + r, 700 + r], fill=c)
    for x, y, q in ((560, 560, 84), (900, 860, 120), (760, 980, 54), (980, 560, 58), (470, 860, 46), (740, 420, 36)):
        d.ellipse([x - q, y - q, x + q, y + q], fill=(214, 186, 124)); d.ellipse([x - q * .92, y - q * .84, x + q * .98, y + q], fill=(232, 208, 148))
    for i, c in enumerate(((236, 74, 74), (244, 148, 60), (250, 210, 80), (92, 190, 120), (76, 150, 214), (140, 92, 190))):
        P = [(-80 + 28 * k + 420 * (k / 14) ** 1.2, 1660 + i * 34 - 48 * k - (150 - i * 6) * (k / 14) ** 2) for k in range(15)]; d.line(P, fill=c, width=40, joint="curve")
    im, m = ink.scene("ksiezyc", (70, 36, 130), (255, 244, 220), bg=bg, sat=1.2); clean = ink.rim(im, m, (255, 250, 220), 10, -6, .9); im = clean.copy(); title(im, (600, 180), "TO THE MOON!", "gruby", 260, YEL, ORANGE, 1130, 22, (150, 30, 110), arc=-46); word(im, (600, 350), "fuel lasts to Fresno", "pismo", 104, CREAM, 1020, stroke=6); im = ink.behind(im, clean, m)
    band(im, 1500, H, CREAM, PINK, 14, 16); title(im, (600, 1615), "STAPLR", "plakat", 150, PURPLE, (130, 60, 170), 900, 8, PINK, stroke=0, ink=PINK); word(im, (600, 1735), "Rideshare for staplers. Series A, B and Chapter 11.", "maszyna", 44, INK, 1060); return paper(im, 206, .5)


def prognoza():
    im, m = ink.scene("ceo", (70, 50, 120), (255, 246, 220), sky=((104, 92, 170), (220, 206, 232)), sat=1.15); d = ImageDraw.Draw(im); P = [(60, 1180), (260, 1120), (430, 1010), (600, 860), (760, 640), (900, 470)]
    for w, c in ((54, INK), (38, GREEN)):
        d.line(P, fill=c, width=w, joint="curve"); k = 1 if w == 54 else .80; d.polygon([(960 + 100 * k, 400 - 100 * k), (960 - 120 * k, 400 - 20 * k), (960 + 20 * k, 400 + 130 * k)], fill=c)
    word(im, (560, 560), "we'll be here", "pedzel", 80, (30, 104, 60), rot=18, stroke=6, ink=CREAM);
    s, _ = ink.scene("ceo", (70, 50, 120), (255, 246, 220), sky=((104, 92, 170), (220, 206, 232)), sat=1.15); im.paste(s, (0, 0), m); word(im, (270, 745), "we are here", "pedzel", 88, RED, rot=8, stroke=7, ink=CREAM); title(im, (600, 170), "FORECAST", "plakat", 250, CREAM, (220, 200, 250), 1120, 20, PURPLE); word(im, (600, 335), "FOR Q4 (OPTIMISTIC)", "wysoki", 96, YEL, 1000, stroke=7)
    band(im, 1540, H, INK, YEL, 10); word(im, (600, 1635), "Y axis is made up. So is X.", "pismo", 112, YEL, 1060); word(im, (600, 1740), "finance dept: Chad, 23", "maszyna", 46, CREAM, 1000); return paper(im, 207, .5, creases=False)


def zguba():
    im, m = ink.scene("tyka", (14, 30, 54), (255, 226, 150), sky=((10, 22, 40), (34, 70, 86)), sat=1.1, hatch=.6); stars(im, 70, (0, 0, W, 560), (190, 210, 220), 5, 3); s, _ = ink.scene("tyka", (14, 30, 54), (255, 226, 150), sky=((10, 22, 40), (34, 70, 86)), sat=1.1, hatch=.6); im = ink.beams(im, 1010, 330, 1, (255, 220, 140), 1.75, 2.5, k=.55, width=.34); im.paste(s, (0, 0), m); clean = im
    im = clean.copy(); title(im, (600, 200), "CRATE", "szablon", 340, (240, 90, 60), (190, 30, 34), 1100, 18, (50, 8, 20), wear=.25); title(im, (600, 440), "MISSING", "szablon", 290, CREAM, (230, 206, 160), 1100, 18, (70, 50, 44), wear=.25); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1220, 1400, (12, 18, 30), .97); word(im, (600, 1390), "It ticks. The other one leaks.", "maszyna", 68, CREAM, 1040); word(im, (600, 1500), "DO NOT OPEN. DO NOT SHAKE. IT HATES THAT.", "wysoki", 82, (244, 100, 70), 1080); word(im, (600, 1625), "Honest finder: run", "pismo", 116, YEL, 1000); word(im, (600, 1740), "PIER 13, ask for nobody", "maszyna", 52, CREAM, 980); return paper(im, 209, 1.0, edge=(150, 140, 120))


def szczeka():
    im, m = ink.scene("szczeka", (20, 20, 56), (255, 230, 150), sky=((18, 22, 48), (30, 50, 80)), sat=1.15); clean = ink.rim(im, m, (110, 150, 230), 0, 12, .8)
    im = clean.copy(); title(im, (600, 180), "NOT A DOG", "plakat", 270, CREAM, YEL, 1130, 22, (150, 70, 20), arc=-24); word(im, (600, 360), "it's the ventilation", "pismo", 136, YEL, 1000, stroke=8); im = ink.behind(im, clean, m)
    for x, y, s, q, z in ((250, 610, "WOOF", 14, 170), (880, 560, "woof?", -10, 130)):
        title(im, (x, y), s, "komiks", z, CREAM, (250, 220, 150), None, 8, RED, stroke=7, rot=q)
    band(im, 1450, H, INK, RED, 14); word(im, (600, 1550), "WE DON'T ASK. WE CARRY.", "wysoki", 150, YEL, 1080); word(im, (600, 1690), "Amalgamated Union of I Know Nothing", "maszyna", 52, CREAM, 1060); return paper(im, 210, .5)


def naprzod():
    red, cream, dark = (200, 36, 30), (244, 226, 184), (36, 24, 30); bg = Image.new("RGB", (W, H), cream); d = ImageDraw.Draw(bg)
    for i in range(16):
        a = -math.pi * (i + .5) / 16; q = math.pi / 64; d.polygon([(300, 1250), (300 + 2400 * math.cos(a - q), 1250 + 2400 * math.sin(a - q)), (300 + 2400 * math.cos(a + q), 1250 + 2400 * math.sin(a + q))], fill=red)
    cx, cy, R = 860, 560, 280
    for i in range(16):
        t = math.tau * i / 16; d.polygon([(cx + math.cos(t + q) * R * k, cy + math.sin(t + q) * R * k) for q, k in ((-.12, .92), (-.075, 1.17), (.075, 1.17), (.12, .92))], fill=dark)
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=dark); d.ellipse([cx - 210, cy - 210, cx + 210, cy + 210], fill=red); d.ellipse([cx - 120, cy - 120, cx + 120, cy + 120], fill=cream)
    for x, w, h in ((40, 60, 520), (150, 54, 640), (270, 66, 440)):                 # kominy i dym
        d.polygon([(x, 1300), (x + w, 1300), (x + w * .82, 1300 - h), (x + w * .18, 1300 - h)], fill=dark); d.rectangle([x + w * .10, 1300 - h + 30, x + w * .90, 1300 - h + 60], fill=red)
        for k in range(6):
            r = 26 + k * 13; d.ellipse([x + w / 2 + k * 34 - r, 1270 - h - k * 40 - r, x + w / 2 + k * 34 + r, 1270 - h - k * 40 + r], fill=dark if k % 2 else (70, 50, 52))
    d.rectangle([0, 1240, 470, 1400], fill=dark)
    im, m = ink.scene("naprzod", bg=bg, duo=((44, 24, 32), (250, 230, 186)), levels=4, ink=dark, hatch=.7, gain=1.15); im = ink.rim(im, m, red, 14, 4, .95)
    band(im, 1330, H, red, cream, 70, 18); title(im, (600, 1480), "FORWARD!", "plakat", 290, cream, None, 1110, 20, dark, rot=6.6, stroke=6, ink=dark); word(im, (600, 1650), "then left, to the cafeteria", "pismo", 104, YEL, 1060, rot=3); word(im, (600, 1750), "PROGRESS COG WORKS  1952 - 1989", "szablon", 54, cream, 1080); return paper(im, 211, 1.0)


def palce():
    im, m = ink.scene("tokarka", (60, 40, 70), (255, 240, 190), sat=1.15); clean = im; im = clean.copy(); d = ImageDraw.Draw(im)
    for i in range(-2, 16):
        d.polygon([(i * 160, 0), (i * 160 + 80, 0), (i * 160 - 30, 110), (i * 160 - 110, 110)], fill=INK)
    d.rectangle([0, 110, W, 124], fill=INK); title(im, (600, 255), "COUNT YOUR FINGERS", "plakat", 190, (250, 80, 50), (190, 26, 34), 1130, 14, INK, stroke=8, ink=CREAM); word(im, (600, 400), "AFTER EVERY SHIFT", "wysoki", 150, INK, 1060, stroke=8, ink=CREAM); im = ink.behind(im, clean, m)
    band(im, 1450, H, INK, YEL, 0, 16); title(im, (600, 1580), "should be: 10", "pedzel", 190, YEL, ORANGE, 1000, 8, (110, 40, 20), stroke=0, ink=INK); word(im, (600, 1720), "report 9 to your manager. 11 too", "maszyna", 50, CREAM, 1060); badge(im, 190, 640, 130, RED, (("OSHA", "plakat", .55), ("finger dept.", "pismo", .34)), rot=8); return paper(im, 212, .9, creases=False)


def rybak():
    bg = base((44, 104, 160), (250, 196, 130)); bg = ink.glow(bg, 880, 900, 520, 380, (255, 210, 130), .8); d = ImageDraw.Draw(bg); d.ellipse([740, 640, 1060, 960], fill=(255, 236, 176)); r = random.Random(4)
    for x, y, k in ((190, 620, 1.2), (980, 470, .9), (420, 800, .7)):
        for a, b, q in ((-90, 0, 50), (-30, -34, 66), (46, -14, 58), (104, 8, 40)):
            d.ellipse([x + (a - q) * k, y + (b - q) * k, x + (a + q) * k, y + (b + q * .8) * k], fill=(255, 238, 214))
    for j, c in enumerate(((36, 92, 136), (28, 78, 122), (22, 64, 106))):
        P = [(x, 960 + j * 110 + 34 * math.sin(x / 95 + j * 2) + 14 * math.sin(x / 37 + j)) for x in range(0, W + 20, 20)]; d.polygon([(0, H)] + P + [(W, H)], fill=c); d.line(P, fill=(210, 236, 240), width=9, joint="curve")
    im, m = ink.scene("pingwin", (30, 50, 100), (255, 232, 190), bg=bg, sat=1.15); clean = ink.rim(im, m, (255, 214, 140), 10, -6); im = clean; d = ImageDraw.Draw(im)
    for j, (c, y) in enumerate((((18, 54, 94), 1330), ((14, 44, 80), 1400))):
        P = [(x, y + 40 * math.sin(x / 88 + j * 2.2) + 14 * math.sin(x / 31)) for x in range(0, W + 20, 20)]; d.polygon([(0, H)] + P + [(W, H)], fill=c); d.line(P, fill=(230, 246, 246), width=12, joint="curve")
        for _ in range(26):
            x = r.uniform(0, W); s = r.uniform(4, 15); q = y - 20 - r.uniform(0, 70); d.ellipse([x - s, q - s, x + s, q + s], fill=(236, 248, 248))
    title(im, (600, 190), "FRESH FISH", "gruby", 290, CREAM, (150, 214, 236), 1130, 22, NAVY, arc=-40); word(im, (600, 380), "recommended by Roman, dept. manager", "pismo", 92, YEL, 1080, stroke=7, ink=NAVY)
    word(im, (600, 1580), "0°F AND NOT A DEGREE MORE", "wysoki", 126, CREAM, 1080); word(im, (600, 1700), "Roman sniffs each one. Roman keeps some.", "pismo", 82, YEL, 1080); return paper(im, 213, .5)


def zwierzaki():
    im, m = ink.scene("zwierzaki", (30, 60, 80), (255, 240, 190), sat=1.12); im = ink.beams(im, -60, 60, 3, (255, 230, 160), .35, 1.05, k=.55, width=.10); clean = im
    im = clean.copy(); title(im, (600, 200), "ADOPT", "gruby", 400, CREAM, (250, 200, 110), 1100, 26, (190, 70, 40), arc=-36); word(im, (600, 430), "before they adopt you", "pismo", 136, CREAM, 1040, stroke=9, ink=(20, 70, 66)); im = ink.behind(im, clean, m)
    band(im, 1510, H, (24, 74, 70), ORANGE, 0, 16); word(im, (600, 1610), "HAMSTER  *  FISH  *  DOG (STEPPED OUT)", "wysoki", 92, YEL, 1080); word(im, (600, 1720), "Paws & Claws, a store with attitude", "pismo", 84, CREAM, 1060); return paper(im, 215, .5)


def papuga():
    im, m = ink.scene("papuga", (70, 26, 70), (255, 230, 150), sat=1.15); clean = im; im = clean.copy(); title(im, (600, 165), "HENRY THE PARROT", "plakat", 210, CREAM, YEL, 1130, 16, (150, 40, 30)); word(im, (600, 320), "personal trainer", "pismo", 134, INK, 1040); im = ink.behind(im, clean, m); d = ImageDraw.Draw(im)
    d.polygon([(700, 730), (560, 860), (850, 770)], fill=INK); d.ellipse([610, 420, 1170, 800], fill=INK); d.ellipse([622, 432, 1158, 788], fill=CREAM); d.polygon([(712, 740), (590, 838), (838, 768)], fill=CREAM)
    title(im, (890, 545), "LIFT WITH", "komiks", 130, INK, None, 470, 0, stroke=0); title(im, (890, 670), "YOUR LEGS!", "komiks", 150, (240, 70, 50), (190, 26, 34), 490, 6, INK, stroke=0)
    band(im, 1510, H, INK, RED, 12, 16); word(im, (600, 1615), "KNOWS 40 WORDS, 38 ARE SLURS", "wysoki", 116, YEL, 1080); word(im, (600, 1725), "free trial: at the cage", "maszyna", 52, CREAM, 1000); return paper(im, 216, .5, creases=False)


def aniol():
    bg = base((96, 84, 170), (252, 206, 176)); bg = ink.glow(bg, 560, 620, 520, 520, (255, 226, 150), .75); bg = ink.beams(bg, 560, 620, 22, (255, 236, 180), 0, math.tau, k=.6, width=.05); d = ImageDraw.Draw(bg)
    for x, y, k, c in ((130, 760, 1.6, (246, 214, 214)), (1080, 640, 1.5, (246, 214, 214)), (90, 1180, 2.0, (252, 230, 224)), (1120, 1120, 1.9, (252, 230, 224))):
        for u, v, q in ((-90, 14, 54), (-20, -22, 78), (70, 6, 62), (130, 30, 40), (10, 34, 66)):
            d.ellipse([x + (u - q) * k, y + (v - q * .75) * k, x + (u + q) * k, y + (v + q * .75) * k], fill=c)
    im, m = ink.scene("aniol", (96, 78, 160), (255, 244, 224), bg=bg, sat=1.05, hatch=.4, gain=.88); clean = ink.rim(im, m, (255, 220, 140), 0, 10, .7); im = clean.copy(); title(im, (600, 190), "Peace guaranteed", "pismo", 230, CREAM, (255, 226, 160), 1110, 12, PURPLE, stroke=9, ink=PURPLE); word(im, (600, 365), "or the client returned", "pismo", 126, (255, 230, 170), 1000, stroke=7, ink=PURPLE); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1390, 1570, PURPLE, .98); title(im, (600, 1560), "LAST STOP", "kino", 200, (255, 236, 180), (222, 170, 80), 1060, 6, (60, 20, 90), stroke=0, ink=PURPLE); word(im, (600, 1720), "Funeral home since 1931. Nobody came back to complain.", "maszyna", 44, (240, 216, 160), 1080); frame(im, 30, 7, (232, 190, 104)); return paper(im, 218, .4, creases=False)


def seans():
    im, m = ink.scene("duch", (30, 16, 74), (206, 255, 220), sky=((24, 14, 50), (60, 40, 96)), sat=1.1); im = ink.glow(im, 610, 1010, 420, 340, (90, 255, 170), .45); clean = im
    im = clean.copy(); title(im, (600, 160), "AN EVENING", "kino", 210, (255, 236, 170), (220, 160, 80), 1100, 10, (70, 20, 70), stroke=7); title(im, (600, 340), "WITH A GHOST", "kino", 200, (190, 255, 214), (90, 200, 150), 1100, 10, (20, 60, 70), stroke=7); im = ink.behind(im, clean, m)
    im = ink.fade(im, 1330, 1510, (18, 10, 36), .97); word(im, (600, 1475), "hosted by Miss Doris", "pismo", 130, CREAM, 1040); word(im, (600, 1610), "THURSDAYS, MIDNIGHT, COMMUNITY CENTER", "wysoki", 88, (150, 235, 185), 1080); word(im, (600, 1715), "Bring your own chair. Ours leave by themselves.", "maszyna", 46, CREAM, 1060); badge(im, 170, 600, 116, RED, (("1-900", "plakat", .40), ("BOO-HOO", "plakat", .40)), rot=10); return paper(im, 219, .9, edge=(110, 90, 120))


def zlom():
    bg = base((120, 60, 90), (255, 176, 84)); bg = ink.glow(bg, 640, 1180, 640, 460, (255, 200, 90), .7); d = ImageDraw.Draw(bg); d.ellipse([380, 900, 900, 1420], fill=(255, 224, 140))
    for x, y, k in ((160, 560, 1.4), (1040, 700, 1.2), (980, 430, .8)):
        for u, v, q in ((-90, 14, 54), (-20, -10, 70), (70, 6, 58), (130, 22, 40)):
            d.ellipse([x + (u - q * 1.4) * k, y + (v - q * .5) * k, x + (u + q * 1.4) * k, y + (v + q * .5) * k], fill=(236, 130, 90))
    im, m = ink.scene("zlom", (70, 26, 70), (255, 226, 160), bg=bg, sat=1.12); clean = ink.rim(im, m, (255, 206, 110), -10, -6); im = clean.copy(); title(im, (600, 190), "WE BUY SCRAP", "szablon", 290, CREAM, (250, 200, 120), 1130, 20, (110, 34, 44), wear=.22); word(im, (600, 365), "we take anything that can't run", "pismo", 100, YEL, 1080, stroke=7); im = ink.behind(im, clean, m); d = ImageDraw.Draw(im)
    im = ink.fade(im, 1420, 1570, (36, 18, 32), .97); title(im, (600, 1545), "GRIEF IS NOT A METAL", "wysoki", 170, YEL, ORANGE, 1080, 8, (120, 40, 20), stroke=0, ink=INK); word(im, (600, 1645), "so we don't buy it", "pismo", 92, CREAM); word(im, (600, 1725), "SCRAP KING, past the tracks, left at the barking", "maszyna", 46, CREAM, 940); return paper(im, 222, 1.2, metal=True)


LIST = [masa, bestia, wanda, rock, ksiezyc, prognoza, zguba, szczeka, naprzod, palce, rybak, zwierzaki, papuga, aniol, seans, zlom]

def one(i):
    return (own(f"plansze_{i}", (CW, CH)) or LIST[i]().resize((CW, CH), Image.LANCZOS)).convert("RGB")


def main():
    a = sys.argv[1:]; look = a[a.index("--podglad") + 1] if "--podglad" in a else None; nr = [int(x) for x in a if x.isdigit()] or list(range(16))
    with ProcessPoolExecutor(4) as ex:
        done = list(ex.map(one, nr))
    if look:
        for i, im in zip(nr, done):
            im.save(f"{look}/plansza_{i}.png")
        return
    old = ROOT / "assets/textures/wnetrza/plansze.png"
    out = Image.open(old).convert("RGB") if len(nr) < 16 else Image.new("RGB", (4 * CW, 4 * CH))
    for i, im in zip(nr, done):
        out.paste(im, (i % 4 * CW, i // 4 * CH))
    lekki_png.save(out, ROOT / "assets/textures/wnetrza/plansze.png")


if __name__ == "__main__":
    main()
