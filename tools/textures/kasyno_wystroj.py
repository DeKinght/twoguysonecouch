"""Arkusz obrazów do wystroju kasyna: szyldy, portrety, plakaty, tablica kredowa, graffiti -> assets/textures/wnetrza/kasyno_wystroj.png

    python tools/textures/kasyno_wystroj.py      potem import w Godocie

Miejsca na arkuszu: RECTS (x, y, szerokość, wysokość w px). Czyta je tools/furniture/kasyno_meble.py i tools/buildings/casino_decor.py przez uv().
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

SIZE = 2048
RECTS = {
    "kanapa": (0, 0, 1024, 640),                                                           # wielki obraz w salonie
    "zalozyciel": (1024, 0, 256, 340), "ochrona": (1280, 0, 256, 340), "legenda": (1536, 0, 256, 340), "krol": (1792, 0, 256, 340),
    "kasa": (1024, 340, 512, 128), "wieczor": (1536, 340, 512, 128), "jackpot": (1024, 468, 512, 128), "wlasnosc": (1536, 468, 512, 128),
    "graffiti": (0, 640, 1024, 512), "kreda": (1024, 596, 512, 384), "zasady": (1536, 596, 256, 384), "szczesciarz": (1792, 596, 256, 384),
    "gora": (1024, 980, 256, 128), "dol": (1280, 980, 256, 128), "bez_zwrotow": (1536, 980, 256, 128), "otwarte": (1792, 980, 256, 128),
    "plakat_kolo": (0, 1152, 341, 512), "plakat_winda": (341, 1152, 341, 512), "plakat_ruletka": (682, 1152, 341, 512), "kaczka": (1023, 1152, 256, 340),
    "wycieraczka": (1280, 1108, 512, 256), "list": (1792, 1108, 256, 340), "bar": (1280, 1364, 512, 128), "nazwa": (0, 1664, 1536, 320), "waga": (1536, 1500, 512, 128), "tarcza": (1540, 1640, 320, 320),
}


def uv(name, pad=1.5):
    """Rogi pola na arkuszu w kolejności jak Walk.decal_on: lewy dół, prawy dół, prawa góra, lewa góra."""
    x, y, w, h = RECTS[name]; a, b, c, d = (x + pad) / SIZE, (y + pad) / SIZE, (x + w - pad) / SIZE, (y + h - pad) / SIZE
    return [(a, d), (c, d), (c, b), (a, b)]


def canvas(name):
    return RECTS[name][2], RECTS[name][3]


def portrait(name, who, color, label, flip=False, h=.80, y=.50):
    import kasyno_styl as S
    from posters import CREAM, INK, word
    W, H = canvas(name); W, H = W * 2, H * 2
    im = S.velvet(W, H, color, S.shade(color, 1.35), (.5, .42), 0, 90, .07, 0, 1.0); im = S.halo(im, W / 2, H * .40, W * .42, H * .34, (255, 214, 150), .35)
    im = S.drop(im, S.fig(who, h=int(H * h), flip=flip), W / 2, H * y); d = ImageDraw.Draw(im); d.rounded_rectangle([W * .10, H * .855, W * .90, H * .955], 14, fill=(150, 104, 48), outline=INK, width=5)
    word(im, (W / 2, H * .905), label, "wysoki", int(H * .070), CREAM, int(W * .74)); return im


def sign(name, color, text, size=.62, **k):
    import kasyno_styl as S
    W, H = canvas(name); return S.board(W * 2, H * 2, color, text, size=size, orn=70, n=0, y=.50, w=18, spark=False, **k)


def sheet():
    import kasyno_styl as S
    from posters import CREAM, INK, font, noise, word
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

    def put(name, im):
        x, y, w, h = RECTS[name]; out.paste(im.convert("RGBA").resize((w, h), Image.LANCZOS), (x, y))
    # wielki obraz: kanapa na tle kotary
    W, H = (v * 2 for v in canvas("kanapa")); im = S.velvet(W, H, (60, 34, 30), (112, 66, 44), (.5, .46), 0, 0)
    d = ImageDraw.Draw(im)
    for i in range(26):
        x = i * W / 25; d.polygon([(x - 26, 0), (x + 8, 0), (x + 16, H * .74), (x - 20, H * .74)], fill=S.mix((70, 34, 34), (104, 50, 44), (i % 3) / 2))
    im = im.filter(ImageFilter.GaussianBlur(9)); d = ImageDraw.Draw(im); d.rectangle([0, H * .74, W, H], fill=(84, 52, 36)); im = im.filter(ImageFilter.GaussianBlur(5))
    im = S.halo(im, W / 2, H * .50, W * .36, H * .40, (255, 206, 130), .50); im = S.drop(im, S.fig("kanapa", w=int(W * .74)), W / 2, H * .56, (0, 26), 22, .7); im = S.halo(im, W * .5, H * .16, W * .22, H * .16, (255, 236, 190), .25); put("kanapa", im)
    put("zalozyciel", portrait("zalozyciel", "zenon", (70, 92, 84), "THE FOUNDER")); put("ochrona", portrait("ochrona", "tesciowa", (104, 62, 70), "HEAD OF SECURITY"))
    put("legenda", portrait("legenda", "kask", (92, 82, 118), "CROSSED IT ONCE", h=.40, y=.46)); put("krol", portrait("krol", "krol", (118, 84, 50), "BIGGEST LOSER")); put("kaczka", portrait("kaczka", "kaczka", (66, 98, 116), "LUCKY DUCK", h=.55, y=.46))
    wine, green, night = (122, 30, 42), (30, 84, 62), (44, 40, 70)
    put("kasa", sign("kasa", wine, "CASHIER")); put("wieczor", sign("wieczor", wine, "TONIGHT'S GAME", .50)); put("jackpot", sign("jackpot", night, "JACKPOT")); put("wlasnosc", sign("wlasnosc", (92, 62, 40), "PROPERTY OF THE HOUSE", .44)); put("bar", sign("bar", green, "THE LAST DROP", .50))
    # strzałki
    for name, text, up in (("gora", "CARD ROOM", 1), ("dol", "BASEMENT", -1)):
        W, H = (v * 2 for v in canvas(name)); im = S.velvet(W, H, wine, None, (.5, .5), 0, 60, .07); word(im, (W * .60, H * .5), text, "wysoki", int(H * .42), CREAM, int(W * .62)); d = ImageDraw.Draw(im); cx, cy, r = W * .15, H * .5, H * .24
        d.polygon([(cx, cy - up * r), (cx + r, cy + up * r * .1), (cx + r * .4, cy + up * r * .1), (cx + r * .4, cy + up * r), (cx - r * .4, cy + up * r), (cx - r * .4, cy + up * r * .1), (cx - r, cy + up * r * .1)], fill=(236, 178, 84)); put(name, S.gold_frame(im, 13, corner=False))
    for name, text, c in (("bez_zwrotow", "NO REFUNDS", (58, 50, 48)), ("otwarte", "OPEN EVERY DAY", green)):
        W, H = (v * 2 for v in canvas(name)); im = S.velvet(W, H, c, None, (.5, .5), 0, 0); word(im, (W / 2, H * .5), text, "wysoki", int(H * .46), CREAM, int(W * .82)); put(name, S.gold_frame(im, 13, corner=False))
    # zasady domu i plakat szczęściarza
    paper = lambda W, H, c=(232, 214, 178), s=3: S.img(np.array(c, float) * (1 + .03 * noise(s, 60, W, H) + .02 * noise(s + 1, 9, W, H))[..., None])
    W, H = (v * 2 for v in canvas("zasady")); im = paper(W, H); word(im, (W / 2, H * .10), "HOUSE RULES", "plakat", int(H * .085), (110, 30, 36), int(W * .84)); d = ImageDraw.Draw(im); d.line([W * .1, H * .165, W * .9, H * .165], fill=(110, 30, 36), width=6)
    for i, s in enumerate(("1. THE COUCH IS WATCHING", "2. NO CRYING ON THE CARPET", "3. YOUR FRIDGE IS A BET", "4. GRANDMA HAS PRIORITY", "5. WHEN IN DOUBT: ONE MORE")):
        word(im, (W / 2, H * (.26 + i * .125)), s, "wysoki", int(H * .058), INK, int(W * .84))
    word(im, (W / 2, H * .91), "the management", "pismo", int(H * .07), (110, 30, 36), int(W * .7)); d.rectangle([4, 4, W - 5, H - 5], outline=(150, 120, 80), width=8); put("zasady", im)
    W, H = (v * 2 for v in canvas("szczesciarz")); im = paper(W, H, (226, 200, 150), 7); word(im, (W / 2, H * .09), "LAST SEEN", "plakat", int(H * .08), INK, int(W * .82)); word(im, (W / 2, H * .175), "WINNING", "plakat", int(H * .10), (150, 34, 34), int(W * .86))
    im = S.drop(im, S.fig("fotel", h=int(H * .42)), W / 2, H * .49, k=.35); word(im, (W / 2, H * .80), "ONE ARMCHAIR", "wysoki", int(H * .075), INK, int(W * .8)); word(im, (W / 2, H * .89), "ask nobody", "pismo", int(H * .065), (90, 60, 40), int(W * .7)); put("szczesciarz", im)
    W, H = (v * 2 for v in canvas("list")); im = paper(W, H, (240, 232, 214), 9); word(im, (W / 2, H * .12), "I.O.U.", "plakat", int(H * .12), (60, 60, 90), int(W * .8)); d = ImageDraw.Draw(im); im = S.drop(im, S.fig("pianino", h=int(H * .34)), W / 2, H * .44, k=.25); word(im, (W / 2, H * .70), "one piano", "pedzel", int(H * .10), (60, 60, 90), int(W * .8), 4); word(im, (W / 2, H * .85), "(again)", "pedzel", int(H * .085), (150, 40, 40), int(W * .7), -5); put("list", im)
    # tablica kredowa: kto ile wisi
    W, H = (v * 2 for v in canvas("kreda")); im = S.img(np.array((44, 58, 52), float) * (1 + .10 * noise(5, 120, W, H) + .05 * noise(6, 20, W, H))[..., None]); d = ImageDraw.Draw(im); chalk = (226, 226, 210)
    word(im, (W / 2, H * .12), "WHO OWES WHAT", "pedzel", int(H * .13), chalk, int(W * .86))
    for i, (who, n, what) in enumerate((("LENNY", 13, "sofa"), ("GRANDMA", 0, "nothing. ever."), ("THE NERD", 7, "2 lamps"), ("YOU", 22, "soon"))):
        y = H * (.30 + i * .165); word(im, (W * .20, y), who, "pedzel", int(H * .10), chalk, int(W * .32)); word(im, (W * .80, y), what, "pedzel", int(H * .085), (240, 206, 120), int(W * .32)); x = W * .40
        for k in range(n):
            a = x + (k // 5) * 62 + (k % 5) * 11
            d.line([(a, y - 26), (a - 3, y + 26)], fill=chalk, width=5) if k % 5 < 4 else d.line([(a - 50, y + 20), (a + 2, y - 18)], fill=chalk, width=5)
    a = S.arr(im); im = S.img(a * (1 - .22 * np.clip(noise(8, 6, W, H), 0, 1))[..., None] + np.array((44, 58, 52)) * (.22 * np.clip(noise(8, 6, W, H), 0, 1))[..., None]); put("kreda", im)
    # plakaty do gablot przed wejściem
    from posters import title
    for name, fg, head, sub, c in (("plakat_kolo", "wygrana", "ONE MORE SPIN", "said every loser", (130, 34, 48)), ("plakat_winda", "zenon", "GOING UP?", "Lenny's elevator", (40, 78, 96)), ("plakat_ruletka", "kanapa", "BET THE COUCH", "furniture accepted", (44, 92, 64))):
        W, H = (v * 2 for v in canvas(name)); im = S.velvet(W, H, c, S.shade(c, 1.45), (.5, .5), 18, 80, .05, .20); im = S.halo(im, W / 2, H * .52, W * .46, H * .30, (255, 214, 140), .45); f = S.fig(fg, h=int(H * .46)); f = f if f.width < W * .88 else S.fig(fg, w=int(W * .88)); im = S.drop(im, f, W / 2, H * .54, glow=(255, 200, 120))
        title(im, (W / 2, H * .145), head, "gruby", int(H * .13), (255, 246, 206), (244, 176, 66), int(W * .86), 14, S.shade(c, .4), stroke=8); word(im, (W / 2, H * .885), sub, "pismo", int(H * .075), CREAM, int(W * .82), stroke=5); put(name, S.gold_frame(im, 20, corner=False))
    # wycieraczka i nazwa
    W, H = (v * 2 for v in canvas("wycieraczka")); im = S.velvet(W, H, (104, 30, 38), None, (.5, .5), 0, 70, .07); word(im, (W / 2, H * .36), "GOOD LUCK", "plakat", int(H * .28), (232, 178, 92), int(W * .8)); word(im, (W / 2, H * .72), "you will need it", "pismo", int(H * .17), (226, 200, 160), int(W * .7)); d = ImageDraw.Draw(im); d.rectangle([22, 22, W - 23, H - 23], outline=(196, 142, 72), width=10); put("wycieraczka", im)
    # graffiti: sam napis, reszta przezroczysta
    W, H = (v * 2 for v in canvas("graffiti")); im = Image.new("RGB", (W, H), (120, 100, 90)); m0 = Image.new("RGB", (W, H), 0)
    rn = np.random.default_rng(4); blob = Image.new("L", (W, H), 0); d = ImageDraw.Draw(blob)
    for k in range(26):
        x, y, r = rn.uniform(.10, .90) * W, rn.uniform(.24, .74) * H, rn.uniform(.05, .13) * H * 1.6; d.ellipse([x - r * 1.5, y - r, x + r * 1.5, y + r], fill=255)
    for k in range(20):
        x, y, l = rn.uniform(.10, .90) * W, rn.uniform(.62, .74) * H, rn.uniform(.05, .22) * H; d.rounded_rectangle([x - 7, y, x + 7, y + l], 7, fill=255)
    blob = Image.fromarray((np.clip(np.asarray(blob.filter(ImageFilter.GaussianBlur(9)), float) * 3 - 255, 0, 255)).astype("u1")); t = (np.mgrid[0:H, 0:W][1] / W + .12 * noise(12, 300, W, H))[..., None]; stops = [(74, 160, 160), (190, 86, 130), (222, 158, 76), (84, 140, 176)]; q = np.clip(t, 0, .999) * 3; i = q.astype(int)[..., 0]; f = q % 1; C = np.array(stops, float); back = C[i] * (1 - f) + C[np.minimum(i + 1, 3)] * f; im = S.img(back)
    L = Image.new("L", (W, H), 0); fo = font("gruby", int(H * .56)); x = W * .10; D = ImageDraw.Draw(L)
    letters = [("C", -5, 0), ("O", 4, -16), ("U", -3, 12), ("C", 5, -8), ("H", -4, 6)]; tot = sum(D.textlength(c, font=fo) for c, _, _ in letters); k = (W * .82) / tot; fo = font("gruby", int(H * .56 * min(k, 1.0))); face = Image.new("L", (W, H), 0)
    x = (W - sum(ImageDraw.Draw(L).textlength(c, font=fo) for c, _, _ in letters) * .97) / 2
    for c, rot, dy in letters:
        w = ImageDraw.Draw(L).textlength(c, font=fo); g = Image.new("L", (int(w) + 160, int(H * .9)), 0); ImageDraw.Draw(g).text((80, g.height / 2), c, font=fo, fill=255, anchor="lm"); g = g.rotate(rot, Image.BICUBIC); face.paste(255, (int(x - 80), int(H * .48 - g.height / 2 + dy * 2)), g); x += w * .97
    from scipy.ndimage import distance_transform_edt
    dist = distance_transform_edt(np.asarray(face) < 128); ins = distance_transform_edt(np.asarray(face) > 128); a = S.arr(im); ink = np.array((44, 32, 52), float); yy = np.mgrid[0:H, 0:W][0][..., None] / H; fill = np.array((250, 214, 120)) * (1 - yy) + np.array((222, 104, 92)) * yy
    for band, col in ((30, (246, 240, 226)), (17, ink)):
        k = np.clip(band - dist, 0, 1)[..., None]; a = a * (1 - k) + np.array(col, float) * k
    k = np.clip(ins, 0, 1)[..., None]; a = a * (1 - k) + fill * k; k = (np.clip(ins - 9, 0, 1) * np.clip(17 - ins, 0, 1) * (np.mgrid[0:H, 0:W][0] < H * .46))[..., None]; a = a * (1 - k * .8) + 255 * k * .8
    im = S.img(a); al = np.maximum(np.asarray(blob, float), np.clip(31 - dist, 0, 1) * 255); g = im.convert("RGBA"); g.putalpha(Image.fromarray(al.astype("u1"))); x, y, w, h = RECTS["graffiti"]; out.paste(g.resize((w, h), Image.LANCZOS), (x, y))
    put("waga", sign("waga", green, "BET YOUR FURNITURE", .46))
    # tarcza wagi: od „grata” do „sejfu”, wskazówka z modelu
    W, H = (v * 2 for v in canvas("tarcza")); im = paper(W, H, (240, 228, 200), 21); d = ImageDraw.Draw(im); c = W / 2; R = W * .47
    for a0, a1, col in ((-130, -45, (198, 180, 150)), (-45, 45, (222, 176, 96)), (45, 130, (196, 84, 74))):
        d.pieslice([c - R, c - R, c + R, c + R], a0 - 90, a1 - 90, fill=col)
    d.ellipse([c - R * .70, c - R * .70, c + R * .70, c + R * .70], fill=(244, 234, 210))
    for i in range(27):
        a = math.radians(-130 + 260 * i / 26); r0 = R * (.72 if i % 5 else .66); d.line([(c + r0 * math.sin(a), c - r0 * math.cos(a)), (c + R * .84 * math.sin(a), c - R * .84 * math.cos(a))], fill=INK, width=9 if i % 5 == 0 else 5)
    word(im, (c, c + R * .42), "HOW MUCH", "wysoki", int(R * .19), INK, int(R)); word(im, (c, c + R * .62), "IS IT WORTH?", "wysoki", int(R * .17), (150, 40, 44), int(R)); put("tarcza", im)
    # nazwa na elewację: złote litery na bordo (tło zostaje, podświetlają ją lampy)
    W, H = (v * 2 for v in canvas("nazwa")); im = S.velvet(W, H, (92, 22, 32), (128, 36, 46), (.5, .5), 0, 0); title(im, (W / 2, H * .50), "THE GOLDEN COUCH", "gruby", int(H * .66), (255, 240, 190), (236, 164, 58), int(W * .92), 22, (60, 22, 18), stroke=11, shine=.6); put("nazwa", S.gold_frame(im, 26, corner=False))
    out.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/textures/wnetrza/kasyno_wystroj.png")); print("kasyno_wystroj")


if __name__ == "__main__":
    sheet()
