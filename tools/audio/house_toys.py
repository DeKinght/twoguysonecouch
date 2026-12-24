"""Dźwięki rzeczy do zabawy w domach ze zleceń -> assets/audio/domy/*.wav (syntetyczne, 32 kHz mono).

    python tools/audio/house_toys.py [nazwa ...]
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parents[2] / "assets/audio/domy"
rng = np.random.default_rng(7)


def T(s):
    return np.arange(int(s * SR)) / SR


def env(t, a, d):
    return np.clip(t / a, 0, 1) * np.exp(-np.maximum(t - a, 0) / d)


def tone(f, t, h=(1,)):
    ph = 2 * np.pi * (f * t if np.isscalar(f) else np.cumsum(f) / SR)
    return sum(k * np.sin(ph * (i + 1)) for i, k in enumerate(h))


def noise(n, lo, hi):
    s = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR)
    s *= 1 / (1 + (f / hi) ** 4) * (f / lo) ** 2 / (1 + (f / lo) ** 2); x = np.fft.irfft(s, n); return x / np.abs(x).max()


def put(x, y, at):
    i = int(at * SR); n = min(len(y), len(x) - i); x[i:i + n] += y[:n]


def bell(f, s, d, k=(1, .6, .4, .25, .18), r=(1, 2.0, 2.76, 5.4, 8.9)):
    t = T(s); return sum(a * np.sin(2 * np.pi * f * q * t) * np.exp(-t / (d / (1 + i * .8))) for i, (a, q) in enumerate(zip(k, r))) * np.clip(t / .002, 0, 1)


def room(x, wet=.22, s=.5):
    ir = rng.standard_normal(int(s * SR)) * np.exp(-T(s) / (s / 5)); n = len(x) + len(ir); y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n); return np.concatenate([x, np.zeros(len(ir))]) + wet * y / (np.abs(y).max() + 1e-9) * np.abs(x).max()


def kukulka():
    x = np.zeros(int(3.1 * SR))
    for i in range(3):
        for f, at, l in ((784, 0, .26), (622, .34, .40)):
            t = T(l); put(x, (tone(f, t, (1, .15, .05)) + .12 * noise(len(t), 500, 3000)) * np.sin(np.pi * np.clip(t / l, 0, 1)) ** .6, .1 + i * .95 + at)
        put(x, noise(1200, 800, 5000) * np.exp(-T(1200 / SR) * 160) * .4, .02 + i * .95)
    return room(x)


def organy():
    t = T(6.0); x = np.zeros(len(t)); h = (1, .5, .6, .25, .3, .12, .16, .1)
    for ch, a, b in (((146.8, 174.6, 220, 293.7, 73.4), 0, 1.5), ((138.6, 164.8, 220, 277.2, 55), 1.4, 2.9), ((146.8, 174.6, 220, 349.2, 73.4), 2.8, 6.0)):
        e = np.clip((t - a) / .06, 0, 1) * np.clip((b - t) / (.12 if b < 5 else 1.6), 0, 1)
        for f in ch:
            x += e * tone(f * (1 + .0025 * np.sin(2 * np.pi * 5.6 * t)), t, h)
    return room(x, .5, 1.6)


def dzwonek():
    return bell(2093, 1.6, .55)


def pukanie():
    x = np.zeros(int(1.0 * SR))
    for at, k in ((.05, 1), (.24, .8), (.43, 1)):
        t = T(.16); put(x, k * (tone(170 * np.exp(-t * 3), t, (1, .5, .3)) * np.exp(-t * 34) + .5 * noise(len(t), 200, 1800) * np.exp(-t * 60)), at)
    return room(x, .15, .25)


def domofon():
    t = T(1.5); x = np.sign(np.sin(2 * np.pi * 48 * t)) * .5 * tone(410, t, (1, .6, .5, .3)) + .2 * noise(len(t), 300, 2500); return x * np.clip(t / .01, 0, 1) * np.where(t < .9, 1, 0) * (.8 + .2 * np.sin(2 * np.pi * 96 * t))


def syrena_fab():
    t = T(4.2); f = 180 + 330 * (1 - np.exp(-t / .7)) - 260 * np.clip((t - 2.9) / 1.3, 0, 1) ** 1.4; return room(tone(f, t, (1, .7, .5, .35, .2)) * np.clip(t / .3, 0, 1) * np.clip((4.2 - t) / .7, 0, 1) + .10 * noise(len(t), 800, 4000), .3, .9)


def kolo():
    x = np.zeros(int(4.6 * SR)); at, d = .05, .045
    while at < 4.0:
        t = T(.03); put(x, (tone(1500, t) + noise(len(t), 1500, 7000)) * np.exp(-t * 190) * (.6 + .4 * rng.random()), at); at += d; d *= 1.062
    put(x, bell(1318, .5, .25) * .5, 4.05); return x


def niszczarka():
    t = T(3.0); return (tone(95 + 4 * np.sin(2 * np.pi * 7 * t), t, (1, .8, .7, .5, .5, .3)) * .5 + noise(len(t), 900, 7000) * (.5 + .5 * np.sign(np.sin(2 * np.pi * 38 * t))) * np.where((t > .4) & (t < 2.4), 1, .2)) * np.clip(t / .15, 0, 1) * np.clip((3 - t) / .4, 0, 1)


def bandyta():
    x = np.zeros(int(3.4 * SR)); put(x, noise(3000, 300, 3000) * np.exp(-T(3000 / SR) * 40), 0); r = np.array([523, 659, 784, 1046])
    for i in range(34):
        t = T(.05); put(x, tone(r[i % 4] * (1 + i % 3 * .5), t, (1, .3)) * np.exp(-t * 50) * .35, .25 + i * .055)
    for at in (1.0, 1.55, 2.15):
        t = T(.12); put(x, tone(150 * np.exp(-t * 6), t, (1, .6)) * np.exp(-t * 30) * 1.2, at)
    for i, f in enumerate((784, 659, 523, 392)):
        t = T(.22); put(x, tone(f, t, (1, .4, .3)) * env(t, .01, .1) * .6, 2.4 + i * .16)
    return x


def worek():
    t = T(.5); return room(tone(95 * np.exp(-t * 5), t, (1, .5)) * np.exp(-t * 15) + .8 * noise(len(t), 150, 1600) * np.exp(-t * 48), .2, .3)


def alarm():
    t = T(4.0); return tone(np.where((t * 3.2) % 1 < .5, 880.0, 660.0), t, (1, .5, .45, .2, .2)) * np.clip((4 - t) / .3, 0, 1)


def krysztal():
    x = np.zeros(int(3.2 * SR))
    for i, f in enumerate((523, 622, 740, 880, 1046, 1244, 1480, 1760)):
        put(x, bell(f, 1.8, .7, (1, .2, .1), (1, 2.01, 3.02)) * .5, .08 + i * .13)
    return room(x, .4, 1.0)


def odbij():
    x = np.zeros(int(.9 * SR)); t = T(.12); put(x, noise(len(t), 300, 5000) * np.exp(-t * 50) + tone(210, t) * np.exp(-t * 40), .02); put(x, bell(1760, .6, .2) * .7, .16); return x


def zamiec():
    t = T(6.0); n = noise(len(t), 150, 1400); return n * (.55 + .45 * np.sin(2 * np.pi * .4 * t - 1)) * np.clip(t / .8, 0, 1) * np.clip((6 - t) / 1.2, 0, 1) + .10 * tone(420 + 160 * np.sin(2 * np.pi * .35 * t), t) * np.clip(t, 0, 1) * np.clip(6 - t, 0, 1)


def kolowrotek():
    t = T(3.0); x = .10 * noise(len(t), 400, 2500)
    for i in range(24):
        q = T(.09); put(x, tone(1900 + 500 * np.sin(i), q, (1, .3)) * np.exp(-q * 45) * .8, .05 + i * .12)
    return x * np.clip((3 - t) / .4, 0, 1)


def rzutka():
    t = T(.35); x = noise(len(t), 1500, 8000) * np.exp(-((t - .06) / .035) ** 2) * .4; q = T(.15); put(x, tone(190, q, (1, .5)) * np.exp(-q * 40) + .4 * noise(len(q), 300, 2500) * np.exp(-q * 70), .12); return x


def lody():
    t = T(2.4); return .5 * noise(len(t), 200, 1500) * (.6 + .4 * np.sin(2 * np.pi * 9 * t)) * np.clip(t / .1, 0, 1) * np.clip((1.7 - t) / .1, 0, 1) + tone(110, t, (1, .5, .3)) * .25 * np.where(t < 1.7, 1, 0) + np.concatenate([np.zeros(int(1.8 * SR)), tone(520 * np.exp(-T(.6)[:len(t) - int(1.8 * SR)] * 2), T(.6)[:len(t) - int(1.8 * SR)]) * np.exp(-T(.6)[:len(t) - int(1.8 * SR)] * 16)])


def pstryk():
    t = T(.09); return noise(len(t), 900, 7000) * np.exp(-t * 130) + .5 * tone(700, t) * np.exp(-t * 90)


def talerz():
    x = np.zeros(int(1.3 * SR)); put(x, noise(6000, 2000, 12000) * np.exp(-T(6000 / SR) * 30), 0)
    for _ in range(26):
        put(x, bell(rng.uniform(2200, 6200), .35, rng.uniform(.03, .1), (1, .5), (1, 2.4)) * rng.uniform(.1, .5), rng.uniform(0, .5) ** 1.4)
    return x


ALL = [kukulka, organy, dzwonek, pukanie, domofon, syrena_fab, kolo, niszczarka, bandyta, worek, alarm, krysztal, odbij, zamiec, kolowrotek, rzutka, lody, pstryk, talerz]

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for fn in ALL:
        if sys.argv[1:] and fn.__name__ not in sys.argv[1:]:
            continue
        x = fn(); x = np.tanh(x / np.abs(x).max() * 1.15); x = x / np.abs(x).max() * .82
        with wave.open(str(OUT / f"{fn.__name__}.wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
        print(fn.__name__, round(len(x) / SR, 2))
