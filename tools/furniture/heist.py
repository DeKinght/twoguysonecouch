"""Rzeczy do nocnych włamań -> assets/models/wlamanie/*.glb (domownik, dom) i assets/models/sprzet/*.glb (narzędzia z darkwebu).

    python tools/furniture/heist.py [nazwa ...]      potem import w Godocie

Zasady jak w gear.py: metry, środek podstawy w (0, 0, 0), przód +Z. To, co postać ma na sobie, jest szyte na jej prawdziwy kształt:
tools/preview/heist_measure.tscn zapisuje trójkąty głów i tułowia do miary/, a Fit sprawdza promieniami, gdzie kończy się skóra i włosy.
Rzeczy na głowę domownika: układ kości głowy (przód +Z), robotnika: CharacterModel.HEAD_CENTER. Druki: tools/textures/heist_art.py.
"""
import math
import os
import random
import sys

import numpy as np

import build as B
import gear as GR
from build import F, I, V

TAU = math.tau
HERE = os.path.dirname(os.path.abspath(__file__))
HOME, TOOLS = "assets/models/wlamanie", "assets/models/sprzet"
AT = "wlamanie"
FULL = (.006, .006, .994, .994)
DIAL, PLATE, MAT, BADGE, SCREEN, KEYS, TELCO, SCOPE, HUSH, PATCH, MOLE, GUARD, BAR, LEAF, POUCH, GAUGE = range(16)
B.GLOW.update({"dioda_czerwona": ((.5, .02, .02), (1.0, .08, .05)), "dioda_zielona": ((.02, .4, .08), (.1, 1.0, .25)), "szklo_latarki": ((.9, .85, .7), (1.0, .92, .7))})
for _k, _t, _c, _r in (("dz_czerwona", "dzianina", (.86, .20, .17), None), ("dz_biala", "dzianina", (1.0, .97, .90), None), ("dz_fiolet", "dzianina", (.60, .42, .74), None), ("dz_mieta", "dzianina", (.36, .74, .66), None), ("dz_zolta", "dzianina", (.98, .78, .30), None),
                       ("dz_czarna", "dzianina", (.23, .25, .31), None), ("sc_bialy", "sciagacz", (1.0, .97, .90), None), ("sc_czarny", "sciagacz", (.17, .18, .23), None), ("sc_czerwony", "sciagacz", (.86, .22, .18), None),
                       ("lina_juta", "skret", (.93, .74, .42), None), ("sznurek_zloty", "skret", (1.0, .80, .26), .5), ("worek", "juta", (.86, .62, .34), None), ("worek_ciemny", "juta", (.62, .42, .22), None), ("baran_bialy", "baranek", (1.0, .96, .88), None),
                       ("bialko", None, (.96, .95, .91), .35), ("teczowka", None, (.36, .21, .12), .3), ("rzesy", None, (.20, .11, .09), .8), ("skora_gracza", None, (.996, .71, .565), .75), ("brwi_gracza", None, (.24, .13, .12), .9),
                       ("mata", "kokos", (.78, .54, .28), None), ("granat", "tkanina", (.13, .19, .34), .85), ("granat_ciemny", "tkanina", (.08, .11, .21), .85), ("lakier", None, (.05, .05, .07), .16), ("guma_sucha", "farba", (.15, .15, .17), .9),
                       ("sejf_lakier", "farba", (.19, .33, .40), .45), ("sejf_front", "farba", (.13, .22, .28), .5), ("stal_jasna", None, (.80, .81, .84), .28), ("stal_ciemna", "farba", (.36, .38, .42), .45), ("mosiadz", None, (.90, .68, .26), .3), ("terakota", "farba", (.84, .42, .24), .85), ("ziemia", "kokos", (.30, .19, .13), None),
                       ("satyna_roz", "tkanina", (.95, .47, .66), .38), ("satyna_ciemna", "tkanina", (.72, .26, .44), .5), ("nitka", None, (1.0, .97, .93), .6),
                       ("lom_czerwony", "farba", (.80, .16, .13), .45), ("narz_zolty", "farba", (.98, .74, .12), .5)):
    I.MATS[_k] = (_t, _c, _r, 0)
ALL = {}


def item(out):
    def deco(fn):
        ALL[fn.__name__] = (out, fn); return fn
    return deco


def many(out, base, args):
    def deco(fn):
        for k, a in args.items():
            ALL[f"{base}_{k}"] = (out, lambda g, a=a: fn(g, *a))
        return fn
    return deco


# --- klocki ---
def unit(a):
    a = np.asarray(a, float); return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


def surf(g, P, slot, uv=None, closed=True, skip=None, out=None, cell=None):
    """Gładka powierzchnia z siatki punktów P[wiersz][kolumna] (closed: ostatnia kolumna łączy się z pierwszą).
    uv = (szer., wys.) w metrach albo siatka [w][k+1][2]; slot = nazwa albo funkcja(wiersz); out = środek, od którego odwrócone są ścianki."""
    P = np.asarray(P, float); m, n = P.shape[:2]; c = P.reshape(-1, 3).mean(0) if out is None else out
    du = (np.roll(P, -1, 1) - np.roll(P, 1, 1)) if closed else np.gradient(P, axis=1); dv = np.gradient(P, axis=0); N = np.cross(du, dv); ln = np.linalg.norm(N, axis=-1)
    bad = ln < 1e-10; N = unit(N)
    if callable(c):
        s = np.sum(N * c(P), -1)
    else:
        s = np.sum(N * (P - c), -1)
    if s[~bad].sum() < 0:
        N = -N
    for i in range(m):                                                   # bieguny: średnia z sąsiedniego wiersza
        if bad[i].any():
            q = i - 1 if i else 1; N[i][bad[i]] = unit(N[q].mean(0))
    k = n if closed else n - 1
    if uv is None:
        uv = (1.0, 1.0)
    if isinstance(uv, tuple):
        if len(uv) == 2:
            L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))]) if uv[1] is None else np.linspace(0, uv[1], m); U = np.array([[(uv[0] * j / k, L[i]) for j in range(k + 1)] for i in range(m)])
    else:
        U = np.asarray(uv)
    if cell is not None:
        cx, cy = cell % 4, cell // 4; U = np.stack([(cx + .006 + .988 * U[..., 0]) / 4, (cy + .994 - .988 * U[..., 1]) / 4], -1)
    for i in range(m - 1):
        sl = slot(i) if callable(slot) else slot
        for j in range(k):
            if skip is not None and skip(i, j):
                continue
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; ix = [(a, b % n) for a, b in q]; ns = [N[a] for a in ix]; g.poly([P[a] for a in ix], "@" + sl, sum(ns), uv2=[tuple(U[a]) for a in q], normals=ns)


def cat(pts, k=6, closed=False):
    """Gęsta krzywa Catmulla-Roma przez punkty (dowolny wymiar)."""
    q = [np.asarray(p, float) for p in pts]; q = [q[-1]] + q + q[:2] if closed else [2 * q[0] - q[1]] + q + [2 * q[-1] - q[-2]]; C = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        C += [.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for t in (i / k for i in range(k))]
    return np.array(C if closed else C + [q[-2]])


def frames(C, up=(0, 0, 1)):
    """Równoległe ramki wzdłuż krzywej (bez skręcania)."""
    T = unit(np.gradient(C, axis=0)); u = unit(np.asarray(up, float) - T[0] * np.dot(up, T[0])); out = []
    for t in T:
        u = unit(u - t * np.dot(u, t)); out.append((u, np.cross(t, u)))
    return out


def rope(g, pts, r, slot="lina_juta", n=10, k=6, closed=False, tex=.08):
    """Skręcona lina: tekstura skrętu dopasowana całą liczbą powtórzeń."""
    C = cat(pts, k, closed); T = unit(np.roll(C, -1, 0) - np.roll(C, 1, 0)) if closed else unit(np.gradient(C, axis=0)); u = unit(np.cross(T[0], (.13, 1, .21))); R = []
    if closed:
        C, T = np.vstack([C, C[:1]]), np.vstack([T, T[:1]])
    for t in T:
        u = unit(u - t * np.dot(u, t)); R.append((u, np.cross(t, u)))
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]); s = max(1, round(L[-1] / tex)) * tex / L[-1]
    if closed:                                                           # ramka po okrążeniu nie wraca dokładnie: rozłóż różnicę
        a = math.atan2(np.dot(R[-1][0], R[0][1]), np.dot(R[-1][0], R[0][0])); R = [(p * math.cos(-a * i / (len(R) - 1)) + q * math.sin(-a * i / (len(R) - 1)), q * math.cos(-a * i / (len(R) - 1)) - p * math.sin(-a * i / (len(R) - 1))) for i, (p, q) in enumerate(R)]
    P = [[c + (p * math.cos(TAU * j / n) + q * math.sin(TAU * j / n)) * r for j in range(n)] for c, (p, q) in zip(C, R)]; U = [[(l * s, tex * j / n) for j in range(n + 1)] for l in L]
    surf(g, P, slot, U, True, out=lambda X: X - C[:, None])
    if not closed:
        for c, t, e in ((C[0], -T[0], P[0]), (C[-1], T[-1], P[-1])):
            g.poly(e, "@" + slot, t); g.ball(*(c + t * r * .2), r * 1.02, r * 1.02, r * 1.02, slot, 10, 6)


def strap(g, C, N, w, t, slot, closed=False, edge=None):
    """Pas leżący na powierzchni: C = środek, N = normalna na zewnątrz, zaokrąglone brzegi."""
    C, N = np.asarray(C), unit(N); T = unit(np.roll(C, -1, 0) - np.roll(C, 1, 0)) if closed else unit(np.gradient(C, axis=0)); S_ = unit(np.cross(N, T)); pr = [(-.5, 0), (-.5, .55), (-.44, .95), (-.3, 1), (.3, 1), (.44, .95), (.5, .55), (.5, 0)]
    P = np.stack([C + S_ * (a * w) + N * (b * t) for a, b in pr], 1); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([C, C[:1]]) if closed else C, axis=0), axis=1))])
    if closed:
        P = np.concatenate([P, P[:1]]); C = np.vstack([C, C[:1]]); N = np.vstack([N, N[:1]])
    U = [[(a * w, l) for a, _ in pr] for l in L]; surf(g, P, slot, U, False, out=lambda X: X - (C - N * w)[:, None])


def pompom(g, c, r, slots, n=150, seed=2):
    """Pompon z włóczki: gęste, lekko wygięte kosmyki."""
    rr = random.Random(seed); c = V(*c); g.ball(*c, r * .72, r * .72, r * .72, slots[0], 14, 9)
    for i in range(n):
        t = i * 2.39996; y = 1 - 2 * (i + .5) / n; q = math.sqrt(1 - y * y); d = unit((q * math.cos(t) + rr.uniform(-.12, .12), y + rr.uniform(-.12, .12), q * math.sin(t))); a = unit(np.cross(d, (.3, 1, .2))); b = np.cross(d, a); l = r * rr.uniform(.92, 1.10); w = r * .17; bend = (a * rr.uniform(-1, 1) + b * rr.uniform(-1, 1)) * r * .10
        R0 = [c + d * r * .55 + (a * math.cos(TAU * j / 5) + b * math.sin(TAU * j / 5)) * w * .8 for j in range(5)]; R1 = [c + d * l * .90 + bend * .6 + (a * math.cos(TAU * j / 5) + b * math.sin(TAU * j / 5)) * w for j in range(5)]; tip = c + d * l + bend
        surf(g, [R0, R1, [tip] * 5], slots[i % len(slots)], (.03, .03), True, out=c + d * r * .5)


def decal(g, o, n, up, w, h, cell, t=0.0, uv=FULL):
    """Druk z arkusza na płasko: o = środek, n = skąd się patrzy, up = góra."""
    n = unit(n); up = unit(np.asarray(up, float) - n * np.dot(up, n)); r = np.cross(up, n); u, v = r * math.cos(t) + up * math.sin(t), up * math.cos(t) - r * math.sin(t); cx, cy = cell % 4, cell // 4
    P = [V(*o) + u * a * w / 2 + v * b * h / 2 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; g.poly(P, "@" + AT, n, uv2=[((cx + a) / 4, (cy + b) / 4) for a, b in ((uv[0], uv[3]), (uv[2], uv[3]), (uv[2], uv[1]), (uv[0], uv[1]))])


def seam(g, C, N, slot="sc_bialy", step=.016, l=.010, r=.0014, d=.001):
    """Przeszycie: krótkie ściegi po krzywej C z normalnymi N."""
    C, N = np.asarray(C), unit(N); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]); at = lambda s, X: np.array([np.interp(s, L, X[:, i]) for i in range(3)])
    for i in range(int(L[-1] / step)):
        a, b = i * step + .002, i * step + .002 + l; p, q, k = at(a, C), at(b, C), unit(at((a + b) / 2, N)); w = np.cross(k, unit(q - p)) * r * 1.3; h = k * (d + r * 1.4); m0, m1 = p + (q - p) * .2 + h, p + (q - p) * .8 + h
        g.poly([m0 - w * .6, m1 - w * .6, m1 + w * .6, m0 + w * .6], "@" + slot, k)
        for e in (-1, 1):
            g.poly([p + w * e, q + w * e, m1 + w * .6 * e, m0 + w * .6 * e], "@" + slot, k + w * e / np.linalg.norm(w))


