"""Polskie teksty gry -> angielskie. Mapa tools/lang/en.json: {"polski tekst": "angielski"} (dokładny napis z kodu, bez cudzysłowów);
klucz "plik.gd::polski tekst" działa tylko w tym pliku. Polska wersja zostaje w mapie, więc da się z niej kiedyś zrobić drugi język.
  python tools/lang/lang.py dump <plik.gd> [od] [ile]   - nieprzetłumaczone teksty z numerami
  python tools/lang/lang.py add <plik.gd> < linie       - "numer|tekst angielski", sprawdza {zmienne} i %s
  python tools/lang/lang.py apply                       - wstawia tłumaczenia do kodu
  python tools/lang/lang.py left                        - co zostało
  python tools/lang/lang.py pl                          - buduje polski słownik gry: assets/lang/pl.json (z mapy i pl_extra.json);
                                                          uruchom po każdej zmianie mapy. Nowy tekst: {"angielski": "polski"} w pl_extra.json"""
import collections
import glob
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
os.chdir(ROOT)
MAP = "tools/lang/en.json"
PL = re.compile("[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ]")
SKIP = "tools/lang/skip.json"          # napisy, które wyglądają na tekst, a nim nie są


def load(p):
    return json.load(open(p, encoding="utf8")) if os.path.exists(p) else {}


def strings(src):
    """[(początek, koniec, wiersz, treść)] napisów w kodzie GDScript, bez komentarzy."""
    out, i, n, line = [], 0, len(src), 1
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
        elif c == "#":
            while i < n and src[i] != "\n":
                i += 1
            continue
        elif c in "\"'":
            if src[i:i + 3] == c * 3:
                e = src.index(c * 3, i + 3) + 3
                line += src.count("\n", i, e)
                i = e
                continue
            j = i + 1
            while src[j] != c:
                j += 2 if src[j] == "\\" else 1
            out.append((i, j + 1, line, src[i + 1:j]))
            i = j
        i += 1
    return out


def looks(s):
    if s.startswith(("res://", "user://", "uid://")):
        return False
    if re.match(r"^[A-Za-z0-9_/*%]+$", s) and (re.search(r"[_/*]|[a-z][A-Z]|[A-Za-z]\d$", s) or s in ("Control", "Node", "Shell", "Model", "Label")):
        return False                                   # nazwy węzłów i animacji
    return bool(PL.search(s) or re.search(r"[A-Za-z]{2,}[,.!?:]* [A-Za-z(%{]", s) or re.match(r"^[A-Z][a-z]{2,}", s) or re.search(r"[A-Za-z][.!?…]$", s))


def files():
    return sorted(glob.glob("scripts/**/*.gd", recursive=True) + glob.glob("ui/**/*.gd", recursive=True))


def todo(path):
    """[(numer, wiersz, napis)]: numer = kolejność wśród napisów pliku, stała, dopóki plik się nie zmieni."""
    en, skip = load(MAP), load(SKIP)
    base, seen, out = os.path.basename(path), set(), []
    for k, (a, b, line, s) in enumerate(strings(open(path, encoding="utf8").read())):
        if s in seen or not looks(s) or s in en or base + "::" + s in en or s in skip or base + "::" + s in skip or s in VALUES:
            continue
        seen.add(s)
        out.append((k, line, s))
    return out


VALUES = set(load(MAP).values())


def marks(s):
    s = s.replace("%%", "")
    return re.findall(r"%[-+0-9.*]*[a-zA-Z]", s), sorted(re.findall(r"\{[a-z_0-9]+\}", re.sub(r"\{[A-Z]\w+\}", lambda m: m.group(0).lower(), s)))


