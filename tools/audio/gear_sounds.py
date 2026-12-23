"""Dźwięki sprzętu (assets/audio/sprzet/*.wav) i pięć kaset do magnetofonu (*.ogg). Wszystko liczone z niczego.

python tools/audio/gear_sounds.py [nazwa ...]      potrzebne: numpy, ffmpeg (kasety)
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "../../assets/audio/sprzet")
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(d * SR)) / SR


def noise(d):
    return rng.uniform(-1, 1, int(d * SR))


def low(x, hz):
    """Filtr dolnoprzepustowy; hz może się zmieniać w czasie."""
    a = 1 - np.exp(-2 * np.pi * np.broadcast_to(hz, x.shape) / SR)
    y = np.empty_like(x)
    s = 0.0
    for i in range(len(x)):
        s += a[i] * (x[i] - s)
        y[i] = s
    return y


def high(x, hz):
    return x - low(x, hz)


def band(x, lo, hi):
    return low(low(high(x, lo), hi), hi)


def sweep(f, d=None):
    f = np.asarray(f, float)
    return np.cumsum(f) / SR * 2 * np.pi


def dec(d, k):
    return np.exp(-t(d) * k)


def saw(f, d):
    p = sweep(np.broadcast_to(f, t(d).shape)) / (2 * np.pi)
    return 2 * (p % 1) - 1


def fade(x, a=.004, b=.02):
    n, m = int(a * SR), int(b * SR)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def mix(d, *parts):
    out = np.zeros(int(d * SR))
    for at, x in parts:
        i = int(at * SR)
        x = x[:len(out) - i]
        out[i:i + len(x)] += x
    return out


def pop(f=900, d=.07):
    f0 = f * (1 + .8 * dec(d, 60))
    return np.sin(sweep(f0)) * dec(d, 60) + .5 * noise(d) * dec(d, 190)


def voice(f0, formants, d):
    """Prosty głos: piła przez trzy rezonanse (f, szerokość)."""
    src = saw(f0, d) + .06 * noise(d)
    out = np.zeros_like(src)
    for f, bw, g in formants:
        r = np.exp(-np.pi * bw / SR)
        f = np.broadcast_to(f, src.shape)
        y1 = y2 = 0.0
        y = np.empty_like(src)
        for i in range(len(src)):
            v = src[i] * (1 - r) + 2 * r * np.cos(2 * np.pi * f[i] / SR) * y1 - r * r * y2
            y2, y1 = y1, v
            y[i] = v
        out += g * y / (np.abs(y).max() + 1e-9)
    return out


def bubbles():
    return mix(.5, *[(rng.uniform(0, .38), pop(rng.uniform(650, 1500)) * rng.uniform(.4, 1)) for _ in range(7)])


def wrap():
    x = band(noise(1.0), 900, 5200) * (.35 + .65 * np.abs(np.sin(t(1.0) * 19))) * np.sin(np.pi * t(1.0)) ** .5
    return x * .7 + .5 * mix(1.0, *[(rng.uniform(0, .9), pop(rng.uniform(900, 1700)) * .5) for _ in range(5)])


def tape():
    d = .9
    grit = np.repeat(rng.uniform(.2, 1, int(d * 260) + 1), SR // 260 + 1)[:int(d * SR)]
    x = band(noise(d), 700, np.linspace(2600, 5200, int(d * SR))) * grit
    return fade(x + .3 * saw(np.linspace(130, 230, len(x)), d) * grit, .01, .04)


def tear():
    d = .35
    return mix(.55, (0, band(noise(d), 500, 6000) * np.linspace(.4, 1, int(d * SR)) ** 2), (.3, 1.2 * noise(.2) * dec(.2, 40)))


def gulp():
    def g(f):
        return np.sin(sweep(np.linspace(f, f * 2.1, int(.13 * SR)))) * np.sin(np.pi * t(.13) / .13)
    psst = high(noise(.35), 3500) * dec(.35, 11) * .6
    return mix(1.6, (0, psst), (0, pop(1600) * .8), (.45, g(170)), (.72, g(185)), (.98, g(200)), (1.25, g(215)))


def burp(k):
    d = [.75, 1.1, .55][k]
    f = np.interp(t(d), [0, d * .3, d], [[95, 120, 62], [70, 92, 48], [120, 150, 95]][k])
    f = f * (1 + .09 * np.repeat(rng.uniform(-1, 1, int(d * 34) + 2), SR // 34)[:int(d * SR)])
    x = voice(f, [(np.interp(t(d), [0, d], [560, 420]), 110, 1), (950, 150, .6), (2300, 260, .2)], d)
    return fade(x * (.75 + .25 * np.sin(t(d) * 2 * np.pi * 27)), .03, .12)


def squirt():
    d = .8
    x = band(noise(d), 300, np.linspace(1200, 3400, int(d * SR)))
    return fade(x * (.5 + .5 * np.abs(np.sin(t(d) * 60 * np.linspace(1, .5, int(d * SR))))), .02, .15)


def quack():
    def q(f, d):
        fr = np.interp(t(d), [0, d * .25, d], [f * .85, f * 1.1, f * .7])
        return fade(voice(fr, [(1150, 90, 1), (1900, 120, .8), (3100, 200, .3)], d), .01, .05)
    return mix(.75, (0, q(330, .26)), (.34, q(300, .3) * .8))


def cash():
    return mix(.9, *[(i * .055, high(noise(.05), 2500) * dec(.05, 60) * rng.uniform(.5, 1)) for i in range(14)])


def glue():
    d = .5
    f = 500 + 260 * np.sin(t(d) * 22) + 700 * t(d)
    return fade(np.sin(sweep(f)) * .5 + band(noise(d), 800, 3000) * .4, .05, .1)


def inflate():
    d = 1.5
    pump = np.abs(np.sin(t(d) * np.pi * 3)) ** .6
    return fade(band(noise(d), 500, 1500 + 1800 * pump) * pump, .02, .15)


def burst():
    d = 1.1
    boom = np.sin(sweep(180 * np.exp(-t(d) * 9) + 38)) * dec(d, 7)
    hiss = band(noise(d), 400, 5000) * dec(d, 5) * (1 + .5 * np.sin(t(d) * 260))
    return np.tanh(1.6 * (boom + noise(d) * dec(d, 26) + .5 * hiss))


def rocket():
    d = 3.2
    e = np.interp(t(d), [0, .12, 2.7, d], [0, 1, .9, 0])
    x = low(noise(d), 1300) * 2.4 + band(noise(d), 1800, 5200) * .45
    return np.tanh(x * e * (1 + .25 * np.sin(t(d) * 2 * np.pi * 31))) + .25 * e * np.sin(sweep(620 + 260 * t(d)))


def fuse():
    d = .8
    return fade(high(noise(d), 3000) * np.repeat(rng.uniform(.2, 1, 200), int(d * SR) // 200 + 1)[:int(d * SR)] * np.linspace(.5, 1, int(d * SR)))


def megaphone():
    d = 1.5
    syl = np.interp(t(d), [0, .06, .32, .36, .42, .68, .72, .78, 1.35, 1.5], [0, 1, .9, .1, 1, .9, .1, 1, .8, 0])
    f0 = np.interp(t(d), [0, .3, .4, .7, .8, 1.5], [185, 205, 200, 225, 250, 165])
    f1 = np.interp(t(d), [0, .33, .38, .7, .76, 1.5], [420, 460, 700, 720, 560, 760])
    f2 = np.interp(t(d), [0, .33, .38, .7, .76, 1.5], [900, 1900, 1200, 1250, 1750, 1150])
    x = voice(f0, [(f1, 90, 1), (f2, 110, .9), (2700, 220, .5)], d) * syl
    x = np.tanh(band(x, 500, 3400) * 9) * .7                                     # tuba i przester
    beep = np.sin(sweep(np.full(int(.18 * SR), 1450.0))) * .35
    return mix(1.95, (0, fade(beep)), (.22, x), (.40, x * .25), (.55, x * .12))


def shutter():
    whirr = saw(np.linspace(300, 520, int(.45 * SR)), .45) * .15 * np.sin(np.pi * t(.45) / .45)
    return mix(.8, (0, noise(.02) * dec(.02, 150)), (.05, .8 * noise(.03) * dec(.03, 110)), (.18, whirr))


def buckle():
    ring = sum(np.sin(2 * np.pi * f * t(.18)) * dec(.18, k) for f, k in [(2100, 38), (3350, 50), (5200, 70)]) / 3
    return mix(.4, (0, noise(.015) * dec(.015, 200)), (.09, ring + noise(.18) * dec(.18, 160)))


def unfold():
    ring = sum(np.sin(2 * np.pi * f * t(.5)) * dec(.5, k) for f, k in [(310, 11), (770, 16), (1490, 22)]) / 3
    return mix(1.0, (0, .5 * ring), (.12, band(noise(.3), 300, 2200) * .5), (.45, ring + .7 * noise(.5) * dec(.5, 70)))


def blower():
    d = 2.0                                                                       # pętla: same całkowite okresy
    x = np.fft.irfft(np.fft.rfft(noise(d)) * np.interp(np.fft.rfftfreq(int(d * SR), 1 / SR), [0, 150, 700, 2500, 7000, 12000], [0, 1, .8, .35, .1, 0]))
    hum = sum(np.sin(2 * np.pi * 96 * k * t(d)) / k for k in range(1, 9))
    return x / np.abs(x).max() + .28 * hum


def hook():
    clang = sum(np.sin(2 * np.pi * f * t(.5)) * dec(.5, k) for f, k in [(980, 12), (2540, 18), (4100, 25)]) / 3
    return mix(.9, (0, band(noise(.35), 600, np.linspace(1200, 5000, int(.35 * SR))) * np.linspace(1, .3, int(.35 * SR))), (.33, clang + noise(.5) * dec(.5, 90)))


def ratchet():
    d = 1.0
    return mix(d, *[(i * .1, (np.sin(2 * np.pi * 1900 * t(.03)) + noise(.03)) * dec(.03, 130)) for i in range(10)]) + .08 * saw(80, d)


def toy_shot():
    return mix(.3, (0, np.sin(sweep(420 * np.exp(-t(.2) * 9) + 120)) * dec(.2, 22) + .6 * noise(.2) * dec(.2, 70)))


def bonk():
    return sum(np.sin(2 * np.pi * f * t(.3)) * dec(.3, k) for f, k in [(620, 18), (1290, 30), (2050, 45)]) / 2 + noise(.3) * dec(.3, 160)


def boing():
    d = .7
    f = 150 + 130 * np.exp(-t(d) * 3) * (1 + .35 * np.sin(2 * np.pi * 13 * t(d)))
    return fade((np.sin(sweep(f)) + .4 * np.sin(2 * sweep(f)) + .2 * np.sin(5 * sweep(f))) * dec(d, 5), .003, .1)


def alarm():
    b = np.sign(np.sin(2 * np.pi * 3100 * t(.12))) * .6
    return mix(1.2, *[(i * .2, fade(b)) for i in range(3)])


def fart(k):
    d = [.9, 1.5, .6][k]
    f = np.interp(t(d), [0, d * .4, d], [[120, 88, 150], [82, 60, 105], [190, 230, 120]][k])
    f = f * (1 + .16 * np.repeat(rng.uniform(-1, 1, int(d * 45) + 2), SR // 45)[:int(d * SR)])
    buzz = np.maximum(np.sin(sweep(f)), 0) ** 4
    x = band(buzz - buzz.mean() + .15 * noise(d) * buzz, 60, 1100)
    return fade(x / np.abs(x).max() * (.7 + .3 * np.sin(t(d) * 2 * np.pi * 9)), .02, .1)


def confetti():
    fizz = high(noise(1.3), 2500) * dec(1.3, 4) * .35 * np.repeat(rng.uniform(.2, 1, 400), int(1.3 * SR) // 400 + 1)[:int(1.3 * SR)]
    toot = saw(np.interp(t(.8), [0, .1, .6, .8], [300, 560, 600, 420]), .8) * .22 * np.sin(np.pi * t(.8) / .8) ** .5
    return mix(1.5, (0, 1.3 * noise(.25) * dec(.25, 30)), (0, np.sin(sweep(140 * np.exp(-t(.3) * 8) + 50)) * dec(.3, 12)), (.05, fizz), (.12, low(toot, 2500)))


def putt():
    return np.sin(2 * np.pi * 1750 * t(.09)) * dec(.09, 65) + .7 * noise(.09) * dec(.09, 260)


def cup():
    clinks = [(.0, 1), (.13, .7), (.22, .5), (.28, .35), (.32, .25)]
    ding = sum(np.sin(2 * np.pi * f * t(.8)) * dec(.8, 5) for f in (1047, 1319, 1568)) / 3
    return mix(1.3, *[(a, g * (np.sin(2 * np.pi * 1300 * t(.08)) * dec(.08, 50) + .5 * noise(.08) * dec(.08, 120))) for a, g in clinks], (.42, ding))


def squeeze():
    d = .5
    return fade(voice(np.interp(t(d), [0, .1, d], [520, 760, 430]), [(1500, 120, 1), (2600, 200, .6)], d), .01, .08)


def roll():
    d = 2.0
    x = np.fft.irfft(np.fft.rfft(noise(d)) * np.interp(np.fft.rfftfreq(int(d * SR), 1 / SR), [0, 60, 250, 900, 3000, 12000], [0, .8, 1, .4, .1, 0]))
    clicks = mix(d, *[(i * .25 + .01, noise(.02) * dec(.02, 200) * .5) for i in range(8)])
    return x / np.abs(x).max() + clicks


# --- Kasety: krótkie pętle z sekwencera -----------------------------------------------------------

A4 = 440.0


def hz(n):
    return A4 * 2 ** ((n - 69) / 12)


def kick(d=.22):
    return np.sin(sweep(120 * np.exp(-t(d) * 26) + 46)) * dec(d, 14)


def snare(d=.18):
    return (.8 * high(noise(d), 900) * dec(d, 26) + .5 * np.sin(2 * np.pi * 190 * t(d)) * dec(d, 30))


def hat(d=.05):
    return high(noise(d), 6000) * dec(d, 75) * .5


def key(n, d, shape="square", k=3.0):
    p = sweep(np.full(int(d * SR), hz(n)))
    if shape == "square":
        x = np.tanh(3 * np.sin(p)) * .6
    elif shape == "saw":
        x = sum(np.sin(p * h) / h for h in range(1, 9)) * .55
    elif shape == "organ":
        x = (np.sin(p) + .6 * np.sin(2 * p) + .4 * np.sin(3 * p) + .2 * np.sin(6 * p)) * .5
    else:
        x = np.sin(p) + .3 * np.sin(2 * p) * dec(d, 6)
    return fade(x * dec(d, k), .006, min(.03, d * .3))


def song(bpm, bars, parts, swing=0.0):
    """parts: lista (głośność, funkcja(krok 1/16, takt) -> dźwięk albo None). Zapętla się bez szwu."""
    step = 60 / bpm / 4
    n = int(bars * 16 * step * SR)
    out = np.zeros(n)
    for bar in range(bars):
        for s in range(16):
            at = int((bar * 16 + s + (swing if s % 2 else 0)) * step * SR)
            for vol, f in parts:
                x = f(s, bar)
                if x is None:
                    continue
                idx = (at + np.arange(len(x))) % n
                out[idx] += vol * x
    return out


def tape_disco():        # "Majteczki w ładunek" - disco polo
    ch = [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62)]
    mel = [[76, 0, 76, 77, 76, 0, 74, 72], [72, 0, 72, 74, 72, 0, 69, 0], [67, 0, 72, 72, 76, 0, 74, 72], [74, 0, 71, 0, 74, 77, 76, 74]]
    st = 60 / 132 / 4
    return song(132, 8, [
        (1.0, lambda s, b: kick() if s % 4 == 0 else None), (.5, lambda s, b: snare() if s % 8 == 4 else None),
        (.6, lambda s, b: hat() if s % 4 == 2 else None),
        (.42, lambda s, b: key(ch[b % 4][0] - 24 + (12 if s % 4 == 2 else 0), st * 1.8, "saw", 5) if s % 2 == 0 else None),
        (.12, lambda s, b: sum(key(n, st * 1.6, "saw", 6) for n in ch[b % 4]) if s % 4 == 2 else None),
        (.34, lambda s, b: key(mel[b % 4][s // 2] + (12 if b >= 4 and s > 11 else 0), st * 2.4, "square", 2.5) if s % 2 == 0 and mel[b % 4][s // 2] else None)])


def tape_reggae():       # "Nie śpiesz się z tą szafą"
    ch = [(57, 61, 64), (57, 61, 64), (62, 66, 69), (52, 56, 59)]
    bass = {0: 0, 3: 0, 6: 7, 8: 12, 11: 7, 14: 4}
    st = 60 / 76 / 4
    return song(76, 4, [
        (1.0, lambda s, b: kick(.3) if s == 8 else None), (.5, lambda s, b: snare() if s == 8 else None), (.4, lambda s, b: hat() if s % 2 == 0 else None),
        (.7, lambda s, b: key(ch[b][0] - 24 + bass[s], st * 2.6, "sine", 2) if s in bass else None),
        (.2, lambda s, b: sum(key(n, st * .9, "organ", 7) for n in ch[b]) if s % 4 == 2 else None),
        (.24, lambda s, b: key([76, 73, 71, 69, 73, 71, 68, 71][b * 2 + s // 8], st * 5, "organ", 2) if s in (3, 11) else None)], .12)


def tape_techno():       # "BHP (Bass, Hałas, Przeprowadzka)"
    riff = [0, 0, 12, 0, 3, 0, 12, 10, 0, 0, 12, 0, 7, 6, 3, 1]
    st = 60 / 140 / 4
    return song(140, 8, [
        (1.15, lambda s, b: np.tanh(2 * kick(.25)) if s % 4 == 0 else None), (.6, lambda s, b: hat(.08) if s % 4 == 2 else None),
        (.45, lambda s, b: snare(.12) if s % 8 == 4 else None),
        (.5, lambda s, b: low(key(33 + riff[s] + (3 if b % 4 == 3 else 0), st * 1.1, "saw", 8), 400 + 900 * (b % 4) + 60 * s) * 1.6),
        (.13, lambda s, b: sum(key(n + (1 if b % 4 == 3 else 0), st * 3, "saw", 5) for n in (57, 60, 64)) if b >= 4 and s in (0, 3, 6, 11) else None)])


def tape_ballad():       # "Zostaw kanapę, kochanie" - ballada
    ch = [(60, 64, 67), (55, 59, 62), (57, 60, 64), (53, 57, 60)]
    mel = {(0, 0): 76, (0, 6): 74, (0, 8): 72, (1, 0): 74, (1, 6): 71, (1, 8): 67, (2, 0): 72, (2, 6): 71, (2, 8): 69, (2, 12): 72, (3, 0): 77, (3, 4): 76, (3, 8): 72, (3, 12): 74}
    st = 60 / 68 / 4
    return song(68, 4, [
        (.5, lambda s, b: kick(.3) if s in (0, 10) else None), (.3, lambda s, b: snare(.3) if s == 8 else None), (.2, lambda s, b: hat() if s % 4 == 2 else None),
        (.32, lambda s, b: key(ch[b][[0, 1, 2, 1][s // 2 % 4]], st * 4, "sine", 2.4) if s % 2 == 0 else None),
        (.5, lambda s, b: key(ch[b][0] - 24, st * 8, "sine", 1.2) if s in (0, 8) else None),
        (.38, lambda s, b: key(mel[(b, s)], st * 6, "saw", 1.1) if (b, s) in mel else None)])


def tape_folk():         # "Polka tragarska"
    ch = [(60, 64, 67), (55, 59, 65), (55, 59, 65), (60, 64, 67)]
    mel = [[79, 76, 72, 76, 79, 84, 79, 76], [77, 74, 71, 74, 77, 83, 77, 74], [74, 71, 67, 71, 74, 77, 74, 71], [72, 76, 79, 76, 72, 0, 72, 0]]
    st = 60 / 124 / 4
    return song(124, 8, [
        (.8, lambda s, b: kick(.16) if s % 8 == 0 else None), (.35, lambda s, b: snare(.09) if s % 8 == 4 else None),
        (.55, lambda s, b: key(ch[b % 4][0 if s % 16 == 0 else 2] - 24, st * 3, "sine", 4) if s % 8 == 0 else None),
        (.16, lambda s, b: sum(key(n, st * 1.5, "organ", 6) for n in ch[b % 4]) if s % 8 == 4 else None),
        (.3, lambda s, b: key(mel[b % 4][s // 2] + (0 if b < 4 else 12 * (s // 2 % 2)), st * 1.9, "organ", 3) if s % 2 == 0 and mel[b % 4][s // 2] else None)])


SOUNDS = {
    "folia_strzal": bubbles, "folia_owijanie": wrap, "tasma": tape, "tasma_zerwana": tear, "napoj": gulp,
    "bek_1": lambda: burp(0), "bek_2": lambda: burp(1), "bek_3": lambda: burp(2), "smar": squirt, "kaczka": quack, "banknoty": cash,
    "klej": glue, "pompka": inflate, "wybuch_materaca": burst, "rakieta": rocket, "lont": fuse, "megafon": megaphone,
    "migawka": shutter, "sprzaczka": buckle, "rozkladanie": unfold, "dmuchawa": blower, "hak": hook, "korba": ratchet,
    "strzal": toy_shot, "bonk": bonk, "boing": boing, "czujnik_dymu": alarm, "pierd_1": lambda: fart(0), "pierd_2": lambda: fart(1),
    "pierd_3": lambda: fart(2), "konfetti": confetti, "golf_strzal": putt, "golf_dolek": cup, "pisk_gumy": squeeze, "kolka": roll,
}
TAPES = {"kaseta_1": tape_disco, "kaseta_2": tape_reggae, "kaseta_3": tape_techno, "kaseta_4": tape_ballad, "kaseta_5": tape_folk}


def save(path, x, peak=.85):
    x = np.asarray(x, float)
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    return len(x) / SR


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    want = sys.argv[1:]
    for name, f in {**SOUNDS, **TAPES}.items():
        if want and name not in want:
            continue
        wav = os.path.join(OUT, name + ".wav")
        d = save(wav, f() if name in SOUNDS else np.tanh(1.1 * f()))
        if name in TAPES:
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", wav[:-3] + "ogg"], check=True)
            os.remove(wav)
        print(f"{name}: {d:.2f} s")
