"""Podłogi i ściany kasyna (tools/buildings/casino.py): dywan w gwiazdy, dywan salonu kart, cegła spod odpadającego tynku.

Uruchamia je tools/textures/interiors.py (wpisy dywan_kasyno, dywan_salon, drewno_gladkie, cegla, tynk_stary, beton_gladki, tapety).
"""
import math

import numpy as np

import interiors as I

N = I.N
T = math.tau


def _star(d, x, y, r, inner, n, fill, a0=0.0):
    d.polygon([(x + (r if i % 2 == 0 else inner) * math.sin(a0 + i * math.pi / n), y - (r if i % 2 == 0 else inner) * math.cos(a0 + i * math.pi / n)) for i in range(2 * n)], fill=fill)


def _dywan(base, tones, draw, seed):
    """Dywan ton w ton, jak tapeta kasyna: kilka odcieni tego samego koloru, miękkie włosie, delikatnie wydeptany. draw(d, x, y, t) maluje odcieniami t[i]."""
    im = I.stamp(lambda d, x, y: draw(d, x, y, [tuple(int(v * 255) for v in c) + (255,) for c in tones]))
    fade = I.fbm(170, seed); pile = I.noise(2.6, seed=seed + 1)
    im = im.copy(); im[..., 3] *= .80 + .20 * np.clip(I.fbm(70, seed + 2) * 1.6, 0, 1)
    c = I.over(I.rgb(np.ones((N, N)), base), im)
    k = I.smooth(im[..., 3], 1.0)
    return c * (.95 + .10 * fade + .05 * (pile - .5))[..., None], .4 + .25 * k + .08 * pile


def dywan_kasyno():
    """Parter: bordo, splecione koła i gwiazdy. Kafel 2,4 m, w nim dwa koła na przemian."""
    S = 2 * N

    def draw(d, ox, oy, t):
        dark, tone, warm, gold = t
        for x, y in ((0, 0), (S / 2, S / 2)):
            x += ox; y += oy
            r = S * .345; d.ellipse([x - r, y - r, x + r, y + r], fill=dark)
        for x, y in ((0, 0), (S / 2, S / 2)):
            x += ox; y += oy
            for r, w, c in ((S * .352, 22, tone), (S * .322, 7, warm)):
                d.ellipse([x - r, y - r, x + r, y + r], outline=c, width=w)
            _star(d, x, y, S * .215, S * .085, 8, tone, math.pi / 8); _star(d, x, y, S * .235, S * .062, 8, warm)
            _star(d, x, y, S * .095, S * .040, 8, dark, math.pi / 8); d.ellipse([x - 34, y - 34, x + 34, y + 34], fill=gold); d.ellipse([x - 15, y - 15, x + 15, y + 15], fill=dark)
        for x, y in ((S / 2, 0), (0, S / 2)):
            x += ox; y += oy
            _star(d, x, y, S * .105, S * .030, 4, warm); _star(d, x, y, S * .060, S * .024, 4, tone, math.pi / 4); d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=gold)
    return _dywan((.340, .110, .125), ((.300, .096, .118), (.392, .135, .143), (.460, .190, .170), (.620, .420, .285)), draw, 611)


def dywan_salon():
    """Salon kart: ciemna zieleń, rozety z liści w siatce z listków."""
    S = 2 * N

    def leaf(d, x, y, a, l, w, c):
        p = [(math.sin(k * math.pi) * w * s, k * l) for s, ks in ((1, np.linspace(0, 1, 14)), (-1, np.linspace(1, 0, 14))) for k in ks]
        d.polygon([(x + u * math.cos(a) + v * math.sin(a), y + u * math.sin(a) - v * math.cos(a)) for u, v in p], fill=c)

    def draw(d, ox, oy, t):
        dark, tone, warm, gold = t
        for x, y in ((0, 0), (S / 2, S / 2)):
            x += ox; y += oy
            r = S * .215; d.ellipse([x - r, y - r, x + r, y + r], fill=dark); d.ellipse([x - r, y - r, x + r, y + r], outline=tone, width=12)
            for i in range(8):
                leaf(d, x, y, T * i / 8 + T / 16, S * .150, S * .030, tone)
            for i in range(8):
                leaf(d, x, y, T * i / 8, S * (.180 if i % 2 == 0 else .125), S * .022, warm)
            d.ellipse([x - 32, y - 32, x + 32, y + 32], fill=gold); d.ellipse([x - 14, y - 14, x + 14, y + 14], fill=dark)
            for sx in (-1, 1):          # gałązki łączą rozety po skosie
                for sy in (-1, 1):
                    a = math.atan2(sx, -sy)
                    for i in range(3):
                        q = S * (.232 + i * .045); px, py = x + q * math.sin(a), y - q * math.cos(a)
                        for e in (-.7, .7):
                            leaf(d, px, py, a + e, S * .046, S * .011, tone)
        for x, y in ((S / 2, 0), (0, S / 2)):
            _star(d, x + ox, y + oy, S * .060, S * .019, 4, warm); d.ellipse([x + ox - 11, y + oy - 11, x + ox + 11, y + oy + 11], fill=gold)
    return _dywan((.115, .215, .165), ((.095, .180, .140), (.165, .285, .215), (.240, .335, .225), (.480, .440, .260)), draw, 621)


