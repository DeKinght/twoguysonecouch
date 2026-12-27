"""Odgłosy kasyna -> assets/audio/kasyno/*.ogg, wszystko liczone z niczego (te same klocki co minigame_music.py).
python tools/audio/casino_sounds.py [nazwa ...]      potrzebne: numpy, ffmpeg
"""
import os
import sys

import numpy as np

import minigame_music as M
from minigame_music import SR, bucket, env, hp, lp, rng, seq, t, tone

M.OUT = os.path.join(M.HERE, "../../assets/audio/kasyno")
os.makedirs(M.OUT, exist_ok=True)

noise = lambda d: rng.normal(size=int(d * SR))
ALL = {}


def snd(peak=.6, q=4):
    def wrap(fn):
        ALL[fn.__name__] = (fn, peak, q)
        return fn
    return wrap


def put(out, x, at, gain=1.0):
    i = int(at * SR)
    n = min(len(x), len(out) - i)
    if n > 0:
        out[i:i + n] += x[:n] * gain


def clack(f=2600, d=.09, dec=70):
    """Twardy, krótki stuk: żeton, kostka, kołek."""
    return tone(f, d, dec) + .6 * tone(f * 1.52, d, dec * 1.3) + .35 * tone(f * 2.31, d, dec * 1.6) + hp(noise(d), 3000) * np.exp(-t(d) * 260) * .5


@snd(.45)
def zeton():
    out = np.zeros(int(.16 * SR)); put(out, clack(3100), 0); put(out, clack(3500), .038, .6); return out


@snd(.5)
def zetony():
    out = np.zeros(int(.9 * SR))
    for i in range(14):
        put(out, clack(rng.uniform(2700, 3900)), .02 + .055 * i * rng.uniform(.8, 1.15), rng.uniform(.4, 1))
    return out


@snd(.42)
def wygrana():
    a = seq(*[tone(f, .085, 7, "tri") + .4 * tone(2 * f, .085, 9) for f in (659, 784, 988)], tone(1319, .5, 5, "tri") + .5 * tone(2638, .5, 7))
    out = np.zeros(len(a) + int(.25 * SR)); out[:len(a)] += a
    for i in range(7):
        put(out, clack(rng.uniform(3000, 4200)), .12 + i * .06, .35)
    return out


@snd(.5)
def wygrana_duza():
    d = 2.6; out = np.zeros(int(d * SR))
    for i, f in enumerate((523, 659, 784, 1047, 784, 1047, 1319, 1568)):
        put(out, tone(f, .3, 8, "sq") * .5 + tone(f, .3, 5, "tri"), i * .105)
    for f in (1047, 1319, 1568, 2093):
        put(out, tone(f, 1.4, 2.2, "tri"), .88, .55)
    for i in range(60):
        put(out, clack(rng.uniform(2800, 4400)), .3 + 2.1 * rng.beta(1.3, 1.6), rng.uniform(.15, .5))
    return out


@snd(.32)
def przegrana():
    return seq(tone(330, .16, 5, "tri"), tone(262 * (1 + .012 * np.sin(2 * np.pi * 7 * t(.45))), .45, 4, "tri"))


# --- parter ---

@snd(.6)
def wajcha():
    out = np.zeros(int(.55 * SR))
    for i in range(7):
        put(out, clack(900 + 60 * i, .05, 90) + bucket(180, .05, .1, .2) * .4, .02 + i * .038, .5 + .05 * i)
    put(out, bucket(95, .25, .4, .5) + tone(1500, .25, 24) * .25, .32); return out


@snd(.35)
def beben():
    """Kręcące się bębny: terkot, 3 s."""
    d = 3.0; out = np.zeros(int(d * SR)); at = 0.0
    while at < d - .1:
        put(out, lp(noise(.03), 2600) * np.exp(-t(.03) * 160) + tone(420, .03, 150) * .5, at, rng.uniform(.6, 1)); at += .034
    return out * env(d, (0, 0), (.1, 1), (d - .4, 1), (d, 0))


@snd(.6)
def beben_stop():
    return bucket(140, .16, .5, .9, decay=26) + tone(1250, .16, 50) * .35


@snd(.4)
def napiecie():
    """Trzeci bęben jeszcze jedzie: rosnące pikanie."""
    out = np.zeros(int(1.5 * SR))
    for i in range(12):
        put(out, tone(660 * 2 ** (i / 12), .09, 22, "tri"), .11 * i, .4 + .05 * i)
    return out


@snd(.5)
def tyk_kola():
    return tone(1700, .04, 95) + hp(noise(.04), 2500) * np.exp(-t(.04) * 220) * .7 + bucket(320, .04, .1, .1) * .4


