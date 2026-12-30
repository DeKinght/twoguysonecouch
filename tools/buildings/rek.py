"""Rekwizyty domów jako osobne, malowane modele (tools/furniture/paint.py) zamiast gołych brył w siatce domu.

    with rek(g, "stolik") as q:          # q rysuje jak g, w tych samych współrzędnych
        O.card_table(q, -4.02, .86, y)

Kolizje i lampy trafiają do domu. Plik: assets/models/meble/rek_<nazwa>.glb. Zmieniony kształt zapisuje się na surowo i czeka na
`python tools/furniture/paint.py --czekajace`; niezmieniony zostaje pomalowany.
"""
import contextlib
import json
import os
import struct
import sys

MEBLE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "furniture")
sys.path.append(MEBLE)
DIR = "assets/models/meble/"


def painted_from(path):
    """Skrót surowego pliku, z którego powstał pomalowany model."""
    if not os.path.exists(path):
        return None
    raw = open(path, "rb").read(); return json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])["asset"].get("extras", {}).get("raw")


_MOD = []


def _build():
    """tools/furniture/build.py (w tools/buildings też jest build.py, więc po ścieżce)."""
    if not _MOD:
        import importlib.util
        sp = importlib.util.spec_from_file_location("meble_build", os.path.join(MEBLE, "build.py")); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); _MOD.append(m)
    return _MOD[0]


def keep_raw(path):
    """Zostaje w zwykłych materiałach domu (liście: setki drobnych wysepek na jednym obrazie wyszłyby rozmyte)."""
    from paint import DONE, stamp
    raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; doc = json.loads(raw[20:20 + n]); doc["asset"].update(generator=DONE, extras={"raw": stamp(raw)}); js = json.dumps(doc, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); rest = raw[20 + n:]
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 20 + len(js) + len(rest)) + struct.pack("<II", len(js), 0x4E4F534A) + js + rest)


DRY = False       # True = bez zapisywania plików (missions.py --dachy)


@contextlib.contextmanager
def rek(g, name, paint=True, shadow=True):
    build = _build()
    n = "rek_" + name; q = build.M(n); yield q
    g.boxes += q.boxes; g.lamps += q.lamps
    g.rek = getattr(g, "rek", []) + [[tuple(p[:3]) for p in v] for v in [*q.mat.values(), *q.tri.values()] if len(v)]          # żeby obrazy i półki ich nie zasłaniały (dresskit.Dress)
    if DRY:
        return
    q.scale_uv(); tmp = DIR + "_" + n + ".glb"; q.write(tmp); path = DIR + n + ".glb"
    from paint import stamp
    if stamp(open(tmp, "rb").read()) == painted_from(path):
        os.remove(tmp)
    else:
        os.replace(tmp, path)
        if paint:
            print("  do pomalowania:", path)
        else:
            keep_raw(path)
    from walkin import glb_bottom
    if not shadow:
        g.plain.add("Rek" + name.title().replace("_", ""))
    g.prop("Rek" + name.title().replace("_", ""), "res://" + path, 0, glb_bottom("res://" + path), 0, 0, 1, False)


def zab(name, fn):
    """Ruchoma część (assets/models/zlecenia/zab_<nazwa>.glb) rysowana przez fn(g). Zwraca ścieżkę, jeśli kształt się zmienił i trzeba ją pomalować."""
    from paint import stamp
    path = f"assets/models/zlecenia/zab_{name}.glb"; q = _build().M("zab_" + name); fn(q); q.scale_uv(); tmp = path + ".tmp"; q.write(tmp)
    if stamp(open(tmp, "rb").read()) == painted_from(path):
        os.remove(tmp); return None
    os.replace(tmp, path); return path


def zab_all(parts, only=()):
    """Buduje ruchome części z listy {nazwa: funkcja} i od razu maluje te, które się zmieniły (python tools/buildings/<klocki>.py [nazwa ...])."""
    from multiprocessing import Pool
    import paint
    todo = [p for n, fn in parts.items() if not only or n in only for p in [zab(n, fn)] if p]; print(len(todo), "do pomalowania:", *todo, flush=True)
    with Pool(3, maxtasksperchild=1) as pool:
        pool.starmap(paint.paint, [(p, paint.res_of(p)) for p in todo], 1)
