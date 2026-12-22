"""Atlas szyldów i plakatów (2048 x 2048): 2 kolumny x 12 rzędów szyldów 8:1 (0-15 sklepy, 16-23 zakłady),
pod nimi 6 plakatów 2:3. Teksty w stylu parodii reklam z GTA (po angielsku, bez prawdziwych marek)."""
import math

from PIL import Image, ImageDraw, ImageFont

F = "assets/ui/fonts/%s.ttf"
SHOPS = [
    ("BIG WOODY'S HARDWARE", "we've got the tool for you", "#7a1f14", "#ffe9b8", "label"),
    ("WIENER TAKES ALL", "hot dogs & regret", "#f2b61c", "#8c1410", "hud"),
    ("PAWN TO BE WILD", "your grandma's ring, our problem", "#15382b", "#ffd24a", "label"),
    ("DENIAL & SONS", "divorce lawyers. she knows.", "#e9e4d6", "#1d2a44", "label"),
    ("SHEAR REGRET", "hair salon  *  no refunds", "#e85c8a", "#ffffff", "marker"),
    ("LIQUOR? I HARDLY KNOW HER", "open until you fall over", "#23123c", "#ff7be0", "hud"),
    ("BAIL & KALE", "bonds + organic salads", "#4d7f33", "#fbf7e0", "hud"),
    ("ASK YOUR DEALER", "pharmacy 24h", "#f4f6f4", "#138a4b", "hud"),
    ("SECOND HAND GRENADES", "army surplus  *  mostly duds", "#4a4d2c", "#ece2b0", "label"),
    ("THE HAPPY ENDING", "bookshop. just a bookshop.", "#5b1230", "#ffd9e4", "marker"),
    ("LOAN SHARK PAYDAY", "only 900% APR  *  we know where you live", "#0f5fa8", "#ffffff", "hud"),
    ("NUT JOB", "therapy & snacks", "#c96a1b", "#fff3dc", "marker"),
    ("HOT MESS LAUNDROMAT", "we've seen worse. barely.", "#dff1f5", "#c23b3b", "hud"),
    ("THE CHEATING HART", "motel rooms by the hour", "#1b1b22", "#ff5a4a", "marker"),
    ("FIRST BANK OF OOPS", "your money is somewhere", "#20303f", "#e8cf8a", "label"),
    ("BOTTOM SHELF", "supermarket  *  it's still food, legally", "#c8231c", "#ffffff", "hud"),
]
WORKS = [
    ("SHADY & SONS LOGISTICS", "it fell off a truck", "#1f3a5f", "#ffffff", "label"),
    ("NOT A FRONT IMPORT-EXPORT", "please stop asking", "#e6e2d8", "#a3201a", "label"),
    ("TOXIC ASSETS RECYCLING", "glows in the dark", "#e0c21a", "#1c1c1c", "label"),
    ("HARD WOOD LUMBER CO.", "stiff competition", "#6b4322", "#ffe7bd", "label"),
    ("LEAKY PIPE CO.", "not our fault since 1974", "#2f6f7a", "#f4f4ee", "hud"),
    ("DEAD WEIGHT STORAGE", "do not open unit 13", "#26282b", "#f08a24", "label"),
    ("MEAT YOUR MAKER", "sausage works  *  don't ask", "#a3202a", "#fff1dc", "hud"),
    ("CRASH TEST MOTORS", "brakes are extra", "#f3f3f0", "#1d56a5", "hud"),
]
POSTERS = [
    ("COUCH\nTHERAPY", "It has seen\nthings.", "#e8a33a", "#53201a"),
    ("DIVORCED?", "We'll take\nhalf too.", "#c23030", "#fff0d8"),
    ("MOIST", "The energy drink\nnobody asked for", "#2aa3a0", "#0c2b33"),
    ("GUILT-FREE\nGUILT", "Confess by SMS.\n4.99 / sin", "#5a3a86", "#ffe37a"),
    ("RENT IS\nMURDER", "Kidneys accepted.\nCity Housing Dept.", "#e9e2cf", "#a01818"),
    ("VOTE\nNOBODY", "Nobody cares\nabout you.", "#1f4e8c", "#ffffff"),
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


def art(d, i, cx, cy, c):
    k = "#1a1512"
    if i == 0:      # kanapa z plastrem
        d.rounded_rectangle([cx - 115, cy - 60, cx + 115, cy + 30], 24, fill=c, outline=k, width=6)
        d.rounded_rectangle([cx - 135, cy - 20, cx - 90, cy + 70], 16, fill=c, outline=k, width=6)
        d.rounded_rectangle([cx + 90, cy - 20, cx + 135, cy + 70], 16, fill=c, outline=k, width=6)
        d.rectangle([cx - 90, cy + 15, cx + 90, cy + 60], fill=c, outline=k, width=6)
        d.line([cx - 45, cy - 40, cx + 5, cy], fill="#f0c9a0", width=22)
        d.line([cx - 45, cy, cx + 5, cy - 40], fill="#f0c9a0", width=22)
    elif i == 1:    # przepiłowane serce
        for s in (-1, 1):
            o = s * 14
            d.polygon([(cx + o, cy - 30), (cx + o + s * 40, cy - 65), (cx + o + s * 95, cy - 45), (cx + o + s * 95, cy), (cx + o, cy + 95),
                       (cx + o + s * 14, cy + 55), (cx + o - s * 6, cy + 20)], fill=c, outline=k, width=6)
    elif i == 2:    # puszka
        d.rounded_rectangle([cx - 55, cy - 95, cx + 55, cy + 95], 18, fill="#d9e4e4", outline=k, width=6)
        d.rectangle([cx - 52, cy - 45, cx + 52, cy + 45], fill=c)
        for q in (-25, 0, 25):
            d.ellipse([cx + q - 9, cy - 12, cx + q + 9, cy + 18], fill="#7fe0dc")
    elif i == 3:    # telefon z aureolą
        d.ellipse([cx - 60, cy - 118, cx + 60, cy - 88], outline=c, width=9)
        d.rounded_rectangle([cx - 48, cy - 80, cx + 48, cy + 95], 14, fill=k, outline=c, width=6)
        d.rectangle([cx - 36, cy - 62, cx + 36, cy + 68], fill=c)
        d.rectangle([cx - 6, cy - 45, cx + 6, cy + 45], fill=k)
        d.rectangle([cx - 24, cy - 22, cx + 24, cy - 10], fill=k)
    elif i == 4:    # dom z kłódką
        d.polygon([(cx - 105, cy - 20), (cx, cy - 105), (cx + 105, cy - 20)], fill=c, outline=k, width=6)
        d.rectangle([cx - 80, cy - 20, cx + 80, cy + 90], fill="#cdbb95", outline=k, width=6)
        d.arc([cx - 24, cy - 10, cx + 24, cy + 45], 180, 360, fill=k, width=10)
        d.rectangle([cx - 34, cy + 18, cx + 34, cy + 68], fill=c, outline=k, width=6)
    else:           # pusty garnitur
        d.polygon([(cx - 105, cy + 105), (cx - 85, cy - 15), (cx - 30, cy - 40), (cx + 30, cy - 40), (cx + 85, cy - 15), (cx + 105, cy + 105)],
                  fill="#1c2330", outline=c, width=6)
        d.polygon([(cx - 30, cy - 40), (cx, cy + 60), (cx + 30, cy - 40)], fill="#ffffff")
        d.polygon([(cx - 10, cy - 38), (cx + 10, cy - 38), (cx + 14, cy + 30), (cx, cy + 52), (cx - 14, cy + 30)], fill="#c02525")
        d.ellipse([cx - 32, cy - 115, cx + 32, cy - 45], outline=c, width=5)


def make(path):
    im = Image.new("RGB", (2048, 2048), "#222222")
    d = ImageDraw.Draw(im)
    for i, (t, s, bg, fg, font) in enumerate(SHOPS + WORKS):
        x, y = i % 2 * 1024, i // 2 * 128
        d.rectangle([x, y, x + 1023, y + 127], fill=bg)
        d.rectangle([x + 8, y + 8, x + 1015, y + 119], outline=fg, width=4)
        put(d, t, font, (x + 40, y + 16, x + 984, y + 84), fg)
        put(d, s, "hud", (x + 40, y + 88, x + 984, y + 113), fg)
    for i, (t, s, bg, fg) in enumerate(POSTERS):
        p = Image.new("RGB", (341, 512), bg)
        e = ImageDraw.Draw(p)
        light = tuple(min(255, int(int(bg[k:k + 2], 16) * 1.12)) for k in (1, 3, 5))
        for r in range(12):      # promienie w tle
            a, b = r * math.tau / 12, (r + .5) * math.tau / 12
            e.polygon([(170, 300)] + [(170 + math.cos(q) * 600, 300 + math.sin(q) * 600) for q in (a, b)], fill=light)
        art(e, i, 170, 300, fg)
        put(e, t, "marker", (18, 18, 322, 170), fg)
        e.rectangle([0, 420, 340, 511], fill=fg)
        put(e, s, "hud", (14, 428, 326, 504), bg)
        im.paste(p, (i * 341, 1536))
    im.save(path)
