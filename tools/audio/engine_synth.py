"""Silniki liczone od zera: V8 (bus i muscle cary) i V10 (supersamochód), do tego skrzynia i toczenie busa.

    python tools/audio/engine_synth.py      -> assets/audio/van/v8_*.wav, assets/audio/engines/v10_*.wav, reszta w assets/audio/van

Żadnego nagrania silnika tu nie ma. Charakter (tabele w ENGINES) zmierzony na prawdziwych autach:
  1. tony     - barwa wydechu [dB] w punktach KNOTS,
  2. szum     - tak samo, spaliny,
  3. cylindry - każdy gra inaczej, więc oprócz zapłonów słychać drabinkę tonów co jeden cykl. V8: prawie wszystkie stopnie mocne, stąd bulgot.
                V10: mocny tylko co piąty (zapłony jednej strony), stąd czysty krzyk. Gdy cylindry są równe, silnik brzmi jak robot, a gdy każdy
                zapłon jest przypadkowy - jak szum.
Do tego powolne pływanie obrotów i drobne różnice między zapłonami, na jałowym większe.

Każdy plik silnika ma tyle samo cykli i próbek (jakby kręcił "ref" obr/min), więc w grze lecą razem w AudioStreamSynchronized z wysokością obroty / ref,
w zgodnej fazie (scripts/vehicles/engine_bank.gd). "_c" = bez gazu. Stuk biegów, wybój i odpalanie są z nagrań (tools/audio/van_src).
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from van_process import HIT_DB, LOOP_DB, SR, cyc, limit, load, loudness, save as write  # noqa: E402

SRC = os.path.join(HERE, "van_src")
SMEAR = .9
KNOTS = np.array([40, 60, 85, 120, 170, 240, 340, 480, 680, 960, 1360, 1900, 2700, 3800, 5400.])
OCTAVES = np.array([45, 90, 180, 355, 710, 1400, 2800, 5600.])
# cycles: pętla ma być długa, bo powtórkę co 2 s słychać. bands i ref: te same w EngineBank.SETS. fix_from: od tej oktawy całość dociągamy do "levels".
ENGINES = {
    "v8": {"dir": "van", "ref": 1500.0, "cycles": 128, "bands": (700, 900, 1150, 1500, 1950, 2500, 3200, 4000, 5000), "full": 2600, "fix_from": 0,
           "bank": (0, 1, 1, 0, 1, 0, 0, 1), "uneven": .35, "hard": .4,
           "gas": ([-19, -15, -10, -5, -1, 0, -1, -7, -12, -18, -20, -21, -23, -22, -21],
             [-16, -15, -13, -10, -8, -7, -7, -10, -12, -13, -12, -12, -17, -20, -22],
             [7, 1, 3, -2, 7, -6, 1, 14, 5, -3, 7, -2, 9, 3, 1, 5, 2, -4, 3, 1, 7, 3, 0, 7, 6, 5, 5, 4, 6, 2, 4, 5, 1, 1, 2, 2, 2, 3, 2, 3, 1, 2, 2, 2, 2, 1, 4, 0, 3, 2, 2, 0, 1, -1, 0, 0, 1, 0, -2, 0, 0, 0, -1, -3]),
           "coast": ([-8, -5, -2, -1, 0, -1, -3, -7, -12, -16, -21, -26, -30, -34, -38],
             [-17, -16, -15, -13, -12, -12, -13, -15, -18, -18, -17, -18, -22, -26, -29],
             [-2, -5, 9, -6, 9, 5, -1, 5, 2, -2, 3, 1, 5, 0, -2, -1, 2, -1, 0, -4, 0, 0, -2, 2, 0, -1, 1, 4, 0, 4, 0, 3, 2, 2, 3, 3, 0, 1, -1, 0, 2, 1, 4, 3, -1, 0, 1, 0, 1, -2, 0, -1, -1, -1, -2, -1, -4, -2, -3, -2, -1, -3, -3, 0]),
           "idle": ([-14, -6, -1, 0, -3, -9, -15, -21, -27, -33, -39, -45, -50, -56, -62],
             [-14, -1, 7, 6, 1, -5, -10, -16, -22, -27, -33, -39, -44, -50, -55],
             [-9, -9, -8, -6, 2, 5, 0, 10, -2, 2, -1, -2, 3, 4, 5, 12, 8, 3, 5, 4, -1, -6, -6, 2, 9, 1, -3, -2, -3, -1, 1, -4, 1, -1, 2, 3, -1, -2, -1, -3, -4, -4, -4, 0, -1, 0, 4, -1, 1, 0, 1, 1, 1, -3, 0, 2, 3, 0, -1, 0, -4, -3, 1, -1]),
           "levels": {"gas": [-27, -14, -4, -4, -11, -15, -20, -27], "coast": [-26, -9, -5, -3, -11, -14, -20, -29], "idle": [-15, -1, -8, -16, -24, -27, -29, -36]}},
    "v10": {"dir": "engines", "ref": 3000.0, "cycles": 256, "bands": (1000, 1500, 2200, 3100, 4200, 5500, 7000, 8600), "full": 3600, "fix_from": 1000,
            "bank": (0, 1) * 5, "uneven": .10, "hard": .35,
            "gas": ([0, -4, -5, -5, -5, -5, -9, -17, -24, -26, -33, -33, -33, -36, -39],
             [-13, -13, -13, -13, -8, -7, -8, -12, -16, -16, -24, -27, -29, -31, -34],
             [-9, -11, -13, -12, 17, -4, -1, 0, -2, 9, -2, -1, 1, 4, 20, 4, 8, 5, 1, 13, 6, 10, 9, 9, 15, 7, 7, 3, 2, 8, 4, 7, 3, 1, 5, 1, 2, 2, 0, 3, 1, 1, -1, -1, 3, -1, -1, -1, -3, 0, -3, -2, -4, -3, -1, -2, -2, -3, -4, -2, -5, -3, -4, -3]),
            "coast": ([0, -1, -1, 0, 0, -1, -4, -9, -14, -18, -23, -27, -32, -39, -47],
             [-13, -13, -13, -13, 3, 4, 2, -2, -7, -10, -15, -19, -21, -29, -36],
             [2, -5, -5, -7, 17, 5, 0, -1, 0, 4, -1, -2, -3, -2, 4, 2, 5, 3, 2, 2, -1, 0, -1, 0, 0, -2, -2, -2, -2, -2, -2, -1, -3, -3, -3, -4, -2, -3, -3, 1, -1, -2, -1, -1, -1, 0, 0, 0, 1, 2, 0, 0, 0, 1, 1, 1, -1, 1, 1, 2, 0, 1, 0, 1]),
            "idle": None,
            "levels": {"gas": [-24, -20, -4, -4, -9, -16, -22, -31], "coast": [-24, -18, -6, -2, -12, -19, -25, -35], "idle": [-22, -12, -6, -3, -13, -19, -22, -31]}},
}
ENGINES["v10"]["idle"] = ENGINES["v10"]["coast"]


def drift(n, knots, seed):
    """Powolne, przypadkowe pływanie (w kółko), odchylenie 1."""
    k = np.random.default_rng(seed).normal(0, 1, n); f = np.fft.rfftfreq(n, 1 / n); y = np.fft.irfft(np.fft.rfft(k) * np.exp(-(f / knots) ** 2), n); y -= y.mean(); return y / y.std()


def tone(table, f):
    """Barwa [dB] przy częstotliwości f, poza tabelą opada."""
    l = np.log(np.maximum(f, 1.0)); return np.interp(l, np.log(KNOTS), table) - np.maximum(0, np.log2(np.maximum(f, 1) / 5400)) * 14 - np.maximum(0, np.log2(40 / np.maximum(f, 1))) * 14


def engine(kind, rpm, gas):
    """Pętla przy stałych obrotach; gas 0..1. Między jałowym a "full" obr/min charakter przechodzi płynnie."""
    E = ENGINES[kind]; CYCLES = E["cycles"]; N = len(E["bank"]); LEVELS = E["levels"]
    n = int(round(CYCLES * 120.0 / rpm * SR)); f1 = rpm / 120.0; up = np.clip(np.log(rpm / E["bands"][0]) / np.log(E["full"] / E["bands"][0]), 0, 1); up = up * up * (3 - 2 * up)
    tones, hiss, pattern = [up * (gas * np.array(g, float) + (1 - gas) * np.array(c, float)) + (1 - up) * np.array(i, float) for g, c, i in zip(E["gas"], E["coast"], E["idle"])]
    # wspólne dla wszystkich zakresów, żeby zostały w zgodnej fazie
    wander = drift(CYCLES * 32, 26, 1); wander = np.interp(np.arange(n) / n * len(wander), np.arange(len(wander) + 1), np.r_[wander, wander[:1]])
    fires = np.random.default_rng(6).normal(0, 1, CYCLES * N); fires = np.convolve(np.tile(fires, 3), [.25, .5, .25], "same")[CYCLES * N:CYCLES * 2 * N]; pos = np.arange(n) / n * CYCLES * N; i = pos.astype(int); t = pos - i; t = t * t * (3 - 2 * t); power = fires[i] * (1 - t) + fires[(i + 1) % len(fires)] * t
    angle = 2 * np.pi * (np.arange(n) / n * CYCLES + wander * (.007 + .008 * (1 - up)))
    # fazy drabinki: jak od nierównych zapłonów (dwa kolektory), a nie przypadkowe - inaczej znika uderzenie
    r = np.random.default_rng(88); when = np.arange(N) / N + r.uniform(-.006, .006, N) + np.array(E["bank"]) * .012; push = 1 + r.uniform(-E["uneven"], E["uneven"], N)
    smear = np.cumsum(np.random.default_rng(12).normal(0, 1, 260) * SMEAR)            # rura rozmywa zapłon: bez tego każdy był ostrą szpilką i dźwięk trzeszczał
    y = np.zeros(n)
    for k in range(1, int(min(240, 5400 / f1)) + 1):
        p = pattern[k - 1] if k <= len(pattern) else pattern[40 + k % 16]
        y += 10 ** ((tone(tones, k * f1) + p) / 20) * np.cos(k * angle + np.angle((push * np.exp(-2j * np.pi * k * when)).sum()) - .5 * np.log2(k + 1) + smear[k])
    y *= 1 + power * (.05 + .08 * (1 - up) + .03 * (1 - gas))
    # szum pulsuje razem z zapłonami
    e = np.maximum(cyc(np.abs(y), SR, lambda f: np.exp(-(f / (rpm * N / 120 * 1.6)) ** 2)), 0); e /= e.mean(); w = np.random.default_rng(int(rpm) + int(gas * 9)).normal(0, 1, n)
    y += cyc(w * (.35 + .65 * e), SR, lambda f: 10 ** (tone(hiss, f) / 20)) * np.sqrt(SR / 2 / f1) * .5
    y /= y.std(); hard = E["hard"] * (1 + .7 * gas); y = np.tanh(y * hard) / hard                 # tłumik i nagranie ściskają szczyty: gęściej i groźniej
    want = up * (gas * np.array(LEVELS["gas"], float) + (1 - gas) * np.array(LEVELS["coast"], float)) + (1 - up) * np.array(LEVELS["idle"], float); have = octaves(y); fix = np.clip(want - have, -12, 12) * np.where(OCTAVES < max(60 + rpm / 30, E["fix_from"]), 0, 1)
    y = cyc(y, SR, lambda f: 10 ** (np.interp(np.log(np.maximum(f, 1)), np.log(OCTAVES), fix) / 20)); return limit(y * 10 ** ((LOOP_DB - loudness(y)) / 20))


def octaves(x):
    f = np.fft.rfftfreq(len(x), 1 / SR); p = np.abs(np.fft.rfft(x)) ** 2; o = np.array([p[(f > q / 1.41) & (f <= q * 1.41)].sum() + 1e-9 for q in OCTAVES]); return 10 * np.log10(o / o.sum())


def refit(x, m):
    X = np.fft.rfft(x); k = min(len(X), m // 2 + 1); Y = np.zeros(m // 2 + 1, complex); Y[:k] = X[:k]; return np.fft.irfft(Y, m) * m / len(x)


def bands():
    for kind, E in ENGINES.items():
        m = int(round(E["cycles"] * 120.0 / E["ref"] * SR))
        for rpm in E["bands"]:
            for gas, tail in ((1.0, ""), (0.0, "_c")):
                write("../%s/%s_%d%s" % (E["dir"], kind, rpm, tail), refit(engine(kind, rpm, gas), m))


def slow(x, k):
    """Wolniej i niżej: cięższy kawał żelaza."""
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def hits():
    """Bieg: głuche „tup” z nagrań skrzyni, bez wszystkiego powyżej ~600 Hz (to brzmiało jak kichnięcie). Wybój: dwa nagrania pudła auta."""
    for out, src, k, hi in (("gear_a", "shift_up_b", .80, 600), ("gear_b", "shift_up_a", .86, 600), ("gear_c", "shift_up_b", .72, 520), ("bump_b", "body_bump_b", .85, 3000)):
        x, _ = load(os.path.join(SRC, src + ".wav")); x = cyc(np.concatenate([slow(x, k), np.zeros(1600)]), SR, lambda f: 1 / np.sqrt(1 + (f / hi) ** 4)); x[-1600:] *= np.linspace(1, 0, 1600); write(out, limit(x * 10 ** ((HIT_DB - loudness(x, .2)) / 20)))


def ignition():
    """Odpalanie każdego auta: początek nagrania (CREDITS.md), rozrusznik i chwila, gdy silnik łapie (0,6 s) - dalej gra już EngineBank / EngineSound."""
    x, _ = load(os.path.join(SRC, "ignition.wav")); n = len(x); t = np.arange(n) / SR; x = cyc(np.r_[x, np.zeros(SR // 5)], SR, lambda f: 1 / (1 + (35 / np.maximum(f, .1)) ** 6))[:n]
    x = x * np.where(t < .5, 1.8, 1.8 - .8 * np.clip((t - .5) / .1, 0, 1)) * np.minimum(1, t / .005) * np.cos(np.pi / 2 * np.clip((t - .75) / (n / SR - .75), 0, 1)) ** 2; write("engine_start", limit(x * 10 ** ((HIT_DB - loudness(x, .2)) / 20)))


def road():
    """Toczenie: dudnienie karoserii i szum bieżnika, falujące przypadkowo. Pętla 9 s."""
    n = 9 * SR; w = lambda s, lo, hi: (lambda x: x / x.std())(cyc(np.random.default_rng(s).normal(0, 1, n), SR, lambda f: 1 / np.sqrt(1 + (lo / np.maximum(f, .1)) ** 4) / np.sqrt(1 + (f / hi) ** 4)))
    x = w(1, 45, 160) * .6 * (1 + .18 * drift(n, 14, 3)) + w(2, 350, 1100) * .5 * (1 + .14 * drift(n, 20, 4)) + w(3, 1200, 3200) * .10; write("road", limit(x * 10 ** ((LOOP_DB - loudness(x)) / 20)))


if __name__ == "__main__":
    for job in (bands, hits, ignition, road):
        job()
