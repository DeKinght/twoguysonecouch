"""Pętle silników aut NPC z surowych nagrań (tools/audio/engine_sfx.sh).

python tools/audio/engine_loops.py katalog_z_nagraniami  -> assets/audio/engines/<typ>_{low,high}.wav

Nagranie jest już zapętlone przez ElevenLabs, więc wszystko liczymy cyklicznie (FFT), żeby nie zepsuć
szwu: mono, bez pomruku < 28 Hz, lekko podbity środek (słychać też na małych głośnikach), wyrównane
falowanie głośności, ta sama głośność każdej próbki. Głośności typów ustawia engine_sound.gd.
"""
import glob
import os
import sys
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/engines")


# nagrania za niskie jak na swoje obroty: (przyspieszenie, podbicie góry) - V12 ma wyć, a nie buczeć
TUNE = {"v12_high": (1.5, 2.2), "turbo6_high": (1.3, 1.2)}


def filt(x, sr, gain):
    return np.fft.irfft(np.fft.rfft(x) * gain(np.fft.rfftfreq(len(x), 1 / sr)), len(x))


def load(path):
    with wave.open(path) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()) / 32768.0
        sr = w.getframerate()
    if x.shape[1] == 2 and np.corrcoef(x.T)[0, 1] < 0.4:  # kanały by się znosiły - bierzemy głośniejszy
        return x[:, np.argmax((x ** 2).mean(0))], sr
    return x.mean(1), sr


def envelope(x, sr, sigma):
    return np.sqrt(np.maximum(filt(x * x, sr, lambda f: np.exp(-2 * (np.pi * f * sigma) ** 2)), 1e-9))


def diesel_high(path):
    """Wysokie obroty diesla: nagranie "high" wyje jak supersamochód (gładki ton i świst turbo), więc bierzemy
    klekot z jałowego przyspieszony 1,5x, a z "high" tylko dół. 3 obiegi klekotu = 2 obiegi "high"."""
    low, sr = load(path.replace("_high", "_low"))
    high, _ = load(path)
    n = 2 * len(high)
    knock = np.interp(np.arange(n) * 3 * len(low) / n, np.arange(3 * len(low) + 1), np.append(np.tile(low, 3), low[0]))
    knock = filt(knock, sr, lambda f: 1 / np.sqrt(1 + (f / 1100) ** 4))
    body = filt(np.tile(high, 2), sr, lambda f: 1 / np.sqrt(1 + (f / 170) ** 8))
    return knock / knock.std() + .45 * body / body.std(), sr


def process(path):
    diesel = "diesel" in os.path.basename(path)
    x, sr = diesel_high(path) if diesel and "_high" in path else load(path)
    speed, bright = TUNE.get(os.path.basename(path)[:-4], (1.0, 0.0))
    n = int(round(len(x) / sr * SR))
    X = np.fft.rfft(x)
    m = n // 2 + 1
    x = np.fft.irfft(X[:m], n) * n / len(x)
    x = filt(x, SR, lambda f: 1 / (1 + (28 / np.maximum(f, .1)) ** 6) * (1 + (.2 if diesel else .9) * f ** 2 / (f ** 2 + 260 ** 2)))
    if speed != 1.0:
        x = np.interp(np.arange(int(n / speed)) * n / int(n / speed), np.arange(n + 1), np.append(x, x[0]))
    if bright:
        x = filt(x, SR, lambda f: 1 + bright * f ** 2 / (f ** 2 + 700 ** 2))
    if "diesel6" in path:   # ciężarówka sapie: podmuch powietrza w rytm klekotu
        beat = envelope(x, SR, .012)
        air = filt(np.random.default_rng(6).normal(size=len(x)), SR,
                   lambda f: (f / 500) ** 2 / (1 + (f / 500) ** 2) / (1 + (f / 2600) ** 4))
        x = x + air / air.std() * (beat / beat.mean()) ** 1.5 * x.std() * .3
    env = envelope(x, SR, .16)
    x = x * (np.median(env) / np.maximum(env, np.median(env) * .12)) ** .9
    loud = np.sqrt(np.mean(filt(x, SR, lambda f: f ** 2 / (f ** 2 + 110 ** 2)) ** 2))
    x = x * .11 / loud
    x = np.tanh(x / .85) * .85   # miękki ogranicznik
    k = SR // 100   # koniec dociągnięty do początku, żeby szew nie klikał
    x[-k:] += np.linspace(0, 1, k) ** 2 * (x[0] - x[-1])
    return x


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for p in sorted(glob.glob(os.path.join(sys.argv[1], "*.wav"))):
        x = process(p)
        name = os.path.basename(p)
        with wave.open(os.path.join(OUT, name), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        rms = [np.sqrt(np.mean(c ** 2)) for c in np.array_split(x, 10)]
        d = np.abs(np.diff(x))
        print("%-20s szczyt %.2f  falowanie %.1f dB  szew %.2f" % (
            name, np.abs(x).max(), 20 * np.log10(max(rms) / min(rms)), abs(x[0] - x[-1]) / np.percentile(d, 99)))
