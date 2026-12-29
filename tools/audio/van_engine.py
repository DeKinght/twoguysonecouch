"""Silnik i skrzynia dostawczaka graczy z prawdziwych nagrań (tools/audio/van_src) -> assets/audio/van.

    python tools/audio/van_engine.py [katalog na podgląd]

SILNIK. Nagranie przyspieszone brzmi jak zabawka, a czysta synteza jak robot (każdy zapłon identyczny). Dlatego z nagrań V8 wycinamy pojedyncze
zapłony i układamy je w rytmie żądanych obrotów, za każdym razem inne: barwa zostaje prawdziwa, zmienia się tylko tempo. Szum spalin (powyżej SPLIT)
to ciągłe nagranie, które tylko pulsuje z zapłonami - pocięty na kawałki zaczynał brzęczeć.
Każdy zakres obrotów bierze zapłony z nagrania o najbliższych obrotach, wspólna krzywa barwy (VOICE) robi z nich jeden silnik.

Każdy plik ma tyle samo cykli i próbek (jakby silnik kręcił REF obr/min), więc w grze lecą razem w AudioStreamSynchronized z wysokością obroty / REF
i zapłony wszystkich zakresów trafiają w tę samą chwilę (scripts/vehicles/van_sound.gd). "_c" = bez gazu.
"""
import os
import sys

import numpy as np
from scipy.signal import butter, hilbert, sosfiltfilt

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from van_process import HIT_DB, LOOP_DB, SR, cyc, growl, limit, load, loudness, save as write  # noqa: E402

SRC = os.path.join(HERE, "van_src")
REF = 1500.0                                                   # VanSound.REF
CYCLES = 128                                                   # pętla ma być długa: powtórkę co 2 s słychać
RPMS = (700, 900, 1150, 1500, 1950, 2500, 3200, 4000)          # VanSound.BANDS
TAKES = {"v8_idle": 61.8, "v8_low": 79.9, "v8_mid": 109.7, "v8_high": 149.1}   # nagranie -> częstotliwość zapłonów [Hz]
SPLIT = 900.0
VOICE = {45: -5, 90: 0, 180: 0, 355: -2, 710: -6, 1400: -11, 2800: -18, 5600: -29}
rng = np.random.default_rng(88)
FIRES = CYCLES * 8
ALIKE, SAME = .45, .70                                         # jaka część zapłonów z nagrania zostaje i ile w każdym wspólnego kształtu


def drift(n, knots, seed):
    """Powolne, przypadkowe pływanie (w kółko), odchylenie 1."""
    k = np.random.default_rng(seed).normal(0, 1, n); f = np.fft.rfftfreq(n, 1 / n); y = np.fft.irfft(np.fft.rfft(k) * np.exp(-(f / knots) ** 2), n); y -= y.mean(); return y / y.std()


# Wspólne dla wszystkich zakresów, żeby zapłony się zgadzały: nierówny krok, siła cylindrów i cyklu.
LAG = drift(FIRES, 40, 1) * .10 + np.tile(rng.uniform(-.05, .05, 8), CYCLES) + rng.normal(0, .025, FIRES)      # [odstępy między zapłonami]
POWER = np.exp(np.tile(rng.uniform(-.16, .16, 8), CYCLES) + rng.normal(0, .10, FIRES) + drift(FIRES, 30, 2) * .06)


def marks(x, f0):
    """Chwile zapłonów w nagraniu: szczyty tonu podstawowego."""
    a = hilbert(sosfiltfilt(butter(2, [f0 * .7, f0 * 1.35], "band", fs=SR, output="sos"), x)); ph = np.unwrap(np.angle(a)); turn = np.floor(ph / (2 * np.pi)); m = np.where(np.diff(turn) > 0)[0]
    keep = [m[0]]
    for i in m[1:]:
        if i - keep[-1] > .6 * SR / f0:
            keep.append(i)
    p = int(1.3 * SR / f0); return np.array([i for i in keep if p < i < len(x) - p])


def carpet(x, n, seed):
    """Ciągły szum z nagrania dowolnej długości: przypadkowe długie kawałki, przenikane, w kółko."""
    r = np.random.default_rng(seed); seg = min(int(.9 * SR), len(x) - 1); hop = n / max(2, round(n / (seg * .6))); y = np.zeros(n); t = np.linspace(0, 1, seg, endpoint=False); w = np.sin(np.pi * t)
    for k in range(int(round(n / hop))):
        a = r.integers(0, len(x) - seg); np.add.at(y, (int(k * hop) + np.arange(seg)) % n, x[a:a + seg] * w)
    return y


def voice(x, load, rpm):
    """Dociąga widmo do VOICE (szerokimi oktawami, więc zapłonów nie rusza)."""
    f = np.fft.rfftfreq(len(x), 1 / SR); p = np.abs(np.fft.rfft(x)) ** 2; c = np.array(sorted(VOICE)); up = np.log2(rpm / 1500.0)
    have = np.array([10 * np.log10(p[(f > q / 1.41) & (f <= q * 1.41)].sum() + 1e-9) for q in c])
    want = np.array([VOICE[q] + max(0, np.log2(q / 355)) * (1.1 * up - 3.2 * (1 - load)) - (max(0, up) * 5 if q == 45 else 0) for q in c])
    d = want - have; d -= np.average(d, weights=10 ** (want / 10)); return cyc(x, SR, lambda q: 10 ** (np.interp(np.log(np.maximum(q, 1)), np.log(c), np.clip(d, -16, 14)) / 20))