def add_many(text):
    """Wiele plików naraz: wiersz "=== plik.gd", pod nim linie jak w add; "none" = reszta pliku to nie teksty."""
    global VALUES
    for part in re.split(r"^=== ", text, flags=re.M)[1:]:
        path, rows = part.split("\n", 1)
        rest = re.search(r"^none$", rows, flags=re.M)
        add(path.strip(), re.sub(r"^none$", "", rows, flags=re.M))
        if rest:
            skip = load(SKIP)
            for _, _, t in todo(path.strip()):
                skip[os.path.basename(path.strip()) + "::" + t] = 1
            json.dump(skip, open(SKIP, "w", encoding="utf8"), ensure_ascii=False, indent=0)
        left = todo(path.strip())
        if left:
            print("ZOSTAŁO", path.strip(), [t for _, _, t in left])


def add(path, text=None):
    all_ = strings(open(path, encoding="utf8").read())
    en, skip = load(MAP), load(SKIP)
    base, bad, n = os.path.basename(path), 0, 0
    for row in (sys.stdin.read() if text is None else text).split("\n"):
        if not row.strip():
            continue
        num, eng = row.split("|", 1)
        only = num.startswith("=")                     # "=12|..." tylko w tym pliku
        pl = all_[int(num.strip("= "))][3]
        if eng.strip() == "-":                        # to nie jest tekst dla gracza
            skip[base + "::" + pl] = 1
            continue
        eng = re.sub(r'(?<!\\)"', '\\"', eng.strip())
        eng = pl[:len(pl) - len(pl.lstrip(" "))] + eng + (pl[len(pl.rstrip(" ")):] if pl.strip() else "")
        a, b = marks(pl), marks(eng)
        if a[0] != b[0] or set(a[1]) != set(b[1]):
            bad += 1
            print("ZMIENNE", num, "|", pl, "|", eng)
        key = base + "::" + pl if only or (pl in en and en[pl] != eng) else pl
        en[key] = eng
        n += 1
    json.dump(en, open(MAP, "w", encoding="utf8"), ensure_ascii=False, indent=0)
    json.dump(skip, open(SKIP, "w", encoding="utf8"), ensure_ascii=False, indent=0)
    print("dodane", n, "złe zmienne", bad, "zostało", len(todo(path)), os.path.basename(path))


def swap(path, en):
    src = open(path, encoding="utf8").read()
    base, out, at, n = os.path.basename(path), [], 0, 0
    for a, b, _, s in strings(src):
        t = en.get(base + "::" + s, en.get(s))
        if t is None or t == s:
            continue
        q = src[a]
        out += [src[at:a], q, t if q == '"' else t.replace('\\"', '"').replace("'", "\\'"), q]
        at = b
        n += 1
    if n:
        open(path, "w", encoding="utf8").write("".join(out) + src[at:])
    return n


PROPS = ("display_name", "mission_title", "mission_text", "mission_client_name", "say", "text", "label_closed", "label_open", "item_name")


def swap_data(en):
    """Teksty w scenach (właściwości z PROPS) i tytuły piosenek - ta sama mapa."""
    n = 0
    for p in glob.glob("scenes/**/*.tscn", recursive=True):
        src = open(p, encoding="utf8").read()

        def line(m):
            return m.group(1) + re.sub(r'"((?:[^"\\]|\\.)*)"', lambda t: '"%s"' % en.get(t.group(1), t.group(1)), m.group(2))
        out = re.sub(r"^((?:%s) = )(.*)$" % "|".join(PROPS), line, src, flags=re.M)
        if out != src:
            n += 1
            open(p, "w", encoding="utf8").write(out)
    p = "assets/audio/minigry/piosenki.json"
    src = open(p, encoding="utf8").read()
    out = re.sub(r'"title":\s*"([^"]*)"', lambda t: '"title":"%s"' % en.get(json.loads('"%s"' % t.group(1)), t.group(1)), src)
    if out != src:
        n += 1
        open(p, "w", encoding="utf8").write(out)
    return n


def raw(s):
    """Napis z kodu -> taki, jaki widzi gracz."""
    return s.replace('\\"', '"').replace("\\'", "'").replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


