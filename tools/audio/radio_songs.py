"""Nowe kawałki do radia w busie (assets/audio/radio): po trzy na każdą z czterech stacji, skomponowane od zera do tej gry.
python tools/audio/radio_songs.py [nazwa ...]      potrzebne: patrz song_maker.py

Melodie, harmonie i aranżacje są zapisane niżej nutami, więc nie ma tu żadnego cudzego utworu ani nagrania.
Nowy kawałek: funkcja zwracająca Song, wpis w SONGS i nazwa pliku w VanRadio.STATIONS. Pierwsze dwa na stacji robi radio_music.py.
"""
import multiprocessing
import os
import sys

import numpy as np

from song_maker import (SR, Drums, Song, amp, chorus, compress, eq, gated, lufs, master, melody, syn_bass, syn_lead, syn_pad, syn_pluck, tremolo, write)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/radio")
LOUD = -11.0             # tyle, co starsze kawałki na tej samej gałce


def warm(x):
    return eq(x, ("hp", 120), ("low", 250, 1.5), ("high", 6000, -2))


def squeeze(x):
    return compress(x, -24, 3.5, .006, .14)


def strings(x):
    return eq(x, ("hp", 180), ("peak", 2800, -2, 1), ("high", 9000, 2))


def solo(x):
    """Prowadząca gitara: trochę lampy, trochę mniej piasku."""
    return eq(amp(x, 7, -2), ("lp", 6500))


# --- REGRET FM: syntezatory i saksofon -----------------------------------------------------------------------

def regret_3():
    s = Song("regret_3", "Seen at 2:47", 106, 32, "Am", room=2.0)
    verse, refrain = "Am Am F F C C G G", "F G Em Am F G C E7"
    intro, a, b, sax, end = s.chords("Am F C G"), s.chords(verse, 4), s.chords(refrain, 12), s.chords("Am F C G Am F C E7", 20), s.chords("Am F G Am", 28)
    every = intro + a + b + sax + end[:-1]
    d = Drums(s, 24, kick=-3.5, snare=-4, hats=-15, snare_rev=.1, snare_fx=(gated,))
    d.beat(2, 2, h="x.o.x.o.x.o.x.o.").beat(4, 8, K="x.......x.x.....", S="....x.......x...", h="x.o.x.o.x.o.x.o.").beat(12, 8, K="x...x...x...x...", S="....X.......X...", h="..x...x...x...x.", a="o.o.o.o.o.o.o.o.")
    d.beat(20, 11, K="x...x...x...x...", S="....X.......X...", h="..x...x...x...x.").fill(3).fill(11).fill(19).fill(27).crash(4, 12, 20, 28, 31).beat(31, 1, K="x...............")
    bass = s.track("bas", syn_bass, level=-3, rev=.0, duck=.45)
    bass.bass(intro[2:] + a, "RRRRRRRR", 33)
    bass.bass(b + sax + end[:-1], "R8R8R8R8", 33)
    bass.bass(end[-1:], "R-------", 33)
    pad = s.track("tło", syn_pad, level=-9.5, rev=.35, duck=.55)
    pad.comp(every + end[-1:], "x-------", 62, n=3)
    ice = s.track("dzwonki", syn_pluck, level=-12, rev=.3, dly=.5, duck=.3)
    ice.arp(intro + b + sax + end[:-1], "0213 2130 2132 1312", 69)
    ice.arp(a, "0.1.2.1.3.2.1.2.", 69, .5)
    lead = s.track("melodia", syn_lead, level=-1, rev=.28, dly=.35)
    lead.tune("""r:1 a4:.5 c5 e5:1 d5:.5 c5 | d5:1 c5:.5 a4:2.5 | r:1 a4:.5 c5 f5:1 e5:.5 c5 | c5:1 a4:3 |
                 r:1 g4:.5 c5 e5:1 d5:.5 c5 | e5:1.5 d5:.5 c5:2 | d5:1.5 c5:.5 b4:1 d5 | b4:3 r:1 |""", 4, .7)
    hook = lead.tune("""a5:1.5 g5:.5 f5:1 c5 | g5:1.5 f5:.5 d5:2 | g5:1 e5:.5 g5 b5:1 g5 | a5:3 r:.5 g5 |
                        a5:1 g5:.5 f5 c6:1.5 a5:.5 | b5:1.5 a5:.5 g5:2 | e5:1 g5 c6:1.5 b5:.5 | b5:2 g#5:1 b5 |""", 12, .85)
    s.track("drugi głos", syn_lead, level=-8, pan=.35, rev=.35).harmony(hook, -2)
    lead.tune("e5:3 d5:.5 c5 | a4:4 | b4:2 d5 | a4:4 |", 28, .7)
    s.track("saksofon", 66, level=0, rev=.32, dly=.3, vib=.16, swell=True, fx=(warm, squeeze)).tune("""
        e5:1.5^ d5:.5 c5 d5 e5:1 | a5:2.5^ g5:.5 f5 e5 | e5:1 g5:2 e5:.5 d5 | d5:1.5 b4:.5 d5:1 e5:.5 g5 |
        a5:1.5^ b5:.5 c6:1 b5:.5 a5 | c6:2^ a5:1 f5:.5 a5 | g5:.5 a5 g5 e5 c5:1 e5 | d5:.5 e5 d5 b4 g#4:1 r |""", 20, .85)
    return s