def engine(rpm, load_):
    n = int(round(CYCLES * 120.0 / rpm * SR)); per = n / FIRES; name = min(TAKES, key=lambda k: abs(np.log(TAKES[k] * 15 / rpm))); f0 = TAKES[name]
    x, sr = load(os.path.join(SRC, name + ".wav")); assert sr == SR
    low = cyc(x, SR, lambda f: 1 / np.sqrt(1 + (f / SPLIT) ** 8)); high = x - low; m = marks(x, f0); half = int(1.12 * SR / f0); win = .5 + .5 * np.cos(np.pi * np.arange(-half, half + 1) / half)
    # Zapłony podobne do średniego: całkiem przypadkowe zlewały się w szum, a identyczne brzmiały jak robot.
    cut = np.array([low[i - half:i + half + 1] * win for i in m]); cut /= np.sqrt((cut ** 2).sum(1, keepdims=True)); mean = cut.mean(0); alike = np.argsort(-(cut @ mean)); m = m[np.sort(alike[:max(24, int(len(m) * ALIKE))])]
    cut = np.array([low[i - half:i + half + 1] * win for i in m]); mean = cut.mean(0)
    r = np.random.default_rng(rpm); at = (np.arange(FIRES) + LAG) * per; y = np.zeros(n); pos, used = r.uniform(0, len(m)), []
    for k in range(FIRES):
        pos = (pos + per * f0 / SR) % len(m); near = [(int(pos) + j) % len(m) for j in range(-5, 6)]; fresh = [q for q in near if q not in used] or near; i = int(r.choice(fresh)); used = (used + [i])[-7:]
        c = int(round(at[k])); np.add.at(y, (c + np.arange(-half, half + 1)) % n, (cut[i] * (1 - SAME) + mean * SAME * 1.4) * POWER[k])
    # spaliny: pulsują z zapłonami, im wolniej, tym wyraźniej
    beat = np.zeros(n); np.add.at(beat, np.round(at).astype(int) % n, POWER ** 2); t = np.arange(int(.05 * SR)) / SR; h = np.zeros(n); h[:len(t)] = (1 - np.exp(-t / .0015)) * np.exp(-t / (.22 * per / SR + .003)); beat = np.fft.irfft(np.fft.rfft(beat) * np.fft.rfft(h), n); beat /= beat.mean()
    air = carpet(high, n, rpm + 7) * (.35 + .65 * beat); y = y / y.std() + air / air.std() * .35
    y = voice(growl(y, 1.2 + 1.6 * load_), load_, rpm); y = cyc(y, SR, lambda f: 1 / (1 + (max(28, rpm / 15 * .42) / np.maximum(f, .1)) ** 4)); return limit(y * 10 ** ((LOOP_DB - loudness(y)) / 20))


def refit(x, m):
    X = np.fft.rfft(x); k = min(len(X), m // 2 + 1); Y = np.zeros(m // 2 + 1, complex); Y[:k] = X[:k]; return np.fft.irfft(Y, m) * m / len(x)


def bands():
    m = int(round(CYCLES * 120.0 / REF * SR))
    for rpm in RPMS:
        for gas, tail in ((1.0 if rpm > 1000 else .6, ""), (0.0, "_c")):
            write("v8_%d%s" % (rpm, tail), refit(engine(rpm, gas), m))


def slow(x, k):
    """Wolniej i niżej: cięższy kawał żelaza."""
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def hits():
    """Bieg: głuche „tup” z nagrań skrzyni, bez wszystkiego powyżej ~600 Hz (to brzmiało jak kichnięcie). Wybój: dwa nagrania pudła auta."""
    for out, src, k, hi in (("gear_a", "shift_up_b", .80, 600), ("gear_b", "shift_up_a", .86, 600), ("gear_c", "shift_up_b", .72, 520), ("bump_b", "body_bump_b", .85, 3000)):
        x, _ = load(os.path.join(SRC, src + ".wav")); x = cyc(np.concatenate([slow(x, k), np.zeros(1600)]), SR, lambda f: 1 / np.sqrt(1 + (f / hi) ** 4)); x[-1600:] *= np.linspace(1, 0, 1600); write(out, limit(x * 10 ** ((HIT_DB - loudness(x, .2)) / 20)))


def road():
    """Toczenie: dudnienie karoserii i szum bieżnika, falujące przypadkowo. Pętla 9 s."""
    n = 9 * SR; w = lambda s, lo, hi: (lambda x: x / x.std())(cyc(np.random.default_rng(s).normal(0, 1, n), SR, lambda f: 1 / np.sqrt(1 + (lo / np.maximum(f, .1)) ** 4) / np.sqrt(1 + (f / hi) ** 4)))
    x = w(1, 45, 160) * .6 * (1 + .18 * drift(n, 14, 3)) + w(2, 350, 1100) * .5 * (1 + .14 * drift(n, 20, 4)) + w(3, 1200, 3200) * .10; write("road", limit(x * 10 ** ((LOOP_DB - loudness(x)) / 20)))


if __name__ == "__main__":
    if len(sys.argv) > 1:
        import van_process
        van_process.OUT = sys.argv[1]
    for job in (bands, hits, road):
        job()
