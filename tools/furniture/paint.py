"""Malowanie modeli: z gładkich brył robi rzecz jak z nowe_assety. Wynik zastępuje plik .glb.

    python tools/furniture/paint.py <plik.glb> [...]
    python tools/furniture/paint.py --czekajace            wszystkie meble i rekwizyty, które są jeszcze surowe
potrzebne: pip install bpy pillow numpy (Blender jako moduł)

1. kształt: gęstsza siatka, lekko krzywe płaszczyzny, każda deska / część odrobinę inaczej ustawiona;
2. jeden wypalony obraz na model: kolor materiałów + cień w szczelinach, przetarte krawędzie, brud od dołu, pociągnięcia pędzla;
3. mapa normalnych z zaokrąglonymi krawędziami.
Naklejki, szkło i rzeczy świecące zostają osobno (KEEP). Obrazy: assets/textures/malowane/<nazwa>.jpg i <nazwa>_n.jpg.
"""
import hashlib
import json
import math
import os
import re
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "textures"), os.path.join(HERE, "..", "buildings")]
import interiors as I  # noqa: E402

OUT = os.path.join(ROOT, "assets/textures/malowane")
KEEP = set(I.ATLASES) | {"bursztyn", "bl_blekitna_woda", "sloik", "lod", "bryla", "szyba", "woda", "odblask", "neon", "swiatlo", "neon_cyjan", "neon_fiolet", "neon_zolty", "sluz_ogien", "lustro", "klosz", "abazur", "bryla_lodu", "folia_stretch", "szron_szyba", "piwo", "lampion"}
SOFT = ("tk_", "sk_", "mamut", "sluz", "ryba", "szynka", "mieso", "salami", "kosc", "tkanina", "wosk", "pistacja", "czekolada", "bl_biala_oko", "futro", "szron", "satyna", "guma", "papier", "sznur", "dzianina", "juta", "czarny", "bl_czarna", "zeliwo")      # bez przetarć do gołego
DONE = "tools/furniture/paint.py"
VERSION = "4"                    # podbić po zmianie malowania: wtedy rekwizyty domów malują się od nowa
BIG = {**dict.fromkeys("rek_kas_klatka rek_kas_bar rek_kas_regal_bar rek_kas_markiza rek_kas_szyld_nazwa rek_kas_zaslona_hol".split(), 2048), **dict.fromkeys("rek_kam_komorka rek_fab_helena rek_fab_linia rek_zlom_tron rek_zlom_gora_a rek_zlom_gora_b rek_zlom_zgniatarka zab_wrak_cegly zab_zuraw rek_bab_szafa rek_bab_piec rek_bab_szalik rek_bab_wanna rek_tes_polka rek_tes_kotlety".split(), 2048), **dict.fromkeys("rek_dwor_regal_a rek_dwor_regal_b rek_dwor_regal_c rek_dwor_loze rek_dwor_kominek rek_dwor_agentka rek_dwor_biurko zab_regal".split(), 2048), "rek_pog_lawy_a": 2048, "rek_pog_lawy_b": 2048, "rek_pog_sklepik": 2048, "rek_pog_bufet": 2048, "rek_pog_nagrobki": 2048, "rek_willa_roze": 2048, "rek_willa_odrzutowiec": 2048, "rek_willa_donice_front": 2048, "rek_willa_donice_basen": 2048, "rek_willa_bugenwilla": 2048, "rek_gym_chwyty": 2048, "rek_gym_szafki": 2048, "rek_gym_sauna": 2048, "rek_gym_ring": 2048, "rek_gym_bar": 2048, "rek_klub_bar": 2048, "rek_klub_flaszki": 2048, "rek_klub_szatnia": 2048, "rek_galeria_krytycy": 2048, "rek_galeria_sklepik": 2048, "rek_zszywacz_szyld": 2048, "rek_startup_flota": 2048, "rek_kapsuly": 2048, "rek_kontener_owoce": 2048, "rek_kontener_misie": 2048, "rek_regal_port": 2048, "rek_regal_mroz": 2048, "rek_paleta_folia": 2048}            # duże rzeczy: większy obraz
WOB = {"rek_kas_waga": 0, "rek_kas_waga_klapa": 0, "rek_kas_waga_tarcza": 0, "rek_kas_waga_wskazowka": 0, "rek_kas_klatka": 0.3, "rek_kas_bar": 0.3, "rek_kas_regal_bar": 0.3, "rek_kas_markiza": 0.1, "rek_kas_szyld_nazwa": 0.1, "rek_kas_szyld_pion": 0.15, "rek_kas_obraz_kanapa": 0.3, "rek_kas_klatka_fantow": 0, "rek_kas_tablica_wieczoru": 0.3, "rek_kas_tablica_jackpot": 0.15, "rek_kas_tablica_kredowa": 0.4, "rek_kas_zaslona": 0.2, "rek_kas_zaslona_hol": 0.2, "rek_kas_zyrandol": 0.3, "rek_kas_zyrandol_hol": 0.2, "rek_kas_podest": 0.15, "rek_kas_wentylator": 0.1, "rek_kas_wentylator_lopaty": 0, "rek_kas_kinkiet": 0.3, "rek_kas_wycieraczka": 0, "rek_kas_sznur": 0.3, "rek_kas_slupek": 0.3, "rek_kas_lampa_stol": 0.2, "rek_kas_lampa_blacha": 0.3, "rek_kas_lampion": 0.2, "rek_kas_szczur": 0.3, "rek_kas_krzeslo": 0.5, "rek_kas_hoker": 0.4, "rek_kas_stolik": 0.4, "rek_kas_piec": 0.6, "rek_kas_monety": 0.4, "rek_kas_drzewko": 0.4, "rek_kas_palma": 0.3, "rek_kas_kanapa": 0.6, "rek_kas_portret_zalozyciel": 0.4, "rek_kas_portret_ochrona": 0.4, "rek_kas_portret_legenda": 0.4, "rek_kas_portret_krol": 0.4, "rek_kas_portret_kaczka": 0.4, "rek_kas_gablota_kolo": 0.15, "rek_kas_gablota_winda": 0.15, "rek_kas_gablota_ruletka": 0.15, "rek_kas_tabliczka_gora": 0.3, "rek_kas_tabliczka_dol": 0.3, **{f"rek_kam_polpietro{i}": .15 for i in range(4)}, **{f"zab_sasiad_{q}": .2 for q in ("skora", "dab", "dzieci")}, "rek_kam_wysiegnik": .1, "zab_kosz_linowy": .1, "zab_kosz_klapa": .1, "zab_lancuch": 0, "rek_blok_klatka": 0, "rek_fab_podnosnik": .1, "rek_fab_popiersie": .2, "zab_platforma": .1, "zab_stempel": .1, "zab_surowka": 0, "zab_tlok": 0, "zab_manometr": 0, "zab_szlaban": 0, "rek_zlom_zgniatarka": .3, "rek_zlom_zielsko": 0, "zab_zuraw": .1, "zab_lizak": .1, "zab_zuraw_wozek": .1, "rek_bab_piec": .5, "rek_bab_szafa": .5, "rek_bab_szalik": 0, "rek_tes_zegar": .2, "rek_tes_portrethol": .2, "rek_tes_portretsalon": .2, "rek_tes_polka": .4, **{f"rek_dwor_rama{i}": .35 for i in range(1, 8)}, "rek_dwor_regal_a": .5, "rek_dwor_regal_b": .5, "rek_dwor_regal_c": .5, "rek_dwor_kominek": .5, "rek_dwor_biurko": .6, "rek_dwor_mur": .4, "rek_dwor_organy": .5, "rek_dwor_wajcha": .3, "zab_regal": .3, "zab_stopien": .1, "zab_donikad": .4, "zab_kula": 0, "zab_karta": .1, "zab_plomien": 0, "zab_wajcha": .2, "zab_zuchwa": .2, "rek_pog_tablica": .2, "rek_pog_portret": .3, "rek_pog_stojaca": .4, "zab_wieko": .3, "zab_piszczalka": .2, "zab_piszczalka_b": .2, "zab_karawan": .4, "rek_pog_parking": .3, "rek_pog_nagrobki": .5, "rek_pog_mownica": .5, "rek_willa_telefon": .2, "rek_willa_boty": .3, "rek_willa_odrzutowiec": .4, "rek_willa_garderoba": .4, "rek_willa_umywalka_parter": .4, "rek_willa_umywalka_pietro": .4, "rek_willa_trampolina": .3, "zab_deska": .2, "rek_willa_pergola": .5, "rek_willa_litery": .4, "rek_gym_silomierz": .4, "rek_gym_szafki": .35, "rek_gym_wyspa": .35, "rek_gym_automat": .3, "rek_gym_lustra": .3, "rek_gym_umywalki": .5, "rek_gym_bar": .4, "rek_gym_ring": .4, "rek_gym_donikad": .3, "rek_gym_bieznia_a": .5, "rek_gym_bieznia_b": .5, "zab_szafka": .3, "zab_krazek": .2, "rek_gym_mydlo": .4, "rek_klub_bar": .3, "rek_klub_flaszki": .3, "rek_klub_combo": .3, "rek_klub_zal": .3, "rek_klub_szatnia": .5, "rek_klub_zaplecze": .5, "zab_oko": .15, "rek_galeria_krytycy": .5, "rek_galeria_lada": .5, "rek_galeria_mownica": .5, "rek_galeria_pralka": .5, "rek_galeria_sklepik": .4, "rek_startup_budka": .5, "rek_startup_recepcja": .4, "rek_startup_flota": .5, "rek_startup_ceobot": .5, "rek_kapsuly": .22, "rek_mikro_silownia": .5, "rek_mikro_widok": .5, "rek_mikro_szafka": .5, "wozek_szynek": .30, "mamut_w_lodzie": .40, "labedz_z_lodu": .55, "lodziarka": .45, "chlodziarka_klodka": .5, "maszyna_do_pisania": .4, "telewizor_plaski": .15, "neon_lajk": .2, "lustro_stojace": .3, "stol_bilardowy": .4, "rek_szafki_bhp": .40, "rek_sprezarka0": .5, "rek_sprezarka1": .5, "rek_kat_herbata": .6, "rek_regal_mroz": .6, "rek_regal_port": .6, "rek_paleta_folia": .7}      # ile krzywizny (1 = drewno, mniej = metal i szkło)
PAINT = """skrzynia_na_sztuke skrzynia_ciekaca skrzynia_tykajaca skrzynia_szczekajaca skrzynia_cicha beczka_zupa dywan_rulon maszyna_do_pisania chlodziarka_klodka
mamut_w_lodzie labedz_z_lodu wozek_szynek lodziarka skrzynka_ryb tort_lodowy wiadro_lodow pingwin_roman""".split()