def _malowane(name):
    """Malowana powierzchnia z nowe_assety/gemini (ta sama, co na budynkach miasta): odcień 0..1 bez szwu."""
    im = np.asarray(I.Image.open(I.SRC / f"{name}.png").convert("L"), float) / 255
    a, _, _ = I.wrap(im); a = I.wrap(a.T)[0].T
    return np.asarray(I.Image.fromarray((a * 255).astype("u1")).resize((N, N), I.Image.LANCZOS), float) / 255


def cegla():
    """Stara cegła w piwnicy: przygaszona, każda cegła odrobinę inna, miękkie jasne spoiny i ślady wilgoci."""
    L = _malowane("sciana_cegla"); L = L / np.percentile(L, 90); soft = 1 - (1 - np.clip(L, 0, 1.05)) * .72
    brick = np.clip((I.smooth(L, 1.2) - .80) / .07, 0, 1); tone = I.noise(46, 13, seed=631); warm = I.noise(60, 16, seed=632)
    c = I.mix(I.rgb(np.ones((N, N)), (.405, .265, .225)), I.rgb(np.ones((N, N)), (.545, .375, .310)), np.clip((tone - .28) * 2.2, 0, 1))
    c = I.mix(c, I.rgb(np.ones((N, N)), (.475, .390, .345)), np.clip((warm - .62) * 5, 0, 1) * .7)
    c = I.mix(I.rgb(np.ones((N, N)), (.535, .490, .445)), c, brick)
    return np.clip(c * soft[..., None] * (.95 + .10 * I.fbm(200, 633))[..., None], 0, 1), L * .5


def drewno_gladkie():
    """Drewno jak w nowe_assety: prawie gładkie, długie miękkie słoje tylko odrobinę ciemniejsze od reszty. Słoje wzdłuż V."""
    w = (I.noise(70, 150, seed=671) - .5) * 60; x = (np.mgrid[0:N, 0:N][1] + w).astype(int) % N; y = np.mgrid[0:N, 0:N][0]
    soft = I.noise(26, 260, seed=672)[y, x]; line = I.noise(7, 210, seed=673)[y, x]; wash = I.fbm(190, 674)
    g = .95 + .13 * (soft - .5) + .10 * (wash - .5) - .075 * np.clip((line - .60) * 5, 0, 1) + .03 * np.clip((.36 - line) * 5, 0, 1)
    warm = np.stack([g, g ** 1.12, g ** 1.25], -1)
    return np.clip(warm * .96, 0, 1), .5 + .10 * soft - .12 * np.clip((line - .60) * 5, 0, 1)


def drewno_poziom():
    c, h = drewno_gladkie(); return c.transpose(1, 0, 2), h.T


def tynk_stary():
    """Gładki tynk w piwnicy: płaty na cegle układa casino.plaster()."""
    t = _malowane("sciana_tynk"); t = np.clip(t / np.percentile(t, 70), 0, 1.06) ** 1.5
    return I.rgb(t * (.95 + .10 * I.fbm(150, 644)), (.74, .69, .61)), t * .5


def beton_gladki():
    """Beton posadzki i stropu: pociągnięcia pacy i parę pęknięć, bez ziarna."""
    t = _malowane("sciana_tynk")[::-1]; t = np.clip(t / np.percentile(t, 70), 0, 1.05) ** 1.5; w = np.clip((I.noise(120, seed=681) - .55) * 3, 0, 1)
    return I.rgb(t * (.95 + .10 * I.fbm(170, 682)) * (1 - .09 * w), (.535, .515, .49)), t * .4


