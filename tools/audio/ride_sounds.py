"""Dźwięki pasażera (assets/audio/items): szust.wav - rzut ulotką, klapka.wav - ulotka wpada do skrzynki.
python tools/audio/ride_sounds.py      potrzebne: numpy
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/items")
rng = np.random.default_rng(11)


def band(x, lo, hi):
    f = np.fft.rfft(x)
    hz = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(f * np.exp(-(np.log(np.maximum(hz, 1) / np.sqrt(lo * hi)) / np.log(hi / lo) * 1.7) ** 2), len(x))


def save(name, x, peak):
    x = x / np.max(np.abs(x)) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def main():
    n = int(0.24 * SR)
    t = np.arange(n) / SR
    env = np.sin(np.pi * np.clip(t / 0.24, 0, 1)) ** 2
    save("szust", (band(rng.normal(size=n), 700, 3500) * env) + 0.4 * band(rng.normal(size=n), 2500, 7000) * env ** 3, 0.5)
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for at, gain, hz in ((0.0, 1.0, 640), (0.09, 0.55, 720), (0.15, 0.25, 690)):   # blaszana klapka: raz mocno, dwa razy odbija
        x = t - at
        on = x >= 0
        hit = sum(np.sin(2 * np.pi * hz * k * x) * np.exp(-x * d) / k ** 0.6 for k, d in ((1, 22), (2.76, 34), (5.4, 55), (8.9, 80)))
        out += np.where(on, hit * gain + rng.normal(size=n) * np.exp(-np.clip(x, 0, 1) * 160) * gain * 0.8, 0)
    save("klapka", out, 0.7)


main()


def instruments():
    """Jedna nuta C4 na instrument; ItemQuirk zmienia wysokość."""
    hz = 261.63
    t = np.arange(int(1.6 * SR)) / SR
    y = sum(np.sin(2 * np.pi * hz * k * np.sqrt(1 + 0.0006 * k * k) * t * d) * np.exp(-t * (2.2 + 0.9 * k)) / k ** 1.15
            for k in range(1, 12) for d in (1.0, 1.004))   # dwie struny, lekko rozstrojone
    knock = band(rng.normal(size=len(t)), 150, 900) * np.exp(-t * 90) * 1.5
    save("klawisz", (y + knock) * np.minimum(t / 0.002, 1), 0.7)
    # Szarpnięta struna (Karplus-Strong).
    n = int(1.3 * SR)
    p = int(SR / (hz / 2))
    buf = band(rng.normal(size=p), 100, 4000)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = 0.4985 * (buf[i % p] + buf[(i + 1) % p])
    save("struna", out * np.linspace(1, 0, n) ** 0.5, 0.7)
    t = np.arange(int(0.9 * SR)) / SR
    y = sum(np.sign(np.sin(2 * np.pi * hz * m * t)) for m in (1.0, 1.007, 1.26))
    f = np.fft.rfft(y)
    f /= 1 + (np.fft.rfftfreq(len(y), 1 / SR) / 2600) ** 4
    save("akordeon", np.fft.irfft(f, len(y)) * np.clip(t / 0.05, 0, 1) * np.clip((0.9 - t) / 0.4, 0, 1), 0.45)
    t = np.arange(int(3.0 * SR)) / SR
    save("gong", sum(np.sin(2 * np.pi * 196 * r * t) * np.exp(-t * d) * a for r, d, a in ((0.5, 1.0, .7), (1, 1.2, 1), (1.19, 1.6, .7), (1.5, 2.1, .5), (2.0, 2.4, .6), (2.74, 4, .3), (3.76, 6, .2))) * np.minimum(t / 0.003, 1), 0.7)


instruments()


def river():
    """rzeka.wav - spokojny nurt z bulgotaniem (pętla 8 s), wodospad.wav - huk spadającej wody (pętla 5 s)."""
    def loop(x, fade):
        k = int(fade * SR)
        w = np.linspace(0, 1, k)
        y = x[:-k].copy()
        y[:k] = y[:k] * np.sqrt(w) + x[-k:] * np.sqrt(1 - w)
        return y
    n = int(9 * SR)
    t = np.arange(n) / SR
    slow = lambda hz, seed: np.interp(t, np.arange(int(12 * hz)) / hz, np.random.default_rng(seed).random(int(12 * hz)))
    x = band(rng.normal(size=n), 260, 1400) * (0.55 + 0.45 * slow(2.3, 1)) + 0.45 * band(rng.normal(size=n), 1400, 5200) * (0.3 + 0.7 * slow(3.7, 2)) ** 2
    x /= np.max(np.abs(x))
    for _ in range(95):         # bąbelki: krótkie, rosnące gwizdki
        i, d, f = rng.integers(0, n - SR // 4), rng.uniform(.03, .11), rng.uniform(320, 1250)
        q = np.arange(int(d * SR)) / SR
        x[i:i + len(q)] += np.sin(2 * np.pi * (f * q + f * 2.2 * q * q)) * np.sin(np.pi * q / d) ** 2 * rng.uniform(.03, .16)
    save("rzeka", loop(x, 1.0), 0.6)
    n = int(6 * SR)
    t = np.arange(n) / SR
    x = band(rng.normal(size=n), 90, 700) + 0.8 * band(rng.normal(size=n), 700, 4500) * (0.75 + 0.25 * slow(7, 3))
    save("wodospad", loop(x, 1.0), 0.75)


river()
