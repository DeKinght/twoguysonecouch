"""Dźwięki telefonu służbowego (assets/audio/ui/tel_*.wav), liczone z niczego: dzwonek polifoniczny, wibracja,
odebranie, rozłączenie, sukces, porażka i gadanie w słuchawce (sylaby bez słów).
python tools/audio/phone_sounds.py      potrzebne: numpy
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/ui")
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(d * SR)) / SR


def note(hz, d, duty=0.25, decay=0.35, soft=5200.0):
    """Nuta z taniego telefonu: prostokąt z filtrem i krótkim wybrzmieniem."""
    x = t(d)
    y = np.where((hz * x) % 1.0 < duty, 1.0, -1.0) + 0.5 * np.sin(2 * np.pi * hz * x)
    f = np.fft.rfft(y)
    f *= 1 / (1 + (np.fft.rfftfreq(len(y), 1 / SR) / soft) ** 4)
    y = np.fft.irfft(f, len(y)) * np.exp(-x / decay)
    y[:80] *= np.linspace(0, 1, 80)
    y[-300:] *= np.linspace(1, 0, 300)
    return y


def mix(out, x, at, gain=1.0):
    i = int(at * SR)
    n = min(len(x), len(out) - i)
    out[i:i + n] += x[:n] * gain


def save(name, x, peak):
    x = x / np.max(np.abs(x)) * peak
    with wave.open(f"{OUT}/tel_{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def ring():
    """Własna skoczna melodyjka (disco polo z 2003), 2 takty i oddech."""
    beat = 0.115
    tune = [76, 0, 79, 76, 81, 0, 79, 76, 74, 0, 76, 79, 76, 0, 72, 0]
    bass = [48, 0, 55, 0, 48, 0, 55, 0, 43, 0, 50, 0, 48, 0, 48, 0]
    out = np.zeros(int((len(tune) * beat + 0.55) * SR))
    for i, (a, b) in enumerate(zip(tune, bass)):
        if a:
            mix(out, note(midi(a), beat * 1.6), i * beat)
            mix(out, note(midi(a - 5), beat * 1.2, 0.5), i * beat, 0.35)
        if b:
            mix(out, note(midi(b + 12), beat * 1.4, 0.5, 0.2, 2600), i * beat, 0.7)
    save("dzwonek", out, 0.55)


def buzz():
    x = t(0.62)
    y = np.sign(np.sin(2 * np.pi * 152 * x)) * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * x)) * np.minimum(1, np.minimum(x, 0.62 - x) * 40)
    f = np.fft.rfft(y) * 1 / (1 + (np.fft.rfftfreq(len(y), 1 / SR) / 900) ** 4)
    save("wibracja", np.fft.irfft(f, len(y)), 0.5)


def seq(name, notes, step, peak, **kw):
    out = np.zeros(int((len(notes) * step + 0.45) * SR))
    for i, n in enumerate(notes):
        mix(out, note(midi(n), 0.4, **kw), i * step)
    save(name, out, peak)


def talk(name, hz, seed, speed):
    """Gadanie w słuchawce: sylaby z dwóch formantów, pasmo telefonu 300-3000 Hz."""
    r = np.random.default_rng(seed)
    vowels = [(750, 1250), (480, 1900), (330, 2300), (520, 950), (360, 800)]
    out = np.zeros(int(2.6 * SR))
    at = 0.02
    while at < 2.2:
        d = r.uniform(0.07, 0.15) / speed
        x = t(d)
        f0 = hz * r.uniform(0.85, 1.25) * (1 + 0.12 * np.sin(np.pi * x / d * r.uniform(0.6, 1.4)))
        src = np.cumsum(f0 / SR) % 1.0 * 2 - 1
        f = np.fft.rfft(src)
        q = np.fft.rfftfreq(len(src), 1 / SR)
        a, b = vowels[r.integers(len(vowels))]
        f *= np.exp(-((q - a) / 160) ** 2) + 0.6 * np.exp(-((q - b) / 220) ** 2) + 0.03
        f *= (q > 280) & (q < 3200)
        mix(out, np.tanh(np.fft.irfft(f, len(src)) * 3) * np.sin(np.pi * x / d) ** 0.5, at, r.uniform(0.6, 1.0))
        at += d + (r.uniform(0.12, 0.25) if r.random() < 0.16 else r.uniform(0.005, 0.03))
    out += rng.normal(0, 0.006, len(out))
    save("gada_" + name, out, 0.5)


ring()
buzz()
seq("odbierz", [79, 84], 0.07, 0.45, decay=0.09)
seq("rozlacz", [69, 69, 69], 0.24, 0.3, duty=0.5, decay=0.12, soft=1800)
seq("sukces", [72, 76, 79, 84, 88], 0.075, 0.5, decay=0.22)
seq("porazka", [67, 66, 65, 60], 0.16, 0.45, duty=0.5, decay=0.25, soft=2200)
for args in (("szef", 105, 1, 0.9), ("szwagier", 130, 2, 1.1), ("halinka", 235, 3, 1.0), ("rywal", 150, 4, 1.0), ("zenek", 175, 5, 1.35), ("gwiazda", 270, 6, 1.3)):
    talk(*args)
