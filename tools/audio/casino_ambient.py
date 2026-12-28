"""Tło kasyna: pętle muzyki i gwaru, osobne na każde piętro, i parę odgłosów -> assets/audio/kasyno/*.ogg. Wszystko nasze, liczone z niczego.
python tools/audio/casino_ambient.py [nazwa ...]      potrzebne: numpy, ffmpeg

Pętle są zawijane: wybrzmienie z końca trafia na początek, więc szwu nie słychać. W Godocie import z loop=true (casino_decor.gd włącza to sam).
"""
import sys

import numpy as np

import casino_sounds as C
import minigame_music as M
from minigame_music import SR, bucket, hp, hz, lid, lp, string, t

rng = np.random.default_rng(1974)


class Loop:
    def __init__(self, bpm, bars, beats=4, swing=0.0):
        self.beat, self.bars, self.beats, self.swing = 60 / bpm, bars, beats, swing; self.n = int(bars * beats * self.beat * SR); self.x = np.zeros(self.n)

    def put(self, y, bar, q, gain=1.0, loose=.006):
        if self.swing and abs(q % 1 - .5) < .01:
            q += self.swing
        i = int(((bar * self.beats + q) * self.beat + rng.uniform(-1, 1) * loose) * SR); np.add.at(self.x, (i + np.arange(len(y))) % self.n, y * gain)


def piano(n, d, v=.7):
    """Pianino: kilka lekko rozstrojonych alikwotów, które gasną tym szybciej, im są wyższe, i stuk młotka."""
    x = t(d); f = hz(n); y = np.zeros(len(x)); b = 2.2e-4
    for k in range(1, 11):
        g = k * np.sqrt(1 + b * k * k); a = (v ** (.35 * k)) / k ** 1.15
        if f * g > 11000:
            break
        for e in (-.0007, .0006):
            y += .5 * a * np.sin(2 * np.pi * f * g * (1 + e) * x + k * .7) * np.exp(-x * (1.0 + .35 * k + f / 520))
    y += lp(rng.normal(size=len(x)), 1800) * np.exp(-x * 120) * .10 * v; k = min(len(y), int(.06 * SR)); y[-k:] *= np.linspace(1, 0, k); y[:24] *= np.linspace(0, 1, 24)
    return y


def vibes(n, d):
    x = t(d); f = hz(n); y = (np.sin(2 * np.pi * f * x) + .28 * np.sin(2 * np.pi * f * 3.98 * x) * np.exp(-x * 9)) * np.exp(-x * 1.9) * (1 + .22 * np.sin(2 * np.pi * 5.2 * x)); k = min(len(y), 800); y[-k:] *= np.linspace(1, 0, k); y[:40] *= np.linspace(0, 1, 40); return y


def brush(d=.22, k=16):
    x = t(d); return lp(hp(rng.normal(size=len(x)), 2400), 8000) * np.minimum(x * 60, 1) * np.exp(-x * k)


def bass(n, d):
    y = lp(string(n, d, .3), 900); x = t(d)[:len(y)]; return y + .7 * np.sin(2 * np.pi * hz(n) * x) * np.exp(-x * 3.2)


# akordy: podstawa, skala do basu kroczącego, głosy prawej ręki
def chord(root, kind):
    return {"m7": (0, 3, 7, 10, 14), "7": (0, 4, 7, 10, 14), "maj7": (0, 4, 7, 11, 14), "m7b5": (0, 3, 6, 10, 13), "6": (0, 4, 7, 9, 14)}[kind], root


JAZZ = [(50, "m7"), (43, "7"), (48, "maj7"), (45, "7"), (50, "m7"), (43, "7"), (48, "6"), (48, "6"), (53, "maj7"), (53, "m7"), (52, "m7"), (45, "7"), (50, "m7"), (43, "7"), (48, "6"), (45, "7")]


