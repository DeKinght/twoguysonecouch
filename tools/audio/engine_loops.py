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


def process(path):
    x, sr = load(path)
    n = int(round(len(x) / sr * SR))
    X = np.fft.rfft(x)
    m = n // 2 + 1
    x = np.fft.irfft(X[:m], n) * n / len(x)
    x = filt(x, SR, lambda f: 1 / (1 + (28 / np.maximum(f, .1)) ** 6) * (1 + .9 * f ** 2 / (f ** 2 + 260 ** 2)))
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