@snd(.34)
def kulka():
    """Kulka po bieżni, 4 s, coraz wolniej."""
    d = 4.0; x = t(d); rate = 3.2 * np.exp(-x * .32) + .7
    roll = lp(hp(noise(d), 500), 3200) * (1 + .7 * np.sin(2 * np.pi * np.cumsum(rate) / SR)); return roll * env(d, (0, 0), (.15, 1), (d - .5, .55), (d, 0))


@snd(.5)
def kulka_skok():
    return clack(4100, .07, 85)


@snd(.55)
def fanfara():
    out = np.zeros(int(1.5 * SR))
    for at, f, d in ((0, 392, .13), (.14, 523, .13), (.28, 659, .13), (.42, 784, .26), (.70, 659, .13), (.84, 784, .6)):
        x = t(d); y = sum(np.sin(2 * np.pi * f * k * x) / k ** 1.1 for k in range(1, 8)) * env(d, (0, 0), (.02, 1), (d - .04, .8), (d, 0)); put(out, y, at)
    return out


@snd(.5)
def tup():
    """Mebel podskakuje na torze."""
    return bucket(120, .16, .5, .35, decay=24) + lp(noise(.16), 700) * np.exp(-t(.16) * 40) * .6


@snd(.45)
def kolek():
    return tone(1480, .16, 26) + .5 * tone(2960, .16, 40) + .3 * tone(4430, .16, 60)


@snd(.6)
def kosz():
    return bucket(88, .4, .5, .8, decay=11) + lp(noise(.4), 1200) * np.exp(-t(.4) * 22) * .7


@snd(.4)
def ding():
    return seq(tone(1175, .35, 6) + .4 * tone(2350, .35, 9), tone(932, .8, 4.5) + .4 * tone(1864, .8, 7))


@snd(.36)
def winda_jedzie():
    """Silnik windy, 8 s, da się puszczać wyżej."""
    d = 8.0; x = t(d); hum = tone(98, d, 0, "tri") + .5 * tone(147, d, 0, "tri") + .25 * tone(294 * (1 + .004 * np.sin(2 * np.pi * 5 * x)), d, 0)
    return (hum + lp(noise(d), 500) * .5) * (1 + .15 * np.sin(2 * np.pi * 9 * x)) * env(d, (0, 0), (.3, 1), (d - .3, 1), (d, 0))


@snd(.75)
def lina():
    """Pęka lina: brzdęk i świst."""
    d = 1.1; out = np.zeros(int(d * SR)); put(out, sum(tone(f, .9, k) for f, k in ((311, 6), (467, 7), (830, 9), (1430, 13))), 0); put(out, hp(noise(.12), 1500) * np.exp(-t(.12) * 40), 0, 1.4)
    put(out, tone(1900 * np.exp(-t(.8) * 3.2) + 120, .8, 1.5, "tri"), .18, .7); return out


@snd(.85)
def lup():
    """Kabina uderza w dół szybu."""
    d = 1.3; return tone(48 + 60 * np.exp(-t(d) * 26), d, 5) * 1.6 + lp(noise(d), 1400) * np.exp(-t(d) * 9) + .3 * sum(tone(f, d, k) for f, k in ((523, 7), (811, 9), (1290, 12)))


# --- piwnica ---

@snd(.5)
def kosci_trzepot():
    out = np.zeros(int(.5 * SR))
    for i in range(9):
        put(out, clack(rng.uniform(1700, 2500), .05, 100), .02 + i * .05 * rng.uniform(.85, 1.1), rng.uniform(.4, .9))
    return out


@snd(.6)
def kosci():
    out = np.zeros(int(.75 * SR)); at = 0
    for i in range(9):
        put(out, clack(rng.uniform(1500, 2300), .06, 80) + bucket(210, .06, .1, .3) * .5, at, .95 ** i * rng.uniform(.5, 1)); at += rng.uniform(.04, .11)
    return out


@snd(.35)
def kubek():
    """Kubek szura po kartonie."""
    d = .22; return lp(hp(noise(d), 700), 3600) * env(d, (0, 0), (.05, 1), (d, 0))


@snd(.5)
def kubek_stuk():
    return bucket(410, .12, .2, .4, decay=32) + tone(980, .12, 45) * .3


@snd(.5)
def klapy():
    """Otwierany karton."""
    d = .28; return lp(hp(noise(d), 400), 2600) * env(d, (0, 0), (.02, 1), (.09, .3), (.13, .9), (d, 0)) + bucket(170, d, .2, .3) * .4


@snd(.9)
def huk():
    """Petarda."""
    d = 1.0; return (noise(d) * np.exp(-t(d) * 26) + lp(noise(d), 900) * np.exp(-t(d) * 6) * 1.4 + tone(55 + 130 * np.exp(-t(d) * 40), d, 8) * 1.5)


