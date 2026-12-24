"""Narzędzia do rysowania oklein busa: układ arkusza, napisy, wzory, marki. Projekty: designs.py, uruchamianie: make.py.

ARKUSZ 2560 x 4860 px, 753 px = 1 jednostka modelu (shaders/player_van.gdshader, wrap_uv):
    bok lewy 0, bok prawy 1208, góra 2416 (wys. 1236), przód 3652 (x 0..1235), tył 3652 (x 1300..2535)
Bok rysujemy ZAWSZE przodem w lewo; prawy sam się odbija (napisy zostają czytelne). Na boku:
    kabina x 90..956 (okno 361..866 x 248..565), paka x 964..2507, y 45..994,
    nadkola: środki (535, 1039) r 300 i (1754, 1039) r 300 - wolne pole na pace: y 45..740.
Przód: grill y 740..950, szyba 250..610, czoło paki y 45..170. Tył: klapa x 208..1026, y 143..885.
Góra (przód w lewo): maska x 105..271, dach kabiny 527..828, dach paki 964..2507; środek y 618.
"""
import math
import random
from pathlib import Path

from PIL import ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ART = HERE / "art"
W, H, TOP, END = 2560, 1208, 1236, 1235
SHEET = (2560, 4860)
FONT = {"plakat": "AlfaSlabOne-Regular", "pismo": "Lobster-Regular", "wysoki": "BebasNeue-Regular", "komiks": "Bangers-Regular",
        "wojsko": "BlackOpsOne-Regular", "pedzel": "CaveatBrush-Regular", "gruby": "TitanOne-Regular", "szablon": "SairaStencilOne-Regular",
        "retro": "Limelight-Regular", "neon": "Monoton-Regular", "maszyna": "SpecialElite-Regular"}
INK, CREAM, WHITE = "#18100f", "#fff4dc", "#ffffff"
_defs, _n = [], [0]
LIMIT = [0]        # najszerszy dozwolony napis (tył: szyny klapy, przód: ramka paki); 0 = bez granicy


def font_file(name):
    return ROOT / "tools/textures/fonts" / f"{FONT[name]}.ttf"


def width(text, font, size):
    return ImageFont.truetype(str(font_file(font)), 200).getlength(text) * size / 200


def fit(text, font, w, top=9999):
    """Rozmiar pisma, przy którym napis ma szerokość w (najwyżej top)."""
    return min(top, 200 * w / width(text, font, 200))


def _id():
    _n[0] += 1
    return f"d{_n[0]}"


def define(svg):
    i = _id(); _defs.append(svg.replace("ID", i)); return f"url(#{i})"


def take_defs():
    out = "".join(_defs); _defs.clear(); return out


def grad(*stops, a=90):
    """Przejście kolorów: ("#fff", "#000") albo z miejscami (("#fff", 0), ("#f00", .3)); a = kąt (90 = z góry na dół)."""
    r = math.radians(a); x, y = math.cos(r) / 2, math.sin(r) / 2
    st = [(s, i / (len(stops) - 1)) if isinstance(s, str) else s for i, s in enumerate(stops)]
    return define(f'<linearGradient id="ID" x1="{.5-x:.3f}" y1="{.5-y:.3f}" x2="{.5+x:.3f}" y2="{.5+y:.3f}">' +
                  "".join(f'<stop offset="{o}" stop-color="{c}"/>' for c, o in st) + "</linearGradient>")


def glow(*stops):
    st = [(s, i / (len(stops) - 1)) if isinstance(s, str) else s for i, s in enumerate(stops)]
    return define('<radialGradient id="ID">' + "".join(f'<stop offset="{o}" stop-color="{c[:7]}" stop-opacity="{int(c[7:9], 16) / 255 if len(c) > 7 else 1}"/>' for c, o in st) + "</radialGradient>")


def dots(color, step=22, r=6, rot=30):
    return define(f'<pattern id="ID" width="{step}" height="{step}" patternUnits="userSpaceOnUse" patternTransform="rotate({rot})"><circle cx="{step/2}" cy="{step/2}" r="{r}" fill="{color}"/></pattern>')


