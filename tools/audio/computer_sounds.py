"""Dźwięki komputera Kanapa 98 (assets/audio/ui/komp_*.wav), liczone z niczego.
python tools/audio/computer_sounds.py      potrzebne: numpy
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/ui")
rng = np.random.default_rng(98)


def t(d):
    return np.arange(int(d * SR)) / SR


def ring(d, hz, decay, phase=0.0):
    x = t(d)
    return np.sin(2 * np.pi * hz * x + phase) * np.exp(-x / decay)


def band(x, lo, hi):
    f = np.fft.rfft(x)
    hz = np.fft.rfftfreq(len(x), 1 / SR)
    f *= 1 / (1 + (lo / np.maximum(hz, 1)) ** 4) / (1 + (hz / hi) ** 4)
    return np.fft.irfft(f, len(x))


def mix(out, x, at):
    i = int(at * SR)
    n = min(len(x), len(out) - i)
    out[i:i + n] += x[:n]


def save(name, x, peak):
    x = x / np.max(np.abs(x)) * peak
    fade = min(len(x), int(0.004 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(f"{OUT}/komp_{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def click(body, tick, soft):
    """Mikroprzełącznik myszy: krótki trzask, metaliczna blaszka i stuk obudowy."""
    d = 0.07
    x = band(rng.uniform(-1, 1, int(d * SR)), 1800, 9000) * np.exp(-t(d) / 0.0016) * 1.0
    x += ring(d, tick, 0.004) * 0.55 + ring(d, tick * 1.62, 0.0022) * 0.3
    x += ring(d, body, 0.013) * soft + ring(d, body * 2.1, 0.007) * soft * 0.5
    x[:12] *= np.linspace(0, 1, 12)
    return x


def pop(f0, f1):
    x = t(0.12)
    hz = f1 + (f0 - f1) * np.exp(-x / 0.018)
    return np.sin(2 * np.pi * np.cumsum(hz) / SR) * np.exp(-x / 0.03) * np.minimum(1, x / 0.002)


def beep():
    x = t(0.13)
    s = np.sign(np.sin(2 * np.pi * 988 * x)) * np.minimum(1, x / 0.002) * np.minimum(1, (0.13 - x) / 0.006)
    return band(s, 300, 5000)


def disk():
    """Dysk twardy: rozpędzanie talerzy i terkotanie głowicy."""
    d = 2.3
    x = t(d)
    hz = 118 * (1 - np.exp(-x / 0.35))
    out = np.sin(2 * np.pi * np.cumsum(hz) / SR) * 0.05 + band(rng.uniform(-1, 1, len(x)), 200, 1400) * 0.1 * (1 - np.exp(-x / 0.3))
    at = 0.18
    while at < d - 0.15:
        for _ in range(rng.integers(2, 9)):
            mix(out, (band(rng.uniform(-1, 1, 900), 500, 3200) * np.exp(-np.arange(900) / SR / 0.003) + np.resize(ring(901 / SR, rng.uniform(420, 640), 0.006), 900) * 0.5)
                * rng.uniform(0.35, 0.8), at)
            at += rng.uniform(0.016, 0.034)
        at += rng.uniform(0.04, 0.2)
    return out * np.minimum(1, (d - x) / 0.25)


def chime():
    """Fanfara startowa: ciepły akord rozłożony od dołu, z dzwonkiem na górze i pogłosem."""
    d = 3.0
    out = np.zeros(int(d * SR))
    for at, hz, amp in [(0.0, 155.56, 0.9), (0.0, 233.08, 0.6), (0.12, 311.13, 0.65), (0.27, 466.16, 0.6), (0.42, 392.0, 0.5),
                        (0.57, 622.25, 0.6), (0.78, 932.33, 0.42), (0.78, 783.99, 0.3)]:
        n = t(d - at)
        env = np.minimum(1, n / 0.012) * np.exp(-n / 0.85)
        v = sum(np.sin(2 * np.pi * hz * k * n * det) / k ** 1.7 for k in (1, 2, 3, 4) for det in (0.9985, 1.0015))
        v += np.sin(2 * np.pi * hz * n + 1.6 * np.exp(-n / 0.12) * np.sin(2 * np.pi * hz * 3.5 * n)) * 0.7
        mix(out, v * env * amp, at)
    wet = np.zeros_like(out)
    for delay, g in [(0.031, 0.35), (0.047, 0.3), (0.083, 0.26), (0.127, 0.22), (0.211, 0.17), (0.307, 0.12)]:
        i = int(delay * SR)
        wet[i:] += out[:-i] * g
    out = band(out + wet, 60, 6500)
    return out * np.minimum(1, (d - t(d)) / 0.5)


save("klik", click(210, 3100, 0.75), 0.6)
save("puszczenie", click(330, 4300, 0.35), 0.34)
save("okno", pop(900, 380), 0.3)
save("zamkniecie", pop(300, 620), 0.24)
save("bip", beep(), 0.22)
save("dysk", disk(), 0.35)
save("start", chime(), 0.5)
