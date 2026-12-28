"""Szum strojenia radia w busie (assets/audio/radio/strojenie.ogg) i proste instrumenty liczone z niczego, z których korzysta
minigame_music.py. Same kawałki na stacjach robi radio_songs.py.
python tools/audio/radio_music.py      potrzebne: numpy, ffmpeg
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


def melody(rng, scale, root, rhythm):
    """Szesnaście taktów: (takt, ćwierćnuta, nuta, długość). Takty 1-2 wracają w 5-6 i 9-10, co cztery takty kończy się na prymie."""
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


if __name__ == "__main__":
    tuning()
