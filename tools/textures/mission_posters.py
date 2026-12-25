"""Plakaty w domach ze zleceń -> assets/textures/wnetrza/plansze.png (4 x 4 pola 768 x 1152, proporcje 2:3).

    python tools/textures/mission_posters.py [numer ...]      (z numerami: tylko podgląd do katalogu z --podglad <katalog>)
Technika jak w posters.py: scenki z modeli gry (tools/preview/poster_art.gd -> plakaty/*.png), kontur, raster, napisy, zużyty papier.
Numery pól używa tools/buildings/dressing.py (K.poster(img=...)).
"""
import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageDraw

from own import own
from posters import CREAM, GREEN, H, INK, NAVY, ORANGE, PINK, RED, ROOT, TEAL, W, YEL, art, badge, base, dots, frame, lines, paper, put, rays, word

CW, CH = 768, 1152
PURPLE, MINT, SKY = (74, 34, 110), (150, 210, 186), (120, 186, 214)


def foot(im, y, fill, rows, line=None):
    d = ImageDraw.Draw(im); d.rectangle([0, y, W, H], fill=fill)
    if line:
        d.rectangle([0, y, W, y + 14], fill=line)
    for (s, f, z, c), q in zip(rows, range(len(rows))):
        word(im, (600, y + (H - y) * (q + .62) / (len(rows) + .24)), s, f, z, c, 1070)


def disc(im, box, fill, dot=None, y=None, step=26):
    """Koło z rastrem przyciętym do koła."""
    lay = im.copy(); ImageDraw.Draw(lay).ellipse(box, fill=fill)
    if dot:
        dots(lay, (box[0], y or box[1] + (box[3] - box[1]) * .55, box[2], box[3]), dot, step)
    m = Image.new("L", im.size, 0); ImageDraw.Draw(m).ellipse(box, fill=255); im.paste(lay, (0, 0), m)


def shadow(im, x, y, rx, ry, col):
    ImageDraw.Draw(im).ellipse([x - rx, y - ry, x + rx, y + ry], fill=col)


def masa():
    im = base((236, 176, 60)); rays(im, 600, 960, 26, (226, 142, 44)); d = ImageDraw.Draw(im); disc(im, [170, 470, 1030, 1330], RED, (164, 38, 34)); d.rectangle([0, 1330, W, H], fill=INK); shadow(im, 600, 1392, 460, 44, (12, 12, 20))
    a = art("masa", width=1120); put(im, a, 600, 1410 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 170), "GAINS OR", "plakat", 190, INK, 1080, shadow=CREAM, off=(7, 8)); word(im, (600, 350), "CASH", "plakat", 260, RED, 1080, shadow=INK, off=(9, 10))
    word(im, (600, 1540), "A shot glass weighs half a pound. Do your sets.", "pismo", 84, YEL, 1080); word(im, (600, 1672), "IRON BRO GYM  *  MEMBERSHIP: $99 + YOUR KNEES", "wysoki", 62, CREAM, 1080); frame(im, 28, 9, INK)
    return paper(im, 201)


def bestia():
    im = base((34, 30, 44), (90, 26, 34)); rays(im, 600, 900, 30, (150, 36, 36), alpha=170); d = ImageDraw.Draw(im); d.polygon([(0, 1260), (W, 1180), (W, H), (0, H)], fill=(24, 20, 30)); shadow(im, 600, 1330, 480, 46, (10, 8, 14))
    a = art("bestia", width=1080); put(im, a, 600, 1350 - a.height / 2, halo=YEL, w=10)
    word(im, (600, 190), "WAKE THE", "komiks", 300, YEL, 1000, rot=-4, stroke=10, shadow=RED, off=(14, 15)); word(im, (600, 420), "BEAST WITHIN", "komiks", 170, CREAM, 1060, rot=-4, stroke=8, shadow=RED, off=(10, 11))
    word(im, (600, 1500), "The beast gets up at 11.", "pismo", 130, YEL, 1060); word(im, (600, 1650), "NO SCREAMING BEFORE 11 AM", "wysoki", 84, CREAM, 1040); badge(im, 1000, 640, 128, RED, (("PAIN", "plakat", .5), ("FREE", "wysoki", .46)), spikes=16, rot=10)
    return paper(im, 202)