def regret_4():
    s = Song("regret_4", "U Up?", 122, 38, "Em", room=1.5, echo_step=.75)
    verse, pre, refrain = "Em C G D", "Am Bm C D", "C D Em G C D Em B7"
    intro, a, p, b, br, b2, end = s.chords(verse), s.chords(verse, 4, 2), s.chords(pre, 12), s.chords(refrain, 16), s.chords("Em C G D", 24), s.chords(refrain, 28), s.chords("Em Em", 36)
    d = Drums(s, 24, kick=-3, snare=-5, hats=-13, snare_rev=.2)
    d.beat(0, 12, K="x...x...x...x...", h="..x...x...x...x.").beat(4, 8, S="....x.......x...").beat(12, 4, K="x...x...x...x...", k="....x.......x...", a="oooooooooooooooo")
    for at in (16, 28):
        d.beat(at, 8, K="x...x...x...x...", S="....x.......x...", k="....x.......x...", H="..x...x...x...x.", a="o.ooo.ooo.ooo.oo", t="....o.......o...")
    d.beat(24, 4, k="....x.......x...", a="oooooooooooooooo").fill(15).fill(27).fill(35).crash(4, 16, 28, 36).beat(36, 1, K="x...............")
    bass = s.track("bas", syn_bass, level=-2.5, rev=0, duck=.35)
    bass.bass(intro[2:] + a, "R.R.R.8R", 28)
    bass.bass(p, "RRRRRRRR", 28)
    bass.bass(b + b2, "R8R8R85a", 28)
    bass.bass(end[:1], "R-------", 28)
    s.track("tło", syn_pad, level=-11, rev=.3, duck=.6).comp(p + b + br + b2, "x-------", 64, n=3)
    s.track("tło koniec", syn_pad, level=-13, rev=.4).comp(tied(end), "x-------", 64, n=3)
    s.track("gitara funk", 28, bank=8, level=-9, pan=-.4, rev=.12, fx=(lambda x: eq(chorus(x, .0016), ("hp", 250), ("peak", 2500, 3, 1)),)).comp(a + b + b2, "..x...x.x..x..x.", 66, .6, .25, 3)
    s.track("klawisze", 5, level=-9, pan=.3, rev=.22, dly=.25, fx=(chorus,)).comp(intro + a, "x--x--x-", 64, .55, n=3)
    s.track("arpeggio", syn_pluck, level=-12, rev=.25, dly=.5, duck=.4).arp(p + br + b2, "0120 1201 2012 3210", 71)
    lead = s.track("melodia", syn_lead, level=-1, rev=.24, dly=.3)
    lead.tune("""r:.5 e5 g5 e5 b4:1 r | r:.5 e5 g5 e5 c5:1 r | r:.5 d5 g5 d5 b4:1 d5 | a4:2 r |
                 r:.5 e5 g5 a5 b5:1 a5:.5 g5 | g5:1 e5 c5 r | r:.5 b4 d5 g5 a5 g5 d5:1 | f#5:1.5 e5:.5 d5:2 |
                 c5:1 e5 a5:2 | d5:1 f#5 b5:2 | c5:.5 e5 g5:1 e5 g5 | a5:3 r:.5 b5 |""", 4, .72)
    hook = """b5:.5 g5 e5:1 r:.5 g5 a5 b5 | a5:1 f#5:.5 d5:1.5 r:.5 b5 | b5:.5 g5 e5:1 r:.5 g5 a5 b5 | d6:1.5 b5:.5 g5:1 r:.5 b5 |
              b5:.5 g5 e5:1 r:.5 e5 g5 a5 | a5:.5 b5 a5 f#5 d5:1 f#5 | e5:3 r:1 | %s |"""
    first = lead.tune(hook % "d#5:1 f#5 a5 b5", 16, .85)
    second = lead.tune(hook % "d#5:1 f#5 a5 b5", 28, .88)
    s.track("drugi głos", syn_lead, level=-8.5, pan=-.35, rev=.3).harmony(first + second, -2)
    vio = s.track("smyczki", 48, level=-8, pan=.2, rev=.35, swell=True, fx=(strings,))
    for at in (16, 28):
        vio.tune("g5:4 | f#5:4 | g5:2 b5 | b5:2 d6 | e6:4 | d6:2 a5 | g5:1 a5 b5:2 | a5:4 |", at, .7)
    s.track("klawisz solo", 5, level=-4, rev=.3, dly=.4, fx=(chorus,)).tune("e5:.5 g5 b5:1 a5:.5 g5 e5:1 | g5:.5 e5 c5:1 e5 g5 | b5:.5 a5 g5:1 d5 b4 | a4:.5 d5 f#5 a5 d6:1 r:1 |", 24, .75)
    lead.tune("e5:4 | r:4 |", 36, .7)
    return s


def tied(chords):
    """Ostatni akord wybrzmiewa przez wszystkie zostawione takty."""
    return [(chords[0][0], sum(c[1] for c in chords), chords[0][2])]


def regret_5():
    s = Song("regret_5", "Left on Read", 78, 24, "D", room=2.4, dark=6000, echo_step=.5)
    intro, a, b, solo_, end = s.chords("D G"), s.chords("D A/C# Bm G D A/C# G A", 2), s.chords("G A F#m Bm G A D D", 10), s.chords("G A Bm G:2 A:2", 18), s.chords("D D", 22)
    d = Drums(s, 16, kick=-3.5, snare=-3.5, hats=-16, snare_rev=.15, snare_fx=(gated,))
    d.beat(6, 4, K="x.......x.......", s="....x.......x...", h="x.x.x.x.x.x.x.x.").beat(10, 12, K="x.....x.x.......", S="....X.......X...", h="x.x.x.x.x.x.x.x.").fill(9).fill(17, 3).fill(21).crash(10, 14, 18, 22).beat(22, 1, K="x...............")
    s.track("klawisze", 5, level=-6, rev=.35, fx=(lambda x: chorus(x, .0025, .6, .7),)).arp(intro + a + b + solo_, "0123 2132", 66, .62, .5)
    s.track("klawisze koniec", 5, level=-10, rev=.5, fx=(chorus,)).comp(tied(end), "x-------", 66, .5, roll=.05)
    low = s.track("bas", 35, level=-4.5, rev=.03, fx=(squeeze,))
    low.bass(intro + a, "R-------", 28)
    low.bass(b + solo_, "R--RR-5-", 28)
    low.bass(tied(end), "R" + "-" * 15, 28)
    s.track("tło", syn_pad, level=-13, rev=.4).comp(a[4:] + b + solo_ + tied(end), "x-------", 62, n=3)
    s.track("smyczki", 49, level=-9.5, rev=.4, swell=True, fx=(strings,)).comp(b + solo_ + tied(end), "x-------", 72, .7, n=3)
    s.track("gitary", 27, level=-11, rev=.15, double=True, fx=(lambda x: amp(x, 14),)).comp(b + solo_ + tied(end), "x-------", 50, .8, n=2)
    sax = s.track("saksofon", 64, level=0, rev=.4, dly=.35, vib=.17, swell=True, fx=(warm, squeeze))
    sax.tune("""f#5:1.5 e5:.5 d5:1 a4 | c#5:1.5 d5:.5 e5:2 | d5:1.5 c#5:.5 b4:1 f#4 | b4:1 d5 g5:2 |
                f#5:1.5 g5:.5 a5:1 f#5 | e5:1.5 d5:.5 c#5:1 e5 | d5:1.5 b4:.5 g5:1 a5 | e5:3 a5:1 |""", 2, .7)
    sax.tune("""b5:1.5^ a5:.5 g5:1 d5 | a5:1.5 g5:.5 e5:2 | a5:1 c#6:1.5 b5:.5 a5:1 | b5:2 f#5:1 a5 |
                b5:1.5 c#6:.5 d6:1 b5 | c#6:1.5 b5:.5 a5:1 e5 | f#5:1 a5 d6:2^ | d6:2 r |""", 10, .88)
    s.track("gitara solo", 29, level=-.5, rev=.35, dly=.45, vib=.22, fx=(solo,)).tune("d5:1 g5 b5:1.5^ a5:.5 | a5:1 c#6:2^ b5:.5 a5 | b5:1.5 d6:.5 f#6:2^ | e6:.5 d6 b5:1 c#6 e6 | d6:4 | r:4 |", 18, .9)
    return s