def stripes(c0, c1, w=40, rot=45):
    return define(f'<pattern id="ID" width="{2*w}" height="{2*w}" patternUnits="userSpaceOnUse" patternTransform="rotate({rot})"><rect width="{2*w}" height="{2*w}" fill="{c0}"/><rect width="{w}" height="{2*w}" fill="{c1}"/></pattern>')


def fade(color, w, h, a=90, k=1.0):
    """Raster: kropki malejące w jedną stronę (nadruk komiksowy)."""
    step, out = 26, []
    r = math.radians(a)
    for j in range(int(h / step * 1.16) + 1):
        for i in range(int(w / step) + 1):
            x, y = (i + .5 * (j % 2)) * step, j * step * .866
            t = (math.cos(r) * x / w + math.sin(r) * y / h)
            t = t if a < 180 else 1 + t
            q = step * .62 * max(0, t) * k
            if q > 1.5:
                out.append(f"M{x-q:.0f} {y:.0f}a{q:.1f} {q:.1f} 0 1 0 {2*q:.1f} 0a{q:.1f} {q:.1f} 0 1 0 {-2*q:.1f} 0")
    return f'<path d="{"".join(out)}" fill="{color}"/>'


# --- figury ---------------------------------------------------------------------------------------------------------------------

def rect(x, y, w, h, f, r=0, st=None, sw=0, extra=""):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}"' + (f' stroke="{st}" stroke-width="{sw}"' if st else "") + f' {extra}/>'


def poly(pts, f, st=None, sw=0, extra=""):
    return f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in pts)}" fill="{f}"' + (f' stroke="{st}" stroke-width="{sw}" stroke-linejoin="round"' if st else "") + f' {extra}/>'


def path(d, f="none", st=None, sw=0, extra=""):
    return f'<path d="{d}" fill="{f}"' + (f' stroke="{st}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"' if st else "") + f' {extra}/>'


def circ(x, y, r, f, st=None, sw=0, extra=""):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}"' + (f' stroke="{st}" stroke-width="{sw}"' if st else "") + f' {extra}/>'


def g(svg, x=0, y=0, rot=0, s=1.0, skew=0, extra=""):
    return f'<g transform="translate({x} {y}) rotate({rot}) scale({s}) skewX({-skew})" {extra}>{svg}</g>'


def clip(svg, shape):
    i = define(f'<clipPath id="ID">{shape}</clipPath>'); return f'<g clip-path="{i}">{svg}</g>'


def star(r, f, st=None, sw=0, n=5, k=.45):
    return poly([((r if i % 2 == 0 else r * k) * math.sin(math.pi * i / n), -(r if i % 2 == 0 else r * k) * math.cos(math.pi * i / n)) for i in range(2 * n)], f, st, sw)


def rays(cx, cy, r, n, f, a0=0.0):
    out = ""
    for i in range(n):
        a, b = math.tau * i / n + a0, math.tau * (i + .5) / n + a0
        out += f"M{cx} {cy}L{cx+r*math.cos(a):.0f} {cy+r*math.sin(a):.0f}L{cx+r*math.cos(b):.0f} {cy+r*math.sin(b):.0f}Z"
    return path(out, f)


