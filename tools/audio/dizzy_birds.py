"""Skowronki krążące nad głową powalonej postaci (DizzyStars) -> assets/audio/player/dizzy_birds.wav
(syntetyczne, 32 kHz mono, pętla bez szwu: wszystko, co wystaje za koniec, zawija się na początek).

    python tools/audio/dizzy_birds.py
"""
import wave
from pathlib import Path

import numpy as np

SR = 32000
LOOP = 4.8
OUT = Path(__file__).resolve().parents[2] / "assets/audio/player/dizzy_birds.wav"
rng = np.random.default_rng(11)
N = int(LOOP * SR)


def note(points, d, wobble=0.0, rate=0.0):
    """Gwizd: wysokość [Hz] idzie po `points` przez `d` sekund; wobble/rate = szybkie drżenie wysokości."""
    t = np.arange(int(d * SR)) / SR
    u = t / d
    f = np.exp(np.interp(u, np.linspace(0, 1, len(points)), np.log(points)))
    f = np.convolve(np.pad(f, 40, "edge"), np.ones(81) / 81, "valid")  # bez kantów na załamaniach
    f = f * (1 + wobble * np.sin(2 * np.pi * rate * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + .16 * np.sin(2 * ph + .4) + .04 * np.sin(3 * ph)
    return x * np.sin(np.pi * u ** .75) ** 1.3


def put(dst, x, at, gain):
    np.add.at(dst, (int(at * SR) + np.arange(len(x))) % N, x * gain)


def tweets(dst, at, f, n, gain, gap=.17):
    """Ćwir-ćwir-ćwir: krótkie łuki w górę i w dół."""
    for i in range(n):
        k = f * rng.uniform(.98, 1.02)
        put(dst, note([k * .74, k * 1.12, k, k * .7], .095), at + i * gap, gain * rng.uniform(.85, 1))


def trill(dst, at, f0, f1, n, gain, rate=17.0):
    """Skowroni trel: szybka seria krótkich zjazdów, cały trel zmienia wysokość z f0 na f1."""
    for i in range(n):
        u = i / max(n - 1, 1)
        k = f0 * (f1 / f0) ** u
        put(dst, note([k * 1.16, k, k * .86], .042), at + i / rate, gain * (.55 + .45 * np.sin(np.pi * (u * .8 + .15))))


def warble(dst, at, points, d, gain):
    """Zawijas: jeden dłuższy, drżący gwizd."""
    put(dst, note(points, d, .045, 27.0), at, gain)


def main():
    a, b, c = np.zeros(N), np.zeros(N), np.zeros(N)
    # Pierwszy ptak (najniższy) trzyma rytm, drugi treluje w przerwach, trzeci (cichy, najwyższy) jest dalej.
    for bar in range(2):
        o = bar * LOOP / 2
        tweets(a, o + .00, 3300 if bar == 0 else 3500, 3, 1.0)
        warble(a, o + .55, [3000, 3900, 3300, 4100] if bar == 0 else [3900, 3200, 4200, 3100], .26, .8)
        tweets(a, o + 1.25, 3700 if bar == 0 else 3200, 2, .9)
        trill(b, o + .82, 4900, 4100 if bar == 0 else 5400, 8, .62)
        warble(b, o + 1.62, [4300, 5200, 4600], .16, .55)
        trill(b, o + 1.80, 4300, 5100 if bar == 0 else 3900, 9, .6, 19.0)
        tweets(c, o + .30, 5700, 2, .3, .13)
        trill(c, o + 1.42, 6200, 5600, 6, .26, 21.0)
    x = a + b + c
    # Odrobina pogłosu (splot kołowy - ogon też się zawija).
    t = np.arange(int(.35 * SR)) / SR
    ir = rng.standard_normal(len(t)) * np.exp(-t / .06)
    ir /= np.sqrt((ir ** 2).sum())
    x = x + .16 * np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, N), N)
    x = x / np.abs(x).max() * .7
    with wave.open(str(OUT), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(OUT.name, LOOP, "s, RMS %.1f dB" % (20 * np.log10(np.sqrt((x ** 2).mean()))), "szew %.4f" % abs(x[0] - x[-1]))


if __name__ == "__main__":
    main()
