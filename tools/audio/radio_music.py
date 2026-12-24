"""Muzyka do radia w busie (assets/audio/radio/*.ogg), liczona z niczego: cztery stacje po dwa kawałki i dżingiel.
python tools/audio/radio_music.py      potrzebne: numpy, ffmpeg

Każdy kawałek to 16 taktów granych przez: perkusję, bas, akordy i melodię. Melodia losuje nuty z gamy,
ale trzyma motyw: takty 1-2 wracają w 5-6 i 9-10, a co cztery takty kończy się na prymie.
"""
import os
import subprocess

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/radio")
os.makedirs(OUT, exist_ok=True)


def hz(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def lp(x, cut, order=4):
    f = np.fft.rfft(x)
    return np.fft.irfft(f / (1 + (np.fft.rfftfreq(len(x), 1 / SR) / cut) ** order), len(x))


def hp(x, cut):
    return x - lp(x, cut, 2)


def adsr(n, a, d, s, r):
    t = np.arange(n) / SR
    e = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / d))
    k = min(int(r * SR), n)
    e[-k:] *= np.linspace(1, 0, k)
    return e


def saw(f, t):
    return 2 * ((f * t) % 1) - 1


class Band:
    """Instrumenty: (nuta MIDI, czas [s]) -> próbki."""

    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)

    def kick(self, d=0.3):
        t = np.arange(int(d * SR)) / SR
        return np.sin(2 * np.pi * (48 * t + 9 * (1 - np.exp(-t * 32)))) * np.exp(-t * 11)

    def snare(self, d=0.22, tone=190):
        t = np.arange(int(d * SR)) / SR
        return hp(self.rng.normal(size=len(t)), 1400) * np.exp(-t * 20) * 0.5 + np.sin(2 * np.pi * tone * t) * np.exp(-t * 26) * 0.5

    def hat(self, d=0.05):
        t = np.arange(int(d * SR)) / SR
        return hp(self.rng.normal(size=len(t)), 6500) * np.exp(-t * 80) * 0.35

    def shaker(self, d=0.09):
        t = np.arange(int(d * SR)) / SR
        return hp(self.rng.normal(size=len(t)), 5000) * np.sin(np.pi * t / d) ** 2 * 0.22

    def bass(self, n, d, dirty=False):
        t = np.arange(int(d * SR)) / SR
        x = lp(saw(hz(n), t) + 0.7 * np.sin(2 * np.pi * hz(n) * t), 520 if not dirty else 900)
        return (np.tanh(x * 2.5) if dirty else x) * adsr(len(t), 0.005, 0.25, 0.55, 0.03)

    def pad(self, n, d):
        t = np.arange(int(d * SR)) / SR
        x = sum(saw(hz(n) * k, t) for k in (0.995, 1.0, 1.006))
        return lp(x, 1500) * adsr(len(t), 0.05, 0.6, 0.6, 0.08) * 0.3

    def ep(self, n, d):
        """Elektryczne pianino."""
        t = np.arange(int(d * SR)) / SR
        m = np.sin(2 * np.pi * hz(n) * 2 * t) * np.exp(-t * 5) * 1.1
        return np.sin(2 * np.pi * hz(n) * t + m) * adsr(len(t), 0.004, 0.5, 0.35, 0.06) * 0.6

    def lead(self, n, d):
        t = np.arange(int(d * SR)) / SR
        v = hz(n) * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 4 - 0.4, 0, 1))
        ph = np.cumsum(v) / SR
        return lp(np.where(ph % 1 < 0.35, 1.0, -1.0) + saw(1, ph * 1.005), 3200) * adsr(len(t), 0.01, 0.2, 0.7, 0.04) * 0.38

    def pluck(self, n, d):
        """Szarpana struna (gitara, banjo)."""
        size = max(int(SR / hz(n)), 2)
        x = self.rng.uniform(-1, 1, size)
        total = int(min(d * 1.8, 1.6) * SR)
        rows = [x]
        for _ in range(total // size + 1):
            x = 0.498 * (x + np.roll(x, -1))
            rows.append(x)
        y = np.concatenate(rows)[:total]
        y[-400:] *= np.linspace(1, 0, 400)
        return y * 0.8

    def steel(self, n, d):
        """Płacząca gitara hawajska: wjeżdża w nutę od dołu i mocno drży."""
        t = np.arange(int(d * SR)) / SR
        f = hz(n - 2 * np.exp(-t * 9)) * (1 + 0.009 * np.sin(2 * np.pi * 5 * t) * np.clip(t * 3, 0, 1))
        ph = 2 * np.pi * np.cumsum(f) / SR
        return (np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)) * adsr(len(t), 0.03, 0.8, 0.6, 0.1) * 0.5

    def power(self, n, d):
        t = np.arange(int(d * SR)) / SR
        x = sum(saw(hz(n + k) * q, t) for k in (0, 7, 12) for q in (0.997, 1.003))
        return lp(np.tanh(x * 1.8), 2600) * adsr(len(t), 0.004, 0.6, 0.75, 0.03) * 0.5

    def flute(self, n, d):
        t = np.arange(int(d * SR)) / SR
        breath = lp(self.rng.normal(size=len(t)), 3000) * 0.05
        return (np.sin(2 * np.pi * hz(n) * t + 0.12 * np.sin(2 * np.pi * 5 * t)) + breath) * adsr(len(t), 0.04, 0.5, 0.8, 0.07) * 0.5


MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]
PENTA = [0, 2, 4, 7, 9]
BLUES = [0, 3, 5, 6, 7, 10]


def melody(rng, scale, root, rhythm):
    """Szesnaście taktów: (takt, ćwierćnuta, nuta, długość)."""
    def bar(start):
        at, out, k = 0.0, [], start
        for d in rhythm[rng.integers(len(rhythm))]:
            if d > 0:
                k = int(np.clip(k + rng.integers(-2, 3), 0, len(scale) * 2 - 1))
                out.append((at, root + 12 * (k // len(scale)) + scale[k % len(scale)], d))
            at += abs(d)
        return out
    theme = [bar(3), bar(4)]
    song = []
    for b in range(16):
        notes = theme[b % 4] if b % 4 < 2 and b < 14 else bar(4)
        if b % 4 == 3:
            notes = notes[:-1] + [(notes[-1][0], root + (12 if b < 15 else 0), notes[-1][2])] if notes else notes
        song += [(b, *n) for n in notes]
    return song


def song(name, seed, bpm, style, key, chords, scale, swing=0.0):
    b = Band(seed)
    rng = b.rng
    beat = 60.0 / bpm
    bars = 16
    total = int(bars * 4 * beat * SR)
    mix = {k: np.zeros(total + SR * 3) for k in ("drums", "bass", "chords", "lead")}

    def put(track, x, bar_no, q, gain=1.0):
        if swing and abs(q % 1 - 0.5) < 0.01:
            q += swing
        i = int((bar_no * 4 + q) * beat * SR)
        mix[track][i:i + len(x)] += x * gain

    for n in range(bars):
        root, kind = chords[n % len(chords)]
        r = key + root
        third = 3 if kind == "m" else 4
        notes = [r, r + third, r + 7] + ([r + 10] if kind == "7" else [])
        if style == "synth":
            for q in range(4):
                put("drums", b.kick(), n, q, 0.9)
                put("drums", b.hat(), n, q + 0.5, 0.8)
            for q in (1, 3):
                put("drums", b.snare(0.3), n, q, 0.8)
            for e in range(8):
                put("bass", b.bass(r - 24 + (12 if e % 2 else 0), beat * 0.45), n, e / 2, 0.8)
            for x in notes:
                put("chords", b.pad(x, beat * 4), n, 0, 0.55)
            for e in range(16):
                put("chords", b.pluck(notes[e % 3] + 12, beat * 0.25), n, e / 4, 0.16)
        elif style == "country":
            for q in (0, 2):
                put("bass", b.bass(r - 24 + (0 if q == 0 else 7), beat * 0.9), n, q, 0.8)
                put("drums", b.kick(), n, q, 0.5)
            for q in (1, 3):
                put("drums", b.snare(0.12, 240), n, q, 0.3)
                for x in notes:
                    put("chords", b.pluck(x, beat), n, q, 0.32)
            for e in range(8):
                put("drums", b.shaker(), n, e / 2, 0.6)
        elif style == "bossa":
            for q, g in ((0, 1), (1.5, 0.6), (2, 1), (3.5, 0.6)):
                put("drums", b.kick(0.2), n, q, 0.45 * g)
                put("bass", b.bass(r - 24 + (0 if q < 2 else 7), beat * (1.4 if q in (0, 2) else 0.45)), n, q, 0.6)
            for q in ((0, 1.5, 3) if n % 2 == 0 else (1, 2.5)):
                put("drums", b.snare(0.05, 900), n, q, 0.35)
            for e in range(8):
                put("drums", b.shaker(), n, e / 2, 0.9)
            for q in ((0, 1.5, 3) if n % 2 == 0 else (0.5, 2, 3.5)):
                for x in notes + [r + (10 if kind == "m" else 11)]:
                    put("chords", b.ep(x, beat * 0.9), n, q, 0.26)
        elif style == "rock":
            for q in (0, 2, 2.5):
                put("drums", b.kick(), n, q, 1.0)
            for q in (1, 3):
                put("drums", b.snare(0.3), n, q, 1.0)
            for e in range(8):
                put("drums", b.hat(0.09), n, e / 2, 0.9)
                put("bass", b.bass(r - 24, beat * 0.45, True), n, e / 2, 0.55)
            for q, d in ((0, 1.4), (1.5, 0.9), (2.5, 1.4)):
                put("chords", b.power(r - 12, beat * d), n, q, 0.42)
            if n % 4 == 3:
                for e in range(6):
                    put("drums", b.snare(0.15, 220 - 18 * e), n, 2.5 + e / 4, 0.7)
    voice = {"synth": b.lead, "country": b.steel, "bossa": b.flute, "rock": b.lead}[style]
    rhythm = {"synth": [[1, 0.5, 0.5, 1, 1], [1.5, 0.5, 2], [-0.5, 0.5, 0.5, 0.5, 2]],
              "country": [[1, 1, 2], [1.5, 0.5, 1, 1], [3, 1]],
              "bossa": [[1.5, 1, 1.5], [0.5, 1, 0.5, 2], [-1, 0.5, 0.5, 2]],
              "rock": [[0.5, 0.5, 0.5, 0.5, 2], [1.5, 1.5, 1], [-0.5, 0.5, 0.5, 0.5, 1, 1]]}[style]
    for bar_no, q, n, d in melody(rng, scale, key + (12 if style != "country" else 7 + 0), rhythm):
        put("lead", voice(n, d * beat * 0.96), bar_no, q, 0.42)
    out = mix["drums"] * 0.75 + mix["bass"] * 0.7 + mix["chords"] * 0.9 + mix["lead"] * 0.95
    if style != "rock":
        wet = np.zeros_like(out)   # echo
        for k, g in ((0.75, 0.3), (1.5, 0.13)):
            i = int(k * beat * SR)
            wet[i:] += (mix["lead"] + 0.4 * mix["chords"])[:-i] * g
        out += lp(wet, 2500)
    # Ogon ostatniego taktu wraca na początek - pętla bez dziury.
    out[:SR * 3] += out[total:total + SR * 3]
    save(name, out[:total])


def save(name, x):
    x = hp(lp(x, 7500), 70)           # głośniczek w desce rozdzielczej
    x = np.tanh(x / np.percentile(np.abs(x), 99.5) * 1.1) * 0.75
    raw = (x * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "3", f"{OUT}/{name}.ogg"], input=raw, check=True)


def tuning():
    """Kręcenie gałką: szum z przejeżdżającymi gwizdami."""
    rng = np.random.default_rng(3)
    t = np.arange(int(0.7 * SR)) / SR
    x = hp(lp(rng.normal(size=len(t)), 5000), 500) * 0.5
    x += np.sin(2 * np.pi * np.cumsum(700 + 1500 * np.sin(t * 9) ** 2) / SR) * np.exp(-((t - 0.35) / 0.13) ** 2) * 0.5
    save("strojenie", x * np.sin(np.pi * t / 0.7) ** 0.5)


m, M, d7 = "m", "", "7"
song("regret_1", 101, 104, "synth", 57, [(0, m), (-4, M), (3, M), (-2, M)], MINOR)
song("regret_2", 102, 116, "synth", 52, [(0, m), (3, M), (-2, M), (5, M)], MINOR)
song("whine_1", 201, 84, "country", 55, [(0, M), (5, M), (0, M), (7, d7), (5, M), (0, M), (7, d7), (0, M)], PENTA, 0.12)
song("whine_2", 202, 96, "country", 50, [(0, M), (0, d7), (5, M), (0, M), (7, d7), (5, M), (0, M), (7, d7)], PENTA, 0.12)
song("hold_1", 301, 126, "bossa", 53, [(2, m), (7, d7), (0, M), (0, M), (2, m), (7, d7), (0, M), (9, m)], MAJOR)
song("hold_2", 302, 112, "bossa", 57, [(0, m), (5, m), (7, d7), (0, m)], MINOR)
song("freedom_1", 401, 132, "rock", 52, [(0, M), (3, M), (5, M), (0, M)], BLUES)
song("freedom_2", 402, 148, "rock", 57, [(0, M), (0, M), (5, M), (7, M)], BLUES)
tuning()