# --- WHINE COUNTRY 101: gitary, skrzypce, banjo --------------------------------------------------------------

def whine_3():
    s = Song("whine_3", "She Took the Dog and the Truck", 98, 38, "G", bar=3, room=1.7)
    intro, a, b, end = s.chords("G C D G"), s.chords("G G C G G G D D G G7 C Cm G D G G", 4), s.chords("C C G G D D G G7 C C G Em Am D G G", 20), s.chords("G G", 36)
    s.track("gitara", 25, level=-6, pan=-.3, rev=.14).pick(intro + a + b, "b . 123 . 123 . f . 123 . 123 .", .62)
    s.track("gitara koniec", 25, level=-9, rev=.2).strum(tied(end), "D.....", .6)
    low = s.track("bas", 32, level=-4.5, rev=.05, fx=(squeeze,))
    for i, c in enumerate(intro + a + b):
        low.bass([c], "R---5-" if i % 2 else "R-----", 31)
    low.bass(tied(end), "R-----------", 31)
    d = Drums(s, 40, kick=-9, snare=-9, hats=-17, snare_rev=.2)
    d.beat(4, 32, .5, K="x.....", S="..x.x.").beat(20, 16, .5, R="x.x.x.")
    fiddle = s.track("skrzypce", 110, level=-3, pan=.25, rev=.3, vib=.15, swell=True, fx=(lambda x: eq(x, ("hp", 200), ("peak", 3200, -3, 1)),))
    fiddle.tune("b4:2 d5:1 | e5:2 d5:1 | c5:1 b4 a4 | g4:3 |", 0, .7)
    steel = s.track("płacząca gitara", 26, bank=8, level=0, rev=.32, dly=.18, vib=.2, glide=1.2, fx=(warm, squeeze))
    steel.tune("""b4:1 d5 d5 | e5:1 d5:2 | c5:1 e5 g5 | d5:3 | b4:1 d5 g5 | f#5:1 e5 d5 | a4:1 d5 f#5 | a5:2 f#5:1 |
                  g5:1.5 f#5:.5 d5:1 | f5:2 d5:1 | e5:1 g5 e5 | eb5:2 c5:1 | d5:1 b4 g4 | a4:1 c5 b4:.5 a4 | g4:3 | r:3 |""", 4, .78)
    top = steel.tune("""e5:1 g5 c6 | c6:1 a5 g5 | b5:2 g5:1 | d5:3 | f#5:1 a5 c6 | b5:.5 a5 f#5:2 | g5:2 d5:1 | f5:3 |
                        e5:1 g5 c6 | d6:1 c6 g5 | b5:2 d6:1 | b5:1 g5 e5 | a5:1.5 g5:.5 e5:1 | d5:1 f#5 a5 | g5:3 | -:3 |""", 20, .88)
    fiddle.harmony([n for n in top if n[2] != 77], -2, .6)
    fiddle.tune("r:3 | r:3 | r:3 | b4:1 c5 d5 | r:3 | r:3 | r:3 | c5:1 b4 a4 | r:3 | r:3 | r:3 | r:3 | r:3 | r:3 | b4:1 a4 b4 | d5:1 e5 d5 |", 4, .55)
    steel.tune("d5:1 b4 a4 | g4:3 |", 36, .7)
    s.track("organy", 16, level=-16, rev=.3, fx=(chorus,)).comp(b, "x-----", 60, .5, n=3)
    return s


