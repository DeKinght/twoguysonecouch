"""Z nut zapisanych tekstem robi gotowy utwór (plik OGG). Korzystają z niego radio_songs.py i band_songs.py.
Potrzebne: numpy, scipy, ffmpeg, fluidsynth i bank brzmień MuseScore_General (licencja MIT, CREDITS.md):
  Linux: apt install fluidsynth musescore-general-soundfont;  gdzie indziej: ścieżka do pliku .sf3/.sf2 w zmiennej SOUNDFONT.

Czas liczy się w ćwierćnutach od początku utworu (beat). Zapis melodii: "a4:1 c5:.5 r:.5 | e5:2" - nuta i długość (bez długości = jak
poprzednia), r = pauza, - = przedłużenie, | = kreska taktowa (sprawdza, czy takt się zgadza), ^ = podjazd od dołu, v = zjazd na końcu.
Akordy: "Am F C G7" - każdy na takt, "Am:2 F:2" - na dwie ćwierćnuty.
"""
import hashlib
import os
import re
import struct
import subprocess
import tempfile

import numpy as np
from scipy import ndimage, signal

SR = 44100
SOUNDFONT = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf3/MuseScore_General.sf3")
CACHE = os.path.join(tempfile.gettempdir(), "song_cache")
os.makedirs(CACHE, exist_ok=True)

NOTE = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}
QUALITY = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "9": (0, 4, 7, 10, 14),
           "m9": (0, 3, 7, 10, 14), "maj9": (0, 4, 7, 11, 14), "add9": (0, 4, 7, 14), "madd9": (0, 3, 7, 14), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "7sus4": (0, 5, 7, 10),
           "5": (0, 7), "dim": (0, 3, 6), "dim7": (0, 3, 6, 9), "m7b5": (0, 3, 6, 10), "aug": (0, 4, 8), "7b9": (0, 4, 7, 10, 13), "13": (0, 4, 10, 14, 21), "69": (0, 4, 7, 9, 14)}
DRUM = {"K": 36, "S": 38, "s": 37, "h": 42, "p": 44, "H": 46, "C": 49, "D": 57, "R": 51, "B": 53, "1": 50, "2": 47, "3": 43, "t": 54, "c": 56, "k": 39, "m": 70, "g": 63, "G": 64, "q": 62,
        "b": 60, "n": 61, "v": 75, "w": 76, "W": 77, "z": 81, "a": 82}
FRETS = {"C": "x32010", "C7": "x32310", "Cmaj7": "x32000", "Cadd9": "x32030", "D": "xx0232", "Dm": "xx0231", "D7": "xx0212", "Dsus4": "xx0233", "Dm7": "xx0211", "E": "022100", "Em": "022000",
         "E7": "020100", "Em7": "022030", "F": "133211", "Fmaj7": "xx3210", "G": "320003", "G7": "320001", "A": "x02220", "Am": "x02210", "A7": "x02020", "Am7": "x02010", "Asus4": "x02230",
         "B7": "x21202", "Bm": "x24432", "Amaj7": "x02120", "Dmaj7": "xx0222", "D/F#": "200232", "G/B": "x20003", "C/G": "332010", "Am/G": "302210", "E/G#": "422100", "F#m": "244222", "Bb": "x13331"}
TUNING = (40, 45, 50, 55, 59, 64)


# --- nuty ----------------------------------------------------------------------------------------------------

def pitch(s):
    m = re.fullmatch(r"([a-g])([#b]?)(-?\d)", s)
    if not m:
        raise ValueError("zła nuta: " + s)
    return 12 * (int(m[3]) + 1) + NOTE[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]]


class Chord:
    def __init__(self, text):
        m = re.fullmatch(r"([A-G][#b]?)([^/]*)(?:/([A-G][#b]?))?", text)
        pc = lambda s: (NOTE[s[0].lower()] + {"#": 1, "b": -1}.get(s[1:], 0)) % 12
        self.name, self.root, self.kind = text, pc(m[1]), m[2]
        self.tones = [(self.root + k) % 12 for k in QUALITY[m[2]]]
        self.bass = pc(m[3]) if m[3] else self.root

    def close(self, center, n=4):
        """Akord w jednej oktawie wokół środka: kolejne same układają się blisko siebie."""
        tones = self.tones[-n:] if len(self.tones) > n else self.tones
        return sorted(center - 6 + (t - center + 6) % 12 for t in tones)

    def low(self, lo):
        return lo + (self.bass - lo) % 12

    def frets(self):
        """Chwyt gitarowy od najgrubszej struny."""
        if self.name in FRETS:
            return [TUNING[i] + int(f) for i, f in enumerate(FRETS[self.name]) if f != "x"]
        third = 3 if QUALITY[self.kind][1] == 3 else (5 if "sus4" in self.kind else 2 if "sus2" in self.kind else 4)
        seventh = {"7": 10, "m7": 10, "9": 10, "m9": 10, "maj7": 11, "maj9": 11, "6": 9, "m6": 9, "7sus4": 10, "13": 10}.get(self.kind, 12)
        r = 40 + (self.root - 4) % 12
        return [r, r + 7, r + seventh, r + 12 + third, r + 19] + ([r + 24] if r < 47 else [])


