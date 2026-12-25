"""Półautomat do tekstur z darmowej aplikacji Gemini (listy: tekstury/*.md).

Kopiuje kolejny prompt do schowka, czeka na obraz w folderze Pobrane, zapisuje go pod właściwą nazwą
w nowe_assety/gemini/ i przechodzi dalej. Zrobione pliki pomija, więc można przerwać i wrócić później.

    python tools/textures/gemini.py            wszystko, w polecanej kolejności grup
    python tools/textures/gemini.py A B        tylko wybrane grupy
    python tools/textures/gemini.py --lista    co jest zrobione
    --pobrane <folder>                         inny folder z pobranymi obrazami

Na stronie Gemini klikasz sam - skrypt nie loguje się i niczego tam nie wysyła.
"""
import argparse
import ctypes
import msvcrt
import os
import re
import shutil
import subprocess
import sys
import time
import webbrowser
import winreg
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
LISTS = sorted((ROOT / "tekstury").glob("0*.md"))   # grupy z dalszych plików mają numer pliku z przodu: 2A, 3A
OUT = ROOT / "nowe_assety" / "gemini"
REJECTED = OUT / "odrzucone"
ORDER = "ABECFGHDI"
EXT = {".png", ".jpg", ".jpeg", ".webp"}
HELP = "[P] pomiń   [C] cofnij poprzedni   [K] kopiuj prompt jeszcze raz   [Q] koniec"


def load():
    """[{group, nr, file, use, ratio, prompt}] z pliku listy."""
    out, group = [], ""
    pat = re.compile(r"^## ([A-Z])\. [^\n]*$|^### (\d+)\. `([^`]+)` - ([^\n]*) \((\d+:\d+)\)\n+```text\n(.*?)\n```", re.M | re.S)
    for no, path in enumerate(LISTS, 1):
        for m in pat.finditer(path.read_text(encoding="utf-8").replace("\r\n", "\n")):
            if m[1]:
                group = (str(no) if no > 1 else "") + m[1]
                continue
            out.append({"group": group, "nr": int(m[2]), "file": m[3], "use": m[4], "ratio": m[5], "prompt": m[6]})
    return sorted(out, key=lambda t: (len(t["group"]), ORDER.find(t["group"]) % 99, t["group"], t["nr"]))


def downloads():
    """Folder Pobrane (także przeniesiony na inny dysk)."""
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders") as k:
            return Path(os.path.expandvars(winreg.QueryValueEx(k, "{374DE290-123F-4565-9164-39C4925E467B}")[0]))
    except OSError:
        return Path.home() / "Downloads"


def copy(text):
    subprocess.run(["clip"], input=text.encode("ascii", "replace"), check=True)   # prompty są po angielsku


def snapshot(folder):
    out = {}
    for p in folder.iterdir():
        if p.suffix.lower() in EXT:
            try:
                s = p.stat()
                out[p] = (s.st_mtime_ns, s.st_size)
            except OSError:
                pass   # plik właśnie zniknął
    return out


def ready(p):
    """Obraz pobrany do końca? Zwraca rozmiar albo None."""
    try:
        with Image.open(p) as im:
            im.load()
            return im.size
    except Exception:   # niedokończony plik potrafi zgłosić różne błędy
        return None


def key():
    if not msvcrt.kbhit():
        return ""
    k = msvcrt.getwch()
    if k in "\x00\xe0":   # strzałki i klawisze F mają drugi znak
        msvcrt.getwch()
        return ""
    return "q" if k == "\x03" else k.lower()


def ask(question):
    print(question + " [T/N] ", end="", flush=True)
    while True:
        k = key()
        if k in ("t", "n", "q"):
            print(k.upper())
            return k == "t"
        time.sleep(0.05)


def unique(p):
    q, n = p, 2
    while q.exists():
        q = p.with_stem(f"{p.stem}_{n}")
        n += 1
    return q


def store(src, name):
    """Zapisuje jako PNG pod nazwą z listy; pobrany plik znika dopiero po udanym zapisie."""
    dst, tmp = OUT / name, OUT / (name + ".tmp")
    if src.suffix.lower() == ".png":
        shutil.copyfile(src, tmp)
    else:
        with Image.open(src) as im:
            im.save(tmp, "PNG")
    os.replace(tmp, dst)
    try:
        src.unlink()
    except OSError:
        print(f"   (nie mogę usunąć {src.name} z Pobranych - zostaje)")