def wanda():
    im = base((44, 18, 74), (206, 44, 124)); rays(im, 600, 760, 28, (120, 40, 150), alpha=170); d = ImageDraw.Draw(im)
    for i, c in enumerate((YEL, ORANGE, PINK, PURPLE)):
        r = 440 - i * 40; d.ellipse([600 - r, 860 - r, 600 + r, 860 + r], fill=c)
    d.rectangle([0, 1290, W, H], fill=(28, 10, 48)); a = art("wanda", width=1080); put(im, a, 600, 1320 - a.height / 2, halo=CREAM, w=10); r = random.Random(4)
    for i in range(46):
        x, y, s = r.uniform(50, W - 50), r.uniform(430, 1180), r.uniform(6, 20); d.ellipse([x - s, y - s, x + s, y + s], fill=(YEL, PINK, (90, 214, 224), CREAM)[i % 4])
    word(im, (600, 160), "DJ WANDA", "neon", 210, YEL, 1080, shadow=PINK, off=(6, 7)); word(im, (600, 330), "72 years on stage", "pismo", 112, CREAM, 1000); word(im, (600, 1430), "THE POLKA DOT PANTIES TOUR", "gruby", 120, YEL, 1090, stroke=6, ink=PURPLE, shadow=PINK); word(im, (600, 1570), "+ three other songs about the same thing", "pismo", 82, CREAM, 1000); word(im, (600, 1690), "SATURDAY 8 PM   ENDS 9 PM (HIP)", "wysoki", 76, (90, 214, 224), 1080)
    return paper(im, 203)


def rock():
    im = base((214, 70, 40)); rays(im, 600, 900, 20, (190, 48, 36)); d = ImageDraw.Draw(im); d.polygon([(700, 380), (1010, 380), (820, 760), (1060, 760), (560, 1420), (720, 900), (500, 900)], fill=YEL); d.rectangle([0, 1380, W, H], fill=INK); dots(im, (0, 1100, W, 1380), (150, 34, 30), 30)
    a = art("rock", width=1120); put(im, a, 590, 1420 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 200), "RUBBLE", "wojsko", 330, INK, 1080, shadow=CREAM, off=(9, 10), wear=.35); word(im, (600, 385), "AND FRIENDS", "wojsko", 122, CREAM, 1040, shadow=INK, wear=.3)
    word(im, (600, 1510), "FAREWELL SHOW", "plakat", 128, YEL, 1080, shadow=RED); word(im, (600, 1630), "(the tenth)", "pedzel", 100, CREAM); word(im, (600, 1738), "Mike's garage, enter by the dumpster", "maszyna", 48, CREAM, 1040)
    return paper(im, 204)


def ksiezyc():
    im = base((16, 18, 52), (74, 40, 120)); d = ImageDraw.Draw(im); r = random.Random(7)
    for i in range(150):
        x, y, s = r.uniform(0, W), r.uniform(0, 1300), r.uniform(1.5, 5); d.ellipse([x - s, y - s, x + s, y + s], fill=CREAM)
    d.ellipse([610, 420, 1130, 940], fill=(246, 228, 170))
    for x, y, q in ((760, 560, 60), (960, 700, 82), (820, 800, 40), (1010, 540, 34)):
        d.ellipse([x - q, y - q, x + q, y + q], fill=(226, 200, 138))
    for i, c in enumerate(((236, 74, 74), (244, 148, 60), (250, 210, 80), (92, 190, 120), (76, 150, 214), (140, 92, 190))):
        d.line([(-40, 1500 + i * 30), (260, 1330 + i * 26), (520, 1130 + i * 20)], fill=c, width=34, joint="curve")
    a = art("jednorozec", height=800, sat=1.2); put(im, a, 640, 960, halo=CREAM, w=10)
    word(im, (600, 170), "TO THE MOON!", "gruby", 210, YEL, 1090, stroke=8, ink=PURPLE, shadow=PINK, off=(11, 12)); word(im, (600, 330), "fuel lasts to Fresno", "pismo", 96, CREAM, 1020)
    foot(im, 1480, CREAM, (("STAPLR", "plakat", 130, PURPLE), ("Uber for staplers. Series A, B and Chapter 11.", "maszyna", 44, INK)), PINK)
    return paper(im, 206)