def parter():
    """Mały zespół: kontrabas, miotełki, wibrafon i pianino. 16 taktów, 118 uderzeń."""
    L = Loop(118, 16, 4, .16)
    for b, (r, kind) in enumerate(JAZZ):
        iv, _ = chord(r, kind); nxt = JAZZ[(b + 1) % 16][0]; r0 = r if r < 50 else r - 12; walk = [r0, r0 + iv[1], r0 + iv[2], nxt - (12 if nxt >= 50 else 0) + rng.choice((-1, 1))]
        for q, n in enumerate(walk):
            L.put(bass(n, .62), b, q, .62)
        for q in range(4):
            L.put(brush(.30, 11), b, q, .10); L.put(M.KIT["hihat"](), b, q, .10 if q % 2 else .04)
            if q in (1, 3):
                L.put(brush(.12, 34), b, q + .5, .12)
        v = [r + 12 + k for k in (iv[1], iv[3], iv[4])]; v = [n - 12 if n > 72 else n for n in v]
        for q in ((0, 1.5), (.5, 2.5), (1.5, 3.5), (0, 2.5))[b % 4]:
            for n in v:
                L.put(piano(n, .55, .55), b, q, .13)
        # temat na wibrafonie: łagodny, z oddechem co cztery takty
        if b % 4 != 3:
            for q, k in (((0, 4), (1.5, 2), (2.5, 3)), ((.5, 3), (2, 2)), ((0, 2), (1, 3), (1.5, 4), (3, 2)))[b % 3]:
                L.put(vibes(r + 24 + iv[k] - (12 if r + 24 + iv[k] > 86 else 0), 1.6), b, q, .15)
    return L.x


def salon():
    """Sam fortepian, powoli: walc na trzy, 24 takty."""
    L = Loop(92, 24, 3)
    prog = [(45, "m7"), (50, "m7"), (43, "7"), (48, "maj7"), (53, "maj7"), (47, "m7b5"), (40, "7"), (45, "m7")]
    tune = [((0, 76), (2, 77)), ((0, 74),), ((0, 71), (1, 74), (2, 77)), ((0, 76),), ((0, 72), (2, 76)), ((0, 74), (1.5, 72)), ((0, 71), (1, 68), (2, 71)), ((0, 72),),
            ((0, 81), (1.5, 79)), ((0, 77), (2, 74)), ((0, 79), (1, 77), (2, 74)), ((0, 76), (2, 71)), ((0, 77), (1, 76), (2, 72)), ((0, 74),), ((0, 76), (1, 74), (2, 71)), ((0, 69),),
            ((0, 72), (.5, 76), (1, 81)), ((0, 81), (2, 77)), ((0, 79),), ((0, 79), (1, 76), (2, 72)), ((0, 77),), ((0, 77), (1, 74), (2, 71)), ((0, 68), (1.5, 71)), ((0, 69),)]
    for b in range(24):
        r, kind = prog[b % 8]; iv, _ = chord(r, kind); r0 = r if r < 48 else r - 12; L.put(piano(r0, 2.4, .6), b, 0, .42)
        for q in (1, 2):
            for k in (1, 2, 3):
                n = r + 12 + iv[k]; L.put(piano(n - 12 if n > 69 else n, 1.1, .42), b, q, .13)
        for q, n in tune[b]:
            L.put(piano(n, 2.2, .78), b, q, .36, .014)
    return L.x