def wait(folder, seen, item):
    """Czeka na nowy obraz albo klawisz: ('plik', ścieżka) / ('klawisz', litera)."""
    w, h = map(int, item["ratio"].split(":"))
    while True:
        k = key()
        if k in ("p", "c", "k", "q"):
            return "klawisz", k
        for p, sig in sorted(snapshot(folder).items(), key=lambda e: e[1][0]):
            if seen.get(p) == sig:
                continue
            size = ready(p)
            if size is None:
                continue   # jeszcze się pobiera
            seen[p] = sig
            if not p.name.lower().startswith("gemini") and not ask(f"   Nowy obraz: {p.name}. To ten?"):
                continue
            off = size[0] / size[1] / (w / h)
            if not 0.87 < off < 1.15 and not ask(f"   Obraz ma {size[0]}x{size[1]}, a miało być {item['ratio']}. Wziąć mimo to?"):
                print("   Zostawiam go w Pobranych. Poproś Gemini o inne proporcje i pobierz jeszcze raz.")
                continue
            return "plik", p
        time.sleep(0.4)


def status(items):
    for g in dict.fromkeys(t["group"] for t in items):
        rows = [t for t in items if t["group"] == g]
        if rows:
            done = [t for t in rows if (OUT / t["file"]).exists()]
            missing = ", ".join(t["file"] for t in rows if t not in done)
            print(f"{g}: {len(done)}/{len(rows)}" + (f"   brakuje: {missing}" if missing else "   komplet"))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description="Zbieranie tekstur z Gemini")
    ap.add_argument("grupy", nargs="*", type=str.upper)
    ap.add_argument("--lista", action="store_true")
    ap.add_argument("--pobrane", type=Path)
    ap.add_argument("--bez-przegladarki", action="store_true")
    a = ap.parse_args()
    items = load()
    if not items:
        sys.exit(f"Nie znalazłem promptów w {ROOT / 'tekstury'}")
    bad = set(a.grupy) - {t["group"] for t in items}
    if bad:
        sys.exit("Nie ma takiej grupy: " + ", ".join(sorted(bad)))
    if a.grupy:
        items = [t for t in items if t["group"] in a.grupy]
    if a.lista:
        return status(items)
    folder = a.pobrane or downloads()
    if not folder.is_dir():
        sys.exit(f"Nie ma folderu {folder} - podaj właściwy: --pobrane <folder>")
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").touch()   # surowych obrazów Godot nie importuje
    print(f"Zapisuję do: {OUT}\nCzekam na obrazy w: {folder}")
    print("W Gemini: Ctrl+V, Enter, a potem pobierz obraz w pełnym rozmiarze. Reszta dzieje się sama.\n" + HELP)
    if not a.bez_przegladarki:
        webbrowser.open("https://gemini.google.com/app")
    seen = snapshot(folder)
    history = []
    i = 0
    while i < len(items):
        t = items[i]
        if (OUT / t["file"]).exists():
            i += 1
            continue
        left = sum(not (OUT / x["file"]).exists() for x in items)
        copy(t["prompt"])
        ctypes.windll.kernel32.SetConsoleTitleW(f"{t['file']} - zostało {left}")
        print(f"\n[{t['group']}] {t['nr']}. {t['file']} ({t['ratio']}) - {t['use']}   |   zostało {left}\n   Prompt jest w schowku.")
        while True:
            what, val = wait(folder, seen, t)
            if what == "plik":
                store(val, t["file"])
                history.append(i)
                print("   Zapisane.\a")
                i += 1
            elif val == "k":
                copy(t["prompt"])
                print("   Skopiowany jeszcze raz.")
                continue
            elif val == "p":
                print("   Pominięte (wróci przy następnym uruchomieniu).")
                i += 1
            elif val == "c":
                if not history:
                    print("   Nie ma czego cofnąć.")
                    continue
                i = history.pop()
                REJECTED.mkdir(exist_ok=True)
                old = OUT / items[i]["file"]
                if old.exists():
                    shutil.move(old, unique(REJECTED / old.name))
                print(f"   Cofnięte: {old.name} jest w folderze odrzucone.")
            else:
                print("\nKoniec na dziś. Uruchom ponownie, żeby zrobić resztę.")
                return status(items)
            break
    print("\nTo wszystko z tej listy.")
    status(items)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nPrzerwane. Zapisane obrazy zostają.")