MARK = re.compile(r"\$?(?:%[-+0-9.]*[a-zA-Z]|\{[A-Za-z_0-9]+\})(?: zł)?|%%")
NUM = "([-−+]?(?:[\ue100-\ue1ff]|\\$?\\d[\\d,.]*))"


def template(en, pl):
    """[wyrażenie na angielski tekst, polski z {0}, {1}..., najdłuższy stały kawałek, ile liter jest stałych]"""
    en, pl = en.replace("%%", "\uf000"), pl.replace("%%", "\uf000")
    rx, names, lits, at = "", [], [], 0
    for m in MARK.finditer(en):
        lits.append(en[at:m.start()])
        rx += re.escape(lits[-1])
        t = m.group(0).lstrip("$").replace(" zł", "")
        names.append(t)
        if t[0] == "{":
            rx += "([^!?\\n]{0,70}?)" if t in ("{name}", "{firma}", "{rival}", "{kto}") else "([^.!?\\n]{0,90}?)"
        else:
            rx += NUM if t[-1] in "dfi" else "(.*?)"
        at = m.end()
    lits.append(en[at:])
    rx += re.escape(lits[-1])
    used, out, at = set(), "", 0
    for m in MARK.finditer(pl):
        t = m.group(0).lstrip("$").replace(" zł", "")
        zl = " zł" if m.group(0).endswith(" zł") else ""
        if t[0] == "{":
            k = next((i for i, n in enumerate(names) if n == t), None)
            if k is None:
                k = next((i for i, n in enumerate(names) if n.lower() == t.lower() or n.startswith("{n_") and t == "{n}"), None)
        else:
            k = next((i for i in range(len(names)) if i not in used and names[i][0] == "%"), None)
        if k is None:
            return None
        used.add(k)
        money = re.findall(MARK, en)[k].startswith("$")
        mark = "{m%d}" % k if names[k] == "{n_throw}" else "{%d}" % k
        if t[0] == "{" and t[1].isupper():
            mark = "{C%d}" % k
        out += pl[at:m.start()] + mark + ("" if money else zl)
        at = m.end()
    out += pl[at:]
    lits = [x.replace("\uf000", "%") for x in lits]
    return ["^" + rx.replace("\uf000", "%") + "$", out.replace("\uf000", "%"), max(lits, key=len), sum(len(re.findall(r"\w", x)) for x in lits)]