def prognoza():
    im = base((244, 238, 224)); d = ImageDraw.Draw(im); d.rectangle([0, 0, W, 330], fill=PURPLE)
    for i in range(9):
        d.line([(100, 470 + i * 92), (1100, 470 + i * 92)], fill=(222, 212, 194), width=4)
    for i in range(11):
        d.line([(100 + i * 100, 440), (100 + i * 100, 1210)], fill=(230, 221, 204), width=3)
    p = [(100, 1160), (260, 1150), (420, 1120), (540, 1070), (640, 960), (740, 760), (850, 560), (960, 420)]; d.polygon(p + [(960, 1210), (100, 1210)], fill=(196, 226, 204)); d.line(p, fill=INK, width=30, joint="curve"); d.line(p, fill=GREEN, width=18, joint="curve"); d.polygon([(900, 452), (1040, 330), (1016, 516)], fill=INK); d.polygon([(914, 446), (1024, 352), (1004, 496)], fill=GREEN); d.line([(100, 440), (100, 1214), (1110, 1214)], fill=INK, width=12)
    d.ellipse([392, 1092, 448, 1148], fill=RED, outline=INK, width=6); word(im, (290, 1010), "we are here", "pedzel", 74, RED, rot=6); word(im, (640, 520), "we'll be here", "pedzel", 74, GREEN, rot=-8)
    a = art("ceo", height=720); put(im, a, 790, 1530 - a.height / 2, halo=CREAM, w=10); word(im, (600, 130), "FORECAST", "plakat", 190, CREAM, 1060, shadow=INK); word(im, (600, 262), "FOR Q4 (OPTIMISTIC)", "wysoki", 78, YEL, 1000)
    d.rectangle([0, 1530, W, H], fill=INK); word(im, (600, 1625), "Y axis is made up. So is X.", "pismo", 104, YEL, 1060); word(im, (600, 1735), "finance dept: Chad, 23", "maszyna", 46, CREAM, 1000)
    return paper(im, 207)


def zguba():
    im = base((236, 220, 180)); d = ImageDraw.Draw(im); d.rectangle([60, 60, W - 60, H - 60], outline=INK, width=12); d.rectangle([84, 84, W - 84, H - 84], outline=INK, width=4); word(im, (600, 220), "CRATE", "plakat", 210, RED, 1000, wear=.3); word(im, (600, 380), "MISSING", "plakat", 190, INK, 1000, wear=.3)
    d.rectangle([140, 490, 1060, 1200], fill=(96, 130, 138)); dots(im, (140, 860, 1060, 1200), (70, 98, 108), 26); a = art("tyka", width=880); shadow(im, 600, 1130, 420, 40, (52, 74, 84)); put(im, a, 600, 1150 - a.height / 2, halo=CREAM, w=8); d.rectangle([140, 490, 1060, 1200], outline=INK, width=9)
    word(im, (600, 1290), "It ticks. The other one leaks.", "maszyna", 64, INK, 980); word(im, (600, 1400), "DO NOT OPEN. DO NOT SHAKE. IT HATES THAT.", "wysoki", 76, RED, 980); word(im, (600, 1540), "Honest finder: run", "pismo", 100, NAVY, 1000); word(im, (600, 1665), "PIER 13, ask for nobody", "maszyna", 54, INK, 980)
    return paper(im, 209)


def szczeka():
    im = base((40, 96, 104), (22, 58, 74)); rays(im, 600, 880, 22, (54, 116, 122)); d = ImageDraw.Draw(im); disc(im, [190, 520, 1010, 1340], YEL, ORANGE); a = art("szczeka", width=820); shadow(im, 600, 1240, 380, 44, (150, 84, 30)); put(im, a, 600, 1260 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 175), "NOT A DOG", "plakat", 176, CREAM, 1080, shadow=INK, off=(9, 10)); word(im, (600, 345), "it's the ventilation", "pismo", 130, YEL, 1000)
    for x, y, s, q in ((250, 560, "WOOF", -14), (960, 610, "woof?", 12)):
        word(im, (x, y), s, "komiks", 120, CREAM, rot=q, stroke=9)
    foot(im, 1400, INK, (("WE DON'T ASK.", "wysoki", 128, CREAM), ("WE CARRY.", "wysoki", 128, YEL), ("Amalgamated Union of I Know Nothing", "maszyna", 44, CREAM)), RED)
    return paper(im, 210)