def whine_4():
    s = Song("whine_4", "The Dog Came Back", 132, 36, "G", room=1.1)
    a, b = "G G C G G G D G", "Em C G D Em C D G"
    intro, a1, a2, b1, b2, end = s.chords("G G"), s.chords(a, 2), s.chords(a, 10), s.chords(b, 18), s.chords(b, 26), s.chords("G G", 34)
    s.track("banjo", 105, level=-6, pan=-.35, rev=.12).arp(intro + a2 + b1 + b2, "0241 3204 1240 2412", 62, .7)
    low = s.track("bas", 32, level=-4, rev=.05, fx=(squeeze,))
    low.bass(a1 + a2 + b1 + b2, "R-5-R-5a", 31)
    low.bass(tied(end), "R-------", 31)
    s.track("gitara", 25, level=-9, pan=.3, rev=.1).strum(a1 + a2 + b1 + b2, "D.dU", .65, .25)
    s.track("mandolina", 25, bank=8, level=-10, pan=.55, rev=.12, fx=(lambda x: eq(x, ("hp", 350)),)).comp(a1 + a2 + b1 + b2, ".x.x.x.x", 74, .7, .5, 3)
    d = Drums(s, 40, kick=-9, snare=-10, hats=-18)
    d.beat(2, 32, K="x...x...x...x...", S="ooooXoooooooXooo").beat(18, 16, t="..x...x...x...x.")
    air = """b4:.5 d5 g5 d5 e5 d5 b4:1 | d5:.25 e5 d5:.5 b4 g4 a4 b4 d5:1 | e5:.5 g5 e5 c5 e5 g5 a5:1 | g5:.5 e5 d5 b4 d5:2 |
             b4:.5 d5 g5 d5 e5 d5 b4:1 | g5:.5 a5 b5 a5 g5 e5 d5:1 | f#5:.5 e5 d5 a4 b4 a4 f#4 a4 | g4:1.5 b4:.5 g4:1 r |"""
    s.track("banjo solo", 105, level=0, pan=-.1, rev=.16, fx=(squeeze,)).tune(air, 2, .9)
    fiddle = s.track("skrzypce", 110, level=0, pan=.1, rev=.24, vib=.1, fx=(lambda x: eq(x, ("hp", 200), ("peak", 3200, -3, 1)),))
    fiddle.tune(air, 10, .82)
    second = """g5:1 b5 a5:.5 g5 e5:1 | g5:.5 a5 g5 e5 c5:1 e5 | d5:1 g5 b5:.5 a5 g5:1 | a5:1.5 f#5:.5 d5:2 |
                e5:.5 g5 b5 g5 a5 g5 e5:1 | c5:.5 e5 g5 e5 a5:1 g5 | f#5:.5 a5 f#5 e5 d5 e5 f#5:1 | g5:2 r |"""
    fiddle.tune(second, 18, .82)
    again = fiddle.tune(second, 26, .88)
    s.track("harmonijka", 22, level=-6, pan=-.25, rev=.24, vib=.12, swell=True).harmony(again, -2, .7)
    fiddle.tune("d5:.25 e5 d5:.5 b4:.5 a4 g4:1 b4:.5 d5 | g5:1 r:3 |", 34, .85)
    s.track("koniec", 25, level=-8, rev=.2).strum(end[1:], "D.......", .8)
    return s


def whine_5():
    s = Song("whine_5", "Gravel Road Goodbye", 94, 28, "D", room=1.8, echo_step=.5)
    intro, a, b, sol, end = s.chords("D G D A"), s.chords("D D G D D Bm G A", 4), s.chords("G A D Bm G A D D", 12), s.chords("D G Bm A", 20), s.chords("D G A D", 24)
    body = a + b + sol + end[:-1]
    ac = s.track("gitara akustyczna", 25, level=-6.5, rev=.14, double=True)
    ac.strum(intro + body, "D.D.d.DUd.DU.UDU", .7, .25)
    ac.strum(end[-1:], "D...............", .7, .25)
    low = s.track("bas", 33, level=-4, rev=.03, fx=(squeeze,))
    low.bass(body, "R--RR-5-", 28)
    low.bass(end[-1:], "R-------", 28)
    d = Drums(s, 8, kick=-4.5, snare=-5, hats=-15, snare_rev=.2)
    d.beat(4, 23, K="x.......x.x.....", S="....x..o.o..x...", h="x.o.x.o.x.o.x.o.").beat(12, 8, t="....x.......x...").fill(11).fill(19).crash(4, 12, 20, 24).beat(27, 1, 4.0, K="x", C="x")
    s.track("organy", 16, level=-13, pan=.25, rev=.25, fx=(chorus,)).comp(b + sol + end, "x-------", 62, .5, n=3)
    tele = s.track("telecaster", 27, level=-1, pan=-.1, rev=.24, dly=.3, vib=.12, glide=.5, fx=(squeeze, lambda x: eq(tremolo(x, 6.2, .2), ("peak", 2600, 3, 1))))
    tele.tune("d5:.5 f#5 a5:1 f#5 d5 | b4:.5 d5 g5:3 | d5:.5 f#5 a5:1 f#5:.5 e5 d5:1 | e5:3 r:1 |", 0, .7)
    tele.tune("""a4:.5 d5 f#5:1 e5:.5 d5:1.5 | e5:.5 f#5 a5:1 f#5:2 | g5:1 f#5:.5 d5 b4:2 | a4:3 r:1 |
                 a4:.5 d5 f#5:1 e5:.5 d5:1.5 | f#5:.5 a5 b5:1 a5:.5 f#5:1.5 | g5:1 b5 a5:.5 g5 d5:1 | e5:3 r:1 |""", 4, .8)
    harp = s.track("harmonijka", 22, level=-.5, rev=.3, dly=.25, vib=.14, swell=True, fx=(warm,))
    hook = harp.tune("""b5:1.5 a5:.5 g5:1 b5 | a5:1.5 g5:.5 e5:2 | f#5:1 a5 d6:1.5 a5:.5 | b5:3 r:1 |
                        b5:1.5 a5:.5 g5:1 d5 | e5:1 a5 c#6 b5:.5 a5 | a5:1 f#5 d5:2 | r:4 |""", 12, .82)
    tele.harmony(hook, -2, .62)
    tele.tune("d5:.5 f#5 a5 d6 a5:1 f#5 |", 19, .7)
    harp.tune("""a5:1.5^ f#5:.5 a5:1 d6 | b5:2^ a5:.5 g5 d5:1 | d5:.5 f#5 b5:1.5^ a5:.5 f#5:1 | e5:2 c#5:1 e5 |
                 f#5:1 a5 d6:2^ | b5:1 g5 d5:2 | c#5:1 e5 a5 g5 | f#5:4 |""", 20, .85)
    return s


# --- HOLD MUSIC RADIO: bossa, winda, poczekalnia -------------------------------------------------------------

