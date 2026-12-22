"""Obróbka dźwięków otoczenia (tools/audio/ambient_sounds.sh) do gry.

python tools/audio/ambient_process.py KATALOG_SUROWYCH  -> assets/audio/ambient/*.wav

- wszystko: mono, 32 kHz, 16 bit (mniej miejsca, w grze i tak gra cicho / w 3D),
- pętle (nazwa bez _a/_b): bez pomruku < 30 Hz, wyrównana głośność RMS, długość bez zmian -
  szew zapętlenia od ElevenLabs zostaje nietknięty (zero obcinania i wyciszania końców),
- jednorazowe (_a, _b): przycięta cisza z przodu i z tyłu, krótkie wyciszenie końca,
  normalizacja szczytu. Głośności w grze ustawia scripts/audio/ambience.gd.
"""
import glob
import os
import sys
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/ambient")
LOOP_RMS = 0.12
SHOT_PEAK = 0.85


def load(path):
    with wave.open(path) as w:
        sr, ch = w.getframerate(), w.getnchannels()
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768.0
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    return x, sr


def resample(x, sr):
    if sr == SR:
        return x
    n = int(round(len(x) * SR / sr))
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def highpass_cyclic(x, cut=30.0):
    """Filtr w dziedzinie częstotliwości na całym (zapętlonym) nagraniu - szew zostaje ciągły."""
    f = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    f *= np.clip((freqs - cut * 0.5) / (cut * 0.5), 0.0, 1.0)
    return np.fft.irfft(f, len(x))


def trim(x, thresh=0.02, pad=0.03, fade=0.06):
    env = np.abs(x)
    loud = np.nonzero(env > thresh * env.max())[0]
    if len(loud) == 0:
        return x
    a = max(0, loud[0] - int(pad * SR))
    b = min(len(x), loud[-1] + int(pad * SR * 4))
    y = x[a:b].copy()
    n = min(int(fade * SR), len(y) // 3)
    y[-n:] *= np.linspace(1.0, 0.0, n)
    m = min(int(0.004 * SR), len(y) // 4)
    y[:m] *= np.linspace(0.0, 1.0, m)
    return y


def save(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    src = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(src, "*.wav"))):
        name = os.path.splitext(os.path.basename(path))[0]
        x, sr = load(path)
        x = resample(x, sr)
        shot = name.endswith("_a") or name.endswith("_b")
        if shot:
            x = trim(highpass_cyclic(x))
            x *= SHOT_PEAK / (np.abs(x).max() or 1.0)
        else:
            x = highpass_cyclic(x)
            x *= LOOP_RMS / (np.sqrt(np.mean(x * x)) or 1.0)
            peak = np.abs(x).max()
            if peak > 0.95:
                x *= 0.95 / peak
        save(os.path.join(OUT, name + ".wav"), x)
        print("%-18s %5.2f s  %s" % (name, len(x) / SR, "jednorazowy" if shot else "pętla"))


if __name__ == "__main__":
    main()
