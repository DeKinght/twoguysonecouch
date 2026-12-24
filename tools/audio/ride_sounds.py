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