def naprzod():
    im = base((238, 214, 160)); rays(im, 420, 1180, 26, (196, 44, 36)); d = ImageDraw.Draw(im); cx, cy, R = 820, 640, 250
    for i in range(14):
        t = math.tau * i / 14; d.polygon([(cx + math.cos(t + q) * R * k, cy + math.sin(t + q) * R * k) for q, k in ((-.13, .92), (-.08, 1.18), (.08, 1.18), (.13, .92))], fill=INK)
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=INK); d.ellipse([cx - 90, cy - 90, cx + 90, cy + 90], fill=(238, 214, 160)); a = art("naprzod", height=1000, duo=((40, 26, 34), (250, 226, 176)), levels=4); put(im, a, 500, 1400 - a.height / 2, halo=CREAM, w=10)
    d.polygon([(0, 1330), (W, 1250), (W, H), (0, H)], fill=(176, 34, 32)); word(im, (600, 1440), "FORWARD!", "plakat", 230, CREAM, 1080, rot=2.6, shadow=INK, off=(10, 11)); word(im, (600, 1612), "then left, to the cafeteria", "pismo", 98, YEL, 1060); word(im, (600, 1732), "PROGRESS COG WORKS  1952 - 1989", "szablon", 52, CREAM, 1080)
    return paper(im, 211)


def palce():
    im = base(YEL); d = ImageDraw.Draw(im)
    for i in range(-2, 16):
        d.polygon([(i * 160, 0), (i * 160 + 80, 0), (i * 160 - 60, 130), (i * 160 - 140, 130)], fill=INK)
    d.rectangle([0, 130, W, 146], fill=INK); d.ellipse([150, 560, 1050, 1300], fill=(252, 224, 130)); a = art("tokarka", width=1010); shadow(im, 600, 1270, 440, 40, (206, 146, 30)); put(im, a, 600, 1290 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 290), "COUNT YOUR FINGERS", "plakat", 184, INK, 1080, shadow=CREAM); word(im, (600, 450), "AFTER EVERY SHIFT", "wysoki", 128, RED, 1060)
    foot(im, 1360, INK, (("should be: 10", "pedzel", 140, YEL), ("report 9 to your manager. 11 too", "maszyna", 44, CREAM)), RED); badge(im, 1010, 640, 120, RED, (("OSHA", "plakat", .55), ("finger dept.", "pismo", .34)), rot=8)
    return paper(im, 212)


def rybak():
    im = base((176, 218, 230), (82, 150, 184)); rays(im, 600, 900, 24, (196, 230, 238)); d = ImageDraw.Draw(im)
    for q, c in ((1130, (240, 248, 250)), (1200, (206, 230, 238))):
        d.polygon([(0, q + 60)] + [(x, q + 34 * math.sin(x / 110 + q)) for x in range(0, W + 20, 20)] + [(W, H), (0, H)], fill=c)
    a = art("pingwin", width=960); shadow(im, 600, 1290, 400, 40, (150, 190, 208)); put(im, a, 600, 1310 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 180), "FRESH FISH", "gruby", 196, NAVY, 1090, shadow=CREAM, off=(8, 9)); word(im, (600, 345), "recommended by Roman, dept. manager", "pismo", 92, RED, 1060)
    foot(im, 1430, NAVY, (("0°F AND NOT A DEGREE MORE", "wysoki", 118, CREAM), ("Roman sniffs each one. Roman keeps some.", "pismo", 74, YEL)), RED)
    return paper(im, 213)


def zwierzaki():
    im = base((112, 190, 140), (60, 140, 110)); rays(im, 600, 900, 24, (130, 206, 154)); d = ImageDraw.Draw(im); disc(im, [120, 480, 1080, 1360], CREAM, (226, 214, 180)); a = art("zwierzaki", width=1040); shadow(im, 600, 1220, 450, 40, (206, 190, 150)); put(im, a, 600, 1240 - a.height / 2, halo=CREAM, w=8)
    word(im, (600, 180), "ADOPT", "gruby", 250, CREAM, 1080, stroke=9, shadow=ORANGE, off=(12, 13)); word(im, (600, 380), "before they adopt you", "pismo", 130, (24, 74, 60), 1000)
    foot(im, 1420, (24, 74, 60), (("HAMSTER  *  FISH  *  DOG (STEPPED OUT)", "wysoki", 88, YEL), ("Paws & Claws, a store with attitude", "pismo", 84, CREAM)), ORANGE)
    return paper(im, 215)


