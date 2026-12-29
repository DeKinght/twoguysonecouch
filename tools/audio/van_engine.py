"""Silnik dostawczaka graczy: V8 z syntezy, a nie z nagrań -> assets/audio/van/v8_<obroty>[_c].wav i reszta napędu.

    python tools/audio/van_engine.py [katalog na podgląd]

Dlaczego synteza: cztery nagrania z generatora to były cztery różne silniki (trzy bez rytmu zapłonów, sam szum), więc przyspieszane w grze buczały i gryzły się
przy każdym przejściu. Tu jest jeden silnik: osiem zapłonów na cykl w kolejności 1-8-4-3-6-5-7-2, dwa kolektory o różnej długości (stąd bulgot), wspólna rura
z tłumikiem, dolot, zawory i szum spalin. Zakresy obrotów liczą się z tego samego modelu, z tymi samymi losowymi różnicami między zapłonami.

Każdy plik ma tyle samo cykli i tyle samo próbek (jakby silnik kręcił REF obr/min), więc w grze wszystkie lecą w jednym AudioStreamSynchronized z wysokością
obroty / REF: są w zgodnej fazie co do próbki i przenikają się bez dudnienia (scripts/vehicles/van_sound.gd). "_c" = bez gazu.
"""
import os
import sys
import wave

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from van_process import HIT_DB, LOOP_DB, OUT, db, kweight, limit  # noqa: E402

SR, WORK = 32000, 48000
REF = 1500.0                                      # VanSound.REF
CYCLES = 64
RPMS = (700, 1050, 1500, 2100, 2900, 3900)        # VanSound.BANDS
BANK = (0, 1, 1, 0, 1, 0, 0, 1)                   # lewy / prawy kolektor w kolejności zapłonów
rng0 = np.random.default_rng(88)
CYL_GAIN = 1 + rng0.uniform(-.30, .30, 8)         # każdy cylinder pali trochę inaczej, zawsze tak samo
CYL_LAG = rng0.uniform(-.010, .010, 8)            # [część 1/8 cyklu]
CYC = rng0.normal(0, 1, (CYCLES, 8))
CYC2 = rng0.normal(0, 1, (CYCLES, 8))


def conv(x, h):
    """Splot w kółko: koniec pętli przechodzi w początek bez szwu."""
    k = np.zeros(len(x)); m = min(len(h), len(x)); k[:m] = h[:m]
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(k), len(x))


def shape(x, sr, gain):
    return np.fft.irfft(np.fft.rfft(x) * gain(np.fft.rfftfreq(len(x), 1 / sr)), len(x))


def train(n, at, amp):
    """Impulsy w ułamkowych chwilach (próbki, w kółko)."""
    x = np.zeros(n); i = np.floor(at).astype(int); f = at - i
    np.add.at(x, i % n, amp * (1 - f)); np.add.at(x, (i + 1) % n, amp * f); return x


def lp(f, fc, order=2):
    return 1 / np.sqrt(1 + (f / fc) ** (2 * order))


def hp(f, fc, order=2):
    return 1 / np.sqrt(1 + (fc / np.maximum(f, 1e-3)) ** (2 * order))


def peak(f, f0, q, gain):
    return 1 + (10 ** (gain / 20) - 1) / (1 + (q * (f / f0 - f0 / np.maximum(f, 1e-3))) ** 2)


def pipe(f, meters, refl, loss, c=480.0):
    """Rura otwarta na końcu: fala wraca odwrócona i osłabiona, wysokie tony szybciej."""
    r = refl * lp(f, loss, 1); return 1 / (1 + r * np.exp(-2j * np.pi * f * 2 * meters / c))