def stamp(raw):
    """Skrót surowego modelu razem z wersją malowania."""
    return hashlib.sha1(raw + VERSION.encode()).hexdigest()


def painted_raw(path):
    """Skrót surowego pliku, z którego powstał pomalowany model (None = jeszcze surowy)."""
    raw = open(path, "rb").read(); return json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])["asset"].get("extras", {}).get("raw")


def wood(n):
    return n.startswith(("drewno", "podloga", "karton"))


def read(path):
    raw = open(path, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; doc = json.loads(raw[20:20 + n]); b = raw[28 + n:]
    def acc(i):
        a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        q = np.frombuffer(b, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)); return q.reshape(-1, w) if w > 1 else q
    P = []
    for ni, node in enumerate(doc["nodes"]):
        assert not {"rotation", "scale", "matrix", "children"} & set(node), node
        off = np.array(node.get("translation", (0, 0, 0)), float)
        for p in doc["meshes"][node["mesh"]]["primitives"] if "mesh" in node else []:
            t = p["attributes"]; ix = acc(p["indices"]).astype(int) if "indices" in p else np.arange(doc["accessors"][t["POSITION"]]["count"])
            P.append((doc["materials"][p["material"]], acc(t["POSITION"]).astype(float)[ix] + off, acc(t["NORMAL"]).astype(float)[ix], acc(t["TEXCOORD_0"]).astype(float)[ix] if "TEXCOORD_0" in t else np.zeros((len(ix), 2)), ni))
    return doc, P


