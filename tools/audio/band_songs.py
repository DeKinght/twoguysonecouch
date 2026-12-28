"""Nowe piosenki dla zespołu z sypialni (assets/audio/minigry): podkład, gitara i perkusja z wiader na osobnych ścieżkach oraz nuty
do trafiania (piosenki.json). Pierwsze cztery robi minigame_music.py, stamtąd są też dźwięki wiader.
python tools/audio/band_songs.py [id ...]      potrzebne: patrz song_maker.py

Pięć utworów jest naszych od zera, a trzy to klasyka w domenie publicznej (Beethoven zm. 1827, Grieg zm. 1907) w naszej aranżacji.
Nowa piosenka: funkcja zwracająca BandSong i wpis w SONGS. Gra sama wczyta ją z piosenki.json.
"""
import multiprocessing
import os
import sys

import numpy as np
from scipy import signal

import minigame_music
from radio_songs import shuffle_riff, solo, squeeze, strings, warm
from song_maker import SR, Song, Track, amp, balance, chorus, eq, limit, lufs, melody, narrow, syn_bass, syn_pad, write

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/minigry")
LEAD_IN = 2.4                                    # tyle samo liczy band_game.gd (kreski na gryfie)
LOUD = {"podklad": -15.0, "gitara": -15.5, "perkusja": -18.5}
BUCKET = {"K": ("stopa", 0), "S": ("werbel", 1), "T": ("tom_a", 2), "t": ("tom_b", 2), "C": ("blacha", 3), "h": ("hihat", None)}


class Buckets(Track):
    """Wiadra: te same dźwięki, które słychać przy waleniu w nie na żywo, po kilka odmian każdego."""

    def _play(self, seed, detune=0.0):
        r = np.random.default_rng(seed)
        minigame_music.rng = np.random.default_rng(seed)
        kit = {k: [signal.resample_poly(minigame_music.KIT[name](), 441, 320) for _ in range(4)] for k, (name, _) in BUCKET.items()}
        out = np.zeros(self.song.samples)
        for at, _, k, v, *_ in sorted(self.notes, key=lambda n: n[0]):
            x = kit[k][r.integers(4)] * v * r.uniform(.93, 1.05)
            i = max(int((self.song.time(at) + r.normal() * .003) * SR), 0)
            x = x[:len(out) - i]
            out[i:i + len(x)] += x
        for i in range(4):                       # odliczanie pałkami
            x = signal.resample_poly(minigame_music.bucket(880, .06, .1, .5, (1, 2.7), 60), 441, 320) * .5
            j = int((LEAD_IN - (4 - i) * min(60 / self.song.bpm, .55)) * SR)
            out[j:j + len(x)] += x
        return np.repeat(out[:, None], 2, axis=1)