def engine(rpm, load):
    """Pętla CYCLES cykli przy stałych obrotach; load 0..1."""
    T = 120.0 / rpm; n = int(round(CYCLES * T * WORK)); per = n / CYCLES; t = np.arange(int(.12 * WORK)) / WORK; f = np.fft.rfftfreq(n, 1 / WORK)
    slow = np.clip((1500 - rpm) / 900, 0, 1); fast = np.clip((rpm - 1200) / 2700, 0, 1)
    at = np.arange(CYCLES)[:, None] + (np.arange(8)[None, :] + CYL_LAG[None, :] * 4 + .012 * (1 + 1.5 * slow) * CYC2) / 8
    amp = CYL_GAIN[None, :] ** (1 + 1.2 * slow) * (1 + (.05 + .10 * slow + .10 * (1 - load)) * CYC)
    if load < .5:                                                       # hamowanie silnikiem: część zapłonów wypada, część strzela w wydechu
        miss = CYC2 > 1.05; pops = (CYC > 1.35) & (CYC2 < .4); amp = np.where(miss, amp * .35, amp) + pops * (.4 + 1.5 * fast)
    amp = np.maximum(amp, .1); at = at * per
    # wydech: szybkie otwarcie zaworu, spadek ciśnienia i podciśnienie za nim
    rise, fall = .00022 + .00030 * (1 - load), .0016 + .0011 * (1 - load) + .10 * T / 8
    k = (1 - np.exp(-t / rise)) * np.exp(-t / fall); k -= .36 * (1 - np.exp(-t / (rise * 4))) * np.exp(-t / (fall * 2.6))
    out = np.zeros(n)
    for b, (m, refl) in enumerate(((.82, .50), (1.24, .56))):
        sel = np.array(BANK) == b; x = conv(train(n, at[:, sel].ravel(), amp[:, sel].ravel()), k); out += np.fft.irfft(np.fft.rfft(x) * pipe(f, m, refl, 1600), n) * (1.0 if b == 0 else .66)      # kierowca i kamera słyszą jeden wydech mocniej: stąd bulgot
    out /= np.sqrt((out ** 2).mean()); drive = .55 + 1.5 * load; out = np.tanh(out * drive + .18 * load) / np.tanh(drive)        # ostre czoło fali pod obciążeniem
    cut = 480 + 1000 * load + 450 * fast
    out = np.fft.irfft(np.fft.rfft(out) * pipe(f, 2.7, .55, 700) * lp(f, cut, 1) * peak(f, 118, 1.6, 4) * peak(f, 235, 1.8, 3.5) * peak(f, 460, 2.2, 4.5) * peak(f, 900, 2.0, 2 + 3 * load), n)
    out /= np.sqrt((out ** 2).mean())
    # spaliny szumią w rytmie zapłonów, a nie równo
    noise = np.random.default_rng(5).normal(0, 1, n); env = conv(train(n, at.ravel(), amp.ravel()), np.exp(-t / (.0022 + .06 * T / 8)) * (1 - np.exp(-t / .0004))); env = env / env.mean()
    hiss = shape(noise, WORK, lambda q: hp(q, 420, 1) * lp(q, 2000 + 900 * load, 2) * peak(q, 1500, 1.2, 5)) * (.25 + .75 * env); hiss /= np.sqrt((hiss ** 2).mean())
    # dolot: niskie „łuu” w połowie drogi między zapłonami, tylko pod gazem
    suck = conv(train(n, (at + per / 16).ravel(), amp.ravel() * (1 + .2 * CYC2.ravel())), np.sin(2 * np.pi * 148 * t) * np.exp(-t / .011) + .55 * np.sin(2 * np.pi * 330 * t) * np.exp(-t / .006)); suck /= np.sqrt((suck ** 2).mean())
    # zawory i osprzęt: drobne, suche stuki
    tick_at = (np.arange(CYCLES * 16) / 16 + .004 * np.random.default_rng(9).normal(0, 1, CYCLES * 16)) * per
    tick = conv(train(n, tick_at, np.random.default_rng(10).uniform(.4, 1.2, CYCLES * 16)), (np.sin(2 * np.pi * 2350 * t) + .7 * np.sin(2 * np.pi * 3700 * t + 1)) * np.exp(-t / .0011)); tick /= np.sqrt((tick ** 2).mean())
    x = out + hiss * (.05 + .085 * load + .02 * fast) + suck * (.05 + .42 * load) + tick * (.055 + .035 * slow)
    # komora silnika i spód auta: krótkie odbicia, żeby nie brzmiał jak w próżni
    r = np.random.default_rng(3); ir = np.zeros(int(.055 * WORK)); ir[0] = 1; j = (r.uniform(.002, .05, 34) * WORK).astype(int); ir[j] += r.choice((-1, 1), 34) * .16 * np.exp(-j / WORK / .018); x = conv(x, ir)
    return shape(x, WORK, lambda q: hp(q, 34, 2) * lp(q, 4200, 1) * peak(q, 105, .8, 5.0 * fast) * peak(q, 330, .7, 3.0) * peak(q, 800, .8, 2.0))      # środek mocny: głośnik laptopa niżej prawie nie gra