def piwnica():
    """Zza ściany: leniwy bit na kartonach i wiadrach, gitara, do tego buczenie rur."""
    L = Loop(84, 8, 4, .12); riff = [40, None, 43, 45, None, 43, 40, 38]
    for b in range(8):
        for q in (0, 1.75, 2.5):
            L.put(bucket(62, .42, 1.0, .10, (1, 2.1), 11), b, q, .55)
        for q in (1, 3):
            L.put(bucket(210, .22, .2, .7, decay=20), b, q, .30)
        for q in range(8):
            L.put(M.KIT["hihat"](), b, q / 2, .10 if q % 2 else .05)
            n = riff[q]
            if n:
                L.put(bass(n - 12 + (5 if b % 4 == 2 else 0), .5), b, q / 2, .55)
        if b % 2:
            for q, n in ((.5, 64), (1, 67), (1.5, 69), (2.5, 67), (3, 64)):
                L.put(M.box(string(n - (0 if b % 4 == 1 else 2), .7, .5)), b, q, .22)
    y = lp(L.x, 1500); x = np.arange(L.n) / SR; T = L.n / SR; w = lambda f: 2 * np.pi * round(f * T) / T
    return y + .035 * np.sin(w(50) * x) + .025 * np.sin(w(100) * x + .4) * (1 + .3 * np.sin(w(.25) * x))


def gwar(voices=16, d=15.0, seed=3, laugh=3, cut=1900):
    """Tłum rozmawiający naraz: każdy głos to bzyczenie krtani przez dwa ruchome rezonanse, sylaba po sylabie, z pauzami. Słów nie ma."""
    r = np.random.default_rng(seed); n = int(d * SR); out = np.zeros(n)

    def say(f0, s, glide=.0, a=1.0):
        x = np.arange(int(s * SR)) / SR; f = f0 * (1 + glide * (x / s - .5) + .02 * np.sin(2 * np.pi * 5 * x)); ph = 2 * np.pi * np.cumsum(f) / SR; y = np.zeros(len(x)); f1, f2 = r.uniform(300, 780), r.uniform(900, 2100)
        for k in range(1, 22):
            c = f0 * k
            if c > 3600:
                break
            y += np.sin(ph * k + k) * (np.exp(-((c - f1) / 130) ** 2) + .55 * np.exp(-((c - f2) / 220) ** 2) + .05) / k ** .3
        return y * np.sin(np.pi * np.clip(x / s, 0, 1)) ** .6 * a

    def put(y, i):
        np.add.at(out, (i + np.arange(len(y))) % n, y)
    for v in range(voices):
        f0 = r.uniform(95, 150) if v % 2 else r.uniform(170, 250); at = r.uniform(0, 3); far = r.uniform(.35, 1.0)
        while at < d:
            for _ in range(r.integers(4, 14)):
                s = r.uniform(.09, .24); put(say(f0 * r.uniform(.88, 1.16), s, r.uniform(-.2, .15), far * r.uniform(.5, 1)), int(at * SR)); at += s * r.uniform(.85, 1.15)
            at += r.uniform(.5, 2.6)
    for _ in range(laugh):
        f0 = r.uniform(150, 280); at = r.uniform(0, d); q = f0 * 1.3
        for i in range(r.integers(4, 8)):
            put(say(q, .13, -.3, .75), int(at * SR)); at += .17; q *= .95
    return lp(out, cut)


def gwar_parter():
    """Rozmowy, od czasu do czasu żetony i dzwoniący automat gdzieś dalej."""
    g = gwar(18, 16.0, 3, 4); out = g / np.abs(g).max(); n = len(out)
    for i in range(7):
        y = lp(C.zetony(), 4200) if i % 3 else lp(C.tone(1568, .5, 6) + .5 * C.tone(2093, .5, 7), 3000); at = int(rng.uniform(0, n)); np.add.at(out, (at + np.arange(len(y))) % n, y / np.abs(y).max() * .16)
    return out


def gwar_salon():
    return gwar(7, 14.0, 9, 1, 1500)


