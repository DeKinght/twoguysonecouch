"""Dźwięki dostawczaka graczy z surowych nagrań (tools/audio/van_sfx.sh).

python tools/audio/van_process.py KATALOG_Z_NAGRANIAMI   -> assets/audio/van/*.wav

- Silnik V8: pętle jałowa / niska / średnia / wysoka. Częstotliwość zapłonów (8 cylindrów: obr/15) mierzymy z widma
  i wypisujemy obroty nagrania - te liczby wpisuje się do VanSound.REC, żeby wysokość dźwięku
  zgadzała się z obrotami i pętle przenikały się bez dudnienia. "_coast" = to samo nagranie bez gazu
  (przytłumione), gra w tej samej fazie.
- Wszystko ma tę samą głośność słyszaną (filtr K jak w pomiarach LUFS): pętle LOOP_DB, pojedyncze HIT_DB.
  O tym, co głośniejsze w grze, decyduje tylko tabelka MIX w scripts/vehicles/van_sound.gd.
"""
import os
import sys
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfiltfilt

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/van")
LOOP_DB, HIT_DB = -16.0, -12.0

# wyjście: (nagranie, od, do [s], dolny i górny filtr [Hz])
ENGINE = {"engine_idle": ("engine_idle__b", (58, 66)), "engine_low": ("engine_low__b", (78, 87)),
          "engine_mid": ("engine_mid__b", (105, 115)), "engine_high": ("engine_high__c", (146, 156))}
# Wspólna barwa wszystkich zakresów [dB w oktawach od 45 Hz]: bas zostaje, ale warkot 200-900 Hz
# musi być mocny - głośniki laptopa niżej prawie nie grają i silnik robił się "słaby".
VOICE = {45: -3, 90: 0, 180: 0, 355: -2, 710: -6, 1400: -12, 2800: -21, 5600: -33}
LOOPS = {
    "tire_squeal": ("tire_squeal", .35, 3.0, 350, 5000),
    "tire_scrub": ("tire_scrub__b", .2, 3.8, 90, 4200),
    "tire_dirt": ("tire_dirt", 2.1, 3.9, 120, 5000),
    "brake_rub": ("brake_rub", .3, 3.9, 250, 4500),
    "road_roll": ("road_roll", 0, 6.0, 45, 2500),
}
HITS = {
    "engine_start": ("engine_start", 40, 6000), "engine_stop": ("engine_stop", 40, 4000),
    # skrzynia ma tylko głucho stuknąć - wszystko powyżej ~1 kHz brzmiało jak kichnięcie
    "shift_up_a": ("shift_up_a", 55, 900), "shift_up_b": ("shift_up_b", 55, 900),
    "shift_down_a": ("shift_down_a", 70, 900), "lift": ("lift_b", 50, 1100),
    "air_stop": ("air_stop", 300, 4800),
    "brake_squeak": ("brake_squeak", 200, 3600),
    "handbrake_on": ("handbrake_on", 120, 4500), "handbrake_off": ("handbrake_off", 120, 4500),
    "tire_chirp": ("tire_chirp", 250, 4500),
    "body_bump_a": ("body_bump_a", 45, 3500), "body_bump_b": ("body_bump_b", 45, 3500),
    "crash_light": ("crash_light", 45, 6000), "crash_hard": ("crash_hard", 45, 7000),
}


CUT = {"engine_start": 1.0}   # dalej w nagraniu jest cisza i drugie szczeknięcie
# Mają westchnąć i zgasnąć: [narastanie, opadanie] w sekundach (nagrania urywają się nagle).
SIGH = {"lift": (.03, .3), "air_stop": (.05, .42)}


def load(path):
    with wave.open(path) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()) / 32768.0
        sr = w.getframerate()
    x = x[:, np.argmax((x ** 2).mean(0))] if x.shape[1] == 2 and np.corrcoef(x.T)[0, 1] < .4 else x.mean(1)
    return x, sr


def cyc(x, sr, gain):
    return np.fft.irfft(np.fft.rfft(x) * gain(np.fft.rfftfreq(len(x), 1 / sr)), len(x))


