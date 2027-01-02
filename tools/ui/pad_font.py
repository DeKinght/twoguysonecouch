"""Czcionka ze znakami pada PS4 (assets/ui/fonts/pad.ttf): krzyżyk, kółko, kwadrat, trójkąt, gałki i krzyżak.
Dokleja ją Pad (scripts/core/pad.gd) do czcionek gry jako zapas, żeby znaki działały w każdym napisie.
  pip install fonttools && python3 tools/ui/pad_font.py"""
import math
import os

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
W, MID, R, T = 820, 350, 350, 78        # szerokość znaku, środek w pionie, promień, grubość kreski


def poly(pen, pts, hole=False):
    pts = [(round(x), round(y)) for x, y in pts]
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
    if (area > 0) != hole:              # zewnętrzne zgodnie ze wskazówkami zegara, dziury odwrotnie
        pts.reverse()
    pen.moveTo(pts[0])
    for p in pts[1:]:
        pen.lineTo(p)
    pen.closePath()


def circle(r, n=48):
    return [(W / 2 + r * math.cos(i * math.tau / n), MID + r * math.sin(i * math.tau / n)) for i in range(n)]


def cross():
    pen, a, t = TTGlyphPen(None), 300, T * 0.55
    rot = lambda x, y: (W / 2 + (x - y) * 0.7071, MID + (x + y) * 0.7071)
    a *= 1.25
    poly(pen, [rot(*p) for p in [(-a, -t), (-t, -t), (-t, -a), (t, -a), (t, -t), (a, -t), (a, t), (t, t), (t, a), (-t, a), (-t, t), (-a, t)]])
    return pen.glyph()


def ring(shape):
    pen = TTGlyphPen(None)
    poly(pen, shape(0))
    poly(pen, shape(T), True)
    return pen.glyph()


def square(t):
    s = R * 0.86 - t
    return [(W / 2 - s, MID - s), (W / 2 + s, MID - s), (W / 2 + s, MID + s), (W / 2 - s, MID + s)]


def triangle(t):
    r = R * 1.12 - t * 2
    return [(W / 2 + r * math.cos(a), MID - 50 + r * math.sin(a)) for a in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6)]


def stick(letter):
    src = TTFont(os.path.join(ROOT, "assets/ui/fonts/hud.ttf"))
    shapes, name = src.getGlyphSet(location={"wght": 800}), src.getBestCmap()[ord(letter)]
    pen = TTGlyphPen(None)
    poly(pen, circle(R + 30))
    poly(pen, circle(R + 30 - T * 0.8), True)
    k = 0.60
    shapes[name].draw(TransformPen(pen, (k, 0, 0, k, W / 2 - shapes[name].width * k / 2, MID - 350 * k)))
    return pen.glyph()


def dpad(side):
    """Krzyżak z wypełnionym ramieniem: 0 góra, 1 prawo, 2 dół, 3 lewo."""
    pen, a, b = TTGlyphPen(None), R + 10, 128
    spin = lambda x, y: [(x, y), (y, -x), (-x, -y), (-y, x)][side]
    at = lambda pts: [(W / 2 + spin(*p)[0], MID + spin(*p)[1]) for p in pts]
    poly(pen, at([(-b, b), (-b, a), (b, a), (b, b), (a, b), (a, -b), (b, -b), (b, -a), (-b, -a), (-b, -b), (-a, -b), (-a, b)]))
    t, c, d = T * 0.72, a - T * 0.72, b - T * 0.72
    poly(pen, at([(c, d), (c, -d), (d, -d), (d, -c), (-d, -c), (-d, -d), (-c, -d), (-c, d)]), True)
    return pen.glyph()


glyphs = {".notdef": ring(square), "krzyzyk": cross(), "kolko": ring(lambda t: circle(R - t)), "kwadrat": ring(square), "trojkat": ring(triangle),
          "galka_l": stick("L"), "galka_r": stick("R"), "gora": dpad(0), "prawo": dpad(1), "dol": dpad(2), "lewo": dpad(3)}
fb = FontBuilder(1000, isTTF=True)
fb.setupGlyphOrder(list(glyphs))
fb.setupCharacterMap({ord(c): n for c, n in zip("✕○□△ⓁⓇ⇧⇨⇩⇦", list(glyphs)[1:])})
fb.setupGlyf(glyphs)
fb.setupHorizontalMetrics({n: (W, 0) for n in glyphs})
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "Couch Pad", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
fb.setupPost()
fb.save(os.path.join(ROOT, "assets/ui/fonts/pad.ttf"))