def brawo(d=2.6):
    """Goście się cieszą: oklaski i okrzyki."""
    n = int(d * SR); out = np.zeros(n + SR); r = np.random.default_rng(5); x = np.arange(n) / SR
    for _ in range(150):
        at = r.uniform(0, d) ** 1.0 * .9; y = lp(hp(r.normal(size=int(.03 * SR)), 900), r.uniform(2600, 5200)) * np.exp(-t(.03) * 150); i = int(at * SR); out[i:i + len(y)] += y * r.uniform(.3, 1) * max(0, 1 - at / d) ** .6
    g = np.zeros(n)
    for v in range(7):
        f0 = r.uniform(180, 330); s = r.uniform(.6, 1.1); q = np.arange(int(s * SR)) / SR; f = f0 * (1 + .45 * np.sin(np.pi * q / s)); ph = 2 * np.pi * np.cumsum(f) / SR; y = sum(np.sin(ph * k) * np.exp(-((f0 * 1.3 * k - 750) / 500) ** 2) for k in range(1, 9)) * np.sin(np.pi * q / s) ** .7; i = int(r.uniform(0, .5) * SR); g[i:i + len(y)] += y[:n - i]
    out[:n] += g / np.abs(g).max() * .55; return out[:n] * np.minimum(1, (d - x) * 3)


def ojej():
    d = 1.3; n = int(d * SR); g = np.zeros(n); r = np.random.default_rng(6)
    for v in range(6):
        f0 = r.uniform(130, 270); s = r.uniform(.7, 1.0); q = np.arange(int(s * SR)) / SR; f = f0 * (1.12 - .38 * (q / s)); ph = 2 * np.pi * np.cumsum(f) / SR; y = sum(np.sin(ph * k) * np.exp(-((f0 * k - 480) / 330) ** 2) for k in range(1, 9)) * np.sin(np.pi * q / s) ** .6; i = int(r.uniform(0, .18) * SR); g[i:i + len(y)] += y[:n - i]
    return lp(g, 2600)


def gadka(f0, seed):
    """Parę sylab bez słów: tak brzmi gość, gdy pojawia się dymek."""
    r = np.random.default_rng(seed); out = np.zeros(int(1.0 * SR)); at = .02
    for _ in range(5):
        s = r.uniform(.08, .15); x = np.arange(int(s * SR)) / SR; f = f0 * r.uniform(.85, 1.25) * (1 + r.uniform(-.2, .2) * x / s); ph = 2 * np.pi * np.cumsum(f) / SR; f1, f2 = r.uniform(320, 760), r.uniform(950, 2000)
        y = sum(np.sin(ph * k + k) * (np.exp(-((f0 * k - f1) / 140) ** 2) + .55 * np.exp(-((f0 * k - f2) / 240) ** 2) + .04) for k in range(1, 20) if f0 * k < 3600) * np.sin(np.pi * x / s) ** .6; C.put(out, y, at, r.uniform(.6, 1)); at += s * 1.12
    return lp(out, 3400)


def kap():
    x = t(.22); f = 900 + 900 * np.exp(-x * 40); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * 34) * np.minimum(x * 400, 1)


def szczur():
    out = np.zeros(int(.5 * SR))
    for i, f in enumerate((3100, 3500, 3300)):
        x = t(.07); C.put(out, np.sin(2 * np.pi * np.cumsum(f * (1 + .18 * np.sin(np.pi * x / .07))) / SR) * np.sin(np.pi * x / .07) ** .8, .04 + .13 * i, 1 - .2 * i)
    return out


ALL = {"petla_parter": (parter, .75, 5), "petla_salon": (salon, .75, 5), "petla_piwnica": (piwnica, .75, 4), "gwar_parter": (gwar_parter, .6, 4), "gwar_salon": (gwar_salon, .6, 4), "brawo": (brawo, .7, 4), "ojej": (ojej, .6, 4), "gadka_m": (lambda: gadka(125, 4), .5, 4), "gadka_k": (lambda: gadka(215, 7), .5, 4), "kap": (kap, .5, 3), "szczur": (szczur, .4, 3)}

if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        fn, peak, q = ALL[n]; x = fn(); M.save(n, x, peak, q); print(n, "%.1f s" % (len(x) / SR), "rms %.3f" % np.sqrt(np.mean((x / np.abs(x).max()) ** 2)))