class Fit:
    """Miara z postaci: najdalszy punkt siatki w danym kierunku od środka."""

    def __init__(self, name, cut=None):
        T = np.fromfile(f"{HERE}/miary/{name}.bin", "<f4").reshape(-1, 3, 3).astype(float)
        if cut is not None:
            T = T[~cut(T.mean(1))]
        self.T = T; self.e1, self.e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]

    def ray(self, c, D):
        """D[..., 3] -> odległości (nan = pusto)."""
        c = np.asarray(c, float); D = np.asarray(D, float); sh = D.shape[:-1]; D = D.reshape(-1, 3); out = np.full(len(D), np.nan); s = c - self.T[:, 0]; q = np.cross(s, self.e1); tq = np.sum(q * self.e2, 1)
        for i in range(0, len(D), 64):
            d = D[i:i + 64]; h = np.cross(d[:, None], self.e2[None]); a = np.sum(h * self.e1, -1); a = np.where(np.abs(a) < 1e-12, 1e-12, a); u = np.sum(h * s, -1) / a; v = (d @ q.T) / a; t = tq / a; ok = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1.0001) & (t > 1e-4); out[i:i + 64] = np.where(ok.any(1), np.max(np.where(ok, t, -1), 1), np.nan)
        return out.reshape(sh)


def ease(R, pad=1, times=3, closed=True):
    """Zakłada tkaninę na promienie: dziury z sąsiadów, potem naciągnięcie (maksimum z okolicy) i wygładzenie, nigdy pod skórę."""
    R = R.copy(); sh = lambda A, a, b: np.roll(A, b, 1)[np.clip(np.arange(len(A)) + a, 0, len(A) - 1)]; D8 = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1)]
    for _ in range(200):
        if not np.isnan(R).any():
            break
        M = np.nanmean(np.stack([sh(R, a, b) for a, b in D8]), 0) if not np.isnan(R).all() else np.ones_like(R) * .15; R = np.where(np.isnan(R), M, R)
    raw = R
    for _ in range(pad):
        R = np.max(np.stack([sh(R, a, b) for a, b in D8]), 0)
    for _ in range(times):
        R = np.maximum(np.mean(np.stack([sh(R, a, b) for a, b in D8]), 0), raw)
    return R


def dirs(A, az, el):
    """Kierunki na kopule wokół osi A: az = 0 przód, el = wysokość nad płaszczyzną ronda."""
    A = unit(A); f = unit(np.array([0, 0, 1.0]) - A * A[2]); s = np.cross(A, f); az, el = np.broadcast_arrays(np.asarray(az, float), np.asarray(el, float))
    return (f * np.cos(az)[..., None] + s * np.sin(az)[..., None]) * np.cos(el)[..., None] + A * np.sin(el)[..., None]


# --- domownik ---
# postać: (miara, rondo przód (z, y), rondo tył (z, y), kolory, ogon: kolejne punkty od czubka, długość kopuły [stopnie], ziarno)
@many(HOME, "szlafmyca", {
    "kark": (("kark_glowa", (.205, .250), (-.145, .165), ("dz_czerwona", "dz_biala"), [(.03, .055, -.03), (.115, .070, -.055), (.190, .000, -.060), (.222, -.105, -.045)], 58)),
    "babcia": (("babcia_glowa", (.185, .262), (-.165, .150), ("dz_fiolet", "dz_biala"), [(.02, .050, -.045), (.095, .058, -.090), (.165, -.010, -.105), (.196, -.120, -.090)], 62)),
    "tonya": (("tonya_glowa", (.165, .285), (-.150, .165), ("dz_mieta", "dz_zolta"), [(.03, .055, -.05), (.115, .055, -.095), (.185, -.020, -.110), (.215, -.135, -.095)], 62))})