def text(t, size, font="gruby", fill=WHITE, lines=(), deep=None, skew=0, gap=0, anchor="middle", extra=""):
    """Napis ze środkiem w (0, 0). lines: obrysy od najszerszego [(szerokość, kolor)], deep: bok liter (dx, dy, kolor)."""
    if LIMIT[0]:
        k = min(1.0, LIMIT[0] / (width(t, font, size) + gap * len(t) + max([w for w, _ in lines], default=0)))
        size, gap, lines = size * k, gap * k, [(w * k, c) for w, c in lines]
    t = t.replace("&", "&amp;")
    a = f'font-family="{font}" font-size="{size:.1f}" text-anchor="{anchor}" y="{size*.35:.1f}" letter-spacing="{gap}" {extra}'
    out = ""
    w0 = max([w for w, _ in lines], default=0)
    if deep:
        dx, dy, c = deep; n = max(2, int(max(abs(dx), abs(dy)) / 3))
        for i in range(n, 0, -1):
            out += f'<text {a} transform="translate({dx*i/n:.1f} {dy*i/n:.1f})" fill="{c}" stroke="{c}" stroke-width="{w0}" stroke-linejoin="round">{t}</text>'
    for w, c in lines:
        out += f'<text {a} fill="{c}" stroke="{c}" stroke-width="{w}" stroke-linejoin="round">{t}</text>'
    out += f'<text {a} fill="{fill}">{t}</text>'
    if lines and size >= 84 and fill != INK:      # światło: jaśniejsza góra liter, cień przy dole i cienki błysk na krawędzi
        k = define(f'<linearGradient id="ID" gradientUnits="userSpaceOnUse" x1="0" y1="{-size*.40:.0f}" x2="0" y2="{size*.40:.0f}"><stop offset="0" stop-color="#fff" stop-opacity=".62"/><stop offset=".46" stop-color="#fff" stop-opacity=".10"/>'
                   f'<stop offset=".50" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".26"/></linearGradient>')
        m = define(f'<clipPath id="ID"><text {a}>{t}</text></clipPath>')
        out += f'<text {a} fill="{k}">{t}</text><g clip-path="{m}"><text {a} fill="none" stroke="#fff" stroke-opacity=".75" stroke-width="{size*.045:.1f}" transform="translate(0 {size*.022:.1f})">{t}</text><text {a} fill="{fill}" transform="translate(0 {size*.030:.1f})">{t}</text><text {a} fill="{k}" transform="translate(0 {size*.030:.1f})">{t}</text></g>'
    return f'<g transform="skewX({-skew})">{out}</g>' if skew else out


def arc_text(t, size, font, fill, r, lines=(), up=True):
    """Napis po łuku o promieniu r; środek łuku w (0, r) dla up."""
    i = _id()
    _defs.append(f'<path id="{i}" d="M{-r} {r}A{r} {r} 0 0 1 {r} {r}"/>' if up else f'<path id="{i}" d="M{-r} {-r}A{r} {r} 0 0 0 {r} {-r}"/>')
    out = ""
    for w, c in list(lines) + [(0, fill)]:
        out += f'<text font-family="{font}" font-size="{size}" text-anchor="middle" fill="{c}" stroke="{c}" stroke-width="{w}" stroke-linejoin="round"><textPath href="#{i}" startOffset="50%">{t}</textPath></text>'
    return out


_size = {}


def img(name, h, flip=False, extra=""):
    """Postać z tools/liveries/art: środek dołu w (0, 0), wysokość h."""
    from PIL import Image
    if name not in _size:
        with Image.open(ART / f"{name}.png") as im:
            _size[name] = im.width / im.height
    w = h * _size[name]
    return f'<g transform="scale({-1 if flip else 1} 1)"><image href="file://{ART}/{name}.png" x="{-w/2:.1f}" y="{-h}" width="{w:.1f}" height="{h}" {extra}/></g>'


def aspect(name):
    img(name, 1); return _size[name]


class Side:
    """Bok auta. bg = tło (odbija się na prawym boku), put = rzecz, której nie wolno odbić (napis)."""

    def __init__(self, flip):
        self.flip, self.out, self.deco = flip, "", None

    def x(self, x):
        return W - x if self.flip else x

    def bg(self, svg):
        if self.deco:              # warstwa ozdób (polish.py) leży tuż nad tłem, pod resztą rysunku
            svg, self.deco = svg + self.deco(), None
        self.out += f'<g transform="translate({W} 0) scale(-1 1)">{svg}</g>' if self.flip else svg

    def put(self, x, y, svg, rot=0, s=1.0):
        self.out += g(svg, self.x(x), y, -rot if self.flip else rot, s)


# --- wspólne motywy ---------------------------------------------------------------------------------------------------------------

