"""Wnętrza, tkaniny i parapety do okien budynków tła (shaders/building.gdshaderinc: window_glass).

  python3 tools/textures/windows.py <katalog ze zdjęciami z tools/preview/window_rooms.tscn>

Zapisuje do assets/models/buildings:
  okna_pokoje.webp  4 x 4 pokoje mieszkań: ściany z tym, co przy nich stoi,
  okna_meble.webp   4 x 6 te same pokoje (0-15) i biura (16-23): wycięte meble (A = kształt), górna połowa = środek pokoju, dolna = przy oknie;
                    każda połowa to dolne 0,7 zdjęcia (wyżej nic nie stoi),
  okna_parapet.png  4 x 4 rzeczy na parapet (0,8 x 0,8 m), A = kształt,
  okna_tkaniny.png  4 x 4 tkaniny (1 x 1 m): R = wzór, G = cień splotu (0,5 = średnia), B = drugi wzór, A = krycie.
                    Dolne 0,25 m to brzeg (rąbek, koronka), reszta powtarza się w górę.
"""
import math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/models/buildings"
ROOM, SPRITE, CLOTH = 1024, 256, 512   # potęgi dwójki: inaczej import i tak je powiększy
S = 1024            # płótno robocze tkaniny: 1024 px = 1 m
BODY = S * 3 // 4   # część powtarzana (0,75 m), pod nią brzeg


