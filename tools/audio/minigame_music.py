"""Minigierki w Siedzibie (assets/audio/minigry): struny i wiadra do grania na żywo, cztery piosenki rozbite na ścieżki
(podkład, gitara, perkusja) z nutami do trafiania oraz odgłosy rzutek, siłomierza, automatu i kosza.
python tools/audio/minigame_music.py [efekty|piosenki]      potrzebne: numpy, ffmpeg

Piosenki są nasze, liczone z niczego. Nuty (piosenki.json): dla gitary i perkusji lista [czas w sekundach, tor 0-3].
Gra ścisza ścieżkę tego, kto nie trafia, więc razem brzmią dobrze tylko wtedy, gdy ktoś naprawdę gra.
"""
import importlib.util
import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 32000
OUT = os.path.join(HERE, "../../assets/audio/minigry")
os.makedirs(OUT, exist_ok=True)

_src = open(os.path.join(HERE, "radio_music.py"), encoding="utf-8").read().split('\nm, M, d7 = ')[0]   # instrumenty z radia, bez liczenia jego kawałków
_radio = {"__file__": os.path.join(HERE, "radio_music.py"), "__name__": "radio_music"}
exec(compile(_src, "radio_music.py", "exec"), _radio)
hz, lp, hp, adsr, Band, melody = (_radio[k] for k in ("hz", "lp", "hp", "adsr", "Band", "melody"))
MAJOR, MINOR, BLUES = (_radio[k] for k in ("MAJOR", "MINOR", "BLUES"))

rng = np.random.default_rng(77)


def t(d):
    return np.arange(int(d * SR)) / SR