def sofa(c="#e8472b", dark="#a92a1c", light="#ff7d55", ink=INK, sw=12):
    """Kanapa w stylu ikon gry; środek dołu w (0, 0), szerokość 400, wysokość 210. Jednobarwna (c == light) = sam znak."""
    flat = c == light
    up = c if flat else grad(light, (c, .45), dark); arm = c if flat else grad(light, (c, .35), dark, a=70); seat = light if flat else grad("#ffb08c" if light == "#ff7d55" else light, (light, .35), c)
    out = path("M-140 -14v34M140 -14v34", st=ink, sw=26) + ("" if flat else path("M-140 -8v26M140 -8v26", st="#8a5a2e", sw=11))
    out += rect(-160, -205, 320, 150, up, 42, ink, sw) + path("M0 -198v90", st=ink, sw=sw * .6)
    if not flat:
        out += path("M-138 -178q12 -16 40 -16h56M34 -194h66q24 0 34 12", st="#ffd0b8" if light == "#ff7d55" else light, sw=8, extra='opacity=".85"')
        out += "".join(path(f"M{x-26} {y-8}Q{x} {y+4} {x+26} {y-8}M{x} {y+4}V{y+26}", st=dark, sw=5) + circ(x, y, 7, dark, ink, 3) for x, y in ((-80, -152), (80, -152)))
    out += rect(-150, -112, 150, 62, seat, 20, ink, sw) + rect(0, -112, 150, 62, seat, 20, ink, sw)
    if not flat:
        out += path("M-132 -98h70M18 -98h70", st="#ffffff", sw=6, extra='opacity=".5"')
    out += rect(-168, -62, 336, 52, dark, 14, ink, sw) + ("" if flat else path("M-126 -34H126", st=c, sw=5, extra='stroke-dasharray="14 12"'))
    out += rect(-200, -140, 66, 128, arm, 30, ink, sw) + rect(134, -140, 66, 128, arm, 30, ink, sw) + path("M-184 -108q4 -16 20 -16M150 -108q4 -16 20 -16", st=light, sw=8)
    return out if flat else out + "".join(circ(x, -106, 15, "none", dark, 5) for x in (-167, 167))


def palm(h, f, lean=.12, seed=1):
    r = random.Random(seed); tx, ty = h * lean, -h
    out = path(f"M{-h*.03} 0C{h*.0} {-h*.4} {tx-h*.05} {-h*.7} {tx-h*.012} {ty}L{tx+h*.012} {ty}C{tx} {-h*.7} {h*.06} {-h*.4} {h*.035} 0Z", f)
    for i, a in enumerate((-205, -165, -130, -95, -55, -18, 22)):
        a = math.radians(a + r.uniform(-7, 7)); L = h * r.uniform(.30, .40); ex, ey = tx + L * math.cos(a), ty + L * math.sin(a) * .7 + L * .28
        mx, my = tx + L * .55 * math.cos(a), ty + L * .7 * math.sin(a) - L * .16
        d = f"M{tx:.0f} {ty:.0f}Q{mx:.0f} {my:.0f} {ex:.0f} {ey:.0f}"
        n = 7                                            # ząbkowany spód liścia
        for k in range(n, 0, -1):
            t = k / n; q = lambda p0, p1, p2, t: (1 - t) ** 2 * p0 + 2 * t * (1 - t) * p1 + t * t * p2
            bx, by = q(tx, mx, ex, t), q(ty, my, ey, t); t2 = (k - .5) / n; cx, cy = q(tx, mx, ex, t2), q(ty, my, ey, t2)
            d += f"L{bx:.0f} {by + h*.055*(1-t*.5):.0f}L{cx:.0f} {cy+h*.012:.0f}"
        out += path(d + "Z", f)
    return out


def skyline(w, h, f, seed=1, win=None, lo=.35):
    r = random.Random(seed); x, out, lit = 0, "", ""
    while x < w:
        bw = r.randint(60, 150); bh = h * r.uniform(lo, 1)
        out += f"M{x} 0v{-bh:.0f}h{bw}v{bh:.0f}z"
        if r.random() < .35:
            out += f"M{x+bw/2-4:.0f} {-bh:.0f}v{-h*.16:.0f}h8v{h*.16:.0f}z"
        if win:
            for yy in range(int(-bh) + 22, -20, 34):
                for xx in range(x + 14, x + bw - 18, 28):
                    if r.random() < .42:
                        lit += f"M{xx} {yy}h13v17h-13z"
        x += bw - 1
    return path(out, f) + (path(lit, win) if win else "")


