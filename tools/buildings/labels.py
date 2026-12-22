"""Atlas naklejek na skrzynki i urządzenia: 2048 x 512, pola 256 x 256 w kolejności fittings.LABELS."""
import math

from PIL import Image, ImageDraw, ImageFilter

from signs import put

K = "#17181a"


def tile(i):
    bg = ["#f1c21b", "#f3c51f", "#c9ccc9", "#b51d1d", "#c3c6c6", "#f3f3ee", "#1c4a9a", "#f4f3ee", "#26282a", "#e9e6da", "#f4f0e2", "#b3202a", "#d9a31a", "#b9bcbb", "#f2f1ea", "#f4f3ee"][i]
    m = Image.new("RGB", (256, 256), bg)
    d = ImageDraw.Draw(m)
    frame = lambda c=K, w=6: d.rounded_rectangle([8, 8, 247, 247], 14, outline=c, width=w)
    if i == 0:
        frame()
        d.polygon([(128, 24), (216, 170), (40, 170)], outline=K, width=9)
        d.polygon([(136, 62), (104, 116), (126, 116), (114, 158), (152, 100), (130, 100)], fill=K)
        put(d, "IT BITES", "hud", (26, 182, 230, 236), K)
    elif i == 1:
        frame()
        d.polygon([(128, 26), (160, 78), (166, 116), (128, 146), (90, 116), (98, 80), (112, 92)], fill="#c8321e")
        d.polygon([(128, 84), (144, 114), (128, 136), (112, 114)], fill="#ffe27a")
        put(d, "GAS", "hud", (40, 150, 216, 204), K)
        put(d, "no smoking. yes, you.", "hud", (24, 206, 232, 236), K)
    elif i == 2:
        d.rounded_rectangle([10, 10, 246, 246], 30, fill="#34383a")
        d.ellipse([26, 26, 230, 230], fill="#eeeee6", outline="#8b9090", width=8)
        d.rectangle([62, 82, 194, 122], fill=K)
        put(d, "069420", "hud", (68, 86, 188, 118), "#f4f3ee")
        put(d, "kWh", "hud", (98, 132, 158, 156), K)
        d.rectangle([70, 170, 186, 184], fill="#a8adad")
        d.rectangle([118, 170, 134, 184], fill="#b51d1d")
    elif i == 3:
        frame("#f4f3ee")
        put(d, "H", "hud", (74, 24, 182, 160), "#f4f3ee")
        put(d, "HYDRANT", "hud", (24, 168, 232, 206), "#f4f3ee")
        put(d, "not a toilet, Rex", "hud", (30, 210, 226, 236), "#f4f3ee")
    elif i == 4:
        d.rectangle([6, 6, 249, 249], outline="#7a7f80", width=4)
        put(d, "PROBABLY FINE CO.", "hud", (18, 18, 238, 56), K)
        for k, (a, b) in enumerate((("MODEL", "OK-ish"), ("VOLTS", "some"), ("AMPS", "ouch"), ("MADE IN", "a shed"))):
            put(d, a, "hud", (20, 72 + k * 42, 110, 100 + k * 42), "#3b3f41")
            put(d, b, "hud", (126, 70 + k * 42, 236, 102 + k * 42), K)
            d.line([18, 108 + k * 42, 238, 108 + k * 42], fill="#8f9495", width=2)
    elif i == 5:
        d.rectangle([0, 0, 256, 54], fill="#1c4a9a")
        put(d, "BREEZE-ISH", "hud", (14, 8, 242, 46), "#f4f3ee")
        for k, c in enumerate(("#2f9a48", "#8cc63f", "#f2d21f", "#ee8a1e", "#cf2a22")):
            d.polygon([(16, 66 + k * 36), (70 + k * 22, 66 + k * 36), (84 + k * 22, 80 + k * 36), (70 + k * 22, 94 + k * 36), (16, 94 + k * 36)], fill=c)
            put(d, "ABCDZ"[k], "hud", (22, 69 + k * 36, 46, 91 + k * 36), "#ffffff")
        d.polygon([(178, 224), (196, 206), (242, 206), (242, 242), (196, 242)], fill=K)
        put(d, "Z", "hud", (200, 210, 238, 238), "#ffffff")
    elif i == 6:
        frame("#f4f3ee")
        d.rounded_rectangle([52, 52, 176, 104], 8, fill="#f4f3ee")
        d.rectangle([176, 62, 200, 94], fill="#f4f3ee")
        d.line([84, 104, 66, 138], fill="#f4f3ee", width=12)
        put(d, "SMILE!", "hud", (28, 146, 228, 196), "#f4f3ee")
        put(d, "nobody is watching", "hud", (28, 202, 228, 232), "#ffd84a")
    elif i == 7:
        frame("#b51d1d")
        put(d, "DO NOT\nTOUCH", "hud", (24, 24, 232, 150), "#b51d1d")
        put(d, "seriously, Dave", "marker", (24, 168, 232, 226), K)
    elif i == 8:
        d.ellipse([8, 8, 248, 248], fill="#f4f3ee", outline="#8b9090", width=12)
        for k in range(11):
            a = math.radians(135 + 27 * k)
            q = lambda r: (128 + math.cos(a) * r, 128 + math.sin(a) * r)
            d.line([q(76), q(98)], fill="#b51d1d" if k > 7 else K, width=7)
        d.line([128, 128, 192, 84], fill="#b51d1d", width=9)
        d.ellipse([112, 112, 144, 144], fill=K)
        put(d, "bar", "hud", (98, 172, 158, 204), K)
    elif i == 9:
        frame("#2f6b3c")
        for k in range(3):
            a = math.radians(-90 + 120 * k)
            p = lambda r, t: (128 + math.cos(a + t) * r, 88 + math.sin(a + t) * r)
            d.line([p(52, .25), p(52, 1.6)], fill="#2f6b3c", width=15)
            d.polygon([p(74, 1.55), p(28, 1.55), p(54, 2.05)], fill="#2f6b3c")
        put(d, "BODY-FREE\nWASTE ONLY", "hud", (22, 160, 234, 236), "#2f6b3c")
    elif i == 10:
        put(d, "LOST", "hud", (30, 14, 226, 70), "#b51d1d")
        d.rounded_rectangle([52, 92, 204, 142], 14, fill="#7c4a2c")
        d.rounded_rectangle([36, 112, 220, 166], 12, fill="#935c38")
        for x in (56, 188):
            d.rectangle([x, 166, x + 12, 180], fill=K)
        put(d, "answers to 'Couch'", "hud", (22, 186, 234, 214), K)
        put(d, "reward: couch", "hud", (52, 218, 204, 242), K)
    elif i == 11:
        put(d, "ALARM", "hud", (24, 34, 232, 110), "#f4f3ee")
        d.line([30, 122, 226, 122], fill="#f4f3ee", width=5)
        put(d, "definitely real", "hud", (28, 136, 228, 172), "#ffd84a")
        put(d, "call: mum", "hud", (60, 184, 196, 218), "#f4f3ee")
    elif i == 12:
        for k in range(-3, 9):
            for y in (0, 214):
                d.polygon([(k * 44, y + 42), (k * 44 + 22, y + 42), (k * 44 + 64, y), (k * 44 + 42, y)], fill=K)
        put(d, "KEEP CLEAR", "hud", (14, 60, 242, 122), K)
        put(d, "or at least look sorry", "hud", (18, 144, 238, 184), K)
    elif i == 13:
        for k in range(5):
            y = 18 + k * 46
            d.rectangle([16, y, 240, y + 32], fill="#53585a")
            for x in range(24, 232, 24):
                d.ellipse([x, y + 8, x + 15, y + 23], fill=["#d8b13a", "#b9bcbb"][(x // 24 + k) % 2])
    elif i == 14:
        x = 20
        for k in range(38):
            w = 2 + (k * 7) % 5
            d.rectangle([x, 26, x + w, 150], fill=K)
            x += w + 2 + (k * 5) % 3
            if x > 232:
                break
        put(d, "0 420 69 1337", "hud", (28, 158, 228, 192), K)
        put(d, "this side somewhere", "hud", (24, 206, 232, 236), "#b51d1d")
    else:
        d.ellipse([68, 18, 188, 138], outline="#b51d1d", width=14)
        d.ellipse([104, 54, 152, 102], fill=K)
        d.line([88, 38, 168, 118], fill="#b51d1d", width=13)
        put(d, "NO BALL GAMES", "hud", (18, 152, 238, 188), K)
        put(d, "NO FUN. NO CLIMBING.", "hud", (18, 198, 238, 230), K)
    return m


def make(path):
    out = Image.new("RGB", (2048, 512))
    for i in range(16):
        out.paste(tile(i), (i % 8 * 256, i // 8 * 256))
    out.save(path, optimize=True)