def hold_3():
    s = Song("hold_3", "You Are Number 4006", 136, 38, "F", room=1.6, echo_step=1.0)
    a, a2, b = "Fmaj7 Fmaj7 Gm7 C7 Am7 D7 Gm7 C7", "Fmaj7 Fmaj7 Gm7 C7 Am7 D7b9 Gm7:2 C7:2 F6", "Bbmaj7 Bbm6 Am7 D7 Gm7 A7 Dm7:2 G7:2 C7"
    intro, p1, p2, p3, p4, end = s.chords("Fmaj7 Gm7 Fmaj7 C7"), s.chords(a, 4), s.chords(a2, 12), s.chords(b, 20), s.chords(a2, 28), s.chords("Gm7:2 C7:2 Fmaj9", 36)
    body = p1 + p2 + p3 + p4
    s.track("gitara", 24, level=-5, pan=-.2, rev=.16).comp(intro + body + end[:2], "x--x--x-..x-.x--", 62, .62, roll=.006)
    s.track("gitara koniec", 24, level=-8, rev=.25).comp(end[2:], "x-------", 62, .6, roll=.05, spread=True)
    low = s.track("bas", 32, level=-4, rev=.05, fx=(squeeze,))
    low.bass(intro + body + end[:2], "R--5R--5", 29)
    low.bass(end[2:], "R-------", 29)
    d = Drums(s, 32, kick=-10, snare=-11, hats=-16, snare_rev=.2)
    d.beat(2, 35, K="x.....x.x.....x.", s="x.....x.....x.......x.....x.....", a="xooxooxoxooxooxo").beat(20, 8, R="x...x...x...x...")
    flute = s.track("flet", 73, level=0, rev=.3, dly=.12, vib=.12, swell=True, fx=(warm,))
    top = "c5:1.5 a5:1 g5:.5 e5:1 | a5:1.5 c5:2.5 | d5:1.5 bb5:1 a5:.5 f5:1 |"
    last = top + " g5:1.5 e5:.5 c5:1 d5 | e5:1 g5 c6:1.5 a5:.5 | c6:1 a5 f#5 eb5 | d5:1 f5 e5 g5 | %s |"
    flute.tune(top + " g5:1.5 e5:.5 c5:2 | e5:1.5 c6:1 a5:.5 g5:1 | f#5:1.5 a5:.5 c6:2 | bb5:1.5 a5:.5 g5:1 f5 | e5:1 g5 d5:2 |", 4, .75)
    flute.tune(last % "a5:2 f5:1 r", 12, .78)
    vibes = s.track("wibrafon", 11, level=-2, pan=.2, rev=.3, dly=.2, fx=(lambda x: tremolo(x, 5.0, .3),))
    vibes.tune("""d6:2 c6:.5 a5:1.5 | db6:2 bb5:1 g5 | c6:2 g5:.5 e5:1.5 | a5:1.5 f#5:.5 c5:2 |
                  bb5:1.5 a5:.5 g5:1 d5 | c#5:1 e5 g5:2 | f5:1 a5 b5 a5 | g5:3 r:1 |""", 20, .8)
    tail = flute.tune(last % "a5:1 g5:.5 f5:2.5", 28, .8)
    vibes.harmony(tail, -2, .5)
    s.track("smyczki", 49, level=-13, rev=.35, swell=True, fx=(strings,)).comp(p3 + p4 + end, "x-------", 70, .6, n=3)
    flute.tune("d5:1 f5 e5 g5 | a5:4 |", 36, .7)
    return s


def hold_4():
    s = Song("hold_4", "Please Stay on the Line", 90, 28, "Eb", swing16=.57, room=1.9, echo_step=.75)
    a, b = "Ebmaj7 Dm7b5:2 G7b9:2 Cm7 Bbm7:2 Eb7:2 Abmaj7 Gm7:2 C7:2 Fm7 Bb7", "Abmaj7 Bb7 Gm7 Cm7 Fm7 Bb7 Ebmaj7 Ebmaj7"
    intro, p1, p2, p3, end = s.chords("Ebmaj7 Abmaj7"), s.chords(a, 2), s.chords(a, 10), s.chords(b, 18), s.chords("Abmaj7:2 Bb7:2 Ebmaj9", 26)
    body = p1 + p2 + p3 + end[:2]
    keys = s.track("klawisze", 4, level=-6, rev=.22, fx=(lambda x: chorus(tremolo(x, 4.2, .25), .002, .5, .5),))
    keys.comp(intro + body, "x--x--x---x--x--", 63, .6, .25, roll=.006)
    keys.comp(end[2:], "x-------", 65, .6, n=5, roll=.04)
    low = s.track("bas", 35, level=-3.5, rev=.03, fx=(squeeze,))
    low.bass(body, "R--R--5-R-8--5-a", 28, .8, .25)
    low.bass(end[2:], "R-------", 28)
    d = Drums(s, 8, kick=-5.5, snare=-8, hats=-15, snare_rev=.18)
    d.beat(2, 25, K="x..o..x...x.....", s="....x.......x...", h="xoxoxoxoxoxoxoxo").beat(18, 8, a="..o...o...o...o.").beat(26, 1, C="x...............")
    sax = s.track("saksofon", 66, level=0, rev=.3, dly=.22, vib=.13, swell=True, fx=(warm, squeeze))
    sax.tune("""r:.5 g4 bb4 d5:1 c5:.5 bb4:1 | ab4:1 c5 b4 d5 | eb5:1.5 d5:.25 c5 g4:2 | db5:1 f5 eb5:.5 db5 bb4:1 |
                c5:1.5 eb5:.5 g5:2^ | f5:.5 d5 bb4:1 e5 g5 | ab5:1.5 g5:.5 f5:1 c5 | d5:1 f5:.5 d5 bb4:2 |""", 2, .74)
    s.track("gitara jazzowa", 26, level=-1.5, pan=-.15, rev=.25, dly=.2, fx=(squeeze,)).tune("""
        bb4:.5 d5 g5:1.5 f5:.5 eb5:1 | f5:.5 ab5 d5:1 b4:.5 d5 f5:1 | eb5:.5 g5 bb5:1 g5:.5 eb5 c5:1 | db5:.5 f5 ab5:1 g5 db5 |
        c5:.5 eb5 ab5:1 g5 eb5 | d5:.5 f5 bb5:1 g5:.5 e5 c5:1 | ab4:.5 c5 eb5:1 f5 ab5 | f5:1 d5 bb4 r |""", 10, .82)
    sax.tune("""c5:1 eb5 g5:1.5^ eb5:.5 | f5:1.5 d5:.5 bb4:2 | bb4:1 d5 f5:1.5 d5:.5 | eb5:1.5 d5:.5 c5:2 |
                ab4:1 c5 eb5 f5 | ab5:1.5^ f5:.5 d5:2 | eb5:1 f5:.5 g5:2.5^ | -:2 r | c5:1 eb5 d5 f5 | g5:4 |""", 18, .84)
    s.track("smyczki", 49, level=-13, rev=.4, swell=True, fx=(strings,)).comp(p2 + p3 + end, "x-------", 72, .6, .5, 3)
    return s