def checker(x, y, w, h, n, a="#111111", b=WHITE):
    s = h / n; out = "".join(f"M{x+i*s:.1f} {y+j*s:.1f}h{s:.2f}v{s:.2f}h{-s:.2f}z" for j in range(n) for i in range(math.ceil(w / s)) if (i + j) % 2 == 0)
    return clip((rect(x, y, w, h, b) if b else "") + path(out, a), rect(x, y, w, h, "#000"))


def tongue(x, y, L, w, dy=0.0, wave=.10, phase=0.0, curl=-.10):
    """Język ognia: od nasady (x, y) w prawo, długość L, grubość u nasady w; dy = o ile kończy wyżej/niżej, curl = zawinięcie czubka."""
    up, low, n = [], [], 44
    at = lambda t: (x + L * t, y + dy * (t * t * (3 - 2 * t)) + L * wave * math.sin(phase + t * 5.6) * t * (1 - t) * 1.6 + L * curl * max(0, t - .72) ** 2 * 7)
    for i in range(n + 1):
        t = i / n; (px, py), (qx, qy) = at(max(0, t - .01)), at(min(1, t + .01)); d = math.hypot(qx - px, qy - py) or 1
        nx, ny = -(qy - py) / d, (qx - px) / d; cx, cy = at(t)
        q = w * .40 * (1 - t) ** .82 * (min(1, t * 5) ** .5 if w < 60 else 1) * (1 + .42 * math.sin(math.pi * min(1, t * 1.7)))
        up.append((cx - nx * q, cy - ny * q)); low.append((cx + nx * q, cy + ny * q))
    return "M" + "L".join(f"{a:.1f} {b:.1f}" for a, b in up + low[::-1]) + "Z"


def fire(w, h, body, tongues, fill, line="#ffe9a8", ink="#120406", soft=26):
    """Płomienie jak na masce hot-roda: języki zlane w jedno ciało (zaokrąglone wcięcia, ostre czubki), kontur i cienka linia wokół."""
    d = "".join(tongue(*t) for t in tongues)
    core = path("".join(tongue(t[0] - 30, t[1], t[2] * .66, t[3] * .42, t[4] * .55, *t[5:]) for t in tongues), "#fffbd0", extra='opacity=".55"')
    goo = define(f'<filter id="ID" x="0" y="0" width="{w}" height="{h}" filterUnits="userSpaceOnUse"><feGaussianBlur stdDeviation="{soft}"/><feColorMatrix values="1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 0 0 0 30 -14"/></filter>')
    def grown(r, k):
        return define(f'<filter id="ID" x="0" y="0" width="{w}" height="{h}" filterUnits="userSpaceOnUse"><feGaussianBlur stdDeviation="{r}"/><feColorMatrix values="1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 0 0 0 {k} {-k*.16:.2f}"/></filter>')
    shape = f'<g fill="#fff">{f"""<g filter="{goo}">{body}{path(d, "#fff")}</g>"""}{path(d, "#fff")}</g>'
    layer = lambda f, flt="": f'<g mask="{define(f"""<mask id="ID" maskUnits="userSpaceOnUse" x="0" y="0" width="{w}" height="{h}"><g {f"""filter="{flt}" """ if flt else ""}>{shape}</g></mask>""")}">{rect(0, 0, w, h, f)}{"" if flt else core}</g>'
    return layer(line, grown(17, 26)) + layer(ink, grown(11, 26)) + layer(fill)