class BandSong(Song):
    def __init__(self, name, title, bpm, bars, hard, **kw):
        super().__init__(name, title, bpm, bars, lead_in=LEAD_IN, **kw)
        self.hard = hard
        self.hits = {"gitara": [], "perkusja": []}
        self.buckets = Buckets(self, "wiadra", None, rev=.1, group="perkusja")

    def hit(self, who, beat, lane):
        self.hits[who].append([round(self.time(beat), 3), int(lane)])

    def guitar(self, name, prog, **kw):
        return self.track(name, prog, group="gitara", **kw)

    def drums(self, bar, bars, step=.5, **rows):
        """Wielka litera rzędu = bęben (BUCKET, hihat = h); x i X to nuty do trafienia, o gra samo."""
        for k, row in rows.items():
            for i in range(int(round(bars * self.bar / step))):
                c = row[i % len(row)]
                if c == ".":
                    continue
                at = bar * self.bar + i * step
                self.buckets.add(at, .2, k, {"X": 1.0, "x": .8, "o": .42 if k != "h" else .5}[c] * (.55 if k == "h" else .75 if k == "C" else 1))
                if c in "xX" and BUCKET[k][1] is not None:
                    self.hit("perkusja", at, BUCKET[k][1])

    def fill(self, bar, at=2.0):
        """Zjazd po wiadrach w dół; w szybkich piosenkach do trafienia tylko co druga."""
        for i, k in enumerate("STTtt"[-int((self.bar - at) * 2):]):
            self.buckets.add(bar * self.bar + at + i * .5, .2, k, .85)
            if (at + i * .5) % 1 == 0 or self.bpm < 125:
                self.hit("perkusja", bar * self.bar + at + i * .5, BUCKET[k][1])

    def follow(self, notes, gap=.4):
        """Nuty zagrywki do trafiania: tor to wysokość w obrębie frazy, a szybsze niż gap [s] gitara dopowiada sama."""
        last = -9.0
        for n in notes:
            near = [m[2] for m in notes if abs(m[0] - n[0]) <= self.bar * 1.5]
            lo, hi = min(near), max(near)
            t = self.time(n[0])
            if t - last >= gap - .01:
                self.hit("gitara", n[0], round((n[2] - lo) / max(hi - lo, 1) * 3))
                last = t

    def lanes(self, table, chords, spread=True):
        """Tor akordu; dalsze uderzenia w tym samym akordzie wędrują po sąsiednich torach."""
        def put(at, *_):
            for c0, d, ch in chords:
                if c0 <= at < c0 + d:
                    k = int((at - c0) * 2)
                    self.hit("gitara", at, (table.index(ch.name) % 4 + ((0, 0, 1, 1, 0, 0, 1, 2)[k % 8] if spread else 0)) % 4)
                    return
        return put

    def finale(self, chord, bar, prog=25, amp_=None):
        """Ostatni akord całego zespołu."""
        c = self.chords(chord, bar)
        g = self.guitar("koniec", prog, level=0, rev=.25, fx=(amp_,) if amp_ else ())
        g.strum([(c[0][0], 4, c[0][2])], "D.......", .95)
        self.track("bas koniec", 33, level=-4, rev=.05).bass([(c[0][0], 4, c[0][2])], "R-------", 28)
        self.hit("gitara", bar * self.bar, 1)
        self.drums(bar, 1, self.bar, K="X", C="X")

    def write(self):
        for g in ("podklad", "gitara", "perkusja"):
            x = self.stems(g)
            if g == "podklad":
                x = narrow(balance(x))
            else:
                x = eq(x.mean(axis=1, keepdims=True), ("hp", 45))
            if g == "perkusja":                  # zaokrągla same szczyty, żeby wiadra niosły się jak na żywo
                x = np.tanh(x / np.percentile(np.abs(x), 99.8) * .9)
            x = limit(x * 10 ** ((LOUD[g] - lufs(x)) / 20), .8)
            x[-SR // 2:] *= np.linspace(1, 0, SR // 2)[:, None]
            write(f"{OUT}/{self.name}_{g}.ogg", x, 3)
        for k, row in self.hits.items():
            row.sort()
            seen = {}                            # dwa uderzenia prawie naraz na jednym torze to dla grajka jedna nuta
            self.hits[k] = [h for h in row if h[0] - seen.get(h[1], -9) > .14 and not seen.update({h[1]: h[0]})]
        return {"id": self.name, "title": self.title, "bpm": self.bpm, "length": round(self.length, 2), "hard": self.hard, **self.hits}


# --- nasze ---------------------------------------------------------------------------------------------------

def ognisko():
    """Trzy czwarte, palcowanie i harmonijka: na pierwszy raz."""
    s = BandSong("ognisko", "Ostatnie ognisko", 100, 33, 1, key="G", bar=3, room=1.8)
    a = s.chords("G Em C D G Em Am D C D G Em C D G G")
    b = s.chords("C G D Em C G D G", 16, 2)
    names = ["G", "D", "C", "Em", "Am"]
    easy, more = s.lanes(names, a, False), s.lanes(names, a + b)
    g = s.guitar("gitara", 25, level=0, rev=.16)
    g.pick(a, "b . 3 2 1 2", .75, chart=lambda at, k: easy(at) if at % 3 == 0 or (at >= 24 and at % 3 == 2) else None)
    g.strum(b, "D.D.DU", .72, chart=lambda at: more(at) if at % 1 == 0 else None)
    s.drums(0, 8, K="x.....", h="..o.o.")
    s.drums(8, 8, K="x.....", S="....x.", h="..o.o.")
    s.drums(16, 16, K="x.....", S="..x.x.", h="oooooo")
    for at in (8, 16, 24):
        s.drums(at, 1, 3, C="x")
    s.fill(15, 1.5)
    s.fill(23, 1.5)
    low = s.track("bas", 32, level=-5, rev=.05, fx=(squeeze,))
    for i, c in enumerate(a + b):
        low.bass([c], "R---5-" if i % 2 else "R-----", 31)
    top = s.track("harmonijka", 22, level=0, rev=.3, vib=.12, swell=True, fx=(warm,))
    top.tune("""b4:1 d5 g5 | g5:2 e5:1 | e5:1 g5 a5 | f#5:3 | b4:1 d5 g5 | b5:2 g5:1 | a5:1 g5 e5 | d5:3 |
                e5:1 e5 g5 | f#5:2 a5:1 | b5:2 g5:1 | e5:3 | g5:1 e5 c5 | d5:1 e5 f#5 | g5:3 | r:3 |""", 0, .75)
    second = """c6:2 b5:1 | b5:1 a5 g5 | a5:2 f#5:1 | g5:3 | e5:1 g5 c6 | b5:2 d5:1 | a5:1 g5 f#5 | g5:3 |"""
    vio = s.track("skrzypce", 40, level=-1, rev=.35, vib=.14, swell=True, fx=(strings,))
    vio.tune(second, 16, .8)
    again = top.tune(second, 24, .85)
    vio.harmony(again, -2, .7)
    s.track("akordeon", 21, level=-11, rev=.25).comp(b, "x-----", 62, .5, n=3)
    s.finale("G", 32)
    return s


def lodowko():
    """Miłość do sprzętu AGD, refren na całe gardło."""
    s = BandSong("lodowko", "Lodówko, wróć do mnie", 116, 27, 2, key="D", room=2.0)
    a, b = s.chords("D A Bm G D A G A"), s.chords("G A D Bm G A D D", 8, 2)
    br = s.chords("Bm G", 24)
    s.harmony = [c for c in s.harmony if c not in br] + br
    names = ["D", "A", "Bm", "G"]
    put = s.lanes(names, a + b + br)
    g = s.guitar("gitara", 25, level=0, rev=.16)
    g.pick(a, "b 3 2 1 2 3 2 3", .72, chart=lambda at, k: put(at) if at % 1 == 0 and at % 4 < 3 else None)
    g.strum(b + br, "D.DU.UDU", .78, chart=lambda at: put(at) if at % 4 in (0, 1, 2.5, 3) else None)
    s.drums(0, 4, K="x.......", h="o.o.o.o.")
    s.drums(4, 4, K="x...x...", S="..x...x.", h="oooooooo")
    s.drums(8, 18, K="x...xx..", S="..x...x.", h="oooooooo")
    for at in (8, 16, 24):
        s.drums(at, 1, 4, C="x")
    for at in (7, 15, 23):
        s.fill(at)
    low = s.track("bas", 33, level=-4.5, rev=.03, fx=(squeeze,))
    low.bass(a, "R-----5-", 28)
    low.bass(b + br, "R-RRR-R5", 28)
    vio = s.track("skrzypce", 40, level=0, rev=.32, dly=.12, vib=.15, swell=True, fx=(strings,))
    vio.tune("""f#5:1.5 e5:.5 d5:1 a4 | c#5:1 e5 a5:2 | b5:1.5 a5:.5 f#5:1 d5 | g5:1 f#5:.5 g5 d5:2 |
                f#5:1 a5 d6:1.5 a5:.5 | c#6:1 b5 a5 e5 | g5:1 b5 a5 g5 | a5:3 r:1 |""", 0, .74)
    refrain = """b5:1 b5:.5 a5 b5:1 d6 | c#6:1.5 b5:.5 a5:2 | a5:1 a5:.5 g5 f#5:1 a5 | b5:3 a5:1 |
                 b5:1 b5:.5 a5 b5:1 d6 | e6:1.5 d6:.5 c#6:1 a5 | d6:3 r:1 | %s |"""
    vio.tune(refrain % "r:4", 8, .82)
    two = vio.tune(refrain % "r:2 f#5:1 a5", 16, .86)
    s.track("drugie skrzypce", 40, level=-6, pan=.4, rev=.35, vib=.12, swell=True, fx=(strings,)).harmony(two, -2, .7)
    s.track("tło", syn_pad, level=-11, rev=.35).comp(a[4:] + b + br, "x-------", 62, n=3)
    s.track("smyczki", 49, level=-9, rev=.35, swell=True, fx=(strings,)).comp(b + br, "x-------", 69, .65, n=3)
    s.track("pianino", 0, level=-7, pan=-.3, rev=.25).comp(b + br, "x.x.x.x.", 66, .6, n=3)
    vio.tune("b5:1 f#5 d5 f#5 | g5:1 b5 d6 b5 |", 24, .8)
    s.finale("D", 26)
    return s


def rampa():
    """Reggae: gitara gra wyłącznie wtedy, kiedy nikt się tego nie spodziewa."""
    s = BandSong("rampa", "Kanapa na rampie (reggae)", 78, 19, 2, key="C", swing16=.55, room=1.6, echo_step=.75)
    a, b, c = s.chords("C G Am F C G Am G"), s.chords("F G C Am F G C C", 8), s.chords("F G", 16)
    put = s.lanes(["C", "G", "Am", "F"], a + b + c)
    g = s.guitar("gitara", 27, level=0, rev=.18, dly=.12, fx=(lambda x: eq(x, ("hp", 220), ("peak", 1800, 2, 1)),))
    for at, d, ch in a + b + c:
        for q in (.5, 1.5, 2.5, 3.5):
            for j, p in enumerate(ch.frets()[-4:]):
                g.add(at + q, .22, p, .8, j * .006)
            put(at + q)
    s.drums(0, 1, K="....x...", h=".o.o.o.o")
    s.drums(1, 7, K="....x...", S="..x...x.", h=".o.o.o.o")
    s.drums(8, 10, K="x.x.x.x.", S="..x...x.", h=".o.o.o.o")
    s.drums(4, 1, 4, C="x")
    s.drums(8, 1, 4, C="x")
    s.drums(16, 1, 4, C="x")
    s.fill(7)
    s.fill(15)
    low = s.track("bas", 33, level=-1.5, rev=.02, fx=(squeeze, lambda x: eq(x, ("lp", 1800), ("low", 110, 3))))
    low.bass(a, "R.R.5.R.8.5...3.", 28, .85, .25)
    low.bass(b + c, "R...R.5.8...5.3.", 28, .85, .25)
    s.track("organy", 16, level=-8, pan=-.3, rev=.15, fx=(chorus,)).comp(a + b + c, "..xx..xx..xx..xx", 64, .55, .25, 3)
    top = s.track("melodyka", 22, level=0, rev=.25, dly=.3, vib=.08, fx=(warm,))
    top.tune("""e5:.5 e5 g5 e5 c5:1 r | d5:.5 d5 g5 d5 b4:1 r | c5:.5 c5 e5 a5 g5 e5:1.5 | f5:.5 e5 c5:1 a4 r |
                e5:.5 e5 g5 a5 g5:1 e5 | d5:.5 e5 d5 b4 g4:2 | a4:.5 c5 e5:1 a5 g5:.5 e5 | d5:3 r:1 |""", 0, .8)
    hook = top.tune("""a5:1 a5:.5 g5 f5:1 c5 | b5:1 b5:.5 a5 g5:1 d5 | c6:1.5 b5:.5 g5:1 e5 | a5:3 r:1 |
                       a5:1 a5:.5 g5 f5:1 a5 | g5:1 b5 d6 b5 | c6:3 r:1 | r:4 | a5:1 a5:.5 g5 f5:1 a5 | g5:1 b5 d6 b5 |""", 8, .85)
    s.track("puzon", 57, level=-5, pan=.3, rev=.22, vib=.06, swell=True).harmony(hook, -7, .75)
    s.track("trąbka", 56, level=-7, pan=.15, rev=.22, vib=.06, swell=True).harmony(hook, -2, .7)
    s.finale("C", 18, 27)
    return s


def wesele():
    """Akordeon, cztery na podłogę i szwagier na parkiecie."""
    s = BandSong("wesele", "Wesele u szwagra", 134, 33, 3, key="Am", room=1.3)
    va, vb = "Am Dm E7 Am Am Dm E7 Am", "Dm G C F Dm E7 Am Am"
    a, b, c, d = s.chords(va), s.chords(vb, 8), s.chords(va, 16), s.chords(vb, 24)
    put = s.lanes(["Am", "Dm", "E7", "G", "C", "F"], a + b + d)
    g = s.guitar("gitara", 25, level=0, rev=.12)
    g.strum(a, "=.D.=.DU", .8, chart=lambda at: put(at))
    g.strum(b + d, "D.DU=UDU", .8, chart=lambda at: put(at) if at % 4 in (0, 1, 2.5, 3) else None)
    air = """e5:.5 a5 c6 a5 b5 a5 e5:1 | f5:.5 a5 d6 a5 c6 b5 a5:1 | g#5:.5 b5 e6 b5 d6 c6 b5:1 | c6:.5 b5 a5 g#5 a5:2 |
             e5:.5 a5 c6 a5 b5 a5 e5:1 | d5:.5 f5 a5 f5 g5 f5 d5:1 | e5:.5 g#5 b5 d6 c6 b5 g#5:1 | a5:3 r:1 |"""
    box = s.track("akordeon", 21, level=0, rev=.2, vib=.05, fx=(lambda x: eq(x, ("hp", 200), ("peak", 3000, -2, 1)),))
    box.tune(air, 0, .82)
    s.follow(g.tune(air, 16, .95), .42)
    box.comp(c, ".x.x.x.x", 66, .5, n=3)
    sung = """a5:1.5 a5:.5 d6:1 a5 | b5:1.5 a5:.5 g5:1 d5 | g5:1.5 g5:.5 c6:1 g5 | a5:3 g5:1 |
              f5:1.5 f5:.5 a5:1 f5 | e5:1 g#5 b5 d6 | c6:1.5 b5:.5 a5:2 | %s |"""
    one = box.tune(sung % "a5:1 r:3", 8, .88)
    two = box.tune(sung % "e5:.5 g#5 b5 d6 c6 b5 a5:1", 24, .9)
    s.track("trąbka", 56, level=-6, pan=.3, rev=.22, vib=.06, swell=True).harmony(one + two, -2, .75)
    s.track("klawisze", 81, level=-13, pan=-.3, rev=.2, fx=(chorus,)).comp(b + d, "x-------", 66, .5, n=3)
    s.track("bas", syn_bass, level=-3).bass(a + b + c + d, "R.5.R.5a", 33)
    for at in (0, 8, 16, 24):
        s.drums(at, 7, K="x.x.x.x.", h=".o.o.o.o", S="..x...x." if at else "......x.")
        s.drums(at + 7, .5, K="x.x.", h=".o.o", S="..x.")
        s.fill(at + 7)
        s.drums(at, 1, 4, C="x")
    s.drums(28, 1, 4, C="x")
    s.finale("Am", 32)
    return s


def schody():
    """Dwanaście taktów na czwarte piętro."""
    s = BandSong("schody", "Rock'n'roll na schodach", 164, 37, 3, key="A", swing=.6, room=1.1)
    form = "A7 A7 A7 A7 D7 D7 A7 A7 E7 D7 A7 "
    a, b, c = s.chords(form + "E7"), s.chords(form + "E7", 12), s.chords(form + "A7", 24)
    put = s.lanes(["A7", "D7", "E7"], a + b + c)
    crunch = lambda x: amp(x, 7, 1)
    g = s.guitar("gitara", 27, level=0, rev=.1, fx=(crunch,))
    shuffle_riff(g, a + c)
    for at, d, _ in a + c:
        for q in (0, 1, 2, 3) if at >= 96 else (0, 1, 2):
            put(at + q)
    s.follow(g.tune("""c#5:.5 e5 a5:1 g5:.5 e5 c#5:1 | a5:.5 a5 g5 a5 c#6:1 a5 | e5:.5 g5 a5 e5 g5 a5 e5 c#5 | a4:.5 c#5 e5 g5 a5:2^ |
                       f#5:.5 a5 d6:1 c6:.5 a5 f#5:1 | d5:.5 f#5 a5 c6 a5:1 f#5 | c#6:.5 a5 e5 c#6 a5 e5 c#6 a5 | g5:.5 e5 c#5 e5 a4:2 |
                       g#5:.5 b5 e6:1 d6:.5 b5 g#5:1 | f#5:.5 a5 d6 c6 a5:1 f#5 | e5:.5 g5 a5 g5 e5 c#5 a4:1 | b4:.5 d5 e5 g#5 b5:2 |""", 12, .9), .35)
    head = """r:.5 a4 c#5 e5 f#5:1 e5 | r:.5 a4 c#5 e5 g5:1 e5 | r:.5 a4 c#5 e5 f#5:1 e5 | a5:1.5^ g5:.5 e5:2 |
              r:.5 d5 f#5 a5 b5:1 a5 | r:.5 d5 f#5 a5 c6:1 a5 | r:.5 a4 c#5 e5 f#5:1 e5 | c#5:1 e5 a4:2 |
              b4:.5 e5 g#5 b5 b5:1 g#5 | a5:.5 f#5 d5 f#5 a5:1 f#5 | e5:.5 c#5 a4 c#5 e5:1 c#5 | %s |"""
    sax = s.track("saksofon", 66, level=0, rev=.18, vib=.08, fx=(warm, squeeze))
    sax.tune(head % "b4:1 d5 e5:2", 0, .85)
    last = sax.tune(head % "a4:1 c#5 e5:.5 g5 a5:1", 24, .9)
    s.track("drugi saksofon", 67, level=-6, pan=.35, rev=.18, fx=(squeeze,)).harmony(last, -7, .8)
    s.track("pianino", 1, level=-6, pan=-.35, rev=.12).comp(a + b + c, "x.xx.xx.", 69, .75, n=4)
    s.track("bas", 32, level=-3, rev=.03, fx=(squeeze,)).bass(a + b + c, "R-3-5-6-", 28)
    for at in (0, 12, 24):
        s.drums(at, 11, K="x...x...", S="..x...x.", h="o.ooo.oo")
        s.drums(at + 11, .5, K="x...", S="..x.", h="o.oo")
        s.fill(at + 11)
        s.drums(at, 1, 4, C="x")
    s.finale("A", 36, 27, crunch)
    return s


# --- klasyka (domena publiczna) ------------------------------------------------------------------------------

def oda():
    """Beethoven, IX symfonia: melodię prowadzi gitara, potem dołącza cała remiza."""
    s = BandSong("oda", "Oda do radości (na wiadra)", 112, 25, 2, key="D", room=2.0)
    a = s.chords("D D:2 A7:2 D D:2 A:2 D D:2 A7:2 D A7:2 D:2")
    mid = "A:2 D:2 A:2 D:2 A:2 F#m:2 G:1 E7:1 A:2 D D:2 A7:2 D A7:2 D:2"
    b, c = s.chords(mid, 8), s.chords(mid, 16)
    first = """f#4:1 f#4 g4 a4 | a4:1 g4 f#4 e4 | d4:1 d4 e4 f#4 | f#4:1.5 e4:.5 e4:2 | f#4:1 f#4 g4 a4 | a4:1 g4 f#4 e4 | d4:1 d4 e4 f#4 | e4:1.5 d4:.5 d4:2 |"""
    second = """e4:1 e4 f#4 d4 | e4:1 f#4:.5 g4 f#4:1 d4 | e4:1 f#4:.5 g4 f#4:1 e4 | d4:1 e4 a4:2 |
                f#4:1 f#4 g4 a4 | a4:1 g4 f#4 e4 | d4:1 d4 e4 f#4 | e4:1.5 d4:.5 d4:2 |"""
    g = s.guitar("gitara", 25, level=0, rev=.16)
    play = g.tune(first, 0, .85, 12) + g.tune(second, 8, .85, 12)
    e = s.guitar("gitara z prądem", 27, level=1, rev=.12, fx=(lambda x: amp(x, 14),))
    play += e.tune(second, 16, .9, 12)
    e.tune(second, 16, .85, 0, False)
    lane = {74: 0, 76: 1, 78: 2, 79: 3, 81: 3}
    for at, d, p, _ in play:
        if (d, p) != (.5, 79):                   # ósemki w środku taktu gitara dopowiada sama
            s.hit("gitara", at, lane[p])
    low = s.track("bas", 33, level=-5, rev=.04, fx=(squeeze,))
    low.bass(a, "R---5---", 28)
    low.bass(b, "R-R-", 28)
    low.bass(c, "RRRR", 28)
    vio = s.track("smyczki", 48, level=-3, rev=.35, swell=True, fx=(strings,))
    vio.comp(a[6:] + b + c, "x---", 66, .6, n=3)
    s.track("wiolonczele", 42, level=-6, pan=.3, rev=.3, vib=.06, swell=True).tune("a3:2 d4 | c#4:2 d4 | a3:2 c#4 | b3:1 d4 c#4:2 | d4:4 | f#4:2 g4 | f#4:4 | e4:2 d4 |", 8, .7, 0, False)
    s.track("trąbki", 61, level=-4, rev=.3).tune(second, 16, .8, 12, False)
    s.track("chór", 52, level=-7, rev=.4, swell=True).comp(c, "x---", 69, .8, n=3)
    s.drums(0, 4, K="x...x...")
    s.drums(4, 4, K="x...x...", S="..x...x.", h="o.o.o.o.")
    s.drums(8, 8, K="x...xx..", S="..x...x.", h="oooooooo")
    s.drums(16, 8, K="x.x.x.x.", S="..x...x.", h="oooooooo")
    for at in (4, 8, 12, 16, 20):
        s.drums(at, 1, 4, C="x")
    for at in (7, 15, 23):
        s.fill(at)
    s.finale("D", 24, 27, lambda x: amp(x, 14))
    return s


def dla_elizy():
    """Beethoven, bagatela a-moll: zaczyna się grzecznie, kończy się wzmacniaczem."""
    s = BandSong("dla_elizy", "Dla Elizy, z wniesieniem", 132, 45, 3, key="Am", bar=3, room=1.8)
    turn = "e5:.5 d#5 e5 b4 d5 c5 | a4:1 r:.5 c4 e4 a4 | b4:1 r:.5 e4 g#4 b4 |"
    theme = turn + " c5:1 r:.5 e4 e5 d#5 | " + turn.replace("e4 g#4 b4 |", "e4 c5 b4 |")
    middle = "e5:1.5 g4:.5 f5 e5 | d5:1.5 f4:.5 e5 d5 | c5:1.5 e4:.5 d5 c5 | b4:1 r:.5 e4 e5 r | r:.5 e5 e6 r r d#5 | e5:.5 r r d#5 e5 d#5 | "
    whole = "r:2 e5:.5 d#5 | " + theme + " a4:2 e5:.5 d#5 | " + theme + " a4:1 r:.5 b4 c5 d5 | " + middle + theme + " a4:1 r:.5 b4 c5 d5 | " + middle + theme
    ch, md = "Am Am E7 Am Am Am E7 Am ", "C G Am E7 E7 E7 "
    c = s.chords("Am " + ch + ch + md + ch + md + ch)
    clean, loud = c[:9], c[9:44]
    soft = s.guitar("gitara klasyczna", 24, level=0, rev=.25)
    hot = s.guitar("gitara z prądem", 29, level=0, rev=.16, vib=.1, fx=(solo,))
    notes = melody(whole, 3.0)
    for at, d, p, art in notes:
        (soft if at < 26 else hot).add(at, d * (2 if at < 26 else 1.1), p, .8 if at % 3 else .92)
    s.follow(notes, .43)
    s.track("gitara basem", 24, level=-4, rev=.25).arp([(at, 3, k) for at, _, k in clean if at], "0.2.4.", 52, .6, .5)
    wall = s.track("gitary", 27, level=-5, rev=.06, double=True, fx=(lambda x: amp(x, 18, 1),))
    wall.comp(loud, "x-xx-x", 50, .8, .5, 2, True)
    low = s.track("bas", 34, level=-3, rev=.02, fx=(squeeze,))
    low.bass(clean[5:], "R-----", 28)
    low.bass(loud, "R-RR5R", 28)
    s.track("smyczki", 48, level=-6, rev=.35, swell=True, fx=(strings,)).comp(loud, "x-----", 69, .7, n=3)
    s.track("klawesyn", 6, level=-9, pan=.3, rev=.2).arp(loud, "0.2.4.2.1.3.", 69, .7, .25)
    s.drums(0, 1, h="..o.o.")
    s.drums(1, 8, K="x.....", h="o.o.o.")
    s.drums(9, 35, K="x..x..", S="....x.", h="oooooo")
    for at in (9, 17, 23, 31, 37):
        s.drums(at, 1, 3, C="x")
    for at in (8, 16, 22, 30, 36):
        s.fill(at, 1.5)
    s.finale("Am", 44, 27, lambda x: amp(x, 16))
    return s


def krol_gor():
    """Grieg, Peer Gynt: z każdym powtórzeniem bliżej, głośniej i więcej nut."""
    s = BandSong("krol_gor", "W grocie Króla Gór", 138, 35, 4, key="Am", room=1.5)
    low_ = """a2:.5 b2 c3 d3 e3 c3 e3:1 | d#3:.5 b2 d#3:1 d3:.5 bb2 d3:1 | a2:.5 b2 c3 d3 e3 c3 e3 a3 | g3:.5 e3 c3 e3 g3:2 |"""
    high = """e3:.5 f#3 g#3 a3 b3 g#3 b3:1 | c4:.5 g#3 c4:1 b3:.5 g#3 b3:1 | e3:.5 f#3 g#3 a3 b3 g#3 b3:1 | c4:.5 g#3 c4:1 b3:2 |"""
    A, B = "Am B:2 Bb:2 Am C ", "E C:2 E:2 E C:2 E:2 "
    c = s.chords(A * 2 + B * 2 + A * 2 + B + B + "Am Am")
    sneak = s.guitar("na palcach", 28, level=0, rev=.2)
    loud = s.guitar("z prądem", 27, level=0, rev=.1, fx=(lambda x: amp(x, 16, 1),))
    bow = s.track("pizzicato", 45, level=-3, rev=.3)
    full = s.track("smyczki", 48, level=-2, rev=.3, fx=(strings,))
    horn = s.track("rogi", 61, level=-3, rev=.3)
    fag = s.track("fagot", 70, level=-3, pan=-.2, rev=.25)
    for i, (text, gap) in enumerate(((low_, .8), (low_, .43), (high, .43), (high, .43), (low_, .43), (low_, .3), (high, .3), (high, .21))):
        bar = i * 4
        n = (sneak if i < 4 else loud).tune(text, bar, .72 + .03 * i, 12, False)
        if i >= 4:
            loud.tune(text, bar, .8, 0, False)
        s.follow(n, gap)
        (fag if i < 2 else bow).tune(text, bar, .6 + .03 * i, 12, False)
        if i in (2, 3):
            fag.tune(text, bar, .7, 0, False)
        if i >= 4:
            full.tune(text, bar, .8, 24, False)
            full.tune(text, bar, .7, 36, False)
        if i >= 6:
            horn.tune(text, bar, .85, 12, False)
    bass = s.track("bas", 34, level=-3.5, rev=.04, fx=(squeeze,))
    quiet, noisy = [k for k in c if k[0] < 64], [k for k in c if 64 <= k[0] < 128]
    bass.bass(quiet, "R.5.", 28)
    bass.bass(noisy, "RRRR", 28)
    wall = s.track("gitary", 27, level=-6, rev=.05, double=True, fx=(lambda x: amp(x, 20, 1),))
    wall.comp(noisy, "xxxx", 50, .8, .5, 2, True)
    s.drums(0, 4, K="x.......")
    s.drums(4, 4, K="x...x...", h="..o...o.")
    s.drums(8, 8, K="x...x...", S="..x...x.", h="oooooooo")
    s.drums(16, 8, K="x.x.x.x.", S="..x...x.", h="oooooooo")
    s.drums(24, 7, K="x.xxx.x.", S="..x...x.", h="oooooooo")
    s.drums(31, .5, K="x.x.", S="..x.")
    for at in (8, 16, 20, 24, 28):
        s.drums(at, 1, 4, C="x")
    for at in (7, 15, 23, 31):
        s.fill(at)
    # koda: trzy ciosy i cisza
    for q in (0, 1.5, 3, 4, 5.5):
        at = 128 + q
        for tr, base in ((loud, 45), (wall, 45), (horn, 57), (full, 69), (bass, 33)):
            for p in (0, 7, 12) if tr is not bass else (0,):
                tr.add(at, .4, base + p, .95)
        s.hit("gitara", at, int(q) % 4)
        s.buckets.add(at, .2, "K", 1.0)
        s.buckets.add(at, .2, "C", .7)
        s.hit("perkusja", at, 0)
        s.hit("perkusja", at, 3)
    s.finale("Am", 34, 27, lambda x: amp(x, 18))
    return s


SONGS = {f.__name__: f for f in (ognisko, lodowko, oda, rampa, wesele, schody, dla_elizy, krol_gor)}


def make(name):
    s = SONGS[name]()
    bad = s.lint()
    row = s.write()
    print("%s  „%s”  %.1f s, nuty: gitara %d, wiadra %d%s" % (name, s.title, s.length, len(row["gitara"]), len(row["perkusja"]), "".join("\n    ! " + b for b in bad)), flush=True)
    return row


if __name__ == "__main__":
    with multiprocessing.Pool(min(4, os.cpu_count() or 1)) as pool:
        minigame_music.save_songs(pool.map(make, sys.argv[1:] or SONGS, 1))
