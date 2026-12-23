"""Dźwięki nowszych emotek (sikanie, drzemka, kierownik, pierd, bez faktury, dłubanie, taniec, cześć) liczone w kodzie.
PYTHONPATH=<numpy> python tools/audio/emote_synth.py   ->  assets/audio/emotes/*.wav
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/emotes")
rng = np.random.default_rng(7)


def T(d):
    return np.arange(int(SR * d)) / SR


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def band(x, lo, hi):
    f = np.fft.rfft(x)
    q = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(q, 1)) ** 6) / (1 + (q / hi) ** 6)
    return np.fft.irfft(f * g, len(x))


def tone(f):
    """Sinus o zmiennej częstotliwości (tablica Hz)."""
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def env(n, a=.01, r=.05):
    e = np.ones(n)
    i, j = int(a * SR), int(r * SR)
    e[:i] = np.linspace(0, 1, i)
    e[-j:] *= np.linspace(1, 0, j)
    return e


def put(dst, x, at):
    i = int(at * SR)
    n = min(len(x), len(dst) - i)
    if n > 0:
        dst[i:i + n] += x[:n]


def save(name, x, peak=.8):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2))


def fart():
    d = .95; t = T(d)
    rate = np.interp(t, [0, .15, .45, .7, .95], [95, 78, 62, 70, 38]) * (1 + .05 * np.sin(t * 47) + .10 * band(noise(d), 4, 25) * 6)
    ph = np.cumsum(rate) / SR
    flap = np.exp(-(ph % 1) * 7.5)                    # wargi: krótkie klapnięcia
    x = flap * (band(noise(d), 90, 900) * 1.2 + .7 * np.sin(2 * np.pi * np.cumsum(rate * 2.6) / SR) + .5)
    x = band(x, 60, 1700) * np.interp(t, [0, .02, .5, .62, .68, .85, .95], [0, 1, .8, .25, .8, .6, 0])
    return np.tanh(x * 3)


def snore():
    d = 2.1; t = T(d)
    inn = np.exp(-((np.cumsum(np.interp(t, [0, 1.0], [27, 36])) / SR) % 1) * 5) * band(noise(d), 120, 900) * np.interp(t, [0, .25, .85, 1.0, 2.1], [0, 1, 1, 0, 0])
    out = band(noise(d), 500, 2600) * np.interp(t, [0, 1.15, 1.35, 1.9, 2.1], [0, 0, .28, .10, 0])
    puff = tone(np.full(len(t), 210.)) * np.interp(t, [0, 1.12, 1.18, 1.3, 2.1], [0, 0, .12, 0, 0])
    return inn * 1.6 + out + puff


def pee():
    d = 3.95; t = T(d)
    x = band(noise(d), 1500, 6500) * .6 + band(noise(d), 400, 1200) * .5
    for _ in range(260):                              # pluskanie kropel
        f = rng.uniform(700, 2300); n = T(.035)
        put(x, np.sin(2 * np.pi * (f + 9000 * n) * n) * np.exp(-n * 130) * rng.uniform(.1, .5), rng.uniform(.15, d - .1))
    return x * np.interp(t, [0, .35, 3.0, 3.6, 3.75, 3.95], [0, 1, 1, .4, .5, 0])


def whistle_note(f0, f1, d, vib=0.):
    t = T(d)
    f = np.interp(t, [0, d], [f0, f1]) * (1 + vib * np.sin(2 * np.pi * 6 * t))
    return (tone(f) + band(noise(d), 1800, 5000) * .10) * env(len(t), .03, .06)


def whistle_tune():
    x = np.zeros(int(SR * 3.1)); at = 0
    for f, d in ((1047, .2), (1175, .2), (1319, .34), (1047, .2), (1319, .2), (1568, .5), (1397, .2), (1319, .2), (1175, .55)):
        put(x, whistle_note(f * .985, f, d, .008), at); at += d * 1.08
    return x


def whistle_hey():
    x = np.zeros(int(SR * .95))
    put(x, whistle_note(1100, 2300, .22), 0); put(x, whistle_note(1250, 2100, .18), .33); put(x, whistle_note(2100, 1000, .30), .51)
    return x


def whistle():
    """Gwizdek z kulką."""
    d = .8; t = T(d)
    ball = .5 + .5 * np.sign(np.sin(2 * np.pi * 34 * t + .8 * np.sin(2 * np.pi * 3 * t)))
    f = 2750 + 130 * ball
    x = (tone(f) + .5 * tone(f * 1.013) + .25 * tone(f * 2.01)) * (.55 + .45 * ball) + band(noise(d), 2500, 7000) * .25
    return x * np.interp(t, [0, .02, .1, .16, .19, .72, .8], [0, 1, 1, .15, 1, 1, 0])


def clap():
    d = .22; x = np.zeros(int(SR * d))
    for at, g in ((0, .6), (.008, .8), (.017, 1.)):
        n = noise(.18) * np.exp(-T(.18) * 38); put(x, band(n, 700, 4200) * g, at)
    return x


def bill():
    n = T(.07)
    return band(noise(.07), 2200, 9000) * np.exp(-n * 55) + band(noise(.07), 500, 1500) * np.exp(-n * 90) * .5


def shh():
    d = .7; t = T(d)
    return band(noise(d), 2600, 8000) * np.interp(t, [0, .08, .45, .7], [0, 1, .8, 0])


def zip_():
    d = .32; t = T(d)
    r = np.cumsum(np.interp(t, [0, d], [90, 210])) / SR
    return band(noise(d), 2000, 8000) * np.exp(-(r % 1) * 4) * env(len(t), .01, .04)


def sniff():
    x = np.zeros(int(SR * .7))
    for at, d in ((0, .22), (.32, .3)):
        t = T(d); put(x, band(noise(d), 900, 4500) * np.sin(np.pi * t / d) ** 1.5, at)
    return x


def pop():
    n = T(.09)
    return np.sin(2 * np.pi * (480 * n + 5200 * n * n)) * np.exp(-n * 38) * env(len(n), .001, .01)


def disco():
    """Trochę remizy, trochę disco: 120 BPM, 9 s."""
    d = 9.; x = np.zeros(int(SR * d)); b = .5
    kick = tone(np.interp(T(.22), [0, .05, .22], [150, 58, 45])) * np.exp(-T(.22) * 13)
    snare = (band(noise(.18), 900, 6000) + .5 * tone(np.full(len(T(.18)), 190.))) * np.exp(-T(.18) * 20)
    hat = band(noise(.06), 6000, 14000) * np.exp(-T(.06) * 65)

    def syn(f, l, k):
        t = T(l); s = sum(np.sin(2 * np.pi * f * h * t) / h for h in range(1, 7))
        return s * np.exp(-t * k) * env(len(t), .004, .03)
    chords = [(57, (57, 60, 64)), (53, (53, 57, 60)), (48, (55, 60, 64)), (55, (55, 59, 62))]
    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    tune = [76, None, 76, 74, 72, None, 74, 76, 77, None, 76, 74, 72, 72, None, 69, 79, None, 76, 72, 74, None, 76, 74, 74, None, 71, 74, 76, 74, 71, None]
    for i in range(int(d / b) - 1):
        at = i * b; root, ch = chords[i // 4 % 4]
        put(x, kick * 1.1, at)
        if i % 2:
            put(x, snare * .55, at)
        put(x, hat * .35, at + b / 2)
        put(x, syn(hz(root - 12), .2, 9) * .5, at); put(x, syn(hz(root), .16, 12) * .42, at + b / 2)
        for m in ch:
            put(x, syn(hz(m + 12), .14, 18) * .13, at + b / 2)
        for h in (0, 1):
            m = tune[(i * 2 + h) % len(tune)]
            if m:
                put(x, syn(hz(m), .22, 8) * .3, at + h * b / 2)
    t = T(d)
    return np.tanh(x * .9) * np.interp(t, [0, 8.3, 9], [1, 1, 0])


if __name__ == "__main__":
    for n, f, p in (("fart", fart, .85), ("snore", snore, .6), ("pee", pee, .35), ("whistle_tune", whistle_tune, .3), ("whistle_hey", whistle_hey, .4), ("whistle", whistle, .5),
                    ("clap", clap, .8), ("bill", bill, .45), ("shh", shh, .35), ("zip", zip_, .45), ("sniff", sniff, .45), ("pop", pop, .6), ("disco", disco, .6)):
        save(n, f(), p)
