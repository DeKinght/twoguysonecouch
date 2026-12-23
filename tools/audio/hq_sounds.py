"""Dźwięki rzeczy w Siedzibie (assets/audio/hq/*.wav): kran, prysznic, spłuczka, suszarka, dystrybutor, ekspres, kompresor.
python tools/audio/hq_sounds.py      potrzebne: numpy
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/hq")
rng = np.random.default_rng(12)


def t(d):
    return np.arange(int(d * SR)) / SR


def hiss(d, lo, hi, order=4):
    """Szum w paśmie; liczony w dziedzinie częstotliwości, więc koniec pasuje do początku (pętla)."""
    n = int(d * SR)
    f = np.fft.rfft(rng.normal(0, 1, n))
    q = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
    f *= 1 / (1 + (lo / q) ** order) / (1 + (q / hi) ** order)
    x = np.fft.irfft(f, n)
    return x / np.max(np.abs(x))


def wob(d, k, a, seed):
    """Powolne falowanie głośności złożone z całkowitej liczby okresów."""
    r = np.random.default_rng(seed)
    x = t(d)
    return 1 + a * sum(np.sin(2 * np.pi * r.integers(1, k) * x / d + r.uniform(0, 6)) for _ in range(6)) / 6


def plops(d, n, lo, hi, seed, gain=1.0):
    r = np.random.default_rng(seed)
    out = np.zeros(int(d * SR))
    for _ in range(n):
        l = r.uniform(0.03, 0.09)
        x = t(l)
        f0 = r.uniform(lo, hi)
        s = np.sin(2 * np.pi * (f0 * x + f0 * 2.4 * x * x)) * np.exp(-x / (l * 0.3)) * r.uniform(0.3, 1) * gain
        i = r.integers(0, len(out))
        k = np.arange(i, i + len(s)) % len(out)
        out[k] += s
    return out


def save(name, x, peak):
    x = x / np.max(np.abs(x)) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def env(d, *pts):
    return np.interp(t(d), [p[0] for p in pts], [p[1] for p in pts])


save("kran", hiss(2.4, 900, 6500) * wob(2.4, 14, .25, 1) * .6 + plops(2.4, 70, 380, 900, 2, .35), .40)
save("prysznic", hiss(3.0, 1200, 9000, 2) * wob(3.0, 18, .15, 3) + hiss(3.0, 200, 900) * .35 + plops(3.0, 160, 500, 1600, 4, .22), .50)
d = 4.4
save("spluczka", hiss(d, 180, 3200, 2) * env(d, (0, 0), (.12, 1), (1.6, .85), (2.7, .25), (4.4, 0)) + hiss(d, 90, 380) * env(d, (0, 0), (.5, .5), (1.9, .9), (2.6, 0), (4.4, 0))
     + plops(d, 60, 140, 420, 5, .8) * env(d, (0, 0), (.6, .3), (2.0, 1), (3.0, .2), (4.4, 0)) + hiss(d, 2500, 9000) * env(d, (0, 0), (2.2, .05), (3.2, .16), (4.4, 0)), .60)
x = t(2.0)
save("suszarka", hiss(2.0, 350, 4800, 2) + .28 * np.sin(2 * np.pi * 212 * x) + .16 * np.sin(2 * np.pi * 424 * x) + .1 * np.sin(2 * np.pi * 1270 * x), .50)
save("bul", plops(2.2, 26, 120, 260, 7) * env(2.2, (0, .2), (.3, 1), (1.6, 1), (2.2, 0)) + hiss(2.2, 1200, 5200) * .22 * env(2.2, (0, 0), (.1, 1), (1.5, 1), (1.7, 0), (2.2, 0)), .55)
d = 4.0
x = t(d)
save("ekspres", (.5 * np.sign(np.sin(2 * np.pi * 50 * x)) * hiss(d, 80, 700) + .3 * np.sin(2 * np.pi * 100 * x)) * env(d, (0, 0), (.1, 1), (1.4, 1), (1.6, .2), (4, 0))
     + hiss(d, 2600, 11000) * env(d, (0, 0), (1.5, 0), (1.7, 1), (3.0, .8), (3.4, .1), (4, 0)) + plops(d, 26, 500, 1100, 9, .4) * env(d, (0, 0), (2.8, 0), (3.1, 1), (4, 0)), .50)
d = 2.0
x = t(d)
beat = np.abs(np.sin(2 * np.pi * 9 * x)) ** 3
save("kompresor", hiss(d, 90, 1100, 2) * (.35 + .65 * beat) + .4 * np.sin(2 * np.pi * 54 * x) * (.5 + .5 * beat) + hiss(d, 2500, 7000) * .12, .55)