def hold_5():
    s = Song("hold_5", "Elevator to Nowhere", 118, 30, "C", room=1.7)
    a, b, up = "C6 Am7 Dm7 G7 Em7 A7 Dm7:2 G7:2 C6", "Fmaj7 Fm6 Em7 A7 Dm7 D7 G7sus4 G7", "Db6 Bbm7 Ebm7 Ab7 Fm7 Bb7 Ebm7:2 Ab7:2 Db6"
    intro, p1, p2, p3, end = s.chords("C6 Am7 Dm7 G7"), s.chords(a, 4), s.chords(b, 12), s.chords(up, 20), s.chords("Ebm7:2 Ab7:2 Db6", 28)
    body = intro + p1 + p2 + p3 + end[:2]
    s.track("organy", 16, level=-9, pan=-.3, rev=.2, fx=(chorus,)).comp(body, ".x.x.x.x", 64, .55, n=3)
    s.track("gitara", 26, level=-9, pan=.3, rev=.15).comp(body, "x.x.xx.x", 60, .55, n=3)
    low = s.track("bas", 32, level=-4, rev=.05, fx=(squeeze,))
    low.bass(body, "R--5R-5-", 28)
    low.bass(end[2:], "R-------", 28)
    d = Drums(s, 40, kick=-9, snare=-12, hats=-17, perc=-13)
    d.beat(2, 27, K="x.....x.x.......", s="....x.......x...", a="x.oxx.oxx.oxx.ox", G="............x.x.", c="o...o...o...o...")
    tune = """g5:.5 e5 r g5 a5:1 g5 | e5:.5 c5 r e5 g5:2 | f5:.5 d5 r f5 a5:1 f5 | d5:.5 b4 r d5 f5:2 |
              g5:.5 e5 r g5 b5:1 g5 | a5:.5 g5 r e5 c#5:2 | d5:.5 f5 a5:1 g5:.5 f5 d5:1 | e5:.5 g5 c6:1 r:2 |"""
    pizz = s.track("pizzicato", 45, level=-1, rev=.28, fx=(squeeze,))
    bells = s.track("dzwoneczki", 9, level=-7, rev=.35, dly=.1)
    pizz.tune(tune, 4, .85)
    bells.tune(tune, 4, .55, 0, False)
    s.track("trąbka z tłumikiem", 59, level=0, rev=.3, dly=.12, vib=.1, swell=True).tune("""
        a5:1.5 c6:.5 a5:2 | ab5:1.5 c6:.5 d6:1 c6 | b5:1.5 g5:.5 e5:2 | c#5:1 e5 g5 a5 |
        f5:1.5 a5:.5 d6:1 a5 | c6:1.5 a5:.5 f#5:2 | g5:1 c6 d6 c6 | b5:3 r:1 |""", 12, .75)
    pizz.tune(tune, 20, .9, 1, False)
    bells.tune(tune, 20, .6, 13, False)
    vio = s.track("smyczki", 48, level=-7, rev=.35, swell=True, fx=(strings,))
    vio.comp(p2, "x-------", 70, .6, n=3)
    vio.tune("f5:2 ab5 | f5:4 | gb5:2 bb5 | c6:4 | ab5:2 c6 | d6:2 bb5 | bb5:2 c6 | ab5:4 | bb5:2 c6 | db6:4 |", 20, .7, 0, False)
    pizz.tune("eb5:.5 gb5 bb5:1 ab5:.5 gb5 c5:1 | db5:.5 f5 ab5 db6 r:2 |", 28, .85, 0, False)
    s.track("koniec", 11, level=-8, rev=.4).comp(end[2:], "x-------", 65, .6, roll=.05)
    return s


# --- FREEDOM 88.6: gitary na dziesięć ------------------------------------------------------------------------

def shuffle_riff(track, chords, v=.8):
    """Boogie: kwinta i seksta na zmianę ósemkami."""
    for at, d, ch in chords:
        r = ch.low(40)
        for i in range(int(d * 2)):
            for k in (0, 9 if i % 4 in (2, 3) else 7):
                track.add(at + i / 2, .5 if i % 2 == 0 else .4, r + k, v * (1 if i % 2 == 0 else .82))