def splat(r, f, seed=1, n=13, drops=8, soft=False):
    """Plama: chlapnięta farba albo (soft) nieregularna łata."""
    q = random.Random(seed); pts = []
    for i in range(n * 2):
        a = math.tau * i / (2 * n); k = r * (q.uniform(.72, 1.38) if soft else q.uniform(.95, 1.5) if i % 2 == 0 else q.uniform(.62, .8)); pts.append((k * math.cos(a), k * math.sin(a)))
    d = f"M{(pts[0][0]+pts[-1][0])/2:.0f} {(pts[0][1]+pts[-1][1])/2:.0f}"
    for i, p in enumerate(pts):
        m = pts[(i + 1) % len(pts)]; d += f"Q{p[0]:.0f} {p[1]:.0f} {(p[0]+m[0])/2:.0f} {(p[1]+m[1])/2:.0f}"
    out = path(d + "Z", f)
    for i in range(drops):
        a, k = q.uniform(0, math.tau), r * q.uniform(1.45, 2.1); out += circ(round(k * math.cos(a)), round(k * math.sin(a)), round(r * q.uniform(.04, .13)), f)
    return out


def drip(x, y, h, w, f):
    return path(f"M{x-w} {y}V{y+h}a{w} {w} 0 0 0 {2*w} 0V{y}Z", f)


# --- marki z miasta (zmyślone) -------------------------------------------------------------------------------------------------------

def brand(k):
    """Znaczki sponsorów, każdy ok. 300 x 110, środek w (0, 0)."""
    B = {
        "kanapex": lambda: rect(-160, -52, 320, 104, "#e0312a", 18, INK, 8) + text("COUCHEX", 64, "plakat", WHITE, skew=8),
        "pigwa": lambda: f'<ellipse rx="150" ry="62" fill="#ffd21f" stroke="{INK}" stroke-width="8"/>' + text("Regret", 74, "pismo", "#c8161d"),
        "flak": lambda: rect(-160, -46, 320, 92, "#15181d", 10, WHITE, 6) + text("BALD TIRES", 46, "wojsko", "#ffc928", skew=6),
        "bigos": lambda: poly([(-160, 50), (-130, -54), (160, -54), (130, 50)], "#2f8f3a", INK, 8) + text("TURBO LARD", 56, "komiks", "#fff36b", [(9, INK)]),
        "sloik": lambda: rect(-150, -54, 300, 108, "#1f56a8", 54, INK, 8) + text("BANK OF DEBT", 54, "wysoki", WHITE, gap=2),
        "tasmex": lambda: rect(-158, -44, 316, 88, "#f2f2f2", 0, INK, 8) + rect(-158, 20, 316, 24, "#f28c1a") + text("DUCT IT", 66, "plakat", INK),
        "kurz": lambda: poly([(-150, -40), (0, -66), (150, -40), (120, 46), (-120, 46)], "#7b2fd0", INK, 8) + text("PANIC", 64, "wojsko", "#9dff3c", [(8, INK)]),
        "sprezyna": lambda: rect(-160, -50, 320, 100, "#ffb300", 50, INK, 8) + text("BACK PAIN", 50, "gruby", "#b3161c"),
        "lokiec": lambda: rect(-150, -58, 300, 116, "#fff4dc", 30, "#c03418", 10) + text("SAD", 78, "gruby", "#c03418") + text("BURGER", 24, "wysoki", "#2f8f3a").replace("<text", '<text dy="42"'),
        "gips": lambda: circ(0, 0, 70, "#1cb5b0", INK, 8) + text("WHINE", 40, "komiks", WHITE, [(8, INK)]) + text("98.6 FM", 24, "wysoki", INK).replace("<text", '<text dy="36"'),
        "wersal": lambda: rect(-160, -44, 320, 88, "#101820", 44, "#d8b04a", 8) + text("Naptime", 64, "pismo", "#f1cf6b"),
        "dwoch": lambda: rect(-166, -56, 332, 112, "#1e3a5c", 22, CREAM, 8) + text("2 GUYS 1 COUCH", 40, "gruby", "#ffb347", [(10, INK)]),
    }
    return B[k]()


BRANDS = ["kanapex", "pigwa", "flak", "bigos", "sloik", "tasmex", "kurz", "sprezyna", "lokiec", "gips", "wersal", "dwoch"]
