"""Atlas szyldów i plakatów (2048 x 3072): 2 kolumny x 20 rzędów szyldów 8:1 (0-27 sklepy, 28-39 zakłady),
pod nimi 6 plakatów 2:3. Teksty w stylu parodii reklam z GTA (po angielsku, bez prawdziwych marek).
Plakaty mają te same sceny i marki co billboardy (tools/textures/billboards_layout.py). Zmiana układu = także shaders/building.gdshaderinc.

    python tools/buildings/signs.py     -> assets/models/buildings/signs.webp
"""
import os
import sys
from multiprocessing import Pool

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
F = os.path.join(ROOT, "assets/ui/fonts/%s.ttf")
# nazwa, dopisek, tło, litery, krój, styl: emalia (ramka), litery (bryła), neon, zarowki, pasy, deski
SHOPS = [
    ("BIG WOODY'S HARDWARE", "we've got the tool for you", "#7a1f14", "#ffe9b8", "plakat", "deski"),
    ("WIENER TAKES ALL", "hot dogs & regret", "#f2b61c", "#7a0c0a", "komiks", "zarowki"),
    ("PAWN TO BE WILD", "your grandma's ring, our problem", "#15382b", "#ffd24a", "kino", "zarowki"),
    ("DENIAL & SONS", "divorce lawyers. she knows.", "#efe9d8", "#1d2a44", "kino", "emalia"),
    ("SHEAR REGRET", "hair salon. no refunds.", "#d63a72", "#ffffff", "pismo", "litery"),
    ("LIQUOR? I HARDLY KNOW HER", "open until you fall over", "#23123c", "#ff7be0", "gruby", "neon"),
    ("BAIL & KALE", "bonds + organic salads", "#3d6e27", "#fbf7e0", "gruby", "emalia"),
    ("ASK YOUR DEALER", "pharmacy 24h", "#f4f6f4", "#075a2b", "wysoki", "pasy"),
    ("SECOND HAND GRENADES", "army surplus. mostly duds.", "#4a4d2c", "#ece2b0", "wojsko", "deski"),
    ("THE HAPPY ENDING", "bookshop. just a bookshop.", "#5b1230", "#ffd9e4", "pismo", "litery"),
    ("LOAN SHARK PAYDAY", "only 900% APR. we know where you live.", "#0f4f8a", "#ffffff", "komiks", "pasy"),
    ("NUT JOB", "therapy & snacks", "#a8500e", "#fff3dc", "gruby", "litery"),
    ("HOT MESS LAUNDROMAT", "we've seen worse. barely.", "#dff1f5", "#8f1616", "gruby", "pasy"),
    ("THE CHEATING HART", "motel rooms by the hour", "#1b1b22", "#ff5a4a", "pismo", "neon"),
    ("FIRST BANK OF OOPS", "your money is somewhere", "#20303f", "#f0d896", "etykieta", "emalia"),
    ("BOTTOM SHELF", "supermarket. it's still food, legally.", "#b01a14", "#ffffff", "plakat", "litery"),
    ("BREAD WINNERS", "mostly carbs, some tears", "#f3e2bf", "#6b3412", "pismo", "deski"),
    ("TATTOO LATE", "speling not garanteed", "#17181c", "#ffffff", "wojsko", "emalia"),
    ("KNEAD YOU BAD", "massage. please keep it professional.", "#1f5f63", "#ffe9c9", "pismo", "litery"),
    ("VAPE EXPECTATIONS", "a cloud-based business", "#2a1452", "#6effd0", "komiks", "neon"),
    ("CARDIO OPTIONAL", "gym. cancel anytime. you can't.", "#101418", "#ffd21a", "wysoki", "pasy"),
    ("BREW YA KNOW", "$9 and an attitude", "#3a2216", "#ffe2b8", "pedzel", "deski"),
    ("LAST RESORT TRAVEL", "we lost fewer people this year", "#0a6d8c", "#fff3c9", "pismo", "emalia"),
    ("OPTICAL DELUSION", "you look great. trust us.", "#f7f3ea", "#5a1a78", "kino", "emalia"),
    ("TOOTH HURTY", "dentist. opens at 2:30.", "#eaf8ff", "#084a80", "gruby", "litery"),
    ("DROP DEAD GORGEOUS", "beauty bar. waiver at the door.", "#c2185b", "#fff0f6", "pismo", "zarowki"),
    ("PETNUPS", "who gets the dog", "#2f7a4a", "#fff8dc", "gruby", "pasy"),
    ("KEVIN'S", "you know what you did, kevin", "#26262b", "#ff9a2e", "pedzel", "neon"),
]
WORKS = [
    ("SHADY & SONS LOGISTICS", "it fell off a truck", "#1f3a5f", "#ffffff", "szablon", "pasy"),
    ("NOT A FRONT IMPORT-EXPORT", "please stop asking", "#ece7da", "#a3201a", "szablon", "emalia"),
    ("TOXIC ASSETS RECYCLING", "glows in the dark", "#e0c21a", "#1c1c1c", "wojsko", "pasy"),
    ("HARD WOOD LUMBER CO.", "stiff competition", "#5a3518", "#ffe7bd", "plakat", "deski"),
    ("LEAKY PIPE CO.", "not our fault since 1974", "#1f5a66", "#f4f4ee", "szablon", "emalia"),
    ("DEAD WEIGHT STORAGE", "do not open unit 13", "#26282b", "#ff9a34", "szablon", "pasy"),
    ("MEAT YOUR MAKER", "sausage works. don't ask.", "#8f1822", "#fff1dc", "plakat", "litery"),
    ("CRASH TEST MOTORS", "brakes are extra", "#f3f3f0", "#1d4a8f", "wojsko", "pasy"),
    ("PERMANENT TEMP STAFFING", "you start yesterday", "#22405c", "#ffe07a", "wysoki", "emalia"),
    ("DEFINITELY LEGAL CHEMICALS", "our lawyer made us add 'definitely'", "#f0f3ee", "#12502a", "szablon", "pasy"),
    ("BOX OF REGRETS PACKAGING", "this side up. or whatever.", "#cf9a5e", "#2b1406", "szablon", "deski"),
    ("ODDLY SPECIFIC PARTS CO.", "left-handed elbows our specialty", "#40454c", "#ffffff", "wysoki", "litery"),
]


