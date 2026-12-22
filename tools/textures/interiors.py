"""Tekstury wnętrz domów ze zleceń -> assets/textures/wnetrza/<nazwa>.jpg + <nazwa>_n.jpg i materiały .tres.

    python tools/textures/interiors.py      potem import w Godocie

Wzory są rysowane kodem i łączą się na brzegach. Gdy w nowe_assety/gemini/ leży <nazwa>.png (prompty:
TEKSTURY_ZLECENIA.md), obraz zastępuje rysowany wzór. Siatka z walkin.py ma UV w metrach, a materiał
powtarza teksturę co `size` metrów.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
from prepare import smooth, wrap

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "nowe_assety" / "gemini"
OUT = ROOT / "assets" / "textures" / "wnetrza"
MAT = ROOT / "scenes" / "houses" / "materials" / "zlecenia"
N = 1024
rng = np.random.default_rng(7)


def noise(sx, sy=None, seed=0):
    """Szum bez szwu, 0..1; sx, sy = wielkość plam w pikselach."""
    sy = sy or sx
    w = np.random.default_rng(seed).standard_normal((N, N))
    f = np.fft.rfft2(w)
    fy, fx = np.fft.fftfreq(N)[:, None], np.fft.rfftfreq(N)[None]
    a = np.fft.irfft2(f * np.exp(-2 * np.pi ** 2 * ((fx * sx) ** 2 + (fy * sy) ** 2)), s=(N, N))
    a = (a - a.mean()) / a.std()
    return np.clip(.5 + a * .22, 0, 1)


def fbm(s, seed=0):
    return sum(noise(s / 2 ** i, seed=seed + i) * .5 ** i for i in range(4)) / 1.875


def rgb(h, c):
    return h[..., None] * np.array(c, float)[None, None]


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t


Y, X = np.mgrid[0:N, 0:N] / N


def cells(nx, ny, off=0.0):
    """Siatka komórek (off = przesunięcie co drugiego rzędu): numer komórki i odległość od brzegu w ułamku obrazu."""
    r = np.floor(Y * ny)
    x = X * nx + (r % 2) * off
    c = np.floor(x) % nx
    fx, fy = x % 1, (Y * ny) % 1
    return (c + r * nx).astype(int), np.minimum(np.minimum(fx, 1 - fx) / nx, np.minimum(fy, 1 - fy) / ny)


def per(ids, seed):
    return np.random.default_rng(seed).random(ids.max() + 1)[ids]


def wood(ids, seed, vertical=False):
    """Słoje różne w każdej desce (ids)."""
    a, b = noise(90, 2.2, seed), noise(160, 5, seed + 1)
    k = np.random.default_rng(seed).integers(0, N, ids.max() + 1)
    yy, xx = (np.mgrid[0:N, 0:N])
    a = a[(yy + k[ids]) % N, (xx + k[ids] * 3) % N]
    b = b[(yy + k[ids] * 5) % N, (xx + k[ids] * 7) % N]
    return .55 * a + .45 * b


def boards(nx, ny, base, dark, seed, gap=.0012, vary=.30, off=.5):
    ids, e = cells(nx, ny, off)
    g = wood(ids, seed)
    c = mix(rgb(np.ones((N, N)), dark), rgb(np.ones((N, N)), base), np.clip(g * 1.5 - .25, 0, 1))
    c = c * (1 - vary / 2 + vary * per(ids, seed + 9))[..., None]
    s = np.clip(e / gap, 0, 1)
    return c * (.35 + .65 * s)[..., None], .75 * np.clip(e / (gap * 2.5), 0, 1) + .12 * g


def tiles(nx, ny, cols, grout, seed, off=0.0, gap=.004, gloss=.05, pick=None):
    ids, e = cells(nx, ny, off)
    v = per(ids, seed)
    if pick is not None:
        i = pick(np.floor(X * nx), np.floor(Y * ny)).astype(int)
    else:
        i = (v * len(cols)).astype(int) % len(cols)
    c = np.array(cols, float)[i]
    c = c * (1 - gloss + 2 * gloss * per(ids, seed + 3))[..., None] * (.94 + .12 * fbm(90, seed))[..., None]
    s = np.clip((e - gap * .5) / (gap * .35), 0, 1)
    return mix(rgb(.85 + .3 * fbm(20, seed + 5), grout), c, s), np.clip((e - gap * .4) / (gap * 1.4), 0, 1)


def stamp(draw, size=N):
    """Rysunek (PIL, 2x) z powtórzeniem przez krawędzie: draw(d, ox, oy)."""
    im = Image.new("RGBA", (size * 2, size * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for ox in (-size * 2, 0, size * 2):
        for oy in (-size * 2, 0, size * 2):
            draw(d, ox, oy)
    return np.asarray(im.resize((size, size), Image.LANCZOS), float) / 255


def over(c, img):
    return mix(c, img[..., :3], img[..., 3])


# --- wzory: zwracają (kolor 0..1 sRGB, wysokość 0..1) ---
def tapeta_ona():
    c = rgb(.97 + .05 * fbm(60, 1), (.93, .80, .80))
    r = np.random.default_rng(3)

    def rose(d, x, y, s, a):
        for q in (a, a + 2.4, a + 4.1):     # liście
            lx, ly = x + np.cos(q) * s * 1.35, y + np.sin(q) * s * 1.35
            p = []
            for t in np.linspace(0, 2 * np.pi, 16):
                u, v = np.cos(t) * s * .75, np.sin(t) * s * .32
                p.append((lx + u * np.cos(q) - v * np.sin(q), ly + u * np.sin(q) + v * np.cos(q)))
            d.polygon(p, fill=(132, 150, 118, 255))
            d.line([(x + np.cos(q) * s * .8, y + np.sin(q) * s * .8), (x + np.cos(q) * s * 2, y + np.sin(q) * s * 2)], fill=(104, 124, 94, 255), width=4)
        for i, k in enumerate((1.0, .80, .58, .36, .17)):
            col = [(196, 98, 112), (214, 122, 134), (228, 148, 156), (204, 104, 118), (170, 72, 90)][i]
            for j in range(5):
                q = a + i * .7 + j * 2 * np.pi / 5
                px, py = x + np.cos(q) * s * k * .42, y + np.sin(q) * s * k * .42
                rr = s * k * .62
                d.ellipse([px - rr, py - rr, px + rr, py + rr], fill=col + (255,), outline=(178, 84, 100, 255), width=3)
    P = [(.25, .22, 92, .3), (.75, .72, 92, 1.9), (.77, .20, 54, .9), (.23, .74, 54, 2.7), (.5, .47, 40, 4.0), (.02, .48, 40, 1.0)]

    def draw(d, ox, oy):
        for x, y, s, a in P:
            rose(d, x * 2 * N + ox, y * 2 * N + oy, s, a)
        for i in range(8):
            x, y = (i % 4) * .25 + .125, (i // 4) * .5 + (.02 if i % 2 else .27)
            q = 9
            d.ellipse([x * 2 * N + ox - q, y * 2 * N + oy - q, x * 2 * N + ox + q, y * 2 * N + oy + q], fill=(208, 150, 156, 255))
    im = stamp(draw)
    return over(c, im), .5 + .12 * im[..., 3] + .1 * fbm(6, 4)


def tapeta_on():
    c = rgb(.92 + .14 * fbm(50, 11), (.19, .27, .37))
    f = (X * 4) % 1
    wide = ((f > .08) & (f < .46)).astype(float)
    c = mix(c, rgb(np.ones((N, N)), (.15, .215, .30)), wide * .9)
    for q in (.04, .50):
        c = mix(c, rgb(np.ones((N, N)), (.62, .50, .30)), np.clip(1 - np.abs(f - q) / .009, 0, 1) * .85)
    w = noise(1.4, 26, 12)
    return c * (.92 + .16 * w)[..., None], .5 + .2 * w


def tynk(seed=21):
    h = fbm(14, seed) * .6 + fbm(120, seed + 5) * .4
    return rgb(.93 + .13 * (h - .5), (1, 1, 1)), h * .5


def tynk_zewn():
    a = np.asarray(Image.open(SRC / "sciana_tynk.png").convert("L").resize((N, N), Image.LANCZOS), float) / 255
    a, _, _ = wrap(a)
    b, _, _ = wrap(a.T)
    a = np.asarray(Image.fromarray(b.T.astype("f4")).resize((N, N), Image.LANCZOS), float)
    a /= smooth(a, 170)
    a /= a.mean()
    return rgb(np.clip(.90 + (a - 1) * .8, 0, 1), (1, 1, 1)), np.clip(a * .5, 0, 1)


def beton():
    a, b = fbm(150, 31), fbm(9, 32)
    c = rgb(.75 + .35 * a + .10 * (b - .5), (.56, .55, .53))
    oil = np.clip((noise(70, seed=35) - .66) * 6, 0, 1)
    c = mix(c, rgb(np.ones((N, N)), (.26, .25, .25)), oil * .55)

    def crack(d, ox, oy):
        r = np.random.default_rng(5)
        for k in range(4):
            p = r.random(2) * 2 * N
            q = r.random() * 6.3
            pts = [tuple(p + (ox, oy))]
            for i in range(26):
                q += r.normal() * .5
                p = p + np.array((np.cos(q), np.sin(q))) * 26
                pts.append(tuple(p + (ox, oy)))
            d.line(pts, fill=(60, 58, 56, 210), width=4)
    im = stamp(crack)
    return over(c, im), .5 * b + .3 - .3 * im[..., 3]


def wykladzina():
    a, b = noise(1.6, seed=41), fbm(70, 42)
    return rgb(.62 + .5 * a + .22 * (b - .5), (.60, .55, .49)), a


def blat():
    a = noise(2.4, seed=51)
    c = rgb(.9 + .2 * fbm(80, 52), (.30, .29, .28))
    for t, col, s in ((.70, (.66, .62, .56), 53), (.74, (.10, .10, .10), 54), (.76, (.80, .78, .74), 55)):
        c = mix(c, rgb(np.ones((N, N)), col), np.clip((noise(3.2, seed=s) - t) * 14, 0, 1))
    return c, a * .06 + .5


def drewno(base, dark, seed):
    """Lite drewno, słoje wzdłuż osi V."""
    ids = np.zeros((N, N), int)
    g = wood(ids, seed).T
    wave = noise(26, 300, seed + 4)
    ring = .5 + .5 * np.sin((X * 9 + wave * 3.2) * 2 * np.pi)
    ring = np.where(np.abs(wave) >= 0, ring, 0)
    k = np.clip(g * 1.1 - .1 + .30 * (ring - .5), 0, 1)
    return mix(rgb(np.ones((N, N)), dark), rgb(np.ones((N, N)), base), k), g * .25 + .3


def patchwork():
    """Azulejos nad blatem: 4 x 4 płytki, wzór w każdej."""
    c, h = tiles(4, 4, [(.93, .91, .85)], (.72, .69, .63), 61, gap=.005)

    def draw(d, ox, oy):
        s = 2 * N / 4
        for i in range(4):
            for j in range(4):
                cx, cy = (i + .5) * s + ox, (j + .5) * s + oy
                blue, sand = (62, 92, 128, 255), (198, 146, 82, 255)
                a, b = (blue, sand) if (i + j) % 2 else (sand, blue)
                for q in range(4):
                    t = q * np.pi / 2 + np.pi / 4
                    p = [(cx + np.cos(t + e) * r * s, cy + np.sin(t + e) * r * s) for e, r in ((0, .52), (.32, .26), (0, .12), (-.32, .26))]
                    d.polygon(p, fill=a)
                    t += np.pi / 4
                    ex, ey, rr = cx + np.cos(t) * .30 * s, cy + np.sin(t) * .30 * s, .055 * s
                    d.ellipse([ex - rr, ey - rr, ex + rr, ey + rr], fill=b)
                d.ellipse([cx - .085 * s, cy - .085 * s, cx + .085 * s, cy + .085 * s], fill=b)
    im = stamp(draw)
    im[..., 3] *= np.clip((h - .5) * 4, 0, 1)
    return over(c, im * np.array([1, 1, 1, .92])), h


def szachownica():
    return tiles(4, 4, [(.86, .82, .74), (.50, .33, .26)], (.55, .51, .46), 71, pick=lambda x, y: (x + y) % 2)


def tkanina():
    """Tkanina obiciowa: splot i miękkie nierówności; kolor nadaje materiał."""
    k = 96
    a = .5 + .5 * np.sin(X * k * 2 * np.pi) * np.where((np.floor(Y * k) % 2) > 0, 1, -1)
    b = .5 + .5 * np.sin(Y * k * 2 * np.pi)
    h = .45 * a + .35 * b + .20 * noise(3, seed=121)
    return rgb(.80 + .13 * h + .16 * (fbm(120, 122) - .5) + .08 * (noise(1.5, seed=126) - .5), (1, 1, 1)), h


def skora():
    """Skóra: ziarno i zagniecenia, jasna - kolor nadaje materiał."""
    g = np.abs(noise(6, seed=131) - .5) * 2
    z = np.abs(noise(70, 24, 132) - .5) * 2
    h = np.clip(g * 1.6, 0, 1) * .6 + np.clip(z * 3, 0, 1) * .4
    return rgb(.66 + .24 * h + .22 * (fbm(150, 133) - .5), (1, 1, 1)), h


def blacha():
    """Szczotkowany metal / lakier z drobnymi rysami, prawie biały."""
    a = noise(120, .8, 141)
    return rgb(.88 + .10 * (a - .5) + .08 * (fbm(200, 142) - .5), (1, 1, 1)), a * .2 + .4


def tapeta_retro():
    """Tapeta babci: brązowo-musztardowe koła z lat siedemdziesiątych, trochę zaplamiona."""
    c = rgb(np.ones((N, N)), (.80, .70, .50))
    for ox, oy in ((0, 0), (.5, .5)):
        x, y = (X * 3 + ox) % 1 - .5, (Y * 3 + oy) % 1 - .5
        r = np.hypot(x, y)
        for lo, hi, col in ((0, .10, (.62, .36, .16)), (.15, .22, (.74, .50, .18)), (.27, .33, (.50, .34, .20))):
            c = mix(c, rgb(np.ones((N, N)), col), np.clip(np.minimum(r - lo, hi - r) * 160 + .5, 0, 1) * (.85 if lo else 1))
    h = noise(3, seed=151)
    c = c * (.92 + .12 * fbm(170, 152))[..., None] * (.97 + .06 * h)[..., None]
    return mix(c, rgb(np.ones((N, N)), (.62, .52, .36)), np.clip((fbm(130, 156) - .60) * 3, 0, .35)), h * .3 + .4


def linoleum():
    """Stare linoleum w kuchni: beżowe romby, wytarte przejścia."""
    a, b = (X * 8 + Y * 8) % 1, (X * 8 - Y * 8) % 1
    e = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b))
    k = ((np.floor(X * 8 + Y * 8) + np.floor(X * 8 - Y * 8)) % 2)
    c = mix(rgb(np.ones((N, N)), (.74, .66, .50)), rgb(np.ones((N, N)), (.52, .58, .46)), k)
    c = mix(rgb(np.ones((N, N)), (.40, .34, .26)), c, np.clip(e * 22, 0, 1))
    w = fbm(200, 161)
    return mix(c * (.92 + .12 * noise(4, seed=165))[..., None], rgb(np.ones((N, N)), (.66, .60, .50)), np.clip((w - .5) * 3, 0, .6)), w * .2 + np.clip(e * 12, 0, .3)


# nazwa: (rozmiar w metrach, wzór, wypukłość, szorstkość)
TEX = {
    "podloga_parkiet": (2.0, lambda: boards(2, 14, (.66, .45, .27), (.40, .24, .13), 81), .8, .45),
    "podloga_panele": (2.2, lambda: boards(2, 11, (.77, .66, .52), (.58, .46, .34), 85), .7, .5),
    "podloga_stara": (1.8, lambda: boards(1, 12, (.50, .34, .21), (.26, .16, .10), 88, .0025, .45), 1.4, .75),
    "plytki_szachownica": (1.6, szachownica, .7, .28),
    "plytki_metro": (.9, lambda: tiles(3, 9, [(.93, .93, .91)], (.70, .69, .66), 91, .5, .006, .02), .8, .18),
    "plytki_szare": (1.8, lambda: tiles(3, 3, [(.62, .62, .61), (.58, .58, .575)], (.40, .40, .39), 95, 0, .0035, .05), .6, .4),
    "plytki_wzor": (.6, patchwork, .7, .22),
    "tapeta_ona": (1.1, tapeta_ona, .35, .9),
    "tapeta_retro": (1.2, tapeta_retro, .35, .92),
    "linoleum": (1.6, linoleum, .4, .5),
    "tapeta_on": (.9, tapeta_on, .35, .85),
    "tynk_gladki": (2.4, tynk, .30, .92),
    "tynk_zewn": (3.2, tynk_zewn, .9, .95),
    "beton_garaz": (2.6, beton, .5, .85),
    "wykladzina": (.9, wykladzina, 1.0, 1.0),
    "blat_kamien": (1.0, blat, .1, .25),
    "tkanina": (.5, tkanina, .5, .95),
    "skora": (.8, skora, .5, .5),
    "blacha": (1.0, blacha, .15, .35),
    "drewno_jasne": (1.2, lambda: drewno((.76, .58, .38), (.56, .39, .23), 101), .4, .55),
    "drewno_ciemne": (1.2, lambda: drewno((.42, .27, .17), (.24, .14, .08), 105), .4, .5),
}
# materiał: (tekstura albo None, kolor, szorstkość albo None, metaliczność)
MATS = {k: (k, (1, 1, 1), None, 0) for k in TEX if not k.startswith("tynk")}
MATS |= {
    "sciana_krem": ("tynk_gladki", (.95, .90, .80), None, 0), "sciana_biala": ("tynk_gladki", (.96, .95, .92), None, 0),
    "sciana_roz": ("tynk_gladki", (.93, .76, .74), None, 0), "sciana_granat": ("tynk_gladki", (.30, .42, .55), None, 0),
    "sciana_mieta": ("tynk_gladki", (.72, .85, .78), None, 0), "sciana_morela": ("tynk_gladki", (.96, .80, .64), None, 0),
    "sciana_zielen": ("tynk_gladki", (.60, .68, .56), None, 0), "sufit": ("tynk_gladki", (.97, .96, .94), None, 0),
    "elewacja_roz": ("tynk_zewn", (.95, .72, .70), None, 0), "elewacja_granat": ("tynk_zewn", (.36, .48, .62), None, 0),
    "elewacja_biala": ("tynk_zewn", (.97, .96, .93), None, 0), "elewacja_krem": ("tynk_zewn", (.90, .82, .66), None, 0),
    "stolarka_biala": (None, (.90, .89, .86), .45, 0), "listwa_biala": (None, (.93, .92, .89), .5, 0),
    "front_kremowy": (None, (.86, .82, .72), .4, 0), "front_granat": (None, (.20, .29, .38), .4, 0),
    "ceramika": (None, (.95, .95, .94), .12, 0), "chrom": (None, (.80, .81, .82), .2, .6),
    "stal": (None, (.55, .56, .57), .35, .7), "czarny": (None, (.05, .05, .055), .3, 0),
    "grzejnik": (None, (.92, .91, .88), .35, 0), "tasma": (None, (.93, .74, .10), .6, 0),
    # meble (tools/furniture/build.py)
    "tk_roz": ("tkanina", (.86, .52, .54), None, 0), "tk_granat": ("tkanina", (.20, .30, .42), None, 0),
    "tk_krem": ("tkanina", (.93, .86, .73), None, 0), "tk_zielen": ("tkanina", (.34, .46, .33), None, 0),
    "tk_szary": ("tkanina", (.50, .51, .53), None, 0), "tk_musztarda": ("tkanina", (.84, .61, .22), None, 0),
    "tk_bordo": ("tkanina", (.50, .15, .17), None, 0), "tk_biel": ("tkanina", (.97, .96, .93), None, 0),
    "sk_czarna": ("skora", (.19, .17, .16), None, 0), "sk_braz": ("skora", (.52, .29, .16), None, 0),
    "bl_mieta": (None, (.56, .77, .70), .28, 0), "bl_biala": (None, (.95, .95, .94), .32, 0),
    "bl_czarna": (None, (.13, .13, .14), .35, .2), "bl_czerwona": (None, (.72, .14, .12), .28, 0),
    "bl_niebieska": (None, (.18, .36, .60), .3, 0), "zloto": (None, (1.0, .78, .36), .28, .45),
    "drewno_biale": (None, (.93, .91, .86), .5, 0), "drewno_mahon": ("drewno_ciemne", (1.0, .62, .48), .28, 0),
    "ekran": (None, (.02, .025, .035), .08, .2), "papier": (None, (.93, .89, .78), .9, 0),
    "karton": (None, (.72, .52, .32), .9, 0), "woda": (None, (.25, .60, .72), .08, 0),
    "skora_twarz": (None, (.93, .70, .56), .7, 0), "zolty": (None, (.93, .72, .16), .5, 0), "pomarancz": (None, (.92, .42, .10), .5, 0),
    "guma": (None, (.09, .09, .10), .9, 0),
}


def save_mats():
    MAT.mkdir(parents=True, exist_ok=True)
    for name, (tex, c, rough, metal) in MATS.items():
        r = rough if rough is not None else TEX[tex][3]
        ext = body = ""
        if tex:
            base = f"res://assets/textures/wnetrza/{tex}"
            ext = f'[ext_resource type="Texture2D" path="{base}.jpg" id="1"]\n[ext_resource type="Texture2D" path="{base}_n.png" id="2"]\n\n'
            k = 1 / TEX[tex][0]
            body = f'albedo_texture = ExtResource("1")\nnormal_enabled = true\nnormal_texture = ExtResource("2")\nuv1_scale = Vector3({k:.5g}, {k:.5g}, 1)\ntexture_filter = 5\n'
        (MAT / f"{name}.tres").write_text(
            f'[gd_resource type="StandardMaterial3D" format=3]\n\n{ext}[resource]\nresource_name = "{name}"\nalbedo_color = Color({c[0]}, {c[1]}, {c[2]}, 1)\n'
            f'roughness = {r}\nmetallic = {metal}\n{body}', encoding="utf8", newline="\n")


    # materiały specjalne
    head = '[gd_resource type="StandardMaterial3D" format=3]\n\n'
    sp = {"szyba": "transparency = 1\ncull_mode = 2\nalbedo_color = Color(0.72, 0.84, 0.90, 0.16)\nroughness = 0.04\nmetallic_specular = 0.8\n",
          "klosz": "albedo_color = Color(1, 0.93, 0.80, 1)\nemission_enabled = true\nemission = Color(1, 0.82, 0.58, 1)\nemission_energy_multiplier = 1.8\n",
          "abazur": "cull_mode = 2\nalbedo_color = Color(0.90, 0.80, 0.64, 1)\nroughness = 0.9\nemission_enabled = true\nemission = Color(0.85, 0.55, 0.28, 1)\nemission_energy_multiplier = 0.35\n",
          "lustro": "albedo_color = Color(0.62, 0.70, 0.74, 1)\nroughness = 0.08\nmetallic = 0.35\n",
          "slad_po_obrazie": "transparency = 1\nalbedo_color = Color(1, 0.99, 0.95, 0.30)\nroughness = 0.9\n"}
    for name, body in sp.items():
        (MAT / f"{name}.tres").write_text(head + f'[resource]\nresource_name = "{name}"\n' + body, encoding="utf8", newline="\n")
    for name in ATLASES:
        (MAT / f"{name}.tres").write_text(head.replace("format", "load_steps=2 format") + f'[ext_resource type="Texture2D" path="res://assets/textures/wnetrza/{name}.png" id="1"]\n\n'
            f'[resource]\nresource_name = "{name}"\ntransparency = 2\nalpha_scissor_threshold = 0.5\nalbedo_texture = ExtResource("1")\nroughness = 0.8\n', encoding="utf8", newline="\n")


ATLASES = ["naklejki"]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    only = sys.argv[1:]
    for name, (size, make, relief, _) in TEX.items():
        if only and name not in only:
            continue
        p = SRC / f"{name}.png"
        if p.exists():
            im = np.asarray(Image.open(p).convert("RGB"), float) / 255
            _, ph, _ = wrap(im.mean(2)[:, :])
            c = np.asarray(Image.open(p).convert("RGB").resize((N, N), Image.LANCZOS), float) / 255
            h = c.mean(2)
        else:
            c, h = make()
        h = smooth(h, 1.0)
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 3 * relief
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3 * relief
        n = np.stack([-gx, gy, np.ones_like(h)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype("u1")).save(OUT / f"{name}.jpg", quality=92)
        Image.fromarray((n * 127.5 + 127.5).astype("u1")).resize((512, 512), Image.LANCZOS).save(OUT / f"{name}_n.png")
        print(name)
    save_mats()


if __name__ == "__main__":
    main()