@snd(.45)
def drzwi():
    d = .55; x = t(d); creak = tone(210 + 130 * np.abs(np.sin(x * 23)), d, 1, "sq") * lp(np.abs(noise(d)), 50); out = lp(creak, 1600) * env(d, (0, 0), (.06, 1), (.42, .6), (d, 0)) * 1.2
    put(out, bucket(150, .12, .2, .5), .42, .5); return out


@snd(.6)
def tesciowa():
    """Teściowa w drzwiach: oburzone „NO PROSZĘ!” na trąbce z tłumikiem."""
    d = .85; x = t(d); f = np.interp(x, [0, .10, .16, .3, .38, .6, d], [300, 520, 380, 640, 560, 380, 300]) * (1 + .02 * np.sin(2 * np.pi * 14 * x))
    v = sum(np.sin(2 * np.pi * np.cumsum(f * k) / SR) * np.exp(-((f * k - 1150) / 700) ** 2) for k in range(1, 9)) + .2 * tone(f, d, 0, "sq"); return v * env(d, (0, 0), (.04, 1), (.18, .5), (.24, 1), (d - .1, .8), (d, 0))


@snd(.5)
def klakson():
    d = .42; return (tone(415, d, 0, "sq") + tone(523, d, 0, "sq") + tone(831, d, 0, "tri") * .4) * env(d, (0, 0), (.02, 1), (d - .05, 1), (d, 0))


@snd(.32)
def przejazd():
    """Auto śmiga obok."""
    d = .8; x = t(d); return (lp(noise(d), 1300) + tone(150 - 40 * x, d, 0, "tri") * .8) * np.exp(-((x - .35) / .16) ** 2)


@snd(.8)
def stuk():
    """Potrącenie na ulicy."""
    d = .5; return tone(70 + 120 * np.exp(-t(d) * 35), d, 10) * 1.5 + lp(noise(d), 2400) * np.exp(-t(d) * 24) + tone(620, d, 20) * .2


@snd(.42)
def betoniarka():
    """Bęben z kulami, 4 s."""
    d = 4.0; out = lp(noise(d), 260) * 1.4 + tone(62, d, 0, "tri") * .8
    for i in range(60):
        put(out, clack(rng.uniform(900, 1700), .06, 80), rng.uniform(.1, d - .15), rng.uniform(.3, .9))
    return out * env(d, (0, 0), (.3, 1), (d - .4, 1), (d, 0))


@snd(.55)
def kula():
    out = np.zeros(int(.5 * SR))
    for i, at in enumerate((0, .13, .22, .28, .32)):
        put(out, clack(1250, .07, 60) + bucket(240, .07, .1, .2) * .5, at, .62 ** i)
    return out


# --- salon ---

@snd(.42)
def karta():
    d = .13; return hp(noise(d), 1700) * env(d, (0, 0), (.015, 1), (.05, .25), (.075, .8), (d, 0)) + tone(300, d, 60) * .3


@snd(.42)
def tasowanie():
    out = np.zeros(int(.9 * SR))
    for i in range(26):
        put(out, hp(noise(.02), 2200) * np.exp(-t(.02) * 180), .03 + .028 * i + .004 * rng.uniform(-1, 1), .5 + .5 * np.sin(i / 25 * np.pi))
    return out


@snd(.55)
def waga():
    """Szala opada z brzękiem."""
    d = .9; return sum(tone(f, d, k) * a for f, k, a in ((620, 5, 1), (987, 7, .6), (1570, 9, .4))) + bucket(110, d, .4, .5) * .9


@snd(.4)
def moneta_lot():
    """Moneta wiruje w powietrzu, 1,6 s."""
    d = 1.6; x = t(d); return (tone(2900, d, .4) + .6 * tone(4350, d, .5)) * (.35 + .65 * np.abs(np.sin(2 * np.pi * 7.5 * x))) * env(d, (0, 0), (.02, 1), (d, .5))


@snd(.55)
def moneta():
    out = np.zeros(int(1.2 * SR)); at = 0; gap = .20
    for i in range(12):
        put(out, tone(2500, .25, 16) + .6 * tone(3900, .25, 22) + clack(1800, .25) * .4, at, .86 ** i); at += gap; gap *= .78
    return out


@snd(.45)
def werble():
    d = 2.0; out = np.zeros(int(d * SR)); at = 0.0
    while at < d - .06:
        put(out, lp(hp(noise(.05), 500), 5000) * np.exp(-t(.05) * 60) + bucket(190, .05, .1, .3) * .5, at, .35 + .65 * at / d); at += .043
    return out


@snd(.5)
def tak():
    """Pilot, przycisk na ekranie."""
    return tone(880, .05, 30, "tri") + tone(1320, .05, 40)


if __name__ == "__main__":
    for n in sys.argv[1:] or ALL:
        fn, peak, q = ALL[n]
        x = fn()
        k = min(len(x), 200); x[-k:] *= np.linspace(1, 0, k)
        M.save(n, x, peak, q)
        print(n, "%.2f s" % (len(x) / SR))
