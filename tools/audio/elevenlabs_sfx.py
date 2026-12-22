"""Generuje efekt dźwiękowy przez API ElevenLabs (Sound Effects) i zapisuje WAV.

Klucz API: zmienna środowiskowa ELEVENLABS_API_KEY (nie wpisuj go do repo).

Użycie:
    python tools/audio/elevenlabs_sfx.py WYJSCIE.wav SEKUNDY "prompt po angielsku" [prompt_influence] [loop]

Zapisuje 16-bit 44,1 kHz (format pcm_44100 z API opakowany w nagłówek WAV; mono albo stereo).
"""
import json
import os
import sys
import urllib.error
import urllib.request
import wave

API = "https://api.elevenlabs.io/v1/sound-generation?output_format=pcm_44100"


def generate(out_path: str, seconds: float, prompt: str, influence: float = 0.5, loop: bool = False) -> None:
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    if not key:
        sys.exit("Brak zmiennej ELEVENLABS_API_KEY")
    body = json.dumps({
        "text": prompt,
        "duration_seconds": seconds,
        "prompt_influence": influence,
        **({"loop": True, "model_id": "eleven_text_to_sound_v2"} if loop else {}),
    }).encode("utf-8")
    req = urllib.request.Request(API, data=body, method="POST", headers={
        "xi-api-key": key,
        "Content-Type": "application/json",
        "Accept": "audio/*",
    })
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            pcm = resp.read()
    except urllib.error.HTTPError as e:
        sys.exit("HTTP %d: %s" % (e.code, e.read().decode("utf-8", "replace")[:500]))
    # API oddaje surowe PCM bez informacji o kanałach - zwykle stereo. Rozpoznajemy po długości.
    mono_s = len(pcm) / 2 / 44100
    channels = 2 if abs(mono_s / 2 - seconds) < abs(mono_s - seconds) else 1
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with wave.open(out_path, "wb") as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(44100)
        w.writeframes(pcm)
    print("%s: %.2f s, %d kan." % (out_path, mono_s / channels, channels))


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    generate(sys.argv[1], float(sys.argv[2]), sys.argv[3],
             float(sys.argv[4]) if len(sys.argv) > 4 else 0.5, "loop" in sys.argv[5:])