def build_pl():
    extra = load("tools/lang/pl_extra.json")
    voc = extra.pop("@vocative")
    pairs = {}
    for k, v in load(MAP).items():
        only = ".gd::" in k
        k = k.split("::", 1)[1] if only else k
        en, pl = raw(v), raw(k)
        if en not in pairs or (not only and pairs[en][1]):
            pairs[en] = (pl, only)
    pairs = {k: v[0] for k, v in pairs.items()}
    # "Vehicles (engines, horns)" panel ustawień rozcina na nazwę i dopisek
    for _, _, _, s in strings(open("scripts/core/settings.gd", encoding="utf8").read()):
        a, b = re.match(r"^(.+?) \((.+)\)$", s), re.match(r"^(.+?) \((.+)\)$", pairs.get(s, ""))
        if a and b:
            for i in (1, 2):
                pairs.setdefault(a.group(i), b.group(i))
    # napis rozbity w kodzie na kawałki ("..." + "...") gracz widzi jako jeden
    for p in files():
        src = open(p, encoding="utf8").read()
        run, base = [], os.path.basename(p)
        for a, b, _, s in strings(src) + [(len(src), len(src), 0, "")]:
            if run and not re.fullmatch(r"[\s\\+(]*\+[\s\\(]*", src[run[-1][1]:a]):
                if len(run) > 1:
                    pl = [pairs.get(raw(x[2])) for x in run]
                    if None not in pl:
                        pairs.setdefault("".join(raw(x[2]) for x in run), "".join(pl))
                run = []
            run.append((a, b, s))
    for en, pl in list(pairs.items()):
        if en != en.strip() and en.strip():
            pairs.setdefault(en.strip(), pl.strip())
    pairs.update(extra)
    exact, temps, bad = {}, [], []
    for en, pl in pairs.items():
        if not re.search(r"\w", en):
            continue
        if MARK.search(en) and not (set(MARK.findall(en)) == {"%%"}):
            forms = [en]
            if "{rzecz}" in en or "{item}" in en:
                forms = [re.sub(r"\b([Aa]) (\{(?:rzecz|item)\})", lambda m: m.group(1) + "\uf001 " + m.group(2), en)]
            if "{rzecz}" in en:                        # kwestia konkurencji bez nazwy rzeczy (RivalLines.pick)
                forms.append(None)
            for f in forms:
                if f is None:
                    e = re.sub(r"\b(the|that|a|our) \{rzecz\}", "that", en)
                    e = re.sub(r"\b(The|That|A|Our) \{rzecz\}", "That", e).replace("{rzecz}", "that")
                    p = pl.replace("{rzecz}", "to")
                    if not MARK.search(e):
                        exact[e[:1].upper() + e[1:]] = p[:1].upper() + p[1:]
                        continue
                    t = template(e, p)
                else:
                    t = template(f, pl)
                if t is None:
                    bad.append((en, pl))
                    continue
                t[0], t[2] = t[0].replace("\uf001", "n?"), max(t[2].split("\uf001"), key=len)
                if t[3] >= 2:
                    temps.append(t)
        else:
            exact[en.replace("%%", "%")] = pl.replace("%%", "%")
    temps.sort(key=lambda t: -t[3])
    os.makedirs("assets/lang", exist_ok=True)
    json.dump({"exact": exact, "templates": temps, "vocative": voc}, open("assets/lang/pl.json", "w", encoding="utf8"),
              ensure_ascii=False, indent=0, sort_keys=False)
    print("teksty", len(exact), "wzory", len(temps), "bez pary", len(bad))
    for b in bad:
        print("  ", b)


if __name__ == "__main__":
    what = sys.argv[1]
    if what == "dump":
        rows = todo(sys.argv[2])
        src = open(sys.argv[2], encoding="utf8").read().split("\n")
        lo = int(sys.argv[3]) if len(sys.argv) > 3 else 0
        cnt = int(sys.argv[4]) if len(sys.argv) > 4 else 10 ** 9
        last = -1
        for k, line, s in rows[lo:lo + cnt]:
            if line != last:
                lead = re.split(r"[\"']", src[line - 1].strip(), maxsplit=2)
                tag = src[line - 1].strip()
                m = re.match(r"^(func \w+|const \w+|\"[\w:]+\":|\w+ =|\[?\{?\"\w+\": ?)", tag)
                if m and not m.group(0).startswith(("func", "const")) or m: print("@" + m.group(0).strip("[{ "))
                last = line
            print("%d|%s" % (k, s))
        print("---", len(rows))
    elif what == "many":
        add_many(sys.stdin.read())
    elif what == "add":
        add(sys.argv[2])
    elif what == "none":                               # reszta pliku to nie są teksty
        skip = load(SKIP)
        for k, _, t in todo(sys.argv[2]):
            skip[os.path.basename(sys.argv[2]) + "::" + t] = 1
            print("-", t)
        json.dump(skip, open(SKIP, "w", encoding="utf8"), ensure_ascii=False, indent=0)
    elif what == "apply":
        en = load(MAP)
        total = sum(swap(p, en) for p in (sys.argv[2:] or files()))
        print("wstawione", total, "sceny", swap_data(en) if len(sys.argv) == 2 else 0)
    elif what == "pl":
        build_pl()
    elif what == "left":
        c = collections.Counter({p: len(todo(p)) for p in files()})
        print(sum(c.values()))
        for p, n in c.most_common(int(sys.argv[2]) if len(sys.argv) > 2 else 400):
            if n:
                print(n, p)