def pack(tiles, size, cols=4):
    im = Image.new("RGBA", (cols * size, -(-len(tiles) // cols) * size))
    for i, t in enumerate(tiles):
        im.paste(t, ((i % cols) * size, (i // cols) * size))
    return im


def bleed(im):
    """Kolor rozlany za kształt: bez ciemnej obwódki na krawędziach wycinanki."""
    a = np.asarray(im).copy()
    near = ndimage.distance_transform_edt(a[..., 3] < 200, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][near[0], near[1]]
    return a


def rooms(src):
    base, things = [], []
    for i in range(24):
        if i < 16:           # ściany i sufit biur rysuje shader
            base.append(Image.open(src / f"pokoj_{i:02d}_0.png").convert("RGB").resize((ROOM, ROOM), Image.LANCZOS))
        t = np.zeros((ROOM, ROOM, 4), "uint8")
        for k in (1, 2):
            im = Image.open(src / f"pokoj_{i:02d}_{k}.png").convert("RGBA")
            if np.asarray(im)[:int(im.height * .3), :, 3].max() > 8:
                print(f"pokój {i}, warstwa {k}: coś wystaje ponad kadr mebli")
            im = im.crop((0, round(im.height * .3), im.width, im.height)).resize((ROOM, ROOM // 2), Image.LANCZOS)
            if not np.asarray(im)[..., 3].max():
                continue
            a = bleed(im)
            if i >= 16:      # biura: spokojne kolory
                c = a[..., :3].astype(float)
                g = (c @ (.30, .59, .11))[..., None]
                a[..., :3] = np.clip(g + (c - g) * .35, 0, 255)
            a[:3, :, 3] = a[-3:, :, 3] = a[:, :2, 3] = a[:, -2:, 3] = 0
            t[(k - 1) * ROOM // 2:k * ROOM // 2] = a
        things.append(Image.fromarray(t))
    pack(base, ROOM).convert("RGB").save(OUT / "okna_pokoje.webp", quality=88, method=6)
    pack(things, ROOM).save(OUT / "okna_meble.webp", quality=88, alpha_quality=100, exact=True, method=6)


def sills(src):
    out = []
    for i in range(16):
        a = bleed(Image.open(src / f"parapet_{i:02d}.png").convert("RGBA").resize((SPRITE, SPRITE), Image.LANCZOS))
        a[0, :, 3] = a[:, 0, 3] = a[:, -1, 3] = 0
        out.append(Image.fromarray(a))
    pack(out, SPRITE).save(OUT / "okna_parapet.png", optimize=True)


class Cloth:
    """Maski R, B, A i cień G; rysowanie zawija się w poziomie, a część powtarzana także w pionie."""

    def __init__(self, seed, alpha=255):
        self.rng = random.Random(seed)
        self.m = {k: Image.new("L", (S, S), v) for k, v in (("R", 0), ("G", 128), ("B", 0), ("A", alpha))}

    def draw(self, ch, val, fn, x, y, wrap_y=True):
        """fn(draw, x, y, val) rysuje motyw o środku (x, y); y w części powtarzanej zawija się co BODY."""
        d = ImageDraw.Draw(self.m[ch])
        for dx in (-S, 0, S):
            for dy in ((-BODY, 0, BODY) if wrap_y else (0,)):
                fn(d, x + dx, y + dy, val)

    def flower(self, ch, x, y, r, val, petals=6, core=None, wrap_y=True, turn=0.0):
        def fn(d, x, y, v):
            for i in range(petals):
                a = turn + math.tau * i / petals
                px, py, q = x + math.cos(a) * r * .58, y + math.sin(a) * r * .58, r * .40
                d.ellipse((px - q, py - q, px + q, py + q), fill=v)
            if core is not None:
                d.ellipse((x - r * .24, y - r * .24, x + r * .24, y + r * .24), fill=core)
        self.draw(ch, val, fn, x, y, wrap_y)

    def leaf(self, ch, x, y, length, a, val, width=.32, wrap_y=True):
        def fn(d, x, y, v):
            p = []
            for i in range(17):
                t = i / 16
                p.append((t, math.sin(math.pi * t) ** .8 * width / 2))
            q = p + [(t, -w) for t, w in p[::-1]]
            d.polygon([(x + (t * math.cos(a) - w * math.sin(a)) * length, y + (t * math.sin(a) + w * math.cos(a)) * length) for t, w in q], fill=v)
        self.draw(ch, val, fn, x, y, wrap_y)

    def line(self, ch, pts, w, val, wrap_y=True):
        def fn(d, x, y, v):
            d.line([(x + a, y + b) for a, b in pts], fill=v, width=w, joint="curve")
        self.draw(ch, val, fn, 0, 0, wrap_y)

    def weave(self, amp=10, step=6):
        y, x = np.mgrid[0:S, 0:S]
        g = np.asarray(self.m["G"], float)
        g = g + amp * (np.sin(x * math.tau / step) * np.sin(y * math.tau / step)) + np.random.default_rng(3).normal(0, amp * .5, (S, S))
        self.m["G"] = Image.fromarray(np.clip(g, 0, 255).astype("uint8"))

    def hem(self):
        """Podwinięty dół zasłony."""
        d = ImageDraw.Draw(self.m["G"])
        d.rectangle((0, S - 60, S, S), fill=112)
        d.line((0, S - 62, S, S - 62), fill=70, width=5)

    def done(self):
        return Image.merge("RGBA", [self.m[k] for k in "RGBA"]).resize((CLOTH, CLOTH), Image.LANCZOS)


def spots(rng, n, gap, w=S, h=BODY):
    """Punkty rozrzucone równo z zawijaniem (odległość co najmniej `gap`)."""
    p = []
    for _ in range(6000):
        q = (rng.uniform(0, w), rng.uniform(0, h))
        if all(min(abs(q[0] - a), w - abs(q[0] - a)) ** 2 + min(abs(q[1] - b), h - abs(q[1] - b)) ** 2 > gap * gap for a, b in p):
            p.append(q)
            if len(p) >= n:
                break
    return p


def net(c, base, step=8):
    """Siateczka tiulu."""
    y, x = np.mgrid[0:S, 0:S]
    g = (np.sin(x * math.tau / step) + np.sin(y * math.tau / step)) * 14
    c.m["A"] = Image.fromarray(np.clip(base + g, 0, 255).astype("uint8"))


def scallop(c, n, depth, top=None):
    """Ząbki u dołu firanki: poniżej łuków nic nie ma."""
    x = np.arange(S)
    edge = S - 6 - depth * (1 - np.abs(np.sin(math.pi * n * x / S)) ** .7)
    y = np.arange(S)[:, None]
    a = np.asarray(c.m["A"]).copy()
    a[(y > edge - 12) & (y <= edge)] = 240
    a[y > edge] = 0
    c.m["A"] = Image.fromarray(a)


def cloths():
    out = []
    # 0 woal: gładki, pionowe prążki, mereżka u dołu
    c = Cloth(1); net(c, 132, 6)
    d = ImageDraw.Draw(c.m["A"])
    for x in range(0, S, 64):
        d.rectangle((x, 0, x + 9, S), fill=188)
    d.rectangle((0, S - 90, S, S), fill=205); d.rectangle((0, S - 116, S, S - 106), fill=225)
    for x in range(0, S, 32):
        d.rectangle((x + 8, S - 104, x + 20, S - 92), fill=70)
    out.append(c.done())
    # 1 koronka w róże, ząbki
    c = Cloth(2); net(c, 118)
    for x, y in spots(c.rng, 12, 215):
        t = c.rng.uniform(0, 6)
        for k in (0, 1):                                   # gałązka z listkami po obu stronach
            q = t + k * math.pi
            c.line("A", [(x, y), (x + math.cos(q) * 112, y + math.sin(q) * 112)], 6, 225)
            for m, w in ((58, .7), (84, .6), (106, 0)):
                for sg in (-1, 1):
                    c.leaf("A", x + math.cos(q) * m, y + math.sin(q) * m, 40, q + sg * w, 215, .42)
        c.flower("A", x, y, 66, 95, 8, 95, turn=t)          # ciemna obwódka
        c.flower("A", x, y, 57, 248, 8, 248, turn=t)
        c.flower("A", x, y, 30, 120, 8, 120, turn=t + .4)
        c.flower("A", x, y, 20, 250, 5, 250, turn=t)
    for i in range(8):
        x = (i + .5) * S / 8
        c.flower("A", x, S - 118, 52, 250, 8, 110, wrap_y=False)
        c.leaf("A", x + 40, S - 150, 90, -.5, 225, wrap_y=False); c.leaf("A", x - 40, S - 150, 90, math.pi + .5, 225, wrap_y=False)
        c.line("A", [(x - 64, S - 40), (x - 30, S - 62), (x, S - 70), (x + 30, S - 62), (x + 64, S - 40)], 10, 240, wrap_y=False)
    ImageDraw.Draw(c.m["A"]).rectangle((0, S - 196, S, S - 184), fill=235)
    scallop(c, 8, 52); out.append(c.done())
    # 2 firanka z PRL: romby i gwiazdki, frędzle
    c = Cloth(3); net(c, 126, 10)
    for j in range(3):
        for i in range(4):
            x, y = (i + .5 * (j % 2)) * 256 + 128, j * 256 + 128
            for r, v in ((104, 220), (78, 105), (56, 235)):
                c.draw("A", v, lambda d, x, y, v, r=r: d.polygon([(x - r, y), (x, y - r), (x + r, y), (x, y + r)], fill=v), x, y)
            c.flower("A", x, y, 30, 90, 4)
            c.flower("A", x + 128, y, 26, 230, 8)
    d = ImageDraw.Draw(c.m["A"])
    for y in (S - 200, S - 120):
        d.rectangle((0, y, S, y + 14), fill=235)
    for i in range(16):
        x = i * 64
        d.polygon([(x, S - 128), (x + 32, S - 184), (x + 64, S - 128)], fill=225)
    d.rectangle((0, S - 106, S, S), fill=0)
    for x in range(0, S, 16):
        d.rectangle((x + 3, S - 106, x + 11, S - 24 - 18 * ((x // 16) % 2)), fill=225)
    out.append(c.done())
    # 3 tiul w kropki, falbanka
    c = Cloth(4); net(c, 108, 7)
    for j in range(8):
        for i in range(10):
            x, y, r = (i + .5 * (j % 2)) * S / 10, j * 96 + 48, 13
            c.draw("A", 235, lambda d, x, y, v, r=r: d.ellipse((x - r, y - r, x + r, y + r), fill=v), x, y)
    x = np.arange(S); ruf = (np.sin(x * math.tau * 24 / S) * .5 + .5) * 70
    a = np.asarray(c.m["A"]).copy(); a[S - 170:] = (165 + ruf).astype("uint8"); a[S - 182:S - 166] = 245
    c.m["A"] = Image.fromarray(a); scallop(c, 24, 14); out.append(c.done())
    # 4 zasłona w kwiaty (PRL)
    c = Cloth(5)
    for x, y in spots(c.rng, 9, 250):
        t = c.rng.uniform(0, 6)
        for k in range(4):
            c.leaf("B", x, y, 165, t + k * 1.57 + .3, 200, .36)
        c.flower("R", x, y, 100, 255, 6, 60, turn=t)
    for x, y in spots(c.rng, 16, 150):
        c.flower("R", x, y, 26, 170, 5, 20)
    c.weave(); c.hem(); out.append(c.done())
    # 5 zasłona w pasy
    c = Cloth(6)
    for ch, a, b, v in (("R", 0, 120, 255), ("R", 200, 224, 230), ("B", 250, 330, 220), ("R", 356, 380, 230), ("R", 512, 632, 255), ("R", 712, 736, 230), ("B", 762, 842, 220), ("R", 868, 892, 230)):
        ImageDraw.Draw(c.m[ch]).rectangle((a, 0, b, S), fill=v)
    c.weave(); c.hem(); out.append(c.done())
    # 6 koła z lat 70.
    c = Cloth(7)
    for j in range(3):
        for i in range(4):
            x, y = (i + .5) * 256, (j + .5) * 256
            for ch, r, v in (("R", 118, 255), ("B", 118, 0), ("R", 88, 0), ("B", 88, 255), ("R", 56, 255), ("B", 56, 0), ("R", 26, 0)):
                c.draw(ch, v, lambda d, x, y, v, r=r: d.rounded_rectangle((x - r, y - r, x + r, y + r), r * .75, fill=v), x, y)
    c.weave(); c.hem(); out.append(c.done())
    # 7 krata
    c = Cloth(8)
    y, x = np.mgrid[0:S, 0:S]
    band = lambda t, p, a, b: ((t % p >= a) & (t % p < b)).astype(float)
    r = .5 * band(x, 256, 0, 110) + .5 * band(y, 256, 0, 110)
    b = np.maximum(band(x, 256, 160, 180), band(y, 256, 160, 180))
    c.m["R"] = Image.fromarray((r * 255).astype("uint8")); c.m["B"] = Image.fromarray((b * 220).astype("uint8"))
    c.weave(); c.hem(); out.append(c.done())
    # 8 roleta w liście
    c = Cloth(9)
    for x, y in spots(c.rng, 13, 185):
        t = c.rng.uniform(0, 6.28)
        ch = c.rng.choice("RRB")
        for k in range(-3, 4):
            c.leaf(ch, x, y, 190 - 22 * abs(k), t + k * .42, 235, .20)
        c.line("G", [(x, y), (x + math.cos(t) * 180, y + math.sin(t) * 180)], 4, 96)
    c.weave(6)
    ImageDraw.Draw(c.m["G"]).rectangle((0, S - 26, S, S), fill=90); out.append(c.done())
    # 9 żaluzja pozioma: listewki 32 mm, szpary, sznurki
    c = Cloth(10)
    y = np.arange(S) % 32
    g = 100 + 80 * np.sin(np.clip(y / 26, 0, 1) * math.pi * .62)
    a = np.where(y < 26, 255, 34)
    a[S - 34:] = 255; g[S - 34:] = 150
    c.m["G"] = Image.fromarray(np.repeat(g[:, None], S, 1).astype("uint8")); c.m["A"] = Image.fromarray(np.repeat(a[:, None], S, 1).astype("uint8"))
    for x in (160, 672):
        for ch, v in (("A", 255), ("G", 90)):
            ImageDraw.Draw(c.m[ch]).rectangle((x, 0, x + 5, S), fill=v)
    out.append(c.done())
    # 10 roleta dzień-noc: pasy gęste i prześwitujące
    c = Cloth(11)
    y = np.arange(S) % 128
    a = np.where(y < 76, 250, 128); g = np.where(y < 76, 134, 118)
    a[S - 30:] = 255; g[S - 30:] = 95
    c.m["G"] = Image.fromarray(np.repeat(g[:, None], S, 1).astype("uint8")); c.m["A"] = Image.fromarray(np.repeat(a[:, None], S, 1).astype("uint8"))
    c.weave(7); out.append(c.done())
    # 11 gazety na taśmę (remont)
    c = Cloth(12)
    big = Image.new("RGBA", (S, S), (0, 0, 0, 255))
    rng = c.rng
    for j in range(3):
        for i in range(3):
            p = Image.new("RGBA", (400, 320), (0, rng.randint(132, 158), 0, 255)); d = ImageDraw.Draw(p)
            d.rectangle((24, 18, 376, 52), fill=(230, 128, 0, 255))
            for k in range(3):
                x0 = 24 + k * 120
                if k == rng.randint(0, 2):
                    d.rectangle((x0, 70, x0 + 108, 160), fill=(120, 110, 40, 255)); y0 = 172
                else:
                    y0 = 70
                for y in range(y0, 300, 12):
                    d.line((x0, y, x0 + rng.randint(70, 108), y), fill=(140, 124, 0, 255), width=5)
            p = p.rotate(rng.uniform(-7, 7), expand=True, resample=Image.BICUBIC)
            at = (i * 341 - 30 + rng.randint(-14, 14), j * 341 - 10)
            for dx in (0, -S, S):
                q = (at[0] + dx, at[1])
                if q[0] > -p.size[0] and q[0] < S:
                    big.paste(p, q, p)
    r, g, b, _ = big.split()
    c.m["R"], c.m["B"] = r, b; c.m["G"] = ImageChops.lighter(g, Image.new("L", (S, S), 60)); out.append(c.done())
    # 12 folia aluminiowa na upały
    c = Cloth(13)
    rg = np.random.default_rng(5); g = np.zeros((S, S))
    pts = rg.uniform(0, S, (220, 2)); val = rg.uniform(95, 175, 220)
    yy, xx = np.mgrid[0:S, 0:S]
    d1 = np.full((S, S), 1e9); own = np.zeros((S, S), int)
    for k, (px, py) in enumerate(pts):
        dx = np.abs(xx - px); dx = np.minimum(dx, S - dx); dy = np.abs(yy - py); dy = np.minimum(dy, S - dy)
        dd = np.hypot(dx, dy); w = dd < d1; d1[w] = dd[w]; own[w] = k
    ang = rg.uniform(0, 6.28, 220)
    g = val[own] + 34 * np.sin((xx * np.cos(ang[own]) + yy * np.sin(ang[own])) / 26)
    c.m["G"] = Image.fromarray(np.clip(ndimage.gaussian_filter(g, 3), 20, 255).astype("uint8")); out.append(c.done())
    # 13 szkło ornamentowe (łazienka, drzwi): kropelki
    c = Cloth(14)
    n = rg.normal(0, 1, (S, S)); n = ndimage.gaussian_filter(n, 9, mode="wrap") - ndimage.gaussian_filter(n, 22, mode="wrap")
    n = n / n.std()
    c.m["G"] = Image.fromarray(np.clip(128 + 46 * n, 0, 255).astype("uint8"))
    gx = np.roll(n, 4, 1) - np.roll(n, -4, 1); gy = np.roll(n, 4, 0) - np.roll(n, -4, 0)
    c.m["R"] = Image.fromarray(np.clip(128 + 60 * gx, 0, 255).astype("uint8")); c.m["B"] = Image.fromarray(np.clip(128 + 60 * gy, 0, 255).astype("uint8"))
    out.append(c.done())
    # 14 lamele pionowe
    c = Cloth(15)
    x = np.arange(S) % 128
    g = 88 + 78 * np.clip(x / 104, 0, 1); a = np.where(x < 104, 252, 46)
    c.m["G"] = Image.fromarray(np.repeat(g[None], S, 0).astype("uint8")); c.m["A"] = Image.fromarray(np.repeat(a[None], S, 0).astype("uint8"))
    c.weave(6); out.append(c.done())
    # 15 panterka
    c = Cloth(16)
    for x, y in spots(c.rng, 70, 88):
        r = c.rng.uniform(26, 40); t = c.rng.uniform(0, 6.28)
        c.draw("B", 210, lambda d, x, y, v, r=r: d.ellipse((x - r * .7, y - r * .6, x + r * .7, y + r * .6), fill=v), x, y)
        for k in range(3):
            a0 = t + k * 2.1; l = c.rng.uniform(1.0, 1.7)
            c.draw("R", 255, lambda d, x, y, v, a0=a0, l=l, r=r: d.arc((x - r, y - r * .86, x + r, y + r * .86), math.degrees(a0), math.degrees(a0 + l), fill=v, width=15), x, y)
    c.weave(14, 5); c.hem(); out.append(c.done())
    pack(out, CLOTH).save(OUT / "okna_tkaniny.png", optimize=True)


if __name__ == "__main__":
    src = Path(sys.argv[1])
    what = sys.argv[2:] or ["pokoje", "parapet", "tkaniny"]
    if "pokoje" in what:
        rooms(src)
    if "parapet" in what:
        sills(src)
    if "tkaniny" in what:
        cloths()