def save(name, x, peak=.8, q=4, soft=False):
    if soft:
        x = np.tanh(x / np.percentile(np.abs(x), 99.8) * .75)            # tylko zaokrągla szczyty, nie charczy
    x = x / max(np.max(np.abs(x)), 1e-9) * peak
    raw = (x * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", str(q), f"{OUT}/{name}.ogg"], input=raw, check=True)


# --- struny ------------------------------------------------------------------------------------------------

# Pudło gitary: [częstotliwość, dobroć, siła] - powietrze w pudle, płyta wierzchnia i wyższe, coraz gęstsze rezonanse.
BODY = [(101, 9, 2.6), (196, 14, 3.0), (232, 18, 1.6), (287, 16, 1.2), (391, 20, 1.6), (438, 20, 1.0), (560, 22, 1.2), (690, 20, .9), (842, 18, 1.0), (1010, 16, .7), (1290, 14, .8), (1640, 12, .6),
        (2150, 9, .7), (2750, 8, .6), (3600, 6, .35)]


def body(f):
    """Jak głośno pudło oddaje daną częstotliwość."""
    f = np.asarray(f, float)
    g = .62 + sum(a / np.sqrt(1 + (q * (f / f0 - f0 / np.maximum(f, 1))) ** 2) for f0, q, a in BODY)
    return g * np.clip(f / 85, 0, 1) ** 1.5 / (1 + (f / 7200) ** 3)


def string(n, d, bright=.6, mute=False):
    """Szarpnięta struna z pudłem: każdy ton składowy ma swoją głośność i sam gaśnie (wysokie szybciej), a struna drga
    w dwóch płaszczyznach minimalnie rozstrojonych, stąd żywe falowanie. Na początku stuk kostki o strunę i pudło."""
    f0 = hz(n)
    x = t(d)
    y = np.zeros(len(x))
    where = .13 + .10 * (1 - bright) + .012 * rng.uniform(-1, 1)     # im bliżej otworu, tym cieplej
    stiff = 7e-5 * (1 + max(0, 52 - n) * .06)
    for k in range(1, 60):
        f = k * f0 * np.sqrt(1 + stiff * k * k)
        if f > min(9500, SR * .45):
            break
        a = np.sin(np.pi * k * where) / k ** (1.22 - .42 * bright) * body(f)
        fade = 1.05 + f * .0011 + (f / 3600) ** 2 * 2.2 + max(0, n - 60) * .05
        if mute:
            fade += 20 + f * .010
        off = f0 * .0007 * rng.uniform(.6, 1.4)
        p = rng.uniform(0, 2 * np.pi)
        y += a * (.72 * np.sin(2 * np.pi * f * x + p) * np.exp(-x * fade) + .28 * np.sin(2 * np.pi * (f + off) * x + p) * np.exp(-x * fade * .55))
    y /= 5.5
    m = int(.045 * SR)
    pick = rng.normal(size=m) * np.exp(-t(.045)[:m] * 210)
    spec = np.fft.rfft(pick, 2 * m)
    pick = np.fft.irfft(spec * body(np.fft.rfftfreq(2 * m, 1 / SR)), 2 * m)[:m]
    y[:min(m, len(y))] += (pick * .030 * (.5 + bright) * np.linspace(1, 0, m))[:len(y)]
    k = min(len(y), int((.012 if mute else .05) * SR))
    y[:24] *= np.linspace(0, 1, 24)
    y[-k:] *= np.linspace(1, 0, k)
    return y


def box(x):
    """Pojedyncza struna w zagrywce: struna ma już pudło w sobie, zostaje tylko lekkie zaokrąglenie góry."""
    return lp(x, 9000)


def room(x, wet=.16, d=.32, dull=3800):
    """Pokój wokół instrumentu: kilka odbić od ścian i krótki, ciemny ogon."""
    r = np.random.default_rng(5)
    ir = np.zeros(int(d * SR))
    for ms, g in ((7, .7), (11, .55), (17, .5), (23, .38), (31, .3), (41, .24)):
        ir[int(ms * SR / 1000)] += g * r.choice((-1, 1))
    tail = r.normal(size=len(ir)) * np.exp(-np.arange(len(ir)) / SR * 15) * .055
    tail[:int(.012 * SR)] = 0
    ir = lp(ir + tail, dull)
    n = len(x) + len(ir)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    y[:len(x)] += x / wet
    return y * wet


CHORDS = {"C": [48, 52, 55, 60, 64], "Dm": [50, 57, 62, 65], "Em": [40, 47, 52, 55, 59, 64], "F": [41, 48, 53, 57, 60, 65], "G": [43, 47, 50, 55, 59, 67],
          "Am": [45, 52, 57, 60, 64], "E": [40, 47, 52, 56, 59, 64], "A7": [45, 52, 55, 61, 64], "B7": [47, 51, 57, 59, 66], "E7": [40, 47, 50, 56, 59, 64]}


def strum(name, d, up=False, mute=False, gap=.011):
    """Bicie: w dół od basów po wszystkich strunach, w górę lżej i tylko po cienkich."""
    notes = CHORDS[name][::-1][:4] if up else CHORDS[name]
    out = np.zeros(int((d + .12) * SR))
    for i, n in enumerate(notes):
        y = string(n, d, .62 if up else .45 + .05 * i, mute)
        a = int(i * gap * (.7 if up else 1) * SR * (1 + .2 * rng.uniform(-1, 1)))
        out[a:a + len(y)] += y * (.85 + .15 * rng.uniform(-1, 1)) * (.75 if up else 1.0)
    return out


# --- wiadra ------------------------------------------------------------------------------------------------

def bucket(f, d=.35, bend=.35, noise=.25, ring=(1, 1.59, 2.31, 2.9), decay=13.0, wood=0.0):
    """Wiadro dnem do góry: dno jak membrana, powietrze w środku i stuk łyżki (wood)."""
    x = t(d)
    y = sum(np.sin(2 * np.pi * np.cumsum(f * k * (1 + bend * np.exp(-x * 45))) / SR + i) * np.exp(-x * decay * (1 + .55 * i)) / (1 + i) for i, k in enumerate(ring))
    n = lp(hp(rng.normal(size=len(x)), 900), 6000)
    y = y + n * np.exp(-x * 85) * noise * 4
    if wood:
        y = y + wood * sum(np.sin(2 * np.pi * q * x) * np.exp(-x * k) * a for q, k, a in ((1130, 130, .8), (1910, 170, .6), (2870, 220, .5))) + wood * hp(rng.normal(size=len(x)), 2500) * np.exp(-x * 420) * 1.2
    y[-200:] *= np.linspace(1, 0, 200)
    return y


def lid(d=1.6, hats=False):
    """Pokrywka od gara: gęsty rój niewspółbrzmiących tonów, który po uderzeniu rozkwita i gaśnie od góry."""
    r = np.random.default_rng(9)
    x = t(.13 if hats else d)
    y = np.zeros(len(x))
    for i in range(46):
        f = 620 * (1.075 + .012 * r.uniform(-1, 1)) ** i * (1 + .02 * r.uniform(-1, 1))
        if f > SR * .46:
            break
        k = (38 + f * .004) if hats else (1.5 + (f / 2600) ** 1.5)
        y += np.sin(2 * np.pi * f * x + r.uniform(0, 6)) * np.exp(-x * k) * r.uniform(.4, 1) * (f / 3000) ** (.6 if f < 3000 else -.35)
    y = y * .12 + hp(rng.normal(size=len(x)), 5200) * np.exp(-x * (62 if hats else 7)) * (.42 if hats else .35)
    y *= 1 - np.exp(-x * (3000 if hats else 420)) * .8
    k = min(len(y), 500)
    y[-k:] *= np.linspace(1, 0, k)
    return y


def snare():
    """Wiadro z łańcuchem pod dnem: trzask, krótki ton i szum."""
    d = .30
    x = t(d)
    rattle = hp(lp(rng.normal(size=len(x)), 9000), 1700) * (np.exp(-x * 17) * .75 + np.exp(-x * 70) * .9)
    return bucket(196, d, .22, .35, (1, 1.62, 2.4, 3.1), 19, .5) + rattle


KIT = {"stopa": lambda: np.tanh((bucket(58, .45, 1.6, .05, (1, 2.02, 3.1), 9.5) * 1.5 + bucket(118, .45, .8, .10, (1, 1.7), 26) * .8 + lp(rng.normal(size=int(.45 * SR)), 2600) * np.exp(-t(.45) * 230) * .9) * .9),
       "werbel": snare, "tom_a": lambda: bucket(172, .42, .28, .10, (1, 1.51, 1.98, 2.6), 11, .5), "tom_b": lambda: bucket(112, .55, .32, .10, (1, 1.48, 2.05, 2.7), 8.5, .45), "blacha": lambda: lid(), "hihat": lambda: lid(hats=True)}


# --- piosenki ----------------------------------------------------------------------------------------------

LEAD_IN = 2.4      # zanim wejdzie pierwsza nuta (odliczanie pałkami)


class Song:
    def __init__(self, name, title, seed, bpm, bars, hard):
        self.name, self.title, self.bpm, self.bars, self.hard = name, title, bpm, bars, hard
        self.b = Band(seed)
        self.beat = 60 / bpm
        self.swing = 0.0
        self.n = int((LEAD_IN + bars * 4 * self.beat + 3) * SR)
        self.mix = {k: np.zeros(self.n + SR * 4) for k in ("bass", "pads", "lead", "gitara", "perkusja")}
        self.hits = {"gitara": [], "perkusja": []}

    def at(self, bar, q):
        if self.swing and abs(q % 1 - .5) < .01:
            q += self.swing
        return LEAD_IN + (bar * 4 + q) * self.beat

    def put(self, track, x, bar, q, gain=1.0):
        i = int(self.at(bar, q) * SR)
        self.mix[track][i:i + len(x)] += x * gain

    def hit(self, who, bar, q, lane):
        self.hits[who].append([round(self.at(bar, q), 3), int(lane)])

    def guitar(self, x, bar, q, lane, gain=.8):
        self.put("gitara", x, bar, q, gain)
        if lane is not None:
            self.hit("gitara", bar, q, lane)

    def drum(self, kind, bar, q, gain=1.0, lane=None):
        self.put("perkusja", KIT[kind](), bar, q, gain * .55)
        if lane is not None:
            self.hit("perkusja", bar, q, lane)

    def fill(self, bar, q=2.0, lanes=True):
        for i, k in enumerate(("tom_a", "tom_a", "tom_b", "tom_b")):
            self.drum(k, bar, q + i * .5, .9, (2 if i < 2 else 0) if lanes else None)

    def end(self, chord, note):
        bar = self.bars
        self.guitar(strum(chord, 2.4), bar, 0, 1, 1.0)
        self.drum("stopa", bar, 0, 1.0)
        self.drum("blacha", bar, 0, 1.0, 3)
        self.put("bass", self.b.bass(note, 1.8), bar, 0, .8)

    def write(self):
        clicks = self.mix["perkusja"]
        for i in range(4):
            i0 = int((LEAD_IN - (4 - i) * min(self.beat, .55)) * SR)
            x = bucket(880, .06, .1, .5, (1, 2.7), 60)
            clicks[i0:i0 + len(x)] += x * .5
        out = {"podklad": self.mix["bass"] * .7 + self.mix["pads"] * .8 + self.mix["lead"] * .85, "gitara": self.mix["gitara"], "perkusja": self.mix["perkusja"]}
        for k, x in out.items():
            x = hp(x[:self.n], 45)
            if k != "podklad":
                x = room(x, .14)[:self.n]
            x[-SR // 2:] *= np.linspace(1, 0, SR // 2)
            save(f"{self.name}_{k}", x, {"podklad": .62, "gitara": .72, "perkusja": .78}[k], 2, soft=True)
        for k in self.hits:
            self.hits[k].sort()
            seen = {}                                  # dwa uderzenia naraz na jednym torze to dla grajka jedna nuta
            self.hits[k] = [h for h in self.hits[k] if h[0] - seen.get(h[1], -9) > .09 and not seen.update({h[1]: h[0]})]
        print(self.name, "%.1f s" % (self.n / SR), {k: len(v) for k, v in self.hits.items()})
        return {"id": self.name, "title": self.title, "bpm": self.bpm, "length": round(self.n / SR, 2), "hard": self.hard, **self.hits}


def ballad():
    """Ogniskowa ballada: cztery akordy, spokojne bicie."""
    s = Song("czwarte_pietro", "Czwarte piętro bez windy", 501, 88, 16, 1)
    prog = [("C", 48, 0), ("G", 43, 3), ("Am", 45, 1), ("F", 41, 2)]
    for n in range(s.bars):
        name, root, lane = prog[n % 4]
        second = n >= 8
        s.guitar(strum(name, 1.6), n, 0, lane)
        s.guitar(strum(name, 1.0), n, 2, lane, .7)
        s.guitar(strum(name, .7, True), n, 3, (lane + 1) % 4 if second else lane, .55)
        s.guitar(strum(name, .5, True), n, 1.5, None, .4)
        if second:
            s.guitar(strum(name, .5, True), n, 3.5, None, .4)
        s.put("bass", s.b.bass(root - 12 if root > 43 else root, s.beat * 1.8), n, 0, .7)
        s.put("bass", s.b.bass(root - 12 if root > 43 else root, s.beat * .9), n, 2.5, .55)
        for x in CHORDS[name][-3:]:
            s.put("pads", s.b.pad(x, s.beat * 4), n, 0, .35)
        s.drum("stopa", n, 0, .9, 0)
        s.drum("werbel", n, 1, .6, 1)
        s.drum("stopa", n, 2, .8, 0)
        s.drum("werbel", n, 3, .6, 1)
        for e in range(8):
            s.drum("hihat", n, e / 2, .35)
        if n % 4 == 3 and second:
            s.fill(n)
        if n % 8 == 0:
            s.drum("blacha", n, 0, .5)
    for bar, q, note, d in melody(s.b.rng, MAJOR, 60, [[1.5, .5, 2], [1, 1, 2], [-1, 1, 1, 1]]):
        s.put("lead", s.b.flute(note, d * s.beat * .96), bar, q, .8)
    s.end("C", 36)
    return s.write()


def punk():
    """Trzy akordy na krzyż i dużo pretensji."""
    s = Song("winda_stoi", "Winda znowu stoi", 502, 152, 24, 2)
    prog = [("Am", 45, 0), ("F", 41, 2), ("C", 48, 1), ("G", 43, 3)]
    for n in range(s.bars):
        name, root, lane = prog[n % 4]
        chorus = n // 8 == 1 or n >= 20
        for e in range(8):
            on = e in ((0, 3, 6) if not chorus else (0, 2, 4, 6))
            s.guitar(s.b.power(root, s.beat * (.45 if not on else .7)) * (.5 if not on else .8), n, e / 2, lane if on else None)
            s.put("bass", s.b.bass(root - 12, s.beat * .45, True), n, e / 2, .5)
            s.drum("hihat", n, e / 2, .5)
        if n % 4 == 3:
            s.fill(n)
            s.drum("stopa", n, 0, 1, 0)
            s.drum("werbel", n, 1, .9, 1)
        else:
            for q in (0, 2, 2.5) if chorus else (0, 2):
                s.drum("stopa", n, q, 1, 0)
            for q in (1, 3):
                s.drum("werbel", n, q, .9, 1)
        if n % 4 == 0:
            s.drum("blacha", n, 0, .7, 3)
    for bar, q, note, d in melody(s.b.rng, MINOR, 69, [[.5, .5, .5, .5, 2], [1.5, 1.5, 1], [-1, .5, .5, 1, 1]]):
        if bar < 16:
            s.put("lead", s.b.lead(note, d * s.beat * .9), bar + 8, q, .7)
    s.end("Am", 33)
    return s.write()


def blues():
    """Dwanaście taktów o plecach: bicie i zagrywki na zmianę."""
    s = Song("blues_o_plecach", "Blues o plecach", 503, 96, 24, 3)
    s.swing = .16
    prog = [("E7", 40)] * 4 + [("A7", 45)] * 2 + [("E7", 40)] * 2 + [("B7", 47), ("A7", 45), ("E7", 40), ("B7", 47)]
    licks = [[(0, 64), (.5, 67), (1, 69), (1.5, 67), (2, 64), (3, 62)], [(0, 71), (.5, 69), (1, 67), (1.5, 64), (2.5, 62), (3, 64)], [(0, 64), (1, 67), (1.5, 69), (2, 70), (2.5, 71), (3, 74)]]
    for n in range(s.bars):
        name, root = prog[n % 12]
        for q in (0, 1, 2, 3):
            s.put("bass", s.b.bass((root if root < 45 else root - 12) + (0, 4, 7, 9)[q], s.beat * .9), n, q, .7)
            s.drum("hihat", n, q, .5)
            s.drum("hihat", n, q + .5, .35)
        s.drum("stopa", n, 0, 1, 0)
        s.drum("werbel", n, 1, .7, 1)
        s.drum("stopa", n, 2, .9, 0)
        s.drum("werbel", n, 3, .7, 1)
        if n % 2:
            s.drum("tom_a", n, 2.5, .6, 2)
        if n % 4 == 0:
            s.drum("blacha", n, 0, .5, 3)
        if n % 12 == 11:
            s.fill(n)
        if n % 2 == 0:
            for q, lane in ((0, 0), (1, 1), (2, 0), (3, 1)):
                s.guitar(strum(name, .55, q % 2 == 1), n, q, lane, .75)
                s.guitar(strum(name, .3, True, True), n, q + .5, None, .4)
        else:
            lick = licks[(n // 2) % 3]
            lo, hi = min(x[1] for x in lick), max(x[1] for x in lick)
            for q, note in lick:
                s.guitar(box(string(note + (5 if name == "A7" else 0), .9, .9)) * 1.6, n, q, round((note - lo) / (hi - lo) * 3))
        for x in CHORDS[name][-3:]:
            for q in (0, 2.5):
                s.put("pads", s.b.ep(x + 12, s.beat * 1.1), n, q, .22)
    s.end("E", 40)
    return s.write()


def disco():
    """Remiza, sobota, szafa jeszcze na schodach."""
    s = Song("szafa_gra", "Szafa gra (disco)", 504, 130, 24, 4)
    prog = [("Am", 45, 0), ("F", 41, 1), ("G", 43, 2), ("E", 40, 3)]
    arp = [0, 2, 1, 2]
    for n in range(s.bars):
        name, root, lane = prog[n % 4]
        drop = n // 8 == 1
        for q in range(4):
            s.drum("stopa", n, q, 1, 0 if q % 2 == 0 or drop else None)
            s.drum("hihat", n, q + .5, .8, 2 if q % 2 == 0 and not drop else None)
        for q in (1, 3):
            s.drum("werbel", n, q, .8, 1)
        for e in range(8):
            s.put("bass", s.b.bass((root if root < 45 else root - 12) + (12 if e % 2 else 0), s.beat * .42), n, e / 2, .7)
        if drop:
            for e in range(8):
                note = CHORDS[name][-3:][arp[e % 4]] + 12
                s.guitar(box(string(note, .5, .9)) * 1.5, n, e / 2, (lane + arp[e % 4]) % 4)
        else:
            for q in (0, 1.5, 2.5, 3.5) if n % 2 else (0, 1, 2, 3):
                s.guitar(strum(name, .5, q % 1 > 0), n, q, (lane + int(q)) % 4 if n >= 16 else lane, .8)
        for x in CHORDS[name][-3:]:
            s.put("pads", s.b.pad(x + 12, s.beat * 4), n, 0, .4)
        if n % 8 == 7:
            s.fill(n)
        if n % 4 == 0:
            s.drum("blacha", n, 0, .6, 3)
    for bar, q, note, d in melody(s.b.rng, MINOR, 69, [[.5, .5, 1, .5, .5, 1], [1.5, .5, 1, 1], [-.5, .5, .5, .5, 1, 1]]):
        for shift in ((0, 16) if bar < 8 else (0,)):
            if bar + shift < 8 or bar + shift >= 16:
                s.put("lead", s.b.lead(note, d * s.beat * .9), bar + shift, q, .75)
    s.end("Am", 33)
    return s.write()


def save_songs(songs):
    """Dopisuje piosenki do piosenki.json albo podmienia te o tym samym id; reszta (band_songs.py) zostaje, jak była."""
    path = f"{OUT}/piosenki.json"
    have = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else []
    new = {s["id"]: s for s in songs}
    have = [new.pop(s["id"], s) for s in have] + list(new.values())
    with open(path, "w", encoding="utf-8") as f:
        f.write("[\n" + ",\n".join(json.dumps(s, ensure_ascii=False, separators=(",", ":")) for s in have) + "\n]\n")


# --- odgłosy -----------------------------------------------------------------------------------------------

def env(d, *pts):
    return np.interp(t(d), [p[0] for p in pts], [p[1] for p in pts])


def tone(f, d, dec, shape="sin"):
    x = t(d)
    p = 2 * np.pi * np.cumsum(np.full(len(x), f) if np.isscalar(f) else f) / SR
    y = np.sin(p) if shape == "sin" else np.sign(np.sin(p)) * .6 if shape == "sq" else 2 / np.pi * np.arcsin(np.sin(p))
    return y * np.exp(-x * dec)


def seq(*parts, gap=0.0):
    out = []
    for p in parts:
        out += [p, np.zeros(int(gap * SR))]
    return np.concatenate(out)


def effects():
    for i, name in enumerate(("C", "Dm", "Em", "F", "G", "Am", "E")):
        save(f"akord_{i + 1}", room(strum(name, 3.2)), .8, 5)
    for i, n in enumerate((60, 62, 64, 65, 67, 69, 71, 72)):
        save(f"nuta_{i + 1}", room(string(n, 2.4, .7)), .75, 5)
    for k, f in KIT.items():
        save(k, room(f(), .2, .28), .85, 5)
    for i in range(3):                                               # nieczysto: stłumiona struna i pół tonu obok
        save(f"falsz_{i + 1}", box(string(52 + 2 * i, .35, .5, True) + .9 * string(53 + 2 * i, .35, .9, True)), .55)
    n = lp(hp(rng.normal(size=int(.2 * SR)), 300), 2600) * np.exp(-t(.2) * 60)
    save("rzutka", room(n + tone(150, .2, 38) * 1.4 + tone(430, .2, 60) * .4, .2, .2), .8)
    save("rzutka_sciana", lp(rng.normal(size=int(.25 * SR)), 900) * np.exp(-t(.25) * 40) + tone(95, .25, 24), .7)
    d = .24
    save("rzutka_lot", hp(lp(rng.normal(size=int(d * SR)), 5200), 900) * env(d, (0, 0), (.08, 1), (d, 0)), .30)
    d = .7
    clank = sum(tone(f, d, k) * a for f, k, a in ((412, 13, .5), (977, 19, .35), (1730, 26, .25), (2890, 34, .18)))      # grzybek na blasze
    hit = np.tanh((tone(62 + 85 * np.exp(-t(d) * 34), d, 8) * 1.7 + lp(rng.normal(size=int(d * SR)), 1700) * np.exp(-t(d) * 40) * 1.3) * .9)
    save("mlot", room(hit + clank, .22, .4), .9, 5)
    d = 2.6
    bell = sum(tone(f, d, k) * a for f, k, a in ((880, 1.4, 1), (1762, 2.0, .7), (2410, 2.6, .55), (3540, 3.6, .4), (4730, 6, .3), (440, 1.1, .4)))
    save("dzwon", room(bell + np.pad(bell, (int(.19 * SR), 0))[:len(bell)] * .8, .15), .75)
    d = 1.0
    save("krazek", tone(260 + 900 * t(d) ** .7, d, .6, "tri") * env(d, (0, 0), (.03, 1), (d, .3)), .35)
    d = .5
    save("krazek_spada", tone(700 * np.exp(-t(d) * 3.2) + 90, d, 1.5, "tri") * env(d, (0, .6), (d - .05, 1), (d, 0)), .30)
    # automat
    save("auto_start", seq(*[tone(f, .10, 6, "sq") for f in (392, 523, 659, 784)], tone(1047, .3, 7, "sq")), .35)
    save("auto_klocek", tone(196, .12, 22, "sq") + tone(98, .12, 16, "sq"), .40)
    save("auto_idealnie", seq(tone(988, .06, 6, "sq"), tone(1319, .22, 11, "sq")), .35)
    save("auto_koniec", seq(tone(392, .16, 4, "sq"), tone(330, .16, 4, "sq"), tone(262, .16, 4, "sq"), tone(196 - 60 * t(.5), .5, 4, "sq")), .40)
    save("auto_rekord", seq(*[tone(f, .09, 5, "sq") for f in (523, 659, 784, 1047, 784, 1047, 1319)], tone(1568, .4, 5, "sq")), .35)
    # wspólne: brawa, trąbka porażki, syrena, tyknięcie, stęknięcie stołu
    d = 2.6
    claps = np.zeros(int(d * SR))
    for _ in range(260):
        x = hp(lp(rng.normal(size=int(.03 * SR)), rng.uniform(1800, 4200)), 700) * np.exp(-t(.03) * rng.uniform(90, 190)) * rng.uniform(.2, 1)
        i = int(rng.beta(1.6, 2.6) * (len(claps) - len(x)))
        claps[i:i + len(x)] += x
    save("brawa", room(claps, .3, .4, 5000), .55)
    save("wtopa", seq(*[tone(f * (1 + .01 * np.sin(2 * np.pi * 6 * t(q))), q, 1.2, "tri") * env(q, (0, 0), (.03, 1), (q - .06, .8), (q, 0)) for f, q in ((311, .24), (294, .24), (277, .24), (262, .75))], gap=.02), .5)
    d = 1.2
    save("syrena", (tone(233, d, .1, "sq") + tone(311, d, .1, "sq")) * env(d, (0, 0), (.02, 1), (d - .08, 1), (d, 0)), .45)
    save("tyk", tone(1500, .05, 80) + tone(2900, .05, 120) * .4, .4)
    save("tyk_wysoki", tone(2100, .09, 45) + tone(4200, .09, 70) * .3, .45)
    d = .4
    creak = tone(120 + 60 * np.abs(np.sin(t(d) * 40)), d, 2, "sq") * lp(np.abs(rng.normal(size=int(d * SR))), 60)
    save("stol", lp(creak, 1400) * env(d, (0, 0), (.05, 1), (d, 0)) + bucket(130, d, .1, .3) * .3, .45)


def pitch():
    """Boisko: kopnięcie, odbicie o ziemię, siatka, gwizdek."""
    r = np.random.default_rng(2024)
    n = lambda d: r.normal(size=int(d * SR))
    d = .28
    save("kop", tone(70 + 130 * np.exp(-t(d) * 40), d, 15) * 1.5 + lp(n(d), 2400) * np.exp(-t(d) * 75) * 1.1 + tone(330, d, 45, "tri") * .3, .85)
    d = .24
    save("odbicie", tone(105 + 60 * np.exp(-t(d) * 50), d, 22) * 1.3 + tone(265, d, 34, "tri") * .45 + lp(n(d), 1300) * np.exp(-t(d) * 90) * .5, .7)
    d = .55
    save("siatka", hp(lp(n(d), 6500), 1300) * env(d, (0, 0), (.02, 1), (.09, .55), (.18, .75), (d, 0)) * (1 + .5 * np.sin(2 * np.pi * 42 * t(d))) + lp(n(d), 500) * np.exp(-t(d) * 18) * .5, .55)

    def blow(q):
        f = 2850 + 70 * np.sign(np.sin(2 * np.pi * 38 * t(q)))                      # kulka w gwizdku
        air = hp(lp(n(q), 5200), 2000) * .22
        return (tone(f, q, .1) + tone(f * 1.52, q, .1) * .25 + air) * env(q, (0, 0), (.015, 1), (q - .04, .9), (q, 0)) * (1 + .35 * np.sin(2 * np.pi * 38 * t(q)))
    save("gwizdek", room(seq(blow(.16), blow(.62), gap=.07), .18, .3), .45)


def playground():
    """Plac zabaw: kaczka, sprężyna, skrzypiąca huśtawka, tyłek na zjeżdżalni."""
    r = np.random.default_rng(77)
    n = lambda d: r.normal(size=int(d * SR))

    def quack(d, f0, f1, rasp=34):
        f = np.interp(t(d), [0, d * .2, d], [f0 * .8, f0, f1])
        saw = sum(np.sin(2 * np.pi * k * np.cumsum(f) / SR) / k ** .55 for k in range(1, 16))
        saw = saw * (1 + .7 * np.sign(np.sin(2 * np.pi * rasp * t(d))))
        y = hp(lp(saw, 2100), 800) + hp(lp(saw, 1250), 950) * 1.6 + hp(lp(n(d), 3000), 1200) * .12      # nos i dziób
        return y * env(d, (0, 0), (.012, 1), (d * .55, .85), (d, 0))
    save("kwak_1", room(quack(.17, 300, 225), .1, .15), .6)
    save("kwak_2", room(quack(.14, 345, 270), .1, .15), .6)
    save("kwak_3", room(seq(quack(.12, 310, 260), quack(.2, 290, 205), gap=.04), .1, .15), .6)
    save("kwak_dlugi", room(quack(.95, 420, 130, 21), .14, .25), .75)
    d = .5
    save("sprezyna", tone(190 + 90 * np.sin(2 * np.pi * 17 * t(d)) * np.exp(-t(d) * 5) + 60 * t(d), d, 6, "tri") + tone(760, d, 15) * .15, .45)
    for i, (a, b) in enumerate(((610, 840), (800, 560))):                                                # zawias: w przód i w tył
        d = .42
        f = np.interp(t(d), [0, d * .6, d], [a, b, b * .93])
        y = sum(np.sin(2 * np.pi * k * np.cumsum(f) / SR) / k for k in (1, 2.02, 3.1)) * (.55 + .45 * np.sin(2 * np.pi * 47 * t(d)))
        save(f"skrzyp_{i + 1}", y * env(d, (0, 0), (.07, 1), (.26, .7), (d, 0)), .16)
    d = .34
    f = np.interp(t(d), [0, d], [170, 300])
    rub = sum(np.sin(2 * np.pi * k * np.cumsum(f) / SR) / k ** .8 for k in range(1, 9)) * (.5 + .5 * np.sign(np.sin(2 * np.pi * 61 * t(d))))
    save("tylek", (lp(rub, 1900) + hp(lp(n(d), 2600), 500) * .4) * env(d, (0, 0), (.03, 1), (d - .08, .8), (d, 0)), .4)
    d = .8
    save("ziuu", tone(np.interp(t(d), [0, d * .3, d], [420, 980, 260]), d, .8, "tri") * env(d, (0, 0), (.05, 1), (d, 0)) + hp(lp(n(d), 4200), 700) * env(d, (0, 0), (.25, .5), (d, 0)) * .5, .35)
    d = .3
    save("odepchniecie", hp(lp(n(d), 2300), 300) * env(d, (0, 0), (.03, 1), (d, 0)) * .8 + tone(120, d, 20) * .5, .35)


if __name__ == "__main__":
    what = sys.argv[1:] or ["efekty", "piosenki", "boisko", "plac"]
    if "boisko" in what:
        pitch()
    if "plac" in what:
        playground()
    if "efekty" in what:
        effects()
    if "piosenki" in what:
        save_songs([f() for f in (ballad, punk, blues, disco)])