def szlafmyca(g, fit, f, b, cols, tail, top):
    """Szlafmyca z grubej dzianiny: ściągacz dookoła głowy, kopuła dokładnie na włosach (z kokiem), długi czubek z pomponem na bok."""
    fit = Fit(fit); f, b = V(0, f[1], f[0]), V(0, b[1], b[0]); c = (f + b) / 2; A = unit(np.cross(f - b, (1, 0, 0))); A = A if A[1] > 0 else -A; n = 44; az = np.linspace(0, TAU, n, endpoint=False); E = np.radians(np.linspace(-9, top, 22)); D = dirs(A, az[None], E[:, None]); R = ease(fit.ray(c, D), 2, 5) + .012
    dome = c + D * R[..., None]; last = dome[-1]; o = last.mean(0); r0 = np.linalg.norm(last - o, axis=1)
    C = cat([dome[-3].mean(0), o] + [o + V(*p) for p in tail], 8)[8:]; fr = frames(np.vstack([[o - A * .01], C])[1:], dirs(A, 0, 0)); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]); t = L / L[-1]
    rr = r0.mean() * (1 - t) ** 1.25 * .92 + .024 + .016 * np.sin(np.pi * np.clip(t * 1.1, 0, 1)); rows = list(dome); w = lambda q: (1 - q) ** 2
    s0 = unit(np.cross(fr[0][0], fr[0][1])); a0 = np.arctan2((last - o) @ fr[0][1], (last - o) @ fr[0][0])
    for i in range(1, len(C)):
        u, v = fr[i]; k = min(1, L[i] / .07); base = (last - o) * (1 - t[i]) + C[i]; fold = 1 + .07 * math.sin(L[i] * 95) * min(1, L[i] / .05); circ = C[i] + (np.cos(a0)[:, None] * u + np.sin(a0)[:, None] * v) * (rr[i] * fold); rows.append(base * (1 - k) + circ * k)
    P = np.array(rows); Lp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))]); st = .040; m = int(Lp[-1] / st * 3) + 1; Q = np.linspace(0, Lp[-1], m); P = np.stack([np.stack([np.interp(Q, Lp, P[:, j, k]) for k in range(3)], 1) for j in range(n)], 1)
    surf(g, P, lambda i: cols[(i // 3 + 1) % 2], (.13 * 6, None), True, out=lambda X: X - X.mean(1, keepdims=True))
    # ściągacz: gruby wałek po rondzie
    e = np.radians([-13, -5, 3]); Dq = dirs(A, az[None], e[:, None]); Rq = ease(fit.ray(c, Dq), 1, 5) + .008; X = c + Dq * Rq[..., None]; mid, up = X[1], unit(X[2] - X[0]); tn = unit(np.roll(mid, -1, 0) - np.roll(mid, 1, 0)); nn = unit(np.cross(tn, up)); nn = np.where((np.sum(nn * (mid - c), 1) < 0)[:, None], -nn, nn)
    prof = [(-.027, -.004), (-.030, .008), (-.022, .019), (-.008, .023), (.008, .023), (.022, .019), (.031, .008), (.028, -.004)]; cuff = np.array([mid + up * a + nn * d for a, d in prof]); U = [[(.13 * 6 * j / n, .013 * i) for j in range(n + 1)] for i in range(len(prof))]; surf(g, cuff, "sc_bialy", U, True, out=lambda Z: Z - (mid - nn * .02)[None]); surf(g, np.array([cuff[0], cuff[-1]]), "sc_bialy", (.78, .05), True, out=lambda Z: (mid + nn)[None] - Z)
    e_ = C[-1] + unit(C[-1] - C[-2]) * .026; pompom(g, e_, .046, ("dz_biala", "dz_biala", cols[0]))


@item(HOME)
def szlafmyca_influ(g):
    """Influ nie śpi w szlafmycy (kucyk by ją rozsadził), tylko w satynowej opasce: poduszeczka na oczy z haftowanymi rzęsami i gumka dookoła włosów."""
    fit = Fit("influ_glowa"); y0 = .170; c = V(0, y0, -.02); up = V(0, 1, 0); m, n = 15, 49; a = np.linspace(-1.16, 1.16, n); v = np.linspace(-1, 1, m)
    half = .047 * np.clip(1 - np.abs(a / 1.16) ** 3.2, 0, 1) ** .5 + .006; dip = .020 * np.exp(-(a / .16) ** 2)                 # wysokość poduszki, wcięcie na nos
    E = np.array([[math.atan2(q * h + (d if q < 0 else 0) * -q, .175) for h, d in zip(half, dip)] for q in v]); R = ease(fit.ray(c, dirs(up, a[None], E)), 2, 6, False)
    puff = .009 + .013 * np.clip(1 - np.abs(v[:, None]) ** 2.4, 0, 1) * np.clip(1 - np.abs(a[None] / 1.16) ** 6, 0, 1) ** .5; P = c + dirs(up, a[None], E) * (R + puff)[..., None]; U = (.5, .12)
    surf(g, P, "satyna_roz", U, False, out=c); surf(g, c + dirs(up, a[None], E) * (R + .004)[..., None], "satyna_ciemna", U, False, out=lambda Z: c - Z)
    rim = np.concatenate([P[0], P[1:-1, -1], P[-1][::-1], P[1:-1, 0][::-1]]); g.curve([p - unit(p - c) * .004 for p in rim], .0052, "satyna_ciemna", 8, 1, True)
    at = lambda s, dy, lift=.0015: _on(P, c, s, dy, y0, lift)
    for s in (-1, 1):                                                     # haft: zamknięte powieki i rzęsy
        arc = [(s * (.46 + .235 * q), -.004 - .017 * math.cos(q * 1.45)) for q in np.linspace(-1, 1, 15)]; g.curve([at(*p) for p in arc], .0030, "nitka", 6, 2)
        for q in (-.95, -.55, -.1, .35, .78):
            x, y = s * (.46 + .235 * q), -.004 - .017 * math.cos(q * 1.45); g.curve([at(x, y), at(x + s * (.030 + .045 * q), y - .0085), at(x + s * (.050 + .085 * q), y - .0135)], .0024, "nitka", 5, 2)
    b = np.linspace(1.08, TAU - 1.08, 45); w = np.linspace(-1, 1, 4); H = y0 + .012 * np.sin((b - 1.08) / (TAU - 2.16) * math.pi); E2 = np.radians([[q * 2.6] for q in w]); c2 = V(0, y0 + .004, -.06)
    Q = ease(fit.ray(c2, dirs(up, b[None], E2)), 2, 6, False) + .005; B2 = c2 + dirs(up, b[None], E2) * Q[..., None] + (H - y0)[None, :, None] * up; surf(g, B2, "satyna_ciemna", (.9, .02), False, out=c2); surf(g, B2 - unit(B2 - c2) * .003, "satyna_ciemna", (.9, .02), False, out=lambda Z: c2 - Z)


def _on(P, c, az, dy, y0, lift):
    """Punkt na opasce: kąt od przodu i wysokość nad jej środkiem."""
    q = P.reshape(-1, 3); d = q - c; k = np.argsort((np.arctan2(d[:, 0], d[:, 2]) - az) ** 2 * .03 + (q[:, 1] - y0 - dy) ** 2)[:4]; w = 1 / (np.sqrt((np.arctan2(d[k, 0], d[k, 2]) - az) ** 2 * .03 + (q[k, 1] - y0 - dy) ** 2) + 1e-4)
    p = (q[k] * w[:, None]).sum(0) / w.sum(); return p + unit(p - c) * (lift + .0015)


@item(HOME)
def czapka_policji(g):
    """Policyjna czapka skrojona na głowę karka: otok w szachownicę, sztywne denko, lakierowany daszek, złoty sznur i odznaka z gołębiem."""
    fit = Fit("kark_glowa"); f, b = V(0, .252, .200), V(0, .190, -.150); c = (f + b) / 2; A = unit(np.cross(f - b, (1, 0, 0))); A = A if A[1] > 0 else -A; n = 48; az = np.linspace(0, TAU, n, endpoint=False); fr = unit(f - b); sd = V(1, 0, 0)
    prof_ = np.max(np.stack([np.linalg.norm(d * r[:, None] - A * ((d * r[:, None]) @ A)[:, None], axis=1) for d, r in ((dirs(A, az, e), fit.ray(c, dirs(A, az, e))) for e in np.radians([-8, -3, 2, 7, 12, 17]))]), 0); r = prof_.copy()
    for _ in range(4):
        r = np.maximum((np.roll(r, 1) + r + np.roll(r, -1)) / 3, prof_)
    r += .007; e = fr[None] * np.cos(az)[:, None] + np.cross(A, fr)[None] * np.sin(az)[:, None]; ring = lambda h, k, d=0.0, fw=0.0: c + A * h + e * (r * k + d)[:, None] + fr * fw
    surf(g, [ring(-.018, 1, -.004), ring(-.022, 1, .001), ring(-.018, 1, .006), ring(-.010, 1, .007)], "granat_ciemny", (.8, .02), True, out=c); surf(g, [ring(-.012, 1, .003), ring(.038, 1, .004)], "granat", (.8, .05), True, out=c)
    for row in range(2):                                                 # szachownica
        for j in range(n):
            if (j + row) % 2:
                a, b_ = (ring(-.006 + row * .019 + q, 1, .0046) for q in (0, .019)); k = (j + 1) % n; ns = [e[j], e[k], e[k], e[j]]; g.poly([a[j], a[k], b_[k], b_[j]], "@bl_biala", e[j] + e[k], normals=ns)
    surf(g, [ring(.034, 1, .004), ring(.035, 1, .010), ring(.042, 1, .010), ring(.043, 1, .004)], "bl_czerwona", (.8, .02), True, out=c)
    lift = lambda q: (.5 + .5 * np.cos(az)) * q; P = []                    # denko: rozszerza się, z przodu wyższe, z miękkim zagłębieniem
    top = max(.075, float(np.nanmax((fit.T.reshape(-1, 3) - c) @ A)) - .012)
    for h, k, d in ((.040, 1, .002), (.052, 1, .012), (.070, 1, .034), (.088, 1, .050), (.100, 1, .054), (.110, 1, .050), (.117, 1, .036), (.119, .92, .020), (.117, .74, .006), (.1165, .5, 0), (.118, .24, 0), (.119, .0, 0)):
        x = (h - .040) / .079; P.append(c + (A * (.040 + (max(top, .10) - .02) * x))[None] + e * (r * k + d)[:, None] + A[None] * (lift(.030 * x) * k)[:, None])
    surf(g, P, "granat", (.8, None), True, out=c + A * .06); q = np.array(P[4]) + 0; g.curve([p + unit(p - c - A * .1) * .001 for p in q[::2]], .0036, "granat_ciemny", 7, 2, True)
    g.turn(*(P[-1][0] - A * .001), [(.011, 0), (.010, .004), (0, .007)], "granat_ciemny", 14, tuple(A))
    U_, V_ = 21, 7; a = np.linspace(-1.12, 1.12, U_); X = []             # daszek
    for lay in (0, 1):
        G_ = []
        for v in np.linspace(0, 1, V_):
            rr = np.interp(a % TAU, np.append(az, TAU), np.append(r, r[0])); en = fr[None] * np.cos(a)[:, None] + np.cross(A, fr)[None] * np.sin(a)[:, None]; w = np.cos(a * 1.35).clip(0, 1) ** .6; G_.append(c + en * (rr + .004)[:, None] + fr[None] * (v * .078 * w)[:, None] - A[None] * (.010 + (.050 * v ** 1.6 + .006 * v) * w + lay * .005)[:, None])
        X.append(np.array(G_)); surf(g, G_, ("lakier", "granat_ciemny")[lay], (.3, .08), False, out=(lambda Z: np.broadcast_to(A, Z.shape)) if lay == 0 else (lambda Z: np.broadcast_to(-A, Z.shape)))
    g.curve([(p + q_) / 2 for p, q_ in zip(X[0][-1], X[1][-1])], .0032, "lakier", 7, 2)
    cord = [ring(.004, 1, .009)[j % n] - A * .012 * math.cos(TAU * j / n) ** 2 for j in range(-9, 10)]; rope(g, cord, .0050, "sznurek_zloty", 8, 3, tex=.05)
    for j in (-9, 9):
        g.turn(*cord[0 if j < 0 else -1], [(.0105, 0), (.0100, .005), (.006, .008), (0, .009)], "mosiadz", 16, tuple(e[j % n]))
    o = np.array(P[3])[0] * .45 + np.array(P[2])[0] * .55; nb = unit(np.cross((1, 0, 0), np.array(P[4])[0] - np.array(P[1])[0])); nb = nb if nb @ fr > 0 else -nb
    g.turn(*(o - nb * .004), [(.0295, 0), (.0305, .007), (.027, .0105), (0, .0105)], "mosiadz", 30, tuple(nb)); decal(g, o + nb * .0082, nb, A, .068, .068, BADGE)


@many(HOME, "koldra", {"kark": ("kark_poza", 1.06, .50, "bl_niebieska"), "babcia": ("babcia_poza", .86, .43, "bl_fiolet"), "moherowa": ("moherowa_poza", .88, .45, "bl_fiolet"), "tonya": ("tonya_poza", .92, .48, "bl_mieta"), "influ": ("influ_poza", .90, .44, "bl_roz")})
def koldra(g, fit, chin, w, edge):
    """Patchworkowa kołdra udrapowana na śpiącej postaci (układ postaci: przód -Z, stopy na y = 0), z wywiniętym białym brzegiem."""
    fit = Fit(fit); nx, ny = 34, 44; xs = np.linspace(-w, w, nx + 1); ys = np.linspace(-.10, chin, ny + 1); top = float(fit.T[..., 2].min()) - .5; T = fit.T; H = np.full((ny + 1, nx + 1), .05)
    x, y = np.meshgrid(xs, ys)
    for a, b, c in T:                                                    # mapa wysokości przodu ciała
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        i = (xs >= min(a[0], b[0], c[0]) - .001) & (xs <= max(a[0], b[0], c[0]) + .001); j = (ys >= min(a[1], b[1], c[1]) - .001) & (ys <= max(a[1], b[1], c[1]) + .001)
        if not i.any() or not j.any():
            continue
        X, Y = x[np.ix_(j, i)], y[np.ix_(j, i)]; u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d; v = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d; ok = (u >= -.01) & (v >= -.01) & (u + v <= 1.01); z = u * a[2] + v * b[2] + (1 - u - v) * c[2]; H[np.ix_(j, i)] = np.where(ok, np.minimum(H[np.ix_(j, i)], z), H[np.ix_(j, i)])
    H = -H; raw = H.copy(); bed = -.05; sh = lambda A_, a, b: A_[np.ix_(np.clip(np.arange(ny + 1) + a, 0, ny), np.clip(np.arange(nx + 1) + b, 0, nx))]
    for q in range(26):                                                  # opada pod własnym ciężarem, ale nie przez ciało
        H = np.maximum(sum(sh(H, a, b) for a, b in ((0, 1), (0, -1), (1, 0), (-1, 0))) / 4 - .0012, raw)
    side = np.clip((np.abs(xs) / w - .80) / .20, 0, 1)[None] ** 1.5; foot = np.clip((-ys + -.02) / .08, 0, 1)[:, None] ** 1.5; H = H + .020; H = H * (1 - np.maximum(side, foot)) + (bed + .012) * np.maximum(side, foot)
    cx, cy = (xs + 10) / .18 % 1, (ys + 10) / .18 % 1; puff = (np.sin(np.pi * cx)[None] * np.sin(np.pi * cy)[:, None]).clip(0, 1) ** .5; H = H + .016 * puff; W_ = .006 * np.sin(ys * 31)[:, None] * side
    P = np.stack([x + W_, y, -H], -1); U = np.stack([x + 10 * .72, -y + 10 * .72], -1); surf(g, P, "pikowana", U, False, out=lambda Z: np.broadcast_to(V(0, 0, -1), Z.shape))
    lip = []                                                             # wywinięty brzeg: poszwa zakłada się na wierzch
    for k, (dy, dz) in enumerate(((-.115, .004), (-.112, .016), (-.09, .024), (-.05, .026), (-.012, .026), (.010, .018), (.016, .004), (.010, -.016), (-.02, -.024))):
        h = np.array([np.interp(chin + min(dy, 0), ys, H[:, i]) for i in range(nx + 1)]); lip.append(np.stack([xs * 1.004, np.full(nx + 1, chin + dy) + .004 * np.sin(xs * 40) * (k < 3), -(h + dz)], -1))
    surf(g, lip, "bl_biala", (2 * w, None), False, out=lambda Z: Z - np.array([lip[3] * .5 + lip[8] * .5 + V(0, -.0, .004)])); g.curve([p + V(0, 0, -.003) for p in lip[0][::2]], .0045, edge, 7, 2)


@item(HOME)
def latarka(g):
    """Długa metalowa latarka stróżów i teściowych: moletowany uchwyt w środku (0, 0, 0), świeci w -Z."""
    a = (0, 0, -1); m = "stal_ciemna"; g.turn(0, 0, .098, [(0, 0), (.012, .001), (.0175, .005), (.0185, .010), (.0185, .020), (.0165, .022)], "lom_czerwony", 26, a)
    g.turn(0, 0, .077, [(.0165, 0), (.0165, .150), (.0190, .154), (.0190, .160), (.0175, .163), (.0175, .176), (.024, .196), (.0335, .214), (.0345, .218), (.0345, .246)], m, 28, a); g.turn(0, 0, -.168, [(.0360, 0), (.0375, .003), (.0375, .009), (.0360, .013), (.0310, .013), (.0300, .006), (.0300, .001)], "stal_jasna", 30, a)
    for i in range(18):                                                  # radełko
        t = TAU * i / 18; e = V(math.cos(t), math.sin(t), 0); g.curve([e * .0168 + V(0, 0, z) for z in (.062, .0, -.062)], .0020, "guma_sucha", 5, 1)
    for i in range(8):
        t = TAU * i / 8; e = V(math.cos(t), math.sin(t), 0); g.curve([e * .0350 + V(0, 0, -.146), e * .0350 + V(0, 0, -.162)], .0024, m, 6, 1)
    for i in range(6):                                                   # paraboliczne lustro i żarówka
        r0, r1 = .030 * (1 - i / 6), .030 * (1 - (i + 1) / 6); g.turn(0, 0, -.171 + .010 * (1 - (r0 / .03) ** 2), [(r0, 0), (max(r1, .001), -.010 * ((r0 / .03) ** 2 - (r1 / .03) ** 2))], "szklo_latarki", 26, a)
    g.pad(-.0070, .0070, .0170, .0245, -.108, -.084, "guma_sucha", .004); g.pad(-.0045, .0045, .0220, .0275, -.101, -.091, "bl_czerwona", .002); rope(g, [V(0, -.004, .100), V(.012, -.022, .118), V(.004, -.060, .128), V(-.012, -.052, .118), V(-.004, -.010, .102)], .0030, "sznurek_zloty", 7, 5, tex=.03)


@item(HOME)
def kapec(g):
    """Babciny kapeć: krata, baranek i pompon. Trzymany za piętę (0, 0, 0), czubek w +Y, podeszwą (-Z) bije."""
    R = [(-.072, .012, 0), (-.068, .026, 0), (-.050, .037, 0), (-.010, .041, 0), (.030, .042, 0), (.075, .049, .002), (.115, .053, .003), (.150, .049, .003), (.176, .034, .002), (.188, .014, .001)]; C = cat([(y, w, x) for y, w, x in R], 3)
    out = lambda k, z, dw=0.0: [V(x + (w + dw) * s, y + (.004 + dw if i in (0, len(C) - 1) else 0) * 0, z) for i, (y, w, x) in enumerate(C) for s in (k,)]
    n = 26; ring = lambda y, w, x, z, h, a0=0.0: None
    def body(z0, z1, dw, slot, rnd):                                     # podeszwa: gładka krawędź dookoła
        L, R_ = out(-1, 0, dw), out(1, 0, dw); loop = L + R_[::-1]; loop = np.array(loop); c = loop.mean(0); rows = []
        for q, z in ((1 - rnd * 2, z0), (1 - rnd * .5, z0 + (z1 - z0) * .12), (1, z0 + (z1 - z0) * .35), (1, z0 + (z1 - z0) * .7), (1 - rnd * .4, z1)):
            rows.append(c + (loop - c) * q + V(0, 0, z))
        surf(g, rows, slot, (.6, .03), True, out=c + V(0, 0, (z0 + z1) / 2)); g.poly(rows[0], "@" + slot, V(0, 0, -1)); g.poly(rows[-1], "@" + slot, V(0, 0, 1))
    body(-.034, -.018, .003, "guma_sucha", .02); body(-.020, -.008, .001, "sk_braz", .015); body(-.010, .000, -.004, "baran_bialy", .02)
    for i in range(7):                                                   # bieżnik
        y = -.045 + i * .032; w = float(np.interp(y, C[:, 0], C[:, 1])) - .010; g.curve([V(-w, y - .006, -.0345), V(0, y + .006, -.0350), V(w, y - .006, -.0345)], .0026, "stal_ciemna", 6, 3)
    m = 16; Y = np.linspace(.040, .186, 13); P = []                        # wierzch kapcia: kopuła nad palcami
    for y in Y:
        w = float(np.interp(y, C[:, 0], C[:, 1])) + .001; t = (y - .040) / .146; h = .058 * (1 - t ** 2.6) ** .6 * (.96 + .10 * math.sin(math.pi * t)) + .002; P.append([V(-w * math.cos(math.pi * j / m), y - .020 * math.sin(math.pi * j / m) ** 2 * (1 - t), -.010 + h * math.sin(math.pi * j / m) ** .82) for j in range(m + 1)])
    surf(g, P, "krata_czerwona", (.17, .16), False, out=V(0, .11, -.02)); surf(g, [[p * .93 + V(0, .006, -.001) for p in P[0]], [p * .90 + V(0, .012, -.002) for p in P[3]]], "baran_bialy", (.17, .05), False, out=lambda Z: V(0, .06, .0) - Z)
    edge = [p + V(0, -.003, .0) for p in P[0]]; Cc = cat(edge, 3); fr = frames(Cc, (0, 0, 1)); surf(g, [[c + (u * math.cos(TAU * j / 10) + v * math.sin(TAU * j / 10)) * (.0125 + .0018 * math.sin(i * 1.9 + j)) for j in range(10)] for i, (c, (u, v)) in enumerate(zip(Cc, fr))], "baran_bialy", (.07, .22), True, out=lambda Z: Z - Cc[:, None])
    heel = [V(x + s * w, y, -.004) for s, rng in ((-1, range(12, 0, -1)), (1, range(1, 13))) for y, w, x in (C[i] for i in rng)]; hc = cat(heel, 1); fr = frames(hc, (0, 0, 1)); surf(g, [[c + (u * math.cos(TAU * j / 9) + v * math.sin(TAU * j / 9)) * (.0095 + .0014 * math.sin(i * 2.1 + j)) for j in range(9)] for i, (c, (u, v)) in enumerate(zip(hc, fr))], "baran_bialy", (.06, .26), True, out=lambda Z: Z - hc[:, None])
    pompom(g, (0, .082, .056), .024, ("dz_czerwona", "dz_biala"), 70, 4)


@item(HOME)
def lina(g):
    """Skuty robotnik: gruba lina opina ramiona i tułów (układ klatki piersiowej, jak torba_na_plecy), z przodu wielki węzeł."""
    T = np.fromfile(f"{HERE}/miary/robotnik_poza.bin", "<f4").reshape(-1, 3); r = .0165
    def hull(y, d):                                                      # napięta lina = otoczka wypukła przekroju
        p = T[np.abs(T[:, 1] - y) < .035][:, [0, 2]]; p = p[np.lexsort((p[:, 1], p[:, 0]))]; cr = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]); H = []
        for seq in (p, p[::-1]):
            h = []
            for q in seq:
                while len(h) >= 2 and cr(h[-2], h[-1], q) <= 0:
                    h.pop()
                h.append(q)
            H += h[:-1]
        H = np.array(H); c = (H.max(0) + H.min(0)) / 2; a = np.linspace(0, TAU, 28, endpoint=False) + math.pi / 2; E = np.stack([np.cos(a), np.sin(a)], 1); N = H @ E.T; s = N.max(0); R_ = []
        for e in E:                                                      # odległość brzegu otoczki w kierunku e
            q = [(s[k] - c @ E[k]) / (e @ E[k]) for k in range(len(E)) if e @ E[k] > .2]; R_.append(min(q))
        return [V(c[0] + e[0] * (q + d), y, c[1] + e[1] * (q + d)) for e, q in zip(E, R_)]
    for i, y in enumerate((-.150, -.108, -.066)):
        rope(g, [p + V(0, .010 * math.sin(k * .9 + i * 2), 0) for k, p in enumerate(hull(y, r * .9))], r, "lina_juta", 11, 3, True)
    f = hull(-.108, r)[0]; o = V(0, -.108, f[2] + .016)                    # węzeł i dwa rozczapierzone końce
    rope(g, [o + V(*p) for p in ((-.030, .052, -.012), (-.040, .0, .014), (.004, -.040, .024), (.042, .004, .020), (.010, .046, .026), (-.022, .006, .040), (.012, -.028, .038), (.034, -.052, .004))], r * .95, "lina_juta", 11, 5)
    for s, l in ((-1, .13), (1, .16)):
        E = [o + V(*p) for p in ((s * .012, -.030, .012), (s * .034, -.070, .022), (s * .040, -.030 - l, .014))]; rope(g, E, r * .85, "lina_juta", 10, 5); q = E[-1]; g.ring(q + V(0, .018, 0), (s * .05, 1, 0), r * .9, .0045, "bl_czerwona", 16, 7)
        for j in range(12):
            a = j * 2.4; e = V(math.cos(a), 0, math.sin(a)); g.curve([q + e * .006, q + e * .013 + V(0, -.016, 0), q + e * .024 + V(0, -.034 - .006 * (j % 3), 0)], .0022, "lina_juta", 5, 2)


# --- dom ---
@item(HOME)
def wycieraczka(g):
    """Kokosowa wycieraczka z nadrukiem „GO AWAY (leave the wine)” i postrzępionym brzegiem."""
    w, d = .37, .245; g.pad(-w, w, 0, .012, -d, d, "guma_sucha", .005); n, m = 26, 18; r = random.Random(3); X, Z = np.linspace(-w + .012, w - .012, n + 1), np.linspace(-d + .012, d - .012, m + 1)
    P = [[V(x, .0265 - .010 * max(abs(x) / (w - .012), abs(z) / (d - .012)) ** 14 + .0016 * math.sin(x * 47 + z * 31), z) for x in X] for z in Z]; surf(g, P, "mata", (2 * w, 2 * d), False, out=lambda Q: np.broadcast_to(V(0, 1, 0), Q.shape))
    surf(g, np.asarray(P) + V(0, .0012, 0), AT, [[(i / n, 1 - j / m) for i in range(n + 1)] for j in range(m + 1)], False, out=lambda Q: np.broadcast_to(V(0, 1, 0), Q.shape), cell=MAT)
    for i in range(210):                                                  # włosie sterczące na brzegach
        t = r.uniform(0, 4); s = r.uniform(-1, 1); x, z = ((s * (w - .012), d - .012), (w - .012, s * (d - .012)), (s * (w - .012), -d + .012), (-w + .012, s * (d - .012)))[int(t)]; e = unit(((0, 0, 1), (1, 0, 0), (0, 0, -1), (-1, 0, 0))[int(t)]) + V(r.uniform(-.5, .5), 0, r.uniform(-.5, .5)); p = V(x, r.uniform(.010, .020), z); q = unit(np.cross(e, (0, 1, 0))) * .0022; tip = p + e * r.uniform(.012, .024) + V(0, r.uniform(-.004, .008), 0); g.poly([p - q, p + q, tip], "@mata", V(0, 1, 0)); g.poly([p - q, p + q, tip], "@mata", V(0, -1, 0))


@item(HOME)
def doniczka_klucz(g):
    """Pelargonia w glinianej doniczce: karbowane liście i kule kwiatów."""
    g.turn(0, 0, 0, [(0, 0), (.108, 0), (.140, .016), (.146, .026), (.139, .028), (.128, .018), (.100, .010), (0, .010)], "terakota", 34, soft=False); g.turn(0, .010, 0, [(0, 0), (.080, 0), (.086, .006), (.116, .138), (.118, .146)], "terakota", 36)
    g.turn(0, .150, 0, [(.116, 0), (.134, .003), (.138, .010), (.140, .044), (.136, .052), (.126, .053), (.121, .046), (.114, .010)], "terakota", 36); g.turn(0, .178, 0, [(.119, 0), (.09, .008), (.04, .013), (0, .014)], "ziemia", 26)
    for y, r0 in ((.075, .1015), (.082, .1032)):
        g.ring((0, y, 0), (0, 1, 0), r0, .0016, "bl_biala", 36, 5)
    r = random.Random(8); base = V(0, .186, 0)
    def leaf(p, n, up, s):                                               # liść: miseczka z arkusza
        n = unit(n); up = unit(np.asarray(up) - n * np.dot(up, n)); sd = np.cross(up, n); k = 6; G_ = [[V(*p) + (sd * (a - .5) + up * (b - .30)) * s + n * s * (.55 * ((a - .5) ** 2 + (b - .45) ** 2) - .05 + .02 * math.sin(9 * a + 7 * b)) for a in np.linspace(0, 1, k + 1)] for b in np.linspace(0, 1, k + 1)]
        U = [[(a, b) for a in np.linspace(0, 1, k + 1)] for b in np.linspace(0, 1, k + 1)]
        for sg in (1, -1):
            surf(g, G_, AT, U, False, out=lambda Z: np.broadcast_to(n * sg, Z.shape), cell=LEAF)
    for i in range(24):
        t = i * 2.39996; q = .25 + .75 * (i / 24); h = .175 * (1 - q * .72) + r.uniform(0, .03); e = V(math.cos(t), 0, math.sin(t)); p = base + e * (.035 + .115 * q) + V(0, h, 0); g.curve([base + e * .015, base + e * (.02 + .06 * q) + V(0, h * .75, 0), p], .0032, "tk_zielen", 6, 3); leaf(p, e * (.35 + .55 * q) + V(0, 1, 0), e + V(0, .1, 0), r.uniform(.088, .112))
    for i in range(6):
        t = i * 2.2 + .5; e = V(math.cos(t), 0, math.sin(t)) * (.03 + .055 * (i % 3) / 2); o = base + e * 1.5 + V(0, .235 + .03 * (i % 2), 0); g.curve([base + e * .3, base + e + V(0, .14, 0), o], .0034, "tk_oliwka", 6, 3); c = ("bl_czerwona", "bl_czerwona", "bl_roz")[i % 3]
        for j in range(19):                                              # kula z pięciopłatkowych kwiatków
            a = j * 2.39996; y = 1 - 1.5 * (j + .5) / 19; k = math.sqrt(max(0, 1 - y * y)); d = V(k * math.cos(a), y, k * math.sin(a)); u = unit(np.cross(d, (.2, .3, 1))); v = np.cross(d, u); q = o + d * .027
            for z in range(5):
                b = TAU * z / 5 + j; w = u * math.cos(b) + v * math.sin(b); s = u * -math.sin(b) + v * math.cos(b); g.poly([q, q + w * .008 + s * .006 + d * .003, q + w * .0145 + d * .005, q + w * .008 - s * .006 + d * .003], "@" + c, d)
            g.ball(*(q + d * .003), .0026, .0026, .0026, "bl_zolta" if "bl_zolta" in I.MATS else "zolty", 6, 4)


@item(HOME)
def skrzynka_tel(g):
    """Skrzynka telekomunikacyjna na ścianie (początek = środek na licu ściany): drzwiczki na zawiasach, naklejka, plątanina kabli w rurce."""
    f = g.front(0); s = "tk_szary"; F.rb(f, -.155, .155, -.205, .205, 0, .085, "@" + s, .012, True); F.rb(f, -.140, .140, -.190, .190, .082, .096, "@alu", .008, True); F.rb(f, -.122, .122, -.172, .172, .093, .099, "@" + s, .006, True)
    F.rb(f, -.175, .175, .200, .216, 0, .120, "@stal_ciemna", .006, True); F.rb(f, -.165, .165, .192, .204, 0, .106, "@" + s, .005, True)
    for y in (-.13, .13):
        F.lathe(g, f.P(-.146, y - .024, .092), V(0, 1, 0), [(0, 0), (.0085, 0), (.0085, .015), (.0070, .016), (.0070, .032), (.0085, .033), (.0085, .048), (0, .048)], "@stal_jasna", 14)
    F.lathe(g, f.P(.105, .0, .098), f.n, [(.016, 0), (.015, .004), (.010, .005), (.010, .004), (0, .004)], "@stal_jasna", 20); F.rb(f, .1025, .1075, -.007, .007, .101, .104, "@czarny", .001)
    for i in range(4):
        F.rb(f, -.095, .045, .142 - i * .017, .149 - i * .017, .097, .1035, "@stal_ciemna", .002, True)
    decal(g, f.P(-.012, -.045, .1000), f.n, (0, 1, 0), .190, .142, TELCO, .05)
    for x, y in ((-.115, .165), (.115, .165), (-.115, -.165), (.115, -.165)):
        g.screw(f, x, y, .099, .006, "stal_jasna")
    F.lathe(g, f.P(0, -.232, .045), V(0, 1, 0), [(.040, 0), (.044, .004), (.044, .024), (.036, .030)], "@guma_sucha", 22); F.lathe(g, f.P(0, -1.22, .045), V(0, 1, 0), [(.030, 0), (.030, .66), (.034, .665), (.034, .69), (.030, .69)], "@stal_ciemna", 22)
    for i, (u, c) in enumerate(((-.022, "czarny"), (-.007, "bl_czerwona"), (.008, "bl_niebieska"), (.022, "zolty"), (.0, "czarny"))):   # kable widać między skrzynką a rurką
        k = (-1) ** i * (.02 + .008 * i); g.curve([f.P(u, -.225, .045 + .012 * math.sin(i * 2)), f.P(u + k, -.30, .062 + .006 * i), f.P(u * 1.5 - k * .9, -.40, .070 - .004 * i), f.P(u + k * .5, -.48, .052), f.P(u * .7, -.545, .045)], .0075, c, 9, 6)
    for y in (-.70, -1.05):
        F.rb(f, -.050, .050, y - .012, y + .012, 0, .008, "@stal_jasna", .003, True); g.curve([f.P(-.034, y, .006), f.P(-.036, y, .050), f.P(0, y, .080), f.P(.036, y, .050), f.P(.034, y, .006)], .0055, "stal_jasna", 8, 5); [g.screw(f, x, y, .008, .005, "stal_ciemna") for x in (-.043, .043)]


@item(HOME)
def panel_alarmu(g):
    """Panel alarmu: ekranik z odliczaniem, podświetlane klawisze, głośnik (początek = środek na licu ściany)."""
    f = g.front(0); F.rb(f, -.110, .110, -.165, .165, 0, .010, "@stal_ciemna", .006, True); F.rb(f, -.104, .104, -.158, .158, .006, .034, "@bl_biala", .014, True); F.rb(f, -.086, .086, .046, .138, .030, .038, "@lakier", .006, True); decal(g, f.P(0, .092, .0386), f.n, (0, 1, 0), .156, .078, SCREEN)
    for i in range(12):
        x, y = -.052 + (i % 3) * .052, .012 - (i // 3) * .038; F.rb(f, x - .021, x + .021, y - .015, y + .015, .030, .042, "@" + ("bl_czerwona" if i == 9 else "bl_zielona" if i == 11 else "tk_krem"), .006, True); a, b = i % 3 / 3, i // 3 / 4; decal(g, f.P(x, y, .0424), f.n, (0, 1, 0), .030, .024, KEYS, 0, (a + .05, b + .02, a + 1 / 3 - .05, b + .23))
    for x, c in ((.066, "dioda_czerwona"), (.084, "dioda_zielona")):
        g.ball(*f.P(x, .149, .034), .0048, .0048, .004, c, 12, 7)
    for i in range(7):
        for j in range(2):
            F.lathe(g, f.P(-.082 + i * .011, .145 + j * .0085, .0335), f.n, [(.0030, 0), (0, .0006)], "@czarny", 8)
    F.rb(f, -.030, .030, -.150, -.141, .032, .036, "@mosiadz", .002, True)


@item(HOME)
def sejf_domowy(g):
    """Stary pancerny sejf: nity, mosiężna tabliczka, pokrętło z cyframi, koło z ramionami, rygle (Drzwiczki_*), w środku czerwony aksamit i półka."""
    s, fr = "sejf_lakier", "sejf_front"; w, h, d = .27, .56, .19; f = g.front(d)
    for p in ((-w, -w + .042, .030, h), (w - .042, w, .030, h), (-w, w, .030, .070), (-w, w, h - .042, h)):
        g.pad(*p, -d, d, s, .014)
    g.pad(-w + .01, w - .01, .035, h - .01, -d, -d + .03, s, .006); F.rb(g.front(-d + .031), -w + .04, w - .04, .066, h - .042, 0, .004, "@sk_bordo", .001); F.rb(f, -w + .040, w - .040, .066, .074, -2 * d + .04, -.034, "@sk_bordo", .002, True)
    for x in (-w + .041, w - .043):
        F.rb(f, x, x + .003, .070, h - .043, -2 * d + .04, -.034, "@sk_bordo", .001, True)
    for x in (-w + .055, w - .055):                                       # lwie łapy
        for z in (-d + .055, d - .040):
            g.turn(x, 0, z, [(0, 0), (.030, 0), (.036, .006), (.036, .016), (.026, .026), (.026, .036)], "mosiadz", 20)
            if z > 0:
                [g.ball(x + k * .020, .009, z + .030 - abs(k) * .006, .011, .010, .013, "mosiadz", 10, 7) for k in (-1, 0, 1)]
    for sx in (-1, 1):                                                   # okucia i nity na bokach
        b = g.front(0); X = sx * w
        for z in (-d + .030, d - .034):
            for i in range(6):
                g.turn(X, .085 + i * .088, z, [(.0080, 0), (.0070, .004), (.0035, .006), (0, .0065)], "stal_ciemna", 12, (sx, 0, 0))
    for x in np.linspace(-w + .035, w - .035, 6):
        for z in (-d + .030, d - .034):
            g.turn(x, h, z, [(.0080, 0), (.0070, .004), (.0035, .006), (0, .0065)], "stal_ciemna", 12)
    with F.leaf(g, f, -w + .012, w - .012, .042, h - .014, False, (0, .075, -.18)):
        F.rb(f, -w + .012, w - .012, .042, h - .014, 0, .036, "@" + s, .012, True); F.rb(f, -w + .040, w - .040, .070, h - .042, .032, .042, "@" + fr, .008, True); F.rb(f, -w + .045, w - .045, .078, h - .050, -.032, .001, "@stal_ciemna", .005, True)
        q = [f.P(a, b, .0425) for a, b in ((-w + .054, .084), (w - .054, .084), (w - .054, h - .056), (-w + .054, h - .056))]        # mosiężna listwa z rozetkami
        for a, b in zip(q, q[1:] + q[:1]):
            g.curve([a, (a + b) / 2, b], .0028, "mosiadz", 7, 1)
        for p in q:
            F.lathe(g, p, f.n, [(.011, 0), (.010, .004), (.005, .006), (0, .0065)], "@mosiadz", 14)
        for y in (.15, .29, .43):                                         # rygle od strony zamka
            F.lathe(g, f.P(-w + .045, y, -.016), V(-1, 0, 0), [(.0145, 0), (.0145, .024), (.011, .030), (0, .030)], "@stal_jasna", 16); F.rb(f, -w + .046, -w + .062, y - .020, y + .020, -.034, .0, "@mosiadz", .003, True)
        o = f.P(.060, .345, .042); F.lathe(g, o, f.n, [(.070, 0), (.070, .004), (.064, .009), (.060, .010)], "@mosiadz", 40); F.lathe(g, o, f.n, [(.060, .002), (.059, .013), (.056, .0145), (0, .0145)], "@lakier", 40); decal(g, o + f.n * .0150, f.n, (0, 1, 0), .112, .112, DIAL)
        F.lathe(g, o + f.n * .014, f.n, [(.030, 0), (.028, .006), (.025, .024), (.022, .028), (0, .029)], "@stal_jasna", 32)
        for i in range(20):
            a = TAU * i / 20; e = V(math.cos(a), math.sin(a), 0); g.curve([o + e * .0285 + f.n * .019, o + e * .0255 + f.n * .038], .0022, "stal_ciemna", 5, 1)
        F.lathe(g, o + f.n * .042, f.n, [(.012, 0), (.010, .003), (0, .004)], "@bl_czerwona", 18); g.poly([f.P(.060 - .006, .345 + .076, .046), f.P(.060 + .006, .345 + .076, .046), f.P(.060, .345 + .063, .054)], "@bl_czerwona", f.n)
        o = f.P(-.085, .345, .042); F.lathe(g, o, f.n, [(.034, 0), (.033, .005), (.022, .009), (.018, .022), (.018, .030), (.026, .034), (.026, .044), (.020, .050), (.010, .054), (0, .054)], "@stal_jasna", 26)
        for i in range(3):                                               # koło: trzy ramiona z gałkami
            a = TAU * i / 3 + .52; e = V(math.cos(a), math.sin(a), 0); g.snake([o + f.n * .039 + e * .016, o + f.n * .041 + e * .045, o + f.n * .046 + e * .072], [.0085, .0065, .0055], "stal_jasna", 12); g.ball(*(o + f.n * .047 + e * .080), .0155, .0155, .0155, "lakier", 18, 11)
        decal(g, f.P(0, .160, .0445), f.n, (0, 1, 0), .215, .084, PLATE); F.rb(f, -.110, .110, .115, .205, .040, .0438, "@mosiadz", .002, True)
        for y in (.085, .445):                                           # zawiasy
            F.lathe(g, f.P(w - .018, y, .022), V(0, 1, 0), [(0, 0), (.010, .002), (.015, .006), (.015, .026), (.0125, .028), (.0125, .032), (.015, .034), (.015, .054), (.010, .058), (0, .060)], "@mosiadz", 18)


# --- narzędzia z darkwebu ---
@item(TOOLS)
def wytrychy(g):
    """Skórzany futerał „Trust me, I'm a dentist”: siedem wytrychów w przegródkach, klapka i pasek ze sprzączką."""
    n = 18; X = np.linspace(-.128, .128, n + 1); z = lambda x, k: .003 + .0035 * math.sin(x * 26 + k); pf = [(-.082, 0), (-.080, .004), (-.074, .0062), (.0, .0062), (.074, .0062), (.080, .004), (.082, 0)]
    surf(g, [[V(x, b + z(x, 0) * .4, a) for x in X] for a, b in pf], "sk_braz", (.256, .17), False, out=lambda P: np.broadcast_to(V(0, 1, 0), P.shape)); g.pad(-.126, .126, 0, .003, -.080, .080, "drewno_ciemne", .0015)
    surf(g, [[V(x, b + .003 * abs(math.sin((x + .128) / .256 * 7 * math.pi)), a) for x in np.linspace(-.124, .124, 57)] for a, b in ((.006, .0075), (.0065, .0125), (.012, .0135), (.060, .0125), (.068, .011), (.070, .006))], "sk_braz", (.25, .07), False, out=lambda P: np.broadcast_to(V(0, 1, 0), P.shape))
    for i in range(8):
        x = -.124 + .248 * i / 7; seam(g, [V(x, .0110, .010), V(x, .0110, .066)], [(0, 1, 0)] * 2, "sznurek_zloty", .0085, .0060, .0009, .0004)
    for a in (-.077, .077):
        seam(g, [V(-.122, .0080, a), V(.122, .0080, a)], [(0, 1, 0)] * 2, "sznurek_zloty", .0100, .0070, .0010, .0002)
    decal(g, (0, .0185, .038), (0, 1, 0), (0, 0, -1), .150, .050, POUCH)
    tips = [[(0, -.058), (.004, -.066)], [(0, -.050), (.004, -.056), (-.001, -.062), (.004, -.068)], [(0, -.062), (-.004, -.067), (.0, -.072), (.004, -.067), (0, -.062)], [(0, -.054), (.007, -.060)], [(0, -.050), (-.004, -.055), (.003, -.060), (-.003, -.065), (.002, -.070)], [(0, -.060), (.0, -.072)], [(0, -.050), (.006, -.052), (.006, -.062)]]
    for i, t in enumerate(tips):
        x = -.106 + i * .0354; c = ("lom_czerwony", "narz_zolty", "turkus")[i % 3]; g.snake([V(x, .0125, .030), V(x, .0140, .004), V(x, .0140, -.012), V(x, .0130, -.020)], [.0058, .0062, .0058, .0040], c, 10); g.ring((x, .0135, -.016), (0, 0, 1), .0046, .0011, "stal_jasna", 12, 5); g.curve([V(x, .0128, -.018), V(x, .0120, -.036)] + [V(x + a, .0118, b) for a, b in t], .0015, "stal_jasna", 7, 4)
    surf(g, [[V(.124 + a + .030 * (k / 8), .004 + .012 * math.sin(math.pi * k / 8), b) for k in range(9)] for a, b in ((0, -.012), (0, -.011), (0, .011), (0, .012))], "sk_braz", (.05, .024), False, out=lambda P: np.broadcast_to(V(0, 1, 0), P.shape)); g.curve([V(.150, .006, -.016), V(.166, .006, -.016), V(.166, .006, .016), V(.150, .006, .016)], .0022, "mosiadz", 7, 1, True)


@item(TOOLS)
def wytrych_auto(g):
    """Wytrych do aut: płaska blacha z haczykiem i ząbkami, czerwona rączka owinięta taśmą, do tego śrubokręt i breloczek-kostki. Leży, końcówka w -Z."""
    y = .012; n = 14                                                     # sprężysta blacha: lekko wygięta, z wyciętymi hakami
    L = np.linspace(-.300, .090, n); bow = lambda z: y + .010 * math.sin((z + .300) / .390 * math.pi)
    for z0, z1 in zip(L, L[1:]):
        g.soft_hexa([[[V(x, bow(z) + h, z) for z in (z0, z1)] for h in (-.0011, .0011)] for x in (-.0130, .0130)], "@stal_jasna", b=.0004)
    for s, z, d in ((1, -.262, 1), (-1, -.214, 1), (1, -.166, 1)):       # ząbki po bokach
        g.soft_hexa([[[V(s * (.0125 + q * .0105), bow(z) + h, z + (k - .5) * .013 + q * .009 * d) for k in (0, 1)] for h in (-.0011, .0011)] for q in (0, 1)], "@stal_jasna", b=.0004)
    g.curve([V(0, bow(-.300), -.298), V(.004, y - .002, -.322), V(.016, y - .001, -.334), V(.026, y + .002, -.322), V(.022, y + .004, -.306)], .0024, "stal_jasna", 8, 5)
    g.pad(-.0210, .0210, y - .0085, y + .0105, .070, .196, "lom_czerwony", .0070)                          # rączka
    for i in range(6):
        g.pad(-.0218, .0218, y - .0090, y + .0112, .088 + i * .0165, .0945 + i * .0165, "guma_sucha", .0030)
    g.pad(-.0224, .0224, y - .0096, y + .0118, .060, .080, "stal_ciemna", .0040); g.pad(-.0226, .0226, y - .0098, y + .0120, .186, .199, "stal_ciemna", .0040)
    o = V(-.052, .0135, .020)                                            # śrubokręt: „kluczyk uniwersalny”
    g.turn(*(o + V(0, 0, .058)), [(0, 0), (.0100, .002), (.0125, .010), (.0118, .030), (.0135, .050), (.0128, .078), (.0090, .088), (0, .090)], "narz_zolty", 18, (0, 0, 1))
    for i in range(6):
        t = TAU * i / 6; e = V(math.cos(t), math.sin(t), 0); g.curve([o + V(0, 0, .072) + e * .0122, o + V(0, 0, .128) + e * .0128], .0019, "guma_sucha", 6, 1)
    g.snake([o + V(0, 0, .060), o + V(0, 0, -.040), o + V(0, 0, -.120)], [.0046, .0044, .0044], "stal_jasna", 12)
    g.soft_hexa([[[o + V(x * (.0062 if q else .0044), h * (.0010 if q else .0040), -.120 - q * .022) for q in (0, 1)] for h in (-1, 1)] for x in (-1, 1)], "@stal_jasna", b=.0006)
    g.ring((0, y + .001, .204), (0, 1, 0), .0110, .0017, "mosiadz", 18, 7)                                 # kółko z puchatymi kostkami
    for i, (dx, dz, a) in enumerate(((.026, .238, 24), (-.014, .250, -31))):
        c = V(dx, .0165, dz); g.curve([V(0, y + .001, .214), V(dx * .5, y + .006, .222), c + V(0, .004, -.010)], .0011, "sznurek_zloty", 6, 4)
        r = .0165; q = math.radians(a); U, W = V(math.cos(q), 0, math.sin(q)), V(-math.sin(q), 0, math.cos(q)); Y = V(0, 1, 0)
        g.soft_hexa([[[c + U * u * r + Y * v * r + W * w * r for w in (-1, 1)] for v in (-1, 1)] for u in (-1, 1)], "@bl_biala" if i else "@lom_czerwony", b=.0014)
        dot = "lakier" if i else "bl_biala"
        for u, w in (((-.5, -.5), (.5, .5), (0, 0)) if i else ((-.5, -.5), (.5, .5), (-.5, .5), (.5, -.5))):
            g.turn(*(c + U * u * r + W * w * r + Y * (r - .0006)), [(.0030, 0), (.0030, .0009), (0, .0011)], dot, 10)
        for u in (-.45, .45):
            g.turn(*(c + W * (r - .0006) + U * u * r + Y * u * r), [(.0030, 0), (.0030, .0009), (0, .0011)], dot, 10, tuple(W))


@item(TOOLS)
def lom(g):
    """Czerwony łom: sześciokątny pręt, wytarty pazur i dłuto, gumowa owijka, etykieta „KNOCK KNOCK”."""
    path = cat([V(-.300, .016, 0), V(-.10, .016, 0), V(.12, .016, 0), V(.215, .017, 0), V(.262, .024, 0), V(.292, .048, 0), V(.302, .080, 0), V(.292, .112, 0)], 6); R0 = .0140; T = unit(np.gradient(path, axis=0)); P = []
    for p, t in zip(path, T):
        u = np.cross((0, 0, 1), t); P.append([p + (u * math.cos(TAU * j / 12) + V(0, 0, 1) * math.sin(TAU * j / 12)) * R0 * (1.0 if j % 2 == 0 else .93) for j in range(12)])
    surf(g, P, "lom_czerwony", (.09, .7), True, out=lambda Z: Z - path[:, None]); tip, tt = path[-1], T[-1]; sd = np.cross((0, 0, 1), tt)
    for s in (-1, 1):                                                    # rozdwojony pazur
        a = [(0, .0125, .0125, .000), (.020, .0130, .0095, .003), (.042, .0120, .0060, .007), (.066, .0080, .0022, .010)]; G_ = [[tip + tt * (q * .75) + sd * (q * q * 7.5) + V(0, 0, s * (c0 + (.5 if j in (1, 2) else -.5) * w * 1.0 + .5 * w)) + sd * (h * (.5 if j < 2 else -.5)) for j in range(4)] for q, w, h, c0 in a]; surf(g, G_, "stal_jasna", (.05, .07), True, out=lambda Z: Z - Z.mean(1, keepdims=True)); g.poly(G_[-1], "@stal_jasna", tt)
    G_ = [[V(-.298 - q, .016 + y * h, z * w) for y, z in ((1, 1), (1, -1), (-1, -1), (-1, 1))] for q, h, w in ((0, .0125, .0125), (.022, .0115, .0170), (.046, .0065, .0215), (.066, .0012, .0225))]; surf(g, G_, "stal_jasna", (.08, .07), True, out=lambda Z: Z - Z.mean(1, keepdims=True)); g.poly(G_[-1], "@stal_jasna", V(-1, 0, 0))
    C = [V(-.232 + .150 * i / 60, .016 + .0150 * math.cos(i * .95), .0150 * math.sin(i * .95)) for i in range(61)]; g.turn(-.236, .016, 0, [(.0145, 0), (.0160, .003), (.0160, .155), (.0145, .158)], "guma_sucha", 20, (1, 0, 0)); g.curve(C, .0032, "stal_ciemna", 6, 1)
    m = 10; [g.poly([V(.02 + a * .110, .016 + .0152 * math.cos(t), .0152 * math.sin(t)) for a, t in ((0, t0), (1, t0), (1, t1), (0, t1))], "@" + AT, V(0, math.cos((t0 + t1) / 2), math.sin((t0 + t1) / 2)), uv2=[((BAR % 4 + a) / 4, (BAR // 4 + b) / 4) for a, b in ((.01, i / m * .98 + .01), (.99, i / m * .98 + .01), (.99, (i + 1) / m * .98 + .01), (.01, (i + 1) / m * .98 + .01))]) for i in range(m) for t0, t1 in ((-1.0 + 2.4 * i / m, -1.0 + 2.4 * (i + 1) / m),)]


@item(TOOLS)
def nozyce(g):
    """Nożyce do prętów: kute szczęki, przegub ze śrubami, długie żółte ramiona i gumowe rączki."""
    y = .020
    for s in (-1, 1):
        g.snake([V(s * .020, y, -.050), V(s * .030, y, -.010), V(s * .044, y, .08), V(s * .066, y, .20), V(s * .070, y, .235)], [.0100, .0115, .0120, .0120, .0120], "narz_zolty", 16); g.snake([V(s * .0690, y, .215), V(s * .0715, y, .250), V(s * .0715, y, .310), V(s * .0690, y, .352)], [.0165, .0175, .0165, .0190], "guma_sucha", 18)
        for i in range(7):
            g.ring((s * .0714, y, .236 + i * .0155), (0, 0, 1), .0168, .0022, "stal_ciemna", 18, 6)
        prof = [(.0015, -.108), (.0015, -.186), (.0060, -.196), (.0190, -.180), (.0330, -.150), (.0370, -.120), (.0360, -.085), (.0300, -.050), (.0120, -.042), (.0040, -.060)]; c = V(s * .016, y, -.115); rows = []      # szczęka
        for h, k in ((-.0135, .90), (-.0110, .985), (-.004, 1), (.004, 1), (.0110, .985), (.0135, .90)):
            rows.append([V(s * a, y, b) * 1 + (V(s * a, y, b) - c) * (k - 1) + V(0, h, 0) for a, b in prof])
        surf(g, rows, "stal_ciemna", (.3, .03), True, out=c); [g.poly(rows[q], "@stal_ciemna", V(0, (-1, 1)[q == -1], 0)) for q in (0, -1)]
        g.soft_hexa([[[V(s * (.0008 + x * .010), y + v * .0085, -.110 - z * .074) for z in (0, 1)] for v in (-1, 1)] for x in (0, 1)], "@stal_jasna", b=.002)
    for v in (-1, 1):                                                    # płytki przegubu i śruby
        g.pad(-.034, .034, y + v * .0165 - .003, y + v * .0165 + .003, -.086, -.030, "stal_jasna", .0028)
        for x, z, r in ((0, -.066, .0115), (-.022, -.046, .0085), (.022, -.046, .0085)):
            g.turn(x, y + v * .0190, z, [(r, 0), (r, .005), (r * .8, .0075), (0, .008)], "mosiadz", 6 if r < .01 else 18, (0, v, 0))
    decal(g, (0, y + .0202, -.0375), (0, 1, 0), (0, 0, -1), .030, .012, HUSH)


@item(TOOLS)
def wiertarka(g):
    """BORING MOLE: wiertarka na magnesie z pyskiem i oczami kreta, zegarem OUCH, uchwytem i spiralnym wiertłem (+Z)."""
    c = "lom_czerwony"; g.pad(-.082, .082, 0, .026, -.110, .085, "stal_ciemna", .008); g.pad(-.074, .074, .0, .006, -.102, .077, "guma_sucha", .002)
    for x in (-.066, .066):
        for z in (-.094, .069):
            g.turn(x, .025, z, [(.0075, 0), (.0075, .005), (.005, .007), (0, .007)], "mosiadz", 6)
    g.pad(-.066, .066, .022, .160, -.112, .046, c, .030, .005); g.pad(-.070, .070, .066, .104, -.116, .020, "stal_ciemna", .010); a = (0, 0, 1)
    g.turn(0, .088, .036, [(.050, 0), (.052, .006), (.050, .018), (.046, .020)], "stal_ciemna", 32, a); g.turn(0, .088, .050, [(.046, 0), (.044, .016), (.036, .034), (.034, .046), (.028, .052)], "stal_jasna", 32, a); g.turn(0, .088, .098, [(.024, 0), (.026, .004), (.026, .024), (.022, .034), (.014, .040), (0, .040)], "stal_ciemna", 26, a)
    for i in range(12):
        t = TAU * i / 12; e = V(math.cos(t), math.sin(t), 0); g.curve([V(0, .088, .104) + e * .0258, V(0, .088, .122) + e * .0258], .0022, "stal_jasna", 5, 1)
    L = np.linspace(0, 1, 34); surf(g, [[V(0, .088, .136 + .092 * t) + V(math.cos(b), math.sin(b), 0) * ((.0100 if t < .86 else .0100 * (1 - t) / .14 + .0002) * (1 - .34 * max(0, math.cos(2 * b - t * 17)) ** 2)) for b in (TAU * j / 20 for j in range(20))] for t in L], "stal_jasna", (.06, .09), True, out=lambda Z: Z - np.stack([np.zeros(34), np.full(34, .088), .136 + .092 * L], 1)[:, None])
    for s in (-1, 1):                                                    # oczy kreta
        o = V(s * .027, .158, .026); g.ball(*o, .0165, .0175, .0150, "bl_biala", 20, 12); g.ball(*(o + V(-s * .003, .001, .0125)), .0070, .0080, .0040, "lakier", 14, 8); g.ball(*(o + V(-s * .001, .005, .0158)), .0020, .0020, .0014, "bl_biala", 8, 5)
        g.curve([o + V(-s * .012, .020, .004), o + V(s * .004, .023, .006), o + V(s * .017, .016, .002)], .0034, "stal_ciemna", 7, 4); decal(g, (s * .0706, .085, -.050), (s, 0, 0), (0, 1, 0), .090, .036, MOLE)
        o = V(s * .064, .132, -.030); g.turn(*o, [(.020, 0), (.022, .003), (.022, .009), (.019, .010)], "stal_jasna", 26, (s, 0, 0)); decal(g, o + V(s * .0085, 0, 0), (s, 0, 0), (0, 1, 0), .038, .038, GAUGE)
    f = g.front(-.112, 0, True); F.lathe(g, f.P(0, .125, .0), f.n, [(.026, 0), (.026, .005), (.022, .007), (.021, .002), (0, .002)], "@stal_ciemna", 26); [g.curve([f.P(-.019 + abs(i) * .002, .125 + i * .0065, .005), f.P(.019 - abs(i) * .002, .125 + i * .0065, .005)], .0018, "stal_jasna", 5, 1) for i in range(-2, 3)]
    g.snake([V(0, .150, -.094), V(0, .195, -.092), V(0, .212, -.055), V(0, .206, -.018), V(0, .160, -.006)], [.0125, .0120, .0125, .0120, .0120], "guma_sucha", 16); [g.ring((0, .2108 - .0006 * abs(i) ** 2, -.055 + i * .0095), (0, .02 * i, 1), .0122, .0020, "stal_ciemna", 16, 6) for i in range(-3, 4)]
    g.pad(-.007, .007, .196, .203, -.030, -.012, "bl_czerwona", .003); g.curve([V(-.03, .040, -.112), V(-.055, .020, -.150), V(-.01, .007, -.180), V(.06, .007, -.165), V(.095, .007, -.115), V(.105, .007, -.05)], .0055, "guma_sucha", 9, 6)


@item(TOOLS)
def zagluszacz(g):
    """Domowy zagłuszacz „SHUSH-O-TRON”: krótkofalówka z trzema antenami, ekranem, pokrętłami i taśmą klejącą."""
    g.pad(-.068, .068, 0, .150, -.026, .026, "stal_ciemna", .014, .002); f = g.front(.026); F.rb(f, -.058, .058, .070, .134, -.002, .005, "@lakier", .006, True); decal(g, f.P(0, .102, .0056), f.n, (0, 1, 0), .100, .050, SCOPE)
    for i, x in enumerate((-.040, 0, .040)):                              # pokrętła
        F.lathe(g, f.P(x, .047, 0), f.n, [(.0155, 0), (.0155, .003), (.0120, .005), (.0112, .014), (.0095, .016), (0, .016)], "@" + ("lom_czerwony", "narz_zolty", "turkus")[i], 22); a = (.7, -.4, .2)[i]; g.curve([f.P(x, .047, .0165), f.P(x + .010 * math.sin(a), .047 + .010 * math.cos(a), .0165)], .0014, "bl_biala", 5, 1)
        h = (.115, .150, .125)[i]; t = (.12, 0, -.10)[i]; d = V(-t, 1, 0); d /= np.linalg.norm(d); o = V(x, .146, -.004); g.turn(*o, [(.0110, 0), (.0110, .012), (.0090, .016), (.0080, .022)], "mosiadz", 18, tuple(d)); g.turn(*(o + d * .018), [(.0068, 0), (.0060, h), (.0068, h + .003), (.0068, h + .010), (.0045, h + .014), (0, h + .015)], "guma_sucha", 14, tuple(d))
        [g.ring(o + d * (.034 + k * .010), tuple(d), .0062, .0014, "stal_ciemna", 12, 5) for k in range(int(h * 60))]
    decal(g, f.P(0, .0165, .0022), f.n, (0, 1, 0), .076, .024, HUSH, -.03)
    for y, r in ((.1435, .06),):                                         # taśma na rogu
        pass
    b = g.front(-.026, 0, True); F.rb(b, -.040, .040, .020, .110, -.001, .004, "@guma_sucha", .004, True); [g.screw(b, x, y, .004, .0045, "stal_jasna") for x in (-.033, .033) for y in (.027, .103)]; F.rb(b, .046, .054, .030, .135, 0, .010, "@stal_jasna", .003, True)
    g.ball(.054, .1425, .0225, .0045, .0045, .0040, "dioda_czerwona", 12, 7); rope(g, [V(-.062, .138, 0), V(-.092, .118, .010), V(-.098, .060, .018), V(-.080, .030, .010), V(-.066, .044, 0)], .0040, "sznurek_zloty", 8, 6, tex=.04)


def strip_nose(c):
    """Nos i wąsy robotnika nie liczą się do obwodu głowy - wystają przez kominiarkę."""
    return ((c[:, 2] > .135) & (np.abs(c[:, 0]) < .075) & (c[:, 1] < -.095) & (c[:, 1] > -.225)) | ((c[:, 2] > .115) & (np.abs(c[:, 0]) < .19) & (c[:, 1] < -.18) & (c[:, 1] > -.30)) | (c[:, 1] < -.315)


def _mouth(n=60):
    """Jeden otwór na nos i wąsy: u góry wąski na nos, niżej szeroki na całe wąsy i brodę."""
    p = [(0, -.100), (.044, -.106), (.068, -.136), (.084, -.170), (.124, -.198), (.146, -.232), (.128, -.264), (.072, -.283), (0, -.288)]; p = p + [(-x, y) for x, y in p[-2:0:-1]]; c = cat([(*q, 0) for q in p], 8, True)[:, :2]; return c[np.linspace(0, len(c), n, endpoint=False).astype(int)]


def _inside(P, q):
    x, y = q; a, b = P, np.roll(P, -1, 0); k = (a[:, 1] > y) != (b[:, 1] > y); return (np.sum(x < (b[k, 0] - a[k, 0]) * (y - a[k, 1]) / (b[k, 1] - a[k, 1]) + a[k, 0]) % 2) == 1


def _eyes(g, fit, c):
    """Oczy robotnika: płasko osadzone w twarzy, przymrużone, z powiekami i brwiami w kolorach gracza."""
    for s in (-1, 1):
        x, y = s * .069, -.045; q = np.nanmean(fit.ray((0, 0, 0) + c, unit(V(x, y, .15) - c)[None])); o = c + unit(V(x, y, .15) - c) * q; nn = unit(V(s * .34, .02, 1)); uu = unit(V(0, 1, 0) - nn * nn[1]); ss = np.cross(uu, nn); A, B_, D_ = .0360, .0340, .0120
        cap = lambda k, y0, y1, d, a=1.0: [[o - nn * .0020 + ss * (A * k * math.sin(u) * math.cos(v)) + uu * (B_ * k * math.sin(v)) + nn * ((D_ + d) * math.cos(u) * math.cos(v)) for u in np.linspace(-math.pi / 2, math.pi / 2, 17)] for v in np.linspace(y0, y1, 9)]
        surf(g, cap(1, -math.pi / 2, math.pi / 2, 0), "bialko", (.05, .05), False, out=o - nn * .03)
        for r, z, m_, dx in ((.0172, .0004, "teczowka", 0), (.0092, .0009, "lakier", 0)):                                            # tęczówka i źrenica leżą na gałce
            t = [(-s * .0045 + dx + r * math.cos(a), -.0015 + r * 1.06 * math.sin(a)) for a in (TAU * i / 22 for i in range(22))]; h = lambda a, b: o - nn * .0020 + ss * a + uu * b + nn * (D_ * math.sqrt(max(.02, 1 - (a / A) ** 2 - (b / B_) ** 2)) + z); ctr = h(-s * .0045, -.0015); ring = [h(*p) for p in t]
            for i in range(22):
                g.poly([ctr, ring[i], ring[(i + 1) % 22]], "@" + m_, nn, normals=[nn] * 3)
        h1 = o + ss * (-s * .0045 + .0045) + uu * .0042 + nn * (D_ + .0002); g.poly([h1 + (ss * math.cos(a) + uu * math.sin(a)) * .0030 for a in (TAU * i / 10 for i in range(10))], "@bialko", nn)
        up = cap(1.06, .33, math.pi / 2, .0024); lo = cap(1.06, -math.pi / 2, -.62, .0020)                                             # powieki
        tilt = lambda G_, k: [[p + uu * (k * float((p - o) @ ss) * s) for p in row] for row in G_]; up, lo = tilt(up, .16), tilt(lo, .05)
        surf(g, up, "skora_gracza", (.05, .03), False, out=o - nn * .03); surf(g, lo, "skora_gracza", (.05, .02), False, out=o - nn * .03); g.curve([p + nn * .0004 for p in up[0]], .0016, "rzesy", 6, 1)
        w = [o + ss * (s * a) + uu * b + nn * d for a, b, d in ((-.027, .0290, .0125), (-.008, .0325, .0135), (.015, .0355, .0110), (.034, .0310, .0040))]; g.snake(w, [.0042, .0056, .0050, .0026], "brwi_gracza", 10)


@item(TOOLS)
def oczy_robotnika(g):
    """To samo spojrzenie bez kasku i kominiarki."""
    _eyes(g, Fit("robotnik_glowa", strip_nose), V(0, -.120, -.010))


def _mask(g):
    """Kominiarka na głowę robotnika: gęsta dzianina po kształcie czaszki, jeden otwór na nos i wąsy, gruby golf na szyi.
    Bez otworu na oczy: na co dzień i tak zasłania je kask."""
    fit = Fit("robotnik_glowa", lambda t: strip_nose(t) | (np.abs(t[:, 0]) > .176) & (t[:, 1] > -.26)); c = V(0, -.120, -.010); n, m = 144, 84; az = np.linspace(0, TAU, n, endpoint=False); E = np.radians(np.linspace(-50, 90, m + 1)); D = dirs((0, 1, 0), az[None], E[:, None]); raw = fit.ray(c, D); q = np.pad(np.concatenate([raw[:, -2:], raw, raw[:, :2]], 1), ((2, 2), (0, 0)), "edge"); raw = np.where(np.isnan(raw), raw, np.nanmedian(np.stack([q[2 + a:2 + a + m + 1, 2 + b:2 + b + n] for a in range(-2, 3) for b in range(-2, 3)]), 0)); base = ease(raw, 1, 3)
    R = base.copy(); pad = lambda q: np.pad(np.concatenate([q[:, -1:], q, q[:, :1]], 1), ((1, 1), (0, 0)), "edge")                   # uszy i kark chowa shader (worker_outfit), więc dzianina idzie po czaszce
    for _ in range(26):
        q = pad(R); R = (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:] + 2 * R) / 6
    front = (np.cos(az)[None] * np.cos(E)[:, None]).clip(0, 1); R = np.maximum(R, (np.where(np.isnan(raw), 0, raw)) * (front > .35)); R[-1] = R[-2].mean(); R += .0085; top = np.clip((np.degrees(E) - 48) / 42, 0, 1)[:, None]
    P = c + D * R[..., None]; P[..., 1] += .0020 * np.sin(np.clip((-E[:, None] - .55) / .30, 0, 1) * TAU * 1.5 + np.sin(az * 2)[None]) * (np.degrees(E)[:, None] < -28)
    holes = [_mouth()]; Q = (P + np.roll(P, -1, 1)) / 2; Q = (Q[:-1] + Q[1:]) / 2; cut = np.array([[Q[i, j][2] > .04 and any(_inside(h, Q[i, j][:2]) for h in holes) for j in range(n)] for i in range(m)])
    surf(g, P, "dz_czarna", (.13 * 6, None), True, lambda i, j: cut[i, j], out=c)
    zs = lambda x, y, d=0.0: V(x, y, max((p[2] for p in (P[i, j] for i, j in near(x, y))), default=.15) + d)
    F_ = P[(P[..., 2] > .02)]
    def near(x, y):
        d = (P[..., 0] - x) ** 2 + (P[..., 1] - y) ** 2 + np.where(P[..., 2] > .02, 0, 9); k = np.argsort(d, axis=None)[:3]; return [np.unravel_index(i, d.shape) for i in k]
    def on(x, y):                                                        # punkt na masce nad (x, y): średnia ważona najbliższych oczek
        d = (F_[:, 0] - x) ** 2 + (F_[:, 1] - y) ** 2; k = np.argsort(d)[:6]; w = 1 / (d[k] + 1e-7); return V(x, y, float((F_[k, 2] * w).sum() / w.sum()))
    for h, r in zip(holes, (.0095,)):                              # wywinięte, obdziergane brzegi
        C = np.array([on(*q) for q in h]); C[:, 2] = (np.roll(C[:, 2], 1) + C[:, 2] * 2 + np.roll(C[:, 2], -1)) / 4; k = len(C); C = np.vstack([C, C[:1]]); T = unit(np.vstack([C[1:], C[1:2]]) - np.vstack([C[-2:-1], C[:-1]])); o = unit(C - c); s = np.cross(T, o); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]); L *= round(L[-1] / .065) * .065 / L[-1]
        surf(g, [[p + o_ * (math.sin(TAU * j / 10) * r * .75 + .0005) + s_ * math.cos(TAU * j / 10) * r for j in range(10)] for p, o_, s_ in zip(C, o, s)], "sc_czarny", [[(l, .013 * j / 10 * 3) for j in range(11)] for l in L], True, out=lambda Z: Z - C[:, None])
    N0 = P[0]; ec = unit(N0 * V(1, 0, 1)); prof = [(.030, -.002), (.026, .008), (.014, .014), (.000, .015), (-.012, .013), (-.018, .008), (-.024, .013), (-.036, .014), (-.044, .008), (-.044, -.004)]      # golf w dwóch wałkach
    front = ((ec[:, 2] + .2) / 1.2).clip(0, 1) ** 1.5; surf(g, [N0 + V(0, 1, 0) * (a - front * max(0, .014 - a) * .62)[:, None] + ec * (b - front * max(0, -a) * .25)[:, None] for a, b in prof], "sc_czarny", [[(.13 * 6 * j / n, .012 * i) for j in range(n + 1)] for i in range(len(prof))], True, out=lambda Z: Z - (N0 - ec * .02)[None])
    return c, E, az, R


@item(TOOLS)
def kominiarka_na_glowe(g):
    _mask(g)


@item(TOOLS)
def kominiarka(g):
    """Do ręki i na ziemię: ta sama, trochę mniejsza, stoi na golfie; w środku ciemno."""
    with g.at((0, .222, 0), k=.62):
        c, E, az, R = _mask(g); D = dirs((0, 1, 0), az[None], E[:, None]); P = c + D * (R - .012)[..., None]; surf(g, P[::4, ::4], "granat_ciemny", (.5, .5), True, out=lambda Z: c - Z)


def _lamp(g, o, n, up, k=1.0):
    """Główka czołówki na uchylnym uchwycie."""
    n, up = unit(n), unit(np.asarray(up, float)); s = np.cross(up, n); M = lambda x, y, z: o + (s * x + up * y + n * z) * k; hexa = lambda x0, x1, y0, y1, z0, z1, m, b=.006: g.soft_hexa([[[M(x, y, z) for z in (z0, z1)] for y in (y0, y1)] for x in (x0, x1)], "@" + m, b=b)
    hexa(-.034, .034, -.026, .026, .000, .012, "guma_sucha", .005); hexa(-.030, .030, -.024, .024, .014, .044, "stal_ciemna", .008)
    for x in (-1, 1):
        g.turn(*M(x * .029, 0, .024), [(.012, 0), (.012, .005), (.009, .008), (0, .008)], "lom_czerwony", 16, tuple(s * x))
    g.turn(*M(0, 0, .042), [(.0245, 0), (.0260, .004), (.0260, .016), (.0235, .019), (.0215, .018), (.0205, .008)], "stal_jasna", 30, tuple(n)); g.turn(*M(0, 0, .050), [(.0210, 0), (.016, .003), (0, .0045)], "szklo_latarki", 26, tuple(n)); hexa(-.009, .009, .022, .029, .022, .036, "lom_czerwony", .003)


def _band(g, fit, c, f, b, w=.034, over=True):
    """Taśma czołówki po obwodzie głowy (kasku, maski) w płaszczyźnie przez f (przód) i b (tył) + druga przez czubek."""
    f, b = V(0, f[1], f[0]), V(0, b[1], b[0]); A = unit(np.cross(f - b, (1, 0, 0))); A = A if A[1] > 0 else -A; c = np.asarray(c) + A * np.dot((f + b) / 2 - c, A); n = 56; az = np.linspace(0, TAU, n, endpoint=False); D = dirs(A, az[None], np.radians([-6, 0, 6])[:, None]); R = ease(fit.ray(c, D), 1, 4) + .0015; X = c + D * R[..., None]; up = unit(X[2] - X[0]); C = X[1]; T = unit(np.roll(C, -1, 0) - np.roll(C, 1, 0)); N = unit(np.cross(T, up)); N = np.where((np.sum(N * D[1], 1) < 0)[:, None], -N, N)
    strap(g, C, N, w, .0055, "sc_czerwony", True)
    for s in (-1, 1):
        strap(g, C + up * s * w * .36 + N * .0035, N, .0042, .0030, "bl_biala", True)
    if over:
        t = np.radians(np.linspace(8, 172, 30)); fr = dirs(A, 0, 0); D2 = fr[None] * np.cos(t)[:, None] + A[None] * np.sin(t)[:, None]; sd = np.cross(A, fr); R2 = fit.ray(c, np.stack([unit(D2 + sd * k) for k in (-.06, 0, .06)], 1)); r = np.nanmax(R2, 1)
        for _ in range(5):
            r = np.maximum(np.convolve(np.pad(r, 1, "edge"), np.ones(3) / 3, "valid"), np.nanmax(R2, 1))
        strap(g, c + D2 * (r + .002)[:, None], D2, w * .72, .0045, "sc_czerwony")
    k = n // 2; g.pad(-.030, .030, C[k][1] - .021, C[k][1] + .021, C[k][2] - .016, C[k][2] + .006, "stal_ciemna", .007); _lamp(g, C[0] + N[0] * .004, unit(N[0] + V(0, -.10, 0)), up[0])


@item(TOOLS)
def czolowka_na_kask(g):
    _band(g, Fit("robotnik_kask"), (0, .0, -.005), (.24, -.010), (-.25, -.030), .036)


@item(TOOLS)
def czolowka_na_maske(g):
    f = Fit("robotnik_glowa", strip_nose); r0 = f.ray; f.ray = lambda c, D: r0(c, D) + .010; _band(g, f, (0, -.01, 0), (.15, .034), (-.19, -.040), .034, False)


@item(TOOLS)
def czolowka(g):
    """Do ręki i na ziemię: opaska z regulacją, sama na podłodze."""
    n = 48; a = np.linspace(0, TAU, n, endpoint=False); C = np.stack([.098 * np.sin(a), .026 + .004 * np.sin(2 * a), .112 * np.cos(a)], 1); N = unit(np.stack([np.sin(a) / .098, 0 * a, np.cos(a) / .112], 1)); strap(g, C, N, .032, .005, "sc_czerwony", True)
    for s in (-1, 1):
        strap(g, C + V(0, s * .0115, 0) + N * .0032, N, .0040, .0028, "bl_biala", True)
    strap(g, np.stack([0 * a[:25], .040 + .075 * np.sin(np.linspace(0, math.pi, 25)), .112 * np.cos(np.linspace(0, math.pi, 25))], 1), np.stack([0 * a[:25], np.sin(np.linspace(0, math.pi, 25)) + .1, np.cos(np.linspace(0, math.pi, 25))], 1), .024, .0045, "sc_czerwony")
    g.pad(-.028, .028, .006, .046, -.126, -.106, "stal_ciemna", .007); _lamp(g, V(0, .030, .116), (0, 0, 1), (0, 1, 0), .95)


def _glove(g, s):
    """Dziergana rękawiczka z gumowymi kropkami, palce w +Y, dłoń w -Z."""
    prof = [(-.052, .031, .024), (-.040, .032, .024), (-.020, .033, .022), (.000, .038, .021), (.024, .042, .020), (.050, .042, .018), (.066, .040, .015), (.074, .036, .010)]; q = cat(prof, 4); n = 26
    surf(g, [[V(w * math.copysign(abs(math.cos(t)) ** .85, math.cos(t)), y, d * math.sin(t)) for t in (TAU * j / n for j in range(n))] for y, w, d in q], "dz_czarna", (.13 * 2, None), True, out=lambda Z: Z - Z.mean(1, keepdims=True)); g.poly([V(q[-1][1] * math.cos(t), q[-1][0], q[-1][2] * math.sin(t)) for t in (TAU * j / n for j in range(n))], "@dz_czarna", V(0, 1, 0))
    def finger(pts, r):
        C = cat(pts, 5); fr = frames(C, (0, 0, 1)); L = np.linspace(0, 1, len(C)); P = [[c + (u * math.cos(TAU * j / 12) + v * math.sin(TAU * j / 12)) * (r * (1.0 if t < .72 else math.sqrt(max(0, 1 - ((t - .72) / .28) ** 2)))) for j in range(12)] for c, (u, v), t in zip(C, fr, L)]; surf(g, P, "dz_czarna", (.13 * .5, None), True, out=lambda Z: Z - C[:, None])
    for i in range(4):
        x = -.0305 + i * .0203; l = (.050, .060, .056, .042)[i if s > 0 else 3 - i]; finger([V(x, .055, 0), V(x * 1.05, .075, -.001), V(x * 1.10, .075 + l * .55, -.005), V(x * 1.12, .078 + l, -.014)], .0112)
        [g.ball(x * 1.06, y, -.0108, .0032, .0032, .0016, "lom_czerwony", 7, 4) for y in (.086, .098)]
    finger([V(s * .024, .004, -.002), V(s * .044, .022, -.006), V(s * .056, .044, -.011), V(s * .058, .066, -.016)], .0128)
    for i in range(5):
        for j in range(5):
            x = -.026 + i * .013 + (j % 2) * .005; y = -.004 + j * .0135; w, d = np.interp(y, q[:, 0], q[:, 1]), np.interp(y, q[:, 0], q[:, 2]); g.ball(x, y, -d * math.sqrt(max(0, 1 - min(.98, abs(x / w)) ** 2.4)), .0034, .0034, .0018, "lom_czerwony", 7, 4)
    pr = [(-.044, .002), (-.048, .0050), (-.062, .0060), (-.076, .0055), (-.080, .001), (-.074, -.003)]; surf(g, [[V((.031 + b) * math.cos(t), y, (.024 + b) * math.sin(t)) for t in (TAU * j / n for j in range(n))] for y, b in pr], "sc_czerwony", (.13 * 1.5, .05), True, out=lambda Z: Z - V(0, -.06, 0) * 1 - (Z - V(0, -.06, 0)) * V(0, .6, 0))


@item(TOOLS)
def rekawiczki(g):
    for o, ry, s, x in (((-.058, .024, .012), 12, 1, -90), ((.064, .026, .010), -24, -1, 90)):
        with g.at(o, rx=x, ry=ry + (180 if x > 0 else 0)):
            _glove(g, s)


def _bag(g, back=None):
    """Worek z juty na łup: fałdy, ściągnięta szyja, frędzle, przyszyta łata z dolarem; back = płaski bok od strony pleców (z)."""
    n = 40; pf = cat([(.000, .040, .030), (.004, .110, .072), (.030, .146, .098), (.085, .166, .114), (.145, .160, .110), (.200, .128, .090), (.240, .078, .058), (.262, .050, .042), (.276, .046, .039), (.292, .062, .050), (.318, .090, .070), (.330, .100, .078)], 4); P = []
    for y, w, d in pf:
        k = min(1, max(0, (y - .15) / .10)); row = []
        for j in range(n):
            t = TAU * j / n; q = 1 + .055 * k * math.sin(9 * t + 1) + .018 * math.sin(3 * t + y * 21) + .012 * math.sin(5 * t - y * 30); p = V(w * q * math.sin(t), y + .012 * math.sin(2 * t) * (y > .30), d * q * math.cos(t)); row.append(p)
        P.append(row)
    P = np.array(P)
    if back is not None:
        P[..., 2] = np.where(P[..., 2] < back, back + (P[..., 2] - back) * .12, P[..., 2])
    ax = P.mean(1, keepdims=True); surf(g, P, "worek", (.16 * 6, None), True, out=lambda Z: Z - ax); g.poly(P[0], "@worek", V(0, -1, 0)); inn = P[-9:].copy(); inn = ax[-9:] + (inn - ax[-9:]) * .955; surf(g, inn, "worek_ciemny", (.96, None), True, out=lambda Z: ax[-9:] - Z)
    r = random.Random(5)
    for j in range(60):                                                  # postrzępiony brzeg
        t = j / 60 * n; p = P[-1][int(t)] * (1 - t % 1) + P[-1][(int(t) + 1) % n] * (t % 1); e = unit((p - ax[-1, 0]) * V(1, 0, 1)); g.curve([p, p + e * .004 + V(r.uniform(-.004, .004), .008, 0), p + e * r.uniform(.004, .014) + V(0, r.uniform(.010, .020), 0)], .0012, "worek", 4, 1)
    i = int(np.argmin(pf[len(pf) // 2:, 1]) + len(pf) // 2)
    for h in (-.007, .009):
        rope(g, [ax[i, 0] + (P[i][j] - ax[i, 0]) * 1.10 + V(0, h, 0) for j in range(0, n, 3)], .0075, "lina_juta", 9, 3, True)
    z = float(P[i][0][2]) + .012; o = V(0, pf[i][0], z); rope(g, [o + V(*p) for p in ((-.012, .0, 0), (-.030, .020, .012), (-.040, .002, .014), (-.010, -.004, .012), (.012, .002, .014), (.040, .018, .012), (.034, -.006, .012), (.008, -.002, .006))], .0062, "lina_juta", 9, 5)
    for s in (-1, 1):
        rope(g, [o + V(s * .004, -.002, .008), o + V(s * .020, -.030, .026), o + V(s * .030, -.075, .036)], .0060, "lina_juta", 9, 5)
    m = 12; ctr = V(0, .118, 0); S_ = Fit.__new__(Fit); T = np.array([[P[a][b], P[a][(b + 1) % n], P[a + 1][b]] for a in range(len(P) - 1) for b in range(n)] + [[P[a][(b + 1) % n], P[a + 1][(b + 1) % n], P[a + 1][b]] for a in range(len(P) - 1) for b in range(n)]); S_.T, S_.e1, S_.e2 = T, T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    X = np.linspace(-.066, .066, m + 1); D = np.array([[unit((x, y, .115)) for x in X] for y in X]); R = S_.ray(ctr, D) + .0025; surf(g, ctr + D * R[..., None], AT, [[(a / m, b / m) for a in range(m + 1)] for b in range(m + 1)], False, out=ctr, cell=PATCH)
    X2 = np.linspace(-.030, .030, 6); D = np.array([[unit((-.105 + x, -.060 + y, .085)) for x in X2] for y in X2]); R = S_.ray(ctr, D) + .003; Q = ctr + D * R[..., None]; surf(g, Q, "krata_czerwona", (.06, .06), False, out=ctr); E_ = np.vstack([Q[0], Q[1:, -1], Q[-1][::-1][1:], Q[::-1][1:, 0]]); seam(g, E_ * .97 + Q.mean((0, 1)) * .03, [unit(p - ctr) for p in E_], "sc_bialy", .013, .008, .0014, .001)


@item(TOOLS)
def torba_lupy(g):
    _bag(g)


@item(TOOLS)
def torba_na_plecy(g):
    """Worek na plecach robotnika: układ kości klatki piersiowej (przód +Z), szelki biegną po prawdziwym kształcie ramion i brzucha."""
    body = Fit("robotnik_cialo"); tor = Fit("robotnik_tulow", lambda c: c[:, 1] < -.235); c = V(0, -.03, .02); zb = -float(np.nanmax(body.ray(V(0, -.05, 0), unit(np.array([[x, y, -.2] for x in (-.06, 0, .06) for y in (-.1, 0, .1)])))))
    with g.at((0, -.215, zb - .090), ry=180, k=.98):
        _bag(g, -.085)
    for s in (-1, 1):
        way = [(.055, .165, -.200), (.095, .200, -.110), (.112, .200, .000), (.112, .150, .110), (.112, .060, .190), (.118, -.060, .200), (.150, -.135, .150), (.200, -.165, .030), (.180, -.160, -.120), (.095, -.130, -.210)]; D = unit(cat([V(s * a, b, d) for a, b, d in way], 6)); r = np.nanmax(np.stack([np.nan_to_num(tor.ray(c, unit(D + np.roll(np.eye(3), k, 0)[0] * q)), nan=.0) for k in range(3) for q in (-.07, 0, .07)]), 0); hole = r < .08; r[hole] = np.interp(np.flatnonzero(hole), np.flatnonzero(~hole), r[~hole]); raw = r.copy()
        for _ in range(6):
            r = np.maximum(np.convolve(np.pad(r, 1, "edge"), np.ones(3) / 3, "valid"), raw)
        C = c + D * (r + .004)[:, None]; T = unit(np.gradient(C, axis=0)); N = unit(D - T * np.sum(D * T, 1, keepdims=True)); strap(g, C, N, .040, .0075, "sk_braz"); sd = np.cross(N, T)
        for q in (-1, 1):
            seam(g, C + sd * q * .0145 + N * .0070, N, "sznurek_zloty", .015, .0095, .0011, .0004)
        k = 27; o, nn, tt, ss = C[k] + N[k] * .009, N[k], T[k], sd[k]; g.curve([o + ss * a * .025 + tt * b * .017 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .0036, "mosiadz", 8, 1, True); g.curve([o - ss * .004 + tt * .017, o + tt * -.018 + nn * .003], .0028, "mosiadz", 7, 1)


def main():
    import multiprocessing as mp
    names = sys.argv[1:] or list(ALL)
    with mp.Pool(3) as p:
        for r in p.imap_unordered(make, names):
            print(r)


def make(n):
    out, fn = ALL[n]; os.makedirs(out, exist_ok=True); g = GR.G(n)
    try:
        fn(g)
    except Exception:
        import traceback
        return f"{n}: BŁĄD\n{traceback.format_exc()[-900:]}"
    g.scale_uv(); g.write(f"{out}/{n}.glb"); return f"{n}: {(sum(len(v) for v in g.mat.values()) + sum(len(v) for _, m in g.parts for v in m.values())) // 3} trójkątów"


if __name__ == "__main__":
    main()
