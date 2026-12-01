"""Obróbka wygenerowanych dźwięków do gry (mono, przycięta cisza, wyrównana głośność).

Użycie:
    python tools/audio/process_sfx.py steps WEJSCIE.wav KATALOG nazwa
        Tnie nagranie z kilkoma krokami na pojedyncze kroki:
        KATALOG/nazwa.wav, nazwa_2.wav, nazwa_3.wav ...
    python tools/audio/process_sfx.py trim WEJSCIE.wav WYJSCIE.wav [maks_sekund]
        Jeden dźwięk: wycina ciszę z przodu i z tyłu, wycisza koniec.
"""
import sys
import wave

import numpy as np

PEAK = 0.8          # docelowy szczyt (ok. -2 dB)
STEP_MAX = 0.45     # najdłuższy pojedynczy krok [s]


def load(path):
    w = wave.open(path)
    sr, ch = w.getframerate(), w.getnchannels()
    a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    w.close()
    if ch > 1:
        a = a.reshape(-1, ch).mean(axis=1)
    return a, sr


def save(path, a, sr, gain=None):
    if gain is None:  # własna normalizacja; przy krokach - wspólna dla całego nagrania
        gain = PEAK / (float(np.abs(a).max()) or 1.0)
    a = a * gain
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes())


def envelope(a, sr, win=0.01):
    n = max(1, int(sr * win))
    pad = (-len(a)) % n
    blocks = np.pad(np.abs(a), (0, pad)).reshape(-1, n)
    return blocks.max(axis=1), n


def fade(a, sr, fade_in=0.003, fade_out=0.06):
    a = a.copy()
    fi, fo = int(sr * fade_in), min(len(a), int(sr * fade_out))
    if fi:
        a[:fi] *= np.linspace(0, 1, fi)
    if fo:
        a[-fo:] *= np.linspace(1, 0, fo)
    return a


def trim(src, dst, max_s=None):
    a, sr = load(src)
    env, n = envelope(a, sr)
    loud = np.where(env > env.max() * 0.04)[0]
    start = max(0, loud[0] * n - int(sr * 0.008))
    end = min(len(a), (loud[-1] + 1) * n + int(sr * 0.05))
    if max_s:
        end = min(end, start + int(sr * max_s))
    a = fade(a[start:end], sr, fade_out=0.08)
    save(dst, a, sr)
    print("%s: %.2f s" % (dst, len(a) / sr))


def steps(src, out_dir, base):
    a, sr = load(src)
    env, n = envelope(a, sr)
    thr = env.max() * 0.18
    min_gap = int(0.3 * sr / n)   # bliższe uderzenia (pięta-palce) to ten sam krok
    onsets = []
    for i in range(1, len(env)):
        if env[i] > thr and env[i - 1] <= thr and (not onsets or i - onsets[-1] >= min_gap):
            onsets.append(i)
    if env[0] > thr:
        onsets.insert(0, 0)
    pieces = []
    for k, on in enumerate(onsets):
        start = max(0, on * n - int(sr * 0.008))
        stop = onsets[k + 1] * n - int(sr * 0.01) if k + 1 < len(onsets) else len(a)
        stop = min(stop, start + int(sr * STEP_MAX))
        piece = a[start:stop]
        # koniec kroku: tam, gdzie obwiednia spada pod 4% szczytu kroku
        penv, pn = envelope(piece, sr)
        tail = np.where(penv > penv.max() * 0.04)[0]
        piece = piece[:min(len(piece), (tail[-1] + 2) * pn)]
        if len(piece) < sr * 0.08 or penv.max() < env.max() * 0.3:
            continue   # trzask albo zbyt cichy krok
        pieces.append(fade(piece, sr))
    if not pieces:
        sys.exit("Nie znaleziono kroków w " + src)
    gain = PEAK / max(float(np.abs(p).max()) for p in pieces)
    for k, piece in enumerate(pieces):
        name = base if k == 0 else "%s_%d" % (base, k + 1)
        save("%s/%s.wav" % (out_dir, name), piece, sr, gain)
        print("%s/%s.wav: %.2f s" % (out_dir, name, len(piece) / sr))


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    if sys.argv[1] == "steps":
        steps(sys.argv[2], sys.argv[3], sys.argv[4])
    elif sys.argv[1] == "trim":
        trim(sys.argv[2], sys.argv[3], float(sys.argv[4]) if len(sys.argv) > 4 else None)
    else:
        sys.exit(__doc__)
