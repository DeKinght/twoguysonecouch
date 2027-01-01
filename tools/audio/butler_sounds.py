"""Dźwięki kamerdynera z nawiedzonego dworu: iskra z blaszki na czole i prąd, który przez niego przechodzi.

python tools/audio/butler_sounds.py      potrzebne: numpy
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gear_sounds as g

OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/domy")
rng = np.random.default_rng(18)


def crackle(d, rate, sharp):
    """Trzaski: pojedyncze, bardzo krótkie wyładowania w losowych chwilach."""
    x = np.zeros(int(d * g.SR))
    for at in np.cumsum(rng.exponential(1 / rate, int(d * rate * 2) + 4)):
        if at > d - 0.02:
            break
        n = int(rng.uniform(0.002, 0.009) * g.SR)
        i = int(at * g.SR)
        x[i:i + n] += rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / n * sharp) * rng.uniform(0.35, 1.0)
    return x


def hum(d, hz=100.0):
    """Brzęczenie transformatora: piłą, lekko rozstrojone."""
    wob = hz * (1 + 0.02 * np.sin(g.t(d) * 31) + 0.012 * np.sin(g.t(d) * 53))
    return g.band(g.saw(wob, d) + 0.6 * g.saw(wob * 2.01, d), 90, 3200)


def spark():
    d = 0.42
    env = np.exp(-g.t(d) * 9)
    return g.fade(0.9 * g.high(crackle(d, 110, 3.0), 900) * env ** 0.5 + 0.5 * hum(d, 118) * env, 0.001, 0.05)


def shock():
    d = 2.6
    t = g.t(d)
    gate = 0.55 + 0.45 * (np.sin(t * 2 * np.pi * 11 + 2 * np.sin(t * 7)) > -0.2)
    env = np.clip(t / 0.05, 0, 1) * np.clip((d - t) / 0.5, 0, 1)
    return g.fade((0.75 * hum(d) * g.low(gate, 60) + 0.8 * g.high(crackle(d, 70, 3.5), 700)) * env, 0.002, 0.08)


if __name__ == "__main__":
    import wave
    for name, x, top in (("iskra", spark(), 0.8), ("prad", shock(), 0.72)):
        x = x / np.abs(x).max() * top
        with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(g.SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        print(name, round(len(x) / g.SR, 2), "s")
