"""Dźwięki nocnych włamań -> assets/audio/wlamanie/*.wav (syntetyczne, 32 kHz mono).

    python tools/audio/heist_sounds.py
"""
import wave
from pathlib import Path

import numpy as np

from house_toys import SR, T, bell, env, noise, put, room, tone

OUT = Path(__file__).resolve().parents[2] / "assets/audio/wlamanie"


def tick(f, d=.05, hiss=.5):
    t = T(d); return (tone(f, t, (1, .5, .3)) * .6 + noise(len(t), 1500, 9000) * hiss) * np.exp(-t / (d / 6))


def zapadka():
    x = np.zeros(int(.22 * SR)); put(x, tick(2300, .05), 0); put(x, tick(3400, .04, .3) * .7, .035); put(x, bell(1750, .16, .05) * .25, .036); return x


def pudlo():
    t = T(.28); return (noise(len(t), 700, 5000) * (0.5 + .5 * np.sign(np.sin(2 * np.pi * 62 * t))) * np.exp(-t / .09) + tone(150, t, (1, .5)) * np.exp(-t / .05) * .6)


def zamek():
    x = np.zeros(int(.7 * SR)); put(x, tick(1500, .06), 0); put(x, tick(900, .09) * .9, .12); t = T(.12); put(x, noise(len(t), 400, 3000) * np.sin(np.pi * t / .12) * .35, .20); put(x, tick(620, .14, .8) * 1.1, .33); return room(x, .15, .3)


def lom():
    x = np.zeros(int(1.3 * SR)); t = T(.34); put(x, noise(len(t), 250, 2600) * (.4 + .6 * np.abs(np.sin(2 * np.pi * (18 + 60 * t) * t))) * np.linspace(.2, .8, len(t)), 0)
    t = T(.6); put(x, (noise(len(t), 90, 5200) * np.exp(-t / .07) + tone(70 * np.exp(-t * 5) + 45, t, (1, .6, .3)) * np.exp(-t / .13)) * 1.3, .34)
    for i in range(9):
        put(x, tick(500 + 170 * (i % 4), .05, 1.0) * (.55 - .04 * i), .40 + .035 * i + .012 * (i % 3))
    return room(np.tanh(x * 1.6), .3, .5)


def nozyce():
    x = np.zeros(int(.5 * SR)); t = T(.16); put(x, noise(len(t), 1200, 7000) * np.linspace(0, .4, len(t)), 0); put(x, tick(1100, .10, 1.0) * 1.2, .16); put(x, bell(2900, .3, .09) * .4, .165); return room(x, .1, .25)


def wiertarka():
    t = T(2.0); f = 118 + 3 * np.sin(2 * np.pi * 1.5 * t); x = tone(f, t, (1, .8, .6, .5, .35, .25, .2)) * .35 + tone(f * 7.02, t, (1, .4)) * .10 + noise(len(t), 1800, 8000) * (.18 + .10 * np.sin(2 * np.pi * 3 * t)); n = int(.08 * SR); w = np.linspace(0, 1, n); x[:n] = x[:n] * w + x[-n:] * (1 - w); return x[:-n]


def sejf():
    x = np.zeros(int(1.5 * SR)); put(x, tick(1300, .06), 0); put(x, tick(700, .12, .8), .10); t = T(.35); put(x, (tone(95, t, (1, .6, .4)) + noise(len(t), 100, 900) * .6) * np.exp(-t / .10), .22); t = T(.75); put(x, tone(210 + 120 * t + 14 * np.sin(2 * np.pi * 9 * t), t, (1, .5, .4, .2)) * np.sin(np.pi * t / .75) * .20, .55); return room(x, .3, .6)


def kapec():
    t = T(.4); return room((noise(len(t), 500, 6500) * np.exp(-t / .018) * 1.3 + noise(len(t), 120, 900) * np.exp(-t / .05) * .8 + tone(180 * np.exp(-t * 9), t) * np.exp(-t / .05) * .6), .18, .25)


def serce():
    x = np.zeros(int(.5 * SR))
    for at, k in ((0, 1.0), (.17, .7)):
        t = T(.2); put(x, tone(62 * np.exp(-t * 6) + 34, t, (1, .35)) * env(t, .008, .055) * k, at)
    return x


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for fn in (zapadka, pudlo, zamek, lom, nozyce, wiertarka, sejf, kapec, serce):
        x = fn(); x = x / (np.abs(x).max() + 1e-9) * .85
        with wave.open(str(OUT / f"{fn.__name__}.wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
        print(fn.__name__, f"{len(x) / SR:.2f} s")


if __name__ == "__main__":
    main()