def _adamaszek(base, tone, gold, seed):
    """Tapeta kasyna: w siatce z wstęg na przemian kanapa pod koroną i lilia."""
    S = 2 * N

    def sofa(d, x, y, k, c, e):
        R = lambda a, b, u, v, r, q=c: d.rounded_rectangle([x + a * k, y + b * k, x + u * k, y + v * k], r * k, fill=q)
        d.ellipse([x - .30 * k, y - .62 * k, x + .30 * k, y - .10 * k], fill=c); R(-.72, -.42, .72, .16, .20); R(-.98, -.16, -.66, .42, .15); R(.66, -.16, .98, .42, .15); R(-.72, .10, .72, .40, .07)
        d.line([(x - .66 * k, y + .10 * k), (x + .66 * k, y + .10 * k)], fill=e, width=int(.045 * k)); d.line([(x, y + .12 * k), (x, y + .38 * k)], fill=e, width=int(.04 * k))
        for a in (-.42, -.14, .14, .42):
            d.ellipse([x + (a - .035) * k, y - .22 * k, x + (a + .035) * k, y - .15 * k], fill=e)
        for a in (-.80, .80):
            d.polygon([(x + (a - .09) * k, y + .42 * k), (x + (a + .09) * k, y + .42 * k), (x + a * k, y + .62 * k)], fill=c)

    def crown(d, x, y, k, c):
        d.polygon([(x + a * k, y + b * k) for a, b in ((-.42, .22), (-.50, -.20), (-.24, .02), (0, -.36), (.24, .02), (.50, -.20), (.42, .22))], fill=c)
        for a, b in ((-.50, -.24), (0, -.42), (.50, -.24)):
            d.ellipse([x + (a - .07) * k, y + (b - .07) * k, x + (a + .07) * k, y + (b + .07) * k], fill=c)

    def lily(d, x, y, k, c):
        P = lambda q, s=1: d.polygon([(x + a * k * s, y + b * k) for a, b in q], fill=c)
        P([(.17 * math.sin(t * math.pi), -.95 + 1.2 * t) for t in np.linspace(0, 1, 16)] + [(-.17 * math.sin(t * math.pi), -.95 + 1.2 * t) for t in np.linspace(1, 0, 16)])
        for s in (-1, 1):
            o = [(.10 + .56 * math.sin(t * 2.1), .22 - .86 * t + .10 * math.sin(t * 5)) for t in np.linspace(0, 1, 18)]; i = [(.10 + .32 * math.sin(t * 2.1), .22 - .70 * t) for t in np.linspace(1, 0, 18)]
            P(o + i, s); P([(.05, .34), (.34, .74), (.12, .70)], s); d.ellipse([x + (s * .60 - .10) * k, y - .72 * k, x + (s * .60 + .10) * k, y - .52 * k], fill=c)
        P([(-.32, .22), (.32, .22), (.32, .34), (-.32, .34)]); P([(-.10, .34), (.10, .34), (0, .92)])

    def draw(d, ox, oy, c, e):
        W, H = S / 2, S / 2
        for i in range(-1, 3):          # faliste wstęgi z koralikami
            for s in (-1, 1):
                q = [(ox + i * W + s * W * .5 * (.5 - .5 * math.cos(T * t)) , oy + t * S / 1) for t in np.linspace(0, 1, 90)]
                for r, w in ((0, 15), (19, 5), (-19, 5)):
                    d.line([(a + r, b) for a, b in q], fill=c, width=w, joint="curve")
        for i, (x, y) in enumerate(((0, S * .5), (W, S * .5), (W / 2, 0), (W * 1.5, 0))):
            x += ox; y += oy
            if i < 2:
                sofa(d, x, y + S * .02, S * .115, c, e); crown(d, x, y - S * .125, S * .085, c)
                lily(d, x, y + S * .165, S * .055, c)
            else:
                lily(d, x, y, S * .125, c)
    m = I.stamp(lambda d, x, y: draw(d, x, y, (255, 255, 255, 255), (0, 0, 0, 255))); k = m[..., 3] * m[..., 0]
    weave = .90 + .10 * np.sin(I.Y * N * math.pi / 2) * (1 - k) + .06 * (I.noise(2, seed=seed) - .5); fade = I.fbm(150, seed + 1)
    c = I.mix(I.rgb(weave * (.88 + .24 * fade), base), I.rgb(weave * (.94 + .16 * fade), tone), k * (.72 + .28 * I.fbm(40, seed + 2)))
    rim = np.clip(k - np.roll(np.roll(k, 3, 0), 3, 1), 0, 1); c = I.mix(c, I.rgb(np.ones((N, N)), gold), rim * .45)
    return c, .45 + .25 * k


def tapeta_kasyno():
    return _adamaszek((.36, .060, .085), (.53, .115, .125), (.84, .52, .24), 651)


def tapeta_salon():
    return _adamaszek((.120, .225, .170), (.205, .345, .245), (.62, .60, .34), 661)