def resample(x, sr):
    n = int(round(len(x) * SR / sr))
    X = np.fft.rfft(x)
    return np.fft.irfft(X[:n // 2 + 1], n) * n / len(x)


def kweight(x, sr=SR):
    """Filtr K (BS.1770): podbita góra, obcięty dół - tak głośno, jak słyszy ucho."""
    def biquad(f0, q, db, shelf):
        a, w = 10 ** (db / 40), 2 * np.pi * f0 / sr
        al, c = np.sin(w) / (2 * q), np.cos(w)
        if shelf:
            s = 2 * np.sqrt(a) * al
            b = [a * ((a + 1) + (a - 1) * c + s), -2 * a * ((a - 1) + (a + 1) * c), a * ((a + 1) + (a - 1) * c - s)]
            d = [(a + 1) - (a - 1) * c + s, 2 * ((a - 1) - (a + 1) * c), (a + 1) - (a - 1) * c - s]
        else:
            b, d = [(1 + c) / 2, -(1 + c), (1 + c) / 2], [1 + al, -2 * c, 1 - al]
        return np.array(b) / d[0], np.array(d) / d[0]
    for args in ((1500, .707, 4.0, True), (38, .5, 0, False)):
        b, a = biquad(*args)
        x = lfilter(b, a, x)
    return x


def db(v):
    return 20 * np.log10(max(v, 1e-9))


def loudness(x, win=None):
    k = kweight(x) ** 2
    if win:
        n = min(len(k), int(SR * win))
        return db(np.sqrt(np.convolve(k, np.ones(n) / n, "valid").max()))
    return db(np.sqrt(k.mean()))


def limit(x, top=.89):
    return np.tanh(x / top) * top if np.abs(x).max() > top * .8 else x


def flatten(x, sigma=.2, power=.85):
    """Wyrównuje falowanie głośności (pętla ma być równa - rytm nadaje jej gra)."""
    e = np.sqrt(np.maximum(cyc(x * x, SR, lambda f: np.exp(-2 * (np.pi * f * sigma) ** 2)), 1e-10))
    return x * (np.median(e) / np.maximum(e, np.median(e) * .1)) ** power


def seamless(x, fade=.35):
    """Koniec przenika w początek (stała moc) - do nagrań, które nie są gotową pętlą."""
    n = int(SR * fade)
    t = np.linspace(0, np.pi / 2, n)
    head = x[:n] * np.sin(t) + x[-n:] * np.cos(t)
    return np.concatenate([head, x[n:-n]])


def phase_loop(x, fade=.3):
    """Pętla cięta w zgodnej fazie: szukamy miejsca najbardziej podobnego do początku i tam łączymy.
    (Gotowa pętla z generatora miała przeskok fazy - co kilka sekund ginął główny ton silnika.)"""
    w = int(SR * fade)
    low = sosfiltfilt(butter(3, 700, fs=SR, output="sos"), x)
    head = low[:w] - low[:w].mean()
    a, b = int(len(x) * .55), len(x) - w
    n = 1 << int(np.ceil(np.log2(b - a + 2 * w)))
    seg = low[a:b + w]
    corr = np.fft.irfft(np.fft.rfft(seg, n) * np.conj(np.fft.rfft(head, n)), n)[:b - a]
    energy = np.sqrt(np.convolve(seg ** 2, np.ones(w), "valid")[:b - a]) * np.sqrt((head ** 2).sum()) + 1e-9
    k = a + int(np.argmax(corr / energy))
    t = np.linspace(0, 1, w)
    c = float((corr / energy).max())
    # zgodna faza: zwykłe przenikanie; im mniej zgodna, tym bliżej przenikania o stałej mocy
    up, down = t ** (.5 + .5 * c), (1 - t) ** (.5 + .5 * c)
    return np.concatenate([x[:w] * up + x[k:k + w] * down, x[w:k]]), c


def firing(x, lo, hi):
    """Częstotliwość zapłonów: najsilniejszy grzebień harmonicznych f, 2f, 3f... w przedziale."""
    n = len(x) * 4
    X = np.abs(np.fft.rfft(x * np.hanning(len(x)), n))
    env = sosfiltfilt(butter(3, 200, fs=SR, output="sos"), np.abs(x))
    E = np.abs(np.fft.rfft((env - env.mean()) * np.hanning(len(x)), n))
    f = np.arange(lo, hi, .05)
    def comb(S):
        s = sum(S[np.round(f * k * n / SR).astype(int)] / k ** .5 for k in range(1, 6))
        return s / s.max()
    return f[np.argmax(comb(X) + comb(E))]


def growl(x, drive=2.2):
    """Nasycenie: z basu robią się harmoniczne, które słychać też na małych głośnikach."""
    d = x / x.std()
    y = np.tanh(d * drive * .5 + .25)       # lekko niesymetrycznie - bardziej "gardłowo"
    y -= y.mean()
    return .45 * d + .75 * y / y.std()


def voice(x, strength=.8):
    """Dociąga widmo do VOICE - wszystkie zakresy obrotów brzmią jak ten sam silnik."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    p = np.abs(np.fft.rfft(x)) ** 2
    c = np.array(sorted(VOICE))
    have = np.array([10 * np.log10(p[(f > q / 1.41) & (f <= q * 1.41)].sum() + 1e-9) for q in c])
    want = np.array([VOICE[q] for q in c])
    fix = np.clip((want - want.max()) - (have - have.max()), -14, 12) * strength
    curve = np.interp(np.log(np.maximum(f, 1)), np.log(c), fix)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (curve / 20), len(x))


def save(name, x):
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def engine(raw):
    for name, (src, band) in ENGINE.items():
        x, sr = load(os.path.join(raw, src + ".wav"))
        x = resample(x, sr)
        x = cyc(x, SR, lambda f: 1 / (1 + (24 / np.maximum(f, .1)) ** 6) / np.sqrt(1 + (f / 6500) ** 6))
        x, match = phase_loop(flatten(x, .25))
        fire = firing(x, *band)
        x = voice(growl(x))
        x = limit(x * 10 ** ((LOOP_DB - loudness(x)) / 20))
        save(name, x)
        coast = cyc(x, SR, lambda f: 1 / np.sqrt(1 + (f / 600) ** 3))
        if name != "engine_idle":
            save(name + "_coast", limit(coast * 10 ** ((LOOP_DB - loudness(coast)) / 20)))
        print("%-14s zapłon %.1f Hz = %d obr/min   pętla %.2f s, zgodność fazy %.2f" % (name, fire, round(fire * 15), len(x) / SR, match))


def main(raw):
    os.makedirs(OUT, exist_ok=True)
    engine(raw)
    for name, (src, a, b, lo, hi) in LOOPS.items():
        x, sr = load(os.path.join(raw, src + ".wav"))
        x = resample(x[int(a * sr):int(b * sr)], sr)
        x = sosfiltfilt(butter(2, [lo, hi], "band", fs=SR, output="sos"), x)
        x = seamless(flatten(x, .12 if name != "road_roll" else .3))
        x = limit(x * 10 ** ((LOOP_DB - loudness(x)) / 20))
        save(name, x)
        print("%-14s %.1f s  %.1f dB" % (name, len(x) / SR, loudness(x)))
    for name, (src, lo, hi) in HITS.items():
        x, sr = load(os.path.join(raw, src + ".wav"))
        x = sosfiltfilt(butter(2, [lo, hi], "band", fs=SR, output="sos"), resample(x, sr))
        if name in CUT:
            x = x[:int(CUT[name] * SR)]
        if name == "lift":
            x = growl(x, 1.6)
        if name in SIGH:
            up, down = SIGH[name]
            t = np.arange(len(x)) / SR
            x = x * np.minimum(t / up, 1) * np.exp(-np.maximum(t - up, 0) / down)
        e = np.sqrt(np.convolve(x * x, np.ones(320) / 320, "same"))
        on = np.where(e > e.max() * .03)[0]
        x = x[max(0, on[0] - 160):on[-1] + 800].copy()
        k = min(len(x) // 3, int(SR * .08))
        x[:96] *= np.linspace(0, 1, 96)
        x[-k:] *= np.linspace(1, 0, k) ** 2
        x = limit(x * 10 ** ((HIT_DB - loudness(x, .2)) / 20))
        save(name, x)
        print("%-14s %.2f s  %.1f dB  szczyt %.2f" % (name, len(x) / SR, loudness(x, .2), np.abs(x).max()))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1])