def freedom_3():
    s = Song("freedom_3", "Bigger Truck", 126, 35, "E", swing=.64, room=1.2, echo_step=.5)
    _, a, b, sol, out, _ = s.chords("E5 E5 E5 E5"), s.chords("E7 E7 A7 E7 A7 A7 B7 B7", 4), s.chords("A7 A7 E7 E7 B7 A7 E7 B7", 12), s.chords("E7 E7 A7 E7 A7 A7 B7 B7", 20), s.chords("B7 A7 E7 E7", 28), s.chords("E5 E5 E5", 32)
    d = Drums(s, 16, kick=-3.5, snare=-3.5, hats=-14, snare_rev=.16)
    d.beat(2, 30, .5, K="x..xx..x", S="..X...X.").beat(4, 8, .5, h="xoxoxoxo").beat(12, 16, .5, R="xoxoxoxo").beat(28, 6, .5, R="xoxoxoxo", K="x..xx..x", S="..X...X.").fill(3).fill(11).fill(19).fill(27).fill(33).crash(4, 12, 16, 20, 28, 34).beat(34, 1, 4.0, K="x", S="x")
    rhythm = s.track("gitary", 27, level=-5, rev=.06, double=True, fx=(lambda x: amp(x, 22, 2),))
    riff = "e2:.5 e2 g2 e2 a2 e2 bb2 a2 | g2:.5 e2 r d3 e3:1 r | "
    for at in (0, 2, 32):
        rhythm.tune(riff, at, .85, 0, False)
        rhythm.tune(riff, at, .75, 12, False)
    shuffle_riff(rhythm, a + b + sol + out)
    for p in (40, 47, 52, 56, 59):
        rhythm.add(136, 4, p, .9)
    low = s.track("bas", 34, level=-3.5, rev=.02, fx=(squeeze,))
    low.tune(riff + riff, 0, .85, -12, False)
    low.bass(a + b + sol + out, "RR35RR65", 28)
    low.tune(riff + " e2:4 |", 32, .85, -12, False)
    s.track("organy", 18, level=-13, pan=.3, rev=.15).comp(b + out, "x-------", 64, .6, n=3)
    lead = s.track("gitara solo", 29, level=0, rev=.2, dly=.25, vib=.2, glide=.25, fx=(solo,))
    lead.tune("""r:.5 g4 b4 e5:1 d5:.5 b4:1 | r:.5 b4 d5 b4 a4 g4 e4:1 | r:.5 a4 c#5 e5:1 g5:.5 e5:1 | r:.5 d5 b4 a4 g#4 e4:1.5 |
                 r:.5 a4 c#5 e5:1 f#5:.5 e5:1 | g5:1^ e5:.5 c#5 a4:2 | r:.5 f#5 a5 f#5 d#5:1 b4 | a4:.5 b4 d#5 f#5 a5:2^ |
                 c#5:1 e5:.5 a5:1.5^ e5:1 | f#5:.5 e5 c#5:1 a4:2 | b4:1 e5:.5 g#5:1.5^ e5:1 | d5:.5 b4 g#4:1 e4:2 |
                 f#5:1 d#5:.5 b4:1.5 d#5:1 | e5:1 c#5:.5 a4:1.5 c#5:1 | b4:.5 d5 e5:1.5^ d5:.5 b4:1 | a4:.5 b4 d#5:1 f#5:2 |
                 e5:.5^ g5 b5:1^ a5:.5 g5 e5:1 | b5:.5 d6 e6:1^ d6:.5 b5 a5 g5 | a5:.5 c#6 e6:1 c#6:.5 a5 g5:1 | e5:.5 g#5 b5 d6 b5:2^v |
                 c#6:.5 a5 e5 c#6 a5 e5 g5 a5 | a5:.5 c#6 e6 g6 e6:2^ | f#6:.5 d#6 b5 f#6 d#6 b5 a5 b5 | a5:.5 b5 d#6 f#6 a6:2^v |
                 f#5:1 d#5:.5 b4:1.5 d#5:1 | e5:1 c#5:.5 a4:1.5 c#5:1 | b4:.5 d5 e5:1.5^ d5:.5 b4:1 | e5:3^v r:1 |""", 4, .9)
    return s


def freedom_4():
    s = Song("freedom_4", "Walk It Off", 92, 28, "D", room=2.2, echo_step=.5)
    theme, verse = "D A Bm G D A G D", "Bm G D A Bm G Em A"
    a, b, c, end = s.chords(theme, 2), s.chords(verse, 10), s.chords(theme, 18), s.chords("D D", 26)
    d = Drums(s, 16, kick=-3, snare=-3.5, hats=-15, snare_rev=.25)
    d.beat(0, 2, K="x.x.....x.x.....", k="....x.......x...", S="....x.......x...").beat(2, 24, K="x.x.....x.x.....", S="....X.......X...").beat(2, 8, h="x.x.x.x.x.x.x.x.").beat(10, 8, h="x.o.x.o.x.o.x.o.").beat(18, 8, R="x.x.x.x.x.x.x.x.", k="....x.......x...")
    d.fill(1).fill(9).fill(17).fill(25).crash(2, 6, 10, 18, 22, 26).beat(26, 1, 4.0, K="x")
    wall = s.track("gitary", 27, level=-6, rev=.08, double=True, fx=(lambda x: amp(x, 20, 1),))
    wall.comp(a + c, "x-----x-", 50, .85, .5, 2, True)
    wall.comp(tied(end), "x" + "-" * 15, 50, .85, .5, 2, True)
    s.track("tłumione", 28, level=-7, rev=.05, double=True, fx=(lambda x: amp(x, 18, 1),)).comp(b, "xxxxxxxx", 46, .8, .5, 2)
    low = s.track("bas", 34, level=-3.5, rev=.02, fx=(squeeze,))
    low.bass(a + c, "R-RRR-R5", 26)
    low.bass(b, "RRRRRRRR", 26)
    low.bass(tied(end), "R" + "-" * 15, 26)
    s.track("organy", 18, level=-12, pan=-.3, rev=.2).comp(b + c, "x-------", 64, .6, n=3)
    s.track("chór", 52, level=-9, rev=.4, swell=True).comp(c + tied(end), "x-------", 69, .8, n=3)
    lead = s.track("gitara solo", 29, level=0, pan=-.12, rev=.26, dly=.3, vib=.2, fx=(solo,))
    hymn = """d5:1 f#5:.5 a5:1.5^ g5:.5 f#5 | e5:1.5 f#5:.5 e5:1 c#5 | d5:1 f#5:.5 b5:1.5^ a5:.5 f#5 | g5:2.5^ a5:.5 g5 f#5 |
              f#5:1 a5:.5 d6:1.5^ c#6:.5 a5 | c#6:1.5 b5:.5 a5:1 e5 | b5:1 a5:.5 g5:1 f#5:.5 e5:1 | d5:3 r:1 |"""
    lead.tune(hymn, 2, .85)
    lead.tune("""f#5:.5 f#5 e5 d5 b4:2 | b4:.5 d5 g5:1 f#5:.5 e5 d5:1 | f#5:.5 f#5 g5 a5 f#5:2 | e5:1 c#5 a4 r |
                 f#5:.5 f#5 a5 b5 f#5:2 | g5:1 b5 a5:.5 g5 d5:1 | e5:.5 g5 b5:1 a5:.5 g5 e5:1 | a5:3^ r:1 |""", 10, .8)
    big = lead.tune(hymn, 18, .92)
    s.track("druga gitara", 29, level=-3, pan=.35, rev=.26, dly=.2, vib=.18, fx=(solo,)).harmony(big, 2, .85)
    lead.tune("d5:4^ | r:4 |", 26, .9)
    return s