def inside(p, t, n):
    """Czy punkt leży na trójkącie t (n = normalna płaszczyzny)."""
    e0, e1, w = t[1] - t[0], t[2] - t[0], p - t[0]; a, b, c, d, e = e0 @ e0, e0 @ e1, e1 @ e1, w @ e0, w @ e1; z = a * c - b * b
    if z < 1e-16 or abs(w @ n) > 4e-4:
        return False
    u, v = (c * d - b * e) / z, (a * e - b * d) / z; return u > -.01 and v > -.01 and u + v < 1.01


def noise(p, seed):
    """Gładki szum wektorowy z kilku fal (okres ~ 1), ok. -1..1."""
    r = np.random.default_rng(seed); o = np.zeros_like(p)
    for k in range(7):
        d = r.normal(size=3); d /= np.linalg.norm(d); f = r.uniform(1.2, 3.0); a = r.normal(size=3); o += np.sin(p @ d * f + r.uniform(0, 6.28))[:, None] * a / 3.2
    return np.clip(o, -1.4, 1.4)


def read_done(path):
    """Czy model czeka na malowanie (samo szkło nie czeka)."""
    doc = read(path)[0]; return doc["asset"].get("generator") != DONE and any(m["name"] not in KEEP for m in doc["materials"])


def family(name):
    """Modele, które muszą do siebie pasować (trumna, jej dół i wieko...), dostają tę samą krzywiznę."""
    for t in ("_dol", "_wieko", "_pusta", "_rybki"):
        if name.endswith(t):
            return name[:-len(t)]
    return name


def shape_of(path):
    """Początek i wielkość modelu oraz ile w nim krzywizny: drewno i tkanina dużo, metal i szkło mało."""
    doc, P = read(path); ref = doc["asset"].get("extras", {}).get("ref"); n = os.path.splitext(os.path.basename(path))[0]
    if ref:
        return np.array(ref[0]), ref[1], ref[2]
    B = [p for p in P if p[0]["name"] not in KEEP] or P; A = np.concatenate([p[1] for p in B]); lo, hi = A.min(0), A.max(0); area = lambda p: float(np.linalg.norm(np.cross(p[1][1::3] - p[1][::3], p[1][2::3] - p[1][::3]), axis=1).sum())
    soft = sum(area(p) for p in B if wood(p[0]["name"]) or p[0]["name"].startswith(SOFT)) / max(sum(map(area, B)), 1e-9); w = WOB.get(n, 1.0 if n in PAINT or n.startswith(("rek_", "zab_")) else .30 + .45 * soft); return lo, float(np.linalg.norm(hi - lo)), w