def put(d, text, font, box, col):
    """Tekst wpasowany w prostokąt i wyśrodkowany."""
    x0, y0, x1, y1 = box
    s = int(y1 - y0)
    while True:
        f = ImageFont.truetype(F % font, s)
        b = d.multiline_textbbox((0, 0), text, font=f, spacing=0, align="center")
        if s <= 8 or (b[2] - b[0] <= x1 - x0 and b[3] - b[1] <= y1 - y0):
            break
        s -= 2
    p = ((x0 + x1 - b[0] - b[2]) / 2, (y0 + y1 - b[1] - b[3]) / 2)
    d.multiline_text(p, text, font=f, fill=col, spacing=0, align="center")


def sign(row):
    """Jeden szyld 1024 x 128."""
    sys.path.insert(0, os.path.join(ROOT, "tools/textures"))
    import billboards_layout as B
    name, sub, bg, fg, font, style = row
    B.REPORT.clear()
    w, h = 2048, 256
    im = B.fade(B.mix(bg, "#ffffff", 0.10), B.mix(bg, "#000000", 0.07 if B.luma(B.rgb(bg)) > 0.3 else 0.24), 90, w, h)
    d = ImageDraw.Draw(im)
    side = 60
    if style == "deski":
        import numpy as np
        g = np.asarray(Image.fromarray((np.random.default_rng(len(name)).random((3 * 16, 26)) * 255).astype("u1")).resize((w, h), Image.BICUBIC), np.float32)[..., None] / 255
        a = np.asarray(im.convert("RGB"), np.float32) * (0.88 + 0.22 * g)
        im = Image.fromarray(a.clip(0, 255).astype("u1")).convert("RGBA")
        d = ImageDraw.Draw(im)
        for y in (86, 171):
            d.line((0, y, w, y), fill=B.rgb(B.mix(bg, "#000000", 0.55)), width=5)
        for x in (24, w - 24):
            for y in (42, 128, 214):
                d.ellipse((x - 8, y - 8, x + 8, y + 8), fill=(40, 34, 30))
    elif style == "pasy":
        for x0 in (0, w - 150):
            band = Image.new("RGBA", (150 * 3, h * 3), B.rgb(bg) + (255,))
            q = ImageDraw.Draw(band)
            for k in range(-6, 6):
                q.polygon([((k * 60 + a) * 3, y * 3) for a, y in ((0, h), (30, h), (30 + 128, 0), (128, 0))], fill=B.rgb(fg))
            im.paste(band.resize((150, h), Image.LANCZOS), (x0, 0))
        side = 180
    elif style in ("emalia", "litery"):
        d.rounded_rectangle((12, 12, w - 12, h - 12), 30, outline=B.rgb(fg), width=9 if style == "emalia" else 5)
    if style == "zarowki":
        lit = Image.new("L", (w, h), 0)
        q = ImageDraw.Draw(lit)
        spots = [(x, y) for x in range(24, w, 50) for y in (20, h - 20)] + [(x, y) for y in range(70, h - 40, 50) for x in (24, w - 24)]
        for x, y in spots:
            q.ellipse((x - 9, y - 9, x + 9, y + 9), fill=255)
        im.alpha_composite(B.tint(lit.filter(B.ImageFilter.GaussianBlur(10)).point(lambda v: min(255, v * 2)), "#ffb02e"))
        im.alpha_composite(B.tint(lit, "#fff3cf"))
        side = 90
    room, line = w - 2 * side - 40, 122 if style != "zarowki" else 112
    if style == "neon":
        t = B.neon(name, font, 170, fg, "#fff4fa", 12)
        B.put(im, t, (w / 2, 102), (room, 196))
    elif style == "litery":
        t = B.words(name, font, 190, fg, None, 0, B.mix(bg, "#000000", 0.62), (5, 10))
        B.put(im, t, (w / 2, 100), (room, line + 8))
    else:
        B.put(im, B.words(name, font, 190, fg), (w / 2, 98), (room, line))
    B.put(im, B.words(sub, "zwykly", 60, fg if style != "neon" else "#ffffff", weight=700), (w / 2, 198), (room, 44))
    out = im.convert("RGB").resize((1024, 128), Image.LANCZOS)
    return out, [r for r in B.REPORT if r[0] < 4.0]


def poster(i):
    sys.path.insert(0, os.path.join(ROOT, "tools/textures"))
    import billboards_layout as B
    return B.poster(i).resize((341, 512), Image.LANCZOS)


def make(path):
    im = Image.new("RGB", (2048, 3072), "#222222")
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        for i, (p, weak) in enumerate(pool.map(sign, SHOPS + WORKS)):
            im.paste(p, (i % 2 * 1024, i // 2 * 128))
            for k, _, t in weak:
                print("SŁABY KONTRAST %.1f: %s" % (k, t))
        for i, p in enumerate(pool.map(poster, range(6))):
            im.paste(p, (i * 341, 2560))
    im.save(path, quality=93, method=6)


if __name__ == "__main__":
    make(os.path.join(ROOT, "assets/models/buildings/signs.webp"))