def level(x, sr_play, goal):
    return x * 10 ** ((goal - db(np.sqrt((kweight(x, sr_play) ** 2).mean()))) / 20)


def refit(x, m):
    """Cały przebieg na m próbek (w kółko, bez szwu)."""
    X = np.fft.rfft(x); k = min(len(X), m // 2 + 1); Y = np.zeros(m // 2 + 1, complex); Y[:k] = X[:k]; return np.fft.irfft(Y, m) * m / len(x)


def save(name, x, sr=SR, out=OUT):
    with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def bands(out=OUT):
    m = int(round(CYCLES * 120.0 / REF * SR))
    for rpm in RPMS:
        for load, tail in ((1.0, ""), (.0, "_c")):
            if rpm == RPMS[0] and tail == "":
                load = .35                                              # jałowe pod lekkim gazem, żeby ruszanie nie skakało barwą
            x = limit(level(engine(rpm, load), WORK, LOOP_DB)); save("v8_%d%s" % (rpm, tail), refit(x, m), out=out)


# --- Reszta napędu i nadwozia -----------------------------------------------------------------------------------------

def modes(dur, parts, seed=0):
    """Uderzenie w blachę albo żeliwo: gasnące tony [(Hz, wygaszanie s, siła)] z losową fazą."""
    t = np.arange(int(dur * SR)) / SR; r = np.random.default_rng(seed); return sum(a * np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * np.exp(-t / d) for f, d, a in parts)


def puff(dur, lo, hi, att, dec, seed=0):
    """Szum w paśmie z obwiednią."""
    n = int(dur * SR); t = np.arange(n) / SR; x = shape(np.random.default_rng(seed).normal(0, 1, n), SR, lambda f: hp(f, lo) * lp(f, hi)); return x / np.abs(x).max() * (1 - np.exp(-t / att)) * np.exp(-t / dec)


def put(x, y, at, k=1.0):
    i = int(at * SR); m = min(len(y), len(x) - i); x[i:i + m] += y[:m] * k; return x


def hit(name, x, out, goal=HIT_DB):
    x = x * np.minimum(1, (len(x) - np.arange(len(x))) / (.02 * SR)); k = kweight(x) ** 2; w = min(len(k), int(.12 * SR)); now = db(np.sqrt(np.convolve(k, np.ones(w) / w, "valid").max()))
    save(name, limit(x * 10 ** ((goal - now) / 20)), out=out)


def drivetrain(out=OUT):
    """Skrzynia: suchy ruch wybieraka, potem głuche „tup”, gdy zazębia się bieg i napina wał. Bez syku i bez metalicznego trzasku."""
    for i, name in enumerate(("gear_a", "gear_b", "gear_c")):
        r = np.random.default_rng(20 + i); x = np.zeros(int(.42 * SR)); d = 1 + .06 * (i - 1)
        put(x, puff(.05, 250, 1500, .001, .008, 30 + i), .004, .20); put(x, modes(.08, ((410 * d, .010, .5), (770 * d, .007, .3)), i), .004, .25)
        put(x, modes(.34, ((58 * d, .055, 1.0), (104 * d, .040, .8), (171 * d, .026, .5), (296 * d, .015, .28)), 5 + i), .055, 1.0); put(x, puff(.09, 120, 700, .0015, .016, 40 + i), .055, .45)
        put(x, modes(.16, ((131 * d, .03, .5), (236 * d, .018, .3)), 9 + i), .055 + r.uniform(.045, .07), .38); hit(name, x, out)      # luz na wale


def starter(out=OUT):
    """Rozrusznik: cewka, wycie wirnika i osiem sprężań na sekundę, na końcu puszcza (dalej gra już silnik)."""
    n = int(.86 * SR); t = np.arange(n) / SR; comp = .5 + .5 * np.sin(2 * np.pi * 9.5 * t - 1.2); f = 176 - 34 * comp + 26 * np.minimum(t / .25, 1); ph = 2 * np.pi * np.cumsum(f) / SR
    whir = sum(np.sin(ph * k + k) * a for k, a in ((1, .55), (2, .8), (3, .5), (4, .38), (6, .30), (9, .16), (13, .07))) * (.62 + .38 * comp); grit = shape(np.random.default_rng(2).normal(0, 1, n), SR, lambda q: hp(q, 700) * lp(q, 3000)); grit /= np.abs(grit).max()
    chug = np.maximum(comp, 0) ** 4 * np.sin(2 * np.pi * 62 * t); env = np.minimum(1, t / .03) * np.minimum(1, np.maximum(0, .80 - t) / .07); x = (whir * .5 + grit * .5 * (.4 + .6 * comp) + chug * .9) * env
    put(x, modes(.06, ((520, .008, .8), (1350, .005, .5), (180, .015, .7)), 3), 0, .8); hit("starter", x, out)


def road(out=OUT):
    """Toczenie: dudnienie karoserii, szum bieżnika koło 900 Hz i trochę powietrza. Pętla 6 s, bez wyraźnego rytmu."""
    n = 6 * SR; r = np.random.default_rng(7); w = lambda s, g: shape(np.random.default_rng(s).normal(0, 1, n), SR, g); u = lambda x: x / np.sqrt((x ** 2).mean()); slow = u(w(8, lambda f: (f > .15) * (f < 1.3))) * .16 + 1
    x = u(w(1, lambda f: hp(f, 45) * lp(f, 170))) * .55 + u(w(2, lambda f: hp(f, 420) * lp(f, 1500) * peak(f, 900, 2, 5))) * .60 * slow + u(w(3, lambda f: hp(f, 1500, 1) * lp(f, 4200))) * .20 * slow[::-1]; save("road", limit(level(x, SR, LOOP_DB)), out=out)


def bumps(out=OUT):
    """Wybój: dobicie resorów, blacha budy i parę luźnych gratów, które podskoczyły."""
    for i, name in enumerate(("bump_a", "bump_b", "bump_c")):
        r = np.random.default_rng(60 + i); x = np.zeros(int(.85 * SR)); d = (1, .9, 1.12)[i]
        put(x, modes(.5, ((49 * d, .09, 1.0), (83 * d, .07, .8), (142 * d, .045, .5)), i), 0, 1); put(x, puff(.12, 90, 900, .002, .025, i), 0, .55); put(x, modes(.5, ((214 * d, .06, .5), (347 * d, .05, .4), (521 * d, .035, .25)), 20 + i), .012, .55)
        put(x, modes(.4, ((56 * d, .06, .8), (97 * d, .045, .5)), 40 + i), r.uniform(.15, .20), .42)          # druga oś
        for k in range(r.integers(5, 9)):
            f = r.uniform(700, 2300); put(x, modes(.09, ((f, r.uniform(.008, .022), 1), (f * 1.47, .008, .5), (f * .53, .012, .4)), 100 + k), .05 + r.uniform(0, .42), r.uniform(.03, .11))
        hit(name, x, out)


def whine(out=OUT):
    """Przekładnia o prostych zębach (wsteczny i jedynka): czysty, lekko chropowaty ton. Pętla 2 s, 400 Hz."""
    n = 2 * SR; t = np.arange(n) / SR; wow = .004 * np.sin(2 * np.pi * 3 * t) * 400 / 3; ph = 2 * np.pi * 400 * t + wow; r = 1 + .22 * np.sin(2 * np.pi * 25 * t) + .10 * np.sin(2 * np.pi * 50 * t + 1); save("whine", level(sum(np.sin(ph * k + k * k) * a for k, a in ((1, 1), (2, .42), (3, .2), (4, .07))) * r, SR, LOOP_DB), out=out)


if __name__ == "__main__":
    where = sys.argv[1] if len(sys.argv) > 1 else OUT
    for job in (bands, drivetrain, starter, road, bumps, whine):
        job(where)
