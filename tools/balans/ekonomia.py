"""Symulacja pieniędzy firmy do spłaty kredytu: ile zostaje na zakupy i kto bankrutuje przy danych ratach.

    godot --headless --path . res://tools/preview/economy_dump.tscn -- oferty.json 7000 60 1 2 3 4 5 6 7 8 9 10     (kilka minut; można rozdzielić rangi na kilka plików)
    python3 tools/balans/ekonomia.py oferty.json [oferty2.json ...] [--raty 10000,15000,20000,25000,30000] [--dni 3] [--renoma 0.04] [--kariery 3000]
Założenia (do sprawdzenia w grze): ekipa dostaje średnio `czesc` pełnej stawki (zakłady, numery i fuchy mogą dać ponad 1), każde zlecenie +-18%, trudne i VIP wychodzą gorzej (HARDER).
Najlepiej płatne bierze w 40% przypadków, poza tym co popadnie. Zakupy (ZAPAS): na dzień przed ratą ekipa ma ją już na koncie, wcześniej
liczy na tę część zwykłego zarobku; reszta idzie na części i sprzęt. Jest jedno odroczenie raty. Bez kasyna, nocnych robót, fantów i polisy.
"""
import json
import random
import statistics as st
import sys

JOB, STAR = (10, 14, 18, 24), (0, 0, 0, 1, 3, 5)
HARDER = (.04, 0, -.08, -.14)
ZAPAS = .5
TEAMS = (("słaba", .60, 2.0, .7), ("przeciętna", .75, 3.2, 1.2), ("dobra", .90, 4.0, 1.6), ("świetna", 1.10, 4.6, 2.6))


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


DNI = int(arg("--dni", 3))            # co ile dni rata


def load():
    files = [a for a in sys.argv[1:] if a.endswith(".json")]; data = json.load(open(files[0]))
    for f in files[1:]:
        data["days"].update(json.load(open(f))["days"])
    return data


STEP = float(arg("--renoma", -1))       # o ile z każdą rangą rosną stawki za łatwe i średnie zlecenia (-1 = jak w grze)


def bonus(rk, lvl):
    return 1 + STEP * (rk - 1) if lvl < 2 else 1


def career(d, team, rates, r, spend):
    """Jedna kariera: (rata, na której padła, albo 0; [wydane, stan konta, ranga, dochód] po kolejnych ratach; czy odraczała)."""
    _, part, stars, dares = team; need = d["need"]; rank = lambda x: sum(x >= n for n in need)
    money, ren, spent, seen, usual, late = float(d["start"]), 0.0, 0.0, set(), 2600 * part, False; out = [[], [], [], []]
    for k, rate in enumerate(rates):
        inc, day, due = 0.0, 0, rate
        while day < DNI or (day == DNI and money < due and not late):
            if day == DNI:                                      # brakuje: odroczenie o dzień za 10%, raz na firmę
                late = True; due = rate * 1.1
            day += 1; rk = rank(ren); offers = list(r.choice(d["days"][str(rk)]))
            for j in range(3):
                ok = [o for o in offers if (o[1] < 3 or (rk >= 3 and stars >= 4)) and not (o[2] and r.random() < .4)] or offers
                ok.sort(key=lambda o: -o[0] * bonus(rk, o[1])); o = ok[0] if len(ok) == 1 or r.random() < .4 else r.choice(ok); offers.remove(o)
                if len(offers) > 1 and rk >= 2 and r.random() < .5:
                    offers.remove(r.choice(offers))
                share = min(max(r.gauss(part + HARDER[min(o[1], 3)], .18), 0), 1.35); pay = o[0] * bonus(rk, o[1]) * share; before = rank(ren)
                ren += JOB[min(o[1], 3)] * min(share, 1) + STAR[min(max(round(r.gauss(stars, .7)), 0), 5)] + dares + (5 if o[3] not in seen else 0); seen.add(o[3])
                pay += sum(200 * n for n in range(before + 1, rank(ren) + 1)); money += pay; inc += pay; usual += (pay - usual) * .15
                if spend and day <= DNI:
                    left = DNI * 3 - (day - 1) * 3 - j - 1; keep = rate - max(left - 3, 0) * usual * ZAPAS
                    if k + 1 < len(rates):                      # i żeby następna rata też była w zasięgu
                        keep = max(keep, rate + rates[k + 1] - (left + DNI * 3 - 3) * usual * .75)
                    free = max(money - max(keep, 300), 0); money -= free; spent += free
        money -= due
        if money < 0:
            return k + 1, out, late
        for lst, v in zip(out, (spent, money, rank(ren), inc)):
            lst.append(v)
    return 0, out, late


def main():
    global STEP
    d = load(); STEP = STEP if STEP >= 0 else d.get("step", 0.0); rates = [int(x) for x in arg("--raty", ",".join(map(str, d["rates"]))).split(",")]; n = int(arg("--kariery", 3000)); med = lambda v: round(st.median(v), -2) if v else 0
    gear = [g for g in d["gear"].values() if g[2] == 0]; parts = d["parts"].items()
    top = sum(l[0] for _, p in parts if p["tiered"] for l in p["levels"]); look = sum(l[0] for _, p in parts if not p["tiered"] for l in p["levels"] if not l[2])
    print("raty", rates, "razem", sum(rates)); print("części ze stopniami (wszystkie stopnie): %d, wygląd i reszta: %d, sprzęt na stałe: %d" % (top, look, sum(g[0] for g in gear)))
    for team in TEAMS:
        for spend in (False, True):
            r = random.Random(5); runs = [career(d, team, rates, r, spend) for _ in range(n)]; alive = [o for f, o, _ in runs if f == 0]
            print("%-11s %-10s przeżywa %3d%%  pada na racie %s, odracza %d%%" % (team[0], "wydaje" if spend else "oszczędza", 100 * len(alive) / n, [round(100 * sum(f == k for f, _, _ in runs) / n) for k in range(1, len(rates) + 1)], 100 * sum(l for _, _, l in runs) / n))
            for name, i in (("wydane", 0), ("na koncie", 1), ("ranga", 2), ("dochód", 3)):
                if (i or spend) and not (i in (2, 3) and spend):
                    print("            %-9s po ratach:" % name, [med([o[i][k] for _, o, _ in runs if len(o[i]) > k]) if i != 2 else st.median([o[i][k] for _, o, _ in runs if len(o[i]) > k] or [0]) for k in range(len(rates))])


if __name__ == "__main__":
    main()