def imports(path, normal):
    """Obraz na kartę graficzną: skompresowany i z mniejszymi wersjami na odległość."""
    f = path + ".import"; t = open(f, encoding="utf8").read() if os.path.exists(f) else '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
    for k, v in (("compress/mode", 2), ("compress/high_quality", "false"), ("compress/normal_map", 1 if normal else 2), ("mipmaps/generate", "true"), ("detect_3d/compress_to", 0)):
        t = re.sub(rf"^{k}=.*$", f"{k}={v}", t, flags=re.M) if re.search(rf"^{k}=", t, re.M) else t.rstrip("\n") + f"\n{k}={v}\n"
    open(f, "w", encoding="utf8", newline="\n").write(t)


def paint(path, res=1024, wob=None):
    import bpy
    import bmesh
    from PIL import Image
    name = os.path.splitext(os.path.basename(path))[0]; doc, P = read(path)
    if doc["asset"].get("generator") == DONE:
        print(name, "już pomalowany - najpierw zbuduj od nowa"); return
    base = os.path.join(os.path.dirname(path), family(name) + ".glb"); base = base if os.path.exists(base) else path; sha = stamp(open(path, "rb").read()); seed = sum(map(ord, family(name)))
    bake = [p for p in P if p[0]["name"] not in KEEP]; keep = [p for p in P if p[0]["name"] in KEEP]
    if not bake:
        print(name, "- samo szkło albo naklejki, zostaje bez zmian: pomalowany"); return
    lo, size, w_ = shape_of(base); wob = w_ if wob is None else wob; worn = 1.0 if name in PAINT or name.startswith(("rek_", "zab_")) else .45; moving = any(n.get("name", "").startswith(("Szuflada", "Drzwiczki")) for n in doc["nodes"])
    H = float(max(p[1][:, 1].max() for p in bake) - lo[1]); amp = min(.0085, .0045 * size) * wob; per = max(.05, size * .20) if size < .8 else max(.16, size * .20)
    warp = lambda q: q + noise((q - lo) / per, seed) * amp * np.clip((q[:, 1:2] - lo[1]) / .03, 0, 1) ** .5         # spód zostaje płaski
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 14; sc.cycles.use_denoising = False
    mats, slot, obs, pieces = [], {}, [], 0
    for p in bake:
        if id(p[0]) not in slot:
            slot[id(p[0])] = len(mats); mats.append(p[0])
    for ni in sorted({p[4] for p in bake}):
        part = [p[:4] for p in bake if p[4] == ni]; off = np.array(doc["nodes"][ni].get("translation", (0, 0, 0)), float)
        bm = bmesh.new(); uv = bm.loops.layers.uv.new("skad")
        seen = {}                                                             # kartki z dwóch stron: zostaje jedna warstwa (materiał jest dwustronny)
        for q, (m, pos, nor, tx) in enumerate(part):
            T = pos.reshape(-1, 3, 3); cr = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); nn = cr / np.maximum(np.linalg.norm(cr, axis=1, keepdims=True), 1e-12); nn *= np.sign(np.einsum("ij,ij->i", nn, nor.reshape(-1, 3, 3).sum(1)))[:, None]; sg = np.array([1 if tuple(np.round(v, 2) + 0.0) > (0, 0, 0) else -1 for v in nn]); cen = T.mean(1); ok = np.ones(len(T), bool)
            for i in range(len(T)):
                k = (*np.round(nn[i] * sg[i], 2) + 0.0, round(float(cen[i] @ nn[i]) * sg[i], 3)); L_ = seen.setdefault(k, [])
                back = [t_ for s_, t_ in L_ if s_ != sg[i]]
                ok[i] = not back or not all(any(inside(cen[i] + (v - cen[i]) * .92, t_, nn[i]) for t_ in back) for v in T[i])          # tylko gdy cała leży na odwrotnej
                if ok[i]:
                    L_.append((sg[i], T[i]))
            ok = np.repeat(ok, 3); pos, nor, tx = pos[ok], nor[ok], tx[ok]
            key = np.round(pos, 5); un, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1); vs = [bm.verts.new(v) for v in un]
            for t in range(0, len(pos), 3):
                a = inv[t:t + 3]
                if len(set(a)) < 3:
                    continue
                c = np.cross(pos[t + 1] - pos[t], pos[t + 2] - pos[t]); o = (0, 1, 2) if c @ nor[t:t + 3].sum(0) >= 0 else (0, 2, 1)
                try:
                    f = bm.faces.new([vs[a[k]] for k in o])
                except ValueError:                                            # druga strona tej samej ścianki
                    continue
                f.material_index = slot[id(m)]; f.smooth = True
                for l, k in zip(f.loops, o):
                    l[uv].uv = (tx[t + k][0], 1 - tx[t + k][1])
        bmesh.ops.dissolve_limit(bm, angle_limit=.012, verts=bm.verts, edges=bm.edges, delimit={"MATERIAL", "UV"}); L = max(.055 if size > 1 else .015, size / 28)
        for _ in range(4):
            e = [q for q in bm.edges if q.calc_length() > L * 1.5]
            if not e:
                break
            bmesh.ops.subdivide_edges(bm, edges=e, cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.verts.ensure_lookup_table(); bm.verts.index_update(); X = np.array([v.co for v in bm.verts]); bm.normal_update(); N0 = np.array([v.normal for v in bm.verts]); lab = -np.ones(len(X), int); k = 0; rg = np.random.default_rng(seed)
        for v in bm.verts:                                                    # każda część osobno: odrobina obrotu i skali
            if lab[v.index] >= 0:
                continue
            st = [v]; lab[v.index] = k; ids = []
            while st:
                w = st.pop(); ids.append(w.index)
                for e in w.link_edges:
                    o = e.other_vert(w)
                    if lab[o.index] < 0:
                        lab[o.index] = k; st.append(o)
            k += 1; ids = np.array(ids); q = X[ids]; c = q.mean(0); ext = np.linalg.norm(q.max(0) - q.min(0))
            X[ids] += N0[ids] * min(.0005, .0005 * size) * min(6, max(0, math.log2(size * 1.05 / max(ext, 1e-3))))          # mniejsza część odrobinę na wierzchu: dwie równe płaszczyzny nie migoczą
            q = X[ids]
            if ext < size * .92 and len(ids) > 7 and size > .6 and v.link_faces and wood(mats[v.link_faces[0].material_index]["name"]):          # tylko deski: blachy leżą zbyt równo
                t = rg.normal(size=3) * min(.0065, .0022 / max(ext, .05)) * wob * worn; X[ids] = c + (q - c) * (1 + rg.normal(size=3) * .004 * wob * worn) + np.cross(t, q - c)
        X = warp(X) - off
        for v, q in zip(bm.verts, X):
            v.co = q
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree
        bm.normal_update(); tree = BVHTree.FromBMesh(bm); rays = [Vector(q / np.linalg.norm(q)) for q in rg.normal(size=(26, 3))]; gone = []; far, near = min(.03, size * .02), min(.0015, size * .001)
        for f in bm.faces if not moving else []:                              # ścianki, których nigdy nie widać (np. między kartonami)
            o = f.calc_center_median(); n = f.normal                          # środek i miejsca przy każdym rogu: wystarczy, że widać jedno
            if all(tree.ray_cast(q + n * near, d if d.dot(n) > 0 else -d, far)[0] is not None for q in [o] + [o.lerp(v.co, .88) for v in f.verts] for d in rays):
                gone.append(f)
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; obs.append((ni, ob, off)); pieces += k; me.set_sharp_from_angle(angle=math.radians(38))
    for _, ob, _ in obs:
        ob.select_set(True); ob.data.uv_layers.new(name="nowe"); ob.data.uv_layers.active = ob.data.uv_layers["nowe"]
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.0025, area_weight=.3, correct_aspect=True); bpy.ops.object.mode_set(mode="OBJECT")
    dark = [q for q, m in enumerate(mats) if m["name"] == "czarny"]             # czarne wnętrza nie zjadają miejsca na obrazie
    if dark:
        for _, ob, _ in obs:
            lay = ob.data.uv_layers["nowe"].uv
            for f in ob.data.polygons:
                if f.material_index in dark:
                    for l in f.loop_indices:
                        lay[l].vector = lay[l].vector * .22
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(rotate=True, rotate_method="AXIS_ALIGNED", margin=.0025, shape_method="AABB"); bpy.ops.object.mode_set(mode="OBJECT")
    col, nrm = (bpy.data.images.new(n, res, res, alpha=False, is_data=d) for n, d in (("kolor", False), ("normal", True))); nrm.colorspace_settings.name = "Non-Color"; shared, shades = {}, []
    ed = min(.016, .0105 * size); fr = max(1.0, .75 / size)
    for q, m in enumerate(mats):
        n = m["name"]; soft = n.startswith(SOFT); M = bpy.data.materials.new(n); M.use_nodes = True; T = M.node_tree; N, C = T.nodes, T.links; N.clear()
        def nd(kind, **kw):
            o = N.new(kind)
            for a, b in kw.items():
                if a.startswith("i_"):
                    o.inputs[a[2:].replace("_", " ")].default_value = b
                else:
                    setattr(o, a, b)
            return o
        def math_(op, a, b=0.0, c=None, clamp=False):
            o = nd("ShaderNodeMath", operation=op, use_clamp=clamp)
            for i, v in enumerate((a, b) if c is None else (a, b, c)):
                if hasattr(v, "links"):
                    C.new(v, o.inputs[i])
                else:
                    o.inputs[i].default_value = v
            return o.outputs[0]
        def step(v, a, b):
            o = nd("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP"); C.new(v, o.inputs[0]); o.inputs[1].default_value = a; o.inputs[2].default_value = b; return o.outputs[0]
        def mix(f, a, b, mode="MIX"):
            o = nd("ShaderNodeMix", data_type="RGBA", blend_type=mode, clamp_result=True)
            for i, v in ((0, f), (6, a), (7, b)):
                if hasattr(v, "links"):
                    C.new(v, o.inputs[i])
                else:
                    o.inputs[i].default_value = v
            return o.outputs[2]
        pb = m["pbrMetallicRoughness"]; fac = [*pb.get("baseColorFactor", [1, 1, 1, 1])[:3], 1]; src = nd("ShaderNodeRGB"); src.outputs[0].default_value = fac; c = src.outputs[0]; u = nd("ShaderNodeUVMap", uv_map="skad")
        tex = lambda i: os.path.normpath(os.path.join(os.path.dirname(path), doc["images"][doc["textures"][i]["source"]]["uri"]))
        def img(p, data):
            if p not in shared:
                shared[p] = bpy.data.images.load(p); shared[p].colorspace_settings.name = "Non-Color" if data else "sRGB"
            o = nd("ShaderNodeTexImage", image=shared[p]); C.new(u.outputs[0], o.inputs[0]); return o.outputs[0]
        if "baseColorTexture" in pb:
            c = mix(1.0, img(tex(pb["baseColorTexture"]["index"]), False), c, "MULTIPLY")
        geo = nd("ShaderNodeNewGeometry").outputs["Position"]; bev = nd("ShaderNodeBevel", samples=4, i_Radius=ed)
        def nz(s, det=3.0, rough=.55, sq=None):
            o = nd("ShaderNodeTexNoise", i_Scale=s * fr, i_Detail=det, i_Roughness=rough); v = geo
            if sq:
                k_ = nd("ShaderNodeMapping"); C.new(geo, k_.inputs[0]); k_.inputs["Scale"].default_value = sq; v = k_.outputs[0]
            C.new(v, o.inputs["Vector"]); return o.outputs[0]
        big, mid, fine = nz(5.1 / max(size, .5) / fr), nz(11.0), nz(46.0, 4.0, .65)
        ao = lambda d, inside=False: nd("ShaderNodeAmbientOcclusion", samples=4, inside=inside, only_local=moving, i_Distance=d).outputs["AO"]
        sep = nd("ShaderNodeSeparateXYZ"); C.new(geo, sep.inputs[0]); hgt = math_("DIVIDE", math_("SUBTRACT", sep.outputs[1], float(lo[1])), max(H, .05))
        c = mix(math_("MULTIPLY", step(big, .38, .66), .12 + .14 * worn), c, (.70, .50, .46, 1), "MULTIPLY"); c = mix(math_("MULTIPLY", step(mid, .46, .66), .14), c, (1.35, 1.22, 1.0, 1), "MULTIPLY")        # plamy pędzla: ciemniejsze i cieplejsze
        cav = ao(ed * 4.5); wide = ao(min(.45, size * .22)); seen_ = step(cav, .01, .07)          # całkiem przykryte (druga blacha w tej samej płaszczyźnie): bez cienia
        dt = nd("ShaderNodeVectorMath", operation="DOT_PRODUCT"); C.new(nd("ShaderNodeBevel", samples=4, i_Radius=ed * 1.3).outputs[0], dt.inputs[0]); C.new(nd("ShaderNodeNewGeometry").outputs["Normal"], dt.inputs[1]); edge = math_("MULTIPLY", math_("SUBTRACT", 1.0, dt.outputs["Value"]), step(cav, .55, .85))
        c = mix(math_("MULTIPLY", math_("MULTIPLY", step(math_("SUBTRACT", 1.0, wide), .10, .85), seen_), .52), c, (.34, .27, .33, 1), "MULTIPLY"); c = mix(math_("MULTIPLY", math_("MULTIPLY", step(math_("SUBTRACT", 1.0, cav), .28, .92), seen_), .80), c, (.22, .15, .14, 1), "MULTIPLY")          # cień w szczelinach
        if n.startswith(("mamut", "futro")):                              # włosy: cienkie smugi z góry na dół
            hair = nz(34.0, 3.0, .6, (1, .10, 1)); c = mix(math_("MULTIPLY", step(hair, .42, .62), .55), c, (.45, .36, .33, 1), "MULTIPLY"); c = mix(math_("MULTIPLY", step(hair, .60, .74), .35), c, (1.5, 1.35, 1.15, 1), "MULTIPLY")
        low = math_("MULTIPLY", step(math_("SUBTRACT", math_("MULTIPLY", mid, .42), hgt), .02, .26), (.34 if not soft else .12) * (.25 + .75 * worn)); c = mix(low, c, (.48, .36, .27, 1), "MULTIPLY")           # brud od dołu
        if not soft:
            wear = step(math_("ADD", edge, math_("MULTIPLY", math_("SUBTRACT", fine, .5), .55)), .10, .24); c = mix(math_("MULTIPLY", wear, (.72 if wood(n) else .60) * (.25 + .75 * worn)), c, mix(.42 if wood(n) else .34, c, (.93, .80, .60, 1)))        # przetarte krawędzie
            if not wood(n):
                spot = math_("MULTIPLY", step(math_("MULTIPLY", fine, mid), .345, .40), .55 * max(0, worn * 1.6 - .6)); c = mix(spot, c, (.42, .27, .19, 1), "MULTIPLY")                  # odpryski
        else:
            c = mix(math_("MULTIPLY", step(edge, .06, .25), .16), c, (1, .96, .86, 1), "SCREEN")
        em = nd("ShaderNodeEmission"); C.new(c, em.inputs[0]); em.name = "kolor"; bs = nd("ShaderNodeBsdfPrincipled"); bs.name = "normal"
        nm = bev.outputs[0]
        if "normalTexture" in m:
            t_ = nd("ShaderNodeNormalMap", uv_map="skad", i_Strength=.8); C.new(img(tex(m["normalTexture"]["index"]), True), t_.inputs["Color"]); C.new(t_.outputs[0], bev.inputs["Normal"])
        bp = nd("ShaderNodeBump", i_Strength=.22, i_Distance=min(.004, .004 * size)); C.new(mid, bp.inputs["Height"]); C.new(nm, bp.inputs["Normal"]); C.new(bp.outputs[0], bs.inputs["Normal"]); out = nd("ShaderNodeOutputMaterial"); out.name = "wyjscie"; ti = nd("ShaderNodeTexImage"); ti.name = "cel"
        for _, ob, _ in obs:
            ob.data.materials.append(M)
        shades.append(M)
    for im, node, kind, smp in ((col, "kolor", "EMIT", 16), (nrm, "normal", "NORMAL", 12)):
        sc.cycles.samples = smp if res <= 1024 else max(3, smp // 2)          # duży obraz: mniej próbek na piksel, tyle samo na metr
        for M in shades:
            N = M.node_tree.nodes; M.node_tree.links.new(N[node].outputs[0], N["wyjscie"].inputs[0]); N["cel"].image = im; N.active = N["cel"]
        bpy.ops.object.bake(type=kind, margin=5, use_clear=True)
    os.makedirs(OUT, exist_ok=True)
    for im, f in ((col, f"{name}.jpg"), (nrm, f"{name}_n.jpg")):
        a = np.empty(res * res * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(res, res, 4)[::-1, :, :3]; a = a if f.endswith("_n.jpg") else np.clip(a.mean(2, keepdims=True) + (a - a.mean(2, keepdims=True)) * 1.12, 0, 1); Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("u1")).save(os.path.join(OUT, f), quality=90, subsampling=1 if not f.endswith("_n.jpg") else 0, optimize=True, progressive=True); imports(os.path.join(OUT, f), f.endswith("_n.jpg"))
    rough = np.array([m["pbrMetallicRoughness"].get("roughnessFactor", .8) for m in mats]); out = []
    for ni, ob, off in obs:
        me = ob.data; me.calc_loop_triangles(); nl = len(me.loops); nt = len(me.loop_triangles); lt = np.empty(nt * 3, int); me.loop_triangles.foreach_get("loops", lt); mi = np.empty(nt, int); me.loop_triangles.foreach_get("material_index", mi); vi = np.empty(nl, int); me.loops.foreach_get("vertex_index", vi); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); cn = np.empty(nl * 3); me.corner_normals.foreach_get("vector", cn); uu = np.empty(nl * 2); me.uv_layers["nowe"].uv.foreach_get("vector", uu)
        tx = uu.reshape(-1, 2)[lt]; out.append((ni, co.reshape(-1, 3)[vi][lt], cn.reshape(-1, 3)[lt], np.c_[tx[:, 0], 1 - tx[:, 1]], rough[mi]))
    total = sum(len(q[1]) // 3 for q in out)
    buf, views, accs, prims, used = b"", [], [], {}, []
    def acc(a, ct, ty, tg):
        nonlocal buf
        a = np.ascontiguousarray(a); views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes, "target": tg}); buf += a.tobytes(); buf += b"\0" * (-len(buf) % 4); d = {"bufferView": len(views) - 1, "componentType": ct, "count": len(a), "type": ty}
        if ty == "VEC3" and tg == 34962 and len(accs) % 4 == 0:
            d |= {"min": [float(v) for v in a.min(0)], "max": [float(v) for v in a.max(0)]}
        accs.append(d); return len(accs) - 1
    def prim(ni, pos, nor, tx, mat):
        full = np.c_[pos, nor, tx].astype("<f4"); un, ix = np.unique(np.round(full, 5), axis=0, return_inverse=True); prims.setdefault(ni, []).append({"attributes": {"POSITION": acc(un[:, :3].astype("<f4"), 5126, "VEC3", 34962), "NORMAL": acc(un[:, 3:6].astype("<f4"), 5126, "VEC3", 34962), "TEXCOORD_0": acc(un[:, 6:].astype("<f4"), 5126, "VEC2", 34962)}, "indices": acc(ix.reshape(-1).astype("<u4"), 5125, "SCALAR", 34963), "material": mat})
    rel = os.path.relpath(OUT, os.path.dirname(os.path.abspath(path))).replace(os.sep, "/"); imgs, texs = [{"uri": f"{rel}/{name}.jpg"}, {"uri": f"{rel}/{name}_n.jpg"}], [{"source": 0, "sampler": 0}, {"source": 1, "sampler": 0}]; ms = []
    for tag, pick, dflt in (("", lambda q: q >= .55, .78), ("_polysk", lambda q: q < .55, .4)):          # osobno matowe, osobno lakier i metal
        R = np.concatenate([q[4][pick(q[4])] for q in out])
        if not len(R):
            continue
        ms.append({"name": "malowane_" + name + tag, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": round(float(R.mean()), 3)}, "normalTexture": {"index": 1}, "doubleSided": True})
        for ni, pos, nor, tx, rg_ in out:
            ok = np.repeat(pick(rg_), 3)
            if ok.any():
                prim(ni, pos[ok], nor[ok], tx[ok], len(ms) - 1)
    for m, p, n, t, ni in keep:
        m = json.loads(json.dumps(m))
        def move(d):
            if d:
                uri = doc["images"][doc["textures"][d["index"]]["source"]]
                if uri not in imgs:
                    imgs.append(uri); texs.append({"source": len(imgs) - 1, "sampler": 0})
                d["index"] = imgs.index(uri)
        move(m.get("pbrMetallicRoughness", {}).get("baseColorTexture")); move(m.get("normalTexture")); ms.append(m)
        if m["name"] in I.ATLASES:                                        # naklejki: gęściej, żeby poszły za krzywizną
            for _ in range(2):
                f = [q.reshape(-1, 3, q.shape[1]) for q in (p, n, t)]; f = [np.concatenate([np.stack(s, 1) for s in ((a[:, 0], (a[:, 0] + a[:, 1]) / 2, (a[:, 0] + a[:, 2]) / 2), ((a[:, 0] + a[:, 1]) / 2, a[:, 1], (a[:, 1] + a[:, 2]) / 2), ((a[:, 0] + a[:, 2]) / 2, (a[:, 1] + a[:, 2]) / 2, a[:, 2]), ((a[:, 0] + a[:, 1]) / 2, (a[:, 1] + a[:, 2]) / 2, (a[:, 0] + a[:, 2]) / 2))]) for a in f]; p, n, t = [q.reshape(-1, q.shape[2]) for q in f]
            p = p + n * min(.0028, .0022 * size) * wob
        prim(ni, warp(p) - np.array(doc["nodes"][ni].get("translation", (0, 0, 0)), float), n, t, len(ms) - 1)
    nodes, meshes = [], []
    for ni, node in enumerate(doc["nodes"]):
        node = {k_: v_ for k_, v_ in node.items() if k_ != "mesh"}
        if ni in prims:
            node["mesh"] = len(meshes); meshes.append({"name": node.get("name", name), "primitives": prims[ni]})
        nodes.append(node)
    d = {"asset": {"version": "2.0", "generator": DONE, "extras": {"raw": sha, "ref": [[float(v) for v in lo], size, float(w_)]}}, "scene": 0, "scenes": doc["scenes"], "nodes": nodes, "meshes": meshes, "materials": ms, "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(buf)}], "images": imgs, "textures": texs, "samplers": [{"magFilter": 9729, "minFilter": 9987}]}
    js = json.dumps(d, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(buf), 0x004E4942) + buf); print(f"{name}: pomalowany, {total} trójkątów, {pieces} części, {len(obs)} węzłów, {res} px")


def res_of(path):
    """Bok obrazu [px]: duże rzeczy (BIG) większy, drobiazgi mniejszy."""
    return BIG.get(os.path.basename(path)[:-4], 512 if shape_of(path)[1] < .45 else 1024)


if __name__ == "__main__":
    import glob
    from multiprocessing import Pool
    todo = sys.argv[1:]
    if todo == ["--czekajace"]:
        os.chdir(ROOT); todo = [p for p in sorted(glob.glob("assets/models/meble/*.glb"), key=lambda p: (family(os.path.basename(p)[:-4]) != os.path.basename(p)[:-4], p)) if read_done(p)]; print(len(todo), "do pomalowania", flush=True)
    with Pool(2, maxtasksperchild=1) as pool:
        pool.starmap(paint, [(p, res_of(p)) for p in todo], 1)