def papuga():
    im = base((248, 206, 84), (240, 142, 66)); rays(im, 600, 880, 26, (250, 222, 124)); d = ImageDraw.Draw(im); a = art("papuga", height=960); shadow(im, 480, 1395, 270, 36, (200, 100, 44)); put(im, a, 470, 1410 - a.height / 2, halo=CREAM, w=10)
    d.ellipse([640, 470, 1150, 850], fill=CREAM, outline=INK, width=9); d.polygon([(720, 800), (640, 930), (830, 836)], fill=CREAM); d.line([(722, 806), (640, 930), (828, 838)], fill=INK, width=9, joint="curve"); word(im, (896, 600), "LIFT WITH", "komiks", 110, INK, 440); word(im, (896, 716), "YOUR LEGS!", "komiks", 120, RED, 440)
    word(im, (600, 170), "HENRY THE PARROT", "plakat", 150, INK, 1090, shadow=CREAM); word(im, (600, 320), "personal trainer", "pismo", 118, RED, 1040)
    foot(im, 1470, INK, (("KNOWS 40 WORDS, 38 ARE SLURS", "wysoki", 104, YEL), ("free trial: at the cage", "maszyna", 46, CREAM)), RED)
    return paper(im, 216)


def aniol():
    im = base((206, 196, 224), (244, 226, 214)); rays(im, 600, 860, 30, (222, 212, 234)); d = ImageDraw.Draw(im)
    for x, y, k in ((190, 640, 1.0), (1010, 560, .8), (1000, 1180, 1.1), (170, 1160, .8)):
        for u, v, q in ((-80, 10, 54), (0, -20, 78), (84, 12, 56), (20, 26, 60)):
            d.ellipse([x + u * k - q * k, y + v * k - q * k * .7, x + u * k + q * k, y + v * k + q * k * .7], fill=(252, 248, 246))
    d.ellipse([300, 480, 900, 1080], outline=(222, 176, 86), width=16); a = art("aniol", width=980); shadow(im, 600, 1290, 420, 36, (196, 176, 190)); put(im, a, 600, 1300 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 180), "Peace guaranteed", "pismo", 170, PURPLE, 1080); word(im, (600, 330), "or the client returned", "pismo", 110, (150, 110, 60), 1000)
    foot(im, 1430, PURPLE, (("LAST STOP", "kino", 130, CREAM), ("Funeral home since 1931. Nobody came back to complain.", "maszyna", 42, (236, 208, 140))), (222, 176, 86)); frame(im, 26, 6, (222, 176, 86))
    return paper(im, 218)


def seans():
    im = base((30, 22, 56), (62, 80, 96)); rays(im, 600, 880, 26, (54, 44, 92)); d = ImageDraw.Draw(im); d.ellipse([170, 450, 1030, 1310], fill=(110, 190, 150)); disc(im, [230, 510, 970, 1250], (150, 222, 180), (104, 184, 146)); a = art("duch", width=900); shadow(im, 600, 1300, 380, 36, (20, 16, 40)); put(im, a, 600, 1320 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 170), "AN EVENING WITH A GHOST", "kino", 150, (236, 208, 120), 1090, shadow=INK); word(im, (600, 320), "hosted by Miss Halina", "pismo", 112, CREAM, 1040)
    foot(im, 1430, INK, (("THURSDAYS, MIDNIGHT, COMMUNITY CENTER", "wysoki", 84, (150, 222, 180)), ("Bring your own chair. Ours leave by themselves.", "maszyna", 44, CREAM)), (236, 208, 120)); badge(im, 1010, 470, 112, RED, (("1-900", "plakat", .40), ("BOO-HOO", "plakat", .40)), rot=10)
    return paper(im, 219)


def zlom():
    im = base((196, 100, 48), (120, 58, 36)); rays(im, 600, 900, 22, (210, 120, 60)); d = ImageDraw.Draw(im); d.rectangle([0, 1240, W, H], fill=(58, 48, 50)); a = art("zlom", width=1000); shadow(im, 600, 1290, 440, 40, (30, 24, 28)); put(im, a, 600, 1310 - a.height / 2, halo=CREAM, w=10)
    word(im, (600, 180), "WE BUY SCRAP", "szablon", 220, CREAM, 1080, shadow=INK, off=(9, 10), wear=.3); word(im, (600, 350), "we take anything that can't run", "pismo", 90, YEL, 1080)
    word(im, (600, 1440), "GRIEF IS NOT A METAL", "wysoki", 140, YEL, 1080); word(im, (600, 1580), "so we don't buy it", "pismo", 100, CREAM); word(im, (600, 1710), "SCRAP KING, past the tracks, left at the barking", "maszyna", 48, CREAM, 1060); frame(im, 28, 10, INK)
    return paper(im, 221)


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
    out = Image.new("RGB", (4 * CW, 4 * CH))
    for i, im in zip(nr, done):
        out.paste(im, (i % 4 * CW, i // 4 * CH))
    out.save(ROOT / "assets/textures/wnetrza/plansze.png", optimize=True)


if __name__ == "__main__":
    main()