def melody(text, bar=4.0, start=0.0, shift=0):
    """[(beat, długość, wysokość, znaki)]"""
    out, at, d, mark = [], start, 1.0, start
    for tok in text.split():
        if tok == "|":
            if abs(at - mark - bar) > 1e-6:
                raise ValueError("takt %d ma %.3f zamiast %g: ...%s" % ((mark - start) / bar + 1, at - mark, bar, text.strip()[:60]))
            mark = at
            continue
        m = re.fullmatch(r"(r|-|[a-g][#b]?-?\d)(?::([\d./]+))?([\^v!~]*)", tok)
        if not m:
            raise ValueError("zły zapis: " + tok)
        if m[2]:
            d = float(m[2].split("/")[0]) / float(m[2].split("/")[1]) if "/" in m[2] else float(m[2])
        if m[1] == "-":
            out[-1][1] += d
        elif m[1] != "r":
            out.append([at, d, pitch(m[1]) + shift, m[3]])
        at += d
    return out


def progression(text, bar=4.0, start=0.0):
    out, at = [], start
    for tok in text.replace("|", " ").split():
        name, _, d = tok.partition(":")
        d = float(d) if d else bar
        out.append((at, d, Chord(name)))
        at += d
    return out


# --- filtry i efekty -----------------------------------------------------------------------------------------

def biquad(kind, f, gain=0.0, q=0.707):
    A, w = 10 ** (gain / 40), 2 * np.pi * min(f, SR * .49) / SR
    c, al = np.cos(w), np.sin(w) / (2 * q)
    if kind == "peak":
        b, a = (1 + al * A, -2 * c, 1 - al * A), (1 + al / A, -2 * c, 1 - al / A)
    elif kind == "hp":
        b, a = ((1 + c) / 2, -(1 + c), (1 + c) / 2), (1 + al, -2 * c, 1 - al)
    elif kind == "lp":
        b, a = ((1 - c) / 2, 1 - c, (1 - c) / 2), (1 + al, -2 * c, 1 - al)
    else:
        s, k = (1, 1) if kind == "low" else (-1, -1)
        r = 2 * np.sqrt(A) * al
        b = (A * ((A + 1) - s * (A - 1) * c + r), 2 * k * A * ((A - 1) - s * (A + 1) * c), A * ((A + 1) - s * (A - 1) * c - r))
        a = ((A + 1) + s * (A - 1) * c + r, -2 * k * ((A - 1) + s * (A + 1) * c), (A + 1) + s * (A - 1) * c - r)
    return np.array([[*(v / a[0] for v in b), 1.0, a[1] / a[0], a[2] / a[0]]])


def eq(x, *bands):
    """eq(x, ("hp", 90), ("peak", 2500, 3, 1.0), ("high", 8000, 2))"""
    for b in bands:
        x = signal.sosfilt(biquad(b[0], b[1], *b[2:]), x, axis=0)
    return x


def lufs(x):
    x = np.atleast_2d(x.T).T
    y = signal.sosfilt(np.vstack([biquad("high", 1682, 4.0, .707), biquad("hp", 38.1, 0, .5)]), x, axis=0)
    hop, size = int(.1 * SR), int(.4 * SR)
    p = np.concatenate([[0], np.cumsum(np.sum(y ** 2, axis=1))])
    i = np.arange(0, max(len(y) - size, 1), hop)
    z = (p[np.minimum(i + size, len(y))] - p[i]) / size
    z = z[z > 10 ** ((-70 + .691) / 10)]
    if len(z) == 0:
        return -99.0
    z = z[z > np.mean(z) * .1]
    return -.691 + 10 * np.log10(np.mean(z))


def compress(x, thr=-20.0, ratio=3.0, attack=.008, release=.12, makeup=True):
    env = np.sqrt(np.maximum(ndimage.uniform_filter1d(np.max(np.atleast_2d(x.T).T ** 2, axis=1), int(.01 * SR)), 1e-12))
    over = np.maximum(20 * np.log10(env) - thr, 0) * (1 - 1 / ratio)
    fast = signal.lfilter([1 - np.exp(-1 / (attack * SR))], [1, -np.exp(-1 / (attack * SR))], over)
    slow = signal.lfilter([1 - np.exp(-1 / (release * SR))], [1, -np.exp(-1 / (release * SR))], over)
    g = 10 ** (-np.maximum(fast, slow) / 20)
    y = x * (g[:, None] if x.ndim == 2 else g)
    return y * (np.sqrt(np.mean(x ** 2) / max(np.mean(y ** 2), 1e-12)) if makeup else 1)


def limit(x, ceiling=.93, look=.004):
    for size, room_ in ((.09, 1.22), (look, 1.0)):             # najpierw łagodnie i wolno, potem szybko i pewnie
        n = max(int(size * SR), 8)
        need = np.minimum(1, ceiling * room_ / np.maximum(np.max(np.abs(x), axis=1), 1e-9))
        g = ndimage.minimum_filter1d(need, 2 * n + 1, mode="nearest")
        w = np.hanning(2 * n + 1)
        x = x * ndimage.convolve1d(g, w / w.sum(), mode="nearest")[:, None]
    return np.clip(x, -ceiling, ceiling)