def freedom_5():
    s = Song("freedom_5", "Four Easy Payments", 168, 46, "G", room=1.1, echo_step=1.0)
    verse, refrain = "G G C G Em C D D", "C D G Em C D G %s"
    intro, a, b, sol, b2, end = s.chords("G C G D"), s.chords(verse, 4, 2), s.chords(refrain % "G", 20), s.chords("Em C G D", 28, 2), s.chords(refrain % "D", 36), s.chords("G G", 44)
    d = Drums(s, 16, kick=-3.5, snare=-3.5, hats=-13, snare_rev=.14)
    d.beat(0, 44, .5, K="x..xx...", S="..X...X.").beat(0, 20, .5, h="xxxxxxxx").beat(20, 24, .5, R="xxxxxxxx").fill(3).fill(11).fill(19).fill(27).fill(35).fill(43).crash(0, 4, 12, 20, 24, 28, 36, 40, 44).beat(44, 1, 4.0, K="x", S="x")
    wall = s.track("gitary", 27, level=-5, rev=.05, double=True, fx=(lambda x: amp(x, 20, 2),))
    wall.comp(a, "xxxxxxxx", 50, .75, .5, 2)
    wall.comp(intro + b + sol + b2, "x-xx-xx-", 50, .88, .5, 2, True)
    wall.comp(tied(end), "x" + "-" * 15, 50, .9, .5, 2, True)
    low = s.track("bas", 34, level=-3.5, rev=.02, fx=(squeeze,))
    low.bass(intro + a + sol, "RRRRRRRR", 28)
    low.bass(b + b2, "RR55RR5a", 28)
    low.bass(tied(end), "R" + "-" * 15, 28)
    s.track("pianino", 3, level=-10, pan=.35, rev=.15).comp(b + sol + b2, "xxxxxxxx", 74, .6, n=3)
    organ = s.track("organy", 18, level=-3, rev=.18, pan=.1)
    lead = s.track("gitara solo", 29, level=0, rev=.2, dly=.22, vib=.18, fx=(solo,))
    lead.tune("g5:.5 b5 d6 b5 g5 b5 d6:1 | e6:.5 c6 g5 c6 e6:2^ | d6:.5 b5 g5 b5 d6 b5 g5:1 | a5:.5 f#5 d5 f#5 a5:2^ |", 0, .85)
    words = """b4:.5 b4 d5 d5 g5:1 d5 | e5:.5 d5 b4:1 d5:2 | c5:.5 c5 e5 e5 g5:1 e5 | d5:3 r:1 |
               e5:.5 e5 g5 g5 b5:1 g5 | a5:.5 g5 e5:1 c5:2 | d5:.5 f#5 a5:1 f#5 a5 | a5:2 r |"""
    organ.tune(words, 4, .8)
    lead.tune(words, 12, .82)
    organ.harmony(melody(words, 4, 48), -2, .7)
    hook = """g5:1 e5:.5 g5:1 a5:.5 g5:1 | f#5:1 d5:.5 f#5:1 g5:.5 a5:1 | b5:1.5^ a5:.5 g5:1 d5 | g5:1 b5:2 r:1 |
              c6:1 b5:.5 a5:1 g5:.5 e5:1 | d6:1 c6:.5 a5:1 f#5:.5 d5:1 | g5:3^ r:1 | %s |"""
    one = lead.tune(hook % "r:4", 20, .88)
    lead.tune("""e5:.5 g5 b5 e6 d6 b5 a5 g5 | g5:.5 a5 c6:1^ a5:.5 g5 e5:1 | d5:.5 g5 b5 d6 b5:1 g5 | a5:2^ f#5:1 d5 |
                 b5:.5 g5 e5 b5 g5 e5 b5 g5 | c6:.5 g5 e5 c6 g5 e5 c6 g5 | b5:.5 d6 g6:1.5^ d6:.5 b5:1 | a5:.5 c6 d6 f#6 a6:2^v |""", 28, .92)
    two = lead.tune(hook % "a5:1 b5 c6 d6", 36, .92)
    s.track("druga gitara", 29, level=-5, pan=.4, rev=.2, vib=.15, fx=(solo,)).harmony(one + two, 2, .75)
    lead.tune("g5:4^v | r:4 |", 44, .95)
    return s


SONGS = {f.__name__: f for f in (regret_3, regret_4, regret_5, whine_3, whine_4, whine_5, hold_3, hold_4, hold_5, freedom_3, freedom_4, freedom_5)}


def make(name):
    s = SONGS[name]()
    bad = s.lint()
    x = s.stems()
    x = eq(x, ("hp", 45), ("high", 11000, -2))          # głośniczek w desce rozdzielczej, ale porządny
    x = master(x, LOUD)
    x[-SR:] *= np.cos(np.linspace(0, np.pi / 2, SR))[:, None]
    write(f"{OUT}/{name}.ogg", x, 4)
    return "%s  „%s”  %.1f s, %.1f LUFS, szczyt %.2f%s" % (name, s.title, s.length, lufs(x), abs(x).max(), "".join("\n    ! " + b for b in bad))


if __name__ == "__main__":
    with multiprocessing.Pool(min(4, os.cpu_count() or 1)) as pool:
        for line in pool.imap(make, sys.argv[1:] or SONGS):
            print(line, flush=True)