def impulse(rt, pre=.012, dark=5200, seed=1, early=.5):
    """Pogłos: odbicia od ścian i gęsty ogon, w którym góra gaśnie szybciej niż dół."""
    r = np.random.default_rng(seed)
    n = int((rt * 1.25 + pre) * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for c in range(2):
        noise = r.normal(size=n)
        for lo, hi, k, g in ((150, 700, 1.0, 1.0), (700, 2500, .92, .9), (2500, dark, .62, .6), (dark, 12000, .34, .22)):
            out[:, c] += signal.sosfilt(signal.butter(2, (lo, hi), "band", fs=SR, output="sos"), noise) * np.exp(-6.9 * t / (rt * k)) * g
        out[:, c] *= 1 - np.exp(-t * 90)
        for _ in range(9):
            i = int(r.uniform(.004, .055) * SR)
            out[i:i + 40, c] += early * r.choice((-1, 1)) * r.uniform(.3, 1) * np.hanning(40) * np.exp(-i / SR * 25)
    out = np.vstack([np.zeros((int(pre * SR), 2)), out])[:n]
    return out / np.sqrt(np.sum(out ** 2, axis=0))


def reverb(x, rt, **kw):
    ir = impulse(rt, **kw)
    return np.stack([signal.oaconvolve(x[:, c], ir[:, c])[:len(x)] for c in range(2)], axis=1)


def echo(x, step, feedback=.36, dark=3200, taps=6):
    """Echo skaczące z lewej na prawą."""
    out = np.zeros_like(x)
    m = eq(x.mean(axis=1), ("hp", 250), ("lp", dark))
    for k in range(1, taps + 1):
        i = int(k * step * SR)
        if i >= len(m):
            break
        out[i:, (k + 1) % 2] += m[:-i] * feedback ** (k - 1)
        out[i:, k % 2] += m[:-i] * feedback ** (k - 1) * .3
        m = eq(m, ("lp", dark))
    return out


def chorus(x, depth=.0022, rate=.7, mix=.5):
    n = np.arange(len(x))
    out = np.empty_like(x)
    for c in range(2):
        d = (.011 + depth * np.sin(2 * np.pi * rate * n / SR + c * np.pi / 2)) * SR
        out[:, c] = x[:, c] * (1 - mix * .5) + np.interp(n - d, n, x[:, c], left=0) * mix
    return out


def tremolo(x, rate, depth=.4):
    n = np.arange(len(x)) / SR
    s = np.sin(2 * np.pi * rate * n)
    return x * np.stack([1 - depth * (.5 + .5 * s), 1 - depth * (.5 + .35 * s)], axis=1)


_CAB = signal.firwin2(1023, [0, 60, 95, 130, 250, 420, 900, 1800, 2700, 3600, 4800, 6200, 9000, SR / 2],
                      [0, .15, .9, 1.25, 1.05, .78, .88, 1.05, 1.22, .9, .42, .10, .01, 0], fs=SR)


def amp(x, drive=18.0, tone=0.0):
    """Wzmacniacz gitarowy: podbity środek, dwie lampy (nadpróbkowane, bez brzęczenia) i kolumna."""
    out = np.empty_like(x)
    for c in range(x.shape[1]):
        y = eq(x[:, c], ("hp", 130), ("peak", 750, 5, .6), ("high", 3000, tone))
        loud = np.sqrt(np.maximum(ndimage.uniform_filter1d(y ** 2, int(.02 * SR)), 0))
        y = y / max(np.percentile(loud, 95), 1e-6) * .18
        gate = np.clip((ndimage.uniform_filter1d(np.abs(y), int(.03 * SR)) - .0012) / .004, 0, 1)
        y = signal.resample_poly(y.astype(np.float32), 4, 1)
        y = np.tanh(drive * y + .18) - np.tanh(.18)
        y = np.tanh(1.6 * signal.sosfilt(signal.butter(2, 9000, fs=SR * 4, output="sos"), y))
        y = signal.resample_poly(y, 1, 4)[:len(x)]
        out[:, c] = signal.oaconvolve(y - np.mean(y), _CAB)[511:511 + len(x)] * gate
    return out


# --- brzmienia syntezatora (liczone, bez próbek) -------------------------------------------------------------

def _additive(f0, n, partials, cutoff):
    """Suma składowych; cutoff(t) = filtr dolnoprzepustowy ruszający się w czasie."""
    t = np.arange(n) / SR
    y = np.zeros(n)
    fc = cutoff(t)
    for k, a in partials(f0):
        y += a * np.sin(2 * np.pi * k * f0 * t + k * k * 1.7) / np.sqrt(1 + (k * f0 / fc) ** 6)
    return y


def _fade(y, a, r):
    a, r = max(int(a * SR), 2), min(max(int(r * SR), 2), len(y) // 2)
    y[:a] *= np.linspace(0, 1, a)
    y[-r:] *= np.linspace(1, 0, r) ** 1.5
    return y


def hz(p):
    return 440.0 * 2 ** ((p - 69) / 12)


def saw(limit_=14000):
    return lambda f0: [(k, 1 / k) for k in range(1, int(limit_ / f0) + 1)]


def syn_bass(p, d, v):
    n = int((d + .05) * SR)
    y = _additive(hz(p), n, saw(5000), lambda t: 260 + 2400 * v * np.exp(-t * 13)) + .7 * np.sin(2 * np.pi * hz(p) * np.arange(n) / SR)
    y = np.tanh(y * 1.4) * np.exp(-np.arange(n) / SR * 1.6)
    return np.repeat(_fade(y, .003, .04)[:, None], 2, axis=1)


def syn_pad(p, d, v):
    n = int((d + .5) * SR)
    out = np.zeros((n, 2))
    for i, c in enumerate((-9, -4, 0, 5, 10)):
        y = _additive(hz(p + c / 100), n, saw(6000), lambda t: 900 + 900 * np.sin(np.pi * np.clip(t / max(d, .1), 0, 1)))
        pan = .5 + .45 * (i - 2) / 2
        out += y[:, None] * np.array([np.cos(pan * np.pi / 2), np.sin(pan * np.pi / 2)])
    return np.stack([_fade(out[:, c].copy(), min(.12, d * .3), .5) for c in range(2)], axis=1)


def syn_pluck(p, d, v):
    n = int(min(d + .25, .9) * SR)
    sides = [_additive(hz(p + c), n, saw(9000), lambda t: 500 + 5200 * v * np.exp(-t * 16)) * np.exp(-np.arange(n) / SR * 7) for c in (-.05, .05)]
    return np.stack([_fade(y, .002, .06) for y in sides], axis=1)


def syn_lead(p, d, v):
    n = int((d + .09) * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(hz(p) * (1 + .0055 * np.sin(2 * np.pi * 5.3 * t) * np.clip((t - .22) * 4, 0, 1))) / SR
    out = np.zeros((n, 2))
    for c, off in ((0, .9965), (1, 1.0035)):
        for k in range(1, int(9000 / hz(p)) + 1):
            a = (1 / k) * (1 if k % 2 else .55) / np.sqrt(1 + (k * hz(p) / 3600) ** 4)
            out[:, c] += a * np.sin(k * ph * off + k)
        out[:, c] = _fade(out[:, c], .008, .08)
    return out


# --- ścieżki -------------------------------------------------------------------------------------------------

class Track:
    """Jeden instrument. prog = numer brzmienia z banku (GM), "kit:N" = zestaw perkusyjny N albo funkcja syn_*.
    level = głośność w miksie względem -20 LUFS, rev/dly = ile idzie na pogłos i echo, fx = funkcje (x -> x)."""

    def __init__(self, song, name, prog, level=0.0, pan=0.0, rev=.15, dly=0.0, fx=(), bank=0, human=.006, vib=0.0, glide=0.0, swell=False, double=False, duck=0.0, group="podklad", gate=.96):
        self.song, self.name, self.prog, self.level, self.pan, self.rev, self.dly = song, name, prog, level, pan, rev, dly
        self.fx, self.bank, self.human, self.vib, self.glide, self.swell, self.double, self.duck, self.group, self.gate = fx, bank, human, vib, glide, swell, double, duck, group, gate
        self.notes = []                 # (beat, długość, wysokość, siła 0-1, przesunięcie [s], znaki)
        self.sung = []                  # nuty melodii do sprawdzenia z akordami
        song.tracks.append(self)

    def add(self, beat, d, p, v=.8, late=0.0, art=""):
        self.notes.append((beat, d, p, v, late, art))
        return self

    # granie ----------------------------------------------------------------------------------------------

    def tune(self, text, bar=0, v=.8, shift=0, check=True):
        """Melodia od podanego taktu; mocniejsze nuty na raz i trzy, dłuższe odrobinę głośniej."""
        s = self.song
        out = melody(text, s.bar, bar * s.bar, shift)
        for at, d, p, art in out:
            strong = .06 if at % s.bar < .01 else .03 if at % 1 < .01 else -.04
            self.add(at, d, p, v + strong + min(d, 2) * .02, 0.0, art)
        if check:
            self.sung += out
        return out

    def harmony(self, notes, steps, v=.6):
        """Drugi głos: o tyle stopni gamy niżej/wyżej (w tonacji utworu)."""
        scale = self.song.scale
        for at, d, p, art in notes:
            low = max((q for q in range(p, p - 3, -1) if q % 12 in scale), default=p)
            i = [q for q in range(24, 109) if q % 12 in scale]
            self.add(at, d, i[i.index(low) + steps] + (p - low if steps % 7 == 0 else 0), v, .008, art)

    def strum(self, chords, pattern, v=.75, step=.5, top=6, capo=0, chart=None):
        """D/U = w dół/w górę, d/u = lżej, x = stłumione, . = struny brzmią dalej, = = cisza."""
        for at, d, ch in chords:
            strings = [p + capo for p in ch.frets()][-top:]
            n = int(round(d / step))
            begin = int(round((at % (len(pattern) * step)) / step))
            row = [pattern[(begin + i) % len(pattern)] for i in range(n)]
            for i, k in enumerate(row):
                if k in ".=":
                    continue
                long = 1
                while i + long < n and row[i + long] == ".":
                    long += 1
                up = k in "Uu"
                hit = strings[::-1][:4] if up else strings
                force = v * (1.0 if k in "DU" else .72 if k in "du" else .5) * (.86 if up else 1)
                for j, p in enumerate(hit):
                    self.add(at + i * step, long * step if k != "x" else .07, p, force * (.88 + .02 * j if not up else 1 - .05 * j), j * (.007 if up else .011))
                if chart is not None and k in "DU":
                    chart(at + i * step)

    def pick(self, chords, pattern, v=.7, step=.5, capo=0, ring=2.0, chart=None):
        """Palcowanie: b = bas, f = drugi bas, 1-4 = struny od najcieńszej, kilka naraz: "b1"."""
        row = pattern.split()
        for at, d, ch in chords:
            strings = [p + capo for p in ch.frets()]
            low = strings[0]
            alt = next((p for p in strings[1:] if p % 12 == (ch.root + 7 + capo) % 12), strings[1])
            for i in range(int(round(d / step))):
                k = row[(i + int(round(at / step))) % len(row)]
                for c in k.replace(".", ""):
                    p = low if c == "b" else alt if c == "f" else strings[-int(c)]
                    self.add(at + i * step, min(ring, d - i * step + .02), p, v * (1.08 if c in "bf" else .92 if i % 2 else 1.0))
                if chart is not None and k != ".":
                    chart(at + i * step, k)

    def comp(self, chords, rhythm, center=60, v=.6, step=.5, n=4, spread=False, roll=0.0):
        """Akordy w rytmie: x = uderzenie, X = mocniejsze, - = trzyma, . = cisza."""
        for at, d, ch in chords:
            notes = ch.close(center, n) + ([ch.low(center - 24)] if spread else [])
            k = int(round(d / step))
            off = int(round((at % (len(rhythm) * step)) / step))
            row = [rhythm[(off + i) % len(rhythm)] for i in range(k)]
            if row[0] == "-":
                row[0] = "x"
            for i, c in enumerate(row):
                if c not in "xX":
                    continue
                long = 1
                while i + long < k and row[i + long] == "-":
                    long += 1
                for j, p in enumerate(sorted(notes)):
                    self.add(at + i * step, long * step, p, v * (1.15 if c == "X" else 1), j * roll)

    def arp(self, chords, pattern, center=66, v=.6, step=.25, n=3):
        """Rozłożony akord: cyfra = który dźwięk od dołu (dalej oktawę wyżej), . = cisza."""
        row = pattern.replace(" ", "")
        for at, d, ch in chords:
            low = ch.close(center, n)
            for i in range(int(round(d / step))):
                c = row[(int(round(at / step)) + i) % len(row)]
                if c != ".":
                    k = int(c)
                    self.add(at + i * step, step, low[k % len(low)] + 12 * (k // len(low)), v * (1.1 if i % 4 == 0 else .9))

    def bass(self, chords, pattern, lo=28, v=.8, step=.5):
        """R = pryma, 5, 3, 8 = oktawa, 7, 6, a = wejście o pół tonu pod następny akord, - = trzyma, . = cisza."""
        for i, (at, d, ch) in enumerate(chords):
            r = ch.low(lo)
            after = chords[(i + 1) % len(chords)][2].low(lo)
            third = 3 if 3 in QUALITY[ch.kind] else 5 if "sus4" in ch.kind else 4
            seventh = 11 if "maj" in ch.kind else 10
            k = int(round(d / step))
            off = int(round((at % (len(pattern) * step)) / step))
            row = [pattern[(off + j) % len(pattern)] for j in range(k)]
            if row[0] in "-a":
                row[0] = "R"
            for j, c in enumerate(row):
                if c in "-.":
                    continue
                long = 1
                while j + long < k and row[j + long] == "-":
                    long += 1
                p = after - 1 if c == "a" else r + {"R": 0, "3": third, "5": 7, "8": 12, "7": seventh, "6": 9, "4": 5, "l": -5}[c]
                self.add(at + j * step, long * step, p, v * (1.0 if j % 2 == 0 else .9))

    def beat(self, rows, bar, bars=1, step=.25):
        """rows = {"K": "x...x...", ...}: x = zwykłe, X = mocne, o = cichutkie, . = nic."""
        s = self.song
        for name, row in rows.items():
            row = row.replace(" ", "")
            for i in range(int(round(bars * s.bar / step))):
                c = row[i % len(row)]
                if c != ".":
                    self.add(bar * s.bar + i * step, .2, DRUM[name], {"X": 1.0, "x": .78, "o": .36}[c])
        return self

    # nagranie --------------------------------------------------------------------------------------------

    def _timed(self, seed):
        r = np.random.default_rng(seed)
        out = []
        for at, d, p, v, late, art in sorted(self.notes, key=lambda n: (n[0], n[2])):
            t0 = max(self.song.time(at) + late + r.normal() * self.human, 0.0)
            t1 = self.song.time(at + d)
            t1 = t0 + max((t1 - self.song.time(at)) * self.gate, .03)
            out.append([t0, t1, int(p), float(np.clip(v * (1 + .05 * r.normal()), .05, 1.0)), art])
        last = {}                       # ta sama nuta jeszcze raz: poprzednia musi się skończyć
        for n in out:
            if n[2] in last and last[n[2]][1] > n[0] - .004:
                last[n[2]][1] = max(n[0] - .004, last[n[2]][0] + .01)
            last[n[2]] = n
        return out

    def _midi(self, notes, detune=0.0):
        kit = isinstance(self.prog, str)
        ch = 9 if kit else 0
        ev = [(0, 0, bytes([0xB0 | ch, 0, 0 if kit else self.bank])), (0, 1, bytes([0xC0 | ch, int(self.prog[4:]) if kit else self.prog]))]
        ev += [(0, 2, bytes([0xB0 | ch, c, v])) for c, v in ((101, 0), (100, 0), (6, 12), (38, 0), (11, 127))]
        bend = lambda s: int(np.clip(8192 + 8192 * (s + detune) / 12, 0, 16383))
        wheel = lambda t, s: ev.append((int(max(t, 0) * 1e4), 3, bytes([0xE0 | ch, bend(s) & 127, bend(s) >> 7])))
        wheel(0, 0)
        curved = not kit and (self.vib or self.glide or any(n[4] for n in notes))
        for i, (t0, t1, p, v, art) in enumerate(notes):
            ev.append((int(t0 * 1e4), 5, bytes([0x90 | ch, p, int(np.clip(v * 127, 1, 127))])))
            ev.append((int(t1 * 1e4), 4, bytes([0x80 | ch, p, 0])))
            if curved:
                scoop = 2.0 if "^" in art else self.glide
                for t in np.arange(0, t1 - t0, .012):
                    s = -scoop * np.exp(-t * (13 if "^" in art else 22)) if scoop else 0.0
                    s += self.vib * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - .28) * 3, 0, 1)
                    if "v" in art and t > (t1 - t0) - .16:
                        s -= 3 * (t - (t1 - t0 - .16)) / .16
                    wheel(t0 + t - (.004 if t == 0 else 0), s)
            if self.swell and t1 - t0 > .5:
                for t in np.arange(0, t1 - t0, .03):
                    ev.append((int((t0 + t) * 1e4), 3, bytes([0xB0 | ch, 11, int(84 + 43 * np.sin(np.pi * np.clip(t / (t1 - t0), 0, 1) ** .7))])))
            elif self.swell:
                ev.append((int(t0 * 1e4), 3, bytes([0xB0 | ch, 11, 112])))
        ev.sort(key=lambda e: (e[0], e[1]))
        out, last = b"\0\xff\x51\x03" + (1000000).to_bytes(3, "big"), 0
        for t, _, b in ev:
            out += _vlq(t - last) + b
            last = t
        out += _vlq(30000) + b"\xff\x2f\0"
        return b"MThd" + struct.pack(">IHHH", 6, 0, 1, 10000) + b"MTrk" + struct.pack(">I", len(out)) + out

    def _play(self, seed, detune=0.0):
        n = self.song.samples
        out = np.zeros((n, 2))
        notes = self._timed(seed)
        if callable(self.prog):
            memo = {}
            for t0, t1, p, v, _ in notes:
                key = (p, round(t1 - t0, 2), round(v * 6) / 6)
                if key not in memo:
                    memo[key] = self.prog(p, max(key[1], .04), key[2])
                x, i = memo[key] * v, int(t0 * SR)
                out[i:i + len(x)] += x[:max(n - i, 0)]
            return out
        data = self._midi(notes, detune)
        path = os.path.join(CACHE, hashlib.md5(data + SOUNDFONT.encode()).hexdigest())
        if not os.path.exists(path + ".npy"):
            tmp = f"{path}.{os.getpid()}"
            open(tmp + ".mid", "wb").write(data)
            subprocess.run(["fluidsynth", "-q", "-ni", "-R", "0", "-C", "0", "-g", "0.7", "-r", str(SR), "-o", "synth.dynamic-sample-loading=1", "-O", "float", "-T", "raw", "-F", tmp + ".raw", SOUNDFONT, tmp + ".mid"],
                           check=True, capture_output=True)
            np.save(tmp + ".npy", np.fromfile(tmp + ".raw", "<f4").reshape(-1, 2))
            os.replace(tmp + ".npy", path + ".npy")
            os.remove(tmp + ".raw")
            os.remove(tmp + ".mid")
        x = np.load(path + ".npy")[:n]
        out[:len(x)] = x
        return out

    def render(self):
        """Gotowa ścieżka stereo: zagrana, przepuszczona przez efekty, ustawiona na swoją głośność i miejsce."""
        seed = int(hashlib.md5((self.song.name + self.name).encode()).hexdigest()[:6], 16)
        if self.double:                 # dwie różne gitary: lewa i prawa
            a, b = (self._shape(self._play(seed + i, d).mean(axis=1, keepdims=True)) for i, d in ((0, -.035), (1, .035)))
            x = np.stack([a.mean(axis=1), b.mean(axis=1) * np.sqrt(np.mean(a ** 2) / max(np.mean(b ** 2), 1e-12))], axis=1)
        else:
            x = self._shape(self._play(seed))
            l, r = np.cos((self.pan + 1) * np.pi / 4), np.sin((self.pan + 1) * np.pi / 4)
            x = x * np.array([l, r]) * np.sqrt(2)
        loud = lufs(x)
        return x * 10 ** ((-20 + self.level - loud) / 20) if loud > -70 else x

    def _shape(self, x):
        for f in self.fx:
            x = f(x)
        return x


class Drums:
    """Zestaw z osobnymi mikrofonami: stopa, werbel, blaszki i reszta mają własną głośność i pogłos."""
    WHERE = {"K": "kick", "S": "snare", "s": "snare", "k": "snare", "h": "hats", "p": "hats", "H": "hats", "R": "hats", "B": "hats", "t": "hats", "m": "hats", "a": "hats"}

    def __init__(self, song, kit, kick=-4.0, snare=-5.0, hats=-14.0, perc=-9.0, snare_rev=.22, snare_fx=(), human=.004, group="podklad"):
        prog = "kit:%d" % kit
        self.song = song
        self.mic = {"kick": Track(song, "stopa", prog, level=kick, rev=.02, fx=(lambda x: eq(x, ("peak", 60, 3, 1), ("peak", 350, -4, 1), ("peak", 3500, 3, 1)),), human=human, group=group),
                    "snare": Track(song, "werbel", prog, level=snare, rev=snare_rev, fx=snare_fx, human=human, group=group),
                    "hats": Track(song, "blaszki", prog, level=hats, rev=.06, fx=(lambda x: eq(x, ("hp", 350)),), human=human, group=group),
                    "perc": Track(song, "tomy", prog, level=perc, rev=.2, human=human, group=group)}

    def beat(self, bar, bars, step=.25, **rows):
        for name, row in rows.items():
            name = name.lstrip("_")                                         # _1="..." = tom 1
            self.mic[self.WHERE.get(name, "perc")].beat({name: row}, bar, bars, step)
        return self

    def crash(self, *bars):
        for b in bars:
            self.beat(b, 1, self.song.bar, C="x")
        return self

    def fill(self, bar, at=2.0):
        """Przejście po tomach w ostatniej części taktu."""
        for i, k in enumerate("S1122233"[-int((self.song.bar - at) * 4):]):
            self.mic["perc" if k != "S" else "snare"].add(bar * self.song.bar + at + i * .25, .2, DRUM[k], .7 + .03 * i)
        return self


def gated(x, hold=.2):
    """Werbel z lat osiemdziesiątych: wielki pogłos ucięty nożyczkami."""
    wet = reverb(x, 1.8, pre=.004, dark=7000, seed=8)
    open_ = ndimage.maximum_filter1d((np.abs(x).max(axis=1) > np.abs(x).max() * .12).astype(float), int(hold * 2 * SR))
    late = np.roll(ndimage.uniform_filter1d(open_, int(.02 * SR)), int(hold * SR))
    return x + wet * late[:, None] * 1.4


def _vlq(n):
    out = [n & 127]
    n >>= 7
    while n:
        out.append(n & 127 | 128)
        n >>= 7
    return bytes(out[::-1])


# --- utwór ---------------------------------------------------------------------------------------------------

MAJOR, MINOR = (0, 2, 4, 5, 7, 9, 11), (0, 2, 3, 5, 7, 8, 10)


class Song:
    def __init__(self, name, title, bpm, bars, key="C", bar=4.0, swing=.5, swing16=.5, lead_in=0.0, tail=2.6, room=1.6, dark=5200, echo_step=.75, echo_back=.36):
        self.name, self.title, self.bpm, self.bars, self.bar, self.swing, self.swing16 = name, title, bpm, bars, float(bar), swing, swing16
        self.lead_in, self.room, self.dark, self.echo_step, self.echo_back = lead_in, room, dark, echo_step, echo_back
        root, minor = pitch(key.rstrip("m").lower() + "0") % 12, key.endswith("m")
        self.scale = {(root + k) % 12 for k in (MINOR if minor else MAJOR)}
        self.length = lead_in + bars * self.bar * 60 / bpm + tail
        self.samples = int(self.length * SR)
        self.tracks = []
        self.harmony = []               # wszystkie akordy: do sprawdzania melodii

    def time(self, beat):
        whole, q = divmod(beat, 1.0)
        for s, unit in ((self.swing, 1.0), (self.swing16, .5)):
            if s != .5:
                n, r = divmod(q + 1e-9, unit)
                r /= unit
                q = (n + (r * 2 * s if r < .5 else s + (r - .5) * 2 * (1 - s))) * unit
        return self.lead_in + (whole + q) * 60 / self.bpm

    def track(self, name, prog, **kw):
        return Track(self, name, prog, **kw)

    def chords(self, text, bar=0, times=1):
        out = []
        for _ in range(times):
            part = progression(text, self.bar, bar * self.bar)
            out += part
            bar += sum(c[1] for c in part) / self.bar
        self.harmony += [c for c in out if c not in self.harmony]
        return out

    def lint(self):
        """Szuka fałszów: długa nuta melodii o pół tonu od składnika akordu albo spoza gamy i akordu."""
        bad = []
        for tr in self.tracks:
            for at, d, p, art in tr.sung:
                for c0, cd, ch in self.harmony:
                    part = min(at + d, c0 + cd) - max(at, c0)
                    if part < .74:
                        continue
                    pc, tones = p % 12, ch.tones
                    if pc in tones:
                        continue
                    rub = [t for t in tones if (pc - t) % 12 == 1] or [t for t in tones if (t - pc) % 12 == 1 and "maj" not in ch.kind and (t - ch.root) % 12 == 0]
                    if rub or pc not in self.scale:
                        bad.append("%s: %s takt %d.%.2f na %s (%.2g)" % (tr.name, _name(p), at // self.bar + 1, at % self.bar + 1, ch.name, part))
        return bad

    def stems(self, group=None):
        """Suma ścieżek (z pogłosem i echem) jednej grupy albo wszystkich."""
        dry, wet, rep = (np.zeros((self.samples, 2)) for _ in range(3))
        kick = np.ones(self.samples)
        for tr in self.tracks:
            for at, *_, in (n for n in tr.notes if isinstance(tr.prog, str) and n[2] == 36):
                i = int(self.time(at) * SR)
                t = np.arange(min(int(.32 * SR), self.samples - i)) / SR
                kick[i:i + len(t)] = np.minimum(kick[i:i + len(t)], 1 - np.exp(-t * 9) * np.clip(1.2 - t * 1.2, 0, 1))
        for tr in self.tracks:
            if not tr.notes or (group is not None and tr.group != group):
                continue
            x = tr.render()
            if tr.duck:
                x = x * (1 - tr.duck * (1 - kick))[:, None]
            dry += x
            wet += x * tr.rev
            rep += x * tr.dly
        if np.any(rep):
            rep = echo(rep, self.echo_step * 60 / self.bpm, self.echo_back)
            wet += rep * .25
        return dry + rep + reverb(eq(wet, ("hp", 180)), self.room, dark=self.dark) * 2.2


def _name(p):
    return ["c", "c#", "d", "eb", "e", "f", "f#", "g", "ab", "a", "bb", "b"][p % 12] + str(p // 12 - 1)


BANDS = (63, 125, 250, 500, 1000, 2000, 4000, 8000, 14000)
SHAPE = np.array((-3, -1, 0, -1, -3, -6, -10, -14, -20), float)       # jak rozkłada się dźwięk w dobrze zmiksowanej piosence


def balance(x, most=3.5):
    """Wyrównanie barwy: połowa drogi do SHAPE, najwyżej o kilka decybeli."""
    m = x.mean(axis=1)
    n = len(m) // 8192
    p = np.mean(np.abs(np.fft.rfft(m[:n * 8192].reshape(n, 8192) * np.hanning(8192), axis=1)) ** 2, axis=0)
    f = np.fft.rfftfreq(8192, 1 / SR)
    have = np.array([10 * np.log10(p[(f >= b / 2 ** .5) & (f < b * 2 ** .5)].sum() + 1e-12) for b in BANDS])
    fix = np.clip(.5 * ((SHAPE - SHAPE[:7].mean()) - (have - have[:7].mean())), -most, most)
    taps = signal.firwin2(2047, [0, *BANDS, SR / 2], [10 ** (v / 20) for v in (fix[0], *fix, fix[-1])], fs=SR)
    return np.stack([signal.oaconvolve(x[:, c], taps)[1023:1023 + len(x)] for c in range(x.shape[1])], axis=1)


def narrow(x, side=-8.0):
    """Nie za szeroko: w grze głośnik bywa z boku i wtedy słychać głównie jedną stronę."""
    m, s = x.mean(axis=1), (x[:, 0] - x[:, 1]) / 2
    s = s * min(1, 10 ** (side / 20) * np.sqrt(np.mean(m ** 2) / max(np.mean(s ** 2), 1e-12)))
    return np.stack([m + s, m - s], axis=1)


def master(x, target, ceiling=.93, glue=True):
    """Barwa, szerokość, lekki klej i głośność docelowa (LUFS) z ogranicznikiem, który nie charczy."""
    if glue:
        x = narrow(balance(x))
        x = x * 10 ** ((-16 - lufs(x)) / 20)
        x = compress(x, -17, 1.8, .02, .18)
    gain = target - lufs(x)
    for _ in range(4):
        y = limit(x * 10 ** (gain / 20), ceiling)
        gain += min(target - lufs(y), 1.5)
    return y


def write(path, x, quality=4):
    """OGG; ta sama muzyka zawsze daje ten sam plik."""
    raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(x.shape[1] if x.ndim == 2 else 1), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", str(quality), path], input=raw, check=True)
